% [Alien pure view (erlang) | 241 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_air_opt_fx_wrap/1, xa_air_opt_pow2_exp_loop/3, xa_air_opt_pow2_exp/1, xa_air_opt_pow2_val/2, xa_air_opt_u64_lt/2, xa_air_opt_list_has_eq_p/2, xa_air_opt_facts_add/2, xa_air_opt_facts_merge/2, xa_air_opt_attrs_del_loop/3, xa_air_opt_attrs_set/3, xa_air_opt_attrs_del/2, xa_air_opt_fmap_empty/0, xa_air_opt_fmap_get/2, xa_air_opt_fmap_put/3, xa_air_opt_fmap_put_once/3, xa_air_opt_fmap_add/3, xa_air_opt_fmap_add_list/3, xa_air_opt_facts_inter_loop/3, xa_air_opt_fmap_inter_loop/4, xa_air_opt_lca_walk/7, xa_air_opt_fmap_inter_delta/6, xa_air_opt_join_limit/0, xa_air_opt_fmap_inter/2, xa_air_opt_pmap_empty/0, xa_air_opt_pmap_get/2, xa_air_opt_pmap_has_p/2, xa_air_opt_pmap_put/3, xa_air_opt_pmap_add/3, xa_air_opt_pmap_inter_delta/6, xa_air_opt_pmap_inter_keys/4, xa_air_opt_pmap_inter/2, xa_air_opt_subst_resolve/3, xa_air_opt_subst_blkref/2, xa_air_opt_subst_op/2, xa_air_opt_subst_ops/3, xa_air_opt_subst_facts_need_p/2, xa_air_opt_subst_facts/3, xa_air_opt_subst_inst/2, xa_air_opt_subst_insts_loop/5, xa_air_opt_subst_term/2, xa_air_opt_subst_insts_if_changed/4, xa_air_opt_subst_params_need_p/2, xa_air_opt_subst_params/2, xa_air_opt_subst_params_loop/3, xa_air_opt_apply_subst_blks/5, xa_air_copy_to_umap/3, xa_air_opt_rebuild_blks_loop/8, xa_air_opt_rebuild_fn/2, xa_air_opt_rebuild_vt_loop/6, xa_air_opt_rebuild_fn_bi/3, xa_air_opt_int_in_list_p/2, xa_air_opt_ints_to_map/2, xa_air_opt_blk_succs_args/5, xa_air_opt_blk_succs_insts/7, xa_air_opt_rpo_has_hcase_p/2, xa_air_opt_fset_rt_p/1, xa_air_opt_edge_fed_params/4, xa_air_opt_has_handler_p/3, xa_air_opt_blk_succs_2/4, xa_air_opt_blk_succs_opt/3, xa_air_opt_blk_succs_gen/3, xa_air_opt_blk_succs/2, xa_air_opt_build_rpo_num/3, xa_air_opt_rpo_rank/2, xa_air_opt_rn_get/2, xa_air_opt_rn_has/2, xa_air_opt_rn_count/1, xa_air_opt_rn_map/2, xa_air_opt_succs_at/5, xa_air_opt_dense_cap/0, xa_air_opt_rpo_dense/4, xa_air_opt_blks_rpo_opt/3, xa_air_opt_blks_rpo/2, xa_air_opt_fn_rpo/1, xa_air_opt_blks_cfg_rpo/2, xa_air_opt_pri_loop/6, xa_air_opt_blks_pri/2, xa_air_opt_fn_cfg_rpo/1, xa_air_opt_remap_rpo/3, xa_air_opt_idm_table/4, xa_air_opt_idm_init/1, xa_air_opt_prune_renum_loop/8, xa_air_opt_prune_unreachable_with_rpo/3, xa_air_opt_prune_unreachable_core/2, xa_air_opt_prune_unreachable/1, xa_air_opt_inst_eff_with_info/2, xa_air_opt_inst_eff_mask/1, xa_air_opt_protected_op_p/1, xa_air_opt_dce_pure_fast_p/1, xa_air_opt_dce_droppable_p/2, xa_air_opt_all_dsts_unused_p/2, xa_air_opt_count_uses_ops/2, xa_air_opt_inc_vars_uses/2, xa_air_opt_dec_vars_uses/2, xa_air_opt_count_uses_insts/4, xa_air_opt_count_uses_blks/4, xa_air_opt_dec_uses_ops/2, xa_air_opt_dce_filter_rev/5, xa_air_opt_dce_copy_suffix/4, xa_air_opt_dce_rev_rpo_blks/5, xa_air_opt_dce_rev_idx_blks/5, xa_air_opt_dce_loop_st/3, xa_air_opt_dce_loop/2, xa_air_opt_h_kind_to_fact/1, xa_air_opt_h_fact_tag/1, xa_air_opt_h_facts_known_tag/1, xa_air_opt_h_facts_known_kind/1, xa_air_opt_h_kind_norm/1, xa_air_opt_h_vec_subkind_p/1, xa_air_opt_h_kind_tag/1, xa_air_opt_h_known_kind_p/1, xa_air_opt_h_kind_satisfy_p/2, xa_air_opt_h_fact_satisfy_p/2, xa_air_opt_h_facts_satisfy_p/2, xa_air_opt_h_kind_disjoint_p/2, xa_air_opt_h_fact_disjoint_p/2, xa_air_opt_h_facts_disjoint_p/2, xa_air_opt_h_facts_is_nil_p/1, xa_air_opt_h_facts_non_nil_p/1, xa_air_opt_h_note_cond_src/4, xa_air_opt_h_lowtag_test/2, xa_air_opt_h_facts_inst_class/4, xa_air_opt_h_facts_test_spec/4, xa_air_opt_h_facts_test_truth/3, xa_air_opt_h_facts_test_source/5, xa_air_opt_dce_rpo_loop_u/5, xa_air_opt_dce_rpo_loop/4, xa_air_opt_dce_with_rpo/3, xa_air_opt_dce_after_prune/2, xa_air_opt_dce_core/2, xa_air_opt_dce_fn/1, xa_air_opt_l_fmm_pred/1, xa_air_opt_l_fmm_def/3, xa_air_opt_l_fmm_diff/4, xa_air_opt_l_fmm_sel/5, xa_air_opt_l_fmm_put/5, xa_air_opt_l_fmm_path/2, xa_air_opt_l_fmm_at/2, xa_air_opt_l_fmm_set/3, xa_air_opt_l_fmm_arm/3, xa_air_opt_l_fmm_shape/5, xa_air_opt_l_fmm_dest/4, xa_air_opt_l_fmm_flow_args/4, xa_air_opt_l_fmm_flow_refs/5, xa_air_opt_l_fmm_flows/6, xa_air_opt_l_fmm_carried_p/7, xa_air_opt_l_fmm_reach/5, xa_air_opt_l_fmm_def_inst/3, xa_air_opt_l_fmm_base/4, xa_air_opt_l_fmm_imm/1, xa_air_opt_l_fmm_lin/5, xa_air_opt_l_fmm_lin_m/6, xa_air_opt_l_fmm_lin_memo/6, xa_air_opt_l_fmm_lin_name/6, xa_air_opt_l_fmm_lin_bin/7, xa_air_opt_l_fmm_lin_ok/1, xa_air_opt_l_fmm_lin_arith/3, xa_air_opt_l_fmm_lin_sum/3, xa_air_opt_l_fmm_lin_param/6, xa_air_opt_l_fmm_lin_in/9, xa_air_opt_l_fmm_lin_join/6, xa_air_opt_l_fmm_param_pos/3, xa_air_opt_l_fmm_edge_args/4, xa_air_opt_l_fmm_iv_step/5, xa_air_opt_l_fmm_all_in/6, xa_air_opt_l_fmm_steps/7, xa_air_opt_l_fmm_addr/4, xa_air_opt_l_fmm_blk_stores/7, xa_air_opt_l_fmm_mem_scan/7, xa_air_opt_l_fmm_loads/7, xa_air_opt_l_fmm_var_names/2, xa_air_opt_l_fmm_lag_p/5, xa_air_opt_l_fmm_any_lag_p/6, xa_air_opt_l_fmm_mem_carried_p/6, xa_air_opt_l_fmm_match/4, xa_air_opt_l_fmm_rewrite/3, xa_air_opt_l_fmm_fresh/3, xa_air_opt_l_fmm_scan/8, xa_air_opt_l_fminmax_fn/1, xa_air_opt_l_dp_count_ops/3, xa_air_opt_l_dp_count_insts/5, xa_air_opt_l_dp_pred_counts/5, xa_air_opt_l_dp_after_p/4, xa_air_opt_l_dp_plain_i64_p/2, xa_air_opt_l_dp_eq_pair/4, xa_air_opt_l_dp_noncall_nogc_p/2, xa_air_opt_l_dp_nogc_call_p/2, xa_air_opt_l_dp_ptr_key/1, xa_air_opt_l_dp_add_key/1, xa_air_opt_l_dp_subst_inst/3, xa_air_opt_l_dp_subst_term/3, xa_air_opt_l_dp_add_meta/5, xa_air_opt_l_dp_u32_op_p/3, xa_air_opt_l_dp_i64_op_p/2, xa_air_opt_l_dp_op_srng/2, xa_air_opt_l_dp_srng_tighten/4, xa_air_opt_l_dp_srng_inst/5, xa_air_opt_l_dp_eval_srng_cmp/4, xa_air_opt_l_dp_srng_edge/4, xa_air_opt_l_dp_loop_entry_p/4, xa_air_opt_l_dp_insts/10, xa_air_opt_l_dp_subst_bref/3, xa_air_opt_l_dp_push_edge/5, xa_air_opt_l_dp_term/6, xa_air_opt_l_dp_rpo/7, xa_air_opt_l_dom_prop_fn/1]).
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

%% Checks if any fact on a value is provably disjoint from a queried kind to fold h.is to false.
xa_air_opt_h_facts_disjoint_p(Flist, Kind) ->
    case (Flist =:= nil orelse Flist =:= []) of
        true -> nil;
        false -> case al_truthy(xa_air_opt_h_fact_disjoint_p(al_car(Flist), Kind)) of
            true -> true;
            false -> xa_air_opt_h_facts_disjoint_p(al_cdr(Flist), Kind)
        end
    end.

%% Checks whether a fact list proves tag 7 (nil), allowing h.null? to fold to true.
xa_air_opt_h_facts_is_nil_p(Flist) ->
    (xa_air_opt_h_facts_known_tag(Flist) =:= 7).

%% Checks whether a fact list proves a concrete non-7 tag or internal non-nil fact, allowing h.null? to fold to false.
xa_air_opt_h_facts_non_nil_p(Flist) ->
    case xa_air_opt_list_has_eq_p(Flist, "non-nil") of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            begin
                Tg = xa_air_opt_h_facts_known_tag(Flist),
                ((Tg >= 0) andalso (not (Tg =:= 7)))
            end
    end.

%% Records the branch-condition descriptors the AIR-H fact pass reads from `cond-m`, keyed by each result's SSA name:
%% `h.eq` as `('eq a b)` (its true edge shares the operands' facts), and the raw low-tag chain of the `case` type
%% dispatch, `(l.val.bits x)` as `('bits x-op)` and `(l.and bits 7)` as `('lowtag x-op)`, so a test of that tag folds.
xa_air_opt_h_note_cond_src(CondM, Opstr, D0, Args) ->
    case (not (is_list(D0) andalso (is_list(Args) andalso Args =/= []))) of
        true -> CondM;
        false ->
            N = al_len(Opstr),
            case ((N =:= 4) andalso
                (Opstr =:= "h.eq") andalso
                al_pairp(al_cdr(Args)) andalso
                ((xa_air_v_op_tag(al_nth(0, Args)) =:= var) orelse (xa_air_v_op_tag(al_nth(1, Args)) =:= var))) of
                true -> al_put(CondM, D0, [eq, al_nth(0, Args), al_nth(1, Args)]);
                false -> case ((N =:= 10) andalso (Opstr =:= "l.val.bits") andalso al_null(al_cdr(Args))) of
                    true -> al_put(CondM, D0, [bits, al_car(Args)]);
                    false -> case ((N =:= 5) andalso (Opstr =:= "l.and")) of
                        true -> Vk = xa_air_opt_l_kgf_var_imm(Args),
                        Src = case ((is_list(Vk) andalso Vk =/= []) andalso (al_cdr(Vk) =:= 7)) of
                            true -> maps:get(al_car(Vk), CondM, nil);
                            false -> nil
                        end,
                        case ((is_list(Src) andalso Src =/= []) andalso (al_car(Src) =:= bits)) of
                            true -> al_put(CondM, D0, [lowtag, al_nth(1, Src)]);
                            false -> CondM
                        end;
                        false -> CondM
                    end
                end
            end
    end.

%% `(x-op . k)` for an `l.eq` / `l.ne` comparing the low tag recorded for `x-op` with the constant `k`, else nil.
xa_air_opt_h_lowtag_test(CondM, Args) ->
    Vk = xa_air_opt_l_kgf_var_imm(Args),
    Src = case (is_list(Vk) andalso Vk =/= []) of
        true -> maps:get(al_car(Vk), CondM, nil);
        false -> nil
    end,
    case ((is_list(Src) andalso Src =/= []) andalso (al_car(Src) =:= lowtag)) of
        true -> al_cons(al_nth(1, Src), al_cdr(Vk));
        false -> nil
    end.

%% Classifies the tests the AIR-H fact pass can decide, only when their operand spines support the specialized
%% paths: `h.check`, `h.is`, `h.null?`, and a raw low-tag `l.eq` / `l.ne` (xa-air-opt-h-lowtag-test).
xa_air_opt_h_facts_inst_class(Opstr, Dsts, Args, CondM) ->
    case (not ((is_list(Dsts) andalso Dsts =/= []) andalso (is_list(Args) andalso Args =/= []))) of
        true -> nil;
        false -> case ((Opstr =:= "h.check") andalso al_pairp(al_cdr(Args))) of
            true -> check;
            false -> case ((Opstr =:= "h.is") andalso al_pairp(al_cdr(Args))) of
                true -> is;
                false -> case (Opstr =:= "h.null?") of
                    true -> null;
                    false -> case (((Opstr =:= "l.eq") orelse (Opstr =:= "l.ne")) andalso
                        al_pairp(xa_air_opt_h_lowtag_test(CondM, Args))) of
                        true -> lowtag;
                        false -> nil
                    end
                end
            end
        end
    end.

%% `(x-op . kind)` of a classified test: the tested operand with the queried kind (`h.is`), nil (`h.null?`), or for a
%% raw low-tag test the pair `(k . eq-p)` of the constant compared against and whether the test is an `l.eq`.
xa_air_opt_h_facts_test_spec(Class, Opstr, Args, CondM) ->
    case (Class =:= is) of
        true -> al_cons(al_nth(1, Args), xa_air_v_op_arg1(al_nth(0, Args)));
        false -> case (Class =:= lowtag) of
            true -> Lt = xa_air_opt_h_lowtag_test(CondM, Args),
            [al_car(Lt) | al_cons(al_cdr(Lt), (Opstr =:= "l.eq"))];
            false -> [al_nth(0, Args)]
        end
    end.

%% Returns a predicate's proven boolean result, or 'unknown when the facts cannot fold it. A raw low-tag test folds
%% either way once the facts name the operand's tag (xa-air-opt-h-facts-known-tag), as a decided `h.is` does.
xa_air_opt_h_facts_test_truth(Class, Xf, Kind) ->
    case (Class =:= is) of
        true -> case al_truthy(xa_air_opt_h_facts_satisfy_p(Xf, Kind)) of
            true -> true;
            false -> case al_truthy(xa_air_opt_h_facts_disjoint_p(Xf, Kind)) of
                true -> nil;
                false -> unknown
            end
        end;
        false -> case (Class =:= lowtag) of
            true -> Tg = xa_air_opt_h_facts_known_tag(Xf),
            case (Tg < 0) of
                true -> unknown;
                false -> case al_truthy(al_cdr(Kind)) of
                    true -> (Tg =:= al_car(Kind));
                    false -> (not (Tg =:= al_car(Kind)))
                end
            end;
            false -> case al_truthy(xa_air_opt_h_facts_is_nil_p(Xf)) of
                true -> true;
                false -> case al_truthy(xa_air_opt_h_facts_non_nil_p(Xf)) of
                    true -> nil;
                    false -> unknown
                end
            end
        end
    end.

%% Records the variable tested by an unfolded `h.is` or `h.null?` so its outgoing edges can learn different facts; an
%% unfolded raw low-tag test records nothing.
xa_air_opt_h_facts_test_source(Class, CondM, D0, XOp, Kind) ->
    case (not (xa_air_v_op_tag(XOp) =:= var)) of
        true -> CondM;
        false -> case (Class =:= is) of
            true -> al_put(CondM, D0, [is, Kind, xa_air_v_op_arg1(XOp)]);
            false -> case (Class =:= null) of
                true -> al_put(CondM, D0, [null, xa_air_v_op_arg1(XOp)]);
                false -> CondM
            end
        end
    end.

%% Single-pass reverse-RPO use-count DCE (max 2 passes if loop-carried; reuses updated uses-m)
xa_air_opt_dce_rpo_loop_u(Blocks, RevRpo, UsesM, RemIters, AnyChanged) ->
    case (RemIters =< 0) of
        true -> al_cons(Blocks, AnyChanged);
        false ->
            Nb = al_len(Blocks),
            Res = xa_air_opt_dce_rev_rpo_blks(RevRpo, Blocks, UsesM, #{}, nil),
            BlksM = al_nth(0, Res),
            Uses1 = al_nth(1, Res),
            Chg = al_nth(2, Res),
            case (Chg =:= nil orelse Chg =:= []) of
                true -> al_cons(Blocks, AnyChanged);
                false ->
                    Nblocks = xa_air_opt_h_merge_blks(Blocks, 0, Nb, BlksM, nil),
                    case ((Nb =< 1) orelse (RemIters =< 1)) of
                        true -> al_cons(Nblocks, true);
                        false -> xa_air_opt_dce_rpo_loop_u(Nblocks, RevRpo, Uses1, al_wrap((RemIters - 1)), true)
                    end
            end
    end.

%% Counts initial uses and runs the bounded reverse-RPO DCE fixpoint loop.
xa_air_opt_dce_rpo_loop(Blocks, RevRpo, RemIters, AnyChanged) ->
    case (RemIters =< 0) of
        true -> al_cons(Blocks, AnyChanged);
        false ->
            UsesM = xa_air_opt_count_uses_blks(Blocks, 0, al_len(Blocks), #{}),
            xa_air_opt_dce_rpo_loop_u(Blocks, RevRpo, UsesM, RemIters, AnyChanged)
    end.

%% Runs single-pass reverse-RPO effect-safe DCE (in SSA every def dominates its uses so one reverse-RPO sweep
%% with incremental use-count decrements collapses all dead instruction chains) reusing an optional RPO order.
xa_air_opt_dce_with_rpo(Blocks, Blkidx, RpoOpt) ->
    Nb = al_len(Blocks),
    case (Nb =< 0) of
        true -> [Blocks];
        false ->
            RevRpo = case (Nb =:= 1) of
                true -> [0];
                false -> case (not (RpoOpt =:= nil orelse RpoOpt =:= [])) of
                    true -> lists:reverse(RpoOpt);
                    false -> lists:reverse(al_car(xa_air_opt_blks_rpo(Blocks, Blkidx)))
                end
            end,
            Dr = xa_air_opt_dce_rpo_loop(Blocks, RevRpo, 1, nil),
            case al_null(al_cdr(Dr)) of
                true -> [Blocks];
                false -> al_cons(al_car(Dr), true)
            end
    end.

%% Mark operands of a retained instruction or terminator in the reverse-SSA sweep. The set is local to this sweep.
% local
% !unique: Live: !map, -> !map
% -spec xa_air_opt_dce_live_ops(any(), map()) -> map().
xa_air_opt_dce_live_ops(Wl, Live) ->
    case (Wl =:= nil orelse Wl =:= []) of
        true -> Live;
        false ->
            Op = al_car(Wl),
            Rem = al_cdr(Wl),
            case (not (is_list(Op) andalso Op =/= [])) of
                true -> xa_air_opt_dce_live_ops(Rem, Live);
                false ->
                    Tag = al_car(Op),
                    case (Tag =:= var) of
                        true -> xa_air_opt_dce_live_ops(Rem, al_put(Live, al_car(al_cdr(Op)), 1));
                        false -> case (Tag =:= 'blk-ref') of
                            true -> Args = al_nth(2, Op),
                            xa_air_opt_dce_live_ops(
                                case (Rem =:= nil orelse Rem =:= []) of
                                    true -> Args;
                                    false -> xa_rev_prepend(Args, Rem)
                                end,
                                Live
                            );
                            false -> case (Tag =:= 'sw-arm') of
                                true -> Bref = al_nth(2, Op),
                                case ((is_list(Bref) andalso Bref =/= []) andalso (al_car(Bref) =:= 'blk-ref')) of
                                    true ->
                                        Args_1 = al_nth(2, Bref),
                                        xa_air_opt_dce_live_ops(
                                            case (Rem =:= nil orelse Rem =:= []) of
                                                true -> Args_1;
                                                false -> xa_rev_prepend(Args_1, Rem)
                                            end,
                                            Live
                                        );
                                    false -> xa_air_opt_dce_live_ops(Rem, Live)
                                end;
                                false -> xa_air_opt_dce_live_ops(Rem, Live)
                            end
                        end
                    end
            end
    end.

%% Sweep one block backwards, retaining a unique mark set across both instructions and block boundaries.
%% In reverse RPO of reachable SSA, all uses of a result have already been seen at its def, including edge arguments.
% local
% !unique: Live: !map
% -spec xa_air_opt_dce_live_sweep(any(), any(), map(), any(), any(), any(), any(), any(), any(), any()) -> any().
xa_air_opt_dce_live_sweep(Blocks, Todo, Live, Edits, B, Insts, I, Acc, Changed, DstTail) ->
    case (I >= 0) of
        true ->
            Ins = al_at(Insts, I),
            First = (DstTail =:= start),
            Dsts = case al_truthy(First) of
                true -> xa_air_inst_dsts(Ins);
                false -> DstTail
            end,
            Unused = ((is_list(Dsts) andalso Dsts =/= []) andalso (not maps:is_key(al_car(al_car(Dsts)), Live))),
            case (al_truthy(Unused) andalso al_pairp(al_cdr(Dsts))) of
                true -> xa_air_opt_dce_live_sweep(Blocks, Todo, Live, Edits, B, Insts, I, Acc, Changed, al_cdr(Dsts));
                false -> case (al_truthy(Unused) andalso al_truthy(xa_air_opt_dce_dead_effects_p(Ins, First))) of
                    true -> xa_air_opt_dce_live_sweep(
                        Blocks,
                        Todo,
                        Live,
                        Edits,
                        B,
                        Insts,
                        al_wrap((I - 1)),
                        case al_truthy(Changed) of
                            true -> Acc;
                            false -> xa_air_opt_dce_copy_suffix(Insts, al_wrap((I + 1)), al_wrap((al_len(Insts) - 1)), nil)
                        end,
                        true,
                        start
                    );
                    false -> xa_air_opt_dce_live_sweep(
                        Blocks,
                        Todo,
                        xa_air_opt_dce_live_ops(xa_air_inst_args(Ins), Live),
                        Edits,
                        B,
                        Insts,
                        al_wrap((I - 1)),
                        case al_truthy(Changed) of
                            true -> al_cons(Ins, Acc);
                            false -> nil
                        end,
                        Changed,
                        start
                    )
                end
            end;
        false ->
            NextEdits = case al_truthy(Changed) of
                true ->
                    Blk = al_at(Blocks, B),
                    al_put(Edits, B, xa_air_mk_blk(
    xa_air_blk_id(Blk),
    xa_air_blk_name(Blk),
    xa_air_blk_params(Blk),
    xa_air_list_to_vec(Acc),
    xa_air_blk_term(Blk),
    xa_air_blk_attrs(Blk)
));
                false -> Edits
            end,
            case (Todo =:= nil orelse Todo =:= []) of
                true ->
                    case (al_len(NextEdits) =:= 0) of
                        true -> [Blocks];
                        false -> al_cons(xa_air_opt_h_merge_blks(Blocks, 0, al_len(Blocks), NextEdits, nil), true)
                    end;
                false ->
                    NextB = al_car(Todo),
                    Blk_1 = al_at(Blocks, NextB),
                    NextInsts = xa_air_blk_insts(Blk_1),
                    Term = xa_air_blk_term(Blk_1),
                    xa_air_opt_dce_live_sweep(
                        Blocks,
                        al_cdr(Todo),
                        case (Term =:= nil orelse Term =:= []) of
                            true -> Live;
                            false -> xa_air_opt_dce_live_ops(xa_air_term_args(Term), Live)
                        end,
                        NextEdits,
                        NextB,
                        NextInsts,
                        al_wrap((al_len(NextInsts) - 1)),
                        nil,
                        nil,
                        start
                    )
            end
    end.

%% Start the reverse SSA sweep with no open block and a private mark set.
% local
xa_air_opt_dce_live_blks(RevRpo, Blocks) ->
    xa_air_opt_dce_live_sweep(Blocks, RevRpo, #{}, #{}, -1, nil, -1, nil, nil, start).

%% DCE after unreachable pruning. Keep use-count semantics on exceptional CFGs, or if no full RPO is available.
xa_air_opt_dce_after_prune(Pr, Exceptional) ->
    Blocks = al_nth(0, Pr),
    Nb = al_len(Blocks),
    Rpo = al_nth(3, Pr),
    case ((not al_truthy(Exceptional)) andalso (Nb =:= 1)) of
        true -> xa_air_opt_dce_live_blks([0], Blocks);
        false -> case ((not al_truthy(Exceptional)) andalso
            (is_list(Rpo) andalso Rpo =/= []) andalso
            (xa_list_len(Rpo) =:= Nb)) of
            true -> xa_air_opt_dce_live_blks(lists:reverse(Rpo), Blocks);
            false -> xa_air_opt_dce_with_rpo(Blocks, al_nth(1, Pr), Rpo)
        end
    end.

%% Runs reverse-RPO effect-safe DCE without a cached RPO, returning `(blocks . changed-p)`.
xa_air_opt_dce_core(Blocks, Blkidx) ->
    xa_air_opt_dce_with_rpo(Blocks, Blkidx, nil).

%% Standalone reverse-RPO effect-safe DCE pass on an AIR function, rebuilding metadata if modified.
xa_air_opt_dce_fn(Fn) ->
    Dr = xa_air_opt_dce_core(xa_air_fn_blocks(Fn), xa_air_fn_blkidx(Fn)),
    case al_null(al_cdr(Dr)) of
        true -> Fn;
        false -> xa_air_opt_rebuild_fn(Fn, al_car(Dr))
    end.

%% Canonical ordered strict predicate of an `l.fcmp` operand list, "olt" or "ogt" (aliases included), else nil.
xa_air_opt_l_fmm_pred(Args) ->
    P = case ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-sym')) of
        true -> al_str(xa_air_v_op_arg1(al_car(Args)));
        false -> ""
    end,
    case ((P =:= "olt") orelse (P =:= "lt") orelse (P =:= "<")) of
        true -> "olt";
        false -> case ((P =:= "ogt") orelse (P =:= "gt") orelse (P =:= ">")) of
            true -> "ogt";
            false -> nil
        end
    end.

%% The `l.fcmp` instruction of `insts` that defines `c` (scanning back from index `i`), or nil.
% -spec xa_air_opt_l_fmm_def(any(), integer(), any()) -> any().
xa_air_opt_l_fmm_def(Insts, I, C) ->
    case (I < 0) of
        true -> nil;
        false ->
            Ins = al_at(Insts, I),
            Ds = xa_air_inst_dsts(Ins),
            case ((is_list(Ds) andalso Ds =/= []) andalso (al_str(al_car(al_car(Ds))) =:= al_str(C))) of
                true ->
                    case (al_str(xa_air_inst_op(Ins)) =:= "l.fcmp") of
                        true -> Ins;
                        false -> nil
                    end;
                false -> xa_air_opt_l_fmm_def(Insts, al_wrap((I - 1)), C)
            end
    end.

%% Index of the only position where operand lists `xs` and `ys` (equal length) differ, else -1.
% -spec xa_air_opt_l_fmm_diff(any(), any(), integer(), integer()) -> integer().
xa_air_opt_l_fmm_diff(Xs, Ys, I, K) ->
    case ((Xs =:= nil orelse Xs =:= []) andalso (Ys =:= nil orelse Ys =:= [])) of
        true -> K;
        false -> case ((Xs =:= nil orelse Xs =:= []) orelse (Ys =:= nil orelse Ys =:= [])) of
            true -> -1;
            false -> case (al_car(Xs) =:= al_car(Ys)) of
                true -> xa_air_opt_l_fmm_diff(al_cdr(Xs), al_cdr(Ys), al_wrap((I + 1)), K);
                false -> case (K >= 0) of
                    true -> -1;
                    false -> xa_air_opt_l_fmm_diff(al_cdr(Xs), al_cdr(Ys), al_wrap((I + 1)), I)
                end
            end
        end
    end.

%% `(op p q)` computing what a `br` on `l.fcmp pred x y` passes (`tv` when true, `fv` when false), or nil.
xa_air_opt_l_fmm_sel(Pred, X, Y, Tv, Fv) ->
    case ((Tv =:= X) andalso (Fv =:= Y)) of
        true -> [
            case (Pred =:= "olt") of
                true -> "l.fmin";
                false -> "l.fmax"
            end,
            X,
            Y
        ];
        false -> case ((Tv =:= Y) andalso (Fv =:= X)) of
            true -> [
                case (Pred =:= "olt") of
                    true -> "l.fmax";
                    false -> "l.fmin"
                end,
                Y,
                X
            ];
            false -> nil
        end
    end.

%% Copy of operand list `xs` with position `k` replaced by `op`.
% -spec xa_air_opt_l_fmm_put(any(), integer(), any(), integer(), any()) -> any().
xa_air_opt_l_fmm_put(Xs, K, Op, I, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            xa_air_opt_l_fmm_put(
                al_cdr(Xs),
                K,
                Op,
                al_wrap((I + 1)),
                al_cons(case (I =:= K) of
                    true -> Op;
                    false -> al_car(Xs)
                end, Acc)
            )
    end.

%% `(args k1 k2)` locating the one differing operand of two operand lists: top-level position k1 (k2 = -1), or
%% position k2 inside the `blk-ref` both lists hold at k1 (same target). Nil unless exactly one operand differs.
xa_air_opt_l_fmm_path(Xs, Ys) ->
    K1 = xa_air_opt_l_fmm_diff(Xs, Ys, 0, -1),
    case (K1 < 0) of
        true -> nil;
        false ->
            A = al_nth(K1, Xs),
            B = al_nth(K1, Ys),
            case ((xa_air_v_op_tag(A) =:= 'blk-ref') andalso
                (xa_air_v_op_tag(B) =:= 'blk-ref') andalso
                (xa_air_v_op_arg1(A) =:= xa_air_v_op_arg1(B))) of
                true ->
                    K2 = xa_air_opt_l_fmm_diff(xa_air_v_op_arg2(A), xa_air_v_op_arg2(B), 0, -1),
                    case (K2 < 0) of
                        true -> nil;
                        false -> [Xs, K1, K2]
                    end;
                false -> [Xs, K1, -1]
            end
    end.

%% The operand at path `p` (xa-air-opt-l-fmm-path) of operand list `xs`.
xa_air_opt_l_fmm_at(Xs, P) ->
    case (al_nth(2, P) < 0) of
        true -> al_nth(al_nth(1, P), Xs);
        false -> al_nth(al_nth(2, P), xa_air_v_op_arg2(al_nth(al_nth(1, P), Xs)))
    end.

%% Operand list `xs` with the operand at path `p` replaced by `op`.
xa_air_opt_l_fmm_set(Xs, P, Op) ->
    K1 = al_nth(1, P),
    K2 = al_nth(2, P),
    case (K2 < 0) of
        true -> xa_air_opt_l_fmm_put(Xs, K1, Op, 0, nil);
        false ->
            R = al_nth(K1, Xs),
            xa_air_opt_l_fmm_put(
                Xs,
                K1,
                ['blk-ref', xa_air_v_op_arg1(R), xa_air_opt_l_fmm_put(xa_air_v_op_arg2(R), K2, Op, 0, nil)],
                0,
                nil
            )
    end.

%% The empty, parameterless and attribute-free block the argument-free target `r` names, or nil.
xa_air_opt_l_fmm_arm(R, Blocks, Blkidx) ->
    Bi = case al_null(xa_air_v_op_arg2(R)) of
        true -> maps:get(xa_air_v_op_arg1(R), Blkidx, nil);
        false -> nil
    end,
    case (Bi =:= nil orelse Bi =:= []) of
        true -> nil;
        false ->
            B = al_at(Blocks, Bi),
            case (al_null(xa_air_blk_params(B)) andalso
                (al_len(xa_air_blk_insts(B)) =:= 0) andalso
                al_null(xa_air_blk_attrs(B)) andalso
                (not al_null(xa_air_blk_term(B)))) of
                true -> B;
                false -> nil
            end
    end.

%% `(term-op attrs src t-args f-args path)` of the select a `br` with targets `r1` / `r2` performs (see the section
%% comment), or nil: one block J reached with different arguments, or two empty arms with matching terminators.
xa_air_opt_l_fmm_shape(R1, R2, Term, Blocks, Blkidx) ->
    case (xa_air_v_op_arg1(R1) =:= xa_air_v_op_arg1(R2)) of
        true ->
            P = xa_air_opt_l_fmm_path([R1], [R2]),
            case (P =:= nil orelse P =:= []) of
                true -> nil;
                false -> ["jump", nil, xa_air_term_src(Term), [R1], [R2], P]
            end;
        false ->
            B1 = xa_air_opt_l_fmm_arm(R1, Blocks, Blkidx),
            B2 = case (B1 =:= nil orelse B1 =:= []) of
                true -> nil;
                false -> xa_air_opt_l_fmm_arm(R2, Blocks, Blkidx)
            end,
            T1 = case (B2 =:= nil orelse B2 =:= []) of
                true -> nil;
                false -> xa_air_blk_term(B1)
            end,
            T2 = case (B2 =:= nil orelse B2 =:= []) of
                true -> nil;
                false -> xa_air_blk_term(B2)
            end,
            Op = case (B2 =:= nil orelse B2 =:= []) of
                true -> "";
                false -> al_str(xa_air_term_op(T1))
            end,
            case ((not (B2 =:= nil orelse B2 =:= [])) andalso
                (Op =:= al_str(xa_air_term_op(T2))) andalso
                ((Op =:= "ret") orelse (Op =:= "jump") orelse (Op =:= "tailcall") orelse (Op =:= "tailcall.u")) andalso
                (xa_air_term_attrs(T1) =:= xa_air_term_attrs(T2))) of
                true ->
                    P_1 = xa_air_opt_l_fmm_path(xa_air_term_args(T1), xa_air_term_args(T2)),
                    case (P_1 =:= nil orelse P_1 =:= []) of
                        true -> nil;
                        false -> [Op, xa_air_term_attrs(T1), xa_air_term_src(T1), xa_air_term_args(T1), xa_air_term_args(T2), P_1]
                    end;
                false -> nil
            end
    end.

%% Name of the block parameter receiving the selected value at path `p` of operand list `xs` (the parameter of the
%% `blk-ref` target at the inner position), or nil when the value leaves through a `ret` / `tailcall` operand.
xa_air_opt_l_fmm_dest(Xs, P, Blocks, Blkidx) ->
    case (al_nth(2, P) < 0) of
        true -> nil;
        false ->
            Bi = maps:get(xa_air_v_op_arg1(al_nth(al_nth(1, P), Xs)), Blkidx, nil),
            case (Bi =:= nil orelse Bi =:= []) of
                true -> nil;
                false -> xa_air_v_param_name(al_nth(al_nth(2, P), xa_air_blk_params(al_at(Blocks, Bi))))
            end
    end.

%% Pushes onto `acc` the names of the parameters of `tparams` that edge arguments `as` pass `(var n)` to.
xa_air_opt_l_fmm_flow_args(As, Tparams, N, Acc) ->
    case ((not (is_list(As) andalso As =/= [])) orelse (not (is_list(Tparams) andalso Tparams =/= []))) of
        true -> Acc;
        false ->
            xa_air_opt_l_fmm_flow_args(
                al_cdr(As),
                al_cdr(Tparams),
                N,
                case ((xa_air_v_op_tag(al_car(As)) =:= var) andalso (xa_air_v_op_arg1(al_car(As)) =:= N)) of
                    true -> al_cons(xa_air_v_param_name(al_car(Tparams)), Acc);
                    false -> Acc
                end
            )
    end.

%% Pushes onto `acc` the parameters that the `blk-ref` operands among `ops` pass `(var n)` to.
xa_air_opt_l_fmm_flow_refs(Ops, N, Blocks, Blkidx, Acc) ->
    case (not (is_list(Ops) andalso Ops =/= [])) of
        true -> Acc;
        false ->
            O = al_car(Ops),
            Bi = case (xa_air_v_op_tag(O) =:= 'blk-ref') of
                true -> maps:get(xa_air_v_op_arg1(O), Blkidx, nil);
                false -> nil
            end,
            xa_air_opt_l_fmm_flow_refs(
                al_cdr(Ops),
                N,
                Blocks,
                Blkidx,
                case (Bi =:= nil orelse Bi =:= []) of
                    true -> Acc;
                    false -> xa_air_opt_l_fmm_flow_args(xa_air_v_op_arg2(O), xa_air_blk_params(al_at(Blocks, Bi)), N, Acc)
                end
            )
    end.

%% Pushes onto `acc` every block parameter some terminator of blocks b..nb-1 passes `(var n)` to.
% -spec xa_air_opt_l_fmm_flows(any(), integer(), integer(), any(), any(), any()) -> any().
xa_air_opt_l_fmm_flows(Blocks, B, Nb, N, Blkidx, Acc) ->
    case (B >= Nb) of
        true -> Acc;
        false ->
            Tm = xa_air_blk_term(al_at(Blocks, B)),
            xa_air_opt_l_fmm_flows(
                Blocks,
                al_wrap((B + 1)),
                Nb,
                N,
                Blkidx,
                case (Tm =:= nil orelse Tm =:= []) of
                    true -> Acc;
                    false -> xa_air_opt_l_fmm_flow_refs(xa_air_term_args(Tm), N, Blocks, Blkidx, Acc)
                end
            )
    end.

%% True when a name of worklist `wl` reaches, through block-parameter edges, operand name `xn` or `yn`: the select is
%% a loop-carried reduction. A walk past `fuel` names counts as one (keeping the branch is always correct).
% -spec xa_air_opt_l_fmm_carried_p(any(), any(), any(), any(), any(), any(), integer()) -> any().
xa_air_opt_l_fmm_carried_p(Wl, Seen, Blocks, Blkidx, Xn, Yn, Fuel) ->
    case (Wl =:= nil orelse Wl =:= []) of
        true -> nil;
        false -> case maps:is_key(al_car(Wl), Seen) of
            true -> xa_air_opt_l_fmm_carried_p(al_cdr(Wl), Seen, Blocks, Blkidx, Xn, Yn, Fuel);
            false -> case ((al_car(Wl) =:= Xn) orelse (al_car(Wl) =:= Yn) orelse (Fuel =< 0)) of
                true -> true;
                false -> xa_air_opt_l_fmm_carried_p(
                    xa_air_opt_l_fmm_flows(Blocks, 0, al_len(Blocks), al_car(Wl), Blkidx, al_cdr(Wl)),
                    al_put(Seen, al_car(Wl), true),
                    Blocks,
                    Blkidx,
                    Xn,
                    Yn,
                    al_wrap((Fuel - 1))
                )
            end
        end
    end.

%% Set of the names worklist `wl` reaches through block-parameter edges (at most `fuel` names): where the selected
%% value travels once its `br` becomes a select.
% -spec xa_air_opt_l_fmm_reach(any(), any(), any(), any(), integer()) -> any().
xa_air_opt_l_fmm_reach(Wl, Seen, Blocks, Blkidx, Fuel) ->
    case ((Wl =:= nil orelse Wl =:= []) orelse (Fuel =< 0)) of
        true -> Seen;
        false -> case maps:is_key(al_car(Wl), Seen) of
            true -> xa_air_opt_l_fmm_reach(al_cdr(Wl), Seen, Blocks, Blkidx, Fuel);
            false -> xa_air_opt_l_fmm_reach(
                xa_air_opt_l_fmm_flows(Blocks, 0, al_len(Blocks), al_car(Wl), Blkidx, al_cdr(Wl)),
                al_put(Seen, al_car(Wl), true),
                Blocks,
                Blkidx,
                al_wrap((Fuel - 1))
            )
        end
    end.

%% The instruction defining SSA name `n` according to `valtbl` (checked against `blocks`), or nil for a block
%% parameter, an unknown name or a stale entry.
xa_air_opt_l_fmm_def_inst(N, Blocks, Valtbl) ->
    Ve = maps:get(N, Valtbl, nil),
    Bi = case (is_list(Ve) andalso Ve =/= []) of
        true -> al_nth(3, Ve);
        false -> nil
    end,
    Ii = case (is_list(Ve) andalso Ve =/= []) of
        true -> al_nth(4, Ve);
        false -> nil
    end,
    Insts = case (is_number(Bi) andalso
        is_number(Ii) andalso
        (Bi >= 0) andalso
        (Bi < al_len(Blocks)) andalso
        (Ii >= 0)) of
        true -> xa_air_blk_insts(al_at(Blocks, Bi));
        false -> nil
    end,
    Ins = case ((not (Insts =:= nil orelse Insts =:= [])) andalso (Ii < al_len(Insts))) of
        true -> al_at(Insts, Ii);
        false -> nil
    end,
    Ds = case (Ins =:= nil orelse Ins =:= []) of
        true -> nil;
        false -> xa_air_inst_dsts(Ins)
    end,
    case ((is_list(Ds) andalso Ds =/= []) andalso (al_str(al_car(al_car(Ds))) =:= al_str(N))) of
        true -> Ins;
        false -> nil
    end.

%% Base name `n` with `h.refine` / `l.copy` renamings peeled (at most `k` steps), so one vector has one name.
% -spec xa_air_opt_l_fmm_base(any(), any(), any(), integer()) -> any().
xa_air_opt_l_fmm_base(N, Blocks, Valtbl, K) ->
    Ins = case (K > 0) of
        true -> xa_air_opt_l_fmm_def_inst(N, Blocks, Valtbl);
        false -> nil
    end,
    Op = case (Ins =:= nil orelse Ins =:= []) of
        true -> "";
        false -> al_str(xa_air_inst_op(Ins))
    end,
    A = case (Ins =:= nil orelse Ins =:= []) of
        true -> nil;
        false -> xa_air_inst_args(Ins)
    end,
    case (((Op =:= "h.refine") orelse (Op =:= "l.copy")) andalso
        (is_list(A) andalso A =/= []) andalso
        (xa_air_v_op_tag(al_car(A)) =:= var)) of
        true -> xa_air_opt_l_fmm_base(xa_air_v_op_arg1(al_car(A)), Blocks, Valtbl, al_wrap((K - 1)));
        false -> N
    end.

%% Integer of immediate operand `op` when its magnitude is below 2^28, or nil: with every affine coefficient and
%% constant also kept below 2^28 (xa-air-opt-l-fmm-lin-ok), no product of two of them reaches the 61-bit fixnum range.
xa_air_opt_l_fmm_imm(Op) ->
    V = case ((is_list(Op) andalso Op =/= []) andalso (xa_air_v_op_tag(Op) =:= 'imm-i')) of
        true -> xa_air_v_op_arg1(Op);
        false -> nil
    end,
    case (is_number(V) andalso (V < 268435456) andalso (V > -268435456)) of
        true -> V;
        false -> nil
    end.

%% Affine form `(root k c)` of integer operand `op`: its word is `k * U(root) + c`, U(root) the integer of a fixnum val
%% root (word `8 * U`) or the word of an i64 root, through `l.val.bits`, `l.fix.word`, `h.refine`, `l.add` / `l.sub`,
%% constant `l.mul` / `l.shl`, exact `l.sar`, and join parameters (xa-air-opt-l-fmm-lin-param). `(nil 0 c)` is a
%% constant, nil unknown (past `fuel` levels or terms beyond 2^28). One query memoizes every name it reaches
%% (xa-air-opt-l-fmm-lin-m), so a shared operand DAG costs time linear in its size.
% -spec xa_air_opt_l_fmm_lin(any(), any(), any(), any(), integer()) -> any().
xa_air_opt_l_fmm_lin(Op, Blocks, Blkidx, Valtbl, Fuel) ->
    al_car(xa_air_opt_l_fmm_lin_m(Op, Blocks, Blkidx, Valtbl, Fuel, #{})).

%% xa-air-opt-l-fmm-lin as `(form . memo)`, where `memo` maps each SSA name already analyzed to its form ('none for
%% unknown).
% -spec xa_air_opt_l_fmm_lin_m(any(), any(), any(), any(), integer(), any()) -> any().
xa_air_opt_l_fmm_lin_m(Op, Blocks, Blkidx, Valtbl, Fuel, Memo) ->
    C = xa_air_opt_l_fmm_imm(Op),
    case (not (C =:= nil orelse C =:= [])) of
        true -> al_cons([nil, 0, C], Memo);
        false -> case ((Fuel =< 0) orelse
            (not (is_list(Op) andalso Op =/= [])) orelse
            (not (xa_air_v_op_tag(Op) =:= var))) of
            true -> al_cons(nil, Memo);
            false -> xa_air_opt_l_fmm_lin_memo(xa_air_v_op_arg1(Op), Blocks, Blkidx, Valtbl, Fuel, Memo)
        end
    end.

%% `(form . memo)` of SSA name `n`: its memo entry, or xa-air-opt-l-fmm-lin-name's result recorded under `n`. The name
%% is marked 'none while it is being analyzed, so a cycle through join parameters reads it as unknown.
% -spec xa_air_opt_l_fmm_lin_memo(any(), any(), any(), any(), integer(), any()) -> any().
xa_air_opt_l_fmm_lin_memo(N, Blocks, Blkidx, Valtbl, Fuel, Memo) ->
    Hit = maps:get(N, Memo, nil),
    case (not (Hit =:= nil orelse Hit =:= [])) of
        true ->
            al_cons(case (Hit =:= none) of
    true -> nil;
    false -> Hit
end, Memo);
        false ->
            R = xa_air_opt_l_fmm_lin_name(N, Blocks, Blkidx, Valtbl, al_wrap((Fuel - 1)), al_put(Memo, N, none)),
            al_cons(al_car(R), al_put(al_cdr(R), N, case al_null(al_car(R)) of
    true -> none;
    false -> al_car(R)
end))
    end.

%% `(form . memo)` of SSA name `n` from its defining instruction, or as a block parameter (xa-air-opt-l-fmm-lin-param).
% -spec xa_air_opt_l_fmm_lin_name(any(), any(), any(), any(), integer(), any()) -> any().
xa_air_opt_l_fmm_lin_name(N, Blocks, Blkidx, Valtbl, Fuel, Memo) ->
    Ins = xa_air_opt_l_fmm_def_inst(N, Blocks, Valtbl),
    O = case (Ins =:= nil orelse Ins =:= []) of
        true -> "";
        false -> al_str(xa_air_inst_op(Ins))
    end,
    A = case (Ins =:= nil orelse Ins =:= []) of
        true -> nil;
        false -> xa_air_inst_args(Ins)
    end,
    case (Ins =:= nil orelse Ins =:= []) of
        true -> xa_air_opt_l_fmm_lin_param(N, Blocks, Blkidx, Valtbl, Fuel, Memo);
        false -> case ((O =:= "l.val.bits") orelse
            (O =:= "l.fix.word") orelse
            (O =:= "h.refine") orelse
            (O =:= "l.copy")) of
            true -> xa_air_opt_l_fmm_lin_m(al_car(A), Blocks, Blkidx, Valtbl, Fuel, Memo);
            false -> case (O =:= "h.const") of
                true -> K = xa_air_opt_l_fmm_imm(al_car(A)),
                al_cons(case (K =:= nil orelse K =:= []) of
    true -> nil;
    false -> xa_air_opt_l_fmm_lin_ok([nil, 0, al_wrap((8 * K))])
end, Memo);
                false -> case ((O =:= "l.add") orelse
                    (O =:= "l.sub") orelse
                    (O =:= "l.mul") orelse
                    (O =:= "l.shl") orelse
                    (O =:= "l.sar")) of
                    true -> xa_air_opt_l_fmm_lin_bin(O, A, Blocks, Blkidx, Valtbl, Fuel, Memo);
                    false -> al_cons(nil, Memo)
                end
            end
        end
    end.

%% `(form . memo)` of binary AIR-L integer op `o` on operand list `a` (xa-air-opt-l-fmm-lin-arith of both forms).
% -spec xa_air_opt_l_fmm_lin_bin(any(), any(), any(), any(), any(), integer(), any()) -> any().
xa_air_opt_l_fmm_lin_bin(O, A, Blocks, Blkidx, Valtbl, Fuel, Memo) ->
    P = xa_air_opt_l_fmm_lin_m(al_car(A), Blocks, Blkidx, Valtbl, Fuel, Memo),
    Q = xa_air_opt_l_fmm_lin_m(al_nth(1, A), Blocks, Blkidx, Valtbl, Fuel, al_cdr(P)),
    al_cons(xa_air_opt_l_fmm_lin_ok(xa_air_opt_l_fmm_lin_arith(O, al_car(P), al_car(Q))), al_cdr(Q)).

%% Affine form `l` when its coefficient and constant stay below 2^28 (so a product of two terms stays below 2^56),
%% else nil.
xa_air_opt_l_fmm_lin_ok(L) ->
    case ((is_list(L) andalso L =/= []) andalso
        (al_nth(1, L) < 268435456) andalso
        (al_nth(1, L) > -268435456) andalso
        (al_nth(2, L) < 268435456) andalso
        (al_nth(2, L) > -268435456)) of
        true -> L;
        false -> nil
    end.

%% Affine form of AIR-L integer op `o` (l.add, l.sub, l.mul, l.shl, l.sar) of affine operands `p` and `q`, or nil:
%% products and shifts need a constant factor (shifts by at most 28), and a right shift only applies when it divides
%% both terms exactly.
xa_air_opt_l_fmm_lin_arith(O, P, Q) ->
    case ((P =:= nil orelse P =:= []) orelse (Q =:= nil orelse Q =:= [])) of
        true -> nil;
        false -> case (O =:= "l.add") of
            true -> xa_air_opt_l_fmm_lin_sum(P, Q, 1);
            false -> case (O =:= "l.sub") of
                true -> xa_air_opt_l_fmm_lin_sum(P, Q, -1);
                false -> case ((O =:= "l.mul") andalso al_null(al_car(Q))) of
                    true -> [al_car(P), al_wrap((al_nth(1, P) * al_nth(2, Q))), al_wrap((al_nth(2, P) * al_nth(2, Q)))];
                    false -> case ((O =:= "l.mul") andalso al_null(al_car(P))) of
                        true -> [al_car(Q), al_wrap((al_nth(1, Q) * al_nth(2, P))), al_wrap((al_nth(2, Q) * al_nth(2, P)))];
                        false -> case ((not al_null(al_car(Q))) orelse (al_nth(2, Q) < 0) orelse (al_nth(2, Q) > 28)) of
                            true -> nil;
                            false -> case (O =:= "l.shl") of
                                true -> [
                                    al_car(P),
                                    al_wrap((al_nth(1, P) * al_wrap((1 bsl (al_nth(2, Q) band 63))))),
                                    al_wrap((al_nth(2, P) * al_wrap((1 bsl (al_nth(2, Q) band 63)))))
                                ];
                                false -> case ((O =:= "l.sar") andalso
                                    (al_mod(al_nth(1, P), al_wrap((1 bsl (al_nth(2, Q) band 63)))) =:= 0) andalso
                                    (al_mod(al_nth(2, P), al_wrap((1 bsl (al_nth(2, Q) band 63)))) =:= 0)) of
                                    true -> [
                                        al_car(P),
                                        al_wrap(al_div(al_nth(1, P), al_wrap((1 bsl (al_nth(2, Q) band 63))))),
                                        al_wrap(al_div(al_nth(2, P), al_wrap((1 bsl (al_nth(2, Q) band 63)))))
                                    ];
                                    false -> nil
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Affine `p + s * q` (s = 1 or -1) when the operands share their root or one is a constant, else nil.
% -spec xa_air_opt_l_fmm_lin_sum(any(), any(), integer()) -> any().
xa_air_opt_l_fmm_lin_sum(P, Q, S) ->
    case al_null(al_car(Q)) of
        true -> [al_car(P), al_nth(1, P), al_wrap((al_nth(2, P) + al_wrap((S * al_nth(2, Q)))))];
        false -> case al_null(al_car(P)) of
            true -> [al_car(Q), al_wrap((S * al_nth(1, Q))), al_wrap((al_nth(2, P) + al_wrap((S * al_nth(2, Q)))))];
            false -> case (al_car(P) =:= al_car(Q)) of
                true -> K = al_wrap((al_nth(1, P) + al_wrap((S * al_nth(1, Q))))),
                [
                    case (K =:= 0) of
                        true -> nil;
                        false -> al_car(P)
                    end,
                    K,
                    al_wrap((al_nth(2, P) + al_wrap((S * al_nth(2, Q)))))
                ];
                false -> nil
            end
        end
    end.

%% `(form . memo)` of block parameter `n`: itself as a root (`k` 8 for a val, 1 for an i64) in a loop header, an entry
%% block or when its incoming values disagree, else the common form of the values its non-cold predecessors pass.
% -spec xa_air_opt_l_fmm_lin_param(any(), any(), any(), any(), integer(), any()) -> any().
xa_air_opt_l_fmm_lin_param(N, Blocks, Blkidx, Valtbl, Fuel, Memo) ->
    Ve = maps:get(N, Valtbl, nil),
    Bi = case (is_list(Ve) andalso Ve =/= []) of
        true -> al_nth(3, Ve);
        false -> nil
    end,
    Root = [
        N,
        case ((is_list(Ve) andalso Ve =/= []) andalso al_truthy(xa_air_v_type_is_p(al_nth(1, Ve), "val"))) of
            true -> 8;
            false -> 1
        end,
        0
    ],
    Tb = case (is_number(Bi) andalso (Bi >= 0) andalso (Bi < al_len(Blocks))) of
        true -> al_at(Blocks, Bi);
        false -> nil
    end,
    case ((Tb =:= nil orelse Tb =:= []) orelse
        al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(Tb), "loop-header"))) of
        true -> al_cons(Root, Memo);
        false ->
            U = xa_air_opt_l_fmm_lin_in(Blocks, 0, al_len(Blocks), Tb, N, Blkidx, Valtbl, Fuel, al_cons(none, Memo)),
            al_cons(case ((al_car(U) =:= none) orelse (al_car(U) =:= mixed)) of
    true -> Root;
    false -> al_car(U)
end, al_cdr(U))
    end.

%% Unifies the affine forms of the values the terminators of the non-cold blocks b..nb-1 pass to parameter `n` of
%% block `tb`, from state `st` = `(acc . memo)`: `acc` is `'none` before any value, then their common form, or `'mixed`
%% once one differs.
% -spec xa_air_opt_l_fmm_lin_in(any(), integer(), integer(), any(), any(), any(), any(), integer(), any()) -> any().
xa_air_opt_l_fmm_lin_in(Blocks, B, Nb, Tb, N, Blkidx, Valtbl, Fuel, St) ->
    case ((B >= Nb) orelse (al_car(St) =:= mixed)) of
        true -> St;
        false ->
            Blk = al_at(Blocks, B),
            Tm = xa_air_blk_term(Blk),
            Ops = case ((Tm =:= nil orelse Tm =:= []) orelse
                al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(Blk), "cold"))) of
                true -> nil;
                false ->
                    xa_air_opt_l_fmm_edge_args(
                        xa_air_term_args(Tm),
                        xa_air_blk_name(Tb),
                        xa_air_opt_l_fmm_param_pos(xa_air_blk_params(Tb), N, 0),
                        nil
                    )
            end,
            xa_air_opt_l_fmm_lin_in(
                Blocks,
                al_wrap((B + 1)),
                Nb,
                Tb,
                N,
                Blkidx,
                Valtbl,
                Fuel,
                xa_air_opt_l_fmm_lin_join(Ops, Blocks, Blkidx, Valtbl, Fuel, St)
            )
    end.

%% Folds the affine forms of operands `ops` into unification state `st` (see xa-air-opt-l-fmm-lin-in).
% -spec xa_air_opt_l_fmm_lin_join(any(), any(), any(), any(), integer(), any()) -> any().
xa_air_opt_l_fmm_lin_join(Ops, Blocks, Blkidx, Valtbl, Fuel, St) ->
    case ((not (is_list(Ops) andalso Ops =/= [])) orelse (al_car(St) =:= mixed)) of
        true -> St;
        false ->
            R = xa_air_opt_l_fmm_lin_m(al_car(Ops), Blocks, Blkidx, Valtbl, Fuel, al_cdr(St)),
            L = al_car(R),
            Acc = al_car(St),
            xa_air_opt_l_fmm_lin_join(
                al_cdr(Ops),
                Blocks,
                Blkidx,
                Valtbl,
                Fuel,
                al_cons(case (L =:= nil orelse L =:= []) of
                    true -> mixed;
                    false -> case (Acc =:= none) of
                        true -> L;
                        false -> case (Acc =:= L) of
                            true -> Acc;
                            false -> mixed
                        end
                    end
                end, al_cdr(R))
            )
    end.

%% Index of the parameter named `n` in block parameter list `ps` (from `i`), or -1.
% -spec xa_air_opt_l_fmm_param_pos(any(), any(), integer()) -> integer().
xa_air_opt_l_fmm_param_pos(Ps, N, I) ->
    case (not (is_list(Ps) andalso Ps =/= [])) of
        true -> -1;
        false -> case (xa_air_v_param_name(al_car(Ps)) =:= N) of
            true -> I;
            false -> xa_air_opt_l_fmm_param_pos(al_cdr(Ps), N, al_wrap((I + 1)))
        end
    end.

%% Pushes onto `acc` the operand at position `k` of every `blk-ref` to block `name` among terminator operands `ops`.
% -spec xa_air_opt_l_fmm_edge_args(any(), any(), integer(), any()) -> any().
xa_air_opt_l_fmm_edge_args(Ops, Name, K, Acc) ->
    case ((not (is_list(Ops) andalso Ops =/= [])) orelse (K < 0)) of
        true -> Acc;
        false -> case ((xa_air_v_op_tag(al_car(Ops)) =:= 'blk-ref') andalso
            (xa_air_v_op_arg1(al_car(Ops)) =:= Name) andalso
            (K < xa_list_len(xa_air_v_op_arg2(al_car(Ops))))) of
            true -> xa_air_opt_l_fmm_edge_args(
                al_cdr(Ops),
                Name,
                K,
                al_cons(al_nth(K, xa_air_v_op_arg2(al_car(Ops))), Acc)
            );
            false -> xa_air_opt_l_fmm_edge_args(al_cdr(Ops), Name, K, Acc)
        end
    end.

%% Per-iteration step of induction root `r` in U(r) units: the common `c / k0` of the incoming values of `r` affine in
%% `r` itself (`(r k0 c)`, a latch's update), or nil when there is none, they differ or the step is 0.
% -spec xa_air_opt_l_fmm_iv_step(any(), integer(), any(), any(), any()) -> any().
xa_air_opt_l_fmm_iv_step(R, K0, Blocks, Blkidx, Valtbl) ->
    Ve = maps:get(R, Valtbl, nil),
    Bi = case (is_list(Ve) andalso Ve =/= []) of
        true -> al_nth(3, Ve);
        false -> nil
    end,
    Tb = case (is_number(Bi) andalso (Bi >= 0) andalso (Bi < al_len(Blocks))) of
        true -> al_at(Blocks, Bi);
        false -> nil
    end,
    Pos = case (Tb =:= nil orelse Tb =:= []) of
        true -> -1;
        false -> xa_air_opt_l_fmm_param_pos(xa_air_blk_params(Tb), R, 0)
    end,
    Ins = case (Pos < 0) of
        true -> nil;
        false -> xa_air_opt_l_fmm_all_in(Blocks, 0, al_len(Blocks), xa_air_blk_name(Tb), Pos, nil)
    end,
    St = xa_air_opt_l_fmm_steps(Ins, R, K0, Blocks, Blkidx, Valtbl, none),
    case ((St =:= none) orelse (St =:= mixed) orelse (St =:= 0)) of
        true -> nil;
        false -> St
    end.

%% Every operand the terminators of blocks b..nb-1 pass at position `k` to block `name`.
% -spec xa_air_opt_l_fmm_all_in(any(), integer(), integer(), any(), integer(), any()) -> any().
xa_air_opt_l_fmm_all_in(Blocks, B, Nb, Name, K, Acc) ->
    case (B >= Nb) of
        true -> Acc;
        false ->
            Tm = xa_air_blk_term(al_at(Blocks, B)),
            xa_air_opt_l_fmm_all_in(
                Blocks,
                al_wrap((B + 1)),
                Nb,
                Name,
                K,
                case (Tm =:= nil orelse Tm =:= []) of
                    true -> Acc;
                    false -> xa_air_opt_l_fmm_edge_args(xa_air_term_args(Tm), Name, K, Acc)
                end
            )
    end.

%% Folds the steps of the incoming values `ops` of root `r` (xa-air-opt-l-fmm-iv-step) into `acc`.
% -spec xa_air_opt_l_fmm_steps(any(), any(), integer(), any(), any(), any(), any()) -> any().
xa_air_opt_l_fmm_steps(Ops, R, K0, Blocks, Blkidx, Valtbl, Acc) ->
    case ((not (is_list(Ops) andalso Ops =/= [])) orelse (Acc =:= mixed)) of
        true -> Acc;
        false ->
            L = xa_air_opt_l_fmm_lin(al_car(Ops), Blocks, Blkidx, Valtbl, 24),
            xa_air_opt_l_fmm_steps(
                al_cdr(Ops),
                R,
                K0,
                Blocks,
                Blkidx,
                Valtbl,
                case ((L =:= nil orelse L =:= []) orelse (not (al_car(L) =:= R))) of
                    true -> Acc;
                    false -> case ((not (al_nth(1, L) =:= K0)) orelse (not (al_mod(al_nth(2, L), K0) =:= 0))) of
                        true -> mixed;
                        false -> case ((Acc =:= none) orelse (Acc =:= al_wrap(al_div(al_nth(2, L), K0)))) of
                            true -> al_wrap(al_div(al_nth(2, L), K0));
                            false -> mixed
                        end
                    end
                end
            )
    end.

%% Affine byte offset `(root k c)` of memory instruction `ins` (`disp` for l.load / l.store, `idx * scale + disp` for
%% l.loadx / l.storex), or nil.
xa_air_opt_l_fmm_addr(Ins, Blocks, Blkidx, Valtbl) ->
    O = al_str(xa_air_inst_op(Ins)),
    A = xa_air_inst_args(Ins),
    case (((O =:= "l.load") orelse (O =:= "l.store")) andalso
        (not al_null(xa_air_opt_l_fmm_imm(al_nth(2, A))))) of
        true -> [nil, 0, xa_air_opt_l_fmm_imm(al_nth(2, A))];
        false -> case ((O =:= "l.loadx") orelse (O =:= "l.storex")) of
            true -> L = xa_air_opt_l_fmm_lin(al_nth(2, A), Blocks, Blkidx, Valtbl, 24),
            S = xa_air_opt_l_fmm_imm(al_nth(3, A)),
            D = xa_air_opt_l_fmm_imm(al_nth(4, A)),
            case ((L =:= nil orelse L =:= []) orelse
                (S =:= nil orelse S =:= []) orelse
                (D =:= nil orelse D =:= [])) of
                true -> nil;
                false -> xa_air_opt_l_fmm_lin_ok([al_car(L), al_wrap((al_nth(1, L) * S)), al_wrap((al_wrap((al_nth(2, L) * S)) + D))])
            end;
            false -> nil
        end
    end.

%% Pushes onto `acc` `(base addr)` (canonical base, xa-air-opt-l-fmm-addr) for every `l.store` / `l.storex` of `insts`
%% from index `i` whose stored value (its last operand) is a name of set `vals`.
% -spec xa_air_opt_l_fmm_blk_stores(list(), integer(), any(), any(), any(), any(), any()) -> any().
xa_air_opt_l_fmm_blk_stores(Insts, I, Blocks, Blkidx, Vals, Valtbl, Acc) ->
    case (I >= al_len(Insts)) of
        true -> Acc;
        false ->
            Ins = al_at(Insts, I),
            Op = al_str(xa_air_inst_op(Ins)),
            A = xa_air_inst_args(Ins),
            V = case (((Op =:= "l.store") orelse (Op =:= "l.storex")) andalso
                (is_list(A) andalso A =/= []) andalso
                al_pairp(al_cdr(A))) of
                true -> al_car(lists:reverse(A));
                false -> nil
            end,
            xa_air_opt_l_fmm_blk_stores(
                Insts,
                al_wrap((I + 1)),
                Blocks,
                Blkidx,
                Vals,
                Valtbl,
                case ((not (V =:= nil orelse V =:= [])) andalso
                    (xa_air_v_op_tag(V) =:= var) andalso
                    maps:is_key(xa_air_v_op_arg1(V), Vals) andalso
                    (xa_air_v_op_tag(al_nth(1, A)) =:= var)) of
                    true ->
                        al_cons([
                    xa_air_opt_l_fmm_base(xa_air_v_op_arg1(al_nth(1, A)), Blocks, Valtbl, 8),
                    xa_air_opt_l_fmm_addr(Ins, Blocks, Blkidx, Valtbl)
                ], Acc);
                    false -> Acc
                end
            )
    end.

%% xa-air-opt-l-fmm-blk-stores over blocks b..nb-1.
% -spec xa_air_opt_l_fmm_mem_scan(any(), integer(), integer(), any(), any(), any(), any()) -> any().
xa_air_opt_l_fmm_mem_scan(Blocks, B, Nb, Blkidx, Vals, Valtbl, Acc) ->
    case (B >= Nb) of
        true -> Acc;
        false ->
            xa_air_opt_l_fmm_mem_scan(
                Blocks,
                al_wrap((B + 1)),
                Nb,
                Blkidx,
                Vals,
                Valtbl,
                xa_air_opt_l_fmm_blk_stores(
                    xa_air_blk_insts(al_at(Blocks, B)),
                    0,
                    Blocks,
                    Blkidx,
                    Vals,
                    Valtbl,
                    Acc
                )
            )
    end.

%% `(base addr)` of every `l.load` / `l.loadx` that names of worklist `wl` are, or are computed from through
%% instruction operands (at most `fuel` names, block parameters ending a path), pushed onto `acc`.
% -spec xa_air_opt_l_fmm_loads(any(), any(), any(), any(), any(), integer(), any()) -> any().
xa_air_opt_l_fmm_loads(Wl, Seen, Blocks, Blkidx, Valtbl, Fuel, Acc) ->
    case ((Wl =:= nil orelse Wl =:= []) orelse (Fuel =< 0)) of
        true -> Acc;
        false -> case (al_null(al_car(Wl)) orelse maps:is_key(al_car(Wl), Seen)) of
            true -> xa_air_opt_l_fmm_loads(al_cdr(Wl), Seen, Blocks, Blkidx, Valtbl, Fuel, Acc);
            false -> Ins = xa_air_opt_l_fmm_def_inst(al_car(Wl), Blocks, Valtbl),
            Op = case (Ins =:= nil orelse Ins =:= []) of
                true -> "";
                false -> al_str(xa_air_inst_op(Ins))
            end,
            A = case (Ins =:= nil orelse Ins =:= []) of
                true -> nil;
                false -> xa_air_inst_args(Ins)
            end,
            Ld = (((Op =:= "l.load") orelse (Op =:= "l.loadx")) andalso
                al_pairp(al_cdr(A)) andalso
                (xa_air_v_op_tag(al_nth(1, A)) =:= var)),
            xa_air_opt_l_fmm_loads(
                xa_air_opt_l_fmm_var_names(A, al_cdr(Wl)),
                al_put(Seen, al_car(Wl), true),
                Blocks,
                Blkidx,
                Valtbl,
                al_wrap((Fuel - 1)),
                case al_truthy(Ld) of
                    true ->
                        al_cons([
                    xa_air_opt_l_fmm_base(xa_air_v_op_arg1(al_nth(1, A)), Blocks, Valtbl, 8),
                    xa_air_opt_l_fmm_addr(Ins, Blocks, Blkidx, Valtbl)
                ], Acc);
                    false -> Acc
                end
            )
        end
    end.

%% Pushes onto `acc` the names of the `(var n)` operands of operand list `ops`.
xa_air_opt_l_fmm_var_names(Ops, Acc) ->
    case (not (is_list(Ops) andalso Ops =/= [])) of
        true -> Acc;
        false -> case (xa_air_v_op_tag(al_car(Ops)) =:= var) of
            true -> xa_air_opt_l_fmm_var_names(al_cdr(Ops), al_cons(xa_air_v_op_arg1(al_car(Ops)), Acc));
            false -> xa_air_opt_l_fmm_var_names(al_cdr(Ops), Acc)
        end
    end.

%% True when load `ld` reads, a whole positive number of iterations later, the element store `st` writes (both
%% `(base addr)`): one base and root, one nonzero coefficient `k`, and `(c_st - c_ld) / (k * step)` an integer >= 1.
xa_air_opt_l_fmm_lag_p(St, Ld, Blocks, Blkidx, Valtbl) ->
    Sa = al_nth(1, St),
    La = al_nth(1, Ld),
    R = case (is_list(Sa) andalso Sa =/= []) of
        true -> al_car(Sa);
        false -> nil
    end,
    K = case (is_list(Sa) andalso Sa =/= []) of
        true -> al_nth(1, Sa);
        false -> 0
    end,
    Ve = case (R =:= nil orelse R =:= []) of
        true -> nil;
        false -> maps:get(R, Valtbl, nil)
    end,
    Dlt = case ((not (R =:= nil orelse R =:= [])) andalso
        (al_car(St) =:= al_car(Ld)) andalso
        (is_list(La) andalso La =/= []) andalso
        (al_car(La) =:= R) andalso
        (al_nth(1, La) =:= K) andalso
        (not (K =:= 0))) of
        true ->
            xa_air_opt_l_fmm_iv_step(
                R,
                case ((is_list(Ve) andalso Ve =/= []) andalso al_truthy(xa_air_v_type_is_p(al_nth(1, Ve), "val"))) of
                    true -> 8;
                    false -> 1
                end,
                Blocks,
                Blkidx,
                Valtbl
            );
        false -> nil
    end,
    U = case (Dlt =:= nil orelse Dlt =:= []) of
        true -> 0;
        false -> al_wrap((K * Dlt))
    end,
    D = case (Dlt =:= nil orelse Dlt =:= []) of
        true -> 0;
        false -> al_wrap((al_nth(2, Sa) - al_nth(2, La)))
    end,
    ((not (U =:= 0)) andalso (al_mod(D, U) =:= 0) andalso (al_wrap(al_div(D, U)) >= 1)).

%% True when some store of `sts` and load of `lds` satisfy xa-air-opt-l-fmm-lag-p.
xa_air_opt_l_fmm_any_lag_p(Sts, Lds, AllLds, Blocks, Blkidx, Valtbl) ->
    case (not (is_list(Sts) andalso Sts =/= [])) of
        true -> nil;
        false -> case (not (is_list(Lds) andalso Lds =/= [])) of
            true -> xa_air_opt_l_fmm_any_lag_p(al_cdr(Sts), AllLds, AllLds, Blocks, Blkidx, Valtbl);
            false -> case al_truthy(xa_air_opt_l_fmm_lag_p(al_car(Sts), al_car(Lds), Blocks, Blkidx, Valtbl)) of
                true -> true;
                false -> xa_air_opt_l_fmm_any_lag_p(Sts, al_cdr(Lds), AllLds, Blocks, Blkidx, Valtbl)
            end
        end
    end.

%% True when the select is carried through memory: a value it reaches (xa-air-opt-l-fmm-reach from `dst`) is stored to
%% an element that a load feeding operand `x` or `y` reads on a later iteration of the store's induction variable
%% (xa-air-opt-l-fmm-lag-p: a projected Gauss-Seidel sweep reads v[i-1] after writing v[i] = max(...) on the iteration
%% before). A select would put its latency on that recurrence every iteration, while a predicted branch whose taken arm
%% is a fresh load breaks the chain; an in-place v[i] = min(v[i], d) or a store to other elements keeps its select.
xa_air_opt_l_fmm_mem_carried_p(Blocks, Blkidx, Valtbl, Dst, X, Y) ->
    Vals = xa_air_opt_l_fmm_reach([Dst], #{}, Blocks, Blkidx, 64),
    Sts = xa_air_opt_l_fmm_mem_scan(Blocks, 0, al_len(Blocks), Blkidx, Vals, Valtbl, nil),
    Lds = case (is_list(Sts) andalso Sts =/= []) of
        true ->
            xa_air_opt_l_fmm_loads(
                xa_air_opt_l_fmm_var_names([X, Y], nil),
                #{},
                Blocks,
                Blkidx,
                Valtbl,
                96,
                nil
            );
        false -> nil
    end,
    xa_air_opt_l_fmm_any_lag_p(Sts, Lds, Lds, Blocks, Blkidx, Valtbl).

%% `(sel shape fcmp-inst)` when block `blk` ends in a fusable min/max `br` (see the section comment), else nil.
xa_air_opt_l_fmm_match(Blk, Blocks, Blkidx, Valtbl) ->
    Term = xa_air_blk_term(Blk),
    Targs = case ((not (Term =:= nil orelse Term =:= [])) andalso (al_str(xa_air_term_op(Term)) =:= "br")) of
        true -> xa_air_term_args(Term);
        false -> nil
    end,
    Shp = case ((is_list(Targs) andalso Targs =/= []) andalso
        (xa_list_len(Targs) =:= 3) andalso
        (xa_air_v_op_tag(al_nth(0, Targs)) =:= var) andalso
        (xa_air_v_op_tag(al_nth(1, Targs)) =:= 'blk-ref') andalso
        (xa_air_v_op_tag(al_nth(2, Targs)) =:= 'blk-ref')) of
        true -> xa_air_opt_l_fmm_shape(al_nth(1, Targs), al_nth(2, Targs), Term, Blocks, Blkidx);
        false -> nil
    end,
    Insts = xa_air_blk_insts(Blk),
    Ci = case (Shp =:= nil orelse Shp =:= []) of
        true -> nil;
        false -> xa_air_opt_l_fmm_def(Insts, al_wrap((al_len(Insts) - 1)), xa_air_v_op_arg1(al_nth(0, Targs)))
    end,
    Cargs = case (Ci =:= nil orelse Ci =:= []) of
        true -> nil;
        false -> xa_air_inst_args(Ci)
    end,
    Pred = case ((Ci =:= nil orelse Ci =:= []) orelse (not (xa_list_len(Cargs) =:= 3))) of
        true -> nil;
        false -> xa_air_opt_l_fmm_pred(Cargs)
    end,
    Tv = case (Pred =:= nil orelse Pred =:= []) of
        true -> nil;
        false -> xa_air_opt_l_fmm_at(al_nth(3, Shp), al_nth(5, Shp))
    end,
    Fv = case (Pred =:= nil orelse Pred =:= []) of
        true -> nil;
        false -> xa_air_opt_l_fmm_at(al_nth(4, Shp), al_nth(5, Shp))
    end,
    case ((not (Pred =:= nil orelse Pred =:= [])) andalso
        (xa_air_v_op_tag(Tv) =:= var) andalso
        (xa_air_v_op_tag(Fv) =:= var) andalso
        al_truthy(xa_air_v_type_is_p(xa_air_v_op_type(Tv, Valtbl), "f64")) andalso
        al_truthy(xa_air_v_type_is_p(xa_air_v_op_type(Fv, Valtbl), "f64"))) of
        true ->
            Sel = xa_air_opt_l_fmm_sel(Pred, al_nth(1, Cargs), al_nth(2, Cargs), Tv, Fv),
            Dst = case (Sel =:= nil orelse Sel =:= []) of
                true -> nil;
                false -> xa_air_opt_l_fmm_dest(al_nth(3, Shp), al_nth(5, Shp), Blocks, Blkidx)
            end,
            case (Sel =:= nil orelse Sel =:= []) of
                true -> nil;
                false -> case ((not (Dst =:= nil orelse Dst =:= [])) andalso
                    al_truthy(xa_air_opt_l_fmm_carried_p(
                        [Dst],
                        #{},
                        Blocks,
                        Blkidx,
                        xa_air_v_op_arg1(al_nth(1, Cargs)),
                        xa_air_v_op_arg1(al_nth(2, Cargs)),
                        64
                    ))) of
                    true -> nil;
                    false -> case ((not (Dst =:= nil orelse Dst =:= [])) andalso
                        al_truthy(xa_air_opt_l_fmm_mem_carried_p(Blocks, Blkidx, Valtbl, Dst, al_nth(1, Cargs), al_nth(2, Cargs)))) of
                        true -> nil;
                        false -> [Sel, Shp, Ci]
                    end
                end
            end;
        false -> nil
    end.

%% Block `blk` rewritten for match `m` (xa-air-opt-l-fmm-match): the select appended as `(= (nm f64) (op p q))` and
%% the `br` replaced by the arms' common terminator taking `nm` at the differing operand.
xa_air_opt_l_fmm_rewrite(Blk, M, Nm) ->
    Sel = al_nth(0, M),
    Shp = al_nth(1, M),
    Insts = xa_air_blk_insts(Blk),
    Si = xa_air_mk_inst(
        [[Nm, "f64"]],
        al_nth(0, Sel),
        [al_nth(1, Sel), al_nth(2, Sel)],
        nil,
        xa_air_inst_src(al_nth(2, M)),
        nil
    ),
    xa_air_mk_blk(
        xa_air_blk_id(Blk),
        xa_air_blk_name(Blk),
        xa_air_blk_params(Blk),
        xa_air_opt_licm_vec_append(Insts, 0, al_len(Insts), [Si], nil),
        xa_air_mk_term(
            al_nth(0, Shp),
            xa_air_opt_l_fmm_set(al_nth(3, Shp), al_nth(5, Shp), [var, Nm]),
            al_nth(2, Shp),
            al_nth(1, Shp)
        ),
        xa_air_blk_attrs(Blk)
    ).

%% First `(name . n)` with name `fmm_<n>` (n counting up) unused by the value table and the block index.
% -spec xa_air_opt_l_fmm_fresh(integer(), any(), any()) -> any().
xa_air_opt_l_fmm_fresh(N, Valtbl, Blkidx) ->
    Nm = ("fmm_" ++ al_str(N)),
    case ((not al_null(maps:get(Nm, Valtbl, nil))) orelse (not al_null(maps:get(Nm, Blkidx, nil)))) of
        true -> xa_air_opt_l_fmm_fresh(al_wrap((N + 1)), Valtbl, Blkidx);
        false -> al_cons(Nm, N)
    end.

%% Rewrites every fusable block from index `b` on: `(blocks-in-order . changed)`.
% -spec xa_air_opt_l_fmm_scan(any(), integer(), integer(), any(), any(), integer(), any(), any()) -> any().
xa_air_opt_l_fmm_scan(Blocks, B, Nb, Valtbl, Blkidx, N, Acc, Changed) ->
    case (B >= Nb) of
        true -> al_cons(lists:reverse(Acc), Changed);
        false ->
            Blk = al_at(Blocks, B),
            M = xa_air_opt_l_fmm_match(Blk, Blocks, Blkidx, Valtbl),
            case (M =:= nil orelse M =:= []) of
                true -> xa_air_opt_l_fmm_scan(Blocks, al_wrap((B + 1)), Nb, Valtbl, Blkidx, N, al_cons(Blk, Acc), Changed);
                false ->
                    Nr = xa_air_opt_l_fmm_fresh(N, Valtbl, Blkidx),
                    xa_air_opt_l_fmm_scan(
                        Blocks,
                        al_wrap((B + 1)),
                        Nb,
                        Valtbl,
                        Blkidx,
                        al_wrap((al_cdr(Nr) + 1)),
                        al_cons(xa_air_opt_l_fmm_rewrite(Blk, M, al_car(Nr)), Acc),
                        true
                    )
            end
    end.

%% Fuses every branchy f64 min/max `br` of `fn` into l.fmin / l.fmax. It runs on the cleaned CFG (after
%% xa-air-opt-l-fn-core: threaded joins, no dead arm code); a rewrite only drops edges (a duplicate one, or the edges to
%% two arms the block replicates), so block ids stay valid. Arms left without a predecessor are pruned, and DCE drops
%% each `l.fcmp` the `br` was its only use of.
xa_air_opt_l_fminmax_fn(Fn) ->
    Blocks = xa_air_fn_blocks(Fn),
    case (al_len(Blocks) =< 1) of
        true -> Fn;
        false ->
            R = xa_air_opt_l_fmm_scan(
                Blocks,
                0,
                al_len(Blocks),
                xa_air_fn_valtbl(Fn),
                xa_air_fn_blkidx(Fn),
                0,
                nil,
                nil
            ),
            case al_null(al_cdr(R)) of
                true -> Fn;
                false -> xa_air_opt_dce_fn(xa_air_opt_prune_unreachable(xa_air_opt_rebuild_fn_bi(Fn, xa_air_list_to_vec(al_car(R)), xa_air_fn_blkidx(Fn))))
            end
    end.

%% Counts incoming edges into `!map` `pm` for every `blk-ref` operand in `args`, including the target each `sw-arm` wraps.
% !unique: Pm: !map, -> !map
% -spec xa_air_opt_l_dp_count_ops(any(), any(), map()) -> map().
xa_air_opt_l_dp_count_ops(Args, Blkidx, Pm) ->
    case (not (is_list(Args) andalso Args =/= [])) of
        true -> Pm;
        false ->
            O = al_car(Args),
            Tag = xa_air_v_op_tag(O),
            Bref = case (Tag =:= 'sw-arm') of
                true -> xa_air_v_op_arg2(O);
                false -> O
            end,
            Tname = case ((is_list(Bref) andalso Bref =/= []) andalso (xa_air_v_op_tag(Bref) =:= 'blk-ref')) of
                true -> xa_air_v_op_arg1(Bref);
                false -> nil
            end,
            Tid = case (Tname =:= nil orelse Tname =:= []) of
                true -> nil;
                false -> maps:get(Tname, Blkidx, nil)
            end,
            xa_air_opt_l_dp_count_ops(
                al_cdr(Args),
                Blkidx,
                case (Tid =:= nil orelse Tid =:= []) of
                    true -> Pm;
                    false ->
                        C = maps:get(Tid, Pm, nil),
                        al_put(Pm, Tid, al_wrap((case (C =:= nil orelse C =:= []) of
                    true -> 0;
                    false -> C
                end + 1)))
                end
            )
    end.

%% Scans instructions i..n-1 of a block to count abnormal edges (`h.case`/`h.catch.enter`) into `!map` `pm`.
% !unique: Pm: !map, -> !map
% -spec xa_air_opt_l_dp_count_insts(list(), integer(), integer(), any(), map()) -> map().
xa_air_opt_l_dp_count_insts(Insts, I, N, Blkidx, Pm) ->
    case (I >= N) of
        true -> Pm;
        false ->
            Ins = al_at(Insts, I),
            Op0 = xa_air_inst_op(Ins),
            Op = case is_list(Op0) of
                true -> Op0;
                false -> al_str(Op0)
            end,
            xa_air_opt_l_dp_count_insts(
                Insts,
                al_wrap((I + 1)),
                N,
                Blkidx,
                case ((al_len(Op) > 1) andalso
                    (al_at(Op, 0) =:= 104) andalso
                    ((Op =:= "h.case") orelse (Op =:= "h.catch.enter"))) of
                    true -> xa_air_opt_l_dp_count_ops(xa_air_inst_args(Ins), Blkidx, Pm);
                    false -> Pm
                end
            )
    end.

%% Counts all incoming CFG edges for blocks b..nb-1 into `!map` `pm`; entry (0) and handler blocks are pinned to >= 2.
% !unique: Pm: !map, -> !map
% -spec xa_air_opt_l_dp_pred_counts(list(), integer(), integer(), any(), map()) -> map().
xa_air_opt_l_dp_pred_counts(Blocks, B, Nb, Blkidx, Pm) ->
    case (B >= Nb) of
        true -> Pm;
        false ->
            Blk = al_at(Blocks, B),
            Insts = xa_air_blk_insts(Blk),
            Tm = xa_air_blk_term(Blk),
            Pm1 = xa_air_opt_l_dp_count_insts(
                Insts,
                0,
                al_len(Insts),
                Blkidx,
                case ((B =:= 0) orelse al_truthy(xa_air_opt_tags_has_p(xa_air_blk_attrs(Blk), "handler"))) of
                    true -> al_put(Pm, B, 2);
                    false -> Pm
                end
            ),
            xa_air_opt_l_dp_pred_counts(
                Blocks,
                al_wrap((B + 1)),
                Nb,
                Blkidx,
                case (Tm =:= nil orelse Tm =:= []) of
                    true -> Pm1;
                    false -> xa_air_opt_l_dp_count_ops(xa_air_term_args(Tm), Blkidx, Pm1)
                end
            )
    end.

%% True when SSA var `vx` is defined strictly after `vy` in RPO/instruction order (so `vy` dominates `vx`).
xa_air_opt_l_dp_after_p(Vx, Vy, Valtbl, RpoPos) ->
    Ex = xa_air_v_val_entry(Vx, Valtbl),
    Ey = xa_air_v_val_entry(Vy, Valtbl),
    case ((Ex =:= nil orelse Ex =:= []) orelse (Ey =:= nil orelse Ey =:= [])) of
        true -> nil;
        false ->
            Rx = xa_air_opt_rn_get(RpoPos, al_nth(3, Ex)),
            Ry = xa_air_opt_rn_get(RpoPos, al_nth(3, Ey)),
            ((not (Rx =:= nil orelse Rx =:= [])) andalso
                (not (Ry =:= nil orelse Ry =:= [])) andalso
                ((Rx > Ry) orelse ((Rx =:= Ry) andalso (al_nth(4, Ex) > al_nth(4, Ey)))))
    end.

%% True when SSA var `v` has plain `i64` type and no special refinement facts.
xa_air_opt_l_dp_plain_i64_p(V, Valtbl) ->
    E = xa_air_v_val_entry(V, Valtbl),
    case (not (E =:= nil orelse E =:= [])) of
        true ->
            case al_truthy(xa_air_v_type_is_p(al_nth(1, E), "i64")) of
                true ->
                    al_null(al_nth(2, E));
                false -> nil
            end;
        false -> nil
    end.

%% Chooses `(from-var . rep-opnd)` for an `a == b` branch predicate on plain `i64` operands, else nil.
xa_air_opt_l_dp_eq_pair(A, B, Valtbl, RpoPos) ->
    Ta = xa_air_v_op_tag(A),
    Tb = xa_air_v_op_tag(B),
    case ((Ta =:= var) andalso
        (Tb =:= 'imm-i') andalso
        al_truthy(begin
            K = xa_air_v_op_arg1(B),
            case is_number(K) of
                true ->
                    case (not is_float(K)) of true -> xa_air_l_fixnum_fits(K); false -> nil end;
                false -> nil
            end
        end) andalso
        al_truthy(xa_air_opt_l_dp_plain_i64_p(xa_air_v_op_arg1(A), Valtbl))) of
        true -> al_cons(xa_air_v_op_arg1(A), B);
        false -> case ((Tb =:= var) andalso
            (Ta =:= 'imm-i') andalso
            al_truthy(begin
                K_1 = xa_air_v_op_arg1(A),
                case is_number(K_1) of
                    true ->
                        case (not is_float(K_1)) of true -> xa_air_l_fixnum_fits(K_1); false -> nil end;
                    false -> nil
                end
            end) andalso
            al_truthy(xa_air_opt_l_dp_plain_i64_p(xa_air_v_op_arg1(B), Valtbl))) of
            true -> al_cons(xa_air_v_op_arg1(B), A);
            false -> case ((Ta =:= var) andalso
                (Tb =:= var) andalso
                al_truthy(begin
                    Va = xa_air_v_op_arg1(A),
                    Vb = xa_air_v_op_arg1(B),
                    case (not (Va =:= Vb)) of
                        true ->
                            case al_truthy(xa_air_opt_l_dp_plain_i64_p(Va, Valtbl)) of
                                true ->
                                    xa_air_opt_l_dp_plain_i64_p(Vb, Valtbl);
                                false -> nil
                            end;
                        false -> nil
                    end
                end)) of
                true -> Va_1 = xa_air_v_op_arg1(A),
                Vb_1 = xa_air_v_op_arg1(B),
                case al_truthy(xa_air_opt_l_dp_after_p(Va_1, Vb_1, Valtbl, RpoPos)) of
                    true -> al_cons(Va_1, B);
                    false -> case al_truthy(xa_air_opt_l_dp_after_p(Vb_1, Va_1, Valtbl, RpoPos)) of
                        true -> al_cons(Vb_1, A);
                        false -> nil
                    end
                end;
                false -> nil
            end
        end
    end.

%% True when instruction `(op attrs)` is an AIR-L/SIMD non-call op that cannot trigger GC (plain ALU, load, store, etc.).
xa_air_opt_l_dp_noncall_nogc_p(Op, Attrs) ->
    case (not al_truthy(xa_air_opt_gvn_special_attrs_p(Attrs))) of
        true ->
            case (al_len(Op) >= 3) of
                true ->
                    case ((al_at(Op, 0) =:= 108) orelse (al_at(Op, 0) =:= 118)) of
                        true ->
                            case (al_at(Op, 1) =:= 46) of
                                true ->
                                    begin
                                        Info = xa_air_op_info(Op),
                                        ((not (Info =:= nil orelse Info =:= [])) andalso
                                            (al_nth(0, Info) =:= "l") andalso
                                            ((al_nth(4, Info) band 156) =:= 0) andalso
                                            ((al_nth(5, Info) band 193) =:= 0) andalso
                                            (not (Op =:= "l.gc.check")) andalso
                                            (not (Op =:= "l.store.wb")) andalso
                                            (not (Op =:= "l.sys")))
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% True when `call.rt` has explicit `("nogc" t)`, zero GC/alloc/io effects, and no safepoint attribute.
xa_air_opt_l_dp_nogc_call_p(Op, Attrs) ->
    case (Op =:= "call.rt") of
        true ->
            case (is_list(Attrs) andalso Attrs =/= []) of
                true ->
                    case al_truthy(begin
                        Ng = xa_air_v_get_attr(Attrs, "nogc"),
                        ((not (Ng =:= nil orelse Ng =:= [])) andalso (not al_null(al_cdr(Ng))))
                    end) of
                        true ->
                            (((al_cdr(xa_air_v_attr_eff_mask(Attrs, 0, nil)) band 28) =:= 0) andalso
                                (not al_truthy(xa_air_v_has_attr_p(Attrs, "safepoint"))));
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Key for pure `l.ptr.add` (base var + offset var/imm) or nil.
xa_air_opt_l_dp_ptr_key(Args) ->
    case (not ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args)))) of
        true -> nil;
        false ->
            A = al_car(Args),
            B = al_nth(1, Args),
            case (not (xa_air_v_op_tag(A) =:= var)) of
                true -> nil;
                false ->
                    Bn = xa_air_v_op_arg1(A),
                    Tb = xa_air_v_op_tag(B),
                    case (Tb =:= var) of
                        true -> ("v" ++ al_str(al_len(Bn)) ++ ":" ++ Bn ++ xa_air_v_op_arg1(B));
                        false -> case (Tb =:= 'imm-i') of
                            true -> ("i" ++ al_str(xa_air_v_op_arg1(B)) ++ ":" ++ Bn);
                            false -> nil
                        end
                    end
            end
    end.

%% Key for pure `l.add` of an `i64` var and a small integer immediate, else nil.
xa_air_opt_l_dp_add_key(Args) ->
    case (not ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args)))) of
        true -> nil;
        false ->
            A = al_car(Args),
            B = al_nth(1, Args),
            case ((xa_air_v_op_tag(A) =:= var) andalso
                (xa_air_v_op_tag(B) =:= 'imm-i') andalso
                is_number(xa_air_v_op_arg1(B)) andalso
                (not is_float(xa_air_v_op_arg1(B)))) of
                true -> (al_str(xa_air_v_op_arg1(B)) ++ ":" ++ xa_air_v_op_arg1(A));
                false -> case ((xa_air_v_op_tag(B) =:= var) andalso
                    (xa_air_v_op_tag(A) =:= 'imm-i') andalso
                    is_number(xa_air_v_op_arg1(A)) andalso
                    (not is_float(xa_air_v_op_arg1(A)))) of
                    true -> (al_str(xa_air_v_op_arg1(A)) ++ ":" ++ xa_air_v_op_arg1(B));
                    false -> nil
                end
            end
    end.

%% Applies both global CSE substitutions (`gsubst`) and local path-conditioned substitutions (`lsubst`) to `ins`.
xa_air_opt_l_dp_subst_inst(Ins, Gsubst, Lsubst) ->
    I1 = case (al_len(Gsubst) =:= 0) of
        true -> Ins;
        false -> xa_air_opt_subst_inst(Ins, Gsubst)
    end,
    case (al_len(Lsubst) =:= 0) of
        true -> I1;
        false -> xa_air_opt_subst_inst(I1, Lsubst)
    end.

%% Applies both `gsubst` and `lsubst` to terminator `term`.
xa_air_opt_l_dp_subst_term(Term, Gsubst, Lsubst) ->
    T1 = case (al_len(Gsubst) =:= 0) of
        true -> Term;
        false -> xa_air_opt_subst_term(Term, Gsubst)
    end,
    case (al_len(Lsubst) =:= 0) of
        true -> T1;
        false -> xa_air_opt_subst_term(T1, Lsubst)
    end.

%% Records `ubnd` and `add1-of-zext32` metadata for a kept `l.add` instruction on `i64`.
xa_air_opt_l_dp_add_meta(D0, Args, Ubnd, Zext32, Add1) ->
    A = al_car(Args),
    B = al_nth(1, Args),
    Av = case (xa_air_v_op_tag(A) =:= var) of
        true -> xa_air_v_op_arg1(A);
        false -> nil
    end,
    Bv = case (xa_air_v_op_tag(B) =:= var) of
        true -> xa_air_v_op_arg1(B);
        false -> nil
    end,
    Ai = case (xa_air_v_op_tag(A) =:= 'imm-i') of
        true -> xa_air_v_op_arg1(A);
        false -> nil
    end,
    Bi = case (xa_air_v_op_tag(B) =:= 'imm-i') of
        true -> xa_air_v_op_arg1(B);
        false -> nil
    end,
    BaseV = case ((not (Av =:= nil orelse Av =:= [])) andalso is_number(Bi) andalso (not is_float(Bi))) of
        true -> Av;
        false -> case ((not (Bv =:= nil orelse Bv =:= [])) andalso is_number(Ai) andalso (not is_float(Ai))) of
            true -> Bv;
            false -> nil
        end
    end,
    CImm = case ((not (Av =:= nil orelse Av =:= [])) andalso is_number(Bi) andalso (not is_float(Bi))) of
        true -> Bi;
        false -> case ((not (Bv =:= nil orelse Bv =:= [])) andalso is_number(Ai) andalso (not is_float(Ai))) of
            true -> Ai;
            false -> nil
        end
    end,
    Ub0 = case (BaseV =:= nil orelse BaseV =:= []) of
        true -> nil;
        false -> maps:get(BaseV, Ubnd, nil)
    end,
    Ubnd1 = case ((not (Ub0 =:= nil orelse Ub0 =:= [])) andalso (CImm >= 0) andalso ((Ub0 + CImm) =< 4294967295)) of
        true -> al_put(Ubnd, D0, (Ub0 + CImm));
        false -> Ubnd
    end,
    Add11 = case ((not (BaseV =:= nil orelse BaseV =:= [])) andalso
        (CImm == 1) andalso
        maps:is_key(BaseV, Zext32)) of
        true -> al_put(Add1, D0, BaseV);
        false -> Add1
    end,
    al_cons(Ubnd1, Add11).

%% True when `(op args)` produces a value proven in `[0, 4294967295]` (u32-bounded).
xa_air_opt_l_dp_u32_op_p(Op, Args, Valtbl) ->
    case case (Op =:= "l.zext") of
        true ->
            case (is_list(Args) andalso Args =/= []) of
                true ->
                    case al_pairp(al_cdr(Args)) of
                        true ->
                            begin
                                Sty = al_str(xa_air_v_op_type(al_nth(1, Args), Valtbl)),
                                ((Sty =:= "i32") orelse (Sty =:= "i16") orelse (Sty =:= "i8") orelse (Sty =:= "b1"))
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (Op =:= "l.and") of
                true ->
                    case (is_list(Args) andalso Args =/= []) of
                        true ->
                            case al_pairp(al_cdr(Args)) of
                                true ->
                                    begin
                                        B = al_nth(1, Args),
                                        ((xa_air_v_op_tag(B) =:= 'imm-i') andalso
                                            is_number(xa_air_v_op_arg1(B)) andalso
                                            (not is_float(xa_air_v_op_arg1(B))) andalso
                                            (xa_air_v_op_arg1(B) >= 0) andalso
                                            (xa_air_v_op_arg1(B) =< 4294967295))
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end
    end.

%% Empty 8-slot dom-prop state `#(lsubst ubnd zext32 add1 ptr-m add-m cmp-m srng)`.
% local
xa_air_opt_l_dp_empty_st() ->
    al_vec([#{}, #{}, #{}, #{}, #{}, #{}, #{}, #{}]).

%% True when no instruction in `insts[i..n)` can trigger GC or a safepoint (allows preserving `ptr-m` across `idom`).
% local
% -spec xa_air_opt_l_dp_blk_nogc_p(list(), integer(), integer()) -> any().
xa_air_opt_l_dp_blk_nogc_p(Insts, I, N) ->
    case (I >= N) of
        true -> true;
        false ->
            Ins = al_at(Insts, I),
            Op = al_str(xa_air_inst_op(Ins)),
            Attrs = xa_air_inst_attrs(Ins),
            case (al_truthy(xa_air_opt_l_dp_noncall_nogc_p(Op, Attrs)) orelse
                al_truthy(xa_air_opt_l_dp_nogc_call_p(Op, Attrs))) of
                true -> xa_air_opt_l_dp_blk_nogc_p(Insts, al_wrap((I + 1)), N);
                false -> nil
            end
    end.

%% True when every block in `blocks[b..nb)` is completely GC-free (no safepoints, allocs, or GC calls).
% local
% -spec xa_air_opt_l_dp_fn_nogc_p(list(), integer(), integer()) -> any().
xa_air_opt_l_dp_fn_nogc_p(Blocks, B, Nb) ->
    case (B >= Nb) of
        true -> true;
        false ->
            Insts = xa_air_blk_insts(al_at(Blocks, B)),
            case al_truthy(xa_air_opt_l_dp_blk_nogc_p(Insts, 0, al_len(Insts))) of
                true -> xa_air_opt_l_dp_fn_nogc_p(Blocks, al_wrap((B + 1)), Nb);
                false -> nil
            end
    end.

%% Strips mutable CSE maps from `st`; keeps pure `ptr-m`/`add-m` across `idom`/loops only in GC-free `no-tc` functions.
% local
xa_air_opt_l_dp_pure_st(St, NogcNotcP) ->
    al_vec([
        al_at(St, 0),
        al_at(St, 1),
        al_at(St, 2),
        al_at(St, 3),
        case al_truthy(NogcNotcP) of
            true -> al_at(St, 4);
            false -> #{}
        end,
        case al_truthy(NogcNotcP) of
            true -> al_at(St, 5);
            false -> #{}
        end,
        al_at(St, 6),
        al_at(St, 7)
    ]).

%% True when `opnd` is an `i64` SSA variable or signed 64-bit integer immediate.
xa_air_opt_l_dp_i64_op_p(Opnd, Valtbl) ->
    Tg = xa_air_v_op_tag(Opnd),
    case (Tg =:= 'imm-i') of
        true -> xa_air_opt_kb_word_p(xa_air_v_op_arg1(Opnd));
        false -> case (Tg =:= var) of
            true -> xa_air_v_type_is_p(xa_air_v_val_type(xa_air_v_op_arg1(Opnd), Valtbl), "i64");
            false -> nil
        end
    end.

%% Signed interval `(lo . hi)` (nil = unbounded) for an `i64` operand under `srng`, else nil.
xa_air_opt_l_dp_op_srng(Opnd, Srng) ->
    Tg = xa_air_v_op_tag(Opnd),
    case (Tg =:= 'imm-i') of
        true -> K = xa_air_v_op_arg1(Opnd),
        case al_truthy(xa_air_opt_kb_word_p(K)) of
            true -> al_cons(K, K);
            false -> nil
        end;
        false -> case (Tg =:= var) of
            true -> maps:get(xa_air_v_op_arg1(Opnd), Srng, nil);
            false -> nil
        end
    end.

%% Intersects `[nlo, nhi]` into `srng[vn]` (ignoring contradictory intervals where `lo > hi`).
xa_air_opt_l_dp_srng_tighten(Srng, Vn, Nlo, Nhi) ->
    case ((Nlo =:= nil orelse Nlo =:= []) andalso (Nhi =:= nil orelse Nhi =:= [])) of
        true -> Srng;
        false ->
            Old = maps:get(Vn, Srng, nil),
            Olo = case (Old =:= nil orelse Old =:= []) of
                true -> nil;
                false -> al_car(Old)
            end,
            Ohi = case (Old =:= nil orelse Old =:= []) of
                true -> nil;
                false -> al_cdr(Old)
            end,
            Lo = case (Olo =:= nil orelse Olo =:= []) of
                true -> Nlo;
                false -> case (Nlo =:= nil orelse Nlo =:= []) of
                    true -> Olo;
                    false -> case (Nlo > Olo) of
                        true -> Nlo;
                        false -> Olo
                    end
                end
            end,
            Hi = case (Ohi =:= nil orelse Ohi =:= []) of
                true -> Nhi;
                false -> case (Nhi =:= nil orelse Nhi =:= []) of
                    true -> Ohi;
                    false -> case (Nhi < Ohi) of
                        true -> Nhi;
                        false -> Ohi
                    end
                end
            end,
            case ((not (Lo =:= nil orelse Lo =:= [])) andalso
                (not (Hi =:= nil orelse Hi =:= [])) andalso
                (Lo > Hi)) of
                true -> Srng;
                false -> al_put(Srng, Vn, al_cons(Lo, Hi))
            end
    end.

%% Wrapping-safe signed interval shift by constant `delta` (`var + delta` on 64-bit signed i64).
%% Pre-checks operand bounds before adding so intermediate sums never exceed signed 64-bit range.
% local
xa_air_opt_l_dp_srng_shift(Old, Delta) ->
    case ((Old =:= nil orelse Old =:= []) orelse (not al_truthy(xa_air_opt_kb_word_p(Delta)))) of
        true -> nil;
        false ->
            Olo = al_car(Old),
            Ohi = al_cdr(Old),
            case (((not (Olo =:= nil orelse Olo =:= [])) andalso (not al_truthy(xa_air_opt_kb_word_p(Olo)))) orelse
                ((not (Ohi =:= nil orelse Ohi =:= [])) andalso (not al_truthy(xa_air_opt_kb_word_p(Ohi)))) orelse
                ((not (Olo =:= nil orelse Olo =:= [])) andalso
                    (not (Ohi =:= nil orelse Ohi =:= [])) andalso
                    (Olo > Ohi))) of
                true -> nil;
                false -> case (Delta == 0) of
                    true -> Old;
                    false -> case (Delta < 0) of
                        true -> case ((not (Olo =:= nil orelse Olo =:= [])) andalso (Olo >= (-9223372036854775808 - Delta))) of
                            true ->
                                Lo = (Olo + Delta),
                                Hi = case (Ohi =:= nil orelse Ohi =:= []) of
                                    true -> (9223372036854775807 + Delta);
                                    false -> (Ohi + Delta)
                                end,
                                case (Lo =< Hi) of
                                    true -> al_cons(Lo, Hi);
                                    false -> nil
                                end;
                            false -> nil
                        end;
                        false -> case ((not (Ohi =:= nil orelse Ohi =:= [])) andalso (Ohi =< (9223372036854775807 - Delta))) of
                            true ->
                                Lo_1 = case (Olo =:= nil orelse Olo =:= []) of
                                    true -> (-9223372036854775808 + Delta);
                                    false -> (Olo + Delta)
                                end,
                                Hi_1 = (Ohi + Delta),
                                case (Lo_1 =< Hi_1) of
                                    true -> al_cons(Lo_1, Hi_1);
                                    false -> nil
                                end;
                            false -> nil
                        end
                    end
                end
            end
    end.

%% Updates `srng` for one `i64`-producing instruction (`l.add`/`l.sub`/`l.and`/`l.zext`/`l.shl`/`l.shr`/`l.ctz`/`l.clz`/`l.popcnt`).
xa_air_opt_l_dp_srng_inst(D0, Op, Args, Valtbl, Srng) ->
    C2 = case ((al_len(Op) >= 5) andalso (al_at(Op, 0) =:= 108) andalso (al_at(Op, 1) =:= 46)) of
        true -> al_at(Op, 2);
        false -> 0
    end,
    case (not ((C2 =:= 97) orelse
        (C2 =:= 115) orelse
        (C2 =:= 122) orelse
        (C2 =:= 99) orelse
        (C2 =:= 112) orelse
        (C2 =:= 110) orelse
        (C2 =:= 118))) of
        true -> Srng;
        false -> case (Op =:= "l.val.bits") of
            true -> case ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= var)) of
                true ->
                    Vn = xa_air_v_op_arg1(al_car(Args)),
                    Fs = xa_air_v_val_facts(Vn, Valtbl),
                    Rg = case al_truthy(xa_air_v_has_fact_p(Fs, "fix")) of
                        true -> xa_air_opt_kb_param_rng(Fs);
                        false -> nil
                    end,
                    case ((not (Rg =:= nil orelse Rg =:= [])) andalso
                        ((al_car(Rg) * 8) >= -9223372036854775808) andalso
                        ((al_cdr(Rg) * 8) =< 9223372036854775807)) of
                        true -> al_put(Srng, D0, al_cons((al_car(Rg) * 8), (al_cdr(Rg) * 8)));
                        false -> Srng
                    end;
                false -> Srng
            end;
            false -> case ((Op =:= "l.ctz") orelse (Op =:= "l.clz") orelse (Op =:= "l.popcnt")) of
                true -> al_put(Srng, D0, al_cons(0, 64));
                false -> case ((Op =:= "l.neg") andalso (is_list(Args) andalso Args =/= [])) of
                    true -> Old = xa_air_opt_l_dp_op_srng(al_car(Args), Srng),
                    case ((not (Old =:= nil orelse Old =:= [])) andalso
                        (not al_null(al_car(Old))) andalso
                        (not al_null(al_cdr(Old))) andalso
                        (al_car(Old) > -9223372036854775808)) of
                        true -> al_put(Srng, D0, al_cons((0 - al_cdr(Old)), (0 - al_car(Old))));
                        false -> Srng
                    end;
                    false -> case (not ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args)))) of
                        true -> Srng;
                        false -> case ((Op =:= "l.add") orelse (Op =:= "l.sub")) of
                            true -> A = al_car(Args),
                            B = al_nth(1, Args),
                            SubP = (Op =:= "l.sub"),
                            Ta = xa_air_v_op_tag(A),
                            Tb = xa_air_v_op_tag(B),
                            case ((Ta =:= 'imm-i') andalso
                                (Tb =:= 'imm-i') andalso
                                al_truthy(xa_air_opt_kb_word_p(xa_air_v_op_arg1(A))) andalso
                                al_truthy(xa_air_opt_kb_word_p(xa_air_v_op_arg1(B)))) of
                                true -> V = xa_air_opt_kb_wrap(
                                    case al_truthy(SubP) of
                                        true -> (xa_air_v_op_arg1(A) - xa_air_v_op_arg1(B));
                                        false -> (xa_air_v_op_arg1(A) + xa_air_v_op_arg1(B))
                                    end
                                ),
                                al_put(Srng, D0, al_cons(V, V));
                                false -> case ((Ta =:= var) andalso
                                    (Tb =:= 'imm-i') andalso
                                    al_truthy(xa_air_opt_kb_word_p(xa_air_v_op_arg1(B)))) of
                                    true -> K = xa_air_v_op_arg1(B),
                                    R = case (al_truthy(SubP) andalso (K == -9223372036854775808)) of
                                        true -> nil;
                                        false ->
                                            xa_air_opt_l_dp_srng_shift(
                                                maps:get(xa_air_v_op_arg1(A), Srng, nil),
                                                case al_truthy(SubP) of
                                                    true -> (0 - K);
                                                    false -> K
                                                end
                                            )
                                    end,
                                    case (R =:= nil orelse R =:= []) of
                                        true -> Srng;
                                        false -> al_put(Srng, D0, R)
                                    end;
                                    false -> case ((not al_truthy(SubP)) andalso
                                        (Tb =:= var) andalso
                                        (Ta =:= 'imm-i') andalso
                                        al_truthy(xa_air_opt_kb_word_p(xa_air_v_op_arg1(A)))) of
                                        true -> R_1 = xa_air_opt_l_dp_srng_shift(maps:get(xa_air_v_op_arg1(B), Srng, nil), xa_air_v_op_arg1(A)),
                                        case (R_1 =:= nil orelse R_1 =:= []) of
                                            true -> Srng;
                                            false -> al_put(Srng, D0, R_1)
                                        end;
                                        false -> case ((Ta =:= var) andalso (Tb =:= var)) of
                                            true -> R_2 = xa_air_opt_l_dp_srng_binop(
                                                SubP,
                                                maps:get(xa_air_v_op_arg1(A), Srng, nil),
                                                maps:get(xa_air_v_op_arg1(B), Srng, nil)
                                            ),
                                            case (R_2 =:= nil orelse R_2 =:= []) of
                                                true -> Srng;
                                                false -> al_put(Srng, D0, R_2)
                                            end;
                                            false -> Srng
                                        end
                                    end
                                end
                            end;
                            false -> case (Op =:= "l.and") of
                                true -> A_1 = al_car(Args),
                                B_1 = al_nth(1, Args),
                                K_1 = case ((xa_air_v_op_tag(B_1) =:= 'imm-i') andalso
                                    al_truthy(xa_air_opt_kb_word_p(xa_air_v_op_arg1(B_1))) andalso
                                    (xa_air_v_op_arg1(B_1) >= 0)) of
                                    true -> xa_air_v_op_arg1(B_1);
                                    false -> case ((xa_air_v_op_tag(A_1) =:= 'imm-i') andalso
                                        al_truthy(xa_air_opt_kb_word_p(xa_air_v_op_arg1(A_1))) andalso
                                        (xa_air_v_op_arg1(A_1) >= 0)) of
                                        true -> xa_air_v_op_arg1(A_1);
                                        false -> nil
                                    end
                                end,
                                case (K_1 =:= nil orelse K_1 =:= []) of
                                    true -> Srng;
                                    false -> al_put(Srng, D0, al_cons(0, K_1))
                                end;
                                false -> case (Op =:= "l.zext") of
                                    true -> W = xa_air_opt_kb_width(xa_air_v_op_type(al_nth(1, Args), Valtbl)),
                                    case (W > 0) of
                                        true -> al_put(Srng, D0, al_cons(0, (xa_air_opt_kb_pow2(W) - 1)));
                                        false -> Srng
                                    end;
                                    false -> case (Op =:= "l.sext") of
                                        true -> W_1 = xa_air_opt_kb_width(xa_air_v_op_type(al_nth(1, Args), Valtbl)),
                                        case (W_1 > 0) of
                                            true ->
                                                H = xa_air_opt_kb_pow2(al_wrap((W_1 - 1))),
                                                al_put(Srng, D0, al_cons((0 - H), (H - 1)));
                                            false -> Srng
                                        end;
                                        false -> case ((Op =:= "l.shl") andalso
                                            (xa_air_v_op_tag(al_car(Args)) =:= var) andalso
                                            (xa_air_v_op_tag(al_nth(1, Args)) =:= 'imm-i') andalso
                                            al_truthy(xa_air_opt_kb_word_p(xa_air_v_op_arg1(al_nth(1, Args))))) of
                                            true -> K_2 = xa_air_opt_kb_shcount(xa_air_v_op_arg1(al_nth(1, Args))),
                                            Old_1 = maps:get(xa_air_v_op_arg1(al_car(Args)), Srng, nil),
                                            case ((not (Old_1 =:= nil orelse Old_1 =:= [])) andalso
                                                (not al_null(al_car(Old_1))) andalso
                                                (not al_null(al_cdr(Old_1))) andalso
                                                (K_2 =< 62)) of
                                                true ->
                                                    P2 = xa_air_opt_kb_pow2(K_2),
                                                    Lo = (al_car(Old_1) * P2),
                                                    Hi = (al_cdr(Old_1) * P2),
                                                    case ((Lo >= -9223372036854775808) andalso (Hi =< 9223372036854775807)) of
                                                        true -> al_put(Srng, D0, al_cons(Lo, Hi));
                                                        false -> Srng
                                                    end;
                                                false -> Srng
                                            end;
                                            false -> case ((Op =:= "l.sar") andalso
                                                (xa_air_v_op_tag(al_nth(1, Args)) =:= 'imm-i') andalso
                                                al_truthy(xa_air_opt_kb_word_p(xa_air_v_op_arg1(al_nth(1, Args))))) of
                                                true -> K_3 = xa_air_opt_kb_shcount(xa_air_v_op_arg1(al_nth(1, Args))),
                                                Old_2 = xa_air_opt_l_dp_op_srng(al_car(Args), Srng),
                                                Lo0 = case ((not (Old_2 =:= nil orelse Old_2 =:= [])) andalso (not al_null(al_car(Old_2)))) of
                                                    true -> al_car(Old_2);
                                                    false -> -9223372036854775808
                                                end,
                                                Hi0 = case ((not (Old_2 =:= nil orelse Old_2 =:= [])) andalso (not al_null(al_cdr(Old_2)))) of
                                                    true -> al_cdr(Old_2);
                                                    false -> 9223372036854775807
                                                end,
                                                al_put(Srng, D0, al_cons(xa_air_dp_sar_exact(Lo0, K_3), xa_air_dp_sar_exact(Hi0, K_3)));
                                                false -> case ((Op =:= "l.shr") andalso
                                                    (xa_air_v_op_tag(al_nth(1, Args)) =:= 'imm-i') andalso
                                                    al_truthy(xa_air_opt_kb_word_p(xa_air_v_op_arg1(al_nth(1, Args))))) of
                                                    true -> K_4 = xa_air_opt_kb_shcount(xa_air_v_op_arg1(al_nth(1, Args))),
                                                    case (K_4 >= 1) of
                                                        true ->
                                                            Old_3 = xa_air_opt_l_dp_op_srng(al_car(Args), Srng),
                                                            Nn = ((not (Old_3 =:= nil orelse Old_3 =:= [])) andalso
                                                                (not al_null(al_car(Old_3))) andalso
                                                                (al_car(Old_3) >= 0)),
                                                            Nlo = case al_truthy(Nn) of
                                                                true -> xa_air_opt_kb_shr(al_car(Old_3), K_4);
                                                                false -> 0
                                                            end,
                                                            Nhi = case (al_truthy(Nn) andalso (not al_null(al_cdr(Old_3)))) of
                                                                true -> xa_air_opt_kb_shr(al_cdr(Old_3), K_4);
                                                                false -> (xa_air_opt_kb_pow2(al_wrap((64 - K_4))) - 1)
                                                            end,
                                                            al_put(Srng, D0, al_cons(Nlo, Nhi));
                                                        false -> Srng
                                                    end;
                                                    false -> Srng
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

%% Evaluates an `i64` comparison `op` on intervals `ra`/`rb`; returns `'true`, `'false`, or nil.
xa_air_opt_l_dp_eval_srng_cmp(Op, A, B, Srng) ->
    Ra = xa_air_opt_l_dp_op_srng(A, Srng),
    Rb = xa_air_opt_l_dp_op_srng(B, Srng),
    case ((Ra =:= nil orelse Ra =:= []) andalso (Rb =:= nil orelse Rb =:= [])) of
        true -> nil;
        false ->
            Alo = case (Ra =:= nil orelse Ra =:= []) of
                true -> nil;
                false -> al_car(Ra)
            end,
            Ahi = case (Ra =:= nil orelse Ra =:= []) of
                true -> nil;
                false -> al_cdr(Ra)
            end,
            Blo = case (Rb =:= nil orelse Rb =:= []) of
                true -> nil;
                false -> al_car(Rb)
            end,
            Bhi = case (Rb =:= nil orelse Rb =:= []) of
                true -> nil;
                false -> al_cdr(Rb)
            end,
            Nn = ((not (Alo =:= nil orelse Alo =:= [])) andalso
                (Alo >= 0) andalso
                (not (Blo =:= nil orelse Blo =:= [])) andalso
                (Blo >= 0)),
            Sop = case (al_truthy(Nn) andalso (Op =:= "l.ult")) of
                true -> "l.lt";
                false -> case (al_truthy(Nn) andalso (Op =:= "l.ule")) of
                    true -> "l.le";
                    false -> case (al_truthy(Nn) andalso (Op =:= "l.ugt")) of
                        true -> "l.gt";
                        false -> case (al_truthy(Nn) andalso (Op =:= "l.uge")) of
                            true -> "l.ge";
                            false -> Op
                        end
                    end
                end
            end,
            case (Sop =:= "l.lt") of
                true -> case ((not (Ahi =:= nil orelse Ahi =:= [])) andalso
                    (not (Blo =:= nil orelse Blo =:= [])) andalso
                    (Ahi < Blo)) of
                    true -> '$alien:sym:true';
                    false -> case ((not (Alo =:= nil orelse Alo =:= [])) andalso
                        (not (Bhi =:= nil orelse Bhi =:= [])) andalso
                        (Alo >= Bhi)) of
                        true -> '$alien:sym:false';
                        false -> nil
                    end
                end;
                false -> case (Sop =:= "l.le") of
                    true -> case ((not (Ahi =:= nil orelse Ahi =:= [])) andalso
                        (not (Blo =:= nil orelse Blo =:= [])) andalso
                        (Ahi =< Blo)) of
                        true -> '$alien:sym:true';
                        false -> case ((not (Alo =:= nil orelse Alo =:= [])) andalso
                            (not (Bhi =:= nil orelse Bhi =:= [])) andalso
                            (Alo > Bhi)) of
                            true -> '$alien:sym:false';
                            false -> nil
                        end
                    end;
                    false -> case (Sop =:= "l.gt") of
                        true -> case ((not (Alo =:= nil orelse Alo =:= [])) andalso
                            (not (Bhi =:= nil orelse Bhi =:= [])) andalso
                            (Alo > Bhi)) of
                            true -> '$alien:sym:true';
                            false -> case ((not (Ahi =:= nil orelse Ahi =:= [])) andalso
                                (not (Blo =:= nil orelse Blo =:= [])) andalso
                                (Ahi =< Blo)) of
                                true -> '$alien:sym:false';
                                false -> nil
                            end
                        end;
                        false -> case (Sop =:= "l.ge") of
                            true -> case ((not (Alo =:= nil orelse Alo =:= [])) andalso
                                (not (Bhi =:= nil orelse Bhi =:= [])) andalso
                                (Alo >= Bhi)) of
                                true -> '$alien:sym:true';
                                false -> case ((not (Ahi =:= nil orelse Ahi =:= [])) andalso
                                    (not (Blo =:= nil orelse Blo =:= [])) andalso
                                    (Ahi < Blo)) of
                                    true -> '$alien:sym:false';
                                    false -> nil
                                end
                            end;
                            false -> case ((Sop =:= "l.eq") orelse (Sop =:= "l.ne")) of
                                true -> Eqp = (Sop =:= "l.eq"),
                                case ((not (Alo =:= nil orelse Alo =:= [])) andalso
                                    (not (Ahi =:= nil orelse Ahi =:= [])) andalso
                                    (not (Blo =:= nil orelse Blo =:= [])) andalso
                                    (not (Bhi =:= nil orelse Bhi =:= [])) andalso
                                    (Alo == Ahi) andalso
                                    (Blo == Bhi) andalso
                                    (Alo == Blo)) of
                                    true -> case al_truthy(Eqp) of
                                        true -> '$alien:sym:true';
                                        false -> '$alien:sym:false'
                                    end;
                                    false -> case (((not (Ahi =:= nil orelse Ahi =:= [])) andalso
                                            (not (Blo =:= nil orelse Blo =:= [])) andalso
                                            (Ahi < Blo)) orelse
                                        ((not (Bhi =:= nil orelse Bhi =:= [])) andalso
                                            (not (Alo =:= nil orelse Alo =:= [])) andalso
                                            (Bhi < Alo))) of
                                        true -> case al_truthy(Eqp) of
                                            true -> '$alien:sym:false';
                                            false -> '$alien:sym:true'
                                        end;
                                        false -> nil
                                    end
                                end;
                                false -> nil
                            end
                        end
                    end
                end
            end
    end.

%% Logical negation of a comparison opcode string for false-edge refinement.
% local
xa_air_opt_l_dp_neg_cmp(Op) ->
    case (Op =:= "l.lt") of
        true -> "l.ge";
        false -> case (Op =:= "l.ge") of
            true -> "l.lt";
            false -> case (Op =:= "l.le") of
                true -> "l.gt";
                false -> case (Op =:= "l.gt") of
                    true -> "l.le";
                    false -> case (Op =:= "l.ult") of
                        true -> "l.uge";
                        false -> case (Op =:= "l.uge") of
                            true -> "l.ult";
                            false -> case (Op =:= "l.ule") of
                                true -> "l.ugt";
                                false -> case (Op =:= "l.ugt") of
                                    true -> "l.ule";
                                    false -> case (Op =:= "l.eq") of
                                        true -> "l.ne";
                                        false -> case (Op =:= "l.ne") of
                                            true -> "l.eq";
                                            false -> ""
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

%% Refines `srng` from an `i64` comparison `(op a b)` holding with polarity `pol`.
xa_air_opt_l_dp_srng_edge(Cinfo, Pol, Valtbl, Srng) ->
    Op0 = al_car(Cinfo),
    Op = case al_truthy(Pol) of
        true -> Op0;
        false -> xa_air_opt_l_dp_neg_cmp(Op0)
    end,
    A = al_nth(1, Cinfo),
    B = al_nth(2, Cinfo),
    case (not (al_truthy(xa_air_opt_l_dp_i64_op_p(A, Valtbl)) andalso
        al_truthy(xa_air_opt_l_dp_i64_op_p(B, Valtbl)))) of
        true -> Srng;
        false ->
            Ra = xa_air_opt_l_dp_op_srng(A, Srng),
            Rb = xa_air_opt_l_dp_op_srng(B, Srng),
            Av = case ((xa_air_v_op_tag(A) =:= var) andalso
                al_truthy(xa_air_opt_l_dp_plain_i64_p(xa_air_v_op_arg1(A), Valtbl))) of
                true -> xa_air_v_op_arg1(A);
                false -> nil
            end,
            Bv = case ((xa_air_v_op_tag(B) =:= var) andalso
                al_truthy(xa_air_opt_l_dp_plain_i64_p(xa_air_v_op_arg1(B), Valtbl))) of
                true -> xa_air_v_op_arg1(B);
                false -> nil
            end,
            Alo = case (Ra =:= nil orelse Ra =:= []) of
                true -> nil;
                false -> al_car(Ra)
            end,
            Ahi = case (Ra =:= nil orelse Ra =:= []) of
                true -> nil;
                false -> al_cdr(Ra)
            end,
            Blo = case (Rb =:= nil orelse Rb =:= []) of
                true -> nil;
                false -> al_car(Rb)
            end,
            Bhi = case (Rb =:= nil orelse Rb =:= []) of
                true -> nil;
                false -> al_cdr(Rb)
            end,
            case (Op =:= "l.lt") of
                true -> S1 = case (al_truthy(Av) andalso
                    (not (Bhi =:= nil orelse Bhi =:= [])) andalso
                    (Bhi > -9223372036854775808)) of
                    true -> xa_air_opt_l_dp_srng_tighten(Srng, Av, nil, (Bhi - 1));
                    false -> Srng
                end,
                case (al_truthy(Bv) andalso
                    (not (Alo =:= nil orelse Alo =:= [])) andalso
                    (Alo < 9223372036854775807)) of
                    true -> xa_air_opt_l_dp_srng_tighten(S1, Bv, (Alo + 1), nil);
                    false -> S1
                end;
                false -> case (Op =:= "l.le") of
                    true -> S1_1 = case (al_truthy(Av) andalso (not (Bhi =:= nil orelse Bhi =:= []))) of
                        true -> xa_air_opt_l_dp_srng_tighten(Srng, Av, nil, Bhi);
                        false -> Srng
                    end,
                    case (al_truthy(Bv) andalso (not (Alo =:= nil orelse Alo =:= []))) of
                        true -> xa_air_opt_l_dp_srng_tighten(S1_1, Bv, Alo, nil);
                        false -> S1_1
                    end;
                    false -> case (Op =:= "l.gt") of
                        true -> xa_air_opt_l_dp_srng_edge(["l.lt", B, A], true, Valtbl, Srng);
                        false -> case (Op =:= "l.ge") of
                            true -> xa_air_opt_l_dp_srng_edge(["l.le", B, A], true, Valtbl, Srng);
                            false -> case (Op =:= "l.ult") of
                                true -> S1_2 = case (al_truthy(Av) andalso
                                    (not (Blo =:= nil orelse Blo =:= [])) andalso
                                    (Blo >= 0) andalso
                                    (not (Bhi =:= nil orelse Bhi =:= [])) andalso
                                    (Bhi >= 1) andalso
                                    (Bhi =< 9223372036854775807)) of
                                    true -> xa_air_opt_l_dp_srng_tighten(Srng, Av, 0, (Bhi - 1));
                                    false -> Srng
                                end,
                                case (al_truthy(Bv) andalso
                                    (not (Alo =:= nil orelse Alo =:= [])) andalso
                                    (Alo >= 0) andalso
                                    (not (Blo =:= nil orelse Blo =:= [])) andalso
                                    (Blo >= 0) andalso
                                    (Alo < 9223372036854775807)) of
                                    true -> xa_air_opt_l_dp_srng_tighten(S1_2, Bv, (Alo + 1), nil);
                                    false -> S1_2
                                end;
                                false -> case (Op =:= "l.ule") of
                                    true -> S1_3 = case (al_truthy(Av) andalso
                                        (not (Blo =:= nil orelse Blo =:= [])) andalso
                                        (Blo >= 0) andalso
                                        (not (Bhi =:= nil orelse Bhi =:= [])) andalso
                                        (Bhi >= 0) andalso
                                        (Bhi =< 9223372036854775807)) of
                                        true -> xa_air_opt_l_dp_srng_tighten(Srng, Av, 0, Bhi);
                                        false -> Srng
                                    end,
                                    case (al_truthy(Bv) andalso
                                        (not (Alo =:= nil orelse Alo =:= [])) andalso
                                        (Alo >= 0) andalso
                                        (not (Blo =:= nil orelse Blo =:= [])) andalso
                                        (Blo >= 0)) of
                                        true -> xa_air_opt_l_dp_srng_tighten(S1_3, Bv, Alo, nil);
                                        false -> S1_3
                                    end;
                                    false -> case (Op =:= "l.ugt") of
                                        true -> S1_4 = case (al_truthy(Bv) andalso
                                            (not (Alo =:= nil orelse Alo =:= [])) andalso
                                            (Alo >= 0) andalso
                                            (not (Ahi =:= nil orelse Ahi =:= [])) andalso
                                            (Ahi >= 1) andalso
                                            (Ahi =< 9223372036854775807)) of
                                            true -> xa_air_opt_l_dp_srng_tighten(Srng, Bv, 0, (Ahi - 1));
                                            false -> Srng
                                        end,
                                        case (al_truthy(Av) andalso
                                            (not (Alo =:= nil orelse Alo =:= [])) andalso
                                            (Alo >= 0) andalso
                                            (not (Blo =:= nil orelse Blo =:= [])) andalso
                                            (Blo >= 0) andalso
                                            (Blo < 9223372036854775807)) of
                                            true -> xa_air_opt_l_dp_srng_tighten(S1_4, Av, (Blo + 1), nil);
                                            false -> S1_4
                                        end;
                                        false -> case (Op =:= "l.uge") of
                                            true -> S1_5 = case (al_truthy(Bv) andalso
                                                (not (Alo =:= nil orelse Alo =:= [])) andalso
                                                (Alo >= 0) andalso
                                                (not (Ahi =:= nil orelse Ahi =:= [])) andalso
                                                (Ahi >= 0) andalso
                                                (Ahi =< 9223372036854775807)) of
                                                true -> xa_air_opt_l_dp_srng_tighten(Srng, Bv, 0, Ahi);
                                                false -> Srng
                                            end,
                                            case (al_truthy(Av) andalso
                                                (not (Alo =:= nil orelse Alo =:= [])) andalso
                                                (Alo >= 0) andalso
                                                (not (Blo =:= nil orelse Blo =:= [])) andalso
                                                (Blo >= 0)) of
                                                true -> xa_air_opt_l_dp_srng_tighten(S1_5, Av, Blo, nil);
                                                false -> S1_5
                                            end;
                                            false -> case (Op =:= "l.eq") of
                                                true -> S1_6 = case (al_truthy(Av) andalso (not (Rb =:= nil orelse Rb =:= []))) of
                                                    true -> xa_air_opt_l_dp_srng_tighten(Srng, Av, Blo, Bhi);
                                                    false -> Srng
                                                end,
                                                case (al_truthy(Bv) andalso (not (Ra =:= nil orelse Ra =:= []))) of
                                                    true -> xa_air_opt_l_dp_srng_tighten(S1_6, Bv, Alo, Ahi);
                                                    false -> S1_6
                                                end;
                                                false -> Srng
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

%% Key for pure `l.add`/`l.sub` of an `i64` var and an integer immediate, normalized to `delta:var`.
% local
xa_air_opt_l_dp_sub_key(Args) ->
    case ((is_list(Args) andalso Args =/= []) andalso
        al_pairp(al_cdr(Args)) andalso
        (xa_air_v_op_tag(al_car(Args)) =:= var) andalso
        (xa_air_v_op_tag(al_nth(1, Args)) =:= 'imm-i')) of
        true ->
            K = xa_air_v_op_arg1(al_nth(1, Args)),
            case (al_truthy(xa_air_opt_kb_word_p(K)) andalso (K > -9223372036854775808)) of
                true -> (al_str((0 - K)) ++ ":" ++ xa_air_v_op_arg1(al_car(Args)));
                false -> nil
            end;
        false -> nil
    end.

%% True when every predecessor of `tid` in `ps` is either `from-b` or dominated by `tid` (backedge).
% local
xa_air_opt_l_dp_all_entry_or_be_p(Ps, FromB, Tid, Idom) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> true;
        false -> case ((al_car(Ps) =:= FromB) orelse al_truthy(xa_air_v_dom_p(Tid, al_car(Ps), Idom))) of
            true -> xa_air_opt_l_dp_all_entry_or_be_p(al_cdr(Ps), FromB, Tid, Idom);
            false -> nil
        end
    end.

%% True when `from-b -> tid` is the unique non-backedge entry into natural loop header `tid`.
xa_air_opt_l_dp_loop_entry_p(FromB, Tid, PredsM, Idom) ->
    Ps = maps:get(Tid, PredsM, nil),
    case (is_list(Ps) andalso Ps =/= []) of
        true ->
            case (not al_truthy(xa_air_v_dom_p(Tid, FromB, Idom))) of
                true ->
                    xa_air_opt_l_dp_all_entry_or_be_p(Ps, FromB, Tid, Idom);
                false -> nil
            end;
        false -> nil
    end.

%% Walks instructions i..n-1 of one block updating local state `st = #(lsubst ubnd zext32 add1 ptr-m add-m cmp-m srng)`
%% and global CSE map `gsubst`. Returns `(new-insts st1 gsubst1 chg)`.
% -spec xa_air_opt_l_dp_insts(list(), integer(), integer(), any(), any(), any(), any(), any(), any(), any()) -> any().
xa_air_opt_l_dp_insts(Insts, I, N, St, Gsubst, Valtbl, NoTcP, Blocks, Acc, Chg) ->
    case (I >= N) of
        true ->
            [
                case al_truthy(Chg) of
                    true -> xa_air_list_to_vec(lists:reverse(Acc));
                    false -> Insts
                end,
                St,
                Gsubst,
                Chg
            ];
        false ->
            Lsubst = al_at(St, 0),
            Ubnd = al_at(St, 1),
            Zext32 = al_at(St, 2),
            Add1 = al_at(St, 3),
            PtrM = al_at(St, 4),
            AddM = al_at(St, 5),
            CmpM = al_at(St, 6),
            Srng = al_at(St, 7),
            Orig = al_at(Insts, I),
            Ins = xa_air_opt_l_dp_subst_inst(Orig, Gsubst, Lsubst),
            SubChg = case Chg of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    (not (Orig =:= Ins))
            end,
            Dsts = xa_air_inst_dsts(Ins),
            One = ((is_list(Dsts) andalso Dsts =/= []) andalso al_null(al_cdr(Dsts))),
            D0 = case al_truthy(One) of
                true -> xa_air_v_dst_name(al_car(Dsts));
                false -> nil
            end,
            Dty0 = case al_truthy(One) of
                true -> xa_air_v_dst_type(al_car(Dsts));
                false -> ""
            end,
            Dty = case is_list(Dty0) of
                true -> Dty0;
                false -> al_str(Dty0)
            end,
            Op0 = xa_air_inst_op(Ins),
            Op = case is_list(Op0) of
                true -> Op0;
                false -> al_str(Op0)
            end,
            Args = xa_air_inst_args(Ins),
            Attrs = xa_air_inst_attrs(Ins),
            Facts = xa_air_inst_facts(Ins),
            HasPtr = (al_len(PtrM) > 0),
            HasAdd = (al_len(AddM) > 0),
            KeepPtr = case (al_truthy(HasPtr) orelse al_truthy(HasAdd)) of
                true -> xa_air_opt_l_dp_noncall_nogc_p(Op, Attrs);
                false -> true
            end,
            KeepAdd = case KeepPtr of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    case al_truthy(NoTcP) of true -> xa_air_opt_l_dp_nogc_call_p(Op, Attrs); false -> nil end
            end,
            PtrM0 = case ((not al_truthy(HasPtr)) orelse al_truthy(KeepPtr)) of
                true -> PtrM;
                false -> #{}
            end,
            AddM0 = case ((not al_truthy(HasAdd)) orelse al_truthy(KeepAdd)) of
                true -> AddM;
                false -> #{}
            end,
            Srng1 = case (al_truthy(One) andalso (Dty =:= "i64")) of
                true -> xa_air_opt_l_dp_srng_inst(D0, Op, Args, Valtbl, Srng);
                false -> Srng
            end,
            DpEx = case (al_truthy(One) andalso (Dty =:= "i64")) of
                true -> xa_air_opt_dp_track_i64(D0, Op, Args, Valtbl, PtrM0, Srng1);
                false -> nil
            end,
            PtrM1 = case (DpEx =:= nil orelse DpEx =:= []) of
                true -> PtrM0;
                false -> al_car(DpEx)
            end,
            Srng2 = case (DpEx =:= nil orelse DpEx =:= []) of
                true -> Srng1;
                false -> al_cdr(DpEx)
            end,
            KeepAcc = case al_truthy(Chg) of
                true -> al_cons(Ins, Acc);
                false -> case al_truthy(SubChg) of
                    true -> al_cons(Ins, xa_air_opt_gvn_prefix(Insts, 0, I, nil));
                    false -> nil
                end
            end,
            case (al_truthy(One) andalso
                (Op =:= "l.i64.to.ptr") andalso
                (Dty =:= "ptr") andalso
                (Facts =:= nil orelse Facts =:= []) andalso
                (Attrs =:= nil orelse Attrs =:= []) andalso
                (is_list(Args) andalso Args =/= []) andalso
                (xa_air_v_op_tag(al_car(Args)) =:= var)) of
                true -> Pk = ("pfi:" ++ xa_air_v_op_arg1(al_car(Args))),
                Hit = maps:get(Pk, PtrM1, nil),
                case (not (Hit =:= nil orelse Hit =:= [])) of
                    true ->
                        xa_air_opt_l_dp_insts(
                            Insts,
                            al_wrap((I + 1)),
                            N,
                            al_vec([Lsubst, Ubnd, Zext32, Add1, PtrM1, AddM0, CmpM, Srng]),
                            al_put(Gsubst, D0, [var, Hit]),
                            Valtbl,
                            NoTcP,
                            Blocks,
                            case al_truthy(Chg) of
                                true -> Acc;
                                false -> xa_air_opt_gvn_prefix(Insts, 0, I, nil)
                            end,
                            true
                        );
                    false ->
                        xa_air_opt_l_dp_insts(
                            Insts,
                            al_wrap((I + 1)),
                            N,
                            al_vec([Lsubst, Ubnd, Zext32, Add1, al_put(PtrM1, Pk, D0), AddM0, CmpM, Srng]),
                            Gsubst,
                            Valtbl,
                            NoTcP,
                            Blocks,
                            KeepAcc,
                            SubChg
                        )
                end;
                false -> case (al_truthy(One) andalso
                    (Op =:= "l.ptr.add") andalso
                    (Dty =:= "ptr") andalso
                    (Facts =:= nil orelse Facts =:= []) andalso
                    (Attrs =:= nil orelse Attrs =:= [])) of
                    true -> Pk_1 = xa_air_opt_l_dp_ptr_key(Args),
                    Hit_1 = case (Pk_1 =:= nil orelse Pk_1 =:= []) of
                        true -> nil;
                        false -> maps:get(Pk_1, PtrM1, nil)
                    end,
                    case (not (Hit_1 =:= nil orelse Hit_1 =:= [])) of
                        true ->
                            xa_air_opt_l_dp_insts(
                                Insts,
                                al_wrap((I + 1)),
                                N,
                                al_vec([Lsubst, Ubnd, Zext32, Add1, PtrM1, AddM0, CmpM, Srng]),
                                al_put(Gsubst, D0, [var, Hit_1]),
                                Valtbl,
                                NoTcP,
                                Blocks,
                                case al_truthy(Chg) of
                                    true -> Acc;
                                    false -> xa_air_opt_gvn_prefix(Insts, 0, I, nil)
                                end,
                                true
                            );
                        false ->
                            xa_air_opt_l_dp_insts(
                                Insts,
                                al_wrap((I + 1)),
                                N,
                                al_vec([
                                    Lsubst,
                                    Ubnd,
                                    Zext32,
                                    Add1,
                                    case (Pk_1 =:= nil orelse Pk_1 =:= []) of
                                        true -> PtrM1;
                                        false -> al_put(PtrM1, Pk_1, D0)
                                    end,
                                    AddM0,
                                    CmpM,
                                    Srng
                                ]),
                                Gsubst,
                                Valtbl,
                                NoTcP,
                                Blocks,
                                KeepAcc,
                                SubChg
                            )
                    end;
                    false -> case (al_truthy(One) andalso
                        ((Op =:= "l.add") orelse (Op =:= "l.sub")) andalso
                        (Dty =:= "i64") andalso
                        (Facts =:= nil orelse Facts =:= []) andalso
                        (Attrs =:= nil orelse Attrs =:= [])) of
                        true -> Ak = case (Op =:= "l.add") of
                            true -> xa_air_opt_l_dp_add_key(Args);
                            false -> xa_air_opt_l_dp_sub_key(Args)
                        end,
                        Hit_2 = case (Ak =:= nil orelse Ak =:= []) of
                            true -> nil;
                            false -> maps:get(Ak, AddM0, nil)
                        end,
                        case (not (Hit_2 =:= nil orelse Hit_2 =:= [])) of
                            true ->
                                xa_air_opt_l_dp_insts(
                                    Insts,
                                    al_wrap((I + 1)),
                                    N,
                                    al_vec([Lsubst, Ubnd, Zext32, Add1, PtrM1, AddM0, CmpM, Srng2]),
                                    al_put(Gsubst, D0, [var, Hit_2]),
                                    Valtbl,
                                    NoTcP,
                                    Blocks,
                                    case al_truthy(Chg) of
                                        true -> Acc;
                                        false -> xa_air_opt_gvn_prefix(Insts, 0, I, nil)
                                    end,
                                    true
                                );
                            false ->
                                Am = case (Op =:= "l.add") of
                                    true -> xa_air_opt_l_dp_add_meta(D0, Args, Ubnd, Zext32, Add1);
                                    false -> al_cons(Ubnd, Add1)
                                end,
                                xa_air_opt_l_dp_insts(
                                    Insts,
                                    al_wrap((I + 1)),
                                    N,
                                    al_vec([
                                        Lsubst,
                                        al_car(Am),
                                        Zext32,
                                        al_cdr(Am),
                                        PtrM1,
                                        case (Ak =:= nil orelse Ak =:= []) of
                                            true -> AddM0;
                                            false -> al_put(AddM0, Ak, D0)
                                        end,
                                        CmpM,
                                        Srng2
                                    ]),
                                    Gsubst,
                                    Valtbl,
                                    NoTcP,
                                    Blocks,
                                    KeepAcc,
                                    SubChg
                                )
                        end;
                        false -> case (al_truthy(One) andalso
                            (Dty =:= "i64") andalso
                            al_truthy(xa_air_opt_l_dp_u32_op_p(Op, Args, Valtbl))) of
                            true -> xa_air_opt_l_dp_insts(
                                Insts,
                                al_wrap((I + 1)),
                                N,
                                al_vec([Lsubst, Ubnd, al_put(Zext32, D0, true), Add1, PtrM1, AddM0, CmpM, Srng2]),
                                Gsubst,
                                Valtbl,
                                NoTcP,
                                Blocks,
                                KeepAcc,
                                SubChg
                            );
                            false -> case (al_truthy(One) andalso
                                (Dty =:= "b1") andalso
                                (is_list(Args) andalso Args =/= []) andalso
                                al_pairp(al_cdr(Args))) of
                                true -> A0 = al_car(Args),
                                A1 = al_nth(1, Args),
                                UbHit = case (al_len(Ubnd) > 0) of
                                    true ->
                                        case ((Op =:= "l.ugt") orelse (Op =:= "l.ule")) of
                                            true ->
                                                case (xa_air_v_op_tag(A0) =:= var) of
                                                    true ->
                                                        case (xa_air_v_op_tag(A1) =:= 'imm-i') of
                                                            true ->
                                                                begin
                                                                    U = maps:get(xa_air_v_op_arg1(A0), Ubnd, nil),
                                                                    M = xa_air_v_op_arg1(A1),
                                                                    ((not (U =:= nil orelse U =:= [])) andalso
                                                                        is_number(M) andalso
                                                                        (not is_float(M)) andalso
                                                                        (M >= U))
                                                                end;
                                                            false -> nil
                                                        end;
                                                    false -> nil
                                                end;
                                            false -> nil
                                        end;
                                    false -> nil
                                end,
                                I64Cmp = case (not al_truthy(UbHit)) of
                                    true ->
                                        case (Attrs =:= nil orelse Attrs =:= []) of
                                            true ->
                                                case al_truthy(xa_air_opt_l_cmp_op_p(Op)) of
                                                    true ->
                                                        case al_truthy(xa_air_opt_l_dp_i64_op_p(A0, Valtbl)) of
                                                            true ->
                                                                xa_air_opt_l_dp_i64_op_p(A1, Valtbl);
                                                            false -> nil
                                                        end;
                                                    false -> nil
                                                end;
                                            false -> nil
                                        end;
                                    false -> nil
                                end,
                                Sev0 = case (al_truthy(I64Cmp) andalso
                                    ((al_len(Srng) > 0) orelse
                                        ((xa_air_v_op_tag(A0) =:= 'imm-i') andalso (xa_air_v_op_tag(A1) =:= 'imm-i')))) of
                                    true -> xa_air_opt_l_dp_eval_srng_cmp(Op, A0, A1, Srng);
                                    false -> nil
                                end,
                                Sev = case ((Sev0 =:= nil orelse Sev0 =:= []) andalso
                                    al_truthy(I64Cmp) andalso
                                    (Op =:= "l.ult") andalso
                                    (al_len(Srng) > 0) andalso
                                    al_truthy(xa_air_dp_ult_nonneg_add_p(A0, A1, Srng, Blocks, Valtbl))) of
                                    true -> '$alien:sym:false';
                                    false -> Sev0
                                end,
                                Shl3Rw = case (al_truthy(UbHit) orelse (not (Sev =:= nil orelse Sev =:= []))) of
                                    true -> nil;
                                    false -> xa_air_opt_dp_cmp_shl3(Op, A0, A1, Attrs, PtrM1, Blocks)
                                end,
                                case al_truthy(UbHit) of
                                    true -> Truth = (Op =:= "l.ule"),
                                    Nins = xa_air_opt_l_b1_fold_inst(Dsts, xa_air_inst_src(Ins), Attrs, Truth),
                                    xa_air_opt_l_dp_insts(
                                        Insts,
                                        al_wrap((I + 1)),
                                        N,
                                        al_vec([Lsubst, Ubnd, Zext32, Add1, PtrM1, AddM0, al_put(CmpM, D0, al_cons(const, Truth)), Srng]),
                                        Gsubst,
                                        Valtbl,
                                        NoTcP,
                                        Blocks,
                                        al_cons(Nins, case al_truthy(Chg) of
                                            true -> Acc;
                                            false -> xa_air_opt_gvn_prefix(Insts, 0, I, nil)
                                        end),
                                        true
                                    );
                                    false -> case (not (Sev =:= nil orelse Sev =:= [])) of
                                        true -> Truth_1 = (Sev =:= '$alien:sym:true'),
                                        Nins_1 = xa_air_opt_l_b1_fold_inst(Dsts, xa_air_inst_src(Ins), Attrs, Truth_1),
                                        xa_air_opt_l_dp_insts(
                                            Insts,
                                            al_wrap((I + 1)),
                                            N,
                                            al_vec([Lsubst, Ubnd, Zext32, Add1, PtrM1, AddM0, al_put(CmpM, D0, al_cons(const, Truth_1)), Srng]),
                                            Gsubst,
                                            Valtbl,
                                            NoTcP,
                                            Blocks,
                                            al_cons(Nins_1, case al_truthy(Chg) of
                                                true -> Acc;
                                                false -> xa_air_opt_gvn_prefix(Insts, 0, I, nil)
                                            end),
                                            true
                                        );
                                        false -> case (not (Shl3Rw =:= nil orelse Shl3Rw =:= [])) of
                                            true -> Nins_2 = xa_air_mk_inst(
                                                Dsts,
                                                al_nth(0, Shl3Rw),
                                                [al_nth(1, Shl3Rw), al_nth(2, Shl3Rw)],
                                                Facts,
                                                xa_air_inst_src(Ins),
                                                nil
                                            ),
                                            xa_air_opt_l_dp_insts(
                                                Insts,
                                                al_wrap((I + 1)),
                                                N,
                                                al_vec([Lsubst, Ubnd, Zext32, Add1, PtrM1, AddM0, al_put(CmpM, D0, Shl3Rw), Srng]),
                                                Gsubst,
                                                Valtbl,
                                                NoTcP,
                                                Blocks,
                                                al_cons(Nins_2, case al_truthy(Chg) of
                                                    true -> Acc;
                                                    false -> xa_air_opt_gvn_prefix(Insts, 0, I, nil)
                                                end),
                                                true
                                            );
                                            false -> case ((al_len(Add1) > 0) andalso
                                                ((Op =:= "l.ge") orelse (Op =:= "l.lt")) andalso
                                                (Attrs =:= nil orelse Attrs =:= []) andalso
                                                (xa_air_v_op_tag(A1) =:= var) andalso
                                                maps:is_key(xa_air_v_op_arg1(A1), Add1)) of
                                                true -> Yv = maps:get(xa_air_v_op_arg1(A1), Add1, nil),
                                                Nop = case (Op =:= "l.ge") of
                                                    true -> "l.gt";
                                                    false -> "l.le"
                                                end,
                                                Nins_3 = xa_air_mk_inst(Dsts, Nop, [A0, [var, Yv]], Facts, xa_air_inst_src(Ins), Attrs),
                                                xa_air_opt_l_dp_insts(
                                                    Insts,
                                                    al_wrap((I + 1)),
                                                    N,
                                                    al_vec([Lsubst, Ubnd, Zext32, Add1, PtrM1, AddM0, al_put(CmpM, D0, [Nop, A0, [var, Yv]]), Srng]),
                                                    Gsubst,
                                                    Valtbl,
                                                    NoTcP,
                                                    Blocks,
                                                    al_cons(Nins_3, case al_truthy(Chg) of
                                                        true -> Acc;
                                                        false -> xa_air_opt_gvn_prefix(Insts, 0, I, nil)
                                                    end),
                                                    true
                                                );
                                                false -> case al_truthy(I64Cmp) of
                                                    true -> xa_air_opt_l_dp_insts(
                                                        Insts,
                                                        al_wrap((I + 1)),
                                                        N,
                                                        al_vec([Lsubst, Ubnd, Zext32, Add1, PtrM1, AddM0, al_put(CmpM, D0, [Op, A0, A1]), Srng]),
                                                        Gsubst,
                                                        Valtbl,
                                                        NoTcP,
                                                        Blocks,
                                                        KeepAcc,
                                                        SubChg
                                                    );
                                                    false -> St1 = case ((PtrM1 =:= PtrM) andalso (AddM0 =:= AddM) andalso (Srng2 =:= Srng)) of
                                                        true -> St;
                                                        false -> al_vec([Lsubst, Ubnd, Zext32, Add1, PtrM1, AddM0, CmpM, Srng2])
                                                    end,
                                                    xa_air_opt_l_dp_insts(
                                                        Insts,
                                                        al_wrap((I + 1)),
                                                        N,
                                                        St1,
                                                        Gsubst,
                                                        Valtbl,
                                                        NoTcP,
                                                        Blocks,
                                                        KeepAcc,
                                                        SubChg
                                                    )
                                                end
                                            end
                                        end
                                    end
                                end;
                                false -> St1_1 = case ((PtrM1 =:= PtrM) andalso (AddM0 =:= AddM) andalso (Srng2 =:= Srng)) of
                                    true -> St;
                                    false -> al_vec([Lsubst, Ubnd, Zext32, Add1, PtrM1, AddM0, CmpM, Srng2])
                                end,
                                xa_air_opt_l_dp_insts(
                                    Insts,
                                    al_wrap((I + 1)),
                                    N,
                                    St1_1,
                                    Gsubst,
                                    Valtbl,
                                    NoTcP,
                                    Blocks,
                                    KeepAcc,
                                    SubChg
                                )
                            end
                        end
                    end
                end
            end
    end.

%% Substitutes `(var from) -> rep` inside one `blk-ref` operand's edge arguments.
xa_air_opt_l_dp_subst_bref(Bref, From, Rep) ->
    case ((From =:= nil orelse From =:= []) orelse
        (not (xa_air_v_op_tag(Bref) =:= 'blk-ref')) orelse
        al_null(xa_air_v_op_arg2(Bref))) of
        true -> Bref;
        false ->
            Sm = al_put(#{}, From, Rep),
            Oargs = xa_air_v_op_arg2(Bref),
            Nargs = xa_air_opt_subst_ops(Oargs, Sm, nil),
            case (Nargs =:= Oargs) of
                true -> Bref;
                false -> ['blk-ref', xa_air_v_op_arg1(Bref), Nargs]
            end
    end.

%% Records edge-refined state for target `bref` when its target has 1 pred (binding param intervals from edge args),
%% or is a natural loop header whose sole non-backedge pred is `from-b` (seeding proven inductive IV intervals).
xa_air_opt_l_dp_push_edge(FromB, Bref, Cfg, St, InM) ->
    Blocks = al_at(Cfg, 0),
    Blkidx = al_at(Cfg, 1),
    PredCnt = al_at(Cfg, 2),
    PredsM = al_at(Cfg, 3),
    Idom = al_at(Cfg, 4),
    HasHnd = al_at(Cfg, 7),
    Tname = xa_air_v_op_arg1(Bref),
    Tid = maps:get(Tname, Blkidx, nil),
    Pc = case (Tid =:= nil orelse Tid =:= []) of
        true -> nil;
        false -> maps:get(Tid, PredCnt, nil)
    end,
    case ((not (Pc =:= nil orelse Pc =:= [])) andalso (Pc =:= 1)) of
        true -> Ps = xa_air_blk_params(al_at(Blocks, Tid)),
        Ea = xa_air_v_op_arg2(Bref),
        St1 = case ((is_list(Ps) andalso Ps =/= []) andalso (is_list(Ea) andalso Ea =/= [])) of
            true -> vec_set(St, 7, xa_air_opt_l_dp_bind_params(Ps, Ea, al_at(St, 7), al_at(St, 7)));
            false -> St
        end,
        al_put(InM, Tid, St1);
        false -> case ((not al_truthy(HasHnd)) andalso
            (not (Tid =:= nil orelse Tid =:= [])) andalso
            (Tid > 0) andalso
            (not al_truthy(xa_air_opt_tags_has_p(xa_air_blk_attrs(al_at(Blocks, Tid)), "handler"))) andalso
            al_truthy(xa_air_opt_l_dp_loop_entry_p(FromB, Tid, PredsM, Idom))) of
            true -> Pst = xa_air_opt_l_dp_pure_st(St, al_at(Cfg, 9)),
            Lsrng = xa_air_opt_l_dp_loop_srng(FromB, Tid, Cfg, al_at(Pst, 7), al_at(Pst, 6)),
            al_put(InM, Tid, vec_set(Pst, 7, Lsrng));
            false -> InM
        end
    end.

%% Applies branch predicate facts to `term` (folding constant branches, substituting equalities into edge args,
%% and pushing refined states to single-entry successors). Returns `(nterm in-m1 term-chg)`.
xa_air_opt_l_dp_term(FromB, Term0, St, Gsubst, Cfg, InM) ->
    case (Term0 =:= nil orelse Term0 =:= []) of
        true -> [Term0, InM, nil];
        false ->
            Lsubst = al_at(St, 0),
            Srng = al_at(St, 7),
            Valtbl = al_at(Cfg, 5),
            RpoPos = al_at(Cfg, 6),
            Term = xa_air_opt_l_dp_subst_term(Term0, Gsubst, Lsubst),
            Op = al_str(xa_air_term_op(Term)),
            Args = xa_air_term_args(Term),
            Tchg0 = (not (Term =:= Term0)),
            case ((Op =:= "jump") andalso
                (is_list(Args) andalso Args =/= []) andalso
                (xa_air_v_op_tag(al_car(Args)) =:= 'blk-ref')) of
                true -> [Term, xa_air_opt_l_dp_push_edge(FromB, al_car(Args), Cfg, St, InM), Tchg0];
                false -> case ((Op =:= "br") andalso
                    (is_list(Args) andalso Args =/= []) andalso
                    al_pairp(al_cdr(Args)) andalso
                    al_pairp(al_cdr(al_cdr(Args))) andalso
                    (xa_air_v_op_tag(al_car(Args)) =:= var) andalso
                    (xa_air_v_op_tag(al_nth(1, Args)) =:= 'blk-ref') andalso
                    (xa_air_v_op_tag(al_nth(2, Args)) =:= 'blk-ref')) of
                    true -> Cn = xa_air_v_op_arg1(al_car(Args)),
                    Cinfo = maps:get(Cn, al_at(St, 6), nil),
                    Tref = al_nth(1, Args),
                    Fref = al_nth(2, Args),
                    Tn = xa_air_v_op_arg1(Tref),
                    Fn = xa_air_v_op_arg1(Fref),
                    case ((is_list(Cinfo) andalso Cinfo =/= []) andalso (al_car(Cinfo) =:= const)) of
                        true -> Picked = case al_truthy(al_cdr(Cinfo)) of
                            true -> Tref;
                            false -> Fref
                        end,
                        Nt = xa_air_mk_term("jump", [Picked], xa_air_term_src(Term), xa_air_term_attrs(Term)),
                        [Nt, xa_air_opt_l_dp_push_edge(FromB, Picked, Cfg, St, InM), true];
                        false -> case (Tn =:= Fn) of
                            true -> case (xa_air_v_op_arg2(Tref) =:= xa_air_v_op_arg2(Fref)) of
                                true ->
                                    Nt_1 = xa_air_mk_term("jump", [Tref], xa_air_term_src(Term), xa_air_term_attrs(Term)),
                                    [Nt_1, xa_air_opt_l_dp_push_edge(FromB, Tref, Cfg, St, InM), true];
                                false -> [Term, xa_air_opt_l_dp_push_edge(FromB, ['blk-ref', Tn, nil], Cfg, St, InM), Tchg0]
                            end;
                            false -> case ((is_list(Cinfo) andalso Cinfo =/= []) andalso
                                ((al_car(Cinfo) =:= "l.eq") orelse (al_car(Cinfo) =:= "l.ne"))) of
                                true -> EqOnTrue = (al_car(Cinfo) =:= "l.eq"),
                                Ep = xa_air_opt_l_dp_eq_pair(al_nth(1, Cinfo), al_nth(2, Cinfo), Valtbl, RpoPos),
                                SrT = xa_air_opt_l_dp_srng_edge(Cinfo, true, Valtbl, Srng),
                                SrF = xa_air_opt_l_dp_srng_edge(Cinfo, nil, Valtbl, Srng),
                                Pm104 = xa_air_opt_dp_sub104_edge(Cinfo, al_at(St, 4)),
                                StT0 = begin
                                    S0 = vec_set(St, 7, SrT),
                                    case (al_truthy(EqOnTrue) andalso (not (Pm104 =:= al_at(St, 4)))) of
                                        true -> vec_set(S0, 4, Pm104);
                                        false -> S0
                                    end
                                end,
                                StF0 = begin
                                    S0_1 = vec_set(St, 7, SrF),
                                    case ((not al_truthy(EqOnTrue)) andalso (not (Pm104 =:= al_at(St, 4)))) of
                                        true -> vec_set(S0_1, 4, Pm104);
                                        false -> S0_1
                                    end
                                end,
                                StT = case (al_truthy(EqOnTrue) andalso (not (Ep =:= nil orelse Ep =:= []))) of
                                    true -> vec_set(StT0, 0, al_put(Lsubst, al_car(Ep), al_cdr(Ep)));
                                    false -> StT0
                                end,
                                StF = case ((not al_truthy(EqOnTrue)) andalso (not (Ep =:= nil orelse Ep =:= []))) of
                                    true -> vec_set(StF0, 0, al_put(Lsubst, al_car(Ep), al_cdr(Ep)));
                                    false -> StF0
                                end,
                                Ntref = case (al_truthy(EqOnTrue) andalso (not (Ep =:= nil orelse Ep =:= []))) of
                                    true -> xa_air_opt_l_dp_subst_bref(Tref, al_car(Ep), al_cdr(Ep));
                                    false -> Tref
                                end,
                                Nfref = case ((not al_truthy(EqOnTrue)) andalso (not (Ep =:= nil orelse Ep =:= []))) of
                                    true -> xa_air_opt_l_dp_subst_bref(Fref, al_car(Ep), al_cdr(Ep));
                                    false -> Fref
                                end,
                                Nt_2 = case ((Ntref =:= Tref) andalso (Nfref =:= Fref)) of
                                    true -> Term;
                                    false -> xa_air_mk_term("br", [al_car(Args), Ntref, Nfref], xa_air_term_src(Term), xa_air_term_attrs(Term))
                                end,
                                In1 = xa_air_opt_l_dp_push_edge(FromB, Ntref, Cfg, StT, InM),
                                In2 = xa_air_opt_l_dp_push_edge(FromB, Nfref, Cfg, StF, In1),
                                [
                                    Nt_2,
                                    In2,
                                    case Tchg0 of
                                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                        _ ->
                                            (not (Nt_2 =:= Term))
                                    end
                                ];
                                false -> case (is_list(Cinfo) andalso Cinfo =/= []) of
                                    true -> SrT_1 = xa_air_opt_l_dp_srng_edge(Cinfo, true, Valtbl, Srng),
                                    SrF_1 = xa_air_opt_l_dp_srng_edge(Cinfo, nil, Valtbl, Srng),
                                    UbT = case (((al_car(Cinfo) =:= "l.ult") orelse (al_car(Cinfo) =:= "l.ule")) andalso
                                        (xa_air_v_op_tag(al_nth(1, Cinfo)) =:= var) andalso
                                        (xa_air_v_op_tag(al_nth(2, Cinfo)) =:= 'imm-i') andalso
                                        al_truthy(xa_air_opt_l_dp_plain_i64_p(xa_air_v_op_arg1(al_nth(1, Cinfo)), Valtbl))) of
                                        true ->
                                            Vn = xa_air_v_op_arg1(al_nth(1, Cinfo)),
                                            K = xa_air_v_op_arg1(al_nth(2, Cinfo)),
                                            U = case ((al_car(Cinfo) =:= "l.ult") andalso
                                                is_number(K) andalso
                                                (not is_float(K)) andalso
                                                (K >= 1) andalso
                                                (K =< 4294967295)) of
                                                true -> (K - 1);
                                                false -> case ((al_car(Cinfo) =:= "l.ule") andalso
                                                    is_number(K) andalso
                                                    (not is_float(K)) andalso
                                                    (K >= 0) andalso
                                                    (K =< 4294967294)) of
                                                    true -> K;
                                                    false -> -1
                                                end
                                            end,
                                            case (U >= 0) of
                                                true -> al_put(al_at(St, 1), Vn, U);
                                                false -> al_at(St, 1)
                                            end;
                                        false -> al_at(St, 1)
                                    end,
                                    StT_1 = al_vec([
                                        al_at(St, 0),
                                        UbT,
                                        al_at(St, 2),
                                        al_at(St, 3),
                                        al_at(St, 4),
                                        al_at(St, 5),
                                        al_at(St, 6),
                                        SrT_1
                                    ]),
                                    StF_1 = vec_set(St, 7, SrF_1),
                                    In1_1 = xa_air_opt_l_dp_push_edge(FromB, Tref, Cfg, StT_1, InM),
                                    In2_1 = xa_air_opt_l_dp_push_edge(FromB, Fref, Cfg, StF_1, In1_1),
                                    [Term, In2_1, Tchg0];
                                    false -> In1_2 = xa_air_opt_l_dp_push_edge(FromB, Tref, Cfg, St, InM),
                                    In2_2 = xa_air_opt_l_dp_push_edge(FromB, Fref, Cfg, St, In1_2),
                                    [Term, In2_2, Tchg0]
                                end
                            end
                        end
                    end;
                    false -> [Term, InM, Tchg0]
                end
            end
    end.

%% RPO block walk for `xa-air-opt-l-dom-prop-fn` with dominator-tree (`idom`) pure-fact inheritance.
xa_air_opt_l_dp_rpo(Rpo, Cfg, InM, ExitM, Gsubst, Edits, CfgChg) ->
    case (Rpo =:= nil orelse Rpo =:= []) of
        true -> [Edits, CfgChg];
        false ->
            B = al_car(Rpo),
            Blocks = al_at(Cfg, 0),
            Idom = al_at(Cfg, 4),
            Valtbl = al_at(Cfg, 5),
            NoTcP = al_at(Cfg, 8),
            Blk = al_at(Blocks, B),
            St00 = maps:get(B, InM, nil),
            St0 = case (not (St00 =:= nil orelse St00 =:= [])) of
                true -> St00;
                false -> case ((B > 0) andalso
                    (not al_truthy(al_at(Cfg, 7))) andalso
                    (not al_truthy(xa_air_opt_tags_has_p(xa_air_blk_attrs(Blk), "handler")))) of
                    true -> Id = maps:get(B, Idom, nil),
                    Pst = case (Id =:= nil orelse Id =:= []) of
                        true -> nil;
                        false -> maps:get(Id, ExitM, nil)
                    end,
                    case (Pst =:= nil orelse Pst =:= []) of
                        true -> xa_air_opt_l_dp_empty_st();
                        false -> xa_air_opt_l_dp_pure_st(Pst, al_at(Cfg, 9))
                    end;
                    false -> xa_air_opt_l_dp_empty_st()
                end
            end,
            Insts = xa_air_blk_insts(Blk),
            Ir = xa_air_opt_l_dp_insts(Insts, 0, al_len(Insts), St0, Gsubst, Valtbl, NoTcP, Blocks, nil, nil),
            St1 = al_nth(1, Ir),
            Gsubst1 = al_nth(2, Ir),
            Tr = xa_air_opt_l_dp_term(B, xa_air_blk_term(Blk), St1, Gsubst1, Cfg, InM),
            Bchg = case al_nth(3, Ir) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    al_nth(2, Tr)
            end,
            Nt = al_nth(0, Tr),
            Fc = ((not al_null(xa_air_blk_term(Blk))) andalso
                (not (al_str(xa_air_term_op(xa_air_blk_term(Blk))) =:= al_str(xa_air_term_op(Nt))))),
            Nedits = case al_truthy(Bchg) of
                true ->
                    al_put(Edits, B, xa_air_mk_blk(
    B,
    xa_air_blk_name(Blk),
    xa_air_blk_params(Blk),
    al_nth(0, Ir),
    Nt,
    xa_air_blk_attrs(Blk)
));
                false -> Edits
            end,
            xa_air_opt_l_dp_rpo(
                al_cdr(Rpo),
                Cfg,
                al_nth(1, Tr),
                al_put(ExitM, B, St1),
                Gsubst1,
                Nedits,
                case CfgChg of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> Fc end
            )
    end.

%% AIR-L dominating predicated value propagation, signed/unsigned interval folding, and pure CSE (`-O2`/`no-tc`/`noguard`).
xa_air_opt_l_dom_prop_fn(Fn) ->
    Attrs = xa_air_fn_attrs(Fn),
    Blocks = xa_air_fn_blocks(Fn),
    Nb = al_len(Blocks),
    case ((Nb =:= 0) orelse
        ((Nb =:= 1) andalso (al_len(xa_air_blk_insts(al_at(Blocks, 0))) < 2)) orelse
        (not (al_truthy(xa_air_v_has_attr_p(Attrs, "loop-opt")) orelse
            al_truthy(xa_air_v_has_attr_p(Attrs, "no-tc")) orelse
            al_truthy(xa_air_v_has_attr_p(Attrs, "noguard"))))) of
        true -> Fn;
        false ->
            Blkidx = xa_air_fn_blkidx(Fn),
            Valtbl = xa_air_fn_valtbl(Fn),
            HasHnd = case (Nb =< 1) of
                true -> nil;
                false -> xa_air_opt_has_handler_p(Blocks, 0, Nb)
            end,
            Pri = case (Nb =< 1) of
                true -> [#{}, [0], al_put(#{}, 0, 0)];
                false -> xa_air_opt_blks_pri(Blocks, Blkidx)
            end,
            PredsM = al_nth(0, Pri),
            Rpo = al_nth(1, Pri),
            Idom = al_nth(2, Pri),
            RpoPos = xa_air_opt_build_rpo_num(Rpo, 0, #{}),
            PredCnt = xa_air_opt_l_dp_pred_counts(Blocks, 0, Nb, Blkidx, #{}),
            NoTcP = xa_air_v_has_attr_p(Attrs, "no-tc"),
            NogcNotcP = case al_truthy(NoTcP) of true -> xa_air_opt_l_dp_fn_nogc_p(Blocks, 0, Nb); false -> nil end,
            Cfg = al_vec([Blocks, Blkidx, PredCnt, PredsM, Idom, Valtbl, RpoPos, HasHnd, NoTcP, NogcNotcP]),
            Res = xa_air_opt_l_dp_rpo(Rpo, Cfg, #{}, #{}, #{}, #{}, nil),
            Edits = al_nth(0, Res),
            case (al_len(Edits) =:= 0) of
                true -> Fn;
                false ->
                    Nfn = xa_air_opt_rebuild_fn_bi(Fn, xa_air_opt_h_merge_blks(Blocks, 0, Nb, Edits, nil), Blkidx),
                    case al_truthy(al_nth(1, Res)) of
                        true -> xa_air_opt_l_cfg_dce(Nfn);
                        false -> Nfn
                    end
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

