% [Alien pure view (erlang) | 480 fns, 0 structs | 33 effectful]
-module(alien_mod).
-export([xaire_fx_half/0, xaire_fx_mod/0, xaire_i64_min/0, xaire_i64_max/0, xaire_i64_half/0, xaire_u64_mod/0, xaire_u32_mod/0, xaire_fixnum_p/1, xaire_fx_wrap/1, xaire_i64_wrap/1, xaire_pow2_loop/2, xaire_pow2/1, xaire_type_bits/1, xaire_type_bytes/1, xaire_int_wrap/2, xaire_uwrap/2, xaire_u64_binop/3, xaire_u64_and/2, xaire_u64_or/2, xaire_u64_xor/2, xaire_u64_not/2, xaire_popcnt_loop/2, xaire_popcnt/2, xaire_bitlen_loop/2, xaire_clz64/1, xaire_ctz_loop/2, xaire_ctz64/1, xaire_bswap_loop/3, xaire_bswap/2, xaire_rotr32/3, xaire_trunc_div/2, xaire_trunc_rem/2, xaire_list_len_loop/2, xaire_list_len/1, xaire_proper_list_p/1, xaire_rev_append/2, xaire_append/2, xaire_list_set_loop/5, xaire_list_set/3, xaire_list_every/2, xaire_list_map_loop/3, xaire_join_sp_loop/2, xaire_join_sp/1, xaire_hex_val/1, xaire_parse_hex_loop/4, xaire_parse_hex/1, xaire_all_digits_p/3, xaire_parse_int_str/1, xaire_hex_digit_ch/1, xaire_to_hex_loop/2, xaire_to_hex/1, xaire_ident_str/1, xaire_val_ident_str/1, xaire_list_to_vec/1, xaire_vec_to_list_loop/3, xaire_vec_to_list/1, xaire_f64_two64/0, xaire_f64_neg_zero/0, xaire_f64_nan/0, xaire_f64_inf/0, xaire_f64_ninf/0, xaire_f64_nan_p/1, xaire_f64_neg_zero_p/1, xaire_f64_ldexp/2, xaire_bits_to_f64/1, xaire_f64_scale_step/4, xaire_f64_to_bits/1, xaire_bits32_to_f64/1, xaire_f64_to_bits32/1, xaire_round_f32/1, xaire_cvt_f64_to_i64/1, xaire_round_dyadic_f64/3, xaire_round_dyadic_f32/3, xaire_f64_unpack_fin/1, xaire_fma_core/4, xaire_f64_fma/3, xaire_f32_fma/3, xaire_fcmp/3, xaire_mk_i64/1, xaire_mk_int_typed/2, xaire_mk_f64/1, xaire_mk_ptr/1, xaire_mk_b1/1, xaire_mk_vec/2, xaire_mk_href/2, xaire_mk_clo/2, xaire_mk_struct/2, xaire_mk_aobj/2, xaire_tag_head_p/2, xaire_raw_p/1, xaire_mk_fut/1, xaire_special_val_p/1, xaire_unwrap_int/1, xaire_unwrap_strict_int/1, xaire_unwrap_f64/1, xaire_b1_true_p/1, xaire_deref/2, xaire_wrap_arena/2, xaire_push_all_wl/2, xaire_push_map_wl/3, xaire_check_no_dead_wl/3, xaire_push_zip_wl/3, xaire_push_map_cmp_wl/4, xaire_href_bigint_mag/4, xaire_href_bigint_val/2, xaire_href_raw_struct_fields/6, xaire_deref_mem/3, xaire_reify_mem_collect_spine/3, xaire_reify_mem_loop/4, xaire_map_from_reified/2, xaire_reify_mem_val/2, xaire_key_canon_loop/2, xaire_map_key/2, xaire_mkv_tag/1, xaire_mkv_p/1, xaire_mkv_val/1, xaire_mkv_key/2, xaire_nanreg_key/0, xaire_nanreg_key_p/1, xaire_map_nanreg/1, xaire_map_put_key/4, xaire_map_get_key/3, xaire_map_count/1, xaire_map_merge/2, xaire_fvec_nan_eq_p/5, xaire_nan_equal_wl/1, xaire_nanreg_take/3, xaire_map_entries_loop/4, xaire_map_entries/1, xaire_map_orig_keys/1, xaire_entries_orig_keys/2, xaire_map_has_mkv_p/2, xaire_map_plain/1, xaire_plain_from_entries/2, xaire_map_plain_pairs/1, xaire_entries_plain_pairs/2, xaire_reify_mem_list/4, xaire_href_raw_payload_eq/6, xaire_href_vec_push_wl/6, xaire_href_raw_vs_vec_eq/7, xaire_deep_equal_wl/3, xaire_list_len_deref/3, xaire_rt_list_length/4, xaire_rev_append_deref/4, xaire_record_alloc_gen/5, xaire_evac_href_step/9, xaire_evac_finish/5, xaire_evac_map_pairs/3, xaire_evac_push/5, xaire_evacuate_list/5, xaire_fmt_f64/1, xaire_fmt_list_join/3, xaire_push_map_fmt_rev/2, xaire_fmt_vec_elems/3, xaire_fmt_loop/2, xaire_quote_form_rev_p/1, xaire_collect_pair/2, xaire_push_sep_items_rev/2, xaire_push_sep_items/2, xaire_format_val/1, xaire_kind_info/1, xaire_tc_slot_info/1, xaire_tc_slot_qwords/1, xaire_val_tag/3, xaire_href_hdr_kind/2, xaire_guard_kind_p/1, xaire_val_is_kind_p/4, xaire_val_len/3, xaire_check_fact/6, xaire_check_facts_list/6, xaire_hp_init/0, xaire_tc_init/0, xaire_val_to_word64/1, xaire_word64_to_val/1, xaire_fix_word_to_val/1, xaire_word_as_u64/1, xaire_word_as_val/1, xaire_read_byte/2, xaire_write_byte/3, xaire_read_bytes_le_loop/5, xaire_write_bytes_le_loop/5, xaire_mem_load/3, xaire_mem_store/4, xaire_mem_store_safe/5, xaire_check_addr_live/3, xaire_base_addr/3, xaire_memcpy_words_loop/5, xaire_zero_mem_loop/4, xaire_memcpy_words_rev_loop/4, xaire_memcpy_loop/5, xaire_memcpy_rev_loop/4, xaire_memcpy/4, xaire_memset_loop/5, xaire_ok/1, xaire_err/1, xaire_err_p/1, xaire_parse_map_loop/3, xaire_safe_parse_lisp/1, xaire_scalar_type_p/1, xaire_vec_elem_p/1, xaire_parse_type/1, xaire_fact_valid_str_p/1, xaire_parse_fact/1, xaire_parse_facts_loop/2, xaire_parse_param/1, xaire_parse_params_loop/2, xaire_parse_rets_loop/2, xaire_hex_imm_p/1, xaire_scan_digits/3, xaire_fl_lit_valid_p/1, xaire_parse_f64_str/1, xaire_parse_f_operand/1, xaire_parse_simple_op/1, xaire_parse_blk_ref_args/2, xaire_parse_blk_ref/1, xaire_parse_operand/1, xaire_parse_op_list/2, xaire_op_takes_type0_p/1, xaire_op_takes_sym0_p/1, xaire_type_form_p/1, xaire_parse_type_arg0/1, xaire_parse_sym_arg0/1, xaire_parse_kind_arg0/1, xaire_parse_fact_arg/1, xaire_parse_sw_key/1, xaire_sw_key_tag_list_p/1, xaire_parse_sw_key_group/3, xaire_parse_sw_arm/1, xaire_parse_sw_arms/2, xaire_all_sw_arms_p/1, xaire_grouped_sw_arms_p/1, xaire_default_clause_p/1, xaire_op_tag_hd_p/1, xaire_parse_hcase_flat/2, xaire_parse_hcase_tail/1, xaire_parse_typed0_rest/2, xaire_parse_sym0_rest/2, xaire_parse_op_args/2, xaire_clause_head_p/1, xaire_split_tail_clauses/2, xaire_parse_clauses/4, xaire_parse_dst_spec/1, xaire_parse_dsts_loop/2, xaire_single_typed_dst_p/1, xaire_parse_dsts/1, xaire_parse_inst/1, xaire_split_switch_flat/2, xaire_parse_term/1, xaire_parse_blk_body/2, xaire_parse_block/1, xaire_reg_params_types/2, xaire_reg_dsts_types/4, xaire_reg_insts_types/4, xaire_parse_blocks_loop/4, xaire_parse_func/1, xaire_byte_int_p/1, xaire_byte_list_ok_p/1, xaire_byte_vec_to_list/4, xaire_extract_byte_list/1, xaire_byte_list_to_str_loop/2, xaire_str_to_cbytes_loop/4, xaire_resolve_data_val/2, xaire_parse_mod_items/4, xaire_parse_module/1, xaire_req_int/2, xaire_req_f64/2, xaire_op_val_type/2, xaire_check_params_facts/5, xaire_bind_params_loop/7, xaire_jump_to_blk/4, xaire_drop_catches_for_frame/2, xaire_unwind_arenas_to/3, xaire_str_hash56_loop/4, xaire_str_hash56/1, xaire_boxed_f64_binop/4, xaire_boxed_f64_cmp/3, xaire_rt_fold_base/1, xaire_rt_num_binop/5, xaire_rt_num_cmp/4, xaire_check_str_range/5, xaire_href_totb/2, xaire_href_vec_to_list/5, xaire_rt_unbox_f64/3, xaire_req_fixnum/3, xaire_rt_string_find/2, xaire_clamp_str_idx/2, xaire_rt_nth_loop/4, xaire_rt_reverse_loop/4, xaire_rt_f64_to_int/2, xaire_packed_rt_spec/1, xaire_packed_deref/4, xaire_packed_list/5, xaire_packed_args/5, xaire_packed_apply/5, xaire_call_packed_rt/4, xaire_byte_op/1, xaire_byte_concat/4, xaire_byte_indexed/7, xaire_call_byte_op/3, xaire_deref_live_href/3, xaire_rt_pair_p/1, xaire_rt_string_eq_at/3, xaire_rt_join_loop/7, xaire_rt_string_join/4, xaire_rt_sequence/5, xaire_rt_type_name/2, xaire_rt_pair_field/4, xaire_rt_accessor/4, xaire_rt_list_search/5, xaire_rt_append_prefix/2, xaire_rt_append_loop/6, xaire_rt_map_op/6, xaire_rt_map_pairs/6, xaire_fmt_fn_sentinel/1, xaire_fmt_raw_tag/1, xaire_href_opaque_sexp/3, xaire_reify_collect_spine/5, xaire_reify_sexp_loop/7, xaire_reify_sexp_val/4, xaire_collect_reified_pair/2, xaire_reify_proper_list_p/1, xaire_format_sexp_loop/2, xaire_format_sexp_reified/1, xaire_fresh_raw_prefix/2, xaire_str_replace_loop/5, xaire_apply_raw_subs/2, xaire_subst_raw_loop/6, xaire_format_program_reified/2, xaire_rt_text_op/6, xaire_rt_fx/3, xaire_rt_fx_name/1, xaire_call_rt/3, xaire_all_strs_p/1, xaire_deref_list/3, xaire_resolve_idx/3, xaire_eval_h_num_op/4, xaire_eval_h_fx_op/3, xaire_eval_h_cmp/5, xaire_eval_l_int2/4, xaire_host_tag5_subtag/1, xaire_host_load_shortcut/5, xaire_host_loadx_shortcut/6, xaire_eval_l_ovf/3, xaire_eval_l_cmp/3, xaire_eval_l_float/3, xaire_simd_lane_to_f64/2, xaire_simd_f64_to_lane/2, xaire_simd_lane_add/3, xaire_simd_lane_mul/3, xaire_simd_lane_fma/4, xaire_simd_lane_cmpeq/3, xaire_simd_map2/5, xaire_simd_or_loop/4, xaire_simd_widen_loop/5, xaire_simd_drop/2, xaire_simd_take/3, xaire_simd_map3/5, xaire_simd_bcast_loop/3, xaire_simd_load_loop/7, xaire_simd_store_loop/6, xaire_simd_movemask_loop/4, xaire_simd_vec_matches_mty_p/2, xaire_simd_reduce_op_ok_p/2, xaire_simd_reduce_loop/4, xaire_cpu_has_p/1, xaire_extract_mty_and_rest/2, xaire_cas_eq_p/3, xaire_eval_l_mem/2, xaire_alloc_fill_loop/5, xaire_eval_simd/2, xaire_match_sw_key_p/2, xaire_match_case_arms/3, xaire_var_results_p/1, xaire_call_fills_results_p/2, xaire_rg_remove/3, xaire_rg_add/2, xaire_term_retguard/1, xaire_push_tail_rg/2, xaire_check_rgs_loop/4, xaire_apply_frame_rgs/4, xaire_exec_call_clo/6, xaire_exec_call/5, xaire_fold_rt_binop/4, xaire_map_new_loop/3, xaire_packed_builtin_label/3, xaire_call_builtin_vals/3, xaire_save_result_count/4, xaire_read_result_count/3, xaire_save_call_result_count/3, xaire_insts_has_clo_self_p/3, xaire_fn_uses_clo_self_p/1, xaire_trap_err_msg/1, xaire_find_try_frame/1, xaire_restore_try_st/5, xaire_unwind_trap_frame/4, xaire_unwind_trap/2, xaire_return_rvals/4, xaire_raw_struct_set/6, xaire_exec_vec_set_or_put/5, xaire_exec_write_stdout/4, xaire_exec_xa_try/4, xaire_exec_force/4, xaire_frame_live_p/2, xaire_live_task_recs/2, xaire_push_task_rec/3, xaire_count_arenas_from/3, xaire_task_arena_depth/3, xaire_exec_clo_call/5, xaire_flatten_apply_tail/4, xaire_flatten_apply_args/4, xaire_fit_mv_vals/3, xaire_drop_arenas_for_frame/3, xaire_result_count_attr/3, xaire_take_result_count/2, xaire_ret_result_count/2, xaire_unwind_cstk_to/2, xaire_fmt_vals_list/2, xaire_fmt_trap_vals/4, xaire_coerce_cli_arg/2, xaire_coerce_cli_args/3, xaire_write_raw_bytes_loop/4, xaire_materialize_raw_data_loop/4, xaire_tc_captured_stdout/1, xaire_eval_module_opts/6, xaire_eval_module/5, xaire_run_src/5, xaire_run_src_io/5, xaire_res_ok_str/1, xaire_run_all_self_tests/0, xaire_repeat_wrap/2, xaire_repeat_wrap_loop/3, xaire_str_word/5, xaire_report_self_tests/3, xaire_print_help/0, xaire_default_cfg/0, xaire_parse_cli/2, xaire_parse_cli_args_str/1, xaire_usage_err/1, xaire_read_cli_file/1, xa_cli_main/0]).
-export_type([xaae_str_list/0, xaae_int_list/0, xaae_gen_set/0, xaae_int_map/0, xaae_mem_map/0, xaae_str_map/0, xaae_env_map/0, xaae_arena_stack/0, xaae_fmt_stk/0, xaae_parse_res/0, xaae_pair_list/2, xaae_pred/1, xaae_any_list/0, xaae_any_vec/0, xaae_st_result/0, xaae_st_list/0, xaae_state/0]).

%% Homogeneous list of strings (formatted tokens, function order, CLI args).
-type xaae_str_list() :: list(string()).

%% Homogeneous list of fixnum integers (0..255 byte lists, kind metadata, unpacked float parts).
-type xaae_int_list() :: list(integer()).

%% Set of exited/dead arena generation ids (`gen -> bool`).
-type xaae_gen_set() :: #{integer() => boolean()}.

%% Map from virtual addresses to fixnum metadata (arena generation ids or allocation byte sizes).
-type xaae_int_map() :: #{integer() => integer()}.

%% Sparse word-addressed virtual memory and Thread Context slot map (`addr/offset -> word/val`).
-type xaae_mem_map() :: #{integer() => any()}.

%% String-keyed metadata table (blocks, functions, data labels, SSA valtypes, CLI config).
-type xaae_str_map() :: #{string() => any()}.

%% Runtime SSA environment mapping string var names and symbol MV-count tags to values.
-type xaae_env_map() :: #{any() => any()}.

%% Stack of active arena frames pairing `(gen-id . owner-frame-id)`.
-type xaae_arena_stack() :: list({integer(), integer()}).

%% Explicit tail-recursive formatter stack of `(0 . literal-str)` and `(1 . runtime-val)` entries.
-type xaae_fmt_stk() :: list({integer(), any()}).

%% Parser result pair `(t . value)` on success or `(nil . error-msg)` on failure.
-type xaae_parse_res() :: {boolean(), any()}.

%% Homogeneous list of key-value or element pairs.
-type xaae_pair_list(A, B) :: list({A, B}).

%% Unary predicate function type.
-type xaae_pred(A) :: fun((A) -> boolean()).

%% Homogeneous list of arbitrary runtime or AST values.
-type xaae_any_list() :: list(any()).

%% Homogeneous flat vector of arbitrary runtime or AST values.
-type xaae_any_vec() :: list(any()).

%% Self-test case outcome #(name passed-p got-str expected-str).
-type xaae_st_result() :: {string(), boolean(), string(), string()}.

%% List of recorded self-test case outcomes.
-type xaae_st_list() :: list(xaae_st_result()).

%% Engine state is private to the interpreter; AIR values never observe this representation.
-type xaae_state() :: list(any()).

%% Recursively expands `xaire-ok*` bindings into nested `(bind (ok v ...) ...)` short-circuit guards.
% local
xaire_expand_ok_star_(Bnds, Body, Ogs, Idx) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true ->
            case al_null(al_cdr(Body)) of
                true -> al_car(Body);
                false -> al_cons(progn, Body)
            end;
        false ->
            B = al_car(Bnds),
            Lhs = al_car(B),
            Expr = al_car(al_cdr(B)),
            OkSym = al_sym((al_str(Ogs) ++ "_" ++ al_str(Idx))),
            Rest = xaire_expand_ok_star_(al_cdr(Bnds), Body, Ogs, (Idx + 1)),
            case (is_list(Lhs) andalso Lhs =/= []) of
                true -> [bind, al_cons(OkSym, Lhs), Expr, ['if', [null, OkSym], [values, nil, al_car(Lhs)], Rest]];
                false -> [bind, [OkSym, Lhs], Expr, ['if', [null, OkSym], [values, nil, Lhs], Rest]]
            end
    end.

%% Threads `(values ok val)` computations sequentially, short-circuiting on `(null ok)` with `(values nil val)`.
% @macro
xaire_ok_star_(Bindings, Body) ->
    xaire_expand_ok_star_(Bindings, Body, 'ok#', 0).

%% Expands to the standard interpreter trap multi-value `(values nil (list 'trap kind msg))`.
% @macro
xaire_trap(Kind, Msg) ->
    [values, nil, [list, [quote, trap], Kind, Msg]].

%% Guards an exact argument count for runtime routine `rname`, trapping with canonical arity wording on mismatch.
% @macro
xaire_req_arity(N, Rname, Vals, Body) ->
    Suffix = case (N == 1) of
        true -> " expects 1 arg";
        false -> (" expects " ++ (al_str(N) ++ " args"))
    end,
    Msg = case is_list(Rname) of
        true -> (Rname ++ Suffix);
        false -> [cat, Rname, Suffix]
    end,
    ThenExpr = case al_null(al_cdr(Body)) of
        true -> al_car(Body);
        false -> al_cons(progn, Body)
    end,
    ['if', ['=', ['xaire-list-len', Vals], N], ThenExpr, [values, nil, [list, [quote, trap], "arity", Msg]]].

%% Guards a minimum argument count for instruction `op`, trapping with canonical arity wording on shortage.
% @macro
xaire_req_min_arity(N, Op, Args, Body) ->
    Suffix = case (N == 1) of
        true -> " expects 1 arg";
        false -> (" expects " ++ (al_str(N) ++ " args"))
    end,
    Msg = case is_list(Op) of
        true -> (Op ++ Suffix);
        false -> [cat, Op, Suffix]
    end,
    ThenExpr = case al_null(al_cdr(Body)) of
        true -> al_car(Body);
        false -> al_cons(progn, Body)
    end,
    ['if', ['<', ['xaire-list-len', Args], N], [values, nil, [list, [quote, trap], "arity", Msg]], ThenExpr].

%% Half-modulus (2^60) used for two's-complement sign folding of 61-bit fixnums.
xaire_fx_half() ->
    1152921504606846976.

%% Full 61-bit wraparound modulus (2^61) for h.fx.* wrapping arithmetic.
xaire_fx_mod() ->
    2305843009213693952.

%% Signed 64-bit minimum (-2^63), also used as the IEEE-754 f64->i64 overflow/NaN sentinel.
xaire_i64_min() ->
    -9223372036854775808.

%% Signed 64-bit maximum (2^63 - 1) for AIR-L i64 bounds and overflow checks.
xaire_i64_max() ->
    9223372036854775807.

%% Unsigned 64-bit sign-bit threshold (2^63) for two's-complement wrapping and f64 sign bits.
xaire_i64_half() ->
    9223372036854775808.

%% Full 64-bit modulus (2^64) for AIR-L unsigned wrapping and high-half multiply scaling.
xaire_u64_mod() ->
    18446744073709551616.

%% Full 32-bit modulus (2^32) for splitting 64-bit bitwise ops into fixnum-safe halves.
xaire_u32_mod() ->
    4294967296.

%% Checks whether a runtime value is a non-float integer within the signed 61-bit fixnum range.
% -spec xaire_fixnum_p(any()) -> boolean().
xaire_fixnum_p(V) ->
    (is_number(V) andalso (V >= -1152921504606846976) andalso (V =< 1152921504606846975)).

%% Wraps an arbitrary integer into signed 61-bit two's-complement range for h.fx.* ops.
xaire_fx_wrap(N) ->
    R = al_mod(N, xaire_fx_mod()),
    case (R >= xaire_fx_half()) of
        true -> (R - xaire_fx_mod());
        false -> R
    end.

%% Host fixnums fit in signed i64. Keep the original modulo path for boxed integers.
xaire_i64_wrap(N) ->
    case al_truthy(xaire_fixnum_p(N)) of
        true -> N;
        false ->
            R = al_mod(N, xaire_u64_mod()),
            case (R >= xaire_i64_half()) of
                true -> (R - xaire_u64_mod());
                false -> R
            end
    end.

%% Tail-recursive accumulator for computing 2^k in chunked 16/4/1-bit steps.
xaire_pow2_loop(K, Acc) ->
    case (K =< 0) of
        true -> Acc;
        false -> case (K >= 16) of
            true -> xaire_pow2_loop((K - 16), (Acc * 65536));
            false -> case (K >= 4) of
                true -> xaire_pow2_loop((K - 4), (Acc * 16));
                false -> xaire_pow2_loop((K - 1), (Acc * 2))
            end
        end
    end.

%% Computes exact integer 2^k (clamping non-positive exponents to 1) for bit-width masks and shifts.
xaire_pow2(K) ->
    case (K =< 0) of
        true -> 1;
        false -> xaire_pow2_loop(K, 1)
    end.

%% Maps an AIR scalar type name to its bit width (1..64) for integer wrapping and sign/zero extension.
% -spec xaire_type_bits(any()) -> integer().
xaire_type_bits(Ty) ->
    case (Ty =:= "i8") of
        true -> 8;
        false -> case (Ty =:= "i16") of
            true -> 16;
            false -> case (Ty =:= "i32") of
                true -> 32;
                false -> case (Ty =:= "i64") of
                    true -> 64;
                    false -> case (Ty =:= "f32") of
                        true -> 32;
                        false -> case (Ty =:= "f64") of
                            true -> 64;
                            false -> case (Ty =:= "ptr") of
                                true -> 64;
                                false -> case (Ty =:= "val") of
                                    true -> 64;
                                    false -> case (Ty =:= "b1") of
                                        true -> 1;
                                        false -> 64
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Computes byte size of an AIR scalar or SIMD vector type for memory alignment and stride calculations.
% -spec xaire_type_bytes(any()) -> integer().
xaire_type_bytes(Ty) ->
    case is_list(Ty) of
        true -> case (Ty =:= "i8") of
            true -> 1;
            false -> case (Ty =:= "i16") of
                true -> 2;
                false -> case (Ty =:= "i32") of
                    true -> 4;
                    false -> case (Ty =:= "f32") of
                        true -> 4;
                        false -> case (Ty =:= "b1") of
                            true -> 1;
                            false -> case ((Ty =:= "i64") orelse (Ty =:= "f64") orelse (Ty =:= "ptr") orelse (Ty =:= "val")) of
                                true -> 8;
                                false -> 8
                            end
                        end
                    end
                end
            end
        end;
        false -> case ((is_list(Ty) andalso Ty =/= []) andalso (al_car(Ty) =:= vec)) of
            true -> (xaire_type_bytes(al_nth(1, Ty)) * al_nth(2, Ty));
            false -> 8
        end
    end.

%% Wraps an integer into signed two's-complement range for an arbitrary AIR integer bit width.
xaire_int_wrap(N, W) ->
    case (W == 64) of
        true -> xaire_i64_wrap(N);
        false ->
            M = xaire_pow2(W),
            H = xaire_pow2((W - 1)),
            R = al_mod(N, M),
            case (R >= H) of
                true -> (R - M);
                false -> R
            end
    end.

%% Masks an integer into unsigned [0, 2^w) range for bitwise, shift, and unsigned AIR-L operations.
xaire_uwrap(N, W) ->
    case (W == 64) of
        true -> al_mod(N, xaire_u64_mod());
        false -> al_mod(N, xaire_pow2(W))
    end.

%% Splits 64-bit values into 32-bit halves so bitwise AND/OR/XOR stay within 61-bit host fixnums.
xaire_u64_binop(A, B, Kind) ->
    Ua = xaire_uwrap(A, 64),
    Ub = xaire_uwrap(B, 64),
    M = xaire_u32_mod(),
    Alo = al_mod(Ua, M),
    Ahi = al_div(Ua, M),
    Blo = al_mod(Ub, M),
    Bhi = al_div(Ub, M),
    Rlo = case Kind of
        0 -> (Alo band Blo);
        1 -> (Alo bor Blo);
        _ -> (Alo bxor Blo)
    end,
    Rhi = case Kind of
        0 -> (Ahi band Bhi);
        1 -> (Ahi bor Bhi);
        _ -> (Ahi bxor Bhi)
    end,
    ((Rhi * M) + Rlo).

%% Exact 64-bit unsigned bitwise AND implemented via 32-bit fixnum half-words.
xaire_u64_and(A, B) ->
    xaire_u64_binop(A, B, 0).

%% Exact 64-bit unsigned bitwise OR implemented via 32-bit fixnum half-words.
xaire_u64_or(A, B) ->
    xaire_u64_binop(A, B, 1).

%% Exact 64-bit unsigned bitwise XOR implemented via 32-bit fixnum half-words.
xaire_u64_xor(A, B) ->
    xaire_u64_binop(A, B, 2).

%% Computes width-masked bitwise complement by subtracting from 2^w - 1.
xaire_u64_not(A, W) ->
    U = xaire_uwrap(A, W),
    M = case (W == 64) of
        true -> xaire_u64_mod();
        false -> xaire_pow2(W)
    end,
    ((M - 1) - U).

%% Tail-recursive bit-counting loop over an unsigned integer for l.popcnt.
xaire_popcnt_loop(U, Acc) ->
    case (U =< 0) of
        true -> Acc;
        false -> xaire_popcnt_loop(al_div(U, 2), (Acc + al_mod(U, 2)))
    end.

%% Counts set bits in a width-masked integer for the AIR-L l.popcnt instruction.
xaire_popcnt(A, W) ->
    xaire_popcnt_loop(xaire_uwrap(A, W), 0).

%% Tail-recursive bit-length counter used by l.clz and dyadic float normalization.
xaire_bitlen_loop(U, Acc) ->
    case (U =< 0) of
        true -> Acc;
        false -> xaire_bitlen_loop(al_div(U, 2), (Acc + 1))
    end.

%% Counts leading zeros in a 64-bit unsigned value, returning 64 for zero per AIR-L l.clz.
xaire_clz64(A) ->
    U = xaire_uwrap(A, 64),
    case (U == 0) of
        true -> 64;
        false -> (64 - xaire_bitlen_loop(U, 0))
    end.

%% Tail-recursive trailing-zero counter that halts at the lowest set bit.
xaire_ctz_loop(U, Acc) ->
    case ((U =< 0) orelse (al_mod(U, 2) == 1)) of
        true -> Acc;
        false -> xaire_ctz_loop(al_div(U, 2), (Acc + 1))
    end.

%% Counts trailing zeros in a 64-bit unsigned value, returning 64 for zero per AIR-L l.ctz.
xaire_ctz64(A) ->
    U = xaire_uwrap(A, 64),
    case (U == 0) of
        true -> 64;
        false -> xaire_ctz_loop(U, 0)
    end.

%% Tail-recursive byte-reversal loop shifting one octet per step for l.bswap.
xaire_bswap_loop(U, Nbytes, Acc) ->
    case (Nbytes =< 0) of
        true -> Acc;
        false -> xaire_bswap_loop(al_div(U, 256), (Nbytes - 1), ((Acc * 256) + al_mod(U, 256)))
    end.

%% Reverses byte order of a w-bit integer and re-wraps as signed for AIR-L l.bswap.
xaire_bswap(A, W) ->
    Nb = al_div(W, 8),
    xaire_int_wrap(xaire_bswap_loop(xaire_uwrap(A, W), Nb, 0), W).

%% Performs 32-bit right rotation modulo 32, wrapping signed only when the destination width is i32.
xaire_rotr32(A, K, W) ->
    U = xaire_uwrap(A, 32),
    R = al_mod(K, 32),
    Res = case (R == 0) of
        true -> U;
        false ->
            P = xaire_pow2(R),
            P2 = xaire_pow2((32 - R)),
            Lo = al_mod(U, P),
            Hi = al_div(U, P),
            ((Lo * P2) + Hi)
    end,
    case (W == 32) of
        true -> xaire_int_wrap(Res, 32);
        false -> Res
    end.

%% Truncated-toward-zero integer division matching x86-64 IDIV/AIR-L l.sdiv semantics.
xaire_trunc_div(A, B) ->
    Neg = (not ((A < 0) =:= (B < 0))),
    Aa = case (A < 0) of
        true -> (0 - A);
        false -> A
    end,
    Bb = case (B < 0) of
        true -> (0 - B);
        false -> B
    end,
    Q = al_div(Aa, Bb),
    case al_truthy(Neg) of
        true -> (0 - Q);
        false -> Q
    end.

%% Truncated-toward-zero integer remainder whose sign matches the dividend for AIR-L l.srem.
xaire_trunc_rem(A, B) ->
    (A - (xaire_trunc_div(A, B) * B)).

%% Tail-recursive counter for computing proper-list length without host stack growth.
% -spec xaire_list_len_loop(list(A), integer()) -> integer().
xaire_list_len_loop(Xs, N) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> N;
        false -> xaire_list_len_loop(al_cdr(Xs), al_wrap((N + 1)))
    end.

%% Computes the length of a proper list in O(n) tail-recursively.
% -spec xaire_list_len(list(A)) -> integer().
xaire_list_len(Xs) ->
    xaire_list_len_loop(Xs, 0).

%% Verifies that a host value is a nil-terminated proper list (rejecting dotted pairs).
% -spec xaire_proper_list_p(any()) -> boolean().
xaire_proper_list_p(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case (is_list(Xs) andalso Xs =/= []) of
            true -> xaire_proper_list_p(al_cdr(Xs));
            false -> nil
        end
    end.

%% Tail-recursively reverses a prefix list onto a tail list.
% -spec xaire_rev_append(list(A), list(A)) -> list(A).
xaire_rev_append(Rxs, Tail) ->
    case (Rxs =:= nil orelse Rxs =:= []) of
        true -> Tail;
        false -> xaire_rev_append(al_cdr(Rxs), al_cons(al_car(Rxs), Tail))
    end.

%% Tail-recursive list concatenation built on reverse and xaire-rev-append.
% -spec xaire_append(list(A), list(A)) -> list(A).
xaire_append(Xs, Ys) ->
    xaire_rev_append(lists:reverse(Xs), Ys).

%% Tail-recursive loop rebuilding a list with one indexed element replaced.
% -spec xaire_list_set_loop(list(A), integer(), A, integer(), list(A)) -> list(A).
xaire_list_set_loop(Xs, Idx, V, I, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            xaire_list_set_loop(
                al_cdr(Xs),
                Idx,
                V,
                (I + 1),
                al_cons(case (I == Idx) of
                    true -> V;
                    false -> al_car(Xs)
                end, Acc)
            )
    end.

%% Functional indexed update for struct field lists without mutating host state.
% -spec xaire_list_set(list(A), integer(), A) -> list(A).
xaire_list_set(Xs, Idx, V) ->
    xaire_list_set_loop(Xs, Idx, V, 0, nil).

%% Tail-recursively checks whether every element of a list satisfies an effect-polymorphic unary predicate.
% !caps: !e
% -spec xaire_list_every(fun((A) -> boolean()), list(A)) -> boolean().
xaire_list_every(Pred, Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case al_truthy(Pred(al_car(Xs))) of
            true -> xaire_list_every(Pred, al_cdr(Xs));
            false -> nil
        end
    end.

%% Tail-recursively maps an effect-polymorphic unary function over a list, preserving element order.
% !caps: !e
% -spec xaire_list_map_loop(fun((A) -> B), list(A), list(B)) -> list(B).
xaire_list_map_loop(F, Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false -> xaire_list_map_loop(F, al_cdr(Xs), al_cons(F(al_car(Xs)), Acc))
    end.

%% Tail-recursive loop interspersing single spaces between string fragments.
% -spec xaire_join_sp_loop(xaae_str_list(), xaae_str_list()) -> string().
xaire_join_sp_loop(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            Nxt = al_cdr(Xs),
            case (Nxt =:= nil orelse Nxt =:= []) of
                true -> bytes_concat(lists:reverse(al_cons(al_car(Xs), Acc)));
                false -> xaire_join_sp_loop(Nxt, [" " | al_cons(al_car(Xs), Acc)])
            end
    end.

%% Joins a list of formatted strings with spaces for multi-value and trap output.
% -spec xaire_join_sp(xaae_str_list()) -> string().
xaire_join_sp(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> "";
        false -> xaire_join_sp_loop(Xs, nil)
    end.

%% Decodes an ASCII hex digit code point to 0..15, returning -1 on invalid characters.
% -spec xaire_hex_val(integer()) -> integer().
xaire_hex_val(Cc) ->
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

%% Tail-recursive hex accumulator returning nil if any character is non-hexadecimal.
% -spec xaire_parse_hex_loop(string(), integer(), integer(), any()) -> any().
xaire_parse_hex_loop(S, I, N, Acc) ->
    case (I >= N) of
        true -> Acc;
        false ->
            D = xaire_hex_val(al_at(S, I)),
            case (D < 0) of
                true -> nil;
                false -> xaire_parse_hex_loop(S, al_wrap((I + 1)), N, ((Acc * 16) + D))
            end
    end.

%% Parses an unsigned hexadecimal string for #x... IEEE-754 bit-pattern float literals.
% -spec xaire_parse_hex(string()) -> any().
xaire_parse_hex(S) ->
    N = al_len(S),
    case (N =:= 0) of
        true -> nil;
        false -> xaire_parse_hex_loop(S, 0, N, 0)
    end.

%% Checks that every character in a string slice is an ASCII decimal digit.
% -spec xaire_all_digits_p(string(), integer(), integer()) -> boolean().
xaire_all_digits_p(S, I, N) ->
    case (I >= N) of
        true -> true;
        false ->
            Cc = al_at(S, I),
            case ((Cc >= 48) andalso (Cc =< 57)) of
                true -> xaire_all_digits_p(S, al_wrap((I + 1)), N);
                false -> nil
            end
    end.

%% Safely parses an optional-sign decimal integer string (e.g., --fuel), returning nil on invalid text.
% -spec xaire_parse_int_str(string()) -> any().
xaire_parse_int_str(S) ->
    N = al_len(S),
    case (N =:= 0) of
        true -> nil;
        false -> case ((N > 1) andalso (al_at(S, 0) =:= 45) andalso al_truthy(xaire_all_digits_p(S, 1, N))) of
            true -> al_int(S);
            false -> case al_truthy(xaire_all_digits_p(S, 0, N)) of
                true -> al_int(S);
                false -> nil
            end
        end
    end.

%% Converts a nibble 0..15 to its lowercase ASCII hexadecimal single-byte string.
% -spec xaire_hex_digit_ch(integer()) -> string().
xaire_hex_digit_ch(D) ->
    case (D < 10) of
        true -> bytes_byte(al_wrap((48 + D)));
        false -> bytes_byte(al_wrap((87 + D)))
    end.

%% Tail-recursive unsigned integer to lowercase hex digit accumulator.
% -spec xaire_to_hex_loop(any(), xaae_str_list()) -> string().
xaire_to_hex_loop(U, Acc) ->
    case (U == 0) of
        true ->
            case (Acc =:= nil orelse Acc =:= []) of
                true -> "0";
                false -> bytes_concat(Acc)
            end;
        false -> xaire_to_hex_loop(al_div(U, 16), al_cons(xaire_hex_digit_ch(al_mod(U, 16)), Acc))
    end.

%% Formats a 64-bit unsigned address or value in lowercase hexadecimal for diagnostics and ptr printing.
% -spec xaire_to_hex(any()) -> string().
xaire_to_hex(U) ->
    xaire_to_hex_loop(xaire_uwrap(U, 64), nil).

%% Normalizes an AIR symbol or string token to a non-empty identifier string (lowercasing strings).
% -spec xaire_ident_str(any()) -> string() | nil.
xaire_ident_str(X) ->
    case is_atom(X) of
        true -> S = symbol_to_string(X),
        case (al_len(S) > 0) of
            true -> S;
            false -> nil
        end;
        false -> case is_list(X) of
            true -> case (al_len(X) > 0) of
                true -> string:lowercase(X);
                false -> nil
            end;
            false -> nil
        end
    end.

%% Extracts a valid AIR SSA variable or parameter identifier, rejecting the reserved boolean symbol t.
% -spec xaire_val_ident_str(any()) -> string() | nil.
xaire_val_ident_str(X) ->
    S = xaire_ident_str(X),
    case ((S =:= nil orelse S =:= []) orelse (S =:= "t")) of
        true -> nil;
        false -> S
    end.

%% Converts a host list to a host vector, handling the empty-list case cleanly.
% -spec xaire_list_to_vec(list(A)) -> list(A).
xaire_list_to_vec(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> al_vec([]);
        false -> al_apply(vec, Xs)
    end.

%% Tail-recursive reverse-index traversal converting a host vector into a list.
% -spec xaire_vec_to_list_loop(list(A), integer(), list(A)) -> list(A).
xaire_vec_to_list_loop(V, I, Acc) ->
    case (I < 0) of
        true -> Acc;
        false -> xaire_vec_to_list_loop(V, al_wrap((I - 1)), al_cons(al_at(V, I), Acc))
    end.

%% Materializes a host vector's elements as a list for uniform traversal and formatting.
% -spec xaire_vec_to_list(list(A)) -> list(A).
xaire_vec_to_list(V) ->
    xaire_vec_to_list_loop(V, al_wrap((al_len(V) - 1)), nil).

%% Constant f64 value 2^64 used to accelerate large-exponent ldexp scaling.
% -spec xaire_f64_two64() -> float().
xaire_f64_two64() ->
    (4294967296.0 * 4294967296.0).

%% Constructs IEEE-754 negative zero (-0.0) to preserve signed-zero rounding rules.
% -spec xaire_f64_neg_zero() -> float().
xaire_f64_neg_zero() ->
    (0.0 * -1.0).

%% Constructs a canonical IEEE-754 quiet NaN via 0.0 / 0.0.
% -spec xaire_f64_nan() -> float().
xaire_f64_nan() ->
    (0.0 / 0.0).

%% Constructs IEEE-754 positive infinity (+inf).
% -spec xaire_f64_inf() -> float().
xaire_f64_inf() ->
    al_f64("inf").

%% Constructs IEEE-754 negative infinity (-inf).
% -spec xaire_f64_ninf() -> float().
xaire_f64_ninf() ->
    al_f64("-inf").

%% Tests IEEE-754 NaN via reflexivity failure (x != x).
% -spec xaire_f64_nan_p(float()) -> boolean().
xaire_f64_nan_p(X) ->
    (not (X == X)).

%% Distinguishes -0.0 from +0.0 using the sign of 1.0 / x.
% -spec xaire_f64_neg_zero_p(float()) -> boolean().
xaire_f64_neg_zero_p(X) ->
    ((X == 0.0) andalso ((1.0 / X) < 0.0)).

%% Tail-recursive power-of-two scaling (x * 2^k) in 64-bit and 1-bit steps without libm.
% -spec xaire_f64_ldexp(float(), integer()) -> float().
xaire_f64_ldexp(X, K) ->
    case (K == 0) of
        true -> X;
        false -> case (K >= 64) of
            true -> xaire_f64_ldexp((X * xaire_f64_two64()), (K - 64));
            false -> case (K >= 1) of
                true -> xaire_f64_ldexp((X * 2.0), (K - 1));
                false -> case (K =< -64) of
                    true -> xaire_f64_ldexp((X / xaire_f64_two64()), (K + 64));
                    false -> xaire_f64_ldexp((X / 2.0), (K + 1))
                end
            end
        end
    end.

%% Decodes a raw 64-bit IEEE-754 bit pattern (normals, subnormals, inf, NaN, -0.0) into an f64.
% -spec xaire_bits_to_f64(any()) -> float().
xaire_bits_to_f64(U64) ->
    U = xaire_uwrap(U64, 64),
    Sign = al_div(U, xaire_i64_half()),
    Rem1 = al_mod(U, xaire_i64_half()),
    P52 = 4503599627370496,
    Exp = al_div(Rem1, P52),
    Frac = al_mod(Rem1, P52),
    Mag = case (Exp == 2047) of
        true -> case (Frac == 0) of
            true -> xaire_f64_inf();
            false -> xaire_f64_nan()
        end;
        false -> case (Exp == 0) of
            true -> case (Frac == 0) of
                true -> 0.0;
                false -> xaire_f64_ldexp(al_f64(Frac), -1074)
            end;
            false -> xaire_f64_ldexp(al_f64((P52 + Frac)), (Exp - 1075))
        end
    end,
    case al_truthy(xaire_f64_nan_p(Mag)) of
        true -> Mag;
        false -> case (Sign == 1) of
            true -> (Mag * -1.0);
            false -> Mag
        end
    end.

%% Normalizes a positive f64 into [2^52, 2^53) while tracking its biased IEEE-754 exponent.
% -spec xaire_f64_scale_step(float(), integer(), float(), float()) -> {float(), integer()}.
xaire_f64_scale_step(Ax, E, Lo, Hi) ->
    case (Ax < Lo) of
        true -> xaire_f64_scale_step((Ax * 2.0), (E - 1), Lo, Hi);
        false -> case (not (Ax < Hi)) of
            true -> xaire_f64_scale_step((Ax / 2.0), (E + 1), Lo, Hi);
            false -> al_cons(Ax, E)
        end
    end.

%% Encodes an f64 into its exact 64-bit IEEE-754 bit pattern (canonical qNaN for NaN, preserving -0.0).
% -spec xaire_f64_to_bits(float()) -> any().
xaire_f64_to_bits(X) ->
    case al_truthy(xaire_f64_nan_p(X)) of
        true -> 9221120237041090560;
        false -> case (X == xaire_f64_inf()) of
            true -> 9218868437227405312;
            false -> case (X == xaire_f64_ninf()) of
                true -> 18442240474082181120;
                false -> case (X == 0.0) of
                    true -> case al_truthy(xaire_f64_neg_zero_p(X)) of
                        true -> xaire_i64_half();
                        false -> 0
                    end;
                    false -> Sign = case (X < 0.0) of
                        true -> 1;
                        false -> 0
                    end,
                    Ax = case (Sign == 1) of
                        true -> (X * -1.0);
                        false -> X
                    end,
                    P52 = 4503599627370496,
                    MinNorm = xaire_f64_ldexp(1.0, -1022),
                    SignBit = (Sign * xaire_i64_half()),
                    case (Ax < MinNorm) of
                        true ->
                            Frac = trunc(xaire_f64_ldexp(Ax, 1074)),
                            (SignBit + Frac);
                        false ->
                            Lo = al_f64(P52),
                            Hi = al_f64((P52 * 2)),
                            Sc = xaire_f64_scale_step(Ax, 1075, Lo, Hi),
                            Mant = trunc(al_car(Sc)),
                            Exp = al_cdr(Sc),
                            Frac_1 = (Mant - P52),
                            (SignBit + ((Exp * P52) + Frac_1))
                    end
                end
            end
        end
    end.

%% Decodes a 32-bit IEEE-754 binary32 bit pattern into an exact f64 representation.
% -spec xaire_bits32_to_f64(any()) -> float().
xaire_bits32_to_f64(U32) ->
    U = xaire_uwrap(U32, 32),
    P31 = 2147483648,
    P23 = 8388608,
    Sign = al_div(U, P31),
    Rem1 = al_mod(U, P31),
    Exp = al_div(Rem1, P23),
    Frac = al_mod(Rem1, P23),
    Mag = case (Exp == 255) of
        true -> case (Frac == 0) of
            true -> xaire_f64_inf();
            false -> xaire_f64_nan()
        end;
        false -> case (Exp == 0) of
            true -> case (Frac == 0) of
                true -> 0.0;
                false -> xaire_f64_ldexp(al_f64(Frac), -149)
            end;
            false -> xaire_f64_ldexp(al_f64((P23 + Frac)), (Exp - 150))
        end
    end,
    case al_truthy(xaire_f64_nan_p(Mag)) of
        true -> Mag;
        false -> case (Sign == 1) of
            true -> (Mag * -1.0);
            false -> Mag
        end
    end.

%% Rounds an f64 to IEEE-754 binary32 bits using exact round-to-nearest-even across normal and subnormal ranges.
% -spec xaire_f64_to_bits32(float()) -> integer().
xaire_f64_to_bits32(X) ->
    case al_truthy(xaire_f64_nan_p(X)) of
        true -> 2143289344;
        false -> case (X == xaire_f64_inf()) of
            true -> 2139095040;
            false -> case (X == xaire_f64_ninf()) of
                true -> 4286578688;
                false -> case (X == 0.0) of
                    true -> case al_truthy(xaire_f64_neg_zero_p(X)) of
                        true -> 2147483648;
                        false -> 0
                    end;
                    false -> U64 = xaire_f64_to_bits(X),
                    P52 = 4503599627370496,
                    Sign = al_div(U64, xaire_i64_half()),
                    Rem1 = al_mod(U64, xaire_i64_half()),
                    Exp64 = al_div(Rem1, P52),
                    Frac64 = al_mod(Rem1, P52),
                    Mant53 = (P52 + Frac64),
                    E64 = (Exp64 - 1075),
                    Sb32 = (Sign * 2147483648),
                    case (E64 =< -203) of
                        true -> Sb32;
                        false ->
                            Shift = (-126 - (E64 + 52)),
                            TotalR = case (Shift > 0) of
                                true -> (29 + Shift);
                                false -> 29
                            end,
                            Den = xaire_pow2(TotalR),
                            Q = al_div(Mant53, Den),
                            Rem = al_mod(Mant53, Den),
                            Half = al_div(Den, 2),
                            Up = ((Rem > Half) orelse ((Rem == Half) andalso (al_mod(Q, 2) == 1))),
                            Q1 = case al_truthy(Up) of
                                true -> (Q + 1);
                                false -> Q
                            end,
                            case (Shift > 0) of
                                true ->
                                    case (Q1 >= 8388608) of
                                        true -> (Sb32 + 8388608);
                                        false -> (Sb32 + Q1)
                                    end;
                                false ->
                                    Exp32 = ((Exp64 - 896) + case (Q1 >= 16777216) of
    true -> 1;
    false -> 0
end),
                                    Q2 = case (Q1 >= 16777216) of
                                        true -> al_div(Q1, 2);
                                        false -> Q1
                                    end,
                                    case (Exp32 >= 255) of
                                        true -> (Sb32 + 2139095040);
                                        false -> (Sb32 + ((Exp32 * 8388608) + (Q2 - 8388608)))
                                    end
                            end
                    end
                end
            end
        end
    end.

%% Rounds an f64 value to single-precision binary32 semantics via binary32 bit round-trip.
% -spec xaire_round_f32(float()) -> float().
xaire_round_f32(X) ->
    xaire_bits32_to_f64(xaire_f64_to_bits32(X)).

%% Implements AIR-L l.cvt.i64.f64 truncating toward zero and returning INT64_MIN on NaN, inf, or |x| >= 2^63.
% -spec xaire_cvt_f64_to_i64(float()) -> any().
xaire_cvt_f64_to_i64(X) ->
    U = xaire_f64_to_bits(X),
    P52 = 4503599627370496,
    Sign = al_div(U, xaire_i64_half()),
    Rem1 = al_mod(U, xaire_i64_half()),
    Exp = al_div(Rem1, P52),
    Frac = al_mod(Rem1, P52),
    case (Exp == 2047) of
        true -> xaire_i64_min();
        false -> case (Exp < 1023) of
            true -> 0;
            false -> Ub = (Exp - 1023),
            case (Ub >= 63) of
                true -> xaire_i64_min();
                false ->
                    M = (P52 + Frac),
                    Mag = case (Ub >= 52) of
                        true -> (M * xaire_pow2((Ub - 52)));
                        false -> al_div(M, xaire_pow2((52 - Ub)))
                    end,
                    case (Sign == 1) of
                        true -> (0 - Mag);
                        false -> Mag
                    end
            end
        end
    end.

%% Rounds an exact arbitrary-precision dyadic integer (sign, mag * 2^exp) to binary64 round-to-nearest-even.
% -spec xaire_round_dyadic_f64(any(), integer(), integer()) -> float().
xaire_round_dyadic_f64(Mag, Exp, Sign) ->
    case (Mag == 0) of
        true ->
            case (Sign == 1) of
                true -> xaire_f64_neg_zero();
                false -> 0.0
            end;
        false ->
            Bl = xaire_bitlen_loop(Mag, 0),
            Sh = (Bl - 53),
            ETop = (Exp + (Bl - 1)),
            case (ETop > 1023) of
                true -> case (Sign == 1) of
                    true -> xaire_f64_ninf();
                    false -> xaire_f64_inf()
                end;
                false -> case (ETop < -1075) of
                    true -> case (Sign == 1) of
                        true -> xaire_f64_neg_zero();
                        false -> 0.0
                    end;
                    false -> Sh1 = case (ETop < -1022) of
                        true -> (-1074 - Exp);
                        false -> Sh
                    end,
                    Mant = case (Sh1 =< 0) of
                        true -> (Mag * xaire_pow2((0 - Sh1)));
                        false ->
                            D = xaire_pow2(Sh1),
                            Q = al_div(Mag, D),
                            Rem = al_mod(Mag, D),
                            Half = al_div(D, 2),
                            Up = ((Rem > Half) orelse ((Rem == Half) andalso (al_mod(Q, 2) == 1))),
                            case al_truthy(Up) of
                                true -> (Q + 1);
                                false -> Q
                            end
                    end,
                    Exp1 = (Exp + Sh1),
                    P52 = 4503599627370496,
                    P53 = 9007199254740992,
                    NormMant = case (Mant >= P53) of
                        true -> al_div(Mant, 2);
                        false -> Mant
                    end,
                    NormExp = case (Mant >= P53) of
                        true -> (Exp1 + 1);
                        false -> Exp1
                    end,
                    TopE = (NormExp + 52),
                    case (TopE > 1023) of
                        true -> case (Sign == 1) of
                            true -> xaire_f64_ninf();
                            false -> xaire_f64_inf()
                        end;
                        false -> case (NormMant < P52) of
                            true -> xaire_bits_to_f64(((Sign * xaire_i64_half()) + NormMant));
                            false -> Biased = (TopE + 1023),
                            xaire_bits_to_f64(((Sign * xaire_i64_half()) + ((Biased * P52) + (NormMant - P52))))
                        end
                    end
                end
            end
    end.

%% Rounds an exact arbitrary-precision dyadic integer (sign, mag * 2^exp) directly to binary32 without double rounding.
% -spec xaire_round_dyadic_f32(any(), integer(), integer()) -> float().
xaire_round_dyadic_f32(Mag, Exp, Sign) ->
    case (Mag == 0) of
        true ->
            case (Sign == 1) of
                true -> xaire_f64_neg_zero();
                false -> 0.0
            end;
        false ->
            Bl = xaire_bitlen_loop(Mag, 0),
            Sh = (Bl - 24),
            ETop = (Exp + (Bl - 1)),
            case (ETop > 127) of
                true -> case (Sign == 1) of
                    true -> xaire_f64_ninf();
                    false -> xaire_f64_inf()
                end;
                false -> case (ETop < -150) of
                    true -> case (Sign == 1) of
                        true -> xaire_f64_neg_zero();
                        false -> 0.0
                    end;
                    false -> Sh1 = case (ETop < -126) of
                        true -> (-149 - Exp);
                        false -> Sh
                    end,
                    Mant = case (Sh1 =< 0) of
                        true -> (Mag * xaire_pow2((0 - Sh1)));
                        false ->
                            D = xaire_pow2(Sh1),
                            Q = al_div(Mag, D),
                            Rem = al_mod(Mag, D),
                            Half = al_div(D, 2),
                            Up = ((Rem > Half) orelse ((Rem == Half) andalso (al_mod(Q, 2) == 1))),
                            case al_truthy(Up) of
                                true -> (Q + 1);
                                false -> Q
                            end
                    end,
                    Exp1 = (Exp + Sh1),
                    P23 = 8388608,
                    P24 = 16777216,
                    NormMant = case (Mant >= P24) of
                        true -> al_div(Mant, 2);
                        false -> Mant
                    end,
                    NormExp = case (Mant >= P24) of
                        true -> (Exp1 + 1);
                        false -> Exp1
                    end,
                    TopE = (NormExp + 23),
                    case (TopE > 127) of
                        true -> case (Sign == 1) of
                            true -> xaire_f64_ninf();
                            false -> xaire_f64_inf()
                        end;
                        false -> case (NormMant < P23) of
                            true -> xaire_bits32_to_f64(((Sign * 2147483648) + NormMant));
                            false -> Biased = (TopE + 127),
                            xaire_bits32_to_f64(((Sign * 2147483648) + ((Biased * P23) + (NormMant - P23))))
                        end
                    end
                end
            end
    end.

%% Unpacks a finite f64 into exact integer components (list sign significand exponent) for software FMA.
% -spec xaire_f64_unpack_fin(float()) -> xaae_int_list().
xaire_f64_unpack_fin(X) ->
    U = xaire_f64_to_bits(X),
    P52 = 4503599627370496,
    Sign = al_div(U, xaire_i64_half()),
    Rem1 = al_mod(U, xaire_i64_half()),
    Exp = al_div(Rem1, P52),
    Frac = al_mod(Rem1, P52),
    case ((Exp == 0) andalso (Frac == 0)) of
        true -> [Sign, 0, 0];
        false -> case (Exp == 0) of
            true -> [Sign, Frac, -1074];
            false -> [Sign, (P52 + Frac), (Exp - 1075)]
        end
    end.

%% Computes single-rounding IEEE-754 fused multiply-add (a*b + c) for f64/f32 using exact BigInt arithmetic and sticky bits.
% -spec xaire_fma_core(float(), float(), float(), boolean()) -> float().
xaire_fma_core(A, B, C, IsF32) ->
    case (al_truthy(xaire_f64_nan_p(A)) orelse
        al_truthy(xaire_f64_nan_p(B)) orelse
        al_truthy(xaire_f64_nan_p(C))) of
        true -> xaire_f64_nan();
        false -> case ((A == xaire_f64_inf()) orelse
            (A == xaire_f64_ninf()) orelse
            (B == xaire_f64_inf()) orelse
            (B == xaire_f64_ninf())) of
            true -> case ((A == 0.0) orelse (B == 0.0)) of
                true -> xaire_f64_nan();
                false ->
                    P = (A * B),
                    Pneg = (P < 0.0),
                    case ((C == xaire_f64_inf()) andalso al_truthy(Pneg)) of
                        true -> xaire_f64_nan();
                        false -> case ((C == xaire_f64_ninf()) andalso (not al_truthy(Pneg))) of
                            true -> xaire_f64_nan();
                            false -> P
                        end
                    end
            end;
            false -> case ((C == xaire_f64_inf()) orelse (C == xaire_f64_ninf())) of
                true -> C;
                false -> Ua = xaire_f64_unpack_fin(A),
                Ub = xaire_f64_unpack_fin(B),
                Uc = xaire_f64_unpack_fin(C),
                Sa = al_nth(0, Ua),
                Ma = al_nth(1, Ua),
                Ea = al_nth(2, Ua),
                Sb = al_nth(0, Ub),
                Mb = al_nth(1, Ub),
                Eb = al_nth(2, Ub),
                Sc = al_nth(0, Uc),
                Mc = al_nth(1, Uc),
                Ec = al_nth(2, Uc),
                Psign = case (Sa == Sb) of
                    true -> 0;
                    false -> 1
                end,
                Pmag = (Ma * Mb),
                Pexp = (Ea + Eb),
                case ((Pmag == 0) andalso (Mc == 0)) of
                    true -> case ((Psign == 1) andalso (Sc == 1)) of
                        true -> xaire_f64_neg_zero();
                        false -> 0.0
                    end;
                    false -> case (Pmag == 0) of
                        true -> case al_truthy(IsF32) of
                            true -> xaire_round_f32(C);
                            false -> C
                        end;
                        false -> case (Mc == 0) of
                            true -> case al_truthy(IsF32) of
                                true -> xaire_round_dyadic_f32(Pmag, Pexp, Psign);
                                false -> xaire_round_dyadic_f64(Pmag, Pexp, Psign)
                            end;
                            false -> PSigned = case (Psign == 1) of
                                true -> (0 - Pmag);
                                false -> Pmag
                            end,
                            CSigned = case (Sc == 1) of
                                true -> (0 - Mc);
                                false -> Mc
                            end,
                            Diff = (Pexp - Ec),
                            case (Diff > 120) of
                                true -> Sh = (Diff - 120),
                                D = xaire_pow2(Sh),
                                CHi = xaire_trunc_div(CSigned, D),
                                CStk = case (al_mod(CSigned, D) == 0) of
                                    true -> 0;
                                    false -> case (CSigned < 0) of
                                        true -> -1;
                                        false -> 1
                                    end
                                end,
                                PSc = (PSigned * xaire_pow2(120)),
                                Tot = (PSc + (CHi + CStk)),
                                Tsign = case (Tot < 0) of
                                    true -> 1;
                                    false -> 0
                                end,
                                Tmag = case (Tot < 0) of
                                    true -> (0 - Tot);
                                    false -> Tot
                                end,
                                case (Tot == 0) of
                                    true -> 0.0;
                                    false -> case al_truthy(IsF32) of
                                        true -> xaire_round_dyadic_f32(Tmag, (Pexp - 120), Tsign);
                                        false -> xaire_round_dyadic_f64(Tmag, (Pexp - 120), Tsign)
                                    end
                                end;
                                false -> case (Diff < -120) of
                                    true -> Sh_1 = (-120 - Diff),
                                    D_1 = xaire_pow2(Sh_1),
                                    PHi = xaire_trunc_div(PSigned, D_1),
                                    PStk = case (al_mod(PSigned, D_1) == 0) of
                                        true -> 0;
                                        false -> case (PSigned < 0) of
                                            true -> -1;
                                            false -> 1
                                        end
                                    end,
                                    CSc = (CSigned * xaire_pow2(120)),
                                    Tot_1 = (CSc + (PHi + PStk)),
                                    Tsign_1 = case (Tot_1 < 0) of
                                        true -> 1;
                                        false -> 0
                                    end,
                                    Tmag_1 = case (Tot_1 < 0) of
                                        true -> (0 - Tot_1);
                                        false -> Tot_1
                                    end,
                                    case (Tot_1 == 0) of
                                        true -> 0.0;
                                        false -> case al_truthy(IsF32) of
                                            true -> xaire_round_dyadic_f32(Tmag_1, (Ec - 120), Tsign_1);
                                            false -> xaire_round_dyadic_f64(Tmag_1, (Ec - 120), Tsign_1)
                                        end
                                    end;
                                    false -> BaseE = case (Pexp < Ec) of
                                        true -> Pexp;
                                        false -> Ec
                                    end,
                                    PSc_1 = (PSigned * xaire_pow2((Pexp - BaseE))),
                                    CSc_1 = (CSigned * xaire_pow2((Ec - BaseE))),
                                    Tot_2 = (PSc_1 + CSc_1),
                                    case (Tot_2 == 0) of
                                        true -> 0.0;
                                        false ->
                                            Tsign_2 = case (Tot_2 < 0) of
                                                true -> 1;
                                                false -> 0
                                            end,
                                            Tmag_2 = case (Tot_2 < 0) of
                                                true -> (0 - Tot_2);
                                                false -> Tot_2
                                            end,
                                            case al_truthy(IsF32) of
                                                true -> xaire_round_dyadic_f32(Tmag_2, BaseE, Tsign_2);
                                                false -> xaire_round_dyadic_f64(Tmag_2, BaseE, Tsign_2)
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

%% Double-precision single-rounding FMA wrapper for AIR-L l.fma and SIMD f64 v.fma.
% -spec xaire_f64_fma(float(), float(), float()) -> float().
xaire_f64_fma(A, B, C) ->
    xaire_fma_core(A, B, C, nil).

%% Single-precision single-rounding FMA wrapper avoiding double rounding via direct binary32 rounding.
% -spec xaire_f32_fma(float(), float(), float()) -> float().
xaire_f32_fma(A, B, C) ->
    xaire_fma_core(A, B, C, true).

%% Evaluates ordered and unordered IEEE-754 floating-point comparison predicates for AIR-L l.fcmp.
% -spec xaire_fcmp(string(), float(), float()) -> boolean().
xaire_fcmp(Pred, A, B) ->
    Ord = ((A == A) andalso (B == B)),
    case ((Pred =:= "eq") orelse (Pred =:= "oeq") orelse (Pred =:= "==")) of
        true -> case al_truthy(Ord) of true -> (A == B); false -> nil end;
        false -> case ((Pred =:= "ne") orelse (Pred =:= "une") orelse (Pred =:= "!=")) of
            true -> ((not al_truthy(Ord)) orelse (not (A == B)));
            false -> case (Pred =:= "one") of
                true -> case al_truthy(Ord) of true -> (not (A == B)); false -> nil end;
                false -> case (Pred =:= "ueq") of
                    true -> ((not al_truthy(Ord)) orelse (A == B));
                    false -> case ((Pred =:= "lt") orelse (Pred =:= "olt") orelse (Pred =:= "<")) of
                        true -> case al_truthy(Ord) of true -> (A < B); false -> nil end;
                        false -> case ((Pred =:= "le") orelse (Pred =:= "ole") orelse (Pred =:= "<=")) of
                            true -> case al_truthy(Ord) of true -> ((A < B) orelse (A == B)); false -> nil end;
                            false -> case ((Pred =:= "gt") orelse (Pred =:= "ogt") orelse (Pred =:= ">")) of
                                true -> case al_truthy(Ord) of true -> (A > B); false -> nil end;
                                false -> case ((Pred =:= "ge") orelse (Pred =:= "oge") orelse (Pred =:= ">=")) of
                                    true -> case al_truthy(Ord) of true -> ((A > B) orelse (A == B)); false -> nil end;
                                    false -> case (Pred =:= "ult") of
                                        true -> ((not al_truthy(Ord)) orelse (A < B));
                                        false -> case (Pred =:= "ule") of
                                            true -> ((not al_truthy(Ord)) orelse (A < B) orelse (A == B));
                                            false -> case (Pred =:= "ugt") of
                                                true -> ((not al_truthy(Ord)) orelse (A > B));
                                                false -> case (Pred =:= "uge") of
                                                    true -> ((not al_truthy(Ord)) orelse (A > B) orelse (A == B));
                                                    false -> case (Pred =:= "ord") of
                                                        true -> Ord;
                                                        false -> case (Pred =:= "uno") of
                                                            true -> (not al_truthy(Ord));
                                                            false -> case al_truthy(Ord) of true -> (A == B); false -> nil end
                                                        end
                                                    end
                                                end
                                            end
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

%% Wraps a signed 64-bit wrapped integer as a tagged AIR-L raw i64 runtime value.
xaire_mk_i64(N) ->
    ['xaire-i64', xaire_i64_wrap(N)].

%% Wraps an integer masked to the signed bit width of an AIR integer type as a raw i64 value.
xaire_mk_int_typed(N, Ty) ->
    ['xaire-i64', xaire_int_wrap(N, xaire_type_bits(Ty))].

%% Wraps an unboxed host f64 as a tagged AIR-L raw float value.
xaire_mk_f64(X) ->
    ['xaire-f64', X].

%% Wraps an unsigned 64-bit address as a tagged AIR-L raw pointer value.
xaire_mk_ptr(Addr) ->
    ['xaire-ptr', xaire_uwrap(Addr, 64)].

%% Wraps a boolean condition as a tagged AIR b1 value using pre-allocated singleton pairs.
xaire_mk_b1(B) ->
    case (B =:= nil orelse B =:= []) of
        true -> ['xaire-b1', nil];
        false -> ['xaire-b1', true]
    end.

%% Constructs a tagged SIMD vector value pairing its element type name with a list of raw lane values.
xaire_mk_vec(Ety, Elems) ->
    ['xaire-vec', Ety, Elems].

%% Constructs a tagged AIR-L heap reference pairing a 64-bit aligned base address with a 3-bit Alien value tag.
xaire_mk_href(Addr, Tag) ->
    ['xaire-href', xaire_uwrap(Addr, 64), Tag].

%% Constructs a tagged AIR-H closure value holding the target function name and captured environment list.
xaire_mk_clo(FnName, Caps) ->
    ['xaire-clo', FnName, Caps].

%% Constructs a tagged AIR-H struct value pairing its kind name with an ordered field list.
xaire_mk_struct(Kind, Fields) ->
    ['xaire-struct', Kind, Fields].

%% Wraps an arena-allocated value with its generation id so use-after-free can be detected after arena exit.
xaire_mk_aobj(Gen, Payload) ->
    ['xaire-aobj', Gen, Payload].

%% Checks whether a runtime value is an internal tagged record with a specific symbol head.
% -spec xaire_tag_head_p(any(), atom()) -> boolean().
xaire_tag_head_p(V, Tag) ->
    ((is_list(V) andalso V =/= []) andalso (al_car(V) =:= Tag)).

%% Recognizes unboxed AIR-L raw values (i64, f64, ptr, b1, SIMD vec) distinct from boxed val objects.
% -spec xaire_raw_p(any()) -> boolean().
xaire_raw_p(V) ->
    ((is_list(V) andalso V =/= []) andalso
        ((al_car(V) =:= 'xaire-i64') orelse
            (al_car(V) =:= 'xaire-f64') orelse
            (al_car(V) =:= 'xaire-ptr') orelse
            (al_car(V) =:= 'xaire-b1') orelse
            (al_car(V) =:= 'xaire-vec'))).

%% Wraps a closure thunk as an interpreter future value for `rt_b_future`/`rt_b_force`.
xaire_mk_fut(Clo) ->
    ['xaire-fut', Clo].

%% Recognizes interpreter-internal boxed wrapper records that must not be treated as user cons pairs.
% -spec xaire_special_val_p(any()) -> boolean().
xaire_special_val_p(V) ->
    ((is_list(V) andalso V =/= []) andalso
        ((al_car(V) =:= 'xaire-href') orelse
            (al_car(V) =:= 'xaire-clo') orelse
            (al_car(V) =:= 'xaire-fut') orelse
            (al_car(V) =:= 'xaire-struct') orelse
            (al_car(V) =:= 'xaire-aobj') orelse
            (al_car(V) =:= 'xaire-hamt-fallback'))).

%% Extracts an integer from raw i64/ptr/b1 or boxed integer values for permissive AIR-L integer consumers.
xaire_unwrap_int(V) ->
    case al_truthy(xaire_tag_head_p(V, 'xaire-i64')) of
        true -> al_nth(1, V);
        false -> case al_truthy(xaire_tag_head_p(V, 'xaire-ptr')) of
            true -> al_nth(1, V);
            false -> case al_truthy(xaire_tag_head_p(V, 'xaire-b1')) of
                true -> case al_truthy(al_nth(1, V)) of
                    true -> 1;
                    false -> 0
                end;
                false -> case is_number(V) of
                    true -> V;
                    false -> nil
                end
            end
        end
    end.

%% Extracts an integer only from raw i64 or boxed integer values, rejecting pointers and b1 booleans.
xaire_unwrap_strict_int(V) ->
    case al_truthy(xaire_tag_head_p(V, 'xaire-i64')) of
        true -> al_nth(1, V);
        false -> case is_number(V) of
            true -> V;
            false -> nil
        end
    end.

%% Extracts a host f64 from either a raw xaire-f64 wrapper or a boxed host f64.
xaire_unwrap_f64(V) ->
    case al_truthy(xaire_tag_head_p(V, 'xaire-f64')) of
        true -> al_nth(1, V);
        false -> case is_float(V) of
            true -> V;
            false -> nil
        end
    end.

%% Interprets a b1, raw i64 (nonzero), or boxed val (non-nil) as a branch/select truth value.
% -spec xaire_b1_true_p(any()) -> boolean().
xaire_b1_true_p(V) ->
    case (is_list(V) andalso V =/= []) of
        true ->
            H = al_car(V),
            case (H =:= 'xaire-b1') of
                true -> (not al_null(al_car(al_cdr(V))));
                false -> case (H =:= 'xaire-i64') of
                    true -> (not (al_car(al_cdr(V)) == 0));
                    false -> true
                end
            end;
        false -> (not (V =:= nil orelse V =:= []))
    end.

%% Dereference arena wrapper (checking dead_gens). Returns (values ok v-or-trap).
% -spec xaire_deref(any(), xaae_gen_set()) -> {boolean(), any()}.
xaire_deref(V, DeadGens) ->
    case ((is_list(V) andalso V =/= []) andalso (al_car(V) =:= 'xaire-aobj')) of
        true ->
            Gen = al_car(al_cdr(V)),
            Payload = al_car(al_cdr(al_cdr(V))),
            case maps:is_key(Gen, DeadGens) of
                true -> {values, nil, [trap, "arena-use-after-free", ("deref of dead arena generation " ++ al_str(Gen))]};
                false -> xaire_deref(Payload, DeadGens)
            end;
        false -> {values, true, V}
    end.

%% Tags a newly allocated value with the innermost active arena generation, or leaves it bare outside arenas.
% -spec xaire_wrap_arena(any(), xaae_arena_stack()) -> any().
xaire_wrap_arena(V, ArenaStack) ->
    case (ArenaStack =:= nil orelse ArenaStack =:= []) of
        true -> V;
        false -> xaire_mk_aobj(al_car(al_car(ArenaStack)), V)
    end.

%% Tail-recursive deep check ensuring no nested dead arena objects exist
%% Prepends a list of values onto the dead-arena traversal worklist.
% -spec xaire_push_all_wl(list(A), list(A)) -> list(A).
xaire_push_all_wl(Xs, Wl) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Wl;
        false -> xaire_push_all_wl(al_cdr(Xs), al_cons(al_car(Xs), Wl))
    end.

%% Pushes all keys and values of a map onto the dead-arena traversal worklist.
% -spec xaire_push_map_wl(list(Kt), #{Kt => Vt}, xaae_any_list()) -> xaae_any_list().
xaire_push_map_wl(Ks, M, Wl) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Wl;
        false ->
            K = al_car(Ks),
            xaire_push_map_wl(al_cdr(Ks), M, [K | al_cons(maps:get(K, M, nil), Wl)])
    end.

%% Iteratively walks nested values and hrefs via an explicit worklist, trapping on any dead arena generation.
% -spec xaire_check_no_dead_wl(xaae_any_list(), xaae_gen_set(), xaae_int_map()) -> {boolean(), any()}.
xaire_check_no_dead_wl(Wl, DeadGens, Agen) ->
    case (Wl =:= nil orelse Wl =:= []) of
        true -> {values, true, nil};
        false ->
            Cur = al_car(Wl),
            Rem = al_cdr(Wl),
            {values, Ok, Dv} = xaire_deref(Cur, DeadGens),
            case (Ok =:= nil orelse Ok =:= []) of
                true -> {values, nil, Dv};
                false -> case al_truthy(xaire_tag_head_p(Dv, 'xaire-href')) of
                    true -> Addr = al_nth(1, Dv),
                    G = maps:get(Addr, Agen, nil),
                    case (is_number(G) andalso maps:is_key(G, DeadGens)) of
                        true -> {values, nil, [trap, "arena-use-after-free", ("dead arena href 0x" ++ xaire_to_hex(Addr))]};
                        false -> xaire_check_no_dead_wl(Rem, DeadGens, Agen)
                    end;
                    false -> case al_truthy(xaire_raw_p(Dv)) of
                        true -> xaire_check_no_dead_wl(Rem, DeadGens, Agen);
                        false -> case al_truthy(xaire_tag_head_p(Dv, 'xaire-clo')) of
                            true -> xaire_check_no_dead_wl(xaire_push_all_wl(al_nth(2, Dv), Rem), DeadGens, Agen);
                            false -> case al_truthy(xaire_tag_head_p(Dv, 'xaire-fut')) of
                                true -> xaire_check_no_dead_wl(al_cons(al_nth(1, Dv), Rem), DeadGens, Agen);
                                false -> case al_truthy(xaire_tag_head_p(Dv, 'xaire-struct')) of
                                    true -> xaire_check_no_dead_wl(xaire_push_all_wl(al_nth(2, Dv), Rem), DeadGens, Agen);
                                    false -> case (is_list(Dv) andalso Dv =/= []) of
                                        true -> xaire_check_no_dead_wl([al_car(Dv) | al_cons(al_cdr(Dv), Rem)], DeadGens, Agen);
                                        false -> case (is_tuple(Dv) andalso element(1, Dv) =:= al_vec) of
                                            true -> xaire_check_no_dead_wl(xaire_push_all_wl(xaire_vec_to_list(Dv), Rem), DeadGens, Agen);
                                            false -> case is_map(Dv) of
                                                true -> xaire_check_no_dead_wl(xaire_push_map_wl(maps:keys(Dv), Dv, Rem), DeadGens, Agen);
                                                false -> xaire_check_no_dead_wl(Rem, DeadGens, Agen)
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

%% Tail-recursive deep structural equality (checking dead-gens at every level; closures compared by eq)
%% Pushes element-wise pairs from two lists onto the deep structural-equality worklist.
% -spec xaire_push_zip_wl(list(A), list(B), xaae_pair_list(A, B)) -> xaae_pair_list(A, B).
xaire_push_zip_wl(Xs, Ys, Wl) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse (Ys =:= nil orelse Ys =:= [])) of
        true -> Wl;
        false -> xaire_push_zip_wl(al_cdr(Xs), al_cdr(Ys), al_cons(al_cons(al_car(Xs), al_car(Ys)), Wl))
    end.

%% Verifies matching map keys and pushes corresponding value pairs onto the deep equality worklist.
% -spec xaire_push_map_cmp_wl(list(Kt), #{Kt => Vt}, #{Kt => Vt}, xaae_pair_list(Vt, Vt)) -> {boolean(), xaae_pair_list(Vt, Vt)}.
xaire_push_map_cmp_wl(Ks, M1, M2, Wl) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> {values, true, Wl};
        false ->
            K = al_car(Ks),
            case (not maps:is_key(K, M2)) of
                true -> {values, nil, nil};
                false ->
                    xaire_push_map_cmp_wl(
                        al_cdr(Ks),
                        M1,
                        M2,
                        al_cons(al_cons(maps:get(K, M1, nil), maps:get(K, M2, nil)), Wl)
                    )
            end
    end.

%% Accumulates 32-bit little-endian unsigned limbs of a tag-6 heap BigInt href from highest to lowest limb.
% -spec xaire_href_bigint_mag(xaae_mem_map(), any(), integer(), any()) -> any().
xaire_href_bigint_mag(Mem, Addr, I, Acc) ->
    case (I < 0) of
        true -> Acc;
        false ->
            Limb = xaire_read_bytes_le_loop(Mem, ((Addr + 24) + (I * 4)), 0, 4, 0),
            xaire_href_bigint_mag(Mem, Addr, (I - 1), ((Acc * 4294967296) + Limb))
    end.

%% Reconstructs the signed host integer value of a tag-6 heap BigInt href (header kind 48, sign at +8, nlimbs at +16, u32 limbs at +24).
% -spec xaire_href_bigint_val(any(), xaae_mem_map()) -> any().
xaire_href_bigint_val(Addr, Mem) ->
    Hk = xaire_href_hdr_kind(Addr, Mem),
    Sign = xaire_unwrap_int(xaire_mem_load(Mem, (Addr + 8), "i64")),
    Nl = xaire_unwrap_int(xaire_mem_load(Mem, (Addr + 16), "i64")),
    case (is_number(Hk) andalso
        (Hk == 48) andalso
        is_number(Sign) andalso
        is_number(Nl) andalso
        (Nl >= 0) andalso
        (Nl =< 16384)) of
        true ->
            Mag = xaire_href_bigint_mag(Mem, Addr, (Nl - 1), 0),
            case (Sign < 0) of
                true -> (0 - Mag);
                false -> Mag
            end;
        false -> nil
    end.

%% Reads raw f64 or i64 fields from a kind-120/152 heap struct href (starting at offset 16 up to totb) as host values.
% -spec xaire_href_raw_struct_fields(xaae_mem_map(), any(), integer(), integer(), boolean(), xaae_any_list()) -> xaae_any_list().
xaire_href_raw_struct_fields(Mem, Addr, Off, Totb, IsF64, Acc) ->
    case (Off >= Totb) of
        true -> lists:reverse(Acc);
        false ->
            El = case al_truthy(IsF64) of
                true -> xaire_unwrap_f64(xaire_mem_load(Mem, (Addr + Off), "f64"));
                false -> xaire_unwrap_int(xaire_mem_load(Mem, (Addr + Off), "i64"))
            end,
            xaire_href_raw_struct_fields(Mem, Addr, (Off + 8), Totb, IsF64, al_cons(El, Acc))
    end.

%% Dereferences arena wrappers and reifies single-level heap hrefs (pairs, vecs, boxed f64, BigInt) from virtual memory.
% -spec xaire_deref_mem(any(), xaae_gen_set(), xaae_mem_map()) -> {boolean(), any()}.
xaire_deref_mem(V, DeadGens, Mem) ->
    case (not (is_list(V) andalso V =/= [])) of
        true -> {values, true, V};
        false ->
            {values, Ok, Dv} = xaire_deref(V, DeadGens),
            case (Ok =:= nil orelse Ok =:= []) of
                true -> {values, nil, Dv};
                false -> case ((is_list(Dv) andalso Dv =/= []) andalso
                    (al_car(Dv) =:= 'xaire-href') andalso
                    (not (Mem =:= nil orelse Mem =:= []))) of
                    true -> Addr = al_car(al_cdr(Dv)),
                    Htag = al_car(al_cdr(al_cdr(Dv))),
                    case (Htag == 1) of
                        true -> {values, true, al_cons(xaire_mem_load(Mem, (Addr + 8), "val"), xaire_mem_load(Mem, (Addr + 16), "val"))};
                        false -> case (Htag == 5) of
                            true -> Hk = xaire_href_hdr_kind(Addr, Mem),
                            case (is_number(Hk) andalso (Hk == 104)) of
                                true -> Vlen = xaire_unwrap_int(xaire_mem_load(Mem, (Addr + 8), "i64")),
                                {values, true, xaire_list_to_vec(xaire_href_vec_to_list(Mem, Addr, 0, Vlen, nil))};
                                false -> case (is_number(Hk) andalso (Hk == 216)) of
                                    true -> {values, true, xaire_unwrap_f64(xaire_mem_load(Mem, (Addr + 8), "f64"))};
                                    false -> {values, true, Dv}
                                end
                            end;
                            false -> case (Htag == 6) of
                                true -> Iv = xaire_href_bigint_val(Addr, Mem),
                                case is_number(Iv) of
                                    true -> {values, true, Iv};
                                    false -> {values, true, Dv}
                                end;
                                false -> {values, true, Dv}
                            end
                        end
                    end;
                    false -> {values, true, Dv}
                end
            end
    end.

%% Walks a cons spine (unwrapping arena wrappers and tag-1 heap hrefs) for top-level result reification.
% -spec xaire_reify_mem_collect_spine(any(), xaae_mem_map(), xaae_any_list()) -> any().
xaire_reify_mem_collect_spine(Cur, Mem, RevAcc) ->
    case al_truthy(xaire_tag_head_p(Cur, 'xaire-aobj')) of
        true -> xaire_reify_mem_collect_spine(al_nth(2, Cur), Mem, RevAcc);
        false -> case (Cur =:= nil orelse Cur =:= []) of
            true -> {values, lists:reverse(RevAcc), nil};
            false -> case (al_truthy(xaire_tag_head_p(Cur, 'xaire-href')) andalso
                (al_nth(2, Cur) == 1) andalso
                (not (Mem =:= nil orelse Mem =:= []))) of
                true -> Addr = al_nth(1, Cur),
                xaire_reify_mem_collect_spine(
                    xaire_mem_load(Mem, (Addr + 16), "val"),
                    Mem,
                    al_cons(xaire_mem_load(Mem, (Addr + 8), "val"), RevAcc)
                );
                false -> case ((is_list(Cur) andalso Cur =/= []) andalso
                    (not al_truthy(xaire_raw_p(Cur))) andalso
                    (not al_truthy(xaire_special_val_p(Cur)))) of
                    true -> xaire_reify_mem_collect_spine(al_cdr(Cur), Mem, al_cons(al_car(Cur), RevAcc));
                    false -> {values, lists:reverse(RevAcc), Cur}
                end
            end
        end
    end.

%% Explicit-stack iterative loop materializing AIR-L heap hrefs and arena wrappers at arbitrary nesting depth.
% -spec xaire_reify_mem_loop(atom(), any(), xaae_any_list(), xaae_mem_map()) -> any().
xaire_reify_mem_loop(Mode, V, Stk, Mem) ->
    case (Mode =:= enter) of
        true -> case al_truthy(xaire_tag_head_p(V, 'xaire-aobj')) of
            true -> xaire_reify_mem_loop(enter, al_nth(2, V), Stk, Mem);
            false -> case (al_truthy(xaire_tag_head_p(V, 'xaire-href')) andalso (not (Mem =:= nil orelse Mem =:= []))) of
                true -> Addr = al_nth(1, V),
                Htag = al_nth(2, V),
                case (Htag == 1) of
                    true -> {values, Elems, Tail} = xaire_reify_mem_collect_spine(V, Mem, nil),
                    xaire_reify_mem_loop(
                        enter,
                        al_car(Elems),
                        al_cons(['list-elems', al_cdr(Elems), nil, (not (Tail =:= nil orelse Tail =:= [])), Tail], Stk),
                        Mem
                    );
                    false -> case (Htag == 5) of
                        true -> Hk = xaire_href_hdr_kind(Addr, Mem),
                        case (is_number(Hk) andalso (Hk == 104)) of
                            true -> Vlen = xaire_unwrap_int(xaire_mem_load(Mem, (Addr + 8), "i64")),
                            case (is_number(Vlen) andalso (Vlen >= 0)) of
                                true ->
                                    Items = xaire_href_vec_to_list(Mem, Addr, 0, Vlen, nil),
                                    case (Items =:= nil orelse Items =:= []) of
                                        true -> xaire_reify_mem_loop(ret, al_vec([]), Stk, Mem);
                                        false -> xaire_reify_mem_loop(enter, al_car(Items), al_cons(['vec-items', al_cdr(Items), nil], Stk), Mem)
                                    end;
                                false -> xaire_reify_mem_loop(ret, V, Stk, Mem)
                            end;
                            false -> case (is_number(Hk) andalso ((Hk == 120) orelse (Hk == 152))) of
                                true -> Totb = xaire_href_totb(Addr, Mem),
                                case (Totb >= 16) of
                                    true ->
                                        Fs = xaire_href_raw_struct_fields(Mem, Addr, 16, Totb, (Hk == 120), nil),
                                        xaire_reify_mem_loop(
                                            enter,
                                            xaire_mem_load(Mem, (Addr + 8), "val"),
                                            al_cons(['raw-struct', Fs], Stk),
                                            Mem
                                        );
                                    false -> xaire_reify_mem_loop(ret, V, Stk, Mem)
                                end;
                                false -> case (is_number(Hk) andalso (Hk == 216)) of
                                    true -> xaire_reify_mem_loop(ret, xaire_unwrap_f64(xaire_mem_load(Mem, (Addr + 8), "f64")), Stk, Mem);
                                    false -> xaire_reify_mem_loop(ret, V, Stk, Mem)
                                end
                            end
                        end;
                        false -> case (Htag == 6) of
                            true -> Iv = xaire_href_bigint_val(Addr, Mem),
                            xaire_reify_mem_loop(
                                ret,
                                case is_number(Iv) of
                                    true -> Iv;
                                    false -> V
                                end,
                                Stk,
                                Mem
                            );
                            false -> xaire_reify_mem_loop(ret, V, Stk, Mem)
                        end
                    end
                end;
                false -> case ((is_list(V) andalso V =/= []) andalso
                    (not al_truthy(xaire_raw_p(V))) andalso
                    (not al_truthy(xaire_special_val_p(V)))) of
                    true -> {values, Elems_1, Tail_1} = xaire_reify_mem_collect_spine(V, Mem, nil),
                    xaire_reify_mem_loop(
                        enter,
                        al_car(Elems_1),
                        al_cons(['list-elems', al_cdr(Elems_1), nil, (not (Tail_1 =:= nil orelse Tail_1 =:= [])), Tail_1], Stk),
                        Mem
                    );
                    false -> case (is_tuple(V) andalso element(1, V) =:= al_vec) of
                        true -> Items_1 = xaire_vec_to_list(V),
                        case (Items_1 =:= nil orelse Items_1 =:= []) of
                            true -> xaire_reify_mem_loop(ret, al_vec([]), Stk, Mem);
                            false -> xaire_reify_mem_loop(enter, al_car(Items_1), al_cons(['vec-items', al_cdr(Items_1), nil], Stk), Mem)
                        end;
                        false -> case is_map(V) of
                            true -> Kvs = xaire_map_plain_pairs(V),
                            case (Kvs =:= nil orelse Kvs =:= []) of
                                true -> xaire_reify_mem_loop(ret, #{}, Stk, Mem);
                                false ->
                                    xaire_reify_mem_loop(
                                        enter,
                                        al_car(al_car(Kvs)),
                                        al_cons(['map-kvs', al_cdr(Kvs), nil, key, al_cdr(al_car(Kvs)), nil], Stk),
                                        Mem
                                    )
                            end;
                            false -> xaire_reify_mem_loop(ret, V, Stk, Mem)
                        end
                    end
                end
            end
        end;
        false -> case (Stk =:= nil orelse Stk =:= []) of
            true -> V;
            false -> Fr = al_car(Stk),
            Rest = al_cdr(Stk),
            Ftag = al_car(Fr),
            case (Ftag =:= 'vec-items') of
                true -> Rem = al_nth(1, Fr),
                Ndone = al_cons(V, al_nth(2, Fr)),
                case (Rem =:= nil orelse Rem =:= []) of
                    true -> xaire_reify_mem_loop(ret, xaire_list_to_vec(lists:reverse(Ndone)), Rest, Mem);
                    false -> xaire_reify_mem_loop(enter, al_car(Rem), al_cons(['vec-items', al_cdr(Rem), Ndone], Rest), Mem)
                end;
                false -> case (Ftag =:= 'raw-struct') of
                    true -> xaire_reify_mem_loop(ret, xaire_list_to_vec(al_cons(V, al_nth(1, Fr))), Rest, Mem);
                    false -> case (Ftag =:= 'list-elems') of
                        true -> Rem_1 = al_nth(1, Fr),
                        Ndone_1 = al_cons(V, al_nth(2, Fr)),
                        HasTail = al_nth(3, Fr),
                        RawTail = al_nth(4, Fr),
                        case (not (Rem_1 =:= nil orelse Rem_1 =:= [])) of
                            true -> xaire_reify_mem_loop(
                                enter,
                                al_car(Rem_1),
                                al_cons(['list-elems', al_cdr(Rem_1), Ndone_1, HasTail, RawTail], Rest),
                                Mem
                            );
                            false -> case al_truthy(HasTail) of
                                true -> xaire_reify_mem_loop(enter, RawTail, al_cons(['list-tail', Ndone_1], Rest), Mem);
                                false -> xaire_reify_mem_loop(ret, lists:reverse(Ndone_1), Rest, Mem)
                            end
                        end;
                        false -> case (Ftag =:= 'list-tail') of
                            true -> xaire_reify_mem_loop(ret, xaire_rt_append_prefix(al_nth(1, Fr), V), Rest, Mem);
                            false -> RemKvs = al_nth(1, Fr),
                            Phase = al_nth(3, Fr),
                            Slot = al_nth(4, Fr),
                            Rpairs = al_nth(5, Fr),
                            case (Phase =:= key) of
                                true -> xaire_reify_mem_loop(enter, Slot, al_cons(['map-kvs', RemKvs, nil, val, V, Rpairs], Rest), Mem);
                                false ->
                                    Np = al_cons(al_cons(Slot, V), Rpairs),
                                    case (RemKvs =:= nil orelse RemKvs =:= []) of
                                        true -> xaire_reify_mem_loop(ret, xaire_map_from_reified(Np, #{}), Rest, Mem);
                                        false ->
                                            xaire_reify_mem_loop(
                                                enter,
                                                al_car(al_car(RemKvs)),
                                                al_cons(['map-kvs', al_cdr(RemKvs), nil, key, al_cdr(al_car(RemKvs)), Np], Rest),
                                                Mem
                                            )
                                    end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Host map of reified (key . value) entries; a key containing NaN gets its own entry with its value kept in the map's
%% registry (as xaire-map-put-key does), so displaying the reified map still shows it.
% -spec xaire_map_from_reified(xaae_pair_list(any(), any()), xaae_env_map()) -> xaae_env_map().
xaire_map_from_reified(Ps, M) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> M;
        false ->
            K = al_car(al_car(Ps)),
            V = al_cdr(al_car(Ps)),
            xaire_map_from_reified(
                al_cdr(Ps),
                case (K =:= K) of
                    true -> al_put(M, K, V);
                    false -> al_put(al_put(M, K, fun xaire_mkv_tag/1), xaire_nanreg_key(), al_cons(al_vec([fun xaire_mkv_tag/1, K, V, K]), xaire_map_nanreg(M)))
                end
            )
    end.

%% Converts AIR-L heap hrefs (pairs, vecs, raw structs, boxed f64, BigInt) and arena wrappers into host values iteratively.
% -spec xaire_reify_mem_val(any(), xaae_mem_map()) -> any().
xaire_reify_mem_val(V, Mem) ->
    xaire_reify_mem_loop(enter, V, nil, Mem).

%% Worklist walk: true when a (dereferenced) map key is an AIR-L heap href, or reaches an href, arena wrapper, or
%% internal map-entry box (xaire-mkv / nanreg) through pairs, vectors, structs or maps; such keys need a canonical form
%% because host `equal` would compare their addresses, generations, or internal wrapper boxes.
% -spec xaire_key_canon_loop(xaae_any_list(), boolean()) -> boolean().
xaire_key_canon_loop(Wl, Top) ->
    case (Wl =:= nil orelse Wl =:= []) of
        true -> nil;
        false ->
            V = al_car(Wl),
            Rem = al_cdr(Wl),
            case al_truthy(xaire_tag_head_p(V, 'xaire-href')) of
                true -> true;
                false -> case al_truthy(xaire_tag_head_p(V, 'xaire-aobj')) of
                    true -> case al_truthy(Top) of
                        true -> xaire_key_canon_loop(al_cons(al_nth(2, V), Rem), nil);
                        false -> true
                    end;
                    false -> case al_truthy(xaire_tag_head_p(V, 'xaire-struct')) of
                        true -> xaire_key_canon_loop((al_nth(2, V) ++ Rem), nil);
                        false -> case (al_truthy(xaire_mkv_p(V)) orelse al_truthy(xaire_nanreg_key_p(V))) of
                            true -> true;
                            false -> case ((is_list(V) andalso V =/= []) andalso
                                (not al_truthy(xaire_raw_p(V))) andalso
                                (not al_truthy(xaire_special_val_p(V)))) of
                                true -> xaire_key_canon_loop([al_car(V) | al_cons(al_cdr(V), Rem)], nil);
                                false -> case (is_tuple(V) andalso element(1, V) =:= al_vec) of
                                    true -> xaire_key_canon_loop((xaire_vec_to_list(V) ++ Rem), nil);
                                    false -> case is_map(V) of
                                        true -> xaire_key_canon_loop(xaire_push_map_wl(maps:keys(V), V, Rem), nil);
                                        false -> xaire_key_canon_loop(Rem, nil)
                                    end
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Canonical host map key: a key reaching AIR-L heap hrefs (raw structs, pairs, vecs, boxed f64, BigInt) is reified to a
%% host value, so lookups use the same structural `equal` (and map-keys the same order) as native code and alien-eval
%% instead of the virtual address of one particular copy; other keys are used as-is.
% -spec xaire_map_key(any(), xaae_mem_map()) -> any().
xaire_map_key(Dk, Mem) ->
    case ((not (Mem =:= nil orelse Mem =:= [])) andalso al_truthy(xaire_key_canon_loop([Dk], true))) of
        true -> xaire_reify_mem_val(Dk, Mem);
        false -> Dk
    end.

%% Unforgeable private tag of a map entry stored under a canonical key: #(tag original-key value), or
%% #(tag original-key value canonical-key) for an entry whose key contains NaN (see xaire-map-put-key).
xaire_mkv_tag(X) ->
    X.

%% True when a stored map value is a canonical-key entry box.
% -spec xaire_mkv_p(any()) -> boolean().
xaire_mkv_p(V) ->
    ((is_tuple(V) andalso element(1, V) =:= al_vec) andalso
        (al_len(V) >= 3) andalso
        (al_len(V) =< 4) andalso
        (al_at(V, 0) =:= fun xaire_mkv_tag/1)).

%% Stored map value -> program value (unboxing a canonical-key entry).
xaire_mkv_val(V) ->
    case al_truthy(xaire_mkv_p(V)) of
        true -> al_at(V, 2);
        false -> V
    end.

%% Stored map key/value -> the key object the program inserted (raw-struct hrefs stay usable by accessors).
xaire_mkv_key(K, V) ->
    case al_truthy(xaire_mkv_p(V)) of
        true -> al_at(V, 1);
        false -> K
    end.

%% Host key of a map's NaN-key registry: it holds a private host closure, so no program key is ever equal to it.
xaire_nanreg_key() ->
    al_vec([fun xaire_mkv_tag/1, nanreg]).

%% True for the registry key in a host key list.
% -spec xaire_nanreg_key_p(any()) -> boolean().
xaire_nanreg_key_p(K) ->
    ((is_tuple(K) andalso element(1, K) =:= al_vec) andalso
        (al_len(K) == 2) andalso
        (al_at(K, 0) =:= fun xaire_mkv_tag/1)).

%% The NaN-key entry boxes #(tag original-key value canonical-key) of a host map (nil when it has none).
% -spec xaire_map_nanreg(xaae_env_map()) -> xaae_any_list().
xaire_map_nanreg(M) ->
    al_map_get_or(M, xaire_nanreg_key(), nil).

%% Insert KEY -> VAL with structural key semantics. A key needing canonicalization is stored under its reified form with
%% the value boxed together with the original key object, so map-keys returns what the program put. A key containing
%% NaN never equals itself, so (exactly as natively) each such put adds an entry that no get/has/del can find; its host
%% entry only orders it among the keys, and its data lives in the map's registry, matched back by xaire-map-entries.
% -spec xaire_map_put_key(xaae_env_map(), any(), any(), xaae_mem_map()) -> xaae_env_map().
xaire_map_put_key(M, K, V, Mem) ->
    Ck = xaire_map_key(K, Mem),
    case (not (Ck =:= Ck)) of
        true -> al_put(al_put(M, Ck, fun xaire_mkv_tag/1), xaire_nanreg_key(), al_cons(al_vec([fun xaire_mkv_tag/1, K, V, Ck]), xaire_map_nanreg(M)));
        false -> case (Ck =:= K) of
            true -> al_put(M, K, V);
            false -> al_put(M, Ck, al_vec([fun xaire_mkv_tag/1, K, V]))
        end
    end.

%% Look up KEY with structural key semantics, unboxing canonical-key entries (nil when absent).
% -spec xaire_map_get_key(xaae_env_map(), any(), xaae_mem_map()) -> any().
xaire_map_get_key(M, K, Mem) ->
    xaire_mkv_val(maps:get(xaire_map_key(K, Mem), M, nil)).

%% Number of program entries of a host map (the NaN-key registry is not one).
% -spec xaire_map_count(xaae_env_map()) -> integer().
xaire_map_count(M) ->
    case maps:is_key(xaire_nanreg_key(), M) of
        true -> (al_len(M) - 1);
        false -> al_len(M)
    end.

%% Merge two host maps like map-merge: NaN-key entries never collide, so both registries survive.
% -spec xaire_map_merge(xaae_env_map(), xaae_env_map()) -> xaae_env_map().
xaire_map_merge(A, B) ->
    Ra = xaire_map_nanreg(A),
    Rb = xaire_map_nanreg(B),
    M = map_merge(A, B),
    case ((Ra =:= nil orelse Ra =:= []) orelse (Rb =:= nil orelse Rb =:= [])) of
        true -> M;
        false -> al_put(M, xaire_nanreg_key(), (Rb ++ Ra))
    end.

%% Element-wise equality of two f64-vec or f32-vec values treating two NaNs as equal.
% -spec xaire_fvec_nan_eq_p(any(), any(), integer(), integer(), boolean()) -> boolean().
xaire_fvec_nan_eq_p(A, B, I, N, IsF32) ->
    case (I >= N) of
        true -> true;
        false ->
            X = case al_truthy(IsF32) of
                true -> al_at(A, I);
                false -> al_at(A, I)
            end,
            Y = case al_truthy(IsF32) of
                true -> al_at(B, I);
                false -> al_at(B, I)
            end,
            case ((al_truthy(xaire_f64_nan_p(X)) andalso al_truthy(xaire_f64_nan_p(Y))) orelse (X =:= Y)) of
                true -> xaire_fvec_nan_eq_p(A, B, (I + 1), N, IsF32);
                false -> nil
            end
    end.

%% Structural equality treating two NaNs as equal (worklist of pairs), used to match a NaN host key to its registry box.
% -spec xaire_nan_equal_wl(xaae_pair_list(any(), any())) -> boolean().
xaire_nan_equal_wl(Wl) ->
    case (Wl =:= nil orelse Wl =:= []) of
        true -> true;
        false ->
            A = al_car(al_car(Wl)),
            B = al_cdr(al_car(Wl)),
            Rem = al_cdr(Wl),
            case (is_float(A) andalso is_float(B)) of
                true -> case ((al_truthy(xaire_f64_nan_p(A)) andalso al_truthy(xaire_f64_nan_p(B))) orelse (A =:= B)) of
                    true -> xaire_nan_equal_wl(Rem);
                    false -> nil
                end;
                false -> case ((is_list(A) andalso A =/= []) andalso (is_list(B) andalso B =/= [])) of
                    true -> xaire_nan_equal_wl([al_cons(al_car(A), al_car(B)) | al_cons(al_cons(al_cdr(A), al_cdr(B)), Rem)]);
                    false -> case ((is_tuple(A) andalso element(1, A) =:= al_vec) andalso
                        (is_tuple(B) andalso element(1, B) =:= al_vec)) of
                        true -> case (al_len(A) == al_len(B)) of
                            true -> xaire_nan_equal_wl(xaire_push_zip_wl(xaire_vec_to_list(A), xaire_vec_to_list(B), Rem));
                            false -> nil
                        end;
                        false -> case (is_map(A) andalso is_map(B)) of
                            true -> case (xaire_map_count(A) == xaire_map_count(B)) of
                                true -> xaire_nan_equal_wl(xaire_push_zip_wl(xaire_map_plain_pairs(A), xaire_map_plain_pairs(B), Rem));
                                false -> nil
                            end;
                            false -> case ((is_tuple(A) andalso element(1, A) =:= al_vec) andalso
                                (is_tuple(B) andalso element(1, B) =:= al_vec)) of
                                true -> case ((al_len(A) == al_len(B)) andalso al_truthy(xaire_fvec_nan_eq_p(A, B, 0, al_len(A), nil))) of
                                    true -> xaire_nan_equal_wl(Rem);
                                    false -> nil
                                end;
                                false -> case ((is_tuple(A) andalso element(1, A) =:= al_vec) andalso
                                    (is_tuple(B) andalso element(1, B) =:= al_vec)) of
                                    true -> case ((al_len(A) == al_len(B)) andalso al_truthy(xaire_fvec_nan_eq_p(A, B, 0, al_len(A), true))) of
                                        true -> xaire_nan_equal_wl(Rem);
                                        false -> nil
                                    end;
                                    false -> case (A =:= B) of
                                        true -> xaire_nan_equal_wl(Rem);
                                        false -> nil
                                    end
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Remove and return the first registry box whose canonical key matches CK up to NaN: (values box rest-of-registry).
% -spec xaire_nanreg_take(xaae_any_list(), any(), xaae_any_list()) -> any().
xaire_nanreg_take(Reg, Ck, Acc) ->
    case (Reg =:= nil orelse Reg =:= []) of
        true -> {values, nil, lists:reverse(Acc)};
        false -> case al_truthy(xaire_nan_equal_wl([al_cons(al_at(al_car(Reg), 3), Ck)])) of
            true -> {values, al_car(Reg), (lists:reverse(Acc) ++ al_cdr(Reg))};
            false -> xaire_nanreg_take(al_cdr(Reg), Ck, al_cons(al_car(Reg), Acc))
        end
    end.

%% (host-key . stored-value) entries of a host map in its (canonical, native-matching) key order, without the registry;
%% each NaN key takes one matching registry box (entries with equal-up-to-NaN keys are indistinguishable natively).
% -spec xaire_map_entries_loop(xaae_any_list(), xaae_env_map(), xaae_any_list(), xaae_pair_list(any(), any())) -> xaae_pair_list(any(), any()).
xaire_map_entries_loop(Ks, M, Reg, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> lists:reverse(Acc);
        false -> case al_truthy(xaire_nanreg_key_p(al_car(Ks))) of
            true -> xaire_map_entries_loop(al_cdr(Ks), M, Reg, Acc);
            false -> case (al_car(Ks) =:= al_car(Ks)) of
                true -> xaire_map_entries_loop(
                    al_cdr(Ks),
                    M,
                    Reg,
                    al_cons(al_cons(al_car(Ks), maps:get(al_car(Ks), M, nil)), Acc)
                );
                false -> {values, Box, Reg1} = xaire_nanreg_take(Reg, al_car(Ks), nil),
                xaire_map_entries_loop(al_cdr(Ks), M, Reg1, al_cons(al_cons(al_car(Ks), Box), Acc))
            end
        end
    end.

%% All program entries of a host map as (host-key . stored-value), in key order.
% -spec xaire_map_entries(xaae_env_map()) -> xaae_pair_list(any(), any()).
xaire_map_entries(M) ->
    xaire_map_entries_loop(maps:keys(M), M, xaire_map_nanreg(M), nil).

%% Original key objects of a host map in its (canonical, native-matching) key order.
% -spec xaire_map_orig_keys(xaae_env_map()) -> xaae_any_list().
xaire_map_orig_keys(M) ->
    xaire_entries_orig_keys(xaire_map_entries(M), nil).

%% Original key objects of host-map entries.
% -spec xaire_entries_orig_keys(xaae_pair_list(any(), any()), xaae_any_list()) -> xaae_any_list().
xaire_entries_orig_keys(Es, Acc) ->
    case (Es =:= nil orelse Es =:= []) of
        true -> lists:reverse(Acc);
        false ->
            xaire_entries_orig_keys(
                al_cdr(Es),
                al_cons(xaire_mkv_key(al_car(al_car(Es)), al_cdr(al_car(Es))), Acc)
            )
    end.

%% True when any stored value of the map is a canonical-key entry box.
% -spec xaire_map_has_mkv_p(xaae_any_list(), xaae_env_map()) -> boolean().
xaire_map_has_mkv_p(Ks, M) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> nil;
        false -> case al_truthy(xaire_mkv_p(maps:get(al_car(Ks), M, nil))) of
            true -> true;
            false -> xaire_map_has_mkv_p(al_cdr(Ks), M)
        end
    end.

%% Rebuild a host map with canonical-key entry boxes replaced by their values and no registry (for printing, equality
%% and reification, where the canonical key prints and compares exactly like the original object).
% -spec xaire_map_plain(xaae_env_map()) -> xaae_env_map().
xaire_map_plain(M) ->
    case ((not maps:is_key(xaire_nanreg_key(), M)) andalso
        (not al_truthy(xaire_map_has_mkv_p(maps:keys(M), M)))) of
        true -> M;
        false -> xaire_plain_from_entries(xaire_map_entries(M), #{})
    end.

%% Host map of (host-key -> program-value) from entries (a NaN key is re-added as its own entry, as natively).
% -spec xaire_plain_from_entries(xaae_pair_list(any(), any()), xaae_env_map()) -> xaae_env_map().
xaire_plain_from_entries(Es, Acc) ->
    case (Es =:= nil orelse Es =:= []) of
        true -> Acc;
        false ->
            xaire_plain_from_entries(
                al_cdr(Es),
                al_put(Acc, al_car(al_car(Es)), xaire_mkv_val(al_cdr(al_car(Es))))
            )
    end.

%% (canonical-key . program-value) pairs of a host map in key order, unboxing canonical-key entries.
% -spec xaire_map_plain_pairs(xaae_env_map()) -> xaae_pair_list(any(), any()).
xaire_map_plain_pairs(M) ->
    xaire_entries_plain_pairs(xaire_map_entries(M), nil).

%% (host-key . program-value) pairs of host-map entries.
% -spec xaire_entries_plain_pairs(xaae_pair_list(any(), any()), xaae_pair_list(any(), any())) -> xaae_pair_list(any(), any()).
xaire_entries_plain_pairs(Es, Acc) ->
    case (Es =:= nil orelse Es =:= []) of
        true -> lists:reverse(Acc);
        false ->
            xaire_entries_plain_pairs(
                al_cdr(Es),
                al_cons(al_cons(al_car(al_car(Es)), xaire_mkv_val(al_cdr(al_car(Es)))), Acc)
            )
    end.

%% Reifies a list of return values from virtual memory before finalizing interpreter output.
% -spec xaire_reify_mem_list(xaae_any_list(), xaae_mem_map(), xaae_gen_set(), xaae_any_list()) -> xaae_any_list().
xaire_reify_mem_list(Vals, Mem, Dgen, Acc) ->
    case (Vals =:= nil orelse Vals =:= []) of
        true -> lists:reverse(Acc);
        false -> xaire_reify_mem_list(al_cdr(Vals), Mem, Dgen, al_cons(xaire_reify_mem_val(al_car(Vals), Mem), Acc))
    end.

%% Compares raw f64 or i64 payload words of two raw-struct heap objects word-by-word.
% -spec xaire_href_raw_payload_eq(any(), any(), integer(), integer(), boolean(), xaae_mem_map()) -> boolean().
xaire_href_raw_payload_eq(A1, A2, Off, Totb, IsF64, Mem) ->
    case (Off >= Totb) of
        true -> true;
        false -> case al_truthy(IsF64) of
            true -> F1 = xaire_unwrap_f64(xaire_mem_load(Mem, (A1 + Off), "f64")),
            F2 = xaire_unwrap_f64(xaire_mem_load(Mem, (A2 + Off), "f64")),
            case (is_float(F1) andalso is_float(F2) andalso (F1 == F2)) of
                true -> xaire_href_raw_payload_eq(A1, A2, (Off + 8), Totb, IsF64, Mem);
                false -> nil
            end;
            false -> I1 = xaire_unwrap_int(xaire_mem_load(Mem, (A1 + Off), "i64")),
            I2 = xaire_unwrap_int(xaire_mem_load(Mem, (A2 + Off), "i64")),
            case (is_number(I1) andalso is_number(I2) andalso (I1 == I2)) of
                true -> xaire_href_raw_payload_eq(A1, A2, (Off + 8), Totb, IsF64, Mem);
                false -> nil
            end
        end
    end.

%% Pushes element pairs of two heap-allocated vec hrefs onto the structural-equality worklist.
% -spec xaire_href_vec_push_wl(any(), any(), integer(), integer(), xaae_pair_list(any(), any()), xaae_mem_map()) -> xaae_pair_list(any(), any()).
xaire_href_vec_push_wl(A1, A2, I, N, Wl, Mem) ->
    case (I >= N) of
        true -> Wl;
        false ->
            E1 = xaire_mem_load(Mem, ((A1 + 16) + (I * 8)), "val"),
            E2 = xaire_mem_load(Mem, ((A2 + 16) + (I * 8)), "val"),
            xaire_href_vec_push_wl(A1, A2, (I + 1), N, al_cons(al_cons(E1, E2), Wl), Mem)
    end.

%% Compares raw-f64/raw-i64 heap struct payload fields against a host vector's boxed elements.
% -spec xaire_href_raw_vs_vec_eq(any(), xaae_any_vec(), integer(), integer(), boolean(), xaae_gen_set(), xaae_mem_map()) -> any().
xaire_href_raw_vs_vec_eq(A1, V2, I, K, IsF64, DeadGens, Mem) ->
    case (I > K) of
        true -> {values, true, true};
        false ->
            {values, Ok2, El2} = xaire_deref_mem(al_at(V2, I), DeadGens, Mem),
            case (Ok2 =:= nil orelse Ok2 =:= []) of
                true -> {values, nil, El2};
                false -> case al_truthy(IsF64) of
                    true -> F1 = xaire_unwrap_f64(xaire_mem_load(Mem, ((A1 + 8) + (I * 8)), "f64")),
                    F2 = xaire_unwrap_f64(El2),
                    case (is_float(F1) andalso is_float(F2) andalso (F1 == F2)) of
                        true -> xaire_href_raw_vs_vec_eq(A1, V2, (I + 1), K, IsF64, DeadGens, Mem);
                        false -> {values, true, nil}
                    end;
                    false -> I1 = xaire_unwrap_int(xaire_mem_load(Mem, ((A1 + 8) + (I * 8)), "i64")),
                    I2 = xaire_unwrap_strict_int(El2),
                    case (is_number(I1) andalso is_number(I2) andalso (I1 == I2)) of
                        true -> xaire_href_raw_vs_vec_eq(A1, V2, (I + 1), K, IsF64, DeadGens, Mem);
                        false -> {values, true, nil}
                    end
                end
            end
    end.

%% Tail-recursive structural equality across host values and heap hrefs, checking dead arenas and comparing closures by eq.
% -spec xaire_deep_equal_wl(xaae_pair_list(any(), any()), xaae_gen_set(), xaae_mem_map()) -> any().
xaire_deep_equal_wl(Wl, DeadGens, Mem) ->
    case (Wl =:= nil orelse Wl =:= []) of
        true -> {values, true, true};
        false ->
            Pr = al_car(Wl),
            Rem = al_cdr(Wl),
            {values, Ok1, Dx} = xaire_deref_mem(al_car(Pr), DeadGens, Mem),
            case (Ok1 =:= nil orelse Ok1 =:= []) of
                true -> {values, nil, Dx};
                false ->
                    {values, Ok2, Dy} = xaire_deref_mem(al_cdr(Pr), DeadGens, Mem),
                    case (Ok2 =:= nil orelse Ok2 =:= []) of
                        true -> {values, nil, Dy};
                        false -> case (al_truthy(xaire_tag_head_p(Dx, 'xaire-clo')) andalso
                            al_truthy(xaire_tag_head_p(Dy, 'xaire-clo'))) of
                            true -> case (Dx =:= Dy) of
                                true -> xaire_deep_equal_wl(Rem, DeadGens, Mem);
                                false -> {values, true, nil}
                            end;
                            false -> case (al_truthy(xaire_tag_head_p(Dx, 'xaire-clo')) orelse
                                al_truthy(xaire_tag_head_p(Dy, 'xaire-clo'))) of
                                true -> {values, true, nil};
                                false -> case (al_truthy(xaire_tag_head_p(Dx, 'xaire-fut')) andalso
                                    al_truthy(xaire_tag_head_p(Dy, 'xaire-fut'))) of
                                    true -> case (Dx =:= Dy) of
                                        true -> xaire_deep_equal_wl(Rem, DeadGens, Mem);
                                        false -> {values, true, nil}
                                    end;
                                    false -> case (al_truthy(xaire_tag_head_p(Dx, 'xaire-fut')) orelse
                                        al_truthy(xaire_tag_head_p(Dy, 'xaire-fut'))) of
                                        true -> {values, true, nil};
                                        false -> case (al_truthy(xaire_tag_head_p(Dx, 'xaire-href')) andalso
                                            al_truthy(xaire_tag_head_p(Dy, 'xaire-href'))) of
                                            true -> case ((al_nth(1, Dx) == al_nth(1, Dy)) andalso
                                                (al_nth(2, Dx) == al_nth(2, Dy)) andalso
                                                (not ((al_nth(2, Dx) == 5) andalso
                                                    (not (Mem =:= nil orelse Mem =:= [])) andalso
                                                    (xaire_href_hdr_kind(al_nth(1, Dx), Mem) =:= 120)))) of
                                                true -> xaire_deep_equal_wl(Rem, DeadGens, Mem);
                                                false -> case ((al_nth(2, Dx) == 5) andalso
                                                    (al_nth(2, Dy) == 5) andalso
                                                    (not (Mem =:= nil orelse Mem =:= []))) of
                                                    true -> A1 = al_nth(1, Dx),
                                                    A2 = al_nth(1, Dy),
                                                    Hk1 = xaire_href_hdr_kind(A1, Mem),
                                                    Hk2 = xaire_href_hdr_kind(A2, Mem),
                                                    Tb1 = xaire_href_totb(A1, Mem),
                                                    Tb2 = xaire_href_totb(A2, Mem),
                                                    case (is_number(Hk1) andalso
                                                        is_number(Hk2) andalso
                                                        (Hk1 == Hk2) andalso
                                                        ((Hk1 == 120) orelse (Hk1 == 152)) andalso
                                                        (Tb1 == Tb2) andalso
                                                        (Tb1 >= 16)) of
                                                        true -> case al_truthy(xaire_href_raw_payload_eq(A1, A2, 16, Tb1, (Hk1 == 120), Mem)) of
                                                            true ->
                                                                T1 = xaire_mem_load(Mem, (A1 + 8), "val"),
                                                                T2 = xaire_mem_load(Mem, (A2 + 8), "val"),
                                                                xaire_deep_equal_wl(al_cons(al_cons(T1, T2), Rem), DeadGens, Mem);
                                                            false -> {values, true, nil}
                                                        end;
                                                        false -> case (is_number(Hk1) andalso is_number(Hk2) andalso (Hk1 == 104) andalso (Hk2 == 104)) of
                                                            true -> N1 = xaire_unwrap_int(xaire_mem_load(Mem, (A1 + 8), "i64")),
                                                            N2 = xaire_unwrap_int(xaire_mem_load(Mem, (A2 + 8), "i64")),
                                                            case (is_number(N1) andalso is_number(N2) andalso (N1 == N2)) of
                                                                true -> xaire_deep_equal_wl(xaire_href_vec_push_wl(A1, A2, 0, N1, Rem, Mem), DeadGens, Mem);
                                                                false -> {values, true, nil}
                                                            end;
                                                            false -> {values, true, nil}
                                                        end
                                                    end;
                                                    false -> {values, true, nil}
                                                end
                                            end;
                                            false -> case (((al_truthy(xaire_tag_head_p(Dx, 'xaire-href')) andalso
                                                        (al_nth(2, Dx) == 5) andalso
                                                        (is_tuple(Dy) andalso element(1, Dy) =:= al_vec)) orelse
                                                    (al_truthy(xaire_tag_head_p(Dy, 'xaire-href')) andalso
                                                        (al_nth(2, Dy) == 5) andalso
                                                        (is_tuple(Dx) andalso element(1, Dx) =:= al_vec))) andalso
                                                (not (Mem =:= nil orelse Mem =:= []))) of
                                                true -> Hv = case al_truthy(xaire_tag_head_p(Dx, 'xaire-href')) of
                                                    true -> Dx;
                                                    false -> Dy
                                                end,
                                                Vv = case al_truthy(xaire_tag_head_p(Dx, 'xaire-href')) of
                                                    true -> Dy;
                                                    false -> Dx
                                                end,
                                                A1_1 = al_nth(1, Hv),
                                                Hk = xaire_href_hdr_kind(A1_1, Mem),
                                                Tb = xaire_href_totb(A1_1, Mem),
                                                case (is_number(Hk) andalso
                                                    ((Hk == 120) orelse (Hk == 152)) andalso
                                                    (Tb >= 16) andalso
                                                    (al_len(Vv) == al_div((Tb - 8), 8))) of
                                                    true ->
                                                        K = al_div((Tb - 16), 8),
                                                        {values, Okc, Eqp} = xaire_href_raw_vs_vec_eq(A1_1, Vv, 1, K, (Hk == 120), DeadGens, Mem),
                                                        case (Okc =:= nil orelse Okc =:= []) of
                                                            true -> {values, nil, Eqp};
                                                            false -> case (Eqp =:= nil orelse Eqp =:= []) of
                                                                true -> {values, true, nil};
                                                                false -> T1_1 = xaire_mem_load(Mem, (A1_1 + 8), "val"),
                                                                xaire_deep_equal_wl(al_cons(al_cons(T1_1, al_at(Vv, 0)), Rem), DeadGens, Mem)
                                                            end
                                                        end;
                                                    false -> {values, true, nil}
                                                end;
                                                false -> case (al_truthy(xaire_tag_head_p(Dx, 'xaire-struct')) andalso
                                                    al_truthy(xaire_tag_head_p(Dy, 'xaire-struct'))) of
                                                    true -> Fx = al_nth(2, Dx),
                                                    Fy = al_nth(2, Dy),
                                                    case ((al_nth(1, Dx) =:= al_nth(1, Dy)) andalso (xaire_list_len(Fx) == xaire_list_len(Fy))) of
                                                        true -> xaire_deep_equal_wl(xaire_push_zip_wl(Fx, Fy, Rem), DeadGens, Mem);
                                                        false -> {values, true, nil}
                                                    end;
                                                    false -> case ((is_list(Dx) andalso Dx =/= []) andalso
                                                        (not al_truthy(xaire_raw_p(Dx))) andalso
                                                        (not al_truthy(xaire_special_val_p(Dx))) andalso
                                                        (is_list(Dy) andalso Dy =/= []) andalso
                                                        (not al_truthy(xaire_raw_p(Dy))) andalso
                                                        (not al_truthy(xaire_special_val_p(Dy)))) of
                                                        true -> xaire_deep_equal_wl(
                                                            [al_cons(al_car(Dx), al_car(Dy)) | al_cons(al_cons(al_cdr(Dx), al_cdr(Dy)), Rem)],
                                                            DeadGens,
                                                            Mem
                                                        );
                                                        false -> case ((is_tuple(Dx) andalso element(1, Dx) =:= al_vec) andalso
                                                            (is_tuple(Dy) andalso element(1, Dy) =:= al_vec)) of
                                                            true -> case (al_len(Dx) == al_len(Dy)) of
                                                                true ->
                                                                    xaire_deep_equal_wl(
                                                                        xaire_push_zip_wl(xaire_vec_to_list(Dx), xaire_vec_to_list(Dy), Rem),
                                                                        DeadGens,
                                                                        Mem
                                                                    );
                                                                false -> {values, true, nil}
                                                            end;
                                                            false -> case (is_map(Dx) andalso is_map(Dy)) of
                                                                true -> case (not (xaire_map_count(Dx) == xaire_map_count(Dy))) of
                                                                    true -> {values, true, nil};
                                                                    false ->
                                                                        {values, Okm, Nwl} = xaire_push_map_cmp_wl(maps:keys(xaire_map_plain(Dx)), xaire_map_plain(Dx), xaire_map_plain(Dy), Rem),
                                                                        case (Okm =:= nil orelse Okm =:= []) of
                                                                            true -> {values, true, nil};
                                                                            false -> xaire_deep_equal_wl(Nwl, DeadGens, Mem)
                                                                        end
                                                                end;
                                                                false -> case (Dx =:= Dy) of
                                                                    true -> xaire_deep_equal_wl(Rem, DeadGens, Mem);
                                                                    false -> {values, true, nil}
                                                                end
                                                            end
                                                        end
                                                    end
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

%% Computes proper-list length while dereferencing each cons link against dead-arena generations.
% -spec xaire_list_len_deref(any(), xaae_gen_set(), integer()) -> any().
xaire_list_len_deref(Xs, DeadGens, N) ->
    {values, Ok, Dv} = xaire_deref(Xs, DeadGens),
    case (Ok =:= nil orelse Ok =:= []) of
        true -> {values, nil, Dv};
        false -> case (Dv =:= nil orelse Dv =:= []) of
            true -> {values, true, N};
            false -> case ((is_list(Dv) andalso Dv =/= []) andalso
                (not al_truthy(xaire_raw_p(Dv))) andalso
                (not al_truthy(xaire_special_val_p(Dv)))) of
                true -> xaire_list_len_deref(al_cdr(Dv), DeadGens, al_wrap((N + 1)));
                false -> {values, true, nil}
            end
        end
    end.

%% Computes runtime list length across both host cons lists and tag-1 heap pair hrefs for rt_b_length.
% -spec xaire_rt_list_length(any(), xaae_gen_set(), xaae_mem_map(), integer()) -> any().
xaire_rt_list_length(Xs, DeadGens, Mem, N) ->
    {values, Ok, Dv} = xaire_deref(Xs, DeadGens),
    case (Ok =:= nil orelse Ok =:= []) of
        true -> {values, nil, Dv};
        false -> case (al_truthy(xaire_tag_head_p(Dv, 'xaire-href')) andalso (al_nth(2, Dv) == 1)) of
            true -> xaire_rt_list_length(
                xaire_mem_load(Mem, (al_nth(1, Dv) + 16), "val"),
                DeadGens,
                Mem,
                al_wrap((N + 1))
            );
            false -> case ((is_list(Dv) andalso Dv =/= []) andalso
                (not al_truthy(xaire_raw_p(Dv))) andalso
                (not al_truthy(xaire_special_val_p(Dv)))) of
                true -> xaire_rt_list_length(al_cdr(Dv), DeadGens, Mem, al_wrap((N + 1)));
                false -> {values, true, [N]}
            end
        end
    end.

%% Reverses a list (host pairs or tag-1 hrefs) onto a tail while checking arena liveness; traps on improper lists.
% -spec xaire_rev_append_deref(any(), xaae_any_list(), xaae_gen_set(), xaae_mem_map()) -> any().
xaire_rev_append_deref(Xs, Tail, DeadGens, Mem) ->
    {values, Ok, Dv} = xaire_deref_mem(Xs, DeadGens, Mem),
    case (Ok =:= nil orelse Ok =:= []) of
        true -> {values, nil, Dv};
        false -> case (Dv =:= nil orelse Dv =:= []) of
            true -> {values, true, Tail};
            false -> case ((is_list(Dv) andalso Dv =/= []) andalso
                (not al_truthy(xaire_raw_p(Dv))) andalso
                (not al_truthy(xaire_special_val_p(Dv)))) of
                true -> xaire_rev_append_deref(al_cdr(Dv), al_cons(al_car(Dv), Tail), DeadGens, Mem);
                false -> {values, nil, [trap, "type", "h.rev.reuse expects proper list"]}
            end
        end
    end.

%% Marks every 8-byte aligned word of a heap allocation with its owning arena generation for UAF checks.
% -spec xaire_record_alloc_gen(xaae_int_map(), any(), integer(), integer(), integer()) -> xaae_int_map().
xaire_record_alloc_gen(Agen, Base, Off, Limit, Gen) ->
    case (Off >= Limit) of
        true -> Agen;
        false -> xaire_record_alloc_gen(al_put(Agen, (Base + Off), Gen), Base, (Off + 8), Limit, Gen)
    end.

%% Tail-recursive explicit-stack evacuator for h.arena.exit and h.catch-ret.
%% evst = (list mem hp agen asize)
% -spec xaire_evac_href_step(any(), any(), integer(), integer(), integer(), xaae_any_list(), xaae_gen_set(), integer(), xaae_any_list()) -> any().
xaire_evac_href_step(SrcAddr, DstBase, Off, Limit, Tag, Stk, DeadGens, OuterGen, Evst) ->
    case (Off >= Limit) of
        true -> xaire_evac_finish(xaire_mk_href(DstBase, Tag), Stk, DeadGens, OuterGen, Evst);
        false ->
            Mem = al_nth(0, Evst),
            Sw = maps:get((SrcAddr + Off), Mem, nil),
            case al_truthy(xaire_tag_head_p(Sw, wval)) of
                true -> xaire_evac_push(
                    al_nth(1, Sw),
                    al_cons(['ev-href-slot', SrcAddr, DstBase, Off, Limit, Tag], Stk),
                    DeadGens,
                    OuterGen,
                    Evst
                );
                false -> case (Sw =:= nil orelse Sw =:= []) of
                    true -> xaire_evac_href_step(SrcAddr, DstBase, (Off + 8), Limit, Tag, Stk, DeadGens, OuterGen, Evst);
                    false -> Nm = al_put(Mem, (DstBase + Off), Sw),
                    xaire_evac_href_step(
                        SrcAddr,
                        DstBase,
                        (Off + 8),
                        Limit,
                        Tag,
                        Stk,
                        DeadGens,
                        OuterGen,
                        [Nm, al_nth(1, Evst), al_nth(2, Evst), al_nth(3, Evst)]
                    )
                end
            end
    end.

%% Unwinds explicit evacuation continuation frames, rebuilding copied values in the surviving outer generation.
% -spec xaire_evac_finish(any(), xaae_any_list(), xaae_gen_set(), integer(), xaae_any_list()) -> any().
xaire_evac_finish(Val, Stk, DeadGens, OuterGen, Evst) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> {values, true, al_cons(Val, Evst)};
        false ->
            Fr = al_car(Stk),
            Rem = al_cdr(Stk),
            Tag = al_nth(0, Fr),
            case (Tag =:= 'ev-aobj') of
                true -> Og = al_nth(1, Fr),
                xaire_evac_finish(
                    case (Og == 0) of
                        true -> Val;
                        false -> xaire_mk_aobj(Og, Val)
                    end,
                    Rem,
                    DeadGens,
                    OuterGen,
                    Evst
                );
                false -> case (Tag =:= 'ev-href-slot') of
                    true -> SrcAddr = al_nth(1, Fr),
                    DstBase = al_nth(2, Fr),
                    Off = al_nth(3, Fr),
                    Limit = al_nth(4, Fr),
                    Htag = al_nth(5, Fr),
                    Nm = al_put(al_nth(0, Evst), (DstBase + Off), [wval, Val]),
                    Nev = [Nm, al_nth(1, Evst), al_nth(2, Evst), al_nth(3, Evst)],
                    xaire_evac_href_step(SrcAddr, DstBase, (Off + 8), Limit, Htag, Rem, DeadGens, OuterGen, Nev);
                    false -> case (Tag =:= 'ev-cons-l') of
                        true -> xaire_evac_push(
                            al_nth(2, Fr),
                            al_cons(['ev-cons-r', al_nth(1, Fr), Val], Rem),
                            DeadGens,
                            OuterGen,
                            Evst
                        );
                        false -> case (Tag =:= 'ev-cons-r') of
                            true -> P = al_cons(al_nth(2, Fr), Val),
                            xaire_evac_finish(P, Rem, DeadGens, OuterGen, Evst);
                            false -> case (Tag =:= 'ev-vec') of
                                true -> Done = al_cons(Val, al_nth(2, Fr)),
                                Todo = al_nth(3, Fr),
                                case (Todo =:= nil orelse Todo =:= []) of
                                    true -> xaire_evac_finish(xaire_list_to_vec(lists:reverse(Done)), Rem, DeadGens, OuterGen, Evst);
                                    false ->
                                        xaire_evac_push(
                                            al_car(Todo),
                                            al_cons(['ev-vec', al_nth(1, Fr), Done, al_cdr(Todo)], Rem),
                                            DeadGens,
                                            OuterGen,
                                            Evst
                                        )
                                end;
                                false -> case (Tag =:= 'ev-struct') of
                                    true -> Done_1 = al_cons(Val, al_nth(3, Fr)),
                                    Todo_1 = al_nth(4, Fr),
                                    case (Todo_1 =:= nil orelse Todo_1 =:= []) of
                                        true ->
                                            xaire_evac_finish(
                                                xaire_mk_struct(al_nth(2, Fr), lists:reverse(Done_1)),
                                                Rem,
                                                DeadGens,
                                                OuterGen,
                                                Evst
                                            );
                                        false ->
                                            xaire_evac_push(
                                                al_car(Todo_1),
                                                al_cons(['ev-struct', al_nth(1, Fr), al_nth(2, Fr), Done_1, al_cdr(Todo_1)], Rem),
                                                DeadGens,
                                                OuterGen,
                                                Evst
                                            )
                                    end;
                                    false -> case (Tag =:= 'ev-clo') of
                                        true -> Done_2 = al_cons(Val, al_nth(3, Fr)),
                                        Todo_2 = al_nth(4, Fr),
                                        case (Todo_2 =:= nil orelse Todo_2 =:= []) of
                                            true -> xaire_evac_finish(xaire_mk_clo(al_nth(2, Fr), lists:reverse(Done_2)), Rem, DeadGens, OuterGen, Evst);
                                            false ->
                                                xaire_evac_push(
                                                    al_car(Todo_2),
                                                    al_cons(['ev-clo', al_nth(1, Fr), al_nth(2, Fr), Done_2, al_cdr(Todo_2)], Rem),
                                                    DeadGens,
                                                    OuterGen,
                                                    Evst
                                                )
                                        end;
                                        false -> case (Tag =:= 'ev-fut') of
                                            true -> xaire_evac_finish(xaire_mk_fut(Val), Rem, DeadGens, OuterGen, Evst);
                                            false -> case (Tag =:= 'ev-map-k') of
                                                true -> CurPair = al_nth(1, Fr),
                                                xaire_evac_push(
                                                    al_cdr(CurPair),
                                                    al_cons(['ev-map-v', Val, al_nth(2, Fr), al_nth(3, Fr)], Rem),
                                                    DeadGens,
                                                    OuterGen,
                                                    Evst
                                                );
                                                false -> case (Tag =:= 'ev-map-v') of
                                                    true -> Done_3 = al_cons(al_cons(al_nth(1, Fr), Val), al_nth(3, Fr)),
                                                    Todo_3 = al_nth(2, Fr),
                                                    case (Todo_3 =:= nil orelse Todo_3 =:= []) of
                                                        true -> xaire_evac_finish(map_from_pairs(lists:reverse(Done_3)), Rem, DeadGens, OuterGen, Evst);
                                                        false ->
                                                            xaire_evac_push(
                                                                al_car(al_car(Todo_3)),
                                                                al_cons(['ev-map-k', al_car(Todo_3), al_cdr(Todo_3), Done_3], Rem),
                                                                DeadGens,
                                                                OuterGen,
                                                                Evst
                                                            )
                                                    end;
                                                    false -> xaire_evac_finish(Val, Rem, DeadGens, OuterGen, Evst)
                                                end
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

%% Extracts a map's entries into an explicit (key . val) list for tail-recursive evacuation and formatting.
% -spec xaire_evac_map_pairs(list(Kt), #{Kt => Vt}, xaae_pair_list(Kt, Vt)) -> xaae_pair_list(Kt, Vt).
xaire_evac_map_pairs(Ks, M, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> lists:reverse(Acc);
        false ->
            K = al_car(Ks),
            xaire_evac_map_pairs(al_cdr(Ks), M, al_cons(al_cons(K, maps:get(K, M, nil)), Acc))
    end.

%% Inspects a value during arena evacuation, deep-copying younger-generation aobj/href allocations into outer-gen.
% -spec xaire_evac_push(any(), xaae_any_list(), xaae_gen_set(), integer(), xaae_any_list()) -> any().
xaire_evac_push(V, Stk, DeadGens, OuterGen, Evst) ->
    case al_truthy(xaire_tag_head_p(V, 'xaire-aobj')) of
        true -> Gen = al_nth(1, V),
        Pl = al_nth(2, V),
        case maps:is_key(Gen, DeadGens) of
            true -> {values, nil, [trap, "arena-use-after-free", ("evacuate dead arena generation " ++ al_str(Gen))]};
            false -> case (Gen > OuterGen) of
                true -> xaire_evac_push(Pl, al_cons(['ev-aobj', OuterGen], Stk), DeadGens, OuterGen, Evst);
                false -> xaire_evac_finish(V, Stk, DeadGens, OuterGen, Evst)
            end
        end;
        false -> case al_truthy(xaire_raw_p(V)) of
            true -> xaire_evac_finish(V, Stk, DeadGens, OuterGen, Evst);
            false -> case al_truthy(xaire_tag_head_p(V, 'xaire-href')) of
                true -> Addr = al_nth(1, V),
                Htag = al_nth(2, V),
                Agen = al_nth(2, Evst),
                G = maps:get(Addr, Agen, nil),
                case (is_number(G) andalso maps:is_key(G, DeadGens)) of
                    true -> {values, nil, [trap, "arena-use-after-free", ("evacuate dead arena href 0x" ++ xaire_to_hex(Addr))]};
                    false -> case (is_number(G) andalso (G > OuterGen)) of
                        true -> Asize = al_nth(3, Evst),
                        Asz = al_map_get_or(Asize, Addr, 8),
                        Hp = al_nth(1, Evst),
                        Nhp = (Hp + Asz),
                        Agen1 = case (OuterGen > 0) of
                            true -> xaire_record_alloc_gen(Agen, Hp, 0, Asz, OuterGen);
                            false -> Agen
                        end,
                        _Th1 = Asz,
                        _Th2 = al_put(Asize, Hp, _Th1),
                        _Th3 = [al_nth(0, Evst), Nhp, Agen1, _Th2],
                        xaire_evac_href_step(Addr, Hp, 0, Asz, Htag, Stk, DeadGens, OuterGen, _Th3);
                        false -> xaire_evac_finish(V, Stk, DeadGens, OuterGen, Evst)
                    end
                end;
                false -> case al_truthy(xaire_tag_head_p(V, 'xaire-clo')) of
                    true -> Caps = al_nth(2, V),
                    case (Caps =:= nil orelse Caps =:= []) of
                        true -> xaire_evac_finish(V, Stk, DeadGens, OuterGen, Evst);
                        false ->
                            xaire_evac_push(
                                al_car(Caps),
                                al_cons(['ev-clo', 0, al_nth(1, V), nil, al_cdr(Caps)], Stk),
                                DeadGens,
                                OuterGen,
                                Evst
                            )
                    end;
                    false -> case al_truthy(xaire_tag_head_p(V, 'xaire-fut')) of
                        true -> xaire_evac_push(al_nth(1, V), al_cons(['ev-fut'], Stk), DeadGens, OuterGen, Evst);
                        false -> case al_truthy(xaire_tag_head_p(V, 'xaire-struct')) of
                            true -> Fs = al_nth(2, V),
                            case (Fs =:= nil orelse Fs =:= []) of
                                true -> xaire_evac_finish(V, Stk, DeadGens, OuterGen, Evst);
                                false ->
                                    xaire_evac_push(
                                        al_car(Fs),
                                        al_cons(['ev-struct', 0, al_nth(1, V), nil, al_cdr(Fs)], Stk),
                                        DeadGens,
                                        OuterGen,
                                        Evst
                                    )
                            end;
                            false -> case (is_list(V) andalso V =/= []) of
                                true -> xaire_evac_push(al_car(V), al_cons(['ev-cons-l', 0, al_cdr(V)], Stk), DeadGens, OuterGen, Evst);
                                false -> case (is_tuple(V) andalso element(1, V) =:= al_vec) of
                                    true -> Xs = xaire_vec_to_list(V),
                                    case (Xs =:= nil orelse Xs =:= []) of
                                        true -> xaire_evac_finish(V, Stk, DeadGens, OuterGen, Evst);
                                        false -> xaire_evac_push(al_car(Xs), al_cons(['ev-vec', 0, nil, al_cdr(Xs)], Stk), DeadGens, OuterGen, Evst)
                                    end;
                                    false -> case is_map(V) of
                                        true -> Ks = maps:keys(V),
                                        case (Ks =:= nil orelse Ks =:= []) of
                                            true -> xaire_evac_finish(V, Stk, DeadGens, OuterGen, Evst);
                                            false ->
                                                Kvs = xaire_evac_map_pairs(Ks, V, nil),
                                                xaire_evac_push(
                                                    al_car(al_car(Kvs)),
                                                    al_cons(['ev-map-k', al_car(Kvs), al_cdr(Kvs), nil], Stk),
                                                    DeadGens,
                                                    OuterGen,
                                                    Evst
                                                )
                                        end;
                                        false -> xaire_evac_finish(V, Stk, DeadGens, OuterGen, Evst)
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Evacuates a list of escaping values (from h.arena.exit or h.catch-ret) out of dying arena generations.
% -spec xaire_evacuate_list(xaae_any_list(), xaae_gen_set(), integer(), xaae_any_list(), xaae_any_list()) -> any().
xaire_evacuate_list(Vals, DeadGens, OuterGen, Evst, Acc) ->
    case (Vals =:= nil orelse Vals =:= []) of
        true -> {values, true, al_cons(lists:reverse(Acc), Evst)};
        false ->
            {values, Ok, Res} = xaire_evac_push(al_car(Vals), nil, DeadGens, OuterGen, Evst),
            case (Ok =:= nil orelse Ok =:= []) of
                true -> {values, nil, Res};
                false -> xaire_evacuate_list(al_cdr(Vals), DeadGens, OuterGen, al_cdr(Res), al_cons(al_car(Res), Acc))
            end
    end.

%% Canonical formatter (tail-recursive explicit stack)
%% Formats a host f64 using canonical lowercase nan, inf, and -inf spellings for non-finite values.
% -spec xaire_fmt_f64(float()) -> string().
xaire_fmt_f64(X) ->
    case al_truthy(xaire_f64_nan_p(X)) of
        true -> "nan";
        false -> case (X == xaire_f64_inf()) of
            true -> "inf";
            false -> case (X == xaire_f64_ninf()) of
                true -> "-inf";
                false -> al_str(X)
            end
        end
    end.

%% Joins a list of strings with a separator string using tail-recursive accumulation.
% -spec xaire_fmt_list_join(xaae_str_list(), string(), xaae_str_list()) -> string().
xaire_fmt_list_join(Xs, Sep, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            Nxt = al_cdr(Xs),
            case (Nxt =:= nil orelse Nxt =:= []) of
                true -> bytes_concat(lists:reverse(al_cons(al_car(Xs), Acc)));
                false -> xaire_fmt_list_join(Nxt, Sep, [Sep | al_cons(al_car(Xs), Acc)])
            end
    end.

%% Schedules reversed map key:value entries onto the explicit formatter stack.
% -spec xaire_push_map_fmt_rev(xaae_pair_list(any(), any()), xaae_fmt_stk()) -> xaae_fmt_stk().
xaire_push_map_fmt_rev(Rkvs, Stk) ->
    case (Rkvs =:= nil orelse Rkvs =:= []) of
        true -> Stk;
        false ->
            Kv = al_car(Rkvs),
            Nxt = al_cdr(Rkvs),
            S1 = [al_cons(1, al_car(Kv)) | [al_cons(0, ":") | al_cons(al_cons(1, al_cdr(Kv)), Stk)]],
            case (Nxt =:= nil orelse Nxt =:= []) of
                true -> S1;
                false -> xaire_push_map_fmt_rev(Nxt, al_cons(al_cons(0, " "), S1))
            end
    end.

%% Decodes raw f64/f32 bit lanes of a SIMD vector into printable floats before formatting.
% -spec xaire_fmt_vec_elems(string(), xaae_any_list(), xaae_any_list()) -> xaae_any_list().
xaire_fmt_vec_elems(Ety, Elems, Acc) ->
    case (Elems =:= nil orelse Elems =:= []) of
        true -> lists:reverse(Acc);
        false ->
            El = al_car(Elems),
            xaire_fmt_vec_elems(
                Ety,
                al_cdr(Elems),
                al_cons(case (Ety =:= "f64") of
                    true -> xaire_bits_to_f64(El);
                    false -> case (Ety =:= "f32") of
                        true -> xaire_bits32_to_f64(El);
                        false -> El
                    end
                end, Acc)
            )
    end.

%% Tail-recursive explicit-stack value printer handling raw AIR values, hrefs, closures, structs, lists, vecs, and maps.
% -spec xaire_fmt_loop(xaae_fmt_stk(), xaae_str_list()) -> string().
xaire_fmt_loop(Stk, Out) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> bytes_concat(lists:reverse(Out));
        false ->
            Top = al_car(Stk),
            Rem = al_cdr(Stk),
            Tag = al_car(Top),
            Item = al_cdr(Top),
            case (Tag == 0) of
                true -> xaire_fmt_loop(Rem, al_cons(Item, Out));
                false -> case al_truthy(xaire_tag_head_p(Item, 'xaire-aobj')) of
                    true -> xaire_fmt_loop(al_cons(al_cons(1, al_nth(2, Item)), Rem), Out);
                    false -> case al_truthy(xaire_tag_head_p(Item, 'xaire-i64')) of
                        true -> xaire_fmt_loop(Rem, al_cons(al_str(al_nth(1, Item)), Out));
                        false -> case al_truthy(xaire_tag_head_p(Item, 'xaire-f64')) of
                            true -> xaire_fmt_loop(Rem, al_cons(xaire_fmt_f64(al_nth(1, Item)), Out));
                            false -> case al_truthy(xaire_tag_head_p(Item, 'xaire-b1')) of
                                true -> xaire_fmt_loop(
                                    Rem,
                                    al_cons(case al_truthy(al_nth(1, Item)) of
                                        true -> "t";
                                        false -> "nil"
                                    end, Out)
                                );
                                false -> case al_truthy(xaire_tag_head_p(Item, 'xaire-ptr')) of
                                    true -> xaire_fmt_loop(Rem, al_cons(("#<ptr 0x" ++ (xaire_to_hex(al_nth(1, Item)) ++ ">")), Out));
                                    false -> case al_truthy(xaire_tag_head_p(Item, 'xaire-href')) of
                                        true -> xaire_fmt_loop(
                                            Rem,
                                            al_cons(("#<href 0x" ++ (xaire_to_hex((al_nth(1, Item) + al_nth(2, Item))) ++ ">")), Out)
                                        );
                                        false -> case al_truthy(xaire_tag_head_p(Item, 'xaire-clo')) of
                                            true -> xaire_fmt_loop(Rem, al_cons(("#<closure " ++ (al_nth(1, Item) ++ ">")), Out));
                                            false -> case al_truthy(xaire_tag_head_p(Item, 'xaire-fut')) of
                                                true -> xaire_fmt_loop(Rem, al_cons("#<future>", Out));
                                                false -> case al_truthy(xaire_tag_head_p(Item, 'xaire-hamt-fallback')) of
                                                    true -> xaire_fmt_loop(Rem, al_cons("#<hamt-fallback>", Out));
                                                    false -> case al_truthy(xaire_tag_head_p(Item, 'xaire-struct')) of
                                                        true -> Fs = al_nth(2, Item),
                                                        xaire_fmt_loop(
                                                            xaire_push_sep_items(Fs, al_cons(al_cons(0, ">"), Rem)),
                                                            al_cons(("#<struct " ++ (al_nth(1, Item) ++ " ")), Out)
                                                        );
                                                        false -> case al_truthy(xaire_tag_head_p(Item, 'xaire-vec')) of
                                                            true -> Es = xaire_fmt_vec_elems(al_nth(1, Item), al_nth(2, Item), nil),
                                                            xaire_fmt_loop(xaire_push_sep_items(Es, al_cons(al_cons(0, ")"), Rem)), al_cons("#(", Out));
                                                            false -> case (is_list(Item) andalso Item =/= []) of
                                                                true -> Col = xaire_collect_pair(Item, nil),
                                                                case (al_null(al_cdr(Col)) andalso al_truthy(xaire_quote_form_rev_p(al_car(Col)))) of
                                                                    true -> xaire_fmt_loop(al_cons(al_cons(1, al_car(al_car(Col))), Rem), al_cons("'", Out));
                                                                    false ->
                                                                        xaire_fmt_loop(
                                                                            xaire_push_sep_items(
                                                                                lists:reverse(al_car(Col)),
                                                                                case al_null(al_cdr(Col)) of
                                                                                    true -> al_cons(al_cons(0, ")"), Rem);
                                                                                    false -> [al_cons(0, " . ") | [al_cons(1, al_cdr(Col)) | al_cons(al_cons(0, ")"), Rem)]]
                                                                                end
                                                                            ),
                                                                            al_cons("(", Out)
                                                                        )
                                                                end;
                                                                false -> case (is_tuple(Item) andalso element(1, Item) =:= al_vec) of
                                                                    true -> Es_1 = xaire_vec_to_list(Item),
                                                                    xaire_fmt_loop(xaire_push_sep_items(Es_1, al_cons(al_cons(0, ")"), Rem)), al_cons("#(", Out));
                                                                    false -> case is_map(Item) of
                                                                        true -> Ks = maps:keys(Item),
                                                                        case (Ks =:= nil orelse Ks =:= []) of
                                                                            true -> xaire_fmt_loop(Rem, al_cons("#{}", Out));
                                                                            false ->
                                                                                Kvs = xaire_map_plain_pairs(Item),
                                                                                xaire_fmt_loop(
                                                                                    xaire_push_map_fmt_rev(lists:reverse(Kvs), al_cons(al_cons(0, "}"), Rem)),
                                                                                    al_cons("#{", Out)
                                                                                )
                                                                        end;
                                                                        false -> case is_float(Item) of
                                                                            true -> xaire_fmt_loop(Rem, al_cons(xaire_fmt_f64(Item), Out));
                                                                            false -> xaire_fmt_loop(Rem, al_cons(format_sexp(Item), Out))
                                                                        end
                                                                    end
                                                                end
                                                            end
                                                        end
                                                    end
                                                end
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

%% True when reversed proper-list elements spell `(quote x)`, which the native printer abbreviates as `'x`.
% -spec xaire_quote_form_rev_p(xaae_any_list()) -> boolean().
xaire_quote_form_rev_p(Ritems) ->
    ((is_list(Ritems) andalso Ritems =/= []) andalso
        al_pairp(al_cdr(Ritems)) andalso
        al_null(al_cdr(al_cdr(Ritems))) andalso
        (al_car(al_cdr(Ritems)) =:= quote)).

%% Walks a cons spine (unwrapping arena objects) to separate list elements from any non-nil dotted tail.
% -spec xaire_collect_pair(any(), xaae_any_list()) -> {xaae_any_list(), any()}.
xaire_collect_pair(P, Acc) ->
    case al_truthy(xaire_tag_head_p(P, 'xaire-aobj')) of
        true -> xaire_collect_pair(al_nth(2, P), Acc);
        false -> case ((is_list(P) andalso P =/= []) andalso
            (not al_truthy(xaire_raw_p(P))) andalso
            (not al_truthy(xaire_special_val_p(P)))) of
            true -> xaire_collect_pair(al_cdr(P), al_cons(al_car(P), Acc));
            false -> al_cons(Acc, P)
        end
    end.

%% Pushes reversed items separated by space tokens onto the explicit formatter stack.
% -spec xaire_push_sep_items_rev(xaae_any_list(), xaae_fmt_stk()) -> xaae_fmt_stk().
xaire_push_sep_items_rev(Ritems, Stk) ->
    case (Ritems =:= nil orelse Ritems =:= []) of
        true -> Stk;
        false ->
            It = al_car(Ritems),
            Nxt = al_cdr(Ritems),
            S1 = al_cons(al_cons(1, It), Stk),
            case (Nxt =:= nil orelse Nxt =:= []) of
                true -> S1;
                false -> xaire_push_sep_items_rev(Nxt, al_cons(al_cons(0, " "), S1))
            end
    end.

%% Schedules a sequence of values onto the formatter stack in forward order with space separators.
% -spec xaire_push_sep_items(xaae_any_list(), xaae_fmt_stk()) -> xaae_fmt_stk().
xaire_push_sep_items(Items, Stk) ->
    xaire_push_sep_items_rev(lists:reverse(Items), Stk).

%% Formats any interpreter runtime value into its canonical printable string representation.
% -spec xaire_format_val(any()) -> string().
xaire_format_val(V) ->
    xaire_fmt_loop([al_cons(1, V)], nil).

%% Kind info: (list kind-num tag)
% -spec xaire_kind_info(string()) -> xaae_int_list().
xaire_kind_info(Name) ->
    case (Name =:= "pair") of
        true -> [8, 1];
        false -> case (Name =:= "string") of
            true -> [16, 2];
            false -> case (Name =:= "symbol") of
                true -> [24, 3];
                false -> case (Name =:= "closure") of
                    true -> [32, 4];
                    false -> case (Name =:= "cell") of
                        true -> [40, 5];
                        false -> case (Name =:= "bigint") of
                            true -> [48, 6];
                            false -> case (Name =:= "f64-vec") of
                                true -> [56, 5];
                                false -> case (Name =:= "pid") of
                                    true -> [72, 5];
                                    false -> case (Name =:= "f32-vec") of
                                        true -> [88, 5];
                                        false -> case (Name =:= "vec") of
                                            true -> [104, 5];
                                            false -> case (Name =:= "raw-f64-struct") of
                                                true -> [120, 5];
                                                false -> case (Name =:= "i64-vec") of
                                                    true -> [136, 5];
                                                    false -> case (Name =:= "raw-i64-struct") of
                                                        true -> [152, 5];
                                                        false -> case (Name =:= "map") of
                                                            true -> [168, 5];
                                                            false -> case (Name =:= "future") of
                                                                true -> [176, 5];
                                                                false -> case (Name =:= "i32-vec") of
                                                                    true -> [184, 5];
                                                                    false -> case (Name =:= "slice") of
                                                                        true -> [200, 5];
                                                                        false -> case (Name =:= "strbuf") of
                                                                            true -> [208, 5];
                                                                            false -> case (Name =:= "f64") of
                                                                                true -> [216, 5];
                                                                                false -> case (Name =:= "hnode") of
                                                                                    true -> [232, 5];
                                                                                    false -> case (Name =:= "u8-vec") of
                                                                                        true -> [248, 5];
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
    end.

%% Maps a Thread Context (TC) slot name to its byte offset and GC-root boolean flag per the Alien runtime ABI.
% -spec xaire_tc_slot_info(string()) -> xaae_any_list().
xaire_tc_slot_info(Name) ->
    case (Name =:= "base") of
        true -> [0, nil];
        false -> case (Name =:= "thread-kind") of
            true -> [8, nil];
            false -> case (Name =:= "nursery-start") of
                true -> [16, nil];
                false -> case (Name =:= "nursery-end") of
                    true -> [24, nil];
                    false -> case (Name =:= "nursery-size") of
                        true -> [32, nil];
                        false -> case (Name =:= "old-start") of
                            true -> [40, nil];
                            false -> case (Name =:= "old-end") of
                                true -> [48, nil];
                                false -> case (Name =:= "old-bump") of
                                    true -> [56, nil];
                                    false -> case (Name =:= "old-alt-start") of
                                        true -> [64, nil];
                                        false -> case (Name =:= "old-alt-end") of
                                            true -> [72, nil];
                                            false -> case (Name =:= "semi-size") of
                                                true -> [80, nil];
                                                false -> case (Name =:= "is-major") of
                                                    true -> [96, nil];
                                                    false -> case (Name =:= "weak-sym-head") of
                                                        true -> [104, nil];
                                                        false -> case (Name =:= "weak-sym-dirty") of
                                                            true -> [112, nil];
                                                            false -> case (Name =:= "remset-buf") of
                                                                true -> [120, nil];
                                                                false -> case (Name =:= "remset-count") of
                                                                    true -> [128, nil];
                                                                    false -> case (Name =:= "remset-cap") of
                                                                        true -> [136, nil];
                                                                        false -> case (Name =:= "gc-minor-cnt") of
                                                                            true -> [144, nil];
                                                                            false -> case (Name =:= "gc-major-cnt") of
                                                                                true -> [152, nil];
                                                                                false -> case (Name =:= "gc-bytes-alloc") of
                                                                                    true -> [160, nil];
                                                                                    false -> case (Name =:= "gc-bytes-live") of
                                                                                        true -> [168, nil];
                                                                                        false -> case (Name =:= "extra-argc") of
                                                                                            true -> [200, nil];
                                                                                            false -> case (Name =:= "catch-top") of
                                                                                                true -> [208, nil];
                                                                                                false -> case (Name =:= "mv-count") of
                                                                                                    true -> [216, nil];
                                                                                                    false -> case (Name =:= "mv-marker") of
                                                                                                        true -> [224, nil];
                                                                                                        false -> case (Name =:= "mv-roots") of
                                                                                                            true -> [232, true];
                                                                                                            false -> case (Name =:= "non-main") of
                                                                                                                true -> [272, nil];
                                                                                                                false -> case (Name =:= "jit-roots") of
                                                                                                                    true -> [280, true];
                                                                                                                    false -> case (Name =:= "sandbox") of
                                                                                                                        true -> [320, nil];
                                                                                                                        false -> case (Name =:= "jit-chain") of
                                                                                                                            true -> [400, true];
                                                                                                                            false -> case (Name =:= "equal-depth") of
                                                                                                                                true -> [440, nil];
                                                                                                                                false -> case (Name =:= "fmt-depth") of
                                                                                                                                    true -> [448, nil];
                                                                                                                                    false -> case (Name =:= "caps-mask") of
                                                                                                                                        true -> [496, nil];
                                                                                                                                        false -> case (Name =:= "stack-limit") of
                                                                                                                                            true -> [504, nil];
                                                                                                                                            false -> case (Name =:= "extra-args") of
                                                                                                                                                true -> [512, true];
                                                                                                                                                false -> case (Name =:= "catch-records") of
                                                                                                                                                    true -> [8704, nil];
                                                                                                                                                    false -> case (Name =:= "arena-stack") of
                                                                                                                                                        true -> [63424, nil];
                                                                                                                                                        false -> case (Name =:= "sb-stack-limit") of
                                                                                                                                                            true -> [65472, nil];
                                                                                                                                                            false -> case (Name =:= "root-stash") of
                                                                                                                                                                true -> [65480, true];
                                                                                                                                                                false -> case (Name =:= "arena-base") of
                                                                                                                                                                    true -> [65488, nil];
                                                                                                                                                                    false -> case (Name =:= "arena-depth") of
                                                                                                                                                                        true -> [65496, nil];
                                                                                                                                                                        false -> case (Name =:= "errbuf") of
                                                                                                                                                                            true -> [65536, nil];
                                                                                                                                                                            false -> case (Name =:= "efw") of
                                                                                                                                                                                true -> [66560, nil];
                                                                                                                                                                                false -> case (Name =:= "ffi-saved-hp") of
                                                                                                                                                                                    true -> [70016, nil];
                                                                                                                                                                                    false -> case (Name =:= "ffi-saved-hl") of
                                                                                                                                                                                        true -> [70024, nil];
                                                                                                                                                                                        false -> case (Name =:= "ffi-host-gs") of
                                                                                                                                                                                            true -> [70032, nil];
                                                                                                                                                                                            false -> case (Name =:= "ffi-depth") of
                                                                                                                                                                                                true -> [70040, nil];
                                                                                                                                                                                                false -> case (Name =:= "ffi-last-err") of
                                                                                                                                                                                                    true -> [70048, nil];
                                                                                                                                                                                                    false -> case (Name =:= "ffi-saved-fp") of
                                                                                                                                                                                                        true -> [70056, nil];
                                                                                                                                                                                                        false -> case (Name =:= "ffi-cleanup-top") of
                                                                                                                                                                                                            true -> [70064, nil];
                                                                                                                                                                                                            false -> case (Name =:= "ffi-tramp-prev") of
                                                                                                                                                                                                                true -> [70072, nil];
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
    end.

%% Returns the qword array capacity of a named TC slot for bounds-checking indexed l.tc.load/l.tc.store.
% -spec xaire_tc_slot_qwords(string()) -> integer().
xaire_tc_slot_qwords(Name) ->
    case (Name =:= "mv-roots") of
        true -> 4;
        false -> case (Name =:= "extra-args") of
            true -> 1024;
            false -> case (Name =:= "jit-roots") of
                true -> 2;
                false -> case (Name =:= "sandbox") of
                    true -> 10;
                    false -> case (Name =:= "catch-records") of
                        true -> 6836;
                        false -> case (Name =:= "arena-stack") of
                            true -> 256;
                            false -> case (Name =:= "errbuf") of
                                true -> 128;
                                false -> case (Name =:= "efw") of
                                    true -> 8;
                                    false -> case (not al_null(xaire_tc_slot_info(Name))) of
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
    end.

%% Computes the 3-bit Alien runtime tag (0..7, or -1 for raw values) of a dereferenced value for (tag N) fact checks.
% -spec xaire_val_tag(any(), xaae_gen_set(), xaae_mem_map()) -> any().
xaire_val_tag(V, DeadGens, Mem) ->
    {values, Ok, Dv} = xaire_deref(V, DeadGens),
    case (Ok =:= nil orelse Ok =:= []) of
        true -> {values, nil, Dv};
        false ->
            {values, true, case al_truthy(xaire_raw_p(Dv)) of
    true -> -1;
    false -> case al_truthy(xaire_tag_head_p(Dv, 'xaire-href')) of
        true -> al_nth(2, Dv);
        false -> case al_truthy(xaire_fixnum_p(Dv)) of
            true -> 0;
            false -> case is_number(Dv) of
                true -> 6;
                false -> case (Dv =:= nil orelse Dv =:= []) of
                    true -> 7;
                    false -> case is_list(Dv) of
                        true -> 2;
                        false -> case is_atom(Dv) of
                            true -> 3;
                            false -> case al_truthy(xaire_tag_head_p(Dv, 'xaire-clo')) of
                                true -> 4;
                                false -> case al_truthy(xaire_tag_head_p(Dv, 'xaire-fut')) of
                                    true -> 5;
                                    false -> case al_truthy(xaire_tag_head_p(Dv, 'xaire-struct')) of
                                        true -> 5;
                                        false -> case al_truthy(xaire_tag_head_p(Dv, 'xaire-hamt-fallback')) of
                                            true -> 5;
                                            false -> case (is_list(Dv) andalso Dv =/= []) of
                                                true -> 1;
                                                false -> case ((is_tuple(Dv) andalso element(1, Dv) =:= al_vec) orelse
                                                    is_map(Dv) orelse
                                                    is_float(Dv) orelse
                                                    (is_tuple(Dv) andalso element(1, Dv) =:= al_vec) orelse
                                                    (is_tuple(Dv) andalso element(1, Dv) =:= al_vec) orelse
                                                    (is_tuple(Dv) andalso element(1, Dv) =:= al_vec) orelse
                                                    (is_tuple(Dv) andalso element(1, Dv) =:= al_vec) orelse
                                                    (is_tuple(Dv) andalso element(1, Dv) =:= al_vec) orelse
                                                    al_truthy(slicep(Dv)) orelse
                                                    al_truthy(strbufp(Dv)) orelse
                                                    is_pid(Dv) orelse
                                                    (is_tuple(Dv) andalso element(1, Dv) =:= al_future)) of
                                                    true -> 5;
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
end}
    end.

%% Reads the masked object-kind subtag (bits 3..7) from an AIR-L heap object's header word at its base address.
% -spec xaire_href_hdr_kind(any(), xaae_mem_map()) -> any().
xaire_href_hdr_kind(Addr, Mem) ->
    W = maps:get(Addr, Mem, nil),
    case (W =:= nil orelse W =:= []) of
        true -> nil;
        false -> case al_truthy(xaire_tag_head_p(W, wraw)) of
            true -> (al_mod(al_nth(1, W), 256) band 248);
            false -> case is_number(W) of
                true -> (al_mod(W, 256) band 248);
                false -> nil
            end
        end
    end.

%% Recognizes special guard categories (fix, nil, number, list) alongside heap-header kinds.
% -spec xaire_guard_kind_p(any()) -> boolean().
xaire_guard_kind_p(K) ->
    (is_list(K) andalso
        ((not al_null(xaire_kind_info(K))) orelse
            (K =:= "fix") orelse
            (K =:= "nil") orelse
            (K =:= "number") orelse
            (K =:= "list"))).

%% Checks whether a dereferenced value or heap href matches an AIR kind name (fix, nil, number, list, pair, vec, etc.).
% -spec xaire_val_is_kind_p(any(), string(), xaae_gen_set(), xaae_mem_map()) -> any().
xaire_val_is_kind_p(V, Kname, DeadGens, Mem) ->
    {values, Ok, Dv} = xaire_deref(V, DeadGens),
    case (Ok =:= nil orelse Ok =:= []) of
        true -> {values, nil, Dv};
        false -> case (Kname =:= "fix") of
            true -> {values, true, xaire_fixnum_p(Dv)};
            false -> case (Kname =:= "nil") of
                true -> {values, true, (Dv =:= nil orelse Dv =:= [])};
                false -> case (Kname =:= "number") of
                    true -> {values, true, case al_truthy(xaire_tag_head_p(Dv, 'xaire-href')) of
    true -> Tg = al_nth(2, Dv),
    Hk = xaire_href_hdr_kind(al_nth(1, Dv), Mem),
    ((Tg == 6) orelse ((Tg == 5) andalso is_number(Hk) andalso (Hk == 216)));
    false -> (is_number(Dv) orelse is_float(Dv))
end};
                    false -> case (Kname =:= "list") of
                        true -> {values, true, case al_truthy(xaire_tag_head_p(Dv, 'xaire-href')) of
    true -> (al_nth(2, Dv) == 1);
    false -> ((Dv =:= nil orelse Dv =:= []) orelse
        ((is_list(Dv) andalso Dv =/= []) andalso
            (not al_truthy(xaire_raw_p(Dv))) andalso
            (not al_truthy(xaire_special_val_p(Dv)))))
end};
                        false -> case al_truthy(xaire_tag_head_p(Dv, 'xaire-href')) of
                            true -> Ki = xaire_kind_info(Kname),
                            Addr = al_nth(1, Dv),
                            Tg_1 = al_nth(2, Dv),
                            Hk_1 = xaire_href_hdr_kind(Addr, Mem),
                            {values, true, case (Kname =:= "vec") of
    true ->
        ((Tg_1 == 5) andalso
            is_number(Hk_1) andalso
            ((Hk_1 == 104) orelse (Hk_1 == 120) orelse (Hk_1 == 152)));
    false ->
        ((not (Ki =:= nil orelse Ki =:= [])) andalso
            (Tg_1 == al_nth(1, Ki)) andalso
            is_number(Hk_1) andalso
            (Hk_1 == al_nth(0, Ki)))
end};
                            false -> {values, true, case al_truthy(xaire_raw_p(Dv)) of
    true -> nil;
    false -> case (Kname =:= "pair") of
        true -> ((is_list(Dv) andalso Dv =/= []) andalso (not al_truthy(xaire_special_val_p(Dv))));
        false -> case (Kname =:= "string") of
            true -> is_list(Dv);
            false -> case (Kname =:= "symbol") of
                true -> ((not (Dv =:= nil orelse Dv =:= [])) andalso is_atom(Dv));
                false -> case (Kname =:= "closure") of
                    true -> xaire_tag_head_p(Dv, 'xaire-clo');
                    false -> case (Kname =:= "bigint") of
                        true -> (is_number(Dv) andalso (not al_truthy(xaire_fixnum_p(Dv))));
                        false -> case (Kname =:= "f64-vec") of
                            true -> (is_tuple(Dv) andalso element(1, Dv) =:= al_vec);
                            false -> case (Kname =:= "pid") of
                                true -> is_pid(Dv);
                                false -> case (Kname =:= "f32-vec") of
                                    true -> (is_tuple(Dv) andalso element(1, Dv) =:= al_vec);
                                    false -> case (Kname =:= "vec") of
                                        true -> case (is_tuple(Dv) andalso element(1, Dv) =:= al_vec) of
                                            AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                            _ ->
                                                case al_truthy(xaire_tag_head_p(Dv, 'xaire-struct')) of
                                                    true ->
                                                        ((al_nth(1, Dv) =:= "vec") orelse
                                                            (al_nth(1, Dv) =:= "raw-f64-struct") orelse
                                                            (al_nth(1, Dv) =:= "raw-i64-struct"));
                                                    false -> nil
                                                end
                                        end;
                                        false -> case (Kname =:= "raw-f64-struct") of
                                            true -> case al_truthy(xaire_tag_head_p(Dv, 'xaire-struct')) of
                                                true ->
                                                    (al_nth(1, Dv) =:= "raw-f64-struct");
                                                false -> nil
                                            end;
                                            false -> case (Kname =:= "i64-vec") of
                                                true -> (is_tuple(Dv) andalso element(1, Dv) =:= al_vec);
                                                false -> case (Kname =:= "raw-i64-struct") of
                                                    true -> case al_truthy(xaire_tag_head_p(Dv, 'xaire-struct')) of
                                                        true ->
                                                            (al_nth(1, Dv) =:= "raw-i64-struct");
                                                        false -> nil
                                                    end;
                                                    false -> case (Kname =:= "map") of
                                                        true -> is_map(Dv);
                                                        false -> case (Kname =:= "future") of
                                                            true -> case (is_tuple(Dv) andalso element(1, Dv) =:= al_future) of
                                                                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                                                _ ->
                                                                    xaire_tag_head_p(Dv, 'xaire-fut')
                                                            end;
                                                            false -> case (Kname =:= "i32-vec") of
                                                                true -> (is_tuple(Dv) andalso element(1, Dv) =:= al_vec);
                                                                false -> case (Kname =:= "slice") of
                                                                    true -> slicep(Dv);
                                                                    false -> case (Kname =:= "strbuf") of
                                                                        true -> strbufp(Dv);
                                                                        false -> case (Kname =:= "f64") of
                                                                            true -> is_float(Dv);
                                                                            false -> case (Kname =:= "u8-vec") of
                                                                                true -> (is_tuple(Dv) andalso element(1, Dv) =:= al_vec);
                                                                                false -> case (Kname =:= "cell") of
                                                                                    true -> case al_truthy(xaire_tag_head_p(Dv, 'xaire-struct')) of
                                                                                        true ->
                                                                                            (al_nth(1, Dv) =:= "cell");
                                                                                        false -> nil
                                                                                    end;
                                                                                    false -> case (Kname =:= "hnode") of
                                                                                        true -> case al_truthy(xaire_tag_head_p(Dv, 'xaire-struct')) of
                                                                                            true ->
                                                                                                (al_nth(1, Dv) =:= "hnode");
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
                    end
                end
            end
        end
    end
end}
                        end
                    end
                end
            end
        end
    end.

%% Computes logical length of a collection, string, struct, href, or list for dynamic (len-of ...) fact verification.
% -spec xaire_val_len(any(), xaae_gen_set(), xaae_mem_map()) -> any().
xaire_val_len(V, DeadGens, Mem) ->
    {values, Ok, Dv} = xaire_deref(V, DeadGens),
    case (Ok =:= nil orelse Ok =:= []) of
        true -> {values, nil, Dv};
        false -> case (is_tuple(Dv) andalso element(1, Dv) =:= al_vec) of
            true -> {values, true, al_len(Dv)};
            false -> case is_list(Dv) of
                true -> {values, true, al_len(Dv)};
                false -> case is_map(Dv) of
                    true -> {values, true, xaire_map_count(Dv)};
                    false -> case (is_tuple(Dv) andalso element(1, Dv) =:= al_vec) of
                        true -> {values, true, al_len(Dv)};
                        false -> case (is_tuple(Dv) andalso element(1, Dv) =:= al_vec) of
                            true -> {values, true, al_len(Dv)};
                            false -> case (is_tuple(Dv) andalso element(1, Dv) =:= al_vec) of
                                true -> {values, true, al_len(Dv)};
                                false -> case (is_tuple(Dv) andalso element(1, Dv) =:= al_vec) of
                                    true -> {values, true, al_len(Dv)};
                                    false -> case (is_tuple(Dv) andalso element(1, Dv) =:= al_vec) of
                                        true -> {values, true, al_len(Dv)};
                                        false -> case al_truthy(slicep(Dv)) of
                                            true -> {values, true, al_len(Dv)};
                                            false -> case al_truthy(xaire_tag_head_p(Dv, 'xaire-struct')) of
                                                true -> {values, true, xaire_list_len(al_nth(2, Dv))};
                                                false -> case (al_truthy(xaire_tag_head_p(Dv, 'xaire-href')) andalso (not (Mem =:= nil orelse Mem =:= []))) of
                                                    true -> Addr = al_nth(1, Dv),
                                                    Htag = al_nth(2, Dv),
                                                    case (Htag == 1) of
                                                        true -> {values, Okl, Rlen} = xaire_rt_list_length(Dv, DeadGens, Mem, 0),
                                                        case (Okl =:= nil orelse Okl =:= []) of
                                                            true -> {values, nil, Rlen};
                                                            false -> {values, true, al_car(Rlen)}
                                                        end;
                                                        false -> case (Htag == 5) of
                                                            true -> Hk = xaire_href_hdr_kind(Addr, Mem),
                                                            case ((Hk =:= 104) orelse
                                                                (Hk =:= 168) orelse
                                                                (Hk =:= 56) orelse
                                                                (Hk =:= 88) orelse
                                                                (Hk =:= 136) orelse
                                                                (Hk =:= 184) orelse
                                                                (Hk =:= 248)) of
                                                                true -> {values, true, xaire_unwrap_int(xaire_mem_load(Mem, (Addr + 8), "i64"))};
                                                                false -> case ((Hk =:= 120) orelse (Hk =:= 152)) of
                                                                    true -> {values, true, al_div((xaire_href_totb(Addr, Mem) - 8), 8)};
                                                                    false -> case (Hk =:= 200) of
                                                                        true -> {values, true, xaire_unwrap_int(xaire_mem_load(Mem, (Addr + 24), "i64"))};
                                                                        false -> {values, true, nil}
                                                                    end
                                                                end
                                                            end;
                                                            false -> {values, true, nil}
                                                        end
                                                    end;
                                                    false -> case ((is_list(Dv) andalso Dv =/= []) andalso
                                                        (not al_truthy(xaire_raw_p(Dv))) andalso
                                                        (not al_truthy(xaire_special_val_p(Dv)))) of
                                                        true -> xaire_list_len_deref(Dv, DeadGens, 0);
                                                        false -> case (Dv =:= nil orelse Dv =:= []) of
                                                            true -> {values, true, 0};
                                                            false -> {values, true, nil}
                                                        end
                                                    end
                                                end
                                            end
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

%% Dynamically verifies a single AIR §4.2 fact (fix, nonzero, kind, tag, range, len-of) under --check-facts.
% -spec xaire_check_fact(any(), any(), xaae_env_map(), xaae_gen_set(), xaae_mem_map(), string()) -> any().
xaire_check_fact(V, Fact, Env, DeadGens, Mem, Ctx) ->
    {values, Ok0, Dv} = xaire_deref(V, DeadGens),
    case (Ok0 =:= nil orelse Ok0 =:= []) of
        true -> {values, nil, Dv};
        false -> case is_list(Fact) of
            true -> case (Fact =:= "fix") of
                true -> case al_truthy(xaire_fixnum_p(Dv)) of
                    true -> {values, true, nil};
                    false -> {values, nil, ['fact-fail', (Ctx ++ ": expected fix, got " ++ xaire_format_val(V))]}
                end;
                false -> case (Fact =:= "nonzero") of
                    true -> Nv = xaire_unwrap_strict_int(Dv),
                    Fv = xaire_unwrap_f64(Dv),
                    case is_number(Nv) of
                        true -> case (not (Nv == 0)) of
                            true -> {values, true, nil};
                            false -> {values, nil, ['fact-fail', (Ctx ++ ": expected nonzero, got 0")]}
                        end;
                        false -> case is_float(Fv) of
                            true -> case (not (Fv == 0.0)) of
                                true -> {values, true, nil};
                                false -> {values, nil, ['fact-fail', (Ctx ++ ": expected nonzero f64, got 0.0")]}
                            end;
                            false -> {values, nil, ['fact-fail', (Ctx ++ ": nonzero on non-numeric " ++ xaire_format_val(V))]}
                        end
                    end;
                    false -> {values, true, nil}
                end
            end;
            false -> case (is_list(Fact) andalso Fact =/= []) of
                true -> Hd = al_car(Fact),
                case (Hd =:= "kind") of
                    true -> K = al_nth(1, Fact),
                    {values, Ok, Res} = xaire_val_is_kind_p(Dv, K, DeadGens, Mem),
                    case (Ok =:= nil orelse Ok =:= []) of
                        true -> {values, nil, Res};
                        false -> case al_truthy(Res) of
                            true -> {values, true, nil};
                            false -> {values, nil, ['fact-fail', (Ctx ++ ": expected (kind " ++ (K ++ ("), got " ++ xaire_format_val(V))))]}
                        end
                    end;
                    false -> case (Hd =:= "tag") of
                        true -> Tg = al_nth(1, Fact),
                        {values, Ok_1, Actual} = xaire_val_tag(Dv, DeadGens, Mem),
                        case (Ok_1 =:= nil orelse Ok_1 =:= []) of
                            true -> {values, nil, Actual};
                            false -> case (Actual == Tg) of
                                true -> {values, true, nil};
                                false -> {values, nil, ['fact-fail', (Ctx ++ ": expected (tag " ++ (al_str(Tg) ++ ("), got tag " ++ al_str(Actual))))]}
                            end
                        end;
                        false -> case (Hd =:= "range") of
                            true -> Lo = al_nth(1, Fact),
                            Hi = al_nth(2, Fact),
                            Nv_1 = xaire_unwrap_strict_int(Dv),
                            case (is_number(Nv_1) andalso (Nv_1 >= Lo) andalso (Nv_1 =< Hi)) of
                                true -> {values, true, nil};
                                false ->
                                    {values, nil, [
    'fact-fail',
    (Ctx ++ ": expected (range " ++ (al_str(Lo) ++ (" " ++ (al_str(Hi) ++ ("), got " ++ xaire_format_val(V))))))
]}
                            end;
                            false -> case (Hd =:= "len-of") of
                                true -> Tname = al_nth(1, Fact),
                                Nv_2 = xaire_unwrap_strict_int(Dv),
                                Th = maps:is_key(Tname, Env),
                                case (not al_truthy(Th)) of
                                    true -> {values, nil, ['fact-fail', (Ctx ++ ": len-of target not in scope: " ++ Tname)]};
                                    false ->
                                        {values, Ok_2, Tlen} = xaire_val_len(maps:get(Tname, Env, nil), DeadGens, Mem),
                                        case (Ok_2 =:= nil orelse Ok_2 =:= []) of
                                            true -> {values, nil, Tlen};
                                            false -> case (is_number(Nv_2) andalso is_number(Tlen) andalso (Nv_2 == Tlen)) of
                                                true -> {values, true, nil};
                                                false -> {values, nil, [
    'fact-fail',
    (Ctx ++ ": expected (len-of " ++ (Tname ++ (")=" ++ (al_str(Tlen) ++ (", got " ++ xaire_format_val(V))))))
]}
                                            end
                                        end
                                end;
                                false -> {values, true, nil}
                            end
                        end
                    end
                end;
                false -> {values, true, nil}
            end
        end
    end.

%% Checks a list of AIR facts against a value, halting on the first fact-fail or dead-arena trap.
% -spec xaire_check_facts_list(any(), xaae_any_list(), xaae_env_map(), xaae_gen_set(), xaae_mem_map(), string()) -> any().
xaire_check_facts_list(V, Facts, Env, DeadGens, Mem, Ctx) ->
    case (Facts =:= nil orelse Facts =:= []) of
        true -> {values, true, nil};
        false ->
            {values, Ok, Err} = xaire_check_fact(V, al_car(Facts), Env, DeadGens, Mem, Ctx),
            case (Ok =:= nil orelse Ok =:= []) of
                true -> {values, nil, Err};
                false -> xaire_check_facts_list(V, al_cdr(Facts), Env, DeadGens, Mem, Ctx)
            end
    end.

%% Initial virtual heap bump pointer (0x10000000) above the raw data segment.
% -spec xaire_hp_init() -> integer().
xaire_hp_init() ->
    268435456.

%% Initializes the simulated Thread Context map with nursery bounds, caps-mask, and virtual stack pointer.
% -spec xaire_tc_init() -> xaae_mem_map().
xaire_tc_init() ->
    Tc = #{},
    Tc_1 = al_put(Tc, 0, 0),
    Tc_2 = al_put(Tc_1, 16, 268435456),
    Tc_3 = al_put(Tc_2, 24, 268500992),
    Tc_4 = al_put(Tc_3, 32, 65536),
    Tc_5 = al_put(Tc_4, 200, 0),
    Tc_6 = al_put(Tc_5, 208, 0),
    Tc_7 = al_put(Tc_6, 216, 0),
    Tc_8 = al_put(Tc_7, 496, 1023),
    Tc_9 = al_put(Tc_8, 65496, 0),
    Tc_10 = al_put(Tc_9, -1, 268500992),
    Tc_11 = al_put(Tc_10, -2, 536870912),
    Tc_11.

%% Encodes a runtime value into its 64-bit tagged Alien machine word representation (nil=7, t=19, fixnum<<3, href|tag).
xaire_val_to_word64(V) ->
    case al_truthy(xaire_tag_head_p(V, 'xaire-href')) of
        true -> xaire_uwrap((al_nth(1, V) + al_nth(2, V)), 64);
        false -> case al_truthy(xaire_tag_head_p(V, 'xaire-ptr')) of
            true -> al_nth(1, V);
            false -> case al_truthy(xaire_tag_head_p(V, 'xaire-i64')) of
                true -> xaire_uwrap(al_nth(1, V), 64);
                false -> case al_truthy(xaire_tag_head_p(V, 'xaire-f64')) of
                    true -> xaire_f64_to_bits(al_nth(1, V));
                    false -> case al_truthy(xaire_tag_head_p(V, 'xaire-b1')) of
                        true -> case al_truthy(al_nth(1, V)) of
                            true -> 1;
                            false -> 0
                        end;
                        false -> case (V =:= nil orelse V =:= []) of
                            true -> 7;
                            false -> case (V =:= true) of
                                true -> 19;
                                false -> case al_truthy(xaire_fixnum_p(V)) of
                                    true -> xaire_uwrap((V * 8), 64);
                                    false -> case is_float(V) of
                                        true -> xaire_f64_to_bits(V);
                                        false -> 0
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Decodes a 64-bit tagged Alien machine word back into nil, t, a signed fixnum, or a tagged heap href.
xaire_word64_to_val(U64) ->
    Tg = al_mod(U64, 8),
    case (U64 == 7) of
        true -> nil;
        false -> case (U64 == 19) of
            true -> true;
            false -> case (Tg == 0) of
                true -> al_div(xaire_i64_wrap(U64), 8);
                false -> xaire_mk_href((U64 - Tg), Tg)
            end
        end
    end.

%% Decode as a signed word, then arithmetically shift past the three tag bits.
%% This also discards nonzero tag bits on inputs that were not already aligned.
xaire_fix_word_to_val(W) ->
    N = xaire_i64_wrap(W),
    case al_truthy(xaire_fixnum_p(N)) of
        true -> (N bsr 3);
        false -> al_div(N, 8)
    end.

%% Extracts a 64-bit unsigned integer from a virtual-memory word cell (wraw, wval, or bare int).
xaire_word_as_u64(W) ->
    case (W =:= nil orelse W =:= []) of
        true -> 0;
        false -> case al_truthy(xaire_tag_head_p(W, wraw)) of
            true -> al_nth(1, W);
            false -> case al_truthy(xaire_tag_head_p(W, wval)) of
                true -> xaire_val_to_word64(al_nth(1, W));
                false -> case is_number(W) of
                    true -> xaire_uwrap(W, 64);
                    false -> 0
                end
            end
        end
    end.

%% Extracts a boxed runtime value from a virtual-memory word cell, preserving host objects stored as wval.
xaire_word_as_val(W) ->
    case (W =:= nil orelse W =:= []) of
        true -> nil;
        false -> case al_truthy(xaire_tag_head_p(W, wval)) of
            true -> al_nth(1, W);
            false -> case al_truthy(xaire_tag_head_p(W, wraw)) of
                true -> xaire_word64_to_val(al_nth(1, W));
                false -> case is_number(W) of
                    true -> xaire_word64_to_val(xaire_uwrap(W, 64));
                    false -> W
                end
            end
        end
    end.

%% Reads a single byte from an arbitrary byte address inside the 8-byte-aligned word memory map.
% -spec xaire_read_byte(xaae_mem_map(), any()) -> integer().
xaire_read_byte(Mem, Addr) ->
    Off = al_mod(Addr, 8),
    Waddr = (Addr - Off),
    U = xaire_word_as_u64(maps:get(Waddr, Mem, nil)),
    al_mod(al_div(U, xaire_pow2((Off * 8))), 256).

%% Updates a single byte inside an 8-byte word cell, converting the touched word into raw wraw bits.
% -spec xaire_write_byte(xaae_mem_map(), any(), any()) -> xaae_mem_map().
xaire_write_byte(Mem, Addr, B) ->
    Off = al_mod(Addr, 8),
    Waddr = (Addr - Off),
    U = xaire_word_as_u64(maps:get(Waddr, Mem, nil)),
    Sh = xaire_pow2((Off * 8)),
    Oldb = al_mod(al_div(U, Sh), 256),
    Nu = ((U - (Oldb * Sh)) + (al_mod(B, 256) * Sh)),
    al_put(Mem, Waddr, [wraw, Nu]).

%% Tail-recursively reads n little-endian bytes from virtual memory into an unsigned integer.
% -spec xaire_read_bytes_le_loop(xaae_mem_map(), any(), integer(), integer(), any()) -> any().
xaire_read_bytes_le_loop(Mem, Addr, I, N, Acc) ->
    case (I >= N) of
        true -> Acc;
        false ->
            B = xaire_read_byte(Mem, (Addr + I)),
            xaire_read_bytes_le_loop(Mem, Addr, al_wrap((I + 1)), N, (Acc + (B * xaire_pow2((I * 8)))))
    end.

%% Tail-recursively writes the low n little-endian bytes of an unsigned integer into virtual memory.
% -spec xaire_write_bytes_le_loop(xaae_mem_map(), any(), any(), integer(), integer()) -> xaae_mem_map().
xaire_write_bytes_le_loop(Mem, Addr, U, I, N) ->
    case (I >= N) of
        true -> Mem;
        false ->
            xaire_write_bytes_le_loop(
                xaire_write_byte(Mem, (Addr + I), al_mod(U, 256)),
                Addr,
                al_div(U, 256),
                al_wrap((I + 1)),
                N
            )
    end.

%% Loads a typed AIR value (val, ptr, f64, f32, b1, i64..i8) from virtual memory, preserving wval on aligned val loads.
% -spec xaire_mem_load(xaae_mem_map(), any(), any()) -> any().
xaire_mem_load(Mem, Addr, Ty) ->
    case ((Ty =:= "val") andalso (al_mod(Addr, 8) == 0)) of
        true -> xaire_word_as_val(maps:get(Addr, Mem, nil));
        false -> case (Ty =:= "val") of
            true -> xaire_word64_to_val(xaire_read_bytes_le_loop(Mem, Addr, 0, 8, 0));
            false -> case (Ty =:= "ptr") of
                true -> U = case (al_mod(Addr, 8) == 0) of
                    true -> xaire_word_as_u64(maps:get(Addr, Mem, nil));
                    false -> xaire_read_bytes_le_loop(Mem, Addr, 0, 8, 0)
                end,
                xaire_mk_ptr(U);
                false -> case (Ty =:= "f64") of
                    true -> U_1 = case (al_mod(Addr, 8) == 0) of
                        true -> xaire_word_as_u64(maps:get(Addr, Mem, nil));
                        false -> xaire_read_bytes_le_loop(Mem, Addr, 0, 8, 0)
                    end,
                    xaire_mk_f64(xaire_bits_to_f64(U_1));
                    false -> case (Ty =:= "f32") of
                        true -> U_2 = xaire_read_bytes_le_loop(Mem, Addr, 0, 4, 0),
                        xaire_mk_f64(xaire_bits32_to_f64(U_2));
                        false -> case (Ty =:= "b1") of
                            true -> B = xaire_read_byte(Mem, Addr),
                            xaire_mk_b1((not (B == 0)));
                            false -> case (Ty =:= "i64") of
                                true -> U_3 = case (al_mod(Addr, 8) == 0) of
                                    true -> xaire_word_as_u64(maps:get(Addr, Mem, nil));
                                    false -> xaire_read_bytes_le_loop(Mem, Addr, 0, 8, 0)
                                end,
                                xaire_mk_i64(U_3);
                                false -> case ((Ty =:= "i32") orelse (Ty =:= "i16") orelse (Ty =:= "i8")) of
                                    true -> W = xaire_type_bits(Ty),
                                    Nb = al_div(W, 8),
                                    U_4 = xaire_read_bytes_le_loop(Mem, Addr, 0, Nb, 0),
                                    xaire_mk_int_typed(U_4, Ty);
                                    false -> xaire_mk_i64(xaire_read_bytes_le_loop(Mem, Addr, 0, 8, 0))
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Stores a typed AIR value into virtual memory, using wval for aligned val stores and little-endian bytes otherwise.
% -spec xaire_mem_store(xaae_mem_map(), any(), any(), any()) -> xaae_mem_map().
xaire_mem_store(Mem, Addr, Ty, V) ->
    case ((Ty =:= "val") andalso (al_mod(Addr, 8) == 0)) of
        true -> al_put(Mem, Addr, [wval, V]);
        false -> case (Ty =:= "val") of
            true -> xaire_write_bytes_le_loop(Mem, Addr, xaire_val_to_word64(V), 0, 8);
            false -> case (Ty =:= "ptr") of
                true -> U = xaire_uwrap(xaire_unwrap_int(V), 64),
                case (al_mod(Addr, 8) == 0) of
                    true -> al_put(Mem, Addr, [wraw, U]);
                    false -> xaire_write_bytes_le_loop(Mem, Addr, U, 0, 8)
                end;
                false -> case (Ty =:= "f64") of
                    true -> U_1 = xaire_f64_to_bits(xaire_unwrap_f64(V)),
                    case (al_mod(Addr, 8) == 0) of
                        true -> al_put(Mem, Addr, [wraw, U_1]);
                        false -> xaire_write_bytes_le_loop(Mem, Addr, U_1, 0, 8)
                    end;
                    false -> case (Ty =:= "f32") of
                        true -> U_2 = xaire_f64_to_bits32(xaire_unwrap_f64(V)),
                        xaire_write_bytes_le_loop(Mem, Addr, U_2, 0, 4);
                        false -> case (Ty =:= "b1") of
                            true -> xaire_write_byte(
                                Mem,
                                Addr,
                                case al_truthy(xaire_b1_true_p(V)) of
                                    true -> 1;
                                    false -> 0
                                end
                            );
                            false -> case (Ty =:= "i64") of
                                true -> U_3 = xaire_uwrap(xaire_unwrap_int(V), 64),
                                case (al_mod(Addr, 8) == 0) of
                                    true -> al_put(Mem, Addr, [wraw, U_3]);
                                    false -> xaire_write_bytes_le_loop(Mem, Addr, U_3, 0, 8)
                                end;
                                false -> case ((Ty =:= "i32") orelse (Ty =:= "i16") orelse (Ty =:= "i8")) of
                                    true -> W = xaire_type_bits(Ty),
                                    Nb = al_div(W, 8),
                                    U_4 = xaire_uwrap(xaire_unwrap_int(V), W),
                                    xaire_write_bytes_le_loop(Mem, Addr, U_4, 0, Nb);
                                    false -> xaire_write_bytes_le_loop(Mem, Addr, xaire_uwrap(xaire_unwrap_int(V), 64), 0, 8)
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Validates that the stored value matches the float or integer/pointer memory type before calling xaire-mem-store.
% -spec xaire_mem_store_safe(xaae_mem_map(), any(), any(), any(), string()) -> any().
xaire_mem_store_safe(Mem, Addr, Ty, V, Op) ->
    case ((Ty =:= "f64") orelse (Ty =:= "f32")) of
        true -> Fv = xaire_unwrap_f64(V),
        case is_float(Fv) of
            true -> {values, true, xaire_mem_store(Mem, Addr, Ty, V)};
            false -> {values, nil, [trap, "type", (Op ++ ": expected f64 for " ++ (Ty ++ " store"))]}
        end;
        false -> case ((Ty =:= "ptr") orelse
            (Ty =:= "i64") orelse
            (Ty =:= "i32") orelse
            (Ty =:= "i16") orelse
            (Ty =:= "i8")) of
            true -> Iv = xaire_unwrap_int(V),
            case is_number(Iv) of
                true -> {values, true, xaire_mem_store(Mem, Addr, Ty, V)};
                false -> {values, nil, [trap, "type", (Op ++ ": expected int/ptr for " ++ (Ty ++ " store"))]}
            end;
            false -> {values, true, xaire_mem_store(Mem, Addr, Ty, V)}
        end
    end.

%% Checks whether the 8-byte word containing an address belongs to a dead arena generation, trapping on UAF.
% -spec xaire_check_addr_live(any(), xaae_gen_set(), xaae_int_map()) -> any().
xaire_check_addr_live(Addr, DeadGens, AllocGens) ->
    Aligned = (Addr - al_mod(Addr, 8)),
    Agen = maps:get(Aligned, AllocGens, nil),
    case (is_number(Agen) andalso maps:is_key(Agen, DeadGens)) of
        true -> {values, nil, [trap, "arena-use-after-free", ("access to dead arena address 0x" ++ xaire_to_hex(Addr))]};
        false -> {values, true, Addr}
    end.

%% Extracts an effective base address from a ptr, tag-folded href (base + tag), or int and verifies arena liveness.
% -spec xaire_base_addr(any(), xaae_gen_set(), xaae_int_map()) -> any().
xaire_base_addr(Base, DeadGens, AllocGens) ->
    {values, Ok, Dv} = xaire_deref(Base, DeadGens),
    case (Ok =:= nil orelse Ok =:= []) of
        true -> {values, nil, Dv};
        false ->
            Addr = case al_truthy(xaire_tag_head_p(Dv, 'xaire-ptr')) of
                true -> al_nth(1, Dv);
                false -> case al_truthy(xaire_tag_head_p(Dv, 'xaire-href')) of
                    true -> (al_nth(1, Dv) + al_nth(2, Dv));
                    false -> case is_number(Dv) of
                        true -> Dv;
                        false -> nil
                    end
                end
            end,
            case (Addr =:= nil orelse Addr =:= []) of
                true -> {values, nil, [trap, "type", ("expected ptr/val address, got " ++ xaire_format_val(Base))]};
                false -> xaire_check_addr_live(Addr, DeadGens, AllocGens)
            end
    end.

%% Forward word-granularity copy loop preserving wval boxed entries when src, dst, and length are 8-byte aligned.
% -spec xaire_memcpy_words_loop(xaae_mem_map(), any(), any(), any(), any()) -> xaae_mem_map().
xaire_memcpy_words_loop(Mem, Dst, Src, I, N) ->
    case (I >= N) of
        true -> Mem;
        false ->
            W = maps:get((Src + I), Mem, nil),
            Nm = case (W =:= nil orelse W =:= []) of
                true -> maps:remove((Dst + I), Mem);
                false -> al_put(Mem, (Dst + I), W)
            end,
            xaire_memcpy_words_loop(Nm, Dst, Src, (I + 8), N)
    end.

%% Zero-initializes 8-byte words across an allocated stack buffer for l.alloca.
% -spec xaire_zero_mem_loop(xaae_mem_map(), any(), integer(), integer()) -> xaae_mem_map().
xaire_zero_mem_loop(Mem, Base, Off, Limit) ->
    case (Off >= Limit) of
        true -> Mem;
        false -> xaire_zero_mem_loop(al_put(Mem, (Base + Off), [wraw, 0]), Base, (Off + 8), Limit)
    end.

%% Backward word-granularity copy loop preserving wval entries for overlapping aligned regions.
% -spec xaire_memcpy_words_rev_loop(xaae_mem_map(), any(), any(), any()) -> xaae_mem_map().
xaire_memcpy_words_rev_loop(Mem, Dst, Src, I) ->
    case (I < 0) of
        true -> Mem;
        false ->
            W = maps:get((Src + I), Mem, nil),
            Nm = case (W =:= nil orelse W =:= []) of
                true -> maps:remove((Dst + I), Mem);
                false -> al_put(Mem, (Dst + I), W)
            end,
            xaire_memcpy_words_rev_loop(Nm, Dst, Src, (I - 8))
    end.

%% Forward byte-by-byte memory copy loop for unaligned transfers.
% -spec xaire_memcpy_loop(xaae_mem_map(), any(), any(), any(), any()) -> xaae_mem_map().
xaire_memcpy_loop(Mem, Dst, Src, I, N) ->
    case (I >= N) of
        true -> Mem;
        false ->
            B = xaire_read_byte(Mem, (Src + I)),
            xaire_memcpy_loop(xaire_write_byte(Mem, (Dst + I), B), Dst, Src, (I + 1), N)
    end.

%% Backward byte-by-byte memory copy loop handling overlapping unaligned transfers safely.
% -spec xaire_memcpy_rev_loop(xaae_mem_map(), any(), any(), any()) -> xaae_mem_map().
xaire_memcpy_rev_loop(Mem, Dst, Src, I) ->
    case (I < 0) of
        true -> Mem;
        false ->
            B = xaire_read_byte(Mem, (Src + I)),
            xaire_memcpy_rev_loop(xaire_write_byte(Mem, (Dst + I), B), Dst, Src, (I - 1))
    end.

%% Copies n bytes in virtual memory, preserving wval objects on aligned copies and handling overlap safely.
% -spec xaire_memcpy(xaae_mem_map(), any(), any(), any()) -> xaae_mem_map().
xaire_memcpy(Mem, Dst, Src, N) ->
    case (N =< 0) of
        true -> Mem;
        false -> case ((al_mod(Dst, 8) == 0) andalso (al_mod(Src, 8) == 0) andalso (al_mod(N, 8) == 0)) of
            true -> case ((Dst > Src) andalso (Dst < (Src + N))) of
                true -> xaire_memcpy_words_rev_loop(Mem, Dst, Src, (N - 8));
                false -> xaire_memcpy_words_loop(Mem, Dst, Src, 0, N)
            end;
            false -> case ((Dst > Src) andalso (Dst < (Src + N))) of
                true -> xaire_memcpy_rev_loop(Mem, Dst, Src, (N - 1));
                false -> xaire_memcpy_loop(Mem, Dst, Src, 0, N)
            end
        end
    end.

%% Tail-recursive byte fill loop implementing AIR-L l.memset.
% -spec xaire_memset_loop(xaae_mem_map(), any(), any(), any(), any()) -> xaae_mem_map().
xaire_memset_loop(Mem, Dst, Bytev, I, N) ->
    case (I >= N) of
        true -> Mem;
        false -> xaire_memset_loop(xaire_write_byte(Mem, (Dst + I), Bytev), Dst, Bytev, (I + 1), N)
    end.

%% Wraps a successful parser result as (t . value).
% -spec xaire_ok(any()) -> xaae_parse_res().
xaire_ok(V) ->
    al_cons(true, V).

%% Wraps a parser failure diagnostic as (nil . message).
% -spec xaire_err(string()) -> xaae_parse_res().
xaire_err(Msg) ->
    al_cons(nil, Msg).

%% Tests whether a parser result pair represents an error.
% -spec xaire_err_p(xaae_parse_res()) -> boolean().
xaire_err_p(R) ->
    al_null(al_car(R)).

%% Tail-recursively maps an effect-polymorphic fallible parser function over a list, short-circuiting on the first error.
% !caps: !e
% -spec xaire_parse_map_loop(fun((A) -> xaae_parse_res()), list(A), xaae_any_list()) -> xaae_parse_res().
xaire_parse_map_loop(ParseFn, Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> xaire_ok(lists:reverse(Acc));
        false ->
            R = ParseFn(al_car(Xs)),
            case al_truthy(xaire_err_p(R)) of
                true -> R;
                false -> xaire_parse_map_loop(ParseFn, al_cdr(Xs), al_cons(al_cdr(R), Acc))
            end
    end.

%% Parses S-expressions non-trappingly via `try-parse-lisp` (skipping an optional `#!` shebang),
%% returning `(t . forms)` on success or `(nil . msg)` on syntax error.
% -spec xaire_safe_parse_lisp(string()) -> xaae_parse_res().
xaire_safe_parse_lisp(Src) ->
    R = al_try_parse_lisp(Src),
    case (al_at(R, 0) =:= ok) of
        true -> xaire_ok(al_at(R, 1));
        false -> xaire_err(al_at(R, 1))
    end.

%% Recognizes valid AIR scalar type names (val, i64/i32/i16/i8, f64/f32, ptr, b1).
% -spec xaire_scalar_type_p(any()) -> boolean().
xaire_scalar_type_p(Ty) ->
    ((Ty =:= "val") orelse
        (Ty =:= "i64") orelse
        (Ty =:= "i32") orelse
        (Ty =:= "i16") orelse
        (Ty =:= "i8") orelse
        (Ty =:= "f64") orelse
        (Ty =:= "f32") orelse
        (Ty =:= "ptr") orelse
        (Ty =:= "b1")).

%% Recognizes valid SIMD vector lane element types (i64..i8, f64, f32).
% -spec xaire_vec_elem_p(any()) -> boolean().
xaire_vec_elem_p(Ty) ->
    ((Ty =:= "i64") orelse
        (Ty =:= "i32") orelse
        (Ty =:= "i16") orelse
        (Ty =:= "i8") orelse
        (Ty =:= "f64") orelse
        (Ty =:= "f32")).

%% Parses an AIR scalar type name or SIMD vector type form `(v|vec ELEM LANES)`.
% -spec xaire_parse_type(any()) -> xaae_parse_res().
xaire_parse_type(Form) ->
    case is_atom(Form) of
        true -> S = symbol_to_string(Form),
        case al_truthy(xaire_scalar_type_p(S)) of
            true -> xaire_ok(S);
            false -> xaire_err(("invalid type " ++ S))
        end;
        false -> case is_list(Form) of
            true -> case al_truthy(xaire_scalar_type_p(Form)) of
                true -> xaire_ok(Form);
                false -> xaire_err(("invalid type " ++ Form))
            end;
            false -> case ((is_list(Form) andalso Form =/= []) andalso
                al_truthy(xaire_proper_list_p(Form)) andalso
                (xaire_list_len(Form) == 3)) of
                true -> Hd = xaire_ident_str(al_car(Form)),
                El = xaire_ident_str(al_nth(1, Form)),
                Lanes = al_nth(2, Form),
                case (((Hd =:= "v") orelse (Hd =:= "vec")) andalso
                    is_list(El) andalso
                    al_truthy(xaire_vec_elem_p(El)) andalso
                    is_number(Lanes) andalso
                    (Lanes >= 1) andalso
                    (Lanes =< 65536)) of
                    true -> xaire_ok([vec, El, Lanes]);
                    false -> xaire_err("invalid vector type")
                end;
                false -> xaire_err("invalid type form")
            end
        end
    end.

%% Recognizes valid bare symbolic AIR §4.2 fact names (fix, nonzero, immutable, unique, young, noescape).
% -spec xaire_fact_valid_str_p(any()) -> boolean().
xaire_fact_valid_str_p(S) ->
    ((S =:= "fix") orelse
        (S =:= "nonzero") orelse
        (S =:= "immutable") orelse
        (S =:= "unique") orelse
        (S =:= "young") orelse
        (S =:= "noescape")).

%% Parses a single AIR fact annotation: bare fact name or structured `(kind K)`, `(tag N)`, `(range LO HI)`, `(len-of V)`.
% -spec xaire_parse_fact(any()) -> xaae_parse_res().
xaire_parse_fact(Form) ->
    case is_atom(Form) of
        true -> S = symbol_to_string(Form),
        case al_truthy(xaire_fact_valid_str_p(S)) of
            true -> xaire_ok(S);
            false -> xaire_err(("invalid fact " ++ S))
        end;
        false -> case is_list(Form) of
            true -> case al_truthy(xaire_fact_valid_str_p(Form)) of
                true -> xaire_ok(Form);
                false -> xaire_err(("invalid fact " ++ Form))
            end;
            false -> case ((is_list(Form) andalso Form =/= []) andalso al_truthy(xaire_proper_list_p(Form))) of
                true -> Hd = xaire_ident_str(al_car(Form)),
                N = xaire_list_len(Form),
                case ((Hd =:= "kind") andalso (N == 2)) of
                    true -> K = xaire_ident_str(al_nth(1, Form)),
                    case (is_list(K) andalso (not al_null(xaire_kind_info(K)))) of
                        true -> xaire_ok(["kind", K]);
                        false -> xaire_err("invalid kind in fact")
                    end;
                    false -> case ((Hd =:= "tag") andalso (N == 2)) of
                        true -> Tg = al_nth(1, Form),
                        case (is_number(Tg) andalso (Tg >= 0) andalso (Tg =< 7)) of
                            true -> xaire_ok(["tag", Tg]);
                            false -> xaire_err("invalid tag in fact")
                        end;
                        false -> case ((Hd =:= "range") andalso (N == 3)) of
                            true -> Lo = al_nth(1, Form),
                            Hi = al_nth(2, Form),
                            case (is_number(Lo) andalso is_number(Hi) andalso (Lo =< Hi)) of
                                true -> xaire_ok(["range", Lo, Hi]);
                                false -> xaire_err("invalid range in fact")
                            end;
                            false -> case ((Hd =:= "len-of") andalso (N == 2)) of
                                true -> Vn = xaire_val_ident_str(al_nth(1, Form)),
                                case is_list(Vn) of
                                    true -> xaire_ok(["len-of", Vn]);
                                    false -> xaire_err("invalid len-of in fact")
                                end;
                                false -> xaire_err("invalid fact form")
                            end
                        end
                    end
                end;
                false -> xaire_err("invalid fact form")
            end
        end
    end.

%% Tail-recursively parses a list of AIR fact annotations, short-circuiting on the first error.
% -spec xaire_parse_facts_loop(xaae_any_list(), xaae_any_list()) -> xaae_parse_res().
xaire_parse_facts_loop(Xs, Acc) ->
    xaire_parse_map_loop(fun xaire_parse_fact/1, Xs, Acc).

%% Parses a function or block parameter as bare `name` (default val) or `(name type [facts...])`.
% -spec xaire_parse_param(any()) -> xaae_parse_res().
xaire_parse_param(Form) ->
    case is_atom(Form) of
        true -> Nm = xaire_val_ident_str(Form),
        case (Nm =:= nil orelse Nm =:= []) of
            true -> xaire_err("invalid param name");
            false -> xaire_ok([Nm, "val", nil])
        end;
        false -> case ((is_list(Form) andalso Form =/= []) andalso
            al_truthy(xaire_proper_list_p(Form)) andalso
            (xaire_list_len(Form) >= 2)) of
            true -> Nm_1 = xaire_val_ident_str(al_car(Form)),
            case (Nm_1 =:= nil orelse Nm_1 =:= []) of
                true -> xaire_err("invalid param name");
                false ->
                    Tr = xaire_parse_type(al_nth(1, Form)),
                    case al_truthy(xaire_err_p(Tr)) of
                        true -> Tr;
                        false ->
                            Rest = al_cdr(al_cdr(Form)),
                            case (Rest =:= nil orelse Rest =:= []) of
                                true -> xaire_ok([Nm_1, al_cdr(Tr), nil]);
                                false -> case al_null(al_cdr(Rest)) of
                                    true -> F1 = al_car(Rest),
                                    case (F1 =:= nil orelse F1 =:= []) of
                                        true -> xaire_ok([Nm_1, al_cdr(Tr), nil]);
                                        false ->
                                            Sfr = xaire_parse_fact(F1),
                                            case (not al_truthy(xaire_err_p(Sfr))) of
                                                true -> xaire_ok([Nm_1, al_cdr(Tr), [al_cdr(Sfr)]]);
                                                false -> case ((is_list(F1) andalso F1 =/= []) andalso al_truthy(xaire_proper_list_p(F1))) of
                                                    true -> Lfr = xaire_parse_facts_loop(F1, nil),
                                                    case al_truthy(xaire_err_p(Lfr)) of
                                                        true -> Lfr;
                                                        false -> xaire_ok([Nm_1, al_cdr(Tr), al_cdr(Lfr)])
                                                    end;
                                                    false -> Sfr
                                                end
                                            end
                                    end;
                                    false -> Fr = xaire_parse_facts_loop(Rest, nil),
                                    case al_truthy(xaire_err_p(Fr)) of
                                        true -> Fr;
                                        false -> xaire_ok([Nm_1, al_cdr(Tr), al_cdr(Fr)])
                                    end
                                end
                            end
                    end
            end;
            false -> xaire_err("malformed parameter")
        end
    end.

%% Parses a parameter list into `(name type facts)` triples.
% -spec xaire_parse_params_loop(xaae_any_list(), xaae_any_list()) -> xaae_parse_res().
xaire_parse_params_loop(Xs, Acc) ->
    xaire_parse_map_loop(fun xaire_parse_param/1, Xs, Acc).

%% Parses the return type list following `->` in a function signature.
% -spec xaire_parse_rets_loop(xaae_any_list(), xaae_any_list()) -> xaae_parse_res().
xaire_parse_rets_loop(Xs, Acc) ->
    xaire_parse_map_loop(fun xaire_parse_type/1, Xs, Acc).

%% Checks whether a string uses the `#x...` / `#X...` 64-bit IEEE-754 hex float literal prefix.
% -spec xaire_hex_imm_p(string()) -> boolean().
xaire_hex_imm_p(S) ->
    N = al_len(S),
    case ((N < 3) orelse (N > 18)) of
        true -> nil;
        false -> ((al_at(S, 0) =:= 35) andalso ((al_at(S, 1) =:= 120) orelse (al_at(S, 1) =:= 88)))
    end.

%% Advances an index past contiguous ASCII decimal digits for float literal validation.
% -spec xaire_scan_digits(string(), integer(), integer()) -> integer().
xaire_scan_digits(S, I, N) ->
    case ((I >= N) orelse (al_at(S, I) < 48) orelse (al_at(S, I) > 57)) of
        true -> I;
        false -> xaire_scan_digits(S, al_wrap((I + 1)), N)
    end.

%% Validates decimal/scientific float literal syntax so invalid text traps cleanly before calling host `f64`.
% -spec xaire_fl_lit_valid_p(string()) -> boolean().
xaire_fl_lit_valid_p(S) ->
    N = al_len(S),
    C0 = case (N > 0) of
        true -> al_at(S, 0);
        false -> 0
    end,
    I1 = case ((C0 =:= 45) orelse (C0 =:= 43)) of
        true -> 1;
        false -> 0
    end,
    E1 = xaire_scan_digits(S, I1, N),
    case (E1 =:= I1) of
        true -> nil;
        false ->
            Dot = ((E1 < N) andalso (al_at(S, E1) =:= 46)),
            E2 = case al_truthy(Dot) of
                true -> xaire_scan_digits(S, al_wrap((E1 + 1)), N);
                false -> E1
            end,
            case (al_truthy(Dot) andalso (E2 =:= al_wrap((E1 + 1)))) of
                true -> nil;
                false ->
                    E3 = case ((E2 < N) andalso ((al_at(S, E2) =:= 101) orelse (al_at(S, E2) =:= 69))) of
                        true ->
                            J = case ((al_wrap((E2 + 1)) < N) andalso
                                ((al_at(S, al_wrap((E2 + 1))) =:= 45) orelse (al_at(S, al_wrap((E2 + 1))) =:= 43))) of
                                true -> al_wrap((E2 + 2));
                                false -> al_wrap((E2 + 1))
                            end,
                            K = xaire_scan_digits(S, J, N),
                            case (K =:= J) of
                                true -> -1;
                                false -> K
                            end;
                        false -> E2
                    end,
                    (E3 =:= N)
            end
    end.

%% Parses a float token string supporting `#x` IEEE-754 bit patterns, +/-inf, nan, and validated decimal literals.
% -spec xaire_parse_f64_str(string()) -> any().
xaire_parse_f64_str(S) ->
    Low = string:lowercase(S),
    case al_truthy(xaire_hex_imm_p(S)) of
        true -> U = xaire_parse_hex(al_sub(S, 2, al_len(S))),
        case (U =:= nil orelse U =:= []) of
            true -> nil;
            false -> xaire_bits_to_f64(U)
        end;
        false -> case ((Low =:= "inf") orelse (Low =:= "+inf")) of
            true -> xaire_f64_inf();
            false -> case (Low =:= "-inf") of
                true -> xaire_f64_ninf();
                false -> case (Low =:= "nan") of
                    true -> xaire_f64_nan();
                    false -> case al_truthy(xaire_fl_lit_valid_p(S)) of
                        true -> al_f64(S);
                        false -> nil
                    end
                end
            end
        end
    end.

%% Parses the argument of an `(f ...)` immediate float operand into an `imm-f` AST node.
% -spec xaire_parse_f_operand(any()) -> xaae_parse_res().
xaire_parse_f_operand(V) ->
    case is_float(V) of
        true -> xaire_ok(['imm-f', V]);
        false -> case is_number(V) of
            true -> xaire_ok(['imm-f', al_f64(V)]);
            false -> case (is_atom(V) orelse is_list(V)) of
                true -> S = case is_atom(V) of
                    true -> symbol_to_string(V);
                    false -> V
                end,
                Fv = xaire_parse_f64_str(S),
                case is_float(Fv) of
                    true -> xaire_ok(['imm-f', Fv]);
                    false -> xaire_err(("invalid float literal " ++ S))
                end;
                false -> xaire_err("invalid (f ...) operand")
            end
        end
    end.

%% Parses a non-block AIR operand: variable, literal, or tagged form (quote, i, f, sym, str, data, type, kind, fact, vec).
% -spec xaire_parse_simple_op(any()) -> xaae_parse_res().
xaire_parse_simple_op(Form) ->
    case (Form =:= nil orelse Form =:= []) of
        true -> xaire_ok(['imm-nil']);
        false -> case (Form =:= true) of
            true -> xaire_ok(['imm-t']);
            false -> case is_atom(Form) of
                true -> S = symbol_to_string(Form),
                case (al_len(S) > 0) of
                    true -> xaire_ok([var, S]);
                    false -> xaire_err("empty var name")
                end;
                false -> case is_number(Form) of
                    true -> xaire_ok(['imm-i', Form]);
                    false -> case is_float(Form) of
                        true -> xaire_ok(['imm-f', Form]);
                        false -> case is_list(Form) of
                            true -> xaire_ok(['imm-str', Form]);
                            false -> case ((is_list(Form) andalso Form =/= []) andalso al_truthy(xaire_proper_list_p(Form))) of
                                true -> Hd = xaire_ident_str(al_car(Form)),
                                N = xaire_list_len(Form),
                                case ((Hd =:= "quote") andalso (N == 2)) of
                                    true -> xaire_ok(['imm-quote', al_nth(1, Form)]);
                                    false -> case ((Hd =:= "i") andalso (N == 2) andalso is_number(al_nth(1, Form))) of
                                        true -> xaire_ok(['imm-i', al_nth(1, Form)]);
                                        false -> case ((Hd =:= "f") andalso (N == 2)) of
                                            true -> xaire_parse_f_operand(al_nth(1, Form));
                                            false -> case ((Hd =:= "sym") andalso (N == 2)) of
                                                true -> V = al_nth(1, Form),
                                                case is_atom(V) of
                                                    true -> xaire_ok(['imm-sym', symbol_to_string(V)]);
                                                    false -> case is_list(V) of
                                                        true -> xaire_ok(['imm-sym', string:lowercase(V)]);
                                                        false -> xaire_err("invalid (sym ...)")
                                                    end
                                                end;
                                                false -> case ((Hd =:= "str") andalso (N == 2) andalso is_list(al_nth(1, Form))) of
                                                    true -> xaire_ok(['imm-str', al_nth(1, Form)]);
                                                    false -> case ((Hd =:= "data") andalso (N == 2)) of
                                                        true -> Lbl = xaire_ident_str(al_nth(1, Form)),
                                                        case (Lbl =:= nil orelse Lbl =:= []) of
                                                            true -> xaire_err("invalid (data ...)");
                                                            false -> xaire_ok(['imm-data', Lbl])
                                                        end;
                                                        false -> case ((Hd =:= "type") andalso (N == 2)) of
                                                            true -> Tr = xaire_parse_type(al_nth(1, Form)),
                                                            case al_truthy(xaire_err_p(Tr)) of
                                                                true -> Tr;
                                                                false -> xaire_ok(['imm-type', al_cdr(Tr)])
                                                            end;
                                                            false -> case ((Hd =:= "kind") andalso (N == 2)) of
                                                                true -> K = xaire_ident_str(al_nth(1, Form)),
                                                                case al_truthy(xaire_guard_kind_p(K)) of
                                                                    true -> xaire_ok(['imm-kind', K]);
                                                                    false -> xaire_err("unknown kind")
                                                                end;
                                                                false -> case ((Hd =:= "fact") andalso (N == 2)) of
                                                                    true -> Fr = xaire_parse_fact(al_nth(1, Form)),
                                                                    case al_truthy(xaire_err_p(Fr)) of
                                                                        true -> Fr;
                                                                        false -> xaire_ok(['imm-fact', al_cdr(Fr)])
                                                                    end;
                                                                    false -> case ((Hd =:= "v") orelse (Hd =:= "vec")) of
                                                                        true -> Tr_1 = xaire_parse_type(Form),
                                                                        case al_truthy(xaire_err_p(Tr_1)) of
                                                                            true -> Tr_1;
                                                                            false -> xaire_ok(['imm-type', al_cdr(Tr_1)])
                                                                        end;
                                                                        false -> xaire_err("malformed operand form")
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
                                false -> xaire_err("malformed operand")
                            end
                        end
                    end
                end
            end
        end
    end.

%% Parses the edge-argument operand list of a block target reference.
% -spec xaire_parse_blk_ref_args(xaae_any_list(), xaae_any_list()) -> xaae_parse_res().
xaire_parse_blk_ref_args(Xs, Acc) ->
    xaire_parse_map_loop(fun xaire_parse_simple_op/1, Xs, Acc).

%% Parses a block target reference `bname` or `(bname arg...)` into a `blk-ref` AST node.
% -spec xaire_parse_blk_ref(any()) -> xaae_parse_res().
xaire_parse_blk_ref(Form) ->
    case (is_atom(Form) orelse is_list(Form)) of
        true -> Bn = xaire_ident_str(Form),
        case (Bn =:= nil orelse Bn =:= []) of
            true -> xaire_err("empty block ref");
            false -> xaire_ok(['blk-ref', Bn, nil])
        end;
        false -> case ((is_list(Form) andalso Form =/= []) andalso al_truthy(xaire_proper_list_p(Form))) of
            true -> Bn_1 = xaire_ident_str(al_car(Form)),
            case (Bn_1 =:= nil orelse Bn_1 =:= []) of
                true -> xaire_err("empty block ref");
                false ->
                    Ar = xaire_parse_blk_ref_args(al_cdr(Form), nil),
                    case al_truthy(xaire_err_p(Ar)) of
                        true -> Ar;
                        false -> xaire_ok(['blk-ref', Bn_1, al_cdr(Ar)])
                    end
            end;
            false -> xaire_err("malformed block ref")
        end
    end.

%% Parse `(blk name ...)` specially; avoid walking other operand lists twice.
% -spec xaire_parse_operand(any()) -> xaae_parse_res().
xaire_parse_operand(Form) ->
    case ((is_list(Form) andalso Form =/= []) andalso
        al_pairp(al_cdr(Form)) andalso
        (xaire_ident_str(al_car(Form)) =:= "blk") andalso
        al_truthy(xaire_proper_list_p(al_cdr(Form)))) of
        true -> xaire_parse_blk_ref(al_cdr(Form));
        false -> xaire_parse_simple_op(Form)
    end.

%% Tail-recursively parses a sequence of general AIR operands.
% -spec xaire_parse_op_list(xaae_any_list(), xaae_any_list()) -> xaae_parse_res().
xaire_parse_op_list(Xs, Acc) ->
    xaire_parse_map_loop(fun xaire_parse_operand/1, Xs, Acc).

%% Identifies memory, atomic, and SIMD load/store ops that accept an optional leading type operand.
% -spec xaire_op_takes_type0_p(string()) -> boolean().
xaire_op_takes_type0_p(Op) ->
    ((Op =:= "l.load") orelse
        (Op =:= "l.load.imm") orelse
        (Op =:= "l.load.vol") orelse
        (Op =:= "l.store") orelse
        (Op =:= "l.loadx") orelse
        (Op =:= "l.storex") orelse
        (Op =:= "l.load.acq") orelse
        (Op =:= "l.load.sc") orelse
        (Op =:= "l.store.rel") orelse
        (Op =:= "l.store.sc") orelse
        (Op =:= "l.cas") orelse
        (Op =:= "l.xchg") orelse
        (Op =:= "l.xadd") orelse
        (Op =:= "v.load") orelse
        (Op =:= "v.store")).

%% Identifies call, closure, CPU, syscall, symbol-address, and trap ops whose first operand is a bare symbol name.
% -spec xaire_op_takes_sym0_p(string()) -> boolean().
xaire_op_takes_sym0_p(Op) ->
    ((Op =:= "call") orelse
        (Op =:= "call.u") orelse
        (Op =:= "call.rt") orelse
        (Op =:= "call.ext") orelse
        (Op =:= "call.ext.raw") orelse
        (Op =:= "tailcall") orelse
        (Op =:= "tailcall.u") orelse
        (Op =:= "tailcall.rt") orelse
        (Op =:= "h.clo.new") orelse
        (Op =:= "l.cpu.has") orelse
        (Op =:= "l.sys") orelse
        (Op =:= "l.sym.addr") orelse
        (Op =:= "trap")).

%% Tests whether a raw S-expression form is an explicit `(type ...)` wrapper or valid bare AIR type.
% -spec xaire_type_form_p(any()) -> boolean().
xaire_type_form_p(X) ->
    case case (is_list(X) andalso X =/= []) of
        true ->
            case al_truthy(xaire_proper_list_p(X)) of
                true ->
                    (xaire_ident_str(al_car(X)) =:= "type");
                false -> nil
            end;
        false -> nil
    end of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            (not al_truthy(xaire_err_p(xaire_parse_type(X))))
    end.

%% Parses a leading type operand (explicit `(type T)` or bare `T`) into an `imm-type` node.
% -spec xaire_parse_type_arg0(any()) -> xaae_parse_res().
xaire_parse_type_arg0(A0) ->
    case ((is_list(A0) andalso A0 =/= []) andalso
        al_truthy(xaire_proper_list_p(A0)) andalso
        (xaire_ident_str(al_car(A0)) =:= "type")) of
        true -> xaire_parse_simple_op(A0);
        false ->
            Tr = xaire_parse_type(A0),
            case al_truthy(xaire_err_p(Tr)) of
                true -> Tr;
                false -> xaire_ok(['imm-type', al_cdr(Tr)])
            end
    end.

%% Parses a leading bare symbol or string name as an `imm-sym` node, falling back to general operand parsing.
% -spec xaire_parse_sym_arg0(any()) -> xaae_parse_res().
xaire_parse_sym_arg0(A0) ->
    case (is_atom(A0) andalso (not (A0 =:= true))) of
        true -> S = symbol_to_string(A0),
        case (al_len(S) > 0) of
            true -> xaire_ok(['imm-sym', S]);
            false -> xaire_err("empty sym arg0")
        end;
        false -> case is_list(A0) of
            true -> case (al_len(A0) > 0) of
                true -> xaire_ok(['imm-sym', A0]);
                false -> xaire_err("empty str arg0")
            end;
            false -> xaire_parse_operand(A0)
        end
    end.

%% Parses the kind operand of `h.is` / `h.check` (bare kind or `(kind K)`), including `fix`, `nil`, `number`, and `list`.
% -spec xaire_parse_kind_arg0(any()) -> xaae_parse_res().
xaire_parse_kind_arg0(A0) ->
    case ((is_list(A0) andalso A0 =/= []) andalso
        al_truthy(xaire_proper_list_p(A0)) andalso
        (xaire_ident_str(al_car(A0)) =:= "kind")) of
        true -> xaire_parse_simple_op(A0);
        false ->
            K = xaire_ident_str(A0),
            case al_truthy(xaire_guard_kind_p(K)) of
                true -> xaire_ok(['imm-kind', K]);
                false -> xaire_err("unknown kind")
            end
    end.

%% Parses the fact operand of `h.refine` (bare fact or `(fact F)`) into an `imm-fact` node.
% -spec xaire_parse_fact_arg(any()) -> xaae_parse_res().
xaire_parse_fact_arg(A1) ->
    case ((is_list(A1) andalso A1 =/= []) andalso
        al_truthy(xaire_proper_list_p(A1)) andalso
        (xaire_ident_str(al_car(A1)) =:= "fact")) of
        true -> xaire_parse_simple_op(A1);
        false ->
            Fr = xaire_parse_fact(A1),
            case al_truthy(xaire_err_p(Fr)) of
                true -> Fr;
                false -> xaire_ok(['imm-fact', al_cdr(Fr)])
            end
    end.

%% Parses a `switch` / `h.case` dispatch key (nil, t, int, symbol, string, or tagged `(i|sym|str ...)`).
% -spec xaire_parse_sw_key(any()) -> xaae_parse_res().
xaire_parse_sw_key(K) ->
    case (K =:= nil orelse K =:= []) of
        true -> xaire_ok(['k-nil']);
        false -> case (K =:= true) of
            true -> xaire_ok(['k-t']);
            false -> case is_number(K) of
                true -> xaire_ok(['k-int', K]);
                false -> case is_atom(K) of
                    true -> xaire_ok(['k-sym', symbol_to_string(K)]);
                    false -> case is_list(K) of
                        true -> xaire_ok(['k-str', K]);
                        false -> case ((is_list(K) andalso K =/= []) andalso
                            al_truthy(xaire_proper_list_p(K)) andalso
                            (xaire_list_len(K) == 2)) of
                            true -> Hd = xaire_ident_str(al_car(K)),
                            case ((Hd =:= "i") andalso is_number(al_nth(1, K))) of
                                true -> xaire_ok(['k-int', al_nth(1, K)]);
                                false -> case (Hd =:= "sym") of
                                    true -> S = xaire_ident_str(al_nth(1, K)),
                                    case is_list(S) of
                                        true -> xaire_ok(['k-sym', S]);
                                        false -> xaire_err("invalid switch key")
                                    end;
                                    false -> case ((Hd =:= "str") andalso is_list(al_nth(1, K))) of
                                        true -> xaire_ok(['k-str', al_nth(1, K)]);
                                        false -> xaire_err("invalid switch key")
                                    end
                                end
                            end;
                            false -> xaire_err("invalid switch key")
                        end
                    end
                end
            end
        end
    end.

%% Distinguishes a single tagged switch key `(i|sym|str V)` from a grouped list of multiple keys sharing one arm.
% -spec xaire_sw_key_tag_list_p(any()) -> boolean().
xaire_sw_key_tag_list_p(K) ->
    case (is_list(K) andalso K =/= []) of
        true ->
            case al_truthy(xaire_proper_list_p(K)) of
                true ->
                    case (xaire_list_len(K) == 2) of
                        true ->
                            begin
                                Hd = xaire_ident_str(al_car(K)),
                                ((Hd =:= "i") orelse (Hd =:= "sym") orelse (Hd =:= "str"))
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Expands a multi-key arm `((k1 k2 ...) target)` into individual `sw-arm` nodes targeting the same block.
% -spec xaire_parse_sw_key_group(xaae_any_list(), any(), xaae_any_list()) -> xaae_parse_res().
xaire_parse_sw_key_group(Ks, Bref, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> xaire_ok(lists:reverse(Acc));
        false ->
            Kr = xaire_parse_sw_key(al_car(Ks)),
            case al_truthy(xaire_err_p(Kr)) of
                true -> Kr;
                false -> xaire_parse_sw_key_group(al_cdr(Ks), Bref, al_cons(['sw-arm', al_cdr(Kr), Bref], Acc))
            end
    end.

%% Parses a single `(key-or-keys target)` arm of a `switch` or `h.case` dispatch.
% -spec xaire_parse_sw_arm(any()) -> xaae_parse_res().
xaire_parse_sw_arm(Arm) ->
    case (not ((is_list(Arm) andalso Arm =/= []) andalso
        al_truthy(xaire_proper_list_p(Arm)) andalso
        (xaire_list_len(Arm) == 2))) of
        true -> xaire_err("malformed switch arm");
        false ->
            Kform = al_car(Arm),
            Br = xaire_parse_blk_ref(al_nth(1, Arm)),
            case al_truthy(xaire_err_p(Br)) of
                true -> Br;
                false -> case ((is_list(Kform) andalso Kform =/= []) andalso
                    al_truthy(xaire_proper_list_p(Kform)) andalso
                    (not al_truthy(xaire_sw_key_tag_list_p(Kform)))) of
                    true -> xaire_parse_sw_key_group(Kform, al_cdr(Br), nil);
                    false -> Kr = xaire_parse_sw_key(Kform),
                    case al_truthy(xaire_err_p(Kr)) of
                        true -> Kr;
                        false -> xaire_ok([['sw-arm', al_cdr(Kr), al_cdr(Br)]])
                    end
                end
            end
    end.

%% Parses switch arms in order and accumulates their flattened keys in reverse for a single final reversal.
% -spec xaire_parse_sw_arms(xaae_any_list(), xaae_any_list()) -> xaae_parse_res().
xaire_parse_sw_arms(Xs, RevArms) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> xaire_ok(lists:reverse(RevArms));
        false ->
            Ar = xaire_parse_sw_arm(al_car(Xs)),
            case al_truthy(xaire_err_p(Ar)) of
                true -> Ar;
                false -> xaire_parse_sw_arms(al_cdr(Xs), xaire_rev_append(al_cdr(Ar), RevArms))
            end
    end.

%% Checks whether every element of a list has the 2-element shape of a switch arm.
% -spec xaire_all_sw_arms_p(xaae_any_list()) -> boolean().
xaire_all_sw_arms_p(Xs) ->
    xaire_list_every(
        fun(X) -> case (is_list(X) andalso X =/= []) of
                true ->
                    case al_truthy(xaire_proper_list_p(X)) of true -> (xaire_list_len(X) == 2); false -> nil end;
                false -> nil
            end end,
        Xs
    ).

%% Detects grouped `((k1 b1) (k2 b2) ...)` switch-arm syntax without misclassifying a tagged `(i|sym|str ...)` operand.
% -spec xaire_grouped_sw_arms_p(any()) -> boolean().
xaire_grouped_sw_arms_p(R1) ->
    case (R1 =:= nil orelse R1 =:= []) of
        true -> true;
        false -> case ((is_list(R1) andalso R1 =/= []) andalso
            al_truthy(xaire_proper_list_p(R1)) andalso
            al_truthy(xaire_all_sw_arms_p(R1))) of
            true -> A0 = al_car(R1),
            Hd = xaire_ident_str(al_car(A0)),
            (((not (Hd =:= "i")) andalso (not (Hd =:= "sym")) andalso (not (Hd =:= "str"))) orelse
                al_pairp(al_nth(1, A0)));
            false -> nil
        end
    end.

%% Recognizes a `(default target)` clause in `switch` and `h.case`.
% -spec xaire_default_clause_p(any()) -> boolean().
xaire_default_clause_p(X) ->
    case (is_list(X) andalso X =/= []) of
        true ->
            case al_truthy(xaire_proper_list_p(X)) of
                true ->
                    ((xaire_list_len(X) == 2) andalso (xaire_ident_str(al_car(X)) =:= "default"));
                false -> nil
            end;
        false -> nil
    end.

%% Recognizes head tags of structured operands (i, f, sym, str, data, type, kind, fact, blk) to disambiguate flat `h.case` arms.
% -spec xaire_op_tag_hd_p(any()) -> boolean().
xaire_op_tag_hd_p(Hd) ->
    ((Hd =:= "i") orelse
        (Hd =:= "f") orelse
        (Hd =:= "sym") orelse
        (Hd =:= "str") orelse
        (Hd =:= "data") orelse
        (Hd =:= "type") orelse
        (Hd =:= "kind") orelse
        (Hd =:= "fact") orelse
        (Hd =:= "blk")).

%% Parses ungrouped `h.case` tail entries supporting `(default ...)`, `(key target)` arms, and bare trailing default targets.
% -spec xaire_parse_hcase_flat(xaae_any_list(), xaae_any_list()) -> xaae_parse_res().
xaire_parse_hcase_flat(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> xaire_ok(Acc);
        false ->
            X = al_car(Xs),
            Rem = al_cdr(Xs),
            case ((is_list(X) andalso X =/= []) andalso
                al_truthy(xaire_proper_list_p(X)) andalso
                (xaire_list_len(X) == 2)) of
                true -> Hd = xaire_ident_str(al_car(X)),
                X1 = al_nth(1, X),
                case (Hd =:= "default") of
                    true -> Dr = xaire_parse_blk_ref(X1),
                    case al_truthy(xaire_err_p(Dr)) of
                        true -> Dr;
                        false -> xaire_parse_hcase_flat(Rem, xaire_append(Acc, [al_cdr(Dr)]))
                    end;
                    false -> case (al_truthy(xaire_op_tag_hd_p(Hd)) andalso (not (is_list(X1) andalso X1 =/= []))) of
                        true -> Or1 = xaire_parse_operand(X),
                        case al_truthy(xaire_err_p(Or1)) of
                            true -> Or1;
                            false -> xaire_parse_hcase_flat(Rem, xaire_append(Acc, [al_cdr(Or1)]))
                        end;
                        false -> Ar = xaire_parse_sw_arm(X),
                        case al_truthy(xaire_err_p(Ar)) of
                            true -> Ar;
                            false -> xaire_parse_hcase_flat(Rem, xaire_append(Acc, al_cdr(Ar)))
                        end
                    end
                end;
                false -> case ((Rem =:= nil orelse Rem =:= []) andalso (is_atom(X) orelse is_list(X))) of
                    true -> Dr_1 = xaire_parse_blk_ref(X),
                    case al_truthy(xaire_err_p(Dr_1)) of
                        true -> Dr_1;
                        false -> xaire_parse_hcase_flat(Rem, xaire_append(Acc, [al_cdr(Dr_1)]))
                    end;
                    false -> Or1_1 = xaire_parse_operand(X),
                    case al_truthy(xaire_err_p(Or1_1)) of
                        true -> Or1_1;
                        false -> xaire_parse_hcase_flat(Rem, xaire_append(Acc, [al_cdr(Or1_1)]))
                    end
                end
            end
    end.

%% Parses the arm list and optional `(default ...)` clause of an `h.case` instruction or terminator.
% -spec xaire_parse_hcase_tail(xaae_any_list()) -> xaae_parse_res().
xaire_parse_hcase_tail(Rest) ->
    case (Rest =:= nil orelse Rest =:= []) of
        true -> xaire_ok(nil);
        false ->
            R1 = al_car(Rest),
            Tail = al_cdr(Rest),
            case (al_truthy(xaire_grouped_sw_arms_p(R1)) andalso
                ((Tail =:= nil orelse Tail =:= []) orelse al_truthy(xaire_default_clause_p(al_car(Tail))))) of
                true ->
                    Ar = xaire_parse_sw_arms(R1, nil),
                    case al_truthy(xaire_err_p(Ar)) of
                        true -> Ar;
                        false -> case (Tail =:= nil orelse Tail =:= []) of
                            true -> xaire_ok(al_cdr(Ar));
                            false -> Dr = xaire_parse_blk_ref(al_nth(1, al_car(Tail))),
                            Rr = xaire_parse_op_list(al_cdr(Tail), nil),
                            case al_truthy(xaire_err_p(Dr)) of
                                true -> Dr;
                                false -> case al_truthy(xaire_err_p(Rr)) of
                                    true -> Rr;
                                    false -> xaire_ok(xaire_append(al_cdr(Ar), al_cons(al_cdr(Dr), al_cdr(Rr))))
                                end
                            end
                        end
                    end;
                false -> xaire_parse_hcase_flat(Rest, nil)
            end
    end.

%% Parses a leading type operand followed by ordinary operands for typed AIR-L instructions.
% -spec xaire_parse_typed0_rest(any(), xaae_any_list()) -> xaae_parse_res().
xaire_parse_typed0_rest(A0, Rest) ->
    R0 = xaire_parse_type_arg0(A0),
    case al_truthy(xaire_err_p(R0)) of
        true -> R0;
        false ->
            Rr = xaire_parse_op_list(Rest, nil),
            case al_truthy(xaire_err_p(Rr)) of
                true -> Rr;
                false -> xaire_ok(al_cons(al_cdr(R0), al_cdr(Rr)))
            end
    end.

%% Parses a leading symbol operand followed by ordinary operands for named-target instructions.
% -spec xaire_parse_sym0_rest(any(), xaae_any_list()) -> xaae_parse_res().
xaire_parse_sym0_rest(A0, Rest) ->
    R0 = xaire_parse_sym_arg0(A0),
    case al_truthy(xaire_err_p(R0)) of
        true -> R0;
        false ->
            Rr = xaire_parse_op_list(Rest, nil),
            case al_truthy(xaire_err_p(Rr)) of
                true -> Rr;
                false -> xaire_ok(al_cons(al_cdr(R0), al_cdr(Rr)))
            end
    end.

%% Dispatches op-specific argument parsing rules (types, symbols, kinds, facts, TC slots, predicates, and `h.case`).
% -spec xaire_parse_op_args(string(), xaae_any_list()) -> xaae_parse_res().
xaire_parse_op_args(Op, RawArgs) ->
    case (RawArgs =:= nil orelse RawArgs =:= []) of
        true -> xaire_ok(nil);
        false ->
            A0 = al_car(RawArgs),
            Rest = al_cdr(RawArgs),
            N = xaire_list_len(RawArgs),
            case al_truthy(xaire_op_takes_type0_p(Op)) of
                true -> case al_truthy(xaire_type_form_p(A0)) of
                    true -> xaire_parse_typed0_rest(A0, Rest);
                    false -> xaire_parse_op_list(RawArgs, nil)
                end;
                false -> case ((Op =:= "l.tc.load") orelse (Op =:= "l.tc.store")) of
                    true -> case ((((Op =:= "l.tc.load") andalso (N >= 2)) orelse ((Op =:= "l.tc.store") andalso (N >= 3))) andalso
                        al_truthy(xaire_type_form_p(A0))) of
                        true ->
                            R0 = xaire_parse_type_arg0(A0),
                            R1 = xaire_parse_sym_arg0(al_car(Rest)),
                            Rr = xaire_parse_op_list(al_cdr(Rest), nil),
                            case al_truthy(xaire_err_p(R0)) of
                                true -> R0;
                                false -> case al_truthy(xaire_err_p(R1)) of
                                    true -> R1;
                                    false -> case al_truthy(xaire_err_p(Rr)) of
                                        true -> Rr;
                                        false -> xaire_ok([al_cdr(R0) | al_cons(al_cdr(R1), al_cdr(Rr))])
                                    end
                                end
                            end;
                        false -> xaire_parse_sym0_rest(A0, Rest)
                    end;
                    false -> case ((Op =:= "l.store.wb") andalso (N == 4) andalso al_truthy(xaire_type_form_p(A0))) of
                        true -> xaire_parse_typed0_rest(A0, Rest);
                        false -> case (((Op =:= "l.zext") orelse
                                (Op =:= "l.sext") orelse
                                (Op =:= "l.trunc") orelse
                                (Op =:= "l.bitcast") orelse
                                (Op =:= "v.broadcast") orelse
                                (Op =:= "v.movemask") orelse
                                (Op =:= "v.widen")) andalso
                            (N == 2) andalso
                            al_truthy(xaire_type_form_p(A0))) of
                            true -> xaire_parse_typed0_rest(A0, Rest);
                            false -> case ((Op =:= "v.extract") andalso (N == 3) andalso al_truthy(xaire_type_form_p(A0))) of
                                true -> xaire_parse_typed0_rest(A0, Rest);
                                false -> case al_truthy(xaire_op_takes_sym0_p(Op)) of
                                    true -> xaire_parse_sym0_rest(A0, Rest);
                                    false -> case ((Op =:= "h.is") orelse (Op =:= "h.check")) of
                                        true -> R0_1 = xaire_parse_kind_arg0(A0),
                                        Rr_1 = xaire_parse_op_list(Rest, nil),
                                        case al_truthy(xaire_err_p(R0_1)) of
                                            true -> R0_1;
                                            false -> case al_truthy(xaire_err_p(Rr_1)) of
                                                true -> Rr_1;
                                                false -> xaire_ok(al_cons(al_cdr(R0_1), al_cdr(Rr_1)))
                                            end
                                        end;
                                        false -> case ((Op =:= "h.refine") andalso (N == 2)) of
                                            true -> R0_2 = xaire_parse_operand(A0),
                                            R1_1 = xaire_parse_fact_arg(al_nth(1, RawArgs)),
                                            case al_truthy(xaire_err_p(R0_2)) of
                                                true -> R0_2;
                                                false -> case al_truthy(xaire_err_p(R1_1)) of
                                                    true -> R1_1;
                                                    false -> xaire_ok([al_cdr(R0_2), al_cdr(R1_1)])
                                                end
                                            end;
                                            false -> case ((Op =:= "h.catch.enter") andalso (N == 1)) of
                                                true -> Br1 = case ((is_list(A0) andalso A0 =/= []) andalso
                                                    al_truthy(xaire_proper_list_p(A0)) andalso
                                                    (xaire_ident_str(al_car(A0)) =:= "blk")) of
                                                    true -> xaire_parse_blk_ref(al_cdr(A0));
                                                    false -> xaire_parse_blk_ref(A0)
                                                end,
                                                case al_truthy(xaire_err_p(Br1)) of
                                                    true -> Br1;
                                                    false -> xaire_ok([al_cdr(Br1)])
                                                end;
                                                false -> case ((Op =:= "l.fcmp") andalso
                                                    (N == 3) andalso
                                                    (is_atom(A0) orelse
                                                        is_list(A0) orelse
                                                        ((is_list(A0) andalso A0 =/= []) andalso
                                                            al_truthy(xaire_proper_list_p(A0)) andalso
                                                            (xaire_ident_str(al_car(A0)) =:= "sym")))) of
                                                    true -> xaire_parse_sym0_rest(A0, Rest);
                                                    false -> case ((Op =:= "v.reduce") andalso
                                                        ((N == 2) orelse (N == 3)) andalso
                                                        (is_atom(A0) orelse
                                                            is_list(A0) orelse
                                                            ((is_list(A0) andalso A0 =/= []) andalso
                                                                al_truthy(xaire_proper_list_p(A0)) andalso
                                                                (xaire_ident_str(al_car(A0)) =:= "sym")))) of
                                                        true -> xaire_parse_sym0_rest(A0, Rest);
                                                        false -> case ((Op =:= "l.fence") andalso (N == 1) andalso is_atom(A0)) of
                                                            true -> xaire_ok([['imm-sym', symbol_to_string(A0)]]);
                                                            false -> case ((Op =:= "h.struct.new") orelse ((Op =:= "h.struct.get") andalso (N == 3))) of
                                                                true -> K0 = xaire_ident_str(A0),
                                                                case (is_list(K0) andalso (not al_null(xaire_kind_info(K0)))) of
                                                                    true ->
                                                                        Rr_2 = xaire_parse_op_list(Rest, nil),
                                                                        case al_truthy(xaire_err_p(Rr_2)) of
                                                                            true -> Rr_2;
                                                                            false -> xaire_ok(al_cons(['imm-kind', K0], al_cdr(Rr_2)))
                                                                        end;
                                                                    false -> xaire_parse_op_list(RawArgs, nil)
                                                                end;
                                                                false -> case (Op =:= "h.case") of
                                                                    true -> R0_3 = xaire_parse_operand(A0),
                                                                    Rr_3 = xaire_parse_hcase_tail(Rest),
                                                                    case al_truthy(xaire_err_p(R0_3)) of
                                                                        true -> R0_3;
                                                                        false -> case al_truthy(xaire_err_p(Rr_3)) of
                                                                            true -> Rr_3;
                                                                            false -> xaire_ok(al_cons(al_cdr(R0_3), al_cdr(Rr_3)))
                                                                        end
                                                                    end;
                                                                    false -> xaire_parse_op_list(RawArgs, nil)
                                                                end
                                                            end
                                                        end
                                                    end
                                                end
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

%% Identifies trailing instruction metadata clauses: `facts`, `src`, `ord`, `reuse`, `cap`, `eff`, `attr`.
% -spec xaire_clause_head_p(any()) -> boolean().
xaire_clause_head_p(X) ->
    case ((is_list(X) andalso X =/= []) andalso al_truthy(xaire_proper_list_p(X))) of
        true ->
            Hd = xaire_ident_str(al_car(X)),
            ((Hd =:= "facts") orelse
                (Hd =:= "src") orelse
                (Hd =:= "ord") orelse
                (Hd =:= "reuse") orelse
                (Hd =:= "cap") orelse
                (Hd =:= "eff") orelse
                (Hd =:= "attr"));
        false -> nil
    end.

%% Peels recognized trailing metadata clauses off a reversed argument list, preserving operand order.
% -spec xaire_split_tail_clauses(xaae_any_list(), xaae_any_list()) -> {xaae_any_list(), xaae_any_list()}.
xaire_split_tail_clauses(RevXs, Clauses) ->
    case ((is_list(RevXs) andalso RevXs =/= []) andalso al_truthy(xaire_clause_head_p(al_car(RevXs)))) of
        true -> xaire_split_tail_clauses(al_cdr(RevXs), al_cons(al_car(RevXs), Clauses));
        false -> al_cons(lists:reverse(RevXs), Clauses)
    end.

%% Parses trailing metadata clauses into `(facts src attrs)` for instructions and terminators.
% -spec xaire_parse_clauses(xaae_any_list(), xaae_any_list(), any(), xaae_any_list()) -> xaae_parse_res().
xaire_parse_clauses(Xs, Facts, Src, Attrs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> xaire_ok([Facts, Src, lists:reverse(Attrs)]);
        false ->
            Cl = al_car(Xs),
            case (not ((is_list(Cl) andalso Cl =/= []) andalso al_truthy(xaire_proper_list_p(Cl)))) of
                true -> xaire_err("malformed trailing clause");
                false ->
                    Hd = xaire_ident_str(al_car(Cl)),
                    case (Hd =:= "facts") of
                        true -> Fr = xaire_parse_facts_loop(al_cdr(Cl), nil),
                        case al_truthy(xaire_err_p(Fr)) of
                            true -> Fr;
                            false -> xaire_parse_clauses(al_cdr(Xs), xaire_append(Facts, al_cdr(Fr)), Src, Attrs)
                        end;
                        false -> case (Hd =:= "src") of
                            true -> xaire_parse_clauses(al_cdr(Xs), Facts, al_nth(1, Cl), Attrs);
                            false -> case (Hd =:= "ord") of
                                true -> xaire_parse_clauses(al_cdr(Xs), Facts, Src, al_cons(["ord", xaire_ident_str(al_nth(1, Cl))], Attrs));
                                false -> case (Hd =:= "reuse") of
                                    true -> Rv = case (xaire_list_len(Cl) == 2) of
                                        true -> al_nth(1, Cl);
                                        false -> true
                                    end,
                                    xaire_parse_clauses(
                                        al_cdr(Xs),
                                        Facts,
                                        Src,
                                        al_cons(["reuse", (not (Rv =:= nil orelse Rv =:= []))], Attrs)
                                    );
                                    false -> case (Hd =:= "attr") of
                                        true -> xaire_parse_clauses(
                                            al_cdr(Xs),
                                            Facts,
                                            Src,
                                            al_cons([xaire_ident_str(al_nth(1, Cl)), al_nth(2, Cl)], Attrs)
                                        );
                                        false -> xaire_parse_clauses(al_cdr(Xs), Facts, Src, Attrs)
                                    end
                                end
                            end
                        end
                    end
            end
    end.

%% Parses one SSA destination binding as `name` (default val) or `(name type)`.
% -spec xaire_parse_dst_spec(any()) -> xaae_parse_res().
xaire_parse_dst_spec(Spec) ->
    case (is_atom(Spec) orelse is_list(Spec)) of
        true -> Nm = xaire_val_ident_str(Spec),
        case (Nm =:= nil orelse Nm =:= []) of
            true -> xaire_err("invalid dst name");
            false -> xaire_ok([Nm, "val"])
        end;
        false -> case ((is_list(Spec) andalso Spec =/= []) andalso
            al_truthy(xaire_proper_list_p(Spec)) andalso
            (xaire_list_len(Spec) == 2)) of
            true -> Nm_1 = xaire_val_ident_str(al_car(Spec)),
            Tr = xaire_parse_type(al_nth(1, Spec)),
            case (Nm_1 =:= nil orelse Nm_1 =:= []) of
                true -> xaire_err("invalid dst name");
                false -> case al_truthy(xaire_err_p(Tr)) of
                    true -> Tr;
                    false -> xaire_ok([Nm_1, al_cdr(Tr)])
                end
            end;
            false -> xaire_err("malformed dst spec")
        end
    end.

%% Parses a list of SSA destination specifications for multi-result instructions.
% -spec xaire_parse_dsts_loop(xaae_any_list(), xaae_any_list()) -> xaae_parse_res().
xaire_parse_dsts_loop(Xs, Acc) ->
    xaire_parse_map_loop(fun xaire_parse_dst_spec/1, Xs, Acc).

%% Disambiguates a single typed destination `(x i64)` from a 2-destination list `(x y)` where `y` is not a type.
% -spec xaire_single_typed_dst_p(any()) -> boolean().
xaire_single_typed_dst_p(DstForm) ->
    case (is_list(DstForm) andalso DstForm =/= []) of
        true ->
            case al_truthy(xaire_proper_list_p(DstForm)) of
                true ->
                    ((xaire_list_len(DstForm) == 2) andalso
                        (not al_null(xaire_val_ident_str(al_car(DstForm)))) andalso
                        (not al_truthy(xaire_err_p(xaire_parse_type(al_nth(1, DstForm))))));
                false -> nil
            end;
        false -> nil
    end.

%% Parses the LHS destination specification of `(= dsts (op ...))` (empty, single bare/typed, or multi-result list).
% -spec xaire_parse_dsts(any()) -> xaae_parse_res().
xaire_parse_dsts(DstForm) ->
    case (DstForm =:= nil orelse DstForm =:= []) of
        true -> xaire_ok(nil);
        false -> case is_atom(DstForm) of
            true -> Nm = xaire_val_ident_str(DstForm),
            case (Nm =:= nil orelse Nm =:= []) of
                true -> xaire_err("invalid dst");
                false -> xaire_ok([[Nm, "val"]])
            end;
            false -> case al_truthy(xaire_single_typed_dst_p(DstForm)) of
                true -> Tr = xaire_parse_type(al_nth(1, DstForm)),
                xaire_ok([[xaire_val_ident_str(al_car(DstForm)), al_cdr(Tr)]]);
                false -> case ((is_list(DstForm) andalso DstForm =/= []) andalso al_truthy(xaire_proper_list_p(DstForm))) of
                    true -> xaire_parse_dsts_loop(DstForm, nil);
                    false -> xaire_err("malformed dst list")
                end
            end
        end
    end.

%% Cache the opcode for case dispatch while retaining the spelling for traps and sub-operations.
% local
% -spec xaire_inst_tag(any(), string() | nil) -> any().
xaire_inst_tag(Head, Op) ->
    case is_atom(Head) of
        true -> Head;
        false -> case (Op =:= nil orelse Op =:= []) of
            true -> nil;
            false -> Tag = al_sym(Op),
            case (al_str(Tag) =:= Op) of
                true -> Tag;
                false -> nil
            end
        end
    end.

%% Parses a non-terminator AIR instruction (`(= dsts (op ...))` or void `(op ...)`) with trailing clauses.
% -spec xaire_parse_inst(any()) -> xaae_parse_res().
xaire_parse_inst(Form) ->
    case (not ((is_list(Form) andalso Form =/= []) andalso al_truthy(xaire_proper_list_p(Form)))) of
        true -> xaire_err("malformed instruction");
        false ->
            Hd = xaire_ident_str(al_car(Form)),
            case (Hd =:= "=") of
                true ->
                    case (xaire_list_len(Form) < 3) of
                        true -> xaire_err("(= dst (op ...)) requires dst and op");
                        false ->
                            Dr = xaire_parse_dsts(al_nth(1, Form)),
                            Opform = al_nth(2, Form),
                            Clauses = al_cdr(al_cdr(al_cdr(Form))),
                            case al_truthy(xaire_err_p(Dr)) of
                                true -> Dr;
                                false -> case (not ((is_list(Opform) andalso Opform =/= []) andalso al_truthy(xaire_proper_list_p(Opform)))) of
                                    true -> xaire_err("expected (op ...) in =");
                                    false -> Op = xaire_ident_str(al_car(Opform)),
                                    Ar = case (Op =:= nil orelse Op =:= []) of
                                        true -> xaire_err("empty op");
                                        false -> xaire_parse_op_args(Op, al_cdr(Opform))
                                    end,
                                    Cr = xaire_parse_clauses(Clauses, nil, nil, nil),
                                    case al_truthy(xaire_err_p(Ar)) of
                                        true -> Ar;
                                        false -> case al_truthy(xaire_err_p(Cr)) of
                                            true -> Cr;
                                            false -> Ci = al_cdr(Cr),
                                            xaire_ok(
                                                [
                                                    xaire_inst_tag(al_car(Opform), Op),
                                                    al_cdr(Dr),
                                                    Op,
                                                    al_cdr(Ar),
                                                    al_nth(0, Ci),
                                                    al_nth(1, Ci),
                                                    al_nth(2, Ci)
                                                ]
                                            )
                                        end
                                    end
                                end
                            end
                    end;
                false ->
                    Split = xaire_split_tail_clauses(lists:reverse(al_cdr(Form)), nil),
                    RawArgs = al_car(Split),
                    Clauses_1 = al_cdr(Split),
                    Ar_1 = case (Hd =:= nil orelse Hd =:= []) of
                        true -> xaire_err("empty op");
                        false -> xaire_parse_op_args(Hd, RawArgs)
                    end,
                    Cr_1 = xaire_parse_clauses(Clauses_1, nil, nil, nil),
                    case al_truthy(xaire_err_p(Ar_1)) of
                        true -> Ar_1;
                        false -> case al_truthy(xaire_err_p(Cr_1)) of
                            true -> Cr_1;
                            false -> Ci_1 = al_cdr(Cr_1),
                            xaire_ok(
                                [
                                    xaire_inst_tag(al_car(Form), Hd),
                                    nil,
                                    Hd,
                                    al_cdr(Ar_1),
                                    al_nth(0, Ci_1),
                                    al_nth(1, Ci_1),
                                    al_nth(2, Ci_1)
                                ]
                            )
                        end
                    end
            end
    end.

%% Splits flat ungrouped `switch` arms from the mandatory `(default target)` clause.
% -spec xaire_split_switch_flat(xaae_any_list(), xaae_any_list()) -> xaae_parse_res().
xaire_split_switch_flat(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> xaire_err("switch missing (default ...)");
        false -> case al_truthy(xaire_default_clause_p(al_car(Xs))) of
            true -> xaire_ok([lists:reverse(Acc), al_car(Xs), al_cdr(Xs)]);
            false -> xaire_split_switch_flat(al_cdr(Xs), al_cons(al_car(Xs), Acc))
        end
    end.

%% Parses a block terminator (`br`, `jump`, `switch`, `ret`, `tailcall*`, `h.catch-ret`, `trap`, `h.case`, `unreachable`).
% -spec xaire_parse_term(any()) -> xaae_parse_res().
xaire_parse_term(Form) ->
    case (not ((is_list(Form) andalso Form =/= []) andalso al_truthy(xaire_proper_list_p(Form)))) of
        true -> xaire_err("malformed terminator");
        false ->
            Op = xaire_ident_str(al_car(Form)),
            case (Op =:= nil orelse Op =:= []) of
                true -> xaire_err("empty terminator op");
                false -> case (Op =:= "br") of
                    true -> Raw = al_cdr(Form),
                    case (xaire_list_len(Raw) < 3) of
                        true -> xaire_err("br requires cond and 2 targets");
                        false ->
                            Cnd = xaire_parse_operand(al_nth(0, Raw)),
                            B1 = xaire_parse_blk_ref(al_nth(1, Raw)),
                            B2 = xaire_parse_blk_ref(al_nth(2, Raw)),
                            Cr = xaire_parse_clauses(al_cdr(al_cdr(al_cdr(Raw))), nil, nil, nil),
                            case al_truthy(xaire_err_p(Cnd)) of
                                true -> Cnd;
                                false -> case al_truthy(xaire_err_p(B1)) of
                                    true -> B1;
                                    false -> case al_truthy(xaire_err_p(B2)) of
                                        true -> B2;
                                        false -> case al_truthy(xaire_err_p(Cr)) of
                                            true -> Cr;
                                            false -> xaire_ok([xaire_inst_tag(al_car(Form), Op), Op, [al_cdr(Cnd), al_cdr(B1), al_cdr(B2)]])
                                        end
                                    end
                                end
                            end
                    end;
                    false -> case (Op =:= "jump") of
                        true -> Raw_1 = al_cdr(Form),
                        case (Raw_1 =:= nil orelse Raw_1 =:= []) of
                            true -> xaire_err("jump requires target");
                            false ->
                                Split = xaire_split_tail_clauses(lists:reverse(al_cdr(Raw_1)), nil),
                                Ra = al_cons(al_car(Raw_1), al_car(Split)),
                                Cr_1 = xaire_parse_clauses(al_cdr(Split), nil, nil, nil),
                                Br1 = case ((xaire_list_len(Ra) == 1) andalso al_pairp(al_car(Ra))) of
                                    true -> xaire_parse_blk_ref(al_car(Ra));
                                    false ->
                                        Bn = xaire_ident_str(al_car(Ra)),
                                        Ar = xaire_parse_blk_ref_args(al_cdr(Ra), nil),
                                        case (Bn =:= nil orelse Bn =:= []) of
                                            true -> xaire_err("invalid jump target");
                                            false -> case al_truthy(xaire_err_p(Ar)) of
                                                true -> Ar;
                                                false -> xaire_ok(['blk-ref', Bn, al_cdr(Ar)])
                                            end
                                        end
                                end,
                                case al_truthy(xaire_err_p(Br1)) of
                                    true -> Br1;
                                    false -> case al_truthy(xaire_err_p(Cr_1)) of
                                        true -> Cr_1;
                                        false -> xaire_ok([xaire_inst_tag(al_car(Form), Op), Op, [al_cdr(Br1)], al_nth(2, al_cdr(Cr_1))])
                                    end
                                end
                        end;
                        false -> case (Op =:= "switch") of
                            true -> Raw_2 = al_cdr(Form),
                            case (xaire_list_len(Raw_2) < 2) of
                                true -> xaire_err("switch requires value, arms, default");
                                false ->
                                    Vr = xaire_parse_operand(al_car(Raw_2)),
                                    Rest = al_cdr(Raw_2),
                                    case al_truthy(xaire_err_p(Vr)) of
                                        true -> Vr;
                                        false ->
                                            R1 = al_car(Rest),
                                            case (al_truthy(xaire_grouped_sw_arms_p(R1)) andalso
                                                (xaire_list_len(Rest) >= 2) andalso
                                                al_truthy(xaire_default_clause_p(al_nth(1, Rest)))) of
                                                true ->
                                                    Ar_1 = xaire_parse_sw_arms(R1, nil),
                                                    Dr = xaire_parse_blk_ref(al_nth(1, al_nth(1, Rest))),
                                                    case al_truthy(xaire_err_p(Ar_1)) of
                                                        true -> Ar_1;
                                                        false -> case al_truthy(xaire_err_p(Dr)) of
                                                            true -> Dr;
                                                            false -> xaire_ok(
                                                                [
                                                                    xaire_inst_tag(al_car(Form), Op),
                                                                    Op,
                                                                    al_cons(al_cdr(Vr), xaire_append(al_cdr(Ar_1), [al_cdr(Dr)]))
                                                                ]
                                                            )
                                                        end
                                                    end;
                                                false ->
                                                    Sr = xaire_split_switch_flat(Rest, nil),
                                                    case al_truthy(xaire_err_p(Sr)) of
                                                        true -> Sr;
                                                        false ->
                                                            Si = al_cdr(Sr),
                                                            Ar_2 = xaire_parse_sw_arms(al_nth(0, Si), nil),
                                                            Dr_1 = xaire_parse_blk_ref(al_nth(1, al_nth(1, Si))),
                                                            case al_truthy(xaire_err_p(Ar_2)) of
                                                                true -> Ar_2;
                                                                false -> case al_truthy(xaire_err_p(Dr_1)) of
                                                                    true -> Dr_1;
                                                                    false -> xaire_ok(
                                                                        [
                                                                            xaire_inst_tag(al_car(Form), Op),
                                                                            Op,
                                                                            al_cons(al_cdr(Vr), xaire_append(al_cdr(Ar_2), [al_cdr(Dr_1)]))
                                                                        ]
                                                                    )
                                                                end
                                                            end
                                                    end
                                            end
                                    end
                            end;
                            false -> Split_1 = xaire_split_tail_clauses(lists:reverse(al_cdr(Form)), nil),
                            Ar_3 = xaire_parse_op_args(Op, al_car(Split_1)),
                            Cr_2 = xaire_parse_clauses(al_cdr(Split_1), nil, nil, nil),
                            case al_truthy(xaire_err_p(Ar_3)) of
                                true -> Ar_3;
                                false -> case al_truthy(xaire_err_p(Cr_2)) of
                                    true -> Cr_2;
                                    false -> xaire_ok([xaire_inst_tag(al_car(Form), Op), Op, al_cdr(Ar_3), al_nth(2, al_cdr(Cr_2))])
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Parses a block's instruction sequence and final terminator, rejecting empty blocks without a terminator.
% -spec xaire_parse_blk_body(xaae_any_list(), xaae_any_list()) -> xaae_parse_res().
xaire_parse_blk_body(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> xaire_err("block missing terminator");
        false -> case al_null(al_cdr(Xs)) of
            true -> Tr = xaire_parse_term(al_car(Xs)),
            case al_truthy(xaire_err_p(Tr)) of
                true -> Tr;
                false -> xaire_ok(al_cons(lists:reverse(Acc), al_cdr(Tr)))
            end;
            false -> Ir = xaire_parse_inst(al_car(Xs)),
            case al_truthy(xaire_err_p(Ir)) of
                true -> Ir;
                false -> xaire_parse_blk_body(al_cdr(Xs), al_cons(al_cdr(Ir), Acc))
            end
        end
    end.

%% Parses `(block name (params...) [(attrs ...)] insts... term)` into a `blk` record with a vector of instructions.
% -spec xaire_parse_block(any()) -> xaae_parse_res().
xaire_parse_block(Form) ->
    case (not ((is_list(Form) andalso Form =/= []) andalso
        al_truthy(xaire_proper_list_p(Form)) andalso
        (xaire_list_len(Form) >= 4))) of
        true -> xaire_err("malformed block");
        false ->
            Hd = xaire_ident_str(al_car(Form)),
            Bname = xaire_ident_str(al_nth(1, Form)),
            Pforms = al_nth(2, Form),
            Rest = al_cdr(al_cdr(al_cdr(Form))),
            case (not (Hd =:= "block")) of
                true -> xaire_err("expected (block ...)");
                false -> case (Bname =:= nil orelse Bname =:= []) of
                    true -> xaire_err("invalid block name");
                    false -> case (not al_truthy(xaire_proper_list_p(Pforms))) of
                        true -> xaire_err("block params must be list");
                        false -> Pr = xaire_parse_params_loop(Pforms, nil),
                        case al_truthy(xaire_err_p(Pr)) of
                            true -> Pr;
                            false ->
                                HasAttrs = case (is_list(Rest) andalso Rest =/= []) of
                                    true ->
                                        case al_pairp(al_car(Rest)) of
                                            true ->
                                                case al_truthy(xaire_proper_list_p(al_car(Rest))) of
                                                    true ->
                                                        (xaire_ident_str(al_car(al_car(Rest))) =:= "attrs");
                                                    false -> nil
                                                end;
                                            false -> nil
                                        end;
                                    false -> nil
                                end,
                                Body = case al_truthy(HasAttrs) of
                                    true -> al_cdr(Rest);
                                    false -> Rest
                                end,
                                Br1 = xaire_parse_blk_body(Body, nil),
                                case al_truthy(xaire_err_p(Br1)) of
                                    true -> Br1;
                                    false -> xaire_ok([blk, Bname, al_cdr(Pr), xaire_list_to_vec(al_car(al_cdr(Br1))), al_cdr(al_cdr(Br1))])
                                end
                        end
                    end
                end
            end
    end.

%% Records declared parameter types into a function's `valtypes` map for width-sensitive AIR-L ops.
% -spec xaire_reg_params_types(xaae_any_list(), xaae_str_map()) -> xaae_str_map().
xaire_reg_params_types(Params, Valtypes) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> Valtypes;
        false ->
            P = al_car(Params),
            xaire_reg_params_types(al_cdr(Params), al_put(Valtypes, al_nth(0, P), al_nth(1, P)))
    end.

%% Records declared SSA destination types into a function's `valtypes` map.
% -spec xaire_reg_dsts_types(xaae_any_list(), string(), xaae_any_list(), xaae_str_map()) -> xaae_str_map().
xaire_reg_dsts_types(Dsts, Op, Args, Valtypes) ->
    case (Dsts =:= nil orelse Dsts =:= []) of
        true -> Valtypes;
        false ->
            D = al_car(Dsts),
            Dname = al_nth(0, D),
            _Th1 = D,
            _Th2 = al_nth(1, _Th1),
            _Th3 = al_put(Valtypes, Dname, _Th2),
            xaire_reg_dsts_types(al_cdr(Dsts), Op, Args, _Th3)
    end.

%% Walks a block's instruction vector to register all SSA destination types in `valtypes`.
% -spec xaire_reg_insts_types(xaae_any_vec(), integer(), integer(), xaae_str_map()) -> xaae_str_map().
xaire_reg_insts_types(Insts, I, N, Valtypes) ->
    case (I >= N) of
        true -> Valtypes;
        false ->
            Ins = al_at(Insts, I),
            xaire_reg_insts_types(
                Insts,
                al_wrap((I + 1)),
                N,
                xaire_reg_dsts_types(al_nth(1, Ins), al_nth(2, Ins), al_nth(3, Ins), Valtypes)
            )
    end.

%% Parses all basic blocks of a function into a block map, tracking the entry block name and accumulated `valtypes`.
% -spec xaire_parse_blocks_loop(xaae_any_list(), xaae_str_map(), any(), xaae_str_map()) -> xaae_parse_res().
xaire_parse_blocks_loop(Bforms, BlkMap, FirstBlk, Valtypes) ->
    case (Bforms =:= nil orelse Bforms =:= []) of
        true -> xaire_ok([BlkMap, FirstBlk, Valtypes]);
        false ->
            Br1 = xaire_parse_block(al_car(Bforms)),
            case al_truthy(xaire_err_p(Br1)) of
                true -> Br1;
                false ->
                    Blk = al_cdr(Br1),
                    Bn = al_nth(1, Blk),
                    Fb = case (FirstBlk =:= nil orelse FirstBlk =:= []) of
                        true -> Bn;
                        false -> FirstBlk
                    end,
                    Vt1 = xaire_reg_params_types(al_nth(2, Blk), Valtypes),
                    Insts = al_nth(3, Blk),
                    Vt2 = xaire_reg_insts_types(Insts, 0, al_len(Insts), Vt1),
                    xaire_parse_blocks_loop(al_cdr(Bforms), al_put(BlkMap, Bn, Blk), Fb, Vt2)
            end
    end.

%% Parses `(func name (params...) [-> (rets...)] [(attrs ...)] blocks...)` into an executable `fn` record.
% -spec xaire_parse_func(any()) -> xaae_parse_res().
xaire_parse_func(Form) ->
    case (not ((is_list(Form) andalso Form =/= []) andalso
        al_truthy(xaire_proper_list_p(Form)) andalso
        (xaire_list_len(Form) >= 4))) of
        true -> xaire_err("malformed func");
        false ->
            Hd = xaire_ident_str(al_car(Form)),
            Fname = xaire_ident_str(al_nth(1, Form)),
            Pforms = al_nth(2, Form),
            AfterP = al_cdr(al_cdr(al_cdr(Form))),
            case (not (Hd =:= "func")) of
                true -> xaire_err("expected (func ...)");
                false -> case (Fname =:= nil orelse Fname =:= []) of
                    true -> xaire_err("invalid func name");
                    false -> case (not al_truthy(xaire_proper_list_p(Pforms))) of
                        true -> xaire_err("func params must be list");
                        false -> Pr = xaire_parse_params_loop(Pforms, nil),
                        case al_truthy(xaire_err_p(Pr)) of
                            true -> Pr;
                            false ->
                                HasArrow = ((is_list(AfterP) andalso AfterP =/= []) andalso (xaire_ident_str(al_car(AfterP)) =:= "->")),
                                Rr = case al_truthy(HasArrow) of
                                    true ->
                                        case (al_pairp(al_cdr(AfterP)) andalso al_truthy(xaire_proper_list_p(al_nth(1, AfterP)))) of
                                            true -> xaire_parse_rets_loop(al_nth(1, AfterP), nil);
                                            false -> xaire_err("-> must be followed by return types")
                                        end;
                                    false -> xaire_ok(nil)
                                end,
                                Body0 = case al_truthy(HasArrow) of
                                    true -> al_cdr(al_cdr(AfterP));
                                    false -> AfterP
                                end,
                                case al_truthy(xaire_err_p(Rr)) of
                                    true -> Rr;
                                    false ->
                                        HasAttrs = case (is_list(Body0) andalso Body0 =/= []) of
                                            true ->
                                                case al_pairp(al_car(Body0)) of
                                                    true ->
                                                        case al_truthy(xaire_proper_list_p(al_car(Body0))) of
                                                            true ->
                                                                (xaire_ident_str(al_car(al_car(Body0))) =:= "attrs");
                                                            false -> nil
                                                        end;
                                                    false -> nil
                                                end;
                                            false -> nil
                                        end,
                                        Bforms = case al_truthy(HasAttrs) of
                                            true -> al_cdr(Body0);
                                            false -> Body0
                                        end,
                                        case (Bforms =:= nil orelse Bforms =:= []) of
                                            true -> xaire_err("func requires at least one block");
                                            false ->
                                                Br1 = xaire_parse_blocks_loop(Bforms, #{}, nil, xaire_reg_params_types(al_cdr(Pr), #{})),
                                                case al_truthy(xaire_err_p(Br1)) of
                                                    true -> Br1;
                                                    false ->
                                                        Bi = al_cdr(Br1),
                                                        xaire_ok(
                                                            [
                                                                fn,
                                                                Fname,
                                                                al_cdr(Pr),
                                                                al_cdr(Rr),
                                                                al_nth(0, Bi),
                                                                al_nth(1, Bi),
                                                                al_nth(2, Bi),
                                                                case al_truthy(HasAttrs) of
                                                                    true -> al_cdr(al_car(Body0));
                                                                    false -> nil
                                                                end
                                                            ]
                                                        )
                                                end
                                        end
                                end
                        end
                    end
                end
            end
    end.

%% Checks that a data payload element is an integer byte in 0..255.
% -spec xaire_byte_int_p(any()) -> boolean().
xaire_byte_int_p(X) ->
    (is_number(X) andalso (not is_float(X)) andalso (X >= 0) andalso (X =< 255)).

%% Validates that a list contains only integer byte values 0..255.
% -spec xaire_byte_list_ok_p(any()) -> boolean().
xaire_byte_list_ok_p(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case (is_list(Xs) andalso Xs =/= []) of
            true -> case al_truthy(xaire_byte_int_p(al_car(Xs))) of
                true -> xaire_byte_list_ok_p(al_cdr(Xs));
                false -> nil
            end;
            false -> nil
        end
    end.

%% Validates and extracts byte elements 0..255 from a vector data payload.
% -spec xaire_byte_vec_to_list(xaae_any_vec(), integer(), integer(), xaae_int_list()) -> any().
xaire_byte_vec_to_list(V, I, N, Acc) ->
    case (I >= N) of
        true -> {values, true, lists:reverse(Acc)};
        false ->
            B = al_at(V, I),
            case al_truthy(xaire_byte_int_p(B)) of
                true -> xaire_byte_vec_to_list(V, al_wrap((I + 1)), N, al_cons(B, Acc));
                false -> {values, nil, "invalid byte in vector"}
            end
    end.

%% Accepts either a list or vector of bytes 0..255 for `bytes` and `raw` data declarations.
% -spec xaire_extract_byte_list(any()) -> any().
xaire_extract_byte_list(Payload) ->
    case al_truthy(xaire_byte_list_ok_p(Payload)) of
        true -> {values, true, Payload};
        false -> case (is_tuple(Payload) andalso element(1, Payload) =:= al_vec) of
            true -> xaire_byte_vec_to_list(Payload, 0, al_len(Payload), nil);
            false -> {values, nil, "expected list or vector of bytes 0..255"}
        end
    end.

%% Converts a list of byte integers into a host byte-string.
% -spec xaire_byte_list_to_str_loop(xaae_int_list(), xaae_str_list()) -> string().
xaire_byte_list_to_str_loop(Bs, Acc) ->
    case (Bs =:= nil orelse Bs =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false -> xaire_byte_list_to_str_loop(al_cdr(Bs), al_cons(bytes_byte(al_car(Bs)), Acc))
    end.

%% Encodes a host string as a NUL-terminated list of byte integers for `raw` data materialization.
% -spec xaire_str_to_cbytes_loop(string(), integer(), integer(), xaae_int_list()) -> xaae_int_list().
xaire_str_to_cbytes_loop(S, I, N, Acc) ->
    case (I >= N) of
        true -> lists:reverse(al_cons(0, Acc));
        false -> xaire_str_to_cbytes_loop(S, al_wrap((I + 1)), N, al_cons(al_at(S, I), Acc))
    end.

%% Resolves a `(data label kind payload)` declaration into its runtime value or deferred `xaire-raw-bytes` buffer.
% -spec xaire_resolve_data_val(string(), any()) -> any().
xaire_resolve_data_val(Kind, Payload) ->
    case (Kind =:= "string") of
        true -> {values, true, case is_list(Payload) of
    true -> Payload;
    false -> al_str(Payload)
end};
        false -> case (Kind =:= "bytes") of
            true -> case is_list(Payload) of
                true -> {values, true, Payload};
                false ->
                    {values, Ok, Bs} = xaire_extract_byte_list(Payload),
                    case (Ok =:= nil orelse Ok =:= []) of
                        true -> {values, nil, ("invalid bytes payload: " ++ Bs)};
                        false -> {values, true, xaire_byte_list_to_str_loop(Bs, nil)}
                    end
            end;
            false -> case (Kind =:= "raw") of
                true -> case (is_number(Payload) andalso (not is_float(Payload))) of
                    true -> {values, true, xaire_mk_i64(Payload)};
                    false -> case is_list(Payload) of
                        true -> {values, true, ['xaire-raw-bytes', xaire_str_to_cbytes_loop(Payload, 0, al_len(Payload), nil)]};
                        false -> {values, Ok_1, Bs_1} = xaire_extract_byte_list(Payload),
                        case (Ok_1 =:= nil orelse Ok_1 =:= []) of
                            true -> {values, nil, ("invalid raw payload: " ++ Bs_1)};
                            false -> {values, true, ['xaire-raw-bytes', Bs_1]}
                        end
                    end
                end;
                false -> case (Kind =:= "symbol") of
                    true -> {values, true, case is_atom(Payload) of
    true -> Payload;
    false -> al_sym(al_str(Payload))
end};
                    false -> case (Kind =:= "bigint") of
                        true -> {values, true, case is_number(Payload) of
    true -> Payload;
    false -> case is_list(Payload) of
        true -> al_int(Payload);
        false -> al_int(al_str(Payload))
    end
end};
                        false -> case (Kind =:= "f64") of
                            true -> {values, true, case is_float(Payload) of
    true -> Payload;
    false -> case is_number(Payload) of
        true -> al_f64(Payload);
        false -> case is_list(Payload) of
            true -> Fv = xaire_parse_f64_str(Payload),
            case is_float(Fv) of
                true -> Fv;
                false -> 0.0
            end;
            false -> 0.0
        end
    end
end};
                            false -> case (Kind =:= "vec") of
                                true -> {values, true, case (is_tuple(Payload) andalso element(1, Payload) =:= al_vec) of
    true -> Payload;
    false -> case (Payload =:= nil orelse Payload =:= []) of
        true -> al_vec([]);
        false -> case al_truthy(xaire_proper_list_p(Payload)) of
            true -> xaire_list_to_vec(Payload);
            false -> al_vec([Payload])
        end
    end
end};
                                false -> case (Kind =:= "pair") of
                                    true -> {values, true, Payload};
                                    false -> {values, true, Payload}
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Parses top-level `(air-module ...)` items (`attrs`, `data`, `func`) into data/function maps and declaration order.
% -spec xaire_parse_mod_items(xaae_any_list(), xaae_str_map(), xaae_str_map(), xaae_str_list()) -> xaae_parse_res().
xaire_parse_mod_items(Items, DataMap, FnMap, FnOrder) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> xaire_ok([DataMap, FnMap, lists:reverse(FnOrder)]);
        false ->
            It = al_car(Items),
            case (not ((is_list(It) andalso It =/= []) andalso al_truthy(xaire_proper_list_p(It)))) of
                true -> xaire_err("malformed module item");
                false ->
                    Hd = xaire_ident_str(al_car(It)),
                    case (Hd =:= "attrs") of
                        true -> xaire_parse_mod_items(al_cdr(Items), DataMap, FnMap, FnOrder);
                        false -> case (Hd =:= "data") of
                            true -> case (not (xaire_list_len(It) == 4)) of
                                true -> xaire_err("(data LABEL KIND PAYLOAD) expects 3 args");
                                false ->
                                    Lbl = xaire_ident_str(al_nth(1, It)),
                                    Kind = xaire_ident_str(al_nth(2, It)),
                                    Pl = al_nth(3, It),
                                    case ((Lbl =:= nil orelse Lbl =:= []) orelse (Kind =:= nil orelse Kind =:= [])) of
                                        true -> xaire_err("invalid data label/kind");
                                        false ->
                                            {values, Ok, Dv} = xaire_resolve_data_val(Kind, Pl),
                                            case (Ok =:= nil orelse Ok =:= []) of
                                                true -> xaire_err(Dv);
                                                false -> xaire_parse_mod_items(al_cdr(Items), al_put(DataMap, Lbl, Dv), FnMap, FnOrder)
                                            end
                                    end
                            end;
                            false -> case (Hd =:= "func") of
                                true -> Fr = xaire_parse_func(It),
                                case al_truthy(xaire_err_p(Fr)) of
                                    true -> Fr;
                                    false ->
                                        Fn = al_cdr(Fr),
                                        xaire_parse_mod_items(
                                            al_cdr(Items),
                                            DataMap,
                                            al_put(FnMap, al_nth(1, Fn), Fn),
                                            al_cons(al_nth(1, Fn), FnOrder)
                                        )
                                end;
                                false -> xaire_err(
                                    ("unknown module item " ++ case is_list(Hd) of
                                        true -> Hd;
                                        false -> ""
                                    end)
                                )
                            end
                        end
                    end
            end
    end.

%% Parses a full AIR-H/AIR-L module string into a `mod` record, reporting syntax or schema errors without crashing.
% -spec xaire_parse_module(any()) -> xaae_parse_res().
xaire_parse_module(Src) ->
    case (not is_list(Src)) of
        true -> xaire_err("expected string AIR source");
        false ->
            Pr = xaire_safe_parse_lisp(Src),
            case al_truthy(xaire_err_p(Pr)) of
                true -> Pr;
                false ->
                    Forms = al_cdr(Pr),
                    case (Forms =:= nil orelse Forms =:= []) of
                        true -> xaire_err("empty AIR source");
                        false -> case al_pairp(al_cdr(Forms)) of
                            true -> xaire_err("expected single (air-module ...) form");
                            false -> M = al_car(Forms),
                            case (not ((is_list(M) andalso M =/= []) andalso
                                al_truthy(xaire_proper_list_p(M)) andalso
                                (xaire_list_len(M) >= 2) andalso
                                (xaire_ident_str(al_car(M)) =:= "air-module"))) of
                                true -> xaire_err("expected (air-module NAME ...)");
                                false ->
                                    Ir = xaire_parse_mod_items(al_cdr(al_cdr(M)), #{}, #{}, nil),
                                    case al_truthy(xaire_err_p(Ir)) of
                                        true -> Ir;
                                        false ->
                                            Info = al_cdr(Ir),
                                            xaire_ok([mod, xaire_ident_str(al_nth(1, M)), al_nth(0, Info), al_nth(1, Info), al_nth(2, Info)])
                                    end
                            end
                        end
                    end
            end
    end.

%% Reads slot 0 of engine state: the currently executing function record.
% @macro
xaire_st_fn(St) ->
    ['vec-ref', St, 0].

%% Reads slot 1 of engine state: the currently executing basic block record.
% @macro
xaire_st_blk(St) ->
    ['vec-ref', St, 1].

%% Reads slot 2 of engine state: the instruction index within the current block.
% @macro
xaire_st_pc(St) ->
    ['vec-ref', St, 2].

%% Reads slot 3 of engine state: the SSA variable environment map (plus symbol-keyed MV result-count tables).
% @macro
xaire_st_env(St) ->
    ['vec-ref', St, 3].

%% Reads slot 4 of engine state: the explicit call-return frame stack.
% local
% -spec xaire_st_cstk(xaae_state()) -> xaae_any_list().
xaire_st_cstk(St) ->
    al_at(St, 4).

%% Reads slot 5 of engine state: the dynamic `h.catch.enter` handler stack.
% local
% -spec xaire_st_kstk(xaae_state()) -> xaae_any_list().
xaire_st_kstk(St) ->
    al_at(St, 5).

%% Reads slot 6 of engine state: the active arena stack of `(gen-id . owner-fid)` pairs.
% @macro
xaire_st_astk(St) ->
    ['vec-ref', St, 6].

%% Reads slot 7 of engine state: the next monotonic arena generation counter.
% @macro
xaire_st_ngen(St) ->
    ['vec-ref', St, 7].

%% Reads slot 8 of engine state: the map of exited/dead arena generations for UAF detection.
% @macro
xaire_st_dgen(St) ->
    ['vec-ref', St, 8].

%% Reads slot 9 of engine state: the map from 8-byte aligned heap addresses to owning arena generations.
% local
% -spec xaire_st_agen(xaae_state()) -> xaae_int_map().
xaire_st_agen(St) ->
    al_at(St, 9).

%% Reads slot 10 of engine state: the virtual memory map of 8-byte aligned addresses to words.
% @macro
xaire_st_mem(St) ->
    ['vec-ref', St, 10].

%% Reads slot 11 of engine state: the virtual heap bump pointer.
% local
% -spec xaire_st_hp(xaae_state()) -> any().
xaire_st_hp(St) ->
    al_at(St, 11).

%% Reads slot 12 of engine state: the simulated Thread Context slot map.
% @macro
xaire_st_tc(St) ->
    ['vec-ref', St, 12].

%% Reads slot 13 of engine state: remaining execution fuel before trapping with `fuel`.
% @macro
xaire_st_fuel(St) ->
    ['vec-ref', St, 13].

%% Reads slot 14 of engine state: the monotonic cycle counter returned by `l.cycles`.
% local
% -spec xaire_st_cyc(xaae_state()) -> any().
xaire_st_cyc(St) ->
    al_at(St, 14).

%% Reads slot 15 of engine state: the module `(data ...)` label-to-value map.
% @macro
xaire_st_data(St) ->
    ['vec-ref', St, 15].

%% Reads slot 16 of engine state: the module function-name-to-record map.
% @macro
xaire_st_fmap(St) ->
    ['vec-ref', St, 16].

%% Reads slot 17 of engine state: the `--check-facts` dynamic verification toggle.
% @macro
xaire_st_chkf(St) ->
    ['vec-ref', St, 17].

%% Reads slot 18 of engine state: the next monotonic call frame id counter.
% local
% -spec xaire_st_nfid(xaae_state()) -> integer().
xaire_st_nfid(St) ->
    al_at(St, 18).

%% Reads slot 19 of engine state: the current call frame id used to scope catch/arena frames and O(1) TCO.
% local
% -spec xaire_st_cfid(xaae_state()) -> integer().
xaire_st_cfid(St) ->
    al_at(St, 19).

%% Reads slot 20 of engine state: the map from heap allocation base addresses to byte sizes for evacuation.
% local
% -spec xaire_st_asize(xaae_state()) -> xaae_int_map().
xaire_st_asize(St) ->
    al_at(St, 20).

%% Reads slot 21 of engine state: the active closure value exposed by `l.clo.self`.
% local
% -spec xaire_st_cur_clo(xaae_state()) -> any().
xaire_st_cur_clo(St) ->
    al_at(St, 21).

%% Advances engine state to the next block/PC/environment while decrementing fuel and incrementing cycles by 1.
% local
% -spec xaire_st_with_pc(xaae_state(), xaae_any_list(), xaae_any_list(), integer(), xaae_env_map()) -> xaae_state().
xaire_st_with_pc(St, Fn, Blk, Pc, Env) ->
    al_vec([
        Fn,
        Blk,
        Pc,
        Env,
        al_at(St, 4),
        al_at(St, 5),
        al_at(St, 6),
        al_at(St, 7),
        al_at(St, 8),
        al_at(St, 9),
        al_at(St, 10),
        al_at(St, 11),
        al_at(St, 12),
        (al_at(St, 13) - 1),
        (al_at(St, 14) + 1),
        al_at(St, 15),
        al_at(St, 16),
        al_at(St, 17),
        al_at(St, 18),
        al_at(St, 19),
        al_at(St, 20),
        al_at(St, 21)
    ]).

%% Updates engine state after a memory, heap, or TC mutation while charging the operation's fuel cost.
% local
% -spec xaire_st_with_mem(xaae_state(), integer(), xaae_env_map(), xaae_int_map(), xaae_mem_map(), any(), xaae_mem_map(), any(), xaae_int_map()) -> xaae_state().
xaire_st_with_mem(St, Pc, Env, Agen, Mem, Hp, Tc, FuelCost, Asize) ->
    al_vec([
        al_at(St, 0),
        al_at(St, 1),
        Pc,
        Env,
        al_at(St, 4),
        al_at(St, 5),
        al_at(St, 6),
        al_at(St, 7),
        al_at(St, 8),
        Agen,
        Mem,
        Hp,
        Tc,
        (al_at(St, 13) - FuelCost),
        (al_at(St, 14) + FuelCost),
        al_at(St, 15),
        al_at(St, 16),
        al_at(St, 17),
        al_at(St, 18),
        al_at(St, 19),
        Asize,
        al_at(St, 21)
    ]).

%% Unwraps an integer/pointer operand or returns a `type` trap naming the instruction.
% -spec xaire_req_int(any(), string()) -> any().
xaire_req_int(V, Op) ->
    N = xaire_unwrap_int(V),
    case is_number(N) of
        true -> {values, true, N};
        false -> {values, nil, [trap, "type", (Op ++ ": expected integer/ptr, got " ++ xaire_format_val(V))]}
    end.

%% Unwraps an f64 operand or returns a `type` trap naming the instruction.
% -spec xaire_req_f64(any(), string()) -> any().
xaire_req_f64(V, Op) ->
    X = xaire_unwrap_f64(V),
    case is_float(X) of
        true -> {values, true, X};
        false -> {values, nil, [trap, "type", (Op ++ ": expected f64, got " ++ xaire_format_val(V))]}
    end.

%% Marks a failed environment lookup without confusing it with a bound AIR nil value.
% local
xaire_missing_operand() ->
    nil.

%% Evaluates a parsed AIR operand using one environment lookup, preserving bound nil and operand traps.
% local
% -spec xaire_eval_op(xaae_any_list(), xaae_env_map(), xaae_str_map(), xaae_str_map()) -> any().
xaire_eval_op(Op, Env, ModData, Valtypes) ->
    case al_car(Op) of
        var -> Nm = al_car(al_cdr(Op)),
        V = al_map_get_or(Env, Nm, fun xaire_missing_operand/0),
        case (V =:= fun xaire_missing_operand/0) of
            true -> {values, nil, [trap, "user", ("undefined SSA variable: " ++ Nm)]};
            false -> {values, true, V}
        end;
        'imm-i' -> {values, true, xaire_mk_i64(al_car(al_cdr(Op)))};
        'imm-f' -> {values, true, xaire_mk_f64(al_car(al_cdr(Op)))};
        'imm-nil' -> {values, true, nil};
        'imm-t' -> {values, true, true};
        'imm-sym' -> {values, true, al_sym(al_car(al_cdr(Op)))};
        AlCase_1 when AlCase_1 =:= 'imm-str'; AlCase_1 =:= 'imm-quote' -> {values, true, al_car(al_cdr(Op))};
        'imm-data' -> Lbl = al_car(al_cdr(Op)),
        V_1 = al_map_get_or(ModData, Lbl, fun xaire_missing_operand/0),
        case (V_1 =:= fun xaire_missing_operand/0) of
            true -> {values, nil, [trap, "user", ("unknown data label: " ++ Lbl)]};
            false -> {values, true, V_1}
        end;
        _ -> {values, nil, [trap, "user", ("cannot evaluate operand " ++ format_sexp(Op))]}
    end.

%% Collects long operand lists without growing the host stack, trapping at the first undefined operand.
% local
% -spec xaire_eval_ops_loop(xaae_any_list(), xaae_env_map(), xaae_str_map(), xaae_str_map(), xaae_any_list()) -> any().
xaire_eval_ops_loop(Ops, Env, ModData, Valtypes, Acc) ->
    case (Ops =:= nil orelse Ops =:= []) of
        true -> {values, true, lists:reverse(Acc)};
        false ->
            {values, Ok, V} = xaire_eval_op(al_car(Ops), Env, ModData, Valtypes),
            case (Ok =:= nil orelse Ok =:= []) of
                true -> {values, nil, V};
                false -> xaire_eval_ops_loop(al_cdr(Ops), Env, ModData, Valtypes, al_cons(V, Acc))
            end
    end.

%% Build the common zero-, one- and two-operand lists directly, preserving left-to-right traps.
% local
% -spec xaire_eval_ops(xaae_any_list(), xaae_env_map(), xaae_str_map(), xaae_str_map()) -> any().
xaire_eval_ops(Ops, Env, ModData, Valtypes) ->
    case (Ops =:= nil orelse Ops =:= []) of
        true -> {values, true, nil};
        false ->
            {values, Ok, A} = xaire_eval_op(al_car(Ops), Env, ModData, Valtypes),
            case (Ok =:= nil orelse Ok =:= []) of
                true -> {values, nil, A};
                false ->
                    Rest = al_cdr(Ops),
                    case (Rest =:= nil orelse Rest =:= []) of
                        true -> {values, true, [A]};
                        false ->
                            {values, Ok2, B} = xaire_eval_op(al_car(Rest), Env, ModData, Valtypes),
                            case (Ok2 =:= nil orelse Ok2 =:= []) of
                                true -> {values, nil, B};
                                false ->
                                    Tail = al_cdr(Rest),
                                    case (Tail =:= nil orelse Tail =:= []) of
                                        true -> {values, true, [A, B]};
                                        false -> xaire_eval_ops_loop(Tail, Env, ModData, Valtypes, [B, A])
                                    end
                            end
                    end
            end
    end.

%% Determines an operand's static AIR type from `valtypes` (or immediate tag) for width-sensitive ops like `l.sext`/`l.store`.
% -spec xaire_op_val_type(xaae_any_list(), xaae_str_map()) -> any().
xaire_op_val_type(Op, Valtypes) ->
    Tag = al_car(Op),
    case (Tag =:= var) of
        true -> al_map_get_or(Valtypes, al_nth(1, Op), "val");
        false -> case (Tag =:= 'imm-i') of
            true -> "i64";
            false -> case (Tag =:= 'imm-f') of
                true -> "f64";
                false -> "val"
            end
        end
    end.

%% Binds all parameter names to argument values in parallel before fact checks so cross-param `(len-of ...)` sees new bindings.
% local
% -spec xaire_bind_params_env(xaae_any_list(), xaae_any_list(), xaae_env_map(), string()) -> any().
xaire_bind_params_env(Params, Vals, Env, Ctx) ->
    case ((Params =:= nil orelse Params =:= []) andalso (Vals =:= nil orelse Vals =:= [])) of
        true -> {values, true, Env};
        false -> case ((Params =:= nil orelse Params =:= []) orelse (Vals =:= nil orelse Vals =:= [])) of
            true -> {values, nil, [trap, "arity", (Ctx ++ ": parameter arity mismatch")]};
            false -> xaire_bind_params_env(
                al_cdr(Params),
                al_cdr(Vals),
                al_put(Env, al_nth(0, al_car(Params)), al_car(Vals)),
                Ctx
            )
        end
    end.

%% Runs `--check-facts` assertions on every parameter after the full parameter environment has been bound.
% -spec xaire_check_params_facts(xaae_any_list(), xaae_env_map(), xaae_gen_set(), xaae_mem_map(), string()) -> any().
xaire_check_params_facts(Params, Env, DeadGens, Mem, Ctx) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> {values, true, nil};
        false ->
            P = al_car(Params),
            Nm = al_nth(0, P),
            Facts = al_nth(2, P),
            case (Facts =:= nil orelse Facts =:= []) of
                true -> xaire_check_params_facts(al_cdr(Params), Env, DeadGens, Mem, Ctx);
                false ->
                    {values, Ok, Err} = xaire_check_facts_list(maps:get(Nm, Env, nil), Facts, Env, DeadGens, Mem, (Ctx ++ " param " ++ Nm)),
                    case (Ok =:= nil orelse Ok =:= []) of
                        true -> {values, nil, Err};
                        false -> xaire_check_params_facts(al_cdr(Params), Env, DeadGens, Mem, Ctx)
                    end
            end
    end.

%% Binds function or block parameters with arity checking and optional `--check-facts` verification.
% -spec xaire_bind_params_loop(xaae_any_list(), xaae_any_list(), xaae_env_map(), boolean(), xaae_gen_set(), xaae_mem_map(), string()) -> any().
xaire_bind_params_loop(Params, Vals, Env, ChkFacts, DeadGens, Mem, Ctx) ->
    {values, Ok, Nenv} = xaire_bind_params_env(Params, Vals, Env, Ctx),
    case (Ok =:= nil orelse Ok =:= []) of
        true -> {values, nil, Nenv};
        false -> case (ChkFacts =:= nil orelse ChkFacts =:= []) of
            true -> {values, true, Nenv};
            false -> {values, Ok2, Err} = xaire_check_params_facts(Params, Nenv, DeadGens, Mem, Ctx),
            case (Ok2 =:= nil orelse Ok2 =:= []) of
                true -> {values, nil, Err};
                false -> {values, true, Nenv}
            end
        end
    end.

%% Binds instruction SSA destinations to result values and checks trailing `(facts ...)` on dst0 only.
% local
% -spec xaire_bind_dsts_loop(xaae_any_list(), xaae_any_list(), xaae_env_map(), xaae_any_list(), boolean(), xaae_gen_set(), xaae_mem_map(), string()) -> any().
xaire_bind_dsts_loop(Dsts, Vals, Env, Facts, ChkFacts, DeadGens, Mem, Ctx) ->
    case (Dsts =:= nil orelse Dsts =:= []) of
        true -> {values, true, Env};
        false -> case (Vals =:= nil orelse Vals =:= []) of
            true -> {values, nil, [trap, "arity", (Ctx ++ ": missing return value")]};
            false -> D = al_car(Dsts),
            Nm = al_car(D),
            V = al_car(Vals),
            Env1 = al_put(Env, Nm, V),
            Rest = al_cdr(Dsts),
            case (al_truthy(ChkFacts) andalso (not (Facts =:= nil orelse Facts =:= []))) of
                true -> {values, Ok, Err} = xaire_check_facts_list(V, Facts, Env1, DeadGens, Mem, (Ctx ++ " dst " ++ Nm)),
                case (Ok =:= nil orelse Ok =:= []) of
                    true -> {values, nil, Err};
                    false -> case (Rest =:= nil orelse Rest =:= []) of
                        true -> {values, true, Env1};
                        false -> xaire_bind_dsts_loop(Rest, al_cdr(Vals), Env1, nil, ChkFacts, DeadGens, Mem, Ctx)
                    end
                end;
                false -> case (Rest =:= nil orelse Rest =:= []) of
                    true -> {values, true, Env1};
                    false -> xaire_bind_dsts_loop(Rest, al_cdr(Vals), Env1, nil, ChkFacts, DeadGens, Mem, Ctx)
                end
            end
        end
    end.

%% Evaluates edge arguments, binds target block parameters (with parallel swap semantics), and transfers control.
% -spec xaire_jump_to_blk(xaae_state(), xaae_any_list(), string(), xaae_any_list()) -> any().
xaire_jump_to_blk(St, Fn, Bname, EdgeArgOps) ->
    BlkMap = al_nth(4, Fn),
    Tblk = maps:get(Bname, BlkMap, nil),
    case (Tblk =:= nil orelse Tblk =:= []) of
        true -> {values, nil, [trap, "user", ("unknown block: " ++ Bname)]};
        false ->
            Env = xaire_st_env(St),
            Vt = al_nth(6, Fn),
            Mdata = xaire_st_data(St),
            {values, Ok, Eargs} = xaire_eval_ops(EdgeArgOps, Env, Mdata, Vt),
            case (Ok =:= nil orelse Ok =:= []) of
                true -> {values, nil, Eargs};
                false ->
                    {values, Ok2, Nenv} = xaire_bind_params_loop(
                        al_nth(2, Tblk),
                        Eargs,
                        Env,
                        xaire_st_chkf(St),
                        xaire_st_dgen(St),
                        xaire_st_mem(St),
                        (al_nth(1, Fn) ++ ":" ++ Bname)
                    ),
                    case (Ok2 =:= nil orelse Ok2 =:= []) of
                        true -> {values, nil, Nenv};
                        false -> {values, true, xaire_st_with_pc(St, Fn, Tblk, 0, Nenv)}
                    end
            end
    end.

%% Pops any stale `h.catch.enter` entries owned by frames deeper than the returning frame id.
% -spec xaire_drop_catches_for_frame(xaae_any_list(), integer()) -> xaae_any_list().
xaire_drop_catches_for_frame(Kstk, Rfid) ->
    case (Kstk =:= nil orelse Kstk =:= []) of
        true -> nil;
        false -> case (al_nth(0, al_car(Kstk)) > Rfid) of
            true -> xaire_drop_catches_for_frame(al_cdr(Kstk), Rfid);
            false -> Kstk
        end
    end.

%% Unwinds the arena stack down to a saved catch depth, marking all unwound arena generations dead.
% -spec xaire_unwind_arenas_to(xaae_arena_stack(), integer(), xaae_gen_set()) -> {xaae_arena_stack(), xaae_gen_set()}.
xaire_unwind_arenas_to(Astk, TargetDepth, Dgen) ->
    case (xaire_list_len(Astk) =< TargetDepth) of
        true -> al_cons(Astk, Dgen);
        false -> xaire_unwind_arenas_to(al_cdr(Astk), TargetDepth, al_put(Dgen, al_car(al_car(Astk)), true))
    end.

%% Tail-recursive 56-bit polynomial hash loop used to synthesize non-aliasing pseudo-addresses.
% -spec xaire_str_hash56_loop(string(), integer(), integer(), integer()) -> integer().
xaire_str_hash56_loop(S, I, N, H) ->
    case (I >= N) of
        true -> (1 + al_mod(H, 72057594037927935));
        false ->
            xaire_str_hash56_loop(
                S,
                al_wrap((I + 1)),
                N,
                al_mod(((H * 131) + (al_at(S, I) + 1)), 72057594037927936)
            )
    end.

%% Computes a deterministic nonzero 56-bit hash for `l.val.bits` and `l.sym.addr` synthetic pointers.
% -spec xaire_str_hash56(string()) -> integer().
xaire_str_hash56(S) ->
    xaire_str_hash56_loop(S, 0, al_len(S), 2166136261).

%% Share boxed f64 arithmetic between AIR-H instructions and AIR-L runtime fallbacks.
% -spec xaire_boxed_f64_binop(string(), float(), float(), xaae_arena_stack()) -> any().
xaire_boxed_f64_binop(Op, A, B, Astk) ->
    xaire_wrap_arena(
        case ((Op =:= "h.add") orelse (Op =:= "rt_add2") orelse (Op =:= "rt_b_add")) of
            true -> (A + B);
            false -> case ((Op =:= "h.sub") orelse (Op =:= "rt_sub2") orelse (Op =:= "rt_b_sub")) of
                true -> (A - B);
                false -> case ((Op =:= "h.mul") orelse (Op =:= "rt_mul2") orelse (Op =:= "rt_b_mul")) of
                    true -> (A * B);
                    false -> (A / B)
                end
            end
        end,
        Astk
    ).

%% Share the IEEE ordered comparisons admitted by the dynamic numeric operations.
% -spec xaire_boxed_f64_cmp(string(), float(), float()) -> boolean().
xaire_boxed_f64_cmp(Op, A, B) ->
    case ((Op =:= "h.lt") orelse (Op =:= "rt_b_lt")) of
        true -> (A < B);
        false -> case ((Op =:= "h.gt") orelse (Op =:= "rt_b_gt")) of
            true -> (A > B);
            false -> (A == B)
        end
    end.

%% Map a later direct-fold step's slow path (`rt_add2_fold`, `rt_sub2_fold`, `rt_mul2_fold`) to its binary routine:
%% both trap on a mixed f64/non-f64 pair (only the native diagnostic text differs), so they share one implementation.
% -spec xaire_rt_fold_base(string()) -> string().
xaire_rt_fold_base(Rname) ->
    case (Rname =:= "rt_add2_fold") of
        true -> "rt_add2";
        false -> case (Rname =:= "rt_sub2_fold") of
            true -> "rt_sub2";
            false -> case (Rname =:= "rt_mul2_fold") of
                true -> "rt_mul2";
                false -> Rname
            end
        end
    end.

%% Implements runtime numeric binary routines (`rt_add2`, `rt_b_add`, etc.) with BigInt arena wrapping and div0 traps.
% -spec xaire_rt_num_binop(string(), xaae_any_list(), xaae_gen_set(), xaae_arena_stack(), xaae_mem_map()) -> any().
xaire_rt_num_binop(Rname, Vals, Dgen, Astk, Mem) ->
    case (not (xaire_list_len(Vals) == 2)) of
        true -> {values, nil, [trap, "arity", (Rname ++ " expects 2 args")]};
        false ->
            {values, Ok1, A} = xaire_deref_mem(al_nth(0, Vals), Dgen, Mem),
            case (Ok1 =:= nil orelse Ok1 =:= []) of
                true -> {values, nil, A};
                false ->
                    {values, Ok2, B} = xaire_deref_mem(al_nth(1, Vals), Dgen, Mem),
                    case (Ok2 =:= nil orelse Ok2 =:= []) of
                        true -> {values, nil, B};
                        false -> case (is_number(A) andalso is_number(B)) of
                            true -> case (((Rname =:= "rt_div2") orelse (Rname =:= "rt_mod2")) andalso (B == 0)) of
                                true -> {values, nil, [trap, "div0", (Rname ++ ": division by zero")]};
                                false -> R = case ((Rname =:= "rt_add2") orelse (Rname =:= "rt_b_add")) of
                                    true -> (A + B);
                                    false -> case ((Rname =:= "rt_sub2") orelse (Rname =:= "rt_b_sub")) of
                                        true -> (A - B);
                                        false -> case ((Rname =:= "rt_mul2") orelse (Rname =:= "rt_b_mul")) of
                                            true -> (A * B);
                                            false -> case (Rname =:= "rt_div2") of
                                                true -> al_div(A, B);
                                                false -> al_mod(A, B)
                                            end
                                        end
                                    end
                                end,
                                {values, true, [
    case al_truthy(xaire_fixnum_p(R)) of
        true -> R;
        false -> xaire_wrap_arena(R, Astk)
    end
]}
                            end;
                            false -> case (is_float(A) andalso is_float(B) andalso (not (Rname =:= "rt_mod2"))) of
                                true -> {values, true, [xaire_boxed_f64_binop(Rname, A, B, Astk)]};
                                false -> {values, nil, [trap, "type", (Rname ++ " expects matching numbers")]}
                            end
                        end
                    end
            end
    end.

%% Implements runtime numeric comparisons (`rt_b_lt`..`rt_b_num_eq`) over matching integers or f64s.
% -spec xaire_rt_num_cmp(string(), xaae_any_list(), xaae_gen_set(), xaae_mem_map()) -> any().
xaire_rt_num_cmp(Rname, Vals, Dgen, Mem) ->
    case (not (xaire_list_len(Vals) == 2)) of
        true -> {values, nil, [trap, "arity", (Rname ++ " expects 2 args")]};
        false ->
            {values, Ok1, A} = xaire_deref_mem(al_nth(0, Vals), Dgen, Mem),
            case (Ok1 =:= nil orelse Ok1 =:= []) of
                true -> {values, nil, A};
                false ->
                    {values, Ok2, B} = xaire_deref_mem(al_nth(1, Vals), Dgen, Mem),
                    case (Ok2 =:= nil orelse Ok2 =:= []) of
                        true -> {values, nil, B};
                        false -> case (is_number(A) andalso is_number(B)) of
                            true -> Res = case (Rname =:= "rt_b_lt") of
                                true -> (A < B);
                                false -> case (Rname =:= "rt_b_le") of
                                    true -> (A =< B);
                                    false -> case (Rname =:= "rt_b_gt") of
                                        true -> (A > B);
                                        false -> case (Rname =:= "rt_b_ge") of
                                            true -> (A >= B);
                                            false -> (A == B)
                                        end
                                    end
                                end
                            end,
                            {values, true, [
    case al_truthy(Res) of
        true -> true;
        false -> nil
    end
]};
                            false -> case (is_float(A) andalso
                                is_float(B) andalso
                                (not ((Rname =:= "rt_b_le") orelse (Rname =:= "rt_b_ge")))) of
                                true -> {values, true, [
    case al_truthy(xaire_boxed_f64_cmp(Rname, A, B)) of
        true -> true;
        false -> nil
    end
]};
                                false -> {values, nil, [trap, "type", (Rname ++ " expects matching numbers")]}
                            end
                        end
                    end
            end
    end.

%% Dereferences and bounds-checks `(str/slice, i, j)` arguments for `rt_slice_chk` and `rt_str_range_*` routines.
% -spec xaire_check_str_range(any(), any(), any(), xaae_gen_set(), string()) -> any().
xaire_check_str_range(SOp, IOp, JOp, Dgen, Opname) ->
    {values, Ok1, Ds} = xaire_deref(SOp, Dgen),
    case (Ok1 =:= nil orelse Ok1 =:= []) of
        true -> {values, nil, Ds};
        false -> case (not (is_list(Ds) orelse al_truthy(slicep(Ds)))) of
            true -> {values, nil, [trap, "type", (Opname ++ ": expected string or slice")]};
            false -> S0 = case al_truthy(slicep(Ds)) of
                true -> slice_to_string(Ds);
                false -> Ds
            end,
            Slen = al_len(S0),
            {values, Ok2, Di} = xaire_deref(IOp, Dgen),
            case (Ok2 =:= nil orelse Ok2 =:= []) of
                true -> {values, nil, Di};
                false ->
                    {values, Ok3, Dj} = xaire_deref(JOp, Dgen),
                    case (Ok3 =:= nil orelse Ok3 =:= []) of
                        true -> {values, nil, Dj};
                        false -> case ((not al_truthy(xaire_fixnum_p(Di))) orelse
                            (not al_truthy(xaire_fixnum_p(Dj))) orelse
                            (Di < 0) orelse
                            (Di > Dj) orelse
                            (Dj > Slen)) of
                            true -> {values, nil, [trap, "bounds", (Opname ++ ": range out of bounds")]};
                            false -> {values, true, [S0, Di, Dj]}
                        end
                    end
            end
        end
    end.

%% Extracts total allocation byte size from the upper bits of an AIR-L heap object's header word.
% -spec xaire_href_totb(any(), xaae_mem_map()) -> any().
xaire_href_totb(Addr, Mem) ->
    W = maps:get(Addr, Mem, nil),
    case al_truthy(xaire_tag_head_p(W, wraw)) of
        true -> al_div(al_nth(1, W), 256);
        false -> case is_number(W) of
            true -> al_div(W, 256);
            false -> 0
        end
    end.

%% Reads all boxed `val` elements of a tag-5 heap vector href (header kind 104) into a host list.
% -spec xaire_href_vec_to_list(xaae_mem_map(), any(), integer(), integer(), xaae_any_list()) -> xaae_any_list().
xaire_href_vec_to_list(Mem, Addr, I, N, Acc) ->
    case (I >= N) of
        true -> lists:reverse(Acc);
        false ->
            xaire_href_vec_to_list(
                Mem,
                Addr,
                al_wrap((I + 1)),
                N,
                al_cons(xaire_mem_load(Mem, ((Addr + 16) + (I * 8)), "val"), Acc)
            )
    end.

%% Unboxes an f64 from a host float, integer, tag-5 kind-216 heap f64 href, or tag-6 heap BigInt href.
% -spec xaire_rt_unbox_f64(any(), xaae_gen_set(), xaae_mem_map()) -> any().
xaire_rt_unbox_f64(V, Dgen, Mem) ->
    {values, Okd, Dv} = xaire_deref(V, Dgen),
    case (Okd =:= nil orelse Okd =:= []) of
        true -> {values, nil, Dv};
        false -> case is_float(Dv) of
            true -> {values, true, Dv};
            false -> case is_number(Dv) of
                true -> {values, true, al_f64(Dv)};
                false -> case (al_truthy(xaire_tag_head_p(Dv, 'xaire-href')) andalso (al_nth(2, Dv) == 5)) of
                    true -> Hk = xaire_href_hdr_kind(al_nth(1, Dv), Mem),
                    case (is_number(Hk) andalso (Hk == 216)) of
                        true -> {values, true, xaire_unwrap_f64(xaire_mem_load(Mem, (al_nth(1, Dv) + 8), "f64"))};
                        false -> {values, nil, [trap, "type", "expected f64 or number"]}
                    end;
                    false -> case (al_truthy(xaire_tag_head_p(Dv, 'xaire-href')) andalso (al_nth(2, Dv) == 6)) of
                        true -> Iv = xaire_href_bigint_val(al_nth(1, Dv), Mem),
                        case is_number(Iv) of
                            true ->
                                Sign = xaire_unwrap_int(xaire_mem_load(Mem, (al_nth(1, Dv) + 8), "i64")),
                                {values, true, case ((Iv == 0) andalso is_number(Sign) andalso (Sign < 0)) of
    true -> xaire_f64_neg_zero();
    false -> al_f64(Iv)
end};
                            false -> {values, nil, [trap, "type", "expected f64 or number"]}
                        end;
                        false -> {values, nil, [trap, "type", "expected f64 or number"]}
                    end
                end
            end
        end
    end.

%% Dereferences an index argument and requires a 61-bit fixnum (or raw i64), rejecting BigInts and non-integers.
% -spec xaire_req_fixnum(any(), xaae_gen_set(), string()) -> any().
xaire_req_fixnum(V, Dgen, Opname) ->
    {values, Ok, Dv} = xaire_deref(V, Dgen),
    case (Ok =:= nil orelse Ok =:= []) of
        true -> {values, nil, Dv};
        false -> case al_truthy(xaire_tag_head_p(Dv, 'xaire-i64')) of
            true -> {values, true, al_nth(1, Dv)};
            false -> case al_truthy(xaire_fixnum_p(Dv)) of
                true -> {values, true, Dv};
                false -> {values, nil, [trap, "type", (Opname ++ ": index must be fixnum")]}
            end
        end
    end.

%% Evaluate string-find with the same index boundaries as the native runtime.
% -spec xaire_rt_string_find(xaae_any_list(), xaae_gen_set()) -> any().
xaire_rt_string_find(Vals, Dgen) ->
    case (not (xaire_list_len(Vals) == 3)) of
        true -> {values, nil, [trap, "arity", "rt_b_string_find expects 3 args"]};
        false ->
            {values, Okh, Hay} = xaire_deref(al_nth(0, Vals), Dgen),
            case (Okh =:= nil orelse Okh =:= []) of
                true -> {values, nil, Hay};
                false ->
                    {values, Okn, Needle} = xaire_deref(al_nth(1, Vals), Dgen),
                    case (Okn =:= nil orelse Okn =:= []) of
                        true -> {values, nil, Needle};
                        false -> case (not (is_list(Hay) andalso is_list(Needle))) of
                            true -> {values, nil, [trap, "type", "rt_b_string_find expects strings"]};
                            false -> {values, Oki, Start} = xaire_req_fixnum(al_nth(2, Vals), Dgen, "rt_b_string_find"),
                            case (Oki =:= nil orelse Oki =:= []) of
                                true -> {values, nil, Start};
                                false -> case (Start > al_len(Hay)) of
                                    true -> {values, true, [-1]};
                                    false -> From = case (Start < 0) of
                                        true -> 0;
                                        false -> Start
                                    end,
                                    {values, true, [string_find(Hay, Needle, From)]}
                                end
                            end
                        end
                    end
            end
    end.

%% Wraps a negative string index by adding length and clamps the result into [0, slen] for `rt_b_substring`.
% -spec xaire_clamp_str_idx(integer(), integer()) -> integer().
xaire_clamp_str_idx(Idx, Slen) ->
    I1 = case (Idx < 0) of
        true -> (Idx + Slen);
        false -> Idx
    end,
    case (I1 < 0) of
        true -> 0;
        false -> case (I1 > Slen) of
            true -> Slen;
            false -> I1
        end
    end.

%% Tail-recursively indexes a list (host pairs or tag-1 hrefs) for `rt_b_nth`, returning nil past the end.
% -spec xaire_rt_nth_loop(integer(), any(), xaae_gen_set(), xaae_mem_map()) -> any().
xaire_rt_nth_loop(I, Xs, Dgen, Mem) ->
    {values, Ok, Dv} = xaire_deref_mem(Xs, Dgen, Mem),
    case (Ok =:= nil orelse Ok =:= []) of
        true -> {values, nil, Dv};
        false -> case ((is_list(Dv) andalso Dv =/= []) andalso
            (not al_truthy(xaire_raw_p(Dv))) andalso
            (not al_truthy(xaire_special_val_p(Dv)))) of
            true -> case (I == 0) of
                true -> {values, true, [al_car(Dv)]};
                false -> xaire_rt_nth_loop((I - 1), al_cdr(Dv), Dgen, Mem)
            end;
            false -> {values, true, [nil]}
        end
    end.

%% Tail-recursively reverses a list (host pairs or tag-1 hrefs) stopping at any non-pair, matching `rt_b_reverse`.
% -spec xaire_rt_reverse_loop(any(), xaae_any_list(), xaae_gen_set(), xaae_mem_map()) -> any().
xaire_rt_reverse_loop(Xs, Acc, Dgen, Mem) ->
    {values, Ok, Dv} = xaire_deref_mem(Xs, Dgen, Mem),
    case (Ok =:= nil orelse Ok =:= []) of
        true -> {values, nil, Dv};
        false -> case ((is_list(Dv) andalso Dv =/= []) andalso
            (not al_truthy(xaire_raw_p(Dv))) andalso
            (not al_truthy(xaire_special_val_p(Dv)))) of
            true -> xaire_rt_reverse_loop(al_cdr(Dv), al_cons(al_car(Dv), Acc), Dgen, Mem);
            false -> {values, true, Acc}
        end
    end.

%% Converts an f64 to a signed 64-bit integer with exact IEEE-754 range checks matching `rt_b_f64_to_int`.
% -spec xaire_rt_f64_to_int(float(), xaae_arena_stack()) -> any().
xaire_rt_f64_to_int(Fv, Astk) ->
    Bits = xaire_f64_to_bits(Fv),
    AbsBits = al_mod(Bits, xaire_i64_half()),
    case (AbsBits >= 4890909195324358656) of
        true -> case (Bits == 14114281232179134464) of
            true -> {values, true, [xaire_wrap_arena(xaire_i64_min(), Astk)]};
            false -> {values, nil, [trap, "overflow", "f64->int: value is NaN, infinite, or outside the 64-bit integer range"]}
        end;
        false -> Iv = trunc(Fv),
        {values, true, [
    case al_truthy(xaire_fixnum_p(Iv)) of
        true -> Iv;
        false -> xaire_wrap_arena(Iv, Astk)
    end
]}
    end.

%% Resolve packed-vector, slice and builder entries to the trusted host builtins and their arities.
% -spec xaire_packed_rt_spec(string()) -> any().
xaire_packed_rt_spec(Rname) ->
    case Rname of
        "rt_b_i64_vec_from_list" -> al_cons(1, 'i64-vec-from-list');
        "rt_b_i64_vec_make" -> al_cons(2, 'i64-vec-make');
        "rt_b_i64_vecp" -> al_cons(1, 'i64-vecp');
        "rt_b_i64_vec_len" -> al_cons(1, 'i64-vec-len');
        "rt_b_i64_vec_ref" -> al_cons(2, 'i64-vec-ref');
        AlCase_1 when AlCase_1 =:= "rt_b_i64_vec_set"; AlCase_1 =:= "rt_fbip_i64_vec_set" -> al_cons(3, 'i64-vec-set');
        "rt_b_i64_vec_sum" -> al_cons(1, 'i64-vec-sum');
        "rt_b_f64_vec_from_list" -> al_cons(1, 'f64-vec-from-list');
        "rt_b_f64_vecp" -> al_cons(1, 'f64-vecp');
        "rt_b_f64_vec_len" -> al_cons(1, 'f64-vec-len');
        "rt_b_f64_vec_ref" -> al_cons(2, 'f64-vec-ref');
        AlCase_2 when AlCase_2 =:= "rt_b_f64_vec_set"; AlCase_2 =:= "rt_fbip_f64_vec_set" -> al_cons(3, 'f64-vec-set');
        "rt_b_f64_vec_sum" -> al_cons(1, 'f64-vec-sum');
        "rt_b_f64_vec_dot" -> al_cons(2, 'f64-vec-dot');
        "rt_b_f64_vec_add" -> al_cons(2, 'f64-vec-add');
        "rt_b_f64_vec_mul" -> al_cons(2, 'f64-vec-mul');
        "rt_b_f64_vec_scale" -> al_cons(2, 'f64-vec-scale');
        AlCase_3 when AlCase_3 =:= "rt_b_f64_vec_axpy"; AlCase_3 =:= "rt_fbip_f64_vec_axpy" -> al_cons(3, 'f64-vec-axpy');
        "rt_b_f32_vec_from_list" -> al_cons(1, 'f32-vec-from-list');
        "rt_b_f32_vec_make" -> al_cons(2, 'f32-vec-make');
        "rt_b_f32_vecp" -> al_cons(1, 'f32-vecp');
        "rt_b_f32_vec_len" -> al_cons(1, 'f32-vec-len');
        "rt_b_f32_vec_ref" -> al_cons(2, 'f32-vec-ref');
        AlCase_4 when AlCase_4 =:= "rt_b_f32_vec_set"; AlCase_4 =:= "rt_fbip_f32_vec_set" -> al_cons(3, 'f32-vec-set');
        "rt_b_f32_vec_sum" -> al_cons(1, 'f32-vec-sum');
        "rt_b_f32_vec_dot" -> al_cons(2, 'f32-vec-dot');
        "rt_b_f32_vec_add" -> al_cons(2, 'f32-vec-add');
        "rt_b_f32_vec_scale" -> al_cons(2, 'f32-vec-scale');
        "rt_b_i32_vec_from_list" -> al_cons(1, 'i32-vec-from-list');
        "rt_b_i32_vec_make" -> al_cons(2, 'i32-vec-make');
        "rt_b_i32_vecp" -> al_cons(1, 'i32-vecp');
        "rt_b_i32_vec_len" -> al_cons(1, 'i32-vec-len');
        "rt_b_i32_vec_ref" -> al_cons(2, 'i32-vec-ref');
        AlCase_5 when AlCase_5 =:= "rt_b_i32_vec_set"; AlCase_5 =:= "rt_fbip_i32_vec_set" -> al_cons(3, 'i32-vec-set');
        "rt_b_i32_vec_sum" -> al_cons(1, 'i32-vec-sum');
        "rt_b_i32_vec_dot" -> al_cons(2, 'i32-vec-dot');
        "rt_b_i32_vec_add" -> al_cons(2, 'i32-vec-add');
        "rt_b_u8_vec_from_list" -> al_cons(1, 'u8-vec-from-list');
        "rt_b_u8_vec_make" -> al_cons(2, 'u8-vec-make');
        "rt_b_u8_vecp" -> al_cons(1, 'u8-vecp');
        "rt_b_u8_vec_len" -> al_cons(1, 'u8-vec-len');
        "rt_b_u8_vec_ref" -> al_cons(2, 'u8-vec-ref');
        AlCase_6 when AlCase_6 =:= "rt_b_u8_vec_set"; AlCase_6 =:= "rt_fbip_u8_vec_set" -> al_cons(3, 'u8-vec-set');
        "rt_b_u8_vec_sum" -> al_cons(1, 'u8-vec-sum');
        "rt_b_u8_vec_find" -> al_cons(3, 'u8-vec-find');
        "rt_b_slice" -> al_cons(3, slice);
        "rt_b_slicep" -> al_cons(1, slicep);
        "rt_b_slice_len" -> al_cons(1, 'slice-len');
        "rt_b_slice_ref" -> al_cons(2, 'slice-ref');
        "rt_b_slice_to_string" -> al_cons(1, 'slice-to-string');
        "rt_b_slice_to_symbol" -> al_cons(1, 'slice-to-symbol');
        "rt_b_slice_eq" -> al_cons(2, 'slice-eq');
        "rt_b_strbuf_new" -> al_cons(1, 'strbuf-new');
        "rt_b_strbuf_len" -> al_cons(1, 'strbuf-len');
        "rt_b_strbuf_to_str" -> al_cons(1, 'strbuf-to-str');
        AlCase_7 when AlCase_7 =:= "rt_b_strbuf_push_byte"; AlCase_7 =:= "rt_fbip_strbuf_push_byte" -> al_cons(2, 'strbuf-push-byte!');
        AlCase_8 when AlCase_8 =:= "rt_b_strbuf_push_str"; AlCase_8 =:= "rt_fbip_strbuf_push_str" -> al_cons(2, 'strbuf-push-str!');
        AlCase_9 when AlCase_9 =:= "rt_b_strbuf_push_slice"; AlCase_9 =:= "rt_fbip_strbuf_push_slice" -> al_cons(4, 'strbuf-push-slice!');
        AlCase_10 when AlCase_10 =:= "rt_b_strbuf_push_i64"; AlCase_10 =:= "rt_fbip_strbuf_push_i64" -> al_cons(2, 'strbuf-push-i64!');
        AlCase_11 when AlCase_11 =:= "rt_b_strbuf_clear"; AlCase_11 =:= "rt_fbip_strbuf_clear" -> al_cons(1, 'strbuf-clear!');
        _ -> nil
    end.

%% Check arena liveness before reifying a tag-1 heap cell or boxed lane from AIR-L memory.
% -spec xaire_packed_deref(any(), xaae_gen_set(), xaae_int_map(), xaae_mem_map()) -> any().
xaire_packed_deref(X, Dgen, Agen, Mem) ->
    {values, Ok, Dv} = xaire_deref_live_href(X, Dgen, Agen),
    case (Ok =:= nil orelse Ok =:= []) of
        true -> {values, nil, Dv};
        false -> xaire_deref_mem(Dv, Dgen, Mem)
    end.

%% Dismantle the VM list spine first (including AIR-L heap pairs); never send VM wrappers to the host builtin.
% -spec xaire_packed_list(any(), xaae_gen_set(), xaae_int_map(), xaae_mem_map(), xaae_any_list()) -> any().
xaire_packed_list(Xs, Dgen, Agen, Mem, Acc) ->
    {values, Ok, Dv} = xaire_packed_deref(Xs, Dgen, Agen, Mem),
    case (Ok =:= nil orelse Ok =:= []) of
        true -> {values, nil, Dv};
        false -> case (Dv =:= nil orelse Dv =:= []) of
            true -> {values, true, lists:reverse(Acc)};
            false -> case ((is_list(Dv) andalso Dv =/= []) andalso
                (not al_truthy(xaire_raw_p(Dv))) andalso
                (not al_truthy(xaire_special_val_p(Dv)))) of
                true -> xaire_packed_list(al_cdr(Dv), Dgen, Agen, Mem, al_cons(al_car(Dv), Acc));
                false -> {values, nil, [trap, "pair", "Expected pair"]}
            end
        end
    end.

%% Dereference argument values, reifying boxed f64 and preserving any VM arena-lifetime trap.
% -spec xaire_packed_args(xaae_any_list(), xaae_gen_set(), xaae_int_map(), xaae_mem_map(), xaae_any_list()) -> any().
xaire_packed_args(Xs, Dgen, Agen, Mem, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> {values, true, lists:reverse(Acc)};
        false ->
            {values, Ok, Dv} = xaire_packed_deref(al_car(Xs), Dgen, Agen, Mem),
            case (Ok =:= nil orelse Ok =:= []) of
                true -> {values, nil, Dv};
                false -> xaire_packed_args(al_cdr(Xs), Dgen, Agen, Mem, al_cons(Dv, Acc))
            end
    end.

%% Recover the native error type name for a virtual value passed to the host as a wrapper.
% local
% -spec xaire_virtual_type_name(any(), xaae_mem_map()) -> string() | nil.
xaire_virtual_type_name(V, Mem) ->
    case al_truthy(xaire_tag_head_p(V, 'xaire-clo')) of
        true -> "function";
        false -> case al_truthy(xaire_tag_head_p(V, 'xaire-struct')) of
            true -> case (al_nth(1, V) =:= "vec") of
                true -> "vec";
                false -> "struct"
            end;
            false -> case (al_truthy(xaire_tag_head_p(V, 'xaire-fut')) orelse
                al_truthy(xaire_tag_head_p(V, 'xaire-hamt-fallback'))) of
                true -> "object";
                false -> case al_truthy(xaire_tag_head_p(V, 'xaire-href')) of
                    true -> case al_nth(2, V) of
                        1 -> "pair";
                        2 -> "string";
                        3 -> "symbol";
                        4 -> "function";
                        6 -> "integer";
                        5 -> case xaire_href_hdr_kind(al_nth(1, V), Mem) of
                            56 -> "f64-vec";
                            72 -> "pid";
                            88 -> "f32-vec";
                            104 -> "vec";
                            AlCase_1 when AlCase_1 =:= 120; AlCase_1 =:= 152 -> "struct";
                            136 -> "i64-vec";
                            168 -> "map";
                            184 -> "i32-vec";
                            200 -> "slice";
                            216 -> "f64";
                            248 -> "u8-vec";
                            _ -> "object"
                        end;
                        _ -> "object"
                    end;
                    false -> nil
                end
            end
        end
    end.

%% Run a checked host builtin and translate its native error into a catchable interpreter trap.
% !caps: !try
% -spec xaire_packed_apply(string(), any(), xaae_any_list(), xaae_arena_stack(), xaae_mem_map()) -> any().
xaire_packed_apply(Rname, F, Args, Astk, Mem) ->
    R = al_try(fun() -> al_apply(F, Args) end),
    case (al_at(R, 0) =:= ok) of
        true ->
            V = al_at(R, 1),
            {values, true, [
    case ((V =:= nil orelse V =:= []) orelse is_atom(V) orelse al_truthy(xaire_fixnum_p(V))) of
        true -> V;
        false -> xaire_wrap_arena(V, Astk)
    end
]};
        false ->
            Raw = al_at(R, 1),
            N = case is_list(Raw) of
                true -> al_len(Raw);
                false -> 0
            end,
            Msg = case ((N > 0) andalso (al_at(Raw, al_wrap((N - 1))) =:= 10)) of
                true -> al_sub(Raw, 0, al_wrap((N - 1)));
                false -> Raw
            end,
            Kind = case ((Msg =:= "Index out of bounds") orelse
                (is_list(Msg) andalso
                    (al_len(Msg) >= 24) andalso
                    (al_sub(Msg, 0, 24) =:= "Vector size out of range"))) of
                true -> "bounds";
                false -> case (Msg =:= "Expected pair") of
                    true -> "pair";
                    false -> "type"
                end
            end,
            StrbufOp = case string_eq_at(Rname, 0, "rt_b_strbuf_") of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    string_eq_at(Rname, 0, "rt_fbip_strbuf_")
            end,
            Prefix = "strbuf: expected builder, got ",
            VirtualType = case (al_truthy(StrbufOp) andalso is_list(Msg) andalso al_truthy(string_eq_at(Msg, 0, Prefix))) of
                true -> xaire_virtual_type_name(al_car(Args), Mem);
                false -> nil
            end,
            {values, nil, [
    trap,
    Kind,
    case al_truthy(VirtualType) of
        true -> (Prefix ++ VirtualType ++ "\n");
        false -> case al_truthy(StrbufOp) of
            true -> Raw;
            false -> Msg
        end
    end
]}
    end.

%% Dispatch constructor and accessor calls through the same fallback for AIR-H, AIR-L and builtin closures.
% !caps: !try
% -spec xaire_call_packed_rt(string(), any(), xaae_any_list(), xaae_state()) -> any().
xaire_call_packed_rt(Rname, Spec, Vals, St) ->
    Argc = al_car(Spec),
    F = al_cdr(Spec),
    Dgen = xaire_st_dgen(St),
    Agen = xaire_st_agen(St),
    Mem = xaire_st_mem(St),
    Astk = xaire_st_astk(St),
    case (not (xaire_list_len(Vals) == Argc)) of
        true -> {values, nil, [trap, "arity", (Rname ++ " expects " ++ al_str(Argc) ++ " args")]};
        false -> case ((al_len(Rname) >= 10) andalso
            (al_sub(Rname, al_wrap((al_len(Rname) - 10)), al_len(Rname)) =:= "_from_list")) of
            true -> {values, Ok, Xs} = xaire_packed_list(al_car(Vals), Dgen, Agen, Mem, nil),
            case (Ok =:= nil orelse Ok =:= []) of
                true -> {values, nil, Xs};
                false ->
                    {values, Ok2, Elems} = xaire_packed_args(Xs, Dgen, Agen, Mem, nil),
                    case (Ok2 =:= nil orelse Ok2 =:= []) of
                        true -> {values, nil, Elems};
                        false -> xaire_packed_apply(Rname, F, [Elems], Astk, Mem)
                    end
            end;
            false -> {values, Ok_1, Args} = xaire_packed_args(Vals, Dgen, Agen, Mem, nil),
            case (Ok_1 =:= nil orelse Ok_1 =:= []) of
                true -> {values, nil, Args};
                false -> xaire_packed_apply(Rname, F, Args, Astk, Mem)
            end
        end
    end.

%% Recognize the same byte primitives from a direct runtime call or a first-class builtin closure.
% -spec xaire_byte_op(string()) -> any().
xaire_byte_op(Key) ->
    case Key of
        AlCase_1 when AlCase_1 =:= "bytes-byte"; AlCase_1 =:= "rt_b_bytes_byte" -> ["rt_b_bytes_byte", 1, byte];
        AlCase_2 when AlCase_2 =:= "bytes-u32"; AlCase_2 =:= "rt_b_bytes_u32" -> ["rt_b_bytes_u32", 1, u32];
        AlCase_3 when AlCase_3 =:= "bytes-u64"; AlCase_3 =:= "rt_b_bytes_u64" -> ["rt_b_bytes_u64", 1, u64];
        AlCase_4 when AlCase_4 =:= "bytes-concat"; AlCase_4 =:= "rt_b_bytes_concat" -> ["rt_b_bytes_concat", 1, concat];
        AlCase_5 when AlCase_5 =:= "bytes-u32-at"; AlCase_5 =:= "rt_b_bytes_u32_at" -> ["rt_b_bytes_u32_at", 2, 'u32-at', 4];
        AlCase_6 when AlCase_6 =:= "bytes-u64-at"; AlCase_6 =:= "rt_b_bytes_u64_at" -> ["rt_b_bytes_u64_at", 2, 'u64-at', 8];
        AlCase_7 when AlCase_7 =:= "bytes-i64-at"; AlCase_7 =:= "rt_b_bytes_i64_at" -> ["rt_b_bytes_i64_at", 2, 'i64-at', 8];
        AlCase_8 when AlCase_8 =:= "bytes-patch-u32"; AlCase_8 =:= "rt_b_bytes_patch_u32" -> ["rt_b_bytes_patch_u32", 3, patch, 4];
        AlCase_9 when AlCase_9 =:= "bytes-skip-ws"; AlCase_9 =:= "rt_b_bytes_skip_ws" -> ["rt_b_bytes_skip_ws", 2, ws];
        AlCase_10 when AlCase_10 =:= "bytes-scan-atom"; AlCase_10 =:= "rt_b_bytes_scan_atom" -> ["rt_b_bytes_scan_atom", 2, atom];
        AlCase_11 when AlCase_11 =:= "bytes-find-byte"; AlCase_11 =:= "rt_b_bytes_find_byte" -> ["rt_b_bytes_find_byte", 3, find];
        AlCase_12 when AlCase_12 =:= "bytes-find-byte-in"; AlCase_12 =:= "rt_b_bytes_find_byte_in" -> ["rt_b_bytes_find_byte_in", 4, 'find-in'];
        AlCase_13 when AlCase_13 =:= "bytes-find-json-special"; AlCase_13 =:= "rt_b_bytes_find_json_special" -> ["rt_b_bytes_find_json_special", 3, special];
        AlCase_14 when AlCase_14 =:= "bytes-skip-json-ws"; AlCase_14 =:= "rt_b_bytes_skip_json_ws" -> ["rt_b_bytes_skip_json_ws", 3, 'json-ws'];
        AlCase_15 when AlCase_15 =:= "bytes-write-file"; AlCase_15 =:= "rt_b_bytes_write_file" -> ["rt_b_bytes_write_file", 3, write];
        _ -> nil
    end.

%% Resolve the interpreted cons spine and each arena-wrapped string before concatenating.
% -spec xaire_byte_concat(any(), xaae_gen_set(), xaae_mem_map(), xaae_str_list()) -> any().
xaire_byte_concat(Xs, Dgen, Mem, Acc) ->
    {values, Ok, Rest} = xaire_deref_mem(Xs, Dgen, Mem),
    case (Ok =:= nil orelse Ok =:= []) of
        true -> {values, nil, Rest};
        false -> case (Rest =:= nil orelse Rest =:= []) of
            true -> {values, true, bytes_concat(lists:reverse(Acc))};
            false -> case ((not (is_list(Rest) andalso Rest =/= [])) orelse
                al_truthy(xaire_raw_p(Rest)) orelse
                al_truthy(xaire_special_val_p(Rest))) of
                true -> {values, nil, [trap, "type", "Expected pair"]};
                false -> {values, OkItem, Item} = xaire_deref_mem(al_car(Rest), Dgen, Mem),
                case (OkItem =:= nil orelse OkItem =:= []) of
                    true -> {values, nil, Item};
                    false -> case (not is_list(Item)) of
                        true -> {values, nil, [trap, "type", "Expected string"]};
                        false -> xaire_byte_concat(al_cdr(Rest), Dgen, Mem, al_cons(Item, Acc))
                    end
                end
            end
        end
    end.

%% Distinguish reader/patch range checks from scanner offsets (which clamp in the native primitive).
% -spec xaire_byte_indexed(atom(), any(), string(), xaae_any_list(), xaae_gen_set(), xaae_arena_stack(), xaae_mem_map()) -> any().
xaire_byte_indexed(Op, Width, Text, Args, Dgen, Astk, Mem) ->
    {values, Ok, I} = xaire_deref_mem(al_car(Args), Dgen, Mem),
    case (Ok =:= nil orelse Ok =:= []) of
        true -> {values, nil, I};
        false -> case ((not al_truthy(xaire_fixnum_p(I))) orelse
            (al_truthy(Width) andalso ((I < 0) orelse ((I + Width) > al_len(Text))))) of
            true -> {values, nil, [trap, "bounds", "Index out of bounds"]};
            false -> case (Op =:= ws) of
                true -> {values, true, [bytes_skip_ws(Text, I)]};
                false -> case (Op =:= atom) of
                    true -> {values, true, [bytes_scan_atom(Text, I)]};
                    false -> case (Op =:= patch) of
                        true -> {values, OkValue, N} = xaire_deref_mem(al_car(al_cdr(Args)), Dgen, Mem),
                        case (OkValue =:= nil orelse OkValue =:= []) of
                            true -> {values, nil, N};
                            false -> case (not is_number(N)) of
                                true -> {values, nil, [trap, "type", "Expected integer"]};
                                false -> {values, true, [xaire_wrap_arena(bytes_patch_u32(Text, I, al_mod(N, 4294967296)), Astk)]}
                            end
                        end;
                        false -> case ((Op =:= 'find-in') orelse (Op =:= special) orelse (Op =:= 'json-ws')) of
                            true -> {values, OkEnd, End} = xaire_deref_mem(al_car(al_cdr(Args)), Dgen, Mem),
                            case (OkEnd =:= nil orelse OkEnd =:= []) of
                                true -> {values, nil, End};
                                false -> case (not al_truthy(xaire_fixnum_p(End))) of
                                    true -> {values, nil, [trap, "bounds", "Index out of bounds"]};
                                    false -> case (Op =:= special) of
                                        true -> {values, true, [bytes_find_json_special(Text, I, End)]};
                                        false -> case (Op =:= 'json-ws') of
                                            true -> {values, true, [bytes_skip_json_ws(Text, I, End)]};
                                            false -> {values, OkByte, N_1} = xaire_deref_mem(al_nth(2, Args), Dgen, Mem),
                                            case (OkByte =:= nil orelse OkByte =:= []) of
                                                true -> {values, nil, N_1};
                                                false -> case (not al_truthy(xaire_fixnum_p(N_1))) of
                                                    true -> {values, nil, [trap, "bounds", "Index out of bounds"]};
                                                    false -> {values, true, [bytes_find_byte_in(Text, I, End, N_1)]}
                                                end
                                            end
                                        end
                                    end
                                end
                            end;
                            false -> case (Op =:= find) of
                                true -> {values, OkByte_1, N_2} = xaire_deref_mem(al_car(al_cdr(Args)), Dgen, Mem),
                                case (OkByte_1 =:= nil orelse OkByte_1 =:= []) of
                                    true -> {values, nil, N_2};
                                    false -> case (not al_truthy(xaire_fixnum_p(N_2))) of
                                        true -> {values, nil, [trap, "bounds", "Index out of bounds"]};
                                        false -> {values, true, [bytes_find_byte(Text, I, N_2)]}
                                    end
                                end;
                                false -> N_3 = case Op of
                                    'u32-at' -> bytes_u32_at(Text, I);
                                    'u64-at' -> bytes_u64_at(Text, I);
                                    _ -> bytes_i64_at(Text, I)
                                end,
                                {values, true, [
    case al_truthy(xaire_fixnum_p(N_3)) of
        true -> N_3;
        false -> xaire_wrap_arena(N_3, Astk)
    end
]}
                            end
                        end
                    end
                end
            end
        end
    end.

%% Interpret pure binary primitives without bypassing the interpreter's ban on host filesystem writes.
% -spec xaire_call_byte_op(xaae_any_list(), xaae_any_list(), xaae_state()) -> any().
xaire_call_byte_op(Spec, Args, St) ->
    Rname = al_car(Spec),
    Arity = al_nth(1, Spec),
    Op = al_nth(2, Spec),
    Dgen = xaire_st_dgen(St),
    Mem = xaire_st_mem(St),
    Astk = xaire_st_astk(St),
    case (not (xaire_list_len(Args) == Arity)) of
        true -> {values, nil, [trap, "arity", (Rname ++ " expects " ++ al_str(Arity) ++ " args")]};
        false -> case (Op =:= write) of
            true -> {values, nil, [trap, "cap", "bytes-write-file not permitted in interpreter"]};
            false -> case (Op =:= concat) of
                true -> {values, Ok, Text} = xaire_byte_concat(al_car(Args), Dgen, Mem, nil),
                case (Ok =:= nil orelse Ok =:= []) of
                    true -> {values, nil, Text};
                    false -> {values, true, [xaire_wrap_arena(Text, Astk)]}
                end;
                false -> case (Op =:= 'find-in') of
                    true -> {values, OkByte, N} = xaire_deref_mem(al_nth(3, Args), Dgen, Mem),
                    case (OkByte =:= nil orelse OkByte =:= []) of
                        true -> {values, nil, N};
                        false -> case (not al_truthy(xaire_fixnum_p(N))) of
                            true -> {values, nil, [trap, "bounds", "Index out of bounds"]};
                            false -> {values, Ok_1, V} = xaire_deref_mem(al_car(Args), Dgen, Mem),
                            case (Ok_1 =:= nil orelse Ok_1 =:= []) of
                                true -> {values, nil, V};
                                false -> case (not is_list(V)) of
                                    true -> {values, nil, [trap, "type", "Expected string"]};
                                    false -> xaire_byte_indexed(Op, al_nth(3, Spec), V, al_cdr(Args), Dgen, Astk, Mem)
                                end
                            end
                        end
                    end;
                    false -> {values, Ok_2, V_1} = xaire_deref_mem(al_car(Args), Dgen, Mem),
                    case (Ok_2 =:= nil orelse Ok_2 =:= []) of
                        true -> {values, nil, V_1};
                        false -> case (Arity == 1) of
                            true -> case (not is_number(V_1)) of
                                true -> {values, nil, [trap, "type", "Expected integer"]};
                                false ->
                                    Text_1 = case Op of
                                        byte -> bytes_byte(al_mod(V_1, 256));
                                        u32 -> bytes_u32(al_mod(V_1, 4294967296));
                                        _ -> bytes_u64(al_mod(V_1, 18446744073709551616))
                                    end,
                                    {values, true, [
    case (Op =:= byte) of
        true -> Text_1;
        false -> xaire_wrap_arena(Text_1, Astk)
    end
]}
                            end;
                            false -> case (not is_list(V_1)) of
                                true -> {values, nil, [trap, "type", "Expected string"]};
                                false -> xaire_byte_indexed(Op, al_nth(3, Spec), V_1, al_cdr(Args), Dgen, Astk, Mem)
                            end
                        end
                    end
                end
            end
        end
    end.

%% Reads a runtime operand without following references past the lifetime of their arena.
% -spec xaire_deref_live_href(any(), xaae_gen_set(), xaae_int_map()) -> any().
xaire_deref_live_href(V, Dgen, Agen) ->
    {values, Ok, Dv} = xaire_deref(V, Dgen),
    case (al_truthy(Ok) andalso al_truthy(xaire_tag_head_p(Dv, 'xaire-href'))) of
        true ->
            {values, Okl, Res} = xaire_check_addr_live(al_nth(1, Dv), Dgen, Agen),
            case al_truthy(Okl) of
                true -> {values, true, Dv};
                false -> {values, nil, Res}
            end;
        false -> {values, Ok, Dv}
    end.

%% Recognizes a user pair after shallow dereferencing (including AIR-L heap cons cells).
% -spec xaire_rt_pair_p(any()) -> boolean().
xaire_rt_pair_p(V) ->
    ((is_list(V) andalso V =/= []) andalso
        (not al_truthy(xaire_raw_p(V))) andalso
        (not al_truthy(xaire_special_val_p(V)))).

%% Checks for a byte match using boxed source arguments and the public runtime errors.
% -spec xaire_rt_string_eq_at(xaae_any_list(), xaae_gen_set(), xaae_mem_map()) -> any().
xaire_rt_string_eq_at(Vals, Dgen, Mem) ->
    case (not (xaire_list_len(Vals) == 3)) of
        true -> {values, nil, [trap, "arity", "rt_b_string_eq_at expects 3 args"]};
        false ->
            {values, Ok1, S} = xaire_deref_mem(al_nth(0, Vals), Dgen, Mem),
            case (Ok1 =:= nil orelse Ok1 =:= []) of
                true -> {values, nil, S};
                false ->
                    {values, Ok2, I} = xaire_deref_mem(al_nth(1, Vals), Dgen, Mem),
                    case (Ok2 =:= nil orelse Ok2 =:= []) of
                        true -> {values, nil, I};
                        false ->
                            {values, Ok3, Pat} = xaire_deref_mem(al_nth(2, Vals), Dgen, Mem),
                            case (Ok3 =:= nil orelse Ok3 =:= []) of
                                true -> {values, nil, Pat};
                                false -> case ((not is_list(S)) orelse (not is_list(Pat))) of
                                    true -> {values, nil, [trap, "type", "Expected string\n"]};
                                    false -> case (not is_number(I)) of
                                        true -> {values, nil, [trap, "type", "Expected integer\n"]};
                                        false -> {values, true, [
    case al_truthy(xaire_fixnum_p(I)) of
        true ->
            case (I >= 0) of true -> string_eq_at(S, I, Pat); false -> nil end;
        false -> nil
    end
]}
                                    end
                                end
                            end
                    end
            end
    end.

%% Validates each cons cell and string independently, retaining the original first element for singleton joins.
% -spec xaire_rt_join_loop(any(), string(), xaae_gen_set(), xaae_mem_map(), xaae_arena_stack(), any(), xaae_str_list()) -> any().
xaire_rt_join_loop(Xs, Sep, Dgen, Mem, Astk, First, Rev) ->
    {values, Ok, V} = xaire_deref_mem(Xs, Dgen, Mem),
    case (Ok =:= nil orelse Ok =:= []) of
        true -> {values, nil, V};
        false -> case (V =:= nil orelse V =:= []) of
            true -> {values, true, [
    case (Rev =:= nil orelse Rev =:= []) of
        true -> "";
        false -> case al_null(al_cdr(Rev)) of
            true -> First;
            false -> xaire_wrap_arena(string_join(lists:reverse(Rev), Sep), Astk)
        end
    end
]};
            false -> case (not al_truthy(xaire_rt_pair_p(V))) of
                true -> {values, nil, [trap, "type", "Expected pair\n"]};
                false -> {values, Oks, S} = xaire_deref(al_car(V), Dgen),
                case (Oks =:= nil orelse Oks =:= []) of
                    true -> {values, nil, S};
                    false -> case (not is_list(S)) of
                        true -> {values, nil, [trap, "type", "Expected string\n"]};
                        false -> xaire_rt_join_loop(
                            al_cdr(V),
                            Sep,
                            Dgen,
                            Mem,
                            Astk,
                            case (Rev =:= nil orelse Rev =:= []) of
                                true -> al_car(V);
                                false -> First
                            end,
                            al_cons(S, Rev)
                        )
                    end
                end
            end
        end
    end.

%% Validates separator and list elements for `rt_b_string_join` (both direct calls and closures).
% -spec xaire_rt_string_join(xaae_any_list(), xaae_gen_set(), xaae_mem_map(), xaae_arena_stack()) -> any().
xaire_rt_string_join(Vals, Dgen, Mem, Astk) ->
    case (not (xaire_list_len(Vals) == 2)) of
        true -> {values, nil, [trap, "arity", "rt_b_string_join expects 2 args"]};
        false ->
            {values, Ok, Sep} = xaire_deref(al_nth(1, Vals), Dgen),
            case (Ok =:= nil orelse Ok =:= []) of
                true -> {values, nil, Sep};
                false -> case (not is_list(Sep)) of
                    true -> {values, nil, [trap, "type", "Expected string\n"]};
                    false -> xaire_rt_join_loop(al_car(Vals), Sep, Dgen, Mem, Astk, nil, nil)
                end
            end
    end.

%% Dispatches boxed sequence operations (`len`, `at`, `elt`), delegating packed vectors and slices to `xaire-call-packed-rt`.
% !caps: !try
% -spec xaire_rt_sequence(string(), xaae_any_list(), xaae_gen_set(), xaae_mem_map(), xaae_state()) -> any().
xaire_rt_sequence(Rname, Vals, Dgen, Mem, St) ->
    LenP = (Rname =:= "rt_b_len"),
    EltP = (Rname =:= "rt_b_elt"),
    N = case al_truthy(LenP) of
        true -> 1;
        false -> 2
    end,
    case (not (xaire_list_len(Vals) == N)) of
        true -> {values, nil, [trap, "arity", (Rname ++ " expects " ++ al_str(N) ++ " args")]};
        false ->
            {values, Ok, V} = xaire_deref_live_href(al_car(Vals), Dgen, xaire_st_agen(St)),
            case (Ok =:= nil orelse Ok =:= []) of
                true -> {values, nil, V};
                false ->
                    Href = xaire_tag_head_p(V, 'xaire-href'),
                    Addr = case al_truthy(Href) of
                        true -> al_nth(1, V);
                        false -> 0
                    end,
                    Hk = case (al_truthy(Href) andalso (al_nth(2, V) == 5) andalso (not (Mem =:= nil orelse Mem =:= []))) of
                        true -> xaire_href_hdr_kind(Addr, Mem);
                        false -> nil
                    end,
                    Hkm = case is_number(Hk) of
                        true -> Hk;
                        false -> -1
                    end,
                    VecLike = case (is_tuple(V) andalso element(1, V) =:= al_vec) of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            case xaire_tag_head_p(V, 'xaire-struct') of
                                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                _ ->
                                    ((Hkm == 104) orelse (Hkm == 120) orelse (Hkm == 152))
                            end
                    end,
                    ListLike = case (V =:= nil orelse V =:= []) of
                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                        _ ->
                            case xaire_rt_pair_p(V) of
                                AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                _ ->
                                    case al_truthy(Href) of true -> (al_nth(2, V) == 1); false -> nil end
                            end
                    end,
                    case al_truthy(LenP) of
                        true -> case is_list(V) of
                            true -> {values, true, [al_len(V)]};
                            false -> case al_truthy(slicep(V)) of
                                true -> {values, true, [al_len(V)]};
                                false -> case is_map(V) of
                                    true -> {values, true, [xaire_map_count(V)]};
                                    false -> case (Hkm == 168) of
                                        true -> xaire_call_rt("rt_b_map_len", Vals, St);
                                        false -> case ((Hkm == 56) orelse (Hkm == 88) orelse (Hkm == 136) orelse (Hkm == 184) orelse (Hkm == 248)) of
                                            true -> {values, true, [xaire_unwrap_int(xaire_mem_load(Mem, (Addr + 8), "i64"))]};
                                            false -> case (Hkm == 200) of
                                                true -> {values, true, [xaire_unwrap_int(xaire_mem_load(Mem, (Addr + 24), "i64"))]};
                                                false -> case (is_tuple(V) andalso element(1, V) =:= al_vec) of
                                                    true -> {values, true, [al_len(V)]};
                                                    false -> case (is_tuple(V) andalso element(1, V) =:= al_vec) of
                                                        true -> {values, true, [al_len(V)]};
                                                        false -> case (is_tuple(V) andalso element(1, V) =:= al_vec) of
                                                            true -> {values, true, [al_len(V)]};
                                                            false -> case (is_tuple(V) andalso element(1, V) =:= al_vec) of
                                                                true -> {values, true, [al_len(V)]};
                                                                false -> case (is_tuple(V) andalso element(1, V) =:= al_vec) of
                                                                    true -> {values, true, [al_len(V)]};
                                                                    false -> case al_truthy(VecLike) of
                                                                        true -> xaire_call_rt("rt_b_vec_len", Vals, St);
                                                                        false -> case al_truthy(ListLike) of
                                                                            true -> xaire_rt_list_length(V, Dgen, Mem, 0);
                                                                            false -> {values, nil, [
    trap,
    "type",
    ("len expects str, vec, map, slice, or list, got " ++ xaire_rt_type_name(V, Mem) ++ "\n")
]}
                                                                        end
                                                                    end
                                                                end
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
                        false -> case is_list(V) of
                            true -> xaire_call_rt(
                                case al_truthy(EltP) of
                                    true -> "rt_b_string_ref";
                                    false -> "rt_b_char_code_at"
                                end,
                                Vals,
                                St
                            );
                            false -> case al_truthy(VecLike) of
                                true -> xaire_call_rt("rt_b_vec_ref", Vals, St);
                                false -> case ((not al_truthy(EltP)) andalso al_truthy(slicep(V))) of
                                    true -> xaire_call_rt("rt_b_slice_ref", Vals, St);
                                    false -> case ((not al_truthy(EltP)) andalso (is_tuple(V) andalso element(1, V) =:= al_vec)) of
                                        true -> xaire_call_rt("rt_b_i64_vec_ref", Vals, St);
                                        false -> case ((not al_truthy(EltP)) andalso (is_tuple(V) andalso element(1, V) =:= al_vec)) of
                                            true -> xaire_call_rt("rt_b_f64_vec_ref", Vals, St);
                                            false -> case ((not al_truthy(EltP)) andalso (is_tuple(V) andalso element(1, V) =:= al_vec)) of
                                                true -> xaire_call_rt("rt_b_f32_vec_ref", Vals, St);
                                                false -> case ((not al_truthy(EltP)) andalso (is_tuple(V) andalso element(1, V) =:= al_vec)) of
                                                    true -> xaire_call_rt("rt_b_i32_vec_ref", Vals, St);
                                                    false -> case ((not al_truthy(EltP)) andalso (is_tuple(V) andalso element(1, V) =:= al_vec)) of
                                                        true -> xaire_call_rt("rt_b_u8_vec_ref", Vals, St);
                                                        false -> case (al_truthy(ListLike) orelse al_truthy(EltP)) of
                                                            true -> xaire_call_rt("rt_b_nth", [al_nth(1, Vals), V], St);
                                                            false -> {values, nil, [
    trap,
    "type",
    ("at expects str, list, vec, typed vec, or slice, got " ++ xaire_rt_type_name(V, Mem) ++ "\n")
]}
                                                        end
                                                    end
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

%% Names boxed values (including AIR-L heap f64, BigInt, and map hrefs) in polymorphic collection diagnostics.
% -spec xaire_rt_type_name(any(), xaae_mem_map()) -> string().
xaire_rt_type_name(V, Mem) ->
    case is_number(V) of
        true -> "integer";
        false -> case is_float(V) of
            true -> "f64";
            false -> case is_atom(V) of
                true -> "symbol";
                false -> case is_map(V) of
                    true -> "map";
                    false -> case al_truthy(strbufp(V)) of
                        true -> "strbuf";
                        false -> case al_truthy(xaire_tag_head_p(V, 'xaire-clo')) of
                            true -> "function";
                            false -> case al_truthy(xaire_tag_head_p(V, 'xaire-href')) of
                                true -> Tg = al_nth(2, V),
                                case (Tg == 6) of
                                    true -> "integer";
                                    false -> case (Tg == 4) of
                                        true -> "function";
                                        false -> case ((Tg == 5) andalso (not (Mem =:= nil orelse Mem =:= []))) of
                                            true -> Hk = xaire_href_hdr_kind(al_nth(1, V), Mem),
                                            case (Hk =:= 216) of
                                                true -> "f64";
                                                false -> case (Hk =:= 168) of
                                                    true -> "map";
                                                    false -> case (Hk =:= 208) of
                                                        true -> "strbuf";
                                                        false -> "object"
                                                    end
                                                end
                                            end;
                                            false -> "object"
                                        end
                                    end
                                end;
                                false -> "object"
                            end
                        end
                    end
                end
            end
        end
    end.

%% Reads either field without losing access to virtual heap-backed pairs.
% -spec xaire_rt_pair_field(any(), boolean(), xaae_gen_set(), xaae_mem_map()) -> any().
xaire_rt_pair_field(V, CarP, Dgen, Mem) ->
    {values, Ok, P} = xaire_deref_mem(V, Dgen, Mem),
    case (Ok =:= nil orelse Ok =:= []) of
        true -> {values, nil, P};
        false -> case (P =:= nil orelse P =:= []) of
            true -> {values, true, nil};
            false -> case (not al_truthy(xaire_rt_pair_p(P))) of
                true -> {values, nil, [trap, "type", "Expected pair\n"]};
                false -> {values, true, case al_truthy(CarP) of
    true -> al_car(P);
    false -> al_cdr(P)
end}
            end
        end
    end.

%% Implements pair accessors for both runtime calls and first-class closures.
% -spec xaire_rt_accessor(string(), xaae_any_list(), xaae_gen_set(), xaae_mem_map()) -> any().
xaire_rt_accessor(Rname, Vals, Dgen, Mem) ->
    case (not (xaire_list_len(Vals) == 1)) of
        true -> {values, nil, [trap, "arity", (Rname ++ " expects 1 arg")]};
        false ->
            {values, Ok, V} = xaire_rt_pair_field(
                al_car(Vals),
                ((Rname =:= "rt_b_car") orelse (Rname =:= "rt_b_caar") orelse (Rname =:= "rt_b_cdar")),
                Dgen,
                Mem
            ),
            case (Ok =:= nil orelse Ok =:= []) of
                true -> {values, nil, V};
                false -> case ((Rname =:= "rt_b_car") orelse (Rname =:= "rt_b_cdr")) of
                    true -> {values, true, [V]};
                    false -> {values, Ok2, W} = xaire_rt_pair_field(V, ((Rname =:= "rt_b_caar") orelse (Rname =:= "rt_b_cadr")), Dgen, Mem),
                    case al_truthy(Ok2) of
                        true -> {values, true, [W]};
                        false -> {values, nil, W}
                    end
                end
            end
    end.

%% Finds a member tail or association entry without copying it, preserving object identity.
% -spec xaire_rt_list_search(any(), any(), boolean(), xaae_gen_set(), xaae_mem_map()) -> any().
xaire_rt_list_search(Needle, Xs, AssocP, Dgen, Mem) ->
    {values, Ok, V} = xaire_deref_mem(Xs, Dgen, Mem),
    case (Ok =:= nil orelse Ok =:= []) of
        true -> {values, nil, V};
        false -> case (not al_truthy(xaire_rt_pair_p(V))) of
            true -> {values, true, [nil]};
            false -> {values, Oke, Entry} = case al_truthy(AssocP) of
                true -> xaire_deref_mem(al_car(V), Dgen, Mem);
                false -> {values, true, nil}
            end,
            case (Oke =:= nil orelse Oke =:= []) of
                true -> {values, nil, Entry};
                false -> case (al_truthy(AssocP) andalso (not al_truthy(xaire_rt_pair_p(Entry)))) of
                    true -> xaire_rt_list_search(Needle, al_cdr(V), AssocP, Dgen, Mem);
                    false -> {values, Okm, Hit} = xaire_deep_equal_wl(
                        [
                            al_cons(Needle, case al_truthy(AssocP) of
                                true -> al_car(Entry);
                                false -> al_car(V)
                            end)
                        ],
                        Dgen,
                        Mem
                    ),
                    case (Okm =:= nil orelse Okm =:= []) of
                        true -> {values, nil, Hit};
                        false -> case al_truthy(Hit) of
                            true -> {values, true, [
    case al_truthy(AssocP) of
        true -> al_car(V);
        false -> Xs
    end
]};
                            false -> xaire_rt_list_search(Needle, al_cdr(V), AssocP, Dgen, Mem)
                        end
                    end
                end
            end
        end
    end.

%% Moves a reversed prefix onto an arbitrary (possibly dotted) list tail.
% -spec xaire_rt_append_prefix(xaae_any_list(), any()) -> any().
xaire_rt_append_prefix(Rev, Tail) ->
    case (Rev =:= nil orelse Rev =:= []) of
        true -> Tail;
        false -> xaire_rt_append_prefix(al_cdr(Rev), al_cons(al_car(Rev), Tail))
    end.

%% Copies the cons prefixes of each argument except the final tail, which may be any value.
% -spec xaire_rt_append_loop(any(), xaae_any_list(), xaae_any_list(), xaae_gen_set(), xaae_mem_map(), xaae_arena_stack()) -> any().
xaire_rt_append_loop(Cur, Rest, Rev, Dgen, Mem, Astk) ->
    case (Rest =:= nil orelse Rest =:= []) of
        true ->
            {values, true, [
    case (Rev =:= nil orelse Rev =:= []) of
        true -> Cur;
        false -> xaire_wrap_arena(xaire_rt_append_prefix(Rev, Cur), Astk)
    end
]};
        false ->
            {values, Ok, V} = xaire_deref_mem(Cur, Dgen, Mem),
            case (Ok =:= nil orelse Ok =:= []) of
                true -> {values, nil, V};
                false -> case al_truthy(xaire_rt_pair_p(V)) of
                    true -> xaire_rt_append_loop(al_cdr(V), Rest, al_cons(al_car(V), Rev), Dgen, Mem, Astk);
                    false -> xaire_rt_append_loop(al_car(Rest), al_cdr(Rest), Rev, Dgen, Mem, Astk)
                end
            end
    end.

%% Applies the pure collection calls whose result can be represented as a host map or list.
% -spec xaire_rt_map_op(string(), xaae_any_list(), xaae_gen_set(), xaae_int_map(), xaae_mem_map(), xaae_arena_stack()) -> any().
xaire_rt_map_op(Rname, Vals, Dgen, Agen, Mem, Astk) ->
    KeysP = (Rname =:= "rt_b_map_keys"),
    PairsP = (Rname =:= "rt_b_map_from_pairs"),
    MergeP = (Rname =:= "rt_b_map_merge"),
    N = case (al_truthy(KeysP) orelse al_truthy(PairsP)) of
        true -> 1;
        false -> 2
    end,
    case (not (xaire_list_len(Vals) == N)) of
        true -> {values, nil, [trap, "arity", (Rname ++ " expects " ++ al_str(N) ++ " args")]};
        false -> case al_truthy(PairsP) of
            true -> xaire_rt_map_pairs(al_car(Vals), #{}, Dgen, Agen, Mem, Astk);
            false -> {values, Ok, M} = xaire_deref_mem(al_car(Vals), Dgen, Mem),
            case (Ok =:= nil orelse Ok =:= []) of
                true -> {values, nil, M};
                false -> case (not is_map(M)) of
                    true -> {values, nil, [trap, "type", "Expected map\n"]};
                    false -> case al_truthy(KeysP) of
                        true -> {values, true, [xaire_wrap_arena(xaire_map_orig_keys(M), Astk)]};
                        false -> {values, Ok2, K} = xaire_deref_mem(al_nth(1, Vals), Dgen, Mem),
                        case (Ok2 =:= nil orelse Ok2 =:= []) of
                            true -> {values, nil, K};
                            false -> case al_truthy(MergeP) of
                                true -> case (not is_map(K)) of
                                    true -> {values, nil, [trap, "type", "Expected map\n"]};
                                    false -> {values, true, [xaire_wrap_arena(xaire_map_merge(M, K), Astk)]}
                                end;
                                false -> {values, Ok3, Err} = xaire_check_no_dead_wl([al_nth(1, Vals)], Dgen, Agen),
                                case al_truthy(Ok3) of
                                    true -> {values, true, [xaire_wrap_arena(maps:remove(xaire_map_key(K, Mem), M), Astk)]};
                                    false -> {values, nil, Err}
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Builds the map in source order so the last occurrence of each key wins.
% -spec xaire_rt_map_pairs(any(), xaae_env_map(), xaae_gen_set(), xaae_int_map(), xaae_mem_map(), xaae_arena_stack()) -> any().
xaire_rt_map_pairs(Xs, M, Dgen, Agen, Mem, Astk) ->
    {values, Ok, V} = xaire_deref_mem(Xs, Dgen, Mem),
    case (Ok =:= nil orelse Ok =:= []) of
        true -> {values, nil, V};
        false -> case (not al_truthy(xaire_rt_pair_p(V))) of
            true -> {values, true, [xaire_wrap_arena(M, Astk)]};
            false -> {values, Oke, Entry} = xaire_deref_mem(al_car(V), Dgen, Mem),
            case (Oke =:= nil orelse Oke =:= []) of
                true -> {values, nil, Entry};
                false -> case (not al_truthy(xaire_rt_pair_p(Entry))) of
                    true -> {values, nil, [trap, "type", "Expected pair\n"]};
                    false -> {values, Okc, Err} = xaire_check_no_dead_wl([al_car(Entry)], Dgen, Agen),
                    case (Okc =:= nil orelse Okc =:= []) of
                        true -> {values, nil, Err};
                        false ->
                            {values, Okk, Key} = xaire_deref_mem(al_car(Entry), Dgen, Mem),
                            case al_truthy(Okk) of
                                true -> xaire_rt_map_pairs(al_cdr(V), xaire_map_put_key(M, Key, al_cdr(Entry), Mem), Dgen, Agen, Mem, Astk);
                                false -> {values, nil, Key}
                            end
                    end
                end
            end
        end
    end.

%% Host closure sentinel substituted for VM closures during format-sexp/format-program so nested functions print as #<fn>.
xaire_fmt_fn_sentinel(X) ->
    X.

%% Unforgeable private closure tag marking pre-formatted opaque AIR-L heap values (e.g. kind-168 maps of any length).
xaire_fmt_raw_tag(X) ->
    [X].

%% Formats non-structural tag-5 AIR-L heap objects (#<map:N>, packed vecs, pid, future, or #<obj>) in O(1).
% -spec xaire_href_opaque_sexp(any(), integer(), xaae_mem_map()) -> string().
xaire_href_opaque_sexp(Addr, Hk, Mem) ->
    case (Hk == 168) of
        true -> Mlen = xaire_unwrap_int(xaire_mem_load(Mem, (Addr + 8), "i64")),
        case (is_number(Mlen) andalso (Mlen >= 0)) of
            true -> ("#<map:" ++ (number_to_string(Mlen) ++ ">"));
            false -> "#<obj>"
        end;
        false -> case ((Hk == 136) orelse (Hk == 56) orelse (Hk == 88) orelse (Hk == 184) orelse (Hk == 248)) of
            true -> Vlen = xaire_unwrap_int(xaire_mem_load(Mem, (Addr + 8), "i64")),
            Pfx = case (Hk == 136) of
                true -> "#<i64-vec:";
                false -> case (Hk == 56) of
                    true -> "#<f64-vec:";
                    false -> case (Hk == 88) of
                        true -> "#<f32-vec:";
                        false -> case (Hk == 184) of
                            true -> "#<i32-vec:";
                            false -> "#<u8-vec:"
                        end
                    end
                end
            end,
            case (is_number(Vlen) andalso (Vlen >= 0)) of
                true -> (Pfx ++ (number_to_string(Vlen) ++ ">"));
                false -> "#<obj>"
            end;
            false -> case (Hk == 176) of
                true -> "#<future>";
                false -> case (Hk == 72) of
                    true -> Pv = xaire_unwrap_int(xaire_mem_load(Mem, (Addr + 8), "i64")),
                    case is_number(Pv) of
                        true ->
                            U = xaire_uwrap(Pv, 64),
                            Hi = al_div(U, 4294967296),
                            Lo = al_mod(U, 4294967296),
                            ("#<pid:" ++ (number_to_string(Hi) ++ ("." ++ (number_to_string(Lo) ++ ">"))));
                        false -> "#<obj>"
                    end;
                    false -> "#<obj>"
                end
            end
        end
    end.

%% Walks a cons spine (host pairs or tag-1 heap hrefs) while checking arena liveness at each link.
%% Returns (values ok elems-in-order dotted-tail), with dotted-tail nil for proper lists.
% -spec xaire_reify_collect_spine(any(), xaae_mem_map(), xaae_gen_set(), xaae_int_map(), xaae_any_list()) -> any().
xaire_reify_collect_spine(Cur, Mem, Dgen, Agen, RevAcc) ->
    {values, Ok, Dv} = xaire_deref_live_href(Cur, Dgen, Agen),
    case (Ok =:= nil orelse Ok =:= []) of
        true -> {values, nil, Dv, nil};
        false -> case (Dv =:= nil orelse Dv =:= []) of
            true -> {values, true, lists:reverse(RevAcc), nil};
            false -> case (al_truthy(xaire_tag_head_p(Dv, 'xaire-href')) andalso
                (al_nth(2, Dv) == 1) andalso
                (not (Mem =:= nil orelse Mem =:= []))) of
                true -> Addr = al_nth(1, Dv),
                xaire_reify_collect_spine(
                    xaire_mem_load(Mem, (Addr + 16), "val"),
                    Mem,
                    Dgen,
                    Agen,
                    al_cons(xaire_mem_load(Mem, (Addr + 8), "val"), RevAcc)
                );
                false -> case al_truthy(xaire_rt_pair_p(Dv)) of
                    true -> xaire_reify_collect_spine(al_cdr(Dv), Mem, Dgen, Agen, al_cons(al_car(Dv), RevAcc));
                    false -> {values, true, lists:reverse(RevAcc), Dv}
                end
            end
        end
    end.

%% Explicit-stack iterative state machine reifying VM wrappers, closures, and AIR-L heap values at arbitrary depth.
%% Returns (values ok reified-val has-raw-p) without host-stack recursion.
% -spec xaire_reify_sexp_loop(atom(), any(), xaae_any_list(), boolean(), xaae_mem_map(), xaae_gen_set(), xaae_int_map()) -> any().
xaire_reify_sexp_loop(Mode, V, Stk, HasRaw, Mem, Dgen, Agen) ->
    case (Mode =:= enter) of
        true -> {values, Ok, Dv} = xaire_deref_live_href(V, Dgen, Agen),
        case (Ok =:= nil orelse Ok =:= []) of
            true -> {values, nil, Dv, nil};
            false -> case al_truthy(xaire_tag_head_p(Dv, 'xaire-clo')) of
                true -> {values, Okc, Err} = xaire_check_no_dead_wl(al_nth(2, Dv), Dgen, Agen),
                case (Okc =:= nil orelse Okc =:= []) of
                    true -> {values, nil, Err, nil};
                    false -> xaire_reify_sexp_loop(ret, fun xaire_fmt_fn_sentinel/1, Stk, HasRaw, Mem, Dgen, Agen)
                end;
                false -> case al_truthy(xaire_tag_head_p(Dv, 'xaire-fut')) of
                    true -> {values, Okc_1, Err_1} = xaire_check_no_dead_wl([al_nth(1, Dv)], Dgen, Agen),
                    case (Okc_1 =:= nil orelse Okc_1 =:= []) of
                        true -> {values, nil, Err_1, nil};
                        false ->
                            xaire_reify_sexp_loop(
                                ret,
                                al_cons(fun xaire_fmt_raw_tag/1, "#<future>"),
                                Stk,
                                true,
                                Mem,
                                Dgen,
                                Agen
                            )
                    end;
                    false -> case al_truthy(xaire_tag_head_p(Dv, 'xaire-struct')) of
                        true -> Sk = al_nth(1, Dv),
                        case ((Sk =:= "vec") orelse (Sk =:= "raw-f64-struct") orelse (Sk =:= "raw-i64-struct")) of
                            true ->
                                Items = al_nth(2, Dv),
                                case (Items =:= nil orelse Items =:= []) of
                                    true -> xaire_reify_sexp_loop(ret, al_vec([]), Stk, HasRaw, Mem, Dgen, Agen);
                                    false ->
                                        xaire_reify_sexp_loop(
                                            enter,
                                            al_car(Items),
                                            al_cons(['vec-items', al_cdr(Items), nil], Stk),
                                            HasRaw,
                                            Mem,
                                            Dgen,
                                            Agen
                                        )
                                end;
                            false -> xaire_reify_sexp_loop(ret, al_cons(fun xaire_fmt_raw_tag/1, "#<obj>"), Stk, true, Mem, Dgen, Agen)
                        end;
                        false -> case al_truthy(xaire_tag_head_p(Dv, 'xaire-href')) of
                            true -> Addr = al_nth(1, Dv),
                            Htag = al_nth(2, Dv),
                            case ((Htag == 1) andalso (not (Mem =:= nil orelse Mem =:= []))) of
                                true -> {values, Oks, Elems, Tail} = xaire_reify_collect_spine(Dv, Mem, Dgen, Agen, nil),
                                case (Oks =:= nil orelse Oks =:= []) of
                                    true -> {values, nil, Elems, nil};
                                    false ->
                                        xaire_reify_sexp_loop(
                                            enter,
                                            al_car(Elems),
                                            al_cons(['list-elems', al_cdr(Elems), nil, (not (Tail =:= nil orelse Tail =:= [])), Tail], Stk),
                                            HasRaw,
                                            Mem,
                                            Dgen,
                                            Agen
                                        )
                                end;
                                false -> case (Htag == 4) of
                                    true -> xaire_reify_sexp_loop(ret, fun xaire_fmt_fn_sentinel/1, Stk, HasRaw, Mem, Dgen, Agen);
                                    false -> case ((Htag == 5) andalso (not (Mem =:= nil orelse Mem =:= []))) of
                                        true -> Hk = xaire_href_hdr_kind(Addr, Mem),
                                        case (is_number(Hk) andalso (Hk == 104)) of
                                            true -> Vlen = xaire_unwrap_int(xaire_mem_load(Mem, (Addr + 8), "i64")),
                                            case (is_number(Vlen) andalso (Vlen >= 0)) of
                                                true ->
                                                    Items_1 = xaire_href_vec_to_list(Mem, Addr, 0, Vlen, nil),
                                                    case (Items_1 =:= nil orelse Items_1 =:= []) of
                                                        true -> xaire_reify_sexp_loop(ret, al_vec([]), Stk, HasRaw, Mem, Dgen, Agen);
                                                        false ->
                                                            xaire_reify_sexp_loop(
                                                                enter,
                                                                al_car(Items_1),
                                                                al_cons(['vec-items', al_cdr(Items_1), nil], Stk),
                                                                HasRaw,
                                                                Mem,
                                                                Dgen,
                                                                Agen
                                                            )
                                                    end;
                                                false -> xaire_reify_sexp_loop(ret, al_cons(fun xaire_fmt_raw_tag/1, "#<obj>"), Stk, true, Mem, Dgen, Agen)
                                            end;
                                            false -> case (is_number(Hk) andalso ((Hk == 120) orelse (Hk == 152))) of
                                                true -> Totb = xaire_href_totb(Addr, Mem),
                                                case (Totb >= 16) of
                                                    true ->
                                                        Fs = xaire_href_raw_struct_fields(Mem, Addr, 16, Totb, (Hk == 120), nil),
                                                        xaire_reify_sexp_loop(
                                                            enter,
                                                            xaire_mem_load(Mem, (Addr + 8), "val"),
                                                            al_cons(['raw-struct', Fs], Stk),
                                                            HasRaw,
                                                            Mem,
                                                            Dgen,
                                                            Agen
                                                        );
                                                    false -> xaire_reify_sexp_loop(ret, al_cons(fun xaire_fmt_raw_tag/1, "#<obj>"), Stk, true, Mem, Dgen, Agen)
                                                end;
                                                false -> case (is_number(Hk) andalso (Hk == 216)) of
                                                    true -> xaire_reify_sexp_loop(
                                                        ret,
                                                        xaire_unwrap_f64(xaire_mem_load(Mem, (Addr + 8), "f64")),
                                                        Stk,
                                                        HasRaw,
                                                        Mem,
                                                        Dgen,
                                                        Agen
                                                    );
                                                    false -> case is_number(Hk) of
                                                        true -> xaire_reify_sexp_loop(
                                                            ret,
                                                            al_cons(fun xaire_fmt_raw_tag/1, xaire_href_opaque_sexp(Addr, Hk, Mem)),
                                                            Stk,
                                                            true,
                                                            Mem,
                                                            Dgen,
                                                            Agen
                                                        );
                                                        false -> xaire_reify_sexp_loop(ret, al_cons(fun xaire_fmt_raw_tag/1, "#<obj>"), Stk, true, Mem, Dgen, Agen)
                                                    end
                                                end
                                            end
                                        end;
                                        false -> case ((Htag == 6) andalso (not (Mem =:= nil orelse Mem =:= []))) of
                                            true -> Iv = xaire_href_bigint_val(Addr, Mem),
                                            case is_number(Iv) of
                                                true -> xaire_reify_sexp_loop(ret, Iv, Stk, HasRaw, Mem, Dgen, Agen);
                                                false -> xaire_reify_sexp_loop(ret, al_cons(fun xaire_fmt_raw_tag/1, "#<obj>"), Stk, true, Mem, Dgen, Agen)
                                            end;
                                            false -> xaire_reify_sexp_loop(ret, al_cons(fun xaire_fmt_raw_tag/1, "#<obj>"), Stk, true, Mem, Dgen, Agen)
                                        end
                                    end
                                end
                            end;
                            false -> case al_truthy(xaire_rt_pair_p(Dv)) of
                                true -> {values, Oks_1, Elems_1, Tail_1} = xaire_reify_collect_spine(Dv, Mem, Dgen, Agen, nil),
                                case (Oks_1 =:= nil orelse Oks_1 =:= []) of
                                    true -> {values, nil, Elems_1, nil};
                                    false ->
                                        xaire_reify_sexp_loop(
                                            enter,
                                            al_car(Elems_1),
                                            al_cons(['list-elems', al_cdr(Elems_1), nil, (not (Tail_1 =:= nil orelse Tail_1 =:= [])), Tail_1], Stk),
                                            HasRaw,
                                            Mem,
                                            Dgen,
                                            Agen
                                        )
                                end;
                                false -> case (is_tuple(Dv) andalso element(1, Dv) =:= al_vec) of
                                    true -> Items_2 = xaire_vec_to_list(Dv),
                                    case (Items_2 =:= nil orelse Items_2 =:= []) of
                                        true -> xaire_reify_sexp_loop(ret, al_vec([]), Stk, HasRaw, Mem, Dgen, Agen);
                                        false ->
                                            xaire_reify_sexp_loop(
                                                enter,
                                                al_car(Items_2),
                                                al_cons(['vec-items', al_cdr(Items_2), nil], Stk),
                                                HasRaw,
                                                Mem,
                                                Dgen,
                                                Agen
                                            )
                                    end;
                                    false -> case is_map(Dv) of
                                        true -> {values, Okm, Err_2} = xaire_check_no_dead_wl([Dv], Dgen, Agen),
                                        case (Okm =:= nil orelse Okm =:= []) of
                                            true -> {values, nil, Err_2, nil};
                                            false -> xaire_reify_sexp_loop(ret, xaire_map_plain(Dv), Stk, HasRaw, Mem, Dgen, Agen)
                                        end;
                                        false -> xaire_reify_sexp_loop(ret, Dv, Stk, HasRaw, Mem, Dgen, Agen)
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end;
        false -> case (Stk =:= nil orelse Stk =:= []) of
            true -> {values, true, V, HasRaw};
            false -> Fr = al_car(Stk),
            Rest = al_cdr(Stk),
            Ftag = al_car(Fr),
            case (Ftag =:= 'vec-items') of
                true -> Rem = al_nth(1, Fr),
                Ndone = al_cons(V, al_nth(2, Fr)),
                case (Rem =:= nil orelse Rem =:= []) of
                    true -> xaire_reify_sexp_loop(ret, xaire_list_to_vec(lists:reverse(Ndone)), Rest, HasRaw, Mem, Dgen, Agen);
                    false ->
                        xaire_reify_sexp_loop(
                            enter,
                            al_car(Rem),
                            al_cons(['vec-items', al_cdr(Rem), Ndone], Rest),
                            HasRaw,
                            Mem,
                            Dgen,
                            Agen
                        )
                end;
                false -> case (Ftag =:= 'raw-struct') of
                    true -> xaire_reify_sexp_loop(
                        ret,
                        xaire_list_to_vec(al_cons(V, al_nth(1, Fr))),
                        Rest,
                        HasRaw,
                        Mem,
                        Dgen,
                        Agen
                    );
                    false -> case (Ftag =:= 'list-elems') of
                        true -> Rem_1 = al_nth(1, Fr),
                        Ndone_1 = al_cons(V, al_nth(2, Fr)),
                        HasTail = al_nth(3, Fr),
                        RawTail = al_nth(4, Fr),
                        case (not (Rem_1 =:= nil orelse Rem_1 =:= [])) of
                            true -> xaire_reify_sexp_loop(
                                enter,
                                al_car(Rem_1),
                                al_cons(['list-elems', al_cdr(Rem_1), Ndone_1, HasTail, RawTail], Rest),
                                HasRaw,
                                Mem,
                                Dgen,
                                Agen
                            );
                            false -> case al_truthy(HasTail) of
                                true -> xaire_reify_sexp_loop(
                                    enter,
                                    RawTail,
                                    al_cons(['list-tail', Ndone_1], Rest),
                                    HasRaw,
                                    Mem,
                                    Dgen,
                                    Agen
                                );
                                false -> xaire_reify_sexp_loop(ret, lists:reverse(Ndone_1), Rest, HasRaw, Mem, Dgen, Agen)
                            end
                        end;
                        false -> xaire_reify_sexp_loop(ret, xaire_rt_append_prefix(al_nth(1, Fr), V), Rest, HasRaw, Mem, Dgen, Agen)
                    end
                end
            end
        end
    end.

%% Reifies VM wrappers, nested closures, and AIR-L heap objects iteratively for S-expression and program formatting.
% -spec xaire_reify_sexp_val(any(), xaae_mem_map(), xaae_gen_set(), xaae_int_map()) -> any().
xaire_reify_sexp_val(V, Mem, Dgen, Agen) ->
    xaire_reify_sexp_loop(enter, V, nil, nil, Mem, Dgen, Agen).

%% Collects elements along a reified cons spine while stopping before any opaque `(xaire-fmt-raw-tag . text)` tail.
% -spec xaire_collect_reified_pair(any(), xaae_any_list()) -> {xaae_any_list(), any()}.
xaire_collect_reified_pair(P, Acc) ->
    case ((is_list(P) andalso P =/= []) andalso (not (al_car(P) =:= fun xaire_fmt_raw_tag/1))) of
        true -> xaire_collect_reified_pair(al_cdr(P), al_cons(al_car(P), Acc));
        false -> al_cons(Acc, P)
    end.

%% Verifies that a reified host value is a nil-terminated proper list without treating raw-tag cells as pairs.
% -spec xaire_reify_proper_list_p(any()) -> boolean().
xaire_reify_proper_list_p(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case ((is_list(Xs) andalso Xs =/= []) andalso (not (al_car(Xs) =:= fun xaire_fmt_raw_tag/1))) of
            true -> xaire_reify_proper_list_p(al_cdr(Xs));
            false -> nil
        end
    end.

%% Explicit-stack formatter matching native `format-sexp` at arbitrary nesting depth, including opaque AIR-L heap tags.
% -spec xaire_format_sexp_loop(xaae_fmt_stk(), xaae_str_list()) -> string().
xaire_format_sexp_loop(Stk, Out) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> bytes_concat(lists:reverse(Out));
        false ->
            Top = al_car(Stk),
            Rem = al_cdr(Stk),
            Tag = al_car(Top),
            Item = al_cdr(Top),
            case (Tag == 0) of
                true -> xaire_format_sexp_loop(Rem, al_cons(Item, Out));
                false -> case ((is_list(Item) andalso Item =/= []) andalso (al_car(Item) =:= fun xaire_fmt_raw_tag/1)) of
                    true -> xaire_format_sexp_loop(Rem, al_cons(al_cdr(Item), Out));
                    false -> case (is_list(Item) andalso Item =/= []) of
                        true -> Col = xaire_collect_reified_pair(Item, nil),
                        xaire_format_sexp_loop(
                            xaire_push_sep_items(
                                lists:reverse(al_car(Col)),
                                case al_null(al_cdr(Col)) of
                                    true -> al_cons(al_cons(0, ")"), Rem);
                                    false -> [al_cons(0, " . ") | [al_cons(1, al_cdr(Col)) | al_cons(al_cons(0, ")"), Rem)]]
                                end
                            ),
                            al_cons("(", Out)
                        );
                        false -> case (is_tuple(Item) andalso element(1, Item) =:= al_vec) of
                            true -> Es = xaire_vec_to_list(Item),
                            xaire_format_sexp_loop(xaire_push_sep_items(Es, al_cons(al_cons(0, ")"), Rem)), al_cons("#(", Out));
                            false -> xaire_format_sexp_loop(Rem, al_cons(format_sexp(Item), Out))
                        end
                    end
                end
            end
    end.

%% Formats a reified value into its canonical native S-expression string representation.
% -spec xaire_format_sexp_reified(any()) -> string().
xaire_format_sexp_reified(Rv) ->
    xaire_format_sexp_loop([al_cons(1, Rv)], nil).

%% Picks a lowercase alphanumeric prefix absent from `flat` so placeholder symbols cannot collide with program text.
% -spec xaire_fresh_raw_prefix(string(), string()) -> string().
xaire_fresh_raw_prefix(Flat, Pfx) ->
    case (string_find(Flat, Pfx, 0) < 0) of
        true -> Pfx;
        false -> xaire_fresh_raw_prefix(Flat, (Pfx ++ "x"))
    end.

%% Replaces all occurrences of `needle` in `s` with `rep` tail-recursively.
% -spec xaire_str_replace_loop(string(), string(), string(), integer(), xaae_str_list()) -> string().
xaire_str_replace_loop(S, Needle, Rep, Pos, Acc) ->
    Hit = string_find(S, Needle, Pos),
    case (Hit < 0) of
        true -> bytes_concat(lists:reverse(al_cons(al_sub(S, Pos, al_len(S)), Acc)));
        false ->
            xaire_str_replace_loop(
                S,
                Needle,
                Rep,
                (Hit + al_len(Needle)),
                [Rep | al_cons(al_sub(S, Pos, Hit), Acc)]
            )
    end.

%% Substitutes recorded `(placeholder . raw-text)` pairs back into formatted program output.
% -spec xaire_apply_raw_subs(string(), xaae_pair_list(string(), string())) -> string().
xaire_apply_raw_subs(Text, Subs) ->
    case (Subs =:= nil orelse Subs =:= []) of
        true -> Text;
        false ->
            Pr = al_car(Subs),
            xaire_apply_raw_subs(xaire_str_replace_loop(Text, al_car(Pr), al_cdr(Pr), 0, nil), al_cdr(Subs))
    end.

%% Iteratively replaces `(xaire-fmt-raw-tag . text)` leaves with collision-free lowercase symbols for `format-program`.
% -spec xaire_subst_raw_loop(atom(), any(), xaae_any_list(), string(), integer(), xaae_pair_list(string(), string())) -> any().
xaire_subst_raw_loop(Mode, V, Stk, Pfx, Idx, Subs) ->
    case (Mode =:= enter) of
        true -> case ((is_list(V) andalso V =/= []) andalso (al_car(V) =:= fun xaire_fmt_raw_tag/1)) of
            true -> Tok = (Pfx ++ (number_to_string(Idx) ++ "z")),
            xaire_subst_raw_loop(
                ret,
                al_sym(Tok),
                Stk,
                Pfx,
                al_wrap((Idx + 1)),
                al_cons(al_cons(Tok, al_cdr(V)), Subs)
            );
            false -> case (is_list(V) andalso V =/= []) of
                true -> Col = xaire_collect_reified_pair(V, nil),
                Elems = lists:reverse(al_car(Col)),
                Tail = al_cdr(Col),
                xaire_subst_raw_loop(
                    enter,
                    al_car(Elems),
                    al_cons(['list-elems', al_cdr(Elems), nil, (not (Tail =:= nil orelse Tail =:= [])), Tail], Stk),
                    Pfx,
                    Idx,
                    Subs
                );
                false -> case (is_tuple(V) andalso element(1, V) =:= al_vec) of
                    true -> Items = xaire_vec_to_list(V),
                    case (Items =:= nil orelse Items =:= []) of
                        true -> xaire_subst_raw_loop(ret, al_vec([]), Stk, Pfx, Idx, Subs);
                        false ->
                            xaire_subst_raw_loop(
                                enter,
                                al_car(Items),
                                al_cons(['vec-items', al_cdr(Items), nil], Stk),
                                Pfx,
                                Idx,
                                Subs
                            )
                    end;
                    false -> xaire_subst_raw_loop(ret, V, Stk, Pfx, Idx, Subs)
                end
            end
        end;
        false -> case (Stk =:= nil orelse Stk =:= []) of
            true -> {values, V, Subs};
            false -> Fr = al_car(Stk),
            Rest = al_cdr(Stk),
            Ftag = al_car(Fr),
            case (Ftag =:= 'vec-items') of
                true -> Rem = al_nth(1, Fr),
                Ndone = al_cons(V, al_nth(2, Fr)),
                case (Rem =:= nil orelse Rem =:= []) of
                    true -> xaire_subst_raw_loop(ret, xaire_list_to_vec(lists:reverse(Ndone)), Rest, Pfx, Idx, Subs);
                    false ->
                        xaire_subst_raw_loop(
                            enter,
                            al_car(Rem),
                            al_cons(['vec-items', al_cdr(Rem), Ndone], Rest),
                            Pfx,
                            Idx,
                            Subs
                        )
                end;
                false -> case (Ftag =:= 'list-elems') of
                    true -> Rem_1 = al_nth(1, Fr),
                    Ndone_1 = al_cons(V, al_nth(2, Fr)),
                    HasTail = al_nth(3, Fr),
                    RawTail = al_nth(4, Fr),
                    case (not (Rem_1 =:= nil orelse Rem_1 =:= [])) of
                        true -> xaire_subst_raw_loop(
                            enter,
                            al_car(Rem_1),
                            al_cons(['list-elems', al_cdr(Rem_1), Ndone_1, HasTail, RawTail], Rest),
                            Pfx,
                            Idx,
                            Subs
                        );
                        false -> case al_truthy(HasTail) of
                            true -> xaire_subst_raw_loop(enter, RawTail, al_cons(['list-tail', Ndone_1], Rest), Pfx, Idx, Subs);
                            false -> xaire_subst_raw_loop(ret, lists:reverse(Ndone_1), Rest, Pfx, Idx, Subs)
                        end
                    end;
                    false -> xaire_subst_raw_loop(ret, xaire_rt_append_prefix(al_nth(1, Fr), V), Rest, Pfx, Idx, Subs)
                end
            end
        end
    end.

%% Formats a reified proper list of forms via host `format-program`, preserving any opaque AIR-L heap summaries.
% -spec xaire_format_program_reified(any(), boolean()) -> string().
xaire_format_program_reified(Rv, HasRaw) ->
    case (HasRaw =:= nil orelse HasRaw =:= []) of
        true -> format_program(Rv);
        false ->
            Pfx = xaire_fresh_raw_prefix(xaire_format_sexp_reified(Rv), "xairerawtok"),
            {values, Clean, Subs} = xaire_subst_raw_loop(enter, Rv, nil, Pfx, 0, nil),
            xaire_apply_raw_subs(format_program(Clean), Subs)
    end.

%% Runs public conversion, reader, and digest builtins on dereferenced arguments with source-style traps.
% -spec xaire_rt_text_op(string(), xaae_any_list(), xaae_gen_set(), xaae_int_map(), xaae_mem_map(), xaae_arena_stack()) -> any().
xaire_rt_text_op(Rname, Vals, Dgen, Agen, Mem, Astk) ->
    HmacP = (Rname =:= "rt_b_hmac_sha256"),
    N = case al_truthy(HmacP) of
        true -> 2;
        false -> 1
    end,
    Op = al_car(Vals),
    case (not (xaire_list_len(Vals) == N)) of
        true -> {values, nil, [trap, "arity", (Rname ++ " expects " ++ al_str(N) ++ " args")]};
        false ->
            {values, Okl, Lv} = xaire_deref_live_href(Op, Dgen, Agen),
            case (Okl =:= nil orelse Okl =:= []) of
                true -> {values, nil, Lv};
                false ->
                    {values, Ok, V} = xaire_deref_mem(Lv, Dgen, Mem),
                    case (Ok =:= nil orelse Ok =:= []) of
                        true -> {values, nil, V};
                        false -> case (Rname =:= "rt_b_number_to_string") of
                            true -> case is_number(V) of
                                true -> {values, true, [xaire_wrap_arena(number_to_string(V), Astk)]};
                                false -> {values, nil, [trap, "type", "Expected integer\n"]}
                            end;
                            false -> case (Rname =:= "rt_b_symbol_to_string") of
                                true -> case ((V =:= nil orelse V =:= []) orelse is_atom(V)) of
                                    true ->
                                        {values, true, [
    case (V =:= nil orelse V =:= []) of
        true -> "nil";
        false -> symbol_to_string(V)
    end
]};
                                    false -> {values, nil, [trap, "type", "Runtime type error\n"]}
                                end;
                                false -> case ((Rname =:= "rt_b_str") andalso is_list(V)) of
                                    true -> {values, true, [Op]};
                                    false -> case ((Rname =:= "rt_b_str") andalso
                                        (is_number(V) orelse
                                            is_float(V) orelse
                                            al_truthy(slicep(V)) orelse
                                            (V =:= nil orelse V =:= []) orelse
                                            is_atom(V))) of
                                        true -> {values, true, [xaire_wrap_arena(al_str(V), Astk)]};
                                        false -> case ((Rname =:= "rt_b_format_sexp") orelse
                                            (Rname =:= "rt_b_str") orelse
                                            (Rname =:= "rt_b_format_program")) of
                                            true -> {values, Okc, Err} = xaire_check_no_dead_wl([Op], Dgen, Agen),
                                            case (Okc =:= nil orelse Okc =:= []) of
                                                true -> {values, nil, Err};
                                                false ->
                                                    {values, Okr, Rv, HasRaw} = xaire_reify_sexp_val(Op, Mem, Dgen, Agen),
                                                    case (Okr =:= nil orelse Okr =:= []) of
                                                        true -> {values, nil, Rv};
                                                        false -> case (Rname =:= "rt_b_format_program") of
                                                            true -> case al_truthy(xaire_reify_proper_list_p(Rv)) of
                                                                true -> {values, true, [xaire_wrap_arena(xaire_format_program_reified(Rv, HasRaw), Astk)]};
                                                                false -> {values, nil, [trap, "type", "Expected pair\n"]}
                                                            end;
                                                            false -> {values, true, [xaire_wrap_arena(xaire_format_sexp_reified(Rv), Astk)]}
                                                        end
                                                    end
                                            end;
                                            false -> case (not is_list(V)) of
                                                true -> {values, nil, [trap, "type", "Expected string\n"]};
                                                false -> case (Rname =:= "rt_b_parse_lisp") of
                                                    true -> R = xaire_safe_parse_lisp(V),
                                                    case al_truthy(xaire_err_p(R)) of
                                                        true -> {values, nil, [trap, "user", al_cdr(R)]};
                                                        false -> {values, true, [xaire_wrap_arena(al_cdr(R), Astk)]}
                                                    end;
                                                    false -> case al_truthy(HmacP) of
                                                        true -> {values, Ok2, S} = xaire_deref_mem(al_nth(1, Vals), Dgen, Mem),
                                                        case (Ok2 =:= nil orelse Ok2 =:= []) of
                                                            true -> {values, nil, S};
                                                            false -> case (not is_list(S)) of
                                                                true -> {values, nil, [trap, "type", "Expected string\n"]};
                                                                false -> {values, true, [xaire_wrap_arena(hmac_sha256(V, S), Astk)]}
                                                            end
                                                        end;
                                                        false -> {values, true, [xaire_wrap_arena(sha256(V), Astk)]}
                                                    end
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

%% Uses the host fixnum operations after checking source-level arity and operand types.
% -spec xaire_rt_fx(string(), xaae_any_list(), xaae_gen_set()) -> any().
xaire_rt_fx(Op, Vals, Dgen) ->
    N = xaire_list_len(Vals),
    Unary = ((N == 1) andalso (Op =:= "fx-")),
    case (not (al_truthy(Unary) orelse (N == 2))) of
        true -> {values, nil, [trap, "arity", "Arity mismatch\n"]};
        false ->
            {values, Ok, Vs} = xaire_deref_list(Vals, Dgen, nil),
            case (Ok =:= nil orelse Ok =:= []) of
                true -> {values, nil, Vs};
                false ->
                    A = case al_truthy(Unary) of
                        true -> 0;
                        false -> al_car(Vs)
                    end,
                    B = case al_truthy(Unary) of
                        true -> al_car(Vs);
                        false -> al_nth(1, Vs)
                    end,
                    case (not (al_truthy(xaire_fixnum_p(A)) andalso al_truthy(xaire_fixnum_p(B)))) of
                        true -> {values, nil, [trap, "type", "Expected integer\n"]};
                        false -> case ((B == 0) andalso ((Op =:= "fx/") orelse (Op =:= "fxmod"))) of
                            true -> {values, nil, [trap, "div0", "Division by zero\n"]};
                            false -> {values, true, [
    case (Op =:= "fx+") of
        true -> al_wrap((A + B));
        false -> case (Op =:= "fx-") of
            true -> al_wrap((A - B));
            false -> case (Op =:= "fx*") of
                true -> al_wrap((A * B));
                false -> case (Op =:= "fx/") of
                    true -> al_wrap(al_div(A, B));
                    false -> case (Op =:= "fxmod") of
                        true -> al_mod(A, B);
                        false -> case (Op =:= "fx<") of
                            true -> (A < B);
                            false -> case (Op =:= "fx>") of
                                true -> (A > B);
                                false -> case (Op =:= "fx<=") of
                                    true -> (A =< B);
                                    false -> case (Op =:= "fx>=") of
                                        true -> (A >= B);
                                        false -> case (Op =:= "fx=") of
                                            true -> (A =:= B);
                                            false -> case (Op =:= "fxand") of
                                                true -> (A band B);
                                                false -> case (Op =:= "fxor") of
                                                    true -> (A bor B);
                                                    false -> case (Op =:= "fxxor") of
                                                        true -> (A bxor B);
                                                        false -> case (Op =:= "fxshl") of
                                                            true -> al_wrap((A bsl (B band 63)));
                                                            false -> (A bsr (B band 63))
                                                        end
                                                    end
                                                end
                                            end
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end
]}
                        end
                    end
            end
    end.

%% Maps each fixnum runtime entry point to its source-level builtin name.
% -spec xaire_rt_fx_name(string()) -> any().
xaire_rt_fx_name(Rname) ->
    case (Rname =:= "rt_b_fx_add") of
        true -> "fx+";
        false -> case ((Rname =:= "rt_b_fx_sub") orelse (Rname =:= "rt_b_fx_sub_v")) of
            true -> "fx-";
            false -> case (Rname =:= "rt_b_fx_mul") of
                true -> "fx*";
                false -> case (Rname =:= "rt_b_fx_div") of
                    true -> "fx/";
                    false -> case (Rname =:= "rt_b_fx_mod") of
                        true -> "fxmod";
                        false -> case (Rname =:= "rt_b_fx_lt") of
                            true -> "fx<";
                            false -> case (Rname =:= "rt_b_fx_gt") of
                                true -> "fx>";
                                false -> case (Rname =:= "rt_b_fx_le") of
                                    true -> "fx<=";
                                    false -> case (Rname =:= "rt_b_fx_ge") of
                                        true -> "fx>=";
                                        false -> case (Rname =:= "rt_b_fx_eq") of
                                            true -> "fx=";
                                            false -> case (Rname =:= "rt_b_fxand") of
                                                true -> "fxand";
                                                false -> case (Rname =:= "rt_b_fxor") of
                                                    true -> "fxor";
                                                    false -> case (Rname =:= "rt_b_fxxor") of
                                                        true -> "fxxor";
                                                        false -> case (Rname =:= "rt_b_fxshl") of
                                                            true -> "fxshl";
                                                            false -> case (Rname =:= "rt_b_fxshr") of
                                                                true -> "fxshr";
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

%% Extracts the element count of a host vec, AIR-H struct, or tag-5 heap vec/raw-struct href, returning `nil` otherwise.
% local
% -spec xaire_vec_len_val(any(), xaae_mem_map()) -> any().
xaire_vec_len_val(Dv, Mem) ->
    case (is_tuple(Dv) andalso element(1, Dv) =:= al_vec) of
        true -> al_len(Dv);
        false -> case al_truthy(xaire_tag_head_p(Dv, 'xaire-struct')) of
            true -> xaire_list_len(al_nth(2, Dv));
            false -> case (al_truthy(xaire_tag_head_p(Dv, 'xaire-href')) andalso (al_nth(2, Dv) == 5)) of
                true -> Addr = al_nth(1, Dv),
                Hk = xaire_href_hdr_kind(Addr, Mem),
                case (Hk =:= 104) of
                    true -> xaire_unwrap_int(xaire_mem_load(Mem, (Addr + 8), "i64"));
                    false -> case ((Hk =:= 120) orelse (Hk =:= 152)) of
                        true -> al_div((xaire_href_totb(Addr, Mem) - 8), 8);
                        false -> nil
                    end
                end;
                false -> nil
            end
        end
    end.

%% Reads element `idx-v` from a host vec, AIR-H struct, or tag-5 heap vec/raw-struct href, boxing raw fields in `astk`.
% local
% -spec xaire_vec_ref_val(any(), any(), string(), xaae_mem_map(), xaae_arena_stack()) -> any().
xaire_vec_ref_val(Dv, IdxV, Op, Mem, Astk) ->
    case (is_tuple(Dv) andalso element(1, Dv) =:= al_vec) of
        true -> xaire_ok_star_((idx(xaire_resolve_idx(IdxV, al_len(Dv), Op)))(), [{values, true, al_at(Dv, idx)}]);
        false -> case al_truthy(xaire_tag_head_p(Dv, 'xaire-struct')) of
            true -> Fs = al_nth(2, Dv),
            xaire_ok_star_(
                (idx(xaire_resolve_idx(IdxV, xaire_list_len(Fs), Op)))(),
                [{values, true, al_nth(idx, Fs)}]
            );
            false -> case (al_truthy(xaire_tag_head_p(Dv, 'xaire-href')) andalso (al_nth(2, Dv) == 5)) of
                true -> Addr = al_nth(1, Dv),
                Hk = xaire_href_hdr_kind(Addr, Mem),
                case (Hk =:= 104) of
                    true -> Vlen = xaire_unwrap_int(xaire_mem_load(Mem, (Addr + 8), "i64")),
                    xaire_ok_star_(
                        (idx(xaire_resolve_idx(IdxV, Vlen, Op)))(),
                        [{values, true, xaire_mem_load(Mem, ((Addr + 16) + (idx * 8)), "val")}]
                    );
                    false -> case ((Hk =:= 120) orelse (Hk =:= 152)) of
                        true -> Nfields = al_div((xaire_href_totb(Addr, Mem) - 8), 8),
                        xaire_ok_star_(
                            (idx(xaire_resolve_idx(IdxV, Nfields, Op)))(),
                            [{values, true, case (idx == 0) of
                                true -> xaire_mem_load(Mem, (Addr + 8), "val");
                                false -> case (Hk == 120) of
                                    true -> xaire_wrap_arena(
                                        xaire_unwrap_f64(xaire_mem_load(Mem, ((Addr + 16) + ((idx - 1) * 8)), "f64")),
                                        Astk
                                    );
                                    false -> Iv = xaire_unwrap_int(xaire_mem_load(Mem, ((Addr + 16) + ((idx - 1) * 8)), "i64")),
                                    case al_truthy(xaire_fixnum_p(Iv)) of
                                        true -> Iv;
                                        false -> xaire_wrap_arena(Iv, Astk)
                                    end
                                end
                            end}]
                        );
                        false -> xaire_trap("type", (Op ++ " expects vec or struct"))
                    end
                end;
                false -> xaire_trap("type", (Op ++ " expects vec or struct"))
            end
        end
    end.

%% Runtime routine fallback for call.rt / tailcall.rt
% !caps: !try
% -spec xaire_call_rt(string(), xaae_any_list(), xaae_state()) -> any().
xaire_call_rt(Rname, Vals, St) ->
    Astk = xaire_st_astk(St),
    Dgen = xaire_st_dgen(St),
    Agen = xaire_st_agen(St),
    Mem = xaire_st_mem(St),
    case Rname of
        AlCase_1 when AlCase_1 =:= "rt_b_car"; AlCase_1 =:= "rt_b_cdr"; AlCase_1 =:= "rt_b_caar"; AlCase_1 =:= "rt_b_cadr"; AlCase_1 =:= "rt_b_cdar"; AlCase_1 =:= "rt_b_cddr" -> xaire_rt_accessor(Rname, Vals, Dgen, Mem);
        AlCase_2 when AlCase_2 =:= "rt_b_len"; AlCase_2 =:= "rt_b_at"; AlCase_2 =:= "rt_b_elt" -> xaire_rt_sequence(Rname, Vals, Dgen, Mem, St);
        AlCase_3 when AlCase_3 =:= "rt_b_member"; AlCase_3 =:= "rt_b_assoc" -> xaire_req_arity(
            2,
            Rname,
            Vals,
            [xaire_rt_list_search(al_car(Vals), al_nth(1, Vals), (Rname =:= "rt_b_assoc"), Dgen, Mem)]
        );
        "rt_b_append" -> xaire_rt_append_loop(al_car(Vals), al_cdr(Vals), nil, Dgen, Mem, Astk);
        AlCase_4 when AlCase_4 =:= "rt_b_map_keys"; AlCase_4 =:= "rt_b_map_del"; AlCase_4 =:= "rt_b_map_from_pairs"; AlCase_4 =:= "rt_b_map_merge" -> xaire_rt_map_op(Rname, Vals, Dgen, Agen, Mem, Astk);
        AlCase_5 when AlCase_5 =:= "rt_b_str"; AlCase_5 =:= "rt_b_number_to_string"; AlCase_5 =:= "rt_b_symbol_to_string"; AlCase_5 =:= "rt_b_format_sexp"; AlCase_5 =:= "rt_b_format_program"; AlCase_5 =:= "rt_b_parse_lisp"; AlCase_5 =:= "rt_b_sha256"; AlCase_5 =:= "rt_b_hmac_sha256" -> xaire_rt_text_op(Rname, Vals, Dgen, Agen, Mem, Astk);
        "rt_b_future" -> xaire_req_arity(
            1,
            "rt_b_future",
            Vals,
            [xaire_ok_star_(
                (dc(xaire_deref(al_nth(0, Vals), Dgen)))(),
                [case al_truthy(xaire_tag_head_p(dc, 'xaire-clo')) of
                    true -> {values, true, [xaire_wrap_arena(xaire_mk_fut(al_nth(0, Vals)), Astk)]};
                    false -> xaire_trap("type", "rt_b_future expects closure")
                end]
            )]
        );
        AlCase_6 when AlCase_6 =:= "rt_b_futurep"; AlCase_6 =:= "rt_b_strbufp" -> xaire_req_arity(
            1,
            Rname,
            Vals,
            [begin
                Kind = case (Rname =:= "rt_b_strbufp") of
                    true -> "strbuf";
                    false -> "future"
                end,
                xaire_ok_star_(
                    (res(xaire_val_is_kind_p(al_car(Vals), Kind, Dgen, Mem)))(),
                    [{values, true, [
                        case al_truthy(res) of
                            true -> true;
                            false -> nil
                        end
                    ]}]
                )
            end]
        );
        AlCase_7 when AlCase_7 =:= "rt_cons_slow"; AlCase_7 =:= "rt_b_cons" -> xaire_req_arity(
            2,
            Rname,
            Vals,
            [{values, true, [xaire_wrap_arena(al_cons(al_nth(0, Vals), al_nth(1, Vals)), Astk)]}]
        );
        "rt_f64_box" -> xaire_req_arity(
            1,
            "rt_f64_box",
            Vals,
            [begin
                Fv = xaire_unwrap_f64(al_nth(0, Vals)),
                case is_float(Fv) of
                    true -> {values, true, [xaire_wrap_arena(Fv, Astk)]};
                    false -> xaire_trap("type", "rt_f64_box expects f64")
                end
            end]
        );
        "rt_f64_unbox" -> xaire_req_arity(
            1,
            "rt_f64_unbox",
            Vals,
            [xaire_ok_star_(
                (fv(xaire_rt_unbox_f64(al_nth(0, Vals), Dgen, Mem)))(),
                [{values, true, [xaire_mk_f64(fv)]}]
            )]
        );
        AlCase_8 when AlCase_8 =:= "rt_val_to_i64"; AlCase_8 =:= "rt_val_to_raw_i64" -> xaire_req_arity(
            1,
            Rname,
            Vals,
            [xaire_ok_star_(
                (dv(xaire_deref_mem(al_nth(0, Vals), Dgen, Mem)))(),
                [case (not is_number(dv)) of
                    true -> xaire_trap("type", (Rname ++ " expects integer"));
                    false -> case ((dv < -9223372036854775808) orelse (dv > 9223372036854775807)) of
                        true -> xaire_trap(
                            "overflow",
                            case (Rname =:= "rt_val_to_raw_i64") of
                                true -> "i64 overflow: value is outside the 64-bit raw i64 range (-9223372036854775808 to 9223372036854775807)";
                                false -> "rt_val_to_i64 integer out of i64 range"
                            end
                        );
                        false -> {values, true, [xaire_mk_i64(dv)]}
                    end
                end]
            )]
        );
        "rt_i64_to_val" -> xaire_req_arity(
            1,
            "rt_i64_to_val",
            Vals,
            [begin
                Iv = xaire_unwrap_int(al_nth(0, Vals)),
                case is_number(Iv) of
                    true ->
                        {values, true, [
                case al_truthy(xaire_fixnum_p(Iv)) of
                    true -> Iv;
                    false -> xaire_wrap_arena(Iv, Astk)
                end
            ]};
                    false -> xaire_trap("type", "rt_i64_to_val expects i64")
                end
            end]
        );
        "rt_w1d_in_nursery" -> xaire_req_arity(1, "rt_w1d_in_nursery", Vals, [{values, true, [xaire_mk_i64(0)]}]);
        AlCase_9 when AlCase_9 =:= "rt_b_f64_add"; AlCase_9 =:= "rt_b_f64_sub"; AlCase_9 =:= "rt_b_f64_mul"; AlCase_9 =:= "rt_b_f64_div" -> xaire_req_arity(
            2,
            Rname,
            Vals,
            [xaire_ok_star_(
                (fa(xaire_rt_unbox_f64(al_nth(0, Vals), Dgen, Mem)))(fb(xaire_rt_unbox_f64(al_nth(1, Vals), Dgen, Mem))),
                [begin
                    R = case Rname of
                        "rt_b_f64_add" -> (fa + fb);
                        "rt_b_f64_sub" -> (fa - fb);
                        "rt_b_f64_mul" -> (fa * fb);
                        _ -> (fa / fb)
                    end,
                    {values, true, [xaire_wrap_arena(R, Astk)]}
                end]
            )]
        );
        "rt_b_f64_sqrt" -> xaire_req_arity(
            1,
            "rt_b_f64_sqrt",
            Vals,
            [xaire_ok_star_(
                (fa(xaire_rt_unbox_f64(al_nth(0, Vals), Dgen, Mem)))(),
                [{values, true, [xaire_wrap_arena(f64sqrt(fa), Astk)]}]
            )]
        );
        AlCase_10 when AlCase_10 =:= "rt_b_f64_lt"; AlCase_10 =:= "rt_b_f64_gt"; AlCase_10 =:= "rt_b_f64_eq" -> xaire_req_arity(
            2,
            Rname,
            Vals,
            [xaire_ok_star_(
                (fa(xaire_rt_unbox_f64(al_nth(0, Vals), Dgen, Mem)))(fb(xaire_rt_unbox_f64(al_nth(1, Vals), Dgen, Mem))),
                [begin
                    Res = case Rname of
                        "rt_b_f64_lt" -> (fa < fb);
                        "rt_b_f64_gt" -> (fa > fb);
                        _ -> (fa == fb)
                    end,
                    {values, true, [
                    case al_truthy(Res) of
                        true -> true;
                        false -> nil
                    end
                ]}
                end]
            )]
        );
        AlCase_11 when AlCase_11 =:= "rt_add2"; AlCase_11 =:= "rt_sub2"; AlCase_11 =:= "rt_mul2"; AlCase_11 =:= "rt_div2"; AlCase_11 =:= "rt_mod2"; AlCase_11 =:= "rt_b_add"; AlCase_11 =:= "rt_b_sub"; AlCase_11 =:= "rt_b_mul" -> xaire_rt_num_binop(Rname, Vals, Dgen, Astk, Mem);
        AlCase_12 when AlCase_12 =:= "rt_add2_fold"; AlCase_12 =:= "rt_sub2_fold"; AlCase_12 =:= "rt_mul2_fold" -> xaire_rt_num_binop(xaire_rt_fold_base(Rname), Vals, Dgen, Astk, Mem);
        AlCase_13 when AlCase_13 =:= "rt_b_lt"; AlCase_13 =:= "rt_b_le"; AlCase_13 =:= "rt_b_gt"; AlCase_13 =:= "rt_b_ge"; AlCase_13 =:= "rt_b_num_eq" -> xaire_rt_num_cmp(Rname, Vals, Dgen, Mem);
        "rt_b_equal" -> xaire_req_arity(
            2,
            "rt_b_equal",
            Vals,
            [xaire_ok_star_(
                (eqr(xaire_deep_equal_wl([al_cons(al_nth(0, Vals), al_nth(1, Vals))], Dgen, Mem)))(),
                [{values, true, [
                    case al_truthy(eqr) of
                        true -> true;
                        false -> nil
                    end
                ]}]
            )]
        );
        "rt_b_numberp" -> xaire_req_arity(
            1,
            "rt_b_numberp",
            Vals,
            [xaire_ok_star_(
                (dv(xaire_deref_mem(al_nth(0, Vals), Dgen, Mem)))(),
                [{values, true, [
                    case ((not al_truthy(xaire_raw_p(dv))) andalso is_number(dv)) of
                        true -> true;
                        false -> nil
                    end
                ]}]
            )]
        );
        "rt_b_vec" -> {values, true, [xaire_wrap_arena(xaire_list_to_vec(Vals), Astk)]};
        AlCase_14 when AlCase_14 =:= "rt_b_vec_len"; AlCase_14 =:= "rt_b_length" -> xaire_req_arity(
            1,
            Rname,
            Vals,
            [xaire_ok_star_(
                (dv(xaire_deref_mem(al_nth(0, Vals), Dgen, Mem)))(),
                [begin
                    Vlen = xaire_vec_len_val(dv, Mem),
                    case (not (Vlen =:= nil orelse Vlen =:= [])) of
                        true -> {values, true, [Vlen]};
                        false -> case ((Rname =:= "rt_b_length") andalso is_list(dv)) of
                            true -> {values, true, [al_len(dv)]};
                            false -> case (Rname =:= "rt_b_length") of
                                true -> xaire_rt_list_length(dv, Dgen, Mem, 0);
                                false -> xaire_trap("type", "rt_b_vec_len expects vec or struct")
                            end
                        end
                    end
                end]
            )]
        );
        "rt_b_vec_ref" -> xaire_req_arity(
            2,
            "rt_b_vec_ref",
            Vals,
            [xaire_ok_star_(
                (dv(xaire_deref_mem(al_nth(0, Vals), Dgen, Mem)))(rv(xaire_vec_ref_val(dv, al_nth(1, Vals), "rt_b_vec_ref", Mem, Astk))),
                [{values, true, [rv]}]
            )]
        );
        AlCase_15 when AlCase_15 =:= "rt_b_vec_set"; AlCase_15 =:= "rt_fbip_vec_set" -> xaire_req_arity(
            3,
            Rname,
            Vals,
            [xaire_ok_star_(
                (dv(xaire_deref_mem(al_nth(0, Vals), Dgen, Mem)))(),
                [case (is_tuple(dv) andalso element(1, dv) =:= al_vec) of
                    true -> xaire_ok_star_(
                        (idx(xaire_resolve_idx(al_nth(1, Vals), al_len(dv), Rname)))(),
                        [{values, true, [xaire_wrap_arena(vec_set(dv, idx, al_nth(2, Vals)), Astk)]}]
                    );
                    false -> case al_truthy(xaire_tag_head_p(dv, 'xaire-struct')) of
                        true -> Fs = al_nth(2, dv),
                        xaire_ok_star_(
                            (idx(xaire_resolve_idx(al_nth(1, Vals), xaire_list_len(Fs), Rname)))(),
                            [{values, true, [xaire_wrap_arena(xaire_mk_struct(al_nth(1, dv), xaire_list_set(Fs, idx, al_nth(2, Vals))), Astk)]}]
                        );
                        false -> case (al_truthy(xaire_tag_head_p(dv, 'xaire-href')) andalso
                            (al_nth(2, dv) == 5) andalso
                            (xaire_href_hdr_kind(al_nth(1, dv), Mem) =:= 104)) of
                            true -> Addr = al_nth(1, dv),
                            Vlen_1 = xaire_unwrap_int(xaire_mem_load(Mem, (Addr + 8), "i64")),
                            xaire_ok_star_(
                                (idx(xaire_resolve_idx(al_nth(1, Vals), Vlen_1, Rname)))(),
                                [begin
                                    Nv = xaire_list_to_vec(xaire_href_vec_to_list(Mem, Addr, 0, Vlen_1, nil)),
                                    {values, true, [xaire_wrap_arena(vec_set(Nv, idx, al_nth(2, Vals)), Astk)]}
                                end]
                            );
                            false -> xaire_trap("type", (Rname ++ " expects vec or struct"))
                        end
                    end
                end]
            )]
        );
        "rt_b_string_eq_at" -> xaire_rt_string_eq_at(Vals, Dgen, Mem);
        "rt_b_string_join" -> xaire_rt_string_join(Vals, Dgen, Mem, Astk);
        "rt_b_string_length" -> xaire_req_arity(
            1,
            "rt_b_string_length",
            Vals,
            [xaire_ok_star_(
                (dv(xaire_deref_mem(al_nth(0, Vals), Dgen, Mem)))(),
                [case is_list(dv) of
                    true -> {values, true, [al_len(dv)]};
                    false -> xaire_trap("type", "rt_b_string_length expects string")
                end]
            )]
        );
        "rt_b_string_find" -> xaire_rt_string_find(Vals, Dgen);
        "rt_b_char_code_at" -> xaire_req_arity(
            2,
            "rt_b_char_code_at",
            Vals,
            [xaire_ok_star_(
                (dv(xaire_deref_mem(al_nth(0, Vals), Dgen, Mem)))(),
                [case (not is_list(dv)) of
                    true -> xaire_trap("type", "rt_b_char_code_at expects string");
                    false ->
                        xaire_ok_star_(
                            (idx(xaire_resolve_idx(al_nth(1, Vals), al_len(dv), "rt_b_char_code_at")))(),
                            [{values, true, [al_at(dv, idx)]}]
                        )
                end]
            )]
        );
        "rt_b_string_ref" -> xaire_req_arity(
            2,
            "rt_b_string_ref",
            Vals,
            [xaire_ok_star_(
                (dv(xaire_deref_mem(al_nth(0, Vals), Dgen, Mem)))(),
                [case (not is_list(dv)) of
                    true -> xaire_trap("type", "rt_b_string_ref expects string");
                    false ->
                        xaire_ok_star_(
                            (iv(xaire_req_fixnum(al_nth(1, Vals), Dgen, "rt_b_string_ref")))(idx(xaire_resolve_idx(iv, al_len(dv), "rt_b_string_ref"))),
                            [{values, true, [xaire_wrap_arena(string_ref(dv, idx), Astk)]}]
                        )
                end]
            )]
        );
        "rt_b_char_code" -> xaire_req_arity(
            1,
            "rt_b_char_code",
            Vals,
            [xaire_ok_star_(
                (dv(xaire_deref_mem(al_nth(0, Vals), Dgen, Mem)))(),
                [case (not is_list(dv)) of
                    true -> xaire_trap("type", "rt_b_char_code expects string");
                    false ->
                        {values, true, [
                    case (al_len(dv) == 0) of
                        true -> 0;
                        false -> char_code(dv)
                    end
                ]}
                end]
            )]
        );
        "rt_b_substring" -> xaire_req_arity(
            3,
            "rt_b_substring",
            Vals,
            [xaire_ok_star_(
                (ds(xaire_deref_mem(al_nth(0, Vals), Dgen, Mem)))(),
                [case (not is_list(ds)) of
                    true -> xaire_trap("type", "rt_b_substring expects string");
                    false ->
                        xaire_ok_star_(
                            (s0(xaire_req_fixnum(al_nth(1, Vals), Dgen, "rt_b_substring")))(e0(xaire_req_fixnum(al_nth(2, Vals), Dgen, "rt_b_substring"))),
                            [begin
                                Slen = al_len(ds),
                                Si = xaire_clamp_str_idx(s0, Slen),
                                Ei = xaire_clamp_str_idx(e0, Slen),
                                {values, true, [
                                xaire_wrap_arena(
                                    case (Ei =< Si) of
                                        true -> "";
                                        false -> al_sub(ds, Si, Ei)
                                    end,
                                    Astk
                                )
                            ]}
                            end]
                        )
                end]
            )]
        );
        "rt_b_string_downcase" -> xaire_req_arity(
            1,
            "rt_b_string_downcase",
            Vals,
            [xaire_ok_star_(
                (dv(xaire_deref_mem(al_nth(0, Vals), Dgen, Mem)))(),
                [case is_list(dv) of
                    true -> {values, true, [xaire_wrap_arena(string:lowercase(dv), Astk)]};
                    false -> xaire_trap("type", "rt_b_string_downcase expects string")
                end]
            )]
        );
        "rt_b_string_to_number" -> xaire_req_arity(
            1,
            "rt_b_string_to_number",
            Vals,
            [xaire_ok_star_(
                (dv(xaire_deref_mem(al_nth(0, Vals), Dgen, Mem)))(),
                [case (not is_list(dv)) of
                    true -> xaire_trap("type", "rt_b_string_to_number expects string");
                    false ->
                        Iv_1 = string_to_number(dv),
                        {values, true, [
                    case al_truthy(xaire_fixnum_p(Iv_1)) of
                        true -> Iv_1;
                        false -> xaire_wrap_arena(Iv_1, Astk)
                    end
                ]}
                end]
            )]
        );
        "rt_b_string_to_symbol" -> xaire_req_arity(
            1,
            "rt_b_string_to_symbol",
            Vals,
            [xaire_ok_star_(
                (dv(xaire_deref_mem(al_nth(0, Vals), Dgen, Mem)))(),
                [case is_list(dv) of
                    true -> {values, true, [al_sym(dv)]};
                    false -> xaire_trap("type", "rt_b_string_to_symbol expects string")
                end]
            )]
        );
        "rt_b_sym" -> xaire_req_arity(
            1,
            "rt_b_sym",
            Vals,
            [xaire_ok_star_(
                (dv(xaire_deref_mem(al_nth(0, Vals), Dgen, Mem)))(),
                [case ((not (dv =:= nil orelse dv =:= [])) andalso is_atom(dv)) of
                    true -> {values, true, [dv]};
                    false -> case is_list(dv) of
                        true -> {values, true, [al_sym(dv)]};
                        false -> case al_truthy(slicep(dv)) of
                            true -> {values, true, [al_sym(slice_to_string(dv))]};
                            false -> xaire_trap("type", "rt_b_sym expects symbol, string, or slice")
                        end
                    end
                end]
            )]
        );
        "rt_b_int" -> xaire_req_arity(
            1,
            "rt_b_int",
            Vals,
            [xaire_ok_star_(
                (dv(xaire_deref_mem(al_nth(0, Vals), Dgen, Mem)))(),
                [case al_truthy(xaire_raw_p(dv)) of
                    true -> xaire_trap("type", "rt_b_int expects number, f64, or string");
                    false -> case (is_number(dv) andalso (not is_float(dv))) of
                        true -> {values, true, [
                    case al_truthy(xaire_fixnum_p(dv)) of
                        true -> dv;
                        false -> xaire_wrap_arena(dv, Astk)
                    end
                ]};
                        false -> case is_list(dv) of
                            true -> Iv_2 = string_to_number(dv),
                            {values, true, [
                    case al_truthy(xaire_fixnum_p(Iv_2)) of
                        true -> Iv_2;
                        false -> xaire_wrap_arena(Iv_2, Astk)
                    end
                ]};
                            false -> case is_float(dv) of
                                true -> xaire_rt_f64_to_int(dv, Astk);
                                false -> xaire_trap("type", "rt_b_int expects number, f64, or string")
                            end
                        end
                    end
                end]
            )]
        );
        "rt_b_f64" -> xaire_req_arity(
            1,
            "rt_b_f64",
            Vals,
            [xaire_ok_star_(
                (dv(xaire_deref_mem(al_nth(0, Vals), Dgen, Mem)))(),
                [case al_truthy(xaire_raw_p(dv)) of
                    true -> xaire_trap("type", "rt_b_f64 expects number or string");
                    false -> case is_float(dv) of
                        true -> {values, true, [xaire_wrap_arena(dv, Astk)]};
                        false -> case (is_number(dv) orelse is_list(dv)) of
                            true -> {values, true, [xaire_wrap_arena(al_f64(dv), Astk)]};
                            false -> xaire_trap("type", "rt_b_f64 expects number or string")
                        end
                    end
                end]
            )]
        );
        "rt_b_f64_to_int" -> xaire_req_arity(
            1,
            "rt_b_f64_to_int",
            Vals,
            [xaire_ok_star_(
                (fv(xaire_rt_unbox_f64(al_nth(0, Vals), Dgen, Mem)))(),
                [xaire_rt_f64_to_int(fv, Astk)]
            )]
        );
        "rt_b_f64_to_str" -> xaire_req_arity(
            1,
            "rt_b_f64_to_str",
            Vals,
            [xaire_ok_star_(
                (dv(xaire_deref_live_href(al_nth(0, Vals), Dgen, Agen)))(),
                [begin
                    {values, Okf, Fv_1} = xaire_rt_unbox_f64(dv, Dgen, Mem),
                    case al_truthy(Okf) of
                        true -> {values, true, [xaire_wrap_arena(al_str(Fv_1), Astk)]};
                        false -> case (al_truthy(xaire_tag_head_p(Fv_1, trap)) andalso (al_nth(1, Fv_1) =:= "type")) of
                            true -> xaire_trap("type", "Expected integer");
                            false -> {values, nil, Fv_1}
                        end
                    end
                end]
            )]
        );
        "rt_f64_to_str_raw" -> xaire_req_arity(
            1,
            "rt_f64_to_str_raw",
            Vals,
            [begin
                Fv_2 = xaire_unwrap_f64(al_nth(0, Vals)),
                case is_float(Fv_2) of
                    true -> {values, true, [xaire_wrap_arena(al_str(Fv_2), Astk)]};
                    false -> xaire_trap("type", "rt_f64_to_str_raw expects f64")
                end
            end]
        );
        "rt_b_nth" -> xaire_req_arity(
            2,
            "rt_b_nth",
            Vals,
            [xaire_ok_star_(
                (idx(xaire_req_fixnum(al_nth(0, Vals), Dgen, "rt_b_nth")))(),
                [case (idx < 0) of
                    true -> {values, true, [nil]};
                    false -> xaire_rt_nth_loop(idx, al_nth(1, Vals), Dgen, Mem)
                end]
            )]
        );
        "rt_b_reverse" -> xaire_req_arity(
            1,
            "rt_b_reverse",
            Vals,
            [xaire_ok_star_(
                (revl(xaire_rt_reverse_loop(al_nth(0, Vals), nil, Dgen, Mem)))(),
                [{values, true, [xaire_wrap_arena(revl, Astk)]}]
            )]
        );
        AlCase_16 when AlCase_16 =:= "rt_str_append2"; AlCase_16 =:= "rt_b_string_append" -> case ((Rname =:= "rt_str_append2") andalso (not (xaire_list_len(Vals) == 2))) of
            true -> xaire_trap("arity", "rt_str_append2 expects 2 args");
            false ->
                xaire_ok_star_(
                    (dvals(xaire_deref_list(Vals, Dgen, nil)))(),
                    [case al_truthy(xaire_all_strs_p(dvals)) of
                        true -> {values, true, [xaire_wrap_arena(bytes_concat(dvals), Astk)]};
                        false -> xaire_trap("type", (Rname ++ " expects strings"))
                    end]
                )
        end;
        "rt_b_make_map" -> xaire_req_arity(0, "rt_b_make_map", Vals, [{values, true, [xaire_wrap_arena(#{}, Astk)]}]);
        "rt_b_map_len" -> xaire_req_arity(
            1,
            "rt_b_map_len",
            Vals,
            [xaire_ok_star_(
                (dm(xaire_deref_live_href(al_nth(0, Vals), Dgen, Agen)))(),
                [case is_map(dm) of
                    true -> {values, true, [xaire_map_count(dm)]};
                    false -> case (al_truthy(xaire_tag_head_p(dm, 'xaire-href')) andalso
                        (al_nth(2, dm) == 5) andalso
                        (xaire_href_hdr_kind(al_nth(1, dm), Mem) =:= 168)) of
                        true -> {values, true, [xaire_unwrap_int(xaire_mem_load(Mem, (al_nth(1, dm) + 8), "i64"))]};
                        false -> xaire_trap("type", "Expected map")
                    end
                end]
            )]
        );
        AlCase_17 when AlCase_17 =:= "rt_b_map_get"; AlCase_17 =:= "rt_b_map_get_sym_raw"; AlCase_17 =:= "rt_b_map_get_raw" -> xaire_req_arity(
            2,
            Rname,
            Vals,
            [xaire_ok_star_(
                (dm(xaire_deref_mem(al_nth(0, Vals), Dgen, Mem)))(a__err(xaire_check_no_dead_wl([al_nth(1, Vals)], Dgen, Agen)), dk(xaire_deref_mem(al_nth(1, Vals), Dgen, Mem))),
                [case is_map(dm) of
                    true -> {values, true, [xaire_map_get_key(dm, dk, Mem)]};
                    false -> xaire_trap("type", (Rname ++ " expects map"))
                end]
            )]
        );
        AlCase_18 when AlCase_18 =:= "rt_b_map_has"; AlCase_18 =:= "rt_b_map_has_sym_raw"; AlCase_18 =:= "rt_b_map_has_raw" -> xaire_req_arity(
            2,
            Rname,
            Vals,
            [xaire_ok_star_(
                (dm(xaire_deref_mem(al_nth(0, Vals), Dgen, Mem)))(),
                [case (not is_map(dm)) of
                    true -> xaire_trap("type", (Rname ++ " expects map"));
                    false ->
                        xaire_ok_star_(
                            (a__err(xaire_check_no_dead_wl([al_nth(1, Vals)], Dgen, Agen)))(dk(xaire_deref_mem(al_nth(1, Vals), Dgen, Mem))),
                            [{values, true, [
                                case maps:is_key(xaire_map_key(dk, Mem), dm) of
                                    true -> true;
                                    false -> nil
                                end
                            ]}]
                        )
                end]
            )]
        );
        AlCase_19 when AlCase_19 =:= "rt_b_map_put"; AlCase_19 =:= "rt_fbip_map_put" -> xaire_req_arity(
            3,
            Rname,
            Vals,
            [xaire_ok_star_(
                (dm(xaire_deref_mem(al_nth(0, Vals), Dgen, Mem)))(a__err(xaire_check_no_dead_wl([al_nth(1, Vals)], Dgen, Agen)), dk(xaire_deref_mem(al_nth(1, Vals), Dgen, Mem))),
                [case is_map(dm) of
                    true -> {values, true, [xaire_wrap_arena(xaire_map_put_key(dm, dk, al_nth(2, Vals), Mem), Astk)]};
                    false -> xaire_trap("type", (Rname ++ " expects map"))
                end]
            )]
        );
        "rt_fbip_reverse" -> case ((xaire_list_len(Vals) < 1) orelse (xaire_list_len(Vals) > 2)) of
            true -> xaire_trap("arity", "rt_fbip_reverse expects 1 or 2 args");
            false ->
                Tail = case (xaire_list_len(Vals) >= 2) of
                    true -> al_nth(1, Vals);
                    false -> nil
                end,
                xaire_ok_star_(
                    (revl(xaire_rev_append_deref(al_nth(0, Vals), Tail, Dgen, Mem)))(),
                    [{values, true, [xaire_wrap_arena(revl, Astk)]}]
                )
        end;
        AlCase_20 when AlCase_20 =:= "rt_slice_chk"; AlCase_20 =:= "rt_str_range_to_str"; AlCase_20 =:= "rt_str_range_to_sym" -> xaire_req_arity(
            3,
            Rname,
            Vals,
            [xaire_ok_star_(
                (rinfo(xaire_check_str_range(al_nth(0, Vals), al_nth(1, Vals), al_nth(2, Vals), Dgen, Rname)))(),
                [case Rname of
                    "rt_slice_chk" -> {values, true, [nil]};
                    "rt_str_range_to_str" -> {values, true, [xaire_wrap_arena(al_sub(al_nth(0, rinfo), al_nth(1, rinfo), al_nth(2, rinfo)), Astk)]};
                    _ -> {values, true, [al_sym(al_sub(al_nth(0, rinfo), al_nth(1, rinfo), al_nth(2, rinfo)))]}
                end]
            )]
        );
        "rt_map_get_str_range" -> xaire_req_arity(
            4,
            "rt_map_get_str_range",
            Vals,
            [xaire_ok_star_(
                (dm(xaire_deref_mem(al_nth(0, Vals), Dgen, Mem)))(),
                [case (not is_map(dm)) of
                    true -> xaire_trap("type", "rt_map_get_str_range expects map");
                    false ->
                        xaire_ok_star_(
                            (rinfo(xaire_check_str_range(al_nth(1, Vals), al_nth(2, Vals), al_nth(3, Vals), Dgen, Rname)))(),
                            [{values, true, [xaire_mkv_val(maps:get(al_sub(al_nth(0, rinfo), al_nth(1, rinfo), al_nth(2, rinfo)), dm, nil))]}]
                        )
                end]
            )]
        );
        "rt_str_range_eq" -> xaire_req_arity(
            4,
            "rt_str_range_eq",
            Vals,
            [xaire_ok_star_(
                (rinfo(xaire_check_str_range(al_nth(0, Vals), al_nth(1, Vals), al_nth(2, Vals), Dgen, Rname)))(d4(xaire_deref(al_nth(3, Vals), Dgen))),
                [case (is_list(d4) orelse al_truthy(slicep(d4))) of
                    true ->
                        S4 = case al_truthy(slicep(d4)) of
                            true -> slice_to_string(d4);
                            false -> d4
                        end,
                        {values, true, [
                    case (al_sub(al_nth(0, rinfo), al_nth(1, rinfo), al_nth(2, rinfo)) =:= S4) of
                        true -> true;
                        false -> nil
                    end
                ]};
                    false -> {values, true, [nil]}
                end]
            )]
        );
        "rt_b_put" -> xaire_req_arity(
            3,
            "rt_b_put",
            Vals,
            [xaire_ok_star_(
                (coll(xaire_deref_mem(al_nth(0, Vals), Dgen, Mem)))(),
                [case is_map(coll) of
                    true -> xaire_ok_star_(
                        (a__err(xaire_check_no_dead_wl([al_nth(1, Vals)], Dgen, Agen)))(dk(xaire_deref_mem(al_nth(1, Vals), Dgen, Mem))),
                        [{values, true, [xaire_wrap_arena(xaire_map_put_key(coll, dk, al_nth(2, Vals), Mem), Astk)]}]
                    );
                    false -> case (is_tuple(coll) andalso element(1, coll) =:= al_vec) of
                        true -> xaire_ok_star_(
                            (idx(xaire_resolve_idx(al_nth(1, Vals), al_len(coll), "rt_b_put")))(),
                            [{values, true, [xaire_wrap_arena(vec_set(coll, idx, al_nth(2, Vals)), Astk)]}]
                        );
                        false -> case ((is_tuple(coll) andalso element(1, coll) =:= al_vec) orelse
                            (is_tuple(coll) andalso element(1, coll) =:= al_vec) orelse
                            (is_tuple(coll) andalso element(1, coll) =:= al_vec) orelse
                            (is_tuple(coll) andalso element(1, coll) =:= al_vec) orelse
                            (is_tuple(coll) andalso element(1, coll) =:= al_vec)) of
                            true -> xaire_call_packed_rt(Rname, al_cons(3, put), Vals, St);
                            false -> xaire_trap("type", "rt_b_put expects map or vec")
                        end
                    end
                end]
            )]
        );
        _ -> case al_truthy(string_eq_at(Rname, 0, "rt_b_fx")) of
            true -> Op = xaire_rt_fx_name(Rname),
            case (Op =:= nil orelse Op =:= []) of
                true -> xaire_trap("user", ("unknown runtime routine: " ++ Rname));
                false -> xaire_rt_fx(Op, Vals, Dgen)
            end;
            false -> Pspec = xaire_packed_rt_spec(Rname),
            case (not (Pspec =:= nil orelse Pspec =:= [])) of
                true -> xaire_call_packed_rt(Rname, Pspec, Vals, St);
                false ->
                    Bspec = xaire_byte_op(Rname),
                    case (Bspec =:= nil orelse Bspec =:= []) of
                        true -> xaire_trap("user", ("unknown runtime routine: " ++ Rname));
                        false -> xaire_call_byte_op(Bspec, Vals, St)
                    end
            end
        end
    end.

%% Checks that every element in a list is a host string for string concatenation routines.
% -spec xaire_all_strs_p(xaae_any_list()) -> boolean().
xaire_all_strs_p(Xs) ->
    xaire_list_every(fun(X) -> is_list(X) end, Xs).

%% Dereferences every element of a list against `dead-gens`, trapping immediately on any dead arena object.
% -spec xaire_deref_list(xaae_any_list(), xaae_gen_set(), xaae_any_list()) -> {boolean(), any()}.
xaire_deref_list(Xs, DeadGens, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> {values, true, lists:reverse(Acc)};
        false ->
            {values, Ok, Dv} = xaire_deref(al_car(Xs), DeadGens),
            case (Ok =:= nil orelse Ok =:= []) of
                true -> {values, nil, Dv};
                false -> xaire_deref_list(al_cdr(Xs), DeadGens, al_cons(Dv, Acc))
            end
    end.

%% Check integer index (raw i64 or val int) and support negative indexing
% -spec xaire_resolve_idx(any(), integer(), string()) -> any().
xaire_resolve_idx(Iv, LenN, Opname) ->
    Idx = xaire_unwrap_strict_int(Iv),
    case (Idx =:= nil orelse Idx =:= []) of
        true -> {values, nil, [trap, "type", (Opname ++ ": index must be integer")]};
        false -> Idx1 = case (Idx < 0) of
            true -> (LenN + Idx);
            false -> Idx
        end,
        case ((Idx1 < 0) orelse (Idx1 >= LenN)) of
            true ->
                {values, nil, [
    trap,
    "bounds",
    (Opname ++ ": index " ++ (al_str(Idx) ++ (" out of bounds [0.." ++ (al_str(LenN) ++ ")"))))
]};
            false -> {values, true, Idx1}
        end
    end.

%% Evaluate generic AIR-H arithmetic with the same integer/f64 split as native code.
% -spec xaire_eval_h_num_op(string(), any(), any(), xaae_arena_stack()) -> any().
xaire_eval_h_num_op(Op, A, B, Astk) ->
    case (is_float(A) andalso is_float(B) andalso (not (Op =:= "h.mod"))) of
        true -> {values, true, xaire_boxed_f64_binop(Op, A, B, Astk)};
        false -> case ((not is_number(A)) orelse (not is_number(B))) of
            true -> {values, nil, [trap, "type", (Op ++ ": expected integer operands")]};
            false -> case (Op =:= "h.add") of
                true -> R = (A + B),
                {values, true, case al_truthy(xaire_fixnum_p(R)) of
    true -> R;
    false -> xaire_wrap_arena(R, Astk)
end};
                false -> case (Op =:= "h.sub") of
                    true -> R_1 = (A - B),
                    {values, true, case al_truthy(xaire_fixnum_p(R_1)) of
    true -> R_1;
    false -> xaire_wrap_arena(R_1, Astk)
end};
                    false -> case (Op =:= "h.mul") of
                        true -> R_2 = (A * B),
                        {values, true, case al_truthy(xaire_fixnum_p(R_2)) of
    true -> R_2;
    false -> xaire_wrap_arena(R_2, Astk)
end};
                        false -> case (Op =:= "h.div") of
                            true -> case (B == 0) of
                                true -> {values, nil, [trap, "div0", "h.div division by zero"]};
                                false ->
                                    R_3 = al_div(A, B),
                                    {values, true, case al_truthy(xaire_fixnum_p(R_3)) of
    true -> R_3;
    false -> xaire_wrap_arena(R_3, Astk)
end}
                            end;
                            false -> case (Op =:= "h.mod") of
                                true -> case (B == 0) of
                                    true -> {values, nil, [trap, "div0", "h.mod division by zero"]};
                                    false ->
                                        R_4 = al_mod(A, B),
                                        {values, true, case al_truthy(xaire_fixnum_p(R_4)) of
    true -> R_4;
    false -> xaire_wrap_arena(R_4, Astk)
end}
                                end;
                                false -> {values, nil, [trap, "user", ("unknown h num op " ++ Op)]}
                            end
                        end
                    end
                end
            end
        end
    end.

%% Evaluates 61-bit wrapping fixnum arithmetic and bitwise/shift-mod-64 ops (`h.fx.*`), trapping on non-fixnums or div0.
% -spec xaire_eval_h_fx_op(string(), any(), any()) -> any().
xaire_eval_h_fx_op(Op, A, B) ->
    case ((not al_truthy(xaire_fixnum_p(A))) orelse (not al_truthy(xaire_fixnum_p(B)))) of
        true -> {values, nil, [trap, "type", (Op ++ ": expected fixnum operands")]};
        false -> case (Op =:= "h.fx.add") of
            true -> {values, true, xaire_fx_wrap((A + B))};
            false -> case (Op =:= "h.fx.sub") of
                true -> {values, true, xaire_fx_wrap((A - B))};
                false -> case (Op =:= "h.fx.mul") of
                    true -> {values, true, xaire_fx_wrap((A * B))};
                    false -> case (Op =:= "h.fx.div") of
                        true -> case (B == 0) of
                            true -> {values, nil, [trap, "div0", "h.fx.div division by zero"]};
                            false -> {values, true, xaire_fx_wrap(al_div(A, B))}
                        end;
                        false -> case (Op =:= "h.fx.mod") of
                            true -> case (B == 0) of
                                true -> {values, nil, [trap, "div0", "h.fx.mod division by zero"]};
                                false -> {values, true, xaire_fx_wrap(al_mod(A, B))}
                            end;
                            false -> case (Op =:= "h.fx.and") of
                                true -> {values, true, (A band B)};
                                false -> case (Op =:= "h.fx.or") of
                                    true -> {values, true, (A bor B)};
                                    false -> case (Op =:= "h.fx.xor") of
                                        true -> {values, true, (A bxor B)};
                                        false -> case (Op =:= "h.fx.shl") of
                                            true -> {values, true, al_wrap((A bsl ((B band 63) band 63)))};
                                            false -> case (Op =:= "h.fx.shr") of
                                                true -> {values, true, (A bsr ((B band 63) band 63))};
                                                false -> {values, nil, [trap, "user", ("unknown h.fx op " ++ Op)]}
                                            end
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

%% Evaluate AIR-H identity, deep equality, and fixnum or generic numeric comparisons.
% -spec xaire_eval_h_cmp(string(), any(), any(), xaae_gen_set(), xaae_mem_map()) -> any().
xaire_eval_h_cmp(Op, A, B, DeadGens, Mem) ->
    case Op of
        AlCase_1 when AlCase_1 =:= "h.eq"; AlCase_1 =:= "h.ne" -> Same = case (al_truthy(xaire_tag_head_p(A, 'xaire-href')) andalso
            al_truthy(xaire_tag_head_p(B, 'xaire-href'))) of
            true -> ((al_nth(1, A) == al_nth(1, B)) andalso (al_nth(2, A) == al_nth(2, B)));
            false -> (A =:= B)
        end,
        {values, true, xaire_mk_b1(
    case (Op =:= "h.eq") of
        true -> Same;
        false -> (not al_truthy(Same))
    end
)};
        "h.equal" -> xaire_ok_star_(
            (eqr(xaire_deep_equal_wl([al_cons(A, B)], DeadGens, Mem)))(),
            [{values, true, xaire_mk_b1(eqr)}]
        );
        AlCase_2 when AlCase_2 =:= "h.fx.eq"; AlCase_2 =:= "h.fx.lt"; AlCase_2 =:= "h.fx.le"; AlCase_2 =:= "h.fx.gt"; AlCase_2 =:= "h.fx.ge" -> case ((not al_truthy(xaire_fixnum_p(A))) orelse (not al_truthy(xaire_fixnum_p(B)))) of
            true -> xaire_trap("type", (Op ++ ": expected fixnum operands"));
            false ->
                {values, true, xaire_mk_b1(
    case Op of
        "h.fx.eq" -> (A == B);
        "h.fx.lt" -> (A < B);
        "h.fx.le" -> (A =< B);
        "h.fx.gt" -> (A > B);
        _ -> (A >= B)
    end
)}
        end;
        _ -> xaire_ok_star_(
            (aa(xaire_deref_mem(A, DeadGens, Mem)))(bb(xaire_deref_mem(B, DeadGens, Mem))),
            [case (is_number(aa) andalso is_number(bb)) of
                true -> {values, true, xaire_mk_b1(
                case Op of
                    "h.num.eq" -> (aa == bb);
                    "h.lt" -> (aa < bb);
                    "h.le" -> (aa =< bb);
                    "h.gt" -> (aa > bb);
                    "h.ge" -> (aa >= bb);
                    _ -> nil
                end
            )};
                false -> case (((Op =:= "h.num.eq") orelse (Op =:= "h.lt") orelse (Op =:= "h.gt")) andalso
                    is_float(aa) andalso
                    is_float(bb)) of
                    true -> {values, true, xaire_mk_b1(xaire_boxed_f64_cmp(Op, aa, bb))};
                    false -> xaire_trap("type", (Op ++ ": expected integer operands"))
                end
            end]
        )
    end.

%% Evaluates width-masked AIR-L binary integer ops, including `l.sdiv`/`l.srem` INT64_MIN/-1
%% edge cases, 128-bit high-half multiplies (`l.mulh`/`l.umulh`), and `l.rotr32`.
% -spec xaire_eval_l_int2(string(), any(), any(), integer()) -> any().
xaire_eval_l_int2(Op, A, B, W) ->
    Wty = case (W == 64) of
        true -> "i64";
        false -> ("i" ++ al_str(W))
    end,
    case Op of
        "l.add" -> {values, true, xaire_mk_int_typed((A + B), Wty)};
        "l.sub" -> {values, true, xaire_mk_int_typed((A - B), Wty)};
        "l.mul" -> {values, true, xaire_mk_int_typed((A * B), Wty)};
        "l.and" -> {values, true, xaire_mk_int_typed(xaire_u64_and(A, B), Wty)};
        "l.or" -> {values, true, xaire_mk_int_typed(xaire_u64_or(A, B), Wty)};
        "l.xor" -> {values, true, xaire_mk_int_typed(xaire_u64_xor(A, B), Wty)};
        "l.shl" -> {values, true, xaire_mk_i64(xaire_int_wrap((xaire_uwrap(A, W) * xaire_pow2(al_mod(B, 64))), W))};
        "l.shr" -> {values, true, xaire_mk_i64(xaire_int_wrap(al_div(xaire_uwrap(A, W), xaire_pow2(al_mod(B, 64))), W))};
        "l.sar" -> {values, true, xaire_mk_i64(xaire_int_wrap(al_div(xaire_int_wrap(A, W), xaire_pow2(al_mod(B, 64))), W))};
        AlCase_1 when AlCase_1 =:= "l.sdiv"; AlCase_1 =:= "l.srem" -> Sa = xaire_int_wrap(A, W),
        Sb = xaire_int_wrap(B, W),
        Wmin = (0 - xaire_pow2((W - 1))),
        case (Sb == 0) of
            true -> xaire_trap("div0", (Op ++ " division by zero"));
            false -> case ((Sa == Wmin) andalso (Sb == -1)) of
                true -> {values, true, xaire_mk_i64(
    case (Op =:= "l.sdiv") of
        true -> Wmin;
        false -> 0
    end
)};
                false -> {values, true, xaire_mk_i64(
    xaire_int_wrap(
        case (Op =:= "l.sdiv") of
            true -> xaire_trunc_div(Sa, Sb);
            false -> xaire_trunc_rem(Sa, Sb)
        end,
        W
    )
)}
            end
        end;
        AlCase_2 when AlCase_2 =:= "l.udiv"; AlCase_2 =:= "l.urem" -> Ua = xaire_uwrap(A, W),
        Ub = xaire_uwrap(B, W),
        case (Ub == 0) of
            true -> xaire_trap("div0", (Op ++ " division by zero"));
            false ->
                {values, true, xaire_mk_i64(
    xaire_int_wrap(
        case (Op =:= "l.udiv") of
            true -> al_div(Ua, Ub);
            false -> al_mod(Ua, Ub)
        end,
        W
    )
)}
        end;
        "l.mulh" -> {values, true, xaire_mk_i64(xaire_i64_wrap(al_div((xaire_i64_wrap(A) * xaire_i64_wrap(B)), xaire_u64_mod())))};
        "l.umulh" -> {values, true, xaire_mk_i64(xaire_i64_wrap(al_div((xaire_uwrap(A, 64) * xaire_uwrap(B, 64)), xaire_u64_mod())))};
        "l.rotr32" -> {values, true, xaire_mk_i64(xaire_rotr32(A, B, W))};
        _ -> xaire_trap("user", ("unknown l int2 op " ++ Op))
    end.

%% Maps a host boxed tag-5 value (vec, struct, map, f64, typed vecs, etc.) to its Alien heap header subtag byte.
xaire_host_tag5_subtag(Dv) ->
    case (is_tuple(Dv) andalso element(1, Dv) =:= al_vec) of
        true -> 104;
        false -> case al_truthy(xaire_tag_head_p(Dv, 'xaire-struct')) of
            true -> Ki = xaire_kind_info(al_nth(1, Dv)),
            case (Ki =:= nil orelse Ki =:= []) of
                true -> 104;
                false -> al_nth(0, Ki)
            end;
            false -> case is_map(Dv) of
                true -> 168;
                false -> case is_float(Dv) of
                    true -> 216;
                    false -> case al_truthy(slicep(Dv)) of
                        true -> 200;
                        false -> case al_truthy(strbufp(Dv)) of
                            true -> 208;
                            false -> case (is_tuple(Dv) andalso element(1, Dv) =:= al_vec) of
                                true -> 56;
                                false -> case (is_tuple(Dv) andalso element(1, Dv) =:= al_vec) of
                                    true -> 88;
                                    false -> case (is_tuple(Dv) andalso element(1, Dv) =:= al_vec) of
                                        true -> 136;
                                        false -> case (is_tuple(Dv) andalso element(1, Dv) =:= al_vec) of
                                            true -> 184;
                                            false -> case (is_tuple(Dv) andalso element(1, Dv) =:= al_vec) of
                                                true -> 248;
                                                false -> case is_pid(Dv) of
                                                    true -> 72;
                                                    false -> case ((is_tuple(Dv) andalso element(1, Dv) =:= al_future) orelse
                                                        al_truthy(xaire_tag_head_p(Dv, 'xaire-fut'))) of
                                                        true -> 176;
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
    end.

%% Fast-path `l.load*` over host-represented boxed values (pairs, closures, f64, vecs, strings, maps, headers at -5).
% -spec xaire_host_load_shortcut(string(), any(), any(), any(), xaae_gen_set()) -> any().
xaire_host_load_shortcut(Op, Mty, Base, Off, Dgen) ->
    case (not ((Op =:= "l.load") orelse (Op =:= "l.load.imm") orelse (Op =:= "l.load.vol"))) of
        true -> {values, nil, nil};
        false ->
            {values, Okd, Dv} = xaire_deref(Base, Dgen),
            case (Okd =:= nil orelse Okd =:= []) of
                true -> {values, err, Dv};
                false -> case ((is_list(Dv) andalso Dv =/= []) andalso
                    (not al_truthy(xaire_raw_p(Dv))) andalso
                    (not al_truthy(xaire_special_val_p(Dv)))) of
                    true -> case (Off == 7) of
                        true -> {values, true, al_car(Dv)};
                        false -> case (Off == 15) of
                            true -> {values, true, al_cdr(Dv)};
                            false -> {values, nil, nil}
                        end
                    end;
                    false -> case al_truthy(xaire_tag_head_p(Dv, 'xaire-clo')) of
                        true -> case ((Off >= 36) andalso (al_mod((Off - 36), 8) == 0)) of
                            true ->
                                Idx = al_div((Off - 36), 8),
                                Caps = al_nth(2, Dv),
                                case ((Idx >= 0) andalso (Idx < xaire_list_len(Caps))) of
                                    true -> {values, true, al_nth(Idx, Caps)};
                                    false -> {values, nil, nil}
                                end;
                            false -> {values, nil, nil}
                        end;
                        false -> case (is_float(Dv) andalso (Off == 3)) of
                            true -> {values, true, xaire_mk_f64(Dv)};
                            false -> case ((is_tuple(Dv) andalso element(1, Dv) =:= al_vec) andalso (Off == 3)) of
                                true -> {values, true, xaire_mk_i64(al_len(Dv))};
                                false -> case ((is_tuple(Dv) andalso element(1, Dv) =:= al_vec) andalso
                                    (Off >= 11) andalso
                                    (al_mod((Off - 11), 8) == 0)) of
                                    true -> Idx_1 = al_div((Off - 11), 8),
                                    case ((Idx_1 >= 0) andalso (Idx_1 < al_len(Dv))) of
                                        true -> {values, true, al_at(Dv, Idx_1)};
                                        false -> {values, nil, nil}
                                    end;
                                    false -> case ((is_tuple(Dv) andalso element(1, Dv) =:= al_vec) andalso (Off == 3)) of
                                        true -> {values, true, xaire_mk_i64(al_len(Dv))};
                                        false -> case ((is_tuple(Dv) andalso element(1, Dv) =:= al_vec) andalso
                                            (Mty =:= "i64") andalso
                                            (Off >= 11) andalso
                                            (al_mod((Off - 11), 8) == 0)) of
                                            true -> Idx_2 = al_div((Off - 11), 8),
                                            case ((Idx_2 >= 0) andalso (Idx_2 < al_len(Dv))) of
                                                true -> {values, true, xaire_mk_i64(al_at(Dv, Idx_2))};
                                                false -> {values, nil, nil}
                                            end;
                                            false -> case ((is_tuple(Dv) andalso element(1, Dv) =:= al_vec) andalso (Off == 3)) of
                                                true -> {values, true, xaire_mk_i64(al_len(Dv))};
                                                false -> case ((is_tuple(Dv) andalso element(1, Dv) =:= al_vec) andalso
                                                    (Mty =:= "f64") andalso
                                                    (Off >= 11) andalso
                                                    (al_mod((Off - 11), 8) == 0)) of
                                                    true -> Idx_3 = al_div((Off - 11), 8),
                                                    case ((Idx_3 >= 0) andalso (Idx_3 < al_len(Dv))) of
                                                        true -> {values, true, xaire_mk_f64(al_at(Dv, Idx_3))};
                                                        false -> {values, nil, nil}
                                                    end;
                                                    false -> case ((is_tuple(Dv) andalso element(1, Dv) =:= al_vec) andalso (Off == 3)) of
                                                        true -> {values, true, xaire_mk_i64(al_len(Dv))};
                                                        false -> case ((is_tuple(Dv) andalso element(1, Dv) =:= al_vec) andalso (Off == 3)) of
                                                            true -> {values, true, xaire_mk_i64(al_len(Dv))};
                                                            false -> case ((is_tuple(Dv) andalso element(1, Dv) =:= al_vec) andalso (Off == 3)) of
                                                                true -> {values, true, xaire_mk_i64(al_len(Dv))};
                                                                false -> case (is_list(Dv) andalso (Off == 6)) of
                                                                    true -> {values, true, xaire_mk_i64(al_len(Dv))};
                                                                    false -> case (is_list(Dv) andalso (Mty =:= "i8") andalso (Off >= 14)) of
                                                                        true -> Idx_4 = (Off - 14),
                                                                        case ((Idx_4 >= 0) andalso (Idx_4 < al_len(Dv))) of
                                                                            true -> {values, true, xaire_mk_int_typed(al_at(Dv, Idx_4), "i8")};
                                                                            false -> case (Idx_4 == al_len(Dv)) of
                                                                                true -> {values, true, xaire_mk_int_typed(0, "i8")};
                                                                                false -> {values, nil, nil}
                                                                            end
                                                                        end;
                                                                        false -> case (is_list(Dv) andalso (Mty =:= "i64") andalso (Off >= 14) andalso ((Off - 14) < al_len(Dv))) of
                                                                            true -> {values, true, xaire_mk_i64(xaire_str_word(Dv, (Off - 14), 0, 1, 0))};
                                                                            false -> case (is_map(Dv) andalso (Off == 3)) of
                                                                                true -> {values, true, xaire_mk_i64(xaire_map_count(Dv))};
                                                                                false -> case (is_map(Dv) andalso (Off == 11)) of
                                                                                    true -> case (xaire_map_count(Dv) == 0) of
                                                                                        true -> {values, true, nil};
                                                                                        false -> {values, true, ['xaire-hamt-fallback']}
                                                                                    end;
                                                                                    false -> case (al_truthy(xaire_tag_head_p(Dv, 'xaire-hamt-fallback')) andalso (Off == 3)) of
                                                                                        true -> {values, true, xaire_mk_i64(4294967296)};
                                                                                        false -> case (((Dv =:= true) orelse ((not (Dv =:= nil orelse Dv =:= [])) andalso is_atom(Dv))) andalso
                                                                                            (Mty =:= "val") andalso
                                                                                            (Off == 5)) of
                                                                                            true -> {values, true, case (Dv =:= true) of
    true -> "t";
    false -> string:lowercase(symbol_to_string(Dv))
end};
                                                                                            false -> case ((not (Dv =:= nil orelse Dv =:= [])) andalso is_atom(Dv) andalso (Off == 13)) of
                                                                                                true -> {values, true, xaire_mk_i64(0)};
                                                                                                false -> case (Off == -5) of
                                                                                                    true -> St5 = xaire_host_tag5_subtag(Dv),
                                                                                                    case (St5 =:= nil orelse St5 =:= []) of
                                                                                                        true -> {values, nil, nil};
                                                                                                        false ->
                                                                                                            Totb = case (is_tuple(Dv) andalso element(1, Dv) =:= al_vec) of
                                                                                                                true -> (16 + (al_len(Dv) * 8));
                                                                                                                false -> case al_truthy(xaire_tag_head_p(Dv, 'xaire-struct')) of
                                                                                                                    true -> case (al_nth(1, Dv) =:= "vec") of
                                                                                                                        true -> (16 + (xaire_list_len(al_nth(2, Dv)) * 8));
                                                                                                                        false -> ((1 + xaire_list_len(al_nth(2, Dv))) * 8)
                                                                                                                    end;
                                                                                                                    false -> 16
                                                                                                                end
                                                                                                            end,
                                                                                                            {values, true, xaire_mk_i64(((Totb * 256) + St5))}
                                                                                                    end;
                                                                                                    false -> {values, nil, nil}
                                                                                                end
                                                                                            end
                                                                                        end
                                                                                    end
                                                                                end
                                                                            end
                                                                        end
                                                                    end
                                                                end
                                                            end
                                                        end
                                                    end
                                                end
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

%% Fast-path indexed `l.loadx` over host vectors (scale 8, disp 11) and strings (i8, scale 1, disp 14).
% -spec xaire_host_loadx_shortcut(any(), any(), any(), any(), any(), xaae_gen_set()) -> any().
xaire_host_loadx_shortcut(Base, Idx, Scale, Disp, Mty, Dgen) ->
    {values, Okd, Dv} = xaire_deref(Base, Dgen),
    case (Okd =:= nil orelse Okd =:= []) of
        true -> {values, err, Dv};
        false -> case ((is_tuple(Dv) andalso element(1, Dv) =:= al_vec) andalso
            (Mty =:= "val") andalso
            (Scale == 8) andalso
            (Disp == 11) andalso
            (Idx >= 0) andalso
            (Idx < al_len(Dv))) of
            true -> {values, true, al_at(Dv, Idx)};
            false -> case ((is_tuple(Dv) andalso element(1, Dv) =:= al_vec) andalso
                (Mty =:= "i64") andalso
                (Scale == 8) andalso
                (Disp == 11) andalso
                (Idx >= 0) andalso
                (Idx < al_len(Dv))) of
                true -> {values, true, xaire_mk_i64(al_at(Dv, Idx))};
                false -> case ((is_tuple(Dv) andalso element(1, Dv) =:= al_vec) andalso
                    (Mty =:= "f64") andalso
                    (Scale == 8) andalso
                    (Disp == 11) andalso
                    (Idx >= 0) andalso
                    (Idx < al_len(Dv))) of
                    true -> {values, true, xaire_mk_f64(al_at(Dv, Idx))};
                    false -> case (is_list(Dv) andalso
                        (Mty =:= "i8") andalso
                        (Scale == 1) andalso
                        (Disp == 14) andalso
                        (Idx >= 0) andalso
                        (Idx =< al_len(Dv))) of
                        true -> {values, true, xaire_mk_int_typed(
    case (Idx < al_len(Dv)) of
        true -> al_at(Dv, Idx);
        false -> 0
    end,
    "i8"
)};
                        false -> {values, nil, nil}
                    end
                end
            end
        end
    end.

%% Evaluates 64-bit overflow- and carry/borrow-flagging ops (`l.add.ovf`, `l.sub.ovf`, `l.mul.ovf`, `l.add.c`, `l.sub.c`).
% -spec xaire_eval_l_ovf(string(), any(), any()) -> any().
xaire_eval_l_ovf(Op, A, B) ->
    Sa = xaire_i64_wrap(A),
    Sb = xaire_i64_wrap(B),
    case (Op =:= "l.add.ovf") of
        true -> Sum = (Sa + Sb),
        Res = xaire_i64_wrap(Sum),
        {values, true, [xaire_mk_i64(Res), xaire_mk_b1((not (Sum == Res)))]};
        false -> case (Op =:= "l.sub.ovf") of
            true -> Diff = (Sa - Sb),
            Res_1 = xaire_i64_wrap(Diff),
            {values, true, [xaire_mk_i64(Res_1), xaire_mk_b1((not (Diff == Res_1)))]};
            false -> case (Op =:= "l.mul.ovf") of
                true -> Prod = (Sa * Sb),
                Res_2 = xaire_i64_wrap(Prod),
                {values, true, [xaire_mk_i64(Res_2), xaire_mk_b1((not (Prod == Res_2)))]};
                false -> case (Op =:= "l.add.c") of
                    true -> Ua = xaire_uwrap(A, 64),
                    Ub = xaire_uwrap(B, 64),
                    Usum = (Ua + Ub),
                    Carry = (Usum >= xaire_u64_mod()),
                    {values, true, [xaire_mk_i64(xaire_i64_wrap(Usum)), xaire_mk_b1(Carry)]};
                    false -> case (Op =:= "l.sub.c") of
                        true -> Ua_1 = xaire_uwrap(A, 64),
                        Ub_1 = xaire_uwrap(B, 64),
                        Borrow = (Ua_1 < Ub_1),
                        {values, true, [xaire_mk_i64(xaire_i64_wrap((Ua_1 - Ub_1))), xaire_mk_b1(Borrow)]};
                        false -> {values, nil, [trap, "user", ("unknown ovf op " ++ Op)]}
                    end
                end
            end
        end
    end.

%% Evaluates signed and unsigned 64-bit AIR-L integer comparisons (`l.eq`..`l.uge`) returning a `b1`.
% -spec xaire_eval_l_cmp(string(), any(), any()) -> any().
xaire_eval_l_cmp(Op, A, B) ->
    Sa = xaire_i64_wrap(A),
    Sb = xaire_i64_wrap(B),
    Ua = xaire_uwrap(A, 64),
    Ub = xaire_uwrap(B, 64),
    xaire_mk_b1(
        case (Op =:= "l.eq") of
            true -> (Ua == Ub);
            false -> case (Op =:= "l.ne") of
                true -> (not (Ua == Ub));
                false -> case (Op =:= "l.lt") of
                    true -> (Sa < Sb);
                    false -> case (Op =:= "l.le") of
                        true -> (Sa =< Sb);
                        false -> case (Op =:= "l.gt") of
                            true -> (Sa > Sb);
                            false -> case (Op =:= "l.ge") of
                                true -> (Sa >= Sb);
                                false -> case (Op =:= "l.ult") of
                                    true -> (Ua < Ub);
                                    false -> case (Op =:= "l.ule") of
                                        true -> (Ua =< Ub);
                                        false -> case (Op =:= "l.ugt") of
                                            true -> (Ua > Ub);
                                            false -> case (Op =:= "l.uge") of
                                                true -> (Ua >= Ub);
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
    ).

%% Evaluates AIR-L scalar IEEE-754 f64/f32 arithmetic, sqrt, exact FMA, and float/int conversions with INT64_MIN sentinel.
% -spec xaire_eval_l_float(string(), xaae_any_list(), any()) -> any().
xaire_eval_l_float(Op, Args, D0ty) ->
    IsF32 = (D0ty =:= "f32"),
    case Op of
        AlCase_1 when AlCase_1 =:= "l.fadd"; AlCase_1 =:= "l.fsub"; AlCase_1 =:= "l.fmul"; AlCase_1 =:= "l.fdiv" -> xaire_req_min_arity(
            2,
            Op,
            Args,
            [xaire_ok_star_(
                (a(xaire_req_f64(al_nth(0, Args), Op)))(b(xaire_req_f64(al_nth(1, Args), Op))),
                [begin
                    R = case Op of
                        "l.fadd" -> (a + b);
                        "l.fsub" -> (a - b);
                        "l.fmul" -> (a * b);
                        _ -> (a / b)
                    end,
                    {values, true, xaire_mk_f64(
                    case al_truthy(IsF32) of
                        true -> xaire_round_f32(R);
                        false -> R
                    end
                )}
                end]
            )]
        );
        "l.fsqrt" -> xaire_req_min_arity(
            1,
            "l.fsqrt",
            Args,
            [xaire_ok_star_(
                (a(xaire_req_f64(al_nth(0, Args), Op)))(),
                [begin
                    R_1 = f64sqrt(a),
                    {values, true, xaire_mk_f64(
                    case al_truthy(IsF32) of
                        true -> xaire_round_f32(R_1);
                        false -> R_1
                    end
                )}
                end]
            )]
        );
        "l.fma" -> xaire_req_min_arity(
            3,
            "l.fma",
            Args,
            [xaire_ok_star_(
                (a(xaire_req_f64(al_nth(0, Args), Op)))(b(xaire_req_f64(al_nth(1, Args), Op)), c(xaire_req_f64(al_nth(2, Args), Op))),
                [{values, true, xaire_mk_f64(
                    case al_truthy(IsF32) of
                        true -> xaire_f32_fma(a, b, c);
                        false -> xaire_f64_fma(a, b, c)
                    end
                )}]
            )]
        );
        "l.cvt.i64.f64" -> xaire_req_min_arity(
            1,
            "l.cvt.i64.f64",
            Args,
            [xaire_ok_star_(
                (a(xaire_req_f64(al_nth(0, Args), Op)))(),
                [{values, true, xaire_mk_i64(xaire_cvt_f64_to_i64(a))}]
            )]
        );
        "l.cvt.f64.i64" -> xaire_req_min_arity(
            1,
            "l.cvt.f64.i64",
            Args,
            [xaire_ok_star_(
                (a(xaire_req_int(al_nth(0, Args), Op)))(),
                [{values, true, xaire_mk_f64(al_f64(xaire_i64_wrap(a)))}]
            )]
        );
        "l.cvt.f32.f64" -> xaire_req_min_arity(
            1,
            "l.cvt.f32.f64",
            Args,
            [xaire_ok_star_(
                (a(xaire_req_f64(al_nth(0, Args), Op)))(),
                [{values, true, xaire_mk_f64(xaire_round_f32(a))}]
            )]
        );
        "l.cvt.f64.f32" -> xaire_req_min_arity(
            1,
            "l.cvt.f64.f32",
            Args,
            [xaire_ok_star_((a(xaire_req_f64(al_nth(0, Args), Op)))(), [{values, true, xaire_mk_f64(a)}])]
        );
        _ -> xaire_trap("user", ("unknown float op " ++ Op))
    end.

%% SIMD helpers (float lanes stored as raw bits u64/u32)
%% Decodes a raw binary32 or binary64 SIMD lane bit pattern into a host f64.
% -spec xaire_simd_lane_to_f64(string(), any()) -> float().
xaire_simd_lane_to_f64(Ety, Bits) ->
    case (Ety =:= "f32") of
        true -> xaire_bits32_to_f64(Bits);
        false -> xaire_bits_to_f64(Bits)
    end.

%% Encodes a host f64 into a raw binary32 or binary64 SIMD lane bit pattern.
% -spec xaire_simd_f64_to_lane(string(), float()) -> any().
xaire_simd_f64_to_lane(Ety, Fv) ->
    case (Ety =:= "f32") of
        true -> xaire_f64_to_bits32(Fv);
        false -> xaire_f64_to_bits(Fv)
    end.

%% Computes single-lane SIMD addition with binary32/binary64 float rounding or width-masked integer wrap.
% -spec xaire_simd_lane_add(string(), any(), any()) -> any().
xaire_simd_lane_add(Ety, A, B) ->
    case ((Ety =:= "f64") orelse (Ety =:= "f32")) of
        true ->
            Fa = xaire_simd_lane_to_f64(Ety, A),
            Fb = xaire_simd_lane_to_f64(Ety, B),
            xaire_simd_f64_to_lane(
                Ety,
                begin
                    R = (Fa + Fb),
                    case (Ety =:= "f32") of
                        true -> xaire_round_f32(R);
                        false -> R
                    end
                end
            );
        false -> xaire_int_wrap((A + B), xaire_type_bits(Ety))
    end.

%% Computes single-lane SIMD multiplication with binary32/binary64 float rounding or width-masked integer wrap.
% -spec xaire_simd_lane_mul(string(), any(), any()) -> any().
xaire_simd_lane_mul(Ety, A, B) ->
    case ((Ety =:= "f64") orelse (Ety =:= "f32")) of
        true ->
            Fa = xaire_simd_lane_to_f64(Ety, A),
            Fb = xaire_simd_lane_to_f64(Ety, B),
            xaire_simd_f64_to_lane(
                Ety,
                begin
                    R = (Fa * Fb),
                    case (Ety =:= "f32") of
                        true -> xaire_round_f32(R);
                        false -> R
                    end
                end
            );
        false -> xaire_int_wrap((A * B), xaire_type_bits(Ety))
    end.

%% Computes single-lane SIMD fused multiply-add using exact single-rounding FMA for floats or wrapped int math.
% -spec xaire_simd_lane_fma(string(), any(), any(), any()) -> any().
xaire_simd_lane_fma(Ety, A, B, C) ->
    case ((Ety =:= "f64") orelse (Ety =:= "f32")) of
        true ->
            Fa = xaire_simd_lane_to_f64(Ety, A),
            Fb = xaire_simd_lane_to_f64(Ety, B),
            Fc = xaire_simd_lane_to_f64(Ety, C),
            xaire_simd_f64_to_lane(
                Ety,
                case (Ety =:= "f32") of
                    true -> xaire_f32_fma(Fa, Fb, Fc);
                    false -> xaire_f64_fma(Fa, Fb, Fc)
                end
            );
        false -> xaire_int_wrap(((A * B) + C), xaire_type_bits(Ety))
    end.

%% Computes single-lane SIMD equality mask (all-ones bitmask on equal non-NaN lanes, 0 otherwise).
% -spec xaire_simd_lane_cmpeq(string(), any(), any()) -> any().
xaire_simd_lane_cmpeq(Ety, A, B) ->
    case ((Ety =:= "f64") orelse (Ety =:= "f32")) of
        true -> Fa = xaire_simd_lane_to_f64(Ety, A),
        Fb = xaire_simd_lane_to_f64(Ety, B),
        Eqp = ((Fa == Fa) andalso (Fb == Fb) andalso (Fa == Fb)),
        case al_truthy(Eqp) of
            true ->
                case (Ety =:= "f32") of
                    true -> 4294967295;
                    false -> 18446744073709551615
                end;
            false -> 0
        end;
        false -> case (A == B) of
            true -> -1;
            false -> 0
        end
    end.

%% Applies a binary lane op (`v.add`, `v.mul`, `v.cmpeq`) pairwise across two SIMD lane lists.
% -spec xaire_simd_map2(string(), string(), xaae_any_list(), xaae_any_list(), xaae_any_list()) -> xaae_any_list().
xaire_simd_map2(Op, Ety, Xs, Ys, Acc) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse (Ys =:= nil orelse Ys =:= [])) of
        true -> lists:reverse(Acc);
        false ->
            A = al_car(Xs),
            B = al_car(Ys),
            R = case (Op =:= "v.add") of
                true -> xaire_simd_lane_add(Ety, A, B);
                false -> case (Op =:= "v.mul") of
                    true -> xaire_simd_lane_mul(Ety, A, B);
                    false -> xaire_simd_lane_cmpeq(Ety, A, B)
                end
            end,
            xaire_simd_map2(Op, Ety, al_cdr(Xs), al_cdr(Ys), al_cons(R, Acc))
    end.

%% Applies `v.or` lane-wise: integer lanes OR their width-wrapped bits, float lanes OR their raw bit patterns.
xaire_simd_or_loop(Ety, Xs, Ys, Acc) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse (Ys =:= nil orelse Ys =:= [])) of
        true -> lists:reverse(Acc);
        false ->
            R = case ((Ety =:= "f64") orelse (Ety =:= "f32")) of
                true -> xaire_u64_or(al_car(Xs), al_car(Ys));
                false ->
                    W = xaire_type_bits(Ety),
                    xaire_int_wrap(xaire_u64_or(xaire_uwrap(al_car(Xs), W), xaire_uwrap(al_car(Ys), W)), W)
            end,
            xaire_simd_or_loop(Ety, al_cdr(Xs), al_cdr(Ys), al_cons(R, Acc))
    end.

%% Widens the n low lanes for `v.widen`: f32 bit patterns to f64 bit patterns, i32 lanes (already sign-wrapped) to i64.
xaire_simd_widen_loop(Sety, Dety, Xs, N, Acc) ->
    case ((N =< 0) orelse (Xs =:= nil orelse Xs =:= [])) of
        true -> lists:reverse(Acc);
        false ->
            xaire_simd_widen_loop(
                Sety,
                Dety,
                al_cdr(Xs),
                (N - 1),
                al_cons(case (Dety =:= "f64") of
                    true -> xaire_simd_f64_to_lane("f64", xaire_simd_lane_to_f64(Sety, al_car(Xs)));
                    false -> al_car(Xs)
                end, Acc)
            )
    end.

%% Drops the first k lanes of a lane list.
xaire_simd_drop(Xs, K) ->
    case ((K =< 0) orelse (Xs =:= nil orelse Xs =:= [])) of
        true -> Xs;
        false -> xaire_simd_drop(al_cdr(Xs), (K - 1))
    end.

%% Takes the first n lanes of a lane list.
xaire_simd_take(Xs, N, Acc) ->
    case ((N =< 0) orelse (Xs =:= nil orelse Xs =:= [])) of
        true -> lists:reverse(Acc);
        false -> xaire_simd_take(al_cdr(Xs), (N - 1), al_cons(al_car(Xs), Acc))
    end.

%% Applies `xaire-simd-lane-fma` element-wise across three SIMD lane lists for `v.fma`.
% -spec xaire_simd_map3(string(), xaae_any_list(), xaae_any_list(), xaae_any_list(), xaae_any_list()) -> xaae_any_list().
xaire_simd_map3(Ety, Xs, Ys, Zs, Acc) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse
        (Ys =:= nil orelse Ys =:= []) orelse
        (Zs =:= nil orelse Zs =:= [])) of
        true -> lists:reverse(Acc);
        false ->
            xaire_simd_map3(
                Ety,
                al_cdr(Xs),
                al_cdr(Ys),
                al_cdr(Zs),
                al_cons(xaire_simd_lane_fma(Ety, al_car(Xs), al_car(Ys), al_car(Zs)), Acc)
            )
    end.

%% Builds a lane list of length n filled with a single broadcast scalar value.
% -spec xaire_simd_bcast_loop(integer(), A, list(A)) -> list(A).
xaire_simd_bcast_loop(N, V, Acc) ->
    case (N =< 0) of
        true -> Acc;
        false -> xaire_simd_bcast_loop((N - 1), V, al_cons(V, Acc))
    end.

%% Loads n contiguous little-endian SIMD lanes from virtual memory (keeping float lanes as raw bits).
% -spec xaire_simd_load_loop(xaae_mem_map(), any(), string(), integer(), integer(), integer(), xaae_any_list()) -> xaae_any_list().
xaire_simd_load_loop(Mem, Addr, Ety, Eb, I, N, Acc) ->
    case (I >= N) of
        true -> lists:reverse(Acc);
        false ->
            Raw = case (Ety =:= "f64") of
                true -> xaire_read_bytes_le_loop(Mem, (Addr + (I * Eb)), 0, 8, 0);
                false -> case (Ety =:= "f32") of
                    true -> xaire_read_bytes_le_loop(Mem, (Addr + (I * Eb)), 0, 4, 0);
                    false -> xaire_unwrap_int(xaire_mem_load(Mem, (Addr + (I * Eb)), Ety))
                end
            end,
            xaire_simd_load_loop(Mem, Addr, Ety, Eb, al_wrap((I + 1)), N, al_cons(Raw, Acc))
    end.

%% Stores SIMD lane values contiguously into virtual memory in little-endian element order.
% -spec xaire_simd_store_loop(xaae_mem_map(), any(), string(), integer(), xaae_any_list(), integer()) -> xaae_mem_map().
xaire_simd_store_loop(Mem, Addr, Ety, Eb, Elems, I) ->
    case (Elems =:= nil orelse Elems =:= []) of
        true -> Mem;
        false ->
            Nm = case (Ety =:= "f64") of
                true -> xaire_write_bytes_le_loop(Mem, (Addr + (I * Eb)), al_car(Elems), 0, 8);
                false -> case (Ety =:= "f32") of
                    true -> xaire_write_bytes_le_loop(Mem, (Addr + (I * Eb)), al_car(Elems), 0, 4);
                    false -> xaire_mem_store(Mem, (Addr + (I * Eb)), Ety, xaire_mk_i64(al_car(Elems)))
                end
            end,
            xaire_simd_store_loop(Nm, Addr, Ety, Eb, al_cdr(Elems), al_wrap((I + 1)))
    end.

%% Packs the sign/MSB bit of each SIMD lane into an integer bitmask for `v.movemask`.
% -spec xaire_simd_movemask_loop(string(), xaae_any_list(), any(), any()) -> any().
xaire_simd_movemask_loop(Ety, Elems, Bit, Acc) ->
    case (Elems =:= nil orelse Elems =:= []) of
        true -> Acc;
        false ->
            El = al_car(Elems),
            Msb = case (Ety =:= "f64") of
                true -> (xaire_uwrap(El, 64) >= xaire_i64_half());
                false -> case (Ety =:= "f32") of
                    true -> (xaire_uwrap(El, 32) >= 2147483648);
                    false -> (xaire_int_wrap(El, xaire_type_bits(Ety)) < 0)
                end
            end,
            xaire_simd_movemask_loop(
                Ety,
                al_cdr(Elems),
                (Bit * 2),
                case al_truthy(Msb) of
                    true -> (Acc + Bit);
                    false -> Acc
                end
            )
    end.

%% Verifies that a SIMD vector value matches an optional explicit `(vec ETY LANES)` type operand.
% -spec xaire_simd_vec_matches_mty_p(xaae_any_list(), any()) -> boolean().
xaire_simd_vec_matches_mty_p(V0, Mty) ->
    ((Mty =:= nil orelse Mty =:= []) orelse
        ((is_list(Mty) andalso Mty =/= []) andalso
            (al_car(Mty) =:= vec) andalso
            (al_nth(1, Mty) =:= al_nth(1, V0)) andalso
            (al_nth(2, Mty) == xaire_list_len(al_nth(2, V0))))).

%% Checks whether a horizontal `v.reduce` reduction operator is valid for integer or float lanes.
% -spec xaire_simd_reduce_op_ok_p(string(), boolean()) -> boolean().
xaire_simd_reduce_op_ok_p(Rop, IsFl) ->
    case ((Rop =:= "add") orelse (Rop =:= "mul") orelse (Rop =:= "min") orelse (Rop =:= "max")) of
        true -> true;
        false -> case ((Rop =:= "and") orelse (Rop =:= "or") orelse (Rop =:= "xor")) of
            true -> (not al_truthy(IsFl));
            false -> nil
        end
    end.

%% Horizontally reduces SIMD lanes via add, mul, min, max, and, or, or xor for `v.reduce`.
% -spec xaire_simd_reduce_loop(string(), string(), xaae_any_list(), any()) -> any().
xaire_simd_reduce_loop(Rop, Ety, Elems, Acc) ->
    case (Elems =:= nil orelse Elems =:= []) of
        true -> Acc;
        false ->
            Raw = al_car(Elems),
            IsFl = ((Ety =:= "f64") orelse (Ety =:= "f32")),
            X = case al_truthy(IsFl) of
                true -> xaire_simd_lane_to_f64(Ety, Raw);
                false -> Raw
            end,
            Nxt = case (Rop =:= "mul") of
                true -> case al_truthy(IsFl) of
                    true ->
                        R = (Acc * X),
                        case (Ety =:= "f32") of
                            true -> xaire_round_f32(R);
                            false -> R
                        end;
                    false -> xaire_int_wrap((Acc * X), xaire_type_bits(Ety))
                end;
                false -> case (Rop =:= "min") of
                    true -> case al_truthy(IsFl) of
                        true -> case (X < Acc) of
                            true -> X;
                            false -> Acc
                        end;
                        false -> case (X < Acc) of
                            true -> X;
                            false -> Acc
                        end
                    end;
                    false -> case (Rop =:= "max") of
                        true -> case al_truthy(IsFl) of
                            true -> case (X > Acc) of
                                true -> X;
                                false -> Acc
                            end;
                            false -> case (X > Acc) of
                                true -> X;
                                false -> Acc
                            end
                        end;
                        false -> case (Rop =:= "and") of
                            true -> xaire_int_wrap(xaire_u64_and(Acc, X), xaire_type_bits(Ety));
                            false -> case (Rop =:= "or") of
                                true -> xaire_int_wrap(xaire_u64_or(Acc, X), xaire_type_bits(Ety));
                                false -> case (Rop =:= "xor") of
                                    true -> xaire_int_wrap(xaire_u64_xor(Acc, X), xaire_type_bits(Ety));
                                    false -> case al_truthy(IsFl) of
                                        true ->
                                            R_1 = (Acc + X),
                                            case (Ety =:= "f32") of
                                                true -> xaire_round_f32(R_1);
                                                false -> R_1
                                            end;
                                        false -> xaire_int_wrap((Acc + X), xaire_type_bits(Ety))
                                    end
                                end
                            end
                        end
                    end
                end
            end,
            xaire_simd_reduce_loop(Rop, Ety, al_cdr(Elems), Nxt)
    end.

%% Models baseline x86-64 ISA capabilities reported by `l.cpu.has` (avx2, fma, sse2, sse4.2, lzcnt, tzcnt, popcnt, bmi1/2).
% -spec xaire_cpu_has_p(string()) -> boolean().
xaire_cpu_has_p(Feat) ->
    F = string:lowercase(Feat),
    ((F =:= "avx2") orelse
        (F =:= "fma") orelse
        (F =:= "sse2") orelse
        (F =:= "sse4.2") orelse
        (F =:= "lzcnt") orelse
        (F =:= "tzcnt") orelse
        (F =:= "popcnt") orelse
        (F =:= "bmi1") orelse
        (F =:= "bmi2")).

%% Separates an optional leading `imm-type` operand from the remaining instruction operands.
% -spec xaire_extract_mty_and_rest(xaae_any_list(), any()) -> {any(), xaae_any_list()}.
xaire_extract_mty_and_rest(Args, DefaultTy) ->
    case ((is_list(Args) andalso Args =/= []) andalso (al_car(al_car(Args)) =:= 'imm-type')) of
        true -> al_cons(al_nth(1, al_car(Args)), al_cdr(Args));
        false -> al_cons(DefaultTy, Args)
    end.

%% Performs width- and representation-exact equality comparison for atomic `l.cas` (bitwise for floats, width-masked for ints).
% -spec xaire_cas_eq_p(any(), any(), any()) -> boolean().
xaire_cas_eq_p(Mty, Cur, Expv) ->
    case (Mty =:= "val") of
        true -> case (al_truthy(xaire_tag_head_p(Cur, 'xaire-href')) andalso
            al_truthy(xaire_tag_head_p(Expv, 'xaire-href'))) of
            true -> ((al_nth(1, Cur) == al_nth(1, Expv)) andalso (al_nth(2, Cur) == al_nth(2, Expv)));
            false -> (Cur =:= Expv)
        end;
        false -> case (Mty =:= "f64") of
            true -> Fc = xaire_unwrap_f64(Cur),
            Fe = xaire_unwrap_f64(Expv),
            (is_float(Fc) andalso is_float(Fe) andalso (xaire_f64_to_bits(Fc) == xaire_f64_to_bits(Fe)));
            false -> case (Mty =:= "f32") of
                true -> Fc_1 = xaire_unwrap_f64(Cur),
                Fe_1 = xaire_unwrap_f64(Expv),
                (is_float(Fc_1) andalso
                    is_float(Fe_1) andalso
                    (xaire_f64_to_bits32(Fc_1) == xaire_f64_to_bits32(Fe_1)));
                false -> case (Mty =:= "b1") of
                    true -> (xaire_b1_true_p(Cur) =:= xaire_b1_true_p(Expv));
                    false -> W = xaire_type_bits(Mty),
                    Ic = xaire_unwrap_int(Cur),
                    Ie = xaire_unwrap_int(Expv),
                    (is_number(Ic) andalso is_number(Ie) andalso (xaire_uwrap(Ic, W) == xaire_uwrap(Ie, W)))
                end
            end
        end
    end.

%% Binds instruction result values `rvals` to `dsts`, checks facts, and advances the interpreter PC by 1.
% local
% -spec xaire_finish_vals(xaae_state(), xaae_any_list(), xaae_any_list(), xaae_any_list()) -> any().
xaire_finish_vals(St, Dsts, Rvals, Facts) ->
    Fn = xaire_st_fn(St),
    xaire_ok_star_(
        (nenv(
            xaire_bind_dsts_loop(
                Dsts,
                Rvals,
                xaire_st_env(St),
                Facts,
                xaire_st_chkf(St),
                xaire_st_dgen(St),
                xaire_st_mem(St),
                al_nth(1, Fn)
            )
        ))(),
        [{values, true, xaire_st_with_pc(St, Fn, xaire_st_blk(St), al_wrap((xaire_st_pc(St) + 1)), nenv)}]
    ).

%% Binds a single instruction result value `res` to `dsts`, checks facts, and advances the interpreter PC by 1.
% local
% -spec xaire_finish1(xaae_state(), xaae_any_list(), any(), xaae_any_list()) -> any().
xaire_finish1(St, Dsts, Res, Facts) ->
    xaire_finish_vals(St, Dsts, [Res], Facts).

%% Binds instruction results against updated memory `nm` and commits the new memory/heap/TC/fuel state.
% local
% -spec xaire_finish_mem(xaae_state(), xaae_any_list(), xaae_any_list(), xaae_any_list(), xaae_int_map(), xaae_mem_map(), integer(), xaae_mem_map(), integer(), xaae_int_map()) -> any().
xaire_finish_mem(St, Dsts, Rvals, Facts, Agen, Nm, Hp, Tc, Fcost, Asize) ->
    Fn = xaire_st_fn(St),
    xaire_ok_star_(
        (nenv(
            xaire_bind_dsts_loop(
                Dsts,
                Rvals,
                xaire_st_env(St),
                Facts,
                xaire_st_chkf(St),
                xaire_st_dgen(St),
                Nm,
                al_nth(1, Fn)
            )
        ))(),
        [{values, true, xaire_st_with_mem(St, al_wrap((xaire_st_pc(St) + 1)), nenv, Agen, Nm, Hp, Tc, Fcost, Asize)}]
    ).

%% Resolves a base pointer and byte offset into a live effective address, optionally enforcing atomic alignment `align-w`.
% local
% -spec xaire_resolve_mem_addr(any(), any(), string(), xaae_gen_set(), xaae_int_map(), any()) -> any().
xaire_resolve_mem_addr(BaseV, OffV, Op, Dgen, Agen, AlignW) ->
    xaire_ok_star_(
        (baddr(xaire_base_addr(BaseV, Dgen, Agen)))(off(xaire_req_int(OffV, Op)), eff(xaire_check_addr_live((baddr + off), Dgen, Agen))),
        [case (al_truthy(AlignW) andalso (not (al_mod(eff, AlignW) == 0))) of
            true -> xaire_trap("bounds", (Op ++ ": unaligned atomic access"));
            false -> {values, true, eff}
        end]
    ).

%% Executes AIR-L memory, heap allocation, tagging, atomic RMW/alignment, memcpy/memset (fuel-charged), and TC slot ops.
% -spec xaire_eval_l_mem(xaae_any_list(), xaae_state()) -> any().
xaire_eval_l_mem(Inst, St) ->
    Op = al_nth(2, Inst),
    Args = al_nth(3, Inst),
    Dsts = al_nth(1, Inst),
    Facts = al_nth(4, Inst),
    D0ty = case (is_list(Dsts) andalso Dsts =/= []) of
        true -> al_nth(1, al_car(Dsts));
        false -> "i64"
    end,
    Fn = xaire_st_fn(St),
    Pc = xaire_st_pc(St),
    Env = xaire_st_env(St),
    Vt = al_nth(6, Fn),
    Dgen = xaire_st_dgen(St),
    Agen = xaire_st_agen(St),
    Asize = xaire_st_asize(St),
    Mem = xaire_st_mem(St),
    Hp = xaire_st_hp(St),
    Tc = xaire_st_tc(St),
    Mdata = xaire_st_data(St),
    case Op of
        AlCase_1 when AlCase_1 =:= "l.alloc"; AlCase_1 =:= "l.alloc.fill" -> Need = case (Op =:= "l.alloc.fill") of
            true -> 3;
            false -> 2
        end,
        case (xaire_list_len(Args) < Need) of
            true -> xaire_trap("arity", (Op ++ " missing args"));
            false ->
                xaire_ok_star_(
                    (vals(xaire_eval_ops(Args, Env, Mdata, Vt)))(sz(xaire_req_int(al_nth(0, vals), Op)), hdr(xaire_req_int(al_nth(1, vals), Op))),
                    [case (sz < 0) of
                        true -> xaire_trap("bounds", "l.alloc negative size");
                        false ->
                            Asz = begin
                                A = (al_div((sz + 7), 8) * 8),
                                case (A < 8) of
                                    true -> 8;
                                    false -> A
                                end
                            end,
                            Fcost = case (Op =:= "l.alloc.fill") of
                                true -> (1 + al_div(Asz, 8));
                                false -> 1
                            end,
                            case ((xaire_st_fuel(St) - Fcost) < 0) of
                                true -> xaire_trap("fuel", (Op ++ " fuel limit exhausted"));
                                false ->
                                    Base = Hp,
                                    M1 = xaire_mem_store(Mem, Base, "i64", xaire_mk_i64(hdr)),
                                    M2 = case (Op =:= "l.alloc.fill") of
                                        true -> xaire_alloc_fill_loop(M1, Base, 8, Asz, al_nth(2, vals));
                                        false -> M1
                                    end,
                                    Agen1 = case al_null(xaire_st_astk(St)) of
                                        true -> Agen;
                                        false -> xaire_record_alloc_gen(Agen, Base, 0, Asz, al_car(al_car(xaire_st_astk(St))))
                                    end,
                                    xaire_finish_mem(
                                        St,
                                        Dsts,
                                        [xaire_mk_ptr(Base)],
                                        Facts,
                                        Agen1,
                                        M2,
                                        (Hp + Asz),
                                        Tc,
                                        Fcost,
                                        al_put(Asize, Base, Asz)
                                    )
                            end
                    end]
                )
        end;
        "l.tag" -> xaire_req_min_arity(
            2,
            "l.tag",
            Args,
            [xaire_ok_star_(
                (vals(xaire_eval_ops(Args, Env, Mdata, Vt)))(addr(xaire_base_addr(al_nth(0, vals), Dgen, Agen))),
                [begin
                    Tg = xaire_unwrap_int(al_nth(1, vals)),
                    case ((Tg =:= nil orelse Tg =:= []) orelse (Tg < 0) orelse (Tg > 7)) of
                        true -> xaire_trap("bounds", "l.tag invalid tag");
                        false -> xaire_finish1(St, Dsts, xaire_mk_href(addr, Tg), Facts)
                    end
                end]
            )]
        );
        "l.addr" -> xaire_req_min_arity(
            1,
            "l.addr",
            Args,
            [xaire_ok_star_(
                (vals(xaire_eval_ops(Args, Env, Mdata, Vt)))(dv(xaire_deref(al_nth(0, vals), Dgen))),
                [begin
                    Addr = case al_truthy(xaire_tag_head_p(dv, 'xaire-href')) of
                        true -> al_nth(1, dv);
                        false -> case al_truthy(xaire_tag_head_p(dv, 'xaire-ptr')) of
                            true -> P = al_nth(1, dv),
                            (P - al_mod(P, 8));
                            false -> case (dv =:= nil orelse dv =:= []) of
                                true -> 0;
                                false -> case al_truthy(xaire_fixnum_p(dv)) of
                                    true -> xaire_uwrap((dv * 8), 64);
                                    false -> 0
                                end
                            end
                        end
                    end,
                    xaire_finish1(St, Dsts, xaire_mk_ptr(Addr), Facts)
                end]
            )]
        );
        AlCase_2 when AlCase_2 =:= "l.load"; AlCase_2 =:= "l.load.imm"; AlCase_2 =:= "l.load.vol"; AlCase_2 =:= "l.load.acq"; AlCase_2 =:= "l.load.sc" -> Mr = xaire_extract_mty_and_rest(Args, D0ty),
        Mty = al_car(Mr),
        Rem = al_cdr(Mr),
        case (xaire_list_len(Rem) < 2) of
            true -> xaire_trap("arity", (Op ++ " expects base and off"));
            false ->
                xaire_ok_star_(
                    (vals(xaire_eval_ops(Rem, Env, Mdata, Vt)))(off(xaire_req_int(al_nth(1, vals), Op))),
                    [begin
                        {values, Okh, Hres} = xaire_host_load_shortcut(Op, Mty, al_nth(0, vals), off, Dgen),
                        case (Okh =:= err) of
                            true -> {values, nil, Hres};
                            false -> case (not (Okh =:= nil orelse Okh =:= [])) of
                                true -> xaire_finish1(St, Dsts, Hres, Facts);
                                false -> IsAtom = ((Op =:= "l.load.acq") orelse (Op =:= "l.load.sc")),
                                xaire_ok_star_(
                                    (baddr(xaire_base_addr(al_nth(0, vals), Dgen, Agen)))(eff(xaire_check_addr_live((baddr + off), Dgen, Agen))),
                                    [case (al_truthy(IsAtom) andalso (not (al_mod(eff, xaire_type_bytes(Mty)) == 0))) of
                                        true -> xaire_trap("bounds", (Op ++ ": unaligned atomic access"));
                                        false -> xaire_finish1(St, Dsts, xaire_mem_load(Mem, eff, Mty), Facts)
                                    end]
                                )
                            end
                        end
                    end]
                )
        end;
        AlCase_3 when AlCase_3 =:= "l.store"; AlCase_3 =:= "l.store.rel"; AlCase_3 =:= "l.store.sc"; AlCase_3 =:= "l.store.wb" -> Mr_1 = xaire_extract_mty_and_rest(
            Args,
            case (Op =:= "l.store.wb") of
                true -> "val";
                false -> nil
            end
        ),
        Mty0 = al_car(Mr_1),
        Rem_1 = al_cdr(Mr_1),
        case (xaire_list_len(Rem_1) < 3) of
            true -> xaire_trap("arity", (Op ++ " expects base, off, val"));
            false ->
                xaire_ok_star_(
                    (vals(xaire_eval_ops(Rem_1, Env, Mdata, Vt)))(),
                    [begin
                        Mty_1 = case (Mty0 =:= nil orelse Mty0 =:= []) of
                            true -> xaire_op_val_type(al_nth(2, Rem_1), Vt);
                            false -> Mty0
                        end,
                        AlignW = case ((Op =:= "l.store.rel") orelse (Op =:= "l.store.sc")) of
                            true -> xaire_type_bytes(Mty_1);
                            false -> nil
                        end,
                        xaire_ok_star_(
                            (eff(xaire_resolve_mem_addr(al_nth(0, vals), al_nth(1, vals), Op, Dgen, Agen, AlignW)))(nm(xaire_mem_store_safe(Mem, eff, Mty_1, al_nth(2, vals), Op))),
                            [{values, true, xaire_st_with_mem(St, al_wrap((Pc + 1)), Env, Agen, nm, Hp, Tc, 1, Asize)}]
                        )
                    end]
                )
        end;
        "l.loadx" -> Mr_2 = xaire_extract_mty_and_rest(Args, D0ty),
        Mty_2 = al_car(Mr_2),
        Rem_2 = al_cdr(Mr_2),
        case (xaire_list_len(Rem_2) < 2) of
            true -> xaire_trap("arity", "l.loadx expects base and idx");
            false ->
                xaire_ok_star_(
                    (vals(xaire_eval_ops(Rem_2, Env, Mdata, Vt)))(idx(xaire_req_int(al_nth(1, vals), Op))),
                    [begin
                        Scale = case (xaire_list_len(vals) >= 3) of
                            true -> xaire_unwrap_int(al_nth(2, vals));
                            false -> 8
                        end,
                        Disp = case (xaire_list_len(vals) >= 4) of
                            true -> xaire_unwrap_int(al_nth(3, vals));
                            false -> 0
                        end,
                        case ((Scale =:= nil orelse Scale =:= []) orelse (Disp =:= nil orelse Disp =:= [])) of
                            true -> xaire_trap("type", "l.loadx scale/disp must be integer");
                            false ->
                                {values, Okh_1, Hres_1} = xaire_host_loadx_shortcut(al_nth(0, vals), idx, Scale, Disp, Mty_2, Dgen),
                                case (Okh_1 =:= err) of
                                    true -> {values, nil, Hres_1};
                                    false -> case (not (Okh_1 =:= nil orelse Okh_1 =:= [])) of
                                        true -> xaire_finish1(St, Dsts, Hres_1, Facts);
                                        false -> xaire_ok_star_(
                                            (baddr(xaire_base_addr(al_nth(0, vals), Dgen, Agen)))(eff(xaire_check_addr_live((baddr + ((idx * Scale) + Disp)), Dgen, Agen))),
                                            [xaire_finish1(St, Dsts, xaire_mem_load(Mem, eff, Mty_2), Facts)]
                                        )
                                    end
                                end
                        end
                    end]
                )
        end;
        "l.storex" -> Mr_3 = xaire_extract_mty_and_rest(Args, nil),
        Mty0_1 = al_car(Mr_3),
        Rem_3 = al_cdr(Mr_3),
        case (xaire_list_len(Rem_3) < 3) of
            true -> xaire_trap("arity", "l.storex expects base, idx, val");
            false ->
                xaire_ok_star_(
                    (vals(xaire_eval_ops(Rem_3, Env, Mdata, Vt)))(baddr(xaire_base_addr(al_nth(0, vals), Dgen, Agen)), idx(xaire_req_int(al_nth(1, vals), Op))),
                    [begin
                        Nvals = xaire_list_len(vals),
                        Scale_1 = case (Nvals >= 4) of
                            true -> xaire_unwrap_int(al_nth(2, vals));
                            false -> 8
                        end,
                        Disp_1 = case (Nvals >= 5) of
                            true -> xaire_unwrap_int(al_nth(3, vals));
                            false -> 0
                        end,
                        Sval = al_car(lists:reverse(vals)),
                        Mty_3 = case (Mty0_1 =:= nil orelse Mty0_1 =:= []) of
                            true -> xaire_op_val_type(al_car(lists:reverse(Rem_3)), Vt);
                            false -> Mty0_1
                        end,
                        case ((Scale_1 =:= nil orelse Scale_1 =:= []) orelse (Disp_1 =:= nil orelse Disp_1 =:= [])) of
                            true -> xaire_trap("type", "l.storex scale/disp must be integer");
                            false ->
                                xaire_ok_star_(
                                    (eff(xaire_check_addr_live((baddr + ((idx * Scale_1) + Disp_1)), Dgen, Agen)))(nm(xaire_mem_store_safe(Mem, eff, Mty_3, Sval, Op))),
                                    [{values, true, xaire_st_with_mem(St, al_wrap((Pc + 1)), Env, Agen, nm, Hp, Tc, 1, Asize)}]
                                )
                        end
                    end]
                )
        end;
        "l.cas" -> Mr_4 = xaire_extract_mty_and_rest(Args, D0ty),
        Mty_4 = al_car(Mr_4),
        Rem_4 = al_cdr(Mr_4),
        case (xaire_list_len(Rem_4) < 4) of
            true -> xaire_trap("arity", "l.cas expects base, off, old, new");
            false ->
                xaire_ok_star_(
                    (vals(xaire_eval_ops(Rem_4, Env, Mdata, Vt)))(eff(xaire_resolve_mem_addr(al_nth(0, vals), al_nth(1, vals), Op, Dgen, Agen, xaire_type_bytes(Mty_4)))),
                    [begin
                        Cur = xaire_mem_load(Mem, eff, Mty_4),
                        Eqp = xaire_cas_eq_p(Mty_4, Cur, al_nth(2, vals)),
                        xaire_ok_star_(
                            (nm(
                                case al_truthy(Eqp) of
                                    true -> xaire_mem_store_safe(Mem, eff, Mty_4, al_nth(3, vals), Op);
                                    false -> {values, true, Mem}
                                end
                            ))(),
                            [begin
                                Res = case (xaire_list_len(Dsts) == 2) of
                                    true -> [Cur, xaire_mk_b1(Eqp)];
                                    false -> [Cur]
                                end,
                                xaire_finish_mem(St, Dsts, Res, Facts, Agen, nm, Hp, Tc, 1, Asize)
                            end]
                        )
                    end]
                )
        end;
        AlCase_4 when AlCase_4 =:= "l.xchg"; AlCase_4 =:= "l.xadd" -> Mr_5 = xaire_extract_mty_and_rest(Args, D0ty),
        Mty_5 = al_car(Mr_5),
        Rem_5 = al_cdr(Mr_5),
        case (xaire_list_len(Rem_5) < 3) of
            true -> xaire_trap("arity", (Op ++ " expects base, off, val"));
            false ->
                xaire_ok_star_(
                    (vals(xaire_eval_ops(Rem_5, Env, Mdata, Vt)))(eff(xaire_resolve_mem_addr(al_nth(0, vals), al_nth(1, vals), Op, Dgen, Agen, xaire_type_bytes(Mty_5)))),
                    [begin
                        Cur_1 = xaire_mem_load(Mem, eff, Mty_5),
                        Arg = al_nth(2, vals),
                        xaire_ok_star_(
                            (newv(
                                case (Op =:= "l.xchg") of
                                    true -> {values, true, Arg};
                                    false ->
                                        xaire_ok_star_(
                                            (ia(xaire_req_int(Arg, Op)))(),
                                            [begin
                                                Ic = xaire_unwrap_int(Cur_1),
                                                {values, true, xaire_mk_int_typed(
                                                (case is_number(Ic) of
                                                    true -> Ic;
                                                    false -> 0
                                                end + ia),
                                                Mty_5
                                            )}
                                            end]
                                        )
                                end
                            ))(nm(xaire_mem_store_safe(Mem, eff, Mty_5, newv, Op))),
                            [xaire_finish_mem(St, Dsts, [Cur_1], Facts, Agen, nm, Hp, Tc, 1, Asize)]
                        )
                    end]
                )
        end;
        AlCase_5 when AlCase_5 =:= "l.memcpy"; AlCase_5 =:= "l.memset" -> xaire_req_min_arity(
            3,
            Op,
            Args,
            [xaire_ok_star_(
                (vals(xaire_eval_ops(Args, Env, Mdata, Vt)))(daddr(xaire_base_addr(al_nth(0, vals), Dgen, Agen)), arg1(
                    case (Op =:= "l.memcpy") of
                        true -> xaire_base_addr(al_nth(1, vals), Dgen, Agen);
                        false -> xaire_req_int(al_nth(1, vals), Op)
                    end
                ), n(xaire_req_int(al_nth(2, vals), Op))),
                [case (n < 0) of
                    true -> xaire_trap("bounds", (Op ++ " negative length"));
                    false -> case ((xaire_st_fuel(St) - (1 + n)) < 0) of
                        true -> xaire_trap("fuel", (Op ++ " fuel limit exhausted"));
                        false -> Nm = case (Op =:= "l.memcpy") of
                            true -> xaire_memcpy(Mem, daddr, arg1, n);
                            false -> xaire_memset_loop(Mem, daddr, arg1, 0, n)
                        end,
                        {values, true, xaire_st_with_mem(St, al_wrap((Pc + 1)), Env, Agen, Nm, Hp, Tc, (1 + n), Asize)}
                    end
                end]
            )]
        );
        "l.tc.load" -> Mr_6 = xaire_extract_mty_and_rest(Args, D0ty),
        Mty_6 = al_car(Mr_6),
        Rem_6 = al_cdr(Mr_6),
        Nrem = xaire_list_len(Rem_6),
        Sname = case ((is_list(Rem_6) andalso Rem_6 =/= []) andalso al_pairp(al_car(Rem_6))) of
            true -> al_nth(1, al_car(Rem_6));
            false -> ""
        end,
        Sinfo = xaire_tc_slot_info(Sname),
        Qw = xaire_tc_slot_qwords(Sname),
        case (Sinfo =:= nil orelse Sinfo =:= []) of
            true -> xaire_trap("user", ("unknown TC slot: " ++ Sname));
            false -> case ((not (Nrem == 1)) andalso (not (Nrem == 2))) of
                true -> xaire_trap("arity", "l.tc.load expects slot [idx]");
                false -> xaire_ok_star_(
                    (ivals(xaire_eval_ops(al_cdr(Rem_6), Env, Mdata, Vt)))(idx(
                        case (is_list(ivals) andalso ivals =/= []) of
                            true -> xaire_req_int(al_car(ivals), Op);
                            false -> {values, true, 0}
                        end
                    )),
                    [case ((is_list(ivals) andalso ivals =/= []) andalso ((idx < 0) orelse (idx >= Qw))) of
                        true -> xaire_trap("bounds", ("l.tc.load index out of bounds for " ++ Sname));
                        false ->
                            RawV = maps:get((al_nth(0, Sinfo) + (idx * 8)), Tc, nil),
                            Res_1 = case (not (RawV =:= nil orelse RawV =:= [])) of
                                true -> RawV;
                                false -> case al_truthy(al_nth(1, Sinfo)) of
                                    true -> nil;
                                    false -> case (Mty_6 =:= "val") of
                                        true -> nil;
                                        false -> case (Mty_6 =:= "ptr") of
                                            true -> xaire_mk_ptr(0);
                                            false -> case (Mty_6 =:= "f64") of
                                                true -> xaire_mk_f64(0.0);
                                                false -> xaire_mk_i64(0)
                                            end
                                        end
                                    end
                                end
                            end,
                            xaire_finish1(St, Dsts, Res_1, Facts)
                    end]
                )
            end
        end;
        "l.tc.store" -> Mr_7 = xaire_extract_mty_and_rest(Args, nil),
        Rem_7 = al_cdr(Mr_7),
        Sname_1 = case ((is_list(Rem_7) andalso Rem_7 =/= []) andalso al_pairp(al_car(Rem_7))) of
            true -> al_nth(1, al_car(Rem_7));
            false -> ""
        end,
        Sinfo_1 = xaire_tc_slot_info(Sname_1),
        Qw_1 = xaire_tc_slot_qwords(Sname_1),
        case (Sinfo_1 =:= nil orelse Sinfo_1 =:= []) of
            true -> xaire_trap("user", ("unknown TC slot: " ++ Sname_1));
            false ->
                xaire_ok_star_(
                    (vals(xaire_eval_ops(al_cdr(Rem_7), Env, Mdata, Vt)))(),
                    [begin
                        Nvals_1 = xaire_list_len(vals),
                        case ((Nvals_1 < 1) orelse (Nvals_1 > 2)) of
                            true -> xaire_trap("arity", "l.tc.store expects slot [idx] val");
                            false ->
                                xaire_ok_star_(
                                    (idx(
                                        case (Nvals_1 == 2) of
                                            true -> xaire_req_int(al_nth(0, vals), Op);
                                            false -> {values, true, 0}
                                        end
                                    ))(),
                                    [case ((Nvals_1 == 2) andalso ((idx < 0) orelse (idx >= Qw_1))) of
                                        true -> xaire_trap("bounds", ("l.tc.store index out of bounds for " ++ Sname_1));
                                        false ->
                                            Sv = case (Nvals_1 == 2) of
                                                true -> al_nth(1, vals);
                                                false -> al_nth(0, vals)
                                            end,
                                            Ntc = al_put(Tc, (al_nth(0, Sinfo_1) + (idx * 8)), Sv),
                                            {values, true, xaire_st_with_mem(St, al_wrap((Pc + 1)), Env, Agen, Mem, Hp, Ntc, 1, Asize)}
                                    end]
                                )
                        end
                    end]
                )
        end;
        _ -> xaire_trap("user", ("unhandled mem op " ++ Op))
    end.

%% Initializes payload slots (from offset 8 to limit) of an `l.alloc.fill` allocation with a repeated fill value.
% -spec xaire_alloc_fill_loop(xaae_mem_map(), any(), any(), any(), any()) -> xaae_mem_map().
xaire_alloc_fill_loop(Mem, Base, Off, Limit, V) ->
    case (Off >= Limit) of
        true -> Mem;
        false -> xaire_alloc_fill_loop(xaire_mem_store(Mem, (Base + Off), "val", V), Base, (Off + 8), Limit, V)
    end.

%% Executes AIR-L SIMD vector instructions (`v.load`, `v.store`, `v.broadcast`, `v.add`, `v.mul`, `v.fma`,
%% `v.cmpeq`, `v.movemask`, `v.reduce`, `v.or`, `v.widen`, `v.extract`, and the no-op `v.zeroupper`).
% -spec xaire_eval_simd(xaae_any_list(), xaae_state()) -> any().
xaire_eval_simd(Inst, St) ->
    Op = al_nth(2, Inst),
    Args = al_nth(3, Inst),
    Dsts = al_nth(1, Inst),
    Facts = al_nth(4, Inst),
    D0ty = case (is_list(Dsts) andalso Dsts =/= []) of
        true -> al_nth(1, al_car(Dsts));
        false -> nil
    end,
    Fn = xaire_st_fn(St),
    Blk = xaire_st_blk(St),
    Pc = xaire_st_pc(St),
    Env = xaire_st_env(St),
    Vt = al_nth(6, Fn),
    Dgen = xaire_st_dgen(St),
    Agen = xaire_st_agen(St),
    Mem = xaire_st_mem(St),
    Mdata = xaire_st_data(St),
    case Op of
        "v.load" -> Mr = xaire_extract_mty_and_rest(Args, D0ty),
        Vty = al_car(Mr),
        Rem = al_cdr(Mr),
        case ((not ((is_list(Vty) andalso Vty =/= []) andalso (al_car(Vty) =:= vec))) orelse
            (xaire_list_len(Rem) < 2)) of
            true -> xaire_trap("type", "v.load invalid vector type or args");
            false ->
                Ety = al_nth(1, Vty),
                Lanes = al_nth(2, Vty),
                xaire_ok_star_(
                    (vals(xaire_eval_ops(Rem, Env, Mdata, Vt)))(eff(xaire_resolve_mem_addr(al_nth(0, vals), al_nth(1, vals), Op, Dgen, Agen, nil))),
                    [xaire_finish1(
                        St,
                        Dsts,
                        xaire_mk_vec(Ety, xaire_simd_load_loop(Mem, eff, Ety, xaire_type_bytes(Ety), 0, Lanes, nil)),
                        Facts
                    )]
                )
        end;
        "v.store" -> Mr_1 = xaire_extract_mty_and_rest(Args, nil),
        Rem_1 = al_cdr(Mr_1),
        case (xaire_list_len(Rem_1) < 3) of
            true -> xaire_trap("arity", "v.store expects base, off, vec");
            false ->
                xaire_ok_star_(
                    (vals(xaire_eval_ops(Rem_1, Env, Mdata, Vt)))(),
                    [begin
                        Vv = al_nth(2, vals),
                        case (not al_truthy(xaire_tag_head_p(Vv, 'xaire-vec'))) of
                            true -> xaire_trap("type", "v.store expects vector value");
                            false ->
                                xaire_ok_star_(
                                    (eff(xaire_resolve_mem_addr(al_nth(0, vals), al_nth(1, vals), Op, Dgen, Agen, nil)))(),
                                    [begin
                                        Ety_1 = al_nth(1, Vv),
                                        Nm = xaire_simd_store_loop(Mem, eff, Ety_1, xaire_type_bytes(Ety_1), al_nth(2, Vv), 0),
                                        {values, true, xaire_st_with_mem(
                                        St,
                                        al_wrap((Pc + 1)),
                                        Env,
                                        Agen,
                                        Nm,
                                        al_at(St, 11),
                                        al_at(St, 12),
                                        1,
                                        al_at(St, 20)
                                    )}
                                    end]
                                )
                        end
                    end]
                )
        end;
        "v.broadcast" -> Mr_2 = xaire_extract_mty_and_rest(Args, D0ty),
        Vty_1 = al_car(Mr_2),
        Rem_2 = al_cdr(Mr_2),
        case ((not ((is_list(Vty_1) andalso Vty_1 =/= []) andalso (al_car(Vty_1) =:= vec))) orelse
            (xaire_list_len(Rem_2) < 1)) of
            true -> xaire_trap("type", "v.broadcast invalid vector type or args");
            false ->
                Ety_2 = al_nth(1, Vty_1),
                Lanes_1 = al_nth(2, Vty_1),
                xaire_ok_star_(
                    (vals(xaire_eval_ops(Rem_2, Env, Mdata, Vt)))(sv(
                        case ((Ety_2 =:= "f64") orelse (Ety_2 =:= "f32")) of
                            true ->
                                xaire_ok_star_(
                                    (fv(xaire_req_f64(al_nth(0, vals), Op)))(),
                                    [{values, true, xaire_simd_f64_to_lane(
                                        Ety_2,
                                        case (Ety_2 =:= "f32") of
                                            true -> xaire_round_f32(fv);
                                            false -> fv
                                        end
                                    )}]
                                );
                            false ->
                                xaire_ok_star_(
                                    (iv(xaire_req_int(al_nth(0, vals), Op)))(),
                                    [{values, true, xaire_int_wrap(iv, xaire_type_bits(Ety_2))}]
                                )
                        end
                    )),
                    [xaire_finish1(St, Dsts, xaire_mk_vec(Ety_2, xaire_simd_bcast_loop(Lanes_1, sv, nil)), Facts)]
                )
        end;
        AlCase_1 when AlCase_1 =:= "v.add"; AlCase_1 =:= "v.mul"; AlCase_1 =:= "v.cmpeq"; AlCase_1 =:= "v.or" -> case (xaire_list_len(Args) < 2) of
            true -> xaire_trap("arity", (Op ++ " expects 2 vectors"));
            false ->
                xaire_ok_star_(
                    (vals(xaire_eval_ops(Args, Env, Mdata, Vt)))(),
                    [begin
                        V0 = al_nth(0, vals),
                        V1 = al_nth(1, vals),
                        case ((not al_truthy(xaire_tag_head_p(V0, 'xaire-vec'))) orelse
                            (not al_truthy(xaire_tag_head_p(V1, 'xaire-vec'))) orelse
                            (not (al_nth(1, V0) =:= al_nth(1, V1))) orelse
                            (not (xaire_list_len(al_nth(2, V0)) == xaire_list_len(al_nth(2, V1))))) of
                            true -> xaire_trap("type", (Op ++ " expects matching xaire-vec operands"));
                            false ->
                                Ety_3 = al_nth(1, V0),
                                Lanes_2 = case (Op =:= "v.or") of
                                    true -> xaire_simd_or_loop(Ety_3, al_nth(2, V0), al_nth(2, V1), nil);
                                    false -> xaire_simd_map2(Op, Ety_3, al_nth(2, V0), al_nth(2, V1), nil)
                                end,
                                xaire_finish1(St, Dsts, xaire_mk_vec(Ety_3, Lanes_2), Facts)
                        end
                    end]
                )
        end;
        "v.fma" -> case (xaire_list_len(Args) < 3) of
            true -> xaire_trap("arity", "v.fma expects 3 vectors");
            false ->
                xaire_ok_star_(
                    (vals(xaire_eval_ops(Args, Env, Mdata, Vt)))(),
                    [begin
                        V0_1 = al_nth(0, vals),
                        V1_1 = al_nth(1, vals),
                        V2 = al_nth(2, vals),
                        case ((not al_truthy(xaire_tag_head_p(V0_1, 'xaire-vec'))) orelse
                            (not al_truthy(xaire_tag_head_p(V1_1, 'xaire-vec'))) orelse
                            (not al_truthy(xaire_tag_head_p(V2, 'xaire-vec'))) orelse
                            (not (al_nth(1, V0_1) =:= al_nth(1, V1_1))) orelse
                            (not (al_nth(1, V0_1) =:= al_nth(1, V2)))) of
                            true -> xaire_trap("type", "v.fma expects matching xaire-vec operands");
                            false ->
                                Ety_4 = al_nth(1, V0_1),
                                xaire_finish1(
                                    St,
                                    Dsts,
                                    xaire_mk_vec(Ety_4, xaire_simd_map3(Ety_4, al_nth(2, V0_1), al_nth(2, V1_1), al_nth(2, V2), nil)),
                                    Facts
                                )
                        end
                    end]
                )
        end;
        "v.movemask" -> HasTy = ((is_list(Args) andalso Args =/= []) andalso (al_car(al_car(Args)) =:= 'imm-type')),
        Mty = case al_truthy(HasTy) of
            true -> al_nth(1, al_car(Args));
            false -> nil
        end,
        Rem_3 = case al_truthy(HasTy) of
            true -> al_cdr(Args);
            false -> Args
        end,
        case (not (xaire_list_len(Rem_3) == 1)) of
            true -> xaire_trap("arity", "v.movemask expects exactly 1 vector");
            false ->
                xaire_ok_star_(
                    (vals(xaire_eval_ops(Rem_3, Env, Mdata, Vt)))(),
                    [begin
                        V0_2 = al_nth(0, vals),
                        case (not al_truthy(xaire_tag_head_p(V0_2, 'xaire-vec'))) of
                            true -> xaire_trap("type", "v.movemask expects xaire-vec");
                            false -> case (not al_truthy(xaire_simd_vec_matches_mty_p(V0_2, Mty))) of
                                true -> xaire_trap("type", "v.movemask operand mismatches imm-type");
                                false -> xaire_finish1(
                                    St,
                                    Dsts,
                                    xaire_mk_i64(xaire_simd_movemask_loop(al_nth(1, V0_2), al_nth(2, V0_2), 1, 0)),
                                    Facts
                                )
                            end
                        end
                    end]
                )
        end;
        "v.reduce" -> HasRop = ((is_list(Args) andalso Args =/= []) andalso (al_car(al_car(Args)) =:= 'imm-sym')),
        Rop = case al_truthy(HasRop) of
            true -> string:lowercase(al_nth(1, al_car(Args)));
            false -> "add"
        end,
        Rem0 = case al_truthy(HasRop) of
            true -> al_cdr(Args);
            false -> Args
        end,
        HasTy_1 = ((is_list(Rem0) andalso Rem0 =/= []) andalso (al_car(al_car(Rem0)) =:= 'imm-type')),
        Mty_1 = case al_truthy(HasTy_1) of
            true -> al_nth(1, al_car(Rem0));
            false -> nil
        end,
        Rem_4 = case al_truthy(HasTy_1) of
            true -> al_cdr(Rem0);
            false -> Rem0
        end,
        case (not (xaire_list_len(Rem_4) == 1)) of
            true -> xaire_trap("arity", "v.reduce expects exactly 1 vector");
            false ->
                xaire_ok_star_(
                    (vals(xaire_eval_ops(Rem_4, Env, Mdata, Vt)))(),
                    [begin
                        V0_3 = al_nth(0, vals),
                        case ((not al_truthy(xaire_tag_head_p(V0_3, 'xaire-vec'))) orelse al_null(al_nth(2, V0_3))) of
                            true -> xaire_trap("type", "v.reduce expects non-empty xaire-vec");
                            false -> case (not al_truthy(xaire_simd_vec_matches_mty_p(V0_3, Mty_1))) of
                                true -> xaire_trap("type", "v.reduce operand mismatches imm-type");
                                false -> Ety_5 = al_nth(1, V0_3),
                                Es = al_nth(2, V0_3),
                                IsFl = ((Ety_5 =:= "f64") orelse (Ety_5 =:= "f32")),
                                case (not al_truthy(xaire_simd_reduce_op_ok_p(Rop, IsFl))) of
                                    true -> xaire_trap("type", ("v.reduce invalid reduction op " ++ Rop));
                                    false ->
                                        Init = case al_truthy(IsFl) of
                                            true -> xaire_simd_lane_to_f64(Ety_5, al_car(Es));
                                            false -> al_car(Es)
                                        end,
                                        Red = xaire_simd_reduce_loop(Rop, Ety_5, al_cdr(Es), Init),
                                        Res = case al_truthy(IsFl) of
                                            true -> xaire_mk_f64(Red);
                                            false -> xaire_mk_int_typed(Red, Ety_5)
                                        end,
                                        xaire_finish1(St, Dsts, Res, Facts)
                                end
                            end
                        end
                    end]
                )
        end;
        "v.widen" -> Mr_3 = xaire_extract_mty_and_rest(Args, D0ty),
        Vty_2 = al_car(Mr_3),
        Rem_5 = al_cdr(Mr_3),
        case ((not ((is_list(Vty_2) andalso Vty_2 =/= []) andalso (al_car(Vty_2) =:= vec))) orelse
            (not (xaire_list_len(Rem_5) == 1))) of
            true -> xaire_trap("type", "v.widen invalid vector type or args");
            false ->
                xaire_ok_star_(
                    (vals(xaire_eval_ops(Rem_5, Env, Mdata, Vt)))(),
                    [begin
                        V0_4 = al_nth(0, vals),
                        case ((not al_truthy(xaire_tag_head_p(V0_4, 'xaire-vec'))) orelse
                            (xaire_list_len(al_nth(2, V0_4)) < al_nth(2, Vty_2))) of
                            true -> xaire_trap("type", "v.widen expects a xaire-vec with enough lanes");
                            false ->
                                Res_1 = xaire_mk_vec(
                                    al_nth(1, Vty_2),
                                    xaire_simd_widen_loop(al_nth(1, V0_4), al_nth(1, Vty_2), al_nth(2, V0_4), al_nth(2, Vty_2), nil)
                                ),
                                xaire_finish1(St, Dsts, Res_1, Facts)
                        end
                    end]
                )
        end;
        "v.extract" -> Mr_4 = xaire_extract_mty_and_rest(Args, D0ty),
        Rty = al_car(Mr_4),
        Rem_6 = al_cdr(Mr_4),
        KOp = case ((is_list(Rem_6) andalso Rem_6 =/= []) andalso al_pairp(al_cdr(Rem_6))) of
            true -> al_nth(1, Rem_6);
            false -> nil
        end,
        K = case ((is_list(KOp) andalso KOp =/= []) andalso (al_car(KOp) =:= 'imm-i')) of
            true -> al_nth(1, KOp);
            false -> -1
        end,
        case ((Rty =:= nil orelse Rty =:= []) orelse (K < 0) orelse (not (xaire_list_len(Rem_6) == 2))) of
            true -> xaire_trap("type", "v.extract expects a type, a vector and an immediate index");
            false ->
                xaire_ok_star_(
                    (vals(xaire_eval_ops_loop([al_car(Rem_6)], Env, Mdata, Vt, nil)))(),
                    [begin
                        V0_5 = al_nth(0, vals),
                        Ety_6 = case al_truthy(xaire_tag_head_p(V0_5, 'xaire-vec')) of
                            true -> al_nth(1, V0_5);
                            false -> nil
                        end,
                        Es_1 = case (Ety_6 =:= nil orelse Ety_6 =:= []) of
                            true -> nil;
                            false -> al_nth(2, V0_5)
                        end,
                        VecP = ((is_list(Rty) andalso Rty =/= []) andalso (al_car(Rty) =:= vec)),
                        M = case al_truthy(VecP) of
                            true -> al_nth(2, Rty);
                            false -> 1
                        end,
                        First = (K * M),
                        case ((Ety_6 =:= nil orelse Ety_6 =:= []) orelse ((First + M) > xaire_list_len(Es_1))) of
                            true -> xaire_trap("type", "v.extract lane or part out of range");
                            false ->
                                Part = xaire_simd_take(xaire_simd_drop(Es_1, First), M, nil),
                                Lane = al_car(Part),
                                Res_2 = case al_truthy(VecP) of
                                    true -> xaire_mk_vec(Ety_6, Part);
                                    false -> case ((Ety_6 =:= "f64") orelse (Ety_6 =:= "f32")) of
                                        true -> xaire_mk_f64(xaire_simd_lane_to_f64(Ety_6, Lane));
                                        false -> xaire_mk_int_typed(Lane, Ety_6)
                                    end
                                end,
                                xaire_finish1(St, Dsts, Res_2, Facts)
                        end
                    end]
                )
        end;
        "v.zeroupper" -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Env)};
        _ -> xaire_trap("user", ("unknown simd op " ++ Op))
    end.

%% Tests whether a dereferenced scrutinee matches a parsed `switch` / `h.case` key descriptor.
% -spec xaire_match_sw_key_p(any(), xaae_any_list()) -> boolean().
xaire_match_sw_key_p(V, Kdesc) ->
    Ktag = al_car(Kdesc),
    case (Ktag =:= 'k-int') of
        true -> Nv = xaire_unwrap_strict_int(V),
        (is_number(Nv) andalso (Nv == al_nth(1, Kdesc)));
        false -> case (Ktag =:= 'k-sym') of
            true -> ((not (V =:= nil orelse V =:= [])) andalso
                (not (V =:= true)) andalso
                is_atom(V) andalso
                (symbol_to_string(V) =:= al_nth(1, Kdesc)));
            false -> case (Ktag =:= 'k-str') of
                true -> (is_list(V) andalso (V =:= al_nth(1, Kdesc)));
                false -> case (Ktag =:= 'k-nil') of
                    true -> (V =:= nil orelse V =:= []);
                    false -> case (Ktag =:= 'k-t') of
                        true -> (V =:= true);
                        false -> nil
                    end
                end
            end
        end
    end.

%% Scans `switch` / `h.case` arms in order, returning the first matching target block or trailing default `blk-ref`.
% -spec xaire_match_case_arms(any(), xaae_any_list(), xaae_gen_set()) -> any().
xaire_match_case_arms(V, Arms, DeadGens) ->
    case (Arms =:= nil orelse Arms =:= []) of
        true -> nil;
        false ->
            Arm = al_car(Arms),
            case (al_car(Arm) =:= 'sw-arm') of
                true -> case al_truthy(xaire_match_sw_key_p(V, al_nth(1, Arm))) of
                    true -> al_nth(2, Arm);
                    false -> xaire_match_case_arms(V, al_cdr(Arms), DeadGens)
                end;
                false -> case (al_car(Arm) =:= 'blk-ref') of
                    true -> Arm;
                    false -> xaire_match_case_arms(V, al_cdr(Arms), DeadGens)
                end
            end
    end.

%% Checks a function's attribute list for `var-results`, indicating variable-arity multi-value return padding.
% -spec xaire_var_results_p(xaae_any_list()) -> boolean().
xaire_var_results_p(Attrs) ->
    case (Attrs =:= nil orelse Attrs =:= []) of
        true -> nil;
        false -> case (xaire_ident_str(al_car(Attrs)) =:= "var-results") of
            true -> true;
            false -> xaire_var_results_p(al_cdr(Attrs))
        end
    end.

%% Determines whether a call site should pad/truncate multi-value returns (indirect/MV/builtin calls or `var-results` callees).
% -spec xaire_call_fills_results_p(xaae_any_list(), xaae_state()) -> boolean().
xaire_call_fills_results_p(CalleeFn, St) ->
    Ins = al_at(al_nth(3, xaire_st_blk(St)), xaire_st_pc(St)),
    Op = al_nth(2, Ins),
    Args = al_nth(3, Ins),
    Rname = case ((Op =:= "call.rt") andalso (is_list(Args) andalso Args =/= [])) of
        true -> al_nth(1, al_car(Args));
        false -> nil
    end,
    case (Op =:= "call.clo") of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (Op =:= "h.mv.call") of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    case (Rname =:= "rt_b_funcall") of
                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                        _ ->
                            case (Rname =:= "rt_b_apply") of
                                AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                _ ->
                                    case xaire_var_results_p(al_nth(7, CalleeFn)) of
                                        AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5;
                                        _ ->
                                            (xaire_list_len(al_nth(3, CalleeFn)) >= 1)
                                    end
                            end
                    end
            end
    end.

%% Removes any existing occurrence of guard kind `k` from a pending ret-guard list before move-to-front insertion.
xaire_rg_remove(K, Rgs, Acc) ->
    case (Rgs =:= nil orelse Rgs =:= []) of
        true -> lists:reverse(Acc);
        false -> case (K =:= al_car(Rgs)) of
            true -> xaire_rg_remove(K, al_cdr(Rgs), Acc);
            false -> xaire_rg_remove(K, al_cdr(Rgs), al_cons(al_car(Rgs), Acc))
        end
    end.

%% Inserts guard kind `k` at the front of the active frame's pending ret-guard list (preserving inner-to-outer order).
xaire_rg_add(K, Rgs) ->
    case (K =:= nil orelse K =:= []) of
        true -> Rgs;
        false -> al_cons(K, xaire_rg_remove(K, Rgs, nil))
    end.

%% Extracts the string kind from a terminator's `(attr ret-guard <kind>)` attribute, or nil when absent.
xaire_term_retguard(Attrs) ->
    case (Attrs =:= nil orelse Attrs =:= []) of
        true -> nil;
        false -> case (al_pairp(al_car(Attrs)) andalso
            (xaire_ident_str(al_car(al_car(Attrs))) =:= "ret-guard") andalso
            al_pairp(al_cdr(al_car(Attrs)))) of
            true -> V = al_nth(1, al_car(Attrs)),
            case is_list(V) of
                true -> V;
                false -> case is_atom(V) of
                    true -> symbol_to_string(V);
                    false -> nil
                end
            end;
            false -> xaire_term_retguard(al_cdr(Attrs))
        end
    end.

%% Records a tailcall's ret-guard kind in O(1) space on the top call-stack frame (or a single `'root-rg` frame).
xaire_push_tail_rg(Rg, St) ->
    case (Rg =:= nil orelse Rg =:= []) of
        true -> St;
        false ->
            Cstk = xaire_st_cstk(St),
            Ncstk = case (Cstk =:= nil orelse Cstk =:= []) of
                true -> [['root-rg', nil, nil, nil, nil, -1, nil, nil, [Rg]]];
                false -> case (al_car(al_car(Cstk)) =:= 'root-rg') of
                    true -> Fr = al_car(Cstk),
                    al_cons(['root-rg', nil, nil, nil, nil, -1, nil, nil, xaire_rg_add(Rg, al_nth(8, Fr))], al_cdr(Cstk));
                    false -> case (al_car(al_car(Cstk)) =:= 'try-frame') of
                        true -> Fr_1 = al_car(Cstk),
                        al_cons([
    'try-frame',
    al_nth(1, Fr_1),
    al_nth(2, Fr_1),
    al_nth(3, Fr_1),
    al_nth(4, Fr_1),
    al_nth(5, Fr_1),
    al_nth(6, Fr_1),
    al_nth(7, Fr_1),
    xaire_rg_add(Rg, al_nth(8, Fr_1)),
    al_nth(9, Fr_1),
    al_nth(10, Fr_1),
    al_nth(11, Fr_1)
], al_cdr(Cstk));
                        false -> Fr_2 = al_car(Cstk),
                        al_cons([
    al_nth(0, Fr_2),
    al_nth(1, Fr_2),
    al_nth(2, Fr_2),
    al_nth(3, Fr_2),
    al_nth(4, Fr_2),
    al_nth(5, Fr_2),
    al_nth(6, Fr_2),
    al_nth(7, Fr_2),
    xaire_rg_add(Rg, al_nth(8, Fr_2))
], al_cdr(Cstk))
                    end
                end
            end,
            al_vec([
                al_at(St, 0),
                al_at(St, 1),
                al_at(St, 2),
                al_at(St, 3),
                Ncstk,
                al_at(St, 5),
                al_at(St, 6),
                al_at(St, 7),
                al_at(St, 8),
                al_at(St, 9),
                al_at(St, 10),
                al_at(St, 11),
                al_at(St, 12),
                al_at(St, 13),
                al_at(St, 14),
                al_at(St, 15),
                al_at(St, 16),
                al_at(St, 17),
                al_at(St, 18),
                al_at(St, 19),
                al_at(St, 20),
                al_at(St, 21)
            ])
    end.

%% Checks a single return value against a pending list of ret-guard kinds in inner-to-outer order, trapping on mismatch.
xaire_check_rgs_loop(Rgs, V, Dgen, Mem) ->
    case (Rgs =:= nil orelse Rgs =:= []) of
        true -> {values, true, true};
        false -> case (al_car(Rgs) =:= "any") of
            true -> xaire_check_rgs_loop(al_cdr(Rgs), V, Dgen, Mem);
            false -> {values, Okm, Hit} = xaire_val_is_kind_p(V, al_car(Rgs), Dgen, Mem),
            case (Okm =:= nil orelse Okm =:= []) of
                true -> {values, nil, Hit};
                false -> case (Hit =:= nil orelse Hit =:= []) of
                    true -> {values, nil, [trap, "type", ("ret-guard failed: expected " ++ al_car(Rgs))]};
                    false -> xaire_check_rgs_loop(al_cdr(Rgs), V, Dgen, Mem)
                end
            end
        end
    end.

%% Truncates multi-value results to one value and runs any pending frame ret-guards before resuming the caller.
xaire_apply_frame_rgs(Rgs, Rvals, Dgen, Mem) ->
    case (Rgs =:= nil orelse Rgs =:= []) of
        true -> {values, true, Rvals};
        false ->
            V0 = case (is_list(Rvals) andalso Rvals =/= []) of
                true -> al_car(Rvals);
                false -> nil
            end,
            {values, Ok, Err} = xaire_check_rgs_loop(Rgs, V0, Dgen, Mem),
            case (Ok =:= nil orelse Ok =:= []) of
                true -> {values, nil, Err};
                false -> {values, true, [V0]}
            end
    end.

%% Invokes an AIR function (with optional active closure), performing O(1) TCO frame replacement
%% on tail calls and trapping if a tail call occurs inside an active catch or arena region.
% -spec xaire_exec_call_clo(xaae_any_list(), xaae_any_list(), any(), xaae_any_list(), boolean(), xaae_state()) -> any().
xaire_exec_call_clo(CalleeFn, ArgVals, CloV, Dsts, IsTail, St) ->
    Cfid = xaire_st_cfid(St),
    Kstk = xaire_st_kstk(St),
    Astk = xaire_st_astk(St),
    case (al_truthy(IsTail) andalso
        (((is_list(Kstk) andalso Kstk =/= []) andalso (al_nth(0, al_car(Kstk)) == Cfid)) orelse
            ((is_list(Astk) andalso Astk =/= []) andalso (al_cdr(al_car(Astk)) == Cfid)))) of
        true -> {values, nil, [trap, "user", "tailcall illegal inside active catch or arena region"]};
        false ->
            Fparams = al_nth(2, CalleeFn),
            Bmap = al_nth(4, CalleeFn),
            EntryName = al_nth(5, CalleeFn),
            Eblk = maps:get(EntryName, Bmap, nil),
            {values, Ok, Env1} = xaire_bind_params_loop(
                Fparams,
                ArgVals,
                #{},
                xaire_st_chkf(St),
                xaire_st_dgen(St),
                xaire_st_mem(St),
                al_nth(1, CalleeFn)
            ),
            case (Ok =:= nil orelse Ok =:= []) of
                true -> {values, nil, Env1};
                false ->
                    {values, Ok2, Env2} = xaire_bind_params_loop(
                        al_nth(2, Eblk),
                        ArgVals,
                        Env1,
                        xaire_st_chkf(St),
                        xaire_st_dgen(St),
                        xaire_st_mem(St),
                        (al_nth(1, CalleeFn) ++ ":entry")
                    ),
                    case (Ok2 =:= nil orelse Ok2 =:= []) of
                        true -> {values, nil, Env2};
                        false -> case al_truthy(IsTail) of
                            true -> {values, true, al_vec([
    CalleeFn,
    Eblk,
    0,
    Env2,
    al_at(St, 4),
    Kstk,
    Astk,
    al_at(St, 7),
    al_at(St, 8),
    al_at(St, 9),
    al_at(St, 10),
    al_at(St, 11),
    al_at(St, 12),
    (al_at(St, 13) - 1),
    (al_at(St, 14) + 1),
    al_at(St, 15),
    al_at(St, 16),
    al_at(St, 17),
    al_at(St, 18),
    Cfid,
    al_at(St, 20),
    CloV
])};
                            false -> Nfid = al_at(St, 18),
                            RetFrame = [
                                xaire_st_fn(St),
                                xaire_st_blk(St),
                                al_wrap((xaire_st_pc(St) + 1)),
                                xaire_st_env(St),
                                Dsts,
                                Cfid,
                                xaire_st_cur_clo(St),
                                xaire_call_fills_results_p(CalleeFn, St),
                                nil
                            ],
                            {values, true, al_vec([
    CalleeFn,
    Eblk,
    0,
    Env2,
    al_cons(RetFrame, al_at(St, 4)),
    Kstk,
    Astk,
    al_at(St, 7),
    al_at(St, 8),
    al_at(St, 9),
    al_at(St, 10),
    al_at(St, 11),
    al_at(St, 12),
    (al_at(St, 13) - 1),
    (al_at(St, 14) + 1),
    al_at(St, 15),
    al_at(St, 16),
    al_at(St, 17),
    (Nfid + 1),
    Nfid,
    al_at(St, 20),
    CloV
])}
                        end
                    end
            end
    end.

%% Direct non-closure wrapper around `xaire-exec-call-clo` for `call`, `call.u`, `tailcall`, and `tailcall.u`.
% -spec xaire_exec_call(xaae_any_list(), xaae_any_list(), xaae_any_list(), boolean(), xaae_state()) -> any().
xaire_exec_call(CalleeFn, ArgVals, Dsts, IsTail, St) ->
    xaire_exec_call_clo(CalleeFn, ArgVals, nil, Dsts, IsTail, St).

%% Left-folds variadic builtin arithmetic (`+`, `-`, `*`) through two-argument runtime routines.
% !caps: !try
% -spec xaire_fold_rt_binop(string(), any(), xaae_any_list(), xaae_state()) -> any().
xaire_fold_rt_binop(Rname, Acc, Rest, St) ->
    case (Rest =:= nil orelse Rest =:= []) of
        true -> {values, true, [Acc]};
        false ->
            {values, Ok, R} = xaire_call_rt(Rname, [Acc, al_car(Rest)], St),
            case (Ok =:= nil orelse Ok =:= []) of
                true -> {values, nil, R};
                false -> xaire_fold_rt_binop(Rname, al_car(R), al_cdr(Rest), St)
            end
    end.

%% Puts flat alternating key/value closure arguments into acc for the first-class `map` builtin (rt_b_map_new).
% !caps: !try
% -spec xaire_map_new_loop(any(), xaae_any_list(), xaae_state()) -> any().
xaire_map_new_loop(Acc, Kvs, St) ->
    case (Kvs =:= nil orelse Kvs =:= []) of
        true -> {values, true, [Acc]};
        false ->
            {values, Ok, R} = xaire_call_rt("rt_b_map_put", [Acc, al_car(Kvs), al_car(al_cdr(Kvs))], St),
            case (Ok =:= nil orelse Ok =:= []) of
                true -> {values, nil, R};
                false -> xaire_map_new_loop(al_car(R), al_cdr(al_cdr(Kvs)), St)
            end
    end.

%% Translate the spelling of a first-class builtin to a packed runtime label, if it is supported.
% -spec xaire_packed_builtin_label(string(), integer(), xaae_str_list()) -> string().
xaire_packed_builtin_label(Name, I, Acc) ->
    case (I >= al_len(Name)) of
        true -> ("rt_b_" ++ bytes_concat(lists:reverse(Acc)));
        false ->
            Ch = al_at(Name, I),
            xaire_packed_builtin_label(
                Name,
                al_wrap((I + 1)),
                al_cons(bytes_byte(
                    case (Ch =:= 45) of
                        true -> 95;
                        false -> Ch
                    end
                ), Acc)
            )
    end.

%% Maps a first-class Alien builtin name to its direct `rt_b_*` / `rt_*` runtime routine target, or `nil`.
% local
% -spec xaire_builtin_rt_alias(string()) -> string() | nil.
xaire_builtin_rt_alias(Bname) ->
    case Bname of
        "vec" -> "rt_b_vec";
        "/" -> "rt_div2";
        "mod" -> "rt_mod2";
        "<" -> "rt_b_lt";
        "<=" -> "rt_b_le";
        ">" -> "rt_b_gt";
        ">=" -> "rt_b_ge";
        "=" -> "rt_b_num_eq";
        "equal" -> "rt_b_equal";
        "cons" -> "rt_b_cons";
        "numberp" -> "rt_b_numberp";
        "strbufp" -> "rt_b_strbufp";
        "strbuf-push-byte!" -> "rt_b_strbuf_push_byte";
        "strbuf-push-str!" -> "rt_b_strbuf_push_str";
        "strbuf-push-slice!" -> "rt_b_strbuf_push_slice";
        "strbuf-push-i64!" -> "rt_b_strbuf_push_i64";
        "strbuf-clear!" -> "rt_b_strbuf_clear";
        "vec-len" -> "rt_b_vec_len";
        "length" -> "rt_b_length";
        "vec-ref" -> "rt_b_vec_ref";
        "vec-set" -> "rt_b_vec_set";
        AlCase_1 when AlCase_1 =:= "string-eq-at"; AlCase_1 =:= "bytes-span-eq" -> "rt_b_string_eq_at";
        "string-join" -> "rt_b_string_join";
        "string-length" -> "rt_b_string_length";
        "string-find" -> "rt_b_string_find";
        "string-ref" -> "rt_b_string_ref";
        "char-code" -> "rt_b_char_code";
        AlCase_2 when AlCase_2 =:= "sub"; AlCase_2 =:= "substring" -> "rt_b_substring";
        "string-downcase" -> "rt_b_string_downcase";
        "string-to-number" -> "rt_b_string_to_number";
        "string-to-symbol" -> "rt_b_string_to_symbol";
        "sym" -> "rt_b_sym";
        "int" -> "rt_b_int";
        "f64" -> "rt_b_f64";
        "f64->int" -> "rt_b_f64_to_int";
        "f64->str" -> "rt_b_f64_to_str";
        "nth" -> "rt_b_nth";
        AlCase_3 when AlCase_3 =:= "char-code-at"; AlCase_3 =:= "byte" -> "rt_b_char_code_at";
        AlCase_4 when AlCase_4 =:= "cat"; AlCase_4 =:= "string-append" -> "rt_b_string_append";
        "make-map" -> "rt_b_make_map";
        "map-len" -> "rt_b_map_len";
        AlCase_5 when AlCase_5 =:= "get"; AlCase_5 =:= "map-get" -> "rt_b_map_get";
        AlCase_6 when AlCase_6 =:= "has"; AlCase_6 =:= "map-has" -> "rt_b_map_has";
        "map-put" -> "rt_b_map_put";
        "put" -> "rt_b_put";
        "len" -> "rt_b_len";
        "at" -> "rt_b_at";
        "elt" -> "rt_b_elt";
        "append" -> "rt_b_append";
        "assoc" -> "rt_b_assoc";
        "member" -> "rt_b_member";
        "map-keys" -> "rt_b_map_keys";
        AlCase_7 when AlCase_7 =:= "del"; AlCase_7 =:= "map-del" -> "rt_b_map_del";
        "map-from-pairs" -> "rt_b_map_from_pairs";
        "map-merge" -> "rt_b_map_merge";
        "str" -> "rt_b_str";
        "format-sexp" -> "rt_b_format_sexp";
        "format-program" -> "rt_b_format_program";
        "parse-lisp" -> "rt_b_parse_lisp";
        "number-to-string" -> "rt_b_number_to_string";
        "symbol-to-string" -> "rt_b_symbol_to_string";
        "sha256" -> "rt_b_sha256";
        "hmac-sha256" -> "rt_b_hmac_sha256";
        "f64+" -> "rt_b_f64_add";
        "f64-" -> "rt_b_f64_sub";
        "f64*" -> "rt_b_f64_mul";
        "f64/" -> "rt_b_f64_div";
        "f64<" -> "rt_b_f64_lt";
        "f64>" -> "rt_b_f64_gt";
        "f64=" -> "rt_b_f64_eq";
        "f64sqrt" -> "rt_b_f64_sqrt";
        "reverse" -> "rt_b_reverse";
        _ -> nil
    end.

%% Dispatches `__xa_b_*` first-class builtin closures inside `call.clo`.
% !caps: !try
% -spec xaire_call_builtin_vals(string(), xaae_any_list(), xaae_state()) -> any().
xaire_call_builtin_vals(Bname, Vals, St) ->
    Dgen = xaire_st_dgen(St),
    Astk = xaire_st_astk(St),
    Mem = xaire_st_mem(St),
    RtAlias = xaire_builtin_rt_alias(Bname),
    case (not (RtAlias =:= nil orelse RtAlias =:= [])) of
        true -> xaire_call_rt(RtAlias, Vals, St);
        false ->
            case Bname of
                "map" -> case ((xaire_list_len(Vals) band 1) =:= 1) of
                    true -> xaire_trap("user", "map expects even number of key/value arguments\n");
                    false ->
                        xaire_ok_star_(
                            (r0(xaire_call_rt("rt_b_make_map", nil, St)))(),
                            [xaire_map_new_loop(al_car(r0), Vals, St)]
                        )
                end;
                "error" -> case (Vals =:= nil orelse Vals =:= []) of
                    true -> xaire_trap("user", "error");
                    false ->
                        xaire_ok_star_(
                            (parts(xaire_fmt_trap_vals(Vals, Dgen, Mem, nil)))(),
                            [xaire_trap("user", xaire_join_sp(parts))]
                        )
                end;
                "+" -> case (Vals =:= nil orelse Vals =:= []) of
                    true -> {values, true, [0]};
                    false -> case al_null(al_cdr(Vals)) of
                        true -> xaire_call_rt("rt_add2", [al_car(Vals), 0], St);
                        false -> xaire_fold_rt_binop("rt_add2", al_car(Vals), al_cdr(Vals), St)
                    end
                end;
                "-" -> case (Vals =:= nil orelse Vals =:= []) of
                    true -> xaire_trap("arity", "- expects at least 1 arg");
                    false -> case al_null(al_cdr(Vals)) of
                        true -> xaire_call_rt("rt_sub2", [0, al_car(Vals)], St);
                        false -> xaire_fold_rt_binop("rt_sub2", al_car(Vals), al_cdr(Vals), St)
                    end
                end;
                "*" -> case (Vals =:= nil orelse Vals =:= []) of
                    true -> {values, true, [1]};
                    false -> case al_null(al_cdr(Vals)) of
                        true -> xaire_call_rt("rt_mul2", [al_car(Vals), 1], St);
                        false -> xaire_fold_rt_binop("rt_mul2", al_car(Vals), al_cdr(Vals), St)
                    end
                end;
                "eq" -> xaire_req_arity(
                    2,
                    "eq",
                    Vals,
                    [xaire_ok_star_(
                        (da(xaire_deref_mem(al_nth(0, Vals), Dgen, Mem)))(db(xaire_deref_mem(al_nth(1, Vals), Dgen, Mem))),
                        [{values, true, [
                            case (al_truthy(xaire_tag_head_p(da, 'xaire-href')) andalso
                                al_truthy(xaire_tag_head_p(db, 'xaire-href'))) of
                                true -> case ((al_nth(1, da) == al_nth(1, db)) andalso (al_nth(2, da) == al_nth(2, db))) of
                                    true -> true;
                                    false -> nil
                                end;
                                false -> case (da =:= db) of
                                    true -> true;
                                    false -> nil
                                end
                            end
                        ]}]
                    )]
                );
                AlCase_1 when AlCase_1 =:= "car"; AlCase_1 =:= "cdr"; AlCase_1 =:= "caar"; AlCase_1 =:= "cadr"; AlCase_1 =:= "cdar"; AlCase_1 =:= "cddr" -> xaire_rt_accessor(("rt_b_" ++ Bname), Vals, Dgen, Mem);
                "list" -> {values, true, [xaire_wrap_arena(Vals, Astk)]};
                AlCase_2 when AlCase_2 =:= "not"; AlCase_2 =:= "null" -> xaire_req_arity(
                    1,
                    Bname,
                    Vals,
                    [xaire_ok_star_(
                        (dv(xaire_deref_mem(al_nth(0, Vals), Dgen, Mem)))(),
                        [{values, true, [
                            case (dv =:= nil orelse dv =:= []) of
                                true -> true;
                                false -> nil
                            end
                        ]}]
                    )]
                );
                AlCase_3 when AlCase_3 =:= "pairp"; AlCase_3 =:= "stringp"; AlCase_3 =:= "symbolp"; AlCase_3 =:= "vecp"; AlCase_3 =:= "mapp"; AlCase_3 =:= "f64p"; AlCase_3 =:= "slicep"; AlCase_3 =:= "functionp"; AlCase_3 =:= "pidp"; AlCase_3 =:= "futurep" -> xaire_req_arity(
                    1,
                    Bname,
                    Vals,
                    [begin
                        K = case Bname of
                            "functionp" -> "closure";
                            "stringp" -> "string";
                            "mapp" -> "map";
                            _ -> al_sub(Bname, 0, al_wrap((al_len(Bname) - 1)))
                        end,
                        xaire_ok_star_(
                            (res(xaire_val_is_kind_p(al_nth(0, Vals), K, Dgen, Mem)))(),
                            [{values, true, [
                                case al_truthy(res) of
                                    true -> true;
                                    false -> nil
                                end
                            ]}]
                        )
                    end]
                );
                AlCase_4 when AlCase_4 =:= "fx+"; AlCase_4 =:= "fx-"; AlCase_4 =:= "fx*"; AlCase_4 =:= "fx/"; AlCase_4 =:= "fxmod"; AlCase_4 =:= "fx<"; AlCase_4 =:= "fx>"; AlCase_4 =:= "fx<="; AlCase_4 =:= "fx>="; AlCase_4 =:= "fx="; AlCase_4 =:= "fxand"; AlCase_4 =:= "fxor"; AlCase_4 =:= "fxxor"; AlCase_4 =:= "fxshl"; AlCase_4 =:= "fxshr" -> xaire_rt_fx(Bname, Vals, Dgen);
                _ -> Rname = xaire_packed_builtin_label(Bname, 0, nil),
                Pspec = xaire_packed_rt_spec(Rname),
                case (not (Pspec =:= nil orelse Pspec =:= [])) of
                    true -> xaire_call_packed_rt(Rname, Pspec, Vals, St);
                    false ->
                        Bspec = xaire_byte_op(Bname),
                        case (Bspec =:= nil orelse Bspec =:= []) of
                            true -> {values, unknown, nil};
                            false -> xaire_call_byte_op(Bspec, Vals, St)
                        end
                end
            end
    end.

%% AIR SSA identifiers are strings. Symbol keys keep the result-count
%% tables separate from every identifier the parser can introduce.
% -spec xaire_save_result_count(xaae_env_map(), atom(), string(), any()) -> xaae_env_map().
xaire_save_result_count(Env, Kind, Name, Count) ->
    Counts = al_map_get_or(Env, Kind, #{}),
    al_put(Env, Kind, al_put(Counts, Name, Count)).

%% Looks up a recorded dynamic multi-value result count from an environment's symbol-keyed table.
% -spec xaire_read_result_count(xaae_env_map(), atom(), string()) -> any().
xaire_read_result_count(Env, Kind, Name) ->
    Counts = maps:get(Kind, Env, nil),
    case (Counts =:= nil orelse Counts =:= []) of
        true -> nil;
        false -> maps:get(Name, Counts, nil)
    end.

%% Records the actual returned MV count for multi-destination calls so downstream `catch-result-count` attrs preserve arity.
% -spec xaire_save_call_result_count(xaae_any_list(), xaae_any_list(), xaae_env_map()) -> xaae_env_map().
xaire_save_call_result_count(Dsts, Rvals, Env) ->
    case ((Dsts =:= nil orelse Dsts =:= []) orelse al_null(al_cdr(Dsts))) of
        true -> Env;
        false -> xaire_save_result_count(Env, 'xaire-call-results', al_nth(0, al_car(Dsts)), xaire_list_len(Rvals))
    end.

%% Returns engine state with its Thread Context slot map replaced, preserving all other fields.
% local
% -spec xaire_st_with_tc(xaae_state(), xaae_mem_map()) -> xaae_state().
xaire_st_with_tc(St, Ntc) ->
    al_vec([
        al_at(St, 0),
        al_at(St, 1),
        al_at(St, 2),
        al_at(St, 3),
        al_at(St, 4),
        al_at(St, 5),
        al_at(St, 6),
        al_at(St, 7),
        al_at(St, 8),
        al_at(St, 9),
        al_at(St, 10),
        al_at(St, 11),
        Ntc,
        al_at(St, 13),
        al_at(St, 14),
        al_at(St, 15),
        al_at(St, 16),
        al_at(St, 17),
        al_at(St, 18),
        al_at(St, 19),
        al_at(St, 20),
        al_at(St, 21)
    ]).

%% Scans a block's instruction vector for `l.clo.self` so `call.clo` distinguishes capture-loading lambdas from legacy arg-prepended ones.
% -spec xaire_insts_has_clo_self_p(xaae_any_vec(), integer(), integer()) -> boolean().
xaire_insts_has_clo_self_p(Insts, I, N) ->
    case (I >= N) of
        true -> nil;
        false -> case (al_nth(2, al_at(Insts, I)) =:= "l.clo.self") of
            true -> true;
            false -> xaire_insts_has_clo_self_p(Insts, al_wrap((I + 1)), N)
        end
    end.

%% Checks whether a parsed AIR function's entry block accesses its closure via `l.clo.self`.
% -spec xaire_fn_uses_clo_self_p(xaae_any_list()) -> boolean().
xaire_fn_uses_clo_self_p(Fn) ->
    Eblk = maps:get(al_nth(5, Fn), al_nth(4, Fn), nil),
    case (Eblk =:= nil orelse Eblk =:= []) of
        true -> nil;
        false ->
            Insts = al_nth(3, Eblk),
            xaire_insts_has_clo_self_p(Insts, 0, al_len(Insts))
    end.

%% Extracts the string error payload from a `(trap kind msg)` tuple for `xa-try`'s `#(err msg)` result.
% -spec xaire_trap_err_msg(xaae_any_list()) -> string().
xaire_trap_err_msg(TrapRes) ->
    M = al_nth(2, TrapRes),
    case is_list(M) of
        true -> M;
        false -> xaire_format_val(M)
    end.

%% Walks the call stack to locate the nearest enclosing `'try-frame` and its outer remainder.
% -spec xaire_find_try_frame(xaae_any_list()) -> any().
xaire_find_try_frame(Cstk) ->
    case (Cstk =:= nil orelse Cstk =:= []) of
        true -> {values, nil, nil};
        false -> case (al_car(al_car(Cstk)) =:= 'try-frame') of
            true -> {values, al_car(Cstk), al_cdr(Cstk)};
            false -> xaire_find_try_frame(al_cdr(Cstk))
        end
    end.

%% Restores saved caller state from a `'try-frame` while preserving live heap, TC, fuel, and cycle updates.
% -spec xaire_restore_try_st(xaae_any_list(), xaae_any_list(), xaae_arena_stack(), xaae_gen_set(), xaae_state()) -> xaae_state().
xaire_restore_try_st(Tf, OuterCstk, Nastk, Ndgen, St) ->
    al_vec([
        al_nth(1, Tf),
        al_nth(2, Tf),
        al_nth(3, Tf),
        al_nth(4, Tf),
        OuterCstk,
        al_nth(10, Tf),
        Nastk,
        xaire_st_ngen(St),
        Ndgen,
        xaire_st_agen(St),
        xaire_st_mem(St),
        xaire_st_hp(St),
        xaire_st_tc(St),
        xaire_st_fuel(St),
        xaire_st_cyc(St),
        xaire_st_data(St),
        xaire_st_fmap(St),
        xaire_st_chkf(St),
        xaire_st_nfid(St),
        al_nth(5, Tf),
        xaire_st_asize(St),
        al_nth(6, Tf)
    ]).

%% Unwinds arenas to a specific `'try-frame`'s saved depth and delivers `#(err msg)` to its continuation.
% -spec xaire_unwind_trap_frame(xaae_any_list(), xaae_any_list(), xaae_any_list(), xaae_state()) -> any().
xaire_unwind_trap_frame(TrapRes, Tf, OuterCstk, St) ->
    Ua = xaire_unwind_arenas_to(xaire_st_astk(St), al_nth(11, Tf), xaire_st_dgen(St)),
    Nastk = al_car(Ua),
    Ndgen = al_cdr(Ua),
    StOut = xaire_restore_try_st(Tf, OuterCstk, Nastk, Ndgen, St),
    ErrVec = xaire_wrap_arena(al_vec([err, xaire_trap_err_msg(TrapRes)]), Nastk),
    xaire_return_rvals([ErrVec], al_nth(7, Tf), al_nth(9, Tf), StOut).

%% Catches non-fuel `'trap` outcomes into the nearest enclosing `'try-frame`; passes through `'done`, `'fact-fail`, `"fuel"`, and uncaught traps.
% -spec xaire_unwind_trap(xaae_any_list(), xaae_state()) -> any().
xaire_unwind_trap(Res, St) ->
    case ((is_list(Res) andalso Res =/= []) andalso
        (al_car(Res) =:= trap) andalso
        (not (al_nth(1, Res) =:= "fuel"))) of
        true ->
            {values, Tf, OuterCstk} = xaire_find_try_frame(xaire_st_cstk(St)),
            case (Tf =:= nil orelse Tf =:= []) of
                true -> {values, nil, Res};
                false -> xaire_unwind_trap_frame(Res, Tf, OuterCstk, St)
            end;
        false -> {values, nil, Res}
    end.

%% Delivers runtime/builtin return values to the current call's destinations, or directly
%% to the caller frame (popping stale catches and unwinding `'try-frame` boundaries) on tail calls.
% -spec xaire_return_rvals(xaae_any_list(), xaae_any_list(), boolean(), xaae_state()) -> any().
xaire_return_rvals(Rvals, Dsts, IsTail, St) ->
    Fn = xaire_st_fn(St),
    Blk = xaire_st_blk(St),
    Pc = xaire_st_pc(St),
    Env = xaire_st_env(St),
    Dgen = xaire_st_dgen(St),
    Mem = xaire_st_mem(St),
    Chkf = xaire_st_chkf(St),
    case (not al_truthy(IsTail)) of
        true ->
            Ins = al_at(al_nth(3, Blk), Pc),
            Facts = al_nth(4, Ins),
            {values, Ok2, Nenv} = xaire_bind_dsts_loop(
                Dsts,
                xaire_fit_mv_vals(Rvals, xaire_list_len(Dsts), nil),
                xaire_save_call_result_count(Dsts, Rvals, Env),
                Facts,
                Chkf,
                Dgen,
                Mem,
                al_nth(1, Fn)
            ),
            case (Ok2 =:= nil orelse Ok2 =:= []) of
                true -> xaire_unwind_trap(Nenv, St);
                false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv)}
            end;
        false ->
            Cstk = xaire_st_cstk(St),
            case (Cstk =:= nil orelse Cstk =:= []) of
                true -> {values, nil, al_cons(done, xaire_reify_mem_list(Rvals, Mem, Dgen, nil))};
                false ->
                    Fr = al_car(Cstk),
                    Rgs = al_nth(8, Fr),
                    {values, Okrg, Rvals1} = xaire_apply_frame_rgs(Rgs, Rvals, Dgen, Mem),
                    case (al_car(Fr) =:= 'try-frame') of
                        true -> case (Okrg =:= nil orelse Okrg =:= []) of
                            true -> xaire_unwind_trap_frame(Rvals1, Fr, al_cdr(Cstk), St);
                            false ->
                                Ua = xaire_unwind_arenas_to(xaire_st_astk(St), al_nth(11, Fr), Dgen),
                                Nastk = al_car(Ua),
                                Ndgen = al_cdr(Ua),
                                StOut = xaire_restore_try_st(Fr, al_cdr(Cstk), Nastk, Ndgen, St),
                                V0 = case (is_list(Rvals1) andalso Rvals1 =/= []) of
                                    true -> al_car(Rvals1);
                                    false -> nil
                                end,
                                OkVec = xaire_wrap_arena(al_vec([ok, V0]), Nastk),
                                xaire_return_rvals([OkVec], al_nth(7, Fr), al_nth(9, Fr), StOut)
                        end;
                        false -> case (Okrg =:= nil orelse Okrg =:= []) of
                            true -> xaire_unwind_trap(Rvals1, St);
                            false -> case (al_car(Fr) =:= 'root-rg') of
                                true -> {values, nil, al_cons(done, xaire_reify_mem_list(Rvals1, Mem, Dgen, nil))};
                                false -> Rfn = al_nth(0, Fr),
                                Rblk = al_nth(1, Fr),
                                Rpc = al_nth(2, Fr),
                                Renv = al_nth(3, Fr),
                                Rdsts = al_nth(4, Fr),
                                Rfid = al_nth(5, Fr),
                                Rclo = al_nth(6, Fr),
                                Nkstk = xaire_drop_catches_for_frame(xaire_st_kstk(St), Rfid),
                                Rins = al_at(al_nth(3, Rblk), al_wrap((Rpc - 1))),
                                Rfacts = al_nth(4, Rins),
                                {values, Ok2_1, Nenv_1} = case (Rdsts =:= nil orelse Rdsts =:= []) of
                                    true -> {values, true, Renv};
                                    false ->
                                        xaire_bind_dsts_loop(
                                            Rdsts,
                                            case al_truthy(al_nth(7, Fr)) of
                                                true -> xaire_fit_mv_vals(Rvals1, xaire_list_len(Rdsts), nil);
                                                false -> Rvals1
                                            end,
                                            xaire_save_call_result_count(Rdsts, Rvals1, Renv),
                                            Rfacts,
                                            Chkf,
                                            Dgen,
                                            Mem,
                                            al_nth(1, Rfn)
                                        )
                                end,
                                case (Ok2_1 =:= nil orelse Ok2_1 =:= []) of
                                    true -> xaire_unwind_trap(Nenv_1, St);
                                    false ->
                                        {values, true, al_vec([
    Rfn,
    Rblk,
    Rpc,
    Nenv_1,
    al_cdr(Cstk),
    Nkstk,
    xaire_st_astk(St),
    xaire_st_ngen(St),
    Dgen,
    xaire_st_agen(St),
    Mem,
    xaire_st_hp(St),
    xaire_st_tc(St),
    (xaire_st_fuel(St) - 1),
    (xaire_st_cyc(St) + 1),
    xaire_st_data(St),
    xaire_st_fmap(St),
    Chkf,
    al_at(St, 18),
    Rfid,
    xaire_st_asize(St),
    Rclo
])}
                                end
                            end
                        end
                    end
            end
    end.

%% Updates a raw-f64-struct (hk=120) or raw-i64-struct (hk=152) heap href per rt_vec_set_raw: preserves raw storage
%% in a fresh virtual-heap copy for representable field writes (idx > 0), or materializes a boxed vector otherwise.
% -spec xaire_raw_struct_set(any(), integer(), any(), any(), string(), xaae_state()) -> any().
xaire_raw_struct_set(Addr, Hk, IdxV, RepV, Opname, St) ->
    Mem = xaire_st_mem(St),
    Dgen = xaire_st_dgen(St),
    Astk = xaire_st_astk(St),
    Totb = xaire_href_totb(Addr, Mem),
    Nfields = al_div((Totb - 8), 8),
    case (Totb < 16) of
        true -> {values, nil, [trap, "type", (Opname ++ " expects vec or struct")], St};
        false ->
            {values, Oki, Idx} = xaire_resolve_idx(IdxV, Nfields, Opname),
            case (Oki =:= nil orelse Oki =:= []) of
                true -> {values, nil, Idx, St};
                false ->
                    {values, Okv, Drep} = xaire_deref_mem(RepV, Dgen, Mem),
                    case (Okv =:= nil orelse Okv =:= []) of
                        true -> {values, nil, Drep, St};
                        false ->
                            IsF64 = (Hk == 120),
                            RawOk = case (Idx > 0) of
                                true ->
                                    case al_truthy(IsF64) of
                                        true -> is_float(Drep);
                                        false ->
                                            (is_number(Drep) andalso
                                                (not is_float(Drep)) andalso
                                                (Drep >= xaire_i64_min()) andalso
                                                (Drep =< xaire_i64_max()))
                                    end;
                                false -> nil
                            end,
                            case al_truthy(RawOk) of
                                true ->
                                    Base = xaire_st_hp(St),
                                    Nhp = (Base + Totb),
                                    M1 = xaire_memcpy_words_loop(Mem, Base, Addr, 0, Totb),
                                    M2 = xaire_mem_store(
                                        M1,
                                        ((Base + 8) + (Idx * 8)),
                                        case al_truthy(IsF64) of
                                            true -> "f64";
                                            false -> "i64"
                                        end,
                                        case al_truthy(IsF64) of
                                            true -> xaire_mk_f64(Drep);
                                            false -> xaire_mk_i64(Drep)
                                        end
                                    ),
                                    Agen0 = xaire_st_agen(St),
                                    Agen1 = case (Astk =:= nil orelse Astk =:= []) of
                                        true -> Agen0;
                                        false -> xaire_record_alloc_gen(Agen0, Base, 0, Totb, al_car(al_car(Astk)))
                                    end,
                                    Asize1 = al_put(xaire_st_asize(St), Base, Totb),
                                    St1 = xaire_st_with_mem(St, xaire_st_pc(St), xaire_st_env(St), Agen1, M2, Nhp, xaire_st_tc(St), 0, Asize1),
                                    {values, true, xaire_mk_href(Base, 5), St1};
                                false ->
                                    TagV = xaire_mem_load(Mem, (Addr + 8), "val"),
                                    Fs = al_cons(TagV, xaire_href_raw_struct_fields(Mem, Addr, 16, Totb, IsF64, nil)),
                                    Nv = xaire_list_to_vec(xaire_list_set(Fs, Idx, RepV)),
                                    {values, true, xaire_wrap_arena(Nv, Astk), St}
                            end
                    end
            end
    end.

%% Executes rt_b_vec_set / rt_fbip_vec_set / rt_b_put with virtual-heap state updates for raw-struct hrefs,
%% delegating all other receivers to xaire-call-rt.
% !caps: !try
% -spec xaire_exec_vec_set_or_put(string(), xaae_any_list(), xaae_any_list(), boolean(), xaae_state()) -> any().
xaire_exec_vec_set_or_put(Rname, Vals, Dsts, IsTail, St) ->
    case (xaire_list_len(Vals) == 3) of
        true ->
            {values, Okd, Dv} = xaire_deref_live_href(al_nth(0, Vals), xaire_st_dgen(St), xaire_st_agen(St)),
            case (Okd =:= nil orelse Okd =:= []) of
                true -> {values, nil, Dv};
                false -> case (al_truthy(xaire_tag_head_p(Dv, 'xaire-href')) andalso
                    (al_nth(2, Dv) == 5) andalso
                    (not al_null(xaire_st_mem(St)))) of
                    true -> Addr = al_nth(1, Dv),
                    Hk = xaire_href_hdr_kind(Addr, xaire_st_mem(St)),
                    case ((Hk =:= 120) orelse (Hk =:= 152)) of
                        true ->
                            {values, Oks, Res, St1} = xaire_raw_struct_set(Addr, Hk, al_nth(1, Vals), al_nth(2, Vals), Rname, St),
                            case (Oks =:= nil orelse Oks =:= []) of
                                true -> {values, nil, Res};
                                false -> xaire_return_rvals([Res], Dsts, IsTail, St1)
                            end;
                        false ->
                            {values, Okr, Rvals} = xaire_call_rt(Rname, Vals, St),
                            case (Okr =:= nil orelse Okr =:= []) of
                                true -> {values, nil, Rvals};
                                false -> xaire_return_rvals(Rvals, Dsts, IsTail, St)
                            end
                    end;
                    false -> {values, Okr_1, Rvals_1} = xaire_call_rt(Rname, Vals, St),
                    case (Okr_1 =:= nil orelse Okr_1 =:= []) of
                        true -> {values, nil, Rvals_1};
                        false -> xaire_return_rvals(Rvals_1, Dsts, IsTail, St)
                    end
                end
            end;
        false ->
            {values, Okr_2, Rvals_2} = xaire_call_rt(Rname, Vals, St),
            case (Okr_2 =:= nil orelse Okr_2 =:= []) of
                true -> {values, nil, Rvals_2};
                false -> xaire_return_rvals(Rvals_2, Dsts, IsTail, St)
            end
    end.

%% Executes `rt_b_write_stdout` / `__xa_b_write-stdout`, emitting raw bytes to stdout (or capturing into TC slot -3 in self-tests) and returning `t`.
% !caps: !io
% -spec xaire_exec_write_stdout(xaae_any_list(), xaae_any_list(), boolean(), xaae_state()) -> any().
xaire_exec_write_stdout(Vals, Dsts, IsTail, St) ->
    case (not (xaire_list_len(Vals) == 1)) of
        true -> {values, nil, [trap, "arity", "rt_b_write_stdout expects 1 arg"]};
        false ->
            {values, Okd, Dv} = xaire_deref(al_nth(0, Vals), xaire_st_dgen(St)),
            case (Okd =:= nil orelse Okd =:= []) of
                true -> {values, nil, Dv};
                false -> case (not is_list(Dv)) of
                    true -> {values, nil, [trap, "type", "rt_b_write_stdout expects string"]};
                    false -> Tc = xaire_st_tc(St),
                    Cap = maps:get(-3, Tc, nil),
                    St1 = case ((is_list(Cap) andalso Cap =/= []) andalso (al_car(Cap) =:= capture)) of
                        true -> xaire_st_with_tc(St, al_put(Tc, -3, [capture | al_cons(Dv, al_cdr(Cap))]));
                        false ->
                            write_stdout(Dv),
                            St
                    end,
                    {values, Okr, Res} = xaire_return_rvals([true], Dsts, IsTail, St1),
                    case (not (Okr =:= nil orelse Okr =:= [])) of
                        true -> {values, true, Res};
                        false -> {values, nil, ['xaire-halt', Res, xaire_st_tc(St1)]}
                    end
                end
            end
    end.

%% Executes `rt_b_xa_try` / `__xa_b_xa-try`: validates closure before installing a `'try-frame` catch barrier and invokes the 0-arg thunk.
% !caps: (!io !try)
% -spec xaire_exec_xa_try(xaae_any_list(), xaae_any_list(), boolean(), xaae_state()) -> any().
xaire_exec_xa_try(Vals, Dsts, IsTail, St) ->
    case (not (xaire_list_len(Vals) == 1)) of
        true -> {values, nil, [trap, "arity", "rt_b_xa_try expects 1 arg"]};
        false ->
            CloV = al_nth(0, Vals),
            {values, Ok, Dc} = xaire_deref(CloV, xaire_st_dgen(St)),
            case (Ok =:= nil orelse Ok =:= []) of
                true -> {values, nil, Dc};
                false -> case (not al_truthy(xaire_tag_head_p(Dc, 'xaire-clo'))) of
                    true -> {values, nil, [trap, "type", "xa-try expects a 0-arg function"]};
                    false -> Nfid = xaire_st_nfid(St),
                    TryFid = Nfid,
                    Astk = xaire_st_astk(St),
                    Tf = [
                        'try-frame',
                        xaire_st_fn(St),
                        xaire_st_blk(St),
                        xaire_st_pc(St),
                        xaire_st_env(St),
                        xaire_st_cfid(St),
                        xaire_st_cur_clo(St),
                        Dsts,
                        nil,
                        IsTail,
                        xaire_st_kstk(St),
                        xaire_list_len(Astk)
                    ],
                    StTry = al_vec([
                        xaire_st_fn(St),
                        xaire_st_blk(St),
                        xaire_st_pc(St),
                        xaire_st_env(St),
                        al_cons(Tf, xaire_st_cstk(St)),
                        nil,
                        Astk,
                        xaire_st_ngen(St),
                        xaire_st_dgen(St),
                        xaire_st_agen(St),
                        xaire_st_mem(St),
                        xaire_st_hp(St),
                        xaire_st_tc(St),
                        xaire_st_fuel(St),
                        xaire_st_cyc(St),
                        xaire_st_data(St),
                        xaire_st_fmap(St),
                        xaire_st_chkf(St),
                        (Nfid + 1),
                        TryFid,
                        xaire_st_asize(St),
                        xaire_st_cur_clo(St)
                    ]),
                    {values, Okc, Res} = xaire_exec_clo_call(CloV, nil, nil, true, StTry),
                    case (not (Okc =:= nil orelse Okc =:= [])) of
                        true -> {values, true, Res};
                        false -> xaire_unwind_trap(Res, StTry)
                    end
                end
            end
    end.

%% Evaluates `rt_b_force` by invoking the future's wrapped closure thunk in either tail or non-tail position.
% !caps: (!io !try)
% -spec xaire_exec_force(xaae_any_list(), xaae_any_list(), boolean(), xaae_state()) -> any().
xaire_exec_force(Vals, Dsts, IsTail, St) ->
    case (not (xaire_list_len(Vals) == 1)) of
        true -> {values, nil, [trap, "arity", "rt_b_force expects 1 arg"]};
        false ->
            {values, Okd, Dv} = xaire_deref(al_nth(0, Vals), xaire_st_dgen(St)),
            case (Okd =:= nil orelse Okd =:= []) of
                true -> {values, nil, Dv};
                false -> case (not al_truthy(xaire_tag_head_p(Dv, 'xaire-fut'))) of
                    true -> {values, nil, [trap, "type", ("rt_b_force: expected future, got " ++ xaire_format_val(al_nth(0, Vals)))]};
                    false -> Cstk0 = xaire_st_cstk(St),
                    Fid0 = case al_truthy(IsTail) of
                        true -> xaire_st_cfid(St);
                        false -> xaire_st_nfid(St)
                    end,
                    {values, Okc, Nst} = xaire_exec_clo_call(al_nth(1, Dv), nil, Dsts, IsTail, St),
                    case (Okc =:= nil orelse Okc =:= []) of
                        true -> {values, Okc, Nst};
                        false -> case al_truthy(IsTail) of
                            true -> {values, true, xaire_push_task_rec(
    Nst,
    case (is_list(Cstk0) andalso Cstk0 =/= []) of
        true -> al_car(Cstk0);
        false -> nil
    end,
    Fid0
)};
                            false -> case (al_pairp(xaire_st_cstk(Nst)) andalso
                                (not (xaire_st_cstk(Nst) =:= Cstk0)) andalso
                                (al_cdr(xaire_st_cstk(Nst)) =:= Cstk0)) of
                                true -> {values, true, xaire_push_task_rec(Nst, al_car(xaire_st_cstk(Nst)), Fid0)};
                                false -> {values, true, Nst}
                            end
                        end
                    end
                end
            end
    end.

%% True when frame record fr is still on the call stack (compared by identity), i.e. the task returning through it
%% has not returned or unwound yet; a nil record (a tail-forced task of the entry frame) stays live.
% -spec xaire_frame_live_p(any(), xaae_any_list()) -> boolean().
xaire_frame_live_p(Fr, Cstk) ->
    case (Fr =:= nil orelse Fr =:= []) of
        true -> true;
        false -> case (Cstk =:= nil orelse Cstk =:= []) of
            true -> nil;
            false -> case (al_car(Cstk) =:= Fr) of
                true -> true;
                false -> xaire_frame_live_p(Fr, al_cdr(Cstk))
            end
        end
    end.

%% Drops task records (innermost first) whose task already returned or unwound.
% -spec xaire_live_task_recs(xaae_any_list(), xaae_any_list()) -> xaae_any_list().
xaire_live_task_recs(Recs, Cstk) ->
    case (Recs =:= nil orelse Recs =:= []) of
        true -> nil;
        false -> case al_truthy(xaire_frame_live_p(al_car(al_car(Recs)), Cstk)) of
            true -> Recs;
            false -> xaire_live_task_recs(al_cdr(Recs), Cstk)
        end
    end.

%% Records a forced future body as a task in TC slot -4: (return-frame . first-frame-id), so arenas it opens get the
%% compiled runtime's fresh per-task with-arena budget (xaire-task-arena-depth).
% -spec xaire_push_task_rec(xaae_state(), any(), integer()) -> xaae_state().
xaire_push_task_rec(St, Fr, Fid) ->
    Tc = xaire_st_tc(St),
    Live = xaire_live_task_recs(al_map_get_or(Tc, -4, nil), xaire_st_cstk(St)),
    xaire_st_with_tc(St, al_put(Tc, -4, al_cons(al_cons(Fr, Fid), Live))).

%% Counts arena entries opened by frames with id >= fid (the frames of the innermost live task).
% -spec xaire_count_arenas_from(xaae_arena_stack(), integer(), integer()) -> integer().
xaire_count_arenas_from(Astk, Fid, Acc) ->
    case (Astk =:= nil orelse Astk =:= []) of
        true -> Acc;
        false -> case (al_cdr(al_car(Astk)) >= Fid) of
            true -> xaire_count_arenas_from(al_cdr(Astk), Fid, al_wrap((Acc + 1)));
            false -> xaire_count_arenas_from(al_cdr(Astk), Fid, Acc)
        end
    end.

%% Depth that counts toward the 64-level with-arena limit: all open arenas, or inside a forced future body only the
%% ones opened since that task began (the compiled runtime gives every task a fresh budget).
% -spec xaire_task_arena_depth(xaae_arena_stack(), xaae_any_list(), xaae_mem_map()) -> integer().
xaire_task_arena_depth(Astk, Cstk, Tc) ->
    N = xaire_list_len(Astk),
    case (N < 64) of
        true -> N;
        false ->
            Recs = xaire_live_task_recs(al_map_get_or(Tc, -4, nil), Cstk),
            case (Recs =:= nil orelse Recs =:= []) of
                true -> N;
                false -> xaire_count_arenas_from(Astk, al_cdr(al_car(Recs)), 0)
            end
    end.

%% Dispatches closure calls to AIR module functions (matching explicit, captured, or self-passing
%% arity) or to `__xa_b_*` builtin routines.
% !caps: (!io !try)
% -spec xaire_exec_clo_call(any(), xaae_any_list(), xaae_any_list(), boolean(), xaae_state()) -> any().
xaire_exec_clo_call(CloV, CallArgs, Dsts, IsTail, St) ->
    {values, Ok, Dc} = xaire_deref(CloV, xaire_st_dgen(St)),
    case (Ok =:= nil orelse Ok =:= []) of
        true -> {values, nil, Dc};
        false -> case (not al_truthy(xaire_tag_head_p(Dc, 'xaire-clo'))) of
            true -> {values, nil, [trap, "type", ("call.clo: expected closure, got " ++ xaire_format_val(CloV))]};
            false -> Cname = al_nth(1, Dc),
            Caps = al_nth(2, Dc),
            IsBclo = (al_pairp(al_cdr(al_cdr(al_cdr(Dc)))) andalso (al_nth(3, Dc) =:= builtin)),
            Callee = case al_truthy(IsBclo) of
                true -> nil;
                false -> maps:get(Cname, xaire_st_fmap(St), nil)
            end,
            case (not (Callee =:= nil orelse Callee =:= [])) of
                true ->
                    Nparams = xaire_list_len(al_nth(2, Callee)),
                    Ncaps = xaire_list_len(Caps),
                    Nargs = xaire_list_len(CallArgs),
                    case (Nparams == Nargs) of
                        true -> xaire_exec_call_clo(Callee, CallArgs, CloV, Dsts, IsTail, St);
                        false -> case ((Ncaps > 0) andalso
                            (not al_truthy(xaire_fn_uses_clo_self_p(Callee))) andalso
                            (Nparams == (Ncaps + Nargs))) of
                            true -> xaire_exec_call_clo(Callee, xaire_append(Caps, CallArgs), CloV, Dsts, IsTail, St);
                            false -> case ((Ncaps > 0) andalso
                                (not al_truthy(xaire_fn_uses_clo_self_p(Callee))) andalso
                                (Nparams == (1 + Nargs))) of
                                true -> xaire_exec_call_clo(Callee, al_cons(Dc, CallArgs), CloV, Dsts, IsTail, St);
                                false -> {values, nil, [trap, "arity", ("call.clo arity mismatch to " ++ Cname)]}
                            end
                        end
                    end;
                false ->
                    Bargs = xaire_append(Caps, CallArgs),
                    case (Cname =:= "write-stdout") of
                        true -> xaire_exec_write_stdout(Bargs, Dsts, IsTail, St);
                        false -> case (Cname =:= "xa-try") of
                            true -> xaire_exec_xa_try(Bargs, Dsts, IsTail, St);
                            false -> case (Cname =:= "force") of
                                true -> xaire_exec_force(Bargs, Dsts, IsTail, St);
                                false -> case (Cname =:= "vec-set") of
                                    true -> xaire_exec_vec_set_or_put("rt_b_vec_set", Bargs, Dsts, IsTail, St);
                                    false -> case (Cname =:= "put") of
                                        true -> xaire_exec_vec_set_or_put("rt_b_put", Bargs, Dsts, IsTail, St);
                                        false -> case (Cname =:= "funcall") of
                                            true -> case (Bargs =:= nil orelse Bargs =:= []) of
                                                true -> {values, nil, [trap, "arity", "rt_b_funcall expects closure"]};
                                                false -> xaire_exec_clo_call(al_car(Bargs), al_cdr(Bargs), Dsts, IsTail, St)
                                            end;
                                            false -> case (Cname =:= "apply") of
                                                true -> case ((Bargs =:= nil orelse Bargs =:= []) orelse al_null(al_cdr(Bargs))) of
                                                    true -> {values, nil, [trap, "arity", "rt_b_apply expects closure and args"]};
                                                    false ->
                                                        {values, Oka, Args} = xaire_flatten_apply_args(al_cdr(Bargs), xaire_st_dgen(St), xaire_st_mem(St), nil),
                                                        case al_truthy(Oka) of
                                                            true -> xaire_exec_clo_call(al_car(Bargs), Args, Dsts, IsTail, St);
                                                            false -> {values, nil, Args}
                                                        end
                                                end;
                                                false -> {values, Okb, Rvals} = xaire_call_builtin_vals(Cname, Bargs, St),
                                                case (Okb =:= unknown) of
                                                    true -> {values, nil, [trap, "user", ("call.clo: unknown closure target " ++ Cname)]};
                                                    false -> case (Okb =:= nil orelse Okb =:= []) of
                                                        true -> {values, nil, Rvals};
                                                        false -> xaire_return_rvals(Rvals, Dsts, IsTail, St)
                                                    end
                                                end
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

%% Dereferences and flattens the trailing proper-list argument of `rt_b_apply` into individual call arguments.
% -spec xaire_flatten_apply_tail(any(), xaae_gen_set(), xaae_mem_map(), xaae_any_list()) -> any().
xaire_flatten_apply_tail(Xs, Dgen, Mem, Acc) ->
    {values, Ok, Dv} = xaire_deref_mem(Xs, Dgen, Mem),
    case (Ok =:= nil orelse Ok =:= []) of
        true -> {values, nil, Dv};
        false -> case (Dv =:= nil orelse Dv =:= []) of
            true -> {values, true, lists:reverse(Acc)};
            false -> case ((is_list(Dv) andalso Dv =/= []) andalso
                (not al_truthy(xaire_raw_p(Dv))) andalso
                (not al_truthy(xaire_special_val_p(Dv)))) of
                true -> {values, Ok1, El} = xaire_deref(al_car(Dv), Dgen),
                case (Ok1 =:= nil orelse Ok1 =:= []) of
                    true -> {values, nil, El};
                    false -> xaire_flatten_apply_tail(al_cdr(Dv), Dgen, Mem, al_cons(El, Acc))
                end;
                false -> {values, nil, [trap, "type", "rt_b_apply expects proper list"]}
            end
        end
    end.

%% Collects leading positional arguments and appends the flattened final list argument for `rt_b_apply`.
% -spec xaire_flatten_apply_args(xaae_any_list(), xaae_gen_set(), xaae_mem_map(), xaae_any_list()) -> any().
xaire_flatten_apply_args(Args, Dgen, Mem, Acc) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> {values, nil, [trap, "arity", "rt_b_apply expects closure and list"]};
        false -> case al_null(al_cdr(Args)) of
            true -> xaire_flatten_apply_tail(al_car(Args), Dgen, Mem, Acc);
            false -> xaire_flatten_apply_args(al_cdr(Args), Dgen, Mem, al_cons(al_car(Args), Acc))
        end
    end.

%% Main instruction dispatcher executing one AIR-H or AIR-L non-terminator instruction and returning updated state or a trap.
% local
% !caps: (!io !try)
% -spec xaire_exec_inst(xaae_any_list(), xaae_state()) -> any().
xaire_exec_inst(Inst, St) ->
    Dsts = al_nth(1, Inst),
    Op = al_nth(2, Inst),
    Args = al_nth(3, Inst),
    Facts = al_nth(4, Inst),
    Fn = xaire_st_fn(St),
    Blk = xaire_st_blk(St),
    Pc = xaire_st_pc(St),
    Env = xaire_st_env(St),
    Vt = al_nth(6, Fn),
    Astk = xaire_st_astk(St),
    Ngen = xaire_st_ngen(St),
    Dgen = xaire_st_dgen(St),
    Mem = xaire_st_mem(St),
    Chkf = xaire_st_chkf(St),
    Mdata = xaire_st_data(St),
    Fmap = xaire_st_fmap(St),
    case al_car(Inst) of
        'h.const' -> case (Args =:= nil orelse Args =:= []) of
            true -> {values, nil, [trap, "arity", "h.const expects 1 arg"]};
            false ->
                Op0 = al_nth(0, Args),
                T0 = al_car(Op0),
                case (T0 =:= 'imm-i') of
                    true -> {values, Ok2, Nenv} = xaire_bind_dsts_loop(Dsts, [al_nth(1, Op0)], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                    case (Ok2 =:= nil orelse Ok2 =:= []) of
                        true -> {values, nil, Nenv};
                        false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv)}
                    end;
                    false -> case (T0 =:= 'imm-f') of
                        true -> {values, Ok2_1, Nenv_1} = xaire_bind_dsts_loop(Dsts, [al_nth(1, Op0)], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                        case (Ok2_1 =:= nil orelse Ok2_1 =:= []) of
                            true -> {values, nil, Nenv_1};
                            false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_1)}
                        end;
                        false -> {values, Ok, Vals} = xaire_eval_ops(Args, Env, Mdata, Vt),
                        case (Ok =:= nil orelse Ok =:= []) of
                            true -> {values, nil, Vals};
                            false ->
                                {values, Ok2_2, Nenv_2} = xaire_bind_dsts_loop(Dsts, Vals, Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                                case (Ok2_2 =:= nil orelse Ok2_2 =:= []) of
                                    true -> {values, nil, Nenv_2};
                                    false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_2)}
                                end
                        end
                    end
                end
        end;
        'h.null?' -> case (xaire_list_len(Args) < 1) of
            true -> {values, nil, [trap, "arity", "h.null? expects 1 arg"]};
            false ->
                {values, Ok_1, Vals_1} = xaire_eval_ops(Args, Env, Mdata, Vt),
                case (Ok_1 =:= nil orelse Ok_1 =:= []) of
                    true -> {values, nil, Vals_1};
                    false ->
                        {values, Okd, Dv} = xaire_deref_mem(al_nth(0, Vals_1), Dgen, Mem),
                        case (Okd =:= nil orelse Okd =:= []) of
                            true -> {values, nil, Dv};
                            false ->
                                {values, Ok2_3, Nenv_3} = xaire_bind_dsts_loop(
                                    Dsts,
                                    [xaire_mk_b1((Dv =:= nil orelse Dv =:= []))],
                                    Env,
                                    Facts,
                                    Chkf,
                                    Dgen,
                                    Mem,
                                    al_nth(1, Fn)
                                ),
                                case (Ok2_3 =:= nil orelse Ok2_3 =:= []) of
                                    true -> {values, nil, Nenv_3};
                                    false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_3)}
                                end
                        end
                end
        end;
        'h.is' -> case ((xaire_list_len(Args) < 2) orelse (not (al_car(al_nth(0, Args)) =:= 'imm-kind'))) of
            true -> {values, nil, [trap, "arity", "h.is expects kind and val"]};
            false ->
                Kname = al_nth(1, al_nth(0, Args)),
                {values, Ok_2, Vals_2} = xaire_eval_ops(al_cdr(Args), Env, Mdata, Vt),
                case (Ok_2 =:= nil orelse Ok_2 =:= []) of
                    true -> {values, nil, Vals_2};
                    false ->
                        {values, Okk, Res} = xaire_val_is_kind_p(al_nth(0, Vals_2), Kname, Dgen, Mem),
                        case (Okk =:= nil orelse Okk =:= []) of
                            true -> {values, nil, Res};
                            false ->
                                {values, Ok2_4, Nenv_4} = xaire_bind_dsts_loop(Dsts, [xaire_mk_b1(Res)], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                                case (Ok2_4 =:= nil orelse Ok2_4 =:= []) of
                                    true -> {values, nil, Nenv_4};
                                    false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_4)}
                                end
                        end
                end
        end;
        'h.check' -> case ((xaire_list_len(Args) < 2) orelse (not (al_car(al_nth(0, Args)) =:= 'imm-kind'))) of
            true -> {values, nil, [trap, "arity", "h.check expects kind and val"]};
            false ->
                Kname_1 = al_nth(1, al_nth(0, Args)),
                {values, Ok_3, Vals_3} = xaire_eval_ops(al_cdr(Args), Env, Mdata, Vt),
                case (Ok_3 =:= nil orelse Ok_3 =:= []) of
                    true -> {values, nil, Vals_3};
                    false ->
                        {values, Okk_1, Res_1} = xaire_val_is_kind_p(al_nth(0, Vals_3), Kname_1, Dgen, Mem),
                        case (Okk_1 =:= nil orelse Okk_1 =:= []) of
                            true -> {values, nil, Res_1};
                            false -> case (Res_1 =:= nil orelse Res_1 =:= []) of
                                true -> {values, nil, [trap, "type", ("h.check failed: expected " ++ Kname_1)]};
                                false -> {values, Ok2_5, Nenv_5} = xaire_bind_dsts_loop(Dsts, Vals_3, Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                                case (Ok2_5 =:= nil orelse Ok2_5 =:= []) of
                                    true -> {values, nil, Nenv_5};
                                    false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_5)}
                                end
                            end
                        end
                end
        end;
        'h.refine' -> case ((xaire_list_len(Args) < 2) orelse (not (al_car(al_nth(1, Args)) =:= 'imm-fact'))) of
            true -> {values, nil, [trap, "arity", "h.refine expects val and fact"]};
            false ->
                Rfact = al_nth(1, al_nth(1, Args)),
                {values, Ok_4, Val0} = xaire_eval_op(al_nth(0, Args), Env, Mdata, Vt),
                case (Ok_4 =:= nil orelse Ok_4 =:= []) of
                    true -> {values, nil, Val0};
                    false ->
                        {values, Okc, Err} = case al_truthy(Chkf) of
                            true -> xaire_check_fact(Val0, Rfact, Env, Dgen, Mem, (al_nth(1, Fn) ++ " h.refine"));
                            false -> {values, true, nil}
                        end,
                        case (Okc =:= nil orelse Okc =:= []) of
                            true -> {values, nil, Err};
                            false ->
                                {values, Ok2_6, Nenv_6} = xaire_bind_dsts_loop(Dsts, [Val0], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                                case (Ok2_6 =:= nil orelse Ok2_6 =:= []) of
                                    true -> {values, nil, Nenv_6};
                                    false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_6)}
                                end
                        end
                end
        end;
        AlCase_1 when AlCase_1 =:= 'h.add'; AlCase_1 =:= 'h.sub'; AlCase_1 =:= 'h.mul'; AlCase_1 =:= 'h.div'; AlCase_1 =:= 'h.mod' -> case (xaire_list_len(Args) < 2) of
            true -> {values, nil, [trap, "arity", (Op ++ " expects 2 args")]};
            false ->
                {values, Ok_5, Vals_4} = xaire_eval_ops(Args, Env, Mdata, Vt),
                case (Ok_5 =:= nil orelse Ok_5 =:= []) of
                    true -> {values, nil, Vals_4};
                    false ->
                        {values, Ok1, Dv0} = xaire_deref_mem(al_nth(0, Vals_4), Dgen, Mem),
                        case (Ok1 =:= nil orelse Ok1 =:= []) of
                            true -> {values, nil, Dv0};
                            false ->
                                {values, Ok2_7, Dv1} = xaire_deref_mem(al_nth(1, Vals_4), Dgen, Mem),
                                case (Ok2_7 =:= nil orelse Ok2_7 =:= []) of
                                    true -> {values, nil, Dv1};
                                    false ->
                                        {values, Ok3, Res_2} = xaire_eval_h_num_op(Op, Dv0, Dv1, Astk),
                                        case (Ok3 =:= nil orelse Ok3 =:= []) of
                                            true -> {values, nil, Res_2};
                                            false ->
                                                {values, Ok4, Nenv_7} = xaire_bind_dsts_loop(Dsts, [Res_2], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                                                case (Ok4 =:= nil orelse Ok4 =:= []) of
                                                    true -> {values, nil, Nenv_7};
                                                    false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_7)}
                                                end
                                        end
                                end
                        end
                end
        end;
        AlCase_2 when AlCase_2 =:= 'h.fx.add'; AlCase_2 =:= 'h.fx.sub'; AlCase_2 =:= 'h.fx.mul'; AlCase_2 =:= 'h.fx.div'; AlCase_2 =:= 'h.fx.mod'; AlCase_2 =:= 'h.fx.and'; AlCase_2 =:= 'h.fx.or'; AlCase_2 =:= 'h.fx.xor'; AlCase_2 =:= 'h.fx.shl'; AlCase_2 =:= 'h.fx.shr' -> case (xaire_list_len(Args) < 2) of
            true -> {values, nil, [trap, "arity", (Op ++ " expects 2 args")]};
            false ->
                {values, Ok_6, Vals_5} = xaire_eval_ops(Args, Env, Mdata, Vt),
                case (Ok_6 =:= nil orelse Ok_6 =:= []) of
                    true -> {values, nil, Vals_5};
                    false ->
                        {values, Okd_1, Dvals} = xaire_deref_list(Vals_5, Dgen, nil),
                        case (Okd_1 =:= nil orelse Okd_1 =:= []) of
                            true -> {values, nil, Dvals};
                            false ->
                                {values, Ok3_1, Res_3} = xaire_eval_h_fx_op(Op, al_nth(0, Dvals), al_nth(1, Dvals)),
                                case (Ok3_1 =:= nil orelse Ok3_1 =:= []) of
                                    true -> {values, nil, Res_3};
                                    false ->
                                        {values, Ok4_1, Nenv_8} = xaire_bind_dsts_loop(Dsts, [Res_3], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                                        case (Ok4_1 =:= nil orelse Ok4_1 =:= []) of
                                            true -> {values, nil, Nenv_8};
                                            false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_8)}
                                        end
                                end
                        end
                end
        end;
        AlCase_3 when AlCase_3 =:= 'h.lt'; AlCase_3 =:= 'h.le'; AlCase_3 =:= 'h.gt'; AlCase_3 =:= 'h.ge'; AlCase_3 =:= 'h.num.eq'; AlCase_3 =:= 'h.fx.eq'; AlCase_3 =:= 'h.fx.lt'; AlCase_3 =:= 'h.fx.le'; AlCase_3 =:= 'h.fx.gt'; AlCase_3 =:= 'h.fx.ge'; AlCase_3 =:= 'h.eq'; AlCase_3 =:= 'h.ne'; AlCase_3 =:= 'h.equal' -> case (xaire_list_len(Args) < 2) of
            true -> {values, nil, [trap, "arity", (Op ++ " expects 2 args")]};
            false ->
                {values, Ok_7, Vals_6} = xaire_eval_ops(Args, Env, Mdata, Vt),
                case (Ok_7 =:= nil orelse Ok_7 =:= []) of
                    true -> {values, nil, Vals_6};
                    false ->
                        {values, Okd_2, Dvals_1} = xaire_deref_list(Vals_6, Dgen, nil),
                        case (Okd_2 =:= nil orelse Okd_2 =:= []) of
                            true -> {values, nil, Dvals_1};
                            false ->
                                {values, Ok3_2, Res_4} = xaire_eval_h_cmp(Op, al_nth(0, Dvals_1), al_nth(1, Dvals_1), Dgen, Mem),
                                case (Ok3_2 =:= nil orelse Ok3_2 =:= []) of
                                    true -> {values, nil, Res_4};
                                    false ->
                                        {values, Ok4_2, Nenv_9} = xaire_bind_dsts_loop(Dsts, [Res_4], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                                        case (Ok4_2 =:= nil orelse Ok4_2 =:= []) of
                                            true -> {values, nil, Nenv_9};
                                            false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_9)}
                                        end
                                end
                        end
                end
        end;
        'h.f64.box' -> case (xaire_list_len(Args) < 1) of
            true -> {values, nil, [trap, "arity", "h.f64.box expects 1 arg"]};
            false ->
                {values, Ok_8, Vals_7} = xaire_eval_ops(Args, Env, Mdata, Vt),
                case (Ok_8 =:= nil orelse Ok_8 =:= []) of
                    true -> {values, nil, Vals_7};
                    false ->
                        Fv = xaire_unwrap_f64(al_nth(0, Vals_7)),
                        case (not is_float(Fv)) of
                            true -> {values, nil, [trap, "type", "h.f64.box expects f64"]};
                            false ->
                                Res_5 = xaire_wrap_arena(Fv, Astk),
                                {values, Ok2_8, Nenv_10} = xaire_bind_dsts_loop(Dsts, [Res_5], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                                case (Ok2_8 =:= nil orelse Ok2_8 =:= []) of
                                    true -> {values, nil, Nenv_10};
                                    false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_10)}
                                end
                        end
                end
        end;
        'h.f64.unbox' -> case (xaire_list_len(Args) < 1) of
            true -> {values, nil, [trap, "arity", "h.f64.unbox expects 1 arg"]};
            false ->
                {values, Ok_9, Vals_8} = xaire_eval_ops(Args, Env, Mdata, Vt),
                case (Ok_9 =:= nil orelse Ok_9 =:= []) of
                    true -> {values, nil, Vals_8};
                    false ->
                        {values, Okd_3, Dv_1} = xaire_deref_mem(al_nth(0, Vals_8), Dgen, Mem),
                        case (Okd_3 =:= nil orelse Okd_3 =:= []) of
                            true -> {values, nil, Dv_1};
                            false ->
                                Fv_1 = case is_float(Dv_1) of
                                    true -> Dv_1;
                                    false -> case is_number(Dv_1) of
                                        true -> al_f64(Dv_1);
                                        false -> nil
                                    end
                                end,
                                case (not is_float(Fv_1)) of
                                    true -> {values, nil, [trap, "type", "h.f64.unbox expects boxed f64 or int"]};
                                    false ->
                                        {values, Ok2_9, Nenv_11} = xaire_bind_dsts_loop(Dsts, [xaire_mk_f64(Fv_1)], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                                        case (Ok2_9 =:= nil orelse Ok2_9 =:= []) of
                                            true -> {values, nil, Nenv_11};
                                            false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_11)}
                                        end
                                end
                        end
                end
        end;
        'h.cons' -> case (xaire_list_len(Args) < 2) of
            true -> {values, nil, [trap, "arity", "h.cons expects 2 args"]};
            false ->
                {values, Ok_10, Vals_9} = xaire_eval_ops(Args, Env, Mdata, Vt),
                case (Ok_10 =:= nil orelse Ok_10 =:= []) of
                    true -> {values, nil, Vals_9};
                    false ->
                        Res_6 = xaire_wrap_arena(al_cons(al_nth(0, Vals_9), al_nth(1, Vals_9)), Astk),
                        {values, Ok2_10, Nenv_12} = xaire_bind_dsts_loop(Dsts, [Res_6], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                        case (Ok2_10 =:= nil orelse Ok2_10 =:= []) of
                            true -> {values, nil, Nenv_12};
                            false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_12)}
                        end
                end
        end;
        AlCase_4 when AlCase_4 =:= 'h.car'; AlCase_4 =:= 'h.cdr' -> case (xaire_list_len(Args) < 1) of
            true -> {values, nil, [trap, "arity", (Op ++ " expects 1 arg")]};
            false ->
                {values, Ok_11, Vals_10} = xaire_eval_ops(Args, Env, Mdata, Vt),
                case (Ok_11 =:= nil orelse Ok_11 =:= []) of
                    true -> {values, nil, Vals_10};
                    false ->
                        {values, Okd_4, Dv_2} = xaire_deref_mem(al_nth(0, Vals_10), Dgen, Mem),
                        case (Okd_4 =:= nil orelse Okd_4 =:= []) of
                            true -> {values, nil, Dv_2};
                            false -> case (Dv_2 =:= nil orelse Dv_2 =:= []) of
                                true -> {values, Ok2_11, Nenv_13} = xaire_bind_dsts_loop(Dsts, [nil], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                                case (Ok2_11 =:= nil orelse Ok2_11 =:= []) of
                                    true -> {values, nil, Nenv_13};
                                    false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_13)}
                                end;
                                false -> case ((not (is_list(Dv_2) andalso Dv_2 =/= [])) orelse
                                    al_truthy(xaire_raw_p(Dv_2)) orelse
                                    al_truthy(xaire_special_val_p(Dv_2))) of
                                    true -> {values, nil, [trap, "type", (Op ++ ": expected pair")]};
                                    false -> Res_7 = case (Op =:= "h.car") of
                                        true -> al_car(Dv_2);
                                        false -> al_cdr(Dv_2)
                                    end,
                                    {values, Ok2_12, Nenv_14} = xaire_bind_dsts_loop(Dsts, [Res_7], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                                    case (Ok2_12 =:= nil orelse Ok2_12 =:= []) of
                                        true -> {values, nil, Nenv_14};
                                        false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_14)}
                                    end
                                end
                            end
                        end
                end
        end;
        'h.vec.new' -> {values, Ok_12, Vals_11} = xaire_eval_ops(Args, Env, Mdata, Vt),
        case (Ok_12 =:= nil orelse Ok_12 =:= []) of
            true -> {values, nil, Vals_11};
            false ->
                Res_8 = xaire_wrap_arena(xaire_list_to_vec(Vals_11), Astk),
                {values, Ok2_13, Nenv_15} = xaire_bind_dsts_loop(Dsts, [Res_8], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                case (Ok2_13 =:= nil orelse Ok2_13 =:= []) of
                    true -> {values, nil, Nenv_15};
                    false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_15)}
                end
        end;
        'h.vec.len' -> case (xaire_list_len(Args) < 1) of
            true -> {values, nil, [trap, "arity", "h.vec.len expects 1 arg"]};
            false ->
                {values, Ok_13, Vals_12} = xaire_eval_ops(Args, Env, Mdata, Vt),
                case (Ok_13 =:= nil orelse Ok_13 =:= []) of
                    true -> {values, nil, Vals_12};
                    false ->
                        {values, Okd_5, Dv_3} = xaire_deref(al_nth(0, Vals_12), Dgen),
                        case (Okd_5 =:= nil orelse Okd_5 =:= []) of
                            true -> {values, nil, Dv_3};
                            false -> case (is_tuple(Dv_3) andalso element(1, Dv_3) =:= al_vec) of
                                true -> {values, Ok2_14, Nenv_16} = xaire_bind_dsts_loop(Dsts, [al_len(Dv_3)], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                                case (Ok2_14 =:= nil orelse Ok2_14 =:= []) of
                                    true -> {values, nil, Nenv_16};
                                    false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_16)}
                                end;
                                false -> case al_truthy(xaire_tag_head_p(Dv_3, 'xaire-struct')) of
                                    true -> {values, Ok2_15, Nenv_17} = xaire_bind_dsts_loop(
                                        Dsts,
                                        [xaire_list_len(al_nth(2, Dv_3))],
                                        Env,
                                        Facts,
                                        Chkf,
                                        Dgen,
                                        Mem,
                                        al_nth(1, Fn)
                                    ),
                                    case (Ok2_15 =:= nil orelse Ok2_15 =:= []) of
                                        true -> {values, nil, Nenv_17};
                                        false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_17)}
                                    end;
                                    false -> case (al_truthy(xaire_tag_head_p(Dv_3, 'xaire-href')) andalso (al_nth(2, Dv_3) == 5)) of
                                        true -> Addr = al_nth(1, Dv_3),
                                        Hk = xaire_href_hdr_kind(Addr, Mem),
                                        Vlen = case (is_number(Hk) andalso (Hk == 104)) of
                                            true -> xaire_unwrap_int(xaire_mem_load(Mem, (Addr + 8), "i64"));
                                            false -> case (is_number(Hk) andalso ((Hk == 120) orelse (Hk == 152))) of
                                                true -> al_div((xaire_href_totb(Addr, Mem) - 8), 8);
                                                false -> nil
                                            end
                                        end,
                                        case (Vlen =:= nil orelse Vlen =:= []) of
                                            true -> {values, nil, [trap, "type", "h.vec.len expects vec or struct"]};
                                            false ->
                                                {values, Ok2_16, Nenv_18} = xaire_bind_dsts_loop(Dsts, [Vlen], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                                                case (Ok2_16 =:= nil orelse Ok2_16 =:= []) of
                                                    true -> {values, nil, Nenv_18};
                                                    false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_18)}
                                                end
                                        end;
                                        false -> {values, nil, [trap, "type", "h.vec.len expects vec or struct"]}
                                    end
                                end
                            end
                        end
                end
        end;
        'h.vec.ref' -> case (xaire_list_len(Args) < 2) of
            true -> {values, nil, [trap, "arity", "h.vec.ref expects 2 args"]};
            false ->
                {values, Ok_14, Vals_13} = xaire_eval_ops(Args, Env, Mdata, Vt),
                case (Ok_14 =:= nil orelse Ok_14 =:= []) of
                    true -> {values, nil, Vals_13};
                    false ->
                        {values, Okd_6, Dv_4} = xaire_deref(al_nth(0, Vals_13), Dgen),
                        case (Okd_6 =:= nil orelse Okd_6 =:= []) of
                            true -> {values, nil, Dv_4};
                            false -> case (is_tuple(Dv_4) andalso element(1, Dv_4) =:= al_vec) of
                                true -> {values, Oki, Idx} = xaire_resolve_idx(al_nth(1, Vals_13), al_len(Dv_4), "h.vec.ref"),
                                case (Oki =:= nil orelse Oki =:= []) of
                                    true -> {values, nil, Idx};
                                    false ->
                                        {values, Ok2_17, Nenv_19} = xaire_bind_dsts_loop(Dsts, [al_at(Dv_4, Idx)], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                                        case (Ok2_17 =:= nil orelse Ok2_17 =:= []) of
                                            true -> {values, nil, Nenv_19};
                                            false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_19)}
                                        end
                                end;
                                false -> case al_truthy(xaire_tag_head_p(Dv_4, 'xaire-struct')) of
                                    true -> Fs = al_nth(2, Dv_4),
                                    {values, Oki_1, Idx_1} = xaire_resolve_idx(al_nth(1, Vals_13), xaire_list_len(Fs), "h.vec.ref"),
                                    case (Oki_1 =:= nil orelse Oki_1 =:= []) of
                                        true -> {values, nil, Idx_1};
                                        false ->
                                            {values, Ok2_18, Nenv_20} = xaire_bind_dsts_loop(Dsts, [al_nth(Idx_1, Fs)], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                                            case (Ok2_18 =:= nil orelse Ok2_18 =:= []) of
                                                true -> {values, nil, Nenv_20};
                                                false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_20)}
                                            end
                                    end;
                                    false -> case (al_truthy(xaire_tag_head_p(Dv_4, 'xaire-href')) andalso (al_nth(2, Dv_4) == 5)) of
                                        true -> Addr_1 = al_nth(1, Dv_4),
                                        Hk_1 = xaire_href_hdr_kind(Addr_1, Mem),
                                        case (is_number(Hk_1) andalso (Hk_1 == 104)) of
                                            true -> Vlen_1 = xaire_unwrap_int(xaire_mem_load(Mem, (Addr_1 + 8), "i64")),
                                            {values, Oki_2, Idx_2} = xaire_resolve_idx(al_nth(1, Vals_13), Vlen_1, "h.vec.ref"),
                                            case (Oki_2 =:= nil orelse Oki_2 =:= []) of
                                                true -> {values, nil, Idx_2};
                                                false ->
                                                    {values, Ok2_19, Nenv_21} = xaire_bind_dsts_loop(
                                                        Dsts,
                                                        [xaire_mem_load(Mem, ((Addr_1 + 16) + (Idx_2 * 8)), "val")],
                                                        Env,
                                                        Facts,
                                                        Chkf,
                                                        Dgen,
                                                        Mem,
                                                        al_nth(1, Fn)
                                                    ),
                                                    case (Ok2_19 =:= nil orelse Ok2_19 =:= []) of
                                                        true -> {values, nil, Nenv_21};
                                                        false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_21)}
                                                    end
                                            end;
                                            false -> case (is_number(Hk_1) andalso ((Hk_1 == 120) orelse (Hk_1 == 152))) of
                                                true -> Nfields = al_div((xaire_href_totb(Addr_1, Mem) - 8), 8),
                                                {values, Oki_3, Idx_3} = xaire_resolve_idx(al_nth(1, Vals_13), Nfields, "h.vec.ref"),
                                                case (Oki_3 =:= nil orelse Oki_3 =:= []) of
                                                    true -> {values, nil, Idx_3};
                                                    false ->
                                                        Rv = case (Idx_3 == 0) of
                                                            true -> xaire_mem_load(Mem, (Addr_1 + 8), "val");
                                                            false -> case (Hk_1 == 120) of
                                                                true -> xaire_wrap_arena(
                                                                    xaire_unwrap_f64(xaire_mem_load(Mem, ((Addr_1 + 16) + ((Idx_3 - 1) * 8)), "f64")),
                                                                    Astk
                                                                );
                                                                false -> Iv = xaire_unwrap_int(xaire_mem_load(Mem, ((Addr_1 + 16) + ((Idx_3 - 1) * 8)), "i64")),
                                                                case al_truthy(xaire_fixnum_p(Iv)) of
                                                                    true -> Iv;
                                                                    false -> xaire_wrap_arena(Iv, Astk)
                                                                end
                                                            end
                                                        end,
                                                        {values, Ok2_20, Nenv_22} = xaire_bind_dsts_loop(Dsts, [Rv], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                                                        case (Ok2_20 =:= nil orelse Ok2_20 =:= []) of
                                                            true -> {values, nil, Nenv_22};
                                                            false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_22)}
                                                        end
                                                end;
                                                false -> {values, nil, [trap, "type", "h.vec.ref expects vec or struct"]}
                                            end
                                        end;
                                        false -> {values, nil, [trap, "type", "h.vec.ref expects vec or struct"]}
                                    end
                                end
                            end
                        end
                end
        end;
        AlCase_5 when AlCase_5 =:= 'h.vec.set'; AlCase_5 =:= 'h.vec.set.reuse' -> case (xaire_list_len(Args) < 3) of
            true -> {values, nil, [trap, "arity", (Op ++ " expects 3 args")]};
            false ->
                {values, Ok_15, Vals_14} = xaire_eval_ops(Args, Env, Mdata, Vt),
                case (Ok_15 =:= nil orelse Ok_15 =:= []) of
                    true -> {values, nil, Vals_14};
                    false ->
                        {values, Okd_7, Dv_5} = xaire_deref_live_href(al_nth(0, Vals_14), Dgen, xaire_st_agen(St)),
                        case (Okd_7 =:= nil orelse Okd_7 =:= []) of
                            true -> {values, nil, Dv_5};
                            false -> case (is_tuple(Dv_5) andalso element(1, Dv_5) =:= al_vec) of
                                true -> {values, Oki_4, Idx_4} = xaire_resolve_idx(al_nth(1, Vals_14), al_len(Dv_5), Op),
                                case (Oki_4 =:= nil orelse Oki_4 =:= []) of
                                    true -> {values, nil, Idx_4};
                                    false ->
                                        Res_9 = xaire_wrap_arena(vec_set(Dv_5, Idx_4, al_nth(2, Vals_14)), Astk),
                                        {values, Ok2_21, Nenv_23} = xaire_bind_dsts_loop(Dsts, [Res_9], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                                        case (Ok2_21 =:= nil orelse Ok2_21 =:= []) of
                                            true -> {values, nil, Nenv_23};
                                            false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_23)}
                                        end
                                end;
                                false -> case al_truthy(xaire_tag_head_p(Dv_5, 'xaire-struct')) of
                                    true -> Fs_1 = al_nth(2, Dv_5),
                                    Sk = al_nth(1, Dv_5),
                                    {values, Oki_5, Idx_5} = xaire_resolve_idx(al_nth(1, Vals_14), xaire_list_len(Fs_1), Op),
                                    case (Oki_5 =:= nil orelse Oki_5 =:= []) of
                                        true -> {values, nil, Idx_5};
                                        false ->
                                            {values, Okv, Drep} = xaire_deref_mem(al_nth(2, Vals_14), Dgen, Mem),
                                            case (Okv =:= nil orelse Okv =:= []) of
                                                true -> {values, nil, Drep};
                                                false ->
                                                    KeepRaw = case (Sk =:= "raw-f64-struct") of
                                                        true -> ((Idx_5 > 0) andalso is_float(Drep));
                                                        false -> case (Sk =:= "raw-i64-struct") of
                                                            true -> ((Idx_5 > 0) andalso
                                                                is_number(Drep) andalso
                                                                (not is_float(Drep)) andalso
                                                                (Drep >= xaire_i64_min()) andalso
                                                                (Drep =< xaire_i64_max()));
                                                            false -> true
                                                        end
                                                    end,
                                                    Nfs = xaire_list_set(Fs_1, Idx_5, al_nth(2, Vals_14)),
                                                    Res_10 = xaire_wrap_arena(
                                                        case al_truthy(KeepRaw) of
                                                            true -> xaire_mk_struct(Sk, Nfs);
                                                            false -> xaire_list_to_vec(Nfs)
                                                        end,
                                                        Astk
                                                    ),
                                                    {values, Ok2_22, Nenv_24} = xaire_bind_dsts_loop(Dsts, [Res_10], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                                                    case (Ok2_22 =:= nil orelse Ok2_22 =:= []) of
                                                        true -> {values, nil, Nenv_24};
                                                        false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_24)}
                                                    end
                                            end
                                    end;
                                    false -> case (al_truthy(xaire_tag_head_p(Dv_5, 'xaire-href')) andalso
                                        (al_nth(2, Dv_5) == 5) andalso
                                        (not (Mem =:= nil orelse Mem =:= []))) of
                                        true -> Addr_2 = al_nth(1, Dv_5),
                                        Hk_2 = xaire_href_hdr_kind(Addr_2, Mem),
                                        case (is_number(Hk_2) andalso (Hk_2 == 104)) of
                                            true -> Vlen_2 = xaire_unwrap_int(xaire_mem_load(Mem, (Addr_2 + 8), "i64")),
                                            {values, Oki_6, Idx_6} = xaire_resolve_idx(al_nth(1, Vals_14), Vlen_2, Op),
                                            case (Oki_6 =:= nil orelse Oki_6 =:= []) of
                                                true -> {values, nil, Idx_6};
                                                false ->
                                                    Nv = xaire_list_to_vec(xaire_href_vec_to_list(Mem, Addr_2, 0, Vlen_2, nil)),
                                                    Res_11 = xaire_wrap_arena(vec_set(Nv, Idx_6, al_nth(2, Vals_14)), Astk),
                                                    {values, Ok2_23, Nenv_25} = xaire_bind_dsts_loop(Dsts, [Res_11], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                                                    case (Ok2_23 =:= nil orelse Ok2_23 =:= []) of
                                                        true -> {values, nil, Nenv_25};
                                                        false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_25)}
                                                    end
                                            end;
                                            false -> case (is_number(Hk_2) andalso ((Hk_2 == 120) orelse (Hk_2 == 152))) of
                                                true -> {values, Oks, Res_12, St1} = xaire_raw_struct_set(Addr_2, Hk_2, al_nth(1, Vals_14), al_nth(2, Vals_14), Op, St),
                                                case (Oks =:= nil orelse Oks =:= []) of
                                                    true -> {values, nil, Res_12};
                                                    false ->
                                                        {values, Ok2_24, Nenv_26} = xaire_bind_dsts_loop(Dsts, [Res_12], Env, Facts, Chkf, Dgen, xaire_st_mem(St1), al_nth(1, Fn)),
                                                        case (Ok2_24 =:= nil orelse Ok2_24 =:= []) of
                                                            true -> {values, nil, Nenv_26};
                                                            false -> {values, true, xaire_st_with_pc(St1, Fn, Blk, al_wrap((Pc + 1)), Nenv_26)}
                                                        end
                                                end;
                                                false -> {values, nil, [trap, "type", (Op ++ " expects vec or struct")]}
                                            end
                                        end;
                                        false -> {values, nil, [trap, "type", (Op ++ " expects vec or struct")]}
                                    end
                                end
                            end
                        end
                end
        end;
        'h.str.len' -> case (xaire_list_len(Args) < 1) of
            true -> {values, nil, [trap, "arity", "h.str.len expects 1 arg"]};
            false ->
                {values, Ok_16, Vals_15} = xaire_eval_ops(Args, Env, Mdata, Vt),
                case (Ok_16 =:= nil orelse Ok_16 =:= []) of
                    true -> {values, nil, Vals_15};
                    false ->
                        {values, Okd_8, Dv_6} = xaire_deref(al_nth(0, Vals_15), Dgen),
                        case (Okd_8 =:= nil orelse Okd_8 =:= []) of
                            true -> {values, nil, Dv_6};
                            false -> case (not is_list(Dv_6)) of
                                true -> {values, nil, [trap, "type", "h.str.len expects string"]};
                                false -> {values, Ok2_25, Nenv_27} = xaire_bind_dsts_loop(Dsts, [al_len(Dv_6)], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                                case (Ok2_25 =:= nil orelse Ok2_25 =:= []) of
                                    true -> {values, nil, Nenv_27};
                                    false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_27)}
                                end
                            end
                        end
                end
        end;
        'h.str.byte' -> case (xaire_list_len(Args) < 2) of
            true -> {values, nil, [trap, "arity", "h.str.byte expects 2 args"]};
            false ->
                {values, Ok_17, Vals_16} = xaire_eval_ops(Args, Env, Mdata, Vt),
                case (Ok_17 =:= nil orelse Ok_17 =:= []) of
                    true -> {values, nil, Vals_16};
                    false ->
                        {values, Okd_9, Dv_7} = xaire_deref(al_nth(0, Vals_16), Dgen),
                        case (Okd_9 =:= nil orelse Okd_9 =:= []) of
                            true -> {values, nil, Dv_7};
                            false -> case (not is_list(Dv_7)) of
                                true -> {values, nil, [trap, "type", "h.str.byte expects string"]};
                                false -> {values, Oki_7, Idx_7} = xaire_resolve_idx(al_nth(1, Vals_16), al_len(Dv_7), "h.str.byte"),
                                case (Oki_7 =:= nil orelse Oki_7 =:= []) of
                                    true -> {values, nil, Idx_7};
                                    false ->
                                        {values, Ok2_26, Nenv_28} = xaire_bind_dsts_loop(Dsts, [al_at(Dv_7, Idx_7)], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                                        case (Ok2_26 =:= nil orelse Ok2_26 =:= []) of
                                            true -> {values, nil, Nenv_28};
                                            false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_28)}
                                        end
                                end
                            end
                        end
                end
        end;
        'h.str.cat' -> {values, Ok_18, Vals_17} = xaire_eval_ops(Args, Env, Mdata, Vt),
        case (Ok_18 =:= nil orelse Ok_18 =:= []) of
            true -> {values, nil, Vals_17};
            false ->
                {values, Okd_10, Dvals_2} = xaire_deref_list(Vals_17, Dgen, nil),
                case (Okd_10 =:= nil orelse Okd_10 =:= []) of
                    true -> {values, nil, Dvals_2};
                    false -> case (not al_truthy(xaire_all_strs_p(Dvals_2))) of
                        true -> {values, nil, [trap, "type", "h.str.cat expects strings"]};
                        false -> Res_13 = xaire_wrap_arena(bytes_concat(Dvals_2), Astk),
                        {values, Ok2_27, Nenv_29} = xaire_bind_dsts_loop(Dsts, [Res_13], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                        case (Ok2_27 =:= nil orelse Ok2_27 =:= []) of
                            true -> {values, nil, Nenv_29};
                            false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_29)}
                        end
                    end
                end
        end;
        'h.map.get' -> case (xaire_list_len(Args) < 2) of
            true -> {values, nil, [trap, "arity", "h.map.get expects 2 args"]};
            false ->
                {values, Ok_19, Vals_18} = xaire_eval_ops(Args, Env, Mdata, Vt),
                case (Ok_19 =:= nil orelse Ok_19 =:= []) of
                    true -> {values, nil, Vals_18};
                    false ->
                        {values, Okd_11, Dm} = xaire_deref(al_nth(0, Vals_18), Dgen),
                        case (Okd_11 =:= nil orelse Okd_11 =:= []) of
                            true -> {values, nil, Dm};
                            false ->
                                {values, Okc_1, Err_1} = xaire_check_no_dead_wl([al_nth(1, Vals_18)], Dgen, xaire_st_agen(St)),
                                case (Okc_1 =:= nil orelse Okc_1 =:= []) of
                                    true -> {values, nil, Err_1};
                                    false ->
                                        {values, Okd2, Dk} = xaire_deref(al_nth(1, Vals_18), Dgen),
                                        case (Okd2 =:= nil orelse Okd2 =:= []) of
                                            true -> {values, nil, Dk};
                                            false -> case (not is_map(Dm)) of
                                                true -> {values, nil, [trap, "type", "h.map.get expects map"]};
                                                false -> {values, Ok2_28, Nenv_30} = xaire_bind_dsts_loop(
                                                    Dsts,
                                                    [xaire_map_get_key(Dm, Dk, Mem)],
                                                    Env,
                                                    Facts,
                                                    Chkf,
                                                    Dgen,
                                                    Mem,
                                                    al_nth(1, Fn)
                                                ),
                                                case (Ok2_28 =:= nil orelse Ok2_28 =:= []) of
                                                    true -> {values, nil, Nenv_30};
                                                    false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_30)}
                                                end
                                            end
                                        end
                                end
                        end
                end
        end;
        AlCase_6 when AlCase_6 =:= 'h.map.put'; AlCase_6 =:= 'h.map.put.reuse' -> case (xaire_list_len(Args) < 3) of
            true -> {values, nil, [trap, "arity", (Op ++ " expects 3 args")]};
            false ->
                {values, Ok_20, Vals_19} = xaire_eval_ops(Args, Env, Mdata, Vt),
                case (Ok_20 =:= nil orelse Ok_20 =:= []) of
                    true -> {values, nil, Vals_19};
                    false ->
                        {values, Okd_12, Dm_1} = xaire_deref(al_nth(0, Vals_19), Dgen),
                        case (Okd_12 =:= nil orelse Okd_12 =:= []) of
                            true -> {values, nil, Dm_1};
                            false ->
                                {values, Okc_2, Err_2} = xaire_check_no_dead_wl([al_nth(1, Vals_19)], Dgen, xaire_st_agen(St)),
                                case (Okc_2 =:= nil orelse Okc_2 =:= []) of
                                    true -> {values, nil, Err_2};
                                    false ->
                                        {values, Okd2_1, Dk_1} = xaire_deref(al_nth(1, Vals_19), Dgen),
                                        case (Okd2_1 =:= nil orelse Okd2_1 =:= []) of
                                            true -> {values, nil, Dk_1};
                                            false -> case (not is_map(Dm_1)) of
                                                true -> {values, nil, [trap, "type", (Op ++ " expects map")]};
                                                false -> Res_14 = xaire_wrap_arena(xaire_map_put_key(Dm_1, Dk_1, al_nth(2, Vals_19), Mem), Astk),
                                                {values, Ok2_29, Nenv_31} = xaire_bind_dsts_loop(Dsts, [Res_14], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                                                case (Ok2_29 =:= nil orelse Ok2_29 =:= []) of
                                                    true -> {values, nil, Nenv_31};
                                                    false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_31)}
                                                end
                                            end
                                        end
                                end
                        end
                end
        end;
        'h.rev.reuse' -> case (xaire_list_len(Args) < 1) of
            true -> {values, nil, [trap, "arity", "h.rev.reuse expects 1 or 2 args"]};
            false ->
                {values, Ok_21, Vals_20} = xaire_eval_ops(Args, Env, Mdata, Vt),
                case (Ok_21 =:= nil orelse Ok_21 =:= []) of
                    true -> {values, nil, Vals_20};
                    false ->
                        Tail = case (xaire_list_len(Vals_20) >= 2) of
                            true -> al_nth(1, Vals_20);
                            false -> nil
                        end,
                        {values, Okr, Revl} = xaire_rev_append_deref(al_nth(0, Vals_20), Tail, Dgen, Mem),
                        case (Okr =:= nil orelse Okr =:= []) of
                            true -> {values, nil, Revl};
                            false ->
                                Res_15 = xaire_wrap_arena(Revl, Astk),
                                {values, Ok2_30, Nenv_32} = xaire_bind_dsts_loop(Dsts, [Res_15], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                                case (Ok2_30 =:= nil orelse Ok2_30 =:= []) of
                                    true -> {values, nil, Nenv_32};
                                    false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_32)}
                                end
                        end
                end
        end;
        'h.struct.new' -> HasK = ((is_list(Args) andalso Args =/= []) andalso (al_car(al_nth(0, Args)) =:= 'imm-kind')),
        Kname_2 = case al_truthy(HasK) of
            true -> al_nth(1, al_nth(0, Args));
            false -> "vec"
        end,
        Fargs = case al_truthy(HasK) of
            true -> al_cdr(Args);
            false -> Args
        end,
        {values, Ok_22, Vals_21} = xaire_eval_ops(Fargs, Env, Mdata, Vt),
        case (Ok_22 =:= nil orelse Ok_22 =:= []) of
            true -> {values, nil, Vals_21};
            false ->
                Res_16 = xaire_wrap_arena(xaire_mk_struct(Kname_2, Vals_21), Astk),
                {values, Ok2_31, Nenv_33} = xaire_bind_dsts_loop(Dsts, [Res_16], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                case (Ok2_31 =:= nil orelse Ok2_31 =:= []) of
                    true -> {values, nil, Nenv_33};
                    false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_33)}
                end
        end;
        'h.struct.get' -> HasK_1 = ((is_list(Args) andalso Args =/= []) andalso (al_car(al_nth(0, Args)) =:= 'imm-kind')),
        Kname_3 = case al_truthy(HasK_1) of
            true -> al_nth(1, al_nth(0, Args));
            false -> nil
        end,
        Rem = case al_truthy(HasK_1) of
            true -> al_cdr(Args);
            false -> Args
        end,
        case (xaire_list_len(Rem) < 2) of
            true -> {values, nil, [trap, "arity", "h.struct.get expects struct and index"]};
            false ->
                {values, Ok_23, Vals_22} = xaire_eval_ops(Rem, Env, Mdata, Vt),
                case (Ok_23 =:= nil orelse Ok_23 =:= []) of
                    true -> {values, nil, Vals_22};
                    false ->
                        {values, Okd_13, Ds} = xaire_deref(al_nth(0, Vals_22), Dgen),
                        case (Okd_13 =:= nil orelse Okd_13 =:= []) of
                            true -> {values, nil, Ds};
                            false ->
                                Idx_8 = xaire_unwrap_strict_int(al_nth(1, Vals_22)),
                                case (Idx_8 =:= nil orelse Idx_8 =:= []) of
                                    true -> {values, nil, [trap, "type", "h.struct.get expects int index"]};
                                    false -> case al_truthy(xaire_tag_head_p(Ds, 'xaire-struct')) of
                                        true -> case ((not (Kname_3 =:= nil orelse Kname_3 =:= [])) andalso (not (Kname_3 =:= al_nth(1, Ds)))) of
                                            true -> {values, nil, [trap, "type", ("h.struct.get kind mismatch: expected " ++ Kname_3)]};
                                            false ->
                                                Fs_2 = al_nth(2, Ds),
                                                case ((Idx_8 < 0) orelse (Idx_8 >= xaire_list_len(Fs_2))) of
                                                    true -> {values, nil, [trap, "bounds", "h.struct.get index out of bounds"]};
                                                    false ->
                                                        {values, Ok2_32, Nenv_34} = xaire_bind_dsts_loop(Dsts, [al_nth(Idx_8, Fs_2)], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                                                        case (Ok2_32 =:= nil orelse Ok2_32 =:= []) of
                                                            true -> {values, nil, Nenv_34};
                                                            false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_34)}
                                                        end
                                                end
                                        end;
                                        false -> case (is_tuple(Ds) andalso element(1, Ds) =:= al_vec) of
                                            true -> case ((Idx_8 < 0) orelse (Idx_8 >= al_len(Ds))) of
                                                true -> {values, nil, [trap, "bounds", "h.struct.get index out of bounds"]};
                                                false ->
                                                    {values, Ok2_33, Nenv_35} = xaire_bind_dsts_loop(Dsts, [al_at(Ds, Idx_8)], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                                                    case (Ok2_33 =:= nil orelse Ok2_33 =:= []) of
                                                        true -> {values, nil, Nenv_35};
                                                        false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_35)}
                                                    end
                                            end;
                                            false -> {values, nil, [trap, "type", "h.struct.get expects struct or vec"]}
                                        end
                                    end
                                end
                        end
                end
        end;
        'h.clo.new' -> case ((xaire_list_len(Args) < 1) orelse al_null(al_nth(1, al_nth(0, Args)))) of
            true -> {values, nil, [trap, "arity", "h.clo.new expects closure fn name"]};
            false ->
                Cname = al_nth(1, al_nth(0, Args)),
                {values, Ok_24, Caps} = xaire_eval_ops(al_cdr(Args), Env, Mdata, Vt),
                case (Ok_24 =:= nil orelse Ok_24 =:= []) of
                    true -> {values, nil, Caps};
                    false ->
                        Clo = case (is_list(Cname) andalso (al_len(Cname) > 7) andalso (al_sub(Cname, 0, 7) =:= "__xa_b_")) of
                            true -> ['xaire-clo', al_sub(Cname, 7, al_len(Cname)), Caps, builtin];
                            false -> xaire_mk_clo(Cname, Caps)
                        end,
                        Res_17 = xaire_wrap_arena(Clo, Astk),
                        {values, Ok2_34, Nenv_36} = xaire_bind_dsts_loop(Dsts, [Res_17], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                        case (Ok2_34 =:= nil orelse Ok2_34 =:= []) of
                            true -> {values, nil, Nenv_36};
                            false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_36)}
                        end
                end
        end;
        'h.catch.enter' -> case ((xaire_list_len(Args) < 1) orelse (not (al_car(al_nth(0, Args)) =:= 'blk-ref'))) of
            true -> {values, nil, [trap, "arity", "h.catch.enter expects handler block"]};
            false ->
                Bref = al_nth(0, Args),
                Hname = al_nth(1, Bref),
                HargOps = al_nth(2, Bref),
                {values, Ok_25, Hargs} = xaire_eval_ops(HargOps, Env, Mdata, Vt),
                case (Ok_25 =:= nil orelse Ok_25 =:= []) of
                    true -> {values, nil, Hargs};
                    false ->
                        Nenv_37 = xaire_save_result_count(Env, 'xaire-catch-results', Hname, nil),
                        Cf = [xaire_st_cfid(St), Fn, Hname, Nenv_37, xaire_list_len(Astk), Hargs, xaire_st_cur_clo(St)],
                        Nkstk = al_cons(Cf, xaire_st_kstk(St)),
                        {values, true, al_vec([
    Fn,
    Blk,
    al_wrap((Pc + 1)),
    Nenv_37,
    al_at(St, 4),
    Nkstk,
    Astk,
    Ngen,
    Dgen,
    al_at(St, 9),
    Mem,
    al_at(St, 11),
    al_at(St, 12),
    (al_at(St, 13) - 1),
    (al_at(St, 14) + 1),
    Mdata,
    Fmap,
    Chkf,
    al_at(St, 18),
    al_at(St, 19),
    al_at(St, 20),
    al_at(St, 21)
])}
                end
        end;
        'h.catch.exit' -> Kstk = xaire_st_kstk(St),
        case ((Kstk =:= nil orelse Kstk =:= []) orelse (not (al_nth(0, al_car(Kstk)) == xaire_st_cfid(St)))) of
            true -> {values, nil, [trap, "user", "h.catch.exit without active catch frame in current call"]};
            false ->
                {values, Ok_26, Vals_23} = xaire_eval_ops(Args, Env, Mdata, Vt),
                case (Ok_26 =:= nil orelse Ok_26 =:= []) of
                    true -> {values, nil, Vals_23};
                    false ->
                        {values, Ok2_35, Nenv_38} = case (Dsts =:= nil orelse Dsts =:= []) of
                            true -> {values, true, Env};
                            false -> xaire_bind_dsts_loop(Dsts, Vals_23, Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn))
                        end,
                        case (Ok2_35 =:= nil orelse Ok2_35 =:= []) of
                            true -> {values, nil, Nenv_38};
                            false ->
                                {values, true, al_vec([
    Fn,
    Blk,
    al_wrap((Pc + 1)),
    xaire_save_result_count(
        Nenv_38,
        'xaire-catch-results',
        al_nth(2, al_car(Kstk)),
        xaire_result_count_attr(al_nth(6, Inst), Args, Env)
    ),
    al_at(St, 4),
    al_cdr(Kstk),
    Astk,
    Ngen,
    Dgen,
    al_at(St, 9),
    Mem,
    al_at(St, 11),
    al_at(St, 12),
    (al_at(St, 13) - 1),
    (al_at(St, 14) + 1),
    Mdata,
    Fmap,
    Chkf,
    al_at(St, 18),
    al_at(St, 19),
    al_at(St, 20),
    al_at(St, 21)
])}
                        end
                end
        end;
        'h.arena.enter' -> case (xaire_task_arena_depth(Astk, al_at(St, 4), al_at(St, 12)) >= 64) of
            true -> {values, nil, [trap, "user", "with-arena nesting depth exceeded"]};
            false ->
                Nastk = al_cons(al_cons(Ngen, xaire_st_cfid(St)), Astk),
                {values, true, al_vec([
    Fn,
    Blk,
    al_wrap((Pc + 1)),
    Env,
    al_at(St, 4),
    al_at(St, 5),
    Nastk,
    (Ngen + 1),
    Dgen,
    al_at(St, 9),
    Mem,
    al_at(St, 11),
    al_at(St, 12),
    (al_at(St, 13) - 1),
    (al_at(St, 14) + 1),
    Mdata,
    Fmap,
    Chkf,
    al_at(St, 18),
    al_at(St, 19),
    al_at(St, 20),
    al_at(St, 21)
])}
        end;
        'h.arena.exit' -> case ((Astk =:= nil orelse Astk =:= []) orelse (not (al_cdr(al_car(Astk)) == xaire_st_cfid(St)))) of
            true -> {values, nil, [trap, "user", "h.arena.exit without active arena in current frame"]};
            false ->
                {values, Ok_27, Vals_24} = xaire_eval_ops(Args, Env, Mdata, Vt),
                case (Ok_27 =:= nil orelse Ok_27 =:= []) of
                    true -> {values, nil, Vals_24};
                    false ->
                        CurGen = al_car(al_car(Astk)),
                        RestAstk = al_cdr(Astk),
                        OuterGen = case (RestAstk =:= nil orelse RestAstk =:= []) of
                            true -> 0;
                            false -> al_car(al_car(RestAstk))
                        end,
                        Evst = [Mem, xaire_st_hp(St), xaire_st_agen(St), xaire_st_asize(St)],
                        {values, Oke, Eres} = xaire_evacuate_list(Vals_24, Dgen, OuterGen, Evst, nil),
                        case (Oke =:= nil orelse Oke =:= []) of
                            true -> {values, nil, Eres};
                            false ->
                                EvacVals = al_car(Eres),
                                Nev = al_cdr(Eres),
                                Nmem = al_nth(0, Nev),
                                Nhp = al_nth(1, Nev),
                                Nagen = al_nth(2, Nev),
                                Nasize = al_nth(3, Nev),
                                Ndgen = al_put(Dgen, CurGen, true),
                                Count = xaire_result_count_attr(al_nth(6, Inst), Args, Env),
                                Renv = case ((is_list(Dsts) andalso Dsts =/= []) andalso al_pairp(al_cdr(Dsts))) of
                                    true -> xaire_save_result_count(Env, 'xaire-call-results', al_nth(0, al_car(Dsts)), Count);
                                    false -> Env
                                end,
                                {values, Ok2_36, Nenv_39} = xaire_bind_dsts_loop(Dsts, EvacVals, Renv, Facts, Chkf, Ndgen, Nmem, al_nth(1, Fn)),
                                case (Ok2_36 =:= nil orelse Ok2_36 =:= []) of
                                    true -> {values, nil, Nenv_39};
                                    false ->
                                        {values, true, al_vec([
    Fn,
    Blk,
    al_wrap((Pc + 1)),
    Nenv_39,
    al_at(St, 4),
    al_at(St, 5),
    RestAstk,
    Ngen,
    Ndgen,
    Nagen,
    Nmem,
    Nhp,
    al_at(St, 12),
    (al_at(St, 13) - 1),
    (al_at(St, 14) + 1),
    Mdata,
    Fmap,
    Chkf,
    al_at(St, 18),
    al_at(St, 19),
    Nasize,
    al_at(St, 21)
])}
                                end
                        end
                end
        end;
        'h.fuel' -> {values, Ok1_1, Amt} = case (Args =:= nil orelse Args =:= []) of
            true -> {values, true, 1};
            false ->
                {values, Okv_1, Fv_2} = xaire_eval_op(al_nth(0, Args), Env, Mdata, Vt),
                case (Okv_1 =:= nil orelse Okv_1 =:= []) of
                    true -> {values, nil, Fv_2};
                    false ->
                        Iv_1 = xaire_unwrap_strict_int(Fv_2),
                        case is_number(Iv_1) of
                            true -> {values, true, Iv_1};
                            false -> {values, nil, [trap, "type", "h.fuel expects integer amount"]}
                        end
                end
        end,
        case (Ok1_1 =:= nil orelse Ok1_1 =:= []) of
            true -> {values, nil, Amt};
            false -> case (Amt < 0) of
                true -> {values, nil, [trap, "bounds", "h.fuel negative amount"]};
                false -> Cost = case (Amt > 0) of
                    true -> Amt;
                    false -> 1
                end,
                Nf = (xaire_st_fuel(St) - Cost),
                case (Nf < 0) of
                    true -> {values, nil, [trap, "fuel", "h.fuel exhausted"]};
                    false ->
                        {values, true, al_vec([
    Fn,
    Blk,
    al_wrap((Pc + 1)),
    Env,
    al_at(St, 4),
    al_at(St, 5),
    Astk,
    Ngen,
    Dgen,
    al_at(St, 9),
    Mem,
    al_at(St, 11),
    al_at(St, 12),
    Nf,
    (al_at(St, 14) + Cost),
    Mdata,
    Fmap,
    Chkf,
    al_at(St, 18),
    al_at(St, 19),
    al_at(St, 20),
    al_at(St, 21)
])}
                end
            end
        end;
        'h.case' -> case (xaire_list_len(Args) < 1) of
            true -> {values, nil, [trap, "arity", "h.case expects scrutinee"]};
            false ->
                {values, Ok_28, V0} = xaire_eval_op(al_nth(0, Args), Env, Mdata, Vt),
                case (Ok_28 =:= nil orelse Ok_28 =:= []) of
                    true -> {values, nil, V0};
                    false ->
                        {values, Okd_14, Dv_8} = xaire_deref(V0, Dgen),
                        case (Okd_14 =:= nil orelse Okd_14 =:= []) of
                            true -> {values, nil, Dv_8};
                            false ->
                                Bref_1 = xaire_match_case_arms(Dv_8, al_cdr(Args), Dgen),
                                case (Bref_1 =:= nil orelse Bref_1 =:= []) of
                                    true -> {values, nil, [trap, "bounds", "h.case: no matching arm and no default"]};
                                    false -> xaire_jump_to_blk(St, Fn, al_nth(1, Bref_1), al_nth(2, Bref_1))
                                end
                        end
                end
        end;
        AlCase_7 when AlCase_7 =:= call; AlCase_7 =:= 'call.u' -> case ((xaire_list_len(Args) < 1) orelse al_null(al_nth(1, al_nth(0, Args)))) of
            true -> {values, nil, [trap, "arity", (Op ++ " expects callee")]};
            false ->
                Cname_1 = al_nth(1, al_nth(0, Args)),
                Callee = maps:get(Cname_1, Fmap, nil),
                case (Callee =:= nil orelse Callee =:= []) of
                    true -> {values, nil, [trap, "user", ("unknown function: " ++ Cname_1)]};
                    false ->
                        {values, Ok_29, Vals_25} = xaire_eval_ops(al_cdr(Args), Env, Mdata, Vt),
                        case (Ok_29 =:= nil orelse Ok_29 =:= []) of
                            true -> {values, nil, Vals_25};
                            false -> xaire_exec_call(Callee, Vals_25, Dsts, nil, St)
                        end
                end
        end;
        'call.clo' -> case (xaire_list_len(Args) < 1) of
            true -> {values, nil, [trap, "arity", "call.clo expects closure"]};
            false ->
                {values, Ok_30, Vals_26} = xaire_eval_ops(Args, Env, Mdata, Vt),
                case (Ok_30 =:= nil orelse Ok_30 =:= []) of
                    true -> {values, nil, Vals_26};
                    false -> xaire_exec_clo_call(al_car(Vals_26), al_cdr(Vals_26), Dsts, nil, St)
                end
        end;
        AlCase_8 when AlCase_8 =:= 'call.ext'; AlCase_8 =:= 'call.ext.raw' -> case ((xaire_list_len(Args) < 2) orelse
            (not (al_car(al_nth(0, Args)) =:= 'imm-sym')) orelse
            (not (al_car(al_nth(1, Args)) =:= 'imm-i')) orelse
            (al_nth(1, al_nth(1, Args)) < 0)) of
            true -> {values, nil, [trap, "arity", (Op ++ " expects (sym C_NAME) (i nfixed) metadata operands")]};
            false ->
                Cname_2 = al_nth(1, al_nth(0, Args)),
                {values, nil, [trap, "cap", (Op ++ " not supported in alien-air-eval interpreter: " ++ Cname_2)]}
        end;
        'call.rt' -> case ((xaire_list_len(Args) < 1) orelse al_null(al_nth(1, al_nth(0, Args)))) of
            true -> {values, nil, [trap, "arity", "call.rt expects runtime fn"]};
            false ->
                Rname = al_nth(1, al_nth(0, Args)),
                Cfn = maps:get(al_nth(1, al_nth(0, Args)), Fmap, nil),
                {values, Ok_31, Vals_27} = xaire_eval_ops(al_cdr(Args), Env, Mdata, Vt),
                case (Ok_31 =:= nil orelse Ok_31 =:= []) of
                    true -> {values, nil, Vals_27};
                    false -> case (not (Cfn =:= nil orelse Cfn =:= [])) of
                        true -> xaire_exec_call(Cfn, Vals_27, Dsts, nil, St);
                        false -> case (Rname =:= "rt_b_funcall") of
                            true -> case (xaire_list_len(Vals_27) < 1) of
                                true -> {values, nil, [trap, "arity", "rt_b_funcall expects closure"]};
                                false -> xaire_exec_clo_call(al_car(Vals_27), al_cdr(Vals_27), Dsts, nil, St)
                            end;
                            false -> case (Rname =:= "rt_b_apply") of
                                true -> case (xaire_list_len(Vals_27) < 2) of
                                    true -> {values, nil, [trap, "arity", "rt_b_apply expects closure and args"]};
                                    false ->
                                        {values, Oka, Fargs_1} = xaire_flatten_apply_args(al_cdr(Vals_27), Dgen, Mem, nil),
                                        case (Oka =:= nil orelse Oka =:= []) of
                                            true -> {values, nil, Fargs_1};
                                            false -> xaire_exec_clo_call(al_car(Vals_27), Fargs_1, Dsts, nil, St)
                                        end
                                end;
                                false -> case (Rname =:= "rt_b_write_stdout") of
                                    true -> xaire_exec_write_stdout(Vals_27, Dsts, nil, St);
                                    false -> case (Rname =:= "rt_b_xa_try") of
                                        true -> xaire_exec_xa_try(Vals_27, Dsts, nil, St);
                                        false -> case (Rname =:= "rt_b_force") of
                                            true -> xaire_exec_force(Vals_27, Dsts, nil, St);
                                            false -> case ((Rname =:= "rt_b_vec_set") orelse (Rname =:= "rt_fbip_vec_set") orelse (Rname =:= "rt_b_put")) of
                                                true -> xaire_exec_vec_set_or_put(Rname, Vals_27, Dsts, nil, St);
                                                false -> {values, Okr_1, Rvals} = xaire_call_rt(Rname, Vals_27, St),
                                                case (Okr_1 =:= nil orelse Okr_1 =:= []) of
                                                    true -> {values, nil, Rvals};
                                                    false ->
                                                        {values, Ok2_37, Nenv_40} = xaire_bind_dsts_loop(Dsts, Rvals, Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                                                        case (Ok2_37 =:= nil orelse Ok2_37 =:= []) of
                                                            true -> {values, nil, Nenv_40};
                                                            false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_40)}
                                                        end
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
        'h.mv.call' -> case (xaire_list_len(Args) < 1) of
            true -> {values, nil, [trap, "arity", "h.mv.call expects target"]};
            false ->
                A0 = al_nth(0, Args),
                case ((al_car(A0) =:= 'imm-sym') orelse (al_car(A0) =:= 'imm-str')) of
                    true ->
                        Cname_3 = al_nth(1, A0),
                        Callee_1 = maps:get(Cname_3, Fmap, nil),
                        case (Callee_1 =:= nil orelse Callee_1 =:= []) of
                            true -> {values, nil, [trap, "user", ("h.mv.call unknown fn: " ++ Cname_3)]};
                            false ->
                                {values, Ok_32, Vals_28} = xaire_eval_ops(al_cdr(Args), Env, Mdata, Vt),
                                case (Ok_32 =:= nil orelse Ok_32 =:= []) of
                                    true -> {values, nil, Vals_28};
                                    false -> xaire_exec_call(Callee_1, Vals_28, Dsts, nil, St)
                                end
                        end;
                    false ->
                        {values, Ok_33, Vals_29} = xaire_eval_ops(Args, Env, Mdata, Vt),
                        case (Ok_33 =:= nil orelse Ok_33 =:= []) of
                            true -> {values, nil, Vals_29};
                            false -> xaire_exec_clo_call(al_car(Vals_29), al_cdr(Vals_29), Dsts, nil, St)
                        end
                end
        end;
        AlCase_9 when AlCase_9 =:= 'l.add'; AlCase_9 =:= 'l.sub'; AlCase_9 =:= 'l.mul'; AlCase_9 =:= 'l.and'; AlCase_9 =:= 'l.or'; AlCase_9 =:= 'l.xor'; AlCase_9 =:= 'l.shl'; AlCase_9 =:= 'l.shr'; AlCase_9 =:= 'l.sar'; AlCase_9 =:= 'l.sdiv'; AlCase_9 =:= 'l.udiv'; AlCase_9 =:= 'l.srem'; AlCase_9 =:= 'l.urem'; AlCase_9 =:= 'l.mulh'; AlCase_9 =:= 'l.umulh'; AlCase_9 =:= 'l.rotr32' -> case (xaire_list_len(Args) < 2) of
            true -> {values, nil, [trap, "arity", (Op ++ " expects 2 args")]};
            false ->
                W = case (is_list(Dsts) andalso Dsts =/= []) of
                    true -> xaire_type_bits(al_nth(1, al_car(Dsts)));
                    false -> 64
                end,
                {values, Ok_34, Vals_30} = xaire_eval_ops(Args, Env, Mdata, Vt),
                case (Ok_34 =:= nil orelse Ok_34 =:= []) of
                    true -> {values, nil, Vals_30};
                    false ->
                        {values, Ok1_2, Ia} = xaire_req_int(al_nth(0, Vals_30), Op),
                        case (Ok1_2 =:= nil orelse Ok1_2 =:= []) of
                            true -> {values, nil, Ia};
                            false ->
                                {values, Ok2_38, Ib} = xaire_req_int(al_nth(1, Vals_30), Op),
                                case (Ok2_38 =:= nil orelse Ok2_38 =:= []) of
                                    true -> {values, nil, Ib};
                                    false ->
                                        {values, Ok3_3, Res_18} = xaire_eval_l_int2(Op, Ia, Ib, W),
                                        case (Ok3_3 =:= nil orelse Ok3_3 =:= []) of
                                            true -> {values, nil, Res_18};
                                            false ->
                                                {values, Ok4_3, Nenv_41} = xaire_bind_dsts_loop(Dsts, [Res_18], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                                                case (Ok4_3 =:= nil orelse Ok4_3 =:= []) of
                                                    true -> {values, nil, Nenv_41};
                                                    false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_41)}
                                                end
                                        end
                                end
                        end
                end
        end;
        AlCase_10 when AlCase_10 =:= 'l.add.ovf'; AlCase_10 =:= 'l.sub.ovf'; AlCase_10 =:= 'l.mul.ovf'; AlCase_10 =:= 'l.add.c'; AlCase_10 =:= 'l.sub.c' -> case (xaire_list_len(Args) < 2) of
            true -> {values, nil, [trap, "arity", (Op ++ " expects 2 args")]};
            false ->
                {values, Ok_35, Vals_31} = xaire_eval_ops(Args, Env, Mdata, Vt),
                case (Ok_35 =:= nil orelse Ok_35 =:= []) of
                    true -> {values, nil, Vals_31};
                    false ->
                        {values, Ok1_3, Ia_1} = xaire_req_int(al_nth(0, Vals_31), Op),
                        case (Ok1_3 =:= nil orelse Ok1_3 =:= []) of
                            true -> {values, nil, Ia_1};
                            false ->
                                {values, Ok2_39, Ib_1} = xaire_req_int(al_nth(1, Vals_31), Op),
                                case (Ok2_39 =:= nil orelse Ok2_39 =:= []) of
                                    true -> {values, nil, Ib_1};
                                    false ->
                                        {values, Ok3_4, Res_19} = xaire_eval_l_ovf(Op, Ia_1, Ib_1),
                                        case (Ok3_4 =:= nil orelse Ok3_4 =:= []) of
                                            true -> {values, nil, Res_19};
                                            false ->
                                                {values, Ok4_4, Nenv_42} = xaire_bind_dsts_loop(Dsts, Res_19, Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                                                case (Ok4_4 =:= nil orelse Ok4_4 =:= []) of
                                                    true -> {values, nil, Nenv_42};
                                                    false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_42)}
                                                end
                                        end
                                end
                        end
                end
        end;
        AlCase_11 when AlCase_11 =:= 'l.not'; AlCase_11 =:= 'l.neg'; AlCase_11 =:= 'l.popcnt'; AlCase_11 =:= 'l.clz'; AlCase_11 =:= 'l.ctz'; AlCase_11 =:= 'l.bswap' -> case (xaire_list_len(Args) < 1) of
            true -> {values, nil, [trap, "arity", (Op ++ " expects 1 arg")]};
            false ->
                W_1 = case (is_list(Dsts) andalso Dsts =/= []) of
                    true -> xaire_type_bits(al_nth(1, al_car(Dsts)));
                    false -> 64
                end,
                {values, Ok_36, Vals_32} = xaire_eval_ops(Args, Env, Mdata, Vt),
                case (Ok_36 =:= nil orelse Ok_36 =:= []) of
                    true -> {values, nil, Vals_32};
                    false ->
                        {values, Ok1_4, A} = xaire_req_int(al_nth(0, Vals_32), Op),
                        case (Ok1_4 =:= nil orelse Ok1_4 =:= []) of
                            true -> {values, nil, A};
                            false ->
                                Rv_1 = case (Op =:= "l.not") of
                                    true -> xaire_int_wrap(xaire_u64_not(A, W_1), W_1);
                                    false -> case (Op =:= "l.neg") of
                                        true -> xaire_int_wrap((0 - A), W_1);
                                        false -> case (Op =:= "l.popcnt") of
                                            true -> xaire_popcnt(A, W_1);
                                            false -> case (Op =:= "l.clz") of
                                                true -> xaire_clz64(A);
                                                false -> case (Op =:= "l.ctz") of
                                                    true -> xaire_ctz64(A);
                                                    false -> xaire_bswap(A, W_1)
                                                end
                                            end
                                        end
                                    end
                                end,
                                Res_20 = xaire_mk_int_typed(
                                    Rv_1,
                                    case (is_list(Dsts) andalso Dsts =/= []) of
                                        true -> al_nth(1, al_car(Dsts));
                                        false -> "i64"
                                    end
                                ),
                                {values, Ok2_40, Nenv_43} = xaire_bind_dsts_loop(Dsts, [Res_20], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                                case (Ok2_40 =:= nil orelse Ok2_40 =:= []) of
                                    true -> {values, nil, Nenv_43};
                                    false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_43)}
                                end
                        end
                end
        end;
        AlCase_12 when AlCase_12 =:= 'l.eq'; AlCase_12 =:= 'l.ne'; AlCase_12 =:= 'l.lt'; AlCase_12 =:= 'l.le'; AlCase_12 =:= 'l.gt'; AlCase_12 =:= 'l.ge'; AlCase_12 =:= 'l.ult'; AlCase_12 =:= 'l.ule'; AlCase_12 =:= 'l.ugt'; AlCase_12 =:= 'l.uge' -> case (xaire_list_len(Args) < 2) of
            true -> {values, nil, [trap, "arity", (Op ++ " expects 2 args")]};
            false ->
                {values, Ok_37, Vals_33} = xaire_eval_ops(Args, Env, Mdata, Vt),
                case (Ok_37 =:= nil orelse Ok_37 =:= []) of
                    true -> {values, nil, Vals_33};
                    false ->
                        {values, Ok1_5, Ia_2} = xaire_req_int(al_nth(0, Vals_33), Op),
                        case (Ok1_5 =:= nil orelse Ok1_5 =:= []) of
                            true -> {values, nil, Ia_2};
                            false ->
                                {values, Ok2_41, Ib_2} = xaire_req_int(al_nth(1, Vals_33), Op),
                                case (Ok2_41 =:= nil orelse Ok2_41 =:= []) of
                                    true -> {values, nil, Ib_2};
                                    false ->
                                        Res_21 = xaire_eval_l_cmp(Op, Ia_2, Ib_2),
                                        {values, Ok3_5, Nenv_44} = xaire_bind_dsts_loop(Dsts, [Res_21], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                                        case (Ok3_5 =:= nil orelse Ok3_5 =:= []) of
                                            true -> {values, nil, Nenv_44};
                                            false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_44)}
                                        end
                                end
                        end
                end
        end;
        'l.select' -> case (xaire_list_len(Args) < 3) of
            true -> {values, nil, [trap, "arity", "l.select expects 3 args"]};
            false ->
                {values, Ok_38, Vals_34} = xaire_eval_ops(Args, Env, Mdata, Vt),
                case (Ok_38 =:= nil orelse Ok_38 =:= []) of
                    true -> {values, nil, Vals_34};
                    false ->
                        Res_22 = case al_truthy(xaire_b1_true_p(al_nth(0, Vals_34))) of
                            true -> al_nth(1, Vals_34);
                            false -> al_nth(2, Vals_34)
                        end,
                        {values, Ok2_42, Nenv_45} = xaire_bind_dsts_loop(Dsts, [Res_22], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                        case (Ok2_42 =:= nil orelse Ok2_42 =:= []) of
                            true -> {values, nil, Nenv_45};
                            false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_45)}
                        end
                end
        end;
        AlCase_13 when AlCase_13 =:= 'l.zext'; AlCase_13 =:= 'l.sext'; AlCase_13 =:= 'l.trunc' -> Dty = case (is_list(Dsts) andalso Dsts =/= []) of
            true -> al_nth(1, al_car(Dsts));
            false -> "i64"
        end,
        Mr = xaire_extract_mty_and_rest(Args, Dty),
        Mty = al_car(Mr),
        Rem_1 = al_cdr(Mr),
        case (xaire_list_len(Rem_1) < 1) of
            true -> {values, nil, [trap, "arity", (Op ++ " expects 1 operand")]};
            false ->
                Sty = xaire_op_val_type(al_car(Rem_1), Vt),
                {values, Ok_39, Vals_35} = xaire_eval_ops(Rem_1, Env, Mdata, Vt),
                case (Ok_39 =:= nil orelse Ok_39 =:= []) of
                    true -> {values, nil, Vals_35};
                    false ->
                        {values, Ok1_6, Raw} = xaire_req_int(al_nth(0, Vals_35), Op),
                        case (Ok1_6 =:= nil orelse Ok1_6 =:= []) of
                            true -> {values, nil, Raw};
                            false ->
                                Sw = xaire_type_bits(Sty),
                                Dw = xaire_type_bits(Mty),
                                Rv_2 = case (Op =:= "l.zext") of
                                    true -> xaire_int_wrap(xaire_uwrap(Raw, Sw), Dw);
                                    false -> case (Op =:= "l.sext") of
                                        true -> xaire_int_wrap(xaire_int_wrap(Raw, Sw), Dw);
                                        false -> xaire_int_wrap(xaire_uwrap(Raw, Dw), Dw)
                                    end
                                end,
                                Res_23 = xaire_mk_int_typed(Rv_2, Mty),
                                {values, Ok2_43, Nenv_46} = xaire_bind_dsts_loop(Dsts, [Res_23], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                                case (Ok2_43 =:= nil orelse Ok2_43 =:= []) of
                                    true -> {values, nil, Nenv_46};
                                    false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_46)}
                                end
                        end
                end
        end;
        'l.bitcast' -> Dty_1 = case (is_list(Dsts) andalso Dsts =/= []) of
            true -> al_nth(1, al_car(Dsts));
            false -> "i64"
        end,
        Mr_1 = xaire_extract_mty_and_rest(Args, Dty_1),
        Mty_1 = al_car(Mr_1),
        Rem_2 = al_cdr(Mr_1),
        case (xaire_list_len(Rem_2) < 1) of
            true -> {values, nil, [trap, "arity", "l.bitcast expects 1 operand"]};
            false ->
                Sty_1 = xaire_op_val_type(al_car(Rem_2), Vt),
                {values, Ok_40, Vals_36} = xaire_eval_ops(Rem_2, Env, Mdata, Vt),
                case (Ok_40 =:= nil orelse Ok_40 =:= []) of
                    true -> {values, nil, Vals_36};
                    false ->
                        V0_1 = al_nth(0, Vals_36),
                        {values, Okr_2, Res_24} = case ((Mty_1 =:= "f64") andalso
                            ((Sty_1 =:= "i64") orelse al_truthy(xaire_tag_head_p(V0_1, 'xaire-i64')))) of
                            true -> {values, Oki_8, Iv_2} = xaire_req_int(V0_1, Op),
                            case (Oki_8 =:= nil orelse Oki_8 =:= []) of
                                true -> {values, nil, Iv_2};
                                false -> {values, true, xaire_mk_f64(xaire_bits_to_f64(Iv_2))}
                            end;
                            false -> case ((Mty_1 =:= "i64") andalso
                                ((Sty_1 =:= "f64") orelse al_truthy(xaire_tag_head_p(V0_1, 'xaire-f64')))) of
                                true -> {values, Okf, Fv_3} = xaire_req_f64(V0_1, Op),
                                case (Okf =:= nil orelse Okf =:= []) of
                                    true -> {values, nil, Fv_3};
                                    false -> {values, true, xaire_mk_i64(xaire_f64_to_bits(Fv_3))}
                                end;
                                false -> case ((Mty_1 =:= "f32") andalso
                                    ((Sty_1 =:= "i32") orelse al_truthy(xaire_tag_head_p(V0_1, 'xaire-i64')))) of
                                    true -> {values, Oki_9, Iv_3} = xaire_req_int(V0_1, Op),
                                    case (Oki_9 =:= nil orelse Oki_9 =:= []) of
                                        true -> {values, nil, Iv_3};
                                        false -> {values, true, xaire_mk_f64(xaire_bits32_to_f64(Iv_3))}
                                    end;
                                    false -> case ((Mty_1 =:= "i32") andalso
                                        ((Sty_1 =:= "f32") orelse al_truthy(xaire_tag_head_p(V0_1, 'xaire-f64')))) of
                                        true -> {values, Okf_1, Fv_4} = xaire_req_f64(V0_1, Op),
                                        case (Okf_1 =:= nil orelse Okf_1 =:= []) of
                                            true -> {values, nil, Fv_4};
                                            false -> {values, true, xaire_mk_int_typed(xaire_f64_to_bits32(Fv_4), "i32")}
                                        end;
                                        false -> case ((Mty_1 =:= "ptr") andalso
                                            ((Sty_1 =:= "i64") orelse al_truthy(xaire_tag_head_p(V0_1, 'xaire-i64')))) of
                                            true -> {values, Oki_10, Iv_4} = xaire_req_int(V0_1, Op),
                                            case (Oki_10 =:= nil orelse Oki_10 =:= []) of
                                                true -> {values, nil, Iv_4};
                                                false -> {values, true, xaire_mk_ptr(Iv_4)}
                                            end;
                                            false -> case ((Mty_1 =:= "i64") andalso
                                                ((Sty_1 =:= "ptr") orelse al_truthy(xaire_tag_head_p(V0_1, 'xaire-ptr')))) of
                                                true -> {values, Oki_11, Iv_5} = xaire_req_int(V0_1, Op),
                                                case (Oki_11 =:= nil orelse Oki_11 =:= []) of
                                                    true -> {values, nil, Iv_5};
                                                    false -> {values, true, xaire_mk_i64(Iv_5)}
                                                end;
                                                false -> case ((Mty_1 =:= "i64") andalso ((Sty_1 =:= "val") orelse (not al_truthy(xaire_raw_p(V0_1))))) of
                                                    true -> {values, Okd_15, Dv_9} = xaire_deref(V0_1, Dgen),
                                                    case (Okd_15 =:= nil orelse Okd_15 =:= []) of
                                                        true -> {values, nil, Dv_9};
                                                        false -> {values, true, xaire_mk_i64(xaire_val_to_word64(Dv_9))}
                                                    end;
                                                    false -> case ((Mty_1 =:= "val") andalso
                                                        ((Sty_1 =:= "i64") orelse
                                                            al_truthy(xaire_tag_head_p(V0_1, 'xaire-i64')) orelse
                                                            al_truthy(xaire_tag_head_p(V0_1, 'xaire-ptr')))) of
                                                        true -> {values, Oki_12, Iv_6} = xaire_req_int(V0_1, Op),
                                                        case (Oki_12 =:= nil orelse Oki_12 =:= []) of
                                                            true -> {values, nil, Iv_6};
                                                            false -> {values, true, xaire_word64_to_val(xaire_uwrap(Iv_6, 64))}
                                                        end;
                                                        false -> {values, true, V0_1}
                                                    end
                                                end
                                            end
                                        end
                                    end
                                end
                            end
                        end,
                        case (Okr_2 =:= nil orelse Okr_2 =:= []) of
                            true -> {values, nil, Res_24};
                            false ->
                                {values, Ok2_44, Nenv_47} = xaire_bind_dsts_loop(Dsts, [Res_24], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                                case (Ok2_44 =:= nil orelse Ok2_44 =:= []) of
                                    true -> {values, nil, Nenv_47};
                                    false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_47)}
                                end
                        end
                end
        end;
        'l.val.bits' -> case (xaire_list_len(Args) < 1) of
            true -> {values, nil, [trap, "arity", "l.val.bits expects 1 operand"]};
            false ->
                {values, Ok_41, Vals_37} = xaire_eval_ops(Args, Env, Mdata, Vt),
                case (Ok_41 =:= nil orelse Ok_41 =:= []) of
                    true -> {values, nil, Vals_37};
                    false ->
                        {values, Okd_16, Dv_10} = xaire_deref(al_nth(0, Vals_37), Dgen),
                        case (Okd_16 =:= nil orelse Okd_16 =:= []) of
                            true -> {values, nil, Dv_10};
                            false ->
                                W64 = case (al_truthy(xaire_tag_head_p(Dv_10, 'xaire-href')) orelse
                                    al_truthy(xaire_tag_head_p(Dv_10, 'xaire-ptr')) orelse
                                    al_truthy(xaire_tag_head_p(Dv_10, 'xaire-i64')) orelse
                                    al_truthy(xaire_tag_head_p(Dv_10, 'xaire-f64')) orelse
                                    al_truthy(xaire_tag_head_p(Dv_10, 'xaire-b1')) orelse
                                    (Dv_10 =:= nil orelse Dv_10 =:= []) orelse
                                    (Dv_10 =:= true) orelse
                                    al_truthy(xaire_fixnum_p(Dv_10))) of
                                    true -> xaire_val_to_word64(Dv_10);
                                    false -> case is_number(Dv_10) of
                                        true -> ((xaire_str_hash56(("B:" ++ al_str(Dv_10))) * 8) + 6);
                                        false -> case is_atom(Dv_10) of
                                            true -> ((xaire_str_hash56(("S:" ++ symbol_to_string(Dv_10))) * 8) + 3);
                                            false -> case is_list(Dv_10) of
                                                true -> ((xaire_str_hash56(("T:" ++ Dv_10)) * 8) + 2);
                                                false -> case al_truthy(xaire_tag_head_p(Dv_10, 'xaire-clo')) of
                                                    true -> ((xaire_str_hash56(("C:" ++ format_sexp(Dv_10))) * 8) + 4);
                                                    false -> case al_truthy(xaire_tag_head_p(Dv_10, 'xaire-hamt-fallback')) of
                                                        true -> 341;
                                                        false -> case is_float(Dv_10) of
                                                            true -> ((xaire_str_hash56(("F:" ++ al_str(xaire_f64_to_bits(Dv_10)))) * 8) + 5);
                                                            false -> case ((is_list(Dv_10) andalso Dv_10 =/= []) andalso
                                                                (not al_truthy(xaire_raw_p(Dv_10))) andalso
                                                                (not al_truthy(xaire_special_val_p(Dv_10)))) of
                                                                true -> ((xaire_str_hash56(("P:" ++ xaire_format_val(Dv_10))) * 8) + 1);
                                                                false -> {values, Okt, Tg} = xaire_val_tag(Dv_10, Dgen, Mem),
                                                                case (al_truthy(Okt) andalso is_number(Tg) andalso (Tg >= 1) andalso (Tg =< 6)) of
                                                                    true -> ((xaire_str_hash56(("V:" ++ xaire_format_val(Dv_10))) * 8) + Tg);
                                                                    false -> 0
                                                                end
                                                            end
                                                        end
                                                    end
                                                end
                                            end
                                        end
                                    end
                                end,
                                {values, Ok2_45, Nenv_48} = xaire_bind_dsts_loop(Dsts, [xaire_mk_i64(W64)], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                                case (Ok2_45 =:= nil orelse Ok2_45 =:= []) of
                                    true -> {values, nil, Nenv_48};
                                    false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_48)}
                                end
                        end
                end
        end;
        'l.fix.word' -> case (xaire_list_len(Args) < 1) of
            true -> {values, nil, [trap, "arity", "l.fix.word expects 1 operand"]};
            false ->
                {values, Ok_42, Vals_38} = xaire_eval_ops(Args, Env, Mdata, Vt),
                case (Ok_42 =:= nil orelse Ok_42 =:= []) of
                    true -> {values, nil, Vals_38};
                    false ->
                        {values, Oki_13, W_2} = xaire_req_int(al_nth(0, Vals_38), Op),
                        case (Oki_13 =:= nil orelse Oki_13 =:= []) of
                            true -> {values, nil, W_2};
                            false ->
                                {values, Ok2_46, Nenv_49} = xaire_bind_dsts_loop(Dsts, [xaire_fix_word_to_val(W_2)], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                                case (Ok2_46 =:= nil orelse Ok2_46 =:= []) of
                                    true -> {values, nil, Nenv_49};
                                    false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_49)}
                                end
                        end
                end
        end;
        AlCase_14 when AlCase_14 =:= 'l.fadd'; AlCase_14 =:= 'l.fsub'; AlCase_14 =:= 'l.fmul'; AlCase_14 =:= 'l.fdiv'; AlCase_14 =:= 'l.fsqrt'; AlCase_14 =:= 'l.fma'; AlCase_14 =:= 'l.cvt.i64.f64'; AlCase_14 =:= 'l.cvt.f64.i64'; AlCase_14 =:= 'l.cvt.f32.f64'; AlCase_14 =:= 'l.cvt.f64.f32' -> D0ty = case (is_list(Dsts) andalso Dsts =/= []) of
            true -> al_nth(1, al_car(Dsts));
            false -> "f64"
        end,
        {values, Ok_43, Vals_39} = xaire_eval_ops(Args, Env, Mdata, Vt),
        case (Ok_43 =:= nil orelse Ok_43 =:= []) of
            true -> {values, nil, Vals_39};
            false ->
                {values, Ok3_6, Res_25} = xaire_eval_l_float(Op, Vals_39, D0ty),
                case (Ok3_6 =:= nil orelse Ok3_6 =:= []) of
                    true -> {values, nil, Res_25};
                    false ->
                        {values, Ok4_5, Nenv_50} = xaire_bind_dsts_loop(Dsts, [Res_25], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                        case (Ok4_5 =:= nil orelse Ok4_5 =:= []) of
                            true -> {values, nil, Nenv_50};
                            false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_50)}
                        end
                end
        end;
        'l.fcmp' -> HasP = ((is_list(Args) andalso Args =/= []) andalso (al_car(al_car(Args)) =:= 'imm-sym')),
        Pred = case al_truthy(HasP) of
            true -> al_nth(1, al_car(Args));
            false -> "eq"
        end,
        Rem_3 = case al_truthy(HasP) of
            true -> al_cdr(Args);
            false -> Args
        end,
        case (xaire_list_len(Rem_3) < 2) of
            true -> {values, nil, [trap, "arity", "l.fcmp expects 2 float args"]};
            false ->
                {values, Ok_44, Vals_40} = xaire_eval_ops(Rem_3, Env, Mdata, Vt),
                case (Ok_44 =:= nil orelse Ok_44 =:= []) of
                    true -> {values, nil, Vals_40};
                    false ->
                        {values, Ok1_7, Fa} = xaire_req_f64(al_nth(0, Vals_40), Op),
                        case (Ok1_7 =:= nil orelse Ok1_7 =:= []) of
                            true -> {values, nil, Fa};
                            false ->
                                {values, Ok2_47, Fb} = xaire_req_f64(al_nth(1, Vals_40), Op),
                                case (Ok2_47 =:= nil orelse Ok2_47 =:= []) of
                                    true -> {values, nil, Fb};
                                    false ->
                                        Res_26 = xaire_mk_b1(xaire_fcmp(Pred, Fa, Fb)),
                                        {values, Ok3_7, Nenv_51} = xaire_bind_dsts_loop(Dsts, [Res_26], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                                        case (Ok3_7 =:= nil orelse Ok3_7 =:= []) of
                                            true -> {values, nil, Nenv_51};
                                            false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_51)}
                                        end
                                end
                        end
                end
        end;
        'l.cycles' -> {values, Ok2_48, Nenv_52} = xaire_bind_dsts_loop(
            Dsts,
            [xaire_mk_i64(xaire_st_cyc(St))],
            Env,
            Facts,
            Chkf,
            Dgen,
            Mem,
            al_nth(1, Fn)
        ),
        case (Ok2_48 =:= nil orelse Ok2_48 =:= []) of
            true -> {values, nil, Nenv_52};
            false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_52)}
        end;
        'l.clo.self' -> Cclo = xaire_st_cur_clo(St),
        case (Cclo =:= nil orelse Cclo =:= []) of
            true -> {values, nil, [trap, "type", "l.clo.self called outside closure invocation"]};
            false ->
                {values, Ok2_49, Nenv_53} = xaire_bind_dsts_loop(Dsts, [Cclo], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                case (Ok2_49 =:= nil orelse Ok2_49 =:= []) of
                    true -> {values, nil, Nenv_53};
                    false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_53)}
                end
        end;
        'l.cpu.has' -> case ((xaire_list_len(Args) < 1) orelse al_null(al_nth(1, al_nth(0, Args)))) of
            true -> {values, nil, [trap, "arity", "l.cpu.has expects feature name"]};
            false ->
                Feat = al_nth(1, al_nth(0, Args)),
                {values, Ok2_50, Nenv_54} = xaire_bind_dsts_loop(
                    Dsts,
                    [xaire_mk_b1(xaire_cpu_has_p(Feat))],
                    Env,
                    Facts,
                    Chkf,
                    Dgen,
                    Mem,
                    al_nth(1, Fn)
                ),
                case (Ok2_50 =:= nil orelse Ok2_50 =:= []) of
                    true -> {values, nil, Nenv_54};
                    false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_54)}
                end
        end;
        'l.ptr.to.i64' -> case (xaire_list_len(Args) < 1) of
            true -> {values, nil, [trap, "arity", "l.ptr.to.i64 expects 1 operand"]};
            false ->
                {values, Ok_45, Vals_41} = xaire_eval_ops(Args, Env, Mdata, Vt),
                case (Ok_45 =:= nil orelse Ok_45 =:= []) of
                    true -> {values, nil, Vals_41};
                    false ->
                        {values, Oki_14, Iv_7} = xaire_req_int(al_nth(0, Vals_41), Op),
                        case (Oki_14 =:= nil orelse Oki_14 =:= []) of
                            true -> {values, nil, Iv_7};
                            false ->
                                {values, Ok2_51, Nenv_55} = xaire_bind_dsts_loop(Dsts, [xaire_mk_i64(Iv_7)], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                                case (Ok2_51 =:= nil orelse Ok2_51 =:= []) of
                                    true -> {values, nil, Nenv_55};
                                    false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_55)}
                                end
                        end
                end
        end;
        'l.i64.to.ptr' -> case (xaire_list_len(Args) < 1) of
            true -> {values, nil, [trap, "arity", "l.i64.to.ptr expects 1 operand"]};
            false ->
                {values, Ok_46, Vals_42} = xaire_eval_ops(Args, Env, Mdata, Vt),
                case (Ok_46 =:= nil orelse Ok_46 =:= []) of
                    true -> {values, nil, Vals_42};
                    false ->
                        {values, Oki_15, Iv_8} = xaire_req_int(al_nth(0, Vals_42), Op),
                        case (Oki_15 =:= nil orelse Oki_15 =:= []) of
                            true -> {values, nil, Iv_8};
                            false ->
                                {values, Ok2_52, Nenv_56} = xaire_bind_dsts_loop(Dsts, [xaire_mk_ptr(Iv_8)], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                                case (Ok2_52 =:= nil orelse Ok2_52 =:= []) of
                                    true -> {values, nil, Nenv_56};
                                    false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_56)}
                                end
                        end
                end
        end;
        'l.ptr.add' -> case (xaire_list_len(Args) < 2) of
            true -> {values, nil, [trap, "arity", "l.ptr.add expects 2 operands"]};
            false ->
                {values, Ok_47, Vals_43} = xaire_eval_ops(Args, Env, Mdata, Vt),
                case (Ok_47 =:= nil orelse Ok_47 =:= []) of
                    true -> {values, nil, Vals_43};
                    false ->
                        {values, Okb, B} = xaire_req_int(al_nth(0, Vals_43), Op),
                        case (Okb =:= nil orelse Okb =:= []) of
                            true -> {values, nil, B};
                            false ->
                                {values, Oko, Off} = xaire_req_int(al_nth(1, Vals_43), Op),
                                case (Oko =:= nil orelse Oko =:= []) of
                                    true -> {values, nil, Off};
                                    false ->
                                        {values, Ok2_53, Nenv_57} = xaire_bind_dsts_loop(Dsts, [xaire_mk_ptr((B + Off))], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                                        case (Ok2_53 =:= nil orelse Ok2_53 =:= []) of
                                            true -> {values, nil, Nenv_57};
                                            false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_57)}
                                        end
                                end
                        end
                end
        end;
        'l.val.from.i64' -> case (xaire_list_len(Args) < 1) of
            true -> {values, nil, [trap, "arity", "l.val.from.i64 expects 1 operand"]};
            false ->
                {values, Ok_48, Vals_44} = xaire_eval_ops(Args, Env, Mdata, Vt),
                case (Ok_48 =:= nil orelse Ok_48 =:= []) of
                    true -> {values, nil, Vals_44};
                    false ->
                        {values, Oki_16, W_3} = xaire_req_int(al_nth(0, Vals_44), Op),
                        case (Oki_16 =:= nil orelse Oki_16 =:= []) of
                            true -> {values, nil, W_3};
                            false ->
                                {values, Ok2_54, Nenv_58} = xaire_bind_dsts_loop(
                                    Dsts,
                                    [xaire_word64_to_val(xaire_uwrap(W_3, 64))],
                                    Env,
                                    Facts,
                                    Chkf,
                                    Dgen,
                                    Mem,
                                    al_nth(1, Fn)
                                ),
                                case (Ok2_54 =:= nil orelse Ok2_54 =:= []) of
                                    true -> {values, nil, Nenv_58};
                                    false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_58)}
                                end
                        end
                end
        end;
        'l.hp.get' -> {values, Ok2_55, Nenv_59} = xaire_bind_dsts_loop(
            Dsts,
            [xaire_mk_i64(xaire_st_hp(St))],
            Env,
            Facts,
            Chkf,
            Dgen,
            Mem,
            al_nth(1, Fn)
        ),
        case (Ok2_55 =:= nil orelse Ok2_55 =:= []) of
            true -> {values, nil, Nenv_59};
            false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_59)}
        end;
        'l.hp.set' -> case (xaire_list_len(Args) < 1) of
            true -> {values, nil, [trap, "arity", "l.hp.set expects 1 operand"]};
            false ->
                {values, Ok_49, Vals_45} = xaire_eval_ops(Args, Env, Mdata, Vt),
                case (Ok_49 =:= nil orelse Ok_49 =:= []) of
                    true -> {values, nil, Vals_45};
                    false ->
                        {values, Oki_17, Nhp_1} = xaire_req_int(al_nth(0, Vals_45), Op),
                        case (Oki_17 =:= nil orelse Oki_17 =:= []) of
                            true -> {values, nil, Nhp_1};
                            false ->
                                {values, true, xaire_st_with_mem(
    St,
    al_wrap((Pc + 1)),
    Env,
    xaire_st_agen(St),
    Mem,
    xaire_uwrap(Nhp_1, 64),
    xaire_st_tc(St),
    1,
    xaire_st_asize(St)
)}
                        end
                end
        end;
        'l.hl.get' -> Tc = xaire_st_tc(St),
        Hl0 = maps:get(-1, Tc, nil),
        Hl = case is_number(Hl0) of
            true -> Hl0;
            false ->
                Ne = maps:get(24, Tc, nil),
                case is_number(Ne) of
                    true -> Ne;
                    false -> 268500992
                end
        end,
        {values, Ok2_56, Nenv_60} = xaire_bind_dsts_loop(Dsts, [xaire_mk_i64(Hl)], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
        case (Ok2_56 =:= nil orelse Ok2_56 =:= []) of
            true -> {values, nil, Nenv_60};
            false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_60)}
        end;
        'l.hl.set' -> case (xaire_list_len(Args) < 1) of
            true -> {values, nil, [trap, "arity", "l.hl.set expects 1 operand"]};
            false ->
                {values, Ok_50, Vals_46} = xaire_eval_ops(Args, Env, Mdata, Vt),
                case (Ok_50 =:= nil orelse Ok_50 =:= []) of
                    true -> {values, nil, Vals_46};
                    false ->
                        {values, Oki_18, Nhl} = xaire_req_int(al_nth(0, Vals_46), Op),
                        case (Oki_18 =:= nil orelse Oki_18 =:= []) of
                            true -> {values, nil, Nhl};
                            false ->
                                Ntc = al_put(xaire_st_tc(St), -1, xaire_uwrap(Nhl, 64)),
                                {values, true, xaire_st_with_mem(
    St,
    al_wrap((Pc + 1)),
    Env,
    xaire_st_agen(St),
    Mem,
    xaire_st_hp(St),
    Ntc,
    1,
    xaire_st_asize(St)
)}
                        end
                end
        end;
        'l.fp.get' -> Fp = (140737488355328 - ((1 + xaire_st_cfid(St)) * 64)),
        {values, Ok2_57, Nenv_61} = xaire_bind_dsts_loop(Dsts, [xaire_mk_i64(Fp)], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
        case (Ok2_57 =:= nil orelse Ok2_57 =:= []) of
            true -> {values, nil, Nenv_61};
            false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_61)}
        end;
        'l.sym.addr' -> case ((xaire_list_len(Args) < 1) orelse
            (not (al_car(al_nth(0, Args)) =:= 'imm-sym')) orelse
            (not is_list(al_nth(1, al_nth(0, Args))))) of
            true -> {values, nil, [trap, "arity", "l.sym.addr expects (sym LABEL)"]};
            false ->
                Sname = al_nth(1, al_nth(0, Args)),
                Addr_3 = (4194304 + (xaire_str_hash56(("SYM:" ++ Sname)) * 8)),
                {values, Ok2_58, Nenv_62} = xaire_bind_dsts_loop(Dsts, [xaire_mk_i64(Addr_3)], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                case (Ok2_58 =:= nil orelse Ok2_58 =:= []) of
                    true -> {values, nil, Nenv_62};
                    false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_62)}
                end
        end;
        'l.alloca' -> case (xaire_list_len(Args) < 1) of
            true -> {values, nil, [trap, "arity", "l.alloca expects 1 operand"]};
            false ->
                A0_1 = al_nth(0, Args),
                case (not (al_car(A0_1) =:= 'imm-i')) of
                    true -> {values, nil, [trap, "type", "l.alloca expects immediate integer size"]};
                    false ->
                        Sz = al_nth(1, A0_1),
                        case ((not is_number(Sz)) orelse is_float(Sz) orelse (Sz < 1) orelse (Sz > 65536)) of
                            true -> {values, nil, [trap, "bounds", "l.alloca size must be in 1..65536"]};
                            false -> case ((xaire_st_fuel(St) - 1) < 0) of
                                true -> {values, nil, [trap, "fuel", "l.alloca fuel limit exhausted"]};
                                false -> Asz = (al_div((Sz + 15), 16) * 16),
                                Tc_1 = xaire_st_tc(St),
                                Base = al_map_get_or(Tc_1, -2, 536870912),
                                Nsp = (Base + Asz),
                                M1 = xaire_zero_mem_loop(Mem, Base, 0, Asz),
                                Ntc_1 = al_put(Tc_1, -2, Nsp),
                                Res_27 = xaire_mk_ptr(Base),
                                {values, Ok2_59, Nenv_63} = xaire_bind_dsts_loop(Dsts, [Res_27], Env, Facts, Chkf, Dgen, M1, al_nth(1, Fn)),
                                case (Ok2_59 =:= nil orelse Ok2_59 =:= []) of
                                    true -> {values, nil, Nenv_63};
                                    false ->
                                        {values, true, xaire_st_with_mem(
    St,
    al_wrap((Pc + 1)),
    Nenv_63,
    xaire_st_agen(St),
    M1,
    xaire_st_hp(St),
    Ntc_1,
    1,
    xaire_st_asize(St)
)}
                                end
                            end
                        end
                end
        end;
        'l.icache.flush' -> case (xaire_list_len(Args) < 2) of
            true -> {values, nil, [trap, "arity", "l.icache.flush expects 2 operands"]};
            false ->
                {values, Ok_51, Vals_47} = xaire_eval_ops(Args, Env, Mdata, Vt),
                case (Ok_51 =:= nil orelse Ok_51 =:= []) of
                    true -> {values, nil, Vals_47};
                    false ->
                        {values, Ok0, _B} = xaire_req_int(al_nth(0, Vals_47), Op),
                        case (Ok0 =:= nil orelse Ok0 =:= []) of
                            true -> {values, nil, _B};
                            false ->
                                {values, Ok1_8, _L} = xaire_req_int(al_nth(1, Vals_47), Op),
                                case (Ok1_8 =:= nil orelse Ok1_8 =:= []) of
                                    true -> {values, nil, _L};
                                    false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Env)}
                                end
                        end
                end
        end;
        AlCase_15 when AlCase_15 =:= 'l.fence'; AlCase_15 =:= 'l.spin-hint' -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Env)};
        'l.sys' -> Sname_1 = case ((is_list(Args) andalso Args =/= []) andalso is_list(al_nth(1, al_nth(0, Args)))) of
            true -> al_nth(1, al_nth(0, Args));
            false -> ""
        end,
        {values, nil, [trap, "cap", ("l.sys syscall not permitted in interpreter: " ++ Sname_1)]};
        AlCase_16 when AlCase_16 =:= 'l.alloc'; AlCase_16 =:= 'l.alloc.fill'; AlCase_16 =:= 'l.tag'; AlCase_16 =:= 'l.addr'; AlCase_16 =:= 'l.load'; AlCase_16 =:= 'l.load.imm'; AlCase_16 =:= 'l.load.vol'; AlCase_16 =:= 'l.store'; AlCase_16 =:= 'l.loadx'; AlCase_16 =:= 'l.storex'; AlCase_16 =:= 'l.store.wb'; AlCase_16 =:= 'l.memcpy'; AlCase_16 =:= 'l.memset'; AlCase_16 =:= 'l.tc.load'; AlCase_16 =:= 'l.tc.store'; AlCase_16 =:= 'l.load.acq'; AlCase_16 =:= 'l.load.sc'; AlCase_16 =:= 'l.store.rel'; AlCase_16 =:= 'l.store.sc'; AlCase_16 =:= 'l.cas'; AlCase_16 =:= 'l.xchg'; AlCase_16 =:= 'l.xadd' -> xaire_eval_l_mem(Inst, St);
        AlCase_17 when AlCase_17 =:= 'v.load'; AlCase_17 =:= 'v.store'; AlCase_17 =:= 'v.add'; AlCase_17 =:= 'v.mul'; AlCase_17 =:= 'v.fma'; AlCase_17 =:= 'v.broadcast'; AlCase_17 =:= 'v.cmpeq'; AlCase_17 =:= 'v.movemask'; AlCase_17 =:= 'v.reduce'; AlCase_17 =:= 'v.or'; AlCase_17 =:= 'v.widen'; AlCase_17 =:= 'v.extract'; AlCase_17 =:= 'v.zeroupper' -> xaire_eval_simd(Inst, St);
        _ -> {values, nil, [trap, "user", ("unsupported instruction: " ++ Op)]}
    end.

%% Truncates excess multi-value results or pads missing slots with `nil` to match an exact target arity.
% -spec xaire_fit_mv_vals(xaae_any_list(), integer(), xaae_any_list()) -> xaae_any_list().
xaire_fit_mv_vals(Xs, N, Acc) ->
    case (N =< 0) of
        true -> lists:reverse(Acc);
        false -> case (Xs =:= nil orelse Xs =:= []) of
            true -> xaire_fit_mv_vals(nil, (N - 1), al_cons(nil, Acc));
            false -> xaire_fit_mv_vals(al_cdr(Xs), (N - 1), al_cons(al_car(Xs), Acc))
        end
    end.

%% Pops any arenas owned by a returning call frame and marks their generations dead in `dead-gens`.
% -spec xaire_drop_arenas_for_frame(xaae_arena_stack(), xaae_gen_set(), integer()) -> {xaae_arena_stack(), xaae_gen_set()}.
xaire_drop_arenas_for_frame(Astk, Dgen, Cfid) ->
    case ((is_list(Astk) andalso Astk =/= []) andalso (al_cdr(al_car(Astk)) == Cfid)) of
        true -> xaire_drop_arenas_for_frame(al_cdr(Astk), al_put(Dgen, al_car(al_car(Astk)), true), Cfid);
        false -> al_cons(Astk, Dgen)
    end.

%% Resolves a `catch-result-count` attribute (literal count, prior `call`, `handler`, or `join`) for exact MV propagation.
% -spec xaire_result_count_attr(xaae_any_list(), xaae_any_list(), xaae_env_map()) -> any().
xaire_result_count_attr(Attrs, Args, Env) ->
    case (Attrs =:= nil orelse Attrs =:= []) of
        true -> nil;
        false ->
            A = al_car(Attrs),
            case (al_car(A) =:= "catch-result-count") of
                true ->
                    V = al_nth(1, A),
                    case (is_number(V) andalso (not is_float(V)) andalso (V >= 0) andalso (V =< 8)) of
                        true -> V;
                        false -> case ((V =:= "call") andalso
                            (is_list(Args) andalso Args =/= []) andalso
                            (al_car(al_car(Args)) =:= var)) of
                            true -> xaire_read_result_count(Env, 'xaire-call-results', al_nth(1, al_car(Args)));
                            false -> case ((is_list(V) andalso V =/= []) andalso al_pairp(al_cdr(V)) andalso is_list(al_nth(1, V))) of
                                true -> case (al_car(V) =:= "handler") of
                                    true -> xaire_read_result_count(Env, 'xaire-catch-results', al_nth(1, V));
                                    false -> case (al_car(V) =:= "join") of
                                        true -> xaire_read_result_count(Env, 'xaire-join-results', al_nth(1, V));
                                        false -> nil
                                    end
                                end;
                                false -> nil
                            end
                        end
                    end;
                false -> xaire_result_count_attr(al_cdr(Attrs), Args, Env)
            end
    end.

%% Slices a returned value list down to the dynamic result count when fewer values were produced than static slots.
% -spec xaire_take_result_count(xaae_any_list(), any()) -> xaae_any_list().
xaire_take_result_count(Vals, Count) ->
    N = xaire_list_len(Vals),
    case ((Count =:= nil orelse Count =:= []) orelse (Count >= N)) of
        true -> Vals;
        false -> xaire_fit_mv_vals(Vals, Count, nil)
    end.

%% Reads a `catch-result-handler` attribute on `ret` to forward the dynamic MV count delivered to that catch handler.
% -spec xaire_ret_result_count(xaae_any_list(), xaae_env_map()) -> any().
xaire_ret_result_count(Attrs, Env) ->
    case (Attrs =:= nil orelse Attrs =:= []) of
        true -> nil;
        false ->
            A = al_car(Attrs),
            case (al_car(A) =:= "catch-result-handler") of
                true ->
                    Handler = al_nth(1, A),
                    case is_list(Handler) of
                        true -> xaire_read_result_count(Env, 'xaire-catch-results', Handler);
                        false -> nil
                    end;
                false -> xaire_ret_result_count(al_cdr(Attrs), Env)
            end
    end.

%% Main terminator dispatcher for `jump`, `br`, `switch`, `ret`, `tailcall*`, `trap`, `h.case`,
%% `unreachable`, and cross-function `h.catch-ret` with call-stack/arena unwinding and evacuation.
% local
% !caps: (!io !try)
% -spec xaire_exec_term(xaae_any_list(), xaae_state()) -> any().
xaire_exec_term(Term, St) ->
    Op = al_nth(1, Term),
    Args = al_nth(2, Term),
    Fn = xaire_st_fn(St),
    Env = xaire_st_env(St),
    Vt = al_nth(6, Fn),
    Dgen = xaire_st_dgen(St),
    Mem = xaire_st_mem(St),
    Chkf = xaire_st_chkf(St),
    Mdata = xaire_st_data(St),
    Fmap = xaire_st_fmap(St),
    case al_car(Term) of
        jump -> case ((xaire_list_len(Args) < 1) orelse (not (al_car(al_nth(0, Args)) =:= 'blk-ref'))) of
            true -> {values, nil, [trap, "arity", "jump expects block ref"]};
            false ->
                Bref = al_nth(0, Args),
                Bname = al_nth(1, Bref),
                Bargs = al_nth(2, Bref),
                Attrs = al_nth(3, Term),
                Count = case (Attrs =:= nil orelse Attrs =:= []) of
                    true -> nil;
                    false -> xaire_result_count_attr(Attrs, Bargs, Env)
                end,
                Nst = case ((Count =:= nil orelse Count =:= []) andalso
                    al_null(xaire_read_result_count(Env, 'xaire-join-results', Bname))) of
                    true -> St;
                    false ->
                        xaire_st_with_pc(
                            St,
                            Fn,
                            xaire_st_blk(St),
                            xaire_st_pc(St),
                            xaire_save_result_count(Env, 'xaire-join-results', Bname, Count)
                        )
                end,
                xaire_jump_to_blk(Nst, Fn, Bname, Bargs)
        end;
        br -> case (xaire_list_len(Args) < 3) of
            true -> {values, nil, [trap, "arity", "br expects cond and 2 targets"]};
            false ->
                {values, Ok, Cnd} = xaire_eval_op(al_nth(0, Args), Env, Mdata, Vt),
                case (Ok =:= nil orelse Ok =:= []) of
                    true -> {values, nil, Cnd};
                    false ->
                        Bref_1 = case al_truthy(xaire_b1_true_p(Cnd)) of
                            true -> al_nth(1, Args);
                            false -> al_nth(2, Args)
                        end,
                        xaire_jump_to_blk(St, Fn, al_nth(1, Bref_1), al_nth(2, Bref_1))
                end
        end;
        switch -> case (xaire_list_len(Args) < 1) of
            true -> {values, nil, [trap, "arity", "switch expects scrutinee"]};
            false ->
                {values, Ok_1, V0} = xaire_eval_op(al_nth(0, Args), Env, Mdata, Vt),
                case (Ok_1 =:= nil orelse Ok_1 =:= []) of
                    true -> {values, nil, V0};
                    false ->
                        {values, Okd, Dv} = xaire_deref(V0, Dgen),
                        case (Okd =:= nil orelse Okd =:= []) of
                            true -> {values, nil, Dv};
                            false ->
                                Bref_2 = xaire_match_case_arms(Dv, al_cdr(Args), Dgen),
                                case (Bref_2 =:= nil orelse Bref_2 =:= []) of
                                    true -> {values, nil, [trap, "bounds", "switch: no default block"]};
                                    false -> xaire_jump_to_blk(St, Fn, al_nth(1, Bref_2), al_nth(2, Bref_2))
                                end
                        end
                end
        end;
        ret -> {values, Ok_2, Vals} = xaire_eval_ops(Args, Env, Mdata, Vt),
        case (Ok_2 =:= nil orelse Ok_2 =:= []) of
            true -> {values, nil, Vals};
            false ->
                Attrs_1 = al_nth(3, Term),
                Count_1 = case xaire_result_count_attr(Attrs_1, Args, Env) of
                    AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                    _ ->
                        xaire_ret_result_count(Attrs_1, Env)
                end,
                Rvals = xaire_take_result_count(Vals, Count_1),
                Cstk = xaire_st_cstk(St),
                case (Cstk =:= nil orelse Cstk =:= []) of
                    true -> {values, nil, al_cons(done, xaire_reify_mem_list(Rvals, Mem, Dgen, nil))};
                    false ->
                        Fr = al_car(Cstk),
                        Rgs = al_nth(8, Fr),
                        case (al_car(Fr) =:= 'try-frame') of
                            true -> xaire_return_rvals(Rvals, nil, true, St);
                            false ->
                                {values, Okrg, Rvals1} = xaire_apply_frame_rgs(Rgs, Rvals, Dgen, Mem),
                                case (Okrg =:= nil orelse Okrg =:= []) of
                                    true -> {values, nil, Rvals1};
                                    false -> case (al_car(Fr) =:= 'root-rg') of
                                        true -> {values, nil, al_cons(done, xaire_reify_mem_list(Rvals1, Mem, Dgen, nil))};
                                        false -> Rfn = al_nth(0, Fr),
                                        Rblk = al_nth(1, Fr),
                                        Rpc = al_nth(2, Fr),
                                        Renv = al_nth(3, Fr),
                                        Rdsts = al_nth(4, Fr),
                                        Rfid = al_nth(5, Fr),
                                        Rclo = al_nth(6, Fr),
                                        Nkstk = xaire_drop_catches_for_frame(xaire_st_kstk(St), Rfid),
                                        Ad = xaire_drop_arenas_for_frame(xaire_st_astk(St), Dgen, xaire_st_cfid(St)),
                                        Nastk = al_car(Ad),
                                        Ndgen = al_cdr(Ad),
                                        Rins = al_at(al_nth(3, Rblk), al_wrap((Rpc - 1))),
                                        Rfacts = al_nth(4, Rins),
                                        {values, Ok2, Nenv} = case (Rdsts =:= nil orelse Rdsts =:= []) of
                                            true -> {values, true, Renv};
                                            false ->
                                                xaire_bind_dsts_loop(
                                                    Rdsts,
                                                    case al_truthy(al_nth(7, Fr)) of
                                                        true -> xaire_fit_mv_vals(Rvals1, xaire_list_len(Rdsts), nil);
                                                        false -> Rvals1
                                                    end,
                                                    xaire_save_call_result_count(Rdsts, Rvals1, Renv),
                                                    Rfacts,
                                                    Chkf,
                                                    Ndgen,
                                                    Mem,
                                                    al_nth(1, Rfn)
                                                )
                                        end,
                                        case (Ok2 =:= nil orelse Ok2 =:= []) of
                                            true -> {values, nil, Nenv};
                                            false ->
                                                {values, true, al_vec([
    Rfn,
    Rblk,
    Rpc,
    Nenv,
    al_cdr(Cstk),
    Nkstk,
    Nastk,
    al_at(St, 7),
    Ndgen,
    al_at(St, 9),
    Mem,
    al_at(St, 11),
    al_at(St, 12),
    (al_at(St, 13) - 1),
    (al_at(St, 14) + 1),
    Mdata,
    Fmap,
    Chkf,
    al_at(St, 18),
    Rfid,
    al_at(St, 20),
    Rclo
])}
                                        end
                                    end
                                end
                        end
                end
        end;
        AlCase_1 when AlCase_1 =:= tailcall; AlCase_1 =:= 'tailcall.u' -> case ((xaire_list_len(Args) < 1) orelse al_null(al_nth(1, al_nth(0, Args)))) of
            true -> {values, nil, [trap, "arity", (Op ++ " expects callee")]};
            false ->
                Cname = al_nth(1, al_nth(0, Args)),
                Callee = maps:get(Cname, Fmap, nil),
                Rg = xaire_term_retguard(al_nth(3, Term)),
                case (Callee =:= nil orelse Callee =:= []) of
                    true -> {values, nil, [trap, "user", ("tailcall unknown fn: " ++ Cname)]};
                    false ->
                        {values, Ok_3, Vals_1} = xaire_eval_ops(al_cdr(Args), Env, Mdata, Vt),
                        case (Ok_3 =:= nil orelse Ok_3 =:= []) of
                            true -> {values, nil, Vals_1};
                            false -> xaire_exec_call(Callee, Vals_1, nil, true, xaire_push_tail_rg(Rg, St))
                        end
                end
        end;
        'tailcall.clo' -> case (xaire_list_len(Args) < 1) of
            true -> {values, nil, [trap, "arity", "tailcall.clo expects closure"]};
            false ->
                Rg_1 = xaire_term_retguard(al_nth(3, Term)),
                {values, Ok_4, Vals_2} = xaire_eval_ops(Args, Env, Mdata, Vt),
                case (Ok_4 =:= nil orelse Ok_4 =:= []) of
                    true -> {values, nil, Vals_2};
                    false -> xaire_exec_clo_call(al_car(Vals_2), al_cdr(Vals_2), nil, true, xaire_push_tail_rg(Rg_1, St))
                end
        end;
        'tailcall.rt' -> case ((xaire_list_len(Args) < 1) orelse al_null(al_nth(1, al_nth(0, Args)))) of
            true -> {values, nil, [trap, "arity", "tailcall.rt expects runtime fn"]};
            false ->
                Cfid = xaire_st_cfid(St),
                Kstk = xaire_st_kstk(St),
                Astk = xaire_st_astk(St),
                Rg_2 = xaire_term_retguard(al_nth(3, Term)),
                case (((is_list(Kstk) andalso Kstk =/= []) andalso (al_nth(0, al_car(Kstk)) == Cfid)) orelse
                    ((is_list(Astk) andalso Astk =/= []) andalso (al_cdr(al_car(Astk)) == Cfid))) of
                    true -> {values, nil, [trap, "user", "tailcall.rt illegal inside active catch or arena region"]};
                    false ->
                        Rname = al_nth(1, al_nth(0, Args)),
                        Cfn = maps:get(al_nth(1, al_nth(0, Args)), Fmap, nil),
                        St1 = xaire_push_tail_rg(Rg_2, St),
                        {values, Ok_5, Vals_3} = xaire_eval_ops(al_cdr(Args), Env, Mdata, Vt),
                        case (Ok_5 =:= nil orelse Ok_5 =:= []) of
                            true -> {values, nil, Vals_3};
                            false -> case (not (Cfn =:= nil orelse Cfn =:= [])) of
                                true -> xaire_exec_call(Cfn, Vals_3, nil, true, St1);
                                false -> case (Rname =:= "rt_b_funcall") of
                                    true -> case (xaire_list_len(Vals_3) < 1) of
                                        true -> {values, nil, [trap, "arity", "rt_b_funcall expects closure"]};
                                        false -> xaire_exec_clo_call(al_car(Vals_3), al_cdr(Vals_3), nil, true, St1)
                                    end;
                                    false -> case (Rname =:= "rt_b_apply") of
                                        true -> case (xaire_list_len(Vals_3) < 2) of
                                            true -> {values, nil, [trap, "arity", "rt_b_apply expects closure and args"]};
                                            false ->
                                                {values, Oka, Fargs} = xaire_flatten_apply_args(al_cdr(Vals_3), Dgen, Mem, nil),
                                                case (Oka =:= nil orelse Oka =:= []) of
                                                    true -> {values, nil, Fargs};
                                                    false -> xaire_exec_clo_call(al_car(Vals_3), Fargs, nil, true, St1)
                                                end
                                        end;
                                        false -> case (Rname =:= "rt_b_write_stdout") of
                                            true -> xaire_exec_write_stdout(Vals_3, nil, true, St1);
                                            false -> case (Rname =:= "rt_b_xa_try") of
                                                true -> xaire_exec_xa_try(Vals_3, nil, true, St1);
                                                false -> case (Rname =:= "rt_b_force") of
                                                    true -> xaire_exec_force(Vals_3, nil, true, St1);
                                                    false -> case ((Rname =:= "rt_b_vec_set") orelse (Rname =:= "rt_fbip_vec_set") orelse (Rname =:= "rt_b_put")) of
                                                        true -> xaire_exec_vec_set_or_put(Rname, Vals_3, nil, true, St1);
                                                        false -> {values, Okr, Rvals_1} = xaire_call_rt(Rname, Vals_3, St1),
                                                        case (Okr =:= nil orelse Okr =:= []) of
                                                            true -> {values, nil, Rvals_1};
                                                            false -> xaire_return_rvals(Rvals_1, nil, true, St1)
                                                        end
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
        'h.catch-ret' -> case al_null(xaire_st_kstk(St)) of
            true -> {values, nil, [trap, "user", "h.catch-ret with no active catch frame"]};
            false ->
                {values, Ok_6, Vals_4} = xaire_eval_ops(Args, Env, Mdata, Vt),
                case (Ok_6 =:= nil orelse Ok_6 =:= []) of
                    true -> {values, nil, Vals_4};
                    false ->
                        Rvals_2 = xaire_take_result_count(Vals_4, xaire_result_count_attr(al_nth(3, Term), Args, Env)),
                        Cf = al_car(xaire_st_kstk(St)),
                        Nkstk_1 = al_cdr(xaire_st_kstk(St)),
                        TargetFid = al_nth(0, Cf),
                        TargetFn = al_nth(1, Cf),
                        Hname = al_nth(2, Cf),
                        Senv = al_nth(3, Cf),
                        Sadepth = al_nth(4, Cf),
                        Extra = al_nth(5, Cf),
                        Sclo = al_nth(6, Cf),
                        Ncstk = xaire_unwind_cstk_to(xaire_st_cstk(St), TargetFid),
                        OuterAstk = xaire_unwind_arenas_to(xaire_st_astk(St), Sadepth, Dgen),
                        Nastk_1 = al_car(OuterAstk),
                        Ndgen_1 = al_cdr(OuterAstk),
                        OuterGen = case (Nastk_1 =:= nil orelse Nastk_1 =:= []) of
                            true -> 0;
                            false -> al_car(al_car(Nastk_1))
                        end,
                        Evst = [Mem, xaire_st_hp(St), xaire_st_agen(St), xaire_st_asize(St)],
                        {values, Oke, Eres} = xaire_evacuate_list(Rvals_2, Dgen, OuterGen, Evst, nil),
                        case (Oke =:= nil orelse Oke =:= []) of
                            true -> {values, nil, Eres};
                            false ->
                                EvacVals = al_car(Eres),
                                Nev = al_cdr(Eres),
                                Nmem = al_nth(0, Nev),
                                Nhp = al_nth(1, Nev),
                                Nagen = al_nth(2, Nev),
                                Nasize = al_nth(3, Nev),
                                Hblk = maps:get(Hname, al_nth(4, TargetFn), nil),
                                case (Hblk =:= nil orelse Hblk =:= []) of
                                    true -> {values, nil, [trap, "user", ("catch handler block not found: " ++ Hname)]};
                                    false ->
                                        Hparams = al_nth(2, Hblk),
                                        Np = xaire_list_len(Hparams),
                                        Nv = xaire_list_len(EvacVals),
                                        Ne = xaire_list_len(Extra),
                                        Cand = case (Np == 0) of
                                            true -> nil;
                                            false -> case ((Ne > 0) andalso (Np == Nv)) of
                                                true -> EvacVals;
                                                false -> case (Ne > 0) of
                                                    true -> xaire_append(Extra, EvacVals);
                                                    false -> EvacVals
                                                end
                                            end
                                        end,
                                        BindVals = case (Np == 0) of
                                            true -> nil;
                                            false -> xaire_fit_mv_vals(Cand, Np, nil)
                                        end,
                                        Henv = xaire_save_result_count(Senv, 'xaire-catch-results', Hname, Nv),
                                        {values, Ok2_1, Nenv_1} = xaire_bind_params_loop(
                                            Hparams,
                                            BindVals,
                                            Henv,
                                            Chkf,
                                            Ndgen_1,
                                            Nmem,
                                            (al_nth(1, TargetFn) ++ ":" ++ Hname)
                                        ),
                                        case (Ok2_1 =:= nil orelse Ok2_1 =:= []) of
                                            true -> {values, nil, Nenv_1};
                                            false ->
                                                {values, true, al_vec([
    TargetFn,
    Hblk,
    0,
    Nenv_1,
    Ncstk,
    Nkstk_1,
    Nastk_1,
    al_at(St, 7),
    Ndgen_1,
    Nagen,
    Nmem,
    Nhp,
    al_at(St, 12),
    (al_at(St, 13) - 1),
    (al_at(St, 14) + 1),
    Mdata,
    Fmap,
    Chkf,
    al_at(St, 18),
    TargetFid,
    Nasize,
    Sclo
])}
                                        end
                                end
                        end
                end
        end;
        trap -> Kind = case ((is_list(Args) andalso Args =/= []) andalso is_list(al_nth(1, al_nth(0, Args)))) of
            true -> al_nth(1, al_nth(0, Args));
            false -> "user"
        end,
        {values, Ok_7, Rvals_3} = case (is_list(Args) andalso Args =/= []) of
            true -> xaire_eval_ops(al_cdr(Args), Env, Mdata, Vt);
            false -> {values, true, nil}
        end,
        case (Ok_7 =:= nil orelse Ok_7 =:= []) of
            true -> {values, nil, Rvals_3};
            false -> case (Rvals_3 =:= nil orelse Rvals_3 =:= []) of
                true -> {values, nil, [trap, Kind, Kind]};
                false -> {values, Okf, Parts} = xaire_fmt_trap_vals(Rvals_3, Dgen, Mem, nil),
                case (Okf =:= nil orelse Okf =:= []) of
                    true -> {values, nil, Parts};
                    false -> {values, nil, [trap, Kind, xaire_join_sp(Parts)]}
                end
            end
        end;
        'h.case' -> case (xaire_list_len(Args) < 1) of
            true -> {values, nil, [trap, "arity", "h.case expects scrutinee"]};
            false ->
                {values, Ok_8, V0_1} = xaire_eval_op(al_nth(0, Args), Env, Mdata, Vt),
                case (Ok_8 =:= nil orelse Ok_8 =:= []) of
                    true -> {values, nil, V0_1};
                    false ->
                        {values, Okd_1, Dv_1} = xaire_deref(V0_1, Dgen),
                        case (Okd_1 =:= nil orelse Okd_1 =:= []) of
                            true -> {values, nil, Dv_1};
                            false ->
                                Bref_3 = xaire_match_case_arms(Dv_1, al_cdr(Args), Dgen),
                                case (Bref_3 =:= nil orelse Bref_3 =:= []) of
                                    true -> {values, nil, [trap, "bounds", "h.case: no matching arm and no default"]};
                                    false -> xaire_jump_to_blk(St, Fn, al_nth(1, Bref_3), al_nth(2, Bref_3))
                                end
                        end
                end
        end;
        unreachable -> {values, nil, [trap, "user", "reached unreachable"]};
        _ -> {values, nil, [trap, "user", ("unsupported terminator: " ++ Op)]}
    end.

%% Unwinds the call stack down to the frame owning a `h.catch-ret` target handler, never crossing a `'try-frame`.
% -spec xaire_unwind_cstk_to(xaae_any_list(), integer()) -> xaae_any_list().
xaire_unwind_cstk_to(Cstk, TargetFid) ->
    case (Cstk =:= nil orelse Cstk =:= []) of
        true -> nil;
        false ->
            Fr = al_car(Cstk),
            case ((al_car(Fr) =:= 'root-rg') orelse
                (al_car(Fr) =:= 'try-frame') orelse
                (al_nth(5, Fr) < TargetFid)) of
                true -> Cstk;
                false -> xaire_unwind_cstk_to(al_cdr(Cstk), TargetFid)
            end
    end.

%% Formats a list of runtime values via `xaire-format-val` for multi-value output and trap messages.
% -spec xaire_fmt_vals_list(xaae_any_list(), xaae_str_list()) -> xaae_str_list().
xaire_fmt_vals_list(Vals, Acc) ->
    xaire_list_map_loop(fun xaire_format_val/1, Vals, Acc).

%% Formats `(trap kind arg...)` operands with strings unquoted (matching `error` / `xa-try`) and arena/href deref.
% -spec xaire_fmt_trap_vals(xaae_any_list(), xaae_gen_set(), xaae_mem_map(), xaae_str_list()) -> any().
xaire_fmt_trap_vals(Vals, Dgen, Mem, Acc) ->
    case (Vals =:= nil orelse Vals =:= []) of
        true -> {values, true, lists:reverse(Acc)};
        false ->
            {values, Ok, Dv} = xaire_deref(al_car(Vals), Dgen),
            case (Ok =:= nil orelse Ok =:= []) of
                true -> {values, nil, Dv};
                false ->
                    S = case is_list(Dv) of
                        true -> Dv;
                        false -> xaire_format_val(xaire_reify_mem_val(Dv, Mem))
                    end,
                    xaire_fmt_trap_vals(al_cdr(Vals), Dgen, Mem, al_cons(S, Acc))
            end
    end.

%% Syncs unpacked hot-loop registers `(fn, blk, pc, env, fuel, cyc)` back into the 22-slot engine state vector.
% local
% -spec xaire_sync_st(xaae_state(), xaae_any_list(), xaae_any_list(), integer(), xaae_env_map(), integer(), integer()) -> xaae_state().
xaire_sync_st(St, Fn, Blk, Pc, Env, Fuel, Cyc) ->
    al_vec([
        Fn,
        Blk,
        Pc,
        Env,
        al_at(St, 4),
        al_at(St, 5),
        al_at(St, 6),
        al_at(St, 7),
        al_at(St, 8),
        al_at(St, 9),
        al_at(St, 10),
        al_at(St, 11),
        al_at(St, 12),
        Fuel,
        Cyc,
        al_at(St, 15),
        al_at(St, 16),
        al_at(St, 17),
        al_at(St, 18),
        al_at(St, 19),
        al_at(St, 20),
        al_at(St, 21)
    ]).

%% Fast-path lookup for a `'var` operand (or `'imm-i`/`'imm-nil`/`'imm-t`) in `xaire-bind-call-fast`/`xaire-bind-edge-fast`.
% local
% -spec xaire_eval_edge_op(xaae_any_list(), xaae_env_map(), xaae_str_map(), xaae_str_map()) -> any().
xaire_eval_edge_op(Op, SrcEnv, Mdata, Vt) ->
    case (al_car(Op) =:= var) of
        true ->
            V = al_map_get_or(SrcEnv, al_car(al_cdr(Op)), fun xaire_missing_operand/0),
            case (V =:= fun xaire_missing_operand/0) of
                true -> {values, nil, nil};
                false -> {values, true, V}
            end;
        false -> xaire_eval_op(Op, SrcEnv, Mdata, Vt)
    end.

%% Evaluates 0..3 edge/call operands against `src-env` and binds them in parallel into `dst-env` without an intermediate list.
% local
% -spec xaire_bind_edge_fast(xaae_any_list(), xaae_any_list(), xaae_env_map(), xaae_env_map(), xaae_str_map(), xaae_str_map()) -> any().
xaire_bind_edge_fast(Params, ArgOps, SrcEnv, DstEnv, Mdata, Vt) ->
    case ((Params =:= nil orelse Params =:= []) andalso (ArgOps =:= nil orelse ArgOps =:= [])) of
        true -> {values, true, DstEnv};
        false -> case ((is_list(Params) andalso Params =/= []) andalso (is_list(ArgOps) andalso ArgOps =/= [])) of
            true -> P1 = al_cdr(Params),
            A1 = al_cdr(ArgOps),
            case ((P1 =:= nil orelse P1 =:= []) andalso (A1 =:= nil orelse A1 =:= [])) of
                true -> {values, Ok0, V0} = xaire_eval_edge_op(al_car(ArgOps), SrcEnv, Mdata, Vt),
                case (Ok0 =:= nil orelse Ok0 =:= []) of
                    true -> {values, nil, nil};
                    false -> {values, true, al_put(DstEnv, al_car(al_car(Params)), V0)}
                end;
                false -> case ((is_list(P1) andalso P1 =/= []) andalso (is_list(A1) andalso A1 =/= [])) of
                    true -> P2 = al_cdr(P1),
                    A2 = al_cdr(A1),
                    case ((P2 =:= nil orelse P2 =:= []) andalso (A2 =:= nil orelse A2 =:= [])) of
                        true -> {values, Ok0_1, V0_1} = xaire_eval_edge_op(al_car(ArgOps), SrcEnv, Mdata, Vt),
                        case (Ok0_1 =:= nil orelse Ok0_1 =:= []) of
                            true -> {values, nil, nil};
                            false ->
                                {values, Ok1, V1} = xaire_eval_edge_op(al_car(A1), SrcEnv, Mdata, Vt),
                                case (Ok1 =:= nil orelse Ok1 =:= []) of
                                    true -> {values, nil, nil};
                                    false -> {values, true, al_put(al_put(DstEnv, al_car(al_car(Params)), V0_1), al_car(al_car(P1)), V1)}
                                end
                        end;
                        false -> case ((is_list(P2) andalso P2 =/= []) andalso
                            al_null(al_cdr(P2)) andalso
                            (is_list(A2) andalso A2 =/= []) andalso
                            al_null(al_cdr(A2))) of
                            true -> {values, Ok0_2, V0_2} = xaire_eval_edge_op(al_car(ArgOps), SrcEnv, Mdata, Vt),
                            case (Ok0_2 =:= nil orelse Ok0_2 =:= []) of
                                true -> {values, nil, nil};
                                false ->
                                    {values, Ok1_1, V1_1} = xaire_eval_edge_op(al_car(A1), SrcEnv, Mdata, Vt),
                                    case (Ok1_1 =:= nil orelse Ok1_1 =:= []) of
                                        true -> {values, nil, nil};
                                        false ->
                                            {values, Ok2, V2} = xaire_eval_edge_op(al_car(A2), SrcEnv, Mdata, Vt),
                                            case (Ok2 =:= nil orelse Ok2 =:= []) of
                                                true -> {values, nil, nil};
                                                false -> {values, true, al_put(al_put(al_put(DstEnv, al_car(al_car(Params)), V0_2), al_car(al_car(P1)), V1_1), al_car(al_car(P2)), V2)}
                                            end
                                    end
                            end;
                            false -> {values, nil, nil}
                        end
                    end;
                    false -> {values, nil, nil}
                end
            end;
            false -> {values, nil, nil}
        end
    end.

%% Evaluates 0..3 call operands against `src-env` and binds both `fparams` and `eparams` into a fresh frame map in one pass.
% local
% -spec xaire_bind_call_fast(xaae_any_list(), xaae_any_list(), xaae_any_list(), xaae_env_map(), xaae_str_map(), xaae_str_map()) -> any().
xaire_bind_call_fast(Fparams, Eparams, ArgOps, SrcEnv, Mdata, Vt) ->
    case ((Fparams =:= nil orelse Fparams =:= []) andalso
        (Eparams =:= nil orelse Eparams =:= []) andalso
        (ArgOps =:= nil orelse ArgOps =:= [])) of
        true -> {values, true, #{}};
        false -> case ((is_list(Fparams) andalso Fparams =/= []) andalso
            (is_list(Eparams) andalso Eparams =/= []) andalso
            (is_list(ArgOps) andalso ArgOps =/= [])) of
            true -> F1 = al_cdr(Fparams),
            E1 = al_cdr(Eparams),
            A1 = al_cdr(ArgOps),
            Fn0 = al_car(al_car(Fparams)),
            En0 = al_car(al_car(Eparams)),
            case ((F1 =:= nil orelse F1 =:= []) andalso
                (E1 =:= nil orelse E1 =:= []) andalso
                (A1 =:= nil orelse A1 =:= [])) of
                true -> Op0 = al_car(ArgOps),
                V0 = case (al_car(Op0) =:= var) of
                    true -> al_map_get_or(SrcEnv, al_car(al_cdr(Op0)), fun xaire_missing_operand/0);
                    false -> fun xaire_missing_operand/0
                end,
                case (not (V0 =:= fun xaire_missing_operand/0)) of
                    true ->
                        M0 = al_put(#{}, Fn0, V0),
                        {values, true, case (Fn0 =:= En0) of
    true -> M0;
    false -> al_put(M0, En0, V0)
end};
                    false ->
                        {values, Ok0, Rv0} = xaire_eval_op(Op0, SrcEnv, Mdata, Vt),
                        case (Ok0 =:= nil orelse Ok0 =:= []) of
                            true -> {values, nil, nil};
                            false ->
                                M0_1 = al_put(#{}, Fn0, Rv0),
                                {values, true, case (Fn0 =:= En0) of
    true -> M0_1;
    false -> al_put(M0_1, En0, Rv0)
end}
                        end
                end;
                false -> case ((is_list(F1) andalso F1 =/= []) andalso
                    (is_list(E1) andalso E1 =/= []) andalso
                    (is_list(A1) andalso A1 =/= [])) of
                    true -> F2 = al_cdr(F1),
                    E2 = al_cdr(E1),
                    A2 = al_cdr(A1),
                    Fn1 = al_car(al_car(F1)),
                    En1 = al_car(al_car(E1)),
                    case ((F2 =:= nil orelse F2 =:= []) andalso
                        (E2 =:= nil orelse E2 =:= []) andalso
                        (A2 =:= nil orelse A2 =:= [])) of
                        true -> Op0_1 = al_car(ArgOps),
                        Op1 = al_car(A1),
                        V0_1 = case (al_car(Op0_1) =:= var) of
                            true -> al_map_get_or(SrcEnv, al_car(al_cdr(Op0_1)), fun xaire_missing_operand/0);
                            false -> fun xaire_missing_operand/0
                        end,
                        V1 = case (al_car(Op1) =:= var) of
                            true -> al_map_get_or(SrcEnv, al_car(al_cdr(Op1)), fun xaire_missing_operand/0);
                            false -> fun xaire_missing_operand/0
                        end,
                        case ((not (V0_1 =:= fun xaire_missing_operand/0)) andalso
                            (not (V1 =:= fun xaire_missing_operand/0))) of
                            true ->
                                M0_2 = al_put(al_put(#{}, Fn0, V0_1), Fn1, V1),
                                M1 = case (Fn0 =:= En0) of
                                    true -> M0_2;
                                    false -> al_put(M0_2, En0, V0_1)
                                end,
                                {values, true, case (Fn1 =:= En1) of
    true -> M1;
    false -> al_put(M1, En1, V1)
end};
                            false ->
                                {values, Ok0_1, Rv0_1} = xaire_eval_op(Op0_1, SrcEnv, Mdata, Vt),
                                case (Ok0_1 =:= nil orelse Ok0_1 =:= []) of
                                    true -> {values, nil, nil};
                                    false ->
                                        {values, Ok1, Rv1} = xaire_eval_op(Op1, SrcEnv, Mdata, Vt),
                                        case (Ok1 =:= nil orelse Ok1 =:= []) of
                                            true -> {values, nil, nil};
                                            false ->
                                                M0_3 = al_put(al_put(#{}, Fn0, Rv0_1), Fn1, Rv1),
                                                M1_1 = case (Fn0 =:= En0) of
                                                    true -> M0_3;
                                                    false -> al_put(M0_3, En0, Rv0_1)
                                                end,
                                                {values, true, case (Fn1 =:= En1) of
    true -> M1_1;
    false -> al_put(M1_1, En1, Rv1)
end}
                                        end
                                end
                        end;
                        false -> case ((is_list(F2) andalso F2 =/= []) andalso
                            al_null(al_cdr(F2)) andalso
                            (is_list(E2) andalso E2 =/= []) andalso
                            al_null(al_cdr(E2)) andalso
                            (is_list(A2) andalso A2 =/= []) andalso
                            al_null(al_cdr(A2))) of
                            true -> Fn2 = al_car(al_car(F2)),
                            En2 = al_car(al_car(E2)),
                            Op0_2 = al_car(ArgOps),
                            Op1_1 = al_car(A1),
                            Op2 = al_car(A2),
                            V0_2 = case (al_car(Op0_2) =:= var) of
                                true -> al_map_get_or(SrcEnv, al_car(al_cdr(Op0_2)), fun xaire_missing_operand/0);
                                false -> fun xaire_missing_operand/0
                            end,
                            V1_1 = case (al_car(Op1_1) =:= var) of
                                true -> al_map_get_or(SrcEnv, al_car(al_cdr(Op1_1)), fun xaire_missing_operand/0);
                                false -> fun xaire_missing_operand/0
                            end,
                            V2 = case (al_car(Op2) =:= var) of
                                true -> al_map_get_or(SrcEnv, al_car(al_cdr(Op2)), fun xaire_missing_operand/0);
                                false -> fun xaire_missing_operand/0
                            end,
                            case ((not (V0_2 =:= fun xaire_missing_operand/0)) andalso
                                (not (V1_1 =:= fun xaire_missing_operand/0)) andalso
                                (not (V2 =:= fun xaire_missing_operand/0))) of
                                true ->
                                    M0_4 = al_put(al_put(al_put(#{}, Fn0, V0_2), Fn1, V1_1), Fn2, V2),
                                    M1_2 = case (Fn0 =:= En0) of
                                        true -> M0_4;
                                        false -> al_put(M0_4, En0, V0_2)
                                    end,
                                    M2 = case (Fn1 =:= En1) of
                                        true -> M1_2;
                                        false -> al_put(M1_2, En1, V1_1)
                                    end,
                                    {values, true, case (Fn2 =:= En2) of
    true -> M2;
    false -> al_put(M2, En2, V2)
end};
                                false ->
                                    {values, Ok0_2, Rv0_2} = xaire_eval_op(Op0_2, SrcEnv, Mdata, Vt),
                                    case (Ok0_2 =:= nil orelse Ok0_2 =:= []) of
                                        true -> {values, nil, nil};
                                        false ->
                                            {values, Ok1_1, Rv1_1} = xaire_eval_op(Op1_1, SrcEnv, Mdata, Vt),
                                            case (Ok1_1 =:= nil orelse Ok1_1 =:= []) of
                                                true -> {values, nil, nil};
                                                false ->
                                                    {values, Ok2, Rv2} = xaire_eval_op(Op2, SrcEnv, Mdata, Vt),
                                                    case (Ok2 =:= nil orelse Ok2 =:= []) of
                                                        true -> {values, nil, nil};
                                                        false ->
                                                            M0_5 = al_put(al_put(al_put(#{}, Fn0, Rv0_2), Fn1, Rv1_1), Fn2, Rv2),
                                                            M1_3 = case (Fn0 =:= En0) of
                                                                true -> M0_5;
                                                                false -> al_put(M0_5, En0, Rv0_2)
                                                            end,
                                                            M2_1 = case (Fn1 =:= En1) of
                                                                true -> M1_3;
                                                                false -> al_put(M1_3, En1, Rv1_1)
                                                            end,
                                                            {values, true, case (Fn2 =:= En2) of
    true -> M2_1;
    false -> al_put(M2_1, En2, Rv2)
end}
                                                    end
                                            end
                                    end
                            end;
                            false -> {values, nil, nil}
                        end
                    end;
                    false -> {values, nil, nil}
                end
            end;
            false -> {values, nil, nil}
        end
    end.

%% Fast-path lookup macro for an SSA variable operand in `env`, returning `xaire-missing-operand` when non-var or unbound.
% @macro
xaire_fast_var(Op, Env) ->
    ['let', [['_xfv_op', Op]], ['if', [eq, [car, '_xfv_op'], [quote, var]], ['get-or', Env, [cadr, '_xfv_op'], 'xaire-missing-operand'], 'xaire-missing-operand']].

%% Cold fallback for instructions/terminators that mutate memory, stack, or take slow/trapping paths.
% local
% !caps: (!io !try)
% -spec xaire_step_slow_inst(xaae_any_list(), xaae_any_list(), xaae_any_list(), integer(), xaae_env_map(), integer(), integer(), xaae_state()) -> any().
xaire_step_slow_inst(Inst, Fn, Blk, Pc, Env, Fuel, Cyc, St) ->
    St1 = xaire_sync_st(St, Fn, Blk, Pc, Env, Fuel, Cyc),
    {values, Ok, Res} = xaire_exec_inst(Inst, St1),
    case (not (Ok =:= nil orelse Ok =:= [])) of
        true ->
            Nfn = al_at(Res, 0),
            Nblk = al_at(Res, 1),
            Ninsts = al_nth(3, Nblk),
            xaire_step_loop_fast(
                Nfn,
                Nblk,
                Ninsts,
                al_len(Ninsts),
                al_at(Res, 2),
                al_at(Res, 3),
                al_at(Res, 13),
                al_at(Res, 14),
                Res
            );
        false ->
            {values, Ok2, Res2} = xaire_unwind_trap(Res, St1),
            case (not (Ok2 =:= nil orelse Ok2 =:= [])) of
                true -> Nfn_1 = al_at(Res2, 0),
                Nblk_1 = al_at(Res2, 1),
                Ninsts_1 = al_nth(3, Nblk_1),
                xaire_step_loop_fast(
                    Nfn_1,
                    Nblk_1,
                    Ninsts_1,
                    al_len(Ninsts_1),
                    al_at(Res2, 2),
                    al_at(Res2, 3),
                    al_at(Res2, 13),
                    al_at(Res2, 14),
                    Res2
                );
                false -> case ((is_list(Res2) andalso Res2 =/= []) andalso (al_car(Res2) =:= 'xaire-halt')) of
                    true -> {values, al_nth(1, Res2), al_nth(2, Res2)};
                    false -> {values, Res2, xaire_st_tc(St1)}
                end
            end
    end.

%% Cold fallback for terminators not handled inline by `xaire-step-loop-fast`.
% local
% !caps: (!io !try)
% -spec xaire_step_slow_term(xaae_any_list(), xaae_any_list(), xaae_any_list(), integer(), xaae_env_map(), integer(), integer(), xaae_state()) -> any().
xaire_step_slow_term(Term, Fn, Blk, Pc, Env, Fuel, Cyc, St) ->
    St1 = xaire_sync_st(St, Fn, Blk, Pc, Env, Fuel, Cyc),
    {values, Ok, Res} = xaire_exec_term(Term, St1),
    case (not (Ok =:= nil orelse Ok =:= [])) of
        true ->
            Nfn = al_at(Res, 0),
            Nblk = al_at(Res, 1),
            Ninsts = al_nth(3, Nblk),
            xaire_step_loop_fast(
                Nfn,
                Nblk,
                Ninsts,
                al_len(Ninsts),
                al_at(Res, 2),
                al_at(Res, 3),
                al_at(Res, 13),
                al_at(Res, 14),
                Res
            );
        false ->
            {values, Ok2, Res2} = xaire_unwind_trap(Res, St1),
            case (not (Ok2 =:= nil orelse Ok2 =:= [])) of
                true -> Nfn_1 = al_at(Res2, 0),
                Nblk_1 = al_at(Res2, 1),
                Ninsts_1 = al_nth(3, Nblk_1),
                xaire_step_loop_fast(
                    Nfn_1,
                    Nblk_1,
                    Ninsts_1,
                    al_len(Ninsts_1),
                    al_at(Res2, 2),
                    al_at(Res2, 3),
                    al_at(Res2, 13),
                    al_at(Res2, 14),
                    Res2
                );
                false -> case ((is_list(Res2) andalso Res2 =/= []) andalso (al_car(Res2) =:= 'xaire-halt')) of
                    true -> {values, al_nth(1, Res2), al_nth(2, Res2)};
                    false -> {values, Res2, xaire_st_tc(St1)}
                end
            end
    end.

%% Unpacked tail-recursive hot step loop keeping `(fn, blk, insts, ninsts, pc, env, fuel, cyc)` in registers
%% and executing pure AIR-H arithmetic, comparisons, constants, branches, jumps, and tailcalls with zero state-vector copies.
% local
% !caps: (!io !try)
% -spec xaire_step_loop_fast(xaae_any_list(), xaae_any_list(), list(), integer(), integer(), xaae_env_map(), integer(), integer(), xaae_state()) -> any().
xaire_step_loop_fast(Fn, Blk, Insts, Ninsts, Pc, Env, Fuel, Cyc, St) ->
    case (Fuel =< 0) of
        true -> {values, [trap, "fuel", "fuel limit exhausted"], xaire_st_tc(St)};
        false -> case (Pc < Ninsts) of
            true -> Inst = al_at(Insts, Pc),
            Tag = al_car(Inst),
            Dsts = al_car(al_cdr(Inst)),
            Args = al_car(al_cdr(al_cdr(al_cdr(Inst)))),
            Facts = al_car(al_cdr(al_cdr(al_cdr(al_cdr(Inst))))),
            Chkf = xaire_st_chkf(St),
            case ((is_list(Dsts) andalso Dsts =/= []) andalso
                al_null(al_cdr(Dsts)) andalso
                ((Chkf =:= nil orelse Chkf =:= []) orelse (Facts =:= nil orelse Facts =:= []))) of
                true ->
                    Dnm = al_car(al_car(Dsts)),
                    case Tag of
                        'h.const' -> case (is_list(Args) andalso Args =/= []) of
                            true ->
                                Op0 = al_car(Args),
                                T0 = al_car(Op0),
                                case ((T0 =:= 'imm-i') orelse (T0 =:= 'imm-f')) of
                                    true ->
                                        xaire_step_loop_fast(
                                            Fn,
                                            Blk,
                                            Insts,
                                            Ninsts,
                                            al_wrap((Pc + 1)),
                                            al_put(Env, Dnm, al_car(al_cdr(Op0))),
                                            al_wrap((Fuel - 1)),
                                            al_wrap((Cyc + 1)),
                                            St
                                        );
                                    false -> xaire_step_slow_inst(Inst, Fn, Blk, Pc, Env, Fuel, Cyc, St)
                                end;
                            false -> xaire_step_slow_inst(Inst, Fn, Blk, Pc, Env, Fuel, Cyc, St)
                        end;
                        AlCase_1 when AlCase_1 =:= 'h.add'; AlCase_1 =:= 'h.sub'; AlCase_1 =:= 'h.mul'; AlCase_1 =:= 'h.div'; AlCase_1 =:= 'h.mod' -> case ((is_list(Args) andalso Args =/= []) andalso
                            al_pairp(al_cdr(Args)) andalso
                            al_null(al_cdr(al_cdr(Args)))) of
                            true ->
                                V0 = xaire_fast_var(al_car(Args), Env),
                                V1 = xaire_fast_var(al_car(al_cdr(Args)), Env),
                                case (is_number(V0) andalso
                                    is_number(V1) andalso
                                    (((not (Tag =:= 'h.div')) andalso (not (Tag =:= 'h.mod'))) orelse (not (V1 == 0)))) of
                                    true ->
                                        R = case Tag of
                                            'h.add' -> (V0 + V1);
                                            'h.sub' -> (V0 - V1);
                                            'h.mul' -> (V0 * V1);
                                            'h.div' -> al_div(V0, V1);
                                            _ -> al_mod(V0, V1)
                                        end,
                                        case (al_null(xaire_st_astk(St)) orelse al_truthy(xaire_fixnum_p(R))) of
                                            true ->
                                                xaire_step_loop_fast(
                                                    Fn,
                                                    Blk,
                                                    Insts,
                                                    Ninsts,
                                                    al_wrap((Pc + 1)),
                                                    al_put(Env, Dnm, R),
                                                    al_wrap((Fuel - 1)),
                                                    al_wrap((Cyc + 1)),
                                                    St
                                                );
                                            false -> xaire_step_slow_inst(Inst, Fn, Blk, Pc, Env, Fuel, Cyc, St)
                                        end;
                                    false -> xaire_step_slow_inst(Inst, Fn, Blk, Pc, Env, Fuel, Cyc, St)
                                end;
                            false -> xaire_step_slow_inst(Inst, Fn, Blk, Pc, Env, Fuel, Cyc, St)
                        end;
                        AlCase_2 when AlCase_2 =:= 'h.lt'; AlCase_2 =:= 'h.le'; AlCase_2 =:= 'h.gt'; AlCase_2 =:= 'h.ge'; AlCase_2 =:= 'h.num.eq' -> case ((is_list(Args) andalso Args =/= []) andalso
                            al_pairp(al_cdr(Args)) andalso
                            al_null(al_cdr(al_cdr(Args)))) of
                            true ->
                                V0_1 = xaire_fast_var(al_car(Args), Env),
                                V1_1 = xaire_fast_var(al_car(al_cdr(Args)), Env),
                                case (is_number(V0_1) andalso is_number(V1_1)) of
                                    true ->
                                        B = case Tag of
                                            'h.lt' -> (V0_1 < V1_1);
                                            'h.le' -> (V0_1 =< V1_1);
                                            'h.gt' -> (V0_1 > V1_1);
                                            'h.ge' -> (V0_1 >= V1_1);
                                            _ -> (V0_1 == V1_1)
                                        end,
                                        xaire_step_loop_fast(
                                            Fn,
                                            Blk,
                                            Insts,
                                            Ninsts,
                                            al_wrap((Pc + 1)),
                                            al_put(Env, Dnm, case al_truthy(B) of
                                                true -> ['xaire-b1', true];
                                                false -> ['xaire-b1', nil]
                                            end),
                                            al_wrap((Fuel - 1)),
                                            al_wrap((Cyc + 1)),
                                            St
                                        );
                                    false -> xaire_step_slow_inst(Inst, Fn, Blk, Pc, Env, Fuel, Cyc, St)
                                end;
                            false -> xaire_step_slow_inst(Inst, Fn, Blk, Pc, Env, Fuel, Cyc, St)
                        end;
                        AlCase_3 when AlCase_3 =:= 'h.fx.add'; AlCase_3 =:= 'h.fx.sub'; AlCase_3 =:= 'h.fx.mul'; AlCase_3 =:= 'h.fx.and'; AlCase_3 =:= 'h.fx.or'; AlCase_3 =:= 'h.fx.xor'; AlCase_3 =:= 'h.fx.shl'; AlCase_3 =:= 'h.fx.shr' -> case ((is_list(Args) andalso Args =/= []) andalso
                            al_pairp(al_cdr(Args)) andalso
                            al_null(al_cdr(al_cdr(Args)))) of
                            true ->
                                V0_2 = xaire_fast_var(al_car(Args), Env),
                                V1_2 = xaire_fast_var(al_car(al_cdr(Args)), Env),
                                case (al_truthy(xaire_fixnum_p(V0_2)) andalso al_truthy(xaire_fixnum_p(V1_2))) of
                                    true ->
                                        R_1 = case Tag of
                                            'h.fx.add' -> al_wrap((V0_2 + V1_2));
                                            'h.fx.sub' -> al_wrap((V0_2 - V1_2));
                                            'h.fx.mul' -> al_wrap((V0_2 * V1_2));
                                            'h.fx.and' -> (V0_2 band V1_2);
                                            'h.fx.or' -> (V0_2 bor V1_2);
                                            'h.fx.xor' -> (V0_2 bxor V1_2);
                                            'h.fx.shl' -> al_wrap((V0_2 bsl ((V1_2 band 63) band 63)));
                                            _ -> (V0_2 bsr ((V1_2 band 63) band 63))
                                        end,
                                        xaire_step_loop_fast(
                                            Fn,
                                            Blk,
                                            Insts,
                                            Ninsts,
                                            al_wrap((Pc + 1)),
                                            al_put(Env, Dnm, R_1),
                                            al_wrap((Fuel - 1)),
                                            al_wrap((Cyc + 1)),
                                            St
                                        );
                                    false -> xaire_step_slow_inst(Inst, Fn, Blk, Pc, Env, Fuel, Cyc, St)
                                end;
                            false -> xaire_step_slow_inst(Inst, Fn, Blk, Pc, Env, Fuel, Cyc, St)
                        end;
                        AlCase_4 when AlCase_4 =:= 'h.fx.eq'; AlCase_4 =:= 'h.fx.lt'; AlCase_4 =:= 'h.fx.le'; AlCase_4 =:= 'h.fx.gt'; AlCase_4 =:= 'h.fx.ge' -> case ((is_list(Args) andalso Args =/= []) andalso
                            al_pairp(al_cdr(Args)) andalso
                            al_null(al_cdr(al_cdr(Args)))) of
                            true ->
                                V0_3 = xaire_fast_var(al_car(Args), Env),
                                V1_3 = xaire_fast_var(al_car(al_cdr(Args)), Env),
                                case (al_truthy(xaire_fixnum_p(V0_3)) andalso al_truthy(xaire_fixnum_p(V1_3))) of
                                    true ->
                                        B_1 = case Tag of
                                            'h.fx.eq' -> (V0_3 =:= V1_3);
                                            'h.fx.lt' -> (V0_3 < V1_3);
                                            'h.fx.le' -> (V0_3 =< V1_3);
                                            'h.fx.gt' -> (V0_3 > V1_3);
                                            _ -> (V0_3 >= V1_3)
                                        end,
                                        xaire_step_loop_fast(
                                            Fn,
                                            Blk,
                                            Insts,
                                            Ninsts,
                                            al_wrap((Pc + 1)),
                                            al_put(Env, Dnm, case al_truthy(B_1) of
                                                true -> ['xaire-b1', true];
                                                false -> ['xaire-b1', nil]
                                            end),
                                            al_wrap((Fuel - 1)),
                                            al_wrap((Cyc + 1)),
                                            St
                                        );
                                    false -> xaire_step_slow_inst(Inst, Fn, Blk, Pc, Env, Fuel, Cyc, St)
                                end;
                            false -> xaire_step_slow_inst(Inst, Fn, Blk, Pc, Env, Fuel, Cyc, St)
                        end;
                        AlCase_5 when AlCase_5 =:= 'h.eq'; AlCase_5 =:= 'h.ne' -> case ((is_list(Args) andalso Args =/= []) andalso
                            al_pairp(al_cdr(Args)) andalso
                            al_null(al_cdr(al_cdr(Args)))) of
                            true ->
                                V0_4 = xaire_fast_var(al_car(Args), Env),
                                V1_4 = xaire_fast_var(al_car(al_cdr(Args)), Env),
                                case ((not (V0_4 =:= fun xaire_missing_operand/0)) andalso
                                    (not (V1_4 =:= fun xaire_missing_operand/0)) andalso
                                    (not (is_list(V0_4) andalso V0_4 =/= [])) andalso
                                    (not (is_list(V1_4) andalso V1_4 =/= []))) of
                                    true ->
                                        B_2 = case (Tag =:= 'h.eq') of
                                            true -> (V0_4 =:= V1_4);
                                            false -> (not (V0_4 =:= V1_4))
                                        end,
                                        xaire_step_loop_fast(
                                            Fn,
                                            Blk,
                                            Insts,
                                            Ninsts,
                                            al_wrap((Pc + 1)),
                                            al_put(Env, Dnm, case al_truthy(B_2) of
                                                true -> ['xaire-b1', true];
                                                false -> ['xaire-b1', nil]
                                            end),
                                            al_wrap((Fuel - 1)),
                                            al_wrap((Cyc + 1)),
                                            St
                                        );
                                    false -> xaire_step_slow_inst(Inst, Fn, Blk, Pc, Env, Fuel, Cyc, St)
                                end;
                            false -> xaire_step_slow_inst(Inst, Fn, Blk, Pc, Env, Fuel, Cyc, St)
                        end;
                        'h.null?' -> case ((is_list(Args) andalso Args =/= []) andalso al_null(al_cdr(Args))) of
                            true ->
                                V0_5 = xaire_fast_var(al_car(Args), Env),
                                case ((not (V0_5 =:= fun xaire_missing_operand/0)) andalso (not (is_list(V0_5) andalso V0_5 =/= []))) of
                                    true ->
                                        xaire_step_loop_fast(
                                            Fn,
                                            Blk,
                                            Insts,
                                            Ninsts,
                                            al_wrap((Pc + 1)),
                                            al_put(Env, Dnm, case (V0_5 =:= nil orelse V0_5 =:= []) of
                                                true -> ['xaire-b1', true];
                                                false -> ['xaire-b1', nil]
                                            end),
                                            al_wrap((Fuel - 1)),
                                            al_wrap((Cyc + 1)),
                                            St
                                        );
                                    false -> xaire_step_slow_inst(Inst, Fn, Blk, Pc, Env, Fuel, Cyc, St)
                                end;
                            false -> xaire_step_slow_inst(Inst, Fn, Blk, Pc, Env, Fuel, Cyc, St)
                        end;
                        _ -> xaire_step_slow_inst(Inst, Fn, Blk, Pc, Env, Fuel, Cyc, St)
                    end;
                false -> xaire_step_slow_inst(Inst, Fn, Blk, Pc, Env, Fuel, Cyc, St)
            end;
            false -> Term = al_nth(4, Blk),
            Ttag = al_car(Term),
            Targs = al_car(al_cdr(al_cdr(Term))),
            Chkf_1 = xaire_st_chkf(St),
            case (not (Chkf_1 =:= nil orelse Chkf_1 =:= [])) of
                true -> xaire_step_slow_term(Term, Fn, Blk, Pc, Env, Fuel, Cyc, St);
                false ->
                    case Ttag of
                        br -> case ((is_list(Targs) andalso Targs =/= []) andalso
                            al_pairp(al_cdr(Targs)) andalso
                            al_pairp(al_cdr(al_cdr(Targs)))) of
                            true ->
                                Cnd = xaire_fast_var(al_car(Targs), Env),
                                case (Cnd =:= fun xaire_missing_operand/0) of
                                    true -> xaire_step_slow_term(Term, Fn, Blk, Pc, Env, Fuel, Cyc, St);
                                    false ->
                                        Bref = case al_truthy(xaire_b1_true_p(Cnd)) of
                                            true -> al_car(al_cdr(Targs));
                                            false -> al_car(al_cdr(al_cdr(Targs)))
                                        end,
                                        Tblk = maps:get(al_car(al_cdr(Bref)), al_nth(4, Fn), nil),
                                        case (Tblk =:= nil orelse Tblk =:= []) of
                                            true -> xaire_step_slow_term(Term, Fn, Blk, Pc, Env, Fuel, Cyc, St);
                                            false ->
                                                {values, Ok, Nenv} = xaire_bind_edge_fast(
                                                    al_nth(2, Tblk),
                                                    al_car(al_cdr(al_cdr(Bref))),
                                                    Env,
                                                    Env,
                                                    xaire_st_data(St),
                                                    al_nth(6, Fn)
                                                ),
                                                case (Ok =:= nil orelse Ok =:= []) of
                                                    true -> xaire_step_slow_term(Term, Fn, Blk, Pc, Env, Fuel, Cyc, St);
                                                    false ->
                                                        Ni = al_nth(3, Tblk),
                                                        xaire_step_loop_fast(Fn, Tblk, Ni, al_len(Ni), 0, Nenv, al_wrap((Fuel - 1)), al_wrap((Cyc + 1)), St)
                                                end
                                        end
                                end;
                            false -> xaire_step_slow_term(Term, Fn, Blk, Pc, Env, Fuel, Cyc, St)
                        end;
                        jump -> case (al_null(al_car(al_cdr(al_cdr(al_cdr(Term))))) andalso
                            (is_list(Targs) andalso Targs =/= []) andalso
                            (al_car(al_car(Targs)) =:= 'blk-ref') andalso
                            al_null(al_map_get_or(Env, 'xaire-join-results', nil))) of
                            true ->
                                Bref_1 = al_car(Targs),
                                Tblk_1 = maps:get(al_car(al_cdr(Bref_1)), al_nth(4, Fn), nil),
                                case (Tblk_1 =:= nil orelse Tblk_1 =:= []) of
                                    true -> xaire_step_slow_term(Term, Fn, Blk, Pc, Env, Fuel, Cyc, St);
                                    false ->
                                        {values, Ok_1, Nenv_1} = xaire_bind_edge_fast(
                                            al_nth(2, Tblk_1),
                                            al_car(al_cdr(al_cdr(Bref_1))),
                                            Env,
                                            Env,
                                            xaire_st_data(St),
                                            al_nth(6, Fn)
                                        ),
                                        case (Ok_1 =:= nil orelse Ok_1 =:= []) of
                                            true -> xaire_step_slow_term(Term, Fn, Blk, Pc, Env, Fuel, Cyc, St);
                                            false ->
                                                Ni_1 = al_nth(3, Tblk_1),
                                                xaire_step_loop_fast(
                                                    Fn,
                                                    Tblk_1,
                                                    Ni_1,
                                                    al_len(Ni_1),
                                                    0,
                                                    Nenv_1,
                                                    al_wrap((Fuel - 1)),
                                                    al_wrap((Cyc + 1)),
                                                    St
                                                )
                                        end
                                end;
                            false -> xaire_step_slow_term(Term, Fn, Blk, Pc, Env, Fuel, Cyc, St)
                        end;
                        AlCase_6 when AlCase_6 =:= tailcall; AlCase_6 =:= 'tailcall.u' -> case (al_null(al_car(al_cdr(al_cdr(al_cdr(Term))))) andalso
                            al_null(xaire_st_kstk(St)) andalso
                            al_null(xaire_st_astk(St)) andalso
                            (is_list(Targs) andalso Targs =/= []) andalso
                            (not al_null(al_car(al_cdr(al_car(Targs)))))) of
                            true ->
                                Callee = maps:get(al_car(al_cdr(al_car(Targs))), xaire_st_fmap(St), nil),
                                case (Callee =:= nil orelse Callee =:= []) of
                                    true -> xaire_step_slow_term(Term, Fn, Blk, Pc, Env, Fuel, Cyc, St);
                                    false ->
                                        Eblk = maps:get(al_nth(5, Callee), al_nth(4, Callee), nil),
                                        case (not (Eblk =:= nil orelse Eblk =:= [])) of
                                            true ->
                                                {values, Ok_2, Env2} = xaire_bind_call_fast(
                                                    al_nth(2, Callee),
                                                    al_nth(2, Eblk),
                                                    al_cdr(Targs),
                                                    Env,
                                                    xaire_st_data(St),
                                                    al_nth(6, Fn)
                                                ),
                                                case (Ok_2 =:= nil orelse Ok_2 =:= []) of
                                                    true -> xaire_step_slow_term(Term, Fn, Blk, Pc, Env, Fuel, Cyc, St);
                                                    false ->
                                                        Ni_2 = al_nth(3, Eblk),
                                                        St2 = case al_null(xaire_st_cur_clo(St)) of
                                                            true -> St;
                                                            false -> al_put(St, 21, nil)
                                                        end,
                                                        xaire_step_loop_fast(
                                                            Callee,
                                                            Eblk,
                                                            Ni_2,
                                                            al_len(Ni_2),
                                                            0,
                                                            Env2,
                                                            al_wrap((Fuel - 1)),
                                                            al_wrap((Cyc + 1)),
                                                            St2
                                                        )
                                                end;
                                            false -> xaire_step_slow_term(Term, Fn, Blk, Pc, Env, Fuel, Cyc, St)
                                        end
                                end;
                            false -> xaire_step_slow_term(Term, Fn, Blk, Pc, Env, Fuel, Cyc, St)
                        end;
                        _ -> xaire_step_slow_term(Term, Fn, Blk, Pc, Env, Fuel, Cyc, St)
                    end
            end
        end
    end.

%% Main trampoline step loop (100% tail-recursive), returning (values outcome final-tc) with `xa-try` trap unwinding.
% local
% !caps: (!io !try)
% -spec xaire_step_loop(xaae_state()) -> any().
xaire_step_loop(St) ->
    Fn = xaire_st_fn(St),
    Blk = xaire_st_blk(St),
    Insts = al_nth(3, Blk),
    xaire_step_loop_fast(
        Fn,
        Blk,
        Insts,
        al_len(Insts),
        xaire_st_pc(St),
        xaire_st_env(St),
        xaire_st_fuel(St),
        xaire_st_cyc(St),
        St
    ).

%% Coerces a parsed CLI literal argument into the raw AIR-L wrapper expected by an entry parameter's declared type.
% -spec xaire_coerce_cli_arg(any(), any()) -> any().
xaire_coerce_cli_arg(Arg, Pty) ->
    case (Pty =:= "i64") of
        true -> xaire_mk_i64(
            case is_number(Arg) of
                true -> Arg;
                false -> 0
            end
        );
        false -> case (Pty =:= "i32") of
            true -> xaire_mk_int_typed(
                case is_number(Arg) of
                    true -> Arg;
                    false -> 0
                end,
                "i32"
            );
            false -> case (Pty =:= "i16") of
                true -> xaire_mk_int_typed(
                    case is_number(Arg) of
                        true -> Arg;
                        false -> 0
                    end,
                    "i16"
                );
                false -> case (Pty =:= "i8") of
                    true -> xaire_mk_int_typed(
                        case is_number(Arg) of
                            true -> Arg;
                            false -> 0
                        end,
                        "i8"
                    );
                    false -> case (Pty =:= "f64") of
                        true -> xaire_mk_f64(
                            case is_float(Arg) of
                                true -> Arg;
                                false -> case is_number(Arg) of
                                    true -> al_f64(Arg);
                                    false -> 0.0
                                end
                            end
                        );
                        false -> case (Pty =:= "f32") of
                            true -> xaire_mk_f64(
                                xaire_round_f32(
                                    case is_float(Arg) of
                                        true -> Arg;
                                        false -> case is_number(Arg) of
                                            true -> al_f64(Arg);
                                            false -> 0.0
                                        end
                                    end
                                )
                            );
                            false -> case (Pty =:= "b1") of
                                true -> xaire_mk_b1((not (Arg =:= nil orelse Arg =:= [])));
                                false -> case (Pty =:= "ptr") of
                                    true -> xaire_mk_ptr(
                                        case is_number(Arg) of
                                            true -> Arg;
                                            false -> 0
                                        end
                                    );
                                    false -> Arg
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Coerces CLI arguments pairwise against the entry function's parameter list.
% -spec xaire_coerce_cli_args(xaae_any_list(), xaae_any_list(), xaae_any_list()) -> xaae_any_list().
xaire_coerce_cli_args(Args, Params, Acc) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> lists:reverse(Acc);
        false -> case (Params =:= nil orelse Params =:= []) of
            true -> xaire_append(lists:reverse(Acc), Args);
            false -> xaire_coerce_cli_args(
                al_cdr(Args),
                al_cdr(Params),
                al_cons(xaire_coerce_cli_arg(al_car(Args), al_nth(1, al_car(Params))), Acc)
            )
        end
    end.

%% Writes a `raw` data section's byte sequence into virtual memory and yields the updated memory and byte length.
% -spec xaire_write_raw_bytes_loop(xaae_mem_map(), any(), xaae_int_list(), integer()) -> any().
xaire_write_raw_bytes_loop(Mem, Addr, Bs, I) ->
    case (Bs =:= nil orelse Bs =:= []) of
        true -> {values, Mem, I};
        false ->
            xaire_write_raw_bytes_loop(
                xaire_write_byte(Mem, (Addr + I), al_car(Bs)),
                Addr,
                al_cdr(Bs),
                al_wrap((I + 1))
            )
    end.

%% Allocates all `xaire-raw-bytes` module data buffers into virtual memory (8-byte aligned from
%% 0x08000000) and rebinds their data labels to raw pointers.
% -spec xaire_materialize_raw_data_loop(xaae_str_list(), xaae_str_map(), xaae_mem_map(), any()) -> any().
xaire_materialize_raw_data_loop(Keys, Mdata, Mem, Dptr) ->
    case (Keys =:= nil orelse Keys =:= []) of
        true -> {values, Mdata, Mem};
        false ->
            K = al_car(Keys),
            V = maps:get(K, Mdata, nil),
            case al_truthy(xaire_tag_head_p(V, 'xaire-raw-bytes')) of
                true ->
                    {values, Nmem, Nbytes} = xaire_write_raw_bytes_loop(Mem, Dptr, al_nth(1, V), 0),
                    Step = case (Nbytes =< 0) of
                        true -> 8;
                        false -> (al_div((Nbytes + 7), 8) * 8)
                    end,
                    Nmdata = al_put(Mdata, K, xaire_mk_ptr(Dptr)),
                    xaire_materialize_raw_data_loop(al_cdr(Keys), Nmdata, Nmem, (Dptr + Step));
                false -> xaire_materialize_raw_data_loop(al_cdr(Keys), Mdata, Mem, Dptr)
            end
    end.

%% Extracts the concatenated stdout string recorded in TC slot -3 when running with I/O capture enabled.
% -spec xaire_tc_captured_stdout(xaae_mem_map()) -> string().
xaire_tc_captured_stdout(Tc) ->
    Cap = maps:get(-3, Tc, nil),
    case ((is_list(Cap) andalso Cap =/= []) andalso (al_car(Cap) =:= capture)) of
        true -> bytes_concat(lists:reverse(al_cdr(Cap)));
        false -> ""
    end.

%% Materializes raw data, selects the entry function, binds coerced CLI args, and runs the step loop
%% with optional stdout capture into TC slot -3 (returning `(values outcome captured-stdout)`).
% !caps: (!io !try)
% -spec xaire_eval_module_opts(xaae_any_list(), string() | nil, xaae_any_list(), any(), boolean(), boolean()) -> {xaae_any_list(), string()}.
xaire_eval_module_opts(Mod, FnNameOpt, CliArgs, Fuel, CheckFacts, CaptureIo) ->
    Mdata0 = al_nth(2, Mod),
    Fmap = al_nth(3, Mod),
    Forder = al_nth(4, Mod),
    Fname = case (not (FnNameOpt =:= nil orelse FnNameOpt =:= [])) of
        true -> FnNameOpt;
        false -> case maps:is_key("xa_main", Fmap) of
            true -> "xa_main";
            false -> case maps:is_key("main", Fmap) of
                true -> "main";
                false -> al_list_head_or(Forder, "xa_main")
            end
        end
    end,
    EntryFn = maps:get(Fname, Fmap, nil),
    case (EntryFn =:= nil orelse EntryFn =:= []) of
        true -> {values, [trap, "user", ("function not found: " ++ Fname)], ""};
        false ->
            {values, Mdata, Mem} = xaire_materialize_raw_data_loop(maps:keys(Mdata0), Mdata0, #{}, 134217728),
            Fparams = al_nth(2, EntryFn),
            Cargs = xaire_coerce_cli_args(CliArgs, Fparams, nil),
            Bmap = al_nth(4, EntryFn),
            Eblk = maps:get(al_nth(5, EntryFn), Bmap, nil),
            Tc0 = xaire_tc_init(),
            Tc = case al_truthy(CaptureIo) of
                true -> al_put(Tc0, -3, [capture]);
                false -> Tc0
            end,
            {values, Ok, Env1} = xaire_bind_params_loop(Fparams, Cargs, #{}, CheckFacts, #{}, Mem, Fname),
            case (Ok =:= nil orelse Ok =:= []) of
                true -> {values, Env1, ""};
                false ->
                    {values, Ok2, Env2} = xaire_bind_params_loop(al_nth(2, Eblk), Cargs, Env1, CheckFacts, #{}, Mem, (Fname ++ ":entry")),
                    case (Ok2 =:= nil orelse Ok2 =:= []) of
                        true -> {values, Env2, ""};
                        false ->
                            {values, Res, FinalTc} = xaire_step_loop(
                                al_vec([
                                    EntryFn,
                                    Eblk,
                                    0,
                                    Env2,
                                    nil,
                                    nil,
                                    nil,
                                    1,
                                    #{},
                                    #{},
                                    Mem,
                                    xaire_hp_init(),
                                    Tc,
                                    Fuel,
                                    0,
                                    Mdata,
                                    Fmap,
                                    CheckFacts,
                                    1,
                                    0,
                                    #{},
                                    nil
                                ])
                            ),
                            Erets = al_nth(3, EntryFn),
                            En = xaire_list_len(Erets),
                            Fres = case ((is_list(Res) andalso Res =/= []) andalso
                                (al_car(Res) =:= done) andalso
                                (not al_truthy(xaire_var_results_p(al_nth(7, EntryFn)))) andalso
                                (En >= 1) andalso
                                (xaire_list_len(al_cdr(Res)) < En)) of
                                true -> al_cons(done, xaire_fit_mv_vals(al_cdr(Res), En, nil));
                                false -> Res
                            end,
                            {values, Fres, xaire_tc_captured_stdout(FinalTc)}
                    end
            end
    end.

%% Materializes raw data, selects the entry function (`--call`, `xa_main`, `main`, or first func),
%% binds coerced CLI args, and starts the trampoline step loop.
% !caps: (!io !try)
% -spec xaire_eval_module(xaae_any_list(), string() | nil, xaae_any_list(), any(), boolean()) -> xaae_any_list().
xaire_eval_module(Mod, FnNameOpt, CliArgs, Fuel, CheckFacts) ->
    {values, Res, _Out} = xaire_eval_module_opts(Mod, FnNameOpt, CliArgs, Fuel, CheckFacts, nil),
    Res.

%% Parses an AIR module source string and executes it, turning parse failures into `(trap "parse" ...)` results.
% !caps: (!io !try)
% -spec xaire_run_src(any(), string() | nil, xaae_any_list(), any(), boolean()) -> xaae_any_list().
xaire_run_src(Src, FnName, Args, Fuel, CheckFacts) ->
    Mr = xaire_parse_module(Src),
    case al_truthy(xaire_err_p(Mr)) of
        true -> [trap, "parse", al_cdr(Mr)];
        false -> xaire_eval_module(al_cdr(Mr), FnName, Args, Fuel, CheckFacts)
    end.

%% Parses and runs an AIR module with stdout capture enabled, returning `(values outcome captured-stdout)`.
% !caps: (!io !try)
% -spec xaire_run_src_io(any(), string() | nil, xaae_any_list(), any(), boolean()) -> {xaae_any_list(), string()}.
xaire_run_src_io(Src, FnName, Args, Fuel, CheckFacts) ->
    Mr = xaire_parse_module(Src),
    case al_truthy(xaire_err_p(Mr)) of
        true -> {values, [trap, "parse", al_cdr(Mr)], ""};
        false -> xaire_eval_module_opts(al_cdr(Mr), FnName, Args, Fuel, CheckFacts, true)
    end.

%% Formats a terminal interpreter outcome (`done`, `trap`, or `fact-fail`) into its canonical CLI/test output line.
% -spec xaire_res_ok_str(xaae_any_list()) -> string().
xaire_res_ok_str(Res) ->
    case (al_car(Res) =:= done) of
        true -> Vs = al_cdr(Res),
        case (Vs =:= nil orelse Vs =:= []) of
            true -> "(values)";
            false -> case al_null(al_cdr(Vs)) of
                true -> xaire_format_val(al_car(Vs));
                false -> ("(values " ++ (xaire_join_sp(xaire_fmt_vals_list(Vs, nil)) ++ ")"))
            end
        end;
        false -> case (al_car(Res) =:= trap) of
            true -> ("(trap " ++ (al_nth(1, Res) ++ (" " ++ (format_sexp(al_nth(2, Res)) ++ ")"))));
            false -> ("(fact-fail " ++ (format_sexp(al_nth(1, Res)) ++ ")"))
        end
    end.

%% Executes one self-test AIR module against an expected result tag/value and records its pass/fail entry.
% local
% !caps: (!io !try)
% -spec xaire_st_check(string(), string(), string() | nil, xaae_any_list(), any(), boolean(), atom(), string(), xaae_st_list()) -> xaae_st_list().
xaire_st_check(Name, Src, Fn, Args, Fuel, Chk, ExpTag, ExpVal, Acc) ->
    {values, Res, _Out} = xaire_run_src_io(Src, Fn, Args, Fuel, Chk),
    Tag = al_car(Res),
    Pass = case (not (Tag =:= ExpTag)) of
        true -> nil;
        false -> case (ExpTag =:= done) of
            true -> (xaire_res_ok_str(Res) =:= ExpVal);
            false -> case (ExpTag =:= trap) of
                true -> (al_nth(1, Res) =:= ExpVal);
                false -> case (ExpTag =:= 'fact-fail') of
                    true -> true;
                    false -> nil
                end
            end
        end
    end,
    al_cons(al_vec([Name, Pass, xaire_res_ok_str(Res), ExpVal]), Acc).

%% Executes one self-test AIR module with stdout capture and verifies both outcome and exact stdout bytes.
% local
% !caps: (!io !try)
% -spec xaire_st_check_io(string(), string(), string() | nil, xaae_any_list(), any(), boolean(), atom(), string(), string(), xaae_st_list()) -> xaae_st_list().
xaire_st_check_io(Name, Src, Fn, Args, Fuel, Chk, ExpTag, ExpVal, ExpOut, Acc) ->
    {values, Res, Out} = xaire_run_src_io(Src, Fn, Args, Fuel, Chk),
    Tag = al_car(Res),
    ResOk = case (not (Tag =:= ExpTag)) of
        true -> nil;
        false -> case (ExpTag =:= done) of
            true -> (xaire_res_ok_str(Res) =:= ExpVal);
            false -> case (ExpTag =:= trap) of
                true -> (al_nth(1, Res) =:= ExpVal);
                false -> case (ExpTag =:= 'fact-fail') of
                    true -> true;
                    false -> nil
                end
            end
        end
    end,
    Pass = case al_truthy(ResOk) of true -> (Out =:= ExpOut); false -> nil end,
    al_cons(al_vec([
    Name,
    Pass,
    (xaire_res_ok_str(Res) ++ (" stdout=" ++ format_sexp(Out))),
    (ExpVal ++ (" stdout=" ++ format_sexp(ExpOut)))
]), Acc).

%% Runs the built-in AIR-H, AIR-L, TCO, arena, catch-ret, IEEE-754/FMA, SIMD, atomic,
%% fact-check, and privileged-op regression suite.
% !caps: (!io !try)
% -spec xaire_run_all_self_tests() -> xaae_st_list().
xaire_run_all_self_tests() ->
    Acc = nil,
    M1 = "(air-module m1\n                (func sum-list ((xs val) (acc val)) -> (val)\n                  (block entry ((xs val) (acc val))\n                    (= (c b1) (h.null? xs))\n                    (br c done step))\n                  (block done () (ret acc))\n                  (block step ()\n                    (= p (h.refine xs (kind pair)))\n                    (= tl (h.cdr p))\n                    (= hd (h.car p))\n                    (= s (h.add acc hd))\n                    (jump entry tl s)))\n                (func xa_main () -> (val)\n                  (block entry ()\n                    (= n0 (h.const nil))\n                    (= c4 (h.const 40)) (= l4 (h.cons c4 n0))\n                    (= c3 (h.const 30)) (= l3 (h.cons c3 l4))\n                    (= c2 (h.const 20)) (= l2 (h.cons c2 l3))\n                    (= c1 (h.const 10)) (= l1 (h.cons c1 l2))\n                    (= z (h.const 0))\n                    (= r (call sum-list l1 z))\n                    (ret r))))",
    Acc_1 = xaire_st_check("1.airh_sum_list", M1, "xa_main", nil, 100000, true, done, "100", Acc),
    M2 = "(air-module m2\n                (func fact ((n val) (acc val)) -> (val)\n                  (block entry ((n val) (acc val))\n                    (= one (h.const 1))\n                    (= done? (h.le n one))\n                    (br done? bdone bstep))\n                  (block bdone () (ret acc))\n                  (block bstep ()\n                    (= one2 (h.const 1))\n                    (= n1 (h.sub n one2))\n                    (= acc1 (h.mul acc n))\n                    (tailcall fact n1 acc1)))\n                (func xa_main () -> (val)\n                  (block entry ()\n                    (= n (h.const 25))\n                    (= a (h.const 1))\n                    (= r (call fact n a))\n                    (ret r))))",
    Acc_2 = xaire_st_check(
        "2.airh_fact25_bigint",
        M2,
        "xa_main",
        nil,
        100000,
        true,
        done,
        "15511210043330985984000000",
        Acc_1
    ),
    M3 = "(air-module m3\n                (func ping ((n val) (acc val)) -> (val)\n                  (block entry ((n val) (acc val))\n                    (= z (h.const 0))\n                    (= c (h.le n z))\n                    (br c done step))\n                  (block done () (ret acc))\n                  (block step ()\n                    (= one (h.const 1))\n                    (= n1 (h.sub n one))\n                    (= a1 (h.add acc one))\n                    (tailcall pong n1 a1)))\n                (func pong ((n val) (acc val)) -> (val)\n                  (block entry ((n val) (acc val))\n                    (= z (h.const 0))\n                    (= c (h.le n z))\n                    (br c done step))\n                  (block done () (ret acc))\n                  (block step ()\n                    (= one (h.const 1))\n                    (= n1 (h.sub n one))\n                    (= a1 (h.add acc one))\n                    (tailcall ping n1 a1)))\n                (func xa_main () -> (val)\n                  (block entry ()\n                    (= n (h.const 50000))\n                    (= z (h.const 0))\n                    (tailcall ping n z))))",
    Acc_3 = xaire_st_check("3.mutual_tco_50000", M3, "xa_main", nil, 2000000, nil, done, "50000", Acc_2),
    M4 = "(air-module m4\n                (func xa_main () -> (val val)\n                  (block entry ()\n                    (= m (h.const -1152921504606846976))\n                    (= neg1 (h.const -1))\n                    (= big (h.div m neg1))\n                    (= fxw (h.fx.div m neg1))\n                    (ret big fxw))))",
    Acc_4 = xaire_st_check(
        "4.hdiv_vs_hfxdiv",
        M4,
        "xa_main",
        nil,
        10000,
        nil,
        done,
        "(values 1152921504606846976 -1152921504606846976)",
        Acc_3
    ),
    M5 = "(air-module m5\n                (func xa_main () -> (val)\n                  (block entry ()\n                    (= a (h.const 10)) (= b (h.const 0))\n                    (= r (h.div a b)) (ret r))))",
    Acc_5 = xaire_st_check("5.hdiv_div0_trap", M5, "xa_main", nil, 1000, nil, trap, "div0", Acc_4),
    M6 = "(air-module m6\n                (func xa_main () -> (val)\n                  (block entry ()\n                    (= a (h.const 1152921504606846975))\n                    (= one (h.const 1))\n                    (= w (h.fx.add a one))\n                    (= s65 (h.const 65))\n                    (= sh (h.fx.shl one s65))\n                    (= xr (h.fx.xor sh one))\n                    (= res (h.fx.add w xr))\n                    (ret res))))",
    Acc_6 = xaire_st_check(
        "6.hfx_wrap_shift64",
        M6,
        "xa_main",
        nil,
        1000,
        nil,
        done,
        "-1152921504606846973",
        Acc_5
    ),
    M7 = "(air-module m7\n                (func xa_main () -> (val)\n                  (block entry ()\n                    (= c1 (h.const 10)) (= c2 (h.const 20)) (= c3 (h.const 30))\n                    (= v (h.vec.new c1 c2 c3))\n                    (= neg1 (h.const -1))\n                    (= last (h.vec.ref v neg1))\n                    (= i1 (h.const 1)) (= c99 (h.const 99))\n                    (= v2 (h.vec.set.reuse v i1 c99))\n                    (= mid (h.vec.ref v2 i1))\n                    (= ln (h.vec.len v2))\n                    (= s1 (h.add last mid))\n                    (= s2 (h.add s1 ln))\n                    (ret s2))))",
    Acc_7 = xaire_st_check("7.hvec_ops_neg_reuse", M7, "xa_main", nil, 1000, nil, done, "132", Acc_6),
    M7b = "(air-module m7b\n                 (func xa_main () -> (val)\n                   (block entry ()\n                     (= c1 (h.const 1))\n                     (= v (h.vec.new c1))\n                     (= i5 (h.const 5))\n                     (= r (h.vec.ref v i5))\n                     (ret r))))",
    Acc_8 = xaire_st_check("8.hvec_bounds_trap", M7b, "xa_main", nil, 1000, nil, trap, "bounds", Acc_7),
    M9 = "(air-module m9\n                (func add-k ((k val) (x val)) -> (val)\n                  (block entry ((k val) (x val))\n                    (= s (h.add k x)) (ret s)))\n                (func xa_main () -> (val)\n                  (block entry ()\n                    (= k (h.const 7))\n                    (= clo (h.clo.new add-k k))\n                    (= arg (h.const 35))\n                    (= cv (call.clo clo arg))\n                    (= s1 (h.const (str \"ab\"))) (= s2 (h.const (str \"cd\")))\n                    (= sc (h.str.cat s1 s2))\n                    (= sl (h.str.len sc))\n                    (= i2 (h.const 2))\n                    (= ch (h.str.byte sc i2))\n                    (= mp0 (h.const (quote nil)))\n                    (= r1 (h.add cv sl))\n                    (= r2 (h.add r1 ch))\n                    (ret r2))))",
    Acc_9 = xaire_st_check("9.hclo_and_hstr", M9, "xa_main", nil, 1000, nil, done, "145", Acc_8),
    M9b = "(air-module m9b\n                 (func xa_main ((m val)) -> (val)\n                   (block entry ((m val))\n                     (= k1 (h.const (sym a))) (= v1 (h.const 11))\n                     (= k2 (h.const (sym b))) (= v2 (h.const 31))\n                     (= m1 (h.map.put m k1 v1))\n                     (= m2 (h.map.put.reuse m1 k2 v2))\n                     (= g1 (h.map.get m2 k1))\n                     (= g2 (h.map.get m2 k2))\n                     (= s (h.add g1 g2))\n                     (ret s))))",
    Acc_10 = xaire_st_check("10.hmap_put_get", M9b, "xa_main", [#{}], 1000, nil, done, "42", Acc_9),
    M11 = "(air-module m11\n                 (func thrower ((x val) (y val)) -> (val)\n                   (block entry ((x val) (y val))\n                     (h.arena.enter)\n                     (= p (h.cons x y))\n                     (h.catch-ret x y p)))\n                 (func mid ((a val) (b val)) -> (val val val)\n                   (block entry ((a val) (b val))\n                     (= r (call thrower a b))\n                     (ret r r r)))\n                 (func xa_main () -> (val val val)\n                   (block entry ()\n                     (= a (h.const 10)) (= b (h.const 20))\n                     (h.catch.enter (blk caught))\n                     (= (r1 r2 r3) (call mid a b))\n                     (h.catch.exit)\n                     (ret r1 r2 r3))\n                   (block caught ((v0 val) (v1 val) (vp val))\n                     (= hd (h.car vp))\n                     (= tl (h.cdr vp))\n                     (= s (h.add hd tl))\n                     (ret v0 v1 s))))",
    Acc_11 = xaire_st_check(
        "11.catch_ret_mv_unwind",
        M11,
        "xa_main",
        nil,
        1000,
        nil,
        done,
        "(values 10 20 30)",
        Acc_10
    ),
    M12 = "(air-module m12\n                 (func xa_main () -> (val)\n                   (block entry ()\n                     (h.arena.enter)\n                     (= a (h.const 11)) (= b (h.const 22))\n                     (= p (h.cons a b))\n                     (= p2 (h.arena.exit p))\n                     (= x (h.car p2))\n                     (= y (h.cdr p2))\n                     (= s (h.add x y))\n                     (ret s))))",
    Acc_12 = xaire_st_check("12.arena_evac_ok", M12, "xa_main", nil, 1000, nil, done, "33", Acc_11),
    M12b = "(air-module m12b\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (h.arena.enter)\n                      (= a (h.const 11)) (= b (h.const 22))\n                      (= dead (h.cons a b))\n                      (= keep (h.const 7))\n                      (= _k (h.arena.exit keep))\n                      (= boom (h.car dead))\n                      (ret boom))))",
    Acc_13 = xaire_st_check(
        "13.arena_uaf_trap",
        M12b,
        "xa_main",
        nil,
        1000,
        nil,
        trap,
        "arena-use-after-free",
        Acc_12
    ),
    M14 = "(air-module m14\n                 (func xa_main () -> (val val)\n                   (block entry ()\n                     (= a (h.const 1)) (= b (h.const 2))\n                     (jump swapped b a))\n                   (block swapped ((x val) (y val))\n                     (ret x y))))",
    Acc_14 = xaire_st_check("14.block_param_swap", M14, "xa_main", nil, 1000, nil, done, "(values 2 1)", Acc_13),
    M14b = "(air-module m14b\n                  (func xa_main () -> (val)\n                    (block entry () (jump loop))\n                    (block loop () (h.fuel) (jump loop))))",
    Acc_15 = xaire_st_check("15.fuel_trap", M14b, "xa_main", nil, 200, nil, trap, "fuel", Acc_14),
    M16 = "(air-module m16\n                 (func xa_main () -> (i64 i64 i64)\n                   (block entry ()\n                     (= (p ptr) (l.alloc (i 24) (i 2056)))\n                     (l.store i64 p (i 8) (i 111))\n                     (l.store i64 p (i 16) (i 222))\n                     (= (v val) (l.tag p (i 1)))\n                     (= (c0 i64) (l.load i64 v (i 7)))\n                     (= (c1 i64) (l.load i64 v (i 15)))\n                     (= (hdr i64) (l.load i64 v (i -1)))\n                     (ret c0 c1 hdr))))",
    Acc_16 = xaire_st_check(
        "16.airl_tag_folded_mem",
        M16,
        "xa_main",
        nil,
        1000,
        nil,
        done,
        "(values 111 222 2056)",
        Acc_15
    ),
    M17 = "(air-module m17\n                 (func xa_main () -> (i64 b1 i64 b1 i64 b1)\n                   (block entry ()\n                     (= ((s1 i64) (ov1 b1)) (l.add.ovf (i 9223372036854775807) (i 1)))\n                     (= ((p1 i64) (ov2 b1)) (l.mul.ovf (i 4294967296) (i 4294967296)))\n                     (= ((d1 i64) (bw b1)) (l.sub.c (i 1) (i 2)))\n                     (ret s1 ov1 p1 ov2 d1 bw))))",
    Acc_17 = xaire_st_check(
        "17.airl_ovf_carry",
        M17,
        "xa_main",
        nil,
        1000,
        nil,
        done,
        "(values -9223372036854775808 t 0 t -1 t)",
        Acc_16
    ),
    M18 = "(air-module m18\n                 (func xa_main () -> (i64 i64 val val val val)\n                   (block entry ()\n                     (= (q i64) (l.sdiv (i -9223372036854775808) (i -1)))\n                     (= (r i64) (l.srem (i -9223372036854775808) (i -1)))\n                     (= lo (l.fix.word q) (facts fix))\n                     (= hi (l.fix.word (i 9223372036854775807)) (facts fix))\n                     (= neg (l.fix.word (i -7)) (facts fix))\n                     (= small (l.fix.word (i 15)) (facts fix))\n                     (ret q r lo hi neg small))))",
    Acc_18 = xaire_st_check(
        "18.airl_sdiv_min_neg1",
        M18,
        "xa_main",
        nil,
        1000,
        true,
        done,
        "(values -9223372036854775808 0 -1152921504606846976 1152921504606846975 -1 1)",
        Acc_17
    ),
    M18b = "(air-module m18b\n                  (func xa_main () -> (i64)\n                    (block entry ()\n                      (= (q i64) (l.sdiv (i 7) (i 0)))\n                      (ret q))))",
    Acc_19 = xaire_st_check("19.airl_sdiv_div0", M18b, "xa_main", nil, 1000, nil, trap, "div0", Acc_18),
    M20 = "(air-module m20\n                 (func xa_main () -> (i64 i64 i64 i64)\n                   (block entry ()\n                     (= (z1 i64) (l.clz (i 0)))\n                     (= (z2 i64) (l.ctz (i 0)))\n                     (= (rr i64) (l.rotr32 (i 1) (i 1)))\n                     (= (pc i64) (l.popcnt (i 255)))\n                     (ret z1 z2 rr pc))))",
    Acc_20 = xaire_st_check(
        "20.airl_clz_ctz_rotr32",
        M20,
        "xa_main",
        nil,
        1000,
        nil,
        done,
        "(values 64 64 2147483648 8)",
        Acc_19
    ),
    M21 = "(air-module m21\n                 (func xa_main () -> (i64 i64 i64)\n                   (block entry ()\n                     (= (i1 i64) (l.cvt.i64.f64 (f nan)))\n                     (= (i2 i64) (l.cvt.i64.f64 (f 1e30)))\n                     (= (a f64) (l.fadd (f 1.0) (f #x3cb0000000000000)))\n                     (= (b f64) (l.fsub (f 1.0) (f #x3cb0000000000000)))\n                     (= (fm f64) (l.fma a b (f -1.0)))\n                     (= (fb i64) (l.bitcast i64 fm))\n                     (ret i1 i2 fb))))",
    Acc_21 = xaire_st_check(
        "21.airl_f64_sentinel_fma",
        M21,
        "xa_main",
        nil,
        1000,
        nil,
        done,
        "(values -9223372036854775808 -9223372036854775808 -5084563979301289984)",
        Acc_20
    ),
    M22 = "(air-module m22\n                 (func xa_main () -> (i64 b1 i64 i64)\n                   (block entry ()\n                     (= (p ptr) (l.alloc (i 16) (i 8)))\n                     (l.store i64 p (i 8) (i 10))\n                     (= ((old1 i64) (ok1 b1)) (l.cas i64 p (i 8) (i 10) (i 25)) (ord acqrel))\n                     (= (old2 i64) (l.xadd i64 p (i 8) (i 5)) (ord acqrel))\n                     (= (fin i64) (l.load.acq i64 p (i 8)) (ord acq))\n                     (ret old1 ok1 old2 fin))))",
    Acc_22 = xaire_st_check(
        "22.airl_atomics",
        M22,
        "xa_main",
        nil,
        1000,
        nil,
        done,
        "(values 10 t 25 30)",
        Acc_21
    ),
    M22b = "(air-module m22b\n                  (func xa_main () -> (i64)\n                    (block entry ()\n                      (= (p ptr) (l.alloc (i 16) (i 8)))\n                      (= (r i64) (l.xadd i64 p (i 3) (i 1)) (ord acqrel))\n                      (ret r))))",
    Acc_23 = xaire_st_check("23.airl_atomic_misaligned", M22b, "xa_main", nil, 1000, nil, trap, "bounds", Acc_22),
    M24 = "(air-module m24\n                 (func xa_main () -> (i64)\n                   (block entry ()\n                     (= (va (v f64 4)) (v.broadcast (type (v f64 4)) (f 2.0)))\n                     (= (vb (v f64 4)) (v.broadcast (type (v f64 4)) (f 3.0)))\n                     (= (vc (v f64 4)) (v.broadcast (type (v f64 4)) (f 1.5)))\n                     (= (vd (v f64 4)) (v.fma va vb vc))\n                     (= (sum f64) (v.reduce add vd))\n                     (= (res i64) (l.cvt.i64.f64 sum))\n                     (ret res))))",
    Acc_24 = xaire_st_check("24.airl_simd_vfma_reduce", M24, "xa_main", nil, 1000, nil, done, "30", Acc_23),
    M25 = "(air-module m25\n                 (func xa_main ((xs val (kind pair)) (n val (fix (range 1 10) nonzero))) -> (val)\n                   (block entry ((xs val (kind pair)) (n val (fix (range 1 10) nonzero)))\n                     (= p (h.refine xs (tag 1)))\n                     (= hd (h.car p))\n                     (= s (h.add hd n))\n                     (ret s))))",
    Acc_25 = xaire_st_check("25.check_facts_pass", M25, "xa_main", [[32], 10], 1000, true, done, "42", Acc_24),
    M25b = "(air-module m25b\n                  (func xa_main ((xs val)) -> (val)\n                    (block entry ((xs val))\n                      (= p (h.refine xs (kind pair)))\n                      (ret p))))",
    Acc_26 = xaire_st_check(
        "26.check_facts_bad_kind",
        M25b,
        "xa_main",
        [99],
        1000,
        true,
        'fact-fail',
        "",
        Acc_25
    ),
    M25c = "(air-module m25c\n                  (func xa_main ((n val nonzero)) -> (val)\n                    (block entry ((n val nonzero)) (ret n))))",
    Acc_27 = xaire_st_check(
        "27.check_facts_bad_nonzero",
        M25c,
        "xa_main",
        [0],
        1000,
        true,
        'fact-fail',
        "",
        Acc_26
    ),
    M25d = "(air-module m25d\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (= x (h.const 15) (facts (range 0 10)))\n                      (ret x))))",
    Acc_28 = xaire_st_check(
        "28.check_facts_bad_range",
        M25d,
        "xa_main",
        nil,
        1000,
        true,
        'fact-fail',
        "",
        Acc_27
    ),
    M26 = "(air-module m26\n                 (func xa_main () -> (val)\n                   (block entry ()\n                     (= c1 (h.const 1)) (= c2 (h.const 2)) (= c3 (h.const 3))\n                     (= v (h.vec.new c1 c2 c3))\n                     (= n (h.vec.len v) (facts (len-of v)))\n                     (ret n))))",
    Acc_29 = xaire_st_check("29.check_facts_len_of", M26, "xa_main", nil, 1000, true, done, "3", Acc_28),
    M30 = "(air-module m30\n                 (func xa_main () -> (i64 val)\n                   (block entry ()\n                     (= k (h.const (sym beta)))\n                     (h.case k ((alpha (b_a)) (beta (b_b))) (default (b_def))))\n                   (block b_a () (= r0 (h.const 1)) (ret (i 0) r0))\n                   (block b_b ()\n                     (= f1 (h.f64.box (f 3.5)))\n                     (= (f2 f64) (h.f64.unbox f1))\n                     (= (f7 f64) (l.fmul f2 (f 2.0)))\n                     (= (i2 i64) (l.cvt.i64.f64 f7))\n                     (= st (h.struct.new raw-i64-struct i2 (i 35)))\n                     (= (v1 i64) (h.struct.get raw-i64-struct st (i 0)))\n                     (= (v2 i64) (h.struct.get raw-i64-struct st (i 1)))\n                     (= (sum i64) (l.add v1 v2))\n                     (= c1 (h.const 1)) (= c2 (h.const 2)) (= cnil (h.const nil))\n                     (= xs1 (h.cons c2 cnil))\n                     (= xs (h.cons c1 xs1))\n                     (= rev (h.rev.reuse xs))\n                     (= h2 (h.car rev))\n                     (= c40 (h.const 40))\n                     (= res (h.add c40 h2))\n                     (ret sum res))\n                   (block b_def () (= r9 (h.const 0)) (ret (i 0) r9))))",
    Acc_30 = xaire_st_check(
        "30.hcase_struct_f64_rev",
        M30,
        "xa_main",
        nil,
        1000,
        nil,
        done,
        "(values 42 42)",
        Acc_29
    ),
    M31 = "(air-module m31\n                 (func thrower ((x val)) -> (val)\n                   (block entry ((x val))\n                     (h.catch-ret x)))\n                 (func mid ((x val)) -> (val val val)\n                   (block entry ((x val))\n                     (h.catch.enter (blk caught))\n                     (= z (call thrower x))\n                     (h.catch.exit)\n                     (ret z z z))\n                   (block caught ((a val) (b val) (c val))\n                     (ret a b c)))\n                 (func xa_main () -> (val val val)\n                   (block entry ()\n                     (= v (h.const 42))\n                     (= (r1 r2 r3) (call mid v))\n                     (ret r1 r2 r3))))",
    Acc_31 = xaire_st_check(
        "31.catch_ret_nonroot_mv_pad",
        M31,
        "xa_main",
        nil,
        1000,
        nil,
        done,
        "(values 42 nil nil)",
        Acc_30
    ),
    M31b = "(air-module m31b\n                  (func thrower () -> (val)\n                    (block entry ()\n                      (= a (h.const 1)) (= b (h.const 2)) (= c (h.const 3))\n                      (h.catch-ret a b c)))\n                  (func xa_main () -> (val val)\n                    (block entry ()\n                      (= ex (h.const 99))\n                      (h.catch.enter (blk caught ex))\n                      (= _r (call thrower))\n                      (h.catch.exit)\n                      (ret ex ex))\n                    (block caught ((k val) (v0 val))\n                      (ret k v0))))",
    Acc_32 = xaire_st_check(
        "31b.catch_ret_extra_trunc",
        M31b,
        "xa_main",
        nil,
        1000,
        nil,
        done,
        "(values 99 1)",
        Acc_31
    ),
    M32 = "(air-module m32\n                 (func xa_main () -> (i64 i64 i64 i64)\n                   (block entry ()\n                     (= (a f64) (l.fadd (f 1.25) (f 0.0)))\n                     (= (b f64) (l.fadd (f #x3ff0000000000002) (f 0.0)))\n                     (= (f_neg f64) (l.fma a b (f #xb370000000000000)))\n                     (= (b_neg i64) (l.bitcast i64 f_neg))\n                     (= (sub32 i32) (l.bitcast i32 (f #x3800000000000000)))\n                     (= (sub64 i64) (l.zext i64 sub32))\n                     (= (c32 f64) (l.fsub (f #x3e70000000000000) (f #x3ca0000000000000)))\n                     (= (r32 f32) (l.fma (f #x3ff0000020000000) (f 1.0) c32))\n                     (= (rb32 i32) (l.bitcast i32 r32))\n                     (= (rb64 i64) (l.zext i64 rb32))\n                     (= (vf (v f32 2)) (v.broadcast (type (v f32 2)) (f #x3ff0000020000000)))\n                     (= (vone (v f32 2)) (v.broadcast (type (v f32 2)) (f 1.0)))\n                     (= (vc32 (v f32 2)) (v.broadcast (type (v f32 2)) c32))\n                     (= (vsum_v (v f32 2)) (v.fma vf vone vc32))\n                     (= (vsum f32) (v.reduce add vsum_v))\n                     (= (vsb i32) (l.bitcast i32 vsum))\n                     (= (vs64 i64) (l.zext i64 vsb))\n                     (ret b_neg sub64 rb64 vs64))))",
    Acc_33 = xaire_st_check(
        "32.fma_sticky_f32subnorm_directf32",
        M32,
        "xa_main",
        nil,
        1000,
        nil,
        done,
        "(values 4608308318706860034 4194304 1065353217 1073741826)",
        Acc_32
    ),
    M33 = "(air-module m33\n                 (func xa_main () -> (i64 i64 i64)\n                   (block entry ()\n                     (= (va (v f64 2)) (v.broadcast (type (v f64 2)) (f 2.5)))\n                     (= (vb (v f64 2)) (v.broadcast (type (v f64 2)) (f 2.5)))\n                     (= (vc (v f64 2)) (v.cmpeq va vb))\n                     (= (m64 i64) (v.movemask vc))\n                     (= (fa (v f32 4)) (v.broadcast (type (v f32 4)) (f 1.5)))\n                     (= (fb (v f32 4)) (v.broadcast (type (v f32 4)) (f 1.5)))\n                     (= (fc (v f32 4)) (v.cmpeq fa fb))\n                     (= (m32 i64) (v.movemask (type (v f32 4)) fc))\n                     (= (rmin f64) (v.reduce (sym min) (type (v f64 2)) va))\n                     (= (ri i64) (l.cvt.i64.f64 rmin))\n                     (ret m64 m32 ri))))",
    Acc_34 = xaire_st_check(
        "33.simd_float_cmpeq_movemask",
        M33,
        "xa_main",
        nil,
        1000,
        nil,
        done,
        "(values 3 15 2)",
        Acc_33
    ),
    M33a = "(air-module m33a\n                  (func xa_main () -> (i64 i64 i64 i64)\n                    (block entry ()\n                      (= (p ptr) (l.alloc (i 24) (i 8)))\n                      (l.store i64 p (i 0) (i 34359738363))\n                      (l.store i64 p (i 8) (i 47244640265))\n                      (= (a (v i32 4)) (v.load (type (v i32 4)) p (i 0)))\n                      (= (b (v i32 4)) (v.broadcast (type (v i32 4)) (i 16)))\n                      (= (o (v i32 4)) (v.or a b))\n                      (= (o0 i32) (v.extract (type i32) o (i 0)))\n                      (= (o1 i32) (v.extract (type i32) o (i 1)))\n                      (= (w (v i64 2)) (v.widen (type (v i64 2)) o))\n                      (= (w0 i64) (v.extract (type i64) w (i 0)))\n                      (= (fv (v f32 4)) (v.broadcast (type (v f32 4)) (f 1.5)))\n                      (= (fw (v f64 2)) (v.widen (type (v f64 2)) fv))\n                      (= (fr f64) (v.reduce add fw))\n                      (= (fri i64) (l.cvt.i64.f64 fr))\n                      (v.zeroupper)\n                      (= (o0w i64) (l.sext i64 o0))\n                      (= (o1w i64) (l.sext i64 o1))\n                      (ret o0w o1w w0 fri))))",
    Acc_35 = xaire_st_check(
        "33a.simd_or_widen_extract",
        M33a,
        "xa_main",
        nil,
        1000,
        nil,
        done,
        "(values -5 23 -5 3)",
        Acc_34
    ),
    M33b = "(air-module m33b\n                  (func xa_main () -> (i64)\n                    (block entry ()\n                      (= (p ptr) (l.alloc (i 24) (i 8)))\n                      (l.store i64 p (i 0) (i 10))\n                      (l.store i64 p (i 8) (i 3))\n                      (= (v (v i64 2)) (v.load (type (v i64 2)) p (i 0)))\n                      (= (r i64) (v.reduce \"MIN\" v))\n                      (ret r))))",
    Acc_36 = xaire_st_check("33b.vreduce_upper_min", M33b, "xa_main", nil, 1000, nil, done, "3", Acc_35),
    M33c = "(air-module m33c\n                  (func xa_main () -> (f64)\n                    (block entry ()\n                      (= (vf (v f64 2)) (v.broadcast (type (v f64 2)) (f 2.5)))\n                      (= (r f64) (v.reduce (sym and) vf))\n                      (ret r))))",
    Acc_37 = xaire_st_check("33c.vreduce_float_and_trap", M33c, "xa_main", nil, 1000, nil, trap, "type", Acc_36),
    M33d = "(air-module m33d\n                  (func xa_main () -> (i64)\n                    (block entry ()\n                      (= (v (v i64 2)) (v.broadcast (type (v i64 2)) (i 5)))\n                      (= (r i64) (v.reduce (sym bogus) v))\n                      (ret r))))",
    Acc_38 = xaire_st_check("33d.vreduce_bogus_op_trap", M33d, "xa_main", nil, 1000, nil, trap, "type", Acc_37),
    M33e = "(air-module m33e\n                  (func xa_main () -> (i64)\n                    (block entry ()\n                      (= (v (v i64 2)) (v.broadcast (type (v i64 2)) (i 5)))\n                      (= (m i64) (v.movemask v (i 999)))\n                      (ret m))))",
    Acc_39 = xaire_st_check(
        "33e.vmovemask_extra_arg_trap",
        M33e,
        "xa_main",
        nil,
        1000,
        nil,
        trap,
        "arity",
        Acc_38
    ),
    M33f = "(air-module m33f\n                  (func xa_main () -> (i64)\n                    (block entry ()\n                      (= (v (v i64 2)) (v.broadcast (type (v i64 2)) (i 5)))\n                      (= (m i64) (v.movemask (type (v i32 4)) v))\n                      (ret m))))",
    Acc_40 = xaire_st_check("33f.vmovemask_bad_mty_trap", M33f, "xa_main", nil, 1000, nil, trap, "type", Acc_39),
    M33g = "(air-module m33g\n                  (func xa_main () -> (i64)\n                    (block entry ()\n                      (= (v (v i64 2)) (v.broadcast (type (v i64 2)) (i 5)))\n                      (= (r i64) (v.reduce (sym min) (type (v i32 4)) v))\n                      (ret r))))",
    Acc_41 = xaire_st_check("33g.vreduce_bad_mty_trap", M33g, "xa_main", nil, 1000, nil, trap, "type", Acc_40),
    M34a = "(air-module m34a (func xa_main () -> (val) (block entry () (h.fuel -1) (= r (h.const 0)) (ret r))))",
    Acc_42 = xaire_st_check("34a.hfuel_neg_bounds", M34a, "xa_main", nil, 100, nil, trap, "bounds", Acc_41),
    M34b = "(air-module m34b (func xa_main () -> (val) (block entry () (= (p ptr) (l.alloc.fill (i 8000) (i 8) (i 0))) (= r (h.const 1)) (ret r))))",
    Acc_43 = xaire_st_check("34b.alloc_fill_fuel", M34b, "xa_main", nil, 50, nil, trap, "fuel", Acc_42),
    M34c = "(air-module m34c (func xa_main () -> (val) (block entry () (= (p ptr) (l.alloc (i 16) (i 8))) (l.memset p (i 0) (i 1000)) (= r (h.const 1)) (ret r))))",
    Acc_44 = xaire_st_check("34c.memset_fuel", M34c, "xa_main", nil, 50, nil, trap, "fuel", Acc_43),
    M34d = "(air-module m34d (func xa_main () -> (val) (block entry () (= (p ptr) (l.alloc (i 16) (i 8))) (l.memcpy p p (i 1000)) (= r (h.const 1)) (ret r))))",
    Acc_45 = xaire_st_check("34d.memcpy_fuel", M34d, "xa_main", nil, 50, nil, trap, "fuel", Acc_44),
    M35a = "(air-module m35a\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (= c1 (h.const 1)) (= c2 (h.const 2)) (= cnil (h.const nil))\n                      (h.arena.enter)\n                      (= x (h.cons c1 cnil))\n                      (= c0 (h.const 0))\n                      (= _k (h.arena.exit c0))\n                      (= w1 (h.cons x c2))\n                      (= w2 (h.cons x c2))\n                      (= (eq? b1) (h.equal w1 w2))\n                      (ret eq?))))",
    Acc_46 = xaire_st_check(
        "35a.nested_dead_hequal",
        M35a,
        "xa_main",
        nil,
        1000,
        nil,
        trap,
        "arena-use-after-free",
        Acc_45
    ),
    M35b = "(air-module m35b\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (= c1 (h.const 1)) (= c2 (h.const 2)) (= cnil (h.const nil))\n                      (h.arena.enter)\n                      (= tl (h.cons c2 cnil))\n                      (= c0 (h.const 0))\n                      (= _k (h.arena.exit c0))\n                      (= lst (h.cons c1 tl))\n                      (= r (h.rev.reuse lst))\n                      (ret r))))",
    Acc_47 = xaire_st_check(
        "35b.nested_dead_rev_reuse",
        M35b,
        "xa_main",
        nil,
        1000,
        nil,
        trap,
        "arena-use-after-free",
        Acc_46
    ),
    M35c = "(air-module m35c\n                  (func f ((a val) (b val)) -> (val) (block entry ((a val) (b val)) (= s (h.add a b)) (ret s)))\n                  (func xa_main () -> (b1 b1)\n                    (block entry ()\n                      (= c1k (h.const 1))\n                      (= c1 (h.clo.new f c1k))\n                      (= c2 (h.clo.new f c1k))\n                      (= (same b1) (h.equal c1 c1))\n                      (= (diff b1) (h.equal c1 c2))\n                      (ret same diff))))",
    Acc_48 = xaire_st_check(
        "35c.closure_hequal_eq",
        M35c,
        "xa_main",
        nil,
        1000,
        nil,
        done,
        "(values t nil)",
        Acc_47
    ),
    M36a = "(air-module m36a (func xa_main () -> (i64) (block entry () (= (x i64) (l.add (i 1) (i 2))) (= r (h.refine x (tag 1))) (ret r))))",
    Acc_49 = xaire_st_check("36a.facts_raw_not_tag1", M36a, "xa_main", nil, 1000, true, 'fact-fail', "", Acc_48),
    M36b = "(air-module m36b (func xa_main () -> (val) (block entry () (= s (h.struct.new raw-i64-struct (i 1))) (= r (h.refine s (kind raw-f64-struct))) (ret r))))",
    Acc_50 = xaire_st_check("36b.facts_struct_kind", M36b, "xa_main", nil, 1000, true, 'fact-fail', "", Acc_49),
    M36c = "(air-module m36c (func xa_main () -> (val) (block entry () (= (p ptr) (l.alloc (i 24) (i 0))) (= (v val) (l.tag p (i 1))) (= r (h.refine v (kind pair))) (ret r))))",
    Acc_51 = xaire_st_check("36c.facts_uninit_href", M36c, "xa_main", nil, 1000, true, 'fact-fail', "", Acc_50),
    M36d = "(air-module m36d\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (= c1 (h.const 1)) (= c2 (h.const 2))\n                      (= v0 (h.vec.new c1 c2))\n                      (= n0 (h.const 2))\n                      (jump lp n0 v0))\n                    (block lp ((n val (len-of v)) (v val))\n                      (= k2 (h.const 2))\n                      (= (c b1) (h.fx.eq n k2))\n                      (br c step done))\n                    (block step ()\n                      (= c9 (h.const 9))\n                      (= v1 (h.vec.new c9))\n                      (= n1 (h.const 1))\n                      (jump lp n1 v1))\n                    (block done () (ret n))))",
    Acc_52 = xaire_st_check("36d.facts_backedge_len_of", M36d, "xa_main", nil, 1000, true, done, "1", Acc_51),
    M36e = "(air-module m36e (func xa_main () -> (val) (block entry () (= c1 (h.const 1)) (= (b b1) (h.eq c1 c1)) (= r (h.refine b (range 0 10))) (ret r))))",
    Acc_53 = xaire_st_check(
        "36e.facts_reject_b1_range",
        M36e,
        "xa_main",
        nil,
        1000,
        true,
        'fact-fail',
        "",
        Acc_52
    ),
    M36f = "(air-module m36f\n                  (func xa_main () -> (i64 b1)\n                    (block entry ()\n                      (= ((s i64) (ov b1)) (l.add.ovf (i 5) (i 6)) (facts (range 0 100)))\n                      (ret s ov))))",
    Acc_54 = xaire_st_check(
        "36f.facts_dst0_only_ovf",
        M36f,
        "xa_main",
        nil,
        1000,
        true,
        done,
        "(values 11 nil)",
        Acc_53
    ),
    Acc_55 = xaire_st_check(
        "37a.parse_dangling_quote",
        "(air-module m '",
        "xa_main",
        nil,
        100,
        nil,
        trap,
        "parse",
        Acc_54
    ),
    Acc_56 = xaire_st_check(
        "37b.parse_bad_float",
        "(air-module m (func xa_main () -> (f64) (block entry () (ret (f \"not_a_float\")))))",
        "xa_main",
        nil,
        100,
        nil,
        trap,
        "parse",
        Acc_55
    ),
    M37c = "(air-module m37c (func xa_main () -> (i32) (block entry () (= (r i32) (l.sdiv (i 7) (i 4294967296))) (ret r))))",
    Acc_57 = xaire_st_check("37c.sdiv_i32_wrap_div0", M37c, "xa_main", nil, 1000, nil, trap, "div0", Acc_56),
    M38 = "(air-module m38\n                 (func xa_main () -> (i32 b1 val i64 val)\n                   (block entry ()\n                     (= (p ptr) (l.alloc (i 16) (i 8)))\n                     (l.store i32 p (i 8) (i 5))\n                     (= ((old i32) (ok b1)) (l.cas i32 p (i 8) (i 4294967301) (i 99)))\n                     (= (p1 ptr) (l.alloc (i 16) (i 8)))\n                     (= s_ok (h.const (str \"ok\")))\n                     (l.store val p1 (i 8) s_ok)\n                     (= (p2 ptr) (l.alloc (i 16) (i 8)))\n                     (l.memcpy p2 p1 (i 16))\n                     (= copied (l.load val p2 (i 8)))\n                     (= ct (h.const t))\n                     (= (tw i64) (l.bitcast i64 ct))\n                     (= tv (l.bitcast val (i 19)))\n                     (ret old ok copied tw tv))))",
    Acc_58 = xaire_st_check(
        "38.cas_memcpy_wval_t_tag3",
        M38,
        "xa_main",
        nil,
        1000,
        nil,
        done,
        "(values 5 t \"ok\" 19 t)",
        Acc_57
    ),
    M39a = "(air-module m39a\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (h.arena.enter)\n                      (= (p ptr) (l.alloc (i 24) (i 8)))\n                      (= c123 (h.const 123))\n                      (l.store val p (i 8) c123)\n                      (= (v val) (l.tag p (i 1)))\n                      (= v2 (h.arena.exit v))\n                      (= out (l.load val v2 (i 7)))\n                      (ret out))))",
    Acc_59 = xaire_st_check("39a.arena_evac_href", M39a, "xa_main", nil, 1000, nil, done, "123", Acc_58),
    M39b = "(air-module m39b\n                  (func xa_main () -> (i64)\n                    (block entry ()\n                      (h.arena.enter)\n                      (= (p ptr) (l.alloc (i 24) (i 8)))\n                      (l.store i64 p (i 8) (i 123))\n                      (= c0 (h.const 0))\n                      (= _k (h.arena.exit c0))\n                      (= (boom i64) (l.load i64 p (i 8)))\n                      (ret boom))))",
    Acc_60 = xaire_st_check(
        "39b.arena_interior_uaf",
        M39b,
        "xa_main",
        nil,
        1000,
        nil,
        trap,
        "arena-use-after-free",
        Acc_59
    ),
    M39c = "(air-module m39c\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (h.arena.enter)\n                      (= a (h.const 1152921504606846976))\n                      (= big (h.mul a a))\n                      (= c0 (h.const 0))\n                      (= _k (h.arena.exit c0))\n                      (= c1 (h.const 1))\n                      (= boom (h.add big c1))\n                      (ret boom))))",
    Acc_61 = xaire_st_check(
        "39c.arena_bigint_uaf",
        M39c,
        "xa_main",
        nil,
        1000,
        nil,
        trap,
        "arena-use-after-free",
        Acc_60
    ),
    M40 = "(air-module m40\n                 (data dstr string \"frozen\")\n                 (func xa_main ((m val)) -> (val b1 b1 b1 val b1 b1 val)\n                   (block entry ((m val))\n                     (= knil (h.const nil))\n                     (h.case knil ((nil bnil)) (default bdef)))\n                   (block bdef ()\n                     (= z0 (h.const 0))\n                     (= b0 (l.eq (i 0) (i 1)))\n                     (ret z0 b0 b0 b0 z0 b0 b0 z0))\n                   (block bnil ()\n                     (= big1 (h.const 1152921504606846976))\n                     (= big2 (h.const 1152921504606846976))\n                     (= (neq b1) (h.num.eq big1 big2))\n                     (= c3 (h.const 3)) (= c5 (h.const 5))\n                     (= (flt b1) (h.fx.lt c3 c5))\n                     (= c7 (h.const 7))\n                     (= (isf b1) (h.is fix c7))\n                     (= c55 (h.const 55))\n                     (= m1 (call.rt rt_b_put m (sym k) c55))\n                     (= mv (h.map.get m1 (sym k)))\n                     (= (p ptr) (l.alloc (i 16) (i 8)))\n                     (= (pi i64) (l.bitcast i64 p))\n                     (= (p_ok b1) (l.gt pi (i 0)))\n                     (= s1 (h.const (data dstr)))\n                     (= s2 (h.const (data dstr)))\n                     (= (deq b1) (h.eq s1 s2))\n                     (= stv (h.struct.new raw-i64-struct (i 7)))\n                     (ret mv neq flt isf m1 p_ok deq stv))))",
    Acc_62 = xaire_st_check(
        "40.hcase_nil_newops_rtbput_fmt",
        M40,
        "xa_main",
        [#{}],
        1000,
        nil,
        done,
        "(values 55 t t t #{k:55} t t #<struct raw-i64-struct 7>)",
        Acc_61
    ),
    M40b = "(air-module m40b\n                  (func helper () -> (val) (block entry () (= r1 (h.const 1)) (ret r1)))\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (h.catch.enter (blk h))\n                      (tailcall helper))\n                    (block h () (= r2 (h.const 2)) (ret r2))))",
    Acc_63 = xaire_st_check(
        "40b.tailcall_inside_catch_trap",
        M40b,
        "xa_main",
        nil,
        1000,
        nil,
        trap,
        "user",
        Acc_62
    ),
    M41 = "(air-module m41\n                 (func vec ((x val)) -> (val) (block entry ((x val)) (= r (h.add x x)) (ret r)))\n                 (func xa_main () -> (val val b1 b1 b1 b1 val val i64 i64 val val b1 val)\n                   (block entry ()\n                     (= cnil (h.const nil))\n                     (= nc (h.car cnil))\n                     (= nd (h.cdr cnil))\n                     (= sa (h.const (sym a)))\n                     (= sb (h.const (sym b)))\n                     (= (wa i64) (l.val.bits sa))\n                     (= (wb i64) (l.val.bits sb))\n                     (= (sym-diff b1) (l.ne wa wb))\n                     (= (sym-same b1) (l.eq wa wa))\n                     (= (lnil b1) (h.is list cnil))\n                     (= c1 (h.const 1))\n                     (= p (h.cons c1 cnil))\n                     (= (lpair b1) (h.is list p))\n                     (= hd (l.load val p (i 7)))\n                     (= tl (l.load val p (i 15)))\n                     (= v (call.rt rt_b_vec c1 c1))\n                     (= (vh i64) (l.load i64 v (i -5)))\n                     (= (vh_k i64) (l.and vh (i 248)))\n                     (= fv (h.f64.box (f 1.5)))\n                     (= (fh i64) (l.load i64 fv (i -5)))\n                     (= (fh_k i64) (l.and fh (i 248)))\n                     (= fnp (call.rt rt_b_numberp fv))\n                     (= inp (call.rt rt_b_numberp c1))\n                     (= (fnum b1) (h.is number fv))\n                     (= bclo (h.clo.new __xa_b_vec))\n                     (= bv (call.clo bclo c1 c1))\n                     (ret nc nd sym-diff sym-same lnil lpair hd tl vh_k fh_k fnp inp fnum bv))))",
    Acc_64 = xaire_st_check(
        "41.m2_neon_eval_fixes",
        M41,
        "xa_main",
        nil,
        1000,
        nil,
        done,
        "(values nil nil t t t t 1 nil 104 216 nil t t #(1 1))",
        Acc_63
    ),
    M41b = "(air-module m41b\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (= c42 (h.const 42))\n                      (= r (h.car c42))\n                      (ret r))))",
    Acc_65 = xaire_st_check("41b.hcar_int_trap", M41b, "xa_main", nil, 1000, nil, trap, "type", Acc_64),
    M42 = "(air-module m42\n                 (func add_caps ((x val)) -> (val)\n                   (block entry ((x val))\n                     (= sc (l.clo.self))\n                     (= c0 (l.load val sc (i 36)))\n                     (= c1 (l.load val sc (i 44)))\n                     (= s0 (h.add c0 c1))\n                     (= s1 (h.add s0 x))\n                     (ret s1)))\n                 (func xa_main () -> (val)\n                   (block entry ()\n                     (= a (h.const 10))\n                     (= b (h.const 20))\n                     (= x (h.const 12))\n                     (= clo (h.clo.new add_caps a b))\n                     (= r (call.clo clo x))\n                     (ret r))))",
    Acc_66 = xaire_st_check("42.l_clo_self", M42, "xa_main", nil, 1000, nil, done, "42", Acc_65),
    M43 = "(air-module m43\n                 (attrs privileged)\n                 (data d_bytes bytes \"abc\")\n                 (data d_raw raw (1 2 3))\n                 (func xa_main () -> (val val val i64 b1 b1 b1 b1 b1 i64)\n                   (block entry ()\n                     (= (hp0 i64) (l.hp.get))\n                     (= (hl0 i64) (l.hl.get))\n                     (= (fp0 i64) (l.fp.get))\n                     (= (fp_ok b1) (l.ne fp0 (i 0)))\n                     (= (sa1 i64) (l.sym.addr (sym rt_symtab)))\n                     (= (sa2 i64) (l.sym.addr (sym rt_symtab)))\n                     (= (sa3 i64) (l.sym.addr (sym rt_other)))\n                     (= (sa_eq b1) (l.eq sa1 sa2))\n                     (= (sa_ne b1) (l.ne sa1 sa3))\n                     (= (p0 ptr) (l.i64.to.ptr hp0))\n                     (= (p1 ptr) (l.ptr.add p0 (i 8)))\n                     (= (p2 ptr) (l.ptr.add p0 (i 16)))\n                     (= (i1 i64) (l.ptr.to.i64 p1))\n                     (= (delta i64) (l.sub i1 hp0))\n                     (l.store i64 p0 (i 0) (i 6152))\n                     (= c10 (h.const 10))\n                     (= c20 (h.const 20))\n                     (l.store val p1 (i 0) c10)\n                     (l.store val p2 (i 0) c20)\n                     (= (nhp i64) (l.add hp0 (i 24)))\n                     (l.hp.set nhp)\n                     (= (hp1 i64) (l.hp.get))\n                     (= (hp_ok b1) (l.eq hp1 nhp))\n                     (= (nhl i64) (l.add hl0 (i 4096)))\n                     (l.hl.set nhl)\n                     (= (hl1 i64) (l.hl.get))\n                     (= (hl_ok b1) (l.eq hl1 nhl))\n                     (= (tagw i64) (l.add hp0 (i 1)))\n                     (= (pv val) (l.val.from.i64 tagw))\n                     (= (v7 val) (l.val.from.i64 (i 56)))\n                     (= (vnil val) (l.val.from.i64 (i 7)))\n                     (l.tc.store i64 (sym gc-minor-cnt) (i 42))\n                     (= (mc i64) (l.tc.load i64 (sym gc-minor-cnt)))\n                     (ret pv v7 vnil delta fp_ok hp_ok sa_eq sa_ne hl_ok mc))))",
    Acc_67 = xaire_st_check(
        "43.m4a_priv_ops_and_tc",
        M43,
        "xa_main",
        nil,
        1000,
        nil,
        done,
        "(values (10 . 20) 7 nil 8 t t t t t 42)",
        Acc_66
    ),
    M44 = "(air-module m44\n                 (func xa_main () -> (val)\n                   (block entry ()\n                     (= (v val) (l.tc.load extra-args (i -1)))\n                     (ret v))))",
    Acc_68 = xaire_st_check("44.tc_oob_trap", M44, "xa_main", nil, 1000, nil, trap, "bounds", Acc_67),
    M45 = "(air-module m45\n                 (data db bytes (65 66 67))\n                 (func xa_main () -> (val)\n                   (block entry ()\n                     (= b (h.const (data db)))\n                     (ret b))))",
    Acc_69 = xaire_st_check("45.data_bytes_list", M45, "xa_main", nil, 1000, nil, done, "\"ABC\"", Acc_68),
    M46 = "(air-module m46\n                 (data dr raw (10 20 30 40))\n                 (func xa_main () -> (i64)\n                   (block entry ()\n                     (= (b0 i8) (l.load i8 (data dr) (i 0)))\n                     (= (b2 i8) (l.load i8 (data dr) (i 2)))\n                     (= (w0 i64) (l.zext i64 b0))\n                     (= (w2 i64) (l.zext i64 b2))\n                     (= (s i64) (l.add w0 w2))\n                     (ret s))))",
    Acc_70 = xaire_st_check("46.data_raw_bytes", M46, "xa_main", nil, 1000, nil, done, "40", Acc_69),
    M47 = "(air-module m47\n                 (attrs privileged)\n                 (func xa_main () -> (i64 i64 i64 i64 b1)\n                   (attrs (effects read write sync) (caps))\n                   (block entry ()\n                     (= (buf ptr) (l.alloca (i 24)))\n                     (= (z0 i64) (l.load i64 buf (i 0)))\n                     (= (z1 i64) (l.load i64 buf (i 16)))\n                     (l.store i64 buf (i 0) (i 12345))\n                     (l.store i64 buf (i 8) (i 67890))\n                     (= (v0 i64) (l.load i64 buf (i 0)))\n                     (= (v1 i64) (l.load i64 buf (i 8)))\n                     (= (addr i64) (l.ptr.to.i64 buf))\n                     (= (rem i64) (l.urem addr (i 16)))\n                     (= (aligned b1) (l.eq rem (i 0)))\n                     (l.icache.flush addr (i 32))\n                     (ret z0 z1 v0 v1 aligned))))",
    Acc_71 = xaire_st_check(
        "47.m4b_alloca_icache",
        M47,
        "xa_main",
        nil,
        1000,
        nil,
        done,
        "(values 0 0 12345 67890 t)",
        Acc_70
    ),
    M48 = "(air-module m48\n                 (data s1 string \"abcdefghij\")\n                 (func xa_main () -> (i64 i64 b1)\n                   (block entry ()\n                     (= x (h.const (data s1)))\n                     (= (w0 i64) (l.load i64 x (i 14)))\n                     (= (w1 i64) (l.load i64 x (i 22)))\n                     (= (m1 i64) (l.and w1 (i 65535)))\n                     (= (e b1) (l.eq m1 (i 27241)))\n                     (ret w0 w1 e))))",
    Acc_72 = xaire_st_check(
        "48.str_word_load",
        M48,
        "xa_main",
        nil,
        1000,
        nil,
        done,
        "(values 7523094288207667809 27241 t)",
        Acc_71
    ),
    M48a = "(air-module m48a\n                  (func xa_main () -> (val val val)\n                    (block entry ()\n                      (= s1 (h.const (str \"hi\\n\")))\n                      (= s2 (h.const (str \"\")))\n                      (= s3 (h.const (str \"!\")))\n                      (= r1 (call.rt (sym rt_b_write_stdout) s1))\n                      (= r2 (call.rt (sym rt_b_write_stdout) s2))\n                      (= wclo (h.clo.new __xa_b_write-stdout))\n                      (= r3 (call.clo wclo s3))\n                      (ret r1 r2 r3))))",
    Acc_73 = xaire_st_check_io(
        "48a.rt_write_stdout_ok",
        M48a,
        "xa_main",
        nil,
        1000,
        nil,
        done,
        "(values t t t)",
        "hi\n!",
        Acc_72
    ),
    M48b = "(air-module m48b\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (= s (h.const (str \"tail\")))\n                      (tailcall.rt (sym rt_b_write_stdout) s))))",
    Acc_74 = xaire_st_check_io(
        "48b.rt_write_stdout_tail",
        M48b,
        "xa_main",
        nil,
        1000,
        nil,
        done,
        "t",
        "tail",
        Acc_73
    ),
    M48c = "(air-module m48c\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (= x (h.const 123))\n                      (= r (call.rt (sym rt_b_write_stdout) x))\n                      (ret r))))",
    Acc_75 = xaire_st_check(
        "48c.rt_write_stdout_type_trap",
        M48c,
        "xa_main",
        nil,
        1000,
        nil,
        trap,
        "type",
        Acc_74
    ),
    M49a = "(air-module m49a\n                  (func xa_main () -> (val val val val val val val val val val val)\n                    (block entry ()\n                      (= s (h.const (str \"AbC\")))\n                      (= i0 (h.const 0)) (= ineg1 (h.const -1)) (= i1 (h.const 1)) (= i2 (h.const 2))\n                      (= c0 (call.rt (sym rt_b_string_ref) s i0))\n                      (= cm1 (call.rt (sym rt_b_string_ref) s ineg1))\n                      (= cc (call.rt (sym rt_b_char_code) c0))\n                      (= sub1 (call.rt (sym rt_b_substring) s i1 ineg1))\n                      (= low (call.rt (sym rt_b_string_downcase) s))\n                      (= numstr (h.const (str \"-42\")))\n                      (= nval (call.rt (sym rt_b_string_to_number) numstr))\n                      (= sym1 (call.rt (sym rt_b_string_to_symbol) low))\n                      (= sym2 (call.rt (sym rt_b_sym) (str \"Hi\")))\n                      (= iv (call.rt (sym rt_b_int) numstr))\n                      (= fv (call.rt (sym rt_b_f64) (str \"1.5\")))\n                      (= cn (h.const nil)) (= p2 (h.cons i2 cn)) (= p1 (h.cons i1 p2))\n                      (= rev (call.rt (sym rt_b_reverse) p1))\n                      (= nth0 (call.rt (sym rt_b_nth) i0 rev))\n                      (ret c0 cm1 cc sub1 low nval sym1 sym2 iv fv nth0))))",
    Acc_76 = xaire_st_check(
        "49a.rt_string_ref_and_helpers",
        M49a,
        "xa_main",
        nil,
        1000,
        nil,
        done,
        "(values \"A\" \"C\" 65 \"b\" \"abc\" -42 abc hi -42 1.5 2)",
        Acc_75
    ),
    M49b = "(air-module m49b\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (= s (h.const (str \"abc\")))\n                      (= i3 (h.const 3))\n                      (= r (call.rt (sym rt_b_string_ref) s i3))\n                      (ret r))))",
    Acc_77 = xaire_st_check("49b.rt_string_ref_oob_hi", M49b, "xa_main", nil, 1000, nil, trap, "bounds", Acc_76),
    M49c = "(air-module m49c\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (= s (h.const (str \"abc\")))\n                      (= im4 (h.const -4))\n                      (= r (call.rt (sym rt_b_string_ref) s im4))\n                      (ret r))))",
    Acc_78 = xaire_st_check("49c.rt_string_ref_oob_lo", M49c, "xa_main", nil, 1000, nil, trap, "bounds", Acc_77),
    M49d = "(air-module m49d\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (= x (h.const 99))\n                      (= i0 (h.const 0))\n                      (= r (call.rt (sym rt_b_string_ref) x i0))\n                      (ret r))))",
    Acc_79 = xaire_st_check("49d.rt_string_ref_non_str", M49d, "xa_main", nil, 1000, nil, trap, "type", Acc_78),
    M49e = "(air-module m49e\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (= s (h.const (str \"abc\")))\n                      (= big (h.const 18446744073709551616))\n                      (= r (call.rt (sym rt_b_string_ref) s big))\n                      (ret r))))",
    Acc_80 = xaire_st_check(
        "49e.rt_string_ref_bigint_idx",
        M49e,
        "xa_main",
        nil,
        1000,
        nil,
        trap,
        "type",
        Acc_79
    ),
    M50a = "(air-module m50a\n                  (func xa_main () -> (val val val val val val val)\n                    (block entry ()\n                      (= m0 (call.rt (sym rt_b_make_map)))\n                      (= ka (h.const (str \"a\"))) (= v1 (h.const 1))\n                      (= kb (h.const (str \"b\"))) (= vnil (h.const nil))\n                      (= kc (h.const (sym c))) (= v0 (h.const 0))\n                      (= kz (h.const (str \"z\")))\n                      (= m1 (h.map.put m0 ka v1))\n                      (= m2 (h.map.put m1 kb vnil))\n                      (= m3 (h.map.put m2 kc v0))\n                      (= h1 (call.rt (sym rt_b_map_has) m3 ka))\n                      (= h2 (call.rt (sym rt_b_map_has) m3 kb))\n                      (= h3 (call.rt (sym rt_b_map_has) m3 kz))\n                      (= h4 (call.rt (sym rt_b_map_has_raw) m3 kb))\n                      (= h5 (call.rt (sym rt_b_map_has_sym_raw) m3 kc))\n                      (= hclo (h.clo.new __xa_b_map-has))\n                      (= h6 (call.clo hclo m3 kb))\n                      (= h7 (call.clo hclo m3 kz))\n                      (ret h1 h2 h3 h4 h5 h6 h7))))",
    Acc_81 = xaire_st_check(
        "50a.rt_map_has_present_nil_absent",
        M50a,
        "xa_main",
        nil,
        1000,
        nil,
        done,
        "(values t t nil t t t nil)",
        Acc_80
    ),
    M50b = "(air-module m50b\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (= x (h.const 42))\n                      (= k (h.const (str \"a\")))\n                      (= r (call.rt (sym rt_b_map_has) x k))\n                      (ret r))))",
    Acc_82 = xaire_st_check("50b.rt_map_has_type_trap", M50b, "xa_main", nil, 1000, nil, trap, "type", Acc_81),
    M51a = "(air-module m51a\n                  (func th_ok () -> (val) (block entry () (= a (h.const 1)) (= b (h.const 2)) (= s (h.add a b)) (ret s)))\n                  (func th_div0 () -> (val) (block entry () (= a (h.const 1)) (= z (h.const 0)) (= q (h.div a z)) (ret q)))\n                  (func th_err () -> (val) (block entry () (= m (h.const (str \"boom\"))) (trap (sym user) m)))\n                  (func th_oob () -> (val) (block entry () (= s (h.const (str \"a\"))) (= i5 (h.const 5)) (= r (call.rt (sym rt_b_string_ref) s i5)) (ret r)))\n                  (func th_arity ((x val)) -> (val) (block entry ((x val)) (ret x)))\n                  (func th_tail () -> (val) (block entry () (= c77 (h.const 77)) (ret c77)))\n                  (func xa_main () -> (val val val val val val)\n                    (block entry ()\n                      (= c1 (h.clo.new th_ok))\n                      (= r1 (call.rt (sym rt_b_xa_try) c1))\n                      (= c2 (h.clo.new th_div0))\n                      (= r2 (call.rt (sym rt_b_xa_try) c2))\n                      (= i0 (h.const 0)) (= t2 (h.vec.ref r2 i0))\n                      (= c3 (h.clo.new th_err))\n                      (= r3 (call.rt (sym rt_b_xa_try) c3))\n                      (= c4 (h.clo.new th_oob))\n                      (= r4 (call.rt (sym rt_b_xa_try) c4))\n                      (= t4 (h.vec.ref r4 i0))\n                      (= c5 (h.clo.new th_arity))\n                      (= r5 (call.rt (sym rt_b_xa_try) c5))\n                      (= t5 (h.vec.ref r5 i0))\n                      (= c6 (h.clo.new th_tail))\n                      (= tclo (h.clo.new __xa_b_xa-try))\n                      (= r6 (call.clo tclo c6))\n                      (ret r1 t2 r3 t4 t5 r6))))",
    Acc_83 = xaire_st_check(
        "51a.rt_xa_try_ok_and_traps",
        M51a,
        "xa_main",
        nil,
        2000,
        nil,
        done,
        "(values #(ok 3) err #(err \"boom\") err err #(ok 77))",
        Acc_82
    ),
    M51b = "(air-module m51b\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (= x (h.const 42))\n                      (= r (call.rt (sym rt_b_xa_try) x))\n                      (ret r))))",
    Acc_84 = xaire_st_check("51b.rt_xa_try_nonfn_trap", M51b, "xa_main", nil, 1000, nil, trap, "type", Acc_83),
    M51c = "(air-module m51c\n                  (func th_inner_err () -> (val) (block entry () (= m (h.const (str \"inner\"))) (trap (sym user) m)))\n                  (func th_nested1 () -> (val) (block entry () (= ci (h.clo.new th_inner_err)) (tailcall.rt (sym rt_b_xa_try) ci)))\n                  (func th_ok1 () -> (val) (block entry () (= c1 (h.const 1)) (ret c1)))\n                  (func th_after () -> (val)\n                    (block entry ()\n                      (= c1 (h.clo.new th_ok1))\n                      (= _r (call.rt (sym rt_b_xa_try) c1))\n                      (= m (h.const (str \"after-inner\")))\n                      (trap (sym user) m)))\n                  (func th_nonfn () -> (val) (block entry () (= x (h.const 42)) (= r (call.rt (sym rt_b_xa_try) x)) (ret r)))\n                  (func th_ret_escape () -> (val) (block entry () (= c99 (h.const 99)) (h.catch-ret c99)))\n                  (func th_inner_catch () -> (val)\n                    (block entry ()\n                      (h.catch.enter (blk h))\n                      (= c99 (h.const 99))\n                      (h.catch-ret c99))\n                    (block h ((v val)) (ret v)))\n                  (func th_arena_err () -> (val)\n                    (block entry ()\n                      (h.arena.enter)\n                      (= s (h.const (str \"side\")))\n                      (= _w (call.rt (sym rt_b_write_stdout) s))\n                      (= m (h.const (str \"arena-boom\")))\n                      (trap (sym user) m)))\n                  (func th_bad_rg_helper () -> (val) (block entry () (= s (h.const (str \"not-fix\"))) (ret s)))\n                  (func th_bad_rg () -> (val) (block entry () (tailcall th_bad_rg_helper (attr ret-guard fix))))\n                  (func xa_main () -> (val val val val val val val)\n                    (block entry ()\n                      (= i0 (h.const 0))\n                      (= cn1 (h.clo.new th_nested1))\n                      (= r1 (call.rt (sym rt_b_xa_try) cn1))\n                      (= ca (h.clo.new th_after))\n                      (= r2 (call.rt (sym rt_b_xa_try) ca))\n                      (= cnf (h.clo.new th_nonfn))\n                      (= r3 (call.rt (sym rt_b_xa_try) cnf))\n                      (= t3 (h.vec.ref r3 i0))\n                      (h.catch.enter (blk ch))\n                      (= cre (h.clo.new th_ret_escape))\n                      (= r4 (call.rt (sym rt_b_xa_try) cre))\n                      (h.catch.exit)\n                      (jump cj r4))\n                    (block ch ((cv val)) (jump cj cv))\n                    (block cj ((cr val))\n                      (= i0b (h.const 0))\n                      (= t4 (h.vec.ref cr i0b))\n                      (= cic (h.clo.new th_inner_catch))\n                      (= r5 (call.rt (sym rt_b_xa_try) cic))\n                      (h.arena.enter)\n                      (= c10 (h.const 10)) (= c20 (h.const 20))\n                      (= outer_p (h.cons c10 c20))\n                      (= cae (h.clo.new th_arena_err))\n                      (= r6 (call.rt (sym rt_b_xa_try) cae))\n                      (= oh (h.car outer_p))\n                      (= _ev (h.arena.exit oh))\n                      (= crg (h.clo.new th_bad_rg))\n                      (= r7 (call.rt (sym rt_b_xa_try) crg))\n                      (= t7 (h.vec.ref r7 i0b))\n                      (ret r1 r2 t3 t4 r5 r6 t7))))",
    Acc_85 = xaire_st_check_io(
        "51c.rt_xa_try_nested_barrier_arena_rg",
        M51c,
        "xa_main",
        nil,
        5000,
        nil,
        done,
        "(values #(ok #(err \"inner\")) #(err \"after-inner\") err err #(ok 99) #(err \"arena-boom\") err)",
        "side",
        Acc_84
    ),
    M51d = "(air-module m51d\n                  (func spin () -> (val) (block entry () (jump lp)) (block lp () (h.fuel) (jump lp)))\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (= cs (h.clo.new spin))\n                      (= r (call.rt (sym rt_b_xa_try) cs))\n                      (ret r))))",
    Acc_86 = xaire_st_check(
        "51d.rt_xa_try_fuel_propagates",
        M51d,
        "xa_main",
        nil,
        200,
        nil,
        trap,
        "fuel",
        Acc_85
    ),
    M52 = "(air-module m52\n                 (func xa_main () -> (i64 i64 i64 i64 i64)\n                   (block entry ()\n                     (= s (h.const (sym FooBar)))\n                     (= nm (l.load val s (i 5)))\n                     (= (ln i64) (l.load i64 nm (i 6)))\n                     (= (b0 i8) (l.load i8 nm (i 14)))\n                     (= (b0z i64) (l.zext i64 b0))\n                     (= (i5 i64) (l.sub ln (i 1)))\n                     (= (bl i8) (l.loadx i8 nm i5 (i 1) (i 14)))\n                     (= (blz i64) (l.zext i64 bl))\n                     (= tv (h.const t))\n                     (= tnm (l.load val tv (i 5)))\n                     (= (tln i64) (l.load i64 tnm (i 6)))\n                     (= (tb i8) (l.load i8 tnm (i 14)))\n                     (= (tbz i64) (l.zext i64 tb))\n                     (ret ln b0z blz tln tbz))))",
    Acc_87 = xaire_st_check(
        "52.sym_name_load",
        M52,
        "xa_main",
        nil,
        1000,
        nil,
        done,
        "(values 6 102 114 1 116)",
        Acc_86
    ),
    M52b = "(air-module m52b\n                  (func xa_main () -> (i64 i64 i64 i64)\n                    (block entry ()\n                      (= e (h.const (sym ||)))\n                      (= enm (l.load val e (i 5)))\n                      (= (eln i64) (l.load i64 enm (i 6)))\n                      (= (eb0 i8) (l.load i8 enm (i 14)))\n                      (= (eb0z i64) (l.zext i64 eb0))\n                      (= s (h.const (sym ab)))\n                      (= snm (l.load val s (i 5)))\n                      (= (snul i8) (l.load i8 snm (i 16)))\n                      (= (snulz i64) (l.zext i64 snul))\n                      (= (i2 i64) (l.add eln (i 2)))\n                      (= (sxnul i8) (l.loadx i8 snm i2 (i 1) (i 14)))\n                      (= (sxnulz i64) (l.zext i64 sxnul))\n                      (ret eln eb0z snulz sxnulz))))",
    Acc_88 = xaire_st_check(
        "52b.empty_sym_name_nul",
        M52b,
        "xa_main",
        nil,
        1000,
        nil,
        done,
        "(values 0 0 0 0)",
        Acc_87
    ),
    M52c = "(air-module m52c\n                  (func xa_main () -> (i64)\n                    (block entry ()\n                      (= e (h.const (sym ||)))\n                      (= enm (l.load val e (i 5)))\n                      (= (oob i8) (l.load i8 enm (i 15)))\n                      (= (oobz i64) (l.zext i64 oob))\n                      (ret oobz))))",
    Acc_89 = xaire_st_check("52c.str_load_past_nul_traps", M52c, "xa_main", nil, 1000, nil, trap, "type", Acc_88),
    M52d = "(air-module m52d\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (= (v1 val) (h.const (i 1)))\n                      (= (v2 val) (h.const (i 2)))\n                      (= (vn val) (h.const nil))\n                      (= (p1 ptr) (l.alloc (i 24) (i 6152)))\n                      (l.store val p1 (i 8) v2)\n                      (l.store val p1 (i 16) vn)\n                      (= (c1 val) (l.tag p1 (i 1)))\n                      (= (p2 ptr) (l.alloc (i 24) (i 6152)))\n                      (l.store val p2 (i 8) v1)\n                      (l.store val p2 (i 16) c1)\n                      (= (c2 val) (l.tag p2 (i 1)))\n                      (= (rev val) (call.rt (sym rt_fbip_reverse) c2))\n                      (ret rev))))",
    Acc_90 = xaire_st_check("52d.fbip_reverse_href_pair", M52d, "xa_main", nil, 1000, nil, done, "(2 1)", Acc_89),
    M53 = "(air-module m53\n                  (func heap_count () -> (val)\n                    (block entry ()\n                      (= (p ptr) (l.alloc (i 24) (i 6313)))\n                      (l.store i64 p (i 8) (i 3))\n                      (= (m val) (l.tag p (i 5)))\n                      (= (n val) (call.rt (sym rt_b_map_len) m))\n                      (ret n)))\n                  (func dead_count () -> (val)\n                    (block entry ()\n                      (h.arena.enter)\n                      (= (p ptr) (l.alloc (i 24) (i 6312)))\n                      (l.store i64 p (i 8) (i 2))\n                      (= (m val) (l.tag p (i 5)))\n                      (= (out val) (h.arena.exit nil))\n                      (= (n val) (call.rt (sym rt_b_map_len) m))\n                      (ret n))))",
    M54 = "(air-module m54\n                  (func check_ok () -> (b1 b1 b1 val)\n                    (block entry ()\n                      (= vnil (h.const nil))\n                      (= v0 (h.const 0))\n                      (= vt (h.const t))\n                      (= (b_nil b1) (h.is (kind |nil|) vnil))\n                      (= (b_zero b1) (h.is (kind |nil|) v0))\n                      (= (b_true b1) (h.is (kind |nil|) vt))\n                      (= checked (h.check (kind |nil|) vnil))\n                      (ret b_nil b_zero b_true checked)))\n                  (func check_trap () -> (val)\n                    (block entry ()\n                      (= v42 (h.const 42))\n                      (= bad (h.check (kind |nil|) v42))\n                      (ret bad))))",
    M55 = "(air-module m55\n                  (func f64_href_flagged () -> (val)\n                    (block entry ()\n                      (= (p ptr) (l.alloc (i 16) (i 4313)))\n                      (l.store f64 p (i 8) (f 3.5))\n                      (= (v val) (l.tag p (i 5)))\n                      (= (s val) (call.rt (sym rt_b_f64_to_str) v))\n                      (ret s)))\n                  (func f64_href_dead () -> (val)\n                    (block entry ()\n                      (h.arena.enter)\n                      (= (p ptr) (l.alloc (i 16) (i 4312)))\n                      (l.store f64 p (i 8) (f 3.5))\n                      (= (v val) (l.tag p (i 5)))\n                      (= (out val) (h.arena.exit nil))\n                      (= (s val) (call.rt (sym rt_b_f64_to_str) v))\n                      (ret s)))\n                  (func bigint_hrefs () -> (val val val)\n                    (block entry ()\n                      (= (p1 ptr) (l.alloc (i 32) (i 8240)))\n                      (l.store i64 p1 (i 8) (i 1))\n                      (l.store i64 p1 (i 16) (i 1))\n                      (l.store i32 p1 (i 24) (i 42))\n                      (= (v1 val) (l.tag p1 (i 6)))\n                      (= (s1 val) (call.rt (sym rt_b_f64_to_str) v1))\n                      (= (p2 ptr) (l.alloc (i 32) (i 8241)))\n                      (l.store i64 p2 (i 8) (i -1))\n                      (l.store i64 p2 (i 16) (i 2))\n                      (l.store i32 p2 (i 24) (i 4294967295))\n                      (l.store i32 p2 (i 28) (i 1))\n                      (= (v2 val) (l.tag p2 (i 6)))\n                      (= (s2 val) (call.rt (sym rt_b_f64_to_str) v2))\n                      (= (p3 ptr) (l.alloc (i 32) (i 8241)))\n                      (l.store i64 p3 (i 8) (i 1))\n                      (l.store i64 p3 (i 16) (i 1))\n                      (l.store i32 p3 (i 24) (i 7))\n                      (= (v3 val) (l.tag p3 (i 6)))\n                      (= (s3 val) (call.rt (sym rt_b_f64_to_str) v3))\n                      (ret s1 s2 s3))))",
    M56 = "(air-module m56\n                  (func id ((x val)) -> (val) (block entry ((x val)) (ret x)))\n                  (func xa_main () -> (val val val val)\n                    (block entry ()\n                      (= f (h.clo.new id))\n                      (= c1 (h.const 1))\n                      (= vnil (h.const nil))\n                      (= tail (h.cons c1 vnil))\n                      (= lst (h.cons f tail))\n                      (= s1 (call.rt (sym rt_b_str) lst))\n                      (= v (h.vec.new f))\n                      (= s2 (call.rt (sym rt_b_format_sexp) v))\n                      (= (pf ptr) (l.alloc (i 32) (i 8313)))\n                      (= tf (h.const (sym __struct_v2)))\n                      (l.store val pf (i 8) tf)\n                      (l.store f64 pf (i 16) (f 1.5))\n                      (l.store f64 pf (i 24) (f 2.5))\n                      (= (vf val) (l.tag pf (i 5)))\n                      (= s3 (call.rt (sym rt_b_str) vf))\n                      (= (pi ptr) (l.alloc (i 32) (i 8344)))\n                      (= ti (h.const (sym __struct_p2)))\n                      (l.store val pi (i 8) ti)\n                      (l.store i64 pi (i 16) (i 7))\n                      (l.store i64 pi (i 24) (i -9))\n                      (= (vi val) (l.tag pi (i 5)))\n                      (= s4 (call.rt (sym rt_b_format_sexp) vi))\n                      (ret s1 s2 s3 s4))))",
    M57 = "(air-module m57\n                  (func id1 ((x val)) -> (val) (block entry ((x val)) (ret x)))\n                  (func id2 ((x val)) -> (val) (block entry ((x val)) (ret x)))\n                  (func wrap_h ((n i64) (x val)) -> (val)\n                    (block entry ((n i64) (x val)) (jump loop n x))\n                    (block loop ((k i64) (cur val))\n                      (= (z b1) (l.le k (i 0)))\n                      (br z (done cur) (step k cur)))\n                    (block step ((k i64) (cur val))\n                      (= vnil (h.const nil))\n                      (= nx (h.cons cur vnil))\n                      (= (k1 i64) (l.sub k (i 1)))\n                      (jump loop k1 nx))\n                    (block done ((res val)) (ret res)))\n                  (func wrap_l ((n i64) (x val)) -> (val)\n                    (block entry ((n i64) (x val)) (jump loop n x))\n                    (block loop ((k i64) (cur val))\n                      (= (z b1) (l.le k (i 0)))\n                      (br z (done cur) (step k cur)))\n                    (block step ((k i64) (cur val))\n                      (= (p ptr) (l.alloc (i 24) (i 6152)))\n                      (= vnil (h.const nil))\n                      (l.store val p (i 8) cur)\n                      (l.store val p (i 16) vnil)\n                      (= (nx val) (l.tag p (i 1)))\n                      (= (k1 i64) (l.sub k (i 1)))\n                      (jump loop k1 nx))\n                    (block done ((res val)) (ret res)))\n                  (func deep_clo () -> (val val val val val)\n                    (block entry ()\n                      (= f1 (h.clo.new id1))\n                      (= f2 (h.clo.new id2))\n                      (= a200 (call wrap_h (i 200) f1))\n                      (= b200 (call wrap_l (i 200) f2))\n                      (= sa (call.rt (sym rt_b_str) a200))\n                      (= sb (call.rt (sym rt_b_str) b200))\n                      (= eq200 (call.rt (sym rt_b_equal) sa sb))\n                      (= a500 (call wrap_l (i 500) f1))\n                      (= b500 (call wrap_h (i 500) f2))\n                      (= sc (call.rt (sym rt_b_str) a500))\n                      (= sd (call.rt (sym rt_b_str) b500))\n                      (= eq500 (call.rt (sym rt_b_equal) sc sd))\n                      (= len500 (call.rt (sym rt_b_len) sc))\n                      (= c500 (h.const 500))\n                      (= c505 (h.const 505))\n                      (= c1004 (h.const 1004))\n                      (= c1005 (h.const 1005))\n                      (= mid (call.rt (sym rt_b_substring) sc c500 c505))\n                      (= endc (call.rt (sym rt_b_substring) sc c1004 c1005))\n                      (ret eq200 eq500 len500 mid endc)))\n                  (func deep_data_dotted () -> (val val val val)\n                    (block entry ()\n                      (= c7 (h.const 7))\n                      (= d500 (call wrap_l (i 500) c7))\n                      (= sdata (call.rt (sym rt_b_str) d500))\n                      (= dlen (call.rt (sym rt_b_len) sdata))\n                      (= c500 (h.const 500))\n                      (= c501 (h.const 501))\n                      (= dmid (call.rt (sym rt_b_substring) sdata c500 c501))\n                      (= f1 (h.clo.new id1))\n                      (= c9 (h.const 9))\n                      (= (pd ptr) (l.alloc (i 24) (i 6152)))\n                      (l.store val pd (i 8) f1)\n                      (l.store val pd (i 16) c9)\n                      (= (dp val) (l.tag pd (i 1)))\n                      (= dd500 (call wrap_l (i 500) dp))\n                      (= sdot (call.rt (sym rt_b_format_sexp) dd500))\n                      (= dotlen (call.rt (sym rt_b_len) sdot))\n                      (= c511 (h.const 511))\n                      (= dotmid (call.rt (sym rt_b_substring) sdot c500 c511))\n                      (ret dlen dmid dotlen dotmid)))\n                  (func deep_top_ret () -> (val)\n                    (block entry ()\n                      (= c7 (h.const 7))\n                      (= r (call wrap_l (i 200) c7))\n                      (ret r)))\n                  (func deep_dead_uaf () -> (val)\n                    (block entry ()\n                      (h.arena.enter)\n                      (= (p ptr) (l.alloc (i 16) (i 4312)))\n                      (l.store f64 p (i 8) (f 1.25))\n                      (= (v val) (l.tag p (i 5)))\n                      (= (out val) (h.arena.exit nil))\n                      (= w (call wrap_l (i 200) v))\n                      (= s (call.rt (sym rt_b_str) w))\n                      (ret s))))",
    M58 = "(air-module m58\n                  (func big_maps () -> (val val val val)\n                    (block entry ()\n                      (= (p1 ptr) (l.alloc (i 24) (i 6313)))\n                      (l.store i64 p1 (i 8) (i 2000))\n                      (= (m1 val) (l.tag p1 (i 5)))\n                      (= (p2 ptr) (l.alloc (i 24) (i 6312)))\n                      (l.store i64 p2 (i 8) (i 1000000))\n                      (= (m2 val) (l.tag p2 (i 5)))\n                      (= n1 (call.rt (sym rt_b_map_len) m1))\n                      (= n2 (call.rt (sym rt_b_len) m1))\n                      (= s1 (call.rt (sym rt_b_str) m1))\n                      (= s2 (call.rt (sym rt_b_format_sexp) m2))\n                      (ret n1 n2 s1 s2)))\n                  (func big_map_nested () -> (val val val val)\n                    (block entry ()\n                      (= (p1 ptr) (l.alloc (i 24) (i 6313)))\n                      (l.store i64 p1 (i 8) (i 2000))\n                      (= (m1 val) (l.tag p1 (i 5)))\n                      (= vnil (h.const nil))\n                      (= c1 (h.const 1))\n                      (= lst (h.cons m1 vnil))\n                      (= dot (h.cons c1 m1))\n                      (= v (h.vec.new m1))\n                      (= s_lst (call.rt (sym rt_b_str) lst))\n                      (= s_dot (call.rt (sym rt_b_format_sexp) dot))\n                      (= s_vec (call.rt (sym rt_b_str) v))\n                      (= s_prg (call.rt (sym rt_b_format_program) lst))\n                      (ret s_lst s_dot s_vec s_prg)))\n                  (func big_map_dead () -> (val)\n                    (block entry ()\n                      (h.arena.enter)\n                      (= (p1 ptr) (l.alloc (i 24) (i 6312)))\n                      (l.store i64 p1 (i 8) (i 2000))\n                      (= (m1 val) (l.tag p1 (i 5)))\n                      (= (out val) (h.arena.exit nil))\n                      (= s (call.rt (sym rt_b_str) m1))\n                      (ret s))))",
    M59 = "(air-module m59\n                  (func xa_main () -> (val val val val val val val val)\n                    (block entry ()\n                      (= vnil (h.const nil))\n                      (= c10 (h.const 10))\n                      (= c20 (h.const 20))\n                      (= cm1 (h.const -1))\n                      (= c0 (h.const 0))\n                      (= c1 (h.const 1))\n                      (= c4 (h.const 4))\n                      (= c305 (h.const 305419896))\n                      (= t1 (h.cons c20 vnil))\n                      (= xs (h.cons c10 t1))\n                      (= iv (call.rt (sym rt_b_i64_vec_from_list) xs))\n                      (= iv_len (call.rt (sym rt_b_len) iv))\n                      (= iv_last (call.rt (sym rt_b_at) iv cm1))\n                      (= s0 (h.const (str \"xabc\")))\n                      (= sl (call.rt (sym rt_b_slice) s0 c1 c4))\n                      (= sl_len (call.rt (sym rt_b_len) sl))\n                      (= sl_last (call.rt (sym rt_b_at) sl cm1))\n                      (= el_last (call.rt (sym rt_b_elt) s0 cm1))\n                      (= b4 (call.rt (sym rt_b_bytes_u32) c305))\n                      (= u32v (call.rt (sym rt_b_bytes_u32_at) b4 c0))\n                      (= w1 (h.const (str \"ab\")))\n                      (= w2 (h.const (str \"cd\")))\n                      (= sep (h.const (str \"-\")))\n                      (= wt (h.cons w2 vnil))\n                      (= ws (h.cons w1 wt))\n                      (= bc (call.rt (sym rt_b_bytes_concat) ws))\n                      (= sj (call.rt (sym rt_b_string_join) ws sep))\n                      (ret iv_len iv_last sl_len sl_last el_last u32v bc sj))))",
    M60 = "(air-module m60\n                  (func thunk_add () -> (val)\n                    (block entry ()\n                      (= sclo (l.clo.self))\n                      (= c0 (l.load val sclo (i 36)))\n                      (= c1 (h.const 10))\n                      (= r (h.fx.add c0 c1))\n                      (ret r)))\n                  (func xa_main () -> (val val val val)\n                    (block entry ()\n                      (h.arena.enter)\n                      (= x (h.const 32))\n                      (= clo (h.clo.new thunk_add x))\n                      (= f0 (call.rt (sym rt_b_future) clo))\n                      (= f (h.arena.exit f0))\n                      (= fc (h.check (kind future) f))\n                      (= p1 (call.rt (sym rt_b_futurep) fc))\n                      (= p2 (call.rt (sym rt_b_futurep) x))\n                      (= v (call.rt (sym rt_b_force) fc))\n                      (= fs (call.rt (sym rt_b_str) fc))\n                      (ret p1 p2 v fs)))\n                  (func bad_force () -> (val)\n                    (block entry ()\n                      (= x (h.const 7))\n                      (= v (call.rt (sym rt_b_force) x))\n                      (ret v))))",
    M61 = "(air-module m61\n                  (func raw_nan_eq () -> (val val val)\n                    (block entry ()\n                      (= (p ptr) (l.alloc (i 24) (i 6264)))\n                      (= tg (h.const (sym __struct_fp)))\n                      (l.store val p (i 8) tg)\n                      (= (nan f64) (l.fdiv (f 0.0) (f 0.0)))\n                      (l.store f64 p (i 16) nan)\n                      (= (fp val) (l.tag p (i 5)))\n                      (= (eq1 b1) (h.equal fp fp))\n                      (= eq2 (call.rt (sym rt_b_equal) fp fp))\n                      (= (p2 ptr) (l.alloc (i 24) (i 6264)))\n                      (l.store val p2 (i 8) tg)\n                      (l.store f64 p2 (i 16) (f 1.0))\n                      (= (fp2 val) (l.tag p2 (i 5)))\n                      (= eq3 (call.rt (sym rt_b_equal) fp2 fp2))\n                      (= vt (h.const t))\n                      (= vf (h.const nil))\n                      (= b1v (l.select eq1 vt vf))\n                      (ret b1v eq2 eq3)))\n                  (func raw_vec_set () -> (val val val val val val)\n                    (block entry ()\n                      (= (pi ptr) (l.alloc (i 32) (i 8344)))\n                      (= tgi (h.const (sym __struct_pt)))\n                      (l.store val pi (i 8) tgi)\n                      (l.store i64 pi (i 16) (i 10))\n                      (l.store i64 pi (i 24) (i 20))\n                      (= (pt val) (l.tag pi (i 5)))\n                      (= c0 (h.const 0))\n                      (= c1 (h.const 1))\n                      (= c2 (h.const 2))\n                      (= c99 (h.const 99))\n                      (= c88 (h.const 88))\n                      (= sbad (h.const (str \"hi\")))\n                      (= oth (h.const (sym other)))\n                      (= pt1 (h.vec.set pt c1 c99))\n                      (= pt2 (call.rt (sym rt_b_put) pt c2 c88))\n                      (= pt3 (call.rt (sym rt_b_vec_set) pt c1 sbad))\n                      (= pt4 (call.rt (sym rt_b_vec_set) pt c0 oth))\n                      (= (pf ptr) (l.alloc (i 32) (i 8312)))\n                      (= tgf (h.const (sym __struct_fp)))\n                      (l.store val pf (i 8) tgf)\n                      (l.store f64 pf (i 16) (f 1.5))\n                      (l.store f64 pf (i 24) (f 2.5))\n                      (= (fp val) (l.tag pf (i 5)))\n                      (= f9 (h.f64.box (f 9.5)))\n                      (= fp1 (call.rt (sym rt_b_vec_set) fp c1 f9))\n                      (= fp2 (call.rt (sym rt_b_put) fp c2 c99))\n                      (ret pt1 pt2 pt3 pt4 fp1 fp2)))\n                  (func href_len_fact () -> (val val)\n                    (block entry ()\n                      (= (pi ptr) (l.alloc (i 32) (i 8344)))\n                      (= tgi (h.const (sym __struct_pt)))\n                      (l.store val pi (i 8) tgi)\n                      (l.store i64 pi (i 16) (i 1))\n                      (l.store i64 pi (i 24) (i 2))\n                      (= (pt val) (l.tag pi (i 5)))\n                      (= n (h.const 3) (facts (len-of pt)))\n                      (= (pv ptr) (l.alloc (i 32) (i 8296)))\n                      (l.store i64 pv (i 8) (i 2))\n                      (l.store val pv (i 16) tgi)\n                      (l.store val pv (i 24) n)\n                      (= (v val) (l.tag pv (i 5)))\n                      (= nv (h.const 2) (facts (len-of v)))\n                      (ret n nv))))",
    M62 = "(air-module m62\n                  (func nest ((n val)) -> (val)\n                    (block entry ((n val))\n                      (= z (h.const 0))\n                      (= (c b1) (h.le n z))\n                      (br c base deeper))\n                    (block base () (ret n))\n                    (block deeper ()\n                      (h.arena.enter)\n                      (= one (h.const 1))\n                      (= m (h.sub n one))\n                      (= r (call nest m))\n                      (= r2 (h.arena.exit r))\n                      (ret r2)))\n                  (func depth_ok () -> (val)\n                    (block entry () (= n (h.const 64)) (= r (call nest n)) (ret r)))\n                  (func depth_bad () -> (val)\n                    (block entry () (= n (h.const 65)) (= r (call nest n)) (ret r)))\n                  (func thunk10 () -> (val)\n                    (block entry () (= n (h.const 10)) (= r (call nest n)) (ret r)))\n                  (func thunk65 () -> (val)\n                    (block entry () (= n (h.const 65)) (= r (call nest n)) (ret r)))\n                  (func fut_nest ((n val) (th val)) -> (val)\n                    (block entry ((n val) (th val))\n                      (= z (h.const 0))\n                      (= (c b1) (h.le n z))\n                      (br c base deeper))\n                    (block base ()\n                      (= f (call.rt (sym rt_b_future) th))\n                      (= v (call.rt (sym rt_b_force) f))\n                      (ret v))\n                    (block deeper ()\n                      (h.arena.enter)\n                      (= one (h.const 1))\n                      (= m (h.sub n one))\n                      (= r (call fut_nest m th))\n                      (= r2 (h.arena.exit r))\n                      (ret r2)))\n                  (func fut_ok () -> (val)\n                    (block entry ()\n                      (= n (h.const 60))\n                      (= th (h.clo.new thunk10))\n                      (= r (call fut_nest n th))\n                      (ret r)))\n                  (func fut_bad () -> (val)\n                    (block entry ()\n                      (= n (h.const 2))\n                      (= th (h.clo.new thunk65))\n                      (= r (call fut_nest n th))\n                      (ret r)))\n                  (func map_clo () -> (val val val val)\n                    (block entry ()\n                      (= mc (h.clo.new map))\n                      (= ka (h.const (sym a))) (= kb (h.const (sym b)))\n                      (= v1 (h.const 1)) (= v2 (h.const 2)) (= v3 (h.const 3))\n                      (= m (call.clo mc ka v1 kb v2 ka v3))\n                      (= n (call.rt (sym rt_b_map_len) m))\n                      (= ga (h.map.get m ka))\n                      (= gb (h.map.get m kb))\n                      (= e (call.clo mc))\n                      (= ne (call.rt (sym rt_b_map_len) e))\n                      (ret n ga gb ne)))\n                  (func map_odd_thunk () -> (val)\n                    (block entry () (= mc (h.clo.new map)) (= ka (h.const (sym a))) (= r (call.clo mc ka)) (ret r)))\n                  (func err_thunk () -> (val)\n                    (block entry ()\n                      (= ec (h.clo.new error))\n                      (= s (h.const (str \"bad\")))\n                      (= v2 (h.const 2))\n                      (= y (h.const (sym y)))\n                      (= r (call.clo ec s v2 y))\n                      (ret r)))\n                  (func err0_thunk () -> (val)\n                    (block entry () (= ec (h.clo.new error)) (= r (call.clo ec)) (ret r)))\n                  (func clo_errs () -> (val val val)\n                    (block entry ()\n                      (= t1 (h.clo.new map_odd_thunk))\n                      (= r1 (call.rt (sym rt_b_xa_try) t1))\n                      (= t2 (h.clo.new err_thunk))\n                      (= r2 (call.rt (sym rt_b_xa_try) t2))\n                      (= t3 (h.clo.new err0_thunk))\n                      (= r3 (call.rt (sym rt_b_xa_try) t3))\n                      (ret r1 r2 r3))))",
    Exp200 = xaire_repeat_wrap(200, "7"),
    _Th1 = Acc_90,
    _Th2 = xaire_st_check("53a.rt_map_len_href", M53, "heap_count", nil, 1000, nil, done, "3", _Th1),
    _Th3 = xaire_st_check(
        "53b.rt_map_len_dead_href",
        M53,
        "dead_count",
        nil,
        1000,
        nil,
        trap,
        "arena-use-after-free",
        _Th2
    ),
    _Th4 = xaire_st_check(
        "54a.kind_nil_is_check",
        M54,
        "check_ok",
        nil,
        1000,
        nil,
        done,
        "(values t nil nil nil)",
        _Th3
    ),
    _Th5 = xaire_st_check("54b.kind_nil_check_trap", M54, "check_trap", nil, 1000, nil, trap, "type", _Th4),
    _Th6 = xaire_st_check(
        "55a.rt_f64_to_str_flagged_href",
        M55,
        "f64_href_flagged",
        nil,
        1000,
        nil,
        done,
        "\"3.5\"",
        _Th5
    ),
    _Th7 = xaire_st_check(
        "55b.rt_f64_to_str_dead_href",
        M55,
        "f64_href_dead",
        nil,
        1000,
        nil,
        trap,
        "arena-use-after-free",
        _Th6
    ),
    _Th8 = xaire_st_check(
        "55c.rt_f64_to_str_bigint_href",
        M55,
        "bigint_hrefs",
        nil,
        1000,
        nil,
        done,
        "(values \"42.0\" \"-8589934591.0\" \"7.0\")",
        _Th7
    ),
    _Th9 = xaire_st_check(
        "56.rt_str_nested_clo_and_raw_structs",
        M56,
        "xa_main",
        nil,
        1000,
        nil,
        done,
        "(values \"(#<fn> 1)\" \"#(#<fn>)\" \"#(__struct_v2 1.5 2.5)\" \"#(__struct_p2 7 -9)\")",
        _Th8
    ),
    _Th10 = xaire_st_check(
        "57a.deep_reify_clo_200_500",
        M57,
        "deep_clo",
        nil,
        100000,
        nil,
        done,
        "(values t t 1005 \"#<fn>\" \")\")",
        _Th9
    ),
    _Th11 = xaire_st_check(
        "57b.deep_reify_data_and_dotted_500",
        M57,
        "deep_data_dotted",
        nil,
        100000,
        nil,
        done,
        "(values 1001 \"7\" 1011 \"(#<fn> . 9)\")",
        _Th10
    ),
    _Th12 = xaire_st_check(
        "57c.deep_reify_top_ret_200",
        M57,
        "deep_top_ret",
        nil,
        100000,
        nil,
        done,
        Exp200,
        _Th11
    ),
    _Th13 = xaire_st_check(
        "57d.deep_reify_dead_arena_200",
        M57,
        "deep_dead_uaf",
        nil,
        100000,
        nil,
        trap,
        "arena-use-after-free",
        _Th12
    ),
    _Th14 = xaire_st_check(
        "58a.map_168_2000_str_and_len",
        M58,
        "big_maps",
        nil,
        1000,
        nil,
        done,
        "(values 2000 2000 \"#<map:2000>\" \"#<map:1000000>\")",
        _Th13
    ),
    _Th15 = xaire_st_check(
        "58b.map_168_2000_nested_and_dotted",
        M58,
        "big_map_nested",
        nil,
        1000,
        nil,
        done,
        "(values \"(#<map:2000>)\" \"(1 . #<map:2000>)\" \"#(#<map:2000>)\" \"#<map:2000>\\n\")",
        _Th14
    ),
    _Th16 = xaire_st_check(
        "58c.map_168_2000_dead_uaf",
        M58,
        "big_map_dead",
        nil,
        1000,
        nil,
        trap,
        "arena-use-after-free",
        _Th15
    ),
    _Th17 = xaire_st_check(
        "59.seq_packed_slice_byte_compose",
        M59,
        "xa_main",
        nil,
        2000,
        nil,
        done,
        "(values 2 20 3 99 \"c\" 305419896 \"abcd\" \"ab-cd\")",
        _Th16
    ),
    _Th18 = xaire_st_check(
        "60a.future_force_futurep",
        M60,
        "xa_main",
        nil,
        2000,
        nil,
        done,
        "(values t nil 42 \"#<future>\")",
        _Th17
    ),
    _Th19 = xaire_st_check("60b.force_non_future_trap", M60, "bad_force", nil, 2000, nil, trap, "type", _Th18),
    _Th20 = xaire_st_check(
        "61a.raw_f64_struct_same_addr_nan_eq",
        M61,
        "raw_nan_eq",
        nil,
        1000,
        nil,
        done,
        "(values nil nil t)",
        _Th19
    ),
    _Th21 = xaire_st_check(
        "61b.raw_struct_vec_set_and_put",
        M61,
        "raw_vec_set",
        nil,
        1000,
        nil,
        done,
        "(values #(__struct_pt 99 20) #(__struct_pt 10 88) #(__struct_pt \"hi\" 20) #(other 10 20) #(__struct_fp 9.5 2.5) #(__struct_fp 1.5 99))",
        _Th20
    ),
    _Th22 = xaire_st_check(
        "61c.href_len_of_fact_check",
        M61,
        "href_len_fact",
        nil,
        1000,
        true,
        done,
        "(values 3 2)",
        _Th21
    ),
    _Th23 = xaire_st_check("62a.arena_depth_64_ok", M62, "depth_ok", nil, 100000, nil, done, "0", _Th22),
    _Th24 = xaire_st_check("62b.arena_depth_65_trap", M62, "depth_bad", nil, 100000, nil, trap, "user", _Th23),
    _Th25 = xaire_st_check(
        "62c.forced_future_fresh_arena_budget",
        M62,
        "fut_ok",
        nil,
        100000,
        nil,
        done,
        "0",
        _Th24
    ),
    _Th26 = xaire_st_check(
        "62d.forced_future_own_65_trap",
        M62,
        "fut_bad",
        nil,
        100000,
        nil,
        trap,
        "user",
        _Th25
    ),
    _Th27 = xaire_st_check(
        "62e.first_class_map_clo",
        M62,
        "map_clo",
        nil,
        10000,
        nil,
        done,
        "(values 2 3 2 0)",
        _Th26
    ),
    _Th28 = xaire_st_check(
        "62f.first_class_map_error_clo_msgs",
        M62,
        "clo_errs",
        nil,
        10000,
        nil,
        done,
        "(values #(err \"map expects even number of key/value arguments\\n\") #(err \"bad 2 y\") #(err \"error\"))",
        _Th27
    ),
    lists:reverse(_Th28).

%% Wraps `inner` in `n` nested parenthesis pairs for deep-reification self-test expectations.
% -spec xaire_repeat_wrap(integer(), string()) -> string().
xaire_repeat_wrap(N, Inner) ->
    xaire_repeat_wrap_loop(N, nil, [Inner]).

%% Tail-recursively prepends `n` opening parens and appends `n` closing parens around the initial element of `closes`.
% -spec xaire_repeat_wrap_loop(integer(), xaae_str_list(), xaae_str_list()) -> string().
xaire_repeat_wrap_loop(N, Opens, Closes) ->
    case (N =< 0) of
        true -> bytes_concat(xaire_append(Opens, lists:reverse(Closes)));
        false -> xaire_repeat_wrap_loop(al_wrap((N - 1)), al_cons("(", Opens), al_cons(")", Closes))
    end.

%% Little-endian 8-byte word of a host string's data from byte `idx` (bytes past the end read as the NUL terminator and
%% zero padding of the 8-byte-rounded data area), modelling an i64 `l.load` at `14 + idx` on a string.
% -spec xaire_str_word(string(), integer(), integer(), any(), any()) -> any().
xaire_str_word(S, Idx, K, Mul, Acc) ->
    case (K >= 8) of
        true -> Acc;
        false ->
            xaire_str_word(
                S,
                Idx,
                al_wrap((K + 1)),
                (Mul * 256),
                case ((Idx + K) < al_len(S)) of
                    true -> (Acc + (al_at(S, (Idx + K)) * Mul));
                    false -> Acc
                end
            )
    end.

%% Prints failing self-test diagnostics to stderr, prints the pass/total summary, and returns exit code 0 or 1.
% !caps: !io
% -spec xaire_report_self_tests(xaae_st_list(), integer(), integer()) -> integer().
xaire_report_self_tests(Results, PassCnt, FailCnt) ->
    case (Results =:= nil orelse Results =:= []) of
        true ->
            print(("AIR-EVAL SELF-TEST: " ++ (al_str(PassCnt) ++ ("/" ++ (al_str((PassCnt + FailCnt)) ++ " passed"))))),
            case (FailCnt == 0) of
                true -> 0;
                false -> 1
            end;
        false ->
            R = al_car(Results),
            Nm = al_at(R, 0),
            Ok = al_at(R, 1),
            Got = al_at(R, 2),
            Exp = al_at(R, 3),
            case al_truthy(Ok) of
                true -> xaire_report_self_tests(al_cdr(Results), al_wrap((PassCnt + 1)), FailCnt);
                false ->
                    print_err(("FAIL " ++ (Nm ++ (": got=" ++ (Got ++ (" expected=" ++ Exp)))))),
                    xaire_report_self_tests(al_cdr(Results), PassCnt, al_wrap((FailCnt + 1)))
            end
    end.

%% Prints `alien-air-eval` CLI usage and supported flags to stdout and returns exit code 0.
% !caps: !io
% -spec xaire_print_help() -> integer().
xaire_print_help() ->
    print("Usage: alien-air-eval [OPTIONS]"),
    print("  --self-test           Run built-in AIR-H + AIR-L + fact-check self-test suite"),
    print("  --file <path>         Load AIR module from file"),
    print("  --eval '<air-mod>'    Load AIR module from string"),
    print("  --call <fn>           Entry function (default: xa_main or main)"),
    print("  --args '(<arg> ...)'  Optional ALIEN literal args"),
    print("  --check-facts         Assert dynamic facts (§4.2) at defs, h.refine & params"),
    print("  --fuel <N>            Execution fuel limit (default: 10000000)"),
    print("  --expect-trap <KIND>  Exit 0 when execution traps with KIND"),
    print("  --help, -h            Show this help message"),
    0.

%% Constructs the default CLI option map (including the default 10,000,000 fuel limit).
% -spec xaire_default_cfg() -> xaae_str_map().
xaire_default_cfg() ->
    M = #{},
    M_1 = al_put(M, "self-test", nil),
    M_2 = al_put(M_1, "file", nil),
    M_3 = al_put(M_2, "eval", nil),
    M_4 = al_put(M_3, "call", nil),
    M_5 = al_put(M_4, "args", nil),
    M_6 = al_put(M_5, "check-facts", nil),
    M_7 = al_put(M_6, "fuel", 10000000),
    M_8 = al_put(M_7, "expect-trap", nil),
    M_9 = al_put(M_8, "help", nil),
    M_9.

%% Tail-recursively parses CLI flags (`--self-test`, `--file`, `--eval`, `--call`, `--args`,
%% `--check-facts`, `--fuel`, `--expect-trap`, `--help`).
% -spec xaire_parse_cli(xaae_str_list(), xaae_str_map()) -> xaae_parse_res().
xaire_parse_cli(Args, Cfg) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> al_cons(true, Cfg);
        false ->
            A = al_car(Args),
            Rem = al_cdr(Args),
            case ((A =:= "--help") orelse (A =:= "-h")) of
                true -> xaire_parse_cli(Rem, al_put(Cfg, "help", true));
                false -> case (A =:= "--self-test") of
                    true -> xaire_parse_cli(Rem, al_put(Cfg, "self-test", true));
                    false -> case (A =:= "--check-facts") of
                        true -> xaire_parse_cli(Rem, al_put(Cfg, "check-facts", true));
                        false -> case (A =:= "--file") of
                            true -> case (Rem =:= nil orelse Rem =:= []) of
                                true -> al_cons(nil, "missing value for --file");
                                false -> xaire_parse_cli(al_cdr(Rem), al_put(Cfg, "file", al_car(Rem)))
                            end;
                            false -> case (A =:= "--eval") of
                                true -> case (Rem =:= nil orelse Rem =:= []) of
                                    true -> al_cons(nil, "missing value for --eval");
                                    false -> xaire_parse_cli(al_cdr(Rem), al_put(Cfg, "eval", al_car(Rem)))
                                end;
                                false -> case (A =:= "--call") of
                                    true -> case (Rem =:= nil orelse Rem =:= []) of
                                        true -> al_cons(nil, "missing value for --call");
                                        false -> xaire_parse_cli(al_cdr(Rem), al_put(Cfg, "call", al_car(Rem)))
                                    end;
                                    false -> case (A =:= "--args") of
                                        true -> case (Rem =:= nil orelse Rem =:= []) of
                                            true -> al_cons(nil, "missing value for --args");
                                            false -> xaire_parse_cli(al_cdr(Rem), al_put(Cfg, "args", al_car(Rem)))
                                        end;
                                        false -> case (A =:= "--fuel") of
                                            true -> case (Rem =:= nil orelse Rem =:= []) of
                                                true -> al_cons(nil, "missing value for --fuel");
                                                false ->
                                                    Fv = xaire_parse_int_str(al_car(Rem)),
                                                    case ((Fv =:= nil orelse Fv =:= []) orelse (Fv < 0)) of
                                                        true -> al_cons(nil, ("invalid --fuel value: " ++ al_car(Rem)));
                                                        false -> xaire_parse_cli(al_cdr(Rem), al_put(Cfg, "fuel", Fv))
                                                    end
                                            end;
                                            false -> case (A =:= "--expect-trap") of
                                                true -> case (Rem =:= nil orelse Rem =:= []) of
                                                    true -> al_cons(nil, "missing value for --expect-trap");
                                                    false -> xaire_parse_cli(al_cdr(Rem), al_put(Cfg, "expect-trap", al_car(Rem)))
                                                end;
                                                false -> al_cons(nil, ("unknown option: " ++ A))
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

%% Parses the `--args` S-expression string into a proper list of entry arguments, rejecting malformed or dotted lists.
% -spec xaire_parse_cli_args_str(string() | nil) -> xaae_parse_res().
xaire_parse_cli_args_str(S) ->
    case (S =:= nil orelse S =:= []) of
        true -> xaire_ok(nil);
        false ->
            Pr = xaire_safe_parse_lisp(S),
            case al_truthy(xaire_err_p(Pr)) of
                true -> Pr;
                false ->
                    Fs = al_cdr(Pr),
                    case (Fs =:= nil orelse Fs =:= []) of
                        true -> xaire_ok(nil);
                        false -> case (al_null(al_cdr(Fs)) andalso al_truthy(xaire_proper_list_p(al_car(Fs)))) of
                            true -> xaire_ok(al_car(Fs));
                            false -> xaire_err("invalid --args: expected exactly one proper list")
                        end
                    end
            end
    end.

%% Prints a CLI usage error to stderr and returns exit code 2.
% !caps: !io
% -spec xaire_usage_err(string()) -> integer().
xaire_usage_err(Msg) ->
    print_err(("alien-air-eval: error: " ++ Msg)),
    2.

%% Read an AIR module from a regular file, mapping stat/read failures to a CLI diagnostic.
% !caps: (!fs-ro !try)
% -spec xaire_read_cli_file(string()) -> xaae_parse_res().
xaire_read_cli_file(Fp) ->
    R = al_try(fun() -> St = sys_stat(Fp),
    case (St =:= nil orelse St =:= []) of
        true -> xaire_err(("file not found: " ++ Fp));
        false -> case (not ((al_nth(2, St) band 61440) =:= 32768)) of
            true -> xaire_err(("not a regular file: " ++ Fp));
            false -> xaire_ok(read_file(Fp))
        end
    end end),
    case (al_at(R, 0) =:= ok) of
        true -> al_at(R, 1);
        false -> xaire_err(("could not read file: " ++ Fp ++ ": " ++ al_str(al_at(R, 1))))
    end.

%% Exported CLI entrypoint dispatching --help, --self-test, or a module run with --expect-trap.
% !caps: (!io !fs-ro !try)
% -spec xa_cli_main() -> integer().
xa_cli_main() ->
    Pres = xaire_parse_cli(al_cdr(sys_argv()), xaire_default_cfg()),
    case al_null(al_car(Pres)) of
        true -> xaire_usage_err(al_cdr(Pres));
        false ->
            Cfg = al_cdr(Pres),
            case al_truthy(maps:get("help", Cfg, nil)) of
                true -> xaire_print_help();
                false -> case al_truthy(maps:get("self-test", Cfg, nil)) of
                    true -> xaire_report_self_tests(xaire_run_all_self_tests(), 0, 0);
                    false -> case (al_null(maps:get("file", Cfg, nil)) andalso al_null(maps:get("eval", Cfg, nil))) of
                        true -> xaire_usage_err("must specify --self-test, --file <path>, or --eval '<air-module>'");
                        false -> case ((not al_null(maps:get("file", Cfg, nil))) andalso (not al_null(maps:get("eval", Cfg, nil)))) of
                            true -> xaire_usage_err("cannot specify both --file and --eval");
                            false -> SrcRes = case (not al_null(maps:get("eval", Cfg, nil))) of
                                true -> xaire_ok(maps:get("eval", Cfg, nil));
                                false -> xaire_read_cli_file(maps:get("file", Cfg, nil))
                            end,
                            case al_truthy(xaire_err_p(SrcRes)) of
                                true ->
                                    print_err(("alien-air-eval: error: " ++ al_cdr(SrcRes))),
                                    1;
                                false ->
                                    Ar = xaire_parse_cli_args_str(maps:get("args", Cfg, nil)),
                                    case al_truthy(xaire_err_p(Ar)) of
                                        true -> xaire_usage_err(al_cdr(Ar));
                                        false ->
                                            Res = xaire_run_src(
                                                al_cdr(SrcRes),
                                                maps:get("call", Cfg, nil),
                                                al_cdr(Ar),
                                                maps:get("fuel", Cfg, nil),
                                                maps:get("check-facts", Cfg, nil)
                                            ),
                                            Out = xaire_res_ok_str(Res),
                                            ExpTrap = maps:get("expect-trap", Cfg, nil),
                                            print(Out),
                                            case (al_car(Res) =:= done) of
                                                true -> case (ExpTrap =:= nil orelse ExpTrap =:= []) of
                                                    true -> 0;
                                                    false -> 1
                                                end;
                                                false -> case (al_car(Res) =:= trap) of
                                                    true -> case ((not (ExpTrap =:= nil orelse ExpTrap =:= [])) andalso (al_nth(1, Res) =:= ExpTrap)) of
                                                        true -> 0;
                                                        false -> 1
                                                    end;
                                                    false -> case (al_car(Res) =:= 'fact-fail') of
                                                        true -> case ((not (ExpTrap =:= nil orelse ExpTrap =:= [])) andalso (ExpTrap =:= "fact-fail")) of
                                                            true -> 0;
                                                            false -> 1
                                                        end;
                                                        false -> 1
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

