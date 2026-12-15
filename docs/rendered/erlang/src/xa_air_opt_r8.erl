% [Alien pure view (erlang) | 50 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_air_opt_r22_fn/1, xa_air_r1_collect_lt/11, xa_air_r1_lt_ok_p/9, xa_air_r1_any_dom_s3/6, xa_air_opt_lv_lin_mul/4, xa_air_opt_lv_lin_mul_root/3, xa_air_opt_lv_match_sdiv/2, xa_air_opt_lv_match_fdiv/2, xa_air_opt_lv_match_fmod/3, xa_air_opt_lv_i32_unwrap/1, xa_air_opt_lv_i32_get_iv/2, xa_air_opt_lv_i32_lnames/3, xa_air_opt_lv_sv_small_div/7]).

%% Seed `s61-m` with every `i64` param whose `(range lo hi)` fact lies inside signed 61-bit `[-2^60, 2^60-1]`.
% local
xa_air_r22_seed_s61_ps(Ps, M) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> M;
        false ->
            P = al_car(Ps),
            Nm = xa_air_v_param_name(P),
            Ty = al_str(xa_air_v_param_type(P)),
            Rg = xa_air_r18rf_range_fact(xa_air_v_param_facts(P)),
            xa_air_r22_seed_s61_ps(
                al_cdr(Ps),
                case ((Ty =:= "i64") andalso
                    (is_list(Rg) andalso Rg =/= []) andalso
                    (al_car(Rg) >= -1152921504606846976) andalso
                    (al_cdr(Rg) =< 1152921504606846975)) of
                    true -> al_put(M, Nm, true);
                    false -> M
                end
            )
    end.

%% Scan instructions of one block to mark every `i64` value guaranteed in `[-2^60, 2^60-1]` (`l.sar >= 3`, `l.sext`/`l.zext i32`).
% local
% -spec xa_air_r22_s61_iv(list(), integer(), integer(), any(), any()) -> any().
xa_air_r22_s61_iv(Iv, I, N, Vt, M) ->
    case (I >= N) of
        true -> M;
        false ->
            Ins = al_at(Iv, I),
            Op = al_str(xa_air_inst_op(Ins)),
            As = xa_air_inst_args(Ins),
            Ds = xa_air_inst_dsts(Ins),
            Ok = case (is_list(Ds) andalso Ds =/= []) of
                true ->
                    case al_null(al_cdr(Ds)) of
                        true ->
                            case (al_str(xa_air_v_param_type(al_car(Ds))) =:= "i64") of
                                true ->
                                    case (xa_list_len(As) =:= 2) of
                                        true ->
                                            case case (Op =:= "l.sar") of
                                                true ->
                                                    case (xa_air_v_op_tag(al_nth(1, As)) =:= 'imm-i') of
                                                        true ->
                                                            case al_truthy(xa_air_s3_fixnum_p(xa_air_v_op_arg1(al_nth(1, As)))) of
                                                                true ->
                                                                    ((xa_air_v_op_arg1(al_nth(1, As)) >= 3) andalso (xa_air_v_op_arg1(al_nth(1, As)) =< 63));
                                                                false -> nil
                                                            end;
                                                        false -> nil
                                                    end;
                                                false -> nil
                                            end of
                                                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                                _ ->
                                                    (((Op =:= "l.sext") orelse (Op =:= "l.zext")) andalso
                                                        (xa_air_v_op_tag(al_nth(0, As)) =:= 'imm-type') andalso
                                                        (al_str(xa_air_v_op_arg1(al_nth(0, As))) =:= "i64") andalso
                                                        (xa_air_v_op_tag(al_nth(1, As)) =:= var) andalso
                                                        (al_str(xa_air_v_op_type(al_nth(1, As), Vt)) =:= "i32"))
                                            end;
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end,
            xa_air_r22_s61_iv(
                Iv,
                al_wrap((I + 1)),
                N,
                Vt,
                case al_truthy(Ok) of
                    true -> al_put(M, xa_air_v_dst_name(al_car(Ds)), true);
                    false -> M
                end
            )
    end.

%% Scan all blocks to collect initial `s61-m` and all block names targeted by any instruction-level `blk-ref`.
% local
% -spec xa_air_r22_s61_blks(list(), integer(), integer(), any(), any()) -> any().
xa_air_r22_s61_blks(Blks, B, Nb, Vt, M) ->
    case (B >= Nb) of
        true -> M;
        false ->
            Blk = al_at(Blks, B),
            Iv = xa_air_blk_insts(Blk),
            M1 = xa_air_r22_seed_s61_ps(xa_air_blk_params(Blk), M),
            xa_air_r22_s61_blks(Blks, al_wrap((B + 1)), Nb, Vt, xa_air_r22_s61_iv(Iv, 0, al_len(Iv), Vt, M1))
    end.

%% Collect instruction-level `blk-ref` targets across `ops`.
% local
xa_air_r22_iref_ops(Ops, M) ->
    case (Ops =:= nil orelse Ops =:= []) of
        true -> M;
        false -> case (xa_air_v_op_tag(al_car(Ops)) =:= 'blk-ref') of
            true -> xa_air_r22_iref_ops(al_cdr(Ops), al_put(M, al_str(xa_air_v_op_arg1(al_car(Ops))), true));
            false -> xa_air_r22_iref_ops(al_cdr(Ops), M)
        end
    end.

%% Collect instruction-level `blk-ref` targets across one block's instructions.
% local
% -spec xa_air_r22_iref_iv(list(), integer(), integer(), any()) -> any().
xa_air_r22_iref_iv(Iv, I, N, M) ->
    case (I >= N) of
        true -> M;
        false -> xa_air_r22_iref_iv(Iv, al_wrap((I + 1)), N, xa_air_r22_iref_ops(xa_air_inst_args(al_at(Iv, I)), M))
    end.

%% Collect instruction-level `blk-ref` targets across all blocks.
% local
% -spec xa_air_r22_iref_blks(list(), integer(), integer(), any()) -> any().
xa_air_r22_iref_blks(Blks, B, Nb, M) ->
    case (B >= Nb) of
        true -> M;
        false ->
            Iv = xa_air_blk_insts(al_at(Blks, B)),
            xa_air_r22_iref_blks(Blks, al_wrap((B + 1)), Nb, xa_air_r22_iref_iv(Iv, 0, al_len(Iv), M))
    end.

%% Check whether every incoming terminator edge to `(bnm, pidx)` passes a value in `s61-m` (or fixnum imm or self `pnm`).
%% Returns `(cons ok-p non-self-p)`.
% local
% -spec xa_air_r22_in_ops(any(), string(), integer(), string(), any(), any(), any()) -> any().
xa_air_r22_in_ops(Ops, Bnm, Pidx, Pnm, S61M, Ok, Nself) ->
    case ((not al_truthy(Ok)) orelse (Ops =:= nil orelse Ops =:= [])) of
        true -> al_cons(Ok, Nself);
        false ->
            A = al_car(Ops),
            case ((xa_air_v_op_tag(A) =:= 'blk-ref') andalso (al_str(xa_air_v_op_arg1(A)) =:= Bnm)) of
                true -> Ea = xa_air_v_op_arg2(A),
                case (xa_list_len(Ea) =< Pidx) of
                    true -> [nil];
                    false ->
                        V = al_nth(Pidx, Ea),
                        Tg = xa_air_v_op_tag(V),
                        case ((Tg =:= var) andalso (xa_air_v_op_arg1(V) =:= Pnm)) of
                            true -> xa_air_r22_in_ops(al_cdr(Ops), Bnm, Pidx, Pnm, S61M, Ok, Nself);
                            false -> case ((Tg =:= var) andalso maps:is_key(xa_air_v_op_arg1(V), S61M)) of
                                true -> xa_air_r22_in_ops(al_cdr(Ops), Bnm, Pidx, Pnm, S61M, Ok, true);
                                false -> case ((Tg =:= 'imm-i') andalso al_truthy(xa_air_s3_fixnum_p(xa_air_v_op_arg1(V)))) of
                                    true -> xa_air_r22_in_ops(al_cdr(Ops), Bnm, Pidx, Pnm, S61M, Ok, true);
                                    false -> [nil]
                                end
                            end
                        end
                end;
                false -> case (xa_air_v_op_tag(A) =:= 'sw-arm') of
                    true -> xa_air_r22_in_ops(al_cons(al_nth(2, A), al_cdr(Ops)), Bnm, Pidx, Pnm, S61M, Ok, Nself);
                    false -> xa_air_r22_in_ops(al_cdr(Ops), Bnm, Pidx, Pnm, S61M, Ok, Nself)
                end
            end
    end.

%% Walk all blocks' terminators checking incoming args for param `(bnm, pidx, pnm)`.
% local
% -spec xa_air_r22_param_s61_p(list(), integer(), integer(), string(), integer(), string(), any(), any()) -> boolean().
xa_air_r22_param_s61_p(Blks, B, Nb, Bnm, Pidx, Pnm, S61M, Nself) ->
    case (B >= Nb) of
        true -> Nself;
        false ->
            Tm = xa_air_blk_term(al_at(Blks, B)),
            R = case (Tm =:= nil orelse Tm =:= []) of
                true -> al_cons(true, Nself);
                false -> xa_air_r22_in_ops(xa_air_term_args(Tm), Bnm, Pidx, Pnm, S61M, true, Nself)
            end,
            case (not al_truthy(al_car(R))) of
                true -> nil;
                false -> xa_air_r22_param_s61_p(Blks, al_wrap((B + 1)), Nb, Bnm, Pidx, Pnm, S61M, al_cdr(R))
            end
    end.

%% Promote block params of `blk` whose every incoming edge is already in `s61-m`.
% local
% -spec xa_air_r22_s61_blk_ps(any(), integer(), string(), list(), integer(), any()) -> any().
xa_air_r22_s61_blk_ps(Ps, Pidx, Bnm, Blks, Nb, S61M) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> S61M;
        false ->
            P = al_car(Ps),
            Nm = xa_air_v_param_name(P),
            Ty = al_str(xa_air_v_param_type(P)),
            xa_air_r22_s61_blk_ps(
                al_cdr(Ps),
                al_wrap((Pidx + 1)),
                Bnm,
                Blks,
                Nb,
                case ((Ty =:= "i64") andalso
                    (not maps:is_key(Nm, S61M)) andalso
                    al_truthy(xa_air_r22_param_s61_p(Blks, 0, Nb, Bnm, Pidx, Nm, S61M, nil))) of
                    true -> al_put(S61M, Nm, true);
                    false -> S61M
                end
            )
    end.

%% Promote `s61-m` across all non-handler blocks without instruction-level `blk-ref`s.
% local
% -spec xa_air_r22_s61_params(list(), integer(), integer(), any(), any()) -> any().
xa_air_r22_s61_params(Blks, B, Nb, IrefM, S61M) ->
    case (B >= Nb) of
        true -> S61M;
        false ->
            Blk = al_at(Blks, B),
            Bnm = al_str(xa_air_blk_name(Blk)),
            S1 = case ((B =:= 0) orelse
                al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(Blk), "handler")) orelse
                maps:is_key(Bnm, IrefM)) of
                true -> S61M;
                false -> xa_air_r22_s61_blk_ps(xa_air_blk_params(Blk), 0, Bnm, Blks, Nb, S61M)
            end,
            xa_air_r22_s61_params(Blks, al_wrap((B + 1)), Nb, IrefM, S1)
    end.

%% True when `T` is a scalar memory type supported by alias-free `l.store -> l.load` forwarding / self-store DSE.
% local
% -spec xa_air_r22_mty_p(string()) -> boolean().
xa_air_r22_mty_p(Ty) ->
    ((Ty =:= "i8") orelse
        (Ty =:= "i16") orelse
        (Ty =:= "i32") orelse
        (Ty =:= "i64") orelse
        (Ty =:= "f64") orelse
        (Ty =:= "val")).

%% Derive sole-predecessor edge state `(list eq-m ne-m nn-m ld-m st-m)` for block `b` from `out-m`.
%% Inherits `eq-m`/`ne-m`/`nn-m` from `idom[b]`; inherits `ld-m`/`st-m` ONLY along a sole non-handler pred edge.
% local
% -spec xa_air_r22_edge_st(integer(), list(), any(), any(), any(), any(), any(), any(), any()) -> any().
xa_air_r22_edge_st(B, Blks, Bi, PredsM, DefM, Vt, IrefM, OutM, Idom) ->
    Idb = maps:get(B, Idom, nil),
    IdSt = case ((B > 0) andalso (not (Idb =:= nil orelse Idb =:= [])) andalso maps:is_key(Idb, OutM)) of
        true -> maps:get(Idb, OutM, nil);
        false -> nil
    end,
    Eq0 = case (IdSt =:= nil orelse IdSt =:= []) of
        true -> #{};
        false -> al_nth(0, IdSt)
    end,
    Ne0 = case (IdSt =:= nil orelse IdSt =:= []) of
        true -> #{};
        false -> al_nth(1, IdSt)
    end,
    Nn0 = case (IdSt =:= nil orelse IdSt =:= []) of
        true -> #{};
        false -> al_nth(2, IdSt)
    end,
    Ps = maps:get(B, PredsM, nil),
    Bblk = case (B > 0) of
        true -> al_at(Blks, B);
        false -> nil
    end,
    Bnm = case (Bblk =:= nil orelse Bblk =:= []) of
        true -> "";
        false -> al_str(xa_air_blk_name(Bblk))
    end,
    SoleP = ((B > 0) andalso
        (is_list(Ps) andalso Ps =/= []) andalso
        al_null(al_cdr(Ps)) andalso
        (not al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(Bblk), "handler"))) andalso
        (not maps:is_key(Bnm, IrefM))),
    PSt = case (al_truthy(SoleP) andalso maps:is_key(al_car(Ps), OutM)) of
        true -> maps:get(al_car(Ps), OutM, nil);
        false -> nil
    end,
    Ld0 = case (PSt =:= nil orelse PSt =:= []) of
        true -> #{};
        false -> al_nth(3, PSt)
    end,
    St0 = case (PSt =:= nil orelse PSt =:= []) of
        true -> #{};
        false -> al_nth(4, PSt)
    end,
    case (not al_truthy(SoleP)) of
        true -> [Eq0, Ne0, Nn0, Ld0, St0];
        false ->
            P = al_car(Ps),
            Pblk = al_at(Blks, P),
            Tm = xa_air_blk_term(Pblk),
            Tas = case (Tm =:= nil orelse Tm =:= []) of
                true -> nil;
                false -> xa_air_term_args(Tm)
            end,
            case (not ((not (Tm =:= nil orelse Tm =:= [])) andalso
                (al_str(xa_air_term_op(Tm)) =:= "br") andalso
                (xa_list_len(Tas) =:= 3) andalso
                (xa_air_v_op_tag(al_nth(0, Tas)) =:= var) andalso
                (xa_air_v_op_tag(al_nth(1, Tas)) =:= 'blk-ref') andalso
                (xa_air_v_op_tag(al_nth(2, Tas)) =:= 'blk-ref'))) of
                true -> [Eq0, Ne0, Nn0, Ld0, St0];
                false ->
                    Tb = maps:get(al_str(xa_air_v_op_arg1(al_nth(1, Tas))), Bi, nil),
                    Fb = maps:get(al_str(xa_air_v_op_arg1(al_nth(2, Tas))), Bi, nil),
                    case ((Tb =:= nil orelse Tb =:= []) orelse
                        (Fb =:= nil orelse Fb =:= []) orelse
                        (Tb =:= Fb) orelse
                        ((not (B =:= Tb)) andalso (not (B =:= Fb)))) of
                        true -> [Eq0, Ne0, Nn0, Ld0, St0];
                        false ->
                            IsT = (B =:= Tb),
                            Ci = maps:get(xa_air_v_op_arg1(al_nth(0, Tas)), DefM, nil),
                            Cop = case (Ci =:= nil orelse Ci =:= []) of
                                true -> "";
                                false -> al_str(xa_air_inst_op(Ci))
                            end,
                            Cas = case (Ci =:= nil orelse Ci =:= []) of
                                true -> nil;
                                false -> xa_air_inst_args(Ci)
                            end,
                            case (not ((xa_list_len(Cas) =:= 2) andalso
                                (xa_air_v_op_tag(al_nth(0, Cas)) =:= var) andalso
                                (al_str(xa_air_v_op_type(al_nth(0, Cas), Vt)) =:= "i64") andalso
                                (xa_air_v_op_tag(al_nth(1, Cas)) =:= 'imm-i') andalso
                                al_truthy(xa_air_s3_fixnum_p(xa_air_v_op_arg1(al_nth(1, Cas)))))) of
                                true -> [Eq0, Ne0, Nn0, Ld0, St0];
                                false ->
                                    X = xa_air_v_op_arg1(al_nth(0, Cas)),
                                    K = xa_air_v_op_arg1(al_nth(1, Cas)),
                                    Eq1 = case (((Cop =:= "l.eq") andalso al_truthy(IsT)) orelse
                                        ((Cop =:= "l.ne") andalso (not al_truthy(IsT)))) of
                                        true -> al_put(Eq0, X, K);
                                        false -> Eq0
                                    end,
                                    NeOld = maps:get(X, Ne0, nil),
                                    Ne1 = case ((((Cop =:= "l.eq") andalso (not al_truthy(IsT))) orelse
                                            ((Cop =:= "l.ne") andalso al_truthy(IsT))) andalso
                                        (not al_truthy(xa_air_r17sp_mem_i(NeOld, K))) andalso
                                        (xa_list_len(NeOld) < 8)) of
                                        true -> al_put(Ne0, X, al_cons(K, NeOld));
                                        false -> Ne0
                                    end,
                                    Nn1 = case (((Cop =:= "l.lt") andalso (not al_truthy(IsT)) andalso (K >= 0)) orelse
                                        ((Cop =:= "l.ge") andalso al_truthy(IsT) andalso (K >= 0)) orelse
                                        ((Cop =:= "l.le") andalso (not al_truthy(IsT)) andalso (K >= -1)) orelse
                                        ((Cop =:= "l.gt") andalso al_truthy(IsT) andalso (K >= -1)) orelse
                                        ((Cop =:= "l.ult") andalso al_truthy(IsT) andalso (K > 0)) orelse
                                        ((Cop =:= "l.ule") andalso al_truthy(IsT) andalso (K >= 0))) of
                                        true -> al_put(Nn0, X, true);
                                        false -> Nn0
                                    end,
                                    [Eq1, Ne1, Nn1, Ld0, St0]
                            end
                    end
            end
    end.

%% Rewrite one block's instructions for R22-A (eq/ne folding, sub-zero fold, 61-bit sar-shl unbox, self-store DSE & fwd).
% local
% -spec xa_air_r22_fold_iv(list(), integer(), integer(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any()) -> any().
xa_air_r22_fold_iv(Iv, I, N, Vt, DefM, HrefM, S61M, EqM, NeM, NnM, LdM, StM, SubM, Acc, Chg) ->
    case (I >= N) of
        true ->
            [
                case al_truthy(Chg) of
                    true -> xa_air_list_to_vec(lists:reverse(Acc));
                    false -> Iv
                end,
                DefM,
                LdM,
                StM,
                SubM,
                Chg
            ];
        false ->
            Ins = al_at(Iv, I),
            Op = al_str(xa_air_inst_op(Ins)),
            As = xa_air_inst_args(Ins),
            Ds = xa_air_inst_dsts(Ins),
            Plain = (al_null(xa_air_inst_attrs(Ins)) andalso al_null(xa_air_inst_facts(Ins))),
            OneD = case al_truthy(Plain) of
                true ->
                    ((is_list(Ds) andalso Ds =/= []) andalso al_null(al_cdr(Ds)));
                false -> nil
            end,
            Dnm = case al_truthy(OneD) of
                true -> xa_air_v_dst_name(al_car(Ds));
                false -> ""
            end,
            Dty = case al_truthy(OneD) of
                true -> al_str(xa_air_v_param_type(al_car(Ds)));
                false -> ""
            end,
            case (al_truthy(Plain) andalso
                (Op =:= "l.store") andalso
                (xa_list_len(As) =:= 4) andalso
                (xa_air_v_op_tag(al_nth(0, As)) =:= 'imm-type') andalso
                al_truthy(xa_air_r22_mty_p(al_str(xa_air_v_op_arg1(al_nth(0, As))))) andalso
                (xa_air_v_op_tag(al_nth(1, As)) =:= var) andalso
                (xa_air_v_op_tag(al_nth(2, As)) =:= 'imm-i') andalso
                al_truthy(xa_air_s3_fixnum_p(xa_air_v_op_arg1(al_nth(2, As)))) andalso
                (xa_air_v_op_arg1(al_nth(2, As)) >= 0)) of
                true -> Ty = al_str(xa_air_v_op_arg1(al_nth(0, As))),
                B = xa_air_v_op_arg1(al_nth(1, As)),
                Off = xa_air_v_op_arg1(al_nth(2, As)),
                Vop = xa_air_opt_subst_resolve(al_nth(3, As), SubM, 0),
                Key = (Ty ++ "|" ++ B ++ "|" ++ al_str(Off)),
                Vnm = case (xa_air_v_op_tag(Vop) =:= var) of
                    true -> xa_air_v_op_arg1(Vop);
                    false -> ""
                end,
                VOk = ((not (Vnm =:= "")) andalso (al_str(xa_air_v_op_type(Vop, Vt)) =:= Ty)),
                case (al_truthy(VOk) andalso (maps:get(Vnm, LdM, nil) =:= Key)) of
                    true ->
                        xa_air_r22_fold_iv(
                            Iv,
                            al_wrap((I + 1)),
                            N,
                            Vt,
                            DefM,
                            HrefM,
                            S61M,
                            EqM,
                            NeM,
                            NnM,
                            LdM,
                            StM,
                            SubM,
                            Acc,
                            true
                        );
                    false ->
                        St1 = case al_truthy(VOk) of
                            true -> al_put(#{}, Key, al_cons(Vop, Ty));
                            false -> #{}
                        end,
                        xa_air_r22_fold_iv(
                            Iv,
                            al_wrap((I + 1)),
                            N,
                            Vt,
                            DefM,
                            HrefM,
                            S61M,
                            EqM,
                            NeM,
                            NnM,
                            #{},
                            St1,
                            SubM,
                            al_cons(Ins, Acc),
                            Chg
                        )
                end;
                false -> case (al_truthy(OneD) andalso
                    (Op =:= "l.load") andalso
                    (xa_list_len(As) =:= 3) andalso
                    al_truthy(xa_air_r22_mty_p(Dty)) andalso
                    (xa_air_v_op_tag(al_nth(0, As)) =:= 'imm-type') andalso
                    (al_str(xa_air_v_op_arg1(al_nth(0, As))) =:= Dty) andalso
                    (xa_air_v_op_tag(al_nth(1, As)) =:= var) andalso
                    (xa_air_v_op_tag(al_nth(2, As)) =:= 'imm-i') andalso
                    al_truthy(xa_air_s3_fixnum_p(xa_air_v_op_arg1(al_nth(2, As)))) andalso
                    (xa_air_v_op_arg1(al_nth(2, As)) >= 0)) of
                    true -> Key_1 = (Dty ++ "|" ++ xa_air_v_op_arg1(al_nth(1, As)) ++ "|" ++ al_str(xa_air_v_op_arg1(al_nth(2, As)))),
                    Hit = maps:get(Key_1, StM, nil),
                    case ((is_list(Hit) andalso Hit =/= []) andalso
                        (al_cdr(Hit) =:= Dty) andalso
                        (not maps:is_key(Dnm, HrefM))) of
                        true ->
                            xa_air_r22_fold_iv(
                                Iv,
                                al_wrap((I + 1)),
                                N,
                                Vt,
                                DefM,
                                HrefM,
                                S61M,
                                EqM,
                                NeM,
                                NnM,
                                LdM,
                                StM,
                                al_put(SubM, Dnm, al_car(Hit)),
                                Acc,
                                true
                            );
                        false ->
                            xa_air_r22_fold_iv(
                                Iv,
                                al_wrap((I + 1)),
                                N,
                                Vt,
                                DefM,
                                HrefM,
                                S61M,
                                EqM,
                                NeM,
                                NnM,
                                al_put(LdM, Dnm, Key_1),
                                al_put(StM, Key_1, al_cons([var, Dnm], Dty)),
                                SubM,
                                al_cons(Ins, Acc),
                                Chg
                            )
                    end;
                    false -> case (al_truthy(OneD) andalso
                        ((Op =:= "l.eq") orelse (Op =:= "l.ne")) andalso
                        (Dty =:= "b1") andalso
                        (xa_list_len(As) =:= 2) andalso
                        (xa_air_v_op_tag(al_nth(0, As)) =:= var) andalso
                        (al_str(xa_air_v_op_type(al_nth(0, As), Vt)) =:= "i64") andalso
                        (xa_air_v_op_tag(al_nth(1, As)) =:= 'imm-i') andalso
                        al_truthy(xa_air_s3_fixnum_p(xa_air_v_op_arg1(al_nth(1, As))))) of
                        true -> X0 = xa_air_v_op_arg1(al_nth(0, As)),
                        K0 = xa_air_v_op_arg1(al_nth(1, As)),
                        Xi = case (K0 =:= 0) of
                            true -> maps:get(X0, DefM, nil);
                            false -> nil
                        end,
                        Xop = case (Xi =:= nil orelse Xi =:= []) of
                            true -> "";
                            false -> al_str(xa_air_inst_op(Xi))
                        end,
                        Xas = case (Xi =:= nil orelse Xi =:= []) of
                            true -> nil;
                            false -> xa_air_inst_args(Xi)
                        end,
                        SubOk = case (Xop =:= "l.sub") of
                            true ->
                                case al_null(xa_air_inst_attrs(Xi)) of
                                    true ->
                                        case al_null(xa_air_inst_facts(Xi)) of
                                            true ->
                                                case (xa_list_len(Xas) =:= 2) of
                                                    true ->
                                                        case (xa_air_v_op_tag(al_nth(0, Xas)) =:= var) of
                                                            true ->
                                                                case (al_str(xa_air_v_op_type(al_nth(0, Xas), Vt)) =:= "i64") of
                                                                    true ->
                                                                        case (xa_air_v_op_tag(al_nth(1, Xas)) =:= 'imm-i') of
                                                                            true ->
                                                                                xa_air_s3_fixnum_p(xa_air_v_op_arg1(al_nth(1, Xas)));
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
                        X = case al_truthy(SubOk) of
                            true -> xa_air_v_op_arg1(al_nth(0, Xas));
                            false -> X0
                        end,
                        K = case al_truthy(SubOk) of
                            true -> xa_air_v_op_arg1(al_nth(1, Xas));
                            false -> K0
                        end,
                        IsEq = (Op =:= "l.eq"),
                        FoldV = case ((maps:is_key(X, EqM) andalso (maps:get(X, EqM, nil) =:= K)) orelse
                            (al_truthy(SubOk) andalso maps:is_key(X0, EqM) andalso (maps:get(X0, EqM, nil) =:= 0))) of
                            true -> case al_truthy(IsEq) of
                                true -> 'b1-t';
                                false -> 'b1-f'
                            end;
                            false -> case (maps:is_key(X, EqM) orelse
                                al_truthy(xa_air_r17sp_mem_i(maps:get(X, NeM, nil), K)) orelse
                                (al_truthy(SubOk) andalso
                                    (maps:is_key(X0, EqM) orelse al_truthy(xa_air_r17sp_mem_i(maps:get(X0, NeM, nil), 0))))) of
                                true -> case al_truthy(IsEq) of
                                    true -> 'b1-f';
                                    false -> 'b1-t'
                                end;
                                false -> nil
                            end
                        end,
                        case (not (FoldV =:= nil orelse FoldV =:= [])) of
                            true -> Ni = xa_air_mk_inst(
                                Ds,
                                "l.eq",
                                case (FoldV =:= 'b1-t') of
                                    true -> [['imm-i', 0], ['imm-i', 0]];
                                    false -> [['imm-i', 0], ['imm-i', 1]]
                                end,
                                nil,
                                xa_air_inst_src(Ins),
                                nil
                            ),
                            xa_air_r22_fold_iv(
                                Iv,
                                al_wrap((I + 1)),
                                N,
                                Vt,
                                al_put(DefM, Dnm, Ni),
                                HrefM,
                                S61M,
                                EqM,
                                NeM,
                                NnM,
                                LdM,
                                StM,
                                SubM,
                                al_cons(Ni, Acc),
                                true
                            );
                            false -> case al_truthy(SubOk) of
                                true -> Ni_1 = xa_air_mk_inst(Ds, Op, [al_nth(0, Xas), al_nth(1, Xas)], nil, xa_air_inst_src(Ins), nil),
                                xa_air_r22_fold_iv(
                                    Iv,
                                    al_wrap((I + 1)),
                                    N,
                                    Vt,
                                    al_put(DefM, Dnm, Ni_1),
                                    HrefM,
                                    S61M,
                                    EqM,
                                    NeM,
                                    NnM,
                                    LdM,
                                    StM,
                                    SubM,
                                    al_cons(Ni_1, Acc),
                                    true
                                );
                                false -> xa_air_r22_fold_iv(
                                    Iv,
                                    al_wrap((I + 1)),
                                    N,
                                    Vt,
                                    DefM,
                                    HrefM,
                                    S61M,
                                    EqM,
                                    NeM,
                                    NnM,
                                    LdM,
                                    StM,
                                    SubM,
                                    al_cons(Ins, Acc),
                                    Chg
                                )
                            end
                        end;
                        false -> case (al_truthy(OneD) andalso
                            (Op =:= "l.sar") andalso
                            (Dty =:= "i64") andalso
                            (xa_list_len(As) =:= 2) andalso
                            (xa_air_v_op_tag(al_nth(0, As)) =:= var) andalso
                            (xa_air_v_op_tag(al_nth(1, As)) =:= 'imm-i') andalso
                            (xa_air_v_op_arg1(al_nth(1, As)) =:= 3)) of
                            true -> Xi_1 = maps:get(xa_air_v_op_arg1(al_nth(0, As)), DefM, nil),
                            Xop_1 = case (Xi_1 =:= nil orelse Xi_1 =:= []) of
                                true -> "";
                                false -> al_str(xa_air_inst_op(Xi_1))
                            end,
                            Xas_1 = case (Xi_1 =:= nil orelse Xi_1 =:= []) of
                                true -> nil;
                                false -> xa_air_inst_args(Xi_1)
                            end,
                            Ni_2 = case (((Xop_1 =:= "l.sub") orelse (Xop_1 =:= "l.add")) andalso
                                (xa_list_len(Xas_1) =:= 2) andalso
                                (xa_air_v_op_tag(al_nth(0, Xas_1)) =:= var) andalso
                                (xa_air_v_op_tag(al_nth(1, Xas_1)) =:= 'imm-i') andalso
                                al_truthy(xa_air_s3_fixnum_p(xa_air_v_op_arg1(al_nth(1, Xas_1))))) of
                                true ->
                                    K2 = xa_air_v_op_arg1(al_nth(1, Xas_1)),
                                    Shi = maps:get(xa_air_v_op_arg1(al_nth(0, Xas_1)), DefM, nil),
                                    case (((K2 band 7) =:= 0) andalso
                                        (K2 >= -8192) andalso
                                        (K2 =< 8192) andalso
                                        (not (Shi =:= nil orelse Shi =:= [])) andalso
                                        (al_str(xa_air_inst_op(Shi)) =:= "l.shl") andalso
                                        (xa_list_len(xa_air_inst_args(Shi)) =:= 2) andalso
                                        (xa_air_v_op_tag(al_nth(0, xa_air_inst_args(Shi))) =:= var) andalso
                                        (xa_air_v_op_tag(al_nth(1, xa_air_inst_args(Shi))) =:= 'imm-i') andalso
                                        (xa_air_v_op_arg1(al_nth(1, xa_air_inst_args(Shi))) =:= 3)) of
                                        true ->
                                            Wnm = xa_air_v_op_arg1(al_nth(0, xa_air_inst_args(Shi))),
                                            Dk = (K2 bsr 3),
                                            Delta = case (Xop_1 =:= "l.sub") of
                                                true -> al_wrap((0 - Dk));
                                                false -> Dk
                                            end,
                                            case (maps:is_key(Wnm, S61M) andalso
                                                ((Delta =:= 0) orelse ((Delta < 0) andalso (Delta >= -1024) andalso maps:is_key(Wnm, NnM)))) of
                                                true -> xa_air_mk_inst(Ds, Xop_1, [[var, Wnm], ['imm-i', Dk]], nil, xa_air_inst_src(Ins), nil);
                                                false -> nil
                                            end;
                                        false -> nil
                                    end;
                                false -> nil
                            end,
                            case (not (Ni_2 =:= nil orelse Ni_2 =:= [])) of
                                true ->
                                    xa_air_r22_fold_iv(
                                        Iv,
                                        al_wrap((I + 1)),
                                        N,
                                        Vt,
                                        al_put(DefM, Dnm, Ni_2),
                                        HrefM,
                                        S61M,
                                        EqM,
                                        NeM,
                                        NnM,
                                        LdM,
                                        StM,
                                        SubM,
                                        al_cons(Ni_2, Acc),
                                        true
                                    );
                                false ->
                                    xa_air_r22_fold_iv(
                                        Iv,
                                        al_wrap((I + 1)),
                                        N,
                                        Vt,
                                        DefM,
                                        HrefM,
                                        S61M,
                                        EqM,
                                        NeM,
                                        NnM,
                                        LdM,
                                        StM,
                                        SubM,
                                        al_cons(Ins, Acc),
                                        Chg
                                    )
                            end;
                            false -> case (al_truthy(xa_air_r17sp_pure_op_p(Op)) orelse (Op =:= "l.load") orelse (Op =:= "l.loadx")) of
                                true -> xa_air_r22_fold_iv(
                                    Iv,
                                    al_wrap((I + 1)),
                                    N,
                                    Vt,
                                    DefM,
                                    HrefM,
                                    S61M,
                                    EqM,
                                    NeM,
                                    NnM,
                                    LdM,
                                    StM,
                                    SubM,
                                    al_cons(Ins, Acc),
                                    Chg
                                );
                                false -> xa_air_r22_fold_iv(
                                    Iv,
                                    al_wrap((I + 1)),
                                    N,
                                    Vt,
                                    DefM,
                                    HrefM,
                                    S61M,
                                    EqM,
                                    NeM,
                                    NnM,
                                    #{},
                                    #{},
                                    SubM,
                                    al_cons(Ins, Acc),
                                    Chg
                                )
                            end
                        end
                    end
                end
            end
    end.

%% RPO walk for R22-A across all blocks of a function.
% local
% -spec xa_air_r22_rpo(any(), list(), any(), any(), any(), any(), any(), any(), any(), any(), integer(), any(), any(), any(), any()) -> any().
xa_air_r22_rpo(Rpo, Blks, Bi, PredsM, Idom, Vt, DefM, HrefM, IrefM, S61M, Nb, OutM, SubM, Edits, Chg) ->
    case (Rpo =:= nil orelse Rpo =:= []) of
        true -> [xa_air_r2_apply_edits(Blks, 0, Nb, Edits, nil), SubM, Chg];
        false ->
            B = al_car(Rpo),
            Blk = al_at(Blks, B),
            Iv = xa_air_blk_insts(Blk),
            Es = xa_air_r22_edge_st(B, Blks, Bi, PredsM, DefM, Vt, IrefM, OutM, Idom),
            R = xa_air_r22_fold_iv(
                Iv,
                0,
                al_len(Iv),
                Vt,
                DefM,
                HrefM,
                S61M,
                al_nth(0, Es),
                al_nth(1, Es),
                al_nth(2, Es),
                al_nth(3, Es),
                al_nth(4, Es),
                SubM,
                nil,
                nil
            ),
            Bchg = al_nth(5, R),
            Edits1 = case al_truthy(Bchg) of
                true ->
                    al_put(Edits, B, xa_air_mk_blk(
    B,
    xa_air_blk_name(Blk),
    xa_air_blk_params(Blk),
    al_nth(0, R),
    xa_air_blk_term(Blk),
    xa_air_blk_attrs(Blk)
));
                false -> Edits
            end,
            Ost = [al_nth(0, Es), al_nth(1, Es), al_nth(2, Es), al_nth(2, R), al_nth(3, R)],
            xa_air_r22_rpo(
                al_cdr(Rpo),
                Blks,
                Bi,
                PredsM,
                Idom,
                Vt,
                al_nth(1, R),
                HrefM,
                IrefM,
                S61M,
                Nb,
                al_put(OutM, B, Ost),
                al_nth(4, R),
                Edits1,
                case Chg of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> Bchg end
            )
    end.

%% Extract `(len-is N)` when facts list `fs` carries both `(kind i32-vec)` and `(len-is N)` (`N > 0`), else -1.
% local
% -spec xa_air_r22_facts_i32len(any(), any(), integer()) -> integer().
xa_air_r22_facts_i32len(Fs, HasK, N) ->
    case (Fs =:= nil orelse Fs =:= []) of
        true -> case (al_truthy(HasK) andalso (N > 0)) of
            true -> N;
            false -> -1
        end;
        false -> case (al_pairp(al_car(Fs)) andalso
            (al_str(al_car(al_car(Fs))) =:= "kind") andalso
            al_pairp(al_cdr(al_car(Fs))) andalso
            (al_str(al_car(al_cdr(al_car(Fs)))) =:= "i32-vec")) of
            true -> xa_air_r22_facts_i32len(al_cdr(Fs), true, N);
            false -> case (al_pairp(al_car(Fs)) andalso
                (al_str(al_car(al_car(Fs))) =:= "len-is") andalso
                al_pairp(al_cdr(al_car(Fs))) andalso
                al_truthy(xa_air_s3_fixnum_p(al_car(al_cdr(al_car(Fs))))) andalso
                (al_car(al_cdr(al_car(Fs))) > 0)) of
                true -> xa_air_r22_facts_i32len(al_cdr(Fs), HasK, al_car(al_cdr(al_car(Fs))));
                false -> xa_air_r22_facts_i32len(al_cdr(Fs), HasK, N)
            end
        end
    end.

%% Find `(kind i32-vec) (len-is N)` in parameter list `ps` for `base`, else -1.
% local
% -spec xa_air_r22_param_i32len(any(), string()) -> integer().
xa_air_r22_param_i32len(Ps, Base) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> -1;
        false -> case (xa_air_v_param_name(al_car(Ps)) =:= Base) of
            true -> xa_air_r22_facts_i32len(xa_air_v_param_facts(al_car(Ps)), nil, -1);
            false -> xa_air_r22_param_i32len(al_cdr(Ps), Base)
        end
    end.

%% Proven `i32-vec` length of `base` dominating block `b1`, or -1.
% local
% -spec xa_air_r22_i32v_len(any(), list(), string(), integer(), any(), any(), any(), integer()) -> integer().
xa_air_r22_i32v_len(Fn, Blks, Base, B1, Vt, DefM, Idom, Nb) ->
    Pl = xa_air_r22_param_i32len(xa_air_fn_params(Fn), Base),
    case (Pl > 0) of
        true -> Pl;
        false ->
            Ve = maps:get(Base, Vt, nil),
            Db = case (Ve =:= nil orelse Ve =:= []) of
                true -> -1;
                false -> al_nth(3, Ve)
            end,
            case ((not is_number(Db)) orelse
                (Db < 0) orelse
                (not ((Db =:= B1) orelse al_truthy(xa_air_r1_dom_p(Db, B1, Idom, Nb))))) of
                true -> -1;
                false ->
                    Bpl = xa_air_r22_param_i32len(xa_air_blk_params(al_at(Blks, Db)), Base),
                    case (Bpl > 0) of
                        true -> Bpl;
                        false ->
                            Ins = maps:get(Base, DefM, nil),
                            case (Ins =:= nil orelse Ins =:= []) of
                                true -> -1;
                                false -> xa_air_r22_facts_i32len(xa_air_inst_facts(Ins), nil, -1)
                            end
                    end
            end
    end.

%% True when instruction `ins` in `B2` is safe to speculate into `B1` (pure non-trapping ALU/cast or proven-in-bounds `i32-vec` load).
% local
% -spec xa_air_r22_za_inst_ok_p(any(), any(), list(), integer(), any(), any(), any(), integer(), any()) -> boolean().
xa_air_r22_za_inst_ok_p(Ins, Fn, Blks, B1, Vt, DefM, Idom, Nb, Rm) ->
    Op = al_str(xa_air_inst_op(Ins)),
    As = xa_air_inst_args(Ins),
    case ((not al_null(xa_air_inst_attrs(Ins))) orelse (not al_null(xa_air_inst_facts(Ins)))) of
        true -> nil;
        false -> case ((Op =:= "l.sext") orelse
            (Op =:= "l.zext") orelse
            (Op =:= "l.trunc") orelse
            (Op =:= "l.add") orelse
            (Op =:= "l.sub") orelse
            (Op =:= "l.and") orelse
            (Op =:= "l.or") orelse
            (Op =:= "l.xor") orelse
            (Op =:= "l.shl") orelse
            (Op =:= "l.sar") orelse
            (Op =:= "l.shr") orelse
            (Op =:= "l.eq") orelse
            (Op =:= "l.ne")) of
            true -> true;
            false -> case ((Op =:= "l.load") andalso
                (xa_list_len(As) =:= 3) andalso
                (xa_air_v_op_tag(al_nth(0, As)) =:= 'imm-type') andalso
                (al_str(xa_air_v_op_arg1(al_nth(0, As))) =:= "i32") andalso
                (xa_air_v_op_tag(al_nth(1, As)) =:= var) andalso
                (xa_air_v_op_tag(al_nth(2, As)) =:= 'imm-i') andalso
                al_truthy(xa_air_s3_fixnum_p(xa_air_v_op_arg1(al_nth(2, As))))) of
                true -> Disp = xa_air_v_op_arg1(al_nth(2, As)),
                Blen = xa_air_r22_i32v_len(Fn, Blks, xa_air_v_op_arg1(al_nth(1, As)), B1, Vt, DefM, Idom, Nb),
                ((Blen > 0) andalso
                    (Blen =< 268435455) andalso
                    (Disp >= 11) andalso
                    ((al_wrap((Disp - 11)) band 3) =:= 0) andalso
                    ((al_wrap((Disp - 11)) bsr 2) < Blen));
                false -> case ((Op =:= "l.loadx") andalso
                    (xa_list_len(As) =:= 5) andalso
                    (xa_air_v_op_tag(al_nth(0, As)) =:= 'imm-type') andalso
                    (al_str(xa_air_v_op_arg1(al_nth(0, As))) =:= "i32") andalso
                    (xa_air_v_op_tag(al_nth(1, As)) =:= var) andalso
                    (xa_air_v_op_tag(al_nth(2, As)) =:= var) andalso
                    (xa_air_v_op_tag(al_nth(3, As)) =:= 'imm-i') andalso
                    (xa_air_v_op_arg1(al_nth(3, As)) =:= 4) andalso
                    (xa_air_v_op_tag(al_nth(4, As)) =:= 'imm-i') andalso
                    al_truthy(xa_air_s3_fixnum_p(xa_air_v_op_arg1(al_nth(4, As))))) of
                    true -> Disp_1 = xa_air_v_op_arg1(al_nth(4, As)),
                    Blen_1 = xa_air_r22_i32v_len(Fn, Blks, xa_air_v_op_arg1(al_nth(1, As)), B1, Vt, DefM, Idom, Nb),
                    Irg = maps:get(xa_air_v_op_arg1(al_nth(2, As)), Rm, nil),
                    ((Blen_1 > 0) andalso
                        (Blen_1 =< 268435455) andalso
                        (Disp_1 >= 11) andalso
                        ((al_wrap((Disp_1 - 11)) band 3) =:= 0) andalso
                        (is_list(Irg) andalso Irg =/= []) andalso
                        (al_car(Irg) >= 0) andalso
                        (al_cdr(Irg) =< 268435455) andalso
                        (al_wrap(((al_wrap((Disp_1 - 11)) bsr 2) + al_cdr(Irg))) < Blen_1));
                    false -> nil
                end
            end
        end
    end.

%% Check all instructions `i..lim-1` in `iv` are safe to speculate into `b1`.
% local
% -spec xa_air_r22_za_iv_ok_p(list(), integer(), integer(), any(), list(), integer(), any(), any(), any(), integer(), any()) -> boolean().
xa_air_r22_za_iv_ok_p(Iv, I, Lim, Fn, Blks, B1, Vt, DefM, Idom, Nb, Rm) ->
    case (I >= Lim) of
        true -> true;
        false -> case (not al_truthy(xa_air_r22_za_inst_ok_p(al_at(Iv, I), Fn, Blks, B1, Vt, DefM, Idom, Nb, Rm))) of
            true -> nil;
            false -> xa_air_r22_za_iv_ok_p(Iv, al_wrap((I + 1)), Lim, Fn, Blks, B1, Vt, DefM, Idom, Nb, Rm)
        end
    end.

%% Extract `v` when `ins` is plain `(= (cnm b1) (l.eq v (i 0)))` with `v` an `i64` var, else `""`.
% local
% -spec xa_air_r22_za_eq0_var(any(), string(), any()) -> string().
xa_air_r22_za_eq0_var(Ins, Cnm, Vt) ->
    Ds = xa_air_inst_dsts(Ins),
    As = xa_air_inst_args(Ins),
    case (al_null(xa_air_inst_attrs(Ins)) andalso
        al_null(xa_air_inst_facts(Ins)) andalso
        (al_str(xa_air_inst_op(Ins)) =:= "l.eq") andalso
        (is_list(Ds) andalso Ds =/= []) andalso
        al_null(al_cdr(Ds)) andalso
        (xa_air_v_dst_name(al_car(Ds)) =:= Cnm) andalso
        (al_str(xa_air_v_param_type(al_car(Ds))) =:= "b1") andalso
        (xa_list_len(As) =:= 2) andalso
        (xa_air_v_op_tag(al_nth(0, As)) =:= var) andalso
        (al_str(xa_air_v_op_type(al_nth(0, As), Vt)) =:= "i64") andalso
        (xa_air_v_op_tag(al_nth(1, As)) =:= 'imm-i') andalso
        (xa_air_v_op_arg1(al_nth(1, As)) =:= 0)) of
        true -> xa_air_v_op_arg1(al_nth(0, As));
        false -> ""
    end.

%% Collect elements `i..lim-1` of `iv` onto `acc`, replacing `(l.sext (type i64) x_i32)` with `(l.zext (type i64) x_i32)`
%% in-place when its dest equals `ztarget` (and `ztarget` has single use, so x86-64 fuses directly into `op 42`/`135`!).
% local
% -spec xa_air_r22_za_take_z(list(), integer(), integer(), string(), any(), any()) -> any().
xa_air_r22_za_take_z(Iv, I, Lim, Ztarget, Vt, Acc) ->
    case (I >= Lim) of
        true -> Acc;
        false ->
            Ins = al_at(Iv, I),
            Ds = xa_air_inst_dsts(Ins),
            As = xa_air_inst_args(Ins),
            Ni = case ((not (Ztarget =:= "")) andalso
                al_null(xa_air_inst_attrs(Ins)) andalso
                al_null(xa_air_inst_facts(Ins)) andalso
                (al_str(xa_air_inst_op(Ins)) =:= "l.sext") andalso
                (is_list(Ds) andalso Ds =/= []) andalso
                al_null(al_cdr(Ds)) andalso
                (xa_air_v_dst_name(al_car(Ds)) =:= Ztarget) andalso
                (xa_list_len(As) =:= 2) andalso
                (xa_air_v_op_tag(al_nth(0, As)) =:= 'imm-type') andalso
                (al_str(xa_air_v_op_arg1(al_nth(0, As))) =:= "i64") andalso
                (xa_air_v_op_tag(al_nth(1, As)) =:= var) andalso
                (al_str(xa_air_v_op_type(al_nth(1, As), Vt)) =:= "i32")) of
                true -> xa_air_mk_inst(Ds, "l.zext", As, nil, xa_air_inst_src(Ins), nil);
                false -> Ins
            end,
            xa_air_r22_za_take_z(Iv, al_wrap((I + 1)), Lim, Ztarget, Vt, al_cons(Ni, Acc))
    end.

%% True when `b1` is itself a non-entry continuation of a short-circuit chain targeting `f-op`
%% (sole pred `p0` ends in `(br _ (blk b1) f-op)`), preserving the primary fast filter on `p0`.
% local
% -spec xa_air_r22_za_chained_p(integer(), list(), any(), any()) -> boolean().
xa_air_r22_za_chained_p(B1, Blks, PredsM, FOp) ->
    Ps1 = maps:get(B1, PredsM, nil),
    case (not ((is_list(Ps1) andalso Ps1 =/= []) andalso al_null(al_cdr(Ps1)))) of
        true -> nil;
        false ->
            P0 = al_car(Ps1),
            Tm0 = xa_air_blk_term(al_at(Blks, P0)),
            Tas0 = case (Tm0 =:= nil orelse Tm0 =:= []) of
                true -> nil;
                false -> xa_air_term_args(Tm0)
            end,
            ((not (Tm0 =:= nil orelse Tm0 =:= [])) andalso
                (al_str(xa_air_term_op(Tm0)) =:= "br") andalso
                (xa_list_len(Tas0) =:= 3) andalso
                (al_nth(2, Tas0) =:= FOp))
    end.

%% RPO pass collapsing `(v1 == 0) && (v2 == 0)` -> `((v1 | v2) == 0)` across sole-pred pure/in-bounds `B1 -> B2`
%% when `B1` is already a chained arm (`A && B && C` -> `A && ((B | C) == 0)`), rewriting single-use `l.sext(i32)`
%% in-place to zero-extending `l.zext(i32)` so x86-64 emits 1-cycle zero-STLF `op 42`/`op 135`.
% local
% -spec xa_air_r22_za_rpo(any(), any(), list(), any(), any(), any(), any(), any(), any(), any(), integer(), any(), any(), any(), any(), integer(), any()) -> any().
xa_air_r22_za_rpo(Rpo, Fn, Blks, Bi, PredsM, Idom, Vt, DefM, UcM, IrefM, Nb, RmEntry, OutRmM, Edits, Merged, Fid, Chg) ->
    case (Rpo =:= nil orelse Rpo =:= []) of
        true ->
            al_cons(case al_truthy(Chg) of
    true -> xa_air_r2_apply_edits(Blks, 0, Nb, Edits, nil);
    false -> Blks
end, Chg);
        false ->
            B1 = al_car(Rpo),
            Blk1 = al_at(Blks, B1),
            Iv1 = xa_air_blk_insts(Blk1),
            N1 = al_len(Iv1),
            RmIn = case (B1 =:= 0) of
                true -> RmEntry;
                false -> xa_air_r20_rf_edge_rm(B1, Blks, Bi, PredsM, DefM, Vt, OutRmM, Idom)
            end,
            Rm0 = xa_air_r18rf_seed_params(xa_air_blk_params(Blk1), RmIn),
            Tm1 = xa_air_blk_term(Blk1),
            Tas1 = case (Tm1 =:= nil orelse Tm1 =:= []) of
                true -> nil;
                false -> xa_air_term_args(Tm1)
            end,
            Ok1 = case (not maps:is_key(B1, Merged)) of
                true ->
                    case (N1 >= 1) of
                        true ->
                            case (not (Tm1 =:= nil orelse Tm1 =:= [])) of
                                true ->
                                    case (al_str(xa_air_term_op(Tm1)) =:= "br") of
                                        true ->
                                            case (xa_list_len(Tas1) =:= 3) of
                                                true ->
                                                    case (xa_air_v_op_tag(al_nth(0, Tas1)) =:= var) of
                                                        true ->
                                                            case (xa_air_v_op_tag(al_nth(1, Tas1)) =:= 'blk-ref') of
                                                                true ->
                                                                    case al_null(xa_air_v_op_arg2(al_nth(1, Tas1))) of
                                                                        true ->
                                                                            case (xa_air_v_op_tag(al_nth(2, Tas1)) =:= 'blk-ref') of
                                                                                true ->
                                                                                    xa_air_r22_za_chained_p(B1, Blks, PredsM, al_nth(2, Tas1));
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
            C1nm = case al_truthy(Ok1) of
                true -> xa_air_v_op_arg1(al_nth(0, Tas1));
                false -> ""
            end,
            V1nm = case (al_truthy(Ok1) andalso (maps:get(C1nm, UcM, nil) =:= 1)) of
                true -> xa_air_r22_za_eq0_var(al_at(Iv1, al_wrap((N1 - 1))), C1nm, Vt);
                false -> ""
            end,
            B2 = case (not (V1nm =:= "")) of
                true -> maps:get(al_str(xa_air_v_op_arg1(al_nth(1, Tas1))), Bi, nil);
                false -> nil
            end,
            Ps2 = case (B2 =:= nil orelse B2 =:= []) of
                true -> nil;
                false -> maps:get(B2, PredsM, nil)
            end,
            Blk2 = case ((not (B2 =:= nil orelse B2 =:= [])) andalso
                (not (B2 =:= B1)) andalso
                (not maps:is_key(B2, Merged)) andalso
                (is_list(Ps2) andalso Ps2 =/= []) andalso
                al_null(al_cdr(Ps2)) andalso
                (al_car(Ps2) =:= B1)) of
                true -> al_at(Blks, B2);
                false -> nil
            end,
            B2nm = case (Blk2 =:= nil orelse Blk2 =:= []) of
                true -> "";
                false -> al_str(xa_air_blk_name(Blk2))
            end,
            Iv2 = case (Blk2 =:= nil orelse Blk2 =:= []) of
                true -> nil;
                false -> xa_air_blk_insts(Blk2)
            end,
            N2 = case (Iv2 =:= nil orelse Iv2 =:= []) of
                true -> 0;
                false -> al_len(Iv2)
            end,
            Tm2 = case (Blk2 =:= nil orelse Blk2 =:= []) of
                true -> nil;
                false -> xa_air_blk_term(Blk2)
            end,
            Tas2 = case (Tm2 =:= nil orelse Tm2 =:= []) of
                true -> nil;
                false -> xa_air_term_args(Tm2)
            end,
            Ok2 = ((not (Blk2 =:= nil orelse Blk2 =:= [])) andalso
                al_null(xa_air_blk_params(Blk2)) andalso
                (not al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(Blk2), "handler"))) andalso
                (not maps:is_key(B2nm, IrefM)) andalso
                (N2 >= 1) andalso
                (N2 =< 4) andalso
                (not (Tm2 =:= nil orelse Tm2 =:= [])) andalso
                (al_str(xa_air_term_op(Tm2)) =:= "br") andalso
                (xa_list_len(Tas2) =:= 3) andalso
                (xa_air_v_op_tag(al_nth(0, Tas2)) =:= var) andalso
                (xa_air_v_op_tag(al_nth(1, Tas2)) =:= 'blk-ref') andalso
                (al_nth(2, Tas2) =:= al_nth(2, Tas1)) andalso
                (not (al_str(xa_air_v_op_arg1(al_nth(1, Tas2))) =:= B2nm))),
            C2nm = case al_truthy(Ok2) of
                true -> xa_air_v_op_arg1(al_nth(0, Tas2));
                false -> ""
            end,
            V2nm = case (al_truthy(Ok2) andalso (maps:get(C2nm, UcM, nil) =:= 1)) of
                true -> xa_air_r22_za_eq0_var(al_at(Iv2, al_wrap((N2 - 1))), C2nm, Vt);
                false -> ""
            end,
            Fire = case (not (V2nm =:= "")) of
                true ->
                    xa_air_r22_za_iv_ok_p(Iv2, 0, al_wrap((N2 - 1)), Fn, Blks, B1, Vt, DefM, Idom, Nb, Rm0);
                false -> nil
            end,
            case (not al_truthy(Fire)) of
                true ->
                    xa_air_r22_za_rpo(
                        al_cdr(Rpo),
                        Fn,
                        Blks,
                        Bi,
                        PredsM,
                        Idom,
                        Vt,
                        DefM,
                        UcM,
                        IrefM,
                        Nb,
                        RmEntry,
                        al_put(OutRmM, B1, Rm0),
                        Edits,
                        Merged,
                        Fid,
                        Chg
                    );
                false ->
                    Src2 = xa_air_inst_src(al_at(Iv2, al_wrap((N2 - 1)))),
                    Z1 = case (maps:get(V1nm, UcM, nil) =:= 1) of
                        true -> V1nm;
                        false -> ""
                    end,
                    Z2 = case (maps:get(V2nm, UcM, nil) =:= 1) of
                        true -> V2nm;
                        false -> ""
                    end,
                    P1 = xa_air_r22_za_take_z(Iv1, 0, al_wrap((N1 - 1)), Z1, Vt, nil),
                    P2 = xa_air_r22_za_take_z(Iv2, 0, al_wrap((N2 - 1)), Z2, Vt, P1),
                    Fr = xa_air_opt_fresh_var("_r22zo_", Fid, Vt),
                    Ornm = al_car(Fr),
                    Fid1 = al_cdr(Fr),
                    IOr = xa_air_mk_inst([[Ornm, "i64"]], "l.or", [[var, V1nm], [var, V2nm]], nil, Src2, nil),
                    IEq = xa_air_mk_inst([[C2nm, "b1"]], "l.eq", [[var, Ornm], ['imm-i', 0]], nil, Src2, nil),
                    Niv1 = xa_air_list_to_vec(lists:reverse([IEq | al_cons(IOr, P2)])),
                    Nb1 = xa_air_mk_blk(B1, xa_air_blk_name(Blk1), xa_air_blk_params(Blk1), Niv1, Tm2, xa_air_blk_attrs(Blk1)),
                    xa_air_r22_za_rpo(
                        al_cdr(Rpo),
                        Fn,
                        Blks,
                        Bi,
                        PredsM,
                        Idom,
                        Vt,
                        DefM,
                        UcM,
                        IrefM,
                        Nb,
                        RmEntry,
                        al_put(OutRmM, B1, Rm0),
                        al_put(Edits, B1, Nb1),
                        al_put(al_put(Merged, B1, true), B2, true),
                        Fid1,
                        true
                    )
            end
    end.

%% General-purpose AIR-L branchless zero-and pass: collapses `(v1 == 0) && (v2 == 0)` -> `((v1 | v2) == 0)` when
%% `B2` contains only pure ALU/cast or proven-in-bounds `i32-vec` loads (up to `rem` rounds).
% local
% -spec xa_air_r22_za_rounds(any(), integer()) -> any().
xa_air_r22_za_rounds(Fn, Rem) ->
    case ((Rem =< 0) orelse (not al_truthy(xa_air_opt_loop_enabled_p(Fn)))) of
        true -> Fn;
        false ->
            Blks = xa_air_fn_blocks(Fn),
            Nb = al_len(Blks),
            Vt = xa_air_fn_valtbl(Fn),
            Bi = xa_air_fn_blkidx(Fn),
            Pri = xa_air_opt_blks_pri(Blks, Bi),
            PredsM = al_nth(0, Pri),
            Rpo = al_nth(1, Pri),
            Idom = al_nth(2, Pri),
            case (not (xa_list_len(Rpo) =:= Nb)) of
                true -> Fn;
                false ->
                    DefM = al_nth(0, xa_air_r1_scan_blks(Blks, 0, Nb, #{}, #{}, #{}, #{})),
                    UcM = xa_air_opt_count_uses_blks(Blks, 0, Nb, #{}),
                    IrefM = xa_air_r22_iref_blks(Blks, 0, Nb, #{}),
                    Rm0 = xa_air_r18rf_seed_params(xa_air_fn_params(Fn), #{}),
                    R = xa_air_r22_za_rpo(
                        Rpo,
                        Fn,
                        Blks,
                        Bi,
                        PredsM,
                        Idom,
                        Vt,
                        DefM,
                        UcM,
                        IrefM,
                        Nb,
                        Rm0,
                        #{},
                        #{},
                        #{},
                        0,
                        nil
                    ),
                    case (not al_truthy(al_cdr(R))) of
                        true -> Fn;
                        false ->
                            xa_air_r22_za_rounds(
                                xa_air_opt_l_cfg_dce(xa_air_opt_l_fn_core(xa_air_opt_rebuild_fn(Fn, al_car(R)))),
                                al_wrap((Rem - 1))
                            )
                    end
            end
    end.

%% General-purpose AIR-L R22 pass: dominated `l.eq`/`l.ne` folding, `(l.sub x C) == 0 -> x == C`,
%% 61-bit all-`sar-3` loop-param unbox, alias-free self-store DSE / forwarding, and branchless zero-and collapse.
xa_air_opt_r22_fn(Fn) ->
    F1 = case (not al_truthy(xa_air_opt_loop_enabled_p(Fn))) of
        true -> Fn;
        false ->
            Blks = xa_air_fn_blocks(Fn),
            Nb = al_len(Blks),
            Vt = xa_air_fn_valtbl(Fn),
            Bi = xa_air_fn_blkidx(Fn),
            Pri = xa_air_opt_blks_pri(Blks, Bi),
            PredsM = al_nth(0, Pri),
            Rpo = al_nth(1, Pri),
            Idom = al_nth(2, Pri),
            case (not (xa_list_len(Rpo) =:= Nb)) of
                true -> Fn;
                false ->
                    DefM = al_nth(0, xa_air_r1_scan_blks(Blks, 0, Nb, #{}, #{}, #{}, #{})),
                    HrefM = xa_air_r18_href_blks(Blks, 0, Nb, #{}),
                    IrefM = xa_air_r22_iref_blks(Blks, 0, Nb, #{}),
                    S610 = xa_air_r22_s61_blks(Blks, 0, Nb, Vt, xa_air_r22_seed_s61_ps(xa_air_fn_params(Fn), #{})),
                    S61M = xa_air_r22_s61_params(Blks, 0, Nb, IrefM, S610),
                    R = xa_air_r22_rpo(Rpo, Blks, Bi, PredsM, Idom, Vt, DefM, HrefM, IrefM, S61M, Nb, #{}, #{}, #{}, nil),
                    case (not al_truthy(al_nth(2, R))) of
                        true -> Fn;
                        false ->
                            _Th1 = case (al_len(al_nth(1, R)) =:= 0) of
                                true -> al_nth(0, R);
                                false -> xa_air_opt_apply_subst_blks(al_nth(0, R), 0, Nb, al_nth(1, R), nil)
                            end,
                            _Th2 = xa_air_opt_rebuild_fn(Fn, _Th1),
                            _Th3 = xa_air_opt_l_fn_core(_Th2),
                            xa_air_opt_l_cfg_dce(_Th3)
                    end
            end
    end,
    xa_air_r22_za_rounds(F1, 2).

%% Tail-recursive worklist walk over `br` condition conjuncts (`l.ne _ 0`, `l.and`, `l.zext`), recording
%% `i64` `(l.gt (l.add y 8*m) y)` (`m >= 1`) and `(l.lt (l.sub z 8*d) z)` (`d >= 1`) overflow guards true at `tid` in `ovf-m`.
% local
% -spec xa_air_r1_ovf_walk(any(), integer(), any(), any(), any()) -> any().
xa_air_r1_ovf_walk(Wl, Tid, DefM, Vt, OvfM) ->
    case (Wl =:= nil orelse Wl =:= []) of
        true -> OvfM;
        false ->
            It = al_car(Wl),
            Rest = al_cdr(Wl),
            Cn = al_car(It),
            D = al_cdr(It),
            Ins = case (D =< 0) of
                true -> nil;
                false -> maps:get(Cn, DefM, nil)
            end,
            case (Ins =:= nil orelse Ins =:= []) of
                true -> xa_air_r1_ovf_walk(Rest, Tid, DefM, Vt, OvfM);
                false ->
                    Op = al_str(xa_air_inst_op(Ins)),
                    As = xa_air_inst_args(Ins),
                    D1 = al_wrap((D - 1)),
                    case ((Op =:= "l.ne") andalso
                        (xa_list_len(As) =:= 2) andalso
                        (xa_air_v_op_tag(al_nth(0, As)) =:= var) andalso
                        (al_nth(1, As) =:= ['imm-i', 0])) of
                        true -> xa_air_r1_ovf_walk(al_cons(al_cons(xa_air_v_op_arg1(al_nth(0, As)), D1), Rest), Tid, DefM, Vt, OvfM);
                        false -> case ((Op =:= "l.zext") andalso
                            (xa_list_len(As) =:= 2) andalso
                            (xa_air_v_op_tag(al_nth(1, As)) =:= var)) of
                            true -> xa_air_r1_ovf_walk(al_cons(al_cons(xa_air_v_op_arg1(al_nth(1, As)), D1), Rest), Tid, DefM, Vt, OvfM);
                            false -> case ((Op =:= "l.and") andalso (xa_list_len(As) =:= 2)) of
                                true -> W1 = case (xa_air_v_op_tag(al_nth(1, As)) =:= var) of
                                    true -> al_cons(al_cons(xa_air_v_op_arg1(al_nth(1, As)), D1), Rest);
                                    false -> Rest
                                end,
                                W2 = case (xa_air_v_op_tag(al_nth(0, As)) =:= var) of
                                    true -> al_cons(al_cons(xa_air_v_op_arg1(al_nth(0, As)), D1), W1);
                                    false -> W1
                                end,
                                xa_air_r1_ovf_walk(W2, Tid, DefM, Vt, OvfM);
                                false -> case ((Op =:= "l.gt") andalso
                                    (xa_list_len(As) =:= 2) andalso
                                    (xa_air_v_op_tag(al_nth(0, As)) =:= var) andalso
                                    (xa_air_v_op_tag(al_nth(1, As)) =:= var)) of
                                    true -> Ai = maps:get(xa_air_v_op_arg1(al_nth(0, As)), DefM, nil),
                                    Y = xa_air_v_op_arg1(al_nth(1, As)),
                                    Aas = case ((not (Ai =:= nil orelse Ai =:= [])) andalso
                                        (al_str(xa_air_inst_op(Ai)) =:= "l.add") andalso
                                        (al_str(xa_air_v_param_type(al_car(xa_air_inst_dsts(Ai)))) =:= "i64") andalso
                                        (al_str(xa_air_v_val_type(Y, Vt)) =:= "i64")) of
                                        true -> xa_air_inst_args(Ai);
                                        false -> nil
                                    end,
                                    M1 = case ((xa_list_len(Aas) =:= 2) andalso
                                        (xa_air_v_op_tag(al_nth(0, Aas)) =:= var) andalso
                                        (xa_air_v_op_arg1(al_nth(0, Aas)) =:= Y) andalso
                                        (xa_air_v_op_tag(al_nth(1, Aas)) =:= 'imm-i') andalso
                                        al_truthy(xa_air_s3_fixnum_p(xa_air_v_op_arg1(al_nth(1, Aas)))) andalso
                                        (xa_air_v_op_arg1(al_nth(1, Aas)) > 0) andalso
                                        ((xa_air_v_op_arg1(al_nth(1, Aas)) band 7) =:= 0)) of
                                        true -> al_put(OvfM, Y, al_cons([gt, Tid, (xa_air_v_op_arg1(al_nth(1, Aas)) bsr 3)], maps:get(Y, OvfM, nil)));
                                        false -> OvfM
                                    end,
                                    xa_air_r1_ovf_walk(Rest, Tid, DefM, Vt, M1);
                                    false -> case ((Op =:= "l.lt") andalso
                                        (xa_list_len(As) =:= 2) andalso
                                        (xa_air_v_op_tag(al_nth(0, As)) =:= var) andalso
                                        (xa_air_v_op_tag(al_nth(1, As)) =:= var)) of
                                        true -> Y_1 = xa_air_v_op_arg1(al_nth(0, As)),
                                        Z = xa_air_v_op_arg1(al_nth(1, As)),
                                        Si = maps:get(Y_1, DefM, nil),
                                        Sas = case ((not (Si =:= nil orelse Si =:= [])) andalso
                                            (al_str(xa_air_inst_op(Si)) =:= "l.sub") andalso
                                            (al_str(xa_air_v_param_type(al_car(xa_air_inst_dsts(Si)))) =:= "i64") andalso
                                            (al_str(xa_air_v_val_type(Z, Vt)) =:= "i64")) of
                                            true -> xa_air_inst_args(Si);
                                            false -> nil
                                        end,
                                        M1_1 = case ((xa_list_len(Sas) =:= 2) andalso
                                            (xa_air_v_op_tag(al_nth(0, Sas)) =:= var) andalso
                                            (xa_air_v_op_arg1(al_nth(0, Sas)) =:= Z) andalso
                                            (xa_air_v_op_tag(al_nth(1, Sas)) =:= 'imm-i') andalso
                                            al_truthy(xa_air_s3_fixnum_p(xa_air_v_op_arg1(al_nth(1, Sas)))) andalso
                                            (xa_air_v_op_arg1(al_nth(1, Sas)) > 0) andalso
                                            ((xa_air_v_op_arg1(al_nth(1, Sas)) band 7) =:= 0)) of
                                            true -> al_put(OvfM, Y_1, al_cons([sub, Tid, (xa_air_v_op_arg1(al_nth(1, Sas)) bsr 3), Z], maps:get(Y_1, OvfM, nil)));
                                            false -> OvfM
                                        end,
                                        xa_air_r1_ovf_walk(Rest, Tid, DefM, Vt, M1_1);
                                        false -> xa_air_r1_ovf_walk(Rest, Tid, DefM, Vt, OvfM)
                                    end
                                end
                            end
                        end
                    end
            end
    end.

%% Collect single-pred signed `l.lt` branch facts (`x -> (list (tid . y) ...)`) and overflow guards into `(lt-m . ovf-m)`.
% -spec xa_air_r1_collect_lt(list(), integer(), integer(), any(), any(), any(), any(), any(), any(), any(), any()) -> any().
xa_air_r1_collect_lt(Blocks, B, Nb, Blkidx, PredCnt, DefM, Vt, M8M, SwM, LtM, OvfM) ->
    case (B >= Nb) of
        true -> al_cons(LtM, OvfM);
        false ->
            Blk = al_at(Blocks, B),
            Tm = xa_air_blk_term(Blk),
            case ((Tm =:= nil orelse Tm =:= []) orelse (not (al_str(xa_air_term_op(Tm)) =:= "br"))) of
                true -> xa_air_r1_collect_lt(Blocks, al_wrap((B + 1)), Nb, Blkidx, PredCnt, DefM, Vt, M8M, SwM, LtM, OvfM);
                false ->
                    Tas = xa_air_term_args(Tm),
                    Ok = ((xa_list_len(Tas) =:= 3) andalso
                        (xa_air_v_op_tag(al_nth(0, Tas)) =:= var) andalso
                        (xa_air_v_op_tag(al_nth(1, Tas)) =:= 'blk-ref')),
                    Tid = case al_truthy(Ok) of
                        true -> maps:get(xa_air_v_op_arg1(al_nth(1, Tas)), Blkidx, nil);
                        false -> nil
                    end,
                    case ((Tid =:= nil orelse Tid =:= []) orelse (not (maps:get(Tid, PredCnt, nil) =:= 1))) of
                        true -> xa_air_r1_collect_lt(Blocks, al_wrap((B + 1)), Nb, Blkidx, PredCnt, DefM, Vt, M8M, SwM, LtM, OvfM);
                        false ->
                            Cn = xa_air_v_op_arg1(al_nth(0, Tas)),
                            Ci = maps:get(Cn, DefM, nil),
                            Ovf1 = xa_air_r1_ovf_walk([al_cons(Cn, 10)], Tid, DefM, Vt, OvfM),
                            Lt1 = case ((not (Ci =:= nil orelse Ci =:= [])) andalso
                                (al_str(xa_air_inst_op(Ci)) =:= "l.lt") andalso
                                (xa_list_len(xa_air_inst_args(Ci)) =:= 2) andalso
                                (xa_air_v_op_tag(al_nth(0, xa_air_inst_args(Ci))) =:= var) andalso
                                (xa_air_v_op_tag(al_nth(1, xa_air_inst_args(Ci))) =:= var)) of
                                true ->
                                    Vx = xa_air_v_op_arg1(al_nth(0, xa_air_inst_args(Ci))),
                                    Vy = xa_air_v_op_arg1(al_nth(1, xa_air_inst_args(Ci))),
                                    case ((al_str(xa_air_v_val_type(Vx, Vt)) =:= "i64") andalso
                                        (al_str(xa_air_v_val_type(Vy, Vt)) =:= "i64") andalso
                                        (maps:is_key(Vy, M8M) orelse (xa_air_r1_op_sw([var, Vy], SwM) =< 61))) of
                                        true -> al_put(LtM, Vx, al_cons(al_cons(Tid, Vy), maps:get(Vx, LtM, nil)));
                                        false -> LtM
                                    end;
                                false -> LtM
                            end,
                            xa_air_r1_collect_lt(Blocks, al_wrap((B + 1)), Nb, Blkidx, PredCnt, DefM, Vt, M8M, SwM, Lt1, Ovf1)
                    end
            end
    end.

%% Proven positive signed headroom (in raw fixnum steps `k >= 1`) for `y` at block `b` from `ovf-m` (depth-bounded).
%% On raw path (`raw-p` true), only look up `ovf-m` (8x tagged units) after unwrapping explicit `i64` `(l.sar y0 3)`.
% local
% -spec xa_air_r1_y_headroom(any(), integer(), any(), any(), any(), any(), integer(), integer()) -> any().
xa_air_r1_y_headroom(Y, B, RawP, DefM, OvfM, Idom, Nb, D) ->
    case (D =< 0) of
        true -> 1;
        false ->
            Yi = case al_truthy(RawP) of
                true -> maps:get(Y, DefM, nil);
                false -> nil
            end,
            Yas = case ((not (Yi =:= nil orelse Yi =:= [])) andalso
                (al_str(xa_air_inst_op(Yi)) =:= "l.sar") andalso
                (al_str(xa_air_v_param_type(al_car(xa_air_inst_dsts(Yi)))) =:= "i64")) of
                true -> xa_air_inst_args(Yi);
                false -> nil
            end,
            Y0 = case (not al_truthy(RawP)) of
                true -> Y;
                false -> case ((xa_list_len(Yas) =:= 2) andalso
                    (xa_air_v_op_tag(al_nth(0, Yas)) =:= var) andalso
                    (al_nth(1, Yas) =:= ['imm-i', 3])) of
                    true -> xa_air_v_op_arg1(al_nth(0, Yas));
                    false -> nil
                end
            end,
            case (Y0 =:= nil orelse Y0 =:= []) of
                true -> 1;
                false -> xa_air_r1_yh_scan(maps:get(Y0, OvfM, nil), B, DefM, OvfM, Idom, Nb, D, 1)
            end
    end.

%% Scan `ovf-m` entries for tagged `y0`, taking the maximum signed headroom proven by dominating guards.
% local
% -spec xa_air_r1_yh_scan(any(), integer(), any(), any(), any(), integer(), integer(), integer()) -> any().
xa_air_r1_yh_scan(Es, B, DefM, OvfM, Idom, Nb, D, Best) ->
    case (Es =:= nil orelse Es =:= []) of
        true -> Best;
        false ->
            E = al_car(Es),
            Tag = al_nth(0, E),
            Tb = al_nth(1, E),
            case (not al_truthy(xa_air_r1_dom_p(Tb, B, Idom, Nb))) of
                true -> xa_air_r1_yh_scan(al_cdr(Es), B, DefM, OvfM, Idom, Nb, D, Best);
                false ->
                    H = case (Tag =:= gt) of
                        true -> al_wrap((al_nth(2, E) + 1));
                        false -> al_wrap((al_nth(2, E) + xa_air_r1_y_headroom(al_nth(3, E), B, nil, DefM, OvfM, Idom, Nb, al_wrap((D - 1)))))
                    end,
                    xa_air_r1_yh_scan(
                        al_cdr(Es),
                        B,
                        DefM,
                        OvfM,
                        Idom,
                        Nb,
                        D,
                        case (H > Best) of
                            true -> H;
                            false -> Best
                        end
                    )
            end
    end.

%% True when `v` has a dominating `(l.lt v y)` at block `b` with proven signed headroom `>= k`.
%% On raw path (`raw-p` true), require `sw(y) <= 61` (never accept `m8-m`-only tagged bounds).
% -spec xa_air_r1_lt_ok_p(any(), integer(), integer(), any(), any(), any(), any(), any(), integer()) -> any().
xa_air_r1_lt_ok_p(Es, K, B, RawP, SwM, DefM, OvfM, Idom, Nb) ->
    case (Es =:= nil orelse Es =:= []) of
        true -> nil;
        false -> case al_truthy(begin
            Vy = al_cdr(al_car(Es)),
            case al_truthy(xa_air_r1_dom_p(al_car(al_car(Es)), B, Idom, Nb)) of
                true ->
                    (((not al_truthy(RawP)) orelse (xa_air_r1_op_sw([var, Vy], SwM) =< 61)) andalso
                        ((K =:= 1) orelse
                            ((not al_truthy(RawP)) andalso (xa_air_r1_op_sw([var, Vy], SwM) =< 61)) orelse
                            (xa_air_r1_y_headroom(Vy, B, RawP, DefM, OvfM, Idom, Nb, 3) >= K)));
                false -> nil
            end
        end) of
            true -> true;
            false -> xa_air_r1_lt_ok_p(al_cdr(Es), K, B, RawP, SwM, DefM, OvfM, Idom, Nb)
        end
    end.

%% True when `v` is proven `0 <= v < obj_len < 2^56` at block `b` via a dominating single-pred `l.ult` true branch.
% local
% -spec xa_air_r1_ult_dom_p(any(), integer(), any(), any(), integer()) -> any().
xa_air_r1_ult_dom_p(V, B, UltM, Idom, Nb) ->
    Tb = maps:get(V, UltM, nil),
    case (not (Tb =:= nil orelse Tb =:= [])) of
        true ->
            xa_air_r1_dom_p(Tb, B, Idom, Nb);
        false -> nil
    end.

%% Look up an existing dominating `(l.sar v 3)` result before `(b, idx)` without extending live ranges across unrelated blocks.
% local
% -spec xa_air_r1_dom_s3_list(any(), integer(), integer(), any(), any()) -> any().
xa_air_r1_dom_s3_list(Es, B, Idx, SelfDn, Ctx) ->
    case (Es =:= nil orelse Es =:= []) of
        true -> nil;
        false ->
            E = al_car(Es),
            Dn = al_nth(0, E),
            Db = al_nth(1, E),
            Di = al_nth(2, E),
            Idom = al_at(Ctx, 4),
            Nb = al_at(Ctx, 6),
            BuseM = al_at(Ctx, 8),
            PredCnt = al_at(Ctx, 9),
            DomOk = case (not (Dn =:= SelfDn)) of
                true ->
                    case (Db =:= B) of
                        true -> (Di < Idx);
                        false -> xa_air_r1_dom_p(Db, B, Idom, Nb)
                    end;
                false -> nil
            end,
            NearOk = ((Db =:= B) orelse
                (Db =:= 0) orelse
                maps:is_key(Dn, maps:get(B, BuseM, nil)) orelse
                ((maps:get(B, Idom, nil) =:= Db) andalso (maps:get(B, PredCnt, nil) =:= 1))),
            case (al_truthy(DomOk) andalso al_truthy(NearOk)) of
                true -> Dn;
                false -> xa_air_r1_dom_s3_list(al_cdr(Es), B, Idx, SelfDn, Ctx)
            end
    end.

%% Look up any strictly dominating `i64` `(l.sar v 3)` result for `cmp` untagging (replaces already-live `v`).
% -spec xa_air_r1_any_dom_s3(any(), integer(), integer(), any(), any(), integer()) -> any().
xa_air_r1_any_dom_s3(Es, B, Idx, DefM, Idom, Nb) ->
    case (Es =:= nil orelse Es =:= []) of
        true -> nil;
        false ->
            E = al_car(Es),
            Dn = al_nth(0, E),
            Db = al_nth(1, E),
            Di = al_nth(2, E),
            Ins = maps:get(Dn, DefM, nil),
            case ((not (Ins =:= nil orelse Ins =:= [])) andalso
                (al_str(xa_air_v_param_type(al_car(xa_air_inst_dsts(Ins)))) =:= "i64") andalso
                al_truthy(case (Db =:= B) of
                    true -> (Di < Idx);
                    false -> xa_air_r1_dom_p(Db, B, Idom, Nb)
                end)) of
                true -> Dn;
                false -> xa_air_r1_any_dom_s3(al_cdr(Es), B, Idx, DefM, Idom, Nb)
            end
    end.

%% Shorthand lookup of a nearby dominating `(l.sar v 3)` in `ctx`.
% local
% -spec xa_air_r1_dom_s3(any(), integer(), integer(), any(), any()) -> any().
xa_air_r1_dom_s3(V, B, Idx, SelfDn, Ctx) ->
    xa_air_r1_dom_s3_list(maps:get(V, al_at(Ctx, 3), nil), B, Idx, SelfDn, Ctx).

%% Look up a dominating `(l.sar (l.add bv 8*k1) 3)` with proven `0 <= s1 < obj_len` to reuse via `(l.add s1 (k - k1))`.
% local
% -spec xa_air_r1_dom_s3a_list(any(), integer(), integer(), integer(), any(), any()) -> any().
xa_air_r1_dom_s3a_list(Es, K, B, Idx, SelfDn, Ctx) ->
    case (Es =:= nil orelse Es =:= []) of
        true -> nil;
        false ->
            E = al_car(Es),
            S1 = al_nth(0, E),
            K1 = al_nth(1, E),
            Db = al_nth(2, E),
            Di = al_nth(3, E),
            Dk = al_wrap((K - K1)),
            DomOk = case (not (S1 =:= SelfDn)) of
                true ->
                    case (Db =:= B) of
                        true -> (Di < Idx);
                        false -> xa_air_r1_dom_p(Db, B, al_at(Ctx, 4), al_at(Ctx, 6))
                    end;
                false -> nil
            end,
            case (al_truthy(DomOk) andalso
                (Dk >= 1) andalso
                (Dk =< 16) andalso
                al_truthy(xa_air_r1_ult_dom_p(S1, B, al_at(Ctx, 5), al_at(Ctx, 4), al_at(Ctx, 6)))) of
                true -> [bin, "l.add", [var, S1], [imm, Dk]];
                false -> xa_air_r1_dom_s3a_list(al_cdr(Es), K, B, Idx, SelfDn, Ctx)
            end
    end.

%% Coefficient `k` when `op` is a linear constant multiple `qv * k` (`l.mul`, `l.shl`, or `l.add`/`l.sub`).
% -spec xa_air_opt_lv_lin_mul(any(), any(), any(), integer()) -> any().
xa_air_opt_lv_lin_mul(Op, Qv, Cx, D) ->
    R = xa_air_opt_lv_u_res(Op, al_at(Cx, 3), 0),
    Fx = al_at(Cx, 1),
    case (D > 4) of
        true -> nil;
        false -> case (R =:= Qv) of
            true -> 1;
            false -> case (not al_truthy(xa_air_opt_licm_var_p(R))) of
                true -> nil;
                false -> xa_air_opt_lv_lin_mul_op(xa_air_opt_loop_def_op(R, Fx), xa_air_opt_loop_def_args(R, Fx), Qv, Cx, D)
            end
        end
    end.

%% Mutual helper for `xa-air-opt-lv-lin-mul` over binary arithmetic/shift ops.
% local
% -spec xa_air_opt_lv_lin_mul_op(any(), any(), any(), any(), integer()) -> any().
xa_air_opt_lv_lin_mul_op(Iop, As, Qv, Cx, D) ->
    case (not (xa_list_len(As) =:= 2)) of
        true -> nil;
        false ->
            A0 = xa_air_opt_lv_u_res(al_nth(0, As), al_at(Cx, 3), 0),
            A1 = xa_air_opt_lv_u_res(al_nth(1, As), al_at(Cx, 3), 0),
            C0 = xa_air_opt_lv_i64_const(al_nth(0, As), Cx),
            C1 = xa_air_opt_lv_i64_const(al_nth(1, As), Cx),
            case (Iop =:= "l.mul") of
                true -> case ((A0 =:= Qv) andalso is_number(C1)) of
                    true -> C1;
                    false -> case ((A1 =:= Qv) andalso is_number(C0)) of
                        true -> C0;
                        false -> nil
                    end
                end;
                false -> case (Iop =:= "l.shl") of
                    true -> case ((A0 =:= Qv) andalso is_number(C1) andalso (C1 >= 0) andalso (C1 =< 30)) of
                        true -> al_wrap((1 bsl (C1 band 63)));
                        false -> nil
                    end;
                    false -> case ((Iop =:= "l.add") orelse (Iop =:= "l.sub")) of
                        true -> K0 = xa_air_opt_lv_lin_mul(al_nth(0, As), Qv, Cx, al_wrap((D + 1))),
                        K1 = xa_air_opt_lv_lin_mul(al_nth(1, As), Qv, Cx, al_wrap((D + 1))),
                        case (is_number(K0) andalso is_number(K1)) of
                            true ->
                                case (Iop =:= "l.add") of
                                    true -> (K0 + K1);
                                    false -> (K0 - K1)
                                end;
                            false -> nil
                        end;
                        false -> nil
                    end
                end
            end
    end.

%% Candidate variable leaf inside a `lin-mul` expression `pr`.
% -spec xa_air_opt_lv_lin_mul_root(any(), any(), integer()) -> any().
xa_air_opt_lv_lin_mul_root(Pr, Cx, D) ->
    Fx = al_at(Cx, 1),
    Pb = al_at(Cx, 3),
    case ((D > 4) orelse (not al_truthy(xa_air_opt_licm_var_p(Pr)))) of
        true -> nil;
        false ->
            Iop = xa_air_opt_loop_def_op(Pr, Fx),
            As = xa_air_opt_loop_def_args(Pr, Fx),
            case ((Iop =:= "l.mul") andalso (xa_list_len(As) =:= 2)) of
                true -> xa_air_opt_lv_u_res(
                    al_nth(case is_number(xa_air_opt_lv_i64_const(al_nth(1, As), Cx)) of
                        true -> 0;
                        false -> 1
                    end, As),
                    Pb,
                    0
                );
                false -> case ((Iop =:= "l.shl") andalso (xa_list_len(As) =:= 2)) of
                    true -> xa_air_opt_lv_u_res(al_nth(0, As), Pb, 0);
                    false -> case (((Iop =:= "l.add") orelse (Iop =:= "l.sub")) andalso (xa_list_len(As) =:= 2)) of
                        true -> xa_air_opt_lv_lin_mul_root(xa_air_opt_lv_u_res(al_nth(0, As), Pb, 0), Cx, al_wrap((D + 1)));
                        false -> Pr
                    end
                end
            end
    end.

%% Match 64-bit `trunc_sdiv(x, d)` (`l.sdiv`, `l.mulh` magic multiply, or pow2 shift): returns `(x . d)` or nil.
xa_air_opt_lv_match_sdiv(R, Cx) ->
    Fx = al_at(Cx, 1),
    Pb = al_at(Cx, 3),
    Iop = case al_truthy(xa_air_opt_licm_var_p(R)) of
        true -> xa_air_opt_loop_def_op(R, Fx);
        false -> ""
    end,
    As = case al_truthy(xa_air_opt_licm_var_p(R)) of
        true -> xa_air_opt_loop_def_args(R, Fx);
        false -> nil
    end,
    case ((Iop =:= "l.sdiv") andalso (xa_list_len(As) =:= 2)) of
        true -> D = xa_air_opt_lv_i64_const(al_nth(1, As), Cx),
        case (is_number(D) andalso (D >= 2) andalso (D =< 2147483647)) of
            true -> al_cons(xa_air_opt_lv_u_res(al_nth(0, As), Pb, 0), D);
            false -> nil
        end;
        false -> case ((Iop =:= "l.add") andalso (xa_list_len(As) =:= 2)) of
            true -> A0 = xa_air_opt_lv_u_res(al_nth(0, As), Pb, 0),
            A1 = xa_air_opt_lv_u_res(al_nth(1, As), Pb, 0),
            S0 = case al_truthy(xa_air_opt_licm_var_p(A0)) of
                true ->
                    ((xa_air_opt_loop_def_op(A0, Fx) =:= "l.shr") andalso
                        (xa_air_opt_lv_i64_const(al_nth(1, xa_air_opt_loop_def_args(A0, Fx)), Cx) =:= 63));
                false -> nil
            end,
            S1 = case al_truthy(xa_air_opt_licm_var_p(A1)) of
                true ->
                    ((xa_air_opt_loop_def_op(A1, Fx) =:= "l.shr") andalso
                        (xa_air_opt_lv_i64_const(al_nth(1, xa_air_opt_loop_def_args(A1, Fx)), Cx) =:= 63));
                false -> nil
            end,
            case al_truthy(S1) of
                true -> xa_air_opt_lv_match_sdiv_mulh(
                    A0,
                    xa_air_opt_lv_u_res(al_nth(0, xa_air_opt_loop_def_args(A1, Fx)), Pb, 0),
                    Cx
                );
                false -> case al_truthy(S0) of
                    true -> xa_air_opt_lv_match_sdiv_mulh(
                        A1,
                        xa_air_opt_lv_u_res(al_nth(0, xa_air_opt_loop_def_args(A0, Fx)), Pb, 0),
                        Cx
                    );
                    false -> nil
                end
            end;
            false -> case ((Iop =:= "l.sar") andalso (xa_list_len(As) =:= 2)) of
                true -> K = xa_air_opt_lv_i64_const(al_nth(1, As), Cx),
                Sum = xa_air_opt_lv_u_res(al_nth(0, As), Pb, 0),
                case (is_number(K) andalso
                    (K >= 1) andalso
                    (K =< 30) andalso
                    al_truthy(xa_air_opt_licm_var_p(Sum)) andalso
                    (xa_air_opt_loop_def_op(Sum, Fx) =:= "l.add")) of
                    true -> xa_air_opt_lv_match_sdiv_p2(xa_air_opt_loop_def_args(Sum, Fx), K, Cx);
                    false -> nil
                end;
                false -> nil
            end
        end
    end.

%% Recover and verify constant divisor `d` from the `l.mulh` + opt `l.add x` + opt `l.sar s` half of `trunc_sdiv(x, d)`.
% local
xa_air_opt_lv_match_sdiv_mulh(Sh, X, Cx) ->
    Fx = al_at(Cx, 1),
    Pb = al_at(Cx, 3),
    Sop = case al_truthy(xa_air_opt_licm_var_p(Sh)) of
        true -> xa_air_opt_loop_def_op(Sh, Fx);
        false -> ""
    end,
    Sas = case al_truthy(xa_air_opt_licm_var_p(Sh)) of
        true -> xa_air_opt_loop_def_args(Sh, Fx);
        false -> nil
    end,
    HasS = ((Sop =:= "l.sar") andalso
        (xa_list_len(Sas) =:= 2) andalso
        is_number(xa_air_opt_lv_i64_const(al_nth(1, Sas), Cx))),
    S = case al_truthy(HasS) of
        true -> xa_air_opt_lv_i64_const(al_nth(1, Sas), Cx);
        false -> 0
    end,
    Mid = case al_truthy(HasS) of
        true -> xa_air_opt_lv_u_res(al_nth(0, Sas), Pb, 0);
        false -> Sh
    end,
    Mas = case (al_truthy(xa_air_opt_licm_var_p(Mid)) andalso (xa_air_opt_loop_def_op(Mid, Fx) =:= "l.add")) of
        true -> xa_air_opt_loop_def_args(Mid, Fx);
        false -> nil
    end,
    AddX = ((xa_list_len(Mas) =:= 2) andalso
        ((xa_air_opt_lv_u_res(al_nth(0, Mas), Pb, 0) =:= X) orelse
            (xa_air_opt_lv_u_res(al_nth(1, Mas), Pb, 0) =:= X))),
    Mh = case (not al_truthy(AddX)) of
        true -> Mid;
        false -> case (xa_air_opt_lv_u_res(al_nth(0, Mas), Pb, 0) =:= X) of
            true -> xa_air_opt_lv_u_res(al_nth(1, Mas), Pb, 0);
            false -> xa_air_opt_lv_u_res(al_nth(0, Mas), Pb, 0)
        end
    end,
    case (not ((S >= 0) andalso
        (S =< 62) andalso
        al_truthy(xa_air_opt_licm_var_p(Mh)) andalso
        (xa_air_opt_loop_def_op(Mh, Fx) =:= "l.mulh"))) of
        true -> nil;
        false ->
            Ha = xa_air_opt_loop_def_args(Mh, Fx),
            H0 = xa_air_opt_lv_u_res(al_nth(0, Ha), Pb, 0),
            H1 = xa_air_opt_lv_u_res(al_nth(1, Ha), Pb, 0),
            Ms = case (H0 =:= X) of
                true -> xa_air_opt_lv_i64_const(H1, Cx);
                false -> case (H1 =:= X) of
                    true -> xa_air_opt_lv_i64_const(H0, Cx);
                    false -> nil
                end
            end,
            case ((not is_number(Ms)) orelse (not ((Ms < 0) =:= AddX))) of
                true -> nil;
                false ->
                    Mu = case (Ms < 0) of
                        true -> (Ms + 18446744073709551616);
                        false -> Ms
                    end,
                    D = case (Mu > 0) of
                        true -> al_div((xa_air_opt_lv_pow2(al_wrap((64 + S)), 1) + (Mu - 1)), Mu);
                        false -> 0
                    end,
                    Mg = case ((D >= 3) andalso (D =< 2147483647)) of
                        true -> xa_air_opt_sdiv_magic(D);
                        false -> nil
                    end,
                    case ((is_list(Mg) andalso Mg =/= []) andalso
                        (al_car(Mg) =:= S) andalso
                        (xa_air_opt_i64_wrap(al_cdr(Mg)) == Ms)) of
                        true -> al_cons(X, D);
                        false -> nil
                    end
            end
    end.

%% Match power-of-2 `trunc_sdiv(x, 2^k)` sign-rounding addend.
% local
% -spec xa_air_opt_lv_match_sdiv_p2(any(), integer(), any()) -> any().
xa_air_opt_lv_match_sdiv_p2(As, K, Cx) ->
    Fx = al_at(Cx, 1),
    Pb = al_at(Cx, 3),
    A0 = xa_air_opt_lv_u_res(al_nth(0, As), Pb, 0),
    A1 = xa_air_opt_lv_u_res(al_nth(1, As), Pb, 0),
    case al_truthy(xa_air_opt_lv_sdiv_p2_adj(A1, A0, K, Fx, Pb, Cx)) of
        true -> al_cons(A0, al_wrap((1 bsl (K band 63))));
        false -> case al_truthy(xa_air_opt_lv_sdiv_p2_adj(A0, A1, K, Fx, Pb, Cx)) of
            true -> al_cons(A1, al_wrap((1 bsl (K band 63))));
            false -> nil
        end
    end.

%% True when `adj` is the sign-rounding bias of `trunc_sdiv(x, 2^k)`.
% local
% -spec xa_air_opt_lv_sdiv_p2_adj(any(), any(), integer(), any(), any(), any()) -> any().
xa_air_opt_lv_sdiv_p2_adj(Adj, X, K, Fx, Pb, Cx) ->
    case (not (al_truthy(xa_air_opt_licm_var_p(Adj)) andalso (xa_air_opt_loop_def_op(Adj, Fx) =:= "l.shr"))) of
        true -> nil;
        false ->
            As = xa_air_opt_loop_def_args(Adj, Fx),
            Sh = xa_air_opt_lv_i64_const(al_nth(1, As), Cx),
            In = xa_air_opt_lv_u_res(al_nth(0, As), Pb, 0),
            case ((K =:= 1) andalso (Sh =:= 63) andalso (In =:= X)) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case (K >= 2) of
                        true ->
                            case (Sh =:= al_wrap((64 - K))) of
                                true ->
                                    case al_truthy(xa_air_opt_licm_var_p(In)) of
                                        true ->
                                            ((xa_air_opt_loop_def_op(In, Fx) =:= "l.sar") andalso
                                                (xa_air_opt_lv_u_res(al_nth(0, xa_air_opt_loop_def_args(In, Fx)), Pb, 0) =:= X) andalso
                                                (xa_air_opt_lv_i64_const(al_nth(1, xa_air_opt_loop_def_args(In, Fx)), Cx) =:= 63));
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end
            end
    end.

%% Match untagged `floor_div(x, d)` = `q_t + ((x - q_t * d) >>s 63)`: returns `(x . d)` or nil.
xa_air_opt_lv_match_fdiv(R, Cx) ->
    Fx = al_at(Cx, 1),
    Pb = al_at(Cx, 3),
    case (not (al_truthy(xa_air_opt_licm_var_p(R)) andalso (xa_air_opt_loop_def_op(R, Fx) =:= "l.add"))) of
        true -> nil;
        false ->
            As = xa_air_opt_loop_def_args(R, Fx),
            A0 = xa_air_opt_lv_u_res(al_nth(0, As), Pb, 0),
            A1 = xa_air_opt_lv_u_res(al_nth(1, As), Pb, 0),
            R1 = xa_air_opt_lv_match_fdiv_pair(A0, A1, Cx),
            case al_truthy(R1) of
                true -> R1;
                false -> xa_air_opt_lv_match_fdiv_pair(A1, A0, Cx)
            end
    end.

%% Helper for `xa-air-opt-lv-match-fdiv` testing `(q_t, adj)` in one order.
% local
xa_air_opt_lv_match_fdiv_pair(Qt, Adj, Cx) ->
    Fx = al_at(Cx, 1),
    Pb = al_at(Cx, 3),
    case (not (al_truthy(xa_air_opt_licm_var_p(Adj)) andalso
        (xa_air_opt_loop_def_op(Adj, Fx) =:= "l.sar") andalso
        (xa_air_opt_lv_i64_const(al_nth(1, xa_air_opt_loop_def_args(Adj, Fx)), Cx) =:= 63))) of
        true -> nil;
        false ->
            Sr = xa_air_opt_lv_match_srem(
                xa_air_opt_lv_u_res(al_nth(0, xa_air_opt_loop_def_args(Adj, Fx)), Pb, 0),
                Cx
            ),
            case ((is_list(Sr) andalso Sr =/= []) andalso (al_nth(2, Sr) =:= Qt)) of
                true -> al_cons(al_nth(0, Sr), al_nth(1, Sr));
                false -> nil
            end
    end.

%% Match `floor_mod(x, d)` = `rem + ((rem >>s 63) & d)` or `x - fdiv(x, d) * d`: returns `(x . d)` or nil.
xa_air_opt_lv_match_fmod(R, TagP, Cx) ->
    Fx = al_at(Cx, 1),
    Pb = al_at(Cx, 3),
    Iop = case al_truthy(xa_air_opt_licm_var_p(R)) of
        true -> xa_air_opt_loop_def_op(R, Fx);
        false -> ""
    end,
    As = case al_truthy(xa_air_opt_licm_var_p(R)) of
        true -> xa_air_opt_loop_def_args(R, Fx);
        false -> nil
    end,
    case ((not al_truthy(TagP)) andalso (Iop =:= "l.add") andalso (xa_list_len(As) =:= 2)) of
        true -> A0 = xa_air_opt_lv_u_res(al_nth(0, As), Pb, 0),
        A1 = xa_air_opt_lv_u_res(al_nth(1, As), Pb, 0),
        M1 = xa_air_opt_lv_match_fmod_pair(A0, A1, Cx),
        case al_truthy(M1) of
            true -> M1;
            false -> xa_air_opt_lv_match_fmod_pair(A1, A0, Cx)
        end;
        false -> case ((Iop =:= "l.sub") andalso (xa_list_len(As) =:= 2)) of
            true -> X = xa_air_opt_lv_u_res(al_nth(0, As), Pb, 0),
            Pr = xa_air_opt_lv_u_res(al_nth(1, As), Pb, 0),
            Qv0 = xa_air_opt_lv_lin_mul_root(Pr, Cx, 0),
            Sh3 = case al_truthy(TagP) of
                true ->
                    case al_truthy(xa_air_opt_licm_var_p(Qv0)) of
                        true ->
                            ((xa_air_opt_loop_def_op(Qv0, Fx) =:= "l.shl") andalso
                                (xa_air_opt_lv_i64_const(al_nth(1, xa_air_opt_loop_def_args(Qv0, Fx)), Cx) =:= 3));
                        false -> nil
                    end;
                false -> nil
            end,
            Qv = case al_truthy(Sh3) of
                true -> xa_air_opt_lv_u_res(al_nth(0, xa_air_opt_loop_def_args(Qv0, Fx)), Pb, 0);
                false -> Qv0
            end,
            Fd = case (Qv =:= nil orelse Qv =:= []) of
                true -> nil;
                false -> xa_air_opt_lv_match_fdiv(Qv, Cx)
            end,
            Xm = case (is_list(Fd) andalso Fd =/= []) of
                true ->
                    case (not al_truthy(TagP)) of
                        true -> (al_car(Fd) =:= X);
                        false ->
                            case case al_truthy(xa_air_opt_licm_var_p(al_car(Fd))) of
                                true ->
                                    ((xa_air_opt_loop_def_op(al_car(Fd), Fx) =:= "l.sar") andalso
                                        (xa_air_opt_lv_i64_const(al_nth(1, xa_air_opt_loop_def_args(al_car(Fd), Fx)), Cx) =:= 3) andalso
                                        (xa_air_opt_lv_u_res(al_nth(0, xa_air_opt_loop_def_args(al_car(Fd), Fx)), Pb, 0) =:= X));
                                false -> nil
                            end of
                                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                _ ->
                                    case al_truthy(xa_air_opt_licm_var_p(X)) of
                                        true ->
                                            ((xa_air_opt_loop_def_op(X, Fx) =:= "l.shl") andalso
                                                (xa_air_opt_lv_i64_const(al_nth(1, xa_air_opt_loop_def_args(X, Fx)), Cx) =:= 3) andalso
                                                (xa_air_opt_lv_u_res(al_nth(0, xa_air_opt_loop_def_args(X, Fx)), Pb, 0) =:= al_car(Fd)));
                                        false -> nil
                                    end
                            end
                    end;
                false -> nil
            end,
            Want = case (is_list(Fd) andalso Fd =/= []) of
                true ->
                    case (al_truthy(TagP) andalso (not al_truthy(Sh3))) of
                        true -> (8 * al_cdr(Fd));
                        false -> al_cdr(Fd)
                    end;
                false -> nil
            end,
            case (al_truthy(Xm) andalso (xa_air_opt_lv_lin_mul(Pr, Qv0, Cx, 0) =:= Want)) of
                true -> al_cons(X, al_cdr(Fd));
                false -> nil
            end;
            false -> nil
        end
    end.

%% Helper for `xa-air-opt-lv-match-fmod` testing `(rem, (rem >>s 63) & d)` in one order.
% local
xa_air_opt_lv_match_fmod_pair(Rem, Adj, Cx) ->
    Fx = al_at(Cx, 1),
    Pb = al_at(Cx, 3),
    case (not (al_truthy(xa_air_opt_licm_var_p(Adj)) andalso (xa_air_opt_loop_def_op(Adj, Fx) =:= "l.and"))) of
        true -> nil;
        false ->
            Aa = xa_air_opt_loop_def_args(Adj, Fx),
            Sr = xa_air_opt_lv_match_srem(Rem, Cx),
            D = case (is_list(Sr) andalso Sr =/= []) of
                true -> al_nth(1, Sr);
                false -> nil
            end,
            A0 = xa_air_opt_lv_u_res(al_nth(0, Aa), Pb, 0),
            A1 = xa_air_opt_lv_u_res(al_nth(1, Aa), Pb, 0),
            Sgn = case (is_number(D) andalso (xa_air_opt_lv_i64_const(A1, Cx) =:= D)) of
                true -> A0;
                false -> case (is_number(D) andalso (xa_air_opt_lv_i64_const(A0, Cx) =:= D)) of
                    true -> A1;
                    false -> nil
                end
            end,
            case ((not (Sgn =:= nil orelse Sgn =:= [])) andalso
                al_truthy(xa_air_opt_licm_var_p(Sgn)) andalso
                (xa_air_opt_loop_def_op(Sgn, Fx) =:= "l.sar") andalso
                (xa_air_opt_lv_u_res(al_nth(0, xa_air_opt_loop_def_args(Sgn, Fx)), Pb, 0) =:= Rem) andalso
                (xa_air_opt_lv_i64_const(al_nth(1, xa_air_opt_loop_def_args(Sgn, Fx)), Cx) =:= 63)) of
                true -> al_cons(al_nth(0, Sr), D);
                false -> nil
            end
    end.

%% Unwrap any nested `'idg` wrappers to get the inner node.
xa_air_opt_lv_i32_unwrap(Nd) ->
    case ((is_list(Nd) andalso Nd =/= []) andalso (al_car(Nd) =:= idg)) of
        true -> xa_air_opt_lv_i32_unwrap(al_nth(2, Nd));
        false -> Nd
    end.

%% Interval `(lo . hi)` of `nd` from `ivmap` (falling back to `[-2^31, 2^31-1]`).
xa_air_opt_lv_i32_get_iv(Nd, Ivmap) ->
    case ((is_list(Nd) andalso Nd =/= []) andalso (al_car(Nd) =:= ic)) of
        true -> al_cons(al_nth(1, Nd), al_nth(1, Nd));
        false -> case ((is_list(Nd) andalso Nd =/= []) andalso
            (al_car(Nd) =:= idg) andalso
            (not (Ivmap =:= nil orelse Ivmap =:= [])) andalso
            maps:is_key(al_nth(1, Nd), Ivmap)) of
            true -> maps:get(al_nth(1, Nd), Ivmap, nil);
            false -> case ((not (Ivmap =:= nil orelse Ivmap =:= [])) andalso maps:is_key(("iv:" ++ al_str(Nd)), Ivmap)) of
                true -> maps:get(("iv:" ++ al_str(Nd)), Ivmap, nil);
                false -> al_cons(-2147483648, 2147483647)
            end
        end
    end.

%% Deduplicated trace load names in order from load leaves `ls`.
xa_air_opt_lv_i32_lnames(Ls, Acc, Seen) ->
    case (Ls =:= nil orelse Ls =:= []) of
        true -> lists:reverse(Acc);
        false -> case maps:is_key(al_nth(8, al_car(Ls)), Seen) of
            true -> xa_air_opt_lv_i32_lnames(al_cdr(Ls), Acc, Seen);
            false -> xa_air_opt_lv_i32_lnames(
                al_cdr(Ls),
                al_cons(al_nth(8, al_car(Ls)), Acc),
                al_put(Seen, al_nth(8, al_car(Ls)), true)
            )
        end
    end.

%% Emit small-range unsigned `floor(x / d)` via `(x * M) >>> k` when exact for `[0, hi]`, else nil.
xa_air_opt_lv_sv_small_div(Vx, Hi, D, Ks, Vty, Ms, Fx) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> nil;
        false ->
            K = al_car(Ks),
            P2 = al_wrap((1 bsl (K band 63))),
            M = al_div((P2 + (D - 1)), D),
            Rem = ((M * D) - P2),
            case (((Hi * M) < 4294967296) andalso ((Hi * Rem) < P2)) of
                true ->
                    Cm = xa_air_opt_lv_sv_ic(M, Vty, Ms, Fx),
                    Pr = xa_air_opt_loop_emit(al_cdr(Cm), "lv_dm", Vty, "v.mul", [Vx, al_car(Cm)], Fx),
                    xa_air_opt_loop_emit(al_cdr(Pr), "lv_ds", Vty, "v.shr", [al_car(Pr), ['imm-i', K]], Fx);
                false -> xa_air_opt_lv_sv_small_div(Vx, Hi, D, al_cdr(Ks), Vty, Ms, Fx)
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

al_pairp([_ | _]) -> true;
al_pairp(_) -> false.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

