% [Alien pure view (erlang) | 46 fns, 0 structs | 1 effectful]
-module(alien_mod).
-export([xal_mv_box_forms/1, xal_st_mv_boxing/0]).

%% Lowercased name of a non-nil symbol, or "" for anything else.
% local
% -spec xal_mv_nm(any()) -> string().
xal_mv_nm(X) ->
    case (is_atom(X) andalso (not (X =:= nil orelse X =:= []))) of
        true -> string:lowercase(al_str(X));
        false -> ""
    end.

%% True when a symbol spells the reserved boxing prefix in any letter case.
% local
% -spec xal_mv_reserved_p(any()) -> boolean().
xal_mv_reserved_p(X) ->
    S = xal_mv_nm(X),
    case xal_str_starts_with_p(S, "xal-mv") of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            xal_str_starts_with_p(S, "xalmv")
    end.

%% Worklist scan of every atom (quoted data included) for a reserved boxing name.
% local
% -spec xal_mv_any_reserved(any()) -> boolean().
xal_mv_any_reserved(Stk) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> nil;
        false -> case al_pairp(al_car(Stk)) of
            true -> xal_mv_any_reserved([al_car(al_car(Stk)) | al_cons(al_cdr(al_car(Stk)), al_cdr(Stk))]);
            false -> case al_vecp(al_car(Stk)) of
                true -> xal_mv_any_reserved((xal_vec_to_list(al_car(Stk)) ++ al_cdr(Stk)));
                false -> case al_truthy(xal_mv_reserved_p(al_car(Stk))) of
                    true -> true;
                    false -> xal_mv_any_reserved(al_cdr(Stk))
                end
            end
        end
    end.

%% Counts every occurrence, in any letter case, of each lowercased symbol name across the whole program.
% local
xal_mv_count_syms(Stk, Acc) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Acc;
        false -> case al_pairp(al_car(Stk)) of
            true -> xal_mv_count_syms([al_car(al_car(Stk)) | al_cons(al_cdr(al_car(Stk)), al_cdr(Stk))], Acc);
            false -> case al_vecp(al_car(Stk)) of
                true -> xal_mv_count_syms((xal_vec_to_list(al_car(Stk)) ++ al_cdr(Stk)), Acc);
                false -> case (is_atom(al_car(Stk)) andalso (not al_null(al_car(Stk)))) of
                    true -> K = xal_mv_nm(al_car(Stk)),
                    xal_mv_count_syms(al_cdr(Stk), al_put(Acc, K, al_wrap((1 + al_map_get_or(Acc, K, 0)))));
                    false -> xal_mv_count_syms(al_cdr(Stk), Acc)
                end
            end
        end
    end.

%% Component types of a homogeneous fixnum product with at least two slots, or nil.
% local
xal_mv_ret_types(Ty) ->
    case ((is_list(Ty) andalso Ty =/= []) andalso
        (xal_mv_nm(al_car(Ty)) =:= "values") andalso
        al_truthy(xal_proper_list_p(Ty)) andalso
        (xal_proper_list_len(al_cdr(Ty)) >= 2) andalso
        (xal_proper_list_len(al_cdr(Ty)) =< 8) andalso
        al_truthy(xal_mv_all_i64_p(al_cdr(Ty)))) of
        true -> al_cdr(Ty);
        false -> nil
    end.

%% Keep the boxing bridge limited to the fixnum ABI used for limb arithmetic.
% local
% -spec xal_mv_all_i64_p(any()) -> boolean().
xal_mv_all_i64_p(Tys) ->
    case (Tys =:= nil orelse Tys =:= []) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (al_car(Tys) =:= i64) of true -> xal_mv_all_i64_p(al_cdr(Tys)); false -> nil end
    end.

%% Do not box before declarations that can change name resolution or produce more code.
% local
% -spec xal_mv_expanded_top_p(any()) -> boolean().
xal_mv_expanded_top_p(Forms) ->
    case (Forms =:= nil orelse Forms =:= []) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case al_pairp(al_car(Forms)) of
                true ->
                    case ((al_car(al_car(Forms)) =:= def) orelse (al_car(al_car(Forms)) =:= 'def-')) of
                        true ->
                            xal_mv_expanded_top_p(al_cdr(Forms));
                        false -> nil
                    end;
                false -> nil
            end
    end.

%% Candidate shape `(def|def- name params -> (values ...) body)`: returns `(name . types)` or nil.
% local
xal_mv_candidate(F) ->
    case ((is_list(F) andalso F =/= []) andalso
        al_truthy(xal_proper_list_p(F)) andalso
        (xal_proper_list_len(F) =:= 6) andalso
        ((al_car(F) =:= def) orelse (al_car(F) =:= 'def-')) andalso
        is_atom(al_nth(1, F)) andalso
        (not al_null(al_nth(1, F))) andalso
        (xal_mv_nm(al_nth(3, F)) =:= "->")) of
        true ->
            Tys = xal_mv_ret_types(al_nth(4, F)),
            case (Tys =:= nil orelse Tys =:= []) of
                true -> nil;
                false -> al_cons(al_nth(1, F), Tys)
            end;
        false -> nil
    end.

%% Counts the top-level definitions of each lowercased name.
% local
xal_mv_def_counts(Forms, Acc) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> Acc;
        false ->
            Nm = xal_roots_def_name(al_car(Forms)),
            xal_mv_def_counts(
                al_cdr(Forms),
                case (Nm =:= nil orelse Nm =:= []) of
                    true -> Acc;
                    false -> xal_mv_hit(Acc, Nm)
                end
            )
    end.

%% Initial candidate map: lowercased name -> component types, for names defined exactly once.
% local
xal_mv_candidates(Forms, Defs, Acc) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> Acc;
        false ->
            C = xal_mv_candidate(al_car(Forms)),
            xal_mv_candidates(
                al_cdr(Forms),
                Defs,
                case ((not (C =:= nil orelse C =:= [])) andalso (al_map_get_or(Defs, xal_mv_nm(al_car(C)), 0) =:= 1)) of
                    true -> al_put(Acc, xal_mv_nm(al_car(C)), al_cdr(C));
                    false -> Acc
                end
            )
    end.

%% Whether symbol x names a member of the candidate map s.
% local
xal_mv_mem(S, X) ->
    (is_atom(X) andalso (not (X =:= nil orelse X =:= [])) andalso maps:is_key(xal_mv_nm(X), S)).

%% Body forms of a let-like form after its header (or nil when malformed).
% local
xal_mv_tail_of(E, Skip) ->
    case (al_truthy(xal_proper_list_p(E)) andalso (xal_proper_list_len(E) > Skip)) of
        true -> xal_mv_drop(Skip, E);
        false -> nil
    end.

%% Drops the first n elements of a list.
% local
xal_mv_drop(N, Xs) ->
    case ((N =< 0) orelse (not (is_list(Xs) andalso Xs =/= []))) of
        true -> Xs;
        false -> xal_mv_drop(al_wrap((N - 1)), al_cdr(Xs))
    end.

%% Last element of a non-empty list.
% local
xal_mv_last(Xs) ->
    case al_pairp(al_cdr(Xs)) of
        true -> xal_mv_last(al_cdr(Xs));
        false -> al_car(Xs)
    end.

%% True when e, in tail position of a boxed definition with types tys, always yields the n boxed values.
% local
xal_mv_tail_ok(E, S, Tys) ->
    case (not ((is_list(E) andalso E =/= []) andalso al_truthy(xal_proper_list_p(E)))) of
        true -> nil;
        false ->
            H = xal_mv_nm(al_car(E)),
            case (H =:= "values") of
                true -> (xal_proper_list_len(al_cdr(E)) =:= xal_proper_list_len(Tys));
                false -> case al_truthy(xal_mv_mem(S, al_car(E))) of
                    true -> (maps:get(xal_mv_nm(al_car(E)), S, nil) =:= Tys);
                    false -> case (H =:= "if") of
                        true -> case (xal_proper_list_len(E) =:= 4) of
                            true ->
                                case al_truthy(xal_mv_tail_ok(al_nth(2, E), S, Tys)) of
                                    true ->
                                        xal_mv_tail_ok(al_nth(3, E), S, Tys);
                                    false -> nil
                                end;
                            false -> nil
                        end;
                        false -> case (H =:= "cond") of
                            true -> xal_mv_cond_ok(al_cdr(E), S, Tys);
                            false -> case ((H =:= "let") orelse (H =:= "let*")) of
                                true -> xal_mv_last_ok(xal_mv_tail_of(E, 2), S, Tys);
                                false -> case ((H =:= "bind") orelse (H =:= "mv-let")) of
                                    true -> xal_mv_last_ok(xal_mv_tail_of(E, 3), S, Tys);
                                    false -> case (H =:= "progn") of
                                        true -> xal_mv_last_ok(al_cdr(E), S, Tys);
                                        false -> nil
                                    end
                                end
                            end
                        end
                    end
                end
            end
    end.

%% The last form of a non-empty body is tail-ok.
% local
xal_mv_last_ok(Body, S, Tys) ->
    case (is_list(Body) andalso Body =/= []) of
        true ->
            xal_mv_tail_ok(xal_mv_last(Body), S, Tys);
        false -> nil
    end.

%% Every cond clause has a body whose last form is tail-ok and the final clause is an `else` / `t` default.
% local
xal_mv_cond_ok(Cls, S, Tys) ->
    case (not (is_list(Cls) andalso Cls =/= [])) of
        true -> nil;
        false -> case (not (al_pairp(al_car(Cls)) andalso
            al_truthy(xal_proper_list_p(al_car(Cls))) andalso
            al_pairp(al_cdr(al_car(Cls))))) of
            true -> nil;
            false -> case (not al_truthy(xal_mv_last_ok(al_cdr(al_car(Cls)), S, Tys))) of
                true -> nil;
                false -> case al_null(al_cdr(Cls)) of
                    true -> ((al_car(al_car(Cls)) =:= true) orelse (xal_mv_nm(al_car(al_car(Cls))) =:= "else"));
                    false -> xal_mv_cond_ok(al_cdr(Cls), S, Tys)
                end
            end
        end
    end.

%% Adds one recognized use of name x to the counter map.
% local
xal_mv_hit(Acc, X) ->
    K = xal_mv_nm(X),
    al_put(Acc, K, al_wrap((1 + al_map_get_or(Acc, K, 0)))).

%% Walks a list of forms in non-tail position.
% local
xal_mv_walk_all(Es, S, Own, Acc) ->
    case (not (is_list(Es) andalso Es =/= [])) of
        true -> Acc;
        false -> xal_mv_walk_all(al_cdr(Es), S, Own, xal_mv_walk(al_car(Es), S, Own, nil, Acc))
    end.

%% Walks a body: every form but the last in non-tail position, the last with the given tail flag.
% local
xal_mv_walk_body(Es, S, Own, Tail, Acc) ->
    case (not (is_list(Es) andalso Es =/= [])) of
        true -> Acc;
        false -> case al_null(al_cdr(Es)) of
            true -> xal_mv_walk(al_car(Es), S, Own, Tail, Acc);
            false -> xal_mv_walk_body(al_cdr(Es), S, Own, Tail, xal_mv_walk(al_car(Es), S, Own, nil, Acc))
        end
    end.

%% Walks the values of a let header in non-tail position.
% local
xal_mv_walk_binds(Bs, S, Own, Acc) ->
    case (not (is_list(Bs) andalso Bs =/= [])) of
        true -> Acc;
        false ->
            xal_mv_walk_binds(
                al_cdr(Bs),
                S,
                Own,
                case (al_pairp(al_car(Bs)) andalso al_pairp(al_cdr(al_car(Bs)))) of
                    true -> xal_mv_walk(al_car(al_cdr(al_car(Bs))), S, Own, nil, Acc);
                    false -> Acc
                end
            )
    end.

%% Walks cond clauses: tests in non-tail position, clause bodies with the tail flag.
% local
xal_mv_walk_cond(Cls, S, Own, Tail, Acc) ->
    case (not (is_list(Cls) andalso Cls =/= [])) of
        true -> Acc;
        false ->
            xal_mv_walk_cond(
                al_cdr(Cls),
                S,
                Own,
                Tail,
                case al_pairp(al_car(Cls)) of
                    true ->
                        xal_mv_walk_body(
                            al_cdr(al_car(Cls)),
                            S,
                            Own,
                            Tail,
                            xal_mv_walk(al_car(al_car(Cls)), S, Own, nil, Acc)
                        );
                    false -> Acc
                end
            )
    end.

%% Only typed scalar binders are within the fixnum boxing bridge.
% local
% -spec xal_mv_i64_binders_p(any()) -> boolean().
xal_mv_i64_binders_p(Bs) ->
    case (Bs =:= nil orelse Bs =:= []) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            begin
                B = al_car(Bs),
                case (is_list(B) andalso B =/= []) of
                    true ->
                        case is_atom(al_car(B)) of
                            true ->
                                case (not al_null(al_car(B))) of
                                    true ->
                                        case (al_cdr(B) =:= [i64]) of true -> xal_mv_i64_binders_p(al_cdr(Bs)); false -> nil end;
                                    false -> nil
                                end;
                            false -> nil
                        end;
                    false -> nil
                end
            end
    end.

%% A direct bind with an i64 binder for each boxed result, preserving its original annotation.
% local
xal_mv_boxed_bind_p(E, S) ->
    case al_truthy(xal_proper_list_p(E)) of
        true ->
            case (xal_proper_list_len(E) >= 4) of
                true ->
                    case ((al_car(E) =:= bind) orelse (al_car(E) =:= 'mv-let')) of
                        true ->
                            case al_truthy(xal_proper_list_p(al_nth(1, E))) of
                                true ->
                                    case al_truthy(xal_mv_i64_binders_p(al_nth(1, E))) of
                                        true ->
                                            case al_pairp(al_nth(2, E)) of
                                                true ->
                                                    case al_truthy(xal_proper_list_p(al_nth(2, E))) of
                                                        true ->
                                                            case al_truthy(xal_mv_mem(S, al_car(al_nth(2, E)))) of
                                                                true ->
                                                                    (xal_proper_list_len(al_nth(1, E)) =:= xal_proper_list_len(maps:get(xal_mv_nm(al_car(al_nth(2, E))), S, nil)));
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

%% Counts the recognized uses of boxed names in e (own: the types of the enclosing boxed definition, or nil).
% local
xal_mv_walk(E, S, Own, Tail, Acc) ->
    case (not (is_list(E) andalso E =/= [])) of
        true -> Acc;
        false ->
            H = al_car(E),
            case (H =:= quote) of
                true -> Acc;
                false -> case (not al_truthy(xal_proper_list_p(E))) of
                    true -> xal_mv_walk_all([al_car(E), al_cdr(E)], S, Own, Acc);
                    false -> case al_truthy(xal_mv_boxed_bind_p(E, S)) of
                        true -> xal_mv_walk_body(
                            xal_mv_drop(3, E),
                            S,
                            Own,
                            Tail,
                            xal_mv_walk_all(al_cdr(al_nth(2, E)), S, Own, xal_mv_hit(Acc, al_car(al_nth(2, E))))
                        );
                        false -> case (((H =:= bind) orelse (H =:= 'mv-let')) andalso (xal_proper_list_len(E) >= 4)) of
                            true -> xal_mv_walk_body(xal_mv_drop(3, E), S, Own, Tail, xal_mv_walk(al_nth(2, E), S, Own, nil, Acc));
                            false -> case (((H =:= 'let') orelse (H =:= 'let*')) andalso (xal_proper_list_len(E) >= 3)) of
                                true -> xal_mv_walk_body(xal_mv_drop(2, E), S, Own, Tail, xal_mv_walk_binds(al_nth(1, E), S, Own, Acc));
                                false -> case ((H =:= 'if') andalso (xal_proper_list_len(E) =:= 4)) of
                                    true -> xal_mv_walk(
                                        al_nth(3, E),
                                        S,
                                        Own,
                                        Tail,
                                        xal_mv_walk(al_nth(2, E), S, Own, Tail, xal_mv_walk(al_nth(1, E), S, Own, nil, Acc))
                                    );
                                    false -> case (H =:= 'cond') of
                                        true -> xal_mv_walk_cond(al_cdr(E), S, Own, Tail, Acc);
                                        false -> case (H =:= progn) of
                                            true -> xal_mv_walk_body(al_cdr(E), S, Own, Tail, Acc);
                                            false -> case (al_truthy(Tail) andalso
                                                (not (Own =:= nil orelse Own =:= [])) andalso
                                                al_truthy(xal_mv_mem(S, H)) andalso
                                                (maps:get(xal_mv_nm(H), S, nil) =:= Own)) of
                                                true -> xal_mv_walk_all(al_cdr(E), S, Own, xal_mv_hit(Acc, H));
                                                false -> case is_atom(H) of
                                                    true -> xal_mv_walk_all(al_cdr(E), S, Own, Acc);
                                                    false -> xal_mv_walk_all(E, S, Own, Acc)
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

%% Counts recognized uses across all top-level definitions; the walk only enters the body of a definition.
% local
xal_mv_walk_forms(Forms, S, Acc) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> Acc;
        false ->
            F = al_car(Forms),
            C = xal_mv_candidate(F),
            Own = case ((not (C =:= nil orelse C =:= [])) andalso al_truthy(xal_mv_mem(S, al_car(C)))) of
                true -> al_cdr(C);
                false -> nil
            end,
            Acc2 = case ((is_list(F) andalso F =/= []) andalso
                al_truthy(xal_proper_list_p(F)) andalso
                (not al_null(xal_roots_def_name(F)))) of
                true ->
                    case (Own =:= nil orelse Own =:= []) of
                        true -> xal_mv_walk_all(al_cdr(al_cdr(F)), S, nil, Acc);
                        false -> xal_mv_walk(al_nth(5, F), S, Own, true, Acc)
                    end;
                false -> xal_mv_walk_all([F], S, nil, Acc)
            end,
            xal_mv_walk_forms(al_cdr(Forms), S, Acc2)
    end.

%% Members whose body is tail-ok and whose every occurrence (beyond the defining name) is a recognized use.
% local
xal_mv_keep(Forms, S, Counts, Hits, Acc) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> Acc;
        false ->
            C = xal_mv_candidate(al_car(Forms)),
            K = case (C =:= nil orelse C =:= []) of
                true -> "";
                false -> xal_mv_nm(al_car(C))
            end,
            Ok = case (not (C =:= nil orelse C =:= [])) of
                true ->
                    case maps:is_key(K, S) of
                        true ->
                            case al_truthy(xal_mv_tail_ok(al_nth(5, al_car(Forms)), S, al_cdr(C))) of
                                true ->
                                    (al_map_get_or(Counts, K, 0) =:= al_wrap((1 + al_map_get_or(Hits, K, 0))));
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end,
            xal_mv_keep(
                al_cdr(Forms),
                S,
                Counts,
                Hits,
                case al_truthy(Ok) of
                    true -> al_put(Acc, K, al_cdr(C));
                    false -> Acc
                end
            )
    end.

%% Shrinks the candidate set to its greatest fixed point.
% local
xal_mv_fix(Forms, S, Counts) ->
    S2 = xal_mv_keep(Forms, S, Counts, xal_mv_walk_forms(Forms, S, #{}), #{}),
    case (al_len(maps:keys(S2)) =:= al_len(maps:keys(S))) of
        true -> S;
        false -> xal_mv_fix(Forms, S2, Counts)
    end.

%% Assigns one struct index per distinct component type list in source order: list of (types . index).
% local
xal_mv_structs(Forms, S, Acc) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> lists:reverse(Acc);
        false ->
            C = xal_mv_candidate(al_car(Forms)),
            Tys = case ((not (C =:= nil orelse C =:= [])) andalso al_truthy(xal_mv_mem(S, al_car(C)))) of
                true -> al_cdr(C);
                false -> nil
            end,
            xal_mv_structs(
                al_cdr(Forms),
                S,
                case ((Tys =:= nil orelse Tys =:= []) orelse (not al_null(xal_mv_assoc(Tys, Acc)))) of
                    true -> Acc;
                    false -> al_cons(al_cons(Tys, al_wrap((1 + al_len(Acc)))), Acc)
                end
            )
    end.

%% Struct index of a component type list.
% local
xal_mv_assoc(Tys, Tab) ->
    case (Tab =:= nil orelse Tab =:= []) of
        true -> nil;
        false -> case (al_car(al_car(Tab)) =:= Tys) of
            true -> al_cdr(al_car(Tab));
            false -> xal_mv_assoc(Tys, al_cdr(Tab))
        end
    end.

%% Generated symbols: struct name, constructor, accessor and the depth-indexed temporary.
% local
xal_mv_sname(K) ->
    al_sym(("XalMv" ++ al_str(K))).

% local
xal_mv_make(K) ->
    al_sym(("make-xalmv" ++ al_str(K))).

% local
xal_mv_acc(K, I) ->
    al_sym(("xalmv" ++ al_str(K) ++ "-v" ++ al_str(I))).

% local
xal_mv_tmp(D) ->
    al_sym(("xal-mv-t" ++ al_str(D))).

%% `(struct XalMvK (v0 T1) ...)` declarations for the struct table.
% local
xal_mv_struct_forms(Tab, Acc) ->
    case (Tab =:= nil orelse Tab =:= []) of
        true -> lists:reverse(Acc);
        false ->
            xal_mv_struct_forms(
                al_cdr(Tab),
                al_cons([struct | al_cons(xal_mv_sname(al_cdr(al_car(Tab))), xal_mv_fields(al_car(al_car(Tab)), 0, nil))], Acc)
            )
    end.

%% Field list `(v0 T1) (v1 T2) ...`.
% local
xal_mv_fields(Tys, I, Acc) ->
    case (Tys =:= nil orelse Tys =:= []) of
        true -> lists:reverse(Acc);
        false ->
            xal_mv_fields(
                al_cdr(Tys),
                al_wrap((I + 1)),
                al_cons([al_sym(("v" ++ al_str(I))), al_car(Tys)], Acc)
            )
    end.

%% Accessor bindings for the binders of a rewritten bind, keeping each binder's type annotation.
% local
xal_mv_acc_binds(Bs, K, I, Tmp, Acc) ->
    case (Bs =:= nil orelse Bs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            xal_mv_acc_binds(
                al_cdr(Bs),
                K,
                al_wrap((I + 1)),
                Tmp,
                al_cons([al_car(Bs), [xal_mv_acc(K, I), Tmp]], Acc)
            )
    end.

%% Rewrites a list of forms in non-tail position.
% local
xal_mv_rw_all(Es, Ctx, D) ->
    case (not (is_list(Es) andalso Es =/= [])) of
        true -> Es;
        false -> al_cons(xal_mv_rw(al_car(Es), Ctx, nil, D), xal_mv_rw_all(al_cdr(Es), Ctx, D))
    end.

%% Rewrites a body: the last form keeps the tail flag.
% local
xal_mv_rw_body(Es, Ctx, Tail, D) ->
    case (not (is_list(Es) andalso Es =/= [])) of
        true -> Es;
        false -> case al_null(al_cdr(Es)) of
            true -> [xal_mv_rw(al_car(Es), Ctx, Tail, D)];
            false -> al_cons(xal_mv_rw(al_car(Es), Ctx, nil, D), xal_mv_rw_body(al_cdr(Es), Ctx, Tail, D))
        end
    end.

%% Rewrites the values of a let header.
% local
xal_mv_rw_binds(Bs, Ctx, D) ->
    case (not (is_list(Bs) andalso Bs =/= [])) of
        true -> Bs;
        false ->
            al_cons(case (al_pairp(al_car(Bs)) andalso al_pairp(al_cdr(al_car(Bs)))) of
    true -> [al_car(al_car(Bs)), xal_mv_rw(al_car(al_cdr(al_car(Bs))), Ctx, nil, D)];
    false -> al_car(Bs)
end, xal_mv_rw_binds(al_cdr(Bs), Ctx, D))
    end.

%% Rewrites cond clauses.
% local
xal_mv_rw_cond(Cls, Ctx, Tail, D) ->
    case (not (is_list(Cls) andalso Cls =/= [])) of
        true -> Cls;
        false ->
            al_cons(case al_pairp(al_car(Cls)) of
    true -> al_cons(xal_mv_rw(al_car(al_car(Cls)), Ctx, nil, D), xal_mv_rw_body(al_cdr(al_car(Cls)), Ctx, Tail, D));
    false -> al_car(Cls)
end, xal_mv_rw_cond(al_cdr(Cls), Ctx, Tail, D))
    end.

%% Rewrites a boxed bind to `(let (((tmp XalMvK) call)) (let* ((b (xalmvK-vi tmp)) ...) body ...))`.
% local
xal_mv_rw_bind(E, Ctx, Tail, D) ->
    S = al_at(Ctx, 0),
    K = xal_mv_assoc(maps:get(xal_mv_nm(al_car(al_nth(2, E))), S, nil), al_at(Ctx, 1)),
    Tmp = xal_mv_tmp(D),
    Call = al_cons(al_car(al_nth(2, E)), xal_mv_rw_all(al_cdr(al_nth(2, E)), Ctx, D)),
    [
        'let',
        [[[Tmp, xal_mv_sname(K)], Call]],
        ['let*' | al_cons(xal_mv_acc_binds(al_nth(1, E), K, 0, Tmp, nil), xal_mv_rw_body(xal_mv_drop(3, E), Ctx, Tail, al_wrap((D + 1))))]
    ].

%% Rewrites e; ctx is #(boxed-set struct-table own-index-or-nil), tail marks a boxed definition's tail position.
% local
xal_mv_rw(E, Ctx, Tail, D) ->
    case (not ((is_list(E) andalso E =/= []) andalso al_truthy(xal_proper_list_p(E)))) of
        true -> E;
        false ->
            H = al_car(E),
            case (H =:= quote) of
                true -> E;
                false -> case al_truthy(xal_mv_boxed_bind_p(E, al_at(Ctx, 0))) of
                    true -> xal_mv_rw_bind(E, Ctx, Tail, D);
                    false -> case (((H =:= bind) orelse (H =:= 'mv-let')) andalso (xal_proper_list_len(E) >= 4)) of
                        true -> [H | [al_nth(1, E) | al_cons(xal_mv_rw(al_nth(2, E), Ctx, nil, D), xal_mv_rw_body(xal_mv_drop(3, E), Ctx, Tail, D))]];
                        false -> case (((H =:= 'let') orelse (H =:= 'let*')) andalso (xal_proper_list_len(E) >= 3)) of
                            true -> [H | al_cons(xal_mv_rw_binds(al_nth(1, E), Ctx, D), xal_mv_rw_body(xal_mv_drop(2, E), Ctx, Tail, D))];
                            false -> case ((H =:= 'if') andalso (xal_proper_list_len(E) =:= 4)) of
                                true -> [
                                    'if',
                                    xal_mv_rw(al_nth(1, E), Ctx, nil, D),
                                    xal_mv_rw(al_nth(2, E), Ctx, Tail, D),
                                    xal_mv_rw(al_nth(3, E), Ctx, Tail, D)
                                ];
                                false -> case (H =:= 'cond') of
                                    true -> al_cons('cond', xal_mv_rw_cond(al_cdr(E), Ctx, Tail, D));
                                    false -> case (H =:= progn) of
                                        true -> al_cons(progn, xal_mv_rw_body(al_cdr(E), Ctx, Tail, D));
                                        false -> case (al_truthy(Tail) andalso (not al_null(al_at(Ctx, 2))) andalso (xal_mv_nm(H) =:= "values")) of
                                            true -> al_cons(xal_mv_make(al_at(Ctx, 2)), xal_mv_rw_all(al_cdr(E), Ctx, D));
                                            false -> case is_atom(H) of
                                                true -> al_cons(H, xal_mv_rw_all(al_cdr(E), Ctx, D));
                                                false -> xal_mv_rw_all(E, Ctx, D)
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

%% Rewrites one top-level form: boxed definitions get the struct return type and boxed tails.
% local
xal_mv_rw_form(F, S, Tab) ->
    C = xal_mv_candidate(F),
    K = case ((not (C =:= nil orelse C =:= [])) andalso al_truthy(xal_mv_mem(S, al_car(C)))) of
        true -> xal_mv_assoc(al_cdr(C), Tab);
        false -> nil
    end,
    case (not (K =:= nil orelse K =:= [])) of
        true -> [
            al_nth(0, F),
            al_nth(1, F),
            al_nth(2, F),
            al_nth(3, F),
            xal_mv_sname(K),
            xal_mv_rw(al_nth(5, F), al_vec([S, Tab, K]), true, 0)
        ];
        false -> case ((is_list(F) andalso F =/= []) andalso
            al_truthy(xal_proper_list_p(F)) andalso
            (not al_null(xal_roots_def_name(F)))) of
            true -> [al_car(F) | al_cons(al_car(al_cdr(F)), xal_mv_rw_all(al_cdr(al_cdr(F)), al_vec([S, Tab, nil]), 0))];
            false -> F
        end
    end.

%% Entry point: the boxed program, or forms unchanged when nothing qualifies or a reserved name is spelled.
xal_mv_box_forms(Forms) ->
    case ((not al_truthy(xal_proper_list_p(Forms))) orelse
        (not al_truthy(xal_mv_expanded_top_p(Forms))) orelse
        al_truthy(xal_mv_any_reserved([Forms]))) of
        true -> Forms;
        false ->
            S0 = xal_mv_candidates(Forms, xal_mv_def_counts(Forms, #{}), #{}),
            S = case al_null(maps:keys(S0)) of
                true -> S0;
                false -> xal_mv_fix(Forms, S0, xal_mv_count_syms([Forms], #{}))
            end,
            case al_null(maps:keys(S)) of
                true -> Forms;
                false ->
                    Tab = xal_mv_structs(Forms, S, nil),
                    (xal_mv_struct_forms(Tab, nil) ++ xal_list_map(fun(F) -> xal_mv_rw_form(F, S, Tab) end, Forms))
            end
    end.

%% Check end-to-end lowering and parsing, including a rejected scalar use and a shadowed producer.
% !caps: !io
% -spec xal_st_mv_boxing() -> boolean().
xal_st_mv_boxing() ->
    Producer = ['def-', 'limb-pair', [[x, i64]], '->', [values, i64, i64], [values, x, ['fx+', x, 1]]],
    Tailer = ['def-', 'limb-copy', [[x, i64]], '->', [values, i64, i64], ['limb-pair', x]],
    Consumer = [
        def,
        'limb-sum',
        [[x, i64]],
        '->',
        i64,
        [bind, [[a, i64], [b, i64]], ['limb-copy', x], ['fx+', a, b]]
    ],
    Ok = [Producer, Tailer, Consumer],
    Scalar = [Producer, [def, 'limb-first', [[x, i64]], '->', i64, ['limb-pair', x]]],
    Shadow = [Producer, [def, 'limb-shadow', [['limb-pair', i64]], '->', i64, 'limb-pair']],
    {values, Yes, Code, _N, _Lines} = xal_translate_program_roots(Ok, "BoxedLimbPair", nil, nil),
    {values, Bad, _Msg, _N2, _Lines2} = xal_translate_program_roots(Scalar, "UnboxedLimbPair", nil, nil),
    Pass = case al_truthy(Yes) of
        true ->
            case al_truthy(xal_str_contains_p(Code, "structure Xalmv1 where")) of
                true ->
                    ((not al_truthy(Bad)) andalso (xal_mv_box_forms(Shadow) =:= Shadow));
                false -> nil
            end;
        false -> nil
    end,
    print(
        (case al_truthy(Pass) of
            true -> "[PASS]";
            false -> "[FAIL]"
        end ++ " fixnum product boxing: tail call, bind, scalar-use rejection and shadowing")
    ),
    Pass.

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

al_sym(S) when is_list(S) -> list_to_atom(S);
al_sym(A) when is_atom(A) -> A.

al_pairp([_ | _]) -> true;
al_pairp(_) -> false.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

al_vecp({al_vec, _}) -> true;
al_vecp(_) -> false.

