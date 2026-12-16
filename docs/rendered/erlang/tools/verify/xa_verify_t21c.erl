% [Alien pure view (erlang) | 56 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xan_t21c_max_nodes/0, xan_t21c_max_depth/0, xan_t21c_max_vars/0, xan_t21c_max_lit/0, xan_t21c_max_work/0, xan_t21c_lin_shape_p/1, xan_t21c_c10/2, xan_t21c_parse_lin/2, xan_t21c_lin_slot_p/2, xan_t21c_diagnose_bad_vec_len/2, xan_t21c_type_len_vars/3, xan_t21c_sig_has_compound_p/2, xan_t21c_vlen_sig_facts/6, xan_t21c_vecx_op_p/1, xan_t21c_eval_vecx/7]).

%% Surface parse node cap per linear length expression (Wave-T21 Section 4.2).
xan_t21c_max_nodes() ->
    32.

%% Surface parse nesting depth cap per linear length expression.
xan_t21c_max_depth() ->
    8.

%% Distinct length variable cap per linear length expression.
xan_t21c_max_vars() ->
    8.

%% Surface literal and final canonical coefficient bound ([-1048576, 1048576]).
xan_t21c_max_lit() ->
    1048576.

%% Intermediate exact arithmetic work bound ([-2^30, 2^30]).
xan_t21c_max_work() ->
    1073741824.

%% True when a type-position length expression is a compound list rather than an atom.
xan_t21c_lin_shape_p(X) ->
    case (is_list(X) andalso X =/= []) of
        true ->
            case al_truthy(xan_proper_list_p(X)) of
                true ->
                    (is_atom(al_car(X)) andalso (not al_null(al_car(X))) andalso (not (al_car(X) =:= true)));
                false -> nil
            end;
        false -> nil
    end.

%% Build a C10 fail-closed diagnostic for an unmodelled linear-length obligation.
xan_t21c_c10(Ctx, Reason) ->
    al_cons(nil, ("Unmodelled length obligation in " ++ Ctx ++ ": " ++ Reason)).

%% Test whether an exact integer lies within the symmetric bound [-lim, lim].
% local
xan_t21c_in_bound_p(V, Lim) ->
    ((V >= (0 - Lim)) andalso (V =< Lim)).

%% Compare two symbols by their lowercased string names for canonical term ordering.
% local
xan_t21c_sym_lt_p(A, B) ->
    Sa = string:lowercase(al_str(A)),
    Sb = string:lowercase(al_str(B)),
    xan_str_lt_loop(Sa, Sb, 0, al_len(Sa), al_len(Sb)).

%% Merge two sorted (sym . coeff) term lists with exact addition, checking intermediate bounds.
% local
xan_t21c_merge_terms(As, Bs, Acc) ->
    case ((As =:= nil orelse As =:= []) andalso (Bs =:= nil orelse Bs =:= [])) of
        true -> al_cons(true, lists:reverse(Acc));
        false -> case (As =:= nil orelse As =:= []) of
            true -> al_cons(true, xan_rev_append(Acc, Bs));
            false -> case (Bs =:= nil orelse Bs =:= []) of
                true -> al_cons(true, xan_rev_append(Acc, As));
                false -> A = al_car(As),
                B = al_car(Bs),
                Va = al_car(A),
                Vb = al_car(B),
                case (Va =:= Vb) of
                    true -> C = (al_cdr(A) + al_cdr(B)),
                    case (not al_truthy(xan_t21c_in_bound_p(C, xan_t21c_max_work()))) of
                        true -> al_cons(nil, "budget");
                        false ->
                            xan_t21c_merge_terms(
                                al_cdr(As),
                                al_cdr(Bs),
                                case (C == 0) of
                                    true -> Acc;
                                    false -> al_cons(al_cons(Va, C), Acc)
                                end
                            )
                    end;
                    false -> case al_truthy(xan_t21c_sym_lt_p(Va, Vb)) of
                        true -> xan_t21c_merge_terms(al_cdr(As), Bs, al_cons(A, Acc));
                        false -> xan_t21c_merge_terms(As, al_cdr(Bs), al_cons(B, Acc))
                    end
                end
            end
        end
    end.

%% Scale every coefficient in a term list by a non-negative integer k, checking intermediate bounds.
% local
xan_t21c_scale_terms(Ts, K, Acc) ->
    case (Ts =:= nil orelse Ts =:= []) of
        true -> al_cons(true, lists:reverse(Acc));
        false -> case (K == 0) of
            true -> [true];
            false -> C = (al_cdr(al_car(Ts)) * K),
            case (not al_truthy(xan_t21c_in_bound_p(C, xan_t21c_max_work()))) of
                true -> al_cons(nil, "budget");
                false -> xan_t21c_scale_terms(al_cdr(Ts), K, al_cons(al_cons(al_car(al_car(Ts)), C), Acc))
            end
        end
    end.

%% Negate every coefficient in a term list, checking intermediate bounds.
% local
xan_t21c_neg_terms(Ts, Acc) ->
    case (Ts =:= nil orelse Ts =:= []) of
        true -> al_cons(true, lists:reverse(Acc));
        false ->
            C = (0 - al_cdr(al_car(Ts))),
            case (not al_truthy(xan_t21c_in_bound_p(C, xan_t21c_max_work()))) of
                true -> al_cons(nil, "budget");
                false -> xan_t21c_neg_terms(al_cdr(Ts), al_cons(al_cons(al_car(al_car(Ts)), C), Acc))
            end
    end.

%% Add two canonical linear forms (c0 . terms), enforcing the intermediate work and variable caps.
% local
xan_t21c_lin_add(L1, L2) ->
    C0 = (al_car(L1) + al_car(L2)),
    case (not al_truthy(xan_t21c_in_bound_p(C0, xan_t21c_max_work()))) of
        true -> al_cons(nil, "budget");
        false ->
            xan_let_ok(
                (ts(xan_t21c_merge_terms(al_cdr(L1), al_cdr(L2), nil)))(),
                case (xan_proper_list_len(ts) > xan_t21c_max_vars()) of
                    true -> al_cons(nil, "budget");
                    false -> [true | al_cons(C0, ts)]
                end
            )
    end.

%% Subtract canonical linear form l2 from l1 within intermediate work and variable caps.
% local
xan_t21c_lin_sub(L1, L2) ->
    C0 = (0 - al_car(L2)),
    case (not al_truthy(xan_t21c_in_bound_p(C0, xan_t21c_max_work()))) of
        true -> al_cons(nil, "budget");
        false -> xan_let_ok((nts(xan_t21c_neg_terms(al_cdr(L2), nil)))(), xan_t21c_lin_add(L1, al_cons(C0, nts)))
    end.

%% Scale a canonical linear form by non-negative integer k within intermediate work bounds.
% local
xan_t21c_lin_scale(L, K) ->
    C0 = (al_car(L) * K),
    case (not al_truthy(xan_t21c_in_bound_p(C0, xan_t21c_max_work()))) of
        true -> al_cons(nil, "budget");
        false -> xan_let_ok((ts(xan_t21c_scale_terms(al_cdr(L), K, nil)))(), [true | al_cons(C0, ts)])
    end.

%% Verify final canonical constant and every coefficient lie in [-1048576, 1048576].
% local
xan_t21c_canon_bounds_ok_p(Ts) ->
    case (Ts =:= nil orelse Ts =:= []) of
        true -> true;
        false -> case (not al_truthy(xan_t21c_in_bound_p(al_cdr(al_car(Ts)), xan_t21c_max_lit()))) of
            true -> nil;
            false -> xan_t21c_canon_bounds_ok_p(al_cdr(Ts))
        end
    end.

%% Parse a list of + operands and accumulate their canonical sum and AST node count.
% local
xan_t21c_parse_sum(Args, TpSet, Depth, Nodes, Acc, Root) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> [true | al_cons(Acc, Nodes)];
        false ->
            xan_let_ok(
                (r(xan_t21c_parse_rec(al_car(Args), TpSet, Depth, Nodes, Root)))(),
                begin
                    Sr = xan_t21c_lin_add(Acc, al_car(r)),
                    case al_null(al_car(Sr)) of
                        true -> al_cons(nil, ("Type error: length " ++ al_str(Root) ++ " exceeds the length budget"));
                        false -> xan_t21c_parse_sum(al_cdr(Args), TpSet, Depth, al_cdr(r), al_cdr(Sr), Root)
                    end
                end
            )
    end.

%% Parse a (* a b) length expression: one operand must be a non-negative literal in budget.
% local
xan_t21c_parse_mul(A, B, TpSet, Depth, Nodes, Root) ->
    ALit = (is_number(A) andalso (not is_float(A))),
    BLit = (is_number(B) andalso (not is_float(B))),
    case ((not al_truthy(ALit)) andalso (not al_truthy(BLit))) of
        true -> al_cons(nil, ("Type error: nonlinear length " ++ al_str(Root) ++ ": a length may multiply a variable only by a non-negative integer literal"));
        false -> case (al_truthy(ALit) andalso (A < 0)) of
            true -> al_cons(nil, ("Type error: nonlinear length " ++ al_str(Root) ++ ": a length may multiply a variable only by a non-negative integer literal"));
            false -> case (al_truthy(BLit) andalso (B < 0)) of
                true -> al_cons(nil, ("Type error: nonlinear length " ++ al_str(Root) ++ ": a length may multiply a variable only by a non-negative integer literal"));
                false -> case ((al_truthy(ALit) andalso (A > xan_t21c_max_lit())) orelse
                    (al_truthy(BLit) andalso (B > xan_t21c_max_lit()))) of
                    true -> al_cons(nil, ("Type error: length " ++ al_str(Root) ++ " exceeds the length budget"));
                    false -> case al_truthy(ALit) of
                        true -> xan_let_ok(
                            (r(xan_t21c_parse_rec(B, TpSet, Depth, al_wrap((Nodes + 1)), Root)))(),
                            begin
                                Sr = xan_t21c_lin_scale(al_car(r), A),
                                case al_null(al_car(Sr)) of
                                    true -> al_cons(nil, ("Type error: length " ++ al_str(Root) ++ " exceeds the length budget"));
                                    false -> [true | al_cons(al_cdr(Sr), al_cdr(r))]
                                end
                            end
                        );
                        false -> xan_let_ok(
                            (r(xan_t21c_parse_rec(A, TpSet, Depth, al_wrap((Nodes + 1)), Root)))(),
                            begin
                                Sr_1 = xan_t21c_lin_scale(al_car(r), B),
                                case al_null(al_car(Sr_1)) of
                                    true -> al_cons(nil, ("Type error: length " ++ al_str(Root) ++ " exceeds the length budget"));
                                    false -> [true | al_cons(al_cdr(Sr_1), al_cdr(r))]
                                end
                            end
                        )
                    end
                end
            end
        end
    end.

%% Recursively parse and fold one length expression under node and depth budgets.
% local
xan_t21c_parse_rec(E, TpSet, Depth, Nodes, Root) ->
    N1 = al_wrap((Nodes + 1)),
    case ((Depth > xan_t21c_max_depth()) orelse (N1 > xan_t21c_max_nodes())) of
        true -> al_cons(nil, ("Type error: length " ++ al_str(Root) ++ " exceeds the length budget"));
        false -> case is_float(E) of
            true -> al_cons(nil, ("Type error: length " ++ al_str(Root) ++ " exceeds the length budget"));
            false -> case is_number(E) of
                true -> case (E < 0) of
                    true -> al_cons(nil, ("Type error: length " ++ al_str(E) ++ " is negative"));
                    false -> case (E > xan_t21c_max_lit()) of
                        true -> al_cons(nil, ("Type error: length " ++ al_str(Root) ++ " exceeds the length budget"));
                        false -> [true | al_cons([E], N1)]
                    end
                end;
                false -> case al_truthy(xan_name_sym_p(E)) of
                    true -> case ((not (TpSet =:= nil orelse TpSet =:= [])) andalso maps:is_key(E, TpSet)) of
                        true -> [true | al_cons([0 | [al_cons(E, 1)]], N1)];
                        false -> al_cons(nil, ("Type error: undeclared length parameter " ++ al_str(E)))
                    end;
                    false -> case (not ((is_list(E) andalso E =/= []) andalso
                        al_truthy(xan_proper_list_p(E)) andalso
                        is_atom(al_car(E)) andalso
                        (not al_null(al_car(E))) andalso
                        (not (al_car(E) =:= true)))) of
                        true -> al_cons(nil, ("Type error: invalid length expression " ++ al_str(E)));
                        false -> Op = al_car(E),
                        Args = al_cdr(E),
                        Argc = xan_proper_list_len(Args),
                        D1 = al_wrap((Depth + 1)),
                        case (Op =:= '+') of
                            true -> case ((Argc < 2) orelse (Argc > 8)) of
                                true -> al_cons(nil, ("Type error: length " ++ al_str(Root) ++ " exceeds the length budget"));
                                false -> xan_t21c_parse_sum(Args, TpSet, D1, N1, [0], Root)
                            end;
                            false -> case (Op =:= '-') of
                                true -> case (not (Argc =:= 2)) of
                                    true -> al_cons(nil, ("Type error: length " ++ al_str(Root) ++ " exceeds the length budget"));
                                    false ->
                                        xan_let_ok(
                                            (r1(xan_t21c_parse_rec(al_nth(0, Args), TpSet, D1, N1, Root)))(r2(xan_t21c_parse_rec(al_nth(1, Args), TpSet, D1, al_cdr(r1), Root))),
                                            begin
                                                Sr = xan_t21c_lin_sub(al_car(r1), al_car(r2)),
                                                case al_null(al_car(Sr)) of
                                                    true -> al_cons(nil, ("Type error: length " ++ al_str(Root) ++ " exceeds the length budget"));
                                                    false -> [true | al_cons(al_cdr(Sr), al_cdr(r2))]
                                                end
                                            end
                                        )
                                end;
                                false -> case (Op =:= '*') of
                                    true -> case (not (Argc =:= 2)) of
                                        true -> al_cons(nil, ("Type error: length " ++ al_str(Root) ++ " exceeds the length budget"));
                                        false -> xan_t21c_parse_mul(al_nth(0, Args), al_nth(1, Args), TpSet, D1, N1, Root)
                                    end;
                                    false -> al_cons(nil, ("Type error: " ++ al_str(Op) ++ " is not a length operator; lengths use +, - and * by an integer literal"))
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Parse and canonicalize a surface length expression, checking final bounds and negative constants.
xan_t21c_parse_lin(Expr, TpSet) ->
    xan_let_ok(
        (r(xan_t21c_parse_rec(Expr, TpSet, 0, 0, Expr)))(),
        begin
            Lin = al_car(r),
            C0 = al_car(Lin),
            Ts = al_cdr(Lin),
            case ((not al_truthy(xan_t21c_in_bound_p(C0, xan_t21c_max_lit()))) orelse
                (not al_truthy(xan_t21c_canon_bounds_ok_p(Ts))) orelse
                (xan_proper_list_len(Ts) > xan_t21c_max_vars())) of
                true -> al_cons(nil, ("Type error: length " ++ al_str(Expr) ++ " exceeds the length budget"));
                false -> case ((Ts =:= nil orelse Ts =:= []) andalso (C0 < 0)) of
                    true -> al_cons(nil, ("Type error: length " ++ al_str(Expr) ++ " is negative"));
                    false -> al_cons(true, Lin)
                end
            end
        end
    ).

%% True when x is a valid compound linear length slot under tp-set (admitted by xan-t12-tylen-slot-p).
xan_t21c_lin_slot_p(X, TpSet) ->
    case al_truthy(xan_t21c_lin_shape_p(X)) of
        true ->
            (not al_null(al_car(xan_t21c_parse_lin(X, TpSet))));
        false -> nil
    end.

%% Diagnose a malformed length slot inside a vector type expression, or nil when not a bad length.
xan_t21c_diagnose_bad_vec_len(Ty, TpSet) ->
    Ix = xan_t12_tylen_index(Ty),
    case (Ix =:= nil orelse Ix =:= []) of
        true -> nil;
        false -> case (al_truthy(xan_t21c_lin_shape_p(Ix)) orelse
            (is_number(Ix) andalso (not is_float(Ix)) andalso ((Ix < 0) orelse (Ix > xan_t21c_max_lit())))) of
            true -> R = xan_t21c_parse_lin(Ix, TpSet),
            case al_null(al_car(R)) of
                true -> al_cdr(R);
                false -> nil
            end;
            false -> nil
        end
    end.

%% Collect every bound variable symbol referenced by a vector type's length slot (atomic or compound).
xan_t21c_type_len_vars(Ty, TpSet, Acc) ->
    Ix = xan_t12_tylen_index(Ty),
    case (Ix =:= nil orelse Ix =:= []) of
        true -> Acc;
        false -> case (al_truthy(xan_name_sym_p(Ix)) andalso
            (not (TpSet =:= nil orelse TpSet =:= [])) andalso
            maps:is_key(Ix, TpSet)) of
            true -> case al_truthy(member(Ix, Acc)) of
                true -> Acc;
                false -> al_cons(Ix, Acc)
            end;
            false -> case al_truthy(xan_t21c_lin_shape_p(Ix)) of
                true -> R = xan_t21c_parse_lin(Ix, TpSet),
                case al_null(al_car(R)) of
                    true -> Acc;
                    false -> xan_t21c_collect_term_vars(al_cdr(al_cdr(R)), Acc)
                end;
                false -> Acc
            end
        end
    end.

%% Push variable names from a canonical linear term list onto acc without duplicates.
% local
xan_t21c_collect_term_vars(Ts, Acc) ->
    case (Ts =:= nil orelse Ts =:= []) of
        true -> Acc;
        false ->
            V = al_car(al_car(Ts)),
            xan_t21c_collect_term_vars(
                al_cdr(Ts),
                case al_truthy(member(V, Acc)) of
                    true -> Acc;
                    false -> al_cons(V, Acc)
                end
            )
    end.

%% True when any parameter or return type carries a compound length expression.
xan_t21c_sig_has_compound_p(Types, RetTy) ->
    case (is_list(Types) andalso Types =/= []) of
        true -> case al_truthy(xan_t21c_lin_shape_p(xan_t12_tylen_index(al_car(Types)))) of
            true -> true;
            false -> xan_t21c_sig_has_compound_p(al_cdr(Types), RetTy)
        end;
        false -> xan_t21c_lin_shape_p(xan_t12_tylen_index(RetTy))
    end.

%% True when canonical form c0 + sum(ci * vi) is syntactically non-negative (c0 >= 0 and all ci >= 0).
% local
xan_t21c_nonneg_syn_p(Lin) ->
    case (al_car(Lin) >= 0) of true -> xan_t21c_coeffs_nonneg_p(al_cdr(Lin)); false -> nil end.

%% Check that every coefficient in a canonical term list is non-negative.
% local
xan_t21c_coeffs_nonneg_p(Ts) ->
    case (Ts =:= nil orelse Ts =:= []) of
        true -> true;
        false -> case (al_cdr(al_car(Ts)) < 0) of
            true -> nil;
            false -> xan_t21c_coeffs_nonneg_p(al_cdr(Ts))
        end
    end.

%% Build a positive Alien arithmetic term for (v . c) with c > 0 using anchor-expr.
% local
xan_t21c_pos_term_expr(C, Aexpr) ->
    case (C == 1) of
        true -> Aexpr;
        false -> ['*', C, Aexpr]
    end.

%% Partition canonical terms into positive and negated-negative Alien arithmetic operand lists.
% local
xan_t21c_split_expr_terms(Ts, Amap, Pos, Neg) ->
    case (Ts =:= nil orelse Ts =:= []) of
        true -> al_cons(lists:reverse(Pos), lists:reverse(Neg));
        false ->
            V = al_car(al_car(Ts)),
            C = al_cdr(al_car(Ts)),
            Ae = al_at(maps:get(V, Amap, nil), 2),
            case (C > 0) of
                true -> xan_t21c_split_expr_terms(al_cdr(Ts), Amap, al_cons(xan_t21c_pos_term_expr(C, Ae), Pos), Neg);
                false -> xan_t21c_split_expr_terms(al_cdr(Ts), Amap, Pos, al_cons(xan_t21c_pos_term_expr((0 - C), Ae), Neg))
            end
    end.

%% Fold a non-empty list of Alien terms into binary + expressions.
% local
xan_t21c_fold_plus(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> 0;
        false -> case al_null(al_cdr(Xs)) of
            true -> al_car(Xs);
            false -> ['+', al_car(Xs), xan_t21c_fold_plus(al_cdr(Xs))]
        end
    end.

%% Instantiate a canonical linear length expression over the parameter anchor map as an Alien term.
% local
xan_t21c_subst_lin(Lin, Amap) ->
    C0 = al_car(Lin),
    Sp = xan_t21c_split_expr_terms(al_cdr(Lin), Amap, nil, nil),
    Pos0 = al_car(Sp),
    Neg0 = al_cdr(Sp),
    Pos = case (C0 > 0) of
        true -> al_cons(C0, Pos0);
        false -> Pos0
    end,
    Neg = case (C0 < 0) of
        true -> al_cons((0 - C0), Neg0);
        false -> Neg0
    end,
    case ((Pos =:= nil orelse Pos =:= []) andalso (Neg =:= nil orelse Neg =:= [])) of
        true -> 0;
        false -> case (Neg =:= nil orelse Neg =:= []) of
            true -> xan_t21c_fold_plus(Pos);
            false -> case (Pos =:= nil orelse Pos =:= []) of
                true -> ['-', 0, xan_t21c_fold_plus(Neg)];
                false -> ['-', xan_t21c_fold_plus(Pos), xan_t21c_fold_plus(Neg)]
            end
        end
    end.

%% Parse every parameter's length slot into entries (vec pname fam op lin is-compound).
% local
xan_t21c_collect_param_lens(Names, Types, TpSet, Acc) ->
    case ((Names =:= nil orelse Names =:= []) orelse (Types =:= nil orelse Types =:= [])) of
        true -> al_cons(true, lists:reverse(Acc));
        false ->
            Ty = al_car(Types),
            Ix = xan_t12_tylen_index(Ty),
            case (Ix =:= nil orelse Ix =:= []) of
                true -> xan_t21c_collect_param_lens(al_cdr(Names), al_cdr(Types), TpSet, Acc);
                false ->
                    xan_let_ok(
                        (lin(xan_t21c_parse_lin(Ix, TpSet)))(),
                        begin
                            Fam = xan_unbang_type_str(al_car(Ty)),
                            Op = xan_t12_tylen_op(Ty),
                            xan_t21c_collect_param_lens(
                                al_cdr(Names),
                                al_cdr(Types),
                                TpSet,
                                al_cons(al_vec([al_car(Names), Fam, Op, lin, xan_t21c_lin_shape_p(Ix)]), Acc)
                            )
                        end
                    )
            end
    end.

%% Count how many parameter length entries mention variable v.
% local
xan_t21c_count_var_params(Pents, V, N) ->
    case (Pents =:= nil orelse Pents =:= []) of
        true -> N;
        false ->
            HasV = (not al_null(assoc(V, al_cdr(al_at(al_car(Pents), 3))))),
            xan_t21c_count_var_params(
                al_cdr(Pents),
                V,
                case al_truthy(HasV) of
                    true -> al_wrap((N + 1));
                    false -> N
                end
            )
    end.

%% Find leftmost atomic parameter (c0=0, terms=((v . 1))) for v, preferring modelled families.
% local
xan_t21c_find_atomic_anchor(Pents, V, WantModelled) ->
    case (Pents =:= nil orelse Pents =:= []) of
        true -> nil;
        false ->
            E = al_car(Pents),
            Op = al_at(E, 2),
            Lin = al_at(E, 3),
            Ts = al_cdr(Lin),
            IsAtom = ((al_car(Lin) == 0) andalso
                (is_list(Ts) andalso Ts =/= []) andalso
                al_null(al_cdr(Ts)) andalso
                (al_car(al_car(Ts)) =:= V) andalso
                (al_cdr(al_car(Ts)) == 1)),
            case (al_truthy(IsAtom) andalso
                ((not al_truthy(WantModelled)) orelse (not (Op =:= nil orelse Op =:= [])))) of
                true -> E;
                false -> xan_t21c_find_atomic_anchor(al_cdr(Pents), V, WantModelled)
            end
    end.

%% Find a unique self-anchor parameter for v: terms=((v . k)) with k >= 1 and v in no other param.
% local
xan_t21c_find_self_anchor(Pents, V) ->
    case (not (xan_t21c_count_var_params(Pents, V, 0) =:= 1)) of
        true -> nil;
        false -> xan_t21c_find_self_anchor_loop(Pents, V)
    end.

%% Scan parameter entries for the unique single-variable linear entry mentioning v.
% local
xan_t21c_find_self_anchor_loop(Pents, V) ->
    case (Pents =:= nil orelse Pents =:= []) of
        true -> nil;
        false ->
            E = al_car(Pents),
            Ts = al_cdr(al_at(E, 3)),
            case ((is_list(Ts) andalso Ts =/= []) andalso
                al_null(al_cdr(Ts)) andalso
                (al_car(al_car(Ts)) =:= V) andalso
                (al_cdr(al_car(Ts)) > 0)) of
                true -> E;
                false -> xan_t21c_find_self_anchor_loop(al_cdr(Pents), V)
            end
    end.

%% Resolve the anchor for one length variable v, returning (cons t (cons anchor-entry extra-reqs)) or C10.
% local
xan_t21c_resolve_one_anchor(V, Pents, Ctx) ->
    ModAt = xan_t21c_find_atomic_anchor(Pents, V, true),
    case (not (ModAt =:= nil orelse ModAt =:= [])) of
        true -> [true | [al_vec([atomic, al_at(ModAt, 0), [al_at(ModAt, 2), al_at(ModAt, 0)]])]];
        false ->
            FltAt = xan_t21c_find_atomic_anchor(Pents, V, nil),
            case (not (FltAt =:= nil orelse FltAt =:= [])) of
                true -> [true | [al_vec([float, al_at(FltAt, 0), nil])]];
                false ->
                    Sa = xan_t21c_find_self_anchor(Pents, V),
                    case (Sa =:= nil orelse Sa =:= []) of
                        true -> xan_t21c_c10(Ctx, ("length variable " ++ al_str(V) ++ " has no modelled anchor parameter"));
                        false ->
                            Pname = al_at(Sa, 0),
                            Op = al_at(Sa, 2),
                            Lin = al_at(Sa, 3),
                            C0 = al_car(Lin),
                            K = al_cdr(al_car(al_cdr(Lin))),
                            case (K > 1) of
                                true -> xan_t21c_c10(Ctx, ("self-anchor for " ++ al_str(V) ++ " requires divisibility by " ++ al_str(K)));
                                false -> case (Op =:= nil orelse Op =:= []) of
                                    true -> xan_t21c_c10(Ctx, ("self-anchor for " ++ al_str(V) ++ " depends on an unmodelled float lane"));
                                    false -> Lt = [Op, Pname],
                                    Aexpr = case (C0 == 0) of
                                        true -> Lt;
                                        false -> case (C0 > 0) of
                                            true -> ['-', Lt, C0];
                                            false -> ['+', Lt, (0 - C0)]
                                        end
                                    end,
                                    Req = case (C0 > 0) of
                                        true -> [['>=', Lt, C0]];
                                        false -> nil
                                    end,
                                    [true | al_cons(al_vec([self, Pname, Aexpr]), Req)]
                                end
                            end
                    end
            end
    end.

%% Resolve anchors for all length variables in a signature, accumulating self-anchor non-negativity reqs.
% local
xan_t21c_build_anchors(Lvs, Pents, Ctx, Amap, Reqs) ->
    case (Lvs =:= nil orelse Lvs =:= []) of
        true -> [true | al_cons(Amap, lists:reverse(Reqs))];
        false ->
            xan_let_ok(
                (r(xan_t21c_resolve_one_anchor(al_car(Lvs), Pents, Ctx)))(),
                xan_t21c_build_anchors(
                    al_cdr(Lvs),
                    Pents,
                    Ctx,
                    al_put(Amap, al_car(Lvs), al_car(r)),
                    xan_rev_append(al_cdr(r), Reqs)
                )
            )
    end.

%% Verify no variable in a canonical term list relies on an unmodelled float-lane anchor.
% local
xan_t21c_check_no_float_anchor(Ts, Amap, Ctx) ->
    case (Ts =:= nil orelse Ts =:= []) of
        true -> [true];
        false ->
            V = al_car(al_car(Ts)),
            A = maps:get(V, Amap, nil),
            case ((A =:= nil orelse A =:= []) orelse (al_at(A, 0) =:= float)) of
                true ->
                    xan_t21c_c10(
                        Ctx,
                        ("length variable " ++ al_str(V) ++ " depends on an unmodelled float-lane anchor")
                    );
                false -> xan_t21c_check_no_float_anchor(al_cdr(Ts), Amap, Ctx)
            end
    end.

%% True when parameter entry e is already used as the atomic or self anchor for its sole variable.
% local
xan_t21c_is_anchor_param_p(E, Amap) ->
    Ts = al_cdr(al_at(E, 3)),
    V = case ((is_list(Ts) andalso Ts =/= []) andalso al_null(al_cdr(Ts))) of
        true -> al_car(al_car(Ts));
        false -> nil
    end,
    A = case (V =:= nil orelse V =:= []) of
        true -> nil;
        false -> maps:get(V, Amap, nil)
    end,
    ((not (A =:= nil orelse A =:= [])) andalso (al_at(A, 1) =:= al_at(E, 0))).

%% Emit implicit linear entry preconditions for every parameter length entry, failing closed on float lanes.
% local
xan_t21c_emit_param_facts(Pents, Amap, Ctx, Acc) ->
    case (Pents =:= nil orelse Pents =:= []) of
        true -> al_cons(true, lists:reverse(Acc));
        false ->
            E = al_car(Pents),
            Pname = al_at(E, 0),
            Fam = al_at(E, 1),
            Op = al_at(E, 2),
            Lin = al_at(E, 3),
            IsCmp = al_at(E, 4),
            case (Op =:= nil orelse Op =:= []) of
                true -> case al_truthy(IsCmp) of
                    true -> xan_t21c_c10(Ctx, ("compound length on unmodelled float lane " ++ Fam));
                    false -> xan_t21c_emit_param_facts(al_cdr(Pents), Amap, Ctx, Acc)
                end;
                false -> case (al_null(al_cdr(Lin)) andalso (not al_truthy(IsCmp))) of
                    true -> xan_t21c_emit_param_facts(al_cdr(Pents), Amap, Ctx, Acc);
                    false -> xan_let_ok(
                        (a__f(xan_t21c_check_no_float_anchor(al_cdr(Lin), Amap, Ctx)))(),
                        begin
                            Expr = xan_t21c_subst_lin(Lin, Amap),
                            Acc1 = case al_truthy(xan_t21c_is_anchor_param_p(E, Amap)) of
                                true -> Acc;
                                false -> al_cons(['=', [Op, Pname], Expr], Acc)
                            end,
                            Acc2 = case (al_truthy(xan_t21c_nonneg_syn_p(Lin)) orelse al_truthy(xan_t21c_is_anchor_param_p(E, Amap))) of
                                true -> Acc1;
                                false -> al_cons(['>=', Expr, 0], Acc1)
                            end,
                            xan_t21c_emit_param_facts(al_cdr(Pents), Amap, Ctx, Acc2)
                        end
                    )
                end
            end
    end.

%% Emit implicit return length obligation and any return-only L >= 0 entry guard.
% local
xan_t21c_emit_ret_facts(RetTy, TpSet, Amap, Ctx) ->
    Ix = xan_t12_tylen_index(RetTy),
    case (Ix =:= nil orelse Ix =:= []) of
        true -> [true | [nil]];
        false ->
            xan_let_ok(
                (lin(xan_t21c_parse_lin(Ix, TpSet)))(),
                begin
                    Fam = xan_unbang_type_str(al_car(RetTy)),
                    Op = xan_t12_tylen_op(RetTy),
                    IsCmp = xan_t21c_lin_shape_p(Ix),
                    case (Op =:= nil orelse Op =:= []) of
                        true -> xan_t21c_c10(Ctx, ("return length on unmodelled float lane " ++ Fam));
                        false -> case (al_null(al_cdr(lin)) andalso (not al_truthy(IsCmp))) of
                            true -> [true | [nil]];
                            false -> xan_let_ok(
                                (a__f(xan_t21c_check_no_float_anchor(al_cdr(lin), Amap, Ctx)))(),
                                begin
                                    Expr = xan_t21c_subst_lin(lin, Amap),
                                    Req = case al_truthy(xan_t21c_nonneg_syn_p(lin)) of
                                        true -> nil;
                                        false -> [['>=', Expr, 0]]
                                    end,
                                    Ens = [['=', [Op, result], Expr]],
                                    [true | al_cons(Req, Ens)]
                                end
                            )
                        end
                    end
                end
            )
    end.

%% Whole-signature Pillar C length-fact builder called when a signature has any compound length.
xan_t21c_vlen_sig_facts(Names, Types, RetTy, Tps, TpSet, Ctx) ->
    AllTys = case (RetTy =:= nil orelse RetTy =:= []) of
        true -> Types;
        false -> (Types ++ [RetTy])
    end,
    Bad = case (Tps =:= nil orelse Tps =:= []) of
        true -> nil;
        false -> xan_t12_vlen_tvar_conflict(AllTys, Tps, TpSet)
    end,
    case (not (Bad =:= nil orelse Bad =:= [])) of
        true -> al_cons(nil, ("Type parameter '" ++ al_str(Bad) ++ "' of " ++ Ctx ++ " is used as both a vector length index and an element type"));
        false ->
            xan_let_ok(
                (pents(xan_t21c_collect_param_lens(Names, Types, TpSet, nil)))(),
                begin
                    Lvs = xan_t12_len_tvars(AllTys, TpSet, nil),
                    xan_let_ok(
                        (ar(xan_t21c_build_anchors(Lvs, pents, Ctx, #{}, nil)))(preqs(xan_t21c_emit_param_facts(pents, al_car(ar), Ctx, nil)), rres(xan_t21c_emit_ret_facts(RetTy, TpSet, al_car(ar), Ctx))),
                        [true | al_cons(xan_append_fast(al_cdr(ar), xan_append_fast(preqs, al_car(rres))), al_cdr(rres))]
                    )
                end
            )
    end.

%% True when op is one of the six Wave-T21 Pillar C vector builtins.
xan_t21c_vecx_op_p(Op) ->
    ((Op =:= 'vec-append') orelse
        (Op =:= 'vec-push') orelse
        (Op =:= 'vec-sub') orelse
        (Op =:= 'vec-take') orelse
        (Op =:= 'vec-drop') orelse
        (Op =:= 'vec-tail')).

%% Classify a symbolic vector kind into (vec fam cap res-k elem-k ref-k st1) or an error/C10 pair.
%% Unparameterized `'vec` may promote to `(vec T)` when `check-empty` proves `len(vid) == 0`, or when the caller proves
%% the sliced result length is 0 (so zero unchecked elements can enter `(vec T)`).
% local
xan_t21c_vec_fam(Vid, K, St, ExpK, Op, CheckEmpty) ->
    case (K =:= i64vec) of
        true -> al_cons(true, al_vec([i64vec, xan_i64vec_cap(), i64vec, int, nil, St]));
        false -> case (K =:= i32vec) of
            true -> al_cons(true, al_vec([i32vec, xan_i32vec_cap(), i32vec, int, nil, St]));
            false -> case (K =:= u8vec) of
                true -> al_cons(true, al_vec([u8vec, xan_u8vec_cap(), u8vec, int, nil, St]));
                false -> case (K =:= f32vec) of
                    true -> al_cons(true, al_vec([f32vec, xan_f32vec_cap(), f32vec, float, nil, St]));
                    false -> case (K =:= f64vec) of
                        true -> xan_t21c_c10(al_str(Op), "f64-vec is an unmodelled float lane");
                        false -> case ((is_list(K) andalso K =/= []) andalso (al_car(K) =:= vec)) of
                            true -> al_cons(true, al_vec([vec, 33554432, K, al_cdr(K), xan_t18_ref_container_elem_ref(K), St]));
                            false -> case (al_truthy(xan_tuple_kind_p(K)) andalso
                                al_pairp(al_cdr(K)) andalso
                                al_truthy(xan_all_kinds_equal_p(al_cdr(K)))) of
                                true -> Ek = al_car(al_cdr(K)),
                                al_cons(true, al_vec([vec, 33554432, al_cons(vec, Ek), Ek, nil, St]));
                                false -> case ((K =:= vec) andalso (is_list(ExpK) andalso ExpK =/= []) andalso (al_car(ExpK) =:= vec)) of
                                    true -> case al_truthy(CheckEmpty) of
                                        true ->
                                            Lr = xan_st_vlen(St, Vid),
                                            Pr = xan_vc_prove_le(
                                                al_cdr(Lr),
                                                xan_lin_var(al_car(Lr)),
                                                (al_str(Op) ++ " requires empty vec to promote unparameterized vec")
                                            ),
                                            case al_truthy(al_car(Pr)) of
                                                true -> al_cons(true, al_vec([vec, 33554432, ExpK, al_cdr(ExpK), xan_t18_ref_container_elem_ref(ExpK), al_cdr(Pr)]));
                                                false -> al_cons(nil, (al_str(Op) ++ " cannot promote non-empty unparameterized vec to " ++ al_str(ExpK)))
                                            end;
                                        false -> al_cons(true, al_vec([vec, 33554432, ExpK, al_cdr(ExpK), xan_t18_ref_container_elem_ref(ExpK), St]))
                                    end;
                                    false -> al_cons(nil, (al_str(Op) ++ " requires a modelled vector family, got " ++ al_str(K)))
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Prove that a slice of an unparameterized `'vec` has result length 0 before promoting it to `(vec T)`.
% local
xan_t21c_check_unparam_empty_res(Op, Vk, ExpK, St, ResLenLin) ->
    case (Vk =:= vec) of
        true ->
            Pr = xan_vc_prove_le(
                St,
                ResLenLin,
                (al_str(Op) ++ " requires empty result to promote unparameterized vec")
            ),
            case al_truthy(al_car(Pr)) of
                true -> Pr;
                false -> al_cons(nil, (al_str(Op) ++ " cannot promote non-empty unparameterized vec to " ++ al_str(ExpK)))
            end;
        false -> al_cons(true, St)
    end.

%% Intern the vector length of vid, pinning fixed tuple lengths when needed.
% local
xan_t21c_vlen_of(St, Vid, K) ->
    xan_st_vlen(
        case al_truthy(xan_tuple_kind_p(K)) of
            true -> xan_st_assume_tuple_len(St, Vid, K);
            false -> St
        end,
        Vid
    ).

%% Evaluate (vec-append a b) on one branch: check family/element match and sum <= max-len, then add length law.
% local
xan_t21c_append_one(AId, BId, Ka, Kb, St, ExpK) ->
    xan_let_ok(
        (fa(xan_t21c_vec_fam(AId, Ka, St, ExpK, 'vec-append', true)))(fb(xan_t21c_vec_fam(BId, Kb, al_at(fa, 5), ExpK, 'vec-append', true))),
        case (not (al_at(fa, 0) =:= al_at(fb, 0))) of
            true -> al_cons(nil, ("vec-append family mismatch: " ++ al_str(al_at(fa, 0)) ++ " vs " ++ al_str(al_at(fb, 0))));
            false -> case ((al_at(fa, 0) =:= vec) andalso (not (al_at(fa, 2) =:= al_at(fb, 2)))) of
                true -> al_cons(nil, ("vec-append element type mismatch: " ++ al_str(al_at(fa, 3)) ++ " vs " ++ al_str(al_at(fb, 3))));
                false -> Cap = al_at(fa, 1),
                Rk = al_at(fa, 2),
                La = xan_t21c_vlen_of(al_at(fb, 5), AId, Ka),
                Lb = xan_t21c_vlen_of(al_cdr(La), BId, Kb),
                SumLe = xan_lin_add(xan_lin_add(xan_lin_var(al_car(La)), xan_lin_var(al_car(Lb))), xan_lin_const((0 - Cap))),
                xan_let_ok(
                    (r1(xan_vc_prove_le(al_cdr(Lb), SumLe, ("vec-append result length <= max-len (" ++ al_str(Cap) ++ ")"))))(),
                    begin
                        Ar = xan_st_app(r1, ("vapp:" ++ al_str(al_at(fa, 0))), al_cons(vapp, al_at(fa, 0)), [AId, BId], Rk),
                        Nid = al_car(Ar),
                        Nlr = xan_st_vlen(al_cdr(Ar), Nid),
                        S2 = xan_st_add_eq_int(
                            al_cdr(Nlr),
                            xan_lin_sub(xan_lin_var(al_car(Nlr)), xan_lin_add(xan_lin_var(al_car(La)), xan_lin_var(al_car(Lb))))
                        ),
                        al_cons(true, al_vec([Nid, Rk, S2]))
                    end
                )
            end
        end
    ).

%% True when a symbolic kind is an exact or fixnum integer ('int or 'exint).
% local
xan_t21c_int_k_p(K) ->
    ((K =:= int) orelse (K =:= exint)).

%% Prove element conversion / range obligation for (vec-push v x) across all modelled families.
% local
xan_t21c_push_elem_vc(St, Fam, Ek, RefK, XId, Xk, Genv) ->
    case (Fam =:= i64vec) of
        true -> case (not al_truthy(xan_t21c_int_k_p(Xk))) of
            true -> al_cons(nil, ("vec-push i64-vec element must be int, got " ++ al_str(Xk)));
            false -> xan_vc_prove_range(St, XId, xan_i64_raw_min(), xan_i64_raw_max(), "vec-push i64-vec element i64")
        end;
        false -> case (Fam =:= i32vec) of
            true -> case (not al_truthy(xan_t21c_int_k_p(Xk))) of
                true -> al_cons(nil, ("vec-push i32-vec element must be int, got " ++ al_str(Xk)));
                false -> xan_vc_prove_range(St, XId, xan_i32_min(), xan_i32_max(), "vec-push i32-vec element i32")
            end;
            false -> case (Fam =:= u8vec) of
                true -> case (not al_truthy(xan_t21c_int_k_p(Xk))) of
                    true -> al_cons(nil, ("vec-push u8-vec element must be int, got " ++ al_str(Xk)));
                    false -> xan_vc_prove_range(St, XId, 0, 255, "vec-push u8-vec element u8")
                end;
                false -> case (Fam =:= f32vec) of
                    true -> case ((Xk =:= float) orelse al_truthy(xan_t21c_int_k_p(Xk))) of
                        true -> al_cons(true, St);
                        false -> al_cons(nil, ("vec-push f32-vec element must be float or int, got " ++ al_str(Xk)))
                    end;
                    false -> case (not (RefK =:= nil orelse RefK =:= [])) of
                        true -> xan_t18_prove_elem_ref(RefK, XId, Xk, St, Genv, "vec-push element");
                        false -> case (not al_truthy(xan_kind_guard_compat_p(Xk, Ek, true))) of
                            true -> al_cons(nil, ("vec-push element type mismatch: expected " ++ al_str(Ek) ++ ", got " ++ al_str(Xk)));
                            false -> case (al_truthy(xan_t21c_int_k_p(Xk)) andalso
                                ((Ek =:= int) orelse al_truthy(xan_kind_opt_or_union_has_int_p(Ek)))) of
                                true -> xan_vc_prove_range(St, XId, xan_fx_min(), xan_fx_max(), "vec-push i64 fix61");
                                false -> al_cons(true, St)
                            end
                        end
                    end
                end
            end
        end
    end.

%% Evaluate (vec-push v x) on one branch: prove len(v)+1 <= max-len and element range before len = len(v)+1.
% local
xan_t21c_push_one(VId, XId, Vk, Xk, St, ExpK, Genv) ->
    xan_let_ok(
        (fv(xan_t21c_vec_fam(VId, Vk, St, ExpK, 'vec-push', true)))(),
        begin
            Fam = al_at(fv, 0),
            Cap = al_at(fv, 1),
            Rk = al_at(fv, 2),
            Ek = al_at(fv, 3),
            RefK = al_at(fv, 4),
            Lv = xan_t21c_vlen_of(al_at(fv, 5), VId, Vk),
            SzLe = xan_lin_add(xan_lin_var(al_car(Lv)), xan_lin_const((1 - Cap))),
            xan_let_ok(
                (r1(xan_vc_prove_le(al_cdr(Lv), SzLe, ("vec-push result length <= max-len (" ++ al_str(Cap) ++ ")"))))(r2(xan_t21c_push_elem_vc(r1, Fam, Ek, RefK, XId, Xk, Genv))),
                begin
                    R2b = case (Fam =:= vec) of
                        true -> xan_t18_mark_utd_elem(r2, XId, Xk);
                        false -> r2
                    end,
                    Ar = xan_st_app(R2b, ("vpush:" ++ al_str(Fam)), al_cons(vpush, Fam), [VId, XId], Rk),
                    Nid = al_car(Ar),
                    Nlr = xan_st_vlen(al_cdr(Ar), Nid),
                    S3 = xan_st_add_eq_int(
                        al_cdr(Nlr),
                        xan_lin_sub(xan_lin_var(al_car(Nlr)), xan_lin_add(xan_lin_var(al_car(Lv)), xan_lin_const(1)))
                    ),
                    al_cons(true, al_vec([Nid, Rk, S3]))
                end
            )
        end
    ).

%% Evaluate (vec-sub v lo hi) on one branch: prove 0 <= lo <= hi <= len(v) before len = hi - lo.
% local
xan_t21c_sub_one(VId, LoId, HiId, Vk, Lok, Hik, St, ExpK) ->
    xan_let_ok(
        (fv(xan_t21c_vec_fam(VId, Vk, St, ExpK, 'vec-sub', nil)))(),
        case (not (al_truthy(xan_t21c_int_k_p(Lok)) andalso al_truthy(xan_t21c_int_k_p(Hik)))) of
            true -> al_cons(nil, ("vec-sub requires int bounds, got " ++ al_str(Lok) ++ " and " ++ al_str(Hik)));
            false ->
                Fam = al_at(fv, 0),
                Rk = al_at(fv, 2),
                Lv = xan_t21c_vlen_of(al_at(fv, 5), VId, Vk),
                Lid = al_car(Lv),
                ResLen = xan_lin_diff(HiId, LoId),
                xan_let_ok(
                    (r1(xan_vc_prove_le(al_cdr(Lv), xan_lin_var_c(LoId, -1), "vec-sub lo >= 0")))(r2(xan_vc_prove_le(r1, xan_lin_diff(LoId, HiId), "vec-sub lo <= hi")), r3(xan_vc_prove_le(r2, xan_lin_diff(HiId, Lid), "vec-sub hi <= len")), r4(xan_t21c_check_unparam_empty_res('vec-sub', Vk, ExpK, r3, ResLen))),
                    begin
                        Ar = xan_st_app(r4, ("vsub:" ++ al_str(Fam)), al_cons(vsub, Fam), [VId, LoId, HiId], Rk),
                        Nid = al_car(Ar),
                        Nlr = xan_st_vlen(al_cdr(Ar), Nid),
                        S4 = xan_st_add_eq_int(al_cdr(Nlr), xan_lin_sub(xan_lin_var(al_car(Nlr)), ResLen)),
                        al_cons(true, al_vec([Nid, Rk, S4]))
                    end
                )
        end
    ).

%% Evaluate (vec-take v k) or (vec-drop v k) on one branch: prove 0 <= k <= len(v) before length law.
% local
xan_t21c_takedrop_one(Op, VId, KId, Vk, Kk, St, ExpK) ->
    xan_let_ok(
        (fv(xan_t21c_vec_fam(VId, Vk, St, ExpK, Op, nil)))(),
        case (not al_truthy(xan_t21c_int_k_p(Kk))) of
            true -> al_cons(nil, (al_str(Op) ++ " requires int count, got " ++ al_str(Kk)));
            false ->
                Fam = al_at(fv, 0),
                Rk = al_at(fv, 2),
                Lv = xan_t21c_vlen_of(al_at(fv, 5), VId, Vk),
                Lid = al_car(Lv),
                LenRhs = case (Op =:= 'vec-take') of
                    true -> xan_lin_var(KId);
                    false -> xan_lin_diff(Lid, KId)
                end,
                xan_let_ok(
                    (r1(xan_vc_prove_le(al_cdr(Lv), xan_lin_var_c(KId, -1), (al_str(Op) ++ " k >= 0"))))(r2(xan_vc_prove_le(r1, xan_lin_diff(KId, Lid), (al_str(Op) ++ " k <= len"))), r3(xan_t21c_check_unparam_empty_res(Op, Vk, ExpK, r2, LenRhs))),
                    begin
                        Ar = xan_st_app(r3, (al_str(Op) ++ ":" ++ al_str(Fam)), al_cons(Op, Fam), [VId, KId], Rk),
                        Nid = al_car(Ar),
                        Nlr = xan_st_vlen(al_cdr(Ar), Nid),
                        S3 = xan_st_add_eq_int(al_cdr(Nlr), xan_lin_sub(xan_lin_var(al_car(Nlr)), LenRhs)),
                        al_cons(true, al_vec([Nid, Rk, S3]))
                    end
                )
        end
    ).

%% Evaluate (vec-tail v) on one branch: prove 1 <= len(v) before len = len(v) - 1.
% local
xan_t21c_tail_one(VId, Vk, St, ExpK) ->
    xan_let_ok(
        (fv(xan_t21c_vec_fam(VId, Vk, St, ExpK, 'vec-tail', nil)))(),
        begin
            Fam = al_at(fv, 0),
            Rk = al_at(fv, 2),
            Lv = xan_t21c_vlen_of(al_at(fv, 5), VId, Vk),
            Lid = al_car(Lv),
            ResLen = xan_lin_add(xan_lin_var(Lid), xan_lin_const(-1)),
            xan_let_ok(
                (r1(
                    xan_vc_prove_le(
                        al_cdr(Lv),
                        xan_lin_add(xan_lin_var_c(Lid, -1), xan_lin_const(1)),
                        "vec-tail len >= 1"
                    )
                ))(r2(xan_t21c_check_unparam_empty_res('vec-tail', Vk, ExpK, r1, ResLen))),
                begin
                    Ar = xan_st_app(r2, ("vtail:" ++ al_str(Fam)), al_cons(vtail, Fam), [VId], Rk),
                    Nid = al_car(Ar),
                    Nlr = xan_st_vlen(al_cdr(Ar), Nid),
                    S2 = xan_st_add_eq_int(al_cdr(Nlr), xan_lin_sub(xan_lin_var(al_car(Nlr)), ResLen)),
                    al_cons(true, al_vec([Nid, Rk, S2]))
                end
            )
        end
    ).

%% Evaluate one Pillar C vector builtin across all argument branches.
% local
xan_t21c_eval_brs(Op, Brs, ExpK, Genv, Acc) ->
    case (Brs =:= nil orelse Brs =:= []) of
        true -> al_cons(true, lists:reverse(Acc));
        false ->
            B = al_car(Brs),
            Ids = al_at(B, 0),
            Ks = al_at(B, 1),
            St = al_at(B, 2),
            Res = case (Op =:= 'vec-append') of
                true -> xan_t21c_append_one(al_nth(0, Ids), al_nth(1, Ids), al_nth(0, Ks), al_nth(1, Ks), St, ExpK);
                false -> case (Op =:= 'vec-push') of
                    true -> xan_t21c_push_one(al_nth(0, Ids), al_nth(1, Ids), al_nth(0, Ks), al_nth(1, Ks), St, ExpK, Genv);
                    false -> case (Op =:= 'vec-sub') of
                        true -> xan_t21c_sub_one(
                            al_nth(0, Ids),
                            al_nth(1, Ids),
                            al_nth(2, Ids),
                            al_nth(0, Ks),
                            al_nth(1, Ks),
                            al_nth(2, Ks),
                            St,
                            ExpK
                        );
                        false -> case ((Op =:= 'vec-take') orelse (Op =:= 'vec-drop')) of
                            true -> xan_t21c_takedrop_one(Op, al_nth(0, Ids), al_nth(1, Ids), al_nth(0, Ks), al_nth(1, Ks), St, ExpK);
                            false -> xan_t21c_tail_one(al_nth(0, Ids), al_nth(0, Ks), St, ExpK)
                        end
                    end
                end
            end,
            case al_null(al_car(Res)) of
                true -> Res;
                false -> xan_t21c_eval_brs(Op, al_cdr(Brs), ExpK, Genv, al_cons(al_cdr(Res), Acc))
            end
    end.

%% Entry point invoked from xan-vc-eval-app-b for vec-append, vec-push, vec-sub, vec-take, vec-drop, vec-tail.
xan_t21c_eval_vecx(Hd, Args, Alen, Env, St, Genv, ExpK) ->
    VecExp = case ((is_list(ExpK) andalso ExpK =/= []) andalso (al_car(ExpK) =:= vec)) of
        true -> ExpK;
        false -> nil
    end,
    case (Hd =:= 'vec-append') of
        true -> case (not (Alen =:= 2)) of
            true -> al_cons(nil, "vec-append requires 2 args");
            false ->
                xan_let_ok(
                    (ar(xan_vc_eval_args_typed(Args, [VecExp, VecExp], Env, St, Genv)))(),
                    xan_t21c_eval_brs(Hd, ar, ExpK, Genv, nil)
                )
        end;
        false -> case (Hd =:= 'vec-push') of
            true -> case (not (Alen =:= 2)) of
                true -> al_cons(nil, "vec-push requires 2 args");
                false ->
                    RefK = case (VecExp =:= nil orelse VecExp =:= []) of
                        true -> nil;
                        false -> xan_t18_ref_container_elem_ref(VecExp)
                    end,
                    ElemExp = case (not (RefK =:= nil orelse RefK =:= [])) of
                        true -> xan_t12_ref_k_base(RefK);
                        false -> case (not (VecExp =:= nil orelse VecExp =:= [])) of
                            true -> al_cdr(VecExp);
                            false -> nil
                        end
                    end,
                    xan_let_ok(
                        (ar(xan_vc_eval_args_typed(Args, [VecExp, ElemExp], Env, St, Genv)))(),
                        xan_t21c_eval_brs(Hd, ar, ExpK, Genv, nil)
                    )
            end;
            false -> case (Hd =:= 'vec-sub') of
                true -> case (not (Alen =:= 3)) of
                    true -> al_cons(nil, "vec-sub requires 3 args");
                    false ->
                        xan_let_ok(
                            (ar(xan_vc_eval_args_typed(Args, [VecExp, int, int], Env, St, Genv)))(),
                            xan_t21c_eval_brs(Hd, ar, ExpK, Genv, nil)
                        )
                end;
                false -> case ((Hd =:= 'vec-take') orelse (Hd =:= 'vec-drop')) of
                    true -> case (not (Alen =:= 2)) of
                        true -> al_cons(nil, (al_str(Hd) ++ " requires 2 args"));
                        false ->
                            xan_let_ok(
                                (ar(xan_vc_eval_args_typed(Args, [VecExp, int], Env, St, Genv)))(),
                                xan_t21c_eval_brs(Hd, ar, ExpK, Genv, nil)
                            )
                    end;
                    false -> case (Hd =:= 'vec-tail') of
                        true -> case (not (Alen =:= 1)) of
                            true -> al_cons(nil, "vec-tail requires 1 arg");
                            false ->
                                xan_let_ok(
                                    (ar(xan_vc_eval_args_typed(Args, [VecExp], Env, St, Genv)))(),
                                    xan_t21c_eval_brs(Hd, ar, ExpK, Genv, nil)
                                )
                        end;
                        false -> al_cons(nil, ("Unsupported vector op: " ++ al_str(Hd)))
                    end
                end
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

