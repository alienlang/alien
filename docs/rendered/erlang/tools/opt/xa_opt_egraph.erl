% [Alien pure view (erlang) | 138 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xao_eg_empty/0, xao_eg_next/1, xao_eg_uf/1, xao_eg_hcons/1, xao_eg_pedges/1, xao_eg_opnids/1, xao_eg_raw/1, xao_eg_classes/1, xao_eg_reduced/1, xao_nd_enode/1, xao_nd_expr/1, xao_nd_size/1, xao_nd_pure/1, xao_find/2, xao_list_len_eq_fast/2, xao_canon_enode/2, xao_build_expr_args/5, xao_enode_to_ndata/4, xao_add_opnid/3, xao_add_opnid_lin/3, xao_intern_fresh/5, xao_intern_existing/5, xao_intern_raw/4, xao_special_opaque_head_p/1, xao_add_expr/4, xao_union_roots/4, xao_union/4, xao_rebuild/1, xao_ematch_pvar/3, xao_ematch_plit/4, xao_ematch_arg_envs/5, xao_ematch_args/4, xao_ematch_app_nids/7, xao_ematch_pat/4, xao_rhs_resolve_args/4, xao_rhs_resolve/3, xao_queue_envs/11, xao_ematch_root_nids/13, xao_ematch_rule_dir/4, xao_comm_swap_p/2, xao_rule_tier/3, xao_dir_literal_keys/2, xao_all_match_literals_p/2, xao_make_dir_rule/9, xao_index_add_dr/4, xao_reverse_map_lists/3, xao_add_cf_ops/1, xao_build_law_index_loop/6, xao_build_law_index/1, xao_ensure_law_index/1, xao_merge_two_dr/3, xao_merge_dr_lists/2, xao_collect_active_dr_lists/4, xao_match_active_drs/7, xao_collect_matches_indexed/3, xao_nd_size_eval/1, xao_scan_min_nid/4, xao_pick_min_nid/2, xao_concretize_env_loop/4, xao_check_cenv_pure_ctx/6, xao_check_cenv_reqs_ctx/6, xao_cenv_exprs/4, xao_cenv_has_non_int_ctx_p/6, xao_cenv_has_nonfix_typed_ctx_p/6, xao_match_type_ok_ctx_p/8, xao_intern_subst_list/6, xao_intern_subst/5, xao_mark_reduced/2, xao_apply_one_match_ctx/8, xao_apply_matches_loop_ctx/9, xao_find_num_nid/2, xao_try_fold_nid/6, xao_try_fold_nid_g/7, xao_fold_op_nids/7, xao_const_fold_ops_loop/6, xao_const_fold_pass/4, xao_root_fold_pass/5, xao_root_fold_ops/7, xao_root_fold_nids/8, xao_root_const_opt_loop/3, xao_root_optimal_p/2, xao_sat_loop_ctx/11, xao_op_cost/1, xao_compute_costs/1, xao_cost_best_nid/2, xao_extract_args_loop/7, xao_extract_best/6, xao_flip_dir/1, xao_exprs_of_nids/3, xao_lift_arg_steps/5, xao_expand_cong_args/9, xao_expand_one_edge/6, xao_expand_path/6, xao_explain_nodes/6, xao_prune_steps/2, xao_explain/3, al_toplevel/0]).

%% Construct an empty 9-slot e-graph state vector backed by dense 32-way persistent vectors.
xao_eg_empty() ->
    al_vec([0, pvec_empty(), pvec_empty(), #{}, pvec_empty(), nil, pvec_empty(), #{}, pvec_empty()]).

%% Return the next fresh e-node ID counter from an e-graph.
% -spec xao_eg_next(list()) -> integer().
xao_eg_next(Eg) ->
    al_at(Eg, 0).

%% Return the union-find parent persistent vector from an e-graph.
% -spec xao_eg_uf(list()) -> list(integer()).
xao_eg_uf(Eg) ->
    al_at(Eg, 1).

%% Return the internal node-ID to node-data persistent vector from an e-graph.
% local
% -spec xao_eg_raw_pv(list()) -> list(list()).
xao_eg_raw_pv(Eg) ->
    al_at(Eg, 2).

%% Return the canonical e-node hash-consing HAMT from an e-graph.
% -spec xao_eg_hcons(list()) -> xao_hcons_map().
xao_eg_hcons(Eg) ->
    al_at(Eg, 3).

%% Return the internal root class-ID to member node-ID list persistent vector from an e-graph.
% local
% -spec xao_eg_cls_pv(list()) -> list(xao_int_list()).
xao_eg_cls_pv(Eg) ->
    al_at(Eg, 4).

%% Return the accumulated proof-edge list recording every union and congruence merge.
% -spec xao_eg_pedges(list()) -> list(list()).
xao_eg_pedges(Eg) ->
    al_at(Eg, 5).

%% Return the internal reduced-flag persistent vector from an e-graph.
% local
% -spec xao_eg_red_pv(list()) -> list(boolean()).
xao_eg_red_pv(Eg) ->
    al_at(Eg, 6).

%% Return the operator-indexed HAMT mapping op symbols to canonical node IDs for fast e-matching.
% -spec xao_eg_opnids(list()) -> xao_opnids_map().
xao_eg_opnids(Eg) ->
    al_at(Eg, 7).

%% Return the internal union-find rank persistent vector from an e-graph.
% local
% -spec xao_eg_rank_pv(list()) -> list(integer()).
xao_eg_rank_pv(Eg) ->
    al_at(Eg, 8).

%% Materialize a HAMT raw node table from `raw-pv` on demand for external callers.
% local
% !unique: Acc: (!map i64 vec)
% -spec xao_pv_to_raw_map(list(list()), integer(), integer(), #{integer() => list()}) -> xao_raw_table().
xao_pv_to_raw_map(Pv, I, N, Acc) ->
    case (I >= N) of
        true -> Acc;
        false -> xao_pv_to_raw_map(Pv, al_wrap((I + 1)), N, al_put(Acc, I, al_at(Pv, I)))
    end.

%% Materialize a HAMT class-membership table from `cls-pv` on demand for external callers.
% local
% -spec xao_pv_to_cls_map(list(xao_int_list()), integer(), integer(), xao_uniq_class_map()) -> xao_class_map().
xao_pv_to_cls_map(Pv, I, N, Acc) ->
    case (I >= N) of
        true -> Acc;
        false ->
            Xs = al_at(Pv, I),
            xao_pv_to_cls_map(
                Pv,
                al_wrap((I + 1)),
                N,
                case (Xs =:= nil orelse Xs =:= []) of
                    true -> Acc;
                    false -> al_put(Acc, I, Xs)
                end
            )
    end.

%% Materialize a HAMT reduced-node set from `red-pv` on demand for external callers.
% local
% -spec xao_pv_to_red_map(list(boolean()), integer(), integer(), xao_uniq_int_set()) -> xao_int_set().
xao_pv_to_red_map(Pv, I, N, Acc) ->
    case (I >= N) of
        true -> Acc;
        false ->
            xao_pv_to_red_map(
                Pv,
                al_wrap((I + 1)),
                N,
                case al_truthy(al_at(Pv, I)) of
                    true -> al_put(Acc, I, true);
                    false -> Acc
                end
            )
    end.

%% Return the node-ID to node-data HAMT from an e-graph (materialized on demand from dense `raw-pv`).
% -spec xao_eg_raw(list()) -> xao_raw_table().
xao_eg_raw(Eg) ->
    Pv = al_at(Eg, 2),
    xao_pv_to_raw_map(Pv, 0, al_len(Pv), #{}).

%% Return the root class-ID to member node-ID list HAMT from an e-graph (materialized on demand from dense `cls-pv`).
% -spec xao_eg_classes(list()) -> xao_class_map().
xao_eg_classes(Eg) ->
    Pv = al_at(Eg, 4),
    xao_pv_to_cls_map(Pv, 0, al_len(Pv), #{}).

%% Return the HAMT of node IDs marked reduced by directional rewrites (materialized on demand from dense `red-pv`).
% -spec xao_eg_reduced(list()) -> xao_int_set().
xao_eg_reduced(Eg) ->
    Pv = al_at(Eg, 6),
    xao_pv_to_red_map(Pv, 0, al_len(Pv), #{}).

%% Return the (leaf ...) or (app op args) e-node shape from a node-data record.
% -spec xao_nd_enode(list()) -> any().
xao_nd_enode(Nd) ->
    al_at(Nd, 0).

%% Return the concrete representative S-expression stored in a node-data record.
% -spec xao_nd_expr(list()) -> any().
xao_nd_expr(Nd) ->
    al_at(Nd, 1).

%% Return the cached AST size stored in a node-data record.
% -spec xao_nd_size(list()) -> integer().
xao_nd_size(Nd) ->
    al_at(Nd, 2).

%% Return the cached purity flag stored in a node-data record.
% -spec xao_nd_pure(list()) -> any().
xao_nd_pure(Nd) ->
    al_at(Nd, 3).

%% Follow union-find parent links in persistent vector `par` of length `n` to find the canonical root of `cid`.
% local
% -spec xao_uf_find_pv(integer(), list(integer()), integer()) -> integer().
xao_uf_find_pv(Cid, Par, N) ->
    case ((Cid < 0) orelse (Cid >= N)) of
        true -> Cid;
        false ->
            P = al_at(Par, Cid),
            case (P =:= Cid) of
                true -> Cid;
                false -> xao_uf_find_pv(P, Par, N)
            end
    end.

%% Follow union-find parent links in borrowed flat `&i64-vec` `par` of length `n` to find the canonical root of `cid`.
% local
% &borrow: Par: &i64-vec
% -spec xao_uf_find_i64v(integer(), list(integer()), integer()) -> integer().
xao_uf_find_i64v(Cid, Par, N) ->
    case ((Cid < 0) orelse (Cid >= N)) of
        true -> Cid;
        false ->
            P = al_at(Par, Cid),
            case (P =:= Cid) of
                true -> Cid;
                false -> xao_uf_find_i64v(P, Par, N)
            end
    end.

%% Follow union-find parent links in a legacy HAMT parent map (used by unit-test fallbacks).
% local
% -spec xao_uf_find_map(integer(), xao_int_map()) -> integer().
xao_uf_find_map(Cid, Uf) ->
    Par = maps:get(Cid, Uf, nil),
    case (Par =:= nil orelse Par =:= []) of
        true -> Cid;
        false -> xao_uf_find_map(Par, Uf)
    end.

%% Follow union-find parent links in `uf` (`pvec`, `i64-vec`, or legacy HAMT) to find an e-class's canonical root ID.
% -spec xao_find(integer(), any()) -> integer().
xao_find(Cid, Uf) ->
    case al_truthy(al_vecp(Uf)) of
        true -> xao_uf_find_pv(Cid, Uf, al_len(Uf));
        false -> case (is_tuple(Uf) andalso element(1, Uf) =:= al_vec) of
            true -> xao_uf_find_i64v(Cid, Uf, al_len(Uf));
            false -> xao_uf_find_map(Cid, Uf)
        end
    end.

%% Extend persistent parent vector `par` with self-parent roots so index `need` is valid.
% local
% -spec xao_uf_ensure_par(list(integer()), integer()) -> list(integer()).
xao_uf_ensure_par(Par, Need) ->
    N = al_len(Par),
    case (Need < N) of
        true -> Par;
        false -> xao_uf_ensure_par(pvec_push(Par, N), Need)
    end.

%% Extend persistent rank vector `rk` with zero ranks so index `need` is valid.
% local
% -spec xao_uf_ensure_rank(list(integer()), integer()) -> list(integer()).
xao_uf_ensure_rank(Rk, Need) ->
    N = al_len(Rk),
    case (Need < N) of
        true -> Rk;
        false -> xao_uf_ensure_rank(pvec_push(Rk, 0), Need)
    end.

%% Path-compress every node along `x -> ... -> root` directly to `root` in persistent vector `par`.
% local
% -spec xao_uf_compress_pv(integer(), integer(), list(integer())) -> list(integer()).
xao_uf_compress_pv(X, Root, Par) ->
    case (X =:= Root) of
        true -> Par;
        false ->
            P = al_at(Par, X),
            case (P =:= Root) of
                true -> Par;
                false -> xao_uf_compress_pv(P, Root, pvec_set(Par, X, Root))
            end
    end.

%% Path-compress every node along `x -> ... -> root` directly to `root` in place on `!i64-vec` `par`.
% local
% !unique: Par: !i64-vec, -> !i64-vec
% -spec xao_uf_compress_i64v(integer(), integer(), list(integer())) -> list(integer()).
xao_uf_compress_i64v(X, Root, Par) ->
    case (X =:= Root) of
        true -> Par;
        false ->
            P = al_at(Par, X),
            case (P =:= Root) of
                true -> Par;
                false -> xao_uf_compress_i64v(P, Root, i64_vec_set(Par, X, Root))
            end
    end.

%% Inline fast-path exact list-length check for arities 0..3 (falling back to `xao-list-len-eq`) used heavily during e-matching.
% -spec xao_list_len_eq_fast(any(), integer()) -> boolean().
xao_list_len_eq_fast(Xs, N) ->
    case (N =:= 2) of
        true -> ((is_list(Xs) andalso Xs =/= []) andalso
            al_pairp(al_cdr(Xs)) andalso
            al_null(al_cdr(al_cdr(Xs))));
        false -> case (N =:= 1) of
            true -> ((is_list(Xs) andalso Xs =/= []) andalso al_null(al_cdr(Xs)));
            false -> case (N =:= 3) of
                true -> ((is_list(Xs) andalso Xs =/= []) andalso
                    al_pairp(al_cdr(Xs)) andalso
                    al_pairp(al_cdr(al_cdr(Xs))) andalso
                    al_null(al_cdr(al_cdr(al_cdr(Xs)))));
                false -> case (N =:= 0) of
                    true -> (Xs =:= nil orelse Xs =:= []);
                    false -> xao_list_len_eq(Xs, N)
                end
            end
        end
    end.

%% Return true when every e-class ID in `args` is already a union-find root in `par`.
% local
% -spec xao_canon_args_same_pv_p(xao_int_list(), list(integer()), integer()) -> boolean().
xao_canon_args_same_pv_p(Args, Par, N) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> true;
        false ->
            A = al_car(Args),
            case ((A >= N) orelse (al_at(Par, A) =:= A)) of
                true -> xao_canon_args_same_pv_p(al_cdr(Args), Par, N);
                false -> nil
            end
    end.

%% Canonicalize a list of child e-node IDs via persistent union-find lookup.
% local
% -spec xao_canon_args_pv_loop(xao_int_list(), list(integer()), integer(), xao_int_list()) -> xao_int_list().
xao_canon_args_pv_loop(Args, Par, N, Acc) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> lists:reverse(Acc);
        false -> xao_canon_args_pv_loop(al_cdr(Args), Par, N, al_cons(xao_uf_find_pv(al_car(Args), Par, N), Acc))
    end.

%% Canonicalize common unary and binary nodes in one root pass over persistent `uf`; retain original key if unchanged.
% -spec xao_canon_enode(any(), list(integer())) -> any().
xao_canon_enode(Enode, Uf) ->
    N = al_len(Uf),
    case ((al_car(Enode) =:= leaf) orelse (N =:= 0)) of
        true -> Enode;
        false ->
            Args = al_car(al_cdr(al_cdr(Enode))),
            case (Args =:= nil orelse Args =:= []) of
                true -> Enode;
                false -> case al_null(al_cdr(Args)) of
                    true -> A = al_car(Args),
                    R = xao_uf_find_pv(A, Uf, N),
                    case (A =:= R) of
                        true -> Enode;
                        false -> [app, al_car(al_cdr(Enode)), [R]]
                    end;
                    false -> case al_null(al_cdr(al_cdr(Args))) of
                        true -> A_1 = al_car(Args),
                        B = al_car(al_cdr(Args)),
                        Ra = xao_uf_find_pv(A_1, Uf, N),
                        Rb = xao_uf_find_pv(B, Uf, N),
                        case ((A_1 =:= Ra) andalso (B =:= Rb)) of
                            true -> Enode;
                            false -> [app, al_car(al_cdr(Enode)), [Ra, Rb]]
                        end;
                        false -> case al_truthy(xao_canon_args_same_pv_p(Args, Uf, N)) of
                            true -> Enode;
                            false -> [app, al_car(al_cdr(Enode)), xao_canon_args_pv_loop(Args, Uf, N, nil)]
                        end
                    end
                end
            end
    end.

%% Return true when every e-class ID in `args` is already a root in borrowed flat `&i64-vec` `par`.
% local
% &borrow: Par: &i64-vec
% -spec xao_canon_args_same_i64v_p(xao_int_list(), list(integer()), integer()) -> boolean().
xao_canon_args_same_i64v_p(Args, Par, N) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> true;
        false ->
            A = al_car(Args),
            case ((A >= N) orelse (al_at(Par, A) =:= A)) of
                true -> xao_canon_args_same_i64v_p(al_cdr(Args), Par, N);
                false -> nil
            end
    end.

%% Canonicalize a list of child e-node IDs via flat `&i64-vec` union-find lookup.
% local
% &borrow: Par: &i64-vec
% -spec xao_canon_args_i64v_loop(xao_int_list(), list(integer()), integer(), xao_int_list()) -> xao_int_list().
xao_canon_args_i64v_loop(Args, Par, N, Acc) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> lists:reverse(Acc);
        false -> xao_canon_args_i64v_loop(al_cdr(Args), Par, N, al_cons(xao_uf_find_i64v(al_car(Args), Par, N), Acc))
    end.

%% Canonicalize an e-node against flat `&i64-vec` union-find `par` during congruence-closure rebuild.
% local
% &borrow: Par: &i64-vec
% -spec xao_canon_enode_i64v(any(), list(integer()), integer()) -> any().
xao_canon_enode_i64v(Enode, Par, N) ->
    case ((al_car(Enode) =:= leaf) orelse (N =:= 0)) of
        true -> Enode;
        false ->
            Args = al_car(al_cdr(al_cdr(Enode))),
            case (Args =:= nil orelse Args =:= []) of
                true -> Enode;
                false -> case al_null(al_cdr(Args)) of
                    true -> A = al_car(Args),
                    R = xao_uf_find_i64v(A, Par, N),
                    case (A =:= R) of
                        true -> Enode;
                        false -> [app, al_car(al_cdr(Enode)), [R]]
                    end;
                    false -> case al_null(al_cdr(al_cdr(Args))) of
                        true -> A_1 = al_car(Args),
                        B = al_car(al_cdr(Args)),
                        Ra = xao_uf_find_i64v(A_1, Par, N),
                        Rb = xao_uf_find_i64v(B, Par, N),
                        case ((A_1 =:= Ra) andalso (B =:= Rb)) of
                            true -> Enode;
                            false -> [app, al_car(al_cdr(Enode)), [Ra, Rb]]
                        end;
                        false -> case al_truthy(xao_canon_args_same_i64v_p(Args, Par, N)) of
                            true -> Enode;
                            false -> [app, al_car(al_cdr(Enode)), xao_canon_args_i64v_loop(Args, Par, N, nil)]
                        end
                    end
                end
            end
    end.

%% Reconstruct argument expressions, total AST size, and combined purity from child node IDs in `raw-pv`.
% -spec xao_build_expr_args(xao_int_list(), list(list()), list(any()), integer(), any()) -> {list(any()), integer(), any()}.
xao_build_expr_args(Cids, RawPv, AccExprs, AccSz, AllPure) ->
    case (Cids =:= nil orelse Cids =:= []) of
        true -> {values, lists:reverse(AccExprs), AccSz, AllPure};
        false ->
            Nd = al_at(RawPv, al_car(Cids)),
            Nsz = xao_nd_size(Nd),
            Np = xao_nd_pure(Nd),
            NextSz = case ((AccSz < 0) orelse (Nsz < 0)) of
                true -> -1;
                false -> al_wrap((AccSz + Nsz))
            end,
            NextP = case ((AllPure =:= nil orelse AllPure =:= []) orelse (Np =:= nil orelse Np =:= [])) of
                true -> nil;
                false -> case ((AllPure =:= lazy) orelse (Np =:= lazy)) of
                    true -> lazy;
                    false -> true
                end
            end,
            xao_build_expr_args(al_cdr(Cids), RawPv, al_cons(xao_nd_expr(Nd), AccExprs), NextSz, NextP)
    end.

%% Build a node-data vector (enode, concrete expr, AST size, purity) for a newly interned e-node.
% -spec xao_enode_to_ndata(any(), list(list()), any(), xao_shadow_set()) -> list().
xao_enode_to_ndata(Enode, RawPv, ImpureFns, Shadow) ->
    case (al_car(Enode) =:= leaf) of
        true ->
            V = al_cdr(Enode),
            case (not (is_list(V) andalso V =/= [])) of
                true -> al_vec([Enode, V, 1, true]);
                false -> al_vec([Enode, V, -1, lazy])
            end;
        false ->
            Op = al_nth(1, Enode),
            Cids = al_nth(2, Enode),
            {values, Aexprs, Asz, Apure} = xao_build_expr_args(Cids, RawPv, nil, 1, true),
            Expr = al_cons(Op, Aexprs),
            OpPure = case (not (Apure =:= nil orelse Apure =:= [])) of
                true ->
                    case (not maps:is_key(Op, Shadow)) of
                        true ->
                            case (not ((not (ImpureFns =:= nil orelse ImpureFns =:= [])) andalso maps:is_key(Op, ImpureFns))) of
                                true ->
                                    case xao_pure_op_p(Op) of
                                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                        _ ->
                                            case ((Op =:= '/') orelse (Op =:= mod)) of
                                                true ->
                                                    case al_truthy(xao_list_len_eq_fast(Aexprs, 2)) of
                                                        true ->
                                                            xao_nonzero_int_lit_p(al_car(al_cdr(Aexprs)));
                                                        false -> nil
                                                    end;
                                                false -> nil
                                            end
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end,
            Pure = case al_truthy(OpPure) of
                true -> Apure;
                false -> nil
            end,
            al_vec([Enode, Expr, Asz, Pure])
    end.

%% Register a newly interned operator application node ID in the op-indexed HAMT.
% -spec xao_add_opnid(atom(), integer(), xao_opnids_map()) -> xao_opnids_map().
xao_add_opnid(Op, Nid, OpNids) ->
    Old = al_map_get_or(OpNids, Op, nil),
    al_put(OpNids, Op, al_cons(Nid, Old)).

%% Linear-map variant registering an operator node ID during congruence-closure rebuild.
% -spec xao_add_opnid_lin(atom(), integer(), xao_uniq_opnids_map()) -> xao_uniq_opnids_map().
xao_add_opnid_lin(Op, Nid, OpNids) ->
    Old = al_map_get_or(OpNids, Op, nil),
    al_put(OpNids, Op, al_cons(Nid, Old)).

%% Allocate a new e-node ID and singleton e-class when hash-consing finds no canonical match.
% -spec xao_intern_fresh(any(), any(), list(), any(), xao_shadow_set()) -> {integer(), list()}.
xao_intern_fresh(Enode, Cn, Eg, ImpureFns, Shadow) ->
    Nid = al_at(Eg, 0),
    Par0 = al_at(Eg, 1),
    Rk0 = al_at(Eg, 8),
    Npar = case (al_len(Par0) =:= Nid) of
        true -> pvec_push(Par0, Nid);
        false -> Par0
    end,
    Nrk = case (al_len(Rk0) =:= Nid) of
        true -> pvec_push(Rk0, 0);
        false -> Rk0
    end,
    Raw0 = al_at(Eg, 2),
    Nd = xao_enode_to_ndata(Enode, Raw0, ImpureFns, Shadow),
    Nraw = pvec_push(Raw0, Nd),
    Nhc = al_put(al_at(Eg, 3), Cn, Nid),
    Ncls = pvec_push(al_at(Eg, 4), [Nid]),
    Nred = pvec_push(al_at(Eg, 6), nil),
    Nop = case (al_car(Enode) =:= app) of
        true -> xao_add_opnid(al_nth(1, Enode), Nid, al_at(Eg, 7));
        false -> al_at(Eg, 7)
    end,
    Neg = al_vec([al_wrap((Nid + 1)), Npar, Nraw, Nhc, Ncls, al_at(Eg, 5), Nred, Nop, Nrk]),
    {values, Nid, Neg}.

%% Reuse an existing hash-consed node ID, or link a congruent concrete term with a 'cong proof edge.
% -spec xao_intern_existing(any(), integer(), list(), any(), xao_shadow_set()) -> {integer(), list()}.
xao_intern_existing(Enode, Oldnid, Eg, ImpureFns, Shadow) ->
    case (al_car(Enode) =:= leaf) of
        true -> {values, Oldnid, Eg};
        false ->
            RawPv = al_at(Eg, 2),
            Oldnd = al_at(RawPv, Oldnid),
            case (xao_nd_enode(Oldnd) =:= Enode) of
                true -> {values, Oldnid, Eg};
                false ->
                    Nd = xao_enode_to_ndata(Enode, RawPv, ImpureFns, Shadow),
                    case (xao_nd_expr(Oldnd) =:= xao_nd_expr(Nd)) of
                        true -> {values, Oldnid, Eg};
                        false ->
                            Nid = al_at(Eg, 0),
                            Par0 = al_at(Eg, 1),
                            Rk0 = al_at(Eg, 8),
                            Root = xao_uf_find_pv(Oldnid, Par0, al_len(Par0)),
                            Npar = case (al_len(Par0) =:= Nid) of
                                true -> pvec_push(Par0, Root);
                                false -> pvec_set(xao_uf_ensure_par(Par0, Nid), Nid, Root)
                            end,
                            Rk1 = case (al_len(Rk0) =:= Nid) of
                                true -> pvec_push(Rk0, 0);
                                false -> xao_uf_ensure_rank(Rk0, Nid)
                            end,
                            Nrk = case (al_at(Rk1, Root) =:= 0) of
                                true -> pvec_set(Rk1, Root, 1);
                                false -> Rk1
                            end,
                            Nraw = pvec_push(RawPv, Nd),
                            Ncls = pvec_push(al_at(Eg, 4), nil),
                            Nred = pvec_push(al_at(Eg, 6), nil),
                            Edge = al_vec([Nid, Oldnid, cong, nil, nil]),
                            Npf = al_cons(Edge, al_at(Eg, 5)),
                            Neg = al_vec([al_wrap((Nid + 1)), Npar, Nraw, al_at(Eg, 3), Ncls, Npf, Nred, al_at(Eg, 7), Nrk]),
                            {values, Nid, Neg}
                    end
            end
    end.

%% Hash-cons an e-node into the e-graph, recording a congruence proof edge when shapes differ.
% -spec xao_intern_raw(any(), list(), any(), xao_shadow_set()) -> {integer(), list()}.
xao_intern_raw(Enode, Eg, ImpureFns, Shadow) ->
    Cn = case ((al_car(Enode) =:= leaf) orelse al_null(al_at(Eg, 5))) of
        true -> Enode;
        false -> xao_canon_enode(Enode, al_at(Eg, 1))
    end,
    Hit = al_map_get_or(al_at(Eg, 3), Cn, -1),
    case (Hit >= 0) of
        true -> xao_intern_existing(Enode, Hit, Eg, ImpureFns, Shadow);
        false -> xao_intern_fresh(Enode, Cn, Eg, ImpureFns, Shadow)
    end.

%% Recognize scoping, control, quoting, and mutation forms kept as opaque leaves inside the e-graph.
xao_special_opaque_head_p(Sym) ->
    case Sym of
        quote -> true;
        quasiquote -> true;
        unquote -> true;
        'unquote-splicing' -> true;
        'let' -> true;
        'par-let' -> true;
        'let*' -> true;
        '->>' -> true;
        'pack-dyn' -> true;
        future -> true;
        lambda -> true;
        'mv-let' -> true;
        bind -> true;
        match -> true;
        'recv-match' -> true;
        'if-some' -> true;
        'when-some' -> true;
        'if-match' -> true;
        'when-match' -> true;
        'with-arena' -> true;
        module -> true;
        import -> true;
        'cond' -> true;
        'case' -> true;
        progn -> true;
        while -> true;
        'catch-return' -> true;
        'return-val' -> true;
        setq -> true;
        defvar -> true;
        _ -> nil
    end.

%% Self-tail-recursive O(1)-stack worklist lowering an S-expression bottom-up into e-nodes without native stack growth.
%% When `ret-p` is nil, `val` is an expr to lower; when `ret-p` is t, `val` is a lowered child e-node ID to deliver to `stk`.
% local
% -spec xao_add_expr_work(boolean(), any(), list(list()), list(), any(), xao_shadow_set()) -> {integer(), list()}.
xao_add_expr_work(RetP, Val, Stk, Eg, ImpureFns, Shadow) ->
    case al_truthy(RetP) of
        true -> case (Stk =:= nil orelse Stk =:= []) of
            true -> {values, Val, Eg};
            false ->
                Fr = al_car(Stk),
                Rest = al_cdr(Stk),
                Op = al_at(Fr, 0),
                Rem = al_at(Fr, 1),
                Acc = al_cons(Val, al_at(Fr, 2)),
                case (Rem =:= nil orelse Rem =:= []) of
                    true ->
                        {values, Nid, Eg1} = xao_intern_raw([app, Op, lists:reverse(Acc)], Eg, ImpureFns, Shadow),
                        xao_add_expr_work(true, Nid, Rest, Eg1, ImpureFns, Shadow);
                    false ->
                        xao_add_expr_work(
                            nil,
                            al_car(Rem),
                            al_cons(al_vec([Op, al_cdr(Rem), Acc]), Rest),
                            Eg,
                            ImpureFns,
                            Shadow
                        )
                end
        end;
        false -> case ((not (is_list(Val) andalso Val =/= [])) orelse
            (not is_atom(al_car(Val))) orelse
            (not al_truthy(xao_proper_list_p(Val))) orelse
            al_truthy(xao_special_opaque_head_p(al_car(Val))) orelse
            maps:is_key(al_car(Val), Shadow)) of
            true -> {values, Nid_1, Eg1_1} = xao_intern_raw(al_cons(leaf, Val), Eg, ImpureFns, Shadow),
            xao_add_expr_work(true, Nid_1, Stk, Eg1_1, ImpureFns, Shadow);
            false -> Op_1 = al_car(Val),
            Args = al_cdr(Val),
            case (Args =:= nil orelse Args =:= []) of
                true ->
                    {values, Nid_2, Eg1_2} = xao_intern_raw([app, Op_1, nil], Eg, ImpureFns, Shadow),
                    xao_add_expr_work(true, Nid_2, Stk, Eg1_2, ImpureFns, Shadow);
                false ->
                    xao_add_expr_work(
                        nil,
                        al_car(Args),
                        al_cons(al_vec([Op_1, al_cdr(Args), nil]), Stk),
                        Eg,
                        ImpureFns,
                        Shadow
                    )
            end
        end
    end.

%% Lower a concrete S-expression bottom-up into e-nodes in O(1) call stack, stopping at opaque or shadowed heads.
xao_add_expr(Expr, Eg, ImpureFns, Shadow) ->
    xao_add_expr_work(nil, Expr, nil, Eg, ImpureFns, Shadow).

%% Link distinct, already resolved roots using lowest-ID root (breaking rank ties by lowest root ID).
% -spec xao_union_roots(integer(), integer(), any(), list()) -> list().
xao_union_roots(R1, R2, Edge, Eg) ->
    case (R1 =:= R2) of
        true -> Eg;
        false ->
            Mx = case (R1 > R2) of
                true -> R1;
                false -> R2
            end,
            Par = xao_uf_ensure_par(al_at(Eg, 1), Mx),
            Rk = xao_uf_ensure_rank(al_at(Eg, 8), Mx),
            K1 = al_at(Rk, R1),
            K2 = al_at(Rk, R2),
            Nr = case (R1 < R2) of
                true -> R1;
                false -> R2
            end,
            Ch = case (Nr =:= R1) of
                true -> R2;
                false -> R1
            end,
            Npar = pvec_set(Par, Ch, Nr),
            Nrk = case (K1 =:= K2) of
                true -> pvec_set(Rk, Nr, al_wrap((K1 + 1)));
                false -> Rk
            end,
            al_vec([
                al_at(Eg, 0),
                Npar,
                al_at(Eg, 2),
                al_at(Eg, 3),
                al_at(Eg, 4),
                al_cons(Edge, al_at(Eg, 5)),
                al_at(Eg, 6),
                al_at(Eg, 7),
                Nrk
            ])
    end.

%% Merge congruent nodes with path compression unless already in the same class.
% -spec xao_union(integer(), integer(), any(), list()) -> list().
xao_union(U, V, Edge, Eg) ->
    Par0 = al_at(Eg, 1),
    N = al_len(Par0),
    R1 = xao_uf_find_pv(U, Par0, N),
    R2 = xao_uf_find_pv(V, Par0, N),
    case (R1 =:= R2) of
        true -> Eg;
        false ->
            M1 = case (U > V) of
                true -> U;
                false -> V
            end,
            M2 = case (R1 > R2) of
                true -> R1;
                false -> R2
            end,
            Mx = case (M1 > M2) of
                true -> M1;
                false -> M2
            end,
            Par = xao_uf_ensure_par(Par0, Mx),
            Rk = xao_uf_ensure_rank(al_at(Eg, 8), Mx),
            K1 = al_at(Rk, R1),
            K2 = al_at(Rk, R2),
            Nr = case (R1 < R2) of
                true -> R1;
                false -> R2
            end,
            Ch = case (Nr =:= R1) of
                true -> R2;
                false -> R1
            end,
            Par1 = pvec_set(Par, Ch, Nr),
            Par2 = xao_uf_compress_pv(U, Nr, Par1),
            Par3 = xao_uf_compress_pv(V, Nr, Par2),
            Nrk = case (K1 =:= K2) of
                true -> pvec_set(Rk, Nr, al_wrap((K1 + 1)));
                false -> Rk
            end,
            al_vec([
                al_at(Eg, 0),
                Par3,
                al_at(Eg, 2),
                al_at(Eg, 3),
                al_at(Eg, 4),
                al_cons(Edge, al_at(Eg, 5)),
                al_at(Eg, 6),
                al_at(Eg, 7),
                Nrk
            ])
    end.

%% Copy persistent `i64` vector `pv` into a mutable flat `!i64-vec` of length `n`.
% local
% !unique: Dst: !i64-vec, -> !i64-vec
% -spec xao_pv_to_i64v(list(integer()), integer(), integer(), list(integer())) -> list(integer()).
xao_pv_to_i64v(Pv, I, N, Dst) ->
    case (I >= N) of
        true -> Dst;
        false -> xao_pv_to_i64v(Pv, al_wrap((I + 1)), N, i64_vec_set(Dst, I, al_at(Pv, I)))
    end.

%% Copy borrowed flat `&i64-vec` `src` of length `n` into a persistent `(pvec i64)`.
% local
% &borrow: Src: &i64-vec
% -spec xao_i64v_to_pv(list(integer()), integer(), integer(), list(integer())) -> list(integer()).
xao_i64v_to_pv(Src, I, N, Acc) ->
    case (I >= N) of
        true -> Acc;
        false -> xao_i64v_to_pv(Src, al_wrap((I + 1)), N, pvec_push(Acc, al_at(Src, I)))
    end.

%% Copy persistent `vec` table `pv` into a flat `!vec` of length `n`.
% local
% !unique: Dst: !vec
% -spec xao_pv_to_vec(list(any()), integer(), integer(), list()) -> list().
xao_pv_to_vec(Pv, I, N, Dst) ->
    case (I >= N) of
        true -> Dst;
        false -> xao_pv_to_vec(Pv, al_wrap((I + 1)), N, vec_set(Dst, I, al_at(Pv, I)))
    end.

%% Copy borrowed flat `&vec` `src` of length `n` into a persistent `pvec`.
% local
% &borrow: Src: &vec
% -spec xao_vec_to_pv(list(), integer(), integer(), list(any())) -> list(any()).
xao_vec_to_pv(Src, I, N, Acc) ->
    case (I >= N) of
        true -> Acc;
        false -> xao_vec_to_pv(Src, al_wrap((I + 1)), N, pvec_push(Acc, al_at(Src, I)))
    end.

%% Copy persistent `bool` vector `pv` into a flat `u8-vec` bitmap (`1` for true, `0` for nil).
% local
% !unique: Dst: !u8-vec
% -spec xao_pv_to_u8v(list(boolean()), integer(), integer(), list(integer())) -> list(integer()).
xao_pv_to_u8v(Pv, I, N, Dst) ->
    case (I >= N) of
        true -> Dst;
        false ->
            xao_pv_to_u8v(
                Pv,
                al_wrap((I + 1)),
                N,
                case al_truthy(al_at(Pv, I)) of
                    true -> u8_vec_set(Dst, I, 1);
                    false -> Dst
                end
            )
    end.

%% Compress all union-find parent pointers directly to canonical roots in place on `!i64-vec`.
% local
% !unique: Par: !i64-vec, -> !i64-vec
% -spec xao_flatten_uf_i64v(integer(), integer(), list(integer())) -> list(integer()).
xao_flatten_uf_i64v(I, N, Par) ->
    case (I >= N) of
        true -> Par;
        false ->
            R = xao_uf_find_i64v(I, Par, N),
            xao_flatten_uf_i64v(
                al_wrap((I + 1)),
                N,
                case (al_at(Par, I) =:= R) of
                    true -> Par;
                    false -> i64_vec_set(Par, I, R)
                end
            )
    end.

%% Reset union-find ranks after full flattening (`1` for roots, `0` for non-roots) in place on `!i64-vec`.
% local
% !unique: Rk: !i64-vec, -> !i64-vec
% &borrow: Par: &i64-vec
% -spec xao_reset_rank_i64v(integer(), integer(), list(integer()), list(integer())) -> list(integer()).
xao_reset_rank_i64v(I, N, Par, Rk) ->
    case (I >= N) of
        true -> Rk;
        false ->
            xao_reset_rank_i64v(
                al_wrap((I + 1)),
                N,
                Par,
                i64_vec_set(
                    Rk,
                    I,
                    case (al_at(Par, I) =:= I) of
                        true -> 1;
                        false -> 0
                    end
                )
            )
    end.

%% Enqueue a congruence merge pair when two colliding canonical e-nodes belong to different classes in `par`.
% local
% &borrow: Par: &i64-vec
% -spec xao_maybe_queue_merge_i64v(integer(), integer(), list(integer()), integer(), list({integer(), integer()})) -> list({integer(), integer()}).
xao_maybe_queue_merge_i64v(Kept, Dup, Par, N, Merges) ->
    R1 = xao_uf_find_i64v(Kept, Par, N),
    R2 = xao_uf_find_i64v(Dup, Par, N),
    case (R1 =:= R2) of
        true -> Merges;
        false -> al_cons(al_cons(Kept, Dup), Merges)
    end.

%% Re-canonicalize old hash-cons keys against flat `&i64-vec` `par`, propagating reduced flags and collecting collisions.
% local
% &borrow: Par: &i64-vec
% -spec xao_rebuild_scan_flat(list(any()), xao_hcons_map(), list(integer()), integer(), xao_uniq_hcons_map(), list({integer(), integer()}), list(boolean())) -> {xao_hcons_map(), list({integer(), integer()}), list(boolean())}.
xao_rebuild_scan_flat(Keys, Oldhc, Par, N, Newhc, Merges, Red) ->
    case (Keys =:= nil orelse Keys =:= []) of
        true -> {values, Newhc, Merges, Red};
        false ->
            K = al_car(Keys),
            Nid = maps:get(K, Oldhc, nil),
            Cn = xao_canon_enode_i64v(K, Par, N),
            Hit = maps:get(Cn, Newhc, nil),
            case (Hit =:= nil orelse Hit =:= []) of
                true -> xao_rebuild_scan_flat(al_cdr(Keys), Oldhc, Par, N, al_put(Newhc, Cn, Nid), Merges, Red);
                false -> case (Nid < Hit) of
                    true -> Newhc2 = al_put(Newhc, Cn, Nid),
                    Nred = case al_truthy(al_vec_get_or(Red, Hit, nil)) of
                        true -> pvec_set(Red, Nid, true);
                        false -> Red
                    end,
                    Nmerges = xao_maybe_queue_merge_i64v(Nid, Hit, Par, N, Merges),
                    xao_rebuild_scan_flat(al_cdr(Keys), Oldhc, Par, N, Newhc2, Nmerges, Nred);
                    false -> Nred_1 = case al_truthy(al_vec_get_or(Red, Nid, nil)) of
                        true -> pvec_set(Red, Hit, true);
                        false -> Red
                    end,
                    Nmerges_1 = xao_maybe_queue_merge_i64v(Hit, Nid, Par, N, Merges),
                    xao_rebuild_scan_flat(al_cdr(Keys), Oldhc, Par, N, Newhc, Nmerges_1, Nred_1)
                end
            end
    end.

%% Rebuild dense class buckets in place on `!vec` and operator buckets in `!map` from canonical keys.
% local
% !unique: ClsV: !vec
% &borrow: Par: &i64-vec
% -spec xao_build_classes_flat(list(any()), xao_hcons_map(), list(integer()), list(), xao_uniq_opnids_map(), integer()) -> {list(xao_int_list()), xao_opnids_map()}.
xao_build_classes_flat(Keys, Hc, Par, ClsV, Opnids, N) ->
    case (Keys =:= nil orelse Keys =:= []) of
        true -> {values, xao_vec_to_pv(ClsV, 0, N, pvec_empty()), Opnids};
        false ->
            K = al_car(Keys),
            Nid = maps:get(K, Hc, nil),
            Cid = al_at(Par, Nid),
            OldC = al_at(ClsV, Cid),
            Ncls = vec_set(ClsV, Cid, al_cons(Nid, OldC)),
            Nop = case (al_car(K) =:= app) of
                true -> xao_add_opnid_lin(al_car(al_cdr(K)), Nid, Opnids);
                false -> Opnids
            end,
            xao_build_classes_flat(al_cdr(Keys), Hc, Par, Ncls, Nop, N)
    end.

%% Run the full congruence-closure rebuild fixed point in place on flat `!i64-vec` parent and rank arrays.
% local
% !unique: Upar: !i64-vec, Urk: !i64-vec
% -spec xao_rebuild_iter(list({integer(), integer()}), xao_hcons_map(), list(list()), list(boolean()), list(integer()), list(integer()), integer(), list(list()), integer()) -> list().
xao_rebuild_iter(Merges, Hc, Pedges, Red, Upar, Urk, N, Raw, Next) ->
    case (not (Merges =:= nil orelse Merges =:= [])) of
        true ->
            Mp = al_car(Merges),
            U = al_car(Mp),
            V = al_cdr(Mp),
            R1 = xao_uf_find_i64v(U, Upar, N),
            R2 = xao_uf_find_i64v(V, Upar, N),
            case (R1 =:= R2) of
                true -> xao_rebuild_iter(al_cdr(Merges), Hc, Pedges, Red, Upar, Urk, N, Raw, Next);
                false ->
                    K1 = al_at(Urk, R1),
                    K2 = al_at(Urk, R2),
                    Nr = case (R1 < R2) of
                        true -> R1;
                        false -> R2
                    end,
                    Ch = case (Nr =:= R1) of
                        true -> R2;
                        false -> R1
                    end,
                    Upar1 = i64_vec_set(Upar, Ch, Nr),
                    Upar2 = xao_uf_compress_i64v(U, Nr, Upar1),
                    Upar3 = xao_uf_compress_i64v(V, Nr, Upar2),
                    Urk1 = case (K1 =:= K2) of
                        true -> i64_vec_set(Urk, Nr, al_wrap((K1 + 1)));
                        false -> Urk
                    end,
                    xao_rebuild_iter(
                        al_cdr(Merges),
                        Hc,
                        al_cons(al_vec([U, V, cong, nil, nil]), Pedges),
                        Red,
                        Upar3,
                        Urk1,
                        N,
                        Raw,
                        Next
                    )
            end;
        false ->
            {values, Newhc, Nmerges, Nred} = xao_rebuild_scan_flat(maps:keys(Hc), Hc, Upar, N, #{}, nil, Red),
            case (not (Nmerges =:= nil orelse Nmerges =:= [])) of
                true -> xao_rebuild_iter(Nmerges, Newhc, Pedges, Nred, Upar, Urk, N, Raw, Next);
                false ->
                    Fpar = xao_flatten_uf_i64v(0, N, Upar),
                    Frk = xao_reset_rank_i64v(0, N, Fpar, Urk),
                    PvPar = xao_i64v_to_pv(Fpar, 0, N, pvec_empty()),
                    PvRk = xao_i64v_to_pv(Frk, 0, N, pvec_empty()),
                    {values, Ncls, Nop} = xao_build_classes_flat(maps:keys(Newhc), Newhc, Fpar, al_vec(lists:duplicate(N, nil)), #{}, N),
                    al_vec([Next, PvPar, Raw, Newhc, Ncls, Pedges, Nred, Nop, PvRk])
            end
    end.

%% Restore e-graph hash-cons and congruence invariants iteratively until no new merges occur.
% -spec xao_rebuild(list()) -> list().
xao_rebuild(Eg) ->
    Next = al_at(Eg, 0),
    ParPv = al_at(Eg, 1),
    RkPv = al_at(Eg, 8),
    N = al_len(ParPv),
    Upar = xao_pv_to_i64v(ParPv, 0, N, al_vec(lists:duplicate(N, 0))),
    Urk = xao_pv_to_i64v(RkPv, 0, N, al_vec(lists:duplicate(N, 0))),
    xao_rebuild_iter(nil, al_at(Eg, 3), al_at(Eg, 5), al_at(Eg, 6), Upar, Urk, N, al_at(Eg, 2), Next).

%% E-matching (op-indexed via HAMT op-nids!)
%% Bind or unify a pattern variable against an e-class ID during e-matching.
% -spec xao_ematch_pvar(atom(), integer(), xao_sym_int_map()) -> list(xao_sym_int_map()).
xao_ematch_pvar(V, Cid, Env) ->
    Hit = maps:get(V, Env, nil),
    case (Hit =:= nil orelse Hit =:= []) of
        true -> [al_put(Env, V, Cid)];
        false -> case (Hit =:= Cid) of
            true -> [Env];
            false -> nil
        end
    end.

%% Match a literal leaf pattern against an e-class via hash-cons lookup.
% -spec xao_ematch_plit(any(), integer(), xao_sym_int_map(), list()) -> list(xao_sym_int_map()).
xao_ematch_plit(Val, Cid, Env, Eg) ->
    Hit = al_map_get_or(xao_eg_hcons(Eg), al_cons(leaf, Val), -1),
    case (Hit < 0) of
        true -> nil;
        false -> case (xao_find(Hit, xao_eg_uf(Eg)) =:= Cid) of
            true -> [Env];
            false -> nil
        end
    end.

%% Extend a list of partial match environments against one argument pattern and child e-class.
% -spec xao_ematch_arg_envs(any(), integer(), list(xao_sym_int_map()), list(), list(xao_sym_int_map())) -> list(xao_sym_int_map()).
xao_ematch_arg_envs(Pat, Cid, Envs, Eg, Acc) ->
    case (Envs =:= nil orelse Envs =:= []) of
        true -> Acc;
        false ->
            Hits = xao_ematch_pat(Pat, Cid, al_car(Envs), Eg),
            xao_ematch_arg_envs(Pat, Cid, al_cdr(Envs), Eg, xao_rev_append(Hits, Acc))
    end.

%% E-match a sequence of argument patterns against an e-node's child e-classes.
% -spec xao_ematch_args(list(any()), xao_int_list(), list(xao_sym_int_map()), list()) -> list(xao_sym_int_map()).
xao_ematch_args(Pats, Cids, Envs, Eg) ->
    case ((Pats =:= nil orelse Pats =:= []) andalso (Cids =:= nil orelse Cids =:= [])) of
        true -> Envs;
        false -> case ((Pats =:= nil orelse Pats =:= []) orelse
            (Cids =:= nil orelse Cids =:= []) orelse
            (Envs =:= nil orelse Envs =:= [])) of
            true -> nil;
            false -> case al_null(al_cdr(Envs)) of
                true -> Pat = al_car(Pats),
                Tag = al_car(Pat),
                Env = al_car(Envs),
                Uf = xao_eg_uf(Eg),
                Rc = xao_find(al_car(Cids), Uf),
                case (Tag =:= pvar) of
                    true -> V = al_cdr(Pat),
                    Hit = maps:get(V, Env, nil),
                    case (Hit =:= nil orelse Hit =:= []) of
                        true -> xao_ematch_args(al_cdr(Pats), al_cdr(Cids), [al_put(Env, V, Rc)], Eg);
                        false -> case (Hit =:= Rc) of
                            true -> xao_ematch_args(al_cdr(Pats), al_cdr(Cids), Envs, Eg);
                            false -> nil
                        end
                    end;
                    false -> case (Tag =:= plit) of
                        true -> Hit_1 = al_map_get_or(xao_eg_hcons(Eg), al_cons(leaf, al_cdr(Pat)), -1),
                        case ((Hit_1 >= 0) andalso (xao_find(Hit_1, Uf) =:= Rc)) of
                            true -> xao_ematch_args(al_cdr(Pats), al_cdr(Cids), Envs, Eg);
                            false -> nil
                        end;
                        false -> Nenvs = xao_ematch_pat(Pat, Rc, Env, Eg),
                        xao_ematch_args(al_cdr(Pats), al_cdr(Cids), Nenvs, Eg)
                    end
                end;
                false -> Rc_1 = xao_find(al_car(Cids), xao_eg_uf(Eg)),
                Nenvs_1 = xao_ematch_arg_envs(al_car(Pats), Rc_1, Envs, Eg, nil),
                xao_ematch_args(al_cdr(Pats), al_cdr(Cids), Nenvs_1, Eg)
            end
        end
    end.

%% Scan member e-nodes of an e-class matching a nested operator application pattern.
% -spec xao_ematch_app_nids(atom(), list(any()), integer(), xao_int_list(), xao_sym_int_map(), list(), list(xao_sym_int_map())) -> list(xao_sym_int_map()).
xao_ematch_app_nids(Op, Pargs, Parglen, Nids, Env, Eg, Acc) ->
    case (Nids =:= nil orelse Nids =:= []) of
        true -> Acc;
        false ->
            Nid = al_car(Nids),
            Enode = xao_nd_enode(al_at(xao_eg_raw_pv(Eg), Nid)),
            case ((al_car(Enode) =:= app) andalso
                (al_nth(1, Enode) =:= Op) andalso
                al_truthy(xao_list_len_eq_fast(al_nth(2, Enode), Parglen))) of
                true ->
                    Hits = xao_ematch_args(Pargs, al_nth(2, Enode), [Env], Eg),
                    xao_ematch_app_nids(Op, Pargs, Parglen, al_cdr(Nids), Env, Eg, xao_rev_append(Hits, Acc));
                false -> xao_ematch_app_nids(Op, Pargs, Parglen, al_cdr(Nids), Env, Eg, Acc)
            end
    end.

%% E-match a compiled pattern node against an e-class, returning all consistent variable bindings.
% -spec xao_ematch_pat(any(), integer(), xao_sym_int_map(), list()) -> list(xao_sym_int_map()).
xao_ematch_pat(Pat, Cid, Env, Eg) ->
    Tag = al_car(Pat),
    case (Tag =:= pvar) of
        true -> xao_ematch_pvar(al_cdr(Pat), Cid, Env);
        false -> case (Tag =:= plit) of
            true -> xao_ematch_plit(al_cdr(Pat), Cid, Env, Eg);
            false -> case (Tag =:= papp) of
                true -> Op = al_car(al_cdr(Pat)),
                Pargs = al_car(al_cdr(al_cdr(Pat))),
                Nids = al_vec_get_or(xao_eg_cls_pv(Eg), Cid, nil),
                case (Nids =:= nil orelse Nids =:= []) of
                    true -> nil;
                    false -> xao_ematch_app_nids(Op, Pargs, xao_proper_list_len(Pargs), Nids, Env, Eg, nil)
                end;
                false -> nil
            end
        end
    end.

%% Look up existing canonical e-class IDs for every argument of a candidate RHS pattern.
% -spec xao_rhs_resolve_args(list(any()), xao_sym_int_map(), list(), xao_int_list()) -> {boolean(), xao_int_list()}.
xao_rhs_resolve_args(Pats, Env, Eg, Acc) ->
    case (Pats =:= nil orelse Pats =:= []) of
        true -> al_cons(true, lists:reverse(Acc));
        false ->
            Rc = xao_rhs_resolve(al_car(Pats), Env, Eg),
            case (Rc =:= nil orelse Rc =:= []) of
                true -> [nil];
                false -> xao_rhs_resolve_args(al_cdr(Pats), Env, Eg, al_cons(Rc, Acc))
            end
    end.

%% Check whether a matched rewrite's RHS already exists in the e-graph so redundant matches are skipped.
% -spec xao_rhs_resolve(any(), xao_sym_int_map(), list()) -> any().
xao_rhs_resolve(Repl, Env, Eg) ->
    Tag = al_car(Repl),
    case (Tag =:= pvar) of
        true -> C = al_map_get_or(Env, al_cdr(Repl), -1),
        case (C < 0) of
            true -> nil;
            false -> xao_find(C, xao_eg_uf(Eg))
        end;
        false -> case (Tag =:= plit) of
            true -> Hit = al_map_get_or(xao_eg_hcons(Eg), al_cons(leaf, al_cdr(Repl)), -1),
            case (Hit < 0) of
                true -> nil;
                false -> xao_find(Hit, xao_eg_uf(Eg))
            end;
            false -> case (Tag =:= papp) of
                true -> Ra = xao_rhs_resolve_args(al_nth(2, Repl), Env, Eg, nil),
                case al_null(al_car(Ra)) of
                    true -> nil;
                    false ->
                        Hit_1 = al_map_get_or(xao_eg_hcons(Eg), [app, al_nth(1, Repl), al_cdr(Ra)], -1),
                        case (Hit_1 < 0) of
                            true -> nil;
                            false -> xao_find(Hit_1, xao_eg_uf(Eg))
                        end
                end;
                false -> nil
            end
        end
    end.

%% Match record: (vec cid env pat repl rname dir is-bidi pure-vars int-reqs)
xao_queue_envs(Envs, Cid, Pat, Repl, Rname, Dir, IsBidi, PureVars, Reqs, Eg, Acc) ->
    case (Envs =:= nil orelse Envs =:= []) of
        true -> Acc;
        false ->
            Env = al_car(Envs),
            Rcid = xao_rhs_resolve(Repl, Env, Eg),
            case ((not (Rcid =:= nil orelse Rcid =:= [])) andalso (Rcid =:= Cid)) of
                true -> xao_queue_envs(al_cdr(Envs), Cid, Pat, Repl, Rname, Dir, IsBidi, PureVars, Reqs, Eg, Acc);
                false ->
                    M = al_vec([Cid, Env, Pat, Repl, Rname, Dir, IsBidi, PureVars, Reqs]),
                    xao_queue_envs(
                        al_cdr(Envs),
                        Cid,
                        Pat,
                        Repl,
                        Rname,
                        Dir,
                        IsBidi,
                        PureVars,
                        Reqs,
                        Eg,
                        al_cons(M, Acc)
                    )
            end
    end.

%% Run e-matching from every op-indexed root e-node matching a law's top-level operator.
xao_ematch_root_nids(Nids, Pargs, Parglen, Pat, Repl, Rname, Dir, IsBidi, PureVars, Reqs, EmptyEnv, Eg, Acc) ->
    case (Nids =:= nil orelse Nids =:= []) of
        true -> Acc;
        false ->
            Nid = al_car(Nids),
            Enode = xao_nd_enode(al_at(xao_eg_raw_pv(Eg), Nid)),
            Args = al_car(al_cdr(al_cdr(Enode))),
            case al_truthy(xao_list_len_eq_fast(Args, Parglen)) of
                true ->
                    Cid = xao_find(Nid, xao_eg_uf(Eg)),
                    Envs = xao_ematch_args(Pargs, Args, [EmptyEnv], Eg),
                    Nacc = xao_queue_envs(Envs, Cid, Pat, Repl, Rname, Dir, IsBidi, PureVars, Reqs, Eg, Acc),
                    xao_ematch_root_nids(
                        al_cdr(Nids),
                        Pargs,
                        Parglen,
                        Pat,
                        Repl,
                        Rname,
                        Dir,
                        IsBidi,
                        PureVars,
                        Reqs,
                        EmptyEnv,
                        Eg,
                        Nacc
                    );
                false ->
                    xao_ematch_root_nids(
                        al_cdr(Nids),
                        Pargs,
                        Parglen,
                        Pat,
                        Repl,
                        Rname,
                        Dir,
                        IsBidi,
                        PureVars,
                        Reqs,
                        EmptyEnv,
                        Eg,
                        Acc
                    )
            end
    end.

%% Collect non-redundant matches, skipping unavailable heads or literals before scanning e-classes.
% -spec xao_ematch_rule_dir(list(), xao_sym_int_map(), list(), xao_shadow_set()) -> list(list()).
xao_ematch_rule_dir(Dr, EmptyEnv, Eg, Shadow) ->
    Pat = al_at(Dr, 2),
    Tag = al_car(Pat),
    Hc = xao_eg_hcons(Eg),
    Repl = al_at(Dr, 3),
    case (Tag =:= papp) of
        true -> Nids = maps:get(al_car(al_cdr(Pat)), xao_eg_opnids(Eg), nil),
        case ((Nids =:= nil orelse Nids =:= []) orelse
            (not al_truthy(xao_all_match_literals_p(al_at(Dr, 10), Hc))) orelse
            (not al_truthy(xao_match_heads_present_p(al_at(Dr, 11), xao_eg_opnids(Eg)))) orelse
            al_truthy(xao_pat_uses_shadow_p(Pat, Shadow)) orelse
            al_truthy(xao_pat_uses_shadow_p(Repl, Shadow))) of
            true -> nil;
            false ->
                xao_ematch_root_nids(
                    Nids,
                    al_car(al_cdr(al_cdr(Pat))),
                    al_at(Dr, 9),
                    Pat,
                    Repl,
                    al_at(Dr, 4),
                    al_at(Dr, 5),
                    al_at(Dr, 6),
                    al_at(Dr, 7),
                    al_at(Dr, 8),
                    EmptyEnv,
                    Eg,
                    nil
                )
        end;
        false -> case (Tag =:= plit) of
            true -> Hit = maps:get(al_cons(leaf, al_cdr(Pat)), Hc, nil),
            case ((Hit =:= nil orelse Hit =:= []) orelse
                al_truthy(xao_pat_uses_shadow_p(Pat, Shadow)) orelse
                al_truthy(xao_pat_uses_shadow_p(Repl, Shadow))) of
                true -> nil;
                false ->
                    Cid = xao_find(Hit, xao_eg_uf(Eg)),
                    xao_queue_envs(
                        [EmptyEnv],
                        Cid,
                        Pat,
                        Repl,
                        al_at(Dr, 4),
                        al_at(Dr, 5),
                        al_at(Dr, 6),
                        al_at(Dr, 7),
                        al_at(Dr, 8),
                        Eg,
                        nil
                    )
            end;
            false -> nil
        end
    end.

%% Detect symmetric binary commutativity laws (op x y) <-> (op y x) to avoid redundant backward matching.
% -spec xao_comm_swap_p(any(), any()) -> boolean().
xao_comm_swap_p(Lhs, Rhs) ->
    case (not ((al_car(Lhs) =:= papp) andalso
        (al_car(Rhs) =:= papp) andalso
        (al_nth(1, Lhs) =:= al_nth(1, Rhs)))) of
        true -> nil;
        false ->
            La = al_nth(2, Lhs),
            Ra = al_nth(2, Rhs),
            case al_truthy(xao_list_len_eq_fast(La, 2)) of
                true ->
                    case al_truthy(xao_list_len_eq_fast(Ra, 2)) of
                        true ->
                            ((al_car(al_nth(0, La)) =:= pvar) andalso
                                (al_car(al_nth(1, La)) =:= pvar) andalso
                                (al_nth(0, La) =:= al_nth(1, Ra)) andalso
                                (al_nth(1, La) =:= al_nth(0, Ra)));
                        false -> nil
                    end;
                false -> nil
            end
    end.

%% Pre-indexed law bundle (vec 'law-idx op-rules lit-rules rel-ops law-map empty-map):
%% eliminates O(|laws|) scans per saturation iteration while preserving exact rule order.
% -spec xao_rule_tier(boolean(), integer(), integer()) -> integer().
xao_rule_tier(IsBidi, Lsz, Rsz) ->
    case (not al_truthy(IsBidi)) of
        true -> 1;
        false -> case (Rsz =< Lsz) of
            true -> 2;
            false -> 3
        end
    end.

%% Record cheap atomic literal keys that must exist before an application pattern can match.
%% Leave compound literals to the matcher so a precheck cannot force a deep structural lookup.
% -spec xao_dir_literal_keys(list(any()), list(any())) -> list(any()).
xao_dir_literal_keys(Pats, Acc) ->
    case (Pats =:= nil orelse Pats =:= []) of
        true -> Acc;
        false ->
            P = al_car(Pats),
            case al_car(P) of
                plit -> V = al_cdr(P),
                xao_dir_literal_keys(
                    al_cdr(Pats),
                    case (is_atom(V) orelse is_number(V) orelse (V =:= nil orelse V =:= []) orelse (V =:= true)) of
                        true -> al_cons(al_cons(leaf, V), Acc);
                        false -> Acc
                    end
                );
                papp -> xao_dir_literal_keys(al_cdr(Pats), xao_dir_literal_keys(al_car(al_cdr(al_cdr(P))), Acc));
                _ -> xao_dir_literal_keys(al_cdr(Pats), Acc)
            end
    end.

%% A missing literal prevents all matches; present literals still need the normal class and shadow checks.
% -spec xao_all_match_literals_p(list(any()), xao_hcons_map()) -> boolean().
xao_all_match_literals_p(Keys, Hc) ->
    case (Keys =:= nil orelse Keys =:= []) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case maps:is_key(al_car(Keys), Hc) of
                true ->
                    xao_all_match_literals_p(al_cdr(Keys), Hc);
                false -> nil
            end
    end.

%% Record operators required by nested application patterns, not heads from the replacement.
% local
% -spec xao_dir_match_heads(list(any()), xao_sym_list()) -> xao_sym_list().
xao_dir_match_heads(Pats, Acc) ->
    case (Pats =:= nil orelse Pats =:= []) of
        true -> Acc;
        false ->
            P = al_car(Pats),
            case (al_car(P) =:= papp) of
                true ->
                    xao_dir_match_heads(
                        al_cdr(Pats),
                        xao_dir_match_heads(al_car(al_cdr(al_cdr(P))), al_cons(al_car(al_cdr(P)), Acc))
                    );
                false -> xao_dir_match_heads(al_cdr(Pats), Acc)
            end
    end.

%% A nested application cannot match unless its head occurs in some canonical e-node.
% local
% -spec xao_match_heads_present_p(xao_sym_list(), xao_opnids_map()) -> boolean().
xao_match_heads_present_p(Heads, Opnids) ->
    case (Heads =:= nil orelse Heads =:= []) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case maps:is_key(al_car(Heads), Opnids) of
                true ->
                    xao_match_heads_present_p(al_cdr(Heads), Opnids);
                false -> nil
            end
    end.

%% Pack one directed rewrite rule with its precomputed arity, literal keys and nested heads.
% -spec xao_make_dir_rule(integer(), integer(), any(), any(), atom(), atom(), boolean(), xao_sym_list(), xao_req_list()) -> list().
xao_make_dir_rule(Ridx, Tier, Pat, Repl, Rname, Dir, IsBidi, PureVars, Reqs) ->
    Pargs = case (al_car(Pat) =:= papp) of
        true -> al_car(al_cdr(al_cdr(Pat)));
        false -> nil
    end,
    al_vec([
        Ridx,
        Tier,
        Pat,
        Repl,
        Rname,
        Dir,
        IsBidi,
        PureVars,
        Reqs,
        xao_proper_list_len(Pargs),
        xao_dir_literal_keys(Pargs, nil),
        xao_dir_match_heads(Pargs, nil)
    ]).

%% Insert a directed rule into the operator-keyed map (for `'papp` patterns) or literal-rule list (for `'plit` patterns) and mark its head op relevant.
% -spec xao_index_add_dr(list(), xao_op_rules_map(), list(list()), xao_sym_set()) -> {xao_op_rules_map(), list(list()), xao_sym_set()}.
xao_index_add_dr(Dr, OpRules, LitRules, RelOps) ->
    Pat = al_at(Dr, 2),
    Tag = al_car(Pat),
    case (Tag =:= papp) of
        true -> Op = al_nth(1, Pat),
        Old = al_map_get_or(OpRules, Op, nil),
        {values, al_put(OpRules, Op, al_cons(Dr, Old)), LitRules, al_put(RelOps, Op, true)};
        false -> case (Tag =:= plit) of
            true -> {values, OpRules, al_cons(Dr, LitRules), RelOps};
            false -> {values, OpRules, LitRules, RelOps}
        end
    end.

%% Reverse every bucket list in `src` into `dst` so indexed rules stay in original declaration order.
% !unique: Dst: (!map k (list v)), -> (!map k (list v))
% -spec xao_reverse_map_lists(list(K), #{K => list(V)}, #{K => list(V)}) -> #{K => list(V)}.
xao_reverse_map_lists(Ks, Src, Dst) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Dst;
        false ->
            Key = al_car(Ks),
            xao_reverse_map_lists(
                al_cdr(Ks),
                Src,
                al_put(Dst, Key, lists:reverse(al_map_get_or(Src, Key, nil)))
            )
    end.

%% Seed the relevant-operator map with the constant-foldable fixnum ops (`fx+`, `fx-`, `fx*`) so pure fixnum
%% arithmetic always enters the e-graph.
% -spec xao_add_cf_ops(xao_sym_set()) -> xao_sym_set().
xao_add_cf_ops(M) ->
    al_put(al_put(al_put(M, 'fx+', true), 'fx-', true), 'fx*', true).

%% Compile parsed laws into forward and (for non-swap bidirectional laws) backward directed rules indexed by head operator and law name.
% -spec xao_build_law_index_loop(list(list()), integer(), xao_op_rules_map(), list(list()), xao_sym_set(), xao_uniq_law_map()) -> list().
xao_build_law_index_loop(Laws, Ridx, OpRules, LitRules, RelOps, LawMap) ->
    case (Laws =:= nil orelse Laws =:= []) of
        true ->
            RevOp = xao_reverse_map_lists(maps:keys(OpRules), OpRules, #{}),
            al_vec(['law-idx', RevOp, lists:reverse(LitRules), xao_add_cf_ops(RelOps), LawMap, #{}]);
        false ->
            Law = al_car(Laws),
            Rname = xao_law_name(Law),
            IsBidi = xao_law_bidi(Law),
            Lhs = xao_law_lhs(Law),
            Rhs = xao_law_rhs(Law),
            Lsz = xao_law_lhs_sz(Law),
            Rsz = xao_law_rhs_sz(Law),
            Lm1 = al_put(LawMap, Rname, Law),
            DrFwd = xao_make_dir_rule(
                Ridx,
                xao_rule_tier(IsBidi, Lsz, Rsz),
                Lhs,
                Rhs,
                Rname,
                fwd,
                IsBidi,
                xao_law_fwd_pure(Law),
                xao_law_fwd_reqs(Law)
            ),
            {values, Or1, Lr1, Ro1} = xao_index_add_dr(DrFwd, OpRules, LitRules, RelOps),
            case (al_truthy(IsBidi) andalso (not al_truthy(xao_comm_swap_p(Lhs, Rhs)))) of
                true ->
                    DrBwd = xao_make_dir_rule(
                        al_wrap((Ridx + 1)),
                        xao_rule_tier(true, Rsz, Lsz),
                        Rhs,
                        Lhs,
                        Rname,
                        bwd,
                        true,
                        xao_law_bwd_pure(Law),
                        xao_law_bwd_reqs(Law)
                    ),
                    {values, Or2, Lr2, Ro2} = xao_index_add_dr(DrBwd, Or1, Lr1, Ro1),
                    xao_build_law_index_loop(al_cdr(Laws), al_wrap((Ridx + 2)), Or2, Lr2, Ro2, Lm1);
                false -> xao_build_law_index_loop(al_cdr(Laws), al_wrap((Ridx + 2)), Or1, Lr1, Ro1, Lm1)
            end
    end.

%% Build the `'law-idx` dispatch structure indexing all active laws by head operator, literal patterns, relevant ops, and name.
% -spec xao_build_law_index(list(list())) -> list().
xao_build_law_index(Laws) ->
    xao_build_law_index_loop(Laws, 0, #{}, nil, #{}, #{}).

%% Return `laws` unchanged if already indexed as a `'law-idx` vector, otherwise build the index on demand.
% -spec xao_ensure_law_index(any()) -> list().
xao_ensure_law_index(Laws) ->
    case ((is_tuple(Laws) andalso element(1, Laws) =:= al_vec) andalso (al_at(Laws, 0) =:= 'law-idx')) of
        true -> Laws;
        false -> xao_build_law_index(Laws)
    end.

%% Merge two rule-index-sorted directed-rule lists while preserving deterministic declaration order across operators.
% -spec xao_merge_two_dr(list(list()), list(list()), list(list())) -> list(list()).
xao_merge_two_dr(A, B, Acc) ->
    case (A =:= nil orelse A =:= []) of
        true -> xao_rev_append(Acc, B);
        false -> case (B =:= nil orelse B =:= []) of
            true -> xao_rev_append(Acc, A);
            false -> case (al_at(al_car(A), 0) < al_at(al_car(B), 0)) of
                true -> xao_merge_two_dr(al_cdr(A), B, al_cons(al_car(A), Acc));
                false -> xao_merge_two_dr(A, al_cdr(B), al_cons(al_car(B), Acc))
            end
        end
    end.

%% K-way fold that merges active per-operator directed-rule lists into one index-ordered stream.
% -spec xao_merge_dr_lists(list(list(list())), list(list())) -> list(list()).
xao_merge_dr_lists(Lists, Acc) ->
    case (Lists =:= nil orelse Lists =:= []) of
        true -> Acc;
        false -> xao_merge_dr_lists(al_cdr(Lists), xao_merge_two_dr(Acc, al_car(Lists), nil))
    end.

%% Gather directed-rule buckets for unshadowed operators actually present in the current e-graph.
% -spec xao_collect_active_dr_lists(xao_sym_list(), xao_op_rules_map(), xao_shadow_set(), list(list(list()))) -> list(list(list())).
xao_collect_active_dr_lists(Ops, OpRules, Shadow, Acc) ->
    case (Ops =:= nil orelse Ops =:= []) of
        true -> Acc;
        false ->
            Op = al_car(Ops),
            case maps:is_key(Op, Shadow) of
                true -> xao_collect_active_dr_lists(al_cdr(Ops), OpRules, Shadow, Acc);
                false ->
                    Rs = al_map_get_or(OpRules, Op, nil),
                    case (Rs =:= nil orelse Rs =:= []) of
                        true -> xao_collect_active_dr_lists(al_cdr(Ops), OpRules, Shadow, Acc);
                        false -> xao_collect_active_dr_lists(al_cdr(Ops), OpRules, Shadow, al_cons(Rs, Acc))
                    end
            end
    end.

%% Run e-matching over the active directed rules and bucket hits into shrinking (tier 1), neutral (tier 2), and expanding (tier 3) priority queues.
xao_match_active_drs(Drs, EmptyEnv, Eg, Shadow, T1, T2, T3) ->
    case (Drs =:= nil orelse Drs =:= []) of
        true ->
            case ((T1 =:= nil orelse T1 =:= []) andalso
                (T2 =:= nil orelse T2 =:= []) andalso
                (T3 =:= nil orelse T3 =:= [])) of
                true -> nil;
                false -> xao_rev_append(T1, xao_rev_append(T2, lists:reverse(T3)))
            end;
        false ->
            Dr = al_car(Drs),
            Tier = al_at(Dr, 1),
            Hits = xao_ematch_rule_dir(Dr, EmptyEnv, Eg, Shadow),
            case (Hits =:= nil orelse Hits =:= []) of
                true -> xao_match_active_drs(al_cdr(Drs), EmptyEnv, Eg, Shadow, T1, T2, T3);
                false -> case (Tier =:= 1) of
                    true -> xao_match_active_drs(al_cdr(Drs), EmptyEnv, Eg, Shadow, xao_rev_append(Hits, T1), T2, T3);
                    false -> case (Tier =:= 2) of
                        true -> xao_match_active_drs(al_cdr(Drs), EmptyEnv, Eg, Shadow, T1, xao_rev_append(Hits, T2), T3);
                        false -> xao_match_active_drs(al_cdr(Drs), EmptyEnv, Eg, Shadow, T1, T2, xao_rev_append(Hits, T3))
                    end
                end
            end
    end.

%% Collect all tiered e-graph rewrite matches for the current iteration using only literal rules and unshadowed operators present in `eg`.
xao_collect_matches_indexed(LawIdx, Eg, Shadow) ->
    OpRules = al_at(LawIdx, 1),
    LitRules = al_at(LawIdx, 2),
    EmptyEnv = al_at(LawIdx, 5),
    Rlists0 = case (LitRules =:= nil orelse LitRules =:= []) of
        true -> nil;
        false -> [LitRules]
    end,
    Rlists = xao_collect_active_dr_lists(maps:keys(xao_eg_opnids(Eg)), OpRules, Shadow, Rlists0),
    case (Rlists =:= nil orelse Rlists =:= []) of
        true -> nil;
        false -> case al_null(al_cdr(Rlists)) of
            true -> xao_match_active_drs(al_car(Rlists), EmptyEnv, Eg, Shadow, nil, nil, nil);
            false -> Merged = xao_merge_dr_lists(al_cdr(Rlists), al_car(Rlists)),
            xao_match_active_drs(Merged, EmptyEnv, Eg, Shadow, nil, nil, nil)
        end
    end.

%% Concretize matched env vars -> smallest AST-size nid in each e-class
xao_nd_size_eval(Nd) ->
    Sz = xao_nd_size(Nd),
    case (Sz >= 0) of
        true -> Sz;
        false -> xao_ast_size(xao_nd_expr(Nd))
    end.

%% Select the smallest AST-size concrete node ID in an e-class (breaking ties by lower ID).
% -spec xao_scan_min_nid(xao_int_list(), integer(), integer(), list(list())) -> integer().
xao_scan_min_nid(Nids, Bnid, Bsz, RawPv) ->
    case (Nids =:= nil orelse Nids =:= []) of
        true -> Bnid;
        false ->
            N = al_car(Nids),
            Sz = xao_nd_size_eval(al_at(RawPv, N)),
            case ((Sz < Bsz) orelse ((Sz =:= Bsz) andalso (N < Bnid))) of
                true -> xao_scan_min_nid(al_cdr(Nids), N, Sz, RawPv);
                false -> xao_scan_min_nid(al_cdr(Nids), Bnid, Bsz, RawPv)
            end
    end.

%% Pick the minimal-AST concrete representative node ID from an e-class for proof-safe instantiation.
% -spec xao_pick_min_nid(integer(), list()) -> integer().
xao_pick_min_nid(Cid, Eg) ->
    Rcid = xao_find(Cid, xao_eg_uf(Eg)),
    Nids = case (Rcid < 0) of
        true -> nil;
        false -> al_vec_get_or(xao_eg_cls_pv(Eg), Rcid, nil)
    end,
    case (Nids =:= nil orelse Nids =:= []) of
        true -> Rcid;
        false -> case al_null(al_cdr(Nids)) of
            true -> al_car(Nids);
            false -> RawPv = xao_eg_raw_pv(Eg),
            N0 = al_car(Nids),
            xao_scan_min_nid(al_cdr(Nids), N0, xao_nd_size_eval(al_at(RawPv, N0)), RawPv)
        end
    end.

%% Map every matched pattern variable from its e-class ID to a minimal concrete node ID.
% -spec xao_concretize_env_loop(xao_sym_list(), xao_sym_int_map(), list(), xao_uniq_sym_int_map()) -> xao_uniq_sym_int_map().
xao_concretize_env_loop(Keys, Env, Eg, Acc) ->
    case (Keys =:= nil orelse Keys =:= []) of
        true -> Acc;
        false ->
            V = al_car(Keys),
            Cid = maps:get(V, Env, nil),
            Nid = xao_pick_min_nid(Cid, Eg),
            xao_concretize_env_loop(al_cdr(Keys), Env, Eg, al_put(Acc, V, Nid))
    end.

%% Verify cached purity of all concretized pattern variables required pure by a rewrite rule under `tctx`.
% -spec xao_check_cenv_pure_ctx(xao_sym_list(), xao_sym_int_map(), list(list()), xao_shadow_set(), any(), any()) -> boolean().
xao_check_cenv_pure_ctx(Pvars, Cenv, RawPv, Shadow, ImpureFns, Tctx) ->
    case (Pvars =:= nil orelse Pvars =:= []) of
        true -> true;
        false ->
            V = al_car(Pvars),
            Nid = al_map_get_or(Cenv, V, -1),
            case (Nid < 0) of
                true -> nil;
                false ->
                    Nd = al_at(RawPv, Nid),
                    P = xao_nd_pure(Nd),
                    case (P =:= true) of
                        true -> xao_check_cenv_pure_ctx(al_cdr(Pvars), Cenv, RawPv, Shadow, ImpureFns, Tctx);
                        false -> case ((P =:= nil orelse P =:= []) andalso (Tctx =:= nil orelse Tctx =:= [])) of
                            true -> nil;
                            false -> case al_truthy(xao_pure_expr_sh_ctx_p(xao_nd_expr(Nd), Shadow, ImpureFns, Tctx)) of
                                true -> xao_check_cenv_pure_ctx(al_cdr(Pvars), Cenv, RawPv, Shadow, ImpureFns, Tctx);
                                false -> nil
                            end
                        end
                    end
            end
    end.

%% Verify type and totality guards on the concrete expressions chosen for a matched rewrite under `tctx`.
% -spec xao_check_cenv_reqs_ctx(xao_req_list(), xao_sym_int_map(), list(list()), xao_shadow_set(), xao_sym_any_map(), any()) -> boolean().
xao_check_cenv_reqs_ctx(Reqs, Cenv, RawPv, Shadow, IntVars, Tctx) ->
    case (Reqs =:= nil orelse Reqs =:= []) of
        true -> true;
        false ->
            Rq = al_car(Reqs),
            V = al_car(Rq),
            Kind = al_cdr(Rq),
            Nid = al_map_get_or(Cenv, V, -1),
            case (Nid < 0) of
                true -> nil;
                false ->
                    Nd = al_vec_get_or(RawPv, Nid, nil),
                    case (Nd =:= nil orelse Nd =:= []) of
                        true -> nil;
                        false -> case al_truthy(xao_expr_satisfies_req_ctx_p(xao_nd_expr(Nd), Kind, Shadow, IntVars, Tctx)) of
                            true -> xao_check_cenv_reqs_ctx(al_cdr(Reqs), Cenv, RawPv, Shadow, IntVars, Tctx);
                            false -> nil
                        end
                    end
            end
    end.

%% Concrete expression of every bound law variable of a concretized e-match.
% -spec xao_cenv_exprs(any(), xao_sym_int_map(), list(list()), any()) -> any().
xao_cenv_exprs(Ks, Cenv, RawPv, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Acc;
        false ->
            Nd = al_vec_get_or(RawPv, maps:get(al_car(Ks), Cenv, nil), nil),
            xao_cenv_exprs(
                al_cdr(Ks),
                Cenv,
                RawPv,
                case (Nd =:= nil orelse Nd =:= []) of
                    true -> Acc;
                    false -> al_put(Acc, al_car(Ks), xao_nd_expr(Nd))
                end
            )
    end.

%% Return true if any concretized e-match variable maps to a potentially non-i64 expression under `shadow`, `int-vars`, and `tctx`.
% -spec xao_cenv_has_non_int_ctx_p(any(), xao_sym_int_map(), list(list()), xao_shadow_set(), xao_sym_any_map(), any()) -> boolean().
xao_cenv_has_non_int_ctx_p(Ks, Cenv, RawPv, Shadow, IntVars, Tctx) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> nil;
        false ->
            Nd = al_vec_get_or(RawPv, maps:get(al_car(Ks), Cenv, nil), nil),
            case ((not (Nd =:= nil orelse Nd =:= [])) andalso
                al_truthy(xao_expr_may_be_non_int_ctx_p(xao_nd_expr(Nd), Shadow, IntVars, Tctx))) of
                true -> true;
                false -> xao_cenv_has_non_int_ctx_p(al_cdr(Ks), Cenv, RawPv, Shadow, IntVars, Tctx)
            end
    end.

%% Return true if any concretized e-match variable mentions an `int`- or `num`-typed value under `shadow` and `tctx`.
% -spec xao_cenv_has_nonfix_typed_ctx_p(any(), xao_sym_int_map(), list(list()), xao_shadow_set(), xao_sym_any_map(), any()) -> boolean().
xao_cenv_has_nonfix_typed_ctx_p(Ks, Cenv, RawPv, Shadow, IntVars, Tctx) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> nil;
        false ->
            Nd = al_vec_get_or(RawPv, maps:get(al_car(Ks), Cenv, nil), nil),
            case ((not (Nd =:= nil orelse Nd =:= [])) andalso
                al_truthy(xao_expr_has_nonfix_typed_ctx_p(xao_nd_expr(Nd), Shadow, IntVars, Tctx))) of
                true -> true;
                false -> xao_cenv_has_nonfix_typed_ctx_p(al_cdr(Ks), Cenv, RawPv, Shadow, IntVars, Tctx)
            end
    end.

%% E-graph form of xao-law-type-ok-k-ctx-p on the match's concrete expressions under `tctx`, with the same
%% fail-closed T11 exact-int gate in front of the i64 guard.
% -spec xao_match_type_ok_ctx_p(any(), any(), xao_sym_int_map(), list(list()), xao_shadow_set(), xao_sym_any_map(), any(), any()) -> boolean().
xao_match_type_ok_ctx_p(Rname, Repl, Cenv, RawPv, Shadow, IntVars, K, Tctx) ->
    case ((not al_truthy(xao_exact_int_safe_law_p(Rname))) andalso
        al_truthy(xao_cenv_has_nonfix_typed_ctx_p(maps:keys(Cenv), Cenv, RawPv, Shadow, IntVars, Tctx))) of
        true -> nil;
        false -> case (al_truthy(xao_i64_law_p(Rname)) andalso
            al_truthy(xao_cenv_has_non_int_ctx_p(maps:keys(Cenv), Cenv, RawPv, Shadow, IntVars, Tctx))) of
            true -> nil;
            false -> case (al_truthy(xao_type_narrowing_law_p(Rname)) andalso (K =:= nil orelse K =:= [])) of
                true -> nil;
                false -> case (al_truthy(xao_type_narrowing_law_p(Rname)) orelse
                    (Rname =:= 'if-true') orelse
                    (Rname =:= 'if-false')) of
                    true -> Xenv = xao_cenv_exprs(maps:keys(Cenv), Cenv, RawPv, #{}),
                    Res = xao_subst_sexp(Repl, Xenv),
                    case al_truthy(al_car(Res)) of
                        true ->
                            xao_law_type_ok_k_ctx_p(Rname, Xenv, al_cdr(Res), Shadow, IntVars, K, Tctx);
                        false -> nil
                    end;
                    false -> true
                end
            end
        end
    end.

%% Recursively intern substituted argument patterns into the e-graph.
% -spec xao_intern_subst_list(list(any()), xao_sym_int_map(), list(), any(), xao_shadow_set(), xao_int_list()) -> {xao_int_list(), list()}.
xao_intern_subst_list(Pats, Cenv, Eg, ImpureFns, Shadow, Acc) ->
    case (Pats =:= nil orelse Pats =:= []) of
        true -> {values, lists:reverse(Acc), Eg};
        false ->
            {values, Cid, Eg1} = xao_intern_subst(al_car(Pats), Cenv, Eg, ImpureFns, Shadow),
            xao_intern_subst_list(al_cdr(Pats), Cenv, Eg1, ImpureFns, Shadow, al_cons(Cid, Acc))
    end.

%% Instantiate and intern a compiled pattern under a concrete node-ID substitution.
% -spec xao_intern_subst(any(), xao_sym_int_map(), list(), any(), xao_shadow_set()) -> {integer(), list()}.
xao_intern_subst(Pat, Cenv, Eg, ImpureFns, Shadow) ->
    Tag = al_car(Pat),
    case (Tag =:= pvar) of
        true -> {values, maps:get(al_cdr(Pat), Cenv, nil), Eg};
        false -> case (Tag =:= plit) of
            true -> xao_intern_raw(al_cons(leaf, al_cdr(Pat)), Eg, ImpureFns, Shadow);
            false -> case (Tag =:= papp) of
                true -> {values, Cids, Eg1} = xao_intern_subst_list(al_nth(2, Pat), Cenv, Eg, ImpureFns, Shadow, nil),
                xao_intern_raw([app, al_nth(1, Pat), Cids], Eg1, ImpureFns, Shadow);
                false -> {values, 0, Eg}
            end
        end
    end.

%% Tag a node's canonical hash-cons entry as reduced so extraction prefers the simplified result on cost ties.
% -spec xao_mark_reduced(integer(), list()) -> list().
xao_mark_reduced(Nid, Eg) ->
    Nd = al_at(al_at(Eg, 2), Nid),
    Cn = xao_canon_enode(xao_nd_enode(Nd), al_at(Eg, 1)),
    Target = al_map_get_or(al_at(Eg, 3), Cn, Nid),
    al_vec([
        al_at(Eg, 0),
        al_at(Eg, 1),
        al_at(Eg, 2),
        al_at(Eg, 3),
        al_at(Eg, 4),
        al_at(Eg, 5),
        pvec_set(al_at(Eg, 6), Target, true),
        al_at(Eg, 7),
        al_at(Eg, 8)
    ]).

%% Guard-check, concretize, intern, and union one e-match under the node cap and effect/alias context `tctx`.
xao_apply_one_match_ctx(M, NodeCap, Eg, ImpureFns, Shadow, IntVars, Rctx, Tctx) ->
    Hardcap = al_wrap((NodeCap * 4)),
    case ((NodeCap =< 0) orelse (xao_eg_next(Eg) >= Hardcap)) of
        true -> {values, nil, Eg};
        false ->
            Cid = xao_find(al_at(M, 0), xao_eg_uf(Eg)),
            Env = al_at(M, 1),
            Pat = al_at(M, 2),
            Repl = al_at(M, 3),
            Rname = al_at(M, 4),
            Dir = al_at(M, 5),
            IsBidi = al_at(M, 6),
            Pvars = al_at(M, 7),
            Reqs = al_at(M, 8),
            Rcid = xao_rhs_resolve(Repl, Env, Eg),
            case ((not (Rcid =:= nil orelse Rcid =:= [])) andalso (Rcid =:= Cid)) of
                true -> {values, nil, Eg};
                false -> case ((Rcid =:= nil orelse Rcid =:= []) andalso (al_len(xao_eg_hcons(Eg)) >= NodeCap)) of
                    true -> {values, nil, Eg};
                    false -> Cenv = xao_concretize_env_loop(maps:keys(Env), Env, Eg, #{}),
                    RawPv = xao_eg_raw_pv(Eg),
                    case (not (al_truthy(xao_check_cenv_pure_ctx(Pvars, Cenv, RawPv, Shadow, ImpureFns, Tctx)) andalso
                        al_truthy(xao_check_cenv_reqs_ctx(Reqs, Cenv, RawPv, Shadow, IntVars, Tctx)) andalso
                        al_truthy(xao_match_type_ok_ctx_p(
                            Rname,
                            Repl,
                            Cenv,
                            RawPv,
                            Shadow,
                            IntVars,
                            case ((not (Rctx =:= nil orelse Rctx =:= [])) andalso
                                (Cid =:= xao_find(al_car(Rctx), xao_eg_uf(Eg)))) of
                                true -> al_cdr(Rctx);
                                false -> nil
                            end,
                            Tctx
                        )))) of
                        true -> {values, nil, Eg};
                        false ->
                            {values, Nidl, Eg1} = xao_intern_subst(Pat, Cenv, Eg, ImpureFns, Shadow),
                            {values, Nidr, Eg2} = xao_intern_subst(Repl, Cenv, Eg1, ImpureFns, Shadow),
                            Eg3 = case al_truthy(IsBidi) of
                                true -> Eg2;
                                false -> xao_mark_reduced(Nidl, Eg2)
                            end,
                            Rl = xao_find(Nidl, xao_eg_uf(Eg3)),
                            Rr = xao_find(Nidr, xao_eg_uf(Eg3)),
                            case (Rl =:= Rr) of
                                true -> {values, nil, Eg3};
                                false ->
                                    Edge = al_vec([Nidl, Nidr, rule, Rname, Dir]),
                                    {values, true, xao_union_roots(Rl, Rr, Edge, Eg3)}
                            end
                    end
                end
            end
    end.

%% Apply a batch of tiered e-matches to the e-graph under `tctx` and report whether any union occurred.
xao_apply_matches_loop_ctx(Matches, NodeCap, Eg, ImpureFns, Shadow, IntVars, Rctx, Tctx, Chg) ->
    case (Matches =:= nil orelse Matches =:= []) of
        true -> {values, Chg, Eg};
        false ->
            {values, Schg, Eg1} = xao_apply_one_match_ctx(al_car(Matches), NodeCap, Eg, ImpureFns, Shadow, IntVars, Rctx, Tctx),
            xao_apply_matches_loop_ctx(
                al_cdr(Matches),
                NodeCap,
                Eg1,
                ImpureFns,
                Shadow,
                IntVars,
                Rctx,
                Tctx,
                case Chg of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> Schg end
            )
    end.

%% Safe constant folding pass inside e-graph saturation
%% Find an exact integer literal leaf node inside an e-class for constant folding.
% -spec xao_find_num_nid(xao_int_list(), list(list())) -> any().
xao_find_num_nid(Nids, RawPv) ->
    case (Nids =:= nil orelse Nids =:= []) of
        true -> nil;
        false ->
            Nid = al_car(Nids),
            Enode = xao_nd_enode(al_at(RawPv, Nid)),
            case ((al_car(Enode) =:= leaf) andalso al_truthy(xao_int_lit_p(al_cdr(Enode)))) of
                true -> Nid;
                false -> xao_find_num_nid(al_cdr(Nids), RawPv)
            end
    end.

%% Constant-fold a binary arithmetic e-node when both child classes contain exact integer literals.
% -spec xao_try_fold_nid(atom(), integer(), integer(), list(), any(), xao_shadow_set()) -> {boolean(), list()}.
xao_try_fold_nid(Op, Nid, NodeCap, Eg, ImpureFns, Shadow) ->
    xao_try_fold_nid_g(Op, Nid, NodeCap, Eg, ImpureFns, Shadow, nil).

%% Constant-fold one e-node; gen selects the generic + - * evaluator (root exception only) over the fixnum one.
% -spec xao_try_fold_nid_g(atom(), integer(), integer(), list(), any(), xao_shadow_set(), any()) -> {boolean(), list()}.
xao_try_fold_nid_g(Op, Nid, NodeCap, Eg, ImpureFns, Shadow, Gen) ->
    case ((NodeCap =< 0) orelse
        maps:is_key(Op, Shadow) orelse
        (xao_eg_next(Eg) >= al_wrap((NodeCap * 4)))) of
        true -> {values, nil, Eg};
        false ->
            RawPv = xao_eg_raw_pv(Eg),
            Enode = xao_nd_enode(al_at(RawPv, Nid)),
            Args = al_nth(2, Enode),
            case (not al_truthy(xao_list_len_eq(Args, 2))) of
                true -> {values, nil, Eg};
                false ->
                    Uf = xao_eg_uf(Eg),
                    Cls = xao_eg_cls_pv(Eg),
                    C1 = xao_find(al_nth(0, Args), Uf),
                    C2 = xao_find(al_nth(1, Args), Uf),
                    N1 = xao_find_num_nid(al_vec_get_or(Cls, C1, nil), RawPv),
                    N2 = xao_find_num_nid(al_vec_get_or(Cls, C2, nil), RawPv),
                    case ((N1 =:= nil orelse N1 =:= []) orelse (N2 =:= nil orelse N2 =:= [])) of
                        true -> {values, nil, Eg};
                        false ->
                            V1 = xao_nd_expr(al_at(RawPv, N1)),
                            V2 = xao_nd_expr(al_at(RawPv, N2)),
                            Ev = case al_truthy(Gen) of
                                true -> xao_eval_generic_fold(Op, V1, V2);
                                false -> xao_eval_const_fold(Op, V1, V2)
                            end,
                            case al_null(al_car(Ev)) of
                                true -> {values, nil, Eg};
                                false ->
                                    Res = al_cdr(Ev),
                                    Rcid = xao_find(Nid, Uf),
                                    Hit = al_map_get_or(xao_eg_hcons(Eg), al_cons(leaf, Res), -1),
                                    case ((Hit >= 0) andalso (xao_find(Hit, Uf) =:= Rcid)) of
                                        true -> {values, nil, Eg};
                                        false -> case ((Hit < 0) andalso (al_len(xao_eg_hcons(Eg)) >= NodeCap)) of
                                            true -> {values, nil, Eg};
                                            false -> {values, Nidl, Eg1} = xao_intern_raw([app, Op, [N1, N2]], Eg, ImpureFns, Shadow),
                                            {values, Nidr, Eg2} = xao_intern_raw(al_cons(leaf, Res), Eg1, ImpureFns, Shadow),
                                            Eg3 = xao_mark_reduced(Nidl, Eg2),
                                            Rl = xao_find(Nidl, xao_eg_uf(Eg3)),
                                            Rr = xao_find(Nidr, xao_eg_uf(Eg3)),
                                            case (Rl =:= Rr) of
                                                true -> {values, nil, Eg3};
                                                false ->
                                                    Edge = al_vec([Nidl, Nidr, 'const-fold', 'const-fold', fwd]),
                                                    {values, true, xao_union_roots(Rl, Rr, Edge, Eg3)}
                                            end
                                        end
                                    end
                            end
                    end
            end
    end.

%% Attempt constant folding across all e-nodes indexed under one arithmetic operator.
% -spec xao_fold_op_nids(atom(), xao_int_list(), integer(), list(), any(), xao_shadow_set(), boolean()) -> {boolean(), list()}.
xao_fold_op_nids(Op, Nids, NodeCap, Eg, ImpureFns, Shadow, Chg) ->
    case (Nids =:= nil orelse Nids =:= []) of
        true -> {values, Chg, Eg};
        false ->
            {values, Schg, Eg1} = xao_try_fold_nid(Op, al_car(Nids), NodeCap, Eg, ImpureFns, Shadow),
            xao_fold_op_nids(
                Op,
                al_cdr(Nids),
                NodeCap,
                Eg1,
                ImpureFns,
                Shadow,
                case Chg of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> Schg end
            )
    end.

%% Run constant folding across all foldable unshadowed arithmetic operators.
% -spec xao_const_fold_ops_loop(xao_sym_list(), integer(), list(), any(), xao_shadow_set(), boolean()) -> {boolean(), list()}.
xao_const_fold_ops_loop(Ops, NodeCap, Eg, ImpureFns, Shadow, Chg) ->
    case (Ops =:= nil orelse Ops =:= []) of
        true -> {values, Chg, Eg};
        false ->
            Op = al_car(Ops),
            Nids = case maps:is_key(Op, Shadow) of
                true -> nil;
                false -> al_map_get_or(xao_eg_opnids(Eg), Op, nil)
            end,
            case (Nids =:= nil orelse Nids =:= []) of
                true -> xao_const_fold_ops_loop(al_cdr(Ops), NodeCap, Eg, ImpureFns, Shadow, Chg);
                false ->
                    {values, Schg, Eg1} = xao_fold_op_nids(Op, Nids, NodeCap, Eg, ImpureFns, Shadow, nil),
                    xao_const_fold_ops_loop(
                        al_cdr(Ops),
                        NodeCap,
                        Eg1,
                        ImpureFns,
                        Shadow,
                        case Chg of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> Schg end
                    )
            end
    end.

%% Execute one saturation constant-folding pass over the fixnum ops fx+, fx- and fx* (see xao-const-fold-op-p).
% -spec xao_const_fold_pass(integer(), list(), any(), xao_shadow_set()) -> {boolean(), list()}.
xao_const_fold_pass(NodeCap, Eg, ImpureFns, Shadow) ->
    xao_const_fold_ops_loop(['fx+', 'fx-', 'fx*'], NodeCap, Eg, ImpureFns, Shadow, nil).

%% Generic + - * folding restricted to the root e-class of a def body root whose declared return class is i64.
% -spec xao_root_fold_pass(any(), integer(), list(), any(), xao_shadow_set()) -> {boolean(), list()}.
xao_root_fold_pass(Rctx, NodeCap, Eg, ImpureFns, Shadow) ->
    case ((Rctx =:= nil orelse Rctx =:= []) orelse (not (al_cdr(Rctx) =:= i64))) of
        true -> {values, nil, Eg};
        false -> xao_root_fold_ops(['+', '-', '*'], al_car(Rctx), NodeCap, Eg, ImpureFns, Shadow, nil)
    end.

%% Fold the root-class nodes of each unshadowed generic op in turn.
% -spec xao_root_fold_ops(any(), integer(), integer(), list(), any(), xao_shadow_set(), boolean()) -> {boolean(), list()}.
xao_root_fold_ops(Ops, RootNid, NodeCap, Eg, ImpureFns, Shadow, Chg) ->
    case (Ops =:= nil orelse Ops =:= []) of
        true -> {values, Chg, Eg};
        false ->
            Nids = case maps:is_key(al_car(Ops), Shadow) of
                true -> nil;
                false -> al_map_get_or(xao_eg_opnids(Eg), al_car(Ops), nil)
            end,
            {values, Schg, Eg1} = xao_root_fold_nids(al_car(Ops), Nids, RootNid, NodeCap, Eg, ImpureFns, Shadow, nil),
            xao_root_fold_ops(
                al_cdr(Ops),
                RootNid,
                NodeCap,
                Eg1,
                ImpureFns,
                Shadow,
                case Chg of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> Schg end
            )
    end.

%% Fold only those nodes of one generic op that sit in the root e-class.
% -spec xao_root_fold_nids(atom(), xao_int_list(), integer(), integer(), list(), any(), xao_shadow_set(), boolean()) -> {boolean(), list()}.
xao_root_fold_nids(Op, Nids, RootNid, NodeCap, Eg, ImpureFns, Shadow, Chg) ->
    case (Nids =:= nil orelse Nids =:= []) of
        true -> {values, Chg, Eg};
        false -> case (xao_find(al_car(Nids), xao_eg_uf(Eg)) =:= xao_find(RootNid, xao_eg_uf(Eg))) of
            true -> {values, Schg, Eg1} = xao_try_fold_nid_g(Op, al_car(Nids), NodeCap, Eg, ImpureFns, Shadow, true),
            xao_root_fold_nids(
                Op,
                al_cdr(Nids),
                RootNid,
                NodeCap,
                Eg1,
                ImpureFns,
                Shadow,
                case Chg of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> Schg end
            );
            false -> xao_root_fold_nids(Op, al_cdr(Nids), RootNid, NodeCap, Eg, ImpureFns, Shadow, Chg)
        end
    end.

%% Check if an e-class already contains an unreduced leaf node (minimum possible cost).
% -spec xao_root_const_opt_loop(xao_int_list(), list(list()), list(boolean())) -> boolean().
xao_root_const_opt_loop(Nids, RawPv, RedPv) ->
    case (Nids =:= nil orelse Nids =:= []) of
        true -> nil;
        false ->
            Nid = al_car(Nids),
            Enode = xao_nd_enode(al_at(RawPv, Nid)),
            case ((al_car(Enode) =:= leaf) andalso (not al_truthy(al_vec_get_or(RedPv, Nid, nil)))) of
                true -> true;
                false -> xao_root_const_opt_loop(al_cdr(Nids), RawPv, RedPv)
            end
    end.

%% Short-circuit saturation early once the root e-class contains an irreducible leaf.
% -spec xao_root_optimal_p(integer(), list()) -> boolean().
xao_root_optimal_p(RootNid, Eg) ->
    Rcid = xao_find(RootNid, xao_eg_uf(Eg)),
    Nids = al_vec_get_or(xao_eg_cls_pv(Eg), Rcid, nil),
    xao_root_const_opt_loop(Nids, xao_eg_raw_pv(Eg), xao_eg_red_pv(Eg)).

%% Drive equality saturation under effect/alias context `tctx` until fixed point, leaf optimality, or cap.
xao_sat_loop_ctx(Eg, RootNid, LawIdx, Iter, MaxIters, NodeCap, ImpureFns, Shadow, IntVars, Rctx, Tctx) ->
    case ((MaxIters =< 0) orelse (NodeCap =< 0) orelse (Iter >= MaxIters)) of
        true -> {values, Iter, Eg};
        false -> case al_truthy(xao_root_optimal_p(RootNid, Eg)) of
            true -> {values, Iter, Eg};
            false -> Matches = xao_collect_matches_indexed(LawIdx, Eg, Shadow),
            {values, Fchg0, Eg0} = xao_const_fold_pass(NodeCap, Eg, ImpureFns, Shadow),
            {values, Gchg, Eg1} = xao_root_fold_pass(Rctx, NodeCap, Eg0, ImpureFns, Shadow),
            {values, Mchg, Eg2} = xao_apply_matches_loop_ctx(Matches, NodeCap, Eg1, ImpureFns, Shadow, IntVars, Rctx, Tctx, nil),
            case (not (al_truthy(Fchg0) orelse al_truthy(Gchg) orelse al_truthy(Mchg))) of
                true -> {values, Iter, Eg2};
                false ->
                    Eg3 = xao_rebuild(Eg2),
                    xao_sat_loop_ctx(
                        Eg3,
                        RootNid,
                        LawIdx,
                        al_wrap((Iter + 1)),
                        MaxIters,
                        NodeCap,
                        ImpureFns,
                        Shadow,
                        IntVars,
                        Rctx,
                        Tctx
                    )
            end
        end
    end.

%% Cost model (scaled x10 so directional reduced tie-break +1 never alters real costs):
%%   leaf/constants: 10 (1)
%%   fxshl/fxshr:    10 (1)
%%   cheap ALU ops:  20 (2) (+, -, fx+, fx-, fxand, fxor, fxxor, not, car, cdr)
%%   general calls:  30 (3)
%%   expensive ops:  40 (4) (fx*, *, /, mod, fx/, fxmod, reverse, append)
xao_op_cost(Op) ->
    case Op of
        AlCase_1 when AlCase_1 =:= fxshl; AlCase_1 =:= fxshr -> 10;
        AlCase_2 when AlCase_2 =:= '+'; AlCase_2 =:= '-'; AlCase_2 =:= 'fx+'; AlCase_2 =:= 'fx-'; AlCase_2 =:= fxand; AlCase_2 =:= fxor; AlCase_2 =:= fxxor; AlCase_2 =:= 'not'; AlCase_2 =:= car; AlCase_2 =:= cdr -> 20;
        AlCase_3 when AlCase_3 =:= 'fx*'; AlCase_3 =:= '*'; AlCase_3 =:= '/'; AlCase_3 =:= mod; AlCase_3 =:= 'fx/'; AlCase_3 =:= fxmod; AlCase_3 =:= reverse; AlCase_3 =:= append -> 40;
        _ -> 30
    end.

%% Generate packed and sparse relaxation from one class/member traversal.
%% Only cost lookup and updates differ; both preserve tail calls and the node ID tie-break.
% @macro
xao_define_cost_relax(Name, CostType, Packed) ->
    Skip = [Name, 'all-ckeys', ckeys, nids, cid, 0, nil, -1, cls, costs, uf, rawtbl, red, chg, lim],
    Total = case al_truthy(Packed) of
        true -> [[cost, [at, costs, ['fx*', rc, 2]]], [sum, ['fx+', 'cur-acc', cost]]];
        false -> [[entry, [get, costs, rc]], [sum, ['if', [null, entry], -1, ['fx+', 'cur-acc', [car, entry]]]]]
    end,
    Best = case al_truthy(Packed) of
        true -> [[slot, ['fx*', cid, 2]], [cur, [at, costs, slot]], ['best-slot', ['fx+', slot, 1]]];
        false -> [[cur, [get, costs, cid]]]
    end,
    [def, Name, [['all-ckeys', 'xao-int-list'], [ckeys, 'xao-int-list'], [nids, 'xao-int-list'], [cid, i64], ['cur-nid', i64], ['cur-args', 'xao-int-list'], ['cur-acc', i64], [cls, 'xao-class-map'], [costs, CostType], [uf, 'xao-int-map'], [rawtbl, 'xao-raw-table'], [red, 'xao-int-set'], [chg, bool], [lim, i64]], '->', CostType, ['cond', [['not', [null, 'cur-args']], ['let*', ([[rc, ['xao-find', [car, 'cur-args'], uf]]] ++ Total), ['if', case al_truthy(Packed) of
    true -> ['or', ['fx<', cost, 0], ['fx<', sum, 0]];
    false -> ['fx<', sum, 0]
end, Skip, [Name, 'all-ckeys', ckeys, nids, cid, 'cur-nid', [cdr, 'cur-args'], sum, cls, costs, uf, rawtbl, red, chg, lim]]]], [['fx>=', 'cur-acc', 0], ['let*', Best, ['if', case al_truthy(Packed) of
    true ->
        [
            'or',
            ['fx<', cur, 0],
            ['fx<', 'cur-acc', cur],
            ['and', ['fx=', 'cur-acc', cur], ['fx<', 'cur-nid', [at, costs, 'best-slot']]]
        ];
    false ->
        [
            'or',
            [null, cur],
            ['fx<', 'cur-acc', [car, cur]],
            ['and', ['fx=', 'cur-acc', [car, cur]], ['fx<', 'cur-nid', [cdr, cur]]]
        ]
end, case al_truthy(Packed) of
    true -> ['let', [[[c1, '!i64-vec'], [put, costs, slot, 'cur-acc']]], [Name, 'all-ckeys', ckeys, nids, cid, 0, nil, -1, cls, [put, c1, 'best-slot', 'cur-nid'], uf, rawtbl, red, true, lim]];
    false -> [Name, 'all-ckeys', ckeys, nids, cid, 0, nil, -1, cls, [put, costs, cid, [cons, 'cur-acc', 'cur-nid']], uf, rawtbl, red, true, lim]
end, Skip]]], [['not', [null, nids]], ['let*', [[nid, [car, nids]], [enode, ['xao-nd-enode', [get, rawtbl, nid]]], [pen, ['if', [has, red, nid], 1, 0]]], ['if', [eq, [car, enode], [quote, leaf]], [Name, 'all-ckeys', ckeys, [cdr, nids], cid, nid, nil, ['fx+', 10, pen], cls, costs, uf, rawtbl, red, chg, lim], ['let', [[base, ['fx+', ['xao-op-cost', [cadr, enode]], pen]]], [Name, 'all-ckeys', ckeys, [cdr, nids], cid, nid, [car, [cddr, enode]], base, cls, costs, uf, rawtbl, red, chg, lim]]]]], [['not', [null, ckeys]], ['let', [[ncid, [car, ckeys]]], [Name, 'all-ckeys', [cdr, ckeys], [get, cls, ncid], ncid, 0, nil, -1, cls, costs, uf, rawtbl, red, chg, lim]]], [['or', [null, chg], ['fx<=', lim, 1]], costs], [true, [Name, 'all-ckeys', 'all-ckeys', nil, 0, 0, nil, -1, cls, costs, uf, rawtbl, red, nil, ['fx-', lim, 1]]]]].

%% Collect all active root class IDs from dense class-member vector `cls-v[i..n)` in descending-push (ascending) order.
% local
% -spec xao_collect_active_cids(list(), integer(), xao_int_list()) -> xao_int_list().
xao_collect_active_cids(ClsV, I, Acc) ->
    case (I < 0) of
        true -> Acc;
        false ->
            xao_collect_active_cids(
                ClsV,
                al_wrap((I - 1)),
                case al_null(al_at(ClsV, I)) of
                    true -> Acc;
                    false -> al_cons(I, Acc)
                end
            )
    end.

%% Flat-array Bellman-Ford cost relaxation over dense `cls-v`, `uf-v`, `raw-v`, `red-v`, and `!i64-vec` `costs`.
% local
% !unique: Costs: !i64-vec, -> !i64-vec
% -spec xao_cost_relax_flat(xao_int_list(), xao_int_list(), xao_int_list(), integer(), integer(), xao_int_list(), integer(), list(), list(integer()), list(integer()), integer(), list(), list(integer()), boolean(), integer()) -> list(integer()).
xao_cost_relax_flat(AllCkeys, Ckeys, Nids, Cid, CurNid, CurArgs, CurAcc, ClsV, Costs, UfV, N, RawV, RedV, Chg, Lim) ->
    case (not (CurArgs =:= nil orelse CurArgs =:= [])) of
        true -> Rc = xao_uf_find_i64v(al_car(CurArgs), UfV, N),
        Cost = al_at(Costs, al_wrap((Rc * 2))),
        Sum = al_wrap((CurAcc + Cost)),
        case ((Cost < 0) orelse (Sum < 0)) of
            true ->
                xao_cost_relax_flat(
                    AllCkeys,
                    Ckeys,
                    Nids,
                    Cid,
                    0,
                    nil,
                    -1,
                    ClsV,
                    Costs,
                    UfV,
                    N,
                    RawV,
                    RedV,
                    Chg,
                    Lim
                );
            false ->
                xao_cost_relax_flat(
                    AllCkeys,
                    Ckeys,
                    Nids,
                    Cid,
                    CurNid,
                    al_cdr(CurArgs),
                    Sum,
                    ClsV,
                    Costs,
                    UfV,
                    N,
                    RawV,
                    RedV,
                    Chg,
                    Lim
                )
        end;
        false -> case (CurAcc >= 0) of
            true -> Slot = al_wrap((Cid * 2)),
            Cur = al_at(Costs, Slot),
            BestSlot = al_wrap((Slot + 1)),
            case ((Cur < 0) orelse
                (CurAcc < Cur) orelse
                ((CurAcc =:= Cur) andalso (CurNid < al_at(Costs, BestSlot)))) of
                true ->
                    C1 = al_put(Costs, Slot, CurAcc),
                    xao_cost_relax_flat(
                        AllCkeys,
                        Ckeys,
                        Nids,
                        Cid,
                        0,
                        nil,
                        -1,
                        ClsV,
                        al_put(C1, BestSlot, CurNid),
                        UfV,
                        N,
                        RawV,
                        RedV,
                        true,
                        Lim
                    );
                false ->
                    xao_cost_relax_flat(
                        AllCkeys,
                        Ckeys,
                        Nids,
                        Cid,
                        0,
                        nil,
                        -1,
                        ClsV,
                        Costs,
                        UfV,
                        N,
                        RawV,
                        RedV,
                        Chg,
                        Lim
                    )
            end;
            false -> case (not (Nids =:= nil orelse Nids =:= [])) of
                true -> Nid = al_car(Nids),
                Enode = xao_nd_enode(al_at(RawV, Nid)),
                Pen = case (al_at(RedV, Nid) =:= 1) of
                    true -> 1;
                    false -> 0
                end,
                case (al_car(Enode) =:= leaf) of
                    true ->
                        xao_cost_relax_flat(
                            AllCkeys,
                            Ckeys,
                            al_cdr(Nids),
                            Cid,
                            Nid,
                            nil,
                            al_wrap((10 + Pen)),
                            ClsV,
                            Costs,
                            UfV,
                            N,
                            RawV,
                            RedV,
                            Chg,
                            Lim
                        );
                    false ->
                        Base = al_wrap((xao_op_cost(al_car(al_cdr(Enode))) + Pen)),
                        xao_cost_relax_flat(
                            AllCkeys,
                            Ckeys,
                            al_cdr(Nids),
                            Cid,
                            Nid,
                            al_car(al_cdr(al_cdr(Enode))),
                            Base,
                            ClsV,
                            Costs,
                            UfV,
                            N,
                            RawV,
                            RedV,
                            Chg,
                            Lim
                        )
                end;
                false -> case (not (Ckeys =:= nil orelse Ckeys =:= [])) of
                    true -> Ncid = al_car(Ckeys),
                    xao_cost_relax_flat(
                        AllCkeys,
                        al_cdr(Ckeys),
                        al_at(ClsV, Ncid),
                        Ncid,
                        0,
                        nil,
                        -1,
                        ClsV,
                        Costs,
                        UfV,
                        N,
                        RawV,
                        RedV,
                        Chg,
                        Lim
                    );
                    false -> case ((Chg =:= nil orelse Chg =:= []) orelse (Lim =< 1)) of
                        true -> Costs;
                        false -> xao_cost_relax_flat(
                            AllCkeys,
                            AllCkeys,
                            nil,
                            0,
                            0,
                            nil,
                            -1,
                            ClsV,
                            Costs,
                            UfV,
                            N,
                            RawV,
                            RedV,
                            nil,
                            al_wrap((Lim - 1))
                        )
                    end
                end
            end
        end
    end.

%% Use flat packed arrays for ordinary graphs (`<= 65536` nodes); keep the sparse fallback for huge graphs.
% -spec xao_compute_costs(list()) -> any().
xao_compute_costs(Eg) ->
    N = xao_eg_next(Eg),
    case (N > 65536) of
        true ->
            Cls = xao_eg_classes(Eg),
            Ckeys = maps:keys(Cls),
            Lim = al_wrap((al_len(Cls) + 2)),
            UfM = xao_pv_to_uf_map(al_at(Eg, 1), 0, al_len(al_at(Eg, 1)), #{}),
            Raw = xao_eg_raw(Eg),
            Red = xao_eg_reduced(Eg),
            xao_cost_relax_sparse(Ckeys, Ckeys, nil, 0, 0, nil, -1, Cls, #{}, UfM, Raw, Red, nil, Lim);
        false ->
            ParPv = al_at(Eg, 1),
            Np = al_len(ParPv),
            UfV = xao_pv_to_i64v(ParPv, 0, Np, al_vec(lists:duplicate(Np, 0))),
            RawV = xao_pv_to_vec(al_at(Eg, 2), 0, N, al_vec(lists:duplicate(N, nil))),
            ClsV = xao_pv_to_vec(al_at(Eg, 4), 0, N, al_vec(lists:duplicate(N, nil))),
            RedV = xao_pv_to_u8v(al_at(Eg, 6), 0, N, al_vec(lists:duplicate(N, 0))),
            Ckeys_1 = xao_collect_active_cids(ClsV, al_wrap((N - 1)), nil),
            Lim_1 = al_wrap((xao_proper_list_len(Ckeys_1) + 2)),
            Costs = al_vec(lists:duplicate(al_wrap((N * 2)), -1)),
            xao_cost_relax_flat(
                Ckeys_1,
                Ckeys_1,
                nil,
                0,
                0,
                nil,
                -1,
                ClsV,
                Costs,
                UfV,
                Np,
                RawV,
                RedV,
                nil,
                Lim_1
            )
    end.

%% Materialize a legacy HAMT parent map from `par-pv` solely for the `> 65536` sparse cost fallback.
% local
% -spec xao_pv_to_uf_map(list(integer()), integer(), integer(), xao_uniq_int_map()) -> xao_int_map().
xao_pv_to_uf_map(Pv, I, N, Acc) ->
    case (I >= N) of
        true -> Acc;
        false ->
            P = al_at(Pv, I),
            xao_pv_to_uf_map(
                Pv,
                al_wrap((I + 1)),
                N,
                case (P =:= I) of
                    true -> Acc;
                    false -> al_put(Acc, I, P)
                end
            )
    end.

%% Read the chosen node from either representation, or -1 when no candidate resolved.
% -spec xao_cost_best_nid(any(), integer()) -> integer().
xao_cost_best_nid(Costs, Cid) ->
    case (is_tuple(Costs) andalso element(1, Costs) =:= al_vec) of
        true ->
            Slot = al_wrap((al_wrap((Cid * 2)) + 1)),
            case (Slot < al_len(Costs)) of
                true -> al_at(Costs, Slot);
                false -> -1
            end;
        false ->
            Entry = maps:get(Cid, Costs, nil),
            case (Entry =:= nil orelse Entry =:= []) of
                true -> -1;
                false -> al_cdr(Entry)
            end
    end.

%% Cycle-safe recursive extraction (interns best concrete node into eg for explanation)
%% Recursively extract optimal concrete child node IDs for an extracted operator application.
% -spec xao_extract_args_loop(xao_int_list(), any(), list(), xao_int_set(), any(), xao_shadow_set(), xao_int_list()) -> {xao_int_list(), list()}.
xao_extract_args_loop(Args, Costs, Eg, Vis, ImpureFns, Shadow, Acc) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> {values, lists:reverse(Acc), Eg};
        false ->
            {values, Bcid, Eg1} = xao_extract_best(al_car(Args), Costs, Eg, Vis, ImpureFns, Shadow),
            xao_extract_args_loop(al_cdr(Args), Costs, Eg1, Vis, ImpureFns, Shadow, al_cons(Bcid, Acc))
    end.

%% Extract a cycle-safe minimum-cost concrete node from an e-class and intern it for proof explanation.
% -spec xao_extract_best(integer(), any(), list(), xao_int_set(), any(), xao_shadow_set()) -> {integer(), list()}.
xao_extract_best(Cid, Costs, Eg, Vis, ImpureFns, Shadow) ->
    Rcid = xao_find(Cid, xao_eg_uf(Eg)),
    Bnid = xao_cost_best_nid(Costs, Rcid),
    case ((Bnid < 0) orelse maps:is_key(Rcid, Vis)) of
        true -> {values, xao_pick_min_nid(Rcid, Eg), Eg};
        false ->
            Nd = al_vec_get_or(xao_eg_raw_pv(Eg), Bnid, nil),
            case (Nd =:= nil orelse Nd =:= []) of
                true -> {values, xao_pick_min_nid(Rcid, Eg), Eg};
                false ->
                    Enode = xao_nd_enode(Nd),
                    case (al_car(Enode) =:= leaf) of
                        true -> {values, Bnid, Eg};
                        false ->
                            Vis2 = al_put(Vis, Rcid, true),
                            {values, Bcids, Eg1} = xao_extract_args_loop(al_nth(2, Enode), Costs, Eg, Vis2, ImpureFns, Shadow, nil),
                            xao_intern_raw([app, al_nth(1, Enode), Bcids], Eg1, ImpureFns, Shadow)
                    end
            end
    end.

%% Spanning-forest proof explanation (flat vec adjacency + !u8-vec/!vec BFS + general N-ary congruence lifting)
%% Invert a rule direction ('fwd <-> 'bwd) when traversing a proof edge in reverse.
% -spec xao_flip_dir(atom()) -> atom().
xao_flip_dir(Dir) ->
    case (Dir =:= fwd) of
        true -> bwd;
        false -> fwd
    end.

%% Build an undirected flat `vec` adjacency table from all recorded rule, const-fold, and congruence proof edges.
% local
% !unique: Adj: !vec
% -spec xao_build_adj_flat(list(list()), list()) -> list().
xao_build_adj_flat(Pf, Adj) ->
    case (Pf =:= nil orelse Pf =:= []) of
        true -> Adj;
        false ->
            Edge = al_car(Pf),
            U = al_at(Edge, 0),
            V = al_at(Edge, 1),
            Adj1 = vec_set(Adj, U, al_cons(al_vec([V, true, Edge]), al_at(Adj, U))),
            Adj2 = vec_set(Adj1, V, al_cons(al_vec([U, nil, Edge]), al_at(Adj1, V))),
            xao_build_adj_flat(al_cdr(Pf), Adj2)
    end.

%% Reconstruct the shortest proof-edge path from flat BFS parent vector `par`.
% local
% &borrow: Par: &vec
% -spec xao_trace_bfs_flat(integer(), list(), list({boolean(), list()})) -> list({boolean(), list()}).
xao_trace_bfs_flat(Node, Par, Acc) ->
    Hit = al_at(Par, Node),
    case (Hit =:= nil orelse Hit =:= []) of
        true -> Acc;
        false -> xao_trace_bfs_flat(al_car(Hit), Par, al_cons(al_cdr(Hit), Acc))
    end.

%% Two-stack BFS loop over flat adjacency `adj` using `!u8-vec` `vis` and `!vec` `par`.
% local
% !unique: Vis: !u8-vec, Par: !vec
% -spec xao_bfs_step_flat(list(list()), integer(), xao_int_list(), xao_int_list(), integer(), list(), list(integer()), list()) -> list({boolean(), list()}).
xao_bfs_step_flat(Nbrs, Cur, Qfront, Qback, Dst, Adj, Vis, Par) ->
    case (not (Nbrs =:= nil orelse Nbrs =:= [])) of
        true -> Rec = al_car(Nbrs),
        Nb = al_at(Rec, 0),
        case (al_at(Vis, Nb) =:= 1) of
            true -> xao_bfs_step_flat(al_cdr(Nbrs), Cur, Qfront, Qback, Dst, Adj, Vis, Par);
            false ->
                Nvis = u8_vec_set(Vis, Nb, 1),
                Steprec = [Cur | al_cons(al_at(Rec, 1), al_at(Rec, 2))],
                Npar = vec_set(Par, Nb, Steprec),
                case (Nb =:= Dst) of
                    true -> xao_trace_bfs_flat(Dst, Npar, nil);
                    false -> xao_bfs_step_flat(al_cdr(Nbrs), Cur, Qfront, al_cons(Nb, Qback), Dst, Adj, Nvis, Npar)
                end
        end;
        false -> case (not (Qfront =:= nil orelse Qfront =:= [])) of
            true -> Ncur = al_car(Qfront),
            xao_bfs_step_flat(al_at(Adj, Ncur), Ncur, al_cdr(Qfront), Qback, Dst, Adj, Vis, Par);
            false -> case (not (Qback =:= nil orelse Qback =:= [])) of
                true -> Nf = lists:reverse(Qback),
                xao_bfs_step_flat(al_at(Adj, al_car(Nf)), al_car(Nf), al_cdr(Nf), nil, Dst, Adj, Vis, Par);
                false -> nil
            end
        end
    end.

%% Find a shortest sequence of proof edges connecting two node IDs in the flat proof forest.
% local
% -spec xao_bfs_path_flat(integer(), integer(), list(), integer()) -> list({boolean(), list()}).
xao_bfs_path_flat(Src, Dst, Adj, N) ->
    case (Src =:= Dst) of
        true -> nil;
        false ->
            V0 = u8_vec_set(al_vec(lists:duplicate(N, 0)), Src, 1),
            xao_bfs_step_flat(al_at(Adj, Src), Src, nil, nil, Dst, Adj, V0, al_vec(lists:duplicate(N, nil)))
    end.

%% Resolve a list of e-node IDs to their concrete S-expressions for congruence step lifting.
% -spec xao_exprs_of_nids(any(), list(), any()) -> any().
xao_exprs_of_nids(Nids, RawV, Acc) ->
    case (Nids =:= nil orelse Nids =:= []) of
        true -> lists:reverse(Acc);
        false -> xao_exprs_of_nids(al_cdr(Nids), RawV, al_cons(xao_nd_expr(al_at(RawV, al_car(Nids))), Acc))
    end.

%% Lift sub-expression rewrite steps into an enclosing N-ary operator application context.
xao_lift_arg_steps(Op, RevPrefix, Suffix, Steps, Acc) ->
    case (Steps =:= nil orelse Steps =:= []) of
        true -> lists:reverse(Acc);
        false ->
            St = al_car(Steps),
            Sfrom = al_nth(0, St),
            Sto = al_nth(1, St),
            Srule = al_nth(2, St),
            Sdir = al_nth(3, St),
            Nfrom = al_cons(Op, xao_rev_append(RevPrefix, al_cons(Sfrom, Suffix))),
            Nto = al_cons(Op, xao_rev_append(RevPrefix, al_cons(Sto, Suffix))),
            xao_lift_arg_steps(Op, RevPrefix, Suffix, al_cdr(Steps), al_cons([Nfrom, Nto, Srule, Sdir], Acc))
    end.

%% Lift only changed arguments, carrying a reversed output list so each lifted step is appended once.
% -spec xao_expand_cong_args(any(), any(), any(), any(), list(), list(), integer(), any(), any()) -> any().
xao_expand_cong_args(Op, ARem, BRem, RevPrefix, Adj, RawV, N, Depth, RevSteps) ->
    case ((ARem =:= nil orelse ARem =:= []) orelse (BRem =:= nil orelse BRem =:= [])) of
        true -> lists:reverse(RevSteps);
        false ->
            Ai = al_car(ARem),
            Bi = al_car(BRem),
            TailA = al_cdr(ARem),
            TailB = al_cdr(BRem),
            Sub = xao_explain_nodes(Ai, Bi, Adj, RawV, N, al_wrap((Depth - 1))),
            Next = case (Sub =:= nil orelse Sub =:= []) of
                true -> RevSteps;
                false ->
                    xao_rev_append(
                        xao_lift_arg_steps(Op, RevPrefix, xao_exprs_of_nids(TailA, RawV, nil), Sub, nil),
                        RevSteps
                    )
            end,
            Bexpr = xao_nd_expr(al_at(RawV, Bi)),
            xao_expand_cong_args(Op, TailA, TailB, al_cons(Bexpr, RevPrefix), Adj, RawV, N, Depth, Next)
    end.

%% Expand one proof-forest edge into concrete rewrite steps (direct rule/fold or congruence expansion).
% -spec xao_expand_one_edge(any(), any(), list(), list(), integer(), any()) -> any().
xao_expand_one_edge(FwdP, Edge, Adj, RawV, N, Depth) ->
    Kind = al_at(Edge, 2),
    U = al_at(Edge, 0),
    V = al_at(Edge, 1),
    case ((Kind =:= rule) orelse (Kind =:= 'const-fold')) of
        true ->
            Src = case al_truthy(FwdP) of
                true -> U;
                false -> V
            end,
            Dst = case al_truthy(FwdP) of
                true -> V;
                false -> U
            end,
            Rname = al_at(Edge, 3),
            Dir = case al_truthy(FwdP) of
                true -> al_at(Edge, 4);
                false -> xao_flip_dir(al_at(Edge, 4))
            end,
            Tu = xao_nd_expr(al_at(RawV, Src)),
            Tv = xao_nd_expr(al_at(RawV, Dst)),
            case (Tu =:= Tv) of
                true -> nil;
                false -> [[Tu, Tv, Rname, Dir]]
            end;
        false ->
            N1 = case al_truthy(FwdP) of
                true -> U;
                false -> V
            end,
            N2 = case al_truthy(FwdP) of
                true -> V;
                false -> U
            end,
            E1 = xao_nd_enode(al_at(RawV, N1)),
            E2 = xao_nd_enode(al_at(RawV, N2)),
            case ((al_car(E1) =:= app) andalso (al_car(E2) =:= app)) of
                true -> xao_expand_cong_args(al_nth(1, E1), al_nth(2, E1), al_nth(2, E2), nil, Adj, RawV, N, Depth, nil);
                false -> nil
            end
    end.

%% Flatten proof edges in order without re-copying the accumulated prefix on each edge.
% -spec xao_expand_path(any(), list(), list(), integer(), any(), any()) -> any().
xao_expand_path(Path, Adj, RawV, N, Depth, RevSteps) ->
    case (Path =:= nil orelse Path =:= []) of
        true -> lists:reverse(RevSteps);
        false ->
            Rec = al_car(Path),
            Sub = xao_expand_one_edge(al_car(Rec), al_cdr(Rec), Adj, RawV, N, Depth),
            xao_expand_path(al_cdr(Path), Adj, RawV, N, Depth, xao_rev_append(Sub, RevSteps))
    end.

%% Generate an equational rewrite step sequence between two e-node IDs up to a recursion depth cap.
% -spec xao_explain_nodes(any(), any(), list(), list(), integer(), any()) -> any().
xao_explain_nodes(U, V, Adj, RawV, N, Depth) ->
    case ((U =:= V) orelse (Depth =< 0)) of
        true -> nil;
        false ->
            Tu = xao_nd_expr(al_at(RawV, U)),
            Tv = xao_nd_expr(al_at(RawV, V)),
            case (Tu =:= Tv) of
                true -> nil;
                false ->
                    Path = xao_bfs_path_flat(U, V, Adj, N),
                    xao_expand_path(Path, Adj, RawV, N, Depth, nil)
            end
    end.

%% Record each step's destination expression mapped to its latest `(index . tail)` for O(K) cycle pruning.
% local
% -spec xao_index_step_tails(any(), integer(), any()) -> any().
xao_index_step_tails(Steps, Idx, Acc) ->
    case (Steps =:= nil orelse Steps =:= []) of
        true -> Acc;
        false ->
            St = al_car(Steps),
            xao_index_step_tails(
                al_cdr(Steps),
                al_wrap((Idx + 1)),
                al_put(Acc, al_nth(1, St), al_cons(Idx, al_cdr(Steps)))
            )
    end.

%% Single-pass O(K) loop excision jumping directly past the last step that returns to `src`.
% local
% -spec xao_prune_steps_indexed(any(), integer(), any(), any()) -> any().
xao_prune_steps_indexed(Steps, Idx, LastTail, Acc) ->
    case (Steps =:= nil orelse Steps =:= []) of
        true -> lists:reverse(Acc);
        false ->
            St = al_car(Steps),
            Hit = al_map_get_or(LastTail, al_nth(0, St), nil),
            case ((not (Hit =:= nil orelse Hit =:= [])) andalso (al_car(Hit) >= Idx)) of
                true -> xao_prune_steps_indexed(al_cdr(Hit), al_wrap((al_car(Hit) + 1)), LastTail, Acc);
                false -> xao_prune_steps_indexed(al_cdr(Steps), al_wrap((Idx + 1)), LastTail, al_cons(St, Acc))
            end
    end.

%% Excise redundant rewrite loops from a generated proof step chain in O(K) time.
xao_prune_steps(Steps, Acc) ->
    case (Steps =:= nil orelse Steps =:= []) of
        true -> lists:reverse(Acc);
        false -> xao_prune_steps_indexed(Steps, 0, xao_index_step_tails(Steps, 0, #{}), Acc)
    end.

%% Extract a pruned, shortest-path equational proof certificate between original and extracted e-nodes.
xao_explain(Src, Dst, Eg) ->
    N = xao_eg_next(Eg),
    Adj = xao_build_adj_flat(xao_eg_pedges(Eg), al_vec(lists:duplicate(N, nil))),
    RawV = xao_pv_to_vec(al_at(Eg, 2), 0, N, al_vec(lists:duplicate(N, nil))),
    Rawsteps = xao_explain_nodes(Src, Dst, Adj, RawV, N, 64),
    xao_prune_steps(Rawsteps, nil).

al_toplevel() ->
    xao_define_cost_relax('xao-cost-relax-all', '!i64-vec', true),
    xao_define_cost_relax('xao-cost-relax-sparse', 'xao-uniq-sparse-costs', nil).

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

al_vec_get_or({al_vec, L}, I, D) when is_integer(I) ->
    Len = length(L),
    K = case I < 0 of true -> Len + I; false -> I end,
    case K >= 0 andalso K < Len of
        true -> lists:nth(K + 1, L);
        false -> D
    end;
al_vec_get_or(_, _, _) -> erlang:error(badarg).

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

al_pairp([_ | _]) -> true;
al_pairp(_) -> false.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

al_vecp({al_vec, _}) -> true;
al_vecp(_) -> false.

