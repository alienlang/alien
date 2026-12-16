% [Alien pure view (erlang) | 213 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_air_opt_r22_fn/1, xa_air_r1_collect_lt/11, xa_air_r1_lt_ok_p/9, xa_air_r1_any_dom_s3/6, xa_air_opt_lv_lin_mul/4, xa_air_opt_lv_lin_mul_root/3, xa_air_opt_lv_match_sdiv/2, xa_air_opt_lv_match_fdiv/2, xa_air_opt_lv_match_fmod/3, xa_air_opt_lv_i32_unwrap/1, xa_air_opt_lv_i32_get_iv/2, xa_air_opt_lv_i32_lnames/3, xa_air_opt_lv_sv_small_div/7, xa_air_opt_r8_memloop_fn/1, xa_air_opt_r8_fold_idx_mem_fn/1, xa_air_opt_r8_constprop_index/1, xa_air_opt_r8_constprop_mod/2, xa_air_opt_r8_sink_extract_fn/1, xa_air_opt_r8_cold_ret_fn/1, xa_air_opt_r8_ifconv_inc_fn/1, xa_air_rt_s_sum_atom/2, xa_air_rt_s_sum_atom_p/1, xa_air_rt_s_sum_parts/1, xa_air_rt_s_sum_atoms_for/3, xa_air_rt_s_sum_noovf_p/3, xa_air_rt_s_prop_sum_lb/3, xa_air_rt_s_sum_inbounds_p/5, xa_air_rt_s_lin_sum_atom/2, xa_air_rt_s_post_cmp_sums/3, xa_air_rt_s_elim_sums/2, xa_air_rt_s_sum_has_p/2, xa_air_rt_s_sum3_after_while/5, xa_air_rt_s_while_nonzero_trip/4, xa_air_dt_unsafe_p/3, xa_air_opt_dedup_traps_fn/1, xa_air_r8_mk/4, xa_air_r8_opstr/1, xa_air_r8_load3_var/2, xa_air_r8_term_edges/4, xa_air_r8_ren_blk/6, xa_air_r8_emit_zand/5, xa_air_r8_fresh_n/5, xa_air_r8_loop_ctx/4, xa_air_r8_hdr_dset/4, xa_air_kd_sec_backs/7, xa_air_opt_kd_sec_bounds/9, xa_air_kd_has_self_tc_p/4, xa_air_kd_param_rng_fact/2, xa_air_kd_merge_b0_seed/2, xa_air_kd_build_mod8_m/5, xa_air_kd_stamp_hdr_rngs/4]).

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

%% True when block `b` has the `loop-header` attribute.
% local
xa_r8ml_lh_p(Blk) ->
    xa_air_v_has_attr_p(xa_air_blk_attrs(Blk), "loop-header").

%% Count loop-header blocks in `blocks[i..n)` (fast O(N) skip gate).
% local
% -spec xa_r8ml_count_lh(list(), integer(), integer(), integer()) -> any().
xa_r8ml_count_lh(Blocks, I, N, C) ->
    case (I >= N) of
        true -> C;
        false -> case al_truthy(xa_r8ml_lh_p(al_at(Blocks, I))) of
            true -> xa_r8ml_count_lh(Blocks, al_wrap((I + 1)), N, al_wrap((C + 1)));
            false -> xa_r8ml_count_lh(Blocks, al_wrap((I + 1)), N, C)
        end
    end.

%% Collect single-dst `l.sub`/`l.add`/`l.ptr.add` definitions across `blocks[i..n)` into `m`.
% local
% -spec xa_r8ml_defs_insts(list(), integer(), integer(), any()) -> any().
xa_r8ml_defs_insts(Insts, I, N, M) ->
    case (I >= N) of
        true -> M;
        false ->
            Ins = al_at(Insts, I),
            Ds = xa_air_inst_dsts(Ins),
            Op = al_str(xa_air_inst_op(Ins)),
            case ((is_list(Ds) andalso Ds =/= []) andalso
                al_null(al_cdr(Ds)) andalso
                al_null(xa_air_inst_attrs(Ins)) andalso
                ((Op =:= "l.sub") orelse (Op =:= "l.add") orelse (Op =:= "l.ptr.add") orelse (Op =:= "l.trunc"))) of
                true -> xa_r8ml_defs_insts(Insts, al_wrap((I + 1)), N, al_put(M, xa_air_v_dst_name(al_car(Ds)), Ins));
                false -> xa_r8ml_defs_insts(Insts, al_wrap((I + 1)), N, M)
            end
    end.

%% Scan all blocks for `xa-r8ml-defs-insts` and compute predecessor counts `pc-m` per block name.
% local
% -spec xa_r8ml_scan_blks(list(), integer(), integer(), any(), any()) -> any().
xa_r8ml_scan_blks(Blocks, I, N, DefM, PcM) ->
    case (I >= N) of
        true -> al_cons(DefM, PcM);
        false ->
            Blk = al_at(Blocks, I),
            Iv = xa_air_blk_insts(Blk),
            Dm1 = xa_r8ml_defs_insts(Iv, 0, al_len(Iv), DefM),
            Tm = xa_air_blk_term(Blk),
            Pc1 = case (Tm =:= nil orelse Tm =:= []) of
                true -> PcM;
                false -> xa_r8ml_count_term_preds(xa_air_term_args(Tm), PcM)
            end,
            xa_r8ml_scan_blks(Blocks, al_wrap((I + 1)), N, Dm1, Pc1)
    end.

%% Increment predecessor counts for each `blk-ref` target (including `sw-arm` targets) in terminator args `xs`.
% local
xa_r8ml_count_term_preds(Xs, PcM) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> PcM;
        false ->
            A = al_car(Xs),
            Tg = case (is_list(A) andalso A =/= []) of
                true -> xa_air_v_op_tag(A);
                false -> nil
            end,
            case (Tg =:= 'blk-ref') of
                true -> Tn = xa_air_v_op_arg1(A),
                xa_r8ml_count_term_preds(
                    al_cdr(Xs),
                    al_put(PcM, Tn, al_wrap((case maps:is_key(Tn, PcM) of
                        true -> maps:get(Tn, PcM, nil);
                        false -> 0
                    end + 1)))
                );
                false -> case (Tg =:= 'sw-arm') of
                    true -> xa_r8ml_count_term_preds(al_cons(al_nth(2, A), al_cdr(Xs)), PcM);
                    false -> xa_r8ml_count_term_preds(al_cdr(Xs), PcM)
                end
            end
    end.

%% True when any operand in worklist `wl` references variable name `vn`.
% local
xa_r8ml_ops_use_p(Wl, Vn) ->
    case (Wl =:= nil orelse Wl =:= []) of
        true -> nil;
        false ->
            A = al_car(Wl),
            R = al_cdr(Wl),
            Tg = case (is_list(A) andalso A =/= []) of
                true -> xa_air_v_op_tag(A);
                false -> nil
            end,
            case ((Tg =:= var) andalso (xa_air_v_op_arg1(A) =:= Vn)) of
                true -> true;
                false -> case (Tg =:= 'blk-ref') of
                    true -> xa_r8ml_ops_use_p(xa_append_fast(xa_air_v_op_arg2(A), R), Vn);
                    false -> case (Tg =:= 'sw-arm') of
                        true -> xa_r8ml_ops_use_p(al_cons(al_nth(2, A), R), Vn);
                        false -> xa_r8ml_ops_use_p(R, Vn)
                    end
                end
            end
    end.

%% True when variable `vn` is used anywhere in `blocks[i..n)` outside block-name set `skip-m`.
% local
% -spec xa_r8ml_used_outside_p(list(), integer(), integer(), any(), any()) -> any().
xa_r8ml_used_outside_p(Blocks, I, N, SkipM, Vn) ->
    case (I >= N) of
        true -> nil;
        false ->
            Blk = al_at(Blocks, I),
            case maps:is_key(xa_air_blk_name(Blk), SkipM) of
                true -> xa_r8ml_used_outside_p(Blocks, al_wrap((I + 1)), N, SkipM, Vn);
                false ->
                    Iv = xa_air_blk_insts(Blk),
                    Tm = xa_air_blk_term(Blk),
                    Hit = case xa_r8ml_insts_use_p(Iv, 0, al_len(Iv), Vn) of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            case (not (Tm =:= nil orelse Tm =:= [])) of
                                true ->
                                    xa_r8ml_ops_use_p(xa_air_term_args(Tm), Vn);
                                false -> nil
                            end
                    end,
                    case al_truthy(Hit) of
                        true -> true;
                        false -> xa_r8ml_used_outside_p(Blocks, al_wrap((I + 1)), N, SkipM, Vn)
                    end
            end
    end.

%% True when any instruction in `insts[i..n)` uses variable `vn`.
% local
% -spec xa_r8ml_insts_use_p(list(), integer(), integer(), any()) -> any().
xa_r8ml_insts_use_p(Insts, I, N, Vn) ->
    case (I >= N) of
        true -> nil;
        false -> case al_truthy(xa_r8ml_ops_use_p(xa_air_inst_args(al_at(Insts, I)), Vn)) of
            true -> true;
            false -> xa_r8ml_insts_use_p(Insts, al_wrap((I + 1)), N, Vn)
        end
    end.

%% Decode an address `(base-op . disp)` indexed by IV `iv` (scale 1, `0 <= disp <= 65536`) for `l.load`/`l.store`/`l.loadx`/`l.storex`.
% local
xa_r8ml_addr(Op, Args, Iv, LdefM) ->
    case ((Op =:= "l.loadx") orelse (Op =:= "l.storex")) of
        true -> Bp = al_nth(1, Args),
        Ix = al_nth(2, Args),
        Sc = al_nth(3, Args),
        Dp = al_nth(4, Args),
        case ((xa_air_v_op_tag(Bp) =:= var) andalso
            (xa_air_v_op_tag(Ix) =:= var) andalso
            (xa_air_v_op_arg1(Ix) =:= Iv) andalso
            (Sc =:= ['imm-i', 1]) andalso
            (xa_air_v_op_tag(Dp) =:= 'imm-i') andalso
            (xa_air_v_op_arg1(Dp) >= 0) andalso
            (xa_air_v_op_arg1(Dp) =< 65536)) of
            true -> al_cons(Bp, xa_air_v_op_arg1(Dp));
            false -> nil
        end;
        false -> case ((Op =:= "l.load") orelse (Op =:= "l.store")) of
            true -> Bp_1 = al_nth(1, Args),
            Of = al_nth(2, Args),
            case ((xa_air_v_op_tag(Bp_1) =:= var) andalso
                (xa_air_v_op_tag(Of) =:= var) andalso
                (xa_air_v_op_arg1(Of) =:= Iv)) of
                true -> al_cons(Bp_1, 0);
                false -> case ((xa_air_v_op_tag(Bp_1) =:= var) andalso
                    (xa_air_v_op_tag(Of) =:= var) andalso
                    maps:is_key(xa_air_v_op_arg1(Of), LdefM)) of
                    true -> Ai = maps:get(xa_air_v_op_arg1(Of), LdefM, nil),
                    Aa = xa_air_inst_args(Ai),
                    case (not (al_str(xa_air_inst_op(Ai)) =:= "l.add")) of
                        true -> nil;
                        false -> case ((xa_air_v_op_tag(al_nth(0, Aa)) =:= var) andalso
                            (xa_air_v_op_arg1(al_nth(0, Aa)) =:= Iv) andalso
                            (xa_air_v_op_tag(al_nth(1, Aa)) =:= 'imm-i') andalso
                            (xa_air_v_op_arg1(al_nth(1, Aa)) >= 0) andalso
                            (xa_air_v_op_arg1(al_nth(1, Aa)) =< 65536)) of
                            true -> al_cons(Bp_1, xa_air_v_op_arg1(al_nth(1, Aa)));
                            false -> case ((xa_air_v_op_tag(al_nth(1, Aa)) =:= var) andalso
                                (xa_air_v_op_arg1(al_nth(1, Aa)) =:= Iv) andalso
                                (xa_air_v_op_tag(al_nth(0, Aa)) =:= 'imm-i') andalso
                                (xa_air_v_op_arg1(al_nth(0, Aa)) >= 0) andalso
                                (xa_air_v_op_arg1(al_nth(0, Aa)) =< 65536)) of
                                true -> al_cons(Bp_1, xa_air_v_op_arg1(al_nth(0, Aa)));
                                false -> nil
                            end
                        end
                    end;
                    false -> case ((xa_air_v_op_tag(Bp_1) =:= var) andalso
                        (xa_air_v_op_tag(Of) =:= 'imm-i') andalso
                        (xa_air_v_op_arg1(Of) >= 0) andalso
                        (xa_air_v_op_arg1(Of) =< 65536) andalso
                        maps:is_key(xa_air_v_op_arg1(Bp_1), LdefM)) of
                        true -> Pi = maps:get(xa_air_v_op_arg1(Bp_1), LdefM, nil),
                        Pa = xa_air_inst_args(Pi),
                        case ((al_str(xa_air_inst_op(Pi)) =:= "l.ptr.add") andalso
                            (xa_air_v_op_tag(al_nth(0, Pa)) =:= var) andalso
                            (xa_air_v_op_tag(al_nth(1, Pa)) =:= var) andalso
                            (xa_air_v_op_arg1(al_nth(1, Pa)) =:= Iv)) of
                            true -> al_cons(al_nth(0, Pa), xa_air_v_op_arg1(Of));
                            false -> nil
                        end;
                        false -> nil
                    end
                end
            end;
            false -> nil
        end
    end.

%% Match header `blk` of an 8-byte loop `(wh ((iv i64)) ... (br c wb (exit iv)))` returning `(list iv N wb-nm exit-bref step-var)` or nil.
%% Recognizes both `(l.le iv (l.sub N 8))` and `(l.le (l.add iv 8) N)`.
% local
xa_r8ml_match_qhdr(Blk, DefM) ->
    Ps = xa_air_blk_params(Blk),
    Tm = xa_air_blk_term(Blk),
    Iv = xa_air_blk_insts(Blk),
    Ni = al_len(Iv),
    case (not (al_truthy(xa_r8ml_lh_p(Blk)) andalso
        (is_list(Ps) andalso Ps =/= []) andalso
        al_null(al_cdr(Ps)) andalso
        (al_str(xa_air_v_param_type(al_car(Ps))) =:= "i64") andalso
        (not (Tm =:= nil orelse Tm =:= [])) andalso
        (al_str(xa_air_term_op(Tm)) =:= "br") andalso
        (Ni >= 1) andalso
        (Ni =< 2))) of
        true -> nil;
        false ->
            Pnm = xa_air_v_param_name(al_car(Ps)),
            Targs = xa_air_term_args(Tm),
            COp = al_nth(0, Targs),
            Tb = al_nth(1, Targs),
            Fb = al_nth(2, Targs),
            Ci = al_at(Iv, al_wrap((Ni - 1))),
            Cds = xa_air_inst_dsts(Ci),
            Cas = xa_air_inst_args(Ci),
            case (not ((xa_air_v_op_tag(COp) =:= var) andalso
                (is_list(Cds) andalso Cds =/= []) andalso
                al_null(al_cdr(Cds)) andalso
                (xa_air_v_dst_name(al_car(Cds)) =:= xa_air_v_op_arg1(COp)) andalso
                (al_str(xa_air_inst_op(Ci)) =:= "l.le") andalso
                al_null(xa_air_v_op_arg2(Tb)) andalso
                (xa_air_v_op_arg2(Fb) =:= [[var, Pnm]]))) of
                true -> nil;
                false ->
                    C0 = al_nth(0, Cas),
                    C1 = al_nth(1, Cas),
                    case ((Ni =:= 1) andalso
                        (xa_air_v_op_tag(C0) =:= var) andalso
                        (xa_air_v_op_arg1(C0) =:= Pnm) andalso
                        (xa_air_v_op_tag(C1) =:= 'imm-i') andalso
                        is_number(xa_air_v_op_arg1(C1)) andalso
                        (not is_float(xa_air_v_op_arg1(C1))) andalso
                        (xa_air_v_op_arg1(C1) >= 0) andalso
                        (xa_air_v_op_arg1(C1) =< 2147483639)) of
                        true -> [Pnm, ['imm-i', (xa_air_v_op_arg1(C1) + 8)], xa_air_v_op_arg1(Tb), Fb, nil];
                        false -> case ((Ni =:= 1) andalso
                            (xa_air_v_op_tag(C0) =:= var) andalso
                            (xa_air_v_op_arg1(C0) =:= Pnm) andalso
                            (xa_air_v_op_tag(C1) =:= var) andalso
                            maps:is_key(xa_air_v_op_arg1(C1), DefM)) of
                            true -> Si = maps:get(xa_air_v_op_arg1(C1), DefM, nil),
                            Sa = xa_air_inst_args(Si),
                            case ((al_str(xa_air_inst_op(Si)) =:= "l.sub") andalso (al_nth(1, Sa) =:= ['imm-i', 8])) of
                                true -> [Pnm, al_nth(0, Sa), xa_air_v_op_arg1(Tb), Fb, nil];
                                false -> nil
                            end;
                            false -> case (Ni =:= 2) of
                                true -> A0 = al_at(Iv, 0),
                                A0d = xa_air_inst_dsts(A0),
                                A0a = xa_air_inst_args(A0),
                                case ((al_str(xa_air_inst_op(A0)) =:= "l.add") andalso
                                    (is_list(A0d) andalso A0d =/= []) andalso
                                    al_null(al_cdr(A0d)) andalso
                                    (xa_air_v_op_tag(C0) =:= var) andalso
                                    (xa_air_v_op_arg1(C0) =:= xa_air_v_dst_name(al_car(A0d))) andalso
                                    (((xa_air_v_op_tag(al_nth(0, A0a)) =:= var) andalso
                                            (xa_air_v_op_arg1(al_nth(0, A0a)) =:= Pnm) andalso
                                            (al_nth(1, A0a) =:= ['imm-i', 8])) orelse
                                        ((xa_air_v_op_tag(al_nth(1, A0a)) =:= var) andalso
                                            (xa_air_v_op_arg1(al_nth(1, A0a)) =:= Pnm) andalso
                                            (al_nth(0, A0a) =:= ['imm-i', 8])))) of
                                    true -> [Pnm, C1, xa_air_v_op_arg1(Tb), Fb, xa_air_v_dst_name(al_car(A0d))];
                                    false -> nil
                                end;
                                false -> nil
                            end
                        end
                    end
            end
    end.

%% Match header `blk` of a 1-byte tail loop `(wh ((jv i64)) (l.lt jv N) (br c wb exit))`, returning `(list jv wb-nm exit-bref)` or nil.
% local
xa_r8ml_match_bhdr(Blk, WantN) ->
    Ps = xa_air_blk_params(Blk),
    Tm = xa_air_blk_term(Blk),
    Iv = xa_air_blk_insts(Blk),
    case (not (al_truthy(xa_r8ml_lh_p(Blk)) andalso
        (is_list(Ps) andalso Ps =/= []) andalso
        al_null(al_cdr(Ps)) andalso
        (al_str(xa_air_v_param_type(al_car(Ps))) =:= "i64") andalso
        (not (Tm =:= nil orelse Tm =:= [])) andalso
        (al_str(xa_air_term_op(Tm)) =:= "br") andalso
        (al_len(Iv) =:= 1))) of
        true -> nil;
        false ->
            Pnm = xa_air_v_param_name(al_car(Ps)),
            Targs = xa_air_term_args(Tm),
            Ci = al_at(Iv, 0),
            Cds = xa_air_inst_dsts(Ci),
            Cas = xa_air_inst_args(Ci),
            case ((xa_air_v_op_tag(al_nth(0, Targs)) =:= var) andalso
                (is_list(Cds) andalso Cds =/= []) andalso
                al_null(al_cdr(Cds)) andalso
                (xa_air_v_dst_name(al_car(Cds)) =:= xa_air_v_op_arg1(al_nth(0, Targs))) andalso
                (al_str(xa_air_inst_op(Ci)) =:= "l.lt") andalso
                (xa_air_v_op_tag(al_nth(0, Cas)) =:= var) andalso
                (xa_air_v_op_arg1(al_nth(0, Cas)) =:= Pnm) andalso
                (al_nth(1, Cas) =:= WantN) andalso
                al_null(xa_air_v_op_arg2(al_nth(1, Targs)))) of
                true -> [Pnm, xa_air_v_op_arg1(al_nth(1, Targs)), al_nth(2, Targs)];
                false -> nil
            end
    end.

%% Inspect a single copy-loop body `blk` of width `mty` (`"i64"` / `"i8"`) and stride `step`: returns `(list src dsrc dst ddst)` or nil.
% local
% -spec xa_r8ml_match_copy_body(any(), any(), any(), any(), integer()) -> any().
xa_r8ml_match_copy_body(Blk, HdrNm, Iv, Mty, Step) ->
    Tm = xa_air_blk_term(Blk),
    Insts = xa_air_blk_insts(Blk),
    case (not (al_null(xa_air_blk_params(Blk)) andalso
        (not (Tm =:= nil orelse Tm =:= [])) andalso
        (al_str(xa_air_term_op(Tm)) =:= "jump"))) of
        true -> nil;
        false ->
            Jb = al_nth(0, xa_air_term_args(Tm)),
            Ja = xa_air_v_op_arg2(Jb),
            Ldef = xa_r8ml_defs_insts(Insts, 0, al_len(Insts), #{}),
            case (not ((xa_air_v_op_arg1(Jb) =:= HdrNm) andalso
                (is_list(Ja) andalso Ja =/= []) andalso
                al_null(al_cdr(Ja)) andalso
                (xa_air_v_op_tag(al_car(Ja)) =:= var) andalso
                maps:is_key(xa_air_v_op_arg1(al_car(Ja)), Ldef))) of
                true -> nil;
                false ->
                    Si = maps:get(xa_air_v_op_arg1(al_car(Ja)), Ldef, nil),
                    Sa = xa_air_inst_args(Si),
                    StepOk = ((al_str(xa_air_inst_op(Si)) =:= "l.add") andalso
                        (((xa_air_v_op_tag(al_nth(0, Sa)) =:= var) andalso
                                (xa_air_v_op_arg1(al_nth(0, Sa)) =:= Iv) andalso
                                (al_nth(1, Sa) =:= ['imm-i', Step])) orelse
                            ((xa_air_v_op_tag(al_nth(1, Sa)) =:= var) andalso
                                (xa_air_v_op_arg1(al_nth(1, Sa)) =:= Iv) andalso
                                (al_nth(0, Sa) =:= ['imm-i', Step])))),
                    case (not al_truthy(StepOk)) of
                        true -> nil;
                        false -> xa_r8ml_scan_copy_body(Insts, 0, al_len(Insts), Iv, Mty, Ldef, nil, nil)
                    end
            end
    end.

%% Walk instructions of a copy body: allow pure `l.add`/`l.ptr.add`, one `mty` load, and one `mty` store of that load.
% local
% -spec xa_r8ml_scan_copy_body(list(), integer(), integer(), any(), any(), any(), any(), any()) -> any().
xa_r8ml_scan_copy_body(Insts, I, N, Iv, Mty, Ldef, LdInfo, StInfo) ->
    case (I >= N) of
        true ->
            case ((not (LdInfo =:= nil orelse LdInfo =:= [])) andalso
                (not (StInfo =:= nil orelse StInfo =:= []))) of
                true -> [al_nth(1, LdInfo), al_nth(2, LdInfo), al_car(StInfo), al_cdr(StInfo)];
                false -> nil
            end;
        false ->
            Ins = al_at(Insts, I),
            Op = al_str(xa_air_inst_op(Ins)),
            As = xa_air_inst_args(Ins),
            Ds = xa_air_inst_dsts(Ins),
            case (not al_null(xa_air_inst_attrs(Ins))) of
                true -> nil;
                false -> case ((Op =:= "l.add") orelse (Op =:= "l.ptr.add")) of
                    true -> xa_r8ml_scan_copy_body(Insts, al_wrap((I + 1)), N, Iv, Mty, Ldef, LdInfo, StInfo);
                    false -> case (((Op =:= "l.load") orelse (Op =:= "l.loadx")) andalso
                        (LdInfo =:= nil orelse LdInfo =:= []) andalso
                        (StInfo =:= nil orelse StInfo =:= []) andalso
                        (is_list(Ds) andalso Ds =/= []) andalso
                        al_null(al_cdr(Ds)) andalso
                        (al_str(xa_air_v_param_type(al_car(Ds))) =:= Mty)) of
                        true -> Ad = xa_r8ml_addr(Op, As, Iv, Ldef),
                        case (Ad =:= nil orelse Ad =:= []) of
                            true -> nil;
                            false ->
                                xa_r8ml_scan_copy_body(
                                    Insts,
                                    al_wrap((I + 1)),
                                    N,
                                    Iv,
                                    Mty,
                                    Ldef,
                                    [xa_air_v_dst_name(al_car(Ds)), al_car(Ad), al_cdr(Ad)],
                                    nil
                                )
                        end;
                        false -> case (((Op =:= "l.store") orelse (Op =:= "l.storex")) andalso
                            (not (LdInfo =:= nil orelse LdInfo =:= [])) andalso
                            (StInfo =:= nil orelse StInfo =:= []) andalso
                            (xa_air_v_op_tag(al_nth(0, As)) =:= 'imm-type') andalso
                            (al_str(xa_air_v_op_arg1(al_nth(0, As))) =:= Mty)) of
                            true -> Vop = case (Op =:= "l.store") of
                                true -> al_nth(3, As);
                                false -> al_nth(5, As)
                            end,
                            Ad_1 = xa_r8ml_addr(Op, As, Iv, Ldef),
                            case ((not (Ad_1 =:= nil orelse Ad_1 =:= [])) andalso
                                (xa_air_v_op_tag(Vop) =:= var) andalso
                                (xa_air_v_op_arg1(Vop) =:= al_nth(0, LdInfo))) of
                                true -> xa_r8ml_scan_copy_body(Insts, al_wrap((I + 1)), N, Iv, Mty, Ldef, LdInfo, Ad_1);
                                false -> nil
                            end;
                            false -> nil
                        end
                    end
                end
            end
    end.

%% True when operand `v` is constant zero (either `(imm-i 0)` or `l.trunc` of `(imm-i 0)` in `ldef`).
% local
xa_r8ml_zero_val_p(V, Ldef) ->
    case (V =:= ['imm-i', 0]) of
        true -> true;
        false -> case ((xa_air_v_op_tag(V) =:= var) andalso maps:is_key(xa_air_v_op_arg1(V), Ldef)) of
            true -> Ti = maps:get(xa_air_v_op_arg1(V), Ldef, nil),
            ((al_str(xa_air_inst_op(Ti)) =:= "l.trunc") andalso
                (al_nth(1, xa_air_inst_args(Ti)) =:= ['imm-i', 0]));
            false -> nil
        end
    end.

%% Inspect a single zero-fill loop body `blk` of width `mty` and stride `step`: returns `(dst-op . disp)` or nil.
% local
% -spec xa_r8ml_match_zero_body(any(), any(), any(), any(), integer(), any()) -> any().
xa_r8ml_match_zero_body(Blk, HdrNm, Iv, Mty, Step, HdrStepVar) ->
    Tm = xa_air_blk_term(Blk),
    Insts = xa_air_blk_insts(Blk),
    case (not (al_null(xa_air_blk_params(Blk)) andalso
        (not (Tm =:= nil orelse Tm =:= [])) andalso
        (al_str(xa_air_term_op(Tm)) =:= "jump"))) of
        true -> nil;
        false ->
            Jb = al_nth(0, xa_air_term_args(Tm)),
            Ja = xa_air_v_op_arg2(Jb),
            Ldef = xa_r8ml_defs_insts(Insts, 0, al_len(Insts), #{}),
            case (not ((xa_air_v_op_arg1(Jb) =:= HdrNm) andalso
                (is_list(Ja) andalso Ja =/= []) andalso
                al_null(al_cdr(Ja)) andalso
                (xa_air_v_op_tag(al_car(Ja)) =:= var))) of
                true -> nil;
                false ->
                    Jnm = xa_air_v_op_arg1(al_car(Ja)),
                    StepOk = case ((not (HdrStepVar =:= nil orelse HdrStepVar =:= [])) andalso (Jnm =:= HdrStepVar)) of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            case maps:is_key(Jnm, Ldef) of
                                true ->
                                    begin
                                        Si = maps:get(Jnm, Ldef, nil),
                                        Sa = xa_air_inst_args(Si),
                                        ((al_str(xa_air_inst_op(Si)) =:= "l.add") andalso
                                            (((xa_air_v_op_tag(al_nth(0, Sa)) =:= var) andalso
                                                    (xa_air_v_op_arg1(al_nth(0, Sa)) =:= Iv) andalso
                                                    (al_nth(1, Sa) =:= ['imm-i', Step])) orelse
                                                ((xa_air_v_op_tag(al_nth(1, Sa)) =:= var) andalso
                                                    (xa_air_v_op_arg1(al_nth(1, Sa)) =:= Iv) andalso
                                                    (al_nth(0, Sa) =:= ['imm-i', Step]))))
                                    end;
                                false -> nil
                            end
                    end,
                    case (not al_truthy(StepOk)) of
                        true -> nil;
                        false -> xa_r8ml_scan_zero_body(Insts, 0, al_len(Insts), Iv, Mty, Ldef, nil)
                    end
            end
    end.

%% Walk instructions of a zero-fill body: allow pure `l.add`/`l.ptr.add`/`l.trunc` and one `mty` zero store.
% local
% -spec xa_r8ml_scan_zero_body(list(), integer(), integer(), any(), any(), any(), any()) -> any().
xa_r8ml_scan_zero_body(Insts, I, N, Iv, Mty, Ldef, StInfo) ->
    case (I >= N) of
        true -> StInfo;
        false ->
            Ins = al_at(Insts, I),
            Op = al_str(xa_air_inst_op(Ins)),
            As = xa_air_inst_args(Ins),
            case (not al_null(xa_air_inst_attrs(Ins))) of
                true -> nil;
                false -> case ((Op =:= "l.add") orelse (Op =:= "l.ptr.add") orelse (Op =:= "l.trunc")) of
                    true -> xa_r8ml_scan_zero_body(Insts, al_wrap((I + 1)), N, Iv, Mty, Ldef, StInfo);
                    false -> case (((Op =:= "l.store") orelse (Op =:= "l.storex")) andalso
                        (StInfo =:= nil orelse StInfo =:= []) andalso
                        (xa_air_v_op_tag(al_nth(0, As)) =:= 'imm-type') andalso
                        (al_str(xa_air_v_op_arg1(al_nth(0, As))) =:= Mty)) of
                        true -> Vop = case (Op =:= "l.store") of
                            true -> al_nth(3, As);
                            false -> al_nth(5, As)
                        end,
                        Ad = xa_r8ml_addr(Op, As, Iv, Ldef),
                        case ((not (Ad =:= nil orelse Ad =:= [])) andalso
                            (al_cdr(Ad) =:= 0) andalso
                            al_truthy(xa_r8ml_zero_val_p(Vop, Ldef))) of
                            true -> xa_r8ml_scan_zero_body(Insts, al_wrap((I + 1)), N, Iv, Mty, Ldef, Ad);
                            false -> nil
                        end;
                        false -> nil
                    end
                end
            end
    end.

%% Safe predecessor-count lookup in `pc-m`, returning 0 for unreachable blocks absent from `pc-m`.
% local
xa_r8ml_pc(PcM, Bn) ->
    case maps:is_key(Bn, PcM) of
        true -> maps:get(Bn, PcM, nil);
        false -> 0
    end.

%% Redirect a single `blk-ref` to `old-nm` (with optional `want-zero-p` match) to `new-nm`.
% local
xa_r8ml_redir_bref(Opnd, OldNm, NewNm, WantZeroP) ->
    case ((is_list(Opnd) andalso Opnd =/= []) andalso
        (xa_air_v_op_tag(Opnd) =:= 'blk-ref') andalso
        (xa_air_v_op_arg1(Opnd) =:= OldNm)) of
        true ->
            case (al_truthy(WantZeroP) andalso (not (xa_air_v_op_arg2(Opnd) =:= [['imm-i', 0]]))) of
                true -> Opnd;
                false ->
                    [
                        'blk-ref',
                        NewNm,
                        case al_truthy(WantZeroP) of
                            true -> nil;
                            false -> xa_air_v_op_arg2(Opnd)
                        end
                    ]
            end;
        false -> Opnd
    end.

%% Redirect every non-backedge `blk-ref` (including inside `sw-arm`) to `old-nm` to `new-nm`.
% local
xa_r8ml_redir_op(Opnd, OldNm, NewNm, WantZeroP) ->
    case ((is_list(Opnd) andalso Opnd =/= []) andalso (xa_air_v_op_tag(Opnd) =:= 'sw-arm')) of
        true -> ['sw-arm', al_nth(1, Opnd), xa_r8ml_redir_bref(al_nth(2, Opnd), OldNm, NewNm, WantZeroP)];
        false -> xa_r8ml_redir_bref(Opnd, OldNm, NewNm, WantZeroP)
    end.

%% Apply `xa-r8ml-redir-op` across a terminator's argument list.
% local
xa_r8ml_redir_args(Xs, OldNm, NewNm, WantZeroP, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            xa_r8ml_redir_args(
                al_cdr(Xs),
                OldNm,
                NewNm,
                WantZeroP,
                al_cons(xa_r8ml_redir_op(al_car(Xs), OldNm, NewNm, WantZeroP), Acc)
            )
    end.

%% Rewrite non-backedge terminators in `blocks[i..n)` (skipping `skip-nm`) targeting `old-nm` -> `new-nm`.
% local
% -spec xa_r8ml_redir_blks(list(), integer(), integer(), any(), any(), any(), any(), any()) -> any().
xa_r8ml_redir_blks(Blocks, I, N, SkipNm, OldNm, NewNm, WantZeroP, Acc) ->
    case (I >= N) of
        true -> xa_air_list_to_vec(lists:reverse(Acc));
        false ->
            Blk = al_at(Blocks, I),
            Bn = xa_air_blk_name(Blk),
            Tm = xa_air_blk_term(Blk),
            case ((Bn =:= SkipNm) orelse (Tm =:= nil orelse Tm =:= [])) of
                true -> xa_r8ml_redir_blks(Blocks, al_wrap((I + 1)), N, SkipNm, OldNm, NewNm, WantZeroP, al_cons(Blk, Acc));
                false ->
                    Nargs = xa_r8ml_redir_args(xa_air_term_args(Tm), OldNm, NewNm, WantZeroP, nil),
                    xa_r8ml_redir_blks(
                        Blocks,
                        al_wrap((I + 1)),
                        N,
                        SkipNm,
                        OldNm,
                        NewNm,
                        WantZeroP,
                        al_cons(xa_air_mk_blk(
                            xa_air_blk_id(Blk),
                            Bn,
                            xa_air_blk_params(Blk),
                            xa_air_blk_insts(Blk),
                            xa_air_mk_term(xa_air_term_op(Tm), Nargs, xa_air_term_src(Tm), xa_air_term_attrs(Tm)),
                            xa_air_blk_attrs(Blk)
                        ), Acc)
                    )
            end
    end.

%% Stamp `"cold"` on block `idx` (when absent) so x86-64 block layout places fast paths as straight-line fallthroughs.
% local
% -spec xa_r8ml_mark_cold(list(), integer()) -> any().
xa_r8ml_mark_cold(Blocks, Idx) ->
    B = al_at(Blocks, Idx),
    At = xa_air_blk_attrs(B),
    case al_truthy(xa_air_v_has_attr_p(At, "cold")) of
        true -> Blocks;
        false ->
            vec_set(
                Blocks,
                Idx,
                xa_air_mk_blk(
                    xa_air_blk_id(B),
                    xa_air_blk_name(B),
                    xa_air_blk_params(B),
                    xa_air_blk_insts(B),
                    xa_air_blk_term(B),
                    al_cons("cold", At)
                )
            )
    end.

%% Replace `(l.le iv old-lim)` in `wh_q` (`idx`) with `(l.le iv new-lim)` defined in the cold fallback preheader `fb`,
%% preserving exact signed semantics while freeing `old-lim`'s register on the fast path so the leaf stays frame-free.
% local
% -spec xa_r8ml_rebind_qhdr(list(), integer(), any(), any()) -> any().
xa_r8ml_rebind_qhdr(Blocks, Idx, Iv, NewLim) ->
    B = al_at(Blocks, Idx),
    Insts = xa_air_blk_insts(B),
    case (not (al_len(Insts) =:= 1)) of
        true -> Blocks;
        false ->
            Ci = al_at(Insts, 0),
            I1 = xa_air_mk_inst(
                xa_air_inst_dsts(Ci),
                "l.le",
                [[var, Iv], [var, NewLim]],
                xa_air_inst_facts(Ci),
                xa_air_inst_src(Ci),
                xa_air_inst_attrs(Ci)
            ),
            vec_set(
                Blocks,
                Idx,
                xa_air_mk_blk(
                    xa_air_blk_id(B),
                    xa_air_blk_name(B),
                    xa_air_blk_params(B),
                    xa_air_list_to_vec([I1]),
                    xa_air_blk_term(B),
                    xa_air_blk_attrs(B)
                )
            )
    end.

%% Emit non-overlapping tail-first copy instructions for exact constant `16 <= C <= 64` (tail remainder first, then 16B
%% chunks down to offset 0, hiding store-buffer drain latency on freshly written buffer heads).
% local
% -spec xa_r8ml_const_copy_tail(any(), integer(), any(), integer(), integer(), integer(), any(), integer(), any()) -> any().
xa_r8ml_const_copy_tail(Src, Dsrc, Dst, Ddst, Off, Rem, Pfx, K, Acc) ->
    case (Rem =< 0) of
        true -> Acc;
        false ->
            W = case (Rem >= 8) of
                true -> 8;
                false -> case (Rem >= 4) of
                    true -> 4;
                    false -> case (Rem >= 2) of
                        true -> 2;
                        false -> 1
                    end
                end
            end,
            Mty = case (W =:= 8) of
                true -> "i64";
                false -> case (W =:= 4) of
                    true -> "i32";
                    false -> case (W =:= 2) of
                        true -> "i16";
                        false -> "i8"
                    end
                end
            end,
            Vn = (Pfx ++ ("t" ++ al_str(K))),
            Ld = xa_air_mk_inst(
                [[Vn, Mty]],
                "l.load",
                [['imm-type', Mty], Src, ['imm-i', al_wrap((Dsrc + Off))]],
                nil,
                nil,
                nil
            ),
            St = xa_air_mk_inst(
                nil,
                "l.store",
                [['imm-type', Mty], Dst, ['imm-i', al_wrap((Ddst + Off))], [var, Vn]],
                nil,
                nil,
                nil
            ),
            xa_r8ml_const_copy_tail(
                Src,
                Dsrc,
                Dst,
                Ddst,
                al_wrap((Off + W)),
                al_wrap((Rem - W)),
                Pfx,
                al_wrap((K + 1)),
                [St | al_cons(Ld, Acc)]
            )
    end.

%% Emit 16-byte SIMD copy chunks in descending order `off = hi16, hi16 - 16, ..., 0`.
% local
% -spec xa_r8ml_const_copy_v16(any(), integer(), any(), integer(), integer(), any(), integer(), any()) -> any().
xa_r8ml_const_copy_v16(Src, Dsrc, Dst, Ddst, Off, Pfx, K, Acc) ->
    case (Off < 0) of
        true -> lists:reverse(Acc);
        false ->
            Vt = [vec, "i8", 16],
            It = ['imm-type', Vt],
            Vn = (Pfx ++ ("v" ++ al_str(K))),
            Ld = xa_air_mk_inst([[Vn, Vt]], "v.load", [It, Src, ['imm-i', al_wrap((Dsrc + Off))]], nil, nil, nil),
            St = xa_air_mk_inst(
                nil,
                "v.store",
                [It, Dst, ['imm-i', al_wrap((Ddst + Off))], [var, Vn]],
                nil,
                nil,
                nil
            ),
            xa_r8ml_const_copy_v16(
                Src,
                Dsrc,
                Dst,
                Ddst,
                al_wrap((Off - 16)),
                Pfx,
                al_wrap((K + 1)),
                [St | al_cons(Ld, Acc)]
            )
    end.

%% Build blocks for a disjoint-guarded 16-byte SIMD copy: exact non-overlapping tail-first chunks for constant
%% `16 <= N <= 64`, else general tail-first 16B SIMD + overlapping head/tail for runtime `N >= 16`.
% local
xa_r8ml_build_copy_blks(Tag, NOp, Src, Dsrc, Dst, Ddst, WhQNm, ExitBref, Valtbl) ->
    P = ("mlc" ++ al_str(Tag) ++ "_"),
    ConstN = case ((xa_air_v_op_tag(NOp) =:= 'imm-i') andalso
        is_number(xa_air_v_op_arg1(NOp)) andalso
        (not is_float(xa_air_v_op_arg1(NOp))) andalso
        (xa_air_v_op_arg1(NOp) >= 16) andalso
        (xa_air_v_op_arg1(NOp) =< 64)) of
        true -> xa_air_v_op_arg1(NOp);
        false -> nil
    end,
    Vt = [vec, "i8", 16],
    It = ['imm-type', Vt],
    BnChk = (P ++ "chk"),
    BnAl = (P ++ "al"),
    BnVi = (P ++ "vi"),
    BnV16 = (P ++ "v16"),
    BnTl = (P ++ "tl"),
    BnFb = (P ++ "fb"),
    VN16 = (P ++ "n16"),
    VCn = (P ++ "cn"),
    VSp = (P ++ "sp"),
    VDp = (P ++ "dp"),
    VSi = (P ++ "si"),
    VDi = (P ++ "di"),
    VDf = (P ++ "df"),
    VKd = (P ++ "kd"),
    VSh = (P ++ "sh"),
    VNm1 = (P ++ "nm1"),
    VSn = (P ++ "sn"),
    VDj = (P ++ "dj"),
    VV0 = (P ++ "v0"),
    VC32 = (P ++ "c32"),
    VLm = (P ++ "lm"),
    VVi = (P ++ "vi"),
    VVl = (P ++ "vl"),
    VVi1 = (P ++ "vi1"),
    VCv = (P ++ "cv"),
    VVt = (P ++ "vt"),
    Fb = ['blk-ref', BnFb, nil],
    SpOp = case (Dsrc =:= 0) of
        true -> Src;
        false -> [var, VSp]
    end,
    DpOp = case (Ddst =:= 0) of
        true -> Dst;
        false -> [var, VDp]
    end,
    Dk = al_wrap((al_wrap((Ddst - Dsrc)) - 1)),
    BFb = xa_air_mk_blk(
        0,
        BnFb,
        nil,
        xa_air_list_to_vec([xa_air_mk_inst([[VLm, "i64"]], "l.sub", [NOp, ['imm-i', 8]], nil, nil, nil)]),
        xa_air_mk_term("jump", [['blk-ref', WhQNm, [['imm-i', 0]]]], nil, nil),
        ["cold"]
    ),
    case (not (ConstN =:= nil orelse ConstN =:= [])) of
        true ->
            Rem = (ConstN band 15),
            C16 = al_wrap((ConstN - Rem)),
            BAl = xa_air_mk_blk(
                0,
                BnAl,
                nil,
                xa_air_list_to_vec(
                    [
                        xa_air_mk_inst([[VDi, "i64"]], "l.ptr.to.i64", [Dst], nil, nil, nil),
                        xa_air_mk_inst([[VSi, "i64"]], "l.ptr.to.i64", [Src], nil, nil, nil),
                        xa_air_mk_inst([[VDf, "i64"]], "l.sub", [[var, VDi], [var, VSi]], nil, nil, nil),
                        xa_air_mk_inst(
                            [[VSh, "i64"]],
                            "l.add",
                            [[var, VDf], ['imm-i', al_wrap((ConstN + Dk))]],
                            nil,
                            nil,
                            nil
                        ),
                        xa_air_mk_inst(
                            [[VDj, "b1"]],
                            "l.ule",
                            [[var, VSh], ['imm-i', al_wrap((2 * al_wrap((ConstN - 1))))]],
                            nil,
                            nil,
                            nil
                        )
                    ]
                ),
                xa_air_mk_term("br", [[var, VDj], Fb, ['blk-ref', BnVi, nil]], nil, nil),
                nil
            ),
            Tis = xa_r8ml_const_copy_tail(Src, Dsrc, Dst, Ddst, C16, Rem, P, 0, nil),
            Vis = xa_r8ml_const_copy_v16(Src, Dsrc, Dst, Ddst, al_wrap((C16 - 16)), P, 0, Tis),
            BVi = xa_air_mk_blk(
                0,
                BnVi,
                nil,
                xa_air_list_to_vec(Vis),
                xa_air_mk_term("jump", [ExitBref], nil, nil),
                nil
            ),
            [BnAl, VLm, [BAl, BVi, BFb]];
        false ->
            BChk = xa_air_mk_blk(
                0,
                BnChk,
                nil,
                xa_air_list_to_vec([xa_air_mk_inst([[VCn, "b1"]], "l.lt", [NOp, ['imm-i', 16]], nil, nil, nil)]),
                xa_air_mk_term("br", [[var, VCn], Fb, ['blk-ref', (P ++ "hi"), nil]], nil, nil),
                nil
            ),
            BHi = xa_air_mk_blk(
                0,
                (P ++ "hi"),
                nil,
                xa_air_list_to_vec([xa_air_mk_inst([[(P ++ "ch"), "b1"]], "l.gt", [NOp, ['imm-i', 2147483647]], nil, nil, nil)]),
                xa_air_mk_term("br", [[var, (P ++ "ch")], Fb, ['blk-ref', BnAl, nil]], nil, nil),
                nil
            ),
            BAl_1 = xa_air_mk_blk(
                0,
                BnAl,
                nil,
                xa_air_list_to_vec(
                    [
                        xa_air_mk_inst([[VDi, "i64"]], "l.ptr.to.i64", [Dst], nil, nil, nil),
                        xa_air_mk_inst([[VSi, "i64"]], "l.ptr.to.i64", [Src], nil, nil, nil),
                        xa_air_mk_inst([[VDf, "i64"]], "l.sub", [[var, VDi], [var, VSi]], nil, nil, nil),
                        xa_air_mk_inst([[VKd, "i64"]], "l.add", [NOp, ['imm-i', Dk]], nil, nil, nil),
                        xa_air_mk_inst([[VSh, "i64"]], "l.add", [[var, VDf], [var, VKd]], nil, nil, nil),
                        xa_air_mk_inst([[VNm1, "i64"]], "l.sub", [NOp, ['imm-i', 1]], nil, nil, nil),
                        xa_air_mk_inst([[VSn, "i64"]], "l.shl", [[var, VNm1], ['imm-i', 1]], nil, nil, nil),
                        xa_air_mk_inst([[VDj, "b1"]], "l.ule", [[var, VSh], [var, VSn]], nil, nil, nil)
                    ]
                ),
                xa_air_mk_term("br", [[var, VDj], Fb, ['blk-ref', BnVi, nil]], nil, nil),
                nil
            ),
            ViIs0 = [
                xa_air_mk_inst([[VN16, "i64"]], "l.sub", [NOp, ['imm-i', 16]], nil, nil, nil),
                xa_air_mk_inst([[VVt, Vt]], "v.load", [It, SpOp, [var, VN16]], nil, nil, nil),
                xa_air_mk_inst(nil, "v.store", [It, DpOp, [var, VN16], [var, VVt]], nil, nil, nil),
                xa_air_mk_inst([[VC32, "b1"]], "l.gt", [[var, VN16], ['imm-i', 16]], nil, nil, nil)
            ],
            ViIs1 = case (Ddst =:= 0) of
                true -> ViIs0;
                false -> al_cons(xa_air_mk_inst([[VDp, "ptr"]], "l.ptr.add", [Dst, ['imm-i', Ddst]], nil, nil, nil), ViIs0)
            end,
            ViIs2 = case (Dsrc =:= 0) of
                true -> ViIs1;
                false -> al_cons(xa_air_mk_inst([[VSp, "ptr"]], "l.ptr.add", [Src, ['imm-i', Dsrc]], nil, nil, nil), ViIs1)
            end,
            BnV2 = (P ++ "v2"),
            VV2 = (P ++ "v2"),
            VC48 = (P ++ "c48"),
            BVi_1 = xa_air_mk_blk(
                0,
                BnVi,
                nil,
                xa_air_list_to_vec(ViIs2),
                xa_air_mk_term("br", [[var, VC32], ['blk-ref', BnV2, nil], ['blk-ref', BnTl, nil]], nil, nil),
                nil
            ),
            BV2 = xa_air_mk_blk(
                0,
                BnV2,
                nil,
                xa_air_list_to_vec(
                    [
                        xa_air_mk_inst([[VV2, Vt]], "v.load", [It, SpOp, ['imm-i', 16]], nil, nil, nil),
                        xa_air_mk_inst(nil, "v.store", [It, DpOp, ['imm-i', 16], [var, VV2]], nil, nil, nil),
                        xa_air_mk_inst([[VC48, "b1"]], "l.gt", [[var, VN16], ['imm-i', 32]], nil, nil, nil)
                    ]
                ),
                xa_air_mk_term(
                    "br",
                    [[var, VC48], ['blk-ref', BnV16, [['imm-i', 32]]], ['blk-ref', BnTl, nil]],
                    nil,
                    nil
                ),
                nil
            ),
            BV16 = xa_air_mk_blk(
                0,
                BnV16,
                [[VVi, "i64"]],
                xa_air_list_to_vec(
                    [
                        xa_air_mk_inst([[VVl, Vt]], "v.load", [It, SpOp, [var, VVi]], nil, nil, nil),
                        xa_air_mk_inst(nil, "v.store", [It, DpOp, [var, VVi], [var, VVl]], nil, nil, nil),
                        xa_air_mk_inst([[VVi1, "i64"]], "l.add", [[var, VVi], ['imm-i', 16]], nil, nil, nil),
                        xa_air_mk_inst([[VCv, "b1"]], "l.lt", [[var, VVi1], [var, VN16]], nil, nil, nil)
                    ]
                ),
                xa_air_mk_term(
                    "br",
                    [[var, VCv], ['blk-ref', BnV16, [[var, VVi1]]], ['blk-ref', BnTl, nil]],
                    nil,
                    nil
                ),
                ["loop-header", "cold"]
            ),
            BTl = xa_air_mk_blk(
                0,
                BnTl,
                nil,
                xa_air_list_to_vec(
                    [
                        xa_air_mk_inst([[VV0, Vt]], "v.load", [It, SpOp, ['imm-i', 0]], nil, nil, nil),
                        xa_air_mk_inst(nil, "v.store", [It, DpOp, ['imm-i', 0], [var, VV0]], nil, nil, nil)
                    ]
                ),
                xa_air_mk_term("jump", [ExitBref], nil, nil),
                nil
            ),
            [BnChk, VLm, [BChk, BHi, BAl_1, BVi_1, BV2, BV16, BTl, BFb]]
    end.

%% Emit exact non-overlapping zero stores for constant range `[off, off + rem)` (`1 <= rem <= 64`).
% local
% -spec xa_r8ml_const_zero_insts(any(), integer(), integer(), any(), integer(), any()) -> any().
xa_r8ml_const_zero_insts(Dst, Off, Rem, Pfx, K, Acc) ->
    case (Rem =< 0) of
        true -> lists:reverse(Acc);
        false ->
            W = case (Rem >= 8) of
                true -> 8;
                false -> case (Rem >= 4) of
                    true -> 4;
                    false -> case (Rem >= 2) of
                        true -> 2;
                        false -> 1
                    end
                end
            end,
            Mty = case (W =:= 8) of
                true -> "i64";
                false -> case (W =:= 4) of
                    true -> "i32";
                    false -> case (W =:= 2) of
                        true -> "i16";
                        false -> "i8"
                    end
                end
            end,
            Vn = (Pfx ++ ("z" ++ al_str(K))),
            Acc1 = case (W =:= 8) of
                true ->
                    al_cons(xa_air_mk_inst(
    nil,
    "l.store",
    [['imm-type', "i64"], Dst, ['imm-i', Off], ['imm-i', 0]],
    nil,
    nil,
    nil
), Acc);
                false -> [xa_air_mk_inst(nil, "l.store", [['imm-type', Mty], Dst, ['imm-i', Off], [var, Vn]], nil, nil, nil) | al_cons(xa_air_mk_inst([[Vn, Mty]], "l.trunc", [['imm-type', Mty], ['imm-i', 0]], nil, nil, nil), Acc)]
            end,
            xa_r8ml_const_zero_insts(Dst, al_wrap((Off + W)), al_wrap((Rem - W)), Pfx, al_wrap((K + 1)), Acc1)
    end.

%% Return the unique constant `imm-i` entry argument passed into `hq-nm` across all non-backedge preds, or nil.
% local
% -spec xa_r8ml_const_entry_arg(list(), integer(), integer(), any(), any(), any()) -> any().
xa_r8ml_const_entry_arg(Blocks, I, N, SkipNm, HqNm, Found) ->
    case (I >= N) of
        true ->
            case (Found =:= none) of
                true -> nil;
                false -> Found
            end;
        false ->
            Blk = al_at(Blocks, I),
            Tm = xa_air_blk_term(Blk),
            case ((xa_air_blk_name(Blk) =:= SkipNm) orelse (Tm =:= nil orelse Tm =:= [])) of
                true -> xa_r8ml_const_entry_arg(Blocks, al_wrap((I + 1)), N, SkipNm, HqNm, Found);
                false ->
                    Nf = xa_r8ml_const_entry_in_args(xa_air_term_args(Tm), HqNm, Found),
                    case (Nf =:= nil orelse Nf =:= []) of
                        true -> nil;
                        false -> xa_r8ml_const_entry_arg(Blocks, al_wrap((I + 1)), N, SkipNm, HqNm, Nf)
                    end
            end
    end.

%% Scan terminator args `xs` (including `sw-arm` targets) for `(blk-ref hq-nm ((imm-i C)))` consistency.
% local
xa_r8ml_const_entry_in_args(Xs, HqNm, Found) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Found;
        false ->
            A = al_car(Xs),
            Tg = case (is_list(A) andalso A =/= []) of
                true -> xa_air_v_op_tag(A);
                false -> nil
            end,
            case ((Tg =:= 'blk-ref') andalso (xa_air_v_op_arg1(A) =:= HqNm)) of
                true -> Ea = xa_air_v_op_arg2(A),
                case ((is_list(Ea) andalso Ea =/= []) andalso
                    al_null(al_cdr(Ea)) andalso
                    (xa_air_v_op_tag(al_car(Ea)) =:= 'imm-i') andalso
                    is_number(xa_air_v_op_arg1(al_car(Ea))) andalso
                    (not is_float(xa_air_v_op_arg1(al_car(Ea))))) of
                    true ->
                        V = xa_air_v_op_arg1(al_car(Ea)),
                        case ((Found =:= none) orelse (Found == V)) of
                            true -> xa_r8ml_const_entry_in_args(al_cdr(Xs), HqNm, V);
                            false -> nil
                        end;
                    false -> nil
                end;
                false -> case (Tg =:= 'sw-arm') of
                    true -> xa_r8ml_const_entry_in_args(al_cons(al_nth(2, A), al_cdr(Xs)), HqNm, Found);
                    false -> xa_r8ml_const_entry_in_args(al_cdr(Xs), HqNm, Found)
                end
            end
    end.

%% Build blocks for overlapping 8B/4B/2B/1B + 16B SIMD zero-fill; returns `(cons entry-nm new-blks)`.
%% For constant `16 <= N <= 2^31-1`, tests `(zk - (N - 16)) u<= 8` first in one branch for the hot `8..16`B tail.
% local
xa_r8ml_build_zero_blks(Tag, NOp, Dst, WhZqNm, ExitBref) ->
    P = ("mlz" ++ al_str(Tag) ++ "_"),
    Vt = [vec, "i8", 16],
    It = ['imm-type', Vt],
    ConstN = case ((xa_air_v_op_tag(NOp) =:= 'imm-i') andalso
        is_number(xa_air_v_op_arg1(NOp)) andalso
        (not is_float(xa_air_v_op_arg1(NOp))) andalso
        (xa_air_v_op_arg1(NOp) >= 16) andalso
        (xa_air_v_op_arg1(NOp) =< 2147483647)) of
        true -> xa_air_v_op_arg1(NOp);
        false -> nil
    end,
    BnFast = (P ++ "f8"),
    BnChk = (P ++ "chk"),
    BnRem = (P ++ "rem"),
    BnGe8 = (P ++ "ge8"),
    Bn816 = (P ++ "816"),
    BnBig = (P ++ "big"),
    BnVi = (P ++ "vi"),
    BnV16 = (P ++ "v16"),
    BnVtl = (P ++ "vtl"),
    BnLt8 = (P ++ "lt8"),
    Bn17 = (P ++ "17"),
    Bn47 = (P ++ "47"),
    Bn13 = (P ++ "13"),
    Bn23 = (P ++ "23"),
    Bn1 = (P ++ "1"),
    VZk = (P ++ "zk"),
    VCd = (P ++ "cd"),
    VRm = (P ++ "rm"),
    VG8 = (P ++ "g8"),
    VL16 = (P ++ "l16"),
    VFsub = (P ++ "fs"),
    VFok = (P ++ "fo"),
    VN8 = (P ++ "n8"),
    VOk = (P ++ "ok"),
    VVz = (P ++ "vz"),
    VN16 = (P ++ "n16"),
    VZi = (P ++ "zi"),
    VZi1 = (P ++ "zi1"),
    VCz = (P ++ "cz"),
    VNg = (P ++ "ng"),
    VG4 = (P ++ "g4"),
    VZ32 = (P ++ "z32"),
    VN4 = (P ++ "n4"),
    VG2 = (P ++ "g2"),
    VZ16 = (P ++ "z16"),
    VN2 = (P ++ "n2"),
    VZ8 = (P ++ "z8"),
    Fb = ['blk-ref', WhZqNm, [[var, VZk]]],
    Jex = xa_air_mk_term("jump", [ExitBref], nil, nil),
    BFast = case (ConstN =:= nil orelse ConstN =:= []) of
        true -> nil;
        false ->
            xa_air_mk_blk(
                0,
                BnFast,
                [[VZk, "i64"]],
                xa_air_list_to_vec(
                    [
                        xa_air_mk_inst(
                            [[VFsub, "i64"]],
                            "l.sub",
                            [[var, VZk], ['imm-i', al_wrap((ConstN - 16))]],
                            nil,
                            nil,
                            nil
                        ),
                        xa_air_mk_inst([[VFok, "b1"]], "l.ule", [[var, VFsub], ['imm-i', 8]], nil, nil, nil)
                    ]
                ),
                xa_air_mk_term("br", [[var, VFok], ['blk-ref', Bn816, nil], ['blk-ref', BnChk, nil]], nil, nil),
                nil
            )
    end,
    BChk = xa_air_mk_blk(
        0,
        BnChk,
        case (ConstN =:= nil orelse ConstN =:= []) of
            true -> [[VZk, "i64"]];
            false -> nil
        end,
        xa_air_list_to_vec([xa_air_mk_inst([[VCd, "b1"]], "l.ge", [[var, VZk], NOp], nil, nil, nil)]),
        xa_air_mk_term("br", [[var, VCd], ExitBref, ['blk-ref', BnRem, nil]], nil, nil),
        case (ConstN =:= nil orelse ConstN =:= []) of
            true -> nil;
            false -> ["cold"]
        end
    ),
    BRem = xa_air_mk_blk(
        0,
        BnRem,
        nil,
        xa_air_list_to_vec(
            [
                xa_air_mk_inst([[VRm, "i64"]], "l.sub", [NOp, [var, VZk]], nil, nil, nil),
                xa_air_mk_inst([[VG8, "b1"]], "l.ge", [[var, VRm], ['imm-i', 8]], nil, nil, nil)
            ]
        ),
        xa_air_mk_term("br", [[var, VG8], ['blk-ref', BnGe8, nil], ['blk-ref', BnLt8, nil]], nil, nil),
        case (ConstN =:= nil orelse ConstN =:= []) of
            true -> nil;
            false -> ["cold"]
        end
    ),
    BGe8 = xa_air_mk_blk(
        0,
        BnGe8,
        nil,
        xa_air_list_to_vec([xa_air_mk_inst([[VL16, "b1"]], "l.ule", [[var, VRm], ['imm-i', 16]], nil, nil, nil)]),
        xa_air_mk_term("br", [[var, VL16], ['blk-ref', Bn816, nil], ['blk-ref', BnBig, nil]], nil, nil),
        case (ConstN =:= nil orelse ConstN =:= []) of
            true -> nil;
            false -> ["cold"]
        end
    ),
    B816 = xa_air_mk_blk(
        0,
        Bn816,
        nil,
        xa_air_list_to_vec(
            [
                xa_air_mk_inst(nil, "l.store", [['imm-type', "i64"], Dst, [var, VZk], ['imm-i', 0]], nil, nil, nil),
                xa_air_mk_inst([[VN8, "i64"]], "l.sub", [NOp, ['imm-i', 8]], nil, nil, nil),
                xa_air_mk_inst(nil, "l.store", [['imm-type', "i64"], Dst, [var, VN8], ['imm-i', 0]], nil, nil, nil)
            ]
        ),
        Jex,
        nil
    ),
    BBig = xa_air_mk_blk(
        0,
        BnBig,
        nil,
        xa_air_list_to_vec([xa_air_mk_inst([[VOk, "b1"]], "l.ule", [[var, VRm], ['imm-i', 2147483631]], nil, nil, nil)]),
        xa_air_mk_term("br", [[var, VOk], ['blk-ref', BnVi, nil], Fb], nil, nil),
        ["cold"]
    ),
    BVi = xa_air_mk_blk(
        0,
        BnVi,
        nil,
        xa_air_list_to_vec(
            [
                xa_air_mk_inst([[VVz, Vt]], "v.broadcast", [It, ['imm-i', 0]], nil, nil, nil),
                xa_air_mk_inst([[VN16, "i64"]], "l.sub", [NOp, ['imm-i', 16]], nil, nil, nil)
            ]
        ),
        xa_air_mk_term("jump", [['blk-ref', BnV16, [[var, VZk]]]], nil, nil),
        ["cold"]
    ),
    BV16 = xa_air_mk_blk(
        0,
        BnV16,
        [[VZi, "i64"]],
        xa_air_list_to_vec(
            [
                xa_air_mk_inst(nil, "v.store", [It, Dst, [var, VZi], [var, VVz]], nil, nil, nil),
                xa_air_mk_inst([[VZi1, "i64"]], "l.add", [[var, VZi], ['imm-i', 16]], nil, nil, nil),
                xa_air_mk_inst([[VCz, "b1"]], "l.le", [[var, VZi1], [var, VN16]], nil, nil, nil)
            ]
        ),
        xa_air_mk_term(
            "br",
            [[var, VCz], ['blk-ref', BnV16, [[var, VZi1]]], ['blk-ref', BnVtl, nil]],
            nil,
            nil
        ),
        ["loop-header", "cold"]
    ),
    BVtl = xa_air_mk_blk(
        0,
        BnVtl,
        nil,
        xa_air_list_to_vec([xa_air_mk_inst(nil, "v.store", [It, Dst, [var, VN16], [var, VVz]], nil, nil, nil)]),
        Jex,
        ["cold"]
    ),
    BLt8 = xa_air_mk_blk(
        0,
        BnLt8,
        nil,
        xa_air_list_to_vec([xa_air_mk_inst([[VNg, "b1"]], "l.le", [[var, VRm], ['imm-i', 0]], nil, nil, nil)]),
        xa_air_mk_term("br", [[var, VNg], Fb, ['blk-ref', Bn17, nil]], nil, nil),
        ["cold"]
    ),
    B17 = xa_air_mk_blk(
        0,
        Bn17,
        nil,
        xa_air_list_to_vec([xa_air_mk_inst([[VG4, "b1"]], "l.ge", [[var, VRm], ['imm-i', 4]], nil, nil, nil)]),
        xa_air_mk_term("br", [[var, VG4], ['blk-ref', Bn47, nil], ['blk-ref', Bn13, nil]], nil, nil),
        ["cold"]
    ),
    B47 = xa_air_mk_blk(
        0,
        Bn47,
        nil,
        xa_air_list_to_vec(
            [
                xa_air_mk_inst([[VZ32, "i32"]], "l.trunc", [['imm-type', "i32"], ['imm-i', 0]], nil, nil, nil),
                xa_air_mk_inst(nil, "l.store", [['imm-type', "i32"], Dst, [var, VZk], [var, VZ32]], nil, nil, nil),
                xa_air_mk_inst([[VN4, "i64"]], "l.sub", [NOp, ['imm-i', 4]], nil, nil, nil),
                xa_air_mk_inst(nil, "l.store", [['imm-type', "i32"], Dst, [var, VN4], [var, VZ32]], nil, nil, nil)
            ]
        ),
        Jex,
        ["cold"]
    ),
    B13 = xa_air_mk_blk(
        0,
        Bn13,
        nil,
        xa_air_list_to_vec([xa_air_mk_inst([[VG2, "b1"]], "l.ge", [[var, VRm], ['imm-i', 2]], nil, nil, nil)]),
        xa_air_mk_term("br", [[var, VG2], ['blk-ref', Bn23, nil], ['blk-ref', Bn1, nil]], nil, nil),
        ["cold"]
    ),
    B23 = xa_air_mk_blk(
        0,
        Bn23,
        nil,
        xa_air_list_to_vec(
            [
                xa_air_mk_inst([[VZ16, "i16"]], "l.trunc", [['imm-type', "i16"], ['imm-i', 0]], nil, nil, nil),
                xa_air_mk_inst(nil, "l.store", [['imm-type', "i16"], Dst, [var, VZk], [var, VZ16]], nil, nil, nil),
                xa_air_mk_inst([[VN2, "i64"]], "l.sub", [NOp, ['imm-i', 2]], nil, nil, nil),
                xa_air_mk_inst(nil, "l.store", [['imm-type', "i16"], Dst, [var, VN2], [var, VZ16]], nil, nil, nil)
            ]
        ),
        Jex,
        ["cold"]
    ),
    B1 = xa_air_mk_blk(
        0,
        Bn1,
        nil,
        xa_air_list_to_vec(
            [
                xa_air_mk_inst([[VZ8, "i8"]], "l.trunc", [['imm-type', "i8"], ['imm-i', 0]], nil, nil, nil),
                xa_air_mk_inst(nil, "l.store", [['imm-type', "i8"], Dst, [var, VZk], [var, VZ8]], nil, nil, nil)
            ]
        ),
        Jex,
        ["cold"]
    ),
    TailBlks = [BChk, BRem, BGe8, B816, BBig, BVi, BV16, BVtl, BLt8, B17, B47, B13, B23, B1],
    case (ConstN =:= nil orelse ConstN =:= []) of
        true -> al_cons(BnChk, TailBlks);
        false -> [BnFast | al_cons(BFast, TailBlks)]
    end.

%% Scan loop headers `i..nb-1` for matching 8B+1B copy or zero-fill loop pairs and apply one rewrite at a time.
% local
% -spec xa_r8ml_scan_round(any(), integer(), integer(), any(), any()) -> any().
xa_r8ml_scan_round(Fn, I, Tag, DefM, PcM) ->
    Blocks = xa_air_fn_blocks(Fn),
    Nb = al_len(Blocks),
    Bidx = xa_air_fn_blkidx(Fn),
    case (I >= Nb) of
        true -> nil;
        false ->
            Hq = al_at(Blocks, I),
            HqNm = xa_air_blk_name(Hq),
            Qh = case (al_truthy(xa_r8ml_lh_p(Hq)) andalso
                (not al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(Hq), "ml-done")))) of
                true -> xa_r8ml_match_qhdr(Hq, DefM);
                false -> nil
            end,
            case (Qh =:= nil orelse Qh =:= []) of
                true -> xa_r8ml_scan_round(Fn, al_wrap((I + 1)), Tag, DefM, PcM);
                false ->
                    Iv = al_nth(0, Qh),
                    NOp = al_nth(1, Qh),
                    WbqNm = al_nth(2, Qh),
                    HbRef = al_nth(3, Qh),
                    StepV = al_nth(4, Qh),
                    HbNm = xa_air_v_op_arg1(HbRef),
                    WbqI = maps:get(WbqNm, Bidx, nil),
                    HbI = maps:get(HbNm, Bidx, nil),
                    Bh = case ((not (WbqI =:= nil orelse WbqI =:= [])) andalso
                        (not (HbI =:= nil orelse HbI =:= [])) andalso
                        (xa_r8ml_pc(PcM, WbqNm) =:= 1) andalso
                        (xa_r8ml_pc(PcM, HbNm) =:= 2)) of
                        true -> xa_r8ml_match_bhdr(al_at(Blocks, HbI), NOp);
                        false -> nil
                    end,
                    WbbNm = case (Bh =:= nil orelse Bh =:= []) of
                        true -> nil;
                        false -> al_nth(1, Bh)
                    end,
                    WbbI = case (WbbNm =:= nil orelse WbbNm =:= []) of
                        true -> nil;
                        false -> maps:get(WbbNm, Bidx, nil)
                    end,
                    OkSh = ((not (WbbI =:= nil orelse WbbI =:= [])) andalso (xa_r8ml_pc(PcM, WbbNm) =:= 1)),
                    case (not al_truthy(OkSh)) of
                        true -> xa_r8ml_scan_round(Fn, al_wrap((I + 1)), Tag, DefM, PcM);
                        false ->
                            Jv = al_nth(0, Bh),
                            ExRef = al_nth(2, Bh),
                            Skip = al_put(al_put(al_put(al_put(#{}, HqNm, true), WbqNm, true), HbNm, true), WbbNm, true),
                            ExUsesIv = xa_r8ml_ops_use_p(xa_air_v_op_arg2(ExRef), Iv),
                            ExUsesJv = xa_r8ml_ops_use_p(xa_air_v_op_arg2(ExRef), Jv),
                            Valtbl = xa_air_fn_valtbl(Fn),
                            DeadIvs = case (not al_truthy(ExUsesIv)) of
                                true ->
                                    case (not al_truthy(xa_r8ml_used_outside_p(Blocks, 0, Nb, Skip, Iv))) of
                                        true ->
                                            case (not al_truthy(xa_r8ml_used_outside_p(Blocks, 0, Nb, Skip, Jv))) of
                                                true ->
                                                    case al_truthy(xa_r8ml_blk_defs_dead_p(
                                                        xa_air_blk_insts(al_at(Blocks, I)),
                                                        0,
                                                        al_len(xa_air_blk_insts(al_at(Blocks, I))),
                                                        Blocks,
                                                        Nb,
                                                        Skip
                                                    )) of
                                                        true ->
                                                            xa_r8ml_blk_defs_dead_p(
                                                                xa_air_blk_insts(al_at(Blocks, HbI)),
                                                                0,
                                                                al_len(xa_air_blk_insts(al_at(Blocks, HbI))),
                                                                Blocks,
                                                                Nb,
                                                                Skip
                                                            );
                                                        false -> nil
                                                    end;
                                                false -> nil
                                            end;
                                        false -> nil
                                    end;
                                false -> nil
                            end,
                            CpExRef = case al_truthy(ExUsesJv) of
                                true -> xa_r8ml_subst_ex_ref(ExRef, Jv, NOp);
                                false -> ExRef
                            end,
                            CpQ = case (al_truthy(DeadIvs) andalso (xa_r8ml_pc(PcM, HqNm) =:= 2)) of
                                true -> xa_r8ml_match_copy_body(al_at(Blocks, WbqI), HqNm, Iv, "i64", 8);
                                false -> nil
                            end,
                            CpB = case (CpQ =:= nil orelse CpQ =:= []) of
                                true -> nil;
                                false -> xa_r8ml_match_copy_body(al_at(Blocks, WbbI), HbNm, Jv, "i8", 1)
                            end,
                            CpOk = case (not (CpB =:= nil orelse CpB =:= [])) of
                                true ->
                                    case (CpQ =:= CpB) of
                                        true ->
                                            case (al_str(xa_air_v_op_type(al_nth(0, CpQ), Valtbl)) =:= "ptr") of
                                                true ->
                                                    case (al_str(xa_air_v_op_type(al_nth(2, CpQ), Valtbl)) =:= "ptr") of
                                                        true ->
                                                            xa_r8ml_has_zero_entry_p(Blocks, 0, Nb, WbqNm, HqNm);
                                                        false -> nil
                                                    end;
                                                false -> nil
                                            end;
                                        false -> nil
                                    end;
                                false -> nil
                            end,
                            ZrQ = case (al_truthy(DeadIvs) andalso (not al_truthy(ExUsesJv)) andalso (not al_truthy(CpOk))) of
                                true -> xa_r8ml_match_zero_body(al_at(Blocks, WbqI), HqNm, Iv, "i64", 8, StepV);
                                false -> nil
                            end,
                            ZrB = case (ZrQ =:= nil orelse ZrQ =:= []) of
                                true -> nil;
                                false -> xa_r8ml_match_zero_body(al_at(Blocks, WbbI), HbNm, Jv, "i8", 1, nil)
                            end,
                            ZrOk = ((not (ZrB =:= nil orelse ZrB =:= [])) andalso
                                (ZrQ =:= ZrB) andalso
                                (al_str(xa_air_v_op_type(al_car(ZrQ), Valtbl)) =:= "ptr")),
                            case al_truthy(CpOk) of
                                true -> Built = xa_r8ml_build_copy_blks(
                                    Tag,
                                    NOp,
                                    al_nth(0, CpQ),
                                    al_nth(1, CpQ),
                                    al_nth(2, CpQ),
                                    al_nth(3, CpQ),
                                    HqNm,
                                    CpExRef,
                                    xa_air_fn_valtbl(Fn)
                                ),
                                B0 = xa_r8ml_rebind_qhdr(xa_r8ml_mark_done(Blocks, I), I, Iv, al_nth(1, Built)),
                                B1 = xa_r8ml_mark_cold(xa_r8ml_mark_cold(xa_r8ml_mark_cold(xa_r8ml_mark_cold(B0, I), WbqI), HbI), WbbI),
                                B2 = xa_r8ml_redir_blks(B1, 0, Nb, WbqNm, HqNm, al_nth(0, Built), true, nil),
                                xa_air_opt_rebuild_fn(Fn, xa_air_opt_l_append_blks(B2, 0, Nb, al_nth(2, Built), nil));
                                false -> case al_truthy(ZrOk) of
                                    true -> Ck = xa_r8ml_const_entry_arg(Blocks, 0, Nb, WbqNm, HqNm, none),
                                    Cn = case ((not (Ck =:= nil orelse Ck =:= [])) andalso
                                        (xa_air_v_op_tag(NOp) =:= 'imm-i') andalso
                                        is_number(xa_air_v_op_arg1(NOp)) andalso
                                        (not is_float(xa_air_v_op_arg1(NOp)))) of
                                        true -> xa_air_v_op_arg1(NOp);
                                        false -> nil
                                    end,
                                    Built_1 = case ((not (Cn =:= nil orelse Cn =:= [])) andalso
                                        (Ck >= 0) andalso
                                        (Cn > Ck) andalso
                                        ((Cn - Ck) =< 64)) of
                                        true ->
                                            P = ("mlz" ++ al_str(Tag) ++ "_"),
                                            Bn = (P ++ "cz"),
                                            Zb = xa_air_mk_blk(
                                                0,
                                                Bn,
                                                [[(P ++ "zk"), "i64"]],
                                                xa_air_list_to_vec(xa_r8ml_const_zero_insts(al_car(ZrQ), Ck, (Cn - Ck), P, 0, nil)),
                                                xa_air_mk_term("jump", [ExRef], nil, nil),
                                                nil
                                            ),
                                            [Bn | [Zb]];
                                        false -> xa_r8ml_build_zero_blks(Tag, NOp, al_car(ZrQ), HqNm, ExRef)
                                    end,
                                    B1_1 = xa_r8ml_mark_cold(
                                        xa_r8ml_mark_cold(xa_r8ml_mark_cold(xa_r8ml_mark_cold(xa_r8ml_mark_done(Blocks, I), I), WbqI), HbI),
                                        WbbI
                                    ),
                                    B2_1 = xa_r8ml_redir_blks(B1_1, 0, Nb, WbqNm, HqNm, al_car(Built_1), nil, nil),
                                    xa_air_opt_rebuild_fn(Fn, xa_air_opt_l_append_blks(B2_1, 0, Nb, al_cdr(Built_1), nil));
                                    false -> xa_r8ml_scan_round(Fn, al_wrap((I + 1)), Tag, DefM, PcM)
                                end
                            end
                    end
            end
    end.

%% Replace `(var jv)` with `n-op` in `ex-ref`'s block arguments (sound on the fast SIMD copy path where `n >= 16 > 0`).
% local
xa_r8ml_subst_ex_args(Args, Jv, NOp, Acc) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> lists:reverse(Acc);
        false ->
            A = al_car(Args),
            xa_r8ml_subst_ex_args(
                al_cdr(Args),
                Jv,
                NOp,
                al_cons(case ((is_list(A) andalso A =/= []) andalso
                    (xa_air_v_op_tag(A) =:= var) andalso
                    (xa_air_v_op_arg1(A) =:= Jv)) of
                    true -> NOp;
                    false -> A
                end, Acc)
            )
    end.

%% Rewrite `ex-ref = (blk-ref nm args)` replacing `(var jv)` with `n-op`.
% local
xa_r8ml_subst_ex_ref(ExRef, Jv, NOp) ->
    ['blk-ref', xa_air_v_op_arg1(ExRef), xa_r8ml_subst_ex_args(xa_air_v_op_arg2(ExRef), Jv, NOp, nil)].

%% True when the non-backedge incoming edge into `hq-nm` passes constant `(imm-i 0)`.
% local
% -spec xa_r8ml_has_zero_entry_p(list(), integer(), integer(), any(), any()) -> any().
xa_r8ml_has_zero_entry_p(Blocks, I, N, SkipNm, HqNm) ->
    case (I >= N) of
        true -> nil;
        false ->
            Blk = al_at(Blocks, I),
            Tm = xa_air_blk_term(Blk),
            case ((xa_air_blk_name(Blk) =:= SkipNm) orelse (Tm =:= nil orelse Tm =:= [])) of
                true -> xa_r8ml_has_zero_entry_p(Blocks, al_wrap((I + 1)), N, SkipNm, HqNm);
                false -> case al_truthy(xa_r8ml_args_has_zero_ref_p(xa_air_term_args(Tm), HqNm)) of
                    true -> true;
                    false -> xa_r8ml_has_zero_entry_p(Blocks, al_wrap((I + 1)), N, SkipNm, HqNm)
                end
            end
    end.

%% True when terminator arg list `xs` contains `(blk-ref hq-nm ((imm-i 0)))`.
% local
xa_r8ml_args_has_zero_ref_p(Xs, HqNm) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case (al_pairp(al_car(Xs)) andalso
            (xa_air_v_op_tag(al_car(Xs)) =:= 'blk-ref') andalso
            (xa_air_v_op_arg1(al_car(Xs)) =:= HqNm) andalso
            (xa_air_v_op_arg2(al_car(Xs)) =:= [['imm-i', 0]])) of
            true -> true;
            false -> xa_r8ml_args_has_zero_ref_p(al_cdr(Xs), HqNm)
        end
    end.

%% Stamp `"ml-done"` on block `idx` so a rewritten loop pair is never matched again.
% local
% -spec xa_r8ml_mark_done(list(), integer()) -> any().
xa_r8ml_mark_done(Blocks, Idx) ->
    B = al_at(Blocks, Idx),
    Nb = xa_air_mk_blk(
        xa_air_blk_id(B),
        xa_air_blk_name(B),
        xa_air_blk_params(B),
        xa_air_blk_insts(B),
        xa_air_blk_term(B),
        al_cons("ml-done", xa_air_blk_attrs(B))
    ),
    vec_set(Blocks, Idx, Nb).

%% Fuse adjacent constant-size copy (`mlc*_al -> mlc*_vi -> mlz*_cz`) on the same `dst`: when `mlz*_cz` stores
%% zero to `[dst+z_off, dst+z_end)` with `z_off >= ddst + C`, extend the disjoint guard to `dst_end - ddst` and
%% place the constant zero stores before the final head `[0..15]` `v.load` to hide store-buffer drain latency.
% local
xa_r8ml_sched_copy_zero(Fn) ->
    Blocks = xa_air_fn_blocks(Fn),
    Nb = al_len(Blocks),
    Bidx = xa_air_fn_blkidx(Fn),
    xa_r8ml_scz_scan(Fn, Blocks, 0, Nb, Bidx).

%% Scan `blocks[i..nb)` for a `mlc*_al` block guarding a constant copy `mlc*_vi` jumping into `mlz*_cz`.
% local
% -spec xa_r8ml_scz_scan(any(), list(), integer(), integer(), any()) -> any().
xa_r8ml_scz_scan(Fn, Blocks, I, Nb, Bidx) ->
    case (I >= Nb) of
        true -> Fn;
        false ->
            Al = al_at(Blocks, I),
            An = xa_air_blk_name(Al),
            Tm = xa_air_blk_term(Al),
            case (not ((al_len(An) >= 7) andalso
                al_truthy(string_eq_at(An, 0, "mlc")) andalso
                (not (Tm =:= nil orelse Tm =:= [])) andalso
                (al_str(xa_air_term_op(Tm)) =:= "br"))) of
                true -> xa_r8ml_scz_scan(Fn, Blocks, al_wrap((I + 1)), Nb, Bidx);
                false ->
                    Targs = xa_air_term_args(Tm),
                    ViNm = xa_air_v_op_arg1(al_nth(2, Targs)),
                    ViI = maps:get(ViNm, Bidx, nil),
                    Vi = case (ViI =:= nil orelse ViI =:= []) of
                        true -> nil;
                        false -> al_at(Blocks, ViI)
                    end,
                    Vtm = case (Vi =:= nil orelse Vi =:= []) of
                        true -> nil;
                        false -> xa_air_blk_term(Vi)
                    end,
                    CzNm = case ((not (Vtm =:= nil orelse Vtm =:= [])) andalso (al_str(xa_air_term_op(Vtm)) =:= "jump")) of
                        true -> xa_air_v_op_arg1(al_car(xa_air_term_args(Vtm)));
                        false -> nil
                    end,
                    CzI = case ((not (CzNm =:= nil orelse CzNm =:= [])) andalso
                        (al_len(CzNm) >= 7) andalso
                        al_truthy(string_eq_at(CzNm, 0, "mlz"))) of
                        true -> maps:get(CzNm, Bidx, nil);
                        false -> nil
                    end,
                    case ((CzI =:= nil orelse CzI =:= []) orelse
                        (not al_truthy(xa_r8ml_scz_ok_p(Al, Vi, al_at(Blocks, CzI))))) of
                        true -> xa_r8ml_scz_scan(Fn, Blocks, al_wrap((I + 1)), Nb, Bidx);
                        false -> xa_r8ml_scz_apply(Fn, Blocks, I, ViI, CzI)
                    end
            end
    end.

%% Verify `al` is a 5-inst disjoint check, `vi` ends in head `v.load`+`v.store`, and `cz` is pure constant zero stores.
% local
xa_r8ml_scz_ok_p(Al, Vi, Cz) ->
    Ais = xa_air_blk_insts(Al),
    Vis = xa_air_blk_insts(Vi),
    Zis = xa_air_blk_insts(Cz),
    ((al_len(Ais) =:= 5) andalso
        (al_len(Vis) >= 4) andalso
        (al_len(Zis) >= 1) andalso
        (al_len(Zis) =< 12) andalso
        (al_str(xa_air_inst_op(al_at(Ais, 3))) =:= "l.add") andalso
        (al_str(xa_air_inst_op(al_at(Ais, 4))) =:= "l.ule") andalso
        (al_str(xa_air_inst_op(al_at(Vis, al_wrap((al_len(Vis) - 2))))) =:= "v.load") andalso
        (al_str(xa_air_inst_op(al_at(Vis, al_wrap((al_len(Vis) - 1))))) =:= "v.store") andalso
        (not al_null(xa_air_blk_term(Cz))) andalso
        (al_str(xa_air_term_op(xa_air_blk_term(Cz))) =:= "jump") andalso
        (not al_null(xa_r8ml_scz_zspan(
            Zis,
            0,
            al_len(Zis),
            al_nth(1, xa_air_inst_args(al_at(Vis, al_wrap((al_len(Vis) - 1))))),
            2147483647,
            -1
        )))).

%% Return `(min-off . max-end)` of constant zero stores in `zis` targeting `dst`, or nil if invalid.
% local
% -spec xa_r8ml_scz_zspan(list(), integer(), integer(), any(), integer(), integer()) -> any().
xa_r8ml_scz_zspan(Zis, I, N, Dst, Mn, Mx) ->
    case (I >= N) of
        true ->
            case (Mx > 0) of
                true -> al_cons(Mn, Mx);
                false -> nil
            end;
        false ->
            Ins = al_at(Zis, I),
            Op = al_str(xa_air_inst_op(Ins)),
            As = xa_air_inst_args(Ins),
            case (Op =:= "l.trunc") of
                true -> xa_r8ml_scz_zspan(Zis, al_wrap((I + 1)), N, Dst, Mn, Mx);
                false -> case ((Op =:= "l.store") andalso
                    (al_nth(1, As) =:= Dst) andalso
                    (xa_air_v_op_tag(al_nth(2, As)) =:= 'imm-i')) of
                    true -> Ty = al_str(xa_air_v_op_arg1(al_nth(0, As))),
                    W = case (Ty =:= "i64") of
                        true -> 8;
                        false -> case (Ty =:= "i32") of
                            true -> 4;
                            false -> case (Ty =:= "i16") of
                                true -> 2;
                                false -> case (Ty =:= "i8") of
                                    true -> 1;
                                    false -> 0
                                end
                            end
                        end
                    end,
                    O = xa_air_v_op_arg1(al_nth(2, As)),
                    E = al_wrap((O + W)),
                    case (W =:= 0) of
                        true -> nil;
                        false ->
                            xa_r8ml_scz_zspan(
                                Zis,
                                al_wrap((I + 1)),
                                N,
                                Dst,
                                case (O < Mn) of
                                    true -> O;
                                    false -> Mn
                                end,
                                case (E > Mx) of
                                    true -> E;
                                    false -> Mx
                                end
                            )
                    end;
                    false -> nil
                end
            end
    end.

%% Extend disjointness span in `al` to cover `z_end` and insert `cz`'s zero stores right before `vi`'s head `v.load`/`v.store`.
% local
% -spec xa_r8ml_scz_apply(any(), list(), integer(), integer(), integer()) -> any().
xa_r8ml_scz_apply(Fn, Blocks, AlI, ViI, CzI) ->
    Al = al_at(Blocks, AlI),
    Vi = al_at(Blocks, ViI),
    Cz = al_at(Blocks, CzI),
    Ais = xa_air_blk_insts(Al),
    Vis = xa_air_blk_insts(Vi),
    Zis = xa_air_blk_insts(Cz),
    Nv = al_len(Vis),
    Nz = al_len(Zis),
    StH = al_at(Vis, al_wrap((Nv - 1))),
    LdH = al_at(Vis, al_wrap((Nv - 2))),
    Ddst = xa_air_v_op_arg1(al_nth(2, xa_air_inst_args(StH))),
    Dsrc = xa_air_v_op_arg1(al_nth(2, xa_air_inst_args(LdH))),
    Zsp = xa_r8ml_scz_zspan(Zis, 0, Nz, al_nth(1, xa_air_inst_args(StH)), 2147483647, -1),
    Zmin = al_car(Zsp),
    Zend = al_cdr(Zsp),
    OldSpan = xa_air_v_op_arg1(al_nth(1, xa_air_inst_args(al_at(Ais, 4)))),
    CSrc = al_wrap(((OldSpan bsr 1) + 1)),
    CDst = al_wrap((Zend - Ddst)),
    NewK = al_wrap((al_wrap((al_wrap((Ddst - Dsrc)) + CDst)) - 1)),
    NewSpan = al_wrap((al_wrap((CDst + CSrc)) - 2)),
    case (not ((Zmin >= al_wrap((Ddst + CSrc))) andalso (CDst >= CSrc) andalso (NewSpan =< 4096))) of
        true -> Fn;
        false ->
            A3 = al_at(Ais, 3),
            A4 = al_at(Ais, 4),
            Na3 = xa_air_mk_inst(
                xa_air_inst_dsts(A3),
                "l.add",
                [al_nth(0, xa_air_inst_args(A3)), ['imm-i', NewK]],
                nil,
                nil,
                nil
            ),
            Na4 = xa_air_mk_inst(
                xa_air_inst_dsts(A4),
                "l.ule",
                [al_nth(0, xa_air_inst_args(A4)), ['imm-i', NewSpan]],
                nil,
                nil,
                nil
            ),
            Nal = xa_air_mk_blk(
                xa_air_blk_id(Al),
                xa_air_blk_name(Al),
                xa_air_blk_params(Al),
                vec_set(vec_set(Ais, 3, Na3), 4, Na4),
                xa_air_blk_term(Al),
                xa_air_blk_attrs(Al)
            ),
            Nvis = xa_r8ml_scz_merge_vi(
                Vis,
                0,
                al_wrap((Nv - 2)),
                Zis,
                0,
                Nz,
                LdH,
                StH,
                #{},
                xa_air_fn_valtbl(Fn),
                #{},
                nil
            ),
            _Th1 = xa_air_mk_blk(
                xa_air_blk_id(Vi),
                xa_air_blk_name(Vi),
                xa_air_blk_params(Vi),
                Nvis,
                xa_air_blk_term(Cz),
                xa_air_blk_attrs(Vi)
            ),
            _Th2 = vec_set(vec_set(Blocks, AlI, Nal), ViI, _Th1),
            _Th3 = xa_air_opt_rebuild_fn(Fn, _Th2),
            xa_air_opt_l_fn_core(_Th3)
    end.

%% Allocate a fresh SSA name `(cat pfx (str tag))` absent from `vt` and `taken`; returns `(list nm next-tag taken1)`.
% local
% -spec xa_r8_fresh_var(string(), integer(), any(), any()) -> any().
xa_r8_fresh_var(Pfx, Tag, Vt, Taken) ->
    Cand = (Pfx ++ al_str(Tag)),
    case ((is_map(Vt) andalso maps:is_key(Cand, Vt)) orelse maps:is_key(Cand, Taken)) of
        true -> xa_r8_fresh_var(Pfx, al_wrap((Tag + 1)), Vt, Taken);
        false -> [Cand, al_wrap((Tag + 1)), al_put(Taken, Cand, true)]
    end.

%% Pick the smallest `tag >= tag0` whose `mlc<tag>_` and `mlz<tag>_` prefixes are absent from `vt` and `bidx`.
% local
% -spec xa_r8ml_pick_tag(integer(), any(), any()) -> integer().
xa_r8ml_pick_tag(Tag, Vt, Bidx) ->
    S = al_str(Tag),
    Pc = ("mlc" ++ (S ++ "_")),
    Pz = ("mlz" ++ (S ++ "_")),
    case (((not is_map(Vt)) orelse
            (al_truthy(xa_air_opt_bw_pfx_free_m(Vt, Pc)) andalso
                al_truthy(xa_air_opt_bw_pfx_free_m(Vt, Pz)))) andalso
        ((not is_map(Bidx)) orelse
            (al_truthy(xa_air_opt_bw_pfx_free_m(Bidx, Pc)) andalso
                al_truthy(xa_air_opt_bw_pfx_free_m(Bidx, Pz))))) of
        true -> Tag;
        false -> xa_r8ml_pick_tag(al_wrap((Tag + 1)), Vt, Bidx)
    end.

%% Splice `vis[0..nv2)`, then freshly-named copy of `zis[0..nz)`, then `ld-h`, `st-h` into one instruction vector.
% local
% -spec xa_r8ml_scz_merge_vi(list(), integer(), integer(), list(), integer(), integer(), any(), any(), any(), any(), any(), any()) -> any().
xa_r8ml_scz_merge_vi(Vis, I, Nv2, Zis, J, Nz, LdH, StH, Rmap, Vt, Taken, Acc) ->
    case (I < Nv2) of
        true -> xa_r8ml_scz_merge_vi(
            Vis,
            al_wrap((I + 1)),
            Nv2,
            Zis,
            J,
            Nz,
            LdH,
            StH,
            Rmap,
            Vt,
            Taken,
            al_cons(al_at(Vis, I), Acc)
        );
        false -> case (J < Nz) of
            true -> Zi = xa_air_opt_subst_inst(al_at(Zis, J), Rmap),
            Ds = xa_air_inst_dsts(Zi),
            case ((is_list(Ds) andalso Ds =/= []) andalso al_null(al_cdr(Ds))) of
                true ->
                    Old = xa_air_v_dst_name(al_car(Ds)),
                    Fr = xa_r8_fresh_var(("scz_" ++ (Old ++ "_")), 0, Vt, Taken),
                    Nw = al_nth(0, Fr),
                    Nzi = xa_air_mk_inst(
                        [[Nw, xa_air_v_param_type(al_car(Ds))]],
                        xa_air_inst_op(Zi),
                        xa_air_inst_args(Zi),
                        xa_air_inst_facts(Zi),
                        xa_air_inst_src(Zi),
                        xa_air_inst_attrs(Zi)
                    ),
                    xa_r8ml_scz_merge_vi(
                        Vis,
                        I,
                        Nv2,
                        Zis,
                        al_wrap((J + 1)),
                        Nz,
                        LdH,
                        StH,
                        al_put(Rmap, Old, [var, Nw]),
                        Vt,
                        al_nth(2, Fr),
                        al_cons(Nzi, Acc)
                    );
                false ->
                    xa_r8ml_scz_merge_vi(
                        Vis,
                        I,
                        Nv2,
                        Zis,
                        al_wrap((J + 1)),
                        Nz,
                        LdH,
                        StH,
                        Rmap,
                        Vt,
                        Taken,
                        al_cons(Zi, Acc)
                    )
            end;
            false -> xa_air_list_to_vec(lists:reverse([StH | al_cons(LdH, Acc)]))
        end
    end.

%% Iterate `xa-r8ml-scan-round` up to `rem` times (scheduling copy+zero before `fn-core` merges block names).
% local
% -spec xa_r8ml_rounds(any(), integer(), integer(), any()) -> any().
xa_r8ml_rounds(Fn, Tag, Rem, Chg) ->
    case (Rem =< 0) of
        true ->
            case al_truthy(Chg) of
                true -> xa_air_opt_l_fn_core(xa_air_opt_dce_fn(xa_r8ml_sched_copy_zero(Fn)));
                false -> Fn
            end;
        false ->
            Blocks = xa_air_fn_blocks(Fn),
            Nb = al_len(Blocks),
            Sc = xa_r8ml_scan_blks(Blocks, 0, Nb, #{}, #{}),
            Tag1 = xa_r8ml_pick_tag(Tag, xa_air_fn_valtbl(Fn), xa_air_fn_blkidx(Fn)),
            Nf = xa_r8ml_scan_round(Fn, 0, Tag1, al_car(Sc), al_cdr(Sc)),
            case (Nf =:= nil orelse Nf =:= []) of
                true ->
                    case al_truthy(Chg) of
                        true -> xa_air_opt_l_fn_core(xa_air_opt_dce_fn(xa_r8ml_sched_copy_zero(Fn)));
                        false -> Fn
                    end;
                false -> xa_r8ml_rounds(Nf, al_wrap((Tag1 + 1)), al_wrap((Rem - 1)), true)
            end
    end.

%% True when no instruction result in `insts[i..n)` is referenced outside `skip` blocks.
% local
% -spec xa_r8ml_blk_defs_dead_p(list(), integer(), integer(), list(), integer(), any()) -> any().
xa_r8ml_blk_defs_dead_p(Insts, I, N, Blocks, Nb, Skip) ->
    case (I >= N) of
        true -> true;
        false ->
            Ds = xa_air_inst_dsts(al_at(Insts, I)),
            case ((is_list(Ds) andalso Ds =/= []) andalso
                al_truthy(xa_r8ml_used_outside_p(Blocks, 0, Nb, Skip, xa_air_v_dst_name(al_car(Ds))))) of
                true -> nil;
                false -> xa_r8ml_blk_defs_dead_p(Insts, al_wrap((I + 1)), N, Blocks, Nb, Skip)
            end
    end.

%% Count existing `mlc`/`mlz`-prefixed blocks in `blocks[i..nb)` so re-entering memloop always allocates fresh block names.
% local
% -spec xa_r8ml_count_ml_blks(list(), integer(), integer(), integer()) -> any().
xa_r8ml_count_ml_blks(Blocks, I, Nb, Acc) ->
    case (I >= Nb) of
        true -> Acc;
        false ->
            Bn = xa_air_blk_name(al_at(Blocks, I)),
            xa_r8ml_count_ml_blks(
                Blocks,
                al_wrap((I + 1)),
                Nb,
                case (is_list(Bn) andalso
                    (al_len(Bn) >= 3) andalso
                    (al_truthy(string_eq_at(Bn, 0, "mlc")) orelse al_truthy(string_eq_at(Bn, 0, "mlz")))) of
                    true -> al_wrap((Acc + 1));
                    false -> Acc
                end
            )
    end.

%% General-purpose AIR-L pass accelerating canonical 8B+1B copy and zero-fill loop pairs via 16B SIMD + overlapping tails.
xa_air_opt_r8_memloop_fn(Fn) ->
    Blocks = xa_air_fn_blocks(Fn),
    Nb = case (is_tuple(Blocks) andalso element(1, Blocks) =:= al_vec) of
        true -> al_len(Blocks);
        false -> 0
    end,
    Attrs = xa_air_fn_attrs(Fn),
    case ((Nb < 4) orelse
        al_null(xa_air_fn_blkidx(Fn)) orelse
        (not al_truthy(xa_air_v_has_attr_p(Attrs, "noguard"))) orelse
        al_truthy(xa_air_v_has_attr_p(Attrs, "isr")) orelse
        al_truthy(xa_air_v_has_attr_p(Attrs, "tgt-wasm")) orelse
        al_truthy(xa_air_v_has_attr_p(Attrs, "no-loop-vec")) orelse
        al_truthy(xa_air_v_has_attr_p(Attrs, "opt-size")) orelse
        al_truthy(xa_air_opt_has_handler_p(Blocks, 0, Nb)) orelse
        (xa_r8ml_count_lh(Blocks, 0, Nb, 0) < 2)) of
        true -> Fn;
        false -> xa_r8ml_rounds(Fn, xa_r8ml_count_ml_blks(Blocks, 0, Nb, 0), 4, nil)
    end.

%% Fold intra-block `(l.load T base (l.add idx K))` and `(l.load T (l.ptr.add base idx) K)` (and matching `l.store`)
%% into single-instruction indexed `l.loadx` / `l.storex` (scale 1, disp K) for clean `ptr` accesses.
% local
% -spec xa_r8im_insts(list(), integer(), integer(), any(), any(), any(), any(), any()) -> any().
xa_r8im_insts(Insts, I, N, AddM, PaddM, Valtbl, Acc, Chg) ->
    case (I >= N) of
        true ->
            al_cons(case al_truthy(Chg) of
    true -> xa_air_list_to_vec(lists:reverse(Acc));
    false -> Insts
end, Chg);
        false ->
            Ins = al_at(Insts, I),
            Op = al_str(xa_air_inst_op(Ins)),
            Ds = xa_air_inst_dsts(Ins),
            As = xa_air_inst_args(Ins),
            At = xa_air_inst_attrs(Ins),
            D0 = case ((is_list(Ds) andalso Ds =/= []) andalso al_null(al_cdr(Ds))) of
                true -> xa_air_v_dst_name(al_car(Ds));
                false -> nil
            end,
            case ((not (D0 =:= nil orelse D0 =:= [])) andalso
                (At =:= nil orelse At =:= []) andalso
                (Op =:= "l.add") andalso
                (is_list(As) andalso As =/= []) andalso
                al_pairp(al_cdr(As))) of
                true -> A0 = al_nth(0, As),
                A1 = al_nth(1, As),
                case ((xa_air_v_op_tag(A0) =:= var) andalso
                    (xa_air_v_op_tag(A1) =:= 'imm-i') andalso
                    (xa_air_v_op_arg1(A1) >= 0) andalso
                    (xa_air_v_op_arg1(A1) =< 2147483647)) of
                    true -> xa_r8im_insts(
                        Insts,
                        al_wrap((I + 1)),
                        N,
                        al_put(AddM, D0, al_cons(A0, xa_air_v_op_arg1(A1))),
                        PaddM,
                        Valtbl,
                        al_cons(Ins, Acc),
                        Chg
                    );
                    false -> case ((xa_air_v_op_tag(A1) =:= var) andalso
                        (xa_air_v_op_tag(A0) =:= 'imm-i') andalso
                        (xa_air_v_op_arg1(A0) >= 0) andalso
                        (xa_air_v_op_arg1(A0) =< 2147483647)) of
                        true -> xa_r8im_insts(
                            Insts,
                            al_wrap((I + 1)),
                            N,
                            al_put(AddM, D0, al_cons(A1, xa_air_v_op_arg1(A0))),
                            PaddM,
                            Valtbl,
                            al_cons(Ins, Acc),
                            Chg
                        );
                        false -> xa_r8im_insts(Insts, al_wrap((I + 1)), N, AddM, PaddM, Valtbl, al_cons(Ins, Acc), Chg)
                    end
                end;
                false -> case ((not (D0 =:= nil orelse D0 =:= [])) andalso
                    (At =:= nil orelse At =:= []) andalso
                    (Op =:= "l.ptr.add") andalso
                    (is_list(As) andalso As =/= []) andalso
                    al_pairp(al_cdr(As)) andalso
                    (xa_air_v_op_tag(al_nth(0, As)) =:= var) andalso
                    ((xa_air_v_op_tag(al_nth(1, As)) =:= var) orelse
                        ((xa_air_v_op_tag(al_nth(1, As)) =:= 'imm-i') andalso
                            (xa_air_v_op_arg1(al_nth(1, As)) >= 0) andalso
                            (xa_air_v_op_arg1(al_nth(1, As)) =< 65536)))) of
                    true -> xa_r8im_insts(
                        Insts,
                        al_wrap((I + 1)),
                        N,
                        AddM,
                        al_put(PaddM, D0, al_cons(al_nth(0, As), al_nth(1, As))),
                        Valtbl,
                        al_cons(Ins, Acc),
                        Chg
                    );
                    false -> case ((At =:= nil orelse At =:= []) andalso
                        (Op =:= "v.load") andalso
                        (xa_list_len(As) =:= 3) andalso
                        (xa_air_v_op_tag(al_nth(0, As)) =:= 'imm-type') andalso
                        (xa_air_v_op_tag(al_nth(1, As)) =:= var) andalso
                        (xa_air_v_op_tag(al_nth(2, As)) =:= 'imm-i') andalso
                        maps:is_key(xa_air_v_op_arg1(al_nth(1, As)), PaddM) andalso
                        (xa_air_v_op_tag(al_cdr(maps:get(xa_air_v_op_arg1(al_nth(1, As)), PaddM, nil))) =:= 'imm-i')) of
                        true -> Pr = maps:get(xa_air_v_op_arg1(al_nth(1, As)), PaddM, nil),
                        C = (xa_air_v_op_arg1(al_cdr(Pr)) + xa_air_v_op_arg1(al_nth(2, As))),
                        Rw = case ((C >= 0) andalso (C =< 2147483647)) of
                            true ->
                                xa_air_mk_inst(
                                    Ds,
                                    "v.load",
                                    [al_nth(0, As), al_car(Pr), ['imm-i', C]],
                                    xa_air_inst_facts(Ins),
                                    xa_air_inst_src(Ins),
                                    nil
                                );
                            false -> nil
                        end,
                        xa_r8im_insts(
                            Insts,
                            al_wrap((I + 1)),
                            N,
                            AddM,
                            PaddM,
                            Valtbl,
                            al_cons(case (Rw =:= nil orelse Rw =:= []) of
                                true -> Ins;
                                false -> Rw
                            end, Acc),
                            case Chg of
                                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                _ ->
                                    (not (Rw =:= nil orelse Rw =:= []))
                            end
                        );
                        false -> case ((At =:= nil orelse At =:= []) andalso
                            (Op =:= "v.store") andalso
                            (xa_list_len(As) =:= 4) andalso
                            (xa_air_v_op_tag(al_nth(0, As)) =:= 'imm-type') andalso
                            (xa_air_v_op_tag(al_nth(1, As)) =:= var) andalso
                            (xa_air_v_op_tag(al_nth(2, As)) =:= 'imm-i') andalso
                            maps:is_key(xa_air_v_op_arg1(al_nth(1, As)), PaddM) andalso
                            (xa_air_v_op_tag(al_cdr(maps:get(xa_air_v_op_arg1(al_nth(1, As)), PaddM, nil))) =:= 'imm-i')) of
                            true -> Pr_1 = maps:get(xa_air_v_op_arg1(al_nth(1, As)), PaddM, nil),
                            C_1 = (xa_air_v_op_arg1(al_cdr(Pr_1)) + xa_air_v_op_arg1(al_nth(2, As))),
                            Rw_1 = case ((C_1 >= 0) andalso (C_1 =< 2147483647)) of
                                true ->
                                    xa_air_mk_inst(
                                        nil,
                                        "v.store",
                                        [al_nth(0, As), al_car(Pr_1), ['imm-i', C_1], al_nth(3, As)],
                                        xa_air_inst_facts(Ins),
                                        xa_air_inst_src(Ins),
                                        nil
                                    );
                                false -> nil
                            end,
                            xa_r8im_insts(
                                Insts,
                                al_wrap((I + 1)),
                                N,
                                AddM,
                                PaddM,
                                Valtbl,
                                al_cons(case (Rw_1 =:= nil orelse Rw_1 =:= []) of
                                    true -> Ins;
                                    false -> Rw_1
                                end, Acc),
                                case Chg of
                                    AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                    _ ->
                                        (not (Rw_1 =:= nil orelse Rw_1 =:= []))
                                end
                            );
                            false -> case ((At =:= nil orelse At =:= []) andalso
                                (Op =:= "l.load") andalso
                                (xa_list_len(As) =:= 3) andalso
                                (xa_air_v_op_tag(al_nth(0, As)) =:= 'imm-type') andalso
                                (xa_air_v_op_tag(al_nth(1, As)) =:= var) andalso
                                (al_str(xa_air_v_op_type(al_nth(1, As), Valtbl)) =:= "ptr")) of
                                true -> Bp = al_nth(1, As),
                                Of = al_nth(2, As),
                                Rw_2 = case ((xa_air_v_op_tag(Of) =:= var) andalso maps:is_key(xa_air_v_op_arg1(Of), AddM)) of
                                    true -> Pr_2 = maps:get(xa_air_v_op_arg1(Of), AddM, nil),
                                    xa_air_mk_inst(
                                        Ds,
                                        "l.loadx",
                                        [al_nth(0, As), Bp, al_car(Pr_2), ['imm-i', 1], ['imm-i', al_cdr(Pr_2)]],
                                        xa_air_inst_facts(Ins),
                                        xa_air_inst_src(Ins),
                                        nil
                                    );
                                    false -> case ((xa_air_v_op_tag(Of) =:= 'imm-i') andalso
                                        (xa_air_v_op_arg1(Of) >= 0) andalso
                                        (xa_air_v_op_arg1(Of) =< 2147483647) andalso
                                        maps:is_key(xa_air_v_op_arg1(Bp), PaddM) andalso
                                        (xa_air_v_op_tag(al_cdr(maps:get(xa_air_v_op_arg1(Bp), PaddM, nil))) =:= var)) of
                                        true -> Pr_3 = maps:get(xa_air_v_op_arg1(Bp), PaddM, nil),
                                        xa_air_mk_inst(
                                            Ds,
                                            "l.loadx",
                                            [al_nth(0, As), al_car(Pr_3), al_cdr(Pr_3), ['imm-i', 1], Of],
                                            xa_air_inst_facts(Ins),
                                            xa_air_inst_src(Ins),
                                            nil
                                        );
                                        false -> nil
                                    end
                                end,
                                xa_r8im_insts(
                                    Insts,
                                    al_wrap((I + 1)),
                                    N,
                                    AddM,
                                    PaddM,
                                    Valtbl,
                                    al_cons(case (Rw_2 =:= nil orelse Rw_2 =:= []) of
                                        true -> Ins;
                                        false -> Rw_2
                                    end, Acc),
                                    case Chg of
                                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                                        _ ->
                                            (not (Rw_2 =:= nil orelse Rw_2 =:= []))
                                    end
                                );
                                false -> case ((At =:= nil orelse At =:= []) andalso
                                    (Op =:= "l.store") andalso
                                    (xa_list_len(As) =:= 4) andalso
                                    (xa_air_v_op_tag(al_nth(0, As)) =:= 'imm-type') andalso
                                    (not (al_str(xa_air_v_op_arg1(al_nth(0, As))) =:= "i16")) andalso
                                    (xa_air_v_op_tag(al_nth(1, As)) =:= var) andalso
                                    (al_str(xa_air_v_op_type(al_nth(1, As), Valtbl)) =:= "ptr")) of
                                    true -> Bp_1 = al_nth(1, As),
                                    Of_1 = al_nth(2, As),
                                    Val = al_nth(3, As),
                                    Rw_3 = case ((xa_air_v_op_tag(Of_1) =:= var) andalso maps:is_key(xa_air_v_op_arg1(Of_1), AddM)) of
                                        true -> Pr_4 = maps:get(xa_air_v_op_arg1(Of_1), AddM, nil),
                                        xa_air_mk_inst(
                                            nil,
                                            "l.storex",
                                            [al_nth(0, As), Bp_1, al_car(Pr_4), ['imm-i', 1], ['imm-i', al_cdr(Pr_4)], Val],
                                            xa_air_inst_facts(Ins),
                                            xa_air_inst_src(Ins),
                                            nil
                                        );
                                        false -> case ((xa_air_v_op_tag(Of_1) =:= 'imm-i') andalso
                                            (xa_air_v_op_arg1(Of_1) >= 0) andalso
                                            (xa_air_v_op_arg1(Of_1) =< 2147483647) andalso
                                            maps:is_key(xa_air_v_op_arg1(Bp_1), PaddM) andalso
                                            (xa_air_v_op_tag(al_cdr(maps:get(xa_air_v_op_arg1(Bp_1), PaddM, nil))) =:= var)) of
                                            true -> Pr_5 = maps:get(xa_air_v_op_arg1(Bp_1), PaddM, nil),
                                            xa_air_mk_inst(
                                                nil,
                                                "l.storex",
                                                [al_nth(0, As), al_car(Pr_5), al_cdr(Pr_5), ['imm-i', 1], Of_1, Val],
                                                xa_air_inst_facts(Ins),
                                                xa_air_inst_src(Ins),
                                                nil
                                            );
                                            false -> nil
                                        end
                                    end,
                                    xa_r8im_insts(
                                        Insts,
                                        al_wrap((I + 1)),
                                        N,
                                        AddM,
                                        PaddM,
                                        Valtbl,
                                        al_cons(case (Rw_3 =:= nil orelse Rw_3 =:= []) of
                                            true -> Ins;
                                            false -> Rw_3
                                        end, Acc),
                                        case Chg of
                                            AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                            _ ->
                                                (not (Rw_3 =:= nil orelse Rw_3 =:= []))
                                        end
                                    );
                                    false -> xa_r8im_insts(Insts, al_wrap((I + 1)), N, AddM, PaddM, Valtbl, al_cons(Ins, Acc), Chg)
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Fold intra-block `l.load`/`l.store` with `(l.add idx K)` or `(l.ptr.add base idx)` across all blocks of `fn`.
% local
% -spec xa_r8im_blks(list(), integer(), integer(), any(), any(), any()) -> any().
xa_r8im_blks(Blocks, B, Nb, Valtbl, Acc, Chg) ->
    case (B >= Nb) of
        true ->
            al_cons(case al_truthy(Chg) of
    true -> xa_air_list_to_vec(lists:reverse(Acc));
    false -> Blocks
end, Chg);
        false ->
            Blk = al_at(Blocks, B),
            Iv = xa_air_blk_insts(Blk),
            R = xa_r8im_insts(Iv, 0, al_len(Iv), #{}, #{}, Valtbl, nil, nil),
            Nblk = case al_truthy(al_cdr(R)) of
                true ->
                    xa_air_mk_blk(
                        xa_air_blk_id(Blk),
                        xa_air_blk_name(Blk),
                        xa_air_blk_params(Blk),
                        al_car(R),
                        xa_air_blk_term(Blk),
                        xa_air_blk_attrs(Blk)
                    );
                false -> Blk
            end,
            xa_r8im_blks(
                Blocks,
                al_wrap((B + 1)),
                Nb,
                Valtbl,
                al_cons(Nblk, Acc),
                case Chg of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> al_cdr(R) end
            )
    end.

%% General-purpose pass folding intra-block `ptr` base+index+disp `l.load`/`l.store` into `l.loadx`/`l.storex`.
xa_air_opt_r8_fold_idx_mem_fn(Fn) ->
    Blocks = xa_air_fn_blocks(Fn),
    Nb = case (is_tuple(Blocks) andalso element(1, Blocks) =:= al_vec) of
        true -> al_len(Blocks);
        false -> 0
    end,
    Attrs = xa_air_fn_attrs(Fn),
    case ((Nb =:= 0) orelse
        (not al_truthy(xa_air_v_has_attr_p(Attrs, "noguard"))) orelse
        al_truthy(xa_air_v_has_attr_p(Attrs, "tgt-wasm"))) of
        true -> Fn;
        false ->
            R = xa_r8im_blks(Blocks, 0, Nb, xa_air_fn_valtbl(Fn), nil, nil),
            case al_truthy(al_cdr(R)) of
                true -> xa_air_opt_dce_fn(xa_air_opt_rebuild_fn(Fn, al_car(R)));
                false -> Fn
            end
    end.

%% True when terminator arg list `xs` contains a `blk-ref` (or `sw-arm` target) targeting `tgt-nm`.
% local
xa_r8cp_args_target_p(Xs, TgtNm) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false ->
            A = al_car(Xs),
            Tg = case (is_list(A) andalso A =/= []) of
                true -> xa_air_v_op_tag(A);
                false -> nil
            end,
            case ((Tg =:= 'blk-ref') andalso (xa_air_v_op_arg1(A) =:= TgtNm)) of
                true -> true;
                false -> case (Tg =:= 'sw-arm') of
                    true -> xa_r8cp_args_target_p(al_cons(al_nth(2, A), al_cdr(Xs)), TgtNm);
                    false -> xa_r8cp_args_target_p(al_cdr(Xs), TgtNm)
                end
            end
    end.

%% True when any block in `blks[i..nb)` has a terminator branching back to entry block `entry-nm`.
% local
% -spec xa_r8cp_entry_has_pred_p(list(), integer(), integer(), any()) -> any().
xa_r8cp_entry_has_pred_p(Blks, I, Nb, EntryNm) ->
    case (I >= Nb) of
        true -> nil;
        false ->
            Tm = xa_air_blk_term(al_at(Blks, I)),
            case ((not (Tm =:= nil orelse Tm =:= [])) andalso
                al_truthy(xa_r8cp_args_target_p(xa_air_term_args(Tm), EntryNm))) of
                true -> true;
                false -> xa_r8cp_entry_has_pred_p(Blks, al_wrap((I + 1)), Nb, EntryNm)
            end
    end.

%% True when `fn` is an eligible non-recursive loopy `noguard no-tc` leaf for constant-argument specialization.
% local
xa_r8cp_callee_ok_p(Fn) ->
    At = xa_air_fn_attrs(Fn),
    Nm = al_str(xa_air_fn_name(Fn)),
    Blks = xa_air_fn_blocks(Fn),
    Nb = case (is_tuple(Blks) andalso element(1, Blks) =:= al_vec) of
        true -> al_len(Blks);
        false -> 0
    end,
    case (Nb >= 4) of
        true ->
            case (Nb =< 80) of
                true ->
                    case (xa_r8ml_count_lh(Blks, 0, Nb, 0) > 0) of
                        true ->
                            case (not al_truthy(xa_r8cp_entry_has_pred_p(Blks, 0, Nb, xa_air_blk_name(al_at(Blks, 0))))) of
                                true ->
                                    case (not al_truthy(xa_be_x64_fn_has_vol_p(Blks, 0, Nb))) of
                                        true ->
                                            case al_truthy(xa_air_v_has_attr_p(At, "noguard")) of
                                                true ->
                                                    case al_truthy(xa_air_v_has_attr_p(At, "no-tc")) of
                                                        true ->
                                                            ((not al_truthy(xa_air_v_has_attr_p(At, "isr"))) andalso
                                                                (not al_truthy(xa_air_v_has_attr_p(At, "entry"))) andalso
                                                                (not al_truthy(xa_air_v_has_attr_p(At, "ffi-export"))) andalso
                                                                (not al_truthy(xa_air_v_has_attr_p(At, "opt-size"))) andalso
                                                                (not ((al_len(Nm) >= 3) andalso al_truthy(string_eq_at(Nm, 0, "rt_")))) andalso
                                                                (not al_truthy(xa_air_opt_has_handler_p(Blks, 0, Nb))));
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

%% Build a map of parameter name -> param index for `i64` parameters of `fn`.
% local
% -spec xa_r8cp_param_idx(any(), integer(), any()) -> any().
xa_r8cp_param_idx(Ps, K, M) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> M;
        false ->
            P = al_car(Ps),
            xa_r8cp_param_idx(
                al_cdr(Ps),
                al_wrap((K + 1)),
                case (al_str(xa_air_v_param_type(P)) =:= "i64") of
                    true -> al_put(M, xa_air_v_param_name(P), K);
                    false -> M
                end
            )
    end.

%% True when `i64` param `pnm` is directly used by any comparison (`l.eq`..`l.uge`) or `l.add`/`l.sub` in `fn`.
% local
% -spec xa_r8cp_used_in_cmp_insts(list(), integer(), integer(), any()) -> any().
xa_r8cp_used_in_cmp_insts(Insts, I, N, Pnm) ->
    case (I >= N) of
        true -> nil;
        false ->
            Ins = al_at(Insts, I),
            Op = al_str(xa_air_inst_op(Ins)),
            case ((al_truthy(xa_air_opt_l_cmp_op_p(Op)) orelse (Op =:= "l.add") orelse (Op =:= "l.sub")) andalso
                al_truthy(xa_r8ml_ops_use_p(xa_air_inst_args(Ins), Pnm))) of
                true -> true;
                false -> xa_r8cp_used_in_cmp_insts(Insts, al_wrap((I + 1)), N, Pnm)
            end
    end.

%% Block walk for `xa-r8cp-used-in-cmp-insts`.
% local
% -spec xa_r8cp_used_in_cmp_blks(list(), integer(), integer(), any()) -> any().
xa_r8cp_used_in_cmp_blks(Blocks, B, Nb, Pnm) ->
    case (B >= Nb) of
        true -> nil;
        false -> case al_truthy(begin
            Iv = xa_air_blk_insts(al_at(Blocks, B)),
            xa_r8cp_used_in_cmp_insts(Iv, 0, al_len(Iv), Pnm)
        end) of
            true -> true;
            false -> xa_r8cp_used_in_cmp_blks(Blocks, al_wrap((B + 1)), Nb, Pnm)
        end
    end.

%% Collect `((param-idx . const-val) ...)` for constant `imm-i` args in `args` matching interesting `i64` params of `callee`.
% local
% -spec xa_r8cp_match_args(any(), any(), integer(), any(), any(), any()) -> any().
xa_r8cp_match_args(Args, Ps, K, Cblks, Cnb, Acc) ->
    case ((Args =:= nil orelse Args =:= []) orelse (Ps =:= nil orelse Ps =:= [])) of
        true -> lists:reverse(Acc);
        false ->
            A = al_car(Args),
            P = al_car(Ps),
            Hit = case (al_str(xa_air_v_param_type(P)) =:= "i64") of
                true ->
                    case (xa_air_v_op_tag(A) =:= 'imm-i') of
                        true ->
                            case is_number(xa_air_v_op_arg1(A)) of
                                true ->
                                    case (not is_float(xa_air_v_op_arg1(A))) of
                                        true ->
                                            xa_r8cp_used_in_cmp_blks(Cblks, 0, Cnb, xa_air_v_param_name(P));
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end,
            xa_r8cp_match_args(
                al_cdr(Args),
                al_cdr(Ps),
                al_wrap((K + 1)),
                Cblks,
                Cnb,
                case al_truthy(Hit) of
                    true -> al_cons(al_cons(K, xa_air_v_op_arg1(A)), Acc);
                    false -> Acc
                end
            )
    end.

%% Build a unique string key `"callee|k1=v1|..."` for deduplicating specialized clones.
% local
xa_r8cp_key(Cnm, Pairs, Acc) ->
    case (Pairs =:= nil orelse Pairs =:= []) of
        true -> (Cnm ++ Acc);
        false ->
            xa_r8cp_key(
                Cnm,
                al_cdr(Pairs),
                (Acc ++ ("|" ++ (al_str(al_car(al_car(Pairs))) ++ ("=" ++ al_str(al_cdr(al_car(Pairs)))))))
            )
    end.

%% Build substitution map `{param-name -> (imm-i val)}` from `pairs` and `fn`'s entry block params.
% local
% -spec xa_r8cp_subst_map(any(), integer(), any(), any()) -> any().
xa_r8cp_subst_map(Ps, K, Pairs, M) ->
    case ((Ps =:= nil orelse Ps =:= []) orelse (Pairs =:= nil orelse Pairs =:= [])) of
        true -> M;
        false -> case (K =:= al_car(al_car(Pairs))) of
            true -> xa_r8cp_subst_map(
                al_cdr(Ps),
                al_wrap((K + 1)),
                al_cdr(Pairs),
                al_put(M, xa_air_v_param_name(al_car(Ps)), ['imm-i', al_cdr(al_car(Pairs))])
            );
            false -> xa_r8cp_subst_map(al_cdr(Ps), al_wrap((K + 1)), Pairs, M)
        end
    end.

%% Substitute constant parameters across all instructions and terminators of `blocks[b..nb)`.
% local
% -spec xa_r8cp_subst_blks(list(), integer(), integer(), any(), any()) -> any().
xa_r8cp_subst_blks(Blocks, B, Nb, Sm, Acc) ->
    case (B >= Nb) of
        true -> xa_air_list_to_vec(lists:reverse(Acc));
        false ->
            Blk = al_at(Blocks, B),
            Iv = xa_air_blk_insts(Blk),
            Niv = xa_r8cp_subst_insts(Iv, 0, al_len(Iv), Sm, nil),
            Tm = xa_air_blk_term(Blk),
            Ntm = case (Tm =:= nil orelse Tm =:= []) of
                true -> nil;
                false -> xa_air_opt_subst_term(Tm, Sm)
            end,
            xa_r8cp_subst_blks(
                Blocks,
                al_wrap((B + 1)),
                Nb,
                Sm,
                al_cons(xa_air_mk_blk(
                    xa_air_blk_id(Blk),
                    xa_air_blk_name(Blk),
                    xa_air_blk_params(Blk),
                    Niv,
                    Ntm,
                    xa_air_blk_attrs(Blk)
                ), Acc)
            )
    end.

%% Substitute constant parameters across `insts[i..n)`.
% local
% -spec xa_r8cp_subst_insts(list(), integer(), integer(), any(), any()) -> any().
xa_r8cp_subst_insts(Insts, I, N, Sm, Acc) ->
    case (I >= N) of
        true -> xa_air_list_to_vec(lists:reverse(Acc));
        false ->
            xa_r8cp_subst_insts(
                Insts,
                al_wrap((I + 1)),
                N,
                Sm,
                al_cons(xa_air_opt_subst_inst(al_at(Insts, I), Sm), Acc)
            )
    end.

%% Specialize `callee` (pre-memloop IR) into fresh clone `clone-nm` with `pairs` substituted and run `xa-air-opt-l-fn-pre`.
% local
xa_r8cp_make_clone(Callee, CloneNm, Pairs) ->
    Blks = xa_air_fn_blocks(Callee),
    Nb = al_len(Blks),
    Sm = xa_r8cp_subst_map(xa_air_blk_params(al_at(Blks, 0)), 0, Pairs, #{}),
    Nblks = xa_r8cp_subst_blks(Blks, 0, Nb, Sm, nil),
    F0 = xa_air_mk_fn(
        CloneNm,
        xa_air_fn_params(Callee),
        xa_air_fn_rets(Callee),
        xa_air_fn_effects(Callee),
        xa_air_fn_caps(Callee),
        Nblks,
        nil,
        nil,
        nil,
        xa_air_fn_attrs(Callee)
    ),
    xa_air_opt_l_fn_pre(xa_air_opt_rebuild_fn(F0, Nblks)).

%% Pick a fresh `xfn_<cnm>__cp<cid>` clone name that does not collide with any existing function or label in `all-names`.
% local
% -spec xa_r8cp_fresh_name(any(), integer(), any()) -> any().
xa_r8cp_fresh_name(Cnm, Cid, AllNames) ->
    Cand = ("xfn_" ++ (Cnm ++ ("__cp" ++ al_str(Cid)))),
    case ((not maps:is_key(Cand, AllNames)) andalso
        (not maps:is_key(al_sub(Cand, 4, al_len(Cand)), AllNames))) of
        true -> al_cons(Cand, al_wrap((Cid + 1)));
        false -> xa_r8cp_fresh_name(Cnm, al_wrap((Cid + 1)), AllNames)
    end.

%% Rewrite eligible constant-arg `call.rt` sites in `insts[i..n)` of caller `caller-nm`, adding clones to state `st = (vec clones-rev key-map cid)`.
% local
% -spec xa_r8cp_rw_insts(list(), integer(), integer(), any(), any(), any(), any(), any(), any()) -> any().
xa_r8cp_rw_insts(Insts, I, N, CallerNm, FnMap, AllNames, St, Acc, Chg) ->
    case (I >= N) of
        true ->
            [
                case al_truthy(Chg) of
                    true -> xa_air_list_to_vec(lists:reverse(Acc));
                    false -> Insts
                end,
                St,
                Chg
            ];
        false ->
            Ins = al_at(Insts, I),
            Op = al_str(xa_air_inst_op(Ins)),
            As = xa_air_inst_args(Ins),
            Cid = al_at(St, 2),
            Cnm = case ((Op =:= "call.rt") andalso
                (is_list(As) andalso As =/= []) andalso
                (xa_air_v_op_tag(al_car(As)) =:= 'imm-sym')) of
                true -> al_str(xa_air_v_op_arg1(al_car(As)));
                false -> nil
            end,
            Callee = case ((not (Cnm =:= nil orelse Cnm =:= [])) andalso
                (not (Cnm =:= CallerNm)) andalso
                (Cid < 8) andalso
                maps:is_key(Cnm, FnMap)) of
                true -> maps:get(Cnm, FnMap, nil);
                false -> nil
            end,
            Pairs = case (Callee =:= nil orelse Callee =:= []) of
                true -> nil;
                false ->
                    Cblks = xa_air_fn_blocks(Callee),
                    xa_r8cp_match_args(al_cdr(As), xa_air_fn_params(Callee), 0, Cblks, al_len(Cblks), nil)
            end,
            case (Pairs =:= nil orelse Pairs =:= []) of
                true -> xa_r8cp_rw_insts(Insts, al_wrap((I + 1)), N, CallerNm, FnMap, AllNames, St, al_cons(Ins, Acc), Chg);
                false ->
                    Key = xa_r8cp_key(Cnm, Pairs, ""),
                    Km = al_at(St, 1),
                    Existing = case maps:is_key(Key, Km) of
                        true -> maps:get(Key, Km, nil);
                        false -> nil
                    end,
                    Fr = case (not (Existing =:= nil orelse Existing =:= [])) of
                        true -> al_cons(Existing, Cid);
                        false -> xa_r8cp_fresh_name(Cnm, Cid, AllNames)
                    end,
                    ClNm = al_car(Fr),
                    St1 = case (not (Existing =:= nil orelse Existing =:= [])) of
                        true -> St;
                        false ->
                            ClFn = xa_r8cp_make_clone(Callee, ClNm, Pairs),
                            al_vec([al_cons(ClFn, al_at(St, 0)), al_put(Km, Key, ClNm), al_cdr(Fr)])
                    end,
                    Nins = xa_air_mk_inst(
                        xa_air_inst_dsts(Ins),
                        "call.rt",
                        al_cons(['imm-sym', ClNm], al_cdr(As)),
                        xa_air_inst_facts(Ins),
                        xa_air_inst_src(Ins),
                        xa_air_inst_attrs(Ins)
                    ),
                    xa_r8cp_rw_insts(
                        Insts,
                        al_wrap((I + 1)),
                        N,
                        CallerNm,
                        FnMap,
                        AllNames,
                        St1,
                        al_cons(Nins, Acc),
                        true
                    )
            end
    end.

%% Rewrite eligible constant-arg `call.rt` sites across all blocks of caller `fn`.
% local
% -spec xa_r8cp_rw_blks(list(), integer(), integer(), any(), any(), any(), any(), any(), any()) -> any().
xa_r8cp_rw_blks(Blocks, B, Nb, CallerNm, FnMap, AllNames, St, Acc, Chg) ->
    case (B >= Nb) of
        true ->
            [
                case al_truthy(Chg) of
                    true -> xa_air_list_to_vec(lists:reverse(Acc));
                    false -> Blocks
                end,
                St,
                Chg
            ];
        false ->
            Blk = al_at(Blocks, B),
            Iv = xa_air_blk_insts(Blk),
            R = xa_r8cp_rw_insts(Iv, 0, al_len(Iv), CallerNm, FnMap, AllNames, St, nil, nil),
            Nblk = case al_truthy(al_nth(2, R)) of
                true ->
                    xa_air_mk_blk(
                        xa_air_blk_id(Blk),
                        xa_air_blk_name(Blk),
                        xa_air_blk_params(Blk),
                        al_nth(0, R),
                        xa_air_blk_term(Blk),
                        xa_air_blk_attrs(Blk)
                    );
                false -> Blk
            end,
            xa_r8cp_rw_blks(
                Blocks,
                al_wrap((B + 1)),
                Nb,
                CallerNm,
                FnMap,
                AllNames,
                al_nth(1, R),
                al_cons(Nblk, Acc),
                case Chg of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> al_nth(2, R) end
            )
    end.

%% Index eligible `noguard no-tc` callees (`name -> fn`) without allocating `all-names` when no callee qualifies.
% local
xa_r8cp_index_callees(Fns, M) ->
    case (Fns =:= nil orelse Fns =:= []) of
        true -> M;
        false ->
            F = al_car(Fns),
            xa_r8cp_index_callees(
                al_cdr(Fns),
                case al_truthy(xa_r8cp_callee_ok_p(F)) of
                    true -> al_put(M, al_str(xa_air_fn_name(F)), F);
                    false -> M
                end
            )
    end.

%% Collect all function names in `fns` into set `m` (only invoked when at least one callee qualifies for cloning).
% local
xa_r8cp_all_names(Fns, M) ->
    case (Fns =:= nil orelse Fns =:= []) of
        true -> M;
        false -> xa_r8cp_all_names(al_cdr(Fns), al_put(M, al_str(xa_air_fn_name(al_car(Fns))), true))
    end.

%% Pre-index eligible `noguard no-tc` callees before per-function pre-loop so unoptimized `fns0` is not retained.
xa_air_opt_r8_constprop_index(OrigFns) ->
    FnMap = xa_r8cp_index_callees(OrigFns, #{}),
    case (al_len(FnMap) =:= 0) of
        true -> nil;
        false -> al_cons(FnMap, xa_r8cp_all_names(OrigFns, #{}))
    end.

%% Walk all module functions rewriting constant-arg `call.rt` sites to specialized clones (emitting clones first for IPRA).
% local
xa_r8cp_walk_fns(Fns, FnMap, AllNames, St, Acc) ->
    case (Fns =:= nil orelse Fns =:= []) of
        true -> xa_append_fast(lists:reverse(al_at(St, 0)), lists:reverse(Acc));
        false ->
            Fn = al_car(Fns),
            Blks = xa_air_fn_blocks(Fn),
            Nb = case (is_tuple(Blks) andalso element(1, Blks) =:= al_vec) of
                true -> al_len(Blks);
                false -> 0
            end,
            At = xa_air_fn_attrs(Fn),
            case ((Nb =:= 0) orelse (not al_truthy(xa_air_v_has_attr_p(At, "no-tc")))) of
                true -> xa_r8cp_walk_fns(al_cdr(Fns), FnMap, AllNames, St, al_cons(Fn, Acc));
                false ->
                    R = xa_r8cp_rw_blks(Blks, 0, Nb, al_str(xa_air_fn_name(Fn)), FnMap, AllNames, St, nil, nil),
                    Nfn = case al_truthy(al_nth(2, R)) of
                        true -> xa_air_opt_rebuild_fn(Fn, al_nth(0, R));
                        false -> Fn
                    end,
                    xa_r8cp_walk_fns(al_cdr(Fns), FnMap, AllNames, al_nth(1, R), al_cons(Nfn, Acc))
            end
    end.

%% Module-level intra-module constant-argument cloning pass for `noguard no-tc` leaves (matching `-fipa-cp-clone`).
%% Takes pre-indexed `(cons fn-map all-names)` (or nil) from `xa-air-opt-r8-constprop-index` to avoid retaining `orig-fns`.
xa_air_opt_r8_constprop_mod(Fns, CpIdx) ->
    case (CpIdx =:= nil orelse CpIdx =:= []) of
        true -> Fns;
        false -> xa_r8cp_walk_fns(Fns, al_car(CpIdx), al_cdr(CpIdx), al_vec([nil, #{}, 0]), nil)
    end.

%% Collect all block indices `b` where variable `vn` is referenced in `blocks[i..nb)` (stopping once `> 2`).
% local
% -spec xa_r8se_use_blks(list(), integer(), integer(), any(), any()) -> any().
xa_r8se_use_blks(Blocks, I, Nb, Vn, Acc) ->
    case (I >= Nb) of
        true -> Acc;
        false -> case (xa_list_len(Acc) > 2) of
            true -> Acc;
            false -> Blk = al_at(Blocks, I),
            Iv = xa_air_blk_insts(Blk),
            Tm = xa_air_blk_term(Blk),
            Hit = case xa_r8ml_insts_use_p(Iv, 0, al_len(Iv), Vn) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case (not (Tm =:= nil orelse Tm =:= [])) of
                        true ->
                            xa_r8ml_ops_use_p(xa_air_term_args(Tm), Vn);
                        false -> nil
                    end
            end,
            xa_r8se_use_blks(
                Blocks,
                al_wrap((I + 1)),
                Nb,
                Vn,
                case al_truthy(Hit) of
                    true -> al_cons(I, Acc);
                    false -> Acc
                end
            )
        end
    end.

%% Count total instruction+terminator occurrences of `vn` in `wl` (including `blk-ref` and `sw-arm` args).
% local
% -spec xa_r8se_cnt_ops(any(), any(), integer()) -> any().
xa_r8se_cnt_ops(Wl, Vn, C) ->
    case (Wl =:= nil orelse Wl =:= []) of
        true -> C;
        false ->
            A = al_car(Wl),
            R = al_cdr(Wl),
            Tg = case (is_list(A) andalso A =/= []) of
                true -> xa_air_v_op_tag(A);
                false -> nil
            end,
            case ((Tg =:= var) andalso (xa_air_v_op_arg1(A) =:= Vn)) of
                true -> xa_r8se_cnt_ops(R, Vn, al_wrap((C + 1)));
                false -> case (Tg =:= 'blk-ref') of
                    true -> xa_r8se_cnt_ops(xa_append_fast(xa_air_v_op_arg2(A), R), Vn, C);
                    false -> case (Tg =:= 'sw-arm') of
                        true -> xa_r8se_cnt_ops(al_cons(al_nth(2, A), R), Vn, C);
                        false -> xa_r8se_cnt_ops(R, Vn, C)
                    end
                end
            end
    end.

%% Count uses of `vn` across `blocks[i..nb)`.
% local
% -spec xa_r8se_uses(list(), integer(), integer(), any(), integer()) -> any().
xa_r8se_uses(Blocks, I, Nb, Vn, C) ->
    case ((I >= Nb) orelse (C > 2)) of
        true -> C;
        false ->
            Blk = al_at(Blocks, I),
            Iv = xa_air_blk_insts(Blk),
            Tm = xa_air_blk_term(Blk),
            C1 = xa_r8se_uses_insts(Iv, 0, al_len(Iv), Vn, C),
            C2 = case (Tm =:= nil orelse Tm =:= []) of
                true -> C1;
                false -> xa_r8se_cnt_ops(xa_air_term_args(Tm), Vn, C1)
            end,
            xa_r8se_uses(Blocks, al_wrap((I + 1)), Nb, Vn, C2)
    end.

%% Count uses of `vn` in `insts[i..n)`.
% local
% -spec xa_r8se_uses_insts(list(), integer(), integer(), any(), integer()) -> any().
xa_r8se_uses_insts(Insts, I, N, Vn, C) ->
    case (I >= N) of
        true -> C;
        false ->
            xa_r8se_uses_insts(
                Insts,
                al_wrap((I + 1)),
                N,
                Vn,
                xa_r8se_cnt_ops(xa_air_inst_args(al_at(Insts, I)), Vn, C)
            )
    end.

%% Prepend freshly-renamed copies of `(i-shr i-and)` into exclusive single-pred child `ub`, rewrite uses, and mark `cold`.
%% Returns `(list blocks1 next-tag taken1)` with SSA names proven absent from `vt` and `taken`.
% local
% -spec xa_r8se_splice_into(list(), integer(), any(), any(), any(), any(), integer(), any(), any()) -> any().
xa_r8se_splice_into(Blocks, Ub, IShr, IAnd, ShrNm, AndNm, Tag, Vt, Taken) ->
    Blk = al_at(Blocks, Ub),
    Iv = xa_air_blk_insts(Blk),
    Tm = xa_air_blk_term(Blk),
    Fs = xa_r8_fresh_var((ShrNm ++ "_sk"), Tag, Vt, Taken),
    Ns = al_nth(0, Fs),
    Fa = xa_r8_fresh_var((AndNm ++ "_sk"), Tag, Vt, al_nth(2, Fs)),
    Na = al_nth(0, Fa),
    Nt = case (al_nth(1, Fs) > al_nth(1, Fa)) of
        true -> al_nth(1, Fs);
        false -> al_nth(1, Fa)
    end,
    I1 = xa_air_mk_inst([[Ns, "i64"]], "l.shr", xa_air_inst_args(IShr), nil, nil, nil),
    I2 = xa_air_mk_inst(
        [[Na, "i64"]],
        "l.and",
        [[var, Ns], al_nth(1, xa_air_inst_args(IAnd))],
        nil,
        nil,
        nil
    ),
    Sm = al_put(#{}, AndNm, [var, Na]),
    Niv = xa_r8se_rw_insts(Iv, 0, al_len(Iv), Sm, [I2, I1]),
    Ntm = case (Tm =:= nil orelse Tm =:= []) of
        true -> nil;
        false -> xa_air_opt_subst_term(Tm, Sm)
    end,
    At = xa_air_blk_attrs(Blk),
    Nat = case al_truthy(xa_air_v_has_attr_p(At, "cold")) of
        true -> At;
        false -> al_cons("cold", At)
    end,
    [
        vec_set(
            Blocks,
            Ub,
            xa_air_mk_blk(xa_air_blk_id(Blk), xa_air_blk_name(Blk), xa_air_blk_params(Blk), Niv, Ntm, Nat)
        ),
        Nt,
        al_nth(2, Fa)
    ].

%% Substitute `sm` across `insts[i..n)` onto reversed prefix `acc`.
% local
% -spec xa_r8se_rw_insts(list(), integer(), integer(), any(), any()) -> any().
xa_r8se_rw_insts(Insts, I, N, Sm, Acc) ->
    case (I >= N) of
        true -> xa_air_list_to_vec(lists:reverse(Acc));
        false ->
            xa_r8se_rw_insts(
                Insts,
                al_wrap((I + 1)),
                N,
                Sm,
                al_cons(xa_air_opt_subst_inst(al_at(Insts, I), Sm), Acc)
            )
    end.

%% True when every block in `ubs` is a non-entry single-pred non-loop block distinct from `src-b`.
% local
% -spec xa_r8se_ubs_ok_p(any(), integer(), list(), any()) -> any().
xa_r8se_ubs_ok_p(Ubs, SrcB, Blocks, PcM) ->
    case (Ubs =:= nil orelse Ubs =:= []) of
        true -> true;
        false -> case ((al_car(Ubs) =< 0) orelse
            (al_car(Ubs) =:= SrcB) orelse
            al_truthy(begin
                B = al_at(Blocks, al_car(Ubs)),
                case xa_r8ml_lh_p(B) of
                    AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                    _ ->
                        (not (xa_r8ml_pc(PcM, xa_air_blk_name(B)) =:= 1))
                end
            end)) of
            true -> nil;
            false -> xa_r8se_ubs_ok_p(al_cdr(Ubs), SrcB, Blocks, PcM)
        end
    end.

%% Scan block `b` for a leading `(l.shr x K); (l.and shr M)` pair unused in `b` and used only in 1..2 single-pred
%% non-loop descendant blocks; sink it into those blocks so the hot non-matching branch skips the extract.
% local
% -spec xa_r8se_scan(any(), list(), integer(), integer(), any(), integer()) -> any().
xa_r8se_scan(Fn, Blocks, B, Nb, PcM, Tag) ->
    case (B >= Nb) of
        true -> Fn;
        false ->
            Blk = al_at(Blocks, B),
            Iv = xa_air_blk_insts(Blk),
            Ni = al_len(Iv),
            case ((Ni < 3) orelse al_truthy(xa_r8ml_lh_p(Blk))) of
                true -> xa_r8se_scan(Fn, Blocks, al_wrap((B + 1)), Nb, PcM, Tag);
                false ->
                    I0 = al_at(Iv, 0),
                    I1 = al_at(Iv, 1),
                    D0 = xa_air_inst_dsts(I0),
                    D1 = xa_air_inst_dsts(I1),
                    A0 = xa_air_inst_args(I0),
                    A1 = xa_air_inst_args(I1),
                    Ok0 = ((al_str(xa_air_inst_op(I0)) =:= "l.shr") andalso
                        (al_str(xa_air_inst_op(I1)) =:= "l.and") andalso
                        al_null(xa_air_inst_attrs(I0)) andalso
                        al_null(xa_air_inst_attrs(I1)) andalso
                        (is_list(D0) andalso D0 =/= []) andalso
                        al_null(al_cdr(D0)) andalso
                        (is_list(D1) andalso D1 =/= []) andalso
                        al_null(al_cdr(D1)) andalso
                        (al_str(xa_air_v_param_type(al_car(D0))) =:= "i64") andalso
                        (al_str(xa_air_v_param_type(al_car(D1))) =:= "i64") andalso
                        (xa_air_v_op_tag(al_nth(1, A0)) =:= 'imm-i') andalso
                        (xa_air_v_op_tag(al_nth(0, A1)) =:= var) andalso
                        (xa_air_v_op_arg1(al_nth(0, A1)) =:= xa_air_v_dst_name(al_car(D0))) andalso
                        (xa_air_v_op_tag(al_nth(1, A1)) =:= 'imm-i')),
                    case (not al_truthy(Ok0)) of
                        true -> xa_r8se_scan(Fn, Blocks, al_wrap((B + 1)), Nb, PcM, Tag);
                        false ->
                            Sn = xa_air_v_dst_name(al_car(D0)),
                            An = xa_air_v_dst_name(al_car(D1)),
                            Ubs = case (xa_r8se_uses(Blocks, 0, Nb, Sn, 0) =:= 1) of
                                true -> xa_r8se_use_blks(Blocks, 0, Nb, An, nil);
                                false -> nil
                            end,
                            case ((Ubs =:= nil orelse Ubs =:= []) orelse
                                (xa_list_len(Ubs) > 2) orelse
                                (not al_truthy(xa_r8se_ubs_ok_p(Ubs, B, Blocks, PcM)))) of
                                true -> xa_r8se_scan(Fn, Blocks, al_wrap((B + 1)), Nb, PcM, Tag);
                                false ->
                                    Niv = xa_r8se_rw_insts(Iv, 2, Ni, #{}, nil),
                                    B0 = vec_set(
                                        Blocks,
                                        B,
                                        xa_air_mk_blk(
                                            xa_air_blk_id(Blk),
                                            xa_air_blk_name(Blk),
                                            xa_air_blk_params(Blk),
                                            Niv,
                                            xa_air_blk_term(Blk),
                                            xa_air_blk_attrs(Blk)
                                        )
                                    ),
                                    Sr = xa_r8se_splice_all(Ubs, B0, I0, I1, Sn, An, Tag, xa_air_fn_valtbl(Fn), #{}),
                                    Nfn = xa_air_opt_rebuild_fn(Fn, al_nth(0, Sr)),
                                    xa_r8se_scan(Nfn, xa_air_fn_blocks(Nfn), al_wrap((B + 1)), Nb, PcM, al_nth(1, Sr))
                            end
                    end
            end
    end.

%% Splice `(i0, i1)` into each target block in `ubs`; returns `(list blocks1 next-tag taken1)`.
% local
% -spec xa_r8se_splice_all(any(), list(), any(), any(), any(), any(), integer(), any(), any()) -> any().
xa_r8se_splice_all(Ubs, Blocks, I0, I1, Sn, An, Tag, Vt, Taken) ->
    case (Ubs =:= nil orelse Ubs =:= []) of
        true -> [Blocks, Tag, Taken];
        false ->
            R = xa_r8se_splice_into(Blocks, al_car(Ubs), I0, I1, Sn, An, Tag, Vt, Taken),
            xa_r8se_splice_all(al_cdr(Ubs), al_nth(0, R), I0, I1, Sn, An, al_nth(1, R), Vt, al_nth(2, R))
    end.

%% General-purpose pass sinking unused leading bitfield extracts out of branch headers into exclusive cold children.
xa_air_opt_r8_sink_extract_fn(Fn) ->
    Blocks = xa_air_fn_blocks(Fn),
    Nb = case (is_tuple(Blocks) andalso element(1, Blocks) =:= al_vec) of
        true -> al_len(Blocks);
        false -> 0
    end,
    At = xa_air_fn_attrs(Fn),
    case ((Nb < 4) orelse
        (not al_truthy(xa_air_v_has_attr_p(At, "noguard"))) orelse
        al_truthy(xa_air_v_has_attr_p(At, "opt-size")) orelse
        al_truthy(xa_air_v_has_attr_p(At, "isr")) orelse
        al_truthy(xa_air_opt_has_handler_p(Blocks, 0, Nb))) of
        true -> Fn;
        false ->
            PcM = al_cdr(xa_r8ml_scan_blks(Blocks, 0, Nb, #{}, #{})),
            xa_r8se_scan(Fn, Blocks, 0, Nb, PcM, 0)
    end.

%% True when `blk` is an empty zero-param non-header block whose terminator is `(ret (i K))`, returning `K` or nil.
% local
xa_r8cr_ret_const(Blk) ->
    Iv = xa_air_blk_insts(Blk),
    Tm = xa_air_blk_term(Blk),
    At = xa_air_blk_attrs(Blk),
    case (al_null(xa_air_blk_params(Blk)) andalso
        (case (is_tuple(Iv) andalso element(1, Iv) =:= al_vec) of
            true -> al_len(Iv);
            false -> 0
        end =:= 0) andalso
        (not al_truthy(xa_air_v_has_attr_p(At, "loop-header"))) andalso
        (not al_truthy(xa_air_v_has_attr_p(At, "handler"))) andalso
        (not (Tm =:= nil orelse Tm =:= [])) andalso
        (al_str(xa_air_term_op(Tm)) =:= "ret") andalso
        al_truthy(begin
            As = xa_air_term_args(Tm),
            ((is_list(As) andalso As =/= []) andalso
                al_null(al_cdr(As)) andalso
                al_pairp(al_car(As)) andalso
                (xa_air_v_op_tag(al_car(As)) =:= 'imm-i'))
        end)) of
        true -> xa_air_v_op_arg1(al_car(xa_air_term_args(Tm)));
        false -> nil
    end.

%% Scan `blocks[i..n)` collecting `{const-val -> canonical-bname}`, `{old-bname -> canonical-bname}`,
%% whether any loop header exists, and whether any positive/other return exists.
% local
% -spec xa_r8cr_scan(any(), integer(), integer(), any(), any(), any(), any()) -> any().
xa_r8cr_scan(Blocks, I, N, CanonM, RedirM, HasLh, HasOther) ->
    case (I >= N) of
        true -> [CanonM, RedirM, HasLh, HasOther];
        false ->
            Blk = al_at(Blocks, I),
            At = xa_air_blk_attrs(Blk),
            Lh1 = case HasLh of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    xa_air_v_has_attr_p(At, "loop-header")
            end,
            K = case (I =:= 0) of
                true -> nil;
                false -> xa_r8cr_ret_const(Blk)
            end,
            case (K =:= nil orelse K =:= []) of
                true ->
                    Tm = xa_air_blk_term(Blk),
                    Oth1 = case HasOther of
                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                        _ ->
                            ((not (Tm =:= nil orelse Tm =:= [])) andalso (al_str(xa_air_term_op(Tm)) =:= "ret"))
                    end,
                    xa_r8cr_scan(Blocks, al_wrap((I + 1)), N, CanonM, RedirM, Lh1, Oth1);
                false ->
                    Bn = xa_air_blk_name(Blk),
                    Oth1_1 = case HasOther of AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3; _ -> (K > 0) end,
                    case maps:is_key(K, CanonM) of
                        true ->
                            xa_r8cr_scan(
                                Blocks,
                                al_wrap((I + 1)),
                                N,
                                CanonM,
                                al_put(RedirM, Bn, maps:get(K, CanonM, nil)),
                                Lh1,
                                Oth1_1
                            );
                        false -> xa_r8cr_scan(Blocks, al_wrap((I + 1)), N, al_put(CanonM, K, Bn), RedirM, Lh1, Oth1_1)
                    end
            end
    end.

%% Rewrite `blk-ref` targets (including inside `sw-arm`) in terminator arg list `args` using `redir-m`.
% local
xa_r8cr_rw_args(Args, RedirM, Acc) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> lists:reverse(Acc);
        false ->
            A = al_car(Args),
            Tg = case (is_list(A) andalso A =/= []) of
                true -> xa_air_v_op_tag(A);
                false -> nil
            end,
            xa_r8cr_rw_args(
                al_cdr(Args),
                RedirM,
                al_cons(case ((Tg =:= 'blk-ref') andalso maps:is_key(xa_air_v_op_arg1(A), RedirM)) of
                    true -> ['blk-ref', maps:get(xa_air_v_op_arg1(A), RedirM, nil), xa_air_v_op_arg2(A)];
                    false -> case ((Tg =:= 'sw-arm') andalso
                        al_pairp(al_nth(2, A)) andalso
                        (xa_air_v_op_tag(al_nth(2, A)) =:= 'blk-ref') andalso
                        maps:is_key(xa_air_v_op_arg1(al_nth(2, A)), RedirM)) of
                        true -> [
                            'sw-arm',
                            al_nth(1, A),
                            ['blk-ref', maps:get(xa_air_v_op_arg1(al_nth(2, A)), RedirM, nil), xa_air_v_op_arg2(al_nth(2, A))]
                        ];
                        false -> A
                    end
                end, Acc)
            )
    end.

%% Rewrite terminator `tm` targets via `redir-m`, and mark canonical `<= 0` return blocks `cold` in `cold-m`.
% local
% -spec xa_r8cr_rewrite(any(), integer(), integer(), integer(), any(), any(), any()) -> any().
xa_r8cr_rewrite(Blocks, I, N, Oid, RedirM, ColdM, Acc) ->
    case (I >= N) of
        true -> xa_air_list_to_vec(lists:reverse(Acc));
        false ->
            Blk = al_at(Blocks, I),
            Bn = xa_air_blk_name(Blk),
            case maps:is_key(Bn, RedirM) of
                true -> xa_r8cr_rewrite(Blocks, al_wrap((I + 1)), N, Oid, RedirM, ColdM, Acc);
                false ->
                    Tm = xa_air_blk_term(Blk),
                    Ntm = case (Tm =:= nil orelse Tm =:= []) of
                        true -> Tm;
                        false ->
                            xa_air_mk_term(
                                xa_air_term_op(Tm),
                                xa_r8cr_rw_args(xa_air_term_args(Tm), RedirM, nil),
                                xa_air_term_src(Tm),
                                xa_air_term_attrs(Tm)
                            )
                    end,
                    At = xa_air_blk_attrs(Blk),
                    Nat = case (maps:is_key(Bn, ColdM) andalso (not al_truthy(xa_air_v_has_attr_p(At, "cold")))) of
                        true -> al_cons("cold", At);
                        false -> At
                    end,
                    Nb = xa_air_mk_blk(Oid, Bn, xa_air_blk_params(Blk), xa_air_blk_insts(Blk), Ntm, Nat),
                    xa_r8cr_rewrite(Blocks, al_wrap((I + 1)), N, al_wrap((Oid + 1)), RedirM, ColdM, al_cons(Nb, Acc))
            end
    end.

%% Build `{bname -> t}` of canonical `k <= 0` constant-return blocks to mark cold when `has-other` is true.
% local
xa_r8cr_cold_set(Ks, CanonM, HasOther, M) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> M;
        false ->
            K = al_car(Ks),
            xa_r8cr_cold_set(
                al_cdr(Ks),
                CanonM,
                HasOther,
                case (al_truthy(HasOther) andalso (K =< 0)) of
                    true -> al_put(M, maps:get(K, CanonM, nil), true);
                    false -> M
                end
            )
    end.

%% General-purpose AIR-L pass merging duplicate empty `(ret (i K))` exit blocks and sinking `K <= 0` error returns
%% out of loop bodies into the cold tail of loopy `noguard` functions (eliminates inline error epilogues & trampolines).
xa_air_opt_r8_cold_ret_fn(Fn) ->
    Blocks = xa_air_fn_blocks(Fn),
    Nb = case (is_tuple(Blocks) andalso element(1, Blocks) =:= al_vec) of
        true -> al_len(Blocks);
        false -> 0
    end,
    At = xa_air_fn_attrs(Fn),
    case ((Nb < 6) orelse
        (not al_truthy(xa_air_v_has_attr_p(At, "noguard"))) orelse
        al_truthy(xa_air_v_has_attr_p(At, "isr")) orelse
        al_truthy(xa_air_opt_has_handler_p(Blocks, 0, Nb))) of
        true -> Fn;
        false ->
            Sc = xa_r8cr_scan(Blocks, 0, Nb, #{}, #{}, nil, nil),
            CanonM = al_nth(0, Sc),
            RedirM = al_nth(1, Sc),
            HasLh = al_nth(2, Sc),
            HasOther = al_nth(3, Sc),
            case ((not al_truthy(HasLh)) orelse (al_len(RedirM) < 2)) of
                true -> Fn;
                false ->
                    ColdM = xa_r8cr_cold_set(maps:keys(CanonM), CanonM, HasOther, #{}),
                    Nblks = xa_r8cr_rewrite(Blocks, 0, Nb, 0, RedirM, ColdM, nil),
                    xa_air_opt_rebuild_fn(Fn, Nblks)
            end
    end.

%% True when `args-t` and `args-f` are equal except at one slot where `args-f` has `v-op` and `args-t` has `(var v1)`.
% local
xa_r8ic_args_match(At, Af, VOp, V1, Hits) ->
    case ((At =:= nil orelse At =:= []) andalso (Af =:= nil orelse Af =:= [])) of
        true -> (Hits =:= 1);
        false -> case ((At =:= nil orelse At =:= []) orelse (Af =:= nil orelse Af =:= [])) of
            true -> nil;
            false -> case (al_car(At) =:= al_car(Af)) of
                true -> xa_r8ic_args_match(al_cdr(At), al_cdr(Af), VOp, V1, Hits);
                false -> case ((al_car(Af) =:= VOp) andalso
                    al_pairp(al_car(At)) andalso
                    (xa_air_v_op_tag(al_car(At)) =:= var) andalso
                    (xa_air_v_op_arg1(al_car(At)) =:= V1)) of
                    true -> xa_r8ic_args_match(al_cdr(At), al_cdr(Af), VOp, V1, al_wrap((Hits + 1)));
                    false -> nil
                end
            end
        end
    end.

%% Inspect single-pred empty-param block `inc-blk` for `(= (v1 i64) (l.add v (imm-i 1))); (jump (blk-ref jnm args-t))`.
% local
xa_r8ic_match_arm(IncBlk, Jref) ->
    Iv = xa_air_blk_insts(IncBlk),
    Tm = xa_air_blk_term(IncBlk),
    At = xa_air_blk_attrs(IncBlk),
    case (not (al_null(xa_air_blk_params(IncBlk)) andalso
        (al_len(Iv) =:= 1) andalso
        (not al_truthy(xa_air_v_has_attr_p(At, "loop-header"))) andalso
        (not al_truthy(xa_air_v_has_attr_p(At, "handler"))) andalso
        (not (Tm =:= nil orelse Tm =:= [])) andalso
        (al_str(xa_air_term_op(Tm)) =:= "jump") andalso
        al_truthy(begin
            Tas = xa_air_term_args(Tm),
            ((is_list(Tas) andalso Tas =/= []) andalso
                al_null(al_cdr(Tas)) andalso
                (xa_air_v_op_tag(al_car(Tas)) =:= 'blk-ref') andalso
                (xa_air_v_op_arg1(al_car(Tas)) =:= xa_air_v_op_arg1(Jref)))
        end))) of
        true -> nil;
        false ->
            Ins = al_at(Iv, 0),
            Op = al_str(xa_air_inst_op(Ins)),
            Ds = xa_air_inst_dsts(Ins),
            As = xa_air_inst_args(Ins),
            ArgsT = xa_air_v_op_arg2(al_car(xa_air_term_args(Tm))),
            ArgsF = xa_air_v_op_arg2(Jref),
            case ((Op =:= "l.add") andalso
                (is_list(Ds) andalso Ds =/= []) andalso
                al_null(al_cdr(Ds)) andalso
                (al_str(xa_air_v_param_type(al_car(Ds))) =:= "i64") andalso
                (is_list(As) andalso As =/= []) andalso
                al_pairp(al_cdr(As)) andalso
                al_null(al_cdr(al_cdr(As))) andalso
                al_pairp(al_nth(1, As)) andalso
                (xa_air_v_op_tag(al_nth(1, As)) =:= 'imm-i') andalso
                (xa_air_v_op_arg1(al_nth(1, As)) =:= 1) andalso
                al_truthy(xa_r8ic_args_match(ArgsT, ArgsF, al_nth(0, As), xa_air_v_param_name(al_car(Ds)), 0))) of
                true -> [xa_air_v_param_name(al_car(Ds)), al_nth(0, As), ArgsT];
                false -> nil
            end
    end.

%% Scan blocks rewriting `(br cmp (blk-ref B_inc nil) (blk-ref B_join args-f))` into branchless `l.zext` + `l.add`.
% local
% -spec xa_r8ic_scan(any(), integer(), integer(), any(), any(), any(), any(), integer(), any(), any(), any()) -> any().
xa_r8ic_scan(Blocks, I, N, Bidx, PcM, Vt, DropM, Tag, Taken, Acc, Chg) ->
    case (I >= N) of
        true ->
            case al_truthy(Chg) of
                true -> al_cons(xa_r8ic_prune(lists:reverse(Acc), DropM, 0, nil), true);
                false -> [Blocks]
            end;
        false ->
            Blk = al_at(Blocks, I),
            Bn = xa_air_blk_name(Blk),
            Tm = xa_air_blk_term(Blk),
            case (maps:is_key(Bn, DropM) orelse
                (Tm =:= nil orelse Tm =:= []) orelse
                (not (al_str(xa_air_term_op(Tm)) =:= "br"))) of
                true -> xa_r8ic_scan(Blocks, al_wrap((I + 1)), N, Bidx, PcM, Vt, DropM, Tag, Taken, al_cons(Blk, Acc), Chg);
                false ->
                    Tas = xa_air_term_args(Tm),
                    COp = al_nth(0, Tas),
                    Tref = al_nth(1, Tas),
                    Fref = al_nth(2, Tas),
                    Tnm = xa_air_v_op_arg1(Tref),
                    Tid = case (al_null(xa_air_v_op_arg2(Tref)) andalso
                        maps:is_key(Tnm, PcM) andalso
                        (maps:get(Tnm, PcM, nil) =:= 1) andalso
                        (not (Tnm =:= Bn)) andalso
                        maps:is_key(Tnm, Bidx)) of
                        true -> maps:get(Tnm, Bidx, nil);
                        false -> -1
                    end,
                    M = case (Tid > 0) of
                        true -> xa_r8ic_match_arm(al_at(Blocks, Tid), Fref);
                        false -> nil
                    end,
                    case (M =:= nil orelse M =:= []) of
                        true -> xa_r8ic_scan(Blocks, al_wrap((I + 1)), N, Bidx, PcM, Vt, DropM, Tag, Taken, al_cons(Blk, Acc), Chg);
                        false ->
                            V1 = al_nth(0, M),
                            VOp = al_nth(1, M),
                            ArgsT = al_nth(2, M),
                            Fr = xa_r8_fresh_var("_r8ic_", Tag, Vt, Taken),
                            Vz = al_nth(0, Fr),
                            IZ = xa_air_mk_inst([[Vz, "i64"]], "l.zext", [['imm-type', "i64"], COp], nil, nil, nil),
                            IA = xa_air_mk_inst([[V1, "i64"]], "l.add", [VOp, [var, Vz]], nil, nil, nil),
                            Iv = xa_air_blk_insts(Blk),
                            Niv = xa_air_opt_licm_vec_append(Iv, 0, al_len(Iv), [IZ, IA], nil),
                            Ntm = xa_air_mk_term(
                                "jump",
                                [['blk-ref', xa_air_v_op_arg1(Fref), ArgsT]],
                                xa_air_term_src(Tm),
                                xa_air_term_attrs(Tm)
                            ),
                            Nblk = xa_air_mk_blk(xa_air_blk_id(Blk), Bn, xa_air_blk_params(Blk), Niv, Ntm, xa_air_blk_attrs(Blk)),
                            xa_r8ic_scan(
                                Blocks,
                                al_wrap((I + 1)),
                                N,
                                Bidx,
                                PcM,
                                Vt,
                                al_put(DropM, Tnm, true),
                                al_nth(1, Fr),
                                al_nth(2, Fr),
                                al_cons(Nblk, Acc),
                                true
                            )
                    end
            end
    end.

%% Drop eliminated `B_inc` blocks in `drop-m` and renumber block IDs sequentially.
% local
% -spec xa_r8ic_prune(any(), any(), integer(), any()) -> any().
xa_r8ic_prune(Xs, DropM, Oid, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> xa_air_list_to_vec(lists:reverse(Acc));
        false ->
            B = al_car(Xs),
            case maps:is_key(xa_air_blk_name(B), DropM) of
                true -> xa_r8ic_prune(al_cdr(Xs), DropM, Oid, Acc);
                false ->
                    xa_r8ic_prune(
                        al_cdr(Xs),
                        DropM,
                        al_wrap((Oid + 1)),
                        al_cons(xa_air_mk_blk(
                            Oid,
                            xa_air_blk_name(B),
                            xa_air_blk_params(B),
                            xa_air_blk_insts(B),
                            xa_air_blk_term(B),
                            xa_air_blk_attrs(B)
                        ), Acc)
                    )
            end
    end.

%% General-purpose if-conversion of single-instruction conditional `+1` increments (`if (c) x += 1`) into `l.zext + l.add`.
xa_air_opt_r8_ifconv_inc_fn(Fn) ->
    Blocks = xa_air_fn_blocks(Fn),
    Nb = case (is_tuple(Blocks) andalso element(1, Blocks) =:= al_vec) of
        true -> al_len(Blocks);
        false -> 0
    end,
    Bidx = xa_air_fn_blkidx(Fn),
    At = xa_air_fn_attrs(Fn),
    case ((Nb < 3) orelse
        (Bidx =:= nil orelse Bidx =:= []) orelse
        (not al_truthy(xa_air_v_has_attr_p(At, "noguard"))) orelse
        al_truthy(xa_air_v_has_attr_p(At, "isr")) orelse
        al_truthy(xa_air_opt_has_handler_p(Blocks, 0, Nb))) of
        true -> Fn;
        false ->
            PcM = al_cdr(xa_r8ml_scan_blks(Blocks, 0, Nb, #{}, #{})),
            R = xa_r8ic_scan(Blocks, 0, Nb, Bidx, PcM, xa_air_fn_valtbl(Fn), #{}, 0, #{}, nil, nil),
            case al_truthy(al_cdr(R)) of
                true -> xa_air_opt_rebuild_fn(Fn, al_car(R));
                false -> Fn
            end
    end.

%% Lexicographical `<` on two ASCII identifier strings for canonicalizing commutative sum atoms.
% local
% -spec xa_air_rt_s_str_lt_loop(any(), any(), integer(), integer(), integer()) -> any().
xa_air_rt_s_str_lt_loop(A, B, I, Na, Nb) ->
    case (I >= Na) of
        true -> (Na < Nb);
        false -> case (I >= Nb) of
            true -> nil;
            false -> case (not (al_at(A, I) =:= al_at(B, I))) of
                true -> (al_at(A, I) < al_at(B, I));
                false -> xa_air_rt_s_str_lt_loop(A, B, al_wrap((I + 1)), Na, Nb)
            end
        end
    end.

%% Canonical synthetic DBM atom name `"xa-s-sum|a|b"` (with `a <= b`) representing wrapping 64-bit `(+ a b)`.
xa_air_rt_s_sum_atom(A, B) ->
    case al_truthy(xa_air_rt_s_str_lt_loop(A, B, 0, al_len(A), al_len(B))) of
        true -> ("xa-s-sum|" ++ (A ++ ("|" ++ B)));
        false -> ("xa-s-sum|" ++ (B ++ ("|" ++ A)))
    end.

%% True when DBM atom `s` is a synthetic sum atom `"xa-s-sum|a|b"`.
xa_air_rt_s_sum_atom_p(S) ->
    ((al_len(S) > 10) andalso (al_sub(S, 0, 9) =:= "xa-s-sum|")).

%% Extracts `(a . b)` from synthetic sum atom `"xa-s-sum|a|b"`, or nil if malformed (or containing an extra `'|'`).
xa_air_rt_s_sum_parts(S) ->
    case (not al_truthy(xa_air_rt_s_sum_atom_p(S))) of
        true -> nil;
        false ->
            Bar = xa_air_rt_s_find_bar(S, 9, al_len(S)),
            case ((Bar < 0) orelse (xa_air_rt_s_find_bar(S, al_wrap((Bar + 1)), al_len(S)) >= 0)) of
                true -> nil;
                false -> al_cons(al_sub(S, 9, Bar), al_sub(S, al_wrap((Bar + 1)), al_len(S)))
            end
    end.

%% Finds the first `'|'` (ASCII 124) in `s[i..n)`, or -1.
% local
% -spec xa_air_rt_s_find_bar(any(), integer(), integer()) -> any().
xa_air_rt_s_find_bar(S, I, N) ->
    case (I >= N) of
        true -> -1;
        false -> case (al_at(S, I) =:= 124) of
            true -> I;
            false -> xa_air_rt_s_find_bar(S, al_wrap((I + 1)), N)
        end
    end.

%% True when identifier string `s` contains no `'|'` delimiter (safe for `"xa-s-sum|a|b"` encoding).
% local
xa_air_rt_s_no_bar_p(S) ->
    (xa_air_rt_s_find_bar(S, 0, al_len(S)) < 0).

%% Collects every `"xa-s-sum|a|b"` atom in `atoms` where either `a == nm` or `b == nm`.
xa_air_rt_s_sum_atoms_for(Atoms, Nm, Acc) ->
    case (Atoms =:= nil orelse Atoms =:= []) of
        true -> Acc;
        false ->
            A = al_car(Atoms),
            Ps = xa_air_rt_s_sum_parts(A),
            Hit = ((not (Ps =:= nil orelse Ps =:= [])) andalso ((al_car(Ps) =:= Nm) orelse (al_cdr(Ps) =:= Nm))),
            xa_air_rt_s_sum_atoms_for(
                al_cdr(Atoms),
                Nm,
                case al_truthy(Hit) of
                    true -> al_cons(A, Acc);
                    false -> Acc
                end
            )
    end.

%% Returns true when `(a + b)` is provably nonnegative and free of signed 64-bit overflow under `fs`.
%% Holds either via constant upper bounds `ha + hb <= INT64_MAX`, or via the exact signed nonneg sum theorem:
%% if `0 <= a`, `0 <= b`, and `0 <= (a +_64 b)`, then `a + b <= 2^64 - 2` cannot lie in `[2^63, 2^64 - 2]`, so `a + b <= INT64_MAX`.
xa_air_rt_s_sum_noovf_p(Fs, A, B) ->
    case (not (al_truthy(xa_air_rt_s_no_bar_p(A)) andalso al_truthy(xa_air_rt_s_no_bar_p(B)))) of
        true -> nil;
        false ->
            Z = xa_air_rt_s_zero(),
            La = xa_air_rt_s_bound(Fs, Z, A),
            Lb = xa_air_rt_s_bound(Fs, Z, B),
            case (not ((not (La =:= nil orelse La =:= [])) andalso
                (La =< 0) andalso
                (not (Lb =:= nil orelse Lb =:= [])) andalso
                (Lb =< 0))) of
                true -> nil;
                false ->
                    Ls = xa_air_rt_s_bound(Fs, Z, xa_air_rt_s_sum_atom(A, B)),
                    case ((not (Ls =:= nil orelse Ls =:= [])) andalso (Ls =< 0)) of
                        true -> true;
                        false ->
                            Ha = xa_air_rt_s_bound(Fs, A, Z),
                            Hb = xa_air_rt_s_bound(Fs, B, Z),
                            ((not (Ha =:= nil orelse Ha =:= [])) andalso
                                (not (Hb =:= nil orelse Hb =:= [])) andalso
                                ((Ha + Hb) =< 9223372036854775807))
                    end
            end
    end.

%% Propagates lower-bound facts `other + lo_v <= sum` for every overflow-free `"xa-s-sum|a|b"` mentioning `v`.
xa_air_rt_s_prop_sum_lb(Atoms, V, Fs) ->
    case (Atoms =:= nil orelse Atoms =:= []) of
        true -> Fs;
        false ->
            Sa = al_car(Atoms),
            Ps = xa_air_rt_s_sum_parts(Sa),
            Fs1 = case ((not (Ps =:= nil orelse Ps =:= [])) andalso
                al_truthy(xa_air_rt_s_sum_noovf_p(Fs, al_car(Ps), al_cdr(Ps)))) of
                true ->
                    Z = xa_air_rt_s_zero(),
                    Other = case (al_car(Ps) =:= V) of
                        true -> al_cdr(Ps);
                        false -> al_car(Ps)
                    end,
                    Lv = xa_air_rt_s_bound(Fs, Z, V),
                    case ((not (Lv =:= nil orelse Lv =:= [])) andalso
                        (Lv =< 0) andalso
                        al_truthy(xa_air_rt_s_small_p(Lv))) of
                        true -> xa_air_rt_s_fact_add(Fs, Other, Sa, Lv);
                        false -> Fs
                    end;
                false -> Fs
            end,
            xa_air_rt_s_prop_sum_lb(al_cdr(Atoms), V, Fs1)
    end.

%% When checking slice access at `idx = (+ a k)` (nonneg), checks whether some `"xa-s-sum|a|b"` in `fs` has
%% `k - b <= -w` and `xa-s-sum|a|b <= n` (with overflow-free `a + b`), proving `0 <= a + k <= n - w`.
xa_air_rt_s_sum_inbounds_p(Idx, N, W, Env, Fs) ->
    case (not (al_truthy(xa_air_rt_s_form_p(Idx, 3)) andalso
        (al_car(Idx) =:= '+') andalso
        is_atom(al_nth(1, Idx)) andalso
        is_atom(al_nth(2, Idx)))) of
        true -> nil;
        false ->
            A = al_str(al_nth(1, Idx)),
            B = al_str(al_nth(2, Idx)),
            Z = xa_air_rt_s_zero(),
            case (not ((xa_sb_get_val(A, Env) =:= i64) andalso
                (xa_sb_get_val(B, Env) =:= i64) andalso
                al_truthy(xa_air_rt_s_prove(Fs, Z, A, 0)) andalso
                al_truthy(xa_air_rt_s_prove(Fs, Z, B, 0)))) of
                true -> nil;
                false -> xa_air_rt_s_sum_inb_scan(xa_air_rt_s_atoms(Fs, nil), A, B, N, W, Fs)
            end
    end.

%% Scans DBM atoms for a sum atom sharing one operand with `a + b` whose other operand dominates by at least `w`.
% local
xa_air_rt_s_sum_inb_scan(Atoms, A, B, N, W, Fs) ->
    case (Atoms =:= nil orelse Atoms =:= []) of
        true -> nil;
        false ->
            Sa = al_car(Atoms),
            Ps = xa_air_rt_s_sum_parts(Sa),
            case ((not (Ps =:= nil orelse Ps =:= [])) andalso
                al_truthy(xa_air_rt_s_sum_noovf_p(Fs, al_car(Ps), al_cdr(Ps))) andalso
                al_truthy(xa_air_rt_s_prove(Fs, Sa, N, 0)) andalso
                (((al_car(Ps) =:= A) andalso al_truthy(xa_air_rt_s_prove(Fs, B, al_cdr(Ps), (0 - W)))) orelse
                    ((al_cdr(Ps) =:= A) andalso al_truthy(xa_air_rt_s_prove(Fs, B, al_car(Ps), (0 - W)))) orelse
                    ((al_car(Ps) =:= B) andalso al_truthy(xa_air_rt_s_prove(Fs, A, al_cdr(Ps), (0 - W)))) orelse
                    ((al_cdr(Ps) =:= B) andalso al_truthy(xa_air_rt_s_prove(Fs, A, al_car(Ps), (0 - W)))))) of
                true -> true;
                false -> xa_air_rt_s_sum_inb_scan(al_cdr(Atoms), A, B, N, W, Fs)
            end
    end.

%% Matches `(+ s1 s2)` where both operands are pipe-free i64 locals in `env`, returning `(sum-atom . 0)` or nil.
xa_air_rt_s_lin_sum_atom(X, Env) ->
    case (al_truthy(xa_air_rt_s_form_p(X, 3)) andalso
        (al_car(X) =:= '+') andalso
        is_atom(al_nth(1, X)) andalso
        is_atom(al_nth(2, X))) of
        true ->
            A = al_str(al_nth(1, X)),
            B = al_str(al_nth(2, X)),
            Ea = xa_sb_get(A, Env),
            Eb = xa_sb_get(B, Env),
            case ((not (Ea =:= nil orelse Ea =:= [])) andalso
                (al_cdr(Ea) =:= i64) andalso
                (not (Eb =:= nil orelse Eb =:= [])) andalso
                (al_cdr(Eb) =:= i64) andalso
                al_truthy(xa_air_rt_s_no_bar_p(A)) andalso
                al_truthy(xa_air_rt_s_no_bar_p(B)) andalso
                al_truthy(xa_air_rt_s_rel_p(A, Env)) andalso
                al_truthy(xa_air_rt_s_rel_p(B, Env))) of
                true -> al_cons(xa_air_rt_s_sum_atom(A, B), 0);
                false -> nil
            end;
        false -> nil
    end.

%% Propagates sum lower-bound relations for one operand atom `v` (either a local or a `"xa-s-sum|a|b"` atom).
% local
xa_air_rt_s_post_cmp_one(L, Fs) ->
    case (L =:= nil orelse L =:= []) of
        true -> Fs;
        false ->
            A = al_car(L),
            Ps = xa_air_rt_s_sum_parts(A),
            case (not (Ps =:= nil orelse Ps =:= [])) of
                true -> xa_air_rt_s_prop_sum_lb([A], al_cdr(Ps), xa_air_rt_s_prop_sum_lb([A], al_car(Ps), Fs));
                false -> case (not (A =:= xa_air_rt_s_zero())) of
                    true -> Sas = xa_air_rt_s_sum_atoms_for(xa_air_rt_s_atoms(Fs, nil), A, nil),
                    case (Sas =:= nil orelse Sas =:= []) of
                        true -> Fs;
                        false -> xa_air_rt_s_prop_sum_lb(Sas, A, Fs)
                    end;
                    false -> Fs
                end
            end
    end.

%% Propagates overflow-free sum lower-bound facts after comparison facts on `(la, lb)` are recorded in `fs`.
xa_air_rt_s_post_cmp_sums(La, Lb, Fs) ->
    xa_air_rt_s_post_cmp_one(Lb, xa_air_rt_s_post_cmp_one(La, Fs)).

%% Eliminates every `"xa-s-sum|..."` atom mentioning `x` from `fs` before `x` is overwritten or shifted.
xa_air_rt_s_elim_sums(Fs, X) ->
    Sas = xa_air_rt_s_sum_atoms_for(xa_air_rt_s_atoms(Fs, nil), X, nil),
    case (Sas =:= nil orelse Sas =:= []) of
        true -> Fs;
        false -> xa_air_rt_s_elim_ones(Fs, Sas)
    end.

%% True when synthetic sum atom `a` mentions local name `x` as either addend.
xa_air_rt_s_sum_has_p(A, X) ->
    Ps = xa_air_rt_s_sum_parts(A),
    ((not (Ps =:= nil orelse Ps =:= [])) andalso ((al_car(Ps) =:= X) orelse (al_cdr(Ps) =:= X))).

%% True when `e` is `(+ sym K)` or `(+ K sym)` with small integer literal `K` and `(str sym) == nm`, returning `K` or nil.
% local
xa_air_rt_s_match_sym_add(E, Nm) ->
    case (al_truthy(xa_air_rt_s_form_p(E, 3)) andalso (al_car(E) =:= '+')) of
        true ->
            case (is_atom(al_nth(1, E)) andalso
                (al_str(al_nth(1, E)) =:= Nm) andalso
                is_number(al_nth(2, E)) andalso
                (not is_float(al_nth(2, E))) andalso
                al_truthy(xa_air_rt_s_small_p(al_nth(2, E)))) of
                true -> al_nth(2, E);
                false -> case (is_atom(al_nth(2, E)) andalso
                    (al_str(al_nth(2, E)) =:= Nm) andalso
                    is_number(al_nth(1, E)) andalso
                    (not is_float(al_nth(1, E))) andalso
                    al_truthy(xa_air_rt_s_small_p(al_nth(1, E)))) of
                    true -> al_nth(1, E);
                    false -> nil
                end
            end;
        false -> nil
    end.

%% True when any `let` binding in `bs` shadows one of the tracked local names `a`, `b`, `c`, `sn`, or `bnd`.
% local
xa_air_rt_s_sum3_binds_any(Bs, A, B, C, Sn, Bnd) ->
    case (Bs =:= nil orelse Bs =:= []) of
        true -> nil;
        false -> case (al_pairp(al_car(Bs)) andalso
            is_atom(al_car(al_car(Bs))) andalso
            al_truthy(begin
                Nm = al_str(al_car(al_car(Bs))),
                ((Nm =:= A) orelse
                    (Nm =:= B) orelse
                    (Nm =:= C) orelse
                    (Nm =:= Bnd) orelse
                    ((not (Sn =:= nil orelse Sn =:= [])) andalso (Nm =:= Sn)))
            end)) of
            true -> true;
            false -> xa_air_rt_s_sum3_binds_any(al_cdr(Bs), A, B, C, Sn, Bnd)
        end
    end.

%% True when `cond` proves `(< c E)` (either directly `(< c E)` or `(and (< c E) ...)`), returning atom name of `E` or nil.
% local
xa_air_rt_s_sum3_lt_bound(CondE, C) ->
    case (al_truthy(xa_air_rt_s_form_p(CondE, 3)) andalso
        (al_car(CondE) =:= '<') andalso
        is_atom(al_nth(1, CondE)) andalso
        (al_str(al_nth(1, CondE)) =:= C) andalso
        is_atom(al_nth(2, CondE))) of
        true -> al_str(al_nth(2, CondE));
        false -> case ((is_list(CondE) andalso CondE =/= []) andalso
            (al_car(CondE) =:= 'and') andalso
            al_pairp(al_cdr(CondE))) of
            true -> xa_air_rt_s_sum3_lt_bound(al_nth(1, CondE), C);
            false -> nil
        end
    end.

%% Extract `(c . bnd)` from `(< c bnd)` or `(and (< c bnd) ...)`, or nil.
% local
xa_air_rt_s_sum3_lt_pair(CondE) ->
    case (al_truthy(xa_air_rt_s_form_p(CondE, 3)) andalso
        (al_car(CondE) =:= '<') andalso
        is_atom(al_nth(1, CondE)) andalso
        is_atom(al_nth(2, CondE))) of
        true -> al_cons(al_str(al_nth(1, CondE)), al_str(al_nth(2, CondE)));
        false -> case ((is_list(CondE) andalso CondE =/= []) andalso
            (al_car(CondE) =:= 'and') andalso
            al_pairp(al_cdr(CondE))) of
            true -> xa_air_rt_s_sum3_lt_pair(al_nth(1, CondE));
            false -> nil
        end
    end.

%% True when inner `while` body is strictly a single `(set! c (+ c 1))` statement (cannot overshoot `bnd`).
% local
xa_air_rt_s_sum3_inner_ok(Xs, C) ->
    case (is_list(Xs) andalso Xs =/= []) of
        true ->
            case al_null(al_cdr(Xs)) of
                true ->
                    case al_truthy(xa_air_rt_s_form_p(al_car(Xs), 3)) of
                        true ->
                            ((al_car(al_car(Xs)) =:= 'set!') andalso
                                is_atom(al_nth(1, al_car(Xs))) andalso
                                (al_str(al_nth(1, al_car(Xs))) =:= C) andalso
                                (xa_air_rt_s_match_sym_add(al_nth(2, al_car(Xs)), C) =:= 1));
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Abstract-step `(a + b) - c` invariant state `st = (delta . (sn . cstep))` across statement list `xs`.
% local
xa_air_rt_s_sum3_stmts(Xs, A, B, C, Bnd, St) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse (St =:= exit) orelse (St =:= bad)) of
        true -> St;
        false -> xa_air_rt_s_sum3_stmts(
            al_cdr(Xs),
            A,
            B,
            C,
            Bnd,
            xa_air_rt_s_sum3_stmt(al_car(Xs), A, B, C, Bnd, St)
        )
    end.

%% Handle `(set! v e)` for `xa-air-rt-s-sum3-stmt` (tracks exact mod-2^64 `(a + b) - c` offset and non-wrap `cstep`).
% local
xa_air_rt_s_sum3_set(V, E, A, B, C, St) ->
    Vn = al_str(V),
    D = al_car(St),
    Sn = al_car(al_cdr(St)),
    Cs = al_cdr(al_cdr(St)),
    case (Vn =:= C) of
        true -> K = xa_air_rt_s_match_sym_add(E, C),
        case (not ((K =:= 1) andalso (Cs =:= 0))) of
            true -> bad;
            false -> case (is_number(D) andalso (not (Sn =:= nil orelse Sn =:= [])) andalso (D =:= 0)) of
                true -> [snap | al_cons(Sn, 1)];
                false -> case is_number(D) of
                    true -> [(D - 1) | al_cons(nil, 1)];
                    false -> bad
                end
            end
        end;
        false -> case (Vn =:= B) of
            true -> case ((E =:= 0) andalso is_number(D)) of
                true -> [b0 | al_cons(Sn, Cs)];
                false -> case (is_number(D) andalso
                    al_truthy(begin
                        K_1 = xa_air_rt_s_match_sym_add(E, B),
                        ((not (K_1 =:= nil orelse K_1 =:= [])) andalso (K_1 >= 0))
                    end)) of
                    true -> [(D + xa_air_rt_s_match_sym_add(E, B)) | al_cons(Sn, Cs)];
                    false -> case ((D =:= snap) andalso
                        (not (Sn =:= nil orelse Sn =:= [])) andalso
                        al_truthy(xa_air_rt_s_form_p(E, 3)) andalso
                        (al_car(E) =:= '+') andalso
                        is_atom(al_nth(1, E)) andalso
                        (al_str(al_nth(1, E)) =:= B) andalso
                        al_truthy(xa_air_rt_s_form_p(al_nth(2, E), 3)) andalso
                        (al_car(al_nth(2, E)) =:= '-') andalso
                        is_atom(al_nth(1, al_nth(2, E))) andalso
                        (al_str(al_nth(1, al_nth(2, E))) =:= C) andalso
                        is_atom(al_nth(2, al_nth(2, E))) andalso
                        (al_str(al_nth(2, al_nth(2, E))) =:= Sn)) of
                        true -> [0 | al_cons(nil, Cs)];
                        false -> bad
                    end
                end
            end;
            false -> case (Vn =:= A) of
                true -> K_2 = xa_air_rt_s_match_sym_add(E, C),
                case ((D =:= b0) andalso (not (K_2 =:= nil orelse K_2 =:= [])) andalso (K_2 >= 0)) of
                    true -> [K_2 | al_cons(nil, Cs)];
                    false -> bad
                end;
                false -> case ((not (Sn =:= nil orelse Sn =:= [])) andalso (Vn =:= Sn)) of
                    true -> case is_number(D) of
                        true -> [D | al_cons(nil, Cs)];
                        false -> bad
                    end;
                    false -> St
                end
            end
        end
    end.

%% Abstract-step `(a + b) - c` across one Typed Alien-S statement.
% local
xa_air_rt_s_sum3_stmt(S, A, B, C, Bnd, St) ->
    case (not ((is_list(S) andalso S =/= []) andalso al_truthy(xa_air_proper_list_p(S)))) of
        true -> bad;
        false ->
            Op = al_car(S),
            N = xa_list_len(S),
            D = al_car(St),
            Sn = al_car(al_cdr(St)),
            Cs = al_cdr(al_cdr(St)),
            case (Op =:= return) of
                true -> exit;
                false -> case (Op =:= break) of
                    true -> case (D =:= 0) of
                        true -> exit;
                        false -> bad
                    end;
                    false -> case (Op =:= progn) of
                        true -> xa_air_rt_s_sum3_stmts(al_cdr(S), A, B, C, Bnd, St);
                        false -> case ((Op =:= 'if') andalso ((N =:= 3) orelse (N =:= 4))) of
                            true -> Rt = xa_air_rt_s_sum3_stmts([al_nth(2, S)], A, B, C, Bnd, St),
                            Re = case (N =:= 4) of
                                true -> xa_air_rt_s_sum3_stmts([al_nth(3, S)], A, B, C, Bnd, St);
                                false -> St
                            end,
                            case (Rt =:= bad) of
                                true -> bad;
                                false -> case (Re =:= bad) of
                                    true -> bad;
                                    false -> case (Rt =:= exit) of
                                        true -> Re;
                                        false -> case (Re =:= exit) of
                                            true -> Rt;
                                            false -> case ((is_list(Rt) andalso Rt =/= []) andalso
                                                (is_list(Re) andalso Re =/= []) andalso
                                                (al_car(Rt) =:= al_car(Re)) andalso
                                                (al_car(al_cdr(Rt)) =:= al_car(al_cdr(Re)))) of
                                                true -> [al_car(Rt) | al_cons(al_car(al_cdr(Rt)), case (al_cdr(al_cdr(Rt)) > al_cdr(al_cdr(Re))) of
    true -> al_cdr(al_cdr(Rt));
    false -> al_cdr(al_cdr(Re))
end)];
                                                false -> bad
                                            end
                                        end
                                    end
                                end
                            end;
                            false -> case (((Op =:= 'let') orelse (Op =:= 'let*')) andalso
                                (N >= 3) andalso
                                al_truthy(xa_air_proper_list_p(al_nth(1, S)))) of
                                true -> Bs = al_nth(1, S),
                                case al_truthy(xa_air_rt_s_sum3_binds_any(Bs, A, B, C, Sn, Bnd)) of
                                    true -> bad;
                                    false -> case ((xa_list_len(Bs) =:= 1) andalso
                                        al_truthy(xa_air_rt_s_form_p(al_car(Bs), 3)) andalso
                                        is_atom(al_car(al_car(Bs))) andalso
                                        is_atom(al_nth(2, al_car(Bs))) andalso
                                        (al_str(al_nth(2, al_car(Bs))) =:= C) andalso
                                        (D =:= 0)) of
                                        true -> R = xa_air_rt_s_sum3_stmts(
                                            al_cdr(al_cdr(S)),
                                            A,
                                            B,
                                            C,
                                            Bnd,
                                            [0 | al_cons(al_str(al_car(al_car(Bs))), Cs)]
                                        ),
                                        case ((is_list(R) andalso R =/= []) andalso is_number(al_car(R))) of
                                            true -> [al_car(R) | al_cons(nil, al_cdr(al_cdr(R)))];
                                            false -> case (R =:= exit) of
                                                true -> exit;
                                                false -> bad
                                            end
                                        end;
                                        false -> xa_air_rt_s_sum3_stmts(al_cdr(al_cdr(S)), A, B, C, Bnd, St)
                                    end
                                end;
                                false -> case ((Op =:= while) andalso (N >= 3)) of
                                    true -> case ((not (Sn =:= nil orelse Sn =:= [])) andalso
                                        ((D =:= 0) orelse (D =:= snap)) andalso
                                        (xa_air_rt_s_sum3_lt_bound(al_nth(1, S), C) =:= Bnd) andalso
                                        al_truthy(xa_air_rt_s_sum3_inner_ok(al_cdr(al_cdr(S)), C))) of
                                        true -> [snap | al_cons(Sn, 1)];
                                        false -> bad
                                    end;
                                    false -> case ((Op =:= 'set!') andalso (N =:= 3) andalso is_atom(al_nth(1, S))) of
                                        true -> xa_air_rt_s_sum3_set(al_nth(1, S), al_nth(2, S), A, B, C, St);
                                        false -> case al_truthy(xa_air_rt_in_list_p(Op, ['put!', 'put-u16!', 'put-u32!', 'put-u64!', 'field-put!'])) of
                                            true -> St;
                                            false -> bad
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Collect candidate `(a b c)` triples from `assigned` where entry facts prove `0 <= a`, `a == c`, and `b == 0`.
% local
xa_air_rt_s_sum3_cands_c(Cs, A, B, Fs, Acc) ->
    case (Cs =:= nil orelse Cs =:= []) of
        true -> Acc;
        false ->
            C = al_car(Cs),
            xa_air_rt_s_sum3_cands_c(
                al_cdr(Cs),
                A,
                B,
                Fs,
                case ((not (C =:= A)) andalso
                    (not (C =:= B)) andalso
                    al_truthy(xa_air_rt_s_prove(Fs, A, C, 0)) andalso
                    al_truthy(xa_air_rt_s_prove(Fs, C, A, 0))) of
                    true -> al_cons([A, B, C], Acc);
                    false -> Acc
                end
            )
    end.

%% Inner loop over `b` (`b == 0`) for `xa-air-rt-s-sum3-cands`.
% local
xa_air_rt_s_sum3_cands_b(Bs, A, Assigned, Fs, Acc) ->
    case (Bs =:= nil orelse Bs =:= []) of
        true -> Acc;
        false ->
            B = al_car(Bs),
            Z = xa_air_rt_s_zero(),
            xa_air_rt_s_sum3_cands_b(
                al_cdr(Bs),
                A,
                Assigned,
                Fs,
                case ((not (B =:= A)) andalso
                    al_truthy(xa_air_rt_s_prove(Fs, Z, B, 0)) andalso
                    al_truthy(xa_air_rt_s_prove(Fs, B, Z, 0))) of
                    true -> xa_air_rt_s_sum3_cands_c(Assigned, A, B, Fs, Acc);
                    false -> Acc
                end
            )
    end.

%% Outer loop over `a` (`0 <= a`) collecting `(a b c)` triples for exact sum-invariant verification.
% local
xa_air_rt_s_sum3_cands(As, Assigned, Fs, Acc) ->
    case (As =:= nil orelse As =:= []) of
        true -> Acc;
        false ->
            A = al_car(As),
            Z = xa_air_rt_s_zero(),
            xa_air_rt_s_sum3_cands(
                al_cdr(As),
                Assigned,
                Fs,
                case al_truthy(xa_air_rt_s_prove(Fs, Z, A, 0)) of
                    true -> xa_air_rt_s_sum3_cands_b(Assigned, A, Assigned, Fs, Acc);
                    false -> Acc
                end
            )
    end.

%% Verify each `(a b c)` triple over `(while cond body)` (requiring loop-invariant `bnd`) and inject `0 <= b`, `c <= bnd`, `xa-s-sum|a|b == c`.
% local
xa_air_rt_s_sum3_check(Triples, CondE, Body, Assigned, EntryFs, OutFs) ->
    case (Triples =:= nil orelse Triples =:= []) of
        true -> OutFs;
        false ->
            T0 = al_car(Triples),
            A = al_nth(0, T0),
            B = al_nth(1, T0),
            C = al_nth(2, T0),
            Z = xa_air_rt_s_zero(),
            Bnd = xa_air_rt_s_sum3_lt_bound(CondE, C),
            Ok = case (not (Bnd =:= nil orelse Bnd =:= [])) of
                true ->
                    case al_truthy(xa_air_rt_s_no_bar_p(A)) of
                        true ->
                            case al_truthy(xa_air_rt_s_no_bar_p(B)) of
                                true ->
                                    case (not al_truthy(xa_air_rt_in_list_p(Bnd, Assigned))) of
                                        true ->
                                            case al_truthy(xa_air_rt_s_prove(EntryFs, C, Bnd, 0)) of
                                                true ->
                                                    case al_truthy(xa_air_rt_s_prove(OutFs, Z, A, 0)) of
                                                        true ->
                                                            case al_truthy(xa_air_rt_s_prove(OutFs, Z, C, 0)) of
                                                                true ->
                                                                    begin
                                                                        R = xa_air_rt_s_sum3_stmts(Body, A, B, C, Bnd, [0 | al_cons(nil, 0)]),
                                                                        ((R =:= exit) orelse ((is_list(R) andalso R =/= []) andalso (al_car(R) =:= 0)))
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
            Nfs = case al_truthy(Ok) of
                true ->
                    Sa = xa_air_rt_s_sum_atom(A, B),
                    F1 = xa_air_rt_s_fact_add(OutFs, Z, B, 0),
                    F2 = xa_air_rt_s_fact_add(F1, C, Bnd, 0),
                    F3 = xa_air_rt_s_fact_add(F2, Sa, C, 0),
                    xa_air_rt_s_fact_add(F3, C, Sa, 0);
                false -> OutFs
            end,
            xa_air_rt_s_sum3_check(al_cdr(Triples), CondE, Body, Assigned, EntryFs, Nfs)
    end.

%% Entry point called on loop exit: proves `a + b == c` triples across `(while cond body)` and seeds `xa-s-sum|a|b == c`.
xa_air_rt_s_sum3_after_while(CondE, Body, Assigned, EntryFs, OutFs) ->
    case (xa_list_len(Assigned) < 3) of
        true -> OutFs;
        false ->
            Ts = xa_air_rt_s_sum3_cands(Assigned, Assigned, EntryFs, nil),
            case (Ts =:= nil orelse Ts =:= []) of
                true -> OutFs;
                false -> xa_air_rt_s_sum3_check(Ts, CondE, Body, Assigned, EntryFs, OutFs)
            end
    end.

%% True when disjunction `g` holds on the zero-trip state (some disjunct is `(= v K)` where `entry-fs` proves `v == K`).
% local
xa_air_rt_s_ztw_match(G, EntryFs) ->
    Z = xa_air_rt_s_zero(),
    case (al_truthy(xa_air_rt_s_form_p(G, 3)) andalso
        (al_car(G) =:= '=') andalso
        is_atom(al_nth(1, G)) andalso
        is_number(al_nth(2, G)) andalso
        (not is_float(al_nth(2, G))) andalso
        al_truthy(xa_air_rt_s_small_p(al_nth(2, G)))) of
        true -> V = al_str(al_nth(1, G)),
        K = al_nth(2, G),
        case al_truthy(xa_air_rt_s_prove(EntryFs, V, Z, K)) of
            true ->
                xa_air_rt_s_prove(EntryFs, Z, V, (0 - K));
            false -> nil
        end;
        false -> case ((is_list(G) andalso G =/= []) andalso (al_car(G) =:= 'or')) of
            true -> xa_air_rt_s_ztw_any(al_cdr(G), EntryFs);
            false -> nil
        end
    end.

%% Scan disjuncts of `(or ...)` for `xa-air-rt-s-ztw-match`.
% local
xa_air_rt_s_ztw_any(Xs, EntryFs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case al_truthy(xa_air_rt_s_ztw_match(al_car(Xs), EntryFs)) of
            true -> true;
            false -> xa_air_rt_s_ztw_any(al_cdr(Xs), EntryFs)
        end
    end.

%% True when DBM atom `a` (including synthetic `"xa-s-sum|x|y"` sum atoms) has no component in `assigned`.
% local
xa_air_rt_s_atom_inv_p(A, Assigned) ->
    case al_truthy(xa_air_rt_in_list_p(A, Assigned)) of
        true -> nil;
        false ->
            Ps = xa_air_rt_s_sum_parts(A),
            case (Ps =:= nil orelse Ps =:= []) of
                true -> true;
                false ->
                    ((not al_truthy(xa_air_rt_in_list_p(al_car(Ps), Assigned))) andalso
                        (not al_truthy(xa_air_rt_in_list_p(al_cdr(Ps), Assigned))))
            end
    end.

%% Add `iv <= bnd - 1` for every loop-invariant atom `iv` that equaled `c` on loop entry.
% local
xa_air_rt_s_ztw_add_inv(Atoms, C, Bnd, Assigned, EntryFs, Fs) ->
    case (Atoms =:= nil orelse Atoms =:= []) of
        true -> Fs;
        false ->
            A = al_car(Atoms),
            Ok = case (not (A =:= C)) of
                true ->
                    case (not (A =:= Bnd)) of
                        true ->
                            case al_truthy(xa_air_rt_s_atom_inv_p(A, Assigned)) of
                                true ->
                                    case al_truthy(xa_air_rt_s_prove(EntryFs, A, C, 0)) of
                                        true ->
                                            xa_air_rt_s_prove(EntryFs, C, A, 0);
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end,
            xa_air_rt_s_ztw_add_inv(
                al_cdr(Atoms),
                C,
                Bnd,
                Assigned,
                EntryFs,
                case al_truthy(Ok) of
                    true -> xa_air_rt_s_fact_add(Fs, A, Bnd, -1);
                    false -> Fs
                end
            )
    end.

%% Re-propagate lower bounds for any `"xa-s-sum|x|y"` atom in `fs` whose non-overflow proof just became true.
% local
xa_air_rt_s_sum_revive(Atoms, Fs) ->
    case (Atoms =:= nil orelse Atoms =:= []) of
        true -> Fs;
        false ->
            A = al_car(Atoms),
            Ps = xa_air_rt_s_sum_parts(A),
            xa_air_rt_s_sum_revive(
                al_cdr(Atoms),
                case (Ps =:= nil orelse Ps =:= []) of
                    true -> Fs;
                    false -> xa_air_rt_s_prop_sum_lb([A], al_cdr(Ps), xa_air_rt_s_prop_sum_lb([A], al_car(Ps), Fs))
                end
            )
    end.

%% Zero-Trip Witness: when `(while (< c bnd) body)` (with loop-invariant `bnd`) is followed by `(if g (return ...))`
%% that exits on the zero-trip state (`v == K` from `entry-fs`), the continuation ran >= 1 trip (`c_entry < bnd`, `1 <= bnd`).
xa_air_rt_s_while_nonzero_trip(Wh, IfSt, EntryFs, Fs2) ->
    case (not ((is_list(Wh) andalso Wh =/= []) andalso
        (al_car(Wh) =:= while) andalso
        al_pairp(al_cdr(Wh)) andalso
        al_truthy(xa_air_rt_s_form_p(IfSt, 3)) andalso
        (al_car(IfSt) =:= 'if') andalso
        al_pairp(al_nth(2, IfSt)) andalso
        (al_car(al_nth(2, IfSt)) =:= return) andalso
        al_truthy(xa_air_rt_s_ztw_match(al_nth(1, IfSt), EntryFs)))) of
        true -> Fs2;
        false ->
            Lp = xa_air_rt_s_sum3_lt_pair(al_nth(1, Wh)),
            case (Lp =:= nil orelse Lp =:= []) of
                true -> Fs2;
                false ->
                    C = al_car(Lp),
                    Bnd = al_cdr(Lp),
                    Z = xa_air_rt_s_zero(),
                    case (not al_truthy(xa_air_rt_s_prove(EntryFs, Z, C, 0))) of
                        true -> Fs2;
                        false ->
                            Assigned = xa_air_rt_s_assigned(al_cdr(al_cdr(Wh)), nil),
                            case al_truthy(xa_air_rt_in_list_p(Bnd, Assigned)) of
                                true -> Fs2;
                                false ->
                                    F1 = xa_air_rt_s_fact_add(Fs2, Z, Bnd, -1),
                                    F2 = xa_air_rt_s_ztw_add_inv(xa_air_rt_s_atoms(EntryFs, nil), C, Bnd, Assigned, EntryFs, F1),
                                    F3 = xa_air_rt_s_sum_revive(xa_air_rt_s_atoms(F2, nil), F2),
                                    Efs1 = xa_air_rt_s_fact_add(EntryFs, C, Bnd, -1),
                                    xa_air_rt_s_sum3_after_while(al_nth(1, Wh), al_cdr(al_cdr(Wh)), Assigned, Efs1, F3)
                            end
                    end
            end
    end.

%% True when any instruction in `is[i..n)` is a region, catch, or `h.case` op (disables trap dedup).
% local
% -spec xa_air_dt_unsafe_insts_p(any(), integer(), integer()) -> any().
xa_air_dt_unsafe_insts_p(Is, I, N) ->
    case (I >= N) of
        true -> nil;
        false ->
            Op = al_str(xa_air_inst_op(al_at(Is, I))),
            case ((Op =:= "h.arena.enter") orelse
                (Op =:= "h.arena.exit") orelse
                (Op =:= "h.catch.enter") orelse
                (Op =:= "h.catch.exit") orelse
                (Op =:= "h.case")) of
                true -> true;
                false -> xa_air_dt_unsafe_insts_p(Is, al_wrap((I + 1)), N)
            end
    end.

%% True when function blocks `blks[bi..nb)` contain handlers, regions, or `h.case` (disables trap block dedup).
% -spec xa_air_dt_unsafe_p(any(), integer(), integer()) -> any().
xa_air_dt_unsafe_p(Blks, Bi, Nb) ->
    case (Bi >= Nb) of
        true -> nil;
        false ->
            B = al_at(Blks, Bi),
            Is = xa_air_blk_insts(B),
            case (al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(B), "handler")) orelse
                ((is_tuple(Is) andalso element(1, Is) =:= al_vec) andalso
                    al_truthy(xa_air_dt_unsafe_insts_p(Is, 0, al_len(Is))))) of
                true -> true;
                false -> xa_air_dt_unsafe_p(Blks, al_wrap((Bi + 1)), Nb)
            end
    end.

%% Canonical signature key for a pure cold trap block `b` (0-param trap/unreachable/const-user-err, or 1-val-param i64 trap).
% local
xa_air_dt_blk_key(B) ->
    Ps = xa_air_blk_params(B),
    Is = xa_air_blk_insts(B),
    Ni = case (is_tuple(Is) andalso element(1, Is) =:= al_vec) of
        true -> al_len(Is);
        false -> 0
    end,
    Tm = xa_air_blk_term(B),
    case (Tm =:= nil orelse Tm =:= []) of
        true -> nil;
        false ->
            Top = al_str(xa_air_term_op(Tm)),
            Ta = xa_air_term_args(Tm),
            case (Ps =:= nil orelse Ps =:= []) of
                true -> case ((Ni =:= 0) andalso (Top =:= "unreachable")) of
                    true -> "unr";
                    false -> case ((Ni =:= 0) andalso
                        (Top =:= "trap") andalso
                        (xa_list_len(Ta) =:= 1) andalso
                        (xa_air_v_op_tag(al_car(Ta)) =:= 'imm-sym')) of
                        true -> ("t0:" ++ al_str(xa_air_v_op_arg1(al_car(Ta))));
                        false -> case ((Ni =:= 0) andalso
                            (Top =:= "trap") andalso
                            (xa_list_len(Ta) =:= 2) andalso
                            (xa_air_v_op_tag(al_car(Ta)) =:= 'imm-sym') andalso
                            (al_str(xa_air_v_op_arg1(al_car(Ta))) =:= "user") andalso
                            (xa_air_v_op_tag(al_nth(1, Ta)) =:= 'imm-data')) of
                            true -> ("u1:" ++ al_str(xa_air_v_op_arg1(al_nth(1, Ta))));
                            false -> case ((Ni =:= 1) andalso
                                (Top =:= "trap") andalso
                                (xa_list_len(Ta) =:= 2) andalso
                                (xa_air_v_op_tag(al_car(Ta)) =:= 'imm-sym') andalso
                                (al_str(xa_air_v_op_arg1(al_car(Ta))) =:= "user") andalso
                                (xa_air_v_op_tag(al_nth(1, Ta)) =:= var)) of
                                true -> I0 = al_at(Is, 0),
                                Ds = xa_air_inst_dsts(I0),
                                Ia = xa_air_inst_args(I0),
                                case ((al_str(xa_air_inst_op(I0)) =:= "h.const") andalso
                                    (is_list(Ds) andalso Ds =/= []) andalso
                                    al_null(al_cdr(Ds)) andalso
                                    (al_nth(0, al_car(Ds)) =:= xa_air_v_op_arg1(al_nth(1, Ta))) andalso
                                    (xa_list_len(Ia) =:= 1) andalso
                                    (xa_air_v_op_tag(al_car(Ia)) =:= 'imm-data')) of
                                    true -> ("u1:" ++ al_str(xa_air_v_op_arg1(al_car(Ia))));
                                    false -> nil
                                end;
                                false -> nil
                            end
                        end
                    end
                end;
                false -> case ((is_list(Ps) andalso Ps =/= []) andalso
                    al_null(al_cdr(Ps)) andalso
                    (al_str(al_nth(1, al_car(Ps))) =:= "val") andalso
                    al_null(xa_air_v_param_facts(al_car(Ps))) andalso
                    (Ni =:= 0) andalso
                    (Top =:= "trap") andalso
                    (xa_list_len(Ta) =:= 2) andalso
                    (xa_air_v_op_tag(al_car(Ta)) =:= 'imm-sym') andalso
                    (al_str(xa_air_v_op_arg1(al_car(Ta))) =:= "i64") andalso
                    (xa_air_v_op_tag(al_nth(1, Ta)) =:= var) andalso
                    (xa_air_v_op_arg1(al_nth(1, Ta)) =:= al_nth(0, al_car(Ps)))) of
                    true -> "i64p";
                    false -> nil
                end
            end
    end.

%% Build redirect map `dup-bname -> canon-bname` scanning `blks` backward so highest-index cold copy stays canonical.
% local
% -spec xa_air_dt_scan(any(), integer(), any(), any()) -> any().
xa_air_dt_scan(Blks, Bi, Seen, Redir) ->
    case (Bi =< 0) of
        true -> Redir;
        false ->
            B = al_at(Blks, Bi),
            K = xa_air_dt_blk_key(B),
            case (K =:= nil orelse K =:= []) of
                true -> xa_air_dt_scan(Blks, al_wrap((Bi - 1)), Seen, Redir);
                false ->
                    Bn = xa_air_blk_name(B),
                    C = maps:get(K, Seen, nil),
                    case (C =:= nil orelse C =:= []) of
                        true -> xa_air_dt_scan(Blks, al_wrap((Bi - 1)), al_put(Seen, K, Bn), Redir);
                        false -> xa_air_dt_scan(Blks, al_wrap((Bi - 1)), Seen, al_put(Redir, Bn, C))
                    end
            end
    end.

%% Rewrite `'blk-ref` and `'sw-arm` targets inside terminator operand list `ops` via `redir`.
% local
xa_air_dt_rw_ops(Ops, Redir, Acc, Chg) ->
    case (Ops =:= nil orelse Ops =:= []) of
        true ->
            case al_truthy(Chg) of
                true -> lists:reverse(Acc);
                false -> nil
            end;
        false ->
            O = al_car(Ops),
            Tg = case (is_list(O) andalso O =/= []) of
                true -> al_car(O);
                false -> nil
            end,
            case (Tg =:= 'blk-ref') of
                true -> Nt = maps:get(al_nth(1, O), Redir, nil),
                case (Nt =:= nil orelse Nt =:= []) of
                    true -> xa_air_dt_rw_ops(al_cdr(Ops), Redir, al_cons(O, Acc), Chg);
                    false -> xa_air_dt_rw_ops(al_cdr(Ops), Redir, al_cons(['blk-ref', Nt, al_nth(2, O)], Acc), true)
                end;
                false -> case (Tg =:= 'sw-arm') of
                    true -> Br = al_nth(2, O),
                    Nt_1 = maps:get(al_nth(1, Br), Redir, nil),
                    case (Nt_1 =:= nil orelse Nt_1 =:= []) of
                        true -> xa_air_dt_rw_ops(al_cdr(Ops), Redir, al_cons(O, Acc), Chg);
                        false ->
                            xa_air_dt_rw_ops(
                                al_cdr(Ops),
                                Redir,
                                al_cons(['sw-arm', al_nth(1, O), ['blk-ref', Nt_1, al_nth(2, Br)]], Acc),
                                true
                            )
                    end;
                    false -> xa_air_dt_rw_ops(al_cdr(Ops), Redir, al_cons(O, Acc), Chg)
                end
            end
    end.

%% Drop redirected trap blocks and rewrite remaining terminator targets across `blks[bi..nb)`.
% local
% -spec xa_air_dt_apply(any(), integer(), integer(), any(), any()) -> any().
xa_air_dt_apply(Blks, Bi, Nb, Redir, Acc) ->
    case (Bi >= Nb) of
        true -> xa_air_list_to_vec(lists:reverse(Acc));
        false ->
            B = al_at(Blks, Bi),
            Bn = xa_air_blk_name(B),
            case maps:is_key(Bn, Redir) of
                true -> xa_air_dt_apply(Blks, al_wrap((Bi + 1)), Nb, Redir, Acc);
                false ->
                    Tm = xa_air_blk_term(B),
                    Na = case (Tm =:= nil orelse Tm =:= []) of
                        true -> nil;
                        false -> xa_air_dt_rw_ops(xa_air_term_args(Tm), Redir, nil, nil)
                    end,
                    Nb1 = case (Na =:= nil orelse Na =:= []) of
                        true -> B;
                        false ->
                            xa_air_mk_blk(
                                xa_air_blk_id(B),
                                Bn,
                                xa_air_blk_params(B),
                                xa_air_blk_insts(B),
                                xa_air_mk_term(xa_air_term_op(Tm), Na, xa_air_term_src(Tm), xa_air_term_attrs(Tm)),
                                xa_air_blk_attrs(B)
                            )
                    end,
                    xa_air_dt_apply(Blks, al_wrap((Bi + 1)), Nb, Redir, al_cons(Nb1, Acc))
            end
    end.

%% Deduplicate identical cold trap blocks (zero-arg traps, const-message user errors, parameterized i64 traps)
%% in region/handler-free AIR-L functions after inlining and CFG optimizations (`-Os` and Wasm32).
%% Intentionally merges equivalent cold traps across distinct source locations; debug attribution uses the survivor.
xa_air_opt_dedup_traps_fn(Fn) ->
    Blks = xa_air_fn_blocks(Fn),
    Nb = case (is_tuple(Blks) andalso element(1, Blks) =:= al_vec) of
        true -> al_len(Blks);
        false -> 0
    end,
    case ((Nb =< 2) orelse al_truthy(xa_air_dt_unsafe_p(Blks, 0, Nb))) of
        true -> Fn;
        false ->
            Redir = xa_air_dt_scan(Blks, al_wrap((Nb - 1)), #{}, #{}),
            case (al_len(Redir) =:= 0) of
                true -> Fn;
                false -> xa_air_opt_rebuild_fn(Fn, xa_air_dt_apply(Blks, 0, Nb, Redir, nil))
            end
    end.

%% Construct a single-dst AIR instruction with no facts/src/attrs.
xa_air_r8_mk(Vn, Ty, Op, Args) ->
    xa_air_mk_inst([[Vn, Ty]], Op, Args, nil, nil, nil).

%% Return the string opcode of `ins` without allocating when already a string.
xa_air_r8_opstr(Ins) ->
    O = xa_air_inst_op(Ins),
    case is_list(O) of
        true -> O;
        false -> al_str(O)
    end.

%% Return base var name when `ins` is `(l.load (type i64) (var v) (i 3))` (`no-fa` also requires null facts & 1 dst), else nil.
xa_air_r8_load3_var(Ins, NoFa) ->
    As = xa_air_inst_args(Ins),
    Ds = xa_air_inst_dsts(Ins),
    case ((xa_air_r8_opstr(Ins) =:= "l.load") andalso
        (xa_list_len(As) =:= 3) andalso
        al_null(xa_air_inst_attrs(Ins)) andalso
        ((not al_truthy(NoFa)) orelse
            (al_null(xa_air_inst_facts(Ins)) andalso
                (is_list(Ds) andalso Ds =/= []) andalso
                al_null(al_cdr(Ds)))) andalso
        (xa_air_v_op_tag(al_nth(0, As)) =:= 'imm-type') andalso
        (al_str(xa_air_v_op_arg1(al_nth(0, As))) =:= "i64") andalso
        (xa_air_v_op_tag(al_nth(1, As)) =:= var) andalso
        (al_nth(2, As) =:= ['imm-i', 3])) of
        true -> xa_air_v_op_arg1(al_nth(1, As));
        false -> nil
    end.

%% Collect terminator edge arg lists targeting `hnm` (tagged `(pb . eargs)` when `pb >= 0`, else bare `eargs`).
% -spec xa_air_r8_term_edges(any(), any(), integer(), any()) -> any().
xa_air_r8_term_edges(Ops, Hnm, Pb, Acc) ->
    case (Ops =:= nil orelse Ops =:= []) of
        true -> Acc;
        false ->
            O = al_car(Ops),
            Tg = xa_air_v_op_tag(O),
            case ((Tg =:= 'blk-ref') andalso (al_str(xa_air_v_op_arg1(O)) =:= Hnm)) of
                true -> Ea = xa_air_v_op_arg2(O),
                xa_air_r8_term_edges(
                    al_cdr(Ops),
                    Hnm,
                    Pb,
                    al_cons(case (Pb >= 0) of
                        true -> al_cons(Pb, Ea);
                        false -> Ea
                    end, Acc)
                );
                false -> case (Tg =:= 'sw-arm') of
                    true -> xa_air_r8_term_edges(al_cons(al_nth(2, O), al_cdr(Ops)), Hnm, Pb, Acc);
                    false -> xa_air_r8_term_edges(al_cdr(Ops), Hnm, Pb, Acc)
                end
            end
    end.

%% Rename `blk` with pre-folded instructions `iv1`, suffix `sfx`, and attributes `nat`.
xa_air_r8_ren_blk(Blk, Iv1, Vren, BsetN, Sfx, Nat) ->
    Nis = xa_air_r2u_ren_insts(Iv1, 0, al_len(Iv1), Vren, BsetN, "", "", Sfx, nil),
    Nps = xa_air_r2u_ren_dsts(xa_air_blk_params(Blk), Vren, nil),
    Tm = xa_air_blk_term(Blk),
    Ntm = case (Tm =:= nil orelse Tm =:= []) of
        true -> nil;
        false ->
            xa_air_mk_term(
                xa_air_term_op(Tm),
                xa_air_r2u_ren_ops(xa_air_term_args(Tm), Vren, BsetN, "", "", Sfx, nil),
                xa_air_term_src(Tm),
                xa_air_term_attrs(Tm)
            )
    end,
    xa_air_mk_blk(-1, (al_str(xa_air_blk_name(Blk)) ++ Sfx), Nps, Nis, Ntm, Nat).

%% Emit `z = l.zext i64 cvar; ok = l.and acc-ok z`, returning `(list okn next-id new-acc-is)`.
% -spec xa_air_r8_emit_zand(any(), any(), integer(), any(), any()) -> any().
xa_air_r8_emit_zand(Cvar, AccOk, Id, Vt, AccIs) ->
    Fz = xa_air_opt_fresh_var("_cd_z", Id, Vt),
    Zn = al_car(Fz),
    Fa = xa_air_opt_fresh_var("_cd_a", al_cdr(Fz), Vt),
    An = al_car(Fa),
    [
        An,
        al_cdr(Fa),
        [xa_air_r8_mk(An, "i64", "l.and", [[var, AccOk], [var, Zn]]) | al_cons(xa_air_r8_mk(Zn, "i64", "l.zext", [['imm-type', "i64"], [var, Cvar]]), AccIs)]
    ].

%% Allocate `n` fresh SSA names with prefix `pfx` against `vt`: returns `(names-list . next-id)`.
% -spec xa_air_r8_fresh_n(integer(), any(), integer(), any(), any()) -> any().
xa_air_r8_fresh_n(N, Pfx, Id, Vt, Acc) ->
    case (N =< 0) of
        true -> al_cons(lists:reverse(Acc), Id);
        false ->
            F = xa_air_opt_fresh_var(Pfx, Id, Vt),
            xa_air_r8_fresh_n(al_wrap((N - 1)), Pfx, al_cdr(F), Vt, al_cons(al_car(F), Acc))
    end.

%% Build shared loop-analysis context `#(bi vt preds-m idom hm hdrs rn it def-m blocks nb pc)` for `r8us`/`r8cd`, else nil.
% -spec xa_air_r8_loop_ctx(any(), list(), integer(), any()) -> any().
xa_air_r8_loop_ctx(Fn, Blocks, Nb, NeedPc) ->
    Bi = xa_air_fn_blkidx(Fn),
    Vt = xa_air_fn_valtbl(Fn),
    Pri = xa_air_opt_blks_pri(Blocks, Bi),
    PredsM = al_nth(0, Pri),
    Rpo = al_nth(1, Pri),
    Idom = al_nth(2, Pri),
    case ((not (xa_list_len(Rpo) =:= Nb)) orelse al_truthy(xa_air_opt_rpo_has_hcase_p(Rpo, Blocks))) of
        true -> nil;
        false ->
            Hm = xa_air_opt_licm_backedges(Rpo, Blocks, Bi, Idom, #{}),
            Hdrs = xa_air_opt_licm_headers(Rpo, Hm, nil),
            case (Hdrs =:= nil orelse Hdrs =:= []) of
                true -> nil;
                false ->
                    al_vec([
                        Bi,
                        Vt,
                        PredsM,
                        Idom,
                        Hm,
                        Hdrs,
                        xa_air_opt_build_rpo_num(Rpo, 0, #{}),
                        xa_air_dbp_inst_tgts_blks(Blocks, 0, Nb, #{}),
                        al_nth(0, xa_air_r1_scan_blks(Blocks, 0, Nb, #{}, #{}, #{}, #{})),
                        Blocks,
                        Nb,
                        case al_truthy(NeedPc) of
                            true -> xa_air_opt_l_dp_pred_counts(Blocks, 0, Nb, Bi, #{});
                            false -> nil
                        end
                    ])
            end
    end.

%% Compute `(list body pre ptm dset)` for unvisited non-cold loop header `h > 0` with unique clean preheader, else nil.
% -spec xa_air_r8_hdr_dset(integer(), list(), any(), integer()) -> any().
xa_air_r8_hdr_dset(H, Cx, Flag, MaxD) ->
    Blocks = al_at(Cx, 9),
    Hat = xa_air_blk_attrs(al_at(Blocks, H)),
    case ((H =< 0) orelse
        al_truthy(xa_air_v_has_attr_p(Hat, "cold")) orelse
        al_truthy(xa_air_v_has_attr_p(Hat, Flag))) of
        true -> nil;
        false ->
            PredsM = al_at(Cx, 2),
            Body = xa_air_opt_licm_body_wl(maps:get(H, al_at(Cx, 4), nil), al_put(#{}, H, true), PredsM, al_at(Cx, 6)),
            Pre = xa_air_r8us_find_pre(maps:get(H, PredsM, nil), Body, -1),
            Ptm = case (Pre >= 0) of
                true -> xa_air_blk_term(al_at(Blocks, Pre));
                false -> nil
            end,
            case ((Ptm =:= nil orelse Ptm =:= []) orelse (not al_null(xa_air_term_attrs(Ptm)))) of
                true -> nil;
                false ->
                    Dsr = xa_air_r3wg_dom_set(Blocks, 0, al_at(Cx, 10), H, al_at(Cx, 3), al_at(Cx, 7), #{}, 0),
                    case ((not (Dsr =:= nil orelse Dsr =:= [])) andalso (al_cdr(Dsr) =< MaxD)) of
                        true -> [Body, Pre, Ptm, al_car(Dsr)];
                        false -> nil
                    end
            end
    end.

%% Collect all live backedges `(pb . eargs)` targeting header `h` across `rpo`.
% -spec xa_air_kd_sec_backs(any(), list(), any(), integer(), any(), any(), any()) -> any().
xa_air_kd_sec_backs(Rpo, Blocks, Rn, Hr, Hnm, LiveM, Acc) ->
    case (Rpo =:= nil orelse Rpo =:= []) of
        true -> Acc;
        false ->
            Pb = al_car(Rpo),
            Pr = xa_air_opt_rn_get(Rn, Pb),
            case ((not maps:is_key(Pb, LiveM)) orelse (Pr =:= nil orelse Pr =:= []) orelse (Pr < Hr)) of
                true -> xa_air_kd_sec_backs(al_cdr(Rpo), Blocks, Rn, Hr, Hnm, LiveM, Acc);
                false ->
                    Tm = xa_air_blk_term(al_at(Blocks, Pb)),
                    xa_air_kd_sec_backs(
                        al_cdr(Rpo),
                        Blocks,
                        Rn,
                        Hr,
                        Hnm,
                        LiveM,
                        case (Tm =:= nil orelse Tm =:= []) of
                            true -> Acc;
                            false -> xa_air_r8_term_edges(xa_air_term_args(Tm), Hnm, Pb, Acc)
                        end
                    )
            end
    end.

%% True when `h` dominates every live backedge source `pb` in `backs` (`h == 0` dominates all).
% local
% -spec xa_air_kd_sec_dom_ok_p(integer(), any(), any()) -> any().
xa_air_kd_sec_dom_ok_p(H, Backs, Idom) ->
    case ((Backs =:= nil orelse Backs =:= []) orelse (H =:= 0)) of
        true -> true;
        false -> case (not al_truthy(xa_air_v_dom_p(H, al_car(al_car(Backs)), Idom))) of
            true -> nil;
            false -> xa_air_kd_sec_dom_ok_p(H, al_cdr(Backs), Idom)
        end
    end.

%% Inspect backedge affine steps for param `(idx, pn)`; returns `(d-min . d-max)` or nil.
% local
% -spec xa_air_kd_sec_step(any(), integer(), any(), any(), any(), any()) -> any().
xa_air_kd_sec_step(Backs, Idx, Pn, MulM, Dmin, Dmax) ->
    case (Backs =:= nil orelse Backs =:= []) of
        true ->
            case (Dmin =:= nil orelse Dmin =:= []) of
                true -> nil;
                false -> al_cons(Dmin, Dmax)
            end;
        false ->
            Ea = al_cdr(al_car(Backs)),
            case (Idx >= xa_list_len(Ea)) of
                true -> nil;
                false ->
                    P = xa_air_opt_kd_aff_of(al_nth(Idx, Ea), MulM),
                    case ((P =:= nil orelse P =:= []) orelse
                        (not (al_car(P) =:= Pn)) orelse
                        (al_cdr(P) < 0) orelse
                        (al_cdr(P) > 1048576)) of
                        true -> nil;
                        false ->
                            D = al_cdr(P),
                            xa_air_kd_sec_step(
                                al_cdr(Backs),
                                Idx,
                                Pn,
                                MulM,
                                case ((Dmin =:= nil orelse Dmin =:= []) orelse (D < Dmin)) of
                                    true -> D;
                                    false -> Dmin
                                end,
                                case ((Dmax =:= nil orelse Dmax =:= []) orelse (D > Dmax)) of
                                    true -> D;
                                    false -> Dmax
                                end
                            )
                    end
            end
    end.

%% Find smallest verified max trip count `M` from any constant-positive-step primary IV of `h`.
% local
% -spec xa_air_kd_sec_trips(any(), integer(), any(), any(), any(), any(), any()) -> any().
xa_air_kd_sec_trips(Params, Idx, FwdJ, SeenJ, Backs, MulM, Best) ->
    case ((Params =:= nil orelse Params =:= []) orelse
        (FwdJ =:= nil orelse FwdJ =:= []) orelse
        (SeenJ =:= nil orelse SeenJ =:= [])) of
        true -> Best;
        false ->
            Pn = xa_air_v_param_name(al_car(Params)),
            Fj = al_car(FwdJ),
            Sj = al_car(SeenJ),
            St = case ((is_list(Fj) andalso Fj =/= []) andalso
                (al_car(Fj) == al_cdr(Fj)) andalso
                (is_list(Sj) andalso Sj =/= []) andalso
                (al_car(Sj) == al_car(Fj)) andalso
                (al_cdr(Sj) >= al_car(Fj))) of
                true -> xa_air_kd_sec_step(Backs, Idx, Pn, MulM, nil, nil);
                false -> nil
            end,
            M = case ((is_list(St) andalso St =/= []) andalso
                (al_car(St) > 0) andalso
                (al_car(St) == al_cdr(St)) andalso
                ((al_cdr(Sj) + al_car(St)) =< xa_air_opt_kd_max64())) of
                true ->
                    T0 = al_div((al_cdr(Sj) - al_car(Fj)), al_car(St)),
                    case ((T0 >= 0) andalso (T0 =< 100000000)) of
                        true -> T0;
                        false -> nil
                    end;
                false -> nil
            end,
            xa_air_kd_sec_trips(
                al_cdr(Params),
                al_wrap((Idx + 1)),
                al_cdr(FwdJ),
                al_cdr(SeenJ),
                Backs,
                MulM,
                case ((not (M =:= nil orelse M =:= [])) andalso
                    ((Best =:= nil orelse Best =:= []) orelse (M < Best))) of
                    true -> M;
                    false -> Best
                end
            )
    end.

%% Record tight secondary-IV bounds `p_k in [k0_lo, k0_hi + M * d_max]` for header `h` into `sec-m`.
% local
% -spec xa_air_kd_sec_fill(integer(), any(), integer(), any(), any(), any(), any(), any(), any()) -> any().
xa_air_kd_sec_fill(H, Params, Idx, FwdJ, SeenJ, Backs, MulM, M, SecM) ->
    case ((Params =:= nil orelse Params =:= []) orelse (FwdJ =:= nil orelse FwdJ =:= [])) of
        true -> SecM;
        false ->
            Pn = xa_air_v_param_name(al_car(Params)),
            Fj = al_car(FwdJ),
            Sj = case (is_list(SeenJ) andalso SeenJ =/= []) of
                true -> al_car(SeenJ);
                false -> nil
            end,
            St = case (is_list(Fj) andalso Fj =/= []) of
                true -> xa_air_kd_sec_step(Backs, Idx, Pn, MulM, nil, nil);
                false -> nil
            end,
            Nr = case ((is_list(St) andalso St =/= []) andalso (al_cdr(St) > 0)) of
                true ->
                    Lo = al_car(Fj),
                    Hi = (al_cdr(Fj) + (M * al_cdr(St))),
                    case ((Lo >= (xa_air_opt_kd_min64() + 67108864)) andalso (Hi =< (xa_air_opt_kd_max64() - 67108864))) of
                        true -> xa_air_opt_kd_mk(Lo, Hi);
                        false -> nil
                    end;
                false -> nil
            end,
            Tighter = ((not (Nr =:= nil orelse Nr =:= [])) andalso
                ((Sj =:= nil orelse Sj =:= []) orelse
                    (al_cdr(Sj) > al_cdr(Nr)) orelse
                    (al_car(Sj) < al_car(Nr)))),
            xa_air_kd_sec_fill(
                H,
                al_cdr(Params),
                al_wrap((Idx + 1)),
                al_cdr(FwdJ),
                case (is_list(SeenJ) andalso SeenJ =/= []) of
                    true -> al_cdr(SeenJ);
                    false -> nil
                end,
                Backs,
                MulM,
                M,
                case al_truthy(Tighter) of
                    true -> al_put(SecM, (al_str(H) ++ ("#" ++ al_str(Idx))), Nr);
                    false -> SecM
                end
            )
    end.

%% Walk headers `hdrs` computing proven secondary-IV bounds from verified `wr1`.
% local
xa_air_kd_sec_hdrs(Hdrs, Rpo, Blocks, Blkidx, Rn, SpecM, EntrySeed, LiveM, SeenM, PendM, MulM, Idom, Acc) ->
    case (Hdrs =:= nil orelse Hdrs =:= []) of
        true -> Acc;
        false ->
            H = al_car(Hdrs),
            Blk = al_at(Blocks, H),
            Params = xa_air_blk_params(Blk),
            SeenJ = maps:get(H, SeenM, nil),
            F0 = maps:get(H, PendM, nil),
            Fedges = case ((H =:= 0) andalso (not (EntrySeed =:= nil orelse EntrySeed =:= []))) of
                true -> al_cons(EntrySeed, F0);
                false -> F0
            end,
            Ok0 = ((is_list(Params) andalso Params =/= []) andalso
                (is_list(SeenJ) andalso SeenJ =/= []) andalso
                (is_list(Fedges) andalso Fedges =/= []) andalso
                (not al_truthy(xa_air_opt_kb_any_top_p(Fedges))) andalso
                (not maps:is_key(H, SpecM)) andalso
                (not al_truthy(xa_air_opt_tags_has_p(xa_air_blk_attrs(Blk), "handler")))),
            Hr = case al_truthy(Ok0) of
                true -> xa_air_opt_rn_get(Rn, H);
                false -> nil
            end,
            Backs = case (Hr =:= nil orelse Hr =:= []) of
                true -> nil;
                false -> xa_air_kd_sec_backs(Rpo, Blocks, Rn, Hr, al_str(xa_air_blk_name(Blk)), LiveM, nil)
            end,
            Idom1 = case ((is_list(Backs) andalso Backs =/= []) andalso
                (H > 0) andalso
                (Idom =:= nil orelse Idom =:= [])) of
                true -> al_nth(2, xa_air_opt_blks_pri(Blocks, Blkidx));
                false -> Idom
            end,
            case ((Backs =:= nil orelse Backs =:= []) orelse
                (not al_truthy(xa_air_kd_sec_dom_ok_p(H, Backs, Idom1)))) of
                true ->
                    xa_air_kd_sec_hdrs(
                        al_cdr(Hdrs),
                        Rpo,
                        Blocks,
                        Blkidx,
                        Rn,
                        SpecM,
                        EntrySeed,
                        LiveM,
                        SeenM,
                        PendM,
                        MulM,
                        Idom1,
                        Acc
                    );
                false ->
                    FwdJ = xa_air_opt_kd_join_edges(Params, Fedges, nil),
                    M = xa_air_kd_sec_trips(Params, 0, FwdJ, SeenJ, Backs, MulM, nil),
                    xa_air_kd_sec_hdrs(
                        al_cdr(Hdrs),
                        Rpo,
                        Blocks,
                        Blkidx,
                        Rn,
                        SpecM,
                        EntrySeed,
                        LiveM,
                        SeenM,
                        PendM,
                        MulM,
                        Idom1,
                        case (M =:= nil orelse M =:= []) of
                            true -> Acc;
                            false -> xa_air_kd_sec_fill(H, Params, 0, FwdJ, SeenJ, Backs, MulM, M, Acc)
                        end
                    )
            end
    end.

%% Entry point called by `xa-air-opt-kd-fn-seeded` after `wr1` converges to derive secondary-IV bounds.
xa_air_opt_kd_sec_bounds(Rpo, Blocks, Blkidx, Rn, BackM, SpecM, Idom, EntrySeed, Wr1) ->
    xa_air_kd_sec_hdrs(
        maps:keys(BackM),
        Rpo,
        Blocks,
        Blkidx,
        Rn,
        SpecM,
        EntrySeed,
        al_nth(3, Wr1),
        al_nth(4, Wr1),
        al_nth(6, Wr1),
        al_nth(8, Wr1),
        Idom,
        #{}
    ).

%% True when any block in `blks[b..nb)` still contains a direct self-`tailcall` to `nm`.
% -spec xa_air_kd_has_self_tc_p(list(), integer(), integer(), any()) -> any().
xa_air_kd_has_self_tc_p(Blks, B, Nb, Nm) ->
    case (B >= Nb) of
        true -> nil;
        false ->
            Tm = xa_air_blk_term(al_at(Blks, B)),
            Top = case (Tm =:= nil orelse Tm =:= []) of
                true -> "";
                false -> al_str(xa_air_term_op(Tm))
            end,
            Tas = case (Tm =:= nil orelse Tm =:= []) of
                true -> nil;
                false -> xa_air_term_args(Tm)
            end,
            case (((Top =:= "tailcall") orelse (Top =:= "tailcall.u")) andalso
                (is_list(Tas) andalso Tas =/= []) andalso
                (xa_air_v_op_tag(al_car(Tas)) =:= 'imm-sym') andalso
                (al_str(xa_air_v_op_arg1(al_car(Tas))) =:= Nm)) of
                true -> true;
                false -> xa_air_kd_has_self_tc_p(Blks, al_wrap((B + 1)), Nb, Nm)
            end
    end.

%% Extract `(lo . hi)` tagged-bits (for `val (fix)`) or raw `i64` interval from parameter fact list `fs`, else nil.
xa_air_kd_param_rng_fact(Ty, Fs) ->
    case (Fs =:= nil orelse Fs =:= []) of
        true -> nil;
        false -> case (al_pairp(al_car(Fs)) andalso
            (al_str(al_car(al_car(Fs))) =:= "range") andalso
            al_pairp(al_cdr(al_car(Fs))) andalso
            al_pairp(al_cdr(al_cdr(al_car(Fs))))) of
            true -> Lo = al_nth(1, al_car(Fs)),
            Hi = al_nth(2, al_car(Fs)),
            case ((not is_number(Lo)) orelse
                is_float(Lo) orelse
                (not is_number(Hi)) orelse
                is_float(Hi) orelse
                (Lo > Hi)) of
                true -> nil;
                false -> case ((Ty =:= "val") andalso
                    al_truthy(xa_air_v_has_fact_p(Fs, "fix")) andalso
                    (Lo >= -1152921504606846976) andalso
                    (Hi =< 1152921504606846975)) of
                    true -> xa_air_opt_kd_mk((Lo * 8), (Hi * 8));
                    false -> case (Ty =:= "i64") of
                        true -> xa_air_opt_kd_mk(Lo, Hi);
                        false -> nil
                    end
                end
            end;
            false -> xa_air_kd_param_rng_fact(Ty, al_cdr(Fs))
        end
    end.

%% Merge block-0 verified `(range lo hi)` parameter facts with optional caller seed tuple `tup`.
% local
xa_air_kd_merge_b0_ps(Ps, Tup, Acc) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> lists:reverse(Acc);
        false ->
            P = al_car(Ps),
            R0 = xa_air_kd_param_rng_fact(al_str(xa_air_v_param_type(P)), xa_air_v_param_facts(P)),
            T0 = case (is_list(Tup) andalso Tup =/= []) of
                true -> al_car(Tup);
                false -> nil
            end,
            M = case (R0 =:= nil orelse R0 =:= []) of
                true -> T0;
                false -> case (T0 =:= nil orelse T0 =:= []) of
                    true -> R0;
                    false -> xa_air_opt_kd_meet(R0, T0)
                end
            end,
            xa_air_kd_merge_b0_ps(
                al_cdr(Ps),
                case (is_list(Tup) andalso Tup =/= []) of
                    true -> al_cdr(Tup);
                    false -> nil
                end,
                al_cons(M, Acc)
            )
    end.

%% Build merged entry-seed interval tuple for block 0 of `fn` from `tup` and block-0 `(range ...)` facts.
xa_air_kd_merge_b0_seed(Fn, Tup) ->
    Blks = xa_air_fn_blocks(Fn),
    case (al_len(Blks) =:= 0) of
        true -> Tup;
        false ->
            Ps = xa_air_blk_params(al_at(Blks, 0)),
            case (Ps =:= nil orelse Ps =:= []) of
                true -> nil;
                false ->
                    xa_air_kd_merge_b0_ps(
                        Ps,
                        case ((is_list(Tup) andalso Tup =/= []) andalso (xa_list_len(Tup) =:= xa_list_len(Ps))) of
                            true -> Tup;
                            false -> nil
                        end,
                        nil
                    )
            end
    end.

%% Match `(l.add`/`l.sub` `var imm)` step definition for `vn`, returning `(base . imm)` or nil.
% local
xa_air_kd_mod_step_def(Vn, DefM) ->
    Ins = maps:get(Vn, DefM, nil),
    case (Ins =:= nil orelse Ins =:= []) of
        true -> nil;
        false ->
            Op = xa_air_r8_opstr(Ins),
            As = xa_air_inst_args(Ins),
            case (((Op =:= "l.add") orelse (Op =:= "l.sub")) andalso
                (is_list(As) andalso As =/= []) andalso
                al_pairp(al_cdr(As))) of
                true ->
                    A0 = al_nth(0, As),
                    A1 = al_nth(1, As),
                    case ((xa_air_v_op_tag(A0) =:= var) andalso (xa_air_v_op_tag(A1) =:= 'imm-i')) of
                        true -> al_cons(xa_air_v_op_arg1(A0), xa_air_v_op_arg1(A1));
                        false -> case ((Op =:= "l.add") andalso
                            (xa_air_v_op_tag(A1) =:= var) andalso
                            (xa_air_v_op_tag(A0) =:= 'imm-i')) of
                            true -> al_cons(xa_air_v_op_arg1(A1), xa_air_v_op_arg1(A0));
                            false -> nil
                        end
                    end;
                false -> nil
            end
    end.

%% True when every forward/back edge at slot `idx` preserves `0 (mod 8)` for `pn`.
% local
% -spec xa_air_kd_param_mod8_edges(any(), integer(), any(), any(), any(), any()) -> any().
xa_air_kd_param_mod8_edges(Edges, Idx, Pn, DefM, Valtbl, IsBack) ->
    case (Edges =:= nil orelse Edges =:= []) of
        true -> true;
        false -> case (Idx >= xa_list_len(al_car(Edges))) of
            true -> nil;
            false -> A = al_nth(Idx, al_car(Edges)),
            Tg = xa_air_v_op_tag(A),
            Ok = case al_truthy(IsBack) of
                true ->
                    case (Tg =:= var) of
                        true ->
                            begin
                                Sd = xa_air_kd_mod_step_def(xa_air_v_op_arg1(A), DefM),
                                ((is_list(Sd) andalso Sd =/= []) andalso
                                    (al_car(Sd) =:= Pn) andalso
                                    is_number(al_cdr(Sd)) andalso
                                    (not is_float(al_cdr(Sd))) andalso
                                    (al_mod(al_cdr(Sd), 8) == 0))
                            end;
                        false -> nil
                    end;
                false ->
                    case ((Tg =:= 'imm-i') andalso
                        is_number(xa_air_v_op_arg1(A)) andalso
                        (not is_float(xa_air_v_op_arg1(A))) andalso
                        (al_mod(xa_air_v_op_arg1(A), 8) == 0)) of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            case (Tg =:= var) of
                                true ->
                                    xa_air_opt_tags_has_p(xa_air_v_val_facts(xa_air_v_op_arg1(A), Valtbl), "fix");
                                false -> nil
                            end
                    end
            end,
            case al_truthy(Ok) of
                true -> xa_air_kd_param_mod8_edges(al_cdr(Edges), Idx, Pn, DefM, Valtbl, IsBack);
                false -> nil
            end
        end
    end.

%% Collect syntactic `(fwd-edges . back-edges)` targeting `hnm` across `rpo`.
% local
% -spec xa_air_kd_mod8_collect(any(), list(), any(), integer(), any(), any(), any()) -> any().
xa_air_kd_mod8_collect(Rpo, Blocks, Rn, Hr, Hnm, Fwd, Back) ->
    case (Rpo =:= nil orelse Rpo =:= []) of
        true -> al_cons(Fwd, Back);
        false ->
            B = al_car(Rpo),
            Tm = xa_air_blk_term(al_at(Blocks, B)),
            Br = xa_air_opt_rn_get(Rn, B),
            case ((Tm =:= nil orelse Tm =:= []) orelse (Br =:= nil orelse Br =:= [])) of
                true -> xa_air_kd_mod8_collect(al_cdr(Rpo), Blocks, Rn, Hr, Hnm, Fwd, Back);
                false ->
                    IsB = (Br >= Hr),
                    xa_air_kd_mod8_collect(
                        al_cdr(Rpo),
                        Blocks,
                        Rn,
                        Hr,
                        Hnm,
                        case al_truthy(IsB) of
                            true -> Fwd;
                            false -> xa_air_r8_term_edges(xa_air_term_args(Tm), Hnm, -1, Fwd)
                        end,
                        case al_truthy(IsB) of
                            true -> xa_air_r8_term_edges(xa_air_term_args(Tm), Hnm, -1, Back);
                            false -> Back
                        end
                    )
            end
    end.

%% Mark `i64` header params of `h` that are unconditionally `0 (mod 8)` into `acc`.
% local
% -spec xa_air_kd_mod8_params(any(), integer(), any(), any(), any(), any(), any()) -> any().
xa_air_kd_mod8_params(Params, Idx, Fwd, Back, DefM, Valtbl, Acc) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> Acc;
        false ->
            P = al_car(Params),
            Pn = xa_air_v_param_name(P),
            Ok = case (al_str(xa_air_v_param_type(P)) =:= "i64") of
                true ->
                    case al_truthy(xa_air_kd_param_mod8_edges(Fwd, Idx, Pn, DefM, Valtbl, nil)) of
                        true ->
                            xa_air_kd_param_mod8_edges(Back, Idx, Pn, DefM, Valtbl, true);
                        false -> nil
                    end;
                false -> nil
            end,
            xa_air_kd_mod8_params(
                al_cdr(Params),
                al_wrap((Idx + 1)),
                Fwd,
                Back,
                DefM,
                Valtbl,
                case al_truthy(Ok) of
                    true -> al_put(Acc, ("m8:" ++ Pn), true);
                    false -> Acc
                end
            )
    end.

%% Scan all loop headers in `hdrs` for unconditionally `0 (mod 8)` unboxed `i64` IV parameters.
% local
% -spec xa_air_kd_mod8_hdrs(any(), any(), list(), any(), any(), any(), any()) -> any().
xa_air_kd_mod8_hdrs(Hdrs, Rpo, Blocks, Rn, DefM, Valtbl, Acc) ->
    case (Hdrs =:= nil orelse Hdrs =:= []) of
        true -> Acc;
        false ->
            H = al_car(Hdrs),
            Blk = al_at(Blocks, H),
            Ps = xa_air_blk_params(Blk),
            Hr = case ((H > 0) andalso (is_list(Ps) andalso Ps =/= [])) of
                true -> xa_air_opt_rn_get(Rn, H);
                false -> nil
            end,
            case (Hr =:= nil orelse Hr =:= []) of
                true -> xa_air_kd_mod8_hdrs(al_cdr(Hdrs), Rpo, Blocks, Rn, DefM, Valtbl, Acc);
                false ->
                    Fb = xa_air_kd_mod8_collect(Rpo, Blocks, Rn, Hr, al_str(xa_air_blk_name(Blk)), nil, nil),
                    Nacc = case (al_pairp(al_car(Fb)) andalso al_pairp(al_cdr(Fb))) of
                        true -> xa_air_kd_mod8_params(Ps, 0, al_car(Fb), al_cdr(Fb), DefM, Valtbl, Acc);
                        false -> Acc
                    end,
                    xa_air_kd_mod8_hdrs(al_cdr(Hdrs), Rpo, Blocks, Rn, DefM, Valtbl, Nacc)
            end
    end.

%% Fast check: true when any non-entry header `h > 0` in `hdrs` carries an `i64` parameter.
% local
% -spec xa_air_kd_hdrs_has_i64_p(any(), any(), list()) -> boolean().
xa_air_kd_hdrs_has_i64_p(Hdrs, Ps, Blocks) ->
    case (is_list(Ps) andalso Ps =/= []) of
        true -> case (al_str(xa_air_v_param_type(al_car(Ps))) =:= "i64") of
            true -> true;
            false -> xa_air_kd_hdrs_has_i64_p(Hdrs, al_cdr(Ps), Blocks)
        end;
        false -> case (Hdrs =:= nil orelse Hdrs =:= []) of
            true -> nil;
            false -> case (al_car(Hdrs) > 0) of
                true -> xa_air_kd_hdrs_has_i64_p(al_cdr(Hdrs), xa_air_blk_params(al_at(Blocks, al_car(Hdrs))), Blocks);
                false -> xa_air_kd_hdrs_has_i64_p(al_cdr(Hdrs), nil, Blocks)
            end
        end
    end.

%% Build `mod8-m` (`var -> t`) for unboxed `i64` loop-header IVs that are unconditionally multiples of 8.
% -spec xa_air_kd_build_mod8_m(any(), list(), any(), any(), any()) -> any().
xa_air_kd_build_mod8_m(Rpo, Blocks, Rn, BackM, Valtbl) ->
    Hdrs = case (al_len(BackM) =:= 0) of
        true -> nil;
        false -> maps:keys(BackM)
    end,
    case ((Hdrs =:= nil orelse Hdrs =:= []) orelse
        (not al_truthy(xa_air_kd_hdrs_has_i64_p(Hdrs, nil, Blocks)))) of
        true -> #{};
        false ->
            xa_air_kd_mod8_hdrs(
                Hdrs,
                Rpo,
                Blocks,
                Rn,
                al_nth(0, xa_air_r1_scan_blks(Blocks, 0, al_len(Blocks), #{}, #{}, #{}, #{})),
                Valtbl,
                #{}
            )
    end.

%% Stamp converged KD `(range lo hi)` facts onto `val (fix)` loop-header params for downstream `dom-prop`.
% local
xa_air_kd_stamp_ps(Ps, Vals, Acc, Chg) ->
    case ((Ps =:= nil orelse Ps =:= []) orelse (Vals =:= nil orelse Vals =:= [])) of
        true -> al_cons(lists:reverse(xa_rev_prepend(Ps, Acc)), Chg);
        false ->
            P = al_car(Ps),
            Rv = al_car(Vals),
            Fs = xa_air_v_param_facts(P),
            Ok = case (is_list(Rv) andalso Rv =/= []) of
                true ->
                    case (al_str(xa_air_v_param_type(P)) =:= "val") of
                        true ->
                            case al_truthy(xa_air_v_has_fact_p(Fs, "fix")) of
                                true ->
                                    al_null(xa_air_kd_param_rng_fact("val", Fs));
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end,
            Lo0 = case al_truthy(Ok) of
                true -> al_car(Rv);
                false -> 0
            end,
            Hi0 = case al_truthy(Ok) of
                true -> al_cdr(Rv);
                false -> 0
            end,
            Lo = case al_truthy(Ok) of
                true ->
                    case ((Lo0 < 0) andalso (not (al_mod(Lo0, 8) == 0))) of
                        true -> (al_div(Lo0, 8) - 1);
                        false -> al_div(Lo0, 8)
                    end;
                false -> 0
            end,
            Hi = case al_truthy(Ok) of
                true ->
                    case ((Hi0 > 0) andalso (not (al_mod(Hi0, 8) == 0))) of
                        true -> (al_div(Hi0, 8) + 1);
                        false -> al_div(Hi0, 8)
                    end;
                false -> 0
            end,
            AddP = case al_truthy(Ok) of
                true ->
                    ((Lo =< Hi) andalso
                        (Lo >= -1152921504606846976) andalso
                        (Hi =< 1152921504606846975) andalso
                        ((Lo > -1152921504606846976) orelse (Hi < 1152921504606846975)));
                false -> nil
            end,
            Np = case al_truthy(AddP) of
                true -> [xa_air_v_param_name(P), xa_air_v_param_type(P), al_cons(["range", Lo, Hi], Fs)];
                false -> P
            end,
            xa_air_kd_stamp_ps(
                al_cdr(Ps),
                al_cdr(Vals),
                al_cons(Np, Acc),
                case Chg of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> AddP end
            )
    end.

%% Build initial `blks-m` stamping proven `(range ...)` facts onto non-entry loop headers `h > 0`.
% -spec xa_air_kd_stamp_hdr_rngs(any(), list(), any(), any()) -> any().
xa_air_kd_stamp_hdr_rngs(Hdrs, Blocks, SeenM, BlksM) ->
    case (Hdrs =:= nil orelse Hdrs =:= []) of
        true -> BlksM;
        false ->
            H = al_car(Hdrs),
            Blk = al_at(Blocks, H),
            Vals = maps:get(H, SeenM, nil),
            case ((H =< 0) orelse
                (Vals =:= nil orelse Vals =:= []) orelse
                al_truthy(xa_air_opt_tags_has_p(xa_air_blk_attrs(Blk), "handler"))) of
                true -> xa_air_kd_stamp_hdr_rngs(al_cdr(Hdrs), Blocks, SeenM, BlksM);
                false ->
                    Pr = xa_air_kd_stamp_ps(xa_air_blk_params(Blk), Vals, nil, nil),
                    xa_air_kd_stamp_hdr_rngs(
                        al_cdr(Hdrs),
                        Blocks,
                        SeenM,
                        case al_truthy(al_cdr(Pr)) of
                            true ->
                                al_put(BlksM, H, xa_air_mk_blk(
                            xa_air_blk_id(Blk),
                            xa_air_blk_name(Blk),
                            al_car(Pr),
                            xa_air_blk_insts(Blk),
                            xa_air_blk_term(Blk),
                            xa_air_blk_attrs(Blk)
                        ));
                            false -> BlksM
                        end
                    )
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

al_pairp([_ | _]) -> true;
al_pairp(_) -> false.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

