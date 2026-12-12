% [Alien pure view (erlang) | 55 fns, 0 structs | 0 effectful]
% effects: pmap=1
-module(alien_mod).
-export([xa_air_r2ss_pure_sink_p/2, xa_air_opt_r2_sched_sel_fn/1, xa_air_opt_r2_unswitch_leaf_fn/1, xa_air_opt_r2_jthread_fn/1, xa_air_opt_r2_unroll2_strided_fn/1, xa_air_opt_r2_slp2_fn/1, xa_air_opt_dp_rel_edge/4, xa_air_opt_r2_rec_tc_peel_fn/1, xa_air_r2u_ren_he_insts/5, xa_air_r2u_he_reenters_p/3]).

%% Same-block `l.select` CSE and pure `i64`/`b1` def-near-use sinking.
% local
xa_air_r2ss_cmp_p(Op) ->
    ((Op =:= "l.lt") orelse
        (Op =:= "l.le") orelse
        (Op =:= "l.gt") orelse
        (Op =:= "l.ge") orelse
        (Op =:= "l.eq") orelse
        (Op =:= "l.ne") orelse
        (Op =:= "l.ult") orelse
        (Op =:= "l.ule")).

% local
% -spec xa_air_r2ss_count_sels(list(), integer(), integer(), integer()) -> integer().
xa_air_r2ss_count_sels(Insts, I, N, Ns) ->
    case (I >= N) of
        true -> Ns;
        false ->
            Ins = al_at(Insts, I),
            Ds = xa_air_inst_dsts(Ins),
            Hit = ((al_str(xa_air_inst_op(Ins)) =:= "l.select") andalso
                (is_list(Ds) andalso Ds =/= []) andalso
                al_null(al_cdr(Ds)) andalso
                (al_str(xa_air_v_dst_type(al_car(Ds))) =:= "i64")),
            xa_air_r2ss_count_sels(
                Insts,
                al_wrap((I + 1)),
                N,
                case al_truthy(Hit) of
                    true -> al_wrap((Ns + 1));
                    false -> Ns
                end
            )
    end.

% local
xa_air_r2ss_op_key(O) ->
    Tg = xa_air_v_op_tag(O),
    case (Tg =:= var) of
        true -> ("v:" ++ xa_air_v_op_arg1(O));
        false -> case (Tg =:= 'imm-i') of
            true -> ("i:" ++ al_str(xa_air_v_op_arg1(O)));
            false -> nil
        end
    end.

% local
% -spec xa_air_r2ss_cse_sel(list(), integer(), integer(), any(), any(), any(), any()) -> any().
xa_air_r2ss_cse_sel(Insts, I, N, Seen, SubM, Acc, Chg) ->
    case (I >= N) of
        true ->
            [
                case al_truthy(Chg) of
                    true -> xa_air_list_to_vec(lists:reverse(Acc));
                    false -> Insts
                end,
                SubM,
                Chg
            ];
        false ->
            Ins0 = al_at(Insts, I),
            Ins = case (al_len(SubM) =:= 0) of
                true -> Ins0;
                false ->
                    xa_air_mk_inst(
                        xa_air_inst_dsts(Ins0),
                        xa_air_inst_op(Ins0),
                        xa_air_opt_subst_ops(xa_air_inst_args(Ins0), SubM, nil),
                        xa_air_inst_facts(Ins0),
                        xa_air_inst_src(Ins0),
                        xa_air_inst_attrs(Ins0)
                    )
            end,
            Op = al_str(xa_air_inst_op(Ins)),
            As = xa_air_inst_args(Ins),
            Ds = xa_air_inst_dsts(Ins),
            case ((Op =:= "l.select") andalso
                (is_list(Ds) andalso Ds =/= []) andalso
                al_null(al_cdr(Ds)) andalso
                (xa_list_len(As) =:= 3) andalso
                al_null(xa_air_inst_facts(Ins)) andalso
                al_null(xa_air_inst_attrs(Ins))) of
                true ->
                    K0 = xa_air_r2ss_op_key(al_nth(0, As)),
                    K1 = xa_air_r2ss_op_key(al_nth(1, As)),
                    K2 = xa_air_r2ss_op_key(al_nth(2, As)),
                    case ((K0 =:= nil orelse K0 =:= []) orelse
                        (K1 =:= nil orelse K1 =:= []) orelse
                        (K2 =:= nil orelse K2 =:= [])) of
                        true -> xa_air_r2ss_cse_sel(Insts, al_wrap((I + 1)), N, Seen, SubM, al_cons(Ins, Acc), Chg);
                        false ->
                            Sk = (al_str(xa_air_v_dst_type(al_car(Ds))) ++ ("|" ++ (K0 ++ ("|" ++ (K1 ++ ("|" ++ K2)))))),
                            Hit = maps:get(Sk, Seen, nil),
                            case (not (Hit =:= nil orelse Hit =:= [])) of
                                true ->
                                    xa_air_r2ss_cse_sel(
                                        Insts,
                                        al_wrap((I + 1)),
                                        N,
                                        Seen,
                                        al_put(SubM, xa_air_v_dst_name(al_car(Ds)), [var, Hit]),
                                        Acc,
                                        true
                                    );
                                false ->
                                    xa_air_r2ss_cse_sel(
                                        Insts,
                                        al_wrap((I + 1)),
                                        N,
                                        al_put(Seen, Sk, xa_air_v_dst_name(al_car(Ds))),
                                        SubM,
                                        al_cons(Ins, Acc),
                                        Chg
                                    )
                            end
                    end;
                false -> xa_air_r2ss_cse_sel(Insts, al_wrap((I + 1)), N, Seen, SubM, al_cons(Ins, Acc), Chg)
            end
    end.

%% Pure non-pointer scalar ops eligible for same-block & NCA def-near-use sinking.
xa_air_r2ss_pure_sink_p(Op, Dty) ->
    case ((Dty =:= "i64") orelse (Dty =:= "b1")) of
        true ->
            case xa_air_r2ss_cmp_p(Op) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    ((Op =:= "l.sub") orelse
                        (Op =:= "l.add") orelse
                        (Op =:= "l.sar") orelse
                        (Op =:= "l.shl") orelse
                        (Op =:= "l.select"))
            end;
        false -> nil
    end.

%% Non-safepoint non-call ops that only need their own operand deps flushed (everything else flushes all pending defs).
% local
xa_air_r2ss_no_barrier_p(Op) ->
    ((Op =:= "l.storex") orelse
        (Op =:= "l.store") orelse
        (Op =:= "l.loadx") orelse
        (Op =:= "l.load") orelse
        (Op =:= "l.trunc") orelse
        (Op =:= "l.sext") orelse
        (Op =:= "l.zext") orelse
        (Op =:= "l.mul") orelse
        (Op =:= "l.and") orelse
        (Op =:= "l.or") orelse
        (Op =:= "l.xor") orelse
        (Op =:= "l.shl") orelse
        (Op =:= "l.sar")).

%% Sink pure `i64`/`b1` defs right before their first use in the same block; flush all pending defs at any call/safepoint.
%% Fail-closed: if the worklist fuel ever runs out (unreachable on acyclic SSA), return original `insts` unchanged.
% local
% -spec xa_air_r2ss_sink_scan(list(), integer(), integer(), any(), any(), any(), any()) -> any().
xa_air_r2ss_sink_scan(Insts, I, N, PendM, Order, Acc, Chg) ->
    case (I >= N) of
        true ->
            Tail = xa_air_r2ss_flush_ord(lists:reverse(Order), PendM, Acc),
            case (Tail =:= nil orelse Tail =:= []) of
                true -> [Insts];
                false ->
                    al_cons(case al_truthy(Chg) of
    true -> xa_air_list_to_vec(lists:reverse(Tail));
    false -> Insts
end, Chg)
            end;
        false ->
            Ins = al_at(Insts, I),
            Op = al_str(xa_air_inst_op(Ins)),
            Ds = xa_air_inst_dsts(Ins),
            As = xa_air_inst_args(Ins),
            One = ((is_list(Ds) andalso Ds =/= []) andalso al_null(al_cdr(Ds))),
            Dn = case al_truthy(One) of
                true -> xa_air_v_dst_name(al_car(Ds));
                false -> nil
            end,
            Dty = case al_truthy(One) of
                true -> al_str(xa_air_v_dst_type(al_car(Ds)));
                false -> ""
            end,
            case (al_truthy(One) andalso
                al_truthy(xa_air_r2ss_pure_sink_p(Op, Dty)) andalso
                al_null(xa_air_inst_facts(Ins)) andalso
                al_null(xa_air_inst_attrs(Ins))) of
                true -> xa_air_r2ss_sink_scan(
                    Insts,
                    al_wrap((I + 1)),
                    N,
                    al_put(PendM, Dn, Ins),
                    al_cons(Dn, Order),
                    Acc,
                    Chg
                );
                false -> case ((not al_truthy(xa_air_r2ss_no_barrier_p(Op))) orelse
                    (not al_null(xa_air_inst_facts(Ins))) orelse
                    (not al_null(xa_air_inst_attrs(Ins)))) of
                    true -> Acc1 = xa_air_r2ss_flush_ord(lists:reverse(Order), PendM, Acc),
                    case (Acc1 =:= nil orelse Acc1 =:= []) of
                        true -> [Insts];
                        false -> xa_air_r2ss_sink_scan(Insts, al_wrap((I + 1)), N, #{}, nil, al_cons(Ins, Acc1), Chg)
                    end;
                    false -> Fl = xa_air_r2ss_emit_deps(As, PendM, Acc, nil, al_wrap((al_wrap((4 * al_len(PendM))) + 64))),
                    case (Fl =:= nil orelse Fl =:= []) of
                        true -> [Insts];
                        false ->
                            xa_air_r2ss_sink_scan(
                                Insts,
                                al_wrap((I + 1)),
                                N,
                                al_nth(1, Fl),
                                Order,
                                al_cons(Ins, al_nth(0, Fl)),
                                case Chg of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> al_nth(2, Fl) end
                            )
                    end
                end
            end
    end.

%% Emit all pending defs needed by `wl` in dependency order; returns `nil` if fuel is exhausted (fail-closed).
% local
% -spec xa_air_r2ss_emit_deps(any(), any(), any(), any(), integer()) -> any().
xa_air_r2ss_emit_deps(Wl, Pm, Acc, Did, Fuel) ->
    case (Wl =:= nil orelse Wl =:= []) of
        true -> [Acc, Pm, Did];
        false -> case (Fuel =< 0) of
            true -> nil;
            false -> Item = al_car(Wl),
            Rest = al_cdr(Wl),
            case ((is_list(Item) andalso Item =/= []) andalso (al_car(Item) =:= emit)) of
                true -> Vn = al_cdr(Item),
                case maps:is_key(Vn, Pm) of
                    true ->
                        xa_air_r2ss_emit_deps(
                            Rest,
                            maps:remove(Vn, Pm),
                            al_cons(maps:get(Vn, Pm, nil), Acc),
                            true,
                            al_wrap((Fuel - 1))
                        );
                    false -> xa_air_r2ss_emit_deps(Rest, Pm, Acc, Did, Fuel)
                end;
                false -> case ((is_list(Item) andalso Item =/= []) andalso (xa_air_v_op_tag(Item) =:= var)) of
                    true -> Vn_1 = xa_air_v_op_arg1(Item),
                    case maps:is_key(Vn_1, Pm) of
                        true ->
                            Pi = maps:get(Vn_1, Pm, nil),
                            xa_air_r2ss_emit_deps(
                                xa_append_fast(xa_air_inst_args(Pi), al_cons(al_cons(emit, Vn_1), Rest)),
                                Pm,
                                Acc,
                                Did,
                                al_wrap((Fuel - 1))
                            );
                        false -> xa_air_r2ss_emit_deps(Rest, Pm, Acc, Did, Fuel)
                    end;
                    false -> xa_air_r2ss_emit_deps(Rest, Pm, Acc, Did, Fuel)
                end
            end
        end
    end.

% local
xa_air_r2ss_flush_ord(Ks, Pm, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Acc;
        false ->
            Vn = al_car(Ks),
            case maps:is_key(Vn, Pm) of
                true ->
                    R = xa_air_r2ss_emit_deps([[var, Vn]], Pm, Acc, nil, al_wrap((al_wrap((4 * al_len(Pm))) + 64))),
                    case (R =:= nil orelse R =:= []) of
                        true -> nil;
                        false -> xa_air_r2ss_flush_ord(al_cdr(Ks), al_nth(1, R), al_nth(0, R))
                    end;
                false -> xa_air_r2ss_flush_ord(al_cdr(Ks), Pm, Acc)
            end
    end.

% local
% -spec xa_air_r2ss_blks(list(), integer(), integer(), any(), any(), any()) -> any().
xa_air_r2ss_blks(Blocks, B, Nb, SubM, Acc, Chg) ->
    case (B >= Nb) of
        true -> [xa_air_list_to_vec(lists:reverse(Acc)), SubM, Chg];
        false ->
            Blk = al_at(Blocks, B),
            Iv = xa_air_blk_insts(Blk),
            Ni = al_len(Iv),
            case (xa_air_r2ss_count_sels(Iv, 0, Ni, 0) < 3) of
                true -> xa_air_r2ss_blks(Blocks, al_wrap((B + 1)), Nb, SubM, al_cons(Blk, Acc), Chg);
                false ->
                    Cr = xa_air_r2ss_cse_sel(Iv, 0, Ni, #{}, #{}, nil, nil),
                    Sr = xa_air_r2ss_sink_scan(al_nth(0, Cr), 0, al_len(al_nth(0, Cr)), #{}, nil, nil, nil),
                    Bchg = case al_nth(2, Cr) of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            al_cdr(Sr)
                    end,
                    Nblk = case al_truthy(Bchg) of
                        true ->
                            xa_air_mk_blk(
                                B,
                                xa_air_blk_name(Blk),
                                xa_air_blk_params(Blk),
                                al_car(Sr),
                                xa_air_blk_term(Blk),
                                xa_air_blk_attrs(Blk)
                            );
                        false -> Blk
                    end,
                    Sm1 = case (al_len(al_nth(1, Cr)) =:= 0) of
                        true -> SubM;
                        false -> xa_air_r2m_merge_map(maps:keys(al_nth(1, Cr)), al_nth(1, Cr), SubM)
                    end,
                    xa_air_r2ss_blks(
                        Blocks,
                        al_wrap((B + 1)),
                        Nb,
                        Sm1,
                        al_cons(Nblk, Acc),
                        case Chg of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> Bchg end
                    )
            end
    end.

xa_air_opt_r2_sched_sel_fn(Fn) ->
    case ((not al_truthy(xa_air_opt_loop_enabled_p(Fn))) orelse
        al_truthy(xa_air_v_has_attr_p(xa_air_fn_attrs(Fn), "ffi-export"))) of
        true -> Fn;
        false ->
            Blocks = xa_air_fn_blocks(Fn),
            Nb = al_len(Blocks),
            R = xa_air_r2ss_blks(Blocks, 0, Nb, #{}, nil, nil),
            case (not al_truthy(al_nth(2, R))) of
                true -> Fn;
                false ->
                    Blks1 = al_nth(0, R),
                    Sm = al_nth(1, R),
                    case ((al_len(Sm) > 0) andalso (not al_truthy(xa_air_r2u_facts_clean_p(Fn, Blocks, Sm)))) of
                        true -> Fn;
                        false ->
                            Blks2 = case (al_len(Sm) =:= 0) of
                                true -> Blks1;
                                false -> xa_air_opt_apply_subst_blks(Blks1, 0, Nb, Sm, nil)
                            end,
                            xa_air_opt_rebuild_fn(Fn, Blks2)
                    end
            end
    end.

%% Entry-invariant branch unswitching for compact (`nb <= 24`) self-recursive functions.
% local
% -spec xa_air_r2us_find_pred(list(), integer(), integer(), any(), any(), any()) -> any().
xa_air_r2us_find_pred(Blocks, B, Nb, B0Defs, CntM, Best) ->
    case (B >= Nb) of
        true -> Best;
        false ->
            Iv = xa_air_blk_insts(al_at(Blocks, B)),
            R = xa_air_r2us_scan_insts(Iv, 0, al_len(Iv), B0Defs, CntM, Best),
            xa_air_r2us_find_pred(Blocks, al_wrap((B + 1)), Nb, B0Defs, al_car(R), al_cdr(R))
    end.

% local
% -spec xa_air_r2us_scan_insts(list(), integer(), integer(), any(), any(), any()) -> any().
xa_air_r2us_scan_insts(Insts, I, N, B0Defs, CntM, Best) ->
    case (I >= N) of
        true -> al_cons(CntM, Best);
        false ->
            Ins = al_at(Insts, I),
            Op = al_str(xa_air_inst_op(Ins)),
            As = xa_air_inst_args(Ins),
            Ok = case ((Op =:= "l.ge") orelse (Op =:= "l.eq")) of
                true ->
                    case (xa_list_len(As) =:= 2) of
                        true ->
                            case (xa_air_v_op_tag(al_nth(0, As)) =:= var) of
                                true ->
                                    case maps:is_key(xa_air_v_op_arg1(al_nth(0, As)), B0Defs) of
                                        true ->
                                            case (xa_air_v_op_tag(al_nth(1, As)) =:= 'imm-i') of
                                                true ->
                                                    xa_air_s3_fixnum_p(xa_air_v_op_arg1(al_nth(1, As)));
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
            case (not al_truthy(Ok)) of
                true -> xa_air_r2us_scan_insts(Insts, al_wrap((I + 1)), N, B0Defs, CntM, Best);
                false ->
                    K = (Op ++ (":" ++ (xa_air_v_op_arg1(al_nth(0, As)) ++ (":" ++ al_str(xa_air_v_op_arg1(al_nth(1, As))))))),
                    Nc = begin
                        O = maps:get(K, CntM, nil),
                        case (O =:= nil orelse O =:= []) of
                            true -> 1;
                            false -> al_wrap((O + 1))
                        end
                    end,
                    Nbest = case ((Nc >= 2) andalso ((Best =:= nil orelse Best =:= []) orelse (Nc > al_nth(0, Best)))) of
                        true -> [Nc, Op, xa_air_v_op_arg1(al_nth(0, As)), xa_air_v_op_arg1(al_nth(1, As))];
                        false -> Best
                    end,
                    xa_air_r2us_scan_insts(Insts, al_wrap((I + 1)), N, B0Defs, al_put(CntM, K, Nc), Nbest)
            end
    end.

% local
% -spec xa_air_r2us_has_selfcall(list(), integer(), integer(), any()) -> any().
xa_air_r2us_has_selfcall(Blocks, B, Nb, Fname) ->
    case (B >= Nb) of
        true -> nil;
        false ->
            Iv = xa_air_blk_insts(al_at(Blocks, B)),
            N = al_len(Iv),
            case al_truthy(xa_air_r2us_sc_insts(Iv, 0, N, Fname)) of
                true -> true;
                false -> xa_air_r2us_has_selfcall(Blocks, al_wrap((B + 1)), Nb, Fname)
            end
    end.

% local
% -spec xa_air_r2us_sc_insts(list(), integer(), integer(), any()) -> any().
xa_air_r2us_sc_insts(Insts, I, N, Fname) ->
    case (I >= N) of
        true -> nil;
        false ->
            Ins = al_at(Insts, I),
            Op = al_str(xa_air_inst_op(Ins)),
            As = xa_air_inst_args(Ins),
            case (((Op =:= "call") orelse (Op =:= "call.u")) andalso
                (is_list(As) andalso As =/= []) andalso
                (xa_air_v_op_tag(al_car(As)) =:= 'imm-sym') andalso
                (al_str(xa_air_v_op_arg1(al_car(As))) =:= Fname)) of
                true -> true;
                false -> xa_air_r2us_sc_insts(Insts, al_wrap((I + 1)), N, Fname)
            end
    end.

% local
% -spec xa_air_r2us_fold_insts(list(), integer(), integer(), any(), any(), integer(), integer(), any()) -> any().
xa_air_r2us_fold_insts(Insts, I, N, Pop, Pvar, Pval, Truth, Acc) ->
    case (I >= N) of
        true -> xa_air_list_to_vec(lists:reverse(Acc));
        false ->
            Ins = al_at(Insts, I),
            Op = al_str(xa_air_inst_op(Ins)),
            As = xa_air_inst_args(Ins),
            Ds = xa_air_inst_dsts(Ins),
            Hit = ((Op =:= Pop) andalso
                (is_list(Ds) andalso Ds =/= []) andalso
                al_null(al_cdr(Ds)) andalso
                (xa_list_len(As) =:= 2) andalso
                (xa_air_v_op_tag(al_nth(0, As)) =:= var) andalso
                (xa_air_v_op_arg1(al_nth(0, As)) =:= Pvar) andalso
                (xa_air_v_op_tag(al_nth(1, As)) =:= 'imm-i') andalso
                (xa_air_v_op_arg1(al_nth(1, As)) =:= Pval)),
            Nins = case al_truthy(Hit) of
                true ->
                    xa_air_mk_inst(
                        Ds,
                        "l.eq",
                        case (Truth =:= 1) of
                            true -> [['imm-i', 0], ['imm-i', 0]];
                            false -> [['imm-i', 0], ['imm-i', 1]]
                        end,
                        xa_air_inst_facts(Ins),
                        xa_air_inst_src(Ins),
                        xa_air_inst_attrs(Ins)
                    );
                false -> Ins
            end,
            xa_air_r2us_fold_insts(Insts, al_wrap((I + 1)), N, Pop, Pvar, Pval, Truth, al_cons(Nins, Acc))
    end.

% local
% -spec xa_air_r2us_clone_rest(list(), integer(), integer(), any(), any(), any(), any(), any(), integer(), any()) -> any().
xa_air_r2us_clone_rest(Blocks, B, Nb, Vren, BsetN, Sfx, Pop, Pvar, Pval, Acc) ->
    case (B >= Nb) of
        true -> lists:reverse(Acc);
        false ->
            Blk = al_at(Blocks, B),
            Bn = (al_str(xa_air_blk_name(Blk)) ++ Sfx),
            Nps = xa_air_r2u_ren_dsts(xa_air_blk_params(Blk), Vren, nil),
            Is0 = xa_air_r2us_fold_insts(
                xa_air_blk_insts(Blk),
                0,
                al_len(xa_air_blk_insts(Blk)),
                Pop,
                Pvar,
                Pval,
                1,
                nil
            ),
            Nis = xa_air_r2u_ren_insts(Is0, 0, al_len(Is0), Vren, BsetN, "", "", Sfx, nil),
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
            xa_air_r2us_clone_rest(
                Blocks,
                al_wrap((B + 1)),
                Nb,
                Vren,
                BsetN,
                Sfx,
                Pop,
                Pvar,
                Pval,
                al_cons(xa_air_mk_blk(-1, Bn, Nps, Nis, Ntm, xa_air_blk_attrs(Blk)), Acc)
            )
    end.

% local
% -spec xa_air_r2us_fold_false(list(), integer(), integer(), any(), any(), integer(), any()) -> any().
xa_air_r2us_fold_false(Blocks, B, Nb, Pop, Pvar, Pval, Acc) ->
    case (B >= Nb) of
        true -> lists:reverse(Acc);
        false ->
            Blk = al_at(Blocks, B),
            Nis = xa_air_r2us_fold_insts(
                xa_air_blk_insts(Blk),
                0,
                al_len(xa_air_blk_insts(Blk)),
                Pop,
                Pvar,
                Pval,
                0,
                nil
            ),
            xa_air_r2us_fold_false(
                Blocks,
                al_wrap((B + 1)),
                Nb,
                Pop,
                Pvar,
                Pval,
                al_cons(xa_air_mk_blk(
                    B,
                    xa_air_blk_name(Blk),
                    xa_air_blk_params(Blk),
                    Nis,
                    xa_air_blk_term(Blk),
                    xa_air_blk_attrs(Blk)
                ), Acc)
            )
    end.

% local
% -spec xa_air_r2us_dset(list(), integer(), integer(), any(), any()) -> any().
xa_air_r2us_dset(Blocks, B, Nb, Dset, BsetN) ->
    case (B >= Nb) of
        true -> al_cons(Dset, BsetN);
        false ->
            Blk = al_at(Blocks, B),
            Iv = xa_air_blk_insts(Blk),
            D1 = xa_air_opt_loop_dset(xa_air_blk_params(Blk), xa_air_opt_loop_dset_insts(Iv, 0, al_len(Iv), Dset)),
            xa_air_r2us_dset(
                Blocks,
                al_wrap((B + 1)),
                Nb,
                D1,
                al_put(BsetN, al_str(xa_air_blk_name(Blk)), true)
            )
    end.

%% Check whether `pvar` is `i64` and (`pop == "l.eq"` or `pop == "l.ge"` with `(range _ hi)` where `pval == hi * 8`),
%% proving `pvar == pval` identically on the true arm!
% local
% -spec xa_air_r2us_exact_const_p(any(), any(), integer(), any(), any()) -> any().
xa_air_r2us_exact_const_p(Pop, Pvar, Pval, B0, Vt) ->
    case (al_str(xa_air_v_val_type(Pvar, Vt)) =:= "i64") of
        true ->
            case (Pop =:= "l.eq") of
                true -> true;
                false -> case (Pop =:= "l.ge") of
                    true -> Iv = xa_air_blk_insts(B0),
                    N = al_len(Iv),
                    xa_air_r2us_hi_match_p(Iv, 0, N, Pvar, Pval, Vt);
                    false -> nil
                end
            end;
        false -> nil
    end.

% local
% -spec xa_air_r2us_hi_match_p(list(), integer(), integer(), any(), integer(), any()) -> any().
xa_air_r2us_hi_match_p(Insts, I, N, Pvar, Pval, Vt) ->
    case (I >= N) of
        true -> nil;
        false ->
            Ins = al_at(Insts, I),
            Ds = xa_air_inst_dsts(Ins),
            As = xa_air_inst_args(Ins),
            case ((is_list(Ds) andalso Ds =/= []) andalso
                al_null(al_cdr(Ds)) andalso
                (xa_air_v_dst_name(al_car(Ds)) =:= Pvar) andalso
                (al_str(xa_air_inst_op(Ins)) =:= "l.val.bits") andalso
                (is_list(As) andalso As =/= []) andalso
                (xa_air_v_op_tag(al_car(As)) =:= var)) of
                true ->
                    Fs = xa_air_v_val_facts(xa_air_v_op_arg1(al_car(As)), Vt),
                    Rg = case al_truthy(xa_air_opt_tags_has_p(Fs, "fix")) of
                        true -> xa_air_opt_bw_range_fact(Fs);
                        false -> nil
                    end,
                    case (not (Rg =:= nil orelse Rg =:= [])) of
                        true ->
                            case al_truthy(xa_air_s3_fixnum_p(al_cdr(Rg))) of
                                true ->
                                    ((al_cdr(Rg) * 8) =:= Pval);
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> xa_air_r2us_hi_match_p(Insts, al_wrap((I + 1)), N, Pvar, Pval, Vt)
            end
    end.

%% Also propagate `pvar == pval` through pure `b0` derived defs (`l.sar pvar 3`, `l.add pvar k`, `l.sub pvar k`) on the true arm!
% local
% -spec xa_air_r2us_b0_const_map(list(), integer(), integer(), any()) -> any().
xa_air_r2us_b0_const_map(Insts, I, N, Sm) ->
    case (I >= N) of
        true -> Sm;
        false ->
            Ins = al_at(Insts, I),
            Op = al_str(xa_air_inst_op(Ins)),
            Ds = xa_air_inst_dsts(Ins),
            As = xa_air_inst_args(Ins),
            One = ((is_list(Ds) andalso Ds =/= []) andalso
                al_null(al_cdr(Ds)) andalso
                (xa_list_len(As) =:= 2) andalso
                al_null(xa_air_inst_facts(Ins)) andalso
                al_null(xa_air_inst_attrs(Ins))),
            Dn = case al_truthy(One) of
                true -> xa_air_v_dst_name(al_car(Ds));
                false -> ""
            end,
            A0 = case al_truthy(One) of
                true ->
                    O = al_nth(0, As),
                    case (xa_air_v_op_tag(O) =:= 'imm-i') of
                        true -> xa_air_v_op_arg1(O);
                        false -> case ((xa_air_v_op_tag(O) =:= var) andalso maps:is_key(xa_air_v_op_arg1(O), Sm)) of
                            true -> xa_air_v_op_arg1(maps:get(xa_air_v_op_arg1(O), Sm, nil));
                            false -> nil
                        end
                    end;
                false -> nil
            end,
            A1 = case al_truthy(One) of
                true ->
                    O_1 = al_nth(1, As),
                    case (xa_air_v_op_tag(O_1) =:= 'imm-i') of
                        true -> xa_air_v_op_arg1(O_1);
                        false -> case ((xa_air_v_op_tag(O_1) =:= var) andalso maps:is_key(xa_air_v_op_arg1(O_1), Sm)) of
                            true -> xa_air_v_op_arg1(maps:get(xa_air_v_op_arg1(O_1), Sm, nil));
                            false -> nil
                        end
                    end;
                false -> nil
            end,
            Kv = case ((A0 =:= nil orelse A0 =:= []) orelse
                (A1 =:= nil orelse A1 =:= []) orelse
                (not al_truthy(xa_air_s3_fixnum_p(A0))) orelse
                (not al_truthy(xa_air_s3_fixnum_p(A1)))) of
                true -> nil;
                false -> case ((Op =:= "l.sar") andalso (A1 >= 0) andalso (A1 =< 30)) of
                    true -> xa_air_dp_sar_exact(A0, A1);
                    false -> case ((Op =:= "l.add") andalso
                        (A0 >= -1000000000) andalso
                        (A0 =< 1000000000) andalso
                        (A1 >= -1000000000) andalso
                        (A1 =< 1000000000)) of
                        true -> (A0 + A1);
                        false -> case ((Op =:= "l.sub") andalso
                            (A0 >= -1000000000) andalso
                            (A0 =< 1000000000) andalso
                            (A1 >= -1000000000) andalso
                            (A1 =< 1000000000)) of
                            true -> (A0 - A1);
                            false -> nil
                        end
                    end
                end
            end,
            xa_air_r2us_b0_const_map(
                Insts,
                al_wrap((I + 1)),
                N,
                case (Kv =:= nil orelse Kv =:= []) of
                    true -> Sm;
                    false -> al_put(Sm, Dn, ['imm-i', Kv])
                end
            )
    end.

% local
xa_air_r2us_sub_blks(Blks, Sm, Acc) ->
    case (Blks =:= nil orelse Blks =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Blk = al_car(Blks),
            Iv = xa_air_blk_insts(Blk),
            Tm = xa_air_blk_term(Blk),
            Ni = xa_air_r2rl_sub_insts(Iv, Sm),
            Nt = case (Tm =:= nil orelse Tm =:= []) of
                true -> nil;
                false ->
                    xa_air_mk_term(
                        xa_air_term_op(Tm),
                        xa_air_opt_subst_ops(xa_air_term_args(Tm), Sm, nil),
                        xa_air_term_src(Tm),
                        xa_air_term_attrs(Tm)
                    )
            end,
            xa_air_r2us_sub_blks(
                al_cdr(Blks),
                Sm,
                al_cons(xa_air_mk_blk(
                    xa_air_blk_id(Blk),
                    xa_air_blk_name(Blk),
                    xa_air_blk_params(Blk),
                    Ni,
                    Nt,
                    xa_air_blk_attrs(Blk)
                ), Acc)
            )
    end.

%% Allow `nb <= 96` when the folded true arm eliminates self-calls and stays compact (`nb1 <= nb + 32`, e.g. `c == 7` frameless leaf!).
xa_air_opt_r2_unswitch_leaf_fn(Fn) ->
    Blocks = xa_air_fn_blocks(Fn),
    Nb = al_len(Blocks),
    At = xa_air_fn_attrs(Fn),
    case ((not al_truthy(xa_air_opt_loop_enabled_p(Fn))) orelse
        al_truthy(xa_air_v_has_attr_p(At, "opt-size")) orelse
        al_truthy(xa_air_v_has_attr_p(At, "wproof-body")) orelse
        (Nb < 4) orelse
        (Nb > 96) orelse
        al_truthy(xa_air_opt_has_handler_p(Blocks, 0, Nb)) orelse
        (not al_truthy(xa_air_r2us_has_selfcall(Blocks, 1, Nb, al_str(xa_air_fn_name(Fn)))))) of
        true -> Fn;
        false ->
            B0 = al_at(Blocks, 0),
            Tm0 = xa_air_blk_term(B0),
            Top0 = case (Tm0 =:= nil orelse Tm0 =:= []) of
                true -> "";
                false -> al_str(xa_air_term_op(Tm0))
            end,
            case ((not ((Top0 =:= "jump") orelse (Top0 =:= "br"))) orelse
                (not al_null(xa_air_term_attrs(Tm0))) orelse
                al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(B0), "loop-header"))) of
                true -> Fn;
                false ->
                    B0Defs = xa_air_opt_loop_dset(
                        xa_air_blk_params(B0),
                        xa_air_opt_loop_dset_insts(xa_air_blk_insts(B0), 0, al_len(xa_air_blk_insts(B0)), #{})
                    ),
                    Best = xa_air_r2us_find_pred(Blocks, 1, Nb, B0Defs, #{}, nil),
                    case (Best =:= nil orelse Best =:= []) of
                        true -> Fn;
                        false ->
                            Pop = al_nth(1, Best),
                            Pvar = al_nth(2, Best),
                            Pval = al_nth(3, Best),
                            Vt = xa_air_fn_valtbl(Fn),
                            Bi = xa_air_fn_blkidx(Fn),
                            Cnm = xa_air_opt_loop_fresh_blk("_r2us_c", "", 0, Vt, #{}),
                            B0fNm = xa_air_opt_loop_fresh_blk("us_f0_", "", 0, Bi, #{}),
                            B0tNm = xa_air_opt_loop_fresh_blk("us_t0_", "", 0, Bi, al_put(#{}, B0fNm, true)),
                            Db = xa_air_r2us_dset(Blocks, 1, Nb, #{}, #{}),
                            BsetN = al_cdr(Db),
                            Tsm = case al_truthy(xa_air_r2us_exact_const_p(Pop, Pvar, Pval, B0, Vt)) of
                                true ->
                                    xa_air_r2us_b0_const_map(
                                        xa_air_blk_insts(B0),
                                        0,
                                        al_len(xa_air_blk_insts(B0)),
                                        al_put(#{}, Pvar, ['imm-i', Pval])
                                    );
                                false -> #{}
                            end,
                            case (not al_truthy(xa_air_r2u_facts_clean_p(Fn, Blocks, xa_air_r2m_merge_map(maps:keys(Tsm), Tsm, al_car(Db))))) of
                                true -> Fn;
                                false ->
                                    Vt1 = al_put(Vt, Cnm, true),
                                    Bi1 = al_put(al_put(Bi, B0fNm, true), B0tNm, true),
                                    Sfx = xa_air_r2_pick_sfx("_ust", maps:keys(al_car(Db)), maps:keys(BsetN), Vt1, Bi1, 0),
                                    Vren = xa_air_r2u_build_vren(maps:keys(al_car(Db)), Sfx, #{}),
                                    B0Is = xa_air_list_to_vec(
                                        xa_append_fast(
                                            lists:reverse(xa_air_opt_gvn_prefix(xa_air_blk_insts(B0), 0, al_len(xa_air_blk_insts(B0)), nil)),
                                            [xa_air_mk_inst([[Cnm, "b1"]], Pop, [[var, Pvar], ['imm-i', Pval]], nil, nil, nil)]
                                        )
                                    ),
                                    FBlks = xa_air_r2us_fold_false(Blocks, 1, Nb, Pop, Pvar, Pval, nil),
                                    TBlks0 = xa_air_r2us_clone_rest(Blocks, 1, Nb, Vren, BsetN, Sfx, Pop, Pvar, Pval, nil),
                                    TBlks = case (al_len(Tsm) > 0) of
                                        true -> xa_air_r2us_sub_blks(TBlks0, Tsm, nil);
                                        false -> TBlks0
                                    end,
                                    AllBlks = case (Top0 =:= "jump") of
                                        true ->
                                            TRef = al_car(xa_air_term_args(Tm0)),
                                            TRefCl = ['blk-ref', (al_str(xa_air_v_op_arg1(TRef)) ++ Sfx), al_nth(2, TRef)],
                                            Nb0 = xa_air_mk_blk(
                                                0,
                                                xa_air_blk_name(B0),
                                                xa_air_blk_params(B0),
                                                B0Is,
                                                xa_air_mk_term("br", [[var, Cnm], TRefCl, TRef], xa_air_term_src(Tm0), nil),
                                                xa_air_blk_attrs(B0)
                                            ),
                                            al_cons(Nb0, xa_append_fast(FBlks, TBlks));
                                        false ->
                                            Nb0_1 = xa_air_mk_blk(
                                                0,
                                                xa_air_blk_name(B0),
                                                xa_air_blk_params(B0),
                                                B0Is,
                                                xa_air_mk_term(
                                                    "br",
                                                    [[var, Cnm], ['blk-ref', B0tNm, nil], ['blk-ref', B0fNm, nil]],
                                                    xa_air_term_src(Tm0),
                                                    nil
                                                ),
                                                xa_air_blk_attrs(B0)
                                            ),
                                            B0f = xa_air_mk_blk(-1, B0fNm, nil, xa_air_list_to_vec(nil), Tm0, nil),
                                            B0t = xa_air_mk_blk(
                                                -1,
                                                B0tNm,
                                                nil,
                                                xa_air_list_to_vec(nil),
                                                xa_air_mk_term(
                                                    "br",
                                                    xa_air_r2u_ren_ops(xa_air_term_args(Tm0), Vren, BsetN, "", "", Sfx, nil),
                                                    xa_air_term_src(Tm0),
                                                    nil
                                                ),
                                                nil
                                            ),
                                            [Nb0_1 | [B0f | al_cons(B0t, xa_append_fast(FBlks, TBlks))]]
                                    end,
                                    F1 = xa_air_opt_l_fn_core(xa_air_opt_rebuild_fn(Fn, xa_air_list_to_vec(AllBlks))),
                                    case ((al_len(xa_air_fn_blocks(F1)) =< al_wrap((Nb + 32))) andalso
                                        (xa_air_r2us_count_calls(
                                            xa_air_fn_blocks(F1),
                                            0,
                                            al_len(xa_air_fn_blocks(F1)),
                                            al_str(xa_air_fn_name(Fn)),
                                            0
                                        ) =< xa_air_r2us_count_calls(Blocks, 0, Nb, al_str(xa_air_fn_name(Fn)), 0))) of
                                        true -> F1;
                                        false -> Fn
                                    end
                            end
                    end
            end
    end.

%% Correlated-branch jump threading across 0/1-param `(l.eq x K)` join blocks (stops at handlers & `inst-tgts`).
% local
% -spec xa_air_r2jt_facts(integer(), any(), any(), any(), any(), any(), any(), any(), integer()) -> any().
xa_air_r2jt_facts(B, Blocks, Idom, PredCnt, DefM, InstTgts, EqM, NeM, Fuel) ->
    case ((B =< 0) orelse
        (Fuel =< 0) orelse
        al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(al_at(Blocks, B)), "handler")) orelse
        maps:is_key(al_str(xa_air_blk_name(al_at(Blocks, B))), InstTgts)) of
        true -> al_cons(EqM, NeM);
        false ->
            P = maps:get(B, Idom, nil),
            case ((P =:= nil orelse P =:= []) orelse (P =:= B)) of
                true -> al_cons(EqM, NeM);
                false ->
                    Pblk = al_at(Blocks, P),
                    Bnm = al_str(xa_air_blk_name(al_at(Blocks, B))),
                    Tm = xa_air_blk_term(Pblk),
                    Tas = case ((maps:get(B, PredCnt, nil) =:= 1) andalso
                        (not (Tm =:= nil orelse Tm =:= [])) andalso
                        (al_str(xa_air_term_op(Tm)) =:= "br")) of
                        true -> xa_air_term_args(Tm);
                        false -> nil
                    end,
                    Ok = ((xa_list_len(Tas) >= 3) andalso
                        (xa_air_v_op_tag(al_nth(0, Tas)) =:= var) andalso
                        (xa_air_v_op_tag(al_nth(1, Tas)) =:= 'blk-ref') andalso
                        (xa_air_v_op_tag(al_nth(2, Tas)) =:= 'blk-ref') andalso
                        (not (al_str(xa_air_v_op_arg1(al_nth(1, Tas))) =:= al_str(xa_air_v_op_arg1(al_nth(2, Tas)))))),
                    IsT = case al_truthy(Ok) of
                        true ->
                            (al_str(xa_air_v_op_arg1(al_nth(1, Tas))) =:= Bnm);
                        false -> nil
                    end,
                    IsF = case al_truthy(Ok) of
                        true ->
                            (al_str(xa_air_v_op_arg1(al_nth(2, Tas))) =:= Bnm);
                        false -> nil
                    end,
                    Ci = case (al_truthy(IsT) orelse al_truthy(IsF)) of
                        true -> maps:get(xa_air_v_op_arg1(al_nth(0, Tas)), DefM, nil);
                        false -> nil
                    end,
                    Cop = case (Ci =:= nil orelse Ci =:= []) of
                        true -> "";
                        false -> al_str(xa_air_inst_op(Ci))
                    end,
                    Cas = case (Ci =:= nil orelse Ci =:= []) of
                        true -> nil;
                        false -> xa_air_inst_args(Ci)
                    end,
                    Ceq = case ((Cop =:= "l.eq") orelse (Cop =:= "l.ne")) of
                        true ->
                            case (xa_list_len(Cas) =:= 2) of
                                true ->
                                    case (xa_air_v_op_tag(al_nth(0, Cas)) =:= var) of
                                        true ->
                                            case (xa_air_v_op_tag(al_nth(1, Cas)) =:= 'imm-i') of
                                                true ->
                                                    xa_air_s3_fixnum_p(xa_air_v_op_arg1(al_nth(1, Cas)));
                                                false -> nil
                                            end;
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end,
                    Vn = case al_truthy(Ceq) of
                        true -> xa_air_v_op_arg1(al_nth(0, Cas));
                        false -> nil
                    end,
                    Kv = case al_truthy(Ceq) of
                        true -> xa_air_v_op_arg1(al_nth(1, Cas));
                        false -> 0
                    end,
                    HoldsEq = case al_truthy(Ceq) of
                        true ->
                            case case al_truthy(IsT) of true -> (Cop =:= "l.eq"); false -> nil end of
                                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                _ ->
                                    case al_truthy(IsF) of true -> (Cop =:= "l.ne"); false -> nil end
                            end;
                        false -> nil
                    end,
                    HoldsNe = case al_truthy(Ceq) of
                        true ->
                            case case al_truthy(IsF) of true -> (Cop =:= "l.eq"); false -> nil end of
                                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                _ ->
                                    case al_truthy(IsT) of true -> (Cop =:= "l.ne"); false -> nil end
                            end;
                        false -> nil
                    end,
                    Em1 = case (al_truthy(HoldsEq) andalso (not maps:is_key(Vn, EqM))) of
                        true -> al_put(EqM, Vn, Kv);
                        false -> EqM
                    end,
                    Nm1 = case al_truthy(HoldsNe) of
                        true -> al_put(NeM, (Vn ++ (":" ++ al_str(Kv))), true);
                        false -> NeM
                    end,
                    xa_air_r2jt_facts(P, Blocks, Idom, PredCnt, DefM, InstTgts, Em1, Nm1, al_wrap((Fuel - 1)))
            end
    end.

%% Match a 1-instruction `(l.eq x (i K))` + `br` join block `J` (0/1 param; no `inst-tgts`, no `term-attrs`, no facts/escape).
% local
% -spec xa_air_r2jt_match_join(any(), any(), integer(), any(), integer(), any()) -> any().
xa_air_r2jt_match_join(Fn, Jblk, Jid, Blocks, Nb, InstTgts) ->
    Iv = xa_air_blk_insts(Jblk),
    Tm = xa_air_blk_term(Jblk),
    Jat = xa_air_blk_attrs(Jblk),
    Jps = xa_air_blk_params(Jblk),
    case ((not (al_len(Iv) =:= 1)) orelse
        (Tm =:= nil orelse Tm =:= []) orelse
        (not (al_str(xa_air_term_op(Tm)) =:= "br")) orelse
        (not al_null(xa_air_term_attrs(Tm))) orelse
        maps:is_key(al_str(xa_air_blk_name(Jblk)), InstTgts) orelse
        al_truthy(xa_air_v_has_attr_p(Jat, "handler")) orelse
        al_truthy(xa_air_v_has_attr_p(Jat, "loop-header")) orelse
        ((is_list(Jps) andalso Jps =/= []) andalso al_pairp(al_cdr(Jps)))) of
        true -> nil;
        false ->
            Ci = al_at(Iv, 0),
            Ds = xa_air_inst_dsts(Ci),
            Cas = xa_air_inst_args(Ci),
            Tas = xa_air_term_args(Tm),
            P0 = case (is_list(Jps) andalso Jps =/= []) of
                true -> xa_air_v_param_name(al_car(Jps));
                false -> nil
            end,
            Cd = case ((is_list(Ds) andalso Ds =/= []) andalso al_null(al_cdr(Ds))) of
                true -> xa_air_v_dst_name(al_car(Ds));
                false -> nil
            end,
            EscD = case (Cd =:= nil orelse Cd =:= []) of
                true -> #{};
                false -> case (P0 =:= nil orelse P0 =:= []) of
                    true -> al_put(#{}, Cd, true);
                    false -> al_put(al_put(#{}, P0, true), Cd, true)
                end
            end,
            P0Ok = case (not (Cd =:= nil orelse Cd =:= [])) of
                true ->
                    case al_null(xa_air_inst_facts(Ci)) of
                        true ->
                            case al_truthy(xa_air_r2jt_attrs_ok_p(xa_air_inst_attrs(Ci))) of
                                true ->
                                    case ((P0 =:= nil orelse P0 =:= []) orelse
                                        (not (P0 =:= case ((is_list(Cas) andalso Cas =/= []) andalso (xa_air_v_op_tag(al_nth(0, Cas)) =:= var)) of
                                            true -> xa_air_v_op_arg1(al_nth(0, Cas));
                                            false -> ""
                                        end))) of
                                        true ->
                                            case al_truthy(xa_air_r2u_no_esc(Blocks, 0, Nb, al_put(#{}, Jid, true), EscD)) of
                                                true ->
                                                    xa_air_r2u_facts_clean_p(Fn, Blocks, EscD);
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
            case (al_truthy(P0Ok) andalso
                (al_str(xa_air_inst_op(Ci)) =:= "l.eq") andalso
                (xa_list_len(Cas) =:= 2) andalso
                (xa_air_v_op_tag(al_nth(0, Cas)) =:= var) andalso
                (xa_air_v_op_tag(al_nth(1, Cas)) =:= 'imm-i') andalso
                al_truthy(xa_air_s3_fixnum_p(xa_air_v_op_arg1(al_nth(1, Cas)))) andalso
                (xa_list_len(Tas) >= 3) andalso
                (xa_air_v_op_tag(al_nth(0, Tas)) =:= var) andalso
                (xa_air_v_op_arg1(al_nth(0, Tas)) =:= Cd) andalso
                (xa_air_v_op_tag(al_nth(1, Tas)) =:= 'blk-ref') andalso
                (xa_air_v_op_tag(al_nth(2, Tas)) =:= 'blk-ref') andalso
                al_truthy(xa_air_r2u_no_esc_ops(al_nth(2, al_nth(1, Tas)), al_put(#{}, Cd, true))) andalso
                al_truthy(xa_air_r2u_no_esc_ops(al_nth(2, al_nth(2, Tas)), al_put(#{}, Cd, true)))) of
                true ->
                    [
                        xa_air_v_op_arg1(al_nth(0, Cas)),
                        xa_air_v_op_arg1(al_nth(1, Cas)),
                        al_nth(1, Tas),
                        al_nth(2, Tas),
                        P0
                    ];
                false -> nil
            end
    end.

% local
xa_air_r2jt_tgt_ok_p(Bref, Blkidx, Blocks, InstTgts) ->
    Nm = al_str(xa_air_v_op_arg1(Bref)),
    Sid = maps:get(Nm, Blkidx, nil),
    case (not (Sid =:= nil orelse Sid =:= [])) of
        true ->
            case (not maps:is_key(Nm, InstTgts)) of
                true ->
                    begin
                        Sat = xa_air_blk_attrs(al_at(Blocks, Sid)),
                        ((not al_truthy(xa_air_v_has_attr_p(Sat, "handler"))) andalso
                            (not al_truthy(xa_air_v_has_attr_p(Sat, "loop-header"))))
                    end;
                false -> nil
            end;
        false -> nil
    end.

% local
% -spec xa_air_r2jt_scan(any(), list(), integer(), integer(), any(), any(), any(), any(), any(), any(), any()) -> any().
xa_air_r2jt_scan(Fn, Blocks, B, Nb, Blkidx, Idom, PredCnt, DefM, InstTgts, Acc, Chg) ->
    case (B >= Nb) of
        true ->
            al_cons(case al_truthy(Chg) of
    true -> xa_air_list_to_vec(lists:reverse(Acc));
    false -> Blocks
end, Chg);
        false ->
            Blk = al_at(Blocks, B),
            Tm = xa_air_blk_term(Blk),
            case ((Tm =:= nil orelse Tm =:= []) orelse
                (not (al_str(xa_air_term_op(Tm)) =:= "jump")) orelse
                (not al_null(xa_air_term_attrs(Tm)))) of
                true ->
                    xa_air_r2jt_scan(
                        Fn,
                        Blocks,
                        al_wrap((B + 1)),
                        Nb,
                        Blkidx,
                        Idom,
                        PredCnt,
                        DefM,
                        InstTgts,
                        al_cons(Blk, Acc),
                        Chg
                    );
                false ->
                    Bref = al_car(xa_air_term_args(Tm)),
                    Jid = maps:get(al_str(xa_air_v_op_arg1(Bref)), Blkidx, nil),
                    Mj = case ((not (Jid =:= nil orelse Jid =:= [])) andalso (not (Jid =:= B))) of
                        true -> xa_air_r2jt_match_join(Fn, al_at(Blocks, Jid), Jid, Blocks, Nb, InstTgts);
                        false -> nil
                    end,
                    case (Mj =:= nil orelse Mj =:= []) of
                        true ->
                            xa_air_r2jt_scan(
                                Fn,
                                Blocks,
                                al_wrap((B + 1)),
                                Nb,
                                Blkidx,
                                Idom,
                                PredCnt,
                                DefM,
                                InstTgts,
                                al_cons(Blk, Acc),
                                Chg
                            );
                        false ->
                            Fs = xa_air_r2jt_facts(B, Blocks, Idom, PredCnt, DefM, InstTgts, #{}, #{}, 24),
                            EqV = maps:get(al_nth(0, Mj), al_car(Fs), nil),
                            IsT = ((not (EqV =:= nil orelse EqV =:= [])) andalso (EqV =:= al_nth(1, Mj))),
                            IsF = (((not (EqV =:= nil orelse EqV =:= [])) andalso (not (EqV =:= al_nth(1, Mj)))) orelse
                                maps:is_key((al_nth(0, Mj) ++ (":" ++ al_str(al_nth(1, Mj)))), al_cdr(Fs))),
                            RawRef = case al_truthy(IsT) of
                                true -> al_nth(2, Mj);
                                false -> al_nth(3, Mj)
                            end,
                            case ((not (al_truthy(IsT) orelse al_truthy(IsF))) orelse
                                (not al_truthy(xa_air_r2jt_tgt_ok_p(RawRef, Blkidx, Blocks, InstTgts)))) of
                                true ->
                                    xa_air_r2jt_scan(
                                        Fn,
                                        Blocks,
                                        al_wrap((B + 1)),
                                        Nb,
                                        Blkidx,
                                        Idom,
                                        PredCnt,
                                        DefM,
                                        InstTgts,
                                        al_cons(Blk, Acc),
                                        Chg
                                    );
                                false ->
                                    P0 = al_nth(4, Mj),
                                    Jargs = al_nth(2, Bref),
                                    NewRef = case ((not (P0 =:= nil orelse P0 =:= [])) andalso (is_list(Jargs) andalso Jargs =/= [])) of
                                        true -> al_car(xa_air_opt_subst_ops([RawRef], al_put(#{}, P0, al_car(Jargs)), nil));
                                        false -> RawRef
                                    end,
                                    Nbk = xa_air_mk_blk(
                                        B,
                                        xa_air_blk_name(Blk),
                                        xa_air_blk_params(Blk),
                                        xa_air_blk_insts(Blk),
                                        xa_air_mk_term("jump", [NewRef], xa_air_term_src(Tm), nil),
                                        xa_air_blk_attrs(Blk)
                                    ),
                                    xa_air_r2jt_scan(
                                        Fn,
                                        Blocks,
                                        al_wrap((B + 1)),
                                        Nb,
                                        Blkidx,
                                        Idom,
                                        PredCnt,
                                        DefM,
                                        InstTgts,
                                        al_cons(Nbk, Acc),
                                        true
                                    )
                            end
                    end
            end
    end.

% local
% -spec xa_air_r2jt_rounds(any(), integer()) -> any().
xa_air_r2jt_rounds(Fn, Rem) ->
    case (Rem =< 0) of
        true -> Fn;
        false ->
            Blocks = xa_air_fn_blocks(Fn),
            Nb = al_len(Blocks),
            case (Nb < 4) of
                true -> Fn;
                false ->
                    Bi = xa_air_fn_blkidx(Fn),
                    Idom = al_nth(2, xa_air_opt_blks_pri(Blocks, Bi)),
                    PredCnt = xa_air_opt_l_dp_pred_counts(Blocks, 0, Nb, Bi, #{}),
                    DefM = al_nth(0, xa_air_r1_scan_blks(Blocks, 0, Nb, #{}, #{}, #{}, #{})),
                    InstTgts = xa_air_dbp_inst_tgts_blks(Blocks, 0, Nb, #{}),
                    R = xa_air_r2jt_scan(Fn, Blocks, 0, Nb, Bi, Idom, PredCnt, DefM, InstTgts, nil, nil),
                    case (not al_truthy(al_cdr(R))) of
                        true -> Fn;
                        false -> xa_air_r2jt_rounds(xa_air_opt_l_cfg_dce(xa_air_opt_rebuild_fn(Fn, al_car(R))), al_wrap((Rem - 1)))
                    end
            end
    end.

xa_air_opt_r2_jthread_fn(Fn) ->
    case (not al_truthy(xa_air_opt_loop_enabled_p(Fn))) of
        true -> Fn;
        false -> xa_air_r2jt_rounds(Fn, 4)
    end.

% local
% -spec xa_air_r2us_count_calls(list(), integer(), integer(), any(), integer()) -> integer().
xa_air_r2us_count_calls(Blocks, B, Nb, Fname, Acc) ->
    case (B >= Nb) of
        true -> Acc;
        false ->
            xa_air_r2us_count_calls(
                Blocks,
                al_wrap((B + 1)),
                Nb,
                Fname,
                xa_air_r2us_cc_insts(
                    xa_air_blk_insts(al_at(Blocks, B)),
                    0,
                    al_len(xa_air_blk_insts(al_at(Blocks, B))),
                    Fname,
                    Acc
                )
            )
    end.

% local
% -spec xa_air_r2us_cc_insts(list(), integer(), integer(), any(), integer()) -> integer().
xa_air_r2us_cc_insts(Insts, I, N, Fname, Acc) ->
    case (I >= N) of
        true -> Acc;
        false ->
            Ins = al_at(Insts, I),
            Op = al_str(xa_air_inst_op(Ins)),
            As = xa_air_inst_args(Ins),
            Hit = (((Op =:= "call") orelse (Op =:= "call.u")) andalso
                (is_list(As) andalso As =/= []) andalso
                (xa_air_v_op_tag(al_car(As)) =:= 'imm-sym') andalso
                (al_str(xa_air_v_op_arg1(al_car(As))) =:= Fname)),
            xa_air_r2us_cc_insts(
                Insts,
                al_wrap((I + 1)),
                N,
                Fname,
                case al_truthy(Hit) of
                    true -> al_wrap((Acc + 1));
                    false -> Acc
                end
            )
    end.

%% W2B-2: Preheader-guarded 4x unrolling of tight strided single-store `nogc` inner loops
%% (`for (k = k0; k <= lim; k += step) buf[k] = val;`) -> 4 stores per branch + 0..3 cleanup tail.
% local
% -spec xa_air_r2s2_find(any(), list(), integer(), integer(), any(), any(), any(), any()) -> any().
xa_air_r2s2_find(Fn, Blocks, B, Nb, Blkidx, PredsM, Idom, InstTgts) ->
    case (B >= Nb) of
        true -> nil;
        false ->
            Hblk = al_at(Blocks, B),
            Hnm = al_str(xa_air_blk_name(Hblk)),
            Hat = xa_air_blk_attrs(Hblk),
            Ps = maps:get(B, PredsM, nil),
            Hps = xa_air_blk_params(Hblk),
            case ((not al_truthy(xa_air_v_has_attr_p(Hat, "loop-header"))) orelse
                al_truthy(xa_air_v_has_attr_p(Hat, "handler")) orelse
                maps:is_key(Hnm, InstTgts) orelse
                (not (xa_list_len(Ps) =:= 2))) of
                true -> xa_air_r2s2_find(Fn, Blocks, al_wrap((B + 1)), Nb, Blkidx, PredsM, Idom, InstTgts);
                false ->
                    P0 = al_nth(0, Ps),
                    P1 = al_nth(1, Ps),
                    Pre = case (al_truthy(xa_air_r1_dom_p(B, P0, Idom, Nb)) andalso
                        (not al_truthy(xa_air_r1_dom_p(B, P1, Idom, Nb)))) of
                        true -> P1;
                        false -> case (al_truthy(xa_air_r1_dom_p(B, P1, Idom, Nb)) andalso
                            (not al_truthy(xa_air_r1_dom_p(B, P0, Idom, Nb)))) of
                            true -> P0;
                            false -> -1
                        end
                    end,
                    Lat = case (Pre =:= P0) of
                        true -> P1;
                        false -> P0
                    end,
                    Pblk = case (Pre >= 0) of
                        true -> al_at(Blocks, Pre);
                        false -> nil
                    end,
                    Lblk = case (Pre >= 0) of
                        true -> al_at(Blocks, Lat);
                        false -> nil
                    end,
                    Ptm = case (Pblk =:= nil orelse Pblk =:= []) of
                        true -> nil;
                        false -> xa_air_blk_term(Pblk)
                    end,
                    Htm = xa_air_blk_term(Hblk),
                    His = xa_air_blk_insts(Hblk),
                    Ltm = case (Lblk =:= nil orelse Lblk =:= []) of
                        true -> nil;
                        false -> xa_air_blk_term(Lblk)
                    end,
                    Lis = case (Lblk =:= nil orelse Lblk =:= []) of
                        true -> nil;
                        false -> xa_air_blk_insts(Lblk)
                    end,
                    case ((Pre < 0) orelse
                        (Ptm =:= nil orelse Ptm =:= []) orelse
                        (not (al_str(xa_air_term_op(Ptm)) =:= "jump")) orelse
                        (not al_null(xa_air_term_attrs(Ptm))) orelse
                        al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(Pblk), "handler")) orelse
                        maps:is_key(al_str(xa_air_blk_name(Pblk)), InstTgts) orelse
                        (Htm =:= nil orelse Htm =:= []) orelse
                        (not (al_str(xa_air_term_op(Htm)) =:= "br")) orelse
                        (not al_null(xa_air_term_attrs(Htm))) orelse
                        (not (al_len(His) =:= 1)) orelse
                        (Ltm =:= nil orelse Ltm =:= []) orelse
                        (not (al_str(xa_air_term_op(Ltm)) =:= "jump")) orelse
                        (not al_null(xa_air_term_attrs(Ltm))) orelse
                        (not (al_len(Lis) =:= 2)) orelse
                        al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(Lblk), "handler")) orelse
                        maps:is_key(al_str(xa_air_blk_name(Lblk)), InstTgts) orelse
                        (not (xa_list_len(Hps) =:= 2)) orelse
                        (not (al_str(xa_air_v_param_type(al_nth(1, Hps))) =:= "i64")) orelse
                        (not al_null(xa_air_blk_params(Lblk)))) of
                        true -> xa_air_r2s2_find(Fn, Blocks, al_wrap((B + 1)), Nb, Blkidx, PredsM, Idom, InstTgts);
                        false ->
                            Ci = al_at(His, 0),
                            Cas = xa_air_inst_args(Ci),
                            Htas = xa_air_term_args(Htm),
                            StIns = al_at(Lis, 0),
                            AddIns = al_at(Lis, 1),
                            StAs = xa_air_inst_args(StIns),
                            AddAs = xa_air_inst_args(AddIns),
                            P0nm = xa_air_v_param_name(al_nth(0, Hps)),
                            Ivnm = xa_air_v_param_name(al_nth(1, Hps)),
                            Cds = xa_air_inst_dsts(Ci),
                            Cdnm = case ((is_list(Cds) andalso Cds =/= []) andalso al_null(al_cdr(Cds))) of
                                true -> xa_air_v_dst_name(al_car(Cds));
                                false -> nil
                            end,
                            Ltas = al_nth(2, al_car(xa_air_term_args(Ltm))),
                            ExAs = case ((xa_list_len(Htas) >= 3) andalso (xa_air_v_op_tag(al_nth(1, Htas)) =:= 'blk-ref')) of
                                true -> al_nth(2, al_nth(1, Htas));
                                false -> nil
                            end,
                            StTy = case ((is_list(StAs) andalso StAs =/= []) andalso (xa_air_v_op_tag(al_nth(0, StAs)) =:= 'imm-type')) of
                                true -> al_str(xa_air_v_op_arg1(al_nth(0, StAs)));
                                false -> ""
                            end,
                            RawSt = ((StTy =:= "i8") orelse
                                (StTy =:= "i16") orelse
                                (StTy =:= "i32") orelse
                                (StTy =:= "i64") orelse
                                (StTy =:= "f32") orelse
                                (StTy =:= "f64")),
                            Ok = case (not (Cdnm =:= nil orelse Cdnm =:= [])) of
                                true ->
                                    case al_truthy(RawSt) of
                                        true ->
                                            case (al_str(xa_air_inst_op(Ci)) =:= "l.gt") of
                                                true ->
                                                    case (xa_list_len(Cas) =:= 2) of
                                                        true ->
                                                            case al_null(xa_air_inst_facts(Ci)) of
                                                                true ->
                                                                    case al_truthy(xa_air_r2jt_attrs_ok_p(xa_air_inst_attrs(Ci))) of
                                                                        true ->
                                                                            case al_null(xa_air_inst_facts(AddIns)) of
                                                                                true ->
                                                                                    case al_truthy(xa_air_r2jt_attrs_ok_p(xa_air_inst_attrs(AddIns))) of
                                                                                        true ->
                                                                                            case (xa_air_v_op_tag(al_nth(0, Cas)) =:= var) of
                                                                                                true ->
                                                                                                    case (xa_air_v_op_arg1(al_nth(0, Cas)) =:= Ivnm) of
                                                                                                        true ->
                                                                                                            case (xa_air_v_op_tag(al_nth(1, Cas)) =:= 'imm-i') of
                                                                                                                true ->
                                                                                                                    case al_truthy(xa_air_s3_fixnum_p(xa_air_v_op_arg1(al_nth(1, Cas)))) of
                                                                                                                        true ->
                                                                                                                            case (xa_air_v_op_arg1(al_nth(1, Cas)) > 8) of
                                                                                                                                true ->
                                                                                                                                    case (xa_air_v_op_arg1(al_nth(1, Cas)) =< 1000000000) of
                                                                                                                                        true ->
                                                                                                                                            case (xa_air_v_op_tag(al_nth(0, Htas)) =:= var) of
                                                                                                                                                true ->
                                                                                                                                                    case (xa_air_v_op_arg1(al_nth(0, Htas)) =:= Cdnm) of
                                                                                                                                                        true ->
                                                                                                                                                            case (is_list(ExAs) andalso ExAs =/= []) of
                                                                                                                                                                true ->
                                                                                                                                                                    case al_null(al_cdr(ExAs)) of
                                                                                                                                                                        true ->
                                                                                                                                                                            case (xa_air_v_op_tag(al_car(ExAs)) =:= var) of
                                                                                                                                                                                true ->
                                                                                                                                                                                    case (xa_air_v_op_arg1(al_car(ExAs)) =:= P0nm) of
                                                                                                                                                                                        true ->
                                                                                                                                                                                            case (xa_air_v_op_tag(al_nth(2, Htas)) =:= 'blk-ref') of
                                                                                                                                                                                                true ->
                                                                                                                                                                                                    case (maps:get(xa_air_v_op_arg1(al_nth(2, Htas)), Blkidx, nil) =:= Lat) of
                                                                                                                                                                                                        true ->
                                                                                                                                                                                                            case al_truthy(xa_air_r2u_no_esc(
                                                                                                                                                                                                                Blocks,
                                                                                                                                                                                                                0,
                                                                                                                                                                                                                Nb,
                                                                                                                                                                                                                al_put(al_put(#{}, B, true), Lat, true),
                                                                                                                                                                                                                al_put(al_put(al_put(#{}, P0nm, true), Ivnm, true), Cdnm, true)
                                                                                                                                                                                                            )) of
                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                    case (al_str(xa_air_inst_op(StIns)) =:= "l.storex") of
                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                            case (xa_list_len(StAs) =:= 6) of
                                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                                    case al_null(xa_air_inst_attrs(StIns)) of
                                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                                            case al_null(xa_air_inst_facts(StIns)) of
                                                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                                                    case (xa_air_v_op_tag(al_nth(1, StAs)) =:= var) of
                                                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                                                            case (xa_air_v_op_arg1(al_nth(1, StAs)) =:= P0nm) of
                                                                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                                                                    case (xa_air_v_op_tag(al_nth(2, StAs)) =:= var) of
                                                                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                                                                            case (xa_air_v_op_arg1(al_nth(2, StAs)) =:= Ivnm) of
                                                                                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                                                                                    case (al_str(xa_air_inst_op(AddIns)) =:= "l.add") of
                                                                                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                                                                                            case (xa_list_len(AddAs) =:= 2) of
                                                                                                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                                                                                                    case (xa_air_v_op_tag(al_nth(0, AddAs)) =:= var) of
                                                                                                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                                                                                                            case (xa_air_v_op_arg1(al_nth(0, AddAs)) =:= Ivnm) of
                                                                                                                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                                                                                                                    case (xa_air_v_op_tag(al_nth(1, AddAs)) =:= var) of
                                                                                                                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                                                                                                                            case al_truthy(begin
                                                                                                                                                                                                                                                                                                                                Anm = xa_air_v_dst_name(al_car(xa_air_inst_dsts(AddIns))),
                                                                                                                                                                                                                                                                                                                                LocD = al_put(al_put(al_put(al_put(#{}, P0nm, true), Ivnm, true), Cdnm, true), Anm, true),
                                                                                                                                                                                                                                                                                                                                case al_truthy(xa_air_r2u_no_esc_ops([al_nth(3, StAs), al_nth(4, StAs), al_nth(5, StAs), al_nth(1, AddAs)], LocD)) of
                                                                                                                                                                                                                                                                                                                                    true ->
                                                                                                                                                                                                                                                                                                                                        xa_air_r2u_facts_clean_p(Fn, Blocks, LocD);
                                                                                                                                                                                                                                                                                                                                    false -> nil
                                                                                                                                                                                                                                                                                                                                end
                                                                                                                                                                                                                                                                                                                            end) of
                                                                                                                                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                                                                                                                                    ((xa_list_len(Ltas) =:= 2) andalso
                                                                                                                                                                                                                                                                                                                                        (xa_air_v_op_tag(al_nth(0, Ltas)) =:= var) andalso
                                                                                                                                                                                                                                                                                                                                        (xa_air_v_op_arg1(al_nth(0, Ltas)) =:= P0nm) andalso
                                                                                                                                                                                                                                                                                                                                        (xa_air_v_op_tag(al_nth(1, Ltas)) =:= var) andalso
                                                                                                                                                                                                                                                                                                                                        (xa_air_v_op_arg1(al_nth(1, Ltas)) =:= xa_air_v_dst_name(al_car(xa_air_inst_dsts(AddIns)))));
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
                            end,
                            case al_truthy(Ok) of
                                true -> [B, Pre, Lat, xa_air_v_op_arg1(al_nth(1, Cas)), xa_air_v_op_arg1(al_nth(1, AddAs))];
                                false -> xa_air_r2s2_find(Fn, Blocks, al_wrap((B + 1)), Nb, Blkidx, PredsM, Idom, InstTgts)
                            end
                    end
            end
    end.

xa_air_opt_r2_unroll2_strided_fn(Fn) ->
    case (not al_truthy(xa_air_opt_loop_enabled_p(Fn))) of
        true -> Fn;
        false ->
            Blocks = xa_air_fn_blocks(Fn),
            Nb = al_len(Blocks),
            case (Nb < 3) of
                true -> Fn;
                false ->
                    Bi = xa_air_fn_blkidx(Fn),
                    Vt = xa_air_fn_valtbl(Fn),
                    Idom = al_nth(2, xa_air_opt_blks_pri(Blocks, Bi)),
                    PredsM = xa_air_r2u_preds(Blocks, 0, Nb, Bi, #{}),
                    Hit = xa_air_r2s2_find(Fn, Blocks, 1, Nb, Bi, PredsM, Idom, xa_air_dbp_inst_tgts_blks(Blocks, 0, Nb, #{})),
                    case (Hit =:= nil orelse Hit =:= []) of
                        true -> Fn;
                        false ->
                            Hbid = al_nth(0, Hit),
                            Pre = al_nth(1, Hit),
                            Lat = al_nth(2, Hit),
                            Lim = al_nth(3, Hit),
                            Sv = al_nth(4, Hit),
                            Hblk = al_at(Blocks, Hbid),
                            Hnm = al_str(xa_air_blk_name(Hblk)),
                            Pblk = al_at(Blocks, Pre),
                            Ptm = xa_air_blk_term(Pblk),
                            StAs = xa_air_inst_args(al_at(xa_air_blk_insts(al_at(Blocks, Lat)), 0)),
                            P0 = al_nth(0, xa_air_blk_params(Hblk)),
                            PArgs = al_nth(2, al_car(xa_air_term_args(Ptm))),
                            H4pNm = xa_air_opt_loop_fresh_blk((Hnm ++ "_s4p"), "", 0, Bi, #{}),
                            H4Nm = xa_air_opt_loop_fresh_blk((Hnm ++ "_s4h"), "", 0, Bi, al_put(#{}, H4pNm, true)),
                            B4Nm = xa_air_opt_loop_fresh_blk((Hnm ++ "_s4b"), "", 0, Bi, al_put(al_put(#{}, H4pNm, true), H4Nm, true)),
                            Sm1 = xa_air_opt_loop_fresh_blk("_s4_m1", "", Hbid, Vt, #{}),
                            Sg = xa_air_opt_loop_fresh_blk("_s4_g", "", Hbid, Vt, al_put(#{}, Sm1, true)),
                            S2 = xa_air_opt_loop_fresh_blk("_s4_s2", "", Hbid, Vt, al_put(al_put(#{}, Sm1, true), Sg, true)),
                            S3 = xa_air_opt_loop_fresh_blk(
                                "_s4_s3",
                                "",
                                Hbid,
                                Vt,
                                al_put(al_put(al_put(#{}, Sm1, true), Sg, true), S2, true)
                            ),
                            S4 = xa_air_opt_loop_fresh_blk(
                                "_s4_s4",
                                "",
                                Hbid,
                                Vt,
                                al_put(al_put(al_put(al_put(#{}, Sm1, true), Sg, true), S2, true), S3, true)
                            ),
                            Lm3 = xa_air_opt_loop_fresh_blk(
                                "_s4_lm",
                                "",
                                Hbid,
                                Vt,
                                al_put(al_put(al_put(al_put(al_put(#{}, Sm1, true), Sg, true), S2, true), S3, true), S4, true)
                            ),
                            Tk0 = al_put(al_put(al_put(al_put(al_put(al_put(#{}, Sm1, true), Sg, true), S2, true), S3, true), S4, true), Lm3, true),
                            P04 = xa_air_opt_loop_fresh_blk("_s4_v", "", Hbid, Vt, Tk0),
                            K0 = xa_air_opt_loop_fresh_blk("_s4_k0", "", Hbid, Vt, al_put(Tk0, P04, true)),
                            C4 = xa_air_opt_loop_fresh_blk("_s4_c", "", Hbid, Vt, al_put(al_put(Tk0, P04, true), K0, true)),
                            K1 = xa_air_opt_loop_fresh_blk(
                                "_s4_k1",
                                "",
                                Hbid,
                                Vt,
                                al_put(al_put(al_put(Tk0, P04, true), K0, true), C4, true)
                            ),
                            K2 = xa_air_opt_loop_fresh_blk(
                                "_s4_k2",
                                "",
                                Hbid,
                                Vt,
                                al_put(al_put(al_put(al_put(Tk0, P04, true), K0, true), C4, true), K1, true)
                            ),
                            K3 = xa_air_opt_loop_fresh_blk(
                                "_s4_k3",
                                "",
                                Hbid,
                                Vt,
                                al_put(al_put(al_put(al_put(al_put(Tk0, P04, true), K0, true), C4, true), K1, true), K2, true)
                            ),
                            K4 = xa_air_opt_loop_fresh_blk(
                                "_s4_k4",
                                "",
                                Hbid,
                                Vt,
                                al_put(al_put(al_put(al_put(al_put(al_put(Tk0, P04, true), K0, true), C4, true), K1, true), K2, true), K3, true)
                            ),
                            Maxs = (Lim bsr 2),
                            HEx = al_nth(1, xa_air_term_args(xa_air_blk_term(Hblk))),
                            Ck0 = xa_air_opt_loop_fresh_blk(
                                "_s4_ck",
                                "",
                                Hbid,
                                Vt,
                                al_put(al_put(al_put(al_put(al_put(al_put(al_put(Tk0, P04, true), K0, true), C4, true), K1, true), K2, true), K3, true), K4, true)
                            ),
                            ChkNm = xa_air_opt_loop_fresh_blk(
                                (Hnm ++ "_s4c"),
                                "",
                                0,
                                Bi,
                                al_put(al_put(al_put(#{}, H4pNm, true), H4Nm, true), B4Nm, true)
                            ),
                            Pis = xa_air_list_to_vec(
                                xa_append_fast(
                                    lists:reverse(xa_air_opt_gvn_prefix(xa_air_blk_insts(Pblk), 0, al_len(xa_air_blk_insts(Pblk)), nil)),
                                    [xa_air_mk_inst([[Ck0, "b1"]], "l.gt", [al_nth(1, PArgs), ['imm-i', Lim]], nil, nil, nil)]
                                )
                            ),
                            Npblk = xa_air_mk_blk(
                                Pre,
                                xa_air_blk_name(Pblk),
                                xa_air_blk_params(Pblk),
                                Pis,
                                xa_air_mk_term(
                                    "br",
                                    [[var, Ck0], ['blk-ref', xa_air_v_op_arg1(HEx), [al_nth(0, PArgs)]], ['blk-ref', ChkNm, nil]],
                                    xa_air_term_src(Ptm),
                                    nil
                                ),
                                xa_air_blk_attrs(Pblk)
                            ),
                            ChkBlk = xa_air_mk_blk(
                                -1,
                                ChkNm,
                                nil,
                                xa_air_list_to_vec(
                                    [
                                        xa_air_mk_inst([[Sm1, "i64"]], "l.sub", [[var, Sv], ['imm-i', 1]], nil, nil, nil),
                                        xa_air_mk_inst([[Sg, "b1"]], "l.ult", [[var, Sm1], ['imm-i', Maxs]], nil, nil, nil)
                                    ]
                                ),
                                xa_air_mk_term("br", [[var, Sg], ['blk-ref', H4pNm, nil], ['blk-ref', Hnm, PArgs]], nil, nil),
                                nil
                            ),
                            H4pBlk = xa_air_mk_blk(
                                -1,
                                H4pNm,
                                nil,
                                xa_air_list_to_vec(
                                    [
                                        xa_air_mk_inst([[S2, "i64"]], "l.shl", [[var, Sv], ['imm-i', 1]], nil, nil, nil),
                                        xa_air_mk_inst([[S3, "i64"]], "l.add", [[var, S2], [var, Sv]], nil, nil, nil),
                                        xa_air_mk_inst([[S4, "i64"]], "l.shl", [[var, Sv], ['imm-i', 2]], nil, nil, nil),
                                        xa_air_mk_inst([[Lm3, "i64"]], "l.sub", [['imm-i', Lim], [var, S3]], nil, nil, nil)
                                    ]
                                ),
                                xa_air_mk_term("jump", [['blk-ref', H4Nm, PArgs]], nil, nil),
                                nil
                            ),
                            H4Blk = xa_air_mk_blk(
                                -1,
                                H4Nm,
                                [al_cons(P04, al_cdr(P0)), [K0, "i64", nil]],
                                xa_air_list_to_vec([xa_air_mk_inst([[C4, "b1"]], "l.gt", [[var, K0], [var, Lm3]], nil, nil, nil)]),
                                xa_air_mk_term(
                                    "br",
                                    [[var, C4], ['blk-ref', Hnm, [[var, P04], [var, K0]]], ['blk-ref', B4Nm, nil]],
                                    nil,
                                    nil
                                ),
                                ["loop-header"]
                            ),
                            B4Blk = xa_air_mk_blk(
                                -1,
                                B4Nm,
                                nil,
                                xa_air_list_to_vec(
                                    [
                                        xa_air_mk_inst(
                                            nil,
                                            "l.storex",
                                            [al_nth(0, StAs), [var, P04], [var, K0], al_nth(3, StAs), al_nth(4, StAs), al_nth(5, StAs)],
                                            nil,
                                            nil,
                                            nil
                                        ),
                                        xa_air_mk_inst([[K1, "i64"]], "l.add", [[var, K0], [var, Sv]], nil, nil, nil),
                                        xa_air_mk_inst(
                                            nil,
                                            "l.storex",
                                            [al_nth(0, StAs), [var, P04], [var, K1], al_nth(3, StAs), al_nth(4, StAs), al_nth(5, StAs)],
                                            nil,
                                            nil,
                                            nil
                                        ),
                                        xa_air_mk_inst([[K2, "i64"]], "l.add", [[var, K0], [var, S2]], nil, nil, nil),
                                        xa_air_mk_inst(
                                            nil,
                                            "l.storex",
                                            [al_nth(0, StAs), [var, P04], [var, K2], al_nth(3, StAs), al_nth(4, StAs), al_nth(5, StAs)],
                                            nil,
                                            nil,
                                            nil
                                        ),
                                        xa_air_mk_inst([[K3, "i64"]], "l.add", [[var, K0], [var, S3]], nil, nil, nil),
                                        xa_air_mk_inst(
                                            nil,
                                            "l.storex",
                                            [al_nth(0, StAs), [var, P04], [var, K3], al_nth(3, StAs), al_nth(4, StAs), al_nth(5, StAs)],
                                            nil,
                                            nil,
                                            nil
                                        ),
                                        xa_air_mk_inst([[K4, "i64"]], "l.add", [[var, K0], [var, S4]], nil, nil, nil)
                                    ]
                                ),
                                xa_air_mk_term("jump", [['blk-ref', H4Nm, [[var, P04], [var, K4]]]], nil, nil),
                                nil
                            ),
                            Blks1 = xa_air_r2_apply_edits(Blocks, 0, Nb, al_put(#{}, Pre, Npblk), nil),
                            xa_air_opt_rebuild_fn(
                                Fn,
                                xa_air_opt_l_append_blks(Blks1, 0, Nb, [ChkBlk, H4pBlk, H4Blk, B4Blk], nil)
                            )
                    end
            end
    end.

%% W2B-1: Store-Seeded Bottom-Up 2-Lane `(vec f64 2)` SLP Vectorizer (zero false cross-field pairings).
%% Step 1: Collect adjacent `f64` store seeds `(base, d) + (base, d+8)` and walk backwards through isomorphic
%% `l.fadd`/`l.fsub`/`l.fmul` trees to exact `(base, o) + (base, o+8)` load pairs (`want-ld`: `p0|p1 -> t`).
%% Step 2: Run the O(N) forward emitter ONLY on load pairs in `want-ld` (guaranteeing exact `(x,y)` & `(vx,vy)` pairing!).
% local
% -spec xa_air_r2v_store_seeds(list(), integer(), integer(), any()) -> any().
xa_air_r2v_store_seeds(Insts, I, N, Acc) ->
    case (al_wrap((I + 1)) >= N) of
        true -> Acc;
        false ->
            I0 = al_at(Insts, I),
            I1 = al_at(Insts, al_wrap((I + 1))),
            A0 = xa_air_inst_args(I0),
            A1 = xa_air_inst_args(I1),
            Ok = case (al_str(xa_air_inst_op(I0)) =:= "l.store") of
                true ->
                    case (al_str(xa_air_inst_op(I1)) =:= "l.store") of
                        true ->
                            case (xa_list_len(A0) =:= 4) of
                                true ->
                                    case (xa_list_len(A1) =:= 4) of
                                        true ->
                                            case (xa_air_v_op_tag(al_nth(0, A0)) =:= 'imm-type') of
                                                true ->
                                                    case (al_str(xa_air_v_op_arg1(al_nth(0, A0))) =:= "f64") of
                                                        true ->
                                                            case (xa_air_v_op_tag(al_nth(0, A1)) =:= 'imm-type') of
                                                                true ->
                                                                    case (al_str(xa_air_v_op_arg1(al_nth(0, A1))) =:= "f64") of
                                                                        true ->
                                                                            case (xa_air_v_op_tag(al_nth(1, A0)) =:= var) of
                                                                                true ->
                                                                                    case (xa_air_v_op_tag(al_nth(1, A1)) =:= var) of
                                                                                        true ->
                                                                                            case (xa_air_v_op_arg1(al_nth(1, A0)) =:= xa_air_v_op_arg1(al_nth(1, A1))) of
                                                                                                true ->
                                                                                                    case (xa_air_v_op_tag(al_nth(2, A0)) =:= 'imm-i') of
                                                                                                        true ->
                                                                                                            case (xa_air_v_op_tag(al_nth(2, A1)) =:= 'imm-i') of
                                                                                                                true ->
                                                                                                                    case al_truthy(xa_air_s3_fixnum_p(xa_air_v_op_arg1(al_nth(2, A0)))) of
                                                                                                                        true ->
                                                                                                                            case al_truthy(xa_air_s3_fixnum_p(xa_air_v_op_arg1(al_nth(2, A1)))) of
                                                                                                                                true ->
                                                                                                                                    ((al_wrap((xa_air_v_op_arg1(al_nth(2, A0)) + 8)) =:= xa_air_v_op_arg1(al_nth(2, A1))) andalso
                                                                                                                                        al_null(xa_air_inst_attrs(I0)) andalso
                                                                                                                                        al_null(xa_air_inst_attrs(I1)) andalso
                                                                                                                                        al_null(xa_air_inst_facts(I0)) andalso
                                                                                                                                        al_null(xa_air_inst_facts(I1)) andalso
                                                                                                                                        (xa_air_v_op_tag(al_nth(3, A0)) =:= var) andalso
                                                                                                                                        (xa_air_v_op_tag(al_nth(3, A1)) =:= var));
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
            end,
            case al_truthy(Ok) of
                true ->
                    xa_air_r2v_store_seeds(
                        Insts,
                        al_wrap((I + 2)),
                        N,
                        al_cons(al_cons(xa_air_v_op_arg1(al_nth(3, A0)), xa_air_v_op_arg1(al_nth(3, A1))), Acc)
                    );
                false -> xa_air_r2v_store_seeds(Insts, al_wrap((I + 1)), N, Acc)
            end
    end.

% local
% -spec xa_air_r2v_want_walk(any(), any(), any(), any(), any(), any(), integer()) -> any().
xa_air_r2v_want_walk(Wl, DefM, PosM, Seen, WantLd, WantBin, Fuel) ->
    case ((Wl =:= nil orelse Wl =:= []) orelse (Fuel =< 0)) of
        true -> al_cons(WantLd, WantBin);
        false ->
            Pr = al_car(Wl),
            A = al_car(Pr),
            B = al_cdr(Pr),
            Pk = (A ++ ("|" ++ B)),
            case ((A =:= B) orelse maps:is_key(Pk, Seen)) of
                true -> xa_air_r2v_want_walk(al_cdr(Wl), DefM, PosM, Seen, WantLd, WantBin, Fuel);
                false ->
                    Seen1 = al_put(Seen, Pk, true),
                    Ia = maps:get(A, DefM, nil),
                    Ib = maps:get(B, DefM, nil),
                    case ((Ia =:= nil orelse Ia =:= []) orelse (Ib =:= nil orelse Ib =:= [])) of
                        true -> xa_air_r2v_want_walk(al_cdr(Wl), DefM, PosM, Seen1, WantLd, WantBin, al_wrap((Fuel - 1)));
                        false ->
                            Oa = al_str(xa_air_inst_op(Ia)),
                            Ob = al_str(xa_air_inst_op(Ib)),
                            Aa = xa_air_inst_args(Ia),
                            Ab = xa_air_inst_args(Ib),
                            Pa = maps:get(A, PosM, nil),
                            Pb = maps:get(B, PosM, nil),
                            case ((Oa =:= "l.load") andalso
                                (Ob =:= "l.load") andalso
                                (xa_list_len(Aa) =:= 3) andalso
                                (xa_list_len(Ab) =:= 3) andalso
                                al_null(xa_air_inst_attrs(Ia)) andalso
                                al_null(xa_air_inst_attrs(Ib)) andalso
                                al_null(xa_air_inst_facts(Ia)) andalso
                                al_null(xa_air_inst_facts(Ib)) andalso
                                (xa_air_v_op_tag(al_nth(0, Aa)) =:= 'imm-type') andalso
                                (al_str(xa_air_v_op_arg1(al_nth(0, Aa))) =:= "f64") andalso
                                (xa_air_v_op_tag(al_nth(0, Ab)) =:= 'imm-type') andalso
                                (al_str(xa_air_v_op_arg1(al_nth(0, Ab))) =:= "f64") andalso
                                (xa_air_v_op_tag(al_nth(1, Aa)) =:= var) andalso
                                (xa_air_v_op_tag(al_nth(1, Ab)) =:= var) andalso
                                (xa_air_v_op_arg1(al_nth(1, Aa)) =:= xa_air_v_op_arg1(al_nth(1, Ab))) andalso
                                (xa_air_v_op_tag(al_nth(2, Aa)) =:= 'imm-i') andalso
                                (xa_air_v_op_tag(al_nth(2, Ab)) =:= 'imm-i') andalso
                                al_truthy(xa_air_s3_fixnum_p(xa_air_v_op_arg1(al_nth(2, Aa)))) andalso
                                al_truthy(xa_air_s3_fixnum_p(xa_air_v_op_arg1(al_nth(2, Ab)))) andalso
                                (al_wrap((xa_air_v_op_arg1(al_nth(2, Aa)) + 8)) =:= xa_air_v_op_arg1(al_nth(2, Ab)))) of
                                true -> xa_air_r2v_want_walk(
                                    al_cdr(Wl),
                                    DefM,
                                    PosM,
                                    Seen1,
                                    al_put(WantLd, Pk, al_cons(A, B)),
                                    WantBin,
                                    al_wrap((Fuel - 1))
                                );
                                false -> case ((not (Pa =:= nil orelse Pa =:= [])) andalso
                                    (not (Pb =:= nil orelse Pb =:= [])) andalso
                                    (Pa < Pb) andalso
                                    al_null(xa_air_inst_attrs(Ia)) andalso
                                    al_null(xa_air_inst_attrs(Ib)) andalso
                                    al_null(xa_air_inst_facts(Ia)) andalso
                                    al_null(xa_air_inst_facts(Ib)) andalso
                                    (Oa =:= Ob) andalso
                                    (not al_null(xa_air_r2v_fop(Oa))) andalso
                                    (xa_list_len(Aa) =:= 2) andalso
                                    (xa_list_len(Ab) =:= 2) andalso
                                    (xa_air_v_op_tag(al_nth(0, Aa)) =:= var) andalso
                                    (xa_air_v_op_tag(al_nth(0, Ab)) =:= var) andalso
                                    (xa_air_v_op_tag(al_nth(1, Aa)) =:= var) andalso
                                    (xa_air_v_op_tag(al_nth(1, Ab)) =:= var)) of
                                    true -> Wb1 = al_put(WantBin, A, [
    B,
    Oa,
    xa_air_v_op_arg1(al_nth(0, Aa)),
    xa_air_v_op_arg1(al_nth(1, Aa)),
    xa_air_v_op_arg1(al_nth(0, Ab)),
    xa_air_v_op_arg1(al_nth(1, Ab))
]),
                                    xa_air_r2v_want_walk(
                                        [al_cons(xa_air_v_op_arg1(al_nth(0, Aa)), xa_air_v_op_arg1(al_nth(0, Ab))) | al_cons(al_cons(xa_air_v_op_arg1(al_nth(1, Aa)), xa_air_v_op_arg1(al_nth(1, Ab))), al_cdr(Wl))],
                                        DefM,
                                        PosM,
                                        Seen1,
                                        WantLd,
                                        Wb1,
                                        al_wrap((Fuel - 1))
                                    );
                                    false -> xa_air_r2v_want_walk(al_cdr(Wl), DefM, PosM, Seen1, WantLd, WantBin, al_wrap((Fuel - 1)))
                                end
                            end
                    end
            end
    end.

%% Resolve paired operand `(a, b)` into `'vec` or `'sca` (broadcast) when BOTH are already ready in `lane-m` / `def-before`.
% local
xa_air_r2v_pair_ready(A, B, LaneM, PairM) ->
    case (A =:= B) of
        true -> al_cons(sca, A);
        false -> case (not al_null(maps:get((A ++ ("|" ++ B)), PairM, nil))) of
            true -> al_cons(vec, maps:get((A ++ ("|" ++ B)), PairM, nil));
            false -> La = maps:get(A, LaneM, nil),
            Lb = maps:get(B, LaneM, nil),
            case ((not (La =:= nil orelse La =:= [])) andalso
                (not (Lb =:= nil orelse Lb =:= [])) andalso
                (al_nth(0, La) =:= al_nth(0, Lb)) andalso
                (al_nth(1, La) =:= 0) andalso
                (al_nth(1, Lb) =:= 1)) of
                true -> al_cons(vec, al_nth(0, La));
                false -> nil
            end
        end
    end.

% local
xa_air_r2v_v2ty() ->
    [vec, "f64", 2].

% local
xa_air_r2v_fop(Op) ->
    case (Op =:= "l.fadd") of
        true -> "v.add";
        false -> case (Op =:= "l.fsub") of
            true -> "v.sub";
            false -> case (Op =:= "l.fmul") of
                true -> "v.mul";
                false -> nil
            end
        end
    end.

% local
% -spec xa_air_r2v_lkey(any(), any(), integer()) -> any().
xa_air_r2v_lkey(Opnd, LaneM, WantLane) ->
    case (not (xa_air_v_op_tag(Opnd) =:= var)) of
        true -> nil;
        false ->
            Vn = xa_air_v_op_arg1(Opnd),
            Le = maps:get(Vn, LaneM, nil),
            case ((not (Le =:= nil orelse Le =:= [])) andalso (al_nth(1, Le) =:= WantLane)) of
                true -> al_cons(vec, al_nth(0, Le));
                false -> al_cons(sca, Vn)
            end
    end.

% local
xa_air_r2v_emit_vec_op(OpndK, V2ty, Pfx, Vt, Taken, Acc) ->
    case (al_car(OpndK) =:= vec) of
        true -> [[var, al_cdr(OpndK)], Acc, Taken];
        false ->
            Bnm = xa_air_opt_loop_fresh_blk(Pfx, "_bc", 0, Vt, Taken),
            Bins = xa_air_mk_inst(
                [[Bnm, V2ty]],
                "v.broadcast",
                [['imm-type', V2ty], [var, al_cdr(OpndK)]],
                nil,
                nil,
                nil
            ),
            [[var, Bnm], al_cons(Bins, Acc), al_put(Taken, Bnm, true)]
    end.

% local
% -spec xa_air_r2v_blk_loop(list(), integer(), integer(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any()) -> any().
xa_air_r2v_blk_loop(Insts, I, N, P0M, P1M, WantBin, Vt, Taken, LaneM, PairM, SkipB, BinM, PendSt, FwdM, SubM, Acc, Chg) ->
    case (I >= N) of
        true ->
            [
                case al_truthy(Chg) of
                    true ->
                        xa_air_list_to_vec(
                            lists:reverse(case (PendSt =:= nil orelse PendSt =:= []) of
                                true -> Acc;
                                false -> al_cons(al_nth(3, PendSt), Acc)
                            end)
                        );
                    false -> Insts
                end,
                Taken,
                SubM,
                Chg
            ];
        false ->
            InsRaw = al_at(Insts, I),
            Ins0 = case (al_len(FwdM) =:= 0) of
                true -> InsRaw;
                false ->
                    xa_air_mk_inst(
                        xa_air_inst_dsts(InsRaw),
                        xa_air_inst_op(InsRaw),
                        xa_air_opt_subst_ops(xa_air_inst_args(InsRaw), FwdM, nil),
                        xa_air_inst_facts(InsRaw),
                        xa_air_inst_src(InsRaw),
                        xa_air_inst_attrs(InsRaw)
                    )
            end,
            Op = al_str(xa_air_inst_op(Ins0)),
            As = xa_air_inst_args(Ins0),
            Ds = xa_air_inst_dsts(Ins0),
            One = ((is_list(Ds) andalso Ds =/= []) andalso al_null(al_cdr(Ds))),
            Dnm = case al_truthy(One) of
                true -> xa_air_v_dst_name(al_car(Ds));
                false -> nil
            end,
            V2ty = xa_air_r2v_v2ty(),
            case ((not (PendSt =:= nil orelse PendSt =:= [])) andalso
                (Op =:= "l.store") andalso
                (xa_list_len(As) =:= 4) andalso
                al_null(xa_air_inst_attrs(Ins0)) andalso
                al_null(xa_air_inst_facts(Ins0)) andalso
                (xa_air_v_op_tag(al_nth(0, As)) =:= 'imm-type') andalso
                (al_str(xa_air_v_op_arg1(al_nth(0, As))) =:= "f64") andalso
                (xa_air_v_op_tag(al_nth(1, As)) =:= var) andalso
                (xa_air_v_op_arg1(al_nth(1, As)) =:= al_nth(0, PendSt)) andalso
                (xa_air_v_op_tag(al_nth(2, As)) =:= 'imm-i') andalso
                (xa_air_v_op_arg1(al_nth(2, As)) =:= al_wrap((al_nth(1, PendSt) + 8))) andalso
                (xa_air_v_op_tag(al_nth(3, As)) =:= var) andalso
                al_truthy(begin
                    Blim = xa_air_r2v_f64_lim_scan(xa_air_v_val_facts(al_nth(0, PendSt), Vt), -1, nil),
                    ((Blim > 0) andalso
                        (al_nth(1, PendSt) >= 11) andalso
                        (al_wrap((al_nth(1, PendSt) + 16)) =< Blim))
                end) andalso
                (not al_null(maps:get((al_nth(2, PendSt) ++ ("|" ++ xa_air_v_op_arg1(al_nth(3, As)))), PairM, nil)))) of
                true -> Vv = maps:get((al_nth(2, PendSt) ++ ("|" ++ xa_air_v_op_arg1(al_nth(3, As)))), PairM, nil),
                Vst = xa_air_mk_inst(
                    nil,
                    "v.store",
                    [['imm-type', V2ty], al_nth(1, As), ['imm-i', al_nth(1, PendSt)], [var, Vv]],
                    nil,
                    nil,
                    nil
                ),
                xa_air_r2v_blk_loop(
                    Insts,
                    al_wrap((I + 1)),
                    N,
                    P0M,
                    P1M,
                    WantBin,
                    Vt,
                    Taken,
                    LaneM,
                    PairM,
                    SkipB,
                    BinM,
                    nil,
                    FwdM,
                    SubM,
                    al_cons(Vst, Acc),
                    true
                );
                false -> case ((Op =:= "l.store") andalso
                    (xa_list_len(As) =:= 4) andalso
                    al_null(xa_air_inst_attrs(Ins0)) andalso
                    al_null(xa_air_inst_facts(Ins0)) andalso
                    (xa_air_v_op_tag(al_nth(0, As)) =:= 'imm-type') andalso
                    (al_str(xa_air_v_op_arg1(al_nth(0, As))) =:= "f64") andalso
                    (xa_air_v_op_tag(al_nth(1, As)) =:= var) andalso
                    (xa_air_v_op_tag(al_nth(2, As)) =:= 'imm-i') andalso
                    al_truthy(xa_air_s3_fixnum_p(xa_air_v_op_arg1(al_nth(2, As)))) andalso
                    (xa_air_v_op_arg1(al_nth(2, As)) >= 0) andalso
                    (xa_air_v_op_tag(al_nth(3, As)) =:= var)) of
                    true -> Acc1 = case (PendSt =:= nil orelse PendSt =:= []) of
                        true -> Acc;
                        false -> al_cons(al_nth(3, PendSt), Acc)
                    end,
                    xa_air_r2v_blk_loop(
                        Insts,
                        al_wrap((I + 1)),
                        N,
                        P0M,
                        P1M,
                        WantBin,
                        Vt,
                        Taken,
                        LaneM,
                        PairM,
                        SkipB,
                        BinM,
                        [
                            xa_air_v_op_arg1(al_nth(1, As)),
                            xa_air_v_op_arg1(al_nth(2, As)),
                            xa_air_v_op_arg1(al_nth(3, As)),
                            Ins0
                        ],
                        FwdM,
                        SubM,
                        Acc1,
                        Chg
                    );
                    false -> case (not (PendSt =:= nil orelse PendSt =:= [])) of
                        true -> xa_air_r2v_blk_loop(
                            Insts,
                            I,
                            N,
                            P0M,
                            P1M,
                            WantBin,
                            Vt,
                            Taken,
                            LaneM,
                            PairM,
                            SkipB,
                            BinM,
                            nil,
                            FwdM,
                            SubM,
                            al_cons(al_nth(3, PendSt), Acc),
                            Chg
                        );
                        false -> case (al_truthy(One) andalso (Op =:= "l.load") andalso maps:is_key(Dnm, P0M)) of
                            true -> P1 = maps:get(Dnm, P0M, nil),
                            Vnm = xa_air_opt_loop_fresh_blk("_slp_ld", "", I, Vt, Taken),
                            Vld = xa_air_mk_inst(
                                [[Vnm, V2ty]],
                                "v.load",
                                [['imm-type', V2ty], al_nth(1, As), al_nth(2, As)],
                                nil,
                                nil,
                                nil
                            ),
                            E0 = xa_air_opt_loop_fresh_blk("_slp_e0_", "", I, Vt, al_put(Taken, Vnm, true)),
                            E1 = xa_air_opt_loop_fresh_blk("_slp_e1_", "", I, Vt, al_put(al_put(Taken, Vnm, true), E0, true)),
                            Ex0 = xa_air_mk_inst(
                                [[E0, "f64"]],
                                "v.extract",
                                [['imm-type', "f64"], [var, Vnm], ['imm-i', 0]],
                                nil,
                                nil,
                                nil
                            ),
                            Ex1 = xa_air_mk_inst(
                                [[E1, "f64"]],
                                "v.extract",
                                [['imm-type', "f64"], [var, Vnm], ['imm-i', 1]],
                                nil,
                                nil,
                                nil
                            ),
                            Lm1 = al_put(al_put(al_put(al_put(LaneM, Dnm, [Vnm, 0]), P1, [Vnm, 1]), E0, [Vnm, 0]), E1, [Vnm, 1]),
                            Pm1 = al_put(al_put(PairM, (Dnm ++ ("|" ++ P1)), Vnm), (E0 ++ ("|" ++ E1)), Vnm),
                            Tk1 = al_put(al_put(al_put(Taken, Vnm, true), E0, true), E1, true),
                            Fm1 = al_put(al_put(FwdM, Dnm, [var, E0]), P1, [var, E1]),
                            Sm1 = al_put(al_put(SubM, Dnm, [var, E0]), P1, [var, E1]),
                            xa_air_r2v_blk_loop(
                                Insts,
                                al_wrap((I + 1)),
                                N,
                                P0M,
                                P1M,
                                WantBin,
                                Vt,
                                Tk1,
                                Lm1,
                                Pm1,
                                SkipB,
                                BinM,
                                nil,
                                Fm1,
                                Sm1,
                                [Ex1 | [Ex0 | al_cons(Vld, Acc)]],
                                true
                            );
                            false -> case (al_truthy(One) andalso
                                (((Op =:= "l.load") andalso maps:is_key(Dnm, P1M)) orelse maps:is_key(Dnm, SkipB))) of
                                true -> xa_air_r2v_blk_loop(
                                    Insts,
                                    al_wrap((I + 1)),
                                    N,
                                    P0M,
                                    P1M,
                                    WantBin,
                                    Vt,
                                    Taken,
                                    LaneM,
                                    PairM,
                                    SkipB,
                                    BinM,
                                    nil,
                                    FwdM,
                                    SubM,
                                    Acc,
                                    true
                                );
                                false -> case (al_truthy(One) andalso
                                    maps:is_key(Dnm, WantBin) andalso
                                    al_truthy(begin
                                        Wb = maps:get(Dnm, WantBin, nil),
                                        Ra = xa_air_r2v_pair_ready(al_nth(2, Wb), al_nth(4, Wb), LaneM, PairM),
                                        Rb = xa_air_r2v_pair_ready(al_nth(3, Wb), al_nth(5, Wb), LaneM, PairM),
                                        ((not (Ra =:= nil orelse Ra =:= [])) andalso
                                            (not (Rb =:= nil orelse Rb =:= [])) andalso
                                            ((al_car(Ra) =:= vec) orelse (al_car(Rb) =:= vec)))
                                    end)) of
                                    true -> Wb_1 = maps:get(Dnm, WantBin, nil),
                                    Bnm = al_nth(0, Wb_1),
                                    Bop = al_nth(1, Wb_1),
                                    Ra_1 = xa_air_r2v_pair_ready(al_nth(2, Wb_1), al_nth(4, Wb_1), LaneM, PairM),
                                    Rb_1 = xa_air_r2v_pair_ready(al_nth(3, Wb_1), al_nth(5, Wb_1), LaneM, PairM),
                                    Ea = xa_air_r2v_emit_vec_op(Ra_1, V2ty, ("_slp_a" ++ al_str(I)), Vt, Taken, Acc),
                                    Eb = xa_air_r2v_emit_vec_op(Rb_1, V2ty, ("_slp_b" ++ al_str(I)), Vt, al_nth(2, Ea), al_nth(1, Ea)),
                                    Vnm_1 = xa_air_opt_loop_fresh_blk("_slp_v", "", I, Vt, al_nth(2, Eb)),
                                    Vins = xa_air_mk_inst([[Vnm_1, V2ty]], xa_air_r2v_fop(Bop), [al_nth(0, Ea), al_nth(0, Eb)], nil, nil, nil),
                                    E0_1 = xa_air_opt_loop_fresh_blk("_slp_x0_", "", I, Vt, al_put(al_nth(2, Eb), Vnm_1, true)),
                                    E1_1 = xa_air_opt_loop_fresh_blk(
                                        "_slp_x1_",
                                        "",
                                        I,
                                        Vt,
                                        al_put(al_put(al_nth(2, Eb), Vnm_1, true), E0_1, true)
                                    ),
                                    Ex0_1 = xa_air_mk_inst(
                                        [[E0_1, "f64"]],
                                        "v.extract",
                                        [['imm-type', "f64"], [var, Vnm_1], ['imm-i', 0]],
                                        nil,
                                        nil,
                                        nil
                                    ),
                                    Ex1_1 = xa_air_mk_inst(
                                        [[E1_1, "f64"]],
                                        "v.extract",
                                        [['imm-type', "f64"], [var, Vnm_1], ['imm-i', 1]],
                                        nil,
                                        nil,
                                        nil
                                    ),
                                    Tk1_1 = al_put(al_put(al_put(al_nth(2, Eb), Vnm_1, true), E0_1, true), E1_1, true),
                                    Lm1_1 = al_put(al_put(al_put(al_put(LaneM, Dnm, [Vnm_1, 0]), Bnm, [Vnm_1, 1]), E0_1, [Vnm_1, 0]), E1_1, [Vnm_1, 1]),
                                    Pm1_1 = al_put(al_put(PairM, (Dnm ++ ("|" ++ Bnm)), Vnm_1), (E0_1 ++ ("|" ++ E1_1)), Vnm_1),
                                    Fm1_1 = al_put(al_put(FwdM, Dnm, [var, E0_1]), Bnm, [var, E1_1]),
                                    Sm1_1 = al_put(al_put(SubM, Dnm, [var, E0_1]), Bnm, [var, E1_1]),
                                    xa_air_r2v_blk_loop(
                                        Insts,
                                        al_wrap((I + 1)),
                                        N,
                                        P0M,
                                        P1M,
                                        WantBin,
                                        Vt,
                                        Tk1_1,
                                        Lm1_1,
                                        Pm1_1,
                                        al_put(SkipB, Bnm, true),
                                        BinM,
                                        nil,
                                        Fm1_1,
                                        Sm1_1,
                                        [Ex1_1 | [Ex0_1 | al_cons(Vins, al_nth(1, Eb))]],
                                        true
                                    );
                                    false -> case (al_truthy(One) andalso
                                        (not al_null(xa_air_r2v_fop(Op))) andalso
                                        (xa_list_len(As) =:= 2) andalso
                                        al_null(xa_air_inst_attrs(Ins0)) andalso
                                        al_null(xa_air_inst_facts(Ins0))) of
                                        true -> A0 = al_nth(0, As),
                                        A1 = al_nth(1, As),
                                        K0a = xa_air_r2v_lkey(A0, LaneM, 0),
                                        K0b = xa_air_r2v_lkey(A1, LaneM, 0),
                                        K1a = xa_air_r2v_lkey(A0, LaneM, 1),
                                        K1b = xa_air_r2v_lkey(A1, LaneM, 1),
                                        HasV0 = ((not (K0a =:= nil orelse K0a =:= [])) andalso
                                            (not (K0b =:= nil orelse K0b =:= [])) andalso
                                            ((al_car(K0a) =:= vec) orelse (al_car(K0b) =:= vec))),
                                        HasV1 = ((not (K1a =:= nil orelse K1a =:= [])) andalso
                                            (not (K1b =:= nil orelse K1b =:= [])) andalso
                                            ((al_car(K1a) =:= vec) orelse (al_car(K1b) =:= vec))),
                                        Bkey1 = case al_truthy(HasV1) of
                                            true -> (Op ++ (":" ++ (al_str(al_car(K1a)) ++ (":" ++ (al_cdr(K1a) ++ ("|" ++ (al_str(al_car(K1b)) ++ (":" ++ al_cdr(K1b)))))))));
                                            false -> nil
                                        end,
                                        Hit0 = case (Bkey1 =:= nil orelse Bkey1 =:= []) of
                                            true -> nil;
                                            false -> maps:get(Bkey1, BinM, nil)
                                        end,
                                        case (not (Hit0 =:= nil orelse Hit0 =:= [])) of
                                            true -> Ea_1 = xa_air_r2v_emit_vec_op(K1a, V2ty, ("_slp_a" ++ al_str(I)), Vt, Taken, Acc),
                                            Eb_1 = xa_air_r2v_emit_vec_op(K1b, V2ty, ("_slp_b" ++ al_str(I)), Vt, al_nth(2, Ea_1), al_nth(1, Ea_1)),
                                            Vnm_2 = xa_air_opt_loop_fresh_blk("_slp_v", "", I, Vt, al_nth(2, Eb_1)),
                                            Vins_1 = xa_air_mk_inst(
                                                [[Vnm_2, V2ty]],
                                                xa_air_r2v_fop(Op),
                                                [al_nth(0, Ea_1), al_nth(0, Eb_1)],
                                                nil,
                                                nil,
                                                nil
                                            ),
                                            E0_2 = xa_air_opt_loop_fresh_blk("_slp_x0_", "", I, Vt, al_put(al_nth(2, Eb_1), Vnm_2, true)),
                                            E1_2 = xa_air_opt_loop_fresh_blk(
                                                "_slp_x1_",
                                                "",
                                                I,
                                                Vt,
                                                al_put(al_put(al_nth(2, Eb_1), Vnm_2, true), E0_2, true)
                                            ),
                                            Ex0_2 = xa_air_mk_inst(
                                                [[E0_2, "f64"]],
                                                "v.extract",
                                                [['imm-type', "f64"], [var, Vnm_2], ['imm-i', 0]],
                                                nil,
                                                nil,
                                                nil
                                            ),
                                            Ex1_2 = xa_air_mk_inst(
                                                [[E1_2, "f64"]],
                                                "v.extract",
                                                [['imm-type', "f64"], [var, Vnm_2], ['imm-i', 1]],
                                                nil,
                                                nil,
                                                nil
                                            ),
                                            Tk1_2 = al_put(al_put(al_put(al_nth(2, Eb_1), Vnm_2, true), E0_2, true), E1_2, true),
                                            Lm1_2 = al_put(al_put(al_put(al_put(LaneM, Hit0, [Vnm_2, 0]), Dnm, [Vnm_2, 1]), E0_2, [Vnm_2, 0]), E1_2, [Vnm_2, 1]),
                                            Pm1_2 = al_put(al_put(PairM, (Hit0 ++ ("|" ++ Dnm)), Vnm_2), (E0_2 ++ ("|" ++ E1_2)), Vnm_2),
                                            Fm1_2 = al_put(al_put(FwdM, Hit0, [var, E0_2]), Dnm, [var, E1_2]),
                                            Sm1_2 = al_put(SubM, Dnm, [var, E1_2]),
                                            xa_air_r2v_blk_loop(
                                                Insts,
                                                al_wrap((I + 1)),
                                                N,
                                                P0M,
                                                P1M,
                                                WantBin,
                                                Vt,
                                                Tk1_2,
                                                Lm1_2,
                                                Pm1_2,
                                                SkipB,
                                                maps:remove(Bkey1, BinM),
                                                nil,
                                                Fm1_2,
                                                Sm1_2,
                                                [Ex1_2 | [Ex0_2 | al_cons(Vins_1, al_nth(1, Eb_1))]],
                                                true
                                            );
                                            false -> case al_truthy(HasV0) of
                                                true -> Bkey0 = (Op ++ (":" ++ (al_str(al_car(K0a)) ++ (":" ++ (al_cdr(K0a) ++ ("|" ++ (al_str(al_car(K0b)) ++ (":" ++ al_cdr(K0b))))))))),
                                                xa_air_r2v_blk_loop(
                                                    Insts,
                                                    al_wrap((I + 1)),
                                                    N,
                                                    P0M,
                                                    P1M,
                                                    WantBin,
                                                    Vt,
                                                    Taken,
                                                    LaneM,
                                                    PairM,
                                                    SkipB,
                                                    al_put(BinM, Bkey0, Dnm),
                                                    nil,
                                                    FwdM,
                                                    SubM,
                                                    al_cons(Ins0, Acc),
                                                    Chg
                                                );
                                                false -> xa_air_r2v_blk_loop(
                                                    Insts,
                                                    al_wrap((I + 1)),
                                                    N,
                                                    P0M,
                                                    P1M,
                                                    WantBin,
                                                    Vt,
                                                    Taken,
                                                    LaneM,
                                                    PairM,
                                                    SkipB,
                                                    BinM,
                                                    nil,
                                                    FwdM,
                                                    SubM,
                                                    al_cons(Ins0, Acc),
                                                    Chg
                                                )
                                            end
                                        end;
                                        false -> xa_air_r2v_blk_loop(
                                            Insts,
                                            al_wrap((I + 1)),
                                            N,
                                            P0M,
                                            P1M,
                                            WantBin,
                                            Vt,
                                            Taken,
                                            LaneM,
                                            PairM,
                                            SkipB,
                                            BinM,
                                            nil,
                                            FwdM,
                                            SubM,
                                            al_cons(Ins0, Acc),
                                            Chg
                                        )
                                    end
                                end
                            end
                        end
                    end
                end
            end
    end.

% local
% -spec xa_air_r2v_blks(list(), integer(), integer(), any(), any(), any(), any(), any()) -> any().
xa_air_r2v_blks(Blocks, B, Nb, Vt, Taken, SubM, Acc, Chg) ->
    case (B >= Nb) of
        true -> [xa_air_list_to_vec(lists:reverse(Acc)), SubM, Chg];
        false ->
            Blk = al_at(Blocks, B),
            Iv = xa_air_blk_insts(Blk),
            Ni = al_len(Iv),
            Seeds = case (Ni >= 8) of
                true -> xa_air_r2v_store_seeds(Iv, 0, Ni, nil);
                false -> nil
            end,
            Dp = case (Seeds =:= nil orelse Seeds =:= []) of
                true -> nil;
                false -> xa_air_r2v_def_pos(Iv, 0, Ni, #{}, #{})
            end,
            Wr = case (Dp =:= nil orelse Dp =:= []) of
                true -> nil;
                false -> xa_air_r2v_want_walk(Seeds, al_car(Dp), al_cdr(Dp), #{}, #{}, #{}, 256)
            end,
            WantLd = case (Wr =:= nil orelse Wr =:= []) of
                true -> nil;
                false -> al_car(Wr)
            end,
            WantBin = case (Wr =:= nil orelse Wr =:= []) of
                true -> nil;
                false -> al_cdr(Wr)
            end,
            Ldms = case ((not (WantLd =:= nil orelse WantLd =:= [])) andalso (al_len(WantLd) > 0)) of
                true -> xa_air_r2v_build_ld_maps(maps:keys(WantLd), WantLd, al_cdr(Dp), Iv, Vt, #{}, #{});
                false -> nil
            end,
            R = case ((not (Ldms =:= nil orelse Ldms =:= [])) andalso (al_len(al_car(Ldms)) > 0)) of
                true ->
                    xa_air_r2v_blk_loop(
                        Iv,
                        0,
                        Ni,
                        al_car(Ldms),
                        al_cdr(Ldms),
                        WantBin,
                        Vt,
                        Taken,
                        #{},
                        #{},
                        #{},
                        #{},
                        nil,
                        #{},
                        #{},
                        nil,
                        nil
                    );
                false -> [Iv, Taken, #{}, nil]
            end,
            Nblk = case al_truthy(al_nth(3, R)) of
                true ->
                    xa_air_mk_blk(
                        B,
                        xa_air_blk_name(Blk),
                        xa_air_blk_params(Blk),
                        al_nth(0, R),
                        xa_air_blk_term(Blk),
                        xa_air_blk_attrs(Blk)
                    );
                false -> Blk
            end,
            Sm1 = case (al_len(al_nth(2, R)) =:= 0) of
                true -> SubM;
                false -> xa_air_r2m_merge_map(maps:keys(al_nth(2, R)), al_nth(2, R), SubM)
            end,
            xa_air_r2v_blks(
                Blocks,
                al_wrap((B + 1)),
                Nb,
                Vt,
                al_nth(1, R),
                Sm1,
                al_cons(Nblk, Acc),
                case Chg of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> al_nth(3, R) end
            )
    end.

xa_air_opt_r2_slp2_fn(Fn) ->
    case ((not al_truthy(xa_air_opt_loop_enabled_p(Fn))) orelse
        al_truthy(xa_air_v_has_attr_p(xa_air_fn_attrs(Fn), "opt-size"))) of
        true -> Fn;
        false ->
            Blocks = xa_air_fn_blocks(Fn),
            Nb = al_len(Blocks),
            R = xa_air_r2v_blks(Blocks, 0, Nb, xa_air_fn_valtbl(Fn), #{}, #{}, nil, nil),
            case (not al_truthy(al_nth(2, R))) of
                true -> Fn;
                false ->
                    Blks1 = al_nth(0, R),
                    Sm = al_nth(1, R),
                    case ((al_len(Sm) > 0) andalso (not al_truthy(xa_air_r2u_facts_clean_p(Fn, Blocks, Sm)))) of
                        true -> Fn;
                        false ->
                            Blks2 = case (al_len(Sm) =:= 0) of
                                true -> Blks1;
                                false -> xa_air_opt_apply_subst_blks(Blks1, 0, Nb, Sm, nil)
                            end,
                            xa_air_opt_l_cfg_dce(xa_air_opt_rebuild_fn(Fn, Blks2))
                    end
            end
    end.

%% Record derived-bound (`ubv:`/`ub8v:`) and dominating `ult` (`ul:`/`um:`) facts along one branch edge in dom-prop `ptr-m`.
xa_air_opt_dp_rel_edge(Cinfo, Pol, PtrM, Srng) ->
    case (not (is_list(Cinfo) andalso Cinfo =/= [])) of
        true -> PtrM;
        false ->
            Op0 = al_car(Cinfo),
            Op = case al_truthy(Pol) of
                true -> Op0;
                false -> xa_air_opt_l_dp_neg_cmp(Op0)
            end,
            A = al_nth(1, Cinfo),
            B = al_nth(2, Cinfo),
            case ((Op =:= "l.ult") andalso (xa_air_v_op_tag(A) =:= var) andalso (xa_air_v_op_tag(B) =:= var)) of
                true -> Ia = xa_air_v_op_arg1(A),
                Lb = xa_air_v_op_arg1(B),
                P1 = al_put(PtrM, ("ul:" ++ (Ia ++ (":" ++ Lb))), true),
                Ak = maps:get(("ak:" ++ Ia), PtrM, nil),
                Br = case (Ak =:= nil orelse Ak =:= []) of
                    true -> nil;
                    false -> maps:get(al_car(Ak), Srng, nil)
                end,
                case ((not (Ak =:= nil orelse Ak =:= [])) andalso
                    (is_list(Br) andalso Br =/= []) andalso
                    (not al_null(al_car(Br))) andalso
                    (al_car(Br) >= 0) andalso
                    (not al_null(al_cdr(Br))) andalso
                    (al_cdr(Br) =< 4611686018427387903)) of
                    true ->
                        Mk = ("um:" ++ (al_car(Ak) ++ (":" ++ Lb))),
                        Old = maps:get(Mk, P1, nil),
                        P2 = al_put(P1, ("ul:" ++ (al_car(Ak) ++ (":" ++ Lb))), true),
                        case (is_number(Old) andalso (Old >= al_cdr(Ak))) of
                            true -> P2;
                            false -> al_put(P2, Mk, al_cdr(Ak))
                        end;
                    false -> P1
                end;
                false -> case ((Op =:= "l.le") orelse (Op =:= "l.lt") orelse (Op =:= "l.ge") orelse (Op =:= "l.gt")) of
                    true -> Sw = ((Op =:= "l.ge") orelse (Op =:= "l.gt")),
                    LoOp = case al_truthy(Sw) of
                        true -> B;
                        false -> A
                    end,
                    HiOp = case al_truthy(Sw) of
                        true -> A;
                        false -> B
                    end,
                    StP = ((Op =:= "l.lt") orelse (Op =:= "l.gt")),
                    case (not ((xa_air_v_op_tag(LoOp) =:= var) andalso (xa_air_v_op_tag(HiOp) =:= var))) of
                        true -> PtrM;
                        false ->
                            An = xa_air_v_op_arg1(LoOp),
                            Bn = xa_air_v_op_arg1(HiOp),
                            Ra = maps:get(An, Srng, nil),
                            case (not ((is_list(Ra) andalso Ra =/= []) andalso (not al_null(al_car(Ra))) andalso (al_car(Ra) >= 0))) of
                                true -> PtrM;
                                false ->
                                    B8 = maps:get(("lb8:" ++ Bn), PtrM, nil),
                                    Bu = maps:get(("lb:" ++ Bn), PtrM, nil),
                                    case ((is_list(B8) andalso B8 =/= []) andalso
                                        (al_wrap((al_cdr(B8) + case al_truthy(StP) of
                                            true -> 1;
                                            false -> 0
                                        end)) >= 1)) of
                                        true -> al_put(PtrM, ("ub8v:" ++ An), al_cons(al_car(B8), al_wrap((al_cdr(B8) + case al_truthy(StP) of
    true -> 1;
    false -> 0
end))));
                                        false -> case ((is_list(Bu) andalso Bu =/= []) andalso
                                            (al_wrap((al_cdr(Bu) + case al_truthy(StP) of
                                                true -> 1;
                                                false -> 0
                                            end)) >= 1)) of
                                            true -> al_put(PtrM, ("ubv:" ++ An), al_cons(al_car(Bu), al_wrap((al_cdr(Bu) + case al_truthy(StP) of
    true -> 1;
    false -> 0
end))));
                                            false -> PtrM
                                        end
                                    end
                            end
                    end;
                    false -> PtrM
                end
            end
    end.

%% True when `iv[i..end-1]` consists exclusively of strictly pure, non-trapping scalar instructions.
% local
% -spec xa_air_r2tc_pure_prefix_p(list(), integer(), integer()) -> any().
xa_air_r2tc_pure_prefix_p(Iv, I, End) ->
    case (I >= End) of
        true -> true;
        false ->
            Op = al_str(xa_air_inst_op(al_at(Iv, I))),
            case ((Op =:= "l.val.bits") orelse
                (Op =:= "l.eq") orelse
                (Op =:= "l.ne") orelse
                (Op =:= "l.lt") orelse
                (Op =:= "l.le") orelse
                (Op =:= "l.gt") orelse
                (Op =:= "l.ge") orelse
                (Op =:= "l.add") orelse
                (Op =:= "l.sub") orelse
                (Op =:= "l.bitcast") orelse
                (Op =:= "h.const")) of
                true -> xa_air_r2tc_pure_prefix_p(Iv, al_wrap((I + 1)), End);
                false -> nil
            end
    end.

%% True when every operand in `ops` is an immediate or a direct `(var p)` belonging to entry parameter set `pset`.
% local
xa_air_r2tc_args_in_params_p(Ops, Pset) ->
    case (Ops =:= nil orelse Ops =:= []) of
        true -> true;
        false ->
            Tg = xa_air_v_op_tag(al_car(Ops)),
            case ((Tg =:= 'imm-i') orelse
                (Tg =:= 'imm-f') orelse
                (Tg =:= 'imm-nil') orelse
                (Tg =:= 'imm-t') orelse
                (Tg =:= 'imm-sym') orelse
                ((Tg =:= var) andalso maps:is_key(xa_air_v_op_arg1(al_car(Ops)), Pset))) of
                true -> xa_air_r2tc_args_in_params_p(al_cdr(Ops), Pset);
                false -> nil
            end
    end.

%% Match a self-recursive function whose entry block has a strictly pure prefix ending in `br (l.eq (l.val.bits p_k) K) base rec`
%% where `base` is empty and ends in `tailcall`/`tailcall.u` using ONLY entry parameters or immediates.
% local
xa_air_r2tc_match(Fn) ->
    Blocks = xa_air_fn_blocks(Fn),
    Nb = al_len(Blocks),
    Bi = xa_air_fn_blkidx(Fn),
    case ((Nb < 3) orelse
        al_truthy(xa_air_v_has_attr_p(xa_air_fn_attrs(Fn), "opt-size")) orelse
        al_truthy(xa_air_v_has_attr_p(xa_air_fn_attrs(Fn), "wproof-body"))) of
        true -> nil;
        false ->
            B0 = al_at(Blocks, 0),
            Iv0 = xa_air_blk_insts(B0),
            N0 = al_len(Iv0),
            Tm0 = xa_air_blk_term(B0),
            case ((Tm0 =:= nil orelse Tm0 =:= []) orelse
                (not (al_str(xa_air_term_op(Tm0)) =:= "br")) orelse
                (not al_null(xa_air_term_attrs(Tm0))) orelse
                (N0 < 2) orelse
                (N0 > 4) orelse
                (not al_truthy(xa_air_r2tc_pure_prefix_p(Iv0, 0, al_wrap((N0 - 1)))))) of
                true -> nil;
                false ->
                    Ci = al_at(Iv0, al_wrap((N0 - 1))),
                    Cop = al_str(xa_air_inst_op(Ci)),
                    Cas = xa_air_inst_args(Ci),
                    Tas = xa_air_term_args(Tm0),
                    Ok = case (Cop =:= "l.eq") of
                        true ->
                            case (xa_list_len(Cas) =:= 2) of
                                true ->
                                    case (xa_air_v_op_tag(al_nth(0, Cas)) =:= var) of
                                        true ->
                                            case (xa_air_v_op_tag(al_nth(1, Cas)) =:= 'imm-i') of
                                                true ->
                                                    case al_truthy(xa_air_s3_fixnum_p(xa_air_v_op_arg1(al_nth(1, Cas)))) of
                                                        true ->
                                                            ((xa_list_len(Tas) >= 3) andalso
                                                                (xa_air_v_op_tag(al_nth(0, Tas)) =:= var) andalso
                                                                (xa_air_v_op_arg1(al_nth(0, Tas)) =:= xa_air_v_dst_name(al_car(xa_air_inst_dsts(Ci)))) andalso
                                                                (xa_air_v_op_tag(al_nth(1, Tas)) =:= 'blk-ref') andalso
                                                                al_null(al_nth(2, al_nth(1, Tas))));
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
                    Bid = case al_truthy(Ok) of
                        true -> maps:get(al_str(xa_air_v_op_arg1(al_nth(1, Tas))), Bi, nil);
                        false -> nil
                    end,
                    Bb = case (Bid =:= nil orelse Bid =:= []) of
                        true -> nil;
                        false -> al_at(Blocks, Bid)
                    end,
                    Tmb = case (Bb =:= nil orelse Bb =:= []) of
                        true -> nil;
                        false -> xa_air_blk_term(Bb)
                    end,
                    Tcop = case (Tmb =:= nil orelse Tmb =:= []) of
                        true -> "";
                        false -> al_str(xa_air_term_op(Tmb))
                    end,
                    Pset = xa_air_opt_loop_dset(xa_air_blk_params(B0), #{}),
                    TcOk = case (not (Bb =:= nil orelse Bb =:= [])) of
                        true ->
                            case (al_len(xa_air_blk_insts(Bb)) =:= 0) of
                                true ->
                                    case (not al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(Bb), "handler"))) of
                                        true ->
                                            case (not al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(Bb), "loop-header"))) of
                                                true ->
                                                    case ((Tcop =:= "tailcall") orelse (Tcop =:= "tailcall.u")) of
                                                        true ->
                                                            case al_pairp(xa_air_term_args(Tmb)) of
                                                                true ->
                                                                    case (xa_air_v_op_tag(al_car(xa_air_term_args(Tmb))) =:= 'imm-sym') of
                                                                        true ->
                                                                            case (not (al_str(xa_air_v_op_arg1(al_car(xa_air_term_args(Tmb)))) =:= al_str(xa_air_fn_name(Fn)))) of
                                                                                true ->
                                                                                    xa_air_r2tc_args_in_params_p(al_cdr(xa_air_term_args(Tmb)), Pset);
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
                    Pidx = case al_truthy(TcOk) of
                        true -> xa_air_r2rl_param_of(xa_air_v_op_arg1(al_nth(0, Cas)), xa_air_blk_params(B0), Iv0, Iv0, 0);
                        false -> -1
                    end,
                    case (Pidx < 0) of
                        true -> nil;
                        false ->
                            [
                                Pidx,
                                xa_air_v_op_arg1(al_nth(1, Cas)),
                                xa_air_term_args(Tmb),
                                xa_air_term_attrs(Tmb),
                                Bid,
                                case (Tcop =:= "tailcall.u") of
                                    true -> "call.u";
                                    false -> "call"
                                end
                            ]
                    end
            end
    end.

% local
% -spec xa_air_r2tc_find_call(list(), integer(), integer(), any(), integer(), integer(), integer(), any()) -> any().
xa_air_r2tc_find_call(Blocks, B, Nb, Fname, Np, Nret, SkipB, InstTgts) ->
    case (B >= Nb) of
        true -> nil;
        false ->
            Blk = al_at(Blocks, B),
            case ((B =:= SkipB) orelse
                al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(Blk), "handler")) orelse
                maps:is_key(al_str(xa_air_blk_name(Blk)), InstTgts) orelse
                (not al_truthy(xa_air_r2rl_no_reg_p(xa_air_blk_insts(Blk), 0, al_len(xa_air_blk_insts(Blk)))))) of
                true -> xa_air_r2tc_find_call(Blocks, al_wrap((B + 1)), Nb, Fname, Np, Nret, SkipB, InstTgts);
                false ->
                    Iv = xa_air_blk_insts(Blk),
                    Hit = xa_air_r2tc_find_inst(Iv, 0, al_len(Iv), Fname, Np, Nret),
                    case (Hit =:= nil orelse Hit =:= []) of
                        true -> xa_air_r2tc_find_call(Blocks, al_wrap((B + 1)), Nb, Fname, Np, Nret, SkipB, InstTgts);
                        false -> al_cons(B, Hit)
                    end
            end
    end.

% local
% -spec xa_air_r2tc_find_inst(list(), integer(), integer(), any(), integer(), integer()) -> any().
xa_air_r2tc_find_inst(Insts, I, N, Fname, Np, Nret) ->
    case (I >= N) of
        true -> nil;
        false ->
            Ins = al_at(Insts, I),
            Op = al_str(xa_air_inst_op(Ins)),
            Ds = xa_air_inst_dsts(Ins),
            As = xa_air_inst_args(Ins),
            case (((Op =:= "call") orelse (Op =:= "call.u")) andalso
                (xa_list_len(Ds) =:= Nret) andalso
                al_null(xa_air_inst_facts(Ins)) andalso
                (is_list(As) andalso As =/= []) andalso
                (xa_air_v_op_tag(al_car(As)) =:= 'imm-sym') andalso
                (al_str(xa_air_v_op_arg1(al_car(As))) =:= Fname) andalso
                (xa_list_len(al_cdr(As)) =:= Np)) of
                true -> [I, Ins];
                false -> xa_air_r2tc_find_inst(Insts, al_wrap((I + 1)), N, Fname, Np, Nret)
            end
    end.

% local
% -spec xa_air_r2tc_fresh_dsts(any(), any(), integer(), any(), any(), any(), any()) -> any().
xa_air_r2tc_fresh_dsts(Ds, Pfx, K, Vt, Taken, Dacc, Vacc) ->
    case (Ds =:= nil orelse Ds =:= []) of
        true -> [lists:reverse(Dacc), lists:reverse(Vacc), Taken];
        false ->
            D = al_car(Ds),
            Nm = xa_air_opt_loop_fresh_blk(Pfx, "", K, Vt, Taken),
            xa_air_r2tc_fresh_dsts(
                al_cdr(Ds),
                Pfx,
                al_wrap((K + 1)),
                Vt,
                al_put(Taken, Nm, true),
                al_cons([Nm, xa_air_v_dst_type(D)], Dacc),
                al_cons([var, Nm], Vacc)
            )
    end.

xa_air_opt_r2_rec_tc_peel_fn(Fn) ->
    Sp = xa_air_r2tc_match(Fn),
    case (Sp =:= nil orelse Sp =:= []) of
        true -> Fn;
        false ->
            Blocks = xa_air_fn_blocks(Fn),
            Nb = al_len(Blocks),
            Vt = xa_air_fn_valtbl(Fn),
            Bi = xa_air_fn_blkidx(Fn),
            InstTgts = xa_air_dbp_inst_tgts_blks(Blocks, 0, Nb, #{}),
            Site = xa_air_r2tc_find_call(
                Blocks,
                1,
                Nb,
                al_str(xa_air_fn_name(Fn)),
                xa_list_len(xa_air_fn_params(Fn)),
                xa_list_len(xa_air_fn_rets(Fn)),
                al_nth(4, Sp),
                InstTgts
            ),
            case ((Site =:= nil orelse Site =:= []) orelse
                maps:is_key(al_str(xa_air_blk_name(al_at(Blocks, al_nth(4, Sp)))), InstTgts)) of
                true -> Fn;
                false ->
                    Pidx = al_nth(0, Sp),
                    Kval = al_nth(1, Sp),
                    TcArgs = al_nth(2, Sp),
                    TcAttrs = al_nth(3, Sp),
                    Bid = al_nth(0, Site),
                    Idx = al_nth(1, Site),
                    Cins = al_nth(2, Site),
                    Cds = xa_air_inst_dsts(Cins),
                    Cargs = al_cdr(xa_air_inst_args(Cins)),
                    Blk = al_at(Blocks, Bid),
                    Iv = xa_air_blk_insts(Blk),
                    Ni = al_len(Iv),
                    Ps0 = xa_air_blk_params(al_at(Blocks, 0)),
                    Pmap = xa_air_r2j_bind_params(Ps0, Cargs, #{}),
                    case (not al_truthy(xa_air_r2u_facts_clean_p(Fn, Blocks, Pmap))) of
                        true -> Fn;
                        false ->
                            Argk = al_nth(Pidx, Cargs),
                            IsVal = (al_str(xa_air_v_param_type(al_nth(Pidx, Ps0))) =:= "val"),
                            Vb = xa_air_opt_loop_fresh_blk("_tcb_", "", 0, Vt, #{}),
                            Cm = xa_air_opt_loop_fresh_blk("_tcc_", "", 0, Vt, al_put(#{}, Vb, true)),
                            Tk0 = al_put(al_put(#{}, Vb, true), Cm, true),
                            Df = xa_air_r2tc_fresh_dsts(Cds, "_tcf_", 0, Vt, Tk0, nil, nil),
                            Ds = xa_air_r2tc_fresh_dsts(Cds, "_tcs_", 0, Vt, al_nth(2, Df), nil, nil),
                            Fnm = xa_air_opt_loop_fresh_blk("tc_fast_", "", 0, Bi, #{}),
                            Snm = xa_air_opt_loop_fresh_blk("tc_slow_", "", 0, Bi, al_put(#{}, Fnm, true)),
                            Cnm = xa_air_opt_loop_fresh_blk("tc_cont_", "", 0, Bi, al_put(al_put(#{}, Fnm, true), Snm, true)),
                            PreIs = lists:reverse(xa_air_opt_gvn_prefix(Iv, 0, Idx, nil)),
                            ChkIs = case al_truthy(IsVal) of
                                true ->
                                    [
                                        xa_air_mk_inst([[Vb, "i64"]], "l.val.bits", [Argk], nil, nil, nil),
                                        xa_air_mk_inst([[Cm, "b1"]], "l.eq", [[var, Vb], ['imm-i', Kval]], nil, nil, nil)
                                    ];
                                false -> [xa_air_mk_inst([[Cm, "b1"]], "l.eq", [Argk, ['imm-i', Kval]], nil, nil, nil)]
                            end,
                            NbHd = xa_air_mk_blk(
                                Bid,
                                xa_air_blk_name(Blk),
                                xa_air_blk_params(Blk),
                                xa_air_list_to_vec(xa_append_fast(PreIs, ChkIs)),
                                xa_air_mk_term("br", [[var, Cm], ['blk-ref', Fnm, nil], ['blk-ref', Snm, nil]], nil, nil),
                                xa_air_blk_attrs(Blk)
                            ),
                            FArgs = al_cons(al_car(TcArgs), xa_air_opt_subst_ops(al_cdr(TcArgs), Pmap, nil)),
                            FAttrs = begin
                                Mva = xa_air_v_get_attr(xa_air_inst_attrs(Cins), "mv-exact"),
                                case ((Mva =:= nil orelse Mva =:= []) orelse (not al_null(xa_air_v_get_attr(TcAttrs, "mv-exact")))) of
                                    true -> TcAttrs;
                                    false -> al_cons(["mv-exact", Mva], TcAttrs)
                                end
                            end,
                            NbF = xa_air_mk_blk(
                                -1,
                                Fnm,
                                nil,
                                xa_air_list_to_vec([xa_air_mk_inst(al_nth(0, Df), al_nth(5, Sp), FArgs, nil, xa_air_inst_src(Cins), FAttrs)]),
                                xa_air_mk_term("jump", [['blk-ref', Cnm, al_nth(1, Df)]], nil, nil),
                                nil
                            ),
                            NbS = xa_air_mk_blk(
                                -1,
                                Snm,
                                nil,
                                xa_air_list_to_vec(
                                    [
                                        xa_air_mk_inst(
                                            al_nth(0, Ds),
                                            xa_air_inst_op(Cins),
                                            xa_air_inst_args(Cins),
                                            xa_air_inst_facts(Cins),
                                            xa_air_inst_src(Cins),
                                            xa_air_inst_attrs(Cins)
                                        )
                                    ]
                                ),
                                xa_air_mk_term("jump", [['blk-ref', Cnm, al_nth(1, Ds)]], nil, nil),
                                nil
                            ),
                            NbC = xa_air_mk_blk(
                                -1,
                                Cnm,
                                Cds,
                                xa_air_r1_vec_slice(Iv, al_wrap((Idx + 1)), Ni, nil),
                                xa_air_blk_term(Blk),
                                xa_air_r2u_strip_lh(xa_air_blk_attrs(Blk), nil)
                            ),
                            Blks1 = xa_air_r2_apply_edits(Blocks, 0, Nb, al_put(#{}, Bid, NbHd), nil),
                            xa_air_opt_l_fn_core(xa_air_opt_rebuild_fn(Fn, xa_air_opt_l_append_blks(Blks1, 0, Nb, [NbF, NbS, NbC], nil)))
                    end
            end
    end.

% -spec xa_air_r2u_ren_he_insts(list(), integer(), integer(), any(), any()) -> any().
xa_air_r2u_ren_he_insts(Iv, I, N, Vren, Acc) ->
    case (I >= N) of
        true -> xa_air_list_to_vec(lists:reverse(Acc));
        false ->
            Ins = al_at(Iv, I),
            xa_air_r2u_ren_he_insts(
                Iv,
                al_wrap((I + 1)),
                N,
                Vren,
                al_cons(xa_air_mk_inst(
                    xa_air_inst_dsts(Ins),
                    xa_air_inst_op(Ins),
                    xa_air_r2u_ren_ops(xa_air_inst_args(Ins), Vren, #{}, "", "", "", nil),
                    xa_air_inst_facts(Ins),
                    xa_air_inst_src(Ins),
                    xa_air_inst_attrs(Ins)
                ), Acc)
            )
    end.

%% True when any target in `he-blk`'s terminator jumps back into `lset` (must reject in-place `he-clone-p`).
% local
xa_air_r2u_he_reenters_ops(Ops, Lset, Bi) ->
    case (Ops =:= nil orelse Ops =:= []) of
        true -> nil;
        false -> case (xa_air_v_op_tag(al_car(Ops)) =:= 'blk-ref') of
            true -> Bid = maps:get(al_str(xa_air_v_op_arg1(al_car(Ops))), Bi, nil),
            case ((not (Bid =:= nil orelse Bid =:= [])) andalso maps:is_key(Bid, Lset)) of
                true -> true;
                false -> xa_air_r2u_he_reenters_ops(al_cdr(Ops), Lset, Bi)
            end;
            false -> case (xa_air_v_op_tag(al_car(Ops)) =:= 'sw-arm') of
                true -> xa_air_r2u_he_reenters_ops(al_cons(al_nth(2, al_car(Ops)), al_cdr(Ops)), Lset, Bi);
                false -> xa_air_r2u_he_reenters_ops(al_cdr(Ops), Lset, Bi)
            end
        end
    end.

xa_air_r2u_he_reenters_p(HeBlk, Lset, Bi) ->
    Tm = xa_air_blk_term(HeBlk),
    case (Tm =:= nil orelse Tm =:= []) of
        true -> nil;
        false -> xa_air_r2u_he_reenters_ops(xa_air_term_args(Tm), Lset, Bi)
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

