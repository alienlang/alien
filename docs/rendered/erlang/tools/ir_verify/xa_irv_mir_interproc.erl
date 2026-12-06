% [Alien pure view (erlang) | 31 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xav_amir_compute_interproc/1]).

%% SysV GPR argument mask for a fixed arity `n` (rdi, rsi, rdx, rcx, r8, r9 in order; 6 or more means all six).
% local
% -spec xav_amir_arity_mask(integer()) -> integer().
xav_amir_arity_mask(N) ->
    case N of
        0 -> 0;
        1 -> 128;
        2 -> 192;
        3 -> 196;
        4 -> 198;
        5 -> 454;
        _ -> 966
    end.

%% GPRs a direct `rt_*` call or jump reads as arguments (the registers xav-amir-call-prov-err checks), or 0 for a trap.
% local
% -spec xav_amir_rt_use_mask(string()) -> integer().
xav_amir_rt_use_mask(Tgt) ->
    case (Tgt =:= "rt_call_clo") of
        true -> 196;
        false -> case al_truthy(xav_rt_variadic_name_p(Tgt)) of
            true -> 192;
            false -> case (Tgt =:= "rt_unwind_return") of
                true -> 128;
                false -> case al_truthy(xav_trap_label_p(Tgt)) of
                    true -> 0;
                    false -> case (Tgt =:= "rt_tail_guard_chk") of
                        true -> 2049;
                        false -> case (Tgt =:= "rt_alloc_clo") of
                            true -> 198;
                            false -> xav_amir_arity_mask(xav_amir_rt_arity(Tgt))
                        end
                    end
                end
            end
        end
    end.

%% Locate the `lea-rip r11, lbl` target of a `rt_tail_guard` transfer within the preceding `rem` instructions of
%% the same straight-line code, or nil.
% local
% -spec xav_amir_tg_target(xai_inst_vec(), integer(), integer()) -> any().
xav_amir_tg_target(Imap, I, Rem) ->
    case ((I < 0) orelse (Rem < 0)) of
        true -> nil;
        false ->
            Ins = al_at(Imap, I),
            Op = al_car(Ins),
            case ((Op =:= 15) andalso (xav_i1(Ins) =:= 11) andalso is_list(xav_i2(Ins))) of
                true -> xav_i2(Ins);
                false -> case ((Op =:= 0) orelse (Op =:= 9) orelse (Op =:= 59)) of
                    true -> nil;
                    false -> case (not ((xav_gpr_write_superset(Ins) band 2048) =:= 0)) of
                        true -> nil;
                        false -> xav_amir_tg_target(Imap, al_wrap((I - 1)), al_wrap((Rem - 1)))
                    end
                end
            end
    end.

%% Proven SysV argument mask of the dynamic closure dispatch through `treg` at `i + 1`: scanning backward within
%% straight-line code, `treg` must be last written by the code-pointer load `(2 treg clo 4)`, and `clo` (followed back
%% through plain `mov` copies, never otherwise rewritten) must have passed the exact arity guard
%% `(2 r clo 12) (10 r K) (5|6 "ne" ...)` whose fallthrough reaches the dispatch, proving `K` (0..6) arguments.
%% Anything else (no guard, no branch, another register, a call or label on the way) fails closed to all six (966).
% local
% -spec xav_amir_clo_arity_mask(xai_inst_vec(), integer(), integer()) -> integer().
xav_amir_clo_arity_mask(Imap, I, Treg) ->
    xav_amir_clo_tgt_scan(Imap, I, 24, Treg).

%% Find the code-pointer load `(2 treg clo 4)` that last wrote `treg`, then look for `clo`'s arity guard.
% local
% -spec xav_amir_clo_tgt_scan(xai_inst_vec(), integer(), integer(), integer()) -> integer().
xav_amir_clo_tgt_scan(Imap, I, Rem, Treg) ->
    case ((I < 0) orelse (Rem < 0)) of
        true -> 966;
        false ->
            Ins = al_at(Imap, I),
            Op = al_car(Ins),
            case ((Op =:= 0) orelse (Op =:= 9) orelse (Op =:= 59)) of
                true -> 966;
                false -> case ((xav_gpr_write_superset(Ins) band xav_bitm(Treg)) =:= 0) of
                    true -> xav_amir_clo_tgt_scan(Imap, al_wrap((I - 1)), al_wrap((Rem - 1)), Treg);
                    false -> case ((Op =:= 2) andalso
                        (xav_i1(Ins) =:= Treg) andalso
                        (xav_i3(Ins) =:= 4) andalso
                        al_truthy(fixnump(xav_i2(Ins))) andalso
                        (not (xav_i2(Ins) =:= Treg))) of
                        true -> xav_amir_clo_chk_scan(Imap, al_wrap((I - 1)), al_wrap((Rem - 1)), xav_i2(Ins));
                        false -> 966
                    end
                end
            end
    end.

%% Look backward for the arity guard `(2 r clo 12) (10 r K) (5|6 "ne" ...)` of closure register `clo`, following plain
%% `mov clo, src` copies to `src`; any other write to `clo`, a call or a label fails closed (966).
% local
% -spec xav_amir_clo_chk_scan(xai_inst_vec(), integer(), integer(), integer()) -> integer().
xav_amir_clo_chk_scan(Imap, I, Rem, Clo) ->
    case ((I < 2) orelse (Rem < 0)) of
        true -> 966;
        false ->
            Ins = al_at(Imap, I),
            Op = al_car(Ins),
            case ((Op =:= 0) orelse (Op =:= 9) orelse (Op =:= 59)) of
                true -> 966;
                false -> case (((Op =:= 5) orelse (Op =:= 6)) andalso (xav_i1(Ins) =:= "ne")) of
                    true -> Cmp = al_at(Imap, al_wrap((I - 1))),
                    Ld = al_at(Imap, al_wrap((I - 2))),
                    case ((al_car(Cmp) =:= 10) andalso
                        (al_car(Ld) =:= 2) andalso
                        (xav_i1(Cmp) =:= xav_i1(Ld)) andalso
                        (xav_i2(Ld) =:= Clo) andalso
                        (xav_i3(Ld) =:= 12) andalso
                        (not (xav_i1(Ld) =:= Clo)) andalso
                        al_truthy(fixnump(xav_i2(Cmp))) andalso
                        (xav_i2(Cmp) >= 0) andalso
                        (xav_i2(Cmp) =< 6)) of
                        true -> xav_amir_arity_mask(xav_i2(Cmp));
                        false -> xav_amir_clo_chk_scan(Imap, al_wrap((I - 1)), al_wrap((Rem - 1)), Clo)
                    end;
                    false -> case ((xav_gpr_write_superset(Ins) band xav_bitm(Clo)) =:= 0) of
                        true -> xav_amir_clo_chk_scan(Imap, al_wrap((I - 1)), al_wrap((Rem - 1)), Clo);
                        false -> case ((Op =:= 1) andalso (xav_i1(Ins) =:= Clo) andalso al_truthy(fixnump(xav_i2(Ins)))) of
                            true -> xav_amir_clo_chk_scan(Imap, al_wrap((I - 1)), al_wrap((Rem - 1)), xav_i2(Ins));
                            false -> 966
                        end
                    end
                end
            end
    end.

%% True when block `[idx, end)` is a trap-only leaf: it touches no memory and no stack (no load, store, lea, push,
%% pop or string move) and ends in a non-returning trap transfer, so frame spills feeding only it are dead.
% local
% -spec xav_amir_trap_leaf_blk_p(xai_inst_vec(), integer(), integer(), boolean()) -> boolean().
xav_amir_trap_leaf_blk_p(Imap, Idx, End, SawTrap) ->
    case (Idx >= End) of
        true -> SawTrap;
        false ->
            Ins = al_at(Imap, Idx),
            Op = al_car(Ins),
            case (((Op =:= 9) orelse (Op =:= 7) orelse (Op =:= 8)) andalso
                al_truthy(xav_trap_label_p(xav_i1(Ins)))) of
                true -> xav_amir_trap_leaf_blk_p(Imap, al_wrap((Idx + 1)), End, true);
                false -> case ((Op =:= 9) orelse
                    (Op =:= 59) orelse
                    (Op =:= 60) orelse
                    (Op =:= 21) orelse
                    (Op =:= 5) orelse
                    (Op =:= 6) orelse
                    (Op =:= 7) orelse
                    (Op =:= 8) orelse
                    (Op =:= 14) orelse
                    (Op =:= 18) orelse
                    (Op =:= 19) orelse
                    (Op =:= 20) orelse
                    (Op =:= 53) orelse
                    (Op =:= 54) orelse
                    (Op =:= 55) orelse
                    (Op =:= 148)) of
                    true -> nil;
                    false -> case ((Op =:= 1) andalso ((xav_i2(Ins) =:= 4) orelse (xav_i2(Ins) =:= 5))) of
                        true -> nil;
                        false -> case al_truthy(begin
                            {values, Mk, _B, _D, _W} = xav_amir_mem_info(Ins),
                            (not (Mk =:= 0))
                        end) of
                            true -> nil;
                            false -> xav_amir_trap_leaf_blk_p(Imap, al_wrap((Idx + 1)), End, SawTrap)
                        end
                    end
                end
            end
    end.

%% Scan backward before a `ret` at `i + 1` within straight-line code for the explicit publication `(4 11 K)
%% (71 216 11)` or `(150 216 K)` plus a `(71 224 r)` marker with no intervening call, label, branch, syscall or
%% `(150 224 0)`: the proven count 2..4, or 1 when unproven. The count must come from the gs:[216] write closest to
%% the `ret`, so any other gs:[216] or gs:[224] immediate write, a second gs:[216] write, or an r11 rewrite between
%% `(4 11 K)` and `(71 216 11)` fails closed to 1.
% local
% -spec xav_amir_ret_mv_k_loop(xai_inst_vec(), integer(), integer(), boolean(), boolean(), integer()) -> integer().
xav_amir_ret_mv_k_loop(Imap, I, Rem, Has224, Saw216, K) ->
    case ((I < 0) orelse (Rem < 0) orelse (al_truthy(Has224) andalso (K >= 2))) of
        true ->
            case (al_truthy(Has224) andalso (K >= 2)) of
                true ->
                    case (K > 4) of
                        true -> 4;
                        false -> K
                    end;
                false -> 1
            end;
        false ->
            Ins = al_at(Imap, I),
            Op = al_car(Ins),
            GsOff = case ((Op =:= 71) orelse (Op =:= 150)) of
                true -> xav_i1(Ins);
                false -> -1
            end,
            case ((Op =:= 0) orelse
                (Op =:= 9) orelse
                (Op =:= 59) orelse
                (Op =:= 53) orelse
                (Op =:= 5) orelse
                (Op =:= 6) orelse
                (Op =:= 7) orelse
                (Op =:= 8) orelse
                (Op =:= 21) orelse
                (Op =:= 60)) of
                true -> 1;
                false -> case ((Op =:= 71) andalso (GsOff =:= 224)) of
                    true -> xav_amir_ret_mv_k_loop(Imap, al_wrap((I - 1)), al_wrap((Rem - 1)), true, Saw216, K);
                    false -> case (((Op =:= 150) andalso (GsOff =:= 224)) orelse
                        ((GsOff =:= 216) andalso (al_truthy(Saw216) orelse (K >= 2)))) of
                        true -> 1;
                        false -> case ((Op =:= 71) andalso (GsOff =:= 216)) of
                            true -> case (xav_i2(Ins) =:= 11) of
                                true -> xav_amir_ret_mv_k_loop(Imap, al_wrap((I - 1)), al_wrap((Rem - 1)), Has224, true, K);
                                false -> 1
                            end;
                            false -> case ((Op =:= 150) andalso (GsOff =:= 216)) of
                                true -> Iv = xav_i2(Ins),
                                case (al_truthy(fixnump(Iv)) andalso (Iv >= 2) andalso (Iv =< 8)) of
                                    true -> xav_amir_ret_mv_k_loop(Imap, al_wrap((I - 1)), al_wrap((Rem - 1)), Has224, nil, Iv);
                                    false -> 1
                                end;
                                false -> case (al_truthy(Saw216) andalso (Op =:= 4) andalso (xav_i1(Ins) =:= 11)) of
                                    true -> Iv_1 = xav_i2(Ins),
                                    case (al_truthy(fixnump(Iv_1)) andalso (Iv_1 >= 2) andalso (Iv_1 =< 8)) of
                                        true -> xav_amir_ret_mv_k_loop(Imap, al_wrap((I - 1)), al_wrap((Rem - 1)), Has224, nil, Iv_1);
                                        false -> 1
                                    end;
                                    false -> case (al_truthy(Saw216) andalso (not ((xav_gpr_write_superset(Ins) band 2048) =:= 0))) of
                                        true -> 1;
                                        false -> xav_amir_ret_mv_k_loop(Imap, al_wrap((I - 1)), al_wrap((Rem - 1)), Has224, Saw216, K)
                                    end
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Uses of a direct, conditional or indirect transfer `ins` at `idx` for xav-amir-blk-arg-sum:
%% `(values use-mask def-mask callee)`, `callee` a user target string whose live-on-entry mask also flows in, or nil.
% local
% -spec xav_amir_xfer_arg_use(xai_inst_vec(), list(), integer(), boolean()) -> {integer(), integer(), any()}.
xav_amir_xfer_arg_use(Imap, Ins, Idx, IsJtbl) ->
    Op = al_car(Ins),
    Tgt = case ((Op =:= 5) orelse (Op =:= 6)) of
        true -> xav_i2(Ins);
        false -> xav_i1(Ins)
    end,
    CallP = ((Op =:= 9) orelse (Op =:= 59)),
    case ((Op =:= 59) orelse (Op =:= 60)) of
        true -> {values, (xav_bitm(Tgt) bor case ((Op =:= 60) andalso al_truthy(IsJtbl)) of
    true -> 0;
    false -> (1024 bor xav_amir_clo_arity_mask(Imap, al_wrap((Idx - 1)), Tgt))
end), case al_truthy(CallP) of
    true -> 263;
    false -> 0
end, nil};
        false -> case (Tgt =:= "rt_tail_guard") of
            true -> Rtgt = xav_amir_tg_target(Imap, al_wrap((Idx - 1)), 12),
            case ((Rtgt =:= "rt_b_apply") orelse (Rtgt =:= "rt_b_funcall")) of
                true -> {values, 2241, 0, nil};
                false -> case (is_list(Rtgt) andalso (not al_truthy(string_eq_at(Rtgt, 0, "rt_")))) of
                    true -> {values, 2049, 0, Rtgt};
                    false -> {values, (3073 bor xav_amir_clo_arity_mask(Imap, al_wrap((Idx - 1)), 11)), 0, nil}
                end
            end;
            false -> case (is_list(Tgt) andalso al_truthy(string_eq_at(Tgt, 0, "rt_"))) of
                true -> {values, xav_amir_rt_use_mask(Tgt), case (not al_truthy(CallP)) of
    true -> 0;
    false -> case ((Tgt =:= "rt_b_funcall") orelse (Tgt =:= "rt_b_apply") orelse (Tgt =:= "rt_call_clo")) of
        true -> 263;
        false -> 1
    end
end, nil};
                false -> case is_list(Tgt) of
                    true -> {values, 0, case al_truthy(CallP) of
    true -> 263;
    false -> 0
end, Tgt};
                    false -> {values, 966, case al_truthy(CallP) of
    true -> 263;
    false -> 0
end, nil}
                end
            end
        end
    end.

%% Summarize block `[idx, end)` for conservative live-on-entry GPR reads (mask 53199: every GPR but rsp/rbp/r12/r13):
%% `(values use-mask def-mask user-callees)` where each user callee is `(tgt . avail)`, `avail` the registers the
%% block has not yet defined at the transfer. Only full writes define a register (cmov, setcc, partial and implicit
%% writes never do); a frame spill feeding a trap-only leaf successor (`trap-succ`) is no use. A multi-value count store
%% `(71 216 r)` or `(150 216 K)` uses the rdx/rcx/r8 registers its count returns (all three when the count is not an
%% adjacent constant), since a caller reads them as values after the call.
% local
% -spec xav_amir_blk_arg_sum(xai_inst_vec(), integer(), integer(), xai_str_int_map(), boolean(), boolean(), integer(), integer(), list()) -> any().
xav_amir_blk_arg_sum(Imap, Idx, End, L2b, IsJtbl, TrapSucc, Used, Defd, Callees) ->
    case (Idx >= End) of
        true -> {values, Used, Defd, Callees};
        false ->
            Ins = al_at(Imap, Idx),
            Op = al_car(Ins),
            Avail = (53199 band (Defd bxor 65535)),
            case Op of
                AlCase_1 when AlCase_1 =:= 5; AlCase_1 =:= 6; AlCase_1 =:= 7; AlCase_1 =:= 8 -> case maps:is_key(xav_lbl_key(
                    case ((Op =:= 5) orelse (Op =:= 6)) of
                        true -> xav_i2(Ins);
                        false -> xav_i1(Ins)
                    end
                ), L2b) of
                    true -> xav_amir_blk_arg_sum(Imap, al_wrap((Idx + 1)), End, L2b, IsJtbl, TrapSucc, Used, Defd, Callees);
                    false -> xav_amir_blk_arg_xfer(Imap, Ins, Idx, End, L2b, IsJtbl, TrapSucc, Used, Defd, Callees, Avail)
                end;
                AlCase_2 when AlCase_2 =:= 9; AlCase_2 =:= 59; AlCase_2 =:= 60 -> xav_amir_blk_arg_xfer(Imap, Ins, Idx, End, L2b, IsJtbl, TrapSucc, Used, Defd, Callees, Avail);
                21 -> xav_amir_blk_arg_sum(
                    Imap,
                    al_wrap((Idx + 1)),
                    End,
                    L2b,
                    IsJtbl,
                    TrapSucc,
                    (Used bor (1 band Avail)),
                    Defd,
                    Callees
                );
                18 -> case ((al_wrap((Idx + 20)) =:= End) andalso al_truthy(xav_amir_catch_arena_unwind_p(Imap, Idx, End))) of
                    true -> {values, (Used bor (512 band Avail)), Defd, Callees};
                    false -> xav_amir_blk_arg_plain(Imap, Ins, Op, Idx, End, L2b, IsJtbl, TrapSucc, Used, Defd, Callees, Avail)
                end;
                4 -> case ((al_wrap((Idx + 11)) =:= End) andalso al_truthy(xav_amir_catch_ret_tail_p(Imap, Idx, End))) of
                    true ->
                        K = xav_i2(Ins),
                        Rm = case (K >= 4) of
                            true -> 902;
                            false -> case (K =:= 3) of
                                true -> 646;
                                false -> 644
                            end
                        end,
                        {values, (Used bor (Rm band Avail)), Defd, Callees};
                    false -> xav_amir_blk_arg_plain(Imap, Ins, Op, Idx, End, L2b, IsJtbl, TrapSucc, Used, Defd, Callees, Avail)
                end;
                71 -> case (xav_i1(Ins) =:= 216) of
                    true ->
                        R = xav_i2(Ins),
                        Prv = case (Idx > 0) of
                            true -> al_at(Imap, al_wrap((Idx - 1)));
                            false -> nil
                        end,
                        K_1 = case ((is_list(Prv) andalso Prv =/= []) andalso
                            (al_car(Prv) =:= 4) andalso
                            (xav_i1(Prv) =:= R) andalso
                            al_truthy(fixnump(xav_i2(Prv)))) of
                            true -> xav_i2(Prv);
                            false -> 4
                        end,
                        Rm_1 = (xav_bitm(R) bor xav_amir_mv_need_mask(K_1)),
                        xav_amir_blk_arg_sum(
                            Imap,
                            al_wrap((Idx + 1)),
                            End,
                            L2b,
                            IsJtbl,
                            TrapSucc,
                            (Used bor (Rm_1 band Avail)),
                            Defd,
                            Callees
                        );
                    false -> xav_amir_blk_arg_plain(Imap, Ins, Op, Idx, End, L2b, IsJtbl, TrapSucc, Used, Defd, Callees, Avail)
                end;
                150 -> case (xav_i1(Ins) =:= 216) of
                    true ->
                        Iv = xav_i2(Ins),
                        Rm_2 = xav_amir_mv_need_mask(
                            case al_truthy(fixnump(Iv)) of
                                true -> Iv;
                                false -> 4
                            end
                        ),
                        xav_amir_blk_arg_sum(
                            Imap,
                            al_wrap((Idx + 1)),
                            End,
                            L2b,
                            IsJtbl,
                            TrapSucc,
                            (Used bor (Rm_2 band Avail)),
                            Defd,
                            Callees
                        );
                    false -> xav_amir_blk_arg_plain(Imap, Ins, Op, Idx, End, L2b, IsJtbl, TrapSucc, Used, Defd, Callees, Avail)
                end;
                140 -> case ((al_wrap((Idx + 1)) < End) andalso
                    al_truthy(xav_amir_setcc_zext_p(al_at(Imap, al_wrap((Idx + 1))), Ins))) of
                    true ->
                        xav_amir_blk_arg_sum(
                            Imap,
                            al_wrap((Idx + 2)),
                            End,
                            L2b,
                            IsJtbl,
                            TrapSucc,
                            Used,
                            (Defd bor (xav_bitm(xav_i2(Ins)) band 53199)),
                            Callees
                        );
                    false -> xav_amir_blk_arg_plain(Imap, Ins, Op, Idx, End, L2b, IsJtbl, TrapSucc, Used, Defd, Callees, Avail)
                end;
                3 -> case (al_truthy(TrapSucc) andalso (xav_i1(Ins) =:= 5)) of
                    true -> xav_amir_blk_arg_sum(Imap, al_wrap((Idx + 1)), End, L2b, IsJtbl, TrapSucc, Used, Defd, Callees);
                    false -> xav_amir_blk_arg_plain(Imap, Ins, Op, Idx, End, L2b, IsJtbl, TrapSucc, Used, Defd, Callees, Avail)
                end;
                _ -> xav_amir_blk_arg_plain(Imap, Ins, Op, Idx, End, L2b, IsJtbl, TrapSucc, Used, Defd, Callees, Avail)
            end
    end.

%% xav-amir-blk-arg-sum step for a non-local transfer (xav-amir-xfer-arg-use): its argument uses, return-register
%% definitions and user callee edge.
% local
% -spec xav_amir_blk_arg_xfer(xai_inst_vec(), list(), integer(), integer(), xai_str_int_map(), boolean(), boolean(), integer(), integer(), list(), integer()) -> any().
xav_amir_blk_arg_xfer(Imap, Ins, Idx, End, L2b, IsJtbl, TrapSucc, Used, Defd, Callees, Avail) ->
    {values, Rm, Dm, Callee} = xav_amir_xfer_arg_use(Imap, Ins, Idx, IsJtbl),
    xav_amir_blk_arg_sum(
        Imap,
        al_wrap((Idx + 1)),
        End,
        L2b,
        IsJtbl,
        TrapSucc,
        (Used bor (Rm band Avail)),
        (Defd bor (Dm band 53199)),
        case (Callee =:= nil orelse Callee =:= []) of
            true -> Callees;
            false -> al_cons(al_cons(Callee, Avail), Callees)
        end
    ).

%% xav-amir-blk-arg-sum step for any other instruction: its GPR reads are uses, and only a full write (never cmov,
%% setcc, bsf/bsr or syscall) defines its destination.
% local
% -spec xav_amir_blk_arg_plain(xai_inst_vec(), list(), integer(), integer(), integer(), xai_str_int_map(), boolean(), boolean(), integer(), integer(), list(), integer()) -> any().
xav_amir_blk_arg_plain(Imap, Ins, Op, Idx, End, L2b, IsJtbl, TrapSucc, Used, Defd, Callees, Avail) ->
    {values, Rm, Wm, _Xr, _Xw} = xav_amir_rw_masks(Ins),
    FullW = (not ((Op =:= 76) orelse (Op =:= 140) orelse (Op =:= 78) orelse (Op =:= 139) orelse (Op =:= 53))),
    xav_amir_blk_arg_sum(
        Imap,
        al_wrap((Idx + 1)),
        End,
        L2b,
        IsJtbl,
        TrapSucc,
        (Used bor (Rm band Avail)),
        case al_truthy(FullW) of
            true -> (Defd bor (Wm band 53199));
            false -> Defd
        end,
        Callees
    ).

%% Summarize every block `b` in `[b, nb)` of one MIR function into `(vec use-mask def-mask succs callees)`; a block
%% whose successors cannot be resolved reads every GPR (53199): unreachable it adds nothing, reachable the verifier
%% rejects its function anyway. Returns (values t acc acyclic), `acyclic` when every successor follows its block
%% (one backward pass then reaches the liveness fixed point).
% local
% -spec xav_amir_fn_arg_blks(integer(), integer(), xai_blk_vec(), xai_inst_vec(), list(), xai_str_int_map(), string(), boolean(), xai_jtbl_map(), #{integer() => any()}, boolean()) -> any().
xav_amir_fn_arg_blks(B, Nb, Bmap, Imap, Llist, L2b, FnName, HasJtbl, JtblMap, Acc, Acyc) ->
    case (B >= Nb) of
        true -> {values, true, Acc, Acyc};
        false ->
            {values, Succs, IsJtbl, Err, _Dt} = xav_amir_block_succs(B, Nb, Bmap, Imap, Llist, L2b, FnName, HasJtbl, JtblMap),
            case (not (Err =:= nil orelse Err =:= [])) of
                true ->
                    xav_amir_fn_arg_blks(
                        al_wrap((B + 1)),
                        Nb,
                        Bmap,
                        Imap,
                        Llist,
                        L2b,
                        FnName,
                        HasJtbl,
                        JtblMap,
                        al_put(Acc, B, al_vec([53199, 0, nil, nil])),
                        Acyc
                    );
                false ->
                    Br = al_at(Bmap, B),
                    TrapSucc = case (is_list(Succs) andalso Succs =/= []) of
                        true ->
                            case al_null(al_cdr(Succs)) of
                                true ->
                                    begin
                                        Sbr = al_at(Bmap, al_car(Succs)),
                                        xav_amir_trap_leaf_blk_p(Imap, al_car(Sbr), al_cdr(Sbr), nil)
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end,
                    {values, U, D, Cs} = xav_amir_blk_arg_sum(Imap, al_car(Br), al_cdr(Br), L2b, IsJtbl, TrapSucc, 0, 0, nil),
                    xav_amir_fn_arg_blks(
                        al_wrap((B + 1)),
                        Nb,
                        Bmap,
                        Imap,
                        Llist,
                        L2b,
                        FnName,
                        HasJtbl,
                        JtblMap,
                        al_put(Acc, B, al_vec([U, D, Succs, Cs])),
                        case al_truthy(Acyc) of true -> xav_amir_succs_after_p(Succs, B); false -> nil end
                    )
            end
    end.

%% True when every successor block id in `succs` is greater than `b` (no back edge or self loop).
% local
% -spec xav_amir_succs_after_p(xai_int_list(), integer()) -> boolean().
xav_amir_succs_after_p(Succs, B) ->
    case (Succs =:= nil orelse Succs =:= []) of
        true -> true;
        false -> case (al_car(Succs) =< B) of
            true -> nil;
            false -> xav_amir_succs_after_p(al_cdr(Succs), B)
        end
    end.

%% Live-on-entry mask of block 0 under the current callee masks: one backward pass for an acyclic CFG, else the
%% iterated fixed point (xav-amir-fn-liveness-fix).
% local
% -spec xav_amir_fn_live_in(integer(), #{integer() => any()}, xai_str_int_map(), boolean()) -> integer().
xav_amir_fn_live_in(Nb, Bsum, Masks, Acyc) ->
    case al_truthy(Acyc) of
        true ->
            {values, Lin2, _Chg} = xav_amir_fn_liveness_pass(al_wrap((Nb - 1)), Bsum, Masks, #{}, nil),
            al_map_get_or(Lin2, 0, 0);
        false -> xav_amir_fn_liveness_fix(Nb, Bsum, Masks, #{}, al_wrap((24 + Nb)))
    end.

%% Union the live-in masks `lin` of successor blocks `succs`.
% local
% -spec xav_amir_succ_live_or(xai_int_list(), xai_int_int_map(), integer()) -> integer().
xav_amir_succ_live_or(Succs, Lin, Acc) ->
    case (Succs =:= nil orelse Succs =:= []) of
        true -> Acc;
        false -> xav_amir_succ_live_or(al_cdr(Succs), Lin, (Acc bor al_map_get_or(Lin, al_car(Succs), 0)))
    end.

%% Fold the current callee masks `masks` over one block's `(tgt . avail)` callee list.
% local
% -spec xav_amir_arg_edges_or(list(), xai_str_int_map(), integer()) -> integer().
xav_amir_arg_edges_or(Cs, Masks, Acc) ->
    case (Cs =:= nil orelse Cs =:= []) of
        true -> Acc;
        false ->
            C = al_car(Cs),
            xav_amir_arg_edges_or(
                al_cdr(Cs),
                Masks,
                (Acc bor (al_map_get_or(Masks, al_car(C), 53199) band al_cdr(C)))
            )
    end.

%% One backward liveness pass over blocks `b` down to 0: (values lin changed).
% local
% -spec xav_amir_fn_liveness_pass(integer(), #{integer() => any()}, xai_str_int_map(), xai_int_int_map(), boolean()) -> any().
xav_amir_fn_liveness_pass(B, Bsum, Masks, Lin, Chg) ->
    case (B < 0) of
        true -> {values, Lin, Chg};
        false ->
            V = maps:get(B, Bsum, nil),
            Cs = al_at(V, 3),
            U = case (Cs =:= nil orelse Cs =:= []) of
                true -> al_at(V, 0);
                false -> xav_amir_arg_edges_or(Cs, Masks, al_at(V, 0))
            end,
            Nv = (U bor (xav_amir_succ_live_or(al_at(V, 2), Lin, 0) band (53199 band (al_at(V, 1) bxor 65535)))),
            Ov = al_map_get_or(Lin, B, 0),
            case (Nv =:= Ov) of
                true -> xav_amir_fn_liveness_pass(al_wrap((B - 1)), Bsum, Masks, Lin, Chg);
                false -> xav_amir_fn_liveness_pass(al_wrap((B - 1)), Bsum, Masks, al_put(Lin, B, Nv), true)
            end
    end.

%% Iterate intra-procedural liveness to its fixed point and return block 0's live-in mask (53199 if not converged).
% local
% -spec xav_amir_fn_liveness_fix(integer(), #{integer() => any()}, xai_str_int_map(), xai_int_int_map(), integer()) -> integer().
xav_amir_fn_liveness_fix(Nb, Bsum, Masks, Lin, Steps) ->
    case (Steps =< 0) of
        true -> 53199;
        false ->
            {values, Lin2, Chg} = xav_amir_fn_liveness_pass(al_wrap((Nb - 1)), Bsum, Masks, Lin, nil),
            case al_truthy(Chg) of
                true -> xav_amir_fn_liveness_fix(Nb, Bsum, Masks, Lin2, al_wrap((Steps - 1)));
                false -> al_map_get_or(Lin2, 0, 0)
            end
    end.

%% True when some block in `[b, nb)` has a user callee.
% local
% -spec xav_amir_fn_has_callees_p(integer(), integer(), #{integer() => any()}) -> boolean().
xav_amir_fn_has_callees_p(B, Nb, Bsum) ->
    case (B >= Nb) of
        true -> nil;
        false -> case (not al_null(al_at(maps:get(B, Bsum, nil), 3))) of
            true -> true;
            false -> xav_amir_fn_has_callees_p(al_wrap((B + 1)), Nb, Bsum)
        end
    end.

%% Minimum straight-line MV count over every `ret` of a function and its non-local tail callees: (values k callees);
%% an indirect tail jump that is no verified jump-table dispatch, or a tail transfer into the runtime, proves only 1.
% local
% -spec xav_amir_fn_mv_scan(xai_inst_vec(), integer(), integer(), xai_str_int_map(), integer(), list()) -> any().
xav_amir_fn_mv_scan(Imap, I, N, L2b, Mink, Tcallees) ->
    case ((I >= N) orelse (Mink =< 1)) of
        true -> {values, Mink, Tcallees};
        false ->
            Ins = al_at(Imap, I),
            Op = al_car(Ins),
            case (Op =:= 21) of
                true -> K = xav_amir_ret_mv_k_loop(Imap, al_wrap((I - 1)), 16, nil, nil, 0),
                xav_amir_fn_mv_scan(
                    Imap,
                    al_wrap((I + 1)),
                    N,
                    L2b,
                    case (K < Mink) of
                        true -> K;
                        false -> Mink
                    end,
                    Tcallees
                );
                false -> case ((Op =:= 7) orelse (Op =:= 8) orelse (Op =:= 5) orelse (Op =:= 6)) of
                    true -> Tgt = case ((Op =:= 5) orelse (Op =:= 6)) of
                        true -> xav_i2(Ins);
                        false -> xav_i1(Ins)
                    end,
                    case (maps:is_key(xav_lbl_key(Tgt), L2b) orelse al_truthy(xav_trap_label_p(Tgt))) of
                        true -> xav_amir_fn_mv_scan(Imap, al_wrap((I + 1)), N, L2b, Mink, Tcallees);
                        false -> case (is_list(Tgt) andalso (not al_truthy(string_eq_at(Tgt, 0, "rt_")))) of
                            true -> xav_amir_fn_mv_scan(Imap, al_wrap((I + 1)), N, L2b, Mink, al_cons(Tgt, Tcallees));
                            false -> {values, 1, nil}
                        end
                    end;
                    false -> case (Op =:= 60) of
                        true -> {values, _Jl, Tlbl} = xav_amir_jtbl_load_site(Imap, 0, al_wrap((I - 1)), xav_i1(Ins), 3),
                        case (Tlbl =:= nil orelse Tlbl =:= []) of
                            true -> {values, 1, nil};
                            false -> xav_amir_fn_mv_scan(Imap, al_wrap((I + 1)), N, L2b, Mink, Tcallees)
                        end;
                        false -> xav_amir_fn_mv_scan(Imap, al_wrap((I + 1)), N, L2b, Mink, Tcallees)
                    end
                end
            end
    end.

%% Per-function pre-pass: index one well-formed MIR function entry (kept in `icache` for xav-amir-verify-fn) and fold
%% its argument-liveness block summaries, local live-in mask and MV-count scan into `(masks cfgs mvmap edges)`.
% local
% -spec xav_amir_interproc_fn(any(), xai_str_int_map(), list(), xai_str_int_map(), list(), map()) -> any().
xav_amir_interproc_fn(Fe, Masks, Cfgs, Mvmap, Edges, Icache) ->
    FnName = al_str(al_nth(0, Fe)),
    IdxRes = xav_index_fn(al_nth(4, Fe)),
    N = al_nth(0, IdxRes),
    Imap = al_nth(1, IdxRes),
    Bmap = al_nth(2, IdxRes),
    Nb = al_nth(3, IdxRes),
    L2b = al_nth(4, IdxRes),
    Llist = al_nth(5, IdxRes),
    HasJtbl = (xav_list_len(Fe) =:= 6),
    Jmap = case al_truthy(HasJtbl) of
        true ->
            {values, Jok, _Je, Jm, _Cl} = xav_amir_build_jtbl_map(al_nth(5, Fe), L2b, FnName, #{}, #{}),
            case al_truthy(Jok) of
                true -> Jm;
                false -> #{}
            end;
        false -> #{}
    end,
    {values, OkS, Bsum, Acyc} = xav_amir_fn_arg_blks(0, Nb, Bmap, Imap, Llist, L2b, FnName, HasJtbl, Jmap, #{}, true),
    {values, Mk, Tcs} = xav_amir_fn_mv_scan(Imap, 0, N, L2b, 5, nil),
    M0 = case al_truthy(OkS) of
        true -> xav_amir_fn_live_in(Nb, Bsum, Masks, Acyc);
        false -> 53199
    end,
    InitK = case (Mk =< 1) of
        true -> 1;
        false -> case (Mk > 4) of
            true -> case (Tcs =:= nil orelse Tcs =:= []) of
                true -> 1;
                false -> 4
            end;
            false -> Mk
        end
    end,
    {values, al_put(Masks, FnName, M0), case (al_truthy(OkS) andalso al_truthy(xav_amir_fn_has_callees_p(0, Nb, Bsum))) of
    true -> al_cons([FnName, Nb, Bsum, Acyc], Cfgs);
    false -> Cfgs
end, case (InitK > 1) of
    true -> al_put(Mvmap, FnName, InitK);
    false -> Mvmap
end, case ((InitK > 1) andalso (not (Tcs =:= nil orelse Tcs =:= []))) of
    true -> al_cons(al_cons(FnName, Tcs), Edges);
    false -> Edges
end, al_put(Icache, FnName, IdxRes)}.

%% Run xav-amir-interproc-fn over every function entry: (values masks cfgs mvmap edges icache).
% local
% -spec xav_amir_interproc_init(list(), xai_str_int_map(), list(), xai_str_int_map(), list(), map()) -> any().
xav_amir_interproc_init(Fents, Masks, Cfgs, Mvmap, Edges, Icache) ->
    case (Fents =:= nil orelse Fents =:= []) of
        true -> {values, Masks, Cfgs, Mvmap, Edges, Icache};
        false ->
            {values, M1, C1, V1, E1, I1} = xav_amir_interproc_fn(al_car(Fents), Masks, Cfgs, Mvmap, Edges, Icache),
            xav_amir_interproc_init(al_cdr(Fents), M1, C1, V1, E1, I1)
    end.

%% One inter-procedural least-fixed-point pass of the argument masks over the summaries `cfgs`: (values masks chg).
% local
% -spec xav_amir_arg_masks_pass(list(), xai_str_int_map(), boolean()) -> any().
xav_amir_arg_masks_pass(Cfgs, Masks, Chg) ->
    case (Cfgs =:= nil orelse Cfgs =:= []) of
        true -> {values, Masks, Chg};
        false ->
            E = al_car(Cfgs),
            Fn = al_nth(0, E),
            Ov = al_map_get_or(Masks, Fn, 0),
            Nv = (Ov bor xav_amir_fn_live_in(al_nth(1, E), al_nth(2, E), Masks, al_nth(3, E))),
            case (Nv =:= Ov) of
                true -> xav_amir_arg_masks_pass(al_cdr(Cfgs), Masks, Chg);
                false -> xav_amir_arg_masks_pass(al_cdr(Cfgs), al_put(Masks, Fn, Nv), true)
            end
    end.

%% Set every function of `cfgs` to the all-GPR mask 53199 (fail closed when the fixed point is not reached).
% local
% -spec xav_amir_arg_masks_top(list(), xai_str_int_map()) -> xai_str_int_map().
xav_amir_arg_masks_top(Cfgs, Masks) ->
    case (Cfgs =:= nil orelse Cfgs =:= []) of
        true -> Masks;
        false -> xav_amir_arg_masks_top(al_cdr(Cfgs), al_put(Masks, al_nth(0, al_car(Cfgs)), 53199))
    end.

%% Iterate the argument masks to their least fixed point; each pass grows some mask by a bit, so 16 bits per function
%% plus one bound it, and an unconverged result fails closed to 53199 for every function with callees.
% local
% -spec xav_amir_arg_masks_fix(list(), xai_str_int_map(), integer()) -> xai_str_int_map().
xav_amir_arg_masks_fix(Cfgs, Masks, Steps) ->
    case (Steps =< 0) of
        true -> xav_amir_arg_masks_top(Cfgs, Masks);
        false ->
            {values, M2, Chg} = xav_amir_arg_masks_pass(Cfgs, Masks, nil),
            case al_truthy(Chg) of
                true -> xav_amir_arg_masks_fix(Cfgs, M2, al_wrap((Steps - 1)));
                false -> M2
            end
    end.

%% Minimum MV count over the tail callees `tcs` (an unknown callee counts as 1).
% local
% -spec xav_amir_mv_min_tcs(list(), xai_str_int_map(), integer()) -> integer().
xav_amir_mv_min_tcs(Tcs, Mvmap, Acc) ->
    case ((Tcs =:= nil orelse Tcs =:= []) orelse (Acc =< 1)) of
        true -> Acc;
        false ->
            Ck = al_map_get_or(Mvmap, al_car(Tcs), 1),
            xav_amir_mv_min_tcs(
                al_cdr(Tcs),
                Mvmap,
                case (Ck < Acc) of
                    true -> Ck;
                    false -> Acc
                end
            )
    end.

%% One greatest-fixed-point pruning pass of `fn-mv-min` over the tail-call edges: (values mvmap chg).
% local
% -spec xav_amir_mv_min_pass(list(), xai_str_int_map(), boolean()) -> any().
xav_amir_mv_min_pass(Edges, Mvmap, Chg) ->
    case (Edges =:= nil orelse Edges =:= []) of
        true -> {values, Mvmap, Chg};
        false ->
            E = al_car(Edges),
            Fn = al_car(E),
            Ov = al_map_get_or(Mvmap, Fn, 1),
            Nv = xav_amir_mv_min_tcs(al_cdr(E), Mvmap, Ov),
            case (Nv =:= Ov) of
                true -> xav_amir_mv_min_pass(al_cdr(Edges), Mvmap, Chg);
                false ->
                    xav_amir_mv_min_pass(
                        al_cdr(Edges),
                        case (Nv =< 1) of
                            true -> maps:remove(Fn, Mvmap);
                            false -> al_put(Mvmap, Fn, Nv)
                        end,
                        true
                    )
            end
    end.

%% Iterate `fn-mv-min` pruning to convergence; an unconverged result fails closed to the empty map (every count 1).
% local
% -spec xav_amir_mv_min_fix(list(), xai_str_int_map(), integer()) -> xai_str_int_map().
xav_amir_mv_min_fix(Edges, Mvmap, Steps) ->
    case (Steps =< 0) of
        true -> #{};
        false ->
            {values, M2, Chg} = xav_amir_mv_min_pass(Edges, Mvmap, nil),
            case al_truthy(Chg) of
                true -> xav_amir_mv_min_fix(Edges, M2, al_wrap((Steps - 1)));
                false -> M2
            end
    end.

%% Seed every function of the dump with mask 0 (the least-fixed-point bottom); callees outside the dump default to 53199.
% local
% -spec xav_amir_arg_masks_seed(list(), xai_str_int_map()) -> xai_str_int_map().
xav_amir_arg_masks_seed(Fents, Masks) ->
    case (Fents =:= nil orelse Fents =:= []) of
        true -> Masks;
        false -> xav_amir_arg_masks_seed(al_cdr(Fents), al_put(Masks, al_str(al_nth(0, al_car(Fents))), 0))
    end.

%% Compute the inter-procedural summaries of a well-formed dump: (values fn-amasks fn-mv-min icache), `icache` each
%% function's xav-index-fn result, reused by xav-amir-verify-fn instead of indexing the function twice.
% -spec xav_amir_compute_interproc(list()) -> {xai_str_int_map(), xai_str_int_map(), map()}.
xav_amir_compute_interproc(Fents) ->
    {values, Masks, Cfgs, Mvmap, Edges, Icache} = xav_amir_interproc_init(Fents, xav_amir_arg_masks_seed(Fents, #{}), nil, #{}, nil, #{}),
    Nf = xav_list_len(Fents),
    {values, case (Cfgs =:= nil orelse Cfgs =:= []) of
    true -> Masks;
    false -> xav_amir_arg_masks_fix(Cfgs, Masks, al_wrap((2 + al_wrap((16 * Nf)))))
end, case (Edges =:= nil orelse Edges =:= []) of
    true -> Mvmap;
    false -> xav_amir_mv_min_fix(Edges, Mvmap, al_wrap((2 + al_wrap((3 * Nf)))))
end, Icache}.

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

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

al_put(M, K, V) when is_map(M) -> maps:put(K, V, M);
al_put({al_vec, L}, I, V) ->
    Len = length(L),
    K = case I < 0 of true -> Len + I; false -> I end,
    {Prefix, [_ | Suffix]} = lists:split(K, L),
    {al_vec, Prefix ++ [V | Suffix]}.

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

