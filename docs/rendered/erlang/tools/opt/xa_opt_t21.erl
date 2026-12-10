% [Alien pure view (erlang) | 22 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xao_t21_bor_typed_vec_ctor_p/1, xao_t21_any_packed_vec_ctor_p/1, xao_t21_vec_len_ctx_p/4, xao_t21_len_pos_ok_p/2, xao_t21_len_mentions_p/2, xao_t21_tyuse_len_note/4, xao_t21_len_head_p/3, xao_t21_len_shape_p/1]).

%% Recognize borrowed (&-prefixed) specialized typed-vector constructors eligible for a length slot.
% -spec xao_t21_bor_typed_vec_ctor_p(string()) -> boolean().
xao_t21_bor_typed_vec_ctor_p(S) ->
    ((S =:= "&i64-vec") orelse
        (S =:= "&f64-vec") orelse
        (S =:= "&f32-vec") orelse
        (S =:= "&i32-vec") orelse
        (S =:= "&u8-vec")).

%% Recognize any plain, unique (!), or borrowed (&) specialized packed vector constructor head.
% -spec xao_t21_any_packed_vec_ctor_p(string()) -> boolean().
xao_t21_any_packed_vec_ctor_p(S) ->
    case xao_typed_vec_ctor_p(S) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case xao_uniq_typed_vec_ctor_p(S) of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    xao_t21_bor_typed_vec_ctor_p(S)
            end
    end.

%% Check whether an integer stays within the intermediate normalization work budget [-2^30, 2^30].
% local
% -spec xao_t21_work_ok_p(integer()) -> boolean().
xao_t21_work_ok_p(N) ->
    ((N >= -1073741824) andalso (N =< 1073741824)).

%% Check whether a final canonical constant or variable coefficient stays within [-1048576, 1048576].
% local
% -spec xao_t21_canon_ok_p(integer()) -> boolean().
xao_t21_canon_ok_p(N) ->
    ((N >= -1048576) andalso (N =< 1048576)).

%% Check whether an atom is an exact non-negative integer literal within the surface length bound 0..1048576.
% local
% -spec xao_t21_lit_ok_p(any()) -> boolean().
xao_t21_lit_ok_p(X) ->
    (is_number(X) andalso (not is_float(X)) andalso (X >= 0) andalso (X =< 1048576)).

%% Check whether a list head is one of the three linear length operators (+, -, *).
% local
% -spec xao_t21_len_op_sym_p(any()) -> boolean().
xao_t21_len_op_sym_p(Hd) ->
    case al_truthy(xao_non_nil_sym_p(Hd)) of
        true ->
            begin
                S = string:lowercase(al_str(Hd)),
                ((S =:= "+") orelse (S =:= "-") orelse (S =:= "*"))
            end;
        false -> nil
    end.

%% Combine two canonical variable-coefficient maps with sign `sgn` (+1 or -1), enforcing the intermediate
%% coefficient bound and the 16-term work cap; returns `(ok . map)`.
% local
% -spec xao_t21_merge_terms(list(string()), #{string() => integer()}, #{string() => integer()}, integer()) -> {boolean(), any()}.
xao_t21_merge_terms(Ks, M1, M2, Sgn) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> al_cons((al_len(M1) =< 16), M1);
        false ->
            K = al_car(Ks),
            V2 = maps:get(K, M2, nil),
            V1 = al_map_get_or(M1, K, 0),
            Nv = (V1 + (Sgn * V2)),
            case (not al_truthy(xao_t21_work_ok_p(Nv))) of
                true -> [nil];
                false ->
                    Next = case (Nv == 0) of
                        true -> maps:remove(K, M1);
                        false -> al_put(M1, K, Nv)
                    end,
                    case (al_len(Next) > 16) of
                        true -> [nil];
                        false -> xao_t21_merge_terms(al_cdr(Ks), Next, M2, Sgn)
                    end
            end
    end.

%% Scale every coefficient in `m` by non-negative literal `k`, enforcing the intermediate work bound.
% local
% -spec xao_t21_scale_terms(list(string()), #{string() => integer()}, integer(), #{string() => integer()}) -> {boolean(), any()}.
xao_t21_scale_terms(Ks, M, K, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> al_cons(true, Acc);
        false ->
            Nm = al_car(Ks),
            Nv = (maps:get(Nm, M, nil) * K),
            case (not al_truthy(xao_t21_work_ok_p(Nv))) of
                true -> [nil];
                false ->
                    xao_t21_scale_terms(
                        al_cdr(Ks),
                        M,
                        K,
                        case (Nv == 0) of
                            true -> Acc;
                            false -> al_put(Acc, Nm, Nv)
                        end
                    )
            end
    end.

%% Add or subtract two canonical linear terms `(vec c0 terms)` with `sgn` (+1 or -1).
% local
% -spec xao_t21_lin_combine(list(), list(), integer()) -> any().
xao_t21_lin_combine(T1, T2, Sgn) ->
    Nc0 = (al_at(T1, 0) + (Sgn * al_at(T2, 0))),
    case (not al_truthy(xao_t21_work_ok_p(Nc0))) of
        true -> nil;
        false ->
            Mr = xao_t21_merge_terms(maps:keys(al_at(T2, 1)), al_at(T1, 1), al_at(T2, 1), Sgn),
            case al_null(al_car(Mr)) of
                true -> nil;
                false -> al_vec([Nc0, al_cdr(Mr)])
            end
    end.

%% Scale a canonical linear term `(vec c0 terms)` by a non-negative surface integer literal `k`.
% local
% -spec xao_t21_lin_scale(list(), integer()) -> any().
xao_t21_lin_scale(T0, K) ->
    Nc0 = (al_at(T0, 0) * K),
    case (not al_truthy(xao_t21_work_ok_p(Nc0))) of
        true -> nil;
        false -> case (K == 0) of
            true -> al_vec([0, #{}]);
            false -> Sr = xao_t21_scale_terms(maps:keys(al_at(T0, 1)), al_at(T0, 1), K, #{}),
            case al_null(al_car(Sr)) of
                true -> nil;
                false -> al_vec([Nc0, al_cdr(Sr)])
            end
        end
    end.

%% Verify every coefficient in the final canonical term lies within [-1048576, 1048576].
% local
% -spec xao_t21_terms_canon_ok_p(list(string()), #{string() => integer()}) -> boolean().
xao_t21_terms_canon_ok_p(Ks, M) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> true;
        false -> case al_truthy(xao_t21_canon_ok_p(maps:get(al_car(Ks), M, nil))) of
            true -> xao_t21_terms_canon_ok_p(al_cdr(Ks), M);
            false -> nil
        end
    end.

%% Fold the remaining operands of a `(+ l1 l2 ...)` length sum under the parse and normalization budgets.
% local
% -spec xao_t21_parse_plus_loop(any(), any(), any(), any(), integer(), integer(), integer(), #{string() => boolean()}) -> any().
xao_t21_parse_plus_loop(Args, Acc, Tpset, Subst, Sdepth, Depth, Nodes, Vars) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> {values, true, Acc, Nodes, Vars};
        false ->
            {values, Ok1, T1, N1, V1} = xao_t21_parse_len(al_car(Args), Tpset, Subst, Sdepth, Depth, Nodes, Vars),
            case (Ok1 =:= nil orelse Ok1 =:= []) of
                true -> {values, nil, nil, N1, V1};
                false ->
                    Comb = xao_t21_lin_combine(Acc, T1, 1),
                    case (Comb =:= nil orelse Comb =:= []) of
                        true -> {values, nil, nil, N1, V1};
                        false -> xao_t21_parse_plus_loop(al_cdr(Args), Comb, Tpset, Subst, Sdepth, Depth, N1, V1)
                    end
            end
    end.

%% Parse and normalize a compound `(+ ...)`, `(- ...)`, or `(* ...)` length expression against Section 4.1-4.2 rules.
% local
% -spec xao_t21_parse_len_app(any(), any(), any(), integer(), integer(), integer(), #{string() => boolean()}) -> any().
xao_t21_parse_len_app(X, Tpset, Subst, Sdepth, Depth, Nodes, Vars) ->
    Hd = al_car(X),
    Args = al_cdr(X),
    Argc = xao_proper_list_len(Args),
    Op = case al_truthy(xao_non_nil_sym_p(Hd)) of
        true -> string:lowercase(al_str(Hd));
        false -> ""
    end,
    Nd1 = al_wrap((Depth + 1)),
    case (Op =:= "+") of
        true -> case ((Argc < 2) orelse (Argc > 8)) of
            true -> {values, nil, nil, Nodes, Vars};
            false ->
                {values, Ok0, T0, N0, V0} = xao_t21_parse_len(al_car(Args), Tpset, Subst, Sdepth, Nd1, Nodes, Vars),
                case (Ok0 =:= nil orelse Ok0 =:= []) of
                    true -> {values, nil, nil, N0, V0};
                    false -> xao_t21_parse_plus_loop(al_cdr(Args), T0, Tpset, Subst, Sdepth, Nd1, N0, V0)
                end
        end;
        false -> case (Op =:= "-") of
            true -> case (not (Argc =:= 2)) of
                true -> {values, nil, nil, Nodes, Vars};
                false ->
                    {values, Ok1, T1, N1, V1} = xao_t21_parse_len(al_car(Args), Tpset, Subst, Sdepth, Nd1, Nodes, Vars),
                    case (Ok1 =:= nil orelse Ok1 =:= []) of
                        true -> {values, nil, nil, N1, V1};
                        false ->
                            {values, Ok2, T2, N2, V2} = xao_t21_parse_len(al_car(al_cdr(Args)), Tpset, Subst, Sdepth, Nd1, N1, V1),
                            case (Ok2 =:= nil orelse Ok2 =:= []) of
                                true -> {values, nil, nil, N2, V2};
                                false ->
                                    Comb = xao_t21_lin_combine(T1, T2, -1),
                                    {values, (not (Comb =:= nil orelse Comb =:= [])), Comb, N2, V2}
                            end
                    end
            end;
            false -> case (Op =:= "*") of
                true -> case (not (Argc =:= 2)) of
                    true -> {values, nil, nil, Nodes, Vars};
                    false ->
                        A = al_car(Args),
                        B = al_car(al_cdr(Args)),
                        case al_truthy(xao_t21_lit_ok_p(A)) of
                            true -> case (al_wrap((Nodes + 1)) > 32) of
                                true -> {values, nil, nil, al_wrap((Nodes + 1)), Vars};
                                false ->
                                    {values, Okb, Tb, Nb, Vb} = xao_t21_parse_len(B, Tpset, Subst, Sdepth, Nd1, al_wrap((Nodes + 1)), Vars),
                                    case (Okb =:= nil orelse Okb =:= []) of
                                        true -> {values, nil, nil, Nb, Vb};
                                        false ->
                                            Sc = xao_t21_lin_scale(Tb, A),
                                            {values, (not (Sc =:= nil orelse Sc =:= [])), Sc, Nb, Vb}
                                    end
                            end;
                            false -> case al_truthy(xao_t21_lit_ok_p(B)) of
                                true -> case (al_wrap((Nodes + 1)) > 32) of
                                    true -> {values, nil, nil, al_wrap((Nodes + 1)), Vars};
                                    false ->
                                        {values, Oka, Ta, Na, Va} = xao_t21_parse_len(A, Tpset, Subst, Sdepth, Nd1, al_wrap((Nodes + 1)), Vars),
                                        case (Oka =:= nil orelse Oka =:= []) of
                                            true -> {values, nil, nil, Na, Va};
                                            false ->
                                                Sc_1 = xao_t21_lin_scale(Ta, B),
                                                {values, (not (Sc_1 =:= nil orelse Sc_1 =:= [])), Sc_1, Na, Va}
                                        end
                                end;
                                false -> {values, nil, nil, Nodes, Vars}
                            end
                        end
                end;
                false -> {values, nil, nil, Nodes, Vars}
            end
        end
    end.

%% Parse one surface length node (literal, header variable, or linear compound form), tracking node, depth and var caps.
% local
% -spec xao_t21_parse_len(any(), any(), any(), integer(), integer(), integer(), #{string() => boolean()}) -> any().
xao_t21_parse_len(X, Tpset, Subst, Sdepth, Depth, Nodes, Vars) ->
    N1 = al_wrap((Nodes + 1)),
    case ((Depth > 8) orelse (N1 > 32) orelse al_truthy(xao_fl_form_p(X))) of
        true -> {values, nil, nil, N1, Vars};
        false -> case al_truthy(xao_t21_lit_ok_p(X)) of
            true -> {values, true, al_vec([X, #{}]), N1, Vars};
            false -> case al_truthy(xao_non_nil_sym_p(X)) of
                true -> S = string:lowercase(al_str(X)),
                case ((not (Subst =:= nil orelse Subst =:= [])) andalso maps:is_key(S, Subst)) of
                    true -> case (Sdepth >= 32) of
                        true -> {values, nil, nil, N1, Vars};
                        false ->
                            Bnd = maps:get(S, Subst, nil),
                            xao_t21_parse_len(al_at(Bnd, 0), Tpset, al_at(Bnd, 1), al_wrap((Sdepth + 1)), Depth, Nodes, Vars)
                    end;
                    false -> case ((not (Tpset =:= nil orelse Tpset =:= [])) andalso maps:is_key(S, Tpset)) of
                        true -> V2 = al_put(Vars, S, true),
                        case (al_len(V2) > 8) of
                            true -> {values, nil, nil, N1, V2};
                            false -> {values, true, al_vec([0, al_put(#{}, S, 1)]), N1, V2}
                        end;
                        false -> {values, nil, nil, N1, Vars}
                    end
                end;
                false -> case ((is_list(X) andalso X =/= []) andalso
                    al_truthy(xao_proper_list_p(X)) andalso
                    al_truthy(xao_non_nil_sym_p(al_car(X)))) of
                    true -> xao_t21_parse_len_app(X, Tpset, Subst, Sdepth, Depth, N1, Vars);
                    false -> {values, nil, nil, N1, Vars}
                end
            end
        end
    end.

%% Validate a Wave-T21 linear length slot (literal, header length variable, or bounded linear arithmetic expression).
% -spec xao_t21_vec_len_ctx_p(any(), any(), any(), integer()) -> boolean().
xao_t21_vec_len_ctx_p(X, Tpset, Subst, Depth) ->
    case al_truthy(xao_t21_lit_ok_p(X)) of
        true -> true;
        false -> case (al_truthy(xao_non_nil_sym_p(X)) andalso (Depth < 32)) of
            true -> S = string:lowercase(al_str(X)),
            case ((not (Subst =:= nil orelse Subst =:= [])) andalso maps:is_key(S, Subst)) of
                true -> Bnd = maps:get(S, Subst, nil),
                xao_t21_vec_len_ctx_p(al_at(Bnd, 0), Tpset, al_at(Bnd, 1), al_wrap((Depth + 1)));
                false -> case ((not (Tpset =:= nil orelse Tpset =:= [])) andalso maps:is_key(S, Tpset)) of
                    true -> true;
                    false -> nil
                end
            end;
            false -> case ((is_list(X) andalso X =/= []) andalso
                al_truthy(xao_proper_list_p(X)) andalso
                al_truthy(xao_non_nil_sym_p(al_car(X)))) of
                true -> {values, Ok, Term, _Nodes, _Vars} = xao_t21_parse_len(X, Tpset, Subst, Depth, 0, 0, #{}),
                case ((Ok =:= nil orelse Ok =:= []) orelse (Term =:= nil orelse Term =:= [])) of
                    true -> nil;
                    false ->
                        C0 = al_at(Term, 0),
                        Tm = al_at(Term, 1),
                        case al_truthy(xao_t21_canon_ok_p(C0)) of
                            true ->
                                case al_truthy(xao_t21_terms_canon_ok_p(maps:keys(Tm), Tm)) of
                                    true ->
                                        ((al_len(Tm) > 0) orelse (C0 >= 0));
                                    false -> nil
                                end;
                            false -> nil
                        end
                end;
                false -> nil
            end
        end
    end.

%% Position legality for a length slot: top-level, direct `(? ...)`, and `fn` slots allow compound lengths;
%% record fields (`'field`) allow only atomic lengths (C9); other nested containers allow literals only.
% -spec xao_t21_len_pos_ok_p(any(), any()) -> boolean().
xao_t21_len_pos_ok_p(X, Intarg) ->
    case ((Intarg =:= nil orelse Intarg =:= []) orelse (Intarg =:= opt) orelse (Intarg =:= fn)) of
        true -> true;
        false -> case (Intarg =:= field) of
            true -> (not (is_list(X) andalso X =/= []));
            false -> xao_t21_lit_ok_p(X)
        end
    end.

%% Return true when symbol `elem` occurs anywhere inside length expression `lenx` (element vs length role clash).
% -spec xao_t21_len_mentions_p(any(), any()) -> boolean().
xao_t21_len_mentions_p(Elem, Lenx) ->
    case (not al_truthy(xao_non_nil_sym_p(Elem))) of
        true -> nil;
        false -> xao_t21_len_mentions_loop([Lenx], string:lowercase(al_str(Elem)), 64)
    end.

%% Explicit-stack scan checking whether a lowercased binder name appears anywhere inside a length expression.
% local
% -spec xao_t21_len_mentions_loop(any(), string(), integer()) -> boolean().
xao_t21_len_mentions_loop(Stk, Target, Fuel) ->
    case ((Stk =:= nil orelse Stk =:= []) orelse (Fuel =< 0)) of
        true -> nil;
        false -> X = al_car(Stk),
        Rem = al_cdr(Stk),
        case al_truthy(xao_non_nil_sym_p(X)) of
            true -> case (string:lowercase(al_str(X)) =:= Target) of
                true -> true;
                false -> xao_t21_len_mentions_loop(Rem, Target, al_wrap((Fuel - 1)))
            end;
            false -> case ((is_list(X) andalso X =/= []) andalso al_truthy(xao_proper_list_p(X))) of
                true -> xao_t21_len_mentions_loop(xao_append_fast(al_cdr(X), Rem), Target, al_wrap((Fuel - 1)));
                false -> xao_t21_len_mentions_loop(Rem, Target, al_wrap((Fuel - 1)))
            end
        end
    end.

%% Record every header binder appearing anywhere inside a (possibly compound) vector length slot into `lset`.
xao_t21_tyuse_len_note(X, Subst, Tpset, Lset) ->
    xao_t21_tyuse_len_loop([X], Subst, Tpset, Lset, 64).

%% Explicit-stack walk recording all length-variable occurrences inside a linear length expression.
% local
% -spec xao_t21_tyuse_len_loop(any(), any(), any(), any(), integer()) -> any().
xao_t21_tyuse_len_loop(Stk, Subst, Tpset, Lset, Fuel) ->
    case ((Stk =:= nil orelse Stk =:= []) orelse (Fuel =< 0)) of
        true -> Lset;
        false -> Cur = al_car(Stk),
        Rem = al_cdr(Stk),
        case al_truthy(xao_non_nil_sym_p(Cur)) of
            true -> R = xao_tyuse_resolve(Cur, Subst, 0),
            case al_truthy(xao_non_nil_sym_p(R)) of
                true ->
                    xao_t21_tyuse_len_loop(
                        Rem,
                        Subst,
                        Tpset,
                        xao_tyuse_note(string:lowercase(al_str(R)), Tpset, Lset),
                        al_wrap((Fuel - 1))
                    );
                false -> xao_t21_tyuse_len_loop(al_cons(R, Rem), Subst, Tpset, Lset, al_wrap((Fuel - 1)))
            end;
            false -> case ((is_list(Cur) andalso Cur =/= []) andalso
                al_truthy(xao_proper_list_p(Cur)) andalso
                al_truthy(xao_t21_len_op_sym_p(al_car(Cur)))) of
                true -> xao_t21_tyuse_len_loop(xao_append_fast(al_cdr(Cur), Rem), Subst, Tpset, Lset, al_wrap((Fuel - 1)));
                false -> xao_t21_tyuse_len_loop(Rem, Subst, Tpset, Lset, al_wrap((Fuel - 1)))
            end
        end
    end.

%% True when `p0` looks like a compound length expression (`+`/`-`/`*`) that does not mention `result`,
%% so `-> (f64-vec (+ M N))` is never mis-split as a return refinement predicate.
% -spec xao_t21_len_head_p(any(), any(), any()) -> boolean().
xao_t21_len_head_p(P0, Tpset, Epset) ->
    case (is_list(P0) andalso P0 =/= []) of
        true ->
            case al_truthy(xao_proper_list_p(P0)) of
                true ->
                    case al_truthy(xao_t21_len_op_sym_p(al_car(P0))) of
                        true ->
                            (not al_truthy(xao_ret_mentions_result_with_p(P0, Tpset, Epset)));
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Recognize a length-slot token (literal, symbol, or `+`/`-`/`*` compound length) for union-vs-predicate disambiguation.
% -spec xao_t21_len_shape_p(any()) -> boolean().
xao_t21_len_shape_p(X) ->
    case xao_t21_lit_ok_p(X) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case xao_non_nil_sym_p(X) of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    case (is_list(X) andalso X =/= []) of
                        true ->
                            case al_truthy(xao_proper_list_p(X)) of
                                true ->
                                    xao_t21_len_op_sym_p(al_car(X));
                                false -> nil
                            end;
                        false -> nil
                    end
            end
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

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

