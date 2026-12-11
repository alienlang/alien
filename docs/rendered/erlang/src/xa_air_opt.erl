% [Alien pure view (erlang) | 140 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_air_opt_fx_wrap/1, xa_air_opt_pow2_exp_loop/3, xa_air_opt_pow2_exp/1, xa_air_opt_pow2_val/2, xa_air_opt_u64_lt/2, xa_air_opt_list_has_eq_p/2, xa_air_opt_facts_add/2, xa_air_opt_facts_merge/2, xa_air_opt_attrs_del_loop/3, xa_air_opt_attrs_set/3, xa_air_opt_attrs_del/2, xa_air_opt_fmap_empty/0, xa_air_opt_fmap_get/2, xa_air_opt_fmap_put/3, xa_air_opt_fmap_put_once/3, xa_air_opt_fmap_add/3, xa_air_opt_fmap_add_list/3, xa_air_opt_facts_inter_loop/3, xa_air_opt_fmap_inter_loop/4, xa_air_opt_lca_walk/7, xa_air_opt_fmap_inter_delta/6, xa_air_opt_join_limit/0, xa_air_opt_fmap_inter/2, xa_air_opt_pmap_empty/0, xa_air_opt_pmap_get/2, xa_air_opt_pmap_has_p/2, xa_air_opt_pmap_put/3, xa_air_opt_pmap_add/3, xa_air_opt_pmap_inter_delta/6, xa_air_opt_pmap_inter_keys/4, xa_air_opt_pmap_inter/2, xa_air_opt_subst_resolve/3, xa_air_opt_subst_blkref/2, xa_air_opt_subst_op/2, xa_air_opt_subst_ops/3, xa_air_opt_subst_facts_need_p/2, xa_air_opt_subst_facts/3, xa_air_opt_subst_inst/2, xa_air_opt_subst_insts_loop/5, xa_air_opt_subst_term/2, xa_air_opt_subst_insts_if_changed/4, xa_air_opt_subst_params_need_p/2, xa_air_opt_subst_params/2, xa_air_opt_subst_params_loop/3, xa_air_opt_apply_subst_blks/5, xa_air_copy_to_umap/3, xa_air_opt_rebuild_blks_loop/8, xa_air_opt_rebuild_fn/2, xa_air_opt_rebuild_vt_loop/6, xa_air_opt_rebuild_fn_bi/3, xa_air_opt_int_in_list_p/2, xa_air_opt_ints_to_map/2, xa_air_opt_blk_succs_args/5, xa_air_opt_blk_succs_insts/7, xa_air_opt_rpo_has_hcase_p/2, xa_air_opt_fset_rt_p/1, xa_air_opt_edge_fed_params/4, xa_air_opt_has_handler_p/3, xa_air_opt_blk_succs_2/4, xa_air_opt_blk_succs_opt/3, xa_air_opt_blk_succs_gen/3, xa_air_opt_blk_succs/2, xa_air_opt_build_rpo_num/3, xa_air_opt_rpo_rank/2, xa_air_opt_rn_get/2, xa_air_opt_rn_has/2, xa_air_opt_rn_count/1, xa_air_opt_rn_map/2, xa_air_opt_succs_at/5, xa_air_opt_dense_cap/0, xa_air_opt_rpo_dense/4, xa_air_opt_blks_rpo_opt/3, xa_air_opt_blks_rpo/2, xa_air_opt_fn_rpo/1, xa_air_opt_blks_cfg_rpo/2, xa_air_opt_pri_loop/6, xa_air_opt_blks_pri/2, xa_air_opt_fn_cfg_rpo/1, xa_air_opt_remap_rpo/3, xa_air_opt_idm_table/4, xa_air_opt_idm_init/1, xa_air_opt_prune_renum_loop/8, xa_air_opt_prune_unreachable_with_rpo/3, xa_air_opt_prune_unreachable_core/2, xa_air_opt_prune_unreachable/1, xa_air_opt_inst_eff_with_info/2, xa_air_opt_inst_eff_mask/1, xa_air_opt_protected_op_p/1, xa_air_opt_dce_pure_fast_p/1, xa_air_opt_dce_droppable_p/2, xa_air_opt_all_dsts_unused_p/2, xa_air_opt_count_uses_ops/2, xa_air_opt_inc_vars_uses/2, xa_air_opt_dec_vars_uses/2, xa_air_opt_count_uses_insts/4, xa_air_opt_count_uses_blks/4, xa_air_opt_dec_uses_ops/2, xa_air_opt_dce_filter_rev/5, xa_air_opt_dce_copy_suffix/4, xa_air_opt_dce_rev_rpo_blks/5, xa_air_opt_dce_rev_idx_blks/5, xa_air_opt_dce_loop_st/3, xa_air_opt_dce_loop/2, xa_air_opt_h_kind_to_fact/1, xa_air_opt_h_fact_tag/1, xa_air_opt_h_facts_known_tag/1, xa_air_opt_h_facts_known_kind/1, xa_air_opt_h_kind_norm/1, xa_air_opt_h_vec_subkind_p/1, xa_air_opt_h_kind_tag/1, xa_air_opt_h_known_kind_p/1, xa_air_opt_h_kind_satisfy_p/2, xa_air_opt_h_fact_satisfy_p/2, xa_air_opt_h_facts_satisfy_p/2, xa_air_opt_h_kind_disjoint_p/2, xa_air_opt_h_fact_disjoint_p/2]).
-export_type([xa_air_opt_int_list/0, xa_air_opt_str_list/0, xa_air_opt_use_map/0, xa_air_opt_str_set/0, xa_air_opt_int_set/0, xa_air_opt_str_map/0]).

%% List of integer basic-block IDs (e.g., RPO orderings and CFG successor lists).
-type xa_air_opt_int_list() :: list(integer()).

%% List of SSA variable names used across DCE and fact-propagation passes.
-type xa_air_opt_str_list() :: list(string()).

%% SSA variable live use-count map (`vname -> refcount`) for backward DCE.
-type xa_air_opt_use_map() :: #{string() => integer()}.

%% String/SSA-name membership set used by persistent-LCA join intersections.
-type xa_air_opt_str_set() :: #{string() => boolean()}.

%% Basic-block ID membership set used by RPO and CFG reachability traversals.
-type xa_air_opt_int_set() :: #{integer() => boolean()}.

%% String-to-string lookup map alias for optimizer metadata passes.
-type xa_air_opt_str_map() :: #{string() => string()}.

%% Wraps an integer modulo 2^61 into the signed 61-bit fixnum range [-2^60, 2^60-1].
%% Used by AIR-H constant folding to preserve wrapping h.fx.* arithmetic semantics.
% -spec xa_air_opt_fx_wrap(any()) -> integer().
xa_air_opt_fx_wrap(N) ->
    case al_truthy(xa_air_l_fixnum_fits(N)) of
        true -> N;
        false ->
            M = 2305843009213693952,
            R = al_mod(N, M),
            case (R >= 1152921504606846976) of
                true -> (R - M);
                false -> R
            end
    end.

%% Tail-recursive helper searching for an exact power-of-two exponent in 1..60, or -1.
% -spec xa_air_opt_pow2_exp_loop(any(), any(), integer()) -> integer().
xa_air_opt_pow2_exp_loop(N, P, K) ->
    case (K > 60) of
        true -> -1;
        false -> case (N == P) of
            true -> K;
            false -> case (N < P) of
                true -> -1;
                false -> xa_air_opt_pow2_exp_loop(N, (P * 2), al_wrap((K + 1)))
            end
        end
    end.

%% Returns the base-2 exponent for exact powers of two up to 2^60, or -1 otherwise.
%% Used by AIR-L strength reduction to lower constant l.mul into l.shl.
% -spec xa_air_opt_pow2_exp(any()) -> integer().
xa_air_opt_pow2_exp(N) ->
    case ((not is_number(N)) orelse (N < 2)) of
        true -> -1;
        false -> xa_air_opt_pow2_exp_loop(N, 2, 1)
    end.

%% Computes 2^k via tail-recursive doubling for AIR-L constant left-shift folding.
% -spec xa_air_opt_pow2_val(integer(), any()) -> any().
xa_air_opt_pow2_val(K, Acc) ->
    case (K =< 0) of
        true -> Acc;
        false -> xa_air_opt_pow2_val(al_wrap((K - 1)), (Acc * 2))
    end.

%% Unsigned 64-bit less-than comparison on signed two's-complement integers.
%% Used to constant-fold AIR-L unsigned comparisons (l.ult/l.ule/l.ugt/l.uge).
% -spec xa_air_opt_u64_lt(any(), any()) -> boolean().
xa_air_opt_u64_lt(A, B) ->
    case ((A >= 0) andalso (B < 0)) of
        true -> true;
        false -> case ((A < 0) andalso (B >= 0)) of
            true -> nil;
            false -> (A < B)
        end
    end.

%% Structural (equal) membership check over a list for fact deduplication and CFG queries.
% -spec xa_air_opt_list_has_eq_p(list(), any()) -> boolean().
xa_air_opt_list_has_eq_p(Xs, Item) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case (al_car(Xs) =:= Item) of
            true -> true;
            false -> xa_air_opt_list_has_eq_p(al_cdr(Xs), Item)
        end
    end.

%% Inserts a non-nil fact into a deduplicated fact list, leaving duplicates unchanged.
% -spec xa_air_opt_facts_add(list(), any()) -> list().
xa_air_opt_facts_add(Facts, F) ->
    case (F =:= nil orelse F =:= []) of
        true -> Facts;
        false -> case al_truthy(xa_air_opt_list_has_eq_p(Facts, F)) of
            true -> Facts;
            false -> al_cons(F, Facts)
        end
    end.

%% Unions two fact lists into a single deduplicated fact list.
% -spec xa_air_opt_facts_merge(list(), list()) -> list().
xa_air_opt_facts_merge(Base, Extra) ->
    case (Extra =:= nil orelse Extra =:= []) of
        true -> Base;
        false -> xa_air_opt_facts_merge(xa_air_opt_facts_add(Base, al_car(Extra)), al_cdr(Extra))
    end.

%% Tail-recursive filter removing attribute or fact entries matching a key (bare or pair).
% -spec xa_air_opt_attrs_del_loop(list(), string(), list()) -> list().
xa_air_opt_attrs_del_loop(Attrs, Key, Acc) ->
    case (Attrs =:= nil orelse Attrs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            It = al_car(Attrs),
            case al_truthy(case (is_list(It) andalso It =/= []) of
                true ->
                    case (al_str(al_car(It)) =:= Key) of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            case (al_len(Key) > 0) of
                                true ->
                                    case al_truthy(begin
                                        C = al_at(Key, 0),
                                        ((C =:= 40) orelse (C =:= 39))
                                    end) of
                                        true ->
                                            (al_str(It) =:= Key);
                                        false -> nil
                                    end;
                                false -> nil
                            end
                    end;
                false -> (al_str(It) =:= Key)
            end) of
                true -> xa_air_opt_attrs_del_loop(al_cdr(Attrs), Key, Acc);
                false -> xa_air_opt_attrs_del_loop(al_cdr(Attrs), Key, al_cons(It, Acc))
            end
    end.

%% Replaces or prepends a (key val) entry in an attribute list, dropping any prior binding.
% -spec xa_air_opt_attrs_set(list(), string(), any()) -> list().
xa_air_opt_attrs_set(Attrs, Key, Val) ->
    al_cons([Key, Val], xa_air_opt_attrs_del_loop(Attrs, Key, nil)).

%% Deletes all entries matching a key from an instruction or block attribute list.
% -spec xa_air_opt_attrs_del(list(), string()) -> list().
xa_air_opt_attrs_del(Attrs, Key) ->
    xa_air_opt_attrs_del_loop(Attrs, Key, nil).

%% Persistent-LCA fact-map: (vec hamt log depth)
%% log node: (vec key hamt-at-node prev-log) or nil when depth == 0.
%% Strictly monotonic updates allow O(|delta1| + |delta2|) exact join-point intersection.
% -spec xa_air_opt_fmap_empty() -> list().
xa_air_opt_fmap_empty() ->
    al_vec([#{}, nil, 0]).

%% Looks up the proven fact list recorded for an SSA value name in a fact-map.
% -spec xa_air_opt_fmap_get(list(), string()) -> list().
xa_air_opt_fmap_get(Fm, Vn) ->
    maps:get(Vn, al_at(Fm, 0), nil).

%% Stores a non-empty fact list in a fact-map while maintaining deterministic key order.
% -spec xa_air_opt_fmap_put(list(), string(), list()) -> list().
xa_air_opt_fmap_put(Fm, Vn, Flist) ->
    case (Flist =:= nil orelse Flist =:= []) of
        true -> Fm;
        false ->
            M = al_at(Fm, 0),
            Nm = al_put(M, Vn, Flist),
            Nlog = al_vec([Vn, Nm, al_at(Fm, 1)]),
            al_vec([Nm, Nlog, al_wrap((al_at(Fm, 2) + 1))])
    end.

%% Records a non-empty fact list for an SSA value only if no entry already exists.
% -spec xa_air_opt_fmap_put_once(list(), string(), list()) -> list().
xa_air_opt_fmap_put_once(Fm, Vn, Flist) ->
    case ((Flist =:= nil orelse Flist =:= []) orelse maps:is_key(Vn, al_at(Fm, 0))) of
        true -> Fm;
        false -> xa_air_opt_fmap_put(Fm, Vn, Flist)
    end.

%% Adds a single fact to an SSA value's entry in a fact-map without introducing duplicates.
% -spec xa_air_opt_fmap_add(list(), any(), any()) -> list().
xa_air_opt_fmap_add(Fm, Vn, F) ->
    case ((Vn =:= nil orelse Vn =:= []) orelse (F =:= nil orelse F =:= [])) of
        true -> Fm;
        false ->
            Cur = xa_air_opt_fmap_get(Fm, Vn),
            Nfl = xa_air_opt_facts_add(Cur, F),
            case (Nfl =:= Cur) of
                true -> Fm;
                false -> xa_air_opt_fmap_put(Fm, Vn, Nfl)
            end
    end.

%% Merges every fact from a list into an SSA value's entry in a fact-map.
% -spec xa_air_opt_fmap_add_list(list(), any(), list()) -> list().
xa_air_opt_fmap_add_list(Fm, Vn, Flist) ->
    case (Flist =:= nil orelse Flist =:= []) of
        true -> Fm;
        false -> xa_air_opt_fmap_add_list(xa_air_opt_fmap_add(Fm, Vn, al_car(Flist)), Vn, al_cdr(Flist))
    end.

%% Computes the set intersection of two fact lists for conservative CFG join-point merging.
% -spec xa_air_opt_facts_inter_loop(list(), list(), list()) -> list().
xa_air_opt_facts_inter_loop(Fl1, Fl2, Acc) ->
    case (Fl1 =:= nil orelse Fl1 =:= []) of
        true -> lists:reverse(Acc);
        false ->
            F = al_car(Fl1),
            case al_truthy(xa_air_opt_list_has_eq_p(Fl2, F)) of
                true -> xa_air_opt_facts_inter_loop(al_cdr(Fl1), Fl2, al_cons(F, Acc));
                false -> xa_air_opt_facts_inter_loop(al_cdr(Fl1), Fl2, Acc)
            end
    end.

%% Walks keys in deterministic order to intersect fact lists common to both predecessor maps.
% -spec xa_air_opt_fmap_inter_loop(xa_air_opt_str_list(), map(), map(), list()) -> list().
xa_air_opt_fmap_inter_loop(Keys, M1, M2, Acc) ->
    case (Keys =:= nil orelse Keys =:= []) of
        true -> Acc;
        false ->
            Vn = al_car(Keys),
            Fl1 = maps:get(Vn, M1, nil),
            Fl2 = maps:get(Vn, M2, nil),
            case ((Fl1 =:= nil orelse Fl1 =:= []) orelse (Fl2 =:= nil orelse Fl2 =:= [])) of
                true -> xa_air_opt_fmap_inter_loop(al_cdr(Keys), M1, M2, Acc);
                false ->
                    Common = xa_air_opt_facts_inter_loop(Fl1, Fl2, nil),
                    xa_air_opt_fmap_inter_loop(
                        al_cdr(Keys),
                        M1,
                        M2,
                        case (Common =:= nil orelse Common =:= []) of
                            true -> Acc;
                            false -> xa_air_opt_fmap_put(Acc, Vn, Common)
                        end
                    )
            end
    end.

%% Walk two persistent update logs down to their lowest common ancestor (bounded step cap), collecting `l2` keys in a
%% plain list to avoid HAMT allocations on ancestor or tiny-delta joins.
% -spec xa_air_opt_lca_walk(any(), integer(), any(), integer(), xa_air_opt_str_list(), xa_air_opt_str_list(), integer()) -> list().
xa_air_opt_lca_walk(L1, D1, L2, D2, K1s, K2s, Steps) ->
    case (L1 =:= L2) of
        true -> [true, L1, D1, K1s, K2s];
        false -> case (Steps >= 512) of
            true -> [nil, nil, 0, nil, nil];
            false -> case (D1 > D2) of
                true -> xa_air_opt_lca_walk(
                    al_at(L1, 2),
                    al_wrap((D1 - 1)),
                    L2,
                    D2,
                    al_cons(al_at(L1, 0), K1s),
                    K2s,
                    al_wrap((Steps + 1))
                );
                false -> case (D2 > D1) of
                    true -> xa_air_opt_lca_walk(
                        L1,
                        D1,
                        al_at(L2, 2),
                        al_wrap((D2 - 1)),
                        K1s,
                        al_cons(al_at(L2, 0), K2s),
                        al_wrap((Steps + 1))
                    );
                    false -> xa_air_opt_lca_walk(
                        al_at(L1, 2),
                        al_wrap((D1 - 1)),
                        al_at(L2, 2),
                        al_wrap((D2 - 1)),
                        al_cons(al_at(L1, 0), K1s),
                        al_cons(al_at(L2, 0), K2s),
                        al_wrap((Steps + 1))
                    )
                end
            end
        end
    end.

%% Linear membership test for tiny LCA delta lists (<= 4 keys), avoiding map allocation on common if/else joins.
% local
% -spec xa_air_opt_lca_mem_p(string(), any()) -> boolean().
xa_air_opt_lca_mem_p(K, Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case (al_car(Xs) =:= K) of
            true -> true;
            false -> xa_air_opt_lca_mem_p(K, al_cdr(Xs))
        end
    end.

%% Builds a `!map` membership set from `xs` in place when an LCA delta list exceeds the linear scan threshold.
% local
% !unique: Acc: !map, -> !map
% -spec xa_air_opt_lca_to_set(any(), map()) -> map().
xa_air_opt_lca_to_set(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false -> xa_air_opt_lca_to_set(al_cdr(Xs), al_put(Acc, al_car(Xs), true))
    end.

%% Returns `k2s` unchanged for <= 4 keys (linear scan), else a `!map` set for O(1) lookup.
% local
xa_air_opt_lca_k2(K2s) ->
    T1 = case (is_list(K2s) andalso K2s =/= []) of
        true -> al_cdr(K2s);
        false -> nil
    end,
    T2 = case (is_list(T1) andalso T1 =/= []) of
        true -> al_cdr(T1);
        false -> nil
    end,
    T3 = case (is_list(T2) andalso T2 =/= []) of
        true -> al_cdr(T2);
        false -> nil
    end,
    T4 = case (is_list(T3) andalso T3 =/= []) of
        true -> al_cdr(T3);
        false -> nil
    end,
    case (T4 =:= nil orelse T4 =:= []) of
        true -> K2s;
        false -> xa_air_opt_lca_to_set(K2s, #{})
    end.

%% Membership test against either a tiny delta list or a hash set produced by `xa-air-opt-lca-k2`.
% local
% -spec xa_air_opt_lca_has_p(string(), any()) -> boolean().
xa_air_opt_lca_has_p(K, K2) ->
    case is_map(K2) of
        true -> maps:is_key(K, K2);
        false -> xa_air_opt_lca_mem_p(K, K2)
    end.

%% Intersects only the delta keys modified since the LCA of two persistent fact-maps.
% !unique: Seen: !map
% -spec xa_air_opt_fmap_inter_delta(xa_air_opt_str_list(), any(), map(), map(), map(), list()) -> list().
xa_air_opt_fmap_inter_delta(K1s, K2, Seen, M1, M2, Acc) ->
    case (K1s =:= nil orelse K1s =:= []) of
        true -> Acc;
        false ->
            Vn = al_car(K1s),
            case ((not al_truthy(xa_air_opt_lca_has_p(Vn, K2))) orelse maps:is_key(Vn, Seen)) of
                true -> xa_air_opt_fmap_inter_delta(al_cdr(K1s), K2, Seen, M1, M2, Acc);
                false ->
                    Fl1 = maps:get(Vn, M1, nil),
                    Fl2 = maps:get(Vn, M2, nil),
                    case ((Fl1 =:= nil orelse Fl1 =:= []) orelse (Fl2 =:= nil orelse Fl2 =:= [])) of
                        true -> xa_air_opt_fmap_inter_delta(al_cdr(K1s), K2, al_put(Seen, Vn, true), M1, M2, Acc);
                        false ->
                            Common = xa_air_opt_facts_inter_loop(Fl1, Fl2, nil),
                            Cur = xa_air_opt_fmap_get(Acc, Vn),
                            case ((Common =:= nil orelse Common =:= []) orelse (Common =:= Cur)) of
                                true -> xa_air_opt_fmap_inter_delta(al_cdr(K1s), K2, al_put(Seen, Vn, true), M1, M2, Acc);
                                false ->
                                    xa_air_opt_fmap_inter_delta(
                                        al_cdr(K1s),
                                        K2,
                                        al_put(Seen, Vn, true),
                                        M1,
                                        M2,
                                        xa_air_opt_fmap_put(Acc, Vn, Common)
                                    )
                            end
                    end
            end
    end.

%% Fallback cap only when two maps share no common ancestor within 512 log steps.
% -spec xa_air_opt_join_limit() -> integer().
xa_air_opt_join_limit() ->
    1536.

%% Intersects two predecessor fact-maps at a CFG join, dropping all facts above xa-air-opt-join-limit.
% -spec xa_air_opt_fmap_inter(list(), list()) -> list().
xa_air_opt_fmap_inter(Fm1, Fm2) ->
    case (Fm1 =:= Fm2) of
        true -> Fm1;
        false ->
            D1 = al_at(Fm1, 2),
            D2 = al_at(Fm2, 2),
            case ((D1 =:= 0) orelse (D2 =:= 0)) of
                true -> xa_air_opt_fmap_empty();
                false ->
                    M1 = al_at(Fm1, 0),
                    M2 = al_at(Fm2, 0),
                    case (M1 =:= M2) of
                        true -> Fm1;
                        false ->
                            Lca = xa_air_opt_lca_walk(al_at(Fm1, 1), D1, al_at(Fm2, 1), D2, nil, nil, 0),
                            case al_truthy(al_nth(0, Lca)) of
                                true ->
                                    Blog = al_nth(1, Lca),
                                    Bd = al_nth(2, Lca),
                                    K1s = al_nth(3, Lca),
                                    K2s = al_nth(4, Lca),
                                    case ((K1s =:= nil orelse K1s =:= []) andalso (Blog =:= al_at(Fm1, 1))) of
                                        true -> Fm1;
                                        false -> case ((K2s =:= nil orelse K2s =:= []) andalso (Blog =:= al_at(Fm2, 1))) of
                                            true -> Fm2;
                                            false -> case ((K1s =:= nil orelse K1s =:= []) orelse (K2s =:= nil orelse K2s =:= [])) of
                                                true -> case (Blog =:= nil orelse Blog =:= []) of
                                                    true -> xa_air_opt_fmap_empty();
                                                    false -> al_vec([al_at(Blog, 1), Blog, Bd])
                                                end;
                                                false -> case al_null(al_cdr(K1s)) of
                                                    true -> K = al_car(K1s),
                                                    Base = case (Blog =:= nil orelse Blog =:= []) of
                                                        true -> xa_air_opt_fmap_empty();
                                                        false -> al_vec([al_at(Blog, 1), Blog, Bd])
                                                    end,
                                                    case al_truthy(xa_air_opt_lca_mem_p(K, K2s)) of
                                                        true ->
                                                            Fl1 = maps:get(K, M1, nil),
                                                            Fl2 = maps:get(K, M2, nil),
                                                            case ((Fl1 =:= nil orelse Fl1 =:= []) orelse (Fl2 =:= nil orelse Fl2 =:= [])) of
                                                                true -> Base;
                                                                false ->
                                                                    Common = xa_air_opt_facts_inter_loop(Fl1, Fl2, nil),
                                                                    case ((Common =:= nil orelse Common =:= []) orelse (Common =:= xa_air_opt_fmap_get(Base, K))) of
                                                                        true -> Base;
                                                                        false -> xa_air_opt_fmap_put(Base, K, Common)
                                                                    end
                                                            end;
                                                        false -> Base
                                                    end;
                                                    false -> xa_air_opt_fmap_inter_delta(
                                                        K1s,
                                                        xa_air_opt_lca_k2(K2s),
                                                        #{},
                                                        M1,
                                                        M2,
                                                        case (Blog =:= nil orelse Blog =:= []) of
                                                            true -> xa_air_opt_fmap_empty();
                                                            false -> al_vec([al_at(Blog, 1), Blog, Bd])
                                                        end
                                                    )
                                                end
                                            end
                                        end
                                    end;
                                false ->
                                    N1 = al_len(M1),
                                    N2 = al_len(M2),
                                    case ((N1 > xa_air_opt_join_limit()) orelse (N2 > xa_air_opt_join_limit())) of
                                        true -> xa_air_opt_fmap_empty();
                                        false -> case (N1 =< N2) of
                                            true -> xa_air_opt_fmap_inter_loop(maps:keys(M1), M1, M2, xa_air_opt_fmap_empty());
                                            false -> xa_air_opt_fmap_inter_loop(maps:keys(M2), M2, M1, xa_air_opt_fmap_empty())
                                        end
                                    end
                            end
                    end
            end
    end.

%% Persistent-LCA scalar map (for cint-m / shr1-m SSA metadata)
% -spec xa_air_opt_pmap_empty() -> list().
xa_air_opt_pmap_empty() ->
    al_vec([#{}, nil, 0]).

%% Looks up a key in a persistent-LCA scalar map, returning `(t . val)` or `nil`.
% -spec xa_air_opt_pmap_get(list(), string()) -> any().
xa_air_opt_pmap_get(Pm, K) ->
    xa_sb_get(K, al_at(Pm, 0)).

%% Tests whether a key is bound in a persistent-LCA scalar map.
% -spec xa_air_opt_pmap_has_p(list(), string()) -> boolean().
xa_air_opt_pmap_has_p(Pm, K) ->
    maps:is_key(K, al_at(Pm, 0)).

%% Inserts a key-value entry into a persistent-LCA scalar map if absent, recording a log node.
% -spec xa_air_opt_pmap_put(list(), string(), any()) -> list().
xa_air_opt_pmap_put(Pm, K, V) ->
    case maps:is_key(K, al_at(Pm, 0)) of
        true -> Pm;
        false -> xa_air_opt_pmap_add(Pm, K, V)
    end.

%% Extends a persistent scalar map when the caller already proved the key absent.
% -spec xa_air_opt_pmap_add(list(), string(), any()) -> list().
xa_air_opt_pmap_add(Pm, K, V) ->
    Nm = al_put(al_at(Pm, 0), K, V),
    Nlog = al_vec([K, Nm, al_at(Pm, 1)]),
    al_vec([Nm, Nlog, al_wrap((al_at(Pm, 2) + 1))]).

%% Intersects delta keys modified since the LCA of two persistent scalar maps.
% !unique: Seen: !map
% -spec xa_air_opt_pmap_inter_delta(xa_air_opt_str_list(), any(), map(), map(), map(), list()) -> list().
xa_air_opt_pmap_inter_delta(K1s, K2, Seen, M1, M2, Acc) ->
    case (K1s =:= nil orelse K1s =:= []) of
        true -> Acc;
        false ->
            K = al_car(K1s),
            case ((not al_truthy(xa_air_opt_lca_has_p(K, K2))) orelse maps:is_key(K, Seen)) of
                true -> xa_air_opt_pmap_inter_delta(al_cdr(K1s), K2, Seen, M1, M2, Acc);
                false ->
                    H1 = xa_sb_get(K, M1),
                    H2 = xa_sb_get(K, M2),
                    case ((not (H1 =:= nil orelse H1 =:= [])) andalso
                        (not (H2 =:= nil orelse H2 =:= [])) andalso
                        (al_cdr(H1) =:= al_cdr(H2))) of
                        true ->
                            xa_air_opt_pmap_inter_delta(
                                al_cdr(K1s),
                                K2,
                                al_put(Seen, K, true),
                                M1,
                                M2,
                                xa_air_opt_pmap_put(Acc, K, al_cdr(H1))
                            );
                        false -> xa_air_opt_pmap_inter_delta(al_cdr(K1s), K2, al_put(Seen, K, true), M1, M2, Acc)
                    end
            end
    end.

%% Intersects two scalar maps over an explicit key list when LCA fallback triggers.
% -spec xa_air_opt_pmap_inter_keys(xa_air_opt_str_list(), map(), map(), list()) -> list().
xa_air_opt_pmap_inter_keys(Keys, M1, M2, Acc) ->
    case (Keys =:= nil orelse Keys =:= []) of
        true -> Acc;
        false ->
            K = al_car(Keys),
            H1 = xa_sb_get(K, M1),
            H2 = xa_sb_get(K, M2),
            case ((not (H1 =:= nil orelse H1 =:= [])) andalso
                (not (H2 =:= nil orelse H2 =:= [])) andalso
                (al_cdr(H1) =:= al_cdr(H2))) of
                true -> xa_air_opt_pmap_inter_keys(al_cdr(Keys), M1, M2, xa_air_opt_pmap_put(Acc, K, al_cdr(H1)));
                false -> xa_air_opt_pmap_inter_keys(al_cdr(Keys), M1, M2, Acc)
            end
    end.

%% Intersects two persistent-LCA scalar maps at a CFG join point.
% -spec xa_air_opt_pmap_inter(list(), list()) -> list().
xa_air_opt_pmap_inter(Pm1, Pm2) ->
    case (Pm1 =:= Pm2) of
        true -> Pm1;
        false ->
            D1 = al_at(Pm1, 2),
            D2 = al_at(Pm2, 2),
            case ((D1 =:= 0) orelse (D2 =:= 0)) of
                true -> xa_air_opt_pmap_empty();
                false ->
                    M1 = al_at(Pm1, 0),
                    M2 = al_at(Pm2, 0),
                    case (M1 =:= M2) of
                        true -> Pm1;
                        false ->
                            Lca = xa_air_opt_lca_walk(al_at(Pm1, 1), D1, al_at(Pm2, 1), D2, nil, nil, 0),
                            case al_truthy(al_nth(0, Lca)) of
                                true ->
                                    Blog = al_nth(1, Lca),
                                    Bd = al_nth(2, Lca),
                                    K1s = al_nth(3, Lca),
                                    K2s = al_nth(4, Lca),
                                    case ((K1s =:= nil orelse K1s =:= []) andalso (Blog =:= al_at(Pm1, 1))) of
                                        true -> Pm1;
                                        false -> case ((K2s =:= nil orelse K2s =:= []) andalso (Blog =:= al_at(Pm2, 1))) of
                                            true -> Pm2;
                                            false -> case ((K1s =:= nil orelse K1s =:= []) orelse (K2s =:= nil orelse K2s =:= [])) of
                                                true -> case (Blog =:= nil orelse Blog =:= []) of
                                                    true -> xa_air_opt_pmap_empty();
                                                    false -> al_vec([al_at(Blog, 1), Blog, Bd])
                                                end;
                                                false -> case al_null(al_cdr(K1s)) of
                                                    true -> K = al_car(K1s),
                                                    Base = case (Blog =:= nil orelse Blog =:= []) of
                                                        true -> xa_air_opt_pmap_empty();
                                                        false -> al_vec([al_at(Blog, 1), Blog, Bd])
                                                    end,
                                                    case al_truthy(xa_air_opt_lca_mem_p(K, K2s)) of
                                                        true ->
                                                            V1 = maps:get(K, M1, nil),
                                                            case (V1 =:= maps:get(K, M2, nil)) of
                                                                true -> xa_air_opt_pmap_add(Base, K, V1);
                                                                false -> Base
                                                            end;
                                                        false -> Base
                                                    end;
                                                    false -> xa_air_opt_pmap_inter_delta(
                                                        K1s,
                                                        xa_air_opt_lca_k2(K2s),
                                                        #{},
                                                        M1,
                                                        M2,
                                                        case (Blog =:= nil orelse Blog =:= []) of
                                                            true -> xa_air_opt_pmap_empty();
                                                            false -> al_vec([al_at(Blog, 1), Blog, Bd])
                                                        end
                                                    )
                                                end
                                            end
                                        end
                                    end;
                                false ->
                                    N1 = al_len(M1),
                                    N2 = al_len(M2),
                                    case ((N1 > xa_air_opt_join_limit()) orelse (N2 > xa_air_opt_join_limit())) of
                                        true -> xa_air_opt_pmap_empty();
                                        false -> case (N1 =< N2) of
                                            true -> xa_air_opt_pmap_inter_keys(maps:keys(M1), M1, M2, xa_air_opt_pmap_empty());
                                            false -> xa_air_opt_pmap_inter_keys(maps:keys(M2), M2, M1, xa_air_opt_pmap_empty())
                                        end
                                    end
                            end
                    end
            end
    end.

%% Generic operand substitution (subst maps vname -> operand)
%% Transitively resolves a 'var operand through a substitution map (capped at 64 hops against cycles).
xa_air_opt_subst_resolve(Opnd, Subst, Steps) ->
    case ((Steps >= 64) orelse
        (not (is_list(Opnd) andalso Opnd =/= [])) orelse
        (not (al_car(Opnd) =:= var))) of
        true -> Opnd;
        false ->
            Rep = maps:get(al_nth(1, Opnd), Subst, nil),
            case (Rep =:= nil orelse Rep =:= []) of
                true -> Opnd;
                false -> xa_air_opt_subst_resolve(Rep, Subst, al_wrap((Steps + 1)))
            end
    end.

%% Rewrites a target's edge arguments only when an actual copy substitution is present.
xa_air_opt_subst_blkref(Opnd, Subst) ->
    case ((is_list(Opnd) andalso Opnd =/= []) andalso (al_car(Opnd) =:= 'blk-ref')) of
        true ->
            Args = al_nth(2, Opnd),
            Nargs = xa_air_opt_subst_ops_if_changed(Args, Args, Subst),
            case (Args =:= Nargs) of
                true -> Opnd;
                false -> ['blk-ref', al_nth(1, Opnd), Nargs]
            end;
        false -> Opnd
    end.

%% Rewrites a single operand ('var, 'blk-ref, or 'sw-arm) through a value-substitution map.
xa_air_opt_subst_op(Opnd, Subst) ->
    case (not (is_list(Opnd) andalso Opnd =/= [])) of
        true -> Opnd;
        false ->
            Tag = al_car(Opnd),
            case (Tag =:= var) of
                true -> xa_air_opt_subst_resolve(Opnd, Subst, 0);
                false -> case (Tag =:= 'blk-ref') of
                    true -> xa_air_opt_subst_blkref(Opnd, Subst);
                    false -> case (Tag =:= 'sw-arm') of
                        true -> R0 = xa_air_opt_subst_blkref(al_nth(2, Opnd), Subst),
                        case (R0 =:= al_nth(2, Opnd)) of
                            true -> Opnd;
                            false -> ['sw-arm', al_nth(1, Opnd), R0]
                        end;
                        false -> Opnd
                    end
                end
            end
    end.

%% Copies the known-unchanged prefix onto a reversed operand accumulator without looking up any substitutions.
% local
xa_air_opt_subst_ops_prefix_rev(Ops, Until, Acc) ->
    case (Ops =:= Until) of
        true -> Acc;
        false -> xa_air_opt_subst_ops_prefix_rev(al_cdr(Ops), Until, al_cons(al_car(Ops), Acc))
    end.

%% Reuses unchanged operands, copying the prefix only at the first replacement.
% local
xa_air_opt_subst_ops_if_changed(Ops, Orig, Subst) ->
    case (Ops =:= nil orelse Ops =:= []) of
        true -> Orig;
        false ->
            Op = al_car(Ops),
            Next = xa_air_opt_subst_op(Op, Subst),
            case (Op =:= Next) of
                true -> xa_air_opt_subst_ops_if_changed(al_cdr(Ops), Orig, Subst);
                false ->
                    xa_air_opt_subst_ops(
                        al_cdr(Ops),
                        Subst,
                        al_cons(Next, xa_air_opt_subst_ops_prefix_rev(Orig, Ops, nil))
                    )
            end
    end.

%% Applies operand substitution across an instruction or terminator operand list in order.
xa_air_opt_subst_ops(Ops, Subst, Acc) ->
    case (Ops =:= nil orelse Ops =:= []) of
        true -> lists:reverse(Acc);
        false -> xa_air_opt_subst_ops(al_cdr(Ops), Subst, al_cons(xa_air_opt_subst_op(al_car(Ops), Subst), Acc))
    end.

%% Checks whether any fact in a list is a ("len-of" v) whose referenced variable appears in subst.
xa_air_opt_subst_facts_need_p(Facts, Subst) ->
    case (Facts =:= nil orelse Facts =:= []) of
        true -> nil;
        false -> case (al_pairp(al_car(Facts)) andalso
            (al_car(al_car(Facts)) =:= "len-of") andalso
            al_pairp(al_cdr(al_car(Facts))) andalso
            maps:is_key(al_nth(1, al_car(Facts)), Subst)) of
            true -> true;
            false -> xa_air_opt_subst_facts_need_p(al_cdr(Facts), Subst)
        end
    end.

%% Rewrites ("len-of" v) variable references inside an instruction's fact list through subst (dropping non-var rewrites).
xa_air_opt_subst_facts(Facts, Subst, Acc) ->
    case (Facts =:= nil orelse Facts =:= []) of
        true -> lists:reverse(Acc);
        false ->
            F = al_car(Facts),
            case ((is_list(F) andalso F =/= []) andalso
                (al_car(F) =:= "len-of") andalso
                al_pairp(al_cdr(F)) andalso
                maps:is_key(al_nth(1, F), Subst)) of
                true ->
                    Rep = xa_air_opt_subst_resolve([var, al_nth(1, F)], Subst, 0),
                    xa_air_opt_subst_facts(
                        al_cdr(Facts),
                        Subst,
                        case ((is_list(Rep) andalso Rep =/= []) andalso (al_car(Rep) =:= var)) of
                            true -> al_cons(["len-of", al_car(al_cdr(Rep))], Acc);
                            false -> Acc
                        end
                    );
                false -> xa_air_opt_subst_facts(al_cdr(Facts), Subst, al_cons(F, Acc))
            end
    end.

%% Rewrites an instruction's operands and ("len-of" v) facts via a substitution map, keeping h.refine's first arg a 'var
%% so verifier invariants hold when a refined value folds to a constant.
xa_air_opt_subst_inst(Ins, Subst) ->
    case (al_len(Subst) =:= 0) of
        true -> Ins;
        false ->
            Args = xa_air_inst_args(Ins),
            Facts = xa_air_inst_facts(Ins),
            Nargs = xa_air_opt_subst_ops_if_changed(Args, Args, Subst),
            Nfacts = case ((is_list(Facts) andalso Facts =/= []) andalso
                al_truthy(xa_air_opt_subst_facts_need_p(Facts, Subst))) of
                true -> xa_air_opt_subst_facts(Facts, Subst, nil);
                false -> Facts
            end,
            case ((Nargs =:= Args) andalso (Nfacts =:= Facts)) of
                true -> Ins;
                false ->
                    Op = xa_air_inst_op(Ins),
                    KeptArgs = case ((not (Args =:= Nargs)) andalso
                        (is_list(Nargs) andalso Nargs =/= []) andalso
                        ((Op =:= "h.refine") orelse (Op =:= 'h.refine')) andalso
                        (not (xa_air_v_op_tag(al_car(Nargs)) =:= var))) of
                        true -> al_cons(al_car(Args), al_cdr(Nargs));
                        false -> Nargs
                    end,
                    xa_air_mk_inst(
                        xa_air_inst_dsts(Ins),
                        Op,
                        KeptArgs,
                        Nfacts,
                        xa_air_inst_src(Ins),
                        xa_air_inst_attrs(Ins)
                    )
            end
    end.

%% Applies operand substitution to every instruction in a block's instruction vector.
xa_air_opt_subst_insts_loop(Insts, I, N, Subst, Acc) ->
    case (I >= N) of
        true -> xa_air_list_to_vec(lists:reverse(Acc));
        false ->
            xa_air_opt_subst_insts_loop(
                Insts,
                al_wrap((I + 1)),
                N,
                Subst,
                al_cons(xa_air_opt_subst_inst(al_at(Insts, I), Subst), Acc)
            )
    end.

%% Applies operand substitution to all operands and block-reference args of a block terminator.
xa_air_opt_subst_term(Term, Subst) ->
    case ((Term =:= nil orelse Term =:= []) orelse (al_len(Subst) =:= 0)) of
        true -> Term;
        false ->
            Args = xa_air_term_args(Term),
            Nargs = xa_air_opt_subst_ops_if_changed(Args, Args, Subst),
            case (Nargs =:= Args) of
                true -> Term;
                false -> xa_air_mk_term(xa_air_term_op(Term), Nargs, xa_air_term_src(Term), xa_air_term_attrs(Term))
            end
    end.

%% Reuses unchanged instruction vectors without re-analyzing the unchanged prefix when an edit is found.
% -spec xa_air_opt_subst_insts_if_changed(list(), integer(), integer(), any()) -> any().
xa_air_opt_subst_insts_if_changed(Insts, I, N, Subst) ->
    case (I >= N) of
        true -> Insts;
        false ->
            Ins = al_at(Insts, I),
            Next = xa_air_opt_subst_inst(Ins, Subst),
            case (Ins =:= Next) of
                true -> xa_air_opt_subst_insts_if_changed(Insts, al_wrap((I + 1)), N, Subst);
                false ->
                    xa_air_opt_subst_insts_loop(
                        Insts,
                        al_wrap((I + 1)),
                        N,
                        Subst,
                        al_cons(Next, xa_air_opt_gvn_prefix(Insts, 0, I, nil))
                    )
            end
    end.

%% True when some block parameter carries a `len-of` fact naming a substituted value.
xa_air_opt_subst_params_need_p(Ps, Subst) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> nil;
        false -> case (al_pairp(al_car(Ps)) andalso
            al_pairp(al_cdr(al_car(Ps))) andalso
            al_pairp(al_cdr(al_cdr(al_car(Ps)))) andalso
            al_truthy(xa_air_opt_subst_facts_need_p(al_nth(2, al_car(Ps)), Subst))) of
            true -> true;
            false -> xa_air_opt_subst_params_need_p(al_cdr(Ps), Subst)
        end
    end.

%% Block parameters with their `len-of` facts rewritten through subst (the same list when none needs it), so an
%% eliminated or renamed referent never leaves a dangling parameter fact.
xa_air_opt_subst_params(Ps, Subst) ->
    case (not al_truthy(xa_air_opt_subst_params_need_p(Ps, Subst))) of
        true -> Ps;
        false -> xa_air_opt_subst_params_loop(Ps, Subst, nil)
    end.

%% Tail-recursive list loop backing xa-air-opt-subst-params.
xa_air_opt_subst_params_loop(Ps, Subst, Acc) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> lists:reverse(Acc);
        false ->
            P = al_car(Ps),
            xa_air_opt_subst_params_loop(
                al_cdr(Ps),
                Subst,
                al_cons(case ((is_list(P) andalso P =/= []) andalso al_pairp(al_cdr(P)) andalso al_pairp(al_cdr(al_cdr(P)))) of
                    true -> [al_nth(0, P), al_nth(1, P), xa_air_opt_subst_facts(al_nth(2, P), Subst, nil)];
                    false -> P
                end, Acc)
            )
    end.

%% Finalizes deferred copy/elision substitutions across every instruction, terminator and block-parameter `len-of`
%% fact in a block vector.
xa_air_opt_apply_subst_blks(Blocks, B, Nb, Subst, Acc) ->
    case (B >= Nb) of
        true -> xa_air_list_to_vec(lists:reverse(Acc));
        false ->
            Blk = al_at(Blocks, B),
            Insts = xa_air_blk_insts(Blk),
            Term = xa_air_blk_term(Blk),
            Ninsts = xa_air_opt_subst_insts_if_changed(Insts, 0, al_len(Insts), Subst),
            Nterm = xa_air_opt_subst_term(Term, Subst),
            Params = xa_air_blk_params(Blk),
            Nparams = xa_air_opt_subst_params(Params, Subst),
            Nblk = case ((Ninsts =:= Insts) andalso (Nterm =:= Term) andalso (Nparams =:= Params)) of
                true -> Blk;
                false ->
                    xa_air_mk_blk(
                        xa_air_blk_id(Blk),
                        xa_air_blk_name(Blk),
                        Nparams,
                        Ninsts,
                        Nterm,
                        xa_air_blk_attrs(Blk)
                    )
            end,
            xa_air_opt_apply_subst_blks(Blocks, al_wrap((B + 1)), Nb, Subst, al_cons(Nblk, Acc))
    end.

%% Copies all entries of `src` (key list `ks`) into a fresh unique `!map` `dst`.
% !unique: Dst: !map, -> !map
% -spec xa_air_copy_to_umap(any(), any(), map()) -> map().
xa_air_copy_to_umap(Ks, Src, Dst) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Dst;
        false -> xa_air_copy_to_umap(al_cdr(Ks), Src, al_put(Dst, al_car(Ks), maps:get(al_car(Ks), Src, nil)))
    end.

%% Unified in-place `!map` builder for `xa-air-opt-rebuild-blks-loop` and `xa-air-opt-rebuild-vt-loop` (`full-p`:
%% renumber blocks + build `blkidx`, else check `bid == b` and return `(valtbl valord)` or `nil`).
% local
% !unique: Valtbl: !map, Blkidx: !map
% -spec xa_air_opt_rebuild_u(list(), integer(), integer(), any(), any(), any(), integer(), any(), integer(), integer(), any(), any(), any(), map(), any(), integer(), map()) -> any().
xa_air_opt_rebuild_u(Blocks, B, Nb, FullP, BlkAcc, Bparams, CurB, Insts, I, Ni, Dsts, Iop, Ifacts, Valtbl, ValordRev, Vid, Blkidx) ->
    case (is_list(Dsts) andalso Dsts =/= []) of
        true -> D = al_car(Dsts),
        xa_air_opt_rebuild_u(
            Blocks,
            B,
            Nb,
            FullP,
            BlkAcc,
            nil,
            CurB,
            Insts,
            I,
            Ni,
            al_cdr(Dsts),
            Iop,
            Ifacts,
            al_put(Valtbl, al_car(D), [Vid, al_car(al_cdr(D)), Ifacts, CurB, al_wrap((I - 1)), Iop]),
            al_cons(al_car(D), ValordRev),
            al_wrap((Vid + 1)),
            Blkidx
        );
        false -> case (is_list(Bparams) andalso Bparams =/= []) of
            true -> P = al_car(Bparams),
            xa_air_opt_rebuild_u(
                Blocks,
                B,
                Nb,
                FullP,
                BlkAcc,
                al_cdr(Bparams),
                CurB,
                Insts,
                I,
                Ni,
                nil,
                nil,
                nil,
                al_put(Valtbl, al_car(P), [Vid, al_car(al_cdr(P)), al_nth(2, P), CurB, -1, "param"]),
                al_cons(al_car(P), ValordRev),
                al_wrap((Vid + 1)),
                Blkidx
            );
            false -> case (I < Ni) of
                true -> Ins = al_at(Insts, I),
                Ds = xa_air_inst_dsts(Ins),
                case (Ds =:= nil orelse Ds =:= []) of
                    true ->
                        xa_air_opt_rebuild_u(
                            Blocks,
                            B,
                            Nb,
                            FullP,
                            BlkAcc,
                            nil,
                            CurB,
                            Insts,
                            al_wrap((I + 1)),
                            Ni,
                            nil,
                            nil,
                            nil,
                            Valtbl,
                            ValordRev,
                            Vid,
                            Blkidx
                        );
                    false ->
                        Op = xa_air_inst_op(Ins),
                        Facts = xa_air_inst_facts(Ins),
                        D0 = al_car(Ds),
                        case al_null(al_cdr(Ds)) of
                            true ->
                                xa_air_opt_rebuild_u(
                                    Blocks,
                                    B,
                                    Nb,
                                    FullP,
                                    BlkAcc,
                                    nil,
                                    CurB,
                                    Insts,
                                    al_wrap((I + 1)),
                                    Ni,
                                    nil,
                                    nil,
                                    nil,
                                    al_put(Valtbl, al_car(D0), [Vid, al_car(al_cdr(D0)), Facts, CurB, I, Op]),
                                    al_cons(al_car(D0), ValordRev),
                                    al_wrap((Vid + 1)),
                                    Blkidx
                                );
                            false ->
                                xa_air_opt_rebuild_u(
                                    Blocks,
                                    B,
                                    Nb,
                                    FullP,
                                    BlkAcc,
                                    nil,
                                    CurB,
                                    Insts,
                                    al_wrap((I + 1)),
                                    Ni,
                                    Ds,
                                    Op,
                                    Facts,
                                    Valtbl,
                                    ValordRev,
                                    Vid,
                                    Blkidx
                                )
                        end
                end;
                false -> case (B >= Nb) of
                    true -> case al_truthy(FullP) of
                        true -> [xa_air_list_to_vec(lists:reverse(BlkAcc)), Valtbl, lists:reverse(ValordRev), Blkidx];
                        false -> [Valtbl, lists:reverse(ValordRev)]
                    end;
                    false -> Blk0 = al_at(Blocks, B),
                    Bid = xa_air_blk_id(Blk0),
                    case ((not al_truthy(FullP)) andalso (not (Bid =:= B))) of
                        true -> nil;
                        false ->
                            Bname = xa_air_blk_name(Blk0),
                            Bps = xa_air_blk_params(Blk0),
                            Is = xa_air_blk_insts(Blk0),
                            Nblk = case ((not al_truthy(FullP)) orelse (Bid =:= B)) of
                                true -> Blk0;
                                false -> xa_air_mk_blk(B, Bname, Bps, Is, xa_air_blk_term(Blk0), xa_air_blk_attrs(Blk0))
                            end,
                            xa_air_opt_rebuild_u(
                                Blocks,
                                al_wrap((B + 1)),
                                Nb,
                                FullP,
                                case al_truthy(FullP) of
                                    true -> al_cons(Nblk, BlkAcc);
                                    false -> nil
                                end,
                                Bps,
                                B,
                                Is,
                                0,
                                al_len(Is),
                                nil,
                                nil,
                                nil,
                                Valtbl,
                                ValordRev,
                                Vid,
                                case al_truthy(FullP) of
                                    true -> al_put(Blkidx, Bname, B);
                                    false -> Blkidx
                                end
                            )
                    end
                end
            end
        end
    end.

%% Renumbers blocks contiguously from 0 while rebuilding blkidx, valtbl, and valord.
xa_air_opt_rebuild_blks_loop(Blocks, B, Nb, BlkAcc, Valtbl, ValordRev, Vid, Blkidx) ->
    xa_air_opt_rebuild_u(
        Blocks,
        B,
        Nb,
        true,
        BlkAcc,
        nil,
        B,
        nil,
        0,
        0,
        nil,
        nil,
        nil,
        case (al_len(Valtbl) =:= 0) of
            true -> #{};
            false -> xa_air_copy_to_umap(maps:keys(Valtbl), Valtbl, #{})
        end,
        ValordRev,
        Vid,
        case (al_len(Blkidx) =:= 0) of
            true -> #{};
            false -> xa_air_copy_to_umap(maps:keys(Blkidx), Blkidx, #{})
        end
    ).

%% Reconstructs an AIR function record with fresh valtbl, valord, and blkidx after IR rewrites.
xa_air_opt_rebuild_fn(Fn, Blocks) ->
    Bi = xa_air_opt_rebuild_u(
        Blocks,
        0,
        al_len(Blocks),
        true,
        nil,
        nil,
        0,
        nil,
        0,
        0,
        nil,
        nil,
        nil,
        #{},
        nil,
        0,
        #{}
    ),
    xa_air_mk_fn(
        xa_air_fn_name(Fn),
        xa_air_fn_params(Fn),
        xa_air_fn_rets(Fn),
        xa_air_fn_effects(Fn),
        xa_air_fn_caps(Fn),
        al_nth(0, Bi),
        al_nth(1, Bi),
        al_nth(2, Bi),
        al_nth(3, Bi),
        xa_air_fn_attrs(Fn)
    ).

%% The valtbl and valord walk of xa-air-opt-rebuild-blks-loop for blocks already numbered by position; returns
%% `(valtbl valord)`, or nil as soon as a block's id differs from its index.
% -spec xa_air_opt_rebuild_vt_loop(any(), integer(), integer(), any(), any(), integer()) -> any().
xa_air_opt_rebuild_vt_loop(Blocks, B, Nb, Valtbl, ValordRev, Vid) ->
    xa_air_opt_rebuild_u(
        Blocks,
        B,
        Nb,
        nil,
        nil,
        nil,
        B,
        nil,
        0,
        0,
        nil,
        nil,
        nil,
        case (al_len(Valtbl) =:= 0) of
            true -> #{};
            false -> xa_air_copy_to_umap(maps:keys(Valtbl), Valtbl, #{})
        end,
        ValordRev,
        Vid,
        #{}
    ).

%% xa-air-opt-rebuild-fn for blocks whose `blkidx` (name -> index) is already known, as after pruning: rebuilds only
%% valtbl and valord, falling back to the full rebuild when a block id does not match its position.
xa_air_opt_rebuild_fn_bi(Fn, Blocks, Blkidx) ->
    Vr = xa_air_opt_rebuild_u(
        Blocks,
        0,
        al_len(Blocks),
        nil,
        nil,
        nil,
        0,
        nil,
        0,
        0,
        nil,
        nil,
        nil,
        #{},
        nil,
        0,
        #{}
    ),
    case (Vr =:= nil orelse Vr =:= []) of
        true -> xa_air_opt_rebuild_fn(Fn, Blocks);
        false ->
            xa_air_mk_fn(
                xa_air_fn_name(Fn),
                xa_air_fn_params(Fn),
                xa_air_fn_rets(Fn),
                xa_air_fn_effects(Fn),
                xa_air_fn_caps(Fn),
                Blocks,
                al_nth(0, Vr),
                al_nth(1, Vr),
                Blkidx,
                xa_air_fn_attrs(Fn)
            )
    end.

%% Fast RPO-only CFG helper (skips preds, in-edges, htargets, and idom)
%% Fast fixnum membership check over a short list of block IDs.
xa_air_opt_int_in_list_p(X, Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case (al_car(Xs) =:= X) of
            true -> true;
            false -> xa_air_opt_int_in_list_p(X, al_cdr(Xs))
        end
    end.

%% Populates a hash set from a list of block IDs when a block exceeds the linear dedup threshold.
xa_air_opt_ints_to_map(Xs, M) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> M;
        false -> xa_air_opt_ints_to_map(al_cdr(Xs), al_put(M, al_car(Xs), true))
    end.

%% Scans terminator or h.catch.enter operands for blk-ref and sw-arm targets, deduplicating in first-seen order.
xa_air_opt_blk_succs_args(Args, Blkidx, Acc, Seen, Cnt) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> [Acc, Seen, Cnt];
        false ->
            A = al_car(Args),
            Tag = case (is_list(A) andalso A =/= []) of
                true -> al_car(A);
                false -> nil
            end,
            Bid = case (Tag =:= 'blk-ref') of
                true -> maps:get(al_nth(1, A), Blkidx, nil);
                false -> case (Tag =:= 'sw-arm') of
                    true -> Bref = al_nth(2, A),
                    case ((is_list(Bref) andalso Bref =/= []) andalso (al_car(Bref) =:= 'blk-ref')) of
                        true -> maps:get(al_nth(1, Bref), Blkidx, nil);
                        false -> nil
                    end;
                    false -> nil
                end
            end,
            case (Bid =:= nil orelse Bid =:= []) of
                true -> xa_air_opt_blk_succs_args(al_cdr(Args), Blkidx, Acc, Seen, Cnt);
                false -> case (Seen =:= nil orelse Seen =:= []) of
                    true -> case al_truthy(xa_air_opt_int_in_list_p(Bid, Acc)) of
                        true -> xa_air_opt_blk_succs_args(al_cdr(Args), Blkidx, Acc, nil, Cnt);
                        false ->
                            Nacc = al_cons(Bid, Acc),
                            Ncnt = al_wrap((Cnt + 1)),
                            Nseen = case (Ncnt >= 8) of
                                true -> xa_air_opt_ints_to_map(Nacc, #{});
                                false -> nil
                            end,
                            xa_air_opt_blk_succs_args(al_cdr(Args), Blkidx, Nacc, Nseen, Ncnt)
                    end;
                    false -> case maps:is_key(Bid, Seen) of
                        true -> xa_air_opt_blk_succs_args(al_cdr(Args), Blkidx, Acc, Seen, Cnt);
                        false -> xa_air_opt_blk_succs_args(
                            al_cdr(Args),
                            Blkidx,
                            al_cons(Bid, Acc),
                            al_put(Seen, Bid, true),
                            al_wrap((Cnt + 1))
                        )
                    end
                end
            end
    end.

%% Scans block instructions for h.catch.enter and h.case targets without allocating per-block maps.
xa_air_opt_blk_succs_insts(Insts, I, N, Blkidx, Acc, Seen, Cnt) ->
    case (I >= N) of
        true -> Acc;
        false ->
            Ins = al_at(Insts, I),
            Op = xa_air_inst_op(Ins),
            case ((Op =:= "h.catch.enter") orelse
                (Op =:= 'h.catch.enter') orelse
                (Op =:= "h.case") orelse
                (Op =:= 'h.case')) of
                true ->
                    Res = xa_air_opt_blk_succs_args(xa_air_inst_args(Ins), Blkidx, Acc, Seen, Cnt),
                    xa_air_opt_blk_succs_insts(
                        Insts,
                        al_wrap((I + 1)),
                        N,
                        Blkidx,
                        al_nth(0, Res),
                        al_nth(1, Res),
                        al_nth(2, Res)
                    );
                false -> xa_air_opt_blk_succs_insts(Insts, al_wrap((I + 1)), N, Blkidx, Acc, Seen, Cnt)
            end
    end.

%% Checks whether any instruction in insts[i..n) is an h.case body-level dispatch.
% local
% -spec xa_air_opt_insts_has_hcase_p(list(), integer(), integer()) -> boolean().
xa_air_opt_insts_has_hcase_p(Insts, I, N) ->
    case (I >= N) of
        true -> nil;
        false ->
            Op = xa_air_inst_op(al_at(Insts, I)),
            case ((Op =:= "h.case") orelse (Op =:= 'h.case')) of
                true -> true;
                false -> xa_air_opt_insts_has_hcase_p(Insts, al_wrap((I + 1)), N)
            end
    end.

%% Checks whether any block in `rpo` contains an h.case instruction whose arm targets must remain live.
% -spec xa_air_opt_rpo_has_hcase_p(any(), list()) -> boolean().
xa_air_opt_rpo_has_hcase_p(Rpo, Blocks) ->
    case (Rpo =:= nil orelse Rpo =:= []) of
        true -> nil;
        false ->
            Insts = xa_air_blk_insts(al_at(Blocks, al_car(Rpo))),
            case al_truthy(xa_air_opt_insts_has_hcase_p(Insts, 0, al_len(Insts))) of
                true -> true;
                false -> xa_air_opt_rpo_has_hcase_p(al_cdr(Rpo), Blocks)
            end
    end.

%% True for a packed `f64` / `f32` vector setter routine (in place or copying): it reads only the `f64` payload of its
%% lane value (the third argument) and stores it raw.
xa_air_opt_fset_rt_p(Rtn) ->
    ((Rtn =:= "rt_fbip_f64_vec_set") orelse
        (Rtn =:= "rt_b_f64_vec_set") orelse
        (Rtn =:= "rt_fbip_f32_vec_set") orelse
        (Rtn =:= "rt_b_f32_vec_set") orelse
        (Rtn =:= "rt_ffi_write_f64") orelse
        (Rtn =:= "rt_ffi_write_f32")).

%% The set `ok` of value names plus every `val` parameter of a reachable non-entry block that each reachable incoming
%% terminator edge feeds a name of the result: the greatest fixpoint over the reachable parameter graph, so a
%% loop-carried parameter fed only by itself and `ok` names joins it while unreachable blocks and dead cycles never do.
%% `bps` maps block names to parameter lists. A function with an `h.case` or `h.catch.enter` (whose targets take values
%% outside terminator edges) or a `handler` block gets `ok` unchanged.
xa_air_opt_edge_fed_params(Blocks, Nb, Bps, Ok) ->
    case ((Nb =< 1) orelse
        al_truthy(xa_air_opt_efp_bail_p(Blocks, 0, Nb)) orelse
        al_truthy(xa_air_opt_has_handler_p(Blocks, 0, Nb))) of
        true -> Ok;
        false ->
            Rpo = xa_air_opt_rpo_dense(Blocks, xa_air_opt_efp_bidx(Blocks, 0, Nb, #{}), nil, nil),
            Cs = xa_air_opt_efp_cands(Rpo, Blocks, Ok, #{}),
            case (al_len(Cs) =:= 0) of
                true -> Ok;
                false ->
                    Inc = xa_air_opt_efp_incoming(Rpo, Blocks, Bps, #{}),
                    xa_air_opt_efp_merge(maps:keys(Cs), xa_air_opt_efp_fix(maps:keys(Cs), Cs, Inc, Ok, nil), Ok)
            end
    end.

%% Block-name to index map over `blocks` from `b` to `nb`.
% local
xa_air_opt_efp_bidx(Blocks, B, Nb, Acc) ->
    case (B >= Nb) of
        true -> Acc;
        false -> xa_air_opt_efp_bidx(Blocks, al_wrap((B + 1)), Nb, al_put(Acc, xa_air_blk_name(al_at(Blocks, B)), B))
    end.

%% True when a block of `blocks` from `b` holds an `h.case` or `h.catch.enter`.
% local
xa_air_opt_efp_bail_p(Blocks, B, Nb) ->
    case (B >= Nb) of
        true -> nil;
        false -> case al_truthy(begin
            Ins = xa_air_blk_insts(al_at(Blocks, B)),
            case xa_air_opt_insts_has_hcase_p(Ins, 0, al_len(Ins)) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    xa_air_opt_efp_catch_p(Ins, 0)
            end
        end) of
            true -> true;
            false -> xa_air_opt_efp_bail_p(Blocks, al_wrap((B + 1)), Nb)
        end
    end.

%% True when an instruction of `ins` from `i` is an `h.catch.enter`.
% local
xa_air_opt_efp_catch_p(Ins, I) ->
    case (I >= al_len(Ins)) of
        true -> nil;
        false -> case (al_str(xa_air_inst_op(al_at(Ins, I))) =:= "h.catch.enter") of
            true -> true;
            false -> xa_air_opt_efp_catch_p(Ins, al_wrap((I + 1)))
        end
    end.

%% The `val` parameters of reachable non-entry blocks in `rpo` not in `ok`, as a set.
% local
xa_air_opt_efp_cands(Rpo, Blocks, Ok, Acc) ->
    case (Rpo =:= nil orelse Rpo =:= []) of
        true -> Acc;
        false -> case (al_car(Rpo) =:= 0) of
            true -> xa_air_opt_efp_cands(al_cdr(Rpo), Blocks, Ok, Acc);
            false -> xa_air_opt_efp_cands(
                al_cdr(Rpo),
                Blocks,
                Ok,
                xa_air_opt_efp_cand_ps(xa_air_blk_params(al_at(Blocks, al_car(Rpo))), Ok, Acc)
            )
        end
    end.

%% xa-air-opt-efp-cands over one parameter list.
% local
xa_air_opt_efp_cand_ps(Ps, Ok, Acc) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> Acc;
        false -> case ((al_str(al_nth(1, al_car(Ps))) =:= "val") andalso (not maps:is_key(al_nth(0, al_car(Ps)), Ok))) of
            true -> xa_air_opt_efp_cand_ps(al_cdr(Ps), Ok, al_put(Acc, al_nth(0, al_car(Ps)), true));
            false -> xa_air_opt_efp_cand_ps(al_cdr(Ps), Ok, Acc)
        end
    end.

%% Map of each parameter to the operands the terminator edges of reachable blocks `rpo` pass it (`bps`: block parameters).
% local
xa_air_opt_efp_incoming(Rpo, Blocks, Bps, Acc) ->
    case (Rpo =:= nil orelse Rpo =:= []) of
        true -> Acc;
        false ->
            Term = xa_air_blk_term(al_at(Blocks, al_car(Rpo))),
            xa_air_opt_efp_incoming(
                al_cdr(Rpo),
                Blocks,
                Bps,
                case (Term =:= nil orelse Term =:= []) of
                    true -> Acc;
                    false -> xa_air_opt_efp_ops(xa_air_term_args(Term), Bps, Acc)
                end
            )
    end.

%% Adds the edges of a terminator operand list `ops` (`blk-ref`, also inside `sw-arm`) to the incoming map `acc`.
% local
xa_air_opt_efp_ops(Ops, Bps, Acc) ->
    case (Ops =:= nil orelse Ops =:= []) of
        true -> Acc;
        false ->
            O = al_car(Ops),
            case ((is_list(O) andalso O =/= []) andalso (al_car(O) =:= 'blk-ref')) of
                true -> xa_air_opt_efp_ops(
                    al_cdr(Ops),
                    Bps,
                    xa_air_opt_efp_edge(al_nth(2, O), maps:get(al_nth(1, O), Bps, nil), Acc)
                );
                false -> case ((is_list(O) andalso O =/= []) andalso (al_car(O) =:= 'sw-arm')) of
                    true -> xa_air_opt_efp_ops(al_cons(al_nth(2, O), al_cdr(Ops)), Bps, Acc);
                    false -> xa_air_opt_efp_ops(al_cdr(Ops), Bps, Acc)
                end
            end
    end.

%% Adds each edge argument of `args` to the incoming operands of its parameter in `ps`; a parameter left without an
%% argument gets a nil operand, which no name matches.
% local
xa_air_opt_efp_edge(Args, Ps, Acc) ->
    case (not (is_list(Ps) andalso Ps =/= [])) of
        true -> Acc;
        false ->
            P = al_nth(0, al_car(Ps)),
            xa_air_opt_efp_edge(
                case (is_list(Args) andalso Args =/= []) of
                    true -> al_cdr(Args);
                    false -> nil
                end,
                al_cdr(Ps),
                al_put(Acc, P, al_cons(case (is_list(Args) andalso Args =/= []) of
                    true -> al_car(Args);
                    false -> nil
                end, maps:get(P, Acc, nil)))
            )
    end.

%% True when every operand of `ops` is a variable named in `ok` or in the candidate set `cs`.
% local
xa_air_opt_efp_all_p(Ops, Cs, Ok) ->
    case (Ops =:= nil orelse Ops =:= []) of
        true -> true;
        false -> case (al_pairp(al_car(Ops)) andalso
            (al_car(al_car(Ops)) =:= var) andalso
            (maps:is_key(al_nth(1, al_car(Ops)), Ok) orelse maps:is_key(al_nth(1, al_car(Ops)), Cs))) of
            true -> xa_air_opt_efp_all_p(al_cdr(Ops), Cs, Ok);
            false -> nil
        end
    end.

%% Greatest fixpoint: drops from `cs` each candidate of `ks` without incoming edges or with an incoming operand outside
%% `ok` and `cs`, rescanning until a pass drops nothing (`chg`). Returns the final candidate set.
% local
xa_air_opt_efp_fix(Ks, Cs, Inc, Ok, Chg) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> case al_truthy(Chg) of
            true -> xa_air_opt_efp_fix(maps:keys(Cs), Cs, Inc, Ok, nil);
            false -> Cs
        end;
        false -> case al_truthy(begin
            Ops = maps:get(al_car(Ks), Inc, nil),
            case (is_list(Ops) andalso Ops =/= []) of
                true ->
                    xa_air_opt_efp_all_p(Ops, Cs, Ok);
                false -> nil
            end
        end) of
            true -> xa_air_opt_efp_fix(al_cdr(Ks), Cs, Inc, Ok, Chg);
            false -> xa_air_opt_efp_fix(al_cdr(Ks), maps:remove(al_car(Ks), Cs), Inc, Ok, true)
        end
    end.

%% `ok` plus the names of `ks` that the final candidate set `cs` holds.
% local
xa_air_opt_efp_merge(Ks, Cs, Ok) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Ok;
        false -> case maps:is_key(al_car(Ks), Cs) of
            true -> xa_air_opt_efp_merge(al_cdr(Ks), Cs, al_put(Ok, al_car(Ks), true));
            false -> xa_air_opt_efp_merge(al_cdr(Ks), Cs, Ok)
        end
    end.

%% Checks in O(B) whether any block carries the "handler" attribute (required for h.catch.enter targets).
xa_air_opt_has_handler_p(Blocks, B, Nb) ->
    case (B >= Nb) of
        true -> nil;
        false -> case al_truthy(xa_air_opt_tags_has_p(xa_air_blk_attrs(al_at(Blocks, B)), "handler")) of
            true -> true;
            false -> xa_air_opt_has_handler_p(Blocks, al_wrap((B + 1)), Nb)
        end
    end.

%% Successor IDs of terminator operands with at most two distinct `blk-ref` targets (the `jump` / `br` shapes),
%% exactly as xa-air-opt-blk-succs-args lists them, without its bookkeeping tuple; 'slow for a `sw-arm` or a third
%% distinct target.
xa_air_opt_blk_succs_2(Args, Blkidx, S1, S2) ->
    case (Args =:= nil orelse Args =:= []) of
        true ->
            case (S1 =:= nil orelse S1 =:= []) of
                true -> nil;
                false -> case (S2 =:= nil orelse S2 =:= []) of
                    true -> [S1];
                    false -> [S1, S2]
                end
            end;
        false ->
            A = al_car(Args),
            Tag = case (is_list(A) andalso A =/= []) of
                true -> al_car(A);
                false -> nil
            end,
            case (Tag =:= 'blk-ref') of
                true -> Bid = maps:get(al_nth(1, A), Blkidx, nil),
                case (Bid =:= nil orelse Bid =:= []) of
                    true -> xa_air_opt_blk_succs_2(al_cdr(Args), Blkidx, S1, S2);
                    false -> case (S1 =:= nil orelse S1 =:= []) of
                        true -> xa_air_opt_blk_succs_2(al_cdr(Args), Blkidx, Bid, nil);
                        false -> case (Bid =:= S1) of
                            true -> xa_air_opt_blk_succs_2(al_cdr(Args), Blkidx, S1, S2);
                            false -> case (S2 =:= nil orelse S2 =:= []) of
                                true -> xa_air_opt_blk_succs_2(al_cdr(Args), Blkidx, S1, Bid);
                                false -> case (Bid =:= S2) of
                                    true -> xa_air_opt_blk_succs_2(al_cdr(Args), Blkidx, S1, S2);
                                    false -> slow
                                end
                            end
                        end
                    end
                end;
                false -> case (Tag =:= 'sw-arm') of
                    true -> slow;
                    false -> xa_air_opt_blk_succs_2(al_cdr(Args), Blkidx, S1, S2)
                end
            end
    end.

%% Collects a block's deduplicated successor IDs from its terminator and (only when scan-insts-p) h.catch.enter ops.
xa_air_opt_blk_succs_opt(Blk, Blkidx, ScanInstsP) ->
    Term = case al_truthy(ScanInstsP) of
        true -> nil;
        false -> xa_air_blk_term(Blk)
    end,
    Fast = case (al_truthy(ScanInstsP) orelse
        (Blkidx =:= nil orelse Blkidx =:= []) orelse
        (Term =:= nil orelse Term =:= [])) of
        true -> slow;
        false -> xa_air_opt_blk_succs_2(xa_air_term_args(Term), Blkidx, nil, nil)
    end,
    case (not (Fast =:= slow)) of
        true -> Fast;
        false -> xa_air_opt_blk_succs_gen(Blk, Blkidx, ScanInstsP)
    end.

%% General case of xa-air-opt-blk-succs-opt.
xa_air_opt_blk_succs_gen(Blk, Blkidx, ScanInstsP) ->
    case (Blkidx =:= nil orelse Blkidx =:= []) of
        true -> nil;
        false ->
            Term = xa_air_blk_term(Blk),
            Tres = case (Term =:= nil orelse Term =:= []) of
                true -> nil;
                false -> xa_air_opt_blk_succs_args(xa_air_term_args(Term), Blkidx, nil, nil, 0)
            end,
            Acc0 = case (Tres =:= nil orelse Tres =:= []) of
                true -> nil;
                false -> al_nth(0, Tres)
            end,
            Seen0 = case (Tres =:= nil orelse Tres =:= []) of
                true -> nil;
                false -> al_nth(1, Tres)
            end,
            Cnt0 = case (Tres =:= nil orelse Tres =:= []) of
                true -> 0;
                false -> al_nth(2, Tres)
            end,
            Acc = case al_truthy(ScanInstsP) of
                true ->
                    Insts = xa_air_blk_insts(Blk),
                    xa_air_opt_blk_succs_insts(Insts, 0, al_len(Insts), Blkidx, Acc0, Seen0, Cnt0);
                false -> Acc0
            end,
            case ((Acc =:= nil orelse Acc =:= []) orelse al_null(al_cdr(Acc))) of
                true -> Acc;
                false -> lists:reverse(Acc)
            end
    end.

%% Collects a block's deduplicated successor IDs directly from its terminator and any h.catch.enter ops.
xa_air_opt_blk_succs(Blk, Blkidx) ->
    xa_air_opt_blk_succs_opt(Blk, Blkidx, true).

%% Maps each reachable block ID in an RPO list to its 0-based RPO rank using direct map updates.
% !unique: M: !map, -> !map
% -spec xa_air_opt_build_rpo_num(any(), any(), map()) -> map().
xa_air_opt_build_rpo_num(Rpo, Idx, M) ->
    case (Rpo =:= nil orelse Rpo =:= []) of
        true -> M;
        false -> xa_air_opt_build_rpo_num(al_cdr(Rpo), al_wrap((Idx + 1)), al_put(M, al_car(Rpo), Idx))
    end.

%% Fills a dense RPO rank table in place: slot `b` holds block `b`'s rank (-1 when unreachable) and the last slot the
%% number of reachable blocks.
% local
% !unique: V: !i64-vec, -> !i64-vec
% -spec xa_air_opt_rn_fill(any(), integer(), list(integer())) -> list(integer()).
xa_air_opt_rn_fill(Rpo, Idx, V) ->
    case (Rpo =:= nil orelse Rpo =:= []) of
        true -> i64_vec_set(V, al_wrap((al_len(V) - 1)), Idx);
        false -> xa_air_opt_rn_fill(al_cdr(Rpo), al_wrap((Idx + 1)), i64_vec_set(V, al_car(Rpo), Idx))
    end.

%% RPO rank table of the reachable blocks `rpo` of an `nb`-block CFG: the dense table of xa-air-opt-rn-fill up to the
%% dense cap, else the block -> rank map. Read it only through xa-air-opt-rn-get, -has and -count.
% -spec xa_air_opt_rpo_rank(any(), integer()) -> any().
xa_air_opt_rpo_rank(Rpo, Nb) ->
    case (Nb =< xa_air_opt_dense_cap()) of
        true -> xa_air_opt_rn_fill(Rpo, 0, al_vec(lists:duplicate(al_wrap((Nb + 1)), -1)));
        false -> xa_air_opt_build_rpo_num(Rpo, 0, #{})
    end.

%% RPO rank of block `b` in a rank table, or nil when `b` is unreachable or not a block of the table's CFG.
xa_air_opt_rn_get(Rn, B) ->
    case (is_tuple(Rn) andalso element(1, Rn) =:= al_vec) of
        true ->
            case (is_number(B) andalso (B >= 0) andalso (B < al_wrap((al_len(Rn) - 1)))) of
                true ->
                    R = al_at(Rn, B),
                    case (R < 0) of
                        true -> nil;
                        false -> R
                    end;
                false -> nil
            end;
        false -> maps:get(B, Rn, nil)
    end.

%% True when block `b` is reachable in a rank table.
xa_air_opt_rn_has(Rn, B) ->
    case (is_tuple(Rn) andalso element(1, Rn) =:= al_vec) of
        true -> (not al_null(xa_air_opt_rn_get(Rn, B)));
        false -> maps:is_key(B, Rn)
    end.

%% Number of reachable blocks recorded in a rank table.
xa_air_opt_rn_count(Rn) ->
    case (is_tuple(Rn) andalso element(1, Rn) =:= al_vec) of
        true -> al_at(Rn, al_wrap((al_len(Rn) - 1)));
        false -> al_len(Rn)
    end.

%% The block -> rank map of a rank table, for consumers outside this module (dominator construction).
xa_air_opt_rn_map(Rpo, Rn) ->
    case (is_tuple(Rn) andalso element(1, Rn) =:= al_vec) of
        true -> xa_air_opt_build_rpo_num(Rpo, 0, #{});
        false -> Rn
    end.

%% Successor list of block `s`: computed from the block when `succs` is nil, else read from the precomputed table (a
%% vector of successor lists indexed by block id, or a block -> successors map).
xa_air_opt_succs_at(Succs, S, Blocks, Blkidx, ScanInstsP) ->
    case (Succs =:= nil orelse Succs =:= []) of
        true -> xa_air_opt_blk_succs_opt(al_at(Blocks, S), Blkidx, ScanInstsP);
        false -> case (is_tuple(Succs) andalso element(1, Succs) =:= al_vec) of
            true -> al_at(Succs, S);
            false -> maps:get(S, Succs, nil)
        end
    end.

%% Iterative postorder DFS with dense visitation marks. The current cursor stays in arguments;
%% a saved frame whose last successor is being visited needs only its block ID.
% local
% !unique: Seen: !i64-vec
% -spec xa_air_opt_rpo_dfs_dense(any(), any(), any(), list(integer()), any(), any(), any(), any(), any()) -> any().
xa_air_opt_rpo_dfs_dense(B, Edges, Parents, Seen, Post, Blocks, Blkidx, ScanInstsP, Succs) ->
    case (Edges =:= nil orelse Edges =:= []) of
        true ->
            Next = al_cons(B, Post),
            case (Parents =:= nil orelse Parents =:= []) of
                true -> Next;
                false ->
                    Frame = al_car(Parents),
                    case (is_list(Frame) andalso Frame =/= []) of
                        true ->
                            xa_air_opt_rpo_dfs_dense(
                                al_car(Frame),
                                al_cdr(Frame),
                                al_cdr(Parents),
                                Seen,
                                Next,
                                Blocks,
                                Blkidx,
                                ScanInstsP,
                                Succs
                            );
                        false -> xa_air_opt_rpo_dfs_dense(Frame, nil, al_cdr(Parents), Seen, Next, Blocks, Blkidx, ScanInstsP, Succs)
                    end
            end;
        false ->
            S = al_car(Edges),
            More = al_cdr(Edges),
            case (al_at(Seen, S) =:= 0) of
                true ->
                    Ss = xa_air_opt_succs_at(Succs, S, Blocks, Blkidx, ScanInstsP),
                    xa_air_opt_rpo_dfs_dense(
                        S,
                        Ss,
                        al_cons(case (More =:= nil orelse More =:= []) of
                            true -> B;
                            false -> al_cons(B, More)
                        end, Parents),
                        i64_vec_set(Seen, S, 1),
                        Post,
                        Blocks,
                        Blkidx,
                        ScanInstsP,
                        Succs
                    );
                false -> xa_air_opt_rpo_dfs_dense(B, More, Parents, Seen, Post, Blocks, Blkidx, ScanInstsP, Succs)
            end
    end.

%% For large CFGs, build a sparse successor table instead of copying a large visitation vector in Stage 0.
% local
xa_air_opt_rpo_succs(Blocks, B, Nb, Blkidx, ScanInstsP, Acc) ->
    case (B >= Nb) of
        true -> Acc;
        false ->
            Ss = xa_air_opt_blk_succs_opt(al_at(Blocks, B), Blkidx, ScanInstsP),
            xa_air_opt_rpo_succs(
                Blocks,
                al_wrap((B + 1)),
                Nb,
                Blkidx,
                ScanInstsP,
                case (Ss =:= nil orelse Ss =:= []) of
                    true -> Acc;
                    false -> al_put(Acc, B, Ss)
                end
            )
    end.

%% Largest block or value count given a dense in-place `!i64-vec` scratch table: 4000 slots (32000 bytes) stay below the
%% 32 KiB young-generation object limit, and bound the whole-vector copy each `i64-vec-set` makes in the Stage-0 VM.
% -spec xa_air_opt_dense_cap() -> integer().
xa_air_opt_dense_cap() ->
    4000.

%% Start RPO at entry, with bounded dense scratch space and a sparse fallback for larger CFGs.
xa_air_opt_rpo_dense(Blocks, Blkidx, ScanInstsP, Succs) ->
    Nb = al_len(Blocks),
    case (Nb =< 0) of
        true -> nil;
        false ->
            S0 = xa_air_opt_succs_at(Succs, 0, Blocks, Blkidx, ScanInstsP),
            case (S0 =:= nil orelse S0 =:= []) of
                true -> [0];
                false -> case (Nb =< xa_air_opt_dense_cap()) of
                    true -> xa_air_opt_rpo_dfs_dense(
                        0,
                        S0,
                        nil,
                        i64_vec_set(al_vec(lists:duplicate(Nb, 0)), 0, 1),
                        nil,
                        Blocks,
                        Blkidx,
                        ScanInstsP,
                        Succs
                    );
                    false -> Sm = case (Succs =:= nil orelse Succs =:= []) of
                        true -> xa_air_opt_rpo_succs(Blocks, 1, Nb, Blkidx, ScanInstsP, al_put(#{}, 0, S0));
                        false -> Succs
                    end,
                    xa_air_v_dfs_rpo_loop([al_cons(0, S0)], al_put(#{}, 0, true), nil, Sm)
                end
            end
    end.

%% Computes reachable RPO ordering and block-to-RPO-rank map from entry block 0, skipping instruction scans when no handler exists.
xa_air_opt_blks_rpo_opt(Blocks, Blkidx, HasHnd) ->
    Rpo = xa_air_opt_rpo_dense(Blocks, Blkidx, HasHnd, nil),
    al_cons(Rpo, xa_air_opt_rpo_rank(Rpo, al_len(Blocks))).

%% Computes reachable RPO ordering and block-to-RPO-rank map from entry block 0 without full CFG/idom.
xa_air_opt_blks_rpo(Blocks, Blkidx) ->
    HasHnd = xa_air_opt_has_handler_p(Blocks, 0, al_len(Blocks)),
    xa_air_opt_blks_rpo_opt(Blocks, Blkidx, HasHnd).

%% Returns the reachable RPO block list and RPO rank map for an AIR function.
xa_air_opt_fn_rpo(Fn) ->
    xa_air_opt_blks_rpo(xa_air_fn_blocks(Fn), xa_air_fn_blkidx(Fn)).

%% Builds full CFG tables (succs, preds, in-edges), reachable RPO order, and immediate dominators.
xa_air_opt_blks_cfg_rpo(Blocks, Blkidx) ->
    Nb = al_len(Blocks),
    Cfg = xa_air_v_build_cfg_loop(Blocks, 0, Nb, Blkidx, #{}, #{}, #{}, #{}, #{}),
    SuccsM = al_nth(1, Cfg),
    PredsM = al_nth(2, Cfg),
    S0 = maps:get(0, SuccsM, nil),
    Rpo = xa_air_v_dfs_rpo_loop([al_cons(0, S0)], al_put(#{}, 0, true), nil, SuccsM),
    RpoNum = xa_air_opt_build_rpo_num(Rpo, 0, #{}),
    Idom = xa_air_v_compute_idom_loop(Rpo, PredsM, al_put(#{}, 0, 0), RpoNum),
    [Cfg, Rpo, RpoNum, Idom].

%% Successor-list vector and predecessor map of blocks `b` down to 0 using `!map`, skipping catch scans without handlers.
% !unique: PredsM: !map
% -spec xa_air_opt_pri_loop(any(), integer(), any(), any(), any(), map()) -> any().
xa_air_opt_pri_loop(Blocks, B, Blkidx, HasHnd, SuccAcc, PredsM) ->
    case (B < 0) of
        true -> al_cons(xa_air_list_to_vec(SuccAcc), PredsM);
        false ->
            Blk = al_at(Blocks, B),
            Term = xa_air_blk_term(Blk),
            Tedges = case (Term =:= nil orelse Term =:= []) of
                true -> nil;
                false -> xa_air_v_term_edges_loop(xa_air_term_args(Term), Blkidx, nil)
            end,
            Alledges = case al_truthy(HasHnd) of
                true ->
                    Insts = xa_air_blk_insts(Blk),
                    Cres = xa_air_v_catch_edges_insts(Insts, 0, xa_air_v_ninsts(Insts), Blkidx, nil, nil),
                    case (Cres =:= nil orelse Cres =:= []) of
                        true -> Tedges;
                        false -> xa_append_fast(Tedges, al_car(Cres))
                    end;
                false -> Tedges
            end,
            Succs = xa_air_v_edges_to_succs(Alledges, nil),
            xa_air_opt_pri_loop(
                Blocks,
                al_wrap((B - 1)),
                Blkidx,
                HasHnd,
                al_cons(Succs, SuccAcc),
                xa_air_opt_add_preds_u(B, Succs, PredsM)
            )
    end.

%% `(preds-m rpo idom)` of xa-air-opt-blks-cfg-rpo (its `(nth 2 (nth 0 r))`, `(nth 1 r)` and `(nth 3 r)`), without the
%% edge, incoming-edge and handler-target tables, and with a dense RPO walk up to the dense cap.
xa_air_opt_blks_pri(Blocks, Blkidx) ->
    Nb = al_len(Blocks),
    case (Nb > xa_air_opt_dense_cap()) of
        true ->
            Cr = xa_air_opt_blks_cfg_rpo(Blocks, Blkidx),
            [al_nth(2, al_nth(0, Cr)), al_nth(1, Cr), al_nth(3, Cr)];
        false ->
            HasHnd = xa_air_opt_has_handler_p(Blocks, 0, Nb),
            Sp = xa_air_opt_pri_loop(Blocks, al_wrap((Nb - 1)), Blkidx, HasHnd, nil, #{}),
            PredsM = al_cdr(Sp),
            Rpo = xa_air_opt_rpo_dense(Blocks, Blkidx, HasHnd, al_car(Sp)),
            Idom = xa_air_opt_idom_dense(Rpo, PredsM, Nb, xa_air_opt_rpo_rank(Rpo, Nb)),
            [PredsM, Rpo, Idom]
    end.

%% Returns full CFG, RPO, and immediate-dominator tables for an AIR function.
xa_air_opt_fn_cfg_rpo(Fn) ->
    xa_air_opt_blks_cfg_rpo(xa_air_fn_blocks(Fn), xa_air_fn_blkidx(Fn)).

%% Remaps an RPO list of old block IDs through an old-to-new ID table (a map, or the dense table of
%% xa-air-opt-idm-fill), dropping omitted blocks in O(B).
xa_air_opt_remap_rpo(Rpo, IdMap, Acc) ->
    case (Rpo =:= nil orelse Rpo =:= []) of
        true -> lists:reverse(Acc);
        false -> case (is_tuple(IdMap) andalso element(1, IdMap) =:= al_vec) of
            true -> Nid = al_at(IdMap, al_car(Rpo)),
            xa_air_opt_remap_rpo(
                al_cdr(Rpo),
                IdMap,
                case (Nid < 0) of
                    true -> Acc;
                    false -> al_cons(Nid, Acc)
                end
            );
            false -> Nid_1 = maps:get(al_car(Rpo), IdMap, nil),
            xa_air_opt_remap_rpo(
                al_cdr(Rpo),
                IdMap,
                case (Nid_1 =:= nil orelse Nid_1 =:= []) of
                    true -> Acc;
                    false -> al_cons(Nid_1, Acc)
                end
            )
        end
    end.

%% Fills the dense old -> new block ID table of a compaction that keeps block 0 and every reachable block not in
%% `absorbed` (nil for none), numbering kept blocks contiguously in index order; -1 marks a dropped block.
% local
% !unique: V: !i64-vec, -> !i64-vec
% -spec xa_air_opt_idm_fill(integer(), integer(), any(), any(), integer(), list(integer())) -> list(integer()).
xa_air_opt_idm_fill(B, Nb, RpoNum, Absorbed, Next, V) ->
    case (B >= Nb) of
        true -> V;
        false -> case (((B =:= 0) orelse al_truthy(xa_air_opt_rn_has(RpoNum, B))) andalso
            ((Absorbed =:= nil orelse Absorbed =:= []) orelse (not maps:is_key(B, Absorbed)))) of
            true -> xa_air_opt_idm_fill(
                al_wrap((B + 1)),
                Nb,
                RpoNum,
                Absorbed,
                al_wrap((Next + 1)),
                i64_vec_set(V, B, Next)
            );
            false -> xa_air_opt_idm_fill(al_wrap((B + 1)), Nb, RpoNum, Absorbed, Next, V)
        end
    end.

%% Old -> new block ID table for a compaction (see xa-air-opt-idm-fill): dense up to the dense cap, else the map the
%% renumbering loop built.
% -spec xa_air_opt_idm_table(integer(), any(), any(), any()) -> any().
xa_air_opt_idm_table(Nb, RpoNum, Absorbed, IdMap) ->
    case (Nb =< xa_air_opt_dense_cap()) of
        true -> xa_air_opt_idm_fill(0, Nb, RpoNum, Absorbed, 0, al_vec(lists:duplicate(Nb, -1)));
        false -> IdMap
    end.

%% Initial old -> new ID map of a renumbering loop: none when xa-air-opt-idm-table rebuilds a dense table afterwards.
% -spec xa_air_opt_idm_init(integer()) -> any().
xa_air_opt_idm_init(Nb) ->
    case (Nb =< xa_air_opt_dense_cap()) of
        true -> nil;
        false -> #{}
    end.

%% Retains entry block 0 and reachable blocks while renumbering contiguously and recording old-to-new IDs in one pass
%% (only into a non-nil `id-map`).
xa_air_opt_prune_renum_loop(Blocks, B, Nb, RpoNum, NextId, BlkAcc, Blkidx, IdMap) ->
    case (B >= Nb) of
        true -> [xa_air_list_to_vec(lists:reverse(BlkAcc)), Blkidx, IdMap];
        false -> case ((B =:= 0) orelse al_truthy(xa_air_opt_rn_has(RpoNum, B))) of
            true -> Blk0 = al_at(Blocks, B),
            Bname = xa_air_blk_name(Blk0),
            Nblk = case (B =:= NextId) of
                true -> Blk0;
                false ->
                    xa_air_mk_blk(
                        NextId,
                        Bname,
                        xa_air_blk_params(Blk0),
                        xa_air_blk_insts(Blk0),
                        xa_air_blk_term(Blk0),
                        xa_air_blk_attrs(Blk0)
                    )
            end,
            xa_air_opt_prune_renum_loop(
                Blocks,
                al_wrap((B + 1)),
                Nb,
                RpoNum,
                al_wrap((NextId + 1)),
                al_cons(Nblk, BlkAcc),
                al_put(Blkidx, Bname, NextId),
                case (IdMap =:= nil orelse IdMap =:= []) of
                    true -> nil;
                    false -> al_put(IdMap, B, NextId)
                end
            );
            false -> xa_air_opt_prune_renum_loop(Blocks, al_wrap((B + 1)), Nb, RpoNum, NextId, BlkAcc, Blkidx, IdMap)
        end
    end.

%% Drops CFG-unreachable blocks via RPO reachability and renumbers surviving blocks in-place, preserving mapped RPO.
xa_air_opt_prune_unreachable_with_rpo(Blocks, Blkidx, RrOpt) ->
    Nb = al_len(Blocks),
    case (Nb =< 1) of
        true ->
            [
                Blocks,
                Blkidx,
                nil,
                case (Nb =:= 1) of
                    true -> [0];
                    false -> nil
                end
            ];
        false ->
            Rr0 = case (RrOpt =:= nil orelse RrOpt =:= []) of
                true -> xa_air_opt_blks_rpo(Blocks, Blkidx);
                false -> RrOpt
            end,
            Rr = case ((xa_air_opt_rn_count(al_cdr(Rr0)) < Nb) andalso
                al_truthy(xa_air_opt_rpo_has_hcase_p(al_car(Rr0), Blocks))) of
                true -> xa_air_opt_blks_rpo_opt(Blocks, Blkidx, true);
                false -> Rr0
            end,
            Rpo = al_car(Rr),
            RpoNum = al_cdr(Rr),
            case (xa_air_opt_rn_count(RpoNum) =:= Nb) of
                true -> [Blocks, Blkidx, nil, Rpo];
                false ->
                    Pr = xa_air_opt_prune_renum_loop(Blocks, 0, Nb, RpoNum, 0, nil, #{}, xa_air_opt_idm_init(Nb)),
                    Nrpo = xa_air_opt_remap_rpo(Rpo, xa_air_opt_idm_table(Nb, RpoNum, nil, al_nth(2, Pr)), nil),
                    [al_nth(0, Pr), al_nth(1, Pr), true, Nrpo]
            end
    end.

%% Prunes unreachable blocks without a precomputed RPO, returning `(blocks blkidx changed-p)`.
xa_air_opt_prune_unreachable_core(Blocks, Blkidx) ->
    Pr = xa_air_opt_prune_unreachable_with_rpo(Blocks, Blkidx, nil),
    [al_nth(0, Pr), al_nth(1, Pr), al_nth(2, Pr)].

%% Prunes unreachable blocks from an AIR function and rebuilds metadata when blocks are removed.
xa_air_opt_prune_unreachable(Fn) ->
    Blocks = xa_air_fn_blocks(Fn),
    Pr = xa_air_opt_prune_unreachable_core(Blocks, xa_air_fn_blkidx(Fn)),
    case al_null(al_nth(2, Pr)) of
        true -> Fn;
        false -> xa_air_opt_rebuild_fn(Fn, al_nth(0, Pr))
    end.

%% Effect-safe DCE (shared between H and L)
%% Computes an instruction's effects using the descriptor already looked up by the caller.
% -spec xa_air_opt_inst_eff_with_info(any(), list()) -> integer().
xa_air_opt_inst_eff_with_info(Inst, Info) ->
    Attrs = xa_air_inst_attrs(Inst),
    OpEff = xa_air_v_op_eff(Info),
    case (Attrs =:= nil orelse Attrs =:= []) of
        true -> OpEff;
        false -> (OpEff bor al_cdr(xa_air_v_attr_eff_mask(Attrs, 0, nil)))
    end.

%% Computes base and explicit effects; unknown opcodes conservatively have every effect.
% -spec xa_air_opt_inst_eff_mask(any()) -> integer().
xa_air_opt_inst_eff_mask(Inst) ->
    Info = xa_air_op_info(xa_air_inst_op(Inst)),
    case (Info =:= nil orelse Info =:= []) of
        true -> 511;
        false -> xa_air_opt_inst_eff_with_info(Inst, Info)
    end.

%% Identifies scoping/tagging ops (l.tag, catch/arena enter/exit, h.fuel) that DCE must never remove.
% -spec xa_air_opt_protected_op_p(string()) -> boolean().
xa_air_opt_protected_op_p(Opstr) ->
    ((Opstr =:= "l.tag") orelse
        (Opstr =:= "h.catch.enter") orelse
        (Opstr =:= "h.catch.exit") orelse
        (Opstr =:= "h.arena.enter") orelse
        (Opstr =:= "h.arena.exit") orelse
        (Opstr =:= "h.fuel")).

%% Fast-path predicate for 0-effect, non-protected AIR-H/AIR-L ops that DCE may drop when unused and unattributed.
xa_air_opt_dce_pure_fast_p(Opstr) ->
    case (al_len(Opstr) < 3) of
        true -> nil;
        false ->
            C0 = al_at(Opstr, 0),
            C2 = al_at(Opstr, 2),
            case (C0 =:= 104) of
                true -> (((C2 =:= 99) andalso (Opstr =:= "h.const")) orelse
                    ((C2 =:= 105) andalso (Opstr =:= "h.is")) orelse
                    ((C2 =:= 110) andalso (Opstr =:= "h.null?")));
                false -> case (not (C0 =:= 108)) of
                    true -> nil;
                    false -> case (C2 =:= 97) of
                        true -> ((Opstr =:= "l.add") orelse (Opstr =:= "l.and"));
                        false -> case (C2 =:= 101) of
                            true -> (Opstr =:= "l.eq");
                            false -> case (C2 =:= 102) of
                                true -> (Opstr =:= "l.fix.word");
                                false -> case (C2 =:= 103) of
                                    true -> ((Opstr =:= "l.gt") orelse (Opstr =:= "l.ge"));
                                    false -> case (C2 =:= 108) of
                                        true -> ((Opstr =:= "l.lt") orelse (Opstr =:= "l.le"));
                                        false -> case (C2 =:= 109) of
                                            true -> (Opstr =:= "l.mul");
                                            false -> case (C2 =:= 110) of
                                                true -> ((Opstr =:= "l.ne") orelse (Opstr =:= "l.neg") orelse (Opstr =:= "l.not"));
                                                false -> case (C2 =:= 111) of
                                                    true -> (Opstr =:= "l.or");
                                                    false -> case (C2 =:= 115) of
                                                        true -> ((Opstr =:= "l.sub") orelse
                                                            (Opstr =:= "l.shl") orelse
                                                            (Opstr =:= "l.shr") orelse
                                                            (Opstr =:= "l.sar") orelse
                                                            (Opstr =:= "l.select") orelse
                                                            (Opstr =:= "l.sext"));
                                                        false -> case (C2 =:= 117) of
                                                            true -> ((Opstr =:= "l.ult") orelse
                                                                (Opstr =:= "l.ule") orelse
                                                                (Opstr =:= "l.ugt") orelse
                                                                (Opstr =:= "l.uge"));
                                                            false -> case (C2 =:= 118) of
                                                                true -> (Opstr =:= "l.val.bits");
                                                                false -> case (C2 =:= 120) of
                                                                    true -> (Opstr =:= "l.xor");
                                                                    false -> case (C2 =:= 122) of
                                                                        true -> (Opstr =:= "l.zext");
                                                                        false -> nil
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
                end
            end
    end.

%% Tests effects only after all destinations are known dead; retain every original DCE exclusion.
% local
xa_air_opt_dce_dead_effects_p(Inst, Single) ->
    Op = xa_air_inst_op(Inst),
    Opstr = case is_list(Op) of
        true -> Op;
        false -> al_str(Op)
    end,
    case case al_truthy(Single) of
        true ->
            case al_null(xa_air_inst_attrs(Inst)) of
                true ->
                    xa_air_opt_dce_pure_fast_p(Opstr);
                false -> nil
            end;
        false -> nil
    end of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            ((not al_truthy(xa_air_opt_protected_op_p(Opstr))) andalso
                ((xa_air_opt_inst_eff_mask(Inst) band 510) =:= 0))
    end.

%% Checks whether an instruction is dead and effect-safe to drop: non-protected, no non-read
%% effects (mask & 510 == 0), at least one destination, and zero remaining destination uses.
% -spec xa_air_opt_dce_droppable_p(any(), xa_air_opt_use_map()) -> boolean().
xa_air_opt_dce_droppable_p(Inst, UsesM) ->
    Dsts = xa_air_inst_dsts(Inst),
    case (Dsts =:= nil orelse Dsts =:= []) of
        true -> nil;
        false -> case al_null(al_cdr(Dsts)) of
            true -> case (not maps:is_key(al_car(al_car(Dsts)), UsesM)) of
                true ->
                    xa_air_opt_dce_dead_effects_p(Inst, true);
                false -> nil
            end;
            false -> case al_truthy(xa_air_opt_all_dsts_unused_p(Dsts, UsesM)) of
                true ->
                    xa_air_opt_dce_dead_effects_p(Inst, nil);
                false -> nil
            end
        end
    end.

%% Verifies that none of an instruction's destination SSA names appear in the live use-count map.
% -spec xa_air_opt_all_dsts_unused_p(list(), xa_air_opt_use_map()) -> boolean().
xa_air_opt_all_dsts_unused_p(Dsts, UsesM) ->
    case (Dsts =:= nil orelse Dsts =:= []) of
        true -> true;
        false -> case maps:is_key(xa_air_v_dst_name(al_car(Dsts)), UsesM) of
            true -> nil;
            false -> xa_air_opt_all_dsts_unused_p(al_cdr(Dsts), UsesM)
        end
    end.

%% Counts uses directly from a worklist, without projecting a second list of SSA names.
% -spec xa_air_opt_count_uses_ops(list(), xa_air_opt_use_map()) -> xa_air_opt_use_map().
xa_air_opt_count_uses_ops(Wl, UsesM) ->
    case (Wl =:= nil orelse Wl =:= []) of
        true -> UsesM;
        false ->
            Op = al_car(Wl),
            Rem = al_cdr(Wl),
            case (not (is_list(Op) andalso Op =/= [])) of
                true -> xa_air_opt_count_uses_ops(Rem, UsesM);
                false ->
                    Tag = al_car(Op),
                    case (Tag =:= var) of
                        true -> V = al_car(al_cdr(Op)),
                        C0 = maps:get(V, UsesM, nil),
                        xa_air_opt_count_uses_ops(
                            Rem,
                            al_put(UsesM, V, case (C0 =:= nil orelse C0 =:= []) of
                                true -> 1;
                                false -> al_wrap((C0 + 1))
                            end)
                        );
                        false -> case (Tag =:= 'blk-ref') of
                            true -> Args = al_nth(2, Op),
                            xa_air_opt_count_uses_ops(
                                case (Rem =:= nil orelse Rem =:= []) of
                                    true -> Args;
                                    false -> xa_rev_prepend(Args, Rem)
                                end,
                                UsesM
                            );
                            false -> case (Tag =:= 'sw-arm') of
                                true -> Bref = al_nth(2, Op),
                                case ((is_list(Bref) andalso Bref =/= []) andalso (al_car(Bref) =:= 'blk-ref')) of
                                    true ->
                                        Args_1 = al_nth(2, Bref),
                                        xa_air_opt_count_uses_ops(
                                            case (Rem =:= nil orelse Rem =:= []) of
                                                true -> Args_1;
                                                false -> xa_rev_prepend(Args_1, Rem)
                                            end,
                                            UsesM
                                        );
                                    false -> xa_air_opt_count_uses_ops(Rem, UsesM)
                                end;
                                false -> xa_air_opt_count_uses_ops(Rem, UsesM)
                            end
                        end
                    end
            end
    end.

%% Increments use counts in the live use-count map for each SSA variable referenced by an op.
% -spec xa_air_opt_inc_vars_uses(xa_air_opt_str_list(), xa_air_opt_use_map()) -> xa_air_opt_use_map().
xa_air_opt_inc_vars_uses(Vars, UsesM) ->
    case (Vars =:= nil orelse Vars =:= []) of
        true -> UsesM;
        false ->
            V = al_car(Vars),
            C0 = maps:get(V, UsesM, nil),
            C = case (C0 =:= nil orelse C0 =:= []) of
                true -> 1;
                false -> al_wrap((C0 + 1))
            end,
            xa_air_opt_inc_vars_uses(al_cdr(Vars), al_put(UsesM, V, C))
    end.

%% Decrements operand use counts when DCE drops an instruction, deleting entries that hit zero
%% so newly dead upstream definitions are exposed within the same backward sweep.
% -spec xa_air_opt_dec_vars_uses(xa_air_opt_str_list(), xa_air_opt_use_map()) -> xa_air_opt_use_map().
xa_air_opt_dec_vars_uses(Vars, UsesM) ->
    case (Vars =:= nil orelse Vars =:= []) of
        true -> UsesM;
        false ->
            V = al_car(Vars),
            C = maps:get(V, UsesM, nil),
            case (C =:= nil orelse C =:= []) of
                true -> xa_air_opt_dec_vars_uses(al_cdr(Vars), UsesM);
                false ->
                    xa_air_opt_dec_vars_uses(
                        al_cdr(Vars),
                        case (C =< 1) of
                            true -> maps:remove(V, UsesM);
                            false -> al_put(UsesM, V, al_wrap((C - 1)))
                        end
                    )
            end
    end.

%% Accumulates SSA variable use counts across all instructions in a basic block without intermediate list allocation.
% -spec xa_air_opt_count_uses_insts(list(), integer(), integer(), xa_air_opt_use_map()) -> xa_air_opt_use_map().
xa_air_opt_count_uses_insts(Insts, I, N, UsesM) ->
    case (I >= N) of
        true -> UsesM;
        false ->
            xa_air_opt_count_uses_insts(
                Insts,
                al_wrap((I + 1)),
                N,
                xa_air_opt_count_uses_ops(xa_air_inst_args(al_at(Insts, I)), UsesM)
            )
    end.

%% Computes whole-function SSA variable use counts across all instructions and terminators.
% -spec xa_air_opt_count_uses_blks(list(), integer(), integer(), xa_air_opt_use_map()) -> xa_air_opt_use_map().
xa_air_opt_count_uses_blks(Blocks, B, Nb, UsesM) ->
    case (B >= Nb) of
        true -> UsesM;
        false ->
            Blk = al_at(Blocks, B),
            Insts = xa_air_blk_insts(Blk),
            Term = xa_air_blk_term(Blk),
            U1 = xa_air_opt_count_uses_insts(Insts, 0, al_len(Insts), UsesM),
            U2 = case (Term =:= nil orelse Term =:= []) of
                true -> U1;
                false -> xa_air_opt_count_uses_ops(xa_air_term_args(Term), U1)
            end,
            xa_air_opt_count_uses_blks(Blocks, al_wrap((B + 1)), Nb, U2)
    end.

%% Decrements SSA variable use counts directly from an operand worklist (descending into blk-ref and sw-arm args)
%% without allocating an intermediate var list, deleting entries that hit zero to expose upstream dead ops immediately.
% -spec xa_air_opt_dec_uses_ops(list(), xa_air_opt_use_map()) -> xa_air_opt_use_map().
xa_air_opt_dec_uses_ops(Wl, UsesM) ->
    case (Wl =:= nil orelse Wl =:= []) of
        true -> UsesM;
        false ->
            Op = al_car(Wl),
            Rem = al_cdr(Wl),
            case (not (is_list(Op) andalso Op =/= [])) of
                true -> xa_air_opt_dec_uses_ops(Rem, UsesM);
                false ->
                    Tag = al_car(Op),
                    case (Tag =:= var) of
                        true -> V = al_car(al_cdr(Op)),
                        C = maps:get(V, UsesM, nil),
                        case (C =:= nil orelse C =:= []) of
                            true -> xa_air_opt_dec_uses_ops(Rem, UsesM);
                            false ->
                                xa_air_opt_dec_uses_ops(
                                    Rem,
                                    case (C =< 1) of
                                        true -> maps:remove(V, UsesM);
                                        false -> al_put(UsesM, V, al_wrap((C - 1)))
                                    end
                                )
                        end;
                        false -> case (Tag =:= 'blk-ref') of
                            true -> Args = al_nth(2, Op),
                            xa_air_opt_dec_uses_ops(
                                case (Rem =:= nil orelse Rem =:= []) of
                                    true -> Args;
                                    false -> xa_rev_prepend(Args, Rem)
                                end,
                                UsesM
                            );
                            false -> case (Tag =:= 'sw-arm') of
                                true -> Bref = al_nth(2, Op),
                                case ((is_list(Bref) andalso Bref =/= []) andalso (al_car(Bref) =:= 'blk-ref')) of
                                    true ->
                                        Args_1 = al_nth(2, Bref),
                                        xa_air_opt_dec_uses_ops(
                                            case (Rem =:= nil orelse Rem =:= []) of
                                                true -> Args_1;
                                                false -> xa_rev_prepend(Args_1, Rem)
                                            end,
                                            UsesM
                                        );
                                    false -> xa_air_opt_dec_uses_ops(Rem, UsesM)
                                end;
                                false -> xa_air_opt_dec_uses_ops(Rem, UsesM)
                            end
                        end
                    end
            end
    end.

%% Sweeps a block's instructions backwards, deleting dead effect-safe ops and updating use counts.
%% Skips the untouched suffix until the first deletion, then builds only the shortened vector.
% -spec xa_air_opt_dce_filter_rev(list(), integer(), xa_air_opt_use_map(), list(), boolean()) -> list().
xa_air_opt_dce_filter_rev(Insts, I, UsesM, Acc, Changed) ->
    case (I < 0) of
        true ->
            [
                case al_truthy(Changed) of
                    true -> xa_air_list_to_vec(Acc);
                    false -> Insts
                end,
                UsesM,
                Changed
            ];
        false ->
            Ins = al_at(Insts, I),
            case al_truthy(xa_air_opt_dce_droppable_p(Ins, UsesM)) of
                true ->
                    xa_air_opt_dce_filter_rev(
                        Insts,
                        al_wrap((I - 1)),
                        xa_air_opt_dec_uses_ops(xa_air_inst_args(Ins), UsesM),
                        case al_truthy(Changed) of
                            true -> Acc;
                            false -> xa_air_opt_dce_copy_suffix(Insts, al_wrap((I + 1)), al_wrap((al_len(Insts) - 1)), nil)
                        end,
                        true
                    );
                false ->
                    xa_air_opt_dce_filter_rev(
                        Insts,
                        al_wrap((I - 1)),
                        UsesM,
                        case al_truthy(Changed) of
                            true -> al_cons(Ins, Acc);
                            false -> nil
                        end,
                        Changed
                    )
            end
    end.

%% Copies the already-checked suffix only when a DCE deletion requires a new vector.
% -spec xa_air_opt_dce_copy_suffix(list(), integer(), integer(), list()) -> list().
xa_air_opt_dce_copy_suffix(Insts, Start, I, Acc) ->
    case (I < Start) of
        true -> Acc;
        false -> xa_air_opt_dce_copy_suffix(Insts, Start, al_wrap((I - 1)), al_cons(al_at(Insts, I), Acc))
    end.

%% Runs one reverse-RPO backward DCE sweep over blocks so cascading dead chains collapse in one pass.
% -spec xa_air_opt_dce_rev_rpo_blks(xa_air_opt_int_list(), list(), xa_air_opt_use_map(), map(), boolean()) -> list().
xa_air_opt_dce_rev_rpo_blks(RevRpo, Blocks, UsesM, BlksM, Changed) ->
    case (RevRpo =:= nil orelse RevRpo =:= []) of
        true -> [BlksM, UsesM, Changed];
        false ->
            B = al_car(RevRpo),
            Blk = al_at(Blocks, B),
            Insts = xa_air_blk_insts(Blk),
            N = al_len(Insts),
            case (N =:= 0) of
                true -> xa_air_opt_dce_rev_rpo_blks(al_cdr(RevRpo), Blocks, UsesM, BlksM, Changed);
                false ->
                    Fr = xa_air_opt_dce_filter_rev(Insts, al_wrap((N - 1)), UsesM, nil, nil),
                    Ninsts = al_nth(0, Fr),
                    Uses1 = al_nth(1, Fr),
                    Bchg = al_nth(2, Fr),
                    NblksM = case (Bchg =:= nil orelse Bchg =:= []) of
                        true -> BlksM;
                        false ->
                            al_put(BlksM, B, xa_air_mk_blk(
    xa_air_blk_id(Blk),
    xa_air_blk_name(Blk),
    xa_air_blk_params(Blk),
    Ninsts,
    xa_air_blk_term(Blk),
    xa_air_blk_attrs(Blk)
))
                    end,
                    xa_air_opt_dce_rev_rpo_blks(
                        al_cdr(RevRpo),
                        Blocks,
                        Uses1,
                        NblksM,
                        case Changed of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> Bchg end
                    )
            end
    end.

%% Runs one backward DCE sweep in reverse block-index order, rebuilding the block vector directly.
% -spec xa_air_opt_dce_rev_idx_blks(list(), integer(), xa_air_opt_use_map(), list(), boolean()) -> {any(), any()}.
xa_air_opt_dce_rev_idx_blks(Blocks, B, UsesM, Acc, Changed) ->
    case (B < 0) of
        true -> al_cons(xa_air_list_to_vec(Acc), Changed);
        false ->
            Blk = al_at(Blocks, B),
            Insts = xa_air_blk_insts(Blk),
            N = al_len(Insts),
            case (N =:= 0) of
                true -> xa_air_opt_dce_rev_idx_blks(Blocks, al_wrap((B - 1)), UsesM, al_cons(Blk, Acc), Changed);
                false ->
                    Fr = xa_air_opt_dce_filter_rev(Insts, al_wrap((N - 1)), UsesM, nil, nil),
                    Ninsts = al_nth(0, Fr),
                    Uses1 = al_nth(1, Fr),
                    Bchg = al_nth(2, Fr),
                    Nblk = case (Bchg =:= nil orelse Bchg =:= []) of
                        true -> Blk;
                        false ->
                            xa_air_mk_blk(
                                xa_air_blk_id(Blk),
                                xa_air_blk_name(Blk),
                                xa_air_blk_params(Blk),
                                Ninsts,
                                xa_air_blk_term(Blk),
                                xa_air_blk_attrs(Blk)
                            )
                    end,
                    xa_air_opt_dce_rev_idx_blks(
                        Blocks,
                        al_wrap((B - 1)),
                        Uses1,
                        al_cons(Nblk, Acc),
                        case Changed of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> Bchg end
                    )
            end
    end.

%% Iterates reverse-index DCE up to a fixed pass limit until reaching a fixed point.
% -spec xa_air_opt_dce_loop_st(list(), integer(), boolean()) -> {any(), any()}.
xa_air_opt_dce_loop_st(Blocks, RemIters, AnyChanged) ->
    case (RemIters =< 0) of
        true -> al_cons(Blocks, AnyChanged);
        false ->
            Nb = al_len(Blocks),
            UsesM = xa_air_opt_count_uses_blks(Blocks, 0, Nb, #{}),
            Pr = xa_air_opt_dce_rev_idx_blks(Blocks, al_wrap((Nb - 1)), UsesM, nil, nil),
            case al_null(al_cdr(Pr)) of
                true -> al_cons(Blocks, AnyChanged);
                false -> xa_air_opt_dce_loop_st(al_car(Pr), al_wrap((RemIters - 1)), true)
            end
    end.

%% Runs bounded reverse-index DCE and returns only the resulting block vector.
% -spec xa_air_opt_dce_loop(list(), integer()) -> list().
xa_air_opt_dce_loop(Blocks, RemIters) ->
    al_car(xa_air_opt_dce_loop_st(Blocks, RemIters, nil)).

%% Fact matching & disjointness helpers shared by AIR-H, GVN and AIR-L.
%% Converts an AIR-H check kind name into its canonical fact form ("fix" or ("kind" k)).
xa_air_opt_h_kind_to_fact(K) ->
    case (K =:= "fix") of
        true -> "fix";
        false -> case (not al_null(xa_air_kind_info(K))) of
            true -> ["kind", K];
            false -> nil
        end
    end.

%% Extracts the low-3-bit runtime value tag (0..7) implied by a single fact, or -1 if unknown.
xa_air_opt_h_fact_tag(F) ->
    case (F =:= "fix") of
        true -> 0;
        false -> case ((is_list(F) andalso F =/= []) andalso (al_car(F) =:= "tag")) of
            true -> al_nth(1, F);
            false -> case ((is_list(F) andalso F =/= []) andalso (al_car(F) =:= "kind")) of
                true -> Ki = xa_air_kind_info(al_nth(1, F)),
                case (Ki =:= nil orelse Ki =:= []) of
                    true -> -1;
                    false -> al_nth(1, Ki)
                end;
                false -> -1
            end
        end
    end.

%% Returns the first concrete runtime value tag implied by a fact list, or -1 if none.
xa_air_opt_h_facts_known_tag(Flist) ->
    case (Flist =:= nil orelse Flist =:= []) of
        true -> -1;
        false ->
            Tg = xa_air_opt_h_fact_tag(al_car(Flist)),
            case (Tg >= 0) of
                true -> Tg;
                false -> xa_air_opt_h_facts_known_tag(al_cdr(Flist))
            end
    end.

%% Extracts the first explicit ("kind" k) entry from a fact list, or nil if absent.
xa_air_opt_h_facts_known_kind(Flist) ->
    case (Flist =:= nil orelse Flist =:= []) of
        true -> nil;
        false ->
            F = al_car(Flist),
            case ((is_list(F) andalso F =/= []) andalso (al_car(F) =:= "kind")) of
                true -> al_nth(1, F);
                false -> xa_air_opt_h_facts_known_kind(al_cdr(Flist))
            end
    end.

%% Normalizes shorthand AIR-H kind aliases (str/sym/clo/struct) to canonical kind names.
xa_air_opt_h_kind_norm(K) ->
    case (K =:= "str") of
        true -> "string";
        false -> case (K =:= "sym") of
            true -> "symbol";
            false -> case (K =:= "clo") of
                true -> "closure";
                false -> case (K =:= "struct") of
                    true -> "vec";
                    false -> K
                end
            end
        end
    end.

%% Checks whether a kind belongs to the vec family (vec, raw-f64-struct, or raw-i64-struct).
xa_air_opt_h_vec_subkind_p(K) ->
    Kn = xa_air_opt_h_kind_norm(K),
    ((Kn =:= "vec") orelse (Kn =:= "raw-f64-struct") orelse (Kn =:= "raw-i64-struct")).

%% Maps a normalized AIR-H kind name to its runtime 3-bit value tag, or -1 if union/unknown.
xa_air_opt_h_kind_tag(K) ->
    Kn = xa_air_opt_h_kind_norm(K),
    case (Kn =:= "fix") of
        true -> 0;
        false -> case (Kn =:= "nil") of
            true -> 7;
            false -> Ki = xa_air_kind_info(Kn),
            case (Ki =:= nil orelse Ki =:= []) of
                true -> -1;
                false -> al_nth(1, Ki)
            end
        end
    end.

%% Verifies that a kind name is recognized (concrete tag or number/list union) before claiming disjointness.
xa_air_opt_h_known_kind_p(K) ->
    Kn = xa_air_opt_h_kind_norm(K),
    ((Kn =:= "number") orelse (Kn =:= "list") orelse (xa_air_opt_h_kind_tag(Kn) >= 0)).

%% Tests whether a proven kind satisfies a target kind check, respecting vec/list/number subkinds.
xa_air_opt_h_kind_satisfy_p(Kk, Kind) ->
    K1 = xa_air_opt_h_kind_norm(Kk),
    K2 = xa_air_opt_h_kind_norm(Kind),
    case (K1 =:= K2) of
        true -> true;
        false -> case (K2 =:= "vec") of
            true -> xa_air_opt_h_vec_subkind_p(K1);
            false -> case (K2 =:= "list") of
                true -> ((K1 =:= "pair") orelse (K1 =:= "nil"));
                false -> case (K2 =:= "number") of
                    true -> ((K1 =:= "fix") orelse (K1 =:= "bigint") orelse (K1 =:= "f64"));
                    false -> nil
                end
            end
        end
    end.

%% Tests whether a single proven fact ("fix", tag, or kind) entails a target kind check.
xa_air_opt_h_fact_satisfy_p(F, Kind) ->
    K2 = xa_air_opt_h_kind_norm(Kind),
    case (F =:= "fix") of
        true -> ((K2 =:= "fix") orelse (K2 =:= "number"));
        false -> case ((is_list(F) andalso F =/= []) andalso (al_car(F) =:= "tag")) of
            true -> Tg = al_nth(1, F),
            case (Tg =:= 0) of
                true -> ((K2 =:= "fix") orelse (K2 =:= "number"));
                false -> case (Tg =:= 1) of
                    true -> ((K2 =:= "pair") orelse (K2 =:= "list"));
                    false -> case (Tg =:= 2) of
                        true -> (K2 =:= "string");
                        false -> case (Tg =:= 3) of
                            true -> (K2 =:= "symbol");
                            false -> case (Tg =:= 4) of
                                true -> (K2 =:= "closure");
                                false -> case (Tg =:= 6) of
                                    true -> ((K2 =:= "bigint") orelse (K2 =:= "number"));
                                    false -> case (Tg =:= 7) of
                                        true -> ((K2 =:= "list") orelse (K2 =:= "nil"));
                                        false -> nil
                                    end
                                end
                            end
                        end
                    end
                end
            end;
            false -> case ((is_list(F) andalso F =/= []) andalso (al_car(F) =:= "kind")) of
                true -> xa_air_opt_h_kind_satisfy_p(al_nth(1, F), K2);
                false -> nil
            end
        end
    end.

%% Checks if any fact on a value proves a target kind, enabling h.check elision and h.is true-folding.
xa_air_opt_h_facts_satisfy_p(Flist, Kind) ->
    case (Flist =:= nil orelse Flist =:= []) of
        true -> nil;
        false -> case al_truthy(xa_air_opt_h_fact_satisfy_p(al_car(Flist), Kind)) of
            true -> true;
            false -> xa_air_opt_h_facts_satisfy_p(al_cdr(Flist), Kind)
        end
    end.

%% Tests whether two recognized AIR-H kinds are provably disjoint (handling union kinds and tag-5 subkinds)
%% so h.is can safely fold to false.
xa_air_opt_h_kind_disjoint_p(Kk, Kind) ->
    K1 = xa_air_opt_h_kind_norm(Kk),
    K2 = xa_air_opt_h_kind_norm(Kind),
    case ((not al_truthy(xa_air_opt_h_known_kind_p(K1))) orelse
        (not al_truthy(xa_air_opt_h_known_kind_p(K2)))) of
        true -> nil;
        false -> case (K1 =:= K2) of
            true -> nil;
            false -> case (K2 =:= "vec") of
                true -> (not al_truthy(xa_air_opt_h_vec_subkind_p(K1)));
                false -> case (K1 =:= "vec") of
                    true -> (not al_truthy(xa_air_opt_h_vec_subkind_p(K2)));
                    false -> case (K2 =:= "number") of
                        true -> (not ((K1 =:= "fix") orelse (K1 =:= "bigint") orelse (K1 =:= "f64")));
                        false -> case (K1 =:= "number") of
                            true -> (not ((K2 =:= "fix") orelse (K2 =:= "bigint") orelse (K2 =:= "f64")));
                            false -> case (K2 =:= "list") of
                                true -> (not ((K1 =:= "pair") orelse (K1 =:= "nil")));
                                false -> case (K1 =:= "list") of
                                    true -> (not ((K2 =:= "pair") orelse (K2 =:= "nil")));
                                    false -> Tg1 = xa_air_opt_h_kind_tag(K1),
                                    Tg2 = xa_air_opt_h_kind_tag(K2),
                                    case ((Tg1 < 0) orelse (Tg2 < 0)) of
                                        true -> nil;
                                        false -> case (not (Tg1 =:= Tg2)) of
                                            true -> true;
                                            false -> case (Tg1 =:= 5) of
                                                true -> (not (K1 =:= K2));
                                                false -> nil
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

%% Tests whether a single fact rules out a queried kind while keeping generic tag-5 heap objects conservative.
xa_air_opt_h_fact_disjoint_p(F, Kind) ->
    K2 = xa_air_opt_h_kind_norm(Kind),
    case (F =:= "fix") of
        true -> xa_air_opt_h_kind_disjoint_p("fix", K2);
        false -> case ((is_list(F) andalso F =/= []) andalso (al_car(F) =:= "kind")) of
            true -> xa_air_opt_h_kind_disjoint_p(al_nth(1, F), K2);
            false -> case ((is_list(F) andalso F =/= []) andalso (al_car(F) =:= "tag")) of
                true -> Tg = al_nth(1, F),
                case (Tg =:= 0) of
                    true -> xa_air_opt_h_kind_disjoint_p("fix", K2);
                    false -> case (Tg =:= 1) of
                        true -> xa_air_opt_h_kind_disjoint_p("pair", K2);
                        false -> case (Tg =:= 2) of
                            true -> xa_air_opt_h_kind_disjoint_p("string", K2);
                            false -> case (Tg =:= 3) of
                                true -> xa_air_opt_h_kind_disjoint_p("symbol", K2);
                                false -> case (Tg =:= 4) of
                                    true -> xa_air_opt_h_kind_disjoint_p("closure", K2);
                                    false -> case (Tg =:= 6) of
                                        true -> xa_air_opt_h_kind_disjoint_p("bigint", K2);
                                        false -> case (Tg =:= 7) of
                                            true -> xa_air_opt_h_kind_disjoint_p("nil", K2);
                                            false -> case (Tg =:= 5) of
                                                true -> case (K2 =:= "list") of
                                                    true -> true;
                                                    false -> case (K2 =:= "number") of
                                                        true -> nil;
                                                        false -> Ktg = xa_air_opt_h_kind_tag(K2),
                                                        ((Ktg >= 0) andalso (not (Ktg =:= 5)))
                                                    end
                                                end;
                                                false -> nil
                                            end
                                        end
                                    end
                                end
                            end
                        end
                    end
                end;
                false -> nil
            end
        end
    end.

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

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

