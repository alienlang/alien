% [Alien pure view (erlang) | 365 fns, 0 structs | 4 effectful]
-module(alien_mod).
-export([xaire_fx_min/0, xaire_fx_max/0, xaire_fx_half/0, xaire_fx_mod/0, xaire_i64_min/0, xaire_i64_max/0, xaire_i64_half/0, xaire_u64_mod/0, xaire_u32_mod/0, xaire_fixnum_p/1, xaire_fx_wrap/1, xaire_i64_wrap/1, xaire_pow2_loop/2, xaire_pow2/1, xaire_type_bits/1, xaire_type_bytes/1, xaire_int_wrap/2, xaire_uwrap/2, xaire_u64_binop/3, xaire_u64_and/2, xaire_u64_or/2, xaire_u64_xor/2, xaire_u64_not/2, xaire_popcnt_loop/2, xaire_popcnt/2, xaire_bitlen_loop/2, xaire_clz64/1, xaire_ctz_loop/2, xaire_ctz64/1, xaire_bswap_loop/3, xaire_bswap/2, xaire_rotr32/3, xaire_trunc_div/2, xaire_trunc_rem/2, xaire_list_len_loop/2, xaire_list_len/1, xaire_proper_list_p/1, xaire_rev_append/2, xaire_append/2, xaire_list_set_loop/5, xaire_list_set/3, xaire_list_every/2, xaire_list_map_loop/3, xaire_join_sp_loop/2, xaire_join_sp/1, xaire_hex_val/1, xaire_parse_hex_loop/4, xaire_parse_hex/1, xaire_all_digits_p/3, xaire_parse_int_str/1, xaire_hex_digit_ch/1, xaire_to_hex_loop/2, xaire_to_hex/1, xaire_ident_str/1, xaire_val_ident_str/1, xaire_list_to_vec/1, xaire_vec_to_list_loop/3, xaire_vec_to_list/1, xaire_f64_two64/0, xaire_f64_neg_zero/0, xaire_f64_nan/0, xaire_f64_inf/0, xaire_f64_ninf/0, xaire_f64_nan_p/1, xaire_f64_neg_zero_p/1, xaire_f64_ldexp/2, xaire_bits_to_f64/1, xaire_f64_scale_step/4, xaire_f64_to_bits/1, xaire_bits32_to_f64/1, xaire_f64_to_bits32/1, xaire_round_f32/1, xaire_cvt_f64_to_i64/1, xaire_round_dyadic_f64/3, xaire_round_dyadic_f32/3, xaire_f64_unpack_fin/1, xaire_fma_core/4, xaire_f64_fma/3, xaire_f32_fma/3, xaire_fcmp/3, xaire_mk_i64/1, xaire_mk_int_typed/2, xaire_mk_f64/1, xaire_mk_ptr/1, xaire_mk_b1/1, xaire_mk_vec/2, xaire_mk_href/2, xaire_mk_clo/2, xaire_mk_struct/2, xaire_mk_aobj/2, xaire_tag_head_p/2, xaire_raw_p/1, xaire_special_val_p/1, xaire_unwrap_int/1, xaire_unwrap_strict_int/1, xaire_unwrap_f64/1, xaire_b1_true_p/1, xaire_deref/2, xaire_wrap_arena/2, xaire_push_all_wl/2, xaire_push_map_wl/3, xaire_check_no_dead_wl/3, xaire_push_zip_wl/3, xaire_push_map_cmp_wl/4, xaire_deref_mem/3, xaire_reify_map_kvs/6, xaire_reify_list_items/5, xaire_reify_mem_val/4, xaire_reify_mem_list/4, xaire_href_raw_payload_eq/6, xaire_href_vec_push_wl/6, xaire_href_raw_vs_vec_eq/7, xaire_deep_equal_wl/3, xaire_list_len_deref/3, xaire_rt_list_length/4, xaire_rev_append_deref/3, xaire_record_alloc_gen/5, xaire_evac_href_step/9, xaire_evac_finish/5, xaire_evac_map_pairs/3, xaire_evac_push/5, xaire_evacuate_list/5, xaire_fmt_f64/1, xaire_fmt_list_join/3, xaire_push_map_fmt_rev/2, xaire_fmt_vec_elems/3, xaire_fmt_loop/2, xaire_collect_pair/2, xaire_push_sep_items_rev/2, xaire_push_sep_items/2, xaire_format_val/1, xaire_kind_info/1, xaire_tc_slot_info/1, xaire_tc_slot_qwords/1, xaire_val_tag/3, xaire_href_hdr_kind/2, xaire_val_is_kind_p/4, xaire_val_len/2, xaire_check_fact/6, xaire_check_facts_list/6, xaire_hp_init/0, xaire_tc_init/0, xaire_val_to_word64/1, xaire_word64_to_val/1, xaire_word_as_u64/1, xaire_word_as_val/1, xaire_read_byte/2, xaire_write_byte/3, xaire_read_bytes_le_loop/5, xaire_write_bytes_le_loop/5, xaire_mem_load/3, xaire_mem_store/4, xaire_mem_store_safe/5, xaire_check_addr_live/3, xaire_base_addr/3, xaire_memcpy_words_loop/5, xaire_zero_mem_loop/4, xaire_memcpy_words_rev_loop/4, xaire_memcpy_loop/5, xaire_memcpy_rev_loop/4, xaire_memcpy/4, xaire_memset_loop/5, xaire_ok/1, xaire_err/1, xaire_err_p/1, xaire_parse_map_loop/3, xaire_safe_parse_lisp/1, xaire_scalar_type_p/1, xaire_vec_elem_p/1, xaire_parse_type/1, xaire_fact_valid_str_p/1, xaire_parse_fact/1, xaire_parse_facts_loop/2, xaire_parse_param/1, xaire_parse_params_loop/2, xaire_parse_rets_loop/2, xaire_hex_imm_p/1, xaire_scan_digits/3, xaire_fl_lit_valid_p/1, xaire_parse_f64_str/1, xaire_parse_f_operand/1, xaire_parse_simple_op/1, xaire_parse_blk_ref_args/2, xaire_parse_blk_ref/1, xaire_parse_operand/1, xaire_parse_op_list/2, xaire_op_takes_type0_p/1, xaire_op_takes_sym0_p/1, xaire_type_form_p/1, xaire_parse_type_arg0/1, xaire_parse_sym_arg0/1, xaire_parse_kind_arg0/1, xaire_parse_fact_arg/1, xaire_parse_sw_key/1, xaire_sw_key_tag_list_p/1, xaire_parse_sw_key_group/3, xaire_parse_sw_arm/1, xaire_parse_sw_arms/2, xaire_all_sw_arms_p/1, xaire_grouped_sw_arms_p/1, xaire_default_clause_p/1, xaire_op_tag_hd_p/1, xaire_parse_hcase_flat/2, xaire_parse_hcase_tail/1, xaire_parse_typed0_rest/2, xaire_parse_sym0_rest/2, xaire_parse_op_args/2, xaire_clause_head_p/1, xaire_split_tail_clauses/2, xaire_parse_clauses/4, xaire_parse_dst_spec/1, xaire_parse_dsts_loop/2, xaire_single_typed_dst_p/1, xaire_parse_dsts/1, xaire_parse_inst/1, xaire_split_switch_flat/2, xaire_parse_term/1, xaire_parse_blk_body/2, xaire_parse_block/1, xaire_reg_params_types/2, xaire_reg_dsts_types/4, xaire_reg_insts_types/4, xaire_parse_blocks_loop/4, xaire_parse_func/1, xaire_byte_int_p/1, xaire_byte_list_ok_p/1, xaire_byte_vec_to_list/4, xaire_extract_byte_list/1, xaire_byte_list_to_str_loop/2, xaire_str_to_cbytes_loop/4, xaire_resolve_data_val/2, xaire_parse_mod_items/4, xaire_parse_module/1, xaire_st_fn/1, xaire_st_blk/1, xaire_st_pc/1, xaire_st_env/1, xaire_st_cstk/1, xaire_st_kstk/1, xaire_st_astk/1, xaire_st_ngen/1, xaire_st_dgen/1, xaire_st_agen/1, xaire_st_mem/1, xaire_st_hp/1, xaire_st_tc/1, xaire_st_fuel/1, xaire_st_cyc/1, xaire_st_data/1, xaire_st_fmap/1, xaire_st_chkf/1, xaire_st_nfid/1, xaire_st_cfid/1, xaire_st_asize/1, xaire_st_cur_clo/1, xaire_st_with_pc/5, xaire_st_with_mem/9, xaire_req_int/2, xaire_req_f64/2, xaire_eval_op/4, xaire_eval_ops_loop/5, xaire_op_val_type/2, xaire_bind_params_env/4, xaire_check_params_facts/5, xaire_bind_params_loop/7, xaire_bind_dsts_loop/8, xaire_jump_to_blk/4, xaire_drop_catches_for_frame/2, xaire_unwind_arenas_to/3, xaire_str_hash56_loop/4, xaire_str_hash56/1, xaire_rt_num_binop/4, xaire_rt_num_cmp/3, xaire_check_str_range/5, xaire_href_totb/2, xaire_href_vec_to_list/5, xaire_rt_unbox_f64/3, xaire_call_rt/3, xaire_all_nums_p/1, xaire_all_strs_p/1, xaire_deref_list/3, xaire_resolve_idx/3, xaire_eval_h_num_op/4, xaire_eval_h_fx_op/3, xaire_eval_h_cmp/5, xaire_eval_l_int2/4, xaire_host_tag5_subtag/1, xaire_host_load_shortcut/5, xaire_host_loadx_shortcut/6, xaire_eval_l_ovf/3, xaire_eval_l_cmp/3, xaire_eval_l_float/3, xaire_simd_lane_to_f64/2, xaire_simd_f64_to_lane/2, xaire_simd_lane_add/3, xaire_simd_lane_mul/3, xaire_simd_lane_fma/4, xaire_simd_lane_cmpeq/3, xaire_simd_map2/5, xaire_simd_or_loop/4, xaire_simd_widen_loop/5, xaire_simd_drop/2, xaire_simd_take/3, xaire_simd_map3/5, xaire_simd_bcast_loop/3, xaire_simd_load_loop/7, xaire_simd_store_loop/6, xaire_simd_movemask_loop/4, xaire_simd_vec_matches_mty_p/2, xaire_simd_reduce_op_ok_p/2, xaire_simd_reduce_loop/4, xaire_cpu_has_p/1, xaire_extract_mty_and_rest/2, xaire_cas_eq_p/3, xaire_eval_l_mem/2, xaire_alloc_fill_loop/5, xaire_eval_simd/2, xaire_match_sw_key_p/2, xaire_match_case_arms/3, xaire_var_results_p/1, xaire_call_fills_results_p/2, xaire_rg_remove/3, xaire_rg_add/2, xaire_term_retguard/1, xaire_push_tail_rg/2, xaire_check_rgs_loop/4, xaire_apply_frame_rgs/4, xaire_exec_call_clo/6, xaire_exec_call/5, xaire_fold_rt_binop/4, xaire_call_builtin_vals/3, xaire_save_result_count/4, xaire_read_result_count/3, xaire_save_call_result_count/3, xaire_return_rvals/4, xaire_exec_clo_call/5, xaire_flatten_apply_tail/4, xaire_flatten_apply_args/4, xaire_exec_inst/2, xaire_fit_mv_vals/3, xaire_drop_arenas_for_frame/3, xaire_result_count_attr/3, xaire_take_result_count/2, xaire_ret_result_count/2, xaire_exec_term/2, xaire_unwind_cstk_to/2, xaire_fmt_vals_list/2, xaire_step_loop/1, xaire_coerce_cli_arg/2, xaire_coerce_cli_args/3, xaire_write_raw_bytes_loop/4, xaire_materialize_raw_data_loop/4, xaire_eval_module/5, xaire_run_src/5, xaire_res_ok_str/1, xaire_st_check/9, xaire_run_all_self_tests/0, xaire_str_word/5, xaire_report_self_tests/3, xaire_print_help/0, xaire_default_cfg/0, xaire_parse_cli/2, xaire_parse_cli_args_str/1, xaire_usage_err/1, xa_cli_main/0]).
-export_type([xaae_str_list/0, xaae_int_list/0, xaae_gen_set/0, xaae_int_map/0, xaae_mem_map/0, xaae_str_map/0, xaae_env_map/0, xaae_arena_stack/0, xaae_fmt_stk/0, xaae_parse_res/0, xaae_pair_list/2, xaae_pred/1, xaae_any_list/0, xaae_any_vec/0]).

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

%% Minimum signed 61-bit Alien fixnum (-2^60), lower bound for unboxed fixnum arithmetic.
xaire_fx_min() ->
    -1152921504606846976.

%% Maximum signed 61-bit Alien fixnum (2^60 - 1), upper bound before BigInt promotion.
xaire_fx_max() ->
    1152921504606846975.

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
    (is_number(V) andalso (not is_float(V)) andalso (V >= xaire_fx_min()) andalso (V =< xaire_fx_max())).

%% Wraps an arbitrary integer into signed 61-bit two's-complement range for h.fx.* ops.
xaire_fx_wrap(N) ->
    R = al_mod(N, xaire_fx_mod()),
    case (R >= xaire_fx_half()) of
        true -> (R - xaire_fx_mod());
        false -> R
    end.

%% Wraps an arbitrary integer into signed 64-bit two's-complement range for AIR-L i64 ops.
xaire_i64_wrap(N) ->
    R = al_mod(N, xaire_u64_mod()),
    case (R >= xaire_i64_half()) of
        true -> (R - xaire_u64_mod());
        false -> R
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
        false -> xaire_rev_append(al_cdr(Rxs), [al_car(Rxs) | Tail])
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
            xaire_list_set_loop(al_cdr(Xs), Idx, V, (I + 1), [case (I == Idx) of
    true -> V;
    false -> al_car(Xs)
end | Acc])
    end.

%% Functional indexed update for struct field lists without mutating host state.
% -spec xaire_list_set(list(A), integer(), A) -> list(A).
xaire_list_set(Xs, Idx, V) ->
    xaire_list_set_loop(Xs, Idx, V, 0, nil).

%% Tail-recursively checks whether every element of a list satisfies a checked unary predicate.
% -spec xaire_list_every(xaae_pred(A), list(A)) -> boolean().
xaire_list_every(Pred, Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case al_truthy(Pred(al_car(Xs))) of
            true -> xaire_list_every(Pred, al_cdr(Xs));
            false -> nil
        end
    end.

%% Tail-recursively maps a checked unary function over a list, preserving element order.
% -spec xaire_list_map_loop(fun((A) -> B), list(A), list(B)) -> list(B).
xaire_list_map_loop(F, Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false -> xaire_list_map_loop(F, al_cdr(Xs), [F(al_car(Xs)) | Acc])
    end.

%% Tail-recursive loop interspersing single spaces between string fragments.
% -spec xaire_join_sp_loop(xaae_str_list(), xaae_str_list()) -> string().
xaire_join_sp_loop(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            Nxt = al_cdr(Xs),
            case (Nxt =:= nil orelse Nxt =:= []) of
                true -> bytes_concat(lists:reverse([al_car(Xs) | Acc]));
                false -> xaire_join_sp_loop(Nxt, [" " | [al_car(Xs) | Acc]])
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
        false -> xaire_to_hex_loop(al_div(U, 16), [xaire_hex_digit_ch(al_mod(U, 16)) | Acc])
    end.

%% Formats a 64-bit unsigned address or value in lowercase hexadecimal for diagnostics and ptr printing.
% -spec xaire_to_hex(any()) -> string().
xaire_to_hex(U) ->
    xaire_to_hex_loop(xaire_uwrap(U, 64), nil).

%% Normalizes an AIR symbol or string token to a non-empty identifier string (lowercasing strings).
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
        false -> xaire_vec_to_list_loop(V, al_wrap((I - 1)), [al_at(V, I) | Acc])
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
            false -> [Ax | E]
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
    case (al_truthy(xaire_f64_nan_p(A)) orelse al_truthy(xaire_f64_nan_p(B)) orelse al_truthy(xaire_f64_nan_p(C))) of
        true -> xaire_f64_nan();
        false -> case ((A == xaire_f64_inf()) orelse (A == xaire_f64_ninf()) orelse (B == xaire_f64_inf()) orelse (B == xaire_f64_ninf())) of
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

%% Wraps a boolean condition as a tagged AIR b1 value (t or nil).
xaire_mk_b1(B) ->
    ['xaire-b1', case (B =:= nil orelse B =:= []) of
    true -> nil;
    false -> true
end].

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
    ((is_list(V) andalso V =/= []) andalso ((al_car(V) =:= 'xaire-i64') orelse (al_car(V) =:= 'xaire-f64') orelse (al_car(V) =:= 'xaire-ptr') orelse (al_car(V) =:= 'xaire-b1') orelse (al_car(V) =:= 'xaire-vec'))).

%% Recognizes interpreter-internal boxed wrapper records that must not be treated as user cons pairs.
% -spec xaire_special_val_p(any()) -> boolean().
xaire_special_val_p(V) ->
    ((is_list(V) andalso V =/= []) andalso ((al_car(V) =:= 'xaire-href') orelse (al_car(V) =:= 'xaire-clo') orelse (al_car(V) =:= 'xaire-struct') orelse (al_car(V) =:= 'xaire-aobj') orelse (al_car(V) =:= 'xaire-hamt-fallback'))).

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
    case al_truthy(xaire_tag_head_p(V, 'xaire-b1')) of
        true -> (not al_null(al_nth(1, V)));
        false -> case al_truthy(xaire_tag_head_p(V, 'xaire-i64')) of
            true -> (not (al_nth(1, V) == 0));
            false -> (not (V =:= nil orelse V =:= []))
        end
    end.

%% Dereference arena wrapper (checking dead_gens). Returns (values ok v-or-trap).
% -spec xaire_deref(any(), xaae_gen_set()) -> any().
xaire_deref(V, DeadGens) ->
    case al_truthy(xaire_tag_head_p(V, 'xaire-aobj')) of
        true ->
            Gen = al_nth(1, V),
            Payload = al_nth(2, V),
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
        false -> xaire_push_all_wl(al_cdr(Xs), [al_car(Xs) | Wl])
    end.

%% Pushes all keys and values of a map onto the dead-arena traversal worklist.
% -spec xaire_push_map_wl(list(Kt), #{Kt => Vt}, xaae_any_list()) -> xaae_any_list().
xaire_push_map_wl(Ks, M, Wl) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Wl;
        false ->
            K = al_car(Ks),
            xaire_push_map_wl(al_cdr(Ks), M, [K | [maps:get(K, M, nil) | Wl]])
    end.

%% Iteratively walks nested values and hrefs via an explicit worklist, trapping on any dead arena generation.
% -spec xaire_check_no_dead_wl(xaae_any_list(), xaae_gen_set(), xaae_int_map()) -> any().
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
                            false -> case al_truthy(xaire_tag_head_p(Dv, 'xaire-struct')) of
                                true -> xaire_check_no_dead_wl(xaire_push_all_wl(al_nth(2, Dv), Rem), DeadGens, Agen);
                                false -> case (is_list(Dv) andalso Dv =/= []) of
                                    true -> xaire_check_no_dead_wl([al_car(Dv) | [al_cdr(Dv) | Rem]], DeadGens, Agen);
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
    end.

%% Tail-recursive deep structural equality (checking dead-gens at every level; closures compared by eq)
%% Pushes element-wise pairs from two lists onto the deep structural-equality worklist.
% -spec xaire_push_zip_wl(list(A), list(B), xaae_pair_list(A, B)) -> xaae_pair_list(A, B).
xaire_push_zip_wl(Xs, Ys, Wl) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse (Ys =:= nil orelse Ys =:= [])) of
        true -> Wl;
        false -> xaire_push_zip_wl(al_cdr(Xs), al_cdr(Ys), [[al_car(Xs) | al_car(Ys)] | Wl])
    end.

%% Verifies matching map keys and pushes corresponding value pairs onto the deep equality worklist.
% -spec xaire_push_map_cmp_wl(list(Kt), #{Kt => Vt}, #{Kt => Vt}, xaae_pair_list(Vt, Vt)) -> any().
xaire_push_map_cmp_wl(Ks, M1, M2, Wl) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> {values, true, Wl};
        false ->
            K = al_car(Ks),
            case (not maps:is_key(K, M2)) of
                true -> {values, nil, nil};
                false -> xaire_push_map_cmp_wl(al_cdr(Ks), M1, M2, [[maps:get(K, M1, nil) | maps:get(K, M2, nil)] | Wl])
            end
    end.

%% Dereferences arena wrappers and reifies single-level heap hrefs (pairs, vecs, boxed f64) from virtual memory.
% -spec xaire_deref_mem(any(), xaae_gen_set(), xaae_mem_map()) -> any().
xaire_deref_mem(V, DeadGens, Mem) ->
    {values, Ok, Dv} = xaire_deref(V, DeadGens),
    case (Ok =:= nil orelse Ok =:= []) of
        true -> {values, nil, Dv};
        false -> case (al_truthy(xaire_tag_head_p(Dv, 'xaire-href')) andalso (not (Mem =:= nil orelse Mem =:= []))) of
            true -> Addr = al_nth(1, Dv),
            Htag = al_nth(2, Dv),
            case (Htag == 1) of
                true -> {values, true, [xaire_mem_load(Mem, (Addr + 8), "val") | xaire_mem_load(Mem, (Addr + 16), "val")]};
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
                    false -> {values, true, Dv}
                end
            end;
            false -> {values, true, Dv}
        end
    end.

%% Recursively materializes href-backed keys and values inside a map when returning top-level results.
% -spec xaire_reify_map_kvs(xaae_any_list(), xaae_env_map(), xaae_mem_map(), xaae_gen_set(), integer(), xaae_pair_list(any(), any())) -> xaae_env_map().
xaire_reify_map_kvs(Ks, M, Mem, Dgen, Depth, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> map_from_pairs(lists:reverse(Acc));
        false ->
            K = al_car(Ks),
            Rk = xaire_reify_mem_val(K, Mem, Dgen, al_wrap((Depth + 1))),
            Rv = xaire_reify_mem_val(maps:get(K, M, nil), Mem, Dgen, al_wrap((Depth + 1))),
            xaire_reify_map_kvs(al_cdr(Ks), M, Mem, Dgen, Depth, [[Rk | Rv] | Acc])
    end.

%% Materializes each element of a list through xaire-reify-mem-val for final result formatting.
% -spec xaire_reify_list_items(xaae_any_list(), xaae_mem_map(), xaae_gen_set(), integer(), xaae_any_list()) -> xaae_any_list().
xaire_reify_list_items(Xs, Mem, Dgen, Depth, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false -> xaire_reify_list_items(al_cdr(Xs), Mem, Dgen, Depth, [xaire_reify_mem_val(al_car(Xs), Mem, Dgen, al_wrap((Depth + 1))) | Acc])
    end.

%% Converts AIR-L heap hrefs (pairs, vecs, boxed f64) and arena wrappers into host values (capped at depth 128).
% -spec xaire_reify_mem_val(any(), xaae_mem_map(), xaae_gen_set(), integer()) -> any().
xaire_reify_mem_val(V, Mem, Dgen, Depth) ->
    case (Depth > 128) of
        true -> V;
        false -> case al_truthy(xaire_tag_head_p(V, 'xaire-aobj')) of
            true -> xaire_reify_mem_val(al_nth(2, V), Mem, Dgen, Depth);
            false -> case al_truthy(xaire_tag_head_p(V, 'xaire-href')) of
                true -> Addr = al_nth(1, V),
                Htag = al_nth(2, V),
                case (Htag == 1) of
                    true -> [xaire_reify_mem_val(xaire_mem_load(Mem, (Addr + 8), "val"), Mem, Dgen, al_wrap((Depth + 1))) | xaire_reify_mem_val(xaire_mem_load(Mem, (Addr + 16), "val"), Mem, Dgen, al_wrap((Depth + 1)))];
                    false -> case (Htag == 5) of
                        true -> Hk = xaire_href_hdr_kind(Addr, Mem),
                        case (is_number(Hk) andalso (Hk == 104)) of
                            true -> Vlen = xaire_unwrap_int(xaire_mem_load(Mem, (Addr + 8), "i64")),
                            xaire_list_to_vec(xaire_reify_list_items(xaire_href_vec_to_list(Mem, Addr, 0, Vlen, nil), Mem, Dgen, Depth, nil));
                            false -> case (is_number(Hk) andalso (Hk == 216)) of
                                true -> xaire_unwrap_f64(xaire_mem_load(Mem, (Addr + 8), "f64"));
                                false -> V
                            end
                        end;
                        false -> V
                    end
                end;
                false -> case ((is_list(V) andalso V =/= []) andalso (not al_truthy(xaire_raw_p(V))) andalso (not al_truthy(xaire_special_val_p(V)))) of
                    true -> [xaire_reify_mem_val(al_car(V), Mem, Dgen, al_wrap((Depth + 1))) | xaire_reify_mem_val(al_cdr(V), Mem, Dgen, al_wrap((Depth + 1)))];
                    false -> case (is_tuple(V) andalso element(1, V) =:= al_vec) of
                        true -> xaire_list_to_vec(xaire_reify_list_items(xaire_vec_to_list(V), Mem, Dgen, Depth, nil));
                        false -> case is_map(V) of
                            true -> xaire_reify_map_kvs(maps:keys(V), V, Mem, Dgen, Depth, nil);
                            false -> V
                        end
                    end
                end
            end
        end
    end.

%% Reifies a list of return values from virtual memory before finalizing interpreter output.
% -spec xaire_reify_mem_list(xaae_any_list(), xaae_mem_map(), xaae_gen_set(), xaae_any_list()) -> xaae_any_list().
xaire_reify_mem_list(Vals, Mem, Dgen, Acc) ->
    case (Vals =:= nil orelse Vals =:= []) of
        true -> lists:reverse(Acc);
        false -> xaire_reify_mem_list(al_cdr(Vals), Mem, Dgen, [xaire_reify_mem_val(al_car(Vals), Mem, Dgen, 0) | Acc])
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
            xaire_href_vec_push_wl(A1, A2, (I + 1), N, [[E1 | E2] | Wl], Mem)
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
                        false -> case (al_truthy(xaire_tag_head_p(Dx, 'xaire-clo')) andalso al_truthy(xaire_tag_head_p(Dy, 'xaire-clo'))) of
                            true -> case (Dx =:= Dy) of
                                true -> xaire_deep_equal_wl(Rem, DeadGens, Mem);
                                false -> {values, true, nil}
                            end;
                            false -> case (al_truthy(xaire_tag_head_p(Dx, 'xaire-clo')) orelse al_truthy(xaire_tag_head_p(Dy, 'xaire-clo'))) of
                                true -> {values, true, nil};
                                false -> case (al_truthy(xaire_tag_head_p(Dx, 'xaire-href')) andalso al_truthy(xaire_tag_head_p(Dy, 'xaire-href'))) of
                                    true -> case ((al_nth(1, Dx) == al_nth(1, Dy)) andalso (al_nth(2, Dx) == al_nth(2, Dy))) of
                                        true -> xaire_deep_equal_wl(Rem, DeadGens, Mem);
                                        false -> case ((al_nth(2, Dx) == 5) andalso (al_nth(2, Dy) == 5) andalso (not (Mem =:= nil orelse Mem =:= []))) of
                                            true -> A1 = al_nth(1, Dx),
                                            A2 = al_nth(1, Dy),
                                            Hk1 = xaire_href_hdr_kind(A1, Mem),
                                            Hk2 = xaire_href_hdr_kind(A2, Mem),
                                            Tb1 = xaire_href_totb(A1, Mem),
                                            Tb2 = xaire_href_totb(A2, Mem),
                                            case (is_number(Hk1) andalso is_number(Hk2) andalso (Hk1 == Hk2) andalso ((Hk1 == 120) orelse (Hk1 == 152)) andalso (Tb1 == Tb2) andalso (Tb1 >= 16)) of
                                                true -> case al_truthy(xaire_href_raw_payload_eq(A1, A2, 16, Tb1, (Hk1 == 120), Mem)) of
                                                    true ->
                                                        T1 = xaire_mem_load(Mem, (A1 + 8), "val"),
                                                        T2 = xaire_mem_load(Mem, (A2 + 8), "val"),
                                                        xaire_deep_equal_wl([[T1 | T2] | Rem], DeadGens, Mem);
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
                                    false -> case (((al_truthy(xaire_tag_head_p(Dx, 'xaire-href')) andalso (al_nth(2, Dx) == 5) andalso (is_tuple(Dy) andalso element(1, Dy) =:= al_vec)) orelse (al_truthy(xaire_tag_head_p(Dy, 'xaire-href')) andalso (al_nth(2, Dy) == 5) andalso (is_tuple(Dx) andalso element(1, Dx) =:= al_vec))) andalso (not (Mem =:= nil orelse Mem =:= []))) of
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
                                        case (is_number(Hk) andalso ((Hk == 120) orelse (Hk == 152)) andalso (Tb >= 16) andalso (al_len(Vv) == al_div((Tb - 8), 8))) of
                                            true ->
                                                K = al_div((Tb - 16), 8),
                                                {values, Okc, Eqp} = xaire_href_raw_vs_vec_eq(A1_1, Vv, 1, K, (Hk == 120), DeadGens, Mem),
                                                case (Okc =:= nil orelse Okc =:= []) of
                                                    true -> {values, nil, Eqp};
                                                    false -> case (Eqp =:= nil orelse Eqp =:= []) of
                                                        true -> {values, true, nil};
                                                        false -> T1_1 = xaire_mem_load(Mem, (A1_1 + 8), "val"),
                                                        xaire_deep_equal_wl([[T1_1 | al_at(Vv, 0)] | Rem], DeadGens, Mem)
                                                    end
                                                end;
                                            false -> {values, true, nil}
                                        end;
                                        false -> case (al_truthy(xaire_tag_head_p(Dx, 'xaire-struct')) andalso al_truthy(xaire_tag_head_p(Dy, 'xaire-struct'))) of
                                            true -> Fx = al_nth(2, Dx),
                                            Fy = al_nth(2, Dy),
                                            case ((al_nth(1, Dx) =:= al_nth(1, Dy)) andalso (xaire_list_len(Fx) == xaire_list_len(Fy))) of
                                                true -> xaire_deep_equal_wl(xaire_push_zip_wl(Fx, Fy, Rem), DeadGens, Mem);
                                                false -> {values, true, nil}
                                            end;
                                            false -> case ((is_list(Dx) andalso Dx =/= []) andalso (not al_truthy(xaire_raw_p(Dx))) andalso (not al_truthy(xaire_special_val_p(Dx))) andalso (is_list(Dy) andalso Dy =/= []) andalso (not al_truthy(xaire_raw_p(Dy))) andalso (not al_truthy(xaire_special_val_p(Dy)))) of
                                                true -> xaire_deep_equal_wl([[al_car(Dx) | al_car(Dy)] | [[al_cdr(Dx) | al_cdr(Dy)] | Rem]], DeadGens, Mem);
                                                false -> case ((is_tuple(Dx) andalso element(1, Dx) =:= al_vec) andalso (is_tuple(Dy) andalso element(1, Dy) =:= al_vec)) of
                                                    true -> case (al_len(Dx) == al_len(Dy)) of
                                                        true -> xaire_deep_equal_wl(xaire_push_zip_wl(xaire_vec_to_list(Dx), xaire_vec_to_list(Dy), Rem), DeadGens, Mem);
                                                        false -> {values, true, nil}
                                                    end;
                                                    false -> case (is_map(Dx) andalso is_map(Dy)) of
                                                        true -> case (not (al_len(Dx) == al_len(Dy))) of
                                                            true -> {values, true, nil};
                                                            false ->
                                                                {values, Okm, Nwl} = xaire_push_map_cmp_wl(maps:keys(Dx), Dx, Dy, Rem),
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
    end.

%% Computes proper-list length while dereferencing each cons link against dead-arena generations.
% -spec xaire_list_len_deref(any(), xaae_gen_set(), integer()) -> any().
xaire_list_len_deref(Xs, DeadGens, N) ->
    {values, Ok, Dv} = xaire_deref(Xs, DeadGens),
    case (Ok =:= nil orelse Ok =:= []) of
        true -> {values, nil, Dv};
        false -> case (Dv =:= nil orelse Dv =:= []) of
            true -> {values, true, N};
            false -> case ((is_list(Dv) andalso Dv =/= []) andalso (not al_truthy(xaire_raw_p(Dv))) andalso (not al_truthy(xaire_special_val_p(Dv)))) of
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
            true -> xaire_rt_list_length(xaire_mem_load(Mem, (al_nth(1, Dv) + 16), "val"), DeadGens, Mem, al_wrap((N + 1)));
            false -> case ((is_list(Dv) andalso Dv =/= []) andalso (not al_truthy(xaire_raw_p(Dv))) andalso (not al_truthy(xaire_special_val_p(Dv)))) of
                true -> xaire_rt_list_length(al_cdr(Dv), DeadGens, Mem, al_wrap((N + 1)));
                false -> {values, true, [N]}
            end
        end
    end.

%% Reverses a list onto a tail while checking arena liveness at each cons cell; traps on improper lists.
% -spec xaire_rev_append_deref(any(), xaae_any_list(), xaae_gen_set()) -> any().
xaire_rev_append_deref(Xs, Tail, DeadGens) ->
    {values, Ok, Dv} = xaire_deref(Xs, DeadGens),
    case (Ok =:= nil orelse Ok =:= []) of
        true -> {values, nil, Dv};
        false -> case (Dv =:= nil orelse Dv =:= []) of
            true -> {values, true, Tail};
            false -> case ((is_list(Dv) andalso Dv =/= []) andalso (not al_truthy(xaire_raw_p(Dv))) andalso (not al_truthy(xaire_special_val_p(Dv)))) of
                true -> xaire_rev_append_deref(al_cdr(Dv), [al_car(Dv) | Tail], DeadGens);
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
                true -> xaire_evac_push(al_nth(1, Sw), [['ev-href-slot', SrcAddr, DstBase, Off, Limit, Tag] | Stk], DeadGens, OuterGen, Evst);
                false -> case (Sw =:= nil orelse Sw =:= []) of
                    true -> xaire_evac_href_step(SrcAddr, DstBase, (Off + 8), Limit, Tag, Stk, DeadGens, OuterGen, Evst);
                    false -> Nm = al_put(Mem, (DstBase + Off), Sw),
                    xaire_evac_href_step(SrcAddr, DstBase, (Off + 8), Limit, Tag, Stk, DeadGens, OuterGen, [Nm, al_nth(1, Evst), al_nth(2, Evst), al_nth(3, Evst)])
                end
            end
    end.

%% Unwinds explicit evacuation continuation frames, rebuilding copied values in the surviving outer generation.
% -spec xaire_evac_finish(any(), xaae_any_list(), xaae_gen_set(), integer(), xaae_any_list()) -> any().
xaire_evac_finish(Val, Stk, DeadGens, OuterGen, Evst) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> {values, true, [Val | Evst]};
        false ->
            Fr = al_car(Stk),
            Rem = al_cdr(Stk),
            Tag = al_nth(0, Fr),
            case (Tag =:= 'ev-aobj') of
                true -> Og = al_nth(1, Fr),
                xaire_evac_finish(case (Og == 0) of
    true -> Val;
    false -> xaire_mk_aobj(Og, Val)
end, Rem, DeadGens, OuterGen, Evst);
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
                        true -> xaire_evac_push(al_nth(2, Fr), [['ev-cons-r', al_nth(1, Fr), Val] | Rem], DeadGens, OuterGen, Evst);
                        false -> case (Tag =:= 'ev-cons-r') of
                            true -> P = [al_nth(2, Fr) | Val],
                            xaire_evac_finish(P, Rem, DeadGens, OuterGen, Evst);
                            false -> case (Tag =:= 'ev-vec') of
                                true -> Done = [Val | al_nth(2, Fr)],
                                Todo = al_nth(3, Fr),
                                case (Todo =:= nil orelse Todo =:= []) of
                                    true -> xaire_evac_finish(xaire_list_to_vec(lists:reverse(Done)), Rem, DeadGens, OuterGen, Evst);
                                    false -> xaire_evac_push(al_car(Todo), [['ev-vec', al_nth(1, Fr), Done, al_cdr(Todo)] | Rem], DeadGens, OuterGen, Evst)
                                end;
                                false -> case (Tag =:= 'ev-struct') of
                                    true -> Done_1 = [Val | al_nth(3, Fr)],
                                    Todo_1 = al_nth(4, Fr),
                                    case (Todo_1 =:= nil orelse Todo_1 =:= []) of
                                        true -> xaire_evac_finish(xaire_mk_struct(al_nth(2, Fr), lists:reverse(Done_1)), Rem, DeadGens, OuterGen, Evst);
                                        false -> xaire_evac_push(al_car(Todo_1), [['ev-struct', al_nth(1, Fr), al_nth(2, Fr), Done_1, al_cdr(Todo_1)] | Rem], DeadGens, OuterGen, Evst)
                                    end;
                                    false -> case (Tag =:= 'ev-clo') of
                                        true -> Done_2 = [Val | al_nth(3, Fr)],
                                        Todo_2 = al_nth(4, Fr),
                                        case (Todo_2 =:= nil orelse Todo_2 =:= []) of
                                            true -> xaire_evac_finish(xaire_mk_clo(al_nth(2, Fr), lists:reverse(Done_2)), Rem, DeadGens, OuterGen, Evst);
                                            false -> xaire_evac_push(al_car(Todo_2), [['ev-clo', al_nth(1, Fr), al_nth(2, Fr), Done_2, al_cdr(Todo_2)] | Rem], DeadGens, OuterGen, Evst)
                                        end;
                                        false -> case (Tag =:= 'ev-map-k') of
                                            true -> CurPair = al_nth(1, Fr),
                                            xaire_evac_push(al_cdr(CurPair), [['ev-map-v', Val, al_nth(2, Fr), al_nth(3, Fr)] | Rem], DeadGens, OuterGen, Evst);
                                            false -> case (Tag =:= 'ev-map-v') of
                                                true -> Done_3 = [[al_nth(1, Fr) | Val] | al_nth(3, Fr)],
                                                Todo_3 = al_nth(2, Fr),
                                                case (Todo_3 =:= nil orelse Todo_3 =:= []) of
                                                    true -> xaire_evac_finish(map_from_pairs(lists:reverse(Done_3)), Rem, DeadGens, OuterGen, Evst);
                                                    false -> xaire_evac_push(al_car(al_car(Todo_3)), [['ev-map-k', al_car(Todo_3), al_cdr(Todo_3), Done_3] | Rem], DeadGens, OuterGen, Evst)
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
    end.

%% Extracts a map's entries into an explicit (key . val) list for tail-recursive evacuation and formatting.
% -spec xaire_evac_map_pairs(list(Kt), #{Kt => Vt}, xaae_pair_list(Kt, Vt)) -> xaae_pair_list(Kt, Vt).
xaire_evac_map_pairs(Ks, M, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> lists:reverse(Acc);
        false ->
            K = al_car(Ks),
            xaire_evac_map_pairs(al_cdr(Ks), M, [[K | maps:get(K, M, nil)] | Acc])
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
                true -> xaire_evac_push(Pl, [['ev-aobj', OuterGen] | Stk], DeadGens, OuterGen, Evst);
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
                        false -> xaire_evac_push(al_car(Caps), [['ev-clo', 0, al_nth(1, V), nil, al_cdr(Caps)] | Stk], DeadGens, OuterGen, Evst)
                    end;
                    false -> case al_truthy(xaire_tag_head_p(V, 'xaire-struct')) of
                        true -> Fs = al_nth(2, V),
                        case (Fs =:= nil orelse Fs =:= []) of
                            true -> xaire_evac_finish(V, Stk, DeadGens, OuterGen, Evst);
                            false -> xaire_evac_push(al_car(Fs), [['ev-struct', 0, al_nth(1, V), nil, al_cdr(Fs)] | Stk], DeadGens, OuterGen, Evst)
                        end;
                        false -> case (is_list(V) andalso V =/= []) of
                            true -> xaire_evac_push(al_car(V), [['ev-cons-l', 0, al_cdr(V)] | Stk], DeadGens, OuterGen, Evst);
                            false -> case (is_tuple(V) andalso element(1, V) =:= al_vec) of
                                true -> Xs = xaire_vec_to_list(V),
                                case (Xs =:= nil orelse Xs =:= []) of
                                    true -> xaire_evac_finish(V, Stk, DeadGens, OuterGen, Evst);
                                    false -> xaire_evac_push(al_car(Xs), [['ev-vec', 0, nil, al_cdr(Xs)] | Stk], DeadGens, OuterGen, Evst)
                                end;
                                false -> case is_map(V) of
                                    true -> Ks = maps:keys(V),
                                    case (Ks =:= nil orelse Ks =:= []) of
                                        true -> xaire_evac_finish(V, Stk, DeadGens, OuterGen, Evst);
                                        false ->
                                            Kvs = xaire_evac_map_pairs(Ks, V, nil),
                                            xaire_evac_push(al_car(al_car(Kvs)), [['ev-map-k', al_car(Kvs), al_cdr(Kvs), nil] | Stk], DeadGens, OuterGen, Evst)
                                    end;
                                    false -> xaire_evac_finish(V, Stk, DeadGens, OuterGen, Evst)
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
        true -> {values, true, [lists:reverse(Acc) | Evst]};
        false ->
            {values, Ok, Res} = xaire_evac_push(al_car(Vals), nil, DeadGens, OuterGen, Evst),
            case (Ok =:= nil orelse Ok =:= []) of
                true -> {values, nil, Res};
                false -> xaire_evacuate_list(al_cdr(Vals), DeadGens, OuterGen, al_cdr(Res), [al_car(Res) | Acc])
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
                false -> f64_to_str(X)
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
                true -> bytes_concat(lists:reverse([al_car(Xs) | Acc]));
                false -> xaire_fmt_list_join(Nxt, Sep, [Sep | [al_car(Xs) | Acc]])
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
            S1 = [[1 | al_car(Kv)] | [[0 | ":"] | [[1 | al_cdr(Kv)] | Stk]]],
            case (Nxt =:= nil orelse Nxt =:= []) of
                true -> S1;
                false -> xaire_push_map_fmt_rev(Nxt, [[0 | " "] | S1])
            end
    end.

%% Decodes raw f64/f32 bit lanes of a SIMD vector into printable floats before formatting.
% -spec xaire_fmt_vec_elems(string(), xaae_any_list(), xaae_any_list()) -> xaae_any_list().
xaire_fmt_vec_elems(Ety, Elems, Acc) ->
    case (Elems =:= nil orelse Elems =:= []) of
        true -> lists:reverse(Acc);
        false ->
            El = al_car(Elems),
            xaire_fmt_vec_elems(Ety, al_cdr(Elems), [case (Ety =:= "f64") of
    true -> xaire_bits_to_f64(El);
    false -> case (Ety =:= "f32") of
        true -> xaire_bits32_to_f64(El);
        false -> El
    end
end | Acc])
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
                true -> xaire_fmt_loop(Rem, [Item | Out]);
                false -> case al_truthy(xaire_tag_head_p(Item, 'xaire-aobj')) of
                    true -> xaire_fmt_loop([[1 | al_nth(2, Item)] | Rem], Out);
                    false -> case al_truthy(xaire_tag_head_p(Item, 'xaire-i64')) of
                        true -> xaire_fmt_loop(Rem, [al_str(al_nth(1, Item)) | Out]);
                        false -> case al_truthy(xaire_tag_head_p(Item, 'xaire-f64')) of
                            true -> xaire_fmt_loop(Rem, [xaire_fmt_f64(al_nth(1, Item)) | Out]);
                            false -> case al_truthy(xaire_tag_head_p(Item, 'xaire-b1')) of
                                true -> xaire_fmt_loop(Rem, [case al_truthy(al_nth(1, Item)) of
    true -> "t";
    false -> "nil"
end | Out]);
                                false -> case al_truthy(xaire_tag_head_p(Item, 'xaire-ptr')) of
                                    true -> xaire_fmt_loop(Rem, [("#<ptr 0x" ++ (xaire_to_hex(al_nth(1, Item)) ++ ">")) | Out]);
                                    false -> case al_truthy(xaire_tag_head_p(Item, 'xaire-href')) of
                                        true -> xaire_fmt_loop(Rem, [("#<href 0x" ++ (xaire_to_hex((al_nth(1, Item) + al_nth(2, Item))) ++ ">")) | Out]);
                                        false -> case al_truthy(xaire_tag_head_p(Item, 'xaire-clo')) of
                                            true -> xaire_fmt_loop(Rem, [("#<closure " ++ (al_nth(1, Item) ++ ">")) | Out]);
                                            false -> case al_truthy(xaire_tag_head_p(Item, 'xaire-hamt-fallback')) of
                                                true -> xaire_fmt_loop(Rem, ["#<hamt-fallback>" | Out]);
                                                false -> case al_truthy(xaire_tag_head_p(Item, 'xaire-struct')) of
                                                    true -> Fs = al_nth(2, Item),
                                                    xaire_fmt_loop(xaire_push_sep_items(Fs, [[0 | ">"] | Rem]), [("#<struct " ++ (al_nth(1, Item) ++ " ")) | Out]);
                                                    false -> case al_truthy(xaire_tag_head_p(Item, 'xaire-vec')) of
                                                        true -> Es = xaire_fmt_vec_elems(al_nth(1, Item), al_nth(2, Item), nil),
                                                        xaire_fmt_loop(xaire_push_sep_items(Es, [[0 | ")"] | Rem]), ["#(" | Out]);
                                                        false -> case (is_list(Item) andalso Item =/= []) of
                                                            true -> Col = xaire_collect_pair(Item, nil),
                                                            xaire_fmt_loop(xaire_push_sep_items(lists:reverse(al_car(Col)), case al_null(al_cdr(Col)) of
    true -> [[0 | ")"] | Rem];
    false -> [[0 | " . "] | [[1 | al_cdr(Col)] | [[0 | ")"] | Rem]]]
end), ["(" | Out]);
                                                            false -> case (is_tuple(Item) andalso element(1, Item) =:= al_vec) of
                                                                true -> Es_1 = xaire_vec_to_list(Item),
                                                                xaire_fmt_loop(xaire_push_sep_items(Es_1, [[0 | ")"] | Rem]), ["#(" | Out]);
                                                                false -> case is_map(Item) of
                                                                    true -> Ks = maps:keys(Item),
                                                                    case (Ks =:= nil orelse Ks =:= []) of
                                                                        true -> xaire_fmt_loop(Rem, ["#{}" | Out]);
                                                                        false ->
                                                                            Kvs = xaire_evac_map_pairs(Ks, Item, nil),
                                                                            xaire_fmt_loop(xaire_push_map_fmt_rev(lists:reverse(Kvs), [[0 | "}"] | Rem]), ["#{" | Out])
                                                                    end;
                                                                    false -> case is_float(Item) of
                                                                        true -> xaire_fmt_loop(Rem, [xaire_fmt_f64(Item) | Out]);
                                                                        false -> xaire_fmt_loop(Rem, [format_sexp(Item) | Out])
                                                                    end
                                                                end
                                                            end
                                                        end
                                                    end
                                                end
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

%% Walks a cons spine (unwrapping arena objects) to separate list elements from any non-nil dotted tail.
% -spec xaire_collect_pair(any(), xaae_any_list()) -> {xaae_any_list(), any()}.
xaire_collect_pair(P, Acc) ->
    case al_truthy(xaire_tag_head_p(P, 'xaire-aobj')) of
        true -> xaire_collect_pair(al_nth(2, P), Acc);
        false -> case ((is_list(P) andalso P =/= []) andalso (not al_truthy(xaire_raw_p(P))) andalso (not al_truthy(xaire_special_val_p(P)))) of
            true -> xaire_collect_pair(al_cdr(P), [al_car(P) | Acc]);
            false -> [Acc | P]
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
            S1 = [[1 | It] | Stk],
            case (Nxt =:= nil orelse Nxt =:= []) of
                true -> S1;
                false -> xaire_push_sep_items_rev(Nxt, [[0 | " "] | S1])
            end
    end.

%% Schedules a sequence of values onto the formatter stack in forward order with space separators.
% -spec xaire_push_sep_items(xaae_any_list(), xaae_fmt_stk()) -> xaae_fmt_stk().
xaire_push_sep_items(Items, Stk) ->
    xaire_push_sep_items_rev(lists:reverse(Items), Stk).

%% Formats any interpreter runtime value into its canonical printable string representation.
% -spec xaire_format_val(any()) -> string().
xaire_format_val(V) ->
    xaire_fmt_loop([[1 | V]], nil).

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
                                false -> case al_truthy(xaire_tag_head_p(Dv, 'xaire-struct')) of
                                    true -> 5;
                                    false -> case al_truthy(xaire_tag_head_p(Dv, 'xaire-hamt-fallback')) of
                                        true -> 5;
                                        false -> case (is_list(Dv) andalso Dv =/= []) of
                                            true -> 1;
                                            false -> case ((is_tuple(Dv) andalso element(1, Dv) =:= al_vec) orelse is_map(Dv) orelse is_float(Dv) orelse (is_tuple(Dv) andalso element(1, Dv) =:= al_vec) orelse (is_tuple(Dv) andalso element(1, Dv) =:= al_vec) orelse (is_tuple(Dv) andalso element(1, Dv) =:= al_vec) orelse (is_tuple(Dv) andalso element(1, Dv) =:= al_vec) orelse (is_tuple(Dv) andalso element(1, Dv) =:= al_vec) orelse al_truthy(slicep(Dv)) orelse is_pid(Dv) orelse (is_tuple(Dv) andalso element(1, Dv) =:= al_future)) of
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
end}
    end.

%% Reads the low-byte object-kind subtag from an AIR-L heap object's header word at its base address.
% -spec xaire_href_hdr_kind(any(), xaae_mem_map()) -> any().
xaire_href_hdr_kind(Addr, Mem) ->
    W = maps:get(Addr, Mem, nil),
    case (W =:= nil orelse W =:= []) of
        true -> nil;
        false -> case al_truthy(xaire_tag_head_p(W, wraw)) of
            true -> al_mod(al_nth(1, W), 256);
            false -> case is_number(W) of
                true -> al_mod(W, 256);
                false -> nil
            end
        end
    end.

%% Checks whether a dereferenced value or heap href matches an AIR kind name (fix, number, list, pair, vec, etc.).
% -spec xaire_val_is_kind_p(any(), string(), xaae_gen_set(), xaae_mem_map()) -> any().
xaire_val_is_kind_p(V, Kname, DeadGens, Mem) ->
    {values, Ok, Dv} = xaire_deref(V, DeadGens),
    case (Ok =:= nil orelse Ok =:= []) of
        true -> {values, nil, Dv};
        false -> case (Kname =:= "fix") of
            true -> {values, true, xaire_fixnum_p(Dv)};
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
    false -> ((Dv =:= nil orelse Dv =:= []) orelse ((is_list(Dv) andalso Dv =/= []) andalso (not al_truthy(xaire_raw_p(Dv))) andalso (not al_truthy(xaire_special_val_p(Dv)))))
end};
                    false -> case al_truthy(xaire_tag_head_p(Dv, 'xaire-href')) of
                        true -> Ki = xaire_kind_info(Kname),
                        Addr = al_nth(1, Dv),
                        Tg_1 = al_nth(2, Dv),
                        Hk_1 = xaire_href_hdr_kind(Addr, Mem),
                        {values, true, case (Kname =:= "vec") of
    true -> ((Tg_1 == 5) andalso is_number(Hk_1) andalso ((Hk_1 == 104) orelse (Hk_1 == 120) orelse (Hk_1 == 152)));
    false -> ((not (Ki =:= nil orelse Ki =:= [])) andalso (Tg_1 == al_nth(1, Ki)) andalso is_number(Hk_1) andalso (Hk_1 == al_nth(0, Ki)))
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
                                        true -> case (is_tuple(Dv) andalso element(1, Dv) =:= al_vec) of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> case al_truthy(xaire_tag_head_p(Dv, 'xaire-struct')) of true -> ((al_nth(1, Dv) =:= "vec") orelse (al_nth(1, Dv) =:= "raw-f64-struct") orelse (al_nth(1, Dv) =:= "raw-i64-struct")); false -> nil end end;
                                        false -> case (Kname =:= "raw-f64-struct") of
                                            true -> case al_truthy(xaire_tag_head_p(Dv, 'xaire-struct')) of true -> (al_nth(1, Dv) =:= "raw-f64-struct"); false -> nil end;
                                            false -> case (Kname =:= "i64-vec") of
                                                true -> (is_tuple(Dv) andalso element(1, Dv) =:= al_vec);
                                                false -> case (Kname =:= "raw-i64-struct") of
                                                    true -> case al_truthy(xaire_tag_head_p(Dv, 'xaire-struct')) of true -> (al_nth(1, Dv) =:= "raw-i64-struct"); false -> nil end;
                                                    false -> case (Kname =:= "map") of
                                                        true -> is_map(Dv);
                                                        false -> case (Kname =:= "future") of
                                                            true -> (is_tuple(Dv) andalso element(1, Dv) =:= al_future);
                                                            false -> case (Kname =:= "i32-vec") of
                                                                true -> (is_tuple(Dv) andalso element(1, Dv) =:= al_vec);
                                                                false -> case (Kname =:= "slice") of
                                                                    true -> slicep(Dv);
                                                                    false -> case (Kname =:= "f64") of
                                                                        true -> is_float(Dv);
                                                                        false -> case (Kname =:= "u8-vec") of
                                                                            true -> (is_tuple(Dv) andalso element(1, Dv) =:= al_vec);
                                                                            false -> case (Kname =:= "cell") of
                                                                                true -> case al_truthy(xaire_tag_head_p(Dv, 'xaire-struct')) of true -> (al_nth(1, Dv) =:= "cell"); false -> nil end;
                                                                                false -> case (Kname =:= "hnode") of
                                                                                    true -> case al_truthy(xaire_tag_head_p(Dv, 'xaire-struct')) of true -> (al_nth(1, Dv) =:= "hnode"); false -> nil end;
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
end}
                    end
                end
            end
        end
    end.

%% Computes logical length of a collection, string, struct, or list for dynamic (len-of ...) fact verification.
% -spec xaire_val_len(any(), xaae_gen_set()) -> any().
xaire_val_len(V, DeadGens) ->
    {values, Ok, Dv} = xaire_deref(V, DeadGens),
    case (Ok =:= nil orelse Ok =:= []) of
        true -> {values, nil, Dv};
        false -> case (is_tuple(Dv) andalso element(1, Dv) =:= al_vec) of
            true -> {values, true, al_len(Dv)};
            false -> case is_list(Dv) of
                true -> {values, true, al_len(Dv)};
                false -> case is_map(Dv) of
                    true -> {values, true, al_len(Dv)};
                    false -> case (is_tuple(Dv) andalso element(1, Dv) =:= al_vec) of
                        true -> {values, true, f64_vec_len(Dv)};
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
                                                false -> case ((is_list(Dv) andalso Dv =/= []) andalso (not al_truthy(xaire_raw_p(Dv))) andalso (not al_truthy(xaire_special_val_p(Dv)))) of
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
                                false -> {values, nil, ['fact-fail', (Ctx ++ ": expected (range " ++ (al_str(Lo) ++ (" " ++ (al_str(Hi) ++ ("), got " ++ xaire_format_val(V))))))]}
                            end;
                            false -> case (Hd =:= "len-of") of
                                true -> Tname = al_nth(1, Fact),
                                Nv_2 = xaire_unwrap_strict_int(Dv),
                                Th = maps:is_key(Tname, Env),
                                case (not al_truthy(Th)) of
                                    true -> {values, nil, ['fact-fail', (Ctx ++ ": len-of target not in scope: " ++ Tname)]};
                                    false ->
                                        {values, Ok_2, Tlen} = xaire_val_len(maps:get(Tname, Env, nil), DeadGens),
                                        case (Ok_2 =:= nil orelse Ok_2 =:= []) of
                                            true -> {values, nil, Tlen};
                                            false -> case (is_number(Nv_2) andalso is_number(Tlen) andalso (Nv_2 == Tlen)) of
                                                true -> {values, true, nil};
                                                false -> {values, nil, ['fact-fail', (Ctx ++ ": expected (len-of " ++ (Tname ++ (")=" ++ (al_str(Tlen) ++ (", got " ++ xaire_format_val(V))))))]}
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
    Tc_8 = al_put(Tc_7, 496, 511),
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
        false -> xaire_write_bytes_le_loop(xaire_write_byte(Mem, (Addr + I), al_mod(U, 256)), Addr, al_div(U, 256), al_wrap((I + 1)), N)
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
                            true -> xaire_write_byte(Mem, Addr, case al_truthy(xaire_b1_true_p(V)) of
    true -> 1;
    false -> 0
end);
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
        false -> case ((Ty =:= "ptr") orelse (Ty =:= "i64") orelse (Ty =:= "i32") orelse (Ty =:= "i16") orelse (Ty =:= "i8")) of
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
    [true | V].

%% Wraps a parser failure diagnostic as (nil . message).
% -spec xaire_err(string()) -> xaae_parse_res().
xaire_err(Msg) ->
    [nil | Msg].

%% Tests whether a parser result pair represents an error.
% -spec xaire_err_p(xaae_parse_res()) -> boolean().
xaire_err_p(R) ->
    al_null(al_car(R)).

%% Tail-recursively maps a fallible parser function over a list, short-circuiting on the first error.
% -spec xaire_parse_map_loop(fun((A) -> xaae_parse_res()), list(A), xaae_any_list()) -> xaae_parse_res().
xaire_parse_map_loop(ParseFn, Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> xaire_ok(lists:reverse(Acc));
        false ->
            R = ParseFn(al_car(Xs)),
            case al_truthy(xaire_err_p(R)) of
                true -> R;
                false -> xaire_parse_map_loop(ParseFn, al_cdr(Xs), [al_cdr(R) | Acc])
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
    ((Ty =:= "val") orelse (Ty =:= "i64") orelse (Ty =:= "i32") orelse (Ty =:= "i16") orelse (Ty =:= "i8") orelse (Ty =:= "f64") orelse (Ty =:= "f32") orelse (Ty =:= "ptr") orelse (Ty =:= "b1")).

%% Recognizes valid SIMD vector lane element types (i64..i8, f64, f32).
% -spec xaire_vec_elem_p(any()) -> boolean().
xaire_vec_elem_p(Ty) ->
    ((Ty =:= "i64") orelse (Ty =:= "i32") orelse (Ty =:= "i16") orelse (Ty =:= "i8") orelse (Ty =:= "f64") orelse (Ty =:= "f32")).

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
            false -> case ((is_list(Form) andalso Form =/= []) andalso al_truthy(xaire_proper_list_p(Form)) andalso (xaire_list_len(Form) == 3)) of
                true -> Hd = xaire_ident_str(al_car(Form)),
                El = xaire_ident_str(al_nth(1, Form)),
                Lanes = al_nth(2, Form),
                case (((Hd =:= "v") orelse (Hd =:= "vec")) andalso is_list(El) andalso al_truthy(xaire_vec_elem_p(El)) andalso is_number(Lanes) andalso (Lanes >= 1) andalso (Lanes =< 65536)) of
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
    ((S =:= "fix") orelse (S =:= "nonzero") orelse (S =:= "immutable") orelse (S =:= "unique") orelse (S =:= "young") orelse (S =:= "noescape")).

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
        false -> case ((is_list(Form) andalso Form =/= []) andalso al_truthy(xaire_proper_list_p(Form)) andalso (xaire_list_len(Form) >= 2)) of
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
                            J = case ((al_wrap((E2 + 1)) < N) andalso ((al_at(S, al_wrap((E2 + 1))) =:= 45) orelse (al_at(S, al_wrap((E2 + 1))) =:= 43))) of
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
                                                true -> S_1 = xaire_ident_str(al_nth(1, Form)),
                                                case (S_1 =:= nil orelse S_1 =:= []) of
                                                    true -> xaire_err("invalid (sym ...)");
                                                    false -> xaire_ok(['imm-sym', S_1])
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
                                                                case (is_list(K) andalso ((not al_null(xaire_kind_info(K))) orelse (K =:= "fix") orelse (K =:= "number") orelse (K =:= "list"))) of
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

%% Parses a general AIR instruction operand, recognizing `(blk ...)` references in addition to simple operands.
% -spec xaire_parse_operand(any()) -> xaae_parse_res().
xaire_parse_operand(Form) ->
    case ((is_list(Form) andalso Form =/= []) andalso al_truthy(xaire_proper_list_p(Form)) andalso (xaire_list_len(Form) >= 2) andalso (xaire_ident_str(al_car(Form)) =:= "blk")) of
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
    ((Op =:= "l.load") orelse (Op =:= "l.load.imm") orelse (Op =:= "l.load.vol") orelse (Op =:= "l.store") orelse (Op =:= "l.loadx") orelse (Op =:= "l.storex") orelse (Op =:= "l.load.acq") orelse (Op =:= "l.load.sc") orelse (Op =:= "l.store.rel") orelse (Op =:= "l.store.sc") orelse (Op =:= "l.cas") orelse (Op =:= "l.xchg") orelse (Op =:= "l.xadd") orelse (Op =:= "v.load") orelse (Op =:= "v.store")).

%% Identifies call, closure, CPU, syscall, symbol-address, and trap ops whose first operand is a bare symbol name.
% -spec xaire_op_takes_sym0_p(string()) -> boolean().
xaire_op_takes_sym0_p(Op) ->
    ((Op =:= "call") orelse (Op =:= "call.u") orelse (Op =:= "call.rt") orelse (Op =:= "tailcall") orelse (Op =:= "tailcall.u") orelse (Op =:= "tailcall.rt") orelse (Op =:= "h.clo.new") orelse (Op =:= "l.cpu.has") orelse (Op =:= "l.sys") orelse (Op =:= "l.sym.addr") orelse (Op =:= "trap")).

%% Tests whether a raw S-expression form is an explicit `(type ...)` wrapper or valid bare AIR type.
% -spec xaire_type_form_p(any()) -> boolean().
xaire_type_form_p(X) ->
    case case (is_list(X) andalso X =/= []) of true -> case al_truthy(xaire_proper_list_p(X)) of true -> (xaire_ident_str(al_car(X)) =:= "type"); false -> nil end; false -> nil end of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> (not al_truthy(xaire_err_p(xaire_parse_type(X)))) end.

%% Parses a leading type operand (explicit `(type T)` or bare `T`) into an `imm-type` node.
% -spec xaire_parse_type_arg0(any()) -> xaae_parse_res().
xaire_parse_type_arg0(A0) ->
    case ((is_list(A0) andalso A0 =/= []) andalso al_truthy(xaire_proper_list_p(A0)) andalso (xaire_ident_str(al_car(A0)) =:= "type")) of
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

%% Parses the kind operand of `h.is` / `h.check` (bare kind or `(kind K)`), including `fix`, `number`, and `list`.
% -spec xaire_parse_kind_arg0(any()) -> xaae_parse_res().
xaire_parse_kind_arg0(A0) ->
    case ((is_list(A0) andalso A0 =/= []) andalso al_truthy(xaire_proper_list_p(A0)) andalso (xaire_ident_str(al_car(A0)) =:= "kind")) of
        true -> xaire_parse_simple_op(A0);
        false ->
            K = xaire_ident_str(A0),
            case (is_list(K) andalso ((not al_null(xaire_kind_info(K))) orelse (K =:= "fix") orelse (K =:= "number") orelse (K =:= "list"))) of
                true -> xaire_ok(['imm-kind', K]);
                false -> xaire_err("unknown kind")
            end
    end.

%% Parses the fact operand of `h.refine` (bare fact or `(fact F)`) into an `imm-fact` node.
% -spec xaire_parse_fact_arg(any()) -> xaae_parse_res().
xaire_parse_fact_arg(A1) ->
    case ((is_list(A1) andalso A1 =/= []) andalso al_truthy(xaire_proper_list_p(A1)) andalso (xaire_ident_str(al_car(A1)) =:= "fact")) of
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
                        false -> case ((is_list(K) andalso K =/= []) andalso al_truthy(xaire_proper_list_p(K)) andalso (xaire_list_len(K) == 2)) of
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
    case (is_list(K) andalso K =/= []) of true -> case al_truthy(xaire_proper_list_p(K)) of true -> case (xaire_list_len(K) == 2) of true -> begin
        Hd = xaire_ident_str(al_car(K)),
        ((Hd =:= "i") orelse (Hd =:= "sym") orelse (Hd =:= "str"))
    end; false -> nil end; false -> nil end; false -> nil end.

%% Expands a multi-key arm `((k1 k2 ...) target)` into individual `sw-arm` nodes targeting the same block.
% -spec xaire_parse_sw_key_group(xaae_any_list(), any(), xaae_any_list()) -> xaae_parse_res().
xaire_parse_sw_key_group(Ks, Bref, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> xaire_ok(lists:reverse(Acc));
        false ->
            Kr = xaire_parse_sw_key(al_car(Ks)),
            case al_truthy(xaire_err_p(Kr)) of
                true -> Kr;
                false -> xaire_parse_sw_key_group(al_cdr(Ks), Bref, [['sw-arm', al_cdr(Kr), Bref] | Acc])
            end
    end.

%% Parses a single `(key-or-keys target)` arm of a `switch` or `h.case` dispatch.
% -spec xaire_parse_sw_arm(any()) -> xaae_parse_res().
xaire_parse_sw_arm(Arm) ->
    case (not ((is_list(Arm) andalso Arm =/= []) andalso al_truthy(xaire_proper_list_p(Arm)) andalso (xaire_list_len(Arm) == 2))) of
        true -> xaire_err("malformed switch arm");
        false ->
            Kform = al_car(Arm),
            Br = xaire_parse_blk_ref(al_nth(1, Arm)),
            case al_truthy(xaire_err_p(Br)) of
                true -> Br;
                false -> case ((is_list(Kform) andalso Kform =/= []) andalso al_truthy(xaire_proper_list_p(Kform)) andalso (not al_truthy(xaire_sw_key_tag_list_p(Kform)))) of
                    true -> xaire_parse_sw_key_group(Kform, al_cdr(Br), nil);
                    false -> Kr = xaire_parse_sw_key(Kform),
                    case al_truthy(xaire_err_p(Kr)) of
                        true -> Kr;
                        false -> xaire_ok([['sw-arm', al_cdr(Kr), al_cdr(Br)]])
                    end
                end
            end
    end.

%% Parses a list of switch arms and flattens multi-key arms into a linear `sw-arm` sequence.
% -spec xaire_parse_sw_arms(xaae_any_list(), xaae_any_list()) -> xaae_parse_res().
xaire_parse_sw_arms(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> xaire_ok(Acc);
        false ->
            Ar = xaire_parse_sw_arm(al_car(Xs)),
            case al_truthy(xaire_err_p(Ar)) of
                true -> Ar;
                false -> xaire_parse_sw_arms(al_cdr(Xs), xaire_append(Acc, al_cdr(Ar)))
            end
    end.

%% Checks whether every element of a list has the 2-element shape of a switch arm.
% -spec xaire_all_sw_arms_p(xaae_any_list()) -> boolean().
xaire_all_sw_arms_p(Xs) ->
    xaire_list_every(fun(X) -> case (is_list(X) andalso X =/= []) of true -> case al_truthy(xaire_proper_list_p(X)) of true -> (xaire_list_len(X) == 2); false -> nil end; false -> nil end end, Xs).

%% Detects grouped `((k1 b1) (k2 b2) ...)` switch-arm syntax without misclassifying a tagged `(i|sym|str ...)` operand.
% -spec xaire_grouped_sw_arms_p(any()) -> boolean().
xaire_grouped_sw_arms_p(R1) ->
    case (R1 =:= nil orelse R1 =:= []) of
        true -> true;
        false -> case ((is_list(R1) andalso R1 =/= []) andalso al_truthy(xaire_proper_list_p(R1)) andalso al_truthy(xaire_all_sw_arms_p(R1))) of
            true -> A0 = al_car(R1),
            Hd = xaire_ident_str(al_car(A0)),
            (((not (Hd =:= "i")) andalso (not (Hd =:= "sym")) andalso (not (Hd =:= "str"))) orelse al_pairp(al_nth(1, A0)));
            false -> nil
        end
    end.

%% Recognizes a `(default target)` clause in `switch` and `h.case`.
% -spec xaire_default_clause_p(any()) -> boolean().
xaire_default_clause_p(X) ->
    case (is_list(X) andalso X =/= []) of true -> case al_truthy(xaire_proper_list_p(X)) of true -> ((xaire_list_len(X) == 2) andalso (xaire_ident_str(al_car(X)) =:= "default")); false -> nil end; false -> nil end.

%% Recognizes head tags of structured operands (i, f, sym, str, data, type, kind, fact, blk) to disambiguate flat `h.case` arms.
% -spec xaire_op_tag_hd_p(any()) -> boolean().
xaire_op_tag_hd_p(Hd) ->
    ((Hd =:= "i") orelse (Hd =:= "f") orelse (Hd =:= "sym") orelse (Hd =:= "str") orelse (Hd =:= "data") orelse (Hd =:= "type") orelse (Hd =:= "kind") orelse (Hd =:= "fact") orelse (Hd =:= "blk")).

%% Parses ungrouped `h.case` tail entries supporting `(default ...)`, `(key target)` arms, and bare trailing default targets.
% -spec xaire_parse_hcase_flat(xaae_any_list(), xaae_any_list()) -> xaae_parse_res().
xaire_parse_hcase_flat(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> xaire_ok(Acc);
        false ->
            X = al_car(Xs),
            Rem = al_cdr(Xs),
            case ((is_list(X) andalso X =/= []) andalso al_truthy(xaire_proper_list_p(X)) andalso (xaire_list_len(X) == 2)) of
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
            case (al_truthy(xaire_grouped_sw_arms_p(R1)) andalso ((Tail =:= nil orelse Tail =:= []) orelse al_truthy(xaire_default_clause_p(al_car(Tail))))) of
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
                                    false -> xaire_ok(xaire_append(al_cdr(Ar), [al_cdr(Dr) | al_cdr(Rr)]))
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
                false -> xaire_ok([al_cdr(R0) | al_cdr(Rr)])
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
                false -> xaire_ok([al_cdr(R0) | al_cdr(Rr)])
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
                    true -> case ((((Op =:= "l.tc.load") andalso (N >= 2)) orelse ((Op =:= "l.tc.store") andalso (N >= 3))) andalso al_truthy(xaire_type_form_p(A0))) of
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
                                        false -> xaire_ok([al_cdr(R0) | [al_cdr(R1) | al_cdr(Rr)]])
                                    end
                                end
                            end;
                        false -> xaire_parse_sym0_rest(A0, Rest)
                    end;
                    false -> case ((Op =:= "l.store.wb") andalso (N == 4) andalso al_truthy(xaire_type_form_p(A0))) of
                        true -> xaire_parse_typed0_rest(A0, Rest);
                        false -> case (((Op =:= "l.zext") orelse (Op =:= "l.sext") orelse (Op =:= "l.trunc") orelse (Op =:= "l.bitcast") orelse (Op =:= "v.broadcast") orelse (Op =:= "v.movemask") orelse (Op =:= "v.widen")) andalso (N == 2) andalso al_truthy(xaire_type_form_p(A0))) of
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
                                                false -> xaire_ok([al_cdr(R0_1) | al_cdr(Rr_1)])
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
                                                true -> Br1 = case ((is_list(A0) andalso A0 =/= []) andalso al_truthy(xaire_proper_list_p(A0)) andalso (xaire_ident_str(al_car(A0)) =:= "blk")) of
                                                    true -> xaire_parse_blk_ref(al_cdr(A0));
                                                    false -> xaire_parse_blk_ref(A0)
                                                end,
                                                case al_truthy(xaire_err_p(Br1)) of
                                                    true -> Br1;
                                                    false -> xaire_ok([al_cdr(Br1)])
                                                end;
                                                false -> case ((Op =:= "l.fcmp") andalso (N == 3) andalso (is_atom(A0) orelse is_list(A0) orelse ((is_list(A0) andalso A0 =/= []) andalso al_truthy(xaire_proper_list_p(A0)) andalso (xaire_ident_str(al_car(A0)) =:= "sym")))) of
                                                    true -> xaire_parse_sym0_rest(A0, Rest);
                                                    false -> case ((Op =:= "v.reduce") andalso ((N == 2) orelse (N == 3)) andalso (is_atom(A0) orelse is_list(A0) orelse ((is_list(A0) andalso A0 =/= []) andalso al_truthy(xaire_proper_list_p(A0)) andalso (xaire_ident_str(al_car(A0)) =:= "sym")))) of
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
                                                                            false -> xaire_ok([['imm-kind', K0] | al_cdr(Rr_2)])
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
                                                                            false -> xaire_ok([al_cdr(R0_3) | al_cdr(Rr_3)])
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
            ((Hd =:= "facts") orelse (Hd =:= "src") orelse (Hd =:= "ord") orelse (Hd =:= "reuse") orelse (Hd =:= "cap") orelse (Hd =:= "eff") orelse (Hd =:= "attr"));
        false -> nil
    end.

%% Peels recognized trailing metadata clauses off a reversed argument list, preserving operand order.
% -spec xaire_split_tail_clauses(xaae_any_list(), xaae_any_list()) -> {xaae_any_list(), xaae_any_list()}.
xaire_split_tail_clauses(RevXs, Clauses) ->
    case ((is_list(RevXs) andalso RevXs =/= []) andalso al_truthy(xaire_clause_head_p(al_car(RevXs)))) of
        true -> xaire_split_tail_clauses(al_cdr(RevXs), [al_car(RevXs) | Clauses]);
        false -> [lists:reverse(RevXs) | Clauses]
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
                                true -> xaire_parse_clauses(al_cdr(Xs), Facts, Src, [["ord", xaire_ident_str(al_nth(1, Cl))] | Attrs]);
                                false -> case (Hd =:= "reuse") of
                                    true -> Rv = case (xaire_list_len(Cl) == 2) of
                                        true -> al_nth(1, Cl);
                                        false -> true
                                    end,
                                    xaire_parse_clauses(al_cdr(Xs), Facts, Src, [["reuse", (not (Rv =:= nil orelse Rv =:= []))] | Attrs]);
                                    false -> case (Hd =:= "attr") of
                                        true -> xaire_parse_clauses(al_cdr(Xs), Facts, Src, [[xaire_ident_str(al_nth(1, Cl)), al_nth(2, Cl)] | Attrs]);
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
        false -> case ((is_list(Spec) andalso Spec =/= []) andalso al_truthy(xaire_proper_list_p(Spec)) andalso (xaire_list_len(Spec) == 2)) of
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
    case (is_list(DstForm) andalso DstForm =/= []) of true -> case al_truthy(xaire_proper_list_p(DstForm)) of true -> ((xaire_list_len(DstForm) == 2) andalso (not al_null(xaire_val_ident_str(al_car(DstForm)))) andalso (not al_truthy(xaire_err_p(xaire_parse_type(al_nth(1, DstForm)))))); false -> nil end; false -> nil end.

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
                                            xaire_ok([inst, al_cdr(Dr), Op, al_cdr(Ar), al_nth(0, Ci), al_nth(1, Ci), al_nth(2, Ci)])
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
                            xaire_ok([inst, nil, Hd, al_cdr(Ar_1), al_nth(0, Ci_1), al_nth(1, Ci_1), al_nth(2, Ci_1)])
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
            false -> xaire_split_switch_flat(al_cdr(Xs), [al_car(Xs) | Acc])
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
                                            false -> xaire_ok([term, Op, [al_cdr(Cnd), al_cdr(B1), al_cdr(B2)]])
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
                                Ra = [al_car(Raw_1) | al_car(Split)],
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
                                        false -> xaire_ok([term, Op, [al_cdr(Br1)], al_nth(2, al_cdr(Cr_1))])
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
                                            case (al_truthy(xaire_grouped_sw_arms_p(R1)) andalso (xaire_list_len(Rest) >= 2) andalso al_truthy(xaire_default_clause_p(al_nth(1, Rest)))) of
                                                true ->
                                                    Ar_1 = xaire_parse_sw_arms(R1, nil),
                                                    Dr = xaire_parse_blk_ref(al_nth(1, al_nth(1, Rest))),
                                                    case al_truthy(xaire_err_p(Ar_1)) of
                                                        true -> Ar_1;
                                                        false -> case al_truthy(xaire_err_p(Dr)) of
                                                            true -> Dr;
                                                            false -> xaire_ok([term, Op, [al_cdr(Vr) | xaire_append(al_cdr(Ar_1), [al_cdr(Dr)])]])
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
                                                                    false -> xaire_ok([term, Op, [al_cdr(Vr) | xaire_append(al_cdr(Ar_2), [al_cdr(Dr_1)])]])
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
                                    false -> xaire_ok([term, Op, al_cdr(Ar_3), al_nth(2, al_cdr(Cr_2))])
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
                false -> xaire_ok([lists:reverse(Acc) | al_cdr(Tr)])
            end;
            false -> Ir = xaire_parse_inst(al_car(Xs)),
            case al_truthy(xaire_err_p(Ir)) of
                true -> Ir;
                false -> xaire_parse_blk_body(al_cdr(Xs), [al_cdr(Ir) | Acc])
            end
        end
    end.

%% Parses `(block name (params...) [(attrs ...)] insts... term)` into a `blk` record with a vector of instructions.
% -spec xaire_parse_block(any()) -> xaae_parse_res().
xaire_parse_block(Form) ->
    case (not ((is_list(Form) andalso Form =/= []) andalso al_truthy(xaire_proper_list_p(Form)) andalso (xaire_list_len(Form) >= 4))) of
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
                                HasAttrs = case (is_list(Rest) andalso Rest =/= []) of true -> case al_pairp(al_car(Rest)) of true -> case al_truthy(xaire_proper_list_p(al_car(Rest))) of true -> (xaire_ident_str(al_car(al_car(Rest))) =:= "attrs"); false -> nil end; false -> nil end; false -> nil end,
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
            xaire_reg_insts_types(Insts, al_wrap((I + 1)), N, xaire_reg_dsts_types(al_nth(1, Ins), al_nth(2, Ins), al_nth(3, Ins), Valtypes))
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
    case (not ((is_list(Form) andalso Form =/= []) andalso al_truthy(xaire_proper_list_p(Form)) andalso (xaire_list_len(Form) >= 4))) of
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
                                        HasAttrs = case (is_list(Body0) andalso Body0 =/= []) of true -> case al_pairp(al_car(Body0)) of true -> case al_truthy(xaire_proper_list_p(al_car(Body0))) of true -> (xaire_ident_str(al_car(al_car(Body0))) =:= "attrs"); false -> nil end; false -> nil end; false -> nil end,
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
                                                        xaire_ok([fn, Fname, al_cdr(Pr), al_cdr(Rr), al_nth(0, Bi), al_nth(1, Bi), al_nth(2, Bi), case al_truthy(HasAttrs) of
    true -> al_cdr(al_car(Body0));
    false -> nil
end])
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
                true -> xaire_byte_vec_to_list(V, al_wrap((I + 1)), N, [B | Acc]);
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
        false -> xaire_byte_list_to_str_loop(al_cdr(Bs), [bytes_byte(al_car(Bs)) | Acc])
    end.

%% Encodes a host string as a NUL-terminated list of byte integers for `raw` data materialization.
% -spec xaire_str_to_cbytes_loop(string(), integer(), integer(), xaae_int_list()) -> xaae_int_list().
xaire_str_to_cbytes_loop(S, I, N, Acc) ->
    case (I >= N) of
        true -> lists:reverse([0 | Acc]);
        false -> xaire_str_to_cbytes_loop(S, al_wrap((I + 1)), N, [al_at(S, I) | Acc])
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
                                        xaire_parse_mod_items(al_cdr(Items), DataMap, al_put(FnMap, al_nth(1, Fn), Fn), [al_nth(1, Fn) | FnOrder])
                                end;
                                false -> xaire_err(("unknown module item " ++ case is_list(Hd) of
    true -> Hd;
    false -> ""
end))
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
                            case (not ((is_list(M) andalso M =/= []) andalso al_truthy(xaire_proper_list_p(M)) andalso (xaire_list_len(M) >= 2) andalso (xaire_ident_str(al_car(M)) =:= "air-module"))) of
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
% -spec xaire_st_fn(xaae_any_list()) -> xaae_any_list().
xaire_st_fn(St) ->
    al_nth(0, St).

%% Reads slot 1 of engine state: the currently executing basic block record.
% -spec xaire_st_blk(xaae_any_list()) -> xaae_any_list().
xaire_st_blk(St) ->
    al_nth(1, St).

%% Reads slot 2 of engine state: the instruction index within the current block.
% -spec xaire_st_pc(xaae_any_list()) -> integer().
xaire_st_pc(St) ->
    al_nth(2, St).

%% Reads slot 3 of engine state: the SSA variable environment map (plus symbol-keyed MV result-count tables).
% -spec xaire_st_env(xaae_any_list()) -> xaae_env_map().
xaire_st_env(St) ->
    al_nth(3, St).

%% Reads slot 4 of engine state: the explicit call-return frame stack.
% -spec xaire_st_cstk(xaae_any_list()) -> xaae_any_list().
xaire_st_cstk(St) ->
    al_nth(4, St).

%% Reads slot 5 of engine state: the dynamic `h.catch.enter` handler stack.
% -spec xaire_st_kstk(xaae_any_list()) -> xaae_any_list().
xaire_st_kstk(St) ->
    al_nth(5, St).

%% Reads slot 6 of engine state: the active arena stack of `(gen-id . owner-fid)` pairs.
% -spec xaire_st_astk(xaae_any_list()) -> xaae_arena_stack().
xaire_st_astk(St) ->
    al_nth(6, St).

%% Reads slot 7 of engine state: the next monotonic arena generation counter.
% -spec xaire_st_ngen(xaae_any_list()) -> integer().
xaire_st_ngen(St) ->
    al_nth(7, St).

%% Reads slot 8 of engine state: the map of exited/dead arena generations for UAF detection.
% -spec xaire_st_dgen(xaae_any_list()) -> xaae_gen_set().
xaire_st_dgen(St) ->
    al_nth(8, St).

%% Reads slot 9 of engine state: the map from 8-byte aligned heap addresses to owning arena generations.
% -spec xaire_st_agen(xaae_any_list()) -> xaae_int_map().
xaire_st_agen(St) ->
    al_nth(9, St).

%% Reads slot 10 of engine state: the virtual memory map of 8-byte aligned addresses to words.
% -spec xaire_st_mem(xaae_any_list()) -> xaae_mem_map().
xaire_st_mem(St) ->
    al_nth(10, St).

%% Reads slot 11 of engine state: the virtual heap bump pointer.
% -spec xaire_st_hp(xaae_any_list()) -> any().
xaire_st_hp(St) ->
    al_nth(11, St).

%% Reads slot 12 of engine state: the simulated Thread Context slot map.
% -spec xaire_st_tc(xaae_any_list()) -> xaae_mem_map().
xaire_st_tc(St) ->
    al_nth(12, St).

%% Reads slot 13 of engine state: remaining execution fuel before trapping with `fuel`.
% -spec xaire_st_fuel(xaae_any_list()) -> any().
xaire_st_fuel(St) ->
    al_nth(13, St).

%% Reads slot 14 of engine state: the monotonic cycle counter returned by `l.cycles`.
% -spec xaire_st_cyc(xaae_any_list()) -> any().
xaire_st_cyc(St) ->
    al_nth(14, St).

%% Reads slot 15 of engine state: the module `(data ...)` label-to-value map.
% -spec xaire_st_data(xaae_any_list()) -> xaae_str_map().
xaire_st_data(St) ->
    al_nth(15, St).

%% Reads slot 16 of engine state: the module function-name-to-record map.
% -spec xaire_st_fmap(xaae_any_list()) -> xaae_str_map().
xaire_st_fmap(St) ->
    al_nth(16, St).

%% Reads slot 17 of engine state: the `--check-facts` dynamic verification toggle.
% -spec xaire_st_chkf(xaae_any_list()) -> boolean().
xaire_st_chkf(St) ->
    al_nth(17, St).

%% Reads slot 18 of engine state: the next monotonic call frame id counter.
% -spec xaire_st_nfid(xaae_any_list()) -> integer().
xaire_st_nfid(St) ->
    al_nth(18, St).

%% Reads slot 19 of engine state: the current call frame id used to scope catch/arena frames and O(1) TCO.
% -spec xaire_st_cfid(xaae_any_list()) -> integer().
xaire_st_cfid(St) ->
    al_nth(19, St).

%% Reads slot 20 of engine state: the map from heap allocation base addresses to byte sizes for evacuation.
% -spec xaire_st_asize(xaae_any_list()) -> xaae_int_map().
xaire_st_asize(St) ->
    al_nth(20, St).

%% Reads slot 21 of engine state: the active closure value exposed by `l.clo.self`.
% -spec xaire_st_cur_clo(xaae_any_list()) -> any().
xaire_st_cur_clo(St) ->
    al_nth(21, St).

%% Advances engine state to the next block/PC/environment while decrementing fuel and incrementing cycles by 1.
% -spec xaire_st_with_pc(xaae_any_list(), xaae_any_list(), xaae_any_list(), integer(), xaae_env_map()) -> xaae_any_list().
xaire_st_with_pc(St, Fn, Blk, Pc, Env) ->
    [Fn, Blk, Pc, Env, al_nth(4, St), al_nth(5, St), al_nth(6, St), al_nth(7, St), al_nth(8, St), al_nth(9, St), al_nth(10, St), al_nth(11, St), al_nth(12, St), (al_nth(13, St) - 1), (al_nth(14, St) + 1), al_nth(15, St), al_nth(16, St), al_nth(17, St), al_nth(18, St), al_nth(19, St), al_nth(20, St), al_nth(21, St)].

%% Updates engine state after a memory, heap, or TC mutation while charging the operation's fuel cost.
% -spec xaire_st_with_mem(xaae_any_list(), integer(), xaae_env_map(), xaae_int_map(), xaae_mem_map(), any(), xaae_mem_map(), any(), xaae_int_map()) -> xaae_any_list().
xaire_st_with_mem(St, Pc, Env, Agen, Mem, Hp, Tc, FuelCost, Asize) ->
    [al_nth(0, St), al_nth(1, St), Pc, Env, al_nth(4, St), al_nth(5, St), al_nth(6, St), al_nth(7, St), al_nth(8, St), Agen, Mem, Hp, Tc, (al_nth(13, St) - FuelCost), (al_nth(14, St) + FuelCost), al_nth(15, St), al_nth(16, St), al_nth(17, St), al_nth(18, St), al_nth(19, St), Asize, al_nth(21, St)].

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

%% Evaluates a single parsed AIR operand (SSA var, immediate, or data label) in the current environment.
% -spec xaire_eval_op(xaae_any_list(), xaae_env_map(), xaae_str_map(), xaae_str_map()) -> any().
xaire_eval_op(Op, Env, ModData, Valtypes) ->
    Tag = al_car(Op),
    case (Tag =:= var) of
        true -> Nm = al_nth(1, Op),
        case maps:is_key(Nm, Env) of
            true -> {values, true, maps:get(Nm, Env, nil)};
            false -> {values, nil, [trap, "user", ("undefined SSA variable: " ++ Nm)]}
        end;
        false -> case (Tag =:= 'imm-i') of
            true -> {values, true, xaire_mk_i64(al_nth(1, Op))};
            false -> case (Tag =:= 'imm-f') of
                true -> {values, true, xaire_mk_f64(al_nth(1, Op))};
                false -> case (Tag =:= 'imm-nil') of
                    true -> {values, true, nil};
                    false -> case (Tag =:= 'imm-t') of
                        true -> {values, true, true};
                        false -> case (Tag =:= 'imm-sym') of
                            true -> {values, true, al_sym(al_nth(1, Op))};
                            false -> case (Tag =:= 'imm-str') of
                                true -> {values, true, al_nth(1, Op)};
                                false -> case (Tag =:= 'imm-quote') of
                                    true -> {values, true, al_nth(1, Op)};
                                    false -> case (Tag =:= 'imm-data') of
                                        true -> Lbl = al_nth(1, Op),
                                        case maps:is_key(Lbl, ModData) of
                                            true -> {values, true, maps:get(Lbl, ModData, nil)};
                                            false -> {values, nil, [trap, "user", ("unknown data label: " ++ Lbl)]}
                                        end;
                                        false -> {values, nil, [trap, "user", ("cannot evaluate operand " ++ format_sexp(Op))]}
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Evaluates a list of AIR operands left-to-right, short-circuiting on the first trap.
% -spec xaire_eval_ops_loop(xaae_any_list(), xaae_env_map(), xaae_str_map(), xaae_str_map(), xaae_any_list()) -> any().
xaire_eval_ops_loop(Ops, Env, ModData, Valtypes, Acc) ->
    case (Ops =:= nil orelse Ops =:= []) of
        true -> {values, true, lists:reverse(Acc)};
        false ->
            {values, Ok, V} = xaire_eval_op(al_car(Ops), Env, ModData, Valtypes),
            case (Ok =:= nil orelse Ok =:= []) of
                true -> {values, nil, V};
                false -> xaire_eval_ops_loop(al_cdr(Ops), Env, ModData, Valtypes, [V | Acc])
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
% -spec xaire_bind_params_env(xaae_any_list(), xaae_any_list(), xaae_env_map(), string()) -> any().
xaire_bind_params_env(Params, Vals, Env, Ctx) ->
    case ((Params =:= nil orelse Params =:= []) andalso (Vals =:= nil orelse Vals =:= [])) of
        true -> {values, true, Env};
        false -> case ((Params =:= nil orelse Params =:= []) orelse (Vals =:= nil orelse Vals =:= [])) of
            true -> {values, nil, [trap, "arity", (Ctx ++ ": parameter arity mismatch")]};
            false -> xaire_bind_params_env(al_cdr(Params), al_cdr(Vals), al_put(Env, al_nth(0, al_car(Params)), al_car(Vals)), Ctx)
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
% -spec xaire_bind_dsts_loop(xaae_any_list(), xaae_any_list(), xaae_env_map(), xaae_any_list(), boolean(), xaae_gen_set(), xaae_mem_map(), string()) -> any().
xaire_bind_dsts_loop(Dsts, Vals, Env, Facts, ChkFacts, DeadGens, Mem, Ctx) ->
    case (Dsts =:= nil orelse Dsts =:= []) of
        true -> {values, true, Env};
        false -> case (Vals =:= nil orelse Vals =:= []) of
            true -> {values, nil, [trap, "arity", (Ctx ++ ": missing return value")]};
            false -> D = al_car(Dsts),
            Nm = al_nth(0, D),
            V = al_car(Vals),
            Env1 = al_put(Env, Nm, V),
            case (al_truthy(ChkFacts) andalso (not (Facts =:= nil orelse Facts =:= []))) of
                true ->
                    {values, Ok, Err} = xaire_check_facts_list(V, Facts, Env1, DeadGens, Mem, (Ctx ++ " dst " ++ Nm)),
                    case (Ok =:= nil orelse Ok =:= []) of
                        true -> {values, nil, Err};
                        false -> xaire_bind_dsts_loop(al_cdr(Dsts), al_cdr(Vals), Env1, nil, ChkFacts, DeadGens, Mem, Ctx)
                    end;
                false -> xaire_bind_dsts_loop(al_cdr(Dsts), al_cdr(Vals), Env1, nil, ChkFacts, DeadGens, Mem, Ctx)
            end
        end
    end.

%% Evaluates edge arguments, binds target block parameters (with parallel swap semantics), and transfers control.
% -spec xaire_jump_to_blk(xaae_any_list(), xaae_any_list(), string(), xaae_any_list()) -> any().
xaire_jump_to_blk(St, Fn, Bname, EdgeArgOps) ->
    BlkMap = al_nth(4, Fn),
    Tblk = maps:get(Bname, BlkMap, nil),
    case (Tblk =:= nil orelse Tblk =:= []) of
        true -> {values, nil, [trap, "user", ("unknown block: " ++ Bname)]};
        false ->
            Env = xaire_st_env(St),
            Vt = al_nth(6, Fn),
            Mdata = xaire_st_data(St),
            {values, Ok, Eargs} = xaire_eval_ops_loop(EdgeArgOps, Env, Mdata, Vt, nil),
            case (Ok =:= nil orelse Ok =:= []) of
                true -> {values, nil, Eargs};
                false ->
                    {values, Ok2, Nenv} = xaire_bind_params_loop(al_nth(2, Tblk), Eargs, Env, xaire_st_chkf(St), xaire_st_dgen(St), xaire_st_mem(St), (al_nth(1, Fn) ++ ":" ++ Bname)),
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
        true -> [Astk | Dgen];
        false -> xaire_unwind_arenas_to(al_cdr(Astk), TargetDepth, al_put(Dgen, al_car(al_car(Astk)), true))
    end.

%% Tail-recursive 56-bit polynomial hash loop used to synthesize non-aliasing pseudo-addresses.
% -spec xaire_str_hash56_loop(string(), integer(), integer(), integer()) -> integer().
xaire_str_hash56_loop(S, I, N, H) ->
    case (I >= N) of
        true -> (1 + al_mod(H, 72057594037927935));
        false -> xaire_str_hash56_loop(S, al_wrap((I + 1)), N, al_mod(((H * 131) + (al_at(S, I) + 1)), 72057594037927936))
    end.

%% Computes a deterministic nonzero 56-bit hash for `l.val.bits` and `l.sym.addr` synthetic pointers.
% -spec xaire_str_hash56(string()) -> integer().
xaire_str_hash56(S) ->
    xaire_str_hash56_loop(S, 0, al_len(S), 2166136261).

%% Implements runtime numeric binary routines (`rt_add2`, `rt_b_add`, etc.) with BigInt arena wrapping and div0 traps.
% -spec xaire_rt_num_binop(string(), xaae_any_list(), xaae_gen_set(), xaae_arena_stack()) -> any().
xaire_rt_num_binop(Rname, Vals, Dgen, Astk) ->
    case (not (xaire_list_len(Vals) == 2)) of
        true -> {values, nil, [trap, "arity", (Rname ++ " expects 2 args")]};
        false ->
            {values, Ok1, A} = xaire_deref(al_nth(0, Vals), Dgen),
            case (Ok1 =:= nil orelse Ok1 =:= []) of
                true -> {values, nil, A};
                false ->
                    {values, Ok2, B} = xaire_deref(al_nth(1, Vals), Dgen),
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
                                {values, true, [case al_truthy(xaire_fixnum_p(R)) of
    true -> R;
    false -> xaire_wrap_arena(R, Astk)
end]}
                            end;
                            false -> case (is_float(A) andalso is_float(B) andalso (not (Rname =:= "rt_mod2"))) of
                                true -> R_1 = case ((Rname =:= "rt_add2") orelse (Rname =:= "rt_b_add")) of
                                    true -> (A + B);
                                    false -> case ((Rname =:= "rt_sub2") orelse (Rname =:= "rt_b_sub")) of
                                        true -> (A - B);
                                        false -> case ((Rname =:= "rt_mul2") orelse (Rname =:= "rt_b_mul")) of
                                            true -> (A * B);
                                            false -> (A / B)
                                        end
                                    end
                                end,
                                {values, true, [xaire_wrap_arena(R_1, Astk)]};
                                false -> {values, nil, [trap, "type", (Rname ++ " expects matching numbers")]}
                            end
                        end
                    end
            end
    end.

%% Implements runtime numeric comparisons (`rt_b_lt`..`rt_b_num_eq`) over matching integers or f64s.
% -spec xaire_rt_num_cmp(string(), xaae_any_list(), xaae_gen_set()) -> any().
xaire_rt_num_cmp(Rname, Vals, Dgen) ->
    case (not (xaire_list_len(Vals) == 2)) of
        true -> {values, nil, [trap, "arity", (Rname ++ " expects 2 args")]};
        false ->
            {values, Ok1, A} = xaire_deref(al_nth(0, Vals), Dgen),
            case (Ok1 =:= nil orelse Ok1 =:= []) of
                true -> {values, nil, A};
                false ->
                    {values, Ok2, B} = xaire_deref(al_nth(1, Vals), Dgen),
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
                            {values, true, [case al_truthy(Res) of
    true -> true;
    false -> nil
end]};
                            false -> case (is_float(A) andalso is_float(B)) of
                                true -> Res_1 = case (Rname =:= "rt_b_lt") of
                                    true -> (A < B);
                                    false -> case (Rname =:= "rt_b_le") of
                                        true -> ((A < B) orelse (A == B));
                                        false -> case (Rname =:= "rt_b_gt") of
                                            true -> (A > B);
                                            false -> case (Rname =:= "rt_b_ge") of
                                                true -> ((A > B) orelse (A == B));
                                                false -> (A == B)
                                            end
                                        end
                                    end
                                end,
                                {values, true, [case al_truthy(Res_1) of
    true -> true;
    false -> nil
end]};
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
                        false -> case ((not al_truthy(xaire_fixnum_p(Di))) orelse (not al_truthy(xaire_fixnum_p(Dj))) orelse (Di < 0) orelse (Di > Dj) orelse (Dj > Slen)) of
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
        false -> xaire_href_vec_to_list(Mem, Addr, al_wrap((I + 1)), N, [xaire_mem_load(Mem, ((Addr + 16) + (I * 8)), "val") | Acc])
    end.

%% Unboxes an f64 from a host float, integer, or tag-5 kind-216 heap f64 href for `rt_f64_unbox` and `rt_b_f64_*`.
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
                    false -> {values, nil, [trap, "type", "expected f64 or number"]}
                end
            end
        end
    end.

%% Runtime routine fallback for call.rt / tailcall.rt
% -spec xaire_call_rt(string(), xaae_any_list(), xaae_any_list()) -> any().
xaire_call_rt(Rname, Vals, St) ->
    Astk = xaire_st_astk(St),
    Dgen = xaire_st_dgen(St),
    Agen = xaire_st_agen(St),
    Mem = xaire_st_mem(St),
    case ((Rname =:= "rt_cons_slow") orelse (Rname =:= "rt_b_cons")) of
        true -> case (xaire_list_len(Vals) == 2) of
            true -> {values, true, [xaire_wrap_arena([al_nth(0, Vals) | al_nth(1, Vals)], Astk)]};
            false -> {values, nil, [trap, "arity", (Rname ++ " expects 2 args")]}
        end;
        false -> case (Rname =:= "rt_f64_box") of
            true -> case (xaire_list_len(Vals) == 1) of
                true ->
                    Fv = xaire_unwrap_f64(al_nth(0, Vals)),
                    case is_float(Fv) of
                        true -> {values, true, [xaire_wrap_arena(Fv, Astk)]};
                        false -> {values, nil, [trap, "type", "rt_f64_box expects f64"]}
                    end;
                false -> {values, nil, [trap, "arity", "rt_f64_box expects 1 arg"]}
            end;
            false -> case (Rname =:= "rt_f64_unbox") of
                true -> case (xaire_list_len(Vals) == 1) of
                    true ->
                        {values, Okf, Fv_1} = xaire_rt_unbox_f64(al_nth(0, Vals), Dgen, Mem),
                        case (Okf =:= nil orelse Okf =:= []) of
                            true -> {values, nil, Fv_1};
                            false -> {values, true, [xaire_mk_f64(Fv_1)]}
                        end;
                    false -> {values, nil, [trap, "arity", "rt_f64_unbox expects 1 arg"]}
                end;
                false -> case ((Rname =:= "rt_val_to_i64") orelse (Rname =:= "rt_val_to_raw_i64")) of
                    true -> case (xaire_list_len(Vals) == 1) of
                        true ->
                            {values, Okd, Dv} = xaire_deref(al_nth(0, Vals), Dgen),
                            case (Okd =:= nil orelse Okd =:= []) of
                                true -> {values, nil, Dv};
                                false -> case (not is_number(Dv)) of
                                    true -> {values, nil, [trap, "type", (Rname ++ " expects integer")]};
                                    false -> case ((Dv < -9223372036854775808) orelse (Dv > 9223372036854775807)) of
                                        true -> {values, nil, [trap, "overflow", case (Rname =:= "rt_val_to_raw_i64") of
    true -> "i64 overflow: value is outside the 64-bit raw i64 range (-9223372036854775808 to 9223372036854775807)";
    false -> "rt_val_to_i64 integer out of i64 range"
end]};
                                        false -> {values, true, [xaire_mk_i64(Dv)]}
                                    end
                                end
                            end;
                        false -> {values, nil, [trap, "arity", (Rname ++ " expects 1 arg")]}
                    end;
                    false -> case (Rname =:= "rt_i64_to_val") of
                        true -> case (xaire_list_len(Vals) == 1) of
                            true ->
                                Iv = xaire_unwrap_int(al_nth(0, Vals)),
                                case is_number(Iv) of
                                    true ->
                                        {values, true, [case al_truthy(xaire_fixnum_p(Iv)) of
    true -> Iv;
    false -> xaire_wrap_arena(Iv, Astk)
end]};
                                    false -> {values, nil, [trap, "type", "rt_i64_to_val expects i64"]}
                                end;
                            false -> {values, nil, [trap, "arity", "rt_i64_to_val expects 1 arg"]}
                        end;
                        false -> case ((Rname =:= "rt_b_f64_add") orelse (Rname =:= "rt_b_f64_sub") orelse (Rname =:= "rt_b_f64_mul") orelse (Rname =:= "rt_b_f64_div")) of
                            true -> case (xaire_list_len(Vals) == 2) of
                                true ->
                                    {values, Ok1, Fa} = xaire_rt_unbox_f64(al_nth(0, Vals), Dgen, Mem),
                                    case (Ok1 =:= nil orelse Ok1 =:= []) of
                                        true -> {values, nil, Fa};
                                        false ->
                                            {values, Ok2, Fb} = xaire_rt_unbox_f64(al_nth(1, Vals), Dgen, Mem),
                                            case (Ok2 =:= nil orelse Ok2 =:= []) of
                                                true -> {values, nil, Fb};
                                                false ->
                                                    R = case (Rname =:= "rt_b_f64_add") of
                                                        true -> (Fa + Fb);
                                                        false -> case (Rname =:= "rt_b_f64_sub") of
                                                            true -> (Fa - Fb);
                                                            false -> case (Rname =:= "rt_b_f64_mul") of
                                                                true -> (Fa * Fb);
                                                                false -> (Fa / Fb)
                                                            end
                                                        end
                                                    end,
                                                    {values, true, [xaire_wrap_arena(R, Astk)]}
                                            end
                                    end;
                                false -> {values, nil, [trap, "arity", (Rname ++ " expects 2 args")]}
                            end;
                            false -> case (Rname =:= "rt_b_f64_sqrt") of
                                true -> case (xaire_list_len(Vals) == 1) of
                                    true ->
                                        {values, Ok1_1, Fa_1} = xaire_rt_unbox_f64(al_nth(0, Vals), Dgen, Mem),
                                        case (Ok1_1 =:= nil orelse Ok1_1 =:= []) of
                                            true -> {values, nil, Fa_1};
                                            false -> {values, true, [xaire_wrap_arena(f64sqrt(Fa_1), Astk)]}
                                        end;
                                    false -> {values, nil, [trap, "arity", "rt_b_f64_sqrt expects 1 arg"]}
                                end;
                                false -> case ((Rname =:= "rt_b_f64_lt") orelse (Rname =:= "rt_b_f64_gt") orelse (Rname =:= "rt_b_f64_eq")) of
                                    true -> case (xaire_list_len(Vals) == 2) of
                                        true ->
                                            {values, Ok1_2, Fa_2} = xaire_rt_unbox_f64(al_nth(0, Vals), Dgen, Mem),
                                            case (Ok1_2 =:= nil orelse Ok1_2 =:= []) of
                                                true -> {values, nil, Fa_2};
                                                false ->
                                                    {values, Ok2_1, Fb_1} = xaire_rt_unbox_f64(al_nth(1, Vals), Dgen, Mem),
                                                    case (Ok2_1 =:= nil orelse Ok2_1 =:= []) of
                                                        true -> {values, nil, Fb_1};
                                                        false ->
                                                            Res = case (Rname =:= "rt_b_f64_lt") of
                                                                true -> (Fa_2 < Fb_1);
                                                                false -> case (Rname =:= "rt_b_f64_gt") of
                                                                    true -> (Fa_2 > Fb_1);
                                                                    false -> (Fa_2 == Fb_1)
                                                                end
                                                            end,
                                                            {values, true, [case al_truthy(Res) of
    true -> true;
    false -> nil
end]}
                                                    end
                                            end;
                                        false -> {values, nil, [trap, "arity", (Rname ++ " expects 2 args")]}
                                    end;
                                    false -> case ((Rname =:= "rt_add2") orelse (Rname =:= "rt_sub2") orelse (Rname =:= "rt_mul2") orelse (Rname =:= "rt_div2") orelse (Rname =:= "rt_mod2") orelse (Rname =:= "rt_b_add") orelse (Rname =:= "rt_b_sub") orelse (Rname =:= "rt_b_mul")) of
                                        true -> xaire_rt_num_binop(Rname, Vals, Dgen, Astk);
                                        false -> case ((Rname =:= "rt_b_lt") orelse (Rname =:= "rt_b_le") orelse (Rname =:= "rt_b_gt") orelse (Rname =:= "rt_b_ge") orelse (Rname =:= "rt_b_num_eq")) of
                                            true -> xaire_rt_num_cmp(Rname, Vals, Dgen);
                                            false -> case (Rname =:= "rt_b_equal") of
                                                true -> case (xaire_list_len(Vals) == 2) of
                                                    true ->
                                                        {values, Oke, Eqr} = xaire_deep_equal_wl([[al_nth(0, Vals) | al_nth(1, Vals)]], Dgen, Mem),
                                                        case (Oke =:= nil orelse Oke =:= []) of
                                                            true -> {values, nil, Eqr};
                                                            false ->
                                                                {values, true, [case al_truthy(Eqr) of
    true -> true;
    false -> nil
end]}
                                                        end;
                                                    false -> {values, nil, [trap, "arity", "rt_b_equal expects 2 args"]}
                                                end;
                                                false -> case (Rname =:= "rt_b_numberp") of
                                                    true -> case (xaire_list_len(Vals) == 1) of
                                                        true ->
                                                            {values, Okd_1, Dv_1} = xaire_deref_mem(al_nth(0, Vals), Dgen, Mem),
                                                            case (Okd_1 =:= nil orelse Okd_1 =:= []) of
                                                                true -> {values, nil, Dv_1};
                                                                false -> case al_truthy(xaire_raw_p(Dv_1)) of
                                                                    true -> {values, true, [nil]};
                                                                    false -> {values, true, [case is_number(Dv_1) of
    true -> true;
    false -> nil
end]}
                                                                end
                                                            end;
                                                        false -> {values, nil, [trap, "arity", "rt_b_numberp expects 1 arg"]}
                                                    end;
                                                    false -> case (Rname =:= "rt_b_vec") of
                                                        true -> {values, true, [xaire_wrap_arena(xaire_list_to_vec(Vals), Astk)]};
                                                        false -> case ((Rname =:= "rt_b_vec_len") orelse (Rname =:= "rt_b_length")) of
                                                            true -> case (xaire_list_len(Vals) == 1) of
                                                                true ->
                                                                    {values, Okd_2, Dv_2} = xaire_deref(al_nth(0, Vals), Dgen),
                                                                    IsLength = (Rname =:= "rt_b_length"),
                                                                    IsHeapVec = case al_truthy(Okd_2) of true -> case al_truthy(xaire_tag_head_p(Dv_2, 'xaire-href')) of true -> (al_nth(2, Dv_2) == 5); false -> nil end; false -> nil end,
                                                                    Addr = case al_truthy(IsHeapVec) of
                                                                        true -> al_nth(1, Dv_2);
                                                                        false -> 0
                                                                    end,
                                                                    Hk = case al_truthy(IsHeapVec) of
                                                                        true -> xaire_href_hdr_kind(Addr, Mem);
                                                                        false -> nil
                                                                    end,
                                                                    case (Okd_2 =:= nil orelse Okd_2 =:= []) of
                                                                        true -> {values, nil, Dv_2};
                                                                        false -> case (is_tuple(Dv_2) andalso element(1, Dv_2) =:= al_vec) of
                                                                            true -> {values, true, [al_len(Dv_2)]};
                                                                            false -> case al_truthy(xaire_tag_head_p(Dv_2, 'xaire-struct')) of
                                                                                true -> {values, true, [xaire_list_len(al_nth(2, Dv_2))]};
                                                                                false -> case (Hk =:= 104) of
                                                                                    true -> {values, true, [xaire_unwrap_int(xaire_mem_load(Mem, (Addr + 8), "i64"))]};
                                                                                    false -> case ((Hk =:= 120) orelse (Hk =:= 152)) of
                                                                                        true -> {values, true, [al_div((xaire_href_totb(Addr, Mem) - 8), 8)]};
                                                                                        false -> case (al_truthy(IsLength) andalso is_list(Dv_2)) of
                                                                                            true -> {values, true, [al_len(Dv_2)]};
                                                                                            false -> case al_truthy(IsLength) of
                                                                                                true -> xaire_rt_list_length(Dv_2, Dgen, Mem, 0);
                                                                                                false -> {values, nil, [trap, "type", "rt_b_vec_len expects vec or struct"]}
                                                                                            end
                                                                                        end
                                                                                    end
                                                                                end
                                                                            end
                                                                        end
                                                                    end;
                                                                false -> {values, nil, [trap, "arity", (Rname ++ " expects 1 arg")]}
                                                            end;
                                                            false -> case (Rname =:= "rt_b_vec_ref") of
                                                                true -> case (xaire_list_len(Vals) == 2) of
                                                                    true ->
                                                                        {values, Okd_3, Dv_3} = xaire_deref(al_nth(0, Vals), Dgen),
                                                                        case (Okd_3 =:= nil orelse Okd_3 =:= []) of
                                                                            true -> {values, nil, Dv_3};
                                                                            false -> case (is_tuple(Dv_3) andalso element(1, Dv_3) =:= al_vec) of
                                                                                true -> {values, Oki, Idx} = xaire_resolve_idx(al_nth(1, Vals), al_len(Dv_3), "rt_b_vec_ref"),
                                                                                case (Oki =:= nil orelse Oki =:= []) of
                                                                                    true -> {values, nil, Idx};
                                                                                    false -> {values, true, [al_at(Dv_3, Idx)]}
                                                                                end;
                                                                                false -> case al_truthy(xaire_tag_head_p(Dv_3, 'xaire-struct')) of
                                                                                    true -> Fs = al_nth(2, Dv_3),
                                                                                    {values, Oki_1, Idx_1} = xaire_resolve_idx(al_nth(1, Vals), xaire_list_len(Fs), "rt_b_vec_ref"),
                                                                                    case (Oki_1 =:= nil orelse Oki_1 =:= []) of
                                                                                        true -> {values, nil, Idx_1};
                                                                                        false -> {values, true, [al_nth(Idx_1, Fs)]}
                                                                                    end;
                                                                                    false -> case (al_truthy(xaire_tag_head_p(Dv_3, 'xaire-href')) andalso (al_nth(2, Dv_3) == 5)) of
                                                                                        true -> Addr_1 = al_nth(1, Dv_3),
                                                                                        Hk_1 = xaire_href_hdr_kind(Addr_1, Mem),
                                                                                        case (is_number(Hk_1) andalso (Hk_1 == 104)) of
                                                                                            true -> Vlen = xaire_unwrap_int(xaire_mem_load(Mem, (Addr_1 + 8), "i64")),
                                                                                            {values, Oki_2, Idx_2} = xaire_resolve_idx(al_nth(1, Vals), Vlen, "rt_b_vec_ref"),
                                                                                            case (Oki_2 =:= nil orelse Oki_2 =:= []) of
                                                                                                true -> {values, nil, Idx_2};
                                                                                                false -> {values, true, [xaire_mem_load(Mem, ((Addr_1 + 16) + (Idx_2 * 8)), "val")]}
                                                                                            end;
                                                                                            false -> case (is_number(Hk_1) andalso ((Hk_1 == 120) orelse (Hk_1 == 152))) of
                                                                                                true -> Nfields = al_div((xaire_href_totb(Addr_1, Mem) - 8), 8),
                                                                                                {values, Oki_3, Idx_3} = xaire_resolve_idx(al_nth(1, Vals), Nfields, "rt_b_vec_ref"),
                                                                                                case (Oki_3 =:= nil orelse Oki_3 =:= []) of
                                                                                                    true -> {values, nil, Idx_3};
                                                                                                    false -> case (Idx_3 == 0) of
                                                                                                        true -> {values, true, [xaire_mem_load(Mem, (Addr_1 + 8), "val")]};
                                                                                                        false -> case (Hk_1 == 120) of
                                                                                                            true -> {values, true, [xaire_wrap_arena(xaire_unwrap_f64(xaire_mem_load(Mem, ((Addr_1 + 16) + ((Idx_3 - 1) * 8)), "f64")), Astk)]};
                                                                                                            false -> Iv_1 = xaire_unwrap_int(xaire_mem_load(Mem, ((Addr_1 + 16) + ((Idx_3 - 1) * 8)), "i64")),
                                                                                                            {values, true, [case al_truthy(xaire_fixnum_p(Iv_1)) of
    true -> Iv_1;
    false -> xaire_wrap_arena(Iv_1, Astk)
end]}
                                                                                                        end
                                                                                                    end
                                                                                                end;
                                                                                                false -> {values, nil, [trap, "type", "rt_b_vec_ref expects vec or struct"]}
                                                                                            end
                                                                                        end;
                                                                                        false -> {values, nil, [trap, "type", "rt_b_vec_ref expects vec or struct"]}
                                                                                    end
                                                                                end
                                                                            end
                                                                        end;
                                                                    false -> {values, nil, [trap, "arity", "rt_b_vec_ref expects 2 args"]}
                                                                end;
                                                                false -> case ((Rname =:= "rt_b_vec_set") orelse (Rname =:= "rt_fbip_vec_set")) of
                                                                    true -> case (xaire_list_len(Vals) == 3) of
                                                                        true ->
                                                                            {values, Okd_4, Dv_4} = xaire_deref(al_nth(0, Vals), Dgen),
                                                                            case (Okd_4 =:= nil orelse Okd_4 =:= []) of
                                                                                true -> {values, nil, Dv_4};
                                                                                false -> case (is_tuple(Dv_4) andalso element(1, Dv_4) =:= al_vec) of
                                                                                    true -> {values, Oki_4, Idx_4} = xaire_resolve_idx(al_nth(1, Vals), al_len(Dv_4), Rname),
                                                                                    case (Oki_4 =:= nil orelse Oki_4 =:= []) of
                                                                                        true -> {values, nil, Idx_4};
                                                                                        false -> {values, true, [xaire_wrap_arena(vec_set(Dv_4, Idx_4, al_nth(2, Vals)), Astk)]}
                                                                                    end;
                                                                                    false -> case al_truthy(xaire_tag_head_p(Dv_4, 'xaire-struct')) of
                                                                                        true -> Fs_1 = al_nth(2, Dv_4),
                                                                                        {values, Oki_5, Idx_5} = xaire_resolve_idx(al_nth(1, Vals), xaire_list_len(Fs_1), Rname),
                                                                                        case (Oki_5 =:= nil orelse Oki_5 =:= []) of
                                                                                            true -> {values, nil, Idx_5};
                                                                                            false -> {values, true, [xaire_wrap_arena(xaire_mk_struct(al_nth(1, Dv_4), xaire_list_set(Fs_1, Idx_5, al_nth(2, Vals))), Astk)]}
                                                                                        end;
                                                                                        false -> case (al_truthy(xaire_tag_head_p(Dv_4, 'xaire-href')) andalso (al_nth(2, Dv_4) == 5)) of
                                                                                            true -> Addr_2 = al_nth(1, Dv_4),
                                                                                            Hk_2 = xaire_href_hdr_kind(Addr_2, Mem),
                                                                                            case (is_number(Hk_2) andalso (Hk_2 == 104)) of
                                                                                                true ->
                                                                                                    Vlen_1 = xaire_unwrap_int(xaire_mem_load(Mem, (Addr_2 + 8), "i64")),
                                                                                                    {values, Oki_6, Idx_6} = xaire_resolve_idx(al_nth(1, Vals), Vlen_1, Rname),
                                                                                                    case (Oki_6 =:= nil orelse Oki_6 =:= []) of
                                                                                                        true -> {values, nil, Idx_6};
                                                                                                        false ->
                                                                                                            Nv = xaire_list_to_vec(xaire_href_vec_to_list(Mem, Addr_2, 0, Vlen_1, nil)),
                                                                                                            {values, true, [xaire_wrap_arena(vec_set(Nv, Idx_6, al_nth(2, Vals)), Astk)]}
                                                                                                    end;
                                                                                                false -> {values, nil, [trap, "type", (Rname ++ " expects vec or struct")]}
                                                                                            end;
                                                                                            false -> {values, nil, [trap, "type", (Rname ++ " expects vec or struct")]}
                                                                                        end
                                                                                    end
                                                                                end
                                                                            end;
                                                                        false -> {values, nil, [trap, "arity", (Rname ++ " expects 3 args")]}
                                                                    end;
                                                                    false -> case (Rname =:= "rt_b_string_length") of
                                                                        true -> case (xaire_list_len(Vals) == 1) of
                                                                            true ->
                                                                                {values, Okd_5, Dv_5} = xaire_deref(al_nth(0, Vals), Dgen),
                                                                                case (Okd_5 =:= nil orelse Okd_5 =:= []) of
                                                                                    true -> {values, nil, Dv_5};
                                                                                    false -> case is_list(Dv_5) of
                                                                                        true -> {values, true, [al_len(Dv_5)]};
                                                                                        false -> {values, nil, [trap, "type", "rt_b_string_length expects string"]}
                                                                                    end
                                                                                end;
                                                                            false -> {values, nil, [trap, "arity", "rt_b_string_length expects 1 arg"]}
                                                                        end;
                                                                        false -> case (Rname =:= "rt_b_char_code_at") of
                                                                            true -> case (xaire_list_len(Vals) == 2) of
                                                                                true ->
                                                                                    {values, Okd_6, Dv_6} = xaire_deref(al_nth(0, Vals), Dgen),
                                                                                    case (Okd_6 =:= nil orelse Okd_6 =:= []) of
                                                                                        true -> {values, nil, Dv_6};
                                                                                        false -> case (not is_list(Dv_6)) of
                                                                                            true -> {values, nil, [trap, "type", "rt_b_char_code_at expects string"]};
                                                                                            false -> {values, Oki_7, Idx_7} = xaire_resolve_idx(al_nth(1, Vals), al_len(Dv_6), "rt_b_char_code_at"),
                                                                                            case (Oki_7 =:= nil orelse Oki_7 =:= []) of
                                                                                                true -> {values, nil, Idx_7};
                                                                                                false -> {values, true, [al_at(Dv_6, Idx_7)]}
                                                                                            end
                                                                                        end
                                                                                    end;
                                                                                false -> {values, nil, [trap, "arity", "rt_b_char_code_at expects 2 args"]}
                                                                            end;
                                                                            false -> case ((Rname =:= "rt_str_append2") orelse (Rname =:= "rt_b_string_append")) of
                                                                                true -> case ((Rname =:= "rt_str_append2") andalso (not (xaire_list_len(Vals) == 2))) of
                                                                                    true -> {values, nil, [trap, "arity", "rt_str_append2 expects 2 args"]};
                                                                                    false ->
                                                                                        {values, Okd_7, Dvals} = xaire_deref_list(Vals, Dgen, nil),
                                                                                        case (Okd_7 =:= nil orelse Okd_7 =:= []) of
                                                                                            true -> {values, nil, Dvals};
                                                                                            false -> case (not al_truthy(xaire_all_strs_p(Dvals))) of
                                                                                                true -> {values, nil, [trap, "type", (Rname ++ " expects strings")]};
                                                                                                false -> {values, true, [xaire_wrap_arena(bytes_concat(Dvals), Astk)]}
                                                                                            end
                                                                                        end
                                                                                end;
                                                                                false -> case (Rname =:= "rt_b_make_map") of
                                                                                    true -> case (xaire_list_len(Vals) == 0) of
                                                                                        true -> {values, true, [xaire_wrap_arena(#{}, Astk)]};
                                                                                        false -> {values, nil, [trap, "arity", "rt_b_make_map expects 0 args"]}
                                                                                    end;
                                                                                    false -> case ((Rname =:= "rt_b_map_get") orelse (Rname =:= "rt_b_map_get_sym_raw") orelse (Rname =:= "rt_b_map_get_raw")) of
                                                                                        true -> case (xaire_list_len(Vals) == 2) of
                                                                                            true ->
                                                                                                {values, Okd_8, Dm} = xaire_deref(al_nth(0, Vals), Dgen),
                                                                                                case (Okd_8 =:= nil orelse Okd_8 =:= []) of
                                                                                                    true -> {values, nil, Dm};
                                                                                                    false ->
                                                                                                        {values, Okc, Err} = xaire_check_no_dead_wl([al_nth(1, Vals)], Dgen, Agen),
                                                                                                        case (Okc =:= nil orelse Okc =:= []) of
                                                                                                            true -> {values, nil, Err};
                                                                                                            false ->
                                                                                                                {values, Okd2, Dk} = xaire_deref(al_nth(1, Vals), Dgen),
                                                                                                                case (Okd2 =:= nil orelse Okd2 =:= []) of
                                                                                                                    true -> {values, nil, Dk};
                                                                                                                    false -> case (not is_map(Dm)) of
                                                                                                                        true -> {values, nil, [trap, "type", (Rname ++ " expects map")]};
                                                                                                                        false -> {values, true, [maps:get(Dk, Dm, nil)]}
                                                                                                                    end
                                                                                                                end
                                                                                                        end
                                                                                                end;
                                                                                            false -> {values, nil, [trap, "arity", (Rname ++ " expects 2 args")]}
                                                                                        end;
                                                                                        false -> case ((Rname =:= "rt_b_map_put") orelse (Rname =:= "rt_fbip_map_put")) of
                                                                                            true -> case (xaire_list_len(Vals) == 3) of
                                                                                                true ->
                                                                                                    {values, Okd_9, Dm_1} = xaire_deref(al_nth(0, Vals), Dgen),
                                                                                                    case (Okd_9 =:= nil orelse Okd_9 =:= []) of
                                                                                                        true -> {values, nil, Dm_1};
                                                                                                        false ->
                                                                                                            {values, Okc_1, Err_1} = xaire_check_no_dead_wl([al_nth(1, Vals)], Dgen, Agen),
                                                                                                            case (Okc_1 =:= nil orelse Okc_1 =:= []) of
                                                                                                                true -> {values, nil, Err_1};
                                                                                                                false ->
                                                                                                                    {values, Okd2_1, Dk_1} = xaire_deref(al_nth(1, Vals), Dgen),
                                                                                                                    case (Okd2_1 =:= nil orelse Okd2_1 =:= []) of
                                                                                                                        true -> {values, nil, Dk_1};
                                                                                                                        false -> case (not is_map(Dm_1)) of
                                                                                                                            true -> {values, nil, [trap, "type", (Rname ++ " expects map")]};
                                                                                                                            false -> {values, true, [xaire_wrap_arena(al_put(Dm_1, Dk_1, al_nth(2, Vals)), Astk)]}
                                                                                                                        end
                                                                                                                    end
                                                                                                            end
                                                                                                    end;
                                                                                                false -> {values, nil, [trap, "arity", (Rname ++ " expects 3 args")]}
                                                                                            end;
                                                                                            false -> case (Rname =:= "rt_fbip_reverse") of
                                                                                                true -> case ((xaire_list_len(Vals) < 1) orelse (xaire_list_len(Vals) > 2)) of
                                                                                                    true -> {values, nil, [trap, "arity", "rt_fbip_reverse expects 1 or 2 args"]};
                                                                                                    false ->
                                                                                                        Tail = case (xaire_list_len(Vals) >= 2) of
                                                                                                            true -> al_nth(1, Vals);
                                                                                                            false -> nil
                                                                                                        end,
                                                                                                        {values, Okr, Revl} = xaire_rev_append_deref(al_nth(0, Vals), Tail, Dgen),
                                                                                                        case (Okr =:= nil orelse Okr =:= []) of
                                                                                                            true -> {values, nil, Revl};
                                                                                                            false -> {values, true, [xaire_wrap_arena(Revl, Astk)]}
                                                                                                        end
                                                                                                end;
                                                                                                false -> case (Rname =:= "rt_slice_chk") of
                                                                                                    true -> case (xaire_list_len(Vals) == 3) of
                                                                                                        true ->
                                                                                                            {values, Oks, Rinfo} = xaire_check_str_range(al_nth(0, Vals), al_nth(1, Vals), al_nth(2, Vals), Dgen, Rname),
                                                                                                            case (Oks =:= nil orelse Oks =:= []) of
                                                                                                                true -> {values, nil, Rinfo};
                                                                                                                false -> {values, true, [nil]}
                                                                                                            end;
                                                                                                        false -> {values, nil, [trap, "arity", "rt_slice_chk expects 3 args"]}
                                                                                                    end;
                                                                                                    false -> case (Rname =:= "rt_str_range_to_str") of
                                                                                                        true -> case (xaire_list_len(Vals) == 3) of
                                                                                                            true ->
                                                                                                                {values, Oks_1, Rinfo_1} = xaire_check_str_range(al_nth(0, Vals), al_nth(1, Vals), al_nth(2, Vals), Dgen, Rname),
                                                                                                                case (Oks_1 =:= nil orelse Oks_1 =:= []) of
                                                                                                                    true -> {values, nil, Rinfo_1};
                                                                                                                    false -> {values, true, [xaire_wrap_arena(al_sub(al_nth(0, Rinfo_1), al_nth(1, Rinfo_1), al_nth(2, Rinfo_1)), Astk)]}
                                                                                                                end;
                                                                                                            false -> {values, nil, [trap, "arity", "rt_str_range_to_str expects 3 args"]}
                                                                                                        end;
                                                                                                        false -> case (Rname =:= "rt_str_range_to_sym") of
                                                                                                            true -> case (xaire_list_len(Vals) == 3) of
                                                                                                                true ->
                                                                                                                    {values, Oks_2, Rinfo_2} = xaire_check_str_range(al_nth(0, Vals), al_nth(1, Vals), al_nth(2, Vals), Dgen, Rname),
                                                                                                                    case (Oks_2 =:= nil orelse Oks_2 =:= []) of
                                                                                                                        true -> {values, nil, Rinfo_2};
                                                                                                                        false -> {values, true, [al_sym(al_sub(al_nth(0, Rinfo_2), al_nth(1, Rinfo_2), al_nth(2, Rinfo_2)))]}
                                                                                                                    end;
                                                                                                                false -> {values, nil, [trap, "arity", "rt_str_range_to_sym expects 3 args"]}
                                                                                                            end;
                                                                                                            false -> case (Rname =:= "rt_map_get_str_range") of
                                                                                                                true -> case (xaire_list_len(Vals) == 4) of
                                                                                                                    true ->
                                                                                                                        {values, Okm, Dm_2} = xaire_deref(al_nth(0, Vals), Dgen),
                                                                                                                        case (Okm =:= nil orelse Okm =:= []) of
                                                                                                                            true -> {values, nil, Dm_2};
                                                                                                                            false -> case (not is_map(Dm_2)) of
                                                                                                                                true -> {values, nil, [trap, "type", "rt_map_get_str_range expects map"]};
                                                                                                                                false -> {values, Oks_3, Rinfo_3} = xaire_check_str_range(al_nth(1, Vals), al_nth(2, Vals), al_nth(3, Vals), Dgen, Rname),
                                                                                                                                case (Oks_3 =:= nil orelse Oks_3 =:= []) of
                                                                                                                                    true -> {values, nil, Rinfo_3};
                                                                                                                                    false -> {values, true, [maps:get(al_sub(al_nth(0, Rinfo_3), al_nth(1, Rinfo_3), al_nth(2, Rinfo_3)), Dm_2, nil)]}
                                                                                                                                end
                                                                                                                            end
                                                                                                                        end;
                                                                                                                    false -> {values, nil, [trap, "arity", "rt_map_get_str_range expects 4 args"]}
                                                                                                                end;
                                                                                                                false -> case (Rname =:= "rt_str_range_eq") of
                                                                                                                    true -> case (xaire_list_len(Vals) == 4) of
                                                                                                                        true ->
                                                                                                                            {values, Oks_4, Rinfo_4} = xaire_check_str_range(al_nth(0, Vals), al_nth(1, Vals), al_nth(2, Vals), Dgen, Rname),
                                                                                                                            case (Oks_4 =:= nil orelse Oks_4 =:= []) of
                                                                                                                                true -> {values, nil, Rinfo_4};
                                                                                                                                false ->
                                                                                                                                    {values, Ok4, D4} = xaire_deref(al_nth(3, Vals), Dgen),
                                                                                                                                    case (Ok4 =:= nil orelse Ok4 =:= []) of
                                                                                                                                        true -> {values, nil, D4};
                                                                                                                                        false -> case (is_list(D4) orelse al_truthy(slicep(D4))) of
                                                                                                                                            true -> S4 = case al_truthy(slicep(D4)) of
                                                                                                                                                true -> slice_to_string(D4);
                                                                                                                                                false -> D4
                                                                                                                                            end,
                                                                                                                                            {values, true, [case (al_sub(al_nth(0, Rinfo_4), al_nth(1, Rinfo_4), al_nth(2, Rinfo_4)) =:= S4) of
    true -> true;
    false -> nil
end]};
                                                                                                                                            false -> {values, true, [nil]}
                                                                                                                                        end
                                                                                                                                    end
                                                                                                                            end;
                                                                                                                        false -> {values, nil, [trap, "arity", "rt_str_range_eq expects 4 args"]}
                                                                                                                    end;
                                                                                                                    false -> case (Rname =:= "rt_b_put") of
                                                                                                                        true -> case (xaire_list_len(Vals) == 3) of
                                                                                                                            true ->
                                                                                                                                {values, Okd_10, Coll} = xaire_deref(al_nth(0, Vals), Dgen),
                                                                                                                                case (Okd_10 =:= nil orelse Okd_10 =:= []) of
                                                                                                                                    true -> {values, nil, Coll};
                                                                                                                                    false -> case is_map(Coll) of
                                                                                                                                        true -> {values, Okc_2, Err_2} = xaire_check_no_dead_wl([al_nth(1, Vals)], Dgen, Agen),
                                                                                                                                        case (Okc_2 =:= nil orelse Okc_2 =:= []) of
                                                                                                                                            true -> {values, nil, Err_2};
                                                                                                                                            false ->
                                                                                                                                                {values, Ok2_2, Dk_2} = xaire_deref(al_nth(1, Vals), Dgen),
                                                                                                                                                case (Ok2_2 =:= nil orelse Ok2_2 =:= []) of
                                                                                                                                                    true -> {values, nil, Dk_2};
                                                                                                                                                    false -> {values, true, [xaire_wrap_arena(al_put(Coll, Dk_2, al_nth(2, Vals)), Astk)]}
                                                                                                                                                end
                                                                                                                                        end;
                                                                                                                                        false -> case (is_tuple(Coll) andalso element(1, Coll) =:= al_vec) of
                                                                                                                                            true -> {values, Oki_8, Idx_8} = xaire_resolve_idx(al_nth(1, Vals), al_len(Coll), "rt_b_put"),
                                                                                                                                            case (Oki_8 =:= nil orelse Oki_8 =:= []) of
                                                                                                                                                true -> {values, nil, Idx_8};
                                                                                                                                                false -> {values, true, [xaire_wrap_arena(vec_set(Coll, Idx_8, al_nth(2, Vals)), Astk)]}
                                                                                                                                            end;
                                                                                                                                            false -> {values, nil, [trap, "type", "rt_b_put expects map or vec"]}
                                                                                                                                        end
                                                                                                                                    end
                                                                                                                                end;
                                                                                                                            false -> {values, nil, [trap, "arity", "rt_b_put expects 3 args"]}
                                                                                                                        end;
                                                                                                                        false -> {values, nil, [trap, "user", ("unknown runtime routine: " ++ Rname)]}
                                                                                                                    end
                                                                                                                end
                                                                                                            end
                                                                                                        end
                                                                                                    end
                                                                                                end
                                                                                            end
                                                                                        end
                                                                                    end
                                                                                end
                                                                            end
                                                                        end
                                                                    end
                                                                end
                                                            end
                                                        end
                                                    end
                                                end
                                            end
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

%% Checks that every element in a list is a host number.
% -spec xaire_all_nums_p(xaae_any_list()) -> boolean().
xaire_all_nums_p(Xs) ->
    xaire_list_every(fun(X) -> is_number(X) end, Xs).

%% Checks that every element in a list is a host string for string concatenation routines.
% -spec xaire_all_strs_p(xaae_any_list()) -> boolean().
xaire_all_strs_p(Xs) ->
    xaire_list_every(fun(X) -> is_list(X) end, Xs).

%% Dereferences every element of a list against `dead-gens`, trapping immediately on any dead arena object.
% -spec xaire_deref_list(xaae_any_list(), xaae_gen_set(), xaae_any_list()) -> any().
xaire_deref_list(Xs, DeadGens, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> {values, true, lists:reverse(Acc)};
        false ->
            {values, Ok, Dv} = xaire_deref(al_car(Xs), DeadGens),
            case (Ok =:= nil orelse Ok =:= []) of
                true -> {values, nil, Dv};
                false -> xaire_deref_list(al_cdr(Xs), DeadGens, [Dv | Acc])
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
            true -> {values, nil, [trap, "bounds", (Opname ++ ": index " ++ (al_str(Idx) ++ (" out of bounds [0.." ++ (al_str(LenN) ++ ")"))))]};
            false -> {values, true, Idx1}
        end
    end.

%% Evaluates arbitrary-precision AIR-H integer arithmetic (`h.add`..`h.mod`), arena-wrapping BigInt results and trapping on div0.
% -spec xaire_eval_h_num_op(string(), any(), any(), xaae_arena_stack()) -> any().
xaire_eval_h_num_op(Op, A, B, Astk) ->
    case ((not is_number(A)) orelse (not is_number(B))) of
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
                                            true -> {values, true, al_wrap((A bsl (B band 63)))};
                                            false -> case (Op =:= "h.fx.shr") of
                                                true -> {values, true, (A bsr (B band 63))};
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

%% Evaluates AIR-H identity (`h.eq`/`h.ne`), deep structural (`h.equal`), fixnum (`h.fx.*`), and integer comparisons.
% -spec xaire_eval_h_cmp(string(), any(), any(), xaae_gen_set(), xaae_mem_map()) -> any().
xaire_eval_h_cmp(Op, A, B, DeadGens, Mem) ->
    case (Op =:= "h.eq") of
        true -> Res = case (al_truthy(xaire_tag_head_p(A, 'xaire-href')) andalso al_truthy(xaire_tag_head_p(B, 'xaire-href'))) of
            true -> ((al_nth(1, A) == al_nth(1, B)) andalso (al_nth(2, A) == al_nth(2, B)));
            false -> (A =:= B)
        end,
        {values, true, xaire_mk_b1(Res)};
        false -> case (Op =:= "h.ne") of
            true -> Res_1 = case (al_truthy(xaire_tag_head_p(A, 'xaire-href')) andalso al_truthy(xaire_tag_head_p(B, 'xaire-href'))) of
                true -> ((al_nth(1, A) == al_nth(1, B)) andalso (al_nth(2, A) == al_nth(2, B)));
                false -> (A =:= B)
            end,
            {values, true, xaire_mk_b1((not al_truthy(Res_1)))};
            false -> case (Op =:= "h.equal") of
                true -> {values, Oke, Eqr} = xaire_deep_equal_wl([[A | B]], DeadGens, Mem),
                case (Oke =:= nil orelse Oke =:= []) of
                    true -> {values, nil, Eqr};
                    false -> {values, true, xaire_mk_b1(Eqr)}
                end;
                false -> case ((Op =:= "h.fx.eq") orelse (Op =:= "h.fx.lt") orelse (Op =:= "h.fx.le") orelse (Op =:= "h.fx.gt") orelse (Op =:= "h.fx.ge")) of
                    true -> case ((not al_truthy(xaire_fixnum_p(A))) orelse (not al_truthy(xaire_fixnum_p(B)))) of
                        true -> {values, nil, [trap, "type", (Op ++ ": expected fixnum operands")]};
                        false ->
                            {values, true, xaire_mk_b1(case (Op =:= "h.fx.eq") of
    true -> (A == B);
    false -> case (Op =:= "h.fx.lt") of
        true -> (A < B);
        false -> case (Op =:= "h.fx.le") of
            true -> (A =< B);
            false -> case (Op =:= "h.fx.gt") of
                true -> (A > B);
                false -> case (Op =:= "h.fx.ge") of
                    true -> (A >= B);
                    false -> nil
                end
            end
        end
    end
end)}
                    end;
                    false -> case ((not is_number(A)) orelse (not is_number(B))) of
                        true -> {values, nil, [trap, "type", (Op ++ ": expected integer operands")]};
                        false ->
                            {values, true, xaire_mk_b1(case (Op =:= "h.num.eq") of
    true -> (A == B);
    false -> case (Op =:= "h.lt") of
        true -> (A < B);
        false -> case (Op =:= "h.le") of
            true -> (A =< B);
            false -> case (Op =:= "h.gt") of
                true -> (A > B);
                false -> case (Op =:= "h.ge") of
                    true -> (A >= B);
                    false -> nil
                end
            end
        end
    end
end)}
                    end
                end
            end
        end
    end.

%% Evaluates width-masked AIR-L binary integer ops, including `l.sdiv`/`l.srem` INT64_MIN/-1
%% edge cases, 128-bit high-half multiplies (`l.mulh`/`l.umulh`), and `l.rotr32`.
% -spec xaire_eval_l_int2(string(), any(), any(), integer()) -> any().
xaire_eval_l_int2(Op, A, B, W) ->
    case (Op =:= "l.add") of
        true -> {values, true, xaire_mk_int_typed((A + B), case (W == 64) of
    true -> "i64";
    false -> ("i" ++ al_str(W))
end)};
        false -> case (Op =:= "l.sub") of
            true -> {values, true, xaire_mk_int_typed((A - B), case (W == 64) of
    true -> "i64";
    false -> ("i" ++ al_str(W))
end)};
            false -> case (Op =:= "l.mul") of
                true -> {values, true, xaire_mk_int_typed((A * B), case (W == 64) of
    true -> "i64";
    false -> ("i" ++ al_str(W))
end)};
                false -> case (Op =:= "l.and") of
                    true -> {values, true, xaire_mk_int_typed(xaire_u64_and(A, B), case (W == 64) of
    true -> "i64";
    false -> ("i" ++ al_str(W))
end)};
                    false -> case (Op =:= "l.or") of
                        true -> {values, true, xaire_mk_int_typed(xaire_u64_or(A, B), case (W == 64) of
    true -> "i64";
    false -> ("i" ++ al_str(W))
end)};
                        false -> case (Op =:= "l.xor") of
                            true -> {values, true, xaire_mk_int_typed(xaire_u64_xor(A, B), case (W == 64) of
    true -> "i64";
    false -> ("i" ++ al_str(W))
end)};
                            false -> case (Op =:= "l.shl") of
                                true -> K = al_mod(B, 64),
                                Res = xaire_int_wrap((xaire_uwrap(A, W) * xaire_pow2(K)), W),
                                {values, true, xaire_mk_i64(Res)};
                                false -> case (Op =:= "l.shr") of
                                    true -> K_1 = al_mod(B, 64),
                                    Res_1 = xaire_int_wrap(al_div(xaire_uwrap(A, W), xaire_pow2(K_1)), W),
                                    {values, true, xaire_mk_i64(Res_1)};
                                    false -> case (Op =:= "l.sar") of
                                        true -> K_2 = al_mod(B, 64),
                                        Res_2 = xaire_int_wrap(al_div(xaire_int_wrap(A, W), xaire_pow2(K_2)), W),
                                        {values, true, xaire_mk_i64(Res_2)};
                                        false -> case (Op =:= "l.sdiv") of
                                            true -> Sa = xaire_int_wrap(A, W),
                                            Sb = xaire_int_wrap(B, W),
                                            Wmin = (0 - xaire_pow2((W - 1))),
                                            case (Sb == 0) of
                                                true -> {values, nil, [trap, "div0", "l.sdiv division by zero"]};
                                                false -> case ((Sa == Wmin) andalso (Sb == -1)) of
                                                    true -> {values, true, xaire_mk_i64(Wmin)};
                                                    false -> {values, true, xaire_mk_i64(xaire_int_wrap(xaire_trunc_div(Sa, Sb), W))}
                                                end
                                            end;
                                            false -> case (Op =:= "l.srem") of
                                                true -> Sa_1 = xaire_int_wrap(A, W),
                                                Sb_1 = xaire_int_wrap(B, W),
                                                Wmin_1 = (0 - xaire_pow2((W - 1))),
                                                case (Sb_1 == 0) of
                                                    true -> {values, nil, [trap, "div0", "l.srem division by zero"]};
                                                    false -> case ((Sa_1 == Wmin_1) andalso (Sb_1 == -1)) of
                                                        true -> {values, true, xaire_mk_i64(0)};
                                                        false -> {values, true, xaire_mk_i64(xaire_int_wrap(xaire_trunc_rem(Sa_1, Sb_1), W))}
                                                    end
                                                end;
                                                false -> case (Op =:= "l.udiv") of
                                                    true -> Ua = xaire_uwrap(A, W),
                                                    Ub = xaire_uwrap(B, W),
                                                    case (Ub == 0) of
                                                        true -> {values, nil, [trap, "div0", "l.udiv division by zero"]};
                                                        false -> {values, true, xaire_mk_i64(xaire_int_wrap(al_div(Ua, Ub), W))}
                                                    end;
                                                    false -> case (Op =:= "l.urem") of
                                                        true -> Ua_1 = xaire_uwrap(A, W),
                                                        Ub_1 = xaire_uwrap(B, W),
                                                        case (Ub_1 == 0) of
                                                            true -> {values, nil, [trap, "div0", "l.urem division by zero"]};
                                                            false -> {values, true, xaire_mk_i64(xaire_int_wrap(al_mod(Ua_1, Ub_1), W))}
                                                        end;
                                                        false -> case (Op =:= "l.mulh") of
                                                            true -> Prod = (xaire_i64_wrap(A) * xaire_i64_wrap(B)),
                                                            {values, true, xaire_mk_i64(xaire_i64_wrap(al_div(Prod, xaire_u64_mod())))};
                                                            false -> case (Op =:= "l.umulh") of
                                                                true -> Prod_1 = (xaire_uwrap(A, 64) * xaire_uwrap(B, 64)),
                                                                {values, true, xaire_mk_i64(xaire_i64_wrap(al_div(Prod_1, xaire_u64_mod())))};
                                                                false -> case (Op =:= "l.rotr32") of
                                                                    true -> {values, true, xaire_mk_i64(xaire_rotr32(A, B, W))};
                                                                    false -> {values, nil, [trap, "user", ("unknown l int2 op " ++ Op)]}
                                                                end
                                                            end
                                                        end
                                                    end
                                                end
                                            end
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
                                                false -> case (is_tuple(Dv) andalso element(1, Dv) =:= al_future) of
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
                false -> case ((is_list(Dv) andalso Dv =/= []) andalso (not al_truthy(xaire_raw_p(Dv))) andalso (not al_truthy(xaire_special_val_p(Dv)))) of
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
                                false -> case ((is_tuple(Dv) andalso element(1, Dv) =:= al_vec) andalso (Off >= 11) andalso (al_mod((Off - 11), 8) == 0)) of
                                    true -> Idx_1 = al_div((Off - 11), 8),
                                    case ((Idx_1 >= 0) andalso (Idx_1 < al_len(Dv))) of
                                        true -> {values, true, al_at(Dv, Idx_1)};
                                        false -> {values, nil, nil}
                                    end;
                                    false -> case (is_list(Dv) andalso (Off == 6)) of
                                        true -> {values, true, xaire_mk_i64(al_len(Dv))};
                                        false -> case (is_list(Dv) andalso (Mty =:= "i8") andalso (Off >= 14)) of
                                            true -> Idx_2 = (Off - 14),
                                            case ((Idx_2 >= 0) andalso (Idx_2 < al_len(Dv))) of
                                                true -> {values, true, xaire_mk_int_typed(al_at(Dv, Idx_2), "i8")};
                                                false -> {values, nil, nil}
                                            end;
                                            false -> case (is_list(Dv) andalso (Mty =:= "i64") andalso (Off >= 14) andalso ((Off - 14) < al_len(Dv))) of
                                                true -> {values, true, xaire_mk_i64(xaire_str_word(Dv, (Off - 14), 0, 1, 0))};
                                                false -> case (is_map(Dv) andalso (Off == 3)) of
                                                    true -> {values, true, xaire_mk_i64(al_len(Dv))};
                                                    false -> case (is_map(Dv) andalso (Off == 11)) of
                                                        true -> case (al_len(Dv) == 0) of
                                                            true -> {values, true, nil};
                                                            false -> {values, true, ['xaire-hamt-fallback']}
                                                        end;
                                                        false -> case (al_truthy(xaire_tag_head_p(Dv, 'xaire-hamt-fallback')) andalso (Off == 3)) of
                                                            true -> {values, true, xaire_mk_i64(4294967296)};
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
    end.

%% Fast-path indexed `l.loadx` over host vectors (scale 8, disp 11) and strings (i8, scale 1, disp 14).
% -spec xaire_host_loadx_shortcut(any(), any(), any(), any(), any(), xaae_gen_set()) -> any().
xaire_host_loadx_shortcut(Base, Idx, Scale, Disp, Mty, Dgen) ->
    {values, Okd, Dv} = xaire_deref(Base, Dgen),
    case (Okd =:= nil orelse Okd =:= []) of
        true -> {values, err, Dv};
        false -> case ((is_tuple(Dv) andalso element(1, Dv) =:= al_vec) andalso (Mty =:= "val") andalso (Scale == 8) andalso (Disp == 11) andalso (Idx >= 0) andalso (Idx < al_len(Dv))) of
            true -> {values, true, al_at(Dv, Idx)};
            false -> case (is_list(Dv) andalso (Mty =:= "i8") andalso (Scale == 1) andalso (Disp == 14) andalso (Idx >= 0) andalso (Idx < al_len(Dv))) of
                true -> {values, true, xaire_mk_int_typed(al_at(Dv, Idx), "i8")};
                false -> {values, nil, nil}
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
    xaire_mk_b1(case (Op =:= "l.eq") of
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
end).

%% Evaluates AIR-L scalar IEEE-754 f64/f32 arithmetic, sqrt, exact FMA, and float/int conversions with INT64_MIN sentinel.
% -spec xaire_eval_l_float(string(), xaae_any_list(), any()) -> any().
xaire_eval_l_float(Op, Args, D0ty) ->
    IsF32 = (D0ty =:= "f32"),
    case (Op =:= "l.fadd") of
        true -> case (xaire_list_len(Args) < 2) of
            true -> {values, nil, [trap, "arity", "l.fadd expects 2 args"]};
            false ->
                {values, Ok1, A} = xaire_req_f64(al_nth(0, Args), Op),
                case (Ok1 =:= nil orelse Ok1 =:= []) of
                    true -> {values, nil, A};
                    false ->
                        {values, Ok2, B} = xaire_req_f64(al_nth(1, Args), Op),
                        case (Ok2 =:= nil orelse Ok2 =:= []) of
                            true -> {values, nil, B};
                            false ->
                                R = (A + B),
                                {values, true, xaire_mk_f64(case al_truthy(IsF32) of
    true -> xaire_round_f32(R);
    false -> R
end)}
                        end
                end
        end;
        false -> case (Op =:= "l.fsub") of
            true -> case (xaire_list_len(Args) < 2) of
                true -> {values, nil, [trap, "arity", "l.fsub expects 2 args"]};
                false ->
                    {values, Ok1_1, A_1} = xaire_req_f64(al_nth(0, Args), Op),
                    case (Ok1_1 =:= nil orelse Ok1_1 =:= []) of
                        true -> {values, nil, A_1};
                        false ->
                            {values, Ok2_1, B_1} = xaire_req_f64(al_nth(1, Args), Op),
                            case (Ok2_1 =:= nil orelse Ok2_1 =:= []) of
                                true -> {values, nil, B_1};
                                false ->
                                    R_1 = (A_1 - B_1),
                                    {values, true, xaire_mk_f64(case al_truthy(IsF32) of
    true -> xaire_round_f32(R_1);
    false -> R_1
end)}
                            end
                    end
            end;
            false -> case (Op =:= "l.fmul") of
                true -> case (xaire_list_len(Args) < 2) of
                    true -> {values, nil, [trap, "arity", "l.fmul expects 2 args"]};
                    false ->
                        {values, Ok1_2, A_2} = xaire_req_f64(al_nth(0, Args), Op),
                        case (Ok1_2 =:= nil orelse Ok1_2 =:= []) of
                            true -> {values, nil, A_2};
                            false ->
                                {values, Ok2_2, B_2} = xaire_req_f64(al_nth(1, Args), Op),
                                case (Ok2_2 =:= nil orelse Ok2_2 =:= []) of
                                    true -> {values, nil, B_2};
                                    false ->
                                        R_2 = (A_2 * B_2),
                                        {values, true, xaire_mk_f64(case al_truthy(IsF32) of
    true -> xaire_round_f32(R_2);
    false -> R_2
end)}
                                end
                        end
                end;
                false -> case (Op =:= "l.fdiv") of
                    true -> case (xaire_list_len(Args) < 2) of
                        true -> {values, nil, [trap, "arity", "l.fdiv expects 2 args"]};
                        false ->
                            {values, Ok1_3, A_3} = xaire_req_f64(al_nth(0, Args), Op),
                            case (Ok1_3 =:= nil orelse Ok1_3 =:= []) of
                                true -> {values, nil, A_3};
                                false ->
                                    {values, Ok2_3, B_3} = xaire_req_f64(al_nth(1, Args), Op),
                                    case (Ok2_3 =:= nil orelse Ok2_3 =:= []) of
                                        true -> {values, nil, B_3};
                                        false ->
                                            R_3 = (A_3 / B_3),
                                            {values, true, xaire_mk_f64(case al_truthy(IsF32) of
    true -> xaire_round_f32(R_3);
    false -> R_3
end)}
                                    end
                            end
                    end;
                    false -> case (Op =:= "l.fsqrt") of
                        true -> case (xaire_list_len(Args) < 1) of
                            true -> {values, nil, [trap, "arity", "l.fsqrt expects 1 arg"]};
                            false ->
                                {values, Ok1_4, A_4} = xaire_req_f64(al_nth(0, Args), Op),
                                case (Ok1_4 =:= nil orelse Ok1_4 =:= []) of
                                    true -> {values, nil, A_4};
                                    false ->
                                        R_4 = f64sqrt(A_4),
                                        {values, true, xaire_mk_f64(case al_truthy(IsF32) of
    true -> xaire_round_f32(R_4);
    false -> R_4
end)}
                                end
                        end;
                        false -> case (Op =:= "l.fma") of
                            true -> case (xaire_list_len(Args) < 3) of
                                true -> {values, nil, [trap, "arity", "l.fma expects 3 args"]};
                                false ->
                                    {values, Ok1_5, A_5} = xaire_req_f64(al_nth(0, Args), Op),
                                    case (Ok1_5 =:= nil orelse Ok1_5 =:= []) of
                                        true -> {values, nil, A_5};
                                        false ->
                                            {values, Ok2_4, B_4} = xaire_req_f64(al_nth(1, Args), Op),
                                            case (Ok2_4 =:= nil orelse Ok2_4 =:= []) of
                                                true -> {values, nil, B_4};
                                                false ->
                                                    {values, Ok3, C} = xaire_req_f64(al_nth(2, Args), Op),
                                                    case (Ok3 =:= nil orelse Ok3 =:= []) of
                                                        true -> {values, nil, C};
                                                        false ->
                                                            R_5 = case al_truthy(IsF32) of
                                                                true -> xaire_f32_fma(A_5, B_4, C);
                                                                false -> xaire_f64_fma(A_5, B_4, C)
                                                            end,
                                                            {values, true, xaire_mk_f64(R_5)}
                                                    end
                                            end
                                    end
                            end;
                            false -> case (Op =:= "l.cvt.i64.f64") of
                                true -> case (xaire_list_len(Args) < 1) of
                                    true -> {values, nil, [trap, "arity", "l.cvt.i64.f64 expects 1 arg"]};
                                    false ->
                                        {values, Ok1_6, A_6} = xaire_req_f64(al_nth(0, Args), Op),
                                        case (Ok1_6 =:= nil orelse Ok1_6 =:= []) of
                                            true -> {values, nil, A_6};
                                            false -> {values, true, xaire_mk_i64(xaire_cvt_f64_to_i64(A_6))}
                                        end
                                end;
                                false -> case (Op =:= "l.cvt.f64.i64") of
                                    true -> case (xaire_list_len(Args) < 1) of
                                        true -> {values, nil, [trap, "arity", "l.cvt.f64.i64 expects 1 arg"]};
                                        false ->
                                            {values, Ok1_7, A_7} = xaire_req_int(al_nth(0, Args), Op),
                                            case (Ok1_7 =:= nil orelse Ok1_7 =:= []) of
                                                true -> {values, nil, A_7};
                                                false -> {values, true, xaire_mk_f64(al_f64(xaire_i64_wrap(A_7)))}
                                            end
                                    end;
                                    false -> case (Op =:= "l.cvt.f32.f64") of
                                        true -> case (xaire_list_len(Args) < 1) of
                                            true -> {values, nil, [trap, "arity", "l.cvt.f32.f64 expects 1 arg"]};
                                            false ->
                                                {values, Ok1_8, A_8} = xaire_req_f64(al_nth(0, Args), Op),
                                                case (Ok1_8 =:= nil orelse Ok1_8 =:= []) of
                                                    true -> {values, nil, A_8};
                                                    false -> {values, true, xaire_mk_f64(xaire_round_f32(A_8))}
                                                end
                                        end;
                                        false -> case (Op =:= "l.cvt.f64.f32") of
                                            true -> case (xaire_list_len(Args) < 1) of
                                                true -> {values, nil, [trap, "arity", "l.cvt.f64.f32 expects 1 arg"]};
                                                false ->
                                                    {values, Ok1_9, A_9} = xaire_req_f64(al_nth(0, Args), Op),
                                                    case (Ok1_9 =:= nil orelse Ok1_9 =:= []) of
                                                        true -> {values, nil, A_9};
                                                        false -> {values, true, xaire_mk_f64(A_9)}
                                                    end
                                            end;
                                            false -> {values, nil, [trap, "user", ("unknown float op " ++ Op)]}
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
            xaire_simd_f64_to_lane(Ety, begin
    R = (Fa + Fb),
    case (Ety =:= "f32") of
        true -> xaire_round_f32(R);
        false -> R
    end
end);
        false -> xaire_int_wrap((A + B), xaire_type_bits(Ety))
    end.

%% Computes single-lane SIMD multiplication with binary32/binary64 float rounding or width-masked integer wrap.
% -spec xaire_simd_lane_mul(string(), any(), any()) -> any().
xaire_simd_lane_mul(Ety, A, B) ->
    case ((Ety =:= "f64") orelse (Ety =:= "f32")) of
        true ->
            Fa = xaire_simd_lane_to_f64(Ety, A),
            Fb = xaire_simd_lane_to_f64(Ety, B),
            xaire_simd_f64_to_lane(Ety, begin
    R = (Fa * Fb),
    case (Ety =:= "f32") of
        true -> xaire_round_f32(R);
        false -> R
    end
end);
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
            xaire_simd_f64_to_lane(Ety, case (Ety =:= "f32") of
    true -> xaire_f32_fma(Fa, Fb, Fc);
    false -> xaire_f64_fma(Fa, Fb, Fc)
end);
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
            xaire_simd_map2(Op, Ety, al_cdr(Xs), al_cdr(Ys), [R | Acc])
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
            xaire_simd_or_loop(Ety, al_cdr(Xs), al_cdr(Ys), [R | Acc])
    end.

%% Widens the n low lanes for `v.widen`: f32 bit patterns to f64 bit patterns, i32 lanes (already sign-wrapped) to i64.
xaire_simd_widen_loop(Sety, Dety, Xs, N, Acc) ->
    case ((N =< 0) orelse (Xs =:= nil orelse Xs =:= [])) of
        true -> lists:reverse(Acc);
        false ->
            xaire_simd_widen_loop(Sety, Dety, al_cdr(Xs), (N - 1), [case (Dety =:= "f64") of
    true -> xaire_simd_f64_to_lane("f64", xaire_simd_lane_to_f64(Sety, al_car(Xs)));
    false -> al_car(Xs)
end | Acc])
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
        false -> xaire_simd_take(al_cdr(Xs), (N - 1), [al_car(Xs) | Acc])
    end.

%% Applies `xaire-simd-lane-fma` element-wise across three SIMD lane lists for `v.fma`.
% -spec xaire_simd_map3(string(), xaae_any_list(), xaae_any_list(), xaae_any_list(), xaae_any_list()) -> xaae_any_list().
xaire_simd_map3(Ety, Xs, Ys, Zs, Acc) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse (Ys =:= nil orelse Ys =:= []) orelse (Zs =:= nil orelse Zs =:= [])) of
        true -> lists:reverse(Acc);
        false -> xaire_simd_map3(Ety, al_cdr(Xs), al_cdr(Ys), al_cdr(Zs), [xaire_simd_lane_fma(Ety, al_car(Xs), al_car(Ys), al_car(Zs)) | Acc])
    end.

%% Builds a lane list of length n filled with a single broadcast scalar value.
% -spec xaire_simd_bcast_loop(integer(), A, list(A)) -> list(A).
xaire_simd_bcast_loop(N, V, Acc) ->
    case (N =< 0) of
        true -> Acc;
        false -> xaire_simd_bcast_loop((N - 1), V, [V | Acc])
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
            xaire_simd_load_loop(Mem, Addr, Ety, Eb, al_wrap((I + 1)), N, [Raw | Acc])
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
            xaire_simd_movemask_loop(Ety, al_cdr(Elems), (Bit * 2), case al_truthy(Msb) of
    true -> (Acc + Bit);
    false -> Acc
end)
    end.

%% Verifies that a SIMD vector value matches an optional explicit `(vec ETY LANES)` type operand.
% -spec xaire_simd_vec_matches_mty_p(xaae_any_list(), any()) -> boolean().
xaire_simd_vec_matches_mty_p(V0, Mty) ->
    ((Mty =:= nil orelse Mty =:= []) orelse ((is_list(Mty) andalso Mty =/= []) andalso (al_car(Mty) =:= vec) andalso (al_nth(1, Mty) =:= al_nth(1, V0)) andalso (al_nth(2, Mty) == xaire_list_len(al_nth(2, V0))))).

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
    ((F =:= "avx2") orelse (F =:= "fma") orelse (F =:= "sse2") orelse (F =:= "sse4.2") orelse (F =:= "lzcnt") orelse (F =:= "tzcnt") orelse (F =:= "popcnt") orelse (F =:= "bmi1") orelse (F =:= "bmi2")).

%% Separates an optional leading `imm-type` operand from the remaining instruction operands.
% -spec xaire_extract_mty_and_rest(xaae_any_list(), any()) -> {any(), xaae_any_list()}.
xaire_extract_mty_and_rest(Args, DefaultTy) ->
    case ((is_list(Args) andalso Args =/= []) andalso (al_car(al_car(Args)) =:= 'imm-type')) of
        true -> [al_nth(1, al_car(Args)) | al_cdr(Args)];
        false -> [DefaultTy | Args]
    end.

%% Performs width- and representation-exact equality comparison for atomic `l.cas` (bitwise for floats, width-masked for ints).
% -spec xaire_cas_eq_p(any(), any(), any()) -> boolean().
xaire_cas_eq_p(Mty, Cur, Expv) ->
    case (Mty =:= "val") of
        true -> case (al_truthy(xaire_tag_head_p(Cur, 'xaire-href')) andalso al_truthy(xaire_tag_head_p(Expv, 'xaire-href'))) of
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
                (is_float(Fc_1) andalso is_float(Fe_1) andalso (xaire_f64_to_bits32(Fc_1) == xaire_f64_to_bits32(Fe_1)));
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

%% Executes AIR-L memory, heap allocation, tagging, atomic RMW/alignment, memcpy/memset (fuel-charged), and TC slot ops.
% -spec xaire_eval_l_mem(xaae_any_list(), xaae_any_list()) -> any().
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
    Blk = xaire_st_blk(St),
    Pc = xaire_st_pc(St),
    Env = xaire_st_env(St),
    Vt = al_nth(6, Fn),
    Dgen = xaire_st_dgen(St),
    Agen = xaire_st_agen(St),
    Asize = xaire_st_asize(St),
    Mem = xaire_st_mem(St),
    Hp = xaire_st_hp(St),
    Tc = xaire_st_tc(St),
    Chkf = xaire_st_chkf(St),
    Mdata = xaire_st_data(St),
    case ((Op =:= "l.alloc") orelse (Op =:= "l.alloc.fill")) of
        true -> Need = case (Op =:= "l.alloc.fill") of
            true -> 3;
            false -> 2
        end,
        case (xaire_list_len(Args) < Need) of
            true -> {values, nil, [trap, "arity", (Op ++ " missing args")]};
            false ->
                {values, Ok, Vals} = xaire_eval_ops_loop(Args, Env, Mdata, Vt, nil),
                case (Ok =:= nil orelse Ok =:= []) of
                    true -> {values, nil, Vals};
                    false ->
                        {values, Ok1, Sz} = xaire_req_int(al_nth(0, Vals), Op),
                        case (Ok1 =:= nil orelse Ok1 =:= []) of
                            true -> {values, nil, Sz};
                            false ->
                                {values, Ok2, Hdr} = xaire_req_int(al_nth(1, Vals), Op),
                                case (Ok2 =:= nil orelse Ok2 =:= []) of
                                    true -> {values, nil, Hdr};
                                    false -> case (Sz < 0) of
                                        true -> {values, nil, [trap, "bounds", "l.alloc negative size"]};
                                        false -> Asz = begin
                                            A = (al_div((Sz + 7), 8) * 8),
                                            case (A < 8) of
                                                true -> 8;
                                                false -> A
                                            end
                                        end,
                                        Words = al_div(Asz, 8),
                                        Fcost = case (Op =:= "l.alloc.fill") of
                                            true -> (1 + Words);
                                            false -> 1
                                        end,
                                        case ((xaire_st_fuel(St) - Fcost) < 0) of
                                            true -> {values, nil, [trap, "fuel", (Op ++ " fuel limit exhausted")]};
                                            false ->
                                                Base = Hp,
                                                Nhp = (Hp + Asz),
                                                M1 = xaire_mem_store(Mem, Base, "i64", xaire_mk_i64(Hdr)),
                                                M2 = case (Op =:= "l.alloc.fill") of
                                                    true -> xaire_alloc_fill_loop(M1, Base, 8, Asz, al_nth(2, Vals));
                                                    false -> M1
                                                end,
                                                Agen1 = case al_null(xaire_st_astk(St)) of
                                                    true -> Agen;
                                                    false -> xaire_record_alloc_gen(Agen, Base, 0, Asz, al_car(al_car(xaire_st_astk(St))))
                                                end,
                                                Asize1 = al_put(Asize, Base, Asz),
                                                Res = xaire_mk_ptr(Base),
                                                {values, Ok3, Nenv} = xaire_bind_dsts_loop(Dsts, [Res], Env, Facts, Chkf, Dgen, M2, al_nth(1, Fn)),
                                                case (Ok3 =:= nil orelse Ok3 =:= []) of
                                                    true -> {values, nil, Nenv};
                                                    false -> {values, true, xaire_st_with_mem(St, al_wrap((Pc + 1)), Nenv, Agen1, M2, Nhp, Tc, Fcost, Asize1)}
                                                end
                                        end
                                    end
                                end
                        end
                end
        end;
        false -> case (Op =:= "l.tag") of
            true -> case (xaire_list_len(Args) < 2) of
                true -> {values, nil, [trap, "arity", "l.tag expects 2 args"]};
                false ->
                    {values, Ok_1, Vals_1} = xaire_eval_ops_loop(Args, Env, Mdata, Vt, nil),
                    case (Ok_1 =:= nil orelse Ok_1 =:= []) of
                        true -> {values, nil, Vals_1};
                        false ->
                            {values, Okb, Addr} = xaire_base_addr(al_nth(0, Vals_1), Dgen, Agen),
                            case (Okb =:= nil orelse Okb =:= []) of
                                true -> {values, nil, Addr};
                                false ->
                                    Tg = xaire_unwrap_int(al_nth(1, Vals_1)),
                                    case ((Tg =:= nil orelse Tg =:= []) orelse (Tg < 0) orelse (Tg > 7)) of
                                        true -> {values, nil, [trap, "bounds", "l.tag invalid tag"]};
                                        false ->
                                            {values, Ok2_1, Nenv_1} = xaire_bind_dsts_loop(Dsts, [xaire_mk_href(Addr, Tg)], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                                            case (Ok2_1 =:= nil orelse Ok2_1 =:= []) of
                                                true -> {values, nil, Nenv_1};
                                                false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_1)}
                                            end
                                    end
                            end
                    end
            end;
            false -> case (Op =:= "l.addr") of
                true -> case (xaire_list_len(Args) < 1) of
                    true -> {values, nil, [trap, "arity", "l.addr expects 1 arg"]};
                    false ->
                        {values, Ok_2, Vals_2} = xaire_eval_ops_loop(Args, Env, Mdata, Vt, nil),
                        case (Ok_2 =:= nil orelse Ok_2 =:= []) of
                            true -> {values, nil, Vals_2};
                            false ->
                                V0 = al_nth(0, Vals_2),
                                {values, Okd, Dv} = xaire_deref(V0, Dgen),
                                case (Okd =:= nil orelse Okd =:= []) of
                                    true -> {values, nil, Dv};
                                    false ->
                                        Addr_1 = case al_truthy(xaire_tag_head_p(Dv, 'xaire-href')) of
                                            true -> al_nth(1, Dv);
                                            false -> case al_truthy(xaire_tag_head_p(Dv, 'xaire-ptr')) of
                                                true -> P = al_nth(1, Dv),
                                                (P - al_mod(P, 8));
                                                false -> case (Dv =:= nil orelse Dv =:= []) of
                                                    true -> 0;
                                                    false -> case al_truthy(xaire_fixnum_p(Dv)) of
                                                        true -> xaire_uwrap((Dv * 8), 64);
                                                        false -> 0
                                                    end
                                                end
                                            end
                                        end,
                                        {values, Ok2_2, Nenv_2} = xaire_bind_dsts_loop(Dsts, [xaire_mk_ptr(Addr_1)], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                                        case (Ok2_2 =:= nil orelse Ok2_2 =:= []) of
                                            true -> {values, nil, Nenv_2};
                                            false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_2)}
                                        end
                                end
                        end
                end;
                false -> case ((Op =:= "l.load") orelse (Op =:= "l.load.imm") orelse (Op =:= "l.load.vol") orelse (Op =:= "l.load.acq") orelse (Op =:= "l.load.sc")) of
                    true -> Mr = xaire_extract_mty_and_rest(Args, D0ty),
                    Mty = al_car(Mr),
                    Rem = al_cdr(Mr),
                    case (xaire_list_len(Rem) < 2) of
                        true -> {values, nil, [trap, "arity", (Op ++ " expects base and off")]};
                        false ->
                            {values, Ok_3, Vals_3} = xaire_eval_ops_loop(Rem, Env, Mdata, Vt, nil),
                            case (Ok_3 =:= nil orelse Ok_3 =:= []) of
                                true -> {values, nil, Vals_3};
                                false ->
                                    {values, Oko, Off} = xaire_req_int(al_nth(1, Vals_3), Op),
                                    case (Oko =:= nil orelse Oko =:= []) of
                                        true -> {values, nil, Off};
                                        false ->
                                            {values, Okh, Hres} = xaire_host_load_shortcut(Op, Mty, al_nth(0, Vals_3), Off, Dgen),
                                            case (Okh =:= err) of
                                                true -> {values, nil, Hres};
                                                false -> case (not (Okh =:= nil orelse Okh =:= [])) of
                                                    true -> {values, Ok2_3, Nenv_3} = xaire_bind_dsts_loop(Dsts, [Hres], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                                                    case (Ok2_3 =:= nil orelse Ok2_3 =:= []) of
                                                        true -> {values, nil, Nenv_3};
                                                        false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_3)}
                                                    end;
                                                    false -> {values, Okb_1, Baddr} = xaire_base_addr(al_nth(0, Vals_3), Dgen, Agen),
                                                    case (Okb_1 =:= nil orelse Okb_1 =:= []) of
                                                        true -> {values, nil, Baddr};
                                                        false ->
                                                            Eff = (Baddr + Off),
                                                            W = xaire_type_bytes(Mty),
                                                            IsAtom = ((Op =:= "l.load.acq") orelse (Op =:= "l.load.sc")),
                                                            {values, Okl, Eff1} = xaire_check_addr_live(Eff, Dgen, Agen),
                                                            case (Okl =:= nil orelse Okl =:= []) of
                                                                true -> {values, nil, Eff1};
                                                                false -> case (al_truthy(IsAtom) andalso (not (al_mod(Eff, W) == 0))) of
                                                                    true -> {values, nil, [trap, "bounds", (Op ++ ": unaligned atomic access")]};
                                                                    false -> Res_1 = xaire_mem_load(Mem, Eff, Mty),
                                                                    {values, Ok2_4, Nenv_4} = xaire_bind_dsts_loop(Dsts, [Res_1], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                                                                    case (Ok2_4 =:= nil orelse Ok2_4 =:= []) of
                                                                        true -> {values, nil, Nenv_4};
                                                                        false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_4)}
                                                                    end
                                                                end
                                                            end
                                                    end
                                                end
                                            end
                                    end
                            end
                    end;
                    false -> case ((Op =:= "l.store") orelse (Op =:= "l.store.rel") orelse (Op =:= "l.store.sc") orelse (Op =:= "l.store.wb")) of
                        true -> Mr_1 = xaire_extract_mty_and_rest(Args, case (Op =:= "l.store.wb") of
    true -> "val";
    false -> nil
end),
                        Mty0 = al_car(Mr_1),
                        Rem_1 = al_cdr(Mr_1),
                        case (xaire_list_len(Rem_1) < 3) of
                            true -> {values, nil, [trap, "arity", (Op ++ " expects base, off, val")]};
                            false ->
                                {values, Ok_4, Vals_4} = xaire_eval_ops_loop(Rem_1, Env, Mdata, Vt, nil),
                                case (Ok_4 =:= nil orelse Ok_4 =:= []) of
                                    true -> {values, nil, Vals_4};
                                    false ->
                                        Mty_1 = case (Mty0 =:= nil orelse Mty0 =:= []) of
                                            true -> xaire_op_val_type(al_nth(2, Rem_1), Vt);
                                            false -> Mty0
                                        end,
                                        {values, Okb_2, Baddr_1} = xaire_base_addr(al_nth(0, Vals_4), Dgen, Agen),
                                        case (Okb_2 =:= nil orelse Okb_2 =:= []) of
                                            true -> {values, nil, Baddr_1};
                                            false ->
                                                {values, Oko_1, Off_1} = xaire_req_int(al_nth(1, Vals_4), Op),
                                                case (Oko_1 =:= nil orelse Oko_1 =:= []) of
                                                    true -> {values, nil, Off_1};
                                                    false ->
                                                        Eff_1 = (Baddr_1 + Off_1),
                                                        W_1 = xaire_type_bytes(Mty_1),
                                                        IsAtom_1 = ((Op =:= "l.store.rel") orelse (Op =:= "l.store.sc")),
                                                        {values, Okl_1, Eff1_1} = xaire_check_addr_live(Eff_1, Dgen, Agen),
                                                        case (Okl_1 =:= nil orelse Okl_1 =:= []) of
                                                            true -> {values, nil, Eff1_1};
                                                            false -> case (al_truthy(IsAtom_1) andalso (not (al_mod(Eff_1, W_1) == 0))) of
                                                                true -> {values, nil, [trap, "bounds", (Op ++ ": unaligned atomic access")]};
                                                                false -> {values, Oks, Nm} = xaire_mem_store_safe(Mem, Eff_1, Mty_1, al_nth(2, Vals_4), Op),
                                                                case (Oks =:= nil orelse Oks =:= []) of
                                                                    true -> {values, nil, Nm};
                                                                    false -> {values, true, xaire_st_with_mem(St, al_wrap((Pc + 1)), Env, Agen, Nm, Hp, Tc, 1, Asize)}
                                                                end
                                                            end
                                                        end
                                                end
                                        end
                                end
                        end;
                        false -> case (Op =:= "l.loadx") of
                            true -> Mr_2 = xaire_extract_mty_and_rest(Args, D0ty),
                            Mty_2 = al_car(Mr_2),
                            Rem_2 = al_cdr(Mr_2),
                            case (xaire_list_len(Rem_2) < 2) of
                                true -> {values, nil, [trap, "arity", "l.loadx expects base and idx"]};
                                false ->
                                    {values, Ok_5, Vals_5} = xaire_eval_ops_loop(Rem_2, Env, Mdata, Vt, nil),
                                    case (Ok_5 =:= nil orelse Ok_5 =:= []) of
                                        true -> {values, nil, Vals_5};
                                        false ->
                                            {values, Oki, Idx} = xaire_req_int(al_nth(1, Vals_5), Op),
                                            case (Oki =:= nil orelse Oki =:= []) of
                                                true -> {values, nil, Idx};
                                                false ->
                                                    Scale = case (xaire_list_len(Vals_5) >= 3) of
                                                        true -> xaire_unwrap_int(al_nth(2, Vals_5));
                                                        false -> 8
                                                    end,
                                                    Disp = case (xaire_list_len(Vals_5) >= 4) of
                                                        true -> xaire_unwrap_int(al_nth(3, Vals_5));
                                                        false -> 0
                                                    end,
                                                    case ((Scale =:= nil orelse Scale =:= []) orelse (Disp =:= nil orelse Disp =:= [])) of
                                                        true -> {values, nil, [trap, "type", "l.loadx scale/disp must be integer"]};
                                                        false ->
                                                            {values, Okh_1, Hres_1} = xaire_host_loadx_shortcut(al_nth(0, Vals_5), Idx, Scale, Disp, Mty_2, Dgen),
                                                            case (Okh_1 =:= err) of
                                                                true -> {values, nil, Hres_1};
                                                                false -> case (not (Okh_1 =:= nil orelse Okh_1 =:= [])) of
                                                                    true -> {values, Ok2_5, Nenv_5} = xaire_bind_dsts_loop(Dsts, [Hres_1], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                                                                    case (Ok2_5 =:= nil orelse Ok2_5 =:= []) of
                                                                        true -> {values, nil, Nenv_5};
                                                                        false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_5)}
                                                                    end;
                                                                    false -> {values, Okb_3, Baddr_2} = xaire_base_addr(al_nth(0, Vals_5), Dgen, Agen),
                                                                    case (Okb_3 =:= nil orelse Okb_3 =:= []) of
                                                                        true -> {values, nil, Baddr_2};
                                                                        false ->
                                                                            Eff_2 = (Baddr_2 + ((Idx * Scale) + Disp)),
                                                                            {values, Okl_2, Eff1_2} = xaire_check_addr_live(Eff_2, Dgen, Agen),
                                                                            case (Okl_2 =:= nil orelse Okl_2 =:= []) of
                                                                                true -> {values, nil, Eff1_2};
                                                                                false ->
                                                                                    Res_2 = xaire_mem_load(Mem, Eff_2, Mty_2),
                                                                                    {values, Ok2_6, Nenv_6} = xaire_bind_dsts_loop(Dsts, [Res_2], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                                                                                    case (Ok2_6 =:= nil orelse Ok2_6 =:= []) of
                                                                                        true -> {values, nil, Nenv_6};
                                                                                        false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_6)}
                                                                                    end
                                                                            end
                                                                    end
                                                                end
                                                            end
                                                    end
                                            end
                                    end
                            end;
                            false -> case (Op =:= "l.storex") of
                                true -> Mr_3 = xaire_extract_mty_and_rest(Args, nil),
                                Mty0_1 = al_car(Mr_3),
                                Rem_3 = al_cdr(Mr_3),
                                case (xaire_list_len(Rem_3) < 3) of
                                    true -> {values, nil, [trap, "arity", "l.storex expects base, idx, val"]};
                                    false ->
                                        {values, Ok_6, Vals_6} = xaire_eval_ops_loop(Rem_3, Env, Mdata, Vt, nil),
                                        case (Ok_6 =:= nil orelse Ok_6 =:= []) of
                                            true -> {values, nil, Vals_6};
                                            false ->
                                                {values, Okb_4, Baddr_3} = xaire_base_addr(al_nth(0, Vals_6), Dgen, Agen),
                                                case (Okb_4 =:= nil orelse Okb_4 =:= []) of
                                                    true -> {values, nil, Baddr_3};
                                                    false ->
                                                        {values, Oki_1, Idx_1} = xaire_req_int(al_nth(1, Vals_6), Op),
                                                        case (Oki_1 =:= nil orelse Oki_1 =:= []) of
                                                            true -> {values, nil, Idx_1};
                                                            false ->
                                                                Nvals = xaire_list_len(Vals_6),
                                                                Scale_1 = case (Nvals >= 4) of
                                                                    true -> xaire_unwrap_int(al_nth(2, Vals_6));
                                                                    false -> 8
                                                                end,
                                                                Disp_1 = case (Nvals >= 5) of
                                                                    true -> xaire_unwrap_int(al_nth(3, Vals_6));
                                                                    false -> 0
                                                                end,
                                                                Sval = al_car(lists:reverse(Vals_6)),
                                                                Mty_3 = case (Mty0_1 =:= nil orelse Mty0_1 =:= []) of
                                                                    true -> xaire_op_val_type(al_car(lists:reverse(Rem_3)), Vt);
                                                                    false -> Mty0_1
                                                                end,
                                                                case ((Scale_1 =:= nil orelse Scale_1 =:= []) orelse (Disp_1 =:= nil orelse Disp_1 =:= [])) of
                                                                    true -> {values, nil, [trap, "type", "l.storex scale/disp must be integer"]};
                                                                    false ->
                                                                        Eff_3 = (Baddr_3 + ((Idx_1 * Scale_1) + Disp_1)),
                                                                        {values, Okl_3, Eff1_3} = xaire_check_addr_live(Eff_3, Dgen, Agen),
                                                                        case (Okl_3 =:= nil orelse Okl_3 =:= []) of
                                                                            true -> {values, nil, Eff1_3};
                                                                            false ->
                                                                                {values, Oks_1, Nm_1} = xaire_mem_store_safe(Mem, Eff_3, Mty_3, Sval, Op),
                                                                                case (Oks_1 =:= nil orelse Oks_1 =:= []) of
                                                                                    true -> {values, nil, Nm_1};
                                                                                    false -> {values, true, xaire_st_with_mem(St, al_wrap((Pc + 1)), Env, Agen, Nm_1, Hp, Tc, 1, Asize)}
                                                                                end
                                                                        end
                                                                end
                                                        end
                                                end
                                        end
                                end;
                                false -> case (Op =:= "l.cas") of
                                    true -> Mr_4 = xaire_extract_mty_and_rest(Args, D0ty),
                                    Mty_4 = al_car(Mr_4),
                                    Rem_4 = al_cdr(Mr_4),
                                    case (xaire_list_len(Rem_4) < 4) of
                                        true -> {values, nil, [trap, "arity", "l.cas expects base, off, old, new"]};
                                        false ->
                                            {values, Ok_7, Vals_7} = xaire_eval_ops_loop(Rem_4, Env, Mdata, Vt, nil),
                                            case (Ok_7 =:= nil orelse Ok_7 =:= []) of
                                                true -> {values, nil, Vals_7};
                                                false ->
                                                    {values, Okb_5, Baddr_4} = xaire_base_addr(al_nth(0, Vals_7), Dgen, Agen),
                                                    case (Okb_5 =:= nil orelse Okb_5 =:= []) of
                                                        true -> {values, nil, Baddr_4};
                                                        false ->
                                                            {values, Oko_2, Off_2} = xaire_req_int(al_nth(1, Vals_7), Op),
                                                            case (Oko_2 =:= nil orelse Oko_2 =:= []) of
                                                                true -> {values, nil, Off_2};
                                                                false ->
                                                                    Eff_4 = (Baddr_4 + Off_2),
                                                                    W_2 = xaire_type_bytes(Mty_4),
                                                                    {values, Okl_4, Eff1_4} = xaire_check_addr_live(Eff_4, Dgen, Agen),
                                                                    case (Okl_4 =:= nil orelse Okl_4 =:= []) of
                                                                        true -> {values, nil, Eff1_4};
                                                                        false -> case (not (al_mod(Eff_4, W_2) == 0)) of
                                                                            true -> {values, nil, [trap, "bounds", "l.cas: unaligned atomic access"]};
                                                                            false -> Cur = xaire_mem_load(Mem, Eff_4, Mty_4),
                                                                            Expv = al_nth(2, Vals_7),
                                                                            Newv = al_nth(3, Vals_7),
                                                                            Eqp = xaire_cas_eq_p(Mty_4, Cur, Expv),
                                                                            {values, Oks_2, Nm_2} = case al_truthy(Eqp) of
                                                                                true -> xaire_mem_store_safe(Mem, Eff_4, Mty_4, Newv, Op);
                                                                                false -> {values, true, Mem}
                                                                            end,
                                                                            case (Oks_2 =:= nil orelse Oks_2 =:= []) of
                                                                                true -> {values, nil, Nm_2};
                                                                                false ->
                                                                                    Res_3 = case (xaire_list_len(Dsts) == 2) of
                                                                                        true -> [Cur, xaire_mk_b1(Eqp)];
                                                                                        false -> [Cur]
                                                                                    end,
                                                                                    {values, Ok2_7, Nenv_7} = xaire_bind_dsts_loop(Dsts, Res_3, Env, Facts, Chkf, Dgen, Nm_2, al_nth(1, Fn)),
                                                                                    case (Ok2_7 =:= nil orelse Ok2_7 =:= []) of
                                                                                        true -> {values, nil, Nenv_7};
                                                                                        false -> {values, true, xaire_st_with_mem(St, al_wrap((Pc + 1)), Nenv_7, Agen, Nm_2, Hp, Tc, 1, Asize)}
                                                                                    end
                                                                            end
                                                                        end
                                                                    end
                                                            end
                                                    end
                                            end
                                    end;
                                    false -> case ((Op =:= "l.xchg") orelse (Op =:= "l.xadd")) of
                                        true -> Mr_5 = xaire_extract_mty_and_rest(Args, D0ty),
                                        Mty_5 = al_car(Mr_5),
                                        Rem_5 = al_cdr(Mr_5),
                                        case (xaire_list_len(Rem_5) < 3) of
                                            true -> {values, nil, [trap, "arity", (Op ++ " expects base, off, val")]};
                                            false ->
                                                {values, Ok_8, Vals_8} = xaire_eval_ops_loop(Rem_5, Env, Mdata, Vt, nil),
                                                case (Ok_8 =:= nil orelse Ok_8 =:= []) of
                                                    true -> {values, nil, Vals_8};
                                                    false ->
                                                        {values, Okb_6, Baddr_5} = xaire_base_addr(al_nth(0, Vals_8), Dgen, Agen),
                                                        case (Okb_6 =:= nil orelse Okb_6 =:= []) of
                                                            true -> {values, nil, Baddr_5};
                                                            false ->
                                                                {values, Oko_3, Off_3} = xaire_req_int(al_nth(1, Vals_8), Op),
                                                                case (Oko_3 =:= nil orelse Oko_3 =:= []) of
                                                                    true -> {values, nil, Off_3};
                                                                    false ->
                                                                        Eff_5 = (Baddr_5 + Off_3),
                                                                        W_3 = xaire_type_bytes(Mty_5),
                                                                        {values, Okl_5, Eff1_5} = xaire_check_addr_live(Eff_5, Dgen, Agen),
                                                                        case (Okl_5 =:= nil orelse Okl_5 =:= []) of
                                                                            true -> {values, nil, Eff1_5};
                                                                            false -> case (not (al_mod(Eff_5, W_3) == 0)) of
                                                                                true -> {values, nil, [trap, "bounds", (Op ++ ": unaligned atomic access")]};
                                                                                false -> case (Op =:= "l.xchg") of
                                                                                    true -> Cur_1 = xaire_mem_load(Mem, Eff_5, Mty_5),
                                                                                    Arg = al_nth(2, Vals_8),
                                                                                    {values, Oks_3, Nm_3} = xaire_mem_store_safe(Mem, Eff_5, Mty_5, Arg, Op),
                                                                                    case (Oks_3 =:= nil orelse Oks_3 =:= []) of
                                                                                        true -> {values, nil, Nm_3};
                                                                                        false ->
                                                                                            {values, Ok2_8, Nenv_8} = xaire_bind_dsts_loop(Dsts, [Cur_1], Env, Facts, Chkf, Dgen, Nm_3, al_nth(1, Fn)),
                                                                                            case (Ok2_8 =:= nil orelse Ok2_8 =:= []) of
                                                                                                true -> {values, nil, Nenv_8};
                                                                                                false -> {values, true, xaire_st_with_mem(St, al_wrap((Pc + 1)), Nenv_8, Agen, Nm_3, Hp, Tc, 1, Asize)}
                                                                                            end
                                                                                    end;
                                                                                    false -> Cur_2 = xaire_mem_load(Mem, Eff_5, Mty_5),
                                                                                    Arg_1 = al_nth(2, Vals_8),
                                                                                    {values, Oka, Ia} = xaire_req_int(Arg_1, Op),
                                                                                    case (Oka =:= nil orelse Oka =:= []) of
                                                                                        true -> {values, nil, Ia};
                                                                                        false ->
                                                                                            Ic = xaire_unwrap_int(Cur_2),
                                                                                            Newv_1 = xaire_mk_int_typed((case is_number(Ic) of
    true -> Ic;
    false -> 0
end + Ia), Mty_5),
                                                                                            {values, Oks_4, Nm_4} = xaire_mem_store_safe(Mem, Eff_5, Mty_5, Newv_1, Op),
                                                                                            case (Oks_4 =:= nil orelse Oks_4 =:= []) of
                                                                                                true -> {values, nil, Nm_4};
                                                                                                false ->
                                                                                                    {values, Ok2_9, Nenv_9} = xaire_bind_dsts_loop(Dsts, [Cur_2], Env, Facts, Chkf, Dgen, Nm_4, al_nth(1, Fn)),
                                                                                                    case (Ok2_9 =:= nil orelse Ok2_9 =:= []) of
                                                                                                        true -> {values, nil, Nenv_9};
                                                                                                        false -> {values, true, xaire_st_with_mem(St, al_wrap((Pc + 1)), Nenv_9, Agen, Nm_4, Hp, Tc, 1, Asize)}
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
                                        false -> case (Op =:= "l.memcpy") of
                                            true -> case (xaire_list_len(Args) < 3) of
                                                true -> {values, nil, [trap, "arity", "l.memcpy expects 3 args"]};
                                                false ->
                                                    {values, Ok_9, Vals_9} = xaire_eval_ops_loop(Args, Env, Mdata, Vt, nil),
                                                    case (Ok_9 =:= nil orelse Ok_9 =:= []) of
                                                        true -> {values, nil, Vals_9};
                                                        false ->
                                                            {values, Ok1_1, Daddr} = xaire_base_addr(al_nth(0, Vals_9), Dgen, Agen),
                                                            case (Ok1_1 =:= nil orelse Ok1_1 =:= []) of
                                                                true -> {values, nil, Daddr};
                                                                false ->
                                                                    {values, Ok2_10, Saddr} = xaire_base_addr(al_nth(1, Vals_9), Dgen, Agen),
                                                                    case (Ok2_10 =:= nil orelse Ok2_10 =:= []) of
                                                                        true -> {values, nil, Saddr};
                                                                        false ->
                                                                            {values, Okn, N} = xaire_req_int(al_nth(2, Vals_9), Op),
                                                                            case (Okn =:= nil orelse Okn =:= []) of
                                                                                true -> {values, nil, N};
                                                                                false -> case (N < 0) of
                                                                                    true -> {values, nil, [trap, "bounds", "l.memcpy negative length"]};
                                                                                    false -> case ((xaire_st_fuel(St) - (1 + N)) < 0) of
                                                                                        true -> {values, nil, [trap, "fuel", "l.memcpy fuel limit exhausted"]};
                                                                                        false -> Nm_5 = xaire_memcpy(Mem, Daddr, Saddr, N),
                                                                                        {values, true, xaire_st_with_mem(St, al_wrap((Pc + 1)), Env, Agen, Nm_5, Hp, Tc, (1 + N), Asize)}
                                                                                    end
                                                                                end
                                                                            end
                                                                    end
                                                            end
                                                    end
                                            end;
                                            false -> case (Op =:= "l.memset") of
                                                true -> case (xaire_list_len(Args) < 3) of
                                                    true -> {values, nil, [trap, "arity", "l.memset expects 3 args"]};
                                                    false ->
                                                        {values, Ok_10, Vals_10} = xaire_eval_ops_loop(Args, Env, Mdata, Vt, nil),
                                                        case (Ok_10 =:= nil orelse Ok_10 =:= []) of
                                                            true -> {values, nil, Vals_10};
                                                            false ->
                                                                {values, Ok1_2, Daddr_1} = xaire_base_addr(al_nth(0, Vals_10), Dgen, Agen),
                                                                case (Ok1_2 =:= nil orelse Ok1_2 =:= []) of
                                                                    true -> {values, nil, Daddr_1};
                                                                    false ->
                                                                        {values, Okb_7, Bv} = xaire_req_int(al_nth(1, Vals_10), Op),
                                                                        case (Okb_7 =:= nil orelse Okb_7 =:= []) of
                                                                            true -> {values, nil, Bv};
                                                                            false ->
                                                                                {values, Okn_1, N_1} = xaire_req_int(al_nth(2, Vals_10), Op),
                                                                                case (Okn_1 =:= nil orelse Okn_1 =:= []) of
                                                                                    true -> {values, nil, N_1};
                                                                                    false -> case (N_1 < 0) of
                                                                                        true -> {values, nil, [trap, "bounds", "l.memset negative length"]};
                                                                                        false -> case ((xaire_st_fuel(St) - (1 + N_1)) < 0) of
                                                                                            true -> {values, nil, [trap, "fuel", "l.memset fuel limit exhausted"]};
                                                                                            false -> Nm_6 = xaire_memset_loop(Mem, Daddr_1, Bv, 0, N_1),
                                                                                            {values, true, xaire_st_with_mem(St, al_wrap((Pc + 1)), Env, Agen, Nm_6, Hp, Tc, (1 + N_1), Asize)}
                                                                                        end
                                                                                    end
                                                                                end
                                                                        end
                                                                end
                                                        end
                                                end;
                                                false -> case (Op =:= "l.tc.load") of
                                                    true -> Mr_6 = xaire_extract_mty_and_rest(Args, D0ty),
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
                                                        true -> {values, nil, [trap, "user", ("unknown TC slot: " ++ Sname)]};
                                                        false -> case ((not (Nrem == 1)) andalso (not (Nrem == 2))) of
                                                            true -> {values, nil, [trap, "arity", "l.tc.load expects slot [idx]"]};
                                                            false -> {values, Ok_11, Ivals} = xaire_eval_ops_loop(al_cdr(Rem_6), Env, Mdata, Vt, nil),
                                                            case (Ok_11 =:= nil orelse Ok_11 =:= []) of
                                                                true -> {values, nil, Ivals};
                                                                false ->
                                                                    {values, Oki_2, Idx_2} = case (is_list(Ivals) andalso Ivals =/= []) of
                                                                        true -> xaire_req_int(al_car(Ivals), Op);
                                                                        false -> {values, true, 0}
                                                                    end,
                                                                    case (Oki_2 =:= nil orelse Oki_2 =:= []) of
                                                                        true -> {values, nil, Idx_2};
                                                                        false -> case ((is_list(Ivals) andalso Ivals =/= []) andalso ((Idx_2 < 0) orelse (Idx_2 >= Qw))) of
                                                                            true -> {values, nil, [trap, "bounds", ("l.tc.load index out of bounds for " ++ Sname)]};
                                                                            false -> Key = (al_nth(0, Sinfo) + (Idx_2 * 8)),
                                                                            RawV = maps:get(Key, Tc, nil),
                                                                            Res_4 = case (not (RawV =:= nil orelse RawV =:= [])) of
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
                                                                            {values, Ok2_11, Nenv_10} = xaire_bind_dsts_loop(Dsts, [Res_4], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                                                                            case (Ok2_11 =:= nil orelse Ok2_11 =:= []) of
                                                                                true -> {values, nil, Nenv_10};
                                                                                false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_10)}
                                                                            end
                                                                        end
                                                                    end
                                                            end
                                                        end
                                                    end;
                                                    false -> case (Op =:= "l.tc.store") of
                                                        true -> Mr_7 = xaire_extract_mty_and_rest(Args, nil),
                                                        Rem_7 = al_cdr(Mr_7),
                                                        Sname_1 = case ((is_list(Rem_7) andalso Rem_7 =/= []) andalso al_pairp(al_car(Rem_7))) of
                                                            true -> al_nth(1, al_car(Rem_7));
                                                            false -> ""
                                                        end,
                                                        Sinfo_1 = xaire_tc_slot_info(Sname_1),
                                                        Qw_1 = xaire_tc_slot_qwords(Sname_1),
                                                        case (Sinfo_1 =:= nil orelse Sinfo_1 =:= []) of
                                                            true -> {values, nil, [trap, "user", ("unknown TC slot: " ++ Sname_1)]};
                                                            false ->
                                                                {values, Ok_12, Vals_11} = xaire_eval_ops_loop(al_cdr(Rem_7), Env, Mdata, Vt, nil),
                                                                case (Ok_12 =:= nil orelse Ok_12 =:= []) of
                                                                    true -> {values, nil, Vals_11};
                                                                    false -> case ((xaire_list_len(Vals_11) < 1) orelse (xaire_list_len(Vals_11) > 2)) of
                                                                        true -> {values, nil, [trap, "arity", "l.tc.store expects slot [idx] val"]};
                                                                        false -> {values, Oki_3, Idx_3} = case (xaire_list_len(Vals_11) == 2) of
                                                                            true -> xaire_req_int(al_nth(0, Vals_11), Op);
                                                                            false -> {values, true, 0}
                                                                        end,
                                                                        case (Oki_3 =:= nil orelse Oki_3 =:= []) of
                                                                            true -> {values, nil, Idx_3};
                                                                            false -> case ((xaire_list_len(Vals_11) == 2) andalso ((Idx_3 < 0) orelse (Idx_3 >= Qw_1))) of
                                                                                true -> {values, nil, [trap, "bounds", ("l.tc.store index out of bounds for " ++ Sname_1)]};
                                                                                false -> Sv = case (xaire_list_len(Vals_11) == 2) of
                                                                                    true -> al_nth(1, Vals_11);
                                                                                    false -> al_nth(0, Vals_11)
                                                                                end,
                                                                                Key_1 = (al_nth(0, Sinfo_1) + (Idx_3 * 8)),
                                                                                Ntc = al_put(Tc, Key_1, Sv),
                                                                                {values, true, xaire_st_with_mem(St, al_wrap((Pc + 1)), Env, Agen, Mem, Hp, Ntc, 1, Asize)}
                                                                            end
                                                                        end
                                                                    end
                                                                end
                                                        end;
                                                        false -> {values, nil, [trap, "user", ("unhandled mem op " ++ Op)]}
                                                    end
                                                end
                                            end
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

%% Initializes payload slots (from offset 8 to limit) of an `l.alloc.fill` allocation with a repeated fill value.
% -spec xaire_alloc_fill_loop(xaae_mem_map(), any(), any(), any(), any()) -> xaae_mem_map().
xaire_alloc_fill_loop(Mem, Base, Off, Limit, V) ->
    case (Off >= Limit) of
        true -> Mem;
        false -> xaire_alloc_fill_loop(xaire_mem_store(Mem, (Base + Off), "val", V), Base, (Off + 8), Limit, V)
    end.

%% Executes AIR-L SIMD vector instructions (`v.load`, `v.store`, `v.broadcast`, `v.add`, `v.mul`, `v.fma`,
%% `v.cmpeq`, `v.movemask`, `v.reduce`, `v.or`, `v.widen`, `v.extract`, and the no-op `v.zeroupper`).
% -spec xaire_eval_simd(xaae_any_list(), xaae_any_list()) -> any().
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
    Chkf = xaire_st_chkf(St),
    Mdata = xaire_st_data(St),
    case (Op =:= "v.load") of
        true -> Mr = xaire_extract_mty_and_rest(Args, D0ty),
        Vty = al_car(Mr),
        Rem = al_cdr(Mr),
        case ((not ((is_list(Vty) andalso Vty =/= []) andalso (al_car(Vty) =:= vec))) orelse (xaire_list_len(Rem) < 2)) of
            true -> {values, nil, [trap, "type", "v.load invalid vector type or args"]};
            false ->
                Ety = al_nth(1, Vty),
                Lanes = al_nth(2, Vty),
                Eb = xaire_type_bytes(Ety),
                {values, Ok, Vals} = xaire_eval_ops_loop(Rem, Env, Mdata, Vt, nil),
                case (Ok =:= nil orelse Ok =:= []) of
                    true -> {values, nil, Vals};
                    false ->
                        {values, Okb, Baddr} = xaire_base_addr(al_nth(0, Vals), Dgen, Agen),
                        case (Okb =:= nil orelse Okb =:= []) of
                            true -> {values, nil, Baddr};
                            false ->
                                {values, Oko, Off} = xaire_req_int(al_nth(1, Vals), Op),
                                case (Oko =:= nil orelse Oko =:= []) of
                                    true -> {values, nil, Off};
                                    false ->
                                        Eff = (Baddr + Off),
                                        {values, Okl, Eff1} = xaire_check_addr_live(Eff, Dgen, Agen),
                                        case (Okl =:= nil orelse Okl =:= []) of
                                            true -> {values, nil, Eff1};
                                            false ->
                                                Elems = xaire_simd_load_loop(Mem, Eff, Ety, Eb, 0, Lanes, nil),
                                                Res = xaire_mk_vec(Ety, Elems),
                                                {values, Ok2, Nenv} = xaire_bind_dsts_loop(Dsts, [Res], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                                                case (Ok2 =:= nil orelse Ok2 =:= []) of
                                                    true -> {values, nil, Nenv};
                                                    false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv)}
                                                end
                                        end
                                end
                        end
                end
        end;
        false -> case (Op =:= "v.store") of
            true -> Mr_1 = xaire_extract_mty_and_rest(Args, nil),
            Rem_1 = al_cdr(Mr_1),
            case (xaire_list_len(Rem_1) < 3) of
                true -> {values, nil, [trap, "arity", "v.store expects base, off, vec"]};
                false ->
                    {values, Ok_1, Vals_1} = xaire_eval_ops_loop(Rem_1, Env, Mdata, Vt, nil),
                    case (Ok_1 =:= nil orelse Ok_1 =:= []) of
                        true -> {values, nil, Vals_1};
                        false -> case (not al_truthy(xaire_tag_head_p(al_nth(2, Vals_1), 'xaire-vec'))) of
                            true -> {values, nil, [trap, "type", "v.store expects vector value"]};
                            false -> {values, Okb_1, Baddr_1} = xaire_base_addr(al_nth(0, Vals_1), Dgen, Agen),
                            case (Okb_1 =:= nil orelse Okb_1 =:= []) of
                                true -> {values, nil, Baddr_1};
                                false ->
                                    {values, Oko_1, Off_1} = xaire_req_int(al_nth(1, Vals_1), Op),
                                    case (Oko_1 =:= nil orelse Oko_1 =:= []) of
                                        true -> {values, nil, Off_1};
                                        false ->
                                            Eff_1 = (Baddr_1 + Off_1),
                                            Vv = al_nth(2, Vals_1),
                                            Ety_1 = al_nth(1, Vv),
                                            Elems_1 = al_nth(2, Vv),
                                            {values, Okl_1, Eff1_1} = xaire_check_addr_live(Eff_1, Dgen, Agen),
                                            case (Okl_1 =:= nil orelse Okl_1 =:= []) of
                                                true -> {values, nil, Eff1_1};
                                                false ->
                                                    Nm = xaire_simd_store_loop(Mem, Eff_1, Ety_1, xaire_type_bytes(Ety_1), Elems_1, 0),
                                                    {values, true, xaire_st_with_mem(St, al_wrap((Pc + 1)), Env, Agen, Nm, al_nth(11, St), al_nth(12, St), 1, al_nth(20, St))}
                                            end
                                    end
                            end
                        end
                    end
            end;
            false -> case (Op =:= "v.broadcast") of
                true -> Mr_2 = xaire_extract_mty_and_rest(Args, D0ty),
                Vty_1 = al_car(Mr_2),
                Rem_2 = al_cdr(Mr_2),
                case ((not ((is_list(Vty_1) andalso Vty_1 =/= []) andalso (al_car(Vty_1) =:= vec))) orelse (xaire_list_len(Rem_2) < 1)) of
                    true -> {values, nil, [trap, "type", "v.broadcast invalid vector type or args"]};
                    false ->
                        Ety_2 = al_nth(1, Vty_1),
                        Lanes_1 = al_nth(2, Vty_1),
                        {values, Ok_2, Vals_2} = xaire_eval_ops_loop(Rem_2, Env, Mdata, Vt, nil),
                        case (Ok_2 =:= nil orelse Ok_2 =:= []) of
                            true -> {values, nil, Vals_2};
                            false -> case ((Ety_2 =:= "f64") orelse (Ety_2 =:= "f32")) of
                                true -> {values, Okf, Fv} = xaire_req_f64(al_nth(0, Vals_2), Op),
                                case (Okf =:= nil orelse Okf =:= []) of
                                    true -> {values, nil, Fv};
                                    false ->
                                        Sv = xaire_simd_f64_to_lane(Ety_2, case (Ety_2 =:= "f32") of
    true -> xaire_round_f32(Fv);
    false -> Fv
end),
                                        Res_1 = xaire_mk_vec(Ety_2, xaire_simd_bcast_loop(Lanes_1, Sv, nil)),
                                        {values, Ok2_1, Nenv_1} = xaire_bind_dsts_loop(Dsts, [Res_1], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                                        case (Ok2_1 =:= nil orelse Ok2_1 =:= []) of
                                            true -> {values, nil, Nenv_1};
                                            false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_1)}
                                        end
                                end;
                                false -> {values, Oki, Iv} = xaire_req_int(al_nth(0, Vals_2), Op),
                                case (Oki =:= nil orelse Oki =:= []) of
                                    true -> {values, nil, Iv};
                                    false ->
                                        Sv_1 = xaire_int_wrap(Iv, xaire_type_bits(Ety_2)),
                                        Res_2 = xaire_mk_vec(Ety_2, xaire_simd_bcast_loop(Lanes_1, Sv_1, nil)),
                                        {values, Ok2_2, Nenv_2} = xaire_bind_dsts_loop(Dsts, [Res_2], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                                        case (Ok2_2 =:= nil orelse Ok2_2 =:= []) of
                                            true -> {values, nil, Nenv_2};
                                            false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_2)}
                                        end
                                end
                            end
                        end
                end;
                false -> case ((Op =:= "v.add") orelse (Op =:= "v.mul") orelse (Op =:= "v.cmpeq")) of
                    true -> case (xaire_list_len(Args) < 2) of
                        true -> {values, nil, [trap, "arity", (Op ++ " expects 2 vectors")]};
                        false ->
                            {values, Ok_3, Vals_3} = xaire_eval_ops_loop(Args, Env, Mdata, Vt, nil),
                            case (Ok_3 =:= nil orelse Ok_3 =:= []) of
                                true -> {values, nil, Vals_3};
                                false ->
                                    V0 = al_nth(0, Vals_3),
                                    V1 = al_nth(1, Vals_3),
                                    case ((not al_truthy(xaire_tag_head_p(V0, 'xaire-vec'))) orelse (not al_truthy(xaire_tag_head_p(V1, 'xaire-vec'))) orelse (not (al_nth(1, V0) =:= al_nth(1, V1))) orelse (not (xaire_list_len(al_nth(2, V0)) == xaire_list_len(al_nth(2, V1))))) of
                                        true -> {values, nil, [trap, "type", (Op ++ " expects matching xaire-vec operands")]};
                                        false ->
                                            Ety_3 = al_nth(1, V0),
                                            Res_3 = xaire_mk_vec(Ety_3, xaire_simd_map2(Op, Ety_3, al_nth(2, V0), al_nth(2, V1), nil)),
                                            {values, Ok2_3, Nenv_3} = xaire_bind_dsts_loop(Dsts, [Res_3], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                                            case (Ok2_3 =:= nil orelse Ok2_3 =:= []) of
                                                true -> {values, nil, Nenv_3};
                                                false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_3)}
                                            end
                                    end
                            end
                    end;
                    false -> case (Op =:= "v.fma") of
                        true -> case (xaire_list_len(Args) < 3) of
                            true -> {values, nil, [trap, "arity", "v.fma expects 3 vectors"]};
                            false ->
                                {values, Ok_4, Vals_4} = xaire_eval_ops_loop(Args, Env, Mdata, Vt, nil),
                                case (Ok_4 =:= nil orelse Ok_4 =:= []) of
                                    true -> {values, nil, Vals_4};
                                    false ->
                                        V0_1 = al_nth(0, Vals_4),
                                        V1_1 = al_nth(1, Vals_4),
                                        V2 = al_nth(2, Vals_4),
                                        case ((not al_truthy(xaire_tag_head_p(V0_1, 'xaire-vec'))) orelse (not al_truthy(xaire_tag_head_p(V1_1, 'xaire-vec'))) orelse (not al_truthy(xaire_tag_head_p(V2, 'xaire-vec'))) orelse (not (al_nth(1, V0_1) =:= al_nth(1, V1_1))) orelse (not (al_nth(1, V0_1) =:= al_nth(1, V2)))) of
                                            true -> {values, nil, [trap, "type", "v.fma expects matching xaire-vec operands"]};
                                            false ->
                                                Ety_4 = al_nth(1, V0_1),
                                                Res_4 = xaire_mk_vec(Ety_4, xaire_simd_map3(Ety_4, al_nth(2, V0_1), al_nth(2, V1_1), al_nth(2, V2), nil)),
                                                {values, Ok2_4, Nenv_4} = xaire_bind_dsts_loop(Dsts, [Res_4], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                                                case (Ok2_4 =:= nil orelse Ok2_4 =:= []) of
                                                    true -> {values, nil, Nenv_4};
                                                    false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_4)}
                                                end
                                        end
                                end
                        end;
                        false -> case (Op =:= "v.movemask") of
                            true -> HasTy = ((is_list(Args) andalso Args =/= []) andalso (al_car(al_car(Args)) =:= 'imm-type')),
                            Mty = case al_truthy(HasTy) of
                                true -> al_nth(1, al_car(Args));
                                false -> nil
                            end,
                            Rem_3 = case al_truthy(HasTy) of
                                true -> al_cdr(Args);
                                false -> Args
                            end,
                            case (not (xaire_list_len(Rem_3) == 1)) of
                                true -> {values, nil, [trap, "arity", "v.movemask expects exactly 1 vector"]};
                                false ->
                                    {values, Ok_5, Vals_5} = xaire_eval_ops_loop(Rem_3, Env, Mdata, Vt, nil),
                                    case (Ok_5 =:= nil orelse Ok_5 =:= []) of
                                        true -> {values, nil, Vals_5};
                                        false ->
                                            V0_2 = al_nth(0, Vals_5),
                                            case (not al_truthy(xaire_tag_head_p(V0_2, 'xaire-vec'))) of
                                                true -> {values, nil, [trap, "type", "v.movemask expects xaire-vec"]};
                                                false -> case (not al_truthy(xaire_simd_vec_matches_mty_p(V0_2, Mty))) of
                                                    true -> {values, nil, [trap, "type", "v.movemask operand mismatches imm-type"]};
                                                    false -> Mask = xaire_simd_movemask_loop(al_nth(1, V0_2), al_nth(2, V0_2), 1, 0),
                                                    {values, Ok2_5, Nenv_5} = xaire_bind_dsts_loop(Dsts, [xaire_mk_i64(Mask)], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                                                    case (Ok2_5 =:= nil orelse Ok2_5 =:= []) of
                                                        true -> {values, nil, Nenv_5};
                                                        false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_5)}
                                                    end
                                                end
                                            end
                                    end
                            end;
                            false -> case (Op =:= "v.reduce") of
                                true -> HasRop = ((is_list(Args) andalso Args =/= []) andalso (al_car(al_car(Args)) =:= 'imm-sym')),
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
                                    true -> {values, nil, [trap, "arity", "v.reduce expects exactly 1 vector"]};
                                    false ->
                                        {values, Ok_6, Vals_6} = xaire_eval_ops_loop(Rem_4, Env, Mdata, Vt, nil),
                                        case (Ok_6 =:= nil orelse Ok_6 =:= []) of
                                            true -> {values, nil, Vals_6};
                                            false ->
                                                V0_3 = al_nth(0, Vals_6),
                                                case ((not al_truthy(xaire_tag_head_p(V0_3, 'xaire-vec'))) orelse al_null(al_nth(2, V0_3))) of
                                                    true -> {values, nil, [trap, "type", "v.reduce expects non-empty xaire-vec"]};
                                                    false -> case (not al_truthy(xaire_simd_vec_matches_mty_p(V0_3, Mty_1))) of
                                                        true -> {values, nil, [trap, "type", "v.reduce operand mismatches imm-type"]};
                                                        false -> Ety_5 = al_nth(1, V0_3),
                                                        Es = al_nth(2, V0_3),
                                                        IsFl = ((Ety_5 =:= "f64") orelse (Ety_5 =:= "f32")),
                                                        case (not al_truthy(xaire_simd_reduce_op_ok_p(Rop, IsFl))) of
                                                            true -> {values, nil, [trap, "type", ("v.reduce invalid reduction op " ++ Rop)]};
                                                            false ->
                                                                Init = case al_truthy(IsFl) of
                                                                    true -> xaire_simd_lane_to_f64(Ety_5, al_car(Es));
                                                                    false -> al_car(Es)
                                                                end,
                                                                Red = xaire_simd_reduce_loop(Rop, Ety_5, al_cdr(Es), Init),
                                                                Res_5 = case al_truthy(IsFl) of
                                                                    true -> xaire_mk_f64(Red);
                                                                    false -> xaire_mk_int_typed(Red, Ety_5)
                                                                end,
                                                                {values, Ok2_6, Nenv_6} = xaire_bind_dsts_loop(Dsts, [Res_5], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                                                                case (Ok2_6 =:= nil orelse Ok2_6 =:= []) of
                                                                    true -> {values, nil, Nenv_6};
                                                                    false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_6)}
                                                                end
                                                        end
                                                    end
                                                end
                                        end
                                end;
                                false -> case (Op =:= "v.or") of
                                    true -> case (xaire_list_len(Args) < 2) of
                                        true -> {values, nil, [trap, "arity", "v.or expects 2 vectors"]};
                                        false ->
                                            {values, Ok_7, Vals_7} = xaire_eval_ops_loop(Args, Env, Mdata, Vt, nil),
                                            case (Ok_7 =:= nil orelse Ok_7 =:= []) of
                                                true -> {values, nil, Vals_7};
                                                false ->
                                                    V0_4 = al_nth(0, Vals_7),
                                                    V1_2 = al_nth(1, Vals_7),
                                                    case ((not al_truthy(xaire_tag_head_p(V0_4, 'xaire-vec'))) orelse (not al_truthy(xaire_tag_head_p(V1_2, 'xaire-vec'))) orelse (not (al_nth(1, V0_4) =:= al_nth(1, V1_2))) orelse (not (xaire_list_len(al_nth(2, V0_4)) == xaire_list_len(al_nth(2, V1_2))))) of
                                                        true -> {values, nil, [trap, "type", "v.or expects matching xaire-vec operands"]};
                                                        false ->
                                                            Ety_6 = al_nth(1, V0_4),
                                                            Res_6 = xaire_mk_vec(Ety_6, xaire_simd_or_loop(Ety_6, al_nth(2, V0_4), al_nth(2, V1_2), nil)),
                                                            {values, Ok2_7, Nenv_7} = xaire_bind_dsts_loop(Dsts, [Res_6], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                                                            case (Ok2_7 =:= nil orelse Ok2_7 =:= []) of
                                                                true -> {values, nil, Nenv_7};
                                                                false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_7)}
                                                            end
                                                    end
                                            end
                                    end;
                                    false -> case (Op =:= "v.widen") of
                                        true -> Mr_3 = xaire_extract_mty_and_rest(Args, D0ty),
                                        Vty_2 = al_car(Mr_3),
                                        Rem_5 = al_cdr(Mr_3),
                                        case ((not ((is_list(Vty_2) andalso Vty_2 =/= []) andalso (al_car(Vty_2) =:= vec))) orelse (not (xaire_list_len(Rem_5) == 1))) of
                                            true -> {values, nil, [trap, "type", "v.widen invalid vector type or args"]};
                                            false ->
                                                {values, Ok_8, Vals_8} = xaire_eval_ops_loop(Rem_5, Env, Mdata, Vt, nil),
                                                case (Ok_8 =:= nil orelse Ok_8 =:= []) of
                                                    true -> {values, nil, Vals_8};
                                                    false ->
                                                        V0_5 = al_nth(0, Vals_8),
                                                        case ((not al_truthy(xaire_tag_head_p(V0_5, 'xaire-vec'))) orelse (xaire_list_len(al_nth(2, V0_5)) < al_nth(2, Vty_2))) of
                                                            true -> {values, nil, [trap, "type", "v.widen expects a xaire-vec with enough lanes"]};
                                                            false ->
                                                                Res_7 = xaire_mk_vec(al_nth(1, Vty_2), xaire_simd_widen_loop(al_nth(1, V0_5), al_nth(1, Vty_2), al_nth(2, V0_5), al_nth(2, Vty_2), nil)),
                                                                {values, Ok2_8, Nenv_8} = xaire_bind_dsts_loop(Dsts, [Res_7], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                                                                case (Ok2_8 =:= nil orelse Ok2_8 =:= []) of
                                                                    true -> {values, nil, Nenv_8};
                                                                    false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_8)}
                                                                end
                                                        end
                                                end
                                        end;
                                        false -> case (Op =:= "v.extract") of
                                            true -> Mr_4 = xaire_extract_mty_and_rest(Args, D0ty),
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
                                                true -> {values, nil, [trap, "type", "v.extract expects a type, a vector and an immediate index"]};
                                                false ->
                                                    {values, Ok_9, Vals_9} = xaire_eval_ops_loop([al_car(Rem_6)], Env, Mdata, Vt, nil),
                                                    case (Ok_9 =:= nil orelse Ok_9 =:= []) of
                                                        true -> {values, nil, Vals_9};
                                                        false ->
                                                            V0_6 = al_nth(0, Vals_9),
                                                            Ety_7 = case al_truthy(xaire_tag_head_p(V0_6, 'xaire-vec')) of
                                                                true -> al_nth(1, V0_6);
                                                                false -> nil
                                                            end,
                                                            Es_1 = case (Ety_7 =:= nil orelse Ety_7 =:= []) of
                                                                true -> nil;
                                                                false -> al_nth(2, V0_6)
                                                            end,
                                                            VecP = ((is_list(Rty) andalso Rty =/= []) andalso (al_car(Rty) =:= vec)),
                                                            M = case al_truthy(VecP) of
                                                                true -> al_nth(2, Rty);
                                                                false -> 1
                                                            end,
                                                            First = (K * M),
                                                            case ((Ety_7 =:= nil orelse Ety_7 =:= []) orelse ((First + M) > xaire_list_len(Es_1))) of
                                                                true -> {values, nil, [trap, "type", "v.extract lane or part out of range"]};
                                                                false ->
                                                                    Part = xaire_simd_take(xaire_simd_drop(Es_1, First), M, nil),
                                                                    Lane = al_car(Part),
                                                                    Res_8 = case al_truthy(VecP) of
                                                                        true -> xaire_mk_vec(Ety_7, Part);
                                                                        false -> case ((Ety_7 =:= "f64") orelse (Ety_7 =:= "f32")) of
                                                                            true -> xaire_mk_f64(xaire_simd_lane_to_f64(Ety_7, Lane));
                                                                            false -> xaire_mk_int_typed(Lane, Ety_7)
                                                                        end
                                                                    end,
                                                                    {values, Ok2_9, Nenv_9} = xaire_bind_dsts_loop(Dsts, [Res_8], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                                                                    case (Ok2_9 =:= nil orelse Ok2_9 =:= []) of
                                                                        true -> {values, nil, Nenv_9};
                                                                        false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_9)}
                                                                    end
                                                            end
                                                    end
                                            end;
                                            false -> case (Op =:= "v.zeroupper") of
                                                true -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Env)};
                                                false -> {values, nil, [trap, "user", ("unknown simd op " ++ Op)]}
                                            end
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

%% Tests whether a dereferenced scrutinee matches a parsed `switch` / `h.case` key descriptor.
% -spec xaire_match_sw_key_p(any(), xaae_any_list()) -> boolean().
xaire_match_sw_key_p(V, Kdesc) ->
    Ktag = al_car(Kdesc),
    case (Ktag =:= 'k-int') of
        true -> Nv = xaire_unwrap_strict_int(V),
        (is_number(Nv) andalso (Nv == al_nth(1, Kdesc)));
        false -> case (Ktag =:= 'k-sym') of
            true -> ((not (V =:= nil orelse V =:= [])) andalso (not (V =:= true)) andalso is_atom(V) andalso (symbol_to_string(V) =:= al_nth(1, Kdesc)));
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
% -spec xaire_call_fills_results_p(xaae_any_list(), xaae_any_list()) -> boolean().
xaire_call_fills_results_p(CalleeFn, St) ->
    Ins = al_at(al_nth(3, xaire_st_blk(St)), xaire_st_pc(St)),
    Op = al_nth(2, Ins),
    Args = al_nth(3, Ins),
    Rname = case ((Op =:= "call.rt") andalso (is_list(Args) andalso Args =/= [])) of
        true -> al_nth(1, al_car(Args));
        false -> nil
    end,
    case (Op =:= "call.clo") of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> case (Op =:= "h.mv.call") of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> case (Rname =:= "rt_b_funcall") of AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3; _ -> case (Rname =:= "rt_b_apply") of AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4; _ -> case xaire_var_results_p(al_nth(7, CalleeFn)) of AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5; _ -> (xaire_list_len(al_nth(3, CalleeFn)) >= 1) end end end end end.

%% Removes any existing occurrence of guard kind `k` from a pending ret-guard list before move-to-front insertion.
xaire_rg_remove(K, Rgs, Acc) ->
    case (Rgs =:= nil orelse Rgs =:= []) of
        true -> lists:reverse(Acc);
        false -> case (K =:= al_car(Rgs)) of
            true -> xaire_rg_remove(K, al_cdr(Rgs), Acc);
            false -> xaire_rg_remove(K, al_cdr(Rgs), [al_car(Rgs) | Acc])
        end
    end.

%% Inserts guard kind `k` at the front of the active frame's pending ret-guard list (preserving inner-to-outer order).
xaire_rg_add(K, Rgs) ->
    case (K =:= nil orelse K =:= []) of
        true -> Rgs;
        false -> [K | xaire_rg_remove(K, Rgs, nil)]
    end.

%% Extracts the string kind from a terminator's `(attr ret-guard <kind>)` attribute, or nil when absent.
xaire_term_retguard(Attrs) ->
    case (Attrs =:= nil orelse Attrs =:= []) of
        true -> nil;
        false -> case (al_pairp(al_car(Attrs)) andalso (xaire_ident_str(al_car(al_car(Attrs))) =:= "ret-guard") andalso al_pairp(al_cdr(al_car(Attrs)))) of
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
                    [['root-rg', nil, nil, nil, nil, -1, nil, nil, xaire_rg_add(Rg, al_nth(8, Fr))] | al_cdr(Cstk)];
                    false -> Fr_1 = al_car(Cstk),
                    [[al_nth(0, Fr_1), al_nth(1, Fr_1), al_nth(2, Fr_1), al_nth(3, Fr_1), al_nth(4, Fr_1), al_nth(5, Fr_1), al_nth(6, Fr_1), al_nth(7, Fr_1), xaire_rg_add(Rg, al_nth(8, Fr_1))] | al_cdr(Cstk)]
                end
            end,
            [al_nth(0, St), al_nth(1, St), al_nth(2, St), al_nth(3, St), Ncstk, al_nth(5, St), al_nth(6, St), al_nth(7, St), al_nth(8, St), al_nth(9, St), al_nth(10, St), al_nth(11, St), al_nth(12, St), al_nth(13, St), al_nth(14, St), al_nth(15, St), al_nth(16, St), al_nth(17, St), al_nth(18, St), al_nth(19, St), al_nth(20, St), al_nth(21, St)]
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
% -spec xaire_exec_call_clo(xaae_any_list(), xaae_any_list(), any(), xaae_any_list(), boolean(), xaae_any_list()) -> any().
xaire_exec_call_clo(CalleeFn, ArgVals, CloV, Dsts, IsTail, St) ->
    Cfid = xaire_st_cfid(St),
    Kstk = xaire_st_kstk(St),
    Astk = xaire_st_astk(St),
    case (al_truthy(IsTail) andalso (((is_list(Kstk) andalso Kstk =/= []) andalso (al_nth(0, al_car(Kstk)) == Cfid)) orelse ((is_list(Astk) andalso Astk =/= []) andalso (al_cdr(al_car(Astk)) == Cfid)))) of
        true -> {values, nil, [trap, "user", "tailcall illegal inside active catch or arena region"]};
        false ->
            Fparams = al_nth(2, CalleeFn),
            Bmap = al_nth(4, CalleeFn),
            EntryName = al_nth(5, CalleeFn),
            Eblk = maps:get(EntryName, Bmap, nil),
            {values, Ok, Env1} = xaire_bind_params_loop(Fparams, ArgVals, #{}, xaire_st_chkf(St), xaire_st_dgen(St), xaire_st_mem(St), al_nth(1, CalleeFn)),
            case (Ok =:= nil orelse Ok =:= []) of
                true -> {values, nil, Env1};
                false ->
                    {values, Ok2, Env2} = xaire_bind_params_loop(al_nth(2, Eblk), ArgVals, Env1, xaire_st_chkf(St), xaire_st_dgen(St), xaire_st_mem(St), (al_nth(1, CalleeFn) ++ ":entry")),
                    case (Ok2 =:= nil orelse Ok2 =:= []) of
                        true -> {values, nil, Env2};
                        false -> case al_truthy(IsTail) of
                            true -> {values, true, [CalleeFn, Eblk, 0, Env2, al_nth(4, St), Kstk, Astk, al_nth(7, St), al_nth(8, St), al_nth(9, St), al_nth(10, St), al_nth(11, St), al_nth(12, St), (al_nth(13, St) - 1), (al_nth(14, St) + 1), al_nth(15, St), al_nth(16, St), al_nth(17, St), al_nth(18, St), Cfid, al_nth(20, St), CloV]};
                            false -> Nfid = al_nth(18, St),
                            RetFrame = [xaire_st_fn(St), xaire_st_blk(St), al_wrap((xaire_st_pc(St) + 1)), xaire_st_env(St), Dsts, Cfid, xaire_st_cur_clo(St), xaire_call_fills_results_p(CalleeFn, St), nil],
                            {values, true, [CalleeFn, Eblk, 0, Env2, [RetFrame | al_nth(4, St)], Kstk, Astk, al_nth(7, St), al_nth(8, St), al_nth(9, St), al_nth(10, St), al_nth(11, St), al_nth(12, St), (al_nth(13, St) - 1), (al_nth(14, St) + 1), al_nth(15, St), al_nth(16, St), al_nth(17, St), (Nfid + 1), Nfid, al_nth(20, St), CloV]}
                        end
                    end
            end
    end.

%% Direct non-closure wrapper around `xaire-exec-call-clo` for `call`, `call.u`, `tailcall`, and `tailcall.u`.
% -spec xaire_exec_call(xaae_any_list(), xaae_any_list(), xaae_any_list(), boolean(), xaae_any_list()) -> any().
xaire_exec_call(CalleeFn, ArgVals, Dsts, IsTail, St) ->
    xaire_exec_call_clo(CalleeFn, ArgVals, nil, Dsts, IsTail, St).

%% Left-folds variadic builtin arithmetic (`+`, `-`, `*`) through two-argument runtime routines.
% -spec xaire_fold_rt_binop(string(), any(), xaae_any_list(), xaae_any_list()) -> any().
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

%% Dispatches `__xa_b_*` first-class builtin closures (arithmetic, predicates, pairs, vecs, strings, maps) inside `call.clo`.
% -spec xaire_call_builtin_vals(string(), xaae_any_list(), xaae_any_list()) -> any().
xaire_call_builtin_vals(Bname, Vals, St) ->
    Dgen = xaire_st_dgen(St),
    Astk = xaire_st_astk(St),
    Mem = xaire_st_mem(St),
    case (Bname =:= "vec") of
        true -> xaire_call_rt("rt_b_vec", Vals, St);
        false -> case (Bname =:= "+") of
            true -> case (Vals =:= nil orelse Vals =:= []) of
                true -> {values, true, [0]};
                false -> case al_null(al_cdr(Vals)) of
                    true -> xaire_call_rt("rt_add2", [al_car(Vals), 0], St);
                    false -> xaire_fold_rt_binop("rt_add2", al_car(Vals), al_cdr(Vals), St)
                end
            end;
            false -> case (Bname =:= "-") of
                true -> case (Vals =:= nil orelse Vals =:= []) of
                    true -> {values, nil, [trap, "arity", "- expects at least 1 arg"]};
                    false -> case al_null(al_cdr(Vals)) of
                        true -> xaire_call_rt("rt_sub2", [0, al_car(Vals)], St);
                        false -> xaire_fold_rt_binop("rt_sub2", al_car(Vals), al_cdr(Vals), St)
                    end
                end;
                false -> case (Bname =:= "*") of
                    true -> case (Vals =:= nil orelse Vals =:= []) of
                        true -> {values, true, [1]};
                        false -> case al_null(al_cdr(Vals)) of
                            true -> xaire_call_rt("rt_mul2", [al_car(Vals), 1], St);
                            false -> xaire_fold_rt_binop("rt_mul2", al_car(Vals), al_cdr(Vals), St)
                        end
                    end;
                    false -> case (Bname =:= "/") of
                        true -> xaire_call_rt("rt_div2", Vals, St);
                        false -> case (Bname =:= "mod") of
                            true -> xaire_call_rt("rt_mod2", Vals, St);
                            false -> case (Bname =:= "<") of
                                true -> xaire_call_rt("rt_b_lt", Vals, St);
                                false -> case (Bname =:= "<=") of
                                    true -> xaire_call_rt("rt_b_le", Vals, St);
                                    false -> case (Bname =:= ">") of
                                        true -> xaire_call_rt("rt_b_gt", Vals, St);
                                        false -> case (Bname =:= ">=") of
                                            true -> xaire_call_rt("rt_b_ge", Vals, St);
                                            false -> case (Bname =:= "=") of
                                                true -> xaire_call_rt("rt_b_num_eq", Vals, St);
                                                false -> case (Bname =:= "equal") of
                                                    true -> xaire_call_rt("rt_b_equal", Vals, St);
                                                    false -> case (Bname =:= "eq") of
                                                        true -> case (xaire_list_len(Vals) == 2) of
                                                            true ->
                                                                {values, Ok1, Da} = xaire_deref(al_nth(0, Vals), Dgen),
                                                                case (Ok1 =:= nil orelse Ok1 =:= []) of
                                                                    true -> {values, nil, Da};
                                                                    false ->
                                                                        {values, Ok2, Db} = xaire_deref(al_nth(1, Vals), Dgen),
                                                                        case (Ok2 =:= nil orelse Ok2 =:= []) of
                                                                            true -> {values, nil, Db};
                                                                            false ->
                                                                                {values, true, [case (al_truthy(xaire_tag_head_p(Da, 'xaire-href')) andalso al_truthy(xaire_tag_head_p(Db, 'xaire-href'))) of
    true -> case ((al_nth(1, Da) == al_nth(1, Db)) andalso (al_nth(2, Da) == al_nth(2, Db))) of
        true -> true;
        false -> nil
    end;
    false -> case (Da =:= Db) of
        true -> true;
        false -> nil
    end
end]}
                                                                        end
                                                                end;
                                                            false -> {values, nil, [trap, "arity", "eq expects 2 args"]}
                                                        end;
                                                        false -> case (Bname =:= "cons") of
                                                            true -> xaire_call_rt("rt_b_cons", Vals, St);
                                                            false -> case ((Bname =:= "car") orelse (Bname =:= "cdr")) of
                                                                true -> case (xaire_list_len(Vals) == 1) of
                                                                    true ->
                                                                        {values, Okd, Dv} = xaire_deref(al_nth(0, Vals), Dgen),
                                                                        case (Okd =:= nil orelse Okd =:= []) of
                                                                            true -> {values, nil, Dv};
                                                                            false -> case (Dv =:= nil orelse Dv =:= []) of
                                                                                true -> {values, true, [nil]};
                                                                                false -> case ((not (is_list(Dv) andalso Dv =/= [])) orelse al_truthy(xaire_raw_p(Dv)) orelse al_truthy(xaire_special_val_p(Dv))) of
                                                                                    true -> {values, nil, [trap, "type", (Bname ++ ": expected pair")]};
                                                                                    false -> {values, true, [case (Bname =:= "car") of
    true -> al_car(Dv);
    false -> al_cdr(Dv)
end]}
                                                                                end
                                                                            end
                                                                        end;
                                                                    false -> {values, nil, [trap, "arity", (Bname ++ " expects 1 arg")]}
                                                                end;
                                                                false -> case (Bname =:= "list") of
                                                                    true -> {values, true, [xaire_wrap_arena(Vals, Astk)]};
                                                                    false -> case ((Bname =:= "not") orelse (Bname =:= "null")) of
                                                                        true -> case (xaire_list_len(Vals) == 1) of
                                                                            true ->
                                                                                {values, Okd_1, Dv_1} = xaire_deref(al_nth(0, Vals), Dgen),
                                                                                case (Okd_1 =:= nil orelse Okd_1 =:= []) of
                                                                                    true -> {values, nil, Dv_1};
                                                                                    false ->
                                                                                        {values, true, [case (Dv_1 =:= nil orelse Dv_1 =:= []) of
    true -> true;
    false -> nil
end]}
                                                                                end;
                                                                            false -> {values, nil, [trap, "arity", (Bname ++ " expects 1 arg")]}
                                                                        end;
                                                                        false -> case (Bname =:= "numberp") of
                                                                            true -> xaire_call_rt("rt_b_numberp", Vals, St);
                                                                            false -> case ((Bname =:= "pairp") orelse (Bname =:= "stringp") orelse (Bname =:= "symbolp") orelse (Bname =:= "vecp") orelse (Bname =:= "mapp") orelse (Bname =:= "f64p") orelse (Bname =:= "slicep") orelse (Bname =:= "functionp")) of
                                                                                true -> case (xaire_list_len(Vals) == 1) of
                                                                                    true ->
                                                                                        K = case (Bname =:= "pairp") of
                                                                                            true -> "pair";
                                                                                            false -> case (Bname =:= "stringp") of
                                                                                                true -> "string";
                                                                                                false -> case (Bname =:= "symbolp") of
                                                                                                    true -> "symbol";
                                                                                                    false -> case (Bname =:= "vecp") of
                                                                                                        true -> "vec";
                                                                                                        false -> case (Bname =:= "mapp") of
                                                                                                            true -> "map";
                                                                                                            false -> case (Bname =:= "f64p") of
                                                                                                                true -> "f64";
                                                                                                                false -> case (Bname =:= "slicep") of
                                                                                                                    true -> "slice";
                                                                                                                    false -> "closure"
                                                                                                                end
                                                                                                            end
                                                                                                        end
                                                                                                    end
                                                                                                end
                                                                                            end
                                                                                        end,
                                                                                        {values, Okk, Res} = xaire_val_is_kind_p(al_nth(0, Vals), K, Dgen, Mem),
                                                                                        case (Okk =:= nil orelse Okk =:= []) of
                                                                                            true -> {values, nil, Res};
                                                                                            false ->
                                                                                                {values, true, [case al_truthy(Res) of
    true -> true;
    false -> nil
end]}
                                                                                        end;
                                                                                    false -> {values, nil, [trap, "arity", (Bname ++ " expects 1 arg")]}
                                                                                end;
                                                                                false -> case (Bname =:= "vec-len") of
                                                                                    true -> xaire_call_rt("rt_b_vec_len", Vals, St);
                                                                                    false -> case (Bname =:= "length") of
                                                                                        true -> xaire_call_rt("rt_b_length", Vals, St);
                                                                                        false -> case (Bname =:= "vec-ref") of
                                                                                            true -> xaire_call_rt("rt_b_vec_ref", Vals, St);
                                                                                            false -> case (Bname =:= "vec-set") of
                                                                                                true -> xaire_call_rt("rt_b_vec_set", Vals, St);
                                                                                                false -> case (Bname =:= "string-length") of
                                                                                                    true -> xaire_call_rt("rt_b_string_length", Vals, St);
                                                                                                    false -> case ((Bname =:= "char-code-at") orelse (Bname =:= "byte")) of
                                                                                                        true -> xaire_call_rt("rt_b_char_code_at", Vals, St);
                                                                                                        false -> case ((Bname =:= "cat") orelse (Bname =:= "string-append")) of
                                                                                                            true -> xaire_call_rt("rt_b_string_append", Vals, St);
                                                                                                            false -> case (Bname =:= "make-map") of
                                                                                                                true -> xaire_call_rt("rt_b_make_map", Vals, St);
                                                                                                                false -> case ((Bname =:= "get") orelse (Bname =:= "map-get")) of
                                                                                                                    true -> xaire_call_rt("rt_b_map_get", Vals, St);
                                                                                                                    false -> case (Bname =:= "map-put") of
                                                                                                                        true -> xaire_call_rt("rt_b_map_put", Vals, St);
                                                                                                                        false -> case (Bname =:= "put") of
                                                                                                                            true -> xaire_call_rt("rt_b_put", Vals, St);
                                                                                                                            false -> case (Bname =:= "reverse") of
                                                                                                                                true -> xaire_call_rt("rt_fbip_reverse", Vals, St);
                                                                                                                                false -> {values, unknown, nil}
                                                                                                                            end
                                                                                                                        end
                                                                                                                    end
                                                                                                                end
                                                                                                            end
                                                                                                        end
                                                                                                    end
                                                                                                end
                                                                                            end
                                                                                        end
                                                                                    end
                                                                                end
                                                                            end
                                                                        end
                                                                    end
                                                                end
                                                            end
                                                        end
                                                    end
                                                end
                                            end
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

%% Delivers runtime/builtin return values to the current call's destinations, or directly
%% to the caller frame (popping stale catches) on tail calls.
% -spec xaire_return_rvals(xaae_any_list(), xaae_any_list(), boolean(), xaae_any_list()) -> any().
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
            {values, Ok2, Nenv} = xaire_bind_dsts_loop(Dsts, xaire_fit_mv_vals(Rvals, xaire_list_len(Dsts), nil), xaire_save_call_result_count(Dsts, Rvals, Env), Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
            case (Ok2 =:= nil orelse Ok2 =:= []) of
                true -> {values, nil, Nenv};
                false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv)}
            end;
        false ->
            Cstk = xaire_st_cstk(St),
            case (Cstk =:= nil orelse Cstk =:= []) of
                true -> {values, nil, [done | xaire_reify_mem_list(Rvals, Mem, Dgen, nil)]};
                false ->
                    Fr = al_car(Cstk),
                    Rgs = al_nth(8, Fr),
                    {values, Okrg, Rvals1} = xaire_apply_frame_rgs(Rgs, Rvals, Dgen, Mem),
                    case (Okrg =:= nil orelse Okrg =:= []) of
                        true -> {values, nil, Rvals1};
                        false -> case (al_car(Fr) =:= 'root-rg') of
                            true -> {values, nil, [done | xaire_reify_mem_list(Rvals1, Mem, Dgen, nil)]};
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
                                    xaire_bind_dsts_loop(Rdsts, case al_truthy(al_nth(7, Fr)) of
    true -> xaire_fit_mv_vals(Rvals1, xaire_list_len(Rdsts), nil);
    false -> Rvals1
end, xaire_save_call_result_count(Rdsts, Rvals1, Renv), Rfacts, Chkf, Dgen, Mem, al_nth(1, Rfn))
                            end,
                            case (Ok2_1 =:= nil orelse Ok2_1 =:= []) of
                                true -> {values, nil, Nenv_1};
                                false -> {values, true, [Rfn, Rblk, Rpc, Nenv_1, al_cdr(Cstk), Nkstk, xaire_st_astk(St), xaire_st_ngen(St), Dgen, xaire_st_agen(St), Mem, xaire_st_hp(St), xaire_st_tc(St), (xaire_st_fuel(St) - 1), (xaire_st_cyc(St) + 1), xaire_st_data(St), xaire_st_fmap(St), Chkf, al_nth(18, St), Rfid, xaire_st_asize(St), Rclo]}
                            end
                        end
                    end
            end
    end.

%% Dispatches closure calls to AIR module functions (matching explicit, captured, or self-passing
%% arity) or to `__xa_b_*` builtin routines.
% -spec xaire_exec_clo_call(any(), xaae_any_list(), xaae_any_list(), boolean(), xaae_any_list()) -> any().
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
                        false -> case ((Ncaps > 0) andalso (Nparams == (Ncaps + Nargs))) of
                            true -> xaire_exec_call_clo(Callee, xaire_append(Caps, CallArgs), CloV, Dsts, IsTail, St);
                            false -> case (Nparams == (1 + Nargs)) of
                                true -> xaire_exec_call_clo(Callee, [Dc | CallArgs], CloV, Dsts, IsTail, St);
                                false -> {values, nil, [trap, "arity", ("call.clo arity mismatch to " ++ Cname)]}
                            end
                        end
                    end;
                false ->
                    {values, Okb, Rvals} = xaire_call_builtin_vals(Cname, xaire_append(Caps, CallArgs), St),
                    case (Okb =:= unknown) of
                        true -> {values, nil, [trap, "user", ("call.clo: unknown closure target " ++ Cname)]};
                        false -> case (Okb =:= nil orelse Okb =:= []) of
                            true -> {values, nil, Rvals};
                            false -> xaire_return_rvals(Rvals, Dsts, IsTail, St)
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
            false -> case ((is_list(Dv) andalso Dv =/= []) andalso (not al_truthy(xaire_raw_p(Dv))) andalso (not al_truthy(xaire_special_val_p(Dv)))) of
                true -> {values, Ok1, El} = xaire_deref(al_car(Dv), Dgen),
                case (Ok1 =:= nil orelse Ok1 =:= []) of
                    true -> {values, nil, El};
                    false -> xaire_flatten_apply_tail(al_cdr(Dv), Dgen, Mem, [El | Acc])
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
            false -> xaire_flatten_apply_args(al_cdr(Args), Dgen, Mem, [al_car(Args) | Acc])
        end
    end.

%% Main instruction dispatcher executing one AIR-H or AIR-L non-terminator instruction and returning updated state or a trap.
% -spec xaire_exec_inst(xaae_any_list(), xaae_any_list()) -> any().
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
    case (Op =:= "h.const") of
        true -> case (Args =:= nil orelse Args =:= []) of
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
                        false -> {values, Ok, Vals} = xaire_eval_ops_loop(Args, Env, Mdata, Vt, nil),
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
        false -> case (Op =:= "h.null?") of
            true -> case (xaire_list_len(Args) < 1) of
                true -> {values, nil, [trap, "arity", "h.null? expects 1 arg"]};
                false ->
                    {values, Ok_1, Vals_1} = xaire_eval_ops_loop(Args, Env, Mdata, Vt, nil),
                    case (Ok_1 =:= nil orelse Ok_1 =:= []) of
                        true -> {values, nil, Vals_1};
                        false ->
                            {values, Okd, Dv} = xaire_deref(al_nth(0, Vals_1), Dgen),
                            case (Okd =:= nil orelse Okd =:= []) of
                                true -> {values, nil, Dv};
                                false ->
                                    {values, Ok2_3, Nenv_3} = xaire_bind_dsts_loop(Dsts, [xaire_mk_b1((Dv =:= nil orelse Dv =:= []))], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                                    case (Ok2_3 =:= nil orelse Ok2_3 =:= []) of
                                        true -> {values, nil, Nenv_3};
                                        false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_3)}
                                    end
                            end
                    end
            end;
            false -> case (Op =:= "h.is") of
                true -> case ((xaire_list_len(Args) < 2) orelse (not (al_car(al_nth(0, Args)) =:= 'imm-kind'))) of
                    true -> {values, nil, [trap, "arity", "h.is expects kind and val"]};
                    false ->
                        Kname = al_nth(1, al_nth(0, Args)),
                        {values, Ok_2, Vals_2} = xaire_eval_ops_loop(al_cdr(Args), Env, Mdata, Vt, nil),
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
                false -> case (Op =:= "h.check") of
                    true -> case ((xaire_list_len(Args) < 2) orelse (not (al_car(al_nth(0, Args)) =:= 'imm-kind'))) of
                        true -> {values, nil, [trap, "arity", "h.check expects kind and val"]};
                        false ->
                            Kname_1 = al_nth(1, al_nth(0, Args)),
                            {values, Ok_3, Vals_3} = xaire_eval_ops_loop(al_cdr(Args), Env, Mdata, Vt, nil),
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
                    false -> case (Op =:= "h.refine") of
                        true -> case ((xaire_list_len(Args) < 2) orelse (not (al_car(al_nth(1, Args)) =:= 'imm-fact'))) of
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
                        false -> case ((Op =:= "h.add") orelse (Op =:= "h.sub") orelse (Op =:= "h.mul") orelse (Op =:= "h.div") orelse (Op =:= "h.mod")) of
                            true -> case (xaire_list_len(Args) < 2) of
                                true -> {values, nil, [trap, "arity", (Op ++ " expects 2 args")]};
                                false ->
                                    {values, Ok_5, Vals_4} = xaire_eval_ops_loop(Args, Env, Mdata, Vt, nil),
                                    case (Ok_5 =:= nil orelse Ok_5 =:= []) of
                                        true -> {values, nil, Vals_4};
                                        false ->
                                            {values, Ok1, Dv0} = xaire_deref(al_nth(0, Vals_4), Dgen),
                                            case (Ok1 =:= nil orelse Ok1 =:= []) of
                                                true -> {values, nil, Dv0};
                                                false ->
                                                    {values, Ok2_7, Dv1} = xaire_deref(al_nth(1, Vals_4), Dgen),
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
                            false -> case ((Op =:= "h.fx.add") orelse (Op =:= "h.fx.sub") orelse (Op =:= "h.fx.mul") orelse (Op =:= "h.fx.div") orelse (Op =:= "h.fx.mod") orelse (Op =:= "h.fx.and") orelse (Op =:= "h.fx.or") orelse (Op =:= "h.fx.xor") orelse (Op =:= "h.fx.shl") orelse (Op =:= "h.fx.shr")) of
                                true -> case (xaire_list_len(Args) < 2) of
                                    true -> {values, nil, [trap, "arity", (Op ++ " expects 2 args")]};
                                    false ->
                                        {values, Ok_6, Vals_5} = xaire_eval_ops_loop(Args, Env, Mdata, Vt, nil),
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
                                false -> case ((Op =:= "h.lt") orelse (Op =:= "h.le") orelse (Op =:= "h.gt") orelse (Op =:= "h.ge") orelse (Op =:= "h.num.eq") orelse (Op =:= "h.fx.eq") orelse (Op =:= "h.fx.lt") orelse (Op =:= "h.fx.le") orelse (Op =:= "h.fx.gt") orelse (Op =:= "h.fx.ge") orelse (Op =:= "h.eq") orelse (Op =:= "h.ne") orelse (Op =:= "h.equal")) of
                                    true -> case (xaire_list_len(Args) < 2) of
                                        true -> {values, nil, [trap, "arity", (Op ++ " expects 2 args")]};
                                        false ->
                                            {values, Ok_7, Vals_6} = xaire_eval_ops_loop(Args, Env, Mdata, Vt, nil),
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
                                    false -> case (Op =:= "h.f64.box") of
                                        true -> case (xaire_list_len(Args) < 1) of
                                            true -> {values, nil, [trap, "arity", "h.f64.box expects 1 arg"]};
                                            false ->
                                                {values, Ok_8, Vals_7} = xaire_eval_ops_loop(Args, Env, Mdata, Vt, nil),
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
                                        false -> case (Op =:= "h.f64.unbox") of
                                            true -> case (xaire_list_len(Args) < 1) of
                                                true -> {values, nil, [trap, "arity", "h.f64.unbox expects 1 arg"]};
                                                false ->
                                                    {values, Ok_9, Vals_8} = xaire_eval_ops_loop(Args, Env, Mdata, Vt, nil),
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
                                            false -> case (Op =:= "h.cons") of
                                                true -> case (xaire_list_len(Args) < 2) of
                                                    true -> {values, nil, [trap, "arity", "h.cons expects 2 args"]};
                                                    false ->
                                                        {values, Ok_10, Vals_9} = xaire_eval_ops_loop(Args, Env, Mdata, Vt, nil),
                                                        case (Ok_10 =:= nil orelse Ok_10 =:= []) of
                                                            true -> {values, nil, Vals_9};
                                                            false ->
                                                                Res_6 = xaire_wrap_arena([al_nth(0, Vals_9) | al_nth(1, Vals_9)], Astk),
                                                                {values, Ok2_10, Nenv_12} = xaire_bind_dsts_loop(Dsts, [Res_6], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                                                                case (Ok2_10 =:= nil orelse Ok2_10 =:= []) of
                                                                    true -> {values, nil, Nenv_12};
                                                                    false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_12)}
                                                                end
                                                        end
                                                end;
                                                false -> case ((Op =:= "h.car") orelse (Op =:= "h.cdr")) of
                                                    true -> case (xaire_list_len(Args) < 1) of
                                                        true -> {values, nil, [trap, "arity", (Op ++ " expects 1 arg")]};
                                                        false ->
                                                            {values, Ok_11, Vals_10} = xaire_eval_ops_loop(Args, Env, Mdata, Vt, nil),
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
                                                                            false -> case ((not (is_list(Dv_2) andalso Dv_2 =/= [])) orelse al_truthy(xaire_raw_p(Dv_2)) orelse al_truthy(xaire_special_val_p(Dv_2))) of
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
                                                    false -> case (Op =:= "h.vec.new") of
                                                        true -> {values, Ok_12, Vals_11} = xaire_eval_ops_loop(Args, Env, Mdata, Vt, nil),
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
                                                        false -> case (Op =:= "h.vec.len") of
                                                            true -> case (xaire_list_len(Args) < 1) of
                                                                true -> {values, nil, [trap, "arity", "h.vec.len expects 1 arg"]};
                                                                false ->
                                                                    {values, Ok_13, Vals_12} = xaire_eval_ops_loop(Args, Env, Mdata, Vt, nil),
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
                                                                                        true -> {values, Ok2_15, Nenv_17} = xaire_bind_dsts_loop(Dsts, [xaire_list_len(al_nth(2, Dv_3))], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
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
                                                            false -> case (Op =:= "h.vec.ref") of
                                                                true -> case (xaire_list_len(Args) < 2) of
                                                                    true -> {values, nil, [trap, "arity", "h.vec.ref expects 2 args"]};
                                                                    false ->
                                                                        {values, Ok_14, Vals_13} = xaire_eval_ops_loop(Args, Env, Mdata, Vt, nil),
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
                                                                                                            {values, Ok2_19, Nenv_21} = xaire_bind_dsts_loop(Dsts, [xaire_mem_load(Mem, ((Addr_1 + 16) + (Idx_2 * 8)), "val")], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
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
                                                                                                                        true -> xaire_wrap_arena(xaire_unwrap_f64(xaire_mem_load(Mem, ((Addr_1 + 16) + ((Idx_3 - 1) * 8)), "f64")), Astk);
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
                                                                false -> case ((Op =:= "h.vec.set") orelse (Op =:= "h.vec.set.reuse")) of
                                                                    true -> case (xaire_list_len(Args) < 3) of
                                                                        true -> {values, nil, [trap, "arity", (Op ++ " expects 3 args")]};
                                                                        false ->
                                                                            {values, Ok_15, Vals_14} = xaire_eval_ops_loop(Args, Env, Mdata, Vt, nil),
                                                                            case (Ok_15 =:= nil orelse Ok_15 =:= []) of
                                                                                true -> {values, nil, Vals_14};
                                                                                false ->
                                                                                    {values, Okd_7, Dv_5} = xaire_deref(al_nth(0, Vals_14), Dgen),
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
                                                                                                {values, Oki_5, Idx_5} = xaire_resolve_idx(al_nth(1, Vals_14), xaire_list_len(Fs_1), Op),
                                                                                                case (Oki_5 =:= nil orelse Oki_5 =:= []) of
                                                                                                    true -> {values, nil, Idx_5};
                                                                                                    false ->
                                                                                                        Res_10 = xaire_wrap_arena(xaire_mk_struct(al_nth(1, Dv_5), xaire_list_set(Fs_1, Idx_5, al_nth(2, Vals_14))), Astk),
                                                                                                        {values, Ok2_22, Nenv_24} = xaire_bind_dsts_loop(Dsts, [Res_10], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                                                                                                        case (Ok2_22 =:= nil orelse Ok2_22 =:= []) of
                                                                                                            true -> {values, nil, Nenv_24};
                                                                                                            false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_24)}
                                                                                                        end
                                                                                                end;
                                                                                                false -> {values, nil, [trap, "type", (Op ++ " expects vec or struct")]}
                                                                                            end
                                                                                        end
                                                                                    end
                                                                            end
                                                                    end;
                                                                    false -> case (Op =:= "h.str.len") of
                                                                        true -> case (xaire_list_len(Args) < 1) of
                                                                            true -> {values, nil, [trap, "arity", "h.str.len expects 1 arg"]};
                                                                            false ->
                                                                                {values, Ok_16, Vals_15} = xaire_eval_ops_loop(Args, Env, Mdata, Vt, nil),
                                                                                case (Ok_16 =:= nil orelse Ok_16 =:= []) of
                                                                                    true -> {values, nil, Vals_15};
                                                                                    false ->
                                                                                        {values, Okd_8, Dv_6} = xaire_deref(al_nth(0, Vals_15), Dgen),
                                                                                        case (Okd_8 =:= nil orelse Okd_8 =:= []) of
                                                                                            true -> {values, nil, Dv_6};
                                                                                            false -> case (not is_list(Dv_6)) of
                                                                                                true -> {values, nil, [trap, "type", "h.str.len expects string"]};
                                                                                                false -> {values, Ok2_23, Nenv_25} = xaire_bind_dsts_loop(Dsts, [al_len(Dv_6)], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                                                                                                case (Ok2_23 =:= nil orelse Ok2_23 =:= []) of
                                                                                                    true -> {values, nil, Nenv_25};
                                                                                                    false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_25)}
                                                                                                end
                                                                                            end
                                                                                        end
                                                                                end
                                                                        end;
                                                                        false -> case (Op =:= "h.str.byte") of
                                                                            true -> case (xaire_list_len(Args) < 2) of
                                                                                true -> {values, nil, [trap, "arity", "h.str.byte expects 2 args"]};
                                                                                false ->
                                                                                    {values, Ok_17, Vals_16} = xaire_eval_ops_loop(Args, Env, Mdata, Vt, nil),
                                                                                    case (Ok_17 =:= nil orelse Ok_17 =:= []) of
                                                                                        true -> {values, nil, Vals_16};
                                                                                        false ->
                                                                                            {values, Okd_9, Dv_7} = xaire_deref(al_nth(0, Vals_16), Dgen),
                                                                                            case (Okd_9 =:= nil orelse Okd_9 =:= []) of
                                                                                                true -> {values, nil, Dv_7};
                                                                                                false -> case (not is_list(Dv_7)) of
                                                                                                    true -> {values, nil, [trap, "type", "h.str.byte expects string"]};
                                                                                                    false -> {values, Oki_6, Idx_6} = xaire_resolve_idx(al_nth(1, Vals_16), al_len(Dv_7), "h.str.byte"),
                                                                                                    case (Oki_6 =:= nil orelse Oki_6 =:= []) of
                                                                                                        true -> {values, nil, Idx_6};
                                                                                                        false ->
                                                                                                            {values, Ok2_24, Nenv_26} = xaire_bind_dsts_loop(Dsts, [al_at(Dv_7, Idx_6)], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                                                                                                            case (Ok2_24 =:= nil orelse Ok2_24 =:= []) of
                                                                                                                true -> {values, nil, Nenv_26};
                                                                                                                false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_26)}
                                                                                                            end
                                                                                                    end
                                                                                                end
                                                                                            end
                                                                                    end
                                                                            end;
                                                                            false -> case (Op =:= "h.str.cat") of
                                                                                true -> {values, Ok_18, Vals_17} = xaire_eval_ops_loop(Args, Env, Mdata, Vt, nil),
                                                                                case (Ok_18 =:= nil orelse Ok_18 =:= []) of
                                                                                    true -> {values, nil, Vals_17};
                                                                                    false ->
                                                                                        {values, Okd_10, Dvals_2} = xaire_deref_list(Vals_17, Dgen, nil),
                                                                                        case (Okd_10 =:= nil orelse Okd_10 =:= []) of
                                                                                            true -> {values, nil, Dvals_2};
                                                                                            false -> case (not al_truthy(xaire_all_strs_p(Dvals_2))) of
                                                                                                true -> {values, nil, [trap, "type", "h.str.cat expects strings"]};
                                                                                                false -> Res_11 = xaire_wrap_arena(bytes_concat(Dvals_2), Astk),
                                                                                                {values, Ok2_25, Nenv_27} = xaire_bind_dsts_loop(Dsts, [Res_11], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                                                                                                case (Ok2_25 =:= nil orelse Ok2_25 =:= []) of
                                                                                                    true -> {values, nil, Nenv_27};
                                                                                                    false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_27)}
                                                                                                end
                                                                                            end
                                                                                        end
                                                                                end;
                                                                                false -> case (Op =:= "h.map.get") of
                                                                                    true -> case (xaire_list_len(Args) < 2) of
                                                                                        true -> {values, nil, [trap, "arity", "h.map.get expects 2 args"]};
                                                                                        false ->
                                                                                            {values, Ok_19, Vals_18} = xaire_eval_ops_loop(Args, Env, Mdata, Vt, nil),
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
                                                                                                                            false -> {values, Ok2_26, Nenv_28} = xaire_bind_dsts_loop(Dsts, [maps:get(Dk, Dm, nil)], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                                                                                                                            case (Ok2_26 =:= nil orelse Ok2_26 =:= []) of
                                                                                                                                true -> {values, nil, Nenv_28};
                                                                                                                                false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_28)}
                                                                                                                            end
                                                                                                                        end
                                                                                                                    end
                                                                                                            end
                                                                                                    end
                                                                                            end
                                                                                    end;
                                                                                    false -> case ((Op =:= "h.map.put") orelse (Op =:= "h.map.put.reuse")) of
                                                                                        true -> case (xaire_list_len(Args) < 3) of
                                                                                            true -> {values, nil, [trap, "arity", (Op ++ " expects 3 args")]};
                                                                                            false ->
                                                                                                {values, Ok_20, Vals_19} = xaire_eval_ops_loop(Args, Env, Mdata, Vt, nil),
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
                                                                                                                                false -> Res_12 = xaire_wrap_arena(al_put(Dm_1, Dk_1, al_nth(2, Vals_19)), Astk),
                                                                                                                                {values, Ok2_27, Nenv_29} = xaire_bind_dsts_loop(Dsts, [Res_12], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                                                                                                                                case (Ok2_27 =:= nil orelse Ok2_27 =:= []) of
                                                                                                                                    true -> {values, nil, Nenv_29};
                                                                                                                                    false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_29)}
                                                                                                                                end
                                                                                                                            end
                                                                                                                        end
                                                                                                                end
                                                                                                        end
                                                                                                end
                                                                                        end;
                                                                                        false -> case (Op =:= "h.rev.reuse") of
                                                                                            true -> case (xaire_list_len(Args) < 1) of
                                                                                                true -> {values, nil, [trap, "arity", "h.rev.reuse expects 1 or 2 args"]};
                                                                                                false ->
                                                                                                    {values, Ok_21, Vals_20} = xaire_eval_ops_loop(Args, Env, Mdata, Vt, nil),
                                                                                                    case (Ok_21 =:= nil orelse Ok_21 =:= []) of
                                                                                                        true -> {values, nil, Vals_20};
                                                                                                        false ->
                                                                                                            Tail = case (xaire_list_len(Vals_20) >= 2) of
                                                                                                                true -> al_nth(1, Vals_20);
                                                                                                                false -> nil
                                                                                                            end,
                                                                                                            {values, Okr, Revl} = xaire_rev_append_deref(al_nth(0, Vals_20), Tail, Dgen),
                                                                                                            case (Okr =:= nil orelse Okr =:= []) of
                                                                                                                true -> {values, nil, Revl};
                                                                                                                false ->
                                                                                                                    Res_13 = xaire_wrap_arena(Revl, Astk),
                                                                                                                    {values, Ok2_28, Nenv_30} = xaire_bind_dsts_loop(Dsts, [Res_13], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                                                                                                                    case (Ok2_28 =:= nil orelse Ok2_28 =:= []) of
                                                                                                                        true -> {values, nil, Nenv_30};
                                                                                                                        false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_30)}
                                                                                                                    end
                                                                                                            end
                                                                                                    end
                                                                                            end;
                                                                                            false -> case (Op =:= "h.struct.new") of
                                                                                                true -> HasK = ((is_list(Args) andalso Args =/= []) andalso (al_car(al_nth(0, Args)) =:= 'imm-kind')),
                                                                                                Kname_2 = case al_truthy(HasK) of
                                                                                                    true -> al_nth(1, al_nth(0, Args));
                                                                                                    false -> "vec"
                                                                                                end,
                                                                                                Fargs = case al_truthy(HasK) of
                                                                                                    true -> al_cdr(Args);
                                                                                                    false -> Args
                                                                                                end,
                                                                                                {values, Ok_22, Vals_21} = xaire_eval_ops_loop(Fargs, Env, Mdata, Vt, nil),
                                                                                                case (Ok_22 =:= nil orelse Ok_22 =:= []) of
                                                                                                    true -> {values, nil, Vals_21};
                                                                                                    false ->
                                                                                                        Res_14 = xaire_wrap_arena(xaire_mk_struct(Kname_2, Vals_21), Astk),
                                                                                                        {values, Ok2_29, Nenv_31} = xaire_bind_dsts_loop(Dsts, [Res_14], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                                                                                                        case (Ok2_29 =:= nil orelse Ok2_29 =:= []) of
                                                                                                            true -> {values, nil, Nenv_31};
                                                                                                            false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_31)}
                                                                                                        end
                                                                                                end;
                                                                                                false -> case (Op =:= "h.struct.get") of
                                                                                                    true -> HasK_1 = ((is_list(Args) andalso Args =/= []) andalso (al_car(al_nth(0, Args)) =:= 'imm-kind')),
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
                                                                                                            {values, Ok_23, Vals_22} = xaire_eval_ops_loop(Rem, Env, Mdata, Vt, nil),
                                                                                                            case (Ok_23 =:= nil orelse Ok_23 =:= []) of
                                                                                                                true -> {values, nil, Vals_22};
                                                                                                                false ->
                                                                                                                    {values, Okd_13, Ds} = xaire_deref(al_nth(0, Vals_22), Dgen),
                                                                                                                    case (Okd_13 =:= nil orelse Okd_13 =:= []) of
                                                                                                                        true -> {values, nil, Ds};
                                                                                                                        false ->
                                                                                                                            Idx_7 = xaire_unwrap_strict_int(al_nth(1, Vals_22)),
                                                                                                                            case (Idx_7 =:= nil orelse Idx_7 =:= []) of
                                                                                                                                true -> {values, nil, [trap, "type", "h.struct.get expects int index"]};
                                                                                                                                false -> case al_truthy(xaire_tag_head_p(Ds, 'xaire-struct')) of
                                                                                                                                    true -> case ((not (Kname_3 =:= nil orelse Kname_3 =:= [])) andalso (not (Kname_3 =:= al_nth(1, Ds)))) of
                                                                                                                                        true -> {values, nil, [trap, "type", ("h.struct.get kind mismatch: expected " ++ Kname_3)]};
                                                                                                                                        false ->
                                                                                                                                            Fs_2 = al_nth(2, Ds),
                                                                                                                                            case ((Idx_7 < 0) orelse (Idx_7 >= xaire_list_len(Fs_2))) of
                                                                                                                                                true -> {values, nil, [trap, "bounds", "h.struct.get index out of bounds"]};
                                                                                                                                                false ->
                                                                                                                                                    {values, Ok2_30, Nenv_32} = xaire_bind_dsts_loop(Dsts, [al_nth(Idx_7, Fs_2)], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                                                                                                                                                    case (Ok2_30 =:= nil orelse Ok2_30 =:= []) of
                                                                                                                                                        true -> {values, nil, Nenv_32};
                                                                                                                                                        false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_32)}
                                                                                                                                                    end
                                                                                                                                            end
                                                                                                                                    end;
                                                                                                                                    false -> case (is_tuple(Ds) andalso element(1, Ds) =:= al_vec) of
                                                                                                                                        true -> case ((Idx_7 < 0) orelse (Idx_7 >= al_len(Ds))) of
                                                                                                                                            true -> {values, nil, [trap, "bounds", "h.struct.get index out of bounds"]};
                                                                                                                                            false ->
                                                                                                                                                {values, Ok2_31, Nenv_33} = xaire_bind_dsts_loop(Dsts, [al_at(Ds, Idx_7)], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                                                                                                                                                case (Ok2_31 =:= nil orelse Ok2_31 =:= []) of
                                                                                                                                                    true -> {values, nil, Nenv_33};
                                                                                                                                                    false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_33)}
                                                                                                                                                end
                                                                                                                                        end;
                                                                                                                                        false -> {values, nil, [trap, "type", "h.struct.get expects struct or vec"]}
                                                                                                                                    end
                                                                                                                                end
                                                                                                                            end
                                                                                                                    end
                                                                                                            end
                                                                                                    end;
                                                                                                    false -> case (Op =:= "h.clo.new") of
                                                                                                        true -> case ((xaire_list_len(Args) < 1) orelse al_null(al_nth(1, al_nth(0, Args)))) of
                                                                                                            true -> {values, nil, [trap, "arity", "h.clo.new expects closure fn name"]};
                                                                                                            false ->
                                                                                                                Cname = al_nth(1, al_nth(0, Args)),
                                                                                                                {values, Ok_24, Caps} = xaire_eval_ops_loop(al_cdr(Args), Env, Mdata, Vt, nil),
                                                                                                                case (Ok_24 =:= nil orelse Ok_24 =:= []) of
                                                                                                                    true -> {values, nil, Caps};
                                                                                                                    false ->
                                                                                                                        Clo = case (is_list(Cname) andalso (al_len(Cname) > 7) andalso (al_sub(Cname, 0, 7) =:= "__xa_b_")) of
                                                                                                                            true -> ['xaire-clo', al_sub(Cname, 7, al_len(Cname)), Caps, builtin];
                                                                                                                            false -> xaire_mk_clo(Cname, Caps)
                                                                                                                        end,
                                                                                                                        Res_15 = xaire_wrap_arena(Clo, Astk),
                                                                                                                        {values, Ok2_32, Nenv_34} = xaire_bind_dsts_loop(Dsts, [Res_15], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                                                                                                                        case (Ok2_32 =:= nil orelse Ok2_32 =:= []) of
                                                                                                                            true -> {values, nil, Nenv_34};
                                                                                                                            false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_34)}
                                                                                                                        end
                                                                                                                end
                                                                                                        end;
                                                                                                        false -> case (Op =:= "h.catch.enter") of
                                                                                                            true -> case ((xaire_list_len(Args) < 1) orelse (not (al_car(al_nth(0, Args)) =:= 'blk-ref'))) of
                                                                                                                true -> {values, nil, [trap, "arity", "h.catch.enter expects handler block"]};
                                                                                                                false ->
                                                                                                                    Bref = al_nth(0, Args),
                                                                                                                    Hname = al_nth(1, Bref),
                                                                                                                    HargOps = al_nth(2, Bref),
                                                                                                                    {values, Ok_25, Hargs} = xaire_eval_ops_loop(HargOps, Env, Mdata, Vt, nil),
                                                                                                                    case (Ok_25 =:= nil orelse Ok_25 =:= []) of
                                                                                                                        true -> {values, nil, Hargs};
                                                                                                                        false ->
                                                                                                                            Nenv_35 = xaire_save_result_count(Env, 'xaire-catch-results', Hname, nil),
                                                                                                                            Cf = [xaire_st_cfid(St), Fn, Hname, Nenv_35, xaire_list_len(Astk), Hargs, xaire_st_cur_clo(St)],
                                                                                                                            Nkstk = [Cf | xaire_st_kstk(St)],
                                                                                                                            {values, true, [Fn, Blk, al_wrap((Pc + 1)), Nenv_35, al_nth(4, St), Nkstk, Astk, Ngen, Dgen, al_nth(9, St), Mem, al_nth(11, St), al_nth(12, St), (al_nth(13, St) - 1), (al_nth(14, St) + 1), Mdata, Fmap, Chkf, al_nth(18, St), al_nth(19, St), al_nth(20, St), al_nth(21, St)]}
                                                                                                                    end
                                                                                                            end;
                                                                                                            false -> case (Op =:= "h.catch.exit") of
                                                                                                                true -> Kstk = xaire_st_kstk(St),
                                                                                                                case ((Kstk =:= nil orelse Kstk =:= []) orelse (not (al_nth(0, al_car(Kstk)) == xaire_st_cfid(St)))) of
                                                                                                                    true -> {values, nil, [trap, "user", "h.catch.exit without active catch frame in current call"]};
                                                                                                                    false ->
                                                                                                                        {values, Ok_26, Vals_23} = xaire_eval_ops_loop(Args, Env, Mdata, Vt, nil),
                                                                                                                        case (Ok_26 =:= nil orelse Ok_26 =:= []) of
                                                                                                                            true -> {values, nil, Vals_23};
                                                                                                                            false ->
                                                                                                                                {values, Ok2_33, Nenv_36} = case (Dsts =:= nil orelse Dsts =:= []) of
                                                                                                                                    true -> {values, true, Env};
                                                                                                                                    false -> xaire_bind_dsts_loop(Dsts, Vals_23, Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn))
                                                                                                                                end,
                                                                                                                                case (Ok2_33 =:= nil orelse Ok2_33 =:= []) of
                                                                                                                                    true -> {values, nil, Nenv_36};
                                                                                                                                    false -> {values, true, [Fn, Blk, al_wrap((Pc + 1)), xaire_save_result_count(Nenv_36, 'xaire-catch-results', al_nth(2, al_car(Kstk)), xaire_result_count_attr(al_nth(6, Inst), Args, Env)), al_nth(4, St), al_cdr(Kstk), Astk, Ngen, Dgen, al_nth(9, St), Mem, al_nth(11, St), al_nth(12, St), (al_nth(13, St) - 1), (al_nth(14, St) + 1), Mdata, Fmap, Chkf, al_nth(18, St), al_nth(19, St), al_nth(20, St), al_nth(21, St)]}
                                                                                                                                end
                                                                                                                        end
                                                                                                                end;
                                                                                                                false -> case (Op =:= "h.arena.enter") of
                                                                                                                    true -> Nastk = [[Ngen | xaire_st_cfid(St)] | Astk],
                                                                                                                    {values, true, [Fn, Blk, al_wrap((Pc + 1)), Env, al_nth(4, St), al_nth(5, St), Nastk, (Ngen + 1), Dgen, al_nth(9, St), Mem, al_nth(11, St), al_nth(12, St), (al_nth(13, St) - 1), (al_nth(14, St) + 1), Mdata, Fmap, Chkf, al_nth(18, St), al_nth(19, St), al_nth(20, St), al_nth(21, St)]};
                                                                                                                    false -> case (Op =:= "h.arena.exit") of
                                                                                                                        true -> case ((Astk =:= nil orelse Astk =:= []) orelse (not (al_cdr(al_car(Astk)) == xaire_st_cfid(St)))) of
                                                                                                                            true -> {values, nil, [trap, "user", "h.arena.exit without active arena in current frame"]};
                                                                                                                            false ->
                                                                                                                                {values, Ok_27, Vals_24} = xaire_eval_ops_loop(Args, Env, Mdata, Vt, nil),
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
                                                                                                                                                {values, Ok2_34, Nenv_37} = xaire_bind_dsts_loop(Dsts, EvacVals, Renv, Facts, Chkf, Ndgen, Nmem, al_nth(1, Fn)),
                                                                                                                                                case (Ok2_34 =:= nil orelse Ok2_34 =:= []) of
                                                                                                                                                    true -> {values, nil, Nenv_37};
                                                                                                                                                    false -> {values, true, [Fn, Blk, al_wrap((Pc + 1)), Nenv_37, al_nth(4, St), al_nth(5, St), RestAstk, Ngen, Ndgen, Nagen, Nmem, Nhp, al_nth(12, St), (al_nth(13, St) - 1), (al_nth(14, St) + 1), Mdata, Fmap, Chkf, al_nth(18, St), al_nth(19, St), Nasize, al_nth(21, St)]}
                                                                                                                                                end
                                                                                                                                        end
                                                                                                                                end
                                                                                                                        end;
                                                                                                                        false -> case (Op =:= "h.fuel") of
                                                                                                                            true -> {values, Ok1_1, Amt} = case (Args =:= nil orelse Args =:= []) of
                                                                                                                                true -> {values, true, 1};
                                                                                                                                false ->
                                                                                                                                    {values, Okv, Fv_2} = xaire_eval_op(al_nth(0, Args), Env, Mdata, Vt),
                                                                                                                                    case (Okv =:= nil orelse Okv =:= []) of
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
                                                                                                                                        false -> {values, true, [Fn, Blk, al_wrap((Pc + 1)), Env, al_nth(4, St), al_nth(5, St), Astk, Ngen, Dgen, al_nth(9, St), Mem, al_nth(11, St), al_nth(12, St), Nf, (al_nth(14, St) + Cost), Mdata, Fmap, Chkf, al_nth(18, St), al_nth(19, St), al_nth(20, St), al_nth(21, St)]}
                                                                                                                                    end
                                                                                                                                end
                                                                                                                            end;
                                                                                                                            false -> case (Op =:= "h.case") of
                                                                                                                                true -> case (xaire_list_len(Args) < 1) of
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
                                                                                                                                false -> case ((Op =:= "call") orelse (Op =:= "call.u")) of
                                                                                                                                    true -> case ((xaire_list_len(Args) < 1) orelse al_null(al_nth(1, al_nth(0, Args)))) of
                                                                                                                                        true -> {values, nil, [trap, "arity", (Op ++ " expects callee")]};
                                                                                                                                        false ->
                                                                                                                                            Cname_1 = al_nth(1, al_nth(0, Args)),
                                                                                                                                            Callee = maps:get(Cname_1, Fmap, nil),
                                                                                                                                            case (Callee =:= nil orelse Callee =:= []) of
                                                                                                                                                true -> {values, nil, [trap, "user", ("unknown function: " ++ Cname_1)]};
                                                                                                                                                false ->
                                                                                                                                                    {values, Ok_29, Vals_25} = xaire_eval_ops_loop(al_cdr(Args), Env, Mdata, Vt, nil),
                                                                                                                                                    case (Ok_29 =:= nil orelse Ok_29 =:= []) of
                                                                                                                                                        true -> {values, nil, Vals_25};
                                                                                                                                                        false -> xaire_exec_call(Callee, Vals_25, Dsts, nil, St)
                                                                                                                                                    end
                                                                                                                                            end
                                                                                                                                    end;
                                                                                                                                    false -> case (Op =:= "call.clo") of
                                                                                                                                        true -> case (xaire_list_len(Args) < 1) of
                                                                                                                                            true -> {values, nil, [trap, "arity", "call.clo expects closure"]};
                                                                                                                                            false ->
                                                                                                                                                {values, Ok_30, Vals_26} = xaire_eval_ops_loop(Args, Env, Mdata, Vt, nil),
                                                                                                                                                case (Ok_30 =:= nil orelse Ok_30 =:= []) of
                                                                                                                                                    true -> {values, nil, Vals_26};
                                                                                                                                                    false -> xaire_exec_clo_call(al_car(Vals_26), al_cdr(Vals_26), Dsts, nil, St)
                                                                                                                                                end
                                                                                                                                        end;
                                                                                                                                        false -> case (Op =:= "call.rt") of
                                                                                                                                            true -> case ((xaire_list_len(Args) < 1) orelse al_null(al_nth(1, al_nth(0, Args)))) of
                                                                                                                                                true -> {values, nil, [trap, "arity", "call.rt expects runtime fn"]};
                                                                                                                                                false ->
                                                                                                                                                    Rname = al_nth(1, al_nth(0, Args)),
                                                                                                                                                    Cfn = maps:get(al_nth(1, al_nth(0, Args)), Fmap, nil),
                                                                                                                                                    {values, Ok_31, Vals_27} = xaire_eval_ops_loop(al_cdr(Args), Env, Mdata, Vt, nil),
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
                                                                                                                                                                    false -> {values, Okr_1, Rvals} = xaire_call_rt(Rname, Vals_27, St),
                                                                                                                                                                    case (Okr_1 =:= nil orelse Okr_1 =:= []) of
                                                                                                                                                                        true -> {values, nil, Rvals};
                                                                                                                                                                        false ->
                                                                                                                                                                            {values, Ok2_35, Nenv_38} = xaire_bind_dsts_loop(Dsts, Rvals, Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                                                                                                                                                                            case (Ok2_35 =:= nil orelse Ok2_35 =:= []) of
                                                                                                                                                                                true -> {values, nil, Nenv_38};
                                                                                                                                                                                false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_38)}
                                                                                                                                                                            end
                                                                                                                                                                    end
                                                                                                                                                                end
                                                                                                                                                            end
                                                                                                                                                        end
                                                                                                                                                    end
                                                                                                                                            end;
                                                                                                                                            false -> case (Op =:= "h.mv.call") of
                                                                                                                                                true -> case (xaire_list_len(Args) < 1) of
                                                                                                                                                    true -> {values, nil, [trap, "arity", "h.mv.call expects target"]};
                                                                                                                                                    false ->
                                                                                                                                                        A0 = al_nth(0, Args),
                                                                                                                                                        case ((al_car(A0) =:= 'imm-sym') orelse (al_car(A0) =:= 'imm-str')) of
                                                                                                                                                            true ->
                                                                                                                                                                Cname_2 = al_nth(1, A0),
                                                                                                                                                                Callee_1 = maps:get(Cname_2, Fmap, nil),
                                                                                                                                                                case (Callee_1 =:= nil orelse Callee_1 =:= []) of
                                                                                                                                                                    true -> {values, nil, [trap, "user", ("h.mv.call unknown fn: " ++ Cname_2)]};
                                                                                                                                                                    false ->
                                                                                                                                                                        {values, Ok_32, Vals_28} = xaire_eval_ops_loop(al_cdr(Args), Env, Mdata, Vt, nil),
                                                                                                                                                                        case (Ok_32 =:= nil orelse Ok_32 =:= []) of
                                                                                                                                                                            true -> {values, nil, Vals_28};
                                                                                                                                                                            false -> xaire_exec_call(Callee_1, Vals_28, Dsts, nil, St)
                                                                                                                                                                        end
                                                                                                                                                                end;
                                                                                                                                                            false ->
                                                                                                                                                                {values, Ok_33, Vals_29} = xaire_eval_ops_loop(Args, Env, Mdata, Vt, nil),
                                                                                                                                                                case (Ok_33 =:= nil orelse Ok_33 =:= []) of
                                                                                                                                                                    true -> {values, nil, Vals_29};
                                                                                                                                                                    false -> xaire_exec_clo_call(al_car(Vals_29), al_cdr(Vals_29), Dsts, nil, St)
                                                                                                                                                                end
                                                                                                                                                        end
                                                                                                                                                end;
                                                                                                                                                false -> case ((Op =:= "l.add") orelse (Op =:= "l.sub") orelse (Op =:= "l.mul") orelse (Op =:= "l.and") orelse (Op =:= "l.or") orelse (Op =:= "l.xor") orelse (Op =:= "l.shl") orelse (Op =:= "l.shr") orelse (Op =:= "l.sar") orelse (Op =:= "l.sdiv") orelse (Op =:= "l.udiv") orelse (Op =:= "l.srem") orelse (Op =:= "l.urem") orelse (Op =:= "l.mulh") orelse (Op =:= "l.umulh") orelse (Op =:= "l.rotr32")) of
                                                                                                                                                    true -> case (xaire_list_len(Args) < 2) of
                                                                                                                                                        true -> {values, nil, [trap, "arity", (Op ++ " expects 2 args")]};
                                                                                                                                                        false ->
                                                                                                                                                            W = case (is_list(Dsts) andalso Dsts =/= []) of
                                                                                                                                                                true -> xaire_type_bits(al_nth(1, al_car(Dsts)));
                                                                                                                                                                false -> 64
                                                                                                                                                            end,
                                                                                                                                                            {values, Ok_34, Vals_30} = xaire_eval_ops_loop(Args, Env, Mdata, Vt, nil),
                                                                                                                                                            case (Ok_34 =:= nil orelse Ok_34 =:= []) of
                                                                                                                                                                true -> {values, nil, Vals_30};
                                                                                                                                                                false ->
                                                                                                                                                                    {values, Ok1_2, Ia} = xaire_req_int(al_nth(0, Vals_30), Op),
                                                                                                                                                                    case (Ok1_2 =:= nil orelse Ok1_2 =:= []) of
                                                                                                                                                                        true -> {values, nil, Ia};
                                                                                                                                                                        false ->
                                                                                                                                                                            {values, Ok2_36, Ib} = xaire_req_int(al_nth(1, Vals_30), Op),
                                                                                                                                                                            case (Ok2_36 =:= nil orelse Ok2_36 =:= []) of
                                                                                                                                                                                true -> {values, nil, Ib};
                                                                                                                                                                                false ->
                                                                                                                                                                                    {values, Ok3_3, Res_16} = xaire_eval_l_int2(Op, Ia, Ib, W),
                                                                                                                                                                                    case (Ok3_3 =:= nil orelse Ok3_3 =:= []) of
                                                                                                                                                                                        true -> {values, nil, Res_16};
                                                                                                                                                                                        false ->
                                                                                                                                                                                            {values, Ok4_3, Nenv_39} = xaire_bind_dsts_loop(Dsts, [Res_16], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                                                                                                                                                                                            case (Ok4_3 =:= nil orelse Ok4_3 =:= []) of
                                                                                                                                                                                                true -> {values, nil, Nenv_39};
                                                                                                                                                                                                false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_39)}
                                                                                                                                                                                            end
                                                                                                                                                                                    end
                                                                                                                                                                            end
                                                                                                                                                                    end
                                                                                                                                                            end
                                                                                                                                                    end;
                                                                                                                                                    false -> case ((Op =:= "l.add.ovf") orelse (Op =:= "l.sub.ovf") orelse (Op =:= "l.mul.ovf") orelse (Op =:= "l.add.c") orelse (Op =:= "l.sub.c")) of
                                                                                                                                                        true -> case (xaire_list_len(Args) < 2) of
                                                                                                                                                            true -> {values, nil, [trap, "arity", (Op ++ " expects 2 args")]};
                                                                                                                                                            false ->
                                                                                                                                                                {values, Ok_35, Vals_31} = xaire_eval_ops_loop(Args, Env, Mdata, Vt, nil),
                                                                                                                                                                case (Ok_35 =:= nil orelse Ok_35 =:= []) of
                                                                                                                                                                    true -> {values, nil, Vals_31};
                                                                                                                                                                    false ->
                                                                                                                                                                        {values, Ok1_3, Ia_1} = xaire_req_int(al_nth(0, Vals_31), Op),
                                                                                                                                                                        case (Ok1_3 =:= nil orelse Ok1_3 =:= []) of
                                                                                                                                                                            true -> {values, nil, Ia_1};
                                                                                                                                                                            false ->
                                                                                                                                                                                {values, Ok2_37, Ib_1} = xaire_req_int(al_nth(1, Vals_31), Op),
                                                                                                                                                                                case (Ok2_37 =:= nil orelse Ok2_37 =:= []) of
                                                                                                                                                                                    true -> {values, nil, Ib_1};
                                                                                                                                                                                    false ->
                                                                                                                                                                                        {values, Ok3_4, Res_17} = xaire_eval_l_ovf(Op, Ia_1, Ib_1),
                                                                                                                                                                                        case (Ok3_4 =:= nil orelse Ok3_4 =:= []) of
                                                                                                                                                                                            true -> {values, nil, Res_17};
                                                                                                                                                                                            false ->
                                                                                                                                                                                                {values, Ok4_4, Nenv_40} = xaire_bind_dsts_loop(Dsts, Res_17, Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                                                                                                                                                                                                case (Ok4_4 =:= nil orelse Ok4_4 =:= []) of
                                                                                                                                                                                                    true -> {values, nil, Nenv_40};
                                                                                                                                                                                                    false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_40)}
                                                                                                                                                                                                end
                                                                                                                                                                                        end
                                                                                                                                                                                end
                                                                                                                                                                        end
                                                                                                                                                                end
                                                                                                                                                        end;
                                                                                                                                                        false -> case ((Op =:= "l.not") orelse (Op =:= "l.neg") orelse (Op =:= "l.popcnt") orelse (Op =:= "l.clz") orelse (Op =:= "l.ctz") orelse (Op =:= "l.bswap")) of
                                                                                                                                                            true -> case (xaire_list_len(Args) < 1) of
                                                                                                                                                                true -> {values, nil, [trap, "arity", (Op ++ " expects 1 arg")]};
                                                                                                                                                                false ->
                                                                                                                                                                    W_1 = case (is_list(Dsts) andalso Dsts =/= []) of
                                                                                                                                                                        true -> xaire_type_bits(al_nth(1, al_car(Dsts)));
                                                                                                                                                                        false -> 64
                                                                                                                                                                    end,
                                                                                                                                                                    {values, Ok_36, Vals_32} = xaire_eval_ops_loop(Args, Env, Mdata, Vt, nil),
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
                                                                                                                                                                                    Res_18 = xaire_mk_int_typed(Rv_1, case (is_list(Dsts) andalso Dsts =/= []) of
    true -> al_nth(1, al_car(Dsts));
    false -> "i64"
end),
                                                                                                                                                                                    {values, Ok2_38, Nenv_41} = xaire_bind_dsts_loop(Dsts, [Res_18], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                                                                                                                                                                                    case (Ok2_38 =:= nil orelse Ok2_38 =:= []) of
                                                                                                                                                                                        true -> {values, nil, Nenv_41};
                                                                                                                                                                                        false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_41)}
                                                                                                                                                                                    end
                                                                                                                                                                            end
                                                                                                                                                                    end
                                                                                                                                                            end;
                                                                                                                                                            false -> case ((Op =:= "l.eq") orelse (Op =:= "l.ne") orelse (Op =:= "l.lt") orelse (Op =:= "l.le") orelse (Op =:= "l.gt") orelse (Op =:= "l.ge") orelse (Op =:= "l.ult") orelse (Op =:= "l.ule") orelse (Op =:= "l.ugt") orelse (Op =:= "l.uge")) of
                                                                                                                                                                true -> case (xaire_list_len(Args) < 2) of
                                                                                                                                                                    true -> {values, nil, [trap, "arity", (Op ++ " expects 2 args")]};
                                                                                                                                                                    false ->
                                                                                                                                                                        {values, Ok_37, Vals_33} = xaire_eval_ops_loop(Args, Env, Mdata, Vt, nil),
                                                                                                                                                                        case (Ok_37 =:= nil orelse Ok_37 =:= []) of
                                                                                                                                                                            true -> {values, nil, Vals_33};
                                                                                                                                                                            false ->
                                                                                                                                                                                {values, Ok1_5, Ia_2} = xaire_req_int(al_nth(0, Vals_33), Op),
                                                                                                                                                                                case (Ok1_5 =:= nil orelse Ok1_5 =:= []) of
                                                                                                                                                                                    true -> {values, nil, Ia_2};
                                                                                                                                                                                    false ->
                                                                                                                                                                                        {values, Ok2_39, Ib_2} = xaire_req_int(al_nth(1, Vals_33), Op),
                                                                                                                                                                                        case (Ok2_39 =:= nil orelse Ok2_39 =:= []) of
                                                                                                                                                                                            true -> {values, nil, Ib_2};
                                                                                                                                                                                            false ->
                                                                                                                                                                                                Res_19 = xaire_eval_l_cmp(Op, Ia_2, Ib_2),
                                                                                                                                                                                                {values, Ok3_5, Nenv_42} = xaire_bind_dsts_loop(Dsts, [Res_19], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                                                                                                                                                                                                case (Ok3_5 =:= nil orelse Ok3_5 =:= []) of
                                                                                                                                                                                                    true -> {values, nil, Nenv_42};
                                                                                                                                                                                                    false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_42)}
                                                                                                                                                                                                end
                                                                                                                                                                                        end
                                                                                                                                                                                end
                                                                                                                                                                        end
                                                                                                                                                                end;
                                                                                                                                                                false -> case (Op =:= "l.select") of
                                                                                                                                                                    true -> case (xaire_list_len(Args) < 3) of
                                                                                                                                                                        true -> {values, nil, [trap, "arity", "l.select expects 3 args"]};
                                                                                                                                                                        false ->
                                                                                                                                                                            {values, Ok_38, Vals_34} = xaire_eval_ops_loop(Args, Env, Mdata, Vt, nil),
                                                                                                                                                                            case (Ok_38 =:= nil orelse Ok_38 =:= []) of
                                                                                                                                                                                true -> {values, nil, Vals_34};
                                                                                                                                                                                false ->
                                                                                                                                                                                    Res_20 = case al_truthy(xaire_b1_true_p(al_nth(0, Vals_34))) of
                                                                                                                                                                                        true -> al_nth(1, Vals_34);
                                                                                                                                                                                        false -> al_nth(2, Vals_34)
                                                                                                                                                                                    end,
                                                                                                                                                                                    {values, Ok2_40, Nenv_43} = xaire_bind_dsts_loop(Dsts, [Res_20], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                                                                                                                                                                                    case (Ok2_40 =:= nil orelse Ok2_40 =:= []) of
                                                                                                                                                                                        true -> {values, nil, Nenv_43};
                                                                                                                                                                                        false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_43)}
                                                                                                                                                                                    end
                                                                                                                                                                            end
                                                                                                                                                                    end;
                                                                                                                                                                    false -> case ((Op =:= "l.zext") orelse (Op =:= "l.sext") orelse (Op =:= "l.trunc")) of
                                                                                                                                                                        true -> Dty = case (is_list(Dsts) andalso Dsts =/= []) of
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
                                                                                                                                                                                {values, Ok_39, Vals_35} = xaire_eval_ops_loop(Rem_1, Env, Mdata, Vt, nil),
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
                                                                                                                                                                                                Res_21 = xaire_mk_int_typed(Rv_2, Mty),
                                                                                                                                                                                                {values, Ok2_41, Nenv_44} = xaire_bind_dsts_loop(Dsts, [Res_21], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                                                                                                                                                                                                case (Ok2_41 =:= nil orelse Ok2_41 =:= []) of
                                                                                                                                                                                                    true -> {values, nil, Nenv_44};
                                                                                                                                                                                                    false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_44)}
                                                                                                                                                                                                end
                                                                                                                                                                                        end
                                                                                                                                                                                end
                                                                                                                                                                        end;
                                                                                                                                                                        false -> case (Op =:= "l.bitcast") of
                                                                                                                                                                            true -> Dty_1 = case (is_list(Dsts) andalso Dsts =/= []) of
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
                                                                                                                                                                                    {values, Ok_40, Vals_36} = xaire_eval_ops_loop(Rem_2, Env, Mdata, Vt, nil),
                                                                                                                                                                                    case (Ok_40 =:= nil orelse Ok_40 =:= []) of
                                                                                                                                                                                        true -> {values, nil, Vals_36};
                                                                                                                                                                                        false ->
                                                                                                                                                                                            V0_1 = al_nth(0, Vals_36),
                                                                                                                                                                                            {values, Okr_2, Res_22} = case ((Mty_1 =:= "f64") andalso ((Sty_1 =:= "i64") orelse al_truthy(xaire_tag_head_p(V0_1, 'xaire-i64')))) of
                                                                                                                                                                                                true -> {values, Oki_7, Iv_2} = xaire_req_int(V0_1, Op),
                                                                                                                                                                                                case (Oki_7 =:= nil orelse Oki_7 =:= []) of
                                                                                                                                                                                                    true -> {values, nil, Iv_2};
                                                                                                                                                                                                    false -> {values, true, xaire_mk_f64(xaire_bits_to_f64(Iv_2))}
                                                                                                                                                                                                end;
                                                                                                                                                                                                false -> case ((Mty_1 =:= "i64") andalso ((Sty_1 =:= "f64") orelse al_truthy(xaire_tag_head_p(V0_1, 'xaire-f64')))) of
                                                                                                                                                                                                    true -> {values, Okf, Fv_3} = xaire_req_f64(V0_1, Op),
                                                                                                                                                                                                    case (Okf =:= nil orelse Okf =:= []) of
                                                                                                                                                                                                        true -> {values, nil, Fv_3};
                                                                                                                                                                                                        false -> {values, true, xaire_mk_i64(xaire_f64_to_bits(Fv_3))}
                                                                                                                                                                                                    end;
                                                                                                                                                                                                    false -> case ((Mty_1 =:= "f32") andalso ((Sty_1 =:= "i32") orelse al_truthy(xaire_tag_head_p(V0_1, 'xaire-i64')))) of
                                                                                                                                                                                                        true -> {values, Oki_8, Iv_3} = xaire_req_int(V0_1, Op),
                                                                                                                                                                                                        case (Oki_8 =:= nil orelse Oki_8 =:= []) of
                                                                                                                                                                                                            true -> {values, nil, Iv_3};
                                                                                                                                                                                                            false -> {values, true, xaire_mk_f64(xaire_bits32_to_f64(Iv_3))}
                                                                                                                                                                                                        end;
                                                                                                                                                                                                        false -> case ((Mty_1 =:= "i32") andalso ((Sty_1 =:= "f32") orelse al_truthy(xaire_tag_head_p(V0_1, 'xaire-f64')))) of
                                                                                                                                                                                                            true -> {values, Okf_1, Fv_4} = xaire_req_f64(V0_1, Op),
                                                                                                                                                                                                            case (Okf_1 =:= nil orelse Okf_1 =:= []) of
                                                                                                                                                                                                                true -> {values, nil, Fv_4};
                                                                                                                                                                                                                false -> {values, true, xaire_mk_int_typed(xaire_f64_to_bits32(Fv_4), "i32")}
                                                                                                                                                                                                            end;
                                                                                                                                                                                                            false -> case ((Mty_1 =:= "ptr") andalso ((Sty_1 =:= "i64") orelse al_truthy(xaire_tag_head_p(V0_1, 'xaire-i64')))) of
                                                                                                                                                                                                                true -> {values, Oki_9, Iv_4} = xaire_req_int(V0_1, Op),
                                                                                                                                                                                                                case (Oki_9 =:= nil orelse Oki_9 =:= []) of
                                                                                                                                                                                                                    true -> {values, nil, Iv_4};
                                                                                                                                                                                                                    false -> {values, true, xaire_mk_ptr(Iv_4)}
                                                                                                                                                                                                                end;
                                                                                                                                                                                                                false -> case ((Mty_1 =:= "i64") andalso ((Sty_1 =:= "ptr") orelse al_truthy(xaire_tag_head_p(V0_1, 'xaire-ptr')))) of
                                                                                                                                                                                                                    true -> {values, Oki_10, Iv_5} = xaire_req_int(V0_1, Op),
                                                                                                                                                                                                                    case (Oki_10 =:= nil orelse Oki_10 =:= []) of
                                                                                                                                                                                                                        true -> {values, nil, Iv_5};
                                                                                                                                                                                                                        false -> {values, true, xaire_mk_i64(Iv_5)}
                                                                                                                                                                                                                    end;
                                                                                                                                                                                                                    false -> case ((Mty_1 =:= "i64") andalso ((Sty_1 =:= "val") orelse (not al_truthy(xaire_raw_p(V0_1))))) of
                                                                                                                                                                                                                        true -> {values, Okd_15, Dv_9} = xaire_deref(V0_1, Dgen),
                                                                                                                                                                                                                        case (Okd_15 =:= nil orelse Okd_15 =:= []) of
                                                                                                                                                                                                                            true -> {values, nil, Dv_9};
                                                                                                                                                                                                                            false -> {values, true, xaire_mk_i64(xaire_val_to_word64(Dv_9))}
                                                                                                                                                                                                                        end;
                                                                                                                                                                                                                        false -> case ((Mty_1 =:= "val") andalso ((Sty_1 =:= "i64") orelse al_truthy(xaire_tag_head_p(V0_1, 'xaire-i64')) orelse al_truthy(xaire_tag_head_p(V0_1, 'xaire-ptr')))) of
                                                                                                                                                                                                                            true -> {values, Oki_11, Iv_6} = xaire_req_int(V0_1, Op),
                                                                                                                                                                                                                            case (Oki_11 =:= nil orelse Oki_11 =:= []) of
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
                                                                                                                                                                                                true -> {values, nil, Res_22};
                                                                                                                                                                                                false ->
                                                                                                                                                                                                    {values, Ok2_42, Nenv_45} = xaire_bind_dsts_loop(Dsts, [Res_22], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                                                                                                                                                                                                    case (Ok2_42 =:= nil orelse Ok2_42 =:= []) of
                                                                                                                                                                                                        true -> {values, nil, Nenv_45};
                                                                                                                                                                                                        false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_45)}
                                                                                                                                                                                                    end
                                                                                                                                                                                            end
                                                                                                                                                                                    end
                                                                                                                                                                            end;
                                                                                                                                                                            false -> case (Op =:= "l.val.bits") of
                                                                                                                                                                                true -> case (xaire_list_len(Args) < 1) of
                                                                                                                                                                                    true -> {values, nil, [trap, "arity", "l.val.bits expects 1 operand"]};
                                                                                                                                                                                    false ->
                                                                                                                                                                                        {values, Ok_41, Vals_37} = xaire_eval_ops_loop(Args, Env, Mdata, Vt, nil),
                                                                                                                                                                                        case (Ok_41 =:= nil orelse Ok_41 =:= []) of
                                                                                                                                                                                            true -> {values, nil, Vals_37};
                                                                                                                                                                                            false ->
                                                                                                                                                                                                {values, Okd_16, Dv_10} = xaire_deref(al_nth(0, Vals_37), Dgen),
                                                                                                                                                                                                case (Okd_16 =:= nil orelse Okd_16 =:= []) of
                                                                                                                                                                                                    true -> {values, nil, Dv_10};
                                                                                                                                                                                                    false ->
                                                                                                                                                                                                        W64 = case (al_truthy(xaire_tag_head_p(Dv_10, 'xaire-href')) orelse al_truthy(xaire_tag_head_p(Dv_10, 'xaire-ptr')) orelse al_truthy(xaire_tag_head_p(Dv_10, 'xaire-i64')) orelse al_truthy(xaire_tag_head_p(Dv_10, 'xaire-f64')) orelse al_truthy(xaire_tag_head_p(Dv_10, 'xaire-b1')) orelse (Dv_10 =:= nil orelse Dv_10 =:= []) orelse (Dv_10 =:= true) orelse al_truthy(xaire_fixnum_p(Dv_10))) of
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
                                                                                                                                                                                                                                    false -> case ((is_list(Dv_10) andalso Dv_10 =/= []) andalso (not al_truthy(xaire_raw_p(Dv_10))) andalso (not al_truthy(xaire_special_val_p(Dv_10)))) of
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
                                                                                                                                                                                                        {values, Ok2_43, Nenv_46} = xaire_bind_dsts_loop(Dsts, [xaire_mk_i64(W64)], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                                                                                                                                                                                                        case (Ok2_43 =:= nil orelse Ok2_43 =:= []) of
                                                                                                                                                                                                            true -> {values, nil, Nenv_46};
                                                                                                                                                                                                            false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_46)}
                                                                                                                                                                                                        end
                                                                                                                                                                                                end
                                                                                                                                                                                        end
                                                                                                                                                                                end;
                                                                                                                                                                                false -> case (Op =:= "l.fix.word") of
                                                                                                                                                                                    true -> case (xaire_list_len(Args) < 1) of
                                                                                                                                                                                        true -> {values, nil, [trap, "arity", "l.fix.word expects 1 operand"]};
                                                                                                                                                                                        false ->
                                                                                                                                                                                            {values, Ok_42, Vals_38} = xaire_eval_ops_loop(Args, Env, Mdata, Vt, nil),
                                                                                                                                                                                            case (Ok_42 =:= nil orelse Ok_42 =:= []) of
                                                                                                                                                                                                true -> {values, nil, Vals_38};
                                                                                                                                                                                                false ->
                                                                                                                                                                                                    {values, Oki_12, W_2} = xaire_req_int(al_nth(0, Vals_38), Op),
                                                                                                                                                                                                    case (Oki_12 =:= nil orelse Oki_12 =:= []) of
                                                                                                                                                                                                        true -> {values, nil, W_2};
                                                                                                                                                                                                        false ->
                                                                                                                                                                                                            Masked = xaire_u64_and(xaire_uwrap(W_2, 64), (18446744073709551616 - 8)),
                                                                                                                                                                                                            {values, Ok2_44, Nenv_47} = xaire_bind_dsts_loop(Dsts, [xaire_word64_to_val(Masked)], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                                                                                                                                                                                                            case (Ok2_44 =:= nil orelse Ok2_44 =:= []) of
                                                                                                                                                                                                                true -> {values, nil, Nenv_47};
                                                                                                                                                                                                                false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_47)}
                                                                                                                                                                                                            end
                                                                                                                                                                                                    end
                                                                                                                                                                                            end
                                                                                                                                                                                    end;
                                                                                                                                                                                    false -> case ((Op =:= "l.fadd") orelse (Op =:= "l.fsub") orelse (Op =:= "l.fmul") orelse (Op =:= "l.fdiv") orelse (Op =:= "l.fsqrt") orelse (Op =:= "l.fma") orelse (Op =:= "l.cvt.i64.f64") orelse (Op =:= "l.cvt.f64.i64") orelse (Op =:= "l.cvt.f32.f64") orelse (Op =:= "l.cvt.f64.f32")) of
                                                                                                                                                                                        true -> D0ty = case (is_list(Dsts) andalso Dsts =/= []) of
                                                                                                                                                                                            true -> al_nth(1, al_car(Dsts));
                                                                                                                                                                                            false -> "f64"
                                                                                                                                                                                        end,
                                                                                                                                                                                        {values, Ok_43, Vals_39} = xaire_eval_ops_loop(Args, Env, Mdata, Vt, nil),
                                                                                                                                                                                        case (Ok_43 =:= nil orelse Ok_43 =:= []) of
                                                                                                                                                                                            true -> {values, nil, Vals_39};
                                                                                                                                                                                            false ->
                                                                                                                                                                                                {values, Ok3_6, Res_23} = xaire_eval_l_float(Op, Vals_39, D0ty),
                                                                                                                                                                                                case (Ok3_6 =:= nil orelse Ok3_6 =:= []) of
                                                                                                                                                                                                    true -> {values, nil, Res_23};
                                                                                                                                                                                                    false ->
                                                                                                                                                                                                        {values, Ok4_5, Nenv_48} = xaire_bind_dsts_loop(Dsts, [Res_23], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                                                                                                                                                                                                        case (Ok4_5 =:= nil orelse Ok4_5 =:= []) of
                                                                                                                                                                                                            true -> {values, nil, Nenv_48};
                                                                                                                                                                                                            false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_48)}
                                                                                                                                                                                                        end
                                                                                                                                                                                                end
                                                                                                                                                                                        end;
                                                                                                                                                                                        false -> case (Op =:= "l.fcmp") of
                                                                                                                                                                                            true -> HasP = ((is_list(Args) andalso Args =/= []) andalso (al_car(al_car(Args)) =:= 'imm-sym')),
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
                                                                                                                                                                                                    {values, Ok_44, Vals_40} = xaire_eval_ops_loop(Rem_3, Env, Mdata, Vt, nil),
                                                                                                                                                                                                    case (Ok_44 =:= nil orelse Ok_44 =:= []) of
                                                                                                                                                                                                        true -> {values, nil, Vals_40};
                                                                                                                                                                                                        false ->
                                                                                                                                                                                                            {values, Ok1_7, Fa} = xaire_req_f64(al_nth(0, Vals_40), Op),
                                                                                                                                                                                                            case (Ok1_7 =:= nil orelse Ok1_7 =:= []) of
                                                                                                                                                                                                                true -> {values, nil, Fa};
                                                                                                                                                                                                                false ->
                                                                                                                                                                                                                    {values, Ok2_45, Fb} = xaire_req_f64(al_nth(1, Vals_40), Op),
                                                                                                                                                                                                                    case (Ok2_45 =:= nil orelse Ok2_45 =:= []) of
                                                                                                                                                                                                                        true -> {values, nil, Fb};
                                                                                                                                                                                                                        false ->
                                                                                                                                                                                                                            Res_24 = xaire_mk_b1(xaire_fcmp(Pred, Fa, Fb)),
                                                                                                                                                                                                                            {values, Ok3_7, Nenv_49} = xaire_bind_dsts_loop(Dsts, [Res_24], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                                                                                                                                                                                                                            case (Ok3_7 =:= nil orelse Ok3_7 =:= []) of
                                                                                                                                                                                                                                true -> {values, nil, Nenv_49};
                                                                                                                                                                                                                                false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_49)}
                                                                                                                                                                                                                            end
                                                                                                                                                                                                                    end
                                                                                                                                                                                                            end
                                                                                                                                                                                                    end
                                                                                                                                                                                            end;
                                                                                                                                                                                            false -> case (Op =:= "l.cycles") of
                                                                                                                                                                                                true -> {values, Ok2_46, Nenv_50} = xaire_bind_dsts_loop(Dsts, [xaire_mk_i64(xaire_st_cyc(St))], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                                                                                                                                                                                                case (Ok2_46 =:= nil orelse Ok2_46 =:= []) of
                                                                                                                                                                                                    true -> {values, nil, Nenv_50};
                                                                                                                                                                                                    false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_50)}
                                                                                                                                                                                                end;
                                                                                                                                                                                                false -> case (Op =:= "l.clo.self") of
                                                                                                                                                                                                    true -> Cclo = xaire_st_cur_clo(St),
                                                                                                                                                                                                    case (Cclo =:= nil orelse Cclo =:= []) of
                                                                                                                                                                                                        true -> {values, nil, [trap, "type", "l.clo.self called outside closure invocation"]};
                                                                                                                                                                                                        false ->
                                                                                                                                                                                                            {values, Ok2_47, Nenv_51} = xaire_bind_dsts_loop(Dsts, [Cclo], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                                                                                                                                                                                                            case (Ok2_47 =:= nil orelse Ok2_47 =:= []) of
                                                                                                                                                                                                                true -> {values, nil, Nenv_51};
                                                                                                                                                                                                                false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_51)}
                                                                                                                                                                                                            end
                                                                                                                                                                                                    end;
                                                                                                                                                                                                    false -> case (Op =:= "l.cpu.has") of
                                                                                                                                                                                                        true -> case ((xaire_list_len(Args) < 1) orelse al_null(al_nth(1, al_nth(0, Args)))) of
                                                                                                                                                                                                            true -> {values, nil, [trap, "arity", "l.cpu.has expects feature name"]};
                                                                                                                                                                                                            false ->
                                                                                                                                                                                                                Feat = al_nth(1, al_nth(0, Args)),
                                                                                                                                                                                                                {values, Ok2_48, Nenv_52} = xaire_bind_dsts_loop(Dsts, [xaire_mk_b1(xaire_cpu_has_p(Feat))], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                                                                                                                                                                                                                case (Ok2_48 =:= nil orelse Ok2_48 =:= []) of
                                                                                                                                                                                                                    true -> {values, nil, Nenv_52};
                                                                                                                                                                                                                    false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_52)}
                                                                                                                                                                                                                end
                                                                                                                                                                                                        end;
                                                                                                                                                                                                        false -> case (Op =:= "l.ptr.to.i64") of
                                                                                                                                                                                                            true -> case (xaire_list_len(Args) < 1) of
                                                                                                                                                                                                                true -> {values, nil, [trap, "arity", "l.ptr.to.i64 expects 1 operand"]};
                                                                                                                                                                                                                false ->
                                                                                                                                                                                                                    {values, Ok_45, Vals_41} = xaire_eval_ops_loop(Args, Env, Mdata, Vt, nil),
                                                                                                                                                                                                                    case (Ok_45 =:= nil orelse Ok_45 =:= []) of
                                                                                                                                                                                                                        true -> {values, nil, Vals_41};
                                                                                                                                                                                                                        false ->
                                                                                                                                                                                                                            {values, Oki_13, Iv_7} = xaire_req_int(al_nth(0, Vals_41), Op),
                                                                                                                                                                                                                            case (Oki_13 =:= nil orelse Oki_13 =:= []) of
                                                                                                                                                                                                                                true -> {values, nil, Iv_7};
                                                                                                                                                                                                                                false ->
                                                                                                                                                                                                                                    {values, Ok2_49, Nenv_53} = xaire_bind_dsts_loop(Dsts, [xaire_mk_i64(Iv_7)], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                                                                                                                                                                                                                                    case (Ok2_49 =:= nil orelse Ok2_49 =:= []) of
                                                                                                                                                                                                                                        true -> {values, nil, Nenv_53};
                                                                                                                                                                                                                                        false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_53)}
                                                                                                                                                                                                                                    end
                                                                                                                                                                                                                            end
                                                                                                                                                                                                                    end
                                                                                                                                                                                                            end;
                                                                                                                                                                                                            false -> case (Op =:= "l.i64.to.ptr") of
                                                                                                                                                                                                                true -> case (xaire_list_len(Args) < 1) of
                                                                                                                                                                                                                    true -> {values, nil, [trap, "arity", "l.i64.to.ptr expects 1 operand"]};
                                                                                                                                                                                                                    false ->
                                                                                                                                                                                                                        {values, Ok_46, Vals_42} = xaire_eval_ops_loop(Args, Env, Mdata, Vt, nil),
                                                                                                                                                                                                                        case (Ok_46 =:= nil orelse Ok_46 =:= []) of
                                                                                                                                                                                                                            true -> {values, nil, Vals_42};
                                                                                                                                                                                                                            false ->
                                                                                                                                                                                                                                {values, Oki_14, Iv_8} = xaire_req_int(al_nth(0, Vals_42), Op),
                                                                                                                                                                                                                                case (Oki_14 =:= nil orelse Oki_14 =:= []) of
                                                                                                                                                                                                                                    true -> {values, nil, Iv_8};
                                                                                                                                                                                                                                    false ->
                                                                                                                                                                                                                                        {values, Ok2_50, Nenv_54} = xaire_bind_dsts_loop(Dsts, [xaire_mk_ptr(Iv_8)], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                                                                                                                                                                                                                                        case (Ok2_50 =:= nil orelse Ok2_50 =:= []) of
                                                                                                                                                                                                                                            true -> {values, nil, Nenv_54};
                                                                                                                                                                                                                                            false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_54)}
                                                                                                                                                                                                                                        end
                                                                                                                                                                                                                                end
                                                                                                                                                                                                                        end
                                                                                                                                                                                                                end;
                                                                                                                                                                                                                false -> case (Op =:= "l.ptr.add") of
                                                                                                                                                                                                                    true -> case (xaire_list_len(Args) < 2) of
                                                                                                                                                                                                                        true -> {values, nil, [trap, "arity", "l.ptr.add expects 2 operands"]};
                                                                                                                                                                                                                        false ->
                                                                                                                                                                                                                            {values, Ok_47, Vals_43} = xaire_eval_ops_loop(Args, Env, Mdata, Vt, nil),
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
                                                                                                                                                                                                                                                    {values, Ok2_51, Nenv_55} = xaire_bind_dsts_loop(Dsts, [xaire_mk_ptr((B + Off))], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                                                                                                                                                                                                                                                    case (Ok2_51 =:= nil orelse Ok2_51 =:= []) of
                                                                                                                                                                                                                                                        true -> {values, nil, Nenv_55};
                                                                                                                                                                                                                                                        false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_55)}
                                                                                                                                                                                                                                                    end
                                                                                                                                                                                                                                            end
                                                                                                                                                                                                                                    end
                                                                                                                                                                                                                            end
                                                                                                                                                                                                                    end;
                                                                                                                                                                                                                    false -> case (Op =:= "l.val.from.i64") of
                                                                                                                                                                                                                        true -> case (xaire_list_len(Args) < 1) of
                                                                                                                                                                                                                            true -> {values, nil, [trap, "arity", "l.val.from.i64 expects 1 operand"]};
                                                                                                                                                                                                                            false ->
                                                                                                                                                                                                                                {values, Ok_48, Vals_44} = xaire_eval_ops_loop(Args, Env, Mdata, Vt, nil),
                                                                                                                                                                                                                                case (Ok_48 =:= nil orelse Ok_48 =:= []) of
                                                                                                                                                                                                                                    true -> {values, nil, Vals_44};
                                                                                                                                                                                                                                    false ->
                                                                                                                                                                                                                                        {values, Oki_15, W_3} = xaire_req_int(al_nth(0, Vals_44), Op),
                                                                                                                                                                                                                                        case (Oki_15 =:= nil orelse Oki_15 =:= []) of
                                                                                                                                                                                                                                            true -> {values, nil, W_3};
                                                                                                                                                                                                                                            false ->
                                                                                                                                                                                                                                                {values, Ok2_52, Nenv_56} = xaire_bind_dsts_loop(Dsts, [xaire_word64_to_val(xaire_uwrap(W_3, 64))], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                                                                                                                                                                                                                                                case (Ok2_52 =:= nil orelse Ok2_52 =:= []) of
                                                                                                                                                                                                                                                    true -> {values, nil, Nenv_56};
                                                                                                                                                                                                                                                    false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_56)}
                                                                                                                                                                                                                                                end
                                                                                                                                                                                                                                        end
                                                                                                                                                                                                                                end
                                                                                                                                                                                                                        end;
                                                                                                                                                                                                                        false -> case (Op =:= "l.hp.get") of
                                                                                                                                                                                                                            true -> {values, Ok2_53, Nenv_57} = xaire_bind_dsts_loop(Dsts, [xaire_mk_i64(xaire_st_hp(St))], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                                                                                                                                                                                                                            case (Ok2_53 =:= nil orelse Ok2_53 =:= []) of
                                                                                                                                                                                                                                true -> {values, nil, Nenv_57};
                                                                                                                                                                                                                                false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_57)}
                                                                                                                                                                                                                            end;
                                                                                                                                                                                                                            false -> case (Op =:= "l.hp.set") of
                                                                                                                                                                                                                                true -> case (xaire_list_len(Args) < 1) of
                                                                                                                                                                                                                                    true -> {values, nil, [trap, "arity", "l.hp.set expects 1 operand"]};
                                                                                                                                                                                                                                    false ->
                                                                                                                                                                                                                                        {values, Ok_49, Vals_45} = xaire_eval_ops_loop(Args, Env, Mdata, Vt, nil),
                                                                                                                                                                                                                                        case (Ok_49 =:= nil orelse Ok_49 =:= []) of
                                                                                                                                                                                                                                            true -> {values, nil, Vals_45};
                                                                                                                                                                                                                                            false ->
                                                                                                                                                                                                                                                {values, Oki_16, Nhp_1} = xaire_req_int(al_nth(0, Vals_45), Op),
                                                                                                                                                                                                                                                case (Oki_16 =:= nil orelse Oki_16 =:= []) of
                                                                                                                                                                                                                                                    true -> {values, nil, Nhp_1};
                                                                                                                                                                                                                                                    false -> {values, true, xaire_st_with_mem(St, al_wrap((Pc + 1)), Env, xaire_st_agen(St), Mem, xaire_uwrap(Nhp_1, 64), xaire_st_tc(St), 1, xaire_st_asize(St))}
                                                                                                                                                                                                                                                end
                                                                                                                                                                                                                                        end
                                                                                                                                                                                                                                end;
                                                                                                                                                                                                                                false -> case (Op =:= "l.hl.get") of
                                                                                                                                                                                                                                    true -> Tc = xaire_st_tc(St),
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
                                                                                                                                                                                                                                    {values, Ok2_54, Nenv_58} = xaire_bind_dsts_loop(Dsts, [xaire_mk_i64(Hl)], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                                                                                                                                                                                                                                    case (Ok2_54 =:= nil orelse Ok2_54 =:= []) of
                                                                                                                                                                                                                                        true -> {values, nil, Nenv_58};
                                                                                                                                                                                                                                        false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_58)}
                                                                                                                                                                                                                                    end;
                                                                                                                                                                                                                                    false -> case (Op =:= "l.hl.set") of
                                                                                                                                                                                                                                        true -> case (xaire_list_len(Args) < 1) of
                                                                                                                                                                                                                                            true -> {values, nil, [trap, "arity", "l.hl.set expects 1 operand"]};
                                                                                                                                                                                                                                            false ->
                                                                                                                                                                                                                                                {values, Ok_50, Vals_46} = xaire_eval_ops_loop(Args, Env, Mdata, Vt, nil),
                                                                                                                                                                                                                                                case (Ok_50 =:= nil orelse Ok_50 =:= []) of
                                                                                                                                                                                                                                                    true -> {values, nil, Vals_46};
                                                                                                                                                                                                                                                    false ->
                                                                                                                                                                                                                                                        {values, Oki_17, Nhl} = xaire_req_int(al_nth(0, Vals_46), Op),
                                                                                                                                                                                                                                                        case (Oki_17 =:= nil orelse Oki_17 =:= []) of
                                                                                                                                                                                                                                                            true -> {values, nil, Nhl};
                                                                                                                                                                                                                                                            false ->
                                                                                                                                                                                                                                                                Ntc = al_put(xaire_st_tc(St), -1, xaire_uwrap(Nhl, 64)),
                                                                                                                                                                                                                                                                {values, true, xaire_st_with_mem(St, al_wrap((Pc + 1)), Env, xaire_st_agen(St), Mem, xaire_st_hp(St), Ntc, 1, xaire_st_asize(St))}
                                                                                                                                                                                                                                                        end
                                                                                                                                                                                                                                                end
                                                                                                                                                                                                                                        end;
                                                                                                                                                                                                                                        false -> case (Op =:= "l.fp.get") of
                                                                                                                                                                                                                                            true -> Fp = (140737488355328 - ((1 + xaire_st_cfid(St)) * 64)),
                                                                                                                                                                                                                                            {values, Ok2_55, Nenv_59} = xaire_bind_dsts_loop(Dsts, [xaire_mk_i64(Fp)], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                                                                                                                                                                                                                                            case (Ok2_55 =:= nil orelse Ok2_55 =:= []) of
                                                                                                                                                                                                                                                true -> {values, nil, Nenv_59};
                                                                                                                                                                                                                                                false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_59)}
                                                                                                                                                                                                                                            end;
                                                                                                                                                                                                                                            false -> case (Op =:= "l.sym.addr") of
                                                                                                                                                                                                                                                true -> case ((xaire_list_len(Args) < 1) orelse (not (al_car(al_nth(0, Args)) =:= 'imm-sym')) orelse (not is_list(al_nth(1, al_nth(0, Args))))) of
                                                                                                                                                                                                                                                    true -> {values, nil, [trap, "arity", "l.sym.addr expects (sym LABEL)"]};
                                                                                                                                                                                                                                                    false ->
                                                                                                                                                                                                                                                        Sname = al_nth(1, al_nth(0, Args)),
                                                                                                                                                                                                                                                        Addr_2 = (4194304 + (xaire_str_hash56(("SYM:" ++ Sname)) * 8)),
                                                                                                                                                                                                                                                        {values, Ok2_56, Nenv_60} = xaire_bind_dsts_loop(Dsts, [xaire_mk_i64(Addr_2)], Env, Facts, Chkf, Dgen, Mem, al_nth(1, Fn)),
                                                                                                                                                                                                                                                        case (Ok2_56 =:= nil orelse Ok2_56 =:= []) of
                                                                                                                                                                                                                                                            true -> {values, nil, Nenv_60};
                                                                                                                                                                                                                                                            false -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Nenv_60)}
                                                                                                                                                                                                                                                        end
                                                                                                                                                                                                                                                end;
                                                                                                                                                                                                                                                false -> case (Op =:= "l.alloca") of
                                                                                                                                                                                                                                                    true -> case (xaire_list_len(Args) < 1) of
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
                                                                                                                                                                                                                                                                            Res_25 = xaire_mk_ptr(Base),
                                                                                                                                                                                                                                                                            {values, Ok2_57, Nenv_61} = xaire_bind_dsts_loop(Dsts, [Res_25], Env, Facts, Chkf, Dgen, M1, al_nth(1, Fn)),
                                                                                                                                                                                                                                                                            case (Ok2_57 =:= nil orelse Ok2_57 =:= []) of
                                                                                                                                                                                                                                                                                true -> {values, nil, Nenv_61};
                                                                                                                                                                                                                                                                                false -> {values, true, xaire_st_with_mem(St, al_wrap((Pc + 1)), Nenv_61, xaire_st_agen(St), M1, xaire_st_hp(St), Ntc_1, 1, xaire_st_asize(St))}
                                                                                                                                                                                                                                                                            end
                                                                                                                                                                                                                                                                        end
                                                                                                                                                                                                                                                                    end
                                                                                                                                                                                                                                                            end
                                                                                                                                                                                                                                                    end;
                                                                                                                                                                                                                                                    false -> case (Op =:= "l.icache.flush") of
                                                                                                                                                                                                                                                        true -> case (xaire_list_len(Args) < 2) of
                                                                                                                                                                                                                                                            true -> {values, nil, [trap, "arity", "l.icache.flush expects 2 operands"]};
                                                                                                                                                                                                                                                            false ->
                                                                                                                                                                                                                                                                {values, Ok_51, Vals_47} = xaire_eval_ops_loop(Args, Env, Mdata, Vt, nil),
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
                                                                                                                                                                                                                                                        false -> case ((Op =:= "l.fence") orelse (Op =:= "l.spin-hint")) of
                                                                                                                                                                                                                                                            true -> {values, true, xaire_st_with_pc(St, Fn, Blk, al_wrap((Pc + 1)), Env)};
                                                                                                                                                                                                                                                            false -> case (Op =:= "l.sys") of
                                                                                                                                                                                                                                                                true -> Sname_1 = case ((is_list(Args) andalso Args =/= []) andalso is_list(al_nth(1, al_nth(0, Args)))) of
                                                                                                                                                                                                                                                                    true -> al_nth(1, al_nth(0, Args));
                                                                                                                                                                                                                                                                    false -> ""
                                                                                                                                                                                                                                                                end,
                                                                                                                                                                                                                                                                {values, nil, [trap, "cap", ("l.sys syscall not permitted in interpreter: " ++ Sname_1)]};
                                                                                                                                                                                                                                                                false -> case ((Op =:= "l.alloc") orelse (Op =:= "l.alloc.fill") orelse (Op =:= "l.tag") orelse (Op =:= "l.addr") orelse (Op =:= "l.load") orelse (Op =:= "l.load.imm") orelse (Op =:= "l.load.vol") orelse (Op =:= "l.store") orelse (Op =:= "l.loadx") orelse (Op =:= "l.storex") orelse (Op =:= "l.store.wb") orelse (Op =:= "l.memcpy") orelse (Op =:= "l.memset") orelse (Op =:= "l.tc.load") orelse (Op =:= "l.tc.store") orelse (Op =:= "l.load.acq") orelse (Op =:= "l.load.sc") orelse (Op =:= "l.store.rel") orelse (Op =:= "l.store.sc") orelse (Op =:= "l.cas") orelse (Op =:= "l.xchg") orelse (Op =:= "l.xadd")) of
                                                                                                                                                                                                                                                                    true -> xaire_eval_l_mem(Inst, St);
                                                                                                                                                                                                                                                                    false -> case ((Op =:= "v.load") orelse (Op =:= "v.store") orelse (Op =:= "v.add") orelse (Op =:= "v.mul") orelse (Op =:= "v.fma") orelse (Op =:= "v.broadcast") orelse (Op =:= "v.cmpeq") orelse (Op =:= "v.movemask") orelse (Op =:= "v.reduce") orelse (Op =:= "v.or") orelse (Op =:= "v.widen") orelse (Op =:= "v.extract") orelse (Op =:= "v.zeroupper")) of
                                                                                                                                                                                                                                                                        true -> xaire_eval_simd(Inst, St);
                                                                                                                                                                                                                                                                        false -> {values, nil, [trap, "user", ("unsupported instruction: " ++ Op)]}
                                                                                                                                                                                                                                                                    end
                                                                                                                                                                                                                                                                end
                                                                                                                                                                                                                                                            end
                                                                                                                                                                                                                                                        end
                                                                                                                                                                                                                                                    end
                                                                                                                                                                                                                                                end
                                                                                                                                                                                                                                            end
                                                                                                                                                                                                                                        end
                                                                                                                                                                                                                                    end
                                                                                                                                                                                                                                end
                                                                                                                                                                                                                            end
                                                                                                                                                                                                                        end
                                                                                                                                                                                                                    end
                                                                                                                                                                                                                end
                                                                                                                                                                                                            end
                                                                                                                                                                                                        end
                                                                                                                                                                                                    end
                                                                                                                                                                                                end
                                                                                                                                                                                            end
                                                                                                                                                                                        end
                                                                                                                                                                                    end
                                                                                                                                                                                end
                                                                                                                                                                            end
                                                                                                                                                                        end
                                                                                                                                                                    end
                                                                                                                                                                end
                                                                                                                                                            end
                                                                                                                                                        end
                                                                                                                                                    end
                                                                                                                                                end
                                                                                                                                            end
                                                                                                                                        end
                                                                                                                                    end
                                                                                                                                end
                                                                                                                            end
                                                                                                                        end
                                                                                                                    end
                                                                                                                end
                                                                                                            end
                                                                                                        end
                                                                                                    end
                                                                                                end
                                                                                            end
                                                                                        end
                                                                                    end
                                                                                end
                                                                            end
                                                                        end
                                                                    end
                                                                end
                                                            end
                                                        end
                                                    end
                                                end
                                            end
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

%% Truncates excess multi-value results or pads missing slots with `nil` to match an exact target arity.
% -spec xaire_fit_mv_vals(xaae_any_list(), integer(), xaae_any_list()) -> xaae_any_list().
xaire_fit_mv_vals(Xs, N, Acc) ->
    case (N =< 0) of
        true -> lists:reverse(Acc);
        false -> case (Xs =:= nil orelse Xs =:= []) of
            true -> xaire_fit_mv_vals(nil, (N - 1), [nil | Acc]);
            false -> xaire_fit_mv_vals(al_cdr(Xs), (N - 1), [al_car(Xs) | Acc])
        end
    end.

%% Pops any arenas owned by a returning call frame and marks their generations dead in `dead-gens`.
% -spec xaire_drop_arenas_for_frame(xaae_arena_stack(), xaae_gen_set(), integer()) -> {xaae_arena_stack(), xaae_gen_set()}.
xaire_drop_arenas_for_frame(Astk, Dgen, Cfid) ->
    case ((is_list(Astk) andalso Astk =/= []) andalso (al_cdr(al_car(Astk)) == Cfid)) of
        true -> xaire_drop_arenas_for_frame(al_cdr(Astk), al_put(Dgen, al_car(al_car(Astk)), true), Cfid);
        false -> [Astk | Dgen]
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
                        false -> case ((V =:= "call") andalso (is_list(Args) andalso Args =/= []) andalso (al_car(al_car(Args)) =:= var)) of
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
% -spec xaire_exec_term(xaae_any_list(), xaae_any_list()) -> any().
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
    case (Op =:= "jump") of
        true -> case ((xaire_list_len(Args) < 1) orelse (not (al_car(al_nth(0, Args)) =:= 'blk-ref'))) of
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
                Nst = case ((Count =:= nil orelse Count =:= []) andalso al_null(xaire_read_result_count(Env, 'xaire-join-results', Bname))) of
                    true -> St;
                    false -> xaire_st_with_pc(St, Fn, xaire_st_blk(St), xaire_st_pc(St), xaire_save_result_count(Env, 'xaire-join-results', Bname, Count))
                end,
                xaire_jump_to_blk(Nst, Fn, Bname, Bargs)
        end;
        false -> case (Op =:= "br") of
            true -> case (xaire_list_len(Args) < 3) of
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
            false -> case (Op =:= "switch") of
                true -> case (xaire_list_len(Args) < 1) of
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
                false -> case (Op =:= "ret") of
                    true -> {values, Ok_2, Vals} = xaire_eval_ops_loop(Args, Env, Mdata, Vt, nil),
                    case (Ok_2 =:= nil orelse Ok_2 =:= []) of
                        true -> {values, nil, Vals};
                        false ->
                            Attrs_1 = al_nth(3, Term),
                            Count_1 = case xaire_result_count_attr(Attrs_1, Args, Env) of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> xaire_ret_result_count(Attrs_1, Env) end,
                            Rvals = xaire_take_result_count(Vals, Count_1),
                            Cstk = xaire_st_cstk(St),
                            case (Cstk =:= nil orelse Cstk =:= []) of
                                true -> {values, nil, [done | xaire_reify_mem_list(Rvals, Mem, Dgen, nil)]};
                                false ->
                                    Fr = al_car(Cstk),
                                    Rgs = al_nth(8, Fr),
                                    {values, Okrg, Rvals1} = xaire_apply_frame_rgs(Rgs, Rvals, Dgen, Mem),
                                    case (Okrg =:= nil orelse Okrg =:= []) of
                                        true -> {values, nil, Rvals1};
                                        false -> case (al_car(Fr) =:= 'root-rg') of
                                            true -> {values, nil, [done | xaire_reify_mem_list(Rvals1, Mem, Dgen, nil)]};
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
                                                    xaire_bind_dsts_loop(Rdsts, case al_truthy(al_nth(7, Fr)) of
    true -> xaire_fit_mv_vals(Rvals1, xaire_list_len(Rdsts), nil);
    false -> Rvals1
end, xaire_save_call_result_count(Rdsts, Rvals1, Renv), Rfacts, Chkf, Ndgen, Mem, al_nth(1, Rfn))
                                            end,
                                            case (Ok2 =:= nil orelse Ok2 =:= []) of
                                                true -> {values, nil, Nenv};
                                                false -> {values, true, [Rfn, Rblk, Rpc, Nenv, al_cdr(Cstk), Nkstk, Nastk, al_nth(7, St), Ndgen, al_nth(9, St), Mem, al_nth(11, St), al_nth(12, St), (al_nth(13, St) - 1), (al_nth(14, St) + 1), Mdata, Fmap, Chkf, al_nth(18, St), Rfid, al_nth(20, St), Rclo]}
                                            end
                                        end
                                    end
                            end
                    end;
                    false -> case ((Op =:= "tailcall") orelse (Op =:= "tailcall.u")) of
                        true -> case ((xaire_list_len(Args) < 1) orelse al_null(al_nth(1, al_nth(0, Args)))) of
                            true -> {values, nil, [trap, "arity", (Op ++ " expects callee")]};
                            false ->
                                Cname = al_nth(1, al_nth(0, Args)),
                                Callee = maps:get(Cname, Fmap, nil),
                                Rg = xaire_term_retguard(al_nth(3, Term)),
                                case (Callee =:= nil orelse Callee =:= []) of
                                    true -> {values, nil, [trap, "user", ("tailcall unknown fn: " ++ Cname)]};
                                    false ->
                                        {values, Ok_3, Vals_1} = xaire_eval_ops_loop(al_cdr(Args), Env, Mdata, Vt, nil),
                                        case (Ok_3 =:= nil orelse Ok_3 =:= []) of
                                            true -> {values, nil, Vals_1};
                                            false -> xaire_exec_call(Callee, Vals_1, nil, true, xaire_push_tail_rg(Rg, St))
                                        end
                                end
                        end;
                        false -> case (Op =:= "tailcall.clo") of
                            true -> case (xaire_list_len(Args) < 1) of
                                true -> {values, nil, [trap, "arity", "tailcall.clo expects closure"]};
                                false ->
                                    Rg_1 = xaire_term_retguard(al_nth(3, Term)),
                                    {values, Ok_4, Vals_2} = xaire_eval_ops_loop(Args, Env, Mdata, Vt, nil),
                                    case (Ok_4 =:= nil orelse Ok_4 =:= []) of
                                        true -> {values, nil, Vals_2};
                                        false -> xaire_exec_clo_call(al_car(Vals_2), al_cdr(Vals_2), nil, true, xaire_push_tail_rg(Rg_1, St))
                                    end
                            end;
                            false -> case (Op =:= "tailcall.rt") of
                                true -> case ((xaire_list_len(Args) < 1) orelse al_null(al_nth(1, al_nth(0, Args)))) of
                                    true -> {values, nil, [trap, "arity", "tailcall.rt expects runtime fn"]};
                                    false ->
                                        Cfid = xaire_st_cfid(St),
                                        Kstk = xaire_st_kstk(St),
                                        Astk = xaire_st_astk(St),
                                        Rg_2 = xaire_term_retguard(al_nth(3, Term)),
                                        case (((is_list(Kstk) andalso Kstk =/= []) andalso (al_nth(0, al_car(Kstk)) == Cfid)) orelse ((is_list(Astk) andalso Astk =/= []) andalso (al_cdr(al_car(Astk)) == Cfid))) of
                                            true -> {values, nil, [trap, "user", "tailcall.rt illegal inside active catch or arena region"]};
                                            false ->
                                                Rname = al_nth(1, al_nth(0, Args)),
                                                Cfn = maps:get(al_nth(1, al_nth(0, Args)), Fmap, nil),
                                                St1 = xaire_push_tail_rg(Rg_2, St),
                                                {values, Ok_5, Vals_3} = xaire_eval_ops_loop(al_cdr(Args), Env, Mdata, Vt, nil),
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
                                end;
                                false -> case (Op =:= "h.catch-ret") of
                                    true -> case al_null(xaire_st_kstk(St)) of
                                        true -> {values, nil, [trap, "user", "h.catch-ret with no active catch frame"]};
                                        false ->
                                            {values, Ok_6, Vals_4} = xaire_eval_ops_loop(Args, Env, Mdata, Vt, nil),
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
                                                                    {values, Ok2_1, Nenv_1} = xaire_bind_params_loop(Hparams, BindVals, Henv, Chkf, Ndgen_1, Nmem, (al_nth(1, TargetFn) ++ ":" ++ Hname)),
                                                                    case (Ok2_1 =:= nil orelse Ok2_1 =:= []) of
                                                                        true -> {values, nil, Nenv_1};
                                                                        false -> {values, true, [TargetFn, Hblk, 0, Nenv_1, Ncstk, Nkstk_1, Nastk_1, al_nth(7, St), Ndgen_1, Nagen, Nmem, Nhp, al_nth(12, St), (al_nth(13, St) - 1), (al_nth(14, St) + 1), Mdata, Fmap, Chkf, al_nth(18, St), TargetFid, Nasize, Sclo]}
                                                                    end
                                                            end
                                                    end
                                            end
                                    end;
                                    false -> case (Op =:= "trap") of
                                        true -> Kind = case ((is_list(Args) andalso Args =/= []) andalso is_list(al_nth(1, al_nth(0, Args)))) of
                                            true -> al_nth(1, al_nth(0, Args));
                                            false -> "user"
                                        end,
                                        {values, Ok_7, Rvals_3} = case (is_list(Args) andalso Args =/= []) of
                                            true -> xaire_eval_ops_loop(al_cdr(Args), Env, Mdata, Vt, nil);
                                            false -> {values, true, nil}
                                        end,
                                        case (Ok_7 =:= nil orelse Ok_7 =:= []) of
                                            true -> {values, nil, Rvals_3};
                                            false ->
                                                Msg = case (Rvals_3 =:= nil orelse Rvals_3 =:= []) of
                                                    true -> Kind;
                                                    false -> xaire_join_sp(xaire_fmt_vals_list(Rvals_3, nil))
                                                end,
                                                {values, nil, [trap, Kind, Msg]}
                                        end;
                                        false -> case (Op =:= "h.case") of
                                            true -> case (xaire_list_len(Args) < 1) of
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
                                            false -> case (Op =:= "unreachable") of
                                                true -> {values, nil, [trap, "user", "reached unreachable"]};
                                                false -> {values, nil, [trap, "user", ("unsupported terminator: " ++ Op)]}
                                            end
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

%% Unwinds the call stack down to the frame owning a `h.catch-ret` target handler.
% -spec xaire_unwind_cstk_to(xaae_any_list(), integer()) -> xaae_any_list().
xaire_unwind_cstk_to(Cstk, TargetFid) ->
    case (Cstk =:= nil orelse Cstk =:= []) of
        true -> nil;
        false ->
            Fr = al_car(Cstk),
            case ((al_car(Fr) =:= 'root-rg') orelse (al_nth(5, Fr) < TargetFid)) of
                true -> Cstk;
                false -> xaire_unwind_cstk_to(al_cdr(Cstk), TargetFid)
            end
    end.

%% Formats a list of runtime values via `xaire-format-val` for multi-value output and trap messages.
% -spec xaire_fmt_vals_list(xaae_any_list(), xaae_str_list()) -> xaae_str_list().
xaire_fmt_vals_list(Vals, Acc) ->
    xaire_list_map_loop(fun xaire_format_val/1, Vals, Acc).

%% Main trampoline step loop (100% tail-recursive)
% -spec xaire_step_loop(xaae_any_list()) -> xaae_any_list().
xaire_step_loop(St) ->
    case (xaire_st_fuel(St) =< 0) of
        true -> [trap, "fuel", "fuel limit exhausted"];
        false ->
            Blk = xaire_st_blk(St),
            Pc = xaire_st_pc(St),
            Insts = al_nth(3, Blk),
            Ninsts = al_len(Insts),
            case (Pc < Ninsts) of
                true ->
                    {values, Ok, Res} = xaire_exec_inst(al_at(Insts, Pc), St),
                    case (Ok =:= nil orelse Ok =:= []) of
                        true -> Res;
                        false -> xaire_step_loop(Res)
                    end;
                false ->
                    {values, Ok_1, Res_1} = xaire_exec_term(al_nth(4, Blk), St),
                    case (Ok_1 =:= nil orelse Ok_1 =:= []) of
                        true -> Res_1;
                        false -> xaire_step_loop(Res_1)
                    end
            end
    end.

%% Coerces a parsed CLI literal argument into the raw AIR-L wrapper expected by an entry parameter's declared type.
% -spec xaire_coerce_cli_arg(any(), any()) -> any().
xaire_coerce_cli_arg(Arg, Pty) ->
    case (Pty =:= "i64") of
        true -> xaire_mk_i64(case is_number(Arg) of
    true -> Arg;
    false -> 0
end);
        false -> case (Pty =:= "i32") of
            true -> xaire_mk_int_typed(case is_number(Arg) of
    true -> Arg;
    false -> 0
end, "i32");
            false -> case (Pty =:= "i16") of
                true -> xaire_mk_int_typed(case is_number(Arg) of
    true -> Arg;
    false -> 0
end, "i16");
                false -> case (Pty =:= "i8") of
                    true -> xaire_mk_int_typed(case is_number(Arg) of
    true -> Arg;
    false -> 0
end, "i8");
                    false -> case (Pty =:= "f64") of
                        true -> xaire_mk_f64(case is_float(Arg) of
    true -> Arg;
    false -> case is_number(Arg) of
        true -> al_f64(Arg);
        false -> 0.0
    end
end);
                        false -> case (Pty =:= "f32") of
                            true -> xaire_mk_f64(xaire_round_f32(case is_float(Arg) of
    true -> Arg;
    false -> case is_number(Arg) of
        true -> al_f64(Arg);
        false -> 0.0
    end
end));
                            false -> case (Pty =:= "b1") of
                                true -> xaire_mk_b1((not (Arg =:= nil orelse Arg =:= [])));
                                false -> case (Pty =:= "ptr") of
                                    true -> xaire_mk_ptr(case is_number(Arg) of
    true -> Arg;
    false -> 0
end);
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
            false -> xaire_coerce_cli_args(al_cdr(Args), al_cdr(Params), [xaire_coerce_cli_arg(al_car(Args), al_nth(1, al_car(Params))) | Acc])
        end
    end.

%% Writes a `raw` data section's byte sequence into virtual memory and yields the updated memory and byte length.
% -spec xaire_write_raw_bytes_loop(xaae_mem_map(), any(), xaae_int_list(), integer()) -> any().
xaire_write_raw_bytes_loop(Mem, Addr, Bs, I) ->
    case (Bs =:= nil orelse Bs =:= []) of
        true -> {values, Mem, I};
        false -> xaire_write_raw_bytes_loop(xaire_write_byte(Mem, (Addr + I), al_car(Bs)), Addr, al_cdr(Bs), al_wrap((I + 1)))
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

%% Materializes raw data, selects the entry function (`--call`, `xa_main`, `main`, or first func),
%% binds coerced CLI args, and starts the trampoline step loop.
% -spec xaire_eval_module(xaae_any_list(), any(), xaae_any_list(), any(), boolean()) -> xaae_any_list().
xaire_eval_module(Mod, FnNameOpt, CliArgs, Fuel, CheckFacts) ->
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
        true -> [trap, "user", ("function not found: " ++ Fname)];
        false ->
            {values, Mdata, Mem} = xaire_materialize_raw_data_loop(maps:keys(Mdata0), Mdata0, #{}, 134217728),
            Fparams = al_nth(2, EntryFn),
            Cargs = xaire_coerce_cli_args(CliArgs, Fparams, nil),
            Bmap = al_nth(4, EntryFn),
            Eblk = maps:get(al_nth(5, EntryFn), Bmap, nil),
            Tc = xaire_tc_init(),
            {values, Ok, Env1} = xaire_bind_params_loop(Fparams, Cargs, #{}, CheckFacts, #{}, Mem, Fname),
            case (Ok =:= nil orelse Ok =:= []) of
                true -> Env1;
                false ->
                    {values, Ok2, Env2} = xaire_bind_params_loop(al_nth(2, Eblk), Cargs, Env1, CheckFacts, #{}, Mem, (Fname ++ ":entry")),
                    case (Ok2 =:= nil orelse Ok2 =:= []) of
                        true -> Env2;
                        false ->
                            Res = xaire_step_loop([EntryFn, Eblk, 0, Env2, nil, nil, nil, 1, #{}, #{}, Mem, xaire_hp_init(), Tc, Fuel, 0, Mdata, Fmap, CheckFacts, 1, 0, #{}, nil]),
                            Erets = al_nth(3, EntryFn),
                            En = xaire_list_len(Erets),
                            case ((is_list(Res) andalso Res =/= []) andalso (al_car(Res) =:= done) andalso (not al_truthy(xaire_var_results_p(al_nth(7, EntryFn)))) andalso (En >= 1) andalso (xaire_list_len(al_cdr(Res)) < En)) of
                                true -> [done | xaire_fit_mv_vals(al_cdr(Res), En, nil)];
                                false -> Res
                            end
                    end
            end
    end.

%% Parses an AIR module source string and executes it, turning parse failures into `(trap "parse" ...)` results.
% -spec xaire_run_src(any(), any(), xaae_any_list(), any(), boolean()) -> xaae_any_list().
xaire_run_src(Src, FnName, Args, Fuel, CheckFacts) ->
    Mr = xaire_parse_module(Src),
    case al_truthy(xaire_err_p(Mr)) of
        true -> [trap, "parse", al_cdr(Mr)];
        false -> xaire_eval_module(al_cdr(Mr), FnName, Args, Fuel, CheckFacts)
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
% -spec xaire_st_check(string(), string(), any(), xaae_any_list(), any(), boolean(), atom(), string(), xaae_any_list()) -> xaae_any_list().
xaire_st_check(Name, Src, Fn, Args, Fuel, Chk, ExpTag, ExpVal, Acc) ->
    Res = xaire_run_src(Src, Fn, Args, Fuel, Chk),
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
    [[Name, Pass, xaire_res_ok_str(Res), ExpVal] | Acc].

%% Runs the built-in AIR-H, AIR-L, TCO, arena, catch-ret, IEEE-754/FMA, SIMD, atomic,
%% fact-check, and privileged-op regression suite.
% -spec xaire_run_all_self_tests() -> xaae_any_list().
xaire_run_all_self_tests() ->
    Acc = nil,
    M1 = "(air-module m1\n                (func sum-list ((xs val) (acc val)) -> (val)\n                  (block entry ((xs val) (acc val))\n                    (= (c b1) (h.null? xs))\n                    (br c done step))\n                  (block done () (ret acc))\n                  (block step ()\n                    (= p (h.refine xs (kind pair)))\n                    (= tl (h.cdr p))\n                    (= hd (h.car p))\n                    (= s (h.add acc hd))\n                    (jump entry tl s)))\n                (func xa_main () -> (val)\n                  (block entry ()\n                    (= n0 (h.const nil))\n                    (= c4 (h.const 40)) (= l4 (h.cons c4 n0))\n                    (= c3 (h.const 30)) (= l3 (h.cons c3 l4))\n                    (= c2 (h.const 20)) (= l2 (h.cons c2 l3))\n                    (= c1 (h.const 10)) (= l1 (h.cons c1 l2))\n                    (= z (h.const 0))\n                    (= r (call sum-list l1 z))\n                    (ret r))))",
    Acc_1 = xaire_st_check("1.airh_sum_list", M1, "xa_main", nil, 100000, true, done, "100", Acc),
    M2 = "(air-module m2\n                (func fact ((n val) (acc val)) -> (val)\n                  (block entry ((n val) (acc val))\n                    (= one (h.const 1))\n                    (= done? (h.le n one))\n                    (br done? bdone bstep))\n                  (block bdone () (ret acc))\n                  (block bstep ()\n                    (= one2 (h.const 1))\n                    (= n1 (h.sub n one2))\n                    (= acc1 (h.mul acc n))\n                    (tailcall fact n1 acc1)))\n                (func xa_main () -> (val)\n                  (block entry ()\n                    (= n (h.const 25))\n                    (= a (h.const 1))\n                    (= r (call fact n a))\n                    (ret r))))",
    Acc_2 = xaire_st_check("2.airh_fact25_bigint", M2, "xa_main", nil, 100000, true, done, "15511210043330985984000000", Acc_1),
    M3 = "(air-module m3\n                (func ping ((n val) (acc val)) -> (val)\n                  (block entry ((n val) (acc val))\n                    (= z (h.const 0))\n                    (= c (h.le n z))\n                    (br c done step))\n                  (block done () (ret acc))\n                  (block step ()\n                    (= one (h.const 1))\n                    (= n1 (h.sub n one))\n                    (= a1 (h.add acc one))\n                    (tailcall pong n1 a1)))\n                (func pong ((n val) (acc val)) -> (val)\n                  (block entry ((n val) (acc val))\n                    (= z (h.const 0))\n                    (= c (h.le n z))\n                    (br c done step))\n                  (block done () (ret acc))\n                  (block step ()\n                    (= one (h.const 1))\n                    (= n1 (h.sub n one))\n                    (= a1 (h.add acc one))\n                    (tailcall ping n1 a1)))\n                (func xa_main () -> (val)\n                  (block entry ()\n                    (= n (h.const 50000))\n                    (= z (h.const 0))\n                    (tailcall ping n z))))",
    Acc_3 = xaire_st_check("3.mutual_tco_50000", M3, "xa_main", nil, 2000000, nil, done, "50000", Acc_2),
    M4 = "(air-module m4\n                (func xa_main () -> (val val)\n                  (block entry ()\n                    (= m (h.const -1152921504606846976))\n                    (= neg1 (h.const -1))\n                    (= big (h.div m neg1))\n                    (= fxw (h.fx.div m neg1))\n                    (ret big fxw))))",
    Acc_4 = xaire_st_check("4.hdiv_vs_hfxdiv", M4, "xa_main", nil, 10000, nil, done, "(values 1152921504606846976 -1152921504606846976)", Acc_3),
    M5 = "(air-module m5\n                (func xa_main () -> (val)\n                  (block entry ()\n                    (= a (h.const 10)) (= b (h.const 0))\n                    (= r (h.div a b)) (ret r))))",
    Acc_5 = xaire_st_check("5.hdiv_div0_trap", M5, "xa_main", nil, 1000, nil, trap, "div0", Acc_4),
    M6 = "(air-module m6\n                (func xa_main () -> (val)\n                  (block entry ()\n                    (= a (h.const 1152921504606846975))\n                    (= one (h.const 1))\n                    (= w (h.fx.add a one))\n                    (= s65 (h.const 65))\n                    (= sh (h.fx.shl one s65))\n                    (= xr (h.fx.xor sh one))\n                    (= res (h.fx.add w xr))\n                    (ret res))))",
    Acc_6 = xaire_st_check("6.hfx_wrap_shift64", M6, "xa_main", nil, 1000, nil, done, "-1152921504606846973", Acc_5),
    M7 = "(air-module m7\n                (func xa_main () -> (val)\n                  (block entry ()\n                    (= c1 (h.const 10)) (= c2 (h.const 20)) (= c3 (h.const 30))\n                    (= v (h.vec.new c1 c2 c3))\n                    (= neg1 (h.const -1))\n                    (= last (h.vec.ref v neg1))\n                    (= i1 (h.const 1)) (= c99 (h.const 99))\n                    (= v2 (h.vec.set.reuse v i1 c99))\n                    (= mid (h.vec.ref v2 i1))\n                    (= ln (h.vec.len v2))\n                    (= s1 (h.add last mid))\n                    (= s2 (h.add s1 ln))\n                    (ret s2))))",
    Acc_7 = xaire_st_check("7.hvec_ops_neg_reuse", M7, "xa_main", nil, 1000, nil, done, "132", Acc_6),
    M7b = "(air-module m7b\n                 (func xa_main () -> (val)\n                   (block entry ()\n                     (= c1 (h.const 1))\n                     (= v (h.vec.new c1))\n                     (= i5 (h.const 5))\n                     (= r (h.vec.ref v i5))\n                     (ret r))))",
    Acc_8 = xaire_st_check("8.hvec_bounds_trap", M7b, "xa_main", nil, 1000, nil, trap, "bounds", Acc_7),
    M9 = "(air-module m9\n                (func add-k ((k val) (x val)) -> (val)\n                  (block entry ((k val) (x val))\n                    (= s (h.add k x)) (ret s)))\n                (func xa_main () -> (val)\n                  (block entry ()\n                    (= k (h.const 7))\n                    (= clo (h.clo.new add-k k))\n                    (= arg (h.const 35))\n                    (= cv (call.clo clo arg))\n                    (= s1 (h.const (str \"ab\"))) (= s2 (h.const (str \"cd\")))\n                    (= sc (h.str.cat s1 s2))\n                    (= sl (h.str.len sc))\n                    (= i2 (h.const 2))\n                    (= ch (h.str.byte sc i2))\n                    (= mp0 (h.const (quote nil)))\n                    (= r1 (h.add cv sl))\n                    (= r2 (h.add r1 ch))\n                    (ret r2))))",
    Acc_9 = xaire_st_check("9.hclo_and_hstr", M9, "xa_main", nil, 1000, nil, done, "145", Acc_8),
    M9b = "(air-module m9b\n                 (func xa_main ((m val)) -> (val)\n                   (block entry ((m val))\n                     (= k1 (h.const (sym a))) (= v1 (h.const 11))\n                     (= k2 (h.const (sym b))) (= v2 (h.const 31))\n                     (= m1 (h.map.put m k1 v1))\n                     (= m2 (h.map.put.reuse m1 k2 v2))\n                     (= g1 (h.map.get m2 k1))\n                     (= g2 (h.map.get m2 k2))\n                     (= s (h.add g1 g2))\n                     (ret s))))",
    Acc_10 = xaire_st_check("10.hmap_put_get", M9b, "xa_main", [#{}], 1000, nil, done, "42", Acc_9),
    M11 = "(air-module m11\n                 (func thrower ((x val) (y val)) -> (val)\n                   (block entry ((x val) (y val))\n                     (h.arena.enter)\n                     (= p (h.cons x y))\n                     (h.catch-ret x y p)))\n                 (func mid ((a val) (b val)) -> (val val val)\n                   (block entry ((a val) (b val))\n                     (= r (call thrower a b))\n                     (ret r r r)))\n                 (func xa_main () -> (val val val)\n                   (block entry ()\n                     (= a (h.const 10)) (= b (h.const 20))\n                     (h.catch.enter (blk caught))\n                     (= (r1 r2 r3) (call mid a b))\n                     (h.catch.exit)\n                     (ret r1 r2 r3))\n                   (block caught ((v0 val) (v1 val) (vp val))\n                     (= hd (h.car vp))\n                     (= tl (h.cdr vp))\n                     (= s (h.add hd tl))\n                     (ret v0 v1 s))))",
    Acc_11 = xaire_st_check("11.catch_ret_mv_unwind", M11, "xa_main", nil, 1000, nil, done, "(values 10 20 30)", Acc_10),
    M12 = "(air-module m12\n                 (func xa_main () -> (val)\n                   (block entry ()\n                     (h.arena.enter)\n                     (= a (h.const 11)) (= b (h.const 22))\n                     (= p (h.cons a b))\n                     (= p2 (h.arena.exit p))\n                     (= x (h.car p2))\n                     (= y (h.cdr p2))\n                     (= s (h.add x y))\n                     (ret s))))",
    Acc_12 = xaire_st_check("12.arena_evac_ok", M12, "xa_main", nil, 1000, nil, done, "33", Acc_11),
    M12b = "(air-module m12b\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (h.arena.enter)\n                      (= a (h.const 11)) (= b (h.const 22))\n                      (= dead (h.cons a b))\n                      (= keep (h.const 7))\n                      (= _k (h.arena.exit keep))\n                      (= boom (h.car dead))\n                      (ret boom))))",
    Acc_13 = xaire_st_check("13.arena_uaf_trap", M12b, "xa_main", nil, 1000, nil, trap, "arena-use-after-free", Acc_12),
    M14 = "(air-module m14\n                 (func xa_main () -> (val val)\n                   (block entry ()\n                     (= a (h.const 1)) (= b (h.const 2))\n                     (jump swapped b a))\n                   (block swapped ((x val) (y val))\n                     (ret x y))))",
    Acc_14 = xaire_st_check("14.block_param_swap", M14, "xa_main", nil, 1000, nil, done, "(values 2 1)", Acc_13),
    M14b = "(air-module m14b\n                  (func xa_main () -> (val)\n                    (block entry () (jump loop))\n                    (block loop () (h.fuel) (jump loop))))",
    Acc_15 = xaire_st_check("15.fuel_trap", M14b, "xa_main", nil, 200, nil, trap, "fuel", Acc_14),
    M16 = "(air-module m16\n                 (func xa_main () -> (i64 i64 i64)\n                   (block entry ()\n                     (= (p ptr) (l.alloc (i 24) (i 2056)))\n                     (l.store i64 p (i 8) (i 111))\n                     (l.store i64 p (i 16) (i 222))\n                     (= (v val) (l.tag p (i 1)))\n                     (= (c0 i64) (l.load i64 v (i 7)))\n                     (= (c1 i64) (l.load i64 v (i 15)))\n                     (= (hdr i64) (l.load i64 v (i -1)))\n                     (ret c0 c1 hdr))))",
    Acc_16 = xaire_st_check("16.airl_tag_folded_mem", M16, "xa_main", nil, 1000, nil, done, "(values 111 222 2056)", Acc_15),
    M17 = "(air-module m17\n                 (func xa_main () -> (i64 b1 i64 b1 i64 b1)\n                   (block entry ()\n                     (= ((s1 i64) (ov1 b1)) (l.add.ovf (i 9223372036854775807) (i 1)))\n                     (= ((p1 i64) (ov2 b1)) (l.mul.ovf (i 4294967296) (i 4294967296)))\n                     (= ((d1 i64) (bw b1)) (l.sub.c (i 1) (i 2)))\n                     (ret s1 ov1 p1 ov2 d1 bw))))",
    Acc_17 = xaire_st_check("17.airl_ovf_carry", M17, "xa_main", nil, 1000, nil, done, "(values -9223372036854775808 t 0 t -1 t)", Acc_16),
    M18 = "(air-module m18\n                 (func xa_main () -> (i64 i64)\n                   (block entry ()\n                     (= (q i64) (l.sdiv (i -9223372036854775808) (i -1)))\n                     (= (r i64) (l.srem (i -9223372036854775808) (i -1)))\n                     (ret q r))))",
    Acc_18 = xaire_st_check("18.airl_sdiv_min_neg1", M18, "xa_main", nil, 1000, nil, done, "(values -9223372036854775808 0)", Acc_17),
    M18b = "(air-module m18b\n                  (func xa_main () -> (i64)\n                    (block entry ()\n                      (= (q i64) (l.sdiv (i 7) (i 0)))\n                      (ret q))))",
    Acc_19 = xaire_st_check("19.airl_sdiv_div0", M18b, "xa_main", nil, 1000, nil, trap, "div0", Acc_18),
    M20 = "(air-module m20\n                 (func xa_main () -> (i64 i64 i64 i64)\n                   (block entry ()\n                     (= (z1 i64) (l.clz (i 0)))\n                     (= (z2 i64) (l.ctz (i 0)))\n                     (= (rr i64) (l.rotr32 (i 1) (i 1)))\n                     (= (pc i64) (l.popcnt (i 255)))\n                     (ret z1 z2 rr pc))))",
    Acc_20 = xaire_st_check("20.airl_clz_ctz_rotr32", M20, "xa_main", nil, 1000, nil, done, "(values 64 64 2147483648 8)", Acc_19),
    M21 = "(air-module m21\n                 (func xa_main () -> (i64 i64 i64)\n                   (block entry ()\n                     (= (i1 i64) (l.cvt.i64.f64 (f nan)))\n                     (= (i2 i64) (l.cvt.i64.f64 (f 1e30)))\n                     (= (a f64) (l.fadd (f 1.0) (f #x3cb0000000000000)))\n                     (= (b f64) (l.fsub (f 1.0) (f #x3cb0000000000000)))\n                     (= (fm f64) (l.fma a b (f -1.0)))\n                     (= (fb i64) (l.bitcast i64 fm))\n                     (ret i1 i2 fb))))",
    Acc_21 = xaire_st_check("21.airl_f64_sentinel_fma", M21, "xa_main", nil, 1000, nil, done, "(values -9223372036854775808 -9223372036854775808 -5084563979301289984)", Acc_20),
    M22 = "(air-module m22\n                 (func xa_main () -> (i64 b1 i64 i64)\n                   (block entry ()\n                     (= (p ptr) (l.alloc (i 16) (i 8)))\n                     (l.store i64 p (i 8) (i 10))\n                     (= ((old1 i64) (ok1 b1)) (l.cas i64 p (i 8) (i 10) (i 25)) (ord acqrel))\n                     (= (old2 i64) (l.xadd i64 p (i 8) (i 5)) (ord acqrel))\n                     (= (fin i64) (l.load.acq i64 p (i 8)) (ord acq))\n                     (ret old1 ok1 old2 fin))))",
    Acc_22 = xaire_st_check("22.airl_atomics", M22, "xa_main", nil, 1000, nil, done, "(values 10 t 25 30)", Acc_21),
    M22b = "(air-module m22b\n                  (func xa_main () -> (i64)\n                    (block entry ()\n                      (= (p ptr) (l.alloc (i 16) (i 8)))\n                      (= (r i64) (l.xadd i64 p (i 3) (i 1)) (ord acqrel))\n                      (ret r))))",
    Acc_23 = xaire_st_check("23.airl_atomic_misaligned", M22b, "xa_main", nil, 1000, nil, trap, "bounds", Acc_22),
    M24 = "(air-module m24\n                 (func xa_main () -> (i64)\n                   (block entry ()\n                     (= (va (v f64 4)) (v.broadcast (type (v f64 4)) (f 2.0)))\n                     (= (vb (v f64 4)) (v.broadcast (type (v f64 4)) (f 3.0)))\n                     (= (vc (v f64 4)) (v.broadcast (type (v f64 4)) (f 1.5)))\n                     (= (vd (v f64 4)) (v.fma va vb vc))\n                     (= (sum f64) (v.reduce add vd))\n                     (= (res i64) (l.cvt.i64.f64 sum))\n                     (ret res))))",
    Acc_24 = xaire_st_check("24.airl_simd_vfma_reduce", M24, "xa_main", nil, 1000, nil, done, "30", Acc_23),
    M25 = "(air-module m25\n                 (func xa_main ((xs val (kind pair)) (n val (fix (range 1 10) nonzero))) -> (val)\n                   (block entry ((xs val (kind pair)) (n val (fix (range 1 10) nonzero)))\n                     (= p (h.refine xs (tag 1)))\n                     (= hd (h.car p))\n                     (= s (h.add hd n))\n                     (ret s))))",
    Acc_25 = xaire_st_check("25.check_facts_pass", M25, "xa_main", [[32], 10], 1000, true, done, "42", Acc_24),
    M25b = "(air-module m25b\n                  (func xa_main ((xs val)) -> (val)\n                    (block entry ((xs val))\n                      (= p (h.refine xs (kind pair)))\n                      (ret p))))",
    Acc_26 = xaire_st_check("26.check_facts_bad_kind", M25b, "xa_main", [99], 1000, true, 'fact-fail', "", Acc_25),
    M25c = "(air-module m25c\n                  (func xa_main ((n val nonzero)) -> (val)\n                    (block entry ((n val nonzero)) (ret n))))",
    Acc_27 = xaire_st_check("27.check_facts_bad_nonzero", M25c, "xa_main", [0], 1000, true, 'fact-fail', "", Acc_26),
    M25d = "(air-module m25d\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (= x (h.const 15) (facts (range 0 10)))\n                      (ret x))))",
    Acc_28 = xaire_st_check("28.check_facts_bad_range", M25d, "xa_main", nil, 1000, true, 'fact-fail', "", Acc_27),
    M26 = "(air-module m26\n                 (func xa_main () -> (val)\n                   (block entry ()\n                     (= c1 (h.const 1)) (= c2 (h.const 2)) (= c3 (h.const 3))\n                     (= v (h.vec.new c1 c2 c3))\n                     (= n (h.vec.len v) (facts (len-of v)))\n                     (ret n))))",
    Acc_29 = xaire_st_check("29.check_facts_len_of", M26, "xa_main", nil, 1000, true, done, "3", Acc_28),
    M30 = "(air-module m30\n                 (func xa_main () -> (i64 val)\n                   (block entry ()\n                     (= k (h.const (sym beta)))\n                     (h.case k ((alpha (b_a)) (beta (b_b))) (default (b_def))))\n                   (block b_a () (= r0 (h.const 1)) (ret (i 0) r0))\n                   (block b_b ()\n                     (= f1 (h.f64.box (f 3.5)))\n                     (= (f2 f64) (h.f64.unbox f1))\n                     (= (f7 f64) (l.fmul f2 (f 2.0)))\n                     (= (i2 i64) (l.cvt.i64.f64 f7))\n                     (= st (h.struct.new raw-i64-struct i2 (i 35)))\n                     (= (v1 i64) (h.struct.get raw-i64-struct st (i 0)))\n                     (= (v2 i64) (h.struct.get raw-i64-struct st (i 1)))\n                     (= (sum i64) (l.add v1 v2))\n                     (= c1 (h.const 1)) (= c2 (h.const 2)) (= cnil (h.const nil))\n                     (= xs1 (h.cons c2 cnil))\n                     (= xs (h.cons c1 xs1))\n                     (= rev (h.rev.reuse xs))\n                     (= h2 (h.car rev))\n                     (= c40 (h.const 40))\n                     (= res (h.add c40 h2))\n                     (ret sum res))\n                   (block b_def () (= r9 (h.const 0)) (ret (i 0) r9))))",
    Acc_30 = xaire_st_check("30.hcase_struct_f64_rev", M30, "xa_main", nil, 1000, nil, done, "(values 42 42)", Acc_29),
    M31 = "(air-module m31\n                 (func thrower ((x val)) -> (val)\n                   (block entry ((x val))\n                     (h.catch-ret x)))\n                 (func mid ((x val)) -> (val val val)\n                   (block entry ((x val))\n                     (h.catch.enter (blk caught))\n                     (= z (call thrower x))\n                     (h.catch.exit)\n                     (ret z z z))\n                   (block caught ((a val) (b val) (c val))\n                     (ret a b c)))\n                 (func xa_main () -> (val val val)\n                   (block entry ()\n                     (= v (h.const 42))\n                     (= (r1 r2 r3) (call mid v))\n                     (ret r1 r2 r3))))",
    Acc_31 = xaire_st_check("31.catch_ret_nonroot_mv_pad", M31, "xa_main", nil, 1000, nil, done, "(values 42 nil nil)", Acc_30),
    M31b = "(air-module m31b\n                  (func thrower () -> (val)\n                    (block entry ()\n                      (= a (h.const 1)) (= b (h.const 2)) (= c (h.const 3))\n                      (h.catch-ret a b c)))\n                  (func xa_main () -> (val val)\n                    (block entry ()\n                      (= ex (h.const 99))\n                      (h.catch.enter (blk caught ex))\n                      (= _r (call thrower))\n                      (h.catch.exit)\n                      (ret ex ex))\n                    (block caught ((k val) (v0 val))\n                      (ret k v0))))",
    Acc_32 = xaire_st_check("31b.catch_ret_extra_trunc", M31b, "xa_main", nil, 1000, nil, done, "(values 99 1)", Acc_31),
    M32 = "(air-module m32\n                 (func xa_main () -> (i64 i64 i64 i64)\n                   (block entry ()\n                     (= (a f64) (l.fadd (f 1.25) (f 0.0)))\n                     (= (b f64) (l.fadd (f #x3ff0000000000002) (f 0.0)))\n                     (= (f_neg f64) (l.fma a b (f #xb370000000000000)))\n                     (= (b_neg i64) (l.bitcast i64 f_neg))\n                     (= (sub32 i32) (l.bitcast i32 (f #x3800000000000000)))\n                     (= (sub64 i64) (l.zext i64 sub32))\n                     (= (c32 f64) (l.fsub (f #x3e70000000000000) (f #x3ca0000000000000)))\n                     (= (r32 f32) (l.fma (f #x3ff0000020000000) (f 1.0) c32))\n                     (= (rb32 i32) (l.bitcast i32 r32))\n                     (= (rb64 i64) (l.zext i64 rb32))\n                     (= (vf (v f32 2)) (v.broadcast (type (v f32 2)) (f #x3ff0000020000000)))\n                     (= (vone (v f32 2)) (v.broadcast (type (v f32 2)) (f 1.0)))\n                     (= (vc32 (v f32 2)) (v.broadcast (type (v f32 2)) c32))\n                     (= (vsum_v (v f32 2)) (v.fma vf vone vc32))\n                     (= (vsum f32) (v.reduce add vsum_v))\n                     (= (vsb i32) (l.bitcast i32 vsum))\n                     (= (vs64 i64) (l.zext i64 vsb))\n                     (ret b_neg sub64 rb64 vs64))))",
    Acc_33 = xaire_st_check("32.fma_sticky_f32subnorm_directf32", M32, "xa_main", nil, 1000, nil, done, "(values 4608308318706860034 4194304 1065353217 1073741826)", Acc_32),
    M33 = "(air-module m33\n                 (func xa_main () -> (i64 i64 i64)\n                   (block entry ()\n                     (= (va (v f64 2)) (v.broadcast (type (v f64 2)) (f 2.5)))\n                     (= (vb (v f64 2)) (v.broadcast (type (v f64 2)) (f 2.5)))\n                     (= (vc (v f64 2)) (v.cmpeq va vb))\n                     (= (m64 i64) (v.movemask vc))\n                     (= (fa (v f32 4)) (v.broadcast (type (v f32 4)) (f 1.5)))\n                     (= (fb (v f32 4)) (v.broadcast (type (v f32 4)) (f 1.5)))\n                     (= (fc (v f32 4)) (v.cmpeq fa fb))\n                     (= (m32 i64) (v.movemask (type (v f32 4)) fc))\n                     (= (rmin f64) (v.reduce (sym min) (type (v f64 2)) va))\n                     (= (ri i64) (l.cvt.i64.f64 rmin))\n                     (ret m64 m32 ri))))",
    Acc_34 = xaire_st_check("33.simd_float_cmpeq_movemask", M33, "xa_main", nil, 1000, nil, done, "(values 3 15 2)", Acc_33),
    M33a = "(air-module m33a\n                  (func xa_main () -> (i64 i64 i64 i64)\n                    (block entry ()\n                      (= (p ptr) (l.alloc (i 24) (i 8)))\n                      (l.store i64 p (i 0) (i 34359738363))\n                      (l.store i64 p (i 8) (i 47244640265))\n                      (= (a (v i32 4)) (v.load (type (v i32 4)) p (i 0)))\n                      (= (b (v i32 4)) (v.broadcast (type (v i32 4)) (i 16)))\n                      (= (o (v i32 4)) (v.or a b))\n                      (= (o0 i32) (v.extract (type i32) o (i 0)))\n                      (= (o1 i32) (v.extract (type i32) o (i 1)))\n                      (= (w (v i64 2)) (v.widen (type (v i64 2)) o))\n                      (= (w0 i64) (v.extract (type i64) w (i 0)))\n                      (= (fv (v f32 4)) (v.broadcast (type (v f32 4)) (f 1.5)))\n                      (= (fw (v f64 2)) (v.widen (type (v f64 2)) fv))\n                      (= (fr f64) (v.reduce add fw))\n                      (= (fri i64) (l.cvt.i64.f64 fr))\n                      (v.zeroupper)\n                      (= (o0w i64) (l.sext i64 o0))\n                      (= (o1w i64) (l.sext i64 o1))\n                      (ret o0w o1w w0 fri))))",
    Acc_35 = xaire_st_check("33a.simd_or_widen_extract", M33a, "xa_main", nil, 1000, nil, done, "(values -5 23 -5 3)", Acc_34),
    M33b = "(air-module m33b\n                  (func xa_main () -> (i64)\n                    (block entry ()\n                      (= (p ptr) (l.alloc (i 24) (i 8)))\n                      (l.store i64 p (i 0) (i 10))\n                      (l.store i64 p (i 8) (i 3))\n                      (= (v (v i64 2)) (v.load (type (v i64 2)) p (i 0)))\n                      (= (r i64) (v.reduce \"MIN\" v))\n                      (ret r))))",
    Acc_36 = xaire_st_check("33b.vreduce_upper_min", M33b, "xa_main", nil, 1000, nil, done, "3", Acc_35),
    M33c = "(air-module m33c\n                  (func xa_main () -> (f64)\n                    (block entry ()\n                      (= (vf (v f64 2)) (v.broadcast (type (v f64 2)) (f 2.5)))\n                      (= (r f64) (v.reduce (sym and) vf))\n                      (ret r))))",
    Acc_37 = xaire_st_check("33c.vreduce_float_and_trap", M33c, "xa_main", nil, 1000, nil, trap, "type", Acc_36),
    M33d = "(air-module m33d\n                  (func xa_main () -> (i64)\n                    (block entry ()\n                      (= (v (v i64 2)) (v.broadcast (type (v i64 2)) (i 5)))\n                      (= (r i64) (v.reduce (sym bogus) v))\n                      (ret r))))",
    Acc_38 = xaire_st_check("33d.vreduce_bogus_op_trap", M33d, "xa_main", nil, 1000, nil, trap, "type", Acc_37),
    M33e = "(air-module m33e\n                  (func xa_main () -> (i64)\n                    (block entry ()\n                      (= (v (v i64 2)) (v.broadcast (type (v i64 2)) (i 5)))\n                      (= (m i64) (v.movemask v (i 999)))\n                      (ret m))))",
    Acc_39 = xaire_st_check("33e.vmovemask_extra_arg_trap", M33e, "xa_main", nil, 1000, nil, trap, "arity", Acc_38),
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
    Acc_46 = xaire_st_check("35a.nested_dead_hequal", M35a, "xa_main", nil, 1000, nil, trap, "arena-use-after-free", Acc_45),
    M35b = "(air-module m35b\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (= c1 (h.const 1)) (= c2 (h.const 2)) (= cnil (h.const nil))\n                      (h.arena.enter)\n                      (= tl (h.cons c2 cnil))\n                      (= c0 (h.const 0))\n                      (= _k (h.arena.exit c0))\n                      (= lst (h.cons c1 tl))\n                      (= r (h.rev.reuse lst))\n                      (ret r))))",
    Acc_47 = xaire_st_check("35b.nested_dead_rev_reuse", M35b, "xa_main", nil, 1000, nil, trap, "arena-use-after-free", Acc_46),
    M35c = "(air-module m35c\n                  (func f ((a val) (b val)) -> (val) (block entry ((a val) (b val)) (= s (h.add a b)) (ret s)))\n                  (func xa_main () -> (b1 b1)\n                    (block entry ()\n                      (= c1k (h.const 1))\n                      (= c1 (h.clo.new f c1k))\n                      (= c2 (h.clo.new f c1k))\n                      (= (same b1) (h.equal c1 c1))\n                      (= (diff b1) (h.equal c1 c2))\n                      (ret same diff))))",
    Acc_48 = xaire_st_check("35c.closure_hequal_eq", M35c, "xa_main", nil, 1000, nil, done, "(values t nil)", Acc_47),
    M36a = "(air-module m36a (func xa_main () -> (i64) (block entry () (= (x i64) (l.add (i 1) (i 2))) (= r (h.refine x (tag 1))) (ret r))))",
    Acc_49 = xaire_st_check("36a.facts_raw_not_tag1", M36a, "xa_main", nil, 1000, true, 'fact-fail', "", Acc_48),
    M36b = "(air-module m36b (func xa_main () -> (val) (block entry () (= s (h.struct.new raw-i64-struct (i 1))) (= r (h.refine s (kind raw-f64-struct))) (ret r))))",
    Acc_50 = xaire_st_check("36b.facts_struct_kind", M36b, "xa_main", nil, 1000, true, 'fact-fail', "", Acc_49),
    M36c = "(air-module m36c (func xa_main () -> (val) (block entry () (= (p ptr) (l.alloc (i 24) (i 0))) (= (v val) (l.tag p (i 1))) (= r (h.refine v (kind pair))) (ret r))))",
    Acc_51 = xaire_st_check("36c.facts_uninit_href", M36c, "xa_main", nil, 1000, true, 'fact-fail', "", Acc_50),
    M36d = "(air-module m36d\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (= c1 (h.const 1)) (= c2 (h.const 2))\n                      (= v0 (h.vec.new c1 c2))\n                      (= n0 (h.const 2))\n                      (jump lp n0 v0))\n                    (block lp ((n val (len-of v)) (v val))\n                      (= k2 (h.const 2))\n                      (= (c b1) (h.fx.eq n k2))\n                      (br c step done))\n                    (block step ()\n                      (= c9 (h.const 9))\n                      (= v1 (h.vec.new c9))\n                      (= n1 (h.const 1))\n                      (jump lp n1 v1))\n                    (block done () (ret n))))",
    Acc_52 = xaire_st_check("36d.facts_backedge_len_of", M36d, "xa_main", nil, 1000, true, done, "1", Acc_51),
    M36e = "(air-module m36e (func xa_main () -> (val) (block entry () (= c1 (h.const 1)) (= (b b1) (h.eq c1 c1)) (= r (h.refine b (range 0 10))) (ret r))))",
    Acc_53 = xaire_st_check("36e.facts_reject_b1_range", M36e, "xa_main", nil, 1000, true, 'fact-fail', "", Acc_52),
    M36f = "(air-module m36f\n                  (func xa_main () -> (i64 b1)\n                    (block entry ()\n                      (= ((s i64) (ov b1)) (l.add.ovf (i 5) (i 6)) (facts (range 0 100)))\n                      (ret s ov))))",
    Acc_54 = xaire_st_check("36f.facts_dst0_only_ovf", M36f, "xa_main", nil, 1000, true, done, "(values 11 nil)", Acc_53),
    Acc_55 = xaire_st_check("37a.parse_dangling_quote", "(air-module m '", "xa_main", nil, 100, nil, trap, "parse", Acc_54),
    Acc_56 = xaire_st_check("37b.parse_bad_float", "(air-module m (func xa_main () -> (f64) (block entry () (ret (f \"not_a_float\")))))", "xa_main", nil, 100, nil, trap, "parse", Acc_55),
    M37c = "(air-module m37c (func xa_main () -> (i32) (block entry () (= (r i32) (l.sdiv (i 7) (i 4294967296))) (ret r))))",
    Acc_57 = xaire_st_check("37c.sdiv_i32_wrap_div0", M37c, "xa_main", nil, 1000, nil, trap, "div0", Acc_56),
    M38 = "(air-module m38\n                 (func xa_main () -> (i32 b1 val i64 val)\n                   (block entry ()\n                     (= (p ptr) (l.alloc (i 16) (i 8)))\n                     (l.store i32 p (i 8) (i 5))\n                     (= ((old i32) (ok b1)) (l.cas i32 p (i 8) (i 4294967301) (i 99)))\n                     (= (p1 ptr) (l.alloc (i 16) (i 8)))\n                     (= s_ok (h.const (str \"ok\")))\n                     (l.store val p1 (i 8) s_ok)\n                     (= (p2 ptr) (l.alloc (i 16) (i 8)))\n                     (l.memcpy p2 p1 (i 16))\n                     (= copied (l.load val p2 (i 8)))\n                     (= ct (h.const t))\n                     (= (tw i64) (l.bitcast i64 ct))\n                     (= tv (l.bitcast val (i 19)))\n                     (ret old ok copied tw tv))))",
    Acc_58 = xaire_st_check("38.cas_memcpy_wval_t_tag3", M38, "xa_main", nil, 1000, nil, done, "(values 5 t \"ok\" 19 t)", Acc_57),
    M39a = "(air-module m39a\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (h.arena.enter)\n                      (= (p ptr) (l.alloc (i 24) (i 8)))\n                      (= c123 (h.const 123))\n                      (l.store val p (i 8) c123)\n                      (= (v val) (l.tag p (i 1)))\n                      (= v2 (h.arena.exit v))\n                      (= out (l.load val v2 (i 7)))\n                      (ret out))))",
    Acc_59 = xaire_st_check("39a.arena_evac_href", M39a, "xa_main", nil, 1000, nil, done, "123", Acc_58),
    M39b = "(air-module m39b\n                  (func xa_main () -> (i64)\n                    (block entry ()\n                      (h.arena.enter)\n                      (= (p ptr) (l.alloc (i 24) (i 8)))\n                      (l.store i64 p (i 8) (i 123))\n                      (= c0 (h.const 0))\n                      (= _k (h.arena.exit c0))\n                      (= (boom i64) (l.load i64 p (i 8)))\n                      (ret boom))))",
    Acc_60 = xaire_st_check("39b.arena_interior_uaf", M39b, "xa_main", nil, 1000, nil, trap, "arena-use-after-free", Acc_59),
    M39c = "(air-module m39c\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (h.arena.enter)\n                      (= a (h.const 1152921504606846976))\n                      (= big (h.mul a a))\n                      (= c0 (h.const 0))\n                      (= _k (h.arena.exit c0))\n                      (= c1 (h.const 1))\n                      (= boom (h.add big c1))\n                      (ret boom))))",
    Acc_61 = xaire_st_check("39c.arena_bigint_uaf", M39c, "xa_main", nil, 1000, nil, trap, "arena-use-after-free", Acc_60),
    M40 = "(air-module m40\n                 (data dstr string \"frozen\")\n                 (func xa_main ((m val)) -> (val b1 b1 b1 val b1 b1 val)\n                   (block entry ((m val))\n                     (= knil (h.const nil))\n                     (h.case knil ((nil bnil)) (default bdef)))\n                   (block bdef ()\n                     (= z0 (h.const 0))\n                     (= b0 (l.eq (i 0) (i 1)))\n                     (ret z0 b0 b0 b0 z0 b0 b0 z0))\n                   (block bnil ()\n                     (= big1 (h.const 1152921504606846976))\n                     (= big2 (h.const 1152921504606846976))\n                     (= (neq b1) (h.num.eq big1 big2))\n                     (= c3 (h.const 3)) (= c5 (h.const 5))\n                     (= (flt b1) (h.fx.lt c3 c5))\n                     (= c7 (h.const 7))\n                     (= (isf b1) (h.is fix c7))\n                     (= c55 (h.const 55))\n                     (= m1 (call.rt rt_b_put m (sym k) c55))\n                     (= mv (h.map.get m1 (sym k)))\n                     (= (p ptr) (l.alloc (i 16) (i 8)))\n                     (= (pi i64) (l.bitcast i64 p))\n                     (= (p_ok b1) (l.gt pi (i 0)))\n                     (= s1 (h.const (data dstr)))\n                     (= s2 (h.const (data dstr)))\n                     (= (deq b1) (h.eq s1 s2))\n                     (= stv (h.struct.new raw-i64-struct (i 7)))\n                     (ret mv neq flt isf m1 p_ok deq stv))))",
    Acc_62 = xaire_st_check("40.hcase_nil_newops_rtbput_fmt", M40, "xa_main", [#{}], 1000, nil, done, "(values 55 t t t #{k:55} t t #<struct raw-i64-struct 7>)", Acc_61),
    M40b = "(air-module m40b\n                  (func helper () -> (val) (block entry () (= r1 (h.const 1)) (ret r1)))\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (h.catch.enter (blk h))\n                      (tailcall helper))\n                    (block h () (= r2 (h.const 2)) (ret r2))))",
    Acc_63 = xaire_st_check("40b.tailcall_inside_catch_trap", M40b, "xa_main", nil, 1000, nil, trap, "user", Acc_62),
    M41 = "(air-module m41\n                 (func vec ((x val)) -> (val) (block entry ((x val)) (= r (h.add x x)) (ret r)))\n                 (func xa_main () -> (val val b1 b1 b1 b1 val val i64 i64 val val b1 val)\n                   (block entry ()\n                     (= cnil (h.const nil))\n                     (= nc (h.car cnil))\n                     (= nd (h.cdr cnil))\n                     (= sa (h.const (sym a)))\n                     (= sb (h.const (sym b)))\n                     (= (wa i64) (l.val.bits sa))\n                     (= (wb i64) (l.val.bits sb))\n                     (= (sym-diff b1) (l.ne wa wb))\n                     (= (sym-same b1) (l.eq wa wa))\n                     (= (lnil b1) (h.is list cnil))\n                     (= c1 (h.const 1))\n                     (= p (h.cons c1 cnil))\n                     (= (lpair b1) (h.is list p))\n                     (= hd (l.load val p (i 7)))\n                     (= tl (l.load val p (i 15)))\n                     (= v (call.rt rt_b_vec c1 c1))\n                     (= (vh i64) (l.load i64 v (i -5)))\n                     (= (vh_k i64) (l.and vh (i 248)))\n                     (= fv (h.f64.box (f 1.5)))\n                     (= (fh i64) (l.load i64 fv (i -5)))\n                     (= (fh_k i64) (l.and fh (i 248)))\n                     (= fnp (call.rt rt_b_numberp fv))\n                     (= inp (call.rt rt_b_numberp c1))\n                     (= (fnum b1) (h.is number fv))\n                     (= bclo (h.clo.new __xa_b_vec))\n                     (= bv (call.clo bclo c1 c1))\n                     (ret nc nd sym-diff sym-same lnil lpair hd tl vh_k fh_k fnp inp fnum bv))))",
    Acc_64 = xaire_st_check("41.m2_neon_eval_fixes", M41, "xa_main", nil, 1000, nil, done, "(values nil nil t t t t 1 nil 104 216 nil t t #(1 1))", Acc_63),
    M41b = "(air-module m41b\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (= c42 (h.const 42))\n                      (= r (h.car c42))\n                      (ret r))))",
    Acc_65 = xaire_st_check("41b.hcar_int_trap", M41b, "xa_main", nil, 1000, nil, trap, "type", Acc_64),
    M42 = "(air-module m42\n                 (func add_caps ((x val)) -> (val)\n                   (block entry ((x val))\n                     (= sc (l.clo.self))\n                     (= c0 (l.load val sc (i 36)))\n                     (= c1 (l.load val sc (i 44)))\n                     (= s0 (h.add c0 c1))\n                     (= s1 (h.add s0 x))\n                     (ret s1)))\n                 (func xa_main () -> (val)\n                   (block entry ()\n                     (= a (h.const 10))\n                     (= b (h.const 20))\n                     (= x (h.const 12))\n                     (= clo (h.clo.new add_caps a b))\n                     (= r (call.clo clo x))\n                     (ret r))))",
    Acc_66 = xaire_st_check("42.l_clo_self", M42, "xa_main", nil, 1000, nil, done, "42", Acc_65),
    M43 = "(air-module m43\n                 (attrs privileged)\n                 (data d_bytes bytes \"abc\")\n                 (data d_raw raw (1 2 3))\n                 (func xa_main () -> (val val val i64 b1 b1 b1 b1 b1 i64)\n                   (block entry ()\n                     (= (hp0 i64) (l.hp.get))\n                     (= (hl0 i64) (l.hl.get))\n                     (= (fp0 i64) (l.fp.get))\n                     (= (fp_ok b1) (l.ne fp0 (i 0)))\n                     (= (sa1 i64) (l.sym.addr (sym rt_symtab)))\n                     (= (sa2 i64) (l.sym.addr (sym rt_symtab)))\n                     (= (sa3 i64) (l.sym.addr (sym rt_other)))\n                     (= (sa_eq b1) (l.eq sa1 sa2))\n                     (= (sa_ne b1) (l.ne sa1 sa3))\n                     (= (p0 ptr) (l.i64.to.ptr hp0))\n                     (= (p1 ptr) (l.ptr.add p0 (i 8)))\n                     (= (p2 ptr) (l.ptr.add p0 (i 16)))\n                     (= (i1 i64) (l.ptr.to.i64 p1))\n                     (= (delta i64) (l.sub i1 hp0))\n                     (l.store i64 p0 (i 0) (i 6152))\n                     (= c10 (h.const 10))\n                     (= c20 (h.const 20))\n                     (l.store val p1 (i 0) c10)\n                     (l.store val p2 (i 0) c20)\n                     (= (nhp i64) (l.add hp0 (i 24)))\n                     (l.hp.set nhp)\n                     (= (hp1 i64) (l.hp.get))\n                     (= (hp_ok b1) (l.eq hp1 nhp))\n                     (= (nhl i64) (l.add hl0 (i 4096)))\n                     (l.hl.set nhl)\n                     (= (hl1 i64) (l.hl.get))\n                     (= (hl_ok b1) (l.eq hl1 nhl))\n                     (= (tagw i64) (l.add hp0 (i 1)))\n                     (= (pv val) (l.val.from.i64 tagw))\n                     (= (v7 val) (l.val.from.i64 (i 56)))\n                     (= (vnil val) (l.val.from.i64 (i 7)))\n                     (l.tc.store i64 (sym gc-minor-cnt) (i 42))\n                     (= (mc i64) (l.tc.load i64 (sym gc-minor-cnt)))\n                     (ret pv v7 vnil delta fp_ok hp_ok sa_eq sa_ne hl_ok mc))))",
    Acc_67 = xaire_st_check("43.m4a_priv_ops_and_tc", M43, "xa_main", nil, 1000, nil, done, "(values (10 . 20) 7 nil 8 t t t t t 42)", Acc_66),
    M44 = "(air-module m44\n                 (func xa_main () -> (val)\n                   (block entry ()\n                     (= (v val) (l.tc.load extra-args (i -1)))\n                     (ret v))))",
    Acc_68 = xaire_st_check("44.tc_oob_trap", M44, "xa_main", nil, 1000, nil, trap, "bounds", Acc_67),
    M45 = "(air-module m45\n                 (data db bytes (65 66 67))\n                 (func xa_main () -> (val)\n                   (block entry ()\n                     (= b (h.const (data db)))\n                     (ret b))))",
    Acc_69 = xaire_st_check("45.data_bytes_list", M45, "xa_main", nil, 1000, nil, done, "\"ABC\"", Acc_68),
    M46 = "(air-module m46\n                 (data dr raw (10 20 30 40))\n                 (func xa_main () -> (i64)\n                   (block entry ()\n                     (= (b0 i8) (l.load i8 (data dr) (i 0)))\n                     (= (b2 i8) (l.load i8 (data dr) (i 2)))\n                     (= (w0 i64) (l.zext i64 b0))\n                     (= (w2 i64) (l.zext i64 b2))\n                     (= (s i64) (l.add w0 w2))\n                     (ret s))))",
    Acc_70 = xaire_st_check("46.data_raw_bytes", M46, "xa_main", nil, 1000, nil, done, "40", Acc_69),
    M47 = "(air-module m47\n                 (attrs privileged)\n                 (func xa_main () -> (i64 i64 i64 i64 b1)\n                   (attrs (effects read write sync) (caps))\n                   (block entry ()\n                     (= (buf ptr) (l.alloca (i 24)))\n                     (= (z0 i64) (l.load i64 buf (i 0)))\n                     (= (z1 i64) (l.load i64 buf (i 16)))\n                     (l.store i64 buf (i 0) (i 12345))\n                     (l.store i64 buf (i 8) (i 67890))\n                     (= (v0 i64) (l.load i64 buf (i 0)))\n                     (= (v1 i64) (l.load i64 buf (i 8)))\n                     (= (addr i64) (l.ptr.to.i64 buf))\n                     (= (rem i64) (l.urem addr (i 16)))\n                     (= (aligned b1) (l.eq rem (i 0)))\n                     (l.icache.flush addr (i 32))\n                     (ret z0 z1 v0 v1 aligned))))",
    Acc_71 = xaire_st_check("47.m4b_alloca_icache", M47, "xa_main", nil, 1000, nil, done, "(values 0 0 12345 67890 t)", Acc_70),
    M48 = "(air-module m48\n                 (data s1 string \"abcdefghij\")\n                 (func xa_main () -> (i64 i64 b1)\n                   (block entry ()\n                     (= x (h.const (data s1)))\n                     (= (w0 i64) (l.load i64 x (i 14)))\n                     (= (w1 i64) (l.load i64 x (i 22)))\n                     (= (m1 i64) (l.and w1 (i 65535)))\n                     (= (e b1) (l.eq m1 (i 27241)))\n                     (ret w0 w1 e))))",
    Acc_72 = xaire_st_check("48.str_word_load", M48, "xa_main", nil, 1000, nil, done, "(values 7523094288207667809 27241 t)", Acc_71),
    lists:reverse(Acc_72).

%% Little-endian 8-byte word of a host string's data from byte `idx` (bytes past the end read as the NUL terminator and
%% zero padding of the 8-byte-rounded data area), modelling an i64 `l.load` at `14 + idx` on a string.
% -spec xaire_str_word(string(), integer(), integer(), any(), any()) -> any().
xaire_str_word(S, Idx, K, Mul, Acc) ->
    case (K >= 8) of
        true -> Acc;
        false ->
            xaire_str_word(S, Idx, al_wrap((K + 1)), (Mul * 256), case ((Idx + K) < al_len(S)) of
    true -> (Acc + (al_at(S, (Idx + K)) * Mul));
    false -> Acc
end)
    end.

%% Prints failing self-test diagnostics to stderr, prints the pass/total summary, and returns exit code 0 or 1.
% !caps: !io
% -spec xaire_report_self_tests(xaae_any_list(), integer(), integer()) -> integer().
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
            Nm = al_nth(0, R),
            Ok = al_nth(1, R),
            Got = al_nth(2, R),
            Exp = al_nth(3, R),
            case al_truthy(Ok) of
                true -> xaire_report_self_tests(al_cdr(Results), al_wrap((PassCnt + 1)), FailCnt);
                false ->
                    print_err(("FAIL " ++ (Nm ++ (": got=" ++ (Got ++ (" expected=" ++ Exp)))))),
                    xaire_report_self_tests(al_cdr(Results), PassCnt, al_wrap((FailCnt + 1)))
            end
    end.

%% Prints `xa_air_eval` CLI usage and supported flags to stdout and returns exit code 0.
% !caps: !io
% -spec xaire_print_help() -> integer().
xaire_print_help() ->
    print("Usage: xa_air_eval [OPTIONS]"),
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
        true -> [true | Cfg];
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
                                true -> [nil | "missing value for --file"];
                                false -> xaire_parse_cli(al_cdr(Rem), al_put(Cfg, "file", al_car(Rem)))
                            end;
                            false -> case (A =:= "--eval") of
                                true -> case (Rem =:= nil orelse Rem =:= []) of
                                    true -> [nil | "missing value for --eval"];
                                    false -> xaire_parse_cli(al_cdr(Rem), al_put(Cfg, "eval", al_car(Rem)))
                                end;
                                false -> case (A =:= "--call") of
                                    true -> case (Rem =:= nil orelse Rem =:= []) of
                                        true -> [nil | "missing value for --call"];
                                        false -> xaire_parse_cli(al_cdr(Rem), al_put(Cfg, "call", al_car(Rem)))
                                    end;
                                    false -> case (A =:= "--args") of
                                        true -> case (Rem =:= nil orelse Rem =:= []) of
                                            true -> [nil | "missing value for --args"];
                                            false -> xaire_parse_cli(al_cdr(Rem), al_put(Cfg, "args", al_car(Rem)))
                                        end;
                                        false -> case (A =:= "--fuel") of
                                            true -> case (Rem =:= nil orelse Rem =:= []) of
                                                true -> [nil | "missing value for --fuel"];
                                                false ->
                                                    Fv = xaire_parse_int_str(al_car(Rem)),
                                                    case ((Fv =:= nil orelse Fv =:= []) orelse (Fv < 0)) of
                                                        true -> [nil | ("invalid --fuel value: " ++ al_car(Rem))];
                                                        false -> xaire_parse_cli(al_cdr(Rem), al_put(Cfg, "fuel", Fv))
                                                    end
                                            end;
                                            false -> case (A =:= "--expect-trap") of
                                                true -> case (Rem =:= nil orelse Rem =:= []) of
                                                    true -> [nil | "missing value for --expect-trap"];
                                                    false -> xaire_parse_cli(al_cdr(Rem), al_put(Cfg, "expect-trap", al_car(Rem)))
                                                end;
                                                false -> [nil | ("unknown option: " ++ A)]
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
% -spec xaire_parse_cli_args_str(any()) -> xaae_parse_res().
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
    print_err(("xa_air_eval: error: " ++ Msg)),
    2.

%% Exported CLI entrypoint (`!io !fs-ro`) dispatching `--help`, `--self-test`, or module
%% execution with `--expect-trap` exit-code matching.
% !caps: (!io !fs-ro)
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
                                false ->
                                    Fp = maps:get("file", Cfg, nil),
                                    case al_null(sys_stat(Fp)) of
                                        true -> xaire_err(("file not found: " ++ Fp));
                                        false -> xaire_ok(read_file(Fp))
                                    end
                            end,
                            case al_truthy(xaire_err_p(SrcRes)) of
                                true ->
                                    print_err(("xa_air_eval: error: " ++ al_cdr(SrcRes))),
                                    1;
                                false ->
                                    Ar = xaire_parse_cli_args_str(maps:get("args", Cfg, nil)),
                                    case al_truthy(xaire_err_p(Ar)) of
                                        true -> xaire_usage_err(al_cdr(Ar));
                                        false ->
                                            Res = xaire_run_src(al_cdr(SrcRes), maps:get("call", Cfg, nil), al_cdr(Ar), maps:get("fuel", Cfg, nil), maps:get("check-facts", Cfg, nil)),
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

al_sym(S) when is_list(S) -> list_to_atom(S);
al_sym(A) when is_atom(A) -> A.

al_apply(F, Args) when is_function(F) -> erlang:apply(F, Args).

al_pairp([_ | _]) -> true;
al_pairp(_) -> false.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

