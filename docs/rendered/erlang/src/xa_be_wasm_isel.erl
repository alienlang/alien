% [Alien pure view (erlang) | 232 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_be_wasm_loc/2, xa_be_wasm_kconst_of/2, xa_be_wasm_lvt/2, xa_be_wasm_conv/3, xa_be_wasm_load_cell/2, xa_be_wasm_fbits/1, xa_be_wasm_new_lbl/2, xa_be_wasm_emit_data/2, xa_be_wasm_static_f64_box/3, xa_be_wasm_str_const/3, xa_be_wasm_sym_const/3, xa_be_wasm_int_val/3, xa_be_wasm_tvec_const/4, xa_be_wasm_data_const/5, xa_be_wasm_bytes_to_str/2, xa_be_wasm_op/6, xa_be_wasm_ops/5, xa_be_wasm_set/4, xa_be_wasm_wrap/2, xa_be_wasm_zmask/1, xa_be_wasm_mem_width/1, xa_be_wasm_chk_stub/1, xa_be_wasm_chk_addr/4, xa_be_wasm_chk_addr_b/4, xa_be_wasm_bias_p/1, xa_be_wasm_moff/1, xa_be_wasm_chk_limit/3, xa_be_wasm_oob_br/1, xa_be_wasm_chk_span/2, xa_be_wasm_chk_range/4, xa_be_wasm_addr/6, xa_be_wasm_vmem_addr/5, xa_be_wasm_addr_b/6, xa_be_wasm_addrx_b/8, xa_be_wasm_addrx/8, xa_be_wasm_load_ty/2, xa_be_wasm_load_ty_o/3, xa_be_wasm_store_ty/2, xa_be_wasm_store_ty_o/3, xa_be_wasm_mem_vt/1, xa_be_wasm_imm_type/1, xa_be_wasm_fn_info/2, xa_be_wasm_thunk_slot/2, xa_be_wasm_code_lbl_name/2, xa_be_wasm_spill/3, xa_be_wasm_reload/3, xa_be_wasm_any_local_val_p/2, xa_be_wasm_any_local_val_loop/2, xa_be_wasm_across/3, xa_be_wasm_unsynced/4, xa_be_wasm_ssync_drop/3, xa_be_wasm_stage/5, xa_be_wasm_argv32/2, xa_be_wasm_clear_stage/3, xa_be_wasm_recv/5, xa_be_wasm_recv_extra/5, xa_be_wasm_native_rets_p/3, xa_be_wasm_native_pops/3, xa_be_wasm_native_recv/3, xa_be_wasm_native_pad/4, xa_be_wasm_native_to_mv/3, xa_be_wasm_call_legacy/2, xa_be_wasm_info_rvts/1, xa_be_wasm_info_pvts/1, xa_be_wasm_tys_to_vts/2, xa_be_wasm_info_rvt/1, xa_be_wasm_info_nres/1, xa_be_wasm_variadic_p/2, xa_be_wasm_emit_call_core/5, xa_be_wasm_emit_call/6, xa_be_wasm_clo_callee/6, xa_be_wasm_clo_argv/3, xa_be_wasm_emit_call_clo/6, xa_be_wasm_emit_alloc/6, xa_be_wasm_emit_alloc_fill/6, xa_be_wasm_emit_clo_new/6, xa_be_wasm_clo_fill/5, xa_be_wasm_op2/5, xa_be_wasm_alu/6, xa_be_wasm_cmp_vt/2, xa_be_wasm_cmp/6, xa_be_wasm_shift/5, xa_be_wasm_mul_pow2_ovf/5, xa_be_wasm_mul_ovf/4, xa_be_wasm_ovf/5, xa_be_wasm_divrem/5, xa_be_wasm_divrem_fallback/5, xa_be_wasm_sdiv_m1_fix/2, xa_be_wasm_fbin/6, xa_be_wasm_fminmax/4, xa_be_wasm_fcmp/4, xa_be_wasm_opty/2, xa_be_wasm_move/4, xa_be_wasm_ld64_off_stub/1, xa_be_wasm_st64_off_stub/1, xa_be_wasm_emit_load/4, xa_be_wasm_emit_store/4, xa_be_wasm_emit_loadx/4, xa_be_wasm_emit_storex/4, xa_be_wasm_emit_store_wb/4, xa_be_wasm_tc_addr/5, xa_be_wasm_emit_tc_load/4, xa_be_wasm_emit_tc_store/4, xa_be_wasm_emit_mem_bulk/5, xa_be_wasm_emit_atomic/5, xa_be_wasm_sys_routine_p/1, xa_be_wasm_sys_const/1, xa_be_wasm_unsup_sys_msg/2, xa_be_wasm_emit_sys/6, xa_be_wasm_take_pad/3, xa_be_wasm_scrub/3, xa_be_wasm_slot_ids/3, xa_be_wasm_scrub_loop/5, xa_be_wasm_emit_arena_exit/6, xa_be_wasm_scrub_keep_stage/3, xa_be_wasm_keep_range/3, xa_be_wasm_unstage/4, xa_be_wasm_emit_unary/5, xa_be_wasm_emit_rotr32/4, xa_be_wasm_emit_select/4, xa_be_wasm_emit_sym_addr/4, xa_be_wasm_emit_nullary_call/6, xa_be_wasm_lower_inst/6, xa_be_wasm_ffi_vt/1, xa_be_wasm_emit_call_ext/6, xa_be_wasm_ext_args/5, xa_be_wasm_host_enter/3, xa_be_wasm_outlined_frame_p/2, xa_be_wasm_epi/3, xa_be_wasm_pro/3, xa_be_wasm_edge_idx/2, xa_be_wasm_label_level/2, xa_be_wasm_fwd_depth/4, xa_be_wasm_edge_copy/5, xa_be_wasm_edge/6, xa_be_wasm_back_edge/5, xa_be_wasm_edge_push/5, xa_be_wasm_edge_pop/3, xa_be_wasm_brif_p/3, xa_be_wasm_brif/5, xa_be_wasm_fall_p/3, xa_be_wasm_br_arm/6, xa_be_wasm_emit_br/5, xa_be_wasm_emit_ret/4, xa_be_wasm_ret_extra/5, xa_be_wasm_ret_after_call/4, xa_be_wasm_retguard/1, xa_be_wasm_rcall/3, xa_be_wasm_ricall/3, xa_be_wasm_emit_tailcall/4, xa_be_wasm_guard_ret/5, xa_be_wasm_stage_tail/5, xa_be_wasm_emit_tailcall_clo/4, xa_be_wasm_trap_fn/1, xa_be_wasm_lower_term/5, xa_be_wasm_emit_switch/6, xa_be_wasm_switch_arms/9, xa_be_wasm_op_supported_p/1, xa_be_wasm_fn_unsup/2, xa_be_wasm_unsup_blks/4, xa_be_wasm_unsup_rt_msg/2, xa_be_wasm_unsup_insts/4, xa_be_wasm_unsup_term/2, xa_be_wasm_data_lbl_known_p/2, xa_be_wasm_assign_locals/7, xa_be_wasm_assign_params/5, xa_be_wasm_assign_dsts/7, xa_be_wasm_assign_dlist/5, xa_be_wasm_seed_params/5, xa_be_wasm_inst_stage/2, xa_be_wasm_term_stage/2, xa_be_wasm_scan_fn/9, xa_be_wasm_call_op_p/1, xa_be_wasm_native_reserve/1, xa_be_wasm_scan_insts/9, xa_be_wasm_bparams/4, xa_be_wasm_label_targets/5, xa_be_wasm_label_marks/6, xa_be_wasm_label_levels/5, xa_be_wasm_dispatch_plan/7, xa_be_wasm_insts_has_hnd_p/3, xa_be_wasm_fn_has_hnd_p/3, xa_be_wasm_mk_fx/5, xa_be_wasm_emit_blk/5, xa_be_wasm_emit_insts/7, xa_be_wasm_emit_blks/6, xa_be_wasm_open_blocks/2, xa_be_wasm_alloc_pro/3, xa_be_wasm_emit_dispatch/2, xa_be_wasm_init_slot_params_loop/6, xa_be_wasm_init_slot_params/3, xa_be_wasm_emit_body/3, xa_be_wasm_compile_fn/5, xa_be_wasm_ns_bump/2, xa_be_wasm_ns_count_insts/4, xa_be_wasm_ns_count/4, xa_be_wasm_ns_p/2, xa_be_wasm_ns_split/6, xa_be_wasm_ns_insts/7, xa_be_wasm_ns_blks/6, xa_be_wasm_nosimd_fn/1, xa_be_wasm_compile_fns/6, xa_be_wasm_vinfo/1, xa_be_wasm_vop_ty/2, xa_be_wasm_vfl_p/1, xa_be_wasm_vbin_code/2, xa_be_wasm_vpush2/6, xa_be_wasm_vfmm_code/2, xa_be_wasm_emit_v_i64mm/6, xa_be_wasm_emit_v_i8mul/5, xa_be_wasm_push_vbin/5, xa_be_wasm_emit_vbin/5, xa_be_wasm_push_vsqrt/4, xa_be_wasm_emit_vsqrt/4, xa_be_wasm_vlane_f64/6, xa_be_wasm_vlane_i64/6, xa_be_wasm_vconst_rep/4, xa_be_wasm_emit_vbcast/4, xa_be_wasm_emit_vextract/4, xa_be_wasm_emit_vmovemask/4, xa_be_wasm_emit_vwiden/4, xa_be_wasm_vred_i/8, xa_be_wasm_vred_f/8, xa_be_wasm_vred_stack/8, xa_be_wasm_vred_stack_op/2, xa_be_wasm_emit_vreduce/4, xa_be_wasm_simd_op_p/1, xa_be_wasm_vop_p/1, xa_be_wasm_v128_ty_p/1, xa_be_wasm_v_wide_dsts_p/1, xa_be_wasm_v_wide_ty_p/1, xa_be_wasm_v_wide_p/3]).

%% Local index of an SSA value in the current function (error when unknown).
xa_be_wasm_loc(Name, Fx) ->
    I = maps:get(Name, maps:get("loc", Fx, nil), nil),
    case (I =:= nil orelse I =:= []) of
        true -> error(("xa-be-wasm: unknown SSA value " ++ al_str(Name) ++ " in " ++ al_str(maps:get("name", Fx, nil))));
        false -> I
    end.

%% Tagged word of SSA value name when it is a rematerialized constant (xa-be-wasm-kconst-map), else nil.
xa_be_wasm_kconst_of(Name, Fx) ->
    Km = maps:get("kconst", Fx, nil),
    case (Km =:= nil orelse Km =:= []) of
        true -> nil;
        false -> maps:get(Name, Km, nil)
    end.

%% Wasm valtype of an SSA value's local.
xa_be_wasm_lvt(Name, Fx) ->
    V = maps:get(Name, maps:get("lvt", Fx, nil), nil),
    case (V =:= nil orelse V =:= []) of
        true -> 126;
        false -> V
    end.

%% Convert the value on the wasm stack from valtype `from` to valtype `to` (bit-preserving moves).
xa_be_wasm_conv(From, To, Acc) ->
    case (From =:= To) of
        true -> Acc;
        false -> case ((From =:= 127) andalso (To =:= 126)) of
            true -> al_cons(173, Acc);
            false -> case ((From =:= 126) andalso (To =:= 127)) of
                true -> al_cons(167, Acc);
                false -> case ((From =:= 126) andalso (To =:= 124)) of
                    true -> al_cons(191, Acc);
                    false -> case ((From =:= 124) andalso (To =:= 126)) of
                        true -> al_cons(189, Acc);
                        false -> case ((From =:= 126) andalso (To =:= 125)) of
                            true -> [190 | al_cons(167, Acc)];
                            false -> case ((From =:= 125) andalso (To =:= 126)) of
                                true -> [172 | al_cons(188, Acc)];
                                false -> case ((From =:= 127) andalso (To =:= 125)) of
                                    true -> al_cons(190, Acc);
                                    false -> case ((From =:= 125) andalso (To =:= 127)) of
                                        true -> al_cons(188, Acc);
                                        false -> case ((From =:= 124) andalso (To =:= 125)) of
                                            true -> al_cons(182, Acc);
                                            false -> case ((From =:= 125) andalso (To =:= 124)) of
                                                true -> al_cons(187, Acc);
                                                false -> case ((From =:= 127) andalso (To =:= 124)) of
                                                    true -> [191 | al_cons(173, Acc)];
                                                    false -> case ((From =:= 124) andalso (To =:= 127)) of
                                                        true -> [167 | al_cons(189, Acc)];
                                                        false -> error(("xa-be-wasm: unsupported value conversion " ++ al_str(From) ++ " -> " ++ al_str(To)))
                                                    end
                                                end
                                            end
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

%% Load an 8-byte cell at a data label (`i32.const addr; i64.load`).
xa_be_wasm_load_cell(Lbl, Acc) ->
    xa_obj_wasm_mem(41, 3, 0, xa_be_wasm_addr32(Lbl, 0, Acc)).

%% Decode an imm-f payload string into its IEEE-754 64-bit pattern.
xa_be_wasm_fbits(A1) ->
    Sp = xa_be_a64_float_special_bits(A1),
    case (not (Sp =:= nil orelse Sp =:= [])) of
        true -> Sp;
        false -> case al_truthy(xa_air_hex_imm_p(A1)) of
            true -> xa_be_a64_parse_hex_i64(A1);
            false -> xa_be_a64_f64_to_bits(al_f64(A1))
        end
    end.

%% Allocate a fresh data label with prefix through the cmod id counter, returning (lbl . mc).
xa_be_wasm_new_lbl(Pfx, Mc) ->
    Lp = xa_cmod_next_id(maps:get("cmod", Mc, nil)),
    Cm = al_cdr(Lp),
    al_cons(xa_obj_sym(Pfx, al_car(Lp), Cm), al_put(Mc, "cmod", Cm)).

%% Append one data IR record to the cmod data section held in mc.
xa_be_wasm_emit_data(Rec, Mc) ->
    al_put(Mc, "cmod", xa_cmod_emit_data(Rec, maps:get("cmod", Mc, nil))).

%% Push a boxed f64 constant (static 16-byte box object, tag 5) as an i64 val, deduplicated by raw bits.
xa_be_wasm_static_f64_box(Bits, Mc, Acc) ->
    Fmap = maps:get("f64-lbls", Mc, nil),
    Hit = case (Fmap =:= nil orelse Fmap =:= []) of
        true -> nil;
        false -> maps:get(Bits, Fmap, nil)
    end,
    case (not (Hit =:= nil orelse Hit =:= [])) of
        true -> al_cons(xa_be_wasm_addr64(Hit, 5, Acc), Mc);
        false ->
            Lp = xa_be_wasm_new_lbl("xbw_df64_", Mc),
            Lbl = al_car(Lp),
            Mc1 = begin
                _Th1 = al_cdr(Lp),
                _Th2 = xa_be_wasm_emit_data([50], _Th1),
                _Th3 = xa_be_wasm_emit_data([0, Lbl], _Th2),
                _Th4 = xa_be_wasm_emit_data([46, 4312], _Th3),
                xa_be_wasm_emit_data([46, Bits], _Th4)
            end,
            Mc2 = case (Fmap =:= nil orelse Fmap =:= []) of
                true -> Mc1;
                false -> al_put(Mc1, "f64-lbls", al_put(Fmap, Bits, Lbl))
            end,
            al_cons(xa_be_wasm_addr64(Lbl, 5, Acc), Mc2)
    end.

%% Push a static string object pointer (tag 2), using the empty-string singleton for "".
xa_be_wasm_str_const(S, Mc, Acc) ->
    case (al_len(S) =:= 0) of
        true -> al_cons(xa_be_wasm_load_cell("rt_val_empty_str", Acc), Mc);
        false ->
            Pr = xa_cmod_intern_str(S, maps:get("cmod", Mc, nil)),
            Cm = al_cdr(Pr),
            Lbl = xa_obj_sym("xstr_", al_car(Pr), Cm),
            al_cons(xa_be_wasm_addr64(Lbl, 2, Acc), al_put(Mc, "cmod", Cm))
    end.

%% Push an interned symbol value (loaded from its startup-initialized xsym_ slot, or rt_val_t for t).
xa_be_wasm_sym_const(S, Mc, Acc) ->
    Low = string:lowercase(S),
    case (Low =:= "t") of
        true -> al_cons(xa_be_wasm_load_cell("rt_val_t", Acc), Mc);
        false ->
            Pr = xa_cmod_intern_sym(Low, maps:get("cmod", Mc, nil)),
            Cm = al_cdr(Pr),
            Lbl = xa_obj_sym("xsym_", al_car(Pr), Cm),
            al_cons(xa_be_wasm_load_cell(Lbl, Acc), al_put(Mc, "cmod", Cm))
    end.

%% Push an integer as a tagged val: inline fixnum or a startup-parsed BigInt slot.
xa_be_wasm_int_val(N, Mc, Acc) ->
    case al_truthy(xa_be_a64_fixnum_fits(N)) of
        true -> al_cons(xa_obj_wasm_i64_const((N * 8), Acc), Mc);
        false ->
            Pr = xa_cmod_intern_big(al_str(N), maps:get("cmod", Mc, nil)),
            Cm = al_cdr(Pr),
            Lbl = xa_obj_sym("xbig_", al_car(Pr), Cm),
            al_cons(xa_be_wasm_load_cell(Lbl, Acc), al_put(Mc, "cmod", Cm))
    end.

%% Push a static typed-vector object (u8/i32/i64) built from payload as a tagged val.
xa_be_wasm_tvec_const(Kind, Payload, Mc, Acc) ->
    Lp = xa_be_wasm_new_lbl("xbw_dtv_", Mc),
    Lbl = al_car(Lp),
    Xs = case (Payload =:= nil orelse Payload =:= []) of
        true -> nil;
        false -> xa_be_a64_vec_to_list(Payload)
    end,
    N = xa_list_len(Xs),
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
    Aligned = xa_be_a64_align_up((16 + (N * Eb)), 8),
    Hdr = (Knum + (Aligned * 256)),
    Mc1 = begin
        _Th1 = al_cdr(Lp),
        _Th2 = xa_be_wasm_emit_data([50], _Th1),
        _Th3 = xa_be_wasm_emit_data([0, Lbl], _Th2),
        _Th4 = xa_be_wasm_emit_data([46, Hdr], _Th3),
        xa_be_wasm_emit_data([46, N], _Th4)
    end,
    Cm = maps:get("cmod", Mc1, nil),
    Cm2 = case (Kind =:= "u8-vec") of
        true -> xa_be_a64_emit_byte_list_data(Xs, Cm);
        false -> case (Kind =:= "i32-vec") of
            true -> xa_be_a64_emit_i32_list_data(Xs, Cm);
            false -> xa_be_a64_emit_i64_list_data(Xs, Cm)
        end
    end,
    al_cons(xa_be_wasm_addr64(Lbl, 5, Acc), al_put(Mc1, "cmod", Cm2)).

%% Push the value of a (data LABEL) operand according to its data-map kind (port of the AArch64 kit's rules).
xa_be_wasm_data_const(Lbl, Boxed, Fx, Mc, Acc) ->
    Dm = maps:get("dm", Fx, nil),
    Entry = case (Dm =:= nil orelse Dm =:= []) of
        true -> nil;
        false -> maps:get(Lbl, Dm, nil)
    end,
    case (Entry =:= nil orelse Entry =:= []) of
        true -> error(("unsupported on wasm32: unresolved AIR data label " ++ al_str(Lbl)));
        false ->
            Kind = al_nth(0, Entry),
            Payload = al_nth(1, Entry),
            case (Kind =:= "string") of
                true -> xa_be_wasm_str_const(Payload, Mc, Acc);
                false -> case (Kind =:= "bytes") of
                    true -> case is_list(Payload) of
                        true -> xa_be_wasm_str_const(Payload, Mc, Acc);
                        false -> xa_be_wasm_str_const(xa_be_wasm_bytes_to_str(xa_be_a64_vec_to_list(Payload), nil), Mc, Acc)
                    end;
                    false -> case (Kind =:= "raw") of
                        true -> case is_number(Payload) of
                            true -> al_cons(xa_obj_wasm_i64_const(Payload, Acc), Mc);
                            false -> case (is_list(Payload) orelse
                                (is_list(Payload) andalso Payload =/= []) orelse
                                (is_tuple(Payload) andalso element(1, Payload) =:= al_vec)) of
                                true -> Rmap = maps:get("raw-lbls", Mc, nil),
                                Rkey = case (Rmap =:= nil orelse Rmap =:= []) of
                                    true -> nil;
                                    false ->
                                        (case al_truthy(maps:get("rt-p", Fx, nil)) of
    true -> "r:";
    false -> "u:"
end ++ al_str(Lbl))
                                end,
                                Hit = case (Rkey =:= nil orelse Rkey =:= []) of
                                    true -> nil;
                                    false -> maps:get(Rkey, Rmap, nil)
                                end,
                                case (not (Hit =:= nil orelse Hit =:= [])) of
                                    true ->
                                        case (al_car(Hit) =:= Payload) of
                                            true -> al_cons(xa_be_wasm_addr64(al_cdr(Hit), 0, Acc), Mc);
                                            false -> error(("xa-be-wasm: conflicting raw data payload for label " ++ Rkey))
                                        end;
                                    false ->
                                        Lp = xa_be_wasm_new_lbl("xbw_dr_", Mc),
                                        L2 = al_car(Lp),
                                        Mc1 = al_cdr(Lp),
                                        Mc2 = case is_list(Payload) of
                                            true -> al_put(Mc1, "cmod", xa_be_a64_emit_raw_str_data(L2, Payload, maps:get("cmod", Mc1, nil)));
                                            false ->
                                                M1 = begin
                                                    _Th1 = Mc1,
                                                    _Th2 = xa_be_wasm_emit_data([50], _Th1),
                                                    xa_be_wasm_emit_data([0, L2], _Th2)
                                                end,
                                                Cm = xa_be_a64_emit_byte_list_data(xa_be_a64_vec_to_list(Payload), maps:get("cmod", M1, nil)),
                                                al_put(M1, "cmod", Cm)
                                        end,
                                        Mc3 = case (Rkey =:= nil orelse Rkey =:= []) of
                                            true -> Mc2;
                                            false -> al_put(Mc2, "raw-lbls", al_put(Rmap, Rkey, al_cons(Payload, L2)))
                                        end,
                                        al_cons(xa_be_wasm_addr64(L2, 0, Acc), Mc3)
                                end;
                                false -> al_cons(xa_obj_wasm_i64_const(0, Acc), Mc)
                            end
                        end;
                        false -> case (Kind =:= "symbol") of
                            true -> xa_be_wasm_sym_const(al_str(Payload), Mc, Acc);
                            false -> case (Kind =:= "bigint") of
                                true -> Dec = case is_list(Payload) of
                                    true -> Payload;
                                    false -> al_str(Payload)
                                end,
                                Pr = xa_cmod_intern_big(Dec, maps:get("cmod", Mc, nil)),
                                Cm_1 = al_cdr(Pr),
                                al_cons(xa_be_wasm_load_cell(xa_obj_sym("xbig_", al_car(Pr), Cm_1), Acc), al_put(Mc, "cmod", Cm_1));
                                false -> case (Kind =:= "f64") of
                                    true -> Bits = xa_be_wasm_fbits(
                                        case is_float(Payload) of
                                            true -> al_str(Payload);
                                            false -> al_str(Payload)
                                        end
                                    ),
                                    case al_truthy(Boxed) of
                                        true -> xa_be_wasm_static_f64_box(Bits, Mc, Acc);
                                        false -> al_cons(xa_obj_wasm_i64_const(Bits, Acc), Mc)
                                    end;
                                    false -> case ((Kind =:= "u8-vec") orelse (Kind =:= "i32-vec") orelse (Kind =:= "i64-vec")) of
                                        true -> xa_be_wasm_tvec_const(Kind, Payload, Mc, Acc);
                                        false -> case ((Kind =:= "pair") orelse (Kind =:= "vec") orelse (Kind =:= "map")) of
                                            true -> Pr_1 = xa_be_a64_data_quote(Kind, Lbl, Payload, maps:get("cmod", Mc, nil)),
                                            Cm_2 = al_cdr(Pr_1),
                                            al_cons(xa_be_wasm_load_cell(xa_obj_sym("xq_", al_car(Pr_1), Cm_2), Acc), al_put(Mc, "cmod", Cm_2));
                                            false -> al_cons(xa_obj_wasm_i64_const(7, Acc), Mc)
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Convert a list of byte integers into a byte string.
xa_be_wasm_bytes_to_str(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false -> xa_be_wasm_bytes_to_str(al_cdr(Xs), al_cons(bytes_byte(al_car(Xs)), Acc))
    end.

%% Push operand `op` converted to valtype `want` (126/127/124/125/123); `boxed` selects val immediates
%% (fixnum ints, boxed floats) as for h.const. Returns (acc . mc).
xa_be_wasm_op(Op, Want, Boxed, Fx, Mc, Acc) ->
    Tag = xa_air_v_op_tag(Op),
    A1 = xa_air_v_op_arg1(Op),
    case (Tag =:= var) of
        true -> Tr = xa_be_wasm_tree_of(A1, Fx),
        case (not (Tr =:= nil orelse Tr =:= [])) of
            true -> xa_be_wasm_emit_tree(Tr, Want, Fx, Mc, Acc);
            false ->
                Kw = xa_be_wasm_kconst_of(A1, Fx),
                case (not (Kw =:= nil orelse Kw =:= [])) of
                    true -> al_cons(xa_be_wasm_conv(126, Want, xa_obj_wasm_i64_const(Kw, Acc)), Mc);
                    false ->
                        Srm = maps:get("slot-res", Fx, nil),
                        Sk = case (Srm =:= nil orelse Srm =:= []) of
                            true -> nil;
                            false -> maps:get(A1, Srm, nil)
                        end,
                        case (not (Sk =:= nil orelse Sk =:= [])) of
                            true ->
                                al_cons(xa_be_wasm_conv(
    126,
    Want,
    xa_obj_wasm_mem(41, 3, al_wrap((8 * Sk)), xa_obj_wasm_local_get(maps:get("tsb", Fx, nil), Acc))
), Mc);
                            false -> al_cons(xa_be_wasm_conv(xa_be_wasm_lvt(A1, Fx), Want, xa_obj_wasm_local_get(xa_be_wasm_loc(A1, Fx), Acc)), Mc)
                        end
                end
        end;
        false -> case (Tag =:= 'imm-i') of
            true -> case al_truthy(Boxed) of
                true -> R = xa_be_wasm_int_val(A1, Mc, Acc),
                al_cons(xa_be_wasm_conv(126, Want, al_car(R)), al_cdr(R));
                false -> case (Want =:= 127) of
                    true -> al_cons(xa_obj_wasm_i32_const(A1, Acc), Mc);
                    false -> case (Want =:= 124) of
                        true -> al_cons(xa_obj_wasm_f64_const_bits(xa_be_a64_f64_to_bits(al_f64(A1)), Acc), Mc);
                        false -> case (Want =:= 125) of
                            true -> al_cons(al_cons(182, xa_obj_wasm_f64_const_bits(xa_be_a64_f64_to_bits(al_f64(A1)), Acc)), Mc);
                            false -> al_cons(xa_obj_wasm_i64_const(A1, Acc), Mc)
                        end
                    end
                end
            end;
            false -> case (Tag =:= 'imm-f') of
                true -> Bits = xa_be_wasm_fbits(A1),
                case al_truthy(Boxed) of
                    true -> R_1 = xa_be_wasm_static_f64_box(Bits, Mc, Acc),
                    al_cons(xa_be_wasm_conv(126, Want, al_car(R_1)), al_cdr(R_1));
                    false -> case (Want =:= 124) of
                        true -> al_cons(xa_obj_wasm_f64_const_bits(Bits, Acc), Mc);
                        false -> case (Want =:= 125) of
                            true -> al_cons(al_cons(182, xa_obj_wasm_f64_const_bits(Bits, Acc)), Mc);
                            false -> case (Want =:= 127) of
                                true -> al_cons(xa_obj_wasm_i32_const(al_mod(Bits, 4294967296), Acc), Mc);
                                false -> al_cons(xa_obj_wasm_i64_const(Bits, Acc), Mc)
                            end
                        end
                    end
                end;
                false -> case (Tag =:= 'imm-nil') of
                    true -> al_cons(xa_be_wasm_conv(126, Want, xa_obj_wasm_i64_const(7, Acc)), Mc);
                    false -> case (Tag =:= 'imm-t') of
                        true -> al_cons(xa_be_wasm_conv(126, Want, xa_be_wasm_load_cell("rt_val_t", Acc)), Mc);
                        false -> case (Tag =:= 'imm-sym') of
                            true -> R_2 = xa_be_wasm_sym_const(al_str(A1), Mc, Acc),
                            al_cons(xa_be_wasm_conv(126, Want, al_car(R_2)), al_cdr(R_2));
                            false -> case (Tag =:= 'imm-str') of
                                true -> R_3 = xa_be_wasm_str_const(A1, Mc, Acc),
                                al_cons(xa_be_wasm_conv(126, Want, al_car(R_3)), al_cdr(R_3));
                                false -> case (Tag =:= 'imm-data') of
                                    true -> R_4 = xa_be_wasm_data_const(A1, Boxed, Fx, Mc, Acc),
                                    al_cons(xa_be_wasm_conv(126, Want, al_car(R_4)), al_cdr(R_4));
                                    false -> error(("xa-be-wasm: unsupported operand " ++ al_str(Op)))
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Push a list of operands converted to the given valtype list (raw immediates).
xa_be_wasm_ops(Ops, Wants, Fx, Mc, Acc) ->
    case (Ops =:= nil orelse Ops =:= []) of
        true -> al_cons(Acc, Mc);
        false -> case (Wants =:= nil orelse Wants =:= []) of
            true -> error(("xa-be-wasm: too many call arguments in " ++ al_str(maps:get("name", Fx, nil))));
            false -> R = xa_be_wasm_op(al_car(Ops), al_car(Wants), nil, Fx, Mc, Acc),
            xa_be_wasm_ops(al_cdr(Ops), al_cdr(Wants), Fx, al_cdr(R), al_car(R))
        end
    end.

%% Store the i64/f64/... value on the stack (valtype `from`) into SSA destination `name` (or its shadow slot when slot-resident).
xa_be_wasm_set(Name, From, Fx, Acc) ->
    Srm = maps:get("slot-res", Fx, nil),
    Sk = case (Srm =:= nil orelse Srm =:= []) of
        true -> nil;
        false -> maps:get(Name, Srm, nil)
    end,
    case (not (Sk =:= nil orelse Sk =:= [])) of
        true ->
            Ta = maps:get("ta", Fx, nil),
            _Th1 = xa_be_wasm_conv(From, 126, Acc),
            _Th2 = xa_obj_wasm_local_set(Ta, _Th1),
            _Th3 = xa_obj_wasm_local_get(maps:get("tsb", Fx, nil), _Th2),
            _Th4 = xa_obj_wasm_local_get(Ta, _Th3),
            xa_obj_wasm_mem(55, 3, al_wrap((8 * Sk)), _Th4);
        false ->
            xa_obj_wasm_local_set(
                xa_be_wasm_loc(Name, Fx),
                xa_be_wasm_conv(From, xa_be_wasm_lvt(Name, Fx), Acc)
            )
    end.

%% Sign-extend the i64 on the stack to the canonical form of a narrow integer type (no-op for 64-bit types).
xa_be_wasm_wrap(Ty, Acc) ->
    case (Ty =:= "i8") of
        true -> al_cons(194, Acc);
        false -> case (Ty =:= "i16") of
            true -> al_cons(195, Acc);
            false -> case (Ty =:= "i32") of
                true -> al_cons(196, Acc);
                false -> Acc
            end
        end
    end.

%% Byte mask for zero-extending a narrow source type (nil for 64-bit types).
xa_be_wasm_zmask(Ty) ->
    case (Ty =:= "i8") of
        true -> 255;
        false -> case (Ty =:= "i16") of
            true -> 65535;
            false -> case (Ty =:= "i32") of
                true -> 4294967295;
                false -> nil
            end
        end
    end.

%% Byte span of one load or store of AIR memory type ty (i8/b1 1, i16 2, i32/f32 4, vec 16, else 8).
xa_be_wasm_mem_width(Ty) ->
    case ((Ty =:= "i8") orelse (Ty =:= "b1")) of
        true -> 1;
        false -> case (Ty =:= "i16") of
            true -> 2;
            false -> case ((Ty =:= "i32") orelse (Ty =:= "f32")) of
                true -> 4;
                false -> case (Ty =:= "vec") of
                    true -> 16;
                    false -> 8
                end
            end
        end
    end.

%% Name of the outlined bounds-check helper for access width nb, or nil.
xa_be_wasm_chk_stub(Nb) ->
    case (Nb =:= 1) of
        true -> "__wasm_chk1";
        false -> case (Nb =:= 2) of
            true -> "__wasm_chk2";
            false -> case (Nb =:= 4) of
                true -> "__wasm_chk4";
                false -> case (Nb =:= 8) of
                    true -> "__wasm_chk8";
                    false -> case (Nb =:= 16) of
                        true -> "__wasm_chk16";
                        false -> nil
                    end
                end
            end
        end
    end.

%% Turn the i64 address on the stack into a bounds-checked i32 address for an access of nb bytes. Calls the low-index
%% outlined `__wasm_chkN` helper when present, falling back to inline checking for custom widths or unit fixtures.
xa_be_wasm_chk_addr(Nb, Fx, Mc, Acc) ->
    Snm = xa_be_wasm_chk_stub(Nb),
    Info = case (Snm =:= nil orelse Snm =:= []) of
        true -> nil;
        false -> xa_be_wasm_fn_info(Snm, Mc)
    end,
    case (not (Info =:= nil orelse Info =:= [])) of
        true -> xa_obj_wasm_call(al_nth(0, Info), Acc);
        false ->
            Ta = maps:get("ta", Fx, nil),
            Lim = xa_be_wasm_g_lim(Nb),
            _Th1 = Acc,
            _Th2 = xa_obj_wasm_local_tee(Ta, _Th1),
            _Th3 = xa_obj_wasm_i64_const(4096, _Th2),
            _Th4 = xa_obj_wasm_op(125, _Th3),
            _Th5 = xa_be_wasm_chk_limit(Nb, Lim, _Th4),
            _Th6 = xa_be_wasm_oob_br(_Th5),
            _Th7 = xa_obj_wasm_local_get(Ta, _Th6),
            xa_obj_wasm_op(167, _Th7)
    end.

%% Biased form of xa-be-wasm-chk-addr: the i64 on the stack is already addr - 4096, and the checked i32 it leaves
%% is that biased value, so the access adds 4096 back through its memarg offset (xa-be-wasm-moff).
xa_be_wasm_chk_addr_b(Nb, Fx, Mc, Acc) ->
    Ta = maps:get("ta", Fx, nil),
    _Th1 = Acc,
    _Th2 = xa_obj_wasm_local_tee(Ta, _Th1),
    _Th3 = xa_be_wasm_chk_limit(Nb, xa_be_wasm_g_lim(Nb), _Th2),
    _Th4 = xa_be_wasm_oob_br(_Th3),
    _Th5 = xa_obj_wasm_local_get(Ta, _Th4),
    xa_obj_wasm_op(167, _Th5).

%% Does a load or store with offset operand off use the biased address form? Only a nonzero immediate offset folds
%% the -4096 bias into its own constant for free; the access then carries memarg offset 4096.
xa_be_wasm_bias_p(Off) ->
    ((xa_air_v_op_tag(Off) =:= 'imm-i') andalso (not (xa_air_v_op_arg1(Off) == 0))).

%% Memarg offset of a load or store addressed by xa-be-wasm-addr-b / xa-be-wasm-addrx-b with offset operand off.
xa_be_wasm_moff(Off) ->
    case al_truthy(xa_be_wasm_bias_p(Off)) of
        true -> 4096;
        false -> 0
    end.

%% Compare addr - 4096 (on the stack) against the nb-byte access limit, from global lim when present.
xa_be_wasm_chk_limit(Nb, Lim, Acc) ->
    case (Lim =:= nil orelse Lim =:= []) of
        true -> xa_be_wasm_chk_span(Nb, xa_obj_wasm_global_get(xa_be_wasm_g_memlim(), Acc));
        false -> xa_obj_wasm_op(86, xa_obj_wasm_global_get(Lim, Acc))
    end.

%% Branch to the function's shared memory-fault trap block (rt_wasm_oob_trap) when the i32 on the stack is nonzero:
%% a `(tbr)` placeholder that xa-obj-wasm-pp-body turns into `br_if` once the body's nesting depth is known.
xa_be_wasm_oob_br(Acc) ->
    al_cons([tbr], Acc).

%% Finish the bounds compare of xa-be-wasm-chk-addr ($memlim4k is on the stack above addr - 4096): a one-byte access
%% traps on (addr - 4096) >=u $memlim4k, a wider one on (addr - 4096) >u ($memlim4k - nb).
xa_be_wasm_chk_span(Nb, Acc) ->
    case (Nb =< 1) of
        true -> xa_obj_wasm_op(90, Acc);
        false ->
            _Th1 = Acc,
            _Th2 = xa_obj_wasm_i64_const(Nb, _Th1),
            _Th3 = xa_obj_wasm_op(125, _Th2),
            xa_obj_wasm_op(86, _Th3)
    end.

%% Raise the memory-fault error unless [ta, ta + n) stays inside linear memory, given that xa-be-wasm-chk-addr has just
%% accepted ta and the i64 local n holds a count already known to be <= $memlim4k (so the sum cannot wrap).
xa_be_wasm_chk_range(N, Fx, Mc, Acc) ->
    _Th1 = Acc,
    _Th2 = xa_obj_wasm_local_get(maps:get("ta", Fx, nil), _Th1),
    _Th3 = xa_obj_wasm_i64_const(4096, _Th2),
    _Th4 = xa_obj_wasm_op(125, _Th3),
    _Th5 = xa_obj_wasm_local_get(N, _Th4),
    _Th6 = xa_obj_wasm_op(124, _Th5),
    _Th7 = xa_obj_wasm_global_get(xa_be_wasm_g_memlim(), _Th6),
    _Th8 = xa_obj_wasm_op(86, _Th7),
    xa_be_wasm_oob_br(_Th8).

%% Push the i32 address base + off (both operands, off typically immediate), checked for an nb-byte access.
xa_be_wasm_addr(Base, Off, Nb, Fx, Mc, Acc) ->
    R0 = xa_be_wasm_op(Base, 126, nil, Fx, Mc, Acc),
    R1 = case ((xa_air_v_op_tag(Off) =:= 'imm-i') andalso (xa_air_v_op_arg1(Off) == 0)) of
        true -> R0;
        false ->
            R = xa_be_wasm_op(Off, 126, nil, Fx, al_cdr(R0), al_car(R0)),
            al_cons(al_cons(124, al_car(R)), al_cdr(R))
    end,
    al_cons(xa_be_wasm_chk_addr(Nb, Fx, al_cdr(R1), al_car(R1)), al_cdr(R1)).

%% Fold 1..4096 into a SIMD memarg: a passing biased check proves base did not wrap and fits wasm32.
xa_be_wasm_vmem_addr(Base, Off, Fx, Mc, Acc) ->
    K = case (xa_air_v_op_tag(Off) =:= 'imm-i') of
        true -> xa_air_v_op_arg1(Off);
        false -> 0
    end,
    Info = xa_be_wasm_fn_info("__wasm_chk16_off", Mc),
    case ((not (Info =:= nil orelse Info =:= [])) andalso (1 =< K) andalso (K =< 4096)) of
        true ->
            R = xa_be_wasm_op(Base, 126, nil, Fx, Mc, Acc),
            [xa_obj_wasm_call(al_nth(0, Info), xa_obj_wasm_i64_const((4096 - K), al_car(R))), al_cdr(R), K];
        false ->
            R_1 = xa_be_wasm_addr(Base, Off, 16, Fx, Mc, Acc),
            [al_car(R_1), al_cdr(R_1), 0]
    end.

%% Load/store addressing: like xa-be-wasm-addr, but a nonzero immediate offset k is pushed as k - 4096 and checked
%% biased (xa-be-wasm-chk-addr-b), saving the separate bias subtraction; pair with memarg offset xa-be-wasm-moff.
xa_be_wasm_addr_b(Base, Off, Nb, Fx, Mc, Acc) ->
    case al_truthy(xa_be_wasm_bias_p(Off)) of
        true ->
            R0 = xa_be_wasm_op(Base, 126, nil, Fx, Mc, Acc),
            al_cons(xa_be_wasm_chk_addr_b(
    Nb,
    Fx,
    al_cdr(R0),
    al_cons(124, xa_obj_wasm_i64_const((xa_air_v_op_arg1(Off) - 4096), al_car(R0)))
), al_cdr(R0));
        false -> xa_be_wasm_addr(Base, Off, Nb, Fx, Mc, Acc)
    end.

%% Indexed form of xa-be-wasm-addr-b: base + idx*scale + off (a zero immediate offset adds nothing).
xa_be_wasm_addrx_b(Base, Idx, Scale, Off, Nb, Fx, Mc, Acc) ->
    R0 = xa_be_wasm_op(Base, 126, nil, Fx, Mc, Acc),
    R1 = xa_be_wasm_op(Idx, 126, nil, Fx, al_cdr(R0), al_car(R0)),
    R2 = xa_be_wasm_op(Scale, 126, nil, Fx, al_cdr(R1), al_car(R1)),
    A2 = [124 | al_cons(126, al_car(R2))],
    case al_truthy(xa_be_wasm_bias_p(Off)) of
        true -> al_cons(xa_be_wasm_chk_addr_b(
    Nb,
    Fx,
    al_cdr(R2),
    al_cons(124, xa_obj_wasm_i64_const((xa_air_v_op_arg1(Off) - 4096), A2))
), al_cdr(R2));
        false -> case (xa_air_v_op_tag(Off) =:= 'imm-i') of
            true -> al_cons(xa_be_wasm_chk_addr(Nb, Fx, al_cdr(R2), A2), al_cdr(R2));
            false -> R3 = xa_be_wasm_op(Off, 126, nil, Fx, al_cdr(R2), A2),
            al_cons(xa_be_wasm_chk_addr(Nb, Fx, al_cdr(R3), al_cons(124, al_car(R3))), al_cdr(R3))
        end
    end.

%% Push the i32 address base + idx*scale + off, checked for an nb-byte access (skips `* 1` and `+ 0`).
xa_be_wasm_addrx(Base, Idx, Scale, Off, Nb, Fx, Mc, Acc) ->
    R0 = xa_be_wasm_op(Base, 126, nil, Fx, Mc, Acc),
    R1 = xa_be_wasm_op(Idx, 126, nil, Fx, al_cdr(R0), al_car(R0)),
    Sk = case (xa_air_v_op_tag(Scale) =:= 'imm-i') of
        true -> xa_air_v_op_arg1(Scale);
        false -> 0
    end,
    R2 = case (Sk == 1) of
        true -> R1;
        false -> case (Sk == 2) of
            true -> al_cons(al_cons(134, xa_obj_wasm_i64_const(1, al_car(R1))), al_cdr(R1));
            false -> case (Sk == 4) of
                true -> al_cons(al_cons(134, xa_obj_wasm_i64_const(2, al_car(R1))), al_cdr(R1));
                false -> case (Sk == 8) of
                    true -> al_cons(al_cons(134, xa_obj_wasm_i64_const(3, al_car(R1))), al_cdr(R1));
                    false -> Rs = xa_be_wasm_op(Scale, 126, nil, Fx, al_cdr(R1), al_car(R1)),
                    al_cons(al_cons(126, al_car(Rs)), al_cdr(Rs))
                end
            end
        end
    end,
    A2 = al_cons(124, al_car(R2)),
    R3 = case ((xa_air_v_op_tag(Off) =:= 'imm-i') andalso (xa_air_v_op_arg1(Off) == 0)) of
        true -> al_cons(A2, al_cdr(R2));
        false ->
            Ro = xa_be_wasm_op(Off, 126, nil, Fx, al_cdr(R2), A2),
            al_cons(al_cons(124, al_car(Ro)), al_cdr(Ro))
    end,
    al_cons(xa_be_wasm_chk_addr(Nb, Fx, al_cdr(R3), al_car(R3)), al_cdr(R3)).

%% Emit a typed load from the i32 address on the stack, leaving the value in its natural valtype.
xa_be_wasm_load_ty(Ty, Acc) ->
    xa_be_wasm_load_ty_o(Ty, 0, Acc).

%% xa-be-wasm-load-ty with static memarg offset mo.
xa_be_wasm_load_ty_o(Ty, Mo, Acc) ->
    case (Ty =:= "f64") of
        true -> xa_obj_wasm_mem(43, 3, Mo, Acc);
        false -> case (Ty =:= "f32") of
            true -> xa_obj_wasm_mem(42, 2, Mo, Acc);
            false -> case (Ty =:= "i32") of
                true -> xa_obj_wasm_mem(52, 2, Mo, Acc);
                false -> case (Ty =:= "i16") of
                    true -> xa_obj_wasm_mem(50, 1, Mo, Acc);
                    false -> case (Ty =:= "i8") of
                        true -> xa_obj_wasm_mem(48, 0, Mo, Acc);
                        false -> case (Ty =:= "b1") of
                            true -> _Th1 = Acc,
                            _Th2 = xa_obj_wasm_mem(45, 0, Mo, _Th1),
                            _Th3 = xa_obj_wasm_i32_const(0, _Th2),
                            xa_obj_wasm_op(71, _Th3);
                            false -> case (Ty =:= "vec") of
                                true -> xa_obj_wasm_uleb(Mo, xa_obj_wasm_uleb(4, xa_obj_wasm_uleb(0, al_cons(253, Acc))));
                                false -> xa_obj_wasm_mem(41, 3, Mo, Acc)
                            end
                        end
                    end
                end
            end
        end
    end.

%% Emit a typed store of (i32 address, value) on the stack.
xa_be_wasm_store_ty(Ty, Acc) ->
    xa_be_wasm_store_ty_o(Ty, 0, Acc).

%% xa-be-wasm-store-ty with static memarg offset mo.
xa_be_wasm_store_ty_o(Ty, Mo, Acc) ->
    case (Ty =:= "f64") of
        true -> xa_obj_wasm_mem(57, 3, Mo, Acc);
        false -> case (Ty =:= "f32") of
            true -> xa_obj_wasm_mem(56, 2, Mo, Acc);
            false -> case (Ty =:= "i32") of
                true -> xa_obj_wasm_mem(62, 2, Mo, Acc);
                false -> case (Ty =:= "i16") of
                    true -> xa_obj_wasm_mem(61, 1, Mo, Acc);
                    false -> case (Ty =:= "i8") of
                        true -> xa_obj_wasm_mem(60, 0, Mo, Acc);
                        false -> case (Ty =:= "b1") of
                            true -> xa_obj_wasm_mem(58, 0, Mo, Acc);
                            false -> case (Ty =:= "vec") of
                                true -> xa_obj_wasm_uleb(Mo, xa_obj_wasm_uleb(4, xa_obj_wasm_uleb(11, al_cons(253, Acc))));
                                false -> xa_obj_wasm_mem(55, 3, Mo, Acc)
                            end
                        end
                    end
                end
            end
        end
    end.

%% Valtype produced by xa-be-wasm-load-ty for an AIR memory type.
xa_be_wasm_mem_vt(Ty) ->
    case (Ty =:= "f64") of
        true -> 124;
        false -> case (Ty =:= "f32") of
            true -> 125;
            false -> case (Ty =:= "b1") of
                true -> 127;
                false -> case (Ty =:= "vec") of
                    true -> 123;
                    false -> 126
                end
            end
        end
    end.

%% Extract the AIR type name of an (imm-type T) first operand, or nil.
xa_be_wasm_imm_type(Args) ->
    case ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-type')) of
        true -> xa_be_wasm_tyname(xa_air_v_op_arg1(al_car(Args)));
        false -> nil
    end.

%% Look up a callable function's record (idx param-air-types ret-air-types var-results-p) by AIR name.
xa_be_wasm_fn_info(Name, Mc) ->
    maps:get(Name, maps:get("fns", Mc, nil), nil).

%% Allocate (or reuse) the table slot of the closure thunk for function `name`, returning (slot . mc).
xa_be_wasm_thunk_slot(Name, Mc) ->
    Hit = maps:get(Name, maps:get("thunks", Mc, nil), nil),
    case (not (Hit =:= nil orelse Hit =:= [])) of
        true -> al_cons(Hit, Mc);
        false -> case al_null(xa_be_wasm_fn_info(Name, Mc)) of
            true -> error(("xa-be-wasm: address of unknown function " ++ al_str(Name)));
            false -> K = al_wrap((maps:get("nthunk", Mc, nil) + 1)),
            al_cons(K, begin
    _Th1 = Mc,
    _Th2 = xa_be_wasm_mput("nthunk", K, _Th1),
    _Th3 = xa_be_wasm_mput("thunks", al_put(maps:get("thunks", Mc, nil), Name, K), _Th2),
    xa_be_wasm_mput("thunk-ord", al_cons(Name, maps:get("thunk-ord", Mc, nil)), _Th3)
end)
        end
    end.

%% Resolve a code label (xfn_N / runtime routine label) to its AIR function name, or nil for data labels.
xa_be_wasm_code_lbl_name(Lbl, Mc) ->
    Nm = maps:get(Lbl, maps:get("lbl2name", Mc, nil), nil),
    case (not (Nm =:= nil orelse Nm =:= [])) of
        true -> Nm;
        false -> case (not al_null(xa_be_wasm_fn_info(Lbl, Mc))) of
            true -> Lbl;
            false -> nil
        end
    end.

%% Spill the given val names to their shadow slots (skipping slot-resident vals, already written on definition).
xa_be_wasm_spill(Names, Fx, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Acc;
        false ->
            Nm = al_car(Names),
            Srm = maps:get("slot-res", Fx, nil),
            case ((not (Srm =:= nil orelse Srm =:= [])) andalso (not al_null(maps:get(Nm, Srm, nil)))) of
                true -> xa_be_wasm_spill(al_cdr(Names), Fx, Acc);
                false ->
                    K = maps:get(Nm, maps:get("slots", Fx, nil), nil),
                    xa_be_wasm_spill(
                        al_cdr(Names),
                        Fx,
                        begin
                            _Th1 = Acc,
                            _Th2 = xa_obj_wasm_local_get(maps:get("tsb", Fx, nil), _Th1),
                            _Th3 = xa_obj_wasm_local_get(xa_be_wasm_loc(Nm, Fx), _Th2),
                            xa_obj_wasm_mem(55, 3, al_wrap((8 * K)), _Th3)
                        end
                    )
            end
    end.

%% Reload the given val names from their shadow slots (skipping slot-resident vals, always read directly from their slot).
xa_be_wasm_reload(Names, Fx, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Acc;
        false ->
            Nm = al_car(Names),
            Srm = maps:get("slot-res", Fx, nil),
            case ((not (Srm =:= nil orelse Srm =:= [])) andalso (not al_null(maps:get(Nm, Srm, nil)))) of
                true -> xa_be_wasm_reload(al_cdr(Names), Fx, Acc);
                false ->
                    K = maps:get(Nm, maps:get("slots", Fx, nil), nil),
                    xa_be_wasm_reload(
                        al_cdr(Names),
                        Fx,
                        begin
                            _Th1 = Acc,
                            _Th2 = xa_obj_wasm_local_get(maps:get("tsb", Fx, nil), _Th1),
                            _Th3 = xa_obj_wasm_mem(41, 3, al_wrap((8 * K)), _Th2),
                            xa_obj_wasm_local_set(xa_be_wasm_loc(Nm, Fx), _Th3)
                        end
                    )
            end
    end.

%% True when at least one name in `names` is NOT slot-resident (needs local spill/reload around a safepoint).
xa_be_wasm_any_local_val_p(Names, Fx) ->
    Srm = maps:get("slot-res", Fx, nil),
    xa_be_wasm_any_local_val_loop(Names, Srm).

%% Tail-recursive check of xa-be-wasm-any-local-val-p.
xa_be_wasm_any_local_val_loop(Names, Srm) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> nil;
        false -> case ((Srm =:= nil orelse Srm =:= []) orelse al_null(maps:get(al_car(Names), Srm, nil))) of
            true -> true;
            false -> xa_be_wasm_any_local_val_loop(al_cdr(Names), Srm)
        end
    end.

%% Val names live across the safepoint at (bi, ii).
xa_be_wasm_across(Bi, Ii, Fx) ->
    maps:get(al_wrap((al_wrap((Bi * 100000)) + Ii)), maps:get("across", Fx, nil), nil).

%% The names of xs to spill at safepoint (bi, ii): those whose slot does not already hold their current local value
%% on every path there (xa-be-wasm-ssync-skip), in order.
xa_be_wasm_unsynced(Bi, Ii, Xs, Fx) ->
    Sk = maps:get(al_wrap((al_wrap((Bi * 100000)) + Ii)), maps:get("ssync", Fx, nil), nil),
    case (Sk =:= nil orelse Sk =:= []) of
        true -> Xs;
        false -> xa_be_wasm_ssync_drop(Xs, Sk, nil)
    end.

%% Names of xs that set map sk does not hold, in order.
xa_be_wasm_ssync_drop(Xs, Sk, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false -> case al_null(maps:get(al_car(Xs), Sk, nil)) of
            true -> xa_be_wasm_ssync_drop(al_cdr(Xs), Sk, al_cons(al_car(Xs), Acc));
            false -> xa_be_wasm_ssync_drop(al_cdr(Xs), Sk, Acc)
        end
    end.

%% Store each operand (as an i64 word) into consecutive stage slots starting at frame slot K.
xa_be_wasm_stage(Args, J, Fx, Mc, Acc) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> al_cons(Acc, Mc);
        false ->
            A0 = xa_obj_wasm_local_get(maps:get("tsb", Fx, nil), Acc),
            R = xa_be_wasm_op(al_car(Args), 126, nil, Fx, Mc, A0),
            A1 = xa_obj_wasm_mem(55, 3, al_wrap((8 * al_wrap((maps:get("K", Fx, nil) + J)))), al_car(R)),
            xa_be_wasm_stage(al_cdr(Args), al_wrap((J + 1)), Fx, al_cdr(R), A1)
    end.

%% Push the i32 argv pointer of the stage area.
xa_be_wasm_argv32(Fx, Acc) ->
    _Th1 = Acc,
    _Th2 = xa_obj_wasm_local_get(maps:get("tsb", Fx, nil), _Th1),
    _Th3 = xa_obj_wasm_i32_const(al_wrap((8 * maps:get("K", Fx, nil))), _Th2),
    xa_obj_wasm_op(106, _Th3).

%% Clear expired stage roots after their consumer returns, without disturbing the primary result.
xa_be_wasm_clear_stage(N, Fx, Acc) ->
    case (N =< 0) of
        true -> Acc;
        false ->
            _Th1 = Acc,
            _Th2 = xa_be_wasm_argv32(Fx, _Th1),
            _Th3 = xa_obj_wasm_i32_const(0, _Th2),
            _Th4 = xa_obj_wasm_i32_const(al_wrap((N * 8)), _Th3),
            xa_obj_wasm_memory_fill(_Th4)
    end.

%% Store received results: primary (valtype pvt, or none) into dst 0, extras from $mv globals.
xa_be_wasm_recv(Dsts, Pvt, FixedN, Fx, Acc) ->
    case (Dsts =:= nil orelse Dsts =:= []) of
        true ->
            case (Pvt =:= nil orelse Pvt =:= []) of
                true -> Acc;
                false -> xa_obj_wasm_drop(Acc)
            end;
        false ->
            A0 = case (Pvt =:= nil orelse Pvt =:= []) of
                true -> xa_be_wasm_set(xa_air_v_dst_name(al_car(Dsts)), 126, Fx, xa_obj_wasm_i64_const(7, Acc));
                false -> xa_be_wasm_set(xa_air_v_dst_name(al_car(Dsts)), Pvt, Fx, Acc)
            end,
            xa_be_wasm_recv_extra(al_cdr(Dsts), 1, FixedN, Fx, A0)
    end.

%% Receive extra results k.. from $mv_k (guarded by $mvn unless the callee has a fixed result count > k).
xa_be_wasm_recv_extra(Dsts, K, FixedN, Fx, Acc) ->
    case ((Dsts =:= nil orelse Dsts =:= []) orelse (K > 7)) of
        true -> Acc;
        false ->
            Nm = xa_air_v_dst_name(al_car(Dsts)),
            A1 = case ((not (FixedN =:= nil orelse FixedN =:= [])) andalso (FixedN > K)) of
                true -> xa_obj_wasm_global_get(xa_be_wasm_g_mv(K), Acc);
                false ->
                    _Th1 = Acc,
                    _Th2 = xa_obj_wasm_global_get(xa_be_wasm_g_mvn(), _Th1),
                    _Th3 = xa_obj_wasm_i32_const(K, _Th2),
                    _Th4 = xa_obj_wasm_op(74, _Th3),
                    _Th5 = xa_obj_wasm_if(126, _Th4),
                    _Th6 = xa_obj_wasm_global_get(xa_be_wasm_g_mv(K), _Th5),
                    _Th7 = xa_obj_wasm_else(_Th6),
                    _Th8 = xa_obj_wasm_i64_const(7, _Th7),
                    xa_obj_wasm_end(_Th8)
            end,
            xa_be_wasm_recv_extra(al_cdr(Dsts), al_wrap((K + 1)), FixedN, Fx, xa_be_wasm_set(Nm, 126, Fx, A1))
    end.

%% Require explicit, fixed-arity returns; tail forwarding still uses the legacy result ABI.
xa_be_wasm_native_rets_p(Blks, I, N) ->
    case (I >= xa_air_v_nblks(Blks)) of
        true -> true;
        false ->
            Tm = xa_air_blk_term(xa_air_v_blk_at(Blks, I)),
            Op = al_str(xa_air_term_op(Tm)),
            case al_truthy(case (Op =:= "ret") of
                true -> (N =:= xa_list_len(xa_air_term_args(Tm)));
                false -> ((Op =:= "br") orelse
                    (Op =:= "jump") orelse
                    (Op =:= "switch") orelse
                    (Op =:= "trap") orelse
                    (Op =:= "unreachable"))
            end) of
                true ->
                    xa_be_wasm_native_rets_p(Blks, al_wrap((I + 1)), N);
                false -> nil
            end
    end.

%% Plan stack pops in reverse order; also collect destinations that need nil padding.
xa_be_wasm_native_pops(Vts, Ds, Acc) ->
    case (Vts =:= nil orelse Vts =:= []) of
        true -> al_cons(Acc, Ds);
        false ->
            xa_be_wasm_native_pops(
                al_cdr(Vts),
                case (Ds =:= nil orelse Ds =:= []) of
                    true -> nil;
                    false -> al_cdr(Ds)
                end,
                al_cons([
                    al_car(Vts),
                    case (Ds =:= nil orelse Ds =:= []) of
                        true -> nil;
                        false -> xa_air_v_dst_name(al_car(Ds))
                    end
                ], Acc)
            )
    end.

%% Consume native results before any safepoint, rooting tagged results exactly as for single-result calls.
xa_be_wasm_native_recv(Pops, Fx, Acc) ->
    case (Pops =:= nil orelse Pops =:= []) of
        true -> Acc;
        false ->
            P = al_car(Pops),
            xa_be_wasm_native_recv(
                al_cdr(Pops),
                Fx,
                case al_null(al_nth(1, P)) of
                    true -> xa_obj_wasm_drop(Acc);
                    false -> xa_be_wasm_set(al_nth(1, P), al_car(P), Fx, Acc)
                end
            )
    end.

%% Pad missing fixed results without reading or mutating the legacy multiple-value state.
xa_be_wasm_native_pad(Ds, K, Fx, Acc) ->
    case ((Ds =:= nil orelse Ds =:= []) orelse (K > 7)) of
        true -> Acc;
        false ->
            xa_be_wasm_native_pad(
                al_cdr(Ds),
                al_wrap((K + 1)),
                Fx,
                xa_be_wasm_set(xa_air_v_dst_name(al_car(Ds)), 126, Fx, xa_obj_wasm_i64_const(7, Acc))
            )
    end.

%% Stash typed extra results into the legacy globals, leaving the primary result on the stack.
xa_be_wasm_native_to_mv(Vts, K, Acc) ->
    case (K =< 0) of
        true -> Acc;
        false ->
            xa_be_wasm_native_to_mv(
                al_cdr(Vts),
                al_wrap((K - 1)),
                xa_obj_wasm_global_set(xa_be_wasm_g_mv(K), xa_be_wasm_conv(al_car(Vts), 126, Acc))
            )
    end.

%% Bridge native results at legacy tail calls, closure thunks, and generated entry points.
xa_be_wasm_call_legacy(Info, Acc) ->
    case (not al_truthy(al_nth(4, Info))) of
        true -> Acc;
        false ->
            Vts = xa_be_wasm_info_rvts(Info),
            N = xa_list_len(Vts),
            _Th1 = Acc,
            _Th2 = xa_be_wasm_native_to_mv(lists:reverse(Vts), al_wrap((N - 1)), _Th1),
            _Th3 = xa_obj_wasm_i32_const(N, _Th2),
            xa_obj_wasm_global_set(xa_be_wasm_g_mvn(), _Th3)
    end.

%% Actual Wasm result vector of a callable, including all fixed native results when enabled.
xa_be_wasm_info_rvts(Info) ->
    case al_truthy(al_nth(4, Info)) of
        true -> xa_be_wasm_tys_to_vts(al_nth(2, Info), nil);
        false -> xa_be_wasm_res_vts(al_nth(2, Info))
    end.

%% Wasm param valtypes of a callable record.
xa_be_wasm_info_pvts(Info) ->
    xa_be_wasm_tys_to_vts(al_nth(1, Info), nil).

%% Map a list of AIR types to valtypes.
xa_be_wasm_tys_to_vts(Tys, Acc) ->
    case (Tys =:= nil orelse Tys =:= []) of
        true -> lists:reverse(Acc);
        false -> xa_be_wasm_tys_to_vts(al_cdr(Tys), al_cons(xa_be_wasm_vt(al_car(Tys)), Acc))
    end.

%% Wasm primary result valtype of a callable record (nil when void).
xa_be_wasm_info_rvt(Info) ->
    Rs = al_nth(2, Info),
    case (Rs =:= nil orelse Rs =:= []) of
        true -> nil;
        false -> xa_be_wasm_vt(al_car(Rs))
    end.

%% Fixed result count of a callable record (nil when var-results).
xa_be_wasm_info_nres(Info) ->
    case al_truthy(al_nth(3, Info)) of
        true -> nil;
        false -> xa_list_len(al_nth(2, Info))
    end.

%% Is runtime routine `nm` called with the variadic (argc, argv) ABI?
xa_be_wasm_variadic_p(Nm, Mc) ->
    Info = xa_be_wasm_fn_info(Nm, Mc),
    case (not (Info =:= nil orelse Info =:= [])) of
        true ->
            case al_truthy(xa_be_a64_rt_variadic_p(Nm)) of
                true ->
                    (xa_list_len(al_nth(1, Info)) =:= 2);
                false -> nil
            end;
        false -> nil
    end.

%% Emit a non-tail call to callable `nm` with operands `cargs` (variadic runtime ABI staged in frame slots).
%% Leaves the primary result on the stack; returns (acc mc pvt info).
xa_be_wasm_emit_call_core(Nm, Cargs, Fx, Mc, Acc) ->
    Info = xa_be_wasm_fn_info(Nm, Mc),
    case (Info =:= nil orelse Info =:= []) of
        true -> error(("unsupported on wasm32: call to unknown function " ++ al_str(Nm)));
        false -> case al_truthy(xa_be_wasm_variadic_p(Nm, Mc)) of
            true -> R = xa_be_wasm_stage(Cargs, 0, Fx, Mc, Acc),
            A1 = begin
                _Th1 = al_car(R),
                _Th2 = xa_obj_wasm_i64_const(xa_list_len(Cargs), _Th1),
                _Th3 = xa_be_wasm_argv32(Fx, _Th2),
                _Th4 = xa_obj_wasm_op(173, _Th3),
                xa_obj_wasm_call(al_nth(0, Info), _Th4)
            end,
            [xa_be_wasm_clear_stage(xa_list_len(Cargs), Fx, A1), al_cdr(R), xa_be_wasm_info_rvt(Info), Info];
            false -> Pv = xa_be_wasm_info_pvts(Info),
            _ = case (not (xa_list_len(Pv) =:= xa_list_len(Cargs))) of
                true -> error(("xa-be-wasm: arity mismatch calling " ++ (al_str(Nm) ++ (" from " ++ al_str(maps:get("name", Fx, nil))))));
                false -> true
            end,
            R_1 = xa_be_wasm_ops(Cargs, Pv, Fx, Mc, Acc),
            [xa_obj_wasm_call(al_nth(0, Info), al_car(R_1)), al_cdr(R_1), xa_be_wasm_info_rvt(Info), Info]
        end
    end.

%% Lower call / call.u / call.rt: inline hot writable/nursery probes when eligible, else spill, call, receive, reload.
xa_be_wasm_emit_call(Ins, Bi, Ii, Fx, Mc, Acc) ->
    Inl = xa_be_wasm_emit_call_inline(Ins, Bi, Fx, Mc, Acc),
    case (not (Inl =:= nil orelse Inl =:= [])) of
        true -> Inl;
        false ->
            Args = xa_air_inst_args(Ins),
            Nm = xa_air_v_callee_name(Args),
            Sp = xa_be_wasm_safepoint_p(Ins, maps:get("nogc", Mc, nil)),
            Xs = case al_truthy(Sp) of
                true -> xa_be_wasm_across(Bi, Ii, Fx);
                false -> nil
            end,
            A0 = xa_be_wasm_spill(xa_be_wasm_unsynced(Bi, Ii, Xs, Fx), Fx, Acc),
            Cr = xa_be_wasm_emit_call_core(Nm, al_cdr(Args), Fx, Mc, A0),
            Info = al_nth(3, Cr),
            Ds = xa_air_inst_dsts(Ins),
            A1 = case al_truthy(al_nth(4, Info)) of
                true ->
                    P = xa_be_wasm_native_pops(xa_be_wasm_info_rvts(Info), Ds, nil),
                    xa_be_wasm_native_pad(
                        al_cdr(P),
                        xa_be_wasm_info_nres(Info),
                        Fx,
                        xa_be_wasm_native_recv(al_car(P), Fx, al_nth(0, Cr))
                    );
                false -> xa_be_wasm_recv(Ds, al_nth(2, Cr), xa_be_wasm_info_nres(Info), Fx, al_nth(0, Cr))
            end,
            al_cons(xa_be_wasm_reload(Xs, Fx, A1), al_nth(1, Cr))
    end.

%% Push the closure-call operands (env, argv, argc, table index) for closure operand `clo` with staged args.
xa_be_wasm_clo_callee(Clo, Argc, TailP, Fx, Mc, Acc) ->
    R = xa_be_wasm_op(Clo, 126, nil, Fx, Mc, Acc),
    Ta = maps:get("ta", Fx, nil),
    A1 = xa_be_wasm_asm(
        al_car(R),
        ltee(Ta),
        i64(7),
        op(131),
        i64(4),
        op(82),
        nil,
        call(al_nth(0, xa_be_wasm_fn_info("rt_err_notfn", Mc))),
        unreach(),
        end_(),
        lget(Ta),
        xa_be_wasm_clo_argv(TailP, Fx),
        i32(Argc),
        xa_be_wasm_load_clo_index(Ta, Fx, Mc)
    ),
    al_cons(A1, al_cdr(R)).

%% Tail calls use a dedicated handoff buffer; ordinary calls retain their counted shadow frame.
xa_be_wasm_clo_argv(TailP, Fx, Acc) ->
    case al_truthy(TailP) of
        true -> xa_be_wasm_addr32("rt_wasm_tail_argv", 0, Acc);
        false -> xa_be_wasm_argv32(Fx, Acc)
    end.

%% Lower call.clo / h.mv.call through the uniform closure signature.
xa_be_wasm_emit_call_clo(Ins, Bi, Ii, Fx, Mc, Acc) ->
    Args = xa_air_inst_args(Ins),
    Cargs = al_cdr(Args),
    Xs = xa_be_wasm_across(Bi, Ii, Fx),
    A0 = xa_be_wasm_spill(xa_be_wasm_unsynced(Bi, Ii, Xs, Fx), Fx, Acc),
    R1 = xa_be_wasm_stage(Cargs, 0, Fx, Mc, A0),
    R2 = xa_be_wasm_clo_callee(al_car(Args), xa_list_len(Cargs), nil, Fx, al_cdr(R1), al_car(R1)),
    A3 = xa_obj_wasm_call_indirect(xa_be_wasm_clo_type(), al_car(R2)),
    A4 = xa_be_wasm_recv(
        xa_air_inst_dsts(Ins),
        126,
        nil,
        Fx,
        xa_be_wasm_clear_stage(xa_list_len(Cargs), Fx, A3)
    ),
    al_cons(xa_be_wasm_reload(Xs, Fx, A4), al_cdr(R2)).

%% Lower l.alloc: outlined bump fast path via `__wasm_alloc_hdr` (empty live-set) or `__wasm_try_alloc`, storing hdr.
xa_be_wasm_emit_alloc(Ins, Bi, Ii, Fx, Mc, Acc) ->
    Args = xa_air_inst_args(Ins),
    OpN = al_nth(0, Args),
    OpH = al_nth(1, Args),
    Xs = xa_be_wasm_across(Bi, Ii, Fx),
    Ta = maps:get("ta", Fx, nil),
    Tb = maps:get("tb", Fx, nil),
    ImmP = xa_be_wasm_alloc_imm_p(OpN),
    TryInfo = xa_be_wasm_fn_info("__wasm_try_alloc", Mc),
    HdrInfo = xa_be_wasm_fn_info("__wasm_alloc_hdr", Mc),
    SlowIdx = al_nth(0, xa_be_wasm_fn_info("rt_alloc_slow", Mc)),
    case (al_truthy(ImmP) andalso
        (xa_air_v_op_tag(OpH) =:= 'imm-i') andalso
        (not al_truthy(xa_be_wasm_any_local_val_p(Xs, Fx))) andalso
        (not (HdrInfo =:= nil orelse HdrInfo =:= []))) of
        true ->
            Sz = xa_be_wasm_align(xa_air_v_op_arg1(OpN), 8),
            R1 = xa_be_wasm_op(OpH, 126, nil, Fx, Mc, xa_obj_wasm_i64_const(Sz, Acc)),
            al_cons(xa_be_wasm_set(
    xa_air_v_dst_name(al_car(xa_air_inst_dsts(Ins))),
    126,
    Fx,
    xa_obj_wasm_call(al_nth(0, HdrInfo), al_car(R1))
), al_cdr(R1));
        false ->
            R0 = case al_truthy(ImmP) of
                true ->
                    Sz_1 = xa_be_wasm_align(xa_air_v_op_arg1(OpN), 8),
                    case (not (TryInfo =:= nil orelse TryInfo =:= [])) of
                        true ->
                            al_cons(xa_be_wasm_asm(
    Acc,
    i64(Sz_1),
    call(al_nth(0, TryInfo)),
    ltee(Tb),
    op(80),
    nil,
    xa_be_wasm_spill(xa_be_wasm_unsynced(Bi, Ii, Xs, Fx), Fx),
    i64(Sz_1),
    call(SlowIdx),
    lset(Tb),
    xa_be_wasm_reload(Xs, Fx),
    end_(),
    lget(Tb)
), Mc);
                        false ->
                            al_cons(xa_be_wasm_asm(
    Acc,
    gget(xa_be_wasm_g_hp()),
    i64(Sz_1),
    op(124),
    ltee(Ta),
    gget(xa_be_wasm_g_hl()),
    op(88),
    gget(xa_be_wasm_g_gc_stress()),
    op(69),
    op(113),
    nil,
    gget(xa_be_wasm_g_hp()),
    lget(Ta),
    gset(xa_be_wasm_g_hp()),
    else_(),
    xa_be_wasm_spill(xa_be_wasm_unsynced(Bi, Ii, Xs, Fx), Fx),
    i64(Sz_1),
    call(SlowIdx),
    xa_be_wasm_reload(Xs, Fx),
    end_()
), Mc)
                    end;
                false ->
                    A1 = xa_be_wasm_spill(xa_be_wasm_unsynced(Bi, Ii, Xs, Fx), Fx, Acc),
                    R = xa_be_wasm_op(OpN, 126, nil, Fx, Mc, A1),
                    al_cons(xa_be_wasm_reload(
    Xs,
    Fx,
    xa_obj_wasm_call(al_nth(0, xa_be_wasm_fn_info("rt_alloc", Mc)), al_car(R))
), al_cdr(R))
            end,
            A2 = xa_be_wasm_asm(al_car(R0), ltee(Tb), op(167)),
            R3 = xa_be_wasm_op(OpH, 126, nil, Fx, al_cdr(R0), A2),
            A4 = xa_be_wasm_asm(al_car(R3), mem(55, 3, 0), lget(Tb)),
            al_cons(xa_be_wasm_set(xa_air_v_dst_name(al_car(xa_air_inst_dsts(Ins))), 126, Fx, A4), al_cdr(R3))
    end.

%% Lower l.alloc.fill N HDR v: allocate through rt_alloc, store the header, then fill and barrier via rt_wasm_alloc_fill.
xa_be_wasm_emit_alloc_fill(Ins, Bi, Ii, Fx, Mc, Acc) ->
    Args = xa_air_inst_args(Ins),
    OpN = al_nth(0, Args),
    OpH = al_nth(1, Args),
    OpV = al_nth(2, Args),
    Xs = xa_be_wasm_across(Bi, Ii, Fx),
    Tb = maps:get("tb", Fx, nil),
    Vfill = case (xa_air_v_op_tag(OpV) =:= var) of
        true ->
            xa_be_wasm_val_p(xa_air_v_op_arg1(OpV), maps:get("lvtbl", Fx, nil));
        false -> nil
    end,
    Wbs = case ((xa_air_v_op_tag(OpH) =:= 'imm-i') andalso (al_mod(xa_air_v_op_arg1(OpH), 256) == 104)) of
        true -> 16;
        false -> 8
    end,
    A1 = xa_be_wasm_spill(xa_be_wasm_unsynced(Bi, Ii, Xs, Fx), Fx, Acc),
    R1 = xa_be_wasm_op(OpN, 126, nil, Fx, Mc, A1),
    A2 = begin
        _Th1 = al_car(R1),
        _Th2 = xa_obj_wasm_call(al_nth(0, xa_be_wasm_fn_info("rt_alloc", Mc)), _Th1),
        _Th3 = xa_be_wasm_reload(Xs, Fx, _Th2),
        _Th4 = xa_obj_wasm_local_tee(Tb, _Th3),
        xa_obj_wasm_op(167, _Th4)
    end,
    R2 = xa_be_wasm_op(OpH, 126, nil, Fx, al_cdr(R1), A2),
    A3 = xa_obj_wasm_local_get(Tb, xa_obj_wasm_mem(55, 3, 0, al_car(R2))),
    R3 = xa_be_wasm_op(OpN, 126, nil, Fx, al_cdr(R2), A3),
    R4 = xa_be_wasm_op(OpV, 126, Vfill, Fx, al_cdr(R3), al_car(R3)),
    A5 = begin
        _Th1_1 = al_car(R4),
        _Th2_1 = xa_obj_wasm_i64_const(Wbs, _Th1_1),
        _Th3_1 = xa_obj_wasm_i64_const(
            case al_truthy(Vfill) of
                true -> 1;
                false -> 0
            end,
            _Th2_1
        ),
        _Th4_1 = xa_obj_wasm_call(al_nth(0, xa_be_wasm_fn_info("rt_wasm_alloc_fill", al_cdr(R4))), _Th3_1),
        xa_obj_wasm_local_get(Tb, _Th4_1)
    end,
    al_cons(xa_be_wasm_set(xa_air_v_dst_name(al_car(xa_air_inst_dsts(Ins))), 126, Fx, A5), al_cdr(R4)).

%% Lower h.clo.new: static closure for capture-free functions, else rt_alloc_clo + capture stores with barriers.
xa_be_wasm_emit_clo_new(Ins, Bi, Ii, Fx, Mc, Acc) ->
    Args = xa_air_inst_args(Ins),
    Fname = xa_air_v_callee_name(Args),
    Envs = al_cdr(Args),
    Dname = xa_air_v_dst_name(al_car(xa_air_inst_dsts(Ins))),
    case (Envs =:= nil orelse Envs =:= []) of
        true ->
            Clbl = xa_be_a64_clo_lbl(Fname, maps:get("flm", Fx, nil)),
            case (Clbl =:= nil orelse Clbl =:= []) of
                true -> error(("unsupported on wasm32: unknown builtin closure " ++ al_str(Fname)));
                false -> al_cons(xa_be_wasm_set(Dname, 126, Fx, xa_be_wasm_addr64(Clbl, 4, Acc)), Mc)
            end;
        false ->
            Nenv = xa_list_len(Envs),
            H = maps:get(Fname, maps:get("flm", Fx, nil), nil),
            Arity = case (H =:= nil orelse H =:= []) of
                true -> 0;
                false -> al_nth(2, H)
            end,
            Tnm = case ((not al_null(xa_be_wasm_fn_info(Fname, Mc))) orelse (H =:= nil orelse H =:= [])) of
                true -> Fname;
                false -> xa_be_wasm_code_lbl_name(al_nth(0, H), Mc)
            end,
            Tfnm = case (Tnm =:= nil orelse Tnm =:= []) of
                true -> Fname;
                false -> Tnm
            end,
            Xs = xa_be_wasm_across(Bi, Ii, Fx),
            Tb = maps:get("tb", Fx, nil),
            A1 = begin
                _Th1 = Acc,
                _Th2 = xa_be_wasm_spill(xa_be_wasm_unsynced(Bi, Ii, Xs, Fx), Fx, _Th1),
                _Th3 = al_cons([tslot, Tfnm], _Th2),
                _Th4 = xa_obj_wasm_i64_const(Arity, _Th3),
                _Th5 = xa_obj_wasm_i64_const(Nenv, _Th4),
                _Th6 = xa_obj_wasm_i64_const(7, _Th5),
                _Th7 = xa_obj_wasm_call(al_nth(0, xa_be_wasm_fn_info("rt_alloc_clo", Mc)), _Th6),
                _Th8 = xa_be_wasm_reload(Xs, Fx, _Th7),
                xa_obj_wasm_local_set(Tb, _Th8)
            end,
            R = xa_be_wasm_clo_fill(Envs, 0, Fx, Mc, A1),
            al_cons(xa_be_wasm_set(Dname, 126, Fx, xa_obj_wasm_local_get(Tb, al_car(R))), al_cdr(R))
    end.

%% Store closure captures at tagged offset 36+8i through `rt_rem_slot` (which stores and records 2-gen/arena barriers).
xa_be_wasm_clo_fill(Envs, I, Fx, Mc, Acc) ->
    case (Envs =:= nil orelse Envs =:= []) of
        true -> al_cons(Acc, Mc);
        false ->
            Tb = maps:get("tb", Fx, nil),
            Off = al_wrap((36 + al_wrap((8 * I)))),
            A0 = begin
                _Th1 = Acc,
                _Th2 = xa_obj_wasm_local_get(Tb, _Th1),
                _Th3 = xa_obj_wasm_i64_const(Off, _Th2),
                xa_obj_wasm_op(124, _Th3)
            end,
            R = xa_be_wasm_op(al_car(Envs), 126, nil, Fx, Mc, A0),
            A2 = xa_obj_wasm_call(al_nth(0, xa_be_wasm_fn_info("rt_rem_slot", Mc)), al_car(R)),
            xa_be_wasm_clo_fill(al_cdr(Envs), al_wrap((I + 1)), Fx, al_cdr(R), A2)
    end.

%% Push both operands of a binary op converted to valtype vt.
xa_be_wasm_op2(Args, Vt, Fx, Mc, Acc) ->
    R0 = xa_be_wasm_op(al_nth(0, Args), Vt, nil, Fx, Mc, Acc),
    xa_be_wasm_op(al_nth(1, Args), Vt, nil, Fx, al_cdr(R0), al_car(R0)).

%% Lower a two-operand integer ALU op (delegates to `xa-be-wasm-push-alu` for `& 0xffffffff` and `+/- 0` peepholes).
xa_be_wasm_alu(Ins, Op64, Op32, Fx, Mc, Acc) ->
    Dn = xa_air_v_dst_name(al_car(xa_air_inst_dsts(Ins))),
    R = xa_be_wasm_push_alu(Ins, Op64, Op32, Fx, Mc, Acc),
    al_cons(xa_be_wasm_set(Dn, al_nth(2, R), Fx, al_nth(0, R)), al_nth(1, R)).

%% Operand valtype used for an integer compare (i32 when an operand is a b1 value).
xa_be_wasm_cmp_vt(Args, Fx) ->
    A = al_nth(0, Args),
    B = al_nth(1, Args),
    case (((xa_air_v_op_tag(A) =:= var) andalso (xa_be_wasm_lvt(xa_air_v_op_arg1(A), Fx) =:= 127)) orelse
        ((xa_air_v_op_tag(B) =:= var) andalso (xa_be_wasm_lvt(xa_air_v_op_arg1(B), Fx) =:= 127))) of
        true -> 127;
        false -> 126
    end.

%% Lower an integer compare producing b1 (uses `xa-be-wasm-push-cmp` for 1-byte `i64.eqz`/`i32.eqz`).
xa_be_wasm_cmp(Ins, Op64, Op32, Fx, Mc, Acc) ->
    R = xa_be_wasm_push_cmp(al_str(xa_air_inst_op(Ins)), xa_air_inst_args(Ins), nil, Fx, Mc, Acc),
    Dn = xa_air_v_dst_name(al_car(xa_air_inst_dsts(Ins))),
    al_cons(xa_be_wasm_set(Dn, 127, Fx, al_car(R)), al_cdr(R)).

%% Lower l.shl/l.shr/l.sar with the AArch64 kit's narrow-type semantics (pre-extend for right shifts, re-wrap).
xa_be_wasm_shift(Ins, Kind, Fx, Mc, Acc) ->
    Args = xa_air_inst_args(Ins),
    D = al_car(xa_air_inst_dsts(Ins)),
    Dt = xa_be_wasm_tyname(xa_air_v_dst_type(D)),
    R0 = xa_be_wasm_op(al_nth(0, Args), 126, nil, Fx, Mc, Acc),
    Zm = xa_be_wasm_zmask(Dt),
    A1 = case ((Kind =:= "shr") andalso (not (Zm =:= nil orelse Zm =:= []))) of
        true -> al_cons(131, xa_obj_wasm_i64_const(Zm, al_car(R0)));
        false -> al_car(R0)
    end,
    R1 = xa_be_wasm_op(al_nth(1, Args), 126, nil, Fx, al_cdr(R0), A1),
    Opc = case (Kind =:= "shl") of
        true -> 134;
        false -> case (Kind =:= "shr") of
            true -> 136;
            false -> 135
        end
    end,
    al_cons(xa_be_wasm_set(xa_air_v_dst_name(D), 126, Fx, xa_be_wasm_wrap(Dt, al_cons(Opc, al_car(R1)))), al_cdr(R1)).

%% Detect signed overflow by shifting the wrapped product back, avoiding division for positive powers of two.
xa_be_wasm_mul_pow2_ovf(Ins, K, Fx, Mc, Acc) ->
    R = xa_be_wasm_op(al_car(xa_air_inst_args(Ins)), 126, nil, Fx, Mc, Acc),
    Ds = xa_air_inst_dsts(Ins),
    X = maps:get("ta", Fx, nil),
    P = maps:get("tc", Fx, nil),
    A = xa_be_wasm_asm(al_car(R), ltee(X), i64(K), op(134), ltee(P), i64(K), op(135), lget(X), op(82)),
    A1 = case al_null(al_cdr(Ds)) of
        true -> xa_obj_wasm_drop(A);
        false -> xa_be_wasm_set(xa_air_v_dst_name(al_nth(1, Ds)), 127, Fx, A)
    end,
    al_cons(xa_be_wasm_set(xa_air_v_dst_name(al_car(Ds)), 126, Fx, xa_obj_wasm_local_get(P, A1)), al_cdr(R)).

%% Avoid the generic multiply/divide overflow check for hot fixnum boxing and other constant shifts.
xa_be_wasm_mul_ovf(Ins, Fx, Mc, Acc) ->
    B = al_nth(1, xa_air_inst_args(Ins)),
    K = case (xa_air_v_op_tag(B) =:= 'imm-i') of
        true -> xa_air_opt_u64_pow2_exp(xa_air_v_op_arg1(B));
        false -> -1
    end,
    case ((K > 0) andalso (K < 63)) of
        true -> xa_be_wasm_mul_pow2_ovf(Ins, K, Fx, Mc, Acc);
        false -> xa_be_wasm_ovf(Ins, "mul", Fx, Mc, Acc)
    end.

%% Lower overflow-checked and carry ops producing (result, flag).
xa_be_wasm_ovf(Ins, Kind, Fx, Mc, Acc) ->
    Args = xa_air_inst_args(Ins),
    Dsts = xa_air_inst_dsts(Ins),
    Rn = xa_air_v_dst_name(al_nth(0, Dsts)),
    Fn0 = case (xa_list_len(Dsts) >= 2) of
        true -> xa_air_v_dst_name(al_nth(1, Dsts));
        false -> nil
    end,
    Ta = maps:get("ta", Fx, nil),
    Tb = maps:get("tb", Fx, nil),
    Tc = maps:get("tc", Fx, nil),
    R0 = xa_be_wasm_op(al_nth(0, Args), 126, nil, Fx, Mc, Acc),
    A0 = xa_obj_wasm_local_set(Ta, al_car(R0)),
    R1 = xa_be_wasm_op(al_nth(1, Args), 126, nil, Fx, al_cdr(R0), A0),
    A1 = xa_obj_wasm_local_set(Tb, al_car(R1)),
    A2 = xa_be_wasm_str_case(
        Kind,
        ("add")(xa_be_wasm_asm(
            A1,
            lget(Ta),
            lget(Tb),
            op(124),
            ltee(Tc),
            lget(Ta),
            op(133),
            lget(Tc),
            lget(Tb),
            op(133),
            op(131),
            i64(0),
            op(83)
        )),
        ("sub")(xa_be_wasm_asm(
            A1,
            lget(Ta),
            lget(Tb),
            op(125),
            lset(Tc),
            lget(Ta),
            lget(Tb),
            op(133),
            lget(Ta),
            lget(Tc),
            op(133),
            op(131),
            i64(0),
            op(83)
        )),
        ("addc")(xa_be_wasm_asm(A1, lget(Ta), lget(Tb), op(124), ltee(Tc), lget(Ta), op(84))),
        ("subc")(xa_be_wasm_asm(A1, lget(Ta), lget(Tb), op(125), lset(Tc), lget(Ta), lget(Tb), op(84))),
        else_(
            xa_be_wasm_asm(
                A1,
                lget(Ta),
                lget(Tb),
                op(126),
                lset(Tc),
                lget(Ta),
                op(80),
                nil,
                i32(0),
                else_(),
                lget(Ta),
                i64(-1),
                op(81),
                nil,
                lget(Tb),
                i64(-9223372036854775808),
                op(81),
                else_(),
                lget(Tc),
                lget(Ta),
                op(127),
                lget(Tb),
                op(82),
                end_(),
                end_()
            )
        )
    ),
    A3 = case (Fn0 =:= nil orelse Fn0 =:= []) of
        true -> xa_obj_wasm_drop(A2);
        false -> xa_be_wasm_set(Fn0, 127, Fx, A2)
    end,
    A4 = xa_be_wasm_set(Rn, 126, Fx, xa_obj_wasm_local_get(Tc, A3)),
    al_cons(A4, al_cdr(R1)).

%% Lower l.sdiv/l.udiv/l.srem/l.urem via compact constant-divisor fast path or outlined stubs.
xa_be_wasm_divrem(Ins, Kind, Fx, Mc, Acc) ->
    xa_be_wasm_divrem_diet(Ins, Kind, Fx, Mc, Acc).

%% Inline fallback for l.sdiv/l.udiv/l.srem/l.urem when outlined stubs are absent (unit fixtures).
xa_be_wasm_divrem_fallback(Ins, Kind, Fx, Mc, Acc) ->
    Args = xa_air_inst_args(Ins),
    D = al_car(xa_air_inst_dsts(Ins)),
    Dt = xa_be_wasm_tyname(xa_air_v_dst_type(D)),
    Zm = xa_be_wasm_zmask(Dt),
    Unsigned = ((Kind =:= "udiv") orelse (Kind =:= "urem")),
    Ta = maps:get("ta", Fx, nil),
    Tb = maps:get("tb", Fx, nil),
    R0 = xa_be_wasm_op(al_nth(0, Args), 126, nil, Fx, Mc, Acc),
    A0 = xa_obj_wasm_local_set(Ta, xa_be_wasm_divrem_norm(Unsigned, Dt, Zm, al_car(R0))),
    R1 = xa_be_wasm_op(al_nth(1, Args), 126, nil, Fx, al_cdr(R0), A0),
    A1 = xa_obj_wasm_local_set(Tb, xa_be_wasm_divrem_norm(Unsigned, Dt, Zm, al_car(R1))),
    A2 = xa_be_wasm_asm(
        A1,
        lget(Tb),
        op(80),
        nil,
        call(al_nth(0, xa_be_wasm_fn_info("rt_div_zero", Mc))),
        unreach(),
        end_()
    ),
    A3 = xa_be_wasm_str_case(
        Kind,
        ("udiv")(xa_be_wasm_asm(A2, lget(Ta), lget(Tb), op(128))),
        ("urem")(xa_be_wasm_asm(A2, lget(Ta), lget(Tb), op(130))),
        else_(
            xa_be_wasm_asm(
                A2,
                lget(Tb),
                i64(-1),
                op(81),
                nil,
                i64(0),
                lget(Ta),
                op(125),
                xa_be_wasm_sdiv_m1_fix(Kind),
                else_(),
                lget(Ta),
                lget(Tb),
                op(
                    case (Kind =:= "sdiv") of
                        true -> 127;
                        false -> 129
                    end
                ),
                end_()
            )
        )
    ),
    al_cons(xa_be_wasm_set(xa_air_v_dst_name(D), 126, Fx, xa_be_wasm_wrap(Dt, A3)), al_cdr(R1)).

%% For srem by -1 the result is 0: replace the negation result with 0 (sdiv keeps 0 - a, wrapping MIN).
xa_be_wasm_sdiv_m1_fix(Kind, Acc) ->
    case (Kind =:= "srem") of
        true -> xa_obj_wasm_i64_const(0, xa_obj_wasm_drop(Acc));
        false -> Acc
    end.

%% Lower a float binary op on f64 or f32 by destination type.
xa_be_wasm_fbin(Ins, O64, O32, Fx, Mc, Acc) ->
    D = al_car(xa_air_inst_dsts(Ins)),
    F32p = (xa_be_wasm_tyname(xa_air_v_dst_type(D)) =:= "f32"),
    Vt = case al_truthy(F32p) of
        true -> 125;
        false -> 124
    end,
    R = xa_be_wasm_op2(xa_air_inst_args(Ins), Vt, Fx, Mc, Acc),
    al_cons(xa_be_wasm_set(
    xa_air_v_dst_name(D),
    Vt,
    Fx,
    al_cons(case al_truthy(F32p) of
        true -> O32;
        false -> O64
    end, al_car(R))
), al_cdr(R)).

%% Lower l.fmin / l.fmax (exact `(a < b) ? a : b` / `(a > b) ? a : b`) as `select a b (f64.lt|f64.gt a b)`: the
%% ordered compare is false on NaN, so NaN and equal (signed-zero) operands pick `b` as on x86-64 and AArch64 (never
%% the NaN-propagating, zero-ordering `f64.min` / `f64.max`).
xa_be_wasm_fminmax(Ins, Fx, Mc, Acc) ->
    Args = xa_air_inst_args(Ins),
    D = al_car(xa_air_inst_dsts(Ins)),
    Tf = maps:get("tf", Fx, nil),
    Tf2 = maps:get("tf2", Fx, nil),
    R0 = xa_be_wasm_op(al_nth(0, Args), 124, nil, Fx, Mc, Acc),
    A0 = xa_obj_wasm_local_set(Tf, al_car(R0)),
    R1 = xa_be_wasm_op(al_nth(1, Args), 124, nil, Fx, al_cdr(R0), A0),
    A1 = xa_obj_wasm_local_set(Tf2, al_car(R1)),
    Ab = xa_obj_wasm_local_get(Tf2, xa_obj_wasm_local_get(Tf, A1)),
    Cmp = al_cons(case (al_str(xa_air_inst_op(Ins)) =:= "l.fmin") of
    true -> 99;
    false -> 100
end, xa_obj_wasm_local_get(Tf2, xa_obj_wasm_local_get(Tf, Ab))),
    al_cons(xa_be_wasm_set(xa_air_v_dst_name(D), 124, Fx, xa_obj_wasm_select(Cmp)), al_cdr(R1)).

%% Lower l.fcmp (pred a b) producing b1 (delegates to stack-direct `xa-be-wasm-fcmp-diet`).
xa_be_wasm_fcmp(Ins, Fx, Mc, Acc) ->
    xa_be_wasm_fcmp_diet(Ins, Fx, Mc, Acc).

%% AIR type name of an operand (vars from the value table, immediates by tag).
xa_be_wasm_opty(Op, Fx) ->
    case (xa_air_v_op_tag(Op) =:= var) of
        true -> xa_be_wasm_vty(xa_air_v_op_arg1(Op), maps:get("valtbl", Fx, nil));
        false -> xa_be_wasm_tyname(xa_air_v_op_type(Op, nil))
    end.

%% Lower a plain move-like op (val.bits, ptr<->i64, refine, fix.word with tag0) into the destination.
xa_be_wasm_move(Ins, Fx, Mc, Acc) ->
    D = al_car(xa_air_inst_dsts(Ins)),
    Dn = xa_air_v_dst_name(D),
    Vt = xa_be_wasm_lvt(Dn, Fx),
    R = xa_be_wasm_op(al_car(xa_air_inst_args(Ins)), Vt, nil, Fx, Mc, Acc),
    al_cons(xa_be_wasm_set(Dn, Vt, Fx, al_car(R)), al_cdr(R)).

%% Name of the specialized 1-arg 64-bit load helper for constant offset `k`, or nil.
xa_be_wasm_ld64_off_stub(K) ->
    case (K == 0) of
        true -> "__wasm_ld64";
        false -> case (K == -5) of
            true -> "__wasm_ld64_m5";
            false -> case (K == 3) of
                true -> "__wasm_ld64_3";
                false -> case (K == 6) of
                    true -> "__wasm_ld64_6";
                    false -> case (K == 7) of
                        true -> "__wasm_ld64_7";
                        false -> case (K == 8) of
                            true -> "__wasm_ld64_8";
                            false -> case (K == 11) of
                                true -> "__wasm_ld64_11";
                                false -> case (K == 14) of
                                    true -> "__wasm_ld64_14";
                                    false -> case (K == 15) of
                                        true -> "__wasm_ld64_15";
                                        false -> case (K == 16) of
                                            true -> "__wasm_ld64_16";
                                            false -> case (K == 19) of
                                                true -> "__wasm_ld64_19";
                                                false -> case (K == 24) of
                                                    true -> "__wasm_ld64_24";
                                                    false -> case (K == 27) of
                                                        true -> "__wasm_ld64_27";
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

%% Name of the specialized 2-arg 64-bit store helper for constant offset `k`, or nil.
xa_be_wasm_st64_off_stub(K) ->
    case (K == 0) of
        true -> "__wasm_st64";
        false -> case (K == 8) of
            true -> "__wasm_st64_8";
            false -> case (K == 16) of
                true -> "__wasm_st64_16";
                false -> case (K == 24) of
                    true -> "__wasm_st64_24";
                    false -> case (K == 32) of
                        true -> "__wasm_st64_32";
                        false -> nil
                    end
                end
            end
        end
    end.

%% Lower l.load family: (type T) base off. Outlines 64-bit and i8 loads to low-index helpers.
xa_be_wasm_emit_load(Ins, Fx, Mc, Acc) ->
    Args = xa_air_inst_args(Ins),
    Ty = xa_be_wasm_imm_type(Args),
    Rest = case (Ty =:= nil orelse Ty =:= []) of
        true -> Args;
        false -> al_cdr(Args)
    end,
    D = al_car(xa_air_inst_dsts(Ins)),
    Mty = case (Ty =:= nil orelse Ty =:= []) of
        true -> xa_be_wasm_tyname(xa_air_v_dst_type(D));
        false -> Ty
    end,
    Off = case al_pairp(al_cdr(Rest)) of
        true -> al_nth(1, Rest);
        false -> ['imm-i', 0]
    end,
    LdInfo = xa_be_wasm_fn_info("__wasm_ld64_o", Mc),
    Ld8Info = xa_be_wasm_fn_info("__wasm_ld8_o", Mc),
    ChkP = (not al_null(xa_be_wasm_fn_info("__wasm_chk8", Mc))),
    case ((not (LdInfo =:= nil orelse LdInfo =:= [])) andalso
        (xa_be_wasm_mem_vt(Mty) =:= 126) andalso
        (xa_be_wasm_mem_width(Mty) =:= 8)) of
        true -> Spec = case (xa_air_v_op_tag(Off) =:= 'imm-i') of
            true -> xa_be_wasm_ld64_off_stub(xa_air_v_op_arg1(Off));
            false -> nil
        end,
        R0 = xa_be_wasm_op(al_nth(0, Rest), 126, nil, Fx, Mc, Acc),
        case (not (Spec =:= nil orelse Spec =:= [])) of
            true ->
                al_cons(xa_be_wasm_set(
    xa_air_v_dst_name(D),
    126,
    Fx,
    xa_obj_wasm_call(xa_be_wasm_fidx(Spec, al_cdr(R0)), al_car(R0))
), al_cdr(R0));
            false ->
                R1 = xa_be_wasm_op(Off, 126, nil, Fx, al_cdr(R0), al_car(R0)),
                al_cons(xa_be_wasm_set(xa_air_v_dst_name(D), 126, Fx, xa_obj_wasm_call(al_nth(0, LdInfo), al_car(R1))), al_cdr(R1))
        end;
        false -> case ((not (Ld8Info =:= nil orelse Ld8Info =:= [])) andalso (Mty =:= "i8")) of
            true -> R0_1 = xa_be_wasm_op(al_nth(0, Rest), 126, nil, Fx, Mc, Acc),
            case ((xa_air_v_op_tag(Off) =:= 'imm-i') andalso (xa_air_v_op_arg1(Off) == 0)) of
                true ->
                    al_cons(xa_be_wasm_set(
    xa_air_v_dst_name(D),
    126,
    Fx,
    xa_obj_wasm_call(xa_be_wasm_fidx("__wasm_ld8", al_cdr(R0_1)), al_car(R0_1))
), al_cdr(R0_1));
                false ->
                    R1_1 = xa_be_wasm_op(Off, 126, nil, Fx, al_cdr(R0_1), al_car(R0_1)),
                    al_cons(xa_be_wasm_set(xa_air_v_dst_name(D), 126, Fx, xa_obj_wasm_call(al_nth(0, Ld8Info), al_car(R1_1))), al_cdr(R1_1))
            end;
            false -> case ((not al_null(xa_be_wasm_fn_info("__wasm_ld32_o", Mc))) andalso (Mty =:= "i32")) of
                true -> R0_2 = xa_be_wasm_op(al_nth(0, Rest), 126, nil, Fx, Mc, Acc),
                case ((xa_air_v_op_tag(Off) =:= 'imm-i') andalso (xa_air_v_op_arg1(Off) == 0)) of
                    true ->
                        al_cons(xa_be_wasm_set(
    xa_air_v_dst_name(D),
    126,
    Fx,
    xa_obj_wasm_call(xa_be_wasm_fidx("__wasm_ld32", al_cdr(R0_2)), al_car(R0_2))
), al_cdr(R0_2));
                    false ->
                        R1_2 = xa_be_wasm_op(Off, 126, nil, Fx, al_cdr(R0_2), al_car(R0_2)),
                        al_cons(xa_be_wasm_set(
    xa_air_v_dst_name(D),
    126,
    Fx,
    xa_obj_wasm_call(xa_be_wasm_fidx("__wasm_ld32_o", al_cdr(R1_2)), al_car(R1_2))
), al_cdr(R1_2))
                end;
                false -> case al_truthy(ChkP) of
                    true -> R = xa_be_wasm_addr(al_nth(0, Rest), Off, xa_be_wasm_mem_width(Mty), Fx, Mc, Acc),
                    al_cons(xa_be_wasm_set(xa_air_v_dst_name(D), xa_be_wasm_mem_vt(Mty), Fx, xa_be_wasm_load_ty(Mty, al_car(R))), al_cdr(R));
                    false -> R_1 = xa_be_wasm_addr_b(al_nth(0, Rest), Off, xa_be_wasm_mem_width(Mty), Fx, Mc, Acc),
                    al_cons(xa_be_wasm_set(
    xa_air_v_dst_name(D),
    xa_be_wasm_mem_vt(Mty),
    Fx,
    xa_be_wasm_load_ty_o(Mty, xa_be_wasm_moff(Off), al_car(R_1))
), al_cdr(R_1))
                end
            end
        end
    end.

%% Lower l.store family: (type T) base off val. Outlines 64-bit and i8 stores to low-index helpers.
xa_be_wasm_emit_store(Ins, Fx, Mc, Acc) ->
    Args = xa_air_inst_args(Ins),
    Ty = xa_be_wasm_imm_type(Args),
    Rest = case (Ty =:= nil orelse Ty =:= []) of
        true -> Args;
        false -> al_cdr(Args)
    end,
    Off = al_nth(1, Rest),
    Vop = al_nth(2, Rest),
    Mty = case (Ty =:= nil orelse Ty =:= []) of
        true -> xa_be_wasm_opty(Vop, Fx);
        false -> Ty
    end,
    StInfo = xa_be_wasm_fn_info("__wasm_st64_o", Mc),
    St8Info = xa_be_wasm_fn_info("__wasm_st8_o", Mc),
    ChkP = (not al_null(xa_be_wasm_fn_info("__wasm_chk8", Mc))),
    case ((not (StInfo =:= nil orelse StInfo =:= [])) andalso
        (xa_be_wasm_mem_vt(Mty) =:= 126) andalso
        (xa_be_wasm_mem_width(Mty) =:= 8)) of
        true -> Spec = case (xa_air_v_op_tag(Off) =:= 'imm-i') of
            true -> xa_be_wasm_st64_off_stub(xa_air_v_op_arg1(Off));
            false -> nil
        end,
        R0 = xa_be_wasm_op(al_nth(0, Rest), 126, nil, Fx, Mc, Acc),
        case (not (Spec =:= nil orelse Spec =:= [])) of
            true ->
                R1 = xa_be_wasm_op(Vop, 126, nil, Fx, al_cdr(R0), al_car(R0)),
                al_cons(xa_obj_wasm_call(xa_be_wasm_fidx(Spec, al_cdr(R1)), al_car(R1)), al_cdr(R1));
            false ->
                R1_1 = xa_be_wasm_op(Off, 126, nil, Fx, al_cdr(R0), al_car(R0)),
                R2 = xa_be_wasm_op(Vop, 126, nil, Fx, al_cdr(R1_1), al_car(R1_1)),
                al_cons(xa_obj_wasm_call(al_nth(0, StInfo), al_car(R2)), al_cdr(R2))
        end;
        false -> case ((not (St8Info =:= nil orelse St8Info =:= [])) andalso (Mty =:= "i8")) of
            true -> R0_1 = xa_be_wasm_op(al_nth(0, Rest), 126, nil, Fx, Mc, Acc),
            case ((xa_air_v_op_tag(Off) =:= 'imm-i') andalso (xa_air_v_op_arg1(Off) == 0)) of
                true ->
                    R1_2 = xa_be_wasm_op(Vop, 126, nil, Fx, al_cdr(R0_1), al_car(R0_1)),
                    al_cons(xa_obj_wasm_call(xa_be_wasm_fidx("__wasm_st8", al_cdr(R1_2)), al_car(R1_2)), al_cdr(R1_2));
                false ->
                    R1_3 = xa_be_wasm_op(Off, 126, nil, Fx, al_cdr(R0_1), al_car(R0_1)),
                    R2_1 = xa_be_wasm_op(Vop, 126, nil, Fx, al_cdr(R1_3), al_car(R1_3)),
                    al_cons(xa_obj_wasm_call(al_nth(0, St8Info), al_car(R2_1)), al_cdr(R2_1))
            end;
            false -> case ((not al_null(xa_be_wasm_fn_info("__wasm_st32_o", Mc))) andalso (Mty =:= "i32")) of
                true -> R0_2 = xa_be_wasm_op(al_nth(0, Rest), 126, nil, Fx, Mc, Acc),
                case ((xa_air_v_op_tag(Off) =:= 'imm-i') andalso (xa_air_v_op_arg1(Off) == 0)) of
                    true ->
                        R1_4 = xa_be_wasm_op(Vop, 126, nil, Fx, al_cdr(R0_2), al_car(R0_2)),
                        al_cons(xa_obj_wasm_call(xa_be_wasm_fidx("__wasm_st32", al_cdr(R1_4)), al_car(R1_4)), al_cdr(R1_4));
                    false ->
                        R1_5 = xa_be_wasm_op(Off, 126, nil, Fx, al_cdr(R0_2), al_car(R0_2)),
                        R2_2 = xa_be_wasm_op(Vop, 126, nil, Fx, al_cdr(R1_5), al_car(R1_5)),
                        al_cons(xa_obj_wasm_call(xa_be_wasm_fidx("__wasm_st32_o", al_cdr(R2_2)), al_car(R2_2)), al_cdr(R2_2))
                end;
                false -> case al_truthy(ChkP) of
                    true -> R0_3 = xa_be_wasm_addr(al_nth(0, Rest), Off, xa_be_wasm_mem_width(Mty), Fx, Mc, Acc),
                    R1_6 = xa_be_wasm_op(Vop, xa_be_wasm_mem_vt(Mty), nil, Fx, al_cdr(R0_3), al_car(R0_3)),
                    al_cons(xa_be_wasm_store_ty(Mty, al_car(R1_6)), al_cdr(R1_6));
                    false -> R0_4 = xa_be_wasm_addr_b(al_nth(0, Rest), Off, xa_be_wasm_mem_width(Mty), Fx, Mc, Acc),
                    R1_7 = xa_be_wasm_op(Vop, xa_be_wasm_mem_vt(Mty), nil, Fx, al_cdr(R0_4), al_car(R0_4)),
                    al_cons(xa_be_wasm_store_ty_o(Mty, xa_be_wasm_moff(Off), al_car(R1_7)), al_cdr(R1_7))
                end
            end
        end
    end.

%% Lower l.loadx: (type T) base idx scale off (delegates to outlined `x8`/`x4` stubs when available).
xa_be_wasm_emit_loadx(Ins, Fx, Mc, Acc) ->
    xa_be_wasm_emit_loadx_diet(Ins, Fx, Mc, Acc).

%% Lower l.storex: (type T) base idx scale off val (delegates to outlined `x8`/`x4` stubs when available).
xa_be_wasm_emit_storex(Ins, Fx, Mc, Acc) ->
    xa_be_wasm_emit_storex_diet(Ins, Fx, Mc, Acc).

%% Lower l.store.wb obj off v: single `rt_rem_slot` call (performs the store and records 2-gen/arena barriers).
xa_be_wasm_emit_store_wb(Ins, Fx, Mc, Acc) ->
    Args = xa_air_inst_args(Ins),
    Obj = al_nth(0, Args),
    Off = al_nth(1, Args),
    V = al_nth(2, Args),
    R0 = xa_be_wasm_op(Obj, 126, nil, Fx, Mc, Acc),
    R1 = case ((xa_air_v_op_tag(Off) =:= 'imm-i') andalso (xa_air_v_op_arg1(Off) == 0)) of
        true -> R0;
        false ->
            Ro = xa_be_wasm_op(Off, 126, nil, Fx, al_cdr(R0), al_car(R0)),
            al_cons(al_cons(124, al_car(Ro)), al_cdr(Ro))
    end,
    R2 = xa_be_wasm_op(V, 126, nil, Fx, al_cdr(R1), al_car(R1)),
    al_cons(xa_obj_wasm_call(al_nth(0, xa_be_wasm_fn_info("rt_rem_slot", al_cdr(R2))), al_car(R2)), al_cdr(R2)).

%% Push the i32 address of a TC slot (+ optional index*8, bounds-checked when dynamic).
xa_be_wasm_tc_addr(Sname, Idx, Fx, Mc, Acc) ->
    Sinfo = xa_air_tc_slot_info(Sname),
    _ = case (Sinfo =:= nil orelse Sinfo =:= []) of
        true -> error(("unsupported on wasm32: unknown TC slot " ++ al_str(Sname)));
        false -> true
    end,
    Off = (xa_be_wasm_tc_base() + al_nth(0, Sinfo)),
    case (Idx =:= nil orelse Idx =:= []) of
        true -> al_cons(xa_obj_wasm_i32_const(Off, Acc), Mc);
        false -> case (xa_air_v_op_tag(Idx) =:= 'imm-i') of
            true -> al_cons(xa_obj_wasm_i32_const((Off + (8 * xa_air_v_op_arg1(Idx))), Acc), Mc);
            false -> R = xa_be_wasm_op(Idx, 126, nil, Fx, Mc, xa_obj_wasm_i64_const(Off, Acc)),
            al_cons(xa_be_wasm_chk_addr(8, Fx, al_cdr(R), [124 | al_cons(134, xa_obj_wasm_i64_const(3, al_car(R)))]), al_cdr(R))
        end
    end.

%% Lower l.tc.load: [(type T)] slot [idx] (folds fixed `base` = 4096 and Wasm32 `sandbox` = 0).
xa_be_wasm_emit_tc_load(Ins, Fx, Mc, Acc) ->
    Args = xa_air_inst_args(Ins),
    Ty = xa_be_wasm_imm_type(Args),
    Rem = case (Ty =:= nil orelse Ty =:= []) of
        true -> Args;
        false -> al_cdr(Args)
    end,
    D = al_car(xa_air_inst_dsts(Ins)),
    Sn = xa_air_v_tc_slot_name(al_car(Rem)),
    HasIdx = al_pairp(al_cdr(Rem)),
    Mty = case al_truthy(xa_air_v_float_type_p(xa_air_v_dst_type(D))) of
        true -> "f64";
        false -> "i64"
    end,
    case ((not al_truthy(HasIdx)) andalso (Sn =:= "base")) of
        true -> al_cons(xa_be_wasm_set(xa_air_v_dst_name(D), 126, Fx, xa_obj_wasm_i64_const(xa_be_wasm_tc_base(), Acc)), Mc);
        false -> case ((not al_truthy(HasIdx)) andalso (Sn =:= "sandbox")) of
            true -> al_cons(xa_be_wasm_set(xa_air_v_dst_name(D), 126, Fx, xa_obj_wasm_i64_const(0, Acc)), Mc);
            false -> R = xa_be_wasm_tc_addr(
                Sn,
                case al_truthy(HasIdx) of
                    true -> al_nth(1, Rem);
                    false -> nil
                end,
                Fx,
                Mc,
                Acc
            ),
            al_cons(xa_be_wasm_set(xa_air_v_dst_name(D), xa_be_wasm_mem_vt(Mty), Fx, xa_be_wasm_load_ty(Mty, al_car(R))), al_cdr(R))
        end
    end.

%% Lower l.tc.store: [(type T)] slot [idx] value.
xa_be_wasm_emit_tc_store(Ins, Fx, Mc, Acc) ->
    Args = xa_air_inst_args(Ins),
    Ty = xa_be_wasm_imm_type(Args),
    Rem = case (Ty =:= nil orelse Ty =:= []) of
        true -> Args;
        false -> al_cdr(Args)
    end,
    N = xa_list_len(Rem),
    Mty0 = case (Ty =:= nil orelse Ty =:= []) of
        true -> "i64";
        false -> Ty
    end,
    Mty = case (Mty0 =:= "f64") of
        true -> "f64";
        false -> "i64"
    end,
    R0 = xa_be_wasm_tc_addr(
        xa_air_v_tc_slot_name(al_car(Rem)),
        case (N =:= 3) of
            true -> al_nth(1, Rem);
            false -> nil
        end,
        Fx,
        Mc,
        Acc
    ),
    R1 = xa_be_wasm_op(
        al_nth(al_wrap((N - 1)), Rem),
        xa_be_wasm_mem_vt(Mty),
        nil,
        Fx,
        al_cdr(R0),
        al_car(R0)
    ),
    al_cons(xa_be_wasm_store_ty(Mty, al_car(R1)), al_cdr(R1)).

%% Lower l.memcpy dst src n / l.memset dst byte n: calls outlined `__wasm_memcpy`/`__wasm_memset` when present.
xa_be_wasm_emit_mem_bulk(Ins, CopyP, Fx, Mc, Acc) ->
    Args = xa_air_inst_args(Ins),
    Sinfo = xa_be_wasm_fn_info(
        case al_truthy(CopyP) of
            true -> "__wasm_memcpy";
            false -> "__wasm_memset"
        end,
        Mc
    ),
    case (not (Sinfo =:= nil orelse Sinfo =:= [])) of
        true ->
            R0 = xa_be_wasm_op(al_nth(0, Args), 126, nil, Fx, Mc, Acc),
            R1 = xa_be_wasm_op(
                al_nth(1, Args),
                case al_truthy(CopyP) of
                    true -> 126;
                    false -> 127
                end,
                nil,
                Fx,
                al_cdr(R0),
                al_car(R0)
            ),
            R2 = xa_be_wasm_op(al_nth(2, Args), 126, nil, Fx, al_cdr(R1), al_car(R1)),
            al_cons(xa_obj_wasm_call(al_nth(0, Sinfo), al_car(R2)), al_cdr(R2));
        false ->
            Tc = maps:get("tc", Fx, nil),
            R0_1 = xa_be_wasm_op(al_nth(2, Args), 126, nil, Fx, Mc, Acc),
            A0 = xa_be_wasm_asm(
                al_car(R0_1),
                ltee(Tc),
                i64(0),
                op(85),
                nil,
                lget(Tc),
                gget(xa_be_wasm_g_memlim()),
                op(86),
                xa_be_wasm_oob_br()
            ),
            R1_1 = xa_be_wasm_op(al_nth(0, Args), 126, nil, Fx, al_cdr(R0_1), A0),
            A1 = xa_be_wasm_chk_range(
                Tc,
                Fx,
                al_cdr(R1_1),
                xa_be_wasm_chk_addr(
                    1,
                    Fx,
                    al_cdr(R1_1),
                    xa_obj_wasm_local_tee(maps:get("ta", Fx, nil), al_car(R1_1))
                )
            ),
            R2_1 = case al_truthy(CopyP) of
                true ->
                    R = xa_be_wasm_op(al_nth(1, Args), 126, nil, Fx, al_cdr(R1_1), A1),
                    al_cons(xa_be_wasm_chk_range(
    Tc,
    Fx,
    al_cdr(R),
    xa_be_wasm_chk_addr(1, Fx, al_cdr(R), xa_obj_wasm_local_tee(maps:get("ta", Fx, nil), al_car(R)))
), al_cdr(R));
                false -> xa_be_wasm_op(al_nth(1, Args), 127, nil, Fx, al_cdr(R1_1), A1)
            end,
            A3 = xa_be_wasm_asm(al_car(R2_1), lget(Tc), op(167)),
            A4 = case al_truthy(CopyP) of
                true -> xa_obj_wasm_memory_copy(A3);
                false -> xa_obj_wasm_memory_fill(A3)
            end,
            al_cons(xa_obj_wasm_end(A4), al_cdr(R2_1))
    end.

%% Lower l.cas / l.xadd / l.xchg as plain read-modify-write (wasm32 modules are single-threaded).
xa_be_wasm_emit_atomic(Ins, Kind, Fx, Mc, Acc) ->
    Args = xa_air_inst_args(Ins),
    Ty = xa_be_wasm_imm_type(Args),
    Rem = case (Ty =:= nil orelse Ty =:= []) of
        true -> Args;
        false -> al_cdr(Args)
    end,
    Dsts = xa_air_inst_dsts(Ins),
    Mty = case (Ty =:= nil orelse Ty =:= []) of
        true -> xa_be_wasm_tyname(xa_air_v_dst_type(al_car(Dsts)));
        false -> Ty
    end,
    Mvt = xa_be_wasm_mem_vt(Mty),
    Ta = maps:get("ta", Fx, nil),
    Ti = maps:get("ti", Fx, nil),
    Tb = maps:get("tb", Fx, nil),
    R0 = xa_be_wasm_addr(al_nth(0, Rem), al_nth(1, Rem), xa_be_wasm_mem_width(Mty), Fx, Mc, Acc),
    A0 = xa_obj_wasm_local_set(Ti, al_car(R0)),
    OldA = xa_be_wasm_load_ty(Mty, xa_obj_wasm_local_get(Ti, A0)),
    A1 = xa_obj_wasm_local_set(Tb, xa_be_wasm_conv(Mvt, 126, OldA)),
    case (Kind =:= "cas") of
        true -> R1 = xa_be_wasm_op(al_nth(2, Rem), 126, nil, Fx, al_cdr(R0), xa_obj_wasm_local_get(Tb, A1)),
        A2 = begin
            _Th1 = xa_be_wasm_wrap(Mty, al_car(R1)),
            _Th2 = xa_obj_wasm_op(81, _Th1),
            _Th3 = xa_obj_wasm_local_tee(maps:get("ti2", Fx, nil), _Th2),
            _Th4 = xa_obj_wasm_if(64, _Th3),
            xa_obj_wasm_local_get(Ti, _Th4)
        end,
        R2 = xa_be_wasm_op(al_nth(3, Rem), Mvt, nil, Fx, al_cdr(R1), A2),
        A3 = begin
            _Th1_1 = al_car(R2),
            _Th2_1 = xa_be_wasm_store_ty(Mty, _Th1_1),
            xa_obj_wasm_end(_Th2_1)
        end,
        A4 = case (is_list(Dsts) andalso Dsts =/= []) of
            true -> xa_be_wasm_set(xa_air_v_dst_name(al_car(Dsts)), 126, Fx, xa_obj_wasm_local_get(Tb, A3));
            false -> A3
        end,
        A5 = case (xa_list_len(Dsts) >= 2) of
            true ->
                xa_be_wasm_set(
                    xa_air_v_dst_name(al_nth(1, Dsts)),
                    127,
                    Fx,
                    xa_obj_wasm_local_get(maps:get("ti2", Fx, nil), A4)
                );
            false -> A4
        end,
        al_cons(A5, al_cdr(R2));
        false -> A2_1 = xa_obj_wasm_local_get(Ti, A1),
        R1_1 = xa_be_wasm_op(
            al_nth(2, Rem),
            126,
            nil,
            Fx,
            al_cdr(R0),
            case (Kind =:= "xadd") of
                true -> xa_obj_wasm_local_get(Tb, A2_1);
                false -> A2_1
            end
        ),
        A3_1 = case (Kind =:= "xadd") of
            true -> al_cons(124, al_car(R1_1));
            false -> al_car(R1_1)
        end,
        A4_1 = xa_be_wasm_store_ty(Mty, xa_be_wasm_conv(126, Mvt, A3_1)),
        A5_1 = case (is_list(Dsts) andalso Dsts =/= []) of
            true -> xa_be_wasm_set(xa_air_v_dst_name(al_car(Dsts)), 126, Fx, xa_obj_wasm_local_get(Tb, A4_1));
            false -> A4_1
        end,
        al_cons(A5_1, al_cdr(R1_1))
    end.

%% Syscall names emulated by `rt_wasm_sys_<name>` routines.
xa_be_wasm_sys_routine_p(Nm) ->
    ((Nm =:= "mmap") orelse
        (Nm =:= "munmap") orelse
        (Nm =:= "write") orelse
        (Nm =:= "read") orelse
        (Nm =:= "exit_group") orelse
        (Nm =:= "exit") orelse
        (Nm =:= "clock_gettime")).

%% Model the few portable runtime probes with defined single-instance behavior.
xa_be_wasm_sys_const(Nm) ->
    xa_be_wasm_str_case(
        Nm,
        (("futex")("sched_yield", "nanosleep", "madvise", "mprotect", "rt_sigaction", "rt_sigprocmask", "sigaltstack", "close", "fsync", "membarrier", "set_robust_list", "munlock", "mlock", "getuid", "geteuid", "getgid", "getegid"))(0),
        (("getpid")("gettid", "getppid"))(1),
        else_(nil)
    ).

%% Format a user-facing diagnostic for an unsupported syscall on wasm32.
xa_be_wasm_unsup_sys_msg(Nm, Wasi) ->
    case ((Nm =:= "openat") orelse
        (Nm =:= "open") orelse
        (Nm =:= "statx") orelse
        (Nm =:= "newfstatat") orelse
        (Nm =:= "fstat") orelse
        (Nm =:= "stat") orelse
        (Nm =:= "lstat") orelse
        (Nm =:= "unlinkat") orelse
        (Nm =:= "unlink") orelse
        (Nm =:= "mkdirat") orelse
        (Nm =:= "mkdir") orelse
        (Nm =:= "renameat") orelse
        (Nm =:= "rename") orelse
        (Nm =:= "getdents64") orelse
        (Nm =:= "readlinkat") orelse
        (Nm =:= "getcwd") orelse
        (Nm =:= "ftruncate") orelse
        (Nm =:= "fallocate") orelse
        (Nm =:= "lseek")) of
        true ->
            ("unsupported on " ++ case al_truthy(Wasi) of
    true -> "wasm32-wasi";
    false -> "wasm32"
end ++ ": filesystem access (" ++ case (Nm =:= "openat") of
    true -> "open";
    false -> case (Nm =:= "statx") of
        true -> "stat";
        false -> Nm
    end
end ++ ")");
        false -> ("unsupported on wasm32: syscall " ++ Nm)
    end.

%% Lower a supported syscall to emulation or a documented probe result.
xa_be_wasm_emit_sys(Ins, Bi, Ii, Fx, Mc, Acc) ->
    Args = xa_air_inst_args(Ins),
    Nm = string:lowercase(al_str(xa_air_v_op_arg1(al_car(Args)))),
    Dsts = xa_air_inst_dsts(Ins),
    Rnm = ("rt_wasm_sys_" ++ Nm),
    case (al_truthy(xa_be_wasm_sys_routine_p(Nm)) andalso (not al_null(xa_be_wasm_fn_info(Rnm, Mc)))) of
        true ->
            Info = xa_be_wasm_fn_info(Rnm, Mc),
            Np = xa_list_len(al_nth(1, Info)),
            Cargs = xa_be_wasm_take_pad(al_cdr(Args), Np, nil),
            R = xa_be_wasm_ops(Cargs, xa_be_wasm_info_pvts(Info), Fx, Mc, Acc),
            A1 = xa_obj_wasm_call(al_nth(0, Info), al_car(R)),
            al_cons(case (is_list(Dsts) andalso Dsts =/= []) of
    true -> xa_be_wasm_set(xa_air_v_dst_name(al_car(Dsts)), 126, Fx, A1);
    false -> xa_obj_wasm_drop(A1)
end, al_cdr(R));
        false ->
            V = xa_be_wasm_sys_const(Nm),
            case (V =:= nil orelse V =:= []) of
                true -> error(xa_be_wasm_unsup_sys_msg(Nm, maps:get("wasi", Mc, nil)));
                false ->
                    al_cons(case (is_list(Dsts) andalso Dsts =/= []) of
    true -> xa_be_wasm_set(xa_air_v_dst_name(al_car(Dsts)), 126, Fx, xa_obj_wasm_i64_const(V, Acc));
    false -> Acc
end, Mc)
            end
    end.

%% Take exactly n operands, padding with (imm-i 0).
xa_be_wasm_take_pad(Xs, N, Acc) ->
    case (N =< 0) of
        true -> lists:reverse(Acc);
        false -> case (Xs =:= nil orelse Xs =:= []) of
            true -> xa_be_wasm_take_pad(nil, al_wrap((N - 1)), al_cons(['imm-i', 0], Acc));
            false -> xa_be_wasm_take_pad(al_cdr(Xs), al_wrap((N - 1)), al_cons(al_car(Xs), Acc))
        end
    end.

%% Store nil into every shadow slot not holding a value live across safepoint (bi, ii) (arena-exit scrub).
xa_be_wasm_scrub(Live, Fx, Acc) ->
    xa_be_wasm_scrub_loop(
        0,
        maps:get("N", Fx, nil),
        xa_be_wasm_set_add_list(xa_be_wasm_slot_ids(Live, Fx, nil), #{}),
        Fx,
        Acc
    ).

%% Map live names to their slot indices.
xa_be_wasm_slot_ids(Names, Fx, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Acc;
        false ->
            xa_be_wasm_slot_ids(
                al_cdr(Names),
                Fx,
                al_cons(maps:get(al_car(Names), maps:get("slots", Fx, nil), nil), Acc)
            )
    end.

%% Scrub loop over slot indices.
xa_be_wasm_scrub_loop(K, N, Keep, Fx, Acc) ->
    case (K >= N) of
        true -> Acc;
        false ->
            xa_be_wasm_scrub_loop(
                al_wrap((K + 1)),
                N,
                Keep,
                Fx,
                case (not al_null(maps:get(K, Keep, nil))) of
                    true -> Acc;
                    false ->
                        _Th1 = Acc,
                        _Th2 = xa_obj_wasm_local_get(maps:get("tsb", Fx, nil), _Th1),
                        _Th3 = xa_obj_wasm_i64_const(7, _Th2),
                        xa_obj_wasm_mem(55, 3, al_wrap((8 * K)), _Th3)
                end
            )
    end.

%% Lower h.arena.exit: scrub dead slots, then rt_arena_exit (one value) or rt_arena_exit_mv (staged values).
xa_be_wasm_emit_arena_exit(Ins, Bi, Ii, Fx, Mc, Acc) ->
    Args = xa_air_inst_args(Ins),
    Dsts = xa_air_inst_dsts(Ins),
    Xs = xa_be_wasm_across(Bi, Ii, Fx),
    A0 = xa_be_wasm_spill(xa_be_wasm_unsynced(Bi, Ii, Xs, Fx), Fx, Acc),
    case (xa_list_len(Dsts) =< 1) of
        true ->
            R = case (is_list(Args) andalso Args =/= []) of
                true -> xa_be_wasm_op(al_car(Args), 126, nil, Fx, Mc, A0);
                false -> al_cons(xa_obj_wasm_i64_const(7, A0), Mc)
            end,
            A1 = begin
                _Th1 = al_car(R),
                _Th2 = xa_obj_wasm_local_set(maps:get("ta", Fx, nil), _Th1),
                _Th3 = xa_be_wasm_scrub(Xs, Fx, _Th2),
                _Th4 = xa_obj_wasm_local_get(maps:get("ta", Fx, nil), _Th3),
                xa_obj_wasm_call(al_nth(0, xa_be_wasm_fn_info("rt_arena_exit", Mc)), _Th4)
            end,
            A2 = case (is_list(Dsts) andalso Dsts =/= []) of
                true -> xa_be_wasm_set(xa_air_v_dst_name(al_car(Dsts)), 126, Fx, A1);
                false -> xa_obj_wasm_drop(A1)
            end,
            al_cons(xa_be_wasm_reload(Xs, Fx, A2), al_cdr(R));
        false ->
            R_1 = xa_be_wasm_stage(Args, 0, Fx, Mc, A0),
            Keep = xa_be_wasm_scrub_keep_stage(Xs, xa_list_len(Args), Fx),
            A1_1 = begin
                _Th1_1 = al_car(R_1),
                _Th2_1 = xa_be_wasm_scrub_loop(0, maps:get("N", Fx, nil), Keep, Fx, _Th1_1),
                xa_obj_wasm_call(al_nth(0, xa_be_wasm_fn_info("rt_arena_exit_mv", Mc)), _Th2_1)
            end,
            A2_1 = xa_be_wasm_clear_stage(xa_list_len(Args), Fx, xa_be_wasm_unstage(Dsts, 0, Fx, A1_1)),
            al_cons(xa_be_wasm_reload(Xs, Fx, A2_1), al_cdr(R_1))
    end.

%% Keep-set for multi-value arena exit: live slots plus the staged result slots.
xa_be_wasm_scrub_keep_stage(Live, N, Fx) ->
    xa_be_wasm_keep_range(
        maps:get("K", Fx, nil),
        N,
        xa_be_wasm_set_add_list(xa_be_wasm_slot_ids(Live, Fx, nil), #{})
    ).

%% Add slot indices base..base+n-1 to a keep set.
xa_be_wasm_keep_range(Base, N, M) ->
    case (N =< 0) of
        true -> M;
        false -> xa_be_wasm_keep_range(al_wrap((Base + 1)), al_wrap((N - 1)), al_put(M, Base, true))
    end.

%% Move staged stage-slot values back into destinations.
xa_be_wasm_unstage(Dsts, J, Fx, Acc) ->
    case (Dsts =:= nil orelse Dsts =:= []) of
        true -> Acc;
        false ->
            xa_be_wasm_unstage(
                al_cdr(Dsts),
                al_wrap((J + 1)),
                Fx,
                xa_be_wasm_set(
                    xa_air_v_dst_name(al_car(Dsts)),
                    126,
                    Fx,
                    begin
                        _Th1 = Acc,
                        _Th2 = xa_obj_wasm_local_get(maps:get("tsb", Fx, nil), _Th1),
                        xa_obj_wasm_mem(41, 3, al_wrap((8 * al_wrap((maps:get("K", Fx, nil) + J)))), _Th2)
                    end
                )
            )
    end.

%% Lower conversion/bit ops with a single operand.
xa_be_wasm_emit_unary(Ins, Op, Fx, Mc, Acc) ->
    Args = xa_air_inst_args(Ins),
    Ty = xa_be_wasm_imm_type(Args),
    Src = case (Ty =:= nil orelse Ty =:= []) of
        true -> al_car(Args);
        false -> al_nth(1, Args)
    end,
    D = al_car(xa_air_inst_dsts(Ins)),
    Dn = xa_air_v_dst_name(D),
    Dt = xa_be_wasm_tyname(xa_air_v_dst_type(D)),
    Sty = xa_be_wasm_opty(Src, Fx),
    xa_be_wasm_str_case(
        Op,
        ("l.zext")(case (Sty =:= "b1") of
            true ->
                R = xa_be_wasm_op(Src, 127, nil, Fx, Mc, Acc),
                al_cons(xa_be_wasm_set(Dn, 126, Fx, al_cons(173, al_car(R))), al_cdr(R));
            false ->
                R_1 = xa_be_wasm_op(Src, 126, nil, Fx, Mc, Acc),
                Zm = xa_be_wasm_zmask(Sty),
                al_cons(xa_be_wasm_set(
            Dn,
            126,
            Fx,
            case (Zm =:= nil orelse Zm =:= []) of
                true -> al_car(R_1);
                false -> case (Zm == 4294967295) of
                    true -> [173 | al_cons(167, al_car(R_1))];
                    false -> al_cons(131, xa_obj_wasm_i64_const(Zm, al_car(R_1)))
                end
            end
        ), al_cdr(R_1))
        end),
        ("l.sext")(case (Sty =:= "b1") of
            true ->
                R_2 = xa_be_wasm_op(Src, 127, nil, Fx, Mc, xa_obj_wasm_i64_const(0, Acc)),
                al_cons(xa_be_wasm_set(Dn, 126, Fx, [125 | al_cons(173, al_car(R_2))]), al_cdr(R_2));
            false ->
                R_3 = xa_be_wasm_op(Src, 126, nil, Fx, Mc, Acc),
                al_cons(xa_be_wasm_set(Dn, 126, Fx, xa_be_wasm_wrap(Dt, xa_be_wasm_wrap(Sty, al_car(R_3)))), al_cdr(R_3))
        end),
        ("l.trunc")(case (Dt =:= "b1") of
            true ->
                R_4 = xa_be_wasm_op(Src, 126, nil, Fx, Mc, Acc),
                al_cons(xa_be_wasm_set(Dn, 127, Fx, al_cons(113, xa_obj_wasm_i32_const(1, al_cons(167, al_car(R_4))))), al_cdr(R_4));
            false ->
                R_5 = xa_be_wasm_op(Src, 126, nil, Fx, Mc, Acc),
                al_cons(xa_be_wasm_set(Dn, 126, Fx, xa_be_wasm_wrap(Dt, al_car(R_5))), al_cdr(R_5))
        end),
        ("l.bitcast")(begin
            Svt = xa_be_wasm_vt(Sty),
            Dvt = xa_be_wasm_vt(Dt),
            case ((xa_air_v_op_tag(Src) =:= 'imm-i') andalso (Dvt =:= 124)) of
                true -> al_cons(xa_be_wasm_set(Dn, 124, Fx, xa_obj_wasm_f64_const_bits(xa_air_v_op_arg1(Src), Acc)), Mc);
                false -> case ((xa_air_v_op_tag(Src) =:= 'imm-i') andalso (Dvt =:= 125)) of
                    true -> al_cons(xa_be_wasm_set(Dn, 125, Fx, xa_obj_wasm_f32_const_bits(xa_air_v_op_arg1(Src), Acc)), Mc);
                    false -> R_6 = xa_be_wasm_op(Src, Svt, nil, Fx, Mc, Acc),
                    A1 = case ((Svt =:= 125) andalso (Dvt =:= 126)) of
                        true -> [172 | al_cons(188, al_car(R_6))];
                        false -> case ((Svt =:= 126) andalso (Dvt =:= 125)) of
                            true -> [190 | al_cons(167, al_car(R_6))];
                            false -> xa_be_wasm_conv(Svt, Dvt, al_car(R_6))
                        end
                    end,
                    A2 = case ((Dvt =:= 126) andalso (Dt =:= "i32") andalso (not (Svt =:= 125))) of
                        true -> al_cons(196, A1);
                        false -> A1
                    end,
                    al_cons(xa_be_wasm_set(Dn, Dvt, Fx, A2), al_cdr(R_6))
                end
            end
        end),
        ("l.not")(case (Dt =:= "b1") of
            true ->
                R_7 = xa_be_wasm_op(Src, 127, nil, Fx, Mc, Acc),
                al_cons(xa_be_wasm_set(Dn, 127, Fx, al_cons(69, al_car(R_7))), al_cdr(R_7));
            false ->
                R_8 = xa_be_wasm_op(Src, 126, nil, Fx, Mc, Acc),
                al_cons(xa_be_wasm_set(
            Dn,
            126,
            Fx,
            xa_be_wasm_wrap(Dt, al_cons(133, xa_obj_wasm_i64_const(-1, al_car(R_8))))
        ), al_cdr(R_8))
        end),
        ("l.neg")(begin
            R_9 = xa_be_wasm_op(Src, 126, nil, Fx, Mc, xa_obj_wasm_i64_const(0, Acc)),
            al_cons(xa_be_wasm_set(Dn, 126, Fx, xa_be_wasm_wrap(Dt, al_cons(125, al_car(R_9)))), al_cdr(R_9))
        end),
        ("l.clz")(begin
            R_10 = xa_be_wasm_op(Src, 126, nil, Fx, Mc, Acc),
            al_cons(xa_be_wasm_set(Dn, 126, Fx, al_cons(121, al_car(R_10))), al_cdr(R_10))
        end),
        ("l.ctz")(begin
            R_11 = xa_be_wasm_op(Src, 126, nil, Fx, Mc, Acc),
            al_cons(xa_be_wasm_set(Dn, 126, Fx, al_cons(122, al_car(R_11))), al_cdr(R_11))
        end),
        ("l.popcnt")(begin
            R_12 = xa_be_wasm_op(Src, 126, nil, Fx, Mc, Acc),
            Zm_1 = xa_be_wasm_zmask(Dt),
            A1_1 = case (Zm_1 =:= nil orelse Zm_1 =:= []) of
                true -> al_car(R_12);
                false -> al_cons(131, xa_obj_wasm_i64_const(Zm_1, al_car(R_12)))
            end,
            al_cons(xa_be_wasm_set(Dn, 126, Fx, al_cons(123, A1_1)), al_cdr(R_12))
        end),
        ("l.bswap")(begin
            R_13 = xa_be_wasm_op(Src, 126, nil, Fx, Mc, Acc),
            A1_2 = xa_obj_wasm_call(al_nth(0, xa_be_wasm_fn_info("rt_wasm_bswap64", Mc)), al_car(R_13)),
            A2_1 = xa_be_wasm_str_case(
                Dt,
                ("i8")(al_cons(194, al_car(R_13))),
                ("i16")([195 | al_cons(135, xa_obj_wasm_i64_const(48, A1_2))]),
                ("i32")([196 | al_cons(135, xa_obj_wasm_i64_const(32, A1_2))]),
                else_(A1_2)
            ),
            al_cons(xa_be_wasm_set(Dn, 126, Fx, A2_1), al_cdr(R_13))
        end),
        ("l.fsqrt")(begin
            F32p = (Dt =:= "f32"),
            R_14 = xa_be_wasm_op(
                Src,
                case al_truthy(F32p) of
                    true -> 125;
                    false -> 124
                end,
                nil,
                Fx,
                Mc,
                Acc
            ),
            al_cons(xa_be_wasm_set(
            Dn,
            case al_truthy(F32p) of
                true -> 125;
                false -> 124
            end,
            Fx,
            al_cons(case al_truthy(F32p) of
                true -> 145;
                false -> 159
            end, al_car(R_14))
        ), al_cdr(R_14))
        end),
        ("l.cvt.i64.f64")(begin
            Sinfo = xa_be_wasm_fn_info("__wasm_f64_to_i64", Mc),
            R_15 = xa_be_wasm_op(Src, 124, nil, Fx, Mc, Acc),
            case (not (Sinfo =:= nil orelse Sinfo =:= [])) of
                true -> al_cons(xa_be_wasm_set(Dn, 126, Fx, xa_obj_wasm_call(al_nth(0, Sinfo), al_car(R_15))), al_cdr(R_15));
                false ->
                    Tf = maps:get("tf", Fx, nil),
                    A1_3 = xa_be_wasm_asm(
                        al_car(R_15),
                        ltee(Tf),
                        lget(Tf),
                        Op(97),
                        lget(Tf),
                        f64b(-4332462841530417152),
                        Op(102),
                        Op(113),
                        lget(Tf),
                        f64b(4890909195324358656),
                        Op(99),
                        Op(113),
                        nil,
                        lget(Tf),
                        Op(176),
                        else_(),
                        i64(-9223372036854775808),
                        end_()
                    ),
                    al_cons(xa_be_wasm_set(Dn, 126, Fx, A1_3), al_cdr(R_15))
            end
        end),
        ("l.cvt.f64.i64")(begin
            F32p_1 = (Dt =:= "f32"),
            R_16 = xa_be_wasm_op(Src, 126, nil, Fx, Mc, Acc),
            al_cons(xa_be_wasm_set(
            Dn,
            case al_truthy(F32p_1) of
                true -> 125;
                false -> 124
            end,
            Fx,
            al_cons(case al_truthy(F32p_1) of
                true -> 180;
                false -> 185
            end, al_car(R_16))
        ), al_cdr(R_16))
        end),
        ("l.cvt.f32.f64")(begin
            R_17 = xa_be_wasm_op(Src, 124, nil, Fx, Mc, Acc),
            al_cons(xa_be_wasm_set(Dn, 125, Fx, al_cons(182, al_car(R_17))), al_cdr(R_17))
        end),
        ("l.cvt.f64.f32")(begin
            R_18 = xa_be_wasm_op(Src, 125, nil, Fx, Mc, Acc),
            al_cons(xa_be_wasm_set(Dn, 124, Fx, al_cons(187, al_car(R_18))), al_cdr(R_18))
        end),
        else_(error(("unsupported on wasm32: " ++ Op)))
    ).

%% Lower l.rotr32 x k (32-bit rotate; sign-extended for i32 destinations, zero-extended otherwise).
xa_be_wasm_emit_rotr32(Ins, Fx, Mc, Acc) ->
    Args = xa_air_inst_args(Ins),
    D = al_car(xa_air_inst_dsts(Ins)),
    R0 = xa_be_wasm_op(al_nth(0, Args), 127, nil, Fx, Mc, Acc),
    R1 = xa_be_wasm_op(al_nth(1, Args), 127, nil, Fx, al_cdr(R0), al_car(R0)),
    A2 = [case (xa_be_wasm_tyname(xa_air_v_dst_type(D)) =:= "i32") of
    true -> 172;
    false -> 173
end | al_cons(120, al_car(R1))],
    al_cons(xa_be_wasm_set(xa_air_v_dst_name(D), 126, Fx, A2), al_cdr(R1)).

%% Lower l.select c a b with numeric wasm `select`.
xa_be_wasm_emit_select(Ins, Fx, Mc, Acc) ->
    Args = xa_air_inst_args(Ins),
    D = al_car(xa_air_inst_dsts(Ins)),
    Dn = xa_air_v_dst_name(D),
    Vt = xa_be_wasm_lvt(Dn, Fx),
    R0 = xa_be_wasm_op(al_nth(1, Args), Vt, nil, Fx, Mc, Acc),
    R1 = xa_be_wasm_op(al_nth(2, Args), Vt, nil, Fx, al_cdr(R0), al_car(R0)),
    R2 = xa_be_wasm_op(al_nth(0, Args), 127, nil, Fx, al_cdr(R1), al_car(R1)),
    al_cons(xa_be_wasm_set(Dn, Vt, Fx, xa_obj_wasm_select(al_car(R2))), al_cdr(R2)).

%% Lower l.sym.addr: function symbols become closure-thunk table slots, data symbols their linear address.
xa_be_wasm_emit_sym_addr(Ins, Fx, Mc, Acc) ->
    Lbl = al_str(xa_air_v_op_arg1(al_car(xa_air_inst_args(Ins)))),
    Dn = xa_air_v_dst_name(al_car(xa_air_inst_dsts(Ins))),
    Fnm = xa_be_wasm_code_lbl_name(Lbl, Mc),
    case (Fnm =:= nil orelse Fnm =:= []) of
        true -> al_cons(xa_be_wasm_set(Dn, 126, Fx, xa_be_wasm_addr64(Lbl, 0, Acc)), Mc);
        false -> al_cons(xa_be_wasm_set(Dn, 126, Fx, al_cons([tslot, Fnm], Acc)), Mc)
    end.

%% Lower a call to the named intrinsic with no operands, storing an i64 result into the first destination.
xa_be_wasm_emit_nullary_call(Ins, Nm, Pre, Fx, Mc, Acc) ->
    A1 = xa_obj_wasm_call(al_nth(0, xa_be_wasm_fn_info(Nm, Mc)), xa_be_wasm_acc_append(Pre, Acc)),
    Dsts = xa_air_inst_dsts(Ins),
    al_cons(case (is_list(Dsts) andalso Dsts =/= []) of
    true -> xa_be_wasm_set(xa_air_v_dst_name(al_car(Dsts)), 126, Fx, A1);
    false -> xa_obj_wasm_drop(A1)
end, Mc).

%% Main per-instruction AIR-L -> wasm lowering dispatcher (every opcode lowered or rejected explicitly).
xa_be_wasm_lower_inst(Ins, Bi, Ii, Fx, Mc, Acc) ->
    Op = al_str(xa_air_inst_op(Ins)),
    Args = xa_air_inst_args(Ins),
    Dsts = xa_air_inst_dsts(Ins),
    D0 = case (is_list(Dsts) andalso Dsts =/= []) of
        true -> xa_air_v_dst_name(al_car(Dsts));
        false -> nil
    end,
    xa_be_wasm_str_case(
        Op,
        ("h.const")(case (not al_null(xa_be_wasm_kconst_of(D0, Fx))) of
            true -> al_cons(Acc, Mc);
            false ->
                R = xa_be_wasm_op(al_car(Args), xa_be_wasm_lvt(D0, Fx), true, Fx, Mc, Acc),
                al_cons(xa_be_wasm_set(D0, xa_be_wasm_lvt(D0, Fx), Fx, al_car(R)), al_cdr(R))
        end),
        (("l.add")("l.ptr.add"))(xa_be_wasm_alu(Ins, 124, 106, Fx, Mc, Acc)),
        ("l.sub")(xa_be_wasm_alu(Ins, 125, 107, Fx, Mc, Acc)),
        ("l.mul")(xa_be_wasm_alu(Ins, 126, 108, Fx, Mc, Acc)),
        ("l.and")(xa_be_wasm_alu(Ins, 131, 113, Fx, Mc, Acc)),
        ("l.or")(xa_be_wasm_alu(Ins, 132, 114, Fx, Mc, Acc)),
        ("l.xor")(xa_be_wasm_alu(Ins, 133, 115, Fx, Mc, Acc)),
        ("l.eq")(xa_be_wasm_cmp(Ins, 81, 70, Fx, Mc, Acc)),
        ("l.ne")(xa_be_wasm_cmp(Ins, 82, 71, Fx, Mc, Acc)),
        ("l.lt")(xa_be_wasm_cmp(Ins, 83, 72, Fx, Mc, Acc)),
        ("l.le")(xa_be_wasm_cmp(Ins, 87, 76, Fx, Mc, Acc)),
        ("l.gt")(xa_be_wasm_cmp(Ins, 85, 74, Fx, Mc, Acc)),
        ("l.ge")(xa_be_wasm_cmp(Ins, 89, 78, Fx, Mc, Acc)),
        ("l.ult")(xa_be_wasm_cmp(Ins, 84, 73, Fx, Mc, Acc)),
        ("l.ule")(xa_be_wasm_cmp(Ins, 88, 77, Fx, Mc, Acc)),
        ("l.ugt")(xa_be_wasm_cmp(Ins, 86, 75, Fx, Mc, Acc)),
        ("l.uge")(xa_be_wasm_cmp(Ins, 90, 79, Fx, Mc, Acc)),
        ("l.shl")(xa_be_wasm_shift(Ins, "shl", Fx, Mc, Acc)),
        ("l.shr")(xa_be_wasm_shift(Ins, "shr", Fx, Mc, Acc)),
        ("l.sar")(xa_be_wasm_shift(Ins, "sar", Fx, Mc, Acc)),
        ("l.add.ovf")(xa_be_wasm_ovf(Ins, "add", Fx, Mc, Acc)),
        ("l.sub.ovf")(xa_be_wasm_ovf(Ins, "sub", Fx, Mc, Acc)),
        ("l.mul.ovf")(xa_be_wasm_mul_ovf(Ins, Fx, Mc, Acc)),
        ("l.add.c")(xa_be_wasm_ovf(Ins, "addc", Fx, Mc, Acc)),
        ("l.sub.c")(xa_be_wasm_ovf(Ins, "subc", Fx, Mc, Acc)),
        ("l.sdiv")(xa_be_wasm_divrem(Ins, "sdiv", Fx, Mc, Acc)),
        ("l.udiv")(xa_be_wasm_divrem(Ins, "udiv", Fx, Mc, Acc)),
        ("l.srem")(xa_be_wasm_divrem(Ins, "srem", Fx, Mc, Acc)),
        ("l.urem")(xa_be_wasm_divrem(Ins, "urem", Fx, Mc, Acc)),
        (("l.mulh")("l.umulh"))(begin
            R_1 = xa_be_wasm_op2(Args, 126, Fx, Mc, Acc),
            al_cons(xa_be_wasm_set(
            D0,
            126,
            Fx,
            xa_obj_wasm_call(
                al_nth(0, xa_be_wasm_fn_info(
                    case (Op =:= "l.mulh") of
                        true -> "rt_wasm_mulh";
                        false -> "rt_wasm_umulh"
                    end,
                    Mc
                )),
                al_car(R_1)
            )
        ), al_cdr(R_1))
        end),
        ("l.select")(xa_be_wasm_emit_select(Ins, Fx, Mc, Acc)),
        (("l.val.bits")("l.ptr.to.i64", "l.i64.to.ptr", "l.val.from.i64", "h.refine"))(xa_be_wasm_move(Ins, Fx, Mc, Acc)),
        ("l.fix.word")(case (not al_null(xa_air_v_get_attr(xa_air_inst_attrs(Ins), "tag0"))) of
            true -> xa_be_wasm_move(Ins, Fx, Mc, Acc);
            false ->
                R_2 = xa_be_wasm_op(al_car(Args), 126, nil, Fx, Mc, Acc),
                al_cons(xa_be_wasm_set(D0, 126, Fx, al_cons(131, xa_obj_wasm_i64_const(-8, al_car(R_2)))), al_cdr(R_2))
        end),
        ("l.tag")(begin
            R_3 = xa_be_wasm_op(al_car(Args), 126, nil, Fx, Mc, Acc),
            al_cons(xa_be_wasm_set(
            D0,
            126,
            Fx,
            al_cons(124, xa_obj_wasm_i64_const(xa_air_v_op_arg1(al_nth(1, Args)), al_car(R_3)))
        ), al_cdr(R_3))
        end),
        ("l.addr")(begin
            R_4 = xa_be_wasm_op(al_car(Args), 126, nil, Fx, Mc, Acc),
            al_cons(xa_be_wasm_set(D0, 126, Fx, al_cons(131, xa_obj_wasm_i64_const(-8, al_car(R_4)))), al_cdr(R_4))
        end),
        (("l.load")("l.load.imm", "l.load.acq", "l.load.sc"))(xa_be_wasm_emit_load_opt(Ins, Bi, Ii, Fx, Mc, Acc)),
        (("l.store")("l.store.rel", "l.store.sc"))(xa_be_wasm_emit_store_opt(Ins, Bi, Ii, Fx, Mc, Acc)),
        ("l.loadx")(xa_be_wasm_emit_loadx_opt(Ins, Bi, Ii, Fx, Mc, Acc)),
        ("l.storex")(xa_be_wasm_emit_storex_opt(Ins, Bi, Ii, Fx, Mc, Acc)),
        ("l.store.wb")(xa_be_wasm_emit_store_wb(Ins, Fx, Mc, Acc)),
        ("l.alloc")(xa_be_wasm_emit_alloc(Ins, Bi, Ii, Fx, Mc, Acc)),
        ("l.alloc.fill")(xa_be_wasm_emit_alloc_fill(Ins, Bi, Ii, Fx, Mc, Acc)),
        ("l.alloca")(begin
            Off = maps:get(D0, maps:get("alloca", Fx, nil), nil),
            al_cons(xa_be_wasm_set(
            D0,
            126,
            Fx,
            case (Off == 0) of
                true -> xa_be_wasm_asm(Acc, lget(maps:get("tlow", Fx, nil)), Op(173));
                false -> xa_be_wasm_asm(Acc, lget(maps:get("tlow", Fx, nil)), Op(173), i64(Off), Op(124))
            end
        ), Mc)
        end),
        ("l.hp.get")(al_cons(xa_be_wasm_set(D0, 126, Fx, xa_obj_wasm_global_get(xa_be_wasm_g_hp(), Acc)), Mc)),
        ("l.hl.get")(al_cons(xa_be_wasm_set(D0, 126, Fx, xa_obj_wasm_global_get(xa_be_wasm_g_hl(), Acc)), Mc)),
        ("l.fp.get")(al_cons(xa_be_wasm_set(D0, 126, Fx, xa_obj_wasm_global_get(xa_be_wasm_g_fp(), Acc)), Mc)),
        ("l.clo.self")(al_cons(xa_be_wasm_set(D0, 126, Fx, xa_obj_wasm_global_get(xa_be_wasm_g_clo(), Acc)), Mc)),
        ("l.hp.set")(begin
            R_5 = xa_be_wasm_op(al_car(Args), 126, nil, Fx, Mc, Acc),
            al_cons(xa_obj_wasm_global_set(xa_be_wasm_g_hp(), al_car(R_5)), al_cdr(R_5))
        end),
        ("l.hl.set")(begin
            R_6 = xa_be_wasm_op(al_car(Args), 126, nil, Fx, Mc, Acc),
            al_cons(xa_obj_wasm_global_set(xa_be_wasm_g_hl(), al_car(R_6)), al_cdr(R_6))
        end),
        ("l.sym.addr")(xa_be_wasm_emit_sym_addr(Ins, Fx, Mc, Acc)),
        ("l.tc.load")(xa_be_wasm_emit_tc_load(Ins, Fx, Mc, Acc)),
        ("l.tc.store")(xa_be_wasm_emit_tc_store(Ins, Fx, Mc, Acc)),
        ("l.memcpy")(xa_be_wasm_emit_mem_bulk(Ins, true, Fx, Mc, Acc)),
        ("l.memset")(xa_be_wasm_emit_mem_bulk(Ins, nil, Fx, Mc, Acc)),
        ("l.cas")(xa_be_wasm_emit_atomic(Ins, "cas", Fx, Mc, Acc)),
        ("l.xadd")(xa_be_wasm_emit_atomic(Ins, "xadd", Fx, Mc, Acc)),
        ("l.xchg")(xa_be_wasm_emit_atomic(Ins, "xchg", Fx, Mc, Acc)),
        ("l.fadd")(xa_be_wasm_fbin(Ins, 160, 146, Fx, Mc, Acc)),
        ("l.fsub")(xa_be_wasm_fbin(Ins, 161, 147, Fx, Mc, Acc)),
        ("l.fmul")(xa_be_wasm_fbin(Ins, 162, 148, Fx, Mc, Acc)),
        ("l.fdiv")(xa_be_wasm_fbin(Ins, 163, 149, Fx, Mc, Acc)),
        ("l.fma")(xa_be_wasm_emit_fma(Ins, nil, Fx, Mc, Acc)),
        ("l.fmsub")(xa_be_wasm_emit_fma(Ins, true, Fx, Mc, Acc)),
        ("l.f16.widen")(xa_be_wasm_emit_f16(Ins, true, Fx, Mc, Acc)),
        ("l.f16.narrow")(xa_be_wasm_emit_f16(Ins, nil, Fx, Mc, Acc)),
        ("l.fcmp")(xa_be_wasm_fcmp(Ins, Fx, Mc, Acc)),
        (("l.fmin")("l.fmax"))(xa_be_wasm_fminmax(Ins, Fx, Mc, Acc)),
        (("l.zext")("l.sext", "l.trunc", "l.bitcast", "l.not", "l.neg", "l.clz", "l.ctz", "l.popcnt", "l.bswap", "l.fsqrt", "l.cvt.i64.f64", "l.cvt.f64.i64", "l.cvt.f32.f64", "l.cvt.f64.f32"))(xa_be_wasm_emit_unary(Ins, Op, Fx, Mc, Acc)),
        ("l.rotr32")(xa_be_wasm_emit_rotr32(Ins, Fx, Mc, Acc)),
        ("l.cycles")(xa_be_wasm_emit_nullary_call(Ins, "rt_wasm_clock_ns", xa_obj_wasm_i64_const(1, nil), Fx, Mc, Acc)),
        ("l.cpu.has")(al_cons(xa_be_wasm_set(D0, 126, Fx, xa_obj_wasm_i64_const(0, Acc)), Mc)),
        ("l.fence")(case al_truthy(xa_air_v_io_fence_ord(Args, xa_air_inst_attrs(Ins))) of
            true -> error("unsupported on wasm32: native hardware I/O fence");
            false -> al_cons(Acc, Mc)
        end),
        (("l.spin-hint")("l.icache.flush", "v.zeroupper"))(al_cons(Acc, Mc)),
        ("l.sys")(xa_be_wasm_emit_sys(Ins, Bi, Ii, Fx, Mc, Acc)),
        (("call")("call.u", "call.rt"))(xa_be_wasm_emit_call(Ins, Bi, Ii, Fx, Mc, Acc)),
        (("call.clo")("h.mv.call"))(xa_be_wasm_emit_call_clo(Ins, Bi, Ii, Fx, Mc, Acc)),
        (("call.ext")("call.ext.raw"))(xa_be_wasm_emit_call_ext(Ins, Bi, Ii, Fx, Mc, Acc)),
        ("h.clo.new")(xa_be_wasm_emit_clo_new(Ins, Bi, Ii, Fx, Mc, Acc)),
        ("h.arena.enter")(begin
            Xs = xa_be_wasm_across(Bi, Ii, Fx),
            al_cons(xa_be_wasm_asm(
            Acc,
            xa_be_wasm_spill(xa_be_wasm_unsynced(Bi, Ii, Xs, Fx), Fx),
            call(al_nth(0, xa_be_wasm_fn_info("rt_arena_enter", Mc))),
            xa_be_wasm_reload(Xs, Fx)
        ), Mc)
        end),
        ("h.arena.exit")(xa_be_wasm_emit_arena_exit(Ins, Bi, Ii, Fx, Mc, Acc)),
        (("v.add")("v.sub", "v.mul", "v.div", "v.min", "v.max", "v.and", "v.or", "v.xor", "v.cmpeq", "v.cmpgt"))(xa_be_wasm_emit_vbin(Ins, Op, Fx, Mc, Acc)),
        ("v.sqrt")(xa_be_wasm_emit_vsqrt(Ins, Fx, Mc, Acc)),
        ("v.fma")(xa_be_wasm_emit_vfma(Ins, Fx, Mc, Acc)),
        ("v.f16.widen")(xa_be_wasm_emit_vf16(Ins, true, Fx, Mc, Acc)),
        ("v.f16.narrow")(xa_be_wasm_emit_vf16(Ins, nil, Fx, Mc, Acc)),
        ("v.sdot")(xa_be_wasm_emit_vsdot(Ins, Fx, Mc, Acc)),
        ("v.broadcast")(xa_be_wasm_emit_vbcast(Ins, Fx, Mc, Acc)),
        ("v.extract")(xa_be_wasm_emit_vextract(Ins, Fx, Mc, Acc)),
        ("v.movemask")(xa_be_wasm_emit_vmovemask(Ins, Fx, Mc, Acc)),
        ("v.widen")(xa_be_wasm_emit_vwiden(Ins, Fx, Mc, Acc)),
        ("v.reduce")(xa_be_wasm_emit_vreduce(Ins, Fx, Mc, Acc)),
        ("v.load")(begin
            _Vi = xa_be_wasm_vinfo(xa_air_v_dst_type(al_car(Dsts))),
            R_7 = xa_be_wasm_vmem_addr(al_nth(1, Args), al_nth(2, Args), Fx, Mc, Acc),
            al_cons(xa_be_wasm_set(D0, 123, Fx, xa_be_wasm_load_ty_o("vec", al_nth(2, R_7), al_car(R_7))), al_nth(1, R_7))
        end),
        ("v.store")(begin
            _Vi_1 = xa_be_wasm_vinfo(xa_be_wasm_vop_ty(al_nth(3, Args), Fx)),
            R0 = xa_be_wasm_vmem_addr(al_nth(1, Args), al_nth(2, Args), Fx, Mc, Acc),
            R1 = xa_be_wasm_op(al_nth(3, Args), 123, nil, Fx, al_nth(1, R0), al_car(R0)),
            al_cons(xa_be_wasm_store_ty_o("vec", al_nth(2, R0), al_car(R1)), al_cdr(R1))
        end),
        else_(error(("unsupported on wasm32: AIR-L op " ++ Op)))
    ).

%% Wasm valtype of an FFI scalar type at the host boundary (i64/u64/int -> i64, f64, f32, else i32).
xa_be_wasm_ffi_vt(Ty) ->
    S = al_str(Ty),
    case ((S =:= "i64") orelse (S =:= "u64") orelse (S =:= "int")) of
        true -> 126;
        false -> case (S =:= "f64") of
            true -> 124;
            false -> case (S =:= "f32") of
                true -> 125;
                false -> 127
            end
        end
    end.

%% Lower call.ext / call.ext.raw to a declared extern-c host import (fail closed for any other symbol). The import runs
%% inside a host import record, so an export the host re-enters can roll back to this call site and the caller resumes
%% on its own shadow frame and arena state even if the host caught a trap of a nested export.
xa_be_wasm_emit_call_ext(Ins, Bi, Ii, Fx, Mc, Acc) ->
    Args = xa_air_inst_args(Ins),
    Sym = al_str(xa_air_v_op_arg1(al_car(Args))),
    Imp = maps:get(Sym, maps:get("imports", Mc, nil), nil),
    case (Imp =:= nil orelse Imp =:= []) of
        true -> error(("unsupported on wasm32: call.ext " ++ Sym ++ " (only declared extern-c host imports are callable)"));
        false ->
            Cargs = al_cdr(al_cdr(Args)),
            Pvts = al_nth(1, Imp),
            Xs = xa_be_wasm_across(Bi, Ii, Fx),
            A0 = xa_be_wasm_spill(xa_be_wasm_unsynced(Bi, Ii, Xs, Fx), Fx, Acc),
            R = xa_be_wasm_ext_args(Cargs, Pvts, Fx, Mc, A0),
            A1 = begin
                _Th1 = al_car(R),
                _Th2 = xa_be_wasm_host_enter(Fx, Mc, _Th1),
                _Th3 = xa_obj_wasm_call(al_nth(0, Imp), _Th2),
                xa_obj_wasm_call(xa_be_wasm_fidx("rt_wasm_host_return", Mc), _Th3)
            end,
            Rvt = al_nth(2, Imp),
            Dsts = xa_air_inst_dsts(Ins),
            A2 = case (Dsts =:= nil orelse Dsts =:= []) of
                true -> case (Rvt =:= nil orelse Rvt =:= []) of
                    true -> A1;
                    false -> xa_obj_wasm_drop(A1)
                end;
                false -> case (Rvt =:= nil orelse Rvt =:= []) of
                    true -> xa_be_wasm_set(xa_air_v_dst_name(al_car(Dsts)), 126, Fx, xa_obj_wasm_i64_const(0, A1));
                    false -> case (Rvt =:= 127) of
                        true -> xa_be_wasm_set(
                            xa_air_v_dst_name(al_car(Dsts)),
                            126,
                            Fx,
                            al_cons(case al_truthy(al_nth(3, Imp)) of
                                true -> 172;
                                false -> 173
                            end, A1)
                        );
                        false -> xa_be_wasm_set(xa_air_v_dst_name(al_car(Dsts)), Rvt, Fx, A1)
                    end
                end
            end,
            al_cons(xa_be_wasm_reload(Xs, Fx, A2), al_cdr(R))
    end.

%% Push extern-call arguments converted to their host valtypes (i64 raw words wrap to i32 where needed).
xa_be_wasm_ext_args(Ops, Vts, Fx, Mc, Acc) ->
    case ((Ops =:= nil orelse Ops =:= []) orelse (Vts =:= nil orelse Vts =:= [])) of
        true -> al_cons(Acc, Mc);
        false -> R = xa_be_wasm_op(
            al_car(Ops),
            case (al_car(Vts) =:= 127) of
                true -> 126;
                false -> al_car(Vts)
            end,
            nil,
            Fx,
            Mc,
            Acc
        ),
        xa_be_wasm_ext_args(
            al_cdr(Ops),
            al_cdr(Vts),
            Fx,
            al_cdr(R),
            case (al_car(Vts) =:= 127) of
                true -> al_cons(167, al_car(R));
                false -> al_car(R)
            end
        )
    end.

%% Push a host import record ({previous record, $fp, arena depth, FFI cleanup head, c-str scratch top, $act}) below
%% $ssp, publish it as $imp_rec and clear the in-wasm flag for the host call; the call arguments stay on the operand
%% stack. A record that would reach the 64 KiB red zone raises the recoverable Stack overflow error instead.
%% rt_wasm_host_return pops the record once the import returns.
xa_be_wasm_host_enter(Fx, Mc, Acc) ->
    Ta = maps:get("ta", Fx, nil),
    xa_be_wasm_asm(
        Acc,
        gget(xa_be_wasm_g_ssp()),
        i64(xa_be_wasm_host_rec_size()),
        op(125),
        ltee(Ta),
        i64(xa_be_wasm_shadow_soft()),
        op(83),
        trap_if("rt_sb_stack_err", Mc),
        lget(Ta),
        gset(xa_be_wasm_g_ssp()),
        lget(Ta),
        op(167),
        gget(xa_be_wasm_g_imp_rec()),
        mem(55, 3, 0),
        lget(Ta),
        op(167),
        gget(xa_be_wasm_g_fp()),
        mem(55, 3, 8),
        lget(Ta),
        op(167),
        i32(xa_be_wasm_tc_arena_depth()),
        mem(41, 3, 0),
        mem(55, 3, 16),
        lget(Ta),
        op(167),
        i32(xa_be_wasm_tc_ffi_top()),
        mem(41, 3, 0),
        mem(55, 3, 24),
        lget(Ta),
        op(167),
        i32(xa_be_wasm_tc_cstr_top()),
        mem(41, 3, 0),
        mem(55, 3, 32),
        lget(Ta),
        op(167),
        gget(xa_be_wasm_g_act()),
        op(173),
        mem(55, 3, 40),
        lget(Ta),
        gset(xa_be_wasm_g_imp_rec()),
        i32(0),
        gset(xa_be_wasm_g_act())
    ).

%% True when outlined shadow-frame prologue/epilogue helpers may be emitted strictly as a matched pair.
%% Disabled for functions with catch/try handlers (`has-hnd`) so `$fp`/`tprev` always use local-based restoration.
xa_be_wasm_outlined_frame_p(Fx, Mc) ->
    Ng = maps:get("noguard", Fx, nil),
    ((not al_truthy(maps:get("has-hnd", Fx, nil))) andalso
        (not al_null(xa_be_wasm_fn_info("__wasm_epi", Mc))) andalso
        (not al_null(xa_be_wasm_fn_info("__wasm_epi1", Mc))) andalso
        (not al_null(xa_be_wasm_fn_info(
            case al_truthy(Ng) of
                true -> "__wasm_pro_ng";
                false -> "__wasm_pro"
            end,
            Mc
        ))) andalso
        (not al_null(xa_be_wasm_fn_info(
            case al_truthy(Ng) of
                true -> "__wasm_pro0_ng";
                false -> "__wasm_pro0"
            end,
            Mc
        )))).

%% Emit the frame epilogue (restore $fp and $ssp from [$fp] and $fp + 8 via `__wasm_epi`, paired with `__wasm_pro*`).
xa_be_wasm_epi(Fx, Mc, Acc) ->
    case (not al_truthy(maps:get("framed", Fx, nil))) of
        true -> Acc;
        false -> case al_truthy(xa_be_wasm_outlined_frame_p(Fx, Mc)) of
            true -> xa_obj_wasm_call(al_nth(0, xa_be_wasm_fn_info("__wasm_epi", Mc)), Acc);
            false -> xa_be_wasm_asm(
                Acc,
                lget(maps:get("tprev", Fx, nil)),
                gset(xa_be_wasm_g_fp()),
                lget(maps:get("tsb", Fx, nil)),
                op(173),
                i64(al_wrap((8 * al_wrap((maps:get("N", Fx, nil) + 2))))),
                op(124),
                gset(xa_be_wasm_g_ssp())
            )
        end
    end.

%% Emit the frame prologue via outlined `__wasm_pro0` (strictly N=0, R=0, tot=16) or `__wasm_pro`, paired with epilogue.
xa_be_wasm_pro(Fx, Mc, Acc) ->
    case (not al_truthy(maps:get("framed", Fx, nil))) of
        true -> Acc;
        false ->
            N = maps:get("N", Fx, nil),
            Rb = maps:get("R", Fx, nil),
            Tot = al_wrap((al_wrap((8 * al_wrap((N + 2)))) + Rb)),
            Ng = maps:get("noguard", Fx, nil),
            OutP = xa_be_wasm_outlined_frame_p(Fx, Mc),
            case (al_truthy(OutP) andalso (N =:= 0) andalso (Rb =:= 0)) of
                true -> _Chk = case (Tot =:= 16) of
                    true -> true;
                    false -> error("xa-be-wasm: __wasm_pro0 requires tot == 16")
                end,
                xa_obj_wasm_call(
                    al_nth(0, xa_be_wasm_fn_info(
                        case al_truthy(Ng) of
                            true -> "__wasm_pro0_ng";
                            false -> "__wasm_pro0"
                        end,
                        Mc
                    )),
                    Acc
                );
                false -> case (al_truthy(OutP) andalso
                    (N =:= 0) andalso
                    (al_len(maps:get("alloca", Fx, nil)) =:= 0) andalso
                    (not al_null(xa_be_wasm_fn_info(
                        case al_truthy(Ng) of
                            true -> "__wasm_pro_nat_ng";
                            false -> "__wasm_pro_nat"
                        end,
                        Mc
                    )))) of
                    true -> xa_be_wasm_asm(
                        Acc,
                        i32(Tot),
                        call(
                            al_nth(0, xa_be_wasm_fn_info(
                                case al_truthy(Ng) of
                                    true -> "__wasm_pro_nat_ng";
                                    false -> "__wasm_pro_nat"
                                end,
                                Mc
                            ))
                        )
                    );
                    false -> case al_truthy(OutP) of
                        true -> Pinfo = xa_be_wasm_fn_info(
                            case al_truthy(Ng) of
                                true -> "__wasm_pro_ng";
                                false -> "__wasm_pro"
                            end,
                            Mc
                        ),
                        A0 = xa_be_wasm_asm(Acc, i32(Tot), i32(Rb), i32(N), call(al_nth(0, Pinfo))),
                        case ((Rb > 0) andalso (al_len(maps:get("alloca", Fx, nil)) > 0)) of
                            true ->
                                xa_be_wasm_asm(
                                    A0,
                                    ltee(maps:get("tsb", Fx, nil)),
                                    i32(Rb),
                                    op(107),
                                    lset(maps:get("tlow", Fx, nil))
                                );
                            false -> xa_obj_wasm_local_set(maps:get("tsb", Fx, nil), A0)
                        end;
                        false -> Ta = maps:get("ta", Fx, nil),
                        Lim = case al_truthy(Ng) of
                            true -> xa_be_wasm_shadow_lo();
                            false -> xa_be_wasm_shadow_soft()
                        end,
                        Err = xa_be_wasm_fidx(
                            case al_truthy(Ng) of
                                true -> "rt_wasm_stack_trap";
                                false -> "rt_sb_stack_err"
                            end,
                            Mc
                        ),
                        A0_1 = xa_be_wasm_asm(
                            Acc,
                            gget(xa_be_wasm_g_ssp()),
                            i64(Tot),
                            op(125),
                            ltee(Ta),
                            i64(Lim),
                            op(83),
                            nil,
                            call(Err),
                            unreach(),
                            end_(),
                            lget(Ta),
                            op(167),
                            lset(maps:get("tlow", Fx, nil)),
                            lget(Ta),
                            i64(Rb),
                            op(124),
                            op(167),
                            lset(maps:get("tsb", Fx, nil)),
                            gget(xa_be_wasm_g_fp()),
                            lset(maps:get("tprev", Fx, nil)),
                            lget(maps:get("tsb", Fx, nil)),
                            lget(maps:get("tprev", Fx, nil)),
                            mem(55, 3, al_wrap((8 * al_wrap((N + 1))))),
                            lget(maps:get("tsb", Fx, nil)),
                            i64(N),
                            mem(55, 3, al_wrap((8 * N)))
                        ),
                        A1 = case (N > 0) of
                            true -> xa_be_wasm_asm(A0_1, lget(maps:get("tsb", Fx, nil)), i32(0), i32(al_wrap((8 * N))), mfill());
                            false -> A0_1
                        end,
                        _Th1 = A1,
                        _Th2 = xa_obj_wasm_local_get(maps:get("tsb", Fx, nil), _Th1),
                        _Th3 = xa_obj_wasm_op(173, _Th2),
                        _Th4 = xa_obj_wasm_i64_const(al_wrap((8 * al_wrap((N + 1)))), _Th3),
                        _Th5 = xa_obj_wasm_op(124, _Th4),
                        _Th6 = xa_obj_wasm_global_set(xa_be_wasm_g_fp(), _Th5),
                        _Th7 = xa_obj_wasm_local_get(Ta, _Th6),
                        xa_obj_wasm_global_set(xa_be_wasm_g_ssp(), _Th7)
                    end
                end
            end
    end.

%% Index of an edge target in the emitted block order.
xa_be_wasm_edge_idx(Bref, Fx) ->
    maps:get(xa_air_v_op_arg1(Bref), maps:get("bidx", Fx, nil), nil).

%% Number of structured labels already closed upon entering b.
xa_be_wasm_label_level(Fx, B) ->
    maps:get(B, maps:get("label-levels", Fx, nil), nil).

%% Translate a forward edge into its Wasm label depth, using `lstack` under structured CFG or failing closed.
xa_be_wasm_fwd_depth(Bi, J, D, Fx) ->
    Ls = maps:get("lstack", Fx, nil),
    case (not (Ls =:= nil orelse Ls =:= [])) of
        true -> xa_be_wasm_scfg_depth(blk, J, D, Ls);
        false ->
            Level = xa_be_wasm_label_level(Fx, J),
            case (Level =< xa_be_wasm_label_level(Fx, al_wrap((J - 1)))) of
                true -> error("xa-be-wasm: missing forward branch label");
                false -> al_wrap((al_wrap((al_wrap((Level - xa_be_wasm_label_level(Fx, Bi))) - 1)) + D))
            end
    end.

%% Emit just the parallel copy of an edge. The stack holds all arguments before any destination is written.
xa_be_wasm_edge_copy(Bref, J, Fx, Mc, Acc) ->
    Params = maps:get(J, maps:get("bparams", Fx, nil), nil),
    R = xa_be_wasm_edge_push(xa_air_v_op_arg2(Bref), Params, Fx, Mc, Acc),
    al_cons(xa_be_wasm_edge_pop(lists:reverse(Params), Fx, al_car(R)), al_cdr(R)).

%% Assign block-parameter locals and branch, omitting the jump on a top-level fallthrough.
xa_be_wasm_edge(Bref, Bi, D, Fx, Mc, Acc) ->
    J = xa_be_wasm_edge_idx(Bref, Fx),
    R = xa_be_wasm_edge_copy(Bref, J, Fx, Mc, Acc),
    A1 = al_car(R),
    al_cons(case ((J =:= al_wrap((Bi + 1))) andalso (D =:= 0)) of
    true -> A1;
    false -> case (J > Bi) of
        true -> xa_obj_wasm_br(xa_be_wasm_fwd_depth(Bi, J, D, Fx), A1);
        false -> xa_be_wasm_back_edge(Bi, J, D, Fx, A1)
    end
end, al_cdr(R)).

%% Jump back to the enclosing Wasm loop directly under structured CFG, or via `$tpc` dispatch for irreducible CFGs.
xa_be_wasm_back_edge(Bi, J, D, Fx, Acc) ->
    Ls = maps:get("lstack", Fx, nil),
    case (not (Ls =:= nil orelse Ls =:= [])) of
        true -> xa_obj_wasm_br(xa_be_wasm_scfg_depth(loop, J, D, Ls), Acc);
        false ->
            Route = maps:get("dispatch", Fx, nil),
            A1 = case (Route =:= nil orelse Route =:= []) of
                true -> Acc;
                false -> xa_obj_wasm_local_set(maps:get("tpc", Fx, nil), xa_obj_wasm_i32_const(maps:get(J, Route, nil), Acc))
            end,
            Depth = al_wrap((maps:get("nlabels", Fx, nil) - xa_be_wasm_label_level(Fx, Bi))),
            xa_obj_wasm_br(al_wrap((Depth + D)), A1)
    end.

%% Push edge arguments converted to the target parameters' valtypes.
xa_be_wasm_edge_push(Eargs, Params, Fx, Mc, Acc) ->
    case ((Eargs =:= nil orelse Eargs =:= []) andalso (Params =:= nil orelse Params =:= [])) of
        true -> al_cons(Acc, Mc);
        false -> case ((Eargs =:= nil orelse Eargs =:= []) orelse (Params =:= nil orelse Params =:= [])) of
            true -> error(("xa-be-wasm: block argument count mismatch in " ++ al_str(maps:get("name", Fx, nil))));
            false -> R = xa_be_wasm_op(al_car(Eargs), xa_be_wasm_lvt(al_car(Params), Fx), nil, Fx, Mc, Acc),
            xa_be_wasm_edge_push(al_cdr(Eargs), al_cdr(Params), Fx, al_cdr(R), al_car(R))
        end
    end.

%% Pop edge values into the target parameter locals or shadow slots (reverse order).
xa_be_wasm_edge_pop(Rparams, Fx, Acc) ->
    case (Rparams =:= nil orelse Rparams =:= []) of
        true -> Acc;
        false ->
            Nm = al_car(Rparams),
            Srm = maps:get("slot-res", Fx, nil),
            Sk = case (Srm =:= nil orelse Srm =:= []) of
                true -> nil;
                false -> maps:get(Nm, Srm, nil)
            end,
            case (not (Sk =:= nil orelse Sk =:= [])) of
                true ->
                    Ta = maps:get("ta", Fx, nil),
                    xa_be_wasm_edge_pop(
                        al_cdr(Rparams),
                        Fx,
                        begin
                            _Th1 = Acc,
                            _Th2 = xa_obj_wasm_local_set(Ta, _Th1),
                            _Th3 = xa_obj_wasm_local_get(maps:get("tsb", Fx, nil), _Th2),
                            _Th4 = xa_obj_wasm_local_get(Ta, _Th3),
                            xa_obj_wasm_mem(55, 3, al_wrap((8 * Sk)), _Th4)
                        end
                    );
                false -> xa_be_wasm_edge_pop(al_cdr(Rparams), Fx, xa_obj_wasm_local_set(xa_be_wasm_loc(Nm, Fx), Acc))
            end
    end.

%% A no-argument forward non-fallthrough edge (or structured back-edge) can branch on i32 directly via `br_if`.
xa_be_wasm_brif_p(Bref, Bi, Fx) ->
    J = xa_be_wasm_edge_idx(Bref, Fx),
    (al_null(xa_air_v_op_arg2(Bref)) andalso
        ((J > al_wrap((Bi + 1))) orelse ((not al_null(maps:get("lstack", Fx, nil))) andalso (J =< Bi)))).

%% Emit `br_if` to the compact label of a no-argument forward edge or structured loop header.
xa_be_wasm_brif(Bref, Bi, D, Fx, Acc) ->
    J = xa_be_wasm_edge_idx(Bref, Fx),
    case (J =< Bi) of
        true -> xa_obj_wasm_br_if(xa_be_wasm_scfg_depth(loop, J, D, maps:get("lstack", Fx, nil)), Acc);
        false -> xa_obj_wasm_br_if(xa_be_wasm_fwd_depth(Bi, J, D, Fx), Acc)
    end.

%% An edge to the next emitted block can fall through after assigning its arguments.
xa_be_wasm_fall_p(Bref, Bi, Fx) ->
    (xa_be_wasm_edge_idx(Bref, Fx) =:= al_wrap((Bi + 1))).

%% Emit a conditional arm, treating the immediate successor as fallthrough out of the `if`.
xa_be_wasm_br_arm(Bref, Bi, D, Fx, Mc, Acc) ->
    case al_truthy(xa_be_wasm_fall_p(Bref, Bi, Fx)) of
        true -> xa_be_wasm_edge_copy(Bref, al_wrap((Bi + 1)), Fx, Mc, Acc);
        false -> xa_be_wasm_edge(Bref, Bi, D, Fx, Mc, Acc)
    end.

%% Emit a top-level conditional terminator, folding negated treed comparisons directly into inverted opcodes.
xa_be_wasm_emit_br(Args, Bi, Fx, Mc, Acc) ->
    C0 = al_nth(0, Args),
    Bt = al_nth(1, Args),
    Bf = al_nth(2, Args),
    Tf = xa_be_wasm_fall_p(Bt, Bi, Fx),
    Ff = xa_be_wasm_fall_p(Bf, Bi, Fx),
    case al_truthy(xa_be_wasm_brif_p(Bt, Bi, Fx)) of
        true -> R0 = xa_be_wasm_push_br_cond(C0, nil, Fx, Mc, Acc),
        xa_be_wasm_edge(Bf, Bi, 0, Fx, al_cdr(R0), xa_be_wasm_brif(Bt, Bi, 0, Fx, al_car(R0)));
        false -> case al_truthy(xa_be_wasm_brif_p(Bf, Bi, Fx)) of
            true -> R0_1 = xa_be_wasm_push_br_cond(C0, true, Fx, Mc, Acc),
            xa_be_wasm_edge(Bt, Bi, 0, Fx, al_cdr(R0_1), xa_be_wasm_brif(Bf, Bi, 0, Fx, al_car(R0_1)));
            false -> case (al_truthy(Ff) andalso al_null(xa_air_v_op_arg2(Bf))) of
                true -> R0_2 = xa_be_wasm_push_br_cond(C0, nil, Fx, Mc, Acc),
                R1 = xa_be_wasm_br_arm(Bt, Bi, 1, Fx, al_cdr(R0_2), xa_obj_wasm_if(64, al_car(R0_2))),
                al_cons(xa_obj_wasm_end(al_car(R1)), al_cdr(R1));
                false -> case (al_truthy(Tf) andalso al_null(xa_air_v_op_arg2(Bt))) of
                    true -> R0_3 = xa_be_wasm_push_br_cond(C0, true, Fx, Mc, Acc),
                    R1_1 = xa_be_wasm_br_arm(Bf, Bi, 1, Fx, al_cdr(R0_3), xa_obj_wasm_if(64, al_car(R0_3))),
                    al_cons(xa_obj_wasm_end(al_car(R1_1)), al_cdr(R1_1));
                    false -> R0_4 = xa_be_wasm_push_br_cond(C0, nil, Fx, Mc, Acc),
                    R1_2 = xa_be_wasm_br_arm(Bt, Bi, 1, Fx, al_cdr(R0_4), xa_obj_wasm_if(64, al_car(R0_4))),
                    R2 = xa_be_wasm_br_arm(Bf, Bi, 1, Fx, al_cdr(R1_2), xa_obj_wasm_else(al_car(R1_2))),
                    A1 = xa_obj_wasm_end(al_car(R2)),
                    al_cons(case (al_truthy(Tf) orelse al_truthy(Ff)) of
    true -> A1;
    false -> xa_obj_wasm_unreachable(A1)
end, al_cdr(R2))
                end
            end
        end
    end.

%% Lower `ret vals`: primary result, extra results into $mv globals, $mvn, frame pop, return.
xa_be_wasm_emit_ret(Vals, Fx, Mc, Acc) ->
    Res = maps:get("res", Fx, nil),
    R0 = case (Res =:= nil orelse Res =:= []) of
        true -> al_cons(Acc, Mc);
        false -> case (Vals =:= nil orelse Vals =:= []) of
            true -> al_cons(xa_be_wasm_conv(126, al_car(Res), xa_obj_wasm_i64_const(7, Acc)), Mc);
            false -> xa_be_wasm_op(al_car(Vals), al_car(Res), nil, Fx, Mc, Acc)
        end
    end,
    R1 = xa_be_wasm_ret_extra(
        case (Vals =:= nil orelse Vals =:= []) of
            true -> nil;
            false -> al_cdr(Vals)
        end,
        1,
        Fx,
        al_cdr(R0),
        al_car(R0)
    ),
    Cnt = case (Vals =:= nil orelse Vals =:= []) of
        true -> 1;
        false -> xa_list_len(Vals)
    end,
    SkipMvn = ((Cnt =:= 1) andalso
        ((Res =:= nil orelse Res =:= []) orelse (al_car(Res) =:= 124) orelse (al_car(Res) =:= 125))),
    E1 = case (al_truthy(maps:get("framed", Fx, nil)) andalso
        (Cnt =:= 1) andalso
        (not al_truthy(SkipMvn)) andalso
        al_truthy(xa_be_wasm_outlined_frame_p(Fx, al_cdr(R1)))) of
        true -> xa_be_wasm_fn_info("__wasm_epi1", al_cdr(R1));
        false -> nil
    end,
    case (not (E1 =:= nil orelse E1 =:= [])) of
        true -> al_cons(xa_obj_wasm_return(xa_obj_wasm_call(al_nth(0, E1), al_car(R1))), al_cdr(R1));
        false -> case al_truthy(SkipMvn) of
            true -> al_cons(xa_obj_wasm_return(xa_be_wasm_epi(Fx, al_cdr(R1), al_car(R1))), al_cdr(R1));
            false -> al_cons(begin
    _Th1 = al_car(R1),
    _Th2 = xa_obj_wasm_i32_const(Cnt, _Th1),
    _Th3 = xa_obj_wasm_global_set(xa_be_wasm_g_mvn(), _Th2),
    _Th4 = xa_be_wasm_epi(Fx, al_cdr(R1), _Th3),
    xa_obj_wasm_return(_Th4)
end, al_cdr(R1))
        end
    end.

%% Store extra results into $mv_k (as raw 64-bit words).
xa_be_wasm_ret_extra(Vals, K, Fx, Mc, Acc) ->
    case ((Vals =:= nil orelse Vals =:= []) orelse (K > 7)) of
        true -> al_cons(Acc, Mc);
        false ->
            Vt = xa_be_wasm_vt(xa_be_wasm_opty(al_car(Vals), Fx)),
            R = xa_be_wasm_op(
                al_car(Vals),
                case (Vt =:= 124) of
                    true -> 124;
                    false -> 126
                end,
                nil,
                Fx,
                Mc,
                Acc
            ),
            A1 = xa_obj_wasm_global_set(
                xa_be_wasm_g_mv(K),
                case (Vt =:= 124) of
                    true -> al_cons(189, al_car(R));
                    false -> al_car(R)
                end
            ),
            xa_be_wasm_ret_extra(al_cdr(Vals), al_wrap((K + 1)), Fx, al_cdr(R), A1)
    end.

%% After a non-tail call left a primary result of valtype pvt, convert it to this function's result and return.
xa_be_wasm_ret_after_call(Pvt, Fx, Mc, Acc) ->
    Res = maps:get("res", Fx, nil),
    A1 = case (Res =:= nil orelse Res =:= []) of
        true -> case (Pvt =:= nil orelse Pvt =:= []) of
            true -> Acc;
            false -> xa_obj_wasm_drop(Acc)
        end;
        false -> case (Pvt =:= nil orelse Pvt =:= []) of
            true -> xa_be_wasm_conv(126, al_car(Res), xa_obj_wasm_i64_const(7, Acc));
            false -> xa_be_wasm_conv(Pvt, al_car(Res), Acc)
        end
    end,
    _Th1 = A1,
    _Th2 = xa_be_wasm_epi(Fx, Mc, _Th1),
    xa_obj_wasm_return(_Th2).

%% Retguard code for a tailcall attribute list (0 = MV truncation only, nil = none).
xa_be_wasm_retguard(Attrs) ->
    xa_be_a64_retguard_code(Attrs).

%% Tail call f: `return_call`, or `call` + `return` under --wasm-no-tail-call (hosts without the tail-call proposal).
xa_be_wasm_rcall(F, Mc, Acc) ->
    case al_truthy(xa_be_wasm_o(Mc, "no-tail-call")) of
        true -> xa_obj_wasm_return(xa_obj_wasm_call(F, Acc));
        false -> xa_obj_wasm_return_call(F, Acc)
    end.

%% Tail call through the closure table at type ty: `return_call_indirect`, or `call_indirect` + `return`.
xa_be_wasm_ricall(Ty, Mc, Acc) ->
    case al_truthy(xa_be_wasm_o(Mc, "no-tail-call")) of
        true -> xa_obj_wasm_return(xa_obj_wasm_call_indirect(Ty, Acc));
        false -> xa_obj_wasm_return_call_indirect(Ty, Acc)
    end.

%% Lower tailcall / tailcall.u: wasm `return_call` (call + return under --wasm-no-tail-call) when result types
%% match, else call + return.
xa_be_wasm_emit_tailcall(Tm, Fx, Mc, Acc) ->
    Args = xa_air_term_args(Tm),
    Nm = xa_air_v_callee_name(Args),
    Info = xa_be_wasm_fn_info(Nm, Mc),
    _ = case (Info =:= nil orelse Info =:= []) of
        true -> error(("unsupported on wasm32: tail call to unknown function " ++ al_str(Nm)));
        false -> true
    end,
    Res = maps:get("res", Fx, nil),
    Same = (Res =:= xa_be_wasm_info_rvts(Info)),
    Tg = xa_be_wasm_retguard(xa_air_term_attrs(Tm)),
    case (al_truthy(Same) andalso
        (Tg =:= nil orelse Tg =:= []) andalso
        (not al_truthy(xa_be_wasm_variadic_p(Nm, Mc)))) of
        true ->
            R = xa_be_wasm_ops(al_cdr(Args), xa_be_wasm_info_pvts(Info), Fx, Mc, Acc),
            al_cons(xa_be_wasm_rcall(al_nth(0, Info), al_cdr(R), xa_be_wasm_epi(Fx, al_cdr(R), al_car(R))), al_cdr(R));
        false ->
            Cr = xa_be_wasm_emit_call_core(Nm, al_cdr(Args), Fx, Mc, Acc),
            al_cons(xa_be_wasm_guard_ret(
    Tg,
    al_nth(2, Cr),
    Fx,
    al_nth(1, Cr),
    xa_be_wasm_call_legacy(Info, al_nth(0, Cr))
), al_nth(1, Cr))
    end.

%% Apply an optional return guard to the call result on the stack, then return it.
xa_be_wasm_guard_ret(Tg, Pvt, Fx, Mc, Acc) ->
    case ((Tg =:= nil orelse Tg =:= []) orelse (Pvt =:= nil orelse Pvt =:= [])) of
        true -> xa_be_wasm_ret_after_call(Pvt, Fx, Mc, Acc);
        false ->
            A1 = case (Tg =:= 0) of
                true -> Acc;
                false ->
                    _Th1 = Acc,
                    _Th2 = xa_be_wasm_conv(Pvt, 126, _Th1),
                    _Th3 = xa_obj_wasm_i64_const(Tg, _Th2),
                    xa_obj_wasm_call(al_nth(0, xa_be_wasm_fn_info("rt_wasm_retguard", Mc)), _Th3)
            end,
            _Th1_1 = A1,
            _Th2_1 = xa_obj_wasm_i32_const(1, _Th1_1),
            _Th3_1 = xa_obj_wasm_global_set(xa_be_wasm_g_mvn(), _Th2_1),
            xa_be_wasm_ret_after_call(
                case (Tg =:= 0) of
                    true -> Pvt;
                    false -> 126
                end,
                Fx,
                Mc,
                _Th3_1
            )
    end.

%% Stage a tail-call handoff. The thunk consumes this buffer before the next safepoint.
xa_be_wasm_stage_tail(Args, J, Fx, Mc, Acc) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> al_cons(Acc, Mc);
        false ->
            A0 = xa_be_wasm_addr32("rt_wasm_tail_argv", (8 * J), Acc),
            R = xa_be_wasm_op(al_car(Args), 126, nil, Fx, Mc, A0),
            xa_be_wasm_stage_tail(
                al_cdr(Args),
                al_wrap((J + 1)),
                Fx,
                al_cdr(R),
                xa_obj_wasm_mem(55, 3, 0, al_car(R))
            )
    end.

%% Lower tailcall.clo: true `return_call_indirect` through the uniform closure ABI, or guarded call + return.
xa_be_wasm_emit_tailcall_clo(Tm, Fx, Mc, Acc) ->
    Args = xa_air_term_args(Tm),
    Cargs = al_cdr(Args),
    Tg = xa_be_wasm_retguard(xa_air_term_attrs(Tm)),
    Argc = xa_list_len(Cargs),
    TailP = ((Tg =:= nil orelse Tg =:= []) andalso
        (Argc =< 1024) andalso
        (maps:get("res", Fx, nil) =:= [126])),
    R1 = case al_truthy(TailP) of
        true -> xa_be_wasm_stage_tail(Cargs, 0, Fx, Mc, Acc);
        false -> xa_be_wasm_stage(Cargs, 0, Fx, Mc, Acc)
    end,
    R2 = xa_be_wasm_clo_callee(al_car(Args), Argc, TailP, Fx, al_cdr(R1), al_car(R1)),
    case al_truthy(TailP) of
        true -> al_cons(xa_be_wasm_ricall(xa_be_wasm_clo_type(), al_cdr(R2), xa_be_wasm_epi(Fx, al_cdr(R2), al_car(R2))), al_cdr(R2));
        false ->
            al_cons(xa_be_wasm_guard_ret(
    Tg,
    126,
    Fx,
    al_cdr(R2),
    xa_obj_wasm_call_indirect(xa_be_wasm_clo_type(), al_car(R2))
), al_cdr(R2))
    end.

%% Map a trap kind to its runtime error routine.
xa_be_wasm_trap_fn(Kind) ->
    case (Kind =:= "user_str") of
        true -> "rt_wasm_error_str";
        false -> xa_be_a64_trap_label(Kind)
    end.

%% Lower a block's terminator at the outer level of its structured body.
xa_be_wasm_lower_term(Tm, Bi, Fx, Mc, Acc) ->
    Op = al_str(xa_air_term_op(Tm)),
    Args = xa_air_term_args(Tm),
    case (Op =:= "jump") of
        true -> xa_be_wasm_edge(al_car(Args), Bi, 0, Fx, Mc, Acc);
        false -> case (Op =:= "br") of
            true -> xa_be_wasm_emit_br(Args, Bi, Fx, Mc, Acc);
            false -> case (Op =:= "switch") of
                true -> xa_be_wasm_emit_switch(Args, Bi, 0, Fx, Mc, Acc);
                false -> case (Op =:= "ret") of
                    true -> Res = maps:get("res", Fx, nil),
                    case (not al_pairp(al_cdr(Res))) of
                        true -> xa_be_wasm_emit_ret(Args, Fx, Mc, Acc);
                        false ->
                            R = xa_be_wasm_ops(Args, Res, Fx, Mc, Acc),
                            al_cons(xa_obj_wasm_return(xa_be_wasm_epi(Fx, al_cdr(R), al_car(R))), al_cdr(R))
                    end;
                    false -> case ((Op =:= "tailcall") orelse (Op =:= "tailcall.u")) of
                        true -> xa_be_wasm_emit_tailcall(Tm, Fx, Mc, Acc);
                        false -> case (Op =:= "tailcall.rt") of
                            true -> xa_be_wasm_emit_tailcall(Tm, Fx, Mc, Acc);
                            false -> case (Op =:= "tailcall.clo") of
                                true -> xa_be_wasm_emit_tailcall_clo(Tm, Fx, Mc, Acc);
                                false -> case (Op =:= "trap") of
                                    true -> Kind = al_str(xa_air_v_op_arg1(al_car(Args))),
                                    case (Kind =:= "user") of
                                        true -> Targs = al_cdr(Args),
                                        R_1 = xa_be_wasm_stage(Targs, 0, Fx, Mc, Acc),
                                        al_cons(begin
    _Th1 = al_car(R_1),
    _Th2 = xa_obj_wasm_i64_const(xa_list_len(Targs), _Th1),
    _Th3 = xa_be_wasm_argv32(Fx, _Th2),
    _Th4 = xa_obj_wasm_op(173, _Th3),
    _Th5 = xa_obj_wasm_call(al_nth(0, xa_be_wasm_fn_info("rt_b_error", al_cdr(R_1))), _Th4),
    xa_obj_wasm_unreachable(_Th5)
end, al_cdr(R_1));
                                        false -> Fnm = xa_be_wasm_trap_fn(Kind),
                                        Info = xa_be_wasm_fn_info(Fnm, Mc),
                                        _ = case (Info =:= nil orelse Info =:= []) of
                                            true -> error(("unsupported on wasm32: trap stub " ++ Fnm));
                                            false -> true
                                        end,
                                        Np = xa_list_len(al_nth(1, Info)),
                                        R_2 = xa_be_wasm_ops(xa_be_wasm_take_pad(al_cdr(Args), Np, nil), xa_be_wasm_info_pvts(Info), Fx, Mc, Acc),
                                        A1 = xa_obj_wasm_call(al_nth(0, Info), al_car(R_2)),
                                        A2 = case al_null(xa_be_wasm_info_rvt(Info)) of
                                            true -> A1;
                                            false -> xa_obj_wasm_drop(A1)
                                        end,
                                        al_cons(xa_obj_wasm_unreachable(A2), al_cdr(R_2))
                                    end;
                                    false -> case (Op =:= "unreachable") of
                                        true -> al_cons(xa_obj_wasm_unreachable(xa_obj_wasm_call(al_nth(0, xa_be_wasm_fn_info("rt_err_type", Mc)), Acc)), Mc);
                                        false -> error(("unsupported on wasm32: AIR terminator " ++ Op))
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Lower `switch scrut arm... default` as a compare chain (fixnum keys boxed for val scrutinees).
xa_be_wasm_emit_switch(Args, Bi, D, Fx, Mc, Acc) ->
    Scrut = al_car(Args),
    RevRest = lists:reverse(al_cdr(Args)),
    Dflt = al_car(RevRest),
    Arms = lists:reverse(al_cdr(RevRest)),
    Valp = (xa_be_wasm_opty(Scrut, Fx) =:= "val"),
    xa_be_wasm_switch_arms(Scrut, Valp, Arms, Dflt, Bi, D, Fx, Mc, Acc).

%% Emit each switch arm test, then the default edge.
xa_be_wasm_switch_arms(Scrut, Valp, Arms, Dflt, Bi, D, Fx, Mc, Acc) ->
    case (Arms =:= nil orelse Arms =:= []) of
        true -> xa_be_wasm_edge(Dflt, Bi, D, Fx, Mc, Acc);
        false ->
            Arm = al_car(Arms),
            Key = xa_air_v_op_arg1(Arm),
            Bref = xa_air_v_op_arg2(Arm),
            R0 = xa_be_wasm_op(Scrut, 126, nil, Fx, Mc, Acc),
            R1 = case is_list(Key) of
                true -> xa_be_wasm_sym_const(Key, al_cdr(R0), al_car(R0));
                false -> case al_truthy(Valp) of
                    true -> xa_be_wasm_int_val(Key, al_cdr(R0), al_car(R0));
                    false -> al_cons(xa_obj_wasm_i64_const(Key, al_car(R0)), al_cdr(R0))
                end
            end,
            R2 = xa_be_wasm_edge(
                Bref,
                Bi,
                al_wrap((D + 1)),
                Fx,
                al_cdr(R1),
                xa_obj_wasm_if(64, al_cons(81, al_car(R1)))
            ),
            xa_be_wasm_switch_arms(
                Scrut,
                Valp,
                al_cdr(Arms),
                Dflt,
                Bi,
                D,
                Fx,
                al_cdr(R2),
                xa_obj_wasm_end(al_car(R2))
            )
    end.

%% Ops the lowering dispatcher implements (used by the fail-closed pre-scan).
xa_be_wasm_op_supported_p(Op) ->
    case (Op =:= "h.const") of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (Op =:= "h.refine") of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    case (Op =:= "h.clo.new") of
                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                        _ ->
                            case (Op =:= "h.arena.enter") of
                                AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                _ ->
                                    case (Op =:= "h.arena.exit") of
                                        AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5;
                                        _ ->
                                            case (Op =:= "h.mv.call") of
                                                AlOr_6 when AlOr_6 =/= nil, AlOr_6 =/= false -> AlOr_6;
                                                _ ->
                                                    case (Op =:= "call") of
                                                        AlOr_7 when AlOr_7 =/= nil, AlOr_7 =/= false -> AlOr_7;
                                                        _ ->
                                                            case (Op =:= "call.u") of
                                                                AlOr_8 when AlOr_8 =/= nil, AlOr_8 =/= false -> AlOr_8;
                                                                _ ->
                                                                    case (Op =:= "call.rt") of
                                                                        AlOr_9 when AlOr_9 =/= nil, AlOr_9 =/= false -> AlOr_9;
                                                                        _ ->
                                                                            case (Op =:= "call.clo") of
                                                                                AlOr_10 when AlOr_10 =/= nil, AlOr_10 =/= false -> AlOr_10;
                                                                                _ ->
                                                                                    case (Op =:= "call.ext") of
                                                                                        AlOr_11 when AlOr_11 =/= nil, AlOr_11 =/= false -> AlOr_11;
                                                                                        _ ->
                                                                                            case (Op =:= "call.ext.raw") of
                                                                                                AlOr_12 when AlOr_12 =/= nil, AlOr_12 =/= false -> AlOr_12;
                                                                                                _ ->
                                                                                                    case (Op =:= "v.load") of
                                                                                                        AlOr_13 when AlOr_13 =/= nil, AlOr_13 =/= false -> AlOr_13;
                                                                                                        _ ->
                                                                                                            case (Op =:= "v.store") of
                                                                                                                AlOr_14 when AlOr_14 =/= nil, AlOr_14 =/= false -> AlOr_14;
                                                                                                                _ ->
                                                                                                                    case (Op =:= "v.zeroupper") of
                                                                                                                        AlOr_15 when AlOr_15 =/= nil, AlOr_15 =/= false -> AlOr_15;
                                                                                                                        _ ->
                                                                                                                            case xa_be_wasm_simd_op_p(Op) of
                                                                                                                                AlOr_16 when AlOr_16 =/= nil, AlOr_16 =/= false -> AlOr_16;
                                                                                                                                _ ->
                                                                                                                                    ((al_len(Op) >= 2) andalso
                                                                                                                                        (al_sub(Op, 0, 2) =:= "l.") andalso
                                                                                                                                        (not al_null(xa_air_op_info(Op))) andalso
                                                                                                                                        (not (Op =:= "l.alloca.dyn")) andalso
                                                                                                                                        (not (Op =:= "l.load.vol")) andalso
                                                                                                                                        (not (Op =:= "l.store.vol")) andalso
                                                                                                                                        (not (Op =:= "l.isa")))
                                                                                                                            end
                                                                                                                    end
                                                                                                            end
                                                                                                    end
                                                                                            end
                                                                                    end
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

%% Return an "unsupported on wasm32" message for the first unsupported construct of a function, or nil.
xa_be_wasm_fn_unsup(Fn, Mc) ->
    Blks = xa_air_fn_blocks(Fn),
    xa_be_wasm_unsup_blks(Blks, 0, xa_air_v_nblks(Blks), Mc).

%% Scan blocks for unsupported constructs.
xa_be_wasm_unsup_blks(Blks, I, N, Mc) ->
    case (I >= N) of
        true -> nil;
        false ->
            B = xa_air_v_blk_at(Blks, I),
            Insts = xa_air_blk_insts(B),
            M1 = xa_be_wasm_unsup_insts(Insts, 0, xa_air_v_ninsts(Insts), Mc),
            case (not (M1 =:= nil orelse M1 =:= [])) of
                true -> M1;
                false ->
                    M2 = xa_be_wasm_unsup_term(xa_air_blk_term(B), Mc),
                    case (not (M2 =:= nil orelse M2 =:= [])) of
                        true -> M2;
                        false -> xa_be_wasm_unsup_blks(Blks, al_wrap((I + 1)), N, Mc)
                    end
            end
    end.

%% Format a user-facing reason for calling a native-only runtime routine on wasm32.
xa_be_wasm_unsup_rt_msg(Nm, Kind) ->
    case (Nm =:= "rt_b_xa_try") of
        true -> "xa-try";
        false -> (Kind ++ " to native-only routine " ++ al_str(Nm))
    end.

%% Scan instructions for unsupported constructs.
xa_be_wasm_unsup_insts(Insts, I, N, Mc) ->
    case (I >= N) of
        true -> nil;
        false ->
            Ins = xa_air_v_inst_at(Insts, I),
            Op = al_str(xa_air_inst_op(Ins)),
            Args = xa_air_inst_args(Ins),
            M = case (not al_truthy(xa_be_wasm_op_supported_p(Op))) of
                true -> ("AIR-L op " ++ Op);
                false -> case (al_truthy(xa_be_wasm_vop_p(Op)) andalso
                    (not (Op =:= "v.zeroupper")) andalso
                    al_truthy(xa_be_wasm_o(Mc, "no-simd"))) of
                    true -> ("SIMD op " ++ Op ++ " under --wasm-no-simd");
                    false -> case (al_truthy(xa_be_wasm_vop_p(Op)) andalso
                        al_truthy(xa_be_wasm_v_wide_p(Op, Args, xa_air_inst_dsts(Ins)))) of
                        true -> (Op ++ " of a vector that is not 128 bits wide");
                        false -> case ((Op =:= "l.fence") andalso al_truthy(xa_air_v_io_fence_ord(Args, xa_air_inst_attrs(Ins)))) of
                            true -> "native hardware I/O fence";
                            false -> case (Op =:= "call.ext.raw") of
                                true -> ("native-only call.ext.raw " ++ al_str(xa_air_v_op_arg1(al_car(Args))));
                                false -> case (Op =:= "call.ext") of
                                    true -> S = al_str(xa_air_v_op_arg1(al_car(Args))),
                                    Imp = maps:get(S, maps:get("imports", Mc, nil), nil),
                                    case ((Imp =:= nil orelse Imp =:= []) orelse
                                        (not (xa_air_v_op_arg1(al_nth(1, Args)) == 0)) orelse
                                        (not (xa_list_len(al_cdr(al_cdr(Args))) == xa_list_len(al_nth(1, Imp))))) of
                                        true -> ("undeclared or mismatched host import " ++ S);
                                        false -> nil
                                    end;
                                    false -> case ((Op =:= "call") orelse (Op =:= "call.u") orelse (Op =:= "call.rt")) of
                                        true -> Nm = xa_air_v_callee_name(Args),
                                        case al_null(xa_be_wasm_fn_info(Nm, Mc)) of
                                            true -> xa_be_wasm_unsup_rt_msg(Nm, "call");
                                            false -> nil
                                        end;
                                        false -> case (Op =:= "l.sym.addr") of
                                            true -> S_1 = al_str(xa_air_v_op_arg1(al_car(Args))),
                                            case (al_null(xa_be_wasm_code_lbl_name(S_1, Mc)) andalso
                                                (not al_truthy(xa_be_wasm_data_lbl_known_p(S_1, Mc)))) of
                                                true -> ("address of native-only symbol " ++ S_1);
                                                false -> nil
                                            end;
                                            false -> case ((Op =:= "h.clo.new") andalso al_null(al_cdr(Args))) of
                                                true -> case al_null(xa_be_a64_clo_lbl(xa_air_v_callee_name(Args), maps:get("flm-any", Mc, nil))) of
                                                    true -> ("closure of " ++ xa_air_v_callee_name(Args));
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
            end,
            case (not (M =:= nil orelse M =:= [])) of
                true -> M;
                false -> xa_be_wasm_unsup_insts(Insts, al_wrap((I + 1)), N, Mc)
            end
    end.

%% Scan a terminator for unsupported constructs.
xa_be_wasm_unsup_term(Tm, Mc) ->
    case (Tm =:= nil orelse Tm =:= []) of
        true -> nil;
        false ->
            Op = al_str(xa_air_term_op(Tm)),
            Args = xa_air_term_args(Tm),
            case ((Op =:= "jump") orelse
                (Op =:= "br") orelse
                (Op =:= "switch") orelse
                (Op =:= "ret") orelse
                (Op =:= "unreachable") orelse
                (Op =:= "tailcall.clo")) of
                true -> nil;
                false -> case ((Op =:= "tailcall") orelse (Op =:= "tailcall.u") orelse (Op =:= "tailcall.rt")) of
                    true -> Nm = xa_air_v_callee_name(Args),
                    case al_null(xa_be_wasm_fn_info(Nm, Mc)) of
                        true -> xa_be_wasm_unsup_rt_msg(Nm, "tail call");
                        false -> nil
                    end;
                    false -> case (Op =:= "trap") of
                        true -> Kind = al_str(xa_air_v_op_arg1(al_car(Args))),
                        case ((Kind =:= "user") orelse (not al_null(xa_be_wasm_fn_info(xa_be_wasm_trap_fn(Kind), Mc)))) of
                            true -> nil;
                            false -> ("trap stub " ++ xa_be_wasm_trap_fn(Kind))
                        end;
                        false -> ("AIR terminator " ++ Op)
                    end
                end
            end
    end.

%% Is `s` a data label the image will define (runtime/user data, cmod-interned labels, or wasm pseudo labels)?
xa_be_wasm_data_lbl_known_p(S, Mc) ->
    (not al_null(maps:get(S, maps:get("data-lbls", Mc, nil), nil))).

%% Assign wasm locals: params first, then block params and instruction destinations, returning (loc lvt next ltypes-rev).
xa_be_wasm_assign_locals(Blks, I, N, Loc, Lvt, Next, Lts) ->
    case (I >= N) of
        true -> [Loc, Lvt, Next, Lts];
        false ->
            B = xa_air_v_blk_at(Blks, I),
            R1 = case (I =:= 0) of
                true -> [Loc, Lvt, Next, Lts];
                false -> xa_be_wasm_assign_params(xa_air_blk_params(B), Loc, Lvt, Next, Lts)
            end,
            Insts = xa_air_blk_insts(B),
            R2 = xa_be_wasm_assign_dsts(
                Insts,
                0,
                xa_air_v_ninsts(Insts),
                al_nth(0, R1),
                al_nth(1, R1),
                al_nth(2, R1),
                al_nth(3, R1)
            ),
            xa_be_wasm_assign_locals(
                Blks,
                al_wrap((I + 1)),
                N,
                al_nth(0, R2),
                al_nth(1, R2),
                al_nth(2, R2),
                al_nth(3, R2)
            )
    end.

%% Assign locals to block parameters.
xa_be_wasm_assign_params(Ps, Loc, Lvt, Next, Lts) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> [Loc, Lvt, Next, Lts];
        false ->
            Nm = xa_air_v_param_name(al_car(Ps)),
            Vt = xa_be_wasm_vt(xa_air_v_param_type(al_car(Ps))),
            case (not al_null(maps:get(Nm, Loc, nil))) of
                true -> xa_be_wasm_assign_params(al_cdr(Ps), Loc, Lvt, Next, Lts);
                false ->
                    xa_be_wasm_assign_params(
                        al_cdr(Ps),
                        al_put(Loc, Nm, Next),
                        al_put(Lvt, Nm, Vt),
                        al_wrap((Next + 1)),
                        al_cons(Vt, Lts)
                    )
            end
    end.

%% Assign locals to instruction destinations of a block.
xa_be_wasm_assign_dsts(Insts, I, N, Loc, Lvt, Next, Lts) ->
    case (I >= N) of
        true -> [Loc, Lvt, Next, Lts];
        false ->
            R = xa_be_wasm_assign_dlist(xa_air_inst_dsts(xa_air_v_inst_at(Insts, I)), Loc, Lvt, Next, Lts),
            xa_be_wasm_assign_dsts(
                Insts,
                al_wrap((I + 1)),
                N,
                al_nth(0, R),
                al_nth(1, R),
                al_nth(2, R),
                al_nth(3, R)
            )
    end.

%% Assign locals to one destination list.
xa_be_wasm_assign_dlist(Ds, Loc, Lvt, Next, Lts) ->
    case (Ds =:= nil orelse Ds =:= []) of
        true -> [Loc, Lvt, Next, Lts];
        false ->
            Nm = xa_air_v_dst_name(al_car(Ds)),
            Vt = xa_be_wasm_vt(xa_air_v_dst_type(al_car(Ds))),
            case (not al_null(maps:get(Nm, Loc, nil))) of
                true -> xa_be_wasm_assign_dlist(al_cdr(Ds), Loc, Lvt, Next, Lts);
                false ->
                    xa_be_wasm_assign_dlist(
                        al_cdr(Ds),
                        al_put(Loc, Nm, Next),
                        al_put(Lvt, Nm, Vt),
                        al_wrap((Next + 1)),
                        al_cons(Vt, Lts)
                    )
            end
    end.

%% Seed param locals (function params, aliased by the entry block's parameter names).
xa_be_wasm_seed_params(Fps, Eps, I, Loc, Lvt) ->
    case (Fps =:= nil orelse Fps =:= []) of
        true -> al_cons(Loc, Lvt);
        false ->
            Vt = xa_be_wasm_vt(xa_air_v_param_type(al_car(Fps))),
            L1 = al_put(Loc, xa_air_v_param_name(al_car(Fps)), I),
            V1 = al_put(Lvt, xa_air_v_param_name(al_car(Fps)), Vt),
            L2 = case (is_list(Eps) andalso Eps =/= []) of
                true -> al_put(L1, xa_air_v_param_name(al_car(Eps)), I);
                false -> L1
            end,
            V2 = case (is_list(Eps) andalso Eps =/= []) of
                true -> al_put(V1, xa_air_v_param_name(al_car(Eps)), Vt);
                false -> V1
            end,
            xa_be_wasm_seed_params(
                al_cdr(Fps),
                case (is_list(Eps) andalso Eps =/= []) of
                    true -> al_cdr(Eps);
                    false -> nil
                end,
                al_wrap((I + 1)),
                L2,
                V2
            )
    end.

%% Peak stage-slot need of one instruction.
xa_be_wasm_inst_stage(Ins, Mc) ->
    Op = al_str(xa_air_inst_op(Ins)),
    Args = xa_air_inst_args(Ins),
    case ((Op =:= "call.clo") orelse (Op =:= "h.mv.call")) of
        true -> al_wrap((xa_list_len(Args) - 1));
        false -> case ((Op =:= "call.rt") orelse (Op =:= "call") orelse (Op =:= "call.u")) of
            true -> case al_truthy(xa_be_wasm_variadic_p(xa_air_v_callee_name(Args), Mc)) of
                true -> al_wrap((xa_list_len(Args) - 1));
                false -> 0
            end;
            false -> case (Op =:= "h.arena.exit") of
                true -> case (xa_list_len(xa_air_inst_dsts(Ins)) > 1) of
                    true -> xa_list_len(Args);
                    false -> 0
                end;
                false -> 0
            end
        end
    end.

%% Peak stage-slot need of a terminator.
xa_be_wasm_term_stage(Tm, Mc) ->
    case (Tm =:= nil orelse Tm =:= []) of
        true -> 0;
        false ->
            Op = al_str(xa_air_term_op(Tm)),
            Args = xa_air_term_args(Tm),
            case (Op =:= "tailcall.clo") of
                true -> al_wrap((xa_list_len(Args) - 1));
                false -> case ((Op =:= "tailcall.rt") orelse (Op =:= "tailcall") orelse (Op =:= "tailcall.u")) of
                    true -> case al_truthy(xa_be_wasm_variadic_p(xa_air_v_callee_name(Args), Mc)) of
                        true -> al_wrap((xa_list_len(Args) - 1));
                        false -> 0
                    end;
                    false -> case ((Op =:= "trap") andalso (al_str(xa_air_v_op_arg1(al_car(Args))) =:= "user")) of
                        true -> al_wrap((xa_list_len(Args) - 1));
                        false -> 0
                    end
                end
            end
    end.

%% Scan a function for stage need, alloca offsets (16-byte aligned), fp.get use and non-tail calls:
%% (S R alloca-map fp-p calls-p).
xa_be_wasm_scan_fn(Blks, I, N, Mc, S, R, Am, Fpp, Cp) ->
    case (I >= N) of
        true -> [S, R, Am, Fpp, Cp];
        false ->
            B = xa_air_v_blk_at(Blks, I),
            Insts = xa_air_blk_insts(B),
            Res = xa_be_wasm_scan_insts(Insts, 0, xa_air_v_ninsts(Insts), Mc, S, R, Am, Fpp, Cp),
            S2 = begin
                Ts = xa_be_wasm_term_stage(xa_air_blk_term(B), Mc),
                case (Ts > al_nth(0, Res)) of
                    true -> Ts;
                    false -> al_nth(0, Res)
                end
            end,
            xa_be_wasm_scan_fn(
                Blks,
                al_wrap((I + 1)),
                N,
                Mc,
                S2,
                al_nth(1, Res),
                al_nth(2, Res),
                al_nth(3, Res),
                al_nth(4, Res)
            )
    end.

%% True for the AIR ops lowered to a wasm call that keeps the caller's engine frame live while the callee runs
%% (direct, runtime, closure and host import calls; tail calls are terminators and reuse the frame).
xa_be_wasm_call_op_p(Op) ->
    ((Op =:= "call") orelse
        (Op =:= "call.u") orelse
        (Op =:= "call.rt") orelse
        (Op =:= "call.clo") orelse
        (Op =:= "h.mv.call") orelse
        (Op =:= "call.ext") orelse
        (Op =:= "call.ext.raw")).

%% Shadow-stack bytes a function that makes calls reserves for its own engine frame: 10 bytes per wasm param or local
%% plus 128, 16-aligned. V8's baseline frames measure about 8.3 bytes per local, so the 960 KiB above the red zone
%% holds less recursion than V8's default 984 KiB stack, and deep Alien recursion raises the recoverable Stack overflow
%% error before the engine could raise an uncatchable RangeError that skips every export-c cleanup.
xa_be_wasm_native_reserve(Nvars) ->
    xa_be_wasm_align(al_wrap((al_wrap((10 * Nvars)) + 128)), 16).

%% Scan instructions of one block (see xa-be-wasm-scan-fn).
xa_be_wasm_scan_insts(Insts, I, N, Mc, S, R, Am, Fpp, Cp) ->
    case (I >= N) of
        true -> [S, R, Am, Fpp, Cp];
        false ->
            Ins = xa_air_v_inst_at(Insts, I),
            Op = al_str(xa_air_inst_op(Ins)),
            St = xa_be_wasm_inst_stage(Ins, Mc),
            S1 = case (St > S) of
                true -> St;
                false -> S
            end,
            AllocaP = (Op =:= "l.alloca"),
            Asz = case al_truthy(AllocaP) of
                true ->
                    A0 = al_car(xa_air_inst_args(Ins)),
                    xa_be_wasm_align(
                        case (xa_air_v_op_tag(A0) =:= 'imm-i') of
                            true -> xa_air_v_op_arg1(A0);
                            false -> 8
                        end,
                        16
                    );
                false -> 0
            end,
            Am1 = case al_truthy(AllocaP) of
                true -> al_put(Am, xa_air_v_dst_name(al_car(xa_air_inst_dsts(Ins))), R);
                false -> Am
            end,
            xa_be_wasm_scan_insts(
                Insts,
                al_wrap((I + 1)),
                N,
                Mc,
                S1,
                al_wrap((R + Asz)),
                Am1,
                case Fpp of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> (Op =:= "l.fp.get") end,
                case Cp of
                    AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                    _ ->
                        xa_be_wasm_call_op_p(Op)
                end
            )
    end.

%% Map block index -> parameter names (entry block uses its own parameter names, aliased to function params).
xa_be_wasm_bparams(Blks, I, N, M) ->
    case (I >= N) of
        true -> M;
        false ->
            xa_be_wasm_bparams(
                Blks,
                al_wrap((I + 1)),
                N,
                al_put(M, I, xa_be_wasm_param_names(xa_air_blk_params(xa_air_v_blk_at(Blks, I)), nil))
            )
    end.

%% Mark forward targets that need a label and backward targets that need a dispatcher case, excluding entry.
xa_be_wasm_label_targets(Succs, I, MinJ, Marks, Back) ->
    case (Succs =:= nil orelse Succs =:= []) of
        true -> al_cons(Marks, Back);
        false ->
            J = al_car(Succs),
            case (J =< I) of
                true -> xa_be_wasm_label_targets(
                    al_cdr(Succs),
                    I,
                    MinJ,
                    case (J =:= 0) of
                        true -> Marks;
                        false -> al_put(Marks, J, true)
                    end,
                    al_put(Back, J, true)
                );
                false -> case (J >= MinJ) of
                    true -> xa_be_wasm_label_targets(al_cdr(Succs), I, MinJ, al_put(Marks, J, true), Back);
                    false -> xa_be_wasm_label_targets(al_cdr(Succs), I, MinJ, Marks, Back)
                end
            end
    end.

%% Ignore normal fallthroughs and native 2-block loop bodies. An immediate successor of a switch can still be the target of a nested arm.
xa_be_wasm_label_marks(Blks, Infos, Nlb, I, N, Layout) ->
    case (I >= N) of
        true -> Layout;
        false -> case (not al_null(maps:get(I, Nlb, nil))) of
            true -> xa_be_wasm_label_marks(Blks, Infos, Nlb, al_wrap((I + 1)), N, Layout);
            false -> Tm = xa_air_blk_term(xa_air_v_blk_at(Blks, I)),
            MinJ = case ((not (Tm =:= nil orelse Tm =:= [])) andalso (al_str(xa_air_term_op(Tm)) =:= "switch")) of
                true -> al_wrap((I + 1));
                false -> al_wrap((I + 2))
            end,
            xa_be_wasm_label_marks(
                Blks,
                Infos,
                Nlb,
                al_wrap((I + 1)),
                N,
                xa_be_wasm_label_targets(
                    al_nth(0, maps:get(I, Infos, nil)),
                    I,
                    MinJ,
                    al_car(Layout),
                    al_cdr(Layout)
                )
            )
        end
    end.

%% Map each block to the prefix count of used labels through its entry.
xa_be_wasm_label_levels(Marks, I, N, Level, Acc) ->
    case (I >= N) of
        true -> Acc;
        false ->
            Level1 = case al_null(maps:get(I, Marks, nil)) of
                true -> Level;
                false -> al_wrap((Level + 1))
            end,
            xa_be_wasm_label_levels(Marks, al_wrap((I + 1)), N, Level1, al_put(Acc, I, Level1))
    end.

%% Assign compact PCs to actual backward targets. The extra innermost block gives entry label depth 0.
xa_be_wasm_dispatch_plan(Back, Levels, I, N, Pc, Routes, Depths) ->
    case (I >= N) of
        true -> al_cons(Routes, lists:reverse(Depths));
        false -> case ((I =:= 0) orelse (not al_null(maps:get(I, Back, nil)))) of
            true -> xa_be_wasm_dispatch_plan(
                Back,
                Levels,
                al_wrap((I + 1)),
                N,
                al_wrap((Pc + 1)),
                al_put(Routes, I, Pc),
                al_cons(maps:get(I, Levels, nil), Depths)
            );
            false -> xa_be_wasm_dispatch_plan(Back, Levels, al_wrap((I + 1)), N, Pc, Routes, Depths)
        end
    end.

%% True when any instruction in block `insts` is a catch/try handler op requiring local-based frame epilogues.
xa_be_wasm_insts_has_hnd_p(Insts, I, N) ->
    case (I >= N) of
        true -> nil;
        false ->
            Op = al_str(xa_air_inst_op(xa_air_v_inst_at(Insts, I))),
            case ((Op =:= "h.catch.enter") orelse
                (Op =:= "h.catch.exit") orelse
                (Op =:= "l.catch.enter") orelse
                (Op =:= "h.try") orelse
                (Op =:= "l.try")) of
                true -> true;
                false -> xa_be_wasm_insts_has_hnd_p(Insts, al_wrap((I + 1)), N)
            end
    end.

%% True when any block in `blks` is a catch handler or contains a catch/try handler instruction.
xa_be_wasm_fn_has_hnd_p(Blks, Bi, Nb) ->
    case (Bi >= Nb) of
        true -> nil;
        false ->
            Blk = xa_air_v_blk_at(Blks, Bi),
            Insts = xa_air_blk_insts(Blk),
            case (al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(Blk), "handler")) orelse
                al_truthy(xa_be_wasm_insts_has_hnd_p(Insts, 0, xa_air_v_ninsts(Insts)))) of
                true -> true;
                false -> xa_be_wasm_fn_has_hnd_p(Blks, al_wrap((Bi + 1)), Nb)
            end
    end.

%% Build the function context map (locals, liveness, slots, frame layout, structured CFG, bounds plan) for an AIR fn.
xa_be_wasm_mk_fx(Fn, Dm, Flm, RtP, Mc) ->
    Blks0 = xa_air_fn_blocks(Fn),
    Nb0 = xa_air_v_nblks(Blks0),
    HasHnd = xa_be_wasm_fn_has_hnd_p(Blks0, 0, Nb0),
    Scfg = xa_be_wasm_scfg_plan(Blks0, Nb0, HasHnd),
    Blks = case (Scfg =:= nil orelse Scfg =:= []) of
        true -> Blks0;
        false -> al_nth(0, Scfg)
    end,
    Nb = xa_air_v_nblks(Blks),
    Valtbl = xa_air_fn_valtbl(Fn),
    Fps = xa_air_fn_params(Fn),
    Np = xa_list_len(Fps),
    Eps = case (Nb > 0) of
        true -> xa_air_blk_params(xa_air_v_blk_at(Blks, 0));
        false -> nil
    end,
    Sp = xa_be_wasm_seed_params(Fps, Eps, 0, #{}, #{}),
    Al = xa_be_wasm_assign_locals(Blks, 0, Nb, al_car(Sp), al_cdr(Sp), Np, nil),
    Next = al_nth(2, Al),
    Uses = xa_be_wasm_kconst_uses(Blks, 0, Nb, #{}),
    Kcs = xa_be_wasm_kconst_map(Blks, Nb, al_nth(1, Al), Dm),
    Kc = al_car(Kcs),
    Lvtbl = case (al_len(al_cdr(Kcs)) =:= 0) of
        true -> Valtbl;
        false -> xa_be_wasm_kconst_valtbl(maps:keys(al_cdr(Kcs)), Valtbl)
    end,
    Cfg = xa_be_wasm_cfg_info(Blks, Lvtbl),
    Infos = al_nth(2, Cfg),
    Nloops = case (Scfg =:= nil orelse Scfg =:= []) of
        true -> xa_be_wasm_nloops(Blks, Infos, al_nth(1, Cfg), Nb);
        false -> al_cons(#{}, #{})
    end,
    Layout = case (Scfg =:= nil orelse Scfg =:= []) of
        true -> xa_be_wasm_label_marks(Blks, Infos, al_cdr(Nloops), 0, Nb, al_cons(#{}, #{}));
        false -> al_cons(al_nth(2, Scfg), #{})
    end,
    Levels = case (Scfg =:= nil orelse Scfg =:= []) of
        true -> xa_be_wasm_label_levels(al_car(Layout), 0, Nb, 0, #{});
        false -> #{}
    end,
    Back = al_cdr(Layout),
    EntryOnly = ((not (Scfg =:= nil orelse Scfg =:= [])) orelse
        (al_len(Back) =:= case al_null(maps:get(0, Back, nil)) of
            true -> 0;
            false -> 1
        end)),
    Dispatch = case al_truthy(EntryOnly) of
        true -> nil;
        false -> xa_be_wasm_dispatch_plan(Back, Levels, 0, Nb, 0, #{}, nil)
    end,
    Livein = xa_be_wasm_live_fix(Infos, #{}, Nb),
    Across = xa_be_wasm_across_all(Blks, Infos, Livein, 0, Nb, Lvtbl, maps:get("nogc", Mc, nil), #{}),
    Sl = xa_be_wasm_assign_slots(maps:keys(Across), Across, #{}, 0),
    Srm = xa_be_wasm_slot_res_map(al_car(Sl), Across, Uses, Blks),
    Vpair = xa_be_wasm_vpair_plan(Blks, Nb, al_nth(1, Al), Valtbl, Uses, Srm, al_car(Sl)),
    Mchk = xa_be_wasm_mchk_plan(Blks, Infos, Nb, Scfg, maps:get("nogc", Mc, nil), Valtbl),
    Ilb = case (Scfg =:= nil orelse Scfg =:= []) of
        true -> nil;
        false -> al_nth(4, Scfg)
    end,
    UseTlim8 = ((not al_truthy(xa_be_wasm_o(Mc, "compact"))) andalso
        (not al_truthy(RtP)) andalso
        (not (Ilb =:= nil orelse Ilb =:= [])) andalso
        (al_len(Ilb) > 0)),
    Bparams = xa_be_wasm_bparams(Blks, 0, Nb, #{}),
    K = al_cdr(Sl),
    Scan = xa_be_wasm_scan_fn(Blks, 0, Nb, Mc, 0, 0, #{}, nil, nil),
    S = al_nth(0, Scan),
    R = al_nth(1, Scan),
    HasV128 = case xa_be_wasm_has_v128_local_p(al_nth(3, Al)) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            xa_be_wasm_fn_has_sdot_p(Blks, 0, Nb)
    end,
    Temps = case al_truthy(HasV128) of
        true -> [126, 126, 126, 124, 124, 125, 125, 127, 127, 127, 127, 127, 126, 126, 123, 123];
        false -> [126, 126, 126, 124, 124, 125, 125, 127, 127, 127, 127, 127, 126, 126]
    end,
    Nat = case al_truthy(al_nth(4, Scan)) of
        true -> xa_be_wasm_native_reserve(al_wrap((Np + al_wrap((xa_list_len(Temps) + xa_list_len(al_nth(3, Al)))))));
        false -> 0
    end,
    Framed = case (al_wrap((K + S)) > 0) of
        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
        _ ->
            case (R > 0) of
                AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                _ ->
                    case al_nth(3, Scan) of
                        AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                        _ ->
                            (Nat > 0)
                    end
            end
    end,
    Rets = xa_air_fn_rets(Fn),
    _Th1 = #{},
    _Th2 = xa_be_wasm_mput("name", xa_air_fn_name(Fn), _Th1),
    _Th3 = xa_be_wasm_mput("valtbl", Valtbl, _Th2),
    _Th4 = xa_be_wasm_mput("kconst", Kc, _Th3),
    _Th5 = xa_be_wasm_mput("tree", xa_be_wasm_build_trees(Blks, Nb, Kc, Srm, al_car(Sl)), _Th4),
    _Th6 = xa_be_wasm_mput("vpair-pos", al_car(Vpair), _Th5),
    _Th7 = xa_be_wasm_mput("dead-add16", al_cdr(Vpair), _Th6),
    _Th8 = xa_be_wasm_mput("nloop-hdr", al_car(Nloops), _Th7),
    _Th9 = xa_be_wasm_mput("nloop-body", al_cdr(Nloops), _Th8),
    _Th10 = xa_be_wasm_mput("scfg", Scfg, _Th9),
    _Th11 = xa_be_wasm_mput("in-loop-blks", Ilb, _Th10),
    _Th12 = xa_be_wasm_mput("use-tlim8", UseTlim8, _Th11),
    _Th13 = xa_be_wasm_mput("mchk-skip", al_car(Mchk), _Th12),
    _Th14 = xa_be_wasm_mput("mchk-span", al_cdr(Mchk), _Th13),
    _Th15 = xa_be_wasm_mput("lvtbl", Lvtbl, _Th14),
    _Th16 = xa_be_wasm_mput("loc", al_nth(0, Al), _Th15),
    _Th17 = xa_be_wasm_mput("lvt", al_nth(1, Al), _Th16),
    _Th18 = xa_be_wasm_mput("ltypes", xa_be_wasm_revcat(Temps, al_nth(3, Al)), _Th17),
    _Th19 = xa_be_wasm_mput("ta", Next, _Th18),
    _Th20 = xa_be_wasm_mput("tb", al_wrap((Next + 1)), _Th19),
    _Th21 = xa_be_wasm_mput("tc", al_wrap((Next + 2)), _Th20),
    _Th22 = xa_be_wasm_mput("tf", al_wrap((Next + 3)), _Th21),
    _Th23 = xa_be_wasm_mput("tf2", al_wrap((Next + 4)), _Th22),
    _Th24 = xa_be_wasm_mput("tg", al_wrap((Next + 5)), _Th23),
    _Th25 = xa_be_wasm_mput("tg2", al_wrap((Next + 6)), _Th24),
    _Th26 = xa_be_wasm_mput("ti", al_wrap((Next + 7)), _Th25),
    _Th27 = xa_be_wasm_mput("ti2", al_wrap((Next + 8)), _Th26),
    _Th28 = xa_be_wasm_mput("tpc", al_wrap((Next + 9)), _Th27),
    _Th29 = xa_be_wasm_mput("tsb", al_wrap((Next + 10)), _Th28),
    _Th30 = xa_be_wasm_mput("tlow", al_wrap((Next + 11)), _Th29),
    _Th31 = xa_be_wasm_mput("tprev", al_wrap((Next + 12)), _Th30),
    _Th32 = xa_be_wasm_mput("tlim8", al_wrap((Next + 13)), _Th31),
    _Th33 = xa_be_wasm_mput(
        "tv0",
        case al_truthy(HasV128) of
            true -> al_wrap((Next + 14));
            false -> nil
        end,
        _Th32
    ),
    _Th34 = xa_be_wasm_mput(
        "tv1",
        case al_truthy(HasV128) of
            true -> al_wrap((Next + 15));
            false -> nil
        end,
        _Th33
    ),
    _Th35 = xa_be_wasm_mput("slots", al_car(Sl), _Th34),
    _Th36 = xa_be_wasm_mput("slot-res", Srm, _Th35),
    _Th37 = xa_be_wasm_mput("K", K, _Th36),
    _Th38 = xa_be_wasm_mput("S", S, _Th37),
    _Th39 = xa_be_wasm_mput("N", al_wrap((K + S)), _Th38),
    _Th40 = xa_be_wasm_mput("R", al_wrap((xa_be_wasm_align(R, 16) + Nat)), _Th39),
    _Th41 = xa_be_wasm_mput("alloca", al_nth(2, Scan), _Th40),
    _Th42 = xa_be_wasm_mput("framed", Framed, _Th41),
    _Th43 = xa_be_wasm_mput("has-hnd", HasHnd, _Th42),
    _Th44 = xa_be_wasm_mput("noguard", xa_air_v_has_attr_p(xa_air_fn_attrs(Fn), "noguard"), _Th43),
    _Th45 = xa_be_wasm_mput("across", Across, _Th44),
    _Th46 = xa_be_wasm_mput("ssync", xa_be_wasm_ssync_skip(Blks, Infos, Nb, Across, Bparams), _Th45),
    _Th47 = xa_be_wasm_mput("bidx", al_nth(1, Cfg), _Th46),
    _Th48 = xa_be_wasm_mput("bparams", Bparams, _Th47),
    _Th49 = xa_be_wasm_mput("nb", Nb, _Th48),
    _Th50 = xa_be_wasm_mput("back", (al_len(Back) > 0), _Th49),
    _Th51 = xa_be_wasm_mput("dispatch", al_car(Dispatch), _Th50),
    _Th52 = xa_be_wasm_mput("dispatch-depths", al_cdr(Dispatch), _Th51),
    _Th53 = xa_be_wasm_mput("label-levels", Levels, _Th52),
    _Th54 = xa_be_wasm_mput("nlabels", al_len(al_car(Layout)), _Th53),
    _Th55 = xa_be_wasm_mput(
        "res",
        begin
            Info = case al_null(maps:get("fns", Mc, nil)) of
                true -> nil;
                false -> xa_be_wasm_fn_info(xa_air_fn_name(Fn), Mc)
            end,
            case (Info =:= nil orelse Info =:= []) of
                true -> xa_be_wasm_res_vts(Rets);
                false -> xa_be_wasm_info_rvts(Info)
            end
        end,
        _Th54
    ),
    _Th56 = xa_be_wasm_mput("rets", Rets, _Th55),
    _Th57 = xa_be_wasm_mput("dm", Dm, _Th56),
    _Th58 = xa_be_wasm_mput("flm", Flm, _Th57),
    xa_be_wasm_mput("rt-p", RtP, _Th58).

%% Emit one block's instructions and terminator, wrapping native 2-block loops in a direct Wasm `loop ... br 0 ... end`.
xa_be_wasm_emit_blk(B, Bi, Fx, Mc, Acc) ->
    Hdr = maps:get(Bi, maps:get("nloop-hdr", Fx, nil), nil),
    BodyH = maps:get(Bi, maps:get("nloop-body", Fx, nil), nil),
    A0 = case (Hdr =:= nil orelse Hdr =:= []) of
        true -> Acc;
        false -> xa_obj_wasm_loop(64, Acc)
    end,
    Insts = xa_air_blk_insts(B),
    R = xa_be_wasm_emit_insts(Insts, 0, xa_air_v_ninsts(Insts), Bi, Fx, Mc, A0),
    Tm = xa_air_blk_term(B),
    R1 = case (Tm =:= nil orelse Tm =:= []) of
        true -> al_cons(xa_obj_wasm_unreachable(al_car(R)), al_cdr(R));
        false -> case (not (Hdr =:= nil orelse Hdr =:= [])) of
            true -> xa_be_wasm_emit_nloop_br(Tm, Bi, Fx, al_cdr(R), al_car(R));
            false -> case (not (BodyH =:= nil orelse BodyH =:= [])) of
                true -> xa_be_wasm_emit_nloop_back(Tm, BodyH, Fx, al_cdr(R), al_car(R));
                false -> xa_be_wasm_lower_term(Tm, Bi, Fx, al_cdr(R), al_car(R))
            end
        end
    end,
    case (BodyH =:= nil orelse BodyH =:= []) of
        true -> R1;
        false -> al_cons(xa_obj_wasm_end(al_car(R1)), al_cdr(R1))
    end.

%% Emit a block's instructions in order (skipping treed or fused-add16 defs, and fusing paired 2x128-bit vector accesses).
xa_be_wasm_emit_insts(Insts, I, N, Bi, Fx, Mc, Acc) ->
    case (I >= N) of
        true -> al_cons(Acc, Mc);
        false ->
            Ins = xa_air_v_inst_at(Insts, I),
            Ds = xa_air_inst_dsts(Ins),
            Dn = case ((is_list(Ds) andalso Ds =/= []) andalso al_null(al_cdr(Ds))) of
                true -> xa_air_v_dst_name(al_car(Ds));
                false -> nil
            end,
            case ((not (Dn =:= nil orelse Dn =:= [])) andalso
                ((not al_null(xa_be_wasm_tree_of(Dn, Fx))) orelse
                    (not al_null(maps:get(Dn, maps:get("dead-add16", Fx, nil), nil))))) of
                true -> xa_be_wasm_emit_insts(Insts, al_wrap((I + 1)), N, Bi, Fx, Mc, Acc);
                false -> case (not al_null(maps:get(al_wrap((al_wrap((Bi * 4294967296)) + I)), maps:get("vpair-pos", Fx, nil), nil))) of
                    true -> R = xa_be_wasm_emit_vpair(Ins, xa_air_v_inst_at(Insts, al_wrap((I + 1))), Fx, Mc, Acc),
                    xa_be_wasm_emit_insts(Insts, al_wrap((I + 2)), N, Bi, Fx, al_cdr(R), al_car(R));
                    false -> Src = xa_air_inst_src(Ins),
                    Acc0 = case ((not (Src =:= nil orelse Src =:= [])) andalso (not al_null(xa_be_wasm_o(Mc, "dbg")))) of
                        true -> al_cons([dbg, Src], Acc);
                        false -> Acc
                    end,
                    R_1 = xa_be_wasm_lower_inst(Ins, Bi, I, Fx, Mc, Acc0),
                    A1 = case (al_truthy(maps:get("use-tlim8", Fx, nil)) andalso
                        al_truthy(xa_be_wasm_may_grow_p(Ins, maps:get("nogc", al_cdr(R_1), nil)))) of
                        true ->
                            xa_obj_wasm_local_set(
                                maps:get("tlim8", Fx, nil),
                                xa_obj_wasm_global_get(xa_be_wasm_g_lim(8), al_car(R_1))
                            );
                        false -> al_car(R_1)
                    end,
                    xa_be_wasm_emit_insts(Insts, al_wrap((I + 1)), N, Bi, Fx, al_cdr(R_1), A1)
                end
            end
    end.

%% Emit all blocks in order, closing a Wasm label only when the next block has one.
xa_be_wasm_emit_blks(Blks, I, N, Fx, Mc, Acc) ->
    case (I >= N) of
        true -> al_cons(Acc, Mc);
        false ->
            R = xa_be_wasm_emit_blk(xa_air_v_blk_at(Blks, I), I, Fx, Mc, Acc),
            Close = ((I < al_wrap((N - 1))) andalso
                (xa_be_wasm_label_level(Fx, I) < xa_be_wasm_label_level(Fx, al_wrap((I + 1))))),
            A1 = case al_truthy(Close) of
                true -> xa_obj_wasm_end(al_car(R));
                false -> al_car(R)
            end,
            xa_be_wasm_emit_blks(Blks, al_wrap((I + 1)), N, Fx, al_cdr(R), A1)
    end.

%% Open k nested void blocks.
xa_be_wasm_open_blocks(K, Acc) ->
    case (K =< 0) of
        true -> Acc;
        false -> xa_be_wasm_open_blocks(al_wrap((K - 1)), xa_obj_wasm_block(64, Acc))
    end.

%% Force a collection at the slow allocator boundary when the host enables the test mode.
xa_be_wasm_alloc_pro(Nm, Mc, Acc) ->
    case (Nm =:= "rt_alloc") of
        true -> _Th1 = Acc,
        _Th2 = xa_obj_wasm_global_get(xa_be_wasm_g_gc_stress(), _Th1),
        _Th3 = xa_obj_wasm_if(64, _Th2),
        _Th4 = xa_obj_wasm_local_get(0, _Th3),
        _Th5 = xa_be_wasm_rcall(xa_be_wasm_fidx("rt_alloc_slow", Mc), Mc, _Th4),
        xa_obj_wasm_end(_Th5);
        false -> case (Nm =:= "rt_b_cons") of
            true -> _Th1_1 = Acc,
            _Th2_1 = xa_obj_wasm_global_get(xa_be_wasm_g_gc_stress(), _Th1_1),
            _Th3_1 = xa_obj_wasm_if(64, _Th2_1),
            _Th4_1 = xa_obj_wasm_local_get(0, _Th3_1),
            _Th5_1 = xa_obj_wasm_local_get(1, _Th4_1),
            _Th6 = xa_be_wasm_rcall(xa_be_wasm_fidx("rt_cons_slow", Mc), Mc, _Th5_1),
            xa_obj_wasm_end(_Th6);
            false -> case (Nm =:= "rt_alloc_slow") of
                true -> _Th1_2 = Acc,
                _Th2_2 = xa_obj_wasm_global_get(xa_be_wasm_g_gc_stress(), _Th1_2),
                _Th3_2 = xa_obj_wasm_if(64, _Th2_2),
                _Th4_2 = xa_obj_wasm_call(xa_be_wasm_fidx("rt_gc_entry", Mc), _Th3_2),
                _Th5_2 = xa_obj_wasm_global_get(xa_be_wasm_g_gc_stress_count(), _Th4_2),
                _Th6_1 = xa_obj_wasm_i64_const(1, _Th5_2),
                _Th7 = xa_obj_wasm_op(124, _Th6_1),
                _Th8 = xa_obj_wasm_global_set(xa_be_wasm_g_gc_stress_count(), _Th7),
                xa_obj_wasm_end(_Th8);
                false -> Acc
            end
        end
    end.

%% Enter the loop's first block or the block selected by a previously taken backward edge.
xa_be_wasm_emit_dispatch(Fx, Acc) ->
    Depths = maps:get("dispatch-depths", Fx, nil),
    case (Depths =:= nil orelse Depths =:= []) of
        true -> Acc;
        false ->
            _Th1 = Acc,
            _Th2 = xa_obj_wasm_block(64, _Th1),
            _Th3 = xa_obj_wasm_local_get(maps:get("tpc", Fx, nil), _Th2),
            _Th4 = xa_obj_wasm_br_table(Depths, 0, _Th3),
            xa_obj_wasm_end(_Th4)
    end.

%% Spill entry parameters that are slot-resident into their shadow slots once after the frame prologue.
xa_be_wasm_init_slot_params_loop(Fps, Eps, I, Srm, Tsb, Acc) ->
    case (Fps =:= nil orelse Fps =:= []) of
        true -> Acc;
        false ->
            Fnm = xa_air_v_param_name(al_car(Fps)),
            Enm = case (is_list(Eps) andalso Eps =/= []) of
                true -> xa_air_v_param_name(al_car(Eps));
                false -> nil
            end,
            K1 = maps:get(Fnm, Srm, nil),
            K2 = case ((not (Enm =:= nil orelse Enm =:= [])) andalso (not (Enm =:= Fnm))) of
                true -> maps:get(Enm, Srm, nil);
                false -> nil
            end,
            A1 = case (K1 =:= nil orelse K1 =:= []) of
                true -> Acc;
                false ->
                    _Th1 = Acc,
                    _Th2 = xa_obj_wasm_local_get(Tsb, _Th1),
                    _Th3 = xa_obj_wasm_local_get(I, _Th2),
                    xa_obj_wasm_mem(55, 3, al_wrap((8 * K1)), _Th3)
            end,
            A2 = case (K2 =:= nil orelse K2 =:= []) of
                true -> A1;
                false ->
                    _Th1_1 = A1,
                    _Th2_1 = xa_obj_wasm_local_get(Tsb, _Th1_1),
                    _Th3_1 = xa_obj_wasm_local_get(I, _Th2_1),
                    xa_obj_wasm_mem(55, 3, al_wrap((8 * K2)), _Th3_1)
            end,
            xa_be_wasm_init_slot_params_loop(
                al_cdr(Fps),
                case (is_list(Eps) andalso Eps =/= []) of
                    true -> al_cdr(Eps);
                    false -> nil
                end,
                al_wrap((I + 1)),
                Srm,
                Tsb,
                A2
            )
    end.

%% Spill any slot-resident entry parameters into their shadow slots before entering the CFG loop.
xa_be_wasm_init_slot_params(Fn, Fx, Acc) ->
    Srm = maps:get("slot-res", Fx, nil),
    case ((Srm =:= nil orelse Srm =:= []) orelse (al_len(Srm) =:= 0)) of
        true -> Acc;
        false ->
            Blks = xa_air_fn_blocks(Fn),
            Eps = case (xa_air_v_nblks(Blks) > 0) of
                true -> xa_air_blk_params(xa_air_v_blk_at(Blks, 0));
                false -> nil
            end,
            xa_be_wasm_init_slot_params_loop(xa_air_fn_params(Fn), Eps, 0, Srm, maps:get("tsb", Fx, nil), Acc)
    end.

%% Emit the whole function body (prologue + structured reducible CFG or fallback dispatcher), returning (body-rev . mc).
xa_be_wasm_emit_body(Fn, Fx, Mc) ->
    case (not al_null(maps:get("scfg", Fx, nil))) of
        true -> xa_be_wasm_scfg_emit_body(Fn, Fx, Mc);
        false ->
            Blks = xa_air_fn_blocks(Fn),
            A0 = xa_be_wasm_init_slot_params(
                Fn,
                Fx,
                xa_be_wasm_pro(Fx, Mc, xa_be_wasm_alloc_pro(xa_air_fn_name(Fn), Mc, nil))
            ),
            Back = maps:get("back", Fx, nil),
            A1 = xa_be_wasm_open_blocks(
                maps:get("nlabels", Fx, nil),
                case al_truthy(Back) of
                    true -> xa_obj_wasm_loop(64, A0);
                    false -> A0
                end
            ),
            R = xa_be_wasm_emit_blks(Blks, 0, maps:get("nb", Fx, nil), Fx, Mc, xa_be_wasm_emit_dispatch(Fx, A1)),
            A2 = case al_truthy(Back) of
                true -> xa_obj_wasm_end(al_car(R));
                false -> al_car(R)
            end,
            al_cons(xa_obj_wasm_unreachable(A2), al_cdr(R))
    end.

%% Compile one AIR function to (list name type-params type-results locals body-rev), threading mc. Dual-width AVX2
%% selects legalize to 2x128-bit SIMD128 loops (failing closed to xa-air-opt-lv-avx2-strip-fn on unsupported shapes);
%% under --wasm-no-simd they strip to 128-bit, scalarize 128-bit copies, and reject any remaining v128 value.
xa_be_wasm_compile_fn(Fn00, Dm, Flm, RtP, Mc) ->
    Ns = xa_be_wasm_o(Mc, "no-simd"),
    Leaf = case al_truthy(RtP) of
        true -> xa_be_wasm_media_leaf_rec(xa_air_fn_name(Fn00), Ns);
        false -> nil
    end,
    case (not (Leaf =:= nil orelse Leaf =:= [])) of
        true -> al_cons(Leaf, Mc);
        false ->
            Fn0 = case al_truthy(Ns) of
                true -> xa_air_opt_lv_avx2_strip_fn(Fn00);
                false -> xa_be_wasm_w256_fn(Fn00, Mc)
            end,
            Fn1 = case al_truthy(Ns) of
                true -> xa_be_wasm_nosimd_fn(Fn0);
                false -> Fn0
            end,
            Fn = xa_be_wasm_prune_fn(Fn1),
            Nm = xa_air_fn_name(Fn),
            Pv = xa_be_wasm_param_vts(xa_air_fn_params(Fn), nil),
            Msg = xa_be_wasm_fn_unsup(Fn, Mc),
            case (not (Msg =:= nil orelse Msg =:= [])) of
                true -> error(("unsupported on wasm32: " ++ Msg ++ " in " ++ al_str(Nm)));
                false -> Fx = xa_be_wasm_mk_fx(Fn, Dm, Flm, RtP, Mc),
                _ = case (al_truthy(Ns) andalso
                    (al_truthy(xa_air_v_in_list_p(123, Pv)) orelse
                        al_truthy(xa_air_v_in_list_p(123, maps:get("res", Fx, nil))) orelse
                        al_truthy(xa_air_v_in_list_p(123, maps:get("ltypes", Fx, nil))))) of
                    true -> error(("unsupported on wasm32 with --wasm-no-simd: v128 value in " ++ al_str(Nm)));
                    false -> true
                end,
                R = xa_be_wasm_emit_body(Fn, Fx, Mc),
                Mc1 = xa_obj_wasm_rec_dbg_vmap(al_cdr(R), RtP, Nm, Fn, Fx, Pv),
                al_cons([Nm, Pv, maps:get("res", Fx, nil), lists:reverse(maps:get("ltypes", Fx, nil)), al_car(R)], Mc1)
            end
    end.

%% Add one reference to each of names in the count map m.
xa_be_wasm_ns_bump(Names, M) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> M;
        false ->
            C = maps:get(al_car(Names), M, nil),
            xa_be_wasm_ns_bump(
                al_cdr(Names),
                al_put(M, al_car(Names), case (C =:= nil orelse C =:= []) of
                    true -> 1;
                    false -> al_wrap((C + 1))
                end)
            )
    end.

%% --wasm-no-simd use counts of a block's instructions, threading (all references, v.store value references, names
%% defined by 128-bit v.load).
xa_be_wasm_ns_count_insts(Insts, I, N, C) ->
    case (I >= N) of
        true -> C;
        false ->
            Ins = xa_air_v_inst_at(Insts, I),
            Op = al_str(xa_air_inst_op(Ins)),
            Args = xa_air_inst_args(Ins),
            D = al_car(xa_air_inst_dsts(Ins)),
            V = case (Op =:= "v.store") of
                true -> al_nth(3, Args);
                false -> nil
            end,
            xa_be_wasm_ns_count_insts(
                Insts,
                al_wrap((I + 1)),
                N,
                [
                    xa_be_wasm_ns_bump(xa_be_wasm_ops_vars(Args, nil), al_nth(0, C)),
                    case (xa_air_v_op_tag(V) =:= var) of
                        true -> xa_be_wasm_ns_bump([al_nth(1, V)], al_nth(1, C));
                        false -> al_nth(1, C)
                    end,
                    case ((Op =:= "v.load") andalso al_truthy(xa_be_wasm_v128_ty_p(xa_air_v_dst_type(D)))) of
                        true -> al_put(al_nth(2, C), xa_air_v_dst_name(D), true);
                        false -> al_nth(2, C)
                    end
                ]
            )
    end.

%% Use counts of all blocks, terminator operands included.
xa_be_wasm_ns_count(Blks, I, N, C) ->
    case (I >= N) of
        true -> C;
        false ->
            B = xa_air_v_blk_at(Blks, I),
            Insts = xa_air_blk_insts(B),
            C1 = xa_be_wasm_ns_count_insts(Insts, 0, xa_air_v_ninsts(Insts), C),
            Tm = xa_air_blk_term(B),
            xa_be_wasm_ns_count(
                Blks,
                al_wrap((I + 1)),
                N,
                case (Tm =:= nil orelse Tm =:= []) of
                    true -> C1;
                    false -> al_cons(xa_be_wasm_ns_bump(xa_be_wasm_ops_vars(xa_air_term_args(Tm), nil), al_car(C1)), al_cdr(C1))
                end
            )
    end.

%% Whether 128-bit value nm is scalarized: a v.load result whose every reference is a v.store value.
xa_be_wasm_ns_p(Nm, C) ->
    case (not (Nm =:= nil orelse Nm =:= [])) of
        true ->
            case al_truthy(maps:get(Nm, al_nth(2, C), nil)) of
                true ->
                    (maps:get(Nm, al_nth(0, C), nil) =:= maps:get(Nm, al_nth(1, C), nil));
                false -> nil
            end;
        false -> nil
    end.

%% Rewrite a scalarized v.load (v.store) into two i64 l.load (l.store) at off and off + 8, adding the offset in a
%% fresh i64 when it is not an immediate. Returns (insts-rev . valtbl).
xa_be_wasm_ns_split(Ins, Nm, Bi, I, Vt, Acc) ->
    Args = xa_air_inst_args(Ins),
    Ld = (al_str(xa_air_inst_op(Ins)) =:= "v.load"),
    Off = al_nth(2, Args),
    Imm = (xa_air_v_op_tag(Off) =:= 'imm-i'),
    Tmp = (al_str(Nm) ++ ("%o" ++ (al_str(Bi) ++ ("_" ++ al_str(I))))),
    Off8 = case al_truthy(Imm) of
        true -> ['imm-i', (al_nth(1, Off) + 8)];
        false -> [var, Tmp]
    end,
    Pre = case al_truthy(Imm) of
        true -> Acc;
        false -> al_cons(xa_air_mk_inst([[Tmp, "i64"]], "l.add", [Off, ['imm-i', 8]], nil, nil, nil), Acc)
    end,
    Lo = (al_str(Nm) ++ "%lo"),
    Hi = (al_str(Nm) ++ "%hi"),
    Ty = ['imm-type', "i64"],
    Base = al_nth(1, Args),
    Vt0 = case al_truthy(Imm) of
        true -> Vt;
        false -> xa_be_wasm_mput(Tmp, [Tmp, "i64", nil], Vt)
    end,
    Vt1 = begin
        _Th1 = Vt0,
        _Th2 = xa_be_wasm_mput(Lo, [Lo, "i64", nil], _Th1),
        xa_be_wasm_mput(Hi, [Hi, "i64", nil], _Th2)
    end,
    al_cons(case al_truthy(Ld) of
    true -> [xa_air_mk_inst([[Hi, "i64"]], "l.load", [Ty, Base, Off8], nil, nil, nil) | al_cons(xa_air_mk_inst([[Lo, "i64"]], "l.load", [Ty, Base, Off], nil, nil, nil), Pre)];
    false -> [xa_air_mk_inst(nil, "l.store", [Ty, Base, Off8, [var, Hi]], nil, nil, nil) | al_cons(xa_air_mk_inst(nil, "l.store", [Ty, Base, Off, [var, Lo]], nil, nil, nil), Pre)]
end, Vt1).

%% Scalarize one block's instructions. Returns (insts-rev . valtbl).
xa_be_wasm_ns_insts(Insts, I, N, Bi, C, Vt, Acc) ->
    case (I >= N) of
        true -> al_cons(Acc, Vt);
        false ->
            Ins = xa_air_v_inst_at(Insts, I),
            Op = al_str(xa_air_inst_op(Ins)),
            V = al_nth(3, xa_air_inst_args(Ins)),
            Nm = case (Op =:= "v.load") of
                true -> xa_air_v_dst_name(al_car(xa_air_inst_dsts(Ins)));
                false -> case ((Op =:= "v.store") andalso (xa_air_v_op_tag(V) =:= var)) of
                    true -> al_nth(1, V);
                    false -> nil
                end
            end,
            R = case al_truthy(xa_be_wasm_ns_p(Nm, C)) of
                true -> xa_be_wasm_ns_split(Ins, Nm, Bi, I, Vt, Acc);
                false -> al_cons(al_cons(Ins, Acc), Vt)
            end,
            xa_be_wasm_ns_insts(Insts, al_wrap((I + 1)), N, Bi, C, al_cdr(R), al_car(R))
    end.

%% Scalarize every block. Returns (blocks-rev . valtbl).
xa_be_wasm_ns_blks(Blks, I, N, C, Vt, Acc) ->
    case (I >= N) of
        true -> al_cons(Acc, Vt);
        false ->
            B = xa_air_v_blk_at(Blks, I),
            Insts = xa_air_blk_insts(B),
            R = xa_be_wasm_ns_insts(Insts, 0, xa_air_v_ninsts(Insts), I, C, Vt, nil),
            B1 = xa_air_mk_blk(
                xa_air_blk_id(B),
                xa_air_blk_name(B),
                xa_air_blk_params(B),
                xa_air_list_to_vec(lists:reverse(al_car(R))),
                xa_air_blk_term(B),
                xa_air_blk_attrs(B)
            ),
            xa_be_wasm_ns_blks(Blks, al_wrap((I + 1)), N, C, al_cdr(R), al_cons(B1, Acc))
    end.

%% --wasm-no-simd: lower the 128-bit copies of the runtime (a v.load feeding only v.stores, as in the GC's object
%% moves) to scalar i64 loads and stores; any other vector code is left for the fail-closed pre-scan.
xa_be_wasm_nosimd_fn(Fn) ->
    Blks = xa_air_fn_blocks(Fn),
    Nb = xa_air_v_nblks(Blks),
    C = xa_be_wasm_ns_count(Blks, 0, Nb, [#{}, #{}, #{}]),
    case (al_len(al_nth(2, C)) =:= 0) of
        true -> Fn;
        false ->
            R = xa_be_wasm_ns_blks(
                Blks,
                0,
                Nb,
                C,
                begin
                    Vt = xa_air_fn_valtbl(Fn),
                    case (Vt =:= nil orelse Vt =:= []) of
                        true -> #{};
                        false -> Vt
                    end
                end,
                nil
            ),
            xa_air_mk_fn(
                xa_air_fn_name(Fn),
                xa_air_fn_params(Fn),
                xa_air_fn_rets(Fn),
                xa_air_fn_effects(Fn),
                xa_air_fn_caps(Fn),
                xa_air_list_to_vec(lists:reverse(al_car(R))),
                al_cdr(R),
                xa_air_fn_valord(Fn),
                xa_air_fn_blkidx(Fn),
                xa_air_fn_attrs(Fn)
            )
    end.

%% Compile a list of AIR functions, accumulating compiled records (reversed).
xa_be_wasm_compile_fns(Fns, Dm, Flm, RtP, Mc, Acc) ->
    case (Fns =:= nil orelse Fns =:= []) of
        true -> al_cons(Acc, Mc);
        false ->
            R = xa_be_wasm_compile_fn(al_car(Fns), Dm, Flm, RtP, Mc),
            xa_be_wasm_compile_fns(al_cdr(Fns), Dm, Flm, RtP, al_cdr(R), al_cons(al_car(R), Acc))
    end.

%% (ety lanes lane-bytes bytes) of a 16-byte AIR vector type, failing closed on any other type or width: wasm32
%% SIMD128 has only 128-bit vectors (256-bit AIR vectors are x86-64 AVX only).
xa_be_wasm_vinfo(Vty) ->
    case ((is_list(Vty) andalso Vty =/= []) andalso
        (al_car(Vty) =:= vec) andalso
        (al_nth(3, xa_be_a64_vec_info(Vty)) =:= 16)) of
        true -> xa_be_a64_vec_info(Vty);
        false -> error(("unsupported on wasm32: " ++ (format_sexp(Vty) ++ " is not a 128-bit vector type")))
    end.

%% Declared AIR type of operand op (a vector variable's (vec T N) type).
xa_be_wasm_vop_ty(Op, Fx) ->
    xa_air_v_op_type(Op, maps:get("valtbl", Fx, nil)).

%% Whether a lane element type is f32 or f64.
xa_be_wasm_vfl_p(Ety) ->
    ((Ety =:= "f32") orelse (Ety =:= "f64")).

%% SIMD128 sub-opcode of a lane-wise binary AIR op on element type ety, or nil where the op needs an expansion
%% (float and i64 min/max, i8 multiply). Integer compares and min/max are signed.
xa_be_wasm_vbin_code(Op, Ety) ->
    K = case (Ety =:= "i8") of
        true -> 0;
        false -> case (Ety =:= "i16") of
            true -> 1;
            false -> case (Ety =:= "i32") of
                true -> 2;
                false -> case (Ety =:= "i64") of
                    true -> 3;
                    false -> case (Ety =:= "f32") of
                        true -> 4;
                        false -> 5
                    end
                end
            end
        end
    end,
    xa_be_wasm_str_case(
        Op,
        ("v.add")(al_nth(K, [110, 142, 174, 206, 228, 240])),
        ("v.sub")(al_nth(K, [113, 145, 177, 209, 229, 241])),
        ("v.mul")(al_nth(K, [nil, 149, 181, 213, 230, 242])),
        ("v.div")(al_nth(K, [nil, nil, nil, nil, 231, 243])),
        ("v.cmpeq")(al_nth(K, [35, 45, 55, 214, 65, 71])),
        ("v.cmpgt")(al_nth(K, [39, 49, 59, 217, 68, 74])),
        ("v.min")(al_nth(K, [118, 150, 182, nil, nil, nil])),
        ("v.max")(al_nth(K, [120, 152, 184, nil, nil, nil])),
        ("v.and")(78),
        ("v.or")(80),
        ("v.xor")(81),
        else_(nil)
    ).

%% Push vector operands x then y and apply SIMD128 sub-opcode code. Returns (acc . mc).
xa_be_wasm_vpush2(X, Y, Code, Fx, Mc, Acc) ->
    R0 = xa_be_wasm_op(X, 123, nil, Fx, Mc, Acc),
    R1 = xa_be_wasm_op(Y, 123, nil, Fx, al_cdr(R0), al_car(R0)),
    al_cons(xa_obj_wasm_simd(Code, al_car(R1)), al_cdr(R1)).

%% pmin/pmax sub-opcode for f32/f64 lanes, applied to (b, a): pmin(b, a) = (a < b) ? a : b and pmax(b, a) =
%% (a > b) ? a : b, exactly AIR float v.min/v.max (b on NaN or equal lanes, like minps/maxps with a as destination).
xa_be_wasm_vfmm_code(MinP, Ety) ->
    case (Ety =:= "f32") of
        true -> case al_truthy(MinP) of
            true -> 234;
            false -> 235
        end;
        false -> case al_truthy(MinP) of
            true -> 246;
            false -> 247
        end
    end.

%% i64x2 signed min/max: v128.bitselect(a, b, i64x2.gt_s(b, a)) for min, bitselect(a, b, gt_s(a, b)) for max.
xa_be_wasm_emit_v_i64mm(MinP, A, B, Fx, Mc, Acc) ->
    R0 = xa_be_wasm_op(A, 123, nil, Fx, Mc, Acc),
    R1 = xa_be_wasm_op(B, 123, nil, Fx, al_cdr(R0), al_car(R0)),
    R2 = case al_truthy(MinP) of
        true -> xa_be_wasm_vpush2(B, A, 217, Fx, al_cdr(R1), al_car(R1));
        false -> xa_be_wasm_vpush2(A, B, 217, Fx, al_cdr(R1), al_car(R1))
    end,
    al_cons(xa_obj_wasm_simd(82, al_car(R2)), al_cdr(R2)).

%% i8x16 wrapping multiply: the even (low) bytes of the i16x8.extmul_low/high_i8x16_s products, by one shuffle.
xa_be_wasm_emit_v_i8mul(A, B, Fx, Mc, Acc) ->
    R0 = xa_be_wasm_vpush2(A, B, 156, Fx, Mc, Acc),
    R1 = xa_be_wasm_vpush2(A, B, 157, Fx, al_cdr(R0), al_car(R0)),
    al_cons(xa_obj_wasm_simd_bytes(13, [0, 2, 4, 6, 8, 10, 12, 14, 16, 18, 20, 22, 24, 26, 28, 30], al_car(R1)), al_cdr(R1)).

%% Push a lane-wise binary v.* op (add sub mul div min max and or xor cmpeq cmpgt) onto the Wasm stack, keeping
%% the exact AIR operand order of every float op so NaN payload selection matches the scalar -O1 code.
xa_be_wasm_push_vbin(Ins, Op, Fx, Mc, Acc) ->
    Args = xa_air_inst_args(Ins),
    A = al_nth(0, Args),
    B = al_nth(1, Args),
    Ety = al_nth(0, xa_be_wasm_vinfo(xa_be_wasm_vop_ty(A, Fx))),
    Code = xa_be_wasm_vbin_code(Op, Ety),
    Mm = ((Op =:= "v.min") orelse (Op =:= "v.max")),
    case (not (Code =:= nil orelse Code =:= [])) of
        true -> xa_be_wasm_vpush2(A, B, Code, Fx, Mc, Acc);
        false -> case (al_truthy(Mm) andalso al_truthy(xa_be_wasm_vfl_p(Ety))) of
            true -> xa_be_wasm_vpush2(B, A, xa_be_wasm_vfmm_code((Op =:= "v.min"), Ety), Fx, Mc, Acc);
            false -> case (al_truthy(Mm) andalso (Ety =:= "i64")) of
                true -> xa_be_wasm_emit_v_i64mm((Op =:= "v.min"), A, B, Fx, Mc, Acc);
                false -> case ((Op =:= "v.mul") andalso (Ety =:= "i8")) of
                    true -> xa_be_wasm_emit_v_i8mul(A, B, Fx, Mc, Acc);
                    false -> error(("unsupported on wasm32: " ++ (Op ++ (" on " ++ Ety))))
                end
            end
        end
    end.

%% Lower a lane-wise binary v.* op into its v128 destination.
xa_be_wasm_emit_vbin(Ins, Op, Fx, Mc, Acc) ->
    D0 = xa_air_v_dst_name(al_car(xa_air_inst_dsts(Ins))),
    R = xa_be_wasm_push_vbin(Ins, Op, Fx, Mc, Acc),
    al_cons(xa_be_wasm_set(D0, 123, Fx, al_car(R)), al_cdr(R)).

%% Push `v.sqrt` of `(vec f32 4)` (`f32x4.sqrt`, 227) or `(vec f64 2)` (`f64x2.sqrt`, 239) onto the Wasm stack.
xa_be_wasm_push_vsqrt(Ins, Fx, Mc, Acc) ->
    Src = al_car(xa_air_inst_args(Ins)),
    Ety = al_nth(0, xa_be_wasm_vinfo(xa_be_wasm_vop_ty(Src, Fx))),
    Code = case (Ety =:= "f32") of
        true -> 227;
        false -> case (Ety =:= "f64") of
            true -> 239;
            false -> error(("unsupported on wasm32: v.sqrt on " ++ Ety))
        end
    end,
    R = xa_be_wasm_op(Src, 123, nil, Fx, Mc, Acc),
    al_cons(xa_obj_wasm_simd(Code, al_car(R)), al_cdr(R)).

%% Lower `v.sqrt` into its v128 destination, lane-wise IEEE-754 exactly like `l.fsqrt`.
xa_be_wasm_emit_vsqrt(Ins, Fx, Mc, Acc) ->
    D0 = xa_air_v_dst_name(al_car(xa_air_inst_dsts(Ins))),
    R = xa_be_wasm_push_vsqrt(Ins, Fx, Mc, Acc),
    al_cons(xa_be_wasm_set(D0, 123, Fx, al_car(R)), al_cdr(R)).

%% Push lane k of float vector op as an f64 (f32 lanes promoted exactly). Returns (acc . mc).
xa_be_wasm_vlane_f64(Op, Ety, K, Fx, Mc, Acc) ->
    R = xa_be_wasm_op(Op, 123, nil, Fx, Mc, Acc),
    al_cons(case (Ety =:= "f32") of
    true -> al_cons(187, xa_obj_wasm_simd_lane(31, K, al_car(R)));
    false -> xa_obj_wasm_simd_lane(33, K, al_car(R))
end, al_cdr(R)).

%% Push lane k of integer vector op as an i64, sign-extended from the lane width. Returns (acc . mc).
xa_be_wasm_vlane_i64(Op, Ety, K, Fx, Mc, Acc) ->
    R = xa_be_wasm_op(Op, 123, nil, Fx, Mc, Acc),
    al_cons(xa_be_wasm_str_case(
    Ety,
    ("i8")(al_cons(172, xa_obj_wasm_simd_lane(21, K, al_car(R)))),
    ("i16")(al_cons(172, xa_obj_wasm_simd_lane(24, K, al_car(R)))),
    ("i32")(al_cons(172, xa_obj_wasm_simd_lane(27, K, al_car(R)))),
    else_(xa_obj_wasm_simd_lane(29, K, al_car(R)))
), al_cdr(R)).

%% Prepend n lanes of the eb-byte little-endian two's-complement image of integer v (v128.const immediate bytes).
xa_be_wasm_vconst_rep(V, Eb, N, Acc) ->
    case (N =< 0) of
        true -> Acc;
        false -> xa_be_wasm_vconst_rep(V, Eb, al_wrap((N - 1)), xa_obj_wasm_le(V, Eb, Acc))
    end.

%% Lower v.broadcast: an integer immediate on integer lanes becomes v128.const (the low lane bits of the value), any
%% other source a splat (i64 sources wrapped to i32 for i8/i16/i32 lanes, which keeps the low lane bits exactly).
xa_be_wasm_emit_vbcast(Ins, Fx, Mc, Acc) ->
    Args = xa_air_inst_args(Ins),
    HasTy = (xa_air_v_op_tag(al_car(Args)) =:= 'imm-type'),
    Src = case al_truthy(HasTy) of
        true -> al_nth(1, Args);
        false -> al_car(Args)
    end,
    D = al_car(xa_air_inst_dsts(Ins)),
    Vi = xa_be_wasm_vinfo(
        case al_truthy(HasTy) of
            true -> xa_air_v_op_arg1(al_car(Args));
            false -> xa_air_v_dst_type(D)
        end
    ),
    Ety = al_nth(0, Vi),
    Fl = xa_be_wasm_vfl_p(Ety),
    R = case ((xa_air_v_op_tag(Src) =:= 'imm-i') andalso (not al_truthy(Fl))) of
        true ->
            al_cons(xa_be_wasm_vconst_rep(
    xa_air_v_op_arg1(Src),
    al_nth(2, Vi),
    al_nth(1, Vi),
    xa_obj_wasm_simd(12, Acc)
), Mc);
        false ->
            R0 = xa_be_wasm_op(
                Src,
                case (Ety =:= "f64") of
                    true -> 124;
                    false -> case (Ety =:= "f32") of
                        true -> 125;
                        false -> 126
                    end
                end,
                nil,
                Fx,
                Mc,
                Acc
            ),
            A0 = case (al_truthy(Fl) orelse (Ety =:= "i64")) of
                true -> al_car(R0);
                false -> al_cons(167, al_car(R0))
            end,
            al_cons(xa_obj_wasm_simd(
    xa_be_wasm_str_case(Ety, ("i8")(15), ("i16")(16), ("i32")(17), ("i64")(18), ("f32")(19), else_(20)),
    A0
), al_cdr(R0))
    end,
    al_cons(xa_be_wasm_set(xa_air_v_dst_name(D), 123, Fx, al_car(R)), al_cdr(R)).

%% Lower v.extract of scalar lane k: integer lanes sign-extended into the i64 local (the canonical narrow form, as
%% AArch64 SMOV), float lanes into their f32/f64 local. Vector-part extraction needs a 256-bit source and fails closed.
xa_be_wasm_emit_vextract(Ins, Fx, Mc, Acc) ->
    Args = xa_air_inst_args(Ins),
    Rem = case (xa_air_v_op_tag(al_car(Args)) =:= 'imm-type') of
        true -> al_cdr(Args);
        false -> Args
    end,
    Src = al_nth(0, Rem),
    K = xa_air_v_op_arg1(al_nth(1, Rem)),
    D = al_car(xa_air_inst_dsts(Ins)),
    Vi = xa_be_wasm_vinfo(xa_be_wasm_vop_ty(Src, Fx)),
    Ety = al_nth(0, Vi),
    Chk = case (al_pairp(xa_air_v_dst_type(D)) orelse
        (not is_number(K)) orelse
        (K < 0) orelse
        (K >= al_nth(1, Vi))) of
        true -> error(("unsupported on wasm32: v.extract lane " ++ format_sexp(al_nth(1, Rem))));
        false -> true
    end,
    R = case al_truthy(xa_be_wasm_vfl_p(Ety)) of
        true -> xa_be_wasm_op(Src, 123, nil, Fx, Mc, Acc);
        false -> xa_be_wasm_vlane_i64(Src, Ety, K, Fx, Mc, Acc)
    end,
    Pr = case (Ety =:= "f32") of
        true -> al_cons(125, xa_obj_wasm_simd_lane(31, K, al_car(R)));
        false -> case (Ety =:= "f64") of
            true -> al_cons(124, xa_obj_wasm_simd_lane(33, K, al_car(R)));
            false -> al_cons(126, al_car(R))
        end
    end,
    al_cons(xa_be_wasm_set(xa_air_v_dst_name(D), al_car(Pr), Fx, al_cdr(Pr)), al_cdr(R)).

%% Lower v.movemask: the lane sign bits in lane order (bit i from lane i, like pmovmskb / movmskps) through
%% i8x16/i16x8/i32x4/i64x2.bitmask, zero-extended to the i64 destination.
xa_be_wasm_emit_vmovemask(Ins, Fx, Mc, Acc) ->
    Args = xa_air_inst_args(Ins),
    Src = case (xa_air_v_op_tag(al_car(Args)) =:= 'imm-type') of
        true -> al_nth(1, Args);
        false -> al_car(Args)
    end,
    Ety = al_nth(0, xa_be_wasm_vinfo(xa_be_wasm_vop_ty(Src, Fx))),
    Code = case (Ety =:= "i8") of
        true -> 100;
        false -> case (Ety =:= "i16") of
            true -> 132;
            false -> case ((Ety =:= "i32") orelse (Ety =:= "f32")) of
                true -> 164;
                false -> 196
            end
        end
    end,
    R = xa_be_wasm_op(Src, 123, nil, Fx, Mc, Acc),
    al_cons(xa_be_wasm_set(
    xa_air_v_dst_name(al_car(xa_air_inst_dsts(Ins))),
    126,
    Fx,
    al_cons(173, xa_obj_wasm_simd(Code, al_car(R)))
), al_cdr(R)).

%% Lower v.widen of the low lanes to double width (the verified forms): i64x2.extend_low_i32x4_s for i32 -> i64 and
%% f64x2.promote_low_f32x4 for f32 -> f64.
xa_be_wasm_emit_vwiden(Ins, Fx, Mc, Acc) ->
    Args = xa_air_inst_args(Ins),
    HasTy = (xa_air_v_op_tag(al_car(Args)) =:= 'imm-type'),
    Src = case al_truthy(HasTy) of
        true -> al_nth(1, Args);
        false -> al_car(Args)
    end,
    D = al_car(xa_air_inst_dsts(Ins)),
    Dety = al_nth(0, xa_be_wasm_vinfo(
    case al_truthy(HasTy) of
        true -> xa_air_v_op_arg1(al_car(Args));
        false -> xa_air_v_dst_type(D)
    end
)),
    Sety = al_nth(0, xa_be_wasm_vinfo(xa_be_wasm_vop_ty(Src, Fx))),
    Code = case ((Dety =:= "i64") andalso (Sety =:= "i32")) of
        true -> 199;
        false -> case ((Dety =:= "f64") andalso (Sety =:= "f32")) of
            true -> 95;
            false -> error(("unsupported on wasm32: v.widen " ++ (Sety ++ (" -> " ++ Dety))))
        end
    end,
    R = xa_be_wasm_op(Src, 123, nil, Fx, Mc, Acc),
    al_cons(xa_be_wasm_set(xa_air_v_dst_name(D), 123, Fx, xa_obj_wasm_simd(Code, al_car(R))), al_cdr(R)).

%% Fold integer lanes k..n-1 of src into the i64 accumulator local tb with reduction rop (min/max select the lane
%% on lane < acc / lane > acc, as the AArch64 csel fold).
xa_be_wasm_vred_i(Rop, Src, Ety, K, N, Fx, Mc, Acc) ->
    case (K >= N) of
        true -> al_cons(Acc, Mc);
        false ->
            Tb = maps:get("tb", Fx, nil),
            Tc = maps:get("tc", Fx, nil),
            R = xa_be_wasm_vlane_i64(Src, Ety, K, Fx, Mc, Acc),
            A1 = case ((Rop =:= "min") orelse (Rop =:= "max")) of
                true ->
                    xa_be_wasm_asm(
                        al_car(R),
                        lset(Tc),
                        lget(Tc),
                        lget(Tb),
                        lget(Tc),
                        lget(Tb),
                        op(
                            case (Rop =:= "min") of
                                true -> 83;
                                false -> 85
                            end
                        ),
                        select(),
                        lset(Tb)
                    );
                false ->
                    xa_be_wasm_asm(
                        al_car(R),
                        lget(Tb),
                        op(
                            xa_be_wasm_str_case(
                                Rop,
                                ("mul")(126),
                                ("and")(131),
                                ("or")(132),
                                ("xor")(133),
                                ("add")(124),
                                else_(error(("unsupported on wasm32: v.reduce " ++ Rop)))
                            )
                        ),
                        lset(Tb)
                    )
            end,
            xa_be_wasm_vred_i(Rop, Src, Ety, al_wrap((K + 1)), N, Fx, al_cdr(R), A1)
    end.

%% Fold float lanes k..n-1 of src into the f64 accumulator local tf: add/mul in lane order, min/max keeping a NaN
%% accumulator, else taking a NaN lane, else the ordered min/max (the AArch64 kit's fold, bit for bit).
xa_be_wasm_vred_f(Rop, Src, Ety, K, N, Fx, Mc, Acc) ->
    case (K >= N) of
        true -> al_cons(Acc, Mc);
        false ->
            Tf = maps:get("tf", Fx, nil),
            Tf2 = maps:get("tf2", Fx, nil),
            R = xa_be_wasm_vlane_f64(Src, Ety, K, Fx, Mc, Acc),
            A1 = case ((Rop =:= "min") orelse (Rop =:= "max")) of
                true ->
                    xa_be_wasm_asm(
                        al_car(R),
                        lset(Tf2),
                        lget(Tf),
                        lget(Tf2),
                        lget(Tf),
                        lget(Tf),
                        op(98),
                        lget(Tf),
                        lget(Tf2),
                        op(
                            case (Rop =:= "min") of
                                true -> 101;
                                false -> 102
                            end
                        ),
                        op(114),
                        select(),
                        lset(Tf)
                    );
                false ->
                    xa_be_wasm_asm(
                        al_car(R),
                        lset(Tf2),
                        lget(Tf),
                        lget(Tf2),
                        op(
                            xa_be_wasm_str_case(
                                Rop,
                                ("mul")(162),
                                ("add")(160),
                                else_(error(("unsupported on wasm32: v.reduce " ++ Rop)))
                            )
                        ),
                        lset(Tf)
                    )
            end,
            xa_be_wasm_vred_f(Rop, Src, Ety, al_wrap((K + 1)), N, Fx, al_cdr(R), A1)
    end.

%% Keep the reduction accumulator on the stack in lane order, including f32's wide intermediate.
xa_be_wasm_vred_stack(Code, Src, Ety, K, N, Fx, Mc, Acc) ->
    case (K >= N) of
        true -> al_cons(Acc, Mc);
        false ->
            R = case al_truthy(xa_be_wasm_vfl_p(Ety)) of
                true -> xa_be_wasm_vlane_f64(Src, Ety, K, Fx, Mc, Acc);
                false -> xa_be_wasm_vlane_i64(Src, Ety, K, Fx, Mc, Acc)
            end,
            xa_be_wasm_vred_stack(
                Code,
                Src,
                Ety,
                al_wrap((K + 1)),
                N,
                Fx,
                al_cdr(R),
                case (K =:= 0) of
                    true -> al_car(R);
                    false -> al_cons(Code, al_car(R))
                end
            )
    end.

%% Select a stack-fold instruction only where the scalar lane order and operand types stay unchanged.
xa_be_wasm_vred_stack_op(Rop, Ety) ->
    case al_truthy(xa_be_wasm_vfl_p(Ety)) of
        true -> xa_be_wasm_str_case(Rop, ("add")(160), ("mul")(162), else_(nil));
        false ->
            xa_be_wasm_str_case(
                Rop,
                ("add")(124),
                ("mul")(126),
                ("and")(131),
                ("or")(132),
                ("xor")(133),
                else_(nil)
            )
    end.

%% Lower v.reduce (add mul and or xor min max, default add) of all lanes in lane order: integer lanes in i64 then
%% wrapped to the lane width, float lanes in f64 with one final rounding for f32.
xa_be_wasm_emit_vreduce(Ins, Fx, Mc, Acc) ->
    Args = xa_air_inst_args(Ins),
    HasRop = (xa_air_v_op_tag(al_car(Args)) =:= 'imm-sym'),
    Rop = case al_truthy(HasRop) of
        true -> string:lowercase(al_str(xa_air_v_op_arg1(al_car(Args))));
        false -> "add"
    end,
    Rem = case al_truthy(HasRop) of
        true -> al_cdr(Args);
        false -> Args
    end,
    Src = case (xa_air_v_op_tag(al_car(Rem)) =:= 'imm-type') of
        true -> al_nth(1, Rem);
        false -> al_car(Rem)
    end,
    Vi = xa_be_wasm_vinfo(xa_be_wasm_vop_ty(Src, Fx)),
    Ety = al_nth(0, Vi),
    D0 = xa_air_v_dst_name(al_car(xa_air_inst_dsts(Ins))),
    Code = xa_be_wasm_vred_stack_op(Rop, Ety),
    case (not (Code =:= nil orelse Code =:= [])) of
        true -> R = xa_be_wasm_vred_stack(Code, Src, Ety, 0, al_nth(1, Vi), Fx, Mc, Acc),
        A = al_car(R),
        al_cons(case (Ety =:= "f32") of
    true -> xa_be_wasm_set(D0, 125, Fx, al_cons(182, A));
    false -> case (Ety =:= "f64") of
        true -> xa_be_wasm_set(D0, 124, Fx, A);
        false -> xa_be_wasm_set(D0, 126, Fx, xa_be_wasm_wrap(Ety, A))
    end
end, al_cdr(R));
        false -> case al_truthy(xa_be_wasm_vfl_p(Ety)) of
            true -> Tf = maps:get("tf", Fx, nil),
            R0 = xa_be_wasm_vlane_f64(Src, Ety, 0, Fx, Mc, Acc),
            R1 = xa_be_wasm_vred_f(
                Rop,
                Src,
                Ety,
                1,
                al_nth(1, Vi),
                Fx,
                al_cdr(R0),
                xa_obj_wasm_local_set(Tf, al_car(R0))
            ),
            A2 = xa_obj_wasm_local_get(Tf, al_car(R1)),
            al_cons(case (Ety =:= "f32") of
    true -> xa_be_wasm_set(D0, 125, Fx, al_cons(182, A2));
    false -> xa_be_wasm_set(D0, 124, Fx, A2)
end, al_cdr(R1));
            false -> Tb = maps:get("tb", Fx, nil),
            R0_1 = xa_be_wasm_vlane_i64(Src, Ety, 0, Fx, Mc, Acc),
            R1_1 = xa_be_wasm_vred_i(
                Rop,
                Src,
                Ety,
                1,
                al_nth(1, Vi),
                Fx,
                al_cdr(R0_1),
                xa_obj_wasm_local_set(Tb, al_car(R0_1))
            ),
            al_cons(xa_be_wasm_set(D0, 126, Fx, xa_be_wasm_wrap(Ety, xa_obj_wasm_local_get(Tb, al_car(R1_1)))), al_cdr(R1_1))
        end
    end.

%% SIMD128-lowered v.* ops beyond v.load / v.store / v.zeroupper (used by the fail-closed pre-scan).
xa_be_wasm_simd_op_p(Op) ->
    ((Op =:= "v.add") orelse
        (Op =:= "v.sub") orelse
        (Op =:= "v.mul") orelse
        (Op =:= "v.min") orelse
        (Op =:= "v.max") orelse
        (Op =:= "v.and") orelse
        (Op =:= "v.or") orelse
        (Op =:= "v.xor") orelse
        (Op =:= "v.cmpeq") orelse
        (Op =:= "v.cmpgt") orelse
        (Op =:= "v.fma") orelse
        (Op =:= "v.sdot") orelse
        (Op =:= "v.broadcast") orelse
        (Op =:= "v.extract") orelse
        (Op =:= "v.movemask") orelse
        (Op =:= "v.widen") orelse
        (Op =:= "v.reduce") orelse
        (Op =:= "v.div") orelse
        (Op =:= "v.sqrt") orelse
        (Op =:= "v.f16.widen") orelse
        (Op =:= "v.f16.narrow")).

%% Whether op is a v.* vector op (the fail-closed pre-scan width-checks every one of them).
xa_be_wasm_vop_p(Op) ->
    (is_list(Op) andalso (al_len(Op) > 2) andalso (al_sub(Op, 0, 2) =:= "v.")).

%% Whether vector type ty is a 16-byte (vec T N), the only width SIMD128 holds in one v128.
xa_be_wasm_v128_ty_p(Ty) ->
    ((is_list(Ty) andalso Ty =/= []) andalso
        (al_car(Ty) =:= vec) andalso
        (al_nth(3, xa_be_a64_vec_info(Ty)) =:= 16)).

%% Whether any vector type among the dsts types is not 16 bytes wide.
xa_be_wasm_v_wide_dsts_p(Dsts) ->
    case (Dsts =:= nil orelse Dsts =:= []) of
        true -> nil;
        false -> case al_truthy(xa_be_wasm_v_wide_ty_p(xa_air_v_dst_type(al_car(Dsts)))) of
            true -> true;
            false -> xa_be_wasm_v_wide_dsts_p(al_cdr(Dsts))
        end
    end.

%% Whether ty is a (vec T N) type that is not 16 bytes wide (scalar types are never wide).
xa_be_wasm_v_wide_ty_p(Ty) ->
    ((is_list(Ty) andalso Ty =/= []) andalso
        (al_car(Ty) =:= vec) andalso
        (not al_truthy(xa_be_wasm_v128_ty_p(Ty)))).

%% Whether v.* op names a vector type SIMD128 cannot hold: a v.load / v.store whose leading imm-type is not a 16-byte
%% vector, any other v.* op whose leading imm-type or result is a vector of another width (every vector operand is
%% some v.* op's result, so checking all of them covers every operand too).
xa_be_wasm_v_wide_p(Op, Args, Dsts) ->
    A0 = case (is_list(Args) andalso Args =/= []) of
        true -> al_car(Args);
        false -> nil
    end,
    Ty = case (xa_air_v_op_tag(A0) =:= 'imm-type') of
        true -> xa_air_v_op_arg1(A0);
        false -> nil
    end,
    case ((Op =:= "v.load") orelse (Op =:= "v.store")) of
        true -> (not al_truthy(xa_be_wasm_v128_ty_p(Ty)));
        false -> case al_truthy(xa_be_wasm_v_wide_ty_p(Ty)) of
            true -> true;
            false -> xa_be_wasm_v_wide_dsts_p(Dsts)
        end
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

al_pairp([_ | _]) -> true;
al_pairp(_) -> false.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

