% [Alien pure view (erlang) | 85 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_air_ipa_loop_opt_p/1, xa_air_ipa_has_handler_p/3, xa_air_ipa_callee_ok_p/2, xa_air_ipa_call_ok_p/2, xa_air_ipa_origin_name/1, xa_air_ipa_strip_clone_attrs/2, xa_air_ipa_clone_attrs/3, xa_air_ipa_drop_bmask/2, xa_air_ipa_fresh_name/3, xa_air_ipa_val_caps_ok_p/2, xa_air_ipa_ops_all_val_p/2, xa_air_ipa_ops_ref_p/2, xa_air_ipa_ops_ref_except_p/4, xa_air_ipa_repeat/3, xa_air_ipa_get_cnt/2, xa_air_ipa_clo_origin/3, xa_air_ipa_add_inc_ops/2, xa_air_ipa_collect_inc/4, xa_air_ipa_edges_all_in_p/3, xa_air_ipa_seed_bp/5, xa_air_ipa_seed_blks/5, xa_air_ipa_prune_bp/5, xa_air_ipa_alias_gfp/4, xa_air_ipa_hof_aliases/2, xa_air_ipa_hof_cls_inst/10, xa_air_ipa_hof_cls_insts/12, xa_air_ipa_hof_edge_ok_p/3, xa_air_ipa_hof_branch_ok_p/4, xa_air_ipa_hof_cls_term/12, xa_air_ipa_has_invoke_p/2, xa_air_ipa_hof_scan_blks/13, xa_air_ipa_hof_analyze/3, xa_air_ipa_drop_alias_params/3, xa_air_ipa_drop_alias_args/4, xa_air_ipa_hof_rw_blk_ref/6, xa_air_ipa_hof_rw_term_ops/7, xa_air_ipa_hof_rw_insts/10, xa_air_ipa_hof_rw_blks/14, xa_air_ipa_hof_clone/7, xa_air_ipa_pick_hof_arg/5, xa_air_ipa_get_lam_tgt/5, xa_air_ipa_get_hof_spec/8, xa_air_ipa_hof_rw_call/4, xa_air_ipa_hof_rw_tail/4, xa_air_ipa_hof_caller_insts/8, xa_air_ipa_hof_caller_blks/8, xa_air_ipa_drop_dead_clo_insts/6, xa_air_ipa_drop_dead_clo_blks/6, xa_air_ipa_top_init_p/1, xa_air_ipa_blks_clo_new_p/3, xa_air_ipa_insts_clo_new_p/3, xa_air_ipa_hof_caller/2, xa_air_ipa_spec_hof_loop/5, xa_air_ipa_spec_hof/2, xa_air_ipa_find_def_idx/4, xa_air_ipa_const_sym_of/2, xa_air_ipa_scan_raw_stores/10, xa_air_ipa_slots_list/4, xa_air_ipa_match_raw_ret/5, xa_air_ipa_match_ret_blk/3, xa_air_ipa_ret_scan_blks/8, xa_air_ipa_ret_shape_p/3, xa_air_ipa_ret_analyze/1, xa_air_ipa_drop_inst_idxs/5, xa_air_ipa_ret_clone_blks/5, xa_air_ipa_ret_clone/5, xa_air_ipa_var_escapes_insts_p/4, xa_air_ipa_var_escapes_p/4, xa_air_ipa_fresh_dsts/5, xa_air_ipa_emit_raw_stores/5, xa_air_ipa_emit_recon/7, xa_air_ipa_get_ret_spec/5, xa_air_ipa_ret_caller_insts/12, xa_air_ipa_ret_caller_blks/10, xa_air_ipa_ret_caller/2, xa_air_ipa_build_ret_info/2, xa_air_ipa_ret_sroa_loop/5, xa_air_ipa_ret_sroa/2, xa_air_opt_h_inline_update_cands/5, xa_air_opt_h_inline_has_site_p/5, xa_air_opt_h_inline_insts_site_p/5, xa_air_ipa_st_src_a/0, xa_air_ipa_st_src_b/0, xa_air_ipa_selftest/0, xa_air_opt_l_sbpos_split_cands/8]).

%% True when `fn` carries the `-O2` `loop-opt` attribute.
xa_air_ipa_loop_opt_p(Fn) ->
    xa_air_opt_licm_tag_p(xa_air_fn_attrs(Fn), "loop-opt").

%% True when any block of `blocks` from `b` carries a `handler` attribute.
% -spec xa_air_ipa_has_handler_p(any(), integer(), integer()) -> any().
xa_air_ipa_has_handler_p(Blocks, B, Nb) ->
    case (B >= Nb) of
        true -> nil;
        false -> case al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(al_at(Blocks, B)), "handler")) of
            true -> true;
            false -> xa_air_ipa_has_handler_p(Blocks, al_wrap((B + 1)), Nb)
        end
    end.

%% True when `fn` is eligible as an IPA callee within `max-insts` total instructions.
% -spec xa_air_ipa_callee_ok_p(any(), integer()) -> any().
xa_air_ipa_callee_ok_p(Fn, MaxInsts) ->
    case ((Fn =:= nil orelse Fn =:= []) orelse al_truthy(xa_air_opt_h_inline_fn_forbidden_attr_p(Fn))) of
        true -> nil;
        false ->
            Blks = xa_air_fn_blocks(Fn),
            Nb = al_len(Blks),
            ((Nb > 0) andalso
                (xa_list_len(xa_air_blk_params(al_at(Blks, 0))) =:= xa_list_len(xa_air_fn_params(Fn))) andalso
                (not al_truthy(xa_air_ipa_has_handler_p(Blks, 0, Nb))) andalso
                (xa_air_opt_h_inline_count_insts_blks(Blks, 0, Nb, 0) =< MaxInsts))
    end.

%% True when a `call` instruction has no attributes or facts blocking IPA specialization.
xa_air_ipa_call_ok_p(Ins, Vt) ->
    Attrs = xa_air_inst_attrs(Ins),
    Facts = xa_air_inst_facts(Ins),
    ((not al_truthy(xa_air_v_has_attr_p(Attrs, "noinline"))) andalso
        (not al_truthy(xa_air_v_has_attr_p(Attrs, "ret-guard"))) andalso
        (not al_truthy(xa_air_v_has_attr_p(Attrs, "cap"))) andalso
        (not al_truthy(xa_air_v_has_attr_p(Attrs, "caps"))) andalso
        (not al_truthy(xa_air_v_has_fact_p(Facts, "unique"))) andalso
        (not al_truthy(xa_air_v_has_fact_p(Facts, "consuming"))) andalso
        (not al_truthy(xa_air_opt_h_inline_dsts_unique_p(xa_air_inst_dsts(Ins), Vt)))).

%% Returns the originating source function name of `fn`, preserving any existing `ipa-owner` attribute.
xa_air_ipa_origin_name(Fn) ->
    A = xa_air_v_get_attr(xa_air_fn_attrs(Fn), "ipa-owner"),
    case ((is_list(A) andalso A =/= []) andalso is_list(al_cdr(A))) of
        true -> al_cdr(A);
        false -> xa_air_fn_name(Fn)
    end.

%% Strips `entry`, `ffi-export`, and `ipa-owner` attributes from `attrs` for a specialized clone.
xa_air_ipa_strip_clone_attrs(Attrs, Acc) ->
    case (Attrs =:= nil orelse Attrs =:= []) of
        true -> lists:reverse(Acc);
        false -> case al_truthy(begin
            A = al_car(Attrs),
            case (A =:= "entry") of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case (A =:= "ffi-export") of
                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                        _ ->
                            case (is_list(A) andalso A =/= []) of
                                true ->
                                    begin
                                        K = al_str(al_car(A)),
                                        ((K =:= "entry") orelse (K =:= "ffi-export") orelse (K =:= "ipa-owner"))
                                    end;
                                false -> nil
                            end
                    end
            end
        end) of
            true -> xa_air_ipa_strip_clone_attrs(al_cdr(Attrs), Acc);
            false -> xa_air_ipa_strip_clone_attrs(al_cdr(Attrs), al_cons(al_car(Attrs), Acc))
        end
    end.

%% Builds clone function attributes from `attrs`, `caller-attrs`, and originating source name `own`:
%% strips `entry`/`ffi-export`, copies `loop-opt`/`no-loop-vec`/`acr-preempt` from `caller-attrs`, and attaches `ipa-owner`.
xa_air_ipa_clone_attrs(Attrs, CallerAttrs, Own) ->
    Base = xa_air_ipa_strip_clone_attrs(Attrs, nil),
    A1 = case al_truthy(xa_air_opt_licm_tag_p(Base, "loop-opt")) of
        true -> Base;
        false -> al_cons("loop-opt", Base)
    end,
    A2 = case (al_truthy(xa_air_opt_licm_tag_p(CallerAttrs, "no-loop-vec")) andalso
        (not al_truthy(xa_air_opt_licm_tag_p(A1, "no-loop-vec")))) of
        true -> al_cons("no-loop-vec", A1);
        false -> A1
    end,
    A3 = case (al_truthy(xa_air_opt_licm_tag_p(CallerAttrs, "acr-preempt")) andalso
        (not al_truthy(xa_air_opt_licm_tag_p(A2, "acr-preempt")))) of
        true -> al_cons("acr-preempt", A2);
        false -> A2
    end,
    al_cons(['ipa-owner', Own], A3).

%% Drops any `(bmask ...)` attribute from `attrs` (argument positions change when HOF calls are specialized).
xa_air_ipa_drop_bmask(Attrs, Acc) ->
    case (Attrs =:= nil orelse Attrs =:= []) of
        true -> lists:reverse(Acc);
        false -> case (al_pairp(al_car(Attrs)) andalso (al_str(al_car(al_car(Attrs))) =:= "bmask")) of
            true -> xa_air_ipa_drop_bmask(al_cdr(Attrs), Acc);
            false -> xa_air_ipa_drop_bmask(al_cdr(Attrs), al_cons(al_car(Attrs), Acc))
        end
    end.

%% Allocates a fresh ASCII-safe module-private function name `__ipa_<pfx>_<id>` not in `fm`.
% -spec xa_air_ipa_fresh_name(any(), integer(), any()) -> any().
xa_air_ipa_fresh_name(Pfx, Id, Fm) ->
    Cand = ("__ipa_" ++ (Pfx ++ ("_" ++ al_str(Id)))),
    case maps:is_key(Cand, Fm) of
        true -> xa_air_ipa_fresh_name(Pfx, al_wrap((Id + 1)), Fm);
        false -> al_cons(Cand, al_wrap((Id + 1)))
    end.

%% True when every operand of `ops` has type `val` in `vt` and carries neither `unique` nor `consuming`.
xa_air_ipa_val_caps_ok_p(Ops, Vt) ->
    case (Ops =:= nil orelse Ops =:= []) of
        true -> true;
        false -> case (not (xa_air_v_op_tag(al_car(Ops)) =:= var)) of
            true -> nil;
            false -> Nm = xa_air_v_op_arg1(al_car(Ops)),
            Ty = xa_air_v_op_type(al_car(Ops), Vt),
            Fs = xa_air_v_val_facts(Nm, Vt),
            case ((not (Ty =:= nil orelse Ty =:= [])) andalso
                (al_str(Ty) =:= "val") andalso
                (not al_truthy(xa_air_v_has_fact_p(Fs, "unique"))) andalso
                (not al_truthy(xa_air_v_has_fact_p(Fs, "consuming")))) of
                true -> xa_air_ipa_val_caps_ok_p(al_cdr(Ops), Vt);
                false -> nil
            end
        end
    end.

%% True when every operand of `ops` has type `val` in `vt`.
xa_air_ipa_ops_all_val_p(Ops, Vt) ->
    case (Ops =:= nil orelse Ops =:= []) of
        true -> true;
        false -> Ty = xa_air_v_op_type(al_car(Ops), Vt),
        case ((not (Ty =:= nil orelse Ty =:= [])) andalso (al_str(Ty) =:= "val")) of
            true -> xa_air_ipa_ops_all_val_p(al_cdr(Ops), Vt);
            false -> nil
        end
    end.

%% True when any operand of `ops` references a variable in `vset` (recursing into blk-ref/sw-arm).
xa_air_ipa_ops_ref_p(Ops, Vset) ->
    case (Ops =:= nil orelse Ops =:= []) of
        true -> nil;
        false -> Op = al_car(Ops),
        Tag = case (is_list(Op) andalso Op =/= []) of
            true -> al_car(Op);
            false -> nil
        end,
        case (Tag =:= var) of
            true -> case maps:is_key(al_nth(1, Op), Vset) of
                true -> true;
                false -> xa_air_ipa_ops_ref_p(al_cdr(Ops), Vset)
            end;
            false -> case (Tag =:= 'blk-ref') of
                true -> xa_air_ipa_ops_ref_p(xa_append_fast(al_nth(2, Op), al_cdr(Ops)), Vset);
                false -> case (Tag =:= 'sw-arm') of
                    true -> xa_air_ipa_ops_ref_p(al_cons(al_nth(2, Op), al_cdr(Ops)), Vset);
                    false -> xa_air_ipa_ops_ref_p(al_cdr(Ops), Vset)
                end
            end
        end
    end.

%% True when any operand of `ops` except index `skip` references a variable in `vset`.
% -spec xa_air_ipa_ops_ref_except_p(any(), integer(), integer(), any()) -> any().
xa_air_ipa_ops_ref_except_p(Ops, I, Skip, Vset) ->
    case (Ops =:= nil orelse Ops =:= []) of
        true -> nil;
        false -> case (I =:= Skip) of
            true -> xa_air_ipa_ops_ref_except_p(al_cdr(Ops), al_wrap((I + 1)), Skip, Vset);
            false -> case ((xa_air_v_op_tag(al_car(Ops)) =:= var) andalso
                maps:is_key(xa_air_v_op_arg1(al_car(Ops)), Vset)) of
                true -> true;
                false -> xa_air_ipa_ops_ref_except_p(al_cdr(Ops), al_wrap((I + 1)), Skip, Vset)
            end
        end
    end.

%% Builds a list of `n` copies of `v`.
% -spec xa_air_ipa_repeat(integer(), any(), any()) -> any().
xa_air_ipa_repeat(N, V, Acc) ->
    case (N =< 0) of
        true -> Acc;
        false -> xa_air_ipa_repeat(al_wrap((N - 1)), V, al_cons(V, Acc))
    end.

%% Gets the integer count for `k` in map `m`, defaulting to 0.
xa_air_ipa_get_cnt(M, K) ->
    V = maps:get(K, M, nil),
    case (V =:= nil orelse V =:= []) of
        true -> 0;
        false -> V
    end.

%% Resolves `opnd` to a known local `h.clo.new` closure `(lam-name lam-fn caps k)` in `caller`, or nil.
xa_air_ipa_clo_origin(Opnd, Caller, Fm) ->
    case (not (xa_air_v_op_tag(Opnd) =:= var)) of
        true -> nil;
        false ->
            Vt = xa_air_fn_valtbl(Caller),
            Ve = maps:get(xa_air_v_op_arg1(Opnd), Vt, nil),
            case ((Ve =:= nil orelse Ve =:= []) orelse (not (al_nth(5, Ve) =:= "h.clo.new"))) of
                true -> nil;
                false ->
                    Ins = al_at(xa_air_blk_insts(al_at(xa_air_fn_blocks(Caller), al_nth(3, Ve))), al_nth(4, Ve)),
                    Args = xa_air_inst_args(Ins),
                    Lname = case ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-sym')) of
                        true -> al_str(xa_air_v_op_arg1(al_car(Args)));
                        false -> nil
                    end,
                    Lfn = case (Lname =:= nil orelse Lname =:= []) of
                        true -> nil;
                        false -> maps:get(Lname, Fm, nil)
                    end,
                    Caps = case (is_list(Args) andalso Args =/= []) of
                        true -> al_cdr(Args);
                        false -> nil
                    end,
                    Nc = xa_list_len(Caps),
                    case ((Lfn =:= nil orelse Lfn =:= []) orelse
                        (Nc > 4) orelse
                        (not al_truthy(xa_air_sroa_lam_ok_p(Lfn))) orelse
                        (not al_truthy(xa_air_ipa_val_caps_ok_p(Caps, Vt)))) of
                        true -> nil;
                        false ->
                            Lblks = xa_air_fn_blocks(Lfn),
                            Lnb = al_len(Lblks),
                            Ok = case (Nc =:= 0) of
                                true -> (al_len(xa_air_sroa_self_scan(Lblks, 0, Lnb, #{})) =:= 0);
                                false -> (not al_truthy(xa_air_opt_h_inline_entry_has_pred_p(Lblks, 0, Lnb, xa_air_fn_blkidx(Lfn))))
                            end,
                            case al_truthy(Ok) of
                                true -> [Lname, Lfn, Caps, Nc];
                                false -> nil
                            end
                    end
            end
    end.

%% Records incoming block-reference argument lists for each target block name into `inc`.
xa_air_ipa_add_inc_ops(Ops, Inc) ->
    case (Ops =:= nil orelse Ops =:= []) of
        true -> Inc;
        false -> Op = al_car(Ops),
        Tag = case (is_list(Op) andalso Op =/= []) of
            true -> al_car(Op);
            false -> nil
        end,
        case (Tag =:= 'blk-ref') of
            true -> Bn = al_nth(1, Op),
            xa_air_ipa_add_inc_ops(al_cdr(Ops), al_put(Inc, Bn, al_cons(al_nth(2, Op), maps:get(Bn, Inc, nil))));
            false -> case (Tag =:= 'sw-arm') of
                true -> xa_air_ipa_add_inc_ops(al_cons(al_nth(2, Op), al_cdr(Ops)), Inc);
                false -> xa_air_ipa_add_inc_ops(al_cdr(Ops), Inc)
            end
        end
    end.

%% Collects all incoming edge argument lists per block name across `blocks`.
% -spec xa_air_ipa_collect_inc(any(), integer(), integer(), any()) -> any().
xa_air_ipa_collect_inc(Blocks, B, Nb, Inc) ->
    case (B >= Nb) of
        true -> Inc;
        false ->
            Term = xa_air_blk_term(al_at(Blocks, B)),
            xa_air_ipa_collect_inc(
                Blocks,
                al_wrap((B + 1)),
                Nb,
                case (Term =:= nil orelse Term =:= []) of
                    true -> Inc;
                    false -> xa_air_ipa_add_inc_ops(xa_air_term_args(Term), Inc)
                end
            )
    end.

%% True when every incoming edge list in `edges` passes a variable in `aset` at index `pos`.
% -spec xa_air_ipa_edges_all_in_p(any(), integer(), any()) -> any().
xa_air_ipa_edges_all_in_p(Edges, Pos, Aset) ->
    case (Edges =:= nil orelse Edges =:= []) of
        true -> true;
        false -> A = al_nth(Pos, al_car(Edges)),
        case ((not (A =:= nil orelse A =:= [])) andalso
            (xa_air_v_op_tag(A) =:= var) andalso
            maps:is_key(xa_air_v_op_arg1(A), Aset)) of
            true -> xa_air_ipa_edges_all_in_p(al_cdr(Edges), Pos, Aset);
            false -> nil
        end
    end.

%% Seeds candidate alias set with `root` and every non-entry block parameter of type `val`.
% -spec xa_air_ipa_seed_bp(any(), integer(), any(), any(), any()) -> any().
xa_air_ipa_seed_bp(Params, J, Bname, Pinfo, Aset) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> al_cons(Pinfo, Aset);
        false ->
            P = al_car(Params),
            Nm = xa_air_v_param_name(P),
            Ty = al_str(xa_air_v_param_type(P)),
            case (Ty =:= "val") of
                true ->
                    xa_air_ipa_seed_bp(
                        al_cdr(Params),
                        al_wrap((J + 1)),
                        Bname,
                        al_put(Pinfo, Nm, al_cons(Bname, J)),
                        al_put(Aset, Nm, true)
                    );
                false -> xa_air_ipa_seed_bp(al_cdr(Params), al_wrap((J + 1)), Bname, Pinfo, Aset)
            end
    end.

%% Seeds candidate alias block parameters across blocks `1..nb-1`.
% -spec xa_air_ipa_seed_blks(any(), integer(), integer(), any(), any()) -> any().
xa_air_ipa_seed_blks(Blocks, B, Nb, Pinfo, Aset) ->
    case (B >= Nb) of
        true -> al_cons(Pinfo, Aset);
        false ->
            Blk = al_at(Blocks, B),
            R = xa_air_ipa_seed_bp(xa_air_blk_params(Blk), 0, xa_air_blk_name(Blk), Pinfo, Aset),
            xa_air_ipa_seed_blks(Blocks, al_wrap((B + 1)), Nb, al_car(R), al_cdr(R))
    end.

%% Prunes one round of candidate block parameters whose incoming edges are not all in `aset`.
xa_air_ipa_prune_bp(Ks, Pinfo, Inc, Aset, Chg) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> al_cons(Aset, Chg);
        false ->
            Nm = al_car(Ks),
            Pj = maps:get(Nm, Pinfo, nil),
            Edges = maps:get(al_car(Pj), Inc, nil),
            Ok = case (is_list(Edges) andalso Edges =/= []) of
                true ->
                    xa_air_ipa_edges_all_in_p(Edges, al_cdr(Pj), Aset);
                false -> nil
            end,
            case al_truthy(Ok) of
                true -> xa_air_ipa_prune_bp(al_cdr(Ks), Pinfo, Inc, Aset, Chg);
                false -> xa_air_ipa_prune_bp(al_cdr(Ks), Pinfo, Inc, maps:remove(Nm, Aset), true)
            end
    end.

%% Greatest-fixed-point computation of block-parameter aliases of entry parameter `root`.
% -spec xa_air_ipa_alias_gfp(any(), any(), any(), integer()) -> any().
xa_air_ipa_alias_gfp(Pinfo, Inc, Aset, Fuel) ->
    case (Fuel =< 0) of
        true -> Aset;
        false ->
            R = xa_air_ipa_prune_bp(maps:keys(Pinfo), Pinfo, Inc, Aset, nil),
            case al_truthy(al_cdr(R)) of
                true -> xa_air_ipa_alias_gfp(Pinfo, Inc, al_car(R), al_wrap((Fuel - 1)));
                false -> al_car(R)
            end
    end.

%% Computes the alias set of entry parameter `idx` in `hof`, or nil if entry back-edges break it.
% -spec xa_air_ipa_hof_aliases(any(), integer()) -> any().
xa_air_ipa_hof_aliases(Hof, Idx) ->
    Blocks = xa_air_fn_blocks(Hof),
    Nb = al_len(Blocks),
    E = al_at(Blocks, 0),
    P = al_nth(Idx, xa_air_blk_params(E)),
    case ((P =:= nil orelse P =:= []) orelse (not (al_str(xa_air_v_param_type(P)) =:= "val"))) of
        true -> nil;
        false ->
            Root = xa_air_v_param_name(P),
            Inc = xa_air_ipa_collect_inc(Blocks, 0, Nb, #{}),
            Sd = xa_air_ipa_seed_blks(Blocks, 1, Nb, #{}, al_put(#{}, Root, true)),
            Aset = xa_air_ipa_alias_gfp(al_car(Sd), Inc, al_cdr(Sd), al_wrap((al_len(al_car(Sd)) + 2))),
            EEdges = maps:get(xa_air_blk_name(E), Inc, nil),
            case ((EEdges =:= nil orelse EEdges =:= []) orelse
                al_truthy(xa_air_ipa_edges_all_in_p(EEdges, Idx, Aset))) of
                true -> Aset;
                false -> nil
            end
    end.

%% Classifies one instruction's uses of `aset` inside `hof`; returns updated `sites` or nil on escape.
% -spec xa_air_ipa_hof_cls_inst(any(), any(), any(), any(), any(), integer(), integer(), any(), any(), any()) -> any().
xa_air_ipa_hof_cls_inst(Ins, Key, HofName, HofParams, HofRets, Idx, Larity, Vt, Aset, Sites) ->
    Args = xa_air_inst_args(Ins),
    case (not al_truthy(xa_air_ipa_ops_ref_p(Args, Aset))) of
        true -> Sites;
        false ->
            Op = al_str(xa_air_inst_op(Ins)),
            Dsts = xa_air_inst_dsts(Ins),
            case ((Op =:= "call.clo") andalso
                (is_list(Args) andalso Args =/= []) andalso
                (xa_air_v_op_tag(al_car(Args)) =:= var) andalso
                maps:is_key(xa_air_v_op_arg1(al_car(Args)), Aset) andalso
                (not al_truthy(xa_air_ipa_ops_ref_p(al_cdr(Args), Aset))) andalso
                (is_list(Dsts) andalso Dsts =/= []) andalso
                al_null(al_cdr(Dsts)) andalso
                (al_str(xa_air_v_dst_type(al_car(Dsts))) =:= "val") andalso
                al_truthy(xa_air_sroa_clo_attrs_ok(xa_air_inst_attrs(Ins))) andalso
                (xa_list_len(al_cdr(Args)) =:= Larity) andalso
                al_truthy(xa_air_ipa_ops_all_val_p(al_cdr(Args), Vt))) of
                true -> al_put(Sites, Key, clo);
                false -> case ((Op =:= "call.rt") andalso
                    (is_list(Args) andalso Args =/= []) andalso
                    al_pairp(al_cdr(Args)) andalso
                    (xa_air_v_callee_name(Args) =:= "rt_b_funcall") andalso
                    (xa_air_v_op_tag(al_nth(1, Args)) =:= var) andalso
                    maps:is_key(xa_air_v_op_arg1(al_nth(1, Args)), Aset) andalso
                    (not al_truthy(xa_air_ipa_ops_ref_p(al_cdr(al_cdr(Args)), Aset))) andalso
                    (is_list(Dsts) andalso Dsts =/= []) andalso
                    al_null(al_cdr(Dsts)) andalso
                    (al_str(xa_air_v_dst_type(al_car(Dsts))) =:= "val") andalso
                    al_truthy(xa_air_sroa_clo_attrs_ok(xa_air_inst_attrs(Ins))) andalso
                    (xa_list_len(al_cdr(al_cdr(Args))) =:= Larity) andalso
                    al_truthy(xa_air_ipa_ops_all_val_p(al_cdr(al_cdr(Args)), Vt))) of
                    true -> al_put(Sites, Key, fc);
                    false -> case ((Op =:= "call") andalso
                        (is_list(Args) andalso Args =/= []) andalso
                        (xa_air_v_callee_name(Args) =:= HofName) andalso
                        al_truthy(xa_air_ipa_call_ok_p(Ins, Vt)) andalso
                        al_truthy(xa_air_opt_h_inline_args_match_p(al_cdr(Args), HofParams, Vt)) andalso
                        al_truthy(xa_air_opt_h_inline_dsts_match_p(Dsts, HofRets)) andalso
                        al_truthy(begin
                            A = al_nth(Idx, al_cdr(Args)),
                            ((not (A =:= nil orelse A =:= [])) andalso
                                (xa_air_v_op_tag(A) =:= var) andalso
                                maps:is_key(xa_air_v_op_arg1(A), Aset))
                        end) andalso
                        (not al_truthy(xa_air_ipa_ops_ref_except_p(al_cdr(Args), 0, Idx, Aset)))) of
                        true -> al_put(Sites, Key, self);
                        false -> nil
                    end
                end
            end
    end.

%% Classifies all instructions of block `b` inside `hof`.
% -spec xa_air_ipa_hof_cls_insts(any(), integer(), integer(), integer(), any(), any(), any(), integer(), integer(), any(), any(), any()) -> any().
xa_air_ipa_hof_cls_insts(Insts, I, N, B, HofName, HofParams, HofRets, Idx, Larity, Vt, Aset, Sites) ->
    case (Sites =:= nil orelse Sites =:= []) of
        true -> nil;
        false -> case (I >= N) of
            true -> Sites;
            false -> Ns = xa_air_ipa_hof_cls_inst(
                al_at(Insts, I),
                xa_air_sroa_key(B, I),
                HofName,
                HofParams,
                HofRets,
                Idx,
                Larity,
                Vt,
                Aset,
                Sites
            ),
            xa_air_ipa_hof_cls_insts(
                Insts,
                al_wrap((I + 1)),
                N,
                B,
                HofName,
                HofParams,
                HofRets,
                Idx,
                Larity,
                Vt,
                Aset,
                Ns
            )
        end
    end.

%% Checks that every edge argument in `bargs` that belongs to `aset` lands on a target param in `aset`.
xa_air_ipa_hof_edge_ok_p(Bargs, Tparams, Aset) ->
    case ((Bargs =:= nil orelse Bargs =:= []) andalso (Tparams =:= nil orelse Tparams =:= [])) of
        true -> true;
        false -> case ((Bargs =:= nil orelse Bargs =:= []) orelse (Tparams =:= nil orelse Tparams =:= [])) of
            true -> nil;
            false -> A = al_car(Bargs),
            Tp = al_car(Tparams),
            case ((xa_air_v_op_tag(A) =:= var) andalso
                maps:is_key(xa_air_v_op_arg1(A), Aset) andalso
                (not maps:is_key(xa_air_v_param_name(Tp), Aset))) of
                true -> nil;
                false -> xa_air_ipa_hof_edge_ok_p(al_cdr(Bargs), al_cdr(Tparams), Aset)
            end
        end
    end.

%% Checks all `blk-ref` targets of a jump/br/switch terminator for `aset` escapes.
xa_air_ipa_hof_branch_ok_p(Ops, Blocks, Blkidx, Aset) ->
    case (Ops =:= nil orelse Ops =:= []) of
        true -> true;
        false -> Op = al_car(Ops),
        Tag = case (is_list(Op) andalso Op =/= []) of
            true -> al_car(Op);
            false -> nil
        end,
        case (Tag =:= var) of
            true -> case maps:is_key(al_nth(1, Op), Aset) of
                true -> nil;
                false -> xa_air_ipa_hof_branch_ok_p(al_cdr(Ops), Blocks, Blkidx, Aset)
            end;
            false -> case (Tag =:= 'blk-ref') of
                true -> Bi = maps:get(al_nth(1, Op), Blkidx, nil),
                case ((Bi =:= nil orelse Bi =:= []) orelse
                    (not al_truthy(xa_air_ipa_hof_edge_ok_p(al_nth(2, Op), xa_air_blk_params(al_at(Blocks, Bi)), Aset)))) of
                    true -> nil;
                    false -> xa_air_ipa_hof_branch_ok_p(al_cdr(Ops), Blocks, Blkidx, Aset)
                end;
                false -> case (Tag =:= 'sw-arm') of
                    true -> xa_air_ipa_hof_branch_ok_p(al_cons(al_nth(2, Op), al_cdr(Ops)), Blocks, Blkidx, Aset);
                    false -> xa_air_ipa_hof_branch_ok_p(al_cdr(Ops), Blocks, Blkidx, Aset)
                end
            end
        end
    end.

%% Classifies one block's terminator for `aset`; returns updated `tsites` or nil on escape.
% -spec xa_air_ipa_hof_cls_term(any(), integer(), any(), any(), any(), any(), any(), integer(), integer(), any(), any(), any()) -> any().
xa_air_ipa_hof_cls_term(Term, B, Blocks, Blkidx, HofName, HofParams, HofRets, Idx, Larity, Vt, Aset, Tsites) ->
    case (Term =:= nil orelse Term =:= []) of
        true -> Tsites;
        false ->
            Args = xa_air_term_args(Term),
            case (not al_truthy(xa_air_ipa_ops_ref_p(Args, Aset))) of
                true -> Tsites;
                false ->
                    Op = al_str(xa_air_term_op(Term)),
                    case ((Op =:= "jump") orelse (Op =:= "br") orelse (Op =:= "switch")) of
                        true -> case al_truthy(xa_air_ipa_hof_branch_ok_p(Args, Blocks, Blkidx, Aset)) of
                            true -> Tsites;
                            false -> nil
                        end;
                        false -> case ((Op =:= "tailcall.clo") andalso
                            (is_list(Args) andalso Args =/= []) andalso
                            (xa_air_v_op_tag(al_car(Args)) =:= var) andalso
                            maps:is_key(xa_air_v_op_arg1(al_car(Args)), Aset) andalso
                            (not al_truthy(xa_air_ipa_ops_ref_p(al_cdr(Args), Aset))) andalso
                            (HofRets =:= ["val"]) andalso
                            al_truthy(xa_air_sroa_clo_attrs_ok(xa_air_term_attrs(Term))) andalso
                            (xa_list_len(al_cdr(Args)) =:= Larity) andalso
                            al_truthy(xa_air_ipa_ops_all_val_p(al_cdr(Args), Vt))) of
                            true -> al_put(Tsites, B, 'tail-clo');
                            false -> case ((Op =:= "tailcall") andalso
                                (is_list(Args) andalso Args =/= []) andalso
                                (xa_air_v_callee_name(Args) =:= HofName) andalso
                                al_null(xa_air_term_attrs(Term)) andalso
                                al_truthy(xa_air_opt_h_inline_args_match_p(al_cdr(Args), HofParams, Vt)) andalso
                                al_truthy(begin
                                    A = al_nth(Idx, al_cdr(Args)),
                                    ((not (A =:= nil orelse A =:= [])) andalso
                                        (xa_air_v_op_tag(A) =:= var) andalso
                                        maps:is_key(xa_air_v_op_arg1(A), Aset))
                                end) andalso
                                (not al_truthy(xa_air_ipa_ops_ref_except_p(al_cdr(Args), 0, Idx, Aset)))) of
                                true -> al_put(Tsites, B, 'tail-self');
                                false -> nil
                            end
                        end
                    end
            end
    end.

%% True when `sites` or `tsites` contains at least one actual closure invocation (`clo`/`fc`/`tail-clo`).
xa_air_ipa_has_invoke_p(Ks, M) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> nil;
        false -> case al_truthy(begin
            V = maps:get(al_car(Ks), M, nil),
            ((V =:= clo) orelse (V =:= fc) orelse (V =:= 'tail-clo'))
        end) of
            true -> true;
            false -> xa_air_ipa_has_invoke_p(al_cdr(Ks), M)
        end
    end.

%% Walks all blocks of `hof` classifying uses of `aset`; returns `(aset sites tsites)` or nil.
% -spec xa_air_ipa_hof_scan_blks(any(), integer(), integer(), any(), any(), any(), any(), integer(), integer(), any(), any(), any(), any()) -> any().
xa_air_ipa_hof_scan_blks(Blocks, B, Nb, Blkidx, HofName, HofParams, HofRets, Idx, Larity, Vt, Aset, Sites, Tsites) ->
    case (B >= Nb) of
        true ->
            case (al_truthy(xa_air_ipa_has_invoke_p(maps:keys(Sites), Sites)) orelse
                al_truthy(xa_air_ipa_has_invoke_p(maps:keys(Tsites), Tsites))) of
                true -> [Aset, Sites, Tsites];
                false -> nil
            end;
        false ->
            Blk = al_at(Blocks, B),
            Insts = xa_air_blk_insts(Blk),
            S1 = xa_air_ipa_hof_cls_insts(
                Insts,
                0,
                al_len(Insts),
                B,
                HofName,
                HofParams,
                HofRets,
                Idx,
                Larity,
                Vt,
                Aset,
                Sites
            ),
            case (S1 =:= nil orelse S1 =:= []) of
                true -> nil;
                false ->
                    T1 = xa_air_ipa_hof_cls_term(
                        xa_air_blk_term(Blk),
                        B,
                        Blocks,
                        Blkidx,
                        HofName,
                        HofParams,
                        HofRets,
                        Idx,
                        Larity,
                        Vt,
                        Aset,
                        Tsites
                    ),
                    case (T1 =:= nil orelse T1 =:= []) of
                        true -> nil;
                        false ->
                            xa_air_ipa_hof_scan_blks(
                                Blocks,
                                al_wrap((B + 1)),
                                Nb,
                                Blkidx,
                                HofName,
                                HofParams,
                                HofRets,
                                Idx,
                                Larity,
                                Vt,
                                Aset,
                                S1,
                                T1
                            )
                    end
            end
    end.

%% Analyzes whether `hof` can be specialized for parameter `idx` with a lambda of arity `larity`.
% -spec xa_air_ipa_hof_analyze(any(), integer(), integer()) -> any().
xa_air_ipa_hof_analyze(Hof, Idx, Larity) ->
    Aset = xa_air_ipa_hof_aliases(Hof, Idx),
    case (Aset =:= nil orelse Aset =:= []) of
        true -> nil;
        false ->
            Blocks = xa_air_fn_blocks(Hof),
            xa_air_ipa_hof_scan_blks(
                Blocks,
                0,
                al_len(Blocks),
                xa_air_fn_blkidx(Hof),
                xa_air_fn_name(Hof),
                xa_air_fn_params(Hof),
                xa_air_fn_rets(Hof),
                Idx,
                Larity,
                xa_air_fn_valtbl(Hof),
                Aset,
                #{},
                #{}
            )
    end.

%% Drops parameters whose names belong to `aset` from `params`.
xa_air_ipa_drop_alias_params(Params, Aset, Acc) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> lists:reverse(Acc);
        false ->
            P = al_car(Params),
            xa_air_ipa_drop_alias_params(
                al_cdr(Params),
                Aset,
                case maps:is_key(xa_air_v_param_name(P), Aset) of
                    true -> Acc;
                    false -> al_cons(P, Acc)
                end
            )
    end.

%% Drops edge arguments corresponding to target block parameters in `aset`.
xa_air_ipa_drop_alias_args(Bargs, Tparams, Aset, Acc) ->
    case ((Bargs =:= nil orelse Bargs =:= []) orelse (Tparams =:= nil orelse Tparams =:= [])) of
        true -> lists:reverse(Acc);
        false ->
            xa_air_ipa_drop_alias_args(
                al_cdr(Bargs),
                al_cdr(Tparams),
                Aset,
                case maps:is_key(xa_air_v_param_name(al_car(Tparams)), Aset) of
                    true -> Acc;
                    false -> al_cons(al_car(Bargs), Acc)
                end
            )
    end.

%% Rewrites one `blk-ref` operand for a cloned HOF terminator: drops alias args and prepends `cap-vars` on entry edges.
xa_air_ipa_hof_rw_blk_ref(Op, Blocks, Blkidx, EntryName, CapVars, Aset) ->
    Bn = al_nth(1, Op),
    Bi = maps:get(Bn, Blkidx, nil),
    Tparams = xa_air_blk_params(al_at(Blocks, Bi)),
    Kept = xa_air_ipa_drop_alias_args(al_nth(2, Op), Tparams, Aset, nil),
    Nargs = case (Bn =:= EntryName) of
        true -> xa_append_fast(CapVars, Kept);
        false -> Kept
    end,
    ['blk-ref', Bn, Nargs].

%% Rewrites `blk-ref` / `sw-arm` operands in a cloned HOF terminator: drops alias args and prepends `cap-vars` on entry edges.
xa_air_ipa_hof_rw_term_ops(Ops, Blocks, Blkidx, EntryName, CapVars, Aset, Acc) ->
    case (Ops =:= nil orelse Ops =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Op = al_car(Ops),
            Tag = case (is_list(Op) andalso Op =/= []) of
                true -> al_car(Op);
                false -> nil
            end,
            case (Tag =:= 'blk-ref') of
                true -> xa_air_ipa_hof_rw_term_ops(
                    al_cdr(Ops),
                    Blocks,
                    Blkidx,
                    EntryName,
                    CapVars,
                    Aset,
                    al_cons(xa_air_ipa_hof_rw_blk_ref(Op, Blocks, Blkidx, EntryName, CapVars, Aset), Acc)
                );
                false -> case (Tag =:= 'sw-arm') of
                    true -> Tgt = al_nth(2, Op),
                    Nr = case ((is_list(Tgt) andalso Tgt =/= []) andalso (al_car(Tgt) =:= 'blk-ref')) of
                        true -> xa_air_ipa_hof_rw_blk_ref(Tgt, Blocks, Blkidx, EntryName, CapVars, Aset);
                        false -> Tgt
                    end,
                    xa_air_ipa_hof_rw_term_ops(
                        al_cdr(Ops),
                        Blocks,
                        Blkidx,
                        EntryName,
                        CapVars,
                        Aset,
                        al_cons(['sw-arm', al_nth(1, Op), Nr], Acc)
                    );
                    false -> xa_air_ipa_hof_rw_term_ops(al_cdr(Ops), Blocks, Blkidx, EntryName, CapVars, Aset, al_cons(Op, Acc))
                end
            end
    end.

%% Rewrites one block's instructions for a specialized HOF clone.
% -spec xa_air_ipa_hof_rw_insts(any(), integer(), integer(), integer(), any(), any(), any(), any(), integer(), any()) -> any().
xa_air_ipa_hof_rw_insts(Insts, I, N, B, Sites, LamTgt, NewName, CapVars, Idx, Acc) ->
    case (I >= N) of
        true -> xa_air_list_to_vec(lists:reverse(Acc));
        false ->
            Ins = al_at(Insts, I),
            S = maps:get(xa_air_sroa_key(B, I), Sites, nil),
            Args = xa_air_inst_args(Ins),
            Nins = case (S =:= clo) of
                true -> xa_air_mk_inst(
                    xa_air_inst_dsts(Ins),
                    "call",
                    al_cons(['imm-sym', LamTgt], xa_append_fast(CapVars, al_cdr(Args))),
                    xa_air_inst_facts(Ins),
                    xa_air_inst_src(Ins),
                    nil
                );
                false -> case (S =:= fc) of
                    true -> xa_air_mk_inst(
                        xa_air_inst_dsts(Ins),
                        "call",
                        al_cons(['imm-sym', LamTgt], xa_append_fast(CapVars, al_cdr(al_cdr(Args)))),
                        xa_air_inst_facts(Ins),
                        xa_air_inst_src(Ins),
                        nil
                    );
                    false -> case (S =:= self) of
                        true -> xa_air_mk_inst(
                            xa_air_inst_dsts(Ins),
                            "call",
                            al_cons(['imm-sym', NewName], xa_append_fast(CapVars, xa_air_sroa_drop_nth(al_cdr(Args), Idx, nil))),
                            xa_air_inst_facts(Ins),
                            xa_air_inst_src(Ins),
                            xa_air_ipa_drop_bmask(xa_air_inst_attrs(Ins), nil)
                        );
                        false -> Ins
                    end
                end
            end,
            xa_air_ipa_hof_rw_insts(
                Insts,
                al_wrap((I + 1)),
                N,
                B,
                Sites,
                LamTgt,
                NewName,
                CapVars,
                Idx,
                al_cons(Nins, Acc)
            )
    end.

%% Rewrites all blocks of `hof` into its specialized clone body.
% -spec xa_air_ipa_hof_rw_blks(any(), integer(), integer(), any(), any(), any(), any(), integer(), any(), any(), any(), any(), any(), any()) -> any().
xa_air_ipa_hof_rw_blks(Blocks, B, Nb, Blkidx, EntryName, Pre, CapVars, Idx, LamTgt, NewName, Aset, Sites, Tsites, Acc) ->
    case (B >= Nb) of
        true -> xa_air_list_to_vec(lists:reverse(Acc));
        false ->
            Blk = al_at(Blocks, B),
            Insts = xa_air_blk_insts(Blk),
            Ninsts = xa_air_ipa_hof_rw_insts(Insts, 0, al_len(Insts), B, Sites, LamTgt, NewName, CapVars, Idx, nil),
            Bparams0 = xa_air_ipa_drop_alias_params(xa_air_blk_params(Blk), Aset, nil),
            Nbparams = case (B =:= 0) of
                true -> xa_append_fast(Pre, Bparams0);
                false -> Bparams0
            end,
            T0 = xa_air_blk_term(Blk),
            Ts = maps:get(B, Tsites, nil),
            Nterm = case (Ts =:= 'tail-clo') of
                true -> xa_air_mk_term(
                    "tailcall",
                    al_cons(['imm-sym', LamTgt], xa_append_fast(CapVars, al_cdr(xa_air_term_args(T0)))),
                    xa_air_term_src(T0),
                    nil
                );
                false -> case (Ts =:= 'tail-self') of
                    true -> xa_air_mk_term(
                        "tailcall",
                        al_cons(['imm-sym', NewName], xa_append_fast(CapVars, xa_air_sroa_drop_nth(al_cdr(xa_air_term_args(T0)), Idx, nil))),
                        xa_air_term_src(T0),
                        nil
                    );
                    false -> case (T0 =:= nil orelse T0 =:= []) of
                        true -> T0;
                        false -> xa_air_mk_term(
                            xa_air_term_op(T0),
                            xa_air_ipa_hof_rw_term_ops(xa_air_term_args(T0), Blocks, Blkidx, EntryName, CapVars, Aset, nil),
                            xa_air_term_src(T0),
                            xa_air_term_attrs(T0)
                        )
                    end
                end
            end,
            xa_air_ipa_hof_rw_blks(
                Blocks,
                al_wrap((B + 1)),
                Nb,
                Blkidx,
                EntryName,
                Pre,
                CapVars,
                Idx,
                LamTgt,
                NewName,
                Aset,
                Sites,
                Tsites,
                al_cons(xa_air_mk_blk(
                    xa_air_blk_id(Blk),
                    xa_air_blk_name(Blk),
                    Nbparams,
                    Ninsts,
                    Nterm,
                    xa_air_blk_attrs(Blk)
                ), Acc)
            )
    end.

%% Clones `hof` specialized for parameter `idx` -> direct calls to `lam-tgt` with `ncaps` leading capture params.
% -spec xa_air_ipa_hof_clone(any(), integer(), any(), any(), integer(), any(), any()) -> any().
xa_air_ipa_hof_clone(Hof, Idx, NewName, LamTgt, Ncaps, An, CallerAttrs) ->
    Blocks = xa_air_fn_blocks(Hof),
    Nb = al_len(Blocks),
    Blkidx = xa_air_fn_blkidx(Hof),
    EntryName = xa_air_blk_name(al_at(Blocks, 0)),
    Pre = xa_air_sroa_cap_params(Ncaps, 0, xa_air_sroa_defnames(Blocks, 0, Nb, #{}), #{}, nil),
    CapVars = xa_air_sroa_param_vars(Pre, nil),
    Nblks = xa_air_ipa_hof_rw_blks(
        Blocks,
        0,
        Nb,
        Blkidx,
        EntryName,
        Pre,
        CapVars,
        Idx,
        LamTgt,
        NewName,
        al_nth(0, An),
        al_nth(1, An),
        al_nth(2, An),
        nil
    ),
    Nparams = xa_append_fast(Pre, xa_air_sroa_drop_nth(xa_air_fn_params(Hof), Idx, nil)),
    Nattrs = xa_air_ipa_clone_attrs(xa_air_fn_attrs(Hof), CallerAttrs, xa_air_ipa_origin_name(Hof)),
    xa_air_opt_rebuild_fn(
        xa_air_mk_fn(
            NewName,
            Nparams,
            xa_air_fn_rets(Hof),
            xa_air_fn_effects(Hof),
            xa_air_fn_caps(Hof),
            Nblks,
            #{},
            nil,
            #{},
            Nattrs
        ),
        Nblks
    ).

%% Finds the first argument index `idx` of `cargs` backed by a known local closure whose HOF parameter is specializable.
%% Returns `(idx lam-name lam-fn caps nc an)` or nil.
% -spec xa_air_ipa_pick_hof_arg(any(), integer(), any(), any(), any()) -> any().
xa_air_ipa_pick_hof_arg(Cargs, Idx, Caller, Hof, Fm) ->
    case (Cargs =:= nil orelse Cargs =:= []) of
        true -> nil;
        false ->
            Orig = xa_air_ipa_clo_origin(al_car(Cargs), Caller, Fm),
            case (Orig =:= nil orelse Orig =:= []) of
                true -> xa_air_ipa_pick_hof_arg(al_cdr(Cargs), al_wrap((Idx + 1)), Caller, Hof, Fm);
                false ->
                    Lfn = al_nth(1, Orig),
                    Hcaps = begin
                        C = xa_air_fn_caps(Hof),
                        case is_number(C) of
                            true -> C;
                            false -> 0
                        end
                    end,
                    Lcaps = begin
                        C_1 = xa_air_fn_caps(Lfn),
                        case is_number(C_1) of
                            true -> C_1;
                            false -> 0
                        end
                    end,
                    An = case al_truthy(xa_air_cap_allowed_p(Lcaps, Hcaps)) of
                        true -> xa_air_ipa_hof_analyze(Hof, Idx, xa_list_len(xa_air_fn_params(Lfn)));
                        false -> nil
                    end,
                    case (not (An =:= nil orelse An =:= [])) of
                        true -> [Idx, al_nth(0, Orig), Lfn, al_nth(2, Orig), al_nth(3, Orig), An];
                        false -> xa_air_ipa_pick_hof_arg(al_cdr(Cargs), al_wrap((Idx + 1)), Caller, Hof, Fm)
                    end
            end
    end.

%% Obtains or builds the unpacked lambda target for `(lam-name lfn nc)` in HOF pass state `st`.
%% State `st` is `(fm lam-cache hof-cache per-cnt tot-cnt next-id new-fns)`. Returns `(tgt-name . st2)` or nil.
% -spec xa_air_ipa_get_lam_tgt(any(), any(), integer(), any(), any()) -> any().
xa_air_ipa_get_lam_tgt(Lname, Lfn, Nc, CallerAttrs, St) ->
    case (Nc =:= 0) of
        true -> al_cons(Lname, St);
        false ->
            Lcache = al_nth(1, St),
            Lkey = (Lname ++ (":" ++ al_str(Nc))),
            Hit = maps:get(Lkey, Lcache, nil),
            case (not (Hit =:= nil orelse Hit =:= [])) of
                true -> al_cons(Hit, St);
                false ->
                    Fr = xa_air_ipa_fresh_name("lam", al_nth(5, St), al_nth(0, St)),
                    Enm = al_car(Fr),
                    Nid = al_cdr(Fr),
                    Ef0 = xa_air_sroa_env_fn(Lfn, Nc, Enm),
                    case (Ef0 =:= nil orelse Ef0 =:= []) of
                        true -> nil;
                        false ->
                            Ef = xa_air_mk_fn(
                                xa_air_fn_name(Ef0),
                                xa_air_fn_params(Ef0),
                                xa_air_fn_rets(Ef0),
                                xa_air_fn_effects(Ef0),
                                xa_air_fn_caps(Ef0),
                                xa_air_fn_blocks(Ef0),
                                xa_air_fn_valtbl(Ef0),
                                xa_air_fn_valord(Ef0),
                                xa_air_fn_blkidx(Ef0),
                                xa_air_ipa_clone_attrs(xa_air_fn_attrs(Ef0), CallerAttrs, xa_air_ipa_origin_name(Lfn))
                            ),
                            St2 = [
                                al_put(al_nth(0, St), Enm, Ef),
                                al_put(Lcache, Lkey, Enm),
                                al_nth(2, St),
                                al_nth(3, St),
                                al_nth(4, St),
                                Nid,
                                al_cons(Ef, al_nth(6, St))
                            ],
                            al_cons(Enm, St2)
                    end
            end
    end.

%% Obtains or builds the specialized HOF clone for `(hof idx lname lfn nc an)` within clone budgets (<=4/callee, <=24/mod).
%% Returns `(spec-name . st2)` or nil.
% -spec xa_air_ipa_get_hof_spec(any(), integer(), any(), any(), integer(), any(), any(), any()) -> any().
xa_air_ipa_get_hof_spec(Hof, Idx, Lname, Lfn, Nc, An, CallerAttrs, St) ->
    Hname = xa_air_fn_name(Hof),
    Hcache = al_nth(2, St),
    Hkey = (Hname ++ ("x01" ++ (al_str(Idx) ++ ("x01" ++ (Lname ++ ("x01" ++ al_str(Nc))))))),
    Hit = maps:get(Hkey, Hcache, nil),
    case (not (Hit =:= nil orelse Hit =:= [])) of
        true -> al_cons(Hit, St);
        false ->
            Pc = xa_air_ipa_get_cnt(al_nth(3, St), Hname),
            Tc = al_nth(4, St),
            case ((Pc >= 4) orelse (Tc >= 24)) of
                true -> nil;
                false ->
                    Lr = xa_air_ipa_get_lam_tgt(Lname, Lfn, Nc, CallerAttrs, St),
                    case (Lr =:= nil orelse Lr =:= []) of
                        true -> nil;
                        false ->
                            Ltgt = al_car(Lr),
                            St1 = al_cdr(Lr),
                            Fr = xa_air_ipa_fresh_name("hof", al_nth(5, St1), al_nth(0, St1)),
                            Snm = al_car(Fr),
                            Nid = al_cdr(Fr),
                            Sfn = xa_air_ipa_hof_clone(Hof, Idx, Snm, Ltgt, Nc, An, CallerAttrs),
                            St2 = [
                                al_put(al_nth(0, St1), Snm, Sfn),
                                al_nth(1, St1),
                                al_put(al_nth(2, St1), Hkey, Snm),
                                al_put(al_nth(3, St1), Hname, al_wrap((Pc + 1))),
                                al_wrap((Tc + 1)),
                                Nid,
                                al_cons(Sfn, al_nth(6, St1))
                            ],
                            al_cons(Snm, St2)
                    end
            end
    end.

%% Attempts to specialize one `call` instruction in `caller`; returns `(new-inst st2 changed)`.
xa_air_ipa_hof_rw_call(Ins, Caller, CallerCaps, St) ->
    Op = al_str(xa_air_inst_op(Ins)),
    Args = xa_air_inst_args(Ins),
    Vt = xa_air_fn_valtbl(Caller),
    case (not ((Op =:= "call") andalso
        (is_list(Args) andalso Args =/= []) andalso
        (xa_air_v_op_tag(al_car(Args)) =:= 'imm-sym') andalso
        al_truthy(xa_air_ipa_call_ok_p(Ins, Vt)))) of
        true -> [Ins, St, nil];
        false ->
            Hname = al_str(xa_air_v_op_arg1(al_car(Args))),
            Hof = case (Hname =:= xa_air_fn_name(Caller)) of
                true -> nil;
                false -> maps:get(Hname, al_nth(0, St), nil)
            end,
            case ((Hof =:= nil orelse Hof =:= []) orelse
                (not al_truthy(xa_air_ipa_callee_ok_p(Hof, 180))) orelse
                (not al_truthy(xa_air_cap_allowed_p(
                    begin
                        C = xa_air_fn_caps(Hof),
                        case is_number(C) of
                            true -> C;
                            false -> 0
                        end
                    end,
                    CallerCaps
                ))) orelse
                (not al_truthy(xa_air_opt_h_inline_args_match_p(al_cdr(Args), xa_air_fn_params(Hof), Vt))) orelse
                (not al_truthy(xa_air_opt_h_inline_dsts_match_p(xa_air_inst_dsts(Ins), xa_air_fn_rets(Hof))))) of
                true -> [Ins, St, nil];
                false ->
                    Pick = xa_air_ipa_pick_hof_arg(al_cdr(Args), 0, Caller, Hof, al_nth(0, St)),
                    case (Pick =:= nil orelse Pick =:= []) of
                        true -> [Ins, St, nil];
                        false ->
                            Sr = xa_air_ipa_get_hof_spec(
                                Hof,
                                al_nth(0, Pick),
                                al_nth(1, Pick),
                                al_nth(2, Pick),
                                al_nth(4, Pick),
                                al_nth(5, Pick),
                                xa_air_fn_attrs(Caller),
                                St
                            ),
                            case (Sr =:= nil orelse Sr =:= []) of
                                true -> [Ins, St, nil];
                                false ->
                                    Snm = al_car(Sr),
                                    Nargs = al_cons(['imm-sym', Snm], xa_append_fast(al_nth(3, Pick), xa_air_sroa_drop_nth(al_cdr(Args), al_nth(0, Pick), nil))),
                                    Nins = xa_air_mk_inst(
                                        xa_air_inst_dsts(Ins),
                                        "call",
                                        Nargs,
                                        xa_air_inst_facts(Ins),
                                        xa_air_inst_src(Ins),
                                        xa_air_ipa_drop_bmask(xa_air_inst_attrs(Ins), nil)
                                    ),
                                    [Nins, al_cdr(Sr), true]
                            end
                    end
            end
    end.

%% Attempts to specialize one `tailcall` terminator in `caller`; returns `(new-term st2 changed)`.
xa_air_ipa_hof_rw_tail(Term, Caller, CallerCaps, St) ->
    case ((Term =:= nil orelse Term =:= []) orelse
        (not (al_str(xa_air_term_op(Term)) =:= "tailcall")) orelse
        (not al_null(xa_air_term_attrs(Term)))) of
        true -> [Term, St, nil];
        false ->
            Args = xa_air_term_args(Term),
            Vt = xa_air_fn_valtbl(Caller),
            case (not ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-sym'))) of
                true -> [Term, St, nil];
                false ->
                    Hname = al_str(xa_air_v_op_arg1(al_car(Args))),
                    Hof = case (Hname =:= xa_air_fn_name(Caller)) of
                        true -> nil;
                        false -> maps:get(Hname, al_nth(0, St), nil)
                    end,
                    case ((Hof =:= nil orelse Hof =:= []) orelse
                        (not al_truthy(xa_air_ipa_callee_ok_p(Hof, 180))) orelse
                        (not al_truthy(xa_air_cap_allowed_p(
                            begin
                                C = xa_air_fn_caps(Hof),
                                case is_number(C) of
                                    true -> C;
                                    false -> 0
                                end
                            end,
                            CallerCaps
                        ))) orelse
                        (not al_truthy(xa_air_opt_h_inline_args_match_p(al_cdr(Args), xa_air_fn_params(Hof), Vt))) orelse
                        (not (xa_air_fn_rets(Hof) =:= xa_air_fn_rets(Caller)))) of
                        true -> [Term, St, nil];
                        false ->
                            Pick = xa_air_ipa_pick_hof_arg(al_cdr(Args), 0, Caller, Hof, al_nth(0, St)),
                            case (Pick =:= nil orelse Pick =:= []) of
                                true -> [Term, St, nil];
                                false ->
                                    Sr = xa_air_ipa_get_hof_spec(
                                        Hof,
                                        al_nth(0, Pick),
                                        al_nth(1, Pick),
                                        al_nth(2, Pick),
                                        al_nth(4, Pick),
                                        al_nth(5, Pick),
                                        xa_air_fn_attrs(Caller),
                                        St
                                    ),
                                    case (Sr =:= nil orelse Sr =:= []) of
                                        true -> [Term, St, nil];
                                        false ->
                                            Snm = al_car(Sr),
                                            Nargs = al_cons(['imm-sym', Snm], xa_append_fast(al_nth(3, Pick), xa_air_sroa_drop_nth(al_cdr(Args), al_nth(0, Pick), nil))),
                                            Nterm = xa_air_mk_term("tailcall", Nargs, xa_air_term_src(Term), nil),
                                            [Nterm, al_cdr(Sr), true]
                                    end
                            end
                    end
            end
    end.

%% Rewrites instructions of one caller block for HOF specialization.
% -spec xa_air_ipa_hof_caller_insts(any(), integer(), integer(), any(), any(), any(), any(), any()) -> any().
xa_air_ipa_hof_caller_insts(Insts, I, N, Caller, CallerCaps, St, Acc, Chg) ->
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
            R = xa_air_ipa_hof_rw_call(al_at(Insts, I), Caller, CallerCaps, St),
            xa_air_ipa_hof_caller_insts(
                Insts,
                al_wrap((I + 1)),
                N,
                Caller,
                CallerCaps,
                al_nth(1, R),
                al_cons(al_nth(0, R), Acc),
                case Chg of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> al_nth(2, R) end
            )
    end.

%% Rewrites all blocks of `caller` for HOF specialization.
% -spec xa_air_ipa_hof_caller_blks(any(), integer(), integer(), any(), any(), any(), any(), any()) -> any().
xa_air_ipa_hof_caller_blks(Blocks, B, Nb, Caller, CallerCaps, St, Acc, Chg) ->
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
            Insts = xa_air_blk_insts(Blk),
            Ir = xa_air_ipa_hof_caller_insts(Insts, 0, al_len(Insts), Caller, CallerCaps, St, nil, nil),
            Tr = xa_air_ipa_hof_rw_tail(xa_air_blk_term(Blk), Caller, CallerCaps, al_nth(1, Ir)),
            Bchg = case al_nth(2, Ir) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    al_nth(2, Tr)
            end,
            Nblk = case al_truthy(Bchg) of
                true ->
                    xa_air_mk_blk(
                        xa_air_blk_id(Blk),
                        xa_air_blk_name(Blk),
                        xa_air_blk_params(Blk),
                        al_nth(0, Ir),
                        al_nth(0, Tr),
                        xa_air_blk_attrs(Blk)
                    );
                false -> Blk
            end,
            xa_air_ipa_hof_caller_blks(
                Blocks,
                al_wrap((B + 1)),
                Nb,
                Caller,
                CallerCaps,
                al_nth(1, Tr),
                al_cons(Nblk, Acc),
                case Chg of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> Bchg end
            )
    end.

%% Drops unused `h.clo.new` instructions in one block after HOF specialization.
% -spec xa_air_ipa_drop_dead_clo_insts(any(), integer(), integer(), any(), any(), any()) -> any().
xa_air_ipa_drop_dead_clo_insts(Insts, I, N, Uses, Acc, Chg) ->
    case (I >= N) of
        true ->
            al_cons(case al_truthy(Chg) of
    true -> xa_air_list_to_vec(lists:reverse(Acc));
    false -> Insts
end, Chg);
        false ->
            Ins = al_at(Insts, I),
            D0 = xa_air_sroa_dst1(Ins),
            Dead = ((not (D0 =:= nil orelse D0 =:= [])) andalso
                (al_str(xa_air_inst_op(Ins)) =:= "h.clo.new") andalso
                (not maps:is_key(D0, Uses))),
            xa_air_ipa_drop_dead_clo_insts(
                Insts,
                al_wrap((I + 1)),
                N,
                Uses,
                case al_truthy(Dead) of
                    true -> Acc;
                    false -> al_cons(Ins, Acc)
                end,
                case Chg of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> Dead end
            )
    end.

%% Drops unused `h.clo.new` instructions across all blocks of a rewritten caller.
% -spec xa_air_ipa_drop_dead_clo_blks(any(), integer(), integer(), any(), any(), any()) -> any().
xa_air_ipa_drop_dead_clo_blks(Blocks, B, Nb, Uses, Acc, Chg) ->
    case (B >= Nb) of
        true ->
            case al_truthy(Chg) of
                true -> xa_air_list_to_vec(lists:reverse(Acc));
                false -> Blocks
            end;
        false ->
            Blk = al_at(Blocks, B),
            Insts = xa_air_blk_insts(Blk),
            R = xa_air_ipa_drop_dead_clo_insts(Insts, 0, al_len(Insts), Uses, nil, nil),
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
            xa_air_ipa_drop_dead_clo_blks(
                Blocks,
                al_wrap((B + 1)),
                Nb,
                Uses,
                al_cons(Nblk, Acc),
                case Chg of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> al_cdr(R) end
            )
    end.

%% True when `fn` is a synthetic one-shot top-level init function (`__air_top_init` or `__air_top_init_<N>`).
xa_air_ipa_top_init_p(Fn) ->
    Nm = xa_air_fn_name(Fn),
    N = al_len(Nm),
    case (Nm =:= "__air_top_init") of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (N > 15) of true -> string_eq_at(Nm, 0, "__air_top_init_"); false -> nil end
    end.

%% True when a block of `blocks` from `b` makes a closure (`h.clo.new`): every HOF specialization needs a known local
%% closure argument (xa-air-ipa-clo-origin), so a caller without one is skipped before any call site is screened.
% -spec xa_air_ipa_blks_clo_new_p(any(), integer(), integer()) -> any().
xa_air_ipa_blks_clo_new_p(Blocks, B, Nb) ->
    case (B >= Nb) of
        true -> nil;
        false -> case al_truthy(begin
            Insts = xa_air_blk_insts(al_at(Blocks, B)),
            xa_air_ipa_insts_clo_new_p(Insts, 0, al_len(Insts))
        end) of
            true -> true;
            false -> xa_air_ipa_blks_clo_new_p(Blocks, al_wrap((B + 1)), Nb)
        end
    end.

%% True when an instruction of `insts` from `i` is an `h.clo.new`.
% -spec xa_air_ipa_insts_clo_new_p(any(), integer(), integer()) -> any().
xa_air_ipa_insts_clo_new_p(Insts, I, N) ->
    case (I >= N) of
        true -> nil;
        false -> case (al_str(xa_air_inst_op(al_at(Insts, I))) =:= "h.clo.new") of
            true -> true;
            false -> xa_air_ipa_insts_clo_new_p(Insts, al_wrap((I + 1)), N)
        end
    end.

%% Specializes HOF call sites inside one `-O2` (`loop-opt`) caller function, skipping one-shot `__air_top_init`.
xa_air_ipa_hof_caller(Fn, St) ->
    case ((not al_truthy(xa_air_ipa_loop_opt_p(Fn))) orelse
        al_truthy(xa_air_ipa_top_init_p(Fn)) orelse
        (not al_truthy(xa_air_ipa_blks_clo_new_p(xa_air_fn_blocks(Fn), 0, al_len(xa_air_fn_blocks(Fn)))))) of
        true -> al_cons(Fn, St);
        false ->
            Blocks = xa_air_fn_blocks(Fn),
            Nb = al_len(Blocks),
            Ccaps = begin
                C = xa_air_fn_caps(Fn),
                case is_number(C) of
                    true -> C;
                    false -> 0
                end
            end,
            R = xa_air_ipa_hof_caller_blks(Blocks, 0, Nb, Fn, Ccaps, St, nil, nil),
            case (not al_truthy(al_nth(2, R))) of
                true -> al_cons(Fn, al_nth(1, R));
                false ->
                    B1 = al_nth(0, R),
                    Uses = xa_air_opt_count_uses_blks(B1, 0, Nb, #{}),
                    B2 = xa_air_ipa_drop_dead_clo_blks(B1, 0, Nb, Uses, nil, nil),
                    al_cons(xa_air_opt_rebuild_fn(Fn, B2), al_nth(1, R))
            end
    end.

%% Iterates Pass A across all module functions, returning `(funcs . final-st)`.
xa_air_ipa_spec_hof_loop(Fs, Orig, St, Acc, Chg) ->
    case (Fs =:= nil orelse Fs =:= []) of
        true ->
            case (not al_truthy(Chg)) of
                true -> al_cons(Orig, St);
                false -> al_cons(xa_append_fast(lists:reverse(Acc), lists:reverse(al_nth(6, St))), St)
            end;
        false ->
            Fn = al_car(Fs),
            R = xa_air_ipa_hof_caller(Fn, St),
            Nfn = al_car(R),
            xa_air_ipa_spec_hof_loop(
                al_cdr(Fs),
                Orig,
                al_cdr(R),
                al_cons(Nfn, Acc),
                case Chg of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> (not (Nfn =:= Fn)) end
            )
    end.

%% Pass A entry point: specializes HOF call sites in `-O2` (`loop-opt`) callers (up to 2 rounds, <= 24 HOF clones total).
xa_air_ipa_spec_hof(Funcs, DataKinds) ->
    Fm = xa_air_sroa_fn_map(Funcs, #{}),
    St = [Fm, #{}, #{}, #{}, 0, 0, nil],
    P1 = xa_air_ipa_spec_hof_loop(Funcs, Funcs, St, nil, nil),
    R1 = al_car(P1),
    St1 = al_cdr(P1),
    case (R1 =:= Funcs) of
        true -> Funcs;
        false ->
            Fm2 = xa_air_sroa_fn_map(R1, #{}),
            St2 = [Fm2, al_nth(1, St1), al_nth(2, St1), al_nth(3, St1), al_nth(4, St1), al_nth(5, St1), nil],
            al_car(xa_air_ipa_spec_hof_loop(R1, R1, St2, nil, nil))
    end.

%% Finds the instruction index defining SSA variable `nm` in `insts`, or -1.
% -spec xa_air_ipa_find_def_idx(any(), integer(), integer(), any()) -> any().
xa_air_ipa_find_def_idx(Insts, I, N, Nm) ->
    case (I >= N) of
        true -> -1;
        false -> case (xa_air_sroa_dst1(al_at(Insts, I)) =:= Nm) of
            true -> I;
            false -> xa_air_ipa_find_def_idx(Insts, al_wrap((I + 1)), N, Nm)
        end
    end.

%% Resolves `opnd` to a constant symbol name if defined in `fn` by `(h.const (sym S))`, else nil.
xa_air_ipa_const_sym_of(Opnd, Fn) ->
    case (not (xa_air_v_op_tag(Opnd) =:= var)) of
        true -> nil;
        false ->
            Ve = maps:get(xa_air_v_op_arg1(Opnd), xa_air_fn_valtbl(Fn), nil),
            case ((Ve =:= nil orelse Ve =:= []) orelse (not (al_nth(5, Ve) =:= "h.const"))) of
                true -> nil;
                false ->
                    Ins = al_at(xa_air_blk_insts(al_at(xa_air_fn_blocks(Fn), al_nth(3, Ve))), al_nth(4, Ve)),
                    Args = xa_air_inst_args(Ins),
                    case ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-sym')) of
                        true -> al_str(xa_air_v_op_arg1(al_car(Args)));
                        false -> nil
                    end
            end
    end.

%% Scans instructions between `alloc-idx+1` and `tag-idx-1` for stores into raw-i64-struct `pnm`.
%% Returns `(sym-name slots-map del-map store-cnt)` or nil on mismatch.
% -spec xa_air_ipa_scan_raw_stores(any(), integer(), integer(), any(), integer(), any(), any(), any(), any(), integer()) -> any().
xa_air_ipa_scan_raw_stores(Insts, I, End, Pnm, Nf, Fn, SymNm, Slots, Dels, Scnt) ->
    case (I >= End) of
        true ->
            case ((not (SymNm =:= nil orelse SymNm =:= [])) andalso
                (al_len(Slots) =:= Nf) andalso
                (Scnt =:= al_wrap((Nf + 1)))) of
                true -> [SymNm, Slots, Dels, Scnt];
                false -> nil
            end;
        false ->
            Ins = al_at(Insts, I),
            Op = al_str(xa_air_inst_op(Ins)),
            Args = xa_air_inst_args(Ins),
            PUsed = xa_air_ipa_ops_ref_p(Args, al_put(#{}, Pnm, true)),
            case (not al_truthy(PUsed)) of
                true -> xa_air_ipa_scan_raw_stores(Insts, al_wrap((I + 1)), End, Pnm, Nf, Fn, SymNm, Slots, Dels, Scnt);
                false -> case (not ((Op =:= "l.store") andalso
                    (xa_list_len(Args) =:= 4) andalso
                    (xa_air_v_op_tag(al_nth(1, Args)) =:= var) andalso
                    (xa_air_v_op_arg1(al_nth(1, Args)) =:= Pnm))) of
                    true -> nil;
                    false -> Sty = xa_air_sroa_imm_type(al_nth(0, Args)),
                    Off = xa_air_sroa_imm_int(al_nth(2, Args)),
                    ValOp = al_nth(3, Args),
                    case ((Sty =:= "val") andalso
                        (not (Off =:= nil orelse Off =:= [])) andalso
                        (Off =:= 8) andalso
                        (SymNm =:= nil orelse SymNm =:= [])) of
                        true -> Sn = xa_air_ipa_const_sym_of(ValOp, Fn),
                        case (Sn =:= nil orelse Sn =:= []) of
                            true -> nil;
                            false ->
                                xa_air_ipa_scan_raw_stores(
                                    Insts,
                                    al_wrap((I + 1)),
                                    End,
                                    Pnm,
                                    Nf,
                                    Fn,
                                    Sn,
                                    Slots,
                                    al_put(Dels, I, true),
                                    al_wrap((Scnt + 1))
                                )
                        end;
                        false -> case ((Sty =:= "i64") andalso
                            (not (Off =:= nil orelse Off =:= [])) andalso
                            (Off >= 16) andalso
                            (al_mod(al_wrap((Off - 16)), 8) =:= 0)) of
                            true -> Slot = al_wrap(al_div(al_wrap((Off - 16)), 8)),
                            case ((Slot < 0) orelse (Slot >= Nf) orelse maps:is_key(Slot, Slots)) of
                                true -> nil;
                                false ->
                                    xa_air_ipa_scan_raw_stores(
                                        Insts,
                                        al_wrap((I + 1)),
                                        End,
                                        Pnm,
                                        Nf,
                                        Fn,
                                        SymNm,
                                        al_put(Slots, Slot, ValOp),
                                        al_put(Dels, I, true),
                                        al_wrap((Scnt + 1))
                                    )
                            end;
                            false -> nil
                        end
                    end
                end
            end
    end.

%% Collects ordered slot operands `0..nf-1` from `slots-map`.
% -spec xa_air_ipa_slots_list(any(), integer(), integer(), any()) -> any().
xa_air_ipa_slots_list(Slots, K, Nf, Acc) ->
    case (K >= Nf) of
        true -> lists:reverse(Acc);
        false -> xa_air_ipa_slots_list(Slots, al_wrap((K + 1)), Nf, al_cons(maps:get(K, Slots, nil), Acc))
    end.

%% Recognizes a fresh `raw-i64-struct` allocation ending at `tag-idx` in `insts`, returning `(shape ftys fops dels)` or nil.
% -spec xa_air_ipa_match_raw_ret(any(), integer(), any(), any(), any()) -> any().
xa_air_ipa_match_raw_ret(Insts, TagIdx, TagIns, Fn, UseCnt) ->
    Targs = xa_air_inst_args(TagIns),
    case (not ((xa_list_len(Targs) =:= 2) andalso
        (xa_air_v_op_tag(al_car(Targs)) =:= var) andalso
        (xa_air_sroa_imm_int(al_nth(1, Targs)) =:= 5))) of
        true -> nil;
        false ->
            Pnm = xa_air_v_op_arg1(al_car(Targs)),
            Aidx = xa_air_ipa_find_def_idx(Insts, 0, TagIdx, Pnm),
            case (Aidx < 0) of
                true -> nil;
                false ->
                    Ains = al_at(Insts, Aidx),
                    Aop = al_str(xa_air_inst_op(Ains)),
                    Aargs = xa_air_inst_args(Ains),
                    Sz = case ((Aop =:= "l.alloc") andalso (xa_list_len(Aargs) =:= 2)) of
                        true -> xa_air_sroa_imm_int(al_nth(0, Aargs));
                        false -> nil
                    end,
                    Hdr = case (not (Sz =:= nil orelse Sz =:= [])) of
                        true -> xa_air_sroa_imm_int(al_nth(1, Aargs));
                        false -> nil
                    end,
                    Nf = case ((not (Sz =:= nil orelse Sz =:= [])) andalso
                        (Sz >= 24) andalso
                        (al_mod(al_wrap((Sz - 16)), 8) =:= 0)) of
                        true -> al_wrap(al_div(al_wrap((Sz - 16)), 8));
                        false -> -1
                    end,
                    case ((Nf < 1) orelse
                        (Nf > 4) orelse
                        (Hdr =:= nil orelse Hdr =:= []) orelse
                        (not ((Hdr band 255) =:= 152)) orelse
                        (not (xa_air_ipa_get_cnt(UseCnt, Pnm) =:= al_wrap((Nf + 2))))) of
                        true -> nil;
                        false ->
                            Sr = xa_air_ipa_scan_raw_stores(
                                Insts,
                                al_wrap((Aidx + 1)),
                                TagIdx,
                                Pnm,
                                Nf,
                                Fn,
                                nil,
                                #{},
                                al_put(al_put(#{}, Aidx, true), TagIdx, true),
                                0
                            ),
                            case (Sr =:= nil orelse Sr =:= []) of
                                true -> nil;
                                false ->
                                    [
                                        ['raw-i64', Sz, Hdr, al_nth(0, Sr), Nf],
                                        xa_air_ipa_repeat(Nf, "i64", nil),
                                        xa_air_ipa_slots_list(al_nth(1, Sr), 0, Nf, nil),
                                        al_nth(2, Sr)
                                    ]
                            end
                    end
            end
    end.

%% Recognizes a single `ret` block's fresh aggregate return `(shape ftys fops dels)` or nil.
xa_air_ipa_match_ret_blk(Blk, Fn, UseCnt) ->
    Term = xa_air_blk_term(Blk),
    Targs = xa_air_term_args(Term),
    case (not ((is_list(Targs) andalso Targs =/= []) andalso
        al_null(al_cdr(Targs)) andalso
        (xa_air_v_op_tag(al_car(Targs)) =:= var))) of
        true -> nil;
        false ->
            Rv = xa_air_v_op_arg1(al_car(Targs)),
            Insts = xa_air_blk_insts(Blk),
            Ni = al_len(Insts),
            Didx = case (xa_air_ipa_get_cnt(UseCnt, Rv) =:= 1) of
                true -> xa_air_ipa_find_def_idx(Insts, 0, Ni, Rv);
                false -> -1
            end,
            case (Didx < 0) of
                true -> nil;
                false ->
                    Ins = al_at(Insts, Didx),
                    Op = al_str(xa_air_inst_op(Ins)),
                    Args = xa_air_inst_args(Ins),
                    Na = xa_list_len(Args),
                    case ((Op =:= "h.cons") andalso (Na =:= 2)) of
                        true -> [[cons], ["val", "val"], Args, al_put(#{}, Didx, true)];
                        false -> case ((Op =:= "h.vec.new") andalso (Na >= 1) andalso (Na =< 5)) of
                            true -> Sym0 = case (Na >= 2) of
                                true -> xa_air_ipa_const_sym_of(al_car(Args), Fn);
                                false -> nil
                            end,
                            case (not (Sym0 =:= nil orelse Sym0 =:= [])) of
                                true -> [
                                    [vec, Na, Sym0],
                                    xa_air_ipa_repeat(al_wrap((Na - 1)), "val", nil),
                                    al_cdr(Args),
                                    al_put(#{}, Didx, true)
                                ];
                                false -> case (Na =< 4) of
                                    true -> [[vec, Na, nil], xa_air_ipa_repeat(Na, "val", nil), Args, al_put(#{}, Didx, true)];
                                    false -> nil
                                end
                            end;
                            false -> case (Op =:= "l.tag") of
                                true -> xa_air_ipa_match_raw_ret(Insts, Didx, Ins, Fn, UseCnt);
                                false -> nil
                            end
                        end
                    end
            end
    end.

%% Walks all blocks of `fn` verifying every `ret` returns the same fresh aggregate shape; returns `(shape ftys rmap)` or nil.
% -spec xa_air_ipa_ret_scan_blks(any(), integer(), integer(), any(), any(), any(), any(), any()) -> any().
xa_air_ipa_ret_scan_blks(Blocks, B, Nb, Fn, UseCnt, Shape, Ftys, Rmap) ->
    case (B >= Nb) of
        true ->
            case ((Shape =:= nil orelse Shape =:= []) orelse (al_len(Rmap) =:= 0)) of
                true -> nil;
                false -> [Shape, Ftys, Rmap]
            end;
        false ->
            Blk = al_at(Blocks, B),
            Term = xa_air_blk_term(Blk),
            Op = case (Term =:= nil orelse Term =:= []) of
                true -> "";
                false -> al_str(xa_air_term_op(Term))
            end,
            case ((Op =:= "jump") orelse (Op =:= "br") orelse (Op =:= "switch") orelse (Op =:= "trap")) of
                true -> xa_air_ipa_ret_scan_blks(Blocks, al_wrap((B + 1)), Nb, Fn, UseCnt, Shape, Ftys, Rmap);
                false -> case (Op =:= "ret") of
                    true -> M = xa_air_ipa_match_ret_blk(Blk, Fn, UseCnt),
                    case ((M =:= nil orelse M =:= []) orelse
                        ((not (Shape =:= nil orelse Shape =:= [])) andalso (not (Shape =:= al_nth(0, M))))) of
                        true -> nil;
                        false ->
                            xa_air_ipa_ret_scan_blks(
                                Blocks,
                                al_wrap((B + 1)),
                                Nb,
                                Fn,
                                UseCnt,
                                al_nth(0, M),
                                al_nth(1, M),
                                al_put(Rmap, B, al_cons(al_nth(2, M), al_nth(3, M)))
                            )
                    end;
                    false -> nil
                end
            end
    end.

%% True when every terminator of `blocks` from `b` is a `jump` / `br` / `switch` / `trap`, or a `ret` of one variable
%% its own block defines by `h.cons`, `h.vec.new` or `l.tag`: the use-count-free shape test xa-air-ipa-ret-scan-blks
%% needs to pass, so the whole-function use count is only taken for a function that can still match.
% -spec xa_air_ipa_ret_shape_p(any(), integer(), integer()) -> any().
xa_air_ipa_ret_shape_p(Blocks, B, Nb) ->
    case (B >= Nb) of
        true -> true;
        false ->
            Blk = al_at(Blocks, B),
            Term = xa_air_blk_term(Blk),
            Op = case (Term =:= nil orelse Term =:= []) of
                true -> "";
                false -> al_str(xa_air_term_op(Term))
            end,
            case ((Op =:= "jump") orelse (Op =:= "br") orelse (Op =:= "switch") orelse (Op =:= "trap")) of
                true -> xa_air_ipa_ret_shape_p(Blocks, al_wrap((B + 1)), Nb);
                false -> case (not (Op =:= "ret")) of
                    true -> nil;
                    false -> Targs = xa_air_term_args(Term),
                    Insts = xa_air_blk_insts(Blk),
                    Di = case ((is_list(Targs) andalso Targs =/= []) andalso
                        al_null(al_cdr(Targs)) andalso
                        (xa_air_v_op_tag(al_car(Targs)) =:= var)) of
                        true -> xa_air_ipa_find_def_idx(Insts, 0, al_len(Insts), xa_air_v_op_arg1(al_car(Targs)));
                        false -> -1
                    end,
                    Dop = case (Di < 0) of
                        true -> "";
                        false -> al_str(xa_air_inst_op(al_at(Insts, Di)))
                    end,
                    case ((Dop =:= "h.cons") orelse (Dop =:= "h.vec.new") orelse (Dop =:= "l.tag")) of
                        true -> xa_air_ipa_ret_shape_p(Blocks, al_wrap((B + 1)), Nb);
                        false -> nil
                    end
                end
            end
    end.

%% Analyzes `fn` as a single-shape fresh-aggregate returner; returns `(shape ftys rmap)` or nil.
xa_air_ipa_ret_analyze(Fn) ->
    case ((not (xa_air_fn_rets(Fn) =:= ["val"])) orelse
        (not al_truthy(xa_air_ipa_ret_shape_p(xa_air_fn_blocks(Fn), 0, al_len(xa_air_fn_blocks(Fn))))) orelse
        (not al_truthy(xa_air_ipa_callee_ok_p(Fn, 600)))) of
        true -> nil;
        false ->
            Blocks = xa_air_fn_blocks(Fn),
            Nb = al_len(Blocks),
            UseCnt = xa_air_opt_count_uses_blks(Blocks, 0, Nb, #{}),
            xa_air_ipa_ret_scan_blks(Blocks, 0, Nb, Fn, UseCnt, nil, nil, #{})
    end.

%% Drops instruction indices in `dels` from `insts`.
% -spec xa_air_ipa_drop_inst_idxs(any(), integer(), integer(), any(), any()) -> any().
xa_air_ipa_drop_inst_idxs(Insts, I, N, Dels, Acc) ->
    case (I >= N) of
        true -> xa_air_list_to_vec(lists:reverse(Acc));
        false ->
            xa_air_ipa_drop_inst_idxs(
                Insts,
                al_wrap((I + 1)),
                N,
                Dels,
                case maps:is_key(I, Dels) of
                    true -> Acc;
                    false -> al_cons(al_at(Insts, I), Acc)
                end
            )
    end.

%% Rewrites blocks of `fn` into its unboxed multi-return clone body.
% -spec xa_air_ipa_ret_clone_blks(any(), integer(), integer(), any(), any()) -> any().
xa_air_ipa_ret_clone_blks(Blocks, B, Nb, Rmap, Acc) ->
    case (B >= Nb) of
        true -> xa_air_list_to_vec(lists:reverse(Acc));
        false ->
            Blk = al_at(Blocks, B),
            Ri = maps:get(B, Rmap, nil),
            case (Ri =:= nil orelse Ri =:= []) of
                true -> xa_air_ipa_ret_clone_blks(Blocks, al_wrap((B + 1)), Nb, Rmap, al_cons(Blk, Acc));
                false ->
                    Insts = xa_air_blk_insts(Blk),
                    Ninsts = xa_air_ipa_drop_inst_idxs(Insts, 0, al_len(Insts), al_cdr(Ri), nil),
                    T0 = xa_air_blk_term(Blk),
                    Nterm = xa_air_mk_term("ret", al_car(Ri), xa_air_term_src(T0), nil),
                    xa_air_ipa_ret_clone_blks(
                        Blocks,
                        al_wrap((B + 1)),
                        Nb,
                        Rmap,
                        al_cons(xa_air_mk_blk(
                            xa_air_blk_id(Blk),
                            xa_air_blk_name(Blk),
                            xa_air_blk_params(Blk),
                            Ninsts,
                            Nterm,
                            xa_air_blk_attrs(Blk)
                        ), Acc)
                    )
            end
    end.

%% Clones `fn` into an unboxed multi-return function `new-name` returning `ftys`.
xa_air_ipa_ret_clone(Fn, NewName, Ftys, Rmap, CallerAttrs) ->
    Blocks = xa_air_fn_blocks(Fn),
    Nblks = xa_air_ipa_ret_clone_blks(Blocks, 0, al_len(Blocks), Rmap, nil),
    Nattrs = xa_air_ipa_clone_attrs(xa_air_fn_attrs(Fn), CallerAttrs, xa_air_ipa_origin_name(Fn)),
    xa_air_opt_rebuild_fn(
        xa_air_mk_fn(
            NewName,
            xa_air_fn_params(Fn),
            Ftys,
            xa_air_fn_effects(Fn),
            xa_air_fn_caps(Fn),
            Nblks,
            #{},
            nil,
            #{},
            Nattrs
        ),
        Nblks
    ).

%% True when `nm` immediately escapes in `insts` (passed to any call or compared by `h.eq`).
% -spec xa_air_ipa_var_escapes_insts_p(any(), integer(), integer(), any()) -> any().
xa_air_ipa_var_escapes_insts_p(Insts, I, N, Vset) ->
    case (I >= N) of
        true -> nil;
        false ->
            Ins = al_at(Insts, I),
            Op = al_str(xa_air_inst_op(Ins)),
            case (((Op =:= "call") orelse
                    (Op =:= "call.u") orelse
                    (Op =:= "call.rt") orelse
                    (Op =:= "call.clo") orelse
                    (Op =:= "h.mv.call") orelse
                    (Op =:= "h.eq")) andalso
                al_truthy(xa_air_ipa_ops_ref_p(xa_air_inst_args(Ins), Vset))) of
                true -> true;
                false -> xa_air_ipa_var_escapes_insts_p(Insts, al_wrap((I + 1)), N, Vset)
            end
    end.

%% True when `nm` immediately escapes in non-cold `blocks` (direct `ret`, `tailcall*`, call arg, or `h.eq`).
% -spec xa_air_ipa_var_escapes_p(any(), integer(), integer(), any()) -> any().
xa_air_ipa_var_escapes_p(Blocks, B, Nb, Vset) ->
    case (B >= Nb) of
        true -> nil;
        false ->
            Blk = al_at(Blocks, B),
            ColdP = xa_air_v_has_attr_p(xa_air_blk_attrs(Blk), "cold"),
            Insts = xa_air_blk_insts(Blk),
            Term = xa_air_blk_term(Blk),
            Top = case (Term =:= nil orelse Term =:= []) of
                true -> "";
                false -> al_str(xa_air_term_op(Term))
            end,
            case ((not al_truthy(ColdP)) andalso
                (al_truthy(xa_air_ipa_var_escapes_insts_p(Insts, 0, al_len(Insts), Vset)) orelse
                    (((Top =:= "ret") orelse
                            (Top =:= "tailcall") orelse
                            (Top =:= "tailcall.u") orelse
                            (Top =:= "tailcall.clo")) andalso
                        al_truthy(xa_air_ipa_ops_ref_p(xa_air_term_args(Term), Vset))))) of
                true -> true;
                false -> xa_air_ipa_var_escapes_p(Blocks, al_wrap((B + 1)), Nb, Vset)
            end
    end.

%% Allocates fresh SSA destination specs `(name ty)` for each field type in `ftys`.
% -spec xa_air_ipa_fresh_dsts(any(), any(), integer(), any(), any()) -> any().
xa_air_ipa_fresh_dsts(Ftys, Used, Cnt, Dsts, Vars) ->
    case (Ftys =:= nil orelse Ftys =:= []) of
        true -> [lists:reverse(Dsts), lists:reverse(Vars), Used, Cnt];
        false ->
            Fr = xa_air_opt_fresh_var("ipa_f", Cnt, Used),
            Nm = al_car(Fr),
            Ncnt = al_cdr(Fr),
            xa_air_ipa_fresh_dsts(
                al_cdr(Ftys),
                al_put(Used, Nm, true),
                Ncnt,
                al_cons([Nm, al_car(Ftys)], Dsts),
                al_cons([var, Nm], Vars)
            )
    end.

%% Emits raw-i64-struct field stores `off = 16 + 8*k` onto reversed `acc`.
% -spec xa_air_ipa_emit_raw_stores(any(), any(), integer(), any(), any()) -> any().
xa_air_ipa_emit_raw_stores(Fvars, Pvar, K, Src, Acc) ->
    case (Fvars =:= nil orelse Fvars =:= []) of
        true -> Acc;
        false ->
            xa_air_ipa_emit_raw_stores(
                al_cdr(Fvars),
                Pvar,
                al_wrap((K + 1)),
                Src,
                al_cons(xa_air_mk_inst(
                    nil,
                    "l.store",
                    [['imm-type', "i64"], Pvar, ['imm-i', al_wrap((16 + al_wrap((K * 8))))], al_car(Fvars)],
                    nil,
                    Src,
                    nil
                ), Acc)
            )
    end.

%% Emits local reconstruction of `r-dst` from unboxed field vars `fvars` according to `shape`, onto reversed `acc`.
% -spec xa_air_ipa_emit_recon(any(), any(), any(), any(), any(), integer(), any()) -> any().
xa_air_ipa_emit_recon(Shape, RDst, Fvars, Src, Used, Cnt, Acc) ->
    Kind = al_car(Shape),
    case (Kind =:= cons) of
        true -> [al_cons(xa_air_mk_inst([RDst], "h.cons", Fvars, nil, Src, nil), Acc), Used, Cnt];
        false -> case (Kind =:= vec) of
            true -> Sym0 = al_nth(2, Shape),
            case (Sym0 =:= nil orelse Sym0 =:= []) of
                true -> [al_cons(xa_air_mk_inst([RDst], "h.vec.new", Fvars, nil, Src, nil), Acc), Used, Cnt];
                false ->
                    Fr = xa_air_opt_fresh_var("ipa_s", Cnt, Used),
                    Snm = al_car(Fr),
                    Ncnt = al_cdr(Fr),
                    U1 = al_put(Used, Snm, true),
                    Cins = xa_air_mk_inst([[Snm, "val"]], "h.const", [['imm-sym', Sym0]], nil, Src, nil),
                    Vins = xa_air_mk_inst([RDst], "h.vec.new", al_cons([var, Snm], Fvars), nil, Src, nil),
                    [[Vins | al_cons(Cins, Acc)], U1, Ncnt]
            end;
            false -> case (Kind =:= 'raw-i64') of
                true -> Sz = al_nth(1, Shape),
                Hdr = al_nth(2, Shape),
                Sym0_1 = al_nth(3, Shape),
                F1 = xa_air_opt_fresh_var("ipa_s", Cnt, Used),
                Snm_1 = al_car(F1),
                U1_1 = al_put(Used, Snm_1, true),
                F2 = xa_air_opt_fresh_var("ipa_p", al_cdr(F1), U1_1),
                Pnm = al_car(F2),
                U2 = al_put(U1_1, Pnm, true),
                Pvar = [var, Pnm],
                Cins_1 = xa_air_mk_inst([[Snm_1, "val"]], "h.const", [['imm-sym', Sym0_1]], nil, Src, nil),
                Ains = xa_air_mk_inst([[Pnm, "ptr"]], "l.alloc", [['imm-i', Sz], ['imm-i', Hdr]], nil, Src, nil),
                S0 = xa_air_mk_inst(
                    nil,
                    "l.store",
                    [['imm-type', "val"], Pvar, ['imm-i', 8], [var, Snm_1]],
                    nil,
                    Src,
                    nil
                ),
                Acc1 = xa_air_ipa_emit_raw_stores(Fvars, Pvar, 0, Src, [S0 | [Ains | al_cons(Cins_1, Acc)]]),
                Tins = xa_air_mk_inst([RDst], "l.tag", [Pvar, ['imm-i', 5]], nil, Src, nil),
                [al_cons(Tins, Acc1), U2, al_cdr(F2)];
                false -> [Acc, Used, Cnt]
            end
        end
    end.

%% Obtains or builds the unboxed multi-return clone of `helper` in state `st = (fm ret-info rcache tot next-id new-fns)`.
xa_air_ipa_get_ret_spec(Hname, Hfn, Info, CallerAttrs, St) ->
    Rcache = al_nth(2, St),
    Hit = maps:get(Hname, Rcache, nil),
    case (not (Hit =:= nil orelse Hit =:= [])) of
        true -> al_cons(Hit, St);
        false -> case (al_nth(3, St) >= 24) of
            true -> nil;
            false -> Fr = xa_air_ipa_fresh_name("ret", al_nth(4, St), al_nth(0, St)),
            Snm = al_car(Fr),
            Nid = al_cdr(Fr),
            Sfn = xa_air_ipa_ret_clone(Hfn, Snm, al_nth(1, Info), al_nth(2, Info), CallerAttrs),
            St2 = [
                al_put(al_nth(0, St), Snm, Sfn),
                al_nth(1, St),
                al_put(Rcache, Hname, Snm),
                al_wrap((al_nth(3, St) + 1)),
                Nid,
                al_cons(Sfn, al_nth(5, St))
            ],
            al_cons(Snm, St2)
        end
    end.

%% Rewrites eligible fresh-aggregate return calls in one caller block.
% -spec xa_air_ipa_ret_caller_insts(any(), integer(), integer(), any(), any(), any(), any(), any(), any(), integer(), any(), any()) -> any().
xa_air_ipa_ret_caller_insts(Insts, I, N, Caller, CallerCaps, Cblocks, Cnb, St, Used, Cnt, Acc, Chg) ->
    case (I >= N) of
        true ->
            [
                case al_truthy(Chg) of
                    true -> xa_air_list_to_vec(lists:reverse(Acc));
                    false -> Insts
                end,
                St,
                Used,
                Cnt,
                Chg
            ];
        false ->
            Ins = al_at(Insts, I),
            Op = al_str(xa_air_inst_op(Ins)),
            Args = xa_air_inst_args(Ins),
            Dsts = xa_air_inst_dsts(Ins),
            Vt = xa_air_fn_valtbl(Caller),
            Hname = case ((Op =:= "call") andalso
                (is_list(Args) andalso Args =/= []) andalso
                (xa_air_v_op_tag(al_car(Args)) =:= 'imm-sym') andalso
                (is_list(Dsts) andalso Dsts =/= []) andalso
                al_null(al_cdr(Dsts)) andalso
                (al_str(xa_air_v_dst_type(al_car(Dsts))) =:= "val") andalso
                al_truthy(xa_air_ipa_call_ok_p(Ins, Vt))) of
                true -> al_str(xa_air_v_op_arg1(al_car(Args)));
                false -> nil
            end,
            Info = case ((Hname =:= nil orelse Hname =:= []) orelse (Hname =:= xa_air_fn_name(Caller))) of
                true -> nil;
                false -> maps:get(Hname, al_nth(1, St), nil)
            end,
            Hfn = case (Info =:= nil orelse Info =:= []) of
                true -> nil;
                false -> maps:get(Hname, al_nth(0, St), nil)
            end,
            case ((Hfn =:= nil orelse Hfn =:= []) orelse
                (not al_truthy(xa_air_cap_allowed_p(
                    begin
                        C = xa_air_fn_caps(Hfn),
                        case is_number(C) of
                            true -> C;
                            false -> 0
                        end
                    end,
                    CallerCaps
                ))) orelse
                (not al_truthy(xa_air_opt_h_inline_args_match_p(al_cdr(Args), xa_air_fn_params(Hfn), Vt))) orelse
                al_truthy(xa_air_ipa_var_escapes_p(Cblocks, 0, Cnb, al_put(#{}, xa_air_v_dst_name(al_car(Dsts)), true)))) of
                true ->
                    xa_air_ipa_ret_caller_insts(
                        Insts,
                        al_wrap((I + 1)),
                        N,
                        Caller,
                        CallerCaps,
                        Cblocks,
                        Cnb,
                        St,
                        Used,
                        Cnt,
                        al_cons(Ins, Acc),
                        Chg
                    );
                false ->
                    Sr = xa_air_ipa_get_ret_spec(Hname, Hfn, Info, xa_air_fn_attrs(Caller), St),
                    case (Sr =:= nil orelse Sr =:= []) of
                        true ->
                            xa_air_ipa_ret_caller_insts(
                                Insts,
                                al_wrap((I + 1)),
                                N,
                                Caller,
                                CallerCaps,
                                Cblocks,
                                Cnb,
                                St,
                                Used,
                                Cnt,
                                al_cons(Ins, Acc),
                                Chg
                            );
                        false ->
                            Snm = al_car(Sr),
                            St2 = al_cdr(Sr),
                            Ftys = al_nth(1, Info),
                            Fd = xa_air_ipa_fresh_dsts(Ftys, Used, Cnt, nil, nil),
                            Cattrs = case (xa_list_len(Ftys) >= 2) of
                                true -> [["mv-exact", true]];
                                false -> nil
                            end,
                            Cins = xa_air_mk_inst(
                                al_nth(0, Fd),
                                "call",
                                al_cons(['imm-sym', Snm], al_cdr(Args)),
                                nil,
                                xa_air_inst_src(Ins),
                                Cattrs
                            ),
                            Rc = xa_air_ipa_emit_recon(
                                al_nth(0, Info),
                                al_car(Dsts),
                                al_nth(1, Fd),
                                xa_air_inst_src(Ins),
                                al_nth(2, Fd),
                                al_nth(3, Fd),
                                al_cons(Cins, Acc)
                            ),
                            xa_air_ipa_ret_caller_insts(
                                Insts,
                                al_wrap((I + 1)),
                                N,
                                Caller,
                                CallerCaps,
                                Cblocks,
                                Cnb,
                                St2,
                                al_nth(1, Rc),
                                al_nth(2, Rc),
                                al_nth(0, Rc),
                                true
                            )
                    end
            end
    end.

%% Rewrites all blocks of `caller` for return-value SROA.
% -spec xa_air_ipa_ret_caller_blks(any(), integer(), integer(), any(), any(), any(), any(), integer(), any(), any()) -> any().
xa_air_ipa_ret_caller_blks(Blocks, B, Nb, Caller, CallerCaps, St, Used, Cnt, Acc, Chg) ->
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
            Insts = xa_air_blk_insts(Blk),
            Ir = xa_air_ipa_ret_caller_insts(
                Insts,
                0,
                al_len(Insts),
                Caller,
                CallerCaps,
                Blocks,
                Nb,
                St,
                Used,
                Cnt,
                nil,
                nil
            ),
            Nblk = case al_truthy(al_nth(4, Ir)) of
                true ->
                    xa_air_mk_blk(
                        xa_air_blk_id(Blk),
                        xa_air_blk_name(Blk),
                        xa_air_blk_params(Blk),
                        al_nth(0, Ir),
                        xa_air_blk_term(Blk),
                        xa_air_blk_attrs(Blk)
                    );
                false -> Blk
            end,
            xa_air_ipa_ret_caller_blks(
                Blocks,
                al_wrap((B + 1)),
                Nb,
                Caller,
                CallerCaps,
                al_nth(1, Ir),
                al_nth(2, Ir),
                al_nth(3, Ir),
                al_cons(Nblk, Acc),
                case Chg of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> al_nth(4, Ir) end
            )
    end.

%% Applies return-value SROA call-site rewriting to one `-O2` (`loop-opt`) caller.
xa_air_ipa_ret_caller(Fn, St) ->
    case (not al_truthy(xa_air_ipa_loop_opt_p(Fn))) of
        true -> al_cons(Fn, St);
        false ->
            Blocks = xa_air_fn_blocks(Fn),
            Nb = al_len(Blocks),
            Ccaps = begin
                C = xa_air_fn_caps(Fn),
                case is_number(C) of
                    true -> C;
                    false -> 0
                end
            end,
            Used = begin
                V = xa_air_fn_valtbl(Fn),
                case is_map(V) of
                    true -> V;
                    false -> #{}
                end
            end,
            R = xa_air_ipa_ret_caller_blks(Blocks, 0, Nb, Fn, Ccaps, St, Used, 0, nil, nil),
            case al_truthy(al_nth(2, R)) of
                true -> al_cons(xa_air_opt_rebuild_fn(Fn, al_nth(0, R)), al_nth(1, R));
                false -> al_cons(Fn, al_nth(1, R))
            end
    end.

%% Builds the map of single-shape fresh-aggregate returners across `funcs`.
xa_air_ipa_build_ret_info(Fs, Acc) ->
    case (Fs =:= nil orelse Fs =:= []) of
        true -> Acc;
        false ->
            Fn = al_car(Fs),
            An = xa_air_ipa_ret_analyze(Fn),
            xa_air_ipa_build_ret_info(
                al_cdr(Fs),
                case (An =:= nil orelse An =:= []) of
                    true -> Acc;
                    false -> al_put(Acc, xa_air_fn_name(Fn), An)
                end
            )
    end.

%% Iterates Pass B across all module functions, appending cloned unboxed return helpers.
xa_air_ipa_ret_sroa_loop(Fs, Orig, St, Acc, Chg) ->
    case (Fs =:= nil orelse Fs =:= []) of
        true ->
            case (not al_truthy(Chg)) of
                true -> Orig;
                false -> xa_append_fast(lists:reverse(Acc), lists:reverse(al_nth(5, St)))
            end;
        false ->
            Fn = al_car(Fs),
            R = xa_air_ipa_ret_caller(Fn, St),
            Nfn = al_car(R),
            xa_air_ipa_ret_sroa_loop(
                al_cdr(Fs),
                Orig,
                al_cdr(R),
                al_cons(Nfn, Acc),
                case Chg of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> (not (Nfn =:= Fn)) end
            )
    end.

%% Pass B entry point: specializes fresh-aggregate returners for `-O2` (`loop-opt`) callers.
xa_air_ipa_ret_sroa(Funcs, DataKinds) ->
    Rinfo = xa_air_ipa_build_ret_info(Funcs, #{}),
    case (al_len(Rinfo) =:= 0) of
        true -> Funcs;
        false ->
            Fm = xa_air_sroa_fn_map(Funcs, #{}),
            St = [Fm, Rinfo, #{}, 0, 0, nil],
            xa_air_ipa_ret_sroa_loop(Funcs, Funcs, St, nil, nil)
    end.

%% The callee map of xa-air-opt-h-inline-build-cands over `new`, given the map `cands` it returned for the same-length,
%% same-order `old` list: a pass that keeps a function `eq` keeps its candidacy (callee-ok-p reads only the function and
%% `data-kinds`, and no pass changes a signature, so the return map is the same), so only rewritten functions are
%% screened again. Returns `cands` itself when no function changed.
xa_air_opt_h_inline_update_cands(Old, New, DataKinds, RetsMap, Cands) ->
    case ((Old =:= nil orelse Old =:= []) orelse (New =:= nil orelse New =:= [])) of
        true -> Cands;
        false -> case (al_car(Old) =:= al_car(New)) of
            true -> xa_air_opt_h_inline_update_cands(al_cdr(Old), al_cdr(New), DataKinds, RetsMap, Cands);
            false -> Fn = al_car(New),
            Nm = xa_air_fn_name(Fn),
            R = xa_air_opt_h_inline_build_cands_loop([Fn], DataKinds, RetsMap, #{}),
            Nc = case maps:is_key(Nm, R) of
                true -> al_put(Cands, Nm, maps:get(Nm, R, nil));
                false -> case maps:is_key(Nm, Cands) of
                    true -> maps:remove(Nm, Cands);
                    false -> Cands
                end
            end,
            xa_air_opt_h_inline_update_cands(al_cdr(Old), al_cdr(New), DataKinds, RetsMap, Nc)
        end
    end.

%% True when a block of `blocks` from `b` holds a direct `call` to a `cand-map` name other than `self`: the only sites
%% xa-air-opt-h-inline-insts can splice, so a caller without one skips the RPO walk and name seeding.
% -spec xa_air_opt_h_inline_has_site_p(any(), integer(), integer(), any(), any()) -> any().
xa_air_opt_h_inline_has_site_p(Blocks, B, Nb, CandMap, Self) ->
    case (B >= Nb) of
        true -> nil;
        false -> case al_truthy(begin
            Insts = xa_air_blk_insts(al_at(Blocks, B)),
            xa_air_opt_h_inline_insts_site_p(Insts, 0, al_len(Insts), CandMap, Self)
        end) of
            true -> true;
            false -> xa_air_opt_h_inline_has_site_p(Blocks, al_wrap((B + 1)), Nb, CandMap, Self)
        end
    end.

%% True when an instruction of `insts` from `i` is a direct `call` to a `cand-map` name other than `self`.
% -spec xa_air_opt_h_inline_insts_site_p(any(), integer(), integer(), any(), any()) -> any().
xa_air_opt_h_inline_insts_site_p(Insts, I, N, CandMap, Self) ->
    case (I >= N) of
        true -> nil;
        false ->
            Ins = al_at(Insts, I),
            Args = xa_air_inst_args(Ins),
            case ((al_str(xa_air_inst_op(Ins)) =:= "call") andalso
                (is_list(Args) andalso Args =/= []) andalso
                (xa_air_v_op_tag(al_car(Args)) =:= 'imm-sym') andalso
                al_truthy(begin
                    Cn = al_str(xa_air_v_op_arg1(al_car(Args))),
                    (maps:is_key(Cn, CandMap) andalso (not (Cn =:= Self)))
                end)) of
                true -> true;
                false -> xa_air_opt_h_inline_insts_site_p(Insts, al_wrap((I + 1)), N, CandMap, Self)
            end
    end.

%% Self-test IR fixture part 1: looping HOF called with a capturing lambda (specialized), a zero-capture
%% function (specialized), a non-`loop-opt` caller (untouched), and a wrong-arity HOF (untouched).
xa_air_ipa_st_src_a() ->
    Lo = "    (attrs (effects read write alloc move hp trap div) loop-opt)\n",
    Nolo = "    (attrs (effects read write alloc move hp trap div))\n",
    ("  (func hof_loop ((f val) (n i64) (acc val)) -> (val)\n" ++ Lo ++ "    (block entry ((f val) (n i64) (acc val))\n      (jump hd f (i 0) acc))\n" ++ "    (block hd ((fp val) (i i64) (a val))\n      (attrs loop-header)\n" ++ "      (= (c b1) (l.lt i n))\n      (br c bd ex))\n" ++ "    (block bd ()\n      (= (iv val) (l.fix.word i))\n" ++ "      (= (r val) (call.rt (sym rt_b_funcall) fp a iv))\n" ++ "      (= (i1 i64) (l.add i (i 1)))\n      (jump hd fp i1 r))\n" ++ "    (block ex ()\n      (ret a)))\n" ++ "  (func hof_bad_arity ((f val) (a val)) -> (val)\n" ++ Lo ++ "    (block entry ((f val) (a val))\n      (= (r val) (call.rt (sym rt_b_funcall) f a a))\n      (ret r)))\n" ++ "  (func lam_cap ((a val) (x val)) -> (val)\n    (attrs (effects read trap))\n" ++ "    (block entry ((a val) (x val))\n      (= (s val) (l.clo.self))\n" ++ "      (= (k val) (l.load (type val) s (i 36)))\n      (= (m val) (h.fx.mul x k))\n" ++ "      (= (y val) (h.fx.add a m))\n      (ret y)))\n" ++ "  (func fn_add ((a val) (x val)) -> (val)\n    (attrs (effects trap))\n" ++ "    (block entry ((a val) (x val))\n      (= (y val) (h.fx.add a x))\n      (ret y)))\n" ++ "  (func fn_one ((a val)) -> (val)\n    (attrs (effects trap))\n" ++ "    (block entry ((a val))\n      (ret a)))\n" ++ "  (func call_hof_cap ((n i64) (k val)) -> (val)\n" ++ Lo ++ "    (block entry ((n i64) (k val))\n      (= (c val) (h.clo.new (sym lam_cap) k))\n" ++ "      (= (z val) (h.const (i 0)))\n      (tailcall (sym hof_loop) c n z)))\n" ++ "  (func call_hof_fn ((n i64)) -> (val)\n" ++ Lo ++ "    (block entry ((n i64))\n      (= (c val) (h.clo.new (sym fn_add)))\n" ++ "      (= (z val) (h.const (i 0)))\n      (= (r val) (call (sym hof_loop) c n z))\n      (ret r)))\n" ++ "  (func call_hof_noattr ((n i64)) -> (val)\n" ++ Nolo ++ "    (block entry ((n i64))\n      (= (c val) (h.clo.new (sym fn_add)))\n" ++ "      (= (z val) (h.const (i 0)))\n      (= (r val) (call (sym hof_loop) c n z))\n      (ret r)))\n" ++ "  (func call_hof_arity ((a val)) -> (val)\n" ++ Lo ++ "    (block entry ((a val))\n      (= (c val) (h.clo.new (sym fn_one)))\n" ++ "      (= (r val) (call (sym hof_bad_arity) c a))\n      (ret r)))\n").

%% Self-test IR fixture part 2: cyclic fresh-aggregate returners (raw-i64-struct and pair), a mixed-shape
%% returner (kept), a `-O2` loop consumer (0 alloc after SROA), an escaping caller (kept), and non-`loop-opt` (kept).
xa_air_ipa_st_src_b() ->
    Lo = "    (attrs (effects read write alloc move hp trap div) loop-opt)\n",
    Nolo = "    (attrs (effects read write alloc move hp trap div))\n",
    ("  (func mk_pt_loop ((a i64) (b i64)) -> (val)\n" ++ Lo ++ "    (block entry ((a i64) (b i64))\n      (jump lp a b (i 2)))\n" ++ "    (block lp ((x i64) (y i64) (k i64))\n      (attrs loop-header)\n" ++ "      (= (z b1) (l.eq k (i 0)))\n      (br z dn bd))\n" ++ "    (block bd ()\n      (= (x1 i64) (l.add x (i 1)))\n      (= (y1 i64) (l.add y (i 2)))\n" ++ "      (= (k1 i64) (l.sub k (i 1)))\n      (jump lp x1 y1 k1))\n" ++ "    (block dn ()\n      (= (s val) (h.const (sym __struct_pt)))\n" ++ "      (= (p ptr) (l.alloc (i 32) (i 8344)))\n      (l.store (type val) p (i 8) s)\n" ++ "      (l.store (type i64) p (i 16) x)\n      (l.store (type i64) p (i 24) y)\n" ++ "      (= (r val) (l.tag p (i 5)))\n      (ret r)))\n" ++ "  (func mk_pair_loop ((a val) (b val)) -> (val)\n" ++ Lo ++ "    (block entry ((a val) (b val))\n      (jump lp a b (i 1)))\n" ++ "    (block lp ((x val) (y val) (k i64))\n      (attrs loop-header)\n" ++ "      (= (z b1) (l.eq k (i 0)))\n      (br z dn bd))\n" ++ "    (block bd ()\n      (= (k1 i64) (l.sub k (i 1)))\n      (jump lp y x k1))\n" ++ "    (block dn ()\n      (= (c val) (h.cons x y))\n      (ret c)))\n" ++ "  (func mk_mixed ((f b1) (a val) (b val)) -> (val)\n" ++ Lo ++ "    (block entry ((f b1) (a val) (b val))\n      (br f t1 t2))\n" ++ "    (block t1 ()\n      (= (c val) (h.cons a b))\n      (ret c))\n" ++ "    (block t2 ()\n      (= (v val) (h.vec.new a b))\n      (ret v)))\n" ++ "  (func use_pt ((a i64) (b i64)) -> (val)\n" ++ Lo ++ "    (block entry ((a i64) (b i64))\n      (= (r val) (call (sym mk_pt_loop) a b))\n" ++ "      (= (x i64) (l.load (type i64) r (i 11)))\n      (= (y i64) (l.load (type i64) r (i 19)))\n" ++ "      (= (z i64) (l.add x y))\n      (= (zv val) (l.fix.word z))\n      (ret zv)))\n" ++ "  (func use_pair ((a val) (b val)) -> (val)\n" ++ Lo ++ "    (block entry ((a val) (b val))\n      (= (r val) (call (sym mk_pair_loop) a b))\n" ++ "      (= (x val) (h.car r))\n      (ret x)))\n" ++ "  (func use_pt_esc ((a i64) (b i64)) -> (val)\n" ++ Lo ++ "    (block entry ((a i64) (b i64))\n      (= (r val) (call (sym mk_pt_loop) a b))\n      (ret r)))\n" ++ "  (func use_pt_noattr ((a i64) (b i64)) -> (val)\n" ++ Nolo ++ "    (block entry ((a i64) (b i64))\n      (= (r val) (call (sym mk_pt_loop) a b))\n" ++ "      (= (x i64) (l.load (type i64) r (i 11)))\n      (= (xv val) (l.fix.word x))\n      (ret xv)))\n" ++ "  (func use_mixed ((f b1) (a val) (b val)) -> (val)\n" ++ Lo ++ "    (block entry ((f b1) (a val) (b val))\n      (= (r val) (call (sym mk_mixed) f a b))\n      (ret r))))\n").

%% Runs the IPA self-test: checks HOF specialization, return-value SROA, gating, arity safety, `ipa-owner`,
%% mode-attr propagation (`no-loop-vec`, `acr-preempt`), `bmask` stripping, and AIR verifier.
%% Returns nil on success or a list of failing check names.
xa_air_ipa_selftest() ->
    Pr = xa_air_parse_str(("(air-module st_ipa\n" ++ (xa_air_ipa_st_src_a() ++ xa_air_ipa_st_src_b()))),
    case al_truthy(xa_air_err_p(Pr)) of
        true -> [("ipa-parse: " ++ al_str(al_cdr(Pr)))];
        false ->
            M0 = al_cdr(Pr),
            F1 = xa_air_ipa_spec_hof(xa_air_mod_funcs(M0), #{}),
            F2 = xa_air_ipa_ret_sroa(F1, #{}),
            F3 = xa_air_sroa_st_map(F2, nil),
            M = xa_air_mk_mod(xa_air_mod_name(M0), xa_air_mod_data(M0), F3, xa_air_mod_attrs(M0)),
            V0 = xa_air_verify_mod(M0),
            V1 = xa_air_verify_mod(M),
            H1 = xa_air_opt_licm_st_find_fn(M, "__ipa_hof_1"),
            L0 = xa_air_opt_licm_st_find_fn(M, "__ipa_lam_0"),
            R0 = xa_air_opt_licm_st_find_fn(M, "__ipa_ret_0"),
            Ma = xa_air_ipa_clone_attrs(["entry"], ["loop-opt", "no-loop-vec", "acr-preempt"], "orig_fn"),
            Bm = xa_air_ipa_drop_bmask([["bmask", 3], ["pure", true]], nil),
            xa_air_opt_licm_st_fails(
                [
                    xa_air_opt_licm_st_check((not al_null(al_car(V0))), "ipa-fixture-verify"),
                    xa_air_opt_licm_st_check((not al_null(al_car(V1))), "ipa-out-verify"),
                    xa_air_opt_licm_st_check(
                        (xa_air_sroa_st_n(M, "call_hof_cap", "h.clo.new") =:= 0),
                        "ipa-hof-cap-clo-gone"
                    ),
                    xa_air_opt_licm_st_check(
                        (xa_air_sroa_st_n(M, "call_hof_fn", "h.clo.new") =:= 0),
                        "ipa-hof-fn-clo-gone"
                    ),
                    xa_air_opt_licm_st_check(
                        (xa_air_sroa_st_n(M, "__ipa_hof_1", "call.rt") =:= 0),
                        "ipa-hof-spec1-direct"
                    ),
                    xa_air_opt_licm_st_check(
                        (xa_air_sroa_st_n(M, "__ipa_hof_2", "call.rt") =:= 0),
                        "ipa-hof-spec2-direct"
                    ),
                    xa_air_opt_licm_st_check(
                        (xa_air_sroa_st_n(M, "call_hof_noattr", "h.clo.new") =:= 1),
                        "ipa-hof-noattr-kept"
                    ),
                    xa_air_opt_licm_st_check(
                        (xa_air_sroa_st_n(M, "call_hof_arity", "h.clo.new") =:= 1),
                        "ipa-hof-wrong-arity-kept"
                    ),
                    xa_air_opt_licm_st_check(
                        ((xa_air_sroa_st_n(M, "use_pt", "l.alloc") =:= 0) andalso
                            (xa_air_sroa_st_n(M, "__ipa_ret_0", "l.alloc") =:= 0)),
                        "ipa-ret-pt-zero-alloc"
                    ),
                    xa_air_opt_licm_st_check(
                        ((xa_air_sroa_st_n(M, "use_pair", "h.cons") =:= 0) andalso
                            (xa_air_sroa_st_n(M, "__ipa_ret_1", "h.cons") =:= 0)),
                        "ipa-ret-pair-zero-alloc"
                    ),
                    xa_air_opt_licm_st_check(
                        (xa_air_sroa_st_n(M, "use_pt_esc", "l.alloc") =:= 0),
                        "ipa-ret-esc-not-rewritten"
                    ),
                    xa_air_opt_licm_st_check(
                        (xa_air_opt_licm_st_find_fn(M, "use_pt_noattr") =:= xa_air_opt_licm_st_find_fn(M0, "use_pt_noattr")),
                        "ipa-ret-noattr-untouched"
                    ),
                    xa_air_opt_licm_st_check(
                        al_null(xa_air_opt_licm_st_find_fn(M, "__ipa_ret_2")),
                        "ipa-ret-mixed-not-cloned"
                    ),
                    xa_air_opt_licm_st_check(
                        ((not (H1 =:= nil orelse H1 =:= [])) andalso
                            (xa_air_v_get_attr(xa_air_fn_attrs(H1), "ipa-owner") =:= al_cons(true, "hof_loop")) andalso
                            (not (L0 =:= nil orelse L0 =:= [])) andalso
                            (xa_air_v_get_attr(xa_air_fn_attrs(L0), "ipa-owner") =:= al_cons(true, "lam_cap")) andalso
                            (not (R0 =:= nil orelse R0 =:= [])) andalso
                            (xa_air_v_get_attr(xa_air_fn_attrs(R0), "ipa-owner") =:= al_cons(true, "mk_pt_loop"))),
                        "ipa-owner-attrs"
                    ),
                    xa_air_opt_licm_st_check(
                        case al_truthy(xa_air_opt_licm_tag_p(Ma, "loop-opt")) of
                            true ->
                                case al_truthy(xa_air_opt_licm_tag_p(Ma, "no-loop-vec")) of
                                    true ->
                                        case al_truthy(xa_air_opt_licm_tag_p(Ma, "acr-preempt")) of
                                            true ->
                                                ((not al_truthy(xa_air_opt_licm_tag_p(Ma, "entry"))) andalso
                                                    (xa_air_v_get_attr(Ma, "ipa-owner") =:= al_cons(true, "orig_fn")));
                                            false -> nil
                                        end;
                                    false -> nil
                                end;
                            false -> nil
                        end,
                        "ipa-clone-mode-attrs"
                    ),
                    xa_air_opt_licm_st_check(
                        (al_null(xa_air_v_get_attr(Bm, "bmask")) andalso (not al_null(xa_air_v_get_attr(Bm, "pure")))),
                        "ipa-drop-bmask"
                    )
                ],
                nil
            )
    end.

%% Blocks of `rpo` (in order) passing the cheap tests both sandbox peelings (try-split-loop / -hdr) require: non-entry,
%% `sb == nil` entry state, >= 2 non-handler preds mixing `sb` states (pred-sb-mix), <= 8 insts ending in `br`. Both
%% skip every other block, so walking only these finds the same first match without per-block name-clash scans.
xa_air_opt_l_sbpos_split_cands(Rpo, Blocks, Preds, InM, OutM, Blkidx, Info, Acc) ->
    case (Rpo =:= nil orelse Rpo =:= []) of
        true -> lists:reverse(Acc);
        false ->
            B = al_car(Rpo),
            St = maps:get(B, InM, nil),
            Ps = maps:get(B, Preds, nil),
            Blk = al_at(Blocks, B),
            Term = xa_air_blk_term(Blk),
            Ok = ((not (B =:= 0)) andalso
                (not (St =:= nil orelse St =:= [])) andalso
                (not al_truthy(al_nth(0, St))) andalso
                (not (Ps =:= handler)) andalso
                (is_list(Ps) andalso Ps =/= []) andalso
                al_pairp(al_cdr(Ps)) andalso
                (al_len(xa_air_blk_insts(Blk)) =< 8) andalso
                (not (Term =:= nil orelse Term =:= [])) andalso
                (al_str(xa_air_term_op(Term)) =:= "br") andalso
                (not al_null(xa_air_opt_l_sbpos_pred_sb_mix(Ps, B, Blocks, OutM, Blkidx, Info, nil, nil)))),
            xa_air_opt_l_sbpos_split_cands(
                al_cdr(Rpo),
                Blocks,
                Preds,
                InM,
                OutM,
                Blkidx,
                Info,
                case al_truthy(Ok) of
                    true -> al_cons(B, Acc);
                    false -> Acc
                end
            )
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

