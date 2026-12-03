% [Alien pure view (erlang) | 400 fns, 0 structs | 57 effectful]
% effects: sys-exec=5, spawn=1
-module(alien_mod).
-export([xav_fail2/1, xav_fail3/1, xav_write_stdout/1, xav_write_stderr/1, xav_err/1, xav_rev_append/2, xav_append_fast/2, xav_list_all_p/2, xav_list_any_p/2, xav_list_fold/3, xav_list_len_loop/2, xav_list_len/1, xav_ms_since/1, xav_is_ws/1, xav_trim_left/3, xav_trim_right/3, xav_trim/1, xav_rstrip_nl_loop/2, xav_rstrip_nl/1, xav_trunc/2, xav_str_starts_with_p/2, xav_str_ends_with_p/2, xav_str_contains_p/2, xav_all_digits_p/3, xav_is_hex_char_p/1, xav_all_hex_loop/3, xav_all_hex_p/1, xav_parse_uint_loop/4, xav_parse_uint/1, xav_hex_val/1, xav_parse_hex_loop/4, xav_parse_hex/1, xav_path_join/2, xav_file_exists_p/1, xav_executable_p/1, xav_resolve_tool/1, xav_mktemp_dir/0, xav_rm_rf/1, xav_run_cmd/2, xav_split_lines_loop/4, xav_split_lines/1, xav_map_union_keys/3, xav_map_union/2, xav_set_eq_p/2, xav_rslots_merge_val/2, xav_rslots_merge_left/3, xav_rslots_merge_right/3, xav_rslots_merge/2, xav_nfx_p/2, xav_nfx_set/2, xav_nfx_clr/2, xav_nfx_put/3, xav_collect_code_lbls_insts/2, xav_collect_code_lbls_fns/2, xav_amir_collect_code_lbls/2, xav_skip_ws/3, xav_unesc_char/3, xav_scan_str_esc/5, xav_find_bs_before/3, xav_scan_str_fast/3, xav_scan_fixnum/4, xav_intern_sym/4, xav_parse_atom_slice/4, xav_wrap_quotes/2, xav_parse_loop/6, xav_skip_shebang/2, xav_parse_sexps/1, xav_reg_name/1, xav_lbl_key/1, xav_valid_cc_p/1, xav_trap_label_p/1, xav_build_set_loop/2, xav_build_mask_map_loop/3, xav_rt_i64_unbox_p/1, xav_rt_strict_noalloc_set/0, xav_rt_rax_only_set/0, xav_rt_cca_preserve_set/0, xav_rt_xmm_preserve_set/0, xav_rt_xmm_partial_map/0, xav_make_rt_tables/0, xav_bit/1, xav_norm_callee_fn/1, xav_call_clobber_masks/3, xav_reg_ok_p/1, xav_i32_ok_p/1, xav_i64_ok_p/1, xav_lbl_operand_ok_p/1, xav_check_inst_bounds/5, xav_is_tg_sublabel_p/1, xav_fn_start_label_p/2, xav_collect_labels_loop/2, xav_fn_has_lbl_loop/2, xav_collect_fn_entries_loop/2, xav_split_fns_loop/4, xav_split_fns/1, xav_alias_target_loop/4, xav_scan_fn_mv_loop/7, xav_seed_mv_info_loop/4, xav_min_tail_mv_loop/3, xav_mv_fixpt_pass/4, xav_mv_fixpt_loop/4, xav_compute_fn_mv_min/1, xav_is_term_inst_p/1, xav_index_fn_loop/5, xav_index_fn/1, xav_build_blocks_loop/7, xav_map_lbls_to_blks/4, xav_jtbl_label_at/4, xav_collect_jtbl_succs_loop/5, xav_jtbl_succs/3, xav_block_succs/7, xav_mk_st/10, xav_entry_state/0, xav_flag_p/2, xav_flag_set/2, xav_flag_clr/2, xav_vk_get/2, xav_vk_set/3, xav_vk_rank/1, xav_vk_join1/2, xav_vk_join/2, xav_state_eq_p/2, xav_state_merge/4, xav_inst_rw_masks/1, xav_first_bit_loop/2, xav_is_gc_slot_p/3, xav_align_down_8/1, xav_taint_gc_loop/3, xav_taint_gc_range/4, xav_taint_store_loop/5, xav_taint_store_range/4, xav_uninit_range_loop/4, xav_uninit_below_window/5, xav_uninit_read_p/3, xav_hi/1, xav_hi_set/2, xav_rslots_bad_loop/5, xav_rslots_bad_p/4, xav_count_store/4, xav_mem_access_info/1, xav_check_reg_writes/10, xav_rslots_clear_alloc_loop/3, xav_rslots_clear_alloc/1, xav_rslots_has_gc_loop/4, xav_rslots_has_gc_p/3, xav_static_data_tag_p/3, xav_rrip_nonfx_lbl_p/1, xav_rt_nonfx_ret_p/1, xav_update_vkind/12, xav_is_mv_guarded_cmov_p/3, xav_step_inst/12, xav_exec_block_loop/14, xav_propagate_edges/4, xav_gpr_write_superset/1, xav_vid_kill_mask/4, xav_vid_sim_loop/5, xav_vid_match_mask_loop/5, xav_fx_guard_edge/5, xav_pair_succs_fx/5, xav_cfg_worklist/12, xav_scan_fn_summary_loop/10, xav_check_fn_bounds_loop/6, xav_verify_fn/6, xav_noalloc_bfs/5, xav_check_all_noalloc_loop/3, xav_verify_fn_list_loop/8, xav_verify_ir_forms_rt/2, xav_verify_ir_forms/1, xav_verify_ir_file_rt/2, xav_verify_ir_file/1, xav_verify_lisp_opt_rt/6, xav_verify_lisp_opt/5, xav_esc_str_loop/4, xav_fmt_atom/1, xav_fmt_inst_args/2, xav_fmt_ir_loop/2, xav_gen_mov_rm_mr_disps/3, xav_gen_mov_mem_bases/3, xav_gen_mov_ri_imms/3, xav_gen_mov_ri_for_reg/3, xav_gen_jcc_all/4, xav_gen_cmov_all/2, xav_gen_sib_for_base/3, xav_gen_sib_all/3, xav_gen_aluri_ops/4, xav_gen_aluri_regs/4, xav_gen_aluri_imms/4, xav_gen_rr_ops/3, xav_gen_rr_pairs/3, xav_gen_sse_mem/5, xav_gen_sse_mem_bases/5, xav_gen_sse_mem_disps/5, xav_push_rax_n/2, xav_gen_align16_shifts_loop/2, xav_gen_align16_shifts/1, xav_cross_ext/3, xav_cross_ext_vals/3, xav_cross_loop/2, xav_cross_emit/3, xav_gen_cross/3, xav_gen_r5_ops/2, xav_build_enc_code_ir/0, xav_build_enc_all114_ir/0, xav_collapse_ws_loop/5, xav_collapse_ws/1, xav_strip_from_char/2, xav_extract_comment_addr/1, xav_pre_clean_disasm/1, xav_norm_rip_expr/4, xav_reg32_to_64/1, xav_reg8_to_64/1, xav_is_branch_mnem_p/1, xav_is_nop_line_p/1, xav_norm_disasm_insn/3, xav_parse_objdump_p1/5, xav_parse_objdump_p2/4, xav_parse_objdump/1, xav_cmp_disasm_loop/3, xav_disasm_elf/2, xav_run_check_sizes_only_quiet/2, xav_run_check_sizes_only/2, xav_run_check_encoder_quiet/2, xav_run_check_encoder/2, xav_negative_tests/0, xav_run_neg_cases/5, xav_run_neg_tests_rt_loop/5, xav_print_lines/1, xav_run_neg_tests_loop/3, xav_self_test_targets/0, xav_run_pos_targets_loop/6, xav_write_cmp_i_reg/1, xav_write_n20_reg/1, xav_write_n22_reg/1, xav_run_cmp_i_reg/2, xav_air_id/1, xav_air_term_op_p/1, xav_air_tail_clause_p/1, xav_air_clauses_proper_p/1, xav_air_split_clauses_loop/3, xav_air_clauses_has_attr_p/2, xav_air_list_has_id_p/2, xav_air_fn_has_alloc_eff_p/1, xav_air_type_str/1, xav_air_parse_params_loop/2, xav_air_parse_dsts/1, xav_air_parse_inst/1, xav_air_parse_blk_ref/1, xav_air_opnd_vars/2, xav_air_opnds_vars_loop/2, xav_air_collect_blk_opnds_loop/2, xav_air_parse_sw_arms/2, xav_air_term_info/1, xav_air_collect_tgts_vars/2, xav_air_parse_blk_body/4, xav_air_battrs_has_handler_p/1, xav_air_all_val_params_p/1, xav_air_parse_blocks_loop/7, xav_air_check_tgt_list/8, xav_air_collect_inst_blk_refs/2, xav_air_partition_inst_blk_refs/3, xav_air_build_cfg_loop/7, xav_air_add_preds/3, xav_air_reach_loop/3, xav_air_inter_keys/3, xav_air_map_inter/2, xav_air_init_dom_loop/3, xav_air_inter_preds/4, xav_air_dom_pass/5, xav_air_rpo_loop/4, xav_air_dom_fixpt/6, xav_air_reg_defs_loop/8, xav_air_reg_insts_defs/7, xav_air_collect_all_defs/6, xav_air_check_uses_list/8, xav_air_check_blk_dom_insts/8, xav_air_check_all_dom/6, xav_air_inst_is_safepoint_p/2, xav_air_is_any_call_p/1, xav_air_p1_check_poisoned/4, xav_air_p1_check_call_args/5, xav_air_p1_add_dsts/4, xav_air_p1_step_insts/7, xav_air_p1_del_dsts/2, xav_air_p1_st_merge/2, xav_air_p1_st_eq_p/2, xav_air_p1_add_param_ptrs/2, xav_air_p1_prop_succs/5, xav_air_term_is_safepoint_p/2, xav_air_p1_wl_loop/7, xav_air_tgts_to_ids/3, xav_air_index_blks_m/2, xav_air_verify_fn_form/2, xav_air_p1_add_param_ptrs_all/2, xav_air_init_fp_map/3, xav_air_init_fp_ty/2, xav_air_scan_mod_items/3, xav_air_verify_fns_loop/3, xav_air_eff_raw_inst_sp_p/2, xav_air_eff_scan_stmts/2, xav_air_eff_scan_blks/2, xav_air_eff_fn_body_sp_p/2, xav_air_eff_pass/3, xav_air_eff_fixpt/3, xav_air_verify_mod/1, xav_amir_check_inst_bounds/5, xav_amir_check_bounds_loop/5, xav_amir_rw_masks/1, xav_amir_mem_info/1, xav_amir_mk_st/10, xav_amir_entry_st/0, xav_amir_hdr_has_p/2, xav_amir_fx_has_p/2, xav_amir_untag_has_p/2, xav_amir_pack_aux/3, xav_amir_tag_ptr_base_p/4, xav_amir_step_aux/7, xav_amir_cs_saved_bit/1, xav_amir_cs_dirty_bit/1, xav_amir_is_gc_slot_p/4, xav_amir_taint_gc_range/4, xav_amir_taint_store_range/4, xav_amir_rslots_has_gc_loop/5, xav_amir_rslots_has_gc_p/4, xav_amir_soffs_overlap_p/4, xav_amir_soffs_popped_p/3, xav_amir_soffs_eq_loop/3, xav_amir_soffs_eq_p/2, xav_amir_st_eq_p/2, xav_amir_st_merge/4, xav_amir_uninit_below_window/5, xav_amir_uninit_gc_read_p/4, xav_amir_rslots_bad_loop/6, xav_amir_rslots_bad_p/5, xav_amir_count_store/4, xav_amir_update_vkind/15, xav_amir_step_inst/13, xav_vk_clobber_mask_loop/3, xav_amir_mv_cmov_ok_p/4, xav_amir_fallthrough_mv_marker_p/5, xav_amir_fallthrough_catch_ptr_p/3, xav_amir_catch_arena_unwind_p/3, xav_amir_catch_ret_tail_p/3, xav_amir_exec_blk/15, xav_amir_prop_edges/4, xav_amir_make_edges/3, xav_amir_jtbl_find_mov/5, xav_amir_collect_xjta_loop/3, xav_amir_block_succs/7, xav_amir_make_edges_fx/8, xav_amir_wl_loop/12, xav_amir_has_guard_p/1, xav_amir_verify_fn/4, xav_amir_collect_entries/2, xav_amir_verify_fns_loop/6, xav_verify_air_form_rt/2, xav_verify_air_form/1, xav_verify_air_file_rt/2, xav_verify_air_file/1, xav_verify_lisp_air_o2_rt/5, xav_verify_lisp_air_rt/6, xav_verify_lisp_air/5, xav_air_negative_tests/0, xav_run_air_neg_rt_loop/5, xav_run_air_neg_loop/3, xav_air_funcall_mv_path/0, xav_air_self_test_targets/0, xav_st_crash_res/2, xav_st_run_one_raw/5, xav_st_run_one/5, xav_st_worker/5, xav_st_spawn_workers/7, xav_st_init_live/2, xav_st_dispatch_init/4, xav_st_fail_queued/3, xav_st_pool_loop/6, xav_st_run_serial/6, xav_st_run_pool/6, xav_collect_leg_pos/5, xav_collect_air_pos/6, xav_air_o2_self_test_targets/0, xav_collect_air_o2/6, xav_collect_air_o2_loop/6, xav_st_gcd_summary/3, xav_collect_air_reg_n22/5, xav_run_air_suite_jobs/4, xav_gcd_unit_cases/0, xav_run_gcd_units_rt_loop/5, xav_run_air_suite/3, xav_run_self_test/4, xav_print_help/0, xav_last_slash/2, xav_self_dir/0, xav_default_path/2, xav_fill_defaults/1, xav_default_cfg/0, xav_parse_pos_int_loop/4, xav_parse_args_loop/2, xav_finish/4, xav_run_file_mode/3, xa_cli_main/0]).
-export_type([xai_str_list/0, xai_int_list/0, xai_str_set/0, xai_int_set/0, xai_str_int_map/0, xai_blk_meta_map/0, xai_int_int_map/0, xai_int_list_map/0, xai_dom_map/0, xai_str_str_map/0, xai_str_pair/0, xai_str_pair_list/0, xai_int_pair/0, xai_int_pair_list/0, xai_rslots_map/0, xai_inst_map/0, xai_inst_vec/0, xai_state_map/0, xai_cfg_map/0, xai_sym_cache/0, xai_p1_state/0, xai_p1_state_map/0, xai_rpo_frame/0, xai_edge/0, xai_edge_list/0, xai_pred/1, xai_neg_checker/0, xai_neg_case_list/0]).

%% Homogeneous container & callback type aliases shared across IR, AIR, and MIR verification.
-type xai_str_list() :: list(string()).

-type xai_int_list() :: list(integer()).

-type xai_str_set() :: #{string() => boolean()}.

-type xai_int_set() :: #{integer() => boolean()}.

-type xai_str_int_map() :: #{string() => integer()}.

-type xai_blk_meta_map() :: #{string() => {boolean(), boolean()}}.

-type xai_int_int_map() :: #{integer() => integer()}.

-type xai_int_list_map() :: #{integer() => xai_int_list()}.

-type xai_dom_map() :: #{integer() => xai_int_set()}.

-type xai_str_str_map() :: #{string() => string()}.

-type xai_str_pair() :: {string(), string()}.

-type xai_str_pair_list() :: list(xai_str_pair()).

-type xai_int_pair() :: {integer(), integer()}.

-type xai_int_pair_list() :: list(xai_int_pair()).

-type xai_rslots_map() :: #{integer() => any()}.

-type xai_inst_map() :: #{integer() => list()}.

-type xai_inst_vec() :: list(any()).

-type xai_state_map() :: #{integer() => list()}.

-type xai_cfg_map() :: #{string() => any()}.

-type xai_sym_cache() :: #{string() => atom()}.

-type xai_p1_state() :: list(xai_str_set()).

-type xai_p1_state_map() :: #{integer() => xai_p1_state()}.

-type xai_rpo_frame() :: {integer(), xai_int_list()}.

-type xai_edge() :: {integer(), list()}.

-type xai_edge_list() :: list(xai_edge()).

-type xai_pred(A) :: fun((A) -> boolean()).

-type xai_neg_checker() :: fun((any()) -> {boolean(), string()}).

-type xai_neg_case_list() :: list({string(), any()}).

%% Hygienic multi-value error-chain binder.
%% Each step is:
%%   ((ok-var ... err-var) expr [custom-err-expr])
%%   (let ((var expr) ...))
%%   (guard pred-expr err-expr)
% @macro
xav_bind_ok(FailFn, Steps, Body) ->
    case (Steps =:= nil orelse Steps =:= []) of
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
            St = al_car(Steps),
            case (al_car(St) =:= 'let') of
                true -> ['let*', al_car(al_cdr(St)), (['xav-bind-ok'] ++ [FailFn] ++ [al_cdr(Steps)] ++ Body)];
                false ->
                    case (al_car(St) =:= guard) of
                        true -> ['if', ['not', al_car(al_cdr(St))], [FailFn, al_nth(2, St)], (['xav-bind-ok'] ++ [FailFn] ++ [al_cdr(Steps)] ++ Body)];
                        false ->
                            Vars = al_car(St),
                            Expr = al_car(al_cdr(St)),
                            Okv = al_car(Vars),
                            ErrExpr = case al_pairp(al_cdr(al_cdr(St))) of
                                true -> al_nth(2, St);
                                false -> al_car(lists:reverse(Vars))
                            end,
                            [bind, Vars, Expr, ['if', [null, Okv], [FailFn, ErrExpr], (['xav-bind-ok'] ++ [FailFn] ++ [al_cdr(Steps)] ++ Body)]]
                    end
            end
    end.

%% Prepend multiple (list ...) instruction specs onto acc in order.
% @macro
xav_push_insts(Acc, Specs) ->
    case (Specs =:= nil orelse Specs =:= []) of
        true -> Acc;
        false -> [cons, ([list] ++ al_car(Specs)), (['xav-push-insts'] ++ [Acc] ++ al_cdr(Specs))]
    end.

%% Negative fault-injection test builders (unframed / framed with canonical prologue & epilogue).
% @macro
xav_neg_case(Name, Noalloc, Insts) ->
    [cons, Name, [list, [list, [quote, 'xa-ir-dump'], Noalloc, nil, ([list] ++ Insts)]]].

%% Build a negative IR fault-injection test wrapped in canonical framed prologue/epilogue.
% @macro
xav_neg_framed(Name, Noalloc, FnName, Nslots, Body) ->
    (['xav-neg-case'] ++ [Name] ++ [Noalloc] ++ [[list, 0, FnName]] ++ [[list, 18, 5]] ++ [[list, 1, 5, 4]] ++ [[list, 20, Nslots]] ++ [[list, 18, 3]] ++ [[list, 18, 14]] ++ [[list, 18, 15]] ++ Body ++ [[list, 2, 15, 5, -32]] ++ [[list, 2, 14, 5, -24]] ++ [[list, 2, 3, 5, -16]] ++ [[list, 1, 4, 5]] ++ [[list, 19, 5]] ++ [[list, 21]]).

%% Return a 2-value failure tuple for xav-bind-ok error-chaining.
% -spec xav_fail2(string()) -> any().
xav_fail2(Msg) ->
    {values, nil, Msg}.

%% Return a 3-value failure tuple for xav-bind-ok error-chaining.
% -spec xav_fail3(string()) -> any().
xav_fail3(Msg) ->
    {values, nil, nil, Msg}.

%% Write text to stdout without duplicating a trailing newline.
% !caps: !io
% -spec xav_write_stdout(string()) -> any().
xav_write_stdout(S) ->
    N = al_len(S),
    case (N =:= 0) of
        true -> nil;
        false -> case (al_at(S, al_wrap((N - 1))) =:= 10) of
            true -> print(al_sub(S, 0, al_wrap((N - 1))));
            false -> print(S)
        end
    end.

%% Write text to stderr (falling back to stdout when /dev/stderr is absent).
% !caps: (!io !fs-ro)
% -spec xav_write_stderr(string()) -> any().
xav_write_stderr(S) ->
    N = al_len(S),
    case (N =:= 0) of
        true -> nil;
        false -> case (not al_null(sys_stat("/dev/stderr"))) of
            true -> case (al_at(S, -1) =:= 10) of
                true -> print_err(al_sub(S, 0, al_wrap((N - 1))));
                false -> print_err(S)
            end;
            false -> xav_write_stdout(S)
        end
    end.

%% Print a formatted CLI error to stderr and return failure exit code 1.
% !caps: (!io !fs-ro)
% -spec xav_err(string()) -> integer().
xav_err(Msg) ->
    xav_write_stderr(("alien-ir-verify: error: " ++ Msg ++ "\n")),
    1.

%% Tail-recursively prepend reversed list elements onto a tail without stack growth.
% -spec xav_rev_append(list(A), list(A)) -> list(A).
xav_rev_append(Rxs, Tail) ->
    case (Rxs =:= nil orelse Rxs =:= []) of
        true -> Tail;
        false -> xav_rev_append(al_cdr(Rxs), [al_car(Rxs) | Tail])
    end.

%% Concatenate two lists in O(n) via tail-recursive reverse-append for large IR streams.
% -spec xav_append_fast(list(A), list(A)) -> list(A).
xav_append_fast(Xs, Ys) ->
    xav_rev_append(lists:reverse(Xs), Ys).

%% Return true if every element of a list satisfies a checked predicate.
% -spec xav_list_all_p(xai_pred(A), list(A)) -> boolean().
xav_list_all_p(Pred, Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case al_truthy(Pred(al_car(Xs))) of
            true -> xav_list_all_p(Pred, al_cdr(Xs));
            false -> nil
        end
    end.

%% Return true if any element of a list satisfies a checked predicate.
% -spec xav_list_any_p(xai_pred(A), list(A)) -> boolean().
xav_list_any_p(Pred, Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case al_truthy(Pred(al_car(Xs))) of
            true -> true;
            false -> xav_list_any_p(Pred, al_cdr(Xs))
        end
    end.

%% Left-fold a list using a checked accumulator step function.
% -spec xav_list_fold(fun((B, A) -> B), B, list(A)) -> B.
xav_list_fold(F, Acc, Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false -> xav_list_fold(F, F(Acc, al_car(Xs)), al_cdr(Xs))
    end.

%% Tail-recursive proper-list length counter returning -1 on improper/dotted lists.
% -spec xav_list_len_loop(any(), integer()) -> integer().
xav_list_len_loop(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false -> case (is_list(Xs) andalso Xs =/= []) of
            true -> xav_list_len_loop(al_cdr(Xs), al_wrap((Acc + 1)));
            false -> -1
        end
    end.

%% Return proper list length or -1 for dotted lists during strict instruction arity checks.
% -spec xav_list_len(any()) -> integer().
xav_list_len(Xs) ->
    xav_list_len_loop(Xs, 0).

%% Compute clamped non-negative elapsed milliseconds since a sys-time-ns timestamp.
% !caps: !io
% -spec xav_ms_since(any()) -> integer().
xav_ms_since(T0) ->
    Dt = (sys_time_ns() - T0),
    case (Dt < 0) of
        true -> 0;
        false -> al_div(Dt, 1000000)
    end.

%% Return true if a byte is ASCII space, tab, LF, or CR.
% -spec xav_is_ws(integer()) -> boolean().
xav_is_ws(Cc) ->
    ((Cc =:= 32) orelse (Cc =:= 9) orelse (Cc =:= 10) orelse (Cc =:= 13)).

%% Scan forward past leading ASCII whitespace and return the first non-whitespace index.
% -spec xav_trim_left(string(), integer(), integer()) -> integer().
xav_trim_left(S, I, N) ->
    case (I >= N) of
        true -> N;
        false -> case al_truthy(xav_is_ws(al_at(S, I))) of
            true -> xav_trim_left(S, al_wrap((I + 1)), N);
            false -> I
        end
    end.

%% Scan backward past trailing ASCII whitespace and return the trimmed end index.
% -spec xav_trim_right(string(), integer(), integer()) -> integer().
xav_trim_right(S, End, Lo) ->
    case (End =< Lo) of
        true -> Lo;
        false -> case al_truthy(xav_is_ws(al_at(S, al_wrap((End - 1))))) of
            true -> xav_trim_right(S, al_wrap((End - 1)), Lo);
            false -> End
        end
    end.

%% Strip leading and trailing ASCII whitespace from a string.
% -spec xav_trim(string()) -> string().
xav_trim(S) ->
    N = al_len(S),
    Lo = xav_trim_left(S, 0, N),
    Hi = xav_trim_right(S, N, Lo),
    case (Lo >= Hi) of
        true -> "";
        false -> al_sub(S, Lo, Hi)
    end.

%% Tail-recursively trim trailing CR/LF bytes from command output.
% -spec xav_rstrip_nl_loop(string(), integer()) -> string().
xav_rstrip_nl_loop(S, End) ->
    case (End =< 0) of
        true -> "";
        false ->
            Cc = al_at(S, al_wrap((End - 1))),
            case ((Cc =:= 10) orelse (Cc =:= 13)) of
                true -> xav_rstrip_nl_loop(S, al_wrap((End - 1)));
                false -> al_sub(S, 0, End)
            end
    end.

%% Strip trailing CR/LF characters from a string.
% -spec xav_rstrip_nl(string()) -> string().
xav_rstrip_nl(S) ->
    xav_rstrip_nl_loop(S, al_len(S)).

%% Cap diagnostic stdout/stderr snippets to a maximum byte length.
% -spec xav_trunc(string(), integer()) -> string().
xav_trunc(S, Maxn) ->
    case (al_len(S) =< Maxn) of
        true -> S;
        false -> al_sub(S, 0, Maxn)
    end.

%% Match a literal prefix without an interpreted per-byte loop.
% -spec xav_str_starts_with_p(string(), string()) -> boolean().
xav_str_starts_with_p(S, Pfx) ->
    string_eq_at(S, 0, Pfx).

%% Match a literal suffix, rejecting shorter strings before computing the offset.
% -spec xav_str_ends_with_p(string(), string()) -> boolean().
xav_str_ends_with_p(S, Sfx) ->
    Start = al_wrap((al_len(S) - al_len(Sfx))),
    case (Start >= 0) of true -> string_eq_at(S, Start, Sfx); false -> nil end.

%% Return true if haystack contains the literal substring.
% -spec xav_str_contains_p(string(), string()) -> boolean().
xav_str_contains_p(Hay, Needle) ->
    (string_find(Hay, Needle, 0) >= 0).

%% Verify that every byte in a string slice is an ASCII decimal digit (0-9).
% -spec xav_all_digits_p(string(), integer(), integer()) -> boolean().
xav_all_digits_p(S, I, End) ->
    case (I >= End) of
        true -> true;
        false ->
            Cc = al_at(S, I),
            case ((Cc >= 48) andalso (Cc =< 57)) of
                true -> xav_all_digits_p(S, al_wrap((I + 1)), End);
                false -> nil
            end
    end.

%% Return true if a byte is an ASCII hexadecimal digit.
% -spec xav_is_hex_char_p(integer()) -> boolean().
xav_is_hex_char_p(Cc) ->
    (((Cc >= 48) andalso (Cc =< 57)) orelse
        ((Cc >= 97) andalso (Cc =< 102)) orelse
        ((Cc >= 65) andalso (Cc =< 70))).

%% Tail-recursive hex-character check over a string range.
% -spec xav_all_hex_loop(string(), integer(), integer()) -> boolean().
xav_all_hex_loop(S, I, End) ->
    case (I >= End) of
        true -> true;
        false -> case al_truthy(xav_is_hex_char_p(al_at(S, I))) of
            true -> xav_all_hex_loop(S, al_wrap((I + 1)), End);
            false -> nil
        end
    end.

%% Return true if a non-empty string consists solely of hexadecimal digits.
% -spec xav_all_hex_p(string()) -> boolean().
xav_all_hex_p(S) ->
    N = al_len(S),
    case (N =:= 0) of
        true -> nil;
        false -> xav_all_hex_loop(S, 0, N)
    end.

%% Accumulate an unsigned decimal integer from ASCII digits, returning nil on invalid bytes.
% -spec xav_parse_uint_loop(string(), integer(), integer(), any()) -> any().
xav_parse_uint_loop(S, I, N, Acc) ->
    case (I >= N) of
        true -> Acc;
        false ->
            C = al_at(S, I),
            case ((C >= 48) andalso (C =< 57)) of
                true -> xav_parse_uint_loop(S, al_wrap((I + 1)), N, ((Acc * 10) + al_wrap((C - 48))));
                false -> nil
            end
    end.

%% Parse a non-empty unsigned decimal digit string, or return nil if malformed.
% -spec xav_parse_uint(string()) -> any().
xav_parse_uint(S) ->
    N = al_len(S),
    case (N =:= 0) of
        true -> nil;
        false -> xav_parse_uint_loop(S, 0, N, 0)
    end.

%% Decode a single ASCII hex digit byte to 0..15, or -1 if invalid.
% -spec xav_hex_val(integer()) -> integer().
xav_hex_val(Cc) ->
    case ((Cc >= 48) andalso (Cc =< 57)) of
        true -> al_wrap((Cc - 48));
        false -> case ((Cc >= 97) andalso (Cc =< 102)) of
            true -> al_wrap((Cc - 87));
            false -> case ((Cc >= 65) andalso (Cc =< 70)) of
                true -> al_wrap((Cc - 55));
                false -> -1
            end
        end
    end.

%% Accumulate an unsigned hexadecimal integer from ASCII bytes, returning nil on invalid bytes.
% -spec xav_parse_hex_loop(string(), integer(), integer(), any()) -> any().
xav_parse_hex_loop(S, I, N, Acc) ->
    case (I >= N) of
        true -> Acc;
        false ->
            D = xav_hex_val(al_at(S, I)),
            case (D < 0) of
                true -> nil;
                false -> xav_parse_hex_loop(S, al_wrap((I + 1)), N, ((Acc * 16) + D))
            end
    end.

%% Parse an optional-0x hexadecimal string (used for objdump addresses and immediates).
% -spec xav_parse_hex(string()) -> any().
xav_parse_hex(S) ->
    S1 = case al_truthy(xav_str_starts_with_p(S, "0x")) of
        true -> al_sub(S, 2, al_len(S));
        false -> S
    end,
    N = al_len(S1),
    case (N =:= 0) of
        true -> nil;
        false -> xav_parse_hex_loop(S1, 0, N, 0)
    end.

%% Join a directory path and filename with a single slash separator.
% -spec xav_path_join(string(), string()) -> string().
xav_path_join(Dir, Name) ->
    N = al_len(Dir),
    case (N =:= 0) of
        true -> Name;
        false -> case (al_at(Dir, al_wrap((N - 1))) =:= 47) of
            true -> (Dir ++ Name);
            false -> (Dir ++ "/" ++ Name)
        end
    end.

%% Return true if a filesystem path exists according to sys-stat.
% !caps: !fs-ro
% -spec xav_file_exists_p(string()) -> boolean().
xav_file_exists_p(Path) ->
    (not al_null(sys_stat(Path))).

%% Return true if path is an existing non-directory file with any execute bit set.
% !caps: !fs-ro
% -spec xav_executable_p(string()) -> boolean().
xav_executable_p(Path) ->
    St = sys_stat(Path),
    ((not (St =:= nil orelse St =:= [])) andalso
        (not al_truthy(al_nth(3, St))) andalso
        (not ((al_nth(2, St) band 73) =:= 0))).

%% Locate an optional host binary (objdump, as) in standard bin dirs, safe ~/.local/bin, or PATH.
% !caps: (!fs-ro !exec)
% -spec xav_resolve_tool(string()) -> any().
xav_resolve_tool(Name) ->
    case al_truthy(xav_executable_p(("/usr/bin/" ++ Name))) of
        true -> ("/usr/bin/" ++ Name);
        false -> case al_truthy(xav_executable_p(("/bin/" ++ Name))) of
            true -> ("/bin/" ++ Name);
            false -> case al_truthy(xav_executable_p(("/usr/local/bin/" ++ Name))) of
                true -> ("/usr/local/bin/" ++ Name);
                false -> ShCmd = "chk() { [ -O \"$1\" ] || return 1; m=$(ls -ldL -- \"$1\" 2>/dev/null) || return 1; case \"$m\" in ????????w*) return 1;; ?????w*) set -- \"$1\" $m; g=$(id -gn 2>/dev/null) || return 1; [ \"$5\" = \"$g\" ] || return 1;; esac; return 0; }; case \"$1\" in ''|.|*/*|*..*) exit 1;; esac; nl='\n'; case \"$HOME\" in /*) case \"$HOME\" in */..|*/../*|*\"$nl\"*) ;; *) p=\"$HOME/.local/bin/$1\"; if [ -f \"$p\" ] && [ -x \"$p\" ] && chk \"$HOME/.local/bin\" && chk \"$p\"; then printf '%s' \"$p\"; exit 0; fi ;; esac ;; esac; p=$(command -v \"$1\" 2>/dev/null); case \"$p\" in /*) printf '%s' \"$p\" ;; esac",
                Ex = sys_exec(["/bin/sh", "-c", ShCmd, "_", Name], ""),
                Found = case (al_nth(0, Ex) =:= 0) of
                    true -> xav_trim(al_nth(1, Ex));
                    false -> ""
                end,
                case ((al_len(Found) > 0) andalso al_truthy(xav_executable_p(Found))) of
                    true -> Found;
                    false -> nil
                end
            end
        end
    end.

%% Create a umask-077 private scratch directory for temporary IR, ELF, and GAS artifacts.
% !caps: !exec
% -spec xav_mktemp_dir() -> {boolean(), string()}.
xav_mktemp_dir() ->
    Ex = sys_exec(
        ["/bin/sh", "-c", "PATH=/usr/bin:/bin; umask 077; mktemp -d \"${TMPDIR:-/tmp}/xa_irv.XXXXXXXX\""],
        ""
    ),
    Rc = al_nth(0, Ex),
    Td = xav_rstrip_nl(al_nth(1, Ex)),
    case ((Rc =:= 0) andalso (al_len(Td) > 0) andalso (al_at(Td, 0) =:= 47)) of
        true -> [true | Td];
        false -> [nil | "failed to create private temporary directory"]
    end.

%% Recursively delete an absolute scratch directory after verification completes.
% !caps: !exec
xav_rm_rf(Td) ->
    case ((not (Td =:= nil orelse Td =:= [])) andalso (al_len(Td) > 0) andalso (al_at(Td, 0) =:= 47)) of
        true -> sys_exec(["/bin/rm", "-rf", "--", Td], "");
        false -> nil
    end.

%% Run a subprocess via sys-exec and flag signal crashes or non-zero exits with truncated diagnostics.
% !caps: !exec
% -spec xav_run_cmd(xai_str_list(), string()) -> any().
xav_run_cmd(Argv, Label) ->
    Res = sys_exec(Argv, ""),
    Rc = al_nth(0, Res),
    Out = al_nth(1, Res),
    Err = al_nth(2, Res),
    case ((Rc < 0) orelse (Rc >= 128)) of
        true -> {values, nil, (Label ++ " SIGNAL CRASH rc=" ++ al_str(Rc) ++ " out=" ++ xav_trunc(Out, 180) ++ " err=" ++ xav_trunc(Err, 180))};
        false -> case (not (Rc =:= 0)) of
            true -> {values, nil, (Label ++ " failed rc=" ++ al_str(Rc) ++ " out=" ++ xav_trunc(Out, 180) ++ " err=" ++ xav_trunc(Err, 180))};
            false -> {values, true, Out}
        end
    end.

%% Tail-recursively split a buffer on LF bytes using bytes-find-byte.
% -spec xav_split_lines_loop(string(), integer(), integer(), xai_str_list()) -> xai_str_list().
xav_split_lines_loop(S, I, N, Acc) ->
    case (I >= N) of
        true -> lists:reverse(Acc);
        false ->
            Nl = bytes_find_byte(S, I, 10),
            case (Nl < 0) of
                true -> lists:reverse([al_sub(S, I, N) | Acc]);
                false -> xav_split_lines_loop(S, al_wrap((Nl + 1)), N, [al_sub(S, I, Nl) | Acc])
            end
    end.

%% Split subprocess output into a list of newline-delimited lines.
% -spec xav_split_lines(string()) -> xai_str_list().
xav_split_lines(S) ->
    xav_split_lines_loop(S, 0, al_len(S), nil).

%% Insert keys from a source map into a destination map when not already present.
% -spec xav_map_union_keys(list(K), #{K => V}, #{K => V}) -> #{K => V}.
xav_map_union_keys(Ks, Src, Dst) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Dst;
        false ->
            Key = al_car(Ks),
            xav_map_union_keys(
                al_cdr(Ks),
                Src,
                case maps:is_key(Key, Dst) of
                    true -> Dst;
                    false -> al_put(Dst, Key, maps:get(Key, Src, nil))
                end
            )
    end.

%% Union the P1 sets, retaining either input unchanged when they already agree.
% -spec xav_map_union(xai_str_set(), xai_str_set()) -> xai_str_set().
xav_map_union(A, B) ->
    case (A =:= B) of
        true -> A;
        false -> case (al_len(A) =:= 0) of
            true -> B;
            false -> case (al_len(B) =:= 0) of
                true -> A;
                false -> case (al_len(A) < al_len(B)) of
                    true -> xav_map_union_keys(maps:keys(A), A, B);
                    false -> xav_map_union_keys(maps:keys(B), B, A)
                end
            end
        end
    end.

%% Compare boolean sets without materializing and sorting their keys.
% -spec xav_set_eq_p(#{K => boolean()}, #{K => boolean()}) -> boolean().
xav_set_eq_p(A, B) ->
    (A =:= B).

%% Join stack-slot taints. An allocation pointer survives only when both paths agree.
xav_rslots_merge_val(Va, Vb) ->
    case ((Va =:= true) orelse (Vb =:= true)) of
        true -> true;
        false -> case ((Va =:= alloc) andalso (Vb =:= alloc)) of
            true -> alloc;
            false -> case ((Va =:= alloc) orelse (Vb =:= alloc)) of
                true -> true;
                false -> case ((Va =:= uninit) orelse (Vb =:= uninit)) of
                    true -> uninit;
                    false -> case ((Va =:= nfx) orelse (Vb =:= nfx)) of
                        true -> nfx;
                        false -> nil
                    end
                end
            end
        end
    end.

%% Update only left-hand slots whose taint changes in the join.
% -spec xav_rslots_merge_left(xai_int_list(), xai_rslots_map(), xai_rslots_map()) -> xai_rslots_map().
xav_rslots_merge_left(Ks, A, B) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> A;
        false ->
            K = al_car(Ks),
            Old = maps:get(K, A, nil),
            V = xav_rslots_merge_val(Old, maps:get(K, B, nil)),
            xav_rslots_merge_left(
                al_cdr(Ks),
                case (V =:= Old) of
                    true -> A;
                    false -> al_put(A, K, V)
                end,
                B
            )
    end.

%% Add right-only slots, demoting allocation pointers that lack left-hand proof.
% -spec xav_rslots_merge_right(xai_int_list(), xai_rslots_map(), xai_rslots_map()) -> xai_rslots_map().
xav_rslots_merge_right(Ks, Acc, B) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Acc;
        false ->
            K = al_car(Ks),
            xav_rslots_merge_right(
                al_cdr(Ks),
                case maps:is_key(K, Acc) of
                    true -> Acc;
                    false -> al_put(Acc, K, xav_rslots_merge_val(nil, maps:get(K, B, nil)))
                end,
                B
            )
    end.

%% Reuse an equal slot map, or update a persistent input only at changed slots.
% -spec xav_rslots_merge(xai_rslots_map(), xai_rslots_map()) -> xai_rslots_map().
xav_rslots_merge(A, B) ->
    case (A =:= B) of
        true -> A;
        false -> case (al_len(A) < al_len(B)) of
            true -> xav_rslots_merge(B, A);
            false -> xav_rslots_merge_right(maps:keys(B), xav_rslots_merge_left(maps:keys(A), A, B), B)
        end
    end.

%% Test whether GPR `r` is marked non-fixnum-tagged in the 16-bit `nfx` mask.
% -spec xav_nfx_p(integer(), integer()) -> boolean().
xav_nfx_p(Nfx, R) ->
    (not ((Nfx band xav_bit(R)) =:= 0)).

%% Set GPR `r`'s non-fixnum bit in the 16-bit `nfx` mask.
% -spec xav_nfx_set(integer(), integer()) -> integer().
xav_nfx_set(Nfx, R) ->
    (Nfx bor xav_bit(R)).

%% Clear GPR `r`'s non-fixnum bit in the 16-bit `nfx` mask.
% -spec xav_nfx_clr(integer(), integer()) -> integer().
xav_nfx_clr(Nfx, R) ->
    (Nfx band ((xav_bit(R) bxor 65535) band 65535)).

%% Set or clear GPR `r`'s non-fixnum bit in `nfx` according to `flag`.
% -spec xav_nfx_put(integer(), integer(), any()) -> integer().
xav_nfx_put(Nfx, R, Flag) ->
    case al_truthy(Flag) of
        true -> xav_nfx_set(Nfx, R);
        false -> xav_nfx_clr(Nfx, R)
    end.

%% Collect all .text code labels (0 lbl) across a list of instructions / functions (M2).
% -spec xav_collect_code_lbls_insts(any(), xai_str_set()) -> xai_str_set().
xav_collect_code_lbls_insts(Insts, M) ->
    case (not (is_list(Insts) andalso Insts =/= [])) of
        true -> M;
        false ->
            Ins = al_car(Insts),
            xav_collect_code_lbls_insts(
                al_cdr(Insts),
                case ((is_list(Ins) andalso Ins =/= []) andalso (al_car(Ins) =:= 0) andalso al_pairp(al_cdr(Ins))) of
                    true -> al_put(M, xav_lbl_key(al_nth(1, Ins)), true);
                    false -> M
                end
            )
    end.

%% Collect all .text code labels defined across a list of `(fn-name . insts)` entries.
% -spec xav_collect_code_lbls_fns(any(), xai_str_set()) -> xai_str_set().
xav_collect_code_lbls_fns(Fns, M) ->
    case (not (is_list(Fns) andalso Fns =/= [])) of
        true -> M;
        false ->
            F = al_car(Fns),
            xav_collect_code_lbls_fns(
                al_cdr(Fns),
                case (is_list(F) andalso F =/= []) of
                    true -> xav_collect_code_lbls_insts(al_cdr(F), M);
                    false -> M
                end
            )
    end.

%% Collect all .text code labels from AIR MIR function entries `(fn-lbl meta-ngc bytes noguard insts)`.
% -spec xav_amir_collect_code_lbls(any(), xai_str_set()) -> xai_str_set().
xav_amir_collect_code_lbls(Fents, M) ->
    case (not (is_list(Fents) andalso Fents =/= [])) of
        true -> M;
        false ->
            Fe = al_car(Fents),
            M1 = case ((is_list(Fe) andalso Fe =/= []) andalso (not al_null(al_nth(0, Fe)))) of
                true -> al_put(M, xav_lbl_key(al_str(al_nth(0, Fe))), true);
                false -> M
            end,
            M2 = case ((is_list(Fe) andalso Fe =/= []) andalso (xav_list_len(Fe) =:= 5)) of
                true -> xav_collect_code_lbls_insts(al_nth(4, Fe), M1);
                false -> M1
            end,
            xav_amir_collect_code_lbls(al_cdr(Fents), M2)
    end.

%% Advance past SSE2-scanned whitespace and semicolon line comments in S-expression input.
% -spec xav_skip_ws(string(), integer(), integer()) -> integer().
xav_skip_ws(S, Idx, N) ->
    P = bytes_skip_ws(S, Idx),
    case (P >= N) of
        true -> N;
        false -> case (al_at(S, P) =:= 59) of
            true -> Nl = bytes_find_byte(S, al_wrap((P + 1)), 10),
            case (Nl < 0) of
                true -> N;
                false -> xav_skip_ws(S, al_wrap((Nl + 1)), N)
            end;
            false -> P
        end
    end.

%% Translate a backslash-escaped character inside an S-expression string literal.
% -spec xav_unesc_char(integer(), string(), integer()) -> string().
xav_unesc_char(Ncc, S, Idx1) ->
    case Ncc of
        110 -> "\n";
        116 -> "\t";
        114 -> "\r";
        34 -> "\"";
        92 -> "\\";
        _ -> string_ref(S, Idx1)
    end.

%% Slow-path string literal scanner handling backslash escapes via chunked byte slices.
% -spec xav_scan_str_esc(string(), integer(), integer(), integer(), xai_str_list()) -> any().
xav_scan_str_esc(S, Idx, N, SegStart, Acc) ->
    case (Idx >= N) of
        true -> [nil | "unterminated string literal"];
        false ->
            Cc = al_at(S, Idx),
            case (Cc =:= 34) of
                true -> Acc2 = case (Idx > SegStart) of
                    true -> [al_sub(S, SegStart, Idx) | Acc];
                    false -> Acc
                end,
                [true | [al_wrap((Idx + 1)) | bytes_concat(lists:reverse(Acc2))]];
                false -> case ((Cc =:= 92) andalso (al_wrap((Idx + 1)) < N)) of
                    true -> Acc2_1 = case (Idx > SegStart) of
                        true -> [al_sub(S, SegStart, Idx) | Acc];
                        false -> Acc
                    end,
                    Idx1 = al_wrap((Idx + 1)),
                    Rep = xav_unesc_char(al_at(S, Idx1), S, Idx1),
                    Nxt = al_wrap((Idx + 2)),
                    xav_scan_str_esc(S, Nxt, N, Nxt, [Rep | Acc2_1]);
                    false -> xav_scan_str_esc(S, al_wrap((Idx + 1)), N, SegStart, Acc)
                end
            end
    end.

%% Find the first backslash before a closing quote to choose fast-slice vs escape scanning.
% -spec xav_find_bs_before(string(), integer(), integer()) -> integer().
xav_find_bs_before(S, Idx, End) ->
    case (Idx >= End) of
        true -> -1;
        false -> case (al_at(S, Idx) =:= 92) of
            true -> Idx;
            false -> xav_find_bs_before(S, al_wrap((Idx + 1)), End)
        end
    end.

%% Scan a double-quoted string literal, slicing directly when no escapes are present.
% -spec xav_scan_str_fast(string(), integer(), integer()) -> any().
xav_scan_str_fast(S, Start, N) ->
    Q = bytes_find_byte(S, Start, 34),
    case (Q < 0) of
        true -> [nil | "unterminated string literal"];
        false ->
            Bs = xav_find_bs_before(S, Start, Q),
            case (Bs < 0) of
                true -> [true | [al_wrap((Q + 1)) | al_sub(S, Start, Q)]];
                false -> xav_scan_str_esc(S, Bs, N, Start, nil)
            end
    end.

%% Parse a short decimal integer slice directly into a fixnum without intermediate substrings.
% -spec xav_scan_fixnum(string(), integer(), integer(), integer()) -> any().
xav_scan_fixnum(S, Idx, End, Acc) ->
    case (Idx >= End) of
        true -> Acc;
        false ->
            Cc = al_at(S, Idx),
            case ((Cc >= 48) andalso (Cc =< 57)) of
                true -> xav_scan_fixnum(S, al_wrap((Idx + 1)), End, al_wrap((al_wrap((Acc * 10)) + al_wrap((Cc - 48)))));
                false -> nil
            end
    end.

%% Intern a symbol slice case-insensitively using a slice-keyed cache to avoid duplicate allocations.
% -spec xav_intern_sym(string(), integer(), integer(), xai_sym_cache()) -> any().
xav_intern_sym(S, Idx, End, Symtab) ->
    Sl = al_sub(S, Idx, End),
    Hit = maps:get(Sl, Symtab, nil),
    case al_truthy(Hit) of
        true -> {values, Hit, Symtab};
        false ->
            Low = string:lowercase(al_str(Sl)),
            Sy = al_sym(Low),
            {values, Sy, al_put(Symtab, Sl, Sy)}
    end.

%% Decode an unquoted S-expression atom slice into a fixnum, bigint, nil, t, or interned symbol.
% -spec xav_parse_atom_slice(string(), integer(), integer(), xai_sym_cache()) -> any().
xav_parse_atom_slice(S, Idx, End, Symtab) ->
    Nlen = al_wrap((End - Idx)),
    C0 = al_at(S, Idx),
    case ((C0 >= 48) andalso (C0 =< 57)) of
        true -> case (Nlen =< 17) of
            true -> V = xav_scan_fixnum(S, al_wrap((Idx + 1)), End, al_wrap((C0 - 48))),
            case (V =:= nil orelse V =:= []) of
                true -> xav_intern_sym(S, Idx, End, Symtab);
                false -> {values, V, Symtab}
            end;
            false -> case al_truthy(xav_all_digits_p(S, al_wrap((Idx + 1)), End)) of
                true -> {values, al_int(al_sub(S, Idx, End)), Symtab};
                false -> xav_intern_sym(S, Idx, End, Symtab)
            end
        end;
        false -> case ((Nlen =:= 3) andalso
            ((C0 =:= 110) orelse (C0 =:= 78)) andalso
            al_truthy(begin
                C1 = al_at(S, al_wrap((Idx + 1))),
                ((C1 =:= 105) orelse (C1 =:= 73))
            end) andalso
            al_truthy(begin
                C2 = al_at(S, al_wrap((Idx + 2))),
                ((C2 =:= 108) orelse (C2 =:= 76))
            end)) of
            true -> {values, nil, Symtab};
            false -> case ((Nlen =:= 1) andalso ((C0 =:= 116) orelse (C0 =:= 84))) of
                true -> {values, true, Symtab};
                false -> case ((C0 =:= 45) andalso
                    (Nlen > 1) andalso
                    al_truthy(begin
                        C1_1 = al_at(S, al_wrap((Idx + 1))),
                        ((C1_1 >= 48) andalso (C1_1 =< 57))
                    end)) of
                    true -> case (Nlen =< 18) of
                        true -> V_1 = xav_scan_fixnum(S, al_wrap((Idx + 1)), End, 0),
                        case (V_1 =:= nil orelse V_1 =:= []) of
                            true -> xav_intern_sym(S, Idx, End, Symtab);
                            false -> {values, al_wrap((0 - V_1)), Symtab}
                        end;
                        false -> case al_truthy(xav_all_digits_p(S, al_wrap((Idx + 1)), End)) of
                            true -> {values, al_int(al_sub(S, Idx, End)), Symtab};
                            false -> xav_intern_sym(S, Idx, End, Symtab)
                        end
                    end;
                    false -> xav_intern_sym(S, Idx, End, Symtab)
                end
            end
        end
    end.

%% Wrap a parsed S-expression in the pending count of (quote ...) forms.
% -spec xav_wrap_quotes(any(), integer()) -> any().
xav_wrap_quotes(Val, Cnt) ->
    case (Cnt =< 0) of
        true -> Val;
        false -> xav_wrap_quotes([quote, Val], al_wrap((Cnt - 1)))
    end.

%% Iterative explicit-stack S-expression parser for dumped IR files without recursion-depth limits.
% -spec xav_parse_loop(string(), integer(), integer(), list(list()), xai_int_list(), xai_sym_cache()) -> any().
xav_parse_loop(S, Idx, N, Stk, Qstk, Symtab) ->
    I = xav_skip_ws(S, Idx, N),
    case (I >= N) of
        true ->
            case (al_pairp(al_cdr(Stk)) orelse (al_car(Qstk) > 0)) of
                true -> [nil | "unclosed '(' or dangling quote"];
                false -> [true | lists:reverse(al_car(Stk))]
            end;
        false ->
            Cc = al_at(S, I),
            case (Cc > 41) of
                true -> End = bytes_scan_atom(S, al_wrap((I + 1))),
                {values, Val, Symtab2} = xav_parse_atom_slice(S, I, End, Symtab),
                Q = al_car(Qstk),
                case (Q =:= 0) of
                    true -> xav_parse_loop(S, End, N, [[Val | al_car(Stk)] | al_cdr(Stk)], Qstk, Symtab2);
                    false ->
                        xav_parse_loop(
                            S,
                            End,
                            N,
                            [[xav_wrap_quotes(Val, Q) | al_car(Stk)] | al_cdr(Stk)],
                            [0 | al_cdr(Qstk)],
                            Symtab2
                        )
                end;
                false -> case (Cc =:= 40) of
                    true -> xav_parse_loop(S, al_wrap((I + 1)), N, [nil | Stk], [0 | Qstk], Symtab);
                    false -> case (Cc =:= 41) of
                        true -> case al_null(al_cdr(Stk)) of
                            true -> [nil | "unexpected ')'"];
                            false -> case (al_car(Qstk) > 0) of
                                true -> [nil | "dangling quote before ')'"];
                                false -> Closed = lists:reverse(al_car(Stk)),
                                Pstk = al_cdr(Stk),
                                Pqstk = al_cdr(Qstk),
                                Pq = al_car(Pqstk),
                                case (Pq =:= 0) of
                                    true -> xav_parse_loop(S, al_wrap((I + 1)), N, [[Closed | al_car(Pstk)] | al_cdr(Pstk)], Pqstk, Symtab);
                                    false ->
                                        xav_parse_loop(
                                            S,
                                            al_wrap((I + 1)),
                                            N,
                                            [[xav_wrap_quotes(Closed, Pq) | al_car(Pstk)] | al_cdr(Pstk)],
                                            [0 | al_cdr(Pqstk)],
                                            Symtab
                                        )
                                end
                            end
                        end;
                        false -> case (Cc =:= 34) of
                            true -> Sres = xav_scan_str_fast(S, al_wrap((I + 1)), N),
                            case al_null(al_car(Sres)) of
                                true -> Sres;
                                false ->
                                    Pair = al_cdr(Sres),
                                    Nidx = al_car(Pair),
                                    Sv = al_cdr(Pair),
                                    Q_1 = al_car(Qstk),
                                    case (Q_1 =:= 0) of
                                        true -> xav_parse_loop(S, Nidx, N, [[Sv | al_car(Stk)] | al_cdr(Stk)], Qstk, Symtab);
                                        false ->
                                            xav_parse_loop(
                                                S,
                                                Nidx,
                                                N,
                                                [[xav_wrap_quotes(Sv, Q_1) | al_car(Stk)] | al_cdr(Stk)],
                                                [0 | al_cdr(Qstk)],
                                                Symtab
                                            )
                                    end
                            end;
                            false -> case (Cc =:= 39) of
                                true -> xav_parse_loop(S, al_wrap((I + 1)), N, Stk, [al_wrap((al_car(Qstk) + 1)) | al_cdr(Qstk)], Symtab);
                                false -> End_1 = bytes_scan_atom(S, al_wrap((I + 1))),
                                {values, Val_1, Symtab2_1} = xav_parse_atom_slice(S, I, End_1, Symtab),
                                Q_2 = al_car(Qstk),
                                case (Q_2 =:= 0) of
                                    true -> xav_parse_loop(S, End_1, N, [[Val_1 | al_car(Stk)] | al_cdr(Stk)], Qstk, Symtab2_1);
                                    false ->
                                        xav_parse_loop(
                                            S,
                                            End_1,
                                            N,
                                            [[xav_wrap_quotes(Val_1, Q_2) | al_car(Stk)] | al_cdr(Stk)],
                                            [0 | al_cdr(Qstk)],
                                            Symtab2_1
                                        )
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Return the byte offset immediately after an optional Unix `#!` shebang line at offset 0 (0 if absent).
% -spec xav_skip_shebang(string(), integer()) -> integer().
xav_skip_shebang(S, N) ->
    case ((N >= 2) andalso (al_at(S, 0) =:= 35) andalso (al_at(S, 1) =:= 33)) of
        true ->
            Nl = bytes_find_byte(S, 2, 10),
            case (Nl < 0) of
                true -> N;
                false -> al_wrap((Nl + 1))
            end;
        false -> 0
    end.

%% Parse an IR dump source string into a list of S-expression forms or an error pair.
% -spec xav_parse_sexps(string()) -> {boolean(), any()}.
xav_parse_sexps(Src) ->
    N = al_len(Src),
    xav_parse_loop(Src, xav_skip_shebang(Src, N), N, [nil], [0], #{}).

%% Format an x86-64 GPR index (0..15) as its canonical register name for diagnostics.
% -spec xav_reg_name(integer()) -> string().
xav_reg_name(R) ->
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
        15 -> "r15";
        _ -> ("r?" ++ al_str(R))
    end.

%% Normalize numeric or string IR labels into a unified map key.
xav_lbl_key(Lbl) ->
    case is_number(Lbl) of
        true -> (".L#" ++ al_str(Lbl));
        false -> Lbl
    end.

%% Validate that a conditional jump/cmov mnemonic suffix is one of the 14 supported x86-64 codes.
% -spec xav_valid_cc_p(any()) -> boolean().
xav_valid_cc_p(Cc) ->
    case (not is_list(Cc)) of
        true -> nil;
        false ->
            ((Cc =:= "e") orelse
                (Cc =:= "ne") orelse
                (Cc =:= "l") orelse
                (Cc =:= "le") orelse
                (Cc =:= "g") orelse
                (Cc =:= "ge") orelse
                (Cc =:= "b") orelse
                (Cc =:= "be") orelse
                (Cc =:= "a") orelse
                (Cc =:= "ae") orelse
                (Cc =:= "o") orelse
                (Cc =:= "no") orelse
                (Cc =:= "s") orelse
                (Cc =:= "ns"))
    end.

%% Non-returning trap/error/unwind labels in Alien runtime (audited against src/xa_rt_*.aln;
%% NEVER wildcard rt_sb_ or rt_sandbox_ because rt_sandbox_tick & rt_sb_chk_cap return normally!)
% -spec xav_trap_label_p(any()) -> boolean().
xav_trap_label_p(Lbl) ->
    case (not is_list(Lbl)) of
        true -> nil;
        false ->
            case xav_str_starts_with_p(Lbl, "rt_err_") of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case xav_str_starts_with_p(Lbl, "rt_sb_unwind") of
                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                        _ ->
                            ((Lbl =:= "rt_fatal") orelse
                                (Lbl =:= "rt_b_error") orelse
                                (Lbl =:= "rt_b_error_sb") orelse
                                (Lbl =:= "rt_prim_oob") orelse
                                (Lbl =:= "rt_bytes_notstr") orelse
                                (Lbl =:= "rt_io_err") orelse
                                (Lbl =:= "rt_bad_ret") orelse
                                (Lbl =:= "rt_unwind_return") orelse
                                (Lbl =:= "rt_cap_err") orelse
                                (Lbl =:= "rt_contract_err") orelse
                                (Lbl =:= "rt_fx_ovf") orelse
                                (Lbl =:= "rt_div_zero") orelse
                                (Lbl =:= "rt_oom") orelse
                                (Lbl =:= "rt_gc_oom") orelse
                                (Lbl =:= "rt_oob_err") orelse
                                (Lbl =:= "rt_type_err") orelse
                                (Lbl =:= "rt_sandbox_fuel_err") orelse
                                (Lbl =:= "rt_sandbox_mem_err") orelse
                                (Lbl =:= "rt_sandbox_stack_err") orelse
                                (Lbl =:= "rt_sb_stack_err") orelse
                                (Lbl =:= "rt_sb_cap_err") orelse
                                (Lbl =:= "rt_sb_bad_lim") orelse
                                (Lbl =:= "rt_sb_bad_arity") orelse
                                (Lbl =:= "rt_sb_fn_notstr") orelse
                                (Lbl =:= "rt_sb_nested_err") orelse
                                (Lbl =:= "rt_sb_nested_sb_err") orelse
                                (Lbl =:= "rt_sb_nested_try_err") orelse
                                (Lbl =:= "rt_sb_do_longjmp"))
                    end
            end
    end.

%% Populate a HAMT membership set from a list of keys via checked higher-order fold.
% -spec xav_build_set_loop(list(K), #{K => boolean()}) -> #{K => boolean()}.
xav_build_set_loop(Xs, M) ->
    xav_list_fold(fun(Acc, X) -> al_put(Acc, X, true) end, M, Xs).

%% Map a list of keys to a shared value via checked higher-order fold.
% -spec xav_build_mask_map_loop(list(K), V, #{K => V}) -> #{K => V}.
xav_build_mask_map_loop(Xs, Mask, M) ->
    xav_list_fold(fun(Acc, X) -> al_put(Acc, X, Mask) end, M, Xs).

%% Identifies the checked signed integer unboxers whose result stays raw in rax.
xav_rt_i64_unbox_p(Tgt) ->
    ((Tgt =:= "rt_val_to_i64") orelse (Tgt =:= "rt_val_to_raw_i64")).

%% Strictly non-allocating rt_* helpers (verified via CFG fixed-point over src/xa_rt_*.aln)
% -spec xav_rt_strict_noalloc_set() -> xai_str_set().
xav_rt_strict_noalloc_set() ->
    xav_build_set_loop(
        [
            "rt_b_car",
            "rt_b_cdr",
            "rt_b_cadr",
            "rt_b_cddr",
            "rt_b_caar",
            "rt_b_cdar",
            "rt_b_null",
            "rt_b_not",
            "rt_b_pairp",
            "rt_b_symbolp",
            "rt_b_stringp",
            "rt_b_numberp",
            "rt_b_vecp",
            "rt_b_mapp",
            "rt_b_slicep",
            "rt_b_pidp",
            "rt_b_f64p",
            "rt_b_i64_vecp",
            "rt_b_f64_vecp",
            "rt_b_f32_vecp",
            "rt_b_i32_vecp",
            "rt_b_u8_vecp",
            "rt_b_functionp",
            "rt_b_futurep",
            "rt_b_string_length",
            "rt_b_vec_len",
            "rt_b_map_len",
            "rt_b_slice_len",
            "rt_b_i64_vec_len",
            "rt_b_f64_vec_len",
            "rt_b_f32_vec_len",
            "rt_b_i32_vec_len",
            "rt_b_u8_vec_len",
            "rt_b_len",
            "rt_b_length",
            "rt_b_char_code",
            "rt_b_char_code_at",
            "rt_b_string_ref",
            "rt_b_eq",
            "rt_b_equal",
            "rt_equal_bool",
            "rt_cmp",
            "rt_cmp_i",
            "rt_b_fx_add",
            "rt_b_fx_sub",
            "rt_b_fx_sub_v",
            "rt_b_fx_mul",
            "rt_b_fx_div",
            "rt_b_fx_mod",
            "rt_b_fx_lt",
            "rt_b_fx_gt",
            "rt_b_fx_le",
            "rt_b_fx_ge",
            "rt_b_fx_eq",
            "rt_b_fxand",
            "rt_b_fxor",
            "rt_b_fxxor",
            "rt_b_fxshl",
            "rt_b_fxshr",
            "rt_b_bytes_skip_ws",
            "rt_b_bytes_scan_atom",
            "rt_b_bytes_find_byte",
            "rt_b_bytes_u32_at",
            "rt_b_i32_vec_ref",
            "rt_b_u8_vec_ref",
            "rt_b_u8_vec_find",
            "rt_b_u8_vec_sum",
            "rt_b_nth",
            "rt_b_assoc",
            "rt_b_member",
            "rt_b_map_get_raw",
            "rt_b_map_has_raw",
            "rt_b_map_has_sym_raw",
            "rt_map_get_str_range",
            "rt_b_string_eq_at",
            "rt_b_string_find",
            "rt_b_slice_eq",
            "rt_str_range_eq",
            "rt_b_f64_eq",
            "rt_b_f64_lt",
            "rt_b_f64_gt",
            "rt_val_to_i64",
            "rt_val_to_raw_i64",
            "rt_rem_slot",
            "rt_cell_set",
            "rt_sandbox_tick",
            "rt_sb_chk_cap",
            "rt_tail_guard_chk",
            "rt_arena_unwind_to",
            "rt_arena_unwind_to_depth"
        ],
        #{}
    ).

%% Leaf rt_* helpers proven to ONLY write rax(0) (preserve all other GPRs and all XMM0..15)
% -spec xav_rt_rax_only_set() -> xai_str_set().
xav_rt_rax_only_set() ->
    xav_build_set_loop(
        [
            "rt_b_car",
            "rt_b_cdr",
            "rt_b_vec_len",
            "rt_b_map_len",
            "rt_b_slice_len",
            "rt_b_string_length",
            "rt_b_i64_vec_len",
            "rt_b_f64_vec_len",
            "rt_b_char_code",
            "rt_sandbox_tick",
            "rt_sb_chk_cap"
        ],
        #{}
    ).

%% rt_* helpers proven to clobber only (rax, rcx, rdx, rsi) and preserve r8..r11 + XMM0..15
%% (rt_cmp / rt_cmp_i: the O1 branch codegen keeps chained-compare operands in r8..r11 across the call; the integer,
%% BigInt and dynamic boxed-f64 slow paths touch only rax/rcx/rdx and the f64 wrappers save and restore the rest.)
% -spec xav_rt_cca_preserve_set() -> xai_str_set().
xav_rt_cca_preserve_set() ->
    xav_build_set_loop(["rt_b_char_code_at", "rt_b_string_ref", "rt_cmp", "rt_cmp_i"], #{}).

%% Audited allowlist of rt_* helpers proven XMM-preserving (xmm_clob == 0 across all returning
%% paths in src/xa_rt_*.aln). Any rt_* helper NOT listed here or in xav-rt-xmm-partial-map
%% fails closed and clobbers ALL xmm0..15 (65535)!
% -spec xav_rt_xmm_preserve_set() -> xai_str_set().
xav_rt_xmm_preserve_set() ->
    xav_build_set_loop(
        [
            "rt_alloc",
            "rt_gc",
            "rt_alloc_cell",
            "rt_alloc_clo",
            "rt_cons_slow",
            "rt_f64_box_slow",
            "rt_f64_xmm0_to_int",
            "rt_rem_slot",
            "rt_cell_set",
            "rt_val_to_i64",
            "rt_val_to_raw_i64",
            "rt_i64_to_val",
            "rt_intern_buf",
            "rt_cstr_to_num",
            "rt_slice_chk",
            "rt_sandbox_tick",
            "rt_sb_chk_cap",
            "rt_add2",
            "rt_sub2",
            "rt_mul2",
            "rt_div2",
            "rt_mod2",
            "rt_neg",
            "rt_cmp",
            "rt_cmp_i",
            "rt_b_add",
            "rt_b_sub",
            "rt_b_mul",
            "rt_b_fx_add",
            "rt_b_fx_sub",
            "rt_b_fx_sub_v",
            "rt_b_fx_mul",
            "rt_b_fx_div",
            "rt_b_fx_mod",
            "rt_b_fx_lt",
            "rt_b_fx_gt",
            "rt_b_fx_le",
            "rt_b_fx_ge",
            "rt_b_fx_eq",
            "rt_b_fxand",
            "rt_b_fxor",
            "rt_b_fxxor",
            "rt_b_fxshl",
            "rt_b_fxshr",
            "rt_b_eq",
            "rt_b_lt",
            "rt_b_gt",
            "rt_b_le",
            "rt_b_ge",
            "rt_b_num_eq",
            "rt_b_cons",
            "rt_b_car",
            "rt_b_cdr",
            "rt_b_cadr",
            "rt_b_cddr",
            "rt_b_caar",
            "rt_b_cdar",
            "rt_b_list",
            "rt_b_append",
            "rt_b_reverse",
            "rt_fbip_reverse",
            "rt_b_nth",
            "rt_b_null",
            "rt_b_not",
            "rt_b_pairp",
            "rt_b_symbolp",
            "rt_b_stringp",
            "rt_b_numberp",
            "rt_b_vecp",
            "rt_b_mapp",
            "rt_b_slicep",
            "rt_b_pidp",
            "rt_b_f64p",
            "rt_b_i64_vecp",
            "rt_b_f64_vecp",
            "rt_b_f32_vecp",
            "rt_b_i32_vecp",
            "rt_b_u8_vecp",
            "rt_b_functionp",
            "rt_b_futurep",
            "rt_b_len",
            "rt_b_length",
            "rt_b_elt",
            "rt_b_string_length",
            "rt_b_vec_len",
            "rt_b_map_len",
            "rt_b_slice_len",
            "rt_b_i64_vec_len",
            "rt_b_f64_vec_len",
            "rt_b_f32_vec_len",
            "rt_b_i32_vec_len",
            "rt_b_u8_vec_len",
            "rt_b_vec",
            "rt_b_vec_ref",
            "rt_b_vec_set",
            "rt_fbip_vec_set",
            "rt_b_i64_vec_make",
            "rt_b_i64_vec_from_list",
            "rt_b_i64_vec_ref",
            "rt_b_i64_vec_set",
            "rt_fbip_i64_vec_set",
            "rt_b_i64_vec_sum",
            "rt_b_i32_vec_make",
            "rt_b_i32_vec_from_list",
            "rt_b_i32_vec_ref",
            "rt_b_i32_vec_set",
            "rt_fbip_i32_vec_set",
            "rt_b_i32_vec_sum",
            "rt_b_u8_vec_make",
            "rt_b_u8_vec_from_list",
            "rt_b_u8_vec_ref",
            "rt_b_u8_vec_set",
            "rt_fbip_u8_vec_set",
            "rt_b_u8_vec_sum",
            "rt_b_f64_vec_ref",
            "rt_b_char_code",
            "rt_b_char_code_at",
            "rt_b_string_ref",
            "rt_b_string_append",
            "rt_str_append2",
            "rt_b_string_downcase",
            "rt_b_string_join",
            "rt_b_string_eq_at",
            "rt_b_string_find",
            "rt_str_range_eq",
            "rt_b_substring",
            "rt_b_sub",
            "rt_b_slice",
            "rt_b_slice_eq",
            "rt_b_slice_ref",
            "rt_b_slice_to_string",
            "rt_b_slice_to_symbol",
            "rt_str_range_to_str",
            "rt_str_range_to_sym",
            "rt_b_string_to_number",
            "rt_b_number_to_string",
            "rt_b_string_to_symbol",
            "rt_b_symbol_to_string",
            "rt_b_sym",
            "rt_b_bytes_byte",
            "rt_b_bytes_concat",
            "rt_b_bytes_scan_atom",
            "rt_b_bytes_u32",
            "rt_b_bytes_u32_at",
            "rt_b_bytes_u64",
            "rt_b_bytes_u64_at",
            "rt_b_bytes_i64_at",
            "rt_b_bytes_patch_u32",
            "rt_b_bytes_write_file",
            "rt_b_make_map",
            "rt_b_map_get_sym_raw",
            "rt_b_map_has_sym_raw",
            "rt_map_get_str_range",
            "rt_b_read_file",
            "rt_b_read_line",
            "rt_b_write_file",
            "rt_b_write_stdout",
            "rt_b_append_file",
            "rt_b_write_elf_raw",
            "rt_b_mmap_file",
            "rt_b_sys_argv",
            "rt_b_cli_args",
            "rt_b_sys_mkdir",
            "rt_b_sys_readdir",
            "rt_b_sys_rename",
            "rt_b_sys_stat",
            "rt_b_sys_lstat",
            "rt_b_sys_readlink",
            "rt_b_sys_getcwd",
            "rt_b_sys_time_ns",
            "rt_b_sys_unlink",
            "rt_b_self",
            "rt_b_send",
            "rt_b_make_pid",
            "rt_b_monitor",
            "rt_b_node_listen",
            "rt_b_unix_accept",
            "rt_b_unix_close",
            "rt_b_unix_connect",
            "rt_b_unix_listen",
            "rt_b_unix_read_line",
            "rt_b_unix_read_line_bounded",
            "rt_b_unix_write",
            "rt_b_unix_write_bounded",
            "rt_b_proc_spawn",
            "rt_b_proc_write",
            "rt_b_proc_read_line",
            "rt_b_proc_wait"
        ],
        #{}
    ).

%% Audited partial XMM clobber masks for rt_* helpers that touch a bounded subset of XMM/YMMs
%% (verified via fixed-point CFG audit of src/xa_rt_*.aln; axpy clobbers xmm0..8 = 511!)
% -spec xav_rt_xmm_partial_map() -> xai_str_int_map().
xav_rt_xmm_partial_map() ->
    M0 = #{},
    M1 = xav_build_mask_map_loop(
        [
            "rt_equal_bool",
            "rt_b_equal",
            "rt_b_assoc",
            "rt_b_member",
            "rt_b_bytes_find_byte",
            "rt_b_u8_vec_find",
            "rt_b_map_get",
            "rt_b_map_get_raw",
            "rt_b_map_has",
            "rt_b_map_has_raw",
            "rt_b_map_put",
            "rt_b_map_del",
            "rt_b_map_merge",
            "rt_b_map_from_pairs",
            "rt_fbip_map_put",
            "rt_b_recv",
            "rt_b_recv_timeout"
        ],
        3,
        M0
    ),
    M2 = xav_build_mask_map_loop(
        [
            "rt_b_f64",
            "rt_b_f64_add",
            "rt_b_f64_sub",
            "rt_b_f64_mul",
            "rt_b_f64_div",
            "rt_b_f64_sqrt",
            "rt_b_f64_eq",
            "rt_b_f64_lt",
            "rt_b_f64_gt",
            "rt_b_f64_to_int",
            "rt_b_f64_to_str",
            "rt_b_int",
            "rt_b_f64_vec_add",
            "rt_b_f64_vec_mul",
            "rt_b_f64_vec_set",
            "rt_fbip_f64_vec_set",
            "rt_b_f64_vec_scale",
            "rt_b_f64_vec_from_list",
            "rt_b_print",
            "rt_b_print_err",
            "rt_b_at",
            "rt_b_put",
            "rt_b_str",
            "rt_b_format_sexp"
        ],
        15,
        M1
    ),
    M3 = al_put(M2, "rt_b_f64_vec_sum", 31),
    M4 = al_put(M3, "rt_b_f64_vec_dot", 63),
    M5 = al_put(M4, "rt_b_bytes_skip_ws", 255),
    M6 = al_put(M5, "rt_b_f64_vec_axpy", 511),
    M7 = al_put(M6, "rt_fbip_f64_vec_axpy", 511),
    xav_build_mask_map_loop(["rt_b_sha256", "rt_b_hmac_sha256", "rt_b_node_connect"], 2047, M7).

%% Tables record passed around: (list strict-noalloc-set rax-only-set cca-set xmm-preserve-set xmm-partial-map)
% -spec xav_make_rt_tables() -> list().
xav_make_rt_tables() ->
    [
        xav_rt_strict_noalloc_set(),
        xav_rt_rax_only_set(),
        xav_rt_cca_preserve_set(),
        xav_rt_xmm_preserve_set(),
        xav_rt_xmm_partial_map()
    ].

%% Convert a register index 0..15 into its single-bit 16-bit mask.
% -spec xav_bit(integer()) -> integer().
xav_bit(R) ->
    al_wrap((1 bsl R)).

%% Normalize a callee label: strip "$u" suffix so xfn_12$u resolves to xfn_12
xav_norm_callee_fn(Lbl) ->
    case (is_list(Lbl) andalso al_truthy(xav_str_ends_with_p(Lbl, "$u"))) of
        true -> al_sub(Lbl, 0, al_wrap((al_len(Lbl) - 2)));
        false -> Lbl
    end.

%% Returns (values gpr-set-clob gpr-clear-clob xmm-set-clob xmm-clear-clob) for a call target
% -spec xav_call_clobber_masks(any(), list(), xai_str_int_map()) -> any().
xav_call_clobber_masks(Lbl, RtTbls, FnMvMin) ->
    RaxOnly = al_nth(1, RtTbls),
    CcaSet = al_nth(2, RtTbls),
    XmmPres = al_nth(3, RtTbls),
    XmmPart = al_nth(4, RtTbls),
    case ((Lbl =:= nil orelse Lbl =:= []) orelse
        (Lbl =:= "rt_call_clo") orelse
        (Lbl =:= "rt_b_apply") orelse
        (not al_truthy(xav_str_starts_with_p(Lbl, "rt_")))) of
        true -> IsF64abi = case is_list(Lbl) of true -> xav_str_ends_with_p(Lbl, "$f64"); false -> nil end,
        Mvn = case ((not (Lbl =:= nil orelse Lbl =:= [])) andalso
            (not al_truthy(xav_str_starts_with_p(Lbl, "rt_")))) of
            true -> al_map_get_or(FnMvMin, xav_norm_callee_fn(Lbl), 1);
            false -> 1
        end,
        Gclr = case (Mvn >= 4) of
            true -> 263;
            false -> case (Mvn =:= 3) of
                true -> 7;
                false -> case (Mvn =:= 2) of
                    true -> 5;
                    false -> 1
                end
            end
        end,
        Gset = (4038 band (Gclr bxor 65535)),
        case al_truthy(IsF64abi) of
            true -> {values, 4039, 0, 65534, 1};
            false -> {values, Gset, Gclr, 65535, 0}
        end;
        false -> case (Lbl =:= "rt_apply_tp") of
            true -> {values, 3014, 1025, 65535, 0};
            false -> case maps:is_key(Lbl, RaxOnly) of
                true -> {values, 0, 1, 0, 0};
                false -> case maps:is_key(Lbl, CcaSet) of
                    true -> {values, 70, 1, 0, 0};
                    false -> case maps:is_key(Lbl, XmmPres) of
                        true -> {values, 4038, 1, 0, 0};
                        false -> case maps:is_key(Lbl, XmmPart) of
                            true -> {values, 4038, 1, maps:get(Lbl, XmmPart, nil), 0};
                            false -> {values, 4038, 1, 65535, 0}
                        end
                    end
                end
            end
        end
    end.

%% Check that an operand is a valid x86-64 GPR/XMM/YMM register index in 0..15.
% -spec xav_reg_ok_p(any()) -> boolean().
xav_reg_ok_p(X) ->
    (is_number(X) andalso (X >= 0) andalso (X =< 15)).

%% Check that a displacement or immediate fits in a signed 32-bit integer.
% -spec xav_i32_ok_p(any()) -> boolean().
xav_i32_ok_p(X) ->
    (is_number(X) andalso (X >= -2147483648) andalso (X =< 2147483647)).

%% Check that a 64-bit immediate fits within signed/unsigned 64-bit bounds.
% -spec xav_i64_ok_p(any()) -> boolean().
xav_i64_ok_p(X) ->
    (is_number(X) andalso (X >= -9223372036854775808) andalso (X =< 18446744073709551615)).

%% Check that a branch, call, or RIP-relative label operand is a non-empty string or numeric ID.
% -spec xav_lbl_operand_ok_p(any()) -> boolean().
xav_lbl_operand_ok_p(X) ->
    ((is_list(X) andalso (al_len(X) > 0)) orelse is_number(X)).

%% Analysis 1: validate opcode range 0..139, arity, register/immediate bounds, SIB rsp-index ban, and label targets.
% -spec xav_check_inst_bounds(any(), string(), integer(), #{string() => V}, xai_str_set()) -> any().
xav_check_inst_bounds(Ins, FnName, Idx, LocalLbls, FnEntries) ->
    case (not (is_list(Ins) andalso Ins =/= [])) of
        true -> (FnName ++ "@" ++ al_str(Idx) ++ ": instruction is not a list");
        false ->
            Op = al_car(Ins),
            Alen = xav_list_len(Ins),
            case ((not is_number(Op)) orelse (Op < 0) orelse ((Op > 139) andalso (not (Op =:= 142)))) of
                true -> (FnName ++ "@" ++ al_str(Idx) ++ ": opcode out of range 0..139 (or 142): " ++ al_str(Op));
                false ->
                    case Op of
                        0 -> case (not ((Alen =:= 2) andalso al_truthy(xav_lbl_operand_ok_p(al_nth(1, Ins))))) of
                            true -> (FnName ++ "@" ++ al_str(Idx) ++ ": malformed label inst");
                            false ->
                                Lbl = al_nth(1, Ins),
                                case (is_list(Lbl) andalso al_truthy(xav_str_starts_with_p(Lbl, "rt_"))) of
                                    true -> (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden rt_* label definition in user/std IR: " ++ Lbl);
                                    false -> case (is_list(Lbl) andalso
                                        (al_truthy(xav_str_ends_with_p(Lbl, "$u")) orelse
                                            al_truthy(xav_str_ends_with_p(Lbl, "_body")) orelse
                                            al_truthy(xav_str_ends_with_p(Lbl, "_ret")) orelse
                                            al_truthy(xav_is_tg_sublabel_p(Lbl))) andalso
                                        (not ((Lbl =:= (FnName ++ "$u")) orelse
                                            (Lbl =:= (FnName ++ "_body")) orelse
                                            (Lbl =:= (FnName ++ "_ret")) orelse
                                            al_truthy(xav_str_starts_with_p(Lbl, (FnName ++ "_tg")))))) of
                                        true -> (FnName ++ "@" ++ al_str(Idx) ++ ": foreign sublabel inside " ++ FnName ++ ": " ++ Lbl);
                                        false -> nil
                                    end
                                end
                        end;
                        AlCase_1 when AlCase_1 =:= 1; AlCase_1 =:= 22; AlCase_1 =:= 23; AlCase_1 =:= 24; AlCase_1 =:= 25; AlCase_1 =:= 26; AlCase_1 =:= 27; AlCase_1 =:= 28; AlCase_1 =:= 29; AlCase_1 =:= 30; AlCase_1 =:= 37; AlCase_1 =:= 56; AlCase_1 =:= 69; AlCase_1 =:= 78; AlCase_1 =:= 79; AlCase_1 =:= 80; AlCase_1 =:= 82; AlCase_1 =:= 83; AlCase_1 =:= 84; AlCase_1 =:= 85; AlCase_1 =:= 86; AlCase_1 =:= 87; AlCase_1 =:= 88; AlCase_1 =:= 89; AlCase_1 =:= 90; AlCase_1 =:= 91; AlCase_1 =:= 92; AlCase_1 =:= 93; AlCase_1 =:= 94; AlCase_1 =:= 99; AlCase_1 =:= 100; AlCase_1 =:= 101; AlCase_1 =:= 102; AlCase_1 =:= 116; AlCase_1 =:= 117; AlCase_1 =:= 118; AlCase_1 =:= 119; AlCase_1 =:= 132; AlCase_1 =:= 133; AlCase_1 =:= 139 -> case ((Alen =:= 3) andalso
                            al_truthy(xav_reg_ok_p(al_nth(1, Ins))) andalso
                            al_truthy(xav_reg_ok_p(al_nth(2, Ins)))) of
                            true -> nil;
                            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid reg-reg operand in op " ++ al_str(Op))
                        end;
                        AlCase_2 when AlCase_2 =:= 2; AlCase_2 =:= 14; AlCase_2 =:= 38; AlCase_2 =:= 81; AlCase_2 =:= 95; AlCase_2 =:= 97; AlCase_2 =:= 106; AlCase_2 =:= 111; AlCase_2 =:= 114; AlCase_2 =:= 121; AlCase_2 =:= 126; AlCase_2 =:= 127; AlCase_2 =:= 134; AlCase_2 =:= 135 -> case ((Alen =:= 4) andalso
                            al_truthy(xav_reg_ok_p(al_nth(1, Ins))) andalso
                            al_truthy(xav_reg_ok_p(al_nth(2, Ins))) andalso
                            al_truthy(xav_i32_ok_p(al_nth(3, Ins)))) of
                            true -> nil;
                            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid reg-mem operand/disp in op " ++ al_str(Op))
                        end;
                        AlCase_3 when AlCase_3 =:= 3; AlCase_3 =:= 39; AlCase_3 =:= 72; AlCase_3 =:= 73; AlCase_3 =:= 74; AlCase_3 =:= 96; AlCase_3 =:= 98; AlCase_3 =:= 107; AlCase_3 =:= 115; AlCase_3 =:= 122; AlCase_3 =:= 128; AlCase_3 =:= 136 -> case ((Alen =:= 4) andalso
                            al_truthy(xav_reg_ok_p(al_nth(1, Ins))) andalso
                            al_truthy(xav_i32_ok_p(al_nth(2, Ins))) andalso
                            al_truthy(xav_reg_ok_p(al_nth(3, Ins)))) of
                            true -> nil;
                            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid mem-reg operand/disp in op " ++ al_str(Op))
                        end;
                        4 -> case ((Alen =:= 3) andalso
                            al_truthy(xav_reg_ok_p(al_nth(1, Ins))) andalso
                            al_truthy(xav_i64_ok_p(al_nth(2, Ins)))) of
                            true -> nil;
                            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid mov-ri operand/imm64")
                        end;
                        AlCase_4 when AlCase_4 =:= 5; AlCase_4 =:= 6 -> case (not ((Alen =:= 3) andalso
                            al_truthy(xav_valid_cc_p(al_nth(1, Ins))) andalso
                            al_truthy(xav_lbl_operand_ok_p(al_nth(2, Ins))))) of
                            true -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid jcc condition/label in op " ++ al_str(Op));
                            false ->
                                Tgt = al_nth(2, Ins),
                                K = xav_lbl_key(Tgt),
                                case (maps:is_key(K, LocalLbls) orelse al_truthy(xav_trap_label_p(Tgt))) of
                                    true -> nil;
                                    false -> (FnName ++ "@" ++ al_str(Idx) ++ ": jcc target neither local nor known trap: " ++ al_str(Tgt))
                                end
                        end;
                        AlCase_5 when AlCase_5 =:= 7; AlCase_5 =:= 8 -> case (not ((Alen =:= 2) andalso al_truthy(xav_lbl_operand_ok_p(al_nth(1, Ins))))) of
                            true -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid jmp label in op " ++ al_str(Op));
                            false ->
                                Tgt_1 = al_nth(1, Ins),
                                K_1 = xav_lbl_key(Tgt_1),
                                case (maps:is_key(K_1, LocalLbls) orelse
                                    maps:is_key(K_1, FnEntries) orelse
                                    (is_list(Tgt_1) andalso al_truthy(xav_str_starts_with_p(Tgt_1, "rt_")))) of
                                    true -> nil;
                                    false -> (FnName ++ "@" ++ al_str(Idx) ++ ": jmp target neither local nor valid fn entry/rt_*: " ++ al_str(Tgt_1))
                                end
                        end;
                        9 -> case (not ((Alen =:= 2) andalso al_truthy(xav_lbl_operand_ok_p(al_nth(1, Ins))))) of
                            true -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid call label");
                            false ->
                                Tgt_2 = al_nth(1, Ins),
                                K_2 = xav_lbl_key(Tgt_2),
                                case (maps:is_key(K_2, FnEntries) orelse
                                    (is_list(Tgt_2) andalso al_truthy(xav_str_starts_with_p(Tgt_2, "rt_")))) of
                                    true -> nil;
                                    false -> (FnName ++ "@" ++ al_str(Idx) ++ ": call target not a valid fn entry or rt_* helper: " ++ al_str(Tgt_2))
                                end
                        end;
                        AlCase_6 when AlCase_6 =:= 10; AlCase_6 =:= 11; AlCase_6 =:= 12; AlCase_6 =:= 13; AlCase_6 =:= 31; AlCase_6 =:= 32; AlCase_6 =:= 33; AlCase_6 =:= 70 -> case ((Alen =:= 3) andalso
                            al_truthy(xav_reg_ok_p(al_nth(1, Ins))) andalso
                            al_truthy(xav_i32_ok_p(al_nth(2, Ins)))) of
                            true -> nil;
                            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid alu/gs imm32 operand in op " ++ al_str(Op))
                        end;
                        AlCase_7 when AlCase_7 =:= 15; AlCase_7 =:= 16 -> case ((Alen =:= 3) andalso
                            al_truthy(xav_reg_ok_p(al_nth(1, Ins))) andalso
                            al_truthy(xav_lbl_operand_ok_p(al_nth(2, Ins)))) of
                            true -> nil;
                            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid rip-load operand in op " ++ al_str(Op))
                        end;
                        17 -> case ((Alen =:= 3) andalso
                            al_truthy(xav_lbl_operand_ok_p(al_nth(1, Ins))) andalso
                            al_truthy(xav_reg_ok_p(al_nth(2, Ins)))) of
                            true -> nil;
                            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid mov-ripr operand")
                        end;
                        AlCase_8 when AlCase_8 =:= 18; AlCase_8 =:= 19; AlCase_8 =:= 57; AlCase_8 =:= 58; AlCase_8 =:= 59; AlCase_8 =:= 60; AlCase_8 =:= 61; AlCase_8 =:= 62; AlCase_8 =:= 63; AlCase_8 =:= 64; AlCase_8 =:= 65; AlCase_8 =:= 66; AlCase_8 =:= 67; AlCase_8 =:= 138 -> case ((Alen =:= 2) andalso al_truthy(xav_reg_ok_p(al_nth(1, Ins)))) of
                            true -> nil;
                            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid unary reg operand in op " ++ al_str(Op))
                        end;
                        20 -> case ((Alen =:= 2) andalso al_truthy(xav_i32_ok_p(al_nth(1, Ins)))) of
                            true -> nil;
                            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid push-i imm32")
                        end;
                        AlCase_9 when AlCase_9 =:= 21; AlCase_9 =:= 50; AlCase_9 =:= 51; AlCase_9 =:= 52; AlCase_9 =:= 53; AlCase_9 =:= 54; AlCase_9 =:= 55; AlCase_9 =:= 68; AlCase_9 =:= 75; AlCase_9 =:= 103; AlCase_9 =:= 104; AlCase_9 =:= 105 -> case (Alen =:= 1) of
                            true -> nil;
                            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": unexpected operands on 0-arg op " ++ al_str(Op))
                        end;
                        AlCase_10 when AlCase_10 =:= 34; AlCase_10 =:= 35; AlCase_10 =:= 36 -> case ((Alen =:= 3) andalso
                            al_truthy(xav_reg_ok_p(al_nth(1, Ins))) andalso
                            is_number(al_nth(2, Ins)) andalso
                            (al_nth(2, Ins) >= 0) andalso
                            (al_nth(2, Ins) =< 63)) of
                            true -> nil;
                            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": shift immediate out of 0..63 in op " ++ al_str(Op))
                        end;
                        137 -> case ((Alen =:= 3) andalso
                            al_truthy(xav_reg_ok_p(al_nth(1, Ins))) andalso
                            is_number(al_nth(2, Ins)) andalso
                            (al_nth(2, Ins) >= 0) andalso
                            (al_nth(2, Ins) =< 31)) of
                            true -> nil;
                            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": rotate immediate out of 0..31 in op 137")
                        end;
                        AlCase_11 when AlCase_11 =:= 40; AlCase_11 =:= 42; AlCase_11 =:= 44; AlCase_11 =:= 120 -> case (not ((Alen =:= 4) andalso
                            al_truthy(xav_reg_ok_p(al_nth(1, Ins))) andalso
                            al_truthy(xav_reg_ok_p(al_nth(2, Ins))) andalso
                            al_truthy(xav_reg_ok_p(al_nth(3, Ins))))) of
                            true -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid SIB load regs in op " ++ al_str(Op));
                            false -> case (al_nth(3, Ins) =:= 4) of
                                true -> (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden rsp (reg 4) as SIB index in op " ++ al_str(Op));
                                false -> nil
                            end
                        end;
                        AlCase_12 when AlCase_12 =:= 41; AlCase_12 =:= 43; AlCase_12 =:= 45 -> case (not ((Alen =:= 4) andalso
                            al_truthy(xav_reg_ok_p(al_nth(1, Ins))) andalso
                            al_truthy(xav_reg_ok_p(al_nth(2, Ins))) andalso
                            al_truthy(xav_reg_ok_p(al_nth(3, Ins))))) of
                            true -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid SIB store regs in op " ++ al_str(Op));
                            false -> case (al_nth(2, Ins) =:= 4) of
                                true -> (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden rsp (reg 4) as SIB index in op " ++ al_str(Op));
                                false -> nil
                            end
                        end;
                        142 -> case ((Alen =:= 4) andalso
                            al_truthy(xav_reg_ok_p(al_nth(1, Ins))) andalso
                            al_truthy(xav_i32_ok_p(al_nth(2, Ins))) andalso
                            al_truthy(xav_i32_ok_p(al_nth(3, Ins)))) of
                            true -> nil;
                            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid mov-mi64 operand")
                        end;
                        46 -> case ((Alen =:= 2) andalso is_number(al_nth(1, Ins))) of
                            true -> nil;
                            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid quad-data")
                        end;
                        47 -> case ((Alen =:= 2) andalso al_truthy(xav_lbl_operand_ok_p(al_nth(1, Ins)))) of
                            true -> nil;
                            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid quad-label")
                        end;
                        48 -> case ((Alen =:= 2) andalso
                            (is_list(al_nth(1, Ins)) orelse (is_number(al_nth(1, Ins)) andalso (al_nth(1, Ins) >= 0)))) of
                            true -> nil;
                            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid ascii pseudo")
                        end;
                        49 -> case ((Alen =:= 2) andalso is_number(al_nth(1, Ins)) andalso (al_nth(1, Ins) >= 0)) of
                            true -> nil;
                            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid zero-bytes pseudo")
                        end;
                        71 -> case ((Alen =:= 3) andalso
                            al_truthy(xav_i32_ok_p(al_nth(1, Ins))) andalso
                            al_truthy(xav_reg_ok_p(al_nth(2, Ins)))) of
                            true -> nil;
                            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid mov-gsr operand")
                        end;
                        76 -> case ((Alen =:= 4) andalso
                            al_truthy(xav_valid_cc_p(al_nth(1, Ins))) andalso
                            al_truthy(xav_reg_ok_p(al_nth(2, Ins))) andalso
                            al_truthy(xav_reg_ok_p(al_nth(3, Ins)))) of
                            true -> nil;
                            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid cmovcc operand")
                        end;
                        77 -> case ((Alen =:= 4) andalso
                            al_truthy(xav_reg_ok_p(al_nth(1, Ins))) andalso
                            al_truthy(xav_reg_ok_p(al_nth(2, Ins))) andalso
                            al_truthy(xav_i32_ok_p(al_nth(3, Ins)))) of
                            true -> nil;
                            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid imul-rri operand")
                        end;
                        AlCase_13 when AlCase_13 =:= 108; AlCase_13 =:= 109; AlCase_13 =:= 110; AlCase_13 =:= 113; AlCase_13 =:= 123; AlCase_13 =:= 124; AlCase_13 =:= 125; AlCase_13 =:= 129; AlCase_13 =:= 130; AlCase_13 =:= 131 -> case ((Alen =:= 4) andalso
                            al_truthy(xav_reg_ok_p(al_nth(1, Ins))) andalso
                            al_truthy(xav_reg_ok_p(al_nth(2, Ins))) andalso
                            al_truthy(xav_reg_ok_p(al_nth(3, Ins)))) of
                            true -> nil;
                            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid VEX yyy operand in op " ++ al_str(Op))
                        end;
                        112 -> case ((Alen =:= 4) andalso
                            al_truthy(xav_reg_ok_p(al_nth(1, Ins))) andalso
                            al_truthy(xav_reg_ok_p(al_nth(2, Ins))) andalso
                            is_number(al_nth(3, Ins)) andalso
                            (al_nth(3, Ins) >= 0) andalso
                            (al_nth(3, Ins) =< 255)) of
                            true -> nil;
                            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid vextractf128 operand/imm8")
                        end;
                        _ -> (FnName ++ "@" ++ al_str(Idx) ++ ": unhandled opcode " ++ al_str(Op))
                    end
            end
    end.

%% Recognize param-type-guard sublabel "<fn>_tg<digits>"
% -spec xav_is_tg_sublabel_p(string()) -> boolean().
xav_is_tg_sublabel_p(Lbl) ->
    Pos = string_find(Lbl, "_tg", 0),
    case (Pos < 0) of
        true -> nil;
        false ->
            After = al_wrap((Pos + 3)),
            N = al_len(Lbl),
            case (After < N) of true -> xav_all_digits_p(Lbl, After, N); false -> nil end
    end.

%% Top-level function boundary label (keeps ONLY cur-fn's own $u, _body, _ret, and _tgN inside owning fn!)
% -spec xav_fn_start_label_p(any(), any()) -> boolean().
xav_fn_start_label_p(Lbl, CurFn) ->
    case (not is_list(Lbl)) of
        true -> nil;
        false -> case ((not (CurFn =:= nil orelse CurFn =:= [])) andalso
            ((Lbl =:= (CurFn ++ "$u")) orelse
                (Lbl =:= (CurFn ++ "_body")) orelse
                (Lbl =:= (CurFn ++ "_ret")) orelse
                al_truthy(xav_str_starts_with_p(Lbl, (CurFn ++ "_tg"))))) of
            true -> nil;
            false -> case (Lbl =:= "xa_init_program") of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case xav_str_starts_with_p(Lbl, "xa_init_") of
                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                        _ ->
                            case xav_str_starts_with_p(Lbl, "xfn_") of
                                AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                                _ ->
                                    case xav_str_starts_with_p(Lbl, "xfn:") of
                                        AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                        _ ->
                                            case xav_str_starts_with_p(Lbl, "xlam_") of
                                                AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5;
                                                _ ->
                                                    (Lbl =:= "_start")
                                            end
                                    end
                            end
                    end
            end
        end
    end.

%% Collect local label definitions in an instruction stream into a map
% -spec xav_collect_labels_loop(list(), xai_str_set()) -> xai_str_set().
xav_collect_labels_loop(Insts, M) ->
    case (Insts =:= nil orelse Insts =:= []) of
        true -> M;
        false ->
            Ins = al_car(Insts),
            case ((is_list(Ins) andalso Ins =/= []) andalso
                is_number(al_car(Ins)) andalso
                (al_car(Ins) =:= 0) andalso
                al_pairp(al_cdr(Ins))) of
                true -> xav_collect_labels_loop(al_cdr(Insts), al_put(M, xav_lbl_key(al_nth(1, Ins)), true));
                false -> xav_collect_labels_loop(al_cdr(Insts), M)
            end
    end.

%% Collect ONLY valid callable function entry labels (top-level fn name + optional "$u" entry)
%% Check whether a function's instruction list defines a specific label key (e.g. its $u entry).
% -spec xav_fn_has_lbl_loop(list(), string()) -> boolean().
xav_fn_has_lbl_loop(Insts, Key) ->
    case (Insts =:= nil orelse Insts =:= []) of
        true -> nil;
        false ->
            Ins = al_car(Insts),
            case ((is_list(Ins) andalso Ins =/= []) andalso
                is_number(al_car(Ins)) andalso
                (al_car(Ins) =:= 0) andalso
                al_pairp(al_cdr(Ins)) andalso
                (xav_lbl_key(al_nth(1, Ins)) =:= Key)) of
                true -> true;
                false -> xav_fn_has_lbl_loop(al_cdr(Insts), Key)
            end
    end.

%% Record every callable function entry label and its optional $u unchecked entry in a lookup map.
% -spec xav_collect_fn_entries_loop(list(), xai_str_set()) -> xai_str_set().
xav_collect_fn_entries_loop(Fns, M) ->
    case (Fns =:= nil orelse Fns =:= []) of
        true -> M;
        false ->
            Ent = al_car(Fns),
            Fname = al_car(Ent),
            Finsts = al_cdr(Ent),
            M1 = al_put(M, xav_lbl_key(Fname), true),
            Ukey = xav_lbl_key((Fname ++ "$u")),
            M2 = case al_truthy(xav_fn_has_lbl_loop(Finsts, Ukey)) of
                true -> al_put(M1, Ukey, true);
                false -> M1
            end,
            xav_collect_fn_entries_loop(al_cdr(Fns), M2)
    end.

%% Split instruction stream into list of (cons fn-name fn-insts)
% -spec xav_split_fns_loop(list(), any(), list(), list()) -> list().
xav_split_fns_loop(Insts, CurFn, CurAcc, Out) ->
    case (Insts =:= nil orelse Insts =:= []) of
        true ->
            Out2 = case (CurFn =:= nil orelse CurFn =:= []) of
                true -> Out;
                false -> [[CurFn | lists:reverse(CurAcc)] | Out]
            end,
            lists:reverse(Out2);
        false ->
            Ins = al_car(Insts),
            case ((is_list(Ins) andalso Ins =/= []) andalso
                is_number(al_car(Ins)) andalso
                (al_car(Ins) =:= 0) andalso
                al_pairp(al_cdr(Ins)) andalso
                al_truthy(xav_fn_start_label_p(al_nth(1, Ins), CurFn))) of
                true -> Lbl = al_nth(1, Ins),
                Out2_1 = case (CurFn =:= nil orelse CurFn =:= []) of
                    true -> Out;
                    false -> [[CurFn | lists:reverse(CurAcc)] | Out]
                end,
                xav_split_fns_loop(al_cdr(Insts), Lbl, [Ins], Out2_1);
                false -> case (CurFn =:= nil orelse CurFn =:= []) of
                    true -> case ((is_list(Ins) andalso Ins =/= []) andalso
                        is_number(al_car(Ins)) andalso
                        ((al_car(Ins) =:= 50) orelse (al_car(Ins) =:= 51))) of
                        true -> xav_split_fns_loop(al_cdr(Insts), CurFn, CurAcc, Out);
                        false -> xav_split_fns_loop(al_cdr(Insts), "_anon", [Ins], Out)
                    end;
                    false -> xav_split_fns_loop(al_cdr(Insts), CurFn, [Ins | CurAcc], Out)
                end
            end
    end.

%% Partition a flat IR instruction stream into per-function (name . insts) entries.
% -spec xav_split_fns(list()) -> list().
xav_split_fns(Insts) ->
    xav_split_fns_loop(Insts, nil, nil, nil).

%% Pure alias trampoline: only labels / align + single unconditional jmp to an EXTERNAL fn entry or rt_*
% -spec xav_alias_target_loop(list(), xai_str_int_map(), xai_str_set(), any()) -> any().
xav_alias_target_loop(Insts, LocalLbls, FnEntries, SeenJmp) ->
    case (Insts =:= nil orelse Insts =:= []) of
        true ->
            case (SeenJmp =:= nil orelse SeenJmp =:= []) of
                true -> nil;
                false ->
                    K = xav_lbl_key(SeenJmp),
                    case ((not maps:is_key(K, LocalLbls)) andalso
                        (maps:is_key(K, FnEntries) orelse
                            (is_list(SeenJmp) andalso al_truthy(xav_str_starts_with_p(SeenJmp, "rt_"))))) of
                        true -> SeenJmp;
                        false -> nil
                    end
            end;
        false ->
            Ins = al_car(Insts),
            Op = al_car(Ins),
            case ((Op =:= 0) orelse (Op =:= 50) orelse (Op =:= 51)) of
                true -> xav_alias_target_loop(al_cdr(Insts), LocalLbls, FnEntries, SeenJmp);
                false -> case ((SeenJmp =:= nil orelse SeenJmp =:= []) andalso ((Op =:= 7) orelse (Op =:= 8))) of
                    true -> xav_alias_target_loop(al_cdr(Insts), LocalLbls, FnEntries, al_nth(1, Ins));
                    false -> nil
                end
            end
    end.

%% Pre-pass for H2: compute guaranteed minimum MV return count (1..4) per function
% -spec xav_scan_fn_mv_loop(list(), xai_str_set(), any(), any(), integer(), xai_str_list(), boolean()) -> {integer(), xai_str_list()}.
xav_scan_fn_mv_loop(Insts, LocalLbls, Prev2, Prev1, MinRet, TailCals, Dead) ->
    case (Insts =:= nil orelse Insts =:= []) of
        true -> [MinRet | TailCals];
        false ->
            Ins = al_car(Insts),
            Op = case ((is_list(Ins) andalso Ins =/= []) andalso is_number(al_car(Ins))) of
                true -> al_car(Ins);
                false -> -1
            end,
            case (Op =:= 0) of
                true -> xav_scan_fn_mv_loop(al_cdr(Insts), LocalLbls, nil, nil, MinRet, TailCals, nil);
                false -> case al_truthy(Dead) of
                    true -> xav_scan_fn_mv_loop(al_cdr(Insts), LocalLbls, nil, nil, MinRet, TailCals, true);
                    false -> case ((Op =:= 9) andalso al_pairp(al_cdr(Ins)) andalso al_truthy(xav_trap_label_p(al_nth(1, Ins)))) of
                        true -> xav_scan_fn_mv_loop(al_cdr(Insts), LocalLbls, nil, nil, MinRet, TailCals, true);
                        false -> case (Op =:= 21) of
                            true -> IsMv = ((not (Prev1 =:= nil orelse Prev1 =:= [])) andalso
                                (is_list(Prev1) andalso Prev1 =/= []) andalso
                                (al_car(Prev1) =:= 71) andalso
                                (xav_list_len(Prev1) =:= 3) andalso
                                (al_nth(1, Prev1) =:= 216) andalso
                                (al_nth(2, Prev1) =:= 9) andalso
                                (not (Prev2 =:= nil orelse Prev2 =:= [])) andalso
                                (is_list(Prev2) andalso Prev2 =/= []) andalso
                                (al_car(Prev2) =:= 4) andalso
                                (xav_list_len(Prev2) =:= 3) andalso
                                (al_nth(1, Prev2) =:= 9) andalso
                                is_number(al_nth(2, Prev2)) andalso
                                (al_nth(2, Prev2) >= 2)),
                            Rv = case al_truthy(IsMv) of
                                true ->
                                    Nv = al_nth(2, Prev2),
                                    case (Nv > 4) of
                                        true -> 4;
                                        false -> Nv
                                    end;
                                false -> 1
                            end,
                            Mr2 = case (Rv < MinRet) of
                                true -> Rv;
                                false -> MinRet
                            end,
                            xav_scan_fn_mv_loop(al_cdr(Insts), LocalLbls, nil, nil, Mr2, TailCals, true);
                            false -> case ((Op =:= 7) orelse (Op =:= 8)) of
                                true -> Tgt = case al_pairp(al_cdr(Ins)) of
                                    true -> al_nth(1, Ins);
                                    false -> nil
                                end,
                                K = case (Tgt =:= nil orelse Tgt =:= []) of
                                    true -> "";
                                    false -> xav_lbl_key(Tgt)
                                end,
                                case ((Tgt =:= nil orelse Tgt =:= []) orelse
                                    maps:is_key(K, LocalLbls) orelse
                                    al_truthy(xav_trap_label_p(Tgt))) of
                                    true -> xav_scan_fn_mv_loop(al_cdr(Insts), LocalLbls, nil, nil, MinRet, TailCals, true);
                                    false -> case (is_list(Tgt) andalso al_truthy(xav_str_starts_with_p(Tgt, "rt_"))) of
                                        true -> xav_scan_fn_mv_loop(al_cdr(Insts), LocalLbls, nil, nil, 1, TailCals, true);
                                        false -> xav_scan_fn_mv_loop(
                                            al_cdr(Insts),
                                            LocalLbls,
                                            nil,
                                            nil,
                                            MinRet,
                                            [xav_norm_callee_fn(Tgt) | TailCals],
                                            true
                                        )
                                    end
                                end;
                                false -> case (Op =:= 60) of
                                    true -> IsJtbl = case (not (Prev1 =:= nil orelse Prev1 =:= [])) of
                                        true ->
                                            case (is_list(Prev1) andalso Prev1 =/= []) of
                                                true ->
                                                    case (al_car(Prev1) =:= 44) of
                                                        true ->
                                                            case (xav_list_len(Prev1) =:= 4) of
                                                                true ->
                                                                    case (al_nth(1, Prev1) =:= al_nth(1, Ins)) of
                                                                        true ->
                                                                            case (not (Prev2 =:= nil orelse Prev2 =:= [])) of
                                                                                true ->
                                                                                    case (is_list(Prev2) andalso Prev2 =/= []) of
                                                                                        true ->
                                                                                            case (al_car(Prev2) =:= 15) of
                                                                                                true ->
                                                                                                    case (xav_list_len(Prev2) =:= 3) of
                                                                                                        true ->
                                                                                                            case (al_nth(1, Prev2) =:= al_nth(2, Prev1)) of
                                                                                                                true ->
                                                                                                                    case is_list(al_nth(2, Prev2)) of
                                                                                                                        true ->
                                                                                                                            xav_str_contains_p(al_nth(2, Prev2), ".Lctbl_");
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
                                    xav_scan_fn_mv_loop(
                                        al_cdr(Insts),
                                        LocalLbls,
                                        nil,
                                        nil,
                                        case al_truthy(IsJtbl) of
                                            true -> MinRet;
                                            false -> 1
                                        end,
                                        TailCals,
                                        true
                                    );
                                    false -> xav_scan_fn_mv_loop(al_cdr(Insts), LocalLbls, Prev1, Ins, MinRet, TailCals, nil)
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Seed per-function minimum MV return counts and tail-call edges for the H2 MV fixed-point pass.
% -spec xav_seed_mv_info_loop(list(), #{string() => {integer(), xai_str_list()}}, xai_str_int_map(), xai_str_list()) -> list().
xav_seed_mv_info_loop(Fns, Info, Cur, Names) ->
    case (Fns =:= nil orelse Fns =:= []) of
        true -> [Info, Cur, lists:reverse(Names)];
        false ->
            Ent = al_car(Fns),
            Fname = al_car(Ent),
            Finsts = al_cdr(Ent),
            Loc = xav_collect_labels_loop(Finsts, #{}),
            Res = xav_scan_fn_mv_loop(Finsts, Loc, nil, nil, 5, nil, nil),
            Mr = al_car(Res),
            Tcs = al_cdr(Res),
            InitV = case (Mr =:= 5) of
                true ->
                    case (Tcs =:= nil orelse Tcs =:= []) of
                        true -> 1;
                        false -> 4
                    end;
                false -> Mr
            end,
            xav_seed_mv_info_loop(
                al_cdr(Fns),
                al_put(Info, Fname, Res),
                al_put(Cur, Fname, InitV),
                [Fname | Names]
            )
    end.

%% Lower a function's guaranteed MV return count by the minimum across all of its tail callees.
% -spec xav_min_tail_mv_loop(xai_str_list(), xai_str_int_map(), integer()) -> integer().
xav_min_tail_mv_loop(Tcs, Cur, Acc) ->
    case (Tcs =:= nil orelse Tcs =:= []) of
        true -> Acc;
        false ->
            Tv = al_map_get_or(Cur, al_car(Tcs), 1),
            Acc2 = case (Tv < Acc) of
                true -> Tv;
                false -> Acc
            end,
            xav_min_tail_mv_loop(al_cdr(Tcs), Cur, Acc2)
    end.

%% Run one relaxation pass propagating minimum MV return counts across interprocedural tail calls.
% -spec xav_mv_fixpt_pass(xai_str_list(), #{string() => {integer(), xai_str_list()}}, xai_str_int_map(), boolean()) -> any().
xav_mv_fixpt_pass(Names, Info, Cur, Changed) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> {values, Cur, Changed};
        false ->
            Fn = al_car(Names),
            V0 = maps:get(Fn, Cur, nil),
            Tcs = al_cdr(maps:get(Fn, Info, nil)),
            V1 = xav_min_tail_mv_loop(Tcs, Cur, V0),
            case (V1 < V0) of
                true -> xav_mv_fixpt_pass(al_cdr(Names), Info, al_put(Cur, Fn, V1), true);
                false -> xav_mv_fixpt_pass(al_cdr(Names), Info, Cur, Changed)
            end
    end.

%% Iterate MV return-count relaxation until fixed point or iteration cap.
% -spec xav_mv_fixpt_loop(xai_str_list(), #{string() => {integer(), xai_str_list()}}, xai_str_int_map(), integer()) -> xai_str_int_map().
xav_mv_fixpt_loop(Names, Info, Cur, Iters) ->
    case (Iters =< 0) of
        true -> Cur;
        false ->
            {values, Cur2, Ch} = xav_mv_fixpt_pass(Names, Info, Cur, nil),
            case (Ch =:= nil orelse Ch =:= []) of
                true -> Cur2;
                false -> xav_mv_fixpt_loop(Names, Info, Cur2, al_wrap((Iters - 1)))
            end
    end.

%% Compute each function's statically guaranteed minimum MV return count (1..4) for Analysis 5.
% -spec xav_compute_fn_mv_min(list()) -> xai_str_int_map().
xav_compute_fn_mv_min(AllFns) ->
    Seeded = xav_seed_mv_info_loop(AllFns, #{}, #{}, nil),
    Info = al_nth(0, Seeded),
    Cur0 = al_nth(1, Seeded),
    Names = al_nth(2, Seeded),
    xav_mv_fixpt_loop(Names, Info, Cur0, 12).

%% Index function instructions into map (idx -> ins), lbl-to-idx map, local-lbls list, block-starts set
%% Return true if an instruction terminates a basic block (branch, jump, ret, jmp-r, or trap call).
% -spec xav_is_term_inst_p(list()) -> boolean().
xav_is_term_inst_p(Ins) ->
    Op = al_car(Ins),
    case (Op =:= 5) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (Op =:= 6) of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    case (Op =:= 7) of
                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                        _ ->
                            case (Op =:= 8) of
                                AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                _ ->
                                    case (Op =:= 21) of
                                        AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5;
                                        _ ->
                                            case (Op =:= 60) of
                                                AlOr_6 when AlOr_6 =/= nil, AlOr_6 =/= false -> AlOr_6;
                                                _ ->
                                                    case (Op =:= 9) of true -> xav_trap_label_p(al_nth(1, Ins)); false -> nil end
                                            end
                                    end
                            end
                    end
            end
    end.

%% Index a function's label offsets and basic-block leaders in one pass (instruction map is built as an O(1) flat vector).
% -spec xav_index_fn_loop(list(), integer(), xai_str_int_map(), list(), xai_int_set()) -> list().
xav_index_fn_loop(Insts, Idx, L2i, Llist, Bstarts) ->
    case (Insts =:= nil orelse Insts =:= []) of
        true -> [Idx, L2i, lists:reverse(Llist), Bstarts];
        false ->
            Ins = al_car(Insts),
            Op = al_car(Ins),
            Bs1 = case (Idx =:= 0) of
                true -> al_put(Bstarts, 0, true);
                false -> Bstarts
            end,
            IsLbl = (Op =:= 0),
            L2i2 = case al_truthy(IsLbl) of
                true -> al_put(L2i, xav_lbl_key(al_nth(1, Ins)), Idx);
                false -> L2i
            end,
            Llist2 = case al_truthy(IsLbl) of
                true -> [al_nth(1, Ins) | Llist];
                false -> Llist
            end,
            Bs2 = case al_truthy(IsLbl) of
                true -> al_put(Bs1, Idx, true);
                false -> Bs1
            end,
            Bs3 = case (al_truthy(xav_is_term_inst_p(Ins)) andalso (not al_null(al_cdr(Insts)))) of
                true -> al_put(Bs2, al_wrap((Idx + 1)), true);
                false -> Bs2
            end,
            xav_index_fn_loop(al_cdr(Insts), al_wrap((Idx + 1)), L2i2, Llist2, Bs3)
    end.

%% Build O(1) instruction vector, label map, label list, and block-start set for one function.
% -spec xav_index_fn(list()) -> list().
xav_index_fn(Insts) ->
    Res = xav_index_fn_loop(Insts, 0, #{}, nil, #{}),
    [al_nth(0, Res), al_apply(vec, Insts), al_nth(1, Res), al_nth(2, Res), al_nth(3, Res)].

%% Build basic blocks from bstarts over 0..n-1
%% Returns (list nb bmap idx-to-blk) where bmap[b] = (list start end)
% -spec xav_build_blocks_loop(integer(), integer(), xai_int_set(), integer(), integer(), xai_int_list_map(), xai_int_int_map()) -> list().
xav_build_blocks_loop(Idx, N, Bstarts, CurStart, Nb, Bmap, I2b) ->
    case (Idx >= N) of
        true -> case (CurStart < N) of
            true -> [al_wrap((Nb + 1)), al_put(Bmap, Nb, [CurStart, N]), al_put(I2b, CurStart, Nb)];
            false -> [Nb, Bmap, I2b]
        end;
        false -> case ((Idx > CurStart) andalso maps:is_key(Idx, Bstarts)) of
            true -> xav_build_blocks_loop(
                al_wrap((Idx + 1)),
                N,
                Bstarts,
                Idx,
                al_wrap((Nb + 1)),
                al_put(Bmap, Nb, [CurStart, Idx]),
                al_put(I2b, CurStart, Nb)
            );
            false -> xav_build_blocks_loop(al_wrap((Idx + 1)), N, Bstarts, CurStart, Nb, Bmap, I2b)
        end
    end.

%% Map every label key in l2i to its block id
% -spec xav_map_lbls_to_blks(xai_str_list(), xai_str_int_map(), xai_int_int_map(), xai_str_int_map()) -> xai_str_int_map().
xav_map_lbls_to_blks(Ks, L2i, I2b, Out) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Out;
        false ->
            K = al_car(Ks),
            Idx = maps:get(K, L2i, nil),
            Blk = maps:get(Idx, I2b, nil),
            xav_map_lbls_to_blks(al_cdr(Ks), L2i, I2b, al_put(Out, K, Blk))
    end.

%% Check if jmp-r at last-idx is a case jump-table dispatch:
%% Pattern: (15 base "...Lctbl_<tid>") followed by (44 dst base idx) followed by (60 dst)
%% Returns jump-table label string or nil
% -spec xav_jtbl_label_at(xai_inst_vec(), integer(), integer(), integer()) -> any().
xav_jtbl_label_at(Imap, StartIdx, LastIdx, DstReg) ->
    case (al_wrap((LastIdx - StartIdx)) < 2) of
        true -> nil;
        false ->
            I1 = al_at(Imap, al_wrap((LastIdx - 1))),
            I2 = al_at(Imap, al_wrap((LastIdx - 2))),
            case ((al_car(I1) =:= 44) andalso
                (al_nth(1, I1) =:= DstReg) andalso
                (al_car(I2) =:= 15) andalso
                (al_nth(1, I2) =:= al_nth(2, I1)) andalso
                is_list(al_nth(2, I2)) andalso
                al_truthy(xav_str_contains_p(al_nth(2, I2), ".Lctbl_"))) of
                true -> al_nth(2, I2);
                false -> nil
            end
    end.

%% Given tlbl = "<pfx>.Lctbl_<tid>", collect all local block IDs matching "<pfx>.Lcta_<tid>_" or "<pfx>.Lctd_<tid>"
% -spec xav_collect_jtbl_succs_loop(list(), string(), string(), xai_str_int_map(), xai_int_list()) -> xai_int_list().
xav_collect_jtbl_succs_loop(Llist, ArmPfx, DefLbl, L2b, Acc) ->
    case (Llist =:= nil orelse Llist =:= []) of
        true -> Acc;
        false ->
            Lbl = al_car(Llist),
            case (is_list(Lbl) andalso (al_truthy(xav_str_starts_with_p(Lbl, ArmPfx)) orelse (Lbl =:= DefLbl))) of
                true ->
                    B = maps:get(xav_lbl_key(Lbl), L2b, nil),
                    xav_collect_jtbl_succs_loop(al_cdr(Llist), ArmPfx, DefLbl, L2b, [B | Acc]);
                false -> xav_collect_jtbl_succs_loop(al_cdr(Llist), ArmPfx, DefLbl, L2b, Acc)
            end
    end.

%% Resolve a case jump-table label (.Lctbl_<tid>) to all matching local arm (.Lcta_) and default (.Lctd_) blocks.
% -spec xav_jtbl_succs(string(), list(), xai_str_int_map()) -> xai_int_list().
xav_jtbl_succs(Tlbl, Llist, L2b) ->
    Pos = string_find(Tlbl, ".Lctbl_", 0),
    Pfx = al_sub(Tlbl, 0, Pos),
    Tid = al_sub(Tlbl, al_wrap((Pos + 7)), al_len(Tlbl)),
    ArmPfx = (Pfx ++ ".Lcta_" ++ Tid ++ "_"),
    DefLbl = (Pfx ++ ".Lctd_" ++ Tid),
    xav_collect_jtbl_succs_loop(Llist, ArmPfx, DefLbl, L2b, nil).

%% Compute successors of block b: (values succs is-jtbl-p fall-err)
%% Rejects any reachable fallthrough off the end of a function (b == nb - 1)!
% -spec xav_block_succs(integer(), integer(), xai_int_list_map(), xai_inst_vec(), list(), xai_str_int_map(), string()) -> any().
xav_block_succs(B, Nb, Bmap, Imap, Llist, L2b, FnName) ->
    Br = maps:get(B, Bmap, nil),
    S = al_nth(0, Br),
    E = al_nth(1, Br),
    LastIdx = al_wrap((E - 1)),
    Ins = al_at(Imap, LastIdx),
    Op = al_car(Ins),
    HasFall = (al_wrap((B + 1)) < Nb),
    Fall = case al_truthy(HasFall) of
        true -> [al_wrap((B + 1))];
        false -> nil
    end,
    case ((Op =:= 7) orelse (Op =:= 8)) of
        true -> K = xav_lbl_key(al_nth(1, Ins)),
        case maps:is_key(K, L2b) of
            true -> {values, [maps:get(K, L2b, nil)], nil, nil};
            false -> {values, nil, nil, nil}
        end;
        false -> case ((Op =:= 5) orelse (Op =:= 6)) of
            true -> case (not al_truthy(HasFall)) of
                true -> {values, nil, nil, (FnName ++ "@" ++ al_str(LastIdx) ++ ": conditional branch falls off end of function without ret/jmp/trap")};
                false ->
                    K_1 = xav_lbl_key(al_nth(2, Ins)),
                    case maps:is_key(K_1, L2b) of
                        true -> {values, [maps:get(K_1, L2b, nil) | Fall], nil, nil};
                        false -> {values, Fall, nil, nil}
                    end
            end;
            false -> case (Op =:= 21) of
                true -> {values, nil, nil, nil};
                false -> case (Op =:= 60) of
                    true -> Tlbl = xav_jtbl_label_at(Imap, S, LastIdx, al_nth(1, Ins)),
                    case (Tlbl =:= nil orelse Tlbl =:= []) of
                        true -> {values, nil, nil, nil};
                        false ->
                            Js = xav_jtbl_succs(Tlbl, Llist, L2b),
                            case (Js =:= nil orelse Js =:= []) of
                                true -> {values, nil, nil, nil};
                                false -> {values, Js, true, nil}
                            end
                    end;
                    false -> case ((Op =:= 9) andalso al_truthy(xav_trap_label_p(al_nth(1, Ins)))) of
                        true -> {values, nil, nil, nil};
                        false -> case (not al_truthy(HasFall)) of
                            true -> {values, nil, nil, (FnName ++ "@" ++ al_str(LastIdx) ++ ": control falls off end of function without ret/jmp/trap")};
                            false -> {values, Fall, nil, nil}
                        end
                    end
                end
            end
        end
    end.

%% Pack the 9 components of the unified CFG abstract state into a fixed-layout list.
% -spec xav_mk_st(integer(), integer(), integer(), integer(), integer(), integer(), xai_rslots_map(), integer(), integer(), integer()) -> list().
xav_mk_st(Rsp, Nslots, Flags, R12c, R12b, Vk, Rslots, Gcl, Xcl, Nfx) ->
    [Rsp, Nslots, Flags, R12c, R12b, Vk, Rslots, Gcl, Xcl, Nfx].

%% Initial reg-vkind: all 16 GPRs start tagged (1 = 0b01 -> 0x55555555 = 1431655765)
% -spec xav_entry_state() -> list().
xav_entry_state() ->
    xav_mk_st(0, 0, 0, 4096, 0, 1431655765, #{}, 0, 0, 0).

%% Test whether a bit is set in the abstract state's frame/provenance flags word.
% -spec xav_flag_p(integer(), integer()) -> boolean().
xav_flag_p(Flags, Bit) ->
    (not ((Flags band Bit) =:= 0)).

%% Set a bit in the abstract state's frame/provenance flags word.
% -spec xav_flag_set(integer(), integer()) -> integer().
xav_flag_set(Flags, Bit) ->
    (Flags bor Bit).

%% Clear bit(s) in the frame/provenance flags word (bits 0..12; bits 16.. carry the running-count HI, kept).
% -spec xav_flag_clr(integer(), integer()) -> integer().
xav_flag_clr(Flags, Bit) ->
    (Flags band (Bit bxor -1)).

%% Extract the 2-bit value-kind tag (uninit/tagged/raw/any) for a GPR from the packed 32-bit word.
% -spec xav_vk_get(integer(), integer()) -> integer().
xav_vk_get(Vk, R) ->
    ((Vk bsr al_wrap((R bsl 1))) band 3).

%% Update a single GPR's 2-bit value-kind tag inside the packed 32-bit value-kind word.
% -spec xav_vk_set(integer(), integer(), integer()) -> integer().
xav_vk_set(Vk, R, V) ->
    Sh = al_wrap((R bsl 1)),
    Clr = ((al_wrap((3 bsl Sh)) bxor 4294967295) band 4294967295),
    ((Vk band Clr) bor al_wrap(((V band 3) bsl Sh))).

%% Lattice total order: tagged(1) < any(3) < uninit(0) < raw(2)
% -spec xav_vk_rank(integer()) -> integer().
xav_vk_rank(V) ->
    case V of
        1 -> 0;
        3 -> 1;
        0 -> 2;
        _ -> 3
    end.

%% Join two single-register value kinds using the conservative safety lattice (tagged < any < uninit < raw).
% -spec xav_vk_join1(integer(), integer()) -> integer().
xav_vk_join1(A, B) ->
    case (A =:= B) of
        true -> A;
        false -> case (xav_vk_rank(A) >= xav_vk_rank(B)) of
            true -> A;
            false -> B
        end
    end.

%% Pointwise join of 16 two-bit value kinds. The inverted low bit is the high rank bit;
%% the original high bit is the low rank bit. Select the right lane only when its rank is larger.
% -spec xav_vk_join(integer(), integer()) -> integer().
xav_vk_join(V1, V2) ->
    Diff = (V1 bxor V2),
    HiDiff = (Diff band 1431655765),
    RightHiWins = (V1 band HiDiff),
    RightLoWins = ((V2 bsr 1) band (Diff bsr 1)),
    Right = (RightHiWins bor (RightLoWins band (1431655765 bxor HiDiff))),
    Lanes = (Right bor al_wrap((Right bsl 1))),
    (V1 bxor (Lanes band Diff)).

%% Test exact equality of two CFG abstract states to detect worklist fixed-point convergence.
% -spec xav_state_eq_p(list(), list()) -> boolean().
xav_state_eq_p(S1, S2) ->
    ((al_nth(0, S1) =:= al_nth(0, S2)) andalso
        (al_nth(1, S1) =:= al_nth(1, S2)) andalso
        (al_nth(2, S1) =:= al_nth(2, S2)) andalso
        (al_nth(3, S1) =:= al_nth(3, S2)) andalso
        (al_nth(4, S1) =:= al_nth(4, S2)) andalso
        (al_nth(5, S1) =:= al_nth(5, S2)) andalso
        (al_nth(7, S1) =:= al_nth(7, S2)) andalso
        (al_nth(8, S1) =:= al_nth(8, S2)) andalso
        (al_nth(9, S1) =:= al_nth(9, S2)) andalso
        (al_nth(6, S1) =:= al_nth(6, S2))).

%% Merge two abstract states at a CFG join point.
%% Structural frame bits (0..5, 9 = 575) MUST match EXACTLY across incoming edges; counted frames merge to the smaller
%% running GC slot count (xa-gcd-run stores counts per path), while a noalloc (0) count must match exactly.
%% Returns (values ok-p merged-or-err)
% -spec xav_state_merge(list(), list(), string(), integer()) -> any().
xav_state_merge(Old, New, FnName, Blk) ->
    Rsp1 = al_nth(0, Old),
    Rsp2 = al_nth(0, New),
    Ns1 = al_nth(1, Old),
    Ns2 = al_nth(1, New),
    Fl1 = al_nth(2, Old),
    Fl2 = al_nth(2, New),
    case (not (Rsp1 =:= Rsp2)) of
        true -> {values, nil, (FnName ++ " blk#" ++ al_str(Blk) ++ ": stack depth mismatch at merge (" ++ al_str(Rsp1) ++ " vs " ++ al_str(Rsp2) ++ ")")};
        false -> case (not ((Fl1 band 575) =:= (Fl2 band 575))) of
            true -> {values, nil, (FnName ++ " blk#" ++ al_str(Blk) ++ ": frame structural state mismatch at merge (" ++ al_str((Fl1 band 575)) ++ " vs " ++ al_str((Fl2 band 575)) ++ ")")};
            false -> case (al_truthy(xav_flag_p(Fl1, 1)) andalso (not (Ns1 =:= Ns2)) andalso ((Ns1 < 3) orelse (Ns2 < 3))) of
                true -> {values, nil, (FnName ++ " blk#" ++ al_str(Blk) ++ ": frame nslots mismatch at merge (" ++ al_str(Ns1) ++ " vs " ++ al_str(Ns2) ++ ")")};
                false -> StructFl = (Fl1 band 575),
                DirtyFl = ((Fl1 bor Fl2) band 448),
                AndFl = ((Fl1 band Fl2) band 7168),
                Mfl = ((StructFl bor (DirtyFl bor AndFl)) bor al_wrap((case (xav_hi(Fl1) > xav_hi(Fl2)) of
    true -> xav_hi(Fl1);
    false -> xav_hi(Fl2)
end bsl 16))),
                Mr12c = (al_nth(3, Old) band al_nth(3, New)),
                Mr12b = (al_nth(4, Old) band al_nth(4, New)),
                Mvk = xav_vk_join(al_nth(5, Old), al_nth(5, New)),
                Mrslots = xav_rslots_merge(al_nth(6, Old), al_nth(6, New)),
                Mgcl = (al_nth(7, Old) bor al_nth(7, New)),
                Mxcl = (al_nth(8, Old) bor al_nth(8, New)),
                Mnfx = (al_nth(9, Old) bor al_nth(9, New)),
                {values, true, xav_mk_st(
    Rsp1,
    case (Ns2 < Ns1) of
        true -> Ns2;
        false -> Ns1
    end,
    Mfl,
    Mr12c,
    Mr12b,
    Mvk,
    Mrslots,
    Mgcl,
    Mxcl,
    Mnfx
)}
            end
        end
    end.

%% Return (values gpr-reads gpr-writes xmm-reads xmm-writes) bitmasks for instruction
xav_inst_rw_masks(Ins) ->
    Op = al_car(Ins),
    case Op of
        AlCase_1 when AlCase_1 =:= 0; AlCase_1 =:= 5; AlCase_1 =:= 6; AlCase_1 =:= 7; AlCase_1 =:= 8; AlCase_1 =:= 20; AlCase_1 =:= 21; AlCase_1 =:= 46; AlCase_1 =:= 47; AlCase_1 =:= 48; AlCase_1 =:= 49; AlCase_1 =:= 50; AlCase_1 =:= 51; AlCase_1 =:= 75; AlCase_1 =:= 105 -> {values, 0, 0, 0, 0};
        1 -> {values, xav_bit(al_nth(2, Ins)), xav_bit(al_nth(1, Ins)), 0, 0};
        AlCase_2 when AlCase_2 =:= 2; AlCase_2 =:= 14; AlCase_2 =:= 38; AlCase_2 =:= 135 -> {values, xav_bit(al_nth(2, Ins)), xav_bit(al_nth(1, Ins)), 0, 0};
        AlCase_3 when AlCase_3 =:= 3; AlCase_3 =:= 39; AlCase_3 =:= 136 -> {values, (xav_bit(al_nth(1, Ins)) bor xav_bit(al_nth(3, Ins))), 0, 0, 0};
        142 -> {values, xav_bit(al_nth(1, Ins)), 0, 0, 0};
        AlCase_4 when AlCase_4 =:= 4; AlCase_4 =:= 15; AlCase_4 =:= 16; AlCase_4 =:= 70 -> {values, 0, xav_bit(al_nth(1, Ins)), 0, 0};
        9 -> {values, 0, 0, 0, 0};
        AlCase_5 when AlCase_5 =:= 10; AlCase_5 =:= 13 -> {values, xav_bit(al_nth(1, Ins)), 0, 0, 0};
        AlCase_6 when AlCase_6 =:= 11; AlCase_6 =:= 12; AlCase_6 =:= 31; AlCase_6 =:= 32; AlCase_6 =:= 33; AlCase_6 =:= 34; AlCase_6 =:= 35; AlCase_6 =:= 36; AlCase_6 =:= 61; AlCase_6 =:= 62; AlCase_6 =:= 137; AlCase_6 =:= 138 -> B = xav_bit(al_nth(1, Ins)),
        {values, B, B, 0, 0};
        AlCase_7 when AlCase_7 =:= 17; AlCase_7 =:= 71 -> {values, xav_bit(al_nth(2, Ins)), 0, 0, 0};
        18 -> {values, xav_bit(al_nth(1, Ins)), 0, 0, 0};
        19 -> {values, 0, xav_bit(al_nth(1, Ins)), 0, 0};
        AlCase_8 when AlCase_8 =:= 22; AlCase_8 =:= 28 -> {values, (xav_bit(al_nth(1, Ins)) bor xav_bit(al_nth(2, Ins))), 0, 0, 0};
        AlCase_9 when AlCase_9 =:= 24; AlCase_9 =:= 27; AlCase_9 =:= 163 -> D = al_nth(1, Ins),
        S = al_nth(2, Ins),
        case (D =:= S) of
            true -> {values, 0, xav_bit(D), 0, 0};
            false -> {values, (xav_bit(D) bor xav_bit(S)), xav_bit(D), 0, 0}
        end;
        AlCase_10 when AlCase_10 =:= 23; AlCase_10 =:= 25; AlCase_10 =:= 26; AlCase_10 =:= 29; AlCase_10 =:= 30; AlCase_10 =:= 37 -> D_1 = al_nth(1, Ins),
        S_1 = al_nth(2, Ins),
        {values, (xav_bit(D_1) bor xav_bit(S_1)), xav_bit(D_1), 0, 0};
        AlCase_11 when AlCase_11 =:= 40; AlCase_11 =:= 42; AlCase_11 =:= 44; AlCase_11 =:= 120 -> {values, (xav_bit(al_nth(2, Ins)) bor xav_bit(al_nth(3, Ins))), xav_bit(al_nth(1, Ins)), 0, 0};
        AlCase_12 when AlCase_12 =:= 41; AlCase_12 =:= 43; AlCase_12 =:= 45 -> {values, (xav_bit(al_nth(1, Ins)) bor (xav_bit(al_nth(2, Ins)) bor xav_bit(al_nth(3, Ins)))), 0, 0, 0};
        52 -> {values, 1, 4, 0, 0};
        53 -> {values, 1, 2051, 0, 0};
        AlCase_13 when AlCase_13 =:= 54; AlCase_13 =:= 55 -> {values, 194, 194, 0, 0};
        AlCase_14 when AlCase_14 =:= 56; AlCase_14 =:= 69; AlCase_14 =:= 78; AlCase_14 =:= 139 -> {values, xav_bit(al_nth(2, Ins)), xav_bit(al_nth(1, Ins)), 0, 0};
        AlCase_15 when AlCase_15 =:= 57; AlCase_15 =:= 58; AlCase_15 =:= 67 -> {values, (xav_bit(al_nth(1, Ins)) bor 2), xav_bit(al_nth(1, Ins)), 0, 0};
        AlCase_16 when AlCase_16 =:= 59; AlCase_16 =:= 60 -> {values, xav_bit(al_nth(1, Ins)), 0, 0, 0};
        AlCase_17 when AlCase_17 =:= 63; AlCase_17 =:= 64 -> {values, (1 bor xav_bit(al_nth(1, Ins))), 5, 0, 0};
        AlCase_18 when AlCase_18 =:= 65; AlCase_18 =:= 66 -> {values, (5 bor xav_bit(al_nth(1, Ins))), 5, 0, 0};
        68 -> {values, 0, 5, 0, 0};
        AlCase_19 when AlCase_19 =:= 72; AlCase_19 =:= 73 -> {values, (xav_bit(al_nth(1, Ins)) bor xav_bit(al_nth(3, Ins))), xav_bit(al_nth(3, Ins)), 0, 0};
        74 -> {values, (1 bor (xav_bit(al_nth(1, Ins)) bor xav_bit(al_nth(3, Ins)))), 1, 0, 0};
        76 -> D_2 = al_nth(2, Ins),
        S_2 = al_nth(3, Ins),
        {values, (xav_bit(D_2) bor xav_bit(S_2)), xav_bit(D_2), 0, 0};
        77 -> {values, xav_bit(al_nth(2, Ins)), xav_bit(al_nth(1, Ins)), 0, 0};
        AlCase_20 when AlCase_20 =:= 79; AlCase_20 =:= 92 -> {values, xav_bit(al_nth(2, Ins)), 0, 0, xav_bit(al_nth(1, Ins))};
        AlCase_21 when AlCase_21 =:= 80; AlCase_21 =:= 84; AlCase_21 =:= 93; AlCase_21 =:= 132 -> {values, 0, xav_bit(al_nth(1, Ins)), xav_bit(al_nth(2, Ins)), 0};
        AlCase_22 when AlCase_22 =:= 81; AlCase_22 =:= 95; AlCase_22 =:= 97; AlCase_22 =:= 106; AlCase_22 =:= 111; AlCase_22 =:= 114; AlCase_22 =:= 121; AlCase_22 =:= 126; AlCase_22 =:= 127; AlCase_22 =:= 134 -> {values, xav_bit(al_nth(2, Ins)), 0, 0, xav_bit(al_nth(1, Ins))};
        AlCase_23 when AlCase_23 =:= 82; AlCase_23 =:= 83; AlCase_23 =:= 85; AlCase_23 =:= 86; AlCase_23 =:= 87; AlCase_23 =:= 88; AlCase_23 =:= 89; AlCase_23 =:= 99; AlCase_23 =:= 100; AlCase_23 =:= 101; AlCase_23 =:= 102; AlCase_23 =:= 118; AlCase_23 =:= 119; AlCase_23 =:= 153; AlCase_23 =:= 154; AlCase_23 =:= 156; AlCase_23 =:= 157; AlCase_23 =:= 159; AlCase_23 =:= 160 -> D_3 = al_nth(1, Ins),
        S_3 = al_nth(2, Ins),
        {values, 0, 0, (xav_bit(D_3) bor xav_bit(S_3)), xav_bit(D_3)};
        AlCase_24 when AlCase_24 =:= 90; AlCase_24 =:= 94; AlCase_24 =:= 116; AlCase_24 =:= 117; AlCase_24 =:= 133; AlCase_24 =:= 152; AlCase_24 =:= 155 -> {values, 0, 0, xav_bit(al_nth(2, Ins)), xav_bit(al_nth(1, Ins))};
        158 -> D_4 = al_nth(1, Ins),
        S_4 = al_nth(2, Ins),
        {values, 0, 0, (1 bor (xav_bit(D_4) bor xav_bit(S_4))), xav_bit(D_4)};
        91 -> {values, 0, 0, (xav_bit(al_nth(1, Ins)) bor xav_bit(al_nth(2, Ins))), 0};
        AlCase_25 when AlCase_25 =:= 96; AlCase_25 =:= 98; AlCase_25 =:= 107; AlCase_25 =:= 115; AlCase_25 =:= 122; AlCase_25 =:= 128; AlCase_25 =:= 151 -> {values, xav_bit(al_nth(1, Ins)), 0, xav_bit(al_nth(3, Ins)), 0};
        103 -> {values, 3, 15, 0, 0};
        104 -> {values, 2, 5, 0, 0};
        AlCase_26 when AlCase_26 =:= 108; AlCase_26 =:= 109; AlCase_26 =:= 123; AlCase_26 =:= 124; AlCase_26 =:= 129; AlCase_26 =:= 130; AlCase_26 =:= 131 -> {values, 0, 0, (xav_bit(al_nth(2, Ins)) bor xav_bit(al_nth(3, Ins))), xav_bit(al_nth(1, Ins))};
        AlCase_27 when AlCase_27 =:= 110; AlCase_27 =:= 125; AlCase_27 =:= 161; AlCase_27 =:= 162 -> {values, 0, 0, (xav_bit(al_nth(1, Ins)) bor (xav_bit(al_nth(2, Ins)) bor xav_bit(al_nth(3, Ins)))), xav_bit(al_nth(1, Ins))};
        112 -> {values, 0, 0, xav_bit(al_nth(2, Ins)), xav_bit(al_nth(1, Ins))};
        113 -> D_5 = al_nth(1, Ins),
        S1 = al_nth(2, Ins),
        S2 = al_nth(3, Ins),
        case (S1 =:= S2) of
            true -> {values, 0, 0, 0, xav_bit(D_5)};
            false -> {values, 0, 0, (xav_bit(S1) bor xav_bit(S2)), xav_bit(D_5)}
        end;
        AlCase_28 when AlCase_28 =:= 164; AlCase_28 =:= 165; AlCase_28 =:= 166; AlCase_28 =:= 167; AlCase_28 =:= 173 -> {values, 0, 0, xav_bit(al_nth(2, Ins)), xav_bit(al_nth(1, Ins))};
        168 -> D_6 = al_nth(1, Ins),
        S_5 = al_nth(2, Ins),
        case (D_6 =:= S_5) of
            true -> {values, 0, 0, 0, xav_bit(D_6)};
            false -> {values, 0, 0, (xav_bit(D_6) bor xav_bit(S_5)), xav_bit(D_6)}
        end;
        AlCase_29 when AlCase_29 =:= 169; AlCase_29 =:= 170 -> D_7 = al_nth(1, Ins),
        S_6 = al_nth(2, Ins),
        {values, 0, 0, (xav_bit(D_7) bor xav_bit(S_6)), xav_bit(D_7)};
        171 -> {values, xav_bit(al_nth(2, Ins)), 0, 0, xav_bit(al_nth(1, Ins))};
        AlCase_30 when AlCase_30 =:= 172; AlCase_30 =:= 174 -> {values, 0, 0, (xav_bit(al_nth(2, Ins)) bor xav_bit(al_nth(3, Ins))), xav_bit(al_nth(1, Ins))};
        AlCase_31 when AlCase_31 =:= 175; AlCase_31 =:= 176 -> {values, 0, 0, (xav_bit(al_nth(1, Ins)) bor (xav_bit(al_nth(2, Ins)) bor xav_bit(al_nth(3, Ins)))), xav_bit(al_nth(1, Ins))};
        _ -> {values, 0, 0, 0, 0}
    end.

%% Find first set bit index in 16-bit mask (for diagnostic reporting)
% -spec xav_first_bit_loop(integer(), integer()) -> integer().
xav_first_bit_loop(Mask, I) ->
    case (I >= 16) of
        true -> -1;
        false -> case (not ((Mask band al_wrap((1 bsl I))) =:= 0)) of
            true -> I;
            false -> xav_first_bit_loop(Mask, al_wrap((I + 1)))
        end
    end.

%% Check whether [rbp + off] is inside the GC-scanned local slot window [-8*(nslots+1), -40]
% -spec xav_is_gc_slot_p(boolean(), integer(), integer()) -> boolean().
xav_is_gc_slot_p(Framed, Nslots, Off) ->
    case al_truthy(Framed) of
        true ->
            ((Nslots > 3) andalso (Off =< -40) andalso (Off >= al_wrap((-8 * al_wrap((Nslots + 1))))));
        false -> nil
    end.

%% Floor-align signed byte offset to 8-byte slot boundary via two's-complement bitmask
% -spec xav_align_down_8(integer()) -> integer().
xav_align_down_8(X) ->
    (X band -8).

%% Taint every 8-byte GC slot in [gc-lo, -40] overlapping half-open byte range [lo, hi)
% -spec xav_taint_gc_loop(integer(), integer(), xai_rslots_map()) -> xai_rslots_map().
xav_taint_gc_loop(Slot, EndSlot, Rslots) ->
    case (Slot > EndSlot) of
        true -> Rslots;
        false -> xav_taint_gc_loop(al_wrap((Slot + 8)), EndSlot, al_put(Rslots, Slot, true))
    end.

%% Clamp a stack write byte span to the GC-root window and taint every overlapped 8-byte GC slot.
% -spec xav_taint_gc_range(integer(), integer(), integer(), xai_rslots_map()) -> xai_rslots_map().
xav_taint_gc_range(Lo, Hi, GcLo, Rslots) ->
    Alo = case (Lo > GcLo) of
        true -> Lo;
        false -> GcLo
    end,
    Ahi = case (Hi < -32) of
        true -> Hi;
        false -> -32
    end,
    case (Alo >= Ahi) of
        true -> Rslots;
        false ->
            S0 = xav_align_down_8(Alo),
            S1 = xav_align_down_8(al_wrap((Ahi - 1))),
            xav_taint_gc_loop(S0, S1, Rslots)
    end.

%% Taint 8-byte stack slots overlapped by a raw/partial/unaligned store over [lo, hi): fully covered slots become raw (t),
%% while a partially covered 'uninit slot stays 'uninit so its unwritten or stale bytes remain unreadable.
% -spec xav_taint_store_loop(integer(), integer(), integer(), integer(), xai_rslots_map()) -> xai_rslots_map().
xav_taint_store_loop(Slot, EndSlot, Lo, Hi, Rslots) ->
    case (Slot > EndSlot) of
        true -> Rslots;
        false ->
            xav_taint_store_loop(
                al_wrap((Slot + 8)),
                EndSlot,
                Lo,
                Hi,
                case (((Slot < Lo) orelse (al_wrap((Slot + 8)) > Hi)) andalso
                    (maps:get(Slot, Rslots, nil) =:= uninit)) of
                    true -> Rslots;
                    false -> al_put(Rslots, Slot, true)
                end
            )
    end.

%% Clamp a legacy stack store span [lo, hi) to [min(gc-lo, -408), -32) and apply coverage-aware raw tainting.
% -spec xav_taint_store_range(integer(), integer(), integer(), xai_rslots_map()) -> xai_rslots_map().
xav_taint_store_range(Lo, Hi, GcLo, Rslots) ->
    Minlo = case (GcLo < -408) of
        true -> GcLo;
        false -> -408
    end,
    Alo = case (Lo > Minlo) of
        true -> Lo;
        false -> Minlo
    end,
    Ahi = case (Hi < -32) of
        true -> Hi;
        false -> -32
    end,
    case (Alo >= Ahi) of
        true -> Rslots;
        false -> xav_taint_store_loop(xav_align_down_8(Alo), xav_align_down_8(al_wrap((Ahi - 1))), Lo, Hi, Rslots)
    end.

%% Mark the 8-byte stack slots at rbp offsets from OFF down to END (step 8) 'uninit (unknown contents); with KEEP-RAW,
%% slots already known to hold raw values stay raw.
xav_uninit_range_loop(Off, End, Rslots, KeepRaw) ->
    case (Off < End) of
        true -> Rslots;
        false ->
            xav_uninit_range_loop(
                al_wrap((Off - 8)),
                End,
                case (al_truthy(KeepRaw) andalso (maps:get(Off, Rslots, nil) =:= true)) of
                    true -> Rslots;
                    false -> al_put(Rslots, Off, uninit)
                end,
                KeepRaw
            )
    end.

%% Running GC slot counts (xa-gcd-run in the compiler): the slots of rbp-offset range [lo, hi) that lie below the
%% active GC window and no deeper than -408 (slot 49, the deepest running-count slot) become 'uninit: freshly reserved
%% by sub rsp, or left unscanned (possibly stale) across a GC-capable call. A later count store that brings such a
%% slot into the window before it is rewritten is rejected (see xav-count-store).
xav_uninit_below_window(Lo, Hi, Nslots, Rslots, KeepRaw) ->
    Top = case (Nslots > 3) of
        true -> al_wrap((-8 * al_wrap((Nslots + 1))));
        false -> -32
    end,
    H = case (Hi < Top) of
        true -> Hi;
        false -> Top
    end,
    L = case (Lo > -408) of
        true -> Lo;
        false -> -408
    end,
    case (L >= H) of
        true -> Rslots;
        false ->
            xav_uninit_range_loop(
                xav_align_down_8(al_wrap((H - 1))),
                (al_wrap((L + 7)) band -8),
                Rslots,
                KeepRaw
            )
    end.

%% True when the rbp-offset byte range [lo, lo+w) overlaps a frame slot (at or below -40) marked 'uninit: never
%% written since reserved, or left unscanned across a GC-capable call (see xav-uninit-below-window).
xav_uninit_read_p(Rslots, Lo, W) ->
    S = xav_align_down_8(Lo),
    case (S >= al_wrap((Lo + W))) of
        true -> nil;
        false -> case ((S =< -40) andalso (maps:get(S, Rslots, nil) =:= uninit)) of
            true -> true;
            false -> xav_uninit_read_p(Rslots, al_wrap((S + 8)), al_wrap((W - al_wrap((al_wrap((S + 8)) - Lo)))))
        end
    end.

%% Running GC slot counts: bits 16.. of the frame flags word hold HI, the largest count any path into this point may
%% have in [rbp-8], while nslots holds the smallest (xav-state-merge keeps both).
xav_hi(Flags) ->
    (Flags bsr 16).

%% Replace HI in a frame flags word.
xav_hi_set(Flags, H) ->
    ((Flags band 65535) bor al_wrap((H bsl 16))).

%% GC-root window check at a GC call: a raw or nursery-pointer tagged slot below HI (scanned on some path), or an
%% 'uninit slot below LO (scanned on every path), holds a value the GC must not see.
xav_rslots_bad_loop(Ks, Rslots, Framed, Lo, Hi) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> nil;
        false -> case al_truthy(begin
            V = maps:get(al_car(Ks), Rslots, nil),
            case (V =:= nfx) of
                true -> nil;
                false -> case (V =:= uninit) of
                    true -> xav_is_gc_slot_p(Framed, Lo, al_car(Ks));
                    false -> xav_is_gc_slot_p(Framed, Hi, al_car(Ks))
                end
            end
        end) of
            true -> true;
            false -> xav_rslots_bad_loop(al_cdr(Ks), Rslots, Framed, Lo, Hi)
        end
    end.

%% True when a GC call would scan a bad slot (see xav-rslots-bad-loop); HI below LO counts as LO.
xav_rslots_bad_p(Rslots, Framed, Lo, Hi) ->
    H = case (Hi > Lo) of
        true -> Hi;
        false -> Lo
    end,
    case ((not al_truthy(Framed)) orelse (H =< 3) orelse (al_len(Rslots) =:= 0)) of
        true -> nil;
        false -> xav_rslots_bad_loop(maps:keys(Rslots), Rslots, Framed, Lo, H)
    end.

%% Running GC slot count store (142 rbp -8 c) emitted by xa-gcd-run: only inside a counted frame after its prologue,
%% never below the saved callee roots, within the reserved frame, and every slot it brings into the GC window must
%% already hold a GC-safe value (written or nil-filled since it was last left unscanned).
xav_count_store(Ins, St, FnName, Idx) ->
    C = al_nth(3, Ins),
    Rsp = al_nth(0, St),
    Nslots = al_nth(1, St),
    Flags = al_nth(2, St),
    Framed = xav_flag_p(Flags, 1),
    case (not (al_truthy(Framed) andalso al_truthy(xav_flag_p(Flags, 2)) andalso (Nslots >= 3))) of
        true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": GC slot count store outside a counted frame body")};
        false -> case (C < 3) of
            true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": GC slot count " ++ al_str(C) ++ " below the saved callee roots")};
            false -> case (C > 50) of
                true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": GC slot count " ++ al_str(C) ++ " above the running-count limit 50")};
                false -> case (Rsp > al_wrap((-8 * al_wrap((C + 2))))) of
                    true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": GC slot count " ++ al_str(C) ++ " exceeds allocated stack rsp_delta=" ++ al_str(Rsp))};
                    false -> case al_truthy(xav_rslots_has_gc_p(al_nth(6, St), Framed, C)) of
                        true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": GC slot count " ++ al_str(C) ++ " covers a raw/uninit slot")};
                        false -> {values, true, xav_mk_st(
    Rsp,
    C,
    xav_hi_set(Flags, C),
    al_nth(3, St),
    al_nth(4, St),
    al_nth(5, St),
    al_nth(6, St),
    al_nth(7, St),
    al_nth(8, St),
    al_nth(9, St)
), nil}
                    end
                end
            end
        end
    end.

%% Classify memory access via [base+disp] or SIB, returning (values mkind base disp width):
%%   mkind: 0=none, 1=int-load, 2=flt-load, 3=int-store8 (mov-mr), 4=partial/atomic-store,
%%          5=flt/simd-store, 6=sib-load, 7=sib-store
xav_mem_access_info(Ins) ->
    Op = al_car(Ins),
    case Op of
        2 -> {values, 1, al_nth(2, Ins), al_nth(3, Ins), 8};
        135 -> {values, 1, al_nth(2, Ins), al_nth(3, Ins), 4};
        136 -> {values, 4, al_nth(1, Ins), al_nth(2, Ins), 4};
        38 -> {values, 1, al_nth(2, Ins), al_nth(3, Ins), 1};
        81 -> {values, 2, al_nth(2, Ins), al_nth(3, Ins), 16};
        95 -> {values, 2, al_nth(2, Ins), al_nth(3, Ins), 8};
        97 -> {values, 2, al_nth(2, Ins), al_nth(3, Ins), 16};
        106 -> {values, 2, al_nth(2, Ins), al_nth(3, Ins), 32};
        111 -> {values, 2, al_nth(2, Ins), al_nth(3, Ins), 8};
        114 -> {values, 2, al_nth(2, Ins), al_nth(3, Ins), 4};
        121 -> {values, 2, al_nth(2, Ins), al_nth(3, Ins), 32};
        134 -> {values, 2, al_nth(2, Ins), al_nth(3, Ins), 16};
        171 -> {values, 2, al_nth(2, Ins), al_nth(3, Ins), 16};
        126 -> {values, 2, al_nth(2, Ins), al_nth(3, Ins), 4};
        127 -> {values, 2, al_nth(2, Ins), al_nth(3, Ins), 32};
        3 -> {values, 3, al_nth(1, Ins), al_nth(2, Ins), 8};
        142 -> {values, 3, al_nth(1, Ins), al_nth(2, Ins), 8};
        39 -> {values, 4, al_nth(1, Ins), al_nth(2, Ins), 1};
        AlCase_1 when AlCase_1 =:= 72; AlCase_1 =:= 73; AlCase_1 =:= 74 -> {values, 4, al_nth(1, Ins), al_nth(2, Ins), 8};
        96 -> {values, 5, al_nth(1, Ins), al_nth(2, Ins), 8};
        98 -> {values, 5, al_nth(1, Ins), al_nth(2, Ins), 16};
        151 -> {values, 5, al_nth(1, Ins), al_nth(2, Ins), 16};
        107 -> {values, 5, al_nth(1, Ins), al_nth(2, Ins), 32};
        115 -> {values, 5, al_nth(1, Ins), al_nth(2, Ins), 4};
        122 -> {values, 5, al_nth(1, Ins), al_nth(2, Ins), 32};
        128 -> {values, 5, al_nth(1, Ins), al_nth(2, Ins), 32};
        40 -> {values, 6, al_nth(2, Ins), 0, 1};
        42 -> {values, 6, al_nth(2, Ins), 0, 4};
        44 -> {values, 6, al_nth(2, Ins), 0, 8};
        120 -> {values, 6, al_nth(2, Ins), 0, 4};
        41 -> {values, 7, al_nth(1, Ins), 0, 1};
        43 -> {values, 7, al_nth(1, Ins), 0, 4};
        45 -> {values, 7, al_nth(1, Ins), 0, 8};
        _ -> {values, 0, 0, 0, 0}
    end.

%% Check callee-saved (rbp/rbx/r14/r15) / r12 / r13 write rules and update dirty flags + r12 tracking
%% Returns (values ok-p new-flags new-r12c new-r12b err-msg)
xav_check_reg_writes(Ins, Wmask, Rsp, Framed, RbpSaved, Flags, R12c, R12b, FnName, Idx) ->
    Op = al_car(Ins),
    case (not ((Wmask band 8192) =:= 0)) of
        true -> {values, nil, Flags, R12c, R12b, (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden write to nursery limit reg r13")};
        false ->
            W12 = (not ((Wmask band 4096) =:= 0)),
            R12Ok = case (not al_truthy(W12)) of
                true -> true;
                false ->
                    (((Op =:= 11) andalso
                            (al_nth(1, Ins) =:= 12) andalso
                            (al_nth(2, Ins) > 0) andalso
                            ((al_nth(2, Ins) band 7) =:= 0)) orelse
                        ((Op =:= 14) andalso
                            (al_nth(1, Ins) =:= 12) andalso
                            (al_nth(2, Ins) =:= 12) andalso
                            (al_nth(3, Ins) > 0) andalso
                            ((al_nth(3, Ins) band 7) =:= 0)) orelse
                        ((Op =:= 1) andalso
                            (al_nth(1, Ins) =:= 12) andalso
                            (not ((R12b band xav_bit(al_nth(2, Ins))) =:= 0))))
            end,
            case (not al_truthy(R12Ok)) of
                true -> {values, nil, Flags, R12c, R12b, (FnName ++ "@" ++ al_str(Idx) ++ ": unauthorized write to nursery pointer r12")};
                false ->
                    WRbp = (not ((Wmask band 32) =:= 0)),
                    RbpOk = case (not al_truthy(WRbp)) of
                        true -> true;
                        false ->
                            case case (Op =:= 1) of
                                true ->
                                    case (al_nth(1, Ins) =:= 5) of
                                        true ->
                                            case (al_nth(2, Ins) =:= 4) of
                                                true ->
                                                    case (not al_truthy(Framed)) of
                                                        true ->
                                                            case (Rsp =:= -8) of true -> RbpSaved; false -> nil end;
                                                        false -> nil
                                                    end;
                                                false -> nil
                                            end;
                                        false -> nil
                                    end;
                                false -> nil
                            end of
                                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                _ ->
                                    case (Op =:= 19) of
                                        true ->
                                            case (al_nth(1, Ins) =:= 5) of
                                                true ->
                                                    case al_truthy(RbpSaved) of true -> (Rsp =:= -8); false -> nil end;
                                                false -> nil
                                            end;
                                        false -> nil
                                    end
                            end
                    end,
                    case (not al_truthy(RbpOk)) of
                        true -> {values, nil, Flags, R12c, R12b, (FnName ++ "@" ++ al_str(Idx) ++ ": unauthorized write to callee-saved frame pointer rbp")};
                        false ->
                            WCs = (Wmask band 49160),
                            case ((not al_truthy(Framed)) andalso (not (WCs =:= 0))) of
                                true -> {values, nil, Flags, R12c, R12b, (FnName ++ "@" ++ al_str(Idx) ++ ": unframed path clobbers callee-saved reg " ++ xav_reg_name(xav_first_bit_loop(WCs, 0)))};
                                false ->
                                    IsRestRbx = case (Op =:= 2) of
                                        true ->
                                            case (al_nth(1, Ins) =:= 3) of
                                                true ->
                                                    case (al_nth(2, Ins) =:= 5) of
                                                        true ->
                                                            case (al_nth(3, Ins) =:= -16) of true -> xav_flag_p(Flags, 8); false -> nil end;
                                                        false -> nil
                                                    end;
                                                false -> nil
                                            end;
                                        false -> nil
                                    end,
                                    IsRestR14 = case (Op =:= 2) of
                                        true ->
                                            case (al_nth(1, Ins) =:= 14) of
                                                true ->
                                                    case (al_nth(2, Ins) =:= 5) of
                                                        true ->
                                                            case (al_nth(3, Ins) =:= -24) of true -> xav_flag_p(Flags, 16); false -> nil end;
                                                        false -> nil
                                                    end;
                                                false -> nil
                                            end;
                                        false -> nil
                                    end,
                                    IsRestR15 = case (Op =:= 2) of
                                        true ->
                                            case (al_nth(1, Ins) =:= 15) of
                                                true ->
                                                    case (al_nth(2, Ins) =:= 5) of
                                                        true ->
                                                            case (al_nth(3, Ins) =:= -32) of true -> xav_flag_p(Flags, 32); false -> nil end;
                                                        false -> nil
                                                    end;
                                                false -> nil
                                            end;
                                        false -> nil
                                    end,
                                    F1 = case al_truthy(IsRestRbx) of
                                        true -> xav_flag_clr(Flags, 64);
                                        false -> case (not ((Wmask band 8) =:= 0)) of
                                            true -> xav_flag_set(Flags, 64);
                                            false -> Flags
                                        end
                                    end,
                                    F2 = case al_truthy(IsRestR14) of
                                        true -> xav_flag_clr(F1, 128);
                                        false -> case (not ((Wmask band 16384) =:= 0)) of
                                            true -> xav_flag_set(F1, 128);
                                            false -> F1
                                        end
                                    end,
                                    F3 = case al_truthy(IsRestR15) of
                                        true -> xav_flag_clr(F2, 256);
                                        false -> case (not ((Wmask band 32768) =:= 0)) of
                                            true -> xav_flag_set(F2, 256);
                                            false -> F2
                                        end
                                    end,
                                    F4a = case (((Op =:= 4) andalso (al_nth(1, Ins) =:= 10) andalso (al_nth(2, Ins) =:= 1)) orelse
                                        ((Op =:= 70) andalso (al_nth(1, Ins) =:= 10) andalso (al_nth(2, Ins) =:= 216))) of
                                        true -> xav_flag_set(F3, 1024);
                                        false -> case (not ((Wmask band 1024) =:= 0)) of
                                            true -> xav_flag_clr(F3, 1024);
                                            false -> F3
                                        end
                                    end,
                                    F4b = case ((Op =:= 1) andalso
                                        (al_nth(1, Ins) =:= 10) andalso
                                        ((al_nth(2, Ins) =:= 12) orelse
                                            ((al_nth(2, Ins) =:= 0) andalso al_truthy(xav_flag_p(F4a, 4096))))) of
                                        true -> xav_flag_set(F4a, 2048);
                                        false -> case (not ((Wmask band 1024) =:= 0)) of
                                            true -> xav_flag_clr(F4a, 2048);
                                            false -> F4a
                                        end
                                    end,
                                    F4 = case (not ((Wmask band 1) =:= 0)) of
                                        true -> xav_flag_clr(F4b, 4096);
                                        false -> F4b
                                    end,
                                    Notw = ((Wmask bxor 65535) band 65535),
                                    C1 = case al_truthy(W12) of
                                        true -> 4096;
                                        false ->
                                            C0 = ((R12c band Notw) bor 4096),
                                            case ((Op =:= 1) andalso (al_nth(2, Ins) =:= 12)) of
                                                true -> (C0 bor xav_bit(al_nth(1, Ins)));
                                                false -> C0
                                            end
                                    end,
                                    B1 = case al_truthy(W12) of
                                        true -> 0;
                                        false ->
                                            B0 = (R12b band Notw),
                                            case ((Op =:= 14) andalso
                                                (al_nth(2, Ins) =:= 12) andalso
                                                (al_nth(3, Ins) > 0) andalso
                                                ((al_nth(3, Ins) band 7) =:= 0)) of
                                                true -> (B0 bor xav_bit(al_nth(1, Ins)));
                                                false -> case ((Op =:= 11) andalso
                                                    (al_nth(2, Ins) > 0) andalso
                                                    ((al_nth(2, Ins) band 7) =:= 0) andalso
                                                    ((not ((R12c band xav_bit(al_nth(1, Ins))) =:= 0)) orelse
                                                        (not ((R12b band xav_bit(al_nth(1, Ins))) =:= 0)))) of
                                                    true -> (B0 bor xav_bit(al_nth(1, Ins)));
                                                    false -> B0
                                                end
                                            end
                                    end,
                                    {values, true, F4, C1, B1, nil}
                            end
                    end
            end
    end.

%% Downgrade any 'alloc stack markers to plain raw (t) across GC-capable calls (GC may move nursery!)
% -spec xav_rslots_clear_alloc_loop(xai_int_list(), xai_rslots_map(), xai_rslots_map()) -> xai_rslots_map().
xav_rslots_clear_alloc_loop(Ks, Src, Dst) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Dst;
        false ->
            K = al_car(Ks),
            xav_rslots_clear_alloc_loop(
                al_cdr(Ks),
                Src,
                case (maps:get(K, Src, nil) =:= alloc) of
                    true -> al_put(Dst, K, true);
                    false -> Dst
                end
            )
    end.

%% Invalidate nursery-pointer 'alloc stack slot markers across GC-capable calls.
% -spec xav_rslots_clear_alloc(xai_rslots_map()) -> xai_rslots_map().
xav_rslots_clear_alloc(Rslots) ->
    case (al_len(Rslots) =:= 0) of
        true -> Rslots;
        false -> xav_rslots_clear_alloc_loop(maps:keys(Rslots), Rslots, Rslots)
    end.

%% Check whether rslots contains any raw/uninit tainted offset inside GC-root window [-8*(nslots+1), -40]
%% ('nfx marks known non-fixnum tagged values like nil/ptrs, which are valid GC roots!)
% -spec xav_rslots_has_gc_loop(xai_int_list(), xai_rslots_map(), boolean(), integer()) -> boolean().
xav_rslots_has_gc_loop(Ks, Rslots, Framed, Nslots) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> nil;
        false -> case ((not (maps:get(al_car(Ks), Rslots, nil) =:= nfx)) andalso
            al_truthy(xav_is_gc_slot_p(Framed, Nslots, al_car(Ks)))) of
            true -> true;
            false -> xav_rslots_has_gc_loop(al_cdr(Ks), Rslots, Framed, Nslots)
        end
    end.

%% Return true if any tainted raw/uninit slot currently lies within the active GC-root window.
% -spec xav_rslots_has_gc_p(xai_rslots_map(), boolean(), integer()) -> boolean().
xav_rslots_has_gc_p(Rslots, Framed, Nslots) ->
    case ((not al_truthy(Framed)) orelse (Nslots =< 3) orelse (al_len(Rslots) =:= 0)) of
        true -> nil;
        false -> xav_rslots_has_gc_loop(maps:keys(Rslots), Rslots, Framed, Nslots)
    end.

%% Static .rodata object labels that may be tagged immediately after (15 dst lbl) via (11 dst tag).
%% Excludes all defined .text code labels (code-lbls) and xfn_* / xfn:* prefixes so raw code pointers cannot be laundered!
% -spec xav_static_data_tag_p(any(), integer(), xai_str_set()) -> boolean().
xav_static_data_tag_p(Lbl, Tag, CodeLbls) ->
    case ((not is_list(Lbl)) orelse
        ((not (CodeLbls =:= nil orelse CodeLbls =:= [])) andalso
            maps:is_key(xav_lbl_key(Lbl), CodeLbls)) orelse
        al_truthy(xav_str_starts_with_p(Lbl, "xfn_")) orelse
        al_truthy(xav_str_starts_with_p(Lbl, "xfn:")) orelse
        al_truthy(xav_str_contains_p(Lbl, "_xfn_")) orelse
        al_truthy(xav_str_contains_p(Lbl, "_xfn:"))) of
        true -> nil;
        false ->
            case Tag of
                2 -> case xav_str_starts_with_p(Lbl, "xstr_") of
                    AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                    _ ->
                        case xav_str_starts_with_p(Lbl, "xbx_db_") of
                            AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                            _ ->
                                case xav_str_contains_p(Lbl, "_xstr_") of
                                    AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                                    _ ->
                                        xav_str_contains_p(Lbl, "_xbx_db_")
                                end
                        end
                end;
                4 -> case xav_str_starts_with_p(Lbl, "xclo_") of
                    AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                    _ ->
                        case xav_str_starts_with_p(Lbl, "xclo:") of
                            AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5;
                            _ ->
                                case xav_str_starts_with_p(Lbl, "rt_clo_") of
                                    AlOr_6 when AlOr_6 =/= nil, AlOr_6 =/= false -> AlOr_6;
                                    _ ->
                                        case xav_str_contains_p(Lbl, "_xclo_") of
                                            AlOr_7 when AlOr_7 =/= nil, AlOr_7 =/= false -> AlOr_7;
                                            _ ->
                                                xav_str_contains_p(Lbl, "_xclo:")
                                        end
                                end
                        end
                end;
                5 -> case xav_str_starts_with_p(Lbl, "xbx_df64_") of
                    AlOr_8 when AlOr_8 =/= nil, AlOr_8 =/= false -> AlOr_8;
                    _ ->
                        case xav_str_starts_with_p(Lbl, "xbx_dtv_") of
                            AlOr_9 when AlOr_9 =/= nil, AlOr_9 =/= false -> AlOr_9;
                            _ ->
                                case xav_str_contains_p(Lbl, "_xbx_df64_") of
                                    AlOr_10 when AlOr_10 =/= nil, AlOr_10 =/= false -> AlOr_10;
                                    _ ->
                                        xav_str_contains_p(Lbl, "_xbx_dtv_")
                                end
                        end
                end;
                _ -> nil
            end
    end.

%% Known non-fixnum mov-rrip data labels (symbols, empty string, bigints, quoted constants; not xg_* globals)
xav_rrip_nonfx_lbl_p(Lbl) ->
    case is_list(Lbl) of
        true ->
            case (Lbl =:= "rt_val_t") of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case (Lbl =:= "rt_val_empty_str") of
                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                        _ ->
                            case xav_str_starts_with_p(Lbl, "xsym_") of
                                AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                                _ ->
                                    case xav_str_starts_with_p(Lbl, "xbig_") of
                                        AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                        _ ->
                                            case xav_str_starts_with_p(Lbl, "xq_") of
                                                AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5;
                                                _ ->
                                                    case xav_str_contains_p(Lbl, "_xsym_") of
                                                        AlOr_6 when AlOr_6 =/= nil, AlOr_6 =/= false -> AlOr_6;
                                                        _ ->
                                                            case xav_str_contains_p(Lbl, "_xbig_") of
                                                                AlOr_7 when AlOr_7 =/= nil, AlOr_7 =/= false -> AlOr_7;
                                                                _ ->
                                                                    xav_str_contains_p(Lbl, "_xq_")
                                                            end
                                                    end
                                            end
                                    end
                            end
                    end
            end;
        false -> nil
    end.

%% Runtime helpers known to return non-fixnum tagged pointers (never fixnums)
xav_rt_nonfx_ret_p(Tgt) ->
    (is_list(Tgt) andalso
        ((Tgt =:= "rt_b_cons") orelse
            (Tgt =:= "rt_alloc_clo") orelse
            (Tgt =:= "rt_make_clo") orelse
            (Tgt =:= "rt_b_vec") orelse
            (Tgt =:= "rt_b_cat") orelse
            (Tgt =:= "rt_b_str") orelse
            (Tgt =:= "rt_b_list") orelse
            (Tgt =:= "rt_b_map") orelse
            (Tgt =:= "rt_b_f64_box"))).

%% Update reg-vkind, raw-slots, and non-fixnum mask (nfx) for a non-call instruction.
%% raw (2) is STICKY through arithmetic/bitwise/shift/lea/mul ops so raw cannot be laundered to any (3)!
%% Non-fixnum tagged values (nil=7, heap/static pointers) are tracked in nfx so tag-forging ALU ops yield raw (2)!
% -spec xav_update_vkind(list(), any(), integer(), integer(), integer(), boolean(), integer(), integer(), xai_rslots_map(), boolean(), integer(), xai_str_set()) -> any().
xav_update_vkind(Ins, PrevIns, PrevVk, PrevNfx, Rsp, Framed, Nslots, Vk, Rslots, R10Alloc, Nfx, CodeLbls) ->
    Op = al_car(Ins),
    GcLo = al_wrap((-8 * al_wrap((Nslots + 1)))),
    case Op of
        AlCase_1 when AlCase_1 =:= 38; AlCase_1 =:= 40; AlCase_1 =:= 42; AlCase_1 =:= 56; AlCase_1 =:= 69; AlCase_1 =:= 78; AlCase_1 =:= 80; AlCase_1 =:= 84; AlCase_1 =:= 93; AlCase_1 =:= 120; AlCase_1 =:= 132; AlCase_1 =:= 135; AlCase_1 =:= 137; AlCase_1 =:= 138; AlCase_1 =:= 139 -> D = al_nth(1, Ins),
        {values, xav_vk_set(Vk, D, 2), Rslots, xav_nfx_clr(Nfx, D)};
        53 -> {values, xav_vk_set(Vk, 0, 2), Rslots, xav_nfx_clr(Nfx, 0)};
        AlCase_2 when AlCase_2 =:= 35; AlCase_2 =:= 36 -> Dst = al_nth(1, Ins),
        Cnt = al_nth(2, Ins),
        IsPow2Mod = ((Op =:= 35) andalso
            (not (PrevIns =:= nil orelse PrevIns =:= [])) andalso
            (al_car(PrevIns) =:= 34) andalso
            (al_nth(1, PrevIns) =:= Dst) andalso
            (al_nth(2, PrevIns) =:= Cnt) andalso
            (xav_vk_get(PrevVk, Dst) =:= 1) andalso
            (not al_truthy(xav_nfx_p(PrevNfx, Dst)))),
        case (Cnt =:= 0) of
            true -> {values, Vk, Rslots, Nfx};
            false -> case al_truthy(IsPow2Mod) of
                true -> {values, xav_vk_set(Vk, Dst, 1), Rslots, xav_nfx_clr(Nfx, Dst)};
                false -> {values, xav_vk_set(Vk, Dst, 2), Rslots, xav_nfx_clr(Nfx, Dst)}
            end
        end;
        AlCase_3 when AlCase_3 =:= 58; AlCase_3 =:= 67 -> D_1 = al_nth(1, Ins),
        {values, xav_vk_set(Vk, D_1, 2), Rslots, xav_nfx_clr(Nfx, D_1)};
        34 -> Dst_1 = al_nth(1, Ins),
        Cnt_1 = (al_nth(2, Ins) band 63),
        Cur = xav_vk_get(Vk, Dst_1),
        K = case (Cnt_1 =:= 0) of
            true -> Cur;
            false -> case (Cnt_1 >= 3) of
                true -> 1;
                false -> case ((Cur =:= 2) orelse al_truthy(xav_nfx_p(Nfx, Dst_1))) of
                    true -> 2;
                    false -> case (Cur =:= 1) of
                        true -> 1;
                        false -> 3
                    end
                end
            end
        end,
        Nnfx = case (Cnt_1 =:= 0) of
            true -> Nfx;
            false -> xav_nfx_clr(Nfx, Dst_1)
        end,
        {values, xav_vk_set(Vk, Dst_1, K), Rslots, Nnfx};
        52 -> {values, xav_vk_set(Vk, 2, 2), Rslots, xav_nfx_clr(Nfx, 2)};
        AlCase_4 when AlCase_4 =:= 65; AlCase_4 =:= 66; AlCase_4 =:= 68 -> {values, xav_vk_set(xav_vk_set(Vk, 0, 2), 2, 2), Rslots, xav_nfx_clr(xav_nfx_clr(Nfx, 0), 2)};
        77 -> Dst_2 = al_nth(1, Ins),
        Src = al_nth(2, Ins),
        Imm = al_nth(3, Ins),
        Sk = xav_vk_get(Vk, Src),
        K_1 = case ((Imm band 7) =:= 0) of
            true -> 1;
            false -> case ((Sk =:= 2) orelse al_truthy(xav_nfx_p(Nfx, Src))) of
                true -> 2;
                false -> case (Sk =:= 1) of
                    true -> 1;
                    false -> 3
                end
            end
        end,
        {values, xav_vk_set(Vk, Dst_2, K_1), Rslots, xav_nfx_clr(Nfx, Dst_2)};
        4 -> Dst_3 = al_nth(1, Ins),
        Imm_1 = al_nth(2, Ins),
        IsNil = (Imm_1 =:= 7),
        K_2 = case (al_truthy(IsNil) orelse (al_mod(Imm_1, 8) =:= 0)) of
            true -> 1;
            false -> 2
        end,
        {values, xav_vk_set(Vk, Dst_3, K_2), Rslots, xav_nfx_put(Nfx, Dst_3, IsNil)};
        16 -> Dst_4 = al_nth(1, Ins),
        Lbl = al_nth(2, Ins),
        {values, xav_vk_set(Vk, Dst_4, 1), Rslots, xav_nfx_put(Nfx, Dst_4, xav_rrip_nonfx_lbl_p(Lbl))};
        15 -> Dst_5 = al_nth(1, Ins),
        {values, xav_vk_set(Vk, Dst_5, 2), Rslots, xav_nfx_clr(Nfx, Dst_5)};
        14 -> Dst_6 = al_nth(1, Ins),
        Base = al_nth(2, Ins),
        Disp = al_nth(3, Ins),
        Lo = (Disp band 7),
        Bk = xav_vk_get(Vk, Base),
        Bnfx = xav_nfx_p(Nfx, Base),
        IsPtrTag = case ((Base =:= 12) andalso (not (Lo =:= 0))) of
            AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
            _ ->
                case (Base =:= 10) of
                    true ->
                        case (not (Lo =:= 0)) of true -> R10Alloc; false -> nil end;
                    false -> nil
                end
        end,
        K_3 = case al_truthy(IsPtrTag) of
            true -> 1;
            false -> case ((Base =:= 12) andalso (Lo =:= 0)) of
                true -> 2;
                false -> case (Bk =:= 2) of
                    true -> 2;
                    false -> case (not (Lo =:= 0)) of
                        true -> 2;
                        false -> case (al_truthy(Bnfx) andalso (not (Disp =:= 0))) of
                            true -> 2;
                            false -> case (Bk =:= 1) of
                                true -> 1;
                                false -> 3
                            end
                        end
                    end
                end
            end
        end,
        Dnfx = case IsPtrTag of
            AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
            _ ->
                case al_truthy(Bnfx) of true -> ((Disp =:= 0) andalso (not (K_3 =:= 2))); false -> nil end
        end,
        {values, xav_vk_set(Vk, Dst_6, K_3), Rslots, xav_nfx_put(Nfx, Dst_6, Dnfx)};
        1 -> D_2 = al_nth(1, Ins),
        S = al_nth(2, Ins),
        {values, xav_vk_set(Vk, D_2, xav_vk_get(Vk, S)), Rslots, xav_nfx_put(Nfx, D_2, xav_nfx_p(Nfx, S))};
        2 -> Dst_7 = al_nth(1, Ins),
        Base_1 = al_nth(2, Ins),
        Off = al_nth(3, Ins),
        case (al_truthy(Framed) andalso ((Base_1 =:= 5) orelse (Base_1 =:= 4))) of
            true ->
                Roff = case (Base_1 =:= 5) of
                    true -> Off;
                    false -> al_wrap((al_wrap((Rsp + 8)) + Off))
                end,
                case (((Roff band 7) =:= 0) andalso (Roff =< -40)) of
                    true ->
                        Rtag = maps:get(Roff, Rslots, nil),
                        {values, xav_vk_set(
    Vk,
    Dst_7,
    case (Rtag =:= nfx) of
        true -> 1;
        false -> case (Rtag =:= uninit) of
            true -> 3;
            false -> case (not (Rtag =:= nil orelse Rtag =:= [])) of
                true -> 2;
                false -> case al_truthy(xav_is_gc_slot_p(Framed, Nslots, Roff)) of
                    true -> 1;
                    false -> 3
                end
            end
        end
    end
), Rslots, xav_nfx_put(Nfx, Dst_7, (Rtag =:= nfx))};
                    false -> {values, xav_vk_set(Vk, Dst_7, 3), Rslots, xav_nfx_clr(Nfx, Dst_7)}
                end;
            false -> {values, xav_vk_set(Vk, Dst_7, 3), Rslots, xav_nfx_clr(Nfx, Dst_7)}
        end;
        3 -> Base_2 = al_nth(1, Ins),
        Off_1 = al_nth(2, Ins),
        Src_1 = al_nth(3, Ins),
        case (al_truthy(Framed) andalso ((Base_2 =:= 5) orelse (Base_2 =:= 4))) of
            true ->
                Roff_1 = case (Base_2 =:= 5) of
                    true -> Off_1;
                    false -> al_wrap((al_wrap((Rsp + 8)) + Off_1))
                end,
                case (((Roff_1 band 7) =:= 0) andalso (Roff_1 =< -40)) of
                    true -> Sk_1 = xav_vk_get(Vk, Src_1),
                    case ((Sk_1 =:= 2) orelse (Sk_1 =:= 0)) of
                        true -> {values, Vk, al_put(Rslots, Roff_1, true), Nfx};
                        false -> case al_truthy(xav_nfx_p(Nfx, Src_1)) of
                            true -> {values, Vk, al_put(Rslots, Roff_1, nfx), Nfx};
                            false -> {values, Vk, case maps:is_key(Roff_1, Rslots) of
    true -> maps:remove(Roff_1, Rslots);
    false -> Rslots
end, Nfx}
                        end
                    end;
                    false -> {values, Vk, xav_taint_store_range(Roff_1, al_wrap((Roff_1 + 8)), GcLo, Rslots), Nfx}
                end;
            false -> {values, Vk, Rslots, Nfx}
        end;
        142 -> Base_3 = al_nth(1, Ins),
        Off_2 = al_nth(2, Ins),
        Imm_2 = al_nth(3, Ins),
        case (al_truthy(Framed) andalso ((Base_3 =:= 5) orelse (Base_3 =:= 4))) of
            true ->
                Roff_2 = case (Base_3 =:= 5) of
                    true -> Off_2;
                    false -> al_wrap((al_wrap((Rsp + 8)) + Off_2))
                end,
                case (((Roff_2 band 7) =:= 0) andalso (Roff_2 =< -40)) of
                    true -> {values, Vk, case (Imm_2 =:= 7) of
    true -> al_put(Rslots, Roff_2, nfx);
    false -> case ((Imm_2 band 7) =:= 0) of
        true -> case maps:is_key(Roff_2, Rslots) of
            true -> maps:remove(Roff_2, Rslots);
            false -> Rslots
        end;
        false -> al_put(Rslots, Roff_2, true)
    end
end, Nfx};
                    false -> {values, Vk, xav_taint_store_range(Roff_2, al_wrap((Roff_2 + 8)), GcLo, Rslots), Nfx}
                end;
            false -> {values, Vk, Rslots, Nfx}
        end;
        AlCase_5 when AlCase_5 =:= 39; AlCase_5 =:= 136 -> Base_4 = al_nth(1, Ins),
        Off_3 = al_nth(2, Ins),
        Width = case (Op =:= 136) of
            true -> 4;
            false -> 1
        end,
        case (al_truthy(Framed) andalso ((Base_4 =:= 5) orelse (Base_4 =:= 4))) of
            true ->
                Roff_3 = case (Base_4 =:= 5) of
                    true -> Off_3;
                    false -> al_wrap((al_wrap((Rsp + 8)) + Off_3))
                end,
                {values, Vk, xav_taint_store_range(Roff_3, al_wrap((Roff_3 + Width)), GcLo, Rslots), Nfx};
            false -> {values, Vk, Rslots, Nfx}
        end;
        AlCase_6 when AlCase_6 =:= 72; AlCase_6 =:= 73; AlCase_6 =:= 74 -> Base_5 = al_nth(1, Ins),
        Off_4 = al_nth(2, Ins),
        D_3 = case (Op =:= 74) of
            true -> 0;
            false -> al_nth(3, Ins)
        end,
        Nrslots = case (al_truthy(Framed) andalso ((Base_5 =:= 5) orelse (Base_5 =:= 4))) of
            true ->
                Roff_4 = case (Base_5 =:= 5) of
                    true -> Off_4;
                    false -> al_wrap((al_wrap((Rsp + 8)) + Off_4))
                end,
                xav_taint_store_range(Roff_4, al_wrap((Roff_4 + 8)), GcLo, Rslots);
            false -> Rslots
        end,
        {values, xav_vk_set(Vk, D_3, 3), Nrslots, xav_nfx_clr(Nfx, D_3)};
        AlCase_7 when AlCase_7 =:= 96; AlCase_7 =:= 98; AlCase_7 =:= 107; AlCase_7 =:= 115; AlCase_7 =:= 122; AlCase_7 =:= 128; AlCase_7 =:= 151 -> Base_6 = al_nth(1, Ins),
        Off_5 = al_nth(2, Ins),
        Width_1 = case Op of
            115 -> 4;
            96 -> 8;
            AlCase_8 when AlCase_8 =:= 98; AlCase_8 =:= 151 -> 16;
            _ -> 32
        end,
        case (al_truthy(Framed) andalso ((Base_6 =:= 5) orelse (Base_6 =:= 4))) of
            true ->
                Roff_5 = case (Base_6 =:= 5) of
                    true -> Off_5;
                    false -> al_wrap((al_wrap((Rsp + 8)) + Off_5))
                end,
                {values, Vk, xav_taint_store_range(Roff_5, al_wrap((Roff_5 + Width_1)), GcLo, Rslots), Nfx};
            false -> {values, Vk, Rslots, Nfx}
        end;
        AlCase_9 when AlCase_9 =:= 11; AlCase_9 =:= 12; AlCase_9 =:= 32; AlCase_9 =:= 33 -> Dst_8 = al_nth(1, Ins),
        Imm_3 = al_nth(2, Ins),
        Cur_1 = xav_vk_get(Vk, Dst_8),
        Dnfx_1 = xav_nfx_p(Nfx, Dst_8),
        IsStaticTag = case (Op =:= 11) of
            true ->
                case (not (PrevIns =:= nil orelse PrevIns =:= [])) of
                    true ->
                        case (al_car(PrevIns) =:= 15) of
                            true ->
                                case (al_nth(1, PrevIns) =:= Dst_8) of
                                    true ->
                                        xav_static_data_tag_p(al_nth(2, PrevIns), Imm_3, CodeLbls);
                                    false -> nil
                                end;
                            false -> nil
                        end;
                    false -> nil
                end;
            false -> nil
        end,
        IsAllocTag = case (Op =:= 11) of
            true ->
                case (Dst_8 =:= 10) of
                    true ->
                        case al_truthy(R10Alloc) of true -> ((Imm_3 >= 1) andalso (Imm_3 =< 6)); false -> nil end;
                    false -> nil
                end;
            false -> nil
        end,
        K_4 = case (al_truthy(IsStaticTag) orelse al_truthy(IsAllocTag)) of
            true -> 1;
            false -> case (Cur_1 =:= 2) of
                true -> 2;
                false -> case (not ((Imm_3 band 7) =:= 0)) of
                    true -> 2;
                    false -> case (al_truthy(Dnfx_1) andalso (not (Imm_3 =:= 0))) of
                        true -> 2;
                        false -> Cur_1
                    end
                end
            end
        end,
        Nnfx_1 = case (al_truthy(IsStaticTag) orelse al_truthy(IsAllocTag)) of
            true -> xav_nfx_set(Nfx, Dst_8);
            false -> case (al_truthy(Dnfx_1) andalso (Imm_3 =:= 0) andalso (not (K_4 =:= 2))) of
                true -> Nfx;
                false -> xav_nfx_clr(Nfx, Dst_8)
            end
        end,
        {values, xav_vk_set(Vk, Dst_8, K_4), Rslots, Nnfx_1};
        31 -> Dst_9 = al_nth(1, Ins),
        Imm_4 = al_nth(2, Ins),
        K_5 = case ((Imm_4 band 7) =:= 0) of
            true -> 1;
            false -> 2
        end,
        {values, xav_vk_set(Vk, Dst_9, K_5), Rslots, xav_nfx_clr(Nfx, Dst_9)};
        AlCase_10 when AlCase_10 =:= 24; AlCase_10 =:= 27 -> D_4 = al_nth(1, Ins),
        S_1 = al_nth(2, Ins),
        case (D_4 =:= S_1) of
            true -> {values, xav_vk_set(Vk, D_4, 1), Rslots, xav_nfx_clr(Nfx, D_4)};
            false ->
                Dk = xav_vk_get(Vk, D_4),
                Sk_2 = xav_vk_get(Vk, S_1),
                {values, xav_vk_set(
    Vk,
    D_4,
    case ((Dk =:= 2) orelse
        (Sk_2 =:= 2) orelse
        al_truthy(xav_nfx_p(Nfx, D_4)) orelse
        al_truthy(xav_nfx_p(Nfx, S_1))) of
        true -> 2;
        false -> case ((Dk =:= 1) andalso (Sk_2 =:= 1)) of
            true -> 1;
            false -> 3
        end
    end
), Rslots, xav_nfx_clr(Nfx, D_4)}
        end;
        163 -> D_5 = al_nth(1, Ins),
        {values, xav_vk_set(
    Vk,
    D_5,
    case (D_5 =:= al_nth(2, Ins)) of
        true -> 1;
        false -> 2
    end
), Rslots, xav_nfx_clr(Nfx, D_5)};
        AlCase_11 when AlCase_11 =:= 23; AlCase_11 =:= 25; AlCase_11 =:= 26 -> D_6 = al_nth(1, Ins),
        S_2 = al_nth(2, Ins),
        Dk_1 = xav_vk_get(Vk, D_6),
        Sk_3 = xav_vk_get(Vk, S_2),
        {values, xav_vk_set(
    Vk,
    D_6,
    case ((Dk_1 =:= 2) orelse
        (Sk_3 =:= 2) orelse
        al_truthy(xav_nfx_p(Nfx, D_6)) orelse
        al_truthy(xav_nfx_p(Nfx, S_2))) of
        true -> 2;
        false -> case ((Dk_1 =:= 1) andalso (Sk_3 =:= 1)) of
            true -> 1;
            false -> 3
        end
    end
), Rslots, xav_nfx_clr(Nfx, D_6)};
        AlCase_12 when AlCase_12 =:= 29; AlCase_12 =:= 30 -> D_7 = al_nth(1, Ins),
        {values, xav_vk_set(Vk, D_7, 2), Rslots, xav_nfx_clr(Nfx, D_7)};
        37 -> D_8 = al_nth(1, Ins),
        S_3 = al_nth(2, Ins),
        Dk_2 = xav_vk_get(Vk, D_8),
        Sk_4 = xav_vk_get(Vk, S_3),
        IsFxMul = case (not (PrevIns =:= nil orelse PrevIns =:= [])) of
            true ->
                case (al_car(PrevIns) =:= 36) of
                    true ->
                        case (al_nth(2, PrevIns) =:= 3) of
                            true ->
                                case case (al_nth(1, PrevIns) =:= D_8) of
                                    true ->
                                        begin
                                            Pk = xav_vk_get(PrevVk, D_8),
                                            (((Pk =:= 1) orelse (Pk =:= 3)) andalso
                                                (not al_truthy(xav_nfx_p(PrevNfx, D_8))) andalso
                                                ((Sk_4 =:= 1) orelse (Sk_4 =:= 3)) andalso
                                                (not al_truthy(xav_nfx_p(Nfx, S_3))))
                                        end;
                                    false -> nil
                                end of
                                    AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                                    _ ->
                                        case (al_nth(1, PrevIns) =:= S_3) of
                                            true ->
                                                begin
                                                    Pk_1 = xav_vk_get(PrevVk, S_3),
                                                    (((Pk_1 =:= 1) orelse (Pk_1 =:= 3)) andalso
                                                        (not al_truthy(xav_nfx_p(PrevNfx, S_3))) andalso
                                                        ((Dk_2 =:= 1) orelse (Dk_2 =:= 3)) andalso
                                                        (not al_truthy(xav_nfx_p(Nfx, D_8))))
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
        {values, xav_vk_set(
    Vk,
    D_8,
    case al_truthy(IsFxMul) of
        true -> 1;
        false -> case ((Dk_2 =:= 2) orelse
            (Sk_4 =:= 2) orelse
            al_truthy(xav_nfx_p(Nfx, D_8)) orelse
            al_truthy(xav_nfx_p(Nfx, S_3))) of
            true -> 2;
            false -> case ((Dk_2 =:= 1) andalso (Sk_4 =:= 1)) of
                true -> 1;
                false -> 3
            end
        end
    end
), Rslots, xav_nfx_clr(Nfx, D_8)};
        AlCase_13 when AlCase_13 =:= 57; AlCase_13 =:= 61 -> D_9 = al_nth(1, Ins),
        Dk_3 = xav_vk_get(Vk, D_9),
        K_6 = case ((Dk_3 =:= 2) orelse al_truthy(xav_nfx_p(Nfx, D_9))) of
            true -> 2;
            false -> case (Dk_3 =:= 1) of
                true -> 1;
                false -> 3
            end
        end,
        {values, xav_vk_set(Vk, D_9, K_6), Rslots, xav_nfx_clr(Nfx, D_9)};
        62 -> D_10 = al_nth(1, Ins),
        {values, xav_vk_set(Vk, D_10, 2), Rslots, xav_nfx_clr(Nfx, D_10)};
        44 -> D_11 = al_nth(1, Ins),
        {values, xav_vk_set(Vk, D_11, 3), Rslots, xav_nfx_clr(Nfx, D_11)};
        19 -> D_12 = al_nth(1, Ins),
        {values, xav_vk_set(Vk, D_12, 3), Rslots, xav_nfx_clr(Nfx, D_12)};
        70 -> Dst_10 = al_nth(1, Ins),
        Off_6 = al_nth(2, Ins),
        {values, xav_vk_set(
    Vk,
    Dst_10,
    case ((Off_6 >= 232) andalso (Off_6 =< 256)) of
        true -> 1;
        false -> 3
    end
), Rslots, xav_nfx_clr(Nfx, Dst_10)};
        76 -> D_13 = al_nth(2, Ins),
        S_4 = al_nth(3, Ins),
        {values, xav_vk_set(Vk, D_13, xav_vk_join1(xav_vk_get(Vk, D_13), xav_vk_get(Vk, S_4))), Rslots, xav_nfx_put(
    Nfx,
    D_13,
    case xav_nfx_p(Nfx, D_13) of
        AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
        _ ->
            xav_nfx_p(Nfx, S_4)
    end
)};
        AlCase_14 when AlCase_14 =:= 63; AlCase_14 =:= 64 -> R = al_nth(1, Ins),
        K_7 = case ((xav_vk_get(Vk, 0) =:= 2) orelse
            (xav_vk_get(Vk, R) =:= 2) orelse
            al_truthy(xav_nfx_p(Nfx, 0)) orelse
            al_truthy(xav_nfx_p(Nfx, R))) of
            true -> 2;
            false -> 3
        end,
        {values, xav_vk_set(xav_vk_set(Vk, 0, K_7), 2, K_7), Rslots, xav_nfx_clr(xav_nfx_clr(Nfx, 0), 2)};
        104 -> {values, xav_vk_set(xav_vk_set(Vk, 0, 3), 2, 3), Rslots, xav_nfx_clr(xav_nfx_clr(Nfx, 0), 2)};
        103 -> {values, xav_vk_set(xav_vk_set(xav_vk_set(xav_vk_set(Vk, 0, 3), 1, 3), 2, 3), 3, 3), Rslots, (Nfx band 65520)};
        _ -> {values, Vk, Rslots, Nfx}
    end.

%% Detect mv-let guarded cmovge: r10-mv-cnt set AND exact (10 10 K) immediately before (76 "ge" dst src)
% -spec xav_is_mv_guarded_cmov_p(any(), list(), integer()) -> boolean().
xav_is_mv_guarded_cmov_p(PrevIns, Ins, Flags) ->
    case al_truthy(xav_flag_p(Flags, 1024)) of
        true ->
            case (not (PrevIns =:= nil orelse PrevIns =:= [])) of
                true ->
                    case (al_car(PrevIns) =:= 10) of
                        true ->
                            case (al_nth(1, PrevIns) =:= 10) of
                                true ->
                                    case (al_car(Ins) =:= 76) of
                                        true ->
                                            case (al_nth(1, Ins) =:= "ge") of
                                                true ->
                                                    begin
                                                        K = al_nth(2, PrevIns),
                                                        Src = al_nth(3, Ins),
                                                        (((K =:= 2) andalso (Src =:= 2)) orelse
                                                            ((K =:= 3) andalso (Src =:= 1)) orelse
                                                            ((K =:= 4) andalso (Src =:= 8)))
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

%% Step a single instruction on abstract state st.
%% Returns (values ok-p next-st err-msg)
% -spec xav_step_inst(list(), any(), integer(), integer(), list(), string(), integer(), boolean(), xai_str_int_map(), list(), xai_str_int_map(), xai_str_set()) -> any().
xav_step_inst(Ins, PrevIns, PrevVk, PrevNfx, St, FnName, Idx, IsJtblLast, L2b, RtTbls, FnMvMin, CodeLbls) ->
    Op = al_car(Ins),
    Rsp = al_nth(0, St),
    Nslots = al_nth(1, St),
    Flags = al_nth(2, St),
    R12c = al_nth(3, St),
    R12b = al_nth(4, St),
    Vk = al_nth(5, St),
    Rslots = al_nth(6, St),
    Gcl = al_nth(7, St),
    Xcl = al_nth(8, St),
    Nfx = al_nth(9, St),
    Framed = xav_flag_p(Flags, 1),
    ProDone = xav_flag_p(Flags, 2),
    RbpSaved = xav_flag_p(Flags, 4),
    StrictNoalloc = al_nth(0, RtTbls),
    {values, Rmask, Wmask, Xrmask, Xwmask} = xav_inst_rw_masks(Ins),
    EffRmask = case al_truthy(xav_is_mv_guarded_cmov_p(PrevIns, Ins, Flags)) of
        true -> xav_bit(al_nth(2, Ins));
        false -> Rmask
    end,
    BadGpr = (Gcl band EffRmask),
    BadXmm = (Xcl band Xrmask),
    case (not (BadGpr =:= 0)) of
        true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": read of caller-saved GPR " ++ xav_reg_name(xav_first_bit_loop(BadGpr, 0)) ++ " clobbered by prior call")};
        false -> case (not (BadXmm =:= 0)) of
            true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": read of caller-saved xmm" ++ al_str(xav_first_bit_loop(BadXmm, 0)) ++ " clobbered by prior call")};
            false -> case ((Op =:= 142) andalso (al_nth(1, Ins) =:= 5) andalso (al_nth(2, Ins) =:= -8)) of
                true -> xav_count_store(Ins, St, FnName, Idx);
                false -> {values, Mkind, Base, Disp, Width} = xav_mem_access_info(Ins),
                IsWr = ((Mkind =:= 3) orelse (Mkind =:= 4) orelse (Mkind =:= 5)),
                IsFlt = (Mkind =:= 5),
                IsSibWr = (Mkind =:= 7),
                IsBd = ((Mkind >= 1) andalso (Mkind =< 5)),
                RbpOff = case (Base =:= 5) of
                    true -> Disp;
                    false -> al_wrap((al_wrap((Rsp + 8)) + Disp))
                end,
                RbpEnd = al_wrap((RbpOff + Width)),
                GcLo = al_wrap((-8 * al_wrap((Nslots + 1)))),
                Nhi = case (xav_hi(Flags) > Nslots) of
                    true -> xav_hi(Flags);
                    false -> Nslots
                end,
                GcHi = al_wrap((-8 * al_wrap((Nhi + 1)))),
                case (al_truthy(IsSibWr) andalso ((Base =:= 5) orelse (Base =:= 4))) of
                    true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden SIB store with stack/frame pointer base " ++ xav_reg_name(Base))};
                    false -> case (al_truthy(IsBd) andalso (not al_truthy(Framed)) andalso (Base =:= 4) andalso (Disp < 0)) of
                        true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": unframed stack access [rsp+" ++ al_str(Disp) ++ "] below rsp")};
                        false -> case (al_truthy(IsBd) andalso
                            (not al_truthy(Framed)) andalso
                            al_truthy(IsWr) andalso
                            (Base =:= 4) andalso
                            al_truthy(case al_truthy(RbpSaved) of
                                true -> (al_wrap((al_wrap((Rsp + Disp)) + Width)) > -8);
                                false -> (al_wrap((al_wrap((Rsp + Disp)) + Width)) > 0)
                            end)) of
                            true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": unframed write [rsp+" ++ al_str(Disp) ++ "] overlaps saved rbp or caller return address/frame")};
                            false -> case (al_truthy(IsBd) andalso (not al_truthy(Framed)) andalso al_truthy(IsWr) andalso (Base =:= 5)) of
                                true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": unframed write through caller frame pointer [rbp+" ++ al_str(Disp) ++ "]")};
                                false -> case (al_truthy(IsBd) andalso
                                    al_truthy(Framed) andalso
                                    ((Base =:= 5) orelse (Base =:= 4)) andalso
                                    (RbpOff < al_wrap((Rsp + 8)))) of
                                    true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": frame/stack access [" ++ xav_reg_name(Base) ++ "+" ++ al_str(Disp) ++ "] (rbp" ++ al_str(RbpOff) ++ ") below current rsp (min " ++ al_str(al_wrap((Rsp + 8))) ++ ")")};
                                    false -> case (al_truthy(IsBd) andalso
                                        al_truthy(Framed) andalso
                                        al_truthy(IsWr) andalso
                                        ((Base =:= 5) orelse (Base =:= 4)) andalso
                                        (RbpEnd > -32)) of
                                        true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": write [" ++ xav_reg_name(Base) ++ "+" ++ al_str(Disp) ++ "] (width=" ++ al_str(Width) ++ ", rbp" ++ al_str(RbpOff) ++ ".." ++ al_str(RbpEnd) ++ ") overlaps protected frame slot [rbp-32..+inf)")};
                                        false -> case (al_truthy(IsBd) andalso
                                            al_truthy(Framed) andalso
                                            al_truthy(IsFlt) andalso
                                            ((Base =:= 5) orelse (Base =:= 4)) andalso
                                            (Nhi > 3) andalso
                                            (RbpOff < -32) andalso
                                            (RbpEnd > GcHi)) of
                                            true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": unboxed float/SIMD write [" ++ xav_reg_name(Base) ++ "+" ++ al_str(Disp) ++ "] (width=" ++ al_str(Width) ++ ") overlaps GC-root slots")};
                                            false -> case (al_truthy(Framed) andalso
                                                (Op =:= 14) andalso
                                                (al_nth(2, Ins) =:= 5) andalso
                                                (al_nth(3, Ins) =< -40) andalso
                                                (al_nth(3, Ins) < GcLo)) of
                                                true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": address of frame slot [rbp" ++ al_str(al_nth(3, Ins)) ++ "] escapes outside the counted GC window (nslots=" ++ al_str(Nslots) ++ ")")};
                                                false -> case (al_truthy(Framed) andalso
                                                    ((Mkind =:= 1) orelse (Mkind =:= 2)) andalso
                                                    ((Base =:= 5) orelse (Base =:= 4)) andalso
                                                    al_truthy(xav_uninit_read_p(Rslots, RbpOff, Width))) of
                                                    true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": read [" ++ xav_reg_name(Base) ++ "+" ++ al_str(Disp) ++ "] of a frame slot never written or left unscanned across a GC call")};
                                                    false -> {values, WOk, FlW, R12cW, R12bW, WErr} = xav_check_reg_writes(Ins, Wmask, Rsp, Framed, RbpSaved, Flags, R12c, R12b, FnName, Idx),
                                                    case (WOk =:= nil orelse WOk =:= []) of
                                                        true -> {values, nil, St, WErr};
                                                        false ->
                                                            Gcl1 = (Gcl band ((Wmask bxor 65535) band 65535)),
                                                            Xcl1 = (Xcl band ((Xwmask bxor 65535) band 65535)),
                                                            case (Op =:= 18) of
                                                                true -> R = al_nth(1, Ins),
                                                                Nrsp = al_wrap((Rsp - 8)),
                                                                Poff = al_wrap((Nrsp + 8)),
                                                                case ((R =:= 5) andalso (al_truthy(Framed) orelse (not (Rsp =:= 0)) orelse al_truthy(RbpSaved))) of
                                                                    true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": non-canonical push rbp (must occur unframed at rsp_delta=0)")};
                                                                    false -> case (al_truthy(Framed) andalso (not al_truthy(ProDone)) andalso (Rsp =:= -8)) of
                                                                        true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": framed prologue must initialize [rbp-8] nslots via push-i")};
                                                                        false -> case (al_truthy(Framed) andalso
                                                                            (not al_truthy(ProDone)) andalso
                                                                            (not (((R =:= 3) andalso (Rsp =:= -16)) orelse
                                                                                ((R =:= 14) andalso (Rsp =:= -24) andalso al_truthy(xav_flag_p(FlW, 8))) orelse
                                                                                ((R =:= 15) andalso
                                                                                    (Rsp =:= -32) andalso
                                                                                    al_truthy(xav_flag_p(FlW, 8)) andalso
                                                                                    al_truthy(xav_flag_p(FlW, 16)))))) of
                                                                            true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": non-canonical push inside incomplete framed prologue (rsp_delta=" ++ al_str(Rsp) ++ ")")};
                                                                            false -> case (al_truthy(Framed) andalso al_truthy(ProDone) andalso (Poff > -40)) of
                                                                                true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": push overwrites protected frame slot [rbp-32..+inf) (poff=" ++ al_str(Poff) ++ ")")};
                                                                                false -> Nfl = case ((R =:= 5) andalso
                                                                                    (not al_truthy(Framed)) andalso
                                                                                    (Rsp =:= 0) andalso
                                                                                    (not al_truthy(RbpSaved))) of
                                                                                    true -> xav_flag_set(FlW, 4);
                                                                                    false -> case (al_truthy(Framed) andalso (not al_truthy(ProDone)) andalso (R =:= 3) andalso (Rsp =:= -16)) of
                                                                                        true -> xav_flag_set(FlW, 8);
                                                                                        false -> case (al_truthy(Framed) andalso
                                                                                            (not al_truthy(ProDone)) andalso
                                                                                            (R =:= 14) andalso
                                                                                            (Rsp =:= -24) andalso
                                                                                            al_truthy(xav_flag_p(FlW, 8))) of
                                                                                            true -> xav_flag_set(FlW, 16);
                                                                                            false -> case (al_truthy(Framed) andalso
                                                                                                (not al_truthy(ProDone)) andalso
                                                                                                (R =:= 15) andalso
                                                                                                (Rsp =:= -32) andalso
                                                                                                al_truthy(xav_flag_p(FlW, 8)) andalso
                                                                                                al_truthy(xav_flag_p(FlW, 16))) of
                                                                                                true -> xav_flag_set(xav_flag_set(FlW, 32), 2);
                                                                                                false -> FlW
                                                                                            end
                                                                                        end
                                                                                    end
                                                                                end,
                                                                                Nrslots = case (al_truthy(Framed) andalso (Poff =< -40)) of
                                                                                    true ->
                                                                                        Rk = xav_vk_get(Vk, R),
                                                                                        case ((R =:= 10) andalso al_truthy(xav_flag_p(FlW, 2048))) of
                                                                                            true -> al_put(Rslots, Poff, alloc);
                                                                                            false -> case ((Rk =:= 2) orelse (Rk =:= 0)) of
                                                                                                true -> al_put(Rslots, Poff, true);
                                                                                                false -> case al_truthy(xav_nfx_p(Nfx, R)) of
                                                                                                    true -> al_put(Rslots, Poff, nfx);
                                                                                                    false -> case maps:is_key(Poff, Rslots) of
                                                                                                        true -> maps:remove(Poff, Rslots);
                                                                                                        false -> Rslots
                                                                                                    end
                                                                                                end
                                                                                            end
                                                                                        end;
                                                                                    false -> Rslots
                                                                                end,
                                                                                {values, true, xav_mk_st(Nrsp, Nslots, Nfl, R12cW, R12bW, Vk, Nrslots, Gcl1, Xcl1, Nfx), nil}
                                                                            end
                                                                        end
                                                                    end
                                                                end;
                                                                false -> case (Op =:= 20) of
                                                                    true -> Imm = al_nth(1, Ins),
                                                                    Nrsp_1 = al_wrap((Rsp - 8)),
                                                                    Poff_1 = al_wrap((Nrsp_1 + 8)),
                                                                    case (al_truthy(Framed) andalso (not al_truthy(ProDone)) andalso (Rsp =:= -8)) of
                                                                        true -> case (Imm < 0) of
                                                                            true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": negative prologue nslots " ++ al_str(Imm))};
                                                                            false ->
                                                                                Nfl_1 = case (Imm =:= 0) of
                                                                                    true -> xav_flag_set(FlW, 512);
                                                                                    false -> FlW
                                                                                end,
                                                                                {values, true, xav_mk_st(Nrsp_1, Imm, xav_hi_set(Nfl_1, Imm), R12cW, R12bW, Vk, Rslots, Gcl1, Xcl1, Nfx), nil}
                                                                        end;
                                                                        false -> case (al_truthy(Framed) andalso (not al_truthy(ProDone))) of
                                                                            true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": non-canonical push-i inside incomplete framed prologue (rsp_delta=" ++ al_str(Rsp) ++ ")")};
                                                                            false -> case (al_truthy(Framed) andalso al_truthy(ProDone) andalso (Poff_1 > -40)) of
                                                                                true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": push-i overwrites protected frame slot [rbp-32..+inf) (poff=" ++ al_str(Poff_1) ++ ")")};
                                                                                false -> Nrslots_1 = case (al_truthy(Framed) andalso (Poff_1 =< -40)) of
                                                                                    true ->
                                                                                        case (Imm =:= 7) of
                                                                                            true -> al_put(Rslots, Poff_1, nfx);
                                                                                            false -> case (al_mod(Imm, 8) =:= 0) of
                                                                                                true -> case maps:is_key(Poff_1, Rslots) of
                                                                                                    true -> maps:remove(Poff_1, Rslots);
                                                                                                    false -> Rslots
                                                                                                end;
                                                                                                false -> al_put(Rslots, Poff_1, true)
                                                                                            end
                                                                                        end;
                                                                                    false -> Rslots
                                                                                end,
                                                                                {values, true, xav_mk_st(Nrsp_1, Nslots, FlW, R12cW, R12bW, Vk, Nrslots_1, Gcl1, Xcl1, Nfx), nil}
                                                                            end
                                                                        end
                                                                    end;
                                                                    false -> case (Op =:= 19) of
                                                                        true -> R_1 = al_nth(1, Ins),
                                                                        Nrsp_2 = al_wrap((Rsp + 8)),
                                                                        case (R_1 =:= 4) of
                                                                            true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden pop into rsp")};
                                                                            false -> case (Nrsp_2 > 0) of
                                                                                true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": pop underflow (rsp_delta > 0)")};
                                                                                false -> case ((R_1 =:= 5) andalso ((not al_truthy(RbpSaved)) orelse (not (Rsp =:= -8)))) of
                                                                                    true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": non-canonical pop rbp")};
                                                                                    false -> case (al_truthy(Framed) andalso (Nrsp_2 > -40)) of
                                                                                        true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": pop rises into protected frame [rbp-32..+inf)")};
                                                                                        false -> case (al_truthy(RbpSaved) andalso (not (R_1 =:= 5)) andalso (Nrsp_2 > -8)) of
                                                                                            true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": pop rises above saved rbp slot")};
                                                                                            false -> Poff_2 = al_wrap((Rsp + 8)),
                                                                                            Rtag = case (al_truthy(Framed) andalso (Poff_2 =< -40)) of
                                                                                                true -> maps:get(Poff_2, Rslots, nil);
                                                                                                false -> nil
                                                                                            end,
                                                                                            Nfl0 = case (R_1 =:= 5) of
                                                                                                true -> xav_flag_clr(FlW, 63);
                                                                                                false -> FlW
                                                                                            end,
                                                                                            Nfl_2 = case ((R_1 =:= 10) andalso (Rtag =:= alloc)) of
                                                                                                true -> xav_flag_set(Nfl0, 2048);
                                                                                                false -> Nfl0
                                                                                            end,
                                                                                            PopVk = case (Rtag =:= nfx) of
                                                                                                true -> 1;
                                                                                                false -> case (Rtag =:= uninit) of
                                                                                                    true -> 3;
                                                                                                    false -> case (not (Rtag =:= nil orelse Rtag =:= [])) of
                                                                                                        true -> 2;
                                                                                                        false -> 3
                                                                                                    end
                                                                                                end
                                                                                            end,
                                                                                            Nnfx = xav_nfx_put(Nfx, R_1, (Rtag =:= nfx)),
                                                                                            Nrslots_2 = case (al_truthy(Framed) andalso maps:is_key(Poff_2, Rslots)) of
                                                                                                true -> maps:remove(Poff_2, Rslots);
                                                                                                false -> Rslots
                                                                                            end,
                                                                                            Nvk = xav_vk_set(Vk, R_1, PopVk),
                                                                                            {values, true, xav_mk_st(Nrsp_2, Nslots, Nfl_2, R12cW, R12bW, Nvk, Nrslots_2, Gcl1, Xcl1, Nnfx), nil}
                                                                                        end
                                                                                    end
                                                                                end
                                                                            end
                                                                        end;
                                                                        false -> case ((Op =:= 1) andalso (al_nth(1, Ins) =:= 5) andalso (al_nth(2, Ins) =:= 4)) of
                                                                            true -> {values, true, xav_mk_st(Rsp, Nslots, xav_flag_set(FlW, 1), R12cW, R12bW, Vk, Rslots, Gcl1, Xcl1, Nfx), nil};
                                                                            false -> case ((Op =:= 1) andalso (al_nth(1, Ins) =:= 4) andalso (al_nth(2, Ins) =:= 5)) of
                                                                                true -> case (not (al_truthy(Framed) andalso al_truthy(RbpSaved))) of
                                                                                    true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": illegal mov rsp, rbp (requires framed & rbp-saved)")};
                                                                                    false ->
                                                                                        Nfl_3 = xav_flag_clr(FlW, 59),
                                                                                        {values, true, xav_mk_st(-8, Nslots, Nfl_3, R12cW, R12bW, Vk, #{}, Gcl1, Xcl1, Nfx), nil}
                                                                                end;
                                                                                false -> case ((Op =:= 12) andalso (al_nth(1, Ins) =:= 4)) of
                                                                                    true -> K = al_nth(2, Ins),
                                                                                    case (al_truthy(Framed) andalso (not al_truthy(ProDone))) of
                                                                                        true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": sub rsp inside incomplete framed prologue (rsp_delta=" ++ al_str(Rsp) ++ ")")};
                                                                                        false -> case ((K < 0) orelse (not ((K band 7) =:= 0))) of
                                                                                            true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": invalid sub rsp, " ++ al_str(K))};
                                                                                            false -> Nrsp_3 = al_wrap((Rsp - K)),
                                                                                            Nrslots0 = case (al_truthy(Framed) andalso (Nslots > 3)) of
                                                                                                true -> xav_taint_gc_range(al_wrap((Nrsp_3 + 8)), al_wrap((Rsp + 8)), GcLo, Rslots);
                                                                                                false -> Rslots
                                                                                            end,
                                                                                            Nrslots_3 = case al_truthy(Framed) of
                                                                                                true -> xav_uninit_below_window(al_wrap((Nrsp_3 + 8)), al_wrap((Rsp + 8)), Nslots, Nrslots0, nil);
                                                                                                false -> Nrslots0
                                                                                            end,
                                                                                            {values, true, xav_mk_st(Nrsp_3, Nslots, FlW, R12cW, R12bW, Vk, Nrslots_3, Gcl1, Xcl1, Nfx), nil}
                                                                                        end
                                                                                    end;
                                                                                    false -> case ((Op =:= 11) andalso (al_nth(1, Ins) =:= 4)) of
                                                                                        true -> K_1 = al_nth(2, Ins),
                                                                                        Nrsp_4 = al_wrap((Rsp + K_1)),
                                                                                        case ((K_1 < 0) orelse
                                                                                            (not ((K_1 band 7) =:= 0)) orelse
                                                                                            (Nrsp_4 > 0) orelse
                                                                                            (al_truthy(Framed) andalso (Nrsp_4 > -40)) orelse
                                                                                            (al_truthy(RbpSaved) andalso (Nrsp_4 > -8))) of
                                                                                            true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": invalid add rsp, " ++ al_str(K_1))};
                                                                                            false -> {values, true, xav_mk_st(Nrsp_4, Nslots, FlW, R12cW, R12bW, Vk, Rslots, Gcl1, Xcl1, Nfx), nil}
                                                                                        end;
                                                                                        false -> case ((Op =:= 9) orelse (Op =:= 59)) of
                                                                                            true -> Tgt = case (Op =:= 9) of
                                                                                                true -> al_nth(1, Ins);
                                                                                                false -> nil
                                                                                            end,
                                                                                            case ((Rsp > 0) orelse (not ((Rsp band 7) =:= 0))) of
                                                                                                true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": unaligned/positive rsp_delta=" ++ al_str(Rsp) ++ " at call")};
                                                                                                false -> case ((not (Tgt =:= nil orelse Tgt =:= [])) andalso al_truthy(xav_trap_label_p(Tgt))) of
                                                                                                    true -> {values, true, St, nil};
                                                                                                    false -> case ((al_truthy(Framed) orelse al_truthy(RbpSaved)) andalso (not al_truthy(ProDone))) of
                                                                                                        true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": call inside incomplete/torn-down frame prologue")};
                                                                                                        false -> IsF64abiTgt = case (not (Tgt =:= nil orelse Tgt =:= [])) of
                                                                                                            true ->
                                                                                                                xav_str_ends_with_p(Tgt, "$f64");
                                                                                                            false -> nil
                                                                                                        end,
                                                                                                        IsGcCall = ((not al_truthy(IsF64abiTgt)) andalso
                                                                                                            ((Tgt =:= nil orelse Tgt =:= []) orelse (not maps:is_key(Tgt, StrictNoalloc)))),
                                                                                                        case (al_truthy(IsGcCall) andalso (not al_truthy(Framed))) of
                                                                                                            true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": GC-capable call " ++ case (Tgt =:= nil orelse Tgt =:= []) of
    true -> "<indirect>";
    false -> Tgt
end ++ " inside unframed function")};
                                                                                                            false -> case (al_truthy(IsGcCall) andalso
                                                                                                                al_truthy(Framed) andalso
                                                                                                                (Nslots > 0) andalso
                                                                                                                ((Nslots < 3) orelse (Rsp > al_wrap((-8 * al_wrap((Nslots + 2))))))) of
                                                                                                                true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": frame nslots=" ++ al_str(Nslots) ++ " exceeds allocated stack rsp_delta=" ++ al_str(Rsp) ++ " at GC call " ++ case (Tgt =:= nil orelse Tgt =:= []) of
    true -> "<indirect>";
    false -> Tgt
end)};
                                                                                                                false -> case (al_truthy(IsGcCall) andalso
                                                                                                                    al_truthy(Framed) andalso
                                                                                                                    (Nslots > 0) andalso
                                                                                                                    al_truthy(xav_rslots_bad_p(Rslots, Framed, Nslots, Nhi))) of
                                                                                                                    true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": raw/uninit value live in GC-root slot at GC call " ++ case (Tgt =:= nil orelse Tgt =:= []) of
    true -> "<indirect>";
    false -> Tgt
end)};
                                                                                                                    false -> case (al_truthy(IsGcCall) andalso
                                                                                                                        al_truthy(Framed) andalso
                                                                                                                        (Nslots > 0) andalso
                                                                                                                        ((xav_vk_get(Vk, 3) =:= 2) orelse (xav_vk_get(Vk, 14) =:= 2) orelse (xav_vk_get(Vk, 15) =:= 2))) of
                                                                                                                        true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": raw unboxed value live in callee-saved GC root at GC call " ++ case (Tgt =:= nil orelse Tgt =:= []) of
    true -> "<indirect>";
    false -> Tgt
end)};
                                                                                                                        false -> {values, Gset, Gclr, Xset, Xclr} = xav_call_clobber_masks(Tgt, RtTbls, FnMvMin),
                                                                                                                        Ngcl = ((Gcl1 bor Gset) band ((Gclr bxor 65535) band 65535)),
                                                                                                                        Nxcl = ((Xcl1 bor Xset) band ((Xclr bxor 65535) band 65535)),
                                                                                                                        Nfl0_1 = xav_flag_clr(FlW, 7168),
                                                                                                                        Nfl_4 = case (Tgt =:= "rt_alloc") of
                                                                                                                            true -> xav_flag_set(Nfl0_1, 4096);
                                                                                                                            false -> Nfl0_1
                                                                                                                        end,
                                                                                                                        RetVk = case (al_truthy(IsF64abiTgt) orelse al_truthy(xav_rt_i64_unbox_p(Tgt)) orelse (Tgt =:= "rt_alloc")) of
                                                                                                                            true -> 2;
                                                                                                                            false -> 1
                                                                                                                        end,
                                                                                                                        Vk1 = xav_vk_set(Vk, 0, RetVk),
                                                                                                                        IsUserCall = ((not al_truthy(IsF64abiTgt)) andalso
                                                                                                                            ((Tgt =:= nil orelse Tgt =:= []) orelse
                                                                                                                                (Tgt =:= "rt_call_clo") orelse
                                                                                                                                (Tgt =:= "rt_b_apply") orelse
                                                                                                                                (not al_truthy(xav_str_starts_with_p(Tgt, "rt_"))))),
                                                                                                                        Vk2 = case al_truthy(IsUserCall) of
                                                                                                                            true -> xav_vk_set(xav_vk_set(xav_vk_set(Vk1, 2, 1), 1, 1), 8, 1);
                                                                                                                            false -> Vk1
                                                                                                                        end,
                                                                                                                        Nr12c = case al_truthy(IsGcCall) of
                                                                                                                            true -> 4096;
                                                                                                                            false -> ((R12cW band 53256) bor 4096)
                                                                                                                        end,
                                                                                                                        Nr12b = case al_truthy(IsGcCall) of
                                                                                                                            true -> 0;
                                                                                                                            false -> (R12bW band 53256)
                                                                                                                        end,
                                                                                                                        Nrslots0_1 = case al_truthy(IsGcCall) of
                                                                                                                            true -> xav_rslots_clear_alloc(Rslots);
                                                                                                                            false -> Rslots
                                                                                                                        end,
                                                                                                                        Nrslots_4 = case (al_truthy(IsGcCall) andalso al_truthy(Framed) andalso (Nslots >= 3)) of
                                                                                                                            true -> xav_uninit_below_window(al_wrap((Rsp + 8)), -32, Nslots, Nrslots0_1, true);
                                                                                                                            false -> Nrslots0_1
                                                                                                                        end,
                                                                                                                        Nnfx0 = (Nfx band ((Gset bxor 65535) band 65535)),
                                                                                                                        Nnfx_1 = xav_nfx_put(Nnfx0, 0, xav_rt_nonfx_ret_p(Tgt)),
                                                                                                                        {values, true, xav_mk_st(Rsp, Nslots, Nfl_4, Nr12c, Nr12b, Vk2, Nrslots_4, Ngcl, Nxcl, Nnfx_1), nil}
                                                                                                                    end
                                                                                                                end
                                                                                                            end
                                                                                                        end
                                                                                                    end
                                                                                                end
                                                                                            end;
                                                                                            false -> case (Op =:= 21) of
                                                                                                true -> case (not (Rsp =:= 0)) of
                                                                                                    true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": ret with non-zero rsp_delta=" ++ al_str(Rsp))};
                                                                                                    false -> case al_truthy(xav_flag_p(FlW, 4)) of
                                                                                                        true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": ret with saved rbp not popped")};
                                                                                                        false -> case (not ((FlW band 448) =:= 0)) of
                                                                                                            true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": ret with dirty callee-saved reg not restored")};
                                                                                                            false -> case (al_truthy(xav_str_ends_with_p(FnName, "$f64")) andalso (not ((Xcl1 band 1) =:= 0))) of
                                                                                                                true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": ret from $f64 with clobbered xmm0")};
                                                                                                                false -> case ((not al_truthy(xav_str_ends_with_p(FnName, "$f64"))) andalso (not ((Gcl1 band 1) =:= 0))) of
                                                                                                                    true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": ret with clobbered rax")};
                                                                                                                    false -> {values, true, xav_mk_st(Rsp, Nslots, FlW, R12cW, R12bW, Vk, Rslots, Gcl1, Xcl1, Nfx), nil}
                                                                                                                end
                                                                                                            end
                                                                                                        end
                                                                                                    end
                                                                                                end;
                                                                                                false -> case ((Op =:= 7) orelse (Op =:= 8)) of
                                                                                                    true -> Tgt_1 = al_nth(1, Ins),
                                                                                                    case (maps:is_key(xav_lbl_key(Tgt_1), L2b) orelse al_truthy(xav_trap_label_p(Tgt_1))) of
                                                                                                        true -> {values, true, xav_mk_st(Rsp, Nslots, FlW, R12cW, R12bW, Vk, Rslots, Gcl1, Xcl1, Nfx), nil};
                                                                                                        false -> case (not (Rsp =:= 0)) of
                                                                                                            true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": tail jmp to " ++ al_str(Tgt_1) ++ " with non-zero rsp_delta=" ++ al_str(Rsp))};
                                                                                                            false -> case al_truthy(xav_flag_p(FlW, 4)) of
                                                                                                                true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": tail jmp to " ++ al_str(Tgt_1) ++ " with saved rbp not popped")};
                                                                                                                false -> case (not ((FlW band 448) =:= 0)) of
                                                                                                                    true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": tail jmp to " ++ al_str(Tgt_1) ++ " with dirty callee-saved reg not restored")};
                                                                                                                    false -> {values, true, xav_mk_st(Rsp, Nslots, FlW, R12cW, R12bW, Vk, Rslots, Gcl1, Xcl1, Nfx), nil}
                                                                                                                end
                                                                                                            end
                                                                                                        end
                                                                                                    end;
                                                                                                    false -> case (Op =:= 60) of
                                                                                                        true -> case al_truthy(IsJtblLast) of
                                                                                                            true -> {values, true, xav_mk_st(Rsp, Nslots, FlW, R12cW, R12bW, Vk, Rslots, Gcl1, Xcl1, Nfx), nil};
                                                                                                            false -> case (not (Rsp =:= 0)) of
                                                                                                                true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": indirect tail jmp-r with non-zero rsp_delta=" ++ al_str(Rsp))};
                                                                                                                false -> case al_truthy(xav_flag_p(FlW, 4)) of
                                                                                                                    true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": indirect tail jmp-r with saved rbp not popped")};
                                                                                                                    false -> case (not ((FlW band 448) =:= 0)) of
                                                                                                                        true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": indirect tail jmp-r with dirty callee-saved reg not restored")};
                                                                                                                        false -> {values, true, xav_mk_st(Rsp, Nslots, FlW, R12cW, R12bW, Vk, Rslots, Gcl1, Xcl1, Nfx), nil}
                                                                                                                    end
                                                                                                                end
                                                                                                            end
                                                                                                        end;
                                                                                                        false -> case (not ((Wmask band 16) =:= 0)) of
                                                                                                            true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": unauthorized write to stack pointer rsp")};
                                                                                                            false ->
                                                                                                                {values, Nvk_1, Nrslots_5, Nnfx_2} = xav_update_vkind(
                                                                                                                    Ins,
                                                                                                                    PrevIns,
                                                                                                                    PrevVk,
                                                                                                                    PrevNfx,
                                                                                                                    Rsp,
                                                                                                                    Framed,
                                                                                                                    Nhi,
                                                                                                                    Vk,
                                                                                                                    Rslots,
                                                                                                                    xav_flag_p(FlW, 2048),
                                                                                                                    Nfx,
                                                                                                                    CodeLbls
                                                                                                                ),
                                                                                                                {values, true, xav_mk_st(Rsp, Nslots, FlW, R12cW, R12bW, Nvk_1, Nrslots_5, Gcl1, Xcl1, Nnfx_2), nil}
                                                                                                        end
                                                                                                    end
                                                                                                end
                                                                                            end
                                                                                        end
                                                                                    end
                                                                                end
                                                                            end
                                                                        end
                                                                    end
                                                                end
                                                            end
                                                    end
                                                end
                                            end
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

%% Execute all instructions in block b from start..end-1, collecting any catch-handler edges from lea-rip (15)
%% Returns (values ok-p out-st catch-edges err-msg)
% -spec xav_exec_block_loop(integer(), integer(), xai_inst_vec(), list(), string(), boolean(), xai_str_int_map(), list(), xai_str_int_map(), xai_str_set(), xai_edge_list(), any(), integer(), integer()) -> any().
xav_exec_block_loop(Idx, End, Imap, St, FnName, IsJtbl, L2b, RtTbls, FnMvMin, CodeLbls, CatchEdges, PrevIns, PrevVk, PrevNfx) ->
    case (Idx >= End) of
        true -> {values, true, St, CatchEdges, nil};
        false ->
            Ins = al_at(Imap, Idx),
            IsLast = (Idx =:= al_wrap((End - 1))),
            CurVk = al_nth(5, St),
            CurNfx = al_nth(9, St),
            {values, Ok, Nst, Err} = xav_step_inst(
                Ins,
                PrevIns,
                PrevVk,
                PrevNfx,
                St,
                FnName,
                Idx,
                case al_truthy(IsLast) of true -> IsJtbl; false -> nil end,
                L2b,
                RtTbls,
                FnMvMin,
                CodeLbls
            ),
            case (Ok =:= nil orelse Ok =:= []) of
                true -> {values, nil, St, CatchEdges, Err};
                false ->
                    Ce2 = case ((al_car(Ins) =:= 15) andalso maps:is_key(xav_lbl_key(al_nth(2, Ins)), L2b)) of
                        true ->
                            Hblk = maps:get(xav_lbl_key(al_nth(2, Ins)), L2b, nil),
                            Hst = xav_mk_st(
                                al_nth(0, Nst),
                                al_nth(1, Nst),
                                xav_flag_clr(al_nth(2, Nst), 1024),
                                4096,
                                0,
                                xav_vk_set(al_nth(5, Nst), 0, 1),
                                al_nth(6, Nst),
                                4038,
                                65535,
                                (al_nth(9, Nst) band 53256)
                            ),
                            [[Hblk | Hst] | CatchEdges];
                        false -> CatchEdges
                    end,
                    xav_exec_block_loop(
                        al_wrap((Idx + 1)),
                        End,
                        Imap,
                        Nst,
                        FnName,
                        IsJtbl,
                        L2b,
                        RtTbls,
                        FnMvMin,
                        CodeLbls,
                        Ce2,
                        Ins,
                        CurVk,
                        CurNfx
                    )
            end
    end.

%% Propagate state into a list of (blk . st) targets
%% Returns (values ok-p new-in-states new-wl err-msg)
% -spec xav_propagate_edges(xai_edge_list(), xai_state_map(), xai_int_list(), string()) -> any().
xav_propagate_edges(Edges, InStates, Wl, FnName) ->
    case (Edges =:= nil orelse Edges =:= []) of
        true -> {values, true, InStates, Wl, nil};
        false ->
            E = al_car(Edges),
            Tgt = al_car(E),
            St = al_cdr(E),
            case (not maps:is_key(Tgt, InStates)) of
                true -> xav_propagate_edges(al_cdr(Edges), al_put(InStates, Tgt, St), [Tgt | Wl], FnName);
                false ->
                    Prev = maps:get(Tgt, InStates, nil),
                    {values, Ok, Merged} = xav_state_merge(Prev, St, FnName, Tgt),
                    case (Ok =:= nil orelse Ok =:= []) of
                        true -> {values, nil, InStates, Wl, Merged};
                        false -> case al_truthy(xav_state_eq_p(Prev, Merged)) of
                            true -> xav_propagate_edges(al_cdr(Edges), InStates, Wl, FnName);
                            false -> xav_propagate_edges(al_cdr(Edges), al_put(InStates, Tgt, Merged), [Tgt | Wl], FnName)
                        end
                    end
            end
    end.

%% Return a conservative 16-bit superset of all GPRs written by `ins`, failing closed (65535) on calls or unknown ops.
% -spec xav_gpr_write_superset(list()) -> integer().
xav_gpr_write_superset(Ins) ->
    Op = al_car(Ins),
    case Op of
        AlCase_1 when AlCase_1 =:= 9; AlCase_1 =:= 59 -> 65535;
        AlCase_2 when AlCase_2 =:= 18; AlCase_2 =:= 20 -> 16;
        19 -> (xav_bit(al_nth(1, Ins)) bor 16);
        AlCase_3 when AlCase_3 =:= 0; AlCase_3 =:= 3; AlCase_3 =:= 5; AlCase_3 =:= 6; AlCase_3 =:= 7; AlCase_3 =:= 8; AlCase_3 =:= 10; AlCase_3 =:= 13; AlCase_3 =:= 17; AlCase_3 =:= 21; AlCase_3 =:= 22; AlCase_3 =:= 28; AlCase_3 =:= 39; AlCase_3 =:= 41; AlCase_3 =:= 43; AlCase_3 =:= 45; AlCase_3 =:= 46; AlCase_3 =:= 47; AlCase_3 =:= 48; AlCase_3 =:= 49; AlCase_3 =:= 50; AlCase_3 =:= 51; AlCase_3 =:= 60; AlCase_3 =:= 71; AlCase_3 =:= 75; AlCase_3 =:= 79; AlCase_3 =:= 81; AlCase_3 =:= 82; AlCase_3 =:= 83; AlCase_3 =:= 85; AlCase_3 =:= 86; AlCase_3 =:= 87; AlCase_3 =:= 88; AlCase_3 =:= 89; AlCase_3 =:= 90; AlCase_3 =:= 91; AlCase_3 =:= 92; AlCase_3 =:= 94; AlCase_3 =:= 95; AlCase_3 =:= 96; AlCase_3 =:= 97; AlCase_3 =:= 98; AlCase_3 =:= 99; AlCase_3 =:= 100; AlCase_3 =:= 101; AlCase_3 =:= 102; AlCase_3 =:= 105; AlCase_3 =:= 106; AlCase_3 =:= 107; AlCase_3 =:= 108; AlCase_3 =:= 109; AlCase_3 =:= 110; AlCase_3 =:= 111; AlCase_3 =:= 112; AlCase_3 =:= 113; AlCase_3 =:= 114; AlCase_3 =:= 115; AlCase_3 =:= 116; AlCase_3 =:= 117; AlCase_3 =:= 118; AlCase_3 =:= 119; AlCase_3 =:= 121; AlCase_3 =:= 122; AlCase_3 =:= 123; AlCase_3 =:= 124; AlCase_3 =:= 125; AlCase_3 =:= 126; AlCase_3 =:= 127; AlCase_3 =:= 128; AlCase_3 =:= 129; AlCase_3 =:= 130; AlCase_3 =:= 131; AlCase_3 =:= 133; AlCase_3 =:= 134; AlCase_3 =:= 136; AlCase_3 =:= 142; AlCase_3 =:= 144; AlCase_3 =:= 150; AlCase_3 =:= 151; AlCase_3 =:= 152; AlCase_3 =:= 153; AlCase_3 =:= 154; AlCase_3 =:= 155; AlCase_3 =:= 156; AlCase_3 =:= 157; AlCase_3 =:= 158; AlCase_3 =:= 159; AlCase_3 =:= 160; AlCase_3 =:= 161; AlCase_3 =:= 162 -> 0;
        _ -> {values, _R, Wm, _Xr, _Xw} = xav_amir_rw_masks(Ins),
        case (Wm =:= 0) of
            true -> 65535;
            false -> Wm
        end
    end.

%% Assign fresh distinct value IDs to every GPR bit set in `wmask`, returning `(values new-vids new-nid)`.
% -spec xav_vid_kill_mask(xai_int_int_map(), integer(), integer(), integer()) -> any().
xav_vid_kill_mask(Vids, Wmask, R, Nid) ->
    case (R >= 16) of
        true -> {values, Vids, Nid};
        false -> case (not ((Wmask band xav_bit(R)) =:= 0)) of
            true -> xav_vid_kill_mask(al_put(Vids, R, Nid), Wmask, al_wrap((R + 1)), al_wrap((Nid + 1)));
            false -> xav_vid_kill_mask(Vids, Wmask, al_wrap((R + 1)), Nid)
        end
    end.

%% Forward-simulate intra-block register copy equivalence over `[idx, limit)` where equal IDs guarantee bit-identical 64-bit GPR contents.
% -spec xav_vid_sim_loop(xai_inst_vec(), integer(), integer(), xai_int_int_map(), integer()) -> xai_int_int_map().
xav_vid_sim_loop(Imap, Idx, Limit, Vids, Nid) ->
    case (Idx >= Limit) of
        true -> Vids;
        false ->
            Ins = al_at(Imap, Idx),
            Op = al_car(Ins),
            case (Op =:= 1) of
                true ->
                    D = al_nth(1, Ins),
                    S = al_nth(2, Ins),
                    xav_vid_sim_loop(Imap, al_wrap((Idx + 1)), Limit, al_put(Vids, D, al_map_get_or(Vids, S, S)), Nid);
                false ->
                    Wm = xav_gpr_write_superset(Ins),
                    case (Wm =:= 0) of
                        true -> xav_vid_sim_loop(Imap, al_wrap((Idx + 1)), Limit, Vids, Nid);
                        false -> case (Wm =:= 65535) of
                            true -> xav_vid_sim_loop(Imap, al_wrap((Idx + 1)), Limit, #{}, 16);
                            false -> {values, V2, Nid2} = xav_vid_kill_mask(Vids, Wm, 0, Nid),
                            xav_vid_sim_loop(Imap, al_wrap((Idx + 1)), Limit, V2, Nid2)
                        end
                    end
            end
    end.

%% Collect the 16-bit mask of all GPRs whose simulated value ID equals `v1` or `v2`.
% -spec xav_vid_match_mask_loop(xai_int_int_map(), integer(), integer(), integer(), integer()) -> integer().
xav_vid_match_mask_loop(Vids, V1, V2, R, Acc) ->
    case (R >= 16) of
        true -> Acc;
        false ->
            Vr = al_map_get_or(Vids, R, R),
            xav_vid_match_mask_loop(
                Vids,
                V1,
                V2,
                al_wrap((R + 1)),
                case ((Vr =:= V1) orelse (Vr =:= V2)) of
                    true -> (Acc bor xav_bit(R));
                    false -> Acc
                end
            )
    end.

%% Identify a fixnum tag-guard exit on basic block `[s, e)` proving `(reg & 7) == 0` along a single outgoing edge.
%% Handles `(5|6 "ne"|"e" tgt)` preceded by `[or tr r2] (13 tr 7)` or `[or tmp r2] (31 tmp 7) (28 tmp tmp | 10 tmp 0)`.
%% Returns `(values fx-blk fx-mask)` where `fx-blk` is the ZF=1 successor block ID (`-1` if none).
% -spec xav_fx_guard_edge(xai_inst_vec(), integer(), integer(), xai_str_int_map(), integer()) -> any().
xav_fx_guard_edge(Imap, S, E, L2b, FallBlk) ->
    I0 = al_wrap((E - 1)),
    case (I0 < al_wrap((S + 1))) of
        true -> {values, -1, 0};
        false ->
            Ins0 = al_at(Imap, I0),
            Op0 = al_car(Ins0),
            FxBlk = case (not ((Op0 =:= 5) orelse (Op0 =:= 6))) of
                true -> -1;
                false ->
                    Cc = al_nth(1, Ins0),
                    Tgt = al_nth(2, Ins0),
                    case (Cc =:= "ne") of
                        true -> case (al_truthy(xav_trap_label_p(Tgt)) orelse
                            al_truthy(begin
                                Tk = xav_lbl_key(Tgt),
                                (maps:is_key(Tk, L2b) andalso (not (maps:get(Tk, L2b, nil) =:= FallBlk)))
                            end)) of
                            true -> FallBlk;
                            false -> -1
                        end;
                        false -> case (Cc =:= "e") of
                            true -> Tk_1 = xav_lbl_key(Tgt),
                            case (maps:is_key(Tk_1, L2b) andalso (not (maps:get(Tk_1, L2b, nil) =:= FallBlk))) of
                                true -> maps:get(Tk_1, L2b, nil);
                                false -> -1
                            end;
                            false -> -1
                        end
                    end
            end,
            case (FxBlk < 0) of
                true -> {values, -1, 0};
                false ->
                    Ins1 = al_at(Imap, al_wrap((I0 - 1))),
                    case ((al_car(Ins1) =:= 13) andalso (al_nth(2, Ins1) =:= 7)) of
                        true -> Tr = al_nth(1, Ins1),
                        case ((al_wrap((I0 - 2)) >= S) andalso
                            al_truthy(begin
                                Ins2 = al_at(Imap, al_wrap((I0 - 2))),
                                ((al_car(Ins2) =:= 25) andalso (al_nth(1, Ins2) =:= Tr))
                            end)) of
                            true ->
                                Ins2_1 = al_at(Imap, al_wrap((I0 - 2))),
                                R2 = al_nth(2, Ins2_1),
                                Vids = xav_vid_sim_loop(Imap, S, al_wrap((I0 - 2)), #{}, 16),
                                V1 = al_map_get_or(Vids, Tr, Tr),
                                V2 = al_map_get_or(Vids, R2, R2),
                                {values, FxBlk, xav_vid_match_mask_loop(Vids, V1, V2, 0, 0)};
                            false ->
                                Vids_1 = xav_vid_sim_loop(Imap, S, al_wrap((I0 - 1)), #{}, 16),
                                V1_1 = al_map_get_or(Vids_1, Tr, Tr),
                                {values, FxBlk, xav_vid_match_mask_loop(Vids_1, V1_1, V1_1, 0, 0)}
                        end;
                        false -> case ((I0 >= al_wrap((S + 2))) andalso
                            (((al_car(Ins1) =:= 28) andalso (al_nth(1, Ins1) =:= al_nth(2, Ins1))) orelse
                                ((al_car(Ins1) =:= 10) andalso (al_nth(2, Ins1) =:= 0))) andalso
                            al_truthy(begin
                                Ins2_2 = al_at(Imap, al_wrap((I0 - 2))),
                                ((al_car(Ins2_2) =:= 31) andalso
                                    (al_nth(1, Ins2_2) =:= al_nth(1, Ins1)) andalso
                                    (al_nth(2, Ins2_2) =:= 7))
                            end)) of
                            true -> Tmp = al_nth(1, al_at(Imap, al_wrap((I0 - 2)))),
                            case ((al_wrap((I0 - 3)) >= S) andalso
                                al_truthy(begin
                                    Ins3 = al_at(Imap, al_wrap((I0 - 3))),
                                    ((al_car(Ins3) =:= 25) andalso (al_nth(1, Ins3) =:= Tmp))
                                end)) of
                                true ->
                                    Ins3_1 = al_at(Imap, al_wrap((I0 - 3))),
                                    R2_1 = al_nth(2, Ins3_1),
                                    Vids_2 = xav_vid_sim_loop(Imap, S, al_wrap((I0 - 3)), #{}, 16),
                                    V1_2 = al_map_get_or(Vids_2, Tmp, Tmp),
                                    V2_1 = al_map_get_or(Vids_2, R2_1, R2_1),
                                    {values, FxBlk, xav_vid_match_mask_loop(Vids_2, V1_2, V2_1, 0, 0)};
                                false ->
                                    Vids_3 = xav_vid_sim_loop(Imap, S, al_wrap((I0 - 2)), #{}, 16),
                                    V1_3 = al_map_get_or(Vids_3, Tmp, Tmp),
                                    {values, FxBlk, xav_vid_match_mask_loop(Vids_3, V1_3, V1_3, 0, 0)}
                            end;
                            false -> {values, -1, 0}
                        end
                    end
            end
    end.

%% Pair CFG successors with the outgoing state, clearing proven-fixnum `nfx` bits along the ZF=1 edge (`fx-blk`).
% -spec xav_pair_succs_fx(xai_int_list(), list(), integer(), integer(), xai_edge_list()) -> xai_edge_list().
xav_pair_succs_fx(Succs, St, FxBlk, FxClr, Acc) ->
    case (Succs =:= nil orelse Succs =:= []) of
        true -> Acc;
        false ->
            Sb = al_car(Succs),
            Est = case ((not (FxClr =:= 0)) andalso (Sb =:= FxBlk)) of
                true ->
                    xav_mk_st(
                        al_nth(0, St),
                        al_nth(1, St),
                        al_nth(2, St),
                        al_nth(3, St),
                        al_nth(4, St),
                        al_nth(5, St),
                        al_nth(6, St),
                        al_nth(7, St),
                        al_nth(8, St),
                        (al_nth(9, St) band ((FxClr bxor 65535) band 65535))
                    );
                false -> St
            end,
            xav_pair_succs_fx(al_cdr(Succs), St, FxBlk, FxClr, [[Sb | Est] | Acc])
    end.

%% Worklist fixed-point loop over CFG blocks
%% Returns (values ok-p in-states fn-is-noalloc err-msg)
% -spec xav_cfg_worklist(xai_int_list(), xai_state_map(), integer(), xai_int_list_map(), xai_inst_vec(), list(), xai_str_int_map(), string(), list(), xai_str_int_map(), xai_str_set(), boolean()) -> any().
xav_cfg_worklist(Wl, InStates, Nb, Bmap, Imap, Llist, L2b, FnName, RtTbls, FnMvMin, CodeLbls, FnNoalloc) ->
    case (Wl =:= nil orelse Wl =:= []) of
        true -> {values, true, InStates, FnNoalloc, nil};
        false ->
            B = al_car(Wl),
            Rem = al_cdr(Wl),
            St0 = maps:get(B, InStates, nil),
            Br = maps:get(B, Bmap, nil),
            S = al_nth(0, Br),
            E = al_nth(1, Br),
            {values, Succs, IsJtbl, FallErr} = xav_block_succs(B, Nb, Bmap, Imap, Llist, L2b, FnName),
            case (not (FallErr =:= nil orelse FallErr =:= [])) of
                true -> {values, nil, InStates, FnNoalloc, FallErr};
                false ->
                    {values, Ok, OutSt, CatchEdges, Err} = xav_exec_block_loop(
                        S,
                        E,
                        Imap,
                        St0,
                        FnName,
                        IsJtbl,
                        L2b,
                        RtTbls,
                        FnMvMin,
                        CodeLbls,
                        nil,
                        nil,
                        al_nth(5, St0),
                        al_nth(9, St0)
                    ),
                    case (Ok =:= nil orelse Ok =:= []) of
                        true -> {values, nil, InStates, FnNoalloc, Err};
                        false ->
                            Na2 = case FnNoalloc of
                                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                _ ->
                                    xav_flag_p(al_nth(2, OutSt), 512)
                            end,
                            {values, FxBlk, FxClr} = xav_fx_guard_edge(Imap, S, E, L2b, al_wrap((B + 1))),
                            AllEdges = xav_pair_succs_fx(Succs, OutSt, FxBlk, FxClr, CatchEdges),
                            {values, Pok, In2, Wl2, Perr} = xav_propagate_edges(AllEdges, InStates, Rem, FnName),
                            case (Pok =:= nil orelse Pok =:= []) of
                                true -> {values, nil, In2, Na2, Perr};
                                false -> xav_cfg_worklist(Wl2, In2, Nb, Bmap, Imap, Llist, L2b, FnName, RtTbls, FnMvMin, CodeLbls, Na2)
                            end
                    end
            end
    end.

%% Extract function metadata for Analysis 4c (noalloc call-graph soundness):
%% is-noalloc is derived DIRECTLY from CFG state (fn-noalloc), never pattern-matched!
%% Returns (list is-noalloc is-framed has-inline-alloc has-indirect callees)
% -spec xav_scan_fn_summary_loop(integer(), integer(), xai_inst_vec(), xai_str_int_map(), xai_int_set(), boolean(), boolean(), boolean(), boolean(), xai_str_list()) -> list().
xav_scan_fn_summary_loop(Idx, N, Imap, L2b, Bstarts, IsNoalloc, IsFramed, HasAlloc, HasInd, Callees) ->
    case (Idx >= N) of
        true -> [IsNoalloc, IsFramed, HasAlloc, HasInd, Callees];
        false ->
            Ins = al_at(Imap, Idx),
            Op = al_car(Ins),
            Prev = case ((Idx > 0) andalso (not maps:is_key(Idx, Bstarts))) of
                true -> al_at(Imap, al_wrap((Idx - 1)));
                false -> nil
            end,
            Prev2 = case ((Idx >= 2) andalso
                (not maps:is_key(Idx, Bstarts)) andalso
                (not maps:is_key(al_wrap((Idx - 1)), Bstarts))) of
                true -> al_at(Imap, al_wrap((Idx - 2)));
                false -> nil
            end,
            TgDirectTgt = case ((Op =:= 7) andalso
                (al_nth(1, Ins) =:= "rt_tail_guard") andalso
                (not (Prev =:= nil orelse Prev =:= [])) andalso
                (al_car(Prev) =:= 4) andalso
                (al_nth(1, Prev) =:= 0) andalso
                (not (Prev2 =:= nil orelse Prev2 =:= [])) andalso
                (al_car(Prev2) =:= 15) andalso
                (al_nth(1, Prev2) =:= 11) andalso
                is_list(al_nth(2, Prev2))) of
                true -> al_nth(2, Prev2);
                false -> nil
            end,
            TgIndirectP = ((Op =:= 7) andalso
                (al_nth(1, Ins) =:= "rt_tail_guard") andalso
                (TgDirectTgt =:= nil orelse TgDirectTgt =:= [])),
            Fr2 = case ((Op =:= 1) andalso (al_nth(1, Ins) =:= 5) andalso (al_nth(2, Ins) =:= 4)) of
                true -> true;
                false -> IsFramed
            end,
            Alloc2 = case ((((Op =:= 11) orelse (Op =:= 12) orelse (Op =:= 1) orelse (Op =:= 14)) andalso
                    (al_nth(1, Ins) =:= 12)) orelse
                ((Op =:= 9) andalso (al_nth(1, Ins) =:= "rt_alloc"))) of
                true -> true;
                false -> HasAlloc
            end,
            Ind2 = case (Op =:= 59) of
                true -> true;
                false -> case al_truthy(TgIndirectP) of
                    true -> true;
                    false -> case (Op =:= 60) of
                        true -> case al_null(xav_jtbl_label_at(Imap, 0, Idx, al_nth(1, Ins))) of
                            true -> true;
                            false -> HasInd
                        end;
                        false -> HasInd
                    end
                end
            end,
            IsVref0 = ((not (Prev =:= nil orelse Prev =:= [])) andalso
                (al_car(Prev) =:= 4) andalso
                (al_nth(1, Prev) =:= 6) andalso
                (al_nth(2, Prev) =:= 0)),
            Cal2 = case (Op =:= 9) of
                true -> Tgt0 = al_nth(1, Ins),
                Tgt = case ((Tgt0 =:= "rt_b_vec_ref") andalso al_truthy(IsVref0)) of
                    true -> "rt_b_vec_ref_idx0";
                    false -> Tgt0
                end,
                case al_truthy(xav_trap_label_p(Tgt)) of
                    true -> Callees;
                    false -> [Tgt | Callees]
                end;
                false -> case al_truthy(TgIndirectP) of
                    true -> Callees;
                    false -> case (not (TgDirectTgt =:= nil orelse TgDirectTgt =:= [])) of
                        true -> case (maps:is_key(xav_lbl_key(TgDirectTgt), L2b) orelse al_truthy(xav_trap_label_p(TgDirectTgt))) of
                            true -> Callees;
                            false -> [TgDirectTgt | Callees]
                        end;
                        false -> case ((Op =:= 7) orelse (Op =:= 8)) of
                            true -> Tgt0_1 = al_nth(1, Ins),
                            Tgt_1 = case ((Tgt0_1 =:= "rt_b_vec_ref") andalso al_truthy(IsVref0)) of
                                true -> "rt_b_vec_ref_idx0";
                                false -> Tgt0_1
                            end,
                            case (maps:is_key(xav_lbl_key(Tgt_1), L2b) orelse al_truthy(xav_trap_label_p(Tgt_1))) of
                                true -> Callees;
                                false -> [Tgt_1 | Callees]
                            end;
                            false -> Callees
                        end
                    end
                end
            end,
            xav_scan_fn_summary_loop(
                al_wrap((Idx + 1)),
                N,
                Imap,
                L2b,
                Bstarts,
                IsNoalloc,
                Fr2,
                Alloc2,
                Ind2,
                Cal2
            )
    end.

%% Run Analysis 1 on every instruction of a function
% -spec xav_check_fn_bounds_loop(integer(), integer(), xai_inst_vec(), string(), xai_str_int_map(), xai_str_set()) -> any().
xav_check_fn_bounds_loop(Idx, N, Imap, FnName, L2i, FnEntries) ->
    case (Idx >= N) of
        true -> nil;
        false ->
            Err = xav_check_inst_bounds(al_at(Imap, Idx), FnName, Idx, L2i, FnEntries),
            case (not (Err =:= nil orelse Err =:= [])) of
                true -> Err;
                false -> xav_check_fn_bounds_loop(al_wrap((Idx + 1)), N, Imap, FnName, L2i, FnEntries)
            end
    end.

%% Verify a single function (Analyses 1, 2, 3, 4a/4b, 5) and return summary for 4c
%% Returns (values ok-p summary-or-err inst-count)
% -spec xav_verify_fn(string(), list(), xai_str_set(), list(), xai_str_int_map(), xai_str_set()) -> any().
xav_verify_fn(FnName, Insts, FnEntries, RtTbls, FnMvMin, CodeLbls) ->
    Idxed = xav_index_fn(Insts),
    N = al_nth(0, Idxed),
    Imap = al_nth(1, Idxed),
    L2i = al_nth(2, Idxed),
    Llist = al_nth(3, Idxed),
    Bstarts = al_nth(4, Idxed),
    BErr = xav_check_fn_bounds_loop(0, N, Imap, FnName, L2i, FnEntries),
    case (not (BErr =:= nil orelse BErr =:= [])) of
        true -> {values, nil, BErr, N};
        false ->
            AliasTgt = xav_alias_target_loop(Insts, L2i, FnEntries, nil),
            case (not (AliasTgt =:= nil orelse AliasTgt =:= [])) of
                true -> {values, true, [nil, nil, nil, nil, [AliasTgt]], N};
                false ->
                    Bres = xav_build_blocks_loop(0, N, Bstarts, 0, 0, #{}, #{}),
                    Nb = al_nth(0, Bres),
                    Bmap = al_nth(1, Bres),
                    I2b = al_nth(2, Bres),
                    L2b = xav_map_lbls_to_blks(maps:keys(L2i), L2i, I2b, #{}),
                    Est = xav_entry_state(),
                    UKey = xav_lbl_key((FnName ++ "$u")),
                    UBlk = al_map_get_or(L2b, UKey, -1),
                    In0 = al_put(#{}, 0, Est),
                    In1 = case (UBlk > 0) of
                        true -> al_put(In0, UBlk, Est);
                        false -> In0
                    end,
                    Wl0 = case (UBlk > 0) of
                        true -> [0, UBlk];
                        false -> [0]
                    end,
                    {values, Ok, _InFinal, FnNoalloc, Err} = xav_cfg_worklist(Wl0, In1, Nb, Bmap, Imap, Llist, L2b, FnName, RtTbls, FnMvMin, CodeLbls, nil),
                    case (Ok =:= nil orelse Ok =:= []) of
                        true -> {values, nil, Err, N};
                        false ->
                            Summ = xav_scan_fn_summary_loop(0, N, Imap, L2b, Bstarts, FnNoalloc, nil, nil, nil, nil),
                            {values, true, Summ, N}
                    end
            end
    end.

%% BFS from a noalloc root function checking that no reachable callee allocates
%% (sound rule: ONLY allow strictly non-allocating rt_* or provably idx==0 rt_b_vec_ref_idx0!)
% -spec xav_noalloc_bfs(string(), xai_str_list(), xai_str_set(), #{string() => list()}, xai_str_set()) -> any().
xav_noalloc_bfs(Root, Wl, Vis, Summaries, StrictNoalloc) ->
    case (Wl =:= nil orelse Wl =:= []) of
        true -> nil;
        false ->
            Cur = al_car(Wl),
            Rem = al_cdr(Wl),
            case maps:is_key(Cur, Vis) of
                true -> xav_noalloc_bfs(Root, Rem, Vis, Summaries, StrictNoalloc);
                false ->
                    Vis2 = al_put(Vis, Cur, true),
                    case al_truthy(xav_trap_label_p(Cur)) of
                        true -> xav_noalloc_bfs(Root, Rem, Vis2, Summaries, StrictNoalloc);
                        false -> case (is_list(Cur) andalso al_truthy(xav_str_starts_with_p(Cur, "rt_"))) of
                            true -> case (maps:is_key(Cur, StrictNoalloc) orelse (Cur =:= "rt_b_vec_ref_idx0")) of
                                true -> xav_noalloc_bfs(Root, Rem, Vis2, Summaries, StrictNoalloc);
                                false -> (Root ++ ": noalloc function transitively calls allocating runtime helper " ++ Cur)
                            end;
                            false -> Fnk = xav_norm_callee_fn(Cur),
                            Summ = maps:get(Fnk, Summaries, nil),
                            case (Summ =:= nil orelse Summ =:= []) of
                                true -> (Root ++ ": noalloc function calls unknown/external symbol " ++ Cur);
                                false ->
                                    HasAlloc = al_nth(2, Summ),
                                    HasInd = al_nth(3, Summ),
                                    Callees = al_nth(4, Summ),
                                    case al_truthy(HasAlloc) of
                                        true -> (Root ++ ": noalloc function transitively performs inline allocation in " ++ Fnk);
                                        false -> case al_truthy(HasInd) of
                                            true -> (Root ++ ": noalloc function transitively makes indirect call in " ++ Fnk);
                                            false -> xav_noalloc_bfs(Root, xav_rev_append(Callees, Rem), Vis2, Summaries, StrictNoalloc)
                                        end
                                    end
                            end
                        end
                    end
            end
    end.

%% Analysis 4c driver: verify every noalloc and $f64-ABI function never transitively allocates.
% -spec xav_check_all_noalloc_loop(xai_str_list(), #{string() => list()}, xai_str_set()) -> any().
xav_check_all_noalloc_loop(FnNames, Summaries, StrictNoalloc) ->
    case (FnNames =:= nil orelse FnNames =:= []) of
        true -> nil;
        false ->
            Fn = al_car(FnNames),
            Summ = maps:get(Fn, Summaries, nil),
            case ((not (Summ =:= nil orelse Summ =:= [])) andalso
                (al_truthy(al_nth(0, Summ)) orelse al_truthy(xav_str_ends_with_p(Fn, "$f64")))) of
                true ->
                    Err = xav_noalloc_bfs(Fn, [Fn], #{}, Summaries, StrictNoalloc),
                    case (not (Err =:= nil orelse Err =:= [])) of
                        true -> Err;
                        false -> xav_check_all_noalloc_loop(al_cdr(FnNames), Summaries, StrictNoalloc)
                    end;
                false -> xav_check_all_noalloc_loop(al_cdr(FnNames), Summaries, StrictNoalloc)
            end
    end.

%% Run intraprocedural Analyses 1..5 over every function in a module and accumulate call-graph summaries.
% -spec xav_verify_fn_list_loop(list(), xai_str_set(), list(), xai_str_int_map(), xai_str_set(), #{string() => list()}, xai_str_list(), integer()) -> any().
xav_verify_fn_list_loop(Fns, FnEntries, RtTbls, FnMvMin, CodeLbls, Summaries, FnNames, TotInsts) ->
    case (Fns =:= nil orelse Fns =:= []) of
        true -> {values, true, Summaries, lists:reverse(FnNames), TotInsts, nil};
        false ->
            Ent = al_car(Fns),
            Fname = al_car(Ent),
            Finsts = al_cdr(Ent),
            {values, Ok, Res, Cnt} = xav_verify_fn(Fname, Finsts, FnEntries, RtTbls, FnMvMin, CodeLbls),
            case (Ok =:= nil orelse Ok =:= []) of
                true -> {values, nil, Summaries, FnNames, TotInsts, Res};
                false ->
                    xav_verify_fn_list_loop(
                        al_cdr(Fns),
                        FnEntries,
                        RtTbls,
                        FnMvMin,
                        CodeLbls,
                        al_put(Summaries, Fname, Res),
                        [Fname | FnNames],
                        al_wrap((TotInsts + Cnt))
                    )
            end
    end.

%% Verify an already-parsed IR dump: (xa-ir-dump o2 std-insts user-insts)
%% OR a raw list of instructions ((0 "xfn_...") ...)
%% Returns (values ok-p msg fn-count inst-count)
%% Verify parsed IR forms using pre-built runtime tables to avoid rebuilding HAMT tables on every file or negative test.
% -spec xav_verify_ir_forms_rt(any(), list()) -> any().
xav_verify_ir_forms_rt(Forms, RtTbls) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> {values, nil, "empty IR input", 0, 0};
        false ->
            F0 = al_car(Forms),
            IsDump = ((is_list(F0) andalso F0 =/= []) andalso
                is_atom(al_car(F0)) andalso
                (al_str(al_car(F0)) =:= "xa-ir-dump")),
            StdInsts = case al_truthy(IsDump) of
                true -> al_nth(2, F0);
                false -> nil
            end,
            UsrInsts = case al_truthy(IsDump) of
                true -> al_nth(3, F0);
                false -> Forms
            end,
            StdFns = xav_split_fns(StdInsts),
            UsrFns = xav_split_fns(UsrInsts),
            AllFns = xav_append_fast(StdFns, UsrFns),
            FnEntries = xav_collect_fn_entries_loop(AllFns, #{}),
            CodeLbls = xav_collect_code_lbls_fns(AllFns, #{}),
            FnMvMin = xav_compute_fn_mv_min(AllFns),
            case (AllFns =:= nil orelse AllFns =:= []) of
                true -> {values, nil, "no functions found in IR", 0, 0};
                false ->
                    {values, Ok, Summaries, FnNames, TotInsts, Err} = xav_verify_fn_list_loop(AllFns, FnEntries, RtTbls, FnMvMin, CodeLbls, #{}, nil, 0),
                    case (Ok =:= nil orelse Ok =:= []) of
                        true -> {values, nil, Err, xav_list_len(AllFns), TotInsts};
                        false ->
                            NaErr = xav_check_all_noalloc_loop(FnNames, Summaries, al_nth(0, RtTbls)),
                            case (not (NaErr =:= nil orelse NaErr =:= [])) of
                                true -> {values, nil, NaErr, xav_list_len(AllFns), TotInsts};
                                false -> {values, true, "OK", xav_list_len(AllFns), TotInsts}
                            end
                    end
            end
    end.

%% Verify parsed IR forms (either (xa-ir-dump ...) or raw instruction list) with freshly built runtime tables.
xav_verify_ir_forms(Forms) ->
    xav_verify_ir_forms_rt(Forms, xav_make_rt_tables()).

%% Read, parse, and verify a dumped IR S-expression file using pre-built runtime tables.
% !caps: !fs-ro
% -spec xav_verify_ir_file_rt(string(), list()) -> any().
xav_verify_ir_file_rt(IrPath, RtTbls) ->
    case (not al_truthy(xav_file_exists_p(IrPath))) of
        true -> {values, nil, ("IR file not found: " ++ IrPath), 0, 0};
        false ->
            Pres = xav_parse_sexps(read_file(IrPath)),
            case al_null(al_car(Pres)) of
                true -> {values, nil, ("IR parse error in " ++ IrPath ++ ": " ++ al_cdr(Pres)), 0, 0};
                false -> xav_verify_ir_forms_rt(al_cdr(Pres), RtTbls)
            end
    end.

%% Read, parse, and verify a dumped IR S-expression file.
% !caps: !fs-ro
% -spec xav_verify_ir_file(string()) -> any().
xav_verify_ir_file(IrPath) ->
    xav_verify_ir_file_rt(IrPath, xav_make_rt_tables()).

%% Dump and verify -O1 or -O2 live IR for a .aln source file using pre-built runtime tables.
% !caps: (!fs-ro !exec)
% -spec xav_verify_lisp_opt_rt(string(), string(), string(), string(), boolean(), list()) -> any().
xav_verify_lisp_opt_rt(Comp, LispPath, Td, Tag, O2P, RtTbls) ->
    IrPath = xav_path_join(Td, (Tag ++ ".ir")),
    FnName = case al_truthy(O2P) of
        true -> "xa-dump-ir-sexp-o2-to";
        false -> "xa-dump-ir-sexp-to"
    end,
    {values, OkD, MsgD} = xav_run_cmd(
        [Comp, "--call", FnName, "--aln-file-arg", LispPath, "--arg", IrPath],
        ("dump-ir " ++ Tag)
    ),
    case (OkD =:= nil orelse OkD =:= []) of
        true -> {values, nil, MsgD, 0, 0};
        false -> xav_verify_ir_file_rt(IrPath, RtTbls)
    end.

%% Invoke the compiler to dump -O1 or -O2 IR for a .aln source file and verify the resulting dump.
% !caps: (!fs-ro !exec)
% -spec xav_verify_lisp_opt(string(), string(), string(), string(), boolean()) -> any().
xav_verify_lisp_opt(Comp, LispPath, Td, Tag, O2P) ->
    xav_verify_lisp_opt_rt(Comp, LispPath, Td, Tag, O2P, xav_make_rt_tables()).

%% Format a single raw IR instruction as S-expression text (tail-recursive, zero-overhead)
%% Escape quotes, backslashes, and newlines when serializing IR string operands.
% -spec xav_esc_str_loop(string(), integer(), integer(), xai_str_list()) -> string().
xav_esc_str_loop(S, I, N, Acc) ->
    case (I >= N) of
        true -> bytes_concat(["\"" | lists:reverse(["\"" | Acc])]);
        false ->
            Cc = al_at(S, I),
            case (Cc =:= 34) of
                true -> xav_esc_str_loop(S, al_wrap((I + 1)), N, ["\\\"" | Acc]);
                false -> case (Cc =:= 92) of
                    true -> xav_esc_str_loop(S, al_wrap((I + 1)), N, ["\\\\" | Acc]);
                    false -> case (Cc =:= 10) of
                        true -> xav_esc_str_loop(S, al_wrap((I + 1)), N, ["\\n" | Acc]);
                        false -> xav_esc_str_loop(S, al_wrap((I + 1)), N, [bytes_byte(Cc) | Acc])
                    end
                end
            end
    end.

%% Format a single IR operand atom as S-expression text.
% -spec xav_fmt_atom(any()) -> string().
xav_fmt_atom(X) ->
    case is_list(X) of
        true -> xav_esc_str_loop(X, 0, al_len(X), nil);
        false -> case is_number(X) of
            true -> al_str(X);
            false -> case (X =:= nil orelse X =:= []) of
                true -> "nil";
                false -> case (X =:= true) of
                    true -> "t";
                    false -> al_str(X)
                end
            end
        end
    end.

%% Format one raw IR instruction list as a parenthesized S-expression line.
% -spec xav_fmt_inst_args(list(), xai_str_list()) -> string().
xav_fmt_inst_args(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> bytes_concat(["(" | lists:reverse([")\n" | Acc])]);
        false ->
            Acc1 = case (Acc =:= nil orelse Acc =:= []) of
                true -> Acc;
                false -> [" " | Acc]
            end,
            xav_fmt_inst_args(al_cdr(Xs), [xav_fmt_atom(al_car(Xs)) | Acc1])
    end.

%% Serialize a list of raw IR instructions into S-expression text for encoder testing.
% -spec xav_fmt_ir_loop(list(), xai_str_list()) -> string().
xav_fmt_ir_loop(Insts, Acc) ->
    case (Insts =:= nil orelse Insts =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false -> xav_fmt_ir_loop(al_cdr(Insts), [xav_fmt_inst_args(al_car(Insts), nil) | Acc])
    end.

%% Exhaustive generator helpers (all 174 active opcodes in 0..176, tricky REX/ModRM/SIB/VEX edge cases!)
%% Emit mov-rm, mov-mr, and lea-rm test cases across displacements for one base register.
% -spec xav_gen_mov_rm_mr_disps(integer(), xai_int_list(), list()) -> list().
xav_gen_mov_rm_mr_disps(Base, Disps, Acc) ->
    case (Disps =:= nil orelse Disps =:= []) of
        true -> Acc;
        false ->
            D = al_car(Disps),
            _Th1 = Acc,
            _Th2 = [[2, 0, Base, D] | _Th1],
            _Th3 = [[2, 15, Base, D] | _Th2],
            _Th4 = [[3, Base, D, 0] | _Th3],
            _Th5 = [[3, Base, D, 15] | _Th4],
            _Th6 = [[14, 8, Base, D] | _Th5],
            xav_gen_mov_rm_mr_disps(Base, al_cdr(Disps), _Th6)
    end.

%% Sweep mov/lea memory encodings across all tricky base registers (rsp/rbp/r12/r13) and displacements.
% -spec xav_gen_mov_mem_bases(xai_int_list(), xai_int_list(), list()) -> list().
xav_gen_mov_mem_bases(Bases, Disps, Acc) ->
    case (Bases =:= nil orelse Bases =:= []) of
        true -> Acc;
        false -> xav_gen_mov_mem_bases(al_cdr(Bases), Disps, xav_gen_mov_rm_mr_disps(al_car(Bases), Disps, Acc))
    end.

%% Generate mov-ri encoding tests across registers and 8/32/64-bit signed/unsigned immediate classes.
% -spec xav_gen_mov_ri_imms(xai_int_list(), list(any()), list()) -> list().
xav_gen_mov_ri_imms(Regs, Imms, Acc) ->
    case (Regs =:= nil orelse Regs =:= []) of
        true -> Acc;
        false -> xav_gen_mov_ri_imms(al_cdr(Regs), Imms, xav_gen_mov_ri_for_reg(al_car(Regs), Imms, Acc))
    end.

%% Emit mov-ri test instructions for one destination register over all immediate values.
% -spec xav_gen_mov_ri_for_reg(integer(), list(any()), list()) -> list().
xav_gen_mov_ri_for_reg(R, Imms, Acc) ->
    case (Imms =:= nil orelse Imms =:= []) of
        true -> Acc;
        false -> xav_gen_mov_ri_for_reg(R, al_cdr(Imms), [[4, R, al_car(Imms)] | Acc])
    end.

%% Emit conditional jump instructions (short or near) across all 14 x86-64 condition codes.
% -spec xav_gen_jcc_all(integer(), xai_str_list(), string(), list()) -> list().
xav_gen_jcc_all(Op, Ccs, Lbl, Acc) ->
    case (Ccs =:= nil orelse Ccs =:= []) of
        true -> Acc;
        false -> xav_gen_jcc_all(Op, al_cdr(Ccs), Lbl, [[Op, al_car(Ccs), Lbl] | Acc])
    end.

%% Emit low- and high-register cmovcc instructions across all 14 condition codes.
% -spec xav_gen_cmov_all(xai_str_list(), list()) -> list().
xav_gen_cmov_all(Ccs, Acc) ->
    case (Ccs =:= nil orelse Ccs =:= []) of
        true -> Acc;
        false ->
            Cc = al_car(Ccs),
            _Th1 = Acc,
            _Th2 = [[76, Cc, 0, 3] | _Th1],
            _Th3 = [[76, Cc, 15, 8] | _Th2],
            xav_gen_cmov_all(al_cdr(Ccs), _Th3)
    end.

%% Emit 1/4/8-byte SIB indexed load and store tests for one base register across valid index registers.
% -spec xav_gen_sib_for_base(integer(), xai_int_list(), list()) -> list().
xav_gen_sib_for_base(Base, Idxs, Acc) ->
    case (Idxs =:= nil orelse Idxs =:= []) of
        true -> Acc;
        false ->
            Idx = al_car(Idxs),
            _Th1 = Acc,
            _Th2 = [[40, 0, Base, Idx] | _Th1],
            _Th3 = [[40, 15, Base, Idx] | _Th2],
            _Th4 = [[41, Base, Idx, 7] | _Th3],
            _Th5 = [[41, Base, Idx, 15] | _Th4],
            _Th6 = [[42, 0, Base, Idx] | _Th5],
            _Th7 = [[42, 12, Base, Idx] | _Th6],
            _Th8 = [[43, Base, Idx, 1] | _Th7],
            _Th9 = [[43, Base, Idx, 14] | _Th8],
            _Th10 = [[44, 0, Base, Idx] | _Th9],
            _Th11 = [[44, 13, Base, Idx] | _Th10],
            _Th12 = [[45, Base, Idx, 2] | _Th11],
            _Th13 = [[45, Base, Idx, 15] | _Th12],
            xav_gen_sib_for_base(Base, al_cdr(Idxs), _Th13)
    end.

%% Sweep all SIB indexed load/store opcodes (40..45) across tricky bases and non-rsp indices.
% -spec xav_gen_sib_all(xai_int_list(), xai_int_list(), list()) -> list().
xav_gen_sib_all(Bases, Idxs, Acc) ->
    case (Bases =:= nil orelse Bases =:= []) of
        true -> Acc;
        false -> xav_gen_sib_all(al_cdr(Bases), Idxs, xav_gen_sib_for_base(al_car(Bases), Idxs, Acc))
    end.

%% Generate register-immediate ALU/shift encoder tests across opcodes, registers, and immediates.
% -spec xav_gen_aluri_ops(xai_int_list(), xai_int_list(), xai_int_list(), list()) -> list().
xav_gen_aluri_ops(Ops, Regs, Imms, Acc) ->
    case (Ops =:= nil orelse Ops =:= []) of
        true -> Acc;
        false -> xav_gen_aluri_ops(al_cdr(Ops), Regs, Imms, xav_gen_aluri_regs(al_car(Ops), Regs, Imms, Acc))
    end.

%% Emit register-immediate tests for one ALU opcode across a list of target registers.
% -spec xav_gen_aluri_regs(integer(), xai_int_list(), xai_int_list(), list()) -> list().
xav_gen_aluri_regs(Op, Regs, Imms, Acc) ->
    case (Regs =:= nil orelse Regs =:= []) of
        true -> Acc;
        false -> xav_gen_aluri_regs(Op, al_cdr(Regs), Imms, xav_gen_aluri_imms(Op, al_car(Regs), Imms, Acc))
    end.

%% Emit register-immediate tests for one opcode/register pair over all immediate classes.
% -spec xav_gen_aluri_imms(integer(), integer(), xai_int_list(), list()) -> list().
xav_gen_aluri_imms(Op, R, Imms, Acc) ->
    case (Imms =:= nil orelse Imms =:= []) of
        true -> Acc;
        false -> xav_gen_aluri_imms(Op, R, al_cdr(Imms), [[Op, R, al_car(Imms)] | Acc])
    end.

%% Generate register-register encoder tests across a list of opcodes and register pairs.
% -spec xav_gen_rr_ops(xai_int_list(), xai_int_pair_list(), list()) -> list().
xav_gen_rr_ops(Ops, Pairs, Acc) ->
    case (Ops =:= nil orelse Ops =:= []) of
        true -> Acc;
        false -> xav_gen_rr_ops(al_cdr(Ops), Pairs, xav_gen_rr_pairs(al_car(Ops), Pairs, Acc))
    end.

%% Emit one register-register opcode across low/high REX-boundary register pairs.
% -spec xav_gen_rr_pairs(integer(), xai_int_pair_list(), list()) -> list().
xav_gen_rr_pairs(Op, Pairs, Acc) ->
    case (Pairs =:= nil orelse Pairs =:= []) of
        true -> Acc;
        false ->
            P = al_car(Pairs),
            xav_gen_rr_pairs(Op, al_cdr(Pairs), [[Op, al_car(P), al_cdr(P)] | Acc])
    end.

%% Generate SSE2/AVX2/32-bit memory-operand encoder tests across registers, bases, and displacements.
% -spec xav_gen_sse_mem(integer(), xai_int_list(), xai_int_list(), xai_int_list(), list()) -> list().
xav_gen_sse_mem(Op, Xregs, Bases, Disps, Acc) ->
    case (Xregs =:= nil orelse Xregs =:= []) of
        true -> Acc;
        false ->
            xav_gen_sse_mem(
                Op,
                al_cdr(Xregs),
                Bases,
                Disps,
                xav_gen_sse_mem_bases(Op, al_car(Xregs), Bases, Disps, Acc)
            )
    end.

%% Sweep one SSE/AVX memory opcode for a fixed vector/GPR register across tricky base registers.
% -spec xav_gen_sse_mem_bases(integer(), integer(), xai_int_list(), xai_int_list(), list()) -> list().
xav_gen_sse_mem_bases(Op, Xr, Bases, Disps, Acc) ->
    case (Bases =:= nil orelse Bases =:= []) of
        true -> Acc;
        false ->
            xav_gen_sse_mem_bases(
                Op,
                Xr,
                al_cdr(Bases),
                Disps,
                xav_gen_sse_mem_disps(Op, Xr, al_car(Bases), Disps, Acc)
            )
    end.

%% Emit load or store memory-operand test instructions across displacements for one reg/base pair.
% -spec xav_gen_sse_mem_disps(integer(), integer(), integer(), xai_int_list(), list()) -> list().
xav_gen_sse_mem_disps(Op, Xr, Base, Disps, Acc) ->
    case (Disps =:= nil orelse Disps =:= []) of
        true -> Acc;
        false ->
            D = al_car(Disps),
            Ins = case ((Op =:= 96) orelse
                (Op =:= 98) orelse
                (Op =:= 107) orelse
                (Op =:= 136) orelse
                (Op =:= 115) orelse
                (Op =:= 122) orelse
                (Op =:= 128) orelse
                (Op =:= 151)) of
                true -> [Op, Base, D, Xr];
                false -> [Op, Xr, Base, D]
            end,
            xav_gen_sse_mem_disps(Op, Xr, Base, al_cdr(Disps), [Ins | Acc])
    end.

%% Emit k 1-byte push-rax instructions to step alignment offset before testing align16 padding.
% -spec xav_push_rax_n(integer(), list()) -> list().
xav_push_rax_n(K, Acc) ->
    case (K =< 0) of
        true -> Acc;
        false -> xav_push_rax_n(al_wrap((K - 1)), [[18, 0] | Acc])
    end.

%% Loop over alignment shifts 1..15 to cover every multi-byte NOP length emitted by align16.
% -spec xav_gen_align16_shifts_loop(integer(), list()) -> list().
xav_gen_align16_shifts_loop(K, Acc) ->
    case (K > 15) of
        true -> Acc;
        false ->
            _Th1 = Acc,
            _Th2 = xav_push_rax_n(K, _Th1),
            _Th3 = [[51] | _Th2],
            xav_gen_align16_shifts_loop(al_wrap((K + 1)), _Th3)
    end.

%% Exercise all 15 16-byte alignment residues (testing all 7 NOP lengths 1..7 in xa-push-nops-raw!)
% -spec xav_gen_align16_shifts(list()) -> list().
xav_gen_align16_shifts(Acc) ->
    xav_gen_align16_shifts_loop(1, [[51] | Acc]).

%% Cross product helpers for the R5 opcodes 140..150 and indexed-with-displacement forms:
%% (xav-gen-cross op (list vals1 vals2 ...) acc) conses (op v1 v2 ...) for every combination.
%% Extend every accumulated operand prefix tuple with each candidate value for Cartesian test generation.
% -spec xav_cross_ext(list(list()), list(), list(list())) -> list(list()).
xav_cross_ext(Prefixes, Vals, Acc) ->
    case (Prefixes =:= nil orelse Prefixes =:= []) of
        true -> Acc;
        false -> xav_cross_ext(al_cdr(Prefixes), Vals, xav_cross_ext_vals(al_car(Prefixes), Vals, Acc))
    end.

%% Append each value in a domain list onto a single operand prefix tuple.
% -spec xav_cross_ext_vals(list(), list(), list(list())) -> list(list()).
xav_cross_ext_vals(P, Vals, Acc) ->
    case (Vals =:= nil orelse Vals =:= []) of
        true -> Acc;
        false -> xav_cross_ext_vals(P, al_cdr(Vals), [[al_car(Vals) | P] | Acc])
    end.

%% Build the full Cartesian product of operand value lists for exhaustive encoder matrix tests.
% -spec xav_cross_loop(list(list()), list()) -> list(list()).
xav_cross_loop(Prefixes, Lists) ->
    case (Lists =:= nil orelse Lists =:= []) of
        true -> Prefixes;
        false -> xav_cross_loop(xav_cross_ext(Prefixes, al_car(Lists), nil), al_cdr(Lists))
    end.

%% Prepend an opcode onto each generated operand tuple and push onto the IR accumulator.
% -spec xav_cross_emit(integer(), list(list()), list()) -> list().
xav_cross_emit(Op, Tuples, Acc) ->
    case (Tuples =:= nil orelse Tuples =:= []) of
        true -> Acc;
        false -> xav_cross_emit(Op, al_cdr(Tuples), [[Op | lists:reverse(al_car(Tuples))] | Acc])
    end.

%% Emit instructions for the Cartesian product of operand lists under one opcode.
% -spec xav_gen_cross(integer(), list(), list()) -> list().
xav_gen_cross(Op, Lists, Acc) ->
    xav_cross_emit(Op, xav_cross_loop([nil], Lists), Acc).

%% Sweep extended encodings over their register, displacement, and immediate boundaries.
% -spec xav_gen_r5_ops(xai_str_list(), list()) -> list().
xav_gen_r5_ops(Ccs, A0) ->
    Regs16 = [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15],
    Dst = [0, 15],
    Tb = [0, 3, 4, 5, 8, 12, 13, 15],
    Ti = [0, 1, 5, 12, 13, 15],
    Ds = [0, 1, -1, 127, -128, 128, -129, 65536, -65536],
    Ids = [0, -128, 127, 128, -129, 70000],
    _Th1 = A0,
    _Th2 = xav_gen_cross(140, [Ccs, Regs16], _Th1),
    _Th3 = xav_gen_cross(141, [Regs16], _Th2),
    _Th4 = xav_gen_cross(142, [Tb, Ds, [-1, -2147483648, 0, 127, 2147483647]], _Th3),
    _Th5 = xav_gen_cross(143, [[0, 8, 15], Tb, Ds], _Th4),
    _Th6 = xav_gen_cross(144, [Tb, Ds, [0, 3, 4, 5, 8, 12, 15]], _Th5),
    _Th7 = xav_gen_cross(145, [[8, 16, 32], [0, 5, 8, 15], Regs16], _Th6),
    _Th8 = xav_gen_cross(148, [Dst, [0, 3, 4, 5, 12, 13], Ti, [0, 1, 2, 3], Ids], _Th7),
    _Th9 = xav_gen_cross(
        150,
        [[0, 8, 4096, 65496, 63424, 2147483647], [-1, -2147483648, 0, 2147483647, 7]],
        _Th8
    ),
    _Th10 = xav_gen_cross(40, [Dst, [0, 4, 5, 12, 13], [1, 5, 12, 15], Ids], _Th9),
    _Th11 = xav_gen_cross(41, [[0, 4, 5, 12, 13], [1, 5, 12, 15], Dst, Ids], _Th10),
    _Th12 = xav_gen_cross(42, [Dst, [0, 4, 5, 12, 13], [1, 5, 12, 15], Ids], _Th11),
    _Th13 = xav_gen_cross(43, [[0, 4, 5, 12, 13], [1, 5, 12, 15], Dst, Ids], _Th12),
    _Th14 = xav_gen_cross(44, [Dst, [0, 4, 5, 12, 13], [1, 5, 12, 15], Ids], _Th13),
    _Th15 = xav_gen_cross(45, [[0, 4, 5, 12, 13], [1, 5, 12, 15], Dst, Ids], _Th14),
    _Th16 = xav_gen_cross(120, [Dst, [0, 4, 5, 12, 13], [1, 5, 12, 15], Ids], _Th15),
    _Th17 = xav_gen_sse_mem(151, [0, 7, 8, 12, 15], [0, 4, 5, 12, 13], [0, 16, -16, 256], _Th16),
    _Th18 = xav_gen_rr_ops(
        [152, 153, 154, 156, 158, 159, 160],
        [[0 | 1], [0 | 7], [7 | 8], [8 | 12], [12 | 15], [15 | 0]],
        _Th17
    ),
    _Th19 = xav_gen_cross(155, [[0, 7, 8, 15], [0, 7, 8, 15], [0, 14, 27, 177, 255]], _Th18),
    _Th20 = xav_gen_cross(157, [[0, 7, 8, 15], [0, 7, 8, 15], [0, 4, 8, 12, 16, 255]], _Th19),
    _Th21 = xav_gen_cross(161, [[0, 7, 8, 15], [0, 7, 8, 15], [0, 7, 8, 15]], _Th20),
    _Th22 = xav_gen_cross(162, [[0, 7, 8, 15], [0, 7, 8, 15], [0, 7, 8, 15]], _Th21),
    _Th23 = xav_gen_cross(163, [Regs16, Regs16], _Th22),
    _Th24 = xav_gen_rr_ops(
        [164, 165, 166, 167, 168, 169, 170, 173],
        [[0 | 1], [0 | 7], [7 | 8], [8 | 12], [12 | 15], [15 | 0]],
        _Th23
    ),
    _Th25 = xav_gen_sse_mem(171, [0, 7, 8, 12, 15], [0, 4, 5, 12, 13], [0, 16, -16, 256], _Th24),
    _Th26 = xav_gen_cross(172, [[0, 8, 15], [0, 7, 12], [0, 8, 15]], _Th25),
    _Th27 = xav_gen_cross(174, [[0, 8, 15], [0, 7, 12], [0, 8, 15]], _Th26),
    _Th28 = xav_gen_cross(175, [[0, 8, 15], [0, 7, 12], [0, 8, 15]], _Th27),
    xav_gen_cross(176, [[0, 8, 15], [0, 7, 12], [0, 8, 15]], _Th28).

%% Build exhaustive executable IR covering all 169 executable opcodes in 0..176 (excluding data pseudos 46..50 and
%% reserved 146, 147, 149) plus indexed-with-displacement forms (40..45, 120, 148).
% -spec xav_build_enc_code_ir() -> list().
xav_build_enc_code_ir() ->
    Ccs = ["e", "ne", "l", "le", "g", "ge", "b", "be", "a", "ae", "o", "no", "s", "ns"],
    TrickyBases = [0, 3, 4, 5, 8, 12, 13, 15],
    TrickyIdxs = [0, 1, 5, 12, 13, 15],
    Disps = [0, 1, -1, 127, -128, 128, -129, 65536, -65536],
    MovriImms = [
        0,
        1,
        -1,
        127,
        -128,
        128,
        2147483647,
        -2147483648,
        4294967295,
        -4294967296,
        1152921504606846975,
        -1152921504606846976,
        -9223372036854775808
    ],
    RrPairs = [[0 | 1], [3 | 4], [5 | 12], [8 | 13], [14 | 15], [15 | 0]],
    XPairs = [[0 | 1], [0 | 7], [7 | 8], [8 | 12], [12 | 15], [15 | 0]],
    Xregs = [0, 7, 8, 12, 15],
    MBases = [0, 4, 5, 12, 13],
    MDisps = [0, 16, -16, 256],
    A = xav_push_insts(nil, (0)(".Lstart"), (0)("_start")),
    A_1 = xav_gen_rr_pairs(1, RrPairs, A),
    A_2 = xav_gen_mov_mem_bases(TrickyBases, Disps, A_1),
    A_3 = xav_gen_mov_ri_imms([0, 3, 4, 5, 8, 12, 13, 15], MovriImms, A_2),
    A_4 = xav_gen_jcc_all(5, Ccs, ".Lfar", A_3),
    A_5 = xav_push_insts(A_4, (7)(".Lfar")),
    A_6 = xav_push_insts(A_5, (9)(".Lfar")),
    A_7 = xav_push_insts(A_6, (0)(".Lsh_bwd")),
    A_8 = xav_gen_jcc_all(6, Ccs, ".Lsh_fwd", A_7),
    A_9 = xav_push_insts(A_8, (8)(".Lsh_fwd")),
    A_10 = xav_push_insts(A_9, (6)("e", ".Lsh_bwd")),
    A_11 = xav_push_insts(A_10, (8)(".Lsh_bwd")),
    A_12 = xav_push_insts(A_11, (0)(".Lsh_fwd")),
    A_13 = xav_gen_aluri_ops(
        [10, 11, 12, 31, 32, 33],
        [0, 4, 5, 8, 12, 15],
        [0, 1, -1, 127, -128, 128, -1000, 100000],
        A_12
    ),
    A_14 = xav_gen_aluri_regs(13, [0, 1, 3, 4, 5, 7, 8, 12, 15], [0, 7, 127, 128, 65535, -1], A_13),
    A_15 = xav_push_insts(A_14, (15)(0, ".Lfar"), (15)(12, ".Lfar"), (15)(15, ".Lstart")),
    A_16 = xav_push_insts(A_15, (16)(0, ".Lfar"), (16)(13, ".Lfar"), (16)(15, ".Lstart")),
    A_17 = xav_push_insts(A_16, (17)(".Lfar", 0), (17)(".Lfar", 12), (17)(".Lstart", 15)),
    A_18 = xav_push_insts(A_17, (18)(0), (18)(5), (18)(8), (18)(15)),
    A_19 = xav_push_insts(A_18, (19)(15), (19)(8), (19)(5), (19)(0)),
    A_20 = xav_push_insts(
        A_19,
        (20)(0),
        (20)(7),
        (20)(-128),
        (20)(127),
        (20)(128),
        (20)(100000),
        (20)(-100000)
    ),
    A_21 = xav_gen_rr_ops([22, 23, 24, 25, 26, 27, 28, 29, 30, 37], RrPairs, A_20),
    A_22 = xav_gen_aluri_ops([34, 35, 36], [0, 1, 8, 12, 15], [1, 3, 7, 31, 63], A_21),
    A_23 = xav_push_insts(A_22, (57)(0), (57)(12), (58)(1), (58)(15), (67)(8), (67)(13)),
    A_24 = xav_push_insts(
        A_23,
        (38)(0, 0, 0),
        (38)(15, 4, 0),
        (38)(8, 5, 0),
        (38)(12, 12, 16),
        (38)(13, 13, 128)
    ),
    A_25 = xav_push_insts(
        A_24,
        (39)(0, 0, 0),
        (39)(4, 0, 4),
        (39)(5, 0, 7),
        (39)(12, 16, 12),
        (39)(13, 128, 15)
    ),
    A_26 = xav_gen_sib_all([0, 4, 5, 12, 13], TrickyIdxs, A_25),
    A_27 = xav_gen_align16_shifts(A_26),
    A_28 = xav_push_insts(A_27, (52)(), (53)(), (54)(), (55)()),
    A_29 = xav_gen_rr_pairs(56, RrPairs, A_28),
    A_30 = xav_push_insts(A_29, (59)(0), (59)(11), (59)(15), (60)(2), (60)(11), (60)(12)),
    A_31 = xav_push_insts(
        A_30,
        (61)(0),
        (61)(12),
        (62)(3),
        (62)(15),
        (63)(1),
        (63)(13),
        (64)(2),
        (64)(14),
        (65)(6),
        (65)(11),
        (66)(7),
        (66)(15)
    ),
    A_32 = xav_push_insts(A_31, (68)(), (75)()),
    A_33 = xav_gen_rr_ops([69, 78, 139], RrPairs, A_32),
    A_34 = xav_push_insts(
        A_33,
        (70)(0, 0),
        (70)(9, 224),
        (70)(15, 65496),
        (71)(0, 0),
        (71)(216, 9),
        (71)(65496, 15)
    ),
    A_35 = xav_push_insts(
        A_34,
        (72)(3, 0, 0),
        (72)(4, 8, 12),
        (72)(13, 0, 15),
        (73)(0, 0, 1),
        (73)(12, 16, 14),
        (73)(5, 0, 9),
        (74)(3, 0, 2),
        (74)(12, 128, 15),
        (74)(13, 0, 8)
    ),
    A_36 = xav_gen_cmov_all(Ccs, A_35),
    A_37 = xav_push_insts(A_36, (77)(0, 3, 8), (77)(8, 15, -128), (77)(12, 13, 100000)),
    A_38 = xav_gen_rr_ops([79, 80, 84, 92, 93], XPairs, A_37),
    A_39 = xav_gen_sse_mem(81, Xregs, MBases, MDisps, A_38),
    A_40 = xav_gen_rr_ops([82, 83, 85, 86, 87, 88, 89, 90, 91, 94, 99, 100, 101, 102], XPairs, A_39),
    A_41 = xav_gen_sse_mem(95, Xregs, MBases, MDisps, A_40),
    A_42 = xav_gen_sse_mem(96, Xregs, MBases, MDisps, A_41),
    A_43 = xav_gen_sse_mem(97, Xregs, MBases, MDisps, A_42),
    A_44 = xav_gen_sse_mem(98, Xregs, MBases, MDisps, A_43),
    A_45 = xav_push_insts(A_44, (103)(), (104)(), (105)()),
    A_46 = xav_gen_sse_mem(106, Xregs, MBases, MDisps, A_45),
    A_47 = xav_gen_sse_mem(107, Xregs, MBases, MDisps, A_46),
    A_48 = xav_push_insts(A_47, (108)(0, 7, 8), (108)(8, 12, 15), (108)(15, 0, 12)),
    A_49 = xav_push_insts(A_48, (109)(0, 7, 8), (109)(12, 15, 0), (109)(8, 8, 15)),
    A_50 = xav_push_insts(A_49, (110)(0, 7, 8), (110)(8, 12, 15), (110)(15, 8, 0)),
    A_51 = xav_gen_sse_mem(111, Xregs, MBases, MDisps, A_50),
    A_52 = xav_push_insts(A_51, (112)(0, 7, 0), (112)(0, 7, 1), (112)(8, 15, 0), (112)(15, 12, 1)),
    A_53 = xav_push_insts(A_52, (113)(0, 0, 0), (113)(8, 12, 15), (113)(15, 15, 15)),
    A_54 = xav_gen_sse_mem(114, Xregs, MBases, MDisps, A_53),
    A_55 = xav_gen_sse_mem(115, Xregs, MBases, MDisps, A_54),
    A_56 = xav_gen_rr_ops([116, 117, 118, 119, 132, 133], XPairs, A_55),
    A_57 = xav_push_insts(A_56, (132)(4, 0), (132)(5, 8), (132)(13, 15)),
    A_58 = xav_push_insts(
        A_57,
        (120)(0, 0, 1),
        (120)(15, 4, 5),
        (120)(8, 5, 12),
        (120)(12, 12, 13),
        (120)(14, 13, 15)
    ),
    A_59 = xav_gen_sse_mem(121, Xregs, MBases, MDisps, A_58),
    A_60 = xav_gen_sse_mem(134, Xregs, MBases, MDisps, A_59),
    A_61 = xav_gen_sse_mem(135, Xregs, MBases, MDisps, A_60),
    A_62 = xav_gen_sse_mem(136, Xregs, MBases, MDisps, A_61),
    A_63 = xav_gen_aluri_ops([137], [0, 1, 3, 8, 12, 15], [0, 1, 7, 13, 16, 31], A_62),
    A_64 = xav_push_insts(A_63, (138)(0), (138)(1), (138)(3), (138)(7), (138)(8), (138)(12), (138)(15)),
    A_65 = xav_gen_sse_mem(122, Xregs, MBases, MDisps, A_64),
    A_66 = xav_push_insts(A_65, (123)(0, 7, 8), (123)(8, 12, 15), (123)(15, 0, 12)),
    A_67 = xav_push_insts(A_66, (124)(0, 7, 8), (124)(12, 15, 0), (124)(8, 8, 15)),
    A_68 = xav_push_insts(A_67, (125)(0, 7, 8), (125)(8, 12, 15), (125)(15, 8, 0)),
    A_69 = xav_gen_sse_mem(126, Xregs, MBases, MDisps, A_68),
    A_70 = xav_gen_sse_mem(127, Xregs, MBases, MDisps, A_69),
    A_71 = xav_gen_sse_mem(128, Xregs, MBases, MDisps, A_70),
    A_72 = xav_push_insts(A_71, (129)(0, 7, 8), (129)(8, 12, 15), (129)(15, 0, 12)),
    A_73 = xav_push_insts(A_72, (130)(0, 7, 8), (130)(12, 15, 0), (130)(8, 8, 15)),
    A_74 = xav_push_insts(A_73, (131)(0, 7, 8), (131)(8, 12, 15), (131)(15, 8, 0)),
    A_75 = xav_gen_r5_ops(Ccs, A_74),
    A_76 = xav_push_insts(A_75, (21)(), (0)(".Lfar")),
    lists:reverse(A_76).

%% Build IR for xa-check-enc-sizes covering all 174 active opcodes in 0..176 (adds data pseudos 46..50).
% -spec xav_build_enc_all114_ir() -> list().
xav_build_enc_all114_ir() ->
    Tail = [[50], [46, 123456789], [47, "_start"], [48, "hello_alien"], [49, 13], [50], [51]],
    xav_append_fast(xav_build_enc_code_ir(), Tail).

%% Collapse runs of spaces and tabs into single spaces for deterministic objdump comparison.
% -spec xav_collapse_ws_loop(string(), integer(), integer(), boolean(), xai_str_list()) -> string().
xav_collapse_ws_loop(S, I, N, PrevSp, Acc) ->
    case (I >= N) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            Cc = al_at(S, I),
            case ((Cc =:= 32) orelse (Cc =:= 9)) of
                true ->
                    case al_truthy(PrevSp) of
                        true -> xav_collapse_ws_loop(S, al_wrap((I + 1)), N, true, Acc);
                        false -> xav_collapse_ws_loop(S, al_wrap((I + 1)), N, true, [" " | Acc])
                    end;
                false -> xav_collapse_ws_loop(S, al_wrap((I + 1)), N, nil, [bytes_byte(Cc) | Acc])
            end
    end.

%% Trim and normalize internal horizontal whitespace in a disassembled instruction line.
% -spec xav_collapse_ws(string()) -> string().
xav_collapse_ws(S) ->
    T1 = xav_trim(S),
    xav_collapse_ws_loop(T1, 0, al_len(T1), nil, nil).

%% Truncate a disassembly line at the first occurrence of a delimiter byte (e.g. '#' or '<').
% -spec xav_strip_from_char(string(), integer()) -> string().
xav_strip_from_char(S, ChByte) ->
    P = bytes_find_byte(S, 0, ChByte),
    case (P < 0) of
        true -> S;
        false -> al_sub(S, 0, P)
    end.

%% Extract the resolved hex target address from an objdump '# <hex>' RIP-relative comment.
% -spec xav_extract_comment_addr(string()) -> any().
xav_extract_comment_addr(Raw) ->
    H = bytes_find_byte(Raw, 0, 35),
    case (H < 0) of
        true -> nil;
        false ->
            After = xav_trim(al_sub(Raw, al_wrap((H + 1)), al_len(Raw))),
            Sp = bytes_find_byte(After, 0, 32),
            Tok = case (Sp < 0) of
                true -> After;
                false -> al_sub(After, 0, Sp)
            end,
            xav_parse_hex(Tok)
    end.

%% Strip objdump comments, symbol tags, extra whitespace, and redundant bare 'rex ' prefixes.
% -spec xav_pre_clean_disasm(string()) -> string().
xav_pre_clean_disasm(Raw) ->
    S0 = xav_strip_from_char(Raw, 35),
    S1 = xav_strip_from_char(S0, 60),
    S2 = xav_collapse_ws(S1),
    case al_truthy(xav_str_starts_with_p(S2, "rex ")) of
        true -> al_sub(S2, 4, al_len(S2));
        false -> S2
    end.

%% Replace [rip+...] / [rip-...] with exact resolved target index TGT#<idx> or offset OFF#<off>!
% -spec xav_norm_rip_expr(string(), any(), xai_int_int_map(), any()) -> any().
xav_norm_rip_expr(S, RipTgt, A2i, BaseAddr) ->
    P0 = string_find(S, "[rip+", 0),
    P = case (P0 >= 0) of
        true -> P0;
        false -> string_find(S, "[rip-", 0)
    end,
    case (P < 0) of
        true -> {values, true, S, nil};
        false ->
            Rb = bytes_find_byte(S, P, 93),
            case (Rb < 0) of
                true -> {values, nil, S, "malformed [rip...] operand"};
                false -> case (RipTgt =:= nil orelse RipTgt =:= []) of
                    true -> {values, nil, S, ("missing resolved target address for RIP-relative insn: " ++ S)};
                    false -> Rep = case maps:is_key(RipTgt, A2i) of
                        true -> ("[rip->TGT#" ++ al_str(maps:get(RipTgt, A2i, nil)) ++ "]");
                        false -> ("[rip->OFF#" ++ al_str((RipTgt - BaseAddr)) ++ "]")
                    end,
                    {values, true, (al_sub(S, 0, P) ++ Rep ++ al_sub(S, al_wrap((Rb + 1)), al_len(S))), nil}
                end
            end
    end.

%% Canonicalize 32-bit GPR names to 64-bit names when comparing zero-extending mov-u32 encodings.
% -spec xav_reg32_to_64(string()) -> string().
xav_reg32_to_64(R) ->
    case (R =:= "eax") of
        true -> "rax";
        false -> case (R =:= "ecx") of
            true -> "rcx";
            false -> case (R =:= "edx") of
                true -> "rdx";
                false -> case (R =:= "ebx") of
                    true -> "rbx";
                    false -> case (R =:= "esp") of
                        true -> "rsp";
                        false -> case (R =:= "ebp") of
                            true -> "rbp";
                            false -> case (R =:= "esi") of
                                true -> "rsi";
                                false -> case (R =:= "edi") of
                                    true -> "rdi";
                                    false -> case (R =:= "r8d") of
                                        true -> "r8";
                                        false -> case (R =:= "r9d") of
                                            true -> "r9";
                                            false -> case (R =:= "r10d") of
                                                true -> "r10";
                                                false -> case (R =:= "r11d") of
                                                    true -> "r11";
                                                    false -> case (R =:= "r12d") of
                                                        true -> "r12";
                                                        false -> case (R =:= "r13d") of
                                                            true -> "r13";
                                                            false -> case (R =:= "r14d") of
                                                                true -> "r14";
                                                                false -> case (R =:= "r15d") of
                                                                    true -> "r15";
                                                                    false -> R
                                                                end
                                                            end
                                                        end
                                                    end
                                                end
                                            end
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

%% Canonicalize 8-bit GPR names to 64-bit names when comparing short test-imm7 encodings.
% -spec xav_reg8_to_64(string()) -> string().
xav_reg8_to_64(R) ->
    case (R =:= "al") of
        true -> "rax";
        false -> case (R =:= "cl") of
            true -> "rcx";
            false -> case (R =:= "dl") of
                true -> "rdx";
                false -> case (R =:= "bl") of
                    true -> "rbx";
                    false -> case (R =:= "spl") of
                        true -> "rsp";
                        false -> case (R =:= "bpl") of
                            true -> "rbp";
                            false -> case (R =:= "sil") of
                                true -> "rsi";
                                false -> case (R =:= "dil") of
                                    true -> "rdi";
                                    false -> case (R =:= "r8b") of
                                        true -> "r8";
                                        false -> case (R =:= "r9b") of
                                            true -> "r9";
                                            false -> case (R =:= "r10b") of
                                                true -> "r10";
                                                false -> case (R =:= "r11b") of
                                                    true -> "r11";
                                                    false -> case (R =:= "r12b") of
                                                        true -> "r12";
                                                        false -> case (R =:= "r13b") of
                                                            true -> "r13";
                                                            false -> case (R =:= "r14b") of
                                                                true -> "r14";
                                                                false -> case (R =:= "r15b") of
                                                                    true -> "r15";
                                                                    false -> R
                                                                end
                                                            end
                                                        end
                                                    end
                                                end
                                            end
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

%% Return true if a disassembled mnemonic is an x86-64 direct jump, call, or conditional branch.
% -spec xav_is_branch_mnem_p(string()) -> boolean().
xav_is_branch_mnem_p(M) ->
    ((M =:= "jmp") orelse
        (M =:= "call") orelse
        (M =:= "je") orelse
        (M =:= "jne") orelse
        (M =:= "jl") orelse
        (M =:= "jle") orelse
        (M =:= "jg") orelse
        (M =:= "jge") orelse
        (M =:= "jb") orelse
        (M =:= "jbe") orelse
        (M =:= "ja") orelse
        (M =:= "jae") orelse
        (M =:= "jo") orelse
        (M =:= "jno") orelse
        (M =:= "js") orelse
        (M =:= "jns")).

%% Tight NOP filter: match ONLY genuine NOP encodings (never arbitrary "data16 ..." instructions!)
% -spec xav_is_nop_line_p(string()) -> boolean().
xav_is_nop_line_p(S) ->
    case (S =:= "nop") of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case xav_str_starts_with_p(S, "nop ") of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    case xav_str_starts_with_p(S, "cs nop") of
                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                        _ ->
                            case xav_str_starts_with_p(S, "data16 cs nop") of
                                AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                _ ->
                                    case xav_str_starts_with_p(S, "data16 nop") of
                                        AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5;
                                        _ ->
                                            ((S =:= "data16 xchg ax,ax") orelse (S =:= "xchg ax,ax"))
                                    end
                            end
                    end
            end
    end.

%% Canonicalize one objdump Intel-syntax instruction, resolving exact branch and RIP targets to indices.
% -spec xav_norm_disasm_insn(string(), xai_int_int_map(), any()) -> any().
xav_norm_disasm_insn(Raw, A2i, BaseAddr) ->
    RipTgt = xav_extract_comment_addr(Raw),
    S3 = xav_pre_clean_disasm(Raw),
    S4 = case al_truthy(xav_str_starts_with_p(S3, "movabs ")) of
        true -> ("mov " ++ al_sub(S3, 7, al_len(S3)));
        false -> S3
    end,
    {values, OkR, S5, ErrR} = xav_norm_rip_expr(S4, RipTgt, A2i, BaseAddr),
    case (OkR =:= nil orelse OkR =:= []) of
        true -> {values, nil, S5, ErrR};
        false ->
            Sp = bytes_find_byte(S5, 0, 32),
            case (Sp < 0) of
                true -> {values, true, S5, nil};
                false ->
                    Mnem = al_sub(S5, 0, Sp),
                    Ops = al_sub(S5, al_wrap((Sp + 1)), al_len(S5)),
                    Cm = bytes_find_byte(Ops, 0, 44),
                    case (al_truthy(xav_is_branch_mnem_p(Mnem)) andalso
                        al_truthy(xav_all_hex_p(
                            case al_truthy(xav_str_starts_with_p(Ops, "0x")) of
                                true -> al_sub(Ops, 2, al_len(Ops));
                                false -> Ops
                            end
                        ))) of
                        true -> Btgt = xav_parse_hex(Ops),
                        case ((not (Btgt =:= nil orelse Btgt =:= [])) andalso maps:is_key(Btgt, A2i)) of
                            true -> {values, true, (Mnem ++ " TGT#" ++ al_str(maps:get(Btgt, A2i, nil))), nil};
                            false -> {values, nil, S5, ("branch/call target address " ++ Ops ++ " does not land on an instruction boundary")}
                        end;
                        false -> case (((Mnem =:= "shl") orelse (Mnem =:= "shr") orelse (Mnem =:= "sar") orelse (Mnem =:= "ror")) andalso
                            al_truthy(xav_str_ends_with_p(Ops, ",1"))) of
                            true -> {values, true, (Mnem ++ " " ++ al_sub(Ops, 0, al_wrap((al_len(Ops) - 2))) ++ ",0x1"), nil};
                            false -> case ((Mnem =:= "mov") andalso (Cm > 0)) of
                                true -> Lhs = al_sub(Ops, 0, Cm),
                                Rhs = al_sub(Ops, al_wrap((Cm + 1)), al_len(Ops)),
                                case (al_truthy(xav_str_starts_with_p(Rhs, "0x")) andalso (al_len(Rhs) =< 10)) of
                                    true -> {values, true, ("mov " ++ xav_reg32_to_64(Lhs) ++ "," ++ Rhs), nil};
                                    false -> {values, true, S5, nil}
                                end;
                                false -> case ((Mnem =:= "test") andalso (Cm > 0)) of
                                    true -> Lhs_1 = al_sub(Ops, 0, Cm),
                                    Rhs_1 = al_sub(Ops, al_wrap((Cm + 1)), al_len(Ops)),
                                    case al_truthy(xav_str_starts_with_p(Rhs_1, "0x")) of
                                        true ->
                                            V = xav_parse_hex(Rhs_1),
                                            case ((not (V =:= nil orelse V =:= [])) andalso (V >= 0) andalso (V =< 127)) of
                                                true -> {values, true, ("test " ++ xav_reg8_to_64(Lhs_1) ++ "," ++ Rhs_1), nil};
                                                false -> {values, true, S5, nil}
                                            end;
                                        false -> {values, true, S5, nil}
                                    end;
                                    false -> {values, true, S5, nil}
                                end
                            end
                        end
                    end
            end
    end.

%% Pass 1: collect (addr . body) for non-NOP insns, build addr->next-real-idx map, reject "(bad)"!
% -spec xav_parse_objdump_p1(xai_str_list(), integer(), any(), xai_int_int_map(), list({integer(), string()})) -> any().
xav_parse_objdump_p1(Lines, CurIdx, BaseAddr, A2i, Acc) ->
    case (Lines =:= nil orelse Lines =:= []) of
        true -> {values, true, lists:reverse(Acc), A2i, BaseAddr, nil};
        false ->
            Ln = al_car(Lines),
            Tab = bytes_find_byte(Ln, 0, 9),
            case (Tab < 0) of
                true -> xav_parse_objdump_p1(al_cdr(Lines), CurIdx, BaseAddr, A2i, Acc);
                false ->
                    Pfx = xav_trim(al_sub(Ln, 0, Tab)),
                    Plen = al_len(Pfx),
                    case ((Plen =:= 0) orelse (not (al_at(Pfx, al_wrap((Plen - 1))) =:= 58))) of
                        true -> xav_parse_objdump_p1(al_cdr(Lines), CurIdx, BaseAddr, A2i, Acc);
                        false ->
                            Addr = xav_parse_hex(al_sub(Pfx, 0, al_wrap((Plen - 1)))),
                            Body = xav_trim(al_sub(Ln, al_wrap((Tab + 1)), al_len(Ln))),
                            case ((Addr =:= nil orelse Addr =:= []) orelse (al_len(Body) =:= 0)) of
                                true -> xav_parse_objdump_p1(al_cdr(Lines), CurIdx, BaseAddr, A2i, Acc);
                                false -> case al_truthy(xav_str_contains_p(Body, "(bad)")) of
                                    true -> {values, nil, nil, A2i, BaseAddr, ("illegal/bad x86-64 encoding at " ++ Pfx ++ " " ++ Body)};
                                    false -> Base2 = case (BaseAddr =:= nil orelse BaseAddr =:= []) of
                                        true -> Addr;
                                        false -> BaseAddr
                                    end,
                                    A2i2 = al_put(A2i, Addr, CurIdx),
                                    Clean = xav_pre_clean_disasm(Body),
                                    case al_truthy(xav_is_nop_line_p(Clean)) of
                                        true -> xav_parse_objdump_p1(al_cdr(Lines), CurIdx, Base2, A2i2, Acc);
                                        false -> xav_parse_objdump_p1(al_cdr(Lines), al_wrap((CurIdx + 1)), Base2, A2i2, [[Addr | Body] | Acc])
                                    end
                                end
                            end
                    end
            end
    end.

%% Pass 2: normalize every instruction resolving exact branch & RIP target indices!
% -spec xav_parse_objdump_p2(list({integer(), string()}), xai_int_int_map(), any(), xai_str_list()) -> any().
xav_parse_objdump_p2(RawList, A2i, BaseAddr, Acc) ->
    case (RawList =:= nil orelse RawList =:= []) of
        true -> {values, true, lists:reverse(Acc), nil};
        false ->
            Body = al_cdr(al_car(RawList)),
            {values, Ok, Norm, Err} = xav_norm_disasm_insn(Body, A2i, BaseAddr),
            case (Ok =:= nil orelse Ok =:= []) of
                true -> {values, nil, nil, Err};
                false -> xav_parse_objdump_p2(al_cdr(RawList), A2i, BaseAddr, [Norm | Acc])
            end
    end.

%% Parse objdump output into normalized instruction list with exact branch/RIP target verification!
%% Returns (values ok-p norm-insts err-msg)
% -spec xav_parse_objdump(xai_str_list()) -> any().
xav_parse_objdump(Lines) ->
    {values, Ok1, RawList, A2i, BaseAddr, Err1} = xav_parse_objdump_p1(Lines, 0, nil, #{}, nil),
    case (Ok1 =:= nil orelse Ok1 =:= []) of
        true -> {values, nil, nil, Err1};
        false -> xav_parse_objdump_p2(RawList, A2i, BaseAddr, nil)
    end.

%% Compare normalized direct-ELF64 and GNU-as disassembly streams 1-to-1 and report the first divergence.
% -spec xav_cmp_disasm_loop(xai_str_list(), xai_str_list(), integer()) -> any().
xav_cmp_disasm_loop(Xs, Ys, Idx) ->
    case ((Xs =:= nil orelse Xs =:= []) andalso (Ys =:= nil orelse Ys =:= [])) of
        true -> {values, true, Idx, nil};
        false -> case ((Xs =:= nil orelse Xs =:= []) orelse (Ys =:= nil orelse Ys =:= [])) of
            true -> {values, nil, Idx, ("instruction count mismatch at #" ++ al_str(Idx) ++ " (ELF=" ++ case (Xs =:= nil orelse Xs =:= []) of
    true -> "<EOF>";
    false -> al_car(Xs)
end ++ ", GAS=" ++ case (Ys =:= nil orelse Ys =:= []) of
    true -> "<EOF>";
    false -> al_car(Ys)
end ++ ")")};
            false -> case (not (al_car(Xs) =:= al_car(Ys))) of
                true -> {values, nil, Idx, ("disassembly mismatch at #" ++ al_str(Idx) ++ ": ELF='" ++ al_car(Xs) ++ "' vs GAS='" ++ al_car(Ys) ++ "'")};
                false -> xav_cmp_disasm_loop(al_cdr(Xs), al_cdr(Ys), al_wrap((Idx + 1)))
            end
        end
    end.

%% Disassemble an ELF64 binary (handles sectionless Alien ELF64 via PT_LOAD[0] p_filesz!)
% !caps: (!fs-ro !exec)
% -spec xav_disasm_elf(string(), string()) -> any().
xav_disasm_elf(Objdump, ElfPath) ->
    xav_bind_ok(
        fun xav_fail3/1,
        ((ok1(out1))(xav_run_cmd([Objdump, "-d", "-M", "intel", "--no-show-raw-insn", ElfPath], "objdump ELF"), out1))((pok1(ins1, err1))(xav_parse_objdump(xav_split_lines(out1)))),
        case (not (ins1 =:= nil orelse ins1 =:= [])) of
            true -> {values, true, ins1, nil};
            false ->
                Raw = read_file(ElfPath),
                Rlen = al_len(Raw),
                case (Rlen < 176) of
                    true -> {values, nil, nil, "ELF binary smaller than 176 bytes"};
                    false ->
                        CodeEnd = bytes_u64_at(Raw, 96),
                        case ((CodeEnd < 176) orelse (CodeEnd > Rlen)) of
                            true -> {values, nil, nil, ("invalid ELF PT_LOAD[0] filesz=" ++ al_str(CodeEnd))};
                            false ->
                                xav_bind_ok(
                                    fun xav_fail3/1,
                                    ((ok2(out2))(xav_run_cmd(
                                        [
                                            Objdump,
                                            "-D",
                                            "-b",
                                            "binary",
                                            "-m",
                                            "i386:x86-64",
                                            "-M",
                                            "intel",
                                            "--no-show-raw-insn",
                                            "--start-address=176",
                                            ("--stop-address=" ++ al_str(CodeEnd)),
                                            ElfPath
                                        ],
                                        "objdump binary ELF"
                                    ), out2))(),
                                    xav_parse_objdump(xav_split_lines(out2))
                                )
                        end
                end
        end
    ).

%% Full Part B encoder cross-checker
%% Returns (values ok-p summary-msg)
%% Fallback encoder gate returning (values ok msg skip-line) without stdout I/O so workers never interleave output.
% !caps: (!fs !exec)
% -spec xav_run_check_sizes_only_quiet(string(), string()) -> any().
xav_run_check_sizes_only_quiet(Comp, Td) ->
    PAll = xav_path_join(Td, "enc_all114.ir"),
    SkipMsg = "[SKIP] encoder ELF64-vs-objdump (and GAS) cross-check: objdump not found",
    write_file(PAll, xav_fmt_ir_loop(xav_build_enc_all114_ir(), nil)),
    {values, OkSz, OutSz} = xav_run_cmd([Comp, "--call", "xa-check-enc-sizes", "--aln-file-arg", PAll], "xa-check-enc-sizes"),
    case (OkSz =:= nil orelse OkSz =:= []) of
        true -> {values, nil, OutSz, SkipMsg};
        false ->
            SSz = xav_trim(OutSz),
            case (not al_truthy(xav_str_contains_p(SSz, "OK:"))) of
                true -> {values, nil, ("xa-check-enc-sizes did not report OK:<N>: " ++ SSz), SkipMsg};
                false -> {values, true, ("sizes=" ++ SSz ++ " elf_vs_gas=SKIPPED(objdump not found)"), SkipMsg}
            end
    end.

%% Fallback encoder gate when objdump is unavailable: verify exact instruction size predictions via xa-check-enc-sizes.
% !caps: (!io !fs !exec)
% -spec xav_run_check_sizes_only(string(), string()) -> any().
xav_run_check_sizes_only(Comp, Td) ->
    {values, Ok, Msg, SkipMsg} = xav_run_check_sizes_only_quiet(Comp, Td),
    case (not (SkipMsg =:= nil orelse SkipMsg =:= [])) of
        true -> print(SkipMsg);
        false -> nil
    end,
    {values, Ok, Msg}.

%% Part B encoder cross-checker returning (values ok msg skip-line) for race-free worker execution.
% !caps: (!fs !exec)
% -spec xav_run_check_encoder_quiet(string(), string()) -> any().
xav_run_check_encoder_quiet(Comp, Td) ->
    Objdump = xav_resolve_tool("objdump"),
    Gas = xav_resolve_tool("as"),
    case (Objdump =:= nil orelse Objdump =:= []) of
        true -> xav_run_check_sizes_only_quiet(Comp, Td);
        false ->
            Ir114 = xav_build_enc_all114_ir(),
            Ircode = xav_build_enc_code_ir(),
            PAll = xav_path_join(Td, "enc_all114.ir"),
            PCode = xav_path_join(Td, "enc_code.ir"),
            PElf = xav_path_join(Td, "enc_direct.elf"),
            PGas = xav_path_join(Td, "enc_gas.s"),
            PObj = xav_path_join(Td, "enc_gas.o"),
            write_file(PAll, xav_fmt_ir_loop(Ir114, nil)),
            write_file(PCode, xav_fmt_ir_loop(Ircode, nil)),
            {values, OkSz, OutSz} = xav_run_cmd([Comp, "--call", "xa-check-enc-sizes", "--aln-file-arg", PAll], "xa-check-enc-sizes"),
            case (OkSz =:= nil orelse OkSz =:= []) of
                true -> {values, nil, OutSz, nil};
                false ->
                    SSz = xav_trim(OutSz),
                    case (not al_truthy(xav_str_contains_p(SSz, "OK:"))) of
                        true -> {values, nil, ("xa-check-enc-sizes did not report OK:<N>: " ++ SSz), nil};
                        false ->
                            {values, OkElf, OutElf} = xav_run_cmd(
                                [Comp, "--call", "xa-assemble-raw-ir-elf", "--aln-file-arg", PCode, "--out-elf", PElf],
                                "xa-assemble-raw-ir-elf"
                            ),
                            case (OkElf =:= nil orelse OkElf =:= []) of
                                true -> {values, nil, OutElf, nil};
                                false ->
                                    {values, OkDe, ElfIns, ErrDe} = xav_disasm_elf(Objdump, PElf),
                                    case (OkDe =:= nil orelse OkDe =:= []) of
                                        true -> {values, nil, ErrDe, nil};
                                        false ->
                                            NElf = xav_list_len(ElfIns),
                                            case (NElf =:= 0) of
                                                true -> {values, nil, "ELF disassembly produced 0 instructions", nil};
                                                false -> case (Gas =:= nil orelse Gas =:= []) of
                                                    true -> {values, true, ("sizes=" ++ SSz ++ " elf_insns=" ++ al_str(NElf) ++ " elf_vs_gas=SKIPPED(as not found)"), "[SKIP] encoder ELF64-vs-GAS cross-check: as not found"};
                                                    false -> {values, OkG, OutG} = xav_run_cmd(
                                                        [Comp, "--call", "xa-emit-raw-ir-gas-to", "--aln-file-arg", PCode, "--arg", PGas],
                                                        "xa-emit-raw-ir-gas-to"
                                                    ),
                                                    case (OkG =:= nil orelse OkG =:= []) of
                                                        true -> {values, nil, OutG, nil};
                                                        false ->
                                                            {values, OkAs, OutAs} = xav_run_cmd([Gas, "--64", PGas, "-o", PObj], "gnu-as"),
                                                            case (OkAs =:= nil orelse OkAs =:= []) of
                                                                true -> {values, nil, OutAs, nil};
                                                                false ->
                                                                    {values, OkDg, OutDg} = xav_run_cmd([Objdump, "-d", "-M", "intel", "--no-show-raw-insn", PObj], "objdump GAS .o"),
                                                                    case (OkDg =:= nil orelse OkDg =:= []) of
                                                                        true -> {values, nil, OutDg, nil};
                                                                        false ->
                                                                            {values, PokG, GasIns, ErrG} = xav_parse_objdump(xav_split_lines(OutDg)),
                                                                            case (PokG =:= nil orelse PokG =:= []) of
                                                                                true -> {values, nil, ErrG, nil};
                                                                                false ->
                                                                                    {values, OkCmp, Cnt, Cerr} = xav_cmp_disasm_loop(ElfIns, GasIns, 0),
                                                                                    case (OkCmp =:= nil orelse OkCmp =:= []) of
                                                                                        true -> {values, nil, Cerr, nil};
                                                                                        false -> {values, true, ("sizes=" ++ SSz ++ " elf_vs_gas=" ++ al_str(Cnt) ++ "/" ++ al_str(Cnt) ++ " exact_match=100%"), nil}
                                                                                    end
                                                                            end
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

%% Part B driver: verify opcode size predictions, direct ELF64 disassembly, and 1-to-1 ELF64 vs GNU-as parity.
% !caps: (!io !fs !exec)
% -spec xav_run_check_encoder(string(), string()) -> any().
xav_run_check_encoder(Comp, Td) ->
    {values, Ok, Msg, SkipMsg} = xav_run_check_encoder_quiet(Comp, Td),
    case (not (SkipMsg =:= nil orelse SkipMsg =:= [])) of
        true -> print(SkipMsg);
        false -> nil
    end,
    {values, Ok, Msg}.

%% Return the built-in suite of fault-injection IR cases that the CFG/GC/clobber verifier must reject.
xav_negative_tests() ->
    [
        xav_neg_case(
            "neg-stack-unbalanced",
            nil,
            [0, "xfn_neg1"],
            [10, 7, 0],
            [5, "e", ".L1"],
            [18, 0],
            [0, ".L1"],
            [21]
        ),
        xav_neg_case("neg-stack-ret-non0", nil, [0, "xfn_neg2"], [18, 0], [21]),
        xav_neg_case("neg-leaf-clobber-rbx", nil, [0, "xfn_neg3"], [4, 3, 8], [21]),
        xav_neg_case(
            "neg-framed-missing-r14-restore",
            nil,
            [0, "xfn_neg4"],
            [18, 5],
            [1, 5, 4],
            [20, 3],
            [18, 3],
            [18, 14],
            [18, 15],
            [4, 14, 16],
            [2, 15, 5, -32],
            [2, 3, 5, -16],
            [1, 4, 5],
            [19, 5],
            [21]
        ),
        xav_neg_framed("neg-float-in-gc-slot", nil, "xfn_neg5", 4, [20, 7], [92, 0, 7], [96, 5, -40, 0]),
        xav_neg_framed(
            "neg-raw-gpr-in-gc-slot-at-call",
            nil,
            "xfn_neg6",
            4,
            [20, 7],
            [92, 0, 7],
            [93, 0, 0],
            [3, 5, -40, 0],
            [4, 7, 8],
            [4, 6, 7],
            [9, "rt_b_cons"]
        ),
        xav_neg_framed(
            "neg-load32-raw-in-gc-slot-at-call",
            nil,
            "xfn_neg6b",
            4,
            [20, 7],
            [135, 0, 7, 0],
            [3, 5, -40, 0],
            [4, 7, 8],
            [4, 6, 7],
            [9, "rt_b_cons"]
        ),
        xav_neg_framed(
            "neg-ror32-raw-in-gc-slot-at-call",
            nil,
            "xfn_neg6c",
            4,
            [20, 7],
            [4, 0, 8],
            [137, 0, 3],
            [3, 5, -40, 0],
            [4, 7, 8],
            [4, 6, 7],
            [9, "rt_b_cons"]
        ),
        xav_neg_framed(
            "neg-bswap32-raw-in-gc-slot-at-call",
            nil,
            "xfn_neg6d",
            4,
            [20, 7],
            [4, 0, 8],
            [138, 0],
            [3, 5, -40, 0],
            [4, 7, 8],
            [4, 6, 7],
            [9, "rt_b_cons"]
        ),
        xav_neg_framed(
            "neg-store32-taints-gc-slot-at-call",
            nil,
            "xfn_neg6e",
            4,
            [20, 7],
            [4, 0, 8],
            [3, 5, -40, 0],
            [136, 5, -40, 0],
            [4, 7, 8],
            [4, 6, 7],
            [9, "rt_b_cons"]
        ),
        xav_neg_framed(
            "neg-noalloc-calls-alloc",
            true,
            "xfn_neg7",
            0,
            [4, 7, 8],
            [4, 6, 7],
            [9, "rt_b_cons"]
        ),
        xav_neg_case(
            "neg-caller-saved-r9-clobber",
            nil,
            [0, "xfn_foo"],
            [4, 0, 8],
            [21],
            [0, "xfn_neg8"],
            [18, 5],
            [1, 5, 4],
            [20, 3],
            [18, 3],
            [18, 14],
            [18, 15],
            [4, 9, 8],
            [9, "xfn_foo"],
            [23, 0, 9],
            [2, 15, 5, -32],
            [2, 14, 5, -24],
            [2, 3, 5, -16],
            [1, 4, 5],
            [19, 5],
            [21]
        ),
        xav_neg_case(
            "neg-caller-saved-xmm12-clobber",
            nil,
            [0, "xfn_foo"],
            [4, 0, 8],
            [21],
            [0, "xfn_neg9"],
            [18, 5],
            [1, 5, 4],
            [20, 3],
            [18, 3],
            [18, 14],
            [18, 15],
            [92, 12, 7],
            [9, "xfn_foo"],
            [92, 0, 0],
            [86, 0, 12],
            [2, 15, 5, -32],
            [2, 14, 5, -24],
            [2, 3, 5, -16],
            [1, 4, 5],
            [19, 5],
            [21]
        ),
        xav_neg_case("neg-sib-idx-rsp", nil, [0, "xfn_neg10"], [44, 0, 3, 4], [21]),
        xav_neg_framed("neg-write-retaddr", nil, "xfn_neg11", 3, [4, 0, 0], [3, 5, 8, 0]),
        xav_neg_framed("neg-c1-sandbox-tick-dead", nil, "xfn_neg12", 3, [9, "rt_sandbox_tick"], [4, 13, 0]),
        xav_neg_case("neg-c2-leaf-rbp-clobber", nil, [0, "xfn_neg13"], [4, 5, 8], [21]),
        xav_neg_case(
            "neg-c2-unsaved-rbx-restore",
            nil,
            [0, "xfn_neg14"],
            [18, 5],
            [1, 5, 4],
            [20, 3],
            [18, 0],
            [18, 14],
            [18, 15],
            [4, 3, 16],
            [2, 15, 5, -32],
            [2, 14, 5, -24],
            [2, 3, 5, -16],
            [1, 4, 5],
            [19, 5],
            [21]
        ),
        xav_neg_case(
            "neg-c2-push-before-rbp",
            nil,
            [0, "xfn_neg15"],
            [18, 0],
            [18, 5],
            [1, 5, 4],
            [20, 3],
            [18, 3],
            [18, 14],
            [18, 15],
            [2, 15, 5, -32],
            [2, 14, 5, -24],
            [2, 3, 5, -16],
            [1, 4, 5],
            [19, 5],
            [21]
        ),
        xav_neg_case(
            "neg-c3-pre-prodone-retaddr",
            nil,
            [0, "xfn_neg16"],
            [18, 5],
            [1, 5, 4],
            [20, 3],
            [18, 3],
            [18, 14],
            [4, 0, 0],
            [3, 5, 8, 0],
            [18, 15],
            [2, 15, 5, -32],
            [2, 14, 5, -24],
            [2, 3, 5, -16],
            [1, 4, 5],
            [19, 5],
            [21]
        ),
        xav_neg_framed("neg-c3-sib-retaddr", nil, "xfn_neg17", 3, [4, 1, 1], [4, 0, 0], [45, 5, 1, 0]),
        xav_neg_framed("neg-c3-rsp-retaddr", nil, "xfn_neg18", 3, [4, 0, 0], [3, 4, 40, 0]),
        xav_neg_framed(
            "neg-c3-32b-overflow",
            nil,
            "xfn_neg19",
            3,
            [12, 4, 8],
            [113, 0, 0, 0],
            [107, 5, -40, 0]
        ),
        xav_neg_framed(
            "neg-c4-nslots-too-big",
            nil,
            "xfn_neg20",
            100,
            [4, 7, 8],
            [4, 6, 7],
            [9, "rt_b_cons"]
        ),
        xav_neg_framed(
            "neg-c4-push-raw-gc",
            nil,
            "xfn_neg21",
            4,
            [92, 0, 7],
            [93, 0, 0],
            [18, 0],
            [4, 7, 8],
            [4, 6, 7],
            [9, "rt_b_cons"]
        ),
        xav_neg_framed(
            "neg-c4-launder-raw-add",
            nil,
            "xfn_neg22",
            4,
            [20, 7],
            [92, 0, 7],
            [93, 0, 0],
            [11, 0, 1],
            [3, 5, -40, 0],
            [4, 7, 8],
            [4, 6, 7],
            [9, "rt_b_cons"]
        ),
        xav_neg_case(
            "neg-c5-noalloc-gap",
            true,
            [0, "xfn_neg23"],
            [18, 5],
            [1, 5, 4],
            [4, 0, 0],
            [20, 0],
            [18, 3],
            [18, 14],
            [18, 15],
            [4, 7, 8],
            [4, 6, 7],
            [9, "rt_b_cons"],
            [2, 15, 5, -32],
            [2, 14, 5, -24],
            [2, 3, 5, -16],
            [1, 4, 5],
            [19, 5],
            [21]
        ),
        xav_neg_case(
            "neg-c6-fallthrough-eof",
            nil,
            [0, "xfn_neg24"],
            [18, 5],
            [1, 5, 4],
            [20, 3],
            [18, 3],
            [18, 14],
            [18, 15],
            [4, 0, 8]
        ),
        xav_neg_case(
            "neg-c6-call-dead-label",
            nil,
            [0, "xfn_victim"],
            [4, 0, 8],
            [21],
            [0, ".Lsecret"],
            [4, 13, 0],
            [21],
            [0, "xfn_neg25"],
            [18, 5],
            [1, 5, 4],
            [20, 3],
            [18, 3],
            [18, 14],
            [18, 15],
            [9, ".Lsecret"],
            [2, 15, 5, -32],
            [2, 14, 5, -24],
            [2, 3, 5, -16],
            [1, 4, 5],
            [19, 5],
            [21]
        ),
        xav_neg_framed(
            "neg-h1-axpy-xmm8",
            nil,
            "xfn_neg26",
            3,
            [92, 8, 7],
            [9, "rt_b_f64_vec_axpy"],
            [92, 0, 0],
            [86, 0, 8]
        ),
        xav_neg_case(
            "neg-h2-user-call-rdx",
            nil,
            [0, "xfn_foo"],
            [4, 0, 8],
            [21],
            [0, "xfn_neg27"],
            [18, 5],
            [1, 5, 4],
            [20, 3],
            [18, 3],
            [18, 14],
            [18, 15],
            [4, 2, 16],
            [9, "xfn_foo"],
            [23, 0, 2],
            [2, 15, 5, -32],
            [2, 14, 5, -24],
            [2, 3, 5, -16],
            [1, 4, 5],
            [19, 5],
            [21]
        ),
        xav_neg_case("neg-h3-r12-rewind", nil, [0, "xfn_neg28"], [12, 12, 65536], [21]),
        xav_neg_framed(
            "neg-h3-r12-stale-gc",
            nil,
            "xfn_neg29",
            3,
            [1, 3, 12],
            [11, 3, 16],
            [4, 7, 8],
            [4, 6, 7],
            [9, "rt_b_cons"],
            [1, 12, 3]
        ),
        xav_neg_case(
            "neg-f1-unframed-gc-call",
            nil,
            [0, "xfn_neg30"],
            [12, 4, 8],
            [4, 7, 8],
            [4, 6, 7],
            [9, "rt_b_cons"],
            [11, 4, 8],
            [21]
        ),
        xav_neg_case(
            "neg-f1-f64-at-call",
            true,
            [0, "xfn_neg31$f64"],
            [12, 4, 8],
            [9, "rt_b_at"],
            [11, 4, 8],
            [21]
        ),
        xav_neg_framed("neg-f2-rt-at-xmm0", nil, "xfn_neg32", 3, [92, 0, 7], [9, "rt_b_at"], [86, 0, 0]),
        xav_neg_framed(
            "neg-f3-raw-imm-gc-slot",
            nil,
            "xfn_neg33",
            4,
            [20, 7],
            [4, 0, 5],
            [3, 5, -40, 0],
            [9, "rt_gc"]
        ),
        xav_neg_framed(
            "neg-f3-push-pop-raw-rbx",
            nil,
            "xfn_neg34",
            4,
            [20, 7],
            [36, 3, 1],
            [18, 3],
            [19, 3],
            [9, "rt_gc"]
        ),
        xav_neg_framed(
            "neg-f3-syscall-raw-gc",
            nil,
            "xfn_neg35",
            4,
            [20, 7],
            [4, 0, 24],
            [53],
            [3, 5, -40, 0],
            [9, "rt_gc"]
        ),
        xav_neg_case(
            "neg-f4-rt-gadget-lbl",
            nil,
            [0, "xfn_neg36"],
            [4, 0, 8],
            [21],
            [0, "rt_evil"],
            [4, 13, 0],
            [21]
        ),
        xav_neg_case(
            "neg-f4-empty-jtbl-spoof",
            nil,
            [0, "xfn_neg37"],
            [18, 5],
            [1, 5, 4],
            [20, 3],
            [18, 3],
            [18, 14],
            [18, 15],
            [15, 10, "xfn_other.Lctbl_0"],
            [44, 0, 10, 1],
            [60, 0]
        ),
        xav_neg_framed(
            "neg-f3-lea-r10-raw",
            nil,
            "xfn_neg38",
            4,
            [20, 7],
            [36, 10, 3],
            [14, 3, 10, 1],
            [9, "rt_gc"]
        ),
        xav_neg_framed(
            "neg-f3-imul-raw-imm",
            nil,
            "xfn_neg39",
            4,
            [20, 7],
            [4, 0, 13],
            [4, 1, 5],
            [36, 0, 3],
            [37, 0, 1],
            [3, 5, -40, 0],
            [9, "rt_gc"]
        ),
        xav_neg_framed(
            "neg-map-keys-xmm-clobber",
            nil,
            "xfn_neg40",
            3,
            [92, 0, 7],
            [9, "rt_b_map_keys"],
            [86, 0, 0]
        ),
        xav_neg_case(
            "neg-r5-8-push-r15",
            nil,
            [0, "xfn_clobber_r15_via_push"],
            [18, 5],
            [1, 5, 4],
            [20, 3],
            [18, 3],
            [18, 14],
            [18, 15],
            [11, 4, 8],
            [4, 0, 7992],
            [18, 0],
            [4, 15, 0],
            [2, 15, 5, -32],
            [2, 14, 5, -24],
            [2, 3, 5, -16],
            [1, 4, 5],
            [19, 5],
            [21]
        ),
        xav_neg_case(
            "neg-r5-8-nslots-smash",
            nil,
            [0, "xfn_smash_nslots"],
            [18, 5],
            [1, 5, 4],
            [20, 4],
            [18, 3],
            [18, 14],
            [18, 15],
            [20, 7],
            [11, 4, 40],
            [20, 999999],
            [12, 4, 24],
            [20, 7],
            [4, 7, 8],
            [4, 6, 7],
            [9, "rt_b_cons"],
            [2, 15, 5, -32],
            [2, 14, 5, -24],
            [2, 3, 5, -16],
            [1, 4, 5],
            [19, 5],
            [21]
        ),
        xav_neg_framed("neg-r5-8-pop-protected", nil, "xfn_pop_prot", 3, [19, 0], [18, 0]),
        xav_neg_framed(
            "neg-r5-9-corrupt-gc-ptr",
            nil,
            "xfn_corrupt_gc_ptr",
            4,
            [20, 7],
            [4, 0, 0],
            [11, 0, 1],
            [3, 5, -40, 0],
            [4, 7, 8],
            [4, 6, 7],
            [9, "rt_b_cons"]
        ),
        xav_neg_case(
            "neg-r5-9-codeptr-gc",
            nil,
            [0, "xfn_other"],
            [4, 0, 0],
            [21],
            [0, "xfn_codeptr_gc"],
            [18, 5],
            [1, 5, 4],
            [20, 4],
            [18, 3],
            [18, 14],
            [18, 15],
            [20, 7],
            [15, 0, "xfn_other"],
            [3, 5, -40, 0],
            [4, 7, 8],
            [4, 6, 7],
            [9, "rt_b_cons"],
            [2, 15, 5, -32],
            [2, 14, 5, -24],
            [2, 3, 5, -16],
            [1, 4, 5],
            [19, 5],
            [21]
        ),
        xav_neg_case(
            "neg-r5-9-codeptr-add4-gc",
            nil,
            [0, "xfn_other2"],
            [4, 0, 0],
            [21],
            [0, "xfn_codeptr_add4_gc"],
            [18, 5],
            [1, 5, 4],
            [20, 4],
            [18, 3],
            [18, 14],
            [18, 15],
            [20, 7],
            [15, 0, "xfn_other2"],
            [11, 0, 4],
            [3, 5, -40, 0],
            [4, 7, 8],
            [4, 6, 7],
            [9, "rt_b_cons"],
            [2, 15, 5, -32],
            [2, 14, 5, -24],
            [2, 3, 5, -16],
            [1, 4, 5],
            [19, 5],
            [21]
        ),
        xav_neg_framed(
            "neg-r5-9-lea-rm-forge-gc",
            nil,
            "xfn_lea_rm_forge",
            4,
            [20, 7],
            [4, 0, 0],
            [14, 0, 0, 1],
            [3, 5, -40, 0],
            [4, 7, 8],
            [4, 6, 7],
            [9, "rt_b_cons"]
        ),
        xav_neg_case(
            "neg-rev-h1-epilogue-add-rsp-rbp",
            nil,
            [0, "xfn_rev_h1a"],
            [18, 5],
            [1, 5, 4],
            [20, 3],
            [18, 3],
            [18, 14],
            [18, 15],
            [2, 15, 5, -32],
            [2, 14, 5, -24],
            [2, 3, 5, -16],
            [1, 4, 5],
            [11, 4, 8],
            [4, 0, 0],
            [18, 0],
            [19, 5],
            [21]
        ),
        xav_neg_case(
            "neg-rev-h1-preframe-pop-rbp",
            nil,
            [0, "xfn_rev_h1b"],
            [18, 5],
            [19, 0],
            [18, 0],
            [19, 5],
            [21]
        ),
        xav_neg_case(
            "neg-rev-h2-incomplete-pro-pushi",
            nil,
            [0, "xfn_rev_h2a"],
            [18, 5],
            [1, 5, 4],
            [20, 3],
            [20, 1],
            [18, 14],
            [18, 15],
            [2, 15, 5, -32],
            [2, 14, 5, -24],
            [1, 4, 5],
            [19, 5],
            [21]
        ),
        xav_neg_case(
            "neg-rev-h2-incomplete-pro-raw-push",
            nil,
            [0, "xfn_rev_h2b"],
            [18, 5],
            [1, 5, 4],
            [20, 3],
            [18, 3],
            [18, 0],
            [18, 15],
            [2, 15, 5, -32],
            [2, 3, 5, -16],
            [1, 4, 5],
            [19, 5],
            [21]
        ),
        xav_neg_framed(
            "neg-rev-h3-and-ri-tag-forge",
            nil,
            "xfn_rev_h3a",
            4,
            [20, 7],
            [4, 0, 7],
            [31, 0, 1],
            [3, 5, -40, 0],
            [4, 7, 8],
            [4, 6, 7],
            [9, "rt_b_cons"]
        ),
        xav_neg_framed(
            "neg-rev-h3-not-r-tag-forge",
            nil,
            "xfn_rev_h3b",
            4,
            [20, 7],
            [4, 0, 8],
            [62, 0],
            [3, 5, -40, 0],
            [4, 7, 8],
            [4, 6, 7],
            [9, "rt_b_cons"]
        ),
        xav_neg_framed(
            "neg-rev-h3-neg-nil-tag-forge",
            nil,
            "xfn_rev_h3c",
            4,
            [20, 7],
            [4, 0, 7],
            [61, 0],
            [3, 5, -40, 0],
            [4, 7, 8],
            [4, 6, 7],
            [9, "rt_b_cons"]
        ),
        xav_neg_framed(
            "neg-rev-h3-sub-rr-nil-tag-forge",
            nil,
            "xfn_rev_h3d",
            4,
            [20, 7],
            [4, 0, 8],
            [4, 1, 7],
            [24, 0, 1],
            [3, 5, -40, 0],
            [4, 7, 8],
            [4, 6, 7],
            [9, "rt_b_cons"]
        ),
        xav_neg_case(
            "neg-rev-m2-xstr-code-fn",
            nil,
            [0, "xstr_fake_code"],
            [4, 0, 0],
            [21],
            [0, "xfn_rev_m2a"],
            [18, 5],
            [1, 5, 4],
            [20, 4],
            [18, 3],
            [18, 14],
            [18, 15],
            [20, 7],
            [15, 0, "xstr_fake_code"],
            [11, 0, 2],
            [3, 5, -40, 0],
            [4, 7, 8],
            [4, 6, 7],
            [9, "rt_b_cons"],
            [2, 15, 5, -32],
            [2, 14, 5, -24],
            [2, 3, 5, -16],
            [1, 4, 5],
            [19, 5],
            [21]
        ),
        xav_neg_framed(
            "neg-rev-m2-xstr-local-lbl",
            nil,
            "xfn_rev_m2b",
            4,
            [20, 7],
            [0, "xstr_local_code"],
            [15, 0, "xstr_local_code"],
            [11, 0, 2],
            [3, 5, -40, 0],
            [4, 7, 8],
            [4, 6, 7],
            [9, "rt_b_cons"]
        ),
        xav_neg_framed(
            "neg-gcd-count-covers-uninit",
            nil,
            "xfn_neggcd1",
            3,
            [12, 4, 16],
            [142, 5, -8, 4],
            [4, 7, 8],
            [4, 6, 7],
            [9, "rt_b_cons"]
        ),
        xav_neg_framed(
            "neg-gcd-count-covers-stale",
            nil,
            "xfn_neggcd2",
            3,
            [12, 4, 16],
            [4, 0, 8],
            [3, 5, -40, 0],
            [4, 7, 8],
            [4, 6, 7],
            [9, "rt_b_cons"],
            [142, 5, -8, 4],
            [9, "rt_b_cons"]
        ),
        xav_neg_framed("neg-gcd-count-below-roots", nil, "xfn_neggcd3", 3, [12, 4, 16], [142, 5, -8, 2]),
        xav_neg_framed("neg-gcd-count-exceeds-frame", nil, "xfn_neggcd4", 3, [142, 5, -8, 4]),
        xav_neg_framed(
            "neg-gcd-live-slot-uncounted",
            nil,
            "xfn_neggcd5",
            3,
            [12, 4, 16],
            [4, 7, 8],
            [4, 6, 7],
            [9, "rt_b_cons"],
            [3, 5, -40, 0],
            [4, 7, 8],
            [4, 6, 7],
            [9, "rt_b_cons"],
            [2, 0, 5, -40]
        ),
        xav_neg_framed("neg-gcd-read-never-written", nil, "xfn_neggcd6", 3, [12, 4, 16], [2, 0, 5, -40]),
        xav_neg_framed(
            "neg-gcd-merge-raw-in-scanned-slot",
            nil,
            "xfn_neggcd7",
            3,
            [12, 4, 16],
            [142, 5, -40, 7],
            [10, 7, 0],
            [5, "e", ".Lgcd7"],
            [142, 5, -8, 4],
            [0, ".Lgcd7"],
            [4, 0, 1],
            [3, 5, -40, 0],
            [4, 7, 8],
            [4, 6, 7],
            [9, "rt_b_cons"]
        ),
        xav_neg_framed(
            "neg-gcd-staged-outside-window",
            nil,
            "xfn_neggcd8",
            3,
            [12, 4, 16],
            [142, 5, -40, 7],
            [142, 5, -48, 7],
            [14, 6, 5, -48],
            [4, 7, 2],
            [9, "rt_b_list"]
        ),
        xav_neg_framed("neg-gcd-count-above-limit", nil, "xfn_neggcd9", 3, [12, 4, 512], [142, 5, -8, 55]),
        xav_neg_framed(
            "neg-gcd-count-covers-raw-float",
            nil,
            "xfn_neggcd10",
            3,
            [12, 4, 16],
            [92, 0, 7],
            [96, 4, 8, 0],
            [142, 5, -8, 4],
            [4, 7, 8],
            [4, 6, 7],
            [9, "rt_b_cons"]
        ),
        xav_neg_framed(
            "neg-gcd-movss-uninit-read",
            nil,
            "xfn_neggcd11",
            3,
            [12, 4, 16],
            [92, 0, 7],
            [115, 4, 8, 0],
            [2, 0, 5, -40]
        ),
        xav_neg_framed(
            "neg-gcd-unaligned-movsd-uninit-read",
            nil,
            "xfn_neggcd12",
            3,
            [12, 4, 16],
            [92, 0, 7],
            [96, 5, -44, 0],
            [2, 0, 5, -48]
        ),
        xav_neg_framed(
            "neg-gcd-stale-movss-launder",
            nil,
            "xfn_neggcd13",
            3,
            [12, 4, 16],
            [4, 7, 8],
            [4, 6, 7],
            [9, "rt_b_cons"],
            [3, 5, -48, 0],
            [4, 7, 8],
            [4, 6, 7],
            [9, "rt_b_cons"],
            [92, 0, 0],
            [115, 5, -48, 0],
            [2, 1, 5, -48]
        ),
        xav_neg_framed(
            "neg-gcd-partial-gpr-below-window",
            nil,
            "xfn_neggcd14",
            3,
            [12, 4, 16],
            [4, 0, 8],
            [3, 5, -40, 0],
            [4, 1, 12345],
            [136, 5, -40, 1],
            [142, 5, -8, 4],
            [4, 7, 8],
            [4, 6, 7],
            [9, "rt_b_cons"]
        ),
        xav_neg_framed(
            "neg-gcd-unaligned-gpr-below-window",
            nil,
            "xfn_neggcd15",
            3,
            [12, 4, 16],
            [4, 0, 8],
            [3, 5, -40, 0],
            [3, 5, -48, 0],
            [4, 1, 12345],
            [3, 5, -44, 1],
            [142, 5, -8, 5],
            [4, 7, 8],
            [4, 6, 7],
            [9, "rt_b_cons"]
        ),
        xav_neg_framed(
            "neg-n20-or-clobbered-alias",
            nil,
            "xfn_negn20a",
            4,
            [20, 7],
            [4, 0, 8],
            [4, 6, 8],
            [1, 7, 0],
            [4, 7, 7],
            [25, 0, 6],
            [13, 0, 7],
            [5, "ne", "rt_err_not_num"],
            [1, 0, 7],
            [23, 0, 6],
            [3, 5, -40, 0],
            [4, 7, 8],
            [4, 6, 7],
            [9, "rt_b_cons"]
        ),
        xav_neg_framed(
            "neg-n20-add-not-or-guard",
            nil,
            "xfn_negn20b",
            4,
            [20, 7],
            [4, 0, 7],
            [4, 6, 8],
            [1, 7, 0],
            [23, 0, 6],
            [13, 0, 7],
            [5, "ne", "rt_err_not_num"],
            [1, 0, 7],
            [23, 0, 6],
            [3, 5, -40, 0],
            [4, 7, 8],
            [4, 6, 7],
            [9, "rt_b_cons"]
        ),
        xav_neg_framed(
            "neg-n20-wrong-edge-je",
            nil,
            "xfn_negn20c",
            4,
            [20, 7],
            [4, 0, 7],
            [4, 6, 8],
            [1, 7, 0],
            [25, 0, 6],
            [13, 0, 7],
            [5, "e", ".Ln20c_ok"],
            [1, 0, 7],
            [23, 0, 6],
            [3, 5, -40, 0],
            [0, ".Ln20c_ok"],
            [4, 7, 8],
            [4, 6, 7],
            [9, "rt_b_cons"]
        ),
        xav_neg_framed(
            "neg-n20-test-mask6-incomplete",
            nil,
            "xfn_negn20d",
            4,
            [20, 7],
            [4, 0, 7],
            [4, 6, 8],
            [1, 7, 0],
            [25, 0, 6],
            [13, 0, 6],
            [5, "ne", "rt_err_not_num"],
            [1, 0, 7],
            [23, 0, 6],
            [3, 5, -40, 0],
            [4, 7, 8],
            [4, 6, 7],
            [9, "rt_b_cons"]
        )
    ].

%% Run a suite of negative fault-injection cases through a checked verifier callback, failing if any is accepted.
% !caps: !io
% -spec xav_run_neg_cases(xai_neg_case_list(), integer(), any(), string(), xai_neg_checker()) -> any().
xav_run_neg_cases(Tests, Cnt, Verbose, FailPfx, CheckFn) ->
    case (Tests =:= nil orelse Tests =:= []) of
        true -> {values, true, Cnt, nil};
        false ->
            Tc = al_car(Tests),
            Tname = al_car(Tc),
            Res = CheckFn(al_cdr(Tc)),
            case al_truthy(al_car(Res)) of
                true -> {values, nil, Cnt, (FailPfx ++ Tname)};
                false ->
                    case al_truthy(Verbose) of
                        true -> print(("  [OK-REJECT] " ++ Tname ++ " -> " ++ al_cdr(Res)));
                        false -> nil
                    end,
                    xav_run_neg_cases(al_cdr(Tests), al_wrap((Cnt + 1)), Verbose, FailPfx, CheckFn)
            end
    end.

%% Run legacy IR negative fault-injection tests using shared runtime tables, buffering verbose lines for worker safety.
% -spec xav_run_neg_tests_rt_loop(xai_neg_case_list(), list(), integer(), any(), xai_str_list()) -> any().
xav_run_neg_tests_rt_loop(Tests, RtTbls, Cnt, Verbose, LogsRev) ->
    case (Tests =:= nil orelse Tests =:= []) of
        true -> {values, true, Cnt, lists:reverse(LogsRev), nil};
        false ->
            Tc = al_car(Tests),
            Name = al_car(Tc),
            Forms = al_cdr(Tc),
            {values, Ok, Msg, _Nf, _Ni} = xav_verify_ir_forms_rt(Forms, RtTbls),
            case al_truthy(Ok) of
                true -> {values, nil, Cnt, lists:reverse(LogsRev), ("negative test FAILED to reject: " ++ Name)};
                false ->
                    Nlogs = case al_truthy(Verbose) of
                        true -> [("  [REJECT OK] " ++ Name ++ ": " ++ Msg) | LogsRev];
                        false -> LogsRev
                    end,
                    xav_run_neg_tests_rt_loop(al_cdr(Tests), RtTbls, al_wrap((Cnt + 1)), Verbose, Nlogs)
            end
    end.

%% Print a list of buffered diagnostic lines in canonical order.
% !caps: !io
% -spec xav_print_lines(xai_str_list()) -> any().
xav_print_lines(Lines) ->
    case (Lines =:= nil orelse Lines =:= []) of
        true -> nil;
        false ->
            print(al_car(Lines)),
            xav_print_lines(al_cdr(Lines))
    end.

%% Run all legacy IR negative fault-injection tests via the shared checked negative-case runner.
% !caps: !io
% -spec xav_run_neg_tests_loop(xai_neg_case_list(), integer(), any()) -> any().
xav_run_neg_tests_loop(Tests, Cnt, Verbose) ->
    {values, Ok, Ncnt, Logs, Err} = xav_run_neg_tests_rt_loop(Tests, xav_make_rt_tables(), Cnt, Verbose, nil),
    xav_print_lines(Logs),
    {values, Ok, Ncnt, Err}.

%% Return the 4 real Alien programs verified at both -O1 and -O2 during --self-test.
% -spec xav_self_test_targets() -> xai_str_pair_list().
xav_self_test_targets() ->
    [
        ["verif_targets" | "bench/verify/verif_targets.aln"],
        ["mini_alien" | "bench/mini_alien.aln"],
        ["xa_fuzz" | "tools/xa_fuzz.aln"],
        ["xa_stdlib" | "src/xa_stdlib.aln"]
    ].

%% Dump and verify -O1 and -O2 live IR for each positive self-test target program.
% !caps: (!io !fs-ro !exec)
% -spec xav_run_pos_targets_loop(xai_str_pair_list(), string(), string(), integer(), integer(), any()) -> any().
xav_run_pos_targets_loop(Targets, Comp, Td, TotFns, TotInsts, Verbose) ->
    case (Targets =:= nil orelse Targets =:= []) of
        true -> {values, true, TotFns, TotInsts, nil};
        false ->
            Ent = al_car(Targets),
            Tag = al_car(Ent),
            Path = al_cdr(Ent),
            case (not al_truthy(xav_file_exists_p(Path))) of
                true -> {values, nil, TotFns, TotInsts, ("self-test target missing: " ++ Path)};
                false ->
                    {values, Ok1, Msg1, Nf1, Ni1} = xav_verify_lisp_opt(Comp, Path, Td, (Tag ++ "_o1"), nil),
                    case (Ok1 =:= nil orelse Ok1 =:= []) of
                        true -> {values, nil, TotFns, TotInsts, (Path ++ " (-O1): " ++ Msg1)};
                        false ->
                            case al_truthy(Verbose) of
                                true -> print(("  [OK] " ++ Path ++ " -O1: fns=" ++ al_str(Nf1) ++ " insts=" ++ al_str(Ni1)));
                                false -> nil
                            end,
                            {values, Ok2, Msg2, Nf2, Ni2} = xav_verify_lisp_opt(Comp, Path, Td, (Tag ++ "_o2"), true),
                            case (Ok2 =:= nil orelse Ok2 =:= []) of
                                true -> {values, nil, TotFns, TotInsts, (Path ++ " (-O2): " ++ Msg2)};
                                false ->
                                    case al_truthy(Verbose) of
                                        true -> print(("  [OK] " ++ Path ++ " -O2: fns=" ++ al_str(Nf2) ++ " insts=" ++ al_str(Ni2)));
                                        false -> nil
                                    end,
                                    xav_run_pos_targets_loop(
                                        al_cdr(Targets),
                                        Comp,
                                        Td,
                                        al_wrap((TotFns + al_wrap((Nf1 + Nf2)))),
                                        al_wrap((TotInsts + al_wrap((Ni1 + Ni2)))),
                                        Verbose
                                    )
                            end
                    end
            end
    end.

%% Write the rt_cmp_i regression source file into `td` and return its path.
% !caps: !fs
% -spec xav_write_cmp_i_reg(string()) -> string().
xav_write_cmp_i_reg(Td) ->
    Lp = (Td ++ "/reg_cmp_i.aln"),
    _W = write_file(
        Lp,
        ("(def leaf-le (a b) (<= a b))\n" ++ "(def leaf-ge (a b) (>= a b))\n" ++ "(def- f64-branch-priv ((x f64) a b) -> f64 (if (<= a b) x (f64+ x (f64 1))))\n" ++ "(def f64-branch ((x f64) a b) -> f64 (f64-branch-priv x a b))\n")
    ),
    Lp.

%% Write the N-20 `-O2` inlined `(nth K xs)` + fixnum-guard regression source file into `td` and return its path.
% !caps: !fs
% -spec xav_write_n20_reg(string()) -> string().
xav_write_n20_reg(Td) ->
    Lp = (Td ++ "/reg_n20.aln"),
    _W = write_file(
        Lp,
        ("(def comb ((i i64) (n i64) (acc i64)) -> i64\n" ++ "  (if (>= i n)\n" ++ "    acc\n" ++ "    (let ((xs (list 0 i)))\n" ++ "      (comb (+ i 1) n (+ acc (+ (+ (+ i i) (+ (nth 1 xs) i)) (+ (+ i i) (+ i i))))))))\n" ++ "(def add-nth ((xs (list i64)) (x i64)) -> i64\n" ++ "  (let ((s (+ (nth 1 xs) x))) (+ s (length xs))))\n" ++ "(def main () (list (comb 0 5 0) (add-nth (list 10 20) 5)))\n")
    ),
    Lp.

%% Write the N-22 AIR multi-value `(return-val (values ...))` regression source file into `td` and return its path.
% !caps: !fs
% -spec xav_write_n22_reg(string()) -> string().
xav_write_n22_reg(Td) ->
    Lp = (Td ++ "/reg_n22.aln"),
    _W = write_file(
        Lp,
        ("(def throw2 () (return-val (values 10 20)))\n" ++ "(def throw3 () (return-val (values 10 20 30)))\n" ++ "(def throw8 () (return-val (values 1 2 3 4 5 6 7 8)))\n" ++ "(def throw-loop ((i i64) (n i64))\n" ++ "  (if (>= i n)\n" ++ "    (return-val (values i (+ i 1) (+ i 2)))\n" ++ "    (if (= i 3)\n" ++ "      (return-val (values 100 200))\n" ++ "      (throw-loop (+ i 1) n))))\n" ++ "(def throw-arena ((x i64))\n" ++ "  (with-arena\n" ++ "    (let ((xs (list x (+ x 1))))\n" ++ "      (return-val (values (car xs) (car (cdr xs)))))))\n" ++ "(def main ()\n" ++ "  (list\n" ++ "    (mv-let (a b) (catch-return (throw2)) (list a b))\n" ++ "    (mv-let (a b c) (catch-return (throw3)) (list a b c))\n" ++ "    (mv-let (a b c d e f g h) (catch-return (throw8)) (list a b c d e f g h))\n" ++ "    (mv-let (a b) (catch-return (throw-loop 0 5)) (list a b))\n" ++ "    (mv-let (a b c) (catch-return (throw-loop 4 6)) (list a b c))\n" ++ "    (mv-let (a b) (catch-return (throw-arena 41)) (list a b))))\n")
    ),
    Lp.

%% Regression check ensuring rt_cmp_i register-preservation paths verify cleanly at -O1 and -O2.
% !caps: (!io !fs !exec)
% -spec xav_run_cmp_i_reg(string(), string()) -> any().
xav_run_cmp_i_reg(Comp, Td) ->
    Lp = xav_write_cmp_i_reg(Td),
    {values, Ok1, M1, Nf1, Ni1} = xav_verify_lisp_opt(Comp, Lp, Td, "reg_cmp_i_o1", nil),
    case (Ok1 =:= nil orelse Ok1 =:= []) of
        true -> {values, nil, ("reg_cmp_i -O1: " ++ M1), 0, 0};
        false ->
            {values, Ok2, M2, Nf2, Ni2} = xav_verify_lisp_opt(Comp, Lp, Td, "reg_cmp_i_o2", true),
            case (Ok2 =:= nil orelse Ok2 =:= []) of
                true -> {values, nil, ("reg_cmp_i -O2: " ++ M2), 0, 0};
                false -> {values, true, "OK", al_wrap((Nf1 + Nf2)), al_wrap((Ni1 + Ni2))}
            end
    end.

%% Normalize symbol/string identifier to lowercase string (nil for non-ident)
xav_air_id(X) ->
    case is_atom(X) of
        true -> al_str(X);
        false -> case is_list(X) of
            true -> string:lowercase(X);
            false -> nil
        end
    end.

%% Recognized AIR block terminators
% -spec xav_air_term_op_p(any()) -> boolean().
xav_air_term_op_p(Op) ->
    (is_list(Op) andalso
        ((Op =:= "jump") orelse
            (Op =:= "br") orelse
            (Op =:= "switch") orelse
            (Op =:= "ret") orelse
            (Op =:= "tailcall") orelse
            (Op =:= "tailcall.u") orelse
            (Op =:= "tailcall.clo") orelse
            (Op =:= "tailcall.rt") orelse
            (Op =:= "h.catch-ret") orelse
            (Op =:= "trap") orelse
            (Op =:= "unreachable"))).

%% Tail clauses emitted at end of instructions / terminators by xa-air-print-mod
% -spec xav_air_tail_clause_p(any()) -> boolean().
xav_air_tail_clause_p(X) ->
    case (is_list(X) andalso X =/= []) of
        true ->
            begin
                H = xav_air_id(al_car(X)),
                ((not (H =:= nil orelse H =:= [])) andalso
                    ((H =:= "facts") orelse
                        (H =:= "src") orelse
                        (H =:= "ord") orelse
                        (H =:= "reuse") orelse
                        (H =:= "cap") orelse
                        (H =:= "eff") orelse
                        (H =:= "attr") orelse
                        (H =:= "attrs")))
            end;
        false -> nil
    end.

%% Verify every element of a list of AIR clauses or subforms is either atomic or a proper list.
% -spec xav_air_clauses_proper_p(any()) -> boolean().
xav_air_clauses_proper_p(Cls) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> true;
        false -> case (not (is_list(Cls) andalso Cls =/= [])) of
            true -> nil;
            false -> case (al_pairp(al_car(Cls)) andalso (xav_list_len(al_car(Cls)) < 0)) of
                true -> nil;
                false -> xav_air_clauses_proper_p(al_cdr(Cls))
            end
        end
    end.

%% Strip trailing (facts ...) / (src ...) / (attr ...) clauses, returning (values ok-p core-args clauses err).
% -spec xav_air_split_clauses_loop(any(), list(), list()) -> any().
xav_air_split_clauses_loop(Xs, Args, Cls) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> {values, true, lists:reverse(Args), lists:reverse(Cls), nil};
        false -> case (not (is_list(Xs) andalso Xs =/= [])) of
            true -> {values, nil, nil, nil, "malformed AIR instruction (dotted tail)"};
            false -> X = al_car(Xs),
            case al_truthy(xav_air_tail_clause_p(X)) of
                true -> case ((xav_list_len(X) < 1) orelse (not al_truthy(xav_air_clauses_proper_p(al_cdr(X))))) of
                    true -> {values, nil, nil, nil, "malformed AIR tail clause (dotted tail)"};
                    false -> xav_air_split_clauses_loop(al_cdr(Xs), Args, [X | Cls])
                end;
                false -> case ((is_list(X) andalso X =/= []) andalso
                    ((xav_air_id(al_car(X)) =:= "blk") orelse (xav_air_id(al_car(X)) =:= "default")) andalso
                    (xav_list_len(X) < 2)) of
                    true -> {values, nil, nil, nil, "malformed AIR block/default operand (dotted tail)"};
                    false -> xav_air_split_clauses_loop(al_cdr(Xs), [X | Args], Cls)
                end
            end
        end
    end.

%% Check whether clause list contains (attr key val) or bare key inside (attrs ...).
% -spec xav_air_clauses_has_attr_p(any(), string()) -> boolean().
xav_air_clauses_has_attr_p(Cls, Key) ->
    case (not (is_list(Cls) andalso Cls =/= [])) of
        true -> nil;
        false ->
            C = al_car(Cls),
            H = case (is_list(C) andalso C =/= []) of
                true -> xav_air_id(al_car(C));
                false -> nil
            end,
            case ((H =:= "attr") andalso al_pairp(al_cdr(C)) andalso (xav_air_id(al_nth(1, C)) =:= Key)) of
                true -> case al_pairp(al_cdr(al_cdr(C))) of
                    true -> (not al_null(al_nth(2, C)));
                    false -> true
                end;
                false -> case ((H =:= "attrs") andalso al_pairp(al_cdr(C))) of
                    true -> case al_truthy(xav_air_list_has_id_p(al_cdr(C), Key)) of
                        true -> true;
                        false -> xav_air_clauses_has_attr_p(al_cdr(Cls), Key)
                    end;
                    false -> xav_air_clauses_has_attr_p(al_cdr(Cls), Key)
                end
            end
    end.

%% Check whether an AIR attribute list contains `key` as a bare flag or as a truthy `(key val)` pair.
% -spec xav_air_list_has_id_p(any(), string()) -> boolean().
xav_air_list_has_id_p(Xs, Key) ->
    case (not (is_list(Xs) andalso Xs =/= [])) of
        true -> nil;
        false -> case (xav_air_id(al_car(Xs)) =:= Key) of
            true -> true;
            false -> case (al_pairp(al_car(Xs)) andalso (xav_air_id(al_car(al_car(Xs))) =:= Key)) of
                true -> case al_pairp(al_cdr(al_car(Xs))) of
                    true -> (not al_null(al_nth(1, al_car(Xs))));
                    false -> true
                end;
                false -> xav_air_list_has_id_p(al_cdr(Xs), Key)
            end
        end
    end.

%% Extract effect names from function attrs list ((effects ...) ...).
% -spec xav_air_fn_has_alloc_eff_p(any()) -> boolean().
xav_air_fn_has_alloc_eff_p(Attrs) ->
    case (not (is_list(Attrs) andalso Attrs =/= [])) of
        true -> nil;
        false ->
            A = al_car(Attrs),
            H = case (is_list(A) andalso A =/= []) of
                true -> xav_air_id(al_car(A));
                false -> nil
            end,
            case (H =:= "effects") of
                true ->
                    case xav_air_list_has_id_p(al_cdr(A), "alloc") of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            case xav_air_list_has_id_p(al_cdr(A), "move") of
                                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                _ ->
                                    xav_air_list_has_id_p(al_cdr(A), "hp")
                            end
                    end;
                false -> xav_air_fn_has_alloc_eff_p(al_cdr(Attrs))
            end
    end.

%% Parse type form -> canonical string ("ptr", "val", "i64", ..., or "vec")
% -spec xav_air_type_str(any()) -> string().
xav_air_type_str(Ty) ->
    case is_atom(Ty) of
        true -> al_str(Ty);
        false -> case is_list(Ty) of
            true -> string:lowercase(Ty);
            false -> case ((is_list(Ty) andalso Ty =/= []) andalso
                ((xav_air_id(al_car(Ty)) =:= "v") orelse (xav_air_id(al_car(Ty)) =:= "vec"))) of
                true -> "vec";
                false -> "unknown"
            end
        end
    end.

%% Parse parameter list ((name ty ...) ...) -> (values ok-p ((name . ty-str) ...) err)
% -spec xav_air_parse_params_loop(any(), xai_str_pair_list()) -> any().
xav_air_parse_params_loop(Ps, Acc) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> {values, true, lists:reverse(Acc), nil};
        false -> case (not (is_list(Ps) andalso Ps =/= [])) of
            true -> {values, nil, nil, "malformed AIR parameter list (dotted tail)"};
            false -> P = al_car(Ps),
            case (is_atom(P) andalso (not (P =:= nil orelse P =:= [])) andalso (not (P =:= true))) of
                true -> xav_air_parse_params_loop(al_cdr(Ps), [[al_str(P) | "val"] | Acc]);
                false -> case ((is_list(P) andalso P =/= []) andalso (xav_list_len(P) >= 2)) of
                    true -> Nm = xav_air_id(al_nth(0, P)),
                    case ((Nm =:= nil orelse Nm =:= []) orelse (Nm =:= "t")) of
                        true -> {values, nil, nil, "invalid AIR parameter name"};
                        false -> xav_air_parse_params_loop(al_cdr(Ps), [[Nm | xav_air_type_str(al_nth(1, P))] | Acc])
                    end;
                    false -> {values, nil, nil, "malformed AIR parameter"}
                end
            end
        end
    end.

%% Parse instruction destination spec: either (v ty ...) or ((v1 t1 ...) (v2 t2 ...) ...)
xav_air_parse_dsts(Dspec) ->
    case (not (is_list(Dspec) andalso Dspec =/= [])) of
        true -> {values, nil, nil, "malformed '=' destination"};
        false -> case al_pairp(al_car(Dspec)) of
            true -> xav_air_parse_params_loop(Dspec, nil);
            false -> case (xav_list_len(Dspec) < 2) of
                true -> {values, nil, nil, "malformed single '=' destination"};
                false ->
                    Nm = xav_air_id(al_nth(0, Dspec)),
                    case ((Nm =:= nil orelse Nm =:= []) orelse (Nm =:= "t")) of
                        true -> {values, nil, nil, "invalid '=' destination name"};
                        false -> {values, true, [[Nm | xav_air_type_str(al_nth(1, Dspec))]], nil}
                    end
            end
        end
    end.

%% Parse a single AIR instruction form -> (values ok-p (list dsts op args clauses) err)
xav_air_parse_inst(Form) ->
    case ((not (is_list(Form) andalso Form =/= [])) orelse (xav_list_len(Form) < 1)) of
        true -> {values, nil, nil, "AIR instruction is not a proper list"};
        false ->
            Hd = xav_air_id(al_car(Form)),
            case (Hd =:= "=") of
                true -> case (xav_list_len(Form) < 3) of
                    true -> {values, nil, nil, "malformed '=' instruction"};
                    false ->
                        {values, OkD, Dsts, ErrD} = xav_air_parse_dsts(al_nth(1, Form)),
                        case (OkD =:= nil orelse OkD =:= []) of
                            true -> {values, nil, nil, ErrD};
                            false ->
                                Rhs = al_nth(2, Form),
                                Tcls = al_cdr(al_cdr(al_cdr(Form))),
                                case ((not (is_list(Rhs) andalso Rhs =/= [])) orelse (xav_list_len(Rhs) < 1)) of
                                    true -> {values, nil, nil, "malformed '=' RHS"};
                                    false -> case (not al_truthy(xav_air_clauses_proper_p(Tcls))) of
                                        true -> {values, nil, nil, "malformed '=' trailing clause (dotted tail)"};
                                        false -> Op = xav_air_id(al_car(Rhs)),
                                        case (Op =:= nil orelse Op =:= []) of
                                            true -> {values, nil, nil, "missing op in '=' RHS"};
                                            false ->
                                                {values, OkS, Args, Cls0, ErrS} = xav_air_split_clauses_loop(al_cdr(Rhs), nil, nil),
                                                case (OkS =:= nil orelse OkS =:= []) of
                                                    true -> {values, nil, nil, ErrS};
                                                    false -> {values, true, [Dsts, Op, Args, xav_append_fast(Cls0, Tcls)], nil}
                                                end
                                        end
                                    end
                                end
                        end
                end;
                false -> case (Hd =:= nil orelse Hd =:= []) of
                    true -> {values, nil, nil, "missing op in AIR instruction"};
                    false -> {values, OkS_1, Args_1, Cls, ErrS_1} = xav_air_split_clauses_loop(al_cdr(Form), nil, nil),
                    case (OkS_1 =:= nil orelse OkS_1 =:= []) of
                        true -> {values, nil, nil, ErrS_1};
                        false -> {values, true, [nil, Hd, Args_1, Cls], nil}
                    end
                end
            end
    end.

%% Parse block-ref in br/switch: bare sym or (bname arg...) -> (values ok-p (cons bname args) err)
xav_air_parse_blk_ref(X) ->
    case (is_atom(X) andalso (not (X =:= nil orelse X =:= [])) andalso (not (X =:= true))) of
        true -> {values, true, [al_str(X)], nil};
        false -> case ((is_list(X) andalso X =/= []) andalso
            (xav_list_len(X) >= 1) andalso
            (not al_null(xav_air_id(al_car(X))))) of
            true -> {values, true, [xav_air_id(al_car(X)) | al_cdr(X)], nil};
            false -> {values, nil, nil, "malformed block reference"}
        end
    end.

%% Extract all SSA variable names (strings) referenced by a single AIR operand
% -spec xav_air_opnd_vars(any(), xai_str_list()) -> xai_str_list().
xav_air_opnd_vars(X, Acc) ->
    case ((X =:= nil orelse X =:= []) orelse (X =:= true) orelse is_number(X) orelse is_list(X)) of
        true -> Acc;
        false -> case is_atom(X) of
            true -> [al_str(X) | Acc];
            false -> case (is_list(X) andalso X =/= []) of
                true -> H = xav_air_id(al_car(X)),
                case ((H =:= "i") orelse
                    (H =:= "f") orelse
                    (H =:= "sym") orelse
                    (H =:= "str") orelse
                    (H =:= "data") orelse
                    (H =:= "type") orelse
                    (H =:= "kind") orelse
                    (H =:= "fact") orelse
                    (H =:= "facts") orelse
                    (H =:= "src") orelse
                    (H =:= "ord") orelse
                    (H =:= "reuse") orelse
                    (H =:= "cap") orelse
                    (H =:= "eff") orelse
                    (H =:= "attr") orelse
                    (H =:= "attrs")) of
                    true -> Acc;
                    false -> case (H =:= "blk") of
                        true -> case (al_pairp(al_cdr(X)) andalso al_pairp(al_cdr(al_cdr(X)))) of
                            true -> xav_air_opnds_vars_loop(al_cdr(al_cdr(X)), Acc);
                            false -> Acc
                        end;
                        false -> case (H =:= "default") of
                            true -> case (al_pairp(al_cdr(X)) andalso al_pairp(al_nth(1, X))) of
                                true -> xav_air_opnds_vars_loop(al_cdr(al_nth(1, X)), Acc);
                                false -> Acc
                            end;
                            false -> Acc
                        end
                    end
                end;
                false -> Acc
            end
        end
    end.

%% Collect all SSA value-variable names referenced across a list of AIR instruction operands into `acc`.
% -spec xav_air_opnds_vars_loop(any(), xai_str_list()) -> xai_str_list().
xav_air_opnds_vars_loop(Xs, Acc) ->
    case (not (is_list(Xs) andalso Xs =/= [])) of
        true -> Acc;
        false -> xav_air_opnds_vars_loop(al_cdr(Xs), xav_air_opnd_vars(al_car(Xs), Acc))
    end.

%% Extract all (blk bname arg...) handler/branch block refs embedded in instruction args
% -spec xav_air_collect_blk_opnds_loop(any(), list({string(), list()})) -> list({string(), list()}).
xav_air_collect_blk_opnds_loop(Args, Acc) ->
    case (not (is_list(Args) andalso Args =/= [])) of
        true -> lists:reverse(Acc);
        false ->
            X = al_car(Args),
            case ((is_list(X) andalso X =/= []) andalso
                (xav_air_id(al_car(X)) =:= "blk") andalso
                (xav_list_len(X) >= 2)) of
                true ->
                    Bn = xav_air_id(al_nth(1, X)),
                    xav_air_collect_blk_opnds_loop(
                        al_cdr(Args),
                        case (Bn =:= nil orelse Bn =:= []) of
                            true -> Acc;
                            false -> [[Bn | al_cdr(al_cdr(X))] | Acc]
                        end
                    );
                false -> xav_air_collect_blk_opnds_loop(al_cdr(Args), Acc)
            end
    end.

%% Extract switch arm targets: ((k1 tgt1) ...) -> (values ok-p ((bname . args) ...) err)
% -spec xav_air_parse_sw_arms(any(), any()) -> any().
xav_air_parse_sw_arms(Arms, Acc) ->
    case (Arms =:= nil orelse Arms =:= []) of
        true -> {values, true, lists:reverse(Acc), nil};
        false -> case (not (is_list(Arms) andalso Arms =/= [])) of
            true -> {values, nil, nil, "malformed switch arms list (dotted tail)"};
            false -> A = al_car(Arms),
            case (not ((is_list(A) andalso A =/= []) andalso (xav_list_len(A) =:= 2))) of
                true -> {values, nil, nil, "malformed switch arm"};
                false ->
                    {values, OkR, Bref, ErrR} = xav_air_parse_blk_ref(al_nth(1, A)),
                    case (OkR =:= nil orelse OkR =:= []) of
                        true -> {values, nil, nil, ErrR};
                        false -> xav_air_parse_sw_arms(al_cdr(Arms), [Bref | Acc])
                    end
            end
        end
    end.

%% Extract terminator CFG targets and value operands:
%% Returns (values ok-p targets-list val-vars err)
%% where targets-list is list of (cons bname arg-list)
xav_air_term_info(Term) ->
    Op = al_nth(1, Term),
    Args = al_nth(2, Term),
    case (Op =:= "jump") of
        true -> case (Args =:= nil orelse Args =:= []) of
            true -> {values, nil, nil, nil, "jump missing target block"};
            false ->
                Bn = xav_air_id(al_car(Args)),
                Bargs = al_cdr(Args),
                case (Bn =:= nil orelse Bn =:= []) of
                    true -> {values, nil, nil, nil, "jump target must be block name"};
                    false -> {values, true, [[Bn | Bargs]], xav_air_opnds_vars_loop(Bargs, nil), nil}
                end
        end;
        false -> case (Op =:= "br") of
            true -> case (not (xav_list_len(Args) =:= 3)) of
                true -> {values, nil, nil, nil, "br requires (br cond then-tgt else-tgt)"};
                false ->
                    {values, Ok1, R1, E1} = xav_air_parse_blk_ref(al_nth(1, Args)),
                    case (Ok1 =:= nil orelse Ok1 =:= []) of
                        true -> {values, nil, nil, nil, ("br then target: " ++ E1)};
                        false ->
                            {values, Ok2, R2, E2} = xav_air_parse_blk_ref(al_nth(2, Args)),
                            case (Ok2 =:= nil orelse Ok2 =:= []) of
                                true -> {values, nil, nil, nil, ("br else target: " ++ E2)};
                                false ->
                                    V0 = xav_air_opnd_vars(al_nth(0, Args), nil),
                                    V1 = xav_air_opnds_vars_loop(al_cdr(R1), V0),
                                    V2 = xav_air_opnds_vars_loop(al_cdr(R2), V1),
                                    {values, true, [R1, R2], V2, nil}
                            end
                    end
            end;
            false -> case (Op =:= "switch") of
                true -> case (xav_list_len(Args) < 3) of
                    true -> {values, nil, nil, nil, "switch requires val, arms, and default"};
                    false ->
                        ValOp = al_nth(0, Args),
                        ArmsForm = al_nth(1, Args),
                        DefForm = al_nth(2, Args),
                        case (not ((is_list(DefForm) andalso DefForm =/= []) andalso
                            (xav_air_id(al_car(DefForm)) =:= "default") andalso
                            al_pairp(al_cdr(DefForm)))) of
                            true -> {values, nil, nil, nil, "switch missing (default <blk>)"};
                            false ->
                                {values, OkA, Arefs, ErrA} = case (ArmsForm =:= nil orelse ArmsForm =:= []) of
                                    true -> {values, true, nil, nil};
                                    false -> xav_air_parse_sw_arms(ArmsForm, nil)
                                end,
                                case (OkA =:= nil orelse OkA =:= []) of
                                    true -> {values, nil, nil, nil, ErrA};
                                    false ->
                                        {values, OkD, Dref, ErrD} = xav_air_parse_blk_ref(al_nth(1, DefForm)),
                                        case (OkD =:= nil orelse OkD =:= []) of
                                            true -> {values, nil, nil, nil, ("switch default target: " ++ ErrD)};
                                            false ->
                                                Tgts = [Dref | Arefs],
                                                V0_1 = xav_air_opnd_vars(ValOp, nil),
                                                Vs = xav_air_collect_tgts_vars(Tgts, V0_1),
                                                {values, true, Tgts, Vs, nil}
                                        end
                                end
                        end
                end;
                false -> case ((Op =:= "ret") orelse
                    (Op =:= "tailcall") orelse
                    (Op =:= "tailcall.u") orelse
                    (Op =:= "tailcall.clo") orelse
                    (Op =:= "tailcall.rt") orelse
                    (Op =:= "h.catch-ret") orelse
                    (Op =:= "trap") orelse
                    (Op =:= "unreachable")) of
                    true -> {values, true, nil, xav_air_opnds_vars_loop(Args, nil), nil};
                    false -> {values, nil, nil, nil, ("invalid terminator op: " ++ Op)}
                end
            end
        end
    end.

%% Collect all SSA argument variables passed along a terminator's list of `(target-block . args)` jump edges.
% -spec xav_air_collect_tgts_vars(list({string(), list()}), xai_str_list()) -> xai_str_list().
xav_air_collect_tgts_vars(Tgts, Acc) ->
    case (Tgts =:= nil orelse Tgts =:= []) of
        true -> Acc;
        false -> xav_air_collect_tgts_vars(al_cdr(Tgts), xav_air_opnds_vars_loop(al_cdr(al_car(Tgts)), Acc))
    end.

%% Parse all blocks of a function:
%% Returns (values ok-p blks-list bname->id bname->arity err)
%% Each parsed block is: (list bid bname bparams insts-list term)
% -spec xav_air_parse_blk_body(any(), list(), string(), string()) -> any().
xav_air_parse_blk_body(Forms, InstsAcc, FnName, Bname) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> {values, nil, nil, nil, (FnName ++ "/" ++ Bname ++ ": empty block missing terminator")};
        false -> case (not (is_list(Forms) andalso Forms =/= [])) of
            true -> {values, nil, nil, nil, (FnName ++ "/" ++ Bname ++ ": malformed block body (dotted tail)")};
            false -> F = al_car(Forms),
            Rem = al_cdr(Forms),
            {values, OkI, Pi, ErrI} = xav_air_parse_inst(F),
            case (OkI =:= nil orelse OkI =:= []) of
                true -> {values, nil, nil, nil, (FnName ++ "/" ++ Bname ++ ": " ++ ErrI)};
                false ->
                    Op = al_nth(1, Pi),
                    HasDsts = (not al_null(al_nth(0, Pi))),
                    case (Rem =:= nil orelse Rem =:= []) of
                        true -> case (al_truthy(HasDsts) orelse (not al_truthy(xav_air_term_op_p(Op)))) of
                            true -> {values, nil, nil, nil, (FnName ++ "/" ++ Bname ++ ": block does not end in a valid terminator (got " ++ Op ++ ")")};
                            false -> {values, true, lists:reverse(InstsAcc), Pi, nil}
                        end;
                        false -> case (not (is_list(Rem) andalso Rem =/= [])) of
                            true -> {values, nil, nil, nil, (FnName ++ "/" ++ Bname ++ ": malformed block body (dotted tail)")};
                            false -> case ((not al_truthy(HasDsts)) andalso al_truthy(xav_air_term_op_p(Op))) of
                                true -> {values, nil, nil, nil, (FnName ++ "/" ++ Bname ++ ": terminator '" ++ Op ++ "' in middle of block")};
                                false -> xav_air_parse_blk_body(Rem, [Pi | InstsAcc], FnName, Bname)
                            end
                        end
                    end
            end
        end
    end.

%% Return true when a block's `(attrs ...)` clause list contains the `handler` attribute.
% -spec xav_air_battrs_has_handler_p(list()) -> boolean().
xav_air_battrs_has_handler_p(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case al_truthy(begin
            A = al_car(Xs),
            ((xav_air_id(A) =:= "handler") orelse
                ((is_list(A) andalso A =/= []) andalso (xav_air_id(al_car(A)) =:= "handler")))
        end) of
            true -> true;
            false -> xav_air_battrs_has_handler_p(al_cdr(Xs))
        end
    end.

%% Return true when every parsed block parameter `(name . ty-str)` has type `"val"`.
% -spec xav_air_all_val_params_p(xai_str_pair_list()) -> boolean().
xav_air_all_val_params_p(Ps) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> true;
        false -> case (al_cdr(al_car(Ps)) =:= "val") of
            true -> xav_air_all_val_params_p(al_cdr(Ps));
            false -> nil
        end
    end.

%% Parse an AIR function's `(block <name> (<params>...) ...)` list, rejecting duplicate names or empty functions
%% while populating block ID, arity, and `(is-handler . all-val-p)` metadata maps.
% -spec xav_air_parse_blocks_loop(any(), integer(), list(), xai_str_int_map(), xai_str_int_map(), xai_blk_meta_map(), string()) -> any().
xav_air_parse_blocks_loop(Forms, Bid, Blks, B2i, B2a, B2h, FnName) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> case (Bid =:= 0) of
            true -> {values, nil, nil, nil, nil, nil, (FnName ++ ": function has zero blocks")};
            false -> {values, true, lists:reverse(Blks), B2i, B2a, B2h, nil}
        end;
        false -> case (not (is_list(Forms) andalso Forms =/= [])) of
            true -> {values, nil, nil, nil, nil, nil, (FnName ++ ": malformed block list (dotted tail)")};
            false -> F = al_car(Forms),
            case (not ((is_list(F) andalso F =/= []) andalso
                (xav_air_id(al_car(F)) =:= "block") andalso
                (xav_list_len(F) >= 3))) of
                true -> {values, nil, nil, nil, nil, nil, (FnName ++ ": expected (block <name> (<params>...) ...)")};
                false ->
                    Bname = xav_air_id(al_nth(1, F)),
                    Pform = al_nth(2, F),
                    Body0 = al_cdr(al_cdr(al_cdr(F))),
                    case (Bname =:= nil orelse Bname =:= []) of
                        true -> {values, nil, nil, nil, nil, nil, (FnName ++ ": invalid block name")};
                        false -> case maps:is_key(Bname, B2i) of
                            true -> {values, nil, nil, nil, nil, nil, (FnName ++ ": duplicate block name " ++ Bname)};
                            false -> {values, OkP, Bparams, ErrP} = case (Pform =:= nil orelse Pform =:= []) of
                                true -> {values, true, nil, nil};
                                false -> xav_air_parse_params_loop(Pform, nil)
                            end,
                            case (OkP =:= nil orelse OkP =:= []) of
                                true -> {values, nil, nil, nil, nil, nil, (FnName ++ "/" ++ Bname ++ ": " ++ ErrP)};
                                false ->
                                    HasBattrs = ((is_list(Body0) andalso Body0 =/= []) andalso
                                        al_pairp(al_car(Body0)) andalso
                                        (xav_air_id(al_car(al_car(Body0))) =:= "attrs")),
                                    case (al_truthy(HasBattrs) andalso
                                        ((xav_list_len(al_car(Body0)) < 1) orelse
                                            (not al_truthy(xav_air_clauses_proper_p(al_cdr(al_car(Body0))))))) of
                                        true -> {values, nil, nil, nil, nil, nil, (FnName ++ "/" ++ Bname ++ ": malformed block (attrs ...)")};
                                        false ->
                                            IsHnd = case al_truthy(HasBattrs) of
                                                true -> xav_air_battrs_has_handler_p(al_cdr(al_car(Body0)));
                                                false -> nil
                                            end,
                                            AllVal = xav_air_all_val_params_p(Bparams),
                                            Body = case al_truthy(HasBattrs) of
                                                true -> al_cdr(Body0);
                                                false -> Body0
                                            end,
                                            {values, OkB, Insts, Term, ErrB} = xav_air_parse_blk_body(Body, nil, FnName, Bname),
                                            case (OkB =:= nil orelse OkB =:= []) of
                                                true -> {values, nil, nil, nil, nil, nil, ErrB};
                                                false ->
                                                    xav_air_parse_blocks_loop(
                                                        al_cdr(Forms),
                                                        al_wrap((Bid + 1)),
                                                        [[Bid, Bname, Bparams, Insts, Term] | Blks],
                                                        al_put(B2i, Bname, Bid),
                                                        al_put(B2a, Bname, xav_list_len(Bparams)),
                                                        al_put(B2h, Bname, [IsHnd | AllVal]),
                                                        FnName
                                                    )
                                            end
                                    end
                            end
                        end
                    end
            end
        end
    end.

%% Check all block targets in a block (terminator or embedded `(blk ...)` ops) & build succs/preds.
%% When `allow-omit-p` is true (`h.catch.enter` handler targets), the target must carry `(attrs handler)`
%% and an empty argument list is accepted only when every target block parameter has type `val`.
% -spec xav_air_check_tgt_list(list({string(), list()}), xai_str_int_map(), xai_str_int_map(), xai_blk_meta_map(), string(), string(), boolean(), xai_int_list()) -> any().
xav_air_check_tgt_list(Tgts, B2i, B2a, B2h, FnName, Bname, AllowOmitP, SuccsAcc) ->
    case (Tgts =:= nil orelse Tgts =:= []) of
        true -> {values, true, lists:reverse(SuccsAcc), nil};
        false ->
            T1 = al_car(Tgts),
            Tn = al_car(T1),
            Targs = al_cdr(T1),
            case (not maps:is_key(Tn, B2i)) of
                true -> {values, nil, nil, (FnName ++ "/" ++ Bname ++ ": branch/jump to non-existent block '" ++ Tn ++ "'")};
                false ->
                    Hm = al_map_get_or(B2h, Tn, [nil]),
                    case (al_truthy(AllowOmitP) andalso (not al_truthy(al_car(Hm)))) of
                        true -> {values, nil, nil, (FnName ++ "/" ++ Bname ++ ": h.catch.enter target '" ++ Tn ++ "' must carry (attrs handler)")};
                        false -> case ((not (al_truthy(AllowOmitP) andalso
                                (Targs =:= nil orelse Targs =:= []) andalso
                                al_truthy(al_cdr(Hm)))) andalso
                            (not (xav_list_len(Targs) =:= maps:get(Tn, B2a, nil)))) of
                            true -> {values, nil, nil, (FnName ++ "/" ++ Bname ++ ": block arg arity mismatch to '" ++ Tn ++ "' (got " ++ al_str(xav_list_len(Targs)) ++ ", want " ++ al_str(maps:get(Tn, B2a, nil)) ++ ")")};
                            false -> xav_air_check_tgt_list(
                                al_cdr(Tgts),
                                B2i,
                                B2a,
                                B2h,
                                FnName,
                                Bname,
                                AllowOmitP,
                                [maps:get(Tn, B2i, nil) | SuccsAcc]
                            )
                        end
                    end
            end
    end.

%% Extract all block-reference operands (e.g. exception/catch handler targets) embedded inside a block's non-terminator instructions.
% -spec xav_air_collect_inst_blk_refs(list(), list({string(), list()})) -> list({string(), list()}).
xav_air_collect_inst_blk_refs(Insts, Acc) ->
    case (Insts =:= nil orelse Insts =:= []) of
        true -> Acc;
        false ->
            xav_air_collect_inst_blk_refs(
                al_cdr(Insts),
                xav_append_fast(xav_air_collect_blk_opnds_loop(al_nth(2, al_car(Insts)), nil), Acc)
            )
    end.

%% Partition embedded `(blk ...)` operands in non-terminator instructions into `(catch-targets . other-targets)`.
% -spec xav_air_partition_inst_blk_refs(list(), list({string(), list()}), list({string(), list()})) -> {list({string(), list()}), list({string(), list()})}.
xav_air_partition_inst_blk_refs(Insts, Hacc, Oacc) ->
    case (Insts =:= nil orelse Insts =:= []) of
        true -> [Hacc | Oacc];
        false ->
            Ins = al_car(Insts),
            Op = al_nth(1, Ins),
            Refs = xav_air_collect_blk_opnds_loop(al_nth(2, Ins), nil),
            case (Op =:= "h.catch.enter") of
                true -> xav_air_partition_inst_blk_refs(al_cdr(Insts), xav_append_fast(Refs, Hacc), Oacc);
                false -> xav_air_partition_inst_blk_refs(al_cdr(Insts), Hacc, xav_append_fast(Refs, Oacc))
            end
    end.

%% Validate every block's terminator and instruction block-references against `b2i`/`b2a`/`b2h` and build the CFG successor and predecessor maps.
% -spec xav_air_build_cfg_loop(list(), xai_str_int_map(), xai_str_int_map(), xai_blk_meta_map(), string(), xai_int_list_map(), xai_int_list_map()) -> any().
xav_air_build_cfg_loop(Blks, B2i, B2a, B2h, FnName, SuccsM, PredsM) ->
    case (Blks =:= nil orelse Blks =:= []) of
        true -> {values, true, SuccsM, PredsM, nil};
        false ->
            Blk = al_car(Blks),
            Bid = al_nth(0, Blk),
            Bname = al_nth(1, Blk),
            Insts = al_nth(3, Blk),
            Term = al_nth(4, Blk),
            {values, OkT, Ttgts, _Tv, ErrT} = xav_air_term_info(Term),
            case (OkT =:= nil orelse OkT =:= []) of
                true -> {values, nil, SuccsM, PredsM, (FnName ++ "/" ++ Bname ++ ": " ++ ErrT)};
                false ->
                    Irefs = xav_air_partition_inst_blk_refs(Insts, nil, nil),
                    Htgts = al_car(Irefs),
                    Otgts = al_cdr(Irefs),
                    {values, OkS, Sids1, ErrS} = xav_air_check_tgt_list(xav_append_fast(Ttgts, Otgts), B2i, B2a, B2h, FnName, Bname, nil, nil),
                    case (OkS =:= nil orelse OkS =:= []) of
                        true -> {values, nil, SuccsM, PredsM, ErrS};
                        false ->
                            {values, OkH, Sids2, ErrH} = xav_air_check_tgt_list(Htgts, B2i, B2a, B2h, FnName, Bname, true, nil),
                            case (OkH =:= nil orelse OkH =:= []) of
                                true -> {values, nil, SuccsM, PredsM, ErrH};
                                false ->
                                    Sids = xav_append_fast(Sids1, Sids2),
                                    Pm2 = xav_air_add_preds(Sids, Bid, PredsM),
                                    xav_air_build_cfg_loop(al_cdr(Blks), B2i, B2a, B2h, FnName, al_put(SuccsM, Bid, Sids), Pm2)
                            end
                    end
            end
    end.

%% Record `from-b` as a CFG predecessor for each successor block ID in `sids`.
% -spec xav_air_add_preds(xai_int_list(), integer(), xai_int_list_map()) -> xai_int_list_map().
xav_air_add_preds(Sids, FromB, PredsM) ->
    case (Sids =:= nil orelse Sids =:= []) of
        true -> PredsM;
        false ->
            Sb = al_car(Sids),
            Cur = al_map_get_or(PredsM, Sb, nil),
            xav_air_add_preds(al_cdr(Sids), FromB, al_put(PredsM, Sb, [FromB | Cur]))
    end.

%% Reachability BFS/DFS from entry block 0
% -spec xav_air_reach_loop(xai_int_list(), xai_int_list_map(), xai_int_set()) -> xai_int_set().
xav_air_reach_loop(Wl, SuccsM, Seen) ->
    case (Wl =:= nil orelse Wl =:= []) of
        true -> Seen;
        false ->
            B = al_car(Wl),
            Rem = al_cdr(Wl),
            case maps:is_key(B, Seen) of
                true -> xav_air_reach_loop(Rem, SuccsM, Seen);
                false ->
                    xav_air_reach_loop(
                        xav_append_fast(al_map_get_or(SuccsM, B, nil), Rem),
                        SuccsM,
                        al_put(Seen, B, true)
                    )
            end
    end.

%% Remove keys absent from the other dominator set, reusing unchanged trie nodes.
% -spec xav_air_inter_keys(xai_int_list(), xai_int_set(), xai_int_set()) -> xai_int_set().
xav_air_inter_keys(Ks, B, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Acc;
        false ->
            Key = al_car(Ks),
            xav_air_inter_keys(
                al_cdr(Ks),
                B,
                case maps:is_key(Key, B) of
                    true -> Acc;
                    false -> maps:remove(Key, Acc)
                end
            )
    end.

%% Intersect the smaller dominator set with the larger one without rebuilding it.
% -spec xav_air_map_inter(xai_int_set(), xai_int_set()) -> xai_int_set().
xav_air_map_inter(A, B) ->
    case (A =:= B) of
        true -> A;
        false -> case (al_len(A) =< al_len(B)) of
            true -> xav_air_inter_keys(maps:keys(A), B, A);
            false -> xav_air_inter_keys(maps:keys(B), A, B)
        end
    end.

%% Initialize dominator sets for iterative dataflow: `{0}` for the entry block and the full reachable block set for all other blocks.
% -spec xav_air_init_dom_loop(xai_int_list(), xai_int_set(), xai_dom_map()) -> xai_dom_map().
xav_air_init_dom_loop(Rblks, AllReach, DomM) ->
    case (Rblks =:= nil orelse Rblks =:= []) of
        true -> DomM;
        false ->
            B = al_car(Rblks),
            xav_air_init_dom_loop(
                al_cdr(Rblks),
                AllReach,
                al_put(DomM, B, case (B =:= 0) of
                    true -> al_put(#{}, 0, true);
                    false -> AllReach
                end)
            )
    end.

%% Intersect the current dominator sets of all reachable predecessors of a block during dominator analysis.
% -spec xav_air_inter_preds(xai_int_list(), xai_int_set(), xai_dom_map(), any()) -> any().
xav_air_inter_preds(Preds, Reach, DomM, Acc) ->
    case (Preds =:= nil orelse Preds =:= []) of
        true -> Acc;
        false ->
            P = al_car(Preds),
            case (not maps:is_key(P, Reach)) of
                true -> xav_air_inter_preds(al_cdr(Preds), Reach, DomM, Acc);
                false ->
                    Dp = maps:get(P, DomM, nil),
                    xav_air_inter_preds(
                        al_cdr(Preds),
                        Reach,
                        DomM,
                        case (Acc =:= nil orelse Acc =:= []) of
                            true -> Dp;
                            false -> xav_air_map_inter(Acc, Dp)
                        end
                    )
            end
    end.

%% Run one iterative dominator update pass over reachable blocks in RPO order and report whether any block's dominator set shrank.
% -spec xav_air_dom_pass(xai_int_list(), xai_int_set(), xai_int_list_map(), xai_dom_map(), boolean()) -> any().
xav_air_dom_pass(Rblks, Reach, PredsM, DomM, Changed) ->
    case (Rblks =:= nil orelse Rblks =:= []) of
        true -> {values, DomM, Changed};
        false ->
            B = al_car(Rblks),
            case (B =:= 0) of
                true -> xav_air_dom_pass(al_cdr(Rblks), Reach, PredsM, DomM, Changed);
                false ->
                    Inter = xav_air_inter_preds(al_map_get_or(PredsM, B, nil), Reach, DomM, nil),
                    Nd = al_put(case (Inter =:= nil orelse Inter =:= []) of
    true -> #{};
    false -> Inter
end, B, true),
                    Od = maps:get(B, DomM, nil),
                    case al_truthy(xav_set_eq_p(Od, Nd)) of
                        true -> xav_air_dom_pass(al_cdr(Rblks), Reach, PredsM, DomM, Changed);
                        false -> xav_air_dom_pass(al_cdr(Rblks), Reach, PredsM, al_put(DomM, B, Nd), true)
                    end
            end
    end.

%% Iterative DFS to compute Reverse Postorder (RPO) over reachable blocks from entry 0.
%% Stack frame: (cons bid succs-rem). Returns (values rpo-list reach-map).
% -spec xav_air_rpo_loop(list(xai_rpo_frame()), xai_int_list_map(), xai_int_set(), xai_int_list()) -> any().
xav_air_rpo_loop(Stk, SuccsM, Vis, Po) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> {values, Po, Vis};
        false ->
            Top = al_car(Stk),
            B = al_car(Top),
            Srem = al_cdr(Top),
            case (Srem =:= nil orelse Srem =:= []) of
                true -> xav_air_rpo_loop(al_cdr(Stk), SuccsM, Vis, [B | Po]);
                false ->
                    S = al_car(Srem),
                    Stk1 = [[B | al_cdr(Srem)] | al_cdr(Stk)],
                    case maps:is_key(S, Vis) of
                        true -> xav_air_rpo_loop(Stk1, SuccsM, Vis, Po);
                        false -> xav_air_rpo_loop([[S | al_map_get_or(SuccsM, S, nil)] | Stk1], SuccsM, al_put(Vis, S, true), Po)
                    end
            end
    end.

%% Iterate `xav-air-dom-pass` until the AIR CFG dominator sets converge or fail closed if the iteration bound is exhausted.
% -spec xav_air_dom_fixpt(xai_int_list(), xai_int_set(), xai_int_list_map(), xai_dom_map(), integer(), string()) -> any().
xav_air_dom_fixpt(Rpo, Reach, PredsM, DomM, Iters, FnName) ->
    case (Iters =< 0) of
        true -> {values, nil, DomM, (FnName ++ ": AIR dominator fixed-point did not converge")};
        false ->
            {values, Dm2, Ch} = xav_air_dom_pass(Rpo, Reach, PredsM, DomM, nil),
            case (Ch =:= nil orelse Ch =:= []) of
                true -> {values, true, Dm2, nil};
                false -> xav_air_dom_fixpt(Rpo, Reach, PredsM, Dm2, al_wrap((Iters - 1)), FnName)
            end
    end.

%% Collect SSA defs across the function & reject duplicate defs.
%% Entry block params may mirror function params (exact same names).
%% Returns (values ok-p def-blk def-pos val-ty err)
% -spec xav_air_reg_defs_loop(xai_str_pair_list(), integer(), integer(), xai_str_int_map(), xai_str_int_map(), xai_str_str_map(), string(), xai_str_set()) -> any().
xav_air_reg_defs_loop(Defs, Bid, Pos, DefBlk, DefPos, ValTy, FnName, AllowDupM) ->
    case (Defs =:= nil orelse Defs =:= []) of
        true -> {values, true, DefBlk, DefPos, ValTy, nil};
        false ->
            D = al_car(Defs),
            Nm = al_car(D),
            Ty = al_cdr(D),
            case (maps:is_key(Nm, DefBlk) andalso (not maps:is_key(Nm, AllowDupM))) of
                true -> {values, nil, DefBlk, DefPos, ValTy, (FnName ++ ": duplicate SSA definition of '" ++ Nm ++ "'")};
                false ->
                    xav_air_reg_defs_loop(
                        al_cdr(Defs),
                        Bid,
                        Pos,
                        al_put(DefBlk, Nm, Bid),
                        al_put(DefPos, Nm, Pos),
                        al_put(ValTy, Nm, Ty),
                        FnName,
                        AllowDupM
                    )
            end
    end.

%% Register every instruction destination in a block into the SSA definition block/position/type maps, rejecting duplicate SSA definitions.
% -spec xav_air_reg_insts_defs(list(), integer(), integer(), xai_str_int_map(), xai_str_int_map(), xai_str_str_map(), string()) -> any().
xav_air_reg_insts_defs(Insts, Bid, Idx, DefBlk, DefPos, ValTy, FnName) ->
    case (Insts =:= nil orelse Insts =:= []) of
        true -> {values, true, DefBlk, DefPos, ValTy, nil};
        false ->
            Dsts = al_nth(0, al_car(Insts)),
            {values, Ok, Db, Dp, Vt, Err} = xav_air_reg_defs_loop(Dsts, Bid, Idx, DefBlk, DefPos, ValTy, FnName, #{}),
            case (Ok =:= nil orelse Ok =:= []) of
                true -> {values, nil, Db, Dp, Vt, Err};
                false -> xav_air_reg_insts_defs(al_cdr(Insts), Bid, al_wrap((Idx + 1)), Db, Dp, Vt, FnName)
            end
    end.

%% Register all block-parameter and instruction SSA definitions across a function (allowing entry block params to match function params).
% -spec xav_air_collect_all_defs(list(), xai_str_set(), xai_str_int_map(), xai_str_int_map(), xai_str_str_map(), string()) -> any().
xav_air_collect_all_defs(Blks, FnParamsM, DefBlk, DefPos, ValTy, FnName) ->
    case (Blks =:= nil orelse Blks =:= []) of
        true -> {values, true, DefBlk, DefPos, ValTy, nil};
        false ->
            Blk = al_car(Blks),
            Bid = al_nth(0, Blk),
            Bparams = al_nth(2, Blk),
            Insts = al_nth(3, Blk),
            AllowM = case (Bid =:= 0) of
                true -> FnParamsM;
                false -> #{}
            end,
            {values, Ok1, Db1, Dp1, Vt1, E1} = xav_air_reg_defs_loop(Bparams, Bid, -1, DefBlk, DefPos, ValTy, FnName, AllowM),
            case (Ok1 =:= nil orelse Ok1 =:= []) of
                true -> {values, nil, Db1, Dp1, Vt1, E1};
                false ->
                    {values, Ok2, Db2, Dp2, Vt2, E2} = xav_air_reg_insts_defs(Insts, Bid, 0, Db1, Dp1, Vt1, FnName),
                    case (Ok2 =:= nil orelse Ok2 =:= []) of
                        true -> {values, nil, Db2, Dp2, Vt2, E2};
                        false -> xav_air_collect_all_defs(al_cdr(Blks), FnParamsM, Db2, Dp2, Vt2, FnName)
                    end
            end
    end.

%% Check strict dominance of every SSA variable use in reachable blocks
% -spec xav_air_check_uses_list(xai_str_list(), integer(), integer(), xai_int_set(), xai_str_int_map(), xai_str_int_map(), string(), string()) -> any().
xav_air_check_uses_list(Vars, Bid, Pos, DomB, DefBlk, DefPos, FnName, Bname) ->
    case (Vars =:= nil orelse Vars =:= []) of
        true -> nil;
        false ->
            V = al_car(Vars),
            case (not maps:is_key(V, DefBlk)) of
                true -> (FnName ++ "/" ++ Bname ++ ": use of undefined SSA value '" ++ V ++ "'");
                false ->
                    Db = maps:get(V, DefBlk, nil),
                    Dp = maps:get(V, DefPos, nil),
                    case ((Db =:= Bid) andalso (Dp < Pos)) of
                        true -> xav_air_check_uses_list(al_cdr(Vars), Bid, Pos, DomB, DefBlk, DefPos, FnName, Bname);
                        false -> case ((not (Db =:= Bid)) andalso maps:is_key(Db, DomB)) of
                            true -> xav_air_check_uses_list(al_cdr(Vars), Bid, Pos, DomB, DefBlk, DefPos, FnName, Bname);
                            false -> (FnName ++ "/" ++ Bname ++ ": non-dominating SSA use of '" ++ V ++ "' (defined in blk#" ++ al_str(Db) ++ ")")
                        end
                    end
            end
    end.

%% Verify that every SSA variable used by each instruction in a block is strictly dominated by its definition.
% -spec xav_air_check_blk_dom_insts(list(), integer(), integer(), xai_int_set(), xai_str_int_map(), xai_str_int_map(), string(), string()) -> any().
xav_air_check_blk_dom_insts(Insts, Bid, Idx, DomB, DefBlk, DefPos, FnName, Bname) ->
    case (Insts =:= nil orelse Insts =:= []) of
        true -> nil;
        false ->
            Ins = al_car(Insts),
            Uvs = xav_air_opnds_vars_loop(al_nth(2, Ins), nil),
            E1 = xav_air_check_uses_list(Uvs, Bid, Idx, DomB, DefBlk, DefPos, FnName, Bname),
            case (not (E1 =:= nil orelse E1 =:= [])) of
                true -> E1;
                false ->
                    xav_air_check_blk_dom_insts(
                        al_cdr(Insts),
                        Bid,
                        al_wrap((Idx + 1)),
                        DomB,
                        DefBlk,
                        DefPos,
                        FnName,
                        Bname
                    )
            end
    end.

%% Verify strict SSA dominance for all instruction and terminator uses across every reachable block in an AIR function.
% -spec xav_air_check_all_dom(list(), xai_int_set(), xai_dom_map(), xai_str_int_map(), xai_str_int_map(), string()) -> any().
xav_air_check_all_dom(Blks, Reach, DomM, DefBlk, DefPos, FnName) ->
    case (Blks =:= nil orelse Blks =:= []) of
        true -> nil;
        false ->
            Blk = al_car(Blks),
            Bid = al_nth(0, Blk),
            Bname = al_nth(1, Blk),
            Insts = al_nth(3, Blk),
            Term = al_nth(4, Blk),
            case (not maps:is_key(Bid, Reach)) of
                true -> xav_air_check_all_dom(al_cdr(Blks), Reach, DomM, DefBlk, DefPos, FnName);
                false ->
                    DomB = maps:get(Bid, DomM, nil),
                    E1 = xav_air_check_blk_dom_insts(Insts, Bid, 0, DomB, DefBlk, DefPos, FnName, Bname),
                    case (not (E1 =:= nil orelse E1 =:= [])) of
                        true -> E1;
                        false ->
                            {values, _Ok, _Tgts, Tvs, _Et} = xav_air_term_info(Term),
                            E2 = xav_air_check_uses_list(Tvs, Bid, 1000000, DomB, DefBlk, DefPos, FnName, Bname),
                            case (not (E2 =:= nil orelse E2 =:= [])) of
                                true -> E2;
                                false -> xav_air_check_all_dom(al_cdr(Blks), Reach, DomM, DefBlk, DefPos, FnName)
                            end
                    end
            end
    end.

%% Classify safepointing AIR instructions (matches src/xa_air.aln xa-air-v-is-safepoint-p)
% -spec xav_air_inst_is_safepoint_p(list(), xai_str_set()) -> boolean().
xav_air_inst_is_safepoint_p(Ins, FnEffMap) ->
    Op = al_nth(1, Ins),
    Args = al_nth(2, Ins),
    Cls = al_nth(3, Ins),
    case ((Op =:= "call") orelse (Op =:= "call.u")) of
        true -> C0 = al_list_head_or(Args, nil),
        case ((is_list(C0) andalso C0 =/= []) andalso
            (xav_air_id(al_car(C0)) =:= "sym") andalso
            al_pairp(al_cdr(C0))) of
            true ->
                Cn = xav_air_id(al_nth(1, C0)),
                case ((not (Cn =:= nil orelse Cn =:= [])) andalso maps:is_key(Cn, FnEffMap)) of
                    true ->
                        case maps:get(Cn, FnEffMap, nil) of
                            AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                            _ ->
                                xav_air_clauses_has_attr_p(Cls, "safepoint")
                        end;
                    false -> true
                end;
            false -> true
        end;
        false -> case ((Op =:= "call.clo") orelse (Op =:= "h.mv.call")) of
            true -> true;
            false -> case (Op =:= "call.rt") of
                true -> (not (al_truthy(xav_air_clauses_has_attr_p(Cls, "nogc")) andalso
    (not al_truthy(xav_air_clauses_has_attr_p(Cls, "safepoint")))));
                false -> case ((Op =:= "l.alloc") orelse
                    (Op =:= "l.alloc.fill") orelse
                    (Op =:= "h.cons") orelse
                    (Op =:= "h.clo.new") orelse
                    (Op =:= "h.add") orelse
                    (Op =:= "h.sub") orelse
                    (Op =:= "h.mul") orelse
                    (Op =:= "h.div") orelse
                    (Op =:= "h.mod") orelse
                    (Op =:= "h.f64.box") orelse
                    (Op =:= "h.map.put") orelse
                    (Op =:= "h.map.put.reuse") orelse
                    (Op =:= "h.rev.reuse") orelse
                    (Op =:= "h.str.cat") orelse
                    (Op =:= "h.struct.new") orelse
                    (Op =:= "h.vec.new") orelse
                    (Op =:= "h.vec.set") orelse
                    (Op =:= "h.vec.set.reuse") orelse
                    (Op =:= "h.arena.exit") orelse
                    (Op =:= "h.catch.exit")) of
                    true -> true;
                    false -> nil
                end
            end
        end
    end.

%% Return true when an AIR opcode is any call instruction (`call`, `call.u`, `call.clo`, `call.rt`, `h.mv.call`) subject to Rule P1 call-argument checks.
% -spec xav_air_is_any_call_p(string()) -> boolean().
xav_air_is_any_call_p(Op) ->
    ((Op =:= "call") orelse
        (Op =:= "call.u") orelse
        (Op =:= "call.clo") orelse
        (Op =:= "call.rt") orelse
        (Op =:= "h.mv.call")).

%% Rule P1 + Alloc->Init->Tag Forward CFG Dataflow
%% State at each block: (list defd-ptrs poisoned-ptrs untagged-allocs)
% -spec xav_air_p1_check_poisoned(xai_str_list(), xai_str_set(), string(), string()) -> any().
xav_air_p1_check_poisoned(Vars, Pois, FnName, Bname) ->
    case (Vars =:= nil orelse Vars =:= []) of
        true -> nil;
        false -> case maps:is_key(al_car(Vars), Pois) of
            true -> (FnName ++ "/" ++ Bname ++ ": Rule P1 violation: derived ptr '" ++ al_car(Vars) ++ "' used after safepoint");
            false -> xav_air_p1_check_poisoned(al_cdr(Vars), Pois, FnName, Bname)
        end
    end.

%% Enforce Rule P1 by rejecting any live raw heap `ptr` passed directly as an argument to a safepointing call or tailcall.
% -spec xav_air_p1_check_call_args(xai_str_list(), xai_str_set(), string(), string(), string()) -> any().
xav_air_p1_check_call_args(Vars, Defd, Op, FnName, Bname) ->
    case (Vars =:= nil orelse Vars =:= []) of
        true -> nil;
        false -> case maps:is_key(al_car(Vars), Defd) of
            true -> (FnName ++ "/" ++ Bname ++ ": Rule P1 violation: live heap ptr '" ++ al_car(Vars) ++ "' passed to safepointing " ++ Op);
            false -> xav_air_p1_check_call_args(al_cdr(Vars), Defd, Op, FnName, Bname)
        end
    end.

%% Record newly defined heap `ptr` results (excluding stack `l.alloca`) in `defd` and mark `l.alloc`/`l.alloc.fill` pointers as untagged until `l.tag`.
% -spec xav_air_p1_add_dsts(xai_str_pair_list(), string(), xai_str_set(), xai_str_set()) -> {xai_str_set(), xai_str_set()}.
xav_air_p1_add_dsts(Dsts, Op, Defd, Untag) ->
    case (Dsts =:= nil orelse Dsts =:= []) of
        true -> [Defd | Untag];
        false ->
            D = al_car(Dsts),
            Nm = al_car(D),
            Ty = al_cdr(D),
            IsPtr = ((Ty =:= "ptr") andalso (not (Op =:= "l.alloca"))),
            IsAlloc = ((Op =:= "l.alloc") orelse (Op =:= "l.alloc.fill")),
            xav_air_p1_add_dsts(
                al_cdr(Dsts),
                Op,
                case al_truthy(IsPtr) of
                    true -> al_put(Defd, Nm, true);
                    false -> Defd
                end,
                case (al_truthy(IsPtr) andalso al_truthy(IsAlloc)) of
                    true -> al_put(Untag, Nm, true);
                    false -> Untag
                end
            )
    end.

%% Abstractly step a block's instructions for Rule P1 and Alloc-Init-Tag: reject poisoned ptr uses, ptr call args, and untagged allocs at safepoints, poisoning live ptrs on GC.
% -spec xav_air_p1_step_insts(list(), xai_str_set(), xai_str_set(), xai_str_set(), xai_str_set(), string(), string()) -> any().
xav_air_p1_step_insts(Insts, Defd, Pois, Untag, FnEffMap, FnName, Bname) ->
    case (Insts =:= nil orelse Insts =:= []) of
        true -> {values, true, [Defd, Pois, Untag], nil};
        false ->
            Ins = al_car(Insts),
            Dsts = al_nth(0, Ins),
            Op = al_nth(1, Ins),
            Args = al_nth(2, Ins),
            Uvs = xav_air_opnds_vars_loop(Args, nil),
            E1 = xav_air_p1_check_poisoned(Uvs, Pois, FnName, Bname),
            case (not (E1 =:= nil orelse E1 =:= [])) of
                true -> {values, nil, nil, E1};
                false ->
                    SpP = xav_air_inst_is_safepoint_p(Ins, FnEffMap),
                    E2 = case (al_truthy(SpP) andalso al_truthy(xav_air_is_any_call_p(Op))) of
                        true -> xav_air_p1_check_call_args(Uvs, Defd, Op, FnName, Bname);
                        false -> nil
                    end,
                    case (not (E2 =:= nil orelse E2 =:= [])) of
                        true -> {values, nil, nil, E2};
                        false -> case (al_truthy(SpP) andalso (al_len(Untag) > 0)) of
                            true -> {values, nil, nil, (FnName ++ "/" ++ Bname ++ ": Alloc-Init-Tag violation: untagged l.alloc ptr '" ++ al_car(maps:keys(Untag)) ++ "' live at safepoint " ++ Op)};
                            false -> Untag1 = case ((Op =:= "l.tag") andalso (is_list(Args) andalso Args =/= []) andalso is_atom(al_car(Args))) of
                                true ->
                                    Vn = al_str(al_car(Args)),
                                    case maps:is_key(Vn, Untag) of
                                        true -> maps:remove(Vn, Untag);
                                        false -> Untag
                                    end;
                                false -> Untag
                            end,
                            Pois1 = case al_truthy(SpP) of
                                true -> xav_map_union(Pois, Defd);
                                false -> Pois
                            end,
                            Pois2 = xav_air_p1_del_dsts(Dsts, Pois1),
                            Defd1 = case al_truthy(SpP) of
                                true -> #{};
                                false -> Defd
                            end,
                            Du2 = xav_air_p1_add_dsts(Dsts, Op, Defd1, Untag1),
                            xav_air_p1_step_insts(al_cdr(Insts), al_car(Du2), Pois2, al_cdr(Du2), FnEffMap, FnName, Bname)
                        end
                    end
            end
    end.

%% Clear poison bits for SSA names being freshly (re)defined by an instruction or block parameter list.
% -spec xav_air_p1_del_dsts(xai_str_pair_list(), xai_str_set()) -> xai_str_set().
xav_air_p1_del_dsts(Dsts, Pois) ->
    case (Dsts =:= nil orelse Dsts =:= []) of
        true -> Pois;
        false ->
            Nm = al_car(al_car(Dsts)),
            xav_air_p1_del_dsts(
                al_cdr(Dsts),
                case maps:is_key(Nm, Pois) of
                    true -> maps:remove(Nm, Pois);
                    false -> Pois
                end
            )
    end.

%% Join two Rule P1 abstract states at a CFG merge by unioning their live-ptr, poisoned-ptr, and untagged-alloc sets.
% -spec xav_air_p1_st_merge(xai_p1_state(), xai_p1_state()) -> xai_p1_state().
xav_air_p1_st_merge(S1, S2) ->
    [
        xav_map_union(al_nth(0, S1), al_nth(0, S2)),
        xav_map_union(al_nth(1, S1), al_nth(1, S2)),
        xav_map_union(al_nth(2, S1), al_nth(2, S2))
    ].

%% Check exact equality of two Rule P1 3-set abstract states to detect fixed-point convergence.
% -spec xav_air_p1_st_eq_p(xai_p1_state(), xai_p1_state()) -> boolean().
xav_air_p1_st_eq_p(S1, S2) ->
    case al_truthy(xav_set_eq_p(al_nth(0, S1), al_nth(0, S2))) of
        true ->
            case al_truthy(xav_set_eq_p(al_nth(1, S1), al_nth(1, S2))) of
                true ->
                    xav_set_eq_p(al_nth(2, S1), al_nth(2, S2));
                false -> nil
            end;
        false -> nil
    end.

%% Insert any `ptr`-typed block parameters into the active live-heap-pointer set at block entry.
% -spec xav_air_p1_add_param_ptrs(xai_str_pair_list(), xai_str_set()) -> xai_str_set().
xav_air_p1_add_param_ptrs(Bparams, Defd) ->
    case (Bparams =:= nil orelse Bparams =:= []) of
        true -> Defd;
        false ->
            P = al_car(Bparams),
            xav_air_p1_add_param_ptrs(
                al_cdr(Bparams),
                case (al_cdr(P) =:= "ptr") of
                    true -> al_put(Defd, al_car(P), true);
                    false -> Defd
                end
            )
    end.

%% Propagate a block's Rule P1 exit state into successor blocks (poisoning live ptrs along exception-handler edges) and enqueue changed successors.
% -spec xav_air_p1_prop_succs(xai_int_list(), xai_p1_state(), boolean(), xai_p1_state_map(), xai_int_list()) -> any().
xav_air_p1_prop_succs(Sids, OutSt, IsHandlerP, InM, Wl) ->
    case (Sids =:= nil orelse Sids =:= []) of
        true -> {values, InM, Wl};
        false ->
            Sb = al_car(Sids),
            Est = case al_truthy(IsHandlerP) of
                true -> [#{}, xav_map_union(al_nth(1, OutSt), al_nth(0, OutSt)), al_nth(2, OutSt)];
                false -> OutSt
            end,
            case (not maps:is_key(Sb, InM)) of
                true -> xav_air_p1_prop_succs(al_cdr(Sids), OutSt, IsHandlerP, al_put(InM, Sb, Est), [Sb | Wl]);
                false ->
                    Old = maps:get(Sb, InM, nil),
                    Mrg = xav_air_p1_st_merge(Old, Est),
                    case al_truthy(xav_air_p1_st_eq_p(Old, Mrg)) of
                        true -> xav_air_p1_prop_succs(al_cdr(Sids), OutSt, IsHandlerP, InM, Wl);
                        false -> xav_air_p1_prop_succs(al_cdr(Sids), OutSt, IsHandlerP, al_put(InM, Sb, Mrg), [Sb | Wl])
                    end
            end
    end.

%% Determine whether an AIR terminator (`tailcall*`) can trigger GC using transitive callee effects and explicit `nogc`/`safepoint` attributes.
% -spec xav_air_term_is_safepoint_p(list(), xai_str_set()) -> boolean().
xav_air_term_is_safepoint_p(Term, FnEffMap) ->
    Op = al_nth(1, Term),
    Args = al_nth(2, Term),
    Cls = al_nth(3, Term),
    case ((Op =:= "tailcall") orelse (Op =:= "tailcall.u")) of
        true -> C0 = al_list_head_or(Args, nil),
        case ((is_list(C0) andalso C0 =/= []) andalso
            (xav_air_id(al_car(C0)) =:= "sym") andalso
            al_pairp(al_cdr(C0))) of
            true ->
                Cn = xav_air_id(al_nth(1, C0)),
                case ((not (Cn =:= nil orelse Cn =:= [])) andalso maps:is_key(Cn, FnEffMap)) of
                    true ->
                        case maps:get(Cn, FnEffMap, nil) of
                            AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                            _ ->
                                xav_air_clauses_has_attr_p(Cls, "safepoint")
                        end;
                    false -> true
                end;
            false -> true
        end;
        false -> case (Op =:= "tailcall.clo") of
            true -> true;
            false -> case (Op =:= "tailcall.rt") of
                true -> (not (al_truthy(xav_air_clauses_has_attr_p(Cls, "nogc")) andalso
    (not al_truthy(xav_air_clauses_has_attr_p(Cls, "safepoint")))));
                false -> nil
            end
        end
    end.

%% Worklist dataflow driver verifying Rule P1 and Alloc-Init-Tag across all reachable blocks, terminators, and handler edges of an AIR function.
% -spec xav_air_p1_wl_loop(xai_int_list(), xai_inst_map(), xai_str_int_map(), xai_str_set(), xai_p1_state_map(), string(), integer()) -> any().
xav_air_p1_wl_loop(Wl, BlkM, B2i, FnEffMap, InM, FnName, Steps) ->
    case (Wl =:= nil orelse Wl =:= []) of
        true -> nil;
        false -> case (Steps =< 0) of
            true -> (FnName ++ ": AIR P1 fixed-point exceeded iteration bound");
            false -> Bid = al_car(Wl),
            Rem = al_cdr(Wl),
            Blk = maps:get(Bid, BlkM, nil),
            Bname = al_nth(1, Blk),
            Bparams = al_nth(2, Blk),
            Insts = al_nth(3, Blk),
            Term = al_nth(4, Blk),
            Ist = maps:get(Bid, InM, nil),
            Defd0 = xav_air_p1_add_param_ptrs(Bparams, al_nth(0, Ist)),
            Pois0 = xav_air_p1_del_dsts(Bparams, al_nth(1, Ist)),
            {values, OkS, OutSt, ErrS} = xav_air_p1_step_insts(Insts, Defd0, Pois0, al_nth(2, Ist), FnEffMap, FnName, Bname),
            case (OkS =:= nil orelse OkS =:= []) of
                true -> ErrS;
                false ->
                    {values, _Ok, Ttgts, Tvs, _Et} = xav_air_term_info(Term),
                    ETv = xav_air_p1_check_poisoned(Tvs, al_nth(1, OutSt), FnName, Bname),
                    TSp = xav_air_term_is_safepoint_p(Term, FnEffMap),
                    ETc = case (not (ETv =:= nil orelse ETv =:= [])) of
                        true -> ETv;
                        false -> case (not al_truthy(TSp)) of
                            true -> nil;
                            false -> case (not al_null(xav_air_p1_check_call_args(Tvs, al_nth(0, OutSt), al_nth(1, Term), FnName, Bname))) of
                                true -> xav_air_p1_check_call_args(Tvs, al_nth(0, OutSt), al_nth(1, Term), FnName, Bname);
                                false -> case (al_len(al_nth(2, OutSt)) > 0) of
                                    true -> (FnName ++ "/" ++ Bname ++ ": Alloc-Init-Tag violation: untagged l.alloc ptr '" ++ al_car(maps:keys(al_nth(2, OutSt))) ++ "' live at safepointing " ++ al_nth(1, Term));
                                    false -> nil
                                end
                            end
                        end
                    end,
                    case (not (ETc =:= nil orelse ETc =:= [])) of
                        true -> ETc;
                        false ->
                            Tsids = xav_air_tgts_to_ids(Ttgts, B2i, nil),
                            Hsids = xav_air_tgts_to_ids(xav_air_collect_inst_blk_refs(Insts, nil), B2i, nil),
                            {values, Im1, Wl1} = xav_air_p1_prop_succs(Tsids, OutSt, nil, InM, Rem),
                            {values, Im2, Wl2} = xav_air_p1_prop_succs(Hsids, OutSt, true, Im1, Wl1),
                            xav_air_p1_wl_loop(Wl2, BlkM, B2i, FnEffMap, Im2, FnName, al_wrap((Steps - 1)))
                    end
            end
        end
    end.

%% Map a list of `(block-name . args)` edge targets to their numeric block IDs via `b2i`.
% -spec xav_air_tgts_to_ids(list({string(), list()}), xai_str_int_map(), xai_int_list()) -> xai_int_list().
xav_air_tgts_to_ids(Tgts, B2i, Acc) ->
    case (Tgts =:= nil orelse Tgts =:= []) of
        true -> lists:reverse(Acc);
        false -> xav_air_tgts_to_ids(al_cdr(Tgts), B2i, [maps:get(al_car(al_car(Tgts)), B2i, nil) | Acc])
    end.

%% Build a block-ID-to-block-record lookup map for O(1) block access during worklist verification.
% -spec xav_air_index_blks_m(list(), xai_inst_map()) -> xai_inst_map().
xav_air_index_blks_m(Blks, M) ->
    case (Blks =:= nil orelse Blks =:= []) of
        true -> M;
        false -> xav_air_index_blks_m(al_cdr(Blks), al_put(M, al_nth(0, al_car(Blks)), al_car(Blks)))
    end.

%% Verify a single parsed AIR (func ...) form
% -spec xav_air_verify_fn_form(any(), xai_str_set()) -> any().
xav_air_verify_fn_form(Fform, FnEffMap) ->
    case (not ((is_list(Fform) andalso Fform =/= []) andalso
        (xav_air_id(al_car(Fform)) =:= "func") andalso
        (xav_list_len(Fform) >= 6))) of
        true -> {values, nil, "malformed (func ...) form"};
        false ->
            FnName = xav_air_id(al_nth(1, Fform)),
            Pform = al_nth(2, Fform),
            Arr = xav_air_id(al_nth(3, Fform)),
            Body0 = al_cdr(al_cdr(al_cdr(al_cdr(al_cdr(Fform))))),
            case (FnName =:= nil orelse FnName =:= []) of
                true -> {values, nil, "invalid AIR function name"};
                false -> case (not (Arr =:= "->")) of
                    true -> {values, nil, (FnName ++ ": expected '->' in func signature")};
                    false -> {values, OkFp, Fparams, ErrFp} = case (Pform =:= nil orelse Pform =:= []) of
                        true -> {values, true, nil, nil};
                        false -> xav_air_parse_params_loop(Pform, nil)
                    end,
                    case (OkFp =:= nil orelse OkFp =:= []) of
                        true -> {values, nil, (FnName ++ ": " ++ ErrFp)};
                        false ->
                            Bforms = case ((is_list(Body0) andalso Body0 =/= []) andalso
                                al_pairp(al_car(Body0)) andalso
                                (xav_air_id(al_car(al_car(Body0))) =:= "attrs")) of
                                true -> al_cdr(Body0);
                                false -> Body0
                            end,
                            {values, OkBs, Blks, B2i, B2a, B2h, ErrBs} = xav_air_parse_blocks_loop(Bforms, 0, nil, #{}, #{}, #{}, FnName),
                            case (OkBs =:= nil orelse OkBs =:= []) of
                                true -> {values, nil, ErrBs};
                                false ->
                                    {values, OkCfg, SuccsM, PredsM, ErrCfg} = xav_air_build_cfg_loop(Blks, B2i, B2a, B2h, FnName, #{}, #{}),
                                    case (OkCfg =:= nil orelse OkCfg =:= []) of
                                        true -> {values, nil, ErrCfg};
                                        false ->
                                            FpM = xav_air_p1_add_param_ptrs_all(Fparams, #{}),
                                            InitDb = xav_air_init_fp_map(Fparams, 0, #{}),
                                            InitDp = xav_air_init_fp_map(Fparams, -1, #{}),
                                            InitVt = xav_air_init_fp_ty(Fparams, #{}),
                                            {values, OkD, DefBlk, DefPos, ValTy, ErrD} = xav_air_collect_all_defs(Blks, FpM, InitDb, InitDp, InitVt, FnName),
                                            case (OkD =:= nil orelse OkD =:= []) of
                                                true -> {values, nil, ErrD};
                                                false ->
                                                    {values, Rpo, Reach} = xav_air_rpo_loop([[0 | al_map_get_or(SuccsM, 0, nil)]], SuccsM, al_put(#{}, 0, true), nil),
                                                    Dom0 = xav_air_init_dom_loop(Rpo, Reach, #{}),
                                                    MaxIt = al_wrap((al_wrap((4 * xav_list_len(Rpo))) + 64)),
                                                    {values, OkDom, DomM, DomConvErr} = xav_air_dom_fixpt(Rpo, Reach, PredsM, Dom0, MaxIt, FnName),
                                                    case (OkDom =:= nil orelse OkDom =:= []) of
                                                        true -> {values, nil, DomConvErr};
                                                        false ->
                                                            DomErr = xav_air_check_all_dom(Blks, Reach, DomM, DefBlk, DefPos, FnName),
                                                            case (not (DomErr =:= nil orelse DomErr =:= [])) of
                                                                true -> {values, nil, DomErr};
                                                                false ->
                                                                    BlkM = xav_air_index_blks_m(Blks, #{}),
                                                                    EDefd = xav_air_p1_add_param_ptrs(Fparams, #{}),
                                                                    In0 = al_put(#{}, 0, [EDefd, #{}, #{}]),
                                                                    P1Err = xav_air_p1_wl_loop([0], BlkM, B2i, FnEffMap, In0, FnName, 20000),
                                                                    case (not (P1Err =:= nil orelse P1Err =:= [])) of
                                                                        true -> {values, nil, P1Err};
                                                                        false -> {values, true, "OK"}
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

%% Mark every parameter name in `ps` in a lookup set (used to identify entry function parameters).
% -spec xav_air_p1_add_param_ptrs_all(xai_str_pair_list(), xai_str_set()) -> xai_str_set().
xav_air_p1_add_param_ptrs_all(Ps, M) ->
    xav_list_fold(fun(Acc, P) -> al_put(Acc, al_car(P), true) end, M, Ps).

%% Initialize an SSA metadata map (`def-blk` or `def-pos`) with a uniform value `val` for all function parameters.
% -spec xav_air_init_fp_map(list({K, A}), V, #{K => V}) -> #{K => V}.
xav_air_init_fp_map(Ps, Val, M) ->
    xav_list_fold(fun(Acc, P) -> al_put(Acc, al_car(P), Val) end, M, Ps).

%% Seed the SSA value-type map with the declared types of all function parameters.
% -spec xav_air_init_fp_ty(xai_str_pair_list(), xai_str_str_map()) -> xai_str_str_map().
xav_air_init_fp_ty(Ps, M) ->
    xav_list_fold(fun(Acc, P) -> al_put(Acc, al_car(P), al_cdr(P)) end, M, Ps).

%% Collect function effect summary map (fname -> alloc/move/hp-p) and list of func forms, rejecting dotted tails.
% -spec xav_air_scan_mod_items(any(), list(), xai_str_set()) -> any().
xav_air_scan_mod_items(Items, Fns, FnEffMap) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> {values, true, lists:reverse(Fns), FnEffMap, nil};
        false -> case (not (is_list(Items) andalso Items =/= [])) of
            true -> {values, nil, nil, FnEffMap, "malformed air-module item list (dotted tail)"};
            false -> It = al_car(Items),
            case ((is_list(It) andalso It =/= []) andalso (xav_air_id(al_car(It)) =:= "func")) of
                true ->
                    case (xav_list_len(It) < 6) of
                        true -> {values, nil, nil, FnEffMap, "malformed (func ...) form"};
                        false ->
                            FnName = xav_air_id(al_nth(1, It)),
                            Body0 = al_cdr(al_cdr(al_cdr(al_cdr(al_cdr(It))))),
                            HasAttrs = ((is_list(Body0) andalso Body0 =/= []) andalso
                                al_pairp(al_car(Body0)) andalso
                                (xav_air_id(al_car(al_car(Body0))) =:= "attrs")),
                            case (al_truthy(HasAttrs) andalso
                                ((xav_list_len(al_car(Body0)) < 1) orelse
                                    (not al_truthy(xav_air_clauses_proper_p(al_cdr(al_car(Body0))))))) of
                                true -> {values, nil, nil, FnEffMap, "malformed function (attrs ...) form"};
                                false ->
                                    AllocP = case al_truthy(HasAttrs) of
                                        true -> xav_air_fn_has_alloc_eff_p(al_cdr(al_car(Body0)));
                                        false -> nil
                                    end,
                                    xav_air_scan_mod_items(
                                        al_cdr(Items),
                                        [It | Fns],
                                        case (FnName =:= nil orelse FnName =:= []) of
                                            true -> FnEffMap;
                                            false -> al_put(FnEffMap, FnName, AllocP)
                                        end
                                    )
                            end
                    end;
                false -> xav_air_scan_mod_items(al_cdr(Items), Fns, FnEffMap)
            end
        end
    end.

%% Verify every AIR `(func ...)` form in a module against `fn-eff-map`, stopping on the first failure and counting verified functions.
% -spec xav_air_verify_fns_loop(list(), xai_str_set(), integer()) -> any().
xav_air_verify_fns_loop(Fns, FnEffMap, Cnt) ->
    case (Fns =:= nil orelse Fns =:= []) of
        true -> {values, true, "OK", Cnt};
        false ->
            {values, Ok, Err} = xav_air_verify_fn_form(al_car(Fns), FnEffMap),
            case (Ok =:= nil orelse Ok =:= []) of
                true -> {values, nil, Err, Cnt};
                false -> xav_air_verify_fns_loop(al_cdr(Fns), FnEffMap, al_wrap((Cnt + 1)))
            end
    end.

%% Compute actual transitive safepointing effects from function bodies (never blindly trust attrs!)
% -spec xav_air_eff_raw_inst_sp_p(any(), xai_str_set()) -> boolean().
xav_air_eff_raw_inst_sp_p(Form, FnEffMap) ->
    case (not (is_list(Form) andalso Form =/= [])) of
        true -> nil;
        false ->
            {values, Ok, Ins, _E} = xav_air_parse_inst(Form),
            case (Ok =:= nil orelse Ok =:= []) of
                true -> nil;
                false ->
                    case xav_air_inst_is_safepoint_p(Ins, FnEffMap) of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            xav_air_term_is_safepoint_p(Ins, FnEffMap)
                    end
            end
    end.

%% Scan a block's raw statements to detect whether any instruction or terminator may reach a GC safepoint under `fn-eff-map`.
% -spec xav_air_eff_scan_stmts(any(), xai_str_set()) -> boolean().
xav_air_eff_scan_stmts(Stmts, FnEffMap) ->
    case (not (is_list(Stmts) andalso Stmts =/= [])) of
        true -> nil;
        false -> case al_truthy(xav_air_eff_raw_inst_sp_p(al_car(Stmts), FnEffMap)) of
            true -> true;
            false -> xav_air_eff_scan_stmts(al_cdr(Stmts), FnEffMap)
        end
    end.

%% Scan all `(block ...)` forms of a function to test whether its body contains any direct or transitive safepoint.
% -spec xav_air_eff_scan_blks(any(), xai_str_set()) -> boolean().
xav_air_eff_scan_blks(Blks, FnEffMap) ->
    case (not (is_list(Blks) andalso Blks =/= [])) of
        true -> nil;
        false -> case (al_pairp(al_car(Blks)) andalso
            (xav_air_id(al_car(al_car(Blks))) =:= "block") andalso
            (xav_list_len(al_car(Blks)) >= 4) andalso
            al_truthy(xav_air_eff_scan_stmts(al_cdr(al_cdr(al_cdr(al_car(Blks)))), FnEffMap))) of
            true -> true;
            false -> xav_air_eff_scan_blks(al_cdr(Blks), FnEffMap)
        end
    end.

%% Skip optional function `(attrs ...)` and check whether an AIR function's body can trigger a safepoint under the current effect map.
% -spec xav_air_eff_fn_body_sp_p(any(), xai_str_set()) -> boolean().
xav_air_eff_fn_body_sp_p(FnForm, FnEffMap) ->
    case (not ((is_list(FnForm) andalso FnForm =/= []) andalso (xav_list_len(FnForm) >= 6))) of
        true -> nil;
        false ->
            Body0 = al_cdr(al_cdr(al_cdr(al_cdr(al_cdr(FnForm))))),
            Blks = case ((is_list(Body0) andalso Body0 =/= []) andalso
                al_pairp(al_car(Body0)) andalso
                (xav_air_id(al_car(al_car(Body0))) =:= "attrs")) of
                true -> al_cdr(Body0);
                false -> Body0
            end,
            xav_air_eff_scan_blks(Blks, FnEffMap)
    end.

%% Run one monotone pass marking AIR functions as safepointing whenever their bodies call an already-marked callee or allocating op.
% -spec xav_air_eff_pass(list(), xai_str_set(), boolean()) -> any().
xav_air_eff_pass(Fns, FnEffMap, Changed) ->
    case (Fns =:= nil orelse Fns =:= []) of
        true -> {values, FnEffMap, Changed};
        false ->
            FnForm = al_car(Fns),
            Fname = xav_air_id(al_nth(1, FnForm)),
            case ((Fname =:= nil orelse Fname =:= []) orelse al_truthy(al_map_get_or(FnEffMap, Fname, nil))) of
                true -> xav_air_eff_pass(al_cdr(Fns), FnEffMap, Changed);
                false -> case al_truthy(xav_air_eff_fn_body_sp_p(FnForm, FnEffMap)) of
                    true -> xav_air_eff_pass(al_cdr(Fns), al_put(FnEffMap, Fname, true), true);
                    false -> xav_air_eff_pass(al_cdr(Fns), FnEffMap, Changed)
                end
            end
    end.

%% Compute the transitive safepoint effect closure across all functions in an AIR module so callees cannot lie about `nogc`/purity.
% -spec xav_air_eff_fixpt(list(), xai_str_set(), integer()) -> any().
xav_air_eff_fixpt(Fns, FnEffMap, Iters) ->
    case (Iters =< 0) of
        true -> {values, nil, FnEffMap, "AIR transitive safepoint effect closure did not converge"};
        false ->
            {values, M2, Ch} = xav_air_eff_pass(Fns, FnEffMap, nil),
            case (Ch =:= nil orelse Ch =:= []) of
                true -> {values, true, M2, nil};
                false -> xav_air_eff_fixpt(Fns, M2, al_wrap((Iters - 1)))
            end
    end.

%% Verify a parsed (air-module ...) S-expression
xav_air_verify_mod(ModForm) ->
    case ((not (is_list(ModForm) andalso ModForm =/= [])) orelse
        (not (xav_air_id(al_car(ModForm)) =:= "air-module")) orelse
        (xav_list_len(ModForm) < 2)) of
        true -> {values, nil, "expected (air-module <name> ...)", 0};
        false ->
            {values, OkS, Fns, FnEff0, ErrS} = xav_air_scan_mod_items(al_cdr(al_cdr(ModForm)), nil, #{}),
            case (OkS =:= nil orelse OkS =:= []) of
                true -> {values, nil, ErrS, 0};
                false -> case (Fns =:= nil orelse Fns =:= []) of
                    true -> {values, nil, "air-module contains zero functions", 0};
                    false -> {values, OkE, FnEffMap, ErrE} = xav_air_eff_fixpt(Fns, FnEff0, al_wrap((xav_list_len(Fns) + 4))),
                    case (OkE =:= nil orelse OkE =:= []) of
                        true -> {values, nil, ErrE, 0};
                        false -> xav_air_verify_fns_loop(Fns, FnEffMap, 0)
                    end
                end
            end
    end.

%% Check structure and operand bounds for AIR-emitted x86-64 MIR, including extended opcodes (AIR SIMD 164..176).
% -spec xav_amir_check_inst_bounds(any(), string(), integer(), xai_str_set(), xai_str_set()) -> any().
xav_amir_check_inst_bounds(Ins, FnName, Idx, LocalLbls, FnEntries) ->
    case (not (is_list(Ins) andalso Ins =/= [])) of
        true -> (FnName ++ "@" ++ al_str(Idx) ++ ": MIR instruction is not a list");
        false ->
            Op = al_car(Ins),
            Alen = xav_list_len(Ins),
            case ((not is_number(Op)) orelse
                (Op < 0) orelse
                (Op > 176) orelse
                (Op =:= 146) orelse
                (Op =:= 147) orelse
                (Op =:= 149)) of
                true -> (FnName ++ "@" ++ al_str(Idx) ++ ": MIR opcode out of range 0..176: " ++ al_str(Op));
                false -> case (((Op >= 164) andalso (Op =< 170)) orelse (Op =:= 173)) of
                    true -> case ((Alen =:= 3) andalso
                        al_truthy(xav_reg_ok_p(al_nth(1, Ins))) andalso
                        al_truthy(xav_reg_ok_p(al_nth(2, Ins)))) of
                        true -> nil;
                        false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid SIMD reg-reg operand in op " ++ al_str(Op))
                    end;
                    false -> case (Op =:= 171) of
                        true -> case ((Alen =:= 4) andalso
                            al_truthy(xav_reg_ok_p(al_nth(1, Ins))) andalso
                            al_truthy(xav_reg_ok_p(al_nth(2, Ins))) andalso
                            al_truthy(xav_i32_ok_p(al_nth(3, Ins)))) of
                            true -> nil;
                            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid vpmovsxdq-ym operand in op 171")
                        end;
                        false -> case ((Op =:= 172) orelse (Op =:= 174) orelse (Op =:= 175) orelse (Op =:= 176)) of
                            true -> case ((Alen =:= 4) andalso
                                al_truthy(xav_reg_ok_p(al_nth(1, Ins))) andalso
                                al_truthy(xav_reg_ok_p(al_nth(2, Ins))) andalso
                                al_truthy(xav_reg_ok_p(al_nth(3, Ins)))) of
                                true -> nil;
                                false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid VEX yyy operand in op " ++ al_str(Op))
                            end;
                            false -> case ((Op =:= 40) orelse (Op =:= 42) orelse (Op =:= 44) orelse (Op =:= 120)) of
                                true -> case (not (((Alen =:= 4) orelse (Alen =:= 5)) andalso
                                    al_truthy(xav_reg_ok_p(al_nth(1, Ins))) andalso
                                    al_truthy(xav_reg_ok_p(al_nth(2, Ins))) andalso
                                    al_truthy(xav_reg_ok_p(al_nth(3, Ins))) andalso
                                    ((Alen =:= 4) orelse al_truthy(xav_i32_ok_p(al_nth(4, Ins)))))) of
                                    true -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid SIB load operand in op " ++ al_str(Op));
                                    false -> case (al_nth(3, Ins) =:= 4) of
                                        true -> (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden rsp (reg 4) as SIB index in op " ++ al_str(Op));
                                        false -> nil
                                    end
                                end;
                                false -> case ((Op =:= 41) orelse (Op =:= 43) orelse (Op =:= 45)) of
                                    true -> case (not (((Alen =:= 4) orelse (Alen =:= 5)) andalso
                                        al_truthy(xav_reg_ok_p(al_nth(1, Ins))) andalso
                                        al_truthy(xav_reg_ok_p(al_nth(2, Ins))) andalso
                                        al_truthy(xav_reg_ok_p(al_nth(3, Ins))) andalso
                                        ((Alen =:= 4) orelse al_truthy(xav_i32_ok_p(al_nth(4, Ins)))))) of
                                        true -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid SIB store operand in op " ++ al_str(Op));
                                        false -> case (al_nth(2, Ins) =:= 4) of
                                            true -> (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden rsp (reg 4) as SIB index in op " ++ al_str(Op));
                                            false -> nil
                                        end
                                    end;
                                    false -> case (Op =:= 140) of
                                        true -> case ((Alen =:= 3) andalso
                                            al_truthy(xav_valid_cc_p(al_nth(1, Ins))) andalso
                                            al_truthy(xav_reg_ok_p(al_nth(2, Ins)))) of
                                            true -> nil;
                                            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid setcc operand in op 140")
                                        end;
                                        false -> case (Op =:= 141) of
                                            true -> case ((Alen =:= 2) andalso al_truthy(xav_reg_ok_p(al_nth(1, Ins)))) of
                                                true -> nil;
                                                false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid movzx-rb operand in op 141")
                                            end;
                                            false -> case (Op =:= 142) of
                                                true -> case ((Alen =:= 4) andalso
                                                    al_truthy(xav_reg_ok_p(al_nth(1, Ins))) andalso
                                                    al_truthy(xav_i32_ok_p(al_nth(2, Ins))) andalso
                                                    al_truthy(xav_i32_ok_p(al_nth(3, Ins)))) of
                                                    true -> nil;
                                                    false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid mov-mi64 operand in op 142")
                                                end;
                                                false -> case (Op =:= 143) of
                                                    true -> case ((Alen =:= 4) andalso
                                                        al_truthy(xav_reg_ok_p(al_nth(1, Ins))) andalso
                                                        al_truthy(xav_reg_ok_p(al_nth(2, Ins))) andalso
                                                        al_truthy(xav_i32_ok_p(al_nth(3, Ins)))) of
                                                        true -> nil;
                                                        false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid movzx-rm16 operand in op 143")
                                                    end;
                                                    false -> case (Op =:= 144) of
                                                        true -> case ((Alen =:= 4) andalso
                                                            al_truthy(xav_reg_ok_p(al_nth(1, Ins))) andalso
                                                            al_truthy(xav_i32_ok_p(al_nth(2, Ins))) andalso
                                                            al_truthy(xav_reg_ok_p(al_nth(3, Ins)))) of
                                                            true -> nil;
                                                            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid mov-mr16 operand in op 144")
                                                        end;
                                                        false -> case (Op =:= 145) of
                                                            true -> case ((Alen =:= 4) andalso
                                                                is_number(al_nth(1, Ins)) andalso
                                                                ((al_nth(1, Ins) =:= 8) orelse (al_nth(1, Ins) =:= 16) orelse (al_nth(1, Ins) =:= 32)) andalso
                                                                al_truthy(xav_reg_ok_p(al_nth(2, Ins))) andalso
                                                                al_truthy(xav_reg_ok_p(al_nth(3, Ins)))) of
                                                                true -> nil;
                                                                false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid movsx-rr operand in op 145")
                                                            end;
                                                            false -> case (Op =:= 148) of
                                                                true -> case (not ((Alen =:= 6) andalso
                                                                    al_truthy(xav_reg_ok_p(al_nth(1, Ins))) andalso
                                                                    al_truthy(xav_reg_ok_p(al_nth(2, Ins))) andalso
                                                                    al_truthy(xav_reg_ok_p(al_nth(3, Ins))) andalso
                                                                    is_number(al_nth(4, Ins)) andalso
                                                                    (al_nth(4, Ins) >= 0) andalso
                                                                    (al_nth(4, Ins) =< 3) andalso
                                                                    al_truthy(xav_i32_ok_p(al_nth(5, Ins))))) of
                                                                    true -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid lea-sib operand in op 148");
                                                                    false -> case (al_nth(3, Ins) =:= 4) of
                                                                        true -> (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden rsp (reg 4) as lea-sib index in op 148");
                                                                        false -> nil
                                                                    end
                                                                end;
                                                                false -> case (Op =:= 150) of
                                                                    true -> case ((Alen =:= 3) andalso
                                                                        al_truthy(xav_i32_ok_p(al_nth(1, Ins))) andalso
                                                                        al_truthy(xav_i32_ok_p(al_nth(2, Ins)))) of
                                                                        true -> nil;
                                                                        false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid mov-gsi64 operand in op 150")
                                                                    end;
                                                                    false -> case (Op =:= 151) of
                                                                        true -> case ((Alen =:= 4) andalso
                                                                            al_truthy(xav_reg_ok_p(al_nth(1, Ins))) andalso
                                                                            al_truthy(xav_i32_ok_p(al_nth(2, Ins))) andalso
                                                                            al_truthy(xav_reg_ok_p(al_nth(3, Ins)))) of
                                                                            true -> nil;
                                                                            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid movdqu-mx operand in op 151")
                                                                        end;
                                                                        false -> case ((Op =:= 152) orelse
                                                                            (Op =:= 153) orelse
                                                                            (Op =:= 154) orelse
                                                                            (Op =:= 156) orelse
                                                                            (Op =:= 158) orelse
                                                                            (Op =:= 159) orelse
                                                                            (Op =:= 160)) of
                                                                            true -> case ((Alen =:= 3) andalso
                                                                                al_truthy(xav_reg_ok_p(al_nth(1, Ins))) andalso
                                                                                al_truthy(xav_reg_ok_p(al_nth(2, Ins)))) of
                                                                                true -> nil;
                                                                                false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid SSE/SHA-NI reg-reg operand in op " ++ al_str(Op))
                                                                            end;
                                                                            false -> case ((Op =:= 155) orelse (Op =:= 157)) of
                                                                                true -> case ((Alen =:= 4) andalso
                                                                                    al_truthy(xav_reg_ok_p(al_nth(1, Ins))) andalso
                                                                                    al_truthy(xav_reg_ok_p(al_nth(2, Ins))) andalso
                                                                                    is_number(al_nth(3, Ins)) andalso
                                                                                    (al_nth(3, Ins) >= 0) andalso
                                                                                    (al_nth(3, Ins) =< 255)) of
                                                                                    true -> nil;
                                                                                    false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid SSE/SSSE3 xxi imm8 operand in op " ++ al_str(Op))
                                                                                end;
                                                                                false -> case ((Op =:= 161) orelse (Op =:= 162)) of
                                                                                    true -> case ((Alen =:= 4) andalso
                                                                                        al_truthy(xav_reg_ok_p(al_nth(1, Ins))) andalso
                                                                                        al_truthy(xav_reg_ok_p(al_nth(2, Ins))) andalso
                                                                                        al_truthy(xav_reg_ok_p(al_nth(3, Ins)))) of
                                                                                        true -> nil;
                                                                                        false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid scalar FMA operands")
                                                                                    end;
                                                                                    false -> case (Op =:= 163) of
                                                                                        true -> case ((Alen =:= 3) andalso
                                                                                            al_truthy(xav_reg_ok_p(al_nth(1, Ins))) andalso
                                                                                            al_truthy(xav_reg_ok_p(al_nth(2, Ins)))) of
                                                                                            true -> nil;
                                                                                            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid xor-rr32 operands")
                                                                                        end;
                                                                                        false -> xav_check_inst_bounds(Ins, FnName, Idx, LocalLbls, FnEntries)
                                                                                    end
                                                                                end
                                                                            end
                                                                        end
                                                                    end
                                                                end
                                                            end
                                                        end
                                                    end
                                                end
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

%% Validate register indices, immediates, and jump/call targets for every lowered x86-64 MIR instruction in a function.
% -spec xav_amir_check_bounds_loop(list(), integer(), string(), xai_str_set(), xai_str_set()) -> any().
xav_amir_check_bounds_loop(Insts, Idx, FnName, LocalLbls, FnEntries) ->
    case (Insts =:= nil orelse Insts =:= []) of
        true -> nil;
        false ->
            E = xav_amir_check_inst_bounds(al_car(Insts), FnName, Idx, LocalLbls, FnEntries),
            case (not (E =:= nil orelse E =:= [])) of
                true -> E;
                false -> xav_amir_check_bounds_loop(al_cdr(Insts), al_wrap((Idx + 1)), FnName, LocalLbls, FnEntries)
            end
    end.

%% RW masks extending xav-inst-rw-masks for R5 opcodes 140..150
xav_amir_rw_masks(Ins) ->
    Op = al_car(Ins),
    case Op of
        140 -> {values, 0, xav_bit(al_nth(2, Ins)), 0, 0};
        141 -> B = xav_bit(al_nth(1, Ins)),
        {values, B, B, 0, 0};
        142 -> {values, xav_bit(al_nth(1, Ins)), 0, 0, 0};
        143 -> {values, xav_bit(al_nth(2, Ins)), xav_bit(al_nth(1, Ins)), 0, 0};
        144 -> {values, (xav_bit(al_nth(1, Ins)) bor xav_bit(al_nth(3, Ins))), 0, 0, 0};
        145 -> {values, xav_bit(al_nth(3, Ins)), xav_bit(al_nth(2, Ins)), 0, 0};
        148 -> {values, (xav_bit(al_nth(2, Ins)) bor xav_bit(al_nth(3, Ins))), xav_bit(al_nth(1, Ins)), 0, 0};
        150 -> {values, 0, 0, 0, 0};
        _ -> xav_inst_rw_masks(Ins)
    end.

%% Memory access classification extending xav-mem-access-info for R5 opcodes 142..144
xav_amir_mem_info(Ins) ->
    Op = al_car(Ins),
    case Op of
        142 -> {values, 3, al_nth(1, Ins), al_nth(2, Ins), 8};
        143 -> {values, 1, al_nth(2, Ins), al_nth(3, Ins), 2};
        144 -> {values, 4, al_nth(1, Ins), al_nth(2, Ins), 2};
        _ -> xav_mem_access_info(Ins)
    end.

%% AIR MIR abstract state (10-element list):
%%   0: rsp           (int <= 0, multiple of 8)
%%   1: nslots        (int >= 0 from prologue push-i)
%%   2: flags         (bit 0=framed, 1=has-pushi, 2=rbp-saved, 3=rbx-saved, 4=r14-saved, 5=r15-saved,
%%                     6=rbx-dirty, 7=r14-dirty, 8=r15-dirty, 9=in-gc-pro, 10=running-count frame: prologue
%%                     header below meta-ngc, count stores (142 rbp -8 c) before safepoints, see xa-be-x64-gcd;
%%                     11=r9-catch-ptr: r9 holds a checked non-null catch-frame pointer from gs:[208];
%%                     12=mv-marker-ok: gs:[224]==rsp proven; 13=r11-mv-cnt: r11==gs:[216] while bit 12 set;
%%                     14=mv-regs-clean: rdx/rcx/r8 untouched since user call or catch-handler entry)
%%   3: alloc-mask    (16-bit mask of GPRs holding fresh heap ptrs from r12/rt_alloc or r12+8k)
%%   4: r12-bump      (16-bit mask of GPRs holding r12+8k / alloc+8k)
%%   5: vk            (32-bit packed value-kind: 0=uninit, 1=tagged, 2=raw, 3=any)
%%   6: raw-slots     (HAMT map of rbp-off -> t|'nfx for raw/uninit or non-fixnum stack slots)
%%   7: saved-offs    (HAMT map of reg-id -> rbp-off where callee-saved reg was saved)
%%   8: aux           (48-bit packed provenance masks: bits 0..15 = hdr-mask, bits 16..31 = fx-mask, bits 32..47 = untag-mask)
%%   9: nfx           (16-bit mask of GPRs holding known non-fixnum tagged values: nil=7, pointers, symbols)
% -spec xav_amir_mk_st(integer(), integer(), integer(), integer(), integer(), integer(), xai_rslots_map(), xai_int_int_map(), integer(), integer()) -> list().
xav_amir_mk_st(Rsp, Nslots, Flags, Amask, R12b, Vk, Rslots, Soffs, Aux, Nfx) ->
    [Rsp, Nslots, Flags, Amask, R12b, Vk, Rslots, Soffs, Aux, Nfx].

%% Construct the initial AIR MIR abstract state at function entry: `rsp=0`, `r12` marked alloc-pointer, `rsp`/`rbp`/`r12`/`r13` raw (`2`) and all other GPRs tagged (`1`), and empty raw/saved slot maps.
% -spec xav_amir_entry_st() -> list().
xav_amir_entry_st() ->
    xav_amir_mk_st(0, 0, 0, 4096, 0, 1515543125, #{}, #{}, 0, 0).

%% Test whether register `r` is marked as holding a loaded heap-object header word in packed provenance mask `aux`.
% -spec xav_amir_hdr_has_p(integer(), integer()) -> boolean().
xav_amir_hdr_has_p(Aux, R) ->
    (not ((Aux band xav_bit(R)) =:= 0)).

%% Test whether register `r` is proven to hold a fixnum (low 3 bits zero) in packed provenance mask `aux`.
% -spec xav_amir_fx_has_p(integer(), integer()) -> boolean().
xav_amir_fx_has_p(Aux, R) ->
    (not (((Aux bsr 16) band xav_bit(R)) =:= 0)).

%% Test whether register `r` holds a proven untagged heap-object header pointer (`obj - 5|-2|-1`) in packed provenance mask `aux`.
% -spec xav_amir_untag_has_p(integer(), integer()) -> boolean().
xav_amir_untag_has_p(Aux, R) ->
    (not (((Aux bsr 32) band xav_bit(R)) =:= 0)).

%% Pack 16-bit header-word (`hdr`), proven-fixnum (`fx`), and untagged header-pointer (`untag`) masks into one 48-bit `aux` word.
% -spec xav_amir_pack_aux(integer(), integer(), integer()) -> integer().
xav_amir_pack_aux(Hdr, Fx, Untag) ->
    ((Hdr band 65535) bor (al_wrap(((Fx band 65535) bsl 16)) bor al_wrap(((Untag band 65535) bsl 32)))).

%% Check whether register `r` is a valid tagged heap-object pointer base for header untagging (excluding stack, nursery, raw, uninit, and proven-fixnum regs).
% -spec xav_amir_tag_ptr_base_p(integer(), integer(), integer(), integer()) -> boolean().
xav_amir_tag_ptr_base_p(R, Vk, Amask, Aux) ->
    K = xav_vk_get(Vk, R),
    ((not (R =:= 4)) andalso
        (not (R =:= 5)) andalso
        (not (R =:= 12)) andalso
        (not (R =:= 13)) andalso
        ((Amask band xav_bit(R)) =:= 0) andalso
        ((K =:= 1) orelse (K =:= 3)) andalso
        (not al_truthy(xav_amir_fx_has_p(Aux, R)))).

%% Update packed header-word (`hdr`), proven-fixnum (`fx`), and untagged header-pointer (`untag`) register provenance masks across one MIR instruction to soundly allow fixnum math while blocking tag laundering.
% -spec xav_amir_step_aux(list(), any(), integer(), integer(), integer(), integer(), integer()) -> integer().
xav_amir_step_aux(Ins, PrevIns, PrevAux, Aux, Vk, Amask, Wmask) ->
    Op = al_car(Ins),
    Notw = ((Wmask bxor 65535) band 65535),
    H0 = (Aux band Notw),
    Fx0 = ((Aux bsr 16) band Notw),
    U0 = ((Aux bsr 32) band Notw),
    H1 = case ((Op =:= 2) andalso
        ((al_nth(3, Ins) =:= -5) orelse (al_nth(3, Ins) =:= -2) orelse (al_nth(3, Ins) =:= -1)) andalso
        al_truthy(xav_amir_tag_ptr_base_p(al_nth(2, Ins), Vk, Amask, Aux))) of
        true -> (H0 bor xav_bit(al_nth(1, Ins)));
        false -> case ((Op =:= 2) andalso
            (al_nth(3, Ins) =:= 0) andalso
            al_truthy(xav_amir_untag_has_p(Aux, al_nth(2, Ins)))) of
            true -> (H0 bor xav_bit(al_nth(1, Ins)));
            false -> case ((Op =:= 1) andalso al_truthy(xav_amir_hdr_has_p(Aux, al_nth(2, Ins)))) of
                true -> (H0 bor xav_bit(al_nth(1, Ins)));
                false -> H0
            end
        end
    end,
    U1 = case ((Op =:= 11) andalso
        ((al_nth(2, Ins) =:= -5) orelse (al_nth(2, Ins) =:= -2) orelse (al_nth(2, Ins) =:= -1)) andalso
        al_truthy(xav_amir_tag_ptr_base_p(al_nth(1, Ins), Vk, Amask, Aux))) of
        true -> (U0 bor xav_bit(al_nth(1, Ins)));
        false -> case ((Op =:= 12) andalso
            ((al_nth(2, Ins) =:= 5) orelse (al_nth(2, Ins) =:= 2) orelse (al_nth(2, Ins) =:= 1)) andalso
            al_truthy(xav_amir_tag_ptr_base_p(al_nth(1, Ins), Vk, Amask, Aux))) of
            true -> (U0 bor xav_bit(al_nth(1, Ins)));
            false -> case ((Op =:= 14) andalso
                ((al_nth(3, Ins) =:= -5) orelse (al_nth(3, Ins) =:= -2) orelse (al_nth(3, Ins) =:= -1)) andalso
                al_truthy(xav_amir_tag_ptr_base_p(al_nth(2, Ins), Vk, Amask, Aux))) of
                true -> (U0 bor xav_bit(al_nth(1, Ins)));
                false -> case ((Op =:= 1) andalso al_truthy(xav_amir_untag_has_p(Aux, al_nth(2, Ins)))) of
                    true -> (U0 bor xav_bit(al_nth(1, Ins)));
                    false -> U0
                end
            end
        end
    end,
    Fx1 = case ((Op =:= 34) andalso (al_nth(2, Ins) =:= 3)) of
        true -> (Fx0 bor xav_bit(al_nth(1, Ins)));
        false -> case ((Op =:= 4) andalso (al_mod(al_nth(2, Ins), 8) =:= 0)) of
            true -> (Fx0 bor xav_bit(al_nth(1, Ins)));
            false -> case ((Op =:= 31) andalso ((al_nth(2, Ins) band 7) =:= 0)) of
                true -> (Fx0 bor xav_bit(al_nth(1, Ins)));
                false -> case (((Op =:= 24) orelse (Op =:= 27) orelse (Op =:= 163)) andalso
                    (al_nth(1, Ins) =:= al_nth(2, Ins))) of
                    true -> (Fx0 bor xav_bit(al_nth(1, Ins)));
                    false -> case ((Op =:= 77) andalso (al_nth(3, Ins) =:= 8)) of
                        true -> (Fx0 bor xav_bit(al_nth(1, Ins)));
                        false -> case ((Op =:= 1) andalso al_truthy(xav_amir_fx_has_p(Aux, al_nth(2, Ins)))) of
                            true -> (Fx0 bor xav_bit(al_nth(1, Ins)));
                            false -> case ((Op =:= 37) andalso
                                (al_truthy(xav_amir_fx_has_p(Aux, al_nth(1, Ins))) orelse
                                    al_truthy(xav_amir_fx_has_p(Aux, al_nth(2, Ins))))) of
                                true -> (Fx0 bor xav_bit(al_nth(1, Ins)));
                                false -> case ((Op =:= 12) andalso
                                    (al_nth(2, Ins) =:= 8) andalso
                                    (not (PrevIns =:= nil orelse PrevIns =:= [])) andalso
                                    (al_car(PrevIns) =:= 35) andalso
                                    (al_nth(1, PrevIns) =:= al_nth(1, Ins)) andalso
                                    (al_nth(2, PrevIns) =:= 8) andalso
                                    al_truthy(xav_amir_hdr_has_p(PrevAux, al_nth(1, Ins)))) of
                                    true -> (Fx0 bor xav_bit(al_nth(1, Ins)));
                                    false -> case ((Op =:= 14) andalso
                                        (al_nth(3, Ins) =:= -8) andalso
                                        (not (PrevIns =:= nil orelse PrevIns =:= [])) andalso
                                        (al_car(PrevIns) =:= 35) andalso
                                        (al_nth(1, PrevIns) =:= al_nth(2, Ins)) andalso
                                        (al_nth(2, PrevIns) =:= 8) andalso
                                        al_truthy(xav_amir_hdr_has_p(PrevAux, al_nth(2, Ins)))) of
                                        true -> (Fx0 bor xav_bit(al_nth(1, Ins)));
                                        false -> Fx0
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end,
    xav_amir_pack_aux(H1, Fx1, U1).

%% Map a callee-saved root register (`rbx`=3, `r14`=14, `r15`=15) to its saved-status bit in the MIR abstract state flags.
% -spec xav_amir_cs_saved_bit(integer()) -> integer().
xav_amir_cs_saved_bit(R) ->
    case R of
        3 -> 8;
        14 -> 16;
        15 -> 32;
        _ -> 0
    end.

%% Map a callee-saved root register (`rbx`=3, `r14`=14, `r15`=15) to its dirty-status bit in the MIR abstract state flags.
% -spec xav_amir_cs_dirty_bit(integer()) -> integer().
xav_amir_cs_dirty_bit(R) ->
    case R of
        3 -> 64;
        14 -> 128;
        15 -> 256;
        _ -> 0
    end.

%% AIR GC-slot range: [-8*(nslots+1) .. -16] (slots 0..nslots-1; saved roots occupy first k slots!)
% -spec xav_amir_is_gc_slot_p(boolean(), boolean(), integer(), integer()) -> boolean().
xav_amir_is_gc_slot_p(Framed, HasPushi, Nslots, Off) ->
    case al_truthy(Framed) of
        true ->
            case al_truthy(HasPushi) of
                true ->
                    ((Nslots > 0) andalso (Off =< -16) andalso (Off >= al_wrap((-8 * al_wrap((Nslots + 1))))));
                false -> nil
            end;
        false -> nil
    end.

%% Taint every 8-byte aligned GC root slot overlapping `[lo, hi)` within `[gc-lo, -8)` as holding raw/unrooted data.
% -spec xav_amir_taint_gc_range(integer(), integer(), integer(), xai_rslots_map()) -> xai_rslots_map().
xav_amir_taint_gc_range(Lo, Hi, GcLo, Rslots) ->
    Alo = case (Lo > GcLo) of
        true -> Lo;
        false -> GcLo
    end,
    Ahi = case (Hi < -8) of
        true -> Hi;
        false -> -8
    end,
    case (Alo >= Ahi) of
        true -> Rslots;
        false -> xav_taint_gc_loop(xav_align_down_8(Alo), xav_align_down_8(al_wrap((Ahi - 1))), Rslots)
    end.

%% Clamp an AIR stack store span [lo, hi) to [min(gc-lo, -408), -8) and apply coverage-aware raw tainting.
% -spec xav_amir_taint_store_range(integer(), integer(), integer(), xai_rslots_map()) -> xai_rslots_map().
xav_amir_taint_store_range(Lo, Hi, GcLo, Rslots) ->
    Minlo = case (GcLo < -408) of
        true -> GcLo;
        false -> -408
    end,
    Alo = case (Lo > Minlo) of
        true -> Lo;
        false -> Minlo
    end,
    Ahi = case (Hi < -8) of
        true -> Hi;
        false -> -8
    end,
    case (Alo >= Ahi) of
        true -> Rslots;
        false -> xav_taint_store_loop(xav_align_down_8(Alo), xav_align_down_8(al_wrap((Ahi - 1))), Lo, Hi, Rslots)
    end.

%% Check whether any tainted stack offset in `ks` falls inside the active GC root-slot range.
% -spec xav_amir_rslots_has_gc_loop(xai_int_list(), xai_rslots_map(), boolean(), boolean(), integer()) -> boolean().
xav_amir_rslots_has_gc_loop(Ks, Rslots, Framed, HasPushi, Nslots) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> nil;
        false -> case ((not (maps:get(al_car(Ks), Rslots, nil) =:= nfx)) andalso
            al_truthy(xav_amir_is_gc_slot_p(Framed, HasPushi, Nslots, al_car(Ks)))) of
            true -> true;
            false -> xav_amir_rslots_has_gc_loop(al_cdr(Ks), Rslots, Framed, HasPushi, Nslots)
        end
    end.

%% Fast-path check for whether any active GC root slot is currently tainted with raw/uninitialized data at a safepoint.
% -spec xav_amir_rslots_has_gc_p(xai_rslots_map(), boolean(), boolean(), integer()) -> boolean().
xav_amir_rslots_has_gc_p(Rslots, Framed, HasPushi, Nslots) ->
    case ((not al_truthy(Framed)) orelse
        (not al_truthy(HasPushi)) orelse
        (Nslots =< 0) orelse
        (al_len(Rslots) =:= 0)) of
        true -> nil;
        false -> xav_amir_rslots_has_gc_loop(maps:keys(Rslots), Rslots, Framed, HasPushi, Nslots)
    end.

%% Check whether a stack write spanning `[lo, hi)` overlaps any 8-byte slot holding a saved callee-saved register.
% -spec xav_amir_soffs_overlap_p(xai_int_list(), xai_int_int_map(), integer(), integer()) -> boolean().
xav_amir_soffs_overlap_p(Ks, Soffs, Lo, Hi) ->
    xav_list_any_p(
        fun(K) -> Off = maps:get(K, Soffs, nil),
            ((Lo < al_wrap((Off + 8))) andalso (Hi > Off)) end,
        Ks
    ).

%% True if any saved callee-saved slot [rbp+off..off+8) lies below nrsp (i.e. off < nrsp + 8).
% -spec xav_amir_soffs_popped_p(xai_int_list(), xai_int_int_map(), integer()) -> boolean().
xav_amir_soffs_popped_p(Ks, Soffs, NrspRbp) ->
    xav_list_any_p(fun(K) -> (maps:get(K, Soffs, nil) < NrspRbp) end, Ks).

%% Compare every key in `ks` for identical saved-register stack offsets across two `soffs` maps.
% -spec xav_amir_soffs_eq_loop(xai_int_list(), xai_int_int_map(), xai_int_int_map()) -> boolean().
xav_amir_soffs_eq_loop(Ks, A, B) ->
    xav_list_all_p(
        fun(K) -> (maps:is_key(K, B) andalso (maps:get(K, A, nil) =:= maps:get(K, B, nil))) end,
        Ks
    ).

%% Return true when two callee-saved register offset maps have identical entries.
% -spec xav_amir_soffs_eq_p(xai_int_int_map(), xai_int_int_map()) -> boolean().
xav_amir_soffs_eq_p(A, B) ->
    case (al_len(A) =:= al_len(B)) of
        true ->
            xav_amir_soffs_eq_loop(maps:keys(A), A, B);
        false -> nil
    end.

%% Check structural equality of two 9-field AIR MIR abstract states to detect worklist fixed-point convergence.
% -spec xav_amir_st_eq_p(list(), list()) -> boolean().
xav_amir_st_eq_p(S1, S2) ->
    case (al_nth(0, S1) =:= al_nth(0, S2)) of
        true ->
            case (al_nth(1, S1) =:= al_nth(1, S2)) of
                true ->
                    case (al_nth(2, S1) =:= al_nth(2, S2)) of
                        true ->
                            case (al_nth(3, S1) =:= al_nth(3, S2)) of
                                true ->
                                    case (al_nth(4, S1) =:= al_nth(4, S2)) of
                                        true ->
                                            case (al_nth(5, S1) =:= al_nth(5, S2)) of
                                                true ->
                                                    case (al_nth(8, S1) =:= al_nth(8, S2)) of
                                                        true ->
                                                            case (al_nth(9, S1) =:= al_nth(9, S2)) of
                                                                true ->
                                                                    case (al_nth(6, S1) =:= al_nth(6, S2)) of
                                                                        true ->
                                                                            xav_amir_soffs_eq_p(al_nth(7, S1), al_nth(7, S2));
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

%% Merge AIR MIR states at CFG join: rsp, framed(1), has-pushi(2), rbp-saved(4), saved-cs(56), nslots MUST match!
% -spec xav_amir_st_merge(list(), list(), string(), integer()) -> any().
xav_amir_st_merge(Old, New, FnName, Blk) ->
    Rsp1 = al_nth(0, Old),
    Rsp2 = al_nth(0, New),
    Ns1 = al_nth(1, Old),
    Ns2 = al_nth(1, New),
    Fl1 = al_nth(2, Old),
    Fl2 = al_nth(2, New),
    case (not (Rsp1 =:= Rsp2)) of
        true -> {values, nil, (FnName ++ " blk#" ++ al_str(Blk) ++ ": MIR stack depth mismatch at merge (" ++ al_str(Rsp1) ++ " vs " ++ al_str(Rsp2) ++ ")")};
        false -> case (not ((Fl1 band 1087) =:= (Fl2 band 1087))) of
            true -> {values, nil, (FnName ++ " blk#" ++ al_str(Blk) ++ ": MIR frame state mismatch at merge (" ++ al_str((Fl1 band 1087)) ++ " vs " ++ al_str((Fl2 band 1087)) ++ ")")};
            false -> case (al_truthy(xav_flag_p(Fl1, 2)) andalso
                (not (Ns1 =:= Ns2)) andalso
                (not al_truthy(xav_flag_p(Fl1, 1024)))) of
                true -> {values, nil, (FnName ++ " blk#" ++ al_str(Blk) ++ ": MIR nslots mismatch at merge (" ++ al_str(Ns1) ++ " vs " ++ al_str(Ns2) ++ ")")};
                false -> case (not al_truthy(xav_amir_soffs_eq_p(al_nth(7, Old), al_nth(7, New)))) of
                    true -> {values, nil, (FnName ++ " blk#" ++ al_str(Blk) ++ ": MIR saved-root slot offsets mismatch at merge")};
                    false -> StructFl = (Fl1 band 1087),
                    DirtyFl = ((Fl1 bor Fl2) band 448),
                    ProFl = ((Fl1 band Fl2) band 31232),
                    Mfl = ((StructFl bor (DirtyFl bor ProFl)) bor al_wrap((case (xav_hi(Fl1) > xav_hi(Fl2)) of
    true -> xav_hi(Fl1);
    false -> xav_hi(Fl2)
end bsl 16))),
                    {values, true, xav_amir_mk_st(
    Rsp1,
    case (Ns2 < Ns1) of
        true -> Ns2;
        false -> Ns1
    end,
    Mfl,
    (al_nth(3, Old) band al_nth(3, New)),
    (al_nth(4, Old) band al_nth(4, New)),
    xav_vk_join(al_nth(5, Old), al_nth(5, New)),
    xav_rslots_merge(al_nth(6, Old), al_nth(6, New)),
    al_nth(7, Old),
    (al_nth(8, Old) band al_nth(8, New)),
    (al_nth(9, Old) bor al_nth(9, New))
)}
                end
            end
        end
    end.

%% Running-count AIR frames (xa-be-x64-gcd, flag bit 1024): mark the slots of rbp-offset range [lo, hi) below the
%% active GC window (slots start at -16) and no deeper than -408 as 'uninit, freshly reserved or left unscanned across
%% a GC-capable call; with KEEP-RAW, slots known raw stay raw.
xav_amir_uninit_below_window(Lo, Hi, Nslots, Rslots, KeepRaw) ->
    Top = case (Nslots > 0) of
        true -> al_wrap((-8 * al_wrap((Nslots + 1))));
        false -> -8
    end,
    H = case (Hi < Top) of
        true -> Hi;
        false -> Top
    end,
    L = case (Lo > -408) of
        true -> Lo;
        false -> -408
    end,
    case (L >= H) of
        true -> Rslots;
        false ->
            xav_uninit_range_loop(
                xav_align_down_8(al_wrap((H - 1))),
                (al_wrap((L + 7)) band -8),
                Rslots,
                KeepRaw
            )
    end.

%% True when the rbp-offset byte range [lo, lo+w) overlaps a GC slot of an n-slot AIR frame (slot i at -16-8i)
%% marked 'uninit: never written since reserved, or left unscanned across a GC-capable call.
xav_amir_uninit_gc_read_p(Rslots, Lo, W, N) ->
    S = xav_align_down_8(Lo),
    case (S >= al_wrap((Lo + W))) of
        true -> nil;
        false -> case ((S =< -16) andalso
            (S >= al_wrap((-8 * al_wrap((N + 1))))) andalso
            (maps:get(S, Rslots, nil) =:= uninit)) of
            true -> true;
            false -> xav_amir_uninit_gc_read_p(
                Rslots,
                al_wrap((S + 8)),
                al_wrap((W - al_wrap((al_wrap((S + 8)) - Lo)))),
                N
            )
        end
    end.

%% AIR GC-root window check at a GC call: a raw-tagged slot below HI (scanned on some path) or an 'uninit slot below
%% LO (scanned on every path) holds a value the GC must not see.
xav_amir_rslots_bad_loop(Ks, Rslots, Framed, HasPushi, Lo, Hi) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> nil;
        false -> case al_truthy(begin
            V = maps:get(al_car(Ks), Rslots, nil),
            case (V =:= nfx) of
                true -> nil;
                false -> case (V =:= uninit) of
                    true -> xav_amir_is_gc_slot_p(Framed, HasPushi, Lo, al_car(Ks));
                    false -> xav_amir_is_gc_slot_p(Framed, HasPushi, Hi, al_car(Ks))
                end
            end
        end) of
            true -> true;
            false -> xav_amir_rslots_bad_loop(al_cdr(Ks), Rslots, Framed, HasPushi, Lo, Hi)
        end
    end.

%% True when an AIR GC call would scan a bad slot (see xav-amir-rslots-bad-loop); HI below LO counts as LO.
xav_amir_rslots_bad_p(Rslots, Framed, HasPushi, Lo, Hi) ->
    H = case (Hi > Lo) of
        true -> Hi;
        false -> Lo
    end,
    case ((not al_truthy(Framed)) orelse
        (not al_truthy(HasPushi)) orelse
        (H =< 0) orelse
        (al_len(Rslots) =:= 0)) of
        true -> nil;
        false -> xav_amir_rslots_bad_loop(maps:keys(Rslots), Rslots, Framed, HasPushi, Lo, H)
    end.

%% AIR running GC slot count store (142 rbp -8 c): only in a running-count frame body (bit 1024, prologue done), never
%% below its saved callee roots, within the allocated stack, and never covering a raw/uninit slot (all slots below the
%% new count must hold GC-safe values).
xav_amir_count_store(Ins, St, FnName, Idx) ->
    C = al_nth(3, Ins),
    Rsp = al_nth(0, St),
    Flags = al_nth(2, St),
    Soffs = al_nth(7, St),
    Framed = xav_flag_p(Flags, 1),
    HasPushi = xav_flag_p(Flags, 2),
    case (not (al_truthy(Framed) andalso
        al_truthy(HasPushi) andalso
        al_truthy(xav_flag_p(Flags, 1024)) andalso
        (not al_truthy(xav_flag_p(Flags, 512))))) of
        true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": GC slot count store outside a running-count frame body")};
        false -> case (C < al_len(Soffs)) of
            true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": GC slot count " ++ al_str(C) ++ " below the saved callee roots")};
            false -> case (C > 50) of
                true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": GC slot count " ++ al_str(C) ++ " above the running-count limit 50")};
                false -> case (Rsp > al_wrap((-8 * al_wrap((C + 2))))) of
                    true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": GC slot count " ++ al_str(C) ++ " exceeds allocated stack rsp=" ++ al_str(Rsp))};
                    false -> case al_truthy(xav_amir_rslots_has_gc_p(al_nth(6, St), Framed, HasPushi, C)) of
                        true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": GC slot count " ++ al_str(C) ++ " covers a raw/uninit slot")};
                        false -> {values, true, xav_amir_mk_st(
    Rsp,
    C,
    xav_hi_set(Flags, C),
    al_nth(3, St),
    al_nth(4, St),
    al_nth(5, St),
    al_nth(6, St),
    Soffs,
    al_nth(8, St),
    al_nth(9, St)
), nil}
                    end
                end
            end
        end
    end.

%% Update value-kind, raw-slots & nfx for AIR MIR non-call instructions (handles R5 140..150 & l.tag add-ri on alloc-ptr!)
% -spec xav_amir_update_vkind(list(), any(), integer(), integer(), integer(), integer(), boolean(), boolean(), integer(), integer(), integer(), integer(), xai_rslots_map(), integer(), xai_str_set()) -> any().
xav_amir_update_vkind(Ins, PrevIns, PrevVk, PrevAux, PrevNfx, Rsp, Framed, HasPushi, Nslots, Amask, Aux, Vk, Rslots, Nfx, CodeLbls) ->
    Op = al_car(Ins),
    GcLo = al_wrap((-8 * al_wrap((Nslots + 1)))),
    case Op of
        140 -> D = al_nth(2, Ins),
        {values, xav_vk_set(Vk, D, 2), Rslots, xav_nfx_clr(Nfx, D)};
        AlCase_1 when AlCase_1 =:= 141; AlCase_1 =:= 143 -> D_1 = al_nth(1, Ins),
        {values, xav_vk_set(Vk, D_1, 2), Rslots, xav_nfx_clr(Nfx, D_1)};
        145 -> D_2 = al_nth(2, Ins),
        {values, xav_vk_set(Vk, D_2, 2), Rslots, xav_nfx_clr(Nfx, D_2)};
        142 -> Base = al_nth(1, Ins),
        Off = al_nth(2, Ins),
        Imm = al_nth(3, Ins),
        case (al_truthy(Framed) andalso ((Base =:= 5) orelse (Base =:= 4))) of
            true ->
                Roff = case (Base =:= 5) of
                    true -> Off;
                    false -> al_wrap((al_wrap((Rsp + 8)) + Off))
                end,
                case (((Roff band 7) =:= 0) andalso (Roff =< -16)) of
                    true -> case (Imm =:= 7) of
                        true -> {values, Vk, al_put(Rslots, Roff, nfx), Nfx};
                        false -> case (al_mod(Imm, 8) =:= 0) of
                            true -> {values, Vk, case maps:is_key(Roff, Rslots) of
    true -> maps:remove(Roff, Rslots);
    false -> Rslots
end, Nfx};
                            false -> {values, Vk, al_put(Rslots, Roff, true), Nfx}
                        end
                    end;
                    false -> {values, Vk, xav_amir_taint_store_range(Roff, al_wrap((Roff + 8)), GcLo, Rslots), Nfx}
                end;
            false -> {values, Vk, Rslots, Nfx}
        end;
        144 -> Base_1 = al_nth(1, Ins),
        Off_1 = al_nth(2, Ins),
        case (al_truthy(Framed) andalso ((Base_1 =:= 5) orelse (Base_1 =:= 4))) of
            true ->
                Roff_1 = case (Base_1 =:= 5) of
                    true -> Off_1;
                    false -> al_wrap((al_wrap((Rsp + 8)) + Off_1))
                end,
                {values, Vk, xav_amir_taint_store_range(Roff_1, al_wrap((Roff_1 + 2)), GcLo, Rslots), Nfx};
            false -> {values, Vk, Rslots, Nfx}
        end;
        148 -> Dst = al_nth(1, Ins),
        Base_2 = al_nth(2, Ins),
        Idx = al_nth(3, Ins),
        Disp = al_nth(5, Ins),
        Bk = xav_vk_get(Vk, Base_2),
        Ik = xav_vk_get(Vk, Idx),
        K = case ((Bk =:= 2) orelse
            (Ik =:= 2) orelse
            al_truthy(xav_nfx_p(Nfx, Base_2)) orelse
            al_truthy(xav_nfx_p(Nfx, Idx)) orelse
            (not ((Disp band 7) =:= 0))) of
            true -> 2;
            false -> case ((Bk =:= 1) andalso (Ik =:= 1)) of
                true -> 1;
                false -> 3
            end
        end,
        {values, xav_vk_set(Vk, Dst, K), Rslots, xav_nfx_clr(Nfx, Dst)};
        150 -> {values, Vk, Rslots, Nfx};
        12 -> Dst_1 = al_nth(1, Ins),
        Imm_1 = al_nth(2, Ins),
        case ((Imm_1 =:= 8) andalso
            (not (PrevIns =:= nil orelse PrevIns =:= [])) andalso
            (al_car(PrevIns) =:= 35) andalso
            (al_nth(1, PrevIns) =:= Dst_1) andalso
            (al_nth(2, PrevIns) =:= 8) andalso
            al_truthy(xav_amir_hdr_has_p(PrevAux, Dst_1))) of
            true -> {values, xav_vk_set(Vk, Dst_1, 1), Rslots, xav_nfx_clr(Nfx, Dst_1)};
            false -> xav_update_vkind(Ins, PrevIns, PrevVk, PrevNfx, Rsp, Framed, Nslots, Vk, Rslots, nil, Nfx, CodeLbls)
        end;
        37 -> D_3 = al_nth(1, Ins),
        S = al_nth(2, Ins),
        IsFxProd = case xav_amir_fx_has_p(Aux, D_3) of
            AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
            _ ->
                xav_amir_fx_has_p(Aux, S)
        end,
        case al_truthy(IsFxProd) of
            true -> {values, xav_vk_set(Vk, D_3, 1), Rslots, xav_nfx_clr(Nfx, D_3)};
            false -> xav_update_vkind(Ins, PrevIns, PrevVk, PrevNfx, Rsp, Framed, Nslots, Vk, Rslots, nil, Nfx, CodeLbls)
        end;
        11 -> Dst_2 = al_nth(1, Ins),
        Imm_2 = al_nth(2, Ins),
        case ((not ((Amask band xav_bit(Dst_2)) =:= 0)) andalso (Imm_2 >= 1) andalso (Imm_2 =< 6)) of
            true -> {values, xav_vk_set(Vk, Dst_2, 1), Rslots, xav_nfx_set(Nfx, Dst_2)};
            false -> xav_update_vkind(Ins, PrevIns, PrevVk, PrevNfx, Rsp, Framed, Nslots, Vk, Rslots, nil, Nfx, CodeLbls)
        end;
        14 -> Dst_3 = al_nth(1, Ins),
        Base_3 = al_nth(2, Ins),
        Disp_1 = al_nth(3, Ins),
        case ((not ((Amask band xav_bit(Base_3)) =:= 0)) andalso (not ((Disp_1 band 7) =:= 0))) of
            true -> {values, xav_vk_set(Vk, Dst_3, 1), Rslots, xav_nfx_set(Nfx, Dst_3)};
            false -> case ((Disp_1 =:= -8) andalso
                (not (PrevIns =:= nil orelse PrevIns =:= [])) andalso
                (al_car(PrevIns) =:= 35) andalso
                (al_nth(1, PrevIns) =:= Base_3) andalso
                (al_nth(2, PrevIns) =:= 8) andalso
                al_truthy(xav_amir_hdr_has_p(PrevAux, Base_3))) of
                true -> {values, xav_vk_set(Vk, Dst_3, 1), Rslots, xav_nfx_clr(Nfx, Dst_3)};
                false -> xav_update_vkind(Ins, PrevIns, PrevVk, PrevNfx, Rsp, Framed, Nslots, Vk, Rslots, nil, Nfx, CodeLbls)
            end
        end;
        2 -> Dst_4 = al_nth(1, Ins),
        Base_4 = al_nth(2, Ins),
        Off_2 = al_nth(3, Ins),
        case (al_truthy(Framed) andalso ((Base_4 =:= 5) orelse (Base_4 =:= 4))) of
            true ->
                Roff_2 = case (Base_4 =:= 5) of
                    true -> Off_2;
                    false -> al_wrap((al_wrap((Rsp + 8)) + Off_2))
                end,
                case (((Roff_2 band 7) =:= 0) andalso (Roff_2 =< -16)) of
                    true ->
                        Rtag = maps:get(Roff_2, Rslots, nil),
                        {values, xav_vk_set(
    Vk,
    Dst_4,
    case (Rtag =:= nfx) of
        true -> 1;
        false -> case (Rtag =:= uninit) of
            true -> 3;
            false -> case (not (Rtag =:= nil orelse Rtag =:= [])) of
                true -> 2;
                false -> case al_truthy(xav_amir_is_gc_slot_p(Framed, HasPushi, Nslots, Roff_2)) of
                    true -> 1;
                    false -> 3
                end
            end
        end
    end
), Rslots, xav_nfx_put(Nfx, Dst_4, (Rtag =:= nfx))};
                    false -> {values, xav_vk_set(Vk, Dst_4, 3), Rslots, xav_nfx_clr(Nfx, Dst_4)}
                end;
            false -> {values, xav_vk_set(Vk, Dst_4, 3), Rslots, xav_nfx_clr(Nfx, Dst_4)}
        end;
        3 -> Base_5 = al_nth(1, Ins),
        Off_3 = al_nth(2, Ins),
        Src = al_nth(3, Ins),
        case (al_truthy(Framed) andalso ((Base_5 =:= 5) orelse (Base_5 =:= 4))) of
            true ->
                Roff_3 = case (Base_5 =:= 5) of
                    true -> Off_3;
                    false -> al_wrap((al_wrap((Rsp + 8)) + Off_3))
                end,
                case (((Roff_3 band 7) =:= 0) andalso (Roff_3 =< -16)) of
                    true -> Sk = xav_vk_get(Vk, Src),
                    case ((Sk =:= 2) orelse (Sk =:= 0)) of
                        true -> {values, Vk, al_put(Rslots, Roff_3, true), Nfx};
                        false -> case al_truthy(xav_nfx_p(Nfx, Src)) of
                            true -> {values, Vk, al_put(Rslots, Roff_3, nfx), Nfx};
                            false -> {values, Vk, case maps:is_key(Roff_3, Rslots) of
    true -> maps:remove(Roff_3, Rslots);
    false -> Rslots
end, Nfx}
                        end
                    end;
                    false -> {values, Vk, xav_amir_taint_store_range(Roff_3, al_wrap((Roff_3 + 8)), GcLo, Rslots), Nfx}
                end;
            false -> {values, Vk, Rslots, Nfx}
        end;
        AlCase_2 when AlCase_2 =:= 39; AlCase_2 =:= 136 -> Base_6 = al_nth(1, Ins),
        Off_4 = al_nth(2, Ins),
        Width = case (Op =:= 136) of
            true -> 4;
            false -> 1
        end,
        case (al_truthy(Framed) andalso ((Base_6 =:= 5) orelse (Base_6 =:= 4))) of
            true ->
                Roff_4 = case (Base_6 =:= 5) of
                    true -> Off_4;
                    false -> al_wrap((al_wrap((Rsp + 8)) + Off_4))
                end,
                {values, Vk, xav_amir_taint_store_range(Roff_4, al_wrap((Roff_4 + Width)), GcLo, Rslots), Nfx};
            false -> {values, Vk, Rslots, Nfx}
        end;
        AlCase_3 when AlCase_3 =:= 72; AlCase_3 =:= 73; AlCase_3 =:= 74 -> Base_7 = al_nth(1, Ins),
        Off_5 = al_nth(2, Ins),
        D_4 = case (Op =:= 74) of
            true -> 0;
            false -> al_nth(3, Ins)
        end,
        Nrslots = case (al_truthy(Framed) andalso ((Base_7 =:= 5) orelse (Base_7 =:= 4))) of
            true ->
                Roff_5 = case (Base_7 =:= 5) of
                    true -> Off_5;
                    false -> al_wrap((al_wrap((Rsp + 8)) + Off_5))
                end,
                xav_amir_taint_store_range(Roff_5, al_wrap((Roff_5 + 8)), GcLo, Rslots);
            false -> Rslots
        end,
        {values, xav_vk_set(Vk, D_4, 3), Nrslots, xav_nfx_clr(Nfx, D_4)};
        AlCase_4 when AlCase_4 =:= 96; AlCase_4 =:= 98; AlCase_4 =:= 107; AlCase_4 =:= 115; AlCase_4 =:= 122; AlCase_4 =:= 128; AlCase_4 =:= 151 -> Base_8 = al_nth(1, Ins),
        Off_6 = al_nth(2, Ins),
        Width_1 = case Op of
            115 -> 4;
            96 -> 8;
            AlCase_5 when AlCase_5 =:= 98; AlCase_5 =:= 151 -> 16;
            _ -> 32
        end,
        case (al_truthy(Framed) andalso ((Base_8 =:= 5) orelse (Base_8 =:= 4))) of
            true ->
                Roff_6 = case (Base_8 =:= 5) of
                    true -> Off_6;
                    false -> al_wrap((al_wrap((Rsp + 8)) + Off_6))
                end,
                {values, Vk, xav_amir_taint_store_range(Roff_6, al_wrap((Roff_6 + Width_1)), GcLo, Rslots), Nfx};
            false -> {values, Vk, Rslots, Nfx}
        end;
        _ -> xav_update_vkind(Ins, PrevIns, PrevVk, PrevNfx, Rsp, Framed, Nslots, Vk, Rslots, nil, Nfx, CodeLbls)
    end.

%% Step one AIR MIR instruction; enforces CFG, stack balance, and R1-R4 invariants!
% -spec xav_amir_step_inst(list(), any(), integer(), integer(), integer(), list(), string(), integer(), any(), boolean(), xai_str_int_map(), list(), xai_str_set()) -> any().
xav_amir_step_inst(Ins, PrevIns, PrevVk, PrevAux, PrevNfx, St, FnName, Idx, MetaNgc, IsJtblLast, L2b, RtTbls, CodeLbls) ->
    Op = al_car(Ins),
    Rsp = al_nth(0, St),
    Nslots = al_nth(1, St),
    Flags = al_nth(2, St),
    Amask = al_nth(3, St),
    R12b = al_nth(4, St),
    Vk = al_nth(5, St),
    Rslots = al_nth(6, St),
    Soffs = al_nth(7, St),
    Aux = al_nth(8, St),
    Nfx = al_nth(9, St),
    Framed = xav_flag_p(Flags, 1),
    HasPushi = xav_flag_p(Flags, 2),
    RbpSaved = xav_flag_p(Flags, 4),
    InGcPro = xav_flag_p(Flags, 512),
    StrictNoalloc = al_nth(0, RtTbls),
    {values, _Rmask, Wmask, _Xrm, _Xwm} = xav_amir_rw_masks(Ins),
    {values, Mkind, Base, Disp, Width} = xav_amir_mem_info(Ins),
    IsWr = ((Mkind =:= 3) orelse (Mkind =:= 4) orelse (Mkind =:= 5)),
    IsFlt = (Mkind =:= 5),
    IsSibWr = (Mkind =:= 7),
    IsBd = ((Mkind >= 1) andalso (Mkind =< 5)),
    RbpOff = case (Base =:= 5) of
        true -> Disp;
        false -> al_wrap((al_wrap((Rsp + 8)) + Disp))
    end,
    RbpEnd = al_wrap((RbpOff + Width)),
    GcLo = al_wrap((-8 * al_wrap((Nslots + 1)))),
    Nhi = case (xav_hi(Flags) > Nslots) of
        true -> xav_hi(Flags);
        false -> Nslots
    end,
    GcHi = al_wrap((-8 * al_wrap((Nhi + 1)))),
    IsUncountedCsSave = case al_truthy(Framed) of
        true ->
            case al_truthy(HasPushi) of
                true ->
                    ((Nslots =:= 0) andalso
                        (Op =:= 3) andalso
                        (Base =:= 5) andalso
                        (not (xav_amir_cs_saved_bit(al_nth(3, Ins)) =:= 0)) andalso
                        (not al_truthy(xav_flag_p(Flags, xav_amir_cs_saved_bit(al_nth(3, Ins))))) andalso
                        (not al_truthy(xav_flag_p(Flags, xav_amir_cs_dirty_bit(al_nth(3, Ins))))));
                false -> nil
            end;
        false -> nil
    end,
    case ((Op =:= 142) andalso (al_nth(1, Ins) =:= 5) andalso (al_nth(2, Ins) =:= -8)) of
        true -> xav_amir_count_store(Ins, St, FnName, Idx);
        false -> case (al_truthy(xav_flag_p(Flags, 1024)) andalso
            al_truthy(Framed) andalso
            ((Mkind =:= 1) orelse (Mkind =:= 2)) andalso
            ((Base =:= 5) orelse (Base =:= 4)) andalso
            (MetaNgc > 0) andalso
            al_truthy(xav_amir_uninit_gc_read_p(Rslots, RbpOff, Width, MetaNgc))) of
            true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": read of a GC slot never written or left unscanned across a GC call")};
            false -> case (al_truthy(xav_flag_p(Flags, 1024)) andalso
                al_truthy(Framed) andalso
                (Op =:= 14) andalso
                (al_nth(2, Ins) =:= 5) andalso
                (MetaNgc > 0) andalso
                (al_nth(3, Ins) =< -16) andalso
                (al_nth(3, Ins) >= al_wrap((-8 * al_wrap((MetaNgc + 1))))) andalso
                (al_nth(3, Ins) < GcLo)) of
                true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": address of GC slot [rbp" ++ al_str(al_nth(3, Ins)) ++ "] escapes outside the counted window (nslots=" ++ al_str(Nslots) ++ ")")};
                false -> case (al_truthy(IsSibWr) andalso ((Base =:= 5) orelse (Base =:= 4))) of
                    true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden SIB store via " ++ xav_reg_name(Base))};
                    false -> case (al_truthy(IsBd) andalso (not al_truthy(Framed)) andalso (Base =:= 4) andalso (Disp < 0)) of
                        true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": unframed access [rsp+" ++ al_str(Disp) ++ "] below rsp")};
                        false -> case (al_truthy(IsBd) andalso
                            (not al_truthy(Framed)) andalso
                            al_truthy(IsWr) andalso
                            (Base =:= 4) andalso
                            al_truthy(case al_truthy(RbpSaved) of
                                true -> (al_wrap((al_wrap((Rsp + Disp)) + Width)) > -8);
                                false -> (al_wrap((al_wrap((Rsp + Disp)) + Width)) > 0)
                            end)) of
                            true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": unframed write overlaps saved rbp/caller frame")};
                            false -> case (al_truthy(IsBd) andalso (not al_truthy(Framed)) andalso al_truthy(IsWr) andalso (Base =:= 5)) of
                                true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": unframed write through caller [rbp+" ++ al_str(Disp) ++ "]")};
                                false -> case (al_truthy(IsBd) andalso
                                    al_truthy(Framed) andalso
                                    ((Base =:= 5) orelse (Base =:= 4)) andalso
                                    (RbpOff < al_wrap((Rsp + 8)))) of
                                    true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": frame access below current rsp")};
                                    false -> case (al_truthy(IsBd) andalso
                                        al_truthy(Framed) andalso
                                        al_truthy(IsWr) andalso
                                        ((Base =:= 5) orelse (Base =:= 4)) andalso
                                        (RbpEnd > -8)) of
                                        true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": R3/R4 write overlaps protected frame header/retaddr [rbp-8..+inf)")};
                                        false -> case (al_truthy(IsBd) andalso
                                            al_truthy(Framed) andalso
                                            al_truthy(IsWr) andalso
                                            ((Base =:= 5) orelse (Base =:= 4)) andalso
                                            (not al_truthy(IsUncountedCsSave)) andalso
                                            al_truthy(xav_amir_soffs_overlap_p(maps:keys(Soffs), Soffs, RbpOff, RbpEnd))) of
                                            true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": R3/R4 write overwrites saved callee-saved register slot")};
                                            false -> case (al_truthy(IsBd) andalso
                                                al_truthy(Framed) andalso
                                                al_truthy(HasPushi) andalso
                                                al_truthy(IsFlt) andalso
                                                ((Base =:= 5) orelse (Base =:= 4)) andalso
                                                (Nhi > 0) andalso
                                                (RbpOff < -8) andalso
                                                (RbpEnd > GcHi)) of
                                                true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": R2 violation: unboxed float/SIMD write overlaps GC-root slots")};
                                                false -> case (not ((Wmask band 8192) =:= 0)) of
                                                    true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden write to nursery limit reg r13")};
                                                    false -> case ((not ((Wmask band 4096) =:= 0)) andalso
                                                        (not (((Op =:= 11) andalso
                                                                (al_nth(1, Ins) =:= 12) andalso
                                                                (al_nth(2, Ins) > 0) andalso
                                                                ((al_nth(2, Ins) band 7) =:= 0)) orelse
                                                            ((Op =:= 14) andalso
                                                                (al_nth(1, Ins) =:= 12) andalso
                                                                (not ((Amask band xav_bit(al_nth(2, Ins))) =:= 0)) andalso
                                                                (al_nth(3, Ins) > 0) andalso
                                                                ((al_nth(3, Ins) band 7) =:= 0)) orelse
                                                            ((Op =:= 1) andalso
                                                                (al_nth(1, Ins) =:= 12) andalso
                                                                (not ((R12b band xav_bit(al_nth(2, Ins))) =:= 0)))))) of
                                                        true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": unauthorized write to nursery pointer r12")};
                                                        false -> case ((not ((Wmask band 32) =:= 0)) andalso
                                                            (not (((Op =:= 1) andalso
                                                                    (al_nth(1, Ins) =:= 5) andalso
                                                                    (al_nth(2, Ins) =:= 4) andalso
                                                                    (not al_truthy(Framed)) andalso
                                                                    (Rsp =:= -8) andalso
                                                                    al_truthy(RbpSaved)) orelse
                                                                ((Op =:= 19) andalso (al_nth(1, Ins) =:= 5) andalso al_truthy(RbpSaved) andalso (Rsp =:= -8))))) of
                                                            true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": unauthorized write to frame pointer rbp")};
                                                            false -> WCs = (Wmask band 49160),
                                                            SavedCsRegs = (case al_truthy(xav_flag_p(Flags, 8)) of
    true -> 8;
    false -> 0
end bor (case al_truthy(xav_flag_p(Flags, 16)) of
    true -> 16384;
    false -> 0
end bor case al_truthy(xav_flag_p(Flags, 32)) of
    true -> 32768;
    false -> 0
end)),
                                                            UnsavedW = (WCs band (SavedCsRegs bxor 65535)),
                                                            case (not (UnsavedW =:= 0)) of
                                                                true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": R3/R4 violation: write to unsaved callee-saved reg " ++ xav_reg_name(xav_first_bit_loop(UnsavedW, 0)))};
                                                                false ->
                                                                    IsRest3 = ((Op =:= 2) andalso
                                                                        (al_nth(1, Ins) =:= 3) andalso
                                                                        (al_nth(2, Ins) =:= 5) andalso
                                                                        maps:is_key(3, Soffs) andalso
                                                                        (al_nth(3, Ins) =:= maps:get(3, Soffs, nil))),
                                                                    IsRest14 = ((Op =:= 2) andalso
                                                                        (al_nth(1, Ins) =:= 14) andalso
                                                                        (al_nth(2, Ins) =:= 5) andalso
                                                                        maps:is_key(14, Soffs) andalso
                                                                        (al_nth(3, Ins) =:= maps:get(14, Soffs, nil))),
                                                                    IsRest15 = ((Op =:= 2) andalso
                                                                        (al_nth(1, Ins) =:= 15) andalso
                                                                        (al_nth(2, Ins) =:= 5) andalso
                                                                        maps:is_key(15, Soffs) andalso
                                                                        (al_nth(3, Ins) =:= maps:get(15, Soffs, nil))),
                                                                    F1 = case al_truthy(IsRest3) of
                                                                        true -> xav_flag_clr(Flags, 64);
                                                                        false -> case (not ((Wmask band 8) =:= 0)) of
                                                                            true -> xav_flag_set(Flags, 64);
                                                                            false -> Flags
                                                                        end
                                                                    end,
                                                                    F2 = case al_truthy(IsRest14) of
                                                                        true -> xav_flag_clr(F1, 128);
                                                                        false -> case (not ((Wmask band 16384) =:= 0)) of
                                                                            true -> xav_flag_set(F1, 128);
                                                                            false -> F1
                                                                        end
                                                                    end,
                                                                    F3 = case al_truthy(IsRest15) of
                                                                        true -> xav_flag_clr(F2, 256);
                                                                        false -> case (not ((Wmask band 32768) =:= 0)) of
                                                                            true -> xav_flag_set(F2, 256);
                                                                            false -> F2
                                                                        end
                                                                    end,
                                                                    F3b = case (not ((Wmask band 512) =:= 0)) of
                                                                        true -> xav_flag_clr(F3, 2048);
                                                                        false -> F3
                                                                    end,
                                                                    MvCmovP = xav_amir_mv_cmov_ok_p(
                                                                        PrevIns,
                                                                        Ins,
                                                                        case al_truthy(xav_flag_p(F3b, 4096)) of
                                                                            true ->
                                                                                case al_truthy(xav_flag_p(F3b, 8192)) of true -> xav_flag_p(F3b, 16384); false -> nil end;
                                                                            false -> nil
                                                                        end,
                                                                        Vk
                                                                    ),
                                                                    F3c = case ((Op =:= 18) orelse
                                                                        (Op =:= 19) orelse
                                                                        (Op =:= 20) orelse
                                                                        (not ((Wmask band 16) =:= 0)) orelse
                                                                        (((Op =:= 71) orelse (Op =:= 150)) andalso
                                                                            ((al_nth(1, Ins) =:= 224) orelse (al_nth(1, Ins) =:= 216)))) of
                                                                        true -> xav_flag_clr(F3b, 28672);
                                                                        false -> case ((Op =:= 70) andalso
                                                                            (al_nth(1, Ins) =:= 11) andalso
                                                                            (al_nth(2, Ins) =:= 216) andalso
                                                                            al_truthy(xav_flag_p(F3b, 4096))) of
                                                                            true -> xav_flag_set(F3b, 8192);
                                                                            false -> Fc0 = case (not ((Wmask band 2048) =:= 0)) of
                                                                                true -> xav_flag_clr(F3b, 8192);
                                                                                false -> F3b
                                                                            end,
                                                                            case ((not al_truthy(MvCmovP)) andalso (not ((Wmask band 262) =:= 0))) of
                                                                                true -> xav_flag_clr(Fc0, 16384);
                                                                                false -> Fc0
                                                                            end
                                                                        end
                                                                    end,
                                                                    F4 = case al_truthy(IsUncountedCsSave) of
                                                                        true -> xav_flag_set(F3c, xav_amir_cs_saved_bit(al_nth(3, Ins)));
                                                                        false -> F3c
                                                                    end,
                                                                    Soffs1 = case al_truthy(IsUncountedCsSave) of
                                                                        true -> al_put(Soffs, al_nth(3, Ins), Disp);
                                                                        false -> Soffs
                                                                    end,
                                                                    W12 = (not ((Wmask band 4096) =:= 0)),
                                                                    Notw = ((Wmask bxor 65535) band 65535),
                                                                    Am1 = begin
                                                                        A0 = ((Amask band Notw) bor 4096),
                                                                        case ((Op =:= 1) andalso (not ((Amask band xav_bit(al_nth(2, Ins))) =:= 0))) of
                                                                            true -> (A0 bor xav_bit(al_nth(1, Ins)));
                                                                            false -> case ((Op =:= 14) andalso
                                                                                (not ((Amask band xav_bit(al_nth(2, Ins))) =:= 0)) andalso
                                                                                (al_nth(3, Ins) >= 0) andalso
                                                                                ((al_nth(3, Ins) band 7) =:= 0)) of
                                                                                true -> (A0 bor xav_bit(al_nth(1, Ins)));
                                                                                false -> A0
                                                                            end
                                                                        end
                                                                    end,
                                                                    B1 = case al_truthy(W12) of
                                                                        true -> 0;
                                                                        false ->
                                                                            B0 = (R12b band Notw),
                                                                            case ((Op =:= 14) andalso
                                                                                (not ((Amask band xav_bit(al_nth(2, Ins))) =:= 0)) andalso
                                                                                (al_nth(3, Ins) > 0) andalso
                                                                                ((al_nth(3, Ins) band 7) =:= 0)) of
                                                                                true -> (B0 bor xav_bit(al_nth(1, Ins)));
                                                                                false -> case ((Op =:= 11) andalso
                                                                                    (al_nth(2, Ins) > 0) andalso
                                                                                    ((al_nth(2, Ins) band 7) =:= 0) andalso
                                                                                    ((not ((Amask band xav_bit(al_nth(1, Ins))) =:= 0)) orelse
                                                                                        (not ((R12b band xav_bit(al_nth(1, Ins))) =:= 0)))) of
                                                                                    true -> (B0 bor xav_bit(al_nth(1, Ins)));
                                                                                    false -> B0
                                                                                end
                                                                            end
                                                                    end,
                                                                    Aux1 = xav_amir_step_aux(Ins, PrevIns, PrevAux, Aux, Vk, Amask, Wmask),
                                                                    case (Op =:= 18) of
                                                                        true -> R = al_nth(1, Ins),
                                                                        Nrsp = al_wrap((Rsp - 8)),
                                                                        Poff = al_wrap((Nrsp + 8)),
                                                                        case ((R =:= 5) andalso (al_truthy(Framed) orelse (not (Rsp =:= 0)) orelse al_truthy(RbpSaved))) of
                                                                            true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": non-canonical push rbp")};
                                                                            false -> case (al_truthy(Framed) andalso (not al_truthy(HasPushi)) andalso (Rsp =:= -8)) of
                                                                                true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": R4 violation: framed prologue must start with push-i nslots")};
                                                                                false -> case (al_truthy(Framed) andalso
                                                                                    al_truthy(HasPushi) andalso
                                                                                    ((Poff > -16) orelse
                                                                                        al_truthy(xav_amir_soffs_overlap_p(maps:keys(Soffs1), Soffs1, Poff, al_wrap((Poff + 8)))))) of
                                                                                    true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": R3/R4 violation: push overwrites protected frame slot")};
                                                                                    false -> Csb = xav_amir_cs_saved_bit(R),
                                                                                    IsProSave = case al_truthy(Framed) of
                                                                                        true ->
                                                                                            case al_truthy(HasPushi) of
                                                                                                true ->
                                                                                                    case al_truthy(InGcPro) of
                                                                                                        true ->
                                                                                                            case (Nslots > 0) of
                                                                                                                true ->
                                                                                                                    case (not (Csb =:= 0)) of
                                                                                                                        true ->
                                                                                                                            case (not al_truthy(xav_flag_p(F4, Csb))) of
                                                                                                                                true ->
                                                                                                                                    xav_amir_is_gc_slot_p(Framed, HasPushi, Nslots, Poff);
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
                                                                                    Nfl = case ((R =:= 5) andalso
                                                                                        (not al_truthy(Framed)) andalso
                                                                                        (Rsp =:= 0) andalso
                                                                                        (not al_truthy(RbpSaved))) of
                                                                                        true -> xav_flag_set(F4, 4);
                                                                                        false -> case al_truthy(IsProSave) of
                                                                                            true -> xav_flag_set(F4, Csb);
                                                                                            false -> xav_flag_clr(F4, 512)
                                                                                        end
                                                                                    end,
                                                                                    Soffs2 = case al_truthy(IsProSave) of
                                                                                        true -> al_put(Soffs1, R, Poff);
                                                                                        false -> Soffs1
                                                                                    end,
                                                                                    Nrslots = case (al_truthy(Framed) andalso (not al_truthy(IsProSave)) andalso (Poff =< -16)) of
                                                                                        true ->
                                                                                            Rk = xav_vk_get(Vk, R),
                                                                                            case ((Rk =:= 2) orelse (Rk =:= 0)) of
                                                                                                true -> al_put(Rslots, Poff, true);
                                                                                                false -> case al_truthy(xav_nfx_p(Nfx, R)) of
                                                                                                    true -> al_put(Rslots, Poff, nfx);
                                                                                                    false -> case maps:is_key(Poff, Rslots) of
                                                                                                        true -> maps:remove(Poff, Rslots);
                                                                                                        false -> Rslots
                                                                                                    end
                                                                                                end
                                                                                            end;
                                                                                        false -> Rslots
                                                                                    end,
                                                                                    {values, true, xav_amir_mk_st(Nrsp, Nslots, Nfl, Am1, B1, Vk, Nrslots, Soffs2, Aux1, Nfx), nil}
                                                                                end
                                                                            end
                                                                        end;
                                                                        false -> case (Op =:= 20) of
                                                                            true -> Imm = al_nth(1, Ins),
                                                                            Nrsp_1 = al_wrap((Rsp - 8)),
                                                                            Poff_1 = al_wrap((Nrsp_1 + 8)),
                                                                            case (al_truthy(Framed) andalso (not al_truthy(HasPushi)) andalso (Rsp =:= -8)) of
                                                                                true -> case (Imm < 0) of
                                                                                    true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": negative prologue nslots " ++ al_str(Imm))};
                                                                                    false ->
                                                                                        Pfl = xav_hi_set(xav_flag_set(xav_flag_set(F4, 2), 512), Imm),
                                                                                        {values, true, xav_amir_mk_st(
    Nrsp_1,
    Imm,
    case ((MetaNgc > 0) andalso (Imm < MetaNgc)) of
        true -> xav_flag_set(Pfl, 1024);
        false -> Pfl
    end,
    Am1,
    B1,
    Vk,
    Rslots,
    Soffs1,
    Aux1,
    Nfx
), nil}
                                                                                end;
                                                                                false -> case (al_truthy(Framed) andalso
                                                                                    al_truthy(HasPushi) andalso
                                                                                    ((Poff_1 > -16) orelse
                                                                                        al_truthy(xav_amir_soffs_overlap_p(maps:keys(Soffs1), Soffs1, Poff_1, al_wrap((Poff_1 + 8)))))) of
                                                                                    true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": R3/R4 violation: push-i overwrites protected frame slot")};
                                                                                    false -> Nfl_1 = xav_flag_clr(F4, 512),
                                                                                    Nrslots_1 = case (al_truthy(Framed) andalso (Poff_1 =< -16)) of
                                                                                        true ->
                                                                                            case (Imm =:= 7) of
                                                                                                true -> al_put(Rslots, Poff_1, nfx);
                                                                                                false -> case (al_mod(Imm, 8) =:= 0) of
                                                                                                    true -> case maps:is_key(Poff_1, Rslots) of
                                                                                                        true -> maps:remove(Poff_1, Rslots);
                                                                                                        false -> Rslots
                                                                                                    end;
                                                                                                    false -> al_put(Rslots, Poff_1, true)
                                                                                                end
                                                                                            end;
                                                                                        false -> Rslots
                                                                                    end,
                                                                                    {values, true, xav_amir_mk_st(Nrsp_1, Nslots, Nfl_1, Am1, B1, Vk, Nrslots_1, Soffs1, Aux1, Nfx), nil}
                                                                                end
                                                                            end;
                                                                            false -> case (Op =:= 19) of
                                                                                true -> R_1 = al_nth(1, Ins),
                                                                                Nrsp_2 = al_wrap((Rsp + 8)),
                                                                                case (R_1 =:= 4) of
                                                                                    true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden pop rsp")};
                                                                                    false -> case (Nrsp_2 > 0) of
                                                                                        true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": pop underflow (rsp > 0)")};
                                                                                        false -> case ((R_1 =:= 5) andalso ((not al_truthy(RbpSaved)) orelse (not (Rsp =:= -8)))) of
                                                                                            true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": non-canonical pop rbp")};
                                                                                            false -> case (al_truthy(Framed) andalso
                                                                                                al_truthy(case al_truthy(HasPushi) of
                                                                                                    true ->
                                                                                                        case (Nrsp_2 > -16) of
                                                                                                            AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                                                                                            _ ->
                                                                                                                xav_amir_soffs_popped_p(maps:keys(Soffs1), Soffs1, al_wrap((Nrsp_2 + 8)))
                                                                                                        end;
                                                                                                    false -> (Nrsp_2 > -8)
                                                                                                end)) of
                                                                                                true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": R3/R4 violation: pop rises into protected frame slot")};
                                                                                                false -> case (al_truthy(RbpSaved) andalso (not (R_1 =:= 5)) andalso (Nrsp_2 > -8)) of
                                                                                                    true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": R3/R4 violation: pop rises above saved rbp slot")};
                                                                                                    false -> Poff_2 = al_wrap((Rsp + 8)),
                                                                                                    Rtag = case (al_truthy(Framed) andalso (Poff_2 =< -16)) of
                                                                                                        true -> maps:get(Poff_2, Rslots, nil);
                                                                                                        false -> nil
                                                                                                    end,
                                                                                                    Nfl_2 = case (R_1 =:= 5) of
                                                                                                        true -> xav_flag_clr(F4, 2623);
                                                                                                        false -> xav_flag_clr(F4, 512)
                                                                                                    end,
                                                                                                    Nsoffs = case (R_1 =:= 5) of
                                                                                                        true -> #{};
                                                                                                        false -> Soffs1
                                                                                                    end,
                                                                                                    Nrslots_2 = case (al_truthy(Framed) andalso maps:is_key(Poff_2, Rslots)) of
                                                                                                        true -> maps:remove(Poff_2, Rslots);
                                                                                                        false -> Rslots
                                                                                                    end,
                                                                                                    PopVk = case (Rtag =:= nfx) of
                                                                                                        true -> 1;
                                                                                                        false -> case (Rtag =:= uninit) of
                                                                                                            true -> 3;
                                                                                                            false -> case (not (Rtag =:= nil orelse Rtag =:= [])) of
                                                                                                                true -> 2;
                                                                                                                false -> 3
                                                                                                            end
                                                                                                        end
                                                                                                    end,
                                                                                                    Nnfx = xav_nfx_put(Nfx, R_1, (Rtag =:= nfx)),
                                                                                                    {values, true, xav_amir_mk_st(
    Nrsp_2,
    Nslots,
    Nfl_2,
    Am1,
    B1,
    xav_vk_set(Vk, R_1, PopVk),
    Nrslots_2,
    Nsoffs,
    Aux1,
    Nnfx
), nil}
                                                                                                end
                                                                                            end
                                                                                        end
                                                                                    end
                                                                                end;
                                                                                false -> case ((Op =:= 1) andalso (al_nth(1, Ins) =:= 5) andalso (al_nth(2, Ins) =:= 4)) of
                                                                                    true -> {values, true, xav_amir_mk_st(Rsp, Nslots, xav_flag_set(F4, 1), Am1, B1, Vk, Rslots, Soffs1, Aux1, Nfx), nil};
                                                                                    false -> case ((Op =:= 1) andalso (al_nth(1, Ins) =:= 4) andalso (al_nth(2, Ins) =:= 5)) of
                                                                                        true -> case (not (al_truthy(Framed) andalso al_truthy(RbpSaved))) of
                                                                                            true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": illegal mov rsp, rbp")};
                                                                                            false -> {values, true, xav_amir_mk_st(-8, Nslots, xav_flag_clr(F4, 2619), Am1, B1, Vk, #{}, #{}, Aux1, Nfx), nil}
                                                                                        end;
                                                                                        false -> case ((Op =:= 12) andalso (al_nth(1, Ins) =:= 4)) of
                                                                                            true -> K = al_nth(2, Ins),
                                                                                            case (al_truthy(Framed) andalso (not al_truthy(HasPushi)) andalso (Rsp =:= -8)) of
                                                                                                true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": R4 violation: framed prologue missing push-i nslots")};
                                                                                                false -> case ((K < 0) orelse (not ((K band 7) =:= 0))) of
                                                                                                    true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": invalid sub rsp, " ++ al_str(K))};
                                                                                                    false -> Nrsp_3 = al_wrap((Rsp - K)),
                                                                                                    Nrslots0 = case (al_truthy(Framed) andalso al_truthy(HasPushi) andalso (Nslots > 0)) of
                                                                                                        true -> xav_amir_taint_gc_range(al_wrap((Nrsp_3 + 8)), al_wrap((Rsp + 8)), GcLo, Rslots);
                                                                                                        false -> Rslots
                                                                                                    end,
                                                                                                    Nrslots_3 = case (al_truthy(Framed) andalso al_truthy(xav_flag_p(F4, 1024))) of
                                                                                                        true -> xav_amir_uninit_below_window(al_wrap((Nrsp_3 + 8)), al_wrap((Rsp + 8)), Nslots, Nrslots0, nil);
                                                                                                        false -> Nrslots0
                                                                                                    end,
                                                                                                    {values, true, xav_amir_mk_st(Nrsp_3, Nslots, xav_flag_clr(F4, 512), Am1, B1, Vk, Nrslots_3, Soffs1, Aux1, Nfx), nil}
                                                                                                end
                                                                                            end;
                                                                                            false -> case ((Op =:= 11) andalso (al_nth(1, Ins) =:= 4)) of
                                                                                                true -> K_1 = al_nth(2, Ins),
                                                                                                Nrsp_4 = al_wrap((Rsp + K_1)),
                                                                                                case ((K_1 < 0) orelse
                                                                                                    (not ((K_1 band 7) =:= 0)) orelse
                                                                                                    (Nrsp_4 > 0) orelse
                                                                                                    (al_truthy(RbpSaved) andalso (Nrsp_4 > -8)) orelse
                                                                                                    (al_truthy(Framed) andalso
                                                                                                        al_truthy(case al_truthy(HasPushi) of
                                                                                                            true ->
                                                                                                                case (Nrsp_4 > -16) of
                                                                                                                    AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                                                                                                    _ ->
                                                                                                                        xav_amir_soffs_popped_p(maps:keys(Soffs1), Soffs1, al_wrap((Nrsp_4 + 8)))
                                                                                                                end;
                                                                                                            false -> (Nrsp_4 > -8)
                                                                                                        end))) of
                                                                                                    true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": invalid add rsp, " ++ al_str(K_1))};
                                                                                                    false -> {values, true, xav_amir_mk_st(Nrsp_4, Nslots, xav_flag_clr(F4, 512), Am1, B1, Vk, Rslots, Soffs1, Aux1, Nfx), nil}
                                                                                                end;
                                                                                                false -> case ((Op =:= 9) orelse (Op =:= 59)) of
                                                                                                    true -> Tgt = case (Op =:= 9) of
                                                                                                        true -> al_nth(1, Ins);
                                                                                                        false -> nil
                                                                                                    end,
                                                                                                    IsTrap = case (not (Tgt =:= nil orelse Tgt =:= [])) of true -> xav_trap_label_p(Tgt); false -> nil end,
                                                                                                    IsGcCall = ((not al_truthy(IsTrap)) andalso
                                                                                                        ((Tgt =:= nil orelse Tgt =:= []) orelse (not maps:is_key(Tgt, StrictNoalloc)))),
                                                                                                    case ((Rsp > 0) orelse (not ((Rsp band 7) =:= 0))) of
                                                                                                        true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": unaligned/positive rsp=" ++ al_str(Rsp) ++ " at call")};
                                                                                                        false -> case al_truthy(IsTrap) of
                                                                                                            true -> {values, true, St, nil};
                                                                                                            false -> case (al_truthy(IsGcCall) andalso (not (al_truthy(Framed) andalso al_truthy(HasPushi)))) of
                                                                                                                true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": R4 violation: GC-capable call " ++ case (Tgt =:= nil orelse Tgt =:= []) of
    true -> "<indirect>";
    false -> Tgt
end ++ " without counted frame header")};
                                                                                                                false -> case (al_truthy(IsGcCall) andalso
                                                                                                                    (MetaNgc > 0) andalso
                                                                                                                    (Nslots < MetaNgc) andalso
                                                                                                                    (not al_truthy(xav_flag_p(F4, 1024)))) of
                                                                                                                    true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": R4 violation: push-i nslots=" ++ al_str(Nslots) ++ " smaller than required GC slots " ++ al_str(MetaNgc))};
                                                                                                                    false -> case (al_truthy(IsGcCall) andalso (Nslots > 0) andalso (Rsp > al_wrap((-8 * al_wrap((Nslots + 2)))))) of
                                                                                                                        true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": R4 violation: nslots=" ++ al_str(Nslots) ++ " exceeds allocated stack rsp=" ++ al_str(Rsp))};
                                                                                                                        false -> case (al_truthy(IsGcCall) andalso
                                                                                                                            (Nhi > 0) andalso
                                                                                                                            al_truthy(xav_amir_rslots_bad_p(Rslots, Framed, HasPushi, Nslots, Nhi))) of
                                                                                                                            true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": R1 violation: raw/uninit value live in GC-root slot at call " ++ case (Tgt =:= nil orelse Tgt =:= []) of
    true -> "<indirect>";
    false -> Tgt
end)};
                                                                                                                            false -> case (al_truthy(IsGcCall) andalso
                                                                                                                                (Nslots > 0) andalso
                                                                                                                                ((al_truthy(xav_flag_p(F4, 8)) andalso (xav_vk_get(Vk, 3) =:= 2)) orelse
                                                                                                                                    (al_truthy(xav_flag_p(F4, 16)) andalso (xav_vk_get(Vk, 14) =:= 2)) orelse
                                                                                                                                    (al_truthy(xav_flag_p(F4, 32)) andalso (xav_vk_get(Vk, 15) =:= 2)))) of
                                                                                                                                true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": R1 violation: raw unboxed value in callee-saved GC root reg at call " ++ case (Tgt =:= nil orelse Tgt =:= []) of
    true -> "<indirect>";
    false -> Tgt
end)};
                                                                                                                                false -> {values, Gset, _Gclr, _Xset, _Xclr} = xav_call_clobber_masks(Tgt, RtTbls, #{}),
                                                                                                                                IsAllocCall = ((Tgt =:= "rt_alloc") orelse (Tgt =:= "rt_alloc_slow")),
                                                                                                                                IsF64abiTgt = case is_list(Tgt) of true -> xav_str_ends_with_p(Tgt, "$f64"); false -> nil end,
                                                                                                                                IsUserCall = ((not al_truthy(IsF64abiTgt)) andalso
                                                                                                                                    ((Tgt =:= nil orelse Tgt =:= []) orelse
                                                                                                                                        (Tgt =:= "rt_call_clo") orelse
                                                                                                                                        (Tgt =:= "rt_b_apply") orelse
                                                                                                                                        (not al_truthy(xav_str_starts_with_p(Tgt, "rt_"))))),
                                                                                                                                MvCall = case IsUserCall of
                                                                                                                                    AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                                                                                                                                    _ ->
                                                                                                                                        (Tgt =:= "rt_b_funcall")
                                                                                                                                end,
                                                                                                                                RetVk = case (al_truthy(IsF64abiTgt) orelse al_truthy(IsAllocCall) orelse al_truthy(xav_rt_i64_unbox_p(Tgt))) of
                                                                                                                                    true -> 2;
                                                                                                                                    false -> 1
                                                                                                                                end,
                                                                                                                                Vk0 = xav_vk_clobber_mask_loop(Vk, Gset, 0),
                                                                                                                                Vk1a = xav_vk_set(Vk0, 0, RetVk),
                                                                                                                                Vk1 = case al_truthy(IsUserCall) of
                                                                                                                                    true -> xav_vk_set(xav_vk_set(xav_vk_set(Vk1a, 2, 1), 1, 1), 8, 1);
                                                                                                                                    false -> Vk1a
                                                                                                                                end,
                                                                                                                                Nam = case al_truthy(IsGcCall) of
                                                                                                                                    true ->
                                                                                                                                        case al_truthy(IsAllocCall) of
                                                                                                                                            true -> 4097;
                                                                                                                                            false -> 4096
                                                                                                                                        end;
                                                                                                                                    false -> ((Am1 band 53256) bor 4096)
                                                                                                                                end,
                                                                                                                                Nb1 = case al_truthy(IsGcCall) of
                                                                                                                                    true -> 0;
                                                                                                                                    false -> (B1 band 53256)
                                                                                                                                end,
                                                                                                                                Naux = xav_amir_pack_aux(0, ((Aux1 bsr 16) band 49160), 0),
                                                                                                                                Nnfx0 = (Nfx band ((Gset bxor 65535) band 65535)),
                                                                                                                                Nnfx_1 = xav_nfx_put(Nnfx0, 0, xav_rt_nonfx_ret_p(Tgt)),
                                                                                                                                NflCall = begin
                                                                                                                                    Fc = xav_flag_clr(F4, 31232),
                                                                                                                                    case al_truthy(MvCall) of
                                                                                                                                        true -> xav_flag_set(Fc, 16384);
                                                                                                                                        false -> Fc
                                                                                                                                    end
                                                                                                                                end,
                                                                                                                                {values, true, xav_amir_mk_st(
    Rsp,
    Nslots,
    NflCall,
    Nam,
    Nb1,
    Vk1,
    case (al_truthy(IsGcCall) andalso al_truthy(Framed) andalso al_truthy(xav_flag_p(F4, 1024))) of
        true -> xav_amir_uninit_below_window(al_wrap((Rsp + 8)), -8, Nslots, Rslots, true);
        false -> Rslots
    end,
    Soffs1,
    Naux,
    Nnfx_1
), nil}
                                                                                                                            end
                                                                                                                        end
                                                                                                                    end
                                                                                                                end
                                                                                                            end
                                                                                                        end
                                                                                                    end;
                                                                                                    false -> case (Op =:= 21) of
                                                                                                        true -> case (not (Rsp =:= 0)) of
                                                                                                            true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": R3 violation: ret with non-zero rsp=" ++ al_str(Rsp))};
                                                                                                            false -> case (al_truthy(Framed) orelse al_truthy(RbpSaved)) of
                                                                                                                true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": R3 violation: ret with unpopped frame")};
                                                                                                                false -> case (not ((F4 band 448) =:= 0)) of
                                                                                                                    true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": R3 violation: ret with unrestored callee-saved reg")};
                                                                                                                    false -> {values, true, xav_amir_mk_st(Rsp, Nslots, F4, Am1, B1, Vk, Rslots, Soffs1, Aux1, Nfx), nil}
                                                                                                                end
                                                                                                            end
                                                                                                        end;
                                                                                                        false -> case ((Op =:= 7) orelse (Op =:= 8)) of
                                                                                                            true -> Tgt_1 = al_nth(1, Ins),
                                                                                                            case (maps:is_key(xav_lbl_key(Tgt_1), L2b) orelse al_truthy(xav_trap_label_p(Tgt_1))) of
                                                                                                                true -> {values, true, xav_amir_mk_st(Rsp, Nslots, xav_flag_clr(F4, 512), Am1, B1, Vk, Rslots, Soffs1, Aux1, Nfx), nil};
                                                                                                                false -> case (not (Rsp =:= 0)) of
                                                                                                                    true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": R3 violation: tail jmp to " ++ al_str(Tgt_1) ++ " with rsp=" ++ al_str(Rsp))};
                                                                                                                    false -> case (al_truthy(Framed) orelse al_truthy(RbpSaved)) of
                                                                                                                        true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": R3 violation: tail jmp to " ++ al_str(Tgt_1) ++ " with unpopped frame")};
                                                                                                                        false -> case (not ((F4 band 448) =:= 0)) of
                                                                                                                            true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": R3 violation: tail jmp to " ++ al_str(Tgt_1) ++ " with dirty callee-saved reg")};
                                                                                                                            false -> {values, true, xav_amir_mk_st(Rsp, Nslots, F4, Am1, B1, Vk, Rslots, Soffs1, Aux1, Nfx), nil}
                                                                                                                        end
                                                                                                                    end
                                                                                                                end
                                                                                                            end;
                                                                                                            false -> case (Op =:= 60) of
                                                                                                                true -> case al_truthy(IsJtblLast) of
                                                                                                                    true -> {values, true, xav_amir_mk_st(Rsp, Nslots, xav_flag_clr(F4, 512), Am1, B1, Vk, Rslots, Soffs1, Aux1, Nfx), nil};
                                                                                                                    false -> case (not (Rsp =:= 0)) of
                                                                                                                        true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": R3 violation: indirect tail jmp-r with rsp=" ++ al_str(Rsp))};
                                                                                                                        false -> case (al_truthy(Framed) orelse al_truthy(RbpSaved)) of
                                                                                                                            true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": R3 violation: indirect tail jmp-r with unpopped frame")};
                                                                                                                            false -> case (not ((F4 band 448) =:= 0)) of
                                                                                                                                true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": R3 violation: indirect tail jmp-r with dirty callee-saved reg")};
                                                                                                                                false -> {values, true, xav_amir_mk_st(Rsp, Nslots, F4, Am1, B1, Vk, Rslots, Soffs1, Aux1, Nfx), nil}
                                                                                                                            end
                                                                                                                        end
                                                                                                                    end
                                                                                                                end;
                                                                                                                false -> case (not ((Wmask band 16) =:= 0)) of
                                                                                                                    true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": unauthorized write to rsp")};
                                                                                                                    false -> case al_truthy(MvCmovP) of
                                                                                                                        true -> D = al_nth(2, Ins),
                                                                                                                        S = al_nth(3, Ins),
                                                                                                                        Nvk = xav_vk_set(Vk, D, 1),
                                                                                                                        Nnfx_2 = xav_nfx_put(
                                                                                                                            Nfx,
                                                                                                                            D,
                                                                                                                            case xav_nfx_p(Nfx, D) of
                                                                                                                                AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                                                                                                                _ ->
                                                                                                                                    xav_nfx_p(Nfx, S)
                                                                                                                            end
                                                                                                                        ),
                                                                                                                        {values, true, xav_amir_mk_st(Rsp, Nslots, xav_flag_clr(F4, 512), Am1, B1, Nvk, Rslots, Soffs1, Aux1, Nnfx_2), nil};
                                                                                                                        false -> {values, Nvk_1, Nrslots_4, Nnfx_3} = xav_amir_update_vkind(
                                                                                                                            Ins,
                                                                                                                            PrevIns,
                                                                                                                            PrevVk,
                                                                                                                            PrevAux,
                                                                                                                            PrevNfx,
                                                                                                                            Rsp,
                                                                                                                            Framed,
                                                                                                                            HasPushi,
                                                                                                                            Nhi,
                                                                                                                            Amask,
                                                                                                                            Aux,
                                                                                                                            Vk,
                                                                                                                            Rslots,
                                                                                                                            Nfx,
                                                                                                                            CodeLbls
                                                                                                                        ),
                                                                                                                        {values, true, xav_amir_mk_st(Rsp, Nslots, xav_flag_clr(F4, 512), Am1, B1, Nvk_1, Nrslots_4, Soffs1, Aux1, Nnfx_3), nil}
                                                                                                                    end
                                                                                                                end
                                                                                                            end
                                                                                                        end
                                                                                                    end
                                                                                                end
                                                                                            end
                                                                                        end
                                                                                    end
                                                                                end
                                                                            end
                                                                        end
                                                                    end
                                                            end
                                                        end
                                                    end
                                                end
                                            end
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

%% Set the value-kind of every GPR whose bit is set in `mask` to raw (`2`) after a call or exception clobber.
% -spec xav_vk_clobber_mask_loop(integer(), integer(), integer()) -> integer().
xav_vk_clobber_mask_loop(Vk, Mask, R) ->
    case (R >= 16) of
        true -> Vk;
        false ->
            Vk1 = case (not ((Mask band xav_bit(R)) =:= 0)) of
                true -> xav_vk_set(Vk, R, 2);
                false -> Vk
            end,
            xav_vk_clobber_mask_loop(Vk1, Mask, al_wrap((R + 1)))
    end.

%% Return true when `ins` is a multi-value nil-clamping `cmovle` right after `cmp r11, k`
%% with proven `gs:[224] == rsp`, `r11 == gs:[216]`, and a tagged fallback operand `src`.
% -spec xav_amir_mv_cmov_ok_p(any(), list(), boolean(), integer()) -> boolean().
xav_amir_mv_cmov_ok_p(PrevIns, Ins, MvCntOk, Vk) ->
    case al_truthy(MvCntOk) of
        true ->
            case (not (PrevIns =:= nil orelse PrevIns =:= [])) of
                true ->
                    case (al_car(PrevIns) =:= 10) of
                        true ->
                            case (al_nth(1, PrevIns) =:= 11) of
                                true ->
                                    case (al_car(Ins) =:= 76) of
                                        true ->
                                            case (al_nth(1, Ins) =:= "le") of
                                                true ->
                                                    case (xav_vk_get(Vk, al_nth(3, Ins)) =:= 1) of
                                                        true ->
                                                            begin
                                                                K = al_nth(2, PrevIns),
                                                                D = al_nth(2, Ins),
                                                                (((K =:= 1) andalso (D =:= 2)) orelse
                                                                    ((K =:= 2) andalso (D =:= 1)) orelse
                                                                    ((K =:= 3) andalso (D =:= 8)))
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

%% Return true when basic block `[s, e)` ends with `(70 r 224) (22 r 4) (5|6 "ne" lbl)` (`lbl != fall-blk`),
%% proving `gs:[224] == rsp` (multi-value return active for this frame) on the fallthrough edge.
% -spec xav_amir_fallthrough_mv_marker_p(xai_inst_vec(), integer(), integer(), xai_str_int_map(), integer()) -> boolean().
xav_amir_fallthrough_mv_marker_p(Imap, S, E, L2b, FallBlk) ->
    case (al_wrap((E - S)) >= 3) of
        true ->
            begin
                I2 = al_at(Imap, al_wrap((E - 3))),
                I1 = al_at(Imap, al_wrap((E - 2))),
                I0 = al_at(Imap, al_wrap((E - 1))),
                case (al_car(I2) =:= 70) of
                    true ->
                        case (al_nth(2, I2) =:= 224) of
                            true ->
                                case (al_car(I1) =:= 22) of
                                    true ->
                                        case (al_nth(1, I1) =:= al_nth(1, I2)) of
                                            true ->
                                                case (al_nth(2, I1) =:= 4) of
                                                    true ->
                                                        case ((al_car(I0) =:= 5) orelse (al_car(I0) =:= 6)) of
                                                            true ->
                                                                case (al_nth(1, I0) =:= "ne") of
                                                                    true ->
                                                                        begin
                                                                            Tgt = al_nth(2, I0),
                                                                            case xav_trap_label_p(Tgt) of
                                                                                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                                                                _ ->
                                                                                    begin
                                                                                        Tk = xav_lbl_key(Tgt),
                                                                                        (maps:is_key(Tk, L2b) andalso (not (maps:get(Tk, L2b, nil) =:= FallBlk)))
                                                                                    end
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
                                end;
                            false -> nil
                        end;
                    false -> nil
                end
            end;
        false -> nil
    end.

%% Return true when basic block `[s, e)` ends with `(70 9 208) (10 9 0) (5 "e" "rt_unwind_return")`,
%% proving `r9` holds a valid non-null catch-frame pointer on the fallthrough edge.
% -spec xav_amir_fallthrough_catch_ptr_p(xai_inst_vec(), integer(), integer()) -> boolean().
xav_amir_fallthrough_catch_ptr_p(Imap, S, E) ->
    ((al_wrap((E - S)) >= 3) andalso
        (al_at(Imap, al_wrap((E - 3))) =:= [70, 9, 208]) andalso
        (al_at(Imap, al_wrap((E - 2))) =:= [10, 9, 0]) andalso
        (al_at(Imap, al_wrap((E - 1))) =:= [5, "e", "rt_unwind_return"])).

%% Return true when `imap[idx..end-1]` matches the exact 20-instruction multi-value `h.catch-ret` arena-unwind block
%% that saves MV regs, aligns `rsp`, calls no-GC `rt_arena_unwind_to`, and restores `rsp` and the saved MV regs.
% -spec xav_amir_catch_arena_unwind_p(xai_inst_vec(), integer(), integer()) -> boolean().
xav_amir_catch_arena_unwind_p(Imap, Idx, End) ->
    ((al_wrap((Idx + 20)) =:= End) andalso
        (al_at(Imap, Idx) =:= [18, 7]) andalso
        (al_at(Imap, al_wrap((Idx + 1))) =:= [18, 2]) andalso
        (al_at(Imap, al_wrap((Idx + 2))) =:= [18, 1]) andalso
        (al_at(Imap, al_wrap((Idx + 3))) =:= [18, 8]) andalso
        (al_at(Imap, al_wrap((Idx + 4))) =:= [18, 9]) andalso
        (al_at(Imap, al_wrap((Idx + 5))) =:= [1, 10, 4]) andalso
        (al_at(Imap, al_wrap((Idx + 6))) =:= [31, 4, -16]) andalso
        (al_at(Imap, al_wrap((Idx + 7))) =:= [18, 10]) andalso
        (al_at(Imap, al_wrap((Idx + 8))) =:= [12, 4, 8]) andalso
        (al_at(Imap, al_wrap((Idx + 9))) =:= [2, 7, 9, 8]) andalso
        (al_at(Imap, al_wrap((Idx + 10))) =:= [1, 6, 9]) andalso
        (al_at(Imap, al_wrap((Idx + 11))) =:= [9, "rt_arena_unwind_to"]) andalso
        (al_at(Imap, al_wrap((Idx + 12))) =:= [11, 4, 8]) andalso
        (al_at(Imap, al_wrap((Idx + 13))) =:= [19, 10]) andalso
        (al_at(Imap, al_wrap((Idx + 14))) =:= [1, 4, 10]) andalso
        (al_at(Imap, al_wrap((Idx + 15))) =:= [19, 9]) andalso
        (al_at(Imap, al_wrap((Idx + 16))) =:= [19, 8]) andalso
        (al_at(Imap, al_wrap((Idx + 17))) =:= [19, 1]) andalso
        (al_at(Imap, al_wrap((Idx + 18))) =:= [19, 2]) andalso
        (al_at(Imap, al_wrap((Idx + 19))) =:= [19, 7])).

%% Return true when `imap[idx..end-1]` is the exact 11-instruction multi-value `h.catch-ret` unwind tail
%% publishing MV count/marker, popping the catch frame, restoring handler `rbp`/`rsp` from `[r9+8]`/`[r9+16]`, and jumping to `[r9+24]`.
% -spec xav_amir_catch_ret_tail_p(xai_inst_vec(), integer(), integer()) -> boolean().
xav_amir_catch_ret_tail_p(Imap, Idx, End) ->
    case (al_wrap((Idx + 11)) =:= End) of
        true ->
            case al_truthy(begin
                I0 = al_at(Imap, Idx),
                ((is_list(I0) andalso I0 =/= []) andalso
                    (xav_list_len(I0) =:= 3) andalso
                    (al_car(I0) =:= 4) andalso
                    (al_nth(1, I0) =:= 11) andalso
                    is_number(al_nth(2, I0)) andalso
                    (al_nth(2, I0) >= 2) andalso
                    (al_nth(2, I0) =< 8))
            end) of
                true ->
                    ((al_at(Imap, al_wrap((Idx + 1))) =:= [71, 216, 11]) andalso
                        (al_at(Imap, al_wrap((Idx + 2))) =:= [2, 10, 9, 16]) andalso
                        (al_at(Imap, al_wrap((Idx + 3))) =:= [71, 224, 10]) andalso
                        (al_at(Imap, al_wrap((Idx + 4))) =:= [2, 10, 9, 0]) andalso
                        (al_at(Imap, al_wrap((Idx + 5))) =:= [71, 208, 10]) andalso
                        (al_at(Imap, al_wrap((Idx + 6))) =:= [2, 5, 9, 8]) andalso
                        (al_at(Imap, al_wrap((Idx + 7))) =:= [2, 4, 9, 16]) andalso
                        (al_at(Imap, al_wrap((Idx + 8))) =:= [2, 11, 9, 24]) andalso
                        (al_at(Imap, al_wrap((Idx + 9))) =:= [1, 0, 7]) andalso
                        (al_at(Imap, al_wrap((Idx + 10))) =:= [60, 11]));
                false -> nil
            end;
        false -> nil
    end.

%% Abstractly execute all MIR instructions in basic block `[idx, end)`, also emitting conservative exception-catch edges whenever a local handler address is loaded via `lea`.
% -spec xav_amir_exec_blk(integer(), integer(), xai_inst_vec(), list(), string(), any(), boolean(), xai_str_int_map(), list(), xai_str_set(), xai_edge_list(), any(), integer(), integer(), integer()) -> any().
xav_amir_exec_blk(Idx, End, Imap, St, FnName, MetaNgc, IsJtbl, L2b, RtTbls, CodeLbls, CatchEdges, PrevIns, PrevVk, PrevAux, PrevNfx) ->
    case (Idx >= End) of
        true -> {values, true, St, CatchEdges, nil};
        false -> case (al_truthy(xav_amir_catch_arena_unwind_p(Imap, Idx, End)) andalso
            al_truthy(begin
                Rsp = al_nth(0, St),
                Fl = al_nth(2, St),
                Soffs = al_nth(7, St),
                case al_truthy(xav_flag_p(Fl, 2048)) of
                    true ->
                        case al_truthy(xav_flag_p(Fl, 1)) of
                            true ->
                                case al_truthy(xav_flag_p(Fl, 2)) of
                                    true ->
                                        ((not al_truthy(xav_flag_p(Fl, 512))) andalso
                                            (Rsp =< -16) andalso
                                            ((Rsp band 7) =:= 0) andalso
                                            (not al_truthy(xav_amir_soffs_overlap_p(maps:keys(Soffs), Soffs, al_wrap((Rsp - 32)), al_wrap((Rsp + 8))))));
                                    false -> nil
                                end;
                            false -> nil
                        end;
                    false -> nil
                end
            end)) of
            true -> Nst = xav_amir_mk_st(
                al_nth(0, St),
                al_nth(1, St),
                xav_flag_clr(al_nth(2, St), 29184),
                ((al_nth(3, St) band 53256) bor 4096),
                (al_nth(4, St) band 53256),
                xav_vk_clobber_mask_loop(al_nth(5, St), 3137, 0),
                al_nth(6, St),
                al_nth(7, St),
                xav_amir_pack_aux(0, ((al_nth(8, St) bsr 16) band 49160), 0),
                (al_nth(9, St) band 62398)
            ),
            {values, true, Nst, CatchEdges, nil};
            false -> case (al_truthy(xav_amir_catch_ret_tail_p(Imap, Idx, End)) andalso
                al_truthy(begin
                    Rsp_1 = al_nth(0, St),
                    Fl_1 = al_nth(2, St),
                    case al_truthy(xav_flag_p(Fl_1, 2048)) of
                        true ->
                            case al_truthy(xav_flag_p(Fl_1, 1)) of
                                true ->
                                    case al_truthy(xav_flag_p(Fl_1, 2)) of
                                        true ->
                                            ((not al_truthy(xav_flag_p(Fl_1, 512))) andalso (Rsp_1 =< 0) andalso ((Rsp_1 band 7) =:= 0));
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end
                end)) of
                true -> {values, true, St, CatchEdges, nil};
                false -> Ins = al_at(Imap, Idx),
                IsLast = (Idx =:= al_wrap((End - 1))),
                CurVk = al_nth(5, St),
                CurAux = al_nth(8, St),
                CurNfx = al_nth(9, St),
                {values, Ok, Nst_1, Err} = xav_amir_step_inst(
                    Ins,
                    PrevIns,
                    PrevVk,
                    PrevAux,
                    PrevNfx,
                    St,
                    FnName,
                    Idx,
                    MetaNgc,
                    case al_truthy(IsLast) of true -> IsJtbl; false -> nil end,
                    L2b,
                    RtTbls,
                    CodeLbls
                ),
                case (Ok =:= nil orelse Ok =:= []) of
                    true -> {values, nil, St, CatchEdges, Err};
                    false ->
                        Ce2 = case ((al_car(Ins) =:= 15) andalso maps:is_key(xav_lbl_key(al_nth(2, Ins)), L2b)) of
                            true ->
                                Hblk = maps:get(xav_lbl_key(al_nth(2, Ins)), L2b, nil),
                                Hvk = xav_vk_set(xav_vk_clobber_mask_loop(al_nth(5, Nst_1), 4038, 0), 0, 1),
                                Hst = xav_amir_mk_st(
                                    al_nth(0, Nst_1),
                                    al_nth(1, Nst_1),
                                    xav_flag_set(xav_flag_clr(al_nth(2, Nst_1), 14848), 16384),
                                    4096,
                                    0,
                                    Hvk,
                                    al_nth(6, Nst_1),
                                    al_nth(7, Nst_1),
                                    xav_amir_pack_aux(0, ((al_nth(8, Nst_1) bsr 16) band 49160), 0),
                                    (al_nth(9, Nst_1) band 53256)
                                ),
                                [[Hblk | Hst] | CatchEdges];
                            false -> CatchEdges
                        end,
                        xav_amir_exec_blk(
                            al_wrap((Idx + 1)),
                            End,
                            Imap,
                            Nst_1,
                            FnName,
                            MetaNgc,
                            IsJtbl,
                            L2b,
                            RtTbls,
                            CodeLbls,
                            Ce2,
                            Ins,
                            CurVk,
                            CurAux,
                            CurNfx
                        )
                end
            end
        end
    end.

%% Merge outgoing MIR abstract states into target blocks and push any block whose entry state widened onto the worklist.
% -spec xav_amir_prop_edges(xai_edge_list(), xai_state_map(), xai_int_list(), string()) -> any().
xav_amir_prop_edges(Edges, InStates, Wl, FnName) ->
    case (Edges =:= nil orelse Edges =:= []) of
        true -> {values, true, InStates, Wl, nil};
        false ->
            E = al_car(Edges),
            Tgt = al_car(E),
            St = al_cdr(E),
            case (not maps:is_key(Tgt, InStates)) of
                true -> xav_amir_prop_edges(al_cdr(Edges), al_put(InStates, Tgt, St), [Tgt | Wl], FnName);
                false ->
                    {values, Ok, Mrg} = xav_amir_st_merge(maps:get(Tgt, InStates, nil), St, FnName, Tgt),
                    case (Ok =:= nil orelse Ok =:= []) of
                        true -> {values, nil, InStates, Wl, Mrg};
                        false -> case al_truthy(xav_amir_st_eq_p(maps:get(Tgt, InStates, nil), Mrg)) of
                            true -> xav_amir_prop_edges(al_cdr(Edges), InStates, Wl, FnName);
                            false -> xav_amir_prop_edges(al_cdr(Edges), al_put(InStates, Tgt, Mrg), [Tgt | Wl], FnName)
                        end
                    end
            end
    end.

%% Pair each successor key in `succs` with the same outgoing state `st`.
% -spec xav_amir_make_edges(list(A), B, list({A, B})) -> list({A, B}).
xav_amir_make_edges(Succs, St, Acc) ->
    case (Succs =:= nil orelse Succs =:= []) of
        true -> Acc;
        false -> xav_amir_make_edges(al_cdr(Succs), St, [[al_car(Succs) | St] | Acc])
    end.

%% Recognize AIR switch jump-table dispatch:
%%   (15 base "xjtbl_<id>") (44 dst base idx) [<=3 non-dst-writing reloads] (60 dst)
%% Collects local "xjta_*" and "xjtd_*" blocks defined in THIS function (never cross-function!).
% -spec xav_amir_jtbl_find_mov(xai_inst_vec(), integer(), integer(), integer(), integer()) -> any().
xav_amir_jtbl_find_mov(Imap, StartIdx, CurIdx, DstReg, Rem) ->
    case ((CurIdx < StartIdx) orelse (Rem < 0)) of
        true -> nil;
        false -> Ins = al_at(Imap, CurIdx),
        case ((al_car(Ins) =:= 44) andalso (al_nth(1, Ins) =:= DstReg)) of
            true ->
                case (CurIdx > StartIdx) of
                    true ->
                        I2 = al_at(Imap, al_wrap((CurIdx - 1))),
                        case ((al_car(I2) =:= 15) andalso
                            (al_nth(1, I2) =:= al_nth(2, Ins)) andalso
                            is_list(al_nth(2, I2)) andalso
                            al_truthy(xav_str_starts_with_p(al_nth(2, I2), "xjtbl_"))) of
                            true -> al_nth(2, I2);
                            false -> nil
                        end;
                    false -> nil
                end;
            false ->
                {values, _R, Wm, _Xr, _Xw} = xav_amir_rw_masks(Ins),
                case (not ((Wm band xav_bit(DstReg)) =:= 0)) of
                    true -> nil;
                    false -> xav_amir_jtbl_find_mov(Imap, StartIdx, al_wrap((CurIdx - 1)), DstReg, al_wrap((Rem - 1)))
                end
        end
    end.

%% Collect block IDs for all jump-table arm (`xjta_*`) and default (`xjtd_*`) labels in a function as conservative indirect-jump successors.
% -spec xav_amir_collect_xjta_loop(list(), xai_str_int_map(), xai_int_list()) -> xai_int_list().
xav_amir_collect_xjta_loop(Llist, L2b, Acc) ->
    case (Llist =:= nil orelse Llist =:= []) of
        true -> Acc;
        false ->
            Lbl = al_car(Llist),
            case (is_list(Lbl) andalso
                (al_truthy(xav_str_starts_with_p(Lbl, "xjta_")) orelse
                    al_truthy(xav_str_starts_with_p(Lbl, "xjtd_")))) of
                true -> xav_amir_collect_xjta_loop(al_cdr(Llist), L2b, [maps:get(xav_lbl_key(Lbl), L2b, nil) | Acc]);
                false -> xav_amir_collect_xjta_loop(al_cdr(Llist), L2b, Acc)
            end
    end.

%% Compute CFG successors for a MIR basic block, resolving validated `xjtbl_*` jump-table indirect jumps (`op 60`) to all `xjta_*`/`xjtd_*` arms.
% -spec xav_amir_block_succs(integer(), integer(), xai_int_list_map(), xai_inst_vec(), list(), xai_str_int_map(), string()) -> any().
xav_amir_block_succs(B, Nb, Bmap, Imap, Llist, L2b, FnName) ->
    Br = maps:get(B, Bmap, nil),
    S = al_nth(0, Br),
    E = al_nth(1, Br),
    LastIdx = al_wrap((E - 1)),
    Ins = al_at(Imap, LastIdx),
    Op = al_car(Ins),
    case (Op =:= 60) of
        true ->
            Tlbl = xav_amir_jtbl_find_mov(Imap, S, al_wrap((LastIdx - 1)), al_nth(1, Ins), 3),
            case (not (Tlbl =:= nil orelse Tlbl =:= [])) of
                true ->
                    Js = xav_amir_collect_xjta_loop(Llist, L2b, nil),
                    case (Js =:= nil orelse Js =:= []) of
                        true -> {values, nil, nil, nil};
                        false -> {values, Js, true, nil}
                    end;
                false -> xav_block_succs(B, Nb, Bmap, Imap, Llist, L2b, FnName)
            end;
        false -> xav_block_succs(B, Nb, Bmap, Imap, Llist, L2b, FnName)
    end.

%% Pair MIR CFG successors with outgoing state, refining `aux` fixnum provenance and `nfx` along the ZF=1 edge (`fx-blk`)
%% and setting `r9-catch-ptr` (2048) / `mv-marker-ok` (4096) along `fall-blk` when proven on the block exit.
% -spec xav_amir_make_edges_fx(xai_int_list(), list(), integer(), integer(), integer(), boolean(), boolean(), xai_edge_list()) -> xai_edge_list().
xav_amir_make_edges_fx(Succs, St, FallBlk, FxBlk, FxMask, CatchFallP, MvFallP, Acc) ->
    case (Succs =:= nil orelse Succs =:= []) of
        true -> Acc;
        false ->
            Sb = al_car(Succs),
            DoFx = ((not (FxMask =:= 0)) andalso (Sb =:= FxBlk)),
            DoCp = case al_truthy(CatchFallP) of true -> (Sb =:= FallBlk); false -> nil end,
            DoMv = case al_truthy(MvFallP) of true -> (Sb =:= FallBlk); false -> nil end,
            Est = case (al_truthy(DoFx) orelse al_truthy(DoCp) orelse al_truthy(DoMv)) of
                true ->
                    Fl0 = al_nth(2, St),
                    Fl1 = case al_truthy(DoCp) of
                        true -> xav_flag_set(Fl0, 2048);
                        false -> Fl0
                    end,
                    Nfl = case al_truthy(DoMv) of
                        true -> xav_flag_set(Fl1, 4096);
                        false -> Fl1
                    end,
                    Aux = al_nth(8, St),
                    Nfxm = ((FxMask bxor 65535) band 65535),
                    Naux = case al_truthy(DoFx) of
                        true ->
                            xav_amir_pack_aux(
                                (Aux band 65535),
                                (((Aux bsr 16) band 65535) bor FxMask),
                                (((Aux bsr 32) band 65535) band Nfxm)
                            );
                        false -> Aux
                    end,
                    Nnfx = case al_truthy(DoFx) of
                        true -> (al_nth(9, St) band Nfxm);
                        false -> al_nth(9, St)
                    end,
                    xav_amir_mk_st(
                        al_nth(0, St),
                        al_nth(1, St),
                        Nfl,
                        al_nth(3, St),
                        al_nth(4, St),
                        al_nth(5, St),
                        al_nth(6, St),
                        al_nth(7, St),
                        Naux,
                        Nnfx
                    );
                false -> St
            end,
            xav_amir_make_edges_fx(
                al_cdr(Succs),
                St,
                FallBlk,
                FxBlk,
                FxMask,
                CatchFallP,
                MvFallP,
                [[Sb | Est] | Acc]
            )
    end.

%% Worklist fixed-point verifier for one lowered x86-64 AIR MIR function, checking CFG safety, R1-R4 GC/ABI invariants, fixnum edges, catch-ret unwinds, and catch edges.
% -spec xav_amir_wl_loop(xai_int_list(), integer(), xai_int_list_map(), xai_inst_vec(), list(), xai_str_int_map(), xai_state_map(), string(), any(), list(), xai_str_set(), integer()) -> any().
xav_amir_wl_loop(Wl, Nb, Bmap, Imap, Llist, L2b, InStates, FnName, MetaNgc, RtTbls, CodeLbls, Steps) ->
    case (Wl =:= nil orelse Wl =:= []) of
        true -> {values, true, "OK"};
        false -> case (Steps =< 0) of
            true -> {values, nil, (FnName ++ ": AIR MIR CFG verifier exceeded iteration bound")};
            false -> B = al_car(Wl),
            Rem = al_cdr(Wl),
            Br = maps:get(B, Bmap, nil),
            S = al_nth(0, Br),
            E = al_nth(1, Br),
            {values, Succs, IsJtbl, FallErr} = xav_amir_block_succs(B, Nb, Bmap, Imap, Llist, L2b, FnName),
            case (not (FallErr =:= nil orelse FallErr =:= [])) of
                true -> {values, nil, FallErr};
                false ->
                    {values, OkB, OutSt, Cedges, ErrB} = xav_amir_exec_blk(
                        S,
                        E,
                        Imap,
                        maps:get(B, InStates, nil),
                        FnName,
                        MetaNgc,
                        IsJtbl,
                        L2b,
                        RtTbls,
                        CodeLbls,
                        nil,
                        nil,
                        0,
                        0,
                        0
                    ),
                    case (OkB =:= nil orelse OkB =:= []) of
                        true -> {values, nil, ErrB};
                        false ->
                            {values, FxBlk, FxMask} = xav_fx_guard_edge(Imap, S, E, L2b, al_wrap((B + 1))),
                            CatchFallP = xav_amir_fallthrough_catch_ptr_p(Imap, S, E),
                            MvFallP = xav_amir_fallthrough_mv_marker_p(Imap, S, E, L2b, al_wrap((B + 1))),
                            AllEdges = xav_append_fast(
                                xav_amir_make_edges_fx(Succs, OutSt, al_wrap((B + 1)), FxBlk, FxMask, CatchFallP, MvFallP, nil),
                                Cedges
                            ),
                            {values, OkP, Is2, Wl2, ErrP} = xav_amir_prop_edges(AllEdges, InStates, Rem, FnName),
                            case (OkP =:= nil orelse OkP =:= []) of
                                true -> {values, nil, ErrP};
                                false ->
                                    xav_amir_wl_loop(
                                        Wl2,
                                        Nb,
                                        Bmap,
                                        Imap,
                                        Llist,
                                        L2b,
                                        Is2,
                                        FnName,
                                        MetaNgc,
                                        RtTbls,
                                        CodeLbls,
                                        al_wrap((Steps - 1))
                                    )
                            end
                    end
            end
        end
    end.

%% Check entry stack guard (70 11 504) (22 4 11) (5 "be" "rt_sb_stack_err")
% -spec xav_amir_has_guard_p(list()) -> boolean().
xav_amir_has_guard_p(Insts) ->
    case (Insts =:= nil orelse Insts =:= []) of
        true -> nil;
        false -> case (al_pairp(al_cdr(Insts)) andalso
            al_pairp(al_cdr(al_cdr(Insts))) andalso
            (al_car(Insts) =:= [70, 11, 504]) andalso
            (al_nth(1, Insts) =:= [22, 4, 11]) andalso
            (al_nth(2, Insts) =:= [5, "be", "rt_sb_stack_err"])) of
            true -> true;
            false -> xav_amir_has_guard_p(al_cdr(Insts))
        end
    end.

%% Verify one AIR-lowered x86-64 MIR function entry: (fn-lbl meta-ngc tot-bytes noguard-p insts)
% -spec xav_amir_verify_fn(any(), xai_str_set(), list(), xai_str_set()) -> any().
xav_amir_verify_fn(Fent, FnEntries, RtTbls, CodeLbls) ->
    case (not ((is_list(Fent) andalso Fent =/= []) andalso (xav_list_len(Fent) =:= 5))) of
        true -> {values, nil, "malformed AIR MIR function entry", 0};
        false ->
            FnName = al_str(al_nth(0, Fent)),
            MetaNgc = al_nth(1, Fent),
            NoguardP = al_nth(3, Fent),
            Insts = al_nth(4, Fent),
            case ((Insts =:= nil orelse Insts =:= []) orelse
                (xav_list_len(Insts) < 1) orelse
                (not al_pairp(al_car(Insts))) orelse
                (not (al_car(al_car(Insts)) =:= 0))) of
                true -> {values, nil, (FnName ++ ": AIR MIR function must start with (0 fn-lbl)"), 0};
                false -> case ((NoguardP =:= nil orelse NoguardP =:= []) andalso (not al_truthy(xav_amir_has_guard_p(Insts)))) of
                    true -> {values, nil, (FnName ++ ": missing entry stack guard (gs:[504])"), 0};
                    false -> LocalLbls = xav_collect_labels_loop(Insts, #{}),
                    Berr = xav_amir_check_bounds_loop(Insts, 0, FnName, LocalLbls, FnEntries),
                    case (not (Berr =:= nil orelse Berr =:= [])) of
                        true -> {values, nil, Berr, 0};
                        false ->
                            IdxRes = xav_index_fn(Insts),
                            N = al_nth(0, IdxRes),
                            Imap = al_nth(1, IdxRes),
                            L2i = al_nth(2, IdxRes),
                            Llist = al_nth(3, IdxRes),
                            Bstarts = al_nth(4, IdxRes),
                            BlkRes = xav_build_blocks_loop(0, N, Bstarts, 0, 0, #{}, #{}),
                            Nb = al_nth(0, BlkRes),
                            Bmap = al_nth(1, BlkRes),
                            I2b = al_nth(2, BlkRes),
                            L2b = xav_map_lbls_to_blks(maps:keys(L2i), L2i, I2b, #{}),
                            In0 = al_put(#{}, 0, xav_amir_entry_st()),
                            {values, Ok, Msg} = xav_amir_wl_loop([0], Nb, Bmap, Imap, Llist, L2b, In0, FnName, MetaNgc, RtTbls, CodeLbls, 40000),
                            case al_truthy(Ok) of
                                true -> {values, true, "OK", N};
                                false -> {values, nil, Msg, N}
                            end
                    end
                end
            end
    end.

%% Build the set of all defined function entry labels in a MIR dump so direct call/tailcall targets can be validated.
% -spec xav_amir_collect_entries(list(), xai_str_set()) -> xai_str_set().
xav_amir_collect_entries(Fents, M) ->
    case (Fents =:= nil orelse Fents =:= []) of
        true -> M;
        false ->
            Fe = al_car(Fents),
            Nm = case (is_list(Fe) andalso Fe =/= []) of
                true -> al_str(al_nth(0, Fe));
                false -> nil
            end,
            xav_amir_collect_entries(
                al_cdr(Fents),
                case (Nm =:= nil orelse Nm =:= []) of
                    true -> M;
                    false -> al_put(M, xav_lbl_key(Nm), true)
                end
            )
    end.

%% Verify every lowered x86-64 MIR function in a module dump, accumulating total function and instruction counts.
% -spec xav_amir_verify_fns_loop(list(), xai_str_set(), list(), xai_str_set(), integer(), integer()) -> any().
xav_amir_verify_fns_loop(Fents, FnEntries, RtTbls, CodeLbls, Nf, Ni) ->
    case (Fents =:= nil orelse Fents =:= []) of
        true -> {values, true, "OK", Nf, Ni};
        false ->
            {values, Ok, Msg, Cnt} = xav_amir_verify_fn(al_car(Fents), FnEntries, RtTbls, CodeLbls),
            case (Ok =:= nil orelse Ok =:= []) of
                true -> {values, nil, Msg, Nf, Ni};
                false ->
                    xav_amir_verify_fns_loop(
                        al_cdr(Fents),
                        FnEntries,
                        RtTbls,
                        CodeLbls,
                        al_wrap((Nf + 1)),
                        al_wrap((Ni + Cnt))
                    )
            end
    end.

%% Verify either an (air-module ...) OR a full (xa-air-mir-dump ...) using pre-built runtime tables.
% -spec xav_verify_air_form_rt(any(), list()) -> any().
xav_verify_air_form_rt(Form, RtTbls) ->
    case (not (is_list(Form) andalso Form =/= [])) of
        true -> {values, nil, "AIR dump root must be a list", 0, 0, 0};
        false -> case (xav_air_id(al_car(Form)) =:= "air-module") of
            true -> {values, Ok, Msg, Nf} = xav_air_verify_mod(Form),
            {values, Ok, Msg, Nf, 0, 0};
            false -> case (xav_air_id(al_car(Form)) =:= "xa-air-mir-dump") of
                true -> case (not (xav_list_len(Form) =:= 5)) of
                    true -> {values, nil, "malformed xa-air-mir-dump (expected 5 elements)", 0, 0, 0};
                    false ->
                        Mode = al_nth(1, Form),
                        Hmod = al_nth(2, Form),
                        Lmod = al_nth(3, Form),
                        MirFns = al_nth(4, Form),
                        {values, OkH, MsgH, NfH} = case (Hmod =:= nil orelse Hmod =:= []) of
                            true -> {values, true, "OK", 0};
                            false -> xav_air_verify_mod(Hmod)
                        end,
                        case (OkH =:= nil orelse OkH =:= []) of
                            true -> {values, nil, ("[" ++ al_str(Mode) ++ " AIR-H] " ++ MsgH), 0, 0, 0};
                            false ->
                                {values, OkL, MsgL, NfL} = case (Lmod =:= nil orelse Lmod =:= []) of
                                    true -> {values, true, "OK", 0};
                                    false -> xav_air_verify_mod(Lmod)
                                end,
                                case (OkL =:= nil orelse OkL =:= []) of
                                    true -> {values, nil, ("[" ++ al_str(Mode) ++ " AIR-L] " ++ MsgL), NfH, 0, 0};
                                    false -> case ((not (MirFns =:= nil orelse MirFns =:= [])) andalso (xav_list_len(MirFns) < 0)) of
                                        true -> {values, nil, ("[" ++ al_str(Mode) ++ " MIR] malformed mir-fns list (dotted tail)"), al_wrap((NfH + NfL)), 0, 0};
                                        false -> FnEntries = xav_amir_collect_entries(MirFns, #{}),
                                        CodeLbls = xav_amir_collect_code_lbls(MirFns, #{}),
                                        {values, OkM, MsgM, MFns, MInsts} = case (MirFns =:= nil orelse MirFns =:= []) of
                                            true -> {values, true, "OK", 0, 0};
                                            false -> xav_amir_verify_fns_loop(MirFns, FnEntries, RtTbls, CodeLbls, 0, 0)
                                        end,
                                        case (OkM =:= nil orelse OkM =:= []) of
                                            true -> {values, nil, ("[" ++ al_str(Mode) ++ " MIR] " ++ MsgM), al_wrap((NfH + NfL)), MFns, MInsts};
                                            false -> {values, true, "OK", al_wrap((NfH + NfL)), MFns, MInsts}
                                        end
                                    end
                                end
                        end
                end;
                false -> {values, nil, ("unknown AIR dump head: " ++ al_str(al_car(Form))), 0, 0, 0}
            end
        end
    end.

%% Verify either an (air-module ...) OR a full (xa-air-mir-dump mode air-h air-l mir-fns)
%% Returns (values ok-p msg air-fns mir-fns mir-insts)
xav_verify_air_form(Form) ->
    xav_verify_air_form_rt(Form, xav_make_rt_tables()).

%% Read, parse via try-parse-lisp, and verify an `.airdump` S-expression file using pre-built runtime tables.
% !caps: (!fs-ro !try)
% -spec xav_verify_air_file_rt(string(), list()) -> any().
xav_verify_air_file_rt(AirPath, RtTbls) ->
    case (not al_truthy(xav_file_exists_p(AirPath))) of
        true -> {values, nil, ("AIR file not found: " ++ AirPath), 0, 0, 0};
        false ->
            Rf = al_try(fun() -> read_file(AirPath) end),
            case (not ((is_tuple(Rf) andalso element(1, Rf) =:= al_vec) andalso (al_at(Rf, 0) =:= ok))) of
                true -> {values, nil, ("AIR parse error in " ++ AirPath ++ ": " ++ al_str(al_at(Rf, 1))), 0, 0, 0};
                false ->
                    Pr = al_try_parse_lisp(al_at(Rf, 1)),
                    case (not ((is_tuple(Pr) andalso element(1, Pr) =:= al_vec) andalso (al_at(Pr, 0) =:= ok))) of
                        true -> {values, nil, ("AIR parse error in " ++ AirPath ++ ": " ++ al_str(al_at(Pr, 1))), 0, 0, 0};
                        false ->
                            Forms = al_at(Pr, 1),
                            case (Forms =:= nil orelse Forms =:= []) of
                                true -> {values, nil, ("empty AIR file: " ++ AirPath), 0, 0, 0};
                                false -> xav_verify_air_form_rt(al_car(Forms), RtTbls)
                            end
                    end
            end
    end.

%% Read, parse, and verify an `.airdump` S-expression file containing AIR-H, AIR-L, and lowered x86-64 MIR.
% !caps: (!fs-ro !try)
% -spec xav_verify_air_file(string()) -> any().
xav_verify_air_file(AirPath) ->
    xav_verify_air_file_rt(AirPath, xav_make_rt_tables()).

%% Dump `-O2` AIR-H/AIR-L/MIR (running GC slot counts, xa-be-x64-gcd) for one source and verify it with pre-built
%% runtime tables, like xav-verify-lisp-air-rt.
% !caps: (!fs-ro !exec !try)
% -spec xav_verify_lisp_air_o2_rt(string(), string(), string(), string(), list()) -> any().
xav_verify_lisp_air_o2_rt(Comp, LispPath, Td, Tag, RtTbls) ->
    Ap = xav_path_join(Td, (Tag ++ ".airdump")),
    {values, OkD, MsgD} = xav_run_cmd(
        [Comp, "--call", "xa-dump-air-mir-o2-to", "--aln-file-arg", LispPath, "--arg", Ap],
        ("dump-air-o2 " ++ Tag)
    ),
    case (OkD =:= nil orelse OkD =:= []) of
        true -> {values, nil, MsgD, 0, 0, 0};
        false -> xav_verify_air_file_rt(Ap, RtTbls)
    end.

%% Dump and verify a `.aln` source file under AIR or M4b using pre-built runtime tables.
% !caps: (!fs-ro !exec !try)
% -spec xav_verify_lisp_air_rt(string(), string(), string(), string(), boolean(), list()) -> any().
xav_verify_lisp_air_rt(Comp, LispPath, Td, Tag, M4bP, RtTbls) ->
    Ap = xav_path_join(Td, (Tag ++ ".airdump")),
    FnName = case al_truthy(M4bP) of
        true -> "xa-dump-air-m4b-mir-to";
        false -> "xa-dump-air-mir-to"
    end,
    {values, OkD, MsgD} = xav_run_cmd([Comp, "--call", FnName, "--aln-file-arg", LispPath, "--arg", Ap], ("dump-air " ++ Tag)),
    case (OkD =:= nil orelse OkD =:= []) of
        true -> {values, nil, MsgD, 0, 0, 0};
        false -> xav_verify_air_file_rt(Ap, RtTbls)
    end.

%% Compile a `.aln` source file through the compiler's AIR or M4b dump entrypoint into a temporary `.airdump` and run the full AIR+MIR verifier on it.
% !caps: (!fs-ro !exec !try)
% -spec xav_verify_lisp_air(string(), string(), string(), string(), boolean()) -> any().
xav_verify_lisp_air(Comp, LispPath, Td, Tag, M4bP) ->
    xav_verify_lisp_air_rt(Comp, LispPath, Td, Tag, M4bP, xav_make_rt_tables()).

%% Helper for AIR negative MIR cases: wraps insts in (xa-air-mir-dump "neg" nil nil ((fn-lbl meta-ngc 80 t insts)))
% @macro
xav_amir_neg(Name, FnLbl, MetaNgc, Noguard, Insts) ->
    [cons, Name, [list, [quote, 'xa-air-mir-dump'], "neg", nil, nil, [list, [list, FnLbl, MetaNgc, 80, Noguard, ([list] ++ Insts)]]]].

%% Return the built-in suite of fault-injected AIR-H/AIR-L (CFG, dominance, Rule P1) and lowered x86-64 MIR (R1-R4, laundering, jump-table) negative test cases.
xav_air_negative_tests() ->
    [
        ["air-neg-missing-term" | [
            'air-module',
            m,
            [func, f, [[x, val]], '->', [val], [block, entry, [[x, val]], ['=', [v0, i64], ['l.val.bits', x]]]]
        ]],
        ["air-neg-mid-block-term" | [
            'air-module',
            m,
            [
                func,
                f,
                [[x, val]],
                '->',
                [val],
                [block, entry, [[x, val]], [ret, x], ['=', [v0, i64], ['l.val.bits', x]], [ret, x]]
            ]
        ]],
        ["air-neg-bad-jump-target" | [
            'air-module',
            m,
            [func, f, [[x, val]], '->', [val], [block, entry, [[x, val]], [jump, nonexistent_blk]]]
        ]],
        ["air-neg-bad-br-target" | [
            'air-module',
            m,
            [
                func,
                f,
                [[x, val]],
                '->',
                [val],
                [block, entry, [[x, val]], ['=', [c, b1], ['l.eq', [i, 1], [i, 1]]], [br, c, ok_blk, missing_else]],
                [block, ok_blk, nil, [ret, x]]
            ]
        ]],
        ["air-neg-bad-block-arity" | [
            'air-module',
            m,
            [
                func,
                f,
                [[x, val]],
                '->',
                [val],
                [block, entry, [[x, val]], [jump, join, x, x]],
                [block, join, [[y, val]], [ret, y]]
            ]
        ]],
        ["air-neg-dup-ssa-def" | [
            'air-module',
            m,
            [
                func,
                f,
                [[x, val]],
                '->',
                [val],
                [
                    block,
                    entry,
                    [[x, val]],
                    ['=', [v0, i64], ['l.val.bits', x]],
                    ['=', [v0, i64], ['l.add', v0, [i, 1]]],
                    [ret, x]
                ]
            ]
        ]],
        ["air-neg-undef-ssa-use" | [
            'air-module',
            m,
            [
                func,
                f,
                [[x, val]],
                '->',
                [val],
                [block, entry, [[x, val]], ['=', [v0, i64], ['l.add', ghost_var, [i, 1]]], [ret, x]]
            ]
        ]],
        ["air-neg-non-dom-use" | [
            'air-module',
            m,
            [
                func,
                f,
                [[x, val]],
                '->',
                [val],
                [block, entry, [[x, val]], ['=', [c, b1], ['l.eq', [i, 1], [i, 1]]], [br, c, left, right]],
                [block, left, nil, ['=', [lv, i64], ['l.val.bits', x]], [jump, merge]],
                [block, right, nil, [jump, merge]],
                [block, merge, nil, ['=', [bad, i64], ['l.add', lv, [i, 1]]], [ret, x]]
            ]
        ]],
        ["air-neg-p1-ptr-across-safepoint" | [
            'air-module',
            m,
            [
                func,
                f,
                [[x, val]],
                '->',
                [val],
                [
                    block,
                    entry,
                    [[x, val]],
                    ['=', [p, ptr], ['l.addr', x]],
                    ['=', [r, val], ['call.rt', [sym, rt_b_cons], x, x]],
                    ['=', [w, i64], ['l.load', [type, i64], p, [i, 0]]],
                    [ret, r]
                ]
            ]
        ]],
        ["air-neg-p1-untagged-alloc" | [
            'air-module',
            m,
            [
                func,
                f,
                [[x, val]],
                '->',
                [val],
                [
                    block,
                    entry,
                    [[x, val]],
                    ['=', [p, ptr], ['l.alloc', [i, 24], [i, 0]]],
                    ['=', [r, val], ['call.rt', [sym, rt_b_cons], x, x]],
                    [ret, r]
                ]
            ]
        ]],
        ["air-neg-p1-ptr-passed-to-call" | [
            'air-module',
            m,
            [
                func,
                f,
                [[x, val]],
                '->',
                [val],
                [
                    block,
                    entry,
                    [[x, val]],
                    ['=', [p, ptr], ['l.addr', x]],
                    ['=', [r, val], ['call.rt', [sym, rt_b_print], p]],
                    [ret, r]
                ]
            ]
        ]],
        ["air-neg-p1-ptr-tailcall" | [
            'air-module',
            m,
            [
                func,
                f,
                [[x, val]],
                '->',
                [val],
                [block, entry, [[x, val]], ['=', [p, ptr], ['l.addr', x]], ['tailcall.rt', [sym, rt_b_print], p]]
            ]
        ]],
        ["air-neg-p1-lying-callee-attrs" | [
            'air-module',
            m,
            [
                func,
                g,
                [[x, val]],
                '->',
                [val],
                [block, entry, [[x, val]], ['=', [c, val], ['h.cons', x, x]], [ret, c]]
            ],
            [
                func,
                f,
                [[x, val]],
                '->',
                [val],
                [
                    block,
                    entry,
                    [[x, val]],
                    ['=', [p, ptr], ['l.addr', x]],
                    ['=', [r, val], [call, [sym, g], x]],
                    ['=', [w, i64], ['l.load', [type, i64], p, [i, 0]]],
                    [ret, r]
                ]
            ]
        ]],
        xav_amir_neg("air-mir-neg-fallthrough-eof", "xfn_aneg12", 0, true, [0, "xfn_aneg12"], [4, 0, 8]),
        xav_amir_neg(
            "air-mir-neg-bad-jmp-target",
            "xfn_aneg13",
            0,
            true,
            [0, "xfn_aneg13"],
            [7, 9999],
            [21]
        ),
        xav_amir_neg("air-mir-neg-missing-guard", "xfn_aneg14", 0, nil, [0, "xfn_aneg14"], [4, 0, 8], [21]),
        xav_amir_neg(
            "air-mir-neg-stack-merge",
            "xfn_aneg15",
            0,
            true,
            [0, "xfn_aneg15"],
            [10, 7, 0],
            [5, "e", 1],
            [18, 0],
            [0, 1],
            [21]
        ),
        xav_amir_neg(
            "air-mir-neg-r1-raw-gc-slot",
            "xfn_aneg16",
            2,
            true,
            [0, "xfn_aneg16"],
            [18, 5],
            [1, 5, 4],
            [20, 2],
            [18, 3],
            [20, 7],
            [12, 4, 64],
            [92, 0, 7],
            [93, 0, 0],
            [3, 5, -24, 0],
            [9, "rt_b_cons"],
            [2, 3, 5, -16],
            [1, 4, 5],
            [19, 5],
            [21]
        ),
        xav_amir_neg(
            "air-mir-neg-r1-raw-root-reg",
            "xfn_aneg17",
            1,
            true,
            [0, "xfn_aneg17"],
            [18, 5],
            [1, 5, 4],
            [20, 1],
            [18, 3],
            [12, 4, 64],
            [140, "e", 3],
            [9, "rt_b_cons"],
            [2, 3, 5, -16],
            [1, 4, 5],
            [19, 5],
            [21]
        ),
        xav_amir_neg(
            "air-mir-neg-r2-float-in-gc",
            "xfn_aneg18",
            2,
            true,
            [0, "xfn_aneg18"],
            [18, 5],
            [1, 5, 4],
            [20, 2],
            [18, 3],
            [20, 7],
            [12, 4, 64],
            [92, 0, 7],
            [96, 5, -24, 0],
            [2, 3, 5, -16],
            [1, 4, 5],
            [19, 5],
            [21]
        ),
        xav_amir_neg(
            "air-mir-neg-r3-dirty-rbx",
            "xfn_aneg19",
            1,
            true,
            [0, "xfn_aneg19"],
            [18, 5],
            [1, 5, 4],
            [20, 1],
            [18, 3],
            [12, 4, 64],
            [4, 3, 16],
            [1, 4, 5],
            [19, 5],
            [21]
        ),
        xav_amir_neg(
            "air-mir-neg-r3-write-retaddr",
            "xfn_aneg20",
            1,
            true,
            [0, "xfn_aneg20"],
            [18, 5],
            [1, 5, 4],
            [20, 1],
            [18, 3],
            [12, 4, 64],
            [4, 0, 0],
            [3, 5, 8, 0],
            [2, 3, 5, -16],
            [1, 4, 5],
            [19, 5],
            [21]
        ),
        xav_amir_neg(
            "air-mir-neg-r4-unframed-gc",
            "xfn_aneg21",
            0,
            true,
            [0, "xfn_aneg21"],
            [12, 4, 8],
            [9, "rt_b_cons"],
            [11, 4, 8],
            [21]
        ),
        xav_amir_neg(
            "air-mir-neg-r4-nslots-oob",
            "xfn_aneg22",
            40,
            true,
            [0, "xfn_aneg22"],
            [18, 5],
            [1, 5, 4],
            [20, 40],
            [18, 3],
            [9, "rt_b_cons"],
            [2, 3, 5, -16],
            [1, 4, 5],
            [19, 5],
            [21]
        ),
        xav_amir_neg(
            "air-mir-neg-launder-shr8-sub8",
            "xfn_aneg23",
            2,
            true,
            [0, "xfn_aneg23"],
            [18, 5],
            [1, 5, 4],
            [20, 2],
            [18, 3],
            [20, 7],
            [12, 4, 64],
            [2, 0, 7, 0],
            [35, 0, 8],
            [12, 0, 8],
            [3, 5, -24, 0],
            [9, "rt_b_cons"],
            [2, 3, 5, -16],
            [1, 4, 5],
            [19, 5],
            [21]
        ),
        xav_amir_neg(
            "air-mir-neg-launder-nil-imul",
            "xfn_aneg24",
            2,
            true,
            [0, "xfn_aneg24"],
            [18, 5],
            [1, 5, 4],
            [20, 2],
            [18, 3],
            [20, 7],
            [12, 4, 64],
            [4, 0, 7],
            [4, 11, 2],
            [37, 0, 11],
            [3, 5, -24, 0],
            [9, "rt_b_cons"],
            [2, 3, 5, -16],
            [1, 4, 5],
            [19, 5],
            [21]
        ),
        xav_amir_neg(
            "air-mir-neg-jtbl-clobber-spoof",
            "xfn_aneg25",
            1,
            true,
            [0, "xfn_aneg25"],
            [18, 5],
            [1, 5, 4],
            [20, 1],
            [18, 3],
            [12, 4, 64],
            [15, 11, "xjtbl_0"],
            [44, 11, 11, 0],
            [4, 11, 12345],
            [60, 11],
            [0, "xjta_0"],
            [2, 3, 5, -16],
            [1, 4, 5],
            [19, 5],
            [21]
        ),
        xav_amir_neg(
            "air-mir-neg-fx-guard-self-fallthrough",
            "xfn_aneg26",
            2,
            true,
            [0, "xfn_aneg26"],
            [18, 5],
            [1, 5, 4],
            [20, 2],
            [18, 3],
            [20, 7],
            [12, 4, 64],
            [4, 0, 7],
            [1, 11, 0],
            [31, 11, 7],
            [28, 11, 11],
            [5, "ne", 1],
            [0, 1],
            [4, 11, 2],
            [37, 0, 11],
            [3, 5, -24, 0],
            [9, "rt_b_cons"],
            [2, 3, 5, -16],
            [1, 4, 5],
            [19, 5],
            [21]
        ),
        xav_amir_neg(
            "air-mir-neg-r1-atomic-gc-slot",
            "xfn_aneg27",
            2,
            true,
            [0, "xfn_aneg27"],
            [18, 5],
            [1, 5, 4],
            [20, 2],
            [18, 3],
            [20, 7],
            [12, 4, 64],
            [4, 0, 1],
            [72, 5, -24, 0],
            [9, "rt_b_cons"],
            [2, 3, 5, -16],
            [1, 4, 5],
            [19, 5],
            [21]
        ),
        xav_amir_neg(
            "air-mir-neg-hdr-mask-rbp-launder",
            "xfn_aneg28",
            2,
            true,
            [0, "xfn_aneg28"],
            [18, 5],
            [1, 5, 4],
            [20, 2],
            [18, 3],
            [20, 7],
            [12, 4, 64],
            [2, 0, 5, -1],
            [35, 0, 8],
            [12, 0, 8],
            [3, 5, -24, 0],
            [9, "rt_b_cons"],
            [2, 3, 5, -16],
            [1, 4, 5],
            [19, 5],
            [21]
        ),
        xav_amir_neg(
            "air-mir-neg-nongc-call-clobbers-r12b",
            "xfn_aneg29",
            2,
            true,
            [0, "xfn_aneg29"],
            [18, 5],
            [1, 5, 4],
            [20, 2],
            [18, 3],
            [20, 7],
            [12, 4, 64],
            [14, 10, 12, 16],
            [9, "rt_b_equal"],
            [1, 12, 10],
            [2, 3, 5, -16],
            [1, 4, 5],
            [19, 5],
            [21]
        ),
        xav_amir_neg(
            "air-mir-neg-nongc-call-clobbers-amask",
            "xfn_aneg30",
            2,
            true,
            [0, "xfn_aneg30"],
            [18, 5],
            [1, 5, 4],
            [20, 2],
            [18, 3],
            [20, 7],
            [12, 4, 64],
            [1, 10, 12],
            [9, "rt_b_equal"],
            [11, 10, 1],
            [3, 5, -24, 10],
            [9, "rt_b_cons"],
            [2, 3, 5, -16],
            [1, 4, 5],
            [19, 5],
            [21]
        ),
        xav_amir_neg(
            "air-mir-neg-call-clobbered-rcx-gc-slot",
            "xfn_aneg31",
            2,
            true,
            [0, "xfn_aneg31"],
            [18, 5],
            [1, 5, 4],
            [20, 2],
            [18, 3],
            [20, 7],
            [12, 4, 64],
            [9, "rt_b_cons"],
            [3, 5, -24, 1],
            [9, "rt_b_cons"],
            [2, 3, 5, -16],
            [1, 4, 5],
            [19, 5],
            [21]
        ),
        xav_amir_neg(
            "air-mir-neg-lea-neg-r12-rewind",
            "xfn_aneg32",
            2,
            true,
            [0, "xfn_aneg32"],
            [18, 5],
            [1, 5, 4],
            [20, 2],
            [18, 3],
            [20, 7],
            [12, 4, 64],
            [14, 10, 12, -4096],
            [14, 12, 10, 8],
            [2, 3, 5, -16],
            [1, 4, 5],
            [19, 5],
            [21]
        ),
        xav_amir_neg(
            "air-mir-neg-r5-8-add-rsp-smash",
            "xfn_aneg33",
            2,
            true,
            [0, "xfn_aneg33"],
            [18, 5],
            [1, 5, 4],
            [20, 2],
            [18, 3],
            [20, 7],
            [12, 4, 64],
            [11, 4, 88],
            [20, 999999],
            [12, 4, 80],
            [9, "rt_b_cons"],
            [2, 3, 5, -16],
            [1, 4, 5],
            [19, 5],
            [21]
        ),
        xav_amir_neg(
            "air-mir-neg-r5-9-corrupt-gc-ptr",
            "xfn_aneg34",
            2,
            true,
            [0, "xfn_aneg34"],
            [18, 5],
            [1, 5, 4],
            [20, 2],
            [18, 3],
            [20, 7],
            [12, 4, 64],
            [4, 0, 0],
            [11, 0, 1],
            [3, 5, -24, 0],
            [9, "rt_b_cons"],
            [2, 3, 5, -16],
            [1, 4, 5],
            [19, 5],
            [21]
        ),
        xav_amir_neg(
            "air-mir-neg-r5-9-codeptr-gc",
            "xfn_aneg35",
            2,
            true,
            [0, "xfn_aneg35"],
            [18, 5],
            [1, 5, 4],
            [20, 2],
            [18, 3],
            [20, 7],
            [12, 4, 64],
            [15, 0, "xfn_aneg35"],
            [3, 5, -24, 0],
            [9, "rt_b_cons"],
            [2, 3, 5, -16],
            [1, 4, 5],
            [19, 5],
            [21]
        ),
        xav_amir_neg(
            "air-mir-neg-rev-h1-epilogue-add-rsp-rbp",
            "xfn_aneg36",
            1,
            true,
            [0, "xfn_aneg36"],
            [18, 5],
            [1, 5, 4],
            [20, 1],
            [18, 3],
            [12, 4, 64],
            [2, 3, 5, -16],
            [1, 4, 5],
            [11, 4, 8],
            [18, 0],
            [19, 5],
            [21]
        ),
        xav_amir_neg(
            "air-mir-neg-rev-h1-preframe-pop-rbp",
            "xfn_aneg37",
            0,
            true,
            [0, "xfn_aneg37"],
            [18, 5],
            [19, 0],
            [18, 0],
            [19, 5],
            [21]
        ),
        xav_amir_neg(
            "air-mir-neg-rev-h3-and-ri-tag-forge",
            "xfn_aneg38",
            2,
            true,
            [0, "xfn_aneg38"],
            [18, 5],
            [1, 5, 4],
            [20, 2],
            [18, 3],
            [20, 7],
            [12, 4, 64],
            [4, 0, 7],
            [31, 0, 1],
            [3, 5, -24, 0],
            [9, "rt_b_cons"],
            [2, 3, 5, -16],
            [1, 4, 5],
            [19, 5],
            [21]
        ),
        xav_amir_neg(
            "air-mir-neg-rev-h3-not-r-tag-forge",
            "xfn_aneg39",
            2,
            true,
            [0, "xfn_aneg39"],
            [18, 5],
            [1, 5, 4],
            [20, 2],
            [18, 3],
            [20, 7],
            [12, 4, 64],
            [4, 0, 8],
            [62, 0],
            [3, 5, -24, 0],
            [9, "rt_b_cons"],
            [2, 3, 5, -16],
            [1, 4, 5],
            [19, 5],
            [21]
        ),
        xav_amir_neg(
            "air-mir-neg-rev-h3-neg-nil-tag-forge",
            "xfn_aneg40",
            2,
            true,
            [0, "xfn_aneg40"],
            [18, 5],
            [1, 5, 4],
            [20, 2],
            [18, 3],
            [20, 7],
            [12, 4, 64],
            [4, 0, 7],
            [61, 0],
            [3, 5, -24, 0],
            [9, "rt_b_cons"],
            [2, 3, 5, -16],
            [1, 4, 5],
            [19, 5],
            [21]
        ),
        xav_amir_neg(
            "air-mir-neg-rev-h3-lea-sib-nil-forge",
            "xfn_aneg41",
            2,
            true,
            [0, "xfn_aneg41"],
            [18, 5],
            [1, 5, 4],
            [20, 2],
            [18, 3],
            [20, 7],
            [12, 4, 64],
            [4, 0, 7],
            [148, 0, 0, 0, 0, 0],
            [3, 5, -24, 0],
            [9, "rt_b_cons"],
            [2, 3, 5, -16],
            [1, 4, 5],
            [19, 5],
            [21]
        ),
        xav_amir_neg(
            "air-mir-neg-rev-m2-xstr-code-lbl",
            "xfn_aneg42",
            2,
            true,
            [0, "xfn_aneg42"],
            [18, 5],
            [1, 5, 4],
            [20, 2],
            [18, 3],
            [20, 7],
            [12, 4, 64],
            [0, "xstr_mir_code"],
            [15, 0, "xstr_mir_code"],
            [11, 0, 2],
            [3, 5, -24, 0],
            [9, "rt_b_cons"],
            [2, 3, 5, -16],
            [1, 4, 5],
            [19, 5],
            [21]
        ),
        xav_amir_neg(
            "air-mir-neg-gcd-count-covers-uninit",
            "xfn_aneg43",
            4,
            true,
            [0, "xfn_aneg43"],
            [18, 5],
            [1, 5, 4],
            [20, 3],
            [18, 3],
            [18, 14],
            [18, 15],
            [12, 4, 16],
            [142, 5, -8, 4],
            [4, 7, 8],
            [4, 6, 7],
            [9, "rt_b_cons"],
            [2, 15, 5, -32],
            [2, 14, 5, -24],
            [2, 3, 5, -16],
            [1, 4, 5],
            [19, 5],
            [21]
        ),
        xav_amir_neg(
            "air-mir-neg-gcd-count-covers-stale",
            "xfn_aneg44",
            4,
            true,
            [0, "xfn_aneg44"],
            [18, 5],
            [1, 5, 4],
            [20, 3],
            [18, 3],
            [18, 14],
            [18, 15],
            [12, 4, 16],
            [4, 0, 8],
            [3, 5, -40, 0],
            [4, 7, 8],
            [4, 6, 7],
            [9, "rt_b_cons"],
            [142, 5, -8, 4],
            [9, "rt_b_cons"],
            [2, 15, 5, -32],
            [2, 14, 5, -24],
            [2, 3, 5, -16],
            [1, 4, 5],
            [19, 5],
            [21]
        ),
        xav_amir_neg(
            "air-mir-neg-gcd-count-below-roots",
            "xfn_aneg45",
            4,
            true,
            [0, "xfn_aneg45"],
            [18, 5],
            [1, 5, 4],
            [20, 3],
            [18, 3],
            [18, 14],
            [18, 15],
            [12, 4, 16],
            [142, 5, -8, 2],
            [2, 15, 5, -32],
            [2, 14, 5, -24],
            [2, 3, 5, -16],
            [1, 4, 5],
            [19, 5],
            [21]
        ),
        xav_amir_neg(
            "air-mir-neg-gcd-live-slot-uncounted",
            "xfn_aneg46",
            4,
            true,
            [0, "xfn_aneg46"],
            [18, 5],
            [1, 5, 4],
            [20, 3],
            [18, 3],
            [18, 14],
            [18, 15],
            [12, 4, 16],
            [4, 7, 8],
            [4, 6, 7],
            [9, "rt_b_cons"],
            [3, 5, -40, 0],
            [4, 7, 8],
            [4, 6, 7],
            [9, "rt_b_cons"],
            [2, 0, 5, -40],
            [2, 15, 5, -32],
            [2, 14, 5, -24],
            [2, 3, 5, -16],
            [1, 4, 5],
            [19, 5],
            [21]
        ),
        xav_amir_neg(
            "air-mir-neg-gcd-read-never-written",
            "xfn_aneg47",
            4,
            true,
            [0, "xfn_aneg47"],
            [18, 5],
            [1, 5, 4],
            [20, 3],
            [18, 3],
            [18, 14],
            [18, 15],
            [12, 4, 16],
            [2, 0, 5, -40],
            [2, 15, 5, -32],
            [2, 14, 5, -24],
            [2, 3, 5, -16],
            [1, 4, 5],
            [19, 5],
            [21]
        ),
        xav_amir_neg(
            "air-mir-neg-gcd-merge-raw-in-scanned-slot",
            "xfn_aneg48",
            4,
            true,
            [0, "xfn_aneg48"],
            [18, 5],
            [1, 5, 4],
            [20, 3],
            [18, 3],
            [18, 14],
            [18, 15],
            [12, 4, 16],
            [142, 5, -40, 7],
            [10, 7, 0],
            [5, "e", 1],
            [142, 5, -8, 4],
            [0, 1],
            [4, 0, 1],
            [3, 5, -40, 0],
            [4, 7, 8],
            [4, 6, 7],
            [9, "rt_b_cons"],
            [2, 15, 5, -32],
            [2, 14, 5, -24],
            [2, 3, 5, -16],
            [1, 4, 5],
            [19, 5],
            [21]
        ),
        xav_amir_neg(
            "air-mir-neg-gcd-staged-outside-window",
            "xfn_aneg49",
            4,
            true,
            [0, "xfn_aneg49"],
            [18, 5],
            [1, 5, 4],
            [20, 3],
            [18, 3],
            [18, 14],
            [18, 15],
            [12, 4, 16],
            [142, 5, -40, 7],
            [14, 6, 5, -40],
            [4, 7, 1],
            [9, "rt_b_list"],
            [2, 15, 5, -32],
            [2, 14, 5, -24],
            [2, 3, 5, -16],
            [1, 4, 5],
            [19, 5],
            [21]
        ),
        xav_amir_neg(
            "air-mir-neg-gcd-count-above-limit",
            "xfn_aneg50",
            60,
            true,
            [0, "xfn_aneg50"],
            [18, 5],
            [1, 5, 4],
            [20, 3],
            [18, 3],
            [18, 14],
            [18, 15],
            [12, 4, 512],
            [142, 5, -8, 55],
            [2, 15, 5, -32],
            [2, 14, 5, -24],
            [2, 3, 5, -16],
            [1, 4, 5],
            [19, 5],
            [21]
        ),
        xav_amir_neg(
            "air-mir-neg-gcd-stale-movss-launder",
            "xfn_aneg51",
            4,
            true,
            [0, "xfn_aneg51"],
            [18, 5],
            [1, 5, 4],
            [20, 3],
            [18, 3],
            [18, 14],
            [18, 15],
            [12, 4, 16],
            [4, 7, 8],
            [4, 6, 7],
            [9, "rt_b_cons"],
            [3, 5, -40, 0],
            [4, 7, 8],
            [4, 6, 7],
            [9, "rt_b_cons"],
            [92, 0, 0],
            [115, 5, -40, 0],
            [2, 0, 5, -40],
            [2, 15, 5, -32],
            [2, 14, 5, -24],
            [2, 3, 5, -16],
            [1, 4, 5],
            [19, 5],
            [21]
        ),
        xav_amir_neg(
            "air-mir-neg-gcd-unaligned-movsd-stale",
            "xfn_aneg52",
            5,
            true,
            [0, "xfn_aneg52"],
            [18, 5],
            [1, 5, 4],
            [20, 3],
            [18, 3],
            [18, 14],
            [18, 15],
            [12, 4, 16],
            [4, 7, 8],
            [4, 6, 7],
            [9, "rt_b_cons"],
            [3, 5, -48, 0],
            [4, 7, 8],
            [4, 6, 7],
            [9, "rt_b_cons"],
            [92, 0, 0],
            [96, 5, -44, 0],
            [2, 0, 5, -48],
            [2, 15, 5, -32],
            [2, 14, 5, -24],
            [2, 3, 5, -16],
            [1, 4, 5],
            [19, 5],
            [21]
        ),
        xav_amir_neg(
            "air-mir-neg-gcd-partial-gpr-below-window",
            "xfn_aneg53",
            5,
            true,
            [0, "xfn_aneg53"],
            [18, 5],
            [1, 5, 4],
            [20, 3],
            [18, 3],
            [18, 14],
            [18, 15],
            [12, 4, 16],
            [4, 0, 8],
            [3, 5, -40, 0],
            [3, 5, -48, 0],
            [142, 5, -8, 4],
            [4, 1, 12345],
            [136, 5, -48, 1],
            [142, 5, -8, 5],
            [4, 7, 8],
            [4, 6, 7],
            [9, "rt_b_cons"],
            [4, 0, 7],
            [2, 15, 5, -32],
            [2, 14, 5, -24],
            [2, 3, 5, -16],
            [1, 4, 5],
            [19, 5],
            [21]
        ),
        ["air-neg-catch-nonhandler" | [
            'air-module',
            m,
            [
                func,
                f,
                [[x, val]],
                '->',
                [val],
                [block, entry, [[x, val]], ['h.catch.enter', [blk, hnd]], ['h.catch.exit'], [ret, x]],
                [block, hnd, [[y, val]], [ret, y]]
            ]
        ]],
        ["air-neg-catch-ptr-param" | [
            'air-module',
            m,
            [
                func,
                f,
                [[x, val]],
                '->',
                [val],
                [block, entry, [[x, val]], ['h.catch.enter', [blk, hnd]], ['h.catch.exit'], [ret, x]],
                [block, hnd, [[p, ptr]], [attrs, handler], [ret, x]]
            ]
        ]],
        xav_amir_neg(
            "air-mir-neg-untag-rbp-launder",
            "xfn_aneg55",
            2,
            true,
            [0, "xfn_aneg55"],
            [18, 5],
            [1, 5, 4],
            [20, 2],
            [18, 3],
            [20, 7],
            [12, 4, 64],
            [14, 11, 5, -1],
            [2, 0, 11, 0],
            [35, 0, 8],
            [12, 0, 8],
            [3, 5, -24, 0],
            [9, "rt_b_cons"],
            [2, 3, 5, -16],
            [1, 4, 5],
            [19, 5],
            [21]
        ),
        xav_amir_neg(
            "air-mir-neg-untag-raw-launder",
            "xfn_aneg56",
            2,
            true,
            [0, "xfn_aneg56"],
            [18, 5],
            [1, 5, 4],
            [20, 2],
            [18, 3],
            [20, 7],
            [12, 4, 64],
            [4, 11, 12345],
            [11, 11, -5],
            [2, 0, 11, 0],
            [35, 0, 8],
            [12, 0, 8],
            [3, 5, -24, 0],
            [9, "rt_b_cons"],
            [2, 3, 5, -16],
            [1, 4, 5],
            [19, 5],
            [21]
        ),
        xav_amir_neg(
            "air-mir-neg-untag-fx-launder",
            "xfn_aneg57",
            2,
            true,
            [0, "xfn_aneg57"],
            [18, 5],
            [1, 5, 4],
            [20, 2],
            [18, 3],
            [20, 7],
            [12, 4, 64],
            [4, 11, 16],
            [11, 11, -5],
            [2, 0, 11, 0],
            [35, 0, 8],
            [12, 0, 8],
            [3, 5, -24, 0],
            [9, "rt_b_cons"],
            [2, 3, 5, -16],
            [1, 4, 5],
            [19, 5],
            [21]
        ),
        xav_amir_neg(
            "air-mir-neg-untag-rbp-copy",
            "xfn_aneg58",
            2,
            true,
            [0, "xfn_aneg58"],
            [18, 5],
            [1, 5, 4],
            [20, 2],
            [18, 3],
            [20, 7],
            [12, 4, 64],
            [1, 11, 5],
            [14, 11, 11, -1],
            [2, 0, 11, 0],
            [35, 0, 8],
            [12, 0, 8],
            [3, 5, -24, 0],
            [9, "rt_b_cons"],
            [2, 3, 5, -16],
            [1, 4, 5],
            [19, 5],
            [21]
        ),
        xav_amir_neg(
            "air-mir-neg-untag-r13-copy",
            "xfn_aneg59",
            2,
            true,
            [0, "xfn_aneg59"],
            [18, 5],
            [1, 5, 4],
            [20, 2],
            [18, 3],
            [20, 7],
            [12, 4, 64],
            [1, 11, 13],
            [11, 11, -5],
            [2, 0, 11, 0],
            [35, 0, 8],
            [12, 0, 8],
            [3, 5, -24, 0],
            [9, "rt_b_cons"],
            [2, 3, 5, -16],
            [1, 4, 5],
            [19, 5],
            [21]
        ),
        xav_amir_neg(
            "air-mir-neg-n22-rbp-write-fallthrough",
            "xfn_aneg60",
            3,
            true,
            [0, "xfn_aneg60"],
            [18, 5],
            [1, 5, 4],
            [20, 3],
            [18, 3],
            [18, 14],
            [18, 15],
            [70, 9, 208],
            [10, 9, 0],
            [5, "e", "rt_unwind_return"],
            [2, 5, 9, 8],
            [2, 15, 5, -32],
            [2, 14, 5, -24],
            [2, 3, 5, -16],
            [1, 4, 5],
            [19, 5],
            [21]
        ),
        xav_amir_neg(
            "air-mir-neg-n22-rbp-write-no-catch-prov",
            "xfn_aneg61",
            3,
            true,
            [0, "xfn_aneg61"],
            [18, 5],
            [1, 5, 4],
            [20, 3],
            [18, 3],
            [18, 14],
            [18, 15],
            [4, 9, 0],
            [4, 11, 2],
            [71, 216, 11],
            [2, 10, 9, 16],
            [71, 224, 10],
            [2, 10, 9, 0],
            [71, 208, 10],
            [2, 5, 9, 8],
            [2, 4, 9, 16],
            [2, 11, 9, 24],
            [1, 0, 7],
            [60, 11]
        ),
        xav_amir_neg(
            "air-mir-neg-n22-rbp-write-r9-clobbered",
            "xfn_aneg62",
            3,
            true,
            [0, "xfn_aneg62"],
            [18, 5],
            [1, 5, 4],
            [20, 3],
            [18, 3],
            [18, 14],
            [18, 15],
            [70, 9, 208],
            [10, 9, 0],
            [5, "e", "rt_unwind_return"],
            [4, 9, 123],
            [4, 11, 2],
            [71, 216, 11],
            [2, 10, 9, 16],
            [71, 224, 10],
            [2, 10, 9, 0],
            [71, 208, 10],
            [2, 5, 9, 8],
            [2, 4, 9, 16],
            [2, 11, 9, 24],
            [1, 0, 7],
            [60, 11]
        ),
        xav_amir_neg(
            "air-mir-neg-n22-rbp-write-bad-merge",
            "xfn_aneg63",
            3,
            true,
            [0, "xfn_aneg63"],
            [18, 5],
            [1, 5, 4],
            [20, 3],
            [18, 3],
            [18, 14],
            [18, 15],
            [10, 7, 0],
            [5, "e", ".Ln22_bad"],
            [70, 9, 208],
            [10, 9, 0],
            [5, "e", "rt_unwind_return"],
            [7, ".Ln22_join"],
            [0, ".Ln22_bad"],
            [4, 9, 0],
            [0, ".Ln22_join"],
            [4, 11, 2],
            [71, 216, 11],
            [2, 10, 9, 16],
            [71, 224, 10],
            [2, 10, 9, 0],
            [71, 208, 10],
            [2, 5, 9, 8],
            [2, 4, 9, 16],
            [2, 11, 9, 24],
            [1, 0, 7],
            [60, 11]
        ),
        xav_amir_neg(
            "air-mir-neg-n22-tail-missing-jmp",
            "xfn_aneg64",
            3,
            true,
            [0, "xfn_aneg64"],
            [18, 5],
            [1, 5, 4],
            [20, 3],
            [18, 3],
            [18, 14],
            [18, 15],
            [70, 9, 208],
            [10, 9, 0],
            [5, "e", "rt_unwind_return"],
            [4, 11, 2],
            [71, 216, 11],
            [2, 10, 9, 16],
            [71, 224, 10],
            [2, 10, 9, 0],
            [71, 208, 10],
            [2, 5, 9, 8],
            [2, 4, 9, 16],
            [2, 11, 9, 24],
            [1, 0, 7],
            [21]
        ),
        xav_amir_neg(
            "air-mir-neg-n22-arena-and-rsp-no-prov",
            "xfn_aneg65",
            3,
            true,
            [0, "xfn_aneg65"],
            [18, 5],
            [1, 5, 4],
            [20, 3],
            [18, 3],
            [18, 14],
            [18, 15],
            [4, 9, 0],
            [18, 7],
            [18, 2],
            [18, 1],
            [18, 8],
            [18, 9],
            [1, 10, 4],
            [31, 4, -16],
            [18, 10],
            [12, 4, 8],
            [2, 7, 9, 8],
            [1, 6, 9],
            [9, "rt_arena_unwind_to"],
            [11, 4, 8],
            [19, 10],
            [1, 4, 10],
            [19, 9],
            [19, 8],
            [19, 1],
            [19, 2],
            [19, 7],
            [2, 15, 5, -32],
            [2, 14, 5, -24],
            [2, 3, 5, -16],
            [1, 4, 5],
            [19, 5],
            [21]
        ),
        xav_amir_neg(
            "air-mir-neg-n22-arena-wrong-callee",
            "xfn_aneg66",
            3,
            true,
            [0, "xfn_aneg66"],
            [18, 5],
            [1, 5, 4],
            [20, 3],
            [18, 3],
            [18, 14],
            [18, 15],
            [70, 9, 208],
            [10, 9, 0],
            [5, "e", "rt_unwind_return"],
            [18, 7],
            [18, 2],
            [18, 1],
            [18, 8],
            [18, 9],
            [1, 10, 4],
            [31, 4, -16],
            [18, 10],
            [12, 4, 8],
            [2, 7, 9, 8],
            [1, 6, 9],
            [9, "rt_b_cons"],
            [11, 4, 8],
            [19, 10],
            [1, 4, 10],
            [19, 9],
            [19, 8],
            [19, 1],
            [19, 2],
            [19, 7],
            [2, 15, 5, -32],
            [2, 14, 5, -24],
            [2, 3, 5, -16],
            [1, 4, 5],
            [19, 5],
            [21]
        ),
        xav_amir_neg(
            "air-mir-neg-n22-mv-recv-unguarded-rdx",
            "xfn_aneg67",
            3,
            true,
            [0, "xfn_aneg67"],
            [18, 5],
            [1, 5, 4],
            [20, 3],
            [18, 3],
            [18, 14],
            [18, 15],
            [15, 0, ".Lh58"],
            [7, ".Lend58"],
            [0, ".Lh58"],
            [1, 3, 2],
            [4, 7, 8],
            [4, 6, 7],
            [9, "rt_b_cons"],
            [0, ".Lend58"],
            [2, 15, 5, -32],
            [2, 14, 5, -24],
            [2, 3, 5, -16],
            [1, 4, 5],
            [19, 5],
            [21]
        ),
        xav_amir_neg(
            "air-mir-neg-n22-mv-cmov-raw-launder",
            "xfn_aneg68",
            3,
            true,
            [0, "xfn_aneg68"],
            [18, 5],
            [1, 5, 4],
            [20, 3],
            [18, 3],
            [18, 14],
            [18, 15],
            [15, 0, ".Lh59"],
            [7, ".Lend59"],
            [0, ".Lh59"],
            [70, 11, 224],
            [22, 11, 4],
            [5, "ne", ".Lend59"],
            [70, 11, 216],
            [4, 2, 1],
            [4, 0, 7],
            [10, 11, 1],
            [76, "le", 2, 0],
            [1, 3, 2],
            [4, 7, 8],
            [4, 6, 7],
            [9, "rt_b_cons"],
            [0, ".Lend59"],
            [2, 15, 5, -32],
            [2, 14, 5, -24],
            [2, 3, 5, -16],
            [1, 4, 5],
            [19, 5],
            [21]
        )
    ].

%% Run every AIR/MIR negative fault-injection test via the shared checked negative-case runner.
%% Run AIR-H/AIR-L/MIR negative fault-injection tests using shared runtime tables, buffering verbose lines for worker safety.
% -spec xav_run_air_neg_rt_loop(xai_neg_case_list(), list(), integer(), any(), xai_str_list()) -> any().
xav_run_air_neg_rt_loop(Tests, RtTbls, Cnt, Verbose, LogsRev) ->
    case (Tests =:= nil orelse Tests =:= []) of
        true -> {values, true, Cnt, lists:reverse(LogsRev), nil};
        false ->
            Tc = al_car(Tests),
            Name = al_car(Tc),
            Form = al_cdr(Tc),
            {values, Ok, Msg, _Af, _Mf, _Mi} = xav_verify_air_form_rt(Form, RtTbls),
            case al_truthy(Ok) of
                true -> {values, nil, Cnt, lists:reverse(LogsRev), ("AIR negative test FAILED to reject: " ++ Name)};
                false ->
                    Nlogs = case al_truthy(Verbose) of
                        true -> [("  [REJECT OK] " ++ Name ++ ": " ++ Msg) | LogsRev];
                        false -> LogsRev
                    end,
                    xav_run_air_neg_rt_loop(al_cdr(Tests), RtTbls, al_wrap((Cnt + 1)), Verbose, Nlogs)
            end
    end.

%% Run all AIR-H/AIR-L and lowered x86-64 MIR negative fault-injection tests, failing if any faulty case passes.
% !caps: !io
% -spec xav_run_air_neg_loop(xai_neg_case_list(), integer(), any()) -> any().
xav_run_air_neg_loop(Tests, Cnt, Verbose) ->
    {values, Ok, Ncnt, Logs, Err} = xav_run_air_neg_rt_loop(Tests, xav_make_rt_tables(), Cnt, Verbose, nil),
    xav_print_lines(Logs),
    {values, Ok, Ncnt, Err}.

%% Source fixture shared by the runtime regression corpus and the AIR verifier suites.
% -spec xav_air_funcall_mv_path() -> string().
xav_air_funcall_mv_path() ->
    "tests/regress/sol1_r5_funcall_mv.aln".

%% Run AIR and AIR-M4b verification on representative programs, including the funcall MV regression.
% -spec xav_air_self_test_targets() -> xai_str_pair_list().
xav_air_self_test_targets() ->
    [
        ["hello_pure" | "examples/hello_pure.aln"],
        ["multicore_actors" | "examples/multicore_actors.aln"],
        ["verif_targets" | "bench/verify/verif_targets.aln"],
        ["mini_alien" | "bench/mini_alien.aln"],
        ["funcall_mv" | xav_air_funcall_mv_path()]
    ].

%% Construct a kind-matched failure result vector when a self-test worker throws or crashes on a job.
% -spec xav_st_crash_res(any(), string()) -> any().
xav_st_crash_res(Kind, Msg) ->
    case ((Kind =:= 'neg-leg') orelse (Kind =:= 'neg-air') orelse (Kind =:= gcd)) of
        true -> al_vec([nil, 0, 0, nil, Msg]);
        false -> case (Kind =:= enc) of
            true -> al_vec([nil, Msg, nil]);
            false -> al_vec([nil, Msg, 0, 0, 0])
        end
    end.

%% Execute one parallel self-test work unit (`'leg`, `'air`, `'air-o2`, `'gcd`, `'enc`, `'neg-leg`, or `'neg-air`) using
%% shared runtime tables.
% !caps: (!fs !exec !try)
% -spec xav_st_run_one_raw(any(), string(), string(), list(), any()) -> any().
xav_st_run_one_raw(Job, Comp, Td, RtTbls, Verbose) ->
    Kind = al_at(Job, 0),
    case (Kind =:= leg) of
        true -> Path = al_at(Job, 2),
        Tag = al_at(Job, 3),
        O2P = al_at(Job, 4),
        case (not al_truthy(xav_file_exists_p(Path))) of
            true -> al_vec([nil, ("self-test target missing: " ++ Path), 0, 0]);
            false ->
                {values, Ok, Msg, Nf, Ni} = xav_verify_lisp_opt_rt(Comp, Path, Td, Tag, O2P, RtTbls),
                al_vec([Ok, Msg, Nf, Ni])
        end;
        false -> case (Kind =:= air) of
            true -> Path_1 = al_at(Job, 2),
            Tag_1 = al_at(Job, 3),
            M4bP = al_at(Job, 4),
            case (not al_truthy(xav_file_exists_p(Path_1))) of
                true -> al_vec([nil, ("AIR self-test target missing: " ++ Path_1), 0, 0, 0]);
                false ->
                    {values, Ok_1, Msg_1, Af, Mf, Mi} = xav_verify_lisp_air_rt(Comp, Path_1, Td, Tag_1, M4bP, RtTbls),
                    al_vec([Ok_1, Msg_1, Af, Mf, Mi])
            end;
            false -> case (Kind =:= 'air-o2') of
                true -> Path_2 = al_at(Job, 2),
                Tag_2 = al_at(Job, 3),
                case (not al_truthy(xav_file_exists_p(Path_2))) of
                    true -> al_vec([nil, ("AIR -O2 self-test target missing: " ++ Path_2), 0, 0, 0]);
                    false ->
                        {values, Ok_2, Msg_2, Af_1, Mf_1, Mi_1} = xav_verify_lisp_air_o2_rt(Comp, Path_2, Td, Tag_2, RtTbls),
                        al_vec([Ok_2, Msg_2, Af_1, Mf_1, Mi_1])
                end;
                false -> case (Kind =:= gcd) of
                    true -> Cases = xav_gcd_unit_cases(),
                    {values, Ok_3, Ncnt, Logs, Err} = xav_run_gcd_units_rt_loop(Cases, Comp, 0, Verbose, nil),
                    al_vec([Ok_3, Ncnt, xav_list_len(Cases), Logs, Err]);
                    false -> case (Kind =:= enc) of
                        true -> {values, Ok_4, Msg_3, SkipMsg} = xav_run_check_encoder_quiet(Comp, Td),
                        al_vec([Ok_4, Msg_3, SkipMsg]);
                        false -> case (Kind =:= 'neg-leg') of
                            true -> Negs = xav_negative_tests(),
                            {values, Ok_5, Ncnt_1, Logs_1, Err_1} = xav_run_neg_tests_rt_loop(Negs, RtTbls, 0, Verbose, nil),
                            al_vec([Ok_5, Ncnt_1, xav_list_len(Negs), Logs_1, Err_1]);
                            false -> case (Kind =:= 'neg-air') of
                                true -> Negs_1 = xav_air_negative_tests(),
                                {values, Ok_6, Ncnt_2, Logs_2, Err_2} = xav_run_air_neg_rt_loop(Negs_1, RtTbls, 0, Verbose, nil),
                                al_vec([Ok_6, Ncnt_2, xav_list_len(Negs_1), Logs_2, Err_2]);
                                false -> al_vec([nil, ("unknown self-test job kind: " ++ al_str(Kind))])
                            end
                        end
                    end
                end
            end
        end
    end.

%% Execute one parallel self-test work unit under `xa-try`, converting exceptions into kind-matched failure vectors.
% !caps: (!fs !exec !try)
% -spec xav_st_run_one(any(), string(), string(), list(), any()) -> any().
xav_st_run_one(Job, Comp, Td, RtTbls, Verbose) ->
    Kind = al_at(Job, 0),
    Tr = al_try(fun() -> xav_st_run_one_raw(Job, Comp, Td, RtTbls, Verbose) end),
    case ((is_tuple(Tr) andalso element(1, Tr) =:= al_vec) andalso (al_at(Tr, 0) =:= ok)) of
        true -> al_at(Tr, 1);
        false -> xav_st_crash_res(Kind, ("verifier exception: " ++ al_str(al_at(Tr, 1))))
    end.

%% OS-thread worker actor executing self-test verification jobs until receiving nil, isolating job exceptions via `xa-try`.
% !caps: (!actors !fs !exec !try)
% -spec xav_st_worker(any(), string(), string(), list(), any()) -> any().
xav_st_worker(Parent, Comp, Td, RtTbls, Verbose) ->
    Job = receive AlMsg_1 -> AlMsg_1 end,
    case (Job =:= nil orelse Job =:= []) of
        true -> nil;
        false ->
            Jkey = al_at(Job, 1),
            Res = xav_st_run_one(Job, Comp, Td, RtTbls, Verbose),
            (Parent ! al_vec(['xav-ok', self(), Jkey, Res])),
            xav_st_worker(Parent, Comp, Td, RtTbls, Verbose)
    end.

%% Spawn and monitor `n` OS-thread worker actors for parallel verifier self-test execution.
% !caps: (!actors !fs !exec !try)
% -spec xav_st_spawn_workers(any(), string(), string(), list(), any(), integer(), any()) -> any().
xav_st_spawn_workers(Parent, Comp, Td, RtTbls, Verbose, N, Acc) ->
    case (N =< 0) of
        true -> Acc;
        false ->
            Pid = spawn(fun() -> xav_st_worker(Parent, Comp, Td, RtTbls, Verbose) end),
            monitor(Pid),
            xav_st_spawn_workers(Parent, Comp, Td, RtTbls, Verbose, al_wrap((N - 1)), [Pid | Acc])
    end.

%% Build initial live-worker PID membership set for filtering monitor `down` notices.
xav_st_init_live(Pids, M) ->
    case (Pids =:= nil orelse Pids =:= []) of
        true -> M;
        false -> xav_st_init_live(al_cdr(Pids), al_put(M, al_car(Pids), true))
    end.

%% Deal the initial wave of self-test jobs to spawned worker actors, recording active job vectors and shutting down excess workers.
% !caps: !actors
% -spec xav_st_dispatch_init(any(), any(), integer(), any()) -> any().
xav_st_dispatch_init(Pids, Jobs, Pend, Active) ->
    case (Pids =:= nil orelse Pids =:= []) of
        true -> {values, Jobs, Pend, Active};
        false -> case (Jobs =:= nil orelse Jobs =:= []) of
            true -> (al_car(Pids) ! nil),
            xav_st_dispatch_init(al_cdr(Pids), nil, Pend, Active);
            false -> Wpid = al_car(Pids),
            Job = al_car(Jobs),
            (Wpid ! Job),
            xav_st_dispatch_init(al_cdr(Pids), al_cdr(Jobs), al_wrap((Pend + 1)), al_put(Active, Wpid, Job))
        end
    end.

%% Mark remaining queued jobs with kind-matched crash failure vectors if all monitored workers die before draining the queue.
xav_st_fail_queued(RemJobs, Reason, ResMap) ->
    case (RemJobs =:= nil orelse RemJobs =:= []) of
        true -> ResMap;
        false ->
            Job = al_car(RemJobs),
            Kind = al_at(Job, 0),
            Jkey = al_at(Job, 1),
            xav_st_fail_queued(
                al_cdr(RemJobs),
                Reason,
                al_put(ResMap, Jkey, xav_st_crash_res(Kind, ("verifier worker crashed: " ++ al_str(Reason))))
            )
    end.

%% Coordinator loop collecting worker completions and draining monitored `down` notices until all live workers exit.
% !caps: !actors
% -spec xav_st_pool_loop(any(), integer(), integer(), any(), any(), any()) -> any().
xav_st_pool_loop(RemJobs, Pending, Alive, ResMap, Active, Live) ->
    case ((Pending =< 0) andalso (Alive =< 0)) of
        true -> ResMap;
        false ->
            Msg = receive AlMsg_1 -> AlMsg_1 end,
            case ((is_list(Msg) andalso Msg =/= []) andalso
                (al_car(Msg) =:= down) andalso
                maps:is_key(al_nth(1, Msg), Live)) of
                true -> Wpid = al_nth(1, Msg),
                Reason = al_nth(2, Msg),
                Job = maps:get(Wpid, Active, nil),
                Nlive = maps:remove(Wpid, Live),
                Nalive = al_wrap((Alive - 1)),
                case (Job =:= nil orelse Job =:= []) of
                    true -> xav_st_pool_loop(RemJobs, Pending, Nalive, ResMap, Active, Nlive);
                    false ->
                        Nactive = maps:remove(Wpid, Active),
                        Kind = al_at(Job, 0),
                        Jkey = al_at(Job, 1),
                        Nrmap = al_put(ResMap, Jkey, xav_st_crash_res(Kind, ("verifier worker crashed: " ++ al_str(Reason)))),
                        Npend = al_wrap((Pending - 1)),
                        case ((Npend =< 0) andalso (is_list(RemJobs) andalso RemJobs =/= [])) of
                            true -> xav_st_pool_loop(nil, 0, Nalive, xav_st_fail_queued(RemJobs, Reason, Nrmap), Nactive, Nlive);
                            false -> xav_st_pool_loop(RemJobs, Npend, Nalive, Nrmap, Nactive, Nlive)
                        end
                end;
                false -> case ((is_tuple(Msg) andalso element(1, Msg) =:= al_vec) andalso
                    (al_len(Msg) =:= 4) andalso
                    (al_at(Msg, 0) =:= 'xav-ok') andalso
                    maps:is_key(al_at(Msg, 1), Live)) of
                    true -> Wpid_1 = al_at(Msg, 1),
                    Jkey_1 = al_at(Msg, 2),
                    Nrmap_1 = al_put(ResMap, Jkey_1, al_at(Msg, 3)),
                    Nactive_1 = case maps:is_key(Wpid_1, Active) of
                        true -> maps:remove(Wpid_1, Active);
                        false -> Active
                    end,
                    case (RemJobs =:= nil orelse RemJobs =:= []) of
                        true ->
                            (Wpid_1 ! nil),
                            xav_st_pool_loop(nil, al_wrap((Pending - 1)), Alive, Nrmap_1, Nactive_1, Live);
                        false ->
                            Njob = al_car(RemJobs),
                            (Wpid_1 ! Njob),
                            xav_st_pool_loop(al_cdr(RemJobs), Pending, Alive, Nrmap_1, al_put(Nactive_1, Wpid_1, Njob), Live)
                    end;
                    false -> xav_st_pool_loop(RemJobs, Pending, Alive, ResMap, Active, Live)
                end
            end
    end.

%% Execute a list of self-test jobs sequentially into a key-indexed result map (used when `--jobs 1`).
% !caps: (!fs !exec !try)
% -spec xav_st_run_serial(any(), string(), string(), list(), any(), any()) -> any().
xav_st_run_serial(JobList, Comp, Td, RtTbls, Verbose, ResMap) ->
    case (JobList =:= nil orelse JobList =:= []) of
        true -> ResMap;
        false ->
            Job = al_car(JobList),
            Res = xav_st_run_one(Job, Comp, Td, RtTbls, Verbose),
            xav_st_run_serial(al_cdr(JobList), Comp, Td, RtTbls, Verbose, al_put(ResMap, al_at(Job, 1), Res))
    end.

%% Run a list of self-test jobs serially (when `jobs <= 1`) or across up to `jobs` monitored worker actors.
% !caps: (!fs !exec !actors !try)
% -spec xav_st_run_pool(any(), string(), string(), list(), any(), integer()) -> any().
xav_st_run_pool(JobList, Comp, Td, RtTbls, Verbose, Jobs) ->
    Nj = xav_list_len(JobList),
    case (Nj =:= 0) of
        true -> #{};
        false -> case (Jobs =< 1) of
            true -> xav_st_run_serial(JobList, Comp, Td, RtTbls, Verbose, #{});
            false -> Nw = case (Jobs < Nj) of
                true -> Jobs;
                false -> Nj
            end,
            Pids = xav_st_spawn_workers(self(), Comp, Td, RtTbls, Verbose, Nw, nil),
            Live0 = xav_st_init_live(Pids, #{}),
            {values, Rem, Pend, Active} = xav_st_dispatch_init(Pids, JobList, 0, #{}),
            xav_st_pool_loop(Rem, Pend, Nw, #{}, Active, Live0)
        end
    end.

%% Aggregate legacy positive target results (-O1 and -O2) from the parallel result map in canonical target order.
% !caps: !io
% -spec xav_collect_leg_pos(xai_str_pair_list(), any(), integer(), integer(), any()) -> any().
xav_collect_leg_pos(Targets, Rmap, TotFns, TotInsts, Verbose) ->
    case (Targets =:= nil orelse Targets =:= []) of
        true -> {values, true, TotFns, TotInsts, nil};
        false ->
            Ent = al_car(Targets),
            Tag = al_car(Ent),
            Path = al_cdr(Ent),
            R1 = maps:get(("leg:" ++ Tag ++ ":o1"), Rmap, nil),
            R2 = maps:get(("leg:" ++ Tag ++ ":o2"), Rmap, nil),
            case ((R1 =:= nil orelse R1 =:= []) orelse al_null(al_at(R1, 0))) of
                true -> {values, nil, TotFns, TotInsts, (Path ++ " (-O1): " ++ case (R1 =:= nil orelse R1 =:= []) of
    true -> "missing worker result";
    false -> al_at(R1, 1)
end)};
                false -> case al_truthy(Verbose) of
                    true -> print(("  [OK] " ++ Path ++ " -O1: fns=" ++ al_str(al_at(R1, 2)) ++ " insts=" ++ al_str(al_at(R1, 3))));
                    false -> nil
                end,
                case ((R2 =:= nil orelse R2 =:= []) orelse al_null(al_at(R2, 0))) of
                    true ->
                        {values, nil, TotFns, TotInsts, (Path ++ " (-O2): " ++ case (R2 =:= nil orelse R2 =:= []) of
    true -> "missing worker result";
    false -> al_at(R2, 1)
end)};
                    false ->
                        case al_truthy(Verbose) of
                            true -> print(("  [OK] " ++ Path ++ " -O2: fns=" ++ al_str(al_at(R2, 2)) ++ " insts=" ++ al_str(al_at(R2, 3))));
                            false -> nil
                        end,
                        xav_collect_leg_pos(
                            al_cdr(Targets),
                            Rmap,
                            al_wrap((TotFns + al_wrap((al_at(R1, 2) + al_at(R2, 2))))),
                            al_wrap((TotInsts + al_wrap((al_at(R1, 3) + al_at(R2, 3))))),
                            Verbose
                        )
                end
            end
    end.

%% Aggregate AIR positive target results (--backend air and air-m4b) from the parallel result map in canonical order.
% !caps: !io
% -spec xav_collect_air_pos(xai_str_pair_list(), any(), integer(), integer(), integer(), any()) -> any().
xav_collect_air_pos(Targets, Rmap, TotAf, TotMf, TotMi, Verbose) ->
    case (Targets =:= nil orelse Targets =:= []) of
        true -> {values, true, TotAf, TotMf, TotMi, nil};
        false ->
            Ent = al_car(Targets),
            Tag = al_car(Ent),
            Path = al_cdr(Ent),
            R1 = maps:get(("air:" ++ Tag ++ ":air"), Rmap, nil),
            R2 = maps:get(("air:" ++ Tag ++ ":m4b"), Rmap, nil),
            case ((R1 =:= nil orelse R1 =:= []) orelse al_null(al_at(R1, 0))) of
                true -> {values, nil, TotAf, TotMf, TotMi, (Path ++ " (--backend air): " ++ case (R1 =:= nil orelse R1 =:= []) of
    true -> "missing worker result";
    false -> al_at(R1, 1)
end)};
                false -> case al_truthy(Verbose) of
                    true -> print(("  [OK] " ++ Path ++ " --backend air: air_fns=" ++ al_str(al_at(R1, 2)) ++ " mir_fns=" ++ al_str(al_at(R1, 3)) ++ " mir_insts=" ++ al_str(al_at(R1, 4))));
                    false -> nil
                end,
                case ((R2 =:= nil orelse R2 =:= []) orelse al_null(al_at(R2, 0))) of
                    true ->
                        {values, nil, TotAf, TotMf, TotMi, (Path ++ " (--backend air-m4b): " ++ case (R2 =:= nil orelse R2 =:= []) of
    true -> "missing worker result";
    false -> al_at(R2, 1)
end)};
                    false ->
                        case al_truthy(Verbose) of
                            true -> print(("  [OK] " ++ Path ++ " --backend air-m4b: air_fns=" ++ al_str(al_at(R2, 2)) ++ " mir_fns=" ++ al_str(al_at(R2, 3)) ++ " mir_insts=" ++ al_str(al_at(R2, 4))));
                            false -> nil
                        end,
                        xav_collect_air_pos(
                            al_cdr(Targets),
                            Rmap,
                            al_wrap((TotAf + al_wrap((al_at(R1, 2) + al_at(R2, 2))))),
                            al_wrap((TotMf + al_wrap((al_at(R1, 3) + al_at(R2, 3))))),
                            al_wrap((TotMi + al_wrap((al_at(R1, 4) + al_at(R2, 4))))),
                            Verbose
                        )
                end
            end
    end.

%% The positive AIR targets whose `-O2` MIR (running GC slot counts) is within the verifier's model
%% (bench/mini_alien.aln's `-O2` MIR has cross-function conditional tail jumps the MIR verifier does not model).
% -spec xav_air_o2_self_test_targets() -> xai_str_pair_list().
xav_air_o2_self_test_targets() ->
    [
        ["hello_pure" | "examples/hello_pure.aln"],
        ["multicore_actors" | "examples/multicore_actors.aln"],
        ["verif_targets" | "bench/verify/verif_targets.aln"],
        ["funcall_mv" | xav_air_funcall_mv_path()]
    ].

%% Collect the positive AIR, M4b and -O2 target results, totaling the verified AIR and MIR counts.
% !caps: !io
% -spec xav_collect_air_o2(xai_str_pair_list(), any(), integer(), integer(), integer(), any()) -> any().
xav_collect_air_o2(Targets, Rmap, TotAf, TotMf, TotMi, Verbose) ->
    {values, OkP, Af, Mf, Mi, ErrP} = xav_collect_air_pos(xav_air_self_test_targets(), Rmap, TotAf, TotMf, TotMi, Verbose),
    case (OkP =:= nil orelse OkP =:= []) of
        true -> {values, nil, Af, Mf, Mi, ErrP};
        false -> xav_collect_air_o2_loop(Targets, Rmap, Af, Mf, Mi, Verbose)
    end.

%% Fold the `-O2` AIR target results into the running totals, failing on the first missing or failed result.
% !caps: !io
% -spec xav_collect_air_o2_loop(xai_str_pair_list(), any(), integer(), integer(), integer(), any()) -> any().
xav_collect_air_o2_loop(Targets, Rmap, TotAf, TotMf, TotMi, Verbose) ->
    case (Targets =:= nil orelse Targets =:= []) of
        true -> {values, true, TotAf, TotMf, TotMi, nil};
        false ->
            Ent = al_car(Targets),
            R = maps:get(("air:" ++ al_car(Ent) ++ ":o2"), Rmap, nil),
            case ((R =:= nil orelse R =:= []) orelse al_null(al_at(R, 0))) of
                true ->
                    {values, nil, TotAf, TotMf, TotMi, (al_cdr(Ent) ++ " (--backend air -O2): " ++ case (R =:= nil orelse R =:= []) of
    true -> "missing worker result";
    false -> al_at(R, 1)
end)};
                false ->
                    case al_truthy(Verbose) of
                        true -> print(("  [OK] " ++ al_cdr(Ent) ++ " --backend air -O2: air_fns=" ++ al_str(al_at(R, 2)) ++ " mir_fns=" ++ al_str(al_at(R, 3)) ++ " mir_insts=" ++ al_str(al_at(R, 4))));
                        false -> nil
                    end,
                    xav_collect_air_o2_loop(
                        al_cdr(Targets),
                        Rmap,
                        al_wrap((TotAf + al_at(R, 2))),
                        al_wrap((TotMf + al_at(R, 3))),
                        al_wrap((TotMi + al_at(R, 4))),
                        Verbose
                    )
            end
    end.

%% Final self-test summary: fail when the xa-gcd-run unit check job failed (printing its logs), else join the
%% legacy part LEG, the gcd unit count and the AIR/encoder part REST.
% !caps: !io
% -spec xav_st_gcd_summary(any(), string(), string()) -> any().
xav_st_gcd_summary(Rg, Leg, Rest) ->
    case (Rg =:= nil orelse Rg =:= []) of
        true -> {values, nil, "xa-gcd-run unit checks: missing worker result"};
        false -> case al_pairp(al_at(Rg, 3)) of
            true -> xav_print_lines(al_at(Rg, 3));
            false -> nil
        end,
        case al_null(al_at(Rg, 0)) of
            true -> {values, nil, al_str(al_at(Rg, 4))};
            false -> {values, true, (Leg ++ " gcd_units=" ++ al_str(al_at(Rg, 1)) ++ "/" ++ al_str(al_at(Rg, 2)) ++ " " ++ Rest)}
        end
    end.

%% Collect the positive N-22 multi-value `return-val` AIR/M4b/AIR-O2 results from `rmap` and add to running totals.
% !caps: !io
% -spec xav_collect_air_reg_n22(any(), integer(), integer(), integer(), any()) -> any().
xav_collect_air_reg_n22(Rmap, Af, Mf, Mi, Verbose) ->
    R1 = maps:get("air:reg_n22:air", Rmap, nil),
    R2 = maps:get("air:reg_n22:m4b", Rmap, nil),
    R3 = maps:get("air:reg_n22:o2", Rmap, nil),
    case ((R1 =:= nil orelse R1 =:= []) orelse al_null(al_at(R1, 0))) of
        true -> {values, nil, Af, Mf, Mi, ("reg_n22 (--backend air): " ++ case (R1 =:= nil orelse R1 =:= []) of
    true -> "missing worker result";
    false -> al_at(R1, 1)
end)};
        false -> case ((R2 =:= nil orelse R2 =:= []) orelse al_null(al_at(R2, 0))) of
            true -> {values, nil, Af, Mf, Mi, ("reg_n22 (--backend air-m4b): " ++ case (R2 =:= nil orelse R2 =:= []) of
    true -> "missing worker result";
    false -> al_at(R2, 1)
end)};
            false -> case ((R3 =:= nil orelse R3 =:= []) orelse al_null(al_at(R3, 0))) of
                true -> {values, nil, Af, Mf, Mi, ("reg_n22 (--backend air -O2): " ++ case (R3 =:= nil orelse R3 =:= []) of
    true -> "missing worker result";
    false -> al_at(R3, 1)
end)};
                false -> case al_truthy(Verbose) of
                    true ->
                        print(("  [OK] reg_n22 --backend air: air_fns=" ++ al_str(al_at(R1, 2)) ++ " mir_fns=" ++ al_str(al_at(R1, 3)) ++ " mir_insts=" ++ al_str(al_at(R1, 4)))),
                        print(("  [OK] reg_n22 --backend air-m4b: air_fns=" ++ al_str(al_at(R2, 2)) ++ " mir_fns=" ++ al_str(al_at(R2, 3)) ++ " mir_insts=" ++ al_str(al_at(R2, 4)))),
                        print(("  [OK] reg_n22 --backend air -O2: air_fns=" ++ al_str(al_at(R3, 2)) ++ " mir_fns=" ++ al_str(al_at(R3, 3)) ++ " mir_insts=" ++ al_str(al_at(R3, 4))));
                    false -> nil
                end,
                {values, true, al_wrap((Af + al_wrap((al_at(R1, 2) + al_wrap((al_at(R2, 2) + al_at(R3, 2))))))), al_wrap((Mf + al_wrap((al_at(R1, 3) + al_wrap((al_at(R2, 3) + al_at(R3, 3))))))), al_wrap((Mi + al_wrap((al_at(R1, 4) + al_wrap((al_at(R2, 4) + al_at(R3, 4))))))), nil}
            end
        end
    end.

%% Run the complete AIR+MIR verifier self-test suite in parallel across `jobs` workers and return a summary string.
% !caps: (!io !fs !exec !actors !try)
% -spec xav_run_air_suite_jobs(string(), string(), any(), integer()) -> any().
xav_run_air_suite_jobs(Comp, Td, Verbose, Jobs) ->
    RtTbls = xav_make_rt_tables(),
    N22Lp = xav_write_n22_reg(Td),
    AirJobs = [
        al_vec([air, "air:mini_alien:air", "bench/mini_alien.aln", "mini_alien_air", nil]),
        al_vec([air, "air:mini_alien:m4b", "bench/mini_alien.aln", "mini_alien_m4b", true]),
        al_vec([air, "air:hello_pure:air", "examples/hello_pure.aln", "hello_pure_air", nil]),
        al_vec([
            air,
            "air:multicore_actors:air",
            "examples/multicore_actors.aln",
            "multicore_actors_air",
            nil
        ]),
        al_vec([air, "air:verif_targets:air", "bench/verify/verif_targets.aln", "verif_targets_air", nil]),
        al_vec([air, "air:hello_pure:m4b", "examples/hello_pure.aln", "hello_pure_m4b", true]),
        al_vec([
            air,
            "air:multicore_actors:m4b",
            "examples/multicore_actors.aln",
            "multicore_actors_m4b",
            true
        ]),
        al_vec([air, "air:verif_targets:m4b", "bench/verify/verif_targets.aln", "verif_targets_m4b", true]),
        al_vec(['air-o2', "air:hello_pure:o2", "examples/hello_pure.aln", "hello_pure_air_o2"]),
        al_vec([
            'air-o2',
            "air:multicore_actors:o2",
            "examples/multicore_actors.aln",
            "multicore_actors_air_o2"
        ]),
        al_vec(['air-o2', "air:verif_targets:o2", "bench/verify/verif_targets.aln", "verif_targets_air_o2"]),
        al_vec([air, "air:reg_n22:air", N22Lp, "reg_n22_air", nil]),
        al_vec([air, "air:reg_n22:m4b", N22Lp, "reg_n22_m4b", true]),
        al_vec(['air-o2', "air:reg_n22:o2", N22Lp, "reg_n22_air_o2"]),
        al_vec([air, "air:funcall_mv:air", xav_air_funcall_mv_path(), "funcall_mv_air", nil]),
        al_vec([air, "air:funcall_mv:m4b", xav_air_funcall_mv_path(), "funcall_mv_m4b", true]),
        al_vec(['air-o2', "air:funcall_mv:o2", xav_air_funcall_mv_path(), "funcall_mv_air_o2"]),
        al_vec(['neg-air', "neg:air"])
    ],
    Rmap = xav_st_run_pool(AirJobs, Comp, Td, RtTbls, Verbose, Jobs),
    {values, OkP0, Af0, Mf0, Mi0, ErrP0} = xav_collect_air_o2(xav_air_o2_self_test_targets(), Rmap, 0, 0, 0, Verbose),
    case (OkP0 =:= nil orelse OkP0 =:= []) of
        true -> {values, nil, ErrP0};
        false ->
            {values, OkP, Af, Mf, Mi, ErrP} = xav_collect_air_reg_n22(Rmap, Af0, Mf0, Mi0, Verbose),
            case (OkP =:= nil orelse OkP =:= []) of
                true -> {values, nil, ErrP};
                false ->
                    Rn = maps:get("neg:air", Rmap, nil),
                    case (Rn =:= nil orelse Rn =:= []) of
                        true -> {values, nil, "AIR negative test suite missing worker result"};
                        false ->
                            case al_pairp(al_at(Rn, 3)) of
                                true -> xav_print_lines(al_at(Rn, 3));
                                false -> nil
                            end,
                            case al_null(al_at(Rn, 0)) of
                                true -> {values, nil, al_str(al_at(Rn, 4))};
                                false -> {values, true, ("air_targets=5x2+4xO2 air_fns=" ++ al_str(Af) ++ " air_mir_fns=" ++ al_str(Mf) ++ " air_mir_insts=" ++ al_str(Mi) ++ " air_faults=" ++ al_str(al_at(Rn, 1)) ++ "/" ++ al_str(al_at(Rn, 2)))}
                            end
                    end
            end
    end.

%% Direct unit checks of the compiler's running GC slot count pass (xa-gcd-run): (name args expected), ARGS the
%% --args list (chunks ns base dnew dold nogc cold) and EXPECTED its printed (initmask plan count) result.
xav_gcd_unit_cases() ->
    [
        [
            "gcd-jt-unrelated-jmpr",
            "((((3 5 -40 0) (9 \"rt_b_cons\") (15 10 \"jtbl\") (0 \"L_ind\") (60 11) (0 \"L_a\") (4 0 8) (7 \"L_end\") (0 \"L_b\") (2 0 5 -40) (0 \"L_end\") (2 15 5 -32) (1 4 5) (19 5) (21))) 5 3 ((0 \"jtbl\") (47 \"L_a\")) nil nil 1000)",
            "(0 ((1 0 4)) 3)"
        ],
        [
            "gcd-jt-exact",
            "((((4 0 8) (9 \"rt_b_cons\") (15 1 \"jtbl\") (44 2 1 0) (60 2) (0 \"L_a\") (2 0 5 -40) (1 4 5) (19 5) (21) (0 \"L_b\") (3 5 -40 0) (9 \"rt_b_cons\") (2 0 5 -40) (1 4 5) (19 5) (21))) 5 3 ((0 \"jtbl\") (47 \"L_a\") (47 \"L_b\")) nil nil 1000)",
            "(8 ((1 0 4) (12 0 4)) 3)"
        ],
        [
            "gcd-simd-store-width",
            "((((98 5 -48 0) (9 \"rt_b_cons\") (1 4 5) (19 5) (21))) 4 3 nil nil nil 1000)",
            "nil"
        ],
        [
            "gcd-raw-immediate-store",
            "((((142 5 -40 1) (9 \"rt_b_cons\") (2 0 5 -40) (1 4 5) (19 5) (21))) 5 3 nil nil nil 1000)",
            "nil"
        ],
        [
            "gcd-staged-window",
            "((((3 5 -48 0) (3 5 -40 0) (4 7 2) (14 6 5 -48) (9 \"rt_b_list\") (1 4 5) (19 5) (21))) 5 3 nil nil nil 1000)",
            "(0 ((3 0 5)) 3)"
        ],
        [
            "gcd-loop-floor",
            "((((0 \"L\") (3 5 -40 0) (9 \"rt_b_cons\") (2 0 5 -40) (5 \"ne\" \"L\") (1 4 5) (19 5) (21))) 5 3 nil nil nil 1000)",
            "(8 nil 4)"
        ],
        [
            "gcd-cold-path-store",
            "((((0 \"L\") (3 5 -40 0) (5 \"ne\" \"C\") (0 \"K\") (2 0 5 -40) (5 \"ne\" \"L\") (1 4 5) (19 5) (21) (0 \"C\") (9 \"rt_b_cons\") (7 \"K\"))) 5 3 nil nil nil 9)",
            "(0 ((10 0 4)) 3)"
        ],
        [
            "gcd-staged-window-gc-rw",
            "((((3 5 -56 10) (14 7 5 -40) (2 9 5 -56) (3 5 -64 9) (9 \"rt_b_list\") (2 0 5 -64) (1 4 5) (19 5) (21))) 7 3 nil nil nil 1000)",
            "nil"
        ],
        [
            "gcd-active-lea-rsp",
            "((((3 5 -40 0) (14 6 4 8) (9 \"rt_b_cons\") (2 0 5 -40) (1 4 5) (19 5) (21))) 5 3 nil nil nil 1000)",
            "nil"
        ]
    ].

%% Run every xa-gcd-run unit check against the compiler, collecting log lines instead of printing (worker-safe):
%% (values ok-p passed logs err), failing on the first mismatch.
% !caps: !exec
% -spec xav_run_gcd_units_rt_loop(any(), string(), integer(), any(), any()) -> any().
xav_run_gcd_units_rt_loop(Cases, Comp, Cnt, Verbose, LogsRev) ->
    case (Cases =:= nil orelse Cases =:= []) of
        true -> {values, true, Cnt, lists:reverse(LogsRev), nil};
        false ->
            C = al_car(Cases),
            Name = al_nth(0, C),
            {values, Ok, Out} = xav_run_cmd([Comp, "--call", "xa-gcd-run", "--args", al_nth(1, C)], Name),
            case (Ok =:= nil orelse Ok =:= []) of
                true -> {values, nil, Cnt, lists:reverse(LogsRev), ("gcd unit check " ++ Name ++ ": " ++ Out)};
                false -> case (not (xav_trim(Out) =:= al_nth(2, C))) of
                    true -> {values, nil, Cnt, lists:reverse(LogsRev), ("gcd unit check " ++ Name ++ ": expected " ++ al_nth(2, C) ++ " got " ++ xav_trim(Out))};
                    false -> xav_run_gcd_units_rt_loop(
                        al_cdr(Cases),
                        Comp,
                        al_wrap((Cnt + 1)),
                        Verbose,
                        case al_truthy(Verbose) of
                            true -> [("  [OK] " ++ Name ++ " -> " ++ xav_trim(Out)) | LogsRev];
                            false -> LogsRev
                        end
                    )
                end
            end
    end.

%% Run the complete AIR+MIR verifier self-test suite, including optimized and fault-injection cases.
% !caps: (!io !fs !exec !actors !try)
% -spec xav_run_air_suite(string(), string(), any()) -> any().
xav_run_air_suite(Comp, Td, Verbose) ->
    xav_run_air_suite_jobs(Comp, Td, Verbose, 8).

%% Run the legacy, AIR/MIR, GC slot count, and encoder suites plus their regressions in parallel LPT order.
% !caps: (!io !fs !exec !actors !try)
% -spec xav_run_self_test(string(), string(), any(), integer()) -> any().
xav_run_self_test(Comp, Td, Verbose, Jobs) ->
    RtTbls = xav_make_rt_tables(),
    CiLp = xav_write_cmp_i_reg(Td),
    N20Lp = xav_write_n20_reg(Td),
    N22Lp = xav_write_n22_reg(Td),
    AllJobs = [
        al_vec([air, "air:mini_alien:air", "bench/mini_alien.aln", "mini_alien_air", nil]),
        al_vec([air, "air:mini_alien:m4b", "bench/mini_alien.aln", "mini_alien_m4b", true]),
        al_vec([enc, "enc"]),
        al_vec([leg, "leg:xa_fuzz:o2", "tools/xa_fuzz.aln", "xa_fuzz_o2", true]),
        al_vec([leg, "leg:mini_alien:o2", "bench/mini_alien.aln", "mini_alien_o2", true]),
        al_vec([air, "air:hello_pure:air", "examples/hello_pure.aln", "hello_pure_air", nil]),
        al_vec([
            air,
            "air:multicore_actors:air",
            "examples/multicore_actors.aln",
            "multicore_actors_air",
            nil
        ]),
        al_vec([air, "air:verif_targets:air", "bench/verify/verif_targets.aln", "verif_targets_air", nil]),
        al_vec([leg, "leg:xa_fuzz:o1", "tools/xa_fuzz.aln", "xa_fuzz_o1", nil]),
        al_vec([leg, "leg:mini_alien:o1", "bench/mini_alien.aln", "mini_alien_o1", nil]),
        al_vec([leg, "leg:verif_targets:o2", "bench/verify/verif_targets.aln", "verif_targets_o2", true]),
        al_vec([leg, "leg:xa_stdlib:o2", "src/xa_stdlib.aln", "xa_stdlib_o2", true]),
        al_vec([leg, "leg:verif_targets:o1", "bench/verify/verif_targets.aln", "verif_targets_o1", nil]),
        al_vec([leg, "leg:xa_stdlib:o1", "src/xa_stdlib.aln", "xa_stdlib_o1", nil]),
        al_vec([air, "air:hello_pure:m4b", "examples/hello_pure.aln", "hello_pure_m4b", true]),
        al_vec([
            air,
            "air:multicore_actors:m4b",
            "examples/multicore_actors.aln",
            "multicore_actors_m4b",
            true
        ]),
        al_vec([air, "air:verif_targets:m4b", "bench/verify/verif_targets.aln", "verif_targets_m4b", true]),
        al_vec([leg, "leg:reg_cmp_i:o2", CiLp, "reg_cmp_i_o2", true]),
        al_vec([leg, "leg:reg_cmp_i:o1", CiLp, "reg_cmp_i_o1", nil]),
        al_vec([leg, "leg:reg_n20:o2", N20Lp, "reg_n20_o2", true]),
        al_vec([leg, "leg:reg_n20:o1", N20Lp, "reg_n20_o1", nil]),
        al_vec(['air-o2', "air:hello_pure:o2", "examples/hello_pure.aln", "hello_pure_air_o2"]),
        al_vec([
            'air-o2',
            "air:multicore_actors:o2",
            "examples/multicore_actors.aln",
            "multicore_actors_air_o2"
        ]),
        al_vec(['air-o2', "air:verif_targets:o2", "bench/verify/verif_targets.aln", "verif_targets_air_o2"]),
        al_vec([air, "air:reg_n22:air", N22Lp, "reg_n22_air", nil]),
        al_vec([air, "air:reg_n22:m4b", N22Lp, "reg_n22_m4b", true]),
        al_vec(['air-o2', "air:reg_n22:o2", N22Lp, "reg_n22_air_o2"]),
        al_vec([air, "air:funcall_mv:air", xav_air_funcall_mv_path(), "funcall_mv_air", nil]),
        al_vec([air, "air:funcall_mv:m4b", xav_air_funcall_mv_path(), "funcall_mv_m4b", true]),
        al_vec(['air-o2', "air:funcall_mv:o2", xav_air_funcall_mv_path(), "funcall_mv_air_o2"]),
        al_vec([gcd, "gcd"]),
        al_vec(['neg-leg', "neg:leg"]),
        al_vec(['neg-air', "neg:air"])
    ],
    Rmap = xav_st_run_pool(AllJobs, Comp, Td, RtTbls, Verbose, Jobs),
    {values, OkPos, TotFns0, TotInsts0, ErrPos} = xav_collect_leg_pos(xav_self_test_targets(), Rmap, 0, 0, Verbose),
    case (OkPos =:= nil orelse OkPos =:= []) of
        true -> {values, nil, ErrPos};
        false ->
            Rci1 = maps:get("leg:reg_cmp_i:o1", Rmap, nil),
            Rci2 = maps:get("leg:reg_cmp_i:o2", Rmap, nil),
            Rn20a = maps:get("leg:reg_n20:o1", Rmap, nil),
            Rn20b = maps:get("leg:reg_n20:o2", Rmap, nil),
            case ((Rci1 =:= nil orelse Rci1 =:= []) orelse al_null(al_at(Rci1, 0))) of
                true -> {values, nil, ("reg_cmp_i -O1: " ++ case (Rci1 =:= nil orelse Rci1 =:= []) of
    true -> "missing worker result";
    false -> al_at(Rci1, 1)
end)};
                false -> case ((Rci2 =:= nil orelse Rci2 =:= []) orelse al_null(al_at(Rci2, 0))) of
                    true -> {values, nil, ("reg_cmp_i -O2: " ++ case (Rci2 =:= nil orelse Rci2 =:= []) of
    true -> "missing worker result";
    false -> al_at(Rci2, 1)
end)};
                    false -> case ((Rn20a =:= nil orelse Rn20a =:= []) orelse al_null(al_at(Rn20a, 0))) of
                        true -> {values, nil, ("reg_n20 -O1: " ++ case (Rn20a =:= nil orelse Rn20a =:= []) of
    true -> "missing worker result";
    false -> al_at(Rn20a, 1)
end)};
                        false -> case ((Rn20b =:= nil orelse Rn20b =:= []) orelse al_null(al_at(Rn20b, 0))) of
                            true -> {values, nil, ("reg_n20 -O2: " ++ case (Rn20b =:= nil orelse Rn20b =:= []) of
    true -> "missing worker result";
    false -> al_at(Rn20b, 1)
end)};
                            false -> TotFns = al_wrap((TotFns0 + al_wrap((al_wrap((al_at(Rci1, 2) + al_at(Rci2, 2))) + al_wrap((al_at(Rn20a, 2) + al_at(Rn20b, 2))))))),
                            TotInsts = al_wrap((TotInsts0 + al_wrap((al_wrap((al_at(Rci1, 3) + al_at(Rci2, 3))) + al_wrap((al_at(Rn20a, 3) + al_at(Rn20b, 3))))))),
                            RnLeg = maps:get("neg:leg", Rmap, nil),
                            case (RnLeg =:= nil orelse RnLeg =:= []) of
                                true -> {values, nil, "legacy negative test suite missing worker result"};
                                false ->
                                    case al_pairp(al_at(RnLeg, 3)) of
                                        true -> xav_print_lines(al_at(RnLeg, 3));
                                        false -> nil
                                    end,
                                    case al_null(al_at(RnLeg, 0)) of
                                        true -> {values, nil, al_str(al_at(RnLeg, 4))};
                                        false ->
                                            {values, OkAp0, Af0, Mf0, Mi0, ErrAp0} = xav_collect_air_o2(xav_air_o2_self_test_targets(), Rmap, 0, 0, 0, Verbose),
                                            case (OkAp0 =:= nil orelse OkAp0 =:= []) of
                                                true -> {values, nil, ("AIR verification failed: " ++ ErrAp0)};
                                                false ->
                                                    {values, OkAp, Af, Mf, Mi, ErrAp} = xav_collect_air_reg_n22(Rmap, Af0, Mf0, Mi0, Verbose),
                                                    case (OkAp =:= nil orelse OkAp =:= []) of
                                                        true -> {values, nil, ("AIR verification failed: " ++ ErrAp)};
                                                        false ->
                                                            RnAir = maps:get("neg:air", Rmap, nil),
                                                            case (RnAir =:= nil orelse RnAir =:= []) of
                                                                true -> {values, nil, "AIR verification failed: missing negative test worker result"};
                                                                false ->
                                                                    case al_pairp(al_at(RnAir, 3)) of
                                                                        true -> xav_print_lines(al_at(RnAir, 3));
                                                                        false -> nil
                                                                    end,
                                                                    case al_null(al_at(RnAir, 0)) of
                                                                        true -> {values, nil, ("AIR verification failed: " ++ al_str(al_at(RnAir, 4)))};
                                                                        false ->
                                                                            Renc = maps:get("enc", Rmap, nil),
                                                                            case (Renc =:= nil orelse Renc =:= []) of
                                                                                true -> {values, nil, "encoder cross-check failed: missing worker result"};
                                                                                false ->
                                                                                    case is_list(al_at(Renc, 2)) of
                                                                                        true -> print(al_at(Renc, 2));
                                                                                        false -> nil
                                                                                    end,
                                                                                    case al_null(al_at(Renc, 0)) of
                                                                                        true -> {values, nil, ("encoder cross-check failed: " ++ al_at(Renc, 1))};
                                                                                        false ->
                                                                                            xav_st_gcd_summary(
                                                                                                maps:get("gcd", Rmap, nil),
                                                                                                ("targets=4x2 fns=" ++ al_str(TotFns) ++ " insts=" ++ al_str(TotInsts) ++ " neg_rejected=" ++ al_str(al_at(RnLeg, 1)) ++ "/" ++ al_str(al_at(RnLeg, 2))),
                                                                                                ("air_targets=5x2+4xO2 air_fns=" ++ al_str(Af) ++ " air_mir_fns=" ++ al_str(Mf) ++ " air_mir_insts=" ++ al_str(Mi) ++ " air_faults=" ++ al_str(al_at(RnAir, 1)) ++ "/" ++ al_str(al_at(RnAir, 2)) ++ " " ++ al_at(Renc, 1))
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
    end.

%% Print CLI usage and option descriptions for alien-ir-verify.
% !caps: !io
xav_print_help() ->
    print("Alien Pure Native Live IR + AIR/MIR CFG Verifier & 0..176 (174-Opcode) Encoder Cross-Checker"),
    print(""),
    print("Usage: alien-ir-verify [options]"),
    print("  --file <aln>        Dump & verify live IR (-O1 & -O2; or AIR/MIR with --air) of a .aln file"),
    print("  --o1                With --file, verify -O1 only"),
    print("  --o2                With --file, verify -O2 only"),
    print("  --air               Verify AIR-H/AIR-L CFG/SSA/P1 + AIR x86-64 MIR CFG/R1-R4 (with --file or full AIR suite)"),
    print("  --air-file <dump>   Directly verify a dumped AIR module or xa-air-mir-dump S-expression file"),
    print("  --ir-file <ir>      Directly verify a dumped legacy IR S-expression file"),
    print("  --check-encoder     Run exhaustive opcode size + ELF64 vs GAS cross-check"),
    print("  --self-test         Run legacy (4x2 + 80 neg + 9 gcd), AIR/MIR (5x2+4xO2 + 71 neg) & encoder cross-check"),
    print("  --jobs <N>          Parallel worker threads for --self-test / --air (1..16, default: 8)"),
    print("  --compiler <path>   Compiler binary (default: next to this executable)"),
    print("  --verbose, -v       Print per-target verification details"),
    print("  --help, -h          Show this help message"),
    0.

%% Default helper binaries are siblings of this executable (kernel view via /proc, symlinks
%% resolved), never CWD-relative: running a tool inside an untrusted checkout must not
%% execute that checkout's build/ binaries.  Explicit --flag <path> overrides still win.
%% Find the index of the final '/' separator in a path string, or -1 if none.
% -spec xav_last_slash(string(), integer()) -> integer().
xav_last_slash(S, I) ->
    case (I < 0) of
        true -> -1;
        false -> case (al_at(S, I) =:= 47) of
            true -> I;
            false -> xav_last_slash(S, al_wrap((I - 1)))
        end
    end.

%% Resolve the directory containing the running verifier binary via /proc/$PPID/exe.
% !caps: !exec
xav_self_dir() ->
    Ex = sys_exec(["/bin/sh", "-c", "/bin/readlink -f \"/proc/$PPID/exe\" 2>/dev/null"], ""),
    Raw = al_nth(1, Ex),
    N0 = al_len(Raw),
    Out = case ((N0 > 0) andalso (al_at(Raw, al_wrap((N0 - 1))) =:= 10)) of
        true -> al_sub(Raw, 0, al_wrap((N0 - 1)));
        false -> Raw
    end,
    N = al_len(Out),
    case ((al_nth(0, Ex) =:= 0) andalso (N > 1) andalso (al_at(Out, 0) =:= 47)) of
        true ->
            I = xav_last_slash(Out, al_wrap((N - 1))),
            case (I > 0) of
                true -> al_sub(Out, 0, I);
                false -> "/"
            end;
        false -> nil
    end.

%% Build a sibling binary path under the verifier's own install directory.
% -spec xav_default_path(any(), string()) -> string().
xav_default_path(Dir, Name) ->
    case (Dir =:= nil orelse Dir =:= []) of
        true -> "";
        false -> case (Dir =:= "/") of
            true -> ("/" ++ Name);
            false -> (Dir ++ "/" ++ Name)
        end
    end.

%% Populate the default sibling alien-compiler path when --compiler was not supplied.
% !caps: !exec
% -spec xav_fill_defaults(xai_cfg_map()) -> xai_cfg_map().
xav_fill_defaults(Cfg) ->
    case al_null(maps:get("compiler", Cfg, nil)) of
        true -> al_put(Cfg, "compiler", xav_default_path(xav_self_dir(), "alien-compiler"));
        false -> Cfg
    end.

%% Construct the default CLI configuration map before argument parsing.
% -spec xav_default_cfg() -> xai_cfg_map().
xav_default_cfg() ->
    M = #{},
    M_1 = al_put(M, "file", nil),
    M_2 = al_put(M_1, "ir-file", nil),
    M_3 = al_put(M_2, "air-file", nil),
    M_4 = al_put(M_3, "air", nil),
    M_5 = al_put(M_4, "o1-only", nil),
    M_6 = al_put(M_5, "o2-only", nil),
    M_7 = al_put(M_6, "check-encoder", nil),
    M_8 = al_put(M_7, "self-test", nil),
    M_9 = al_put(M_8, "compiler", nil),
    M_10 = al_put(M_9, "jobs", 8),
    M_11 = al_put(M_10, "verbose", nil),
    M_12 = al_put(M_11, "help", nil),
    M_12.

%% Parse a strictly positive decimal integer string for --jobs, returning nil on non-digits.
% -spec xav_parse_pos_int_loop(string(), integer(), integer(), integer()) -> any().
xav_parse_pos_int_loop(S, I, N, Acc) ->
    case (I >= N) of
        true -> Acc;
        false ->
            C = al_at(S, I),
            case ((C >= 48) andalso (C =< 57)) of
                true -> xav_parse_pos_int_loop(S, al_wrap((I + 1)), N, al_wrap((al_wrap((Acc * 10)) + al_wrap((C - 48)))));
                false -> nil
            end
    end.

%% Parse CLI flags and option values into the configuration map, rejecting unknown or incomplete flags.
% -spec xav_parse_args_loop(xai_str_list(), xai_cfg_map()) -> {boolean(), any()}.
xav_parse_args_loop(Args, Cfg) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> [true | Cfg];
        false ->
            A = al_car(Args),
            Rem = al_cdr(Args),
            case ((A =:= "--help") orelse (A =:= "-h")) of
                true -> xav_parse_args_loop(Rem, al_put(Cfg, "help", true));
                false -> case ((A =:= "--verbose") orelse (A =:= "-v")) of
                    true -> xav_parse_args_loop(Rem, al_put(Cfg, "verbose", true));
                    false -> case (A =:= "--o1") of
                        true -> xav_parse_args_loop(Rem, al_put(Cfg, "o1-only", true));
                        false -> case (A =:= "--o2") of
                            true -> xav_parse_args_loop(Rem, al_put(Cfg, "o2-only", true));
                            false -> case (A =:= "--air") of
                                true -> xav_parse_args_loop(Rem, al_put(Cfg, "air", true));
                                false -> case (A =:= "--check-encoder") of
                                    true -> xav_parse_args_loop(Rem, al_put(Cfg, "check-encoder", true));
                                    false -> case (A =:= "--self-test") of
                                        true -> xav_parse_args_loop(Rem, al_put(Cfg, "self-test", true));
                                        false -> case (A =:= "--jobs") of
                                            true -> case (Rem =:= nil orelse Rem =:= []) of
                                                true -> [nil | "missing value for --jobs"];
                                                false ->
                                                    Sv = al_car(Rem),
                                                    Jv = case (al_len(Sv) =:= 0) of
                                                        true -> nil;
                                                        false -> xav_parse_pos_int_loop(Sv, 0, al_len(Sv), 0)
                                                    end,
                                                    case ((Jv =:= nil orelse Jv =:= []) orelse (Jv < 1) orelse (Jv > 16)) of
                                                        true -> [nil | ("invalid --jobs value (expected 1..16): " ++ Sv)];
                                                        false -> xav_parse_args_loop(al_cdr(Rem), al_put(Cfg, "jobs", Jv))
                                                    end
                                            end;
                                            false -> case (A =:= "--file") of
                                                true -> case (Rem =:= nil orelse Rem =:= []) of
                                                    true -> [nil | "missing value for --file"];
                                                    false -> xav_parse_args_loop(al_cdr(Rem), al_put(Cfg, "file", al_car(Rem)))
                                                end;
                                                false -> case (A =:= "--ir-file") of
                                                    true -> case (Rem =:= nil orelse Rem =:= []) of
                                                        true -> [nil | "missing value for --ir-file"];
                                                        false -> xav_parse_args_loop(al_cdr(Rem), al_put(Cfg, "ir-file", al_car(Rem)))
                                                    end;
                                                    false -> case (A =:= "--air-file") of
                                                        true -> case (Rem =:= nil orelse Rem =:= []) of
                                                            true -> [nil | "missing value for --air-file"];
                                                            false -> xav_parse_args_loop(al_cdr(Rem), al_put(Cfg, "air-file", al_car(Rem)))
                                                        end;
                                                        false -> case (A =:= "--compiler") of
                                                            true -> case (Rem =:= nil orelse Rem =:= []) of
                                                                true -> [nil | "missing value for --compiler"];
                                                                false -> xav_parse_args_loop(al_cdr(Rem), al_put(Cfg, "compiler", al_car(Rem)))
                                                            end;
                                                            false -> [nil | ("unknown argument: " ++ A)]
                                                        end
                                                    end
                                                end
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

%% Clean up the scratch directory, print timed PASS/FAIL summary, and return exit code 0 or 1.
% !caps: (!io !fs-ro !exec)
% -spec xav_finish(any(), any(), boolean(), string()) -> integer().
xav_finish(Td, T0, OkP, Msg) ->
    _Rm = xav_rm_rf(Td),
    Ms = xav_ms_since(T0),
    case al_truthy(OkP) of
        true ->
            print(("IR-VERIFY PASS (" ++ al_str(Ms) ++ " ms): " ++ Msg)),
            0;
        false ->
            xav_write_stderr(("IR-VERIFY FAIL (" ++ al_str(Ms) ++ " ms): " ++ Msg ++ "\n")),
            1
    end.

%% Verify a single .aln source file under -O1, -O2, or both according to CLI flags.
% !caps: (!io !fs-ro !exec !try)
% -spec xav_run_file_mode(xai_cfg_map(), string(), any()) -> integer().
xav_run_file_mode(Cfg, Td, T0) ->
    Comp = maps:get("compiler", Cfg, nil),
    Lp = maps:get("file", Cfg, nil),
    AirP = maps:get("air", Cfg, nil),
    O1Only = maps:get("o1-only", Cfg, nil),
    O2Only = maps:get("o2-only", Cfg, nil),
    DoO1 = case (not al_truthy(O2Only)) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            O1Only
    end,
    DoO2 = case (not al_truthy(O1Only)) of
        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
        _ ->
            O2Only
    end,
    case (not al_truthy(xav_file_exists_p(Lp))) of
        true -> xav_finish(Td, T0, nil, ("source file not found: " ++ Lp));
        false -> case al_truthy(AirP) of
            true -> RtTbls = xav_make_rt_tables(),
            {values, Ok1, M1, Af1, Mf1, Mi1} = xav_verify_lisp_air_rt(Comp, Lp, Td, "file_air", nil, RtTbls),
            case (Ok1 =:= nil orelse Ok1 =:= []) of
                true -> xav_finish(Td, T0, nil, (Lp ++ " (--backend air): " ++ M1));
                false ->
                    {values, Ok2, M2, Af2, Mf2, Mi2} = xav_verify_lisp_air_rt(Comp, Lp, Td, "file_m4b", true, RtTbls),
                    case (Ok2 =:= nil orelse Ok2 =:= []) of
                        true -> xav_finish(Td, T0, nil, (Lp ++ " (--backend air-m4b): " ++ M2));
                        false -> case al_truthy(O2Only) of
                            true -> {values, Ok3, M3, Af3, Mf3, Mi3} = xav_verify_lisp_air_o2_rt(Comp, Lp, Td, "file_air_o2", RtTbls),
                            case (Ok3 =:= nil orelse Ok3 =:= []) of
                                true -> xav_finish(Td, T0, nil, (Lp ++ " (--backend air -O2): " ++ M3));
                                false ->
                                    xav_finish(
                                        Td,
                                        T0,
                                        true,
                                        ("air-file=" ++ Lp ++ " air(air_fns=" ++ al_str(Af1) ++ ",mir_fns=" ++ al_str(Mf1) ++ ",mir_insts=" ++ al_str(Mi1) ++ ")" ++ " air-m4b(air_fns=" ++ al_str(Af2) ++ ",mir_fns=" ++ al_str(Mf2) ++ ",mir_insts=" ++ al_str(Mi2) ++ ")" ++ " air-o2(air_fns=" ++ al_str(Af3) ++ ",mir_fns=" ++ al_str(Mf3) ++ ",mir_insts=" ++ al_str(Mi3) ++ ")")
                                    )
                            end;
                            false -> xav_finish(
                                Td,
                                T0,
                                true,
                                ("air-file=" ++ Lp ++ " air(air_fns=" ++ al_str(Af1) ++ ",mir_fns=" ++ al_str(Mf1) ++ ",mir_insts=" ++ al_str(Mi1) ++ ")" ++ " air-m4b(air_fns=" ++ al_str(Af2) ++ ",mir_fns=" ++ al_str(Mf2) ++ ",mir_insts=" ++ al_str(Mi2) ++ ")")
                            )
                        end
                    end
            end;
            false -> {values, Ok1_1, Msg1, Nf1, Ni1} = case al_truthy(DoO1) of
                true -> xav_verify_lisp_opt(Comp, Lp, Td, "file_o1", nil);
                false -> {values, true, "OK", 0, 0}
            end,
            case (Ok1_1 =:= nil orelse Ok1_1 =:= []) of
                true -> xav_finish(Td, T0, nil, (Lp ++ " (-O1): " ++ Msg1));
                false ->
                    {values, Ok2_1, Msg2, Nf2, Ni2} = case al_truthy(DoO2) of
                        true -> xav_verify_lisp_opt(Comp, Lp, Td, "file_o2", true);
                        false -> {values, true, "OK", 0, 0}
                    end,
                    case (Ok2_1 =:= nil orelse Ok2_1 =:= []) of
                        true -> xav_finish(Td, T0, nil, (Lp ++ " (-O2): " ++ Msg2));
                        false ->
                            xav_finish(
                                Td,
                                T0,
                                true,
                                ("file=" ++ Lp ++ case al_truthy(DoO1) of
                                    true -> (" -O1(fns=" ++ al_str(Nf1) ++ ",insts=" ++ al_str(Ni1) ++ ")");
                                    false -> ""
                                end ++ case al_truthy(DoO2) of
                                    true -> (" -O2(fns=" ++ al_str(Nf2) ++ ",insts=" ++ al_str(Ni2) ++ ")");
                                    false -> ""
                                end)
                            )
                    end
            end
        end
    end.

%% Exported CLI entrypoint dispatching --ir-file, --file, --check-encoder, and --self-test modes.
% !caps: (!io !fs !exec !actors !try)
xa_cli_main() ->
    T0 = sys_time_ns(),
    Pres = xav_parse_args_loop(al_cdr(sys_argv()), xav_default_cfg()),
    case al_null(al_car(Pres)) of
        true -> xav_err(al_cdr(Pres));
        false ->
            Cfg = xav_fill_defaults(al_cdr(Pres)),
            case al_truthy(maps:get("help", Cfg, nil)) of
                true -> xav_print_help();
                false -> case (not al_null(maps:get("ir-file", Cfg, nil))) of
                    true -> Irp = maps:get("ir-file", Cfg, nil),
                    {values, Ok, Msg, Nf, Ni} = xav_verify_ir_file(Irp),
                    case al_truthy(Ok) of
                        true -> xav_finish(nil, T0, true, ("ir-file=" ++ Irp ++ " fns=" ++ al_str(Nf) ++ " insts=" ++ al_str(Ni)));
                        false -> xav_finish(nil, T0, nil, (Irp ++ ": " ++ Msg))
                    end;
                    false -> case (not al_null(maps:get("air-file", Cfg, nil))) of
                        true -> Ap = maps:get("air-file", Cfg, nil),
                        {values, Ok_1, Msg_1, Af, Mf, Mi} = xav_verify_air_file(Ap),
                        case al_truthy(Ok_1) of
                            true ->
                                xav_finish(
                                    nil,
                                    T0,
                                    true,
                                    ("air-file=" ++ Ap ++ " air_fns=" ++ al_str(Af) ++ " mir_fns=" ++ al_str(Mf) ++ " mir_insts=" ++ al_str(Mi))
                                );
                            false -> xav_finish(nil, T0, nil, (Ap ++ ": " ++ Msg_1))
                        end;
                        false -> case (al_truthy(maps:get("self-test", Cfg, nil)) orelse
                            al_truthy(maps:get("check-encoder", Cfg, nil)) orelse
                            al_truthy(maps:get("air", Cfg, nil)) orelse
                            (not al_null(maps:get("file", Cfg, nil)))) of
                            true -> Comp = maps:get("compiler", Cfg, nil),
                            case (not al_truthy(xav_file_exists_p(Comp))) of
                                true -> xav_err(("compiler not found: " ++ Comp));
                                false ->
                                    TdRes = xav_mktemp_dir(),
                                    case al_null(al_car(TdRes)) of
                                        true -> xav_err(al_cdr(TdRes));
                                        false ->
                                            Td = al_cdr(TdRes),
                                            case al_truthy(maps:get("self-test", Cfg, nil)) of
                                                true -> {values, Ok_2, Msg_2} = xav_run_self_test(Comp, Td, maps:get("verbose", Cfg, nil), maps:get("jobs", Cfg, nil)),
                                                xav_finish(Td, T0, Ok_2, Msg_2);
                                                false -> case al_truthy(maps:get("check-encoder", Cfg, nil)) of
                                                    true -> {values, Ok_3, Msg_3} = xav_run_check_encoder(Comp, Td),
                                                    xav_finish(Td, T0, Ok_3, Msg_3);
                                                    false -> case (al_truthy(maps:get("air", Cfg, nil)) andalso al_null(maps:get("file", Cfg, nil))) of
                                                        true -> {values, Ok_4, Msg_4} = xav_run_air_suite_jobs(Comp, Td, maps:get("verbose", Cfg, nil), maps:get("jobs", Cfg, nil)),
                                                        xav_finish(Td, T0, Ok_4, Msg_4);
                                                        false -> xav_run_file_mode(Cfg, Td, T0)
                                                    end
                                                end
                                            end
                                    end
                            end;
                            false -> xav_print_help(),
                            1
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

al_int(X) when is_integer(X) -> X;
al_int(X) when is_float(X) -> trunc(X);
al_int(S) when is_list(S) ->
    case string:to_integer(string:trim(S, leading)) of
        {N, _} when is_integer(N) -> N;
        _ -> 0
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

