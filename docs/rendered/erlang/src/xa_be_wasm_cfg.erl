% [Alien pure view (erlang) | 155 fns, 0 structs | 4 effectful]
-module(alien_mod).
-export([xa_be_wasm_scfg_plan/3, xa_be_wasm_scfg_depth/4, xa_be_wasm_scfg_emit_body/3, xa_be_wasm_scfg_selftest_cli/0, xa_be_wasm_may_grow_p/2, xa_be_wasm_mchk_plan/6, xa_be_wasm_inline_mem_p/3, xa_be_wasm_chk_limit_fx/3, xa_be_wasm_addr_inline/6, xa_be_wasm_addrx_inline/8, xa_be_wasm_emit_load_opt/6, xa_be_wasm_emit_store_opt/6, xa_be_wasm_emit_loadx_opt/6, xa_be_wasm_emit_storex_opt/6, xa_be_wasm_emit_call_inline/5, xa_be_wasm_q_vec_fill/4, xa_be_wasm_q_check_cap/2, xa_be_wasm_q_need_slots/1, xa_be_wasm_qs_build/2, xa_be_wasm_qs_unpack_body/0, xa_be_wasm_dwarf_customs/8, xa_be_wasm_p4_selftest_cli/0, xa_be_wasm_gd_adt_slow_ok_p/13, xa_be_wasm_gd_pred_counts/4, xa_be_wasm_dm_load_jump/2, xa_be_wasm_dm_rt_jump/2, xa_be_wasm_gd_match2_blks/10, xa_be_wasm_diet_diamonds_fns/2, xa_be_wasm_diet_neg_selftest_cli/0]).

%% Append unique elements of `xs` onto `acc` (preserving order of first appearance).
% local
xa_be_wasm_scfg_uniq(Xs, Seen, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false -> case (not al_null(maps:get(al_car(Xs), Seen, nil))) of
            true -> xa_be_wasm_scfg_uniq(al_cdr(Xs), Seen, Acc);
            false -> xa_be_wasm_scfg_uniq(al_cdr(Xs), al_put(Seen, al_car(Xs), true), al_cons(al_car(Xs), Acc))
        end
    end.

%% Build unique block-index successor map `bi -> (list succ-idx ...)` for blocks `i..nb-1`.
% local
xa_be_wasm_scfg_succs(Blks, I, Nb, Bidx, M) ->
    case (I >= Nb) of
        true -> M;
        false ->
            Tm = xa_air_blk_term(xa_air_v_blk_at(Blks, I)),
            S0 = case (Tm =:= nil orelse Tm =:= []) of
                true -> nil;
                false -> xa_be_wasm_names_to_idx(xa_be_wasm_term_succs(Tm), Bidx, nil)
            end,
            xa_be_wasm_scfg_succs(
                Blks,
                al_wrap((I + 1)),
                Nb,
                Bidx,
                al_put(M, I, xa_be_wasm_scfg_uniq(S0, #{}, nil))
            )
    end.

%% Push unvisited children of `u` onto DFS stack and record active-stack back-edges `(u . v)`.
% local
xa_be_wasm_scfg_dfs_kids(U, Kids, Vis, OnStk, PushRev, Back) ->
    case (Kids =:= nil orelse Kids =:= []) of
        true -> al_cons(PushRev, Back);
        false ->
            V = al_car(Kids),
            case (not al_null(maps:get(V, OnStk, nil))) of
                true -> xa_be_wasm_scfg_dfs_kids(U, al_cdr(Kids), Vis, OnStk, PushRev, al_cons(al_cons(U, V), Back));
                false -> case al_null(maps:get(V, Vis, nil)) of
                    true -> xa_be_wasm_scfg_dfs_kids(U, al_cdr(Kids), Vis, OnStk, al_cons(al_cons(enter, V), PushRev), Back);
                    false -> xa_be_wasm_scfg_dfs_kids(U, al_cdr(Kids), Vis, OnStk, PushRev, Back)
                end
            end
    end.

%% Prepend reversed list `xs` onto `ys` (preserving original order of `xs` at front of `ys`).
% local
xa_be_wasm_scfg_push_rev(Xs, Ys) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Ys;
        false -> xa_be_wasm_scfg_push_rev(al_cdr(Xs), al_cons(al_car(Xs), Ys))
    end.

%% Iterative DFS from block 0 producing `(list rpo vis back-edges)`.
% local
xa_be_wasm_scfg_dfs(Stk, Succs, Vis, OnStk, Rpo, Back) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> [Rpo, Vis, Back];
        false ->
            Top = al_car(Stk),
            Rem = al_cdr(Stk),
            Tag = al_car(Top),
            U = al_cdr(Top),
            case (Tag =:= exit) of
                true -> xa_be_wasm_scfg_dfs(Rem, Succs, Vis, al_put(OnStk, U, nil), al_cons(U, Rpo), Back);
                false -> case (not al_null(maps:get(U, Vis, nil))) of
                    true -> xa_be_wasm_scfg_dfs(Rem, Succs, Vis, OnStk, Rpo, Back);
                    false -> Vis1 = al_put(Vis, U, true),
                    On1 = al_put(OnStk, U, true),
                    Kr = xa_be_wasm_scfg_dfs_kids(U, maps:get(U, Succs, nil), Vis1, On1, nil, Back),
                    Stk1 = xa_be_wasm_scfg_push_rev(lists:reverse(al_car(Kr)), al_cons(al_cons(exit, U), Rem)),
                    xa_be_wasm_scfg_dfs(Stk1, Succs, Vis1, On1, Rpo, al_cdr(Kr))
                end
            end
    end.

%% Map each reachable block index in `rpo` to its RPO number `0..nr-1`, returning the `orig-bi -> rpo-idx` map.
% local
xa_be_wasm_scfg_rpo_pos(Rpo, I, M) ->
    case (Rpo =:= nil orelse Rpo =:= []) of
        true -> M;
        false -> xa_be_wasm_scfg_rpo_pos(al_cdr(Rpo), al_wrap((I + 1)), al_put(M, al_car(Rpo), I))
    end.

%% Remap a single successor list from original block indices to RPO indices.
% local
xa_be_wasm_scfg_map_idxs(Xs, Rpos, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Ri = maps:get(al_car(Xs), Rpos, nil),
            xa_be_wasm_scfg_map_idxs(
                al_cdr(Xs),
                Rpos,
                case (Ri =:= nil orelse Ri =:= []) of
                    true -> Acc;
                    false -> al_cons(Ri, Acc)
                end
            )
    end.

%% Record RPO predecessor `u` onto every RPO successor in `vs` inside `rpreds`.
% local
xa_be_wasm_scfg_add_preds(U, Vs, Rpreds) ->
    case (Vs =:= nil orelse Vs =:= []) of
        true -> Rpreds;
        false ->
            V = al_car(Vs),
            Cur = maps:get(V, Rpreds, nil),
            xa_be_wasm_scfg_add_preds(
                U,
                al_cdr(Vs),
                al_put(Rpreds, V, al_cons(U, case (Cur =:= nil orelse Cur =:= []) of
                    true -> nil;
                    false -> Cur
                end))
            )
    end.

%% Populate RPO-indexed `rsuccs` and `rpreds` across `rpo` list from index `ri`.
% local
xa_be_wasm_scfg_rgraph(Rpo, Ri, Rpos, Succs, Rsuccs, Rpreds) ->
    case (Rpo =:= nil orelse Rpo =:= []) of
        true -> al_cons(Rsuccs, Rpreds);
        false ->
            Vs = xa_be_wasm_scfg_map_idxs(maps:get(al_car(Rpo), Succs, nil), Rpos, nil),
            xa_be_wasm_scfg_rgraph(
                al_cdr(Rpo),
                al_wrap((Ri + 1)),
                Rpos,
                Succs,
                al_put(Rsuccs, Ri, Vs),
                xa_be_wasm_scfg_add_preds(Ri, Vs, Rpreds)
            )
    end.

%% Intersect two dominator tree paths in RPO indices (`a`, `b`) until they meet.
% local
xa_be_wasm_scfg_dom_inter(A, B, Idom) ->
    case (A =:= B) of
        true -> A;
        false -> case (A > B) of
            true -> xa_be_wasm_scfg_dom_inter(maps:get(A, Idom, nil), B, Idom);
            false -> xa_be_wasm_scfg_dom_inter(A, maps:get(B, Idom, nil), Idom)
        end
    end.

%% Compute candidate immediate dominator of RPO node `i` from its processed predecessors `ps`.
% local
xa_be_wasm_scfg_idom_node(Ps, Idom, Cur) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> Cur;
        false ->
            P = al_car(Ps),
            case al_null(maps:get(P, Idom, nil)) of
                true -> xa_be_wasm_scfg_idom_node(al_cdr(Ps), Idom, Cur);
                false -> case (Cur =:= nil orelse Cur =:= []) of
                    true -> xa_be_wasm_scfg_idom_node(al_cdr(Ps), Idom, P);
                    false -> xa_be_wasm_scfg_idom_node(al_cdr(Ps), Idom, xa_be_wasm_scfg_dom_inter(P, Cur, Idom))
                end
            end
    end.

%% One Cooper-Harvey-Kennedy sweep updating `idom` across RPO indices `1..nr-1`.
% local
xa_be_wasm_scfg_idom_sweep(I, Nr, Rpreds, Idom, Changed) ->
    case (I >= Nr) of
        true -> al_cons(Idom, Changed);
        false ->
            Ni = xa_be_wasm_scfg_idom_node(maps:get(I, Rpreds, nil), Idom, nil),
            Old = maps:get(I, Idom, nil),
            Ch = ((not (Ni =:= nil orelse Ni =:= [])) andalso (not (Ni =:= Old))),
            xa_be_wasm_scfg_idom_sweep(
                al_wrap((I + 1)),
                Nr,
                Rpreds,
                case al_truthy(Ch) of
                    true -> al_put(Idom, I, Ni);
                    false -> Idom
                end,
                case Changed of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> Ch end
            )
    end.

%% Iterate dominator sweeps until fixed point.
% local
xa_be_wasm_scfg_idom_fix(Nr, Rpreds, Idom) ->
    R = xa_be_wasm_scfg_idom_sweep(1, Nr, Rpreds, Idom, nil),
    case al_truthy(al_cdr(R)) of
        true -> xa_be_wasm_scfg_idom_fix(Nr, Rpreds, al_car(R));
        false -> al_car(R)
    end.

%% True when RPO node `a` dominates RPO node `b` in dominator tree `idom`.
% local
xa_be_wasm_scfg_dom_p(A, B, Idom) ->
    case (A =:= B) of
        true -> true;
        false -> case ((B < A) orelse (B =:= 0)) of
            true -> nil;
            false -> xa_be_wasm_scfg_dom_p(A, maps:get(B, Idom, nil), Idom)
        end
    end.

%% Verify reducibility: every DFS retreating edge `(u . v)` must have `v` dominating `u`.
% local
xa_be_wasm_scfg_red_p(Back, Rpos, Idom) ->
    case (Back =:= nil orelse Back =:= []) of
        true -> true;
        false -> case al_truthy(xa_be_wasm_scfg_dom_p(
            maps:get(al_cdr(al_car(Back)), Rpos, nil),
            maps:get(al_car(al_car(Back)), Rpos, nil),
            Idom
        )) of
            true -> xa_be_wasm_scfg_red_p(al_cdr(Back), Rpos, Idom);
            false -> nil
        end
    end.

%% Partition outgoing edges of RPO node `u` into DAG edges (`dsuccs`/`indeg`) and natural back-edges (`nbacks`).
% local
xa_be_wasm_scfg_split_u(U, Vs, Idom, Dacc, Indeg, Nbacks) ->
    case (Vs =:= nil orelse Vs =:= []) of
        true -> [lists:reverse(Dacc), Indeg, Nbacks];
        false ->
            V = al_car(Vs),
            case al_truthy(xa_be_wasm_scfg_dom_p(V, U, Idom)) of
                true -> xa_be_wasm_scfg_split_u(U, al_cdr(Vs), Idom, Dacc, Indeg, al_cons(al_cons(U, V), Nbacks));
                false ->
                    C = maps:get(V, Indeg, nil),
                    xa_be_wasm_scfg_split_u(
                        U,
                        al_cdr(Vs),
                        Idom,
                        al_cons(V, Dacc),
                        al_put(Indeg, V, case (C =:= nil orelse C =:= []) of
                            true -> 1;
                            false -> al_wrap((C + 1))
                        end),
                        Nbacks
                    )
            end
    end.

%% Partition all edges across RPO nodes `i..nr-1` into `(list dsuccs indeg nbacks)`.
% local
xa_be_wasm_scfg_split_edges(I, Nr, Rsuccs, Idom, Dsuccs, Indeg, Nbacks) ->
    case (I >= Nr) of
        true -> [Dsuccs, Indeg, Nbacks];
        false ->
            R = xa_be_wasm_scfg_split_u(I, maps:get(I, Rsuccs, nil), Idom, nil, Indeg, Nbacks),
            xa_be_wasm_scfg_split_edges(
                al_wrap((I + 1)),
                Nr,
                Rsuccs,
                Idom,
                al_put(Dsuccs, I, al_nth(0, R)),
                al_nth(1, R),
                al_nth(2, R)
            )
    end.

%% Backward BFS collecting all RPO nodes belonging to the natural loop of `(u -> h)` into `body`.
% local
xa_be_wasm_scfg_loop_bfs(Wl, Rpreds, Body) ->
    case (Wl =:= nil orelse Wl =:= []) of
        true -> Body;
        false ->
            Ps = maps:get(al_car(Wl), Rpreds, nil),
            xa_be_wasm_scfg_loop_bfs_ps(Ps, al_cdr(Wl), Rpreds, Body)
    end.

%% Push unvisited predecessors `ps` onto backward BFS worklist `wl` and `body` set.
% local
xa_be_wasm_scfg_loop_bfs_ps(Ps, Wl, Rpreds, Body) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> xa_be_wasm_scfg_loop_bfs(Wl, Rpreds, Body);
        false ->
            P = al_car(Ps),
            case al_null(maps:get(P, Body, nil)) of
                true -> xa_be_wasm_scfg_loop_bfs_ps(al_cdr(Ps), al_cons(P, Wl), Rpreds, al_put(Body, P, true));
                false -> xa_be_wasm_scfg_loop_bfs_ps(al_cdr(Ps), Wl, Rpreds, Body)
            end
    end.

%% Build natural loop body sets `loops[h]` for every natural back-edge `(u . h)` in `nbacks`.
% local
xa_be_wasm_scfg_build_loops(Nbacks, Rpreds, Loops) ->
    case (Nbacks =:= nil orelse Nbacks =:= []) of
        true -> Loops;
        false ->
            U = al_car(al_car(Nbacks)),
            H = al_cdr(al_car(Nbacks)),
            Cur = begin
                B = maps:get(H, Loops, nil),
                case (B =:= nil orelse B =:= []) of
                    true -> al_put(#{}, H, true);
                    false -> B
                end
            end,
            B1 = case al_null(maps:get(U, Cur, nil)) of
                true -> xa_be_wasm_scfg_loop_bfs([U], Rpreds, al_put(Cur, U, true));
                false -> Cur
            end,
            xa_be_wasm_scfg_build_loops(al_cdr(Nbacks), Rpreds, al_put(Loops, H, B1))
    end.

%% Find the innermost enclosing loop header `h != x` containing `x` (or -1 if top-level).
% local
xa_be_wasm_scfg_parent_of(X, Hs, Loops, Best, BestSz) ->
    case (Hs =:= nil orelse Hs =:= []) of
        true -> Best;
        false ->
            H = al_car(Hs),
            B = maps:get(H, Loops, nil),
            Sz = al_len(B),
            case ((not (H =:= X)) andalso (not al_null(maps:get(X, B, nil))) andalso (Sz < BestSz)) of
                true -> xa_be_wasm_scfg_parent_of(X, al_cdr(Hs), Loops, H, Sz);
                false -> xa_be_wasm_scfg_parent_of(X, al_cdr(Hs), Loops, Best, BestSz)
            end
    end.

%% Map every RPO node `0..nr-1` to its innermost enclosing scope (`-1` or parent loop header).
% local
xa_be_wasm_scfg_parents(I, Nr, Hs, Loops, M) ->
    case (I >= Nr) of
        true -> M;
        false ->
            xa_be_wasm_scfg_parents(
                al_wrap((I + 1)),
                Nr,
                Hs,
                Loops,
                al_put(M, I, xa_be_wasm_scfg_parent_of(I, Hs, Loops, -1, 1000000000))
            )
    end.

%% Pick the best ready node from queue `rq`: defer cold dead-end blocks (`dsuccs == nil`), else smallest RPO index.
% local
xa_be_wasm_scfg_pick_best(Rq, Cold, Dsuccs, Best) ->
    case (Rq =:= nil orelse Rq =:= []) of
        true -> Best;
        false ->
            X = al_car(Rq),
            Xc = ((not al_null(maps:get(X, Cold, nil))) andalso al_null(maps:get(X, Dsuccs, nil))),
            Bc = case (Best =:= nil orelse Best =:= []) of
                true -> true;
                false -> ((not al_null(maps:get(Best, Cold, nil))) andalso al_null(maps:get(Best, Dsuccs, nil)))
            end,
            Better = case (Best =:= nil orelse Best =:= []) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case case (not al_truthy(Xc)) of true -> Bc; false -> nil end of
                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                        _ ->
                            ((Xc =:= Bc) andalso (X < Best))
                    end
            end,
            xa_be_wasm_scfg_pick_best(
                al_cdr(Rq),
                Cold,
                Dsuccs,
                case al_truthy(Better) of
                    true -> X;
                    false -> Best
                end
            )
    end.

%% Remove element `target` from list `xs`.
% local
xa_be_wasm_scfg_del(Xs, Target, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false -> case (al_car(Xs) =:= Target) of
            true -> xa_be_wasm_scfg_push_rev(Acc, al_cdr(Xs));
            false -> xa_be_wasm_scfg_del(al_cdr(Xs), Target, al_cons(al_car(Xs), Acc))
        end
    end.

%% Decrement DAG in-degrees of `vs` and enqueue newly zero-in-degree nodes into their scope's ready queue.
% local
xa_be_wasm_scfg_release(Vs, Indeg, Ready, Parents) ->
    case (Vs =:= nil orelse Vs =:= []) of
        true -> al_cons(Indeg, Ready);
        false ->
            V = al_car(Vs),
            D = al_wrap((maps:get(V, Indeg, nil) - 1)),
            Ind1 = al_put(Indeg, V, D),
            case (D =:= 0) of
                true ->
                    Sc = maps:get(V, Parents, nil),
                    Rq = maps:get(Sc, Ready, nil),
                    xa_be_wasm_scfg_release(
                        al_cdr(Vs),
                        Ind1,
                        al_put(Ready, Sc, al_cons(V, case (Rq =:= nil orelse Rq =:= []) of
                            true -> nil;
                            false -> Rq
                        end)),
                        Parents
                    );
                false -> xa_be_wasm_scfg_release(al_cdr(Vs), Ind1, Ready, Parents)
            end
    end.

%% Scope-respecting Kahn topological sort emitting every natural loop contiguously: `(list ord lstart lend)`.
% local
xa_be_wasm_scfg_kahn(Active, Ready, Indeg, Dsuccs, Loops, Parents, Cold, Pos, Emitted, Lstart, Lend) ->
    case (Active =:= nil orelse Active =:= []) of
        true -> [lists:reverse(Emitted), Lstart, Lend];
        false ->
            Sc = al_car(Active),
            Rq = maps:get(Sc, Ready, nil),
            case (Rq =:= nil orelse Rq =:= []) of
                true ->
                    xa_be_wasm_scfg_kahn(
                        al_cdr(Active),
                        Ready,
                        Indeg,
                        Dsuccs,
                        Loops,
                        Parents,
                        Cold,
                        Pos,
                        Emitted,
                        Lstart,
                        case (Sc >= 0) of
                            true -> al_put(Lend, Sc, al_wrap((Pos - 1)));
                            false -> Lend
                        end
                    );
                false ->
                    U = xa_be_wasm_scfg_pick_best(Rq, Cold, Dsuccs, nil),
                    Rdy0 = al_put(Ready, Sc, xa_be_wasm_scfg_del(Rq, U, nil)),
                    Rel = xa_be_wasm_scfg_release(maps:get(U, Dsuccs, nil), Indeg, Rdy0, Parents),
                    IsHdr = (not al_null(maps:get(U, Loops, nil))),
                    xa_be_wasm_scfg_kahn(
                        case al_truthy(IsHdr) of
                            true -> al_cons(U, Active);
                            false -> Active
                        end,
                        al_cdr(Rel),
                        al_car(Rel),
                        Dsuccs,
                        Loops,
                        Parents,
                        Cold,
                        al_wrap((Pos + 1)),
                        al_cons(U, Emitted),
                        case al_truthy(IsHdr) of
                            true -> al_put(Lstart, U, Pos);
                            false -> Lstart
                        end,
                        Lend
                    )
            end
    end.

%% Map RPO indices `0..nr-1` to whether the corresponding original block carries `(attrs cold)`.
% local
xa_be_wasm_scfg_cold_map(Rpo, Ri, Blks, M) ->
    case (Rpo =:= nil orelse Rpo =:= []) of
        true -> M;
        false ->
            B = xa_air_v_blk_at(Blks, al_car(Rpo)),
            xa_be_wasm_scfg_cold_map(
                al_cdr(Rpo),
                al_wrap((Ri + 1)),
                Blks,
                case al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(B), "cold")) of
                    true -> al_put(M, Ri, true);
                    false -> M
                end
            )
    end.

%% Build reordered block list from Kahn RPO order `ord` and RPO-to-orig vector `rpo-vec`.
% local
xa_be_wasm_scfg_reorder_blks(Ord, RpoVec, Blks, Acc) ->
    case (Ord =:= nil orelse Ord =:= []) of
        true -> xa_air_list_to_vec(lists:reverse(Acc));
        false ->
            xa_be_wasm_scfg_reorder_blks(
                al_cdr(Ord),
                RpoVec,
                Blks,
                al_cons(xa_air_v_blk_at(Blks, al_at(RpoVec, al_car(Ord))), Acc)
            )
    end.

%% Translate `lstart`/`lend` from RPO header keys to new emitted positions `new-pos -> new-end`.
% local
xa_be_wasm_scfg_remap_loops(Hs, Lstart, Lend, M) ->
    case (Hs =:= nil orelse Hs =:= []) of
        true -> M;
        false ->
            H = al_car(Hs),
            S = maps:get(H, Lstart, nil),
            E = maps:get(H, Lend, nil),
            xa_be_wasm_scfg_remap_loops(
                al_cdr(Hs),
                Lstart,
                Lend,
                case ((S =:= nil orelse S =:= []) orelse (E =:= nil orelse E =:= [])) of
                    true -> M;
                    false -> al_put(M, S, E)
                end
            )
    end.

%% Certify every edge `u -> v` of `blks1` is either strictly forward (`v > u`) or a back-edge inside `[v, lend[v]]`.
% local
xa_be_wasm_scfg_cert_vs(U, Vs, Lend) ->
    case (Vs =:= nil orelse Vs =:= []) of
        true -> true;
        false -> case (al_car(Vs) > U) of
            true -> xa_be_wasm_scfg_cert_vs(U, al_cdr(Vs), Lend);
            false -> case al_truthy(begin
                E = maps:get(al_car(Vs), Lend, nil),
                ((not (E =:= nil orelse E =:= [])) andalso (U =< E))
            end) of
                true -> xa_be_wasm_scfg_cert_vs(U, al_cdr(Vs), Lend);
                false -> nil
            end
        end
    end.

%% Certify all blocks `i..nr-1` in `blks1` satisfy the structured edge invariant.
% local
xa_be_wasm_scfg_cert_edges(I, Nr, Succs1, Lend) ->
    case (I >= Nr) of
        true -> true;
        false -> case al_truthy(xa_be_wasm_scfg_cert_vs(I, maps:get(I, Succs1, nil), Lend)) of
            true -> xa_be_wasm_scfg_cert_edges(al_wrap((I + 1)), Nr, Succs1, Lend);
            false -> nil
        end
    end.

%% Certify loop intervals `lend` are pairwise disjoint or strictly nested (`h1 < h2` -> `e1 < h2` or `e2 <= e1`).
% local
xa_be_wasm_scfg_cert_pair(H1, E1, Hs, Lend) ->
    case (Hs =:= nil orelse Hs =:= []) of
        true -> true;
        false ->
            H2 = al_car(Hs),
            E2 = maps:get(H2, Lend, nil),
            Ok = case (H1 =:= H2) of
                true -> true;
                false -> case (H1 < H2) of
                    true -> ((E1 < H2) orelse (E2 =< E1));
                    false -> ((E2 < H1) orelse (E1 =< E2))
                end
            end,
            case al_truthy(Ok) of
                true -> xa_be_wasm_scfg_cert_pair(H1, E1, al_cdr(Hs), Lend);
                false -> nil
            end
    end.

%% Certify all loop intervals in `hs` are properly nested.
% local
xa_be_wasm_scfg_cert_loops(Hs, AllHs, Lend) ->
    case (Hs =:= nil orelse Hs =:= []) of
        true -> true;
        false -> case al_truthy(xa_be_wasm_scfg_cert_pair(al_car(Hs), maps:get(al_car(Hs), Lend, nil), AllHs, Lend)) of
            true -> xa_be_wasm_scfg_cert_loops(al_cdr(Hs), AllHs, Lend);
            false -> nil
        end
    end.

%% Mark forward targets `j >= min-j` in `blks1` needing a structured `(block` label, skipping inlined diamond joins.
% local
xa_be_wasm_scfg_mark_vs(Vs, MinJ, SkipJ, M) ->
    case (Vs =:= nil orelse Vs =:= []) of
        true -> M;
        false ->
            V = al_car(Vs),
            xa_be_wasm_scfg_mark_vs(
                al_cdr(Vs),
                MinJ,
                SkipJ,
                case ((V >= MinJ) andalso (not (V =:= SkipJ))) of
                    true -> al_put(M, V, true);
                    false -> M
                end
            )
    end.

%% Collect all forward label targets across blocks `i..nr-1` of `blks1`.
% local
xa_be_wasm_scfg_need_lbls(Blks1, Succs1, Inlif, I, Nr, M) ->
    case (I >= Nr) of
        true -> M;
        false ->
            Tm = xa_air_blk_term(xa_air_v_blk_at(Blks1, I)),
            MinJ = case ((not (Tm =:= nil orelse Tm =:= [])) andalso (al_str(xa_air_term_op(Tm)) =:= "switch")) of
                true -> al_wrap((I + 1));
                false -> al_wrap((I + 2))
            end,
            Il = maps:get(I, Inlif, nil),
            SkipJ = case (Il =:= nil orelse Il =:= []) of
                true -> nil;
                false -> al_nth(1, Il)
            end,
            xa_be_wasm_scfg_need_lbls(
                Blks1,
                Succs1,
                Inlif,
                al_wrap((I + 1)),
                Nr,
                xa_be_wasm_scfg_mark_vs(maps:get(I, Succs1, nil), MinJ, SkipJ, M)
            )
    end.

%% Build a set of block indices that are the closing end of any loop in `lend`.
% local
xa_be_wasm_scfg_end_set(Hs, Lend, M) ->
    case (Hs =:= nil orelse Hs =:= []) of
        true -> M;
        false -> xa_be_wasm_scfg_end_set(al_cdr(Hs), Lend, al_put(M, maps:get(al_car(Hs), Lend, nil), true))
    end.

%% True when `mid`'s terminator can be emitted cleanly inline inside `(if 64 ... end)` falling through to `join`.
% local
xa_be_wasm_scfg_inlif_tm_ok_p(Tm, Bidx1, Mid, Join) ->
    case (Tm =:= nil orelse Tm =:= []) of
        true -> nil;
        false ->
            Op = al_str(xa_air_term_op(Tm)),
            Args = xa_air_term_args(Tm),
            case ((Op =:= "trap") orelse (Op =:= "ret") orelse (Op =:= "unreachable")) of
                true -> true;
                false -> case (Op =:= "jump") of
                    true -> (maps:get(xa_air_v_op_arg1(al_car(Args)), Bidx1, nil) =:= Join);
                    false -> case (Op =:= "br") of
                        true -> Bt = al_nth(1, Args),
                        Bf = al_nth(2, Args),
                        Ti = maps:get(xa_air_v_op_arg1(Bt), Bidx1, nil),
                        Fi = maps:get(xa_air_v_op_arg1(Bf), Bidx1, nil),
                        (((Ti =:= Join) andalso
                                (not (Fi =:= Join)) andalso
                                (not (Fi =:= Mid)) andalso
                                al_null(xa_air_v_op_arg2(Bf))) orelse
                            ((Fi =:= Join) andalso
                                (not (Ti =:= Join)) andalso
                                (not (Ti =:= Mid)) andalso
                                al_null(xa_air_v_op_arg2(Bt))));
                        false -> nil
                    end
                end
            end
    end.

%% Detect 1-block acyclic `if` diamonds `(bi, mid=bi+1, join=bi+2)` eligible for inline `(if 64 ... end)` emission.
% local
xa_be_wasm_scfg_inlif_scan(Blks1, Bidx1, Preds1, Lend, Ends, I, Nr, Inlif, Skip) ->
    case (al_wrap((I + 2)) >= Nr) of
        true -> al_cons(Inlif, Skip);
        false -> case (not al_null(maps:get(I, Skip, nil))) of
            true -> xa_be_wasm_scfg_inlif_scan(Blks1, Bidx1, Preds1, Lend, Ends, al_wrap((I + 1)), Nr, Inlif, Skip);
            false -> Bi = I,
            Mid = al_wrap((I + 1)),
            Join = al_wrap((I + 2)),
            Tm = xa_air_blk_term(xa_air_v_blk_at(Blks1, Bi)),
            Ok0 = case (not (Tm =:= nil orelse Tm =:= [])) of
                true ->
                    case (al_str(xa_air_term_op(Tm)) =:= "br") of
                        true ->
                            case (maps:get(Mid, Preds1, nil) =:= [Bi]) of
                                true ->
                                    case al_null(xa_air_blk_params(xa_air_v_blk_at(Blks1, Mid))) of
                                        true ->
                                            case al_null(maps:get(Mid, Lend, nil)) of
                                                true ->
                                                    case al_null(maps:get(Join, Lend, nil)) of
                                                        true ->
                                                            case al_null(maps:get(Bi, Ends, nil)) of
                                                                true ->
                                                                    case al_null(maps:get(Mid, Ends, nil)) of
                                                                        true ->
                                                                            xa_be_wasm_scfg_inlif_tm_ok_p(xa_air_blk_term(xa_air_v_blk_at(Blks1, Mid)), Bidx1, Mid, Join);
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
            case (not al_truthy(Ok0)) of
                true -> xa_be_wasm_scfg_inlif_scan(Blks1, Bidx1, Preds1, Lend, Ends, al_wrap((I + 1)), Nr, Inlif, Skip);
                false ->
                    Args = xa_air_term_args(Tm),
                    Bt = al_nth(1, Args),
                    Bf = al_nth(2, Args),
                    Ti = maps:get(xa_air_v_op_arg1(Bt), Bidx1, nil),
                    Fi = maps:get(xa_air_v_op_arg1(Bf), Bidx1, nil),
                    Case1 = ((Ti =:= Join) andalso (Fi =:= Mid) andalso al_null(xa_air_v_op_arg2(Bf))),
                    Case2 = ((Fi =:= Join) andalso (Ti =:= Mid) andalso al_null(xa_air_v_op_arg2(Bt))),
                    case (al_truthy(Case1) orelse al_truthy(Case2)) of
                        true ->
                            Ej = case al_truthy(Case1) of
                                true -> Bt;
                                false -> Bf
                            end,
                            InvP = Case1,
                            xa_be_wasm_scfg_inlif_scan(
                                Blks1,
                                Bidx1,
                                Preds1,
                                Lend,
                                Ends,
                                al_wrap((I + 2)),
                                Nr,
                                al_put(Inlif, Bi, [Mid, Join, Ej, InvP]),
                                al_put(Skip, Mid, true)
                            );
                        false -> xa_be_wasm_scfg_inlif_scan(Blks1, Bidx1, Preds1, Lend, Ends, al_wrap((I + 1)), Nr, Inlif, Skip)
                    end
            end
        end
    end.

%% Build `(cons inlif inlif-skip)` map of inlineable 1-block acyclic `if` diamonds for `blks1`.
% local
xa_be_wasm_scfg_inlif_plan(Blks1, Bidx1, Succs1, Lend, Nr) ->
    Preds1 = xa_be_wasm_scfg_preds_from_succs(0, Nr, Succs1, #{}),
    Ends = xa_be_wasm_scfg_end_set(maps:keys(Lend), Lend, #{}),
    xa_be_wasm_scfg_inlif_scan(Blks1, Bidx1, Preds1, Lend, Ends, 0, Nr, #{}, #{}).

%% Build predecessor map `preds[v]` from successor map `succs[i]` across `i..nr-1`.
% local
xa_be_wasm_scfg_preds_from_succs(I, Nr, Succs, Preds) ->
    case (I >= Nr) of
        true -> Preds;
        false ->
            xa_be_wasm_scfg_preds_from_succs(
                al_wrap((I + 1)),
                Nr,
                Succs,
                xa_be_wasm_scfg_add_preds(I, maps:get(I, Succs, nil), Preds)
            )
    end.

%% Emit the terminator of an inlined `mid` block inside `(if 64 ... end)` at nesting offset `d = 1`, falling out to `join`.
% local
xa_be_wasm_scfg_emit_mid_term(Tm, Mid, Join, Fx, Mc, Acc) ->
    Op = al_str(xa_air_term_op(Tm)),
    Args = xa_air_term_args(Tm),
    case (Op =:= "jump") of
        true -> xa_be_wasm_edge_copy(al_car(Args), Join, Fx, Mc, Acc);
        false -> case (Op =:= "br") of
            true -> C0 = al_nth(0, Args),
            Bt = al_nth(1, Args),
            Bf = al_nth(2, Args),
            Ti = xa_be_wasm_edge_idx(Bt, Fx),
            Other = case (Ti =:= Join) of
                true -> Bf;
                false -> Bt
            end,
            Jedge = case (Ti =:= Join) of
                true -> Bt;
                false -> Bf
            end,
            R0 = xa_be_wasm_push_br_cond(C0, (Ti =:= Join), Fx, Mc, Acc),
            A1 = xa_be_wasm_brif(Other, Mid, 1, Fx, al_car(R0)),
            xa_be_wasm_edge_copy(Jedge, Join, Fx, al_cdr(R0), A1);
            false -> xa_be_wasm_lower_term(Tm, Mid, Fx, Mc, Acc)
        end
    end.

%% Emit block `bi` together with its inlined single-pred `mid = bi + 1` diamond inside `(if 64 ... end)`.
% local
xa_be_wasm_scfg_emit_inlif(Blks, Bi, Il, Fx, Mc, Acc) ->
    Mid = al_nth(0, Il),
    Join = al_nth(1, Il),
    Ej = al_nth(2, Il),
    InvP = al_nth(3, Il),
    B0 = xa_air_v_blk_at(Blks, Bi),
    I0 = xa_air_blk_insts(B0),
    R0 = xa_be_wasm_emit_insts(I0, 0, xa_air_v_ninsts(I0), Bi, Fx, Mc, Acc),
    R1 = xa_be_wasm_edge_copy(Ej, Join, Fx, al_cdr(R0), al_car(R0)),
    C0 = al_nth(0, xa_air_term_args(xa_air_blk_term(B0))),
    R2 = xa_be_wasm_push_br_cond(C0, InvP, Fx, al_cdr(R1), al_car(R1)),
    Bm = xa_air_v_blk_at(Blks, Mid),
    Im = xa_air_blk_insts(Bm),
    R3 = xa_be_wasm_emit_insts(
        Im,
        0,
        xa_air_v_ninsts(Im),
        Mid,
        al_put(Fx, "cur-bi", Mid),
        al_cdr(R2),
        xa_obj_wasm_if(64, al_car(R2))
    ),
    R4 = xa_be_wasm_scfg_emit_mid_term(
        xa_air_blk_term(Bm),
        Mid,
        Join,
        al_put(Fx, "cur-bi", Mid),
        al_cdr(R3),
        al_car(R3)
    ),
    al_cons(xa_obj_wasm_end(al_car(R4)), al_cdr(R4)).

%% Find largest loop header `h < t` with `t <= lend[h]`, or `-1` if `t` belongs to root scope.
% local
xa_be_wasm_scfg_owner(T0, Hs, Lend, Best) ->
    case (Hs =:= nil orelse Hs =:= []) of
        true -> Best;
        false ->
            H = al_car(Hs),
            E = maps:get(H, Lend, nil),
            xa_be_wasm_scfg_owner(
                T0,
                al_cdr(Hs),
                Lend,
                case ((H < T0) andalso (T0 =< E) andalso (H > Best)) of
                    true -> H;
                    false -> Best
                end
            )
    end.

%% Insert integer `x` into descending-sorted list `xs`.
% local
xa_be_wasm_scfg_ins_desc(X, Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> xa_be_wasm_scfg_push_rev(Acc, [X]);
        false -> case (X > al_car(Xs)) of
            true -> xa_be_wasm_scfg_push_rev(Acc, al_cons(X, Xs));
            false -> xa_be_wasm_scfg_ins_desc(X, al_cdr(Xs), al_cons(al_car(Xs), Acc))
        end
    end.

%% Group forward target blocks `ts` into `scope-targets[owner]`, sorted descending (largest opened outermost).
% local
xa_be_wasm_scfg_scope_tgts(Ts, Hs, Lend, M) ->
    case (Ts =:= nil orelse Ts =:= []) of
        true -> M;
        false ->
            T0 = al_car(Ts),
            Ow = xa_be_wasm_scfg_owner(T0, Hs, Lend, -1),
            Cur = begin
                C = maps:get(Ow, M, nil),
                case (C =:= nil orelse C =:= []) of
                    true -> nil;
                    false -> C
                end
            end,
            xa_be_wasm_scfg_scope_tgts(
                al_cdr(Ts),
                Hs,
                Lend,
                al_put(M, Ow, xa_be_wasm_scfg_ins_desc(T0, Cur, nil))
            )
    end.

%% Mark all non-cold blocks inside any loop `[h, lend[h]]` into `m`.
% local
xa_be_wasm_scfg_in_loop_range(I, E, Blks1, M) ->
    case (I > E) of
        true -> M;
        false ->
            B = xa_air_v_blk_at(Blks1, I),
            xa_be_wasm_scfg_in_loop_range(
                al_wrap((I + 1)),
                E,
                Blks1,
                case al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(B), "cold")) of
                    true -> M;
                    false -> al_put(M, I, true)
                end
            )
    end.

%% Build set of non-cold loop blocks across all loop headers `hs`.
% local
xa_be_wasm_scfg_in_loops(Hs, Lend, Blks1, M) ->
    case (Hs =:= nil orelse Hs =:= []) of
        true -> M;
        false ->
            xa_be_wasm_scfg_in_loops(
                al_cdr(Hs),
                Lend,
                Blks1,
                xa_be_wasm_scfg_in_loop_range(al_car(Hs), maps:get(al_car(Hs), Lend, nil), Blks1, M)
            )
    end.

%% Plan reducible structured CFG for `blks`: returns `(list blks1 lend need-lbl scope-tgts in-loop-blks)` or `nil`.
xa_be_wasm_scfg_plan(Blks, Nb, HasHnd) ->
    case (al_truthy(HasHnd) orelse (Nb =< 0)) of
        true -> nil;
        false ->
            Bidx0 = xa_be_wasm_bidx_loop(Blks, 0, Nb, #{}),
            Succs0 = xa_be_wasm_scfg_succs(Blks, 0, Nb, Bidx0, #{}),
            Dr = xa_be_wasm_scfg_dfs([al_cons(enter, 0)], Succs0, #{}, #{}, nil, nil),
            Rpo = al_nth(0, Dr),
            Nr = xa_list_len(Rpo),
            Rpos = xa_be_wasm_scfg_rpo_pos(Rpo, 0, #{}),
            Rg = xa_be_wasm_scfg_rgraph(Rpo, 0, Rpos, Succs0, #{}, #{}),
            Idom = xa_be_wasm_scfg_idom_fix(Nr, al_cdr(Rg), al_put(#{}, 0, 0)),
            case (not al_truthy(xa_be_wasm_scfg_red_p(al_nth(2, Dr), Rpos, Idom))) of
                true -> nil;
                false ->
                    Sp = xa_be_wasm_scfg_split_edges(0, Nr, al_car(Rg), Idom, #{}, #{}, nil),
                    Loops = xa_be_wasm_scfg_build_loops(al_nth(2, Sp), al_cdr(Rg), #{}),
                    Hs = maps:keys(Loops),
                    Parents = xa_be_wasm_scfg_parents(0, Nr, Hs, Loops, #{}),
                    Cold = xa_be_wasm_scfg_cold_map(Rpo, 0, Blks, #{}),
                    Kr = xa_be_wasm_scfg_kahn(
                        [-1],
                        al_put(#{}, -1, [0]),
                        al_nth(1, Sp),
                        al_nth(0, Sp),
                        Loops,
                        Parents,
                        Cold,
                        0,
                        nil,
                        #{},
                        #{}
                    ),
                    Ord = al_nth(0, Kr),
                    case (not ((xa_list_len(Ord) =:= Nr) andalso
                        (is_list(Ord) andalso Ord =/= []) andalso
                        (al_car(Ord) =:= 0))) of
                        true -> nil;
                        false ->
                            Blks1 = xa_be_wasm_scfg_reorder_blks(Ord, xa_air_list_to_vec(Rpo), Blks, nil),
                            Lend = xa_be_wasm_scfg_remap_loops(Hs, al_nth(1, Kr), al_nth(2, Kr), #{}),
                            Bidx1 = xa_be_wasm_bidx_loop(Blks1, 0, Nr, #{}),
                            Succs1 = xa_be_wasm_scfg_succs(Blks1, 0, Nr, Bidx1, #{}),
                            Lhs = maps:keys(Lend),
                            case (al_truthy(xa_be_wasm_scfg_cert_edges(0, Nr, Succs1, Lend)) andalso
                                al_truthy(xa_be_wasm_scfg_cert_loops(Lhs, Lhs, Lend))) of
                                true ->
                                    Ilp = xa_be_wasm_scfg_inlif_plan(Blks1, Bidx1, Succs1, Lend, Nr),
                                    Nlbl = xa_be_wasm_scfg_need_lbls(Blks1, Succs1, al_car(Ilp), 0, Nr, #{}),
                                    Stgts = xa_be_wasm_scfg_scope_tgts(maps:keys(Nlbl), Lhs, Lend, #{}),
                                    Ilb = xa_be_wasm_scfg_in_loops(Lhs, Lend, Blks1, #{}),
                                    [Blks1, Lend, Nlbl, Stgts, Ilb, al_car(Ilp), al_cdr(Ilp)];
                                false -> nil
                            end
                    end
            end
    end.

%% Look up Wasm branch depth of `(cons kind target)` on label stack `lstack`, adding nesting offset `d`.
xa_be_wasm_scfg_depth(Kind, Target, D, Lstack) ->
    case (Lstack =:= nil orelse Lstack =:= []) of
        true -> error(("xa-be-wasm: missing structured label " ++ al_str(Target)));
        false -> case ((al_car(al_car(Lstack)) =:= Kind) andalso (al_cdr(al_car(Lstack)) =:= Target)) of
            true -> D;
            false -> xa_be_wasm_scfg_depth(Kind, Target, al_wrap((D + 1)), al_cdr(Lstack))
        end
    end.

%% Open `(block 64)` for each target in `ts` (already descending), pushing `(cons 'blk t)` onto `lstack`.
% local
xa_be_wasm_scfg_open_blks(Ts, Lstack, Acc) ->
    case (Ts =:= nil orelse Ts =:= []) of
        true -> al_cons(Lstack, Acc);
        false ->
            xa_be_wasm_scfg_open_blks(
                al_cdr(Ts),
                al_cons(al_cons(blk, al_car(Ts)), Lstack),
                xa_obj_wasm_block(64, Acc)
            )
    end.

%% Close any loops on top of `lstack` whose `lend` equals `bi`.
% local
xa_be_wasm_scfg_close_loops(Bi, Lend, Lstack, Acc) ->
    case ((is_list(Lstack) andalso Lstack =/= []) andalso
        (al_car(al_car(Lstack)) =:= loop) andalso
        (maps:get(al_cdr(al_car(Lstack)), Lend, nil) =:= Bi)) of
        true -> xa_be_wasm_scfg_close_loops(Bi, Lend, al_cdr(Lstack), xa_obj_wasm_end(Acc));
        false -> al_cons(Lstack, Acc)
    end.

%% Emit blocks `bi..nb-1` of a certified structured CFG, maintaining exact Wasm label stack `lstack`.
% local
xa_be_wasm_scfg_emit_blks(Blks, Bi, Nb, Lend, Nlbl, Stgts, Inlif, Iskip, Lstack, Fx, Mc, Acc) ->
    case (Bi >= Nb) of
        true -> case (Lstack =:= nil orelse Lstack =:= []) of
            true -> al_cons(Acc, Mc);
            false -> error("xa-be-wasm: unclosed structured CFG labels at end of function")
        end;
        false -> case (not al_null(maps:get(Bi, Iskip, nil))) of
            true -> xa_be_wasm_scfg_emit_blks(
                Blks,
                al_wrap((Bi + 1)),
                Nb,
                Lend,
                Nlbl,
                Stgts,
                Inlif,
                Iskip,
                Lstack,
                Fx,
                Mc,
                Acc
            );
            false -> CloseB = ((is_list(Lstack) andalso Lstack =/= []) andalso
                (al_car(al_car(Lstack)) =:= blk) andalso
                (al_cdr(al_car(Lstack)) =:= Bi)),
            _Chk = case ((not al_null(maps:get(Bi, Nlbl, nil))) andalso (not al_truthy(CloseB))) of
                true -> error("xa-be-wasm: misaligned structured block label");
                false -> true
            end,
            Ls1 = case al_truthy(CloseB) of
                true -> al_cdr(Lstack);
                false -> Lstack
            end,
            A1 = case al_truthy(CloseB) of
                true -> xa_obj_wasm_end(Acc);
                false -> Acc
            end,
            IsLp = (not al_null(maps:get(Bi, Lend, nil))),
            Ls2 = case al_truthy(IsLp) of
                true -> al_cons(al_cons(loop, Bi), Ls1);
                false -> Ls1
            end,
            A2 = case al_truthy(IsLp) of
                true -> xa_obj_wasm_loop(64, A1);
                false -> A1
            end,
            Opn = case al_truthy(IsLp) of
                true -> xa_be_wasm_scfg_open_blks(maps:get(Bi, Stgts, nil), Ls2, A2);
                false -> al_cons(Ls2, A2)
            end,
            Fx1 = al_put(al_put(Fx, "lstack", al_car(Opn)), "cur-bi", Bi),
            Il = maps:get(Bi, Inlif, nil),
            R = case (Il =:= nil orelse Il =:= []) of
                true -> xa_be_wasm_emit_blk(xa_air_v_blk_at(Blks, Bi), Bi, Fx1, Mc, al_cdr(Opn));
                false -> xa_be_wasm_scfg_emit_inlif(Blks, Bi, Il, Fx1, Mc, al_cdr(Opn))
            end,
            Cl = xa_be_wasm_scfg_close_loops(Bi, Lend, al_car(Opn), al_car(R)),
            xa_be_wasm_scfg_emit_blks(
                Blks,
                al_wrap((Bi + 1)),
                Nb,
                Lend,
                Nlbl,
                Stgts,
                Inlif,
                Iskip,
                al_car(Cl),
                Fx,
                al_cdr(R),
                al_cdr(Cl)
            )
        end
    end.

%% Emit a function body using its certified reducible structured CFG plan (zero `$tpc`, zero `br_table`).
xa_be_wasm_scfg_emit_body(Fn, Fx, Mc) ->
    Scfg = maps:get("scfg", Fx, nil),
    Blks = al_nth(0, Scfg),
    Lend = al_nth(1, Scfg),
    Nlbl = al_nth(2, Scfg),
    Stgts = al_nth(3, Scfg),
    Inlif = al_nth(5, Scfg),
    Iskip = al_nth(6, Scfg),
    A0 = xa_be_wasm_init_slot_params(
        Fn,
        Fx,
        xa_be_wasm_pro(Fx, Mc, xa_be_wasm_alloc_pro(xa_air_fn_name(Fn), Mc, nil))
    ),
    A0b = case al_truthy(maps:get("use-tlim8", Fx, nil)) of
        true -> xa_obj_wasm_local_set(maps:get("tlim8", Fx, nil), xa_obj_wasm_global_get(xa_be_wasm_g_lim(8), A0));
        false -> A0
    end,
    Opn = xa_be_wasm_scfg_open_blks(maps:get(-1, Stgts, nil), nil, A0b),
    R = xa_be_wasm_scfg_emit_blks(
        Blks,
        0,
        maps:get("nb", Fx, nil),
        Lend,
        Nlbl,
        Stgts,
        Inlif,
        Iskip,
        al_car(Opn),
        Fx,
        Mc,
        al_cdr(Opn)
    ),
    al_cons(xa_obj_wasm_unreachable(al_car(R)), al_cdr(R)).

%% AIR fixture testing 2-deep nested natural loops, phi-swap diamonds, and 2-entry irreducible CFG fallback.
% local
xa_be_wasm_scfg_fixture() ->
    [
        'air-module',
        wasmscfg,
        [
            func,
            nested2,
            [[n, i64], [m, i64]],
            '->',
            [i64],
            [attrs, [effects, 'div'], [caps]],
            [block, entry, [[n, i64], [m, i64]], [jump, [outer, [i, 0], [i, 0]]]],
            [
                block,
                outer,
                [[i, i64], [acc, i64]],
                ['=', [co, b1], ['l.lt', i, n]],
                [br, co, [inner, [i, 0], acc], [done, acc]]
            ],
            [block, inner, [[j, i64], [s, i64]], ['=', [ci, b1], ['l.lt', j, m]], [br, ci, step, next]],
            [
                block,
                step,
                nil,
                ['=', [p, i64], ['l.mul', i, j]],
                ['=', [s1, i64], ['l.add', s, p]],
                ['=', [j1, i64], ['l.add', j, [i, 1]]],
                [jump, [inner, j1, s1]]
            ],
            [block, next, nil, ['=', [i1, i64], ['l.add', i, [i, 1]]], [jump, [outer, i1, s]]],
            [block, done, [[r, i64]], [ret, r]]
        ],
        [
            func,
            irred,
            [[c, b1], [n, i64]],
            '->',
            [i64],
            [attrs, [effects, 'div'], [caps]],
            [block, entry, [[c, b1], [n, i64]], [br, c, [ba, n, [i, 1]], [bb, n, [i, 2]]]],
            [
                block,
                ba,
                [[ka, i64], [sa, i64]],
                ['=', [da, b1], ['l.le', ka, [i, 0]]],
                ['=', [ka1, i64], ['l.sub', ka, [i, 1]]],
                ['=', [sa1, i64], ['l.add', sa, [i, 10]]],
                [br, da, [exit, sa], [bb, ka1, sa1]]
            ],
            [
                block,
                bb,
                [[kb, i64], [sb, i64]],
                ['=', [db, b1], ['l.le', kb, [i, 0]]],
                ['=', [kb1, i64], ['l.sub', kb, [i, 1]]],
                ['=', [sb1, i64], ['l.add', sb, [i, 3]]],
                [br, db, [exit, sb], [ba, kb1, sb1]]
            ],
            [block, exit, [[r, i64]], [ret, r]]
        ],
        [
            func,
            phi_swap,
            [[n, i64], [a, i64], [b, i64]],
            '->',
            [i64],
            [attrs, [effects, 'div'], [caps]],
            [block, entry, [[n, i64], [a, i64], [b, i64]], [jump, [hdr, n, a, b]]],
            [
                block,
                hdr,
                [[k, i64], [x, i64], [y, i64]],
                ['=', [z, b1], ['l.le', k, [i, 0]]],
                [br, z, done, step]
            ],
            [
                block,
                step,
                nil,
                ['=', [k1, i64], ['l.sub', k, [i, 1]]],
                ['=', [ny, i64], ['l.add', x, y]],
                [jump, [hdr, k1, y, ny]]
            ],
            [block, done, nil, [ret, x]]
        ]
    ].

%% Lower one fixture function from `xa-be-wasm-scfg-fixture`, verifying expected structured-vs-fallback dispatch mode.
% local
xa_be_wasm_scfg_fixture_fn(Fn, TypeI, ExpectScfg) ->
    Mc = al_put(#{}, "nogc", #{}),
    Fx = xa_be_wasm_mk_fx(Fn, nil, nil, nil, Mc),
    HasScfg = (not al_null(maps:get("scfg", Fx, nil))),
    HasDisp = (not al_null(maps:get("dispatch-depths", Fx, nil))),
    _ = case ((HasScfg =:= ExpectScfg) andalso (HasDisp =:= (not al_truthy(ExpectScfg)))) of
        true -> true;
        false -> error(("scfg fixture mode mismatch for " ++ al_str(xa_air_fn_name(Fn))))
    end,
    R = xa_be_wasm_emit_body(Fn, Fx, Mc),
    Pv = xa_be_wasm_param_vts(xa_air_fn_params(Fn), nil),
    Pp = xa_obj_wasm_pp_body(
        lists:reverse(al_car(R)),
        xa_list_len(Pv),
        lists:reverse(maps:get("ltypes", Fx, nil)),
        [126],
        0
    ),
    [TypeI, al_nth(2, Pp), xa_obj_wasm_pp_fix(al_nth(0, Pp), #{}, al_nth(3, Pp), nil)].

%% Emit the structured-CFG + irreducible-fallback selftest Wasm module to the path passed after `--`.
% !caps: (!io !fs)
xa_be_wasm_scfg_selftest_cli() ->
    Av = xa_obj_cli_after_dd(sys_argv()),
    Parsed = xa_air_parse_mod(xa_be_wasm_scfg_fixture()),
    M = case al_truthy(xa_air_err_p(Parsed)) of
        true -> error(al_cdr(Parsed));
        false -> al_cdr(Parsed)
    end,
    Chk = xa_air_verify_mod_opts(M, true),
    Fs = case al_truthy(al_car(Chk)) of
        true -> xa_air_mod_funcs(M);
        false -> error(xa_air_drv_join_errs(al_nth(1, Chk), ""))
    end,
    Bytes = xa_obj_wasm_emit(
        [
            [types | [[[126, 126], [126]], [[127, 126], [126]], [[126, 126, 126], [126]]]],
            [funcs | [
                xa_be_wasm_scfg_fixture_fn(al_nth(0, Fs), 0, true),
                xa_be_wasm_scfg_fixture_fn(al_nth(1, Fs), 1, nil),
                xa_be_wasm_scfg_fixture_fn(al_nth(2, Fs), 2, true)
            ]],
            [memory | [1, 1]],
            al_cons(globals, xa_be_wasm_globals(61440, 0, 0, #{})),
            [exports | [["nested2", 0, 0], ["irred", 0, 1], ["phi_swap", 0, 2], ["memory", 2, 0]]]
        ]
    ),
    xa_obj_write_file(al_car(Av), Bytes),
    0.

%% True when instruction `ins` may grow linear memory (requiring `$tlim8` refresh when hoisted).
xa_be_wasm_may_grow_p(Ins, Ng) ->
    Op = al_str(xa_air_inst_op(Ins)),
    case al_truthy(xa_be_wasm_safepoint_p(Ins, Ng)) of
        true -> true;
        false -> case ((Op =:= "call.ext.raw") orelse
            (Op =:= "l.sys") orelse
            (Op =:= "l.store.wb") orelse
            (Op =:= "call") orelse
            (Op =:= "call.u") orelse
            (Op =:= "call.clo")) of
            true -> true;
            false -> case (Op =:= "call.rt") of
                true -> Nm = xa_air_v_callee_name(xa_air_inst_args(Ins)),
                (not ((Nm =:= "rt_w1d_vec_writable") orelse (Nm =:= "rt_w1d_in_nursery")));
                false -> nil
            end
        end
    end.

%% Key string for an indexed `l.loadx`/`l.storex` access `(base, idx, scale)` in `mchk` maps (NUL-separated).
% local
xa_be_wasm_mchk_xkey(Bnm, Inm, Sc) ->
    (al_str(Bnm) ++ (bytes_byte(0) ++ (al_str(Inm) ++ (bytes_byte(0) ++ al_str(Sc))))).

%% Extract `(list key const-off width is-load)` for a fixed-offset or indexed `l.load*`/`l.store*`, or `nil`.
% local
xa_be_wasm_mchk_access(Ins, Valtbl) ->
    Op = al_str(xa_air_inst_op(Ins)),
    case ((Op =:= "l.load") orelse
        (Op =:= "l.load.imm") orelse
        (Op =:= "l.load.acq") orelse
        (Op =:= "l.load.sc")) of
        true -> Args = xa_air_inst_args(Ins),
        Ty = xa_be_wasm_imm_type(Args),
        Rest = case (Ty =:= nil orelse Ty =:= []) of
            true -> Args;
            false -> al_cdr(Args)
        end,
        Bop = al_nth(0, Rest),
        Off = case al_pairp(al_cdr(Rest)) of
            true -> al_nth(1, Rest);
            false -> ['imm-i', 0]
        end,
        D = al_car(xa_air_inst_dsts(Ins)),
        Mty = case (Ty =:= nil orelse Ty =:= []) of
            true -> xa_be_wasm_tyname(xa_air_v_dst_type(D));
            false -> Ty
        end,
        case ((xa_air_v_op_tag(Bop) =:= var) andalso
            (xa_air_v_op_tag(Off) =:= 'imm-i') andalso
            (xa_air_v_op_arg1(Off) >= -2147483648) andalso
            (xa_air_v_op_arg1(Off) =< 2147483647)) of
            true -> [al_str(xa_air_v_op_arg1(Bop)), xa_air_v_op_arg1(Off), xa_be_wasm_mem_width(Mty), true];
            false -> nil
        end;
        false -> case ((Op =:= "l.store") orelse (Op =:= "l.store.rel") orelse (Op =:= "l.store.sc")) of
            true -> Args_1 = xa_air_inst_args(Ins),
            Ty_1 = xa_be_wasm_imm_type(Args_1),
            Rest_1 = case (Ty_1 =:= nil orelse Ty_1 =:= []) of
                true -> Args_1;
                false -> al_cdr(Args_1)
            end,
            Bop_1 = al_nth(0, Rest_1),
            Off_1 = al_nth(1, Rest_1),
            Vop = al_nth(2, Rest_1),
            Mty_1 = case (Ty_1 =:= nil orelse Ty_1 =:= []) of
                true -> xa_be_wasm_tyname(xa_air_v_op_type(Vop, Valtbl));
                false -> Ty_1
            end,
            case ((xa_air_v_op_tag(Bop_1) =:= var) andalso
                (xa_air_v_op_tag(Off_1) =:= 'imm-i') andalso
                (xa_air_v_op_arg1(Off_1) >= -2147483648) andalso
                (xa_air_v_op_arg1(Off_1) =< 2147483647)) of
                true -> [al_str(xa_air_v_op_arg1(Bop_1)), xa_air_v_op_arg1(Off_1), xa_be_wasm_mem_width(Mty_1), nil];
                false -> nil
            end;
            false -> case (Op =:= "l.loadx") of
                true -> Args_2 = xa_air_inst_args(Ins),
                Ty_2 = xa_be_wasm_imm_type(Args_2),
                Rest_2 = case (Ty_2 =:= nil orelse Ty_2 =:= []) of
                    true -> Args_2;
                    false -> al_cdr(Args_2)
                end,
                Bop_2 = al_nth(0, Rest_2),
                Iop = al_nth(1, Rest_2),
                Sop = al_nth(2, Rest_2),
                Off_2 = case (xa_list_len(Rest_2) >= 4) of
                    true -> al_nth(3, Rest_2);
                    false -> ['imm-i', 0]
                end,
                D_1 = al_car(xa_air_inst_dsts(Ins)),
                Mty_2 = case (Ty_2 =:= nil orelse Ty_2 =:= []) of
                    true -> xa_be_wasm_tyname(xa_air_v_dst_type(D_1));
                    false -> Ty_2
                end,
                case ((xa_air_v_op_tag(Bop_2) =:= var) andalso
                    (xa_air_v_op_tag(Iop) =:= var) andalso
                    (xa_air_v_op_tag(Sop) =:= 'imm-i') andalso
                    (xa_air_v_op_tag(Off_2) =:= 'imm-i') andalso
                    (xa_air_v_op_arg1(Off_2) >= -2147483648) andalso
                    (xa_air_v_op_arg1(Off_2) =< 2147483647)) of
                    true ->
                        [
                            xa_be_wasm_mchk_xkey(xa_air_v_op_arg1(Bop_2), xa_air_v_op_arg1(Iop), xa_air_v_op_arg1(Sop)),
                            xa_air_v_op_arg1(Off_2),
                            xa_be_wasm_mem_width(Mty_2),
                            nil
                        ];
                    false -> nil
                end;
                false -> case (Op =:= "l.storex") of
                    true -> Args_3 = xa_air_inst_args(Ins),
                    Ty_3 = xa_be_wasm_imm_type(Args_3),
                    Rest_3 = case (Ty_3 =:= nil orelse Ty_3 =:= []) of
                        true -> Args_3;
                        false -> al_cdr(Args_3)
                    end,
                    N = xa_list_len(Rest_3),
                    Bop_3 = al_nth(0, Rest_3),
                    Iop_1 = al_nth(1, Rest_3),
                    Sop_1 = al_nth(2, Rest_3),
                    Off_3 = case (N >= 5) of
                        true -> al_nth(3, Rest_3);
                        false -> ['imm-i', 0]
                    end,
                    Vop_1 = al_nth(al_wrap((N - 1)), Rest_3),
                    Mty_3 = case (Ty_3 =:= nil orelse Ty_3 =:= []) of
                        true -> xa_be_wasm_tyname(xa_air_v_op_type(Vop_1, Valtbl));
                        false -> Ty_3
                    end,
                    case ((xa_air_v_op_tag(Bop_3) =:= var) andalso
                        (xa_air_v_op_tag(Iop_1) =:= var) andalso
                        (xa_air_v_op_tag(Sop_1) =:= 'imm-i') andalso
                        (xa_air_v_op_tag(Off_3) =:= 'imm-i') andalso
                        (xa_air_v_op_arg1(Off_3) >= -2147483648) andalso
                        (xa_air_v_op_arg1(Off_3) =< 2147483647)) of
                        true ->
                            [
                                xa_be_wasm_mchk_xkey(xa_air_v_op_arg1(Bop_3), xa_air_v_op_arg1(Iop_1), xa_air_v_op_arg1(Sop_1)),
                                xa_air_v_op_arg1(Off_3),
                                xa_be_wasm_mem_width(Mty_3),
                                nil
                            ];
                        false -> nil
                    end;
                    false -> nil
                end
            end
        end
    end.

%% True when offset map `om` (`off -> width`) covers `[k, k + w)`.
% local
xa_be_wasm_mchk_covered_p(Ks, Om, K, W) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> nil;
        false ->
            K0 = al_car(Ks),
            W0 = maps:get(K0, Om, nil),
            case ((K0 =< K) andalso ((K + W) =< (K0 + W0))) of
                true -> true;
                false -> xa_be_wasm_mchk_covered_p(al_cdr(Ks), Om, K, W)
            end
    end.

%% Record proven checked span `[k, k + w)` for base `bnm` in check map `cm`.
% local
xa_be_wasm_mchk_add(Cm, Bnm, K, W) ->
    Om = begin
        V = maps:get(Bnm, Cm, nil),
        case (V =:= nil orelse V =:= []) of
            true -> #{};
            false -> V
        end
    end,
    Old = maps:get(K, Om, nil),
    al_put(Cm, Bnm, al_put(Om, K, case ((Old =:= nil orelse Old =:= []) orelse (W > Old)) of
    true -> W;
    false -> Old
end)).

%% Intersect two offset maps `om1` and `om2` (`off -> min(w1, w2)`).
% local
xa_be_wasm_mchk_inter_om(Ks, Om1, Om2, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Acc;
        false ->
            K = al_car(Ks),
            W1 = maps:get(K, Om1, nil),
            W2 = maps:get(K, Om2, nil),
            xa_be_wasm_mchk_inter_om(
                al_cdr(Ks),
                Om1,
                Om2,
                case (W2 =:= nil orelse W2 =:= []) of
                    true -> Acc;
                    false ->
                        al_put(Acc, K, case (W1 < W2) of
                    true -> W1;
                    false -> W2
                end)
                end
            )
    end.

%% Intersect two base-check maps `cm1` and `cm2`.
% local
xa_be_wasm_mchk_inter(Ks, Cm1, Cm2, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Acc;
        false ->
            B = al_car(Ks),
            Om2 = maps:get(B, Cm2, nil),
            case (Om2 =:= nil orelse Om2 =:= []) of
                true -> xa_be_wasm_mchk_inter(al_cdr(Ks), Cm1, Cm2, Acc);
                false ->
                    Om = xa_be_wasm_mchk_inter_om(maps:keys(maps:get(B, Cm1, nil)), maps:get(B, Cm1, nil), Om2, #{}),
                    xa_be_wasm_mchk_inter(
                        al_cdr(Ks),
                        Cm1,
                        Cm2,
                        case (al_len(Om) > 0) of
                            true -> al_put(Acc, B, Om);
                            false -> Acc
                        end
                    )
            end
    end.

%% Meet proven check maps across all strictly-preceding predecessors `ps` of block `bi`.
% local
xa_be_wasm_mchk_meet(Ps, Bi, Outs, Found, Cur) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true ->
            case al_truthy(Found) of
                true -> Cur;
                false -> #{}
            end;
        false ->
            P = al_car(Ps),
            case (P >= Bi) of
                true -> #{};
                false ->
                    Om = maps:get(P, Outs, nil),
                    case (Om =:= nil orelse Om =:= []) of
                        true -> #{};
                        false ->
                            xa_be_wasm_mchk_meet(
                                al_cdr(Ps),
                                Bi,
                                Outs,
                                true,
                                case (not al_truthy(Found)) of
                                    true -> Om;
                                    false -> xa_be_wasm_mchk_inter(maps:keys(Cur), Cur, Om, #{})
                                end
                            )
                    end
            end
    end.

%% True when `ins` is a pure, non-trapping, non-memory instruction safe to cross when coalescing loads on one base.
% local
xa_be_wasm_mchk_pure_p(Ins) ->
    Op = al_str(xa_air_inst_op(Ins)),
    xa_be_wasm_str_case(
        Op,
        (("h.const")("h.refine", "l.mov", "l.val.bits", "l.fix.word", "l.tag", "l.untag", "l.addr", "l.ptr.add", "l.i64.to.ptr", "l.ptr.to.i64", "l.add", "l.sub", "l.mul", "l.and", "l.or", "l.xor", "l.shl", "l.shr", "l.sar", "l.eq", "l.ne", "l.lt", "l.le", "l.gt", "l.ge", "l.ult", "l.ule", "l.ugt", "l.uge", "l.select", "l.zext", "l.sext", "l.trunc", "l.bitcast", "l.not", "l.neg", "l.clz", "l.ctz", "l.popcnt", "l.bswap", "l.fadd", "l.fsub", "l.fmul", "l.fdiv", "l.fcmp", "l.fmin", "l.fmax", "l.fsqrt", "l.cvt.i64.f64", "l.cvt.f64.i64", "l.cvt.f32.f64", "l.cvt.f64.f32", "l.tc.load", "l.cpu.has"))(true),
        else_(nil)
    ).

%% Look ahead across consecutive pure ops and loads on the same base `bnm` to compute coalescable `[lo, hi)`.
% local
xa_be_wasm_mchk_span_ahead(Insts, J, N, Bnm, Lo, Hi, Cnt, Valtbl) ->
    case (J >= N) of
        true ->
            case ((Cnt >= 2) andalso ((Hi - Lo) =< 4096)) of
                true -> al_cons(Lo, (Hi - Lo));
                false -> nil
            end;
        false ->
            Ins = xa_air_v_inst_at(Insts, J),
            Acc = xa_be_wasm_mchk_access(Ins, Valtbl),
            case ((not (Acc =:= nil orelse Acc =:= [])) andalso
                al_truthy(al_nth(3, Acc)) andalso
                (al_nth(0, Acc) =:= Bnm)) of
                true -> K = al_nth(1, Acc),
                E = (K + al_nth(2, Acc)),
                Nlo = case (K < Lo) of
                    true -> K;
                    false -> Lo
                end,
                Nhi = case (E > Hi) of
                    true -> E;
                    false -> Hi
                end,
                case ((Nhi - Nlo) =< 4096) of
                    true -> xa_be_wasm_mchk_span_ahead(Insts, al_wrap((J + 1)), N, Bnm, Nlo, Nhi, al_wrap((Cnt + 1)), Valtbl);
                    false -> case (Cnt >= 2) of
                        true -> al_cons(Lo, (Hi - Lo));
                        false -> nil
                    end
                end;
                false -> case al_truthy(xa_be_wasm_mchk_pure_p(Ins)) of
                    true -> xa_be_wasm_mchk_span_ahead(Insts, al_wrap((J + 1)), N, Bnm, Lo, Hi, Cnt, Valtbl);
                    false -> case ((Cnt >= 2) andalso ((Hi - Lo) =< 4096)) of
                        true -> al_cons(Lo, (Hi - Lo));
                        false -> nil
                    end
                end
            end
    end.

%% Scan instructions `ii..n-1` of block `bi` recording redundant checks (`skip`) and coalesced spans (`spans`).
% local
xa_be_wasm_mchk_insts(Insts, Ii, N, Bi, Cur, Skip, Spans, Ng, Valtbl) ->
    case (Ii >= N) of
        true -> [Cur, Skip, Spans];
        false ->
            Ins = xa_air_v_inst_at(Insts, Ii),
            case al_truthy(xa_be_wasm_safepoint_p(Ins, Ng)) of
                true -> xa_be_wasm_mchk_insts(Insts, al_wrap((Ii + 1)), N, Bi, #{}, Skip, Spans, Ng, Valtbl);
                false ->
                    Acc = xa_be_wasm_mchk_access(Ins, Valtbl),
                    case (Acc =:= nil orelse Acc =:= []) of
                        true -> xa_be_wasm_mchk_insts(Insts, al_wrap((Ii + 1)), N, Bi, Cur, Skip, Spans, Ng, Valtbl);
                        false ->
                            Bnm = al_nth(0, Acc),
                            K = al_nth(1, Acc),
                            W = al_nth(2, Acc),
                            IsLd = al_nth(3, Acc),
                            Om = maps:get(Bnm, Cur, nil),
                            Key = al_wrap((al_wrap((Bi * 4294967296)) + Ii)),
                            case ((not (Om =:= nil orelse Om =:= [])) andalso
                                al_truthy(xa_be_wasm_mchk_covered_p(maps:keys(Om), Om, K, W))) of
                                true ->
                                    xa_be_wasm_mchk_insts(
                                        Insts,
                                        al_wrap((Ii + 1)),
                                        N,
                                        Bi,
                                        Cur,
                                        al_put(Skip, Key, true),
                                        Spans,
                                        Ng,
                                        Valtbl
                                    );
                                false ->
                                    Sp = case al_truthy(IsLd) of
                                        true -> xa_be_wasm_mchk_span_ahead(Insts, al_wrap((Ii + 1)), N, Bnm, K, (K + W), 1, Valtbl);
                                        false -> nil
                                    end,
                                    case ((not (Sp =:= nil orelse Sp =:= [])) andalso (al_cdr(Sp) > W)) of
                                        true ->
                                            xa_be_wasm_mchk_insts(
                                                Insts,
                                                al_wrap((Ii + 1)),
                                                N,
                                                Bi,
                                                xa_be_wasm_mchk_add(Cur, Bnm, al_car(Sp), al_cdr(Sp)),
                                                Skip,
                                                al_put(Spans, Key, Sp),
                                                Ng,
                                                Valtbl
                                            );
                                        false ->
                                            xa_be_wasm_mchk_insts(
                                                Insts,
                                                al_wrap((Ii + 1)),
                                                N,
                                                Bi,
                                                xa_be_wasm_mchk_add(Cur, Bnm, K, W),
                                                Skip,
                                                Spans,
                                                Ng,
                                                Valtbl
                                            )
                                    end
                            end
                    end
            end
    end.

%% Run forward bounds-check elimination and intra-block load-span coalescing across blocks `bi..nb-1`.
% local
xa_be_wasm_mchk_blks(Blks, Bi, Nb, Preds, Lend, Outs, Skip, Spans, Ng, Valtbl) ->
    case (Bi >= Nb) of
        true -> al_cons(Skip, Spans);
        false ->
            InM = case ((Bi =:= 0) orelse (not al_null(maps:get(Bi, Lend, nil)))) of
                true -> #{};
                false -> xa_be_wasm_mchk_meet(maps:get(Bi, Preds, nil), Bi, Outs, nil, #{})
            end,
            Insts = xa_air_blk_insts(xa_air_v_blk_at(Blks, Bi)),
            R = xa_be_wasm_mchk_insts(Insts, 0, xa_air_v_ninsts(Insts), Bi, InM, Skip, Spans, Ng, Valtbl),
            xa_be_wasm_mchk_blks(
                Blks,
                al_wrap((Bi + 1)),
                Nb,
                Preds,
                Lend,
                al_put(Outs, Bi, al_nth(0, R)),
                al_nth(1, R),
                al_nth(2, R),
                Ng,
                Valtbl
            )
    end.

%% Build `(cons skip-chk span-chk)` bounds-check plan for a function.
xa_be_wasm_mchk_plan(Blks, Infos, Nb, Scfg, Ng, Valtbl) ->
    Preds = xa_be_wasm_ssync_preds(Infos, 0, Nb, #{}),
    Lend = case (Scfg =:= nil orelse Scfg =:= []) of
        true -> #{};
        false -> al_nth(1, Scfg)
    end,
    xa_be_wasm_mchk_blks(Blks, 0, Nb, Preds, Lend, #{}, #{}, #{}, Ng, Valtbl).

%% True when the current block should emit inline biased bounds checks rather than outlined `__wasm_chk*`/`ld64` calls.
xa_be_wasm_inline_mem_p(Bi, Fx, Mc) ->
    case (not al_truthy(xa_be_wasm_o(Mc, "compact"))) of
        true ->
            case (not al_truthy(maps:get("rt-p", Fx, nil))) of
                true ->
                    begin
                        Ilb = maps:get("in-loop-blks", Fx, nil),
                        ((not (Ilb =:= nil orelse Ilb =:= [])) andalso (not al_null(maps:get(Bi, Ilb, nil))))
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Compare `addr - 4096` on the stack against the `nb`-byte limit, reading hoisted `$tlim8` when active.
xa_be_wasm_chk_limit_fx(Nb, Fx, Acc) ->
    case ((Nb =:= 8) andalso al_truthy(maps:get("use-tlim8", Fx, nil))) of
        true -> xa_obj_wasm_op(86, xa_obj_wasm_local_get(maps:get("tlim8", Fx, nil), Acc));
        false -> xa_be_wasm_chk_limit(Nb, xa_be_wasm_g_lim(Nb), Acc)
    end.

%% Inline biased address check using `$tlim8` when hoisted: leaves biased i32 (`addr - 4096` if `bias-p`, else `addr`).
xa_be_wasm_addr_inline(Base, Off, Nb, Fx, Mc, Acc) ->
    Ta = maps:get("ta", Fx, nil),
    case al_truthy(xa_be_wasm_bias_p(Off)) of
        true ->
            R0 = xa_be_wasm_op(Base, 126, nil, Fx, Mc, Acc),
            al_cons(begin
    _Th1 = al_car(R0),
    _Th2 = xa_obj_wasm_i64_const((xa_air_v_op_arg1(Off) - 4096), _Th1),
    _Th3 = xa_obj_wasm_op(124, _Th2),
    _Th4 = xa_obj_wasm_local_tee(Ta, _Th3),
    _Th5 = xa_be_wasm_chk_limit_fx(Nb, Fx, _Th4),
    _Th6 = xa_be_wasm_oob_br(_Th5),
    _Th7 = xa_obj_wasm_local_get(Ta, _Th6),
    xa_obj_wasm_op(167, _Th7)
end, al_cdr(R0));
        false ->
            R0_1 = xa_be_wasm_op(Base, 126, nil, Fx, Mc, Acc),
            R1 = case ((xa_air_v_op_tag(Off) =:= 'imm-i') andalso (xa_air_v_op_arg1(Off) == 0)) of
                true -> R0_1;
                false ->
                    Ro = xa_be_wasm_op(Off, 126, nil, Fx, al_cdr(R0_1), al_car(R0_1)),
                    al_cons(al_cons(124, al_car(Ro)), al_cdr(Ro))
            end,
            al_cons(begin
    _Th1_1 = al_car(R1),
    _Th2_1 = xa_obj_wasm_local_tee(Ta, _Th1_1),
    _Th3_1 = xa_obj_wasm_i64_const(4096, _Th2_1),
    _Th4_1 = xa_obj_wasm_op(125, _Th3_1),
    _Th5_1 = xa_be_wasm_chk_limit_fx(Nb, Fx, _Th4_1),
    _Th6_1 = xa_be_wasm_oob_br(_Th5_1),
    _Th7_1 = xa_obj_wasm_local_get(Ta, _Th6_1),
    xa_obj_wasm_op(167, _Th7_1)
end, al_cdr(R1))
    end.

%% Inline indexed address check (`base + idx*scale + off`) using `$tlim8` when hoisted and biased memarg offset.
xa_be_wasm_addrx_inline(Base, Idx, Scale, Off, Nb, Fx, Mc, Acc) ->
    Ta = maps:get("ta", Fx, nil),
    R0 = xa_be_wasm_op(Base, 126, nil, Fx, Mc, Acc),
    R1 = xa_be_wasm_op(Idx, 126, nil, Fx, al_cdr(R0), al_car(R0)),
    Sk = case (xa_air_v_op_tag(Scale) =:= 'imm-i') of
        true -> xa_air_v_op_arg1(Scale);
        false -> 0
    end,
    R2 = case (Sk == 1) of
        true -> R1;
        false -> case (Sk == 2) of
            true -> al_cons(al_cons(134, xa_obj_wasm_i64_const(1, al_car(R1))), al_cdr(R1));
            false -> case (Sk == 4) of
                true -> al_cons(al_cons(134, xa_obj_wasm_i64_const(2, al_car(R1))), al_cdr(R1));
                false -> case (Sk == 8) of
                    true -> al_cons(al_cons(134, xa_obj_wasm_i64_const(3, al_car(R1))), al_cdr(R1));
                    false -> Rs = xa_be_wasm_op(Scale, 126, nil, Fx, al_cdr(R1), al_car(R1)),
                    al_cons(al_cons(126, al_car(Rs)), al_cdr(Rs))
                end
            end
        end
    end,
    A2 = al_cons(124, al_car(R2)),
    case al_truthy(xa_be_wasm_bias_p(Off)) of
        true ->
            al_cons(begin
    _Th1 = A2,
    _Th2 = xa_obj_wasm_i64_const((xa_air_v_op_arg1(Off) - 4096), _Th1),
    _Th3 = xa_obj_wasm_op(124, _Th2),
    _Th4 = xa_obj_wasm_local_tee(Ta, _Th3),
    _Th5 = xa_be_wasm_chk_limit_fx(Nb, Fx, _Th4),
    _Th6 = xa_be_wasm_oob_br(_Th5),
    _Th7 = xa_obj_wasm_local_get(Ta, _Th6),
    xa_obj_wasm_op(167, _Th7)
end, al_cdr(R2));
        false ->
            R3 = case ((xa_air_v_op_tag(Off) =:= 'imm-i') andalso (xa_air_v_op_arg1(Off) == 0)) of
                true -> al_cons(A2, al_cdr(R2));
                false ->
                    Ro = xa_be_wasm_op(Off, 126, nil, Fx, al_cdr(R2), A2),
                    al_cons(al_cons(124, al_car(Ro)), al_cdr(Ro))
            end,
            al_cons(begin
    _Th1_1 = al_car(R3),
    _Th2_1 = xa_obj_wasm_local_tee(Ta, _Th1_1),
    _Th3_1 = xa_obj_wasm_i64_const(4096, _Th2_1),
    _Th4_1 = xa_obj_wasm_op(125, _Th3_1),
    _Th5_1 = xa_be_wasm_chk_limit_fx(Nb, Fx, _Th4_1),
    _Th6_1 = xa_be_wasm_oob_br(_Th5_1),
    _Th7_1 = xa_obj_wasm_local_get(Ta, _Th6_1),
    xa_obj_wasm_op(167, _Th7_1)
end, al_cdr(R3))
    end.

%% Push an already-proven-safe i32 address; when `0 <= k <= 4096`, `k` folds into the Wasm memarg offset (0 extra ops).
% local
xa_be_wasm_unchecked_addr(Base, K, Fx, Mc, Acc) ->
    R0 = xa_be_wasm_op(Base, 126, nil, Fx, Mc, Acc),
    A1 = xa_obj_wasm_op(167, al_car(R0)),
    al_cons(case ((K >= 0) andalso (K =< 4096)) of
    true -> A1;
    false -> xa_obj_wasm_op(106, xa_obj_wasm_i32_const(K, A1))
end, al_cdr(R0)).

%% Memarg offset paired with `xa-be-wasm-unchecked-addr` / `xa-be-wasm-unchecked-addrx`.
% local
xa_be_wasm_unchecked_moff(K) ->
    case ((K >= 0) andalso (K =< 4096)) of
        true -> K;
        false -> 0
    end.

%% Push an already-proven-safe i32 indexed address `(wrap(base) + wrap(idx)*scale)` (+ k when outside 0..4096).
% local
xa_be_wasm_unchecked_addrx(Base, Idx, Scale, K, Fx, Mc, Acc) ->
    R0 = xa_be_wasm_op(Base, 126, nil, Fx, Mc, Acc),
    A0 = xa_obj_wasm_op(167, al_car(R0)),
    R1 = xa_be_wasm_op(Idx, 126, nil, Fx, al_cdr(R0), A0),
    A1 = xa_obj_wasm_op(167, al_car(R1)),
    Sk = case (xa_air_v_op_tag(Scale) =:= 'imm-i') of
        true -> xa_air_v_op_arg1(Scale);
        false -> 0
    end,
    A2 = case (Sk == 1) of
        true -> A1;
        false -> case (Sk == 2) of
            true -> xa_obj_wasm_op(116, xa_obj_wasm_i32_const(1, A1));
            false -> case (Sk == 4) of
                true -> xa_obj_wasm_op(116, xa_obj_wasm_i32_const(2, A1));
                false -> case (Sk == 8) of
                    true -> xa_obj_wasm_op(116, xa_obj_wasm_i32_const(3, A1));
                    false -> xa_obj_wasm_op(108, xa_obj_wasm_i32_const(Sk, A1))
                end
            end
        end
    end,
    A3 = xa_obj_wasm_op(106, A2),
    al_cons(case ((K >= 0) andalso (K =< 4096)) of
    true -> A3;
    false -> xa_obj_wasm_op(106, xa_obj_wasm_i32_const(K, A3))
end, al_cdr(R1)).

%% Check coalesced span `[base + k-min, base + k-min + span)` once and return biased i32 `wrap(base + k-min - 4096)`.
% local
xa_be_wasm_span_addr(Base, KMin, Span, Fx, Mc, Acc) ->
    Ta = maps:get("ta", Fx, nil),
    R0 = xa_be_wasm_op(Base, 126, nil, Fx, Mc, Acc),
    A1 = begin
        _Th1 = al_car(R0),
        _Th2 = xa_obj_wasm_i64_const((KMin - 4096), _Th1),
        _Th3 = xa_obj_wasm_op(124, _Th2),
        _Th4 = xa_obj_wasm_local_tee(Ta, _Th3),
        _Th5 = xa_obj_wasm_global_get(xa_be_wasm_g_memlim(), _Th4),
        _Th6 = xa_be_wasm_chk_span(Span, _Th5),
        _Th7 = xa_be_wasm_oob_br(_Th6),
        _Th8 = xa_obj_wasm_local_get(Ta, _Th7),
        xa_obj_wasm_op(167, _Th8)
    end,
    al_cons(A1, al_cdr(R0)).

%% Optimized `l.load*` lowering: skips dominated redundant checks, coalesces same-base spans, inlines in hot loops.
xa_be_wasm_emit_load_opt(Ins, Bi, Ii, Fx, Mc, Acc) ->
    Args = xa_air_inst_args(Ins),
    Ty = xa_be_wasm_imm_type(Args),
    Rest = case (Ty =:= nil orelse Ty =:= []) of
        true -> Args;
        false -> al_cdr(Args)
    end,
    D = al_car(xa_air_inst_dsts(Ins)),
    Mty = case (Ty =:= nil orelse Ty =:= []) of
        true -> xa_be_wasm_tyname(xa_air_v_dst_type(D));
        false -> Ty
    end,
    Off = case al_pairp(al_cdr(Rest)) of
        true -> al_nth(1, Rest);
        false -> ['imm-i', 0]
    end,
    Key = al_wrap((al_wrap((Bi * 4294967296)) + Ii)),
    Skip = maps:get("mchk-skip", Fx, nil),
    Spans = maps:get("mchk-span", Fx, nil),
    case ((not (Skip =:= nil orelse Skip =:= [])) andalso (not al_null(maps:get(Key, Skip, nil)))) of
        true -> K = xa_air_v_op_arg1(Off),
        R = xa_be_wasm_unchecked_addr(al_nth(0, Rest), K, Fx, Mc, Acc),
        al_cons(xa_be_wasm_set(
    xa_air_v_dst_name(D),
    xa_be_wasm_mem_vt(Mty),
    Fx,
    xa_be_wasm_load_ty_o(Mty, xa_be_wasm_unchecked_moff(K), al_car(R))
), al_cdr(R));
        false -> case ((not (Spans =:= nil orelse Spans =:= [])) andalso (not al_null(maps:get(Key, Spans, nil)))) of
            true -> Sp = maps:get(Key, Spans, nil),
            R_1 = xa_be_wasm_span_addr(al_nth(0, Rest), al_car(Sp), al_cdr(Sp), Fx, Mc, Acc),
            Mo = (4096 + (xa_air_v_op_arg1(Off) - al_car(Sp))),
            al_cons(xa_be_wasm_set(
    xa_air_v_dst_name(D),
    xa_be_wasm_mem_vt(Mty),
    Fx,
    xa_be_wasm_load_ty_o(Mty, Mo, al_car(R_1))
), al_cdr(R_1));
            false -> case al_truthy(xa_be_wasm_inline_mem_p(Bi, Fx, Mc)) of
                true -> R_2 = xa_be_wasm_addr_inline(al_nth(0, Rest), Off, xa_be_wasm_mem_width(Mty), Fx, Mc, Acc),
                al_cons(xa_be_wasm_set(
    xa_air_v_dst_name(D),
    xa_be_wasm_mem_vt(Mty),
    Fx,
    xa_be_wasm_load_ty_o(Mty, xa_be_wasm_moff(Off), al_car(R_2))
), al_cdr(R_2));
                false -> xa_be_wasm_emit_load(Ins, Fx, Mc, Acc)
            end
        end
    end.

%% Optimized `l.store*` lowering: skips dominated redundant checks and inlines bounds checks in hot loops.
xa_be_wasm_emit_store_opt(Ins, Bi, Ii, Fx, Mc, Acc) ->
    Args = xa_air_inst_args(Ins),
    Ty = xa_be_wasm_imm_type(Args),
    Rest = case (Ty =:= nil orelse Ty =:= []) of
        true -> Args;
        false -> al_cdr(Args)
    end,
    Off = al_nth(1, Rest),
    Vop = al_nth(2, Rest),
    Mty = case (Ty =:= nil orelse Ty =:= []) of
        true -> xa_be_wasm_opty(Vop, Fx);
        false -> Ty
    end,
    Key = al_wrap((al_wrap((Bi * 4294967296)) + Ii)),
    Skip = maps:get("mchk-skip", Fx, nil),
    case ((not (Skip =:= nil orelse Skip =:= [])) andalso (not al_null(maps:get(Key, Skip, nil)))) of
        true -> K = xa_air_v_op_arg1(Off),
        R0 = xa_be_wasm_unchecked_addr(al_nth(0, Rest), K, Fx, Mc, Acc),
        R1 = xa_be_wasm_op(Vop, xa_be_wasm_mem_vt(Mty), nil, Fx, al_cdr(R0), al_car(R0)),
        al_cons(xa_be_wasm_store_ty_o(Mty, xa_be_wasm_unchecked_moff(K), al_car(R1)), al_cdr(R1));
        false -> case al_truthy(xa_be_wasm_inline_mem_p(Bi, Fx, Mc)) of
            true -> R0_1 = xa_be_wasm_addr_inline(al_nth(0, Rest), Off, xa_be_wasm_mem_width(Mty), Fx, Mc, Acc),
            R1_1 = xa_be_wasm_op(Vop, xa_be_wasm_mem_vt(Mty), nil, Fx, al_cdr(R0_1), al_car(R0_1)),
            al_cons(xa_be_wasm_store_ty_o(Mty, xa_be_wasm_moff(Off), al_car(R1_1)), al_cdr(R1_1));
            false -> xa_be_wasm_emit_store(Ins, Fx, Mc, Acc)
        end
    end.

%% Optimized `l.loadx` lowering: skips dominated redundant indexed checks and inlines checks in hot loops.
xa_be_wasm_emit_loadx_opt(Ins, Bi, Ii, Fx, Mc, Acc) ->
    Args = xa_air_inst_args(Ins),
    Ty = xa_be_wasm_imm_type(Args),
    Rest = case (Ty =:= nil orelse Ty =:= []) of
        true -> Args;
        false -> al_cdr(Args)
    end,
    D = al_car(xa_air_inst_dsts(Ins)),
    Mty = case (Ty =:= nil orelse Ty =:= []) of
        true -> xa_be_wasm_tyname(xa_air_v_dst_type(D));
        false -> Ty
    end,
    Off = case (xa_list_len(Rest) >= 4) of
        true -> al_nth(3, Rest);
        false -> ['imm-i', 0]
    end,
    Key = al_wrap((al_wrap((Bi * 4294967296)) + Ii)),
    Skip = maps:get("mchk-skip", Fx, nil),
    case ((not (Skip =:= nil orelse Skip =:= [])) andalso (not al_null(maps:get(Key, Skip, nil)))) of
        true -> K = xa_air_v_op_arg1(Off),
        R = xa_be_wasm_unchecked_addrx(al_nth(0, Rest), al_nth(1, Rest), al_nth(2, Rest), K, Fx, Mc, Acc),
        al_cons(xa_be_wasm_set(
    xa_air_v_dst_name(D),
    xa_be_wasm_mem_vt(Mty),
    Fx,
    xa_be_wasm_load_ty_o(Mty, xa_be_wasm_unchecked_moff(K), al_car(R))
), al_cdr(R));
        false -> case al_truthy(xa_be_wasm_inline_mem_p(Bi, Fx, Mc)) of
            true -> R_1 = xa_be_wasm_addrx_inline(
                al_nth(0, Rest),
                al_nth(1, Rest),
                al_nth(2, Rest),
                Off,
                xa_be_wasm_mem_width(Mty),
                Fx,
                Mc,
                Acc
            ),
            al_cons(xa_be_wasm_set(
    xa_air_v_dst_name(D),
    xa_be_wasm_mem_vt(Mty),
    Fx,
    xa_be_wasm_load_ty_o(Mty, xa_be_wasm_moff(Off), al_car(R_1))
), al_cdr(R_1));
            false -> xa_be_wasm_emit_loadx_diet(Ins, Fx, Mc, Acc)
        end
    end.

%% Optimized `l.storex` lowering: skips dominated redundant indexed checks and inlines checks in hot loops.
xa_be_wasm_emit_storex_opt(Ins, Bi, Ii, Fx, Mc, Acc) ->
    Args = xa_air_inst_args(Ins),
    Ty = xa_be_wasm_imm_type(Args),
    Rest = case (Ty =:= nil orelse Ty =:= []) of
        true -> Args;
        false -> al_cdr(Args)
    end,
    N = xa_list_len(Rest),
    Vop = al_nth(al_wrap((N - 1)), Rest),
    Off = case (N >= 5) of
        true -> al_nth(3, Rest);
        false -> ['imm-i', 0]
    end,
    Mty = case (Ty =:= nil orelse Ty =:= []) of
        true -> xa_be_wasm_opty(Vop, Fx);
        false -> Ty
    end,
    Key = al_wrap((al_wrap((Bi * 4294967296)) + Ii)),
    Skip = maps:get("mchk-skip", Fx, nil),
    case ((not (Skip =:= nil orelse Skip =:= [])) andalso (not al_null(maps:get(Key, Skip, nil)))) of
        true -> K = xa_air_v_op_arg1(Off),
        R0 = xa_be_wasm_unchecked_addrx(al_nth(0, Rest), al_nth(1, Rest), al_nth(2, Rest), K, Fx, Mc, Acc),
        R1 = xa_be_wasm_op(Vop, xa_be_wasm_mem_vt(Mty), nil, Fx, al_cdr(R0), al_car(R0)),
        al_cons(xa_be_wasm_store_ty_o(Mty, xa_be_wasm_unchecked_moff(K), al_car(R1)), al_cdr(R1));
        false -> case al_truthy(xa_be_wasm_inline_mem_p(Bi, Fx, Mc)) of
            true -> R0_1 = xa_be_wasm_addrx_inline(
                al_nth(0, Rest),
                al_nth(1, Rest),
                al_nth(2, Rest),
                Off,
                xa_be_wasm_mem_width(Mty),
                Fx,
                Mc,
                Acc
            ),
            R1_1 = xa_be_wasm_op(Vop, xa_be_wasm_mem_vt(Mty), nil, Fx, al_cdr(R0_1), al_car(R0_1)),
            al_cons(xa_be_wasm_store_ty_o(Mty, xa_be_wasm_moff(Off), al_car(R1_1)), al_cdr(R1_1));
            false -> xa_be_wasm_emit_storex_diet(Ins, Fx, Mc, Acc)
        end
    end.

%% Inline Wasm32 fast path for `call.rt rt_w1d_vec_writable(obj)` and `rt_w1d_in_nursery(obj)` (zero call overhead).
%% Semantics match `src/xa_air_rt_w1_data.aln` exactly (with Wasm32 `tc[sandbox] == 0`); returns `(acc . mc)` or `nil`.
xa_be_wasm_emit_call_inline(Ins, Bi, Fx, Mc, Acc) ->
    Op = al_str(xa_air_inst_op(Ins)),
    Args = xa_air_inst_args(Ins),
    Nm = xa_air_v_callee_name(Args),
    Ds = xa_air_inst_dsts(Ins),
    VwP = (Nm =:= "rt_w1d_vec_writable"),
    InP = (Nm =:= "rt_w1d_in_nursery"),
    case ((Op =:= "call.rt") andalso
        (al_truthy(VwP) orelse al_truthy(InP)) andalso
        (xa_list_len(Args) =:= 2) andalso
        (is_list(Ds) andalso Ds =/= []) andalso
        al_null(al_cdr(Ds)) andalso
        (not al_truthy(xa_be_wasm_o(Mc, "compact"))) andalso
        (not al_truthy(maps:get("rt-p", Fx, nil)))) of
        true ->
            Ta = maps:get("ta", Fx, nil),
            Tb = maps:get("tb", Fx, nil),
            B0 = xa_be_wasm_tc_base(),
            Ns = (B0 + al_nth(0, xa_air_tc_slot_info("nursery-start"))),
            Ab = (B0 + al_nth(0, xa_air_tc_slot_info("arena-base"))),
            Ne = (B0 + al_nth(0, xa_air_tc_slot_info("nursery-end"))),
            Ad = (B0 + al_nth(0, xa_air_tc_slot_info("arena-depth"))),
            Os = (B0 + al_nth(0, xa_air_tc_slot_info("old-start"))),
            Ob = (B0 + al_nth(0, xa_air_tc_slot_info("old-bump"))),
            R0 = xa_be_wasm_op(al_nth(1, Args), 126, nil, Fx, Mc, Acc),
            ANur = xa_be_wasm_asm(
                al_car(R0),
                ltee(Ta),
                i32(Ns),
                mem(41, 3, 0),
                Op(90),
                lget(Ta),
                i32(Ab),
                mem(41, 3, 0),
                ltee(Tb),
                Op(90),
                Op(113),
                lget(Ta),
                i32(Ne),
                mem(41, 3, 0),
                Op(84),
                Op(113)
            ),
            ARes = case al_truthy(InP) of
                true -> xa_obj_wasm_op(173, ANur);
                false ->
                    xa_be_wasm_asm(
                        ANur,
                        nil,
                        i64(1),
                        else_(),
                        lget(Tb),
                        i32(Ad),
                        mem(41, 3, 0),
                        Op(132),
                        Op(80),
                        lget(Ta),
                        i32(Os),
                        mem(41, 3, 0),
                        Op(90),
                        Op(113),
                        lget(Ta),
                        i32(Ob),
                        mem(41, 3, 0),
                        Op(84),
                        Op(113),
                        Op(173),
                        end_()
                    )
            end,
            al_cons(xa_be_wasm_set(xa_air_v_dst_name(al_car(Ds)), 126, Fx, ARes), al_cdr(R0));
        false -> nil
    end.

%% Push `(cons (fx+ d 1) elem)` onto `stk` for each element of a quoted list spine `xs`.
% local
xa_be_wasm_q_need_list(Xs, D, Stk) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Stk;
        false -> xa_be_wasm_q_need_list(al_cdr(Xs), D, al_cons(al_cons(al_wrap((D + 1)), al_car(Xs)), Stk))
    end.

%% Push `(cons k elem)` for each element of a quoted vector `xs` from slot `k` upward.
% local
xa_be_wasm_q_need_vec(Xs, K, Stk) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Stk;
        false -> xa_be_wasm_q_need_vec(al_cdr(Xs), al_wrap((K + 1)), al_cons(al_cons(K, al_car(Xs)), Stk))
    end.

%% Push `(visit (d+1) elem)` + `(vset d i)` tasks for an in-place O(1)-slot quoted vector (`rev-elems` is reversed).
xa_be_wasm_q_vec_fill(RevElems, D, I, Rest) ->
    case (RevElems =:= nil orelse RevElems =:= []) of
        true -> Rest;
        false ->
            xa_be_wasm_q_vec_fill(
                al_cdr(RevElems),
                D,
                al_wrap((I - 1)),
                [[visit, al_wrap((D + 1)), al_car(RevElems)] | al_cons([vset, D, I], Rest)]
            )
    end.

%% Fail closed at compile time if `nslots` startup shadow slots exceed usable Wasm32 shadow-stack capacity.
xa_be_wasm_q_check_cap(Nslots, Mc) ->
    Need = al_wrap((8 * al_wrap((Nslots + 2)))),
    Avail = al_wrap((al_wrap((xa_be_wasm_shadow_hi(Mc) - xa_be_wasm_shadow_soft())) - 16384)),
    case (Need > Avail) of
        true -> error(("unsupported on wasm32: quoted literal requires " ++ al_str(Nslots) ++ " startup shadow slots (exceeds shadow stack capacity)"));
        false -> true
    end.

%% Tail-recursive worklist computing peak startup shadow-slot count needed by `xa-be-wasm-q-work`.
% local
xa_be_wasm_q_need_loop(Stk, Mx) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Mx;
        false ->
            Top = al_car(Stk),
            D = al_car(Top),
            Qv = al_cdr(Top),
            Rem = al_cdr(Stk),
            Mx1 = case (al_wrap((D + 1)) > Mx) of
                true -> al_wrap((D + 1));
                false -> Mx
            end,
            case ((is_list(Qv) andalso Qv =/= []) andalso (al_car(Qv) =:= '__xa_vec_lit')) of
                true -> N = xa_list_len(al_cdr(Qv)),
                case (N >= 32) of
                    true ->
                        Mx2 = case (al_wrap((D + 2)) > Mx1) of
                            true -> al_wrap((D + 2));
                            false -> Mx1
                        end,
                        xa_be_wasm_q_need_loop(xa_be_wasm_q_need_list(al_cdr(Qv), D, Rem), Mx2);
                    false ->
                        Need = al_wrap((al_wrap((D + N)) + 1)),
                        Mx2_1 = case (Need > Mx1) of
                            true -> Need;
                            false -> Mx1
                        end,
                        xa_be_wasm_q_need_loop(xa_be_wasm_q_need_vec(al_cdr(Qv), al_wrap((D + 1)), Rem), Mx2_1)
                end;
                false -> case ((is_list(Qv) andalso Qv =/= []) andalso (al_car(Qv) =:= '__xa_map_lit')) of
                    true -> xa_be_wasm_q_need_loop(al_cons(al_cons(al_wrap((D + 1)), al_cdr(Qv)), Rem), Mx1);
                    false -> case (is_list(Qv) andalso Qv =/= []) of
                        true -> Sp = xa_qpair_split(Qv, nil),
                        xa_be_wasm_q_need_loop(
                            al_cons(al_cons(D, al_cdr(Sp)), xa_be_wasm_q_need_list(al_car(Sp), D, Rem)),
                            Mx1
                        );
                        false -> xa_be_wasm_q_need_loop(Rem, Mx1)
                    end
                end
            end
    end.

%% Compute exact startup shadow-slot count (minimum 16) needed across eager quotes `quos`.
xa_be_wasm_q_need_slots(Quos) ->
    xa_be_wasm_q_need_all(Quos, 16).

%% Accumulate peak shadow-slot count across quote entries `quos` into `mx`.
% local
xa_be_wasm_q_need_all(Quos, Mx) ->
    case (Quos =:= nil orelse Quos =:= []) of
        true -> Mx;
        false -> xa_be_wasm_q_need_all(al_cdr(Quos), xa_be_wasm_q_need_loop([al_cons(0, al_cdr(al_car(Quos)))], Mx))
    end.

%% Intern a Wasm32 static-quote source label into `st`, returning `(u32-word . st2)` with `(idx << 3) | tag`.
%% `st` is `#(mod src-map src-rev nsrc wide-map wide-rev nwide f64-map f64-rev nf64 hc-fast hc-slow bytes-rev ncells)`.
% local
xa_be_wasm_qs_src_word(Lbl, Tag, St) ->
    Hit = maps:get(Lbl, al_at(St, 1), nil),
    case (Hit =:= nil orelse Hit =:= []) of
        true ->
            Idx = al_at(St, 3),
            case (Idx >= 536870912) of
                true -> error("xa-be-wasm-qs: source table exceeds 29-bit index limit");
                false ->
                    St1 = al_put(al_put(al_put(St, 1, al_put(al_at(St, 1), Lbl, Idx)), 2, al_cons(Lbl, al_at(St, 2))), 3, al_wrap((Idx + 1))),
                    al_cons((al_wrap((Idx bsl 3)) bor Tag), St1)
            end;
        false -> al_cons((al_wrap((Hit bsl 3)) bor Tag), St)
    end.

%% Intern a wide 61-bit fixnum into a deduplicated 8-byte data slot `xqw_<i>` for Wasm32 static quotes.
% local
xa_be_wasm_qs_wide_word(X, St) ->
    Hit = maps:get(X, al_at(St, 4), nil),
    case (not (Hit =:= nil orelse Hit =:= [])) of
        true -> xa_be_wasm_qs_src_word(Hit, 2, St);
        false ->
            Wi = al_at(St, 6),
            Lbl = xa_obj_sym("xqw_", Wi, al_at(St, 0)),
            St1 = al_put(al_put(al_put(St, 4, al_put(al_at(St, 4), X, Lbl)), 5, al_cons(al_cons(Lbl, (X * 8)), al_at(St, 5))), 6, al_wrap((Wi + 1))),
            xa_be_wasm_qs_src_word(Lbl, 2, St1)
    end.

%% Intern a static boxed f64 `(4312, bits)` into `xbw_qsf64_<i>`, returning tag-5 source word `(word . st2)`.
% local
xa_be_wasm_qs_f64_word(X, St) ->
    Bits = xa_be_a64_f64_to_bits(X),
    Hit = maps:get(Bits, al_at(St, 7), nil),
    case (not (Hit =:= nil orelse Hit =:= [])) of
        true -> xa_be_wasm_qs_src_word(Hit, 5, St);
        false ->
            Fi = al_at(St, 9),
            Lbl = xa_obj_sym("xbw_qsf64_", Fi, al_at(St, 0)),
            St1 = al_put(al_put(al_put(St, 7, al_put(al_at(St, 7), Bits, Lbl)), 8, al_cons(al_cons(Lbl, Bits), al_at(St, 8))), 9, al_wrap((Fi + 1))),
            xa_be_wasm_qs_src_word(Lbl, 5, St1)
    end.

%% Encode one non-pair atom into a 32-bit Wasm32 DAG field word (`0..2^32-1`), returning `(word . st2)`.
% local
xa_be_wasm_qs_enc_atom(X, St) ->
    case (X =:= nil orelse X =:= []) of
        true -> al_cons(7, St);
        false -> case is_float(X) of
            true -> xa_be_wasm_qs_f64_word(X, St);
            false -> case is_number(X) of
                true -> case ((X >= -268435456) andalso (X =< 268435455)) of
                    true -> W0 = al_wrap((X * 8)),
                    al_cons(case (W0 < 0) of
    true -> (W0 + 4294967296);
    false -> W0
end, St);
                    false -> case al_truthy(xa_be_a64_fixnum_fits(X)) of
                        true -> xa_be_wasm_qs_wide_word(X, St);
                        false -> Pr = xa_cmod_intern_big(al_str(X), al_at(St, 0)),
                        xa_be_wasm_qs_src_word(xa_obj_sym("xbig_", al_car(Pr), al_cdr(Pr)), 2, al_put(St, 0, al_cdr(Pr)))
                    end
                end;
                false -> case is_list(X) of
                    true -> case (al_len(X) =:= 0) of
                        true -> xa_be_wasm_qs_src_word("rt_val_empty_str", 2, St);
                        false ->
                            Pr_1 = xa_cmod_intern_str(X, al_at(St, 0)),
                            xa_be_wasm_qs_src_word(
                                xa_obj_sym("xstr_", al_car(Pr_1), al_cdr(Pr_1)),
                                4,
                                al_put(St, 0, al_cdr(Pr_1))
                            )
                    end;
                    false -> Low = string:lowercase(al_str(X)),
                    case (Low =:= "t") of
                        true -> xa_be_wasm_qs_src_word("rt_val_t", 2, St);
                        false ->
                            Pr_2 = xa_cmod_intern_sym(Low, al_at(St, 0)),
                            xa_be_wasm_qs_src_word(
                                xa_obj_sym("xsym_", al_car(Pr_2), al_cdr(Pr_2)),
                                2,
                                al_put(St, 0, al_cdr(Pr_2))
                            )
                    end
                end
            end
        end
    end.

%% Append packed 8-byte little-endian `[car-w LE32][cdr-w LE32]` onto reversed chunk list `acc`.
% local
xa_be_wasm_qs_push_cell(CarW, CdrW, Acc) ->
    case (CdrW < 268435456) of
        true -> al_cons(bytes_u64((CarW bor al_wrap((CdrW bsl 32)))), Acc);
        false -> [bytes_u32(CdrW) | al_cons(bytes_u32(CarW), Acc)]
    end.

%% Hash-cons one pair `(car-w, cdr-w)` into the Wasm32 global DAG in `st`, returning `(cell-field-word . st2)`.
% local
xa_be_wasm_qs_intern_pair(CarW, CdrW, St) ->
    FastP = ((CarW < 1073741824) andalso (CdrW < 1073741824)),
    K = case al_truthy(FastP) of
        true -> (al_wrap((CarW bsl 30)) bor CdrW);
        false -> ((CarW * 4294967296) + CdrW)
    end,
    Slot = case al_truthy(FastP) of
        true -> 10;
        false -> 11
    end,
    Tbl = al_at(St, Slot),
    Hit = maps:get(K, Tbl, nil),
    case (not (Hit =:= nil orelse Hit =:= [])) of
        true -> al_cons((al_wrap((Hit bsl 3)) bor 1), St);
        false ->
            Idx = al_at(St, 13),
            case (Idx >= 536870912) of
                true -> error("xa-be-wasm-qs: static DAG exceeds 29-bit cell limit");
                false ->
                    B1 = xa_be_wasm_qs_push_cell(CarW, CdrW, al_at(St, 12)),
                    St1 = al_put(al_put(al_put(St, Slot, al_put(Tbl, K, Idx)), 12, B1), 13, al_wrap((Idx + 1))),
                    al_cons((al_wrap((Idx bsl 3)) bor 1), St1)
            end
    end.

%% Bottom-up iterative postorder hash-consing of one static quote into the Wasm32 DAG; returns `(root-idx . st2)`.
% local
xa_be_wasm_qs_hc_loop(Stk, WStk, St) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> al_cons((al_car(WStk) bsr 3), St);
        false ->
            Top = al_car(Stk),
            Rem = al_cdr(Stk),
            case (al_car(Top) =:= 0) of
                true ->
                    X = al_cdr(Top),
                    case (is_list(X) andalso X =/= []) of
                        true ->
                            xa_be_wasm_qs_hc_loop(
                                [al_cons(0, al_car(X)) | [al_cons(0, al_cdr(X)) | al_cons([1], Rem)]],
                                WStk,
                                St
                            );
                        false ->
                            R = xa_be_wasm_qs_enc_atom(X, St),
                            xa_be_wasm_qs_hc_loop(Rem, al_cons(al_car(R), WStk), al_cdr(R))
                    end;
                false ->
                    CdrW = al_car(WStk),
                    CarW = al_car(al_cdr(WStk)),
                    R_1 = xa_be_wasm_qs_intern_pair(CarW, CdrW, St),
                    xa_be_wasm_qs_hc_loop(Rem, al_cons(al_car(R_1), al_cdr(al_cdr(WStk))), al_cdr(R_1))
            end
    end.

%% Hash-cons every static quote of `sq` into one shared Wasm32 DAG; returns `(cons roots-fwd st)`.
% local
xa_be_wasm_qs_images_loop(Sq, RootsRev, St) ->
    case (Sq =:= nil orelse Sq =:= []) of
        true -> al_cons(lists:reverse(RootsRev), St);
        false ->
            Ent = al_car(Sq),
            R = xa_be_wasm_qs_hc_loop([al_cons(0, al_cdr(Ent))], nil, St),
            xa_be_wasm_qs_images_loop(al_cdr(Sq), al_cons(al_cons(al_car(Ent), al_car(R)), RootsRev), al_cdr(R))
    end.

%% Prepend wide-fixnum 8-byte slots onto reversed data accumulator `acc`.
% local
xa_be_wasm_qs_wide_items(Ws, Acc) ->
    case (Ws =:= nil orelse Ws =:= []) of
        true -> Acc;
        false ->
            W = al_car(Ws),
            xa_be_wasm_qs_wide_items(
                al_cdr(Ws),
                [[48, xa_qs_word_bytes(al_cdr(W))] | al_cons([0, al_car(W)], Acc)]
            )
    end.

%% Prepend static boxed f64 `(4312, bits)` records onto reversed data accumulator `acc`.
% local
xa_be_wasm_qs_f64_items(Fs, Acc) ->
    case (Fs =:= nil orelse Fs =:= []) of
        true -> Acc;
        false ->
            F = al_car(Fs),
            xa_be_wasm_qs_f64_items(
                al_cdr(Fs),
                [[46, al_cdr(F)] | [[46, 4312] | [[0, al_car(F)] | al_cons([50], Acc)]]]
            )
    end.

%% Prepend `(root-byte-off+1, &xq_<qid>)` quad pairs onto reversed data accumulator `acc`.
% local
xa_be_wasm_qs_root_items(Roots, Mod, Acc) ->
    case (Roots =:= nil orelse Roots =:= []) of
        true -> Acc;
        false ->
            R = al_car(Roots),
            xa_be_wasm_qs_root_items(
                al_cdr(Roots),
                Mod,
                [[47, xa_obj_sym("xq_", al_car(R), Mod)] | al_cons([46, al_wrap((al_wrap((al_cdr(R) * 24)) + 1))], Acc)]
            )
    end.

%% Build Wasm32 static-quote DAG plan for live quotes `lquos`.
%% Returns `(list equos qs-bss-rev qs-data-rev ncells nroots mc2)` (`ncells = 0` when no quotes qualify).
xa_be_wasm_qs_build(Lquos, Mc) ->
    Sq = xa_qs_static_quos(Lquos, nil),
    case (Sq =:= nil orelse Sq =:= []) of
        true -> [Lquos, nil, nil, 0, 0, Mc];
        false ->
            Sqm = xa_be_wasm_qs_qid_map(Sq, #{}),
            Equos = xa_qs_eager_quos(Lquos, Sqm, nil),
            St0 = al_vec([maps:get("cmod", Mc, nil), #{}, nil, 0, #{}, nil, 0, #{}, nil, 0, #{}, #{}, nil, 0]),
            Res = xa_be_wasm_qs_images_loop(Sq, nil, St0),
            Roots = al_car(Res),
            St = al_cdr(Res),
            Mod = al_at(St, 0),
            Ncells = al_at(St, 13),
            Nroots = xa_list_len(Roots),
            BssBytes = (al_wrap((al_wrap((Ncells * 24)) + 15)) band -16),
            Packed = bytes_concat(lists:reverse(al_at(St, 12))),
            Qbss = [[49, BssBytes], [0, "xa_qs_cells"], [51]],
            Qdata = begin
                _Th1 = [[50]],
                _Th2 = xa_be_wasm_qs_wide_items(lists:reverse(al_at(St, 5)), _Th1),
                _Th3 = xa_be_wasm_qs_f64_items(lists:reverse(al_at(St, 8)), _Th2),
                _Th4 = al_cons([50], _Th3),
                _Th5 = al_cons([0, "xa_qs_src"], _Th4),
                _Th6 = xa_qs_src_items(lists:reverse(al_at(St, 2)), _Th5),
                _Th7 = al_cons([0, "xa_qs_roots"], _Th6),
                _Th8 = xa_be_wasm_qs_root_items(Roots, Mod, _Th7),
                _Th9 = al_cons([0, "xqp_all"], _Th8),
                al_cons([48, Packed], _Th9)
            end,
            [Equos, Qbss, Qdata, Ncells, Nroots, al_put(Mc, "cmod", Mod)]
    end.

%% Build QID lookup map for static quote entries `sq`.
% local
xa_be_wasm_qs_qid_map(Sq, M) ->
    case (Sq =:= nil orelse Sq =:= []) of
        true -> M;
        false -> xa_be_wasm_qs_qid_map(al_cdr(Sq), al_put(M, al_car(al_car(Sq)), true))
    end.

%% Emit one field decode of `rt_wasm_qs_unpack`: load u32 `[xqp+src-off]`, decode tag 1/2/4/5/0/7, store at `[dst+dst-off]`.
%% Params: 0=cells_p, 1=xqp_p, 2=ncells, 3=src_p, 4=roots_p, 5=nroots. Locals: 6=dst, 7=w, 8=tag, 9=k.
% local
xa_be_wasm_qs_unpack_field(SrcOff, DstOff, Acc) ->
    _Th1 = Acc,
    _Th2 = xa_obj_wasm_local_get(6, _Th1),
    _Th3 = xa_obj_wasm_local_get(1, _Th2),
    _Th4 = xa_obj_wasm_mem(40, 2, SrcOff, _Th3),
    _Th5 = xa_obj_wasm_local_tee(7, _Th4),
    _Th6 = xa_obj_wasm_i32_const(7, _Th5),
    _Th7 = xa_obj_wasm_op(113, _Th6),
    _Th8 = xa_obj_wasm_local_tee(8, _Th7),
    _Th9 = xa_obj_wasm_i32_const(1, _Th8),
    _Th10 = xa_obj_wasm_op(70, _Th9),
    _Th11 = xa_obj_wasm_if(126, _Th10),
    _Th12 = xa_obj_wasm_local_get(0, _Th11),
    _Th13 = xa_obj_wasm_local_get(7, _Th12),
    _Th14 = xa_obj_wasm_i32_const(3, _Th13),
    _Th15 = xa_obj_wasm_op(118, _Th14),
    _Th16 = xa_obj_wasm_i32_const(24, _Th15),
    _Th17 = xa_obj_wasm_op(108, _Th16),
    _Th18 = xa_obj_wasm_op(106, _Th17),
    _Th19 = xa_obj_wasm_op(173, _Th18),
    _Th20 = xa_obj_wasm_i64_const(1, _Th19),
    _Th21 = xa_obj_wasm_op(132, _Th20),
    _Th22 = xa_obj_wasm_else(_Th21),
    _Th23 = xa_obj_wasm_local_get(8, _Th22),
    _Th24 = xa_obj_wasm_i32_const(2, _Th23),
    _Th25 = xa_obj_wasm_op(70, _Th24),
    _Th26 = xa_obj_wasm_if(126, _Th25),
    _Th27 = xa_obj_wasm_local_get(3, _Th26),
    _Th28 = xa_obj_wasm_local_get(7, _Th27),
    _Th29 = xa_obj_wasm_i32_const(-8, _Th28),
    _Th30 = xa_obj_wasm_op(113, _Th29),
    _Th31 = xa_obj_wasm_op(106, _Th30),
    _Th32 = xa_obj_wasm_mem(40, 2, 0, _Th31),
    _Th33 = xa_obj_wasm_mem(41, 3, 0, _Th32),
    _Th34 = xa_obj_wasm_else(_Th33),
    _Th35 = xa_obj_wasm_local_get(8, _Th34),
    _Th36 = xa_obj_wasm_i32_const(4, _Th35),
    _Th37 = xa_obj_wasm_op(70, _Th36),
    _Th38 = xa_obj_wasm_if(126, _Th37),
    _Th39 = xa_obj_wasm_local_get(3, _Th38),
    _Th40 = xa_obj_wasm_local_get(7, _Th39),
    _Th41 = xa_obj_wasm_i32_const(-8, _Th40),
    _Th42 = xa_obj_wasm_op(113, _Th41),
    _Th43 = xa_obj_wasm_op(106, _Th42),
    _Th44 = xa_obj_wasm_mem(40, 2, 0, _Th43),
    _Th45 = xa_obj_wasm_op(173, _Th44),
    _Th46 = xa_obj_wasm_i64_const(2, _Th45),
    _Th47 = xa_obj_wasm_op(132, _Th46),
    _Th48 = xa_obj_wasm_else(_Th47),
    _Th49 = xa_obj_wasm_local_get(8, _Th48),
    _Th50 = xa_obj_wasm_i32_const(5, _Th49),
    _Th51 = xa_obj_wasm_op(70, _Th50),
    _Th52 = xa_obj_wasm_if(126, _Th51),
    _Th53 = xa_obj_wasm_local_get(3, _Th52),
    _Th54 = xa_obj_wasm_local_get(7, _Th53),
    _Th55 = xa_obj_wasm_i32_const(-8, _Th54),
    _Th56 = xa_obj_wasm_op(113, _Th55),
    _Th57 = xa_obj_wasm_op(106, _Th56),
    _Th58 = xa_obj_wasm_mem(40, 2, 0, _Th57),
    _Th59 = xa_obj_wasm_op(173, _Th58),
    _Th60 = xa_obj_wasm_i64_const(5, _Th59),
    _Th61 = xa_obj_wasm_op(132, _Th60),
    _Th62 = xa_obj_wasm_else(_Th61),
    _Th63 = xa_obj_wasm_local_get(7, _Th62),
    _Th64 = xa_obj_wasm_op(172, _Th63),
    _Th65 = xa_obj_wasm_end(_Th64),
    _Th66 = xa_obj_wasm_end(_Th65),
    _Th67 = xa_obj_wasm_end(_Th66),
    _Th68 = xa_obj_wasm_end(_Th67),
    xa_obj_wasm_mem(55, 3, DstOff, _Th68).

%% Wasm32 stub body of `rt_wasm_qs_unpack(cells_p, xqp_p, ncells, src_p, roots_p, nroots)` (zero GC/allocs).
xa_be_wasm_qs_unpack_body() ->
    A0 = begin
        _Th1 = nil,
        _Th2 = xa_obj_wasm_local_get(0, _Th1),
        _Th3 = xa_obj_wasm_local_set(6, _Th2),
        _Th4 = xa_obj_wasm_local_get(2, _Th3),
        _Th5 = xa_obj_wasm_local_set(9, _Th4),
        _Th6 = xa_obj_wasm_block(64, _Th5),
        _Th7 = xa_obj_wasm_loop(64, _Th6),
        _Th8 = xa_obj_wasm_local_get(9, _Th7),
        _Th9 = xa_obj_wasm_op(69, _Th8),
        _Th10 = xa_obj_wasm_br_if(1, _Th9),
        _Th11 = xa_obj_wasm_local_get(6, _Th10),
        _Th12 = xa_obj_wasm_i64_const(6152, _Th11),
        xa_obj_wasm_mem(55, 3, 0, _Th12)
    end,
    A1 = xa_be_wasm_qs_unpack_field(4, 16, xa_be_wasm_qs_unpack_field(0, 8, A0)),
    A2 = begin
        _Th1_1 = A1,
        _Th2_1 = xa_obj_wasm_local_get(1, _Th1_1),
        _Th3_1 = xa_obj_wasm_i32_const(8, _Th2_1),
        _Th4_1 = xa_obj_wasm_op(106, _Th3_1),
        _Th5_1 = xa_obj_wasm_local_set(1, _Th4_1),
        _Th6_1 = xa_obj_wasm_local_get(6, _Th5_1),
        _Th7_1 = xa_obj_wasm_i32_const(24, _Th6_1),
        _Th8_1 = xa_obj_wasm_op(106, _Th7_1),
        _Th9_1 = xa_obj_wasm_local_set(6, _Th8_1),
        _Th10_1 = xa_obj_wasm_local_get(9, _Th9_1),
        _Th11_1 = xa_obj_wasm_i32_const(1, _Th10_1),
        _Th12_1 = xa_obj_wasm_op(107, _Th11_1),
        _Th13 = xa_obj_wasm_local_set(9, _Th12_1),
        _Th14 = xa_obj_wasm_br(0, _Th13),
        _Th15 = xa_obj_wasm_end(_Th14),
        _Th16 = xa_obj_wasm_end(_Th15),
        _Th17 = xa_obj_wasm_local_get(5, _Th16),
        _Th18 = xa_obj_wasm_local_set(9, _Th17),
        _Th19 = xa_obj_wasm_block(64, _Th18),
        _Th20 = xa_obj_wasm_loop(64, _Th19),
        _Th21 = xa_obj_wasm_local_get(9, _Th20),
        _Th22 = xa_obj_wasm_op(69, _Th21),
        _Th23 = xa_obj_wasm_br_if(1, _Th22),
        _Th24 = xa_obj_wasm_local_get(4, _Th23),
        _Th25 = xa_obj_wasm_mem(40, 2, 8, _Th24),
        _Th26 = xa_obj_wasm_local_get(0, _Th25),
        _Th27 = xa_obj_wasm_local_get(4, _Th26),
        _Th28 = xa_obj_wasm_mem(40, 2, 0, _Th27),
        _Th29 = xa_obj_wasm_op(106, _Th28),
        _Th30 = xa_obj_wasm_op(173, _Th29),
        _Th31 = xa_obj_wasm_mem(55, 3, 0, _Th30),
        _Th32 = xa_obj_wasm_local_get(4, _Th31),
        _Th33 = xa_obj_wasm_i32_const(16, _Th32),
        _Th34 = xa_obj_wasm_op(106, _Th33),
        _Th35 = xa_obj_wasm_local_set(4, _Th34),
        _Th36 = xa_obj_wasm_local_get(9, _Th35),
        _Th37 = xa_obj_wasm_i32_const(1, _Th36),
        _Th38 = xa_obj_wasm_op(107, _Th37),
        _Th39 = xa_obj_wasm_local_set(9, _Th38),
        _Th40 = xa_obj_wasm_br(0, _Th39),
        _Th41 = xa_obj_wasm_end(_Th40),
        xa_obj_wasm_end(_Th41)
    end,
    [[127, 127, 127, 127], A2].

%% Intern string `s` into `.debug_str` state `(list tbl parts-rev pos)`, returning `(cons off st2)`.
% local
xa_be_wasm_dw_str(S, St) ->
    Hit = maps:get(S, al_nth(0, St), nil),
    case (not (Hit =:= nil orelse Hit =:= [])) of
        true -> al_cons(Hit, St);
        false ->
            Pos = al_nth(2, St),
            Cs = xa_dw_cstr(S),
            St1 = [al_put(al_nth(0, St), S, Pos), al_cons(Cs, al_nth(1, St)), al_wrap((Pos + al_len(Cs)))],
            al_cons(Pos, St1)
    end.

%% Map surviving pre-shake user function indices `[i, end)` through `remap` into a post-shake membership set.
% local
xa_be_wasm_dw_user_set(I, End, Remap, M) ->
    case (I >= End) of
        true -> M;
        false ->
            Ni = maps:get(I, Remap, nil),
            xa_be_wasm_dw_user_set(
                al_wrap((I + 1)),
                End,
                Remap,
                case (Ni =:= nil orelse Ni =:= []) of
                    true -> M;
                    false -> al_put(M, Ni, true)
                end
            )
    end.

%% Look up `(file . line)` for Wasm debug function name `nm` in source scan `lmap`, returning `nil` if unresolved.
% local
xa_be_wasm_dw_fl(Nm, Lmap) ->
    K = xa_dw_line_key(Nm),
    H = maps:get(Nm, Lmap, nil),
    case (H =:= nil orelse H =:= []) of
        true -> maps:get(K, Lmap, nil);
        false -> H
    end.

%% Build DWARF subprogram records `(list name file line low-pc size stmts)` strictly for resolved user functions.
% local
xa_be_wasm_dw_subs(Spans, Names, Drows, UserSet, Lmap, Idx, Acc) ->
    case (Spans =:= nil orelse Spans =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Sp = al_car(Spans),
            Low = al_car(Sp),
            Sz = al_cdr(Sp),
            Nm = case (is_list(Names) andalso Names =/= []) of
                true -> al_car(Names);
                false -> nil
            end,
            Stmts = case (is_list(Drows) andalso Drows =/= []) of
                true -> al_car(Drows);
                false -> nil
            end,
            Fl = case ((not al_null(maps:get(Idx, UserSet, nil))) andalso is_list(Nm) andalso (Sz > 0)) of
                true -> xa_be_wasm_dw_fl(Nm, Lmap);
                false -> nil
            end,
            xa_be_wasm_dw_subs(
                al_cdr(Spans),
                case (is_list(Names) andalso Names =/= []) of
                    true -> al_cdr(Names);
                    false -> nil
                end,
                case (is_list(Drows) andalso Drows =/= []) of
                    true -> al_cdr(Drows);
                    false -> nil
                end,
                UserSet,
                Lmap,
                al_wrap((Idx + 1)),
                case (Fl =:= nil orelse Fl =:= []) of
                    true -> Acc;
                    false -> al_cons([Nm, al_car(Fl), al_cdr(Fl), Low, Sz, Stmts], Acc)
                end
            )
    end.

%% Compute `(cons min-low max-end)` across subprogram records `subs`.
% local
xa_be_wasm_dw_bounds(Subs, Lo, Hi) ->
    case (Subs =:= nil orelse Subs =:= []) of
        true -> al_cons(Lo, Hi);
        false ->
            S = al_car(Subs),
            A = al_nth(3, S),
            B = al_wrap((A + al_nth(4, S))),
            xa_be_wasm_dw_bounds(
                al_cdr(Subs),
                case (A < Lo) of
                    true -> A;
                    false -> Lo
                end,
                case (B > Hi) of
                    true -> B;
                    false -> Hi
                end
            )
    end.

%% Standard DWARF v4 `.debug_abbrev` for WebAssembly (`DW_TAG_compile_unit` + `DW_TAG_subprogram`, 32-bit PCs).
% local
xa_be_wasm_dw_abbrev() ->
    xa_dw_join(
        [
            xa_dw_u8(1),
            xa_dw_u8(17),
            xa_dw_u8(1),
            xa_dw_u8(37),
            xa_dw_u8(14),
            xa_dw_u8(19),
            xa_dw_u8(5),
            xa_dw_u8(3),
            xa_dw_u8(14),
            xa_dw_u8(27),
            xa_dw_u8(14),
            xa_dw_u8(16),
            xa_dw_u8(23),
            xa_dw_u8(17),
            xa_dw_u8(1),
            xa_dw_u8(18),
            xa_dw_u8(6),
            xa_dw_u8(0),
            xa_dw_u8(0),
            xa_dw_u8(2),
            xa_dw_u8(46),
            xa_dw_u8(0),
            xa_dw_u8(3),
            xa_dw_u8(14),
            xa_dw_u8(58),
            xa_dw_u8(6),
            xa_dw_u8(59),
            xa_dw_u8(6),
            xa_dw_u8(17),
            xa_dw_u8(1),
            xa_dw_u8(18),
            xa_dw_u8(6),
            xa_dw_u8(0),
            xa_dw_u8(0),
            xa_dw_u8(0)
        ]
    ).

%% Encode all `DW_TAG_subprogram` DIEs into reversed byte-string chunks, updating `.debug_str` state `st`.
% local
xa_be_wasm_dw_sub_dies(Subs, St, Acc) ->
    case (Subs =:= nil orelse Subs =:= []) of
        true -> al_cons(lists:reverse(Acc), St);
        false ->
            S = al_car(Subs),
            Sr = xa_be_wasm_dw_str(al_nth(0, S), St),
            Die = xa_dw_join(
                [
                    xa_dw_u8(2),
                    xa_dw_u32(al_car(Sr)),
                    xa_dw_u32(al_nth(1, S)),
                    xa_dw_u32(al_nth(2, S)),
                    xa_dw_u32(al_nth(3, S)),
                    xa_dw_u32(al_nth(4, S))
                ]
            ),
            xa_be_wasm_dw_sub_dies(al_cdr(Subs), al_cdr(Sr), al_cons(Die, Acc))
    end.

%% Emit statement-level line-program opcodes for one subprogram's exact `(rel-off . src)` list.
% local
xa_be_wasm_dw_line_stmts(Stmts, Sz, CurRel, CurFile, CurLine, Acc) ->
    case (Stmts =:= nil orelse Stmts =:= []) of
        true -> al_cons(CurRel, Acc);
        false ->
            R = al_car(Stmts),
            Ro = al_car(R),
            Src = al_cdr(R),
            F = xa_dws_src_file(Src),
            L = xa_dws_src_line(Src),
            case ((Ro =< CurRel) orelse
                (Ro >= Sz) orelse
                (F =< 0) orelse
                (L =< 0) orelse
                ((F =:= CurFile) andalso (L =:= CurLine))) of
                true -> xa_be_wasm_dw_line_stmts(al_cdr(Stmts), Sz, CurRel, CurFile, CurLine, Acc);
                false ->
                    A1 = case (F =:= CurFile) of
                        true -> Acc;
                        false -> [xa_dw_uleb(F) | al_cons(xa_dw_u8(4), Acc)]
                    end,
                    A2 = case (L =:= CurLine) of
                        true -> A1;
                        false -> [xa_dw_sleb(al_wrap((L - CurLine))) | al_cons(xa_dw_u8(3), A1)]
                    end,
                    A3 = [xa_dw_u8(1) | [xa_dw_uleb(al_wrap((Ro - CurRel))) | al_cons(xa_dw_u8(2), A2)]],
                    xa_be_wasm_dw_line_stmts(al_cdr(Stmts), Sz, Ro, F, L, A3)
            end
    end.

%% Emit `.debug_line` sequences for all subprograms `subs` (`addr_size = 4`, Code-section-relative PCs).
% local
xa_be_wasm_dw_line_seqs(Subs, Acc) ->
    case (Subs =:= nil orelse Subs =:= []) of
        true -> xa_dw_join(lists:reverse(Acc));
        false ->
            S = al_car(Subs),
            F = al_nth(1, S),
            L = al_nth(2, S),
            Low = al_nth(3, S),
            Sz = al_nth(4, S),
            Stmts = al_nth(5, S),
            A0 = [xa_dw_u8(1) | [xa_dw_sleb(al_wrap((L - 1))) | [xa_dw_u8(3) | [xa_dw_uleb(F) | [xa_dw_u8(4) | [xa_dw_u32(Low) | [xa_dw_u8(2) | [xa_dw_u8(5) | al_cons(xa_dw_u8(0), Acc)]]]]]]]],
            Sr = xa_be_wasm_dw_line_stmts(Stmts, Sz, 0, F, L, A0),
            A1 = [xa_dw_u8(1) | [xa_dw_u8(1) | [xa_dw_u8(0) | [xa_dw_uleb(al_wrap((Sz - al_car(Sr)))) | al_cons(xa_dw_u8(2), al_cdr(Sr))]]]],
            xa_be_wasm_dw_line_seqs(al_cdr(Subs), A1)
    end.

%% Build DWARF v4 `.debug_line` payload for `subs` and source file list `usrcs`.
% local
xa_be_wasm_dw_line(Subs, Usrcs) ->
    Files = case (Usrcs =:= nil orelse Usrcs =:= []) of
        true -> ["<alien>"];
        false -> Usrcs
    end,
    Pro = xa_dw_join(
        [
            xa_dw_u8(1),
            xa_dw_u8(1),
            xa_dw_u8(1),
            xa_dw_u8(251),
            xa_dw_u8(14),
            xa_dw_u8(13),
            xa_dw_u8(0),
            xa_dw_u8(1),
            xa_dw_u8(1),
            xa_dw_u8(1),
            xa_dw_u8(1),
            xa_dw_u8(0),
            xa_dw_u8(0),
            xa_dw_u8(0),
            xa_dw_u8(1),
            xa_dw_u8(0),
            xa_dw_u8(0),
            xa_dw_u8(1),
            xa_dw_u8(0),
            xa_dw_line_files(Files, nil)
        ]
    ),
    Prog = xa_be_wasm_dw_line_seqs(Subs, nil),
    Ulen = al_wrap((al_wrap((6 + al_len(Pro))) + al_len(Prog))),
    xa_dw_join([xa_dw_u32(Ulen), xa_dw_u16(4), xa_dw_u32(al_len(Pro)), Pro, Prog]).

%% Build WebAssembly DWARF v4 custom sections (`.debug_abbrev`, `.debug_info`, `.debug_line`, `.debug_str`)
%% when `-g` (`dbg`) is active; returns `nil` (zero bytes) when `dbg` is `nil`.
% !caps: (!fs-ro !try)
xa_be_wasm_dwarf_customs(Funcs, AllNames, DbgRows, Nimp, UStart, UEnd, Remap, Dbg) ->
    case (Dbg =:= nil orelse Dbg =:= []) of
        true -> nil;
        false ->
            Disp = xa_dw_display(Dbg),
            Cdir = al_at(Disp, 0),
            Usrcs = al_at(Disp, 1),
            Scan = xa_dw_scan_sources(al_nth(1, Dbg)),
            Lmap = al_at(Scan, 0),
            Spans = xa_obj_wasm_code_spans(Funcs),
            Kept = xa_be_wasm_keep_names(AllNames, 0, Remap, nil),
            Fnames = xa_be_wasm_drop_n(Kept, Nimp),
            Uset = xa_be_wasm_dw_user_set(UStart, UEnd, Remap, #{}),
            Subs = xa_be_wasm_dw_subs(Spans, Fnames, DbgRows, Uset, Lmap, Nimp, nil),
            Bnds = case (Subs =:= nil orelse Subs =:= []) of
                true -> al_cons(0, 0);
                false -> xa_be_wasm_dw_bounds(Subs, al_nth(3, al_car(Subs)), 0)
            end,
            CuLo = al_car(Bnds),
            CuSz = al_wrap((al_cdr(Bnds) - CuLo)),
            St0 = [al_put(#{}, "", 0), [xa_dw_u8(0)], 1],
            P0 = xa_be_wasm_dw_str(xa_dw_producer(), St0),
            P1 = xa_be_wasm_dw_str(
                case (is_list(Usrcs) andalso Usrcs =/= []) of
                    true -> al_car(Usrcs);
                    false -> "<alien>"
                end,
                al_cdr(P0)
            ),
            P2 = xa_be_wasm_dw_str(Cdir, al_cdr(P1)),
            Sd = xa_be_wasm_dw_sub_dies(Subs, al_cdr(P2), nil),
            CuDie = xa_dw_join(
                [
                    xa_dw_u8(1),
                    xa_dw_u32(al_car(P0)),
                    xa_dw_u16(xa_dw_lang()),
                    xa_dw_u32(al_car(P1)),
                    xa_dw_u32(al_car(P2)),
                    xa_dw_u32(0),
                    xa_dw_u32(CuLo),
                    xa_dw_u32(CuSz)
                ]
            ),
            Body = xa_dw_join(al_cons(CuDie, xa_append_fast(al_car(Sd), [xa_dw_u8(0)]))),
            Info = xa_dw_join([xa_dw_u32(al_wrap((7 + al_len(Body)))), xa_dw_u16(4), xa_dw_u32(0), xa_dw_u8(4), Body]),
            Abbrev = xa_be_wasm_dw_abbrev(),
            Line = xa_be_wasm_dw_line(Subs, Usrcs),
            Dstr = xa_dw_join(lists:reverse(al_nth(1, al_cdr(Sd)))),
            [[".debug_abbrev", Abbrev], [".debug_info", Info], [".debug_line", Line], [".debug_str", Dstr]]
    end.

%% AIR fixture testing indexed `mchk-skip` firing on same-width RMW and NOT firing on mixed-width accesses.
% local
xa_be_wasm_p4_mchk_fixture() ->
    [
        'air-module',
        wasmp4mchk,
        [
            func,
            rmw_same,
            [[p, ptr], [i, i64]],
            '->',
            [i64],
            [attrs, [effects, read, write, trap], [caps]],
            [
                block,
                entry,
                [[p, ptr], [i, i64]],
                ['=', [x, i64], ['l.loadx', [type, i64], p, i, [i, 8], [i, 16]]],
                ['=', [y, i64], ['l.add', x, [i, 1]]],
                ['l.storex', [type, i64], p, i, [i, 8], [i, 16], y],
                [ret, y]
            ]
        ],
        [
            func,
            rmw_diff,
            [[p, ptr], [i, i64], [j, i64]],
            '->',
            [i64],
            [attrs, [effects, read, write, trap], [caps]],
            [
                block,
                entry,
                [[p, ptr], [i, i64], [j, i64]],
                ['=', [x, i64], ['l.loadx', [type, i64], p, i, [i, 8], [i, 16]]],
                ['=', [y, i64], ['l.add', x, [i, 1]]],
                ['l.storex', [type, i64], p, j, [i, 8], [i, 16], y],
                [ret, y]
            ]
        ],
        [
            func,
            mix_idx,
            [[p, ptr], [i, i64]],
            '->',
            [i64],
            [attrs, [effects, read, write, trap], [caps]],
            [
                block,
                entry,
                [[p, ptr], [i, i64]],
                ['=', [b, i8], ['l.loadx', [type, i8], p, i, [i, 1], [i, 16]]],
                ['=', [x, i64], ['l.zext', [type, i64], b]],
                ['l.storex', [type, i64], p, i, [i, 1], [i, 16], x],
                [ret, x]
            ]
        ],
        [
            func,
            mix_fix,
            [[p, ptr]],
            '->',
            [i64],
            [attrs, [effects, read, write, trap], [caps]],
            [
                block,
                entry,
                [[p, ptr]],
                ['=', [b, i8], ['l.load', [type, i8], p, [i, 16]]],
                ['=', [x, i64], ['l.zext', [type, i64], b]],
                ['l.store', [type, i64], p, [i, 16], x],
                [ret, x]
            ]
        ]
    ].

%% Count `mchk-skip` entries for AIR function `fn`.
% local
xa_be_wasm_p4_skip_cnt(Fn) ->
    Mc = al_put(#{}, "nogc", #{}),
    Fx = xa_be_wasm_mk_fx(Fn, nil, nil, nil, Mc),
    Sk = maps:get("mchk-skip", Fx, nil),
    case (Sk =:= nil orelse Sk =:= []) of
        true -> 0;
        false -> al_len(Sk)
    end.

%% CLI self-test (`alien-compiler --call xa-be-wasm-p4-selftest-cli`) verifying indexed check skip, mixed-width guard,
%% and compile-time shadow-stack capacity fail-closed check under `--wasm-compact` and default builds.
% !caps: (!io !try)
xa_be_wasm_p4_selftest_cli() ->
    Parsed = xa_air_parse_mod(xa_be_wasm_p4_mchk_fixture()),
    M = case al_truthy(xa_air_err_p(Parsed)) of
        true -> error(al_cdr(Parsed));
        false -> al_cdr(Parsed)
    end,
    Chk = xa_air_verify_mod_opts(M, true),
    Fs = case al_truthy(al_car(Chk)) of
        true -> xa_air_mod_funcs(M);
        false -> error(xa_air_drv_join_errs(al_nth(1, Chk), ""))
    end,
    CSame = xa_be_wasm_p4_skip_cnt(al_nth(0, Fs)),
    CDiff = xa_be_wasm_p4_skip_cnt(al_nth(1, Fs)),
    CMixi = xa_be_wasm_p4_skip_cnt(al_nth(2, Fs)),
    CMixf = xa_be_wasm_p4_skip_cnt(al_nth(3, Fs)),
    McCmp = al_put(#{}, "wo", al_put(#{}, "compact", true)),
    McDef = al_put(#{}, "wo", #{}),
    _1 = case ((CSame =:= 1) andalso (CDiff =:= 0) andalso (CMixi =:= 0) andalso (CMixf =:= 0)) of
        true -> true;
        false -> error(("p4 mchk-skip mismatch: " ++ format_sexp([CSame, CDiff, CMixi, CMixf])))
    end,
    _2 = xa_be_wasm_q_check_cap(16, McCmp),
    _3 = xa_be_wasm_q_check_cap(20000, McDef),
    RCmp = al_try(fun() -> xa_be_wasm_q_check_cap(20000, McCmp) end),
    RDef = al_try(fun() -> xa_be_wasm_q_check_cap(150000, McDef) end),
    case ((al_at(RCmp, 0) =:= err) andalso (al_at(RDef, 0) =:= err)) of
        true ->
            print("[PASS] wasm p4 mchk-skip + mixed-width + shadow-cap self-test"),
            0;
        false -> error(("p4 shadow-cap guard did not fail closed: " ++ format_sexp([RCmp, RDef])))
    end.

%% Verify a 0-param non-handler 1-inst compare-and-branch block `(= (c b1) (op (var lhs) (imm-i imm))) ; (br c ok err)`.
% local
xa_be_wasm_gd_adt_cmp_br_p(Blk, Op, Lhs, Imm, Ok, Err, Uc) ->
    case ((Blk =:= nil orelse Blk =:= []) orelse
        al_pairp(xa_air_blk_params(Blk)) orelse
        al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(Blk), "handler")) orelse
        (not (xa_air_v_ninsts(xa_air_blk_insts(Blk)) =:= 1))) of
        true -> nil;
        false ->
            I0 = xa_air_v_inst_at(xa_air_blk_insts(Blk), 0),
            C = xa_be_wasm_gd_dst(I0),
            A0 = xa_air_inst_args(I0),
            Tm = xa_air_blk_term(Blk),
            Ta = case ((not (Tm =:= nil orelse Tm =:= [])) andalso (al_str(xa_air_term_op(Tm)) =:= "br")) of
                true -> xa_air_term_args(Tm);
                false -> nil
            end,
            case al_truthy(C) of
                true ->
                    ((maps:get(C, Uc, nil) =:= 1) andalso
                        (al_str(xa_air_inst_op(I0)) =:= Op) andalso
                        (xa_list_len(A0) =:= 2) andalso
                        (xa_air_v_op_tag(al_nth(0, A0)) =:= var) andalso
                        (xa_air_v_op_arg1(al_nth(0, A0)) =:= Lhs) andalso
                        (xa_air_v_op_tag(al_nth(1, A0)) =:= 'imm-i') andalso
                        (xa_air_v_op_arg1(al_nth(1, A0)) =:= Imm) andalso
                        (xa_list_len(Ta) =:= 3) andalso
                        (xa_air_v_op_tag(al_nth(0, Ta)) =:= var) andalso
                        (xa_air_v_op_arg1(al_nth(0, Ta)) =:= C) andalso
                        (al_nth(1, al_nth(1, Ta)) =:= Ok) andalso
                        al_null(al_nth(2, al_nth(1, Ta))) andalso
                        (al_nth(1, al_nth(2, Ta)) =:= Err) andalso
                        al_null(al_nth(2, al_nth(2, Ta))));
                false -> nil
            end
    end.

%% Verify a 0-param non-handler 3-inst BigInt compare block (`call.rt rnm a0 a1; l.val.bits; l.ne 7; br ok err`).
% local
xa_be_wasm_gd_adt_rt_br_p(Blk, Rnm, A0, A1, Ok, Err, Uc) ->
    case ((Blk =:= nil orelse Blk =:= []) orelse
        al_pairp(xa_air_blk_params(Blk)) orelse
        al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(Blk), "handler")) orelse
        (not (xa_air_v_ninsts(xa_air_blk_insts(Blk)) =:= 3))) of
        true -> nil;
        false ->
            Is = xa_air_blk_insts(Blk),
            I0 = xa_air_v_inst_at(Is, 0),
            I1 = xa_air_v_inst_at(Is, 1),
            I2 = xa_air_v_inst_at(Is, 2),
            R = xa_be_wasm_gd_dst(I0),
            W = xa_be_wasm_gd_dst(I1),
            C = xa_be_wasm_gd_dst(I2),
            G0 = xa_air_inst_args(I0),
            G1 = xa_air_inst_args(I1),
            G2 = xa_air_inst_args(I2),
            Tm = xa_air_blk_term(Blk),
            Ta = case ((not (Tm =:= nil orelse Tm =:= [])) andalso (al_str(xa_air_term_op(Tm)) =:= "br")) of
                true -> xa_air_term_args(Tm);
                false -> nil
            end,
            case al_truthy(R) of
                true ->
                    case al_truthy(W) of
                        true ->
                            case al_truthy(C) of
                                true ->
                                    ((maps:get(R, Uc, nil) =:= 1) andalso
                                        (maps:get(W, Uc, nil) =:= 1) andalso
                                        (maps:get(C, Uc, nil) =:= 1) andalso
                                        (al_str(xa_air_inst_op(I0)) =:= "call.rt") andalso
                                        (xa_list_len(G0) =:= 3) andalso
                                        (xa_air_v_op_tag(al_nth(0, G0)) =:= 'imm-sym') andalso
                                        (al_str(xa_air_v_op_arg1(al_nth(0, G0))) =:= Rnm) andalso
                                        (xa_air_v_op_tag(al_nth(1, G0)) =:= var) andalso
                                        (xa_air_v_op_arg1(al_nth(1, G0)) =:= A0) andalso
                                        (xa_air_v_op_tag(al_nth(2, G0)) =:= var) andalso
                                        (xa_air_v_op_arg1(al_nth(2, G0)) =:= A1) andalso
                                        (al_str(xa_air_inst_op(I1)) =:= "l.val.bits") andalso
                                        (xa_list_len(G1) =:= 1) andalso
                                        (xa_air_v_op_tag(al_car(G1)) =:= var) andalso
                                        (xa_air_v_op_arg1(al_car(G1)) =:= R) andalso
                                        (al_str(xa_air_inst_op(I2)) =:= "l.ne") andalso
                                        (xa_list_len(G2) =:= 2) andalso
                                        (xa_air_v_op_tag(al_nth(0, G2)) =:= var) andalso
                                        (xa_air_v_op_arg1(al_nth(0, G2)) =:= W) andalso
                                        (xa_air_v_op_tag(al_nth(1, G2)) =:= 'imm-i') andalso
                                        (xa_air_v_op_arg1(al_nth(1, G2)) =:= 7) andalso
                                        (xa_list_len(Ta) =:= 3) andalso
                                        (xa_air_v_op_tag(al_nth(0, Ta)) =:= var) andalso
                                        (xa_air_v_op_arg1(al_nth(0, Ta)) =:= C) andalso
                                        (al_nth(1, al_nth(1, Ta)) =:= Ok) andalso
                                        al_null(al_nth(2, al_nth(1, Ta))) andalso
                                        (al_nth(1, al_nth(2, Ta)) =:= Err) andalso
                                        al_null(al_nth(2, al_nth(2, Ta))));
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end
    end.

%% Verify upper-bound tail `b14 -> {b15, blt} -> {ok, err}` of the ADT slow BigInt range check.
% local
xa_be_wasm_gd_adt_hi_ok_p(B14, Tv, HiW, Ok, Err, Bmap, Uc) ->
    case ((B14 =:= nil orelse B14 =:= []) orelse
        al_pairp(xa_air_blk_params(B14)) orelse
        al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(B14), "handler")) orelse
        (not (xa_air_v_ninsts(xa_air_blk_insts(B14)) =:= 4))) of
        true -> nil;
        false ->
            Is = xa_air_blk_insts(B14),
            N0 = xa_air_v_inst_at(Is, 0),
            N1 = xa_air_v_inst_at(Is, 1),
            N2 = xa_air_v_inst_at(Is, 2),
            N3 = xa_air_v_inst_at(Is, 3),
            V21 = xa_be_wasm_gd_dst(N0),
            W14 = xa_be_wasm_gd_dst(N1),
            T14 = xa_be_wasm_gd_dst(N2),
            C14 = xa_be_wasm_gd_dst(N3),
            A0 = xa_air_inst_args(N0),
            A1 = xa_air_inst_args(N1),
            A2 = xa_air_inst_args(N2),
            A3 = xa_air_inst_args(N3),
            Tm = xa_air_blk_term(B14),
            Ta = case ((not (Tm =:= nil orelse Tm =:= [])) andalso (al_str(xa_air_term_op(Tm)) =:= "br")) of
                true -> xa_air_term_args(Tm);
                false -> nil
            end,
            case al_truthy(V21) of
                true ->
                    case al_truthy(W14) of
                        true ->
                            case al_truthy(T14) of
                                true ->
                                    case al_truthy(C14) of
                                        true ->
                                            case (maps:get(V21, Uc, nil) =:= 1) of
                                                true ->
                                                    case (maps:get(W14, Uc, nil) =:= 2) of
                                                        true ->
                                                            case (maps:get(T14, Uc, nil) =:= 1) of
                                                                true ->
                                                                    case (maps:get(C14, Uc, nil) =:= 1) of
                                                                        true ->
                                                                            case (al_str(xa_air_inst_op(N0)) =:= "h.const") of
                                                                                true ->
                                                                                    case (xa_list_len(A0) =:= 1) of
                                                                                        true ->
                                                                                            case (xa_air_v_op_tag(al_car(A0)) =:= 'imm-i') of
                                                                                                true ->
                                                                                                    case (xa_air_v_op_arg1(al_car(A0)) =:= (HiW bsr 3)) of
                                                                                                        true ->
                                                                                                            case (al_str(xa_air_inst_op(N1)) =:= "l.val.bits") of
                                                                                                                true ->
                                                                                                                    case (xa_list_len(A1) =:= 1) of
                                                                                                                        true ->
                                                                                                                            case (xa_air_v_op_tag(al_car(A1)) =:= var) of
                                                                                                                                true ->
                                                                                                                                    case (xa_air_v_op_arg1(al_car(A1)) =:= Tv) of
                                                                                                                                        true ->
                                                                                                                                            case (al_str(xa_air_inst_op(N2)) =:= "l.and") of
                                                                                                                                                true ->
                                                                                                                                                    case (xa_list_len(A2) =:= 2) of
                                                                                                                                                        true ->
                                                                                                                                                            case (xa_air_v_op_tag(al_nth(0, A2)) =:= var) of
                                                                                                                                                                true ->
                                                                                                                                                                    case (xa_air_v_op_arg1(al_nth(0, A2)) =:= W14) of
                                                                                                                                                                        true ->
                                                                                                                                                                            case (xa_air_v_op_tag(al_nth(1, A2)) =:= 'imm-i') of
                                                                                                                                                                                true ->
                                                                                                                                                                                    case (xa_air_v_op_arg1(al_nth(1, A2)) =:= 7) of
                                                                                                                                                                                        true ->
                                                                                                                                                                                            case (al_str(xa_air_inst_op(N3)) =:= "l.eq") of
                                                                                                                                                                                                true ->
                                                                                                                                                                                                    case (xa_list_len(A3) =:= 2) of
                                                                                                                                                                                                        true ->
                                                                                                                                                                                                            case (xa_air_v_op_tag(al_nth(0, A3)) =:= var) of
                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                    case (xa_air_v_op_arg1(al_nth(0, A3)) =:= T14) of
                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                            case (xa_air_v_op_tag(al_nth(1, A3)) =:= 'imm-i') of
                                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                                    case (xa_air_v_op_arg1(al_nth(1, A3)) =:= 0) of
                                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                                            case (xa_list_len(Ta) =:= 3) of
                                                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                                                    case (xa_air_v_op_tag(al_nth(0, Ta)) =:= var) of
                                                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                                                            case (xa_air_v_op_arg1(al_nth(0, Ta)) =:= C14) of
                                                                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                                                                    case al_null(al_nth(2, al_nth(1, Ta))) of
                                                                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                                                                            case al_null(al_nth(2, al_nth(2, Ta))) of
                                                                                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                                                                                    case al_truthy(xa_be_wasm_gd_adt_cmp_br_p(
                                                                                                                                                                                                                                                                                        maps:get(al_nth(1, al_nth(1, Ta)), Bmap, nil),
                                                                                                                                                                                                                                                                                        "l.lt",
                                                                                                                                                                                                                                                                                        W14,
                                                                                                                                                                                                                                                                                        HiW,
                                                                                                                                                                                                                                                                                        Ok,
                                                                                                                                                                                                                                                                                        Err,
                                                                                                                                                                                                                                                                                        Uc
                                                                                                                                                                                                                                                                                    )) of
                                                                                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                                                                                            xa_be_wasm_gd_adt_rt_br_p(
                                                                                                                                                                                                                                                                                                maps:get(al_nth(1, al_nth(2, Ta)), Bmap, nil),
                                                                                                                                                                                                                                                                                                "rt_b_lt",
                                                                                                                                                                                                                                                                                                Tv,
                                                                                                                                                                                                                                                                                                V21,
                                                                                                                                                                                                                                                                                                Ok,
                                                                                                                                                                                                                                                                                                Err,
                                                                                                                                                                                                                                                                                                Uc
                                                                                                                                                                                                                                                                                            );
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
            end
    end.

%% Verify every block, operand, truth conversion, and use-count in the ADT slow BigInt range check
%% (`b_big -> b_j -> b_a13 -> {b12, bge} -> b14 -> {b15, blt}`) so tag-6 BigInts are provably rejected.
xa_be_wasm_gd_adt_slow_ok_p(BBig, BJ, BjNm, Tv, Tb, Ta, Ct0, LoW, HiW, Ok, Err, Bmap, Uc) ->
    case ((BBig =:= nil orelse BBig =:= []) orelse
        (BJ =:= nil orelse BJ =:= []) orelse
        al_pairp(xa_air_blk_params(BBig)) orelse
        al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(BBig), "handler")) orelse
        al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(BJ), "handler")) orelse
        (not (xa_air_v_ninsts(xa_air_blk_insts(BBig)) =:= 1)) orelse
        (not (xa_list_len(xa_air_blk_params(BJ)) =:= 1)) orelse
        (not (xa_air_v_ninsts(xa_air_blk_insts(BJ)) =:= 0))) of
        true -> nil;
        false ->
            J0 = xa_air_v_inst_at(xa_air_blk_insts(BBig), 0),
            J0d = xa_be_wasm_gd_dst(J0),
            Ja0 = xa_air_inst_args(J0),
            Jp = al_car(al_car(xa_air_blk_params(BJ))),
            Tm1 = xa_air_blk_term(BBig),
            Tm2 = xa_air_blk_term(BJ),
            T2a = case ((not (Tm2 =:= nil orelse Tm2 =:= [])) andalso (al_str(xa_air_term_op(Tm2)) =:= "br")) of
                true -> xa_air_term_args(Tm2);
                false -> nil
            end,
            Tm2Ok = ((maps:get(Jp, Uc, nil) =:= 1) andalso
                (xa_list_len(T2a) =:= 3) andalso
                (xa_air_v_op_tag(al_nth(0, T2a)) =:= var) andalso
                (xa_air_v_op_arg1(al_nth(0, T2a)) =:= Jp) andalso
                al_null(al_nth(2, al_nth(1, T2a))) andalso
                (al_nth(1, al_nth(2, T2a)) =:= Err) andalso
                al_null(al_nth(2, al_nth(2, T2a)))),
            A13Nm = case al_truthy(Tm2Ok) of
                true -> al_nth(1, al_nth(1, T2a));
                false -> nil
            end,
            Tm1Op = case (Tm1 =:= nil orelse Tm1 =:= []) of
                true -> "";
                false -> al_str(xa_air_term_op(Tm1))
            end,
            T1a = case (Tm1 =:= nil orelse Tm1 =:= []) of
                true -> nil;
                false -> xa_air_term_args(Tm1)
            end,
            Tm1Ok = case al_truthy(J0d) of
                true ->
                    ((maps:get(J0d, Uc, nil) =:= 1) andalso
                        (((Tm1Op =:= "jump") andalso
                                (xa_list_len(T1a) =:= 1) andalso
                                (al_car(al_car(T1a)) =:= 'blk-ref') andalso
                                (al_nth(1, al_car(T1a)) =:= BjNm) andalso
                                (xa_list_len(al_nth(2, al_car(T1a))) =:= 1) andalso
                                (xa_air_v_op_tag(al_car(al_nth(2, al_car(T1a)))) =:= var) andalso
                                (xa_air_v_op_arg1(al_car(al_nth(2, al_car(T1a)))) =:= J0d)) orelse
                            ((Tm1Op =:= "br") andalso
                                (xa_list_len(T1a) =:= 3) andalso
                                (xa_air_v_op_tag(al_nth(0, T1a)) =:= var) andalso
                                (xa_air_v_op_arg1(al_nth(0, T1a)) =:= J0d) andalso
                                (al_nth(1, al_nth(1, T1a)) =:= A13Nm) andalso
                                al_null(al_nth(2, al_nth(1, T1a))) andalso
                                (al_nth(1, al_nth(2, T1a)) =:= Err) andalso
                                al_null(al_nth(2, al_nth(2, T1a))))));
                false -> nil
            end,
            BA13 = case (al_truthy(Tm1Ok) andalso
                al_truthy(Tm2Ok) andalso
                (al_str(xa_air_inst_op(J0)) =:= "l.eq") andalso
                (xa_list_len(Ja0) =:= 2) andalso
                (xa_air_v_op_tag(al_nth(0, Ja0)) =:= var) andalso
                (xa_air_v_op_arg1(al_nth(0, Ja0)) =:= Ta) andalso
                (xa_air_v_op_tag(al_nth(1, Ja0)) =:= 'imm-i') andalso
                (xa_air_v_op_arg1(al_nth(1, Ja0)) =:= 6)) of
                true -> maps:get(A13Nm, Bmap, nil);
                false -> nil
            end,
            case ((not (BA13 =:= nil orelse BA13 =:= [])) andalso
                al_null(xa_air_blk_params(BA13)) andalso
                (not al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(BA13), "handler"))) andalso
                (xa_air_v_ninsts(xa_air_blk_insts(BA13)) =:= 1)) of
                true ->
                    K0 = xa_air_v_inst_at(xa_air_blk_insts(BA13), 0),
                    V19 = xa_be_wasm_gd_dst(K0),
                    Ka0 = xa_air_inst_args(K0),
                    Tm3 = xa_air_blk_term(BA13),
                    T3a = case ((not (Tm3 =:= nil orelse Tm3 =:= [])) andalso (al_str(xa_air_term_op(Tm3)) =:= "br")) of
                        true -> xa_air_term_args(Tm3);
                        false -> nil
                    end,
                    case (al_truthy(V19) andalso
                        (maps:get(V19, Uc, nil) =:= 1) andalso
                        (al_str(xa_air_inst_op(K0)) =:= "h.const") andalso
                        (xa_list_len(Ka0) =:= 1) andalso
                        (xa_air_v_op_tag(al_car(Ka0)) =:= 'imm-i') andalso
                        (xa_air_v_op_arg1(al_car(Ka0)) =:= (LoW bsr 3)) andalso
                        (xa_list_len(T3a) =:= 3) andalso
                        (xa_air_v_op_tag(al_nth(0, T3a)) =:= var) andalso
                        (xa_air_v_op_arg1(al_nth(0, T3a)) =:= Ct0) andalso
                        al_null(al_nth(2, al_nth(1, T3a))) andalso
                        al_null(al_nth(2, al_nth(2, T3a)))) of
                        true ->
                            B12 = maps:get(al_nth(1, al_nth(1, T3a)), Bmap, nil),
                            Bge = maps:get(al_nth(1, al_nth(2, T3a)), Bmap, nil),
                            T12 = case ((not (B12 =:= nil orelse B12 =:= [])) andalso
                                (not al_null(xa_air_blk_term(B12))) andalso
                                (al_str(xa_air_term_op(xa_air_blk_term(B12))) =:= "br")) of
                                true -> xa_air_term_args(xa_air_blk_term(B12));
                                false -> nil
                            end,
                            B14Nm = case (xa_list_len(T12) =:= 3) of
                                true -> al_nth(1, al_nth(1, T12));
                                false -> nil
                            end,
                            case (not (B14Nm =:= nil orelse B14Nm =:= [])) of
                                true ->
                                    case al_truthy(xa_be_wasm_gd_adt_cmp_br_p(B12, "l.ge", Tb, LoW, B14Nm, Err, Uc)) of
                                        true ->
                                            case al_truthy(xa_be_wasm_gd_adt_rt_br_p(Bge, "rt_b_ge", Tv, V19, B14Nm, Err, Uc)) of
                                                true ->
                                                    xa_be_wasm_gd_adt_hi_ok_p(maps:get(B14Nm, Bmap, nil), Tv, HiW, Ok, Err, Bmap, Uc);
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
    end.

%% Increment incoming edge counts in `m` for every `(blk-ref tgt ...)` operand in terminator args `ops`.
% local
xa_be_wasm_gd_pred_ops(Ops, M) ->
    case (Ops =:= nil orelse Ops =:= []) of
        true -> M;
        false ->
            X = al_car(Ops),
            case ((is_list(X) andalso X =/= []) andalso (al_car(X) =:= 'blk-ref')) of
                true -> Tn = al_nth(1, X),
                C = maps:get(Tn, M, nil),
                xa_be_wasm_gd_pred_ops(
                    al_cdr(Ops),
                    al_put(M, Tn, case (C =:= nil orelse C =:= []) of
                        true -> 1;
                        false -> al_wrap((C + 1))
                    end)
                );
                false -> case ((is_list(X) andalso X =/= []) andalso
                    (al_car(X) =:= 'sw-arm') andalso
                    al_pairp(al_nth(2, X)) andalso
                    (al_car(al_nth(2, X)) =:= 'blk-ref')) of
                    true -> Tn_1 = al_nth(1, al_nth(2, X)),
                    C_1 = maps:get(Tn_1, M, nil),
                    xa_be_wasm_gd_pred_ops(
                        al_cdr(Ops),
                        al_put(M, Tn_1, case (C_1 =:= nil orelse C_1 =:= []) of
                            true -> 1;
                            false -> al_wrap((C_1 + 1))
                        end)
                    );
                    false -> xa_be_wasm_gd_pred_ops(al_cdr(Ops), M)
                end
            end
    end.

%% Count incoming terminator edge references for every block across `blks[bi..nb-1]`.
xa_be_wasm_gd_pred_counts(Blks, Bi, Nb, M) ->
    case (Bi >= Nb) of
        true -> M;
        false ->
            Tm = xa_air_blk_term(xa_air_v_blk_at(Blks, Bi)),
            xa_be_wasm_gd_pred_counts(
                Blks,
                al_wrap((Bi + 1)),
                Nb,
                case (Tm =:= nil orelse Tm =:= []) of
                    true -> M;
                    false -> xa_be_wasm_gd_pred_ops(xa_air_term_args(Tm), M)
                end
            )
    end.

%% Match a 0-param 1-inst non-handler jump block `(= (r val) (l.load (type val) v (i off))) ; (jump j r)` with `uc[r]==1`.
xa_be_wasm_dm_load_jump(Blk, Uc) ->
    case ((Blk =:= nil orelse Blk =:= []) orelse
        al_pairp(xa_air_blk_params(Blk)) orelse
        al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(Blk), "handler")) orelse
        (not (xa_air_v_ninsts(xa_air_blk_insts(Blk)) =:= 1))) of
        true -> nil;
        false ->
            I0 = xa_air_v_inst_at(xa_air_blk_insts(Blk), 0),
            Dn = xa_be_wasm_gd_dst(I0),
            A0 = xa_air_inst_args(I0),
            Tm = xa_air_blk_term(Blk),
            Ta = case ((not (Tm =:= nil orelse Tm =:= [])) andalso (al_str(xa_air_term_op(Tm)) =:= "jump")) of
                true -> xa_air_term_args(Tm);
                false -> nil
            end,
            case (al_truthy(Dn) andalso
                (maps:get(Dn, Uc, nil) =:= 1) andalso
                (al_str(xa_air_inst_op(I0)) =:= "l.load") andalso
                (xa_list_len(A0) =:= 3) andalso
                (xa_air_v_op_arg1(al_nth(0, A0)) =:= "val") andalso
                (xa_air_v_op_tag(al_nth(1, A0)) =:= var) andalso
                (xa_air_v_op_tag(al_nth(2, A0)) =:= 'imm-i') andalso
                (xa_list_len(Ta) =:= 1) andalso
                (al_car(al_car(Ta)) =:= 'blk-ref') andalso
                (xa_list_len(al_nth(2, al_car(Ta))) =:= 1) andalso
                (xa_air_v_op_tag(al_car(al_nth(2, al_car(Ta)))) =:= var) andalso
                (xa_air_v_op_arg1(al_car(al_nth(2, al_car(Ta)))) =:= Dn)) of
                true -> [xa_air_v_op_arg1(al_nth(1, A0)), xa_air_v_op_arg1(al_nth(2, A0)), al_nth(1, al_car(Ta))];
                false -> nil
            end
    end.

%% Match a 0-param 1-inst non-handler jump block `(= (r val) (call.rt (sym rnm) args...)) ; (jump j r [(i 0)])` with `uc[r]==1`.
xa_be_wasm_dm_rt_jump(Blk, Uc) ->
    case ((Blk =:= nil orelse Blk =:= []) orelse
        al_pairp(xa_air_blk_params(Blk)) orelse
        al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(Blk), "handler")) orelse
        (not (xa_air_v_ninsts(xa_air_blk_insts(Blk)) =:= 1))) of
        true -> nil;
        false ->
            I0 = xa_air_v_inst_at(xa_air_blk_insts(Blk), 0),
            Dn = xa_be_wasm_gd_dst(I0),
            A0 = xa_air_inst_args(I0),
            Tm = xa_air_blk_term(Blk),
            Ta = case ((not (Tm =:= nil orelse Tm =:= [])) andalso (al_str(xa_air_term_op(Tm)) =:= "jump")) of
                true -> xa_air_term_args(Tm);
                false -> nil
            end,
            Ja = case ((xa_list_len(Ta) =:= 1) andalso (al_car(al_car(Ta)) =:= 'blk-ref')) of
                true -> al_nth(2, al_car(Ta));
                false -> nil
            end,
            Ex = case (is_list(Ja) andalso Ja =/= []) of
                true -> al_cdr(Ja);
                false -> nil
            end,
            case (al_truthy(Dn) andalso
                (maps:get(Dn, Uc, nil) =:= 1) andalso
                (al_str(xa_air_inst_op(I0)) =:= "call.rt") andalso
                (is_list(A0) andalso A0 =/= []) andalso
                (xa_air_v_op_tag(al_car(A0)) =:= 'imm-sym') andalso
                (is_list(Ja) andalso Ja =/= []) andalso
                (xa_air_v_op_tag(al_car(Ja)) =:= var) andalso
                (xa_air_v_op_arg1(al_car(Ja)) =:= Dn) andalso
                ((Ex =:= nil orelse Ex =:= []) orelse
                    (al_null(al_cdr(Ex)) andalso
                        (xa_air_v_op_tag(al_car(Ex)) =:= 'imm-i') andalso
                        (xa_air_v_op_arg1(al_car(Ex)) =:= 0)))) of
                true -> [al_str(xa_air_v_op_arg1(al_car(A0))), al_cdr(A0), al_nth(1, al_car(Ta)), Ex];
                false -> nil
            end
    end.

%% Match a 0-param non-handler 1-inst `l.eq` branch block `(= (c b1) (l.eq (var lhs) (imm-i imm))) ; (br c t f)` with `uc[c]==1`.
% local
xa_be_wasm_dm_eq_br(Blk, Lhs, Imm, Uc) ->
    case ((Blk =:= nil orelse Blk =:= []) orelse
        al_pairp(xa_air_blk_params(Blk)) orelse
        al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(Blk), "handler")) orelse
        (not (xa_air_v_ninsts(xa_air_blk_insts(Blk)) =:= 1))) of
        true -> nil;
        false ->
            I0 = xa_air_v_inst_at(xa_air_blk_insts(Blk), 0),
            C = xa_be_wasm_gd_dst(I0),
            A0 = xa_air_inst_args(I0),
            Tm = xa_air_blk_term(Blk),
            Ta = case ((not (Tm =:= nil orelse Tm =:= [])) andalso (al_str(xa_air_term_op(Tm)) =:= "br")) of
                true -> xa_air_term_args(Tm);
                false -> nil
            end,
            case (al_truthy(C) andalso
                (maps:get(C, Uc, nil) =:= 1) andalso
                (al_str(xa_air_inst_op(I0)) =:= "l.eq") andalso
                (xa_list_len(A0) =:= 2) andalso
                (xa_air_v_op_tag(al_nth(0, A0)) =:= var) andalso
                (xa_air_v_op_arg1(al_nth(0, A0)) =:= Lhs) andalso
                (xa_air_v_op_tag(al_nth(1, A0)) =:= 'imm-i') andalso
                ((Imm =:= nil orelse Imm =:= []) orelse (xa_air_v_op_arg1(al_nth(1, A0)) =:= Imm)) andalso
                (xa_list_len(Ta) =:= 3) andalso
                (xa_air_v_op_tag(al_nth(0, Ta)) =:= var) andalso
                (xa_air_v_op_arg1(al_nth(0, Ta)) =:= C) andalso
                al_null(al_nth(2, al_nth(1, Ta))) andalso
                al_null(al_nth(2, al_nth(2, Ta)))) of
                true -> [xa_air_v_op_arg1(al_nth(1, A0)), al_nth(1, al_nth(1, Ta)), al_nth(1, al_nth(2, Ta))];
                false -> nil
            end
    end.

%% Match a 2-arm 1-field ADT dispatch starting at `b` with zero escaping defs and single-predecessor `bt`.
%% Returns `(list v-op vlen-op t0-imm t1-imm ma-str mf-str arm0 arm1)` or nil.
% local
xa_be_wasm_gd_match2_check(Is, Ni, Ta, Entry, Bmap, Uc, InCnt) ->
    case ((Ni < 2) orelse
        (not (xa_list_len(Ta) =:= 3)) orelse
        (not (xa_air_v_op_tag(al_nth(0, Ta)) =:= var)) orelse
        (not al_null(al_nth(2, al_nth(1, Ta)))) orelse
        (not al_null(al_nth(2, al_nth(2, Ta))))) of
        true -> nil;
        false ->
            I0 = xa_air_v_inst_at(Is, al_wrap((Ni - 2))),
            I1 = xa_air_v_inst_at(Is, al_wrap((Ni - 1))),
            Lb = xa_be_wasm_gd_dst(I0),
            C0 = xa_be_wasm_gd_dst(I1),
            A0 = xa_air_inst_args(I0),
            A1 = xa_air_inst_args(I1),
            Rt0Nm = al_nth(1, al_nth(1, Ta)),
            ErrNm = al_nth(1, al_nth(2, Ta)),
            Rt0 = xa_be_wasm_dm_rt_jump(maps:get(Rt0Nm, Bmap, nil), Uc),
            Mf = xa_be_wasm_gd_err_str(maps:get(ErrNm, Bmap, nil)),
            BtNm = case (Rt0 =:= nil orelse Rt0 =:= []) of
                true -> nil;
                false -> al_nth(2, Rt0)
            end,
            Bt = case (al_truthy(Lb) andalso
                al_truthy(C0) andalso
                al_truthy(Rt0) andalso
                al_truthy(Mf) andalso
                (maps:get(Lb, Uc, nil) =:= 3) andalso
                (maps:get(C0, Uc, nil) =:= 1) andalso
                (al_str(xa_air_inst_op(I0)) =:= "l.val.bits") andalso
                (xa_list_len(A0) =:= 1) andalso
                (xa_air_v_op_tag(al_car(A0)) =:= var) andalso
                (al_str(xa_air_inst_op(I1)) =:= "l.ge") andalso
                (xa_list_len(A1) =:= 2) andalso
                (xa_air_v_op_tag(al_nth(0, A1)) =:= var) andalso
                (xa_air_v_op_arg1(al_nth(0, A1)) =:= Lb) andalso
                (xa_air_v_op_tag(al_nth(1, A1)) =:= 'imm-i') andalso
                (xa_air_v_op_arg1(al_nth(1, A1)) =:= 8) andalso
                (xa_air_v_op_arg1(al_nth(0, Ta)) =:= C0) andalso
                (al_nth(0, Rt0) =:= "rt_wasm_vref0") andalso
                (xa_list_len(al_nth(1, Rt0)) =:= 1) andalso
                (xa_air_v_op_tag(al_car(al_nth(1, Rt0))) =:= var) andalso
                al_null(al_nth(3, Rt0)) andalso
                (not (BtNm =:= Entry)) andalso
                (maps:get(BtNm, InCnt, nil) =:= 1)) of
                true -> maps:get(BtNm, Bmap, nil);
                false -> nil
            end,
            case ((not (Bt =:= nil orelse Bt =:= [])) andalso
                (not al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(Bt), "handler"))) andalso
                (xa_list_len(xa_air_blk_params(Bt)) =:= 1) andalso
                (xa_air_v_ninsts(xa_air_blk_insts(Bt)) =:= 2) andalso
                (not al_null(xa_air_blk_term(Bt))) andalso
                (al_str(xa_air_term_op(xa_air_blk_term(Bt))) =:= "br")) of
                true ->
                    Tp = al_car(al_car(xa_air_blk_params(Bt))),
                    Tis = xa_air_blk_insts(Bt),
                    Tta = xa_air_term_args(xa_air_blk_term(Bt)),
                    T0 = xa_air_v_inst_at(Tis, 0),
                    T1 = xa_air_v_inst_at(Tis, 1),
                    Eb = xa_be_wasm_gd_dst(T0),
                    Ce0 = xa_be_wasm_gd_dst(T1),
                    Ta0 = xa_air_inst_args(T0),
                    Ta1 = xa_air_inst_args(T1),
                    BtOk = case al_truthy(Eb) of
                        true ->
                            case al_truthy(Ce0) of
                                true ->
                                    ((maps:get(Tp, Uc, nil) =:= 1) andalso
                                        (maps:get(Eb, Uc, nil) =:= 2) andalso
                                        (maps:get(Ce0, Uc, nil) =:= 1) andalso
                                        (al_str(xa_air_inst_op(T0)) =:= "l.val.bits") andalso
                                        (xa_list_len(Ta0) =:= 1) andalso
                                        (xa_air_v_op_tag(al_car(Ta0)) =:= var) andalso
                                        (xa_air_v_op_arg1(al_car(Ta0)) =:= Tp) andalso
                                        (al_str(xa_air_inst_op(T1)) =:= "l.eq") andalso
                                        (xa_list_len(Ta1) =:= 2) andalso
                                        (xa_air_v_op_tag(al_nth(0, Ta1)) =:= var) andalso
                                        (xa_air_v_op_arg1(al_nth(0, Ta1)) =:= Eb) andalso
                                        (xa_air_v_op_tag(al_nth(1, Ta1)) =:= 'imm-i') andalso
                                        (xa_list_len(Tta) =:= 3) andalso
                                        (xa_air_v_op_tag(al_nth(0, Tta)) =:= var) andalso
                                        (xa_air_v_op_arg1(al_nth(0, Tta)) =:= Ce0) andalso
                                        al_null(al_nth(2, al_nth(1, Tta))) andalso
                                        al_null(al_nth(2, al_nth(2, Tta))));
                                false -> nil
                            end;
                        false -> nil
                    end,
                    Ch0Nm = case al_truthy(BtOk) of
                        true -> al_nth(1, al_nth(1, Tta));
                        false -> nil
                    end,
                    Cx1Nm = case al_truthy(BtOk) of
                        true -> al_nth(1, al_nth(2, Tta));
                        false -> nil
                    end,
                    MCh0 = case al_truthy(BtOk) of
                        true -> xa_be_wasm_dm_eq_br(maps:get(Ch0Nm, Bmap, nil), Lb, 16, Uc);
                        false -> nil
                    end,
                    MCx1 = case (not (MCh0 =:= nil orelse MCh0 =:= [])) of
                        true -> xa_be_wasm_dm_eq_br(maps:get(Cx1Nm, Bmap, nil), Eb, nil, Uc);
                        false -> nil
                    end,
                    Ch1Nm = case ((not (MCx1 =:= nil orelse MCx1 =:= [])) andalso (al_nth(2, MCx1) =:= ErrNm)) of
                        true -> al_nth(1, MCx1);
                        false -> nil
                    end,
                    MCh1 = case (Ch1Nm =:= nil orelse Ch1Nm =:= []) of
                        true -> nil;
                        false -> xa_be_wasm_dm_eq_br(maps:get(Ch1Nm, Bmap, nil), Lb, 16, Uc)
                    end,
                    Ma0 = case (MCh0 =:= nil orelse MCh0 =:= []) of
                        true -> nil;
                        false -> xa_be_wasm_gd_err_str(maps:get(al_nth(2, MCh0), Bmap, nil))
                    end,
                    Ma1 = case (MCh1 =:= nil orelse MCh1 =:= []) of
                        true -> nil;
                        false -> xa_be_wasm_gd_err_str(maps:get(al_nth(2, MCh1), Bmap, nil))
                    end,
                    case (al_truthy(Ma0) andalso (Ma1 =:= Ma0)) of
                        true ->
                            Arm0 = al_nth(1, MCh0),
                            Arm1 = al_nth(1, MCh1),
                            case ((Arm0 =:= Rt0Nm) orelse
                                (Arm0 =:= BtNm) orelse
                                (Arm0 =:= Ch0Nm) orelse
                                (Arm0 =:= Cx1Nm) orelse
                                (Arm0 =:= Ch1Nm) orelse
                                (Arm1 =:= Rt0Nm) orelse
                                (Arm1 =:= BtNm) orelse
                                (Arm1 =:= Ch0Nm) orelse
                                (Arm1 =:= Cx1Nm) orelse
                                (Arm1 =:= Ch1Nm)) of
                                true -> nil;
                                false ->
                                    [
                                        al_car(al_nth(1, Rt0)),
                                        al_car(A0),
                                        xa_air_v_op_arg1(al_nth(1, Ta1)),
                                        al_nth(0, MCx1),
                                        Ma0,
                                        Mf,
                                        Arm0,
                                        Arm1
                                    ]
                            end;
                        false -> nil
                    end;
                false -> nil
            end
    end.

%% Collapse 2-arm 1-field ADT `match` (`l.val.bits vlen; l.ge 8 -> rt_wasm_vref0 -> ==t0/==16 | ==t1/==16`)
%% into one `rt_wasm_match_adt2` call across `blks[bi..nb-1]`.
xa_be_wasm_gd_match2_blks(Blks, Bi, Nb, Entry, Bmap, Uc, InCnt, Vt, Nid, Acc) ->
    case (Bi >= Nb) of
        true -> [xa_air_list_to_vec(lists:reverse(Acc)), Vt, Nid];
        false ->
            B = xa_air_v_blk_at(Blks, Bi),
            Is = xa_air_blk_insts(B),
            Ni = xa_air_v_ninsts(Is),
            Tm = xa_air_blk_term(B),
            Ta = case ((not (Tm =:= nil orelse Tm =:= [])) andalso (al_str(xa_air_term_op(Tm)) =:= "br")) of
                true -> xa_air_term_args(Tm);
                false -> nil
            end,
            M2 = case (Ta =:= nil orelse Ta =:= []) of
                true -> nil;
                false -> xa_be_wasm_gd_match2_check(Is, Ni, Ta, Entry, Bmap, Uc, InCnt)
            end,
            case (M2 =:= nil orelse M2 =:= []) of
                true ->
                    xa_be_wasm_gd_match2_blks(
                        Blks,
                        al_wrap((Bi + 1)),
                        Nb,
                        Entry,
                        Bmap,
                        Uc,
                        InCnt,
                        Vt,
                        Nid,
                        al_cons(B, Acc)
                    );
                false ->
                    Tsrc = xa_air_term_src(Tm),
                    Vma = ("__wm2a_" ++ al_str(Nid)),
                    Vmf = ("__wm2f_" ++ al_str(Nid)),
                    Vr = ("__wm2r_" ++ al_str(Nid)),
                    Vc = ("__wm2c_" ++ al_str(Nid)),
                    P0 = xa_be_wasm_gd_prefix_rev(Is, 0, al_wrap((Ni - 2)), nil),
                    P1 = [xa_air_mk_inst([[Vc, "b1"]], "l.ne", [[var, Vr], ['imm-i', 0]], nil, Tsrc, nil) | [xa_air_mk_inst(
    [[Vr, "i64"]],
    "call.rt",
    [
        ['imm-sym', "rt_wasm_match_adt2"],
        al_nth(0, M2),
        al_nth(1, M2),
        ['imm-i', al_nth(2, M2)],
        ['imm-i', al_nth(3, M2)],
        [var, Vma],
        [var, Vmf]
    ],
    nil,
    Tsrc,
    nil
) | [xa_air_mk_inst([[Vmf, "val"]], "h.const", [['imm-data', al_nth(5, M2)]], nil, Tsrc, nil) | al_cons(xa_air_mk_inst([[Vma, "val"]], "h.const", [['imm-data', al_nth(4, M2)]], nil, Tsrc, nil), P0)]]],
                    Vt1 = al_put(al_put(al_put(al_put(Vt, Vma, [Vma, "val", nil]), Vmf, [Vmf, "val", nil]), Vr, [Vr, "i64", nil]), Vc, [Vc, "b1", nil]),
                    xa_be_wasm_gd_match2_blks(
                        Blks,
                        al_wrap((Bi + 1)),
                        Nb,
                        Entry,
                        Bmap,
                        Uc,
                        InCnt,
                        Vt1,
                        al_wrap((Nid + 1)),
                        al_cons(xa_air_mk_blk(
                            xa_air_blk_id(B),
                            xa_air_blk_name(B),
                            xa_air_blk_params(B),
                            xa_air_list_to_vec(lists:reverse(P1)),
                            xa_air_mk_term(
                                "br",
                                [[var, Vc], ['blk-ref', al_nth(6, M2), nil], ['blk-ref', al_nth(7, M2), nil]],
                                Tsrc,
                                nil
                            ),
                            xa_air_blk_attrs(B)
                        ), Acc)
                    )
            end
    end.

%% Scan `insts[i..n-1]` collecting `h.const (i k)` (`icm`), `l.load -5` (`hdrm`), `l.and 248` (`subm`),
%% `l.eq 104` (`s104m`), `l.val.bits` (`vbitsm`), `l.sar 3` of `val.bits` (`usarm`), and `l.fix.word` (`fixm`).
% local
xa_be_wasm_dm_scan_insts(Insts, I, N, Icm, Hdrm, Subm, S104m, Vbitsm, Usarm, Fixm) ->
    case (I >= N) of
        true -> [Icm, Hdrm, Subm, S104m, Vbitsm, Usarm, Fixm];
        false ->
            Ins = xa_air_v_inst_at(Insts, I),
            Op = al_str(xa_air_inst_op(Ins)),
            Dn = xa_be_wasm_gd_dst(Ins),
            A = xa_air_inst_args(Ins),
            Icm1 = case (al_truthy(Dn) andalso
                (Op =:= "h.const") andalso
                (xa_list_len(A) =:= 1) andalso
                (xa_air_v_op_tag(al_car(A)) =:= 'imm-i') andalso
                is_number(xa_air_v_op_arg1(al_car(A)))) of
                true -> al_put(Icm, Dn, xa_air_v_op_arg1(al_car(A)));
                false -> Icm
            end,
            Hdrm1 = case (al_truthy(Dn) andalso
                (Op =:= "l.load") andalso
                (xa_list_len(A) =:= 3) andalso
                (xa_air_v_op_arg1(al_nth(0, A)) =:= "i64") andalso
                (xa_air_v_op_tag(al_nth(1, A)) =:= var) andalso
                (xa_air_v_op_tag(al_nth(2, A)) =:= 'imm-i') andalso
                (xa_air_v_op_arg1(al_nth(2, A)) =:= -5)) of
                true -> al_put(Hdrm, Dn, xa_air_v_op_arg1(al_nth(1, A)));
                false -> Hdrm
            end,
            Subm1 = case (al_truthy(Dn) andalso
                (Op =:= "l.and") andalso
                (xa_list_len(A) =:= 2) andalso
                (xa_air_v_op_tag(al_nth(0, A)) =:= var) andalso
                (xa_air_v_op_tag(al_nth(1, A)) =:= 'imm-i') andalso
                (xa_air_v_op_arg1(al_nth(1, A)) =:= 248)) of
                true ->
                    V = maps:get(xa_air_v_op_arg1(al_nth(0, A)), Hdrm1, nil),
                    case (V =:= nil orelse V =:= []) of
                        true -> Subm;
                        false -> al_put(Subm, Dn, V)
                    end;
                false -> Subm
            end,
            S104m1 = case (al_truthy(Dn) andalso
                (Op =:= "l.eq") andalso
                (xa_list_len(A) =:= 2) andalso
                (xa_air_v_op_tag(al_nth(0, A)) =:= var) andalso
                (xa_air_v_op_tag(al_nth(1, A)) =:= 'imm-i') andalso
                (xa_air_v_op_arg1(al_nth(1, A)) =:= 104)) of
                true ->
                    V_1 = maps:get(xa_air_v_op_arg1(al_nth(0, A)), Subm1, nil),
                    case (V_1 =:= nil orelse V_1 =:= []) of
                        true -> S104m;
                        false -> al_put(S104m, Dn, V_1)
                    end;
                false -> S104m
            end,
            Vbitsm1 = case (al_truthy(Dn) andalso
                (Op =:= "l.val.bits") andalso
                (xa_list_len(A) =:= 1) andalso
                (xa_air_v_op_tag(al_car(A)) =:= var)) of
                true -> al_put(Vbitsm, Dn, xa_air_v_op_arg1(al_car(A)));
                false -> Vbitsm
            end,
            Usarm1 = case (al_truthy(Dn) andalso
                (Op =:= "l.sar") andalso
                (xa_list_len(A) =:= 2) andalso
                (xa_air_v_op_tag(al_nth(0, A)) =:= var) andalso
                (xa_air_v_op_tag(al_nth(1, A)) =:= 'imm-i') andalso
                (xa_air_v_op_arg1(al_nth(1, A)) =:= 3)) of
                true ->
                    V_2 = maps:get(xa_air_v_op_arg1(al_nth(0, A)), Vbitsm1, nil),
                    case (V_2 =:= nil orelse V_2 =:= []) of
                        true -> Usarm;
                        false -> al_put(Usarm, Dn, V_2)
                    end;
                false -> Usarm
            end,
            Fixm1 = case (al_truthy(Dn) andalso
                (Op =:= "l.fix.word") andalso
                (xa_list_len(A) =:= 1) andalso
                (xa_air_v_op_tag(al_car(A)) =:= var)) of
                true -> al_put(Fixm, Dn, xa_air_v_op_arg1(al_car(A)));
                false -> Fixm
            end,
            xa_be_wasm_dm_scan_insts(
                Insts,
                al_wrap((I + 1)),
                N,
                Icm1,
                Hdrm1,
                Subm1,
                S104m1,
                Vbitsm1,
                Usarm1,
                Fixm1
            )
    end.

%% Collect `(list icm hdrm subm s104m vbitsm usarm fixm)` across blocks `blks[bi..nb-1]`.
% local
xa_be_wasm_dm_scan_blks(Blks, Bi, Nb, Icm, Hdrm, Subm, S104m, Vbitsm, Usarm, Fixm) ->
    case (Bi >= Nb) of
        true -> [Icm, Hdrm, Subm, S104m, Vbitsm, Usarm, Fixm];
        false ->
            Is = xa_air_blk_insts(xa_air_v_blk_at(Blks, Bi)),
            R = xa_be_wasm_dm_scan_insts(Is, 0, xa_air_v_ninsts(Is), Icm, Hdrm, Subm, S104m, Vbitsm, Usarm, Fixm),
            xa_be_wasm_dm_scan_blks(
                Blks,
                al_wrap((Bi + 1)),
                Nb,
                al_nth(0, R),
                al_nth(1, R),
                al_nth(2, R),
                al_nth(3, R),
                al_nth(4, R),
                al_nth(5, R),
                al_nth(6, R)
            )
    end.

%% Match `b_104` / `b_raw` blocks of a `vec-len` diamond for `v` -> `j` with exact 1-arg joins and no escaping defs.
% local
xa_be_wasm_dm_veclen_arms_p(B104, Braw, V, Hv, J, Uc) ->
    case ((B104 =:= nil orelse B104 =:= []) orelse
        (Braw =:= nil orelse Braw =:= []) orelse
        al_pairp(xa_air_blk_params(B104)) orelse
        al_pairp(xa_air_blk_params(Braw)) orelse
        al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(B104), "handler")) orelse
        al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(Braw), "handler")) orelse
        (not (xa_air_v_ninsts(xa_air_blk_insts(B104)) =:= 3)) orelse
        (not (xa_air_v_ninsts(xa_air_blk_insts(Braw)) =:= 3))) of
        true -> nil;
        false ->
            Is1 = xa_air_blk_insts(B104),
            Tm1 = xa_air_blk_term(B104),
            Is2 = xa_air_blk_insts(Braw),
            Tm2 = xa_air_blk_term(Braw),
            P0 = xa_air_v_inst_at(Is1, 0),
            P1 = xa_air_v_inst_at(Is1, 1),
            P2 = xa_air_v_inst_at(Is1, 2),
            Q0 = xa_air_v_inst_at(Is2, 0),
            Q1 = xa_air_v_inst_at(Is2, 1),
            Q2 = xa_air_v_inst_at(Is2, 2),
            D0 = xa_be_wasm_gd_dst(P0),
            D1 = xa_be_wasm_gd_dst(P1),
            D2 = xa_be_wasm_gd_dst(P2),
            E0 = xa_be_wasm_gd_dst(Q0),
            E1 = xa_be_wasm_gd_dst(Q1),
            E2 = xa_be_wasm_gd_dst(Q2),
            T1a = case ((not (Tm1 =:= nil orelse Tm1 =:= [])) andalso (al_str(xa_air_term_op(Tm1)) =:= "jump")) of
                true -> xa_air_term_args(Tm1);
                false -> nil
            end,
            T2a = case ((not (Tm2 =:= nil orelse Tm2 =:= [])) andalso (al_str(xa_air_term_op(Tm2)) =:= "jump")) of
                true -> xa_air_term_args(Tm2);
                false -> nil
            end,
            case al_truthy(D0) of
                true ->
                    case al_truthy(D1) of
                        true ->
                            case al_truthy(D2) of
                                true ->
                                    case al_truthy(E0) of
                                        true ->
                                            case al_truthy(E1) of
                                                true ->
                                                    case al_truthy(E2) of
                                                        true ->
                                                            ((maps:get(D0, Uc, nil) =:= 1) andalso
                                                                (maps:get(D1, Uc, nil) =:= 1) andalso
                                                                (maps:get(D2, Uc, nil) =:= 1) andalso
                                                                (maps:get(E0, Uc, nil) =:= 1) andalso
                                                                (maps:get(E1, Uc, nil) =:= 1) andalso
                                                                (maps:get(E2, Uc, nil) =:= 1) andalso
                                                                (al_str(xa_air_inst_op(P0)) =:= "l.load") andalso
                                                                (xa_list_len(xa_air_inst_args(P0)) =:= 3) andalso
                                                                (xa_air_v_op_arg1(al_nth(0, xa_air_inst_args(P0))) =:= "i64") andalso
                                                                (xa_air_v_op_tag(al_nth(1, xa_air_inst_args(P0))) =:= var) andalso
                                                                (xa_air_v_op_arg1(al_nth(1, xa_air_inst_args(P0))) =:= V) andalso
                                                                (xa_air_v_op_tag(al_nth(2, xa_air_inst_args(P0))) =:= 'imm-i') andalso
                                                                (xa_air_v_op_arg1(al_nth(2, xa_air_inst_args(P0))) =:= 3) andalso
                                                                (al_str(xa_air_inst_op(P1)) =:= "l.shl") andalso
                                                                (xa_list_len(xa_air_inst_args(P1)) =:= 2) andalso
                                                                (xa_air_v_op_tag(al_nth(0, xa_air_inst_args(P1))) =:= var) andalso
                                                                (xa_air_v_op_arg1(al_nth(0, xa_air_inst_args(P1))) =:= D0) andalso
                                                                (xa_air_v_op_tag(al_nth(1, xa_air_inst_args(P1))) =:= 'imm-i') andalso
                                                                (xa_air_v_op_arg1(al_nth(1, xa_air_inst_args(P1))) =:= 3) andalso
                                                                (al_str(xa_air_inst_op(P2)) =:= "l.fix.word") andalso
                                                                (xa_list_len(xa_air_inst_args(P2)) =:= 1) andalso
                                                                (xa_air_v_op_tag(al_car(xa_air_inst_args(P2))) =:= var) andalso
                                                                (xa_air_v_op_arg1(al_car(xa_air_inst_args(P2))) =:= D1) andalso
                                                                (xa_list_len(T1a) =:= 1) andalso
                                                                (al_car(al_car(T1a)) =:= 'blk-ref') andalso
                                                                (al_nth(1, al_car(T1a)) =:= J) andalso
                                                                (xa_list_len(al_nth(2, al_car(T1a))) =:= 1) andalso
                                                                (xa_air_v_op_tag(al_car(al_nth(2, al_car(T1a)))) =:= var) andalso
                                                                (xa_air_v_op_arg1(al_car(al_nth(2, al_car(T1a)))) =:= D2) andalso
                                                                (al_str(xa_air_inst_op(Q0)) =:= "l.shr") andalso
                                                                (xa_list_len(xa_air_inst_args(Q0)) =:= 2) andalso
                                                                (xa_air_v_op_tag(al_nth(0, xa_air_inst_args(Q0))) =:= var) andalso
                                                                (xa_air_v_op_arg1(al_nth(0, xa_air_inst_args(Q0))) =:= Hv) andalso
                                                                (xa_air_v_op_tag(al_nth(1, xa_air_inst_args(Q0))) =:= 'imm-i') andalso
                                                                (xa_air_v_op_arg1(al_nth(1, xa_air_inst_args(Q0))) =:= 8) andalso
                                                                (al_str(xa_air_inst_op(Q1)) =:= "l.sub") andalso
                                                                (xa_list_len(xa_air_inst_args(Q1)) =:= 2) andalso
                                                                (xa_air_v_op_tag(al_nth(0, xa_air_inst_args(Q1))) =:= var) andalso
                                                                (xa_air_v_op_arg1(al_nth(0, xa_air_inst_args(Q1))) =:= E0) andalso
                                                                (xa_air_v_op_tag(al_nth(1, xa_air_inst_args(Q1))) =:= 'imm-i') andalso
                                                                (xa_air_v_op_arg1(al_nth(1, xa_air_inst_args(Q1))) =:= 8) andalso
                                                                (al_str(xa_air_inst_op(Q2)) =:= "l.fix.word") andalso
                                                                (xa_list_len(xa_air_inst_args(Q2)) =:= 1) andalso
                                                                (xa_air_v_op_tag(al_car(xa_air_inst_args(Q2))) =:= var) andalso
                                                                (xa_air_v_op_arg1(al_car(xa_air_inst_args(Q2))) =:= E1) andalso
                                                                (xa_list_len(T2a) =:= 1) andalso
                                                                (al_car(al_car(T2a)) =:= 'blk-ref') andalso
                                                                (al_nth(1, al_car(T2a)) =:= J) andalso
                                                                (xa_list_len(al_nth(2, al_car(T2a))) =:= 1) andalso
                                                                (xa_air_v_op_tag(al_car(al_nth(2, al_car(T2a)))) =:= var) andalso
                                                                (xa_air_v_op_arg1(al_car(al_nth(2, al_car(T2a)))) =:= E2));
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
    end.

%% Return byte width (`1`/`2`/`4`/`8`) for the 4 FBIP strbuf scalar push runtime helpers, else 0.
% local
xa_be_wasm_dm_sbpush_width(Rnm) ->
    case (Rnm =:= "rt_fbip_strbuf_push_byte") of
        true -> 1;
        false -> case (Rnm =:= "rt_fbip_strbuf_push_u16") of
            true -> 2;
            false -> case (Rnm =:= "rt_fbip_strbuf_push_u32") of
                true -> 4;
                false -> case (Rnm =:= "rt_fbip_strbuf_push_u64") of
                    true -> 8;
                    false -> 0
                end
            end
        end
    end.

%% Verify `sis[0..r-end-1]` computes `raw-op == sar(val.bits(xv), 3)` with zero extra instructions or escaping defs.
% local
xa_be_wasm_dm_sbpush_raw_p(Sis, REnd, RawOp, Xv, Xc, Uc, Vbitsm, Usarm, Fixm) ->
    case (REnd =:= 0) of
        true -> (((xa_air_v_op_tag(RawOp) =:= 'imm-i') andalso
                (not (Xc =:= nil orelse Xc =:= [])) andalso
                (xa_air_v_op_arg1(RawOp) =:= Xc)) orelse
            ((xa_air_v_op_tag(RawOp) =:= var) andalso
                (maps:get(xa_air_v_op_arg1(RawOp), Usarm, nil) =:= Xv)));
        false -> case (REnd =:= 1) of
            true -> I0 = xa_air_v_inst_at(Sis, 0),
            Rv = xa_be_wasm_gd_dst(I0),
            A0 = xa_air_inst_args(I0),
            case al_truthy(Rv) of
                true ->
                    case (maps:get(Rv, Uc, nil) =:= 1) of
                        true ->
                            case (xa_air_v_op_tag(RawOp) =:= var) of
                                true ->
                                    case (xa_air_v_op_arg1(RawOp) =:= Rv) of
                                        true ->
                                            case (al_str(xa_air_inst_op(I0)) =:= "l.sar") of
                                                true ->
                                                    case (xa_list_len(A0) =:= 2) of
                                                        true ->
                                                            case (xa_air_v_op_tag(al_nth(0, A0)) =:= var) of
                                                                true ->
                                                                    case al_truthy(begin
                                                                        Xw = xa_air_v_op_arg1(al_nth(0, A0)),
                                                                        ((maps:get(Xw, Vbitsm, nil) =:= Xv) orelse (maps:get(Xv, Fixm, nil) =:= Xw))
                                                                    end) of
                                                                        true ->
                                                                            ((xa_air_v_op_tag(al_nth(1, A0)) =:= 'imm-i') andalso (xa_air_v_op_arg1(al_nth(1, A0)) =:= 3));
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
            false -> case (REnd =:= 2) of
                true -> I0_1 = xa_air_v_inst_at(Sis, 0),
                I1 = xa_air_v_inst_at(Sis, 1),
                Xw_1 = xa_be_wasm_gd_dst(I0_1),
                Rv_1 = xa_be_wasm_gd_dst(I1),
                A0_1 = xa_air_inst_args(I0_1),
                A1 = xa_air_inst_args(I1),
                case al_truthy(Xw_1) of
                    true ->
                        case al_truthy(Rv_1) of
                            true ->
                                ((maps:get(Xw_1, Uc, nil) =:= 1) andalso
                                    (maps:get(Rv_1, Uc, nil) =:= 1) andalso
                                    (xa_air_v_op_tag(RawOp) =:= var) andalso
                                    (xa_air_v_op_arg1(RawOp) =:= Rv_1) andalso
                                    (al_str(xa_air_inst_op(I0_1)) =:= "l.val.bits") andalso
                                    (xa_list_len(A0_1) =:= 1) andalso
                                    (xa_air_v_op_tag(al_car(A0_1)) =:= var) andalso
                                    (xa_air_v_op_arg1(al_car(A0_1)) =:= Xv) andalso
                                    (al_str(xa_air_inst_op(I1)) =:= "l.sar") andalso
                                    (xa_list_len(A1) =:= 2) andalso
                                    (xa_air_v_op_tag(al_nth(0, A1)) =:= var) andalso
                                    (xa_air_v_op_arg1(al_nth(0, A1)) =:= Xw_1) andalso
                                    (xa_air_v_op_tag(al_nth(1, A1)) =:= 'imm-i') andalso
                                    (xa_air_v_op_arg1(al_nth(1, A1)) =:= 3));
                            false -> nil
                        end;
                    false -> nil
                end;
                false -> nil
            end
        end
    end.

%% Verify every instruction, store width/address/payload, length bump, and join edge of fast strbuf store block `bst`.
% local
xa_be_wasm_dm_sbpush_store_p(Bst, Sb, Xv, Nr, Endr, K, J, Ex, Uc, Icm, Vbitsm, Usarm, Fixm) ->
    case ((Bst =:= nil orelse Bst =:= []) orelse
        al_pairp(xa_air_blk_params(Bst)) orelse
        al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(Bst), "handler"))) of
        true -> nil;
        false ->
            Sis = xa_air_blk_insts(Bst),
            Sni = xa_air_v_ninsts(Sis),
            Stm = xa_air_blk_term(Bst),
            Sta = case ((not (Stm =:= nil orelse Stm =:= [])) andalso (al_str(xa_air_term_op(Stm)) =:= "jump")) of
                true -> xa_air_term_args(Stm);
                false -> nil
            end,
            Ja = case ((xa_list_len(Sta) =:= 1) andalso
                (al_car(al_car(Sta)) =:= 'blk-ref') andalso
                (al_nth(1, al_car(Sta)) =:= J)) of
                true -> al_nth(2, al_car(Sta));
                false -> nil
            end,
            JaOk = case (is_list(Ja) andalso Ja =/= []) of
                true ->
                    case (xa_air_v_op_tag(al_car(Ja)) =:= var) of
                        true ->
                            case (xa_air_v_op_arg1(al_car(Ja)) =:= Sb) of
                                true ->
                                    case (Ex =:= nil orelse Ex =:= []) of
                                        true -> al_null(al_cdr(Ja));
                                        false ->
                                            ((xa_list_len(Ja) =:= 2) andalso
                                                (xa_air_v_op_tag(al_nth(1, Ja)) =:= 'imm-i') andalso
                                                (xa_air_v_op_arg1(al_nth(1, Ja)) =:= 1))
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end,
            StLen = case (al_truthy(JaOk) andalso (Sni >= 2)) of
                true -> xa_air_v_inst_at(Sis, al_wrap((Sni - 1)));
                false -> nil
            end,
            La = case (StLen =:= nil orelse StLen =:= []) of
                true -> nil;
                false -> xa_air_inst_args(StLen)
            end,
            N1 = case ((not (StLen =:= nil orelse StLen =:= [])) andalso
                al_null(xa_air_inst_dsts(StLen)) andalso
                (al_str(xa_air_inst_op(StLen)) =:= "l.store") andalso
                (xa_list_len(La) =:= 4) andalso
                (xa_air_v_op_arg1(al_nth(0, La)) =:= "i64") andalso
                (xa_air_v_op_tag(al_nth(1, La)) =:= var) andalso
                (xa_air_v_op_arg1(al_nth(1, La)) =:= Sb) andalso
                (xa_air_v_op_tag(al_nth(2, La)) =:= 'imm-i') andalso
                (xa_air_v_op_arg1(al_nth(2, La)) =:= 3) andalso
                (xa_air_v_op_tag(al_nth(3, La)) =:= var)) of
                true -> xa_air_v_op_arg1(al_nth(3, La));
                false -> nil
            end,
            Si = case (N1 =:= nil orelse N1 =:= []) of
                true -> -1;
                false -> case ((not (Endr =:= nil orelse Endr =:= [])) andalso
                    (N1 =:= Endr) andalso
                    (maps:get(Nr, Uc, nil) =:= 2) andalso
                    (maps:get(Endr, Uc, nil) =:= 2)) of
                    true -> al_wrap((Sni - 2));
                    false -> case ((Sni >= 3) andalso
                        (maps:get(Nr, Uc, nil) =:= 3) andalso
                        ((Endr =:= nil orelse Endr =:= []) orelse (maps:get(Endr, Uc, nil) =:= 1))) of
                        true -> Ai = xa_air_v_inst_at(Sis, al_wrap((Sni - 2))),
                        Aa = xa_air_inst_args(Ai),
                        case ((xa_be_wasm_gd_dst(Ai) =:= N1) andalso
                            (maps:get(N1, Uc, nil) =:= 1) andalso
                            (al_str(xa_air_inst_op(Ai)) =:= "l.add") andalso
                            (xa_list_len(Aa) =:= 2) andalso
                            (xa_air_v_op_tag(al_nth(0, Aa)) =:= var) andalso
                            (xa_air_v_op_arg1(al_nth(0, Aa)) =:= Nr) andalso
                            (xa_air_v_op_tag(al_nth(1, Aa)) =:= 'imm-i') andalso
                            (xa_air_v_op_arg1(al_nth(1, Aa)) =:= K)) of
                            true -> al_wrap((Sni - 3));
                            false -> -1
                        end;
                        false -> -1
                    end
                end
            end,
            Sty = case (K =:= 1) of
                true -> "i8";
                false -> case (K =:= 2) of
                    true -> "i16";
                    false -> case (K =:= 4) of
                        true -> "i32";
                        false -> "i64"
                    end
                end
            end,
            StV = case (Si >= 0) of
                true -> xa_air_v_inst_at(Sis, Si);
                false -> nil
            end,
            Va = case (StV =:= nil orelse StV =:= []) of
                true -> nil;
                false -> xa_air_inst_args(StV)
            end,
            case ((not (StV =:= nil orelse StV =:= [])) andalso
                al_null(xa_air_inst_dsts(StV)) andalso
                (al_str(xa_air_inst_op(StV)) =:= "l.storex") andalso
                (xa_list_len(Va) =:= 6) andalso
                (xa_air_v_op_arg1(al_nth(0, Va)) =:= Sty) andalso
                (xa_air_v_op_tag(al_nth(1, Va)) =:= var) andalso
                (xa_air_v_op_arg1(al_nth(1, Va)) =:= Sb) andalso
                (xa_air_v_op_tag(al_nth(2, Va)) =:= var) andalso
                (xa_air_v_op_arg1(al_nth(2, Va)) =:= Nr) andalso
                (xa_air_v_op_tag(al_nth(3, Va)) =:= 'imm-i') andalso
                (xa_air_v_op_arg1(al_nth(3, Va)) =:= 1) andalso
                (xa_air_v_op_tag(al_nth(4, Va)) =:= 'imm-i') andalso
                (xa_air_v_op_arg1(al_nth(4, Va)) =:= 19)) of
                true ->
                    Vop = al_nth(5, Va),
                    Xc = maps:get(Xv, Icm, nil),
                    case (K =:= 8) of
                        true -> xa_be_wasm_dm_sbpush_raw_p(Sis, Si, Vop, Xv, Xc, Uc, Vbitsm, Usarm, Fixm);
                        false -> case ((Si =:= 0) andalso
                            (xa_air_v_op_tag(Vop) =:= 'imm-i') andalso
                            (not (Xc =:= nil orelse Xc =:= []))) of
                            true -> Mask = case (K =:= 1) of
                                true -> 255;
                                false -> case (K =:= 2) of
                                    true -> 65535;
                                    false -> 4294967295
                                end
                            end,
                            ((xa_air_v_op_arg1(Vop) band Mask) =:= (Xc band Mask));
                            false -> case (Si >= 1) of
                                true -> Ti = xa_air_v_inst_at(Sis, al_wrap((Si - 1))),
                                Tr = xa_be_wasm_gd_dst(Ti),
                                Ta = xa_air_inst_args(Ti),
                                case al_truthy(Tr) of
                                    true ->
                                        case (maps:get(Tr, Uc, nil) =:= 1) of
                                            true ->
                                                case (xa_air_v_op_tag(Vop) =:= var) of
                                                    true ->
                                                        case (xa_air_v_op_arg1(Vop) =:= Tr) of
                                                            true ->
                                                                case (al_str(xa_air_inst_op(Ti)) =:= "l.trunc") of
                                                                    true ->
                                                                        case (xa_list_len(Ta) =:= 2) of
                                                                            true ->
                                                                                case (xa_air_v_op_arg1(al_nth(0, Ta)) =:= Sty) of
                                                                                    true ->
                                                                                        xa_be_wasm_dm_sbpush_raw_p(Sis, al_wrap((Si - 1)), al_nth(1, Ta), Xv, Xc, Uc, Vbitsm, Usarm, Fixm);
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
                        end
                    end;
                false -> nil
            end
    end.

%% Verify ownership probe block `bw` (`[val.bits sb;] sub 5; rt_w1d_vec_writable; ne 0; br bcap bc`); return `bcap-nm` or nil.
% local
xa_be_wasm_dm_sbpush_own(Bw, BcNm, Sb, Uc, Vbitsm) ->
    Wni = case ((Bw =:= nil orelse Bw =:= []) orelse
        al_pairp(xa_air_blk_params(Bw)) orelse
        al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(Bw), "handler"))) of
        true -> -1;
        false -> xa_air_v_ninsts(xa_air_blk_insts(Bw))
    end,
    case ((not (Wni =:= 3)) andalso (not (Wni =:= 4))) of
        true -> nil;
        false ->
            Wis = xa_air_blk_insts(Bw),
            O = al_wrap((Wni - 3)),
            W0 = xa_air_v_inst_at(Wis, 0),
            Wsub = xa_air_v_inst_at(Wis, O),
            Wcall = xa_air_v_inst_at(Wis, al_wrap((O + 1))),
            Wne = xa_air_v_inst_at(Wis, al_wrap((O + 2))),
            Dsub = xa_be_wasm_gd_dst(Wsub),
            Dcall = xa_be_wasm_gd_dst(Wcall),
            Dne = xa_be_wasm_gd_dst(Wne),
            Asub = xa_air_inst_args(Wsub),
            Acall = xa_air_inst_args(Wcall),
            Ane = xa_air_inst_args(Wne),
            Wtm = xa_air_blk_term(Bw),
            Wta = case ((not (Wtm =:= nil orelse Wtm =:= [])) andalso (al_str(xa_air_term_op(Wtm)) =:= "br")) of
                true -> xa_air_term_args(Wtm);
                false -> nil
            end,
            VwOk = case (Wni =:= 4) of
                true ->
                    D0 = xa_be_wasm_gd_dst(W0),
                    A0 = xa_air_inst_args(W0),
                    case al_truthy(D0) of
                        true ->
                            ((maps:get(D0, Uc, nil) =:= 1) andalso
                                (al_str(xa_air_inst_op(W0)) =:= "l.val.bits") andalso
                                (xa_list_len(A0) =:= 1) andalso
                                (xa_air_v_op_tag(al_car(A0)) =:= var) andalso
                                (xa_air_v_op_arg1(al_car(A0)) =:= Sb) andalso
                                (xa_air_v_op_tag(al_nth(0, Asub)) =:= var) andalso
                                (xa_air_v_op_arg1(al_nth(0, Asub)) =:= D0));
                        false -> nil
                    end;
                false ->
                    ((xa_air_v_op_tag(al_nth(0, Asub)) =:= var) andalso
                        (maps:get(xa_air_v_op_arg1(al_nth(0, Asub)), Vbitsm, nil) =:= Sb))
            end,
            case (al_truthy(VwOk) andalso
                al_truthy(Dsub) andalso
                al_truthy(Dcall) andalso
                al_truthy(Dne) andalso
                (maps:get(Dsub, Uc, nil) =:= 1) andalso
                (maps:get(Dcall, Uc, nil) =:= 1) andalso
                (maps:get(Dne, Uc, nil) =:= 1) andalso
                (al_str(xa_air_inst_op(Wsub)) =:= "l.sub") andalso
                (xa_list_len(Asub) =:= 2) andalso
                (xa_air_v_op_tag(al_nth(1, Asub)) =:= 'imm-i') andalso
                (xa_air_v_op_arg1(al_nth(1, Asub)) =:= 5) andalso
                (al_str(xa_air_inst_op(Wcall)) =:= "call.rt") andalso
                (xa_list_len(Acall) =:= 2) andalso
                (xa_air_v_op_tag(al_nth(0, Acall)) =:= 'imm-sym') andalso
                (al_str(xa_air_v_op_arg1(al_nth(0, Acall))) =:= "rt_w1d_vec_writable") andalso
                (xa_air_v_op_tag(al_nth(1, Acall)) =:= var) andalso
                (xa_air_v_op_arg1(al_nth(1, Acall)) =:= Dsub) andalso
                (al_str(xa_air_inst_op(Wne)) =:= "l.ne") andalso
                (xa_list_len(Ane) =:= 2) andalso
                (xa_air_v_op_tag(al_nth(0, Ane)) =:= var) andalso
                (xa_air_v_op_arg1(al_nth(0, Ane)) =:= Dcall) andalso
                (xa_air_v_op_tag(al_nth(1, Ane)) =:= 'imm-i') andalso
                (xa_air_v_op_arg1(al_nth(1, Ane)) =:= 0) andalso
                (xa_list_len(Wta) =:= 3) andalso
                (xa_air_v_op_tag(al_nth(0, Wta)) =:= var) andalso
                (xa_air_v_op_arg1(al_nth(0, Wta)) =:= Dne) andalso
                al_null(al_nth(2, al_nth(1, Wta))) andalso
                (al_nth(1, al_nth(2, Wta)) =:= BcNm) andalso
                al_null(al_nth(2, al_nth(2, Wta)))) of
                true -> al_nth(1, al_nth(1, Wta));
                false -> nil
            end
    end.

%% Verify full `bw -> bcap -> bst -> jump j (sb [1])` body of a `strbuf-push-{byte,u16,u32,u64}` diamond; return `bcap-nm` or nil.
% local
xa_be_wasm_dm_sbpush_body(BwNm, BcNm, K, Sb, Xv, J, Ex, Bmap, Uc, Icm, Vbitsm, Usarm, Fixm) ->
    Jb = maps:get(J, Bmap, nil),
    Jps = case (Jb =:= nil orelse Jb =:= []) of
        true -> nil;
        false -> xa_air_blk_params(Jb)
    end,
    JpOk = case (not (Jb =:= nil orelse Jb =:= [])) of
        true ->
            case (Ex =:= nil orelse Ex =:= []) of
                true -> (xa_list_len(Jps) =:= 1);
                false ->
                    case (xa_list_len(Jps) =:= 2) of
                        true ->
                            case (al_nth(1, al_nth(1, Jps)) =:= "i64") of
                                true ->
                                    string_eq_at(al_car(al_nth(1, Jps)), 0, "pwf_");
                                false -> nil
                            end;
                        false -> nil
                    end
            end;
        false -> nil
    end,
    BcapNm = case al_truthy(JpOk) of
        true -> xa_be_wasm_dm_sbpush_own(maps:get(BwNm, Bmap, nil), BcNm, Sb, Uc, Vbitsm);
        false -> nil
    end,
    Bc = case (BcapNm =:= nil orelse BcapNm =:= []) of
        true -> nil;
        false -> maps:get(BcapNm, Bmap, nil)
    end,
    Cni = case ((Bc =:= nil orelse Bc =:= []) orelse
        al_pairp(xa_air_blk_params(Bc)) orelse
        al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(Bc), "handler"))) of
        true -> -1;
        false -> xa_air_v_ninsts(xa_air_blk_insts(Bc))
    end,
    WantCni = case (K =:= 1) of
        true -> 3;
        false -> 4
    end,
    case (not (Cni =:= WantCni)) of
        true -> nil;
        false ->
            Cis = xa_air_blk_insts(Bc),
            C0 = xa_air_v_inst_at(Cis, 0),
            C1 = xa_air_v_inst_at(Cis, 1),
            Nr = xa_be_wasm_gd_dst(C0),
            Cap = xa_be_wasm_gd_dst(C1),
            A0 = xa_air_inst_args(C0),
            A1 = xa_air_inst_args(C1),
            Ctm = xa_air_blk_term(Bc),
            Cta = case ((not (Ctm =:= nil orelse Ctm =:= [])) andalso (al_str(xa_air_term_op(Ctm)) =:= "br")) of
                true -> xa_air_term_args(Ctm);
                false -> nil
            end,
            HdrOk = case al_truthy(Nr) of
                true ->
                    case al_truthy(Cap) of
                        true ->
                            ((maps:get(Cap, Uc, nil) =:= 1) andalso
                                (al_str(xa_air_inst_op(C0)) =:= "l.load") andalso
                                (xa_list_len(A0) =:= 3) andalso
                                (xa_air_v_op_arg1(al_nth(0, A0)) =:= "i64") andalso
                                (xa_air_v_op_tag(al_nth(1, A0)) =:= var) andalso
                                (xa_air_v_op_arg1(al_nth(1, A0)) =:= Sb) andalso
                                (xa_air_v_op_tag(al_nth(2, A0)) =:= 'imm-i') andalso
                                (xa_air_v_op_arg1(al_nth(2, A0)) =:= 3) andalso
                                (al_str(xa_air_inst_op(C1)) =:= "l.load") andalso
                                (xa_list_len(A1) =:= 3) andalso
                                (xa_air_v_op_arg1(al_nth(0, A1)) =:= "i64") andalso
                                (xa_air_v_op_tag(al_nth(1, A1)) =:= var) andalso
                                (xa_air_v_op_arg1(al_nth(1, A1)) =:= Sb) andalso
                                (xa_air_v_op_tag(al_nth(2, A1)) =:= 'imm-i') andalso
                                (xa_air_v_op_arg1(al_nth(2, A1)) =:= 11) andalso
                                (xa_list_len(Cta) =:= 3) andalso
                                (xa_air_v_op_tag(al_nth(0, Cta)) =:= var) andalso
                                al_null(al_nth(2, al_nth(1, Cta))) andalso
                                (al_nth(1, al_nth(2, Cta)) =:= BcNm) andalso
                                al_null(al_nth(2, al_nth(2, Cta))));
                        false -> nil
                    end;
                false -> nil
            end,
            CapRes = case (not al_truthy(HdrOk)) of
                true -> nil;
                false -> case (K =:= 1) of
                    true -> C2 = xa_air_v_inst_at(Cis, 2),
                    Cc = xa_be_wasm_gd_dst(C2),
                    A2 = xa_air_inst_args(C2),
                    case (al_truthy(Cc) andalso
                        (maps:get(Cc, Uc, nil) =:= 1) andalso
                        (xa_air_v_op_arg1(al_nth(0, Cta)) =:= Cc) andalso
                        (al_str(xa_air_inst_op(C2)) =:= "l.ult") andalso
                        (xa_list_len(A2) =:= 2) andalso
                        (xa_air_v_op_tag(al_nth(0, A2)) =:= var) andalso
                        (xa_air_v_op_arg1(al_nth(0, A2)) =:= Nr) andalso
                        (xa_air_v_op_tag(al_nth(1, A2)) =:= var) andalso
                        (xa_air_v_op_arg1(al_nth(1, A2)) =:= Cap)) of
                        true -> [true];
                        false -> nil
                    end;
                    false -> C2_1 = xa_air_v_inst_at(Cis, 2),
                    C3 = xa_air_v_inst_at(Cis, 3),
                    Endr = xa_be_wasm_gd_dst(C2_1),
                    Cc_1 = xa_be_wasm_gd_dst(C3),
                    A2_1 = xa_air_inst_args(C2_1),
                    A3 = xa_air_inst_args(C3),
                    case (al_truthy(Endr) andalso
                        al_truthy(Cc_1) andalso
                        (maps:get(Cc_1, Uc, nil) =:= 1) andalso
                        (xa_air_v_op_arg1(al_nth(0, Cta)) =:= Cc_1) andalso
                        (al_str(xa_air_inst_op(C2_1)) =:= "l.add") andalso
                        (xa_list_len(A2_1) =:= 2) andalso
                        (xa_air_v_op_tag(al_nth(0, A2_1)) =:= var) andalso
                        (xa_air_v_op_arg1(al_nth(0, A2_1)) =:= Nr) andalso
                        (xa_air_v_op_tag(al_nth(1, A2_1)) =:= 'imm-i') andalso
                        (xa_air_v_op_arg1(al_nth(1, A2_1)) =:= K) andalso
                        (al_str(xa_air_inst_op(C3)) =:= "l.ule") andalso
                        (xa_list_len(A3) =:= 2) andalso
                        (xa_air_v_op_tag(al_nth(0, A3)) =:= var) andalso
                        (xa_air_v_op_arg1(al_nth(0, A3)) =:= Endr) andalso
                        (xa_air_v_op_tag(al_nth(1, A3)) =:= var) andalso
                        (xa_air_v_op_arg1(al_nth(1, A3)) =:= Cap)) of
                        true -> al_cons(true, Endr);
                        false -> nil
                    end
                end
            end,
            case ((not (CapRes =:= nil orelse CapRes =:= [])) andalso
                al_truthy(xa_be_wasm_dm_sbpush_store_p(
                    maps:get(al_nth(1, al_nth(1, Cta)), Bmap, nil),
                    Sb,
                    Xv,
                    Nr,
                    al_cdr(CapRes),
                    K,
                    J,
                    Ex,
                    Uc,
                    Icm,
                    Vbitsm,
                    Usarm,
                    Fixm
                ))) of
                true -> BcapNm;
                false -> nil
            end
    end.

%% True when `i0`/`i1` are `sv = l.tc.load sandbox; cv = l.ne sv 2` with `cv == cn` and single uses.
% local
xa_be_wasm_dm_sandbox_pair_p(I0, I1, Cn, Uc) ->
    Sv = xa_be_wasm_gd_dst(I0),
    Cv = xa_be_wasm_gd_dst(I1),
    A0 = xa_air_inst_args(I0),
    A1 = xa_air_inst_args(I1),
    case al_truthy(Sv) of
        true ->
            case al_truthy(Cv) of
                true ->
                    ((Cv =:= Cn) andalso
                        (maps:get(Sv, Uc, nil) =:= 1) andalso
                        (maps:get(Cv, Uc, nil) =:= 1) andalso
                        (al_str(xa_air_inst_op(I0)) =:= "l.tc.load") andalso
                        (xa_list_len(A0) =:= 2) andalso
                        (xa_air_v_op_arg1(al_nth(0, A0)) =:= "i64") andalso
                        (xa_air_v_op_tag(al_nth(1, A0)) =:= 'imm-sym') andalso
                        (al_str(xa_air_v_op_arg1(al_nth(1, A0))) =:= "sandbox") andalso
                        (al_str(xa_air_inst_op(I1)) =:= "l.ne") andalso
                        (xa_list_len(A1) =:= 2) andalso
                        (xa_air_v_op_tag(al_nth(0, A1)) =:= var) andalso
                        (xa_air_v_op_arg1(al_nth(0, A1)) =:= Sv) andalso
                        (xa_air_v_op_tag(al_nth(1, A1)) =:= 'imm-i') andalso
                        (xa_air_v_op_arg1(al_nth(1, A1)) =:= 2));
                false -> nil
            end;
        false -> nil
    end.

%% Match direct `(l.tc.load sandbox; l.ne 2; br bw bc)` or `pwf` `(l.eq pwf_* 0; br pwfb bcap)` strbuf-push diamond.
% local
xa_be_wasm_dm_match_sbpush(Insts, Ni, Cn, T1, F1, Bmap, Uc, Icm, Vbitsm, Usarm, Fixm) ->
    Rtj = xa_be_wasm_dm_rt_jump(maps:get(F1, Bmap, nil), Uc),
    K1 = case (Rtj =:= nil orelse Rtj =:= []) of
        true -> 0;
        false -> xa_be_wasm_dm_sbpush_width(al_nth(0, Rtj))
    end,
    case ((Ni >= 2) andalso
        (K1 > 0) andalso
        (xa_list_len(al_nth(1, Rtj)) =:= 2) andalso
        (xa_air_v_op_tag(al_nth(0, al_nth(1, Rtj))) =:= var) andalso
        (xa_air_v_op_tag(al_nth(1, al_nth(1, Rtj))) =:= var) andalso
        al_truthy(xa_be_wasm_dm_sandbox_pair_p(
            xa_air_v_inst_at(Insts, al_wrap((Ni - 2))),
            xa_air_v_inst_at(Insts, al_wrap((Ni - 1))),
            Cn,
            Uc
        )) andalso
        (not al_null(xa_be_wasm_dm_sbpush_body(
            T1,
            F1,
            K1,
            xa_air_v_op_arg1(al_nth(0, al_nth(1, Rtj))),
            xa_air_v_op_arg1(al_nth(1, al_nth(1, Rtj))),
            al_nth(2, Rtj),
            al_nth(3, Rtj),
            Bmap,
            Uc,
            Icm,
            Vbitsm,
            Usarm,
            Fixm
        )))) of
        true -> al_cons(2, Rtj);
        false -> case ((Ni >= 1) andalso
            al_truthy(begin
                I0 = xa_air_v_inst_at(Insts, al_wrap((Ni - 1))),
                Pv = xa_be_wasm_gd_dst(I0),
                A0 = xa_air_inst_args(I0),
                Pwfb = maps:get(T1, Bmap, nil),
                case al_truthy(Pv) of
                    true ->
                        case (Pv =:= Cn) of
                            true ->
                                case (maps:get(Pv, Uc, nil) =:= 1) of
                                    true ->
                                        case (al_str(xa_air_inst_op(I0)) =:= "l.eq") of
                                            true ->
                                                case (xa_list_len(A0) =:= 2) of
                                                    true ->
                                                        case (xa_air_v_op_tag(al_nth(0, A0)) =:= var) of
                                                            true ->
                                                                case al_truthy(string_eq_at(xa_air_v_op_arg1(al_nth(0, A0)), 0, "pwf_")) of
                                                                    true ->
                                                                        ((xa_air_v_op_tag(al_nth(1, A0)) =:= 'imm-i') andalso
                                                                            (xa_air_v_op_arg1(al_nth(1, A0)) =:= 0) andalso
                                                                            (not (Pwfb =:= nil orelse Pwfb =:= [])) andalso
                                                                            al_null(xa_air_blk_params(Pwfb)) andalso
                                                                            (not al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(Pwfb), "handler"))) andalso
                                                                            (xa_air_v_ninsts(xa_air_blk_insts(Pwfb)) =:= 2) andalso
                                                                            (not al_null(xa_air_blk_term(Pwfb))) andalso
                                                                            (al_str(xa_air_term_op(xa_air_blk_term(Pwfb))) =:= "br"));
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
            true -> Pwfb_1 = maps:get(T1, Bmap, nil),
            Pta = xa_air_term_args(xa_air_blk_term(Pwfb_1)),
            P0 = xa_air_v_inst_at(xa_air_blk_insts(Pwfb_1), 0),
            P1 = xa_air_v_inst_at(xa_air_blk_insts(Pwfb_1), 1),
            Pcn = case ((xa_list_len(Pta) =:= 3) andalso
                (xa_air_v_op_tag(al_nth(0, Pta)) =:= var) andalso
                al_null(al_nth(2, al_nth(1, Pta))) andalso
                al_null(al_nth(2, al_nth(2, Pta)))) of
                true -> xa_air_v_op_arg1(al_nth(0, Pta));
                false -> nil
            end,
            Rtj2 = case (Pcn =:= nil orelse Pcn =:= []) of
                true -> nil;
                false -> xa_be_wasm_dm_rt_jump(maps:get(al_nth(1, al_nth(2, Pta)), Bmap, nil), Uc)
            end,
            K2 = case (Rtj2 =:= nil orelse Rtj2 =:= []) of
                true -> 0;
                false -> xa_be_wasm_dm_sbpush_width(al_nth(0, Rtj2))
            end,
            case ((K2 > 0) andalso
                (xa_list_len(al_nth(1, Rtj2)) =:= 2) andalso
                (xa_air_v_op_tag(al_nth(0, al_nth(1, Rtj2))) =:= var) andalso
                (xa_air_v_op_tag(al_nth(1, al_nth(1, Rtj2))) =:= var) andalso
                al_truthy(xa_be_wasm_dm_sandbox_pair_p(P0, P1, Pcn, Uc)) andalso
                (xa_be_wasm_dm_sbpush_body(
                    al_nth(1, al_nth(1, Pta)),
                    al_nth(1, al_nth(2, Pta)),
                    K2,
                    xa_air_v_op_arg1(al_nth(0, al_nth(1, Rtj2))),
                    xa_air_v_op_arg1(al_nth(1, al_nth(1, Rtj2))),
                    al_nth(2, Rtj2),
                    al_nth(3, Rtj2),
                    Bmap,
                    Uc,
                    Icm,
                    Vbitsm,
                    Usarm,
                    Fixm
                ) =:= F1)) of
                true -> al_cons(1, Rtj2);
                false -> nil
            end;
            false -> nil
        end
    end.

%% Verify bounds-check block `bt` (`lr = l.load i64 v 3; bc = (k < lr); br bc load_blk trap_bounds`) for exact index `k >= 0`.
% local
xa_be_wasm_dm_bounds_blk_p(Bt, V, K, J, Bmap, Uc) ->
    case ((Bt =:= nil orelse Bt =:= []) orelse
        al_pairp(xa_air_blk_params(Bt)) orelse
        al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(Bt), "handler")) orelse
        (not (xa_air_v_ninsts(xa_air_blk_insts(Bt)) =:= 2))) of
        true -> nil;
        false ->
            Bis = xa_air_blk_insts(Bt),
            B0 = xa_air_v_inst_at(Bis, 0),
            B1 = xa_air_v_inst_at(Bis, 1),
            Lr = xa_be_wasm_gd_dst(B0),
            Bc = xa_be_wasm_gd_dst(B1),
            A0 = xa_air_inst_args(B0),
            A1 = xa_air_inst_args(B1),
            Op1 = al_str(xa_air_inst_op(B1)),
            CmpOk = ((xa_list_len(A1) =:= 2) andalso
                ((((Op1 =:= "l.ult") orelse (Op1 =:= "l.lt")) andalso
                        (xa_air_v_op_tag(al_nth(0, A1)) =:= 'imm-i') andalso
                        (xa_air_v_op_arg1(al_nth(0, A1)) =:= K) andalso
                        (xa_air_v_op_tag(al_nth(1, A1)) =:= var) andalso
                        (xa_air_v_op_arg1(al_nth(1, A1)) =:= Lr)) orelse
                    (((Op1 =:= "l.ugt") orelse (Op1 =:= "l.gt")) andalso
                        (xa_air_v_op_tag(al_nth(0, A1)) =:= var) andalso
                        (xa_air_v_op_arg1(al_nth(0, A1)) =:= Lr) andalso
                        (xa_air_v_op_tag(al_nth(1, A1)) =:= 'imm-i') andalso
                        (xa_air_v_op_arg1(al_nth(1, A1)) =:= K)))),
            Btm = xa_air_blk_term(Bt),
            Bta = case ((not (Btm =:= nil orelse Btm =:= [])) andalso (al_str(xa_air_term_op(Btm)) =:= "br")) of
                true -> xa_air_term_args(Btm);
                false -> nil
            end,
            Lj1 = case ((xa_list_len(Bta) =:= 3) andalso
                al_null(al_nth(2, al_nth(1, Bta))) andalso
                al_null(al_nth(2, al_nth(2, Bta)))) of
                true -> xa_be_wasm_dm_load_jump(maps:get(al_nth(1, al_nth(1, Bta)), Bmap, nil), Uc);
                false -> nil
            end,
            Eb = case (Lj1 =:= nil orelse Lj1 =:= []) of
                true -> nil;
                false -> maps:get(al_nth(1, al_nth(2, Bta)), Bmap, nil)
            end,
            case al_truthy(Lr) of
                true ->
                    case al_truthy(Bc) of
                        true ->
                            case al_truthy(CmpOk) of
                                true ->
                                    ((maps:get(Lr, Uc, nil) =:= 1) andalso
                                        (maps:get(Bc, Uc, nil) =:= 1) andalso
                                        (al_str(xa_air_inst_op(B0)) =:= "l.load") andalso
                                        (xa_list_len(A0) =:= 3) andalso
                                        (xa_air_v_op_arg1(al_nth(0, A0)) =:= "i64") andalso
                                        (xa_air_v_op_tag(al_nth(1, A0)) =:= var) andalso
                                        (xa_air_v_op_arg1(al_nth(1, A0)) =:= V) andalso
                                        (xa_air_v_op_tag(al_nth(2, A0)) =:= 'imm-i') andalso
                                        (xa_air_v_op_arg1(al_nth(2, A0)) =:= 3) andalso
                                        (xa_air_v_op_tag(al_nth(0, Bta)) =:= var) andalso
                                        (xa_air_v_op_arg1(al_nth(0, Bta)) =:= Bc) andalso
                                        (not (Lj1 =:= nil orelse Lj1 =:= [])) andalso
                                        (al_nth(0, Lj1) =:= V) andalso
                                        (al_nth(1, Lj1) =:= al_wrap((11 + al_wrap((8 * K))))) andalso
                                        (al_nth(2, Lj1) =:= J) andalso
                                        (not (Eb =:= nil orelse Eb =:= [])) andalso
                                        al_null(xa_air_blk_params(Eb)) andalso
                                        (not al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(Eb), "handler"))) andalso
                                        (xa_air_v_ninsts(xa_air_blk_insts(Eb)) =:= 0) andalso
                                        (not al_null(xa_air_blk_term(Eb))) andalso
                                        (al_str(xa_air_term_op(xa_air_blk_term(Eb))) =:= "trap") andalso
                                        (xa_list_len(xa_air_term_args(xa_air_blk_term(Eb))) =:= 1) andalso
                                        (al_str(xa_air_v_op_arg1(al_car(xa_air_term_args(xa_air_blk_term(Eb))))) =:= "bounds"));
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end
    end.

%% Verify `b120 -> b152 -> {braw-nm, bc-nm}` raw-struct subtag dispatch on `sv`; return `braw-nm` or nil.
% local
xa_be_wasm_dm_raw_sub_chain(F1, Sv, BcNm, Bmap, Uc) ->
    M120 = xa_be_wasm_dm_eq_br(maps:get(F1, Bmap, nil), Sv, 120, Uc),
    case (M120 =:= nil orelse M120 =:= []) of
        true -> nil;
        false ->
            BrawNm = al_nth(1, M120),
            M152 = xa_be_wasm_dm_eq_br(maps:get(al_nth(2, M120), Bmap, nil), Sv, 152, Uc),
            case ((not (M152 =:= nil orelse M152 =:= [])) andalso
                (al_nth(1, M152) =:= BrawNm) andalso
                (al_nth(2, M152) =:= BcNm)) of
                true -> BrawNm;
                false -> nil
            end
    end.

%% Match full `tag==5 -> sub==104[/120/152] -> [bounds] -> load` vs `cold rt_b_vec_ref` / `rt_b_vec_len`; return `(list rnm args j nil)` or nil.
% local
xa_be_wasm_dm_match_tag5_vec(V, BsubNm, BcNm, Bmap, Uc, Icm) ->
    Rtj = xa_be_wasm_dm_rt_jump(maps:get(BcNm, Bmap, nil), Uc),
    Rnm = case (Rtj =:= nil orelse Rtj =:= []) of
        true -> "";
        false -> al_nth(0, Rtj)
    end,
    Ra = case (Rtj =:= nil orelse Rtj =:= []) of
        true -> nil;
        false -> al_nth(1, Rtj)
    end,
    J = case (Rtj =:= nil orelse Rtj =:= []) of
        true -> nil;
        false -> al_nth(2, Rtj)
    end,
    Bsub = maps:get(BsubNm, Bmap, nil),
    case ((Rtj =:= nil orelse Rtj =:= []) orelse
        (not al_null(al_nth(3, Rtj))) orelse
        (Bsub =:= nil orelse Bsub =:= []) orelse
        al_pairp(xa_air_blk_params(Bsub)) orelse
        al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(Bsub), "handler")) orelse
        (not (xa_air_v_ninsts(xa_air_blk_insts(Bsub)) =:= 3)) orelse
        al_null(xa_air_blk_term(Bsub)) orelse
        (not (al_str(xa_air_term_op(xa_air_blk_term(Bsub))) =:= "br")) orelse
        (not (is_list(Ra) andalso Ra =/= [])) orelse
        (not (xa_air_v_op_tag(al_car(Ra)) =:= var)) orelse
        (not (xa_air_v_op_arg1(al_car(Ra)) =:= V))) of
        true -> nil;
        false ->
            Is = xa_air_blk_insts(Bsub),
            Ta = xa_air_term_args(xa_air_blk_term(Bsub)),
            I0 = xa_air_v_inst_at(Is, 0),
            I1 = xa_air_v_inst_at(Is, 1),
            I2 = xa_air_v_inst_at(Is, 2),
            Hv = xa_be_wasm_gd_dst(I0),
            Sv = xa_be_wasm_gd_dst(I1),
            C1 = xa_be_wasm_gd_dst(I2),
            A0 = xa_air_inst_args(I0),
            A1 = xa_air_inst_args(I1),
            A2 = xa_air_inst_args(I2),
            OkHdr = case al_truthy(Hv) of
                true ->
                    case al_truthy(Sv) of
                        true ->
                            case al_truthy(C1) of
                                true ->
                                    ((maps:get(C1, Uc, nil) =:= 1) andalso
                                        (al_str(xa_air_inst_op(I0)) =:= "l.load") andalso
                                        (xa_list_len(A0) =:= 3) andalso
                                        (xa_air_v_op_arg1(al_nth(0, A0)) =:= "i64") andalso
                                        (xa_air_v_op_tag(al_nth(1, A0)) =:= var) andalso
                                        (xa_air_v_op_arg1(al_nth(1, A0)) =:= V) andalso
                                        (xa_air_v_op_tag(al_nth(2, A0)) =:= 'imm-i') andalso
                                        (xa_air_v_op_arg1(al_nth(2, A0)) =:= -5) andalso
                                        (al_str(xa_air_inst_op(I1)) =:= "l.and") andalso
                                        (xa_list_len(A1) =:= 2) andalso
                                        (xa_air_v_op_tag(al_nth(0, A1)) =:= var) andalso
                                        (xa_air_v_op_arg1(al_nth(0, A1)) =:= Hv) andalso
                                        (xa_air_v_op_tag(al_nth(1, A1)) =:= 'imm-i') andalso
                                        (xa_air_v_op_arg1(al_nth(1, A1)) =:= 248) andalso
                                        (al_str(xa_air_inst_op(I2)) =:= "l.eq") andalso
                                        (xa_list_len(A2) =:= 2) andalso
                                        (xa_air_v_op_tag(al_nth(0, A2)) =:= var) andalso
                                        (xa_air_v_op_arg1(al_nth(0, A2)) =:= Sv) andalso
                                        (xa_air_v_op_tag(al_nth(1, A2)) =:= 'imm-i') andalso
                                        (xa_air_v_op_arg1(al_nth(1, A2)) =:= 104) andalso
                                        (xa_list_len(Ta) =:= 3) andalso
                                        (xa_air_v_op_tag(al_nth(0, Ta)) =:= var) andalso
                                        (xa_air_v_op_arg1(al_nth(0, Ta)) =:= C1) andalso
                                        al_null(al_nth(2, al_nth(1, Ta))) andalso
                                        al_null(al_nth(2, al_nth(2, Ta))));
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end,
            T1 = case al_truthy(OkHdr) of
                true -> al_nth(1, al_nth(1, Ta));
                false -> nil
            end,
            F1 = case al_truthy(OkHdr) of
                true -> al_nth(1, al_nth(2, Ta));
                false -> nil
            end,
            case (not al_truthy(OkHdr)) of
                true -> nil;
                false -> case ((Rnm =:= "rt_b_vec_len") andalso
                    (xa_list_len(Ra) =:= 1) andalso
                    (maps:get(Hv, Uc, nil) =:= 2) andalso
                    (maps:get(Sv, Uc, nil) =:= 3)) of
                    true -> BrawNm = xa_be_wasm_dm_raw_sub_chain(F1, Sv, BcNm, Bmap, Uc),
                    case ((not (BrawNm =:= nil orelse BrawNm =:= [])) andalso
                        al_truthy(xa_be_wasm_dm_veclen_arms_p(maps:get(T1, Bmap, nil), maps:get(BrawNm, Bmap, nil), V, Hv, J, Uc))) of
                        true -> Rtj;
                        false -> nil
                    end;
                    false -> case ((Rnm =:= "rt_b_vec_ref") andalso
                        (xa_list_len(Ra) =:= 2) andalso
                        (xa_air_v_op_tag(al_nth(1, Ra)) =:= var)) of
                        true -> K0 = maps:get(xa_air_v_op_arg1(al_nth(1, Ra)), Icm, nil),
                        K = case ((not (K0 =:= nil orelse K0 =:= [])) andalso (K0 >= 0)) of
                            true -> K0;
                            false -> nil
                        end,
                        Bt = maps:get(T1, Bmap, nil),
                        Lj0 = case (K =:= nil orelse K =:= []) of
                            true -> nil;
                            false -> xa_be_wasm_dm_load_jump(Bt, Uc)
                        end,
                        TOk = case (not (K =:= nil orelse K =:= [])) of
                            true ->
                                case ((not (Lj0 =:= nil orelse Lj0 =:= [])) andalso
                                    (al_nth(0, Lj0) =:= V) andalso
                                    (al_nth(1, Lj0) =:= al_wrap((11 + al_wrap((8 * K))))) andalso
                                    (al_nth(2, Lj0) =:= J)) of
                                    AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                    _ ->
                                        xa_be_wasm_dm_bounds_blk_p(Bt, V, K, J, Bmap, Uc)
                                end;
                            false -> nil
                        end,
                        case (not al_truthy(TOk)) of
                            true -> nil;
                            false -> case ((F1 =:= BcNm) andalso (maps:get(Hv, Uc, nil) =:= 1) andalso (maps:get(Sv, Uc, nil) =:= 1)) of
                                true -> case (K =:= 1) of
                                    true -> ["rt_wasm_vref1", [al_car(Ra)], J, nil];
                                    false -> Rtj
                                end;
                                false -> case ((K =:= 0) andalso (maps:get(Hv, Uc, nil) =:= 1) andalso (maps:get(Sv, Uc, nil) =:= 3)) of
                                    true -> BrawNm_1 = xa_be_wasm_dm_raw_sub_chain(F1, Sv, BcNm, Bmap, Uc),
                                    Ljr = case (BrawNm_1 =:= nil orelse BrawNm_1 =:= []) of
                                        true -> nil;
                                        false -> xa_be_wasm_dm_load_jump(maps:get(BrawNm_1, Bmap, nil), Uc)
                                    end,
                                    case ((not (Ljr =:= nil orelse Ljr =:= [])) andalso
                                        (al_nth(0, Ljr) =:= V) andalso
                                        (al_nth(1, Ljr) =:= 3) andalso
                                        (al_nth(2, Ljr) =:= J)) of
                                        true -> Rtj;
                                        false -> nil
                                    end;
                                    false -> nil
                                end
                            end
                        end;
                        false -> nil
                    end
                end
            end
    end.

%% Construct rewritten block ending with `(= (rv val) (call.rt (sym rnm) args...))` and `(jump (blk-ref j (rv . extra)))`.
% local
xa_be_wasm_dm_mk_blk(B, P0, Rv, Rnm, Args, J, Ex, Tsrc) ->
    P1 = al_cons(xa_air_mk_inst([[Rv, "val"]], "call.rt", al_cons(['imm-sym', Rnm], Args), nil, Tsrc, nil), P0),
    xa_air_mk_blk(
        xa_air_blk_id(B),
        xa_air_blk_name(B),
        xa_air_blk_params(B),
        xa_air_list_to_vec(lists:reverse(P1)),
        xa_air_mk_term("jump", [['blk-ref', J, al_cons([var, Rv], Ex)]], Tsrc, nil),
        xa_air_blk_attrs(B)
    ).

%% Pass 1 of diamond outlining: collapse fast `vref`/`vref0`, full `vec-ref`/`vec-len`, and `strbuf-push-*` diamonds.
% local
xa_be_wasm_dm_pass1(Blks, Bi, Nb, Bmap, Uc, Icm, S104m, Vbitsm, Usarm, Fixm, Vt, Nid, Acc) ->
    case (Bi >= Nb) of
        true -> [xa_air_list_to_vec(lists:reverse(Acc)), Vt, Nid];
        false ->
            B = xa_air_v_blk_at(Blks, Bi),
            Insts = xa_air_blk_insts(B),
            Ni = xa_air_v_ninsts(Insts),
            Tm = xa_air_blk_term(B),
            Ta = case ((not (Tm =:= nil orelse Tm =:= [])) andalso (al_str(xa_air_term_op(Tm)) =:= "br")) of
                true -> xa_air_term_args(Tm);
                false -> nil
            end,
            BrOk = ((xa_list_len(Ta) =:= 3) andalso
                (xa_air_v_op_tag(al_nth(0, Ta)) =:= var) andalso
                al_null(al_nth(2, al_nth(1, Ta))) andalso
                al_null(al_nth(2, al_nth(2, Ta)))),
            Cn = case al_truthy(BrOk) of
                true -> xa_air_v_op_arg1(al_nth(0, Ta));
                false -> nil
            end,
            T1 = case al_truthy(BrOk) of
                true -> al_nth(1, al_nth(1, Ta));
                false -> nil
            end,
            F1 = case al_truthy(BrOk) of
                true -> al_nth(1, al_nth(2, Ta));
                false -> nil
            end,
            Tsrc = case (Tm =:= nil orelse Tm =:= []) of
                true -> nil;
                false -> xa_air_term_src(Tm)
            end,
            Sbm = case al_truthy(BrOk) of
                true -> xa_be_wasm_dm_match_sbpush(Insts, Ni, Cn, T1, F1, Bmap, Uc, Icm, Vbitsm, Usarm, Fixm);
                false -> nil
            end,
            Tt = case (al_truthy(BrOk) andalso (Sbm =:= nil orelse Sbm =:= [])) of
                true -> xa_be_wasm_gd_tag_tail(Insts, Ni);
                false -> nil
            end,
            T5m = case ((not (Tt =:= nil orelse Tt =:= [])) andalso
                (al_nth(3, Tt) =:= Cn) andalso
                (al_nth(4, Tt) =:= 5)) of
                true -> xa_be_wasm_dm_match_tag5_vec(al_nth(0, Tt), T1, F1, Bmap, Uc, Icm);
                false -> nil
            end,
            Lj1 = case (al_truthy(BrOk) andalso
                (Sbm =:= nil orelse Sbm =:= []) andalso
                (T5m =:= nil orelse T5m =:= [])) of
                true -> xa_be_wasm_dm_load_jump(maps:get(T1, Bmap, nil), Uc);
                false -> nil
            end,
            Rtj = case (not (Lj1 =:= nil orelse Lj1 =:= [])) of
                true -> xa_be_wasm_dm_rt_jump(maps:get(F1, Bmap, nil), Uc);
                false -> nil
            end,
            Lj2 = case ((not (Lj1 =:= nil orelse Lj1 =:= [])) andalso (Rtj =:= nil orelse Rtj =:= [])) of
                true -> xa_be_wasm_dm_load_jump(maps:get(F1, Bmap, nil), Uc);
                false -> nil
            end,
            Rv = ("__wdm_" ++ al_str(Nid)),
            case (not (Sbm =:= nil orelse Sbm =:= [])) of
                true -> xa_be_wasm_dm_pass1(
                    Blks,
                    al_wrap((Bi + 1)),
                    Nb,
                    Bmap,
                    Uc,
                    Icm,
                    S104m,
                    Vbitsm,
                    Usarm,
                    Fixm,
                    al_put(Vt, Rv, [Rv, "val", nil]),
                    al_wrap((Nid + 1)),
                    al_cons(xa_be_wasm_dm_mk_blk(
                        B,
                        xa_be_wasm_gd_prefix_rev(Insts, 0, al_wrap((Ni - al_nth(0, Sbm))), nil),
                        Rv,
                        al_nth(1, Sbm),
                        al_nth(2, Sbm),
                        al_nth(3, Sbm),
                        al_nth(4, Sbm),
                        Tsrc
                    ), Acc)
                );
                false -> case (not (T5m =:= nil orelse T5m =:= [])) of
                    true -> P0 = xa_be_wasm_gd_keep_tail(
                        Insts,
                        Ni,
                        al_nth(1, Tt),
                        al_nth(2, Tt),
                        al_nth(3, Tt),
                        Uc,
                        xa_be_wasm_gd_prefix_rev(Insts, 0, al_wrap((Ni - 3)), nil)
                    ),
                    xa_be_wasm_dm_pass1(
                        Blks,
                        al_wrap((Bi + 1)),
                        Nb,
                        Bmap,
                        Uc,
                        Icm,
                        S104m,
                        Vbitsm,
                        Usarm,
                        Fixm,
                        al_put(Vt, Rv, [Rv, "val", nil]),
                        al_wrap((Nid + 1)),
                        al_cons(xa_be_wasm_dm_mk_blk(B, P0, Rv, al_nth(0, T5m), al_nth(1, T5m), al_nth(2, T5m), nil, Tsrc), Acc)
                    );
                    false -> case ((not (Lj1 =:= nil orelse Lj1 =:= [])) andalso
                        (not (Rtj =:= nil orelse Rtj =:= [])) andalso
                        al_null(al_nth(3, Rtj)) andalso
                        (maps:get(Cn, S104m, nil) =:= al_nth(0, Lj1)) andalso
                        (al_nth(0, Rtj) =:= "rt_b_vec_ref") andalso
                        (xa_list_len(al_nth(1, Rtj)) =:= 2) andalso
                        (xa_air_v_op_tag(al_car(al_nth(1, Rtj))) =:= var) andalso
                        (xa_air_v_op_arg1(al_car(al_nth(1, Rtj))) =:= al_nth(0, Lj1)) andalso
                        (al_nth(2, Rtj) =:= al_nth(2, Lj1)) andalso
                        (xa_air_v_op_tag(al_nth(1, al_nth(1, Rtj))) =:= var) andalso
                        al_truthy(begin
                            K = maps:get(xa_air_v_op_arg1(al_nth(1, al_nth(1, Rtj))), Icm, nil),
                            ((not (K =:= nil orelse K =:= [])) andalso
                                (K >= 1) andalso
                                (al_nth(1, Lj1) =:= al_wrap((11 + al_wrap((8 * K))))))
                        end)) of
                        true -> K_1 = maps:get(xa_air_v_op_arg1(al_nth(1, al_nth(1, Rtj))), Icm, nil),
                        xa_be_wasm_dm_pass1(
                            Blks,
                            al_wrap((Bi + 1)),
                            Nb,
                            Bmap,
                            Uc,
                            Icm,
                            S104m,
                            Vbitsm,
                            Usarm,
                            Fixm,
                            al_put(Vt, Rv, [Rv, "val", nil]),
                            al_wrap((Nid + 1)),
                            al_cons(xa_be_wasm_dm_mk_blk(
                                B,
                                xa_be_wasm_gd_prefix_rev(Insts, 0, Ni, nil),
                                Rv,
                                case (K_1 =:= 1) of
                                    true -> "rt_wasm_vref1";
                                    false -> "rt_b_vec_ref"
                                end,
                                case (K_1 =:= 1) of
                                    true -> [al_car(al_nth(1, Rtj))];
                                    false -> al_nth(1, Rtj)
                                end,
                                al_nth(2, Lj1),
                                nil,
                                Tsrc
                            ), Acc)
                        );
                        false -> case ((not (Lj1 =:= nil orelse Lj1 =:= [])) andalso
                            (not (Lj2 =:= nil orelse Lj2 =:= [])) andalso
                            (al_nth(0, Lj1) =:= maps:get(Cn, S104m, nil)) andalso
                            (al_nth(0, Lj2) =:= al_nth(0, Lj1)) andalso
                            (al_nth(2, Lj1) =:= al_nth(2, Lj2)) andalso
                            (al_nth(1, Lj1) =:= 11) andalso
                            (al_nth(1, Lj2) =:= 3)) of
                            true -> xa_be_wasm_dm_pass1(
                                Blks,
                                al_wrap((Bi + 1)),
                                Nb,
                                Bmap,
                                Uc,
                                Icm,
                                S104m,
                                Vbitsm,
                                Usarm,
                                Fixm,
                                al_put(Vt, Rv, [Rv, "val", nil]),
                                al_wrap((Nid + 1)),
                                al_cons(xa_be_wasm_dm_mk_blk(
                                    B,
                                    xa_be_wasm_gd_prefix_rev(Insts, 0, Ni, nil),
                                    Rv,
                                    "rt_wasm_vref0",
                                    [[var, al_nth(0, Lj1)]],
                                    al_nth(2, Lj1),
                                    nil,
                                    Tsrc
                                ), Acc)
                            );
                            false -> xa_be_wasm_dm_pass1(
                                Blks,
                                al_wrap((Bi + 1)),
                                Nb,
                                Bmap,
                                Uc,
                                Icm,
                                S104m,
                                Vbitsm,
                                Usarm,
                                Fixm,
                                Vt,
                                Nid,
                                al_cons(B, Acc)
                            )
                        end
                    end
                end
            end
    end.

%% Pass 2 of diamond outlining: collapse known-vec `sub == 104` `vec-len` diamonds once `is104` has no external uses.
% local
xa_be_wasm_dm_pass2(Blks, Bi, Nb, Bmap, Uc, Vt, Nid, Acc) ->
    case (Bi >= Nb) of
        true -> [xa_air_list_to_vec(lists:reverse(Acc)), Vt, Nid];
        false ->
            B = xa_air_v_blk_at(Blks, Bi),
            Insts = xa_air_blk_insts(B),
            Ni = xa_air_v_ninsts(Insts),
            Tm = xa_air_blk_term(B),
            Ta = case ((not (Tm =:= nil orelse Tm =:= [])) andalso (al_str(xa_air_term_op(Tm)) =:= "br")) of
                true -> xa_air_term_args(Tm);
                false -> nil
            end,
            Hit = case ((Ni >= 3) andalso
                (xa_list_len(Ta) =:= 3) andalso
                (xa_air_v_op_tag(al_nth(0, Ta)) =:= var) andalso
                al_null(al_nth(2, al_nth(1, Ta))) andalso
                al_null(al_nth(2, al_nth(2, Ta)))) of
                true ->
                    I0 = xa_air_v_inst_at(Insts, al_wrap((Ni - 3))),
                    I1 = xa_air_v_inst_at(Insts, al_wrap((Ni - 2))),
                    I2 = xa_air_v_inst_at(Insts, al_wrap((Ni - 1))),
                    Hv = xa_be_wasm_gd_dst(I0),
                    Sv = xa_be_wasm_gd_dst(I1),
                    C1 = xa_be_wasm_gd_dst(I2),
                    A0 = xa_air_inst_args(I0),
                    A1 = xa_air_inst_args(I1),
                    A2 = xa_air_inst_args(I2),
                    B104 = maps:get(al_nth(1, al_nth(1, Ta)), Bmap, nil),
                    Braw = maps:get(al_nth(1, al_nth(2, Ta)), Bmap, nil),
                    J = case ((not (B104 =:= nil orelse B104 =:= [])) andalso
                        (not al_null(xa_air_blk_term(B104))) andalso
                        (al_str(xa_air_term_op(xa_air_blk_term(B104))) =:= "jump")) of
                        true -> al_nth(1, al_car(xa_air_term_args(xa_air_blk_term(B104))));
                        false -> nil
                    end,
                    case (al_truthy(Hv) andalso
                        al_truthy(Sv) andalso
                        al_truthy(C1) andalso
                        al_truthy(J) andalso
                        (xa_air_v_op_arg1(al_nth(0, Ta)) =:= C1) andalso
                        (maps:get(Hv, Uc, nil) =:= 2) andalso
                        (maps:get(Sv, Uc, nil) =:= 1) andalso
                        (maps:get(C1, Uc, nil) =:= 1) andalso
                        (al_str(xa_air_inst_op(I0)) =:= "l.load") andalso
                        (xa_list_len(A0) =:= 3) andalso
                        (xa_air_v_op_arg1(al_nth(0, A0)) =:= "i64") andalso
                        (xa_air_v_op_tag(al_nth(1, A0)) =:= var) andalso
                        (xa_air_v_op_tag(al_nth(2, A0)) =:= 'imm-i') andalso
                        (xa_air_v_op_arg1(al_nth(2, A0)) =:= -5) andalso
                        (al_str(xa_air_inst_op(I1)) =:= "l.and") andalso
                        (xa_list_len(A1) =:= 2) andalso
                        (xa_air_v_op_tag(al_nth(0, A1)) =:= var) andalso
                        (xa_air_v_op_arg1(al_nth(0, A1)) =:= Hv) andalso
                        (xa_air_v_op_tag(al_nth(1, A1)) =:= 'imm-i') andalso
                        (xa_air_v_op_arg1(al_nth(1, A1)) =:= 248) andalso
                        (al_str(xa_air_inst_op(I2)) =:= "l.eq") andalso
                        (xa_list_len(A2) =:= 2) andalso
                        (xa_air_v_op_tag(al_nth(0, A2)) =:= var) andalso
                        (xa_air_v_op_arg1(al_nth(0, A2)) =:= Sv) andalso
                        (xa_air_v_op_tag(al_nth(1, A2)) =:= 'imm-i') andalso
                        (xa_air_v_op_arg1(al_nth(1, A2)) =:= 104) andalso
                        al_truthy(xa_be_wasm_dm_veclen_arms_p(B104, Braw, xa_air_v_op_arg1(al_nth(1, A0)), Hv, J, Uc))) of
                        true -> al_cons(xa_air_v_op_arg1(al_nth(1, A0)), J);
                        false -> nil
                    end;
                false -> nil
            end,
            case (not (Hit =:= nil orelse Hit =:= [])) of
                true ->
                    Rv = ("__wdm_" ++ al_str(Nid)),
                    xa_be_wasm_dm_pass2(
                        Blks,
                        al_wrap((Bi + 1)),
                        Nb,
                        Bmap,
                        Uc,
                        al_put(Vt, Rv, [Rv, "val", nil]),
                        al_wrap((Nid + 1)),
                        al_cons(xa_be_wasm_dm_mk_blk(
                            B,
                            xa_be_wasm_gd_prefix_rev(Insts, 0, al_wrap((Ni - 3)), nil),
                            Rv,
                            "rt_b_vec_len",
                            [[var, al_car(Hit)]],
                            al_cdr(Hit),
                            nil,
                            xa_air_term_src(Tm)
                        ), Acc)
                    );
                false -> xa_be_wasm_dm_pass2(Blks, al_wrap((Bi + 1)), Nb, Bmap, Uc, Vt, Nid, al_cons(B, Acc))
            end
    end.

%% Apply compact Wasm32 fast/slow diamond outlining across all functions in `fns`.
xa_be_wasm_diet_diamonds_fns(Fns, Acc) ->
    case (Fns =:= nil orelse Fns =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Fn = al_car(Fns),
            Blks0 = xa_air_fn_blocks(Fn),
            Nb = xa_air_v_nblks(Blks0),
            xa_be_wasm_diet_diamonds_fns(
                al_cdr(Fns),
                al_cons(case (Nb =< 1) of
                    true -> Fn;
                    false ->
                        Sc0 = xa_be_wasm_gd_scan_blks(Blks0, 0, Nb, #{}, #{}),
                        Dm0 = xa_be_wasm_dm_scan_blks(Blks0, 0, Nb, #{}, #{}, #{}, #{}, #{}, #{}, #{}),
                        Vt0 = begin
                            V = xa_air_fn_valtbl(Fn),
                            case (V =:= nil orelse V =:= []) of
                                true -> #{};
                                false -> V
                            end
                        end,
                        R1 = xa_be_wasm_dm_pass1(
                            Blks0,
                            0,
                            Nb,
                            al_car(Sc0),
                            al_cdr(Sc0),
                            al_nth(0, Dm0),
                            al_nth(3, Dm0),
                            al_nth(4, Dm0),
                            al_nth(5, Dm0),
                            al_nth(6, Dm0),
                            Vt0,
                            0,
                            nil
                        ),
                        Sc1 = xa_be_wasm_gd_scan_blks(al_nth(0, R1), 0, Nb, #{}, #{}),
                        R2 = xa_be_wasm_dm_pass2(
                            al_nth(0, R1),
                            0,
                            Nb,
                            al_car(Sc1),
                            al_cdr(Sc1),
                            al_nth(1, R1),
                            al_nth(2, R1),
                            nil
                        ),
                        xa_air_mk_fn(
                            xa_air_fn_name(Fn),
                            xa_air_fn_params(Fn),
                            xa_air_fn_rets(Fn),
                            xa_air_fn_effects(Fn),
                            xa_air_fn_caps(Fn),
                            al_nth(0, R2),
                            al_nth(1, R2),
                            xa_air_fn_valord(Fn),
                            xa_air_fn_blkidx(Fn),
                            xa_air_fn_attrs(Fn)
                        )
                end, Acc)
            )
    end.

%% AIR fixture (part A) with negative diamond/bounds/strbuf/veclen counterexamples that MUST NOT outline.
% local
xa_be_wasm_diet_neg_fixture_a() ->
    [
        'air-module',
        wasmdietnega,
        [
            func,
            neg_stricter_bounds,
            [[v, val]],
            '->',
            [val],
            [attrs, [effects, read, write, alloc, move, hp, trap, 'div', noreturn], [caps]],
            [
                block,
                entry,
                [[v, val]],
                ['=', [c1, val], ['h.const', [i, 1]]],
                ['=', [w, i64], ['l.val.bits', v]],
                ['=', [tg, i64], ['l.and', w, [i, 7]]],
                ['=', [is5, b1], ['l.eq', tg, [i, 5]]],
                [br, is5, bsub, bc]
            ],
            [
                block,
                bsub,
                nil,
                ['=', [h, i64], ['l.load', [type, i64], v, [i, -5]]],
                ['=', [s, i64], ['l.and', h, [i, 248]]],
                ['=', [i104, b1], ['l.eq', s, [i, 104]]],
                [br, i104, bt, bc]
            ],
            [
                block,
                bt,
                nil,
                ['=', [ln, i64], ['l.load', [type, i64], v, [i, 3]]],
                ['=', [ok, b1], ['l.ult', [i, 2], ln]],
                [br, ok, bld, btr]
            ],
            [block, bld, nil, ['=', [r, val], ['l.load', [type, val], v, [i, 19]]], [jump, bj, r]],
            [block, btr, nil, [trap, [sym, bounds]]],
            [block, bc, nil, ['=', [r2, val], ['call.rt', [sym, rt_b_vec_ref], v, c1]], [jump, bj, r2]],
            [block, bj, [[res, val]], [ret, res]]
        ],
        [
            func,
            neg_k1_unrel,
            [[v, val], [p, b1]],
            '->',
            [val],
            [attrs, [effects, read, write, alloc, move, hp, trap, 'div', noreturn], [caps]],
            [block, entry, [[v, val], [p, b1]], ['=', [c1, val], ['h.const', [i, 1]]], [br, p, bld, bc]],
            [block, bld, nil, ['=', [r, val], ['l.load', [type, val], v, [i, 19]]], [jump, bj, r]],
            [block, bc, nil, ['=', [r2, val], ['call.rt', [sym, rt_b_vec_ref], v, c1]], [jump, bj, r2]],
            [block, bj, [[res, val]], [ret, res]]
        ],
        [
            func,
            neg_veclen_2arg,
            [[v, val], [ex, i64]],
            '->',
            [val],
            [attrs, [effects, read], [caps]],
            [
                block,
                entry,
                [[v, val], [ex, i64]],
                ['=', [h, i64], ['l.load', [type, i64], v, [i, -5]]],
                ['=', [s, i64], ['l.and', h, [i, 248]]],
                ['=', [i104, b1], ['l.eq', s, [i, 104]]],
                [br, i104, b104, braw]
            ],
            [
                block,
                b104,
                nil,
                ['=', [d0, i64], ['l.load', [type, i64], v, [i, 3]]],
                ['=', [d1, i64], ['l.shl', d0, [i, 3]]],
                ['=', [d2, val], ['l.fix.word', d1]],
                [jump, bj, d2, ex]
            ],
            [
                block,
                braw,
                nil,
                ['=', [e0, i64], ['l.shr', h, [i, 8]]],
                ['=', [e1, i64], ['l.sub', e0, [i, 8]]],
                ['=', [e2, val], ['l.fix.word', e1]],
                [jump, bj, e2, ex]
            ],
            [block, bj, [[res, val], [y, i64]], [ret, res]]
        ],
        [
            func,
            neg_sb_extra,
            [[sb, val], [x, val]],
            '->',
            [val],
            [attrs, [effects, read, write, alloc, move, hp, trap, 'div', noreturn], [caps]],
            [
                block,
                entry,
                [[sb, val], [x, val]],
                ['=', [s0, i64], ['l.tc.load', [type, i64], [sym, sandbox]]],
                ['=', [c0, b1], ['l.ne', s0, [i, 2]]],
                [br, c0, bw, bc]
            ],
            [
                block,
                bw,
                nil,
                ['=', [vw, i64], ['l.val.bits', sb]],
                ['=', [ob, i64], ['l.sub', vw, [i, 5]]],
                ['=', [ow, i64], ['call.rt', [sym, rt_w1d_vec_writable], ob]],
                ['=', [cw, b1], ['l.ne', ow, [i, 0]]],
                [br, cw, bcap, bc]
            ],
            [
                block,
                bcap,
                nil,
                ['=', [nr, i64], ['l.load', [type, i64], sb, [i, 3]]],
                ['=', [cp, i64], ['l.load', [type, i64], sb, [i, 11]]],
                ['=', [cc, b1], ['l.ult', nr, cp]],
                [br, cc, bst, bc]
            ],
            [
                block,
                bst,
                nil,
                ['=', [b8, i8], ['l.trunc', [type, i8], [i, 99]]],
                ['l.storex', [type, i8], sb, nr, [i, 1], [i, 19], b8],
                ['=', [n1, i64], ['l.add', nr, [i, 1]]],
                ['l.store', [type, i64], sb, [i, 3], n1],
                [jump, bj, sb]
            ],
            [
                block,
                bc,
                nil,
                ['=', [r, val], ['call.rt', [sym, rt_fbip_strbuf_push_byte], sb, x]],
                [jump, bj, r]
            ],
            [block, bj, [[res, val]], [ret, res]]
        ],
        [
            func,
            neg_sb_nonpwf,
            [[sb, val], [x, val]],
            '->',
            [val],
            [attrs, [effects, read, write, alloc, move, hp, trap, 'div', noreturn], [caps]],
            [
                block,
                entry,
                [[sb, val], [x, val]],
                ['=', [s0, i64], ['l.tc.load', [type, i64], [sym, sandbox]]],
                ['=', [c0, b1], ['l.ne', s0, [i, 2]]],
                [br, c0, bw, bc]
            ],
            [
                block,
                bw,
                nil,
                ['=', [vw, i64], ['l.val.bits', sb]],
                ['=', [ob, i64], ['l.sub', vw, [i, 5]]],
                ['=', [ow, i64], ['call.rt', [sym, rt_w1d_vec_writable], ob]],
                ['=', [cw, b1], ['l.ne', ow, [i, 0]]],
                [br, cw, bcap, bc]
            ],
            [
                block,
                bcap,
                nil,
                ['=', [nr, i64], ['l.load', [type, i64], sb, [i, 3]]],
                ['=', [cp, i64], ['l.load', [type, i64], sb, [i, 11]]],
                ['=', [cc, b1], ['l.ult', nr, cp]],
                [br, cc, bst, bc]
            ],
            [
                block,
                bst,
                nil,
                ['=', [xw, i64], ['l.val.bits', x]],
                ['=', [rv, i64], ['l.sar', xw, [i, 3]]],
                ['=', [b8, i8], ['l.trunc', [type, i8], rv]],
                ['l.storex', [type, i8], sb, nr, [i, 1], [i, 19], b8],
                ['=', [n1, i64], ['l.add', nr, [i, 1]]],
                ['l.store', [type, i64], sb, [i, 3], n1],
                [jump, bj, sb, [i, 42]]
            ],
            [
                block,
                bc,
                nil,
                ['=', [r, val], ['call.rt', [sym, rt_fbip_strbuf_push_byte], sb, x]],
                [jump, bj, r, [i, 0]]
            ],
            [block, bj, [[res, val], [liveflag, i64]], [ret, res]]
        ]
    ].

%% AIR fixture (part B) with negative match2/ADT/const-ret counterexamples and valid positive patterns.
% local
xa_be_wasm_diet_neg_fixture_b() ->
    [
        'air-module',
        wasmdietnegb,
        [data, str_rt, string, "Runtime type error"],
        [data, str_ma, string, "corrupted ADT arity"],
        [data, str_mf, string, "Match failure"],
        [
            func,
            neg_match2_esc,
            [[v, val], [vl, val]],
            '->',
            [val],
            [attrs, [effects, read, write, alloc, move, hp, trap, 'div', noreturn], [caps]],
            [
                block,
                entry,
                [[v, val], [vl, val]],
                ['=', [lb, i64], ['l.val.bits', vl]],
                ['=', [c0, b1], ['l.ge', lb, [i, 8]]],
                [br, c0, brt, bmf]
            ],
            [block, brt, nil, ['=', [r, val], ['call.rt', [sym, rt_wasm_vref0], v]], [jump, bt, r]],
            [
                block,
                bt,
                [[tp, val]],
                ['=', [eb, i64], ['l.val.bits', tp]],
                ['=', [ce0, b1], ['l.eq', eb, [i, 80]]],
                [br, ce0, ch0, cx1]
            ],
            [block, ch0, nil, ['=', [ci0, b1], ['l.eq', lb, [i, 16]]], [br, ci0, a0, bma]],
            [block, cx1, nil, ['=', [xi1, b1], ['l.eq', eb, [i, 88]]], [br, xi1, ch1, bmf]],
            [block, ch1, nil, ['=', [ci1, b1], ['l.eq', lb, [i, 16]]], [br, ci1, a1, bma]],
            [block, a0, nil, [ret, tp]],
            [block, a1, nil, [ret, v]],
            [block, bma, nil, ['=', [em, val], ['h.const', [data, str_ma]]], [trap, [sym, user], em]],
            [block, bmf, nil, ['=', [ef, val], ['h.const', [data, str_mf]]], [trap, [sym, user], ef]]
        ],
        [
            func,
            neg_adt_inv,
            [[a, val]],
            '->',
            [val],
            [attrs, [effects, read, write, alloc, move, hp, trap, 'div', noreturn], [caps]],
            [
                block,
                entry,
                [[a, val]],
                ['=', [l0, i64], ['l.val.bits', a]],
                ['=', [l1, i64], ['l.and', l0, [i, 7]]],
                ['=', [l2, b1], ['l.eq', l1, [i, 5]]],
                [br, l2, lb0, els1]
            ],
            [
                block,
                lb0,
                nil,
                ['=', [l3, i64], ['l.load', [type, i64], a, [i, -5]]],
                ['=', [l4, i64], ['l.and', l3, [i, 248]]],
                ['=', [l5, b1], ['l.eq', l4, [i, 104]]],
                [br, l5, and2, els1]
            ],
            [
                block,
                and2,
                nil,
                ['=', [l8, i64], ['l.load', [type, i64], a, [i, 3]]],
                ['=', [c8, b1], ['l.ge', l8, [i, 1]]],
                [br, c8, and4, els1]
            ],
            [
                block,
                and4,
                nil,
                ['=', [v10, val], ['l.load', [type, val], a, [i, 11]]],
                ['=', [l11, i64], ['l.val.bits', v10]],
                ['=', [l12, i64], ['l.and', l11, [i, 7]]],
                ['=', [c11, b1], ['l.eq', l12, [i, 0]]],
                [br, c11, and6, lb3]
            ],
            [block, and6, nil, ['=', [c14, b1], ['l.ge', l11, [i, 80]]], [br, c14, and7, [lb4, c11]]],
            [block, and7, nil, ['=', [c16, b1], ['l.lt', l11, [i, 96]]], [br, c16, ok, [lb4, c11]]],
            [block, lb3, nil, ['=', [l18, b1], ['l.eq', l12, [i, 6]]], [br, l18, and8, els1]],
            [block, lb4, [[l19, b1]], [br, l19, and8, els1]],
            [block, and8, nil, ['=', [v19, val], ['h.const', [i, 10]]], [br, c11, lb5, lb6]],
            [block, lb5, nil, ['=', [l26, b1], ['l.ge', l11, [i, 80]]], [br, l26, and9, els1]],
            [
                block,
                lb6,
                nil,
                ['=', [l27, val], ['call.rt', [sym, rt_b_ge], v10, v19]],
                ['=', [l28, i64], ['l.val.bits', l27]],
                ['=', [l29, b1], ['l.ne', l28, [i, 7]]],
                [br, l29, and9, els1]
            ],
            [
                block,
                and9,
                nil,
                ['=', [v21, val], ['h.const', [i, 12]]],
                ['=', [l30, i64], ['l.val.bits', v10]],
                ['=', [l31, i64], ['l.and', l30, [i, 7]]],
                ['=', [l32, b1], ['l.eq', l31, [i, 0]]],
                [br, l32, lb8, lb9]
            ],
            [block, lb8, nil, ['=', [l33, b1], ['l.lt', l30, [i, 96]]], [br, l33, ok, els1]],
            [
                block,
                lb9,
                nil,
                ['=', [l34, val], ['call.rt', [sym, rt_b_lt], v10, v21]],
                ['=', [l35, i64], ['l.val.bits', l34]],
                ['=', [l36, b1], ['l.eq', l35, [i, 7]]],
                [br, l36, ok, els1]
            ],
            [block, ok, nil, [ret, a]],
            [block, els1, nil, ['=', [er, val], ['h.const', [data, str_rt]]], [trap, [sym, user], er]]
        ],
        [
            func,
            neg_constret_coll,
            [[p, b1]],
            '->',
            [val],
            [attrs, [effects, read, write, alloc, move, hp, trap, 'div', noreturn], [caps]],
            [block, entry, [[p, b1]], [br, p, b0, b1]],
            [
                block,
                b0,
                nil,
                ['=', [x0, val], ['h.const', [sym, 'a,s:b']]],
                ['=', [x1, val], ['h.const', [sym, c]]],
                ['=', [r0, val], ['call.rt', [sym, rt_alloc_vec2_wasm], x0, x1]],
                [ret, r0]
            ],
            [
                block,
                b1,
                nil,
                ['=', [y0, val], ['h.const', [sym, a]]],
                ['=', [y1, val], ['h.const', [sym, 'b,s:c']]],
                ['=', [r1, val], ['call.rt', [sym, rt_alloc_vec2_wasm], y0, y1]],
                [ret, r1]
            ]
        ],
        [
            func,
            pos_constret_same,
            [[p, b1]],
            '->',
            [val],
            [attrs, [effects], [caps]],
            [block, entry, [[p, b1]], [br, p, b0, b1]],
            [block, b0, nil, ['=', [x0, val], ['h.const', [i, 7]]], [ret, x0]],
            [block, b1, nil, ['=', [x1, val], ['h.const', [i, 7]]], [ret, x1]]
        ],
        [
            func,
            pos_match2_ok,
            [[v, val], [vl, val]],
            '->',
            [val],
            [attrs, [effects, read, write, alloc, move, hp, trap, 'div', noreturn], [caps]],
            [
                block,
                entry,
                [[v, val], [vl, val]],
                ['=', [lb, i64], ['l.val.bits', vl]],
                ['=', [c0, b1], ['l.ge', lb, [i, 8]]],
                [br, c0, brt, bmf]
            ],
            [block, brt, nil, ['=', [r, val], ['call.rt', [sym, rt_wasm_vref0], v]], [jump, bt, r]],
            [
                block,
                bt,
                [[tp, val]],
                ['=', [eb, i64], ['l.val.bits', tp]],
                ['=', [ce0, b1], ['l.eq', eb, [i, 80]]],
                [br, ce0, ch0, cx1]
            ],
            [block, ch0, nil, ['=', [ci0, b1], ['l.eq', lb, [i, 16]]], [br, ci0, a0, bma]],
            [block, cx1, nil, ['=', [xi1, b1], ['l.eq', eb, [i, 88]]], [br, xi1, ch1, bmf]],
            [block, ch1, nil, ['=', [ci1, b1], ['l.eq', lb, [i, 16]]], [br, ci1, a1, bma]],
            [block, a0, nil, [ret, v]],
            [block, a1, nil, [ret, vl]],
            [block, bma, nil, ['=', [em, val], ['h.const', [data, str_ma]]], [trap, [sym, user], em]],
            [block, bmf, nil, ['=', [ef, val], ['h.const', [data, str_mf]]], [trap, [sym, user], ef]]
        ]
    ].

%% Return true iff AIR function `fn` contains a `call.rt` to `callee`.
% local
xa_be_wasm_diet_fn_calls_p(Fn, Callee) ->
    Blks = xa_air_fn_blocks(Fn),
    Nb = xa_air_v_nblks(Blks),
    xa_be_wasm_diet_blks_call_p(Blks, 0, Nb, Callee).

%% Scan `blks[bi..nb-1]` for a `call.rt` to `callee`.
% local
xa_be_wasm_diet_blks_call_p(Blks, Bi, Nb, Callee) ->
    case (Bi >= Nb) of
        true -> nil;
        false ->
            Is = xa_air_blk_insts(xa_air_v_blk_at(Blks, Bi)),
            Ni = xa_air_v_ninsts(Is),
            case al_truthy(xa_be_wasm_diet_insts_call_p(Is, 0, Ni, Callee)) of
                true -> true;
                false -> xa_be_wasm_diet_blks_call_p(Blks, al_wrap((Bi + 1)), Nb, Callee)
            end
    end.

%% Scan `insts[i..ni-1]` for a `call.rt` to `callee`.
% local
xa_be_wasm_diet_insts_call_p(Insts, I, Ni, Callee) ->
    case (I >= Ni) of
        true -> nil;
        false ->
            Ins = xa_air_v_inst_at(Insts, I),
            A = xa_air_inst_args(Ins),
            case ((al_str(xa_air_inst_op(Ins)) =:= "call.rt") andalso
                (is_list(A) andalso A =/= []) andalso
                (xa_air_v_op_tag(al_car(A)) =:= 'imm-sym') andalso
                (al_str(xa_air_v_op_arg1(al_car(A))) =:= Callee)) of
                true -> true;
                false -> xa_be_wasm_diet_insts_call_p(Insts, al_wrap((I + 1)), Ni, Callee)
            end
    end.

%% Normalize internal `"user_str"` traps back to `"user"` across `blks[bi..nb-1]` for post-diet AIR verification.
% local
xa_be_wasm_diet_norm_ustr_blks(Blks, Bi, Nb, Acc) ->
    case (Bi >= Nb) of
        true -> xa_air_list_to_vec(lists:reverse(Acc));
        false ->
            B = xa_air_v_blk_at(Blks, Bi),
            Tm = xa_air_blk_term(B),
            Ta = case ((not (Tm =:= nil orelse Tm =:= [])) andalso (al_str(xa_air_term_op(Tm)) =:= "trap")) of
                true -> xa_air_term_args(Tm);
                false -> nil
            end,
            Ntm = case ((xa_list_len(Ta) =:= 2) andalso (al_str(xa_air_v_op_arg1(al_car(Ta))) =:= "user_str")) of
                true ->
                    xa_air_mk_term(
                        "trap",
                        [['imm-sym', "user"], al_nth(1, Ta)],
                        xa_air_term_src(Tm),
                        xa_air_term_attrs(Tm)
                    );
                false -> Tm
            end,
            xa_be_wasm_diet_norm_ustr_blks(
                Blks,
                al_wrap((Bi + 1)),
                Nb,
                al_cons(xa_air_mk_blk(
                    xa_air_blk_id(B),
                    xa_air_blk_name(B),
                    xa_air_blk_params(B),
                    xa_air_blk_insts(B),
                    Ntm,
                    xa_air_blk_attrs(B)
                ), Acc)
            )
    end.

%% Normalize `"user_str"` traps across all functions in `fns` for post-diet AIR verification.
% local
xa_be_wasm_diet_norm_ustr_fns(Fns, Acc) ->
    case (Fns =:= nil orelse Fns =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Fn = al_car(Fns),
            Bs = xa_air_fn_blocks(Fn),
            xa_be_wasm_diet_norm_ustr_fns(
                al_cdr(Fns),
                al_cons(xa_air_mk_fn(
                    xa_air_fn_name(Fn),
                    xa_air_fn_params(Fn),
                    xa_air_fn_rets(Fn),
                    xa_air_fn_effects(Fn),
                    xa_air_fn_caps(Fn),
                    xa_be_wasm_diet_norm_ustr_blks(Bs, 0, xa_air_v_nblks(Bs), nil),
                    xa_air_fn_valtbl(Fn),
                    xa_air_fn_valord(Fn),
                    xa_air_fn_blkidx(Fn),
                    xa_air_fn_attrs(Fn)
                ), Acc)
            )
    end.

%% Verify post-diet AIR module `m` with `xa-air-verify-mod-opts` after normalizing internal `user_str` traps.
% local
xa_be_wasm_diet_verify_post(M) ->
    M1 = xa_air_mk_mod(
        xa_air_mod_name(M),
        xa_air_mod_data(M),
        xa_be_wasm_diet_norm_ustr_fns(xa_air_mod_funcs(M), nil),
        xa_air_mod_attrs(M)
    ),
    Chk = xa_air_verify_mod_opts(M1, true),
    case al_truthy(al_car(Chk)) of
        true -> true;
        false -> error(("post-diet AIR verify failed: " ++ xa_air_drv_join_errs(al_nth(1, Chk), "")))
    end.

%% CLI self-test (`alien-compiler --call xa-be-wasm-diet-neg-selftest-cli`) verifying all negative diamond/guard/dedup
%% counterexamples stay un-rewritten and positive rewrites pass `xa-air-verify-mod-opts` post-diet.
% !caps: (!io !try)
xa_be_wasm_diet_neg_selftest_cli() ->
    Pa = xa_air_parse_mod(xa_be_wasm_diet_neg_fixture_a()),
    Ma = case al_truthy(xa_air_err_p(Pa)) of
        true -> error(al_cdr(Pa));
        false -> al_cdr(Pa)
    end,
    Ca = xa_air_verify_mod_opts(Ma, true),
    _A0 = case al_truthy(al_car(Ca)) of
        true -> true;
        false -> error(xa_air_drv_join_errs(al_nth(1, Ca), ""))
    end,
    Pb = xa_air_parse_mod(xa_be_wasm_diet_neg_fixture_b()),
    Mb0 = case al_truthy(xa_air_err_p(Pb)) of
        true -> error(al_cdr(Pb));
        false -> al_cdr(Pb)
    end,
    Cb = xa_air_verify_mod_opts(Mb0, true),
    _B0 = case al_truthy(al_car(Cb)) of
        true -> true;
        false -> error(xa_air_drv_join_errs(al_nth(1, Cb), ""))
    end,
    Dmb = xa_air_build_data_map_loop(xa_air_mod_data(Mb0), #{}),
    Mb = xa_be_wasm_spec_print_mod(Mb0, Dmb),
    TdCmp = [nil, nil, nil, nil, nil, nil, nil, nil, al_put(#{}, "compact", true)],
    TdDbg = [nil, nil, nil, nil, nil, nil, nil, nil, al_put(al_put(#{}, "compact", true), "dbg", true)],
    Oa = xa_be_wasm_spec_f64_mod(Ma, nil, TdCmp),
    Ob = xa_be_wasm_spec_f64_mod(Mb, nil, TdCmp),
    Obd = xa_be_wasm_spec_f64_mod(Mb, nil, TdDbg),
    _V1 = xa_be_wasm_diet_verify_post(Oa),
    _V2 = xa_be_wasm_diet_verify_post(Ob),
    _V3 = xa_be_wasm_diet_verify_post(Obd),
    Fa = xa_air_mod_funcs(Oa),
    Fb = xa_air_mod_funcs(Ob),
    Fbd = xa_air_mod_funcs(Obd),
    Ok = case (not al_truthy(xa_be_wasm_diet_fn_calls_p(al_nth(0, Fa), "rt_wasm_vref1"))) of
        true ->
            case (not al_truthy(xa_be_wasm_diet_fn_calls_p(al_nth(1, Fa), "rt_wasm_vref1"))) of
                true ->
                    case (not al_truthy(xa_be_wasm_diet_fn_calls_p(al_nth(2, Fa), "rt_b_vec_len"))) of
                        true ->
                            case (xa_air_v_nblks(xa_air_fn_blocks(al_nth(3, Fa))) =:= 6) of
                                true ->
                                    case (xa_air_v_nblks(xa_air_fn_blocks(al_nth(4, Fa))) =:= 6) of
                                        true ->
                                            case (not al_truthy(xa_be_wasm_diet_fn_calls_p(al_nth(0, Fb), "rt_wasm_match_adt2"))) of
                                                true ->
                                                    case (not al_truthy(xa_be_wasm_diet_fn_calls_p(al_nth(1, Fb), "rt_wasm_chk_adt"))) of
                                                        true ->
                                                            case (xa_air_v_nblks(xa_air_fn_blocks(al_nth(2, Fb))) =:= 3) of
                                                                true ->
                                                                    case (xa_air_v_nblks(xa_air_fn_blocks(al_nth(3, Fb))) =:= 2) of
                                                                        true ->
                                                                            case (xa_air_v_nblks(xa_air_fn_blocks(al_nth(3, Fbd))) =:= 3) of
                                                                                true ->
                                                                                    xa_be_wasm_diet_fn_calls_p(al_nth(4, Fb), "rt_wasm_match_adt2");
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
            print("[PASS] wasm compact diet negative/positive + post-diet AIR verify self-test"),
            0;
        false -> error("wasm compact diet negative/positive assertion failed")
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

al_try(Thunk) ->
    try {al_vec, [ok, Thunk()]}
    catch _:Reason -> {al_vec, [err, Reason]}
    end.

al_pairp([_ | _]) -> true;
al_pairp(_) -> false.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

