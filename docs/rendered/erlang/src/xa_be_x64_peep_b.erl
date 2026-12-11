% [Alien pure view (erlang) | 92 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_be_x64_peep_arm_11_12/14, xa_be_x64_peep_run/9, xa_be_x64_fn_has_jtbl_or_fp_p/5, xa_be_x64_blk_has_fp_get_p/3, xa_be_x64_peep_collect_data_lbls/3, xa_be_x64_collect_blk_arities/5, xa_be_x64_collect_fn_arities/5, xa_be_x64_parcopy_fpo/1, xa_be_x64_resolve_parcopy_fr/2, xa_be_x64_pp_ext_pass/1, xa_be_x64_framed_raw_opt/2, xa_be_x64_lv_fold_add_sib/4, xa_be_x64_lv_fold_shl_add/4, xa_be_x64_lv_fold_leasib/3, xa_be_x64_lv_shl_cmp_chain/9, xa_be_x64_peep_cold_clobs/3, xa_be_x64_peep_kill_mask/3, xa_be_x64_trap_call_only_p/1, xa_be_x64_peep_keep_call_trap/2]).

%% `(11 d k)` / `(12 d k)` add-ri/sub-ri arm.
xa_be_x64_peep_arm_11_12(Ins, Op, R1, RefM, SafeSlotMin, HasJtblP, CopyM, AndM, SlotM, ConstM, LastFlags, BackM, EdgeCm, Acc) ->
    D = al_car(al_cdr(Ins)),
    DRoot = case ((CopyM =:= nil orelse CopyM =:= []) orelse (D =:= 4) orelse (D =:= 5)) of
        true -> D;
        false -> xa_be_x64_peep_copy_root(D, CopyM, 4)
    end,
    Disp0 = case (Op =:= 11) of
        true -> al_nth(2, Ins);
        false -> al_wrap((0 - al_nth(2, Ins)))
    end,
    case ((not (D =:= 4)) andalso
        (not (D =:= 5)) andalso
        (is_list(R1) andalso R1 =/= []) andalso
        ((al_car(al_car(R1)) =:= 11) orelse (al_car(al_car(R1)) =:= 12)) andalso
        (al_nth(1, al_car(R1)) =:= D) andalso
        al_truthy(begin
            Op1 = al_car(al_car(R1)),
            D2 = case (Op1 =:= 11) of
                true -> al_nth(2, al_car(R1));
                false -> al_wrap((0 - al_nth(2, al_car(R1))))
            end,
            Delta = al_wrap((Disp0 + D2)),
            case (Delta >= -2147483647) of
                true ->
                    case (Delta =< 2147483647) of
                        true ->
                            xa_be_x64_peep_flags_dead_next_p(al_cdr(R1), al_cdr(RefM), 8);
                        false -> nil
                    end;
                false -> nil
            end
        end)) of
        true -> Op1_1 = al_car(al_car(R1)),
        D2_1 = case (Op1_1 =:= 11) of
            true -> al_nth(2, al_car(R1));
            false -> al_wrap((0 - al_nth(2, al_car(R1))))
        end,
        Delta_1 = al_wrap((Disp0 + D2_1)),
        case (Delta_1 =:= 0) of
            true ->
                xa_be_x64_peep_run_ex(
                    al_cdr(R1),
                    RefM,
                    SafeSlotMin,
                    HasJtblP,
                    CopyM,
                    AndM,
                    SlotM,
                    ConstM,
                    nil,
                    BackM,
                    EdgeCm,
                    Acc
                );
            false ->
                Folded = case (Delta_1 > 0) of
                    true -> [11, D, Delta_1];
                    false -> [12, D, al_wrap((0 - Delta_1))]
                end,
                xa_be_x64_peep_run_ex(
                    al_cons(Folded, al_cdr(R1)),
                    RefM,
                    SafeSlotMin,
                    HasJtblP,
                    CopyM,
                    AndM,
                    SlotM,
                    ConstM,
                    nil,
                    BackM,
                    EdgeCm,
                    Acc
                )
        end;
        false -> case ((not (DRoot =:= D)) andalso
            (not (DRoot =:= 4)) andalso
            (not (DRoot =:= 5)) andalso
            (not (Disp0 =:= 0)) andalso
            al_truthy(xa_be_x64_i32_fits(Disp0)) andalso
            al_truthy(xa_be_x64_peep_flags_dead_next_p(R1, al_cdr(RefM), 8))) of
            true -> CmPost = case (CopyM =:= nil orelse CopyM =:= []) of
                true -> nil;
                false -> xa_be_x64_peep_al_del_copy(D, CopyM, nil)
            end,
            xa_be_x64_peep_run_ex(
                al_cons([14, D, DRoot, Disp0], R1),
                RefM,
                SafeSlotMin,
                HasJtblP,
                CmPost,
                AndM,
                SlotM,
                ConstM,
                LastFlags,
                BackM,
                EdgeCm,
                Acc
            );
            false -> Cm1 = case (CopyM =:= nil orelse CopyM =:= []) of
                true -> nil;
                false -> xa_be_x64_peep_al_del_copy(D, CopyM, nil)
            end,
            Am1 = case (AndM =:= nil orelse AndM =:= []) of
                true -> nil;
                false -> xa_be_x64_peep_al_del_and(D, AndM, nil)
            end,
            Sm1 = xa_be_x64_peep_al_xfer_slot_reg(D, CopyM, SlotM),
            Km1 = case (ConstM =:= nil orelse ConstM =:= []) of
                true -> nil;
                false -> xa_be_x64_peep_al_del_const(D, ConstM, nil)
            end,
            xa_be_x64_peep_run_ex(
                R1,
                RefM,
                SafeSlotMin,
                HasJtblP,
                Cm1,
                Am1,
                Sm1,
                Km1,
                nil,
                BackM,
                EdgeCm,
                al_cons(Ins, Acc)
            )
        end
    end.

%% Backwards-compatible 9-argument entry point for direct selftests and callers without an initial `const-m`.
xa_be_x64_peep_run(Xs, RefM, SafeSlotMin, HasJtblP, CopyM, AndM, SlotM, LastFlags, Acc) ->
    xa_be_x64_peep_run_ex(
        Xs,
        RefM,
        SafeSlotMin,
        HasJtblP,
        CopyM,
        AndM,
        SlotM,
        nil,
        LastFlags,
        nil,
        nil,
        Acc
    ).

%% Scan all blocks of an AIR function and return `(has-switch-p . has-fp-get-p)` for peephole safety bounds.
xa_be_x64_fn_has_jtbl_or_fp_p(Blks, I, N, HasSw, HasFp) ->
    case (I >= N) of
        true -> al_cons(HasSw, HasFp);
        false ->
            Blk = xa_air_v_blk_at(Blks, I),
            Tm = xa_air_blk_term(Blk),
            Sw1 = case HasSw of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    ((not (Tm =:= nil orelse Tm =:= [])) andalso (al_str(xa_air_term_op(Tm)) =:= "switch"))
            end,
            Fp1 = case HasFp of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    xa_be_x64_blk_has_fp_get_p(xa_air_blk_insts(Blk), 0, xa_air_v_ninsts(xa_air_blk_insts(Blk)))
            end,
            xa_be_x64_fn_has_jtbl_or_fp_p(Blks, al_wrap((I + 1)), N, Sw1, Fp1)
    end.

%% Return true if any instruction in a block is `l.fp.get`, which may alias stack slots via raw frame pointers.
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

%% Collect `(47 lbl)` data-table relocation labels appended between `d-old` and `d-new` into `ref-m`.
xa_be_x64_peep_collect_data_lbls(DNew, DOld, RefM) ->
    case ((DNew =:= nil orelse DNew =:= []) orelse (DNew =:= DOld)) of
        true -> RefM;
        false ->
            It = al_car(DNew),
            case ((is_list(It) andalso It =/= []) andalso (al_car(It) =:= 47)) of
                true ->
                    L = al_nth(1, It),
                    xa_be_x64_peep_collect_data_lbls(
                        al_cdr(DNew),
                        DOld,
                        case maps:is_key(L, RefM) of
                            true -> RefM;
                            false -> al_put(RefM, L, true)
                        end
                    );
                false -> xa_be_x64_peep_collect_data_lbls(al_cdr(DNew), DOld, RefM)
            end
    end.

%% Scan a block's instructions for direct user calls and record `flbl -> declared-arity` (0..5) in `m`.
xa_be_x64_collect_blk_arities(Insts, I, N, FnLblMap, M) ->
    case (I >= N) of
        true -> M;
        false ->
            Ins = xa_air_v_inst_at(Insts, I),
            Op0 = xa_air_inst_op(Ins),
            Op = case is_list(Op0) of
                true -> Op0;
                false -> case is_atom(Op0) of
                    true -> al_str(Op0);
                    false -> al_str(Op0)
                end
            end,
            case ((al_len(Op) > 0) andalso
                (al_at(Op, 0) =:= 99) andalso
                ((Op =:= "call") orelse (Op =:= "call.u"))) of
                true ->
                    Cname = xa_air_v_callee_name(xa_air_inst_args(Ins)),
                    H = case ((Cname =:= nil orelse Cname =:= []) orelse (FnLblMap =:= nil orelse FnLblMap =:= [])) of
                        true -> nil;
                        false -> maps:get(Cname, FnLblMap, nil)
                    end,
                    case ((not (H =:= nil orelse H =:= [])) andalso
                        is_number(al_nth(2, H)) andalso
                        (al_nth(2, H) >= 0) andalso
                        (al_nth(2, H) =< 5)) of
                        true ->
                            xa_be_x64_collect_blk_arities(
                                Insts,
                                al_wrap((I + 1)),
                                N,
                                FnLblMap,
                                al_put(M, al_nth(0, H), al_nth(2, H))
                            );
                        false -> xa_be_x64_collect_blk_arities(Insts, al_wrap((I + 1)), N, FnLblMap, M)
                    end;
                false -> xa_be_x64_collect_blk_arities(Insts, al_wrap((I + 1)), N, FnLblMap, M)
            end
    end.

%% Collect declared fixed arities (0..5) of direct user callees/tailcallees referenced by one function.
xa_be_x64_collect_fn_arities(Blks, I, N, FnLblMap, M) ->
    case ((I >= N) orelse (FnLblMap =:= nil orelse FnLblMap =:= [])) of
        true -> M;
        false ->
            Blk = xa_air_v_blk_at(Blks, I),
            Insts = xa_air_blk_insts(Blk),
            M1 = xa_be_x64_collect_blk_arities(Insts, 0, xa_air_v_ninsts(Insts), FnLblMap, M),
            Tm = xa_air_blk_term(Blk),
            case (Tm =:= nil orelse Tm =:= []) of
                true -> xa_be_x64_collect_fn_arities(Blks, al_wrap((I + 1)), N, FnLblMap, M1);
                false ->
                    Top0 = xa_air_term_op(Tm),
                    Top = case is_list(Top0) of
                        true -> Top0;
                        false -> case is_atom(Top0) of
                            true -> al_str(Top0);
                            false -> al_str(Top0)
                        end
                    end,
                    case ((al_len(Top) > 0) andalso
                        (al_at(Top, 0) =:= 116) andalso
                        ((Top =:= "tailcall") orelse (Top =:= "tailcall.u"))) of
                        true ->
                            Cname = xa_air_v_callee_name(xa_air_term_args(Tm)),
                            H = case (Cname =:= nil orelse Cname =:= []) of
                                true -> nil;
                                false -> maps:get(Cname, FnLblMap, nil)
                            end,
                            case ((not (H =:= nil orelse H =:= [])) andalso
                                is_number(al_nth(2, H)) andalso
                                (al_nth(2, H) >= 0) andalso
                                (al_nth(2, H) =< 5)) of
                                true ->
                                    xa_be_x64_collect_fn_arities(
                                        Blks,
                                        al_wrap((I + 1)),
                                        N,
                                        FnLblMap,
                                        al_put(M1, al_nth(0, H), al_nth(2, H))
                                    );
                                false -> xa_be_x64_collect_fn_arities(Blks, al_wrap((I + 1)), N, FnLblMap, M1)
                            end;
                        false -> xa_be_x64_collect_fn_arities(Blks, al_wrap((I + 1)), N, FnLblMap, M1)
                    end
            end
    end.

%% Frame facts `fr` for xa-air-ra-resolve-parcopy-fp: nil when the function has SIMD values (their 16-byte XMM moves
%% go through the frame scratch), else `(list "xmm15")` when the RA target reserves the free FP scratch `xmm15` (SysV
%% and Android x86-64), or `(list nil)` (Win64, where `xmm15` is callee-saved and only `r11` may break FP cycles).
xa_be_x64_parcopy_fpo(Fr) ->
    case al_truthy(xa_be_x64_fr_has_simd(Fr)) of
        true -> nil;
        false -> case al_truthy(xa_be_x64_xmm_free_p(Fr, 15)) of
            true -> ["xmm15"];
            false -> [nil]
        end
    end.

%% Resolves the x86-64 parallel copy `pairs` of a call, entry, result or syscall setup with the frame facts of `fr`, so
%% its cycles break through registers instead of frame scratch slots (xa-air-ra-resolve-parcopy-fp).
xa_be_x64_resolve_parcopy_fr(Pairs, Fr) ->
    xa_air_ra_resolve_parcopy_fp(Pairs, "r11", xa_be_x64_parcopy_fpo(Fr)).

%% Count all references (branches, jumps, calls, RIP-relative loads/stores, jump-table `.quad`) to each label.
% local
xa_be_x64_ext_lbl_refs(Xs, M) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> M;
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            case ((Op =:= 5) orelse (Op =:= 6) orelse (Op =:= 15) orelse (Op =:= 16) orelse (Op =:= 180)) of
                true -> L = al_nth(2, Ins),
                xa_be_x64_ext_lbl_refs(
                    al_cdr(Xs),
                    al_put(M, L, al_wrap((case maps:is_key(L, M) of
                        true -> maps:get(L, M, nil);
                        false -> 0
                    end + 1)))
                );
                false -> case ((Op =:= 7) orelse (Op =:= 8) orelse (Op =:= 9) orelse (Op =:= 17) orelse (Op =:= 47)) of
                    true -> L_1 = al_nth(1, Ins),
                    xa_be_x64_ext_lbl_refs(
                        al_cdr(Xs),
                        al_put(M, L_1, al_wrap((case maps:is_key(L_1, M) of
                            true -> maps:get(L_1, M, nil);
                            false -> 0
                        end + 1)))
                    );
                    false -> xa_be_x64_ext_lbl_refs(al_cdr(Xs), M)
                end
            end
    end.

%% True when `xs` contains an indirect register jump (`op 60` `jmp-r`), so CFG/label passes fail closed.
% local
xa_be_x64_ext_has_indirect_p(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case (al_car(al_car(Xs)) =:= 60) of
            true -> true;
            false -> xa_be_x64_ext_has_indirect_p(al_cdr(Xs))
        end
    end.

%% Convert unsigned 16-bit constant `k` (`0..65535`) to its sign-extended 64-bit value.
% local
xa_be_x64_ext_sext16(K) ->
    case (K >= 32768) of
        true -> (K - 65536);
        false -> K
    end.

%% True when `ins` is a straight-line op that neither reads nor writes GPR `r` (safe inside a u16-skip prefix).
% local
xa_be_x64_ext_indep_ins_p(Ins, R) ->
    Op = al_car(Ins),
    case ((Op =:= 51) orelse (Op =:= 191)) of
        true -> true;
        false -> case ((Op =:= 1) orelse
            (Op =:= 2) orelse
            (Op =:= 14) orelse
            (Op =:= 22) orelse
            (Op =:= 26) orelse
            (Op =:= 28) orelse
            (Op =:= 38) orelse
            (Op =:= 135) orelse
            (Op =:= 143) orelse
            (Op =:= 245)) of
            true -> ((not (al_car(al_cdr(Ins)) =:= R)) andalso (not (al_nth(2, Ins) =:= R)));
            false -> case ((Op =:= 4) orelse (Op =:= 10) orelse (Op =:= 31) orelse (Op =:= 141)) of
                true -> (not (al_car(al_cdr(Ins)) =:= R));
                false -> case (Op =:= 140) of
                    true -> (not (al_nth(2, Ins) =:= R));
                    false -> nil
                end
            end
        end
    end.

%% Skip an `r`-independent prefix before `(10 r K)` allowing forward join labels `(0 L)` whose every reference in
%% `lrc-m` originates inside the skipped prefix (zero external predecessors). Returns `(cons rev-prefix tail)` or nil.
% local
% -spec xa_be_x64_ext_skip_u16(any(), any(), any(), any(), any(), any(), integer(), any()) -> any().
xa_be_x64_ext_skip_u16(R, Xs, LtM, LrcM, InM, PendM, Fuel, Acc) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse (Fuel =< 0)) of
        true -> nil;
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            case ((Op =:= 10) andalso (al_car(al_cdr(Ins)) =:= R)) of
                true -> case (al_len(PendM) =:= 0) of
                    true -> al_cons(Acc, Xs);
                    false -> nil
                end;
                false -> case (Op =:= 0) of
                    true -> L = al_nth(1, Ins),
                    case (maps:is_key(L, InM) andalso
                        (maps:get(L, InM, nil) =:= case maps:is_key(L, LrcM) of
                            true -> maps:get(L, LrcM, nil);
                            false -> 0
                        end)) of
                        true ->
                            xa_be_x64_ext_skip_u16(
                                R,
                                al_cdr(Xs),
                                LtM,
                                LrcM,
                                InM,
                                case maps:is_key(L, PendM) of
                                    true -> maps:remove(L, PendM);
                                    false -> PendM
                                end,
                                al_wrap((Fuel - 1)),
                                al_cons(Ins, Acc)
                            );
                        false -> nil
                    end;
                    false -> case ((Op =:= 5) orelse (Op =:= 6)) of
                        true -> L_1 = al_nth(2, Ins),
                        In1 = al_put(InM, L_1, al_wrap((case maps:is_key(L_1, InM) of
    true -> maps:get(L_1, InM, nil);
    false -> 0
end + 1))),
                        DeadP = xa_be_x64_pp_dead_at_tgt_p(R, L_1, LtM, true),
                        P1 = case al_truthy(DeadP) of
                            true -> PendM;
                            false -> al_put(PendM, L_1, true)
                        end,
                        xa_be_x64_ext_skip_u16(R, al_cdr(Xs), LtM, LrcM, In1, P1, al_wrap((Fuel - 1)), al_cons(Ins, Acc));
                        false -> case al_truthy(xa_be_x64_ext_indep_ins_p(Ins, R)) of
                            true -> xa_be_x64_ext_skip_u16(R, al_cdr(Xs), LtM, LrcM, InM, PendM, al_wrap((Fuel - 1)), al_cons(Ins, Acc));
                            false -> nil
                        end
                    end
                end
            end
    end.

%% Fold `(143 r b d) (31 r 65535)` across an internal-only join prefix into signed 16-bit equality `cmp`s.
% local
xa_be_x64_ext_try_u16_join(Ins, R1, LtM, LrcM) ->
    R = al_car(al_cdr(Ins)),
    case ((R =:= 4) orelse
        (R =:= 5) orelse
        (R1 =:= nil orelse R1 =:= []) orelse
        (not (al_car(al_car(R1)) =:= 31)) orelse
        (not (al_car(al_cdr(al_car(R1))) =:= R)) orelse
        (not (al_nth(2, al_car(R1)) =:= 65535)) orelse
        al_null(al_cdr(R1)) orelse
        (not al_truthy(xa_be_x64_pp_flags_dead_p(al_cdr(R1), 16)))) of
        true -> nil;
        false ->
            Sk = xa_be_x64_ext_skip_u16(R, al_cdr(R1), LtM, LrcM, #{}, #{}, 28, nil),
            case (Sk =:= nil orelse Sk =:= []) of
                true -> nil;
                false ->
                    PreRev = al_car(Sk),
                    C2 = al_cdr(Sk),
                    Ci = al_car(C2),
                    case (not ((al_car(Ci) =:= 10) andalso
                        (al_car(al_cdr(Ci)) =:= R) andalso
                        is_number(al_nth(2, Ci)) andalso
                        (al_nth(2, Ci) >= 0) andalso
                        (al_nth(2, Ci) =< 65535) andalso
                        al_pairp(al_cdr(C2)) andalso
                        ((al_car(al_car(al_cdr(C2))) =:= 5) orelse (al_car(al_car(al_cdr(C2))) =:= 6)) andalso
                        ((al_car(al_cdr(al_car(al_cdr(C2)))) =:= "e") orelse
                            (al_car(al_cdr(al_car(al_cdr(C2)))) =:= "ne")) andalso
                        al_truthy(xa_be_x64_pp_dead_at_tgt_p(R, al_nth(2, al_car(al_cdr(C2))), LtM, true)) andalso
                        al_truthy(xa_be_x64_pp_flags_dead_p(maps:get(al_nth(2, al_car(al_cdr(C2))), LtM, nil), 16)))) of
                        true -> nil;
                        false ->
                            Sk1 = xa_be_x64_ext_sext16(al_nth(2, Ci)),
                            J1 = al_car(al_cdr(C2)),
                            R3 = al_cdr(al_cdr(C2)),
                            Mid = xa_append_fast(PreRev, [Ins]),
                            case (al_truthy(xa_be_x64_pp_overwrites_soon_p(R, R3, LtM, 12)) andalso
                                al_truthy(xa_be_x64_pp_flags_dead_p(R3, 16))) of
                                true -> al_cons([J1 | al_cons([10, R, Sk1], Mid)], R3);
                                false -> case ((is_list(R3) andalso R3 =/= []) andalso
                                    (al_car(al_car(R3)) =:= 10) andalso
                                    (al_car(al_cdr(al_car(R3))) =:= R) andalso
                                    is_number(al_nth(2, al_car(R3))) andalso
                                    (al_nth(2, al_car(R3)) >= 0) andalso
                                    (al_nth(2, al_car(R3)) =< 65535) andalso
                                    al_pairp(al_cdr(R3)) andalso
                                    ((al_car(al_car(al_cdr(R3))) =:= 5) orelse (al_car(al_car(al_cdr(R3))) =:= 6)) andalso
                                    ((al_car(al_cdr(al_car(al_cdr(R3)))) =:= "e") orelse
                                        (al_car(al_cdr(al_car(al_cdr(R3)))) =:= "ne")) andalso
                                    al_truthy(xa_be_x64_pp_dead_at_tgt_p(R, al_nth(2, al_car(al_cdr(R3))), LtM, true)) andalso
                                    al_truthy(xa_be_x64_pp_flags_dead_p(maps:get(al_nth(2, al_car(al_cdr(R3))), LtM, nil), 16)) andalso
                                    al_truthy(xa_be_x64_pp_flags_dead_p(al_cdr(al_cdr(R3)), 16)) andalso
                                    al_truthy(xa_be_x64_pp_overwrites_soon_p(R, al_cdr(al_cdr(R3)), LtM, 16))) of
                                    true -> al_cons([al_car(al_cdr(R3)) | [[10, R, xa_be_x64_ext_sext16(al_nth(2, al_car(R3)))] | [J1 | al_cons([10, R, Sk1], Mid)]]], al_cdr(al_cdr(R3)));
                                    false -> nil
                                end
                            end
                    end
            end
    end.

%% Scan from `(143 r1 b1 d1) (31 r1 65535)` to a matching `(143 r2 b2 d2) (31 r2 65535) (22 r1/r2) (jcc e/ne)`
%% rewriting any intermediate `(10 r1 K) (140 e/ne t)` to signed `sext16(K)` and dropping both `and 0xffff` masks.
% local
% -spec xa_be_x64_ext_scan_u16_pair(any(), any(), any(), integer(), any()) -> any().
xa_be_x64_ext_scan_u16_pair(R1, Xs, LtM, Fuel, Acc) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse (Fuel =< 0)) of
        true -> nil;
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            Rest = al_cdr(Xs),
            case ((Op =:= 143) andalso
                (not (al_car(al_cdr(Ins)) =:= R1)) andalso
                (not (al_car(al_cdr(Ins)) =:= 4)) andalso
                (not (al_car(al_cdr(Ins)) =:= 5)) andalso
                (not (al_nth(2, Ins) =:= R1)) andalso
                (is_list(Rest) andalso Rest =/= []) andalso
                (al_car(al_car(Rest)) =:= 31) andalso
                (al_car(al_cdr(al_car(Rest))) =:= al_car(al_cdr(Ins))) andalso
                (al_nth(2, al_car(Rest)) =:= 65535) andalso
                al_pairp(al_cdr(Rest)) andalso
                (al_car(al_car(al_cdr(Rest))) =:= 22) andalso
                al_pairp(al_cdr(al_cdr(Rest))) andalso
                ((al_car(al_car(al_cdr(al_cdr(Rest)))) =:= 5) orelse
                    (al_car(al_car(al_cdr(al_cdr(Rest)))) =:= 6)) andalso
                ((al_car(al_cdr(al_car(al_cdr(al_cdr(Rest))))) =:= "e") orelse
                    (al_car(al_cdr(al_car(al_cdr(al_cdr(Rest))))) =:= "ne"))) of
                true -> R2 = al_car(al_cdr(Ins)),
                Cmpi = al_car(al_cdr(Rest)),
                Jcc = al_car(al_cdr(al_cdr(Rest))),
                Tail = al_cdr(al_cdr(al_cdr(Rest))),
                Ca = al_car(al_cdr(Cmpi)),
                Cb = al_nth(2, Cmpi),
                case ((((Ca =:= R1) andalso (Cb =:= R2)) orelse ((Ca =:= R2) andalso (Cb =:= R1))) andalso
                    al_truthy(xa_be_x64_pp_flags_dead_p(Tail, 16)) andalso
                    al_truthy(xa_be_x64_pp_flags_dead_p(maps:get(al_nth(2, Jcc), LtM, nil), 16)) andalso
                    al_truthy(xa_be_x64_pp_dead_at_tgt_p(R1, al_nth(2, Jcc), LtM, true)) andalso
                    al_truthy(xa_be_x64_pp_dead_at_tgt_p(R2, al_nth(2, Jcc), LtM, true)) andalso
                    al_truthy(xa_be_x64_pp_overwrites_soon_p(R1, Tail, LtM, 16)) andalso
                    al_truthy(xa_be_x64_pp_overwrites_soon_p(R2, Tail, LtM, 16))) of
                    true -> al_cons([Jcc | [Cmpi | al_cons(Ins, Acc)]], Tail);
                    false -> nil
                end;
                false -> case ((Op =:= 10) andalso
                    (al_car(al_cdr(Ins)) =:= R1) andalso
                    is_number(al_nth(2, Ins)) andalso
                    (al_nth(2, Ins) >= 0) andalso
                    (al_nth(2, Ins) =< 65535) andalso
                    (is_list(Rest) andalso Rest =/= []) andalso
                    (al_car(al_car(Rest)) =:= 140) andalso
                    ((al_car(al_cdr(al_car(Rest))) =:= "e") orelse (al_car(al_cdr(al_car(Rest))) =:= "ne")) andalso
                    (not (al_nth(2, al_car(Rest)) =:= R1)) andalso
                    al_truthy(xa_be_x64_pp_flags_dead_p(al_cdr(Rest), 16))) of
                    true -> xa_be_x64_ext_scan_u16_pair(
                        R1,
                        al_cdr(Rest),
                        LtM,
                        al_wrap((Fuel - 2)),
                        [al_car(Rest) | al_cons([10, R1, xa_be_x64_ext_sext16(al_nth(2, Ins))], Acc)]
                    );
                    false -> case (((Op =:= 5) orelse (Op =:= 6)) andalso
                        al_truthy(xa_be_x64_pp_dead_at_tgt_p(R1, al_nth(2, Ins), LtM, true))) of
                        true -> xa_be_x64_ext_scan_u16_pair(R1, Rest, LtM, al_wrap((Fuel - 1)), al_cons(Ins, Acc));
                        false -> case al_truthy(xa_be_x64_ext_indep_ins_p(Ins, R1)) of
                            true -> xa_be_x64_ext_scan_u16_pair(R1, Rest, LtM, al_wrap((Fuel - 1)), al_cons(Ins, Acc));
                            false -> nil
                        end
                    end
                end
            end
    end.

%% Try folding paired `movswq + and 65535` equality comparisons (`r1 == r2`) without either 65535 mask.
% local
xa_be_x64_ext_try_u16_pair(Ins, R1, LtM) ->
    R = al_car(al_cdr(Ins)),
    case ((R =:= 4) orelse
        (R =:= 5) orelse
        (R1 =:= nil orelse R1 =:= []) orelse
        (not (al_car(al_car(R1)) =:= 31)) orelse
        (not (al_car(al_cdr(al_car(R1))) =:= R)) orelse
        (not (al_nth(2, al_car(R1)) =:= 65535)) orelse
        al_null(al_cdr(R1)) orelse
        (not al_truthy(xa_be_x64_pp_flags_dead_p(al_cdr(R1), 16)))) of
        true -> nil;
        false -> xa_be_x64_ext_scan_u16_pair(R, al_cdr(R1), LtM, 24, [Ins])
    end.

%% Fold `(148 tmp b i 0 d0)` (`lea [b+i+d0]`) into indexed 64-bit/8-bit load/store `(187/188/40/41)` when `tmp` dies.
% local
xa_be_x64_ext_try_lea_mem(Ins, R1, LtM) ->
    case ((R1 =:= nil orelse R1 =:= []) orelse (not (al_nth(4, Ins) =:= 0))) of
        true -> nil;
        false ->
            Tmp = al_nth(1, Ins),
            B = al_nth(2, Ins),
            Ix = al_nth(3, Ins),
            D0 = al_nth(5, Ins),
            I1 = al_car(R1),
            Op1 = al_car(I1),
            R2 = al_cdr(R1),
            case ((Tmp =:= 4) orelse (Tmp =:= 5) orelse (Ix =:= 4)) of
                true -> nil;
                false -> case ((Op1 =:= 38) andalso
                    (al_nth(2, I1) =:= Tmp) andalso
                    (not (Tmp =:= B)) andalso
                    (not (Tmp =:= Ix)) andalso
                    (not (al_car(al_cdr(I1)) =:= Tmp)) andalso
                    (not (al_car(al_cdr(I1)) =:= B)) andalso
                    (not (al_car(al_cdr(I1)) =:= Ix)) andalso
                    (is_list(R2) andalso R2 =/= []) andalso
                    (al_car(al_car(R2)) =:= 34) andalso
                    (al_car(al_cdr(al_car(R2))) =:= al_car(al_cdr(I1))) andalso
                    al_pairp(al_cdr(R2)) andalso
                    (al_car(al_car(al_cdr(R2))) =:= 38) andalso
                    (al_car(al_cdr(al_car(al_cdr(R2)))) =:= Tmp) andalso
                    (al_nth(2, al_car(al_cdr(R2))) =:= Tmp) andalso
                    al_truthy(xa_be_x64_i32_fits((D0 + al_nth(3, I1)))) andalso
                    al_truthy(xa_be_x64_i32_fits((D0 + al_nth(3, al_car(al_cdr(R2)))))) andalso
                    (not ((B =:= 5) andalso
                        (((D0 + al_nth(3, I1)) < 0) orelse ((D0 + al_nth(3, al_car(al_cdr(R2)))) < 0))))) of
                    true -> al_cons([
    [40, Tmp, B, Ix, (D0 + al_nth(3, al_car(al_cdr(R2))))],
    al_car(R2),
    [40, al_car(al_cdr(I1)), B, Ix, (D0 + al_nth(3, I1))]
], al_cdr(al_cdr(R2)));
                    false -> case (((Op1 =:= 2) orelse (Op1 =:= 38)) andalso
                        (al_nth(2, I1) =:= Tmp) andalso
                        al_truthy(xa_be_x64_i32_fits((D0 + al_nth(3, I1)))) andalso
                        (not ((B =:= 5) andalso ((D0 + al_nth(3, I1)) < 0))) andalso
                        ((al_car(al_cdr(I1)) =:= Tmp) orelse
                            al_truthy(xa_be_x64_pp_overwrites_soon_p(Tmp, R2, LtM, 12)))) of
                        true -> al_cons([
    [
        case (Op1 =:= 2) of
            true -> 187;
            false -> 40
        end,
        al_car(al_cdr(I1)),
        B,
        Ix,
        (D0 + al_nth(3, I1))
    ]
], R2);
                        false -> case (((Op1 =:= 3) orelse (Op1 =:= 39)) andalso
                            (al_nth(1, I1) =:= Tmp) andalso
                            (not (al_nth(3, I1) =:= Tmp)) andalso
                            al_truthy(xa_be_x64_i32_fits((D0 + al_nth(2, I1)))) andalso
                            (not ((B =:= 5) andalso ((D0 + al_nth(2, I1)) < 0))) andalso
                            al_truthy(xa_be_x64_pp_overwrites_soon_p(Tmp, R2, LtM, 12))) of
                            true -> al_cons([
    [
        case (Op1 =:= 3) of
            true -> 188;
            false -> 41
        end,
        B,
        Ix,
        al_nth(3, I1),
        (D0 + al_nth(2, I1))
    ]
], R2);
                            false -> nil
                        end
                    end
                end
            end
    end.

%% Linear pass for extended u16-mask elision and `lea` + indexed load/store folding.
% local
xa_be_x64_ext_u16_lea_loop(Xs, LtM, LrcM, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            R1 = al_cdr(Xs),
            case ((Op =:= 143) andalso (not al_null(xa_be_x64_ext_try_u16_join(Ins, R1, LtM, LrcM)))) of
                true -> M = xa_be_x64_ext_try_u16_join(Ins, R1, LtM, LrcM),
                xa_be_x64_ext_u16_lea_loop(al_cdr(M), LtM, LrcM, (al_car(M) ++ Acc));
                false -> case ((Op =:= 148) andalso (not al_null(xa_be_x64_ext_try_lea_mem(Ins, R1, LtM)))) of
                    true -> M_1 = xa_be_x64_ext_try_lea_mem(Ins, R1, LtM),
                    xa_be_x64_ext_u16_lea_loop(al_cdr(M_1), LtM, LrcM, (al_car(M_1) ++ Acc));
                    false -> xa_be_x64_ext_u16_lea_loop(R1, LtM, LrcM, al_cons(Ins, Acc))
                end
            end
    end.

%% Second linear pass for paired `movswq + and 65535` equality comparisons (after internal-join u16 folding).
% local
xa_be_x64_ext_u16_pair_loop(Xs, LtM, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            R1 = al_cdr(Xs),
            case ((Op =:= 143) andalso (not al_null(xa_be_x64_ext_try_u16_pair(Ins, R1, LtM)))) of
                true ->
                    M = xa_be_x64_ext_try_u16_pair(Ins, R1, LtM),
                    xa_be_x64_ext_u16_pair_loop(al_cdr(M), LtM, (al_car(M) ++ Acc));
                false -> xa_be_x64_ext_u16_pair_loop(R1, LtM, al_cons(Ins, Acc))
            end
    end.

%% Bitmask of GPRs overwritten by `ins` (65535 for calls/unknown ops so range facts stay conservative).
% local
xa_be_x64_ext_def_mask(Ins) ->
    Op = al_car(Ins),
    case Op of
        AlCase_1 when AlCase_1 =:= 0; AlCase_1 =:= 3; AlCase_1 =:= 5; AlCase_1 =:= 6; AlCase_1 =:= 7; AlCase_1 =:= 8; AlCase_1 =:= 10; AlCase_1 =:= 13; AlCase_1 =:= 18; AlCase_1 =:= 20; AlCase_1 =:= 21; AlCase_1 =:= 22; AlCase_1 =:= 28; AlCase_1 =:= 39; AlCase_1 =:= 41; AlCase_1 =:= 43; AlCase_1 =:= 45; AlCase_1 =:= 50; AlCase_1 =:= 51; AlCase_1 =:= 71; AlCase_1 =:= 75; AlCase_1 =:= 136; AlCase_1 =:= 142; AlCase_1 =:= 144; AlCase_1 =:= 186; AlCase_1 =:= 188; AlCase_1 =:= 190; AlCase_1 =:= 191; AlCase_1 =:= 210; AlCase_1 =:= 211; AlCase_1 =:= 248 -> 0;
        17 -> 2048;
        AlCase_2 when AlCase_2 =:= 1; AlCase_2 =:= 2; AlCase_2 =:= 4; AlCase_2 =:= 11; AlCase_2 =:= 12; AlCase_2 =:= 14; AlCase_2 =:= 15; AlCase_2 =:= 16; AlCase_2 =:= 19; AlCase_2 =:= 23; AlCase_2 =:= 24; AlCase_2 =:= 25; AlCase_2 =:= 26; AlCase_2 =:= 27; AlCase_2 =:= 29; AlCase_2 =:= 30; AlCase_2 =:= 31; AlCase_2 =:= 32; AlCase_2 =:= 33; AlCase_2 =:= 34; AlCase_2 =:= 35; AlCase_2 =:= 36; AlCase_2 =:= 37; AlCase_2 =:= 38; AlCase_2 =:= 40; AlCase_2 =:= 42; AlCase_2 =:= 44; AlCase_2 =:= 56; AlCase_2 =:= 57; AlCase_2 =:= 58; AlCase_2 =:= 61; AlCase_2 =:= 62; AlCase_2 =:= 67; AlCase_2 =:= 69; AlCase_2 =:= 70; AlCase_2 =:= 77; AlCase_2 =:= 78; AlCase_2 =:= 80; AlCase_2 =:= 84; AlCase_2 =:= 93; AlCase_2 =:= 120; AlCase_2 =:= 132; AlCase_2 =:= 135; AlCase_2 =:= 137; AlCase_2 =:= 138; AlCase_2 =:= 207; AlCase_2 =:= 139; AlCase_2 =:= 141; AlCase_2 =:= 143; AlCase_2 =:= 148; AlCase_2 =:= 163; AlCase_2 =:= 183; AlCase_2 =:= 187; AlCase_2 =:= 189; AlCase_2 =:= 245; AlCase_2 =:= 246; AlCase_2 =:= 247 -> al_wrap((1 bsl (al_nth(1, Ins) band 63)));
        AlCase_3 when AlCase_3 =:= 76; AlCase_3 =:= 140; AlCase_3 =:= 145 -> al_wrap((1 bsl (al_nth(2, Ins) band 63)));
        52 -> 4;
        AlCase_4 when AlCase_4 =:= 63; AlCase_4 =:= 64; AlCase_4 =:= 65; AlCase_4 =:= 66; AlCase_4 =:= 238 -> 5;
        _ -> 65535
    end.

%% Clear bit `r` from a 16-bit GPR mask.
% local
xa_be_x64_ext_clr(M, R) ->
    (M band (65535 bxor al_wrap((1 bsl (R band 63))))).

%% Update straight-line `(u8 . (u16 . lo))` value-range bitmasks across `ins` (reset at labels/calls).
% local
xa_be_x64_ext_step_u16m(Ins, U8, U16, Lo) ->
    Op = al_car(Ins),
    case ((Op =:= 0) orelse (Op =:= 9) orelse (Op =:= 59) orelse (Op =:= 60)) of
        true -> [0, 0, 0];
        false -> case ((Op =:= 38) orelse (Op =:= 40)) of
            true -> B = al_wrap((1 bsl (al_car(al_cdr(Ins)) band 63))),
            [(U8 bor B), (U16 bor B), (Lo bor B)];
            false -> case ((Op =:= 31) andalso
                is_number(al_nth(2, Ins)) andalso
                (al_nth(2, Ins) >= 0) andalso
                (al_nth(2, Ins) =< 65535)) of
                true -> D = al_car(al_cdr(Ins)),
                B_1 = al_wrap((1 bsl (D band 63))),
                K = al_nth(2, Ins),
                [
                    case (K =< 255) of
                        true -> (U8 bor B_1);
                        false -> xa_be_x64_ext_clr(U8, D)
                    end,
                    (U16 bor B_1),
                    case (K =< 60000) of
                        true -> (Lo bor B_1);
                        false -> xa_be_x64_ext_clr(Lo, D)
                    end
                ];
                false -> case ((Op =:= 34) andalso
                    (al_nth(2, Ins) =:= 8) andalso
                    (not ((U8 band al_wrap((1 bsl (al_car(al_cdr(Ins)) band 63)))) =:= 0))) of
                    true -> D_1 = al_car(al_cdr(Ins)),
                    B_2 = al_wrap((1 bsl (D_1 band 63))),
                    [xa_be_x64_ext_clr(U8, D_1), (U16 bor B_2), xa_be_x64_ext_clr(Lo, D_1)];
                    false -> case ((Op =:= 25) andalso
                        (not ((U16 band al_wrap((1 bsl (al_car(al_cdr(Ins)) band 63)))) =:= 0)) andalso
                        (not ((U16 band al_wrap((1 bsl (al_nth(2, Ins) band 63)))) =:= 0))) of
                        true -> D_2 = al_car(al_cdr(Ins)),
                        [xa_be_x64_ext_clr(U8, D_2), (U16 bor al_wrap((1 bsl (D_2 band 63)))), xa_be_x64_ext_clr(Lo, D_2)];
                        false -> case ((Op =:= 33) andalso
                            (al_nth(2, Ins) =:= 65535) andalso
                            (not ((U16 band al_wrap((1 bsl (al_car(al_cdr(Ins)) band 63)))) =:= 0))) of
                            true -> D_3 = al_car(al_cdr(Ins)),
                            [xa_be_x64_ext_clr(U8, D_3), (U16 bor al_wrap((1 bsl (D_3 band 63)))), xa_be_x64_ext_clr(Lo, D_3)];
                            false -> case ((Op =:= 32) andalso
                                is_number(al_nth(2, Ins)) andalso
                                (al_nth(2, Ins) >= 0) andalso
                                (al_nth(2, Ins) =< 65535) andalso
                                (not ((U16 band al_wrap((1 bsl (al_car(al_cdr(Ins)) band 63)))) =:= 0))) of
                                true -> D_4 = al_car(al_cdr(Ins)),
                                [xa_be_x64_ext_clr(U8, D_4), (U16 bor al_wrap((1 bsl (D_4 band 63)))), xa_be_x64_ext_clr(Lo, D_4)];
                                false -> case (Op =:= 1) of
                                    true -> D_5 = al_car(al_cdr(Ins)),
                                    S = al_nth(2, Ins),
                                    Bd = al_wrap((1 bsl (D_5 band 63))),
                                    Bs = al_wrap((1 bsl (S band 63))),
                                    [
                                        case ((U8 band Bs) =:= 0) of
                                            true -> xa_be_x64_ext_clr(U8, D_5);
                                            false -> (U8 bor Bd)
                                        end,
                                        case ((U16 band Bs) =:= 0) of
                                            true -> xa_be_x64_ext_clr(U16, D_5);
                                            false -> (U16 bor Bd)
                                        end,
                                        case ((Lo band Bs) =:= 0) of
                                            true -> xa_be_x64_ext_clr(Lo, D_5);
                                            false -> (Lo bor Bd)
                                        end
                                    ];
                                    false -> case ((Op =:= 14) andalso
                                        is_number(al_nth(3, Ins)) andalso
                                        (al_nth(3, Ins) >= 0) andalso
                                        (al_nth(3, Ins) =< 4096) andalso
                                        (not ((Lo band al_wrap((1 bsl (al_nth(2, Ins) band 63)))) =:= 0))) of
                                        true -> D_6 = al_car(al_cdr(Ins)),
                                        B_3 = al_wrap((1 bsl (D_6 band 63))),
                                        [xa_be_x64_ext_clr(U8, D_6), (U16 bor B_3), xa_be_x64_ext_clr(Lo, D_6)];
                                        false -> Km = (65535 bxor xa_be_x64_ext_def_mask(Ins)),
                                        [(U8 band Km), (U16 band Km), (Lo band Km)]
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Fold 16-bit byte-swap `(shr v 8) | ((shl v 8) & 0xff00)` into `(1 a v) (138 a) (35 a 16)` when `v` is proven u16.
% local
xa_be_x64_ext_bs16_loop(Xs, LtM, Lrc, U8, U16, Lo, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            R1 = al_cdr(Xs),
            case ((Op =:= 28) andalso
                (al_car(al_cdr(Ins)) =:= al_nth(2, Ins)) andalso
                (is_list(R1) andalso R1 =/= []) andalso
                ((al_car(al_car(R1)) =:= 5) orelse (al_car(al_car(R1)) =:= 6)) andalso
                (al_car(al_cdr(al_car(R1))) =:= "s") andalso
                al_pairp(al_cdr(R1)) andalso
                (al_car(al_car(al_cdr(R1))) =:= 10) andalso
                (al_car(al_cdr(al_car(al_cdr(R1)))) =:= al_car(al_cdr(Ins))) andalso
                is_number(al_nth(2, al_car(al_cdr(R1)))) andalso
                (al_nth(2, al_car(al_cdr(R1))) >= 0) andalso
                (al_nth(2, al_car(al_cdr(R1))) =< 60000) andalso
                al_pairp(al_cdr(al_cdr(R1))) andalso
                ((al_car(al_car(al_cdr(al_cdr(R1)))) =:= 5) orelse (al_car(al_car(al_cdr(al_cdr(R1)))) =:= 6)) andalso
                (al_car(al_cdr(al_car(al_cdr(al_cdr(R1))))) =:= "g")) of
                true -> B = al_wrap((1 bsl (al_car(al_cdr(Ins)) band 63))),
                xa_be_x64_ext_bs16_loop(
                    al_cdr(al_cdr(al_cdr(R1))),
                    LtM,
                    Lrc,
                    U8,
                    (U16 bor B),
                    (Lo bor B),
                    [al_car(al_cdr(al_cdr(R1))) | [al_car(al_cdr(R1)) | [al_car(R1) | al_cons(Ins, Acc)]]]
                );
                false -> case ((Op =:= 10) andalso
                    is_number(al_nth(2, Ins)) andalso
                    (al_nth(2, Ins) >= 65535) andalso
                    (not ((U16 band al_wrap((1 bsl (al_car(al_cdr(Ins)) band 63)))) =:= 0)) andalso
                    (is_list(R1) andalso R1 =/= []) andalso
                    ((al_car(al_car(R1)) =:= 5) orelse (al_car(al_car(R1)) =:= 6)) andalso
                    (al_car(al_cdr(al_car(R1))) =:= "a") andalso
                    al_truthy(xa_be_x64_pp_flags_dead_p(al_cdr(R1), 16))) of
                    true -> xa_be_x64_ext_bs16_loop(al_cdr(R1), LtM, Lrc, U8, U16, Lo, Acc);
                    false -> case ((Op =:= 56) andalso
                        (not (al_car(al_cdr(Ins)) =:= al_nth(2, Ins))) andalso
                        (not al_null(xa_be_x64_ext_match_csum_fold(Ins, R1, Lrc)))) of
                        true -> Mf = xa_be_x64_ext_match_csum_fold(Ins, R1, Lrc),
                        Res = al_nth(0, Mf),
                        Oth = al_nth(1, Mf),
                        HasCl = al_nth(4, Mf),
                        xa_be_x64_ext_bs16_loop(
                            al_nth(2, Mf),
                            LtM,
                            Lrc,
                            case al_truthy(HasCl) of
                                true -> 0;
                                false -> xa_be_x64_ext_clr(xa_be_x64_ext_clr(U8, Res), Oth)
                            end,
                            case al_truthy(HasCl) of
                                true -> al_wrap((1 bsl (Res band 63)));
                                false -> (xa_be_x64_ext_clr(U16, Oth) bor al_wrap((1 bsl (Res band 63))))
                            end,
                            case al_truthy(HasCl) of
                                true -> 0;
                                false -> xa_be_x64_ext_clr(xa_be_x64_ext_clr(Lo, Res), Oth)
                            end,
                            (al_nth(3, Mf) ++ Acc)
                        );
                        false -> case ((Op =:= 1) andalso
                            (not (al_car(al_cdr(Ins)) =:= al_nth(2, Ins))) andalso
                            (not (al_car(al_cdr(Ins)) =:= 4)) andalso
                            (not (al_car(al_cdr(Ins)) =:= 5)) andalso
                            (not ((U16 band al_wrap((1 bsl (al_nth(2, Ins) band 63)))) =:= 0)) andalso
                            (is_list(R1) andalso R1 =/= []) andalso
                            (al_car(R1) =:= [35, al_car(al_cdr(Ins)), 8]) andalso
                            al_pairp(al_cdr(R1)) andalso
                            (al_car(al_cdr(R1)) =:= [34, al_nth(2, Ins), 8]) andalso
                            al_pairp(al_cdr(al_cdr(R1))) andalso
                            (al_car(al_cdr(al_cdr(R1))) =:= [31, al_nth(2, Ins), 65280]) andalso
                            al_pairp(al_cdr(al_cdr(al_cdr(R1)))) andalso
                            (al_car(al_cdr(al_cdr(al_cdr(R1)))) =:= [25, al_car(al_cdr(Ins)), al_nth(2, Ins)]) andalso
                            al_truthy(xa_be_x64_pp_overwrites_soon_p(al_nth(2, Ins), al_cdr(al_cdr(al_cdr(al_cdr(R1)))), LtM, 20)) andalso
                            al_truthy(xa_be_x64_pp_flags_dead_p(al_cdr(al_cdr(al_cdr(al_cdr(R1)))), 16))) of
                            true -> A = al_car(al_cdr(Ins)),
                            V = al_nth(2, Ins),
                            xa_be_x64_ext_bs16_loop(
                                al_cdr(al_cdr(al_cdr(al_cdr(R1)))),
                                LtM,
                                Lrc,
                                xa_be_x64_ext_clr(U8, A),
                                (U16 bor al_wrap((1 bsl (A band 63)))),
                                xa_be_x64_ext_clr(Lo, A),
                                [[35, A, 16] | [[138, A] | al_cons([1, A, V], Acc)]]
                            );
                            false -> case ((Op =:= 1) andalso
                                (not (al_car(al_cdr(Ins)) =:= al_nth(2, Ins))) andalso
                                (not (al_car(al_cdr(Ins)) =:= 4)) andalso
                                (not (al_car(al_cdr(Ins)) =:= 5)) andalso
                                (not ((U16 band al_wrap((1 bsl (al_nth(2, Ins) band 63)))) =:= 0)) andalso
                                (is_list(R1) andalso R1 =/= []) andalso
                                (al_car(R1) =:= [35, al_car(al_cdr(Ins)), 8]) andalso
                                al_pairp(al_cdr(R1)) andalso
                                (al_car(al_car(al_cdr(R1))) =:= 1) andalso
                                (al_nth(2, al_car(al_cdr(R1))) =:= al_nth(2, Ins)) andalso
                                al_truthy(begin
                                    A_1 = al_car(al_cdr(Ins)),
                                    V_1 = al_nth(2, Ins),
                                    B_1 = al_car(al_cdr(al_car(al_cdr(R1)))),
                                    R3 = al_cdr(al_cdr(R1)),
                                    case (not (B_1 =:= A_1)) of
                                        true ->
                                            case (not (B_1 =:= V_1)) of
                                                true ->
                                                    case (not (B_1 =:= 4)) of
                                                        true ->
                                                            case (not (B_1 =:= 5)) of
                                                                true ->
                                                                    case (is_list(R3) andalso R3 =/= []) of
                                                                        true ->
                                                                            case (al_car(R3) =:= [34, B_1, 8]) of
                                                                                true ->
                                                                                    case al_pairp(al_cdr(R3)) of
                                                                                        true ->
                                                                                            case (al_car(al_cdr(R3)) =:= [31, B_1, 65280]) of
                                                                                                true ->
                                                                                                    case al_pairp(al_cdr(al_cdr(R3))) of
                                                                                                        true ->
                                                                                                            case (al_car(al_cdr(al_cdr(R3))) =:= [25, A_1, B_1]) of
                                                                                                                true ->
                                                                                                                    case al_truthy(xa_be_x64_pp_overwrites_soon_p(B_1, al_cdr(al_cdr(al_cdr(R3))), LtM, 20)) of
                                                                                                                        true ->
                                                                                                                            xa_be_x64_pp_flags_dead_p(al_cdr(al_cdr(al_cdr(R3))), 16);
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
                                    end
                                end)) of
                                true -> A_2 = al_car(al_cdr(Ins)),
                                V_2 = al_nth(2, Ins),
                                Tail = al_cdr(al_cdr(al_cdr(al_cdr(al_cdr(R1))))),
                                xa_be_x64_ext_bs16_loop(
                                    Tail,
                                    LtM,
                                    Lrc,
                                    xa_be_x64_ext_clr(U8, A_2),
                                    (U16 bor al_wrap((1 bsl (A_2 band 63)))),
                                    xa_be_x64_ext_clr(Lo, A_2),
                                    [[35, A_2, 16] | [[138, A_2] | al_cons([1, A_2, V_2], Acc)]]
                                );
                                false -> St = xa_be_x64_ext_step_u16m(Ins, U8, U16, Lo),
                                xa_be_x64_ext_bs16_loop(
                                    R1,
                                    LtM,
                                    Lrc,
                                    al_nth(0, St),
                                    al_nth(1, St),
                                    al_nth(2, St),
                                    al_cons(Ins, Acc)
                                )
                            end
                        end
                    end
                end
            end
    end.

%% Match 4-instruction 16-bit fold step `(1 dst src) (31 dst 65535) (35 src 16) (23 dst src)`; returns `(rev-4 . tail)`.
% local
xa_be_x64_ext_match_f16(Xs, Dst, Src) ->
    case ((is_list(Xs) andalso Xs =/= []) andalso
        (al_car(Xs) =:= [1, Dst, Src]) andalso
        al_pairp(al_cdr(Xs)) andalso
        (al_car(al_cdr(Xs)) =:= [31, Dst, 65535]) andalso
        al_pairp(al_cdr(al_cdr(Xs))) andalso
        (al_car(al_cdr(al_cdr(Xs))) =:= [35, Src, 16]) andalso
        al_pairp(al_cdr(al_cdr(al_cdr(Xs)))) andalso
        (al_car(al_cdr(al_cdr(al_cdr(Xs)))) =:= [23, Dst, Src])) of
        true -> al_cons([al_car(al_cdr(al_cdr(al_cdr(Xs)))), al_car(al_cdr(al_cdr(Xs))), al_car(al_cdr(Xs)), al_car(Xs)], al_cdr(al_cdr(al_cdr(al_cdr(Xs)))));
        false -> nil
    end.

%% Match full 64->16-bit 1's-complement fold `(56 d s) (35 s 32) (23 d s)` + 3x `f16` steps (+ optional `xor 0xffff`
%% and single-reference `jne L; mov s, 65535; (0 L)` clamp). Returns `(list res other tail rev has-cl)` or nil.
% local
xa_be_x64_ext_match_csum_fold(Ins, R1, Lrc) ->
    D = al_car(al_cdr(Ins)),
    S = al_nth(2, Ins),
    case (not ((is_list(R1) andalso R1 =/= []) andalso
        (al_car(R1) =:= [35, S, 32]) andalso
        al_pairp(al_cdr(R1)) andalso
        (al_car(al_cdr(R1)) =:= [23, D, S]))) of
        true -> nil;
        false ->
            P0 = [al_car(al_cdr(R1)), al_car(R1), Ins],
            M1 = xa_be_x64_ext_match_f16(al_cdr(al_cdr(R1)), S, D),
            case (M1 =:= nil orelse M1 =:= []) of
                true -> nil;
                false ->
                    M2 = xa_be_x64_ext_match_f16(al_cdr(M1), D, S),
                    case (M2 =:= nil orelse M2 =:= []) of
                        true -> nil;
                        false ->
                            M3 = xa_be_x64_ext_match_f16(al_cdr(M2), S, D),
                            case (M3 =:= nil orelse M3 =:= []) of
                                true -> nil;
                                false ->
                                    Acc0 = (al_car(M3) ++ (al_car(M2) ++ (al_car(M1) ++ P0))),
                                    T0 = al_cdr(M3),
                                    HasX = ((is_list(T0) andalso T0 =/= []) andalso (al_car(T0) =:= [33, S, 65535])),
                                    Acc1 = case al_truthy(HasX) of
                                        true -> al_cons(al_car(T0), Acc0);
                                        false -> Acc0
                                    end,
                                    T1 = case al_truthy(HasX) of
                                        true -> al_cdr(T0);
                                        false -> T0
                                    end,
                                    HasCl = case al_truthy(HasX) of
                                        true ->
                                            ((is_list(T1) andalso T1 =/= []) andalso
                                                ((al_car(al_car(T1)) =:= 5) orelse (al_car(al_car(T1)) =:= 6)) andalso
                                                (al_car(al_cdr(al_car(T1))) =:= "ne") andalso
                                                al_pairp(al_cdr(T1)) andalso
                                                (al_car(al_cdr(T1)) =:= [4, S, 65535]) andalso
                                                al_pairp(al_cdr(al_cdr(T1))) andalso
                                                (al_car(al_cdr(al_cdr(T1))) =:= [0, al_nth(2, al_car(T1))]) andalso
                                                (case maps:is_key(al_nth(2, al_car(T1)), Lrc) of
                                                    true -> maps:get(al_nth(2, al_car(T1)), Lrc, nil);
                                                    false -> 0
                                                end =:= 1));
                                        false -> nil
                                    end,
                                    case al_truthy(HasCl) of
                                        true ->
                                            [
                                                S,
                                                D,
                                                al_cdr(al_cdr(al_cdr(T1))),
                                                [al_car(al_cdr(al_cdr(T1))) | [al_car(al_cdr(T1)) | al_cons(al_car(T1), Acc1)]],
                                                true
                                            ];
                                        false -> [S, D, T1, Acc1, nil]
                                    end
                            end
                    end
            end
    end.

%% Fold `(4 m 4294967295)` (`0xffffffff`) followed by 1..2 32-bit zero-extension masks (`(1 d s) (26 d m)` and/or
%% `(26 m s2)`) into zero-extending 32-bit `mov r32, r32` (`56`), dropping `(4 m 0xffffffff)` when `m` dies.
% local
xa_be_x64_ext_try_zext32(Ins, R1, LtM) ->
    M = al_car(al_cdr(Ins)),
    case ((M =:= 4) orelse
        (M =:= 5) orelse
        (not (al_nth(2, Ins) =:= 4294967295)) orelse
        (R1 =:= nil orelse R1 =:= [])) of
        true -> nil;
        false ->
            I1 = al_car(R1),
            R2 = al_cdr(R1),
            case ((al_car(I1) =:= 1) andalso
                (not (al_car(al_cdr(I1)) =:= M)) andalso
                (not (al_nth(2, I1) =:= M)) andalso
                (not (al_car(al_cdr(I1)) =:= 4)) andalso
                (not (al_car(al_cdr(I1)) =:= 5)) andalso
                (is_list(R2) andalso R2 =/= []) andalso
                (al_car(al_car(R2)) =:= 26) andalso
                (al_car(al_cdr(al_car(R2))) =:= al_car(al_cdr(I1))) andalso
                (al_nth(2, al_car(R2)) =:= M) andalso
                al_truthy(xa_be_x64_pp_flags_dead_p(al_cdr(R2), 16))) of
                true -> D = al_car(al_cdr(I1)),
                S = al_nth(2, I1),
                Tail = al_cdr(R2),
                P2 = xa_be_x64_ext_scan_zext32_second(M, Tail, LtM, 4, nil),
                case (not (P2 =:= nil orelse P2 =:= [])) of
                    true -> al_cons(xa_append_fast(al_car(P2), [[56, D, S]]), al_cdr(P2));
                    false -> case al_truthy(xa_be_x64_pp_overwrites_soon_p(M, Tail, LtM, 12)) of
                        true -> al_cons([[56, D, S]], Tail);
                        false -> nil
                    end
                end;
                false -> case ((al_car(I1) =:= 26) andalso
                    (al_car(al_cdr(I1)) =:= M) andalso
                    (not (al_nth(2, I1) =:= M)) andalso
                    al_truthy(xa_be_x64_pp_flags_dead_p(R2, 16))) of
                    true -> al_cons([[56, M, al_nth(2, I1)]], R2);
                    false -> nil
                end
            end
    end.

%% Scan up to `fuel` `m`-free instructions for `(26 m s2)` (flags dead afterward) to replace with `(56 m s2)`.
% local
% -spec xa_be_x64_ext_scan_zext32_second(any(), any(), any(), integer(), any()) -> any().
xa_be_x64_ext_scan_zext32_second(M, Xs, LtM, Fuel, Acc) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse (Fuel =< 0)) of
        true -> nil;
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            Rest = al_cdr(Xs),
            case ((Op =:= 26) andalso
                (al_car(al_cdr(Ins)) =:= M) andalso
                (not (al_nth(2, Ins) =:= M)) andalso
                al_truthy(xa_be_x64_pp_flags_dead_p(Rest, 16))) of
                true -> al_cons(al_cons([56, M, al_nth(2, Ins)], Acc), Rest);
                false -> case (((Op =:= 35) orelse (Op =:= 34) orelse (Op =:= 36) orelse (Op =:= 11) orelse (Op =:= 12)) andalso
                    (not (al_car(al_cdr(Ins)) =:= M))) of
                    true -> xa_be_x64_ext_scan_zext32_second(M, Rest, LtM, al_wrap((Fuel - 1)), al_cons(Ins, Acc));
                    false -> case (((Op =:= 23) orelse (Op =:= 24) orelse (Op =:= 25) orelse (Op =:= 27) orelse (Op =:= 1)) andalso
                        (not (al_car(al_cdr(Ins)) =:= M)) andalso
                        (not (al_nth(2, Ins) =:= M))) of
                        true -> xa_be_x64_ext_scan_zext32_second(M, Rest, LtM, al_wrap((Fuel - 1)), al_cons(Ins, Acc));
                        false -> nil
                    end
                end
            end
    end.

%% Fold `(4 m 0xffffffff)` + `and` into `(56 d s)` and drop local duplicate `(22 a b) (5/6 cc trap)` bounds checks.
% local
xa_be_x64_ext_zext_dup_loop(Xs, LtM, PA, PB, PCc, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            R1 = al_cdr(Xs),
            case ((Op =:= 4) andalso (not al_null(xa_be_x64_ext_try_zext32(Ins, R1, LtM)))) of
                true -> M = xa_be_x64_ext_try_zext32(Ins, R1, LtM),
                xa_be_x64_ext_zext_dup_loop(al_cdr(M), LtM, -1, -1, "", (al_car(M) ++ Acc));
                false -> case ((Op =:= 22) andalso
                    (is_list(R1) andalso R1 =/= []) andalso
                    ((al_car(al_car(R1)) =:= 5) orelse (al_car(al_car(R1)) =:= 6)) andalso
                    al_truthy(xa_be_x64_sp_trap_lbl_p(al_nth(2, al_car(R1)), LtM))) of
                    true -> A = al_car(al_cdr(Ins)),
                    B = al_nth(2, Ins),
                    Cc = al_car(al_cdr(al_car(R1))),
                    case ((A =:= PA) andalso
                        (B =:= PB) andalso
                        (Cc =:= PCc) andalso
                        al_truthy(xa_be_x64_pp_flags_dead_p(al_cdr(R1), 16))) of
                        true -> xa_be_x64_ext_zext_dup_loop(al_cdr(R1), LtM, PA, PB, PCc, Acc);
                        false -> xa_be_x64_ext_zext_dup_loop(al_cdr(R1), LtM, A, B, Cc, [al_car(R1) | al_cons(Ins, Acc)])
                    end;
                    false -> case ((Op =:= 0) orelse
                        (Op =:= 5) orelse
                        (Op =:= 6) orelse
                        (Op =:= 7) orelse
                        (Op =:= 8) orelse
                        (Op =:= 9) orelse
                        (Op =:= 21) orelse
                        (Op =:= 59) orelse
                        (Op =:= 60)) of
                        true -> xa_be_x64_ext_zext_dup_loop(R1, LtM, -1, -1, "", al_cons(Ins, Acc));
                        false -> Dm = xa_be_x64_ext_def_mask(Ins),
                        Keep = ((PA >= 0) andalso
                            ((Dm band al_wrap((1 bsl (PA band 63)))) =:= 0) andalso
                            ((Dm band al_wrap((1 bsl (PB band 63)))) =:= 0)),
                        xa_be_x64_ext_zext_dup_loop(
                            R1,
                            LtM,
                            case al_truthy(Keep) of
                                true -> PA;
                                false -> -1
                            end,
                            case al_truthy(Keep) of
                                true -> PB;
                                false -> -1
                            end,
                            case al_truthy(Keep) of
                                true -> PCc;
                                false -> ""
                            end,
                            al_cons(Ins, Acc)
                        )
                    end
                end
            end
    end.

%% Extended post-liveness micro-peepholes for `single-ret-p` functions (u16-join/pair, lea+mem, bs16, zext32, dup-cmp).
%% Fails closed if the function contains any indirect register jump (`op 60`).
xa_be_x64_pp_ext_pass(Ir) ->
    case ((Ir =:= nil orelse Ir =:= []) orelse al_truthy(xa_be_x64_ext_has_indirect_p(Ir))) of
        true -> Ir;
        false ->
            Lt1 = xa_be_x64_pp_lbl_tails(Ir, #{}),
            Lrc1 = xa_be_x64_ext_lbl_refs(Ir, #{}),
            Ir1 = xa_be_x64_ext_u16_lea_loop(Ir, Lt1, Lrc1, nil),
            Lt2 = xa_be_x64_pp_lbl_tails(Ir1, #{}),
            Ir2 = xa_be_x64_ext_u16_pair_loop(Ir1, Lt2, nil),
            Lt3 = xa_be_x64_pp_lbl_tails(Ir2, #{}),
            Lrc3 = xa_be_x64_ext_lbl_refs(Ir2, #{}),
            Ir3 = xa_be_x64_ext_bs16_loop(Ir2, Lt3, Lrc3, 0, 0, 0, nil),
            Lt4 = xa_be_x64_pp_lbl_tails(Ir3, #{}),
            xa_be_x64_ext_zext_dup_loop(Ir3, Lt4, -1, -1, "", nil)
    end.

%% Mark every `[rbp+off]` slot touched by non-64-bit, address-taking, or overlapping accesses as ineligible.
%% Fails closed (`nil`) if any body op writes `rbp`/`rsp` or reads/escapes `rbp` (5) or `rsp` (4) outside epilogue.
% local
xa_be_x64_sp_scan_rbp(Xs, BadM, OffsM) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> al_cons(BadM, OffsM);
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            case ((Op =:= 2) andalso (al_nth(2, Ins) =:= 5)) of
                true -> case ((al_car(al_cdr(Ins)) =:= 5) orelse (al_car(al_cdr(Ins)) =:= 4)) of
                    true -> nil;
                    false ->
                        Off = al_nth(3, Ins),
                        xa_be_x64_sp_scan_rbp(
                            al_cdr(Xs),
                            case ((Off >= -8) orelse (not ((Off band 7) =:= 0))) of
                                true -> al_put(BadM, Off, true);
                                false -> BadM
                            end,
                            al_put(OffsM, Off, al_wrap((case maps:is_key(Off, OffsM) of
                                true -> maps:get(Off, OffsM, nil);
                                false -> 0
                            end + 1)))
                        )
                end;
                false -> case (((Op =:= 3) orelse (Op =:= 142)) andalso (al_nth(1, Ins) =:= 5)) of
                    true -> case ((Op =:= 3) andalso ((al_nth(3, Ins) =:= 5) orelse (al_nth(3, Ins) =:= 4))) of
                        true -> nil;
                        false ->
                            Off_1 = al_nth(2, Ins),
                            xa_be_x64_sp_scan_rbp(
                                al_cdr(Xs),
                                case ((Off_1 >= -8) orelse (not ((Off_1 band 7) =:= 0))) of
                                    true -> al_put(BadM, Off_1, true);
                                    false -> BadM
                                end,
                                al_put(OffsM, Off_1, al_wrap((case maps:is_key(Off_1, OffsM) of
                                    true -> maps:get(Off_1, OffsM, nil);
                                    false -> 0
                                end + 1)))
                            )
                    end;
                    false -> case ((Ins =:= [18, 5]) orelse
                        (Ins =:= [19, 5]) orelse
                        (Ins =:= [1, 5, 4]) orelse
                        (Ins =:= [1, 4, 5])) of
                        true -> xa_be_x64_sp_scan_rbp(al_cdr(Xs), BadM, OffsM);
                        false -> case (al_truthy(xa_be_x64_sp_mentions_reg_p(Ins, 5)) orelse
                            al_truthy(xa_be_x64_sp_mentions_reg_p(Ins, 4))) of
                            true -> nil;
                            false -> xa_be_x64_sp_scan_rbp(al_cdr(Xs), BadM, OffsM)
                        end
                    end
                end
            end
    end.

%% True when `ins` uses GPR `r` in any explicit operand position (conservative `t` on unknown ops).
% local
xa_be_x64_sp_mentions_reg_p(Ins, R) ->
    Op = al_car(Ins),
    case ((Op =:= 0) orelse
        (Op =:= 5) orelse
        (Op =:= 6) orelse
        (Op =:= 7) orelse
        (Op =:= 8) orelse
        (Op =:= 9) orelse
        (Op =:= 20) orelse
        (Op =:= 21) orelse
        (Op =:= 50) orelse
        (Op =:= 51) orelse
        (Op =:= 52) orelse
        (Op =:= 75) orelse
        (Op =:= 186) orelse
        (Op =:= 191)) of
        true -> nil;
        false -> case ((Op =:= 1) orelse
            (Op =:= 2) orelse
            (Op =:= 14) orelse
            (Op =:= 22) orelse
            (Op =:= 23) orelse
            (Op =:= 24) orelse
            (Op =:= 25) orelse
            (Op =:= 26) orelse
            (Op =:= 27) orelse
            (Op =:= 28) orelse
            (Op =:= 29) orelse
            (Op =:= 30) orelse
            (Op =:= 37) orelse
            (Op =:= 38) orelse
            (Op =:= 56) orelse
            (Op =:= 69) orelse
            (Op =:= 77) orelse
            (Op =:= 78) orelse
            (Op =:= 135) orelse
            (Op =:= 139) orelse
            (Op =:= 143) orelse
            (Op =:= 245) orelse
            (Op =:= 163) orelse
            (Op =:= 189)) of
            true -> ((al_nth(1, Ins) =:= R) orelse (al_nth(2, Ins) =:= R));
            false -> case ((Op =:= 3) orelse
                (Op =:= 39) orelse
                (Op =:= 72) orelse
                (Op =:= 73) orelse
                (Op =:= 74) orelse
                (Op =:= 136) orelse
                (Op =:= 144)) of
                true -> ((al_nth(1, Ins) =:= R) orelse (al_nth(3, Ins) =:= R));
                false -> case ((Op =:= 4) orelse
                    (Op =:= 10) orelse
                    (Op =:= 11) orelse
                    (Op =:= 12) orelse
                    (Op =:= 13) orelse
                    (Op =:= 15) orelse
                    (Op =:= 16) orelse
                    (Op =:= 18) orelse
                    (Op =:= 19) orelse
                    (Op =:= 31) orelse
                    (Op =:= 32) orelse
                    (Op =:= 33) orelse
                    (Op =:= 34) orelse
                    (Op =:= 35) orelse
                    (Op =:= 36) orelse
                    (Op =:= 57) orelse
                    (Op =:= 58) orelse
                    (Op =:= 61) orelse
                    (Op =:= 62) orelse
                    (Op =:= 63) orelse
                    (Op =:= 64) orelse
                    (Op =:= 65) orelse
                    (Op =:= 66) orelse
                    (Op =:= 238) orelse
                    (Op =:= 67) orelse
                    (Op =:= 70) orelse
                    (Op =:= 137) orelse
                    (Op =:= 138) orelse
                    (Op =:= 207) orelse
                    (Op =:= 141) orelse
                    (Op =:= 142) orelse
                    (Op =:= 183)) of
                    true -> (al_nth(1, Ins) =:= R);
                    false -> case ((Op =:= 40) orelse
                        (Op =:= 41) orelse
                        (Op =:= 42) orelse
                        (Op =:= 43) orelse
                        (Op =:= 44) orelse
                        (Op =:= 45) orelse
                        (Op =:= 120) orelse
                        (Op =:= 148) orelse
                        (Op =:= 187) orelse
                        (Op =:= 188) orelse
                        (Op =:= 190) orelse
                        (Op =:= 246) orelse
                        (Op =:= 247) orelse
                        (Op =:= 248)) of
                        true -> ((al_nth(1, Ins) =:= R) orelse (al_nth(2, Ins) =:= R) orelse (al_nth(3, Ins) =:= R));
                        false -> case ((Op =:= 76) orelse (Op =:= 145)) of
                            true -> ((al_nth(2, Ins) =:= R) orelse (al_nth(3, Ins) =:= R));
                            false -> case ((Op =:= 17) orelse (Op =:= 140)) of
                                true -> (al_nth(2, Ins) =:= R);
                                false -> true
                            end
                        end
                    end
                end
            end
        end
    end.

%% Index instructions into a vector and map each local label `(0 L)` to its vector index.
% local
xa_be_x64_sp_index_ir(Xs, Idx, LblM, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> al_cons(al_apply(vec, lists:reverse(Acc)), LblM);
        false ->
            Ins = al_car(Xs),
            Lm1 = case (al_car(Ins) =:= 0) of
                true -> al_put(LblM, al_nth(1, Ins), Idx);
                false -> LblM
            end,
            xa_be_x64_sp_index_ir(al_cdr(Xs), al_wrap((Idx + 1)), Lm1, al_cons(Ins, Acc))
    end.

%% Count definitions of each callee-saved GPR (`3, 12, 13, 14, 15`) across `v` (outside prologue/epilogue saves and direct calls).
% local
xa_be_x64_sp_cs_defs(V, I, N, SaveOffM, CntM, IdxM) ->
    case (I >= N) of
        true -> al_cons(CntM, IdxM);
        false ->
            Ins = al_at(V, I),
            Op = al_car(Ins),
            case ((Op =:= 9) orelse
                ((Op =:= 2) andalso (al_nth(2, Ins) =:= 5) andalso maps:is_key(al_nth(3, Ins), SaveOffM))) of
                true -> xa_be_x64_sp_cs_defs(V, al_wrap((I + 1)), N, SaveOffM, CntM, IdxM);
                false ->
                    Dm = (xa_be_x64_ext_def_mask(Ins) band 61448),
                    case (Dm =:= 0) of
                        true -> xa_be_x64_sp_cs_defs(V, al_wrap((I + 1)), N, SaveOffM, CntM, IdxM);
                        false ->
                            C1 = xa_be_x64_sp_add_cs_bits(Dm, CntM, [3, 12, 13, 14, 15]),
                            Ix1 = xa_be_x64_sp_set_cs_idx(Dm, I, IdxM, [3, 12, 13, 14, 15]),
                            xa_be_x64_sp_cs_defs(V, al_wrap((I + 1)), N, SaveOffM, C1, Ix1)
                    end
            end
    end.

%% Increment def counts for callee-saved regs set in bitmask `dm`.
% local
xa_be_x64_sp_add_cs_bits(Dm, M, Rs) ->
    case (Rs =:= nil orelse Rs =:= []) of
        true -> M;
        false ->
            R = al_car(Rs),
            xa_be_x64_sp_add_cs_bits(
                Dm,
                case ((Dm band al_wrap((1 bsl (R band 63)))) =:= 0) of
                    true -> M;
                    false ->
                        al_put(M, R, al_wrap((case maps:is_key(R, M) of
                    true -> maps:get(R, M, nil);
                    false -> 0
                end + 1)))
                end,
                al_cdr(Rs)
            )
    end.

%% Record instruction index `i` for callee-saved regs set in bitmask `dm`.
% local
xa_be_x64_sp_set_cs_idx(Dm, I, M, Rs) ->
    case (Rs =:= nil orelse Rs =:= []) of
        true -> M;
        false ->
            R = al_car(Rs),
            xa_be_x64_sp_set_cs_idx(
                Dm,
                I,
                case ((Dm band al_wrap((1 bsl (R band 63)))) =:= 0) of
                    true -> M;
                    false -> al_put(M, R, I)
                end,
                al_cdr(Rs)
            )
    end.

%% Exact 2-state `(idx . dirty)` BFS from `store-idx + 1` proving zero writes to callee-saved reg `xreg` occur on
%% any CFG path from `store-idx` to any load `(2 _ 5 off)` (stopping at re-definition `store-idx`, `ret`, or traps).
% local
xa_be_x64_sp_x_clean_p(V, N, LblM, StoreIdx, Off, Xreg, Work, Vis) ->
    case (Work =:= nil orelse Work =:= []) of
        true -> true;
        false ->
            St = al_car(Work),
            I = al_car(St),
            Dirty = al_cdr(St),
            Key = (al_wrap((I bsl 1)) bor Dirty),
            Rest = al_cdr(Work),
            case ((I < 0) orelse (I >= N) orelse (I =:= StoreIdx) orelse maps:is_key(Key, Vis)) of
                true -> xa_be_x64_sp_x_clean_p(V, N, LblM, StoreIdx, Off, Xreg, Rest, Vis);
                false -> Vis1 = al_put(Vis, Key, true),
                Ins = al_at(V, I),
                Op = al_car(Ins),
                case ((Dirty =:= 1) andalso
                    (Op =:= 2) andalso
                    (al_nth(2, Ins) =:= 5) andalso
                    (al_nth(3, Ins) =:= Off)) of
                    true -> nil;
                    false -> case ((Op =:= 60) orelse
                        (Op =:= 59) orelse
                        (Op =:= 46) orelse
                        (Op =:= 47) orelse
                        (Op =:= 48) orelse
                        (Op =:= 49)) of
                        true -> nil;
                        false -> case (Op =:= 21) of
                            true -> xa_be_x64_sp_x_clean_p(V, N, LblM, StoreIdx, Off, Xreg, Rest, Vis1);
                            false -> case (((Op =:= 7) orelse (Op =:= 8)) andalso al_truthy(xa_be_x64_noreturn_rt_p(al_nth(1, Ins)))) of
                                true -> xa_be_x64_sp_x_clean_p(V, N, LblM, StoreIdx, Off, Xreg, Rest, Vis1);
                                false -> case ((Op =:= 9) andalso al_truthy(xa_be_x64_noreturn_rt_p(al_nth(1, Ins)))) of
                                    true -> xa_be_x64_sp_x_clean_p(V, N, LblM, StoreIdx, Off, Xreg, Rest, Vis1);
                                    false -> case ((Op =:= 7) orelse (Op =:= 8)) of
                                        true -> Tgt = case maps:is_key(al_nth(1, Ins), LblM) of
                                            true -> maps:get(al_nth(1, Ins), LblM, nil);
                                            false -> -1
                                        end,
                                        case (Tgt < 0) of
                                            true -> nil;
                                            false -> xa_be_x64_sp_x_clean_p(V, N, LblM, StoreIdx, Off, Xreg, al_cons(al_cons(Tgt, Dirty), Rest), Vis1)
                                        end;
                                        false -> case ((Op =:= 5) orelse (Op =:= 6)) of
                                            true -> Tgt_1 = al_nth(2, Ins),
                                            case al_truthy(xa_be_x64_noreturn_rt_p(Tgt_1)) of
                                                true -> xa_be_x64_sp_x_clean_p(
                                                    V,
                                                    N,
                                                    LblM,
                                                    StoreIdx,
                                                    Off,
                                                    Xreg,
                                                    al_cons(al_cons(al_wrap((I + 1)), Dirty), Rest),
                                                    Vis1
                                                );
                                                false -> case maps:is_key(Tgt_1, LblM) of
                                                    true -> xa_be_x64_sp_x_clean_p(
                                                        V,
                                                        N,
                                                        LblM,
                                                        StoreIdx,
                                                        Off,
                                                        Xreg,
                                                        [al_cons(maps:get(Tgt_1, LblM, nil), Dirty) | al_cons(al_cons(al_wrap((I + 1)), Dirty), Rest)],
                                                        Vis1
                                                    );
                                                    false -> nil
                                                end
                                            end;
                                            false -> WritesX = ((not (Op =:= 9)) andalso
                                                (not ((xa_be_x64_ext_def_mask(Ins) band al_wrap((1 bsl (Xreg band 63)))) =:= 0))),
                                            D1 = case al_truthy(WritesX) of
                                                true -> 1;
                                                false -> Dirty
                                            end,
                                            xa_be_x64_sp_x_clean_p(
                                                V,
                                                N,
                                                LblM,
                                                StoreIdx,
                                                Off,
                                                Xreg,
                                                al_cons(al_cons(al_wrap((I + 1)), D1), Rest),
                                                Vis1
                                            )
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Inspect spill slot `off` in body vector `v`: returns `(list kind store-idx base-r x-r disp)` where `kind` is
%% `'remat` (delete store, emit `lea disp(base-r, x-r, 1)`) or `'fold` (fold `base-r` into store), or nil.
% local
xa_be_x64_sp_check_add_slot(V, N, LblM, LtM, Off, CsCnt, CsIdx) ->
    St = xa_be_x64_sp_scan_slot_uses(V, 0, N, LtM, Off, -1, 0, -1, 0),
    case ((St =:= nil orelse St =:= []) orelse
        (not (al_nth(1, St) =:= 1)) orelse
        (al_nth(3, St) =< 0) orelse
        (al_nth(2, St) < 0)) of
        true -> nil;
        false ->
            Sidx = al_nth(0, St),
            BaseR = al_nth(2, St),
            case ((Sidx =< 0) orelse
                (not (case maps:is_key(BaseR, CsCnt) of
                    true -> maps:get(BaseR, CsCnt, nil);
                    false -> 0
                end =:= 1)) orelse
                (maps:get(BaseR, CsIdx, nil) >= Sidx)) of
                true -> nil;
                false ->
                    Sins = al_at(V, Sidx),
                    Pins = al_at(V, al_wrap((Sidx - 1))),
                    case (not ((al_car(Sins) =:= 3) andalso
                        (al_nth(1, Sins) =:= 5) andalso
                        (al_nth(2, Sins) =:= Off) andalso
                        (al_car(Pins) =:= 14) andalso
                        (al_car(al_cdr(Pins)) =:= al_nth(3, Sins)) andalso
                        (not (al_nth(2, Pins) =:= 4)) andalso
                        (not (al_nth(2, Pins) =:= 5)) andalso
                        (not (al_nth(2, Pins) =:= BaseR)) andalso
                        (not (al_car(al_cdr(Pins)) =:= 4)) andalso
                        (not (al_car(al_cdr(Pins)) =:= 5)) andalso
                        al_truthy(xa_be_x64_i32_fits(al_nth(3, Pins))) andalso
                        al_truthy(xa_be_x64_pp_overwrites_soon_p(
                            al_nth(3, Sins),
                            xa_be_x64_sp_vec_tail(V, al_wrap((Sidx + 1)), N, nil),
                            LtM,
                            32
                        )))) of
                        true -> nil;
                        false ->
                            Xr = al_nth(2, Pins),
                            Disp = al_nth(3, Pins),
                            case (((Xr =:= 3) orelse (Xr =:= 12) orelse (Xr =:= 13) orelse (Xr =:= 14) orelse (Xr =:= 15)) andalso
                                al_truthy(xa_be_x64_sp_x_clean_p(V, N, LblM, Sidx, Off, Xr, [al_cons(al_wrap((Sidx + 1)), 0)], #{}))) of
                                true -> [remat, Sidx, BaseR, Xr, Disp];
                                false -> case (al_nth(3, St) >= 2) of
                                    true -> [fold, Sidx, BaseR, Xr, Disp];
                                    false -> nil
                                end
                            end
                    end
            end
    end.

%% Build a short tail list of up to 40 instructions from `v` starting at `i` for dead-register/flag checks.
% local
xa_be_x64_sp_vec_tail(V, I, N, Acc) ->
    case ((I >= N) orelse (xa_list_len(Acc) >= 40)) of
        true -> lists:reverse(Acc);
        false -> xa_be_x64_sp_vec_tail(V, al_wrap((I + 1)), N, al_cons(al_at(V, I), Acc))
    end.

%% Scan all stores and loads of `[rbp+off]` in `v`, verifying every load is `(2 d 5 off) (23 d B)` with same `B`.
% local
xa_be_x64_sp_scan_slot_uses(V, I, N, LtM, Off, Sidx, Scnt, BaseR, Lcnt) ->
    case (I >= N) of
        true -> [Sidx, Scnt, BaseR, Lcnt];
        false ->
            Ins = al_at(V, I),
            Op = al_car(Ins),
            case ((Op =:= 3) andalso (al_nth(1, Ins) =:= 5) andalso (al_nth(2, Ins) =:= Off)) of
                true -> xa_be_x64_sp_scan_slot_uses(V, al_wrap((I + 1)), N, LtM, Off, I, al_wrap((Scnt + 1)), BaseR, Lcnt);
                false -> case ((Op =:= 142) andalso (al_nth(1, Ins) =:= 5) andalso (al_nth(2, Ins) =:= Off)) of
                    true -> nil;
                    false -> case ((Op =:= 2) andalso (al_nth(2, Ins) =:= 5) andalso (al_nth(3, Ins) =:= Off)) of
                        true -> case (al_wrap((I + 1)) >= N) of
                            true -> nil;
                            false ->
                                Nxt = al_at(V, al_wrap((I + 1))),
                                D = al_car(al_cdr(Ins)),
                                B = al_nth(2, Nxt),
                                case ((al_car(Nxt) =:= 23) andalso
                                    (al_car(al_cdr(Nxt)) =:= D) andalso
                                    (not (B =:= D)) andalso
                                    ((B =:= 3) orelse (B =:= 12) orelse (B =:= 13) orelse (B =:= 14) orelse (B =:= 15)) andalso
                                    ((BaseR < 0) orelse (BaseR =:= B)) andalso
                                    al_truthy(xa_be_x64_pp_flags_dead_p(xa_be_x64_sp_vec_tail(V, al_wrap((I + 2)), N, nil), 40))) of
                                    true -> xa_be_x64_sp_scan_slot_uses(V, al_wrap((I + 2)), N, LtM, Off, Sidx, Scnt, B, al_wrap((Lcnt + 1)));
                                    false -> nil
                                end
                        end;
                        false -> xa_be_x64_sp_scan_slot_uses(V, al_wrap((I + 1)), N, LtM, Off, Sidx, Scnt, BaseR, Lcnt)
                    end
                end
            end
    end.

%% Collect eligible `'remat` / `'fold` plans across candidate spill offsets `ks` (`off -> plan`).
% local
xa_be_x64_sp_collect_add_plans(Ks, BadM, CsFloor, V, N, LblM, LtM, CsCnt, CsIdx, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Acc;
        false ->
            Off = al_car(Ks),
            case ((Off >= CsFloor) orelse maps:is_key(Off, BadM)) of
                true -> xa_be_x64_sp_collect_add_plans(al_cdr(Ks), BadM, CsFloor, V, N, LblM, LtM, CsCnt, CsIdx, Acc);
                false ->
                    Pl = xa_be_x64_sp_check_add_slot(V, N, LblM, LtM, Off, CsCnt, CsIdx),
                    xa_be_x64_sp_collect_add_plans(
                        al_cdr(Ks),
                        BadM,
                        CsFloor,
                        V,
                        N,
                        LblM,
                        LtM,
                        CsCnt,
                        CsIdx,
                        case (Pl =:= nil orelse Pl =:= []) of
                            true -> Acc;
                            false -> al_put(Acc, Off, Pl)
                        end
                    )
            end
    end.

%% Apply `'remat` and `'fold` plans (`off -> (list kind sidx base-r xr disp)`) to `v`, returning rewritten IR list.
% local
xa_be_x64_sp_apply_add_plans(V, I, N, Plans, SidxM, Acc) ->
    case (I >= N) of
        true -> lists:reverse(Acc);
        false ->
            Ins = al_at(V, I),
            Op = al_car(Ins),
            case maps:is_key(al_wrap((I + 1)), SidxM) of
                true -> Pl = maps:get(al_wrap((I + 1)), SidxM, nil),
                Kind = al_nth(0, Pl),
                Sins = al_at(V, al_wrap((I + 1))),
                case (Kind =:= remat) of
                    true -> xa_be_x64_sp_apply_add_plans(V, al_wrap((I + 2)), N, Plans, SidxM, Acc);
                    false ->
                        xa_be_x64_sp_apply_add_plans(
                            V,
                            al_wrap((I + 2)),
                            N,
                            Plans,
                            SidxM,
                            [Sins | al_cons([148, al_car(al_cdr(Ins)), al_nth(2, Pl), al_nth(3, Pl), 0, al_nth(4, Pl)], Acc)]
                        )
                end;
                false -> case ((Op =:= 2) andalso (al_nth(2, Ins) =:= 5) andalso maps:is_key(al_nth(3, Ins), Plans)) of
                    true -> Pl_1 = maps:get(al_nth(3, Ins), Plans, nil),
                    Kind_1 = al_nth(0, Pl_1),
                    D = al_car(al_cdr(Ins)),
                    case (Kind_1 =:= remat) of
                        true ->
                            xa_be_x64_sp_apply_add_plans(
                                V,
                                al_wrap((I + 2)),
                                N,
                                Plans,
                                SidxM,
                                al_cons([148, D, al_nth(2, Pl_1), al_nth(3, Pl_1), 0, al_nth(4, Pl_1)], Acc)
                            );
                        false -> xa_be_x64_sp_apply_add_plans(V, al_wrap((I + 2)), N, Plans, SidxM, al_cons(Ins, Acc))
                    end;
                    false -> xa_be_x64_sp_apply_add_plans(V, al_wrap((I + 1)), N, Plans, SidxM, al_cons(Ins, Acc))
                end
            end
    end.

%% Index `plans` by `sidx -> plan` for O(1) lookup at `(sidx - 1)`.
% local
xa_be_x64_sp_plans_by_sidx(Ks, Plans, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Acc;
        false ->
            Pl = maps:get(al_car(Ks), Plans, nil),
            xa_be_x64_sp_plans_by_sidx(al_cdr(Ks), Plans, al_put(Acc, al_nth(1, Pl), Pl))
    end.

%% Rematerialize or base-fold single-def `[rbp+off]` spills whose every load immediately adds an entry-constant GPR.
% local
xa_be_x64_remat_add_spills(Ir) ->
    Sp = xa_be_x64_fcs_split_pro(Ir, nil),
    case (Sp =:= nil orelse Sp =:= []) of
        true -> Ir;
        false ->
            Saves = al_nth(1, Sp),
            Sm = xa_be_x64_fcs_save_maps(Saves, #{}, #{}),
            CsFloor = xa_be_x64_sp_min_off(Saves, -8),
            Scan = xa_be_x64_sp_scan_rbp(al_nth(2, Sp), #{}, #{}),
            case (Scan =:= nil orelse Scan =:= []) of
                true -> Ir;
                false ->
                    Ix = xa_be_x64_sp_index_ir(al_nth(2, Sp), 0, #{}, nil),
                    V = al_car(Ix),
                    LblM = al_cdr(Ix),
                    N = al_len(V),
                    LtM = xa_be_x64_pp_lbl_tails(al_nth(2, Sp), #{}),
                    Cd = xa_be_x64_sp_cs_defs(V, 0, N, al_cdr(Sm), #{}, #{}),
                    Plans = xa_be_x64_sp_collect_add_plans(
                        maps:keys(al_cdr(Scan)),
                        al_car(Scan),
                        CsFloor,
                        V,
                        N,
                        LblM,
                        LtM,
                        al_car(Cd),
                        al_cdr(Cd),
                        #{}
                    ),
                    case (al_len(Plans) =:= 0) of
                        true -> Ir;
                        false ->
                            SidxM = xa_be_x64_sp_plans_by_sidx(maps:keys(Plans), Plans, #{}),
                            Nb = xa_be_x64_sp_apply_add_plans(V, 0, N, Plans, SidxM, nil),
                            xa_rev_prepend(al_nth(0, Sp), Nb)
                    end
            end
    end.

%% Minimum negative rbp offset among prologue `saves`, or `cur` when empty.
% local
xa_be_x64_sp_min_off(Saves, Cur) ->
    case (Saves =:= nil orelse Saves =:= []) of
        true -> Cur;
        false ->
            O = al_car(al_car(Saves)),
            xa_be_x64_sp_min_off(
                al_cdr(Saves),
                case (O < Cur) of
                    true -> O;
                    false -> Cur
                end
            )
    end.

%% Extract `(hdr . sub-k)` from reversed prologue prefix `pro-rev`, or nil when not an NHR `sub rsp, K` prologue.
% local
xa_be_x64_sp_pro_nhr_info(ProRev, Hdr, SubK) ->
    case (ProRev =:= nil orelse ProRev =:= []) of
        true ->
            case (is_number(Hdr) andalso
                ((Hdr band -256) =:= 1515870720) andalso
                is_number(SubK) andalso
                (SubK >= 48)) of
                true -> al_cons(Hdr, SubK);
                false -> nil
            end;
        false ->
            Ins = al_car(ProRev),
            Op = al_car(Ins),
            case (Op =:= 20) of
                true -> xa_be_x64_sp_pro_nhr_info(al_cdr(ProRev), al_nth(1, Ins), SubK);
                false -> case ((Op =:= 12) andalso (al_nth(1, Ins) =:= 4) andalso is_number(al_nth(2, Ins))) of
                    true -> xa_be_x64_sp_pro_nhr_info(al_cdr(ProRev), Hdr, al_nth(2, Ins));
                    false -> xa_be_x64_sp_pro_nhr_info(al_cdr(ProRev), Hdr, SubK)
                end
            end
    end.

%% Verify every `(21)` (`ret`) in framed body `xs` is directly preceded by `(1 4 5) (19 5)`, with zero indirect jumps
%% (`op 60`) and zero external non-noreturn `op 7`/`8` tail-jumps.
% local
xa_be_x64_sp_all_framed_rets_p(Xs, LblM, Prev2, Prev1) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            case (Op =:= 60) of
                true -> nil;
                false -> case (((Op =:= 7) orelse (Op =:= 8)) andalso
                    (not maps:is_key(al_nth(1, Ins), LblM)) andalso
                    (not al_truthy(xa_be_x64_noreturn_rt_p(al_nth(1, Ins))))) of
                    true -> nil;
                    false -> case ((Op =:= 21) andalso (not ((Prev2 =:= [1, 4, 5]) andalso (Prev1 =:= [19, 5])))) of
                        true -> nil;
                        false -> xa_be_x64_sp_all_framed_rets_p(al_cdr(Xs), LblM, Prev1, Ins)
                    end
                end
            end
    end.

%% BFS from index 0 proving zero load `(2 _ 5 off)` is reachable before a store `(3/142 5 off _)`.
%% Fails closed on indirect control flow (`op 59`/`60`) or inline data (`46..49`).
% local
xa_be_x64_sp_def_before_use_p(V, N, LblM, Off, Work, Vis) ->
    case (Work =:= nil orelse Work =:= []) of
        true -> true;
        false ->
            I = al_car(Work),
            Rest = al_cdr(Work),
            case ((I < 0) orelse (I >= N) orelse maps:is_key(I, Vis)) of
                true -> xa_be_x64_sp_def_before_use_p(V, N, LblM, Off, Rest, Vis);
                false -> Vis1 = al_put(Vis, I, true),
                Ins = al_at(V, I),
                Op = al_car(Ins),
                case ((Op =:= 2) andalso (al_nth(2, Ins) =:= 5) andalso (al_nth(3, Ins) =:= Off)) of
                    true -> nil;
                    false -> case ((Op =:= 60) orelse
                        (Op =:= 59) orelse
                        (Op =:= 46) orelse
                        (Op =:= 47) orelse
                        (Op =:= 48) orelse
                        (Op =:= 49)) of
                        true -> nil;
                        false -> case (((Op =:= 3) orelse (Op =:= 142)) andalso
                            (al_nth(1, Ins) =:= 5) andalso
                            (al_nth(2, Ins) =:= Off)) of
                            true -> xa_be_x64_sp_def_before_use_p(V, N, LblM, Off, Rest, Vis1);
                            false -> case (Op =:= 21) of
                                true -> xa_be_x64_sp_def_before_use_p(V, N, LblM, Off, Rest, Vis1);
                                false -> case (((Op =:= 7) orelse (Op =:= 8) orelse (Op =:= 9)) andalso
                                    al_truthy(xa_be_x64_noreturn_rt_p(al_nth(1, Ins)))) of
                                    true -> xa_be_x64_sp_def_before_use_p(V, N, LblM, Off, Rest, Vis1);
                                    false -> case ((Op =:= 7) orelse (Op =:= 8)) of
                                        true -> Tgt = case maps:is_key(al_nth(1, Ins), LblM) of
                                            true -> maps:get(al_nth(1, Ins), LblM, nil);
                                            false -> -1
                                        end,
                                        case (Tgt < 0) of
                                            true -> nil;
                                            false -> xa_be_x64_sp_def_before_use_p(V, N, LblM, Off, al_cons(Tgt, Rest), Vis1)
                                        end;
                                        false -> case ((Op =:= 5) orelse (Op =:= 6)) of
                                            true -> Tgt_1 = al_nth(2, Ins),
                                            case al_truthy(xa_be_x64_noreturn_rt_p(Tgt_1)) of
                                                true -> xa_be_x64_sp_def_before_use_p(V, N, LblM, Off, al_cons(al_wrap((I + 1)), Rest), Vis1);
                                                false -> case maps:is_key(Tgt_1, LblM) of
                                                    true -> xa_be_x64_sp_def_before_use_p(
                                                        V,
                                                        N,
                                                        LblM,
                                                        Off,
                                                        [maps:get(Tgt_1, LblM, nil) | al_cons(al_wrap((I + 1)), Rest)],
                                                        Vis1
                                                    );
                                                    false -> nil
                                                end
                                            end;
                                            false -> xa_be_x64_sp_def_before_use_p(V, N, LblM, Off, al_cons(al_wrap((I + 1)), Rest), Vis1)
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
    end.

%% First unused 8-byte save slot in `(-16 -24 -32 -40 -48)` absent from `used-offs` and within `sub-k`.
% local
xa_be_x64_sp_free_save_slot(Cands, UsedOffs, MinOff) ->
    case (Cands =:= nil orelse Cands =:= []) of
        true -> nil;
        false -> case ((al_car(Cands) >= MinOff) andalso (not maps:is_key(al_car(Cands), UsedOffs))) of
            true -> al_car(Cands);
            false -> xa_be_x64_sp_free_save_slot(al_cdr(Cands), UsedOffs, MinOff)
        end
    end.

%% Pick the highest-access clean spill slot `off < -48` with `>= 4` accesses and def-before-use proven.
% local
xa_be_x64_sp_pick_hot_slot(Ks, BadM, OffsM, V, N, LblM, BestOff, BestCnt) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> BestOff;
        false ->
            Off = al_car(Ks),
            Cnt = maps:get(Off, OffsM, nil),
            case ((Off < -48) andalso
                (not maps:is_key(Off, BadM)) andalso
                (Cnt >= 4) andalso
                (Cnt > BestCnt) andalso
                al_truthy(xa_be_x64_sp_def_before_use_p(V, N, LblM, Off, [0], #{}))) of
                true -> xa_be_x64_sp_pick_hot_slot(al_cdr(Ks), BadM, OffsM, V, N, LblM, Off, Cnt);
                false -> xa_be_x64_sp_pick_hot_slot(al_cdr(Ks), BadM, OffsM, V, N, LblM, BestOff, BestCnt)
            end
    end.

%% Rewrite body replacing `[rbp+off]` accesses with free callee-saved GPR `reg` and inserting `(2 reg 5 save-off)`
%% before every `(1 4 5) (19 5) (21)` epilogue.
% local
xa_be_x64_sp_rewrite_body(Xs, Off, Reg, SaveOff, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            case ((Ins =:= [1, 4, 5]) andalso
                al_pairp(al_cdr(Xs)) andalso
                (al_car(al_cdr(Xs)) =:= [19, 5]) andalso
                al_pairp(al_cdr(al_cdr(Xs))) andalso
                (al_car(al_cdr(al_cdr(Xs))) =:= [21])) of
                true -> xa_be_x64_sp_rewrite_body(
                    al_cdr(al_cdr(al_cdr(Xs))),
                    Off,
                    Reg,
                    SaveOff,
                    [[21] | [[19, 5] | [[1, 4, 5] | al_cons([2, Reg, 5, SaveOff], Acc)]]]
                );
                false -> case ((Op =:= 2) andalso (al_nth(2, Ins) =:= 5) andalso (al_nth(3, Ins) =:= Off)) of
                    true -> D = al_car(al_cdr(Ins)),
                    xa_be_x64_sp_rewrite_body(
                        al_cdr(Xs),
                        Off,
                        Reg,
                        SaveOff,
                        case (D =:= Reg) of
                            true -> Acc;
                            false -> al_cons([1, D, Reg], Acc)
                        end
                    );
                    false -> case ((Op =:= 3) andalso (al_nth(1, Ins) =:= 5) andalso (al_nth(2, Ins) =:= Off)) of
                        true -> S = al_nth(3, Ins),
                        xa_be_x64_sp_rewrite_body(
                            al_cdr(Xs),
                            Off,
                            Reg,
                            SaveOff,
                            case (S =:= Reg) of
                                true -> Acc;
                                false -> al_cons([1, Reg, S], Acc)
                            end
                        );
                        false -> case ((Op =:= 142) andalso (al_nth(1, Ins) =:= 5) andalso (al_nth(2, Ins) =:= Off)) of
                            true -> K = al_nth(3, Ins),
                            xa_be_x64_sp_rewrite_body(
                                al_cdr(Xs),
                                Off,
                                Reg,
                                SaveOff,
                                al_cons(case ((K =:= 0) andalso al_truthy(xa_be_x64_pp_flags_dead_p(al_cdr(Xs), 16))) of
                                    true -> [163, Reg, Reg];
                                    false -> [4, Reg, K]
                                end, Acc)
                            );
                            false -> xa_be_x64_sp_rewrite_body(al_cdr(Xs), Off, Reg, SaveOff, al_cons(Ins, Acc))
                        end
                    end
                end
            end
    end.

%% Patch reversed prologue prefix updating `(20 hdr)` to `new-hdr` and appending `(3 5 save-off reg)`.
% local
xa_be_x64_sp_patch_pro(ProRev, NewHdr, SaveOff, Reg, Acc) ->
    case (ProRev =:= nil orelse ProRev =:= []) of
        true -> al_cons([3, 5, SaveOff, Reg], lists:reverse(Acc));
        false ->
            Ins = al_car(ProRev),
            xa_be_x64_sp_patch_pro(
                al_cdr(ProRev),
                NewHdr,
                SaveOff,
                Reg,
                al_cons(case (al_car(Ins) =:= 20) of
                    true -> [20, NewHdr];
                    false -> Ins
                end, Acc)
            )
    end.

%% Map GPR id in `{3, 12, 13, 14, 15}` to its NHR name string.
% local
xa_be_x64_sp_cs_name(R) ->
    case (R =:= 3) of
        true -> "rbx";
        false -> case (R =:= 12) of
            true -> "r12";
            false -> case (R =:= 13) of
                true -> "r13";
                false -> case (R =:= 14) of
                    true -> "r14";
                    false -> case (R =:= 15) of
                        true -> "r15";
                        false -> nil
                    end
                end
            end
        end
    end.

%% Convert prologue `(off . r)` saves plus `(save-off . reg)` to `(reg-name . off)` pairs for `xa-be-x64-nhr-hdr-tag`.
% local
xa_be_x64_sp_saves_to_named(Saves, Acc) ->
    case (Saves =:= nil orelse Saves =:= []) of
        true -> Acc;
        false ->
            Sv = al_car(Saves),
            xa_be_x64_sp_saves_to_named(
                al_cdr(Saves),
                al_cons(al_cons(xa_be_x64_sp_cs_name(al_cdr(Sv)), al_car(Sv)), Acc)
            )
    end.

%% Cleanup immediate register copies introduced by spill promotion into `reg` (e.g. `mov reg, r11; mov [b+d], r11`).
% local
xa_be_x64_sp_cleanup_reg(Xs, Reg, LtM, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            R1 = al_cdr(Xs),
            case ((Op =:= 2) andalso
                (not (al_car(al_cdr(Ins)) =:= Reg)) andalso
                (not (al_car(al_cdr(Ins)) =:= 4)) andalso
                (not (al_car(al_cdr(Ins)) =:= 5)) andalso
                (is_list(R1) andalso R1 =/= []) andalso
                (al_car(R1) =:= [1, Reg, al_car(al_cdr(Ins))]) andalso
                al_truthy(xa_be_x64_pp_overwrites_soon_p(al_car(al_cdr(Ins)), al_cdr(R1), LtM, 12))) of
                true -> xa_be_x64_sp_cleanup_reg(
                    al_cdr(R1),
                    Reg,
                    LtM,
                    al_cons([2, Reg, al_nth(2, Ins), al_nth(3, Ins)], Acc)
                );
                false -> case ((Ins =:= [1, 11, Reg]) andalso
                    (is_list(R1) andalso R1 =/= []) andalso
                    (al_car(al_car(R1)) =:= 3) andalso
                    (al_nth(3, al_car(R1)) =:= 11) andalso
                    (not (al_nth(1, al_car(R1)) =:= 11)) andalso
                    al_truthy(xa_be_x64_pp_overwrites_soon_p(11, al_cdr(R1), LtM, 12))) of
                    true -> xa_be_x64_sp_cleanup_reg(
                        al_cdr(R1),
                        Reg,
                        LtM,
                        al_cons([3, al_nth(1, al_car(R1)), al_nth(2, al_car(R1)), Reg], Acc)
                    );
                    false -> case ((Op =:= 1) andalso
                        (al_nth(2, Ins) =:= Reg) andalso
                        (not (al_car(al_cdr(Ins)) =:= Reg)) andalso
                        (not (al_car(al_cdr(Ins)) =:= 4)) andalso
                        (not (al_car(al_cdr(Ins)) =:= 5)) andalso
                        (is_list(R1) andalso R1 =/= []) andalso
                        ((al_car(al_car(R1)) =:= 23) orelse (al_car(al_car(R1)) =:= 11)) andalso
                        (al_car(al_cdr(al_car(R1))) =:= al_car(al_cdr(Ins))) andalso
                        ((al_car(al_car(R1)) =:= 11) orelse (not (al_nth(2, al_car(R1)) =:= al_car(al_cdr(Ins))))) andalso
                        al_pairp(al_cdr(R1)) andalso
                        (al_car(al_cdr(R1)) =:= [1, Reg, al_car(al_cdr(Ins))]) andalso
                        al_truthy(xa_be_x64_pp_overwrites_soon_p(al_car(al_cdr(Ins)), al_cdr(al_cdr(R1)), LtM, 12))) of
                        true -> xa_be_x64_sp_cleanup_reg(
                            al_cdr(al_cdr(R1)),
                            Reg,
                            LtM,
                            al_cons([al_car(al_car(R1)), Reg, al_nth(2, al_car(R1))], Acc)
                        );
                        false -> xa_be_x64_sp_cleanup_reg(R1, Reg, LtM, al_cons(Ins, Acc))
                    end
                end
            end
    end.

%% Find the first completely unused callee-saved GPR in `cands` absent from `used-mask`.
% local
xa_be_x64_sp_find_free_cs(Cands, UsedMask) ->
    case (Cands =:= nil orelse Cands =:= []) of
        true -> nil;
        false -> case ((UsedMask band al_wrap((1 bsl (al_car(Cands) band 63)))) =:= 0) of
            true -> al_car(Cands);
            false -> xa_be_x64_sp_find_free_cs(al_cdr(Cands), UsedMask)
        end
    end.

%% Collect bitmask of callee-saved GPRs referenced in framed body `xs` (ignoring frame-pointer push/pop/mov).
% local
xa_be_x64_sp_used_cs_mask(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false ->
            Ins = al_car(Xs),
            case ((Ins =:= [18, 5]) orelse
                (Ins =:= [19, 5]) orelse
                (Ins =:= [1, 5, 4]) orelse
                (Ins =:= [1, 4, 5]) orelse
                (al_car(Ins) =:= 20)) of
                true -> xa_be_x64_sp_used_cs_mask(al_cdr(Xs), Acc);
                false -> xa_be_x64_sp_used_cs_mask(al_cdr(Xs), (Acc bor xa_be_x64_crf_ins_cs_mask(Ins)))
            end
    end.

%% Collect bitmask of callee-saved GPRs already saved in prologue `saves` (`(off . reg)` pairs).
% local
xa_be_x64_sp_saves_mask(Saves, Acc) ->
    case (Saves =:= nil orelse Saves =:= []) of
        true -> Acc;
        false -> xa_be_x64_sp_saves_mask(al_cdr(Saves), (Acc bor al_wrap((1 bsl (al_cdr(al_car(Saves)) band 63)))))
    end.

%% Promote the hottest clean def-before-use `[rbp+off]` spill slot into a completely unused NHR callee-saved GPR.
% local
xa_be_x64_promote_one_spill(Ir) ->
    Sp = xa_be_x64_fcs_split_pro(Ir, nil),
    case (Sp =:= nil orelse Sp =:= []) of
        true -> Ir;
        false ->
            ProRev = al_nth(0, Sp),
            Saves = al_nth(1, Sp),
            Body = al_nth(2, Sp),
            NhrInfo = xa_be_x64_sp_pro_nhr_info(ProRev, nil, nil),
            Ix = xa_be_x64_sp_index_ir(Body, 0, #{}, nil),
            case ((NhrInfo =:= nil orelse NhrInfo =:= []) orelse
                (not al_truthy(xa_be_x64_sp_all_framed_rets_p(Body, al_cdr(Ix), nil, nil)))) of
                true -> Ir;
                false ->
                    UsedCs = xa_be_x64_sp_used_cs_mask(Body, xa_be_x64_sp_saves_mask(Saves, 0)),
                    FreeR = xa_be_x64_sp_find_free_cs([13, 12, 3, 14, 15], UsedCs),
                    case (FreeR =:= nil orelse FreeR =:= []) of
                        true -> Ir;
                        false ->
                            Scan = xa_be_x64_sp_scan_rbp(Body, #{}, #{}),
                            case (Scan =:= nil orelse Scan =:= []) of
                                true -> Ir;
                                false ->
                                    Sm = xa_be_x64_fcs_save_maps(Saves, #{}, #{}),
                                    UsedOffs = xa_be_x64_sp_merge_keys(maps:keys(al_cdr(Scan)), al_cdr(Sm)),
                                    SaveOff = xa_be_x64_sp_free_save_slot([-16, -24, -32, -40, -48], UsedOffs, al_wrap((-8 - al_cdr(NhrInfo)))),
                                    case (SaveOff =:= nil orelse SaveOff =:= []) of
                                        true -> Ir;
                                        false ->
                                            HotOff = xa_be_x64_sp_pick_hot_slot(
                                                maps:keys(al_cdr(Scan)),
                                                al_car(Scan),
                                                al_cdr(Scan),
                                                al_car(Ix),
                                                al_len(al_car(Ix)),
                                                al_cdr(Ix),
                                                nil,
                                                0
                                            ),
                                            case (HotOff =:= nil orelse HotOff =:= []) of
                                                true -> Ir;
                                                false ->
                                                    Nsaves = al_cons(al_cons(SaveOff, FreeR), Saves),
                                                    NewHdr = xa_be_x64_nhr_hdr_tag(xa_be_x64_sp_saves_to_named(Nsaves, nil)),
                                                    NproRev = xa_be_x64_sp_patch_pro(ProRev, NewHdr, SaveOff, FreeR, nil),
                                                    Nb0 = xa_be_x64_sp_rewrite_body(Body, HotOff, FreeR, SaveOff, nil),
                                                    Nb1 = xa_be_x64_sp_cleanup_reg(Nb0, FreeR, xa_be_x64_pp_lbl_tails(Nb0, #{}), nil),
                                                    xa_rev_prepend(NproRev, Nb1)
                                            end
                                    end
                            end
                    end
            end
    end.

%% Insert every key of list `ks` into map `m` with value `t`.
% local
xa_be_x64_sp_merge_keys(Ks, M) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> M;
        false -> xa_be_x64_sp_merge_keys(al_cdr(Ks), al_put(M, al_car(Ks), true))
    end.

%% Maximum numeric local label in `xs` (used to mint guaranteed-fresh local labels without `cmod`).
% local
xa_be_x64_sp_max_lbl(Xs, Cur) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Cur;
        false ->
            Ins = al_car(Xs),
            xa_be_x64_sp_max_lbl(
                al_cdr(Xs),
                case ((al_car(Ins) =:= 0) andalso is_number(al_nth(1, Ins)) andalso (al_nth(1, Ins) > Cur)) of
                    true -> al_nth(1, Ins);
                    false -> Cur
                end
            )
    end.

%% True when `xs` starts with a straight-line noreturn trap jump/call `(5/6 "ne" L_trap)` where `L_trap` jumps
%% directly to a noreturn runtime trap (`rt_prim_oob`, etc.).
% local
xa_be_x64_sp_trap_lbl_p(Lbl, LtM) ->
    case al_truthy(xa_be_x64_noreturn_rt_p(Lbl)) of
        true -> true;
        false -> case (not maps:is_key(Lbl, LtM)) of
            true -> nil;
            false -> Tail = maps:get(Lbl, LtM, nil),
            case (is_list(Tail) andalso Tail =/= []) of
                true ->
                    case ((al_car(al_car(Tail)) =:= 7) orelse (al_car(al_car(Tail)) =:= 9)) of
                        true ->
                            xa_be_x64_noreturn_rt_p(al_nth(1, al_car(Tail)));
                        false -> nil
                    end;
                false -> nil
            end
        end
    end.

%% Bitmask of callee-saved GPRs in `rs` whose total non-epilogue def count in `cs-cnt` is exactly 1.
% local
xa_be_x64_sp_single_cs_mask(CsCnt, Rs, Acc) ->
    case (Rs =:= nil orelse Rs =:= []) of
        true -> Acc;
        false ->
            R = al_car(Rs),
            xa_be_x64_sp_single_cs_mask(
                CsCnt,
                al_cdr(Rs),
                case (maps:is_key(R, CsCnt) andalso (maps:get(R, CsCnt, nil) =:= 1)) of
                    true -> (Acc bor al_wrap((1 bsl (R band 63))));
                    false -> Acc
                end
            )
    end.

%% Collect `(cs . mask)` alignment checks `(13 r K) (5/6 "ne" L_trap)` proven in the straight-line entry block
%% ONLY after `cs`'s unique def (`single-m`) has already executed (`seen-def`), or via an unmodified `src -> cs` copy.
% local
xa_be_x64_sp_entry_tests(Xs, LtM, SingleM, SeenDef, SrcOfCs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            R1 = al_cdr(Xs),
            case (Op =:= 0) of
                true -> Acc;
                false -> case ((Op =:= 1) andalso
                    (not (al_car(al_cdr(Ins)) =:= al_nth(2, Ins))) andalso
                    (not ((SingleM band al_wrap((1 bsl (al_car(al_cdr(Ins)) band 63)))) =:= 0))) of
                    true -> Cs = al_car(al_cdr(Ins)),
                    Src = al_nth(2, Ins),
                    Cb = al_wrap((1 bsl (Cs band 63))),
                    Sm1 = al_put(xa_be_x64_sp_drop_src_map(maps:keys(SrcOfCs), Cb, SrcOfCs), Src, Cs),
                    xa_be_x64_sp_entry_tests(R1, LtM, SingleM, (SeenDef bor Cb), Sm1, Acc);
                    false -> case ((Op =:= 13) andalso
                        is_number(al_nth(2, Ins)) andalso
                        (is_list(R1) andalso R1 =/= []) andalso
                        ((al_car(al_car(R1)) =:= 5) orelse (al_car(al_car(R1)) =:= 6)) andalso
                        (al_car(al_cdr(al_car(R1))) =:= "ne") andalso
                        al_truthy(xa_be_x64_sp_trap_lbl_p(al_nth(2, al_car(R1)), LtM))) of
                        true -> R = al_car(al_cdr(Ins)),
                        K = al_nth(2, Ins),
                        Cs_1 = case (not ((SeenDef band al_wrap((1 bsl (R band 63)))) =:= 0)) of
                            true -> R;
                            false -> case maps:is_key(R, SrcOfCs) of
                                true -> maps:get(R, SrcOfCs, nil);
                                false -> -1
                            end
                        end,
                        xa_be_x64_sp_entry_tests(
                            al_cdr(R1),
                            LtM,
                            SingleM,
                            SeenDef,
                            SrcOfCs,
                            case (Cs_1 >= 0) of
                                true ->
                                    al_put(Acc, Cs_1, (case maps:is_key(Cs_1, Acc) of
                                true -> maps:get(Cs_1, Acc, nil);
                                false -> 0
                            end bor K));
                                false -> Acc
                            end
                        );
                        false -> case ((Op =:= 7) orelse
                            (Op =:= 8) orelse
                            (Op =:= 9) orelse
                            (Op =:= 21) orelse
                            (Op =:= 59) orelse
                            (Op =:= 60)) of
                            true -> Acc;
                            false -> case (((Op =:= 5) orelse (Op =:= 6)) andalso
                                (not al_truthy(xa_be_x64_sp_trap_lbl_p(al_nth(2, Ins), LtM)))) of
                                true -> Acc;
                                false -> Dm = xa_be_x64_ext_def_mask(Ins),
                                xa_be_x64_sp_entry_tests(
                                    R1,
                                    LtM,
                                    SingleM,
                                    (SeenDef bor (Dm band SingleM)),
                                    xa_be_x64_sp_drop_src_map(maps:keys(SrcOfCs), Dm, SrcOfCs),
                                    Acc
                                )
                            end
                        end
                    end
                end
            end
    end.

%% Drop any `src -> cs` entry in `m` whose `src` register is overwritten by `dm`.
% local
xa_be_x64_sp_drop_src_map(Ks, Dm, M) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> M;
        false ->
            K = al_car(Ks),
            xa_be_x64_sp_drop_src_map(
                al_cdr(Ks),
                Dm,
                case ((Dm band al_wrap((1 bsl (K band 63)))) =:= 0) of
                    true -> M;
                    false -> maps:remove(K, M)
                end
            )
    end.

%% Drop dominated redundant `(13 cs K) (5/6 "ne" L_trap)` alignment checks after entry when `(proven & K) == K`.
% local
xa_be_x64_sp_drop_dom_tests(Xs, LtM, Proven, SeenLbl, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            R1 = al_cdr(Xs),
            case (Op =:= 0) of
                true -> xa_be_x64_sp_drop_dom_tests(R1, LtM, Proven, true, al_cons(Ins, Acc));
                false -> case (al_truthy(SeenLbl) andalso
                    (Op =:= 13) andalso
                    maps:is_key(al_car(al_cdr(Ins)), Proven) andalso
                    is_number(al_nth(2, Ins)) andalso
                    ((maps:get(al_car(al_cdr(Ins)), Proven, nil) band al_nth(2, Ins)) =:= al_nth(2, Ins)) andalso
                    (is_list(R1) andalso R1 =/= []) andalso
                    ((al_car(al_car(R1)) =:= 5) orelse (al_car(al_car(R1)) =:= 6)) andalso
                    (al_car(al_cdr(al_car(R1))) =:= "ne") andalso
                    al_truthy(xa_be_x64_sp_trap_lbl_p(al_nth(2, al_car(R1)), LtM)) andalso
                    al_truthy(xa_be_x64_pp_flags_dead_p(al_cdr(R1), 16))) of
                    true -> xa_be_x64_sp_drop_dom_tests(al_cdr(R1), LtM, Proven, SeenLbl, Acc);
                    false -> xa_be_x64_sp_drop_dom_tests(R1, LtM, Proven, SeenLbl, al_cons(Ins, Acc))
                end
            end
    end.

%% Eliminate redundant post-entry `(test cs, K; jne trap)` checks already proved in the straight-line entry block.
% local
xa_be_x64_drop_entry_dom_tests(Ir) ->
    Sp = xa_be_x64_fcs_split_pro(Ir, nil),
    case (Sp =:= nil orelse Sp =:= []) of
        true -> Ir;
        false ->
            Body = al_nth(2, Sp),
            Sm = xa_be_x64_fcs_save_maps(al_nth(1, Sp), #{}, #{}),
            Ix = xa_be_x64_sp_index_ir(Body, 0, #{}, nil),
            Cd = xa_be_x64_sp_cs_defs(al_car(Ix), 0, al_len(al_car(Ix)), al_cdr(Sm), #{}, #{}),
            SingleM = xa_be_x64_sp_single_cs_mask(al_car(Cd), [3, 12, 13, 14, 15], 0),
            LtM = xa_be_x64_pp_lbl_tails(Body, #{}),
            Proven = xa_be_x64_sp_entry_tests(Body, LtM, SingleM, 0, #{}, #{}),
            case (al_len(Proven) =:= 0) of
                true -> Ir;
                false -> xa_rev_prepend(al_nth(0, Sp), xa_be_x64_sp_drop_dom_tests(Body, LtM, Proven, nil, nil))
            end
    end.

%% True when `(0 lbl)` appears somewhere ahead in `xs` (ensures forward-only diamond threading).
% local
xa_be_x64_sp_lbl_ahead_p(Lbl, Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case ((al_car(al_car(Xs)) =:= 0) andalso (al_nth(1, al_car(Xs)) =:= Lbl)) of
            true -> true;
            false -> xa_be_x64_sp_lbl_ahead_p(Lbl, al_cdr(Xs))
        end
    end.

%% Thread a fast-path diamond branch `(1 d1 A) (24 d1 B) (31 d1 M) (3 5 off B) (10 d1 K) (5 "l" L_join)` past
%% `L_join`'s identical re-test `(0 L_join) (1 d2 A) (2 tmp 5 off) (24 d2 tmp) (31 d2 M) (10 d2 K) (5 "ge" L_full)`
%% directly to a fresh label right after `(5 "ge" L_full)` when `d2`, `tmp`, and flags die afterward.
% local
xa_be_x64_sp_thread_diamond(Xs, LtM, NextLbl, InsM, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            R1 = al_cdr(Xs),
            case ((Op =:= 0) andalso maps:is_key(al_nth(1, Ins), InsM)) of
                true -> Nlbl = maps:get(al_nth(1, Ins), InsM, nil),
                I1 = al_car(R1),
                I2 = al_car(al_cdr(R1)),
                I3 = al_car(al_cdr(al_cdr(R1))),
                I4 = al_car(al_cdr(al_cdr(al_cdr(R1)))),
                I5 = al_car(al_cdr(al_cdr(al_cdr(al_cdr(R1))))),
                I6 = al_car(al_cdr(al_cdr(al_cdr(al_cdr(al_cdr(R1)))))),
                Tail = al_cdr(al_cdr(al_cdr(al_cdr(al_cdr(al_cdr(R1)))))),
                xa_be_x64_sp_thread_diamond(
                    Tail,
                    LtM,
                    NextLbl,
                    maps:remove(al_nth(1, Ins), InsM),
                    [[0, Nlbl] | [I6 | [I5 | [I4 | [I3 | [I2 | [I1 | al_cons(Ins, Acc)]]]]]]]
                );
                false -> case ((Op =:= 1) andalso
                    (is_list(R1) andalso R1 =/= []) andalso
                    (al_car(al_car(R1)) =:= 24) andalso
                    (al_car(al_cdr(al_car(R1))) =:= al_car(al_cdr(Ins))) andalso
                    al_pairp(al_cdr(R1)) andalso
                    (al_car(al_car(al_cdr(R1))) =:= 31) andalso
                    (al_car(al_cdr(al_car(al_cdr(R1)))) =:= al_car(al_cdr(Ins))) andalso
                    al_pairp(al_cdr(al_cdr(R1))) andalso
                    (al_car(al_car(al_cdr(al_cdr(R1)))) =:= 3) andalso
                    (al_nth(1, al_car(al_cdr(al_cdr(R1)))) =:= 5) andalso
                    (al_nth(3, al_car(al_cdr(al_cdr(R1)))) =:= al_nth(2, al_car(R1))) andalso
                    al_pairp(al_cdr(al_cdr(al_cdr(R1)))) andalso
                    (al_car(al_car(al_cdr(al_cdr(al_cdr(R1))))) =:= 10) andalso
                    (al_car(al_cdr(al_car(al_cdr(al_cdr(al_cdr(R1)))))) =:= al_car(al_cdr(Ins))) andalso
                    al_pairp(al_cdr(al_cdr(al_cdr(al_cdr(R1))))) andalso
                    ((al_car(al_car(al_cdr(al_cdr(al_cdr(al_cdr(R1)))))) =:= 5) orelse
                        (al_car(al_car(al_cdr(al_cdr(al_cdr(al_cdr(R1)))))) =:= 6)) andalso
                    (al_car(al_cdr(al_car(al_cdr(al_cdr(al_cdr(al_cdr(R1))))))) =:= "l")) of
                    true -> A = al_nth(2, Ins),
                    B = al_nth(2, al_car(R1)),
                    M = al_nth(2, al_car(al_cdr(R1))),
                    Off = al_nth(2, al_car(al_cdr(al_cdr(R1)))),
                    K = al_nth(2, al_car(al_cdr(al_cdr(al_cdr(R1))))),
                    Jcc = al_car(al_cdr(al_cdr(al_cdr(al_cdr(R1))))),
                    Ljoin = al_nth(2, Jcc),
                    Jt = case ((not (A =:= B)) andalso
                        (not (A =:= al_car(al_cdr(Ins)))) andalso
                        (not (B =:= al_car(al_cdr(Ins)))) andalso
                        (not (A =:= 5)) andalso
                        (not (B =:= 5)) andalso
                        (not maps:is_key(Ljoin, InsM)) andalso
                        maps:is_key(Ljoin, LtM) andalso
                        al_truthy(xa_be_x64_sp_lbl_ahead_p(Ljoin, al_cdr(al_cdr(al_cdr(al_cdr(al_cdr(R1)))))))) of
                        true -> maps:get(Ljoin, LtM, nil);
                        false -> nil
                    end,
                    case ((is_list(Jt) andalso Jt =/= []) andalso
                        al_pairp(al_cdr(Jt)) andalso
                        al_pairp(al_cdr(al_cdr(Jt))) andalso
                        al_pairp(al_cdr(al_cdr(al_cdr(Jt)))) andalso
                        al_pairp(al_cdr(al_cdr(al_cdr(al_cdr(Jt))))) andalso
                        al_pairp(al_cdr(al_cdr(al_cdr(al_cdr(al_cdr(Jt)))))) andalso
                        al_truthy(begin
                            T1 = al_car(Jt),
                            T2 = al_car(al_cdr(Jt)),
                            T3 = al_car(al_cdr(al_cdr(Jt))),
                            T4 = al_car(al_cdr(al_cdr(al_cdr(Jt)))),
                            T5 = al_car(al_cdr(al_cdr(al_cdr(al_cdr(Jt))))),
                            T6 = al_car(al_cdr(al_cdr(al_cdr(al_cdr(al_cdr(Jt)))))),
                            After = al_cdr(al_cdr(al_cdr(al_cdr(al_cdr(al_cdr(Jt)))))),
                            case (al_car(T1) =:= 1) of
                                true ->
                                    case (al_nth(2, T1) =:= A) of
                                        true ->
                                            case (al_car(T2) =:= 2) of
                                                true ->
                                                    case (al_nth(2, T2) =:= 5) of
                                                        true ->
                                                            case (al_nth(3, T2) =:= Off) of
                                                                true ->
                                                                    case (not (al_car(al_cdr(T2)) =:= al_car(al_cdr(T1)))) of
                                                                        true ->
                                                                            case (al_car(T3) =:= 24) of
                                                                                true ->
                                                                                    case (al_car(al_cdr(T3)) =:= al_car(al_cdr(T1))) of
                                                                                        true ->
                                                                                            case (al_nth(2, T3) =:= al_car(al_cdr(T2))) of
                                                                                                true ->
                                                                                                    case (al_car(T4) =:= 31) of
                                                                                                        true ->
                                                                                                            case (al_car(al_cdr(T4)) =:= al_car(al_cdr(T1))) of
                                                                                                                true ->
                                                                                                                    case (al_nth(2, T4) =:= M) of
                                                                                                                        true ->
                                                                                                                            case (al_car(T5) =:= 10) of
                                                                                                                                true ->
                                                                                                                                    case (al_car(al_cdr(T5)) =:= al_car(al_cdr(T1))) of
                                                                                                                                        true ->
                                                                                                                                            case (al_nth(2, T5) =:= K) of
                                                                                                                                                true ->
                                                                                                                                                    case ((al_car(T6) =:= 5) orelse (al_car(T6) =:= 6)) of
                                                                                                                                                        true ->
                                                                                                                                                            case (al_car(al_cdr(T6)) =:= "ge") of
                                                                                                                                                                true ->
                                                                                                                                                                    case al_truthy(xa_be_x64_pp_overwrites_soon_p(al_car(al_cdr(T1)), After, LtM, 16)) of
                                                                                                                                                                        true ->
                                                                                                                                                                            case al_truthy(xa_be_x64_pp_overwrites_soon_p(al_car(al_cdr(T2)), After, LtM, 16)) of
                                                                                                                                                                                true ->
                                                                                                                                                                                    xa_be_x64_pp_flags_dead_p(After, 16);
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
                            end
                        end)) of
                        true ->
                            Nlbl_1 = NextLbl,
                            xa_be_x64_sp_thread_diamond(
                                al_cdr(al_cdr(al_cdr(al_cdr(al_cdr(R1))))),
                                LtM,
                                al_wrap((NextLbl + 1)),
                                al_put(InsM, Ljoin, Nlbl_1),
                                [[al_car(Jcc), "l", Nlbl_1] | [al_car(al_cdr(al_cdr(al_cdr(R1)))) | [al_car(al_cdr(al_cdr(R1))) | [al_car(al_cdr(R1)) | [al_car(R1) | al_cons(Ins, Acc)]]]]]
                            );
                        false -> xa_be_x64_sp_thread_diamond(R1, LtM, NextLbl, InsM, al_cons(Ins, Acc))
                    end;
                    false -> xa_be_x64_sp_thread_diamond(R1, LtM, NextLbl, InsM, al_cons(Ins, Acc))
                end
            end
    end.

%% Exact CFG BFS proving GPR `r` is never read before being overwritten or returned from index `start` in `v`.
%% Fails closed on indirect control flow (`op 59`/`60`), inline data (`46..49`), and non-scratch regs at `ret`.
% local
xa_be_x64_sp_reg_dead_bfs(V, N, LblM, R, SaveOffM, Work, Vis) ->
    case (Work =:= nil orelse Work =:= []) of
        true -> true;
        false ->
            I = al_car(Work),
            Rest = al_cdr(Work),
            case ((I < 0) orelse (I >= N) orelse maps:is_key(I, Vis)) of
                true -> xa_be_x64_sp_reg_dead_bfs(V, N, LblM, R, SaveOffM, Rest, Vis);
                false -> Vis1 = al_put(Vis, I, true),
                Ins = al_at(V, I),
                Op = al_car(Ins),
                case ((Op =:= 60) orelse
                    (Op =:= 59) orelse
                    (Op =:= 46) orelse
                    (Op =:= 47) orelse
                    (Op =:= 48) orelse
                    (Op =:= 49)) of
                    true -> nil;
                    false -> case (Op =:= 21) of
                        true -> case ((R =:= 10) orelse (R =:= 11)) of
                            true -> xa_be_x64_sp_reg_dead_bfs(V, N, LblM, R, SaveOffM, Rest, Vis1);
                            false -> nil
                        end;
                        false -> case (((Op =:= 7) orelse (Op =:= 8) orelse (Op =:= 9)) andalso
                            al_truthy(xa_be_x64_noreturn_rt_p(al_nth(1, Ins)))) of
                            true -> xa_be_x64_sp_reg_dead_bfs(V, N, LblM, R, SaveOffM, Rest, Vis1);
                            false -> case ((Op =:= 7) orelse (Op =:= 8)) of
                                true -> Tgt = case maps:is_key(al_nth(1, Ins), LblM) of
                                    true -> maps:get(al_nth(1, Ins), LblM, nil);
                                    false -> -1
                                end,
                                case (Tgt < 0) of
                                    true -> nil;
                                    false -> xa_be_x64_sp_reg_dead_bfs(V, N, LblM, R, SaveOffM, al_cons(Tgt, Rest), Vis1)
                                end;
                                false -> case ((Op =:= 5) orelse (Op =:= 6)) of
                                    true -> Tgt_1 = al_nth(2, Ins),
                                    case al_truthy(xa_be_x64_noreturn_rt_p(Tgt_1)) of
                                        true -> xa_be_x64_sp_reg_dead_bfs(V, N, LblM, R, SaveOffM, al_cons(al_wrap((I + 1)), Rest), Vis1);
                                        false -> case maps:is_key(Tgt_1, LblM) of
                                            true -> xa_be_x64_sp_reg_dead_bfs(
                                                V,
                                                N,
                                                LblM,
                                                R,
                                                SaveOffM,
                                                [maps:get(Tgt_1, LblM, nil) | al_cons(al_wrap((I + 1)), Rest)],
                                                Vis1
                                            );
                                            false -> nil
                                        end
                                    end;
                                    false -> case (Op =:= 9) of
                                        true -> case ((R =:= 3) orelse (R =:= 12) orelse (R =:= 13) orelse (R =:= 14) orelse (R =:= 15)) of
                                            true -> xa_be_x64_sp_reg_dead_bfs(V, N, LblM, R, SaveOffM, al_cons(al_wrap((I + 1)), Rest), Vis1);
                                            false -> nil
                                        end;
                                        false -> case (((Op =:= 1) orelse
                                                (Op =:= 2) orelse
                                                (Op =:= 14) orelse
                                                (Op =:= 38) orelse
                                                (Op =:= 135) orelse
                                                (Op =:= 143) orelse
                                                (Op =:= 245)) andalso
                                            (al_car(al_cdr(Ins)) =:= R) andalso
                                            (not (al_nth(2, Ins) =:= R))) of
                                            true -> xa_be_x64_sp_reg_dead_bfs(V, N, LblM, R, SaveOffM, Rest, Vis1);
                                            false -> case (((Op =:= 40) orelse
                                                    (Op =:= 42) orelse
                                                    (Op =:= 44) orelse
                                                    (Op =:= 120) orelse
                                                    (Op =:= 148) orelse
                                                    (Op =:= 187) orelse
                                                    (Op =:= 246) orelse
                                                    (Op =:= 247)) andalso
                                                (al_car(al_cdr(Ins)) =:= R) andalso
                                                (not (al_nth(2, Ins) =:= R)) andalso
                                                (not (al_nth(3, Ins) =:= R))) of
                                                true -> xa_be_x64_sp_reg_dead_bfs(V, N, LblM, R, SaveOffM, Rest, Vis1);
                                                false -> case ((Op =:= 4) andalso (al_car(al_cdr(Ins)) =:= R)) of
                                                    true -> xa_be_x64_sp_reg_dead_bfs(V, N, LblM, R, SaveOffM, Rest, Vis1);
                                                    false -> case (((Op =:= 27) orelse (Op =:= 163)) andalso
                                                        (al_car(al_cdr(Ins)) =:= R) andalso
                                                        (al_nth(2, Ins) =:= R)) of
                                                        true -> xa_be_x64_sp_reg_dead_bfs(V, N, LblM, R, SaveOffM, Rest, Vis1);
                                                        false -> case ((Ins =:= [1, 4, 5]) orelse (Ins =:= [19, 5])) of
                                                            true -> xa_be_x64_sp_reg_dead_bfs(V, N, LblM, R, SaveOffM, al_cons(al_wrap((I + 1)), Rest), Vis1);
                                                            false -> case (not ((xa_be_x64_crf_ins_cs_mask(Ins) band al_wrap((1 bsl (R band 63)))) =:= 0)) of
                                                                true -> nil;
                                                                false -> xa_be_x64_sp_reg_dead_bfs(V, N, LblM, R, SaveOffM, al_cons(al_wrap((I + 1)), Rest), Vis1)
                                                            end
                                                        end
                                                    end
                                                end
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

%% Fold `(148 r B X 0 D1) (142 r 0 0) (11 X D2) (163 c c) (148 r X B 0 0) (136 r 0 c)` into `(136 r (D2-D1) c)`
%% using exact CFG deadness for callee-saved `X`, plus local duplicate `[rbp+off]` reload and `add+lea` folding.
%% Clause (b) requires non-nil `bad-m` (proving zero `rbp`/`rsp` escapes) and `off` absent from `bad-m`.
% local
xa_be_x64_sp_post_polish(V, I, N, LblM, LtM, BadM, Acc) ->
    case (I >= N) of
        true -> lists:reverse(Acc);
        false ->
            Ins = al_at(V, I),
            Op = al_car(Ins),
            case ((Op =:= 148) andalso
                (al_nth(4, Ins) =:= 0) andalso
                (al_wrap((I + 5)) < N) andalso
                al_truthy(begin
                    R = al_car(al_cdr(Ins)),
                    B = al_nth(2, Ins),
                    X = al_nth(3, Ins),
                    D1 = al_nth(5, Ins),
                    St1 = al_at(V, al_wrap((I + 1))),
                    Addi = al_at(V, al_wrap((I + 2))),
                    Zro = al_at(V, al_wrap((I + 3))),
                    Lea2 = al_at(V, al_wrap((I + 4))),
                    St2 = al_at(V, al_wrap((I + 5))),
                    case (al_car(St1) =:= 142) of
                        true ->
                            case (al_nth(1, St1) =:= R) of
                                true ->
                                    case (al_nth(2, St1) =:= 0) of
                                        true ->
                                            case (al_car(Addi) =:= 11) of
                                                true ->
                                                    case (al_car(al_cdr(Addi)) =:= X) of
                                                        true ->
                                                            case (al_car(Zro) =:= 163) of
                                                                true ->
                                                                    case (al_car(al_cdr(Zro)) =:= al_nth(2, Zro)) of
                                                                        true ->
                                                                            case (not (al_car(al_cdr(Zro)) =:= R)) of
                                                                                true ->
                                                                                    case (al_car(Lea2) =:= 148) of
                                                                                        true ->
                                                                                            case (al_car(al_cdr(Lea2)) =:= R) of
                                                                                                true ->
                                                                                                    case (al_nth(4, Lea2) =:= 0) of
                                                                                                        true ->
                                                                                                            case (al_nth(5, Lea2) =:= 0) of
                                                                                                                true ->
                                                                                                                    case (((al_nth(2, Lea2) =:= X) andalso (al_nth(3, Lea2) =:= B)) orelse
                                                                                                                        ((al_nth(2, Lea2) =:= B) andalso (al_nth(3, Lea2) =:= X))) of
                                                                                                                        true ->
                                                                                                                            case (al_car(St2) =:= 136) of
                                                                                                                                true ->
                                                                                                                                    case (al_nth(1, St2) =:= R) of
                                                                                                                                        true ->
                                                                                                                                            case (al_nth(2, St2) =:= 0) of
                                                                                                                                                true ->
                                                                                                                                                    case (al_nth(3, St2) =:= al_car(al_cdr(Zro))) of
                                                                                                                                                        true ->
                                                                                                                                                            case (not (R =:= B)) of
                                                                                                                                                                true ->
                                                                                                                                                                    case (not (R =:= X)) of
                                                                                                                                                                        true ->
                                                                                                                                                                            case ((X =:= 3) orelse (X =:= 12) orelse (X =:= 13) orelse (X =:= 14) orelse (X =:= 15)) of
                                                                                                                                                                                true ->
                                                                                                                                                                                    case al_truthy(xa_be_x64_i32_fits((al_nth(2, Addi) - D1))) of
                                                                                                                                                                                        true ->
                                                                                                                                                                                            case al_truthy(xa_be_x64_sp_reg_dead_bfs(V, N, LblM, X, nil, [al_wrap((I + 6))], #{})) of
                                                                                                                                                                                                true ->
                                                                                                                                                                                                    xa_be_x64_pp_flags_dead_p(xa_be_x64_sp_vec_tail(V, al_wrap((I + 6)), N, nil), 16);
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
                            end;
                        false -> nil
                    end
                end)) of
                true -> R_1 = al_car(al_cdr(Ins)),
                D1_1 = al_nth(5, Ins),
                St1_1 = al_at(V, al_wrap((I + 1))),
                D2 = al_nth(2, al_at(V, al_wrap((I + 2)))),
                Zro_1 = al_at(V, al_wrap((I + 3))),
                xa_be_x64_sp_post_polish(
                    V,
                    al_wrap((I + 6)),
                    N,
                    LblM,
                    LtM,
                    BadM,
                    [[136, R_1, (D2 - D1_1), al_car(al_cdr(Zro_1))] | [Zro_1 | [St1_1 | al_cons(Ins, Acc)]]]
                );
                false -> case ((not (BadM =:= nil orelse BadM =:= [])) andalso
                    (Op =:= 2) andalso
                    (al_nth(2, Ins) =:= 5) andalso
                    (al_wrap((I + 5)) < N) andalso
                    al_truthy(begin
                        D = al_car(al_cdr(Ins)),
                        Off = al_nth(3, Ins),
                        I1 = al_at(V, al_wrap((I + 1))),
                        I2 = al_at(V, al_wrap((I + 2))),
                        I3 = al_at(V, al_wrap((I + 3))),
                        I4 = al_at(V, al_wrap((I + 4))),
                        I5 = al_at(V, al_wrap((I + 5))),
                        case (not maps:is_key(Off, BadM)) of
                            true ->
                                case (not (D =:= 11)) of
                                    true ->
                                        case (not (D =:= 4)) of
                                            true ->
                                                case (not (D =:= 5)) of
                                                    true ->
                                                        case (al_car(I1) =:= 31) of
                                                            true ->
                                                                case (al_car(al_cdr(I1)) =:= D) of
                                                                    true ->
                                                                        case (al_car(I2) =:= 2) of
                                                                            true ->
                                                                                case (al_nth(2, I2) =:= 5) of
                                                                                    true ->
                                                                                        case (not (al_car(al_cdr(I2)) =:= D)) of
                                                                                            true ->
                                                                                                case (not (al_car(al_cdr(I2)) =:= 11)) of
                                                                                                    true ->
                                                                                                        case (al_car(I3) =:= 148) of
                                                                                                            true ->
                                                                                                                case (al_car(al_cdr(I3)) =:= 11) of
                                                                                                                    true ->
                                                                                                                        case (al_nth(3, I3) =:= D) of
                                                                                                                            true ->
                                                                                                                                case (not (al_nth(2, I3) =:= D)) of
                                                                                                                                    true ->
                                                                                                                                        case (not (al_nth(2, I3) =:= 4)) of
                                                                                                                                            true ->
                                                                                                                                                case (not (al_nth(2, I3) =:= 5)) of
                                                                                                                                                    true ->
                                                                                                                                                        case (not (al_nth(2, I3) =:= 11)) of
                                                                                                                                                            true ->
                                                                                                                                                                case (al_car(I4) =:= 144) of
                                                                                                                                                                    true ->
                                                                                                                                                                        case (al_nth(1, I4) =:= 11) of
                                                                                                                                                                            true ->
                                                                                                                                                                                case (al_nth(3, I4) =:= al_car(al_cdr(I2))) of
                                                                                                                                                                                    true ->
                                                                                                                                                                                        case (I5 =:= Ins) of
                                                                                                                                                                                            true ->
                                                                                                                                                                                                xa_be_x64_pp_flags_dead_p(xa_be_x64_sp_vec_tail(V, al_wrap((I + 6)), N, nil), 16);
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
                        end
                    end)) of
                    true -> D_1 = al_car(al_cdr(Ins)),
                    I1_1 = al_at(V, al_wrap((I + 1))),
                    I2_1 = al_at(V, al_wrap((I + 2))),
                    I3_1 = al_at(V, al_wrap((I + 3))),
                    I4_1 = al_at(V, al_wrap((I + 4))),
                    xa_be_x64_sp_post_polish(
                        V,
                        al_wrap((I + 6)),
                        N,
                        LblM,
                        LtM,
                        BadM,
                        [I4_1 | [[148, 11, al_nth(2, I3_1), 11, al_nth(4, I3_1), al_nth(5, I3_1)] | [I2_1 | [[31, 11, al_nth(2, I1_1)] | [[1, 11, D_1] | al_cons(Ins, Acc)]]]]]
                    );
                    false -> case ((Op =:= 11) andalso
                        (not (al_car(al_cdr(Ins)) =:= 4)) andalso
                        (not (al_car(al_cdr(Ins)) =:= 5)) andalso
                        (not al_null(xa_be_x64_sp_try_add_lea_fold(V, I, N, LtM)))) of
                        true -> M = xa_be_x64_sp_try_add_lea_fold(V, I, N, LtM),
                        xa_be_x64_sp_post_polish(V, al_cdr(M), N, LblM, LtM, BadM, (al_car(M) ++ Acc));
                        false -> xa_be_x64_sp_post_polish(V, al_wrap((I + 1)), N, LblM, LtM, BadM, al_cons(Ins, Acc))
                    end
                end
            end
    end.

%% Scan up to 5 `r`-free ops after `(11 r imm1)` for `(148 r b r 0 imm2)` (folding `imm1` into the `lea` disp).
% local
xa_be_x64_sp_try_add_lea_fold(V, I, N, LtM) ->
    Ins = al_at(V, I),
    R = al_car(al_cdr(Ins)),
    Imm1 = al_nth(2, Ins),
    case (not al_truthy(xa_be_x64_pp_flags_dead_p(xa_be_x64_sp_vec_tail(V, al_wrap((I + 1)), N, nil), 16))) of
        true -> nil;
        false -> xa_be_x64_sp_scan_add_lea(V, al_wrap((I + 1)), N, R, Imm1, LtM, 5, nil)
    end.

%% Helper walk for `xa-be-x64-sp-try-add-lea-fold`.
% local
% -spec xa_be_x64_sp_scan_add_lea(any(), any(), any(), any(), any(), any(), integer(), any()) -> any().
xa_be_x64_sp_scan_add_lea(V, J, N, R, Imm1, LtM, Fuel, Acc) ->
    case ((J >= N) orelse (Fuel =< 0)) of
        true -> nil;
        false ->
            Ins = al_at(V, J),
            Op = al_car(Ins),
            case ((Op =:= 148) andalso
                (al_car(al_cdr(Ins)) =:= R) andalso
                (al_nth(4, Ins) =:= 0) andalso
                (((al_nth(3, Ins) =:= R) andalso (not (al_nth(2, Ins) =:= R))) orelse
                    ((al_nth(2, Ins) =:= R) andalso (not (al_nth(3, Ins) =:= R)))) andalso
                al_truthy(begin
                    B = case (al_nth(3, Ins) =:= R) of
                        true -> al_nth(2, Ins);
                        false -> al_nth(3, Ins)
                    end,
                    D2 = (Imm1 + al_nth(5, Ins)),
                    case al_truthy(xa_be_x64_i32_fits(D2)) of
                        true ->
                            (not ((B =:= 5) andalso (D2 < 0)));
                        false -> nil
                    end
                end)) of
                true -> B_1 = case (al_nth(3, Ins) =:= R) of
                    true -> al_nth(2, Ins);
                    false -> al_nth(3, Ins)
                end,
                al_cons(al_cons([148, R, B_1, R, 0, (Imm1 + al_nth(5, Ins))], Acc), al_wrap((J + 1)));
                false -> case (((Op =:= 4) orelse (Op =:= 10) orelse (Op =:= 11) orelse (Op =:= 12)) andalso
                    (not (al_car(al_cdr(Ins)) =:= R))) of
                    true -> xa_be_x64_sp_scan_add_lea(
                        V,
                        al_wrap((J + 1)),
                        N,
                        R,
                        Imm1,
                        LtM,
                        al_wrap((Fuel - 1)),
                        al_cons(Ins, Acc)
                    );
                    false -> case ((Op =:= 22) andalso (not (al_car(al_cdr(Ins)) =:= R)) andalso (not (al_nth(2, Ins) =:= R))) of
                        true -> xa_be_x64_sp_scan_add_lea(
                            V,
                            al_wrap((J + 1)),
                            N,
                            R,
                            Imm1,
                            LtM,
                            al_wrap((Fuel - 1)),
                            al_cons(Ins, Acc)
                        );
                        false -> case (((Op =:= 5) orelse (Op =:= 6)) andalso al_truthy(xa_be_x64_sp_trap_lbl_p(al_nth(2, Ins), LtM))) of
                            true -> xa_be_x64_sp_scan_add_lea(
                                V,
                                al_wrap((J + 1)),
                                N,
                                R,
                                Imm1,
                                LtM,
                                al_wrap((Fuel - 1)),
                                al_cons(Ins, Acc)
                            );
                            false -> nil
                        end
                    end
                end
            end
    end.

%% Framed `no-tc`+`noguard` spill optimization: base-add remat/fold, free NHR cs promotion, redundant diamond threading,
%% entry-dominated alignment-check elision, and post-polish (dead-cs lea-delta, dup-reload, add+lea).
%% Fails closed if `ir` contains any indirect register jump (`op 60`).
xa_be_x64_framed_raw_opt(Ir, AllowP) ->
    case ((Ir =:= nil orelse Ir =:= []) orelse
        (not al_truthy(AllowP)) orelse
        al_truthy(xa_be_x64_ext_has_indirect_p(Ir))) of
        true -> Ir;
        false ->
            Ir1 = xa_be_x64_remat_add_spills(Ir),
            Ir2 = xa_be_x64_promote_one_spill(Ir1),
            Ir3 = xa_be_x64_drop_entry_dom_tests(Ir2),
            Lt = xa_be_x64_pp_lbl_tails(Ir3, #{}),
            Mx = al_wrap((xa_be_x64_sp_max_lbl(Ir3, 100000) + 1)),
            Ir4 = xa_be_x64_sp_thread_diamond(Ir3, Lt, Mx, #{}, nil),
            Sp4 = xa_be_x64_fcs_split_pro(Ir4, nil),
            Sc4 = case (Sp4 =:= nil orelse Sp4 =:= []) of
                true -> nil;
                false -> xa_be_x64_sp_scan_rbp(al_nth(2, Sp4), #{}, #{})
            end,
            Bad4 = case (Sc4 =:= nil orelse Sc4 =:= []) of
                true -> nil;
                false -> al_car(Sc4)
            end,
            Ix = xa_be_x64_sp_index_ir(Ir4, 0, #{}, nil),
            Lt4 = xa_be_x64_pp_lbl_tails(Ir4, #{}),
            xa_be_x64_sp_post_polish(al_car(Ix), 0, al_len(al_car(Ix)), al_cdr(Ix), Lt4, Bad4, nil)
    end.

%% Fold `(23 d s)` (`add d, s`) into a directly following `[d+disp]` load or store as a scale-1 SIB op when `d` and flags die.
xa_be_x64_lv_fold_add_sib(D, S, O0, L0) ->
    case ((D =:= 4) orelse
        (D =:= 5) orelse
        (S =:= 4) orelse
        (S =:= 5) orelse
        (not ((L0 band 65536) =:= 0))) of
        true -> nil;
        false ->
            Op0 = al_car(O0),
            DDead = ((L0 band al_wrap((1 bsl (D band 63)))) =:= 0),
            case (((Op0 =:= 11) orelse (Op0 =:= 12)) andalso
                (al_nth(1, O0) =:= D) andalso
                al_truthy(begin
                    Dp = case (Op0 =:= 11) of
                        true -> al_nth(2, O0);
                        false -> al_wrap((0 - al_nth(2, O0)))
                    end,
                    xa_be_x64_i32_fits(Dp)
                end)) of
                true -> [
                    148,
                    D,
                    D,
                    S,
                    0,
                    case (Op0 =:= 11) of
                        true -> al_nth(2, O0);
                        false -> al_wrap((0 - al_nth(2, O0)))
                    end
                ];
                false -> case ((Op0 =:= 14) andalso
                    (al_nth(2, O0) =:= D) andalso
                    ((al_nth(1, O0) =:= D) orelse al_truthy(DDead)) andalso
                    (not (al_nth(1, O0) =:= 4)) andalso
                    (not (al_nth(1, O0) =:= 5)) andalso
                    al_truthy(xa_be_x64_i32_fits(al_nth(3, O0)))) of
                    true -> [148, al_nth(1, O0), D, S, 0, al_nth(3, O0)];
                    false -> case (((Op0 =:= 2) orelse (Op0 =:= 38)) andalso
                        (al_nth(2, O0) =:= D) andalso
                        ((al_nth(1, O0) =:= D) orelse al_truthy(DDead)) andalso
                        al_truthy(xa_be_x64_i32_fits(al_nth(3, O0)))) of
                        true -> Nop = case (Op0 =:= 2) of
                            true -> 187;
                            false -> 40
                        end,
                        Dp_1 = al_nth(3, O0),
                        case (Dp_1 =:= 0) of
                            true -> [Nop, al_nth(1, O0), D, S];
                            false -> [Nop, al_nth(1, O0), D, S, Dp_1]
                        end;
                        false -> case (((Op0 =:= 3) orelse (Op0 =:= 39)) andalso
                            (al_nth(1, O0) =:= D) andalso
                            al_truthy(DDead) andalso
                            (not (al_nth(3, O0) =:= D)) andalso
                            al_truthy(xa_be_x64_i32_fits(al_nth(2, O0)))) of
                            true -> Nop_1 = case (Op0 =:= 3) of
                                true -> 188;
                                false -> 41
                            end,
                            Dp_2 = al_nth(2, O0),
                            case (Dp_2 =:= 0) of
                                true -> [Nop_1, D, S, al_nth(3, O0)];
                                false -> [Nop_1, D, S, al_nth(3, O0), Dp_2]
                            end;
                            false -> nil
                        end
                    end
                end
            end
    end.

%% Fold `(34 a k)` (k in 1..3) into following `(23 d b)`, `(148 d b i 0 disp)`, or (k=3) `(187/188)` scaled SIB op.
xa_be_x64_lv_fold_shl_add(A, K, O0, L0) ->
    case ((not is_number(K)) orelse
        (K < 1) orelse
        (K > 3) orelse
        (A =:= 4) orelse
        (A =:= 5) orelse
        (not ((L0 band 65536) =:= 0))) of
        true -> nil;
        false ->
            Op0 = al_car(O0),
            Ad = ((L0 band al_wrap((1 bsl (A band 63)))) =:= 0),
            case (Op0 =:= 23) of
                true -> D = al_nth(1, O0),
                B = al_nth(2, O0),
                case ((D =:= 4) orelse (D =:= 5) orelse (B =:= 4) orelse (B =:= 5) orelse (D =:= B)) of
                    true -> nil;
                    false -> case (D =:= A) of
                        true -> [148, A, B, A, K, 0];
                        false -> case ((B =:= A) andalso al_truthy(Ad)) of
                            true -> [148, D, D, A, K, 0];
                            false -> nil
                        end
                    end
                end;
                false -> case ((Op0 =:= 148) andalso
                    (al_nth(4, O0) =:= 0) andalso
                    ((al_nth(1, O0) =:= A) orelse al_truthy(Ad))) of
                    true -> B_1 = al_nth(2, O0),
                    Ix = al_nth(3, O0),
                    Other = case ((Ix =:= A) andalso (not (B_1 =:= A))) of
                        true -> B_1;
                        false -> case ((B_1 =:= A) andalso (not (Ix =:= A))) of
                            true -> Ix;
                            false -> -1
                        end
                    end,
                    case ((Other < 0) orelse (Other =:= 5)) of
                        true -> nil;
                        false -> [148, al_nth(1, O0), Other, A, K, al_nth(5, O0)]
                    end;
                    false -> case ((K =:= 3) andalso (Op0 =:= 187) andalso ((al_nth(1, O0) =:= A) orelse al_truthy(Ad))) of
                        true -> B_2 = al_nth(2, O0),
                        Ix_1 = al_nth(3, O0),
                        Dp = xa_idx_disp(O0),
                        Other_1 = case ((Ix_1 =:= A) andalso (not (B_2 =:= A))) of
                            true -> B_2;
                            false -> case ((B_2 =:= A) andalso (not (Ix_1 =:= A))) of
                                true -> Ix_1;
                                false -> -1
                            end
                        end,
                        case ((Other_1 < 0) orelse (Other_1 =:= 5)) of
                            true -> nil;
                            false -> case (Dp =:= 0) of
                                true -> [44, al_nth(1, O0), Other_1, A];
                                false -> [44, al_nth(1, O0), Other_1, A, Dp]
                            end
                        end;
                        false -> case ((K =:= 3) andalso (Op0 =:= 188) andalso al_truthy(Ad) andalso (not (al_nth(3, O0) =:= A))) of
                            true -> B_3 = al_nth(1, O0),
                            Ix_2 = al_nth(2, O0),
                            Dp_1 = xa_idx_disp(O0),
                            Other_2 = case ((Ix_2 =:= A) andalso (not (B_3 =:= A))) of
                                true -> B_3;
                                false -> case ((B_3 =:= A) andalso (not (Ix_2 =:= A))) of
                                    true -> Ix_2;
                                    false -> -1
                                end
                            end,
                            case ((Other_2 < 0) orelse (Other_2 =:= 5)) of
                                true -> nil;
                                false -> case (Dp_1 =:= 0) of
                                    true -> [45, Other_2, A, al_nth(3, O0)];
                                    false -> [45, Other_2, A, al_nth(3, O0), Dp_1]
                                end
                            end;
                            false -> nil
                        end
                    end
                end
            end
    end.

%% Fold `(148 d b idx sc disp1)` into a directly following displacement add/lea or matching-scale SIB load/store.
xa_be_x64_lv_fold_leasib(Ins, O0, L0) ->
    D = al_nth(1, Ins),
    B = al_nth(2, Ins),
    Ix = al_nth(3, Ins),
    Sc = al_nth(4, Ins),
    Dp1 = al_nth(5, Ins),
    Op0 = al_car(O0),
    DDead = ((L0 band al_wrap((1 bsl (D band 63)))) =:= 0),
    case ((B =:= 5) orelse (Ix =:= 4) orelse (Ix =:= 5)) of
        true -> nil;
        false -> case (((Op0 =:= 11) orelse (Op0 =:= 12)) andalso
            (al_nth(1, O0) =:= D) andalso
            ((L0 band 65536) =:= 0)) of
            true -> Sum = (Dp1 + case (Op0 =:= 11) of
    true -> al_nth(2, O0);
    false -> al_wrap((0 - al_nth(2, O0)))
end),
            case al_truthy(xa_be_x64_i32_fits(Sum)) of
                true -> [148, D, B, Ix, Sc, Sum];
                false -> nil
            end;
            false -> case ((Op0 =:= 14) andalso
                (al_nth(2, O0) =:= D) andalso
                ((al_nth(1, O0) =:= D) orelse al_truthy(DDead)) andalso
                (not (al_nth(1, O0) =:= 4)) andalso
                (not (al_nth(1, O0) =:= 5)) andalso
                al_truthy(xa_be_x64_i32_fits((Dp1 + al_nth(3, O0))))) of
                true -> [148, al_nth(1, O0), B, Ix, Sc, (Dp1 + al_nth(3, O0))];
                false -> case (((Op0 =:= 2) orelse (Op0 =:= 38) orelse (Op0 =:= 135) orelse (Op0 =:= 245)) andalso
                    (al_nth(2, O0) =:= D) andalso
                    ((al_nth(1, O0) =:= D) orelse al_truthy(DDead)) andalso
                    al_truthy(xa_be_x64_i32_fits((Dp1 + al_nth(3, O0))))) of
                    true -> Sum_1 = (Dp1 + al_nth(3, O0)),
                    Nop = case ((Op0 =:= 2) andalso (Sc =:= 3)) of
                        true -> 44;
                        false -> case ((Op0 =:= 2) andalso (Sc =:= 0)) of
                            true -> 187;
                            false -> case ((Op0 =:= 38) andalso (Sc =:= 0)) of
                                true -> 40;
                                false -> case ((Op0 =:= 245) andalso (Sc =:= 0)) of
                                    true -> 246;
                                    false -> case ((Op0 =:= 135) andalso (Sc =:= 2)) of
                                        true -> 42;
                                        false -> case ((Op0 =:= 135) andalso (Sc =:= 0)) of
                                            true -> 247;
                                            false -> 0
                                        end
                                    end
                                end
                            end
                        end
                    end,
                    case (Nop =:= 0) of
                        true -> nil;
                        false -> case (Sum_1 =:= 0) of
                            true -> [Nop, al_nth(1, O0), B, Ix];
                            false -> [Nop, al_nth(1, O0), B, Ix, Sum_1]
                        end
                    end;
                    false -> case (((Op0 =:= 3) orelse (Op0 =:= 39) orelse (Op0 =:= 136)) andalso
                        (al_nth(1, O0) =:= D) andalso
                        al_truthy(DDead) andalso
                        (not (al_nth(3, O0) =:= D)) andalso
                        al_truthy(xa_be_x64_i32_fits((Dp1 + al_nth(2, O0))))) of
                        true -> Sum_2 = (Dp1 + al_nth(2, O0)),
                        Nop_1 = case ((Op0 =:= 3) andalso (Sc =:= 3)) of
                            true -> 45;
                            false -> case ((Op0 =:= 3) andalso (Sc =:= 0)) of
                                true -> 188;
                                false -> case ((Op0 =:= 39) andalso (Sc =:= 0)) of
                                    true -> 41;
                                    false -> case ((Op0 =:= 136) andalso (Sc =:= 2)) of
                                        true -> 43;
                                        false -> case ((Op0 =:= 136) andalso (Sc =:= 0)) of
                                            true -> 248;
                                            false -> 0
                                        end
                                    end
                                end
                            end
                        end,
                        case (Nop_1 =:= 0) of
                            true -> nil;
                            false -> case (Sum_2 =:= 0) of
                                true -> [Nop_1, B, Ix, al_nth(3, O0)];
                                false -> [Nop_1, B, Ix, al_nth(3, O0), Sum_2]
                            end
                        end;
                        false -> nil
                    end
                end
            end
        end
    end.

%% Match 1..2 consecutive integer `jcc` ops whose targets keep `r` dead for `shl`+`cmp` chain elision.
% local
xa_be_x64_lv_shl_cmp_jccs(R, Xs, Ls, LblToBid, LiveInM, Jn, Acc) ->
    case ((Jn > 0) andalso
        (is_list(Xs) andalso Xs =/= []) andalso
        al_truthy(begin
            X = al_car(Xs),
            case ((al_car(X) =:= 5) orelse (al_car(X) =:= 6)) of
                true ->
                    case al_truthy(xa_be_x64_invertible_cc_p(al_nth(1, X))) of
                        true ->
                            begin
                                Tin = xa_be_x64_lv_tgt_in(al_nth(2, X), LblToBid, LiveInM),
                                ((Tin >= 0) andalso ((Tin band al_wrap((1 bsl (R band 63)))) =:= 0))
                            end;
                        false -> nil
                    end;
                false -> nil
            end
        end)) of
        true ->
            xa_be_x64_lv_shl_cmp_jccs(
                R,
                al_cdr(Xs),
                al_cdr(Ls),
                LblToBid,
                LiveInM,
                al_wrap((Jn - 1)),
                al_cons(al_car(Xs), Acc)
            );
        false -> [Acc, Xs, Ls]
    end.

%% Match 1..8 `(10 r K_i)` + `jcc` comparisons right after zero-extended load + `shl r, k` (k in 1..3) with `r` dead at
%% every exit, returning `(list rev-rewritten live-after tail-out tail-lives)` or nil.
xa_be_x64_lv_shl_cmp_chain(R, K, Mask, Xs, Ls, LblToBid, LiveInM, N, Acc) ->
    case ((N =< 0) orelse (Xs =:= nil orelse Xs =:= [])) of
        true -> nil;
        false ->
            X = al_car(Xs),
            Lx = al_car(Ls),
            case ((al_car(X) =:= 10) andalso
                (al_nth(1, X) =:= R) andalso
                al_truthy(begin
                    Imm = al_nth(2, X),
                    (is_number(Imm) andalso (Imm >= 0) andalso ((Imm band Mask) =:= 0))
                end)) of
                true ->
                    Ncmp = [10, R, (al_nth(2, X) bsr (K band 63))],
                    case ((Lx band al_wrap((1 bsl (R band 63)))) =:= 0) of
                        true ->
                            case (al_null(al_cdr(Xs)) orelse
                                (not ((al_car(al_car(al_cdr(Xs))) =:= 5) orelse (al_car(al_car(al_cdr(Xs))) =:= 6))) orelse
                                al_truthy(xa_be_x64_invertible_cc_p(al_nth(1, al_car(al_cdr(Xs)))))) of
                                true -> [al_cons(Ncmp, Acc), Lx, al_cdr(Xs), al_cdr(Ls)];
                                false -> nil
                            end;
                        false ->
                            Jr = xa_be_x64_lv_shl_cmp_jccs(R, al_cdr(Xs), al_cdr(Ls), LblToBid, LiveInM, 2, al_cons(Ncmp, Acc)),
                            case (al_nth(1, Jr) =:= al_cdr(Xs)) of
                                true -> nil;
                                false ->
                                    xa_be_x64_lv_shl_cmp_chain(
                                        R,
                                        K,
                                        Mask,
                                        al_nth(1, Jr),
                                        al_nth(2, Jr),
                                        LblToBid,
                                        LiveInM,
                                        al_wrap((N - 1)),
                                        al_nth(0, Jr)
                                    )
                            end
                    end;
                false -> nil
            end
    end.

%% Return written-GPR bitmask for pure store-free/call-free GPR op inside a cold negative-index stub, or -1 if disallowed.
% local
xa_be_x64_cc_stub_w(Ins) ->
    Op = al_car(Ins),
    case Op of
        AlCase_1 when AlCase_1 =:= 10; AlCase_1 =:= 22; AlCase_1 =:= 28 -> 0;
        AlCase_2 when AlCase_2 =:= 1; AlCase_2 =:= 4; AlCase_2 =:= 11; AlCase_2 =:= 12; AlCase_2 =:= 14; AlCase_2 =:= 23; AlCase_2 =:= 24; AlCase_2 =:= 25; AlCase_2 =:= 26; AlCase_2 =:= 27; AlCase_2 =:= 31; AlCase_2 =:= 32; AlCase_2 =:= 33; AlCase_2 =:= 34; AlCase_2 =:= 35; AlCase_2 =:= 36; AlCase_2 =:= 141; AlCase_2 =:= 148; AlCase_2 =:= 163 -> al_wrap((1 bsl (al_nth(1, Ins) band 63)));
        140 -> al_wrap((1 bsl (al_nth(2, Ins) band 63)));
        _ -> -1
    end.

%% Walk at most `lim` pure ops after `(5/6 cc L_cold)` to find an immediate local label `(0 L_ret)` and return `(L_ret . wmask)`.
% local
xa_be_x64_cc_bridge(Xs, Lim, Wmask) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse (Lim < 0)) of
        true -> nil;
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            case (Op =:= 0) of
                true -> case al_truthy(xa_be_x64_peep_local_lbl_p(al_car(al_cdr(Ins)))) of
                    true -> al_cons(al_car(al_cdr(Ins)), Wmask);
                    false -> nil
                end;
                false -> case (Lim =:= 0) of
                    true -> nil;
                    false -> W = xa_be_x64_cc_stub_w(Ins),
                    case (W < 0) of
                        true -> nil;
                        false -> xa_be_x64_cc_bridge(al_cdr(Xs), al_wrap((Lim - 1)), (Wmask bor W))
                    end
                end
            end
    end.

%% Walk at most `lim` pure store-free/call-free ops from `(0 L_cold)` to its return jump `(5/6/7 ... L_ret)`.
% local
xa_be_x64_cc_stub_end(Xs, Lim, Wmask) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse (Lim =< 0)) of
        true -> nil;
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            case (((Op =:= 5) orelse (Op =:= 6)) andalso al_truthy(xa_be_x64_peep_local_lbl_p(al_nth(2, Ins)))) of
                true -> al_cons(al_nth(2, Ins), Wmask);
                false -> case ((Op =:= 7) andalso al_truthy(xa_be_x64_peep_local_lbl_p(al_car(al_cdr(Ins))))) of
                    true -> al_cons(al_car(al_cdr(Ins)), Wmask);
                    false -> W = xa_be_x64_cc_stub_w(Ins),
                    case (W < 0) of
                        true -> nil;
                        false -> xa_be_x64_cc_stub_end(al_cdr(Xs), al_wrap((Lim - 1)), (Wmask bor W))
                    end
                end
            end
    end.

%% Single linear scan collecting label positions, no-fallthrough flags, jump counts, bridges, and pure cold stubs.
% local
xa_be_x64_cc_scan(Xs, Idx, PrevNf, PosM, NfM, JcntM, BadM, BrM, StM) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> al_vec([PosM, NfM, JcntM, BadM, BrM, StM]);
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            R1 = al_cdr(Xs),
            case ((Op =:= 60) orelse (Op =:= 46)) of
                true -> nil;
                false -> case (Op =:= 0) of
                    true -> Lbl = al_car(al_cdr(Ins)),
                    Pm1 = al_put(PosM, Lbl, Idx),
                    Nf1 = case al_truthy(PrevNf) of
                        true -> al_put(NfM, Lbl, true);
                        false -> NfM
                    end,
                    St1 = case (al_truthy(PrevNf) andalso al_truthy(xa_be_x64_peep_local_lbl_p(Lbl))) of
                        true ->
                            Se = xa_be_x64_cc_stub_end(R1, 8, 0),
                            case (Se =:= nil orelse Se =:= []) of
                                true -> StM;
                                false -> al_put(StM, Lbl, Se)
                            end;
                        false -> StM
                    end,
                    xa_be_x64_cc_scan(R1, al_wrap((Idx + 1)), nil, Pm1, Nf1, JcntM, BadM, BrM, St1);
                    false -> case ((Op =:= 5) orelse (Op =:= 6)) of
                        true -> Tgt = al_nth(2, Ins),
                        Jc1 = al_put(JcntM, Tgt, al_wrap((case maps:is_key(Tgt, JcntM) of
    true -> maps:get(Tgt, JcntM, nil);
    false -> 0
end + 1))),
                        Br1 = case (al_truthy(xa_be_x64_peep_local_lbl_p(Tgt)) andalso (not maps:is_key(Tgt, BrM))) of
                            true ->
                                B = xa_be_x64_cc_bridge(R1, 4, 0),
                                case (B =:= nil orelse B =:= []) of
                                    true -> BrM;
                                    false -> al_put(BrM, Tgt, B)
                                end;
                            false -> BrM
                        end,
                        xa_be_x64_cc_scan(R1, al_wrap((Idx + 1)), nil, PosM, NfM, Jc1, BadM, Br1, StM);
                        false -> case (Op =:= 7) of
                            true -> Tgt_1 = al_car(al_cdr(Ins)),
                            xa_be_x64_cc_scan(
                                R1,
                                al_wrap((Idx + 1)),
                                true,
                                PosM,
                                NfM,
                                al_put(JcntM, Tgt_1, al_wrap((case maps:is_key(Tgt_1, JcntM) of
                                    true -> maps:get(Tgt_1, JcntM, nil);
                                    false -> 0
                                end + 1))),
                                BadM,
                                BrM,
                                StM
                            );
                            false -> case ((Op =:= 8) orelse (Op =:= 9) orelse (Op =:= 17) orelse (Op =:= 47)) of
                                true -> xa_be_x64_cc_scan(
                                    R1,
                                    al_wrap((Idx + 1)),
                                    (Op =:= 8),
                                    PosM,
                                    NfM,
                                    JcntM,
                                    al_put(BadM, al_car(al_cdr(Ins)), true),
                                    BrM,
                                    StM
                                );
                                false -> case ((Op =:= 15) orelse (Op =:= 16)) of
                                    true -> xa_be_x64_cc_scan(
                                        R1,
                                        al_wrap((Idx + 1)),
                                        nil,
                                        PosM,
                                        NfM,
                                        JcntM,
                                        al_put(BadM, al_nth(2, Ins), true),
                                        BrM,
                                        StM
                                    );
                                    false -> xa_be_x64_cc_scan(R1, al_wrap((Idx + 1)), (Op =:= 21), PosM, NfM, JcntM, BadM, BrM, StM)
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Populate `pred-m` with `('cold-clob . mask)` for every cold-return diamond label `L_ret` proved store-free.
% local
xa_be_x64_cc_fill(Ks, PosM, NfM, JcntM, BadM, BrM, StM, Ref0, PredM) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> PredM;
        false ->
            Lc = al_car(Ks),
            Se = maps:get(Lc, StM, nil),
            Lr = al_car(Se),
            Br = maps:get(Lc, BrM, nil),
            case (maps:is_key(Lc, NfM) andalso
                (maps:get(Lc, JcntM, nil) =:= 1) andalso
                (not maps:is_key(Lc, BadM)) andalso
                (not maps:is_key(Lc, Ref0)) andalso
                (not (Br =:= nil orelse Br =:= [])) andalso
                (al_car(Br) =:= Lr) andalso
                (maps:get(Lr, JcntM, nil) =:= 1) andalso
                (not maps:is_key(Lr, BadM)) andalso
                (not maps:is_key(Lr, Ref0)) andalso
                maps:is_key(Lr, PosM) andalso
                maps:is_key(Lc, PosM) andalso
                (maps:get(Lr, PosM, nil) < maps:get(Lc, PosM, nil))) of
                true ->
                    xa_be_x64_cc_fill(
                        al_cdr(Ks),
                        PosM,
                        NfM,
                        JcntM,
                        BadM,
                        BrM,
                        StM,
                        Ref0,
                        al_put(PredM, Lr, al_cons('cold-clob', (al_cdr(Se) bor al_cdr(Br))))
                    );
                false -> xa_be_x64_cc_fill(al_cdr(Ks), PosM, NfM, JcntM, BadM, BrM, StM, Ref0, PredM)
            end
    end.

%% Record `('cold-clob . gpr-mask)` in `pred-m` for every bounds-check cold-return diamond so peep preserves
%% `slot-m` and `copy-m` across unmodified registers.
xa_be_x64_peep_cold_clobs(Xs, Ref0, PredM) ->
    R0 = case (Ref0 =:= nil orelse Ref0 =:= []) of
        true -> #{};
        false -> Ref0
    end,
    Pm = case (PredM =:= nil orelse PredM =:= []) of
        true -> #{};
        false -> PredM
    end,
    Sc = xa_be_x64_cc_scan(Xs, 0, nil, #{}, #{}, #{}, #{}, #{}, #{}),
    case ((Sc =:= nil orelse Sc =:= []) orelse (al_len(al_at(Sc, 5)) =:= 0)) of
        true -> Pm;
        false ->
            xa_be_x64_cc_fill(
                maps:keys(al_at(Sc, 5)),
                al_at(Sc, 0),
                al_at(Sc, 1),
                al_at(Sc, 2),
                al_at(Sc, 3),
                al_at(Sc, 4),
                al_at(Sc, 5),
                R0,
                Pm
            )
    end.

%% Filter `copy-m` dropping any entry touching a GPR in `mask` (without relinking).
% local
xa_be_x64_peep_cm_mask(Mask, Al, Acc) ->
    case (Al =:= nil orelse Al =:= []) of
        true -> Acc;
        false ->
            P = al_car(Al),
            xa_be_x64_peep_cm_mask(
                Mask,
                al_cdr(Al),
                case (((Mask band al_wrap((1 bsl (al_car(P) band 63)))) =:= 0) andalso
                    ((Mask band al_wrap((1 bsl (al_cdr(P) band 63)))) =:= 0)) of
                    true -> al_cons(P, Acc);
                    false -> Acc
                end
            )
    end.

%% Filter `slot-m` dropping any entry cached in a GPR in `mask`.
% local
xa_be_x64_peep_sm_mask(Mask, Al, Acc) ->
    case (Al =:= nil orelse Al =:= []) of
        true -> Acc;
        false ->
            P = al_car(Al),
            xa_be_x64_peep_sm_mask(
                Mask,
                al_cdr(Al),
                case ((Mask band al_wrap((1 bsl (al_cdr(P) band 63)))) =:= 0) of
                    true -> al_cons(P, Acc);
                    false -> Acc
                end
            )
    end.

%% Drop every `copy-m` and `slot-m` entry mentioning any GPR bit set in `mask`, returning `(cm . sm)`.
xa_be_x64_peep_kill_mask(Mask, Cm, Sm) ->
    case (Mask =:= 0) of
        true -> al_cons(Cm, Sm);
        false ->
            al_cons(case (Cm =:= nil orelse Cm =:= []) of
    true -> nil;
    false -> xa_be_x64_peep_cm_mask(Mask, Cm, nil)
end, case (Sm =:= nil orelse Sm =:= []) of
    true -> nil;
    false -> xa_be_x64_peep_sm_mask(Mask, Sm, nil)
end)
    end.

%% True when `xs` has zero direct `jcc`/`jmp` edges targeting `"rt_prim_oob"` and every `(9 "rt_prim_oob")` call is
%% immediately followed by `(75)` (`pause` unreachable trap tail).
xa_be_x64_trap_call_only_p(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            R1 = al_cdr(Xs),
            case (((Op =:= 5) orelse (Op =:= 6)) andalso (al_nth(2, Ins) =:= "rt_prim_oob")) of
                true -> nil;
                false -> case (((Op =:= 7) orelse (Op =:= 8)) andalso (al_nth(1, Ins) =:= "rt_prim_oob")) of
                    true -> nil;
                    false -> case ((Op =:= 9) andalso (al_nth(1, Ins) =:= "rt_prim_oob")) of
                        true -> case ((is_list(R1) andalso R1 =/= []) andalso (al_car(R1) =:= [75])) of
                            true -> xa_be_x64_trap_call_only_p(al_cdr(R1));
                            false -> nil
                        end;
                        false -> xa_be_x64_trap_call_only_p(R1)
                    end
                end
            end
    end.

%% Find maximum numeric local label in `xs` and detect whether `xs` establishes an `rbp` frame (`(18 5) (1 5 4)`).
% local
xa_be_x64_trap_scan(Xs, Mx, Framed, Prev) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> al_cons(Mx, Framed);
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            Mx1 = case ((Op =:= 0) andalso is_number(al_nth(1, Ins)) andalso (al_nth(1, Ins) > Mx)) of
                true -> al_nth(1, Ins);
                false -> Mx
            end,
            Fr1 = case Framed of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    ((Ins =:= [1, 5, 4]) andalso (Prev =:= [18, 5]))
            end,
            xa_be_x64_trap_scan(al_cdr(Xs), Mx1, Fr1, Ins)
    end.

%% Rewrite any collapsed `jcc`/`jmp "rt_prim_oob"` to target local stub label `stub-lbl`, tracking whether any matched.
% local
xa_be_x64_trap_redir(Xs, StubLbl, Hit, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> al_cons(lists:reverse(Acc), Hit);
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            case (((Op =:= 5) orelse (Op =:= 6)) andalso (al_nth(2, Ins) =:= "rt_prim_oob")) of
                true -> xa_be_x64_trap_redir(al_cdr(Xs), StubLbl, true, al_cons([Op, al_nth(1, Ins), StubLbl], Acc));
                false -> case (((Op =:= 7) orelse (Op =:= 8)) andalso (al_nth(1, Ins) =:= "rt_prim_oob")) of
                    true -> xa_be_x64_trap_redir(al_cdr(Xs), StubLbl, true, al_cons([Op, StubLbl], Acc));
                    false -> xa_be_x64_trap_redir(al_cdr(Xs), StubLbl, Hit, al_cons(Ins, Acc))
                end
            end
    end.

%% Opt-in freestanding trap-call preservation (`keep-call-trap-p`, default `nil`): no-op on hosted builds so preassembled
%% templates stay byte-identical; when true, redirects any collapsed `jcc`/`jmp "rt_prim_oob"` through a local call stub.
xa_be_x64_peep_keep_call_trap(Ir, KeepCallTrapP) ->
    case ((KeepCallTrapP =:= nil orelse KeepCallTrapP =:= []) orelse
        al_truthy(xa_be_x64_trap_call_only_p(Ir))) of
        true -> Ir;
        false ->
            Sc = xa_be_x64_trap_scan(Ir, 10000, nil, nil),
            StubLbl = al_wrap((al_car(Sc) + 1)),
            Framed = al_cdr(Sc),
            Rd = xa_be_x64_trap_redir(Ir, StubLbl, nil, nil),
            Stub = case al_truthy(Framed) of
                true -> [[0, StubLbl], [9, "rt_prim_oob"], [75]];
                false -> [[0, StubLbl], [18, 5], [1, 5, 4], [9, "rt_prim_oob"], [75]]
            end,
            Out = case al_truthy(al_cdr(Rd)) of
                true -> xa_append_fast(al_car(Rd), Stub);
                false -> al_car(Rd)
            end,
            case al_truthy(xa_be_x64_trap_call_only_p(Out)) of
                true -> Out;
                false -> error("xa-be-x64-peep-keep-call-trap: call rt_prim_oob missing trailing (75) trap tail")
            end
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

