% [Alien pure view (erlang) | 28 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xav_rt_strict_unpriv_p/1, xav_make_rt_tables_opts/1, xav_amir_build_jspan_map/2, xav_ubnd_del_mask_loop/3, xav_ubnd_clear_all/1, xav_ubnd_tighten/3, xav_ubnd_step_inst/2, xav_ubnd_branch_edge/5, xav_ubnd_mark_edges/5, xav_amir_jtbl_load_site/5, xav_amir_jtbl_bounds_err/6, xav_amir_rt_callable_p/1, xav_amir_rt_strict_unpriv_p/1, xav_amir_clo_strict_unpriv_p/1, xav_amir_rt_variadic_p/1, xav_amir_call_prov_err/5]).

%% Return true when `rt-tbls` carries the 7th-element `--strict-unpriv` policy flag (slot 5 is Wave-10 `mir-nhr`).
% -spec xav_rt_strict_unpriv_p(list()) -> boolean().
xav_rt_strict_unpriv_p(RtTbls) ->
    ((xav_list_len(RtTbls) >= 7) andalso (not al_null(al_nth(6, RtTbls)))).

%% Construct `rt-tbls` with optional Tier B `--strict-unpriv` capability-free policy enabled (slot 5 = placeholder mir-nhr).
% -spec xav_make_rt_tables_opts(boolean()) -> list().
xav_make_rt_tables_opts(StrictUnpriv) ->
    (xav_make_rt_tables() ++ [#{}, StrictUnpriv]).

%% Build the `xjtbl_* -> exact .data slot span` map from a function's 6th-element jump-table slot manifests.
% -spec xav_amir_build_jspan_map(any(), xai_str_int_map()) -> xai_str_int_map().
xav_amir_build_jspan_map(Jtbls, Acc) ->
    case (not (is_list(Jtbls) andalso Jtbls =/= [])) of
        true -> Acc;
        false ->
            Jt = al_car(Jtbls),
            case ((is_list(Jt) andalso Jt =/= []) andalso is_list(al_car(Jt))) of
                true -> xav_amir_build_jspan_map(al_cdr(Jtbls), al_put(Acc, al_car(Jt), xav_list_len(al_cdr(Jt))));
                false -> xav_amir_build_jspan_map(al_cdr(Jtbls), Acc)
            end
    end.

%% Delete every unsigned upper bound key (40 + r) whose register bit is set in `mask`.
% -spec xav_ubnd_del_mask_loop(xai_fp_map(), integer(), integer()) -> xai_fp_map().
xav_ubnd_del_mask_loop(Fpm, Mask, R) ->
    case ((R >= 16) orelse (Mask =:= 0)) of
        true -> Fpm;
        false -> case ((not ((Mask band xav_bit(R)) =:= 0)) andalso maps:is_key(al_wrap((40 + R)), Fpm)) of
            true -> xav_ubnd_del_mask_loop(maps:remove(al_wrap((40 + R)), Fpm), Mask, al_wrap((R + 1)));
            false -> xav_ubnd_del_mask_loop(Fpm, Mask, al_wrap((R + 1)))
        end
    end.

%% Clear all unsigned upper bounds (fpm keys 40..55), used on catch-handler entry edges.
% -spec xav_ubnd_clear_all(xai_fp_map()) -> xai_fp_map().
xav_ubnd_clear_all(Fpm) ->
    xav_ubnd_del_mask_loop(Fpm, 65535, 0).

%% Tighten GPR `r`'s exclusive unsigned upper bound (`0 <= unsigned(r) < u`, `u > 0`) to `min(old, u)`.
% -spec xav_ubnd_tighten(xai_fp_map(), integer(), integer()) -> xai_fp_map().
xav_ubnd_tighten(Fpm, R, U) ->
    case ((R < 0) orelse (R >= 16) orelse (U =< 0)) of
        true -> Fpm;
        false ->
            K = al_wrap((40 + R)),
            case maps:is_key(K, Fpm) of
                true ->
                    Old = maps:get(K, Fpm, nil),
                    case (U < Old) of
                        true -> al_put(Fpm, K, U);
                        false -> Fpm
                    end;
                false -> al_put(Fpm, K, U)
            end
    end.

%% Compute `1 << sh` for `sh` in `1..31` (logical right shift upper-bound width for `shr-ri`).
% local
% -spec xav_ubnd_pow2(integer()) -> integer().
xav_ubnd_pow2(Sh) ->
    al_wrap((1 bsl (Sh band 63))).

%% Advance per-GPR exclusive unsigned upper bounds (`fpm` keys `40..55`) across one MIR instruction.
%% Opcodes verified against `src/xa_ir_asm.aln`: 1=mov-rr, 4=mov-ri, 10=cmp-ri, 13=test-ri (flag-only),
%% 24=sub-rr, 27=xor-rr, 31=and-ri, 35=shr-ri (logical), 36=sar-ri (signed, clears), 141=movzx-rb,
%% 163=xor-rr32. All other GPR writes clear via fail-closed `xav-gpr-write-superset`.
% -spec xav_ubnd_step_inst(list(), xai_fp_map()) -> xai_fp_map().
xav_ubnd_step_inst(Ins, Fpm) ->
    Op = al_car(Ins),
    case ((Op =:= 0) orelse
        (Op =:= 5) orelse
        (Op =:= 6) orelse
        (Op =:= 7) orelse
        (Op =:= 8) orelse
        (Op =:= 10) orelse
        (Op =:= 13) orelse
        (Op =:= 22) orelse
        (Op =:= 28) orelse
        (Op =:= 21) orelse
        (Op =:= 60)) of
        true -> Fpm;
        false -> case (Op =:= 4) of
            true -> D = al_nth(1, Ins),
            Imm = al_nth(2, Ins),
            case (is_number(Imm) andalso (Imm >= 0) andalso (Imm =< 2147483646)) of
                true -> al_put(Fpm, al_wrap((40 + D)), al_wrap((Imm + 1)));
                false -> xav_ubnd_del_mask_loop(Fpm, xav_bit(D), 0)
            end;
            false -> case (((Op =:= 24) orelse (Op =:= 27) orelse (Op =:= 163)) andalso
                (al_nth(1, Ins) =:= al_nth(2, Ins))) of
                true -> al_put(Fpm, al_wrap((40 + al_nth(1, Ins))), 1);
                false -> case (Op =:= 1) of
                    true -> D_1 = al_nth(1, Ins),
                    S = al_nth(2, Ins),
                    case maps:is_key(al_wrap((40 + S)), Fpm) of
                        true -> al_put(Fpm, al_wrap((40 + D_1)), maps:get(al_wrap((40 + S)), Fpm, nil));
                        false -> xav_ubnd_del_mask_loop(Fpm, xav_bit(D_1), 0)
                    end;
                    false -> case (Op =:= 31) of
                        true -> D_2 = al_nth(1, Ins),
                        M = al_nth(2, Ins),
                        case (is_number(M) andalso (M >= 0) andalso (M =< 2147483646)) of
                            true -> al_put(Fpm, al_wrap((40 + D_2)), al_wrap((M + 1)));
                            false -> xav_ubnd_del_mask_loop(Fpm, xav_bit(D_2), 0)
                        end;
                        false -> case (Op =:= 35) of
                            true -> D_3 = al_nth(1, Ins),
                            K = case is_number(al_nth(2, Ins)) of
                                true -> (al_nth(2, Ins) band 63);
                                false -> 0
                            end,
                            case ((K >= 33) andalso (K =< 63)) of
                                true -> al_put(Fpm, al_wrap((40 + D_3)), xav_ubnd_pow2(al_wrap((64 - K))));
                                false -> xav_ubnd_del_mask_loop(Fpm, xav_bit(D_3), 0)
                            end;
                            false -> case (Op =:= 141) of
                                true -> al_put(Fpm, al_wrap((40 + al_nth(1, Ins))), 256);
                                false -> case ((Op =:= 9) orelse (Op =:= 59)) of
                                    true -> xav_ubnd_del_mask_loop(Fpm, 4039, 0);
                                    false -> case (Op =:= 53) of
                                        true -> xav_ubnd_del_mask_loop(Fpm, 4039, 0);
                                        false -> xav_ubnd_del_mask_loop(Fpm, xav_gpr_write_superset(Ins), 0)
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Detect an adjacent `cmp-ri r, K` (`op 10`, `0 <= K < 2^31`) immediately followed by an unsigned conditional
%% jump (`op 5|6`, cc in ae/a/b/be/e) ending block `[s, e)` with distinct taken and fallthrough blocks.
%% Returns `(values target-blk reg exclusive-ubnd)`, or `(values -1 -1 0)` when no unsigned bound is proved.
% -spec xav_ubnd_branch_edge(xai_inst_vec(), integer(), integer(), xai_str_int_map(), integer()) -> any().
xav_ubnd_branch_edge(Imap, S, E, L2b, FallBlk) ->
    I0 = al_wrap((E - 1)),
    case (I0 < al_wrap((S + 1))) of
        true -> {values, -1, -1, 0};
        false ->
            Ins0 = al_at(Imap, I0),
            Ins1 = al_at(Imap, al_wrap((I0 - 1))),
            Op0 = al_car(Ins0),
            Op1 = al_car(Ins1),
            case (not ((Op1 =:= 10) andalso
                ((Op0 =:= 5) orelse (Op0 =:= 6)) andalso
                is_number(al_nth(1, Ins1)) andalso
                (al_nth(1, Ins1) >= 0) andalso
                (al_nth(1, Ins1) < 16) andalso
                is_number(al_nth(2, Ins1)) andalso
                (al_nth(2, Ins1) >= 0) andalso
                (al_nth(2, Ins1) =< 2147483646))) of
                true -> {values, -1, -1, 0};
                false ->
                    R = al_nth(1, Ins1),
                    K = al_nth(2, Ins1),
                    Cc = al_nth(1, Ins0),
                    Tk = xav_lbl_key(al_nth(2, Ins0)),
                    Tblk = case maps:is_key(Tk, L2b) of
                        true -> maps:get(Tk, L2b, nil);
                        false -> -1
                    end,
                    case ((Tblk < 0) orelse (Tblk =:= FallBlk)) of
                        true -> {values, -1, -1, 0};
                        false -> case ((Cc =:= "ae") andalso (K >= 1)) of
                            true -> {values, FallBlk, R, K};
                            false -> case (Cc =:= "a") of
                                true -> {values, FallBlk, R, al_wrap((K + 1))};
                                false -> case ((Cc =:= "b") andalso (K >= 1)) of
                                    true -> {values, Tblk, R, K};
                                    false -> case (Cc =:= "be") of
                                        true -> {values, Tblk, R, al_wrap((K + 1))};
                                        false -> case (Cc =:= "e") of
                                            true -> {values, Tblk, R, al_wrap((K + 1))};
                                            false -> {values, -1, -1, 0}
                                        end
                                    end
                                end
                            end
                        end
                    end
            end
    end.

%% Apply an unsigned upper-bound refinement `(r < u)` to outgoing edges targeting `tgt-blk`.
% -spec xav_ubnd_mark_edges(xai_edge_list(), integer(), integer(), integer(), xai_edge_list()) -> xai_edge_list().
xav_ubnd_mark_edges(Edges, TgtBlk, R, U, Acc) ->
    case (Edges =:= nil orelse Edges =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Ed = al_car(Edges),
            B = al_car(Ed),
            St = al_cdr(Ed),
            case (B =:= TgtBlk) of
                true ->
                    Nfpm = xav_ubnd_tighten(al_nth(10, St), R, U),
                    xav_ubnd_mark_edges(
                        al_cdr(Edges),
                        TgtBlk,
                        R,
                        U,
                        al_cons(al_cons(B, xav_amir_mk_st(
                            al_nth(0, St),
                            al_nth(1, St),
                            al_nth(2, St),
                            al_nth(3, St),
                            al_nth(4, St),
                            al_nth(5, St),
                            al_nth(6, St),
                            al_nth(7, St),
                            al_nth(8, St),
                            al_nth(9, St),
                            Nfpm
                        )), Acc)
                    );
                false -> xav_ubnd_mark_edges(al_cdr(Edges), TgtBlk, R, U, al_cons(Ed, Acc))
            end
    end.

%% Locate the index of the `(44 dst base idx)` table-load instruction for a jump-table block ending at `e - 1`,
%% returning `(values load-idx tlbl)` or `(values -1 nil)`.
% -spec xav_amir_jtbl_load_site(xai_inst_vec(), integer(), integer(), integer(), integer()) -> any().
xav_amir_jtbl_load_site(Imap, S, Cur, DstReg, Rem) ->
    case ((Cur < S) orelse (Rem < 0)) of
        true -> {values, -1, nil};
        false -> Ins = al_at(Imap, Cur),
        Op = al_car(Ins),
        case ((Op =:= 44) andalso (al_nth(1, Ins) =:= DstReg)) of
            true -> case ((Cur > S) andalso (xav_list_len(Ins) =:= 4)) of
                true ->
                    I2 = al_at(Imap, al_wrap((Cur - 1))),
                    case ((al_car(I2) =:= 15) andalso
                        (al_nth(1, I2) =:= al_nth(2, Ins)) andalso
                        is_list(al_nth(2, I2)) andalso
                        al_truthy(xav_amir_user_ns_p(al_nth(2, I2), "xjtbl_"))) of
                        true -> {values, Cur, al_nth(2, I2)};
                        false -> {values, -1, nil}
                    end;
                false -> {values, -1, nil}
            end;
            false -> case ((Op =:= 9) orelse (Op =:= 59) orelse (Op =:= 53) orelse (Op =:= 54) orelse (Op =:= 55)) of
                true -> {values, -1, nil};
                false -> case (not ((xav_gpr_write_superset(Ins) band xav_bit(DstReg)) =:= 0)) of
                    true -> {values, -1, nil};
                    false -> xav_amir_jtbl_load_site(Imap, S, al_wrap((Cur - 1)), DstReg, al_wrap((Rem - 1)))
                end
            end
        end
    end.

%% Verify pre-step at a jump-table `(44 dst base idx)` load that `0 <= unsigned(idx) < span` holds in `st`.
% -spec xav_amir_jtbl_bounds_err(list(), list(), string(), integer(), string(), integer()) -> string().
xav_amir_jtbl_bounds_err(Ins, St, Tlbl, Span, FnName, Idx) ->
    Ireg = al_nth(3, Ins),
    Fpm = al_nth(10, St),
    K = al_wrap((40 + Ireg)),
    case (Span =< 0) of
        true -> (FnName ++ "@" ++ al_str(Idx) ++ ": jump-table dispatch " ++ Tlbl ++ " has non-positive span");
        false -> case (not maps:is_key(K, Fpm)) of
            true -> (FnName ++ "@" ++ al_str(Idx) ++ ": jump-table dispatch " ++ Tlbl ++ " index " ++ xav_reg_name(Ireg) ++ " not proven in [0, " ++ al_str(Span) ++ ")");
            false -> case (maps:get(K, Fpm, nil) > Span) of
                true -> (FnName ++ "@" ++ al_str(Idx) ++ ": jump-table dispatch " ++ Tlbl ++ " index " ++ xav_reg_name(Ireg) ++ " bound " ++ al_str(maps:get(K, Fpm, nil)) ++ " exceeds table span " ++ al_str(Span));
                false -> ""
            end
        end
    end.

%% Non-prefix runtime lowering/ABI helpers explicitly emitted by AIR/x86-64 lowering for unprivileged user MIR.
% local
% -spec xav_amir_rt_core_allow_p(string()) -> boolean().
xav_amir_rt_core_allow_p(Lbl) ->
    xav_amir_str_in_p(
        Lbl,
        [
            "rt_alloc",
            "rt_alloc_slow",
            "rt_alloc_clo",
            "rt_call_clo",
            "rt_call_clo_vec",
            "rt_tail_guard",
            "rt_tail_guard_chk",
            "rt_unwind_return",
            "rt_bad_ret",
            "rt_arena_enter",
            "rt_arena_exit",
            "rt_arena_exit_mv",
            "rt_arena_unwind_to",
            "rt_arena_unwind_to_depth",
            "rt_gc_oom",
            "rt_div_zero",
            "rt_fx_ovf",
            "rt_type_err",
            "rt_error",
            "rt_fatal_str",
            "rt_sandbox_fuel_err",
            "rt_sandbox_tick",
            "rt_sb_cap_err",
            "rt_sb_stack_err",
            "rt_add2",
            "rt_add2_fold",
            "rt_sub2",
            "rt_sub2_fold",
            "rt_mul2",
            "rt_mul2_fold",
            "rt_div2",
            "rt_mod2",
            "rt_neg",
            "rt_cmp",
            "rt_cmp_i",
            "rt_equal_bool",
            "rt_big_cmp_abs",
            "rt_f64_both",
            "rt_f64_box",
            "rt_f64_box_slow",
            "rt_f64_to_str_raw",
            "rt_f64_unbox",
            "rt_i64_to_val",
            "rt_u64_to_val",
            "rt_val_to_i64",
            "rt_val_to_raw_i64",
            "rt_cstr_to_num",
            "rt_el_core",
            "rt_ryu_ent_mv",
            "rt_crc32c_hw",
            "rt_sha256_blocks_shani",
            "rt_rem_slot",
            "rt_slice_chk",
            "rt_map_get_str_range",
            "rt_str_append2",
            "rt_str_range_eq",
            "rt_str_range_to_str",
            "rt_str_range_to_sym",
            "rt_vref_f64s",
            "rt_vref_i64s",
            "rt_w1d_in_nursery",
            "rt_w1d_vec_writable",
            "rt_w1d_strbuf_writable"
        ]
    ).

%% Public ACR runtime entrypoints emitted by `src/xa_acr_pass.aln` for `--acr` user MIR
%% (excludes scheduler/slab/uring/reactor/ctx/tc/desc internals).
% local
% -spec xav_amir_rt_acr_allow_p(string()) -> boolean().
xav_amir_rt_acr_allow_p(Lbl) ->
    case xav_str_starts_with_p(Lbl, "rt_acr_io_") of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case xav_str_starts_with_p(Lbl, "rt_acr_tcp") of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    case xav_str_starts_with_p(Lbl, "rt_acr_udp_") of
                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                        _ ->
                            case xav_str_starts_with_p(Lbl, "rt_acr_unix_") of
                                AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                _ ->
                                    case xav_str_starts_with_p(Lbl, "rt_acr_node_") of
                                        AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5;
                                        _ ->
                                            case xav_str_starts_with_p(Lbl, "rt_acr_recv") of
                                                AlOr_6 when AlOr_6 =/= nil, AlOr_6 =/= false -> AlOr_6;
                                                _ ->
                                                    xav_amir_str_in_p(
                                                        Lbl,
                                                        [
                                                            "rt_acr_poll",
                                                            "rt_acr_spawn",
                                                            "rt_acr_send",
                                                            "rt_acr_send_move",
                                                            "rt_acr_self",
                                                            "rt_acr_link",
                                                            "rt_acr_unlink",
                                                            "rt_acr_monitor",
                                                            "rt_acr_demonitor",
                                                            "rt_acr_trap_exit",
                                                            "rt_acr_exit_signal",
                                                            "rt_acr_pid_alive",
                                                            "rt_acr_future",
                                                            "rt_acr_force",
                                                            "rt_acr_pmap",
                                                            "rt_acr_pmap_vec",
                                                            "rt_acr_pfold",
                                                            "rt_acr_par_run",
                                                            "rt_acr_monotonic_ns",
                                                            "rt_acr_epoll_wait_fd"
                                                        ]
                                                    )
                                            end
                                    end
                            end
                    end
            end
    end.

%% Tier A (default): true when `lbl` is an audited user-callable `rt_*` runtime entrypoint.
%% Rejects all `rt_pal_*`, `rt_gc_run`, `rt_old_alloc`, `rt_w1s_*`, `rt_w2s_*`, `rt_w2p_*`,
%% `rt_acr_reactor_*`, `rt_acr_slab_*`, `rt_acr_uring_*`, `rt_acr_ctx_*`, `rt_lib_*`, `rt_perm_*`,
%% `rt_clone_thread`, `rt_jit_invoke_tramp`, and any uncatalogued runtime symbol.
% -spec xav_amir_rt_callable_p(any()) -> boolean().
xav_amir_rt_callable_p(Lbl) ->
    case (not is_list(Lbl)) of
        true -> nil;
        false -> case (not al_truthy(xav_str_starts_with_p(Lbl, "rt_"))) of
            true -> true;
            false -> case al_truthy(xav_amir_internal_unwind_p(Lbl)) of
                true -> nil;
                false -> case al_truthy(xav_amir_rt_data_lbl_p(Lbl)) of
                    true -> nil;
                    false -> case al_truthy(xav_trap_label_p(Lbl)) of
                        true -> true;
                        false -> case al_truthy(xav_str_starts_with_p(Lbl, "rt_b_")) of
                            true -> true;
                            false -> case al_truthy(xav_str_starts_with_p(Lbl, "rt_err_")) of
                                true -> true;
                                false -> case al_truthy(xav_str_starts_with_p(Lbl, "rt_prim_")) of
                                    true -> true;
                                    false -> case al_truthy(xav_str_starts_with_p(Lbl, "rt_fbip_")) of
                                        true -> true;
                                        false -> case al_truthy(xav_str_starts_with_p(Lbl, "rt_ffi_")) of
                                            true -> true;
                                            false -> case al_truthy(xav_str_starts_with_p(Lbl, "rt_acr_")) of
                                                true -> xav_amir_rt_acr_allow_p(Lbl);
                                                false -> xav_amir_rt_core_allow_p(Lbl)
                                            end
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

%% True when a `rt_b_*` or `rt_clo_*` suffix names an effectful builtin (IO/FS/Net/Exec/Actors/JIT/FFI).
% local
% -spec xav_amir_effectful_builtin_suffix_p(string()) -> boolean().
xav_amir_effectful_builtin_suffix_p(Suf) ->
    case xav_str_starts_with_p(Suf, "sys_") of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case xav_str_starts_with_p(Suf, "tcp_") of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    case xav_str_starts_with_p(Suf, "tcp6_") of
                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                        _ ->
                            case xav_str_starts_with_p(Suf, "udp_") of
                                AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                _ ->
                                    case xav_str_starts_with_p(Suf, "unix_") of
                                        AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5;
                                        _ ->
                                            case xav_str_starts_with_p(Suf, "node_") of
                                                AlOr_6 when AlOr_6 =/= nil, AlOr_6 =/= false -> AlOr_6;
                                                _ ->
                                                    case xav_str_starts_with_p(Suf, "proc_") of
                                                        AlOr_7 when AlOr_7 =/= nil, AlOr_7 =/= false -> AlOr_7;
                                                        _ ->
                                                            case xav_str_starts_with_p(Suf, "fd_") of
                                                                AlOr_8 when AlOr_8 =/= nil, AlOr_8 =/= false -> AlOr_8;
                                                                _ ->
                                                                    case xav_str_starts_with_p(Suf, "shm_") of
                                                                        AlOr_9 when AlOr_9 =/= nil, AlOr_9 =/= false -> AlOr_9;
                                                                        _ ->
                                                                            case xav_str_starts_with_p(Suf, "uring_") of
                                                                                AlOr_10 when AlOr_10 =/= nil, AlOr_10 =/= false -> AlOr_10;
                                                                                _ ->
                                                                                    case xav_str_starts_with_p(Suf, "ffi_") of
                                                                                        AlOr_11 when AlOr_11 =/= nil, AlOr_11 =/= false -> AlOr_11;
                                                                                        _ ->
                                                                                            case xav_str_starts_with_p(Suf, "xa_jit_") of
                                                                                                AlOr_12 when AlOr_12 =/= nil, AlOr_12 =/= false -> AlOr_12;
                                                                                                _ ->
                                                                                                    case xav_str_starts_with_p(Suf, "print") of
                                                                                                        AlOr_13 when AlOr_13 =/= nil, AlOr_13 =/= false -> AlOr_13;
                                                                                                        _ ->
                                                                                                            case xav_str_starts_with_p(Suf, "read_") of
                                                                                                                AlOr_14 when AlOr_14 =/= nil, AlOr_14 =/= false -> AlOr_14;
                                                                                                                _ ->
                                                                                                                    case xav_str_starts_with_p(Suf, "write_") of
                                                                                                                        AlOr_15 when AlOr_15 =/= nil, AlOr_15 =/= false -> AlOr_15;
                                                                                                                        _ ->
                                                                                                                            case xav_str_starts_with_p(Suf, "append_file") of
                                                                                                                                AlOr_16 when AlOr_16 =/= nil, AlOr_16 =/= false -> AlOr_16;
                                                                                                                                _ ->
                                                                                                                                    case xav_str_starts_with_p(Suf, "bytes_write_file") of
                                                                                                                                        AlOr_17 when AlOr_17 =/= nil, AlOr_17 =/= false -> AlOr_17;
                                                                                                                                        _ ->
                                                                                                                                            case xav_str_starts_with_p(Suf, "mmap_") of
                                                                                                                                                AlOr_18 when AlOr_18 =/= nil, AlOr_18 =/= false -> AlOr_18;
                                                                                                                                                _ ->
                                                                                                                                                    case xav_str_starts_with_p(Suf, "spawn") of
                                                                                                                                                        AlOr_19 when AlOr_19 =/= nil, AlOr_19 =/= false -> AlOr_19;
                                                                                                                                                        _ ->
                                                                                                                                                            case xav_str_starts_with_p(Suf, "send") of
                                                                                                                                                                AlOr_20 when AlOr_20 =/= nil, AlOr_20 =/= false -> AlOr_20;
                                                                                                                                                                _ ->
                                                                                                                                                                    case xav_str_starts_with_p(Suf, "recv") of
                                                                                                                                                                        AlOr_21 when AlOr_21 =/= nil, AlOr_21 =/= false -> AlOr_21;
                                                                                                                                                                        _ ->
                                                                                                                                                                            case xav_str_starts_with_p(Suf, "monitor") of
                                                                                                                                                                                AlOr_22 when AlOr_22 =/= nil, AlOr_22 =/= false -> AlOr_22;
                                                                                                                                                                                _ ->
                                                                                                                                                                                    case xav_str_starts_with_p(Suf, "demonitor") of
                                                                                                                                                                                        AlOr_23 when AlOr_23 =/= nil, AlOr_23 =/= false -> AlOr_23;
                                                                                                                                                                                        _ ->
                                                                                                                                                                                            case xav_str_starts_with_p(Suf, "link") of
                                                                                                                                                                                                AlOr_24 when AlOr_24 =/= nil, AlOr_24 =/= false -> AlOr_24;
                                                                                                                                                                                                _ ->
                                                                                                                                                                                                    case xav_str_starts_with_p(Suf, "unlink") of
                                                                                                                                                                                                        AlOr_25 when AlOr_25 =/= nil, AlOr_25 =/= false -> AlOr_25;
                                                                                                                                                                                                        _ ->
                                                                                                                                                                                                            case xav_str_starts_with_p(Suf, "trap_exit") of
                                                                                                                                                                                                                AlOr_26 when AlOr_26 =/= nil, AlOr_26 =/= false -> AlOr_26;
                                                                                                                                                                                                                _ ->
                                                                                                                                                                                                                    case xav_str_starts_with_p(Suf, "exit_signal") of
                                                                                                                                                                                                                        AlOr_27 when AlOr_27 =/= nil, AlOr_27 =/= false -> AlOr_27;
                                                                                                                                                                                                                        _ ->
                                                                                                                                                                                                                            case xav_str_starts_with_p(Suf, "pid_alive") of
                                                                                                                                                                                                                                AlOr_28 when AlOr_28 =/= nil, AlOr_28 =/= false -> AlOr_28;
                                                                                                                                                                                                                                _ ->
                                                                                                                                                                                                                                    case xav_str_starts_with_p(Suf, "self") of
                                                                                                                                                                                                                                        AlOr_29 when AlOr_29 =/= nil, AlOr_29 =/= false -> AlOr_29;
                                                                                                                                                                                                                                        _ ->
                                                                                                                                                                                                                                            case xav_str_starts_with_p(Suf, "sleep") of
                                                                                                                                                                                                                                                AlOr_30 when AlOr_30 =/= nil, AlOr_30 =/= false -> AlOr_30;
                                                                                                                                                                                                                                                _ ->
                                                                                                                                                                                                                                                    case xav_str_starts_with_p(Suf, "monotonic_") of
                                                                                                                                                                                                                                                        AlOr_31 when AlOr_31 =/= nil, AlOr_31 =/= false -> AlOr_31;
                                                                                                                                                                                                                                                        _ ->
                                                                                                                                                                                                                                                            case xav_str_starts_with_p(Suf, "wall_") of
                                                                                                                                                                                                                                                                AlOr_32 when AlOr_32 =/= nil, AlOr_32 =/= false -> AlOr_32;
                                                                                                                                                                                                                                                                _ ->
                                                                                                                                                                                                                                                                    case xav_str_starts_with_p(Suf, "cli_args") of
                                                                                                                                                                                                                                                                        AlOr_33 when AlOr_33 =/= nil, AlOr_33 =/= false -> AlOr_33;
                                                                                                                                                                                                                                                                        _ ->
                                                                                                                                                                                                                                                                            case xav_str_starts_with_p(Suf, "getenv") of
                                                                                                                                                                                                                                                                                AlOr_34 when AlOr_34 =/= nil, AlOr_34 =/= false -> AlOr_34;
                                                                                                                                                                                                                                                                                _ ->
                                                                                                                                                                                                                                                                                    case xav_str_starts_with_p(Suf, "future") of
                                                                                                                                                                                                                                                                                        AlOr_35 when AlOr_35 =/= nil, AlOr_35 =/= false -> AlOr_35;
                                                                                                                                                                                                                                                                                        _ ->
                                                                                                                                                                                                                                                                                            case xav_str_starts_with_p(Suf, "force") of
                                                                                                                                                                                                                                                                                                AlOr_36 when AlOr_36 =/= nil, AlOr_36 =/= false -> AlOr_36;
                                                                                                                                                                                                                                                                                                _ ->
                                                                                                                                                                                                                                                                                                    case xav_str_starts_with_p(Suf, "par_run") of
                                                                                                                                                                                                                                                                                                        AlOr_37 when AlOr_37 =/= nil, AlOr_37 =/= false -> AlOr_37;
                                                                                                                                                                                                                                                                                                        _ ->
                                                                                                                                                                                                                                                                                                            case xav_str_starts_with_p(Suf, "pmap") of
                                                                                                                                                                                                                                                                                                                AlOr_38 when AlOr_38 =/= nil, AlOr_38 =/= false -> AlOr_38;
                                                                                                                                                                                                                                                                                                                _ ->
                                                                                                                                                                                                                                                                                                                    case xav_str_starts_with_p(Suf, "pfold") of
                                                                                                                                                                                                                                                                                                                        AlOr_39 when AlOr_39 =/= nil, AlOr_39 =/= false -> AlOr_39;
                                                                                                                                                                                                                                                                                                                        _ ->
                                                                                                                                                                                                                                                                                                                            case xav_str_starts_with_p(Suf, "xa_try") of
                                                                                                                                                                                                                                                                                                                                AlOr_40 when AlOr_40 =/= nil, AlOr_40 =/= false -> AlOr_40;
                                                                                                                                                                                                                                                                                                                                _ ->
                                                                                                                                                                                                                                                                                                                                    case xav_str_starts_with_p(Suf, "eval") of
                                                                                                                                                                                                                                                                                                                                        AlOr_41 when AlOr_41 =/= nil, AlOr_41 =/= false -> AlOr_41;
                                                                                                                                                                                                                                                                                                                                        _ ->
                                                                                                                                                                                                                                                                                                                                            case xav_str_starts_with_p(Suf, "load") of
                                                                                                                                                                                                                                                                                                                                                AlOr_42 when AlOr_42 =/= nil, AlOr_42 =/= false -> AlOr_42;
                                                                                                                                                                                                                                                                                                                                                _ ->
                                                                                                                                                                                                                                                                                                                                                    xav_str_starts_with_p(Suf, "exit")
                                                                                                                                                                                                                                                                                                                                            end
                                                                                                                                                                                                                                                                                                                                    end
                                                                                                                                                                                                                                                                                                                            end
                                                                                                                                                                                                                                                                                                                    end
                                                                                                                                                                                                                                                                                                            end
                                                                                                                                                                                                                                                                                                    end
                                                                                                                                                                                                                                                                                            end
                                                                                                                                                                                                                                                                                    end
                                                                                                                                                                                                                                                                            end
                                                                                                                                                                                                                                                                    end
                                                                                                                                                                                                                                                            end
                                                                                                                                                                                                                                                    end
                                                                                                                                                                                                                                            end
                                                                                                                                                                                                                                    end
                                                                                                                                                                                                                            end
                                                                                                                                                                                                                    end
                                                                                                                                                                                                            end
                                                                                                                                                                                                    end
                                                                                                                                                                                            end
                                                                                                                                                                                    end
                                                                                                                                                                            end
                                                                                                                                                                    end
                                                                                                                                                            end
                                                                                                                                                    end
                                                                                                                                            end
                                                                                                                                    end
                                                                                                                            end
                                                                                                                    end
                                                                                                            end
                                                                                                    end
                                                                                            end
                                                                                    end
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

%% Tier B (`--strict-unpriv`): true when `lbl` is permitted in capability-free pure unprivileged MIR.
%% Rejects all `rt_ffi_*`, `rt_fbip_ffi_*`, `rt_acr_*`, and effectful `rt_b_*` entrypoints.
% -spec xav_amir_rt_strict_unpriv_p(any()) -> boolean().
xav_amir_rt_strict_unpriv_p(Lbl) ->
    case (not al_truthy(xav_amir_rt_callable_p(Lbl))) of
        true -> nil;
        false -> case (not is_list(Lbl)) of
            true -> nil;
            false -> case (not al_truthy(xav_str_starts_with_p(Lbl, "rt_"))) of
                true -> true;
                false -> case al_truthy(xav_str_starts_with_p(Lbl, "rt_ffi_")) of
                    true -> nil;
                    false -> case al_truthy(xav_str_starts_with_p(Lbl, "rt_fbip_ffi_")) of
                        true -> nil;
                        false -> case al_truthy(xav_str_starts_with_p(Lbl, "rt_acr_")) of
                            true -> nil;
                            false -> case al_truthy(xav_str_starts_with_p(Lbl, "rt_b_")) of
                                true -> (not al_truthy(xav_amir_effectful_builtin_suffix_p(al_sub(Lbl, 5, al_len(Lbl)))));
                                false -> true
                            end
                        end
                    end
                end
            end
        end
    end.

%% Tier B (`--strict-unpriv`): true when static builtin closure `lbl` (`rt_clo_*`) is pure and may be materialized.
% -spec xav_amir_clo_strict_unpriv_p(any()) -> boolean().
xav_amir_clo_strict_unpriv_p(Lbl) ->
    case (not is_list(Lbl)) of
        true -> true;
        false -> case al_truthy(xav_str_starts_with_p(Lbl, "rt_acr_clo_")) of
            true -> nil;
            false -> case (not al_truthy(xav_str_starts_with_p(Lbl, "rt_clo_"))) of
                true -> true;
                false -> (not al_truthy(xav_amir_effectful_builtin_suffix_p(al_sub(Lbl, 7, al_len(Lbl)))))
            end
        end
    end.

%% Variadic `(rdi=argc, rsi=argv)` runtime helpers matching `xa-be-x64-rt-variadic-p`.
% -spec xav_amir_rt_variadic_p(string()) -> boolean().
xav_amir_rt_variadic_p(Lbl) ->
    xav_amir_str_in_p(
        Lbl,
        [
            "rt_b_append",
            "rt_b_apply",
            "rt_b_add",
            "rt_b_error",
            "rt_b_funcall",
            "rt_b_fx_sub_v",
            "rt_b_list",
            "rt_b_mul",
            "rt_b_map_new",
            "rt_b_print",
            "rt_b_print_err",
            "rt_b_string_append",
            "rt_b_sub",
            "rt_b_vec",
            "rt_b_xa_jit_sandbox",
            "rt_b_xa_jit_sandbox_stats",
            "rt_b_xa_jit_sandbox_isolated"
        ]
    ).

%% Check staged-argument frame window for `(count-reg, base-reg)`: fails closed unless `count-reg` has a proven
%% unsigned upper bound `N = ub - 1`. When `N == 0`, `base-reg` is never dereferenced; when `N > 0`, `base-reg`
%% MUST be a tracked frame pointer at an aligned offset inside the counted GC-slot window `[rbp - 8*(nslots+1) .. rbp - 8)`
%% whose entire non-wrapping footprint `[off .. off + 8*N)` stays strictly below `-8`.
% local
% -spec xav_amir_staged_window_err(list(), integer(), integer(), string(), string(), integer()) -> string().
xav_amir_staged_window_err(St, CntReg, BaseReg, Tgt, FnName, Idx) ->
    Fpm = al_nth(10, St),
    Flags = al_nth(2, St),
    Framed = xav_flag_p(Flags, 1),
    HasPushi = xav_flag_p(Flags, 2),
    Nslots = al_nth(1, St),
    Be = al_map_get_or(Fpm, BaseReg, nil),
    Ck = al_wrap((40 + CntReg)),
    case (not maps:is_key(Ck, Fpm)) of
        true -> (FnName ++ "@" ++ al_str(Idx) ++ ": staged-array count in " ++ xav_reg_name(CntReg) ++ " has no proven upper bound for " ++ Tgt);
        false -> MaxCnt = al_wrap((maps:get(Ck, Fpm, nil) - 1)),
        case (MaxCnt =< 0) of
            true -> "";
            false -> case ((Be =:= nil orelse Be =:= []) orelse
                (not al_truthy(Framed)) orelse
                (not al_truthy(HasPushi)) orelse
                (not is_number(Be))) of
                true -> (FnName ++ "@" ++ al_str(Idx) ++ ": staged-array base in " ++ xav_reg_name(BaseReg) ++ " is not a counted frame pointer for " ++ Tgt);
                false -> RbpOff = al_wrap((Be + 8)),
                GcLo = al_wrap((-8 * al_wrap((Nslots + 1)))),
                case ((RbpOff < GcLo) orelse (RbpOff >= -8) orelse (not ((RbpOff band 7) =:= 0))) of
                    true -> (FnName ++ "@" ++ al_str(Idx) ++ ": staged-array base [rbp" ++ al_str(RbpOff) ++ "] outside counted GC window for " ++ Tgt);
                    false -> case (al_wrap((RbpOff + al_wrap((8 * MaxCnt)))) > -8) of
                        true -> (FnName ++ "@" ++ al_str(Idx) ++ ": staged-array footprint [rbp" ++ al_str(RbpOff) ++ " + " ++ al_str(al_wrap((8 * MaxCnt))) ++ ") overlaps protected frame header for " ++ Tgt);
                        false -> ""
                    end
                end
            end
        end
    end.

%% Check one SysV/closure argument register `r` at a call/jmp to `tgt` (or indirect when `tgt` is nil).
% local
% -spec xav_amir_check_arg_reg(integer(), list(), any(), integer(), integer(), integer(), string(), integer()) -> string().
xav_amir_check_arg_reg(R, St, Tgt, AllowFrameR, AllowElblR, AllowTcR, FnName, Idx) ->
    Fpm = al_nth(10, St),
    Bit = xav_bit(R),
    Tstr = case (Tgt =:= nil orelse Tgt =:= []) of
        true -> "<indirect>";
        false -> al_str(Tgt)
    end,
    case ((not (R =:= AllowTcR)) andalso maps:is_key(al_wrap((R + 16)), Fpm)) of
        true -> (FnName ++ "@" ++ al_str(Idx) ++ ": thread-context pointer passed in " ++ xav_reg_name(R) ++ " to " ++ Tstr);
        false -> case (not ((al_map_get_or(Fpm, 36, 0) band Bit) =:= 0)) of
            true -> (FnName ++ "@" ++ al_str(Idx) ++ ": local code label passed in " ++ xav_reg_name(R) ++ " to " ++ Tstr);
            false -> case ((not (R =:= AllowElblR)) andalso (not ((al_map_get_or(Fpm, 37, 0) band Bit) =:= 0))) of
                true -> (FnName ++ "@" ++ al_str(Idx) ++ ": rip-relative label address passed in " ++ xav_reg_name(R) ++ " to " ++ Tstr);
                false -> case ((not (R =:= AllowFrameR)) andalso maps:is_key(R, Fpm)) of
                    true -> (FnName ++ "@" ++ al_str(Idx) ++ ": frame pointer passed in " ++ xav_reg_name(R) ++ " to " ++ Tstr);
                    false -> ""
                end
            end
        end
    end.

%% Check a list of argument registers for provenance leaks at a call/jmp site.
% local
% -spec xav_amir_check_arg_regs(xai_int_list(), list(), any(), integer(), integer(), integer(), string(), integer()) -> string().
xav_amir_check_arg_regs(Regs, St, Tgt, AllowFrameR, AllowElblR, AllowTcR, FnName, Idx) ->
    case (Regs =:= nil orelse Regs =:= []) of
        true -> "";
        false ->
            E = xav_amir_check_arg_reg(al_car(Regs), St, Tgt, AllowFrameR, AllowElblR, AllowTcR, FnName, Idx),
            case (not (E =:= "")) of
                true -> E;
                false -> xav_amir_check_arg_regs(al_cdr(Regs), St, Tgt, AllowFrameR, AllowElblR, AllowTcR, FnName, Idx)
            end
    end.

%% Map fixed arity `n` (0..6) to the x86-64 System V GPR argument registers read by the callee.
% local
% -spec xav_amir_arity_regs(integer()) -> xai_int_list().
xav_amir_arity_regs(N) ->
    case N of
        0 -> nil;
        1 -> [7];
        2 -> [7, 6];
        3 -> [7, 6, 2];
        4 -> [7, 6, 2, 1];
        5 -> [7, 6, 2, 1, 8];
        _ -> [7, 6, 2, 1, 8, 9]
    end.

%% Exact fixed arity for `rt_b_*` helpers (low char buckets 'a'..'i', mirroring `xa-be-x64-rt-fixed-arity-b-lo`).
% local
% -spec xav_amir_rt_arity_b_lo(string(), integer()) -> integer().
xav_amir_rt_arity_b_lo(Nm, C5) ->
    case C5 of
        97 -> case (Nm =:= "rt_b_assoc") of
            true -> 2;
            false -> case (Nm =:= "rt_b_append_file") of
                true -> 2;
                false -> case (Nm =:= "rt_b_at") of
                    true -> 2;
                    false -> -1
                end
            end
        end;
        98 -> case ((Nm =:= "rt_b_bytes_byte") orelse
            (Nm =:= "rt_b_bytes_u32") orelse
            (Nm =:= "rt_b_bytes_u64") orelse
            (Nm =:= "rt_b_bytes_concat") orelse
            (Nm =:= "rt_b_bytes_crc32c")) of
            true -> 1;
            false -> case ((Nm =:= "rt_b_bytes_u32_at") orelse
                (Nm =:= "rt_b_bytes_u64_at") orelse
                (Nm =:= "rt_b_bytes_i64_at") orelse
                (Nm =:= "rt_b_bytes_u16_at") orelse
                (Nm =:= "rt_b_bytes_u56_at") orelse
                (Nm =:= "rt_b_bytes_u16be_at") orelse
                (Nm =:= "rt_b_bytes_u32be_at") orelse
                (Nm =:= "rt_b_bytes_f64_at") orelse
                (Nm =:= "rt_b_bytes_f32_at") orelse
                (Nm =:= "rt_b_bytes_f64be_at") orelse
                (Nm =:= "rt_b_bytes_skip_ws") orelse
                (Nm =:= "rt_b_bytes_find_non_ascii") orelse
                (Nm =:= "rt_b_bytes_scan_atom")) of
                true -> 2;
                false -> case ((Nm =:= "rt_b_bytes_patch_u32") orelse
                    (Nm =:= "rt_b_bytes_write_file") orelse
                    (Nm =:= "rt_b_bytes_find_byte")) of
                    true -> 3;
                    false -> -1
                end
            end
        end;
        99 -> case (Nm =:= "rt_b_cons") of
            true -> 2;
            false -> case (Nm =:= "rt_b_char_code_at") of
                true -> 2;
                false -> case (Nm =:= "rt_b_cli_args") of
                    true -> 0;
                    false -> case ((Nm =:= "rt_b_car") orelse
                        (Nm =:= "rt_b_cdr") orelse
                        (Nm =:= "rt_b_cadr") orelse
                        (Nm =:= "rt_b_cddr") orelse
                        (Nm =:= "rt_b_caar") orelse
                        (Nm =:= "rt_b_cdar") orelse
                        (Nm =:= "rt_b_char_code")) of
                        true -> 1;
                        false -> -1
                    end
                end
            end
        end;
        101 -> case ((Nm =:= "rt_b_eq") orelse (Nm =:= "rt_b_equal") orelse (Nm =:= "rt_b_elt")) of
            true -> 2;
            false -> -1
        end;
        102 -> case ((Nm =:= "rt_b_functionp") orelse
            (Nm =:= "rt_b_futurep") orelse
            (Nm =:= "rt_b_f64p") orelse
            (Nm =:= "rt_b_f64_vecp") orelse
            (Nm =:= "rt_b_f32_vecp") orelse
            (Nm =:= "rt_b_f64") orelse
            (Nm =:= "rt_b_f64_to_int") orelse
            (Nm =:= "rt_b_f64_to_str") orelse
            (Nm =:= "rt_b_f64_sqrt") orelse
            (Nm =:= "rt_b_format_sexp") orelse
            (Nm =:= "rt_b_format_program") orelse
            (Nm =:= "rt_b_force") orelse
            (Nm =:= "rt_b_future") orelse
            (Nm =:= "rt_b_f64_vec_from_list") orelse
            (Nm =:= "rt_b_f64_vec_len") orelse
            (Nm =:= "rt_b_f64_vec_sum") orelse
            (Nm =:= "rt_b_f32_vec_from_list") orelse
            (Nm =:= "rt_b_f32_vec_len") orelse
            (Nm =:= "rt_b_f32_vec_sum")) of
            true -> 1;
            false -> case ((Nm =:= "rt_b_f64_vec_axpy") orelse
                (Nm =:= "rt_b_f64_vec_set") orelse
                (Nm =:= "rt_b_f32_vec_set")) of
                true -> 3;
                false -> case (al_truthy(xav_str_starts_with_p(Nm, "rt_b_fx")) orelse
                    al_truthy(xav_str_starts_with_p(Nm, "rt_b_f64_")) orelse
                    al_truthy(xav_str_starts_with_p(Nm, "rt_b_f32_"))) of
                    true -> 2;
                    false -> -1
                end
            end
        end;
        103 -> case ((Nm =:= "rt_b_gt") orelse (Nm =:= "rt_b_ge") orelse (Nm =:= "rt_b_get")) of
            true -> 2;
            false -> -1
        end;
        104 -> case ((Nm =:= "rt_b_hmac_sha256") orelse (Nm =:= "rt_b_has")) of
            true -> 2;
            false -> -1
        end;
        105 -> case ((Nm =:= "rt_b_int") orelse
            (Nm =:= "rt_b_i64_vecp") orelse
            (Nm =:= "rt_b_i32_vecp") orelse
            (Nm =:= "rt_b_i64_vec_from_list") orelse
            (Nm =:= "rt_b_i64_vec_len") orelse
            (Nm =:= "rt_b_i64_vec_sum") orelse
            (Nm =:= "rt_b_i32_vec_from_list") orelse
            (Nm =:= "rt_b_i32_vec_len") orelse
            (Nm =:= "rt_b_i32_vec_sum")) of
            true -> 1;
            false -> case ((Nm =:= "rt_b_i64_vec_set") orelse (Nm =:= "rt_b_i32_vec_set")) of
                true -> 3;
                false -> case (al_truthy(xav_str_starts_with_p(Nm, "rt_b_i64_vec_")) orelse
                    al_truthy(xav_str_starts_with_p(Nm, "rt_b_i32_vec_"))) of
                    true -> 2;
                    false -> -1
                end
            end
        end;
        _ -> -1
    end.

%% Exact fixed arity for `rt_b_*` helpers (high char buckets 'l'..'x', mirroring `xa-be-x64-rt-fixed-arity-b-hi`).
% local
% -spec xav_amir_rt_arity_b_hi(string(), integer()) -> integer().
xav_amir_rt_arity_b_hi(Nm, C5) ->
    case C5 of
        108 -> case ((Nm =:= "rt_b_len") orelse (Nm =:= "rt_b_length")) of
            true -> 1;
            false -> case ((Nm =:= "rt_b_lt") orelse (Nm =:= "rt_b_le")) of
                true -> 2;
                false -> -1
            end
        end;
        109 -> case (Nm =:= "rt_b_make_map") of
            true -> 0;
            false -> case (Nm =:= "rt_b_monotonic_ns") of
                true -> 0;
                false -> case (Nm =:= "rt_b_map_put") of
                    true -> 3;
                    false -> case ((Nm =:= "rt_b_mapp") orelse
                        (Nm =:= "rt_b_map_len") orelse
                        (Nm =:= "rt_b_map_keys") orelse
                        (Nm =:= "rt_b_map_from_pairs") orelse
                        (Nm =:= "rt_b_mmap_file") orelse
                        (Nm =:= "rt_b_monitor")) of
                        true -> 1;
                        false -> case ((Nm =:= "rt_b_map_get") orelse
                            (Nm =:= "rt_b_map_has") orelse
                            (Nm =:= "rt_b_map_del") orelse
                            (Nm =:= "rt_b_map_get_raw") orelse
                            (Nm =:= "rt_b_map_has_raw") orelse
                            (Nm =:= "rt_b_map_get_sym_raw") orelse
                            (Nm =:= "rt_b_map_has_sym_raw") orelse
                            (Nm =:= "rt_b_map_merge") orelse
                            (Nm =:= "rt_b_member") orelse
                            (Nm =:= "rt_b_make_pid")) of
                            true -> 2;
                            false -> -1
                        end
                    end
                end
            end
        end;
        110 -> case (Nm =:= "rt_b_nth") of
            true -> 2;
            false -> case ((Nm =:= "rt_b_null") orelse
                (Nm =:= "rt_b_not") orelse
                (Nm =:= "rt_b_numberp") orelse
                (Nm =:= "rt_b_number_to_string")) of
                true -> 1;
                false -> case ((Nm =:= "rt_b_num_eq") orelse (Nm =:= "rt_b_node_listen")) of
                    true -> 2;
                    false -> case (Nm =:= "rt_b_node_connect") of
                        true -> 3;
                        false -> -1
                    end
                end
            end
        end;
        112 -> case (Nm =:= "rt_b_pvec_new") of
            true -> 0;
            false -> case (Nm =:= "rt_b_put") of
                true -> 3;
                false -> case (Nm =:= "rt_b_pfold") of
                    true -> 4;
                    false -> case ((Nm =:= "rt_b_pairp") orelse
                        (Nm =:= "rt_b_pidp") orelse
                        (Nm =:= "rt_b_parse_lisp") orelse
                        (Nm =:= "rt_b_par_run") orelse
                        (Nm =:= "rt_b_proc_spawn") orelse
                        (Nm =:= "rt_b_proc_read_line") orelse
                        (Nm =:= "rt_b_proc_wait") orelse
                        (Nm =:= "rt_b_pvecp") orelse
                        (Nm =:= "rt_b_pvec_len")) of
                        true -> 1;
                        false -> case ((Nm =:= "rt_b_pmap") orelse
                            (Nm =:= "rt_b_pmap_vec") orelse
                            (Nm =:= "rt_b_proc_write") orelse
                            (Nm =:= "rt_b_pvec_ref") orelse
                            (Nm =:= "rt_b_pvec_push")) of
                            true -> 2;
                            false -> -1
                        end
                    end
                end
            end
        end;
        114 -> case ((Nm =:= "rt_b_read_line") orelse (Nm =:= "rt_b_recv") orelse (Nm =:= "rt_b_recv_stash_take")) of
            true -> 0;
            false -> case ((Nm =:= "rt_b_reverse") orelse
                (Nm =:= "rt_b_read_file") orelse
                (Nm =:= "rt_b_sys_random_bytes") orelse
                (Nm =:= "rt_b_recv_timeout") orelse
                (Nm =:= "rt_b_recv_deadline") orelse
                (Nm =:= "rt_b_recv_mbox_raw") orelse
                (Nm =:= "rt_b_recv_stash_put")) of
                true -> 1;
                false -> -1
            end
        end;
        115 -> case ((Nm =:= "rt_b_sys_argv") orelse
            (Nm =:= "rt_b_sys_time_ns") orelse
            (Nm =:= "rt_b_sys_getcwd") orelse
            (Nm =:= "rt_b_self") orelse
            (Nm =:= "rt_b_strbuf_new")) of
            true -> 0;
            false -> case (Nm =:= "rt_b_sys_fd_write_bytes") of
                true -> 4;
                false -> case ((Nm =:= "rt_b_substring") orelse
                    (Nm =:= "rt_b_string_eq_at") orelse
                    (Nm =:= "rt_b_string_find") orelse
                    (Nm =:= "rt_b_slice") orelse
                    (Nm =:= "rt_b_shm_ring_call") orelse
                    (Nm =:= "rt_b_sys_fd_read_ptr") orelse
                    (Nm =:= "rt_b_sys_fd_read_exact_ptr") orelse
                    (Nm =:= "rt_b_sys_fd_write_ptr")) of
                    true -> 3;
                    false -> case ((Nm =:= "rt_b_string_ref") orelse
                        (Nm =:= "rt_b_string_join") orelse
                        (Nm =:= "rt_b_spawn") orelse
                        (Nm =:= "rt_b_send") orelse
                        (Nm =:= "rt_b_sys_rename") orelse
                        (Nm =:= "rt_b_sys_exec") orelse
                        (Nm =:= "rt_b_sys_fd_read_bytes") orelse
                        (Nm =:= "rt_b_slice_ref") orelse
                        (Nm =:= "rt_b_slice_eq") orelse
                        al_truthy(xav_str_starts_with_p(Nm, "rt_b_strbuf_push_"))) of
                        true -> 2;
                        false -> case ((Nm =:= "rt_b_symbolp") orelse
                            (Nm =:= "rt_b_stringp") orelse
                            (Nm =:= "rt_b_slicep") orelse
                            (Nm =:= "rt_b_string_length") orelse
                            (Nm =:= "rt_b_slice_len") orelse
                            (Nm =:= "rt_b_str") orelse
                            (Nm =:= "rt_b_sym") orelse
                            (Nm =:= "rt_b_string_downcase") orelse
                            (Nm =:= "rt_b_string_to_symbol") orelse
                            (Nm =:= "rt_b_symbol_to_string") orelse
                            (Nm =:= "rt_b_string_to_number") orelse
                            (Nm =:= "rt_b_sha256") orelse
                            (Nm =:= "rt_b_sys_stat") orelse
                            (Nm =:= "rt_b_sys_lstat") orelse
                            (Nm =:= "rt_b_sys_readlink") orelse
                            (Nm =:= "rt_b_sys_mkdir") orelse
                            (Nm =:= "rt_b_sys_unlink") orelse
                            (Nm =:= "rt_b_sys_readdir") orelse
                            (Nm =:= "rt_b_slice_to_string") orelse
                            (Nm =:= "rt_b_slice_to_symbol") orelse
                            (Nm =:= "rt_b_shm_ring_attach") orelse
                            (Nm =:= "rt_b_shm_ring_close") orelse
                            (Nm =:= "rt_b_strbuf_len") orelse
                            (Nm =:= "rt_b_strbuf_to_str")) of
                            true -> 1;
                            false -> -1
                        end
                    end
                end
            end
        end;
        117 -> case ((Nm =:= "rt_b_unix_read_line_bounded") orelse
            (Nm =:= "rt_b_unix_write_bounded") orelse
            (Nm =:= "rt_b_u8_vec_set") orelse
            (Nm =:= "rt_b_u8_vec_find")) of
            true -> 3;
            false -> case ((Nm =:= "rt_b_unix_write") orelse
                (Nm =:= "rt_b_u8_vec_make") orelse
                (Nm =:= "rt_b_u8_vec_ref")) of
                true -> 2;
                false -> case ((Nm =:= "rt_b_unix_listen") orelse
                    (Nm =:= "rt_b_unix_accept") orelse
                    (Nm =:= "rt_b_unix_connect") orelse
                    (Nm =:= "rt_b_unix_read_line") orelse
                    (Nm =:= "rt_b_unix_close") orelse
                    (Nm =:= "rt_b_u8_vecp") orelse
                    (Nm =:= "rt_b_u8_vec_from_list") orelse
                    (Nm =:= "rt_b_u8_vec_len") orelse
                    (Nm =:= "rt_b_u8_vec_sum")) of
                    true -> 1;
                    false -> -1
                end
            end
        end;
        118 -> case (Nm =:= "rt_b_vec_ref") of
            true -> 2;
            false -> case (Nm =:= "rt_b_vec_set") of
                true -> 3;
                false -> case ((Nm =:= "rt_b_vecp") orelse (Nm =:= "rt_b_vec_len")) of
                    true -> 1;
                    false -> -1
                end
            end
        end;
        119 -> case (Nm =:= "rt_b_write_stdout") of
            true -> 1;
            false -> case ((Nm =:= "rt_b_write_file") orelse (Nm =:= "rt_b_write_elf_raw")) of
                true -> 2;
                false -> -1
            end
        end;
        120 -> case (Nm =:= "rt_b_xa_try") of
            true -> 1;
            false -> case (Nm =:= "rt_b_xa_jit_call") of
                true -> 3;
                false -> -1
            end
        end;
        _ -> -1
    end.

%% Return the SysV argument registers read by an `rt_*` target (using exact arity tables to avoid
%% false positives on dead scratch registers left by `h.catch.enter` or prior operations).
% local
% -spec xav_amir_rt_check_regs(any()) -> xai_int_list().
xav_amir_rt_check_regs(Tgt) ->
    case (not is_list(Tgt)) of
        true -> [7, 6, 2, 1, 8, 9];
        false -> case al_truthy(xav_trap_label_p(Tgt)) of
            true -> nil;
            false -> case (Tgt =:= "rt_tail_guard") of
                true -> [7, 6, 2, 1, 8, 9, 10, 0, 11];
                false -> case ((Tgt =:= "rt_call_clo") orelse (Tgt =:= "rt_call_clo_vec")) of
                    true -> [7, 6, 2, 10];
                    false -> case al_truthy(xav_amir_rt_variadic_p(Tgt)) of
                        true -> [7, 6];
                        false -> case (Tgt =:= "rt_arena_unwind_to") of
                            true -> [7, 6];
                            false -> case (Tgt =:= "rt_alloc_clo") of
                                true -> [7, 6, 2, 1];
                                false -> case ((al_len(Tgt) >= 6) andalso al_truthy(xav_str_starts_with_p(Tgt, "rt_b_"))) of
                                    true -> C5 = al_at(Tgt, 5),
                                    Ar = case (C5 < 108) of
                                        true -> xav_amir_rt_arity_b_lo(Tgt, C5);
                                        false -> xav_amir_rt_arity_b_hi(Tgt, C5)
                                    end,
                                    case (Ar >= 0) of
                                        true -> xav_amir_arity_regs(Ar);
                                        false -> [7, 6, 2, 1, 8, 9]
                                    end;
                                    false -> case ((Tgt =:= "rt_arena_enter") orelse
                                        (Tgt =:= "rt_arena_exit_mv") orelse
                                        (Tgt =:= "rt_sandbox_tick") orelse
                                        (Tgt =:= "rt_acr_poll") orelse
                                        (Tgt =:= "rt_acr_self") orelse
                                        (Tgt =:= "rt_freeze_const_globals") orelse
                                        (Tgt =:= "rt_gc_entry")) of
                                        true -> nil;
                                        false -> case ((Tgt =:= "rt_alloc") orelse
                                            (Tgt =:= "rt_alloc_slow") orelse
                                            (Tgt =:= "rt_arena_exit") orelse
                                            (Tgt =:= "rt_tail_guard_chk") orelse
                                            (Tgt =:= "rt_unwind_return") orelse
                                            (Tgt =:= "rt_bad_ret") orelse
                                            (Tgt =:= "rt_w1d_in_nursery") orelse
                                            (Tgt =:= "rt_w1d_vec_writable") orelse
                                            (Tgt =:= "rt_w1d_strbuf_writable") orelse
                                            (Tgt =:= "rt_f64_box") orelse
                                            (Tgt =:= "rt_f64_box_slow") orelse
                                            (Tgt =:= "rt_f64_unbox") orelse
                                            (Tgt =:= "rt_f64_to_str_raw") orelse
                                            (Tgt =:= "rt_i64_to_val") orelse
                                            (Tgt =:= "rt_u64_to_val") orelse
                                            (Tgt =:= "rt_val_to_i64") orelse
                                            (Tgt =:= "rt_val_to_raw_i64") orelse
                                            (Tgt =:= "rt_neg") orelse
                                            (Tgt =:= "rt_fbip_reverse") orelse
                                            (Tgt =:= "rt_ffi_alloc_buf")) of
                                            true -> [7];
                                            false -> case ((Tgt =:= "rt_add2") orelse
                                                (Tgt =:= "rt_add2_fold") orelse
                                                (Tgt =:= "rt_sub2") orelse
                                                (Tgt =:= "rt_sub2_fold") orelse
                                                (Tgt =:= "rt_mul2") orelse
                                                (Tgt =:= "rt_mul2_fold") orelse
                                                (Tgt =:= "rt_div2") orelse
                                                (Tgt =:= "rt_mod2") orelse
                                                (Tgt =:= "rt_cmp") orelse
                                                (Tgt =:= "rt_cmp_i") orelse
                                                (Tgt =:= "rt_equal_bool") orelse
                                                (Tgt =:= "rt_str_append2") orelse
                                                (Tgt =:= "rt_rem_slot") orelse
                                                (Tgt =:= "rt_f64_both") orelse
                                                (Tgt =:= "rt_arena_unwind_to_depth") orelse
                                                (Tgt =:= "rt_cstr_to_num") orelse
                                                (Tgt =:= "rt_ffi_free_buf")) of
                                                true -> [7, 6];
                                                false -> case ((Tgt =:= "rt_fbip_map_put") orelse
                                                    (Tgt =:= "rt_fbip_vec_set") orelse
                                                    (Tgt =:= "rt_slice_chk") orelse
                                                    (Tgt =:= "rt_str_range_to_str") orelse
                                                    (Tgt =:= "rt_str_range_to_sym") orelse
                                                    (Tgt =:= "rt_sha256_blocks_shani") orelse
                                                    (Tgt =:= "rt_crc32c_hw")) of
                                                    true -> [7, 6, 2];
                                                    false -> case ((Tgt =:= "rt_map_get_str_range") orelse (Tgt =:= "rt_str_range_eq")) of
                                                        true -> [7, 6, 2, 1];
                                                        false -> [7, 6, 2, 1, 8, 9]
                                                    end
                                                end
                                            end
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

%% Check indirect `call-r` / `jmp-r` target register `treg` for frame-pointer or TC-pointer targets
%% (local code labels in `treg` are already rejected by xav-amir-step-call / xav-amir-step-ctl).
% local
% -spec xav_amir_check_ind_tgt(integer(), list(), string(), integer()) -> string().
xav_amir_check_ind_tgt(Treg, St, FnName, Idx) ->
    Fpm = al_nth(10, St),
    case maps:is_key(al_wrap((Treg + 16)), Fpm) of
        true -> (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden indirect transfer to thread-context pointer in " ++ xav_reg_name(Treg));
        false -> case maps:is_key(Treg, Fpm) of
            true -> (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden indirect transfer to frame pointer in " ++ xav_reg_name(Treg));
            false -> ""
        end
    end.

%% Intra-procedural argument provenance check for direct `rt_*` calls/jumps and indirect `call-r`/`jmp-r`.
%% Enforces TC, local-code-label, exact-label, and frame-pointer rules (with audited exceptions for
%% `rt_arena_unwind_to`, `rt_alloc_clo`, `rt_tail_guard`, `rt_call_clo`, and variadic staged arrays).
% -spec xav_amir_call_prov_err(integer(), any(), list(), string(), integer()) -> string().
xav_amir_call_prov_err(Op, Tgt, St, FnName, Idx) ->
    case ((Op =:= 59) orelse (Op =:= 60)) of
        true -> case is_number(Tgt) of
            true -> xav_amir_check_ind_tgt(Tgt, St, FnName, Idx);
            false -> ""
        end;
        false -> case ((not is_list(Tgt)) orelse (not al_truthy(xav_str_starts_with_p(Tgt, "rt_")))) of
            true -> "";
            false -> case al_truthy(xav_trap_label_p(Tgt)) of
                true -> "";
                false -> case (Tgt =:= "rt_arena_unwind_to") of
                    true -> (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden standalone call to rt_arena_unwind_to outside verified catch-arena-unwind block");
                    false -> case (Tgt =:= "rt_alloc_clo") of
                        true -> xav_amir_check_arg_regs([7, 6, 2, 1], St, Tgt, -1, 7, -1, FnName, Idx);
                        false -> case (Tgt =:= "rt_tail_guard") of
                            true -> xav_amir_check_arg_regs([7, 6, 2, 1, 8, 9, 10, 0, 11], St, Tgt, -1, 11, -1, FnName, Idx);
                            false -> case (Tgt =:= "rt_call_clo") of
                                true -> We = xav_amir_staged_window_err(St, 6, 2, Tgt, FnName, Idx),
                                case (not (We =:= "")) of
                                    true -> We;
                                    false -> xav_amir_check_arg_regs([7, 6, 2, 10], St, Tgt, 2, -1, -1, FnName, Idx)
                                end;
                                false -> case al_truthy(xav_amir_rt_variadic_p(Tgt)) of
                                    true -> We_1 = xav_amir_staged_window_err(St, 7, 6, Tgt, FnName, Idx),
                                    case (not (We_1 =:= "")) of
                                        true -> We_1;
                                        false -> xav_amir_check_arg_regs([7, 6], St, Tgt, 6, -1, -1, FnName, Idx)
                                    end;
                                    false -> xav_amir_check_arg_regs(xav_amir_rt_check_regs(Tgt), St, Tgt, -1, -1, -1, FnName, Idx)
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

al_map_get_or(M, K, D) when is_map(M) ->
    case maps:find(K, M) of
        {ok, V} -> V;
        error -> D
    end;
al_map_get_or(_, _, _) -> erlang:error(badarg).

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

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

