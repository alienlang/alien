% [Alien pure view (erlang) | 84 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xav_amir_top_entry_lbl_p/1, xav_env_ext_entry_p/1, xav_env_ext_call_p/1, xav_a64_fn_lbl_ok_p/2, xav_env_ungrounded/2, xav_sclo_lbl_p/1, xav_sclo_code_lbls/1, xav_sclo_err/5, xav_sclo_roots/7, xav_amir_compute_interproc/3, xav_a64_env_cfgs/2, xav_a64_env_roots/3, xav_a64_env_fix_rounds/4]).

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
%% `(2 r clo 12) (10 r K) (5|6 "ne" ...)` whose fallthrough reaches the dispatch, proving `K` (0..6) arguments. The
%% guard may also test a register copied to or from `clo` before it (xav-amir-clo-chk-scan), or a reload of the frame
%% slot `clo` was reloaded from (xav-amir-clo-slot-scan).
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
                        true -> xav_amir_clo_chk_scan(Imap, al_wrap((I - 1)), al_wrap((Rem - 1)), xav_i2(Ins), -1, 0);
                        false -> 966
                    end
                end
            end
    end.

%% The exact arity guard `(2 r x 12) (10 r K) (5|6 "ne" ...)` ending at `i`: `(x . K)`, `x` the closure register whose
%% arity field is tested and `K` its proven argument count (0..6), or nil. Callers check the loaded `r` themselves.
% local
% -spec xav_amir_clo_guard_at(xai_inst_vec(), integer()) -> any().
xav_amir_clo_guard_at(Imap, I) ->
    Ins = al_at(Imap, I),
    case ((I >= 2) andalso
        ((al_car(Ins) =:= 5) orelse (al_car(Ins) =:= 6)) andalso
        (xav_i1(Ins) =:= "ne")) of
        true ->
            Cmp = al_at(Imap, al_wrap((I - 1))),
            Ld = al_at(Imap, al_wrap((I - 2))),
            case ((al_car(Cmp) =:= 10) andalso
                (al_car(Ld) =:= 2) andalso
                (xav_i1(Cmp) =:= xav_i1(Ld)) andalso
                (xav_i3(Ld) =:= 12) andalso
                al_truthy(fixnump(xav_i2(Ld))) andalso
                al_truthy(fixnump(xav_i2(Cmp))) andalso
                (xav_i2(Cmp) >= 0) andalso
                (xav_i2(Cmp) =< 6)) of
                true -> al_cons(xav_i2(Ld), xav_i2(Cmp));
                false -> nil
            end;
        false -> nil
    end.

%% Look backward for the arity guard of closure register `clo`, following plain `mov clo, src` copies to `src`; any
%% other write to `clo`, a call or a label fails closed (966). A guard on another register `x` stays pending (`px`
%% with arity `pk`; `px` -1 when none) and proves `pk` when the nearest earlier write to `clo` or `x` is the copy
%% `mov clo, x` or `mov x, clo`, so `x` held the closure at the guard (any other write to `x` drops it). A reload
%% `(2 clo 5 off)` from a frame slot continues with that slot's guards (xav-amir-clo-slot-scan).
% local
% -spec xav_amir_clo_chk_scan(xai_inst_vec(), integer(), integer(), integer(), integer(), integer()) -> integer().
xav_amir_clo_chk_scan(Imap, I, Rem, Clo, Px, Pk) ->
    case ((I < 2) orelse (Rem < 0)) of
        true -> 966;
        false ->
            Ins = al_at(Imap, I),
            Op = al_car(Ins),
            W = xav_gpr_write_superset(Ins),
            G = xav_amir_clo_guard_at(Imap, I),
            case ((Op =:= 0) orelse (Op =:= 9) orelse (Op =:= 59)) of
                true -> 966;
                false -> case ((Px >= 0) andalso
                    (Op =:= 1) andalso
                    (((xav_i1(Ins) =:= Clo) andalso (xav_i2(Ins) =:= Px)) orelse
                        ((xav_i1(Ins) =:= Px) andalso (xav_i2(Ins) =:= Clo)))) of
                    true -> xav_amir_arity_mask(Pk);
                    false -> case ((is_list(G) andalso G =/= []) andalso
                        (al_car(G) =:= Clo) andalso
                        (not (xav_i1(al_at(Imap, al_wrap((I - 2)))) =:= Clo))) of
                        true -> xav_amir_arity_mask(al_cdr(G));
                        false -> case ((is_list(G) andalso G =/= []) andalso
                            (not (al_car(G) =:= Clo)) andalso
                            (not (xav_i1(al_at(Imap, al_wrap((I - 2)))) =:= Clo))) of
                            true -> xav_amir_clo_chk_scan(Imap, al_wrap((I - 3)), al_wrap((Rem - 3)), Clo, al_car(G), al_cdr(G));
                            false -> case ((W band xav_bitm(Clo)) =:= 0) of
                                true -> xav_amir_clo_chk_scan(
                                    Imap,
                                    al_wrap((I - 1)),
                                    al_wrap((Rem - 1)),
                                    Clo,
                                    case ((Px >= 0) andalso (not ((W band xav_bitm(Px)) =:= 0))) of
                                        true -> -1;
                                        false -> Px
                                    end,
                                    Pk
                                );
                                false -> case ((Op =:= 1) andalso (xav_i1(Ins) =:= Clo) andalso al_truthy(fixnump(xav_i2(Ins)))) of
                                    true -> xav_amir_clo_chk_scan(
                                        Imap,
                                        al_wrap((I - 1)),
                                        al_wrap((Rem - 1)),
                                        xav_i2(Ins),
                                        case (xav_i2(Ins) =:= Px) of
                                            true -> -1;
                                            false -> Px
                                        end,
                                        Pk
                                    );
                                    false -> case ((Op =:= 2) andalso
                                        (xav_i1(Ins) =:= Clo) andalso
                                        (xav_i2(Ins) =:= 5) andalso
                                        al_truthy(fixnump(xav_i3(Ins)))) of
                                        true -> xav_amir_clo_slot_scan(Imap, al_wrap((I - 1)), al_wrap((Rem - 1)), xav_i3(Ins));
                                        false -> 966
                                    end
                                end
                            end
                        end
                    end
                end
            end
    end.

%% True when `ins` may write the 8-byte frame slot `[rbp + off]`: a store to an overlapping rbp offset, any store
%% through another base or a SIB address (a frame address can escape into a register), a `push r` or `push imm`
%% (xav-amir-mem-info classes neither as a store, and after a `pop` or an rsp adjustment `[rsp - 8]` may be the slot),
%% a string move or syscall, or any write to rbp, which moves the slot (MIR rejects such writes on its own). A call
%% writes its return address below rsp: it writes every GPR in xav-gpr-write-superset, rbp included.
% local
% -spec xav_amir_may_write_slot_p(list(), integer()) -> boolean().
xav_amir_may_write_slot_p(Ins, Off) ->
    Op = al_car(Ins),
    case (Op =:= 18) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (Op =:= 20) of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    case (Op =:= 53) of
                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                        _ ->
                            case (Op =:= 54) of
                                AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                _ ->
                                    case (Op =:= 55) of
                                        AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5;
                                        _ ->
                                            case (Op =:= 72) of
                                                AlOr_6 when AlOr_6 =/= nil, AlOr_6 =/= false -> AlOr_6;
                                                _ ->
                                                    case (Op =:= 73) of
                                                        AlOr_7 when AlOr_7 =/= nil, AlOr_7 =/= false -> AlOr_7;
                                                        _ ->
                                                            case (Op =:= 74) of
                                                                AlOr_8 when AlOr_8 =/= nil, AlOr_8 =/= false -> AlOr_8;
                                                                _ ->
                                                                    case (not ((xav_gpr_write_superset(Ins) band 32) =:= 0)) of
                                                                        AlOr_9 when AlOr_9 =/= nil, AlOr_9 =/= false -> AlOr_9;
                                                                        _ ->
                                                                            begin
                                                                                {values, Mk, B, D, W} = xav_amir_mem_info(Ins),
                                                                                ((Mk =:= 7) orelse
                                                                                    (((Mk =:= 3) orelse (Mk =:= 4) orelse (Mk =:= 5)) andalso
                                                                                        ((not (B =:= 5)) orelse
                                                                                            (not al_truthy(fixnump(D))) orelse
                                                                                            (not al_truthy(fixnump(W))) orelse
                                                                                            ((D < al_wrap((Off + 8))) andalso (Off < al_wrap((D + W)))))))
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

%% Look backward for the arity guard of the closure held in frame slot `[rbp + off]`: a guard whose arity load
%% `(2 r y 12)` follows the reload `(2 y 5 off)` of the same slot proves `K` while nothing between it and the dispatch's
%% own reload may write the slot (xav-amir-may-write-slot-p); a call or label fails closed (966).
% local
% -spec xav_amir_clo_slot_scan(xai_inst_vec(), integer(), integer(), integer()) -> integer().
xav_amir_clo_slot_scan(Imap, I, Rem, Off) ->
    case ((I < 3) orelse (Rem < 0)) of
        true -> 966;
        false ->
            Ins = al_at(Imap, I),
            Op = al_car(Ins),
            G = xav_amir_clo_guard_at(Imap, I),
            Sl = al_at(Imap, al_wrap((I - 3))),
            case ((Op =:= 0) orelse (Op =:= 9) orelse (Op =:= 59)) of
                true -> 966;
                false -> case ((is_list(G) andalso G =/= []) andalso
                    (al_car(Sl) =:= 2) andalso
                    (xav_i1(Sl) =:= al_car(G)) andalso
                    (xav_i2(Sl) =:= 5) andalso
                    (xav_i3(Sl) =:= Off)) of
                    true -> xav_amir_arity_mask(al_cdr(G));
                    false -> case al_truthy(xav_amir_may_write_slot_p(Ins, Off)) of
                        true -> 966;
                        false -> xav_amir_clo_slot_scan(Imap, al_wrap((I - 1)), al_wrap((Rem - 1)), Off)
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
%% rejects its function anyway. Returns (values t acc acyclic cl), `acyclic` when every successor follows its block
%% (one backward pass then reaches the liveness fixed point) and `cl` every user callee target, `fn-name` included,
%% which also stands for a jump back to the function's own entry block 0 (re-entering its entry environment).
% local
% -spec xav_amir_fn_arg_blks(integer(), integer(), xai_blk_vec(), xai_inst_vec(), list(), xai_str_int_map(), string(), boolean(), xai_jtbl_map(), #{integer() => any()}, boolean(), list()) -> any().
xav_amir_fn_arg_blks(B, Nb, Bmap, Imap, Llist, L2b, FnName, HasJtbl, JtblMap, Acc, Acyc, Cl) ->
    case (B >= Nb) of
        true -> {values, true, Acc, Acyc, Cl};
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
                        Acyc,
                        Cl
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
                        case al_truthy(Acyc) of true -> xav_amir_succs_after_p(Succs, B); false -> nil end,
                        begin
                            Cl1 = case (Cs =:= nil orelse Cs =:= []) of
                                true -> Cl;
                                false -> xav_amir_cs_tgts(Cs, Cl)
                            end,
                            case al_truthy(xav_amir_has_blk_p(Succs, 0)) of
                                true -> al_cons(FnName, Cl1);
                                false -> Cl1
                            end
                        end
                    )
            end
    end.

%% True when block id `k` is in `succs`.
% local
% -spec xav_amir_has_blk_p(xai_int_list(), integer()) -> boolean().
xav_amir_has_blk_p(Succs, K) ->
    case (Succs =:= nil orelse Succs =:= []) of
        true -> nil;
        false -> case (al_car(Succs) =:= K) of
            true -> true;
            false -> xav_amir_has_blk_p(al_cdr(Succs), K)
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

%% Targets of one block's `(tgt . avail)` callee list consed onto `acc`, a self transfer included (a function that
%% reads r10 and calls or jumps to itself is a closure-environment sink, xav-amir-env-callers).
% local
% -spec xav_amir_cs_tgts(list(), any()) -> list().
xav_amir_cs_tgts(Cs, Acc) ->
    case (Cs =:= nil orelse Cs =:= []) of
        true -> Acc;
        false -> xav_amir_cs_tgts(al_cdr(Cs), al_cons(al_car(al_car(Cs)), Acc))
    end.

%% Per-function pre-pass: index one well-formed MIR function entry (kept in `icache` for xav-amir-verify-fn) and fold
%% its argument-liveness block summaries, local live-in mask and MV-count scan into `(masks cfgs mvmap edges)`, and
%% its references to other user functions (direct transfers, lea-rip entry addresses) and static closure records into
%% `xrefs` as `(fn callees erefs crefs)` (xav-amir-env-callers, xav-env-ungrounded, xav-sclo-roots).
% local
% -spec xav_amir_interproc_fn(any(), xai_str_int_map(), list(), xai_str_int_map(), list(), map(), list()) -> any().
xav_amir_interproc_fn(Fe, Masks, Cfgs, Mvmap, Edges, Icache, Xrefs) ->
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
    {values, OkS, Bsum, Acyc, Cl} = xav_amir_fn_arg_blks(0, Nb, Bmap, Imap, Llist, L2b, FnName, HasJtbl, Jmap, #{}, true, nil),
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
    Er = al_nth(9, IdxRes),
    Cr = al_nth(10, IdxRes),
    {values, al_put(Masks, FnName, M0), case (al_truthy(OkS) andalso al_truthy(xav_amir_fn_has_callees_p(0, Nb, Bsum))) of
    true -> al_cons([FnName, Nb, Bsum, Acyc], Cfgs);
    false -> Cfgs
end, case (InitK > 1) of
    true -> al_put(Mvmap, FnName, InitK);
    false -> Mvmap
end, case ((InitK > 1) andalso (not (Tcs =:= nil orelse Tcs =:= []))) of
    true -> al_cons(al_cons(FnName, Tcs), Edges);
    false -> Edges
end, al_put(Icache, FnName, IdxRes), case ((Cl =:= nil orelse Cl =:= []) andalso
    (Er =:= nil orelse Er =:= []) andalso
    (Cr =:= nil orelse Cr =:= [])) of
    true -> Xrefs;
    false -> al_cons([FnName, Cl, Er, Cr], Xrefs)
end}.

%% Run the Analysis 1 bounds check (xav-amir-fn-bounds-err with the local labels of `llmaps`, rt context `bx` =
%% `(fn-entries code-lbls strict-p)`) and then xav-amir-interproc-fn over every function entry in order, so each
%% function's code is walked while it is cache-hot and the summaries only ever read operands that passed the check:
%% (values berr masks cfgs mvmap edges icache xrefs), berr the first bounds error (the walk stops there).
% local
% -spec xav_amir_interproc_init(list(), list(), list(), xai_str_int_map(), list(), xai_str_int_map(), list(), map(), list()) -> any().
xav_amir_interproc_init(Fents, Llmaps, Bx, Masks, Cfgs, Mvmap, Edges, Icache, Xrefs) ->
    case (Fents =:= nil orelse Fents =:= []) of
        true -> {values, nil, Masks, Cfgs, Mvmap, Edges, Icache, Xrefs};
        false ->
            Berr = xav_amir_fn_bounds_err(
                al_car(Fents),
                case (is_list(Llmaps) andalso Llmaps =/= []) of
                    true -> al_car(Llmaps);
                    false -> nil
                end,
                al_nth(0, Bx),
                al_nth(1, Bx),
                al_nth(2, Bx)
            ),
            case (not (Berr =:= nil orelse Berr =:= [])) of
                true -> {values, Berr, Masks, Cfgs, Mvmap, Edges, Icache, Xrefs};
                false ->
                    {values, M1, C1, V1, E1, I1, X1} = xav_amir_interproc_fn(al_car(Fents), Masks, Cfgs, Mvmap, Edges, Icache, Xrefs),
                    xav_amir_interproc_init(
                        al_cdr(Fents),
                        case (is_list(Llmaps) andalso Llmaps =/= []) of
                            true -> al_cdr(Llmaps);
                            false -> nil
                        end,
                        Bx,
                        M1,
                        C1,
                        V1,
                        E1,
                        I1,
                        X1
                    )
            end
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
%% It runs before the bounds check of xav-amir-interproc-init, so a malformed (non-list) entry is skipped here.
% local
% -spec xav_amir_arg_masks_seed(list(), xai_str_int_map()) -> xai_str_int_map().
xav_amir_arg_masks_seed(Fents, Masks) ->
    case (not (is_list(Fents) andalso Fents =/= [])) of
        true -> Masks;
        false -> case (not al_pairp(al_car(Fents))) of
            true -> xav_amir_arg_masks_seed(al_cdr(Fents), Masks);
            false -> xav_amir_arg_masks_seed(al_cdr(Fents), al_put(Masks, al_str(al_nth(0, al_car(Fents))), 0))
        end
    end.

%% True when `masks` marks user function `lbl` of this dump as reading r10 on entry (live-on-entry bit 1024).
% local
% -spec xav_amir_reads_r10_p(any(), xai_str_int_map()) -> boolean().
xav_amir_reads_r10_p(Lbl, Masks) ->
    (is_list(Lbl) andalso
        maps:is_key(Lbl, Masks) andalso
        (not ((maps:get(Lbl, Masks, nil) band 1024) =:= 0))).

%% True when some target in `ts` reads r10 on entry (xav-amir-reads-r10-p).
% local
% -spec xav_amir_any_r10_reader_p(list(), xai_str_int_map()) -> boolean().
xav_amir_any_r10_reader_p(Ts, Masks) ->
    case (Ts =:= nil orelse Ts =:= []) of
        true -> nil;
        false -> case al_truthy(xav_amir_reads_r10_p(al_car(Ts), Masks)) of
            true -> true;
            false -> xav_amir_any_r10_reader_p(al_cdr(Ts), Masks)
        end
    end.

%% Functions of the `(fn callees erefs)` references `xrefs` with a direct transfer (a self transfer included) into
%% an r10-reading closure body under the final masks: CFI sinks, so their CFI words are tracked (xav-amir-verify-fn).
% local
% -spec xav_amir_env_callers(list(), xai_str_int_map(), xai_str_set()) -> xai_str_set().
xav_amir_env_callers(Xrefs, Masks, Callers) ->
    case (Xrefs =:= nil orelse Xrefs =:= []) of
        true -> Callers;
        false ->
            X = al_car(Xrefs),
            xav_amir_env_callers(
                al_cdr(Xrefs),
                Masks,
                case al_truthy(xav_amir_any_r10_reader_p(al_nth(1, X), Masks)) of
                    true -> al_put(Callers, al_nth(0, X), true);
                    false -> Callers
                end
            )
    end.

%% Reference graph `(fn . targets)` of every function entry of `fents`, the targets its direct transfers name and the
%% entries whose exact address it takes (the `xrefs` of xav-amir-interproc-fn), for xav-env-ungrounded.
% local
% -spec xav_amir_env_adjl(list(), map(), list()) -> list().
xav_amir_env_adjl(Fents, Xm, Acc) ->
    case (not (is_list(Fents) andalso Fents =/= [])) of
        true -> Acc;
        false ->
            Fn = case al_pairp(al_car(Fents)) of
                true -> al_str(al_nth(0, al_car(Fents)));
                false -> ""
            end,
            xav_amir_env_adjl(al_cdr(Fents), Xm, al_cons(al_cons(Fn, al_map_get_or(Xm, Fn, nil)), Acc))
    end.

%% Map from each function of `xrefs` to its callee and entry-address targets.
% local
% -spec xav_amir_xrefs_map(list(), map()) -> map().
xav_amir_xrefs_map(Xrefs, M) ->
    case (Xrefs =:= nil orelse Xrefs =:= []) of
        true -> M;
        false ->
            X = al_car(Xrefs),
            xav_amir_xrefs_map(
                al_cdr(Xrefs),
                al_put(M, al_nth(0, X), xav_append_fast(al_nth(1, X), al_nth(2, X)))
            )
    end.

%% Functions of `fents` that read r10 on entry (xav-amir-reads-r10-p), as a set.
% local
% -spec xav_amir_r10_readers(list(), xai_str_int_map(), xai_str_set()) -> xai_str_set().
xav_amir_r10_readers(Fents, Masks, Acc) ->
    case (not (is_list(Fents) andalso Fents =/= [])) of
        true -> Acc;
        false ->
            Fn = case al_pairp(al_car(Fents)) of
                true -> al_str(al_nth(0, al_car(Fents)));
                false -> ""
            end,
            xav_amir_r10_readers(
                al_cdr(Fents),
                Masks,
                case al_truthy(xav_amir_reads_r10_p(Fn, Masks)) of
                    true -> al_put(Acc, Fn, true);
                    false -> Acc
                end
            )
    end.

%% True when `lbl` names the program's synthetic top-level entry, which the runtime start code calls by name
%% (`xfn___air_top_init*`, or the XAO `xa_top_*` / `xfn_xa_top_*` init of an object module).
% -spec xav_amir_top_entry_lbl_p(any()) -> boolean().
xav_amir_top_entry_lbl_p(Lbl) ->
    case is_list(Lbl) of
        true ->
            case (string_find(Lbl, "__air_top_init", 0) >= 0) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case string_eq_at(Lbl, 0, "xa_top_") of
                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                        _ ->
                            string_eq_at(Lbl, 0, "xfn_xa_top_")
                    end
            end;
        false -> nil
    end.

%% True when `lbl` names an externally callable entry (`xfn:*` bare or object-prefixed, non-lambda `<objpfx>xfn_*`,
%% or C-ABI `alien_*`) whose entry or 0-capture static closure record another unit or C caller may invoke without a
%% verified closure environment (matching the cross-unit complement of xav-sclo-same-unit-p).
% -spec xav_env_ext_entry_p(any()) -> boolean().
xav_env_ext_entry_p(Lbl) ->
    case is_list(Lbl) of
        true ->
            case xav_amir_user_ns_p(Lbl, "xfn:") of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case xav_str_starts_with_p(Lbl, "alien_") of
                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                        _ ->
                            case (xav_amir_objpfx_len(Lbl) > 0) of
                                true ->
                                    case al_truthy(xav_amir_user_ns_p(Lbl, "xfn_")) of
                                        true ->
                                            (not al_truthy(xav_amir_user_ns_p(Lbl, "xfn_lam_")));
                                        false -> nil
                                    end;
                                false -> nil
                            end
                    end
            end;
        false -> nil
    end.

%% True when another Tier A unit may branch to, call, or take the entry address of undefined code label `lbl`:
%% an externally callable Alien entry (xav-env-ext-entry-p), never a C-ABI `alien_*` wrapper, `rt_*`, or a
%% runtime-reserved namespace. Exact caller-side dual of xav-env-ext-entry-p.
% -spec xav_env_ext_call_p(any()) -> boolean().
xav_env_ext_call_p(Lbl) ->
    case is_list(Lbl) of
        true ->
            case (not al_truthy(xav_str_starts_with_p(Lbl, "rt_"))) of
                true ->
                    case (not al_truthy(xav_str_starts_with_p(Lbl, "alien_"))) of
                        true ->
                            case (not al_truthy(xav_amir_rt_reserved_lbl_p(Lbl))) of
                                true ->
                                    xav_env_ext_entry_p(Lbl);
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% True when `lbl` may be defined as a function entry in an AArch64 MIR dump: user code namespaces (`xfn_*` / `xfn:*`,
%% bare or behind an XAO object prefix), or (only for Tier B `a64-alien-s` Layer-0 leaf modules, `s-mode-p`) non-data,
%% non-local identifiers; never `rt_*`, runtime-reserved namespaces, or C/M4b trampolines (`main`, `alien_*`).
% -spec xav_a64_fn_lbl_ok_p(any(), boolean()) -> boolean().
xav_a64_fn_lbl_ok_p(Lbl, SModeP) ->
    case is_list(Lbl) of
        true ->
            case (al_len(Lbl) > 0) of
                true ->
                    case (not al_truthy(xav_str_starts_with_p(Lbl, "rt_"))) of
                        true ->
                            case (not al_truthy(xav_amir_rt_reserved_lbl_p(Lbl))) of
                                true ->
                                    case (not al_truthy(xav_amir_rt_tramp_code_lbl_p(Lbl))) of
                                        true ->
                                            case al_truthy(SModeP) of
                                                true -> ((not al_truthy(xav_a64_data_lbl_p(Lbl))) andalso (not al_truthy(xav_a64_local_lbl_p(Lbl))));
                                                false ->
                                                    case xav_amir_user_ns_p(Lbl, "xfn_") of
                                                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                                        _ ->
                                                            xav_amir_user_ns_p(Lbl, "xfn:")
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
    end.

%% Reverse edges of the reference graph `adjl` (`(fn . targets)` pairs) restricted to the functions of `nset`: a map
%% from each such target to its referrers other than itself.
% local
% -spec xav_env_rev(list(), xai_str_set(), map()) -> map().
xav_env_rev(Adjl, Nset, Rev) ->
    case (Adjl =:= nil orelse Adjl =:= []) of
        true -> Rev;
        false ->
            xav_env_rev(
                al_cdr(Adjl),
                Nset,
                xav_env_rev_tgts(al_cdr(al_car(Adjl)), al_car(al_car(Adjl)), Nset, Rev)
            )
    end.

%% xav-env-rev over the targets `ts` of function `fn`.
% local
% -spec xav_env_rev_tgts(list(), any(), xai_str_set(), map()) -> map().
xav_env_rev_tgts(Ts, Fn, Nset, Rev) ->
    case (not (is_list(Ts) andalso Ts =/= [])) of
        true -> Rev;
        false -> case ((al_car(Ts) =:= Fn) orelse (not maps:is_key(al_car(Ts), Nset))) of
            true -> xav_env_rev_tgts(al_cdr(Ts), Fn, Nset, Rev);
            false -> xav_env_rev_tgts(
                al_cdr(Ts),
                Fn,
                Nset,
                al_put(Rev, al_car(Ts), al_cons(Fn, al_map_get_or(Rev, al_car(Ts), nil)))
            )
        end
    end.

%% True when every label of `ls` is in `m`.
% local
% -spec xav_env_all_in_p(list(), any()) -> boolean().
xav_env_all_in_p(Ls, M) ->
    case (Ls =:= nil orelse Ls =:= []) of
        true -> true;
        false -> case (not maps:is_key(al_car(Ls), M)) of
            true -> nil;
            false -> xav_env_all_in_p(al_cdr(Ls), M)
        end
    end.

%% One pass of the dead-lambda greatest fixed point over the lambda names `ls`: drop from `dead` every lambda with a
%% referrer outside `dead`; (values dead changed).
% local
% -spec xav_env_dead_pass(list(), map(), xai_str_set(), boolean()) -> {xai_str_set(), boolean()}.
xav_env_dead_pass(Ls, Rev, Dead, Chg) ->
    case (Ls =:= nil orelse Ls =:= []) of
        true -> {values, Dead, Chg};
        false -> case (maps:is_key(al_car(Ls), Dead) andalso
            (not al_truthy(xav_env_all_in_p(al_map_get_or(Rev, al_car(Ls), nil), Dead)))) of
            true -> xav_env_dead_pass(al_cdr(Ls), Rev, maps:remove(al_car(Ls), Dead), true);
            false -> xav_env_dead_pass(al_cdr(Ls), Rev, Dead, Chg)
        end
    end.

%% Iterate xav-env-dead-pass until no lambda leaves `dead` (at most one pass per lambda plus one).
% local
% -spec xav_env_dead_fix(list(), map(), xai_str_set(), integer()) -> xai_str_set().
xav_env_dead_fix(Ls, Rev, Dead, K) ->
    {values, D2, Chg} = xav_env_dead_pass(Ls, Rev, Dead, nil),
    case (al_truthy(Chg) andalso (K > 0)) of
        true -> xav_env_dead_fix(Ls, Rev, D2, al_wrap((K - 1)));
        false -> D2
    end.

%% Forward closure of the grounded set `g` from the worklist `wl` over the reference map `adj`.
% local
% -spec xav_env_ground(list(), map(), xai_str_set()) -> xai_str_set().
xav_env_ground(Wl, Adj, G) ->
    case (Wl =:= nil orelse Wl =:= []) of
        true -> G;
        false ->
            {values, G2, Wl2} = xav_env_ground_tgts(al_map_get_or(Adj, al_car(Wl), nil), G, al_cdr(Wl)),
            xav_env_ground(Wl2, Adj, G2)
    end.

%% Add the targets `ts` not yet in `g` to `g` and to the worklist `wl`: (values g wl).
% local
% -spec xav_env_ground_tgts(list(), xai_str_set(), list()) -> {xai_str_set(), list()}.
xav_env_ground_tgts(Ts, G, Wl) ->
    case (not (is_list(Ts) andalso Ts =/= [])) of
        true -> {values, G, Wl};
        false -> case maps:is_key(al_car(Ts), G) of
            true -> xav_env_ground_tgts(al_cdr(Ts), G, Wl);
            false -> xav_env_ground_tgts(al_cdr(Ts), al_put(G, al_car(Ts), true), al_cons(al_car(Ts), Wl))
        end
    end.

%% Environment readers of the reference graph `adjl` (`(fn . targets)` for every function of the dump) with no verified
%% producer: maps each refused reader name (`readers`) to `t` when it is the named program entry
%% (xav-amir-top-entry-lbl-p), an externally callable entry (xav-env-ext-entry-p), or ungrounded (no non-reader outside
%% the dead lambdas reaches it, unless dead itself), and to `'wp-top` when it is a locally grounded bare whole-program
%% top-level function (`xfn_*` outside `xfn_lam_*`, which the host can enter via its static closure record or C/lib
%% trampoline). O(V + E) apart from the dead-lambda fixpoint.
% -spec xav_env_ungrounded(list(), xai_str_set()) -> map().
xav_env_ungrounded(Adjl, Readers) ->
    Nset = xav_list_fold(fun(Acc, C) -> al_put(Acc, al_car(C), true) end, #{}, Adjl),
    Adj = xav_list_fold(fun(Acc_1, C_1) -> al_put(Acc_1, al_car(C_1), al_cdr(C_1)) end, #{}, Adjl),
    Rev = xav_env_rev(Adjl, Nset, #{}),
    Lams = xav_list_fold(
        fun(Acc_2, C_2) -> case al_truthy(xav_amir_user_ns_p(al_car(C_2), "xfn_lam_")) of
                true -> al_cons(al_car(C_2), Acc_2);
                false -> Acc_2
            end end,
        nil,
        Adjl
    ),
    Dead = xav_env_dead_fix(
        Lams,
        Rev,
        xav_list_fold(fun(Acc_3, L) -> al_put(Acc_3, L, true) end, #{}, Lams),
        al_wrap((xav_list_len(Lams) + 1))
    ),
    Seeds = xav_list_fold(
        fun(Acc_4, C_3) -> case (maps:is_key(al_car(C_3), Readers) orelse maps:is_key(al_car(C_3), Dead)) of
                true -> Acc_4;
                false -> al_cons(al_car(C_3), Acc_4)
            end end,
        nil,
        Adjl
    ),
    G = xav_env_ground(
        Seeds,
        Adj,
        xav_list_fold(fun(Acc_5, L_1) -> al_put(Acc_5, L_1, true) end, #{}, Seeds)
    ),
    xav_list_fold(
        fun(Acc_6, C_4) -> Fn = al_car(C_4),
            case (not maps:is_key(Fn, Readers)) of
                true -> Acc_6;
                false -> case (al_truthy(xav_amir_top_entry_lbl_p(Fn)) orelse
                    al_truthy(xav_env_ext_entry_p(Fn)) orelse
                    ((not maps:is_key(Fn, G)) andalso (not maps:is_key(Fn, Dead)))) of
                    true -> al_put(Acc_6, Fn, true);
                    false -> case (al_truthy(xav_amir_user_ns_p(Fn, "xfn_")) andalso
                        (not al_truthy(xav_amir_user_ns_p(Fn, "xfn_lam_")))) of
                        true -> al_put(Acc_6, Fn, 'wp-top');
                        false -> Acc_6
                    end
                end
            end end,
        #{},
        Adjl
    ).

%% True when `lbl` names a static closure record of the user namespace (`xclo_*` / `xclo:*`, bare or behind an object
%% prefix, xav-amir-user-ns-p).
% -spec xav_sclo_lbl_p(any()) -> boolean().
xav_sclo_lbl_p(Lbl) ->
    case is_list(Lbl) of
        true ->
            case xav_amir_user_ns_p(Lbl, "xclo_") of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    xav_amir_user_ns_p(Lbl, "xclo:")
            end;
        false -> nil
    end.

%% Index `k` of the `<digits>` that end `lbl` at `n` when its rest from `i` is `lam_t_<digits>` or
%% `lam_f<digits>_<digits>` (a lifted-lambda record), else -1.
% local
% -spec xav_sclo_lam_idx(string(), integer(), integer()) -> integer().
xav_sclo_lam_idx(Lbl, I, N) ->
    case (not ((al_wrap((I + 5)) < N) andalso al_truthy(string_eq_at(Lbl, I, "lam_")))) of
        true -> -1;
        false -> case al_truthy(string_eq_at(Lbl, al_wrap((I + 4)), "t_")) of
            true -> K = al_wrap((I + 6)),
            case ((K < N) andalso (xav_amir_digit_end(Lbl, K, N) =:= N)) of
                true -> K;
                false -> -1
            end;
            false -> case al_truthy(string_eq_at(Lbl, al_wrap((I + 4)), "f")) of
                true -> E = xav_amir_digit_end(Lbl, al_wrap((I + 5)), N),
                case ((E > al_wrap((I + 5))) andalso
                    (al_wrap((E + 1)) < N) andalso
                    (al_at(Lbl, E) =:= 95) andalso
                    (xav_amir_digit_end(Lbl, al_wrap((E + 1)), N) =:= N)) of
                    true -> al_wrap((E + 1));
                    false -> -1
                end;
                false -> -1
            end
        end
    end.

%% Function labels static closure record `lbl` may hold under the compiler's naming (the lambda body and, for an
%% `xclo_lam_*` record, also the plain `xfn_lam_*` reading, so either spelling is checked), or nil when `lbl` is no
%% static closure record (xav-sclo-lbl-p).
% -spec xav_sclo_code_lbls(any()) -> list().
xav_sclo_code_lbls(Lbl) ->
    case (not al_truthy(xav_sclo_lbl_p(Lbl))) of
        true -> nil;
        false ->
            P = xav_amir_objpfx_len(Lbl),
            N = al_len(Lbl),
            Pf = al_sub(Lbl, 0, P),
            Rest = al_sub(Lbl, al_wrap((P + 5)), N),
            case al_truthy(string_eq_at(Lbl, P, "xclo:")) of
                true -> [(Pf ++ "xfn:" ++ Rest)];
                false ->
                    K = xav_sclo_lam_idx(Lbl, al_wrap((P + 5)), N),
                    Direct = (Pf ++ "xfn_" ++ Rest),
                    case (K < 0) of
                        true -> [Direct];
                        false -> [(Pf ++ "xfn_lam_" ++ al_sub(Lbl, K, N)), Direct]
                    end
            end
    end.

%% First label of `ls` in `m`, or nil.
% local
xav_sclo_first_in(Ls, M) ->
    case (Ls =:= nil orelse Ls =:= []) of
        true -> nil;
        false -> case maps:is_key(al_car(Ls), M) of
            true -> al_car(Ls);
            false -> xav_sclo_first_in(al_cdr(Ls), M)
        end
    end.

%% True when static closure record `lbl` must hold a function of the dump itself: any lambda record (`<pfx>xclo_lam_*`,
%% since the entire lambda namespace is private to its unit and never externally callable) or an unprefixed `xclo_*`
%% record. Exact complement of xav-env-ext-entry-p on user static closure records: only non-lambda `<pfx>xclo_*` or
%% exported `xclo:` records may name code outside the dump in Tier A.
% local
% -spec xav_sclo_same_unit_p(string()) -> boolean().
xav_sclo_same_unit_p(Lbl) ->
    P = xav_amir_objpfx_len(Lbl),
    case al_truthy(string_eq_at(Lbl, P, "xclo_")) of
        true ->
            case (P =:= 0) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    string_eq_at(Lbl, P, "xclo_lam_")
            end;
        false -> nil
    end.

%% Why the dump may not materialize static closure record `lbl`, or nil: its function (xav-sclo-code-lbls) reads the
%% closure environment register `env` on entry (`readers`), or it is none of the dump's functions `fns` while the record
%% is a same-unit one (xav-sclo-same-unit-p) or Tier B (`strict-p`) is on. In Tier A a top-level record of another unit
%% names an externally callable entry (xav-env-ext-entry-p), which that unit forbids from reading the environment.
% -spec xav_sclo_err(any(), any(), xai_str_set(), string(), boolean()) -> string() | nil.
xav_sclo_err(Lbl, Fns, Readers, Env, StrictP) ->
    Cs = xav_sclo_code_lbls(Lbl),
    Rd = xav_sclo_first_in(Cs, Readers),
    case (Cs =:= nil orelse Cs =:= []) of
        true -> nil;
        false -> case (not (Rd =:= nil orelse Rd =:= [])) of
            true -> ("static closure record " ++ Lbl ++ " materialized for " ++ Rd ++ ", which reads " ++ Env ++ " as its closure environment (its captured slots lie past the 0-capture static record)");
            false -> case (al_null(xav_sclo_first_in(Cs, Fns)) andalso
                (al_truthy(StrictP) orelse al_truthy(xav_sclo_same_unit_p(Lbl)))) of
                true -> ("static closure record " ++ Lbl ++ " of a function this dump does not define");
                false -> nil
            end
        end
    end.

%% First refusal (xav-sclo-err) among the static closure labels `ls` (a function's lea-rip `(idx . lbl)` records when
%% `pairs`, else its AArch64 transfer and `adr-lbl` targets, of which only static closure records count), or nil.
% local
% -spec xav_sclo_first_err(list(), boolean(), any(), xai_str_set(), string(), boolean()) -> string() | nil.
xav_sclo_first_err(Ls, Pairs, Fns, Readers, Env, StrictP) ->
    case (Ls =:= nil orelse Ls =:= []) of
        true -> nil;
        false ->
            L = case al_truthy(Pairs) of
                true -> al_cdr(al_car(Ls));
                false -> al_car(Ls)
            end,
            E = case (is_list(L) andalso (string_find(L, "xclo", 0) >= 0)) of
                true -> xav_sclo_err(L, Fns, Readers, Env, StrictP);
                false -> nil
            end,
            case (E =:= nil orelse E =:= []) of
                true -> xav_sclo_first_err(al_cdr(Ls), Pairs, Fns, Readers, Env, StrictP);
                false -> case al_truthy(Pairs) of
                    true -> ("@" ++ al_str(al_car(al_car(Ls))) ++ ": " ++ E);
                    false -> (": " ++ E)
                end
            end
    end.

%% Environment roots `roots` (xav-env-ungrounded) plus every function of `refs` (`(fn . labels)` pairs, see
%% xav-sclo-first-err) that materializes a refused static closure record, mapped to its diagnostic suffix; a function
%% already rejected as a root keeps that diagnostic (xav-amir-verify-fn, xav-a64-verify-fns-loop report both after
%% the function's own body verifies).
% -spec xav_sclo_roots(list(), boolean(), any(), xai_str_set(), string(), boolean(), any()) -> map().
xav_sclo_roots(Refs, Pairs, Fns, Readers, Env, StrictP, Roots) ->
    case (Refs =:= nil orelse Refs =:= []) of
        true -> Roots;
        false ->
            Fn = al_car(al_car(Refs)),
            E = case maps:is_key(Fn, Roots) of
                true -> nil;
                false -> xav_sclo_first_err(al_cdr(al_car(Refs)), Pairs, Fns, Readers, Env, StrictP)
            end,
            xav_sclo_roots(
                al_cdr(Refs),
                Pairs,
                Fns,
                Readers,
                Env,
                StrictP,
                case (E =:= nil orelse E =:= []) of
                    true -> Roots;
                    false -> al_put(Roots, Fn, E)
                end
            )
    end.

%% Module-wide Analysis 1 bounds check fused with the inter-procedural summaries of a dump whose shape and labels
%% passed (xav-amir-dump-pre; `llmaps` its local label maps, `bx` = `(fn-entries code-lbls strict-p)`): (values berr
%% fn-amasks fn-mv-min icache env-callers env-roots), berr nil or the first bounds error (then no summary is used),
%% `icache` each function's xav-index-fn result, reused by xav-amir-verify-fn instead of indexing the function twice,
%% `env-callers` (xav-amir-env-callers) and `env-roots` the r10 readers with no verified producer (xav-env-ungrounded,
%% value t) plus the functions materializing a refused static closure record (xav-sclo-roots, value its diagnostic).
% -spec xav_amir_compute_interproc(list(), list(), list()) -> {string() | nil, xai_str_int_map(), xai_str_int_map(), map(), xai_str_set(), map()}.
xav_amir_compute_interproc(Fents, Llmaps, Bx) ->
    {values, Berr, Masks0, Cfgs, Mvmap, Edges, Icache, Xrefs} = xav_amir_interproc_init(
        Fents,
        Llmaps,
        Bx,
        xav_amir_arg_masks_seed(Fents, #{}),
        nil,
        #{},
        nil,
        #{},
        nil
    ),
    case (not (Berr =:= nil orelse Berr =:= [])) of
        true -> {values, Berr, #{}, #{}, #{}, #{}, #{}};
        false ->
            Nf = xav_list_len(Fents),
            Masks = case (Cfgs =:= nil orelse Cfgs =:= []) of
                true -> Masks0;
                false -> xav_amir_arg_masks_fix(Cfgs, Masks0, al_wrap((2 + al_wrap((16 * Nf)))))
            end,
            Readers = xav_amir_r10_readers(Fents, Masks, #{}),
            {values, nil, Masks, case (Edges =:= nil orelse Edges =:= []) of
    true -> Mvmap;
    false -> xav_amir_mv_min_fix(Edges, Mvmap, al_wrap((2 + al_wrap((3 * Nf)))))
end, Icache, xav_amir_env_callers(Xrefs, Masks, #{}), xav_sclo_roots(
    xav_amir_sclo_refs(Xrefs, nil),
    true,
    Masks,
    Readers,
    "r10",
    al_nth(2, Bx),
    xav_env_ungrounded(xav_amir_env_adjl(Fents, xav_amir_xrefs_map(Xrefs, #{}), nil), Readers)
)}
    end.

%% `(fn . crefs)` pairs of the functions of `xrefs` (`(fn callees erefs crefs)`) that materialize static closure records.
% local
% -spec xav_amir_sclo_refs(list(), list()) -> list().
xav_amir_sclo_refs(Xrefs, Acc) ->
    case (Xrefs =:= nil orelse Xrefs =:= []) of
        true -> Acc;
        false ->
            X = al_car(Xrefs),
            xav_amir_sclo_refs(
                al_cdr(Xrefs),
                case al_null(al_nth(3, X)) of
                    true -> Acc;
                    false -> al_cons(al_cons(al_nth(0, X), lists:reverse(al_nth(3, X))), Acc)
                end
            )
    end.

%% True when transfer target `lbl` is a function of the dump that reads x9 on entry: fn-entries holds the key
%% newline + `lbl` (xav-a64-env-cfgs; no function label starts with a newline, and a stray key could only add checks).
%% Only a function entry of the dump can carry the mark, so other labels skip building the key.
% local
% -spec xav_a64_env_fn_p(any(), xai_str_set()) -> boolean().
xav_a64_env_fn_p(Lbl, Env) ->
    (is_list(Lbl) andalso maps:is_key(Lbl, Env) andalso maps:is_key(("\n" ++ Lbl), Env)).

%% True when `ins` may read GPR x9: as a value operand (xav-a64-gpr-val-read-mask), a memory base or index register, or
%% by a direct transfer to a function of `env` that reads x9 on entry.
% local
% -spec xav_a64_x9_read_p(list(), xai_str_set()) -> boolean().
xav_a64_x9_read_p(Ins, Env) ->
    Op = al_car(Ins),
    case (not ((xav_a64_gpr_val_read_mask(Ins) band 512) =:= 0)) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case Op of
                AlCase_1 when AlCase_1 =:= 'ldr-x'; AlCase_1 =:= 'ldr-w'; AlCase_1 =:= 'ldrsw-x'; AlCase_1 =:= 'ldr-h'; AlCase_1 =:= 'ldrsh-x'; AlCase_1 =:= 'ldr-b'; AlCase_1 =:= 'ldrsb-x'; AlCase_1 =:= 'ldr-d'; AlCase_1 =:= 'ldr-s'; AlCase_1 =:= 'ldr-q'; AlCase_1 =:= 'ldur-x'; AlCase_1 =:= 'ldur-w'; AlCase_1 =:= 'ldursw-x'; AlCase_1 =:= 'ldur-h'; AlCase_1 =:= 'ldursh-x'; AlCase_1 =:= 'ldur-b'; AlCase_1 =:= 'ldursb-x'; AlCase_1 =:= 'ldur-d'; AlCase_1 =:= 'ldur-s'; AlCase_1 =:= 'ldur-q'; AlCase_1 =:= 'ldar-x'; AlCase_1 =:= 'ldar-w'; AlCase_1 =:= 'ldar-h'; AlCase_1 =:= 'ldar-b'; AlCase_1 =:= 'ldaxr-x'; AlCase_1 =:= 'ldaxr-w'; AlCase_1 =:= 'ldaxr-h'; AlCase_1 =:= 'ldaxr-b'; AlCase_1 =:= 'str-x'; AlCase_1 =:= 'str-w'; AlCase_1 =:= 'str-h'; AlCase_1 =:= 'str-b'; AlCase_1 =:= 'str-d'; AlCase_1 =:= 'str-s'; AlCase_1 =:= 'str-q'; AlCase_1 =:= 'stur-x'; AlCase_1 =:= 'stur-w'; AlCase_1 =:= 'stur-h'; AlCase_1 =:= 'stur-b'; AlCase_1 =:= 'stur-d'; AlCase_1 =:= 'stur-s'; AlCase_1 =:= 'stur-q'; AlCase_1 =:= 'stlr-x'; AlCase_1 =:= 'stlr-w'; AlCase_1 =:= 'stlr-h'; AlCase_1 =:= 'stlr-b' -> (xav_i2(Ins) =:= 9);
                AlCase_2 when AlCase_2 =:= 'ldr-rx'; AlCase_2 =:= 'ldr-rw'; AlCase_2 =:= 'ldrsw-rx'; AlCase_2 =:= 'ldr-rh'; AlCase_2 =:= 'ldrsh-rx'; AlCase_2 =:= 'ldr-rb'; AlCase_2 =:= 'ldrsb-rx'; AlCase_2 =:= 'ldr-rd'; AlCase_2 =:= 'ldr-rs'; AlCase_2 =:= 'ldr-rq'; AlCase_2 =:= 'str-rx'; AlCase_2 =:= 'str-rw'; AlCase_2 =:= 'str-rh'; AlCase_2 =:= 'str-rb'; AlCase_2 =:= 'str-rd'; AlCase_2 =:= 'str-rs'; AlCase_2 =:= 'str-rq' -> ((xav_i2(Ins) =:= 9) orelse (xav_i3(Ins) =:= 9));
                AlCase_3 when AlCase_3 =:= 'stp-pre'; AlCase_3 =:= 'stp-off'; AlCase_3 =:= 'stp-d-off'; AlCase_3 =:= 'stp-q-off'; AlCase_3 =:= 'ldp-post'; AlCase_3 =:= 'ldp-off'; AlCase_3 =:= 'ldp-d-off'; AlCase_3 =:= 'ldp-q-off'; AlCase_3 =:= 'stlxr-x'; AlCase_3 =:= 'stlxr-w'; AlCase_3 =:= 'stlxr-h'; AlCase_3 =:= 'stlxr-b'; AlCase_3 =:= 'casal-x'; AlCase_3 =:= 'casal-w'; AlCase_3 =:= 'casal-h'; AlCase_3 =:= 'casal-b'; AlCase_3 =:= 'ldaddal-x'; AlCase_3 =:= 'ldaddal-w'; AlCase_3 =:= 'ldaddal-h'; AlCase_3 =:= 'ldaddal-b'; AlCase_3 =:= 'swpal-x'; AlCase_3 =:= 'swpal-w'; AlCase_3 =:= 'swpal-h'; AlCase_3 =:= 'swpal-b'; AlCase_3 =:= 'ldsetal-x'; AlCase_3 =:= 'ldsetal-w'; AlCase_3 =:= 'ldclral-x'; AlCase_3 =:= 'ldclral-w' -> (xav_i3(Ins) =:= 9);
                AlCase_4 when AlCase_4 =:= b; AlCase_4 =:= bl -> xav_a64_env_fn_p(xav_i1(Ins), Env);
                AlCase_5 when AlCase_5 =:= bcond; AlCase_5 =:= cbz; AlCase_5 =:= cbnz -> xav_a64_env_fn_p(xav_i2(Ins), Env);
                AlCase_6 when AlCase_6 =:= tbz; AlCase_6 =:= tbnz -> xav_a64_env_fn_p(xav_i3(Ins), Env);
                _ -> nil
            end
    end.

%% Frame slot (x29-relative byte offset, at least -4096) a store `ins` spills x9 into (`stur-x 9 29 off`, or x9 in an
%% `stp-off` pair through x29), else -1000000: a spill the same block restores untouched (xav-a64-x9-restored-p) only
%% saves x9 around a call (the compiler's slow-path allocation spills) and reads no environment.
% local
% -spec xav_a64_x9_spill_slot(list()) -> integer().
xav_a64_x9_spill_slot(Ins) ->
    Op = al_car(Ins),
    case (((Op =:= 'stur-x') orelse (Op =:= 'str-x')) andalso
        (xav_i1(Ins) =:= 9) andalso
        (xav_i2(Ins) =:= 29) andalso
        al_truthy(fixnump(xav_i3(Ins)))) of
        true -> xav_i3(Ins);
        false -> case ((Op =:= 'stp-off') andalso
            (xav_i3(Ins) =:= 29) andalso
            al_truthy(fixnump(xav_i4(Ins))) andalso
            (not (xav_i1(Ins) =:= xav_i2(Ins)))) of
            true -> case (xav_i1(Ins) =:= 9) of
                true -> al_wrap((8 * xav_i4(Ins)));
                false -> case (xav_i2(Ins) =:= 9) of
                    true -> al_wrap((al_wrap((8 * xav_i4(Ins))) + 8));
                    false -> -1000000
                end
            end;
            false -> -1000000
        end
    end.

%% Frame byte range `(lo . hi)` accessed through x29 by a 64-bit or pair load/store `ins` (`nil` for any other op):
%% used by xav-a64-x9-restore-idx to verify that nothing between an x9 save and its reload aliases or reads `slot`.
% local
% -spec xav_a64_x29_slot_range(list()) -> any().
xav_a64_x29_slot_range(Ins) ->
    Op = al_car(Ins),
    case (((Op =:= 'ldur-x') orelse
            (Op =:= 'ldr-x') orelse
            (Op =:= 'ldur-d') orelse
            (Op =:= 'ldr-d') orelse
            (Op =:= 'stur-x') orelse
            (Op =:= 'str-x') orelse
            (Op =:= 'stur-d') orelse
            (Op =:= 'str-d')) andalso
        (xav_i2(Ins) =:= 29) andalso
        al_truthy(fixnump(xav_i3(Ins)))) of
        true -> al_cons(xav_i3(Ins), al_wrap((xav_i3(Ins) + 8)));
        false -> case (((Op =:= 'ldp-off') orelse
                (Op =:= 'ldp-d-off') orelse
                (Op =:= 'stp-off') orelse
                (Op =:= 'stp-d-off')) andalso
            (xav_i3(Ins) =:= 29) andalso
            al_truthy(fixnump(xav_i4(Ins)))) of
            true -> Lo = al_wrap((8 * xav_i4(Ins))),
            al_cons(Lo, al_wrap((Lo + 16)));
            false -> nil
        end
    end.

%% True when `ins` is any AArch64 memory load or store instruction (other than the safe x29 64-bit/pair forms checked
%% separately): rejecting all other memory ops inside an x9 save/reload window blocks partial-width loads/stores and
%% pre-aliased-base reads of `slot`.
% local
% -spec xav_a64_any_mem_p(list()) -> boolean().
xav_a64_any_mem_p(Ins) ->
    case al_car(Ins) of
        AlCase_1 when AlCase_1 =:= 'ldr-x'; AlCase_1 =:= 'ldr-w'; AlCase_1 =:= 'ldrsw-x'; AlCase_1 =:= 'ldr-h'; AlCase_1 =:= 'ldrsh-x'; AlCase_1 =:= 'ldr-b'; AlCase_1 =:= 'ldrsb-x'; AlCase_1 =:= 'ldr-d'; AlCase_1 =:= 'ldr-s'; AlCase_1 =:= 'ldr-q'; AlCase_1 =:= 'ldur-x'; AlCase_1 =:= 'ldur-w'; AlCase_1 =:= 'ldursw-x'; AlCase_1 =:= 'ldur-h'; AlCase_1 =:= 'ldursh-x'; AlCase_1 =:= 'ldur-b'; AlCase_1 =:= 'ldursb-x'; AlCase_1 =:= 'ldur-d'; AlCase_1 =:= 'ldur-s'; AlCase_1 =:= 'ldur-q'; AlCase_1 =:= 'ldr-rx'; AlCase_1 =:= 'ldr-rw'; AlCase_1 =:= 'ldrsw-rx'; AlCase_1 =:= 'ldr-rh'; AlCase_1 =:= 'ldrsh-rx'; AlCase_1 =:= 'ldr-rb'; AlCase_1 =:= 'ldrsb-rx'; AlCase_1 =:= 'ldr-rd'; AlCase_1 =:= 'ldr-rs'; AlCase_1 =:= 'ldr-rq'; AlCase_1 =:= 'ldp-post'; AlCase_1 =:= 'ldp-off'; AlCase_1 =:= 'ldp-d-off'; AlCase_1 =:= 'ldp-q-off'; AlCase_1 =:= 'str-x'; AlCase_1 =:= 'str-w'; AlCase_1 =:= 'str-h'; AlCase_1 =:= 'str-b'; AlCase_1 =:= 'str-d'; AlCase_1 =:= 'str-s'; AlCase_1 =:= 'str-q'; AlCase_1 =:= 'stur-x'; AlCase_1 =:= 'stur-w'; AlCase_1 =:= 'stur-h'; AlCase_1 =:= 'stur-b'; AlCase_1 =:= 'stur-d'; AlCase_1 =:= 'stur-s'; AlCase_1 =:= 'stur-q'; AlCase_1 =:= 'str-rx'; AlCase_1 =:= 'str-rw'; AlCase_1 =:= 'str-rh'; AlCase_1 =:= 'str-rb'; AlCase_1 =:= 'str-rd'; AlCase_1 =:= 'str-rs'; AlCase_1 =:= 'str-rq'; AlCase_1 =:= 'stp-pre'; AlCase_1 =:= 'stp-off'; AlCase_1 =:= 'stp-d-off'; AlCase_1 =:= 'stp-q-off'; AlCase_1 =:= 'ldar-x'; AlCase_1 =:= 'ldar-w'; AlCase_1 =:= 'ldar-h'; AlCase_1 =:= 'ldar-b'; AlCase_1 =:= 'ldaxr-x'; AlCase_1 =:= 'ldaxr-w'; AlCase_1 =:= 'ldaxr-h'; AlCase_1 =:= 'ldaxr-b'; AlCase_1 =:= 'stlr-x'; AlCase_1 =:= 'stlr-w'; AlCase_1 =:= 'stlr-h'; AlCase_1 =:= 'stlr-b'; AlCase_1 =:= 'stlxr-x'; AlCase_1 =:= 'stlxr-w'; AlCase_1 =:= 'stlxr-h'; AlCase_1 =:= 'stlxr-b'; AlCase_1 =:= 'casal-x'; AlCase_1 =:= 'casal-w'; AlCase_1 =:= 'casal-h'; AlCase_1 =:= 'casal-b'; AlCase_1 =:= 'ldaddal-x'; AlCase_1 =:= 'ldaddal-w'; AlCase_1 =:= 'ldaddal-h'; AlCase_1 =:= 'ldaddal-b'; AlCase_1 =:= 'swpal-x'; AlCase_1 =:= 'swpal-w'; AlCase_1 =:= 'swpal-h'; AlCase_1 =:= 'swpal-b'; AlCase_1 =:= 'ldsetal-x'; AlCase_1 =:= 'ldsetal-w'; AlCase_1 =:= 'ldclral-x'; AlCase_1 =:= 'ldclral-w' -> true;
        _ -> nil
    end.

%% Instruction index in `imap[i..e)` of the matching reload of x9 from frame slot `slot` (x29-relative), or -1 when
%% not cleanly restored: rejects any overlapping x29 load/store, any other memory op (blocking partial-width and
%% aliased-x29 accesses to `slot`), any x9 read, any x29 write/alias, rt_tail_guard, or control-flow op in between.
% local
% -spec xav_a64_x9_restore_idx(list(), integer(), integer(), integer(), xai_str_set()) -> integer().
xav_a64_x9_restore_idx(Imap, I, E, Slot, Env) ->
    case (I >= E) of
        true -> -1;
        false ->
            Ins = al_at(Imap, I),
            Op = al_car(Ins),
            Rng = xav_a64_x29_slot_range(Ins),
            Lo = case (is_list(Rng) andalso Rng =/= []) of
                true -> al_car(Rng);
                false -> -1000000
            end,
            Hi = case (is_list(Rng) andalso Rng =/= []) of
                true -> al_cdr(Rng);
                false -> -1000000
            end,
            case (((Op =:= 'ldur-x') orelse (Op =:= 'ldr-x')) andalso (xav_i1(Ins) =:= 9) andalso (Lo =:= Slot)) of
                true -> I;
                false -> case ((Op =:= 'ldp-off') andalso
                    (xav_i1(Ins) =:= 9) andalso
                    (not (xav_i2(Ins) =:= 9)) andalso
                    (Lo =:= Slot)) of
                    true -> I;
                    false -> case ((Op =:= 'ldp-off') andalso
                        (xav_i2(Ins) =:= 9) andalso
                        (not (xav_i1(Ins) =:= 9)) andalso
                        (al_wrap((Lo + 8)) =:= Slot)) of
                        true -> I;
                        false -> case ((is_list(Rng) andalso Rng =/= []) andalso (Lo < al_wrap((Slot + 8))) andalso (Hi > Slot)) of
                            true -> -1;
                            false -> case ((not (is_list(Rng) andalso Rng =/= [])) andalso al_truthy(xav_a64_any_mem_p(Ins))) of
                                true -> -1;
                                false -> case ((not (is_list(Rng) andalso Rng =/= [])) andalso
                                    (not ((xav_a64_gpr_val_read_mask(Ins) band xav_bit(29)) =:= 0))) of
                                    true -> -1;
                                    false -> case al_truthy(xav_a64_x9_read_p(Ins, Env)) of
                                        true -> -1;
                                        false -> case ((Op =:= 'adr-lbl') andalso (xav_i1(Ins) =:= 10)) of
                                            true -> -1;
                                            false -> case (((Op =:= b) orelse (Op =:= bl)) andalso (xav_i1(Ins) =:= "rt_tail_guard")) of
                                                true -> -1;
                                                false -> case (not ((xav_a64_gpr_write_mask(Ins) band xav_bit(29)) =:= 0)) of
                                                    true -> -1;
                                                    false -> case ((Op =:= lbl) orelse
                                                        (Op =:= b) orelse
                                                        (Op =:= br) orelse
                                                        (Op =:= ret) orelse
                                                        (Op =:= bcond) orelse
                                                        (Op =:= cbz) orelse
                                                        (Op =:= cbnz) orelse
                                                        (Op =:= tbz) orelse
                                                        (Op =:= tbnz)) of
                                                        true -> -1;
                                                        false -> xav_a64_x9_restore_idx(Imap, al_wrap((I + 1)), E, Slot, Env)
                                                    end
                                                end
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

%% True when instruction `ins` may matter to the x9 liveness of xav-a64-x9-blk-eff: it names register 9 or 10 in some
%% operand (every explicit GPR read, write, spill and `adr-lbl x10` does), or it is a call (bl / blr clobber x9 and
%% x10 implicitly) or a branch whose target may read x9. Any other instruction neither reads nor writes x9 or x10.
% local
% -spec xav_a64_x9_cand_p(list()) -> boolean().
xav_a64_x9_cand_p(Ins) ->
    case al_car(Ins) of
        AlCase_1 when AlCase_1 =:= b; AlCase_1 =:= bl; AlCase_1 =:= blr; AlCase_1 =:= br; AlCase_1 =:= bcond; AlCase_1 =:= cbz; AlCase_1 =:= cbnz; AlCase_1 =:= tbz; AlCase_1 =:= tbnz -> true;
        _ -> xav_a64_names_9_10_p(al_cdr(Ins))
    end.

%% True when some element of operand list `xs` is the register number 9 or 10.
% local
% -spec xav_a64_names_9_10_p(any()) -> boolean().
xav_a64_names_9_10_p(Xs) ->
    case (not (is_list(Xs) andalso Xs =/= [])) of
        true -> nil;
        false -> case ((al_car(Xs) =:= 9) orelse (al_car(Xs) =:= 10)) of
            true -> true;
            false -> xav_a64_names_9_10_p(al_cdr(Xs))
        end
    end.

%% x9 effect of the instructions `imap[i..e)` of a block: 1 when one may read the x9 the block was entered with
%% (xav-a64-x9-read-p, or a rt_tail_guard transfer while x10 holds a same-block `adr-lbl` of an x9 reader, `x10e`),
%% 2 when x9 is overwritten first, 0 when neither; a frame spill of x9 cleanly restored in the same block is treated
%% as a pass-through (jumping past the matching reload so any subsequent read of x9 is still detected).
% local
% -spec xav_a64_x9_blk_eff(list(), integer(), integer(), xai_str_set(), boolean()) -> integer().
xav_a64_x9_blk_eff(Imap, I, E, Env, X10e) ->
    case (I >= E) of
        true -> 0;
        false -> case (not al_truthy(xav_a64_x9_cand_p(al_at(Imap, I)))) of
            true -> xav_a64_x9_blk_eff(Imap, al_wrap((I + 1)), E, Env, X10e);
            false -> Ins = al_at(Imap, I),
            Op = al_car(Ins),
            Wm = xav_a64_gpr_write_mask(Ins),
            Sl = xav_a64_x9_spill_slot(Ins),
            Ri = case (Sl >= -4096) of
                true -> xav_a64_x9_restore_idx(Imap, al_wrap((I + 1)), E, Sl, Env);
                false -> -1
            end,
            case (Ri >= 0) of
                true -> xav_a64_x9_blk_eff(Imap, al_wrap((Ri + 1)), E, Env, X10e);
                false -> case (al_truthy(xav_a64_x9_read_p(Ins, Env)) orelse
                    (al_truthy(X10e) andalso
                        ((Op =:= b) orelse (Op =:= bl)) andalso
                        (xav_i1(Ins) =:= "rt_tail_guard"))) of
                    true -> 1;
                    false -> case (not ((Wm band 512) =:= 0)) of
                        true -> 2;
                        false -> xav_a64_x9_blk_eff(
                            Imap,
                            al_wrap((I + 1)),
                            E,
                            Env,
                            case ((Op =:= 'adr-lbl') andalso (xav_i1(Ins) =:= 10)) of
                                true -> xav_a64_env_fn_p(xav_i2(Ins), Env);
                                false -> case (not ((Wm band 1024) =:= 0)) of
                                    true -> nil;
                                    false -> X10e
                                end
                            end
                        )
                    end
                end
            end
        end
    end.

%% CFG successors of block `b` (of `nb`, `bmap` holding `(s . e)` ranges) for the x9 liveness pre-pass: its local branch
%% targets and fallthrough, the jump-table arms `jt` after a `br` (a `br` outside a verified dispatch leaves the
%% function), and the address-taken blocks `addr` (catch handlers, entered by the unwinder from any throw point).
% local
% -spec xav_a64_x9_succs(list(), list(), integer(), integer(), xai_str_int_map(), list(), list()) -> list().
xav_a64_x9_succs(Imap, Bmap, B, Nb, L2b, Addr, Jt) ->
    Ins = al_at(Imap, al_wrap((al_cdr(al_at(Bmap, B)) - 1))),
    Op = al_car(Ins),
    Tl = case Op of
        b -> xav_i1(Ins);
        AlCase_1 when AlCase_1 =:= bcond; AlCase_1 =:= cbz; AlCase_1 =:= cbnz -> xav_i2(Ins);
        AlCase_2 when AlCase_2 =:= tbz; AlCase_2 =:= tbnz -> xav_i3(Ins);
        _ -> nil
    end,
    Tb = case ((not (Tl =:= nil orelse Tl =:= [])) andalso maps:is_key(xav_lbl_key(Tl), L2b)) of
        true -> [maps:get(xav_lbl_key(Tl), L2b, nil)];
        false -> nil
    end,
    Fall = case (al_wrap((B + 1)) < Nb) of
        true -> [al_wrap((B + 1))];
        false -> nil
    end,
    (Addr ++ case Op of
    b -> Tb;
    AlCase_3 when AlCase_3 =:= bcond; AlCase_3 =:= cbz; AlCase_3 =:= cbnz; AlCase_3 =:= tbz; AlCase_3 =:= tbnz -> (Tb ++ Fall);
    br -> Jt;
    AlCase_4 when AlCase_4 =:= ret; AlCase_4 =:= brk -> nil;
    _ -> Fall
end).

%% Blocks of the jump-table arm labels of the function's table metadata `jtbls` (`(xjtbl_* lbl ...)` lists).
% local
% -spec xav_a64_jt_blks(any(), xai_str_int_map(), list()) -> list().
xav_a64_jt_blks(Jtbls, L2b, Acc) ->
    case (not (is_list(Jtbls) andalso Jtbls =/= [])) of
        true -> Acc;
        false ->
            xav_a64_jt_blks(
                al_cdr(Jtbls),
                L2b,
                case al_pairp(al_car(Jtbls)) of
                    true ->
                        xav_list_fold(
                            fun(A, L) -> case maps:is_key(xav_lbl_key(L), L2b) of
                                    true -> al_cons(maps:get(xav_lbl_key(L), L2b, nil), A);
                                    false -> A
                                end end,
                            Acc,
                            al_cdr(al_car(Jtbls))
                        );
                    false -> Acc
                end
            )
    end.

%% One backward pass of the x9 liveness of a function: the blocks from `b` down to 0 joining `live` (a set), returning
%% `(values live changed)`.
% local
% -spec xav_a64_x9_pass(list(), integer(), xai_str_set(), xai_int_set(), boolean()) -> {xai_int_set(), boolean()}.
xav_a64_x9_pass(Cfg, B, Env, Live, Changed) ->
    case (B < 0) of
        true -> {values, Live, Changed};
        false ->
            Imap = al_nth(0, Cfg),
            Bmap = al_nth(1, Cfg),
            Nb = al_nth(2, Cfg),
            L2b = al_nth(3, Cfg),
            Addr = al_nth(4, Cfg),
            Jt = al_nth(5, Cfg),
            Eff = case maps:is_key(B, Live) of
                true -> 3;
                false -> xav_a64_x9_blk_eff(Imap, al_car(al_at(Bmap, B)), al_cdr(al_at(Bmap, B)), Env, nil)
            end,
            On = case (Eff =:= 1) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case (Eff =:= 0) of
                        true ->
                            xav_list_fold(
                                fun(Acc, Sb) -> case Acc of
                                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                        _ ->
                                            maps:is_key(Sb, Live)
                                    end end,
                                nil,
                                xav_a64_x9_succs(Imap, Bmap, B, Nb, L2b, Addr, Jt)
                            );
                        false -> nil
                    end
            end,
            case ((not (Eff =:= 3)) andalso al_truthy(On)) of
                true -> xav_a64_x9_pass(Cfg, al_wrap((B - 1)), Env, al_put(Live, B, true), true);
                false -> xav_a64_x9_pass(Cfg, al_wrap((B - 1)), Env, Live, Changed)
            end
    end.

%% True when the function of `cfg` (xav-a64-x9-cfg) may read the x9 it was entered with on some path (backward passes
%% until no block changes; a pass budget `k` that runs out answers t, fail closed).
% local
% -spec xav_a64_x9_live_in_p(list(), xai_str_set(), xai_int_set(), integer()) -> boolean().
xav_a64_x9_live_in_p(Cfg, Env, Live, K) ->
    {values, Nlive, Ch} = xav_a64_x9_pass(Cfg, al_wrap((al_nth(2, Cfg) - 1)), Env, Live, nil),
    case maps:is_key(0, Nlive) of
        true -> true;
        false -> case (not al_truthy(Ch)) of
            true -> nil;
            false -> case (K > 0) of
                true -> xav_a64_x9_live_in_p(Cfg, Env, Nlive, al_wrap((K - 1)));
                false -> true
            end
        end
    end.

%% Liveness CFG `(imap bmap nb l2b addr jt tgts llbls scl)` of the function entry `fe`, or nil when it is malformed or
%% fails the operand pre-check (xav-a64-verify-fn rejects it then); `tgts` the labels its transfers and `adr-lbl`s name
%% and `scl` the static closure records its `adr-lbl`s name (xav-a64-addr-tgts), and the whole CFG is reused by
%% xav-a64-verify-fn instead of indexing the function twice.
% local
% -spec xav_a64_x9_cfg(any()) -> list().
xav_a64_x9_cfg(Fe) ->
    case (not ((is_list(Fe) andalso Fe =/= []) andalso
        (xav_list_len(Fe) >= 5) andalso
        is_list(al_nth(0, Fe)) andalso
        al_pairp(al_nth(4, Fe)))) of
        true -> nil;
        false ->
            Insts = al_nth(4, Fe),
            Imap = al_apply(vec, Insts),
            N = al_len(Imap),
            case (not (xav_a64_precheck_loop(Imap, 0, N, nil, al_nth(0, Fe)) =:= "")) of
                true -> nil;
                false ->
                    Ix = xav_a64_index_loop(Insts, 0, 0, 0, nil, nil, #{}, #{}),
                    Bmap = al_apply(vec, al_nth(0, Ix)),
                    L2b = al_nth(1, Ix),
                    {values, Addr, Tgts, Scl} = xav_a64_addr_tgts(Imap, 0, N, L2b, al_nth(0, Fe), nil, nil, nil),
                    [
                        Imap,
                        Bmap,
                        al_len(Bmap),
                        L2b,
                        Addr,
                        xav_a64_jt_blks(
                            case (xav_list_len(Fe) >= 6) of
                                true -> al_nth(5, Fe);
                                false -> nil
                            end,
                            L2b,
                            nil
                        ),
                        Tgts,
                        al_nth(2, Ix),
                        lists:reverse(Scl)
                    ]
            end
    end.

%% One walk over `imap[i..n)` (function `fn`): (values addr tgts scl), `addr` the blocks of the local labels that
%% `adr-lbl` / `adr-lbl-add` take the address of (catch handlers, xav-a64-x9-succs), `tgts` the labels other than `fn`
%% that the transfers (b, bl, b.cond, cbz/cbnz, tbz/tbnz) and `adr-lbl`s name: the functions whose x9 summary can change
%% this function's (its callees and rt_tail_guard targets), and the references that give a function a verified caller
%% (xav-a64-env-roots), and `scl` the static closure records (`xclo_*` / `xclo:*`) the `adr-lbl`s name (xav-sclo-roots).
% local
% -spec xav_a64_addr_tgts(list(), integer(), integer(), xai_str_int_map(), string(), list(), list(), list()) -> any().
xav_a64_addr_tgts(Imap, I, N, L2b, Fn, Addr, Tgts, Scl) ->
    case (I >= N) of
        true -> {values, Addr, Tgts, Scl};
        false ->
            Ins = al_at(Imap, I),
            Op = al_car(Ins),
            L = case Op of
                AlCase_1 when AlCase_1 =:= b; AlCase_1 =:= bl -> xav_i1(Ins);
                AlCase_2 when AlCase_2 =:= bcond; AlCase_2 =:= cbz; AlCase_2 =:= cbnz; AlCase_2 =:= 'adr-lbl'; AlCase_2 =:= 'adr-lbl-add' -> xav_i2(Ins);
                AlCase_3 when AlCase_3 =:= tbz; AlCase_3 =:= tbnz -> xav_i3(Ins);
                _ -> nil
            end,
            Adr = ((Op =:= 'adr-lbl') orelse (Op =:= 'adr-lbl-add')),
            xav_a64_addr_tgts(
                Imap,
                al_wrap((I + 1)),
                N,
                L2b,
                Fn,
                case (al_truthy(Adr) andalso maps:is_key(xav_lbl_key(L), L2b)) of
                    true -> al_cons(maps:get(xav_lbl_key(L), L2b, nil), Addr);
                    false -> Addr
                end,
                case (is_list(L) andalso (not (L =:= Fn))) of
                    true -> al_cons(L, Tgts);
                    false -> Tgts
                end,
                case (al_truthy(Adr) andalso is_list(L) andalso (string_find(L, "xclo", 0) >= 0)) of
                    true -> al_cons(L, Scl);
                    false -> Scl
                end
            )
    end.

%% True when some label of `ts` is in `fresh` (the functions the previous round marked).
% local
% -spec xav_a64_any_fresh_p(list(), xai_str_set()) -> boolean().
xav_a64_any_fresh_p(Ts, Fresh) ->
    case (Ts =:= nil orelse Ts =:= []) of
        true -> nil;
        false -> case maps:is_key(al_car(Ts), Fresh) of
            true -> true;
            false -> xav_a64_any_fresh_p(al_cdr(Ts), Fresh)
        end
    end.

%% One round of the inter-procedural x9 summary: mark in `env` (xav-a64-env-fn-p) every function of `cfgs` (`(name . cfg)` pairs)
%% that reads x9 on entry, transfers to such a function included; `(values env added)`. Only the first round (`fresh`
%% nil) evaluates every function: a later one re-evaluates only a function naming one that the previous round added
%% (`fresh`), since nothing else its liveness reads has changed.
% local
% -spec xav_a64_env_round(list(), xai_str_set(), any(), xai_str_set()) -> {xai_str_set(), xai_str_set()}.
xav_a64_env_round(Cfgs, Env, Fresh, Added) ->
    case (Cfgs =:= nil orelse Cfgs =:= []) of
        true -> {values, Env, Added};
        false ->
            Nm = al_car(al_car(Cfgs)),
            Cfg = al_cdr(al_car(Cfgs)),
            case ((Cfg =:= nil orelse Cfg =:= []) orelse
                al_truthy(xav_a64_env_fn_p(Nm, Env)) orelse
                ((not (Fresh =:= nil orelse Fresh =:= [])) andalso
                    (not al_truthy(xav_a64_any_fresh_p(al_nth(6, Cfg), Fresh)))) orelse
                (not al_truthy(xav_a64_x9_live_in_p(Cfg, Env, #{}, al_wrap((al_nth(2, Cfg) + 2)))))) of
                true -> xav_a64_env_round(al_cdr(Cfgs), Env, Fresh, Added);
                false -> xav_a64_env_round(al_cdr(Cfgs), al_put(Env, ("\n" ++ Nm), true), Fresh, al_put(Added, Nm, true))
            end
    end.

%% First round of the inter-procedural x9 summary fused with building the liveness CFGs, so each function's code is
%% walked while it is still cache-hot: (values cfgs env added), `cfgs` the `(name . cfg)` pairs (xav-a64-x9-cfg) of the
%% dump functions `fents`, `env` the function entries with every function found to read x9 on entry marked
%% (xav-a64-env-fn-p, as in xav-a64-env-round), and `added` the functions this round marked.
% -spec xav_a64_env_cfgs(any(), xai_str_set()) -> {list(), xai_str_set(), xai_str_set()}.
xav_a64_env_cfgs(Fents, Env) ->
    xav_a64_env_cfgs_loop(
        case (is_list(Fents) andalso Fents =/= []) of
            true -> Fents;
            false -> nil
        end,
        nil,
        Env,
        #{}
    ).

%% Loop of xav-a64-env-cfgs over the remaining entries `fents`.
% local
% -spec xav_a64_env_cfgs_loop(list(), list(), xai_str_set(), xai_str_set()) -> {list(), xai_str_set(), xai_str_set()}.
xav_a64_env_cfgs_loop(Fents, Cfgs, Env, Added) ->
    case (not (is_list(Fents) andalso Fents =/= [])) of
        true -> {values, Cfgs, Env, Added};
        false ->
            Fe = al_car(Fents),
            Nm = case (is_list(Fe) andalso Fe =/= []) of
                true -> al_car(Fe);
                false -> nil
            end,
            Cfg = xav_a64_x9_cfg(Fe),
            case ((is_list(Cfg) andalso Cfg =/= []) andalso
                is_list(Nm) andalso
                (not al_truthy(xav_a64_env_fn_p(Nm, Env))) andalso
                al_truthy(xav_a64_x9_live_in_p(Cfg, Env, #{}, al_wrap((al_nth(2, Cfg) + 2))))) of
                true ->
                    xav_a64_env_cfgs_loop(
                        al_cdr(Fents),
                        al_cons(al_cons(Nm, Cfg), Cfgs),
                        al_put(Env, ("\n" ++ Nm), true),
                        al_put(Added, Nm, true)
                    );
                false -> xav_a64_env_cfgs_loop(al_cdr(Fents), al_cons(al_cons(Nm, Cfg), Cfgs), Env, Added)
            end
    end.

%% Environment readers of an AArch64 dump with no verified producer (xav-env-ungrounded over the liveness CFGs `cfgs`,
%% whose targets are the labels each function transfers to or takes the address of; `env` the x9 readers of
%% xav-a64-env-fix-rounds), value t, plus the functions whose `adr-lbl` / `adr-lbl-add` name a refused static closure
%% record (xav-sclo-roots over each CFG's `scl`, value its diagnostic), as on x86-64.
% -spec xav_a64_env_roots(list(), xai_str_set(), boolean()) -> map().
xav_a64_env_roots(Cfgs, Env, StrictP) ->
    Adjl = xav_list_fold(
        fun(Acc, C) -> al_cons(al_cons(al_car(C), case al_pairp(al_cdr(C)) of
            true -> al_nth(6, al_cdr(C));
            false -> nil
        end), Acc) end,
        nil,
        Cfgs
    ),
    Refs = xav_list_fold(
        fun(Acc_1, C_1) -> case (al_pairp(al_cdr(C_1)) andalso al_pairp(al_nth(8, al_cdr(C_1)))) of
                true -> al_cons(al_cons(al_car(C_1), al_nth(8, al_cdr(C_1))), Acc_1);
                false -> Acc_1
            end end,
        nil,
        Cfgs
    ),
    Readers = xav_list_fold(
        fun(Acc_2, C_2) -> case al_truthy(xav_a64_env_fn_p(al_car(C_2), Env)) of
                true -> al_put(Acc_2, al_car(C_2), true);
                false -> Acc_2
            end end,
        #{},
        Cfgs
    ),
    xav_sclo_roots(Refs, nil, Env, Readers, "x9", StrictP, xav_env_ungrounded(Adjl, Readers)).

%% Function entries `env` marked (xav-a64-env-fn-p) for each function of `cfgs` that reads x9 (its closure
%% environment) on entry, a least fixed point over direct and tail transfers: after the first round (xav-a64-env-cfgs),
%% iterate xav-a64-env-round from the functions `fresh` the previous round added until a round adds none or `k` rounds
%% ran. A function that loads through or computes from its entry x9 is found in the first round; a summary that has not
%% converged can only miss functions that merely forward x9 to a reader, whose own forwarding transfer then fails
%% xav-a64-sink-err, so it never accepts more.
% -spec xav_a64_env_fix_rounds(list(), xai_str_set(), any(), integer()) -> xai_str_set().
xav_a64_env_fix_rounds(Cfgs, Env, Fresh, K) ->
    {values, Env2, Added} = xav_a64_env_round(Cfgs, Env, Fresh, #{}),
    case ((al_len(Added) > 0) andalso (K > 0)) of
        true -> xav_a64_env_fix_rounds(Cfgs, Env2, Added, al_wrap((K - 1)));
        false -> Env2
    end.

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

