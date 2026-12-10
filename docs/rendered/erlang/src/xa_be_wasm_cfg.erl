% [Alien pure view (erlang) | 79 fns, 0 structs | 1 effectful]
-module(alien_mod).
-export([xa_be_wasm_scfg_plan/3, xa_be_wasm_scfg_depth/4, xa_be_wasm_scfg_emit_body/3, xa_be_wasm_scfg_selftest_cli/0, xa_be_wasm_may_grow_p/2, xa_be_wasm_mchk_plan/6, xa_be_wasm_inline_mem_p/3, xa_be_wasm_chk_limit_fx/3, xa_be_wasm_addr_inline/6, xa_be_wasm_addrx_inline/8, xa_be_wasm_emit_load_opt/6, xa_be_wasm_emit_store_opt/6, xa_be_wasm_emit_loadx_opt/5, xa_be_wasm_emit_storex_opt/5, xa_be_wasm_emit_call_inline/5]).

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

%% Extract `(list base-var const-off width is-load)` for a fixed-offset `l.load*`/`l.store*`, or `nil`.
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
            true -> [xa_air_v_op_arg1(Bop), xa_air_v_op_arg1(Off), xa_be_wasm_mem_width(Mty), true];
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
                true -> [xa_air_v_op_arg1(Bop_1), xa_air_v_op_arg1(Off_1), xa_be_wasm_mem_width(Mty_1), nil];
                false -> nil
            end;
            false -> nil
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

%% Push an already-proven-safe i32 address `(wrap(base) + k) mod 2^32` (zero bounds check, exact for all 64-bit bases).
% local
xa_be_wasm_unchecked_addr(Base, K, Fx, Mc, Acc) ->
    R0 = xa_be_wasm_op(Base, 126, nil, Fx, Mc, Acc),
    A1 = xa_obj_wasm_op(167, al_car(R0)),
    al_cons(case (K == 0) of
    true -> A1;
    false -> xa_obj_wasm_op(106, xa_obj_wasm_i32_const(K, A1))
end, al_cdr(R0)).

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
        true -> R = xa_be_wasm_unchecked_addr(al_nth(0, Rest), xa_air_v_op_arg1(Off), Fx, Mc, Acc),
        al_cons(xa_be_wasm_set(xa_air_v_dst_name(D), xa_be_wasm_mem_vt(Mty), Fx, xa_be_wasm_load_ty(Mty, al_car(R))), al_cdr(R));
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
        true -> R0 = xa_be_wasm_unchecked_addr(al_nth(0, Rest), xa_air_v_op_arg1(Off), Fx, Mc, Acc),
        R1 = xa_be_wasm_op(Vop, xa_be_wasm_mem_vt(Mty), nil, Fx, al_cdr(R0), al_car(R0)),
        al_cons(xa_be_wasm_store_ty(Mty, al_car(R1)), al_cdr(R1));
        false -> case al_truthy(xa_be_wasm_inline_mem_p(Bi, Fx, Mc)) of
            true -> R0_1 = xa_be_wasm_addr_inline(al_nth(0, Rest), Off, xa_be_wasm_mem_width(Mty), Fx, Mc, Acc),
            R1_1 = xa_be_wasm_op(Vop, xa_be_wasm_mem_vt(Mty), nil, Fx, al_cdr(R0_1), al_car(R0_1)),
            al_cons(xa_be_wasm_store_ty_o(Mty, xa_be_wasm_moff(Off), al_car(R1_1)), al_cdr(R1_1));
            false -> xa_be_wasm_emit_store(Ins, Fx, Mc, Acc)
        end
    end.

%% Optimized `l.loadx` lowering: inlines biased indexed bounds checks inside hot non-compact loops.
xa_be_wasm_emit_loadx_opt(Ins, Bi, Fx, Mc, Acc) ->
    case (not al_truthy(xa_be_wasm_inline_mem_p(Bi, Fx, Mc))) of
        true -> xa_be_wasm_emit_loadx_diet(Ins, Fx, Mc, Acc);
        false ->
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
            R = xa_be_wasm_addrx_inline(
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
    xa_be_wasm_load_ty_o(Mty, xa_be_wasm_moff(Off), al_car(R))
), al_cdr(R))
    end.

%% Optimized `l.storex` lowering: inlines biased indexed bounds checks inside hot non-compact loops.
xa_be_wasm_emit_storex_opt(Ins, Bi, Fx, Mc, Acc) ->
    case (not al_truthy(xa_be_wasm_inline_mem_p(Bi, Fx, Mc))) of
        true -> xa_be_wasm_emit_storex_diet(Ins, Fx, Mc, Acc);
        false ->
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
            R0 = xa_be_wasm_addrx_inline(
                al_nth(0, Rest),
                al_nth(1, Rest),
                al_nth(2, Rest),
                Off,
                xa_be_wasm_mem_width(Mty),
                Fx,
                Mc,
                Acc
            ),
            R1 = xa_be_wasm_op(Vop, xa_be_wasm_mem_vt(Mty), nil, Fx, al_cdr(R0), al_car(R0)),
            al_cons(xa_be_wasm_store_ty_o(Mty, xa_be_wasm_moff(Off), al_car(R1)), al_cdr(R1))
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

