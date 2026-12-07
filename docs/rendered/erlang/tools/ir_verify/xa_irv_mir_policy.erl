% [Alien pure view (erlang) | 58 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xav_rt_strict_unpriv_p/1, xav_make_rt_tables_opts/1, xav_amir_build_jspan_map/2, xav_ubnd_del_reg/3, xav_ubnd_del_mask/3, xav_ubnd_tighten/4, xav_ubnd_eq_p/4, xav_ubnd_merge/4, xav_ubnd_step_inst/3, xav_ubnd_branch_edge/5, xav_ubnd_mark_edges/5, xav_amir_jtbl_load_site/5, xav_amir_jtbl_bounds_err/6, xav_amir_rt_callable_p/1, xav_amir_rt_strict_unpriv_p/1, xav_amir_clo_strict_unpriv_p/1, xav_amir_strict_cross_unit_lbl_p/2, xav_amir_rt_variadic_p/1, xav_amir_check_mask_regs/10, xav_amir_call_prov_err/6, xav_amir_ret_prov_err/3, xav_amir_mv_need_mask/1, xav_amir_clob_spill_p/5, xav_amir_clob_dead_step/11, xav_amir_clob_slot_err/9, xav_amir_clob_dead_err/7, xav_amir_tg_clob_err/5]).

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

%% Delete a single register `r`'s exclusive unsigned upper bound from `(ubnds, um)` in O(1).
% -spec xav_ubnd_del_reg(xai_int_int_map(), integer(), integer()) -> {xai_int_int_map(), integer()}.
xav_ubnd_del_reg(Ubnds, Um, R) ->
    Bit = xav_bitm(R),
    case ((Um band Bit) =:= 0) of
        true -> {values, Ubnds, Um};
        false -> {values, maps:remove(R, Ubnds), (Um band (Bit bxor 65535))}
    end.

%% Delete every register whose bit is set in `kill` from `ubnds`, stopping as soon as `kill` reaches zero.
% local
% -spec xav_ubnd_del_kill_loop(xai_int_int_map(), integer(), integer()) -> xai_int_int_map().
xav_ubnd_del_kill_loop(Ubnds, Kill, R) ->
    case (Kill =:= 0) of
        true -> Ubnds;
        false -> case ((Kill band 1) =:= 0) of
            true -> xav_ubnd_del_kill_loop(Ubnds, (Kill bsr 1), al_wrap((R + 1)));
            false -> xav_ubnd_del_kill_loop(maps:remove(R, Ubnds), (Kill bsr 1), al_wrap((R + 1)))
        end
    end.

%% Clear all unsigned upper bounds in bitmask `mask` from `(ubnds, um)`, skipping in O(1) when disjoint.
% -spec xav_ubnd_del_mask(xai_int_int_map(), integer(), integer()) -> {xai_int_int_map(), integer()}.
xav_ubnd_del_mask(Ubnds, Um, Mask) ->
    Kill = (Um band Mask),
    case (Kill =:= 0) of
        true -> {values, Ubnds, Um};
        false -> {values, xav_ubnd_del_kill_loop(Ubnds, Kill, 0), (Um band (Kill bxor 65535))}
    end.

%% Tighten GPR `r`'s exclusive unsigned upper bound (`0 <= unsigned(r) < u`, `u > 0`) to `min(old, u)`.
% -spec xav_ubnd_tighten(xai_int_int_map(), integer(), integer(), integer()) -> {xai_int_int_map(), integer()}.
xav_ubnd_tighten(Ubnds, Um, R, U) ->
    case ((R < 0) orelse (R >= 16) orelse (U =< 0)) of
        true -> {values, Ubnds, Um};
        false ->
            Bit = xav_bitm(R),
            case (not ((Um band Bit) =:= 0)) of
                true ->
                    Old = maps:get(R, Ubnds, nil),
                    case (U < Old) of
                        true -> {values, al_put(Ubnds, R, U), Um};
                        false -> {values, Ubnds, Um}
                    end;
                false -> {values, al_put(Ubnds, R, U), (Um bor Bit)}
            end
    end.

%% Compare active unsigned upper bounds for bitmask `m` across two maps without generic HAMT NaN scans.
% local
% -spec xav_ubnd_eq_loop(xai_int_int_map(), xai_int_int_map(), integer(), integer()) -> boolean().
xav_ubnd_eq_loop(U1, U2, M, R) ->
    case (M =:= 0) of
        true -> true;
        false -> case ((M band 1) =:= 0) of
            true -> xav_ubnd_eq_loop(U1, U2, (M bsr 1), al_wrap((R + 1)));
            false -> case (maps:get(R, U1, nil) =:= maps:get(R, U2, nil)) of
                true -> xav_ubnd_eq_loop(U1, U2, (M bsr 1), al_wrap((R + 1)));
                false -> nil
            end
        end
    end.

%% Fast pointer- and bitmask-first equality for separate `(ubnds, um)` pairs.
% -spec xav_ubnd_eq_p(xai_int_int_map(), integer(), xai_int_int_map(), integer()) -> boolean().
xav_ubnd_eq_p(U1, M1, U2, M2) ->
    case (not (M1 =:= M2)) of
        true -> nil;
        false -> case ((M1 =:= 0) orelse (U1 =:= U2)) of
            true -> true;
            false -> xav_ubnd_eq_loop(U1, U2, M1, 0)
        end
    end.

%% Update common keys in `acc` (started from `u1` with dropped keys removed) to `max(u1[r], u2[r])`.
% local
% -spec xav_ubnd_merge_common(xai_int_int_map(), xai_int_int_map(), integer(), integer()) -> xai_int_int_map().
xav_ubnd_merge_common(Acc, U2, Common, R) ->
    case (Common =:= 0) of
        true -> Acc;
        false -> case ((Common band 1) =:= 0) of
            true -> xav_ubnd_merge_common(Acc, U2, (Common bsr 1), al_wrap((R + 1)));
            false -> Va = maps:get(R, Acc, nil),
            Vb = maps:get(R, U2, nil),
            xav_ubnd_merge_common(
                case (Vb > Va) of
                    true -> al_put(Acc, R, Vb);
                    false -> Acc
                end,
                U2,
                (Common bsr 1),
                al_wrap((R + 1))
            )
        end
    end.

%% Merge two `(ubnds, um)` pairs at a CFG join (`max` on common registers, drop others), keeping `u1` eq when unchanged.
% -spec xav_ubnd_merge(xai_int_int_map(), integer(), xai_int_int_map(), integer()) -> {xai_int_int_map(), integer()}.
xav_ubnd_merge(U1, M1, U2, M2) ->
    case ((M1 =:= M2) andalso (U1 =:= U2)) of
        true -> {values, U1, M1};
        false -> Common = (M1 band M2),
        case (Common =:= 0) of
            true ->
                {values, case (M1 =:= 0) of
    true -> U1;
    false -> case (M2 =:= 0) of
        true -> U2;
        false -> #{}
    end
end, 0};
            false ->
                Drop = (M1 band (Common bxor 65535)),
                U1d = case (Drop =:= 0) of
                    true -> U1;
                    false -> xav_ubnd_del_kill_loop(U1, Drop, 0)
                end,
                {values, xav_ubnd_merge_common(U1d, U2, Common, 0), Common}
        end
    end.

%% Compute `1 << sh` for `sh` in `1..31` (logical right shift upper-bound width for `shr-ri`).
% local
% -spec xav_ubnd_pow2(integer()) -> integer().
xav_ubnd_pow2(Sh) ->
    al_wrap((1 bsl (Sh band 63))).

%% Advance per-GPR exclusive unsigned upper bounds `(ubnds, um)` across one MIR instruction.
%% Opcodes verified against `src/xa_ir_asm.aln`: 1=mov-rr, 4=mov-ri, 10=cmp-ri, 13=test-ri (flag-only),
%% 24=sub-rr, 27=xor-rr, 31=and-ri, 35=shr-ri (logical), 36=sar-ri (signed, clears), 141=movzx-rb,
%% 163=xor-rr32. All other GPR writes clear via fail-closed `xav-gpr-write-superset`.
% -spec xav_ubnd_step_inst(list(), xai_int_int_map(), integer()) -> {xai_int_int_map(), integer()}.
xav_ubnd_step_inst(Ins, Ubnds, Um) ->
    Op = al_car(Ins),
    case Op of
        AlCase_1 when AlCase_1 =:= 0; AlCase_1 =:= 5; AlCase_1 =:= 6; AlCase_1 =:= 7; AlCase_1 =:= 8; AlCase_1 =:= 10; AlCase_1 =:= 13; AlCase_1 =:= 21; AlCase_1 =:= 22; AlCase_1 =:= 28; AlCase_1 =:= 60 -> {values, Ubnds, Um};
        4 -> D = xav_i1(Ins),
        Imm = xav_i2(Ins),
        case (al_truthy(fixnump(Imm)) andalso (Imm >= 0) andalso (Imm =< 2147483646)) of
            true -> {values, al_put(Ubnds, D, al_wrap((Imm + 1))), (Um bor xav_bitm(D))};
            false -> xav_ubnd_del_reg(Ubnds, Um, D)
        end;
        AlCase_2 when AlCase_2 =:= 24; AlCase_2 =:= 27; AlCase_2 =:= 163 -> D_1 = xav_i1(Ins),
        case (D_1 =:= xav_i2(Ins)) of
            true -> {values, al_put(Ubnds, D_1, 1), (Um bor xav_bitm(D_1))};
            false -> xav_ubnd_del_reg(Ubnds, Um, D_1)
        end;
        1 -> D_2 = xav_i1(Ins),
        S = xav_i2(Ins),
        case (not ((Um band xav_bitm(S)) =:= 0)) of
            true -> {values, al_put(Ubnds, D_2, maps:get(S, Ubnds, nil)), (Um bor xav_bitm(D_2))};
            false -> xav_ubnd_del_reg(Ubnds, Um, D_2)
        end;
        31 -> D_3 = xav_i1(Ins),
        M = xav_i2(Ins),
        case (al_truthy(fixnump(M)) andalso (M >= 0) andalso (M =< 2147483646)) of
            true -> {values, al_put(Ubnds, D_3, al_wrap((M + 1))), (Um bor xav_bitm(D_3))};
            false -> xav_ubnd_del_reg(Ubnds, Um, D_3)
        end;
        35 -> D_4 = xav_i1(Ins),
        Imm_1 = xav_i2(Ins),
        K = case al_truthy(fixnump(Imm_1)) of
            true -> (Imm_1 band 63);
            false -> 0
        end,
        case ((K >= 33) andalso (K =< 63)) of
            true -> {values, al_put(Ubnds, D_4, xav_ubnd_pow2(al_wrap((64 - K)))), (Um bor xav_bitm(D_4))};
            false -> xav_ubnd_del_reg(Ubnds, Um, D_4)
        end;
        141 -> D_5 = xav_i1(Ins),
        {values, al_put(Ubnds, D_5, 256), (Um bor xav_bitm(D_5))};
        AlCase_3 when AlCase_3 =:= 9; AlCase_3 =:= 59; AlCase_3 =:= 53 -> xav_ubnd_del_mask(Ubnds, Um, 4039);
        _ -> case (Um =:= 0) of
            true -> {values, Ubnds, 0};
            false -> xav_ubnd_del_mask(Ubnds, Um, xav_gpr_write_superset(Ins))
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
                al_truthy(fixnump(xav_i1(Ins1))) andalso
                (xav_i1(Ins1) >= 0) andalso
                (xav_i1(Ins1) < 16) andalso
                al_truthy(fixnump(xav_i2(Ins1))) andalso
                (xav_i2(Ins1) >= 0) andalso
                (xav_i2(Ins1) =< 2147483646))) of
                true -> {values, -1, -1, 0};
                false ->
                    R = xav_i1(Ins1),
                    K = xav_i2(Ins1),
                    Cc = xav_i1(Ins0),
                    Tk = xav_lbl_key(xav_i2(Ins0)),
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
                    {values, Nub, Num} = xav_ubnd_tighten(al_at(St, 11), al_at(St, 12), R, U),
                    xav_ubnd_mark_edges(
                        al_cdr(Edges),
                        TgtBlk,
                        R,
                        U,
                        al_cons(al_cons(B, xav_amir_mk_st(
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
                            Nub,
                            Num,
                            al_at(St, 13)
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
        case ((Op =:= 44) andalso (xav_i1(Ins) =:= DstReg)) of
            true -> case ((Cur > S) andalso (xav_list_len(Ins) =:= 4)) of
                true ->
                    I2 = al_at(Imap, al_wrap((Cur - 1))),
                    case ((al_car(I2) =:= 15) andalso
                        (xav_i1(I2) =:= xav_i2(Ins)) andalso
                        is_list(xav_i2(I2)) andalso
                        al_truthy(xav_amir_user_ns_p(xav_i2(I2), "xjtbl_"))) of
                        true -> {values, Cur, xav_i2(I2)};
                        false -> {values, -1, nil}
                    end;
                false -> {values, -1, nil}
            end;
            false -> case ((Op =:= 9) orelse (Op =:= 59) orelse (Op =:= 53) orelse (Op =:= 54) orelse (Op =:= 55)) of
                true -> {values, -1, nil};
                false -> case (not ((xav_gpr_write_superset(Ins) band xav_bitm(DstReg)) =:= 0)) of
                    true -> {values, -1, nil};
                    false -> xav_amir_jtbl_load_site(Imap, S, al_wrap((Cur - 1)), DstReg, al_wrap((Rem - 1)))
                end
            end
        end
    end.

%% Verify pre-step at a jump-table `(44 dst base idx)` load that `0 <= unsigned(idx) < span` holds in `st`.
% -spec xav_amir_jtbl_bounds_err(list(), xai_amir_st(), string(), integer(), string(), integer()) -> string().
xav_amir_jtbl_bounds_err(Ins, St, Tlbl, Span, FnName, Idx) ->
    Ireg = xav_i3(Ins),
    Ubnds = al_at(St, 11),
    Um = al_at(St, 12),
    case (Span =< 0) of
        true -> (FnName ++ "@" ++ al_str(Idx) ++ ": jump-table dispatch " ++ Tlbl ++ " has non-positive span");
        false -> case ((Um band xav_bitm(Ireg)) =:= 0) of
            true -> (FnName ++ "@" ++ al_str(Idx) ++ ": jump-table dispatch " ++ Tlbl ++ " index " ++ xav_reg_name(Ireg) ++ " not proven in [0, " ++ al_str(Span) ++ ")");
            false -> case (maps:get(Ireg, Ubnds, nil) > Span) of
                true -> (FnName ++ "@" ++ al_str(Idx) ++ ": jump-table dispatch " ++ Tlbl ++ " index " ++ xav_reg_name(Ireg) ++ " bound " ++ al_str(maps:get(Ireg, Ubnds, nil)) ++ " exceeds table span " ++ al_str(Span));
                false -> ""
            end
        end
    end.

%% Non-prefix runtime lowering/ABI helpers explicitly emitted by AIR/x86-64 lowering for unprivileged user MIR.
%% Dispatches on byte 3 after confirming the "rt_" prefix for O(1) lookup with zero list allocation. Excludes the
%% raw-pointer runtime-internal helpers (rt_call_clo_vec, rt_big_cmp_abs, rt_cstr_to_num, rt_crc32c_hw, rt_el_core,
%% rt_ryu_ent_mv, rt_sha256_blocks_shani, rt_vref_f64s, rt_vref_i64s) and rt_error, which user MIR never calls.
% local
% -spec xav_amir_rt_core_allow_p(string()) -> boolean().
xav_amir_rt_core_allow_p(Lbl) ->
    case (al_len(Lbl) < 6) of
        true -> nil;
        false ->
            case al_at(Lbl, 3) of
                97 -> ((Lbl =:= "rt_alloc") orelse
                    (Lbl =:= "rt_alloc_slow") orelse
                    (Lbl =:= "rt_alloc_clo") orelse
                    (Lbl =:= "rt_arena_enter") orelse
                    (Lbl =:= "rt_arena_exit") orelse
                    (Lbl =:= "rt_arena_exit_mv") orelse
                    (Lbl =:= "rt_arena_unwind_to") orelse
                    (Lbl =:= "rt_arena_unwind_to_depth") orelse
                    (Lbl =:= "rt_add2") orelse
                    (Lbl =:= "rt_add2_fold"));
                98 -> (Lbl =:= "rt_bad_ret");
                99 -> ((Lbl =:= "rt_call_clo") orelse (Lbl =:= "rt_cmp") orelse (Lbl =:= "rt_cmp_i"));
                100 -> ((Lbl =:= "rt_div_zero") orelse (Lbl =:= "rt_div2"));
                101 -> (Lbl =:= "rt_equal_bool");
                102 -> ((Lbl =:= "rt_fx_ovf") orelse
                    (Lbl =:= "rt_fatal_str") orelse
                    (Lbl =:= "rt_f64_both") orelse
                    (Lbl =:= "rt_f64_box") orelse
                    (Lbl =:= "rt_f64_box_slow") orelse
                    (Lbl =:= "rt_f64_to_str_raw") orelse
                    (Lbl =:= "rt_f64_unbox"));
                103 -> (Lbl =:= "rt_gc_oom");
                105 -> (Lbl =:= "rt_i64_to_val");
                109 -> ((Lbl =:= "rt_mul2") orelse
                    (Lbl =:= "rt_mul2_fold") orelse
                    (Lbl =:= "rt_mod2") orelse
                    (Lbl =:= "rt_map_get_str_range"));
                110 -> (Lbl =:= "rt_neg");
                114 -> (Lbl =:= "rt_rem_slot");
                115 -> ((Lbl =:= "rt_sandbox_fuel_err") orelse
                    (Lbl =:= "rt_sandbox_tick") orelse
                    (Lbl =:= "rt_sb_cap_err") orelse
                    (Lbl =:= "rt_sb_stack_err") orelse
                    (Lbl =:= "rt_sub2") orelse
                    (Lbl =:= "rt_sub2_fold") orelse
                    (Lbl =:= "rt_slice_chk") orelse
                    (Lbl =:= "rt_str_append2") orelse
                    (Lbl =:= "rt_str_range_eq") orelse
                    (Lbl =:= "rt_str_range_to_str") orelse
                    (Lbl =:= "rt_str_range_to_sym"));
                116 -> ((Lbl =:= "rt_tail_guard") orelse (Lbl =:= "rt_tail_guard_chk") orelse (Lbl =:= "rt_type_err"));
                117 -> ((Lbl =:= "rt_unwind_return") orelse (Lbl =:= "rt_u64_to_val"));
                118 -> ((Lbl =:= "rt_val_to_i64") orelse (Lbl =:= "rt_val_to_raw_i64"));
                119 -> ((Lbl =:= "rt_w1d_in_nursery") orelse
                    (Lbl =:= "rt_w1d_vec_writable") orelse
                    (Lbl =:= "rt_w1d_strbuf_writable"));
                _ -> nil
            end
    end.

%% Public ACR runtime entrypoints emitted by `src/xa_acr_pass.aln` for `--acr` user MIR: the exact audited
%% node/recv/tcp names (excluding the internal raw-pointer TCP, node frame, mailbox, scheduler, slab, uring,
%% reactor, ctx, tc and desc helpers such as rt_acr_tcp_read_core or rt_acr_recv_mbox_impl).
% local
% -spec xav_amir_rt_acr_allow_p(string()) -> boolean().
xav_amir_rt_acr_allow_p(Lbl) ->
    case (al_len(Lbl) < 10) of
        true -> nil;
        false ->
            case al_at(Lbl, 7) of
                100 -> (Lbl =:= "rt_acr_demonitor");
                101 -> ((Lbl =:= "rt_acr_exit_signal") orelse (Lbl =:= "rt_acr_epoll_wait_fd"));
                102 -> ((Lbl =:= "rt_acr_future") orelse (Lbl =:= "rt_acr_force"));
                105 -> string_eq_at(Lbl, 0, "rt_acr_io_");
                108 -> (Lbl =:= "rt_acr_link");
                109 -> ((Lbl =:= "rt_acr_monitor") orelse (Lbl =:= "rt_acr_monotonic_ns"));
                110 -> ((Lbl =:= "rt_acr_node_connect") orelse (Lbl =:= "rt_acr_node_listen"));
                112 -> ((Lbl =:= "rt_acr_poll") orelse
                    (Lbl =:= "rt_acr_pid_alive") orelse
                    (Lbl =:= "rt_acr_pmap") orelse
                    (Lbl =:= "rt_acr_pmap_vec") orelse
                    (Lbl =:= "rt_acr_pfold") orelse
                    (Lbl =:= "rt_acr_par_run"));
                114 -> ((Lbl =:= "rt_acr_recv") orelse
                    (Lbl =:= "rt_acr_recv_timeout") orelse
                    (Lbl =:= "rt_acr_recv_mbox_raw") orelse
                    (Lbl =:= "rt_acr_recv_f64_vec") orelse
                    (Lbl =:= "rt_acr_recv_i64_vec"));
                115 -> ((Lbl =:= "rt_acr_spawn") orelse
                    (Lbl =:= "rt_acr_send") orelse
                    (Lbl =:= "rt_acr_send_move") orelse
                    (Lbl =:= "rt_acr_self"));
                116 -> case (Lbl =:= "rt_acr_trap_exit") of
                    AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                    _ ->
                        xav_amir_rt_acr_tcp_allow_p(Lbl)
                end;
                117 -> case string_eq_at(Lbl, 0, "rt_acr_udp_") of
                    AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                    _ ->
                        case string_eq_at(Lbl, 0, "rt_acr_unix_") of
                            AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                            _ ->
                                (Lbl =:= "rt_acr_unlink")
                        end
                end;
                _ -> nil
            end
    end.

%% Exact public ACR TCP entrypoints (IPv4 and IPv6) emitted by `src/xa_acr_pass.aln`.
% local
% -spec xav_amir_rt_acr_tcp_allow_p(string()) -> boolean().
xav_amir_rt_acr_tcp_allow_p(Lbl) ->
    ((Lbl =:= "rt_acr_tcp_accept") orelse
        (Lbl =:= "rt_acr_tcp_close") orelse
        (Lbl =:= "rt_acr_tcp_connect") orelse
        (Lbl =:= "rt_acr_tcp_listen") orelse
        (Lbl =:= "rt_acr_tcp_listen_reuseport") orelse
        (Lbl =:= "rt_acr_tcp_owner_cas") orelse
        (Lbl =:= "rt_acr_tcp_read") orelse
        (Lbl =:= "rt_acr_tcp_sendfile") orelse
        (Lbl =:= "rt_acr_tcp_write") orelse
        (Lbl =:= "rt_acr_tcp6_connect") orelse
        (Lbl =:= "rt_acr_tcp6_listen") orelse
        (Lbl =:= "rt_acr_tcp6_listen_reuseport")).

%% Tier A FFI allowlist: the exact `rt_ffi_*` entrypoints the compiler emits for user MIR (src/xa_comp_mac.aln,
%% src/xa_air_lower*.aln, src/xa_be_x64*.aln), dispatched in O(1) on byte 7, so a new internal FFI helper (`*_raw`,
%% `*_slow`, cleanup, trap or sandbox-cap routines) is never user-callable by accident.
% local
% -spec xav_amir_rt_ffi_allow_p(string()) -> boolean().
xav_amir_rt_ffi_allow_p(Lbl) ->
    case (al_len(Lbl) < 9) of
        true -> nil;
        false ->
            case al_at(Lbl, 7) of
                97 -> (Lbl =:= "rt_ffi_alloc_buf");
                98 -> ((Lbl =:= "rt_ffi_bool_to_val") orelse (Lbl =:= "rt_ffi_box_f64"));
                99 -> ((Lbl =:= "rt_ffi_cleanup_pop_one") orelse
                    (Lbl =:= "rt_ffi_cleanup_unwind") orelse
                    (Lbl =:= "rt_ffi_clear_last_err") orelse
                    (Lbl =:= "rt_ffi_copy_at") orelse
                    (Lbl =:= "rt_ffi_cstr_to_val"));
                102 -> ((Lbl =:= "rt_ffi_f64_dot_norm_ptr") orelse
                    (Lbl =:= "rt_ffi_f64_dot_ptr") orelse
                    (Lbl =:= "rt_ffi_find_json_special") orelse
                    (Lbl =:= "rt_ffi_free_buf"));
                105 -> (Lbl =:= "rt_ffi_i64_to_val");
                109 -> ((Lbl =:= "rt_ffi_memcpy") orelse (Lbl =:= "rt_ffi_memeq") orelse (Lbl =:= "rt_ffi_memset"));
                110 -> (Lbl =:= "rt_ffi_null_ptr");
                112 -> ((Lbl =:= "rt_ffi_parse_f64_to") orelse
                    (Lbl =:= "rt_ffi_parse_i64_to") orelse
                    (Lbl =:= "rt_ffi_ptr_add") orelse
                    (Lbl =:= "rt_ffi_ptr_null_p"));
                114 -> ((Lbl =:= "rt_ffi_read_bytes") orelse
                    (Lbl =:= "rt_ffi_read_cstr") orelse
                    (Lbl =:= "rt_ffi_read_f64") orelse
                    (Lbl =:= "rt_ffi_read_f64_vec") orelse
                    (Lbl =:= "rt_ffi_read_f64_vec_into") orelse
                    (Lbl =:= "rt_ffi_read_i32") orelse
                    (Lbl =:= "rt_ffi_read_i64") orelse
                    (Lbl =:= "rt_ffi_read_i64_fx") orelse
                    (Lbl =:= "rt_ffi_read_i64_vec") orelse
                    (Lbl =:= "rt_ffi_read_leb128_to") orelse
                    (Lbl =:= "rt_ffi_read_str") orelse
                    (Lbl =:= "rt_ffi_read_u32") orelse
                    (Lbl =:= "rt_ffi_read_u8") orelse
                    (Lbl =:= "rt_ffi_read_zigzag_array") orelse
                    (Lbl =:= "rt_ffi_read_zigzag_to"));
                115 -> ((Lbl =:= "rt_ffi_scan_copy_json_str") orelse
                    (Lbl =:= "rt_ffi_secret_alloc") orelse
                    (Lbl =:= "rt_ffi_set_last_err") orelse
                    (Lbl =:= "rt_ffi_set_last_err_val") orelse
                    (Lbl =:= "rt_ffi_skip_json_ws") orelse
                    (Lbl =:= "rt_ffi_span_eq") orelse
                    (Lbl =:= "rt_ffi_state_get") orelse
                    (Lbl =:= "rt_ffi_state_set"));
                117 -> (Lbl =:= "rt_ffi_u64_to_val");
                118 -> ((Lbl =:= "rt_ffi_val_to_bool") orelse
                    (Lbl =:= "rt_ffi_val_to_cstr_buf") orelse
                    (Lbl =:= "rt_ffi_val_to_f32") orelse
                    (Lbl =:= "rt_ffi_val_to_f64") orelse
                    (Lbl =:= "rt_ffi_val_to_i32") orelse
                    (Lbl =:= "rt_ffi_val_to_i64") orelse
                    (Lbl =:= "rt_ffi_val_to_u32") orelse
                    (Lbl =:= "rt_ffi_val_to_u64"));
                119 -> ((Lbl =:= "rt_ffi_write_bytes") orelse
                    (Lbl =:= "rt_ffi_write_f64") orelse
                    (Lbl =:= "rt_ffi_write_f64_vec") orelse
                    (Lbl =:= "rt_ffi_write_i32") orelse
                    (Lbl =:= "rt_ffi_write_i64") orelse
                    (Lbl =:= "rt_ffi_write_i64_vec") orelse
                    (Lbl =:= "rt_ffi_write_leb128") orelse
                    (Lbl =:= "rt_ffi_write_u8") orelse
                    (Lbl =:= "rt_ffi_write_zigzag") orelse
                    (Lbl =:= "rt_ffi_write_zigzag_array") orelse
                    (Lbl =:= "rt_ffi_write_zigzag_from"));
                122 -> (Lbl =:= "rt_ffi_zeroize");
                _ -> nil
            end
    end.

%% Tier A fast path for an `rt_*` string already cleared by `internal-unwind-p` and `rt-data-lbl-p`.
% local
% -spec xav_amir_rt_callable_fast_p(string()) -> boolean().
xav_amir_rt_callable_fast_p(Lbl) ->
    case al_truthy(string_eq_at(Lbl, 0, "rt_b_")) of
        true -> true;
        false -> case al_truthy(xav_trap_label_p(Lbl)) of
            true -> true;
            false -> case al_truthy(string_eq_at(Lbl, 0, "rt_err_")) of
                true -> true;
                false -> case al_truthy(string_eq_at(Lbl, 0, "rt_prim_")) of
                    true -> true;
                    false -> case al_truthy(string_eq_at(Lbl, 0, "rt_fbip_")) of
                        true -> true;
                        false -> case al_truthy(string_eq_at(Lbl, 0, "rt_ffi_")) of
                            true -> xav_amir_rt_ffi_allow_p(Lbl);
                            false -> case al_truthy(string_eq_at(Lbl, 0, "rt_acr_")) of
                                true -> xav_amir_rt_acr_allow_p(Lbl);
                                false -> xav_amir_rt_core_allow_p(Lbl)
                            end
                        end
                    end
                end
            end
        end
    end.

%% Tier A (default): true when `lbl` is an audited user-callable `rt_*` runtime entrypoint.
%% Rejects all `rt_pal_*`, `rt_gc_run`, `rt_old_alloc`, `rt_w1s_*`, `rt_w2s_*`, `rt_w2p_*`,
%% `rt_acr_reactor_*`, `rt_acr_slab_*`, `rt_acr_uring_*`, `rt_acr_ctx_*`, `rt_lib_*`, `rt_perm_*`,
%% `rt_clone_thread`, `rt_jit_invoke_tramp`, raw internal FFI/ACR/crypto helpers, and any uncatalogued symbol.
% -spec xav_amir_rt_callable_p(any()) -> boolean().
xav_amir_rt_callable_p(Lbl) ->
    case (not is_list(Lbl)) of
        true -> nil;
        false -> case (not al_truthy(string_eq_at(Lbl, 0, "rt_"))) of
            true -> true;
            false -> case al_truthy(xav_amir_internal_unwind_p(Lbl)) of
                true -> nil;
                false -> case al_truthy(xav_amir_rt_data_lbl_p(Lbl)) of
                    true -> nil;
                    false -> xav_amir_rt_callable_fast_p(Lbl)
                end
            end
        end
    end.

%% True when a `rt_b_*` or `rt_clo_*` suffix names an effectful builtin (IO/FS/Net/Exec/Actors/JIT/FFI).
%% Dispatches on the first byte of `suf` so pure builtins reject in 1-4 prefix checks.
% local
% -spec xav_amir_effectful_builtin_suffix_p(string()) -> boolean().
xav_amir_effectful_builtin_suffix_p(Suf) ->
    case (al_len(Suf) =:= 0) of
        true -> nil;
        false ->
            case al_at(Suf, 0) of
                97 -> string_eq_at(Suf, 0, "append_file");
                98 -> string_eq_at(Suf, 0, "bytes_write_file");
                99 -> string_eq_at(Suf, 0, "cli_args");
                100 -> string_eq_at(Suf, 0, "demonitor");
                101 -> case string_eq_at(Suf, 0, "exit_signal") of
                    AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                    _ ->
                        case string_eq_at(Suf, 0, "eval") of
                            AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                            _ ->
                                string_eq_at(Suf, 0, "exit")
                        end
                end;
                102 -> case string_eq_at(Suf, 0, "fd_") of
                    AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                    _ ->
                        case string_eq_at(Suf, 0, "ffi_") of
                            AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                            _ ->
                                case string_eq_at(Suf, 0, "future") of
                                    AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5;
                                    _ ->
                                        string_eq_at(Suf, 0, "force")
                                end
                        end
                end;
                103 -> string_eq_at(Suf, 0, "getenv");
                108 -> case string_eq_at(Suf, 0, "link") of
                    AlOr_6 when AlOr_6 =/= nil, AlOr_6 =/= false -> AlOr_6;
                    _ ->
                        string_eq_at(Suf, 0, "load")
                end;
                109 -> case string_eq_at(Suf, 0, "mmap_") of
                    AlOr_7 when AlOr_7 =/= nil, AlOr_7 =/= false -> AlOr_7;
                    _ ->
                        case string_eq_at(Suf, 0, "monitor") of
                            AlOr_8 when AlOr_8 =/= nil, AlOr_8 =/= false -> AlOr_8;
                            _ ->
                                string_eq_at(Suf, 0, "monotonic_")
                        end
                end;
                110 -> string_eq_at(Suf, 0, "node_");
                112 -> case string_eq_at(Suf, 0, "proc_") of
                    AlOr_9 when AlOr_9 =/= nil, AlOr_9 =/= false -> AlOr_9;
                    _ ->
                        case string_eq_at(Suf, 0, "print") of
                            AlOr_10 when AlOr_10 =/= nil, AlOr_10 =/= false -> AlOr_10;
                            _ ->
                                case string_eq_at(Suf, 0, "pid_alive") of
                                    AlOr_11 when AlOr_11 =/= nil, AlOr_11 =/= false -> AlOr_11;
                                    _ ->
                                        case string_eq_at(Suf, 0, "par_run") of
                                            AlOr_12 when AlOr_12 =/= nil, AlOr_12 =/= false -> AlOr_12;
                                            _ ->
                                                case string_eq_at(Suf, 0, "pmap") of
                                                    AlOr_13 when AlOr_13 =/= nil, AlOr_13 =/= false -> AlOr_13;
                                                    _ ->
                                                        string_eq_at(Suf, 0, "pfold")
                                                end
                                        end
                                end
                        end
                end;
                114 -> case string_eq_at(Suf, 0, "read_") of
                    AlOr_14 when AlOr_14 =/= nil, AlOr_14 =/= false -> AlOr_14;
                    _ ->
                        string_eq_at(Suf, 0, "recv")
                end;
                115 -> case string_eq_at(Suf, 0, "sys_") of
                    AlOr_15 when AlOr_15 =/= nil, AlOr_15 =/= false -> AlOr_15;
                    _ ->
                        case string_eq_at(Suf, 0, "shm_") of
                            AlOr_16 when AlOr_16 =/= nil, AlOr_16 =/= false -> AlOr_16;
                            _ ->
                                case string_eq_at(Suf, 0, "spawn") of
                                    AlOr_17 when AlOr_17 =/= nil, AlOr_17 =/= false -> AlOr_17;
                                    _ ->
                                        case string_eq_at(Suf, 0, "send") of
                                            AlOr_18 when AlOr_18 =/= nil, AlOr_18 =/= false -> AlOr_18;
                                            _ ->
                                                case string_eq_at(Suf, 0, "self") of
                                                    AlOr_19 when AlOr_19 =/= nil, AlOr_19 =/= false -> AlOr_19;
                                                    _ ->
                                                        string_eq_at(Suf, 0, "sleep")
                                                end
                                        end
                                end
                        end
                end;
                116 -> case string_eq_at(Suf, 0, "tcp_") of
                    AlOr_20 when AlOr_20 =/= nil, AlOr_20 =/= false -> AlOr_20;
                    _ ->
                        case string_eq_at(Suf, 0, "tcp6_") of
                            AlOr_21 when AlOr_21 =/= nil, AlOr_21 =/= false -> AlOr_21;
                            _ ->
                                string_eq_at(Suf, 0, "trap_exit")
                        end
                end;
                117 -> case string_eq_at(Suf, 0, "udp_") of
                    AlOr_22 when AlOr_22 =/= nil, AlOr_22 =/= false -> AlOr_22;
                    _ ->
                        case string_eq_at(Suf, 0, "unix_") of
                            AlOr_23 when AlOr_23 =/= nil, AlOr_23 =/= false -> AlOr_23;
                            _ ->
                                case string_eq_at(Suf, 0, "uring_") of
                                    AlOr_24 when AlOr_24 =/= nil, AlOr_24 =/= false -> AlOr_24;
                                    _ ->
                                        string_eq_at(Suf, 0, "unlink")
                                end
                        end
                end;
                119 -> case string_eq_at(Suf, 0, "write_") of
                    AlOr_25 when AlOr_25 =/= nil, AlOr_25 =/= false -> AlOr_25;
                    _ ->
                        string_eq_at(Suf, 0, "wall_")
                end;
                120 -> case string_eq_at(Suf, 0, "xa_jit_") of
                    AlOr_26 when AlOr_26 =/= nil, AlOr_26 =/= false -> AlOr_26;
                    _ ->
                        string_eq_at(Suf, 0, "xa_try")
                end;
                _ -> nil
            end
    end.

%% Tier B fast path for an `rt_*` string already cleared by Tier A (`xav-amir-rt-callable-fast-p`).
% local
% -spec xav_amir_rt_strict_unpriv_fast_p(string()) -> boolean().
xav_amir_rt_strict_unpriv_fast_p(Lbl) ->
    case al_truthy(string_eq_at(Lbl, 0, "rt_b_")) of
        true -> (not al_truthy(xav_amir_effectful_builtin_suffix_p(al_sub(Lbl, 5, al_len(Lbl)))));
        false -> case al_truthy(string_eq_at(Lbl, 0, "rt_ffi_")) of
            true -> nil;
            false -> case al_truthy(string_eq_at(Lbl, 0, "rt_fbip_ffi_")) of
                true -> nil;
                false -> case al_truthy(string_eq_at(Lbl, 0, "rt_acr_")) of
                    true -> nil;
                    false -> true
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
            false -> case (not al_truthy(string_eq_at(Lbl, 0, "rt_"))) of
                true -> true;
                false -> xav_amir_rt_strict_unpriv_fast_p(Lbl)
            end
        end
    end.

%% Tier B (`--strict-unpriv`): true when static builtin closure `lbl` (`rt_clo_*`) is pure and may be materialized.
% -spec xav_amir_clo_strict_unpriv_p(any()) -> boolean().
xav_amir_clo_strict_unpriv_p(Lbl) ->
    case (not is_list(Lbl)) of
        true -> true;
        false -> case al_truthy(string_eq_at(Lbl, 0, "rt_acr_clo_")) of
            true -> nil;
            false -> case (not al_truthy(string_eq_at(Lbl, 0, "rt_clo_"))) of
                true -> true;
                false -> (not al_truthy(xav_amir_effectful_builtin_suffix_p(al_sub(Lbl, 7, al_len(Lbl)))))
            end
        end
    end.

%% Tier B (`--strict-unpriv`): true when `lbl` names an unverified cross-unit symbol: a label outside `rt_*` and
%% outside this dump's function entries that carries an XAO object prefix, a cross-unit `xfn_`/`xfn:` entry, or a
%% bare exported closure `xclo:<name>` whose `xfn:<name>` this dump does not define.
% -spec xav_amir_strict_cross_unit_lbl_p(any(), xai_str_set()) -> boolean().
xav_amir_strict_cross_unit_lbl_p(Lbl, FnEntries) ->
    case (not is_list(Lbl)) of
        true -> nil;
        false -> case al_truthy(string_eq_at(Lbl, 0, "rt_")) of
            true -> nil;
            false -> case maps:is_key(Lbl, FnEntries) of
                true -> nil;
                false -> case (xav_amir_objpfx_len(Lbl) > 0) of
                    true -> true;
                    false -> case (al_truthy(string_eq_at(Lbl, 0, "xfn_")) orelse al_truthy(string_eq_at(Lbl, 0, "xfn:"))) of
                        true -> true;
                        false -> case al_truthy(string_eq_at(Lbl, 0, "xclo:")) of
                            true -> (not maps:is_key(("xfn:" ++ al_sub(Lbl, 5, al_len(Lbl))), FnEntries));
                            false -> nil
                        end
                    end
                end
            end
        end
    end.

%% Variadic `(rdi=argc, rsi=argv)` runtime helpers matching `xa-be-x64-rt-variadic-p`.
% -spec xav_amir_rt_variadic_p(string()) -> boolean().
xav_amir_rt_variadic_p(Lbl) ->
    xav_rt_variadic_name_p(Lbl).

%% True when any 8-byte aligned frame slot in `[lo, hi)` is tagged raw, uninitialized, or a dead call-clobbered spill.
% local
% -spec xav_amir_staged_slots_bad_p(xai_rslots_map(), integer(), integer()) -> boolean().
xav_amir_staged_slots_bad_p(Rslots, Lo, Hi) ->
    case (Lo >= Hi) of
        true -> nil;
        false -> case al_truthy(begin
            V = xav_rs_get(Rslots, Lo),
            ((not (V =:= nil orelse V =:= [])) andalso (not (V =:= nfx)) andalso (not (V =:= fx)))
        end) of
            true -> true;
            false -> xav_amir_staged_slots_bad_p(Rslots, al_wrap((Lo + 8)), Hi)
        end
    end.

%% Check staged-argument frame window for `(count-reg, base-reg)`: fails closed unless `count-reg` has a proven
%% unsigned upper bound `N = ub - 1`. When `N == 0`, `base-reg` is never dereferenced; when `N > 0`, `base-reg`
%% MUST be a tracked frame pointer at an aligned offset inside both the allocated stack `[rsp+8 .. -8)` and the
%% counted GC-slot window `[rbp - 8*(nslots+1) .. rbp - 8)` whose entire footprint `[off .. off + 8*N)` holds
%% initialized tagged values and stays strictly below `-8`.
% local
% -spec xav_amir_staged_window_err(xai_amir_st(), integer(), integer(), string(), string(), integer()) -> string().
xav_amir_staged_window_err(St, CntReg, BaseReg, Tgt, FnName, Idx) ->
    Fpm = al_at(St, 10),
    Ubnds = al_at(St, 11),
    Um = al_at(St, 12),
    Flags = al_at(St, 2),
    Framed = xav_flag_pm(Flags, 1),
    HasPushi = xav_flag_pm(Flags, 2),
    Nslots = al_at(St, 1),
    Be = case (al_len(Fpm) =:= 0) of
        true -> nil;
        false -> al_map_get_or(Fpm, BaseReg, nil)
    end,
    case ((Um band xav_bitm(CntReg)) =:= 0) of
        true -> (FnName ++ "@" ++ al_str(Idx) ++ ": staged-array count in " ++ xav_reg_name(CntReg) ++ " has no proven upper bound for " ++ Tgt);
        false -> MaxCnt = al_wrap((maps:get(CntReg, Ubnds, nil) - 1)),
        case (MaxCnt =< 0) of
            true -> "";
            false -> case ((Be =:= nil orelse Be =:= []) orelse
                (not al_truthy(Framed)) orelse
                (not al_truthy(HasPushi)) orelse
                (not is_number(Be))) of
                true -> (FnName ++ "@" ++ al_str(Idx) ++ ": staged-array base in " ++ xav_reg_name(BaseReg) ++ " is not a counted frame pointer for " ++ Tgt);
                false -> RbpOff = al_wrap((Be + 8)),
                GcLo = al_wrap((-8 * al_wrap((Nslots + 1)))),
                EndOff = al_wrap((RbpOff + al_wrap((8 * MaxCnt)))),
                case (RbpOff < al_wrap((al_at(St, 0) + 8))) of
                    true -> (FnName ++ "@" ++ al_str(Idx) ++ ": staged-array base [rbp" ++ al_str(RbpOff) ++ "] below allocated stack rsp for " ++ Tgt);
                    false -> case ((RbpOff < GcLo) orelse (RbpOff >= -8) orelse (not ((RbpOff band 7) =:= 0))) of
                        true -> (FnName ++ "@" ++ al_str(Idx) ++ ": staged-array base [rbp" ++ al_str(RbpOff) ++ "] outside counted GC window for " ++ Tgt);
                        false -> case (EndOff > -8) of
                            true -> (FnName ++ "@" ++ al_str(Idx) ++ ": staged-array footprint [rbp" ++ al_str(RbpOff) ++ " + " ++ al_str(al_wrap((8 * MaxCnt))) ++ ") overlaps protected frame header for " ++ Tgt);
                            false -> case al_truthy(xav_amir_staged_slots_bad_p(al_at(St, 6), RbpOff, EndOff)) of
                                true -> (FnName ++ "@" ++ al_str(Idx) ++ ": staged-array footprint [rbp" ++ al_str(RbpOff) ++ ".." ++ al_str(EndOff) ++ ") contains raw/uninit slot for " ++ Tgt);
                                false -> ""
                            end
                        end
                    end
                end
            end
        end
    end.

%% Check one SysV/closure argument register `r` at a call/jmp to `tgt` (or indirect when `tgt` is nil).
% local
% -spec xav_amir_check_arg_reg(integer(), xai_fp_map(), integer(), any(), integer(), integer(), integer(), string(), integer()) -> string().
xav_amir_check_arg_reg(R, Fpm, Dm, Tgt, AllowFrameR, AllowElblR, AllowTcR, FnName, Idx) ->
    Bit = xav_bitm(R),
    case ((not (R =:= AllowTcR)) andalso maps:is_key(al_wrap((R + 16)), Fpm)) of
        true -> (FnName ++ "@" ++ al_str(Idx) ++ ": thread-context pointer passed in " ++ xav_reg_name(R) ++ " to " ++ case (Tgt =:= nil orelse Tgt =:= []) of
    true -> "<indirect>";
    false -> al_str(Tgt)
end);
        false -> case (not ((al_map_get_or(Fpm, 36, 0) band Bit) =:= 0)) of
            true -> (FnName ++ "@" ++ al_str(Idx) ++ ": local code label passed in " ++ xav_reg_name(R) ++ " to " ++ case (Tgt =:= nil orelse Tgt =:= []) of
    true -> "<indirect>";
    false -> al_str(Tgt)
end);
            false -> case ((not (R =:= AllowElblR)) andalso (not ((al_map_get_or(Fpm, 37, 0) band Bit) =:= 0))) of
                true -> (FnName ++ "@" ++ al_str(Idx) ++ ": rip-relative label address passed in " ++ xav_reg_name(R) ++ " to " ++ case (Tgt =:= nil orelse Tgt =:= []) of
    true -> "<indirect>";
    false -> al_str(Tgt)
end);
                false -> case ((not (R =:= AllowFrameR)) andalso maps:is_key(R, Fpm)) of
                    true -> (FnName ++ "@" ++ al_str(Idx) ++ ": frame pointer passed in " ++ xav_reg_name(R) ++ " to " ++ case (Tgt =:= nil orelse Tgt =:= []) of
    true -> "<indirect>";
    false -> al_str(Tgt)
end);
                    false -> case ((not ((Dm band Bit) =:= 0)) andalso al_truthy(xav_amir_clob_arg_checked_p(Tgt, R))) of
                        true -> (FnName ++ "@" ++ al_str(Idx) ++ ": call-clobbered register passed in " ++ xav_reg_name(R) ++ " to " ++ al_str(Tgt));
                        false -> ""
                    end
                end
            end
        end
    end.

%% True when a call-clobbered dead register (state slot 13) in `r` must be rejected at a transfer to `tgt`: every
%% direct target but an indirect one (`nil`, whose arity is unknown), the published multi-value return registers
%% (checked through the slot-13 publication bad flag instead), r10 of rt_call_clo (an output there) and the
%% forwarded argument registers of rt_tail_guard (checked against the tail callee, xav-amir-tg-clob-err).
% local
% -spec xav_amir_clob_arg_checked_p(any(), integer()) -> boolean().
xav_amir_clob_arg_checked_p(Tgt, R) ->
    case (Tgt =:= nil orelse Tgt =:= []) of
        true -> nil;
        false -> case (Tgt =:= "<mv-return>") of
            true -> nil;
            false -> case (Tgt =:= "rt_call_clo") of
                true -> (not (R =:= 10));
                false -> case (Tgt =:= "rt_tail_guard") of
                    true -> (R =:= 11);
                    false -> true
                end
            end
        end
    end.

%% Check every GPR set in `mask` (ascending register order) at a transfer to `tgt` with xav-amir-check-arg-reg.
% -spec xav_amir_check_mask_regs(integer(), integer(), xai_fp_map(), integer(), any(), integer(), integer(), integer(), string(), integer()) -> string().
xav_amir_check_mask_regs(Mask, R, Fpm, Dm, Tgt, AllowFrameR, AllowElblR, AllowTcR, FnName, Idx) ->
    case ((Mask =:= 0) orelse (R >= 16)) of
        true -> "";
        false -> case ((Mask band 1) =:= 0) of
            true -> xav_amir_check_mask_regs(
                (Mask bsr 1),
                al_wrap((R + 1)),
                Fpm,
                Dm,
                Tgt,
                AllowFrameR,
                AllowElblR,
                AllowTcR,
                FnName,
                Idx
            );
            false -> E = xav_amir_check_arg_reg(R, Fpm, Dm, Tgt, AllowFrameR, AllowElblR, AllowTcR, FnName, Idx),
            case (not (E =:= "")) of
                true -> E;
                false ->
                    xav_amir_check_mask_regs(
                        (Mask bsr 1),
                        al_wrap((R + 1)),
                        Fpm,
                        Dm,
                        Tgt,
                        AllowFrameR,
                        AllowElblR,
                        AllowTcR,
                        FnName,
                        Idx
                    )
            end
        end
    end.

%% Check the first `n` SysV GPR argument registers (`rdi, rsi, rdx, rcx, r8, r9`) in exact order with zero list allocation.
% local
% -spec xav_amir_check_sysv_n(integer(), xai_fp_map(), integer(), any(), integer(), integer(), integer(), string(), integer()) -> string().
xav_amir_check_sysv_n(N, Fpm, Dm, Tgt, AllowFrameR, AllowElblR, AllowTcR, FnName, Idx) ->
    case (N =< 0) of
        true -> "";
        false ->
            E1 = xav_amir_check_arg_reg(7, Fpm, Dm, Tgt, AllowFrameR, AllowElblR, AllowTcR, FnName, Idx),
            case ((not (E1 =:= "")) orelse (N =< 1)) of
                true -> E1;
                false ->
                    E2 = xav_amir_check_arg_reg(6, Fpm, Dm, Tgt, AllowFrameR, AllowElblR, AllowTcR, FnName, Idx),
                    case ((not (E2 =:= "")) orelse (N =< 2)) of
                        true -> E2;
                        false ->
                            E3 = xav_amir_check_arg_reg(2, Fpm, Dm, Tgt, AllowFrameR, AllowElblR, AllowTcR, FnName, Idx),
                            case ((not (E3 =:= "")) orelse (N =< 3)) of
                                true -> E3;
                                false ->
                                    E4 = xav_amir_check_arg_reg(1, Fpm, Dm, Tgt, AllowFrameR, AllowElblR, AllowTcR, FnName, Idx),
                                    case ((not (E4 =:= "")) orelse (N =< 4)) of
                                        true -> E4;
                                        false ->
                                            E5 = xav_amir_check_arg_reg(8, Fpm, Dm, Tgt, AllowFrameR, AllowElblR, AllowTcR, FnName, Idx),
                                            case ((not (E5 =:= "")) orelse (N =< 5)) of
                                                true -> E5;
                                                false -> xav_amir_check_arg_reg(9, Fpm, Dm, Tgt, AllowFrameR, AllowElblR, AllowTcR, FnName, Idx)
                                            end
                                    end
                            end
                    end
            end
    end.

%% Check closure-call argument registers `(7, 6, 2, 10)` in exact order with zero list allocation.
% local
% -spec xav_amir_check_clo_regs(xai_fp_map(), integer(), any(), integer(), string(), integer()) -> string().
xav_amir_check_clo_regs(Fpm, Dm, Tgt, AllowFrameR, FnName, Idx) ->
    E = xav_amir_check_sysv_n(3, Fpm, Dm, Tgt, AllowFrameR, -1, -1, FnName, Idx),
    case (not (E =:= "")) of
        true -> E;
        false -> xav_amir_check_arg_reg(10, Fpm, Dm, Tgt, AllowFrameR, -1, -1, FnName, Idx)
    end.

%% Check `rt_tail_guard` argument registers `(7, 6, 2, 1, 8, 9, 10, 0, 11)` in exact order with zero list allocation.
% local
% -spec xav_amir_check_tg_regs(xai_fp_map(), integer(), any(), string(), integer()) -> string().
xav_amir_check_tg_regs(Fpm, Dm, Tgt, FnName, Idx) ->
    E = xav_amir_check_sysv_n(6, Fpm, Dm, Tgt, -1, 11, -1, FnName, Idx),
    case (not (E =:= "")) of
        true -> E;
        false ->
            E7 = xav_amir_check_arg_reg(10, Fpm, Dm, Tgt, -1, 11, -1, FnName, Idx),
            case (not (E7 =:= "")) of
                true -> E7;
                false ->
                    E8 = xav_amir_check_arg_reg(0, Fpm, Dm, Tgt, -1, 11, -1, FnName, Idx),
                    case (not (E8 =:= "")) of
                        true -> E8;
                        false -> xav_amir_check_arg_reg(11, Fpm, Dm, Tgt, -1, 11, -1, FnName, Idx)
                    end
            end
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
            (Nm =:= "rt_b_bits_to_f64") orelse
            (Nm =:= "rt_b_bytes_ascii_upcase") orelse
            (Nm =:= "rt_b_bytes_ascii_downcase") orelse
            (Nm =:= "rt_b_bytes_keccak_f1600") orelse
            (Nm =:= "rt_b_bytes_sha512") orelse
            (Nm =:= "rt_b_bytes_sha384")) of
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
                (Nm =:= "rt_b_bytes_scan_atom") orelse
                (Nm =:= "rt_b_bytes_aes128_ecb_block")) of
                true -> 2;
                false -> case ((Nm =:= "rt_b_bytes_patch_u32") orelse
                    (Nm =:= "rt_b_bytes_write_file") orelse
                    (Nm =:= "rt_b_bytes_find_byte") orelse
                    (Nm =:= "rt_b_bytes_find_json_special") orelse
                    (Nm =:= "rt_b_bytes_skip_json_ws") orelse
                    (Nm =:= "rt_b_bytes_from_tvec") orelse
                    (Nm =:= "rt_b_bytes_to_i64_vec") orelse
                    (Nm =:= "rt_b_bytes_to_f64_vec") orelse
                    (Nm =:= "rt_b_bytes_to_i32_vec") orelse
                    (Nm =:= "rt_b_bytes_to_f32_vec") orelse
                    (Nm =:= "rt_b_bytes_crc32c") orelse
                    (Nm =:= "rt_b_bytes_keccak_absorb")) of
                    true -> 3;
                    false -> case ((Nm =:= "rt_b_bytes_find_byte_in") orelse
                        (Nm =:= "rt_b_bytes_xxh32") orelse
                        (Nm =:= "rt_b_bytes_xxh64") orelse
                        (Nm =:= "rt_b_bytes_xxh64_low") orelse
                        (Nm =:= "rt_b_bytes_aes128_gcm_seal") orelse
                        (Nm =:= "rt_b_bytes_aes128_gcm_open") orelse
                        (Nm =:= "rt_b_bytes_aes256_gcm_seal") orelse
                        (Nm =:= "rt_b_bytes_aes256_gcm_open") orelse
                        (Nm =:= "rt_b_bytes_chacha20_poly1305_seal") orelse
                        (Nm =:= "rt_b_bytes_chacha20_poly1305_open") orelse
                        (Nm =:= "rt_b_bytes_keccak_sponge")) of
                        true -> 4;
                        false -> -1
                    end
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
                        false -> case ((Nm =:= "rt_b_crc32c_str") orelse (Nm =:= "rt_b_crc32c_u8_vec")) of
                            true -> 4;
                            false -> -1
                        end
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
            (Nm =:= "rt_b_fixnump") orelse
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
            (Nm =:= "rt_b_f64_vec_sum_u") orelse
            (Nm =:= "rt_b_f32_vec_from_list") orelse
            (Nm =:= "rt_b_f32_vec_len") orelse
            (Nm =:= "rt_b_f32_vec_sum") orelse
            (Nm =:= "rt_b_f64_to_bits")) of
            true -> 1;
            false -> case ((Nm =:= "rt_b_f64_vec_axpy") orelse
                (Nm =:= "rt_b_f64_vec_set") orelse
                (Nm =:= "rt_b_f32_vec_set") orelse
                (Nm =:= "rt_b_f64_beam_sort") orelse
                (Nm =:= "rt_b_f64_vec_dot_sel") orelse
                (Nm =:= "rt_b_f64_vec_mul_add1")) of
                true -> 3;
                false -> case al_truthy(xav_str_starts_with_p(Nm, "rt_b_fd_")) of
                    true -> xav_amir_rt_arity_fd(Nm);
                    false -> case ((Nm =:= "rt_b_f64_beam_reset") orelse (Nm =:= "rt_b_f64_vec_mask_dot")) of
                        true -> 4;
                        false -> case ((Nm =:= "rt_b_f64_vec_filter_sel") orelse
                            (Nm =:= "rt_b_f64_vec_scatter_add") orelse
                            (Nm =:= "rt_b_f32_vec_dot_at")) of
                            true -> 5;
                            false -> case ((Nm =:= "rt_b_f64_beam_merge") orelse
                                (Nm =:= "rt_b_f64_vec_mask_filter") orelse
                                (Nm =:= "rt_b_f64_vec_scatter_add2") orelse
                                (Nm =:= "rt_b_f32_beam_search") orelse
                                (Nm =:= "rt_b_f32_beam_step") orelse
                                (Nm =:= "rt_b_f32_vec_dot_batch") orelse
                                (Nm =:= "rt_b_f32_vec_dot_rows") orelse
                                (Nm =:= "rt_b_f32_vec_rng_select")) of
                                true -> 6;
                                false -> case (al_truthy(xav_str_starts_with_p(Nm, "rt_b_fx")) orelse
                                    al_truthy(xav_str_starts_with_p(Nm, "rt_b_f64_")) orelse
                                    al_truthy(xav_str_starts_with_p(Nm, "rt_b_f32_"))) of
                                    true -> 2;
                                    false -> -1
                                end
                            end
                        end
                    end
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
                false -> case ((Nm =:= "rt_b_i32_vec_filter_sel") orelse
                    (Nm =:= "rt_b_i32_vec_hist") orelse
                    (Nm =:= "rt_b_i64_vec_radix_part8") orelse
                    (Nm =:= "rt_b_i64_vec_hash_sum") orelse
                    (Nm =:= "rt_b_i64_vec_ntt")) of
                    true -> 4;
                    false -> case ((Nm =:= "rt_b_i32_vec_mask_range") orelse (Nm =:= "rt_b_i32_vec_filter_range")) of
                        true -> 5;
                        false -> case (Nm =:= "rt_b_i32_vec_pack_cond") of
                            true -> 6;
                            false -> case (al_truthy(xav_str_starts_with_p(Nm, "rt_b_i64_vec_")) orelse
                                al_truthy(xav_str_starts_with_p(Nm, "rt_b_i32_vec_"))) of
                                true -> 2;
                                false -> -1
                            end
                        end
                    end
                end
            end
        end;
        _ -> -1
    end.

%% Exact SysV GPR arity (or -1) of the `rt_b_fd_*` file-descriptor and mmap helpers (`src/xa_air_rt_w1_fd.aln`,
%% `src/xa_air_rt_w1_uring.aln`), so a call reads exactly its argument registers rather than all six.
% local
% -spec xav_amir_rt_arity_fd(string()) -> integer().
xav_amir_rt_arity_fd(Nm) ->
    case ((Nm =:= "rt_b_fd_close") orelse
        (Nm =:= "rt_b_fd_size") orelse
        (Nm =:= "rt_b_fd_fdatasync") orelse
        (Nm =:= "rt_b_fd_fsync_dir") orelse
        (Nm =:= "rt_b_fd_munmap") orelse
        (Nm =:= "rt_b_fd_mmap_len")) of
        true -> 1;
        false -> case ((Nm =:= "rt_b_fd_write_append") orelse
            (Nm =:= "rt_b_fd_ftruncate") orelse
            (Nm =:= "rt_b_fd_flock") orelse
            (Nm =:= "rt_b_fd_mmap_read_i64")) of
            true -> 2;
            false -> case ((Nm =:= "rt_b_fd_open") orelse
                (Nm =:= "rt_b_fd_pread") orelse
                (Nm =:= "rt_b_fd_pwrite") orelse
                (Nm =:= "rt_b_fd_pread_u8") orelse
                (Nm =:= "rt_b_fd_fallocate") orelse
                (Nm =:= "rt_b_fd_fallocate_keep_size") orelse
                (Nm =:= "rt_b_fd_mmap_ro") orelse
                (Nm =:= "rt_b_fd_mmap_read_u8") orelse
                (Nm =:= "rt_b_fd_mmap_read_i64_vec") orelse
                (Nm =:= "rt_b_fd_mmap_read_f64_vec") orelse
                (Nm =:= "rt_b_fd_mmap_read_i32_vec") orelse
                (Nm =:= "rt_b_fd_mmap_read_f32_vec")) of
                true -> 3;
                false -> case (Nm =:= "rt_b_fd_pwrite_u8") of
                    true -> 5;
                    false -> -1
                end
            end
        end
    end.

%% Exact fixed arity for `rt_b_*` helpers (high char buckets 'l'..'x', mirroring `xa-be-x64-rt-fixed-arity-b-hi`).
% local
% -spec xav_amir_rt_arity_b_hi(string(), integer()) -> integer().
xav_amir_rt_arity_b_hi(Nm, C5) ->
    case C5 of
        108 -> case ((Nm =:= "rt_b_len") orelse (Nm =:= "rt_b_length") orelse (Nm =:= "rt_b_list_to_vec")) of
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
                false -> case ((Nm =:= "rt_b_map_put") orelse (Nm =:= "rt_b_map_fold")) of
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
            (Nm =:= "rt_b_self")) of
            true -> 0;
            false -> case (Nm =:= "rt_b_sys_fd_write_bytes") of
                true -> 4;
                false -> case (Nm =:= "rt_b_strbuf_push_slice") of
                    true -> 4;
                    false -> case ((Nm =:= "rt_b_substring") orelse
                        (Nm =:= "rt_b_string_eq_at") orelse
                        (Nm =:= "rt_b_string_find") orelse
                        (Nm =:= "rt_b_slice") orelse
                        (Nm =:= "rt_b_shm_ring_call") orelse
                        (Nm =:= "rt_b_sys_fd_read_ptr") orelse
                        (Nm =:= "rt_b_sys_fd_read_exact_ptr") orelse
                        (Nm =:= "rt_b_sys_fd_write_ptr") orelse
                        (Nm =:= "rt_b_strbuf_push_backref")) of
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
                                (Nm =:= "rt_b_strbufp") orelse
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
                                (Nm =:= "rt_b_strbuf_new") orelse
                                (Nm =:= "rt_b_sys_random_bytes") orelse
                                (Nm =:= "rt_b_strbuf_len") orelse
                                (Nm =:= "rt_b_strbuf_to_str") orelse
                                (Nm =:= "rt_b_strbuf_clear")) of
                                true -> 1;
                                false -> -1
                            end
                        end
                    end
                end
            end
        end;
        117 -> case (Nm =:= "rt_b_uring_probe") of
            true -> 0;
            false -> case ((Nm =:= "rt_b_uring_open") orelse (Nm =:= "rt_b_uring_close")) of
                true -> 1;
                false -> case ((Nm =:= "rt_b_uring_batch_pwrite_sync") orelse (Nm =:= "rt_b_uring_ring_pread_u8")) of
                    true -> 4;
                    false -> case (Nm =:= "rt_b_uring_ring_pwrite_sync") of
                        true -> 5;
                        false -> case ((Nm =:= "rt_b_unix_read_line_bounded") orelse
                            (Nm =:= "rt_b_unix_write_bounded") orelse
                            (Nm =:= "rt_b_u8_vec_set") orelse
                            (Nm =:= "rt_b_u8_vec_find") orelse
                            (Nm =:= "rt_b_u8_vec_copy_str") orelse
                            (Nm =:= "rt_b_uring_batch_pread_u8")) of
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
                                    false -> case ((Nm =:= "rt_b_u8_vec_adc_rows") orelse (Nm =:= "rt_b_u8_vec_hamming_rows")) of
                                        true -> 6;
                                        false -> -1
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end;
        118 -> case ((Nm =:= "rt_b_vec_ref") orelse (Nm =:= "rt_b_vec_make")) of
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

%% Exact SysV GPR arity (`0..6`, or `-1` if unknown) for Tier A `rt_ffi_*` helpers (matches `src/xa_air_rt_pal_ffi.aln`
%% and `src/xa_comp_mac.aln`; `rt_ffi_box_f64` takes its `f64` argument in `xmm0`, so its GPR arity is 0).
% local
% -spec xav_amir_rt_arity_ffi(string()) -> integer().
xav_amir_rt_arity_ffi(Nm) ->
    case (al_len(Nm) < 9) of
        true -> -1;
        false ->
            case al_at(Nm, 7) of
                97 -> case (Nm =:= "rt_ffi_alloc_buf") of
                    true -> 1;
                    false -> -1
                end;
                98 -> case (Nm =:= "rt_ffi_box_f64") of
                    true -> 0;
                    false -> case ((Nm =:= "rt_ffi_bool_to_val") orelse (Nm =:= "rt_ffi_bmi2_probe")) of
                        true -> 1;
                        false -> -1
                    end
                end;
                99 -> case ((Nm =:= "rt_ffi_cleanup_pop_one") orelse (Nm =:= "rt_ffi_clear_last_err")) of
                    true -> 0;
                    false -> case ((Nm =:= "rt_ffi_cleanup_unwind") orelse (Nm =:= "rt_ffi_cstr_to_val")) of
                        true -> 1;
                        false -> case (Nm =:= "rt_ffi_copy_at") of
                            true -> 5;
                            false -> -1
                        end
                    end
                end;
                102 -> case (Nm =:= "rt_ffi_free_buf") of
                    true -> 2;
                    false -> case ((Nm =:= "rt_ffi_f64_dot_norm_ptr") orelse
                        (Nm =:= "rt_ffi_f64_dot_ptr") orelse
                        (Nm =:= "rt_ffi_find_json_special")) of
                        true -> 3;
                        false -> -1
                    end
                end;
                105 -> case (Nm =:= "rt_ffi_i64_to_val") of
                    true -> 1;
                    false -> -1
                end;
                108 -> case ((Nm =:= "rt_ffi_leb128_dec_bmi2") orelse (Nm =:= "rt_ffi_leb128_enc_bmi2")) of
                    true -> 5;
                    false -> -1
                end;
                109 -> case ((Nm =:= "rt_ffi_memcpy") orelse (Nm =:= "rt_ffi_memset")) of
                    true -> 3;
                    false -> case (Nm =:= "rt_ffi_memeq") of
                        true -> 5;
                        false -> -1
                    end
                end;
                110 -> case (Nm =:= "rt_ffi_null_ptr") of
                    true -> 0;
                    false -> -1
                end;
                112 -> case (Nm =:= "rt_ffi_ptr_null_p") of
                    true -> 1;
                    false -> case (Nm =:= "rt_ffi_ptr_add") of
                        true -> 2;
                        false -> case ((Nm =:= "rt_ffi_parse_f64_to") orelse (Nm =:= "rt_ffi_parse_i64_to")) of
                            true -> 5;
                            false -> -1
                        end
                    end
                end;
                114 -> case ((Nm =:= "rt_ffi_read_bytes") orelse
                    (Nm =:= "rt_ffi_read_cstr") orelse
                    (Nm =:= "rt_ffi_read_f64") orelse
                    (Nm =:= "rt_ffi_read_f64_vec") orelse
                    (Nm =:= "rt_ffi_read_i32") orelse
                    (Nm =:= "rt_ffi_read_i64") orelse
                    (Nm =:= "rt_ffi_read_i64_fx") orelse
                    (Nm =:= "rt_ffi_read_i64_vec") orelse
                    (Nm =:= "rt_ffi_read_str") orelse
                    (Nm =:= "rt_ffi_read_u32") orelse
                    (Nm =:= "rt_ffi_read_u8")) of
                    true -> 2;
                    false -> case (Nm =:= "rt_ffi_read_f64_vec_into") of
                        true -> 3;
                        false -> case ((Nm =:= "rt_ffi_read_leb128_to") orelse
                            (Nm =:= "rt_ffi_read_zigzag_array") orelse
                            (Nm =:= "rt_ffi_read_zigzag_to")) of
                            true -> 5;
                            false -> -1
                        end
                    end
                end;
                115 -> case (Nm =:= "rt_ffi_state_get") of
                    true -> 0;
                    false -> case ((Nm =:= "rt_ffi_secret_alloc") orelse
                        (Nm =:= "rt_ffi_set_last_err_val") orelse
                        (Nm =:= "rt_ffi_state_set")) of
                        true -> 1;
                        false -> case (Nm =:= "rt_ffi_set_last_err") of
                            true -> 2;
                            false -> case ((Nm =:= "rt_ffi_skip_json_ws") orelse (Nm =:= "rt_ffi_span_eq")) of
                                true -> 3;
                                false -> case (Nm =:= "rt_ffi_scan_copy_json_str") of
                                    true -> 6;
                                    false -> -1
                                end
                            end
                        end
                    end
                end;
                117 -> case (Nm =:= "rt_ffi_u64_to_val") of
                    true -> 1;
                    false -> -1
                end;
                118 -> case ((Nm =:= "rt_ffi_val_to_bool") orelse
                    (Nm =:= "rt_ffi_val_to_cstr_buf") orelse
                    (Nm =:= "rt_ffi_val_to_f32") orelse
                    (Nm =:= "rt_ffi_val_to_f64") orelse
                    (Nm =:= "rt_ffi_val_to_i32") orelse
                    (Nm =:= "rt_ffi_val_to_i64") orelse
                    (Nm =:= "rt_ffi_val_to_u32") orelse
                    (Nm =:= "rt_ffi_val_to_u64")) of
                    true -> 1;
                    false -> -1
                end;
                119 -> case ((Nm =:= "rt_ffi_write_bytes") orelse
                    (Nm =:= "rt_ffi_write_f64") orelse
                    (Nm =:= "rt_ffi_write_f64_vec") orelse
                    (Nm =:= "rt_ffi_write_i32") orelse
                    (Nm =:= "rt_ffi_write_i64") orelse
                    (Nm =:= "rt_ffi_write_i64_vec") orelse
                    (Nm =:= "rt_ffi_write_u8")) of
                    true -> 3;
                    false -> case ((Nm =:= "rt_ffi_write_leb128") orelse (Nm =:= "rt_ffi_write_zigzag")) of
                        true -> 4;
                        false -> case ((Nm =:= "rt_ffi_write_zigzag_array") orelse (Nm =:= "rt_ffi_write_zigzag_from")) of
                            true -> 5;
                            false -> -1
                        end
                    end
                end;
                122 -> case (Nm =:= "rt_ffi_zeroize") of
                    true -> 2;
                    false -> -1
                end;
                _ -> -1
            end
    end.

%% Exact SysV GPR arity (`0..5`, or `-1` if unknown) for Tier A `rt_acr_*` helpers.
% local
% -spec xav_amir_rt_arity_acr(string()) -> integer().
xav_amir_rt_arity_acr(Nm) ->
    case (al_len(Nm) < 9) of
        true -> -1;
        false -> case al_truthy(string_eq_at(Nm, 7, "io_")) of
            true -> case ((Nm =:= "rt_acr_io_read_line") orelse (Nm =:= "rt_acr_io_sys_getcwd")) of
                true -> 0;
                false -> case ((Nm =:= "rt_acr_io_proc_read_line") orelse
                    (Nm =:= "rt_acr_io_proc_spawn") orelse
                    (Nm =:= "rt_acr_io_proc_wait") orelse
                    (Nm =:= "rt_acr_io_read_file") orelse
                    (Nm =:= "rt_acr_io_sys_lstat") orelse
                    (Nm =:= "rt_acr_io_sys_mkdir") orelse
                    (Nm =:= "rt_acr_io_sys_readdir") orelse
                    (Nm =:= "rt_acr_io_sys_readlink") orelse
                    (Nm =:= "rt_acr_io_sys_stat") orelse
                    (Nm =:= "rt_acr_io_sys_unlink")) of
                    true -> 1;
                    false -> case ((Nm =:= "rt_acr_io_append_file") orelse
                        (Nm =:= "rt_acr_io_proc_write") orelse
                        (Nm =:= "rt_acr_io_sys_exec") orelse
                        (Nm =:= "rt_acr_io_sys_rename") orelse
                        (Nm =:= "rt_acr_io_write_file")) of
                        true -> 2;
                        false -> case ((Nm =:= "rt_acr_io_bytes_write_file") orelse (Nm =:= "rt_acr_io_shm_ring_call")) of
                            true -> 3;
                            false -> -1
                        end
                    end
                end
            end;
            false -> case al_truthy(string_eq_at(Nm, 7, "tcp")) of
                true -> case ((Nm =:= "rt_acr_tcp_close") orelse
                    (Nm =:= "rt_acr_tcp_listen") orelse
                    (Nm =:= "rt_acr_tcp_listen_reuseport") orelse
                    (Nm =:= "rt_acr_tcp6_listen") orelse
                    (Nm =:= "rt_acr_tcp6_listen_reuseport")) of
                    true -> 1;
                    false -> case (Nm =:= "rt_acr_tcp_accept") of
                        true -> 2;
                        false -> case ((Nm =:= "rt_acr_tcp_connect") orelse
                            (Nm =:= "rt_acr_tcp6_connect") orelse
                            (Nm =:= "rt_acr_tcp_read") orelse
                            (Nm =:= "rt_acr_tcp_sendfile") orelse
                            (Nm =:= "rt_acr_tcp_write")) of
                            true -> 3;
                            false -> case (Nm =:= "rt_acr_tcp_owner_cas") of
                                true -> 4;
                                false -> -1
                            end
                        end
                    end
                end;
                false -> case al_truthy(string_eq_at(Nm, 7, "udp_")) of
                    true -> case (Nm =:= "rt_acr_udp_close") of
                        true -> 1;
                        false -> case ((Nm =:= "rt_acr_udp_bind") orelse (Nm =:= "rt_acr_udp_set_gro")) of
                            true -> 2;
                            false -> case ((Nm =:= "rt_acr_udp_recv_from") orelse (Nm =:= "rt_acr_udp_recv_gro")) of
                                true -> 3;
                                false -> case ((Nm =:= "rt_acr_udp_recv_batch") orelse (Nm =:= "rt_acr_udp_gro_split")) of
                                    true -> 4;
                                    false -> case ((Nm =:= "rt_acr_udp_send_batch") orelse (Nm =:= "rt_acr_udp_send_to")) of
                                        true -> 5;
                                        false -> case (Nm =:= "rt_acr_udp_send_gso") of
                                            true -> 6;
                                            false -> -1
                                        end
                                    end
                                end
                            end
                        end
                    end;
                    false -> case al_truthy(string_eq_at(Nm, 7, "unix_")) of
                        true -> case ((Nm =:= "rt_acr_unix_accept") orelse
                            (Nm =:= "rt_acr_unix_close") orelse
                            (Nm =:= "rt_acr_unix_connect") orelse
                            (Nm =:= "rt_acr_unix_listen") orelse
                            (Nm =:= "rt_acr_unix_read_line")) of
                            true -> 1;
                            false -> case (Nm =:= "rt_acr_unix_write") of
                                true -> 2;
                                false -> case ((Nm =:= "rt_acr_unix_read_line_bounded") orelse (Nm =:= "rt_acr_unix_write_bounded")) of
                                    true -> 3;
                                    false -> -1
                                end
                            end
                        end;
                        false -> case ((Nm =:= "rt_acr_poll") orelse (Nm =:= "rt_acr_recv") orelse (Nm =:= "rt_acr_self")) of
                            true -> 0;
                            false -> case ((Nm =:= "rt_acr_demonitor") orelse
                                (Nm =:= "rt_acr_force") orelse
                                (Nm =:= "rt_acr_future") orelse
                                (Nm =:= "rt_acr_link") orelse
                                (Nm =:= "rt_acr_monitor") orelse
                                (Nm =:= "rt_acr_monotonic_ns") orelse
                                (Nm =:= "rt_acr_par_run") orelse
                                (Nm =:= "rt_acr_pid_alive") orelse
                                (Nm =:= "rt_acr_recv_f64_vec") orelse
                                (Nm =:= "rt_acr_recv_i64_vec") orelse
                                (Nm =:= "rt_acr_recv_mbox_raw") orelse
                                (Nm =:= "rt_acr_recv_timeout") orelse
                                (Nm =:= "rt_acr_trap_exit") orelse
                                (Nm =:= "rt_acr_unlink")) of
                                true -> 1;
                                false -> case ((Nm =:= "rt_acr_exit_signal") orelse
                                    (Nm =:= "rt_acr_node_listen") orelse
                                    (Nm =:= "rt_acr_pmap") orelse
                                    (Nm =:= "rt_acr_pmap_vec") orelse
                                    (Nm =:= "rt_acr_send") orelse
                                    (Nm =:= "rt_acr_send_move") orelse
                                    (Nm =:= "rt_acr_spawn")) of
                                    true -> 2;
                                    false -> case ((Nm =:= "rt_acr_epoll_wait_fd") orelse (Nm =:= "rt_acr_node_connect")) of
                                        true -> 3;
                                        false -> case (Nm =:= "rt_acr_pfold") of
                                            true -> 4;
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
    end.

%% Return the fixed SysV argument count (`0..6`) for an `rt_*` target (using exact arity tables to avoid
%% false positives on dead scratch registers left by `h.catch.enter` or prior operations).
% local
% -spec xav_amir_rt_arity(string()) -> integer().
xav_amir_rt_arity(Tgt) ->
    case al_truthy(xav_trap_label_p(Tgt)) of
        true -> 0;
        false -> case ((al_len(Tgt) >= 6) andalso al_truthy(string_eq_at(Tgt, 0, "rt_b_"))) of
            true -> C5 = al_at(Tgt, 5),
            Ar = case (C5 < 108) of
                true -> xav_amir_rt_arity_b_lo(Tgt, C5);
                false -> xav_amir_rt_arity_b_hi(Tgt, C5)
            end,
            case (Ar >= 0) of
                true -> Ar;
                false -> 6
            end;
            false -> case ((al_len(Tgt) >= 9) andalso al_truthy(string_eq_at(Tgt, 0, "rt_ffi_"))) of
                true -> Ar_1 = xav_amir_rt_arity_ffi(Tgt),
                case (Ar_1 >= 0) of
                    true -> Ar_1;
                    false -> 6
                end;
                false -> case ((al_len(Tgt) >= 9) andalso al_truthy(string_eq_at(Tgt, 0, "rt_acr_"))) of
                    true -> Ar_2 = xav_amir_rt_arity_acr(Tgt),
                    case (Ar_2 >= 0) of
                        true -> Ar_2;
                        false -> 6
                    end;
                    false -> case ((al_len(Tgt) >= 9) andalso al_truthy(string_eq_at(Tgt, 0, "rt_fbip_"))) of
                        true -> case ((al_len(Tgt) >= 13) andalso al_truthy(string_eq_at(Tgt, 8, "ffi_"))) of
                            true ->
                                Ar_3 = xav_amir_rt_arity_ffi(("rt_" ++ al_sub(Tgt, 8, al_len(Tgt)))),
                                case (Ar_3 >= 0) of
                                    true -> Ar_3;
                                    false -> 6
                                end;
                            false ->
                                Bn = ("rt_b_" ++ al_sub(Tgt, 8, al_len(Tgt))),
                                C5_1 = al_at(Bn, 5),
                                Ar_4 = case (C5_1 < 108) of
                                    true -> xav_amir_rt_arity_b_lo(Bn, C5_1);
                                    false -> xav_amir_rt_arity_b_hi(Bn, C5_1)
                                end,
                                case (Ar_4 >= 0) of
                                    true -> Ar_4;
                                    false -> 6
                                end
                        end;
                        false -> case ((Tgt =:= "rt_arena_enter") orelse
                            (Tgt =:= "rt_arena_exit_mv") orelse
                            (Tgt =:= "rt_f64_box") orelse
                            (Tgt =:= "rt_f64_box_slow") orelse
                            (Tgt =:= "rt_f64_to_str_raw") orelse
                            (Tgt =:= "rt_sandbox_tick") orelse
                            (Tgt =:= "rt_freeze_const_globals") orelse
                            (Tgt =:= "rt_gc_entry") orelse
                            (Tgt =:= "rt_prim_oob") orelse
                            (Tgt =:= "rt_prim_oob_val")) of
                            true -> 0;
                            false -> case ((Tgt =:= "rt_alloc") orelse
                                (Tgt =:= "rt_alloc_slow") orelse
                                (Tgt =:= "rt_arena_exit") orelse
                                (Tgt =:= "rt_unwind_return") orelse
                                (Tgt =:= "rt_bad_ret") orelse
                                (Tgt =:= "rt_fatal_str") orelse
                                (Tgt =:= "rt_w1d_in_nursery") orelse
                                (Tgt =:= "rt_w1d_vec_writable") orelse
                                (Tgt =:= "rt_w1d_strbuf_writable") orelse
                                (Tgt =:= "rt_f64_unbox") orelse
                                (Tgt =:= "rt_i64_to_val") orelse
                                (Tgt =:= "rt_u64_to_val") orelse
                                (Tgt =:= "rt_val_to_i64") orelse
                                (Tgt =:= "rt_val_to_raw_i64") orelse
                                (Tgt =:= "rt_neg") orelse
                                (Tgt =:= "rt_fbip_reverse") orelse
                                (Tgt =:= "rt_sb_longjmp") orelse
                                (Tgt =:= "rt_aead_hw_probe") orelse
                                (Tgt =:= "rt_aead_aes128_ecb_hw") orelse
                                (Tgt =:= "rt_aead_aes128_gcm_hw") orelse
                                (Tgt =:= "rt_aead_aes256_gcm_hw") orelse
                                (Tgt =:= "rt_aead_chacha20_avx2")) of
                                true -> 1;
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
                                    (Tgt =:= "rt_vref_f64s") orelse
                                    (Tgt =:= "rt_vref_i64s") orelse
                                    (Tgt =:= "rt_fbip_f64_beam_pop")) of
                                    true -> 2;
                                    false -> case ((Tgt =:= "rt_slice_chk") orelse
                                        (Tgt =:= "rt_str_range_to_str") orelse
                                        (Tgt =:= "rt_str_range_to_sym") orelse
                                        (Tgt =:= "rt_crc32c_hw") orelse
                                        (Tgt =:= "rt_sha256_blocks_shani")) of
                                        true -> 3;
                                        false -> case ((Tgt =:= "rt_map_get_str_range") orelse
                                            (Tgt =:= "rt_str_range_eq") orelse
                                            (Tgt =:= "rt_clone_thread")) of
                                            true -> 4;
                                            false -> 6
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

%% Check indirect `call-r` / `jmp-r` target register `treg` for frame-pointer, TC-pointer or call-clobbered dead targets
%% (local code labels in `treg` are already rejected by xav-amir-step-call / xav-amir-step-ctl).
% local
% -spec xav_amir_check_ind_tgt(integer(), xai_fp_map(), integer(), string(), integer()) -> string().
xav_amir_check_ind_tgt(Treg, Fpm, Dm, FnName, Idx) ->
    case ((al_len(Fpm) =:= 0) andalso (Dm =:= 0)) of
        true -> "";
        false -> case maps:is_key(al_wrap((Treg + 16)), Fpm) of
            true -> (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden indirect transfer to thread-context pointer in " ++ xav_reg_name(Treg));
            false -> case maps:is_key(Treg, Fpm) of
                true -> (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden indirect transfer to frame pointer in " ++ xav_reg_name(Treg));
                false -> case (not ((Dm band xav_bitm(Treg)) =:= 0)) of
                    true -> (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden indirect transfer to call-clobbered register " ++ xav_reg_name(Treg));
                    false -> ""
                end
            end
        end
    end.

%% Proven `count - 1` bound of the staged-array count register `r` is positive (the base register may be read),
%% from the separate unsigned upper bounds `(ubnds, um)` of `st`.
% local
% -spec xav_amir_staged_cnt_pos_p(xai_amir_st(), integer()) -> boolean().
xav_amir_staged_cnt_pos_p(St, R) ->
    ((not ((al_at(St, 12) band xav_bitm(R)) =:= 0)) andalso (maps:get(R, al_at(St, 11), nil) > 1)).

%% Live-on-entry GPR mask of a direct user callee `tgt` from the inter-procedural `fn-amasks` table (rt-tbls slot 7):
%% a function of the dump has its computed mask, any other callee (another unit, never verified here) every GPR but
%% rsp/rbp/r12/r13 (53199, fail closed).
% local
% -spec xav_amir_user_callee_mask(any(), list()) -> integer().
xav_amir_user_callee_mask(Tgt, RtTbls) ->
    Amap = case (xav_list_len(RtTbls) >= 8) of
        true -> al_nth(7, RtTbls);
        false -> nil
    end,
    case ((not (Amap =:= nil orelse Amap =:= [])) andalso maps:is_key(Tgt, Amap)) of
        true -> maps:get(Tgt, Amap, nil);
        false -> 53199
    end.

%% Intra-procedural argument provenance check for direct `rt_*` calls/jumps, direct user calls/tail-jumps (against the
%% callee's live-on-entry mask) and indirect `call-r`/`jmp-r`. Enforces TC, local-code-label, exact-label,
%% frame-pointer and call-clobbered-dead rules (with audited exceptions for `rt_alloc_clo`, `rt_tail_guard`,
%% `rt_call_clo` and variadic staged arrays, rt_b_error included: a trap label is exempt only after those).
% -spec xav_amir_call_prov_err(integer(), any(), xai_amir_st(), list(), string(), integer()) -> string().
xav_amir_call_prov_err(Op, Tgt, St, RtTbls, FnName, Idx) ->
    Fpm = al_at(St, 10),
    Dm = xav_cd_dead(al_at(St, 13)),
    Clean = ((al_len(Fpm) =:= 0) andalso (Dm =:= 0)),
    case ((Op =:= 59) orelse (Op =:= 60)) of
        true -> case al_truthy(Clean) of
            true -> "";
            false -> case (not is_number(Tgt)) of
                true -> xav_amir_check_sysv_n(6, Fpm, Dm, nil, -1, -1, -1, FnName, Idx);
                false -> Te = xav_amir_check_ind_tgt(Tgt, Fpm, Dm, FnName, Idx),
                case (not (Te =:= "")) of
                    true -> Te;
                    false -> xav_amir_check_sysv_n(6, Fpm, Dm, nil, -1, Tgt, -1, FnName, Idx)
                end
            end
        end;
        false -> case (not is_list(Tgt)) of
            true -> "";
            false -> case (not al_truthy(string_eq_at(Tgt, 0, "rt_"))) of
                true -> case al_truthy(Clean) of
                    true -> "";
                    false ->
                        xav_amir_check_mask_regs(
                            xav_amir_user_callee_mask(Tgt, RtTbls),
                            0,
                            Fpm,
                            Dm,
                            Tgt,
                            -1,
                            -1,
                            -1,
                            FnName,
                            Idx
                        )
                end;
                false -> case (Tgt =:= "rt_arena_unwind_to") of
                    true -> (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden standalone call to rt_arena_unwind_to outside verified catch-arena-unwind block");
                    false -> case (Tgt =:= "rt_call_clo") of
                        true -> We = xav_amir_staged_window_err(St, 6, 2, Tgt, FnName, Idx),
                        case (not (We =:= "")) of
                            true -> We;
                            false -> case al_truthy(Clean) of
                                true -> "";
                                false -> xav_amir_check_clo_regs(
                                    Fpm,
                                    Dm,
                                    Tgt,
                                    case al_truthy(xav_amir_staged_cnt_pos_p(St, 6)) of
                                        true -> 2;
                                        false -> -1
                                    end,
                                    FnName,
                                    Idx
                                )
                            end
                        end;
                        false -> case al_truthy(xav_rt_variadic_name_p(Tgt)) of
                            true -> We_1 = xav_amir_staged_window_err(St, 7, 6, Tgt, FnName, Idx),
                            case (not (We_1 =:= "")) of
                                true -> We_1;
                                false -> case al_truthy(Clean) of
                                    true -> "";
                                    false -> xav_amir_check_sysv_n(
                                        2,
                                        Fpm,
                                        Dm,
                                        Tgt,
                                        case al_truthy(xav_amir_staged_cnt_pos_p(St, 7)) of
                                            true -> 6;
                                            false -> -1
                                        end,
                                        -1,
                                        -1,
                                        FnName,
                                        Idx
                                    )
                                end
                            end;
                            false -> case al_truthy(xav_trap_label_p(Tgt)) of
                                true -> "";
                                false -> case al_truthy(Clean) of
                                    true -> "";
                                    false -> case (Tgt =:= "rt_alloc_clo") of
                                        true -> xav_amir_check_sysv_n(4, Fpm, Dm, Tgt, -1, 7, -1, FnName, Idx);
                                        false -> case (Tgt =:= "rt_tail_guard") of
                                            true -> xav_amir_check_tg_regs(Fpm, Dm, Tgt, FnName, Idx);
                                            false -> case (Tgt =:= "rt_tail_guard_chk") of
                                                true -> E0 = xav_amir_check_arg_reg(0, Fpm, Dm, Tgt, -1, -1, -1, FnName, Idx),
                                                case (not (E0 =:= "")) of
                                                    true -> E0;
                                                    false -> xav_amir_check_arg_reg(11, Fpm, Dm, Tgt, -1, -1, -1, FnName, Idx)
                                                end;
                                                false -> case (Tgt =:= "rt_call_clo_vec") of
                                                    true -> xav_amir_check_clo_regs(Fpm, Dm, Tgt, -1, FnName, Idx);
                                                    false -> xav_amir_check_sysv_n(xav_amir_rt_arity(Tgt), Fpm, Dm, Tgt, -1, -1, -1, FnName, Idx)
                                                end
                                            end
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

%% Check return registers at `ret` (`op 21`) so a callee cannot launder TC, frame, code-label or dead call-clobbered
%% provenance back to its caller in `rax` (non-`$f64`) or in the multi-value registers published in state slot 13.
% -spec xav_amir_ret_prov_err(xai_amir_st(), string(), integer()) -> string().
xav_amir_ret_prov_err(St, FnName, Idx) ->
    Fpm = al_at(St, 10),
    Cd = al_at(St, 13),
    Dm = xav_cd_dead(Cd),
    case ((al_len(Fpm) =:= 0) andalso (Cd =:= 0)) of
        true -> "";
        false ->
            Mvraw = xav_cd_mv(Cd),
            Mvk = (Mvraw band 7),
            E0 = case al_truthy(xav_str_ends_with_p(FnName, "$f64")) of
                true -> "";
                false -> xav_amir_check_arg_reg(0, Fpm, Dm, "<return>", -1, -1, -1, FnName, Idx)
            end,
            case (not (E0 =:= "")) of
                true -> E0;
                false -> case (not ((Mvraw band 8) =:= 0)) of
                    true -> (FnName ++ "@" ++ al_str(Idx) ++ ": call-clobbered register returned via published MV return");
                    false -> case (Mvk < 2) of
                        true -> "";
                        false -> xav_amir_check_mask_regs(
                            xav_amir_mv_need_mask(Mvk),
                            0,
                            Fpm,
                            Dm,
                            "<mv-return>",
                            -1,
                            -1,
                            -1,
                            FnName,
                            Idx
                        )
                    end
                end
            end
    end.

%% GPR mask of the extra multi-value return registers a published count `k` makes the caller read: rdx for 2, rdx/rcx
%% for 3, rdx/rcx/r8 for 4 or more (the remaining values live in the GC-scanned mv-roots).
% -spec xav_amir_mv_need_mask(integer()) -> integer().
xav_amir_mv_need_mask(K) ->
    case (K >= 4) of
        true -> 262;
        false -> case (K =:= 3) of
            true -> 6;
            false -> case (K =:= 2) of
                true -> 4;
                false -> 0
            end
        end
    end.

%% Call-clobbered dead-register mask (state slot 13) after one non-call instruction: overwriting a register clears its
%% bit, a computation from a dead register propagates it, and a reload from a `'clob` frame spill sets it.
% local
% -spec xav_amir_clob_dead_mask(list(), any(), integer(), boolean(), integer(), boolean(), xai_rslots_map(), xai_fp_map(), integer(), integer()) -> integer().
xav_amir_clob_dead_mask(Ins, PrevIns, C0, Spill, Rsp, Framed, Rslots, Fpm, Rmask, Wmask) ->
    Op = al_car(Ins),
    Notw = ((Wmask bxor 65535) band 65535),
    case ((Op =:= 2) andalso (not al_truthy(Spill))) of
        true -> (C0 band Notw);
        false -> case (Op =:= 2) of
            true -> Be = case al_truthy(Framed) of
                true -> xav_fp_base_ea(xav_i2(Ins), Rsp, Framed, Fpm);
                false -> nil
            end,
            Roff = case is_number(Be) of
                true -> al_wrap((al_wrap((Be + xav_i3(Ins))) + 8));
                false -> 1
            end,
            ClobLd = (((Roff band 7) =:= 0) andalso (xav_rs_get(Rslots, Roff) =:= clob)),
            case al_truthy(ClobLd) of
                true -> ((C0 band Notw) bor xav_bitm(xav_i1(Ins)));
                false -> (C0 band Notw)
            end;
            false -> case (C0 =:= 0) of
                true -> 0;
                false -> case ((Op =:= 9) orelse (Op =:= 59) orelse (Wmask =:= 0)) of
                    true -> C0;
                    false -> case ((Op =:= 4) orelse
                        (Op =:= 15) orelse
                        (Op =:= 16) orelse
                        (Op =:= 70) orelse
                        (Op =:= 80) orelse
                        (Op =:= 93) orelse
                        al_truthy(xav_amir_setcc_zext_p(Ins, PrevIns)) orelse
                        (((Op =:= 24) orelse (Op =:= 27) orelse (Op =:= 163)) andalso (xav_i1(Ins) =:= xav_i2(Ins)))) of
                        true -> (C0 band Notw);
                        false -> case (Op =:= 1) of
                            true -> case ((C0 band xav_bitm(xav_i2(Ins))) =:= 0) of
                                true -> (C0 band Notw);
                                false -> ((C0 band Notw) bor xav_bitm(xav_i1(Ins)))
                            end;
                            false -> case (Op =:= 76) of
                                true -> case ((C0 band (xav_bitm(xav_i2(Ins)) bor xav_bitm(xav_i3(Ins)))) =:= 0) of
                                    true -> C0;
                                    false -> (C0 bor xav_bitm(xav_i2(Ins)))
                                end;
                                false -> case (not ((Rmask band C0) =:= 0)) of
                                    true -> ((C0 band Notw) bor Wmask);
                                    false -> (C0 band Notw)
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Multi-value publication word (state slot 13, `count | 8*bad`) after one non-call instruction: `(71 216 r)` and
%% `(150 216 imm)` set the count (from r's proven bound, else 4), `(71 224 r)` with r the caller's post-return rsp
%% publishes it (bad when a needed register is dead, xav-amir-mv-need-mask), a later dead write into a needed register
%% marks it bad, and `syscall` or `(150 224 0)` withdraws it.
% local
% -spec xav_amir_mv_pub_word(list(), integer(), integer(), integer(), boolean(), xai_fp_map(), xai_int_int_map(), integer(), integer()) -> integer().
xav_amir_mv_pub_word(Ins, Mv0, C1, Rsp, Framed, Fpm, Ubnds, Um, Wmask) ->
    Op = al_car(Ins),
    Mv0k = (Mv0 band 7),
    Mv0bad = (Mv0 band 8),
    PubP = ((Op =:= 71) andalso
        (xav_i1(Ins) =:= 224) andalso
        (xav_fp_base_ea(xav_i2(Ins), Rsp, Framed, Fpm) =:= 8)),
    ChkK = case al_truthy(PubP) of
        true ->
            case (Mv0k >= 2) of
                true -> Mv0k;
                false -> 4
            end;
        false -> Mv0k
    end,
    Need = xav_amir_mv_need_mask(ChkK),
    BadNow = case ((Need > 0) andalso
        ((al_truthy(PubP) andalso (not ((C1 band Need) =:= 0))) orelse
            ((Mv0k > 1) andalso (not ((C1 band (Wmask band Need)) =:= 0))))) of
        true -> 8;
        false -> 0
    end,
    case ((Op =:= 71) andalso (xav_i1(Ins) =:= 216)) of
        true -> R = xav_i2(Ins),
        Ub = case (al_truthy(fixnump(R)) andalso
            (R >= 0) andalso
            (R < 16) andalso
            (not ((Um band xav_bitm(R)) =:= 0))) of
            true -> maps:get(R, Ubnds, nil);
            false -> 0
        end,
        (case (Ub =< 0) of
    true -> 4;
    false -> case (al_wrap((Ub - 1)) > 4) of
        true -> 4;
        false -> al_wrap((Ub - 1))
    end
end bor Mv0bad);
        false -> case ((Op =:= 150) andalso (xav_i1(Ins) =:= 216)) of
            true -> Iv = xav_i2(Ins),
            (case (not al_truthy(fixnump(Iv))) of
    true -> 4;
    false -> case (Iv =< 1) of
        true -> 0;
        false -> case (Iv > 4) of
            true -> 4;
            false -> Iv
        end
    end
end bor Mv0bad);
            false -> case al_truthy(PubP) of
                true -> (ChkK bor (Mv0bad bor BadNow));
                false -> case ((Op =:= 53) orelse ((Op =:= 150) andalso (xav_i1(Ins) =:= 224) andalso (xav_i2(Ins) =:= 0))) of
                    true -> 0;
                    false -> (Mv0k bor (Mv0bad bor BadNow))
                end
            end
        end
    end.

%% True when `ins` spills a call-clobbered dead register (mask `c0`) into an aligned frame slot at or below rbp-16,
%% the store xav-amir-update-vkind tags `'clob` in rslots (and xav-amir-clob-dead-err allows).
% -spec xav_amir_clob_spill_p(list(), integer(), integer(), boolean(), xai_fp_map()) -> boolean().
xav_amir_clob_spill_p(Ins, C0, Rsp, Framed, Fpm) ->
    case (al_car(Ins) =:= 3) of
        true ->
            case al_truthy(Framed) of
                true ->
                    case (not (C0 =:= 0)) of
                        true ->
                            case (not ((C0 band xav_bitm(xav_i3(Ins))) =:= 0)) of
                                true ->
                                    begin
                                        Be = xav_fp_base_ea(xav_i1(Ins), Rsp, Framed, Fpm),
                                        case is_number(Be) of
                                            true ->
                                                begin
                                                    Roff = al_wrap((al_wrap((Be + xav_i2(Ins))) + 8)),
                                                    (((Roff band 7) =:= 0) andalso (Roff =< -16))
                                                end;
                                            false -> nil
                                        end
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Advance the packed slot-13 word `cd` (xav-amir-mk-st: dead GPR mask, multi-value publication word, sticky
%% `'clob`-spill bit) across one non-call instruction, returning `cd` itself when nothing changed (the common case).
% -spec xav_amir_clob_dead_step(list(), any(), integer(), boolean(), xai_rslots_map(), xai_fp_map(), integer(), xai_int_int_map(), integer(), integer(), integer()) -> integer().
xav_amir_clob_dead_step(Ins, PrevIns, Rsp, Framed, Rslots, Fpm, Cd, Ubnds, Um, Rmask, Wmask) ->
    Op = al_car(Ins),
    case ((Cd =:= 0) andalso (not ((Op =:= 71) orelse (Op =:= 150)))) of
        true -> Cd;
        false ->
            C0 = xav_cd_dead(Cd),
            Spill = (not ((Cd band 1048576) =:= 0)),
            C1 = case ((C0 =:= 0) andalso (not (al_truthy(Spill) andalso (Op =:= 2)))) of
                true -> 0;
                false -> xav_amir_clob_dead_mask(Ins, PrevIns, C0, Spill, Rsp, Framed, Rslots, Fpm, Rmask, Wmask)
            end,
            Mv0 = xav_cd_mv(Cd),
            Mv1 = case ((Mv0 =:= 0) andalso (not ((Op =:= 71) orelse (Op =:= 150)))) of
                true -> 0;
                false -> xav_amir_mv_pub_word(Ins, Mv0, C1, Rsp, Framed, Fpm, Ubnds, Um, Wmask)
            end,
            Sp1 = case (al_truthy(Spill) orelse
                ((not (C0 =:= 0)) andalso al_truthy(xav_amir_clob_spill_p(Ins, C0, Rsp, Framed, Fpm)))) of
                true -> 1048576;
                false -> 0
            end,
            case ((C1 =:= C0) andalso (Mv1 =:= Mv0) andalso (Sp1 =:= (Cd band 1048576))) of
                true -> Cd;
                false -> xav_cd_pack(C1, Mv1, Sp1)
            end
    end.

%% True when some 8-byte frame slot from `slot` (8-aligned) below the rbp-relative end `hi` is a `'clob` spill.
% local
% -spec xav_amir_clob_slots_p(xai_rslots_map(), integer(), integer()) -> boolean().
xav_amir_clob_slots_p(Rslots, Slot, Hi) ->
    case (Slot >= Hi) of
        true -> nil;
        false -> case (xav_rs_get(Rslots, Slot) =:= clob) of
            true -> true;
            false -> xav_amir_clob_slots_p(Rslots, al_wrap((Slot + 8)), Hi)
        end
    end.

%% True when some 8-byte frame slot overlapping the rbp-relative byte range `[roff, roff + w)` is a `'clob` spill.
% local
% -spec xav_amir_clob_range_p(xai_rslots_map(), integer(), integer()) -> boolean().
xav_amir_clob_range_p(Rslots, Roff, W) ->
    xav_amir_clob_slots_p(Rslots, (Roff band -8), al_wrap((Roff + W))).

%% While some frame slot may hold a `'clob` spill (state slot 13 bit 20), only an aligned qword `mov` may touch it: a
%% reload (`2`, which marks its destination dead) or a full overwrite (`3`, `142`). A partial, vector, atomic, SIB, `pop`
%% or `rep movs` access, or a load through a frame address of unknown offset, could rebuild the dead value unmarked.
% -spec xav_amir_clob_slot_err(list(), integer(), integer(), integer(), integer(), integer(), boolean(), xai_fp_map(), xai_rslots_map()) -> string().
xav_amir_clob_slot_err(Ins, Mkind, Base, Disp, Width, Rsp, Framed, Fpm, Rslots) ->
    Op = al_car(Ins),
    case (not al_truthy(Framed)) of
        true -> "";
        false -> case ((Mkind =:= 6) orelse (Mkind =:= 7)) of
            true -> case (al_null(xav_fp_base_ea(Base, Rsp, Framed, Fpm)) andalso
                al_null(xav_fp_base_ea(
                    case (Mkind =:= 6) of
                        true -> xav_i3(Ins);
                        false -> xav_i2(Ins)
                    end,
                    Rsp,
                    Framed,
                    Fpm
                ))) of
                true -> "";
                false -> "SIB access through a frame address while a call-clobbered spill is live"
            end;
            false -> case ((Op =:= 54) orelse (Op =:= 55)) of
                true -> case (al_null(xav_fp_base_ea(6, Rsp, Framed, Fpm)) andalso
                    al_null(xav_fp_base_ea(7, Rsp, Framed, Fpm))) of
                    true -> "";
                    false -> "rep movs over the frame while a call-clobbered spill is live"
                end;
                false -> case (Op =:= 19) of
                    true -> case al_truthy(xav_amir_clob_range_p(Rslots, al_wrap((Rsp + 8)), 8)) of
                        true -> "pop of a call-clobbered spill slot";
                        false -> ""
                    end;
                    false -> case ((Mkind >= 1) andalso (Mkind =< 5)) of
                        true -> Be = xav_fp_base_ea(Base, Rsp, Framed, Fpm),
                        case (Be =:= raw) of
                            true -> "frame access of unknown offset while a call-clobbered spill is live";
                            false -> case (not is_number(Be)) of
                                true -> "";
                                false -> Roff = al_wrap((al_wrap((Be + Disp)) + 8)),
                                case (not al_truthy(xav_amir_clob_range_p(Rslots, Roff, Width))) of
                                    true -> "";
                                    false -> case (((Op =:= 2) orelse (Op =:= 3) orelse (Op =:= 142)) andalso
                                        (Width =:= 8) andalso
                                        ((Roff band 7) =:= 0)) of
                                        true -> "";
                                        false -> "partial, vector or atomic access to a call-clobbered spill slot"
                                    end
                                end
                            end
                        end;
                        false -> ""
                    end
                end
            end
        end
    end.

%% Reject a dangerous use of a call-clobbered dead register (mask `c0`, state slot 13): a memory access through it, an escape
%% store (an aligned qword frame spill is allowed and tracked as `'clob`), an indirect branch, `rep movs` or `syscall`.
% -spec xav_amir_clob_dead_err(list(), integer(), integer(), integer(), boolean(), xai_fp_map(), integer()) -> string().
xav_amir_clob_dead_err(Ins, Mkind, Base, Rsp, Framed, Fpm, C0) ->
    case (C0 =:= 0) of
        true -> "";
        false ->
            Op = al_car(Ins),
            Esc = xav_amir_escape_src(Ins),
            FrameSpillP = case (Op =:= 3) of
                true ->
                    case al_truthy(Framed) of
                        true ->
                            begin
                                Be = xav_fp_base_ea(xav_i1(Ins), Rsp, Framed, Fpm),
                                case is_number(Be) of
                                    true ->
                                        begin
                                            Roff = al_wrap((al_wrap((Be + xav_i2(Ins))) + 8)),
                                            (((Roff band 7) =:= 0) andalso (Roff =< -16))
                                        end;
                                    false -> nil
                                end
                            end;
                        false -> nil
                    end;
                false -> nil
            end,
            case ((Mkind >= 1) andalso (Mkind =< 5) andalso (not ((C0 band xav_bitm(Base)) =:= 0))) of
                true -> ("memory access through call-clobbered register " ++ xav_reg_name(Base));
                false -> case ((Mkind =:= 6) andalso
                    ((not ((C0 band xav_bitm(xav_i2(Ins))) =:= 0)) orelse
                        (not ((C0 band xav_bitm(xav_i3(Ins))) =:= 0)))) of
                    true -> "SIB load through call-clobbered register";
                    false -> case ((Mkind =:= 7) andalso
                        ((not ((C0 band xav_bitm(xav_i1(Ins))) =:= 0)) orelse
                            (not ((C0 band xav_bitm(xav_i2(Ins))) =:= 0)))) of
                        true -> "SIB store through call-clobbered register";
                        false -> case ((Esc >= 0) andalso (not al_truthy(FrameSpillP)) andalso (not ((C0 band xav_bitm(Esc)) =:= 0))) of
                            true -> ("call-clobbered register " ++ xav_reg_name(Esc) ++ " escapes register file");
                            false -> case (((Op =:= 54) orelse (Op =:= 55)) andalso (not ((C0 band 194) =:= 0))) of
                                true -> "rep movs through call-clobbered rcx/rsi/rdi";
                                false -> case ((Op =:= 53) andalso (not ((C0 band 1989) =:= 0))) of
                                    true -> "call-clobbered register passed to syscall";
                                    false -> ""
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Check a rt_tail_guard transfer at `idx` of `imap`: every register its guarded tail callee may read on entry (the
%% callee's live-on-entry mask when the same-block `lea-rip r11` names a user function, rax/rdi/rsi for the rt_b_apply
%% and rt_b_funcall dispatchers, otherwise rax/r10 plus the closure arity proven by a `(2 r clo 12) (10 r K)` check, all
%% six SysV arguments when unproven) must not be a call-clobbered dead register (r11 itself is checked as an argument).
% -spec xav_amir_tg_clob_err(xai_amir_st(), xai_inst_vec(), list(), string(), integer()) -> string().
xav_amir_tg_clob_err(St, Imap, RtTbls, FnName, Idx) ->
    C0 = xav_cd_dead(al_at(St, 13)),
    case (C0 =:= 0) of
        true -> "";
        false ->
            TgLbl = xav_amir_tg_target(Imap, al_wrap((Idx - 1)), 12),
            M = case ((TgLbl =:= "rt_b_apply") orelse (TgLbl =:= "rt_b_funcall")) of
                true -> 193;
                false -> case (is_list(TgLbl) andalso (not al_truthy(string_eq_at(TgLbl, 0, "rt_")))) of
                    true -> (1 bor xav_amir_user_callee_mask(TgLbl, RtTbls));
                    false -> (1025 bor xav_amir_clo_arity_mask(Imap, al_wrap((Idx - 1)), 11))
                end
            end,
            Bad = (C0 band (M band 63487)),
            case (Bad =:= 0) of
                true -> "";
                false ->
                    (FnName ++ "@" ++ al_str(Idx) ++ ": call-clobbered register " ++ xav_reg_name(xav_first_bit_loop(Bad, 0)) ++ " forwarded through rt_tail_guard to " ++ case is_list(TgLbl) of
    true -> TgLbl;
    false -> "<dynamic>"
end)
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

