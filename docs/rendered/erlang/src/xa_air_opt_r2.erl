% [Alien pure view (erlang) | 105 fns, 0 structs | 0 effectful]
% effects: pmap=1
-module(alien_mod).
-export([xa_air_r2ss_pure_sink_p/2, xa_air_opt_r2_sched_sel_fn/1, xa_air_opt_r2_unswitch_leaf_fn/1, xa_air_opt_r2_jthread_fn/1, xa_air_opt_r2_unroll2_strided_fn/1, xa_air_opt_r2_slp2_fn/1, xa_air_opt_dp_rel_edge/4, xa_air_opt_r2_rec_tc_peel_fn/1, xa_air_r2u_ren_he_insts/5, xa_air_r2u_he_reenters_p/3, xa_air_opt_r2_hoisted_var_p/1, xa_air_opt_r2_hoisted_op_p/1, xa_air_opt_r2_pow2_exp64/1, xa_air_opt_r2_eval_bin64_arith/3, xa_air_opt_r2_rec_mul_def/8, xa_air_opt_r2_match_mul_reassoc/7, xa_air_opt_r2_emit_mul_reassoc/25, xa_air_opt_r2_kb_mul_trig_p/5, xa_air_r2g_expr_key/3, xa_air_opt_r2_dp_bw_mul_sub/4, xa_air_opt_r2_gvn_fn/1, xa_air_opt_r2_tvec_clean_fn/1, xa_air_opt_r2_selftest/0, xa_air_opt_r2_st_guards_p/0, xa_air_uiv2_fixword_src/5, xa_air_uiv2_find_sar3/4]).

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

%% Runs R2 typed-vector/counted-loop cleanups, GC-safe commutative GVN, and same-block `l.select` CSE + sinking.
xa_air_opt_r2_sched_sel_fn(Fn) ->
    Fn0 = xa_air_opt_r2_gvn_fn(xa_air_opt_r2_tvec_clean_fn(Fn)),
    case ((not al_truthy(xa_air_opt_loop_enabled_p(Fn0))) orelse
        al_truthy(xa_air_v_has_attr_p(xa_air_fn_attrs(Fn0), "ffi-export"))) of
        true -> Fn0;
        false ->
            Blocks = xa_air_fn_blocks(Fn0),
            Nb = al_len(Blocks),
            R = xa_air_r2ss_blks(Blocks, 0, Nb, #{}, nil, nil),
            case (not al_truthy(al_nth(2, R))) of
                true -> Fn0;
                false ->
                    Blks1 = al_nth(0, R),
                    Sm = al_nth(1, R),
                    case ((al_len(Sm) > 0) andalso (not al_truthy(xa_air_r2u_facts_clean_p(Fn0, Blocks, Sm)))) of
                        true -> Fn0;
                        false ->
                            Blks2 = case (al_len(Sm) =:= 0) of
                                true -> Blks1;
                                false -> xa_air_opt_apply_subst_blks(Blks1, 0, Nb, Sm, nil)
                            end,
                            xa_air_opt_rebuild_fn(Fn0, Blks2)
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

%% True when SSA name is a hoisted or CSE'd 64-bit constant (`_lhk_*` or `_c64_*`) that must never be folded back inline.
xa_air_opt_r2_hoisted_var_p(Name) ->
    case is_list(Name) of
        true ->
            case (al_len(Name) >= 5) of
                true ->
                    case string_eq_at(Name, 0, "_lhk_") of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            string_eq_at(Name, 0, "_c64_")
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% True when AIR operand references a hoisted 64-bit constant variable (`_lhk_*` or `_c64_*`).
xa_air_opt_r2_hoisted_op_p(Opnd) ->
    case (xa_air_v_op_tag(Opnd) =:= var) of
        true ->
            xa_air_opt_r2_hoisted_var_p(xa_air_v_op_arg1(Opnd));
        false -> nil
    end.

%% Base-2 exponent in 1..63 for exact wrapping 64-bit powers of two (including -2^63 === 2^63 mod 2^64), else -1.
% -spec xa_air_opt_r2_pow2_exp64(any()) -> integer().
xa_air_opt_r2_pow2_exp64(N) ->
    case ((not is_number(N)) orelse is_float(N)) of
        true -> -1;
        false -> case (N == -9223372036854775808) of
            true -> 63;
            false -> case (N < 2) of
                true -> -1;
                false -> xa_air_opt_u64_pow2_exp(N)
            end
        end
    end.

%% Wrapping signed 64-bit constant evaluation for l.add, l.sub, and l.mul using exact arbitrary-precision arithmetic.
xa_air_opt_r2_eval_bin64_arith(Opstr, A, B) ->
    case (not (al_truthy(xa_air_opt_kb_word_p(A)) andalso al_truthy(xa_air_opt_kb_word_p(B)))) of
        true -> nil;
        false -> case (Opstr =:= "l.mul") of
            true -> al_cons(true, xa_air_opt_kb_wrap((A * B)));
            false -> case (Opstr =:= "l.add") of
                true -> al_cons(true, xa_air_opt_kb_wrap((A + B)));
                false -> case (Opstr =:= "l.sub") of
                    true -> al_cons(true, xa_air_opt_kb_wrap((A - B)));
                    false -> nil
                end
            end
        end
    end.

%% Records non-hoisted wrapping `l.mul x C` shapes into `def-m` for downstream constant-multiply reassociation.
xa_air_opt_r2_rec_mul_def(DefM, D0, Opstr, A0, A1, Ca, Cb, Valtbl) ->
    case (not (Opstr =:= "l.mul")) of
        true -> DefM;
        false -> case ((xa_air_v_op_tag(A0) =:= var) andalso
            (not (Cb =:= nil orelse Cb =:= [])) andalso
            al_truthy(xa_air_opt_kb_word_p(al_cdr(Cb))) andalso
            (not al_truthy(xa_air_opt_r2_hoisted_op_p(A1))) andalso
            (al_str(xa_air_v_op_type(A0, Valtbl)) =:= "i64")) of
            true -> al_put(DefM, D0, ['mul-imm', A0, al_cdr(Cb)]);
            false -> case ((xa_air_v_op_tag(A1) =:= var) andalso
                (not (Ca =:= nil orelse Ca =:= [])) andalso
                al_truthy(xa_air_opt_kb_word_p(al_cdr(Ca))) andalso
                (not al_truthy(xa_air_opt_r2_hoisted_op_p(A0))) andalso
                (al_str(xa_air_v_op_type(A1, Valtbl)) =:= "i64")) of
                true -> al_put(DefM, D0, ['mul-imm', A1, al_cdr(Ca)]);
                false -> DefM
            end
        end
    end.

%% Classifies combined wrapping 64-bit multiplier `c` on `x-op` into `'const`, `'copy`, `'neg`, `'shl`, or `'mul`.
% local
xa_air_opt_r2_mul_combine(XOp, C) ->
    case (C == 0) of
        true -> [const, nil, 0];
        false -> case (C == 1) of
            true -> [copy, XOp, 0];
            false -> case (C == -1) of
                true -> [neg, XOp, 0];
                false -> K = xa_air_opt_r2_pow2_exp64(C),
                case (K >= 1) of
                    true -> [shl, XOp, K];
                    false -> [mul, XOp, C]
                end
            end
        end
    end.

%% Matches wrapping 64-bit `(l.mul (l.mul x C1) C2)`, `(l.mul (l.shl x k) C2)`, and `(l.mul x -1)`.
%% Never touches hoisted `_lhk_*`/`_c64_*` constants or attributed instructions.
xa_air_opt_r2_match_mul_reassoc(Opstr, A0, A1, Ca, Cb, DefM, Attrs) ->
    case ((not (Opstr =:= "l.mul")) orelse
        (not (Attrs =:= nil orelse Attrs =:= [])) orelse
        al_truthy(xa_air_opt_r2_hoisted_op_p(A0)) orelse
        al_truthy(xa_air_opt_r2_hoisted_op_p(A1))) of
        true -> nil;
        false ->
            Vf = case (xa_air_v_op_tag(A0) =:= var) of
                true ->
                    case (not (Cb =:= nil orelse Cb =:= [])) of
                        true ->
                            xa_air_opt_kb_word_p(al_cdr(Cb));
                        false -> nil
                    end;
                false -> nil
            end,
            Vs = case (not al_truthy(Vf)) of
                true ->
                    case (xa_air_v_op_tag(A1) =:= var) of
                        true ->
                            case (not (Ca =:= nil orelse Ca =:= [])) of
                                true ->
                                    xa_air_opt_kb_word_p(al_cdr(Ca));
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end,
            Vop = case al_truthy(Vf) of
                true -> A0;
                false -> case al_truthy(Vs) of
                    true -> A1;
                    false -> nil
                end
            end,
            K2 = case al_truthy(Vf) of
                true -> al_cdr(Cb);
                false -> case al_truthy(Vs) of
                    true -> al_cdr(Ca);
                    false -> nil
                end
            end,
            Dv = case (Vop =:= nil orelse Vop =:= []) of
                true -> nil;
                false -> maps:get(xa_air_v_op_arg1(Vop), DefM, nil)
            end,
            case (Vop =:= nil orelse Vop =:= []) of
                true -> nil;
                false -> case ((is_list(Dv) andalso Dv =/= []) andalso (al_car(Dv) =:= 'mul-imm')) of
                    true -> xa_air_opt_r2_mul_combine(al_nth(1, Dv), xa_air_opt_kb_wrap((al_nth(2, Dv) * K2)));
                    false -> case ((is_list(Dv) andalso Dv =/= []) andalso
                        (al_car(Dv) =:= shl) andalso
                        (al_nth(2, Dv) >= 1) andalso
                        (al_nth(2, Dv) =< 63)) of
                        true -> C = xa_air_opt_kb_wrap((xa_air_opt_kb_pow2(al_nth(2, Dv)) * K2)),
                        Pk = xa_air_opt_r2_pow2_exp64(C),
                        case (C == 0) of
                            true -> [const, nil, 0];
                            false -> case (Pk >= 1) of
                                true -> [shl, al_nth(1, Dv), Pk];
                                false -> case ((al_nth(2, Dv) < 3) andalso al_truthy(xa_air_opt_kb_imm32_p(C))) of
                                    true -> [mul, al_nth(1, Dv), C];
                                    false -> nil
                                end
                            end
                        end;
                        false -> case (K2 == -1) of
                            true -> [neg, Vop, 0];
                            false -> nil
                        end
                    end
                end
            end
    end.

%% Emits a matched wrapping constant-mul rewrite (`const`/`copy`/`neg`/`shl`/`mul`) and resumes `xa-air-opt-l-sr-insts`.
% -spec xa_air_opt_r2_emit_mul_reassoc(list(), integer(), integer(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any()) -> any().
xa_air_opt_r2_emit_mul_reassoc(Insts, I, N, Valtbl, Blocks, Tag0M, Ci64M, Cb1M, NotB1M, DefM, Subst, Ext1, TmpId, Acc, Chg, D0, Dsts, Facts, Isrc, Attrs, Ins, Fit61M, AllocM, Fstore1, Mr) ->
    Mk = al_car(Mr),
    Mx = al_nth(1, Mr),
    Mv = al_nth(2, Mr),
    case (Mk =:= const) of
        true -> Nins = xa_air_mk_inst(Dsts, "l.add", [['imm-i', Mv], ['imm-i', 0]], Facts, Isrc, Attrs),
        xa_air_opt_l_sr_insts(
            Insts,
            al_wrap((I + 1)),
            N,
            Valtbl,
            Blocks,
            case (al_mod(Mv, 8) == 0) of
                true -> al_put(Tag0M, D0, true);
                false -> Tag0M
            end,
            al_put(Ci64M, D0, Mv),
            Cb1M,
            NotB1M,
            DefM,
            al_put(Subst, D0, ['imm-i', Mv]),
            [
                case al_truthy(xa_air_l_fixnum_fits(Mv)) of
                    true -> al_put(Fit61M, D0, true);
                    false -> Fit61M
                end,
                AllocM,
                Fstore1
            ],
            TmpId,
            xa_air_opt_l_sr_acc(Insts, I, Nins, Acc, Chg, true),
            true
        );
        false -> case (Mk =:= copy) of
            true -> Cr = xa_air_opt_l_copy_to_op(D0, Mx, "i64", Valtbl, Tag0M, Ci64M, DefM, Fit61M, Subst),
            xa_air_opt_l_sr_insts(
                Insts,
                al_wrap((I + 1)),
                N,
                Valtbl,
                Blocks,
                al_nth(1, Cr),
                al_nth(2, Cr),
                Cb1M,
                NotB1M,
                al_nth(3, Cr),
                al_nth(0, Cr),
                [al_nth(4, Cr), AllocM, Fstore1],
                TmpId,
                xa_air_opt_l_sr_acc(Insts, I, Ins, Acc, Chg, true),
                true
            );
            false -> case (Mk =:= neg) of
                true -> Nins_1 = xa_air_mk_inst(Dsts, "l.sub", [['imm-i', 0], Mx], Facts, Isrc, Attrs),
                Ndef = case ((xa_air_v_op_tag(Mx) =:= var) andalso (al_str(xa_air_v_op_type(Mx, Valtbl)) =:= "i64")) of
                    true -> al_put(DefM, D0, ['mul-imm', Mx, -1]);
                    false -> DefM
                end,
                xa_air_opt_l_sr_insts(
                    Insts,
                    al_wrap((I + 1)),
                    N,
                    Valtbl,
                    Blocks,
                    Tag0M,
                    Ci64M,
                    Cb1M,
                    NotB1M,
                    Ndef,
                    Subst,
                    Ext1,
                    TmpId,
                    xa_air_opt_l_sr_acc(Insts, I, Nins_1, Acc, Chg, true),
                    true
                );
                false -> case (Mk =:= shl) of
                    true -> Nins_2 = xa_air_mk_inst(Dsts, "l.shl", [Mx, ['imm-i', Mv]], Facts, Isrc, Attrs),
                    Nt0 = case ((Mv >= 3) orelse al_truthy(xa_air_opt_l_op_tag0_p(Mx, Tag0M))) of
                        true -> al_put(Tag0M, D0, true);
                        false -> Tag0M
                    end,
                    D1 = al_put(DefM, D0, [shl, Mx, Mv]),
                    Ndef_1 = case (Mv =:= 3) of
                        true -> al_put(D1, "!s3!", true);
                        false -> D1
                    end,
                    xa_air_opt_l_sr_insts(
                        Insts,
                        al_wrap((I + 1)),
                        N,
                        Valtbl,
                        Blocks,
                        Nt0,
                        Ci64M,
                        Cb1M,
                        NotB1M,
                        Ndef_1,
                        Subst,
                        Ext1,
                        TmpId,
                        xa_air_opt_l_sr_acc(Insts, I, Nins_2, Acc, Chg, true),
                        true
                    );
                    false -> Nins_3 = xa_air_mk_inst(Dsts, "l.mul", [Mx, ['imm-i', Mv]], Facts, Isrc, Attrs),
                    Nt0_1 = case ((al_mod(Mv, 8) == 0) orelse al_truthy(xa_air_opt_l_op_tag0_p(Mx, Tag0M))) of
                        true -> al_put(Tag0M, D0, true);
                        false -> Tag0M
                    end,
                    Ndef_2 = al_put(DefM, D0, ['mul-imm', Mx, Mv]),
                    xa_air_opt_l_sr_insts(
                        Insts,
                        al_wrap((I + 1)),
                        N,
                        Valtbl,
                        Blocks,
                        Nt0_1,
                        Ci64M,
                        Cb1M,
                        NotB1M,
                        Ndef_2,
                        Subst,
                        Ext1,
                        TmpId,
                        xa_air_opt_l_sr_acc(Insts, I, Nins_3, Acc, Chg, true),
                        true
                    )
                end
            end
        end
    end.

%% True when operand `op` has a cheap local witness of trailing zero bits for triggering KB analysis on `l.mul`.
% local
xa_air_opt_r2_kb_tz_arg_p(Op, Valtbl, Blocks) ->
    Tg = xa_air_v_op_tag(Op),
    case (Tg =:= 'imm-i') of
        true -> K = xa_air_v_op_arg1(Op),
        (is_number(K) andalso (not is_float(K)) andalso (al_mod(K, 2) == 0));
        false -> case (Tg =:= var) of
            true -> Vn = xa_air_v_op_arg1(Op),
            case al_truthy(xa_air_opt_r2_hoisted_var_p(Vn)) of
                true -> nil;
                false ->
                    D = xa_air_opt_kb_def_of(Op, Valtbl, Blocks),
                    case (is_list(D) andalso D =/= []) of
                        true ->
                            begin
                                Dop = al_car(D),
                                ((Dop =:= "l.shl") orelse
                                    (Dop =:= "l.mul") orelse
                                    (Dop =:= "l.and") orelse
                                    (Dop =:= "l.val.bits"))
                            end;
                        false -> nil
                    end
            end;
            false -> nil
        end
    end.

%% Cheap KB scan trigger: returns t when `l.mul` has BOTH operands with trailing zeros so KB can fold `tz(a)+tz(b) >= 64` to 0.
% -spec xa_air_opt_r2_kb_mul_trig_p(any(), integer(), any(), any(), any()) -> any().
xa_air_opt_r2_kb_mul_trig_p(Opstr, C2, Ins, Valtbl, Blocks) ->
    case (not ((C2 =:= 109) andalso (Opstr =:= "l.mul"))) of
        true -> nil;
        false ->
            Args = xa_air_inst_args(Ins),
            case (is_list(Args) andalso Args =/= []) of
                true ->
                    case al_pairp(al_cdr(Args)) of
                        true ->
                            case al_truthy(xa_air_opt_r2_kb_tz_arg_p(al_car(Args), Valtbl, Blocks)) of
                                true ->
                                    xa_air_opt_r2_kb_tz_arg_p(al_nth(1, Args), Valtbl, Blocks);
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end
    end.

%% Lexicographic `a < b` comparison on strings in pure Stage-0 Lisp for deterministic commutative operand ordering.
% local
% -spec xa_air_r2g_str_lt(string(), string(), integer(), integer(), integer()) -> boolean().
xa_air_r2g_str_lt(A, B, I, Na, Nb) ->
    case (I >= Na) of
        true -> (Na < Nb);
        false -> case (I >= Nb) of
            true -> nil;
            false -> Ca = al_at(A, I),
            Cb = al_at(B, I),
            case (Ca < Cb) of
                true -> true;
                false -> case (Ca > Cb) of
                    true -> nil;
                    false -> xa_air_r2g_str_lt(A, B, al_wrap((I + 1)), Na, Nb)
                end
            end
        end
    end.

%% Self-delimiting key fragment for one scalar AIR-L operand (`var` or `imm-i`), else nil.
% local
xa_air_r2g_opnd_key(O) ->
    Tg = xa_air_v_op_tag(O),
    case (Tg =:= var) of
        true -> Vn = xa_air_v_op_arg1(O),
        case is_list(Vn) of
            true -> ("v" ++ al_str(al_len(Vn)) ++ ":" ++ Vn);
            false -> nil
        end;
        false -> case (Tg =:= 'imm-i') of
            true -> V = xa_air_v_op_arg1(O),
            case (is_number(V) andalso (not is_float(V))) of
                true -> ("i" ++ al_str(V) ++ ";");
                false -> nil
            end;
            false -> nil
        end
    end.

%% True when binary scalar op is commutative (`l.mul`, `l.xor`, `l.or`, `l.and`, `l.add`, `l.eq`, `l.ne`).
% local
xa_air_r2g_comm_p(Op) ->
    ((Op =:= "l.mul") orelse
        (Op =:= "l.xor") orelse
        (Op =:= "l.or") orelse
        (Op =:= "l.and") orelse
        (Op =:= "l.add") orelse
        (Op =:= "l.eq") orelse
        (Op =:= "l.ne")).

%% Canonical GVN key for same-block `b1` comparisons (`l.eq`/`l.ne`/`l.lt`..`l.uge`) feeding `l.select` CSE.
% local
xa_air_r2g_cmp_key(Op, Args) ->
    case (not ((xa_list_len(Args) =:= 2) andalso
        ((Op =:= "l.eq") orelse
            (Op =:= "l.ne") orelse
            (Op =:= "l.lt") orelse
            (Op =:= "l.le") orelse
            (Op =:= "l.gt") orelse
            (Op =:= "l.ge") orelse
            (Op =:= "l.ult") orelse
            (Op =:= "l.ule") orelse
            (Op =:= "l.ugt") orelse
            (Op =:= "l.uge")))) of
        true -> nil;
        false ->
            K0 = xa_air_r2g_opnd_key(al_nth(0, Args)),
            K1 = xa_air_r2g_opnd_key(al_nth(1, Args)),
            case ((K0 =:= nil orelse K0 =:= []) orelse (K1 =:= nil orelse K1 =:= [])) of
                true -> nil;
                false -> case (al_truthy(xa_air_r2g_comm_p(Op)) andalso
                    al_truthy(xa_air_r2g_str_lt(K1, K0, 0, al_len(K1), al_len(K0)))) of
                    true -> ("#cmp|" ++ Op ++ "|" ++ K1 ++ "|" ++ K0);
                    false -> ("#cmp|" ++ Op ++ "|" ++ K0 ++ "|" ++ K1)
                end
            end
    end.

%% Canonical GVN key for `l.mul`, `l.xor`, `l.or`, `l.and`, `l.shl`, `l.shr`, `l.sar`, `l.add`, `l.sub`, or `l.select`.
xa_air_r2g_expr_key(Op, Args, AllowAddSel) ->
    case (al_truthy(AllowAddSel) andalso (Op =:= "l.select") andalso (xa_list_len(Args) =:= 3)) of
        true -> K0 = xa_air_r2g_opnd_key(al_nth(0, Args)),
        K1 = xa_air_r2g_opnd_key(al_nth(1, Args)),
        K2 = xa_air_r2g_opnd_key(al_nth(2, Args)),
        case ((K0 =:= nil orelse K0 =:= []) orelse
            (K1 =:= nil orelse K1 =:= []) orelse
            (K2 =:= nil orelse K2 =:= [])) of
            true -> nil;
            false -> ("#sel|" ++ K0 ++ "|" ++ K1 ++ "|" ++ K2)
        end;
        false -> case (not (xa_list_len(Args) =:= 2)) of
            true -> nil;
            false -> case (not ((Op =:= "l.mul") orelse
                (Op =:= "l.xor") orelse
                (Op =:= "l.or") orelse
                (Op =:= "l.and") orelse
                (Op =:= "l.shl") orelse
                (Op =:= "l.shr") orelse
                (Op =:= "l.sar") orelse
                (al_truthy(AllowAddSel) andalso ((Op =:= "l.add") orelse (Op =:= "l.sub"))))) of
                true -> nil;
                false -> case ((Op =:= "l.add") andalso
                    (xa_air_v_op_tag(al_nth(0, Args)) =:= 'imm-i') andalso
                    (al_nth(1, Args) =:= ['imm-i', 0])) of
                    true -> nil;
                    false -> K0_1 = xa_air_r2g_opnd_key(al_nth(0, Args)),
                    K1_1 = xa_air_r2g_opnd_key(al_nth(1, Args)),
                    case ((K0_1 =:= nil orelse K0_1 =:= []) orelse (K1_1 =:= nil orelse K1_1 =:= [])) of
                        true -> nil;
                        false -> case (al_truthy(xa_air_r2g_comm_p(Op)) andalso
                            al_truthy(xa_air_r2g_str_lt(K1_1, K0_1, 0, al_len(K1_1), al_len(K0_1)))) of
                            true -> ("#bw|" ++ Op ++ "|" ++ K1_1 ++ "|" ++ K0_1);
                            false -> ("#bw|" ++ Op ++ "|" ++ K0_1 ++ "|" ++ K1_1)
                        end
                    end
                end
            end
        end
    end.

%% Dom-prop fast-sub hook extending AIR-L GVN to `l.mul`, `l.xor`, `l.or`, `l.shr` (commutative canonicalized).
%% Leaves `l.shl`/`l.sar`/`l.and` intact for pre-R2 `uiv2`/`r1-bce-win`/`r2-post-dom` pattern matchers; all 7 ops
%% (`l.mul`, `l.xor`, `l.shr`, `l.shl`, `l.or`, `l.and`, `l.sar`) are GVN'd post-`uiv2` by `xa-air-opt-r2-gvn-fn`.
xa_air_opt_r2_dp_bw_mul_sub(Op, Args, Valtbl, AddM0) ->
    case (not ((Op =:= "l.mul") orelse (Op =:= "l.xor") orelse (Op =:= "l.or") orelse (Op =:= "l.shr"))) of
        true -> nil;
        false ->
            K = xa_air_r2g_expr_key(Op, Args, nil),
            case (K =:= nil orelse K =:= []) of
                true -> nil;
                false ->
                    Hit = maps:get(K, AddM0, nil),
                    case (Hit =:= nil orelse Hit =:= []) of
                        true -> al_cons(rec, K);
                        false -> al_cons(hit, Hit)
                    end
            end
    end.

%% Intersects two availability maps, retaining `k -> v` only when both maps bind `k` to the exact same SSA name `v`.
% local
xa_air_r2g_inter_ks(Ks, M1, M2, Out) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Out;
        false ->
            K = al_car(Ks),
            V1 = maps:get(K, M1, nil),
            V2 = maps:get(K, M2, nil),
            xa_air_r2g_inter_ks(
                al_cdr(Ks),
                M1,
                M2,
                case ((not (V2 =:= nil orelse V2 =:= [])) andalso (V1 =:= V2)) of
                    true -> al_put(Out, K, V1);
                    false -> Out
                end
            )
    end.

%% Joins predecessor exit availability maps for a non-loop-header block; returns `(map)` if any predecessor is unvisited.
% local
xa_air_r2g_join_preds(Ps, ExitM, Acc) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true ->
            case (Acc =:= nil orelse Acc =:= []) of
                true -> #{};
                false -> Acc
            end;
        false ->
            Em = maps:get(al_car(Ps), ExitM, nil),
            case ((Em =:= nil orelse Em =:= []) orelse (al_len(Em) =:= 0)) of
                true -> #{};
                false -> case (Acc =:= nil orelse Acc =:= []) of
                    true -> xa_air_r2g_join_preds(al_cdr(Ps), ExitM, Em);
                    false -> N1 = al_len(Acc),
                    N2 = al_len(Em),
                    Nx = case (N1 =< N2) of
                        true -> xa_air_r2g_inter_ks(maps:keys(Acc), Acc, Em, #{});
                        false -> xa_air_r2g_inter_ks(maps:keys(Em), Em, Acc, #{})
                    end,
                    case (al_len(Nx) =:= 0) of
                        true -> #{};
                        false -> xa_air_r2g_join_preds(al_cdr(Ps), ExitM, Nx)
                    end
                end
            end
    end.

%% Scans one block for GC-call-free commutative bitwise/mul/shift/select GVN; wipes `av` and `b1-av` at every call/alloc/safepoint.
% local
% -spec xa_air_r2g_insts(list(), integer(), integer(), any(), any(), any(), any(), any()) -> any().
xa_air_r2g_insts(Insts, I, N, Av, B1Av, Subst, Acc, Chg) ->
    case (I >= N) of
        true ->
            [
                case al_truthy(Chg) of
                    true -> xa_air_list_to_vec(lists:reverse(Acc));
                    false -> Insts
                end,
                Av,
                Subst,
                Chg
            ];
        false ->
            Ins0 = al_at(Insts, I),
            Ins = case (al_len(Subst) =:= 0) of
                true -> Ins0;
                false -> xa_air_opt_subst_inst(Ins0, Subst)
            end,
            SubChg = (not (Ins =:= Ins0)),
            Op = xa_air_opt_licm_opstr(xa_air_inst_op(Ins)),
            Attrs = xa_air_inst_attrs(Ins),
            Facts = xa_air_inst_facts(Ins),
            Dsts = xa_air_inst_dsts(Ins),
            One = ((is_list(Dsts) andalso Dsts =/= []) andalso al_null(al_cdr(Dsts))),
            D0 = case al_truthy(One) of
                true -> xa_air_v_dst_name(al_car(Dsts));
                false -> nil
            end,
            Dty = case al_truthy(One) of
                true -> al_str(xa_air_v_dst_type(al_car(Dsts)));
                false -> ""
            end,
            KeepAcc = case al_truthy(Chg) of
                true -> al_cons(Ins, Acc);
                false -> case al_truthy(SubChg) of
                    true -> al_cons(Ins, xa_air_opt_gvn_prefix(Insts, 0, I, nil));
                    false -> nil
                end
            end,
            case (not al_truthy(xa_air_opt_l_dp_noncall_nogc_p(Op, Attrs))) of
                true -> xa_air_r2g_insts(
                    Insts,
                    al_wrap((I + 1)),
                    N,
                    #{},
                    #{},
                    Subst,
                    KeepAcc,
                    case Chg of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> SubChg end
                );
                false -> case (al_truthy(One) andalso
                    (Dty =:= "i64") andalso
                    (Facts =:= nil orelse Facts =:= []) andalso
                    (Attrs =:= nil orelse Attrs =:= []) andalso
                    (not al_truthy(xa_air_opt_r2_hoisted_var_p(D0)))) of
                    true -> K = xa_air_r2g_expr_key(Op, xa_air_inst_args(Ins), true),
                    Hit = case (K =:= nil orelse K =:= []) of
                        true -> nil;
                        false -> maps:get(K, Av, nil)
                    end,
                    case (not (Hit =:= nil orelse Hit =:= [])) of
                        true -> xa_air_r2g_insts(
                            Insts,
                            al_wrap((I + 1)),
                            N,
                            Av,
                            B1Av,
                            al_put(Subst, D0, [var, Hit]),
                            case al_truthy(Chg) of
                                true -> Acc;
                                false -> xa_air_opt_gvn_prefix(Insts, 0, I, nil)
                            end,
                            true
                        );
                        false -> case (not (K =:= nil orelse K =:= [])) of
                            true -> xa_air_r2g_insts(
                                Insts,
                                al_wrap((I + 1)),
                                N,
                                al_put(Av, K, D0),
                                B1Av,
                                Subst,
                                KeepAcc,
                                case Chg of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> SubChg end
                            );
                            false -> xa_air_r2g_insts(
                                Insts,
                                al_wrap((I + 1)),
                                N,
                                Av,
                                B1Av,
                                Subst,
                                KeepAcc,
                                case Chg of AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3; _ -> SubChg end
                            )
                        end
                    end;
                    false -> case (al_truthy(One) andalso
                        (Dty =:= "b1") andalso
                        (Facts =:= nil orelse Facts =:= []) andalso
                        (Attrs =:= nil orelse Attrs =:= [])) of
                        true -> K_1 = xa_air_r2g_cmp_key(Op, xa_air_inst_args(Ins)),
                        Hit_1 = case (K_1 =:= nil orelse K_1 =:= []) of
                            true -> nil;
                            false -> maps:get(K_1, B1Av, nil)
                        end,
                        case (not (Hit_1 =:= nil orelse Hit_1 =:= [])) of
                            true -> xa_air_r2g_insts(
                                Insts,
                                al_wrap((I + 1)),
                                N,
                                Av,
                                B1Av,
                                al_put(Subst, D0, [var, Hit_1]),
                                case al_truthy(Chg) of
                                    true -> Acc;
                                    false -> xa_air_opt_gvn_prefix(Insts, 0, I, nil)
                                end,
                                true
                            );
                            false -> case (not (K_1 =:= nil orelse K_1 =:= [])) of
                                true -> xa_air_r2g_insts(
                                    Insts,
                                    al_wrap((I + 1)),
                                    N,
                                    Av,
                                    al_put(B1Av, K_1, D0),
                                    Subst,
                                    KeepAcc,
                                    case Chg of AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4; _ -> SubChg end
                                );
                                false -> xa_air_r2g_insts(
                                    Insts,
                                    al_wrap((I + 1)),
                                    N,
                                    Av,
                                    B1Av,
                                    Subst,
                                    KeepAcc,
                                    case Chg of AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5; _ -> SubChg end
                                )
                            end
                        end;
                        false -> xa_air_r2g_insts(
                            Insts,
                            al_wrap((I + 1)),
                            N,
                            Av,
                            B1Av,
                            Subst,
                            KeepAcc,
                            case Chg of AlOr_6 when AlOr_6 =/= nil, AlOr_6 =/= false -> AlOr_6; _ -> SubChg end
                        )
                    end
                end
            end
    end.

%% Walks RPO blocks running `xa-air-r2g-insts` on non-cold blocks without ever stretching raw `i64` across calls/GC.
% local
% -spec xa_air_r2g_rpo(any(), list(), any(), any(), any(), any(), any(), any()) -> any().
xa_air_r2g_rpo(Rpo, Blocks, PredsM, InstTgts, ExitM, Subst, Edits, Chg) ->
    case (Rpo =:= nil orelse Rpo =:= []) of
        true -> [Edits, Subst, Chg];
        false ->
            B = al_car(Rpo),
            Blk = al_at(Blocks, B),
            Bat = xa_air_blk_attrs(Blk),
            Bnm = al_str(xa_air_blk_name(Blk)),
            ColdP = case xa_air_v_has_attr_p(Bat, "cold") of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    xa_air_v_has_attr_p(Bat, "pwf-cold")
            end,
            ResetP = case (B =:= 0) of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    case ColdP of
                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                        _ ->
                            case xa_air_v_has_attr_p(Bat, "handler") of
                                AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                _ ->
                                    case xa_air_v_has_attr_p(Bat, "loop-header") of
                                        AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5;
                                        _ ->
                                            maps:is_key(Bnm, InstTgts)
                                    end
                            end
                    end
            end,
            Av0 = case al_truthy(ResetP) of
                true -> #{};
                false -> xa_air_r2g_join_preds(maps:get(B, PredsM, nil), ExitM, nil)
            end,
            Iv = xa_air_blk_insts(Blk),
            case al_truthy(ColdP) of
                true -> xa_air_r2g_rpo(al_cdr(Rpo), Blocks, PredsM, InstTgts, al_put(ExitM, B, #{}), Subst, Edits, Chg);
                false ->
                    R = xa_air_r2g_insts(Iv, 0, al_len(Iv), Av0, #{}, Subst, nil, nil),
                    Tm0 = xa_air_blk_term(Blk),
                    Tm1 = case ((Tm0 =:= nil orelse Tm0 =:= []) orelse (al_len(al_nth(2, R)) =:= 0)) of
                        true -> Tm0;
                        false -> xa_air_opt_subst_term(Tm0, al_nth(2, R))
                    end,
                    Bchg = case al_nth(3, R) of
                        AlOr_6 when AlOr_6 =/= nil, AlOr_6 =/= false -> AlOr_6;
                        _ ->
                            (not (Tm1 =:= Tm0))
                    end,
                    Ed1 = case al_truthy(Bchg) of
                        true -> al_put(Edits, B, xa_air_mk_blk(B, xa_air_blk_name(Blk), xa_air_blk_params(Blk), al_nth(0, R), Tm1, Bat));
                        false -> Edits
                    end,
                    xa_air_r2g_rpo(
                        al_cdr(Rpo),
                        Blocks,
                        PredsM,
                        InstTgts,
                        al_put(ExitM, B, al_nth(1, R)),
                        al_nth(2, R),
                        Ed1,
                        case Chg of AlOr_7 when AlOr_7 =/= nil, AlOr_7 =/= false -> AlOr_7; _ -> Bchg end
                    )
            end
    end.

%% Post-`uiv2`/post-`r2u` R2 AIR-L GVN for commutative `l.mul`/`l.xor`/`l.or`/`l.and`/`l.add` + shifts/sub/select.
%% Strictly restricts cross-block reuse to GC-call-free dominating paths (R1-safe on x86-64 and AArch64).
xa_air_opt_r2_gvn_fn(Fn) ->
    case ((not al_truthy(xa_air_opt_loop_enabled_p(Fn))) orelse
        al_truthy(xa_air_v_has_attr_p(xa_air_fn_attrs(Fn), "ffi-export"))) of
        true -> Fn;
        false ->
            Blocks = xa_air_fn_blocks(Fn),
            Nb = al_len(Blocks),
            case (Nb =:= 0) of
                true -> Fn;
                false ->
                    Blkidx = xa_air_fn_blkidx(Fn),
                    Pri = case (Nb =:= 1) of
                        true -> [#{}, [0], al_put(#{}, 0, 0)];
                        false -> xa_air_opt_blks_pri(Blocks, Blkidx)
                    end,
                    InstTgts = xa_air_dbp_inst_tgts_blks(Blocks, 0, Nb, #{}),
                    R = xa_air_r2g_rpo(al_nth(1, Pri), Blocks, al_nth(0, Pri), InstTgts, #{}, #{}, #{}, nil),
                    case (not al_truthy(al_nth(2, R))) of
                        true -> Fn;
                        false ->
                            Sm = al_nth(1, R),
                            case ((al_len(Sm) > 0) andalso (not al_truthy(xa_air_r2u_facts_clean_p(Fn, Blocks, Sm)))) of
                                true -> Fn;
                                false ->
                                    B0 = xa_air_opt_h_merge_blks(Blocks, 0, Nb, al_nth(0, R), nil),
                                    B1 = case (al_len(Sm) =:= 0) of
                                        true -> B0;
                                        false -> xa_air_opt_apply_subst_blks(B0, 0, Nb, Sm, nil)
                                    end,
                                    xa_air_opt_dce_fn(xa_air_opt_rebuild_fn_bi(Fn, B1, Blkidx))
                            end
                    end
            end
    end.

%% Collects single-dst instruction defs (`def-m`) and packed-vector length loads (`plen-m`) across all blocks.
% local
% -spec xa_air_r2t_prescan_is(list(), integer(), integer(), any(), any(), any()) -> any().
xa_air_r2t_prescan_is(Insts, I, N, Valtbl, DefM, PlenM) ->
    case (I >= N) of
        true -> al_cons(DefM, PlenM);
        false ->
            Ins = al_at(Insts, I),
            Ds = xa_air_inst_dsts(Ins),
            One = ((is_list(Ds) andalso Ds =/= []) andalso al_null(al_cdr(Ds))),
            D0 = case al_truthy(One) of
                true -> xa_air_v_dst_name(al_car(Ds));
                false -> nil
            end,
            Op = case al_truthy(One) of
                true -> xa_air_opt_licm_opstr(xa_air_inst_op(Ins));
                false -> ""
            end,
            Args = case al_truthy(One) of
                true -> xa_air_inst_args(Ins);
                false -> nil
            end,
            Dm1 = case al_truthy(One) of
                true -> al_put(DefM, D0, Ins);
                false -> DefM
            end,
            IsPlen = case al_truthy(One) of
                true ->
                    case (Op =:= "l.load") of
                        true ->
                            case (xa_list_len(Args) =:= 3) of
                                true ->
                                    case (xa_air_v_op_tag(al_nth(0, Args)) =:= 'imm-type') of
                                        true ->
                                            case (al_str(xa_air_v_op_arg1(al_nth(0, Args))) =:= "i64") of
                                                true ->
                                                    case (xa_air_v_op_tag(al_nth(1, Args)) =:= var) of
                                                        true ->
                                                            case (al_nth(2, Args) =:= ['imm-i', 3]) of
                                                                true ->
                                                                    xa_air_opt_licm_pvec_kind_p(xa_air_v_val_facts(xa_air_v_op_arg1(al_nth(1, Args)), Valtbl));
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
            xa_air_r2t_prescan_is(
                Insts,
                al_wrap((I + 1)),
                N,
                Valtbl,
                Dm1,
                case al_truthy(IsPlen) of
                    true -> al_put(PlenM, D0, true);
                    false -> PlenM
                end
            )
    end.

%% Block loop for `xa-air-r2t-prescan-is`.
% local
% -spec xa_air_r2t_prescan(list(), integer(), integer(), any(), any(), any()) -> any().
xa_air_r2t_prescan(Blocks, B, Nb, Valtbl, DefM, PlenM) ->
    case (B >= Nb) of
        true -> al_cons(DefM, PlenM);
        false ->
            Iv = xa_air_blk_insts(al_at(Blocks, B)),
            R = xa_air_r2t_prescan_is(Iv, 0, al_len(Iv), Valtbl, DefM, PlenM),
            xa_air_r2t_prescan(Blocks, al_wrap((B + 1)), Nb, Valtbl, al_car(R), al_cdr(R))
    end.

%% True when `vn` is provably bounded `|vn| <= lim` (used for overflow-free `(x + 8*k) >> 3` and narrowing folds).
% local
xa_air_r2t_bounded_p(Vn, DefM, Valtbl, BndM, Lim) ->
    case maps:is_key(Vn, BndM) of
        true -> (Lim >= 1125899906842624);
        false -> Ins = maps:get(Vn, DefM, nil),
        case (Ins =:= nil orelse Ins =:= []) of
            true -> nil;
            false ->
                Op = xa_air_opt_licm_opstr(xa_air_inst_op(Ins)),
                As = xa_air_inst_args(Ins),
                case (((Op =:= "l.zext") orelse (Op =:= "l.sext")) andalso (xa_list_len(As) =:= 2)) of
                    true -> W = xa_air_opt_kb_width(xa_air_v_op_type(al_nth(1, As), Valtbl)),
                    ((W > 0) andalso (Lim >= 4294967295));
                    false -> case ((Op =:= "l.and") andalso (xa_list_len(As) =:= 2)) of
                        true -> K = case (xa_air_v_op_tag(al_nth(1, As)) =:= 'imm-i') of
                            true -> xa_air_v_op_arg1(al_nth(1, As));
                            false -> case (xa_air_v_op_tag(al_nth(0, As)) =:= 'imm-i') of
                                true -> xa_air_v_op_arg1(al_nth(0, As));
                                false -> nil
                            end
                        end,
                        (is_number(K) andalso (not is_float(K)) andalso (K >= 0) andalso (K =< Lim));
                        false -> case ((Op =:= "l.val.bits") andalso
                            (is_list(As) andalso As =/= []) andalso
                            (xa_air_v_op_tag(al_car(As)) =:= var)) of
                            true -> Fs = xa_air_v_val_facts(xa_air_v_op_arg1(al_car(As)), Valtbl),
                            Rg = case al_truthy(xa_air_v_has_fact_p(Fs, "fix")) of
                                true -> xa_air_opt_kb_param_rng(Fs);
                                false -> nil
                            end,
                            ((is_list(Rg) andalso Rg =/= []) andalso
                                ((al_car(Rg) * 8) >= (0 - Lim)) andalso
                                ((al_cdr(Rg) * 8) =< Lim));
                            false -> case ((Op =:= "l.shl") andalso
                                (xa_list_len(As) =:= 2) andalso
                                (xa_air_v_op_tag(al_nth(0, As)) =:= var) andalso
                                (al_nth(1, As) =:= ['imm-i', 3])) of
                                true -> xa_air_r2t_bounded_p(xa_air_v_op_arg1(al_nth(0, As)), DefM, Valtbl, BndM, al_div(Lim, 8));
                                false -> nil
                            end
                        end
                    end
                end
        end
    end.

%% True when `vn` is provably in signed `i32` (`[-2^31, 2^31-1]`) or unsigned `[0, hi]` range.
% local
xa_air_r2t_in_range_p(Vn, DefM, Valtbl, SignedI32, Hi) ->
    Ins = maps:get(Vn, DefM, nil),
    case (Ins =:= nil orelse Ins =:= []) of
        true -> nil;
        false ->
            Op = xa_air_opt_licm_opstr(xa_air_inst_op(Ins)),
            As = xa_air_inst_args(Ins),
            case ((Op =:= "l.zext") andalso (xa_list_len(As) =:= 2)) of
                true -> W = xa_air_opt_kb_width(xa_air_v_op_type(al_nth(1, As), Valtbl)),
                ((W > 0) andalso ((xa_air_opt_kb_pow2(W) - 1) =< Hi));
                false -> case (al_truthy(SignedI32) andalso (Op =:= "l.sext") andalso (xa_list_len(As) =:= 2)) of
                    true -> W_1 = xa_air_opt_kb_width(xa_air_v_op_type(al_nth(1, As), Valtbl)),
                    ((W_1 > 0) andalso (W_1 =< 32));
                    false -> case ((Op =:= "l.and") andalso (xa_list_len(As) =:= 2)) of
                        true -> K = case (xa_air_v_op_tag(al_nth(1, As)) =:= 'imm-i') of
                            true -> xa_air_v_op_arg1(al_nth(1, As));
                            false -> case (xa_air_v_op_tag(al_nth(0, As)) =:= 'imm-i') of
                                true -> xa_air_v_op_arg1(al_nth(0, As));
                                false -> nil
                            end
                        end,
                        (is_number(K) andalso (not is_float(K)) andalso (K >= 0) andalso (K =< Hi));
                        false -> nil
                    end
                end
            end
    end.

%% True when `vn` has low 3 bits provably zero (`l.and _ (8*m)` or `l.val.bits` of `fix`).
% local
xa_air_r2t_tag0_p(Vn, DefM, Valtbl) ->
    Ins = maps:get(Vn, DefM, nil),
    case (Ins =:= nil orelse Ins =:= []) of
        true -> nil;
        false ->
            Op = xa_air_opt_licm_opstr(xa_air_inst_op(Ins)),
            As = xa_air_inst_args(Ins),
            case ((Op =:= "l.val.bits") andalso
                (is_list(As) andalso As =/= []) andalso
                (xa_air_v_op_tag(al_car(As)) =:= var)) of
                true -> xa_air_v_has_fact_p(xa_air_v_val_facts(xa_air_v_op_arg1(al_car(As)), Valtbl), "fix");
                false -> case ((Op =:= "l.and") andalso (xa_list_len(As) =:= 2)) of
                    true -> K = case (xa_air_v_op_tag(al_nth(1, As)) =:= 'imm-i') of
                        true -> xa_air_v_op_arg1(al_nth(1, As));
                        false -> case (xa_air_v_op_tag(al_nth(0, As)) =:= 'imm-i') of
                            true -> xa_air_v_op_arg1(al_nth(0, As));
                            false -> nil
                        end
                    end,
                    (is_number(K) andalso (not is_float(K)) andalso (al_mod(K, 8) == 0));
                    false -> nil
                end
            end
    end.

%% Matches `(l.add (var x) (i c))` / `(l.add (i c) (var x))` / `(l.sub (var x) (i c))` with `c = 8*k`, `|c| <= 2^56`.
%% Returns `(cons xn k)` or nil.
% local
xa_air_r2t_match_add8k(Ins) ->
    case (Ins =:= nil orelse Ins =:= []) of
        true -> nil;
        false ->
            Op = xa_air_opt_licm_opstr(xa_air_inst_op(Ins)),
            As = xa_air_inst_args(Ins),
            case (not (((Op =:= "l.add") orelse (Op =:= "l.sub")) andalso (xa_list_len(As) =:= 2))) of
                true -> nil;
                false ->
                    A0 = al_nth(0, As),
                    A1 = al_nth(1, As),
                    P = case ((xa_air_v_op_tag(A0) =:= var) andalso (xa_air_v_op_tag(A1) =:= 'imm-i')) of
                        true -> al_cons(xa_air_v_op_arg1(A0), case (Op =:= "l.sub") of
    true -> (0 - xa_air_v_op_arg1(A1));
    false -> xa_air_v_op_arg1(A1)
end);
                        false -> case ((Op =:= "l.add") andalso
                            (xa_air_v_op_tag(A1) =:= var) andalso
                            (xa_air_v_op_tag(A0) =:= 'imm-i')) of
                            true -> al_cons(xa_air_v_op_arg1(A1), xa_air_v_op_arg1(A0));
                            false -> nil
                        end
                    end,
                    case ((is_list(P) andalso P =/= []) andalso
                        is_number(al_cdr(P)) andalso
                        (not is_float(al_cdr(P))) andalso
                        (al_mod(al_cdr(P), 8) == 0) andalso
                        (al_cdr(P) >= -72057594037927936) andalso
                        (al_cdr(P) =< 72057594037927936)) of
                        true -> al_cons(al_car(P), al_div(al_cdr(P), 8));
                        false -> nil
                    end
            end
    end.

%% Counts all uses of SSA variable `vn` across instructions and terminators of `blocks[b..nb)`.
% local
% -spec xa_air_r2t_total_uses(list(), integer(), integer(), any(), integer()) -> integer().
xa_air_r2t_total_uses(Blocks, B, Nb, Vn, Acc) ->
    case (B >= Nb) of
        true -> Acc;
        false ->
            Blk = al_at(Blocks, B),
            Iv = xa_air_blk_insts(Blk),
            A1 = xa_air_r2t_uses_is(Iv, 0, al_len(Iv), Vn, Acc),
            Tm = xa_air_blk_term(Blk),
            A2 = case (Tm =:= nil orelse Tm =:= []) of
                true -> A1;
                false -> xa_air_uiv_count_ops(xa_air_term_args(Tm), Vn, A1)
            end,
            xa_air_r2t_total_uses(Blocks, al_wrap((B + 1)), Nb, Vn, A2)
    end.

%% Counts uses of `vn` across `insts[i..n)`.
% local
% -spec xa_air_r2t_uses_is(list(), integer(), integer(), any(), integer()) -> integer().
xa_air_r2t_uses_is(Insts, I, N, Vn, Acc) ->
    case (I >= N) of
        true -> Acc;
        false ->
            xa_air_r2t_uses_is(
                Insts,
                al_wrap((I + 1)),
                N,
                Vn,
                xa_air_uiv_count_ops(xa_air_inst_args(al_at(Insts, I)), Vn, Acc)
            )
    end.

%% True when instruction `ins` is a single-occurrence foldable `l.loadx`/`l.storex` index use of `vn` with `0 <= d + k*sc <= 4095`.
% local
% -spec xa_air_r2t_foldable_memx_p(any(), any(), any()) -> boolean().
xa_air_r2t_foldable_memx_p(Ins, Vn, K) ->
    Op = xa_air_opt_licm_opstr(xa_air_inst_op(Ins)),
    Args = xa_air_inst_args(Ins),
    Al = xa_list_len(Args),
    IsLd = (Op =:= "l.loadx"),
    IsSt = (Op =:= "l.storex"),
    case (al_truthy(IsLd) orelse al_truthy(IsSt)) of
        true ->
            case al_null(xa_air_inst_facts(Ins)) of
                true ->
                    case al_null(xa_air_inst_attrs(Ins)) of
                        true ->
                            case al_truthy(case al_truthy(IsLd) of
                                true -> ((Al =:= 4) orelse (Al =:= 5));
                                false -> ((Al =:= 5) orelse (Al =:= 6))
                            end) of
                                true ->
                                    case (xa_air_v_op_tag(al_nth(0, Args)) =:= 'imm-type') of
                                        true ->
                                            case (xa_air_v_op_tag(al_nth(2, Args)) =:= var) of
                                                true ->
                                                    case (xa_air_v_op_arg1(al_nth(2, Args)) =:= Vn) of
                                                        true ->
                                                            case (xa_air_v_op_tag(al_nth(3, Args)) =:= 'imm-i') of
                                                                true ->
                                                                    case (not al_truthy(xa_air_uiv_ops_mention_p([al_nth(1, Args)], Vn, "__none__"))) of
                                                                        true ->
                                                                            case (al_truthy(IsLd) orelse
                                                                                (not al_truthy(xa_air_uiv_ops_mention_p(
                                                                                    [
                                                                                        case (Al =:= 6) of
                                                                                            true -> al_nth(5, Args);
                                                                                            false -> al_nth(4, Args)
                                                                                        end
                                                                                    ],
                                                                                    Vn,
                                                                                    "__none__"
                                                                                )))) of
                                                                                true ->
                                                                                    begin
                                                                                        Sc = xa_air_v_op_arg1(al_nth(3, Args)),
                                                                                        HasD = case al_truthy(IsLd) of
                                                                                            true -> (Al =:= 5);
                                                                                            false -> (Al =:= 6)
                                                                                        end,
                                                                                        D = case (not al_truthy(HasD)) of
                                                                                            true -> 0;
                                                                                            false -> case (xa_air_v_op_tag(al_nth(4, Args)) =:= 'imm-i') of
                                                                                                true -> xa_air_v_op_arg1(al_nth(4, Args));
                                                                                                false -> -1
                                                                                            end
                                                                                        end,
                                                                                        (is_number(Sc) andalso
                                                                                            (not is_float(Sc)) andalso
                                                                                            ((Sc =:= 1) orelse (Sc =:= 2) orelse (Sc =:= 4) orelse (Sc =:= 8)) andalso
                                                                                            is_number(D) andalso
                                                                                            (not is_float(D)) andalso
                                                                                            ((D + (K * Sc)) >= 0) andalso
                                                                                            ((D + (K * Sc)) =< 4095))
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
    end.

%% Scans `insts[i..n)` stopping at the first call/GC barrier; returns `(cons count hit-barrier-p)` (`-1` on non-foldable use).
% local
% -spec xa_air_r2t_gcfree_is(list(), integer(), integer(), any(), any(), integer()) -> any().
xa_air_r2t_gcfree_is(Insts, I, N, Vn, K, Acc) ->
    case (I >= N) of
        true -> [Acc];
        false ->
            Ins = al_at(Insts, I),
            Op = xa_air_opt_licm_opstr(xa_air_inst_op(Ins)),
            case (not al_truthy(xa_air_opt_l_dp_noncall_nogc_p(Op, xa_air_inst_attrs(Ins)))) of
                true -> al_cons(Acc, true);
                false -> case (not al_truthy(xa_air_uiv_ops_mention_p(xa_air_inst_args(Ins), Vn, "__none__"))) of
                    true -> xa_air_r2t_gcfree_is(Insts, al_wrap((I + 1)), N, Vn, K, Acc);
                    false -> case al_truthy(xa_air_r2t_foldable_memx_p(Ins, Vn, K)) of
                        true -> xa_air_r2t_gcfree_is(Insts, al_wrap((I + 1)), N, Vn, K, al_wrap((Acc + 1)));
                        false -> al_cons(-1, true)
                    end
                end
            end
    end.

%% Walks single-pred GC-free successor blocks from `(cur-b, cur-i)` counting foldable `l.loadx`/`l.storex` uses of `vn`.
% local
% -spec xa_air_r2t_gcfree_wl(any(), list(), any(), any(), any(), any(), integer(), integer()) -> integer().
xa_air_r2t_gcfree_wl(Wl, Blocks, Blkidx, PredsM, Vn, K, Acc, Fuel) ->
    case ((Wl =:= nil orelse Wl =:= []) orelse (Fuel =< 0)) of
        true -> Acc;
        false ->
            It = al_car(Wl),
            B = al_car(It),
            I0 = al_cdr(It),
            Blk = al_at(Blocks, B),
            Iv = xa_air_blk_insts(Blk),
            Sr = xa_air_r2t_gcfree_is(Iv, I0, al_len(Iv), Vn, K, Acc),
            case (al_car(Sr) < 0) of
                true -> -1;
                false -> case al_truthy(al_cdr(Sr)) of
                    true -> xa_air_r2t_gcfree_wl(al_cdr(Wl), Blocks, Blkidx, PredsM, Vn, K, al_car(Sr), al_wrap((Fuel - 1)));
                    false -> Tm = xa_air_blk_term(Blk),
                    Top = case (Tm =:= nil orelse Tm =:= []) of
                        true -> "";
                        false -> al_str(xa_air_term_op(Tm))
                    end,
                    Tas = case (Tm =:= nil orelse Tm =:= []) of
                        true -> nil;
                        false -> xa_air_term_args(Tm)
                    end,
                    Nwl = xa_air_r2t_push_sp_succs(Top, Tas, Blocks, Blkidx, PredsM, al_cdr(Wl)),
                    xa_air_r2t_gcfree_wl(Nwl, Blocks, Blkidx, PredsM, Vn, K, al_car(Sr), al_wrap((Fuel - 1)))
                end
            end
    end.

%% Pushes single-pred non-loop non-cold `jump`/`br` target blocks onto worklist `wl`.
% local
% -spec xa_air_r2t_push_sp_succs(any(), any(), list(), any(), any(), any()) -> any().
xa_air_r2t_push_sp_succs(Top, Tas, Blocks, Blkidx, PredsM, Wl) ->
    Refs = case ((Top =:= "jump") andalso (is_list(Tas) andalso Tas =/= [])) of
        true -> [al_car(Tas)];
        false -> case ((Top =:= "br") andalso (xa_list_len(Tas) >= 3)) of
            true -> [al_nth(1, Tas), al_nth(2, Tas)];
            false -> nil
        end
    end,
    xa_air_r2t_push_refs(Refs, Blocks, Blkidx, PredsM, Wl).

%% Appends eligible single-pred target blocks from `refs` onto `wl`.
% local
% -spec xa_air_r2t_push_refs(any(), list(), any(), any(), any()) -> any().
xa_air_r2t_push_refs(Refs, Blocks, Blkidx, PredsM, Wl) ->
    case (Refs =:= nil orelse Refs =:= []) of
        true -> Wl;
        false ->
            R = al_car(Refs),
            Tid = case (xa_air_v_op_tag(R) =:= 'blk-ref') of
                true -> maps:get(al_str(xa_air_v_op_arg1(R)), Blkidx, nil);
                false -> nil
            end,
            Ps = case (Tid =:= nil orelse Tid =:= []) of
                true -> nil;
                false -> maps:get(Tid, PredsM, nil)
            end,
            Ok = case (not (Tid =:= nil orelse Tid =:= [])) of
                true ->
                    case (is_list(Ps) andalso Ps =/= []) of
                        true ->
                            case al_null(al_cdr(Ps)) of
                                true ->
                                    begin
                                        At = xa_air_blk_attrs(al_at(Blocks, Tid)),
                                        ((not al_truthy(xa_air_v_has_attr_p(At, "cold"))) andalso
                                            (not al_truthy(xa_air_v_has_attr_p(At, "pwf-cold"))) andalso
                                            (not al_truthy(xa_air_v_has_attr_p(At, "handler"))) andalso
                                            (not al_truthy(xa_air_v_has_attr_p(At, "loop-header"))))
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end,
            xa_air_r2t_push_refs(
                al_cdr(Refs),
                Blocks,
                Blkidx,
                PredsM,
                case al_truthy(Ok) of
                    true -> al_cons(al_cons(Tid, 0), Wl);
                    false -> Wl
                end
            )
    end.

%% True iff every use of `vn` in the whole function is a foldable `l.loadx`/`l.storex` index reachable without crossing a call/GC.
% local
% -spec xa_air_r2t_all_memx_uses_p(list(), integer(), integer(), integer(), any(), any(), any(), any()) -> boolean().
xa_air_r2t_all_memx_uses_p(Blocks, Nb, CurB, CurI, Blkidx, PredsM, Vn, K) ->
    Tot = xa_air_r2t_total_uses(Blocks, 0, Nb, Vn, 0),
    case (Tot =< 0) of
        true -> nil;
        false -> (xa_air_r2t_gcfree_wl([al_cons(CurB, al_wrap((CurI + 1)))], Blocks, Blkidx, PredsM, Vn, K, 0, 12) =:= Tot)
    end.

%% Matches `(= (d0 i64) (l.sar (var a) (i 3)))` where `a = x + 8*k` (defined in GC-free `ng-def`) and `x` cannot wrap 64-bit signed.
%% Returns `(list new-insts-rev tmp-id sar3-av1 addk-m1)` or nil.
% local
% -spec xa_air_r2t_try_sar3_add(any(), any(), any(), any(), list(), integer(), integer(), integer(), any(), any(), any(), any(), any(), any(), any(), any(), integer()) -> any().
xa_air_r2t_try_sar3_add(D0, Dsts, Isrc, Args, Blocks, Nb, CurB, CurI, Blkidx, PredsM, DefM, NgDef, Valtbl, BndM, Sar3Av, AddkM, Tmp) ->
    case (not ((xa_list_len(Args) =:= 2) andalso
        (xa_air_v_op_tag(al_nth(0, Args)) =:= var) andalso
        (al_nth(1, Args) =:= ['imm-i', 3]))) of
        true -> nil;
        false ->
            Ak = xa_air_r2t_match_add8k(maps:get(xa_air_v_op_arg1(al_nth(0, Args)), NgDef, nil)),
            case ((Ak =:= nil orelse Ak =:= []) orelse
                (not al_truthy(xa_air_r2t_bounded_p(al_car(Ak), DefM, Valtbl, BndM, 1152921504606846975)))) of
                true -> nil;
                false ->
                    Xn = al_car(Ak),
                    K = al_cdr(Ak),
                    DxNg = maps:get(Xn, NgDef, nil),
                    Dx = maps:get(Xn, DefM, nil),
                    DxopNg = case (DxNg =:= nil orelse DxNg =:= []) of
                        true -> "";
                        false -> xa_air_opt_licm_opstr(xa_air_inst_op(DxNg))
                    end,
                    DxasNg = case (DxNg =:= nil orelse DxNg =:= []) of
                        true -> nil;
                        false -> xa_air_inst_args(DxNg)
                    end,
                    Dxop = case (Dx =:= nil orelse Dx =:= []) of
                        true -> "";
                        false -> xa_air_opt_licm_opstr(xa_air_inst_op(Dx))
                    end,
                    Hit = maps:get(Xn, Sar3Av, nil),
                    case ((DxopNg =:= "l.shl") andalso
                        (xa_list_len(DxasNg) =:= 2) andalso
                        (xa_air_v_op_tag(al_nth(0, DxasNg)) =:= var) andalso
                        (al_nth(1, DxasNg) =:= ['imm-i', 3]) andalso
                        al_truthy(xa_air_r2t_bounded_p(xa_air_v_op_arg1(al_nth(0, DxasNg)), DefM, Valtbl, BndM, 144115188075855871))) of
                        true -> Yn = xa_air_v_op_arg1(al_nth(0, DxasNg)),
                        Ni = xa_air_mk_inst(Dsts, "l.add", [[var, Yn], ['imm-i', K]], nil, Isrc, nil),
                        [[Ni], Tmp, Sar3Av, al_put(AddkM, D0, al_cons(Yn, K))];
                        false -> case (not (Hit =:= nil orelse Hit =:= [])) of
                            true -> Ni_1 = xa_air_mk_inst(Dsts, "l.add", [[var, Hit], ['imm-i', K]], nil, Isrc, nil),
                            [[Ni_1], Tmp, Sar3Av, al_put(AddkM, D0, al_cons(Hit, K))];
                            false -> case ((DxopNg =:= "l.and") andalso
                                (xa_list_len(DxasNg) =:= 2) andalso
                                (xa_air_v_op_tag(al_nth(0, DxasNg)) =:= var) andalso
                                (xa_air_v_op_tag(al_nth(1, DxasNg)) =:= 'imm-i') andalso
                                al_truthy(begin
                                    M = xa_air_v_op_arg1(al_nth(1, DxasNg)),
                                    (is_number(M) andalso
                                        (not is_float(M)) andalso
                                        (M >= 0) andalso
                                        (M =< 1152921504606846975) andalso
                                        (al_mod(M, 8) == 0))
                                end) andalso
                                al_truthy(xa_air_r2t_all_memx_uses_p(Blocks, Nb, CurB, CurI, Blkidx, PredsM, D0, K))) of
                                true -> Zn = xa_air_v_op_arg1(al_nth(0, DxasNg)),
                                M_1 = xa_air_v_op_arg1(al_nth(1, DxasNg)),
                                Dz = maps:get(Zn, NgDef, nil),
                                Dzop = case (Dz =:= nil orelse Dz =:= []) of
                                    true -> "";
                                    false -> xa_air_opt_licm_opstr(xa_air_inst_op(Dz))
                                end,
                                Dzas = case (Dz =:= nil orelse Dz =:= []) of
                                    true -> nil;
                                    false -> xa_air_inst_args(Dz)
                                end,
                                case ((Dzop =:= "l.sar") andalso
                                    (xa_list_len(Dzas) =:= 2) andalso
                                    (xa_air_v_op_tag(al_nth(0, Dzas)) =:= var) andalso
                                    (xa_air_v_op_tag(al_nth(1, Dzas)) =:= 'imm-i') andalso
                                    al_truthy(begin
                                        S = xa_air_v_op_arg1(al_nth(1, Dzas)),
                                        (is_number(S) andalso (not is_float(S)) andalso (S >= 1) andalso (S =< 60))
                                    end)) of
                                    true ->
                                        S_1 = xa_air_v_op_arg1(al_nth(1, Dzas)),
                                        Fr1 = xa_air_opt_fresh_var("_r2ts_", Tmp, Valtbl),
                                        Fr2 = xa_air_opt_fresh_var("_r2tm_", al_cdr(Fr1), Valtbl),
                                        I1 = xa_air_mk_inst(
                                            [[al_car(Fr1), "i64"]],
                                            "l.sar",
                                            [al_nth(0, Dzas), ['imm-i', al_wrap((S_1 + 3))]],
                                            nil,
                                            Isrc,
                                            nil
                                        ),
                                        I2 = xa_air_mk_inst(
                                            [[al_car(Fr2), "i64"]],
                                            "l.and",
                                            [[var, al_car(Fr1)], ['imm-i', al_div(M_1, 8)]],
                                            nil,
                                            Isrc,
                                            nil
                                        ),
                                        I3 = xa_air_mk_inst(Dsts, "l.add", [[var, al_car(Fr2)], ['imm-i', K]], nil, Isrc, nil),
                                        [
                                            [I3, I2, I1],
                                            al_cdr(Fr2),
                                            al_put(Sar3Av, Xn, al_car(Fr2)),
                                            al_put(AddkM, D0, al_cons(al_car(Fr2), K))
                                        ];
                                    false -> nil
                                end;
                                false -> case ((Dxop =:= "l.val.bits") andalso
                                    al_truthy(xa_air_r2t_all_memx_uses_p(Blocks, Nb, CurB, CurI, Blkidx, PredsM, D0, K))) of
                                    true -> Fr = xa_air_opt_fresh_var("_r2tu_", Tmp, Valtbl),
                                    I1_1 = xa_air_mk_inst([[al_car(Fr), "i64"]], "l.sar", [[var, Xn], ['imm-i', 3]], nil, Isrc, nil),
                                    I2_1 = xa_air_mk_inst(Dsts, "l.add", [[var, al_car(Fr)], ['imm-i', K]], nil, Isrc, nil),
                                    [
                                        [I2_1, I1_1],
                                        al_cdr(Fr),
                                        al_put(Sar3Av, Xn, al_car(Fr)),
                                        al_put(AddkM, D0, al_cons(al_car(Fr), K))
                                    ];
                                    false -> nil
                                end
                            end
                        end
                    end
            end
    end.

%% Folds `(l.loadx/l.storex T base (var idx) sc [d] [val])` when `idx -> (base_idx . k)` in `addk-m` and `0 <= d+k*sc <= 4095`.
% local
xa_air_r2t_fold_memx(Ins, Op, Args, AddkM) ->
    IsLd = (Op =:= "l.loadx"),
    N = xa_list_len(Args),
    OkN = case al_truthy(IsLd) of
        true -> ((N =:= 4) orelse (N =:= 5));
        false -> ((N =:= 5) orelse (N =:= 6))
    end,
    case (not (al_truthy(OkN) andalso
        al_null(xa_air_inst_facts(Ins)) andalso
        al_null(xa_air_inst_attrs(Ins)) andalso
        (xa_air_v_op_tag(al_nth(0, Args)) =:= 'imm-type') andalso
        (xa_air_v_op_tag(al_nth(2, Args)) =:= var) andalso
        (xa_air_v_op_tag(al_nth(3, Args)) =:= 'imm-i'))) of
        true -> nil;
        false ->
            Hit = maps:get(xa_air_v_op_arg1(al_nth(2, Args)), AddkM, nil),
            Sc = xa_air_v_op_arg1(al_nth(3, Args)),
            HasD = case al_truthy(IsLd) of
                true -> (N =:= 5);
                false -> (N =:= 6)
            end,
            D = case (not al_truthy(HasD)) of
                true -> 0;
                false -> case (xa_air_v_op_tag(al_nth(4, Args)) =:= 'imm-i') of
                    true -> xa_air_v_op_arg1(al_nth(4, Args));
                    false -> nil
                end
            end,
            case ((Hit =:= nil orelse Hit =:= []) orelse
                (D =:= nil orelse D =:= []) orelse
                (not is_number(Sc)) orelse
                is_float(Sc) orelse
                (not ((Sc =:= 1) orelse (Sc =:= 2) orelse (Sc =:= 4) orelse (Sc =:= 8)))) of
                true -> nil;
                false ->
                    Nd = (D + (al_cdr(Hit) * Sc)),
                    case ((Nd >= 0) andalso (Nd =< 4095)) of
                        true ->
                            xa_air_mk_inst(
                                xa_air_inst_dsts(Ins),
                                Op,
                                case al_truthy(IsLd) of
                                    true -> [al_nth(0, Args), al_nth(1, Args), [var, al_car(Hit)], al_nth(3, Args), ['imm-i', Nd]];
                                    false ->
                                        [
                                            al_nth(0, Args),
                                            al_nth(1, Args),
                                            [var, al_car(Hit)],
                                            al_nth(3, Args),
                                            ['imm-i', Nd],
                                            case al_truthy(HasD) of
                                                true -> al_nth(5, Args);
                                                false -> al_nth(4, Args)
                                            end
                                        ]
                                end,
                                nil,
                                xa_air_inst_src(Ins),
                                nil
                            );
                        false -> nil
                    end
            end
    end.

%% Rewrites signed compare `(cmp (l.shl narrow 3) tag0_var)` -> `(cmp narrow tag0_sar3)` when `tag0_sar3` already exists.
% local
xa_air_r2t_try_cmp_shl3(Ins, Op, Args, DefM, Valtbl, BndM, Sar3Av) ->
    case (not (((Op =:= "l.eq") orelse
            (Op =:= "l.ne") orelse
            (Op =:= "l.lt") orelse
            (Op =:= "l.le") orelse
            (Op =:= "l.gt") orelse
            (Op =:= "l.ge")) andalso
        (xa_list_len(Args) =:= 2) andalso
        al_null(xa_air_inst_facts(Ins)) andalso
        al_truthy(xa_air_opt_l_sr_cmp_attrs_ok_p(xa_air_inst_attrs(Ins))) andalso
        (xa_air_v_op_tag(al_nth(0, Args)) =:= var) andalso
        (xa_air_v_op_tag(al_nth(1, Args)) =:= var))) of
        true -> nil;
        false ->
            V0 = xa_air_v_op_arg1(al_nth(0, Args)),
            V1 = xa_air_v_op_arg1(al_nth(1, Args)),
            D0 = maps:get(V0, DefM, nil),
            D1 = maps:get(V1, DefM, nil),
            S0 = ((not (D0 =:= nil orelse D0 =:= [])) andalso
                (xa_air_opt_licm_opstr(xa_air_inst_op(D0)) =:= "l.shl") andalso
                (xa_list_len(xa_air_inst_args(D0)) =:= 2) andalso
                (xa_air_v_op_tag(al_nth(0, xa_air_inst_args(D0))) =:= var) andalso
                (al_nth(1, xa_air_inst_args(D0)) =:= ['imm-i', 3])),
            S1 = ((not al_truthy(S0)) andalso
                (not (D1 =:= nil orelse D1 =:= [])) andalso
                (xa_air_opt_licm_opstr(xa_air_inst_op(D1)) =:= "l.shl") andalso
                (xa_list_len(xa_air_inst_args(D1)) =:= 2) andalso
                (xa_air_v_op_tag(al_nth(0, xa_air_inst_args(D1))) =:= var) andalso
                (al_nth(1, xa_air_inst_args(D1)) =:= ['imm-i', 3])),
            case (al_truthy(S0) andalso
                al_truthy(xa_air_r2t_tag0_p(V1, DefM, Valtbl)) andalso
                maps:is_key(V1, Sar3Av)) of
                true -> N0 = xa_air_v_op_arg1(al_nth(0, xa_air_inst_args(D0))),
                case al_truthy(xa_air_r2t_bounded_p(N0, DefM, Valtbl, BndM, 1152921504606846975)) of
                    true ->
                        xa_air_mk_inst(
                            xa_air_inst_dsts(Ins),
                            Op,
                            [[var, N0], [var, maps:get(V1, Sar3Av, nil)]],
                            nil,
                            xa_air_inst_src(Ins),
                            nil
                        );
                    false -> nil
                end;
                false -> case (al_truthy(S1) andalso
                    al_truthy(xa_air_r2t_tag0_p(V0, DefM, Valtbl)) andalso
                    maps:is_key(V0, Sar3Av)) of
                    true -> N1 = xa_air_v_op_arg1(al_nth(0, xa_air_inst_args(D1))),
                    case al_truthy(xa_air_r2t_bounded_p(N1, DefM, Valtbl, BndM, 1152921504606846975)) of
                        true ->
                            xa_air_mk_inst(
                                xa_air_inst_dsts(Ins),
                                Op,
                                [[var, maps:get(V0, Sar3Av, nil)], [var, N1]],
                                nil,
                                xa_air_inst_src(Ins),
                                nil
                            );
                        false -> nil
                    end;
                    false -> nil
                end
            end
    end.

%% Redundant width-mask / ext-of-trunc elimination (`l.and (l.zext narrow) full_mask`, `l.trunc (l.and x full_mask)`,
%% `l.sext/l.zext (l.trunc x)` when `x` already fits). Returns `('sub . var)`, `('inst . nins)`, or nil.
% local
xa_air_r2t_try_narrow(Ins, Op, Args, Dty, DefM, Valtbl, AndM, TrM) ->
    case ((not al_null(xa_air_inst_facts(Ins))) orelse (not al_null(xa_air_inst_attrs(Ins)))) of
        true -> nil;
        false -> case ((Op =:= "l.and") andalso (Dty =:= "i64") andalso (xa_list_len(Args) =:= 2)) of
            true -> A0 = al_nth(0, Args),
            A1 = al_nth(1, Args),
            Pr = case ((xa_air_v_op_tag(A0) =:= var) andalso (xa_air_v_op_tag(A1) =:= 'imm-i')) of
                true -> al_cons(xa_air_v_op_arg1(A0), xa_air_v_op_arg1(A1));
                false -> case ((xa_air_v_op_tag(A1) =:= var) andalso (xa_air_v_op_tag(A0) =:= 'imm-i')) of
                    true -> al_cons(xa_air_v_op_arg1(A1), xa_air_v_op_arg1(A0));
                    false -> nil
                end
            end,
            Di = case (Pr =:= nil orelse Pr =:= []) of
                true -> nil;
                false -> maps:get(al_car(Pr), DefM, nil)
            end,
            case ((not (Di =:= nil orelse Di =:= [])) andalso
                (xa_air_opt_licm_opstr(xa_air_inst_op(Di)) =:= "l.zext") andalso
                (xa_list_len(xa_air_inst_args(Di)) =:= 2)) of
                true ->
                    W = xa_air_opt_kb_width(xa_air_v_op_type(al_nth(1, xa_air_inst_args(Di)), Valtbl)),
                    Full = case (W > 0) of
                        true -> (xa_air_opt_kb_pow2(W) - 1);
                        false -> 0
                    end,
                    case ((W > 0) andalso
                        al_truthy(xa_air_opt_kb_word_p(al_cdr(Pr))) andalso
                        (xa_air_opt_kb_and(al_cdr(Pr), Full) == Full)) of
                        true -> al_cons(sub, al_car(Pr));
                        false -> nil
                    end;
                false -> nil
            end;
            false -> case ((Op =:= "l.trunc") andalso
                (xa_list_len(Args) =:= 2) andalso
                (xa_air_v_op_tag(al_nth(1, Args)) =:= var)) of
                true -> W_1 = xa_air_opt_kb_width(Dty),
                Hit = case (W_1 > 0) of
                    true -> maps:get(xa_air_v_op_arg1(al_nth(1, Args)), AndM, nil);
                    false -> nil
                end,
                Full_1 = case (W_1 > 0) of
                    true -> (xa_air_opt_kb_pow2(W_1) - 1);
                    false -> 0
                end,
                case ((is_list(Hit) andalso Hit =/= []) andalso (xa_air_opt_kb_and(al_cdr(Hit), Full_1) == Full_1)) of
                    true ->
                        al_cons(inst, xa_air_mk_inst(
    xa_air_inst_dsts(Ins),
    "l.trunc",
    [al_nth(0, Args), [var, al_car(Hit)]],
    nil,
    xa_air_inst_src(Ins),
    nil
));
                    false -> nil
                end;
                false -> case (((Op =:= "l.sext") orelse (Op =:= "l.zext")) andalso
                    (Dty =:= "i64") andalso
                    (xa_list_len(Args) =:= 2) andalso
                    (xa_air_v_op_tag(al_nth(1, Args)) =:= var)) of
                    true -> Hit_1 = maps:get(xa_air_v_op_arg1(al_nth(1, Args)), TrM, nil),
                    case (Hit_1 =:= nil orelse Hit_1 =:= []) of
                        true -> nil;
                        false ->
                            Tw = al_car(Hit_1),
                            Xv = al_cdr(Hit_1),
                            case ((Op =:= "l.sext") andalso
                                (Tw =:= 32) andalso
                                al_truthy(xa_air_r2t_in_range_p(Xv, DefM, Valtbl, true, 2147483647))) of
                                true -> al_cons(sub, Xv);
                                false -> case ((Op =:= "l.zext") andalso
                                    (Tw =:= 8) andalso
                                    al_truthy(xa_air_r2t_in_range_p(Xv, DefM, Valtbl, nil, 255))) of
                                    true -> al_cons(sub, Xv);
                                    false -> case ((Op =:= "l.zext") andalso
                                        (Tw =:= 32) andalso
                                        al_truthy(xa_air_r2t_in_range_p(Xv, DefM, Valtbl, nil, 4294967295))) of
                                        true -> al_cons(sub, Xv);
                                        false -> nil
                                    end
                                end
                            end
                    end;
                    false -> nil
                end
            end
        end
    end.

%% Single-block instruction pass for `xa-air-opt-r2-tvec-clean-fn` (wipes GC-sensitive state on any call/safepoint).
% local
% -spec xa_air_r2t_insts(list(), integer(), integer(), list(), integer(), integer(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), integer(), any(), any()) -> any().
xa_air_r2t_insts(Insts, I, N, Blocks, Nb, CurB, Blkidx, PredsM, DefM, NgDef, Valtbl, BndM, Sar3Av, AddkM, AndM, TrM, Subst, Tmp, Acc, Chg) ->
    case (I >= N) of
        true ->
            [
                case al_truthy(Chg) of
                    true -> xa_air_list_to_vec(lists:reverse(Acc));
                    false -> Insts
                end,
                NgDef,
                Sar3Av,
                AddkM,
                AndM,
                TrM,
                Subst,
                Tmp,
                Chg
            ];
        false ->
            Ins0 = al_at(Insts, I),
            Ins = case (al_len(Subst) =:= 0) of
                true -> Ins0;
                false -> xa_air_opt_subst_inst(Ins0, Subst)
            end,
            SubChg = (not (Ins =:= Ins0)),
            Op = xa_air_opt_licm_opstr(xa_air_inst_op(Ins)),
            Args = xa_air_inst_args(Ins),
            Attrs = xa_air_inst_attrs(Ins),
            Facts = xa_air_inst_facts(Ins),
            Dsts = xa_air_inst_dsts(Ins),
            One = ((is_list(Dsts) andalso Dsts =/= []) andalso al_null(al_cdr(Dsts))),
            D0 = case al_truthy(One) of
                true -> xa_air_v_dst_name(al_car(Dsts));
                false -> nil
            end,
            Dty = case al_truthy(One) of
                true -> al_str(xa_air_v_dst_type(al_car(Dsts)));
                false -> ""
            end,
            Ng1 = case al_truthy(One) of
                true -> al_put(NgDef, D0, Ins);
                false -> NgDef
            end,
            KeepAcc = case al_truthy(Chg) of
                true -> al_cons(Ins, Acc);
                false -> case al_truthy(SubChg) of
                    true -> al_cons(Ins, xa_air_opt_gvn_prefix(Insts, 0, I, nil));
                    false -> nil
                end
            end,
            case (not al_truthy(xa_air_opt_l_dp_noncall_nogc_p(Op, Attrs))) of
                true -> xa_air_r2t_insts(
                    Insts,
                    al_wrap((I + 1)),
                    N,
                    Blocks,
                    Nb,
                    CurB,
                    Blkidx,
                    PredsM,
                    DefM,
                    #{},
                    Valtbl,
                    BndM,
                    #{},
                    #{},
                    #{},
                    #{},
                    Subst,
                    Tmp,
                    KeepAcc,
                    case Chg of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> SubChg end
                );
                false -> case (al_truthy(One) andalso
                    (Op =:= "l.sar") andalso
                    (Dty =:= "i64") andalso
                    (Facts =:= nil orelse Facts =:= []) andalso
                    (Attrs =:= nil orelse Attrs =:= [])) of
                    true -> Sr = xa_air_r2t_try_sar3_add(
                        D0,
                        Dsts,
                        xa_air_inst_src(Ins),
                        Args,
                        Blocks,
                        Nb,
                        CurB,
                        I,
                        Blkidx,
                        PredsM,
                        DefM,
                        NgDef,
                        Valtbl,
                        BndM,
                        Sar3Av,
                        AddkM,
                        Tmp
                    ),
                    case (not (Sr =:= nil orelse Sr =:= [])) of
                        true ->
                            Pfx = case al_truthy(Chg) of
                                true -> Acc;
                                false -> xa_air_opt_gvn_prefix(Insts, 0, I, nil)
                            end,
                            xa_air_r2t_insts(
                                Insts,
                                al_wrap((I + 1)),
                                N,
                                Blocks,
                                Nb,
                                CurB,
                                Blkidx,
                                PredsM,
                                DefM,
                                NgDef,
                                Valtbl,
                                BndM,
                                al_nth(2, Sr),
                                al_nth(3, Sr),
                                AndM,
                                TrM,
                                Subst,
                                al_nth(1, Sr),
                                xa_append_fast(al_nth(0, Sr), Pfx),
                                true
                            );
                        false ->
                            S1 = case ((xa_list_len(Args) =:= 2) andalso
                                (xa_air_v_op_tag(al_nth(0, Args)) =:= var) andalso
                                (al_nth(1, Args) =:= ['imm-i', 3])) of
                                true -> al_put(Sar3Av, xa_air_v_op_arg1(al_nth(0, Args)), D0);
                                false -> Sar3Av
                            end,
                            xa_air_r2t_insts(
                                Insts,
                                al_wrap((I + 1)),
                                N,
                                Blocks,
                                Nb,
                                CurB,
                                Blkidx,
                                PredsM,
                                DefM,
                                Ng1,
                                Valtbl,
                                BndM,
                                S1,
                                AddkM,
                                AndM,
                                TrM,
                                Subst,
                                Tmp,
                                KeepAcc,
                                case Chg of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> SubChg end
                            )
                    end;
                    false -> case (((Op =:= "l.loadx") orelse (Op =:= "l.storex")) andalso (al_len(AddkM) > 0)) of
                        true -> Mf = xa_air_r2t_fold_memx(Ins, Op, Args, AddkM),
                        case (not (Mf =:= nil orelse Mf =:= [])) of
                            true ->
                                xa_air_r2t_insts(
                                    Insts,
                                    al_wrap((I + 1)),
                                    N,
                                    Blocks,
                                    Nb,
                                    CurB,
                                    Blkidx,
                                    PredsM,
                                    DefM,
                                    Ng1,
                                    Valtbl,
                                    BndM,
                                    Sar3Av,
                                    AddkM,
                                    AndM,
                                    TrM,
                                    Subst,
                                    Tmp,
                                    al_cons(Mf, case al_truthy(Chg) of
                                        true -> Acc;
                                        false -> xa_air_opt_gvn_prefix(Insts, 0, I, nil)
                                    end),
                                    true
                                );
                            false ->
                                xa_air_r2t_insts(
                                    Insts,
                                    al_wrap((I + 1)),
                                    N,
                                    Blocks,
                                    Nb,
                                    CurB,
                                    Blkidx,
                                    PredsM,
                                    DefM,
                                    Ng1,
                                    Valtbl,
                                    BndM,
                                    Sar3Av,
                                    AddkM,
                                    AndM,
                                    TrM,
                                    Subst,
                                    Tmp,
                                    KeepAcc,
                                    case Chg of AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3; _ -> SubChg end
                                )
                        end;
                        false -> case (al_truthy(One) andalso (Dty =:= "b1") andalso (al_len(Sar3Av) > 0)) of
                            true -> Cf = xa_air_r2t_try_cmp_shl3(Ins, Op, Args, NgDef, Valtbl, BndM, Sar3Av),
                            case (not (Cf =:= nil orelse Cf =:= [])) of
                                true ->
                                    xa_air_r2t_insts(
                                        Insts,
                                        al_wrap((I + 1)),
                                        N,
                                        Blocks,
                                        Nb,
                                        CurB,
                                        Blkidx,
                                        PredsM,
                                        DefM,
                                        Ng1,
                                        Valtbl,
                                        BndM,
                                        Sar3Av,
                                        AddkM,
                                        AndM,
                                        TrM,
                                        Subst,
                                        Tmp,
                                        al_cons(Cf, case al_truthy(Chg) of
                                            true -> Acc;
                                            false -> xa_air_opt_gvn_prefix(Insts, 0, I, nil)
                                        end),
                                        true
                                    );
                                false ->
                                    xa_air_r2t_insts(
                                        Insts,
                                        al_wrap((I + 1)),
                                        N,
                                        Blocks,
                                        Nb,
                                        CurB,
                                        Blkidx,
                                        PredsM,
                                        DefM,
                                        Ng1,
                                        Valtbl,
                                        BndM,
                                        Sar3Av,
                                        AddkM,
                                        AndM,
                                        TrM,
                                        Subst,
                                        Tmp,
                                        KeepAcc,
                                        case Chg of AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4; _ -> SubChg end
                                    )
                            end;
                            false -> case (al_truthy(One) andalso
                                ((Op =:= "l.and") orelse (Op =:= "l.trunc") orelse (Op =:= "l.sext") orelse (Op =:= "l.zext"))) of
                                true -> Nr = xa_air_r2t_try_narrow(Ins, Op, Args, Dty, NgDef, Valtbl, AndM, TrM),
                                case ((is_list(Nr) andalso Nr =/= []) andalso (al_car(Nr) =:= sub)) of
                                    true -> xa_air_r2t_insts(
                                        Insts,
                                        al_wrap((I + 1)),
                                        N,
                                        Blocks,
                                        Nb,
                                        CurB,
                                        Blkidx,
                                        PredsM,
                                        DefM,
                                        NgDef,
                                        Valtbl,
                                        BndM,
                                        Sar3Av,
                                        AddkM,
                                        AndM,
                                        TrM,
                                        al_put(Subst, D0, [var, al_cdr(Nr)]),
                                        Tmp,
                                        case al_truthy(Chg) of
                                            true -> Acc;
                                            false -> xa_air_opt_gvn_prefix(Insts, 0, I, nil)
                                        end,
                                        true
                                    );
                                    false -> case ((is_list(Nr) andalso Nr =/= []) andalso (al_car(Nr) =:= inst)) of
                                        true -> xa_air_r2t_insts(
                                            Insts,
                                            al_wrap((I + 1)),
                                            N,
                                            Blocks,
                                            Nb,
                                            CurB,
                                            Blkidx,
                                            PredsM,
                                            DefM,
                                            Ng1,
                                            Valtbl,
                                            BndM,
                                            Sar3Av,
                                            AddkM,
                                            AndM,
                                            TrM,
                                            Subst,
                                            Tmp,
                                            al_cons(al_cdr(Nr), case al_truthy(Chg) of
                                                true -> Acc;
                                                false -> xa_air_opt_gvn_prefix(Insts, 0, I, nil)
                                            end),
                                            true
                                        );
                                        false -> And1 = case ((Op =:= "l.and") andalso
                                            (Dty =:= "i64") andalso
                                            (xa_list_len(Args) =:= 2) andalso
                                            (xa_air_v_op_tag(al_nth(0, Args)) =:= var) andalso
                                            (xa_air_v_op_tag(al_nth(1, Args)) =:= 'imm-i') andalso
                                            al_truthy(xa_air_opt_kb_word_p(xa_air_v_op_arg1(al_nth(1, Args))))) of
                                            true -> al_put(AndM, D0, al_cons(xa_air_v_op_arg1(al_nth(0, Args)), xa_air_v_op_arg1(al_nth(1, Args))));
                                            false -> AndM
                                        end,
                                        Tr1 = case ((Op =:= "l.trunc") andalso
                                            (xa_list_len(Args) =:= 2) andalso
                                            (xa_air_v_op_tag(al_nth(1, Args)) =:= var) andalso
                                            (al_str(xa_air_v_op_type(al_nth(1, Args), Valtbl)) =:= "i64") andalso
                                            (xa_air_opt_kb_width(Dty) > 0)) of
                                            true -> al_put(TrM, D0, al_cons(xa_air_opt_kb_width(Dty), xa_air_v_op_arg1(al_nth(1, Args))));
                                            false -> TrM
                                        end,
                                        xa_air_r2t_insts(
                                            Insts,
                                            al_wrap((I + 1)),
                                            N,
                                            Blocks,
                                            Nb,
                                            CurB,
                                            Blkidx,
                                            PredsM,
                                            DefM,
                                            Ng1,
                                            Valtbl,
                                            BndM,
                                            Sar3Av,
                                            AddkM,
                                            And1,
                                            Tr1,
                                            Subst,
                                            Tmp,
                                            KeepAcc,
                                            case Chg of AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5; _ -> SubChg end
                                        )
                                    end
                                end;
                                false -> Ak1 = case (al_truthy(One) andalso
                                    (Dty =:= "i64") andalso
                                    (Facts =:= nil orelse Facts =:= []) andalso
                                    (Attrs =:= nil orelse Attrs =:= []) andalso
                                    ((Op =:= "l.add") orelse (Op =:= "l.sub")) andalso
                                    (xa_list_len(Args) =:= 2)) of
                                    true ->
                                        A0 = al_nth(0, Args),
                                        A1 = al_nth(1, Args),
                                        case ((xa_air_v_op_tag(A0) =:= var) andalso
                                            (xa_air_v_op_tag(A1) =:= 'imm-i') andalso
                                            al_truthy(xa_air_s3_fixnum_p(xa_air_v_op_arg1(A1)))) of
                                            true -> al_put(AddkM, D0, al_cons(xa_air_v_op_arg1(A0), case (Op =:= "l.sub") of
    true -> (0 - xa_air_v_op_arg1(A1));
    false -> xa_air_v_op_arg1(A1)
end));
                                            false -> case ((Op =:= "l.add") andalso
                                                (xa_air_v_op_tag(A1) =:= var) andalso
                                                (xa_air_v_op_tag(A0) =:= 'imm-i') andalso
                                                al_truthy(xa_air_s3_fixnum_p(xa_air_v_op_arg1(A0)))) of
                                                true -> al_put(AddkM, D0, al_cons(xa_air_v_op_arg1(A1), xa_air_v_op_arg1(A0)));
                                                false -> AddkM
                                            end
                                        end;
                                    false -> AddkM
                                end,
                                xa_air_r2t_insts(
                                    Insts,
                                    al_wrap((I + 1)),
                                    N,
                                    Blocks,
                                    Nb,
                                    CurB,
                                    Blkidx,
                                    PredsM,
                                    DefM,
                                    Ng1,
                                    Valtbl,
                                    BndM,
                                    Sar3Av,
                                    Ak1,
                                    AndM,
                                    TrM,
                                    Subst,
                                    Tmp,
                                    KeepAcc,
                                    case Chg of AlOr_6 when AlOr_6 =/= nil, AlOr_6 =/= false -> AlOr_6; _ -> SubChg end
                                )
                            end
                        end
                    end
                end
            end
    end.

%% Propagates `l.ult x pvec_len` bounds along a single-predecessor `br` true edge into `bnd-m`.
% local
xa_air_r2t_edge_bnd(Pblk, Bnm, DefM, PlenM, BndM) ->
    Tm = xa_air_blk_term(Pblk),
    case (not ((not (Tm =:= nil orelse Tm =:= [])) andalso
        (al_str(xa_air_term_op(Tm)) =:= "br") andalso
        (xa_list_len(xa_air_term_args(Tm)) >= 3) andalso
        (xa_air_v_op_tag(al_nth(0, xa_air_term_args(Tm))) =:= var) andalso
        (xa_air_v_op_tag(al_nth(1, xa_air_term_args(Tm))) =:= 'blk-ref') andalso
        (al_str(xa_air_v_op_arg1(al_nth(1, xa_air_term_args(Tm)))) =:= Bnm) andalso
        (not (al_str(xa_air_v_op_arg1(al_nth(2, xa_air_term_args(Tm)))) =:= Bnm)))) of
        true -> BndM;
        false ->
            Ci = maps:get(xa_air_v_op_arg1(al_nth(0, xa_air_term_args(Tm))), DefM, nil),
            case ((not (Ci =:= nil orelse Ci =:= [])) andalso
                (xa_air_opt_licm_opstr(xa_air_inst_op(Ci)) =:= "l.ult") andalso
                (xa_list_len(xa_air_inst_args(Ci)) =:= 2) andalso
                (xa_air_v_op_tag(al_nth(0, xa_air_inst_args(Ci))) =:= var) andalso
                (xa_air_v_op_tag(al_nth(1, xa_air_inst_args(Ci))) =:= var) andalso
                maps:is_key(xa_air_v_op_arg1(al_nth(1, xa_air_inst_args(Ci))), PlenM)) of
                true -> al_put(BndM, xa_air_v_op_arg1(al_nth(0, xa_air_inst_args(Ci))), true);
                false -> BndM
            end
    end.

%% RPO walk for `xa-air-opt-r2-tvec-clean-fn` inheriting GC-free state only across single-pred non-loop non-cold edges.
% local
% -spec xa_air_r2t_rpo(any(), list(), any(), any(), any(), any(), any(), any(), any(), any(), integer(), any(), any()) -> any().
xa_air_r2t_rpo(Rpo, Blocks, Blkidx, PredsM, InstTgts, DefM, PlenM, Valtbl, ExM, Subst, Tmp, Edits, Chg) ->
    case (Rpo =:= nil orelse Rpo =:= []) of
        true -> [Edits, Subst, Chg];
        false ->
            B = al_car(Rpo),
            Blk = al_at(Blocks, B),
            Bat = xa_air_blk_attrs(Blk),
            Bnm = al_str(xa_air_blk_name(Blk)),
            ColdP = case xa_air_v_has_attr_p(Bat, "cold") of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    xa_air_v_has_attr_p(Bat, "pwf-cold")
            end,
            Ps = maps:get(B, PredsM, nil),
            Sp = case ((B > 0) andalso
                (not al_truthy(ColdP)) andalso
                (not al_truthy(xa_air_v_has_attr_p(Bat, "handler"))) andalso
                (not al_truthy(xa_air_v_has_attr_p(Bat, "loop-header"))) andalso
                (not maps:is_key(Bnm, InstTgts)) andalso
                (is_list(Ps) andalso Ps =/= []) andalso
                al_null(al_cdr(Ps))) of
                true -> al_car(Ps);
                false -> -1
            end,
            Pst = case (Sp >= 0) of
                true -> maps:get(Sp, ExM, nil);
                false -> nil
            end,
            Bnd0 = case (Pst =:= nil orelse Pst =:= []) of
                true -> #{};
                false -> xa_air_r2t_edge_bnd(al_at(Blocks, Sp), Bnm, DefM, PlenM, al_nth(0, Pst))
            end,
            Ng0 = case (Pst =:= nil orelse Pst =:= []) of
                true -> #{};
                false -> al_nth(1, Pst)
            end,
            Sar0 = case (Pst =:= nil orelse Pst =:= []) of
                true -> #{};
                false -> al_nth(2, Pst)
            end,
            Ak0 = case (Pst =:= nil orelse Pst =:= []) of
                true -> #{};
                false -> al_nth(3, Pst)
            end,
            And0 = case (Pst =:= nil orelse Pst =:= []) of
                true -> #{};
                false -> al_nth(4, Pst)
            end,
            Tr0 = case (Pst =:= nil orelse Pst =:= []) of
                true -> #{};
                false -> al_nth(5, Pst)
            end,
            case al_truthy(ColdP) of
                true ->
                    xa_air_r2t_rpo(
                        al_cdr(Rpo),
                        Blocks,
                        Blkidx,
                        PredsM,
                        InstTgts,
                        DefM,
                        PlenM,
                        Valtbl,
                        ExM,
                        Subst,
                        Tmp,
                        Edits,
                        Chg
                    );
                false ->
                    Iv = xa_air_blk_insts(Blk),
                    R = xa_air_r2t_insts(
                        Iv,
                        0,
                        al_len(Iv),
                        Blocks,
                        al_len(Blocks),
                        B,
                        Blkidx,
                        PredsM,
                        DefM,
                        Ng0,
                        Valtbl,
                        Bnd0,
                        Sar0,
                        Ak0,
                        And0,
                        Tr0,
                        Subst,
                        Tmp,
                        nil,
                        nil
                    ),
                    Tm0 = xa_air_blk_term(Blk),
                    Tm1 = case ((Tm0 =:= nil orelse Tm0 =:= []) orelse (al_len(al_nth(6, R)) =:= 0)) of
                        true -> Tm0;
                        false -> xa_air_opt_subst_term(Tm0, al_nth(6, R))
                    end,
                    Bchg = case al_nth(8, R) of
                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                        _ ->
                            (not (Tm1 =:= Tm0))
                    end,
                    Ed1 = case al_truthy(Bchg) of
                        true -> al_put(Edits, B, xa_air_mk_blk(B, xa_air_blk_name(Blk), xa_air_blk_params(Blk), al_nth(0, R), Tm1, Bat));
                        false -> Edits
                    end,
                    Ex1 = al_put(ExM, B, [Bnd0, al_nth(1, R), al_nth(2, R), al_nth(3, R), al_nth(4, R), al_nth(5, R)]),
                    xa_air_r2t_rpo(
                        al_cdr(Rpo),
                        Blocks,
                        Blkidx,
                        PredsM,
                        InstTgts,
                        DefM,
                        PlenM,
                        Valtbl,
                        Ex1,
                        al_nth(6, R),
                        al_nth(7, R),
                        Ed1,
                        case Chg of AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3; _ -> Bchg end
                    )
            end
    end.

%% General-purpose typed-vector / counted-loop AIR-L cleanup: `(x + 8*k) >> 3` folding into `l.loadx`/`l.storex`
%% displacements, `(l.shl narrow 3)` vs `tag0` compare untagging, and redundant width-mask/ext-of-trunc elimination.
xa_air_opt_r2_tvec_clean_fn(Fn) ->
    case ((not al_truthy(xa_air_opt_loop_enabled_p(Fn))) orelse
        al_truthy(xa_air_v_has_attr_p(xa_air_fn_attrs(Fn), "ffi-export"))) of
        true -> Fn;
        false ->
            Blocks = xa_air_fn_blocks(Fn),
            Nb = al_len(Blocks),
            case (Nb =:= 0) of
                true -> Fn;
                false ->
                    Blkidx = xa_air_fn_blkidx(Fn),
                    Valtbl = xa_air_fn_valtbl(Fn),
                    Pri = case (Nb =:= 1) of
                        true -> [#{}, [0], al_put(#{}, 0, 0)];
                        false -> xa_air_opt_blks_pri(Blocks, Blkidx)
                    end,
                    Ps = xa_air_r2t_prescan(Blocks, 0, Nb, Valtbl, #{}, #{}),
                    InstTgts = xa_air_dbp_inst_tgts_blks(Blocks, 0, Nb, #{}),
                    R = xa_air_r2t_rpo(
                        al_nth(1, Pri),
                        Blocks,
                        Blkidx,
                        al_nth(0, Pri),
                        InstTgts,
                        al_car(Ps),
                        al_cdr(Ps),
                        Valtbl,
                        #{},
                        #{},
                        0,
                        #{},
                        nil
                    ),
                    case (not al_truthy(al_nth(2, R))) of
                        true -> Fn;
                        false ->
                            Sm = al_nth(1, R),
                            case ((al_len(Sm) > 0) andalso (not al_truthy(xa_air_r2u_facts_clean_p(Fn, Blocks, Sm)))) of
                                true -> Fn;
                                false ->
                                    B0 = xa_air_opt_h_merge_blks(Blocks, 0, Nb, al_nth(0, R), nil),
                                    B1 = case (al_len(Sm) =:= 0) of
                                        true -> B0;
                                        false -> xa_air_opt_apply_subst_blks(B0, 0, Nb, Sm, nil)
                                    end,
                                    xa_air_opt_dce_fn(xa_air_opt_rebuild_fn_bi(Fn, B1, Blkidx))
                            end
                    end
            end
    end.

%% Build a valid verified AIR-L 2-load window fixture whose `b3` has a backedge from `b4` (`lh-attr` toggles `loop-header`).
% local
% -spec xa_air_opt_r2_st_l2_src(string()) -> any().
xa_air_opt_r2_st_l2_src(LhAttr) ->
    ("(air-module r2_l2_back\n" ++ "  (func l2_back ((m val ((kind u8-vec))) (x i64) (lim i64)) -> (i64) (attrs (effects read trap div noreturn) loop-opt)\n" ++ "    (block entry ((m val ((kind u8-vec))) (x i64) (lim i64))\n" ++ "      (= (ln i64) (l.load (type i64) m (i 3)))\n" ++ "      (= (c1 b1) (l.ult x ln)) (br c1 (b2 x) (trapb)))\n" ++ "    (block b2 ((p1 i64))\n" ++ "      (= (ld1 i8) (l.loadx (type i8) m p1 (i 1) (i 11)))\n" ++ "      (= (ex1 i64) (l.zext (type i64) ld1))\n" ++ "      (= (x2 i64) (l.add x (i 1))) (= (c2 b1) (l.ult x2 ln)) (br c2 (b3 x2) (trapb)))\n" ++ "    (block b3 ((p2 i64)) " ++ LhAttr ++ "\n" ++ "      (= (ld2 i8) (l.loadx (type i8) m p2 (i 1) (i 11)))\n" ++ "      (= (ex2 i64) (l.zext (type i64) ld2))\n" ++ "      (= (sum i64) (l.add ex1 ex2)) (= (done b1) (l.ge sum lim)) (br done (exit sum) (b4)))\n" ++ "    (block b4 () (= (nx i64) (l.and ex2 (i 7))) (jump (b3 nx)))\n" ++ "    (block exit ((res i64)) (ret res))\n" ++ "    (block trapb () (attrs cold) (trap (sym bounds)))))\n").

%% Check that `xa-air-opt-r1-load2-win-fn` rejects a `b3` with a backedge and keeps `xa-air-verify-mod` clean.
% local
% -spec xa_air_opt_r2_st_l2_ok_p(string()) -> any().
xa_air_opt_r2_st_l2_ok_p(LhAttr) ->
    P = xa_air_parse_str(xa_air_opt_r2_st_l2_src(LhAttr)),
    M0 = case al_truthy(xa_air_err_p(P)) of
        true -> nil;
        false -> al_cdr(P)
    end,
    V0 = case (M0 =:= nil orelse M0 =:= []) of
        true -> nil;
        false -> xa_air_verify_mod(M0)
    end,
    F0 = case (M0 =:= nil orelse M0 =:= []) of
        true -> nil;
        false -> al_car(xa_air_mod_funcs(M0))
    end,
    F1 = case (F0 =:= nil orelse F0 =:= []) of
        true -> nil;
        false -> xa_air_opt_r1_load2_win_fn(F0)
    end,
    V1 = case (F1 =:= nil orelse F1 =:= []) of
        true -> nil;
        false -> xa_air_verify_mod(xa_air_mk_mod("r2_l2_back", nil, [F1], nil))
    end,
    ((not (V0 =:= nil orelse V0 =:= [])) andalso
        (not al_null(al_car(V0))) andalso
        (not (V1 =:= nil orelse V1 =:= [])) andalso
        (not al_null(al_car(V1))) andalso
        (al_len(xa_air_fn_blocks(F1)) =:= al_len(xa_air_fn_blocks(F0)))).

%% Check that `xa-air-opt-r3-sink-dom-fn` preserves leading `h.refine` pinned-op prefix when sinking into a block.
% local
xa_air_opt_r2_st_r3sd_ok_p() ->
    S = ("(air-module r2_r3sd_pin\n" ++ "  (func sink_pin ((v val) (x i64) (c b1)) -> (i64) (attrs (effects read) loop-opt)\n" ++ "    (block entry ((v val) (x i64) (c b1))\n" ++ "      (= (k i64) (l.add x (i 7))) (br c (hot) (cold)))\n" ++ "    (block hot ()\n" ++ "      (= (vr val) (h.refine v (fact (kind vec))))\n" ++ "      (= (ln i64) (l.load (type i64) vr (i 3)))\n" ++ "      (= (res i64) (l.add ln k)) (ret res))\n" ++ "    (block cold () (ret (i 0)))))\n"),
    P = xa_air_parse_str(S),
    M0 = case al_truthy(xa_air_err_p(P)) of
        true -> nil;
        false -> al_cdr(P)
    end,
    V0 = case (M0 =:= nil orelse M0 =:= []) of
        true -> nil;
        false -> xa_air_verify_mod(M0)
    end,
    F0 = case (M0 =:= nil orelse M0 =:= []) of
        true -> nil;
        false -> al_car(xa_air_mod_funcs(M0))
    end,
    F1 = case (F0 =:= nil orelse F0 =:= []) of
        true -> nil;
        false -> xa_air_opt_r3_sink_dom_fn(F0)
    end,
    V1 = case (F1 =:= nil orelse F1 =:= []) of
        true -> nil;
        false -> xa_air_verify_mod(xa_air_mk_mod("r2_r3sd_pin", nil, [F1], nil))
    end,
    ((not (V0 =:= nil orelse V0 =:= [])) andalso
        (not al_null(al_car(V0))) andalso
        (not (V1 =:= nil orelse V1 =:= [])) andalso
        (not al_null(al_car(V1)))).

%% Soundness regressions: (1) SROA `l.shr` by 60/61/63 on non-negative fixnums folds to 0 without 61-bit wrap or div-by-zero,
%% (2) R1-H `load2-win` rejects loop-header/backedge `B3` blocks so `B2` dominance of `nb3` stays intact, and
%% (3) R3-W1B `sink-dom` inserts sunk defs after leading `h.refine` pinned ops instead of breaking the pinned prefix.
xa_air_opt_r2_selftest() ->
    SroaUOk = ((xa_air_sroa_pow2(59, 1) == 576460752303423488) andalso
        (xa_air_sroa_pow2(60, 1) == 1152921504606846976) andalso
        (xa_air_sroa_pow2(61, 1) == 2305843009213693952) andalso
        (xa_air_sroa_fold_i64("l.shr", [['imm-i', 1152921504606846975], ['imm-i', 59]], #{}) =:= 1) andalso
        (xa_air_sroa_fold_i64("l.shr", [['imm-i', 104], ['imm-i', 60]], #{}) =:= 0) andalso
        (xa_air_sroa_fold_i64("l.shr", [['imm-i', 1152921504606846975], ['imm-i', 60]], #{}) =:= 0) andalso
        (xa_air_sroa_fold_i64("l.shr", [['imm-i', 1152921504606846975], ['imm-i', 61]], #{}) =:= 0) andalso
        (xa_air_sroa_fold_i64("l.shr", [['imm-i', 1152921504606846975], ['imm-i', 63]], #{}) =:= 0)),
    SSr = ("(air-module r2_sroa_shr\n" ++ "  (func sroa_shr61 ((x val)) -> (i64) (attrs (effects read alloc) loop-opt)\n" ++ "    (block entry ((x val))\n" ++ "      (= (v val) (h.vec.new x))\n" ++ "      (= (hdr i64) (l.load (type i64) v (i -5)))\n" ++ "      (= (q60 i64) (l.shr hdr (i 60))) (= (q61 i64) (l.shr hdr (i 61)))\n" ++ "      (= (c0 b1) (l.eq q60 (i 0))) (br c0 (ok) (bad)))\n" ++ "    (block ok () (ret q61))\n" ++ "    (block bad () (ret (i 99)))))\n"),
    PSr = xa_air_parse_str(SSr),
    MSr = case al_truthy(xa_air_err_p(PSr)) of
        true -> nil;
        false -> al_cdr(PSr)
    end,
    FSr = case (MSr =:= nil orelse MSr =:= []) of
        true -> nil;
        false -> xa_air_opt_sroa_fn(al_car(xa_air_mod_funcs(MSr)))
    end,
    VSr = case (FSr =:= nil orelse FSr =:= []) of
        true -> nil;
        false -> xa_air_verify_mod(xa_air_mk_mod("r2_sroa_shr", nil, [FSr], nil))
    end,
    SroaOk = case al_truthy(SroaUOk) of
        true ->
            ((not (VSr =:= nil orelse VSr =:= [])) andalso (not al_null(al_car(VSr))));
        false -> nil
    end,
    L2LhOk = xa_air_opt_r2_st_l2_ok_p("(attrs loop-header)"),
    L2BeOk = xa_air_opt_r2_st_l2_ok_p(""),
    SdPinOk = xa_air_opt_r2_st_r3sd_ok_p(),
    xa_air_opt_licm_st_fails(
        [
            xa_air_opt_licm_st_check(SroaOk, "sroa-shr60-shr61-no-wrap-div0"),
            xa_air_opt_licm_st_check(L2LhOk, "r1-l2-reject-loop-header-b3"),
            xa_air_opt_licm_st_check(L2BeOk, "r1-l2-reject-unmarked-backedge-b3"),
            xa_air_opt_licm_st_check(SdPinOk, "r3-sink-dom-after-pinned-refine")
        ],
        nil
    ).

%% Self-test guards for R2 typed-vec trunc width check and R3 dom-NCA sinking past pinned `h.refine` prefixes.
xa_air_opt_r2_st_guards_p() ->
    S1 = "(air-module r2_trm (func f ((x i8)) -> (i64) (attrs loop-opt) (block entry ((x i8)) (= (a i32) (l.zext (type i32) x)) (= (b i8) (l.trunc (type i8) a)) (= (c i64) (l.zext (type i64) b)) (ret c))))",
    P1 = xa_air_parse_str(S1),
    F1 = case al_truthy(xa_air_err_p(P1)) of
        true -> nil;
        false -> xa_air_opt_r2_tvec_clean_fn(al_car(xa_air_mod_funcs(al_cdr(P1))))
    end,
    V1 = case (F1 =:= nil orelse F1 =:= []) of
        true -> nil;
        false -> xa_air_verify_mod(xa_air_mk_mod("r2_trm", nil, [F1], nil))
    end,
    S2 = ("(air-module r3_ref (func f ((c b1) (p val) (k i64)) -> (i64) (attrs loop-opt) " ++ "(block entry ((c b1) (p val) (k i64)) (= (s i64) (l.select c (i 8) (i 0))) (= (g b1) (l.eq k (i 0))) (br g t_blk f_blk)) " ++ "(block t_blk () (= (pr val) (h.refine p (fact fix))) (= (pb i64) (l.val.bits pr)) (= (r i64) (l.add pb s)) (ret r)) " ++ "(block f_blk () (ret (i 0)))))"),
    P2 = xa_air_parse_str(S2),
    F2 = case al_truthy(xa_air_err_p(P2)) of
        true -> nil;
        false -> xa_air_opt_r3_sink_dom_fn(al_car(xa_air_mod_funcs(al_cdr(P2))))
    end,
    V2 = case (F2 =:= nil orelse F2 =:= []) of
        true -> nil;
        false -> xa_air_verify_mod(xa_air_mk_mod("r3_ref", nil, [F2], nil))
    end,
    ((not (V1 =:= nil orelse V1 =:= [])) andalso
        (not al_null(al_car(V1))) andalso
        (not (V2 =:= nil orelse V2 =:= [])) andalso
        (not al_null(al_car(V2)))).

%% If `av` is defined by `(l.fix.word (var w))` in a block dominating `b`, return `w`, else nil.
% -spec xa_air_uiv2_fixword_src(any(), integer(), any(), any(), any()) -> any().
xa_air_uiv2_fixword_src(Av, B, Valtbl, Blocks, Idom) ->
    St = xa_air_opt_licm_site(Av, Valtbl, Blocks),
    case ((St =:= nil orelse St =:= []) orelse
        al_null(al_nth(1, St)) orelse
        (not al_truthy(xa_air_v_dom_p(al_nth(0, St), B, Idom)))) of
        true -> nil;
        false ->
            Ins = al_nth(1, St),
            As = xa_air_inst_args(Ins),
            case ((xa_air_opt_licm_opstr(xa_air_inst_op(Ins)) =:= "l.fix.word") andalso
                (is_list(As) andalso As =/= []) andalso
                al_null(al_cdr(As)) andalso
                (xa_air_v_op_tag(al_car(As)) =:= var)) of
                true -> xa_air_v_op_arg1(al_car(As));
                false -> nil
            end
    end.

%% Find an existing `(= (dn i64) (l.sar (var bn) (i 3)))` in instruction vector `iv[i..n)`, else nil.
% -spec xa_air_uiv2_find_sar3(list(), integer(), integer(), any()) -> any().
xa_air_uiv2_find_sar3(Iv, I, N, Bn) ->
    case (I >= N) of
        true -> nil;
        false ->
            Ins = al_at(Iv, I),
            As = xa_air_inst_args(Ins),
            Ds = xa_air_inst_dsts(Ins),
            case ((xa_air_opt_licm_opstr(xa_air_inst_op(Ins)) =:= "l.sar") andalso
                (is_list(Ds) andalso Ds =/= []) andalso
                (is_list(As) andalso As =/= []) andalso
                al_pairp(al_cdr(As)) andalso
                (xa_air_v_op_tag(al_car(As)) =:= var) andalso
                (xa_air_v_op_arg1(al_car(As)) =:= Bn) andalso
                (xa_air_v_op_tag(al_car(al_cdr(As))) =:= 'imm-i') andalso
                (xa_air_v_op_arg1(al_car(al_cdr(As))) =:= 3)) of
                true -> xa_air_v_dst_name(al_car(Ds));
                false -> xa_air_uiv2_find_sar3(Iv, al_wrap((I + 1)), N, Bn)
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

