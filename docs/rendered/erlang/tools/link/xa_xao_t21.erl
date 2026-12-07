% [Alien pure view (erlang) | 55 fns, 0 structs | 2 effectful]
-module(alien_mod).
-export([xal_t21_vec_head_p/1, xal_t21_lenvec_head_p/1, xal_t21_int_lit_p/1, xal_t21_in_bound_p/2, xal_t21_prim_type_p/1, xal_t21_len_sym_name/1, xal_t21_insert/4, xal_t21_insert_all/2, xal_t21_scale_terms/3, xal_t21_work_add/2, xal_t21_work_scale/2, xal_t21_coeffs_in_bound_p/2, xal_t21_push_nodes/3, xal_t21_scan/4, xal_t21_parse_work/2, xal_t21_parse_sum/3, xal_t21_parse_op/2, xal_t21_vlin_ok_p/2, xal_t21_vec_form_p/1, xal_t21_vec_len_of/1, xal_t21_vec_type_ok_p/1, xal_t21_vec_push_types/2, xal_t21_rec_fields_ok_p/1, xal_t21_marker_str/0, xal_t21_desc_str_p/1, xal_t21_types_need_p/2, xal_t21_where_types/2, xal_t21_def_types/2, xal_t21_tmethods_types/2, xal_t21_binds_types/2, xal_t21_data_types/3, xal_t21_defs_links_types/3, xal_t21_meta_form_types/1, xal_t21_meta_needs_marker_p/1, xal_t21_stub_needs_marker_p/1, xal_t21_metas_need_marker_p/1, xal_t21_sigs_need_marker_p/1, xal_t21_types_valid_p/2, xal_t21_metas_vlin_ok_p/1, xal_t21_iface_ok_p/2, xal_t21_producer_status/1, xal_t21_status_map/3, xal_t21_missing_err/1, xal_t21_chk_producer/2, xal_t21_chk_producer_ctx/2, xal_t21_producer_has_marker_p/2, xal_t21_group_sigs/4, xal_t21_emit_groups/5, xal_t21_meta_text_for/2, xal_t21_text_of/4, xal_t21_st_grammar/0, xal_t21_st_all_stubs_p/2, xal_t21_st_err_has_p/2, xal_t21_st_provenance/0, xal_run_self_test_t21/0]).

%% Recognizes parameterized `vec` heads (bare, `!` unique, `&` borrowed) whose 3-element form carries a length slot.
% -spec xal_t21_vec_head_p(string()) -> boolean().
xal_t21_vec_head_p(Hs) ->
    ((Hs =:= "vec") orelse (Hs =:= "!vec") orelse (Hs =:= "&vec")).

%% Recognizes the five packed length-indexed vector heads in bare, `!` unique, and `&` borrowed spellings.
% -spec xal_t21_lenvec_head_p(string()) -> boolean().
xal_t21_lenvec_head_p(Hs) ->
    ((Hs =:= "f64-vec") orelse
        (Hs =:= "i64-vec") orelse
        (Hs =:= "f32-vec") orelse
        (Hs =:= "i32-vec") orelse
        (Hs =:= "u8-vec") orelse
        (Hs =:= "!f64-vec") orelse
        (Hs =:= "!i64-vec") orelse
        (Hs =:= "!f32-vec") orelse
        (Hs =:= "!i32-vec") orelse
        (Hs =:= "!u8-vec") orelse
        (Hs =:= "&f64-vec") orelse
        (Hs =:= "&i64-vec") orelse
        (Hs =:= "&f32-vec") orelse
        (Hs =:= "&i32-vec") orelse
        (Hs =:= "&u8-vec")).

%% True for an exact integer literal (non-float number).
% -spec xal_t21_int_lit_p(any()) -> boolean().
xal_t21_int_lit_p(X) ->
    (is_number(X) andalso (not is_float(X))).

%% Checks signed integer bounds `[-lim, lim]` without overflowing on arbitrary input.
% -spec xal_t21_in_bound_p(any(), integer()) -> boolean().
xal_t21_in_bound_p(X, Lim) ->
    case al_truthy(xal_t21_int_lit_p(X)) of
        true ->
            ((X >= (0 - Lim)) andalso (X =< Lim));
        false -> nil
    end.

%% Builtin and numeric type names excluded from symbolic length parameter names (mirrors `xa-prim-type-name-p`).
% -spec xal_t21_prim_type_p(string()) -> boolean().
xal_t21_prim_type_p(S) ->
    xal_t15_member_p(
        S,
        [
            "any",
            "t",
            "nil",
            "_",
            "i64",
            "int",
            "fixnum",
            "f64",
            "float",
            "bool",
            "boolean",
            "str",
            "string",
            "sym",
            "symbol",
            "slice",
            "strbuf",
            "f64-vec",
            "i64-vec",
            "f32-vec",
            "i32-vec",
            "u8-vec",
            "vec",
            "vector",
            "pvec",
            "map",
            "pid",
            "pair",
            "list",
            "fn",
            "function",
            "values",
            "struct",
            "data",
            "type",
            "module",
            "import",
            "?",
            "tuple",
            "future",
            "or",
            "record",
            "dyn",
            "num",
            "number"
        ]
    ).

%% Lowercased name of a valid symbolic length parameter, or nil (mirrors `xa-vecn-len-sym-name`).
% -spec xal_t21_len_sym_name(any()) -> string() | nil.
xal_t21_len_sym_name(X) ->
    case (not is_atom(X)) of
        true -> nil;
        false ->
            S = string:lowercase(al_str(X)),
            case (al_len(S) =:= 0) of
                true -> nil;
                false -> case (al_at(S, 0) =:= 33) of
                    true -> nil;
                    false -> case al_truthy(xal_t21_prim_type_p(S)) of
                        true -> nil;
                        false -> S
                    end
                end
            end
    end.

%% Inserts `(v . c)` into sorted canonical term list `ts`, merging equal keys and enforcing the 2^30 work bound.
% -spec xal_t21_insert(string(), any(), any(), any()) -> any().
xal_t21_insert(V, C, Ts, Acc) ->
    case (C =:= 0) of
        true -> al_cons(true, (lists:reverse(Acc) ++ Ts));
        false -> case (Ts =:= nil orelse Ts =:= []) of
            true -> al_cons(true, lists:reverse(al_cons(al_cons(V, C), Acc)));
            false -> E = al_car(Ts),
            case al_truthy(xal_t18_str_lt_p(V, al_car(E))) of
                true -> al_cons(true, (lists:reverse(al_cons(al_cons(V, C), Acc)) ++ Ts));
                false -> case al_truthy(xal_t18_str_lt_p(al_car(E), V)) of
                    true -> xal_t21_insert(V, C, al_cdr(Ts), al_cons(E, Acc));
                    false -> N = (C + al_cdr(E)),
                    case (not al_truthy(xal_t21_in_bound_p(N, 1073741824))) of
                        true -> nil;
                        false -> case (N =:= 0) of
                            true -> al_cons(true, (lists:reverse(Acc) ++ al_cdr(Ts)));
                            false -> al_cons(true, (lists:reverse(al_cons(al_cons(V, N), Acc)) ++ al_cdr(Ts)))
                        end
                    end
                end
            end
        end
    end.

%% Folds a list of `(var . coeff)` terms into canonical sorted list `ts`, returning `(cons t ts)` or nil on overflow.
xal_t21_insert_all(Xs, Ts) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> al_cons(true, Ts);
        false ->
            E = al_car(Xs),
            R = case al_truthy(xal_t21_in_bound_p(al_cdr(E), 1073741824)) of
                true -> xal_t21_insert(al_car(E), al_cdr(E), Ts, nil);
                false -> nil
            end,
            case (R =:= nil orelse R =:= []) of
                true -> nil;
                false -> xal_t21_insert_all(al_cdr(Xs), al_cdr(R))
            end
    end.

%% Scales a canonical term list by exact integer `k` within the 2^30 work bound.
xal_t21_scale_terms(Ts, K, Acc) ->
    case (Ts =:= nil orelse Ts =:= []) of
        true -> al_cons(true, lists:reverse(Acc));
        false ->
            N = (K * al_cdr(al_car(Ts))),
            case al_truthy(xal_t21_in_bound_p(N, 1073741824)) of
                true ->
                    xal_t21_scale_terms(
                        al_cdr(Ts),
                        K,
                        case (N =:= 0) of
                            true -> Acc;
                            false -> al_cons(al_cons(al_car(al_car(Ts)), N), Acc)
                        end
                    );
                false -> nil
            end
    end.

%% Adds two work forms `(c0 terms)` within the 2^30 intermediate bound and 16-term work cap.
xal_t21_work_add(A, B) ->
    case (al_truthy(A) andalso al_truthy(B)) of
        true ->
            C = (al_car(A) + al_car(B)),
            R = xal_t21_insert_all(al_nth(1, B), al_nth(1, A)),
            case (al_truthy(R) andalso
                al_truthy(xal_t21_in_bound_p(C, 1073741824)) andalso
                (xal_list_len(al_cdr(R)) =< 16)) of
                true -> [C, al_cdr(R)];
                false -> nil
            end;
        false -> nil
    end.

%% Scales one work form by exact integer `k` within the 2^30 work bound.
xal_t21_work_scale(A, K) ->
    case (al_truthy(A) andalso al_truthy(xal_t21_in_bound_p(K, 1073741824))) of
        true ->
            C = (al_car(A) * K),
            R = xal_t21_scale_terms(al_nth(1, A), K, nil),
            case (al_truthy(R) andalso al_truthy(xal_t21_in_bound_p(C, 1073741824))) of
                true -> [C, al_cdr(R)];
                false -> nil
            end;
        false -> nil
    end.

%% Checks that every final canonical coefficient lies within `[-lim, lim]`.
% -spec xal_t21_coeffs_in_bound_p(any(), integer()) -> boolean().
xal_t21_coeffs_in_bound_p(Ts, Lim) ->
    case (Ts =:= nil orelse Ts =:= []) of
        true -> true;
        false -> case al_truthy(xal_t21_in_bound_p(al_cdr(al_car(Ts)), Lim)) of
            true -> xal_t21_coeffs_in_bound_p(al_cdr(Ts), Lim);
            false -> nil
        end
    end.

%% Pushes child operands of a length application onto the parser budget worklist at `depth`.
% -spec xal_t21_push_nodes(any(), integer(), any()) -> any().
xal_t21_push_nodes(Xs, Depth, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false -> xal_t21_push_nodes(al_cdr(Xs), Depth, al_cons(al_cons(al_car(Xs), Depth), Acc))
    end.

%% Enforces parse budgets (<= 32 nodes, depth <= 8, <= 8 distinct source vars, non-negative literals unless `signed`).
% -spec xal_t21_scan(any(), integer(), xal_strset(), boolean()) -> boolean().
xal_t21_scan(Pending, Count, Names, Signed) ->
    case (Pending =:= nil orelse Pending =:= []) of
        true -> (xal_list_len(maps:keys(Names)) =< 8);
        false -> case ((Count >= 32) orelse (al_cdr(al_car(Pending)) > 8)) of
            true -> nil;
            false -> Node = al_car(al_car(Pending)),
            Depth = al_cdr(al_car(Pending)),
            Rem = al_cdr(Pending),
            case (is_list(Node) andalso Node =/= []) of
                true -> case al_truthy(xal_xif_proper_list_p(Node)) of
                    true ->
                        xal_t21_scan(
                            xal_t21_push_nodes(al_cdr(Node), al_wrap((Depth + 1)), Rem),
                            al_wrap((Count + 1)),
                            Names,
                            Signed
                        );
                    false -> nil
                end;
                false -> case (al_truthy(xal_t21_int_lit_p(Node)) andalso (not al_truthy(Signed)) andalso (Node < 0)) of
                    true -> nil;
                    false -> Nm = xal_t21_len_sym_name(Node),
                    xal_t21_scan(
                        Rem,
                        al_wrap((Count + 1)),
                        case al_truthy(Nm) of
                            true -> al_put(Names, Nm, true);
                            false -> Names
                        end,
                        Signed
                    )
                end
            end
        end
    end.

%% Evaluates a bounded linear length expression into `(c0 terms)` or nil when malformed or over budget.
% -spec xal_t21_parse_work(any(), boolean()) -> any().
xal_t21_parse_work(X, Signed) ->
    Nm = xal_t21_len_sym_name(X),
    case al_truthy(xal_t21_in_bound_p(X, 1048576)) of
        true -> [X, nil];
        false -> case al_truthy(xal_t21_int_lit_p(X)) of
            true -> nil;
            false -> case al_truthy(Nm) of
                true -> [0, [al_cons(Nm, 1)]];
                false -> case ((is_list(X) andalso X =/= []) andalso
                    al_truthy(xal_xif_proper_list_p(X)) andalso
                    is_atom(al_car(X)) andalso
                    (not al_null(al_car(X)))) of
                    true -> xal_t21_parse_op(X, Signed);
                    false -> nil
                end
            end
        end
    end.

%% Folds a validated `+` operand list left to right within work bounds.
% -spec xal_t21_parse_sum(any(), any(), boolean()) -> any().
xal_t21_parse_sum(Xs, W, Signed) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse (W =:= nil orelse W =:= [])) of
        true -> W;
        false -> xal_t21_parse_sum(al_cdr(Xs), xal_t21_work_add(W, xal_t21_parse_work(al_car(Xs), Signed)), Signed)
    end.

%% Validates and folds one `+` (2..8 args), `-` (2 args), or `*` (2 args, one literal multiplier) application.
% -spec xal_t21_parse_op(any(), boolean()) -> any().
xal_t21_parse_op(X, Signed) ->
    Op = al_str(al_car(X)),
    Xs = al_cdr(X),
    N = xal_list_len(Xs),
    case (Op =:= "+") of
        true -> case ((N >= 2) andalso (N =< 8)) of
            true -> xal_t21_parse_sum(Xs, [0, nil], Signed);
            false -> nil
        end;
        false -> case (Op =:= "-") of
            true -> case (N =:= 2) of
                true ->
                    xal_t21_work_add(
                        xal_t21_parse_work(al_car(Xs), Signed),
                        xal_t21_work_scale(xal_t21_parse_work(al_nth(1, Xs), Signed), -1)
                    );
                false -> nil
            end;
            false -> case (Op =:= "*") of
                true -> case (not (N =:= 2)) of
                    true -> nil;
                    false -> case al_truthy(xal_t21_in_bound_p(al_car(Xs), 1048576)) of
                        true -> case (al_truthy(Signed) orelse (al_car(Xs) >= 0)) of
                            true -> xal_t21_work_scale(xal_t21_parse_work(al_nth(1, Xs), Signed), al_car(Xs));
                            false -> nil
                        end;
                        false -> case al_truthy(xal_t21_in_bound_p(al_nth(1, Xs), 1048576)) of
                            true -> case (al_truthy(Signed) orelse (al_nth(1, Xs) >= 0)) of
                                true -> xal_t21_work_scale(xal_t21_parse_work(al_car(Xs), Signed), al_nth(1, Xs));
                                false -> nil
                            end;
                            false -> nil
                        end
                    end
                end;
                false -> nil
            end
        end
    end.

%% Validates a compound linear length AST against the grammar, parse/work/canonical bounds, and non-negative constants.
% -spec xal_t21_vlin_ok_p(any(), boolean()) -> boolean().
xal_t21_vlin_ok_p(Expr, Signed) ->
    case (not al_truthy(xal_t21_scan([al_cons(Expr, 1)], 0, #{}, Signed))) of
        true -> nil;
        false ->
            W = xal_t21_parse_work(Expr, Signed),
            case (not (W =:= nil orelse W =:= [])) of
                true ->
                    case al_truthy(xal_t21_in_bound_p(al_car(W), 1048576)) of
                        true ->
                            case al_truthy(xal_t21_coeffs_in_bound_p(al_nth(1, W), 1048576)) of
                                true ->
                                    case Signed of
                                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                        _ ->
                                            ((not al_null(al_nth(1, W))) orelse (al_car(W) >= 0))
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end
    end.

%% True when `x` is a length-indexed vector type `(vec T L)` / `(!vec T L)` / `(&vec T L)` or packed `(f64-vec L)` etc.
% -spec xal_t21_vec_form_p(any()) -> boolean().
xal_t21_vec_form_p(X) ->
    case ((is_list(X) andalso X =/= []) andalso
        al_truthy(xal_xif_proper_list_p(X)) andalso
        is_atom(al_car(X)) andalso
        (not al_null(al_car(X)))) of
        true ->
            Hs = string:lowercase(al_str(al_car(X))),
            N = xal_list_len(X),
            case case al_truthy(xal_t21_vec_head_p(Hs)) of true -> (N =:= 3); false -> nil end of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case al_truthy(xal_t21_lenvec_head_p(Hs)) of true -> (N =:= 2); false -> nil end
            end;
        false -> nil
    end.

%% Length slot of a validated `xal-t21-vec-form-p` vector type.
xal_t21_vec_len_of(X) ->
    case (xal_list_len(X) =:= 3) of
        true -> al_nth(2, X);
        false -> al_nth(1, X)
    end.

%% Validates the length slot of a length-indexed vector type (bounded literal, valid length var, or linear expression).
% -spec xal_t21_vec_type_ok_p(any()) -> boolean().
xal_t21_vec_type_ok_p(X) ->
    L = xal_t21_vec_len_of(X),
    case al_truthy(xal_t21_int_lit_p(L)) of
        true -> ((L >= 0) andalso (L =< 1048576));
        false -> case is_atom(L) of
            true -> (not al_null(xal_t21_len_sym_name(L)));
            false -> case (is_list(L) andalso L =/= []) of
                true -> xal_t21_vlin_ok_p(L, nil);
                false -> nil
            end
        end
    end.

%% Pushes the element type of a 3-element `(vec T L)` form onto `rem` for nested stub validation.
xal_t21_vec_push_types(X, Rem) ->
    case (xal_list_len(X) =:= 3) of
        true -> al_cons(al_nth(1, X), Rem);
        false -> Rem
    end.

%% Enforces C9 on record items in XIF1 stubs: no direct record field may carry a compound length vector type.
% -spec xal_t21_rec_fields_ok_p(any()) -> boolean().
xal_t21_rec_fields_ok_p(Items) ->
    case (not (is_list(Items) andalso Items =/= [])) of
        true -> true;
        false -> case (is_atom(al_car(Items)) andalso
            (not al_null(al_car(Items))) andalso
            (string:lowercase(al_str(al_car(Items))) =:= "&open")) of
            true -> true;
            false -> It = al_car(Items),
            Fty = case (not ((is_list(It) andalso It =/= []) andalso al_pairp(al_cdr(It)))) of
                true -> nil;
                false -> case al_pairp(al_cdr(al_cdr(It))) of
                    true -> al_nth(2, It);
                    false -> al_nth(1, It)
                end
            end,
            case (al_truthy(xal_t21_vec_form_p(Fty)) andalso al_pairp(xal_t21_vec_len_of(Fty))) of
                true -> nil;
                false -> xal_t21_rec_fields_ok_p(al_cdr(Items))
            end
        end
    end.

%% Canonical XIF1 feature marker string for Wave-T21.
% -spec xal_t21_marker_str() -> string().
xal_t21_marker_str() ->
    "(__xa_xif_feat \"t21\")".

%% Validates and reports whether a descriptor string carries an internal `#L:` compound length suffix.
% -spec xal_t21_desc_str_p(string()) -> boolean().
xal_t21_desc_str_p(S) ->
    Idx = string_find(S, "#L:", 0),
    case (Idx < 0) of
        true -> nil;
        false ->
            R = al_try_parse_lisp(al_sub(S, al_wrap((Idx + 3)), al_len(S))),
            case (al_at(R, 0) =:= ok) of
                true ->
                    case al_pairp(al_at(R, 1)) of
                        true ->
                            case al_null(al_cdr(al_at(R, 1))) of
                                true ->
                                    xal_t21_vlin_ok_p(al_car(al_at(R, 1)), true);
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end
    end.

%% Walks a type worklist, returning true when any Pillar C compound length or `#L:` descriptor appears.
% -spec xal_t21_types_need_p(any(), integer()) -> boolean().
xal_t21_types_need_p(Stk, N) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> nil;
        false -> case (N > 100000) of
            true -> error("XIF1: length feature scan exceeds the type budget");
            false -> case is_list(al_car(Stk)) of
                true -> case (string_find(al_car(Stk), "#L:", 0) >= 0) of
                    true -> true;
                    false -> xal_t21_types_need_p(al_cdr(Stk), al_wrap((N + 1)))
                end;
                false -> case (not (al_pairp(al_car(Stk)) andalso al_truthy(xal_xif_proper_list_p(al_car(Stk))))) of
                    true -> xal_t21_types_need_p(al_cdr(Stk), al_wrap((N + 1)));
                    false -> case (not (is_atom(al_car(al_car(Stk))) andalso (not al_null(al_car(al_car(Stk)))))) of
                        true -> xal_t21_types_need_p(xal_xif_push_elems(al_car(Stk), al_cdr(Stk)), al_wrap((N + 1)));
                        false -> X = al_car(Stk),
                        Rem = al_cdr(Stk),
                        Hs = string:lowercase(al_str(al_car(X))),
                        case (Hs =:= "quote") of
                            true -> xal_t21_types_need_p(Rem, al_wrap((N + 1)));
                            false -> case al_truthy(xal_t21_vec_form_p(X)) of
                                true -> case al_pairp(xal_t21_vec_len_of(X)) of
                                    true -> true;
                                    false -> xal_t21_types_need_p(xal_t21_vec_push_types(X, Rem), al_wrap((N + 1)))
                                end;
                                false -> case ((Hs =:= "record") orelse (Hs =:= "!record") orelse (Hs =:= "&record")) of
                                    true -> xal_t21_types_need_p(xal_xif_rec_push_types(al_cdr(X), Rem), al_wrap((N + 1)));
                                    false -> case ((Hs =:= "fn") andalso al_pairp(al_cdr(X)) andalso al_pairp(al_cdr(al_cdr(X)))) of
                                        true -> Rem1 = al_cons(al_nth(2, X), Rem),
                                        xal_t21_types_need_p(
                                            case al_truthy(xal_xif_proper_list_p(al_nth(1, X))) of
                                                true -> (al_nth(1, X) ++ Rem1);
                                                false -> Rem1
                                            end,
                                            al_wrap((N + 1))
                                        );
                                        false -> case ((Hs =:= "dyn") andalso al_pairp(al_cdr(X)) andalso al_pairp(al_nth(1, X))) of
                                            true -> xal_t21_types_need_p(xal_t18_dyn_push_types(X, Rem), al_wrap((N + 1)));
                                            false -> xal_t21_types_need_p(xal_xif_push_elems(al_cdr(X), Rem), al_wrap((N + 1)))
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

%% Collects `:where` constraint type arguments from a generic `def` header tail onto `acc`.
xal_t21_where_types(Xs, Acc) ->
    case (not (is_list(Xs) andalso Xs =/= [])) of
        true -> Acc;
        false -> case (is_atom(al_car(Xs)) andalso
            (not al_null(al_car(Xs))) andalso
            (string:lowercase(al_str(al_car(Xs))) =:= ":where")) of
            true -> (al_cdr(Xs) ++ Acc);
            false -> xal_t21_where_types(al_cdr(Xs), Acc)
        end
    end.

%% Extracts declared parameter types, return type, and `:where` constraint types from one `def`/`defun` form.
xal_t21_def_types(F, Acc) ->
    case (not ((is_list(F) andalso F =/= []) andalso al_pairp(al_cdr(F)) andalso al_pairp(al_cdr(al_cdr(F))))) of
        true -> Acc;
        false ->
            Hdr = al_nth(1, F),
            A1 = case (is_list(Hdr) andalso Hdr =/= []) of
                true -> xal_t21_where_types(al_cdr(Hdr), Acc);
                false -> Acc
            end,
            A2 = xal_xif_stub_param_types(al_nth(2, F), A1),
            Tail = al_cdr(al_cdr(al_cdr(F))),
            case ((is_list(Tail) andalso Tail =/= []) andalso
                is_atom(al_car(Tail)) andalso
                (al_str(al_car(Tail)) =:= "->") andalso
                al_pairp(al_cdr(Tail))) of
                true -> al_cons(al_nth(1, Tail), A2);
                false -> A2
            end
    end.

%% Collects parameter and return types from `__xa_trait_meta` / `__xa_trait_meta2` method tuples.
xal_t21_tmethods_types(Ms, Acc) ->
    case (not (is_list(Ms) andalso Ms =/= [])) of
        true -> Acc;
        false ->
            M = al_car(Ms),
            xal_t21_tmethods_types(
                al_cdr(Ms),
                case ((is_list(M) andalso M =/= []) andalso al_pairp(al_cdr(M)) andalso al_pairp(al_cdr(al_cdr(M)))) of
                    true -> xal_xif_stub_param_types(al_nth(1, M), al_cons(al_nth(2, M), Acc));
                    false -> Acc
                end
            )
    end.

%% Collects associated-type RHS types from `__xa_impl_meta2` bindings.
xal_t21_binds_types(Bs, Acc) ->
    case (not (is_list(Bs) andalso Bs =/= [])) of
        true -> Acc;
        false ->
            xal_t21_binds_types(
                al_cdr(Bs),
                case (al_pairp(al_car(Bs)) andalso al_pairp(al_cdr(al_car(Bs)))) of
                    true -> al_cons(al_nth(1, al_car(Bs)), Acc);
                    false -> Acc
                end
            )
    end.

%% Collects descriptor codes and raw field types from `__xa_data_meta` variants.
xal_t21_data_types(Vmeta, Rawvars, Acc) ->
    case (is_list(Vmeta) andalso Vmeta =/= []) of
        true -> V = al_car(Vmeta),
        xal_t21_data_types(
            al_cdr(Vmeta),
            Rawvars,
            case ((is_list(V) andalso V =/= []) andalso (xal_list_len(V) >= 4) andalso al_pairp(al_nth(3, V))) of
                true -> (al_nth(3, V) ++ Acc);
                false -> Acc
            end
        );
        false -> case (is_list(Rawvars) andalso Rawvars =/= []) of
            true -> V_1 = al_car(Rawvars),
            xal_t21_data_types(
                nil,
                al_cdr(Rawvars),
                case ((is_list(V_1) andalso V_1 =/= []) andalso al_pairp(al_cdr(V_1))) of
                    true -> (al_cdr(V_1) ++ Acc);
                    false -> Acc
                end
            );
            false -> Acc
        end
    end.

%% Collects signature types from a template's `def` forms and `links` stubs.
xal_t21_defs_links_types(Defs, Links, Acc) ->
    case (is_list(Defs) andalso Defs =/= []) of
        true -> xal_t21_defs_links_types(al_cdr(Defs), Links, xal_t21_def_types(al_car(Defs), Acc));
        false -> case (is_list(Links) andalso Links =/= []) of
            true -> E = al_car(Links),
            xal_t21_defs_links_types(
                nil,
                al_cdr(Links),
                case ((is_list(E) andalso E =/= []) andalso (xal_list_len(E) >= 6) andalso al_pairp(al_nth(5, E))) of
                    true -> xal_t21_def_types(al_nth(5, E), Acc);
                    false -> Acc
                end
            );
            false -> Acc
        end
    end.

%% Extracts the type-position worklist of a parsed XIF1 metadata record `f`.
xal_t21_meta_form_types(F) ->
    H = string:lowercase(al_str(al_car(F))),
    Ml = xal_list_len(F),
    case (H =:= "__xa_type_meta") of
        true -> A0 = case (Ml >= 5) of
            true -> [al_nth(4, F)];
            false -> nil
        end,
        case ((Ml =:= 6) andalso
            al_pairp(al_nth(5, F)) andalso
            is_atom(al_car(al_nth(5, F))) andalso
            (string:lowercase(al_str(al_car(al_nth(5, F)))) =:= "ctr") andalso
            al_pairp(al_cdr(al_nth(5, F)))) of
            true -> al_cons(al_nth(1, al_nth(5, F)), A0);
            false -> A0
        end;
        false -> case (H =:= "__xa_struct_meta") of
            true -> A0_1 = case ((Ml >= 4) andalso al_pairp(al_nth(3, F))) of
                true -> al_nth(3, F);
                false -> nil
            end,
            case ((Ml >= 6) andalso al_pairp(al_nth(5, F))) of
                true -> (al_nth(5, F) ++ A0_1);
                false -> A0_1
            end;
            false -> case (H =:= "__xa_data_meta") of
                true -> xal_t21_data_types(
                    case (Ml >= 4) of
                        true -> al_nth(3, F);
                        false -> nil
                    end,
                    case (Ml >= 7) of
                        true -> al_nth(6, F);
                        false -> nil
                    end,
                    nil
                );
                false -> case ((H =:= "__xa_trait_meta") orelse (H =:= "__xa_trait_meta2")) of
                    true -> case (Ml >= 5) of
                        true -> xal_t21_tmethods_types(al_nth(4, F), nil);
                        false -> nil
                    end;
                    false -> case (H =:= "__xa_impl_meta2") of
                        true -> case (Ml >= 6) of
                            true -> xal_t21_binds_types(al_nth(5, F), nil);
                            false -> nil
                        end;
                        false -> case (H =:= "__xa_tgen_meta") of
                            true -> xal_t21_defs_links_types(
                                case (Ml >= 4) of
                                    true -> [al_nth(3, F)];
                                    false -> nil
                                end,
                                case (Ml >= 5) of
                                    true -> al_nth(4, F);
                                    false -> nil
                                end,
                                nil
                            );
                            false -> case (H =:= "__xa_pimpl_meta") of
                                true -> xal_t21_defs_links_types(
                                    case (Ml >= 7) of
                                        true -> al_nth(6, F);
                                        false -> nil
                                    end,
                                    case (Ml >= 8) of
                                        true -> al_nth(7, F);
                                        false -> nil
                                    end,
                                    nil
                                );
                                false -> case (H =:= "__xa_tdef_meta") of
                                    true -> xal_t21_defs_links_types(
                                        case (Ml >= 5) of
                                            true -> [al_nth(4, F)];
                                            false -> nil
                                        end,
                                        case (Ml >= 6) of
                                            true -> al_nth(5, F);
                                            false -> nil
                                        end,
                                        nil
                                    );
                                    false -> nil
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% True when one XIF1 `M` metadata text requires the `t21` marker (compound length or `#L:` descriptor).
% -spec xal_t21_meta_needs_marker_p(string()) -> boolean().
xal_t21_meta_needs_marker_p(M) ->
    case ((string_find(M, "vec", 0) < 0) andalso (string_find(M, "#L:", 0) < 0)) of
        true -> nil;
        false ->
            R = al_try_parse_lisp(M),
            case (not ((al_at(R, 0) =:= ok) andalso al_pairp(al_at(R, 1)) andalso al_pairp(al_car(al_at(R, 1))))) of
                true -> nil;
                false -> xal_t21_types_need_p(xal_t21_meta_form_types(al_car(al_at(R, 1))), 0)
            end
    end.

%% True when one XIF1 `S` stub text requires the `t21` marker (compound length in parameter, return, or `:where` types).
% -spec xal_t21_stub_needs_marker_p(string()) -> boolean().
xal_t21_stub_needs_marker_p(Stub) ->
    case (string_find(Stub, "vec", 0) < 0) of
        true -> nil;
        false ->
            R = al_try_parse_lisp(Stub),
            case (not ((al_at(R, 0) =:= ok) andalso al_pairp(al_at(R, 1)) andalso al_pairp(al_car(al_at(R, 1))))) of
                true -> nil;
                false -> xal_t21_types_need_p(xal_t21_def_types(al_car(al_at(R, 1)), nil), 0)
            end
    end.

%% Scans an interface's metadata list for any record requiring the `t21` marker.
% -spec xal_t21_metas_need_marker_p(xal_strlist()) -> boolean().
xal_t21_metas_need_marker_p(Ms) ->
    case (Ms =:= nil orelse Ms =:= []) of
        true -> nil;
        false -> case al_truthy(xal_t21_meta_needs_marker_p(al_car(Ms))) of
            true -> true;
            false -> xal_t21_metas_need_marker_p(al_cdr(Ms))
        end
    end.

%% Scans an interface's parsed signature vector list for any stub requiring the `t21` marker.
% -spec xal_t21_sigs_need_marker_p(xal_veclist()) -> boolean().
xal_t21_sigs_need_marker_p(Sigs) ->
    case (Sigs =:= nil orelse Sigs =:= []) of
        true -> nil;
        false -> case al_truthy(xal_t21_stub_needs_marker_p(al_at(al_car(Sigs), 2))) of
            true -> true;
            false -> xal_t21_sigs_need_marker_p(al_cdr(Sigs))
        end
    end.

%% Validates every compound length and `#L:` descriptor string in a metadata type worklist.
% -spec xal_t21_types_valid_p(any(), integer()) -> boolean().
xal_t21_types_valid_p(Stk, N) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> true;
        false -> case (N > 100000) of
            true -> nil;
            false -> case is_list(al_car(Stk)) of
                true -> case (string_find(al_car(Stk), "#L:", 0) >= 0) of
                    true ->
                        case al_truthy(xal_t21_desc_str_p(al_car(Stk))) of
                            true ->
                                xal_t21_types_valid_p(al_cdr(Stk), al_wrap((N + 1)));
                            false -> nil
                        end;
                    false -> xal_t21_types_valid_p(al_cdr(Stk), al_wrap((N + 1)))
                end;
                false -> case (not (al_pairp(al_car(Stk)) andalso al_truthy(xal_xif_proper_list_p(al_car(Stk))))) of
                    true -> xal_t21_types_valid_p(al_cdr(Stk), al_wrap((N + 1)));
                    false -> case (not (is_atom(al_car(al_car(Stk))) andalso (not al_null(al_car(al_car(Stk)))))) of
                        true -> xal_t21_types_valid_p(xal_xif_push_elems(al_car(Stk), al_cdr(Stk)), al_wrap((N + 1)));
                        false -> X = al_car(Stk),
                        Rem = al_cdr(Stk),
                        Hs = string:lowercase(al_str(al_car(X))),
                        case (Hs =:= "quote") of
                            true -> xal_t21_types_valid_p(Rem, al_wrap((N + 1)));
                            false -> case al_truthy(xal_t21_vec_form_p(X)) of
                                true -> case al_truthy(xal_t21_vec_type_ok_p(X)) of
                                    true ->
                                        xal_t21_types_valid_p(xal_t21_vec_push_types(X, Rem), al_wrap((N + 1)));
                                    false -> nil
                                end;
                                false -> case ((Hs =:= "record") orelse (Hs =:= "!record") orelse (Hs =:= "&record")) of
                                    true -> case al_truthy(xal_t21_rec_fields_ok_p(al_cdr(X))) of
                                        true ->
                                            xal_t21_types_valid_p(xal_xif_rec_push_types(al_cdr(X), Rem), al_wrap((N + 1)));
                                        false -> nil
                                    end;
                                    false -> case ((Hs =:= "fn") andalso al_pairp(al_cdr(X)) andalso al_pairp(al_cdr(al_cdr(X)))) of
                                        true -> Rem1 = al_cons(al_nth(2, X), Rem),
                                        xal_t21_types_valid_p(
                                            case al_truthy(xal_xif_proper_list_p(al_nth(1, X))) of
                                                true -> (al_nth(1, X) ++ Rem1);
                                                false -> Rem1
                                            end,
                                            al_wrap((N + 1))
                                        );
                                        false -> case ((Hs =:= "dyn") andalso al_pairp(al_cdr(X)) andalso al_pairp(al_nth(1, X))) of
                                            true -> xal_t21_types_valid_p(xal_t18_dyn_push_types(X, Rem), al_wrap((N + 1)));
                                            false -> xal_t21_types_valid_p(xal_xif_push_elems(al_cdr(X), Rem), al_wrap((N + 1)))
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

%% Validates Pillar C compound lengths and `#L:` descriptors across every metadata text in `ms`.
% -spec xal_t21_metas_vlin_ok_p(xal_strlist()) -> boolean().
xal_t21_metas_vlin_ok_p(Ms) ->
    case (Ms =:= nil orelse Ms =:= []) of
        true -> true;
        false -> case ((string_find(al_car(Ms), "vec", 0) < 0) andalso (string_find(al_car(Ms), "#L:", 0) < 0)) of
            true -> xal_t21_metas_vlin_ok_p(al_cdr(Ms));
            false -> R = al_try_parse_lisp(al_car(Ms)),
            case (al_at(R, 0) =:= ok) of
                true ->
                    case al_pairp(al_at(R, 1)) of
                        true ->
                            case al_pairp(al_car(al_at(R, 1))) of
                                true ->
                                    case al_truthy(xal_t21_types_valid_p(xal_t21_meta_form_types(al_car(al_at(R, 1))), 0)) of
                                        true ->
                                            xal_t21_metas_vlin_ok_p(al_cdr(Ms));
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end
        end
    end.

%% Interface-level Wave-T21 gate: validates Pillar C metadata grammar and enforces `(__xa_xif_feat "t21")` when needed.
% -spec xal_t21_iface_ok_p(xal_strlist(), xal_veclist()) -> boolean().
xal_t21_iface_ok_p(Metas, Sigs) ->
    case al_truthy(xal_t21_metas_vlin_ok_p(Metas)) of
        true ->
            case al_truthy(xal_t15_member_p(xal_t21_marker_str(), Metas)) of
                true -> true;
                false ->
                    (not (al_truthy(xal_t21_metas_need_marker_p(Metas)) orelse
    al_truthy(xal_t21_sigs_need_marker_p(Sigs))))
            end;
        false -> nil
    end.

%% Classifies one producer interface record: `2` (has `t21` marker), `1` (valid without `t21`), or `-1` (missing `t21`).
% -spec xal_t21_producer_status(list()) -> integer().
xal_t21_producer_status(Rec) ->
    Metas = al_at(Rec, 1),
    Sigs = al_at(Rec, 2),
    case al_truthy(xal_t15_member_p(xal_t21_marker_str(), Metas)) of
        true -> 2;
        false -> case (al_truthy(xal_t21_metas_need_marker_p(Metas)) orelse
            al_truthy(xal_t21_sigs_need_marker_p(Sigs))) of
            true -> -1;
            false -> 1
        end
    end.

%% Builds the per-producer Wave-T21 status cache (`idx -> 1|2|-1`) stored in `ictx` slot 6.
% -spec xal_t21_status_map(xal_idxvecmap(), xal_intlist(), xal_idxintmap()) -> xal_idxintmap().
xal_t21_status_map(Imap, Ks, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Acc;
        false ->
            U = al_car(Ks),
            Rec = maps:get(U, Imap, nil),
            xal_t21_status_map(
                Imap,
                al_cdr(Ks),
                al_put(Acc, U, case al_truthy(Rec) of
                    true -> xal_t21_producer_status(Rec);
                    false -> 1
                end)
            )
    end.

%% Formats the exact Section 7.1 missing-marker diagnostic for producer unit `u`.
% -spec xal_t21_missing_err(integer()) -> string().
xal_t21_missing_err(U) ->
    ("cross-unit interface of " ++ al_str(U) ++ " uses Wave-T21 records without the t21 marker").

%% Validates producer `u` directly against `imap` before flattening metadata, raising on a missing `t21` marker.
% -spec xal_t21_chk_producer(integer(), xal_idxvecmap()) -> boolean().
xal_t21_chk_producer(U, Imap) ->
    Rec = maps:get(U, Imap, nil),
    case (al_truthy(Rec) andalso (xal_t21_producer_status(Rec) =:= -1)) of
        true -> error(xal_t21_missing_err(U));
        false -> true
    end.

%% Validates producer `u` using the cached status map in `ictx` slot 6 (or `imap`), raising on a missing `t21` marker.
% -spec xal_t21_chk_producer_ctx(integer(), list()) -> boolean().
xal_t21_chk_producer_ctx(U, Ictx) ->
    Stmap = al_vec_get_or(Ictx, 6, nil),
    case (Stmap =:= nil orelse Stmap =:= []) of
        true -> xal_t21_chk_producer(U, al_at(Ictx, 0));
        false -> case (al_map_get_or(Stmap, U, 1) =:= -1) of
            true -> error(xal_t21_missing_err(U));
            false -> true
        end
    end.

%% True when producer `u`'s interface carries `(__xa_xif_feat "t21")`.
% -spec xal_t21_producer_has_marker_p(integer(), list()) -> boolean().
xal_t21_producer_has_marker_p(U, Ictx) ->
    Stmap = al_vec_get_or(Ictx, 6, nil),
    case (Stmap =:= nil orelse Stmap =:= []) of
        true ->
            Rec = maps:get(U, al_at(Ictx, 0), nil),
            case (not (Rec =:= nil orelse Rec =:= [])) of
                true ->
                    xal_t15_member_p(xal_t21_marker_str(), al_at(Rec, 1));
                false -> nil
            end;
        false -> (al_map_get_or(Stmap, U, 1) =:= 2)
    end.

%% Partitions sorted signature names by their producing unit index, adding every signature producer to `pset`.
% -spec xal_t21_group_sigs(xal_strlist(), xal_vecmap(), xal_idxset(), #{integer() => xal_strlist()}) -> any().
xal_t21_group_sigs(Snames, Smap, Pset, Psigs) ->
    case (Snames =:= nil orelse Snames =:= []) of
        true -> al_cons(Pset, Psigs);
        false ->
            Nm = al_car(Snames),
            Rec = maps:get(Nm, Smap, nil),
            U = al_at(Rec, 0),
            xal_t21_group_sigs(
                al_cdr(Snames),
                Smap,
                al_put(Pset, U, true),
                al_put(Psigs, U, al_cons(Nm, al_map_get_or(Psigs, U, nil)))
            )
    end.

%% Emits `(xif-unit <idx> <t21-p>)` followed by that producer's metadata and sorted signatures for each producer in `pids`.
% -spec xal_t21_emit_groups(xal_intlist(), xal_idxset(), #{integer() => xal_strlist()}, list(), xal_strlist()) -> xal_strlist().
xal_t21_emit_groups(Pids, Mset, Psigs, Ictx, Acc) ->
    case (Pids =:= nil orelse Pids =:= []) of
        true -> Acc;
        false ->
            U = al_car(Pids),
            _Chk = xal_t21_chk_producer_ctx(U, Ictx),
            Imap = al_at(Ictx, 0),
            Smap = al_at(Ictx, 2),
            UmRev = case maps:is_key(U, Mset) of
                true -> xal_xif_meta_items_one(al_at(maps:get(U, Imap, nil), 1), nil);
                false -> nil
            end,
            UsRev = xal_xif_sig_items(lists:reverse(al_map_get_or(Psigs, U, nil)), Smap, nil),
            case ((UmRev =:= nil orelse UmRev =:= []) andalso (UsRev =:= nil orelse UsRev =:= [])) of
                true -> xal_t21_emit_groups(al_cdr(Pids), Mset, Psigs, Ictx, Acc);
                false ->
                    Hdr = ("(xif-unit " ++ al_str(U) ++ case al_truthy(xal_t21_producer_has_marker_p(U, Ictx)) of
    true -> " t)\n";
    false -> " nil)\n"
end),
                    xal_t21_emit_groups(al_cdr(Pids), Mset, Psigs, Ictx, (UsRev ++ (UmRev ++ al_cons(Hdr, Acc))))
            end
    end.

%% Shared producer-grouped serializer for `xal-xif-meta-text-for` (phase-2 metadata imports; pins stay outside groups).
% -spec xal_t21_meta_text_for(xal_idxset(), list()) -> string().
xal_t21_meta_text_for(Mods, Ictx) ->
    Pids = xal_xif_sort_fx(maps:keys(Mods)),
    Items = case (Pids =:= nil orelse Pids =:= []) of
        true -> nil;
        false -> xal_t21_emit_groups(Pids, Mods, #{}, Ictx, nil)
    end,
    case (Items =:= nil orelse Items =:= []) of
        true -> "";
        false -> bytes_concat(al_cons("(", (lists:reverse(Items) ++ [")\n"])))
    end.

%% Shared producer-grouped serializer for `xal-xif-text-of` (both metadata and signatures grouped per producer; `xif-ustd` outside).
% -spec xal_t21_text_of(xal_idxset(), xal_strlist(), xal_strlist(), list()) -> string().
xal_t21_text_of(Mods, Snames, UItems, Ictx) ->
    Sg = xal_t21_group_sigs(Snames, al_at(Ictx, 2), Mods, #{}),
    Pids = xal_xif_sort_fx(maps:keys(al_car(Sg))),
    GItems = case (Pids =:= nil orelse Pids =:= []) of
        true -> nil;
        false -> xal_t21_emit_groups(Pids, Mods, al_cdr(Sg), Ictx, nil)
    end,
    case ((GItems =:= nil orelse GItems =:= []) andalso (UItems =:= nil orelse UItems =:= [])) of
        true -> "";
        false -> bytes_concat(al_cons("(", (lists:reverse(GItems) ++ (lists:reverse(UItems) ++ [")\n"]))))
    end.

%% Verifies linear-length grammar, budgets, canonical bounds, record C9 rejection, and `t21` marker validation.
% -spec xal_t21_st_grammar() -> string() | nil.
xal_t21_st_grammar() ->
    OkStubs = [
        "(def (f n) ((v (vec i64 (+ 1 n)))) -> (vec i64 (+ 1 n)) nil)",
        "(def (f m n) ((a (vec i64 m)) (b (vec i64 n))) -> (vec i64 (- (+ m n) 1)) nil)",
        "(def (f n) ((v (f64-vec (* 1048576 n)))) -> (f64-vec (- (+ 1048576 n) 1048576)) nil)",
        "(def (f a b c d e f g h) ((v (vec i64 (+ 1 a b c d e f (+ g h))))) -> i64 nil)",
        "(def (f n) ((a (&vec i64 (+ 1 n))) (b (!i64-vec (+ 1 (* 2 n))))) -> (i64-vec (- 0 n)) nil)"
    ],
    BadStubs = [
        "(def (f m n) ((v (vec i64 (* m n)))) -> i64 nil)",
        "(def (f n) ((v (vec i64 (/ n 2)))) -> i64 nil)",
        "(def (f n) ((v (vec i64 (- 1 2)))) -> i64 nil)",
        "(def (f n) ((v (vec i64 (+ -1 n)))) -> i64 nil)",
        "(def (f n) ((v (f64-vec (* 1048576 (* 2 n))))) -> i64 nil)",
        "(def (f a b c d e f g h) ((v (vec i64 (+ 1 a b c d e f g h)))) -> i64 nil)",
        "(def (f a b c d e f g h i) ((v (vec i64 (+ a b c d e f g (+ h i))))) -> i64 nil)",
        "(def (f n) ((v (vec i64 (+ 1 (+ 1 (+ 1 (+ 1 (+ 1 (+ 1 (+ 1 (+ 1 n))))))))))) -> i64 nil)",
        "(def (f n) ((r (record (:v (vec i64 (+ 1 n)))))) -> i64 nil)"
    ],
    case (not (al_truthy(xal_xif_valid_meta_p("(__xa_xif_feat \"t21\")")) andalso
        (not al_truthy(xal_xif_valid_meta_p("(__xa_xif_feat \"t99\")"))) andalso
        al_null(xal_xif_meta_dup_key("(__xa_xif_feat \"t21\")")))) of
        true -> "Self-test failed: Wave-T21 feature marker validation or dup key";
        false -> case (not al_truthy(xal_t21_st_all_stubs_p(OkStubs, true))) of
            true -> "Self-test failed: XIF1 rejected a valid Pillar C linear-length stub";
            false -> case (not al_truthy(xal_t21_st_all_stubs_p(BadStubs, nil))) of
                true -> "Self-test failed: XIF1 accepted an invalid Pillar C linear-length stub";
                false -> nil
            end
        end
    end.

%% Checks that every stub in `xs` matches expected validity `want`.
% -spec xal_t21_st_all_stubs_p(xal_strlist(), boolean()) -> boolean().
xal_t21_st_all_stubs_p(Xs, Want) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case (xal_xif_valid_stub_p("f", al_car(Xs)) =:= Want) of
            true -> xal_t21_st_all_stubs_p(al_cdr(Xs), Want);
            false -> nil
        end
    end.

%% True when an `xa-try` result trapped with an error message containing `needle`.
% -spec xal_t21_st_err_has_p(any(), string()) -> boolean().
xal_t21_st_err_has_p(Res, Needle) ->
    ((not (al_at(Res, 0) =:= ok)) andalso
        is_list(al_at(Res, 1)) andalso
        (string_find(al_at(Res, 1), Needle, 0) >= 0)).

%% Verifies `xal-xif-parse`, per-producer selection/flattening checks, `xif-unit` grouping, and pins outside groups.
% !caps: !try
% -spec xal_t21_st_provenance() -> string() | nil.
xal_t21_st_provenance() ->
    StT21 = "(def (grow n) ((v (f64-vec n))) -> (f64-vec (+ 1 n)) nil)",
    StPlain = "(def (idv n) ((v (f64-vec n))) -> (f64-vec n) nil)",
    MT21 = "(__xa_type_meta \"vplus\" 1 (\"n\") (f64-vec (+ 1 n)))",
    MT21Feat = xal_t21_marker_str(),
    XifOk = bytes_concat(["XIF1\nT\nM ", MT21Feat, "\nS grow 1 ", StT21, "\n"]),
    XifNoS = bytes_concat(["XIF1\nT\nS grow 1 ", StT21, "\n"]),
    XifNoM = bytes_concat(["XIF1\nT vplus\nM ", MT21, "\n"]),
    XifBadM = bytes_concat(
        [
            "XIF1\nT vplus\nM ",
            MT21Feat,
            "\nM (__xa_type_meta \"vplus\" 1 (\"n\") (f64-vec (* 1048576 (* 2 n))))\n"
        ]
    ),
    RA = al_vec([nil, [MT21Feat], [al_vec(["grow", 1, StT21])]]),
    RBBad = al_vec([
        nil,
        nil,
        [al_vec(["grow2", 1, "(def (grow2 n) ((v (f64-vec n))) -> (f64-vec (+ 1 n)) nil)"])]
    ]),
    RBOk = al_vec([nil, nil, [al_vec(["idv", 1, StPlain])]]),
    RMOk = al_vec([["vplus"], [MT21Feat, MT21], nil]),
    RMBad = al_vec([["vplus"], [MT21], nil]),
    ImapAb = al_put(al_put(al_put(#{}, 0, RA), 1, RBOk), 2, al_vec([nil, nil, nil])),
    ImapBa = al_put(al_put(al_put(#{}, 0, RBOk), 1, RA), 2, al_vec([nil, nil, nil])),
    ImapBadAb = al_put(al_put(al_put(#{}, 0, RA), 1, RBBad), 2, al_vec([nil, nil, nil])),
    ImapBadBa = al_put(al_put(al_put(#{}, 0, RBBad), 1, RA), 2, al_vec([nil, nil, nil])),
    ImapMOk = al_put(al_put(#{}, 0, RMOk), 1, al_vec([nil, nil, nil])),
    ImapMBad = al_put(al_put(#{}, 0, RMBad), 1, al_vec([nil, nil, nil])),
    IctxAb = xal_xif_context(ImapAb, 3, al_put(#{}, "vec-get-or", true)),
    IctxBa = xal_xif_context(ImapBa, 3, al_put(#{}, "vec-get-or", true)),
    IctxBadAb = xal_xif_context(ImapBadAb, 3, #{}),
    IctxBadBa = xal_xif_context(ImapBadBa, 3, #{}),
    IctxMOk = xal_xif_context(ImapMOk, 2, #{}),
    IctxMBad = xal_xif_context(ImapMBad, 2, #{}),
    Cbin = bytes_concat([bytes_u32(4), "grow", bytes_u32(3), "idv", bytes_u32(10), "vec-get-or"]),
    CbinBad = bytes_concat([bytes_u32(4), "grow", bytes_u32(5), "grow2"]),
    CbinM = bytes_concat([bytes_u32(5), "vplus"]),
    TxtAb = xal_xif_text_for(2, Cbin, "", "", IctxAb),
    TxtBa = xal_xif_text_for(2, Cbin, "", "", IctxBa),
    MtxtOk = xal_xif_items_with_pins(
        xal_xif_meta_text_for(1, CbinM, "", "", IctxMOk),
        "(xif-meta (__xa_data_base \"d\" 1000))"
    ),
    Want = "uses Wave-T21 records without the t21 marker",
    ErrBadAb = al_try(fun() -> xal_xif_text_for(2, CbinBad, "", "", IctxBadAb) end),
    ErrBadBa = al_try(fun() -> xal_xif_text_for(2, CbinBad, "", "", IctxBadBa) end),
    ErrMBad = al_try(fun() -> xal_xif_meta_text_for(1, CbinM, "", "", IctxMBad) end),
    ErrMiBad = al_try(fun() -> xal_xif_meta_items([0], ImapMBad, nil) end),
    ErrSelBad = al_try(fun() -> xal_xif_add_sig("grow2", 2, IctxBadAb, #{}) end),
    case al_truthy(xal_err_of(xal_xif_parse(XifOk))) of
        true -> "Self-test failed: XIF1 rejected valid Pillar C interface with t21 marker";
        false -> case (not (al_truthy(xal_err_of(xal_xif_parse(XifNoS))) andalso
            al_truthy(xal_err_of(xal_xif_parse(XifNoM))) andalso
            al_truthy(xal_err_of(xal_xif_parse(XifBadM))))) of
            true -> "Self-test failed: XIF1 accepted missing t21 marker or malformed Pillar C metadata";
            false -> case ((string_find(TxtAb, "(xif-unit 0 t)\n(xif-sig \"grow\" 1 ", 0) < 0) orelse
                (string_find(TxtAb, "(xif-unit 1 nil)\n(xif-sig \"idv\" 1 ", 0) < 0) orelse
                (string_find(TxtAb, "(xif-ustd \"vec-get-or\")", 0) < 0) orelse
                (string_find(TxtBa, "(xif-unit 0 nil)\n(xif-sig \"idv\" 1 ", 0) < 0) orelse
                (string_find(TxtBa, "(xif-unit 1 t)\n(xif-sig \"grow\" 1 ", 0) < 0)) of
                true -> "Self-test failed: producer-grouped xif-unit serialization mismatch in AB/BA order";
                false -> case ((string_find(MtxtOk, "(xif-unit 0 t)\n", 0) < 0) orelse
                    (string_find(MtxtOk, "(xif-meta (__xa_data_base \"d\" 1000)))", 0) < 0)) of
                    true -> "Self-test failed: phase-2 xal-xif-meta-text-for missing xif-unit boundary or trailing pin";
                    false -> case (not (al_truthy(xal_t21_st_err_has_p(ErrBadAb, Want)) andalso
                        al_truthy(xal_t21_st_err_has_p(ErrBadBa, Want)) andalso
                        al_truthy(xal_t21_st_err_has_p(ErrMBad, Want)) andalso
                        al_truthy(xal_t21_st_err_has_p(ErrMiBad, Want)) andalso
                        al_truthy(xal_t21_st_err_has_p(ErrSelBad, Want)))) of
                        true -> "Self-test failed: missing per-producer t21 marker was not rejected before selection/flattening";
                        false -> nil
                    end
                end
            end
        end
    end.

%% Runs all Wave-T21 Pillar C linker self-tests, returning the first failure message or nil.
% !caps: !try
% -spec xal_run_self_test_t21() -> string() | nil.
xal_run_self_test_t21() ->
    case xal_t21_st_grammar() of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case xal_t21_st_provenance() of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    begin
                        R = al_try(fun() -> xal_t21_types_need_p([[vec, i64, ['+', n, 1]]], 100001) end),
                        case ((al_at(R, 0) =:= err) andalso
                            (string_find(al_str(al_at(R, 1)), "exceeds the type budget", 0) >= 0)) of
                            true -> nil;
                            false -> "T21 XIF type walk must fail closed on budget exhaustion"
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

al_try_parse_lisp(S) when is_list(S) -> alien_rt:try_parse_lisp(S);
al_try_parse_lisp(_) -> erlang:error(badarg).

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

al_sub({al_vec, L}, I, J) -> {al_vec, lists:sublist(L, I + 1, J - I)};
al_sub(L, I, J) when is_list(L) -> lists:sublist(L, I + 1, J - I).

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

