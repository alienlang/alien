% [Alien pure view (erlang) | 101 fns, 0 structs | 2 effectful]
-module(alien_mod).
-export([xae_t12_quote_type_p/1, xae_t12_singleton_name/1, xae_t12_chk_singleton/1, xae_t12_singleton_pt/1, xae_t12_singleton_ok_p/2, xae_t12_lenvar_pt_p/1, xae_t12_lenvar_head/1, xae_t12_lenvar_var/1, xae_t12_lenvar_name/1, xae_t12_len_pfx/1, xae_t12_lenvar_pt/2, xae_t12_len_sym_p/1, xae_t12_chk_lenvar_scope/3, xae_t12_val_len/1, xae_t12_any_lenvar_p/1, xae_t12_lookup_lenvar/3, xae_t12_lenvar_loop/4, xae_t12_check_lenvars/3, xae_t12_rt_lenvar/3, xae_t12_refine_bad_head_p/1, xae_t12_all_pairs_p/1, xae_t12_binder_p/1, xae_t12_refine_shape_p/1, xae_t12_refine_base_p/3, xae_t12_refine_p/3, xae_t12_subst_sym/3, xae_t12_subst_preds/4, xae_t12_refine_merge/5, xae_t12_validate_refine/4, xae_t12_mod_refine_base_arity_p/5, xae_t12_mod_refine_base_p/3, xae_t12_maybe_refined_p/3, xae_t12_refine_of/3, xae_t12_preds_for/4, xae_t12_conj/1, xae_t12_values_ret_preds/5, xae_t12_ret_refine/3, xae_t12_check_typed_binder/4, xae_t12_check_bind_list/4, xae_t12_bind_ens_results/2, xae_t12_bind_ens_slots/3, xae_t12_field_reqs/4, xae_t12_field_upd_reqs/3, xae_t12_mem_p/2, xae_t12_missing/3, xae_t12_mems_name/2, xae_t12_singleton_members/2, xae_t12_static_ty/4, xae_t12_union_nom/2, xae_t12_case_keys/3, xae_t12_reject_quoted_key/1, xae_t12_chk_case_keys/4, xae_t12_key_names/2, xae_t12_chk_case_arms/3, xae_t12_env_ty/2, xae_t12_drop_mem/3, xae_t12_eq_pair/1, xae_t12_narrow_sym_ty/3, xae_t12_narrow_env/3, xae_t12_narrow_list/3, xae_t12_find_tparam_idx/3, xae_t12_expr_ty/5, xae_t12_collect_fsigs/2, xae_t12_raw_param_tys/2, xae_t12_walk_list/5, xae_t12_bind_one/5, xae_t12_bind_params/5, xae_t12_walk_def/5, xae_t12_walk_lambda/5, xae_t12_walk_let/6, xae_t12_walk_letstar_bnds/6, xae_t12_walk_bnd_inits/5, xae_t12_bind_bnds/4, xae_t12_walk_bind/5, xae_t12_walk_cl_bodies/6, xae_t12_walk_if/5, xae_t12_walk_cond/5, xae_t12_walk_case/5, xae_t12_walk_store/6, xae_t12_walk_sc/6, xae_t12_walk/5, xae_t12_field_refined_p/2, xae_t12_any_refined_field_p/2, xae_t12_collect_noms/3, xae_t12_add_nom/2, xae_t12_fv_lim/0, xae_t12_fv_binder_head_p/1, xae_t12_fv_opaque_head_p/1, xae_t12_fv_literal_sym_p/1, xae_t12_fv_bnd_name/1, xae_t12_fv_add_names/2, xae_t12_fv_push_inits/3, xae_t12_fv_push_body/3, xae_t12_fv_lam_body/1, xae_t12_fv_scan/4, xae_t12_fv_chk_preds/3, xae_t12_chk_alias_fv/3, xae_t12_names_alias/3, xae_t12_collect_ref_aliases/3, xae_t12_chk_aliases/3, xae_t12_static_program/2]).

%% Recognizes the reader's spelling of a singleton symbol literal type: `'ok` arrives as `(quote ok)`.
% -spec xae_t12_quote_type_p(any()) -> boolean().
xae_t12_quote_type_p(Texpr) ->
    ((is_list(Texpr) andalso Texpr =/= []) andalso
        is_atom(al_car(Texpr)) andalso
        (not al_null(al_car(Texpr))) andalso
        (string:lowercase(al_str(al_car(Texpr))) =:= "quote") andalso
        al_pairp(al_cdr(Texpr)) andalso
        al_null(al_cdr(al_cdr(Texpr)))).

%% Lowercase payload name of a singleton type, or nil when the quoted payload cannot inhabit one
%% (a list, string, number, or the reserved nil/t/_ spellings).
xae_t12_singleton_name(Texpr) ->
    P = al_car(al_cdr(Texpr)),
    case (is_atom(P) andalso (not (P =:= nil orelse P =:= []))) of
        true ->
            Low = string:lowercase(al_str(P)),
            case ((Low =:= "nil") orelse (Low =:= "t") orelse (Low =:= "_")) of
                true -> nil;
                false -> Low
            end;
        false -> nil
    end.

%% Validates a singleton symbol literal type, returning its lowercase name and rejecting every other payload.
xae_t12_chk_singleton(Texpr) ->
    Low = xae_t12_singleton_name(Texpr),
    case (Low =:= nil orelse Low =:= []) of
        true -> xae_raise(("Type error: invalid singleton symbol literal type " ++ xae_format_sexp(Texpr) ++ " (only a plain symbol inhabits a singleton)"));
        false -> Low
    end.

%% Runtime descriptor of a validated singleton symbol literal type.
% -spec xae_t12_singleton_pt(any()) -> string().
xae_t12_singleton_pt(Texpr) ->
    ("sym:" ++ xae_t12_chk_singleton(Texpr)).

%% Guard for a `sym:<name>` descriptor: only that one symbol inhabits it (symbols are case-insensitive).
% -spec xae_t12_singleton_ok_p(string(), any()) -> boolean().
xae_t12_singleton_ok_p(Pt, V) ->
    (is_atom(V) andalso
        (not (V =:= nil orelse V =:= [])) andalso
        (string:lowercase(al_str(V)) =:= al_sub(Pt, 4, al_len(Pt)))).

%% Recognizes a length-variable vector descriptor `xlen:<head>:<var>`, built for `(f64-vec N)` with a symbolic N.
% -spec xae_t12_lenvar_pt_p(any()) -> boolean().
xae_t12_lenvar_pt_p(Pt) ->
    case is_list(Pt) of true -> xae_str_pfx_p(Pt, "xlen:"); false -> nil end.

%% Container head name of a length-variable descriptor (`vec`, `f64-vec`, `u8-vec`, ...).
% -spec xae_t12_lenvar_head(string()) -> string().
xae_t12_lenvar_head(Pt) ->
    al_sub(Pt, 5, string_find(Pt, ":", 5)).

%% Length-variable name carried by a length-variable descriptor.
% -spec xae_t12_lenvar_var(string()) -> string().
xae_t12_lenvar_var(Pt) ->
    al_sub(Pt, al_wrap((string_find(Pt, ":", 5) + 1)), al_len(Pt)).

%% Readable spelling of a length-indexed vector type for guard diagnostics.
% -spec xae_t12_lenvar_name(string()) -> string().
xae_t12_lenvar_name(Pt) ->
    ("(" ++ xae_t12_lenvar_head(Pt) ++ " " ++ xae_t12_lenvar_var(Pt) ++ ")").

%% Descriptor prefix a resolved concrete length uses, per length-indexed family.
% -spec xae_t12_len_pfx(string()) -> string().
xae_t12_len_pfx(Hd) ->
    case (Hd =:= "vec") of
        true -> "vecn:";
        false -> xae_typed_vec_pfx(Hd)
    end.

%% Builds the erased length-variable descriptor for one length-indexed container head.
% -spec xae_t12_lenvar_pt(string(), any()) -> string().
xae_t12_lenvar_pt(Hd, X) ->
    ("xlen:" ++ Hd ++ ":" ++ string:lowercase(al_str(X))).

%% True for a length index spelled as a header type variable rather than an integer literal: a plain symbol that
%% is not a builtin type name, so `(vec i64 str)` keeps reporting its own arity error.
% -spec xae_t12_len_sym_p(any()) -> boolean().
xae_t12_len_sym_p(X) ->
    (is_atom(X) andalso
        (not (X =:= nil orelse X =:= [])) andalso
        (not (X =:= true)) andalso
        (not al_truthy(xae_sym_bang_p(X))) andalso
        (not al_truthy(xae_known_type_sym_p(X)))).

%% Rejects a symbolic length index that no enclosing generic header declares, so a typo never erases silently.
xae_t12_chk_lenvar_scope(X, Tpset, Texpr) ->
    case (al_truthy(xae_t12_len_sym_p(X)) andalso (not maps:is_key(string:lowercase(al_str(X)), Tpset))) of
        true -> xae_raise(("Type error: undeclared length variable " ++ string:lowercase(al_str(X)) ++ " in " ++ xae_format_sexp(Texpr)));
        false -> true
    end.

%% Element count of any length-indexed container value, or -1 when the value carries no length.
% -spec xae_t12_val_len(any()) -> integer().
xae_t12_val_len(V) ->
    case (is_tuple(V) andalso element(1, V) =:= al_vec) of
        true -> al_len(V);
        false -> case (is_tuple(V) andalso element(1, V) =:= al_vec) of
            true -> al_len(V);
            false -> case (is_tuple(V) andalso element(1, V) =:= al_vec) of
                true -> al_len(V);
                false -> case (is_tuple(V) andalso element(1, V) =:= al_vec) of
                    true -> al_len(V);
                    false -> case (is_tuple(V) andalso element(1, V) =:= al_vec) of
                        true -> al_len(V);
                        false -> case al_truthy(xae_plain_vec_p(V)) of
                            true -> al_len(V);
                            false -> -1
                        end
                    end
                end
            end
        end
    end.

%% True when any parameter descriptor carries a length variable; the only case the entry equality check runs.
% -spec xae_t12_any_lenvar_p(any()) -> boolean().
xae_t12_any_lenvar_p(Pts) ->
    case (is_list(Pts) andalso Pts =/= []) of
        true ->
            case xae_t12_lenvar_pt_p(al_car(Pts)) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    xae_t12_any_lenvar_p(al_cdr(Pts))
            end;
        false -> nil
    end.

%% Length bound to a length variable by the first parameter annotated with it, or -1 when none supplies one.
% -spec xae_t12_lookup_lenvar(string(), any(), any()) -> integer().
xae_t12_lookup_lenvar(Var, Pts, Vals) ->
    case ((Pts =:= nil orelse Pts =:= []) orelse (Vals =:= nil orelse Vals =:= [])) of
        true -> -1;
        false -> case (al_truthy(xae_t12_lenvar_pt_p(al_car(Pts))) andalso (xae_t12_lenvar_var(al_car(Pts)) =:= Var)) of
            true -> xae_t12_val_len(al_car(Vals));
            false -> xae_t12_lookup_lenvar(Var, al_cdr(Pts), al_cdr(Vals))
        end
    end.

%% Walks the parameter descriptors once, trapping as soon as two parameters sharing a length variable disagree.
% -spec xae_t12_lenvar_loop(any(), any(), any(), string()) -> any().
xae_t12_lenvar_loop(Pts, Vals, Seen, Cname) ->
    case ((Pts =:= nil orelse Pts =:= []) orelse (Vals =:= nil orelse Vals =:= [])) of
        true -> true;
        false -> case (not al_truthy(xae_t12_lenvar_pt_p(al_car(Pts)))) of
            true -> xae_t12_lenvar_loop(al_cdr(Pts), al_cdr(Vals), Seen, Cname);
            false -> Var = xae_t12_lenvar_var(al_car(Pts)),
            L = xae_t12_val_len(al_car(Vals)),
            Prev = maps:get(Var, Seen, nil),
            case (L < 0) of
                true -> xae_t12_lenvar_loop(al_cdr(Pts), al_cdr(Vals), Seen, Cname);
                false -> case (Prev =:= nil orelse Prev =:= []) of
                    true -> xae_t12_lenvar_loop(al_cdr(Pts), al_cdr(Vals), al_put(Seen, Var, L), Cname);
                    false -> case (Prev =:= L) of
                        true -> xae_t12_lenvar_loop(al_cdr(Pts), al_cdr(Vals), Seen, Cname);
                        false -> xae_raise(("Type error: length variable " ++ Var ++ " in " ++ Cname ++ ": expected " ++ al_str(Prev) ++ ", got " ++ al_str(L)))
                    end
                end
            end
        end
    end.

%% Entry guard enforcing that every parameter annotated with one length variable has the same length.
% -spec xae_t12_check_lenvars(any(), any(), string()) -> any().
xae_t12_check_lenvars(Pts, Vals, Cname) ->
    case al_truthy(xae_t12_any_lenvar_p(Pts)) of
        true -> xae_t12_lenvar_loop(Pts, Vals, #{}, Cname);
        false -> true
    end.

%% Resolves a `-> (f64-vec N)` return descriptor against the call's actual argument lengths so the exit guard
%% checks exactly the length the entry guard bound; every other return descriptor passes through untouched.
xae_t12_rt_lenvar(Rt, Pts, Vals) ->
    case (not al_truthy(xae_t12_lenvar_pt_p(Rt))) of
        true -> Rt;
        false ->
            Hd = xae_t12_lenvar_head(Rt),
            L = xae_t12_lookup_lenvar(xae_t12_lenvar_var(Rt), Pts, Vals),
            case (L < 0) of
                true -> Hd;
                false -> (xae_t12_len_pfx(Hd) ++ al_str(L))
            end
    end.

%% Heads that already spell a parameterized constructor or a quoted singleton, so they never base a refinement.
% -spec xae_t12_refine_bad_head_p(string()) -> boolean().
xae_t12_refine_bad_head_p(S) ->
    case xae_builtin_type_ctor_p(S) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case xae_typed_vec_head_p(S) of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    ((S =:= "quote") orelse (S =:= "record") orelse (S =:= "!record"))
            end
    end.

%% True when every element of a proper list is a pair, the shape each refinement predicate must have.
% -spec xae_t12_all_pairs_p(any()) -> boolean().
xae_t12_all_pairs_p(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case (not (is_list(Xs) andalso Xs =/= [])) of
            true -> nil;
            false -> case (not al_pairp(al_car(Xs))) of
                true -> nil;
                false -> xae_t12_all_pairs_p(al_cdr(Xs))
            end
        end
    end.

%% True for a usable refinement binder: a non-nil symbol that is not the reserved nil/t/_ spelling.
% -spec xae_t12_binder_p(any()) -> boolean().
xae_t12_binder_p(B) ->
    case is_atom(B) of
        true ->
            case (not (B =:= nil orelse B =:= [])) of
                true ->
                    begin
                        S = string:lowercase(al_str(B)),
                        ((not (S =:= "t")) andalso (not (S =:= "_")) andalso (not (S =:= "nil")))
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Shape-only refinement test for the `!`-annotation pre-pass, which has no declaration scope to consult.
% -spec xae_t12_refine_shape_p(any()) -> boolean().
xae_t12_refine_shape_p(Texpr) ->
    case (is_list(Texpr) andalso Texpr =/= []) of
        true ->
            case (xae_proper_list_len_loop(Texpr, 0) >= 3) of
                true ->
                    case is_atom(al_car(Texpr)) of
                        true ->
                            case (not al_null(al_car(Texpr))) of
                                true ->
                                    case (not al_truthy(xae_sym_bang_p(al_car(Texpr)))) of
                                        true ->
                                            case (not al_truthy(xae_t12_refine_bad_head_p(string:lowercase(al_str(al_car(Texpr)))))) of
                                                true ->
                                                    case al_truthy(xae_t12_binder_p(al_car(al_cdr(Texpr)))) of
                                                        true ->
                                                            xae_t12_all_pairs_p(al_cdr(al_cdr(Texpr)));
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

%% True when a refinement head names a non-parameterized type: an atomic builtin, a 0-arity user type, or
%% another refinement alias.  This is what tells `(i64 p (>= p 0))` apart from `(Map2 k (list v))`.
% -spec xae_t12_refine_base_p(any(), any(), any()) -> boolean().
xae_t12_refine_base_p(Hd, Smap, Tpset) ->
    S = string:lowercase(al_str(Hd)),
    case (not maps:is_key(S, Tpset)) of
        true ->
            case xae_atomic_type_sym_p(Hd) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    begin
                        Ar = xae_lookup_tdecl_arity(S, Smap),
                        ((not (Ar =:= nil orelse Ar =:= [])) andalso (Ar =:= 0))
                    end
            end;
        false -> nil
    end.

%% Recognizes a Wave-T12 refinement type expression `(Base b p1 ...)` in a declaration scope.
% -spec xae_t12_refine_p(any(), any(), any()) -> boolean().
xae_t12_refine_p(Texpr, Smap, Tpset) ->
    case al_truthy(xae_t12_refine_shape_p(Texpr)) of
        true ->
            xae_t12_refine_base_p(al_car(Texpr), Smap, Tpset);
        false -> nil
    end.

%% Substitutes a refinement binder throughout a predicate expression, leaving quoted data untouched.
% -spec xae_t12_subst_sym(any(), string(), any()) -> any().
xae_t12_subst_sym(E, From, To) ->
    case (is_atom(E) andalso
        (not (E =:= nil orelse E =:= [])) andalso
        (string:lowercase(al_str(E)) =:= From)) of
        true -> To;
        false -> case ((is_list(E) andalso E =/= []) andalso
            is_atom(al_car(E)) andalso
            (not al_null(al_car(E))) andalso
            (string:lowercase(al_str(al_car(E))) =:= "quote")) of
            true -> E;
            false -> case (is_list(E) andalso E =/= []) of
                true -> al_cons(xae_t12_subst_sym(al_car(E), From, To), xae_t12_subst_sym(al_cdr(E), From, To));
                false -> E
            end
        end
    end.

%% Renames the binder of every predicate in a refinement's predicate list.
% -spec xae_t12_subst_preds(any(), string(), any(), any()) -> any().
xae_t12_subst_preds(Ps, From, To, Acc) ->
    case (not (is_list(Ps) andalso Ps =/= [])) of
        true -> lists:reverse(Acc);
        false -> xae_t12_subst_preds(al_cdr(Ps), From, To, al_cons(xae_t12_subst_sym(al_car(Ps), From, To), Acc))
    end.

%% Merges an expanded base into one refinement: a refined base contributes its own predicates first, renamed to
%% this binder, so a chained alias reads as the conjunction of the whole chain with the outermost clause last.
xae_t12_refine_merge(Eb, B, Preds, Smap, Tpset) ->
    case al_truthy(xae_t12_refine_p(Eb, Smap, Tpset)) of
        true -> [al_car(Eb) | al_cons(B, (xae_t12_subst_preds(al_cdr(al_cdr(Eb)), string:lowercase(al_str(al_car(al_cdr(Eb)))), B, nil) ++ Preds))];
        false -> [Eb | al_cons(B, Preds)]
    end.

%% Validates a refinement in a type position: its base must be a legal non-parameterized type, and at least one
%% predicate must be present (the shape test already requires each to be a pair).
xae_t12_validate_refine(Texpr, Smap, Tpset, Effset) ->
    xae_validate_type_expr(al_car(Texpr), Smap, Tpset, Effset, nil, nil),
    case al_pairp(al_cdr(al_cdr(Texpr))) of
        true -> true;
        false -> xae_raise(("Type error: refinement " ++ xae_format_sexp(Texpr) ++ " needs at least one predicate"))
    end.

%% Module-pass check that a refinement head names a non-parameterized type, given the module rewriter's own
%% arity maps.  It is what keeps `(Pair2 k (list v))` on a two-parameter type from reading as a refinement.
% -spec xae_t12_mod_refine_base_arity_p(any(), any(), any(), any(), any()) -> boolean().
xae_t12_mod_refine_base_arity_p(Hd, Typs, Aliases, Modmap, Tpset) ->
    S = string:lowercase(al_str(Hd)),
    case (not maps:is_key(S, Tpset)) of
        true ->
            case xae_atomic_type_sym_p(Hd) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    begin
                        Ar = xae_mod_lookup_type_arity(S, Typs, Aliases, Modmap),
                        ((not (Ar =:= nil orelse Ar =:= [])) andalso (Ar =:= 0))
                    end
            end;
        false -> nil
    end.

%% Same check against a module rewrite env, for the type and macro-template rewriters.  The caller gates this
%% behind the cheap shape test, so the arity maps are only built for refinement-shaped nodes.
% -spec xae_t12_mod_refine_base_p(any(), any(), any()) -> boolean().
xae_t12_mod_refine_base_p(Hd, Tpset, Env) ->
    xae_t12_mod_refine_base_arity_p(Hd, xae_mod_all_types_map(Env), al_at(Env, 5), al_at(Env, 6), Tpset).

%% Cheap pre-test before any alias expansion: only a refinement expression itself, or a symbol naming a
%% non-generic alias, can expand into a refinement.  Every other annotation is left alone so a malformed one
%% keeps reporting its own diagnostic, in its own order.
% -spec xae_t12_maybe_refined_p(any(), any(), any()) -> boolean().
xae_t12_maybe_refined_p(Texpr, Smap, Tpset) ->
    case xae_t12_refine_p(Texpr, Smap, Tpset) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case is_atom(Texpr) of
                true ->
                    case (not (Texpr =:= nil orelse Texpr =:= [])) of
                        true ->
                            case (not al_truthy(xae_sym_bang_p(Texpr))) of
                                true ->
                                    case (not maps:is_key(string:lowercase(al_str(Texpr)), Tpset)) of
                                        true ->
                                            begin
                                                Arec = xae_lookup_alias(string:lowercase(al_str(Texpr)), Smap),
                                                ((not (Arec =:= nil orelse Arec =:= [])) andalso al_null(al_at(Arec, 0)))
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

%% Expands a surface type and, when it refines a base type, reports (binder-name . predicates); nil otherwise.
xae_t12_refine_of(Texpr, Smap, Tpset) ->
    case (not al_truthy(xae_t12_maybe_refined_p(Texpr, Smap, Tpset))) of
        true -> nil;
        false ->
            Et = xae_expand_type(Texpr, Smap, Tpset, #{}, #{}),
            case al_truthy(xae_t12_refine_p(Et, Smap, Tpset)) of
                true -> al_cons(string:lowercase(al_str(al_car(al_cdr(Et)))), al_cdr(al_cdr(Et)));
                false -> nil
            end
    end.

%% Refinement predicates of a type annotation rewritten onto a concrete name: a parameter, a field, `result`,
%% or a nullable `(? T)` wrapper (enforced whenever the value is non-nil).
xae_t12_preds_for(Texpr, Smap, Tpset, To) ->
    case ((is_list(Texpr) andalso Texpr =/= []) andalso
        is_atom(al_car(Texpr)) andalso
        (not al_null(al_car(Texpr))) andalso
        (string:lowercase(al_str(al_car(Texpr))) =:= "?") andalso
        al_pairp(al_cdr(Texpr)) andalso
        al_null(al_cdr(al_cdr(Texpr)))) of
        true ->
            Inner = xae_t12_preds_for(al_car(al_cdr(Texpr)), Smap, Tpset, To),
            case (Inner =:= nil orelse Inner =:= []) of
                true -> nil;
                false -> [['if', [null, To], true, xae_t12_conj(Inner)]]
            end;
        false ->
            R = xae_t12_refine_of(Texpr, Smap, Tpset),
            case (R =:= nil orelse R =:= []) of
                true -> xae_t15_rec_refine_preds(Texpr, Smap, Tpset, To);
                false -> xae_t12_subst_preds(al_cdr(R), al_car(R), To, nil)
            end
    end.

%% Conjoins a refinement's predicates into one expression (implicit conjunction), or nil when there are none.
xae_t12_conj(Ps) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> nil;
        false -> case al_null(al_cdr(Ps)) of
            true -> al_car(Ps);
            false -> al_cons('and', Ps)
        end
    end.

%% Collects refinement predicates for every slot of a multi-value `(values T0 T1 ...)` return annotation.
% -spec xae_t12_values_ret_preds(any(), integer(), any(), any(), any()) -> any().
xae_t12_values_ret_preds(Slots, Idx, Smap, Tpset, Acc) ->
    case (not (is_list(Slots) andalso Slots =/= [])) of
        true -> lists:reverse(Acc);
        false ->
            Rsym = case (Idx =:= 0) of
                true -> result;
                false -> al_sym(("__xa_cr" ++ al_str(Idx)))
            end,
            Ps = xae_t12_preds_for(al_car(Slots), Smap, Tpset, Rsym),
            xae_t12_values_ret_preds(al_cdr(Slots), al_wrap((Idx + 1)), Smap, Tpset, xae_rev_append(Ps, Acc))
    end.

%% Splits a refinement return annotation (`-> Port`, `-> (? Port)`, `-> (values Port ...)`, or inline) into its
%% base type and the conjunction of its predicates over `result` / `__xa_cr<k>`; nil when unrefined.
xae_t12_ret_refine(Rawret, Smap, Tpset) ->
    case ((is_list(Rawret) andalso Rawret =/= []) andalso
        is_atom(al_car(Rawret)) andalso
        (not al_null(al_car(Rawret))) andalso
        (string:lowercase(al_str(al_car(Rawret))) =:= "values") andalso
        al_pairp(al_cdr(Rawret))) of
        true ->
            Vps = xae_t12_values_ret_preds(al_cdr(Rawret), 0, Smap, Tpset, nil),
            case (Vps =:= nil orelse Vps =:= []) of
                true -> nil;
                false -> al_cons(Rawret, xae_t12_conj(Vps))
            end;
        false ->
            Ps = xae_t12_preds_for(Rawret, Smap, Tpset, result),
            case (Ps =:= nil orelse Ps =:= []) of
                true -> nil;
                false ->
                    al_cons(case al_truthy(xae_t12_refine_p(Rawret, Smap, Tpset)) of
    true -> al_car(Rawret);
    false -> Rawret
end, xae_t12_conj(Ps))
            end
    end.

%% Enforces a typed `let` / `let*` / `bind` binder's refinement predicate under `--check-contracts`.
% !caps: (!io !fs !net !exec !actors !jit !try)
% -spec xae_t12_check_typed_binder(any(), xae_lenv(), any(), string()) -> any().
xae_t12_check_typed_binder(Lhs, Lenv, Genv, Who) ->
    case (al_truthy(xae_genv_ctr(Genv)) andalso
        (is_list(Lhs) andalso Lhs =/= []) andalso
        is_atom(al_car(Lhs)) andalso
        (not al_null(al_car(Lhs))) andalso
        al_pairp(al_cdr(Lhs)) andalso
        al_null(al_cdr(al_cdr(Lhs)))) of
        true ->
            Smap = xae_genv_structs(Genv),
            Tsent = xae_lenv_find('__xa_tscope', Lenv),
            Tpset = case (Tsent =:= nil orelse Tsent =:= []) of
                true -> #{};
                false -> al_car(al_cdr(Tsent))
            end,
            Ps = xae_t12_preds_for(al_car(al_cdr(Lhs)), Smap, Tpset, al_car(Lhs)),
            case (Ps =:= nil orelse Ps =:= []) of
                true -> {values, true, Genv};
                false -> xae_check_contract_list(Ps, Lenv, Genv, Who, Who)
            end;
        false -> {values, true, Genv}
    end.

%% Enforces every refined typed binder of a `bind` / `mv-let` binder list under `--check-contracts`.
% !caps: (!io !fs !net !exec !actors !jit !try)
% -spec xae_t12_check_bind_list(any(), xae_lenv(), any(), string()) -> any().
xae_t12_check_bind_list(RawVars, Lenv, Genv, Who) ->
    case ((not al_truthy(xae_genv_ctr(Genv))) orelse (not (is_list(RawVars) andalso RawVars =/= []))) of
        true -> {values, true, Genv};
        false ->
            {values, _Ok, Ng} = xae_t12_check_typed_binder(al_car(RawVars), Lenv, Genv, Who),
            xae_t12_check_bind_list(al_cdr(RawVars), Lenv, Ng, Who)
    end.

%% Binds single or multi-value return slots (`result`, `__xa_cr1`, ...) into `call-lenv` for `ensures` checking.
% -spec xae_t12_bind_ens_results(any(), xae_lenv()) -> xae_lenv().
xae_t12_bind_ens_results(Res, CallLenv) ->
    case al_truthy(xae_mvp(Res)) of
        true -> xae_t12_bind_ens_slots(al_cdr(Res), 0, CallLenv);
        false -> al_cons(al_cons(result, xae_single(Res)), CallLenv)
    end.

%% Helper binding positional multi-value slots into `env` for `ensures` evaluation.
% -spec xae_t12_bind_ens_slots(any(), integer(), xae_lenv()) -> xae_lenv().
xae_t12_bind_ens_slots(Vals, Idx, Env) ->
    case (not (is_list(Vals) andalso Vals =/= [])) of
        true -> Env;
        false ->
            Rsym = case (Idx =:= 0) of
                true -> result;
                false -> al_sym(("__xa_cr" ++ al_str(Idx)))
            end,
            xae_t12_bind_ens_slots(al_cdr(Vals), al_wrap((Idx + 1)), al_cons(al_cons(Rsym, al_car(Vals)), Env))
    end.

%% Constructor `requires` clauses for a declaration's fields: each refined field's predicates rewritten onto that
%% field's own constructor parameter, in field order.
xae_t12_field_reqs(RawFields, Fields, Smap, Tpset) ->
    case ((not (is_list(RawFields) andalso RawFields =/= [])) orelse
        (not (is_list(Fields) andalso Fields =/= []))) of
        true -> nil;
        false ->
            (case (al_pairp(al_car(RawFields)) andalso al_pairp(al_cdr(al_car(RawFields)))) of
    true -> xae_t12_preds_for(al_car(al_cdr(al_car(RawFields))), Smap, Tpset, al_car(Fields));
    false -> nil
end ++ xae_t12_field_reqs(al_cdr(RawFields), al_cdr(Fields), Smap, Tpset))
    end.

%% Per-field `requires` clauses for the generated functional updaters, rewritten onto the updater's `nv` parameter.
xae_t12_field_upd_reqs(RawFields, Smap, Tpset) ->
    case (not (is_list(RawFields) andalso RawFields =/= [])) of
        true -> nil;
        false ->
            al_cons(case (al_pairp(al_car(RawFields)) andalso al_pairp(al_cdr(al_car(RawFields)))) of
    true -> xae_t12_preds_for(al_car(al_cdr(al_car(RawFields))), Smap, Tpset, nv);
    false -> nil
end, xae_t12_field_upd_reqs(al_cdr(RawFields), Smap, Tpset))
    end.

%% True when a lowercase name is one of a closed union's singleton members.
% -spec xae_t12_mem_p(string(), any()) -> boolean().
xae_t12_mem_p(S, Mems) ->
    case (is_list(Mems) andalso Mems =/= []) of
        true ->
            case (al_car(Mems) =:= S) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    xae_t12_mem_p(S, al_cdr(Mems))
            end;
        false -> nil
    end.

%% Members of a closed union that no `case` arm key covers, in declaration order.
xae_t12_missing(Mems, Keys, Acc) ->
    case (not (is_list(Mems) andalso Mems =/= [])) of
        true -> lists:reverse(Acc);
        false -> case al_truthy(xae_t12_mem_p(al_car(Mems), Keys)) of
            true -> xae_t12_missing(al_cdr(Mems), Keys, Acc);
            false -> xae_t12_missing(al_cdr(Mems), Keys, al_cons(al_car(Mems), Acc))
        end
    end.

%% Renders a singleton member list as the `'get | 'post` spelling used in every T12 case diagnostic.
% -spec xae_t12_mems_name(any(), string()) -> string().
xae_t12_mems_name(Mems, Acc) ->
    case (not (is_list(Mems) andalso Mems =/= [])) of
        true -> Acc;
        false ->
            xae_t12_mems_name(
                al_cdr(Mems),
                case (Acc =:= "") of
                    true -> ("'" ++ al_car(Mems));
                    false -> (Acc ++ " | '" ++ al_car(Mems))
                end
            )
    end.

%% Collects the singleton member names of a closed union, or nil when any member is not a singleton (a mixed
%% union such as `(or 'ok str)` is deliberately not exhaustiveness-checked).
xae_t12_singleton_members(Ms, Acc) ->
    case (not (is_list(Ms) andalso Ms =/= [])) of
        true -> lists:reverse(Acc);
        false -> case (not al_truthy(xae_t12_quote_type_p(al_car(Ms)))) of
            true -> nil;
            false -> Nm = xae_t12_singleton_name(al_car(Ms)),
            case (Nm =:= nil orelse Nm =:= []) of
                true -> nil;
                false -> xae_t12_singleton_members(al_cdr(Ms), al_cons(Nm, Acc))
            end
        end
    end.

%% Static type of one annotation for the T12 audits: a declared closed singleton union (`syms`), a nullable
%% wrapper (`opt`), a container element (`cont`/`pair`), a declared struct/ADT (`nom`), or nil.
xae_t12_static_ty(Texpr, Smap, Tpset, Noms) ->
    Et = xae_expand_type(Texpr, Smap, Tpset, #{}, #{}),
    case al_truthy(xae_t12_quote_type_p(Et)) of
        true -> Nm = xae_t12_singleton_name(Et),
        case (Nm =:= nil orelse Nm =:= []) of
            true -> nil;
            false -> [syms | [Nm]]
        end;
        false -> case ((is_list(Et) andalso Et =/= []) andalso is_atom(al_car(Et)) andalso (not al_null(al_car(Et)))) of
            true -> Hd = string:lowercase(al_str(al_car(Et))),
            case (Hd =:= "or") of
                true -> Ms = xae_t12_singleton_members(al_cdr(Et), nil),
                case (Ms =:= nil orelse Ms =:= []) of
                    true ->
                        Nm_1 = xae_t12_union_nom(al_cdr(Et), Noms),
                        case (Nm_1 =:= nil orelse Nm_1 =:= []) of
                            true -> nil;
                            false -> al_cons(nom, Nm_1)
                        end;
                    false -> al_cons(syms, Ms)
                end;
                false -> case ((Hd =:= "?") andalso al_pairp(al_cdr(Et)) andalso al_null(al_cdr(al_cdr(Et)))) of
                    true -> In = xae_t12_static_ty(al_car(al_cdr(Et)), Smap, Tpset, Noms),
                    case (In =:= nil orelse In =:= []) of
                        true -> nil;
                        false -> al_cons(opt, In)
                    end;
                    false -> case (((Hd =:= "list") orelse (Hd =:= "vec") orelse (Hd =:= "pvec")) andalso al_pairp(al_cdr(Et))) of
                        true -> El = xae_t12_static_ty(al_car(al_cdr(Et)), Smap, Tpset, Noms),
                        case (El =:= nil orelse El =:= []) of
                            true -> nil;
                            false -> al_cons(cont, El)
                        end;
                        false -> case ((Hd =:= "pair") andalso
                            al_pairp(al_cdr(Et)) andalso
                            al_pairp(al_cdr(al_cdr(Et))) andalso
                            al_null(al_cdr(al_cdr(al_cdr(Et))))) of
                            true -> A = xae_t12_static_ty(al_car(al_cdr(Et)), Smap, Tpset, Noms),
                            B = xae_t12_static_ty(al_nth(2, Et), Smap, Tpset, Noms),
                            case ((A =:= nil orelse A =:= []) andalso (B =:= nil orelse B =:= [])) of
                                true -> nil;
                                false -> [pair | al_cons(A, B)]
                            end;
                            false -> nil
                        end
                    end
                end
            end;
            false -> case (is_atom(Et) andalso
                (not (Et =:= nil orelse Et =:= [])) andalso
                maps:is_key(string:lowercase(al_str(Et)), Noms)) of
                true -> al_cons(nom, string:lowercase(al_str(Et)));
                false -> nil
            end
        end
    end.

%% First declared struct or ADT member of a closed union, so narrowing a union away is not a back door into a
%% struct value: the store seal fires on `(or Pt1 Pt2)` exactly as it does on `Pt1`.
xae_t12_union_nom(Ms, Noms) ->
    case (not (is_list(Ms) andalso Ms =/= [])) of
        true -> nil;
        false -> case (is_atom(al_car(Ms)) andalso
            (not al_null(al_car(Ms))) andalso
            maps:is_key(string:lowercase(al_str(al_car(Ms))), Noms)) of
            true -> string:lowercase(al_str(al_car(Ms)));
            false -> xae_t12_union_nom(al_cdr(Ms), Noms)
        end
    end.

xae_t12_case_keys(Cls, Acc, Dflt) ->
    case (not (is_list(Cls) andalso Cls =/= [])) of
        true -> {values, lists:reverse(Acc), Dflt};
        false ->
            Cl = al_car(Cls),
            case (not (is_list(Cl) andalso Cl =/= [])) of
                true -> xae_t12_case_keys(al_cdr(Cls), Acc, Dflt);
                false ->
                    Chd = al_car(Cl),
                    case (is_atom(Chd) andalso
                        (not (Chd =:= nil orelse Chd =:= [])) andalso
                        al_truthy(begin
                            S = string:lowercase(al_str(Chd)),
                            ((S =:= "else") orelse (S =:= "t"))
                        end)) of
                        true -> xae_t12_case_keys(al_cdr(Cls), Acc, true);
                        false -> case (is_list(Chd) andalso Chd =/= []) of
                            true -> xae_t12_case_keys(al_cdr(Cls), xae_rev_append(Chd, Acc), Dflt);
                            false -> case (Chd =:= nil orelse Chd =:= []) of
                                true -> xae_t12_case_keys(al_cdr(Cls), Acc, Dflt);
                                false -> xae_t12_case_keys(al_cdr(Cls), al_cons(Chd, Acc), Dflt)
                            end
                        end
                    end
            end
    end.

%% Rejects the `(quote s)` key spelling: `case` datums are unevaluated, so it compares against a two-element
%% list and can never match the symbol the scrutinee holds.
xae_t12_reject_quoted_key(K) ->
    Nm = xae_t12_singleton_name(K),
    xae_raise(
        ("Type error: case key " ++ xae_format_sexp(K) ++ " never matches a symbol (case keys are unevaluated datums); write the bare key (" ++ case (Nm =:= nil orelse Nm =:= []) of
            true -> "sym";
            false -> Nm
        end ++ ")")
    ).

%% Checks each `case` key of a closed singleton-union scrutinee: non-members are unreachable and repeats are
%% duplicates, whether they repeat across arms or inside one arm's key list. `open` (a catch-all over a lone
%% singleton, matching the compiler's open dispatch) skips the reachability test but still rejects quoted
%% and repeated keys.
xae_t12_chk_case_keys(Keys, Mems, Seen, Open) ->
    case (not (is_list(Keys) andalso Keys =/= [])) of
        true -> true;
        false ->
            K = al_car(Keys),
            case al_truthy(xae_t12_quote_type_p(K)) of
                true -> xae_t12_reject_quoted_key(K);
                false -> case (al_truthy(Open) andalso (not (is_atom(K) andalso (not (K =:= nil orelse K =:= []))))) of
                    true -> xae_t12_chk_case_keys(al_cdr(Keys), Mems, Seen, Open);
                    false -> case (not (is_atom(K) andalso (not (K =:= nil orelse K =:= [])))) of
                        true -> xae_raise(("Type error: unreachable case arm key " ++ xae_format_sexp(K) ++ ": not a member of " ++ xae_t12_mems_name(Mems, "")));
                        false -> case maps:is_key(string:lowercase(al_str(K)), Seen) of
                            true -> xae_raise(("Type error: duplicate case arm key '" ++ string:lowercase(al_str(K))));
                            false -> case ((not al_truthy(Open)) andalso
                                (not al_truthy(xae_t12_mem_p(string:lowercase(al_str(K)), Mems)))) of
                                true -> xae_raise(("Type error: unreachable case arm key '" ++ string:lowercase(al_str(K)) ++ ": not a member of " ++ xae_t12_mems_name(Mems, "")));
                                false -> xae_t12_chk_case_keys(al_cdr(Keys), Mems, al_put(Seen, string:lowercase(al_str(K)), true), Open)
                            end
                        end
                    end
                end
            end
    end.

%% Lowercase names of the collected `case` keys, for the coverage comparison against the union's members.
xae_t12_key_names(Keys, Acc) ->
    case (not (is_list(Keys) andalso Keys =/= [])) of
        true -> lists:reverse(Acc);
        false -> xae_t12_key_names(al_cdr(Keys), al_cons(string:lowercase(al_str(al_car(Keys))), Acc))
    end.

%% Full static audit of one `case` over a closed singleton union: key legality, then coverage when no default arm
%% absorbs the remaining members. Declared 2+ member unions (`inf` = nil) keep reachability under a catch-all,
%% while narrowed/inferred unions (`inf` = t) and lone singletons get the open scan.
% -spec xae_t12_chk_case_arms(any(), any(), boolean()) -> any().
xae_t12_chk_case_arms(Mems, Cls, Inf) ->
    {values, Keys, Dflt} = xae_t12_case_keys(Cls, nil, nil),
    xae_t12_chk_case_keys(
        Keys,
        Mems,
        #{},
        case al_truthy(Dflt) of
            true ->
                case Inf of
                    AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                    _ ->
                        (not al_pairp(al_cdr(Mems)))
                end;
            false -> nil
        end
    ),
    case al_truthy(Dflt) of
        true -> true;
        false ->
            Miss = xae_t12_missing(Mems, xae_t12_key_names(Keys, nil), nil),
            case (Miss =:= nil orelse Miss =:= []) of
                true -> true;
                false -> xae_raise(("Type error: non-exhaustive case over " ++ xae_t12_mems_name(Mems, "") ++ ": missing " ++ xae_t12_mems_name(Miss, "")))
            end
    end.

%% Looks up the audited static type a name carries in the current scope, or nil for anything untracked.
xae_t12_env_ty(X, Env) ->
    case (is_atom(X) andalso (not (X =:= nil orelse X =:= []))) of
        true -> maps:get(string:lowercase(al_str(X)), Env, nil);
        false -> nil
    end.

%% Drops one member name from a closed singleton member list.
% -spec xae_t12_drop_mem(string(), any(), any()) -> any().
xae_t12_drop_mem(Nm, Mems, Acc) ->
    case (not (is_list(Mems) andalso Mems =/= [])) of
        true -> lists:reverse(Acc);
        false -> case (al_car(Mems) =:= Nm) of
            true -> xae_t12_drop_mem(Nm, al_cdr(Mems), Acc);
            false -> xae_t12_drop_mem(Nm, al_cdr(Mems), al_cons(al_car(Mems), Acc))
        end
    end.

%% Extracts `(var-key . sym-name)` from an `(eq x 's)` / `(equal 's x)` test, else nil.
xae_t12_eq_pair(Args) ->
    case (not ((is_list(Args) andalso Args =/= []) andalso
        al_pairp(al_cdr(Args)) andalso
        al_null(al_cdr(al_cdr(Args))))) of
        true -> nil;
        false ->
            A = al_car(Args),
            B = al_car(al_cdr(Args)),
            An = case al_truthy(xae_t12_quote_type_p(A)) of
                true -> xae_t12_singleton_name(A);
                false -> nil
            end,
            Bn = case al_truthy(xae_t12_quote_type_p(B)) of
                true -> xae_t12_singleton_name(B);
                false -> nil
            end,
            case ((An =:= nil orelse An =:= []) andalso
                (not (Bn =:= nil orelse Bn =:= [])) andalso
                is_atom(A) andalso
                (not (A =:= nil orelse A =:= []))) of
                true -> al_cons(string:lowercase(al_str(A)), Bn);
                false -> case ((Bn =:= nil orelse Bn =:= []) andalso
                    (not (An =:= nil orelse An =:= [])) andalso
                    is_atom(B) andalso
                    (not (B =:= nil orelse B =:= []))) of
                    true -> al_cons(string:lowercase(al_str(B)), An);
                    false -> nil
                end
            end
    end.

%% Narrows a closed singleton union (or optional wrapper around one) under an equality test and branch polarity.
% -spec xae_t12_narrow_sym_ty(any(), string(), boolean()) -> any().
xae_t12_narrow_sym_ty(Ty, Nm, Pol) ->
    case (not (is_list(Ty) andalso Ty =/= [])) of
        true -> Ty;
        false -> case (al_car(Ty) =:= opt) of
            true -> In = xae_t12_narrow_sym_ty(al_cdr(Ty), Nm, Pol),
            case al_truthy(Pol) of
                true -> In;
                false -> case (In =:= nil orelse In =:= []) of
                    true -> nil;
                    false -> al_cons(opt, In)
                end
            end;
            false -> case ((al_car(Ty) =:= syms) orelse (al_car(Ty) =:= 'syms-inf')) of
                true -> Ms = al_cdr(Ty),
                case al_truthy(Pol) of
                    true ->
                        case al_truthy(xae_t12_mem_p(Nm, Ms)) of
                            true -> ['syms-inf' | [Nm]];
                            false -> Ty
                        end;
                    false ->
                        Rest = xae_t12_drop_mem(Nm, Ms, nil),
                        case (Rest =:= nil orelse Rest =:= []) of
                            true -> Ty;
                            false -> al_cons('syms-inf', Rest)
                        end
                end;
                false -> Ty
            end
        end
    end.

%% Applies flow-sensitive narrowing for unshadowed `if` / `cond` / `and` / `or` / `not` / `null` / `eq` / `equal` to `env`.
% -spec xae_t12_narrow_env(any(), boolean(), any()) -> any().
xae_t12_narrow_env(CondE, Pol, Env) ->
    case (is_atom(CondE) andalso (not (CondE =:= nil orelse CondE =:= []))) of
        true -> K = string:lowercase(al_str(CondE)),
        Ty = maps:get(K, Env, nil),
        case (al_truthy(Pol) andalso (is_list(Ty) andalso Ty =/= []) andalso (al_car(Ty) =:= opt)) of
            true -> al_put(Env, K, al_cdr(Ty));
            false -> Env
        end;
        false -> case (not ((is_list(CondE) andalso CondE =/= []) andalso
            is_atom(al_car(CondE)) andalso
            (not al_null(al_car(CondE))))) of
            true -> Env;
            false -> Hn = string:lowercase(al_str(al_car(CondE))),
            Args = al_cdr(CondE),
            case maps:is_key(Hn, Env) of
                true -> Env;
                false -> case ((Hn =:= "not") andalso
                    (is_list(Args) andalso Args =/= []) andalso
                    al_null(al_cdr(al_cdr(CondE)))) of
                    true -> xae_t12_narrow_env(al_car(Args), (not al_truthy(Pol)), Env);
                    false -> case ((Hn =:= "and") andalso al_truthy(Pol)) of
                        true -> xae_t12_narrow_list(Args, true, Env);
                        false -> case ((Hn =:= "or") andalso (not al_truthy(Pol))) of
                            true -> xae_t12_narrow_list(Args, nil, Env);
                            false -> case ((Hn =:= "null") andalso
                                (is_list(Args) andalso Args =/= []) andalso
                                al_null(al_cdr(Args)) andalso
                                is_atom(al_car(Args)) andalso
                                (not al_null(al_car(Args)))) of
                                true -> K_1 = string:lowercase(al_str(al_car(Args))),
                                Ty_1 = maps:get(K_1, Env, nil),
                                case ((not al_truthy(Pol)) andalso
                                    (is_list(Ty_1) andalso Ty_1 =/= []) andalso
                                    (al_car(Ty_1) =:= opt)) of
                                    true -> al_put(Env, K_1, al_cdr(Ty_1));
                                    false -> Env
                                end;
                                false -> case ((Hn =:= "eq") orelse (Hn =:= "equal")) of
                                    true -> Pr = xae_t12_eq_pair(Args),
                                    case (Pr =:= nil orelse Pr =:= []) of
                                        true -> Env;
                                        false ->
                                            Ty_2 = maps:get(al_car(Pr), Env, nil),
                                            case (Ty_2 =:= nil orelse Ty_2 =:= []) of
                                                true -> Env;
                                                false -> al_put(Env, al_car(Pr), xae_t12_narrow_sym_ty(Ty_2, al_cdr(Pr), Pol))
                                            end
                                    end;
                                    false -> Env
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Folds `xae-t12-narrow-env` across a conjunction or negated disjunction of tests.
% -spec xae_t12_narrow_list(any(), boolean(), any()) -> any().
xae_t12_narrow_list(Cs, Pol, Env) ->
    case (not (is_list(Cs) andalso Cs =/= [])) of
        true -> Env;
        false -> xae_t12_narrow_list(al_cdr(Cs), Pol, xae_t12_narrow_env(al_car(Cs), Pol, Env))
    end.

%% Finds the parameter index whose raw type equals generic type parameter `tp`, or -1.
% -spec xae_t12_find_tparam_idx(any(), string(), integer()) -> integer().
xae_t12_find_tparam_idx(Ptys, Tp, Idx) ->
    case (not (is_list(Ptys) andalso Ptys =/= [])) of
        true -> -1;
        false -> case (is_atom(al_car(Ptys)) andalso
            (not al_null(al_car(Ptys))) andalso
            (string:lowercase(al_str(al_car(Ptys))) =:= Tp)) of
            true -> Idx;
            false -> xae_t12_find_tparam_idx(al_cdr(Ptys), Tp, al_wrap((Idx + 1)))
        end
    end.

%% Resolves the audited static type of a scrutinee expression: a local variable, unshadowed container read,
%% or unshadowed annotated/generic call.
xae_t12_expr_ty(E, Env, Fsigs, Smap, Noms) ->
    case (is_atom(E) andalso (not (E =:= nil orelse E =:= []))) of
        true -> maps:get(string:lowercase(al_str(E)), Env, nil);
        false -> case (not ((is_list(E) andalso E =/= []) andalso is_atom(al_car(E)) andalso (not al_null(al_car(E))))) of
            true -> nil;
            false -> Hn = string:lowercase(al_str(al_car(E))),
            Args = al_cdr(E),
            case maps:is_key(Hn, Env) of
                true -> nil;
                false -> case ((Hn =:= "car") andalso (is_list(Args) andalso Args =/= []) andalso al_null(al_cdr(Args))) of
                    true -> Ct = xae_t12_expr_ty(al_car(Args), Env, Fsigs, Smap, Noms),
                    case ((is_list(Ct) andalso Ct =/= []) andalso (al_car(Ct) =:= cont)) of
                        true -> al_cdr(Ct);
                        false -> case ((is_list(Ct) andalso Ct =/= []) andalso (al_car(Ct) =:= pair)) of
                            true -> al_car(al_cdr(Ct));
                            false -> nil
                        end
                    end;
                    false -> case ((Hn =:= "cdr") andalso (is_list(Args) andalso Args =/= []) andalso al_null(al_cdr(Args))) of
                        true -> Ct_1 = xae_t12_expr_ty(al_car(Args), Env, Fsigs, Smap, Noms),
                        case ((is_list(Ct_1) andalso Ct_1 =/= []) andalso (al_car(Ct_1) =:= pair)) of
                            true -> al_cdr(al_cdr(Ct_1));
                            false -> nil
                        end;
                        false -> case (((Hn =:= "vec-ref") orelse (Hn =:= "pvec-ref") orelse (Hn =:= "at")) andalso
                            (is_list(Args) andalso Args =/= [])) of
                            true -> Ct_2 = xae_t12_expr_ty(al_car(Args), Env, Fsigs, Smap, Noms),
                            case ((is_list(Ct_2) andalso Ct_2 =/= []) andalso (al_car(Ct_2) =:= cont)) of
                                true -> al_cdr(Ct_2);
                                false -> nil
                            end;
                            false -> case ((Hn =:= "nth") andalso (is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args))) of
                                true -> Ct_3 = xae_t12_expr_ty(al_car(al_cdr(Args)), Env, Fsigs, Smap, Noms),
                                case ((is_list(Ct_3) andalso Ct_3 =/= []) andalso (al_car(Ct_3) =:= cont)) of
                                    true -> al_cdr(Ct_3);
                                    false -> nil
                                end;
                                false -> case maps:is_key(Hn, Fsigs) of
                                    true -> Sig = maps:get(Hn, Fsigs, nil),
                                    Tpset = al_at(Sig, 0),
                                    Ptys = al_at(Sig, 1),
                                    Rty = al_at(Sig, 2),
                                    case (Rty =:= nil orelse Rty =:= []) of
                                        true -> nil;
                                        false -> case (is_atom(Rty) andalso maps:is_key(string:lowercase(al_str(Rty)), Tpset)) of
                                            true -> Ix = xae_t12_find_tparam_idx(Ptys, string:lowercase(al_str(Rty)), 0),
                                            case ((Ix >= 0) andalso (Ix < xae_proper_list_len_loop(Args, 0))) of
                                                true -> xae_t12_expr_ty(al_nth(Ix, Args), Env, Fsigs, Smap, Noms);
                                                false -> nil
                                            end;
                                            false -> xae_t12_static_ty(Rty, Smap, Tpset, Noms)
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
    end.

%% Collects raw parameter/return types of top-level function definitions for call-return auditing.
xae_t12_collect_fsigs(Forms, Acc) ->
    case (not (is_list(Forms) andalso Forms =/= [])) of
        true -> Acc;
        false ->
            F = al_car(Forms),
            case (not ((is_list(F) andalso F =/= []) andalso is_atom(al_car(F)) andalso (not al_null(al_car(F))))) of
                true -> xae_t12_collect_fsigs(al_cdr(Forms), Acc);
                false ->
                    Hn = string:lowercase(al_str(al_car(F))),
                    case (((Hn =:= "progn") orelse (Hn =:= "module")) andalso al_truthy(xae_proper_list_p(F))) of
                        true -> xae_t12_collect_fsigs(al_cdr(Forms), xae_t12_collect_fsigs(al_cdr(F), Acc));
                        false -> case ((Hn =:= "__xa_mod_top") andalso (xae_proper_list_len_loop(F, 0) >= 3)) of
                            true -> xae_t12_collect_fsigs(al_cdr(Forms), xae_t12_collect_fsigs([al_nth(2, F)], Acc));
                            false -> case (((Hn =:= "def") orelse (Hn =:= "def-") orelse (Hn =:= "defun") orelse (Hn =:= "defun-local")) andalso
                                al_pairp(al_cdr(F)) andalso
                                al_pairp(al_cdr(al_cdr(F)))) of
                                true -> Hinfo = xae_parse_fn_hdr(al_car(al_cdr(F))),
                                Fnm = string:lowercase(al_str(al_at(Hinfo, 0))),
                                Tpset = al_at(Hinfo, 2),
                                Ptys = xae_t12_raw_param_tys(al_nth(2, F), nil),
                                Rest = al_cdr(al_cdr(al_cdr(F))),
                                Rty = case ((is_list(Rest) andalso Rest =/= []) andalso
                                    is_atom(al_car(Rest)) andalso
                                    (string:lowercase(al_str(al_car(Rest))) =:= "->") andalso
                                    al_pairp(al_cdr(Rest))) of
                                    true -> al_car(al_cdr(Rest));
                                    false -> nil
                                end,
                                xae_t12_collect_fsigs(al_cdr(Forms), al_put(Acc, Fnm, al_vec([Tpset, Ptys, Rty])));
                                false -> xae_t12_collect_fsigs(al_cdr(Forms), Acc)
                            end
                        end
                    end
            end
    end.

%% Extracts raw parameter type expressions (nil for untyped params) in positional order.
xae_t12_raw_param_tys(Ps, Acc) ->
    case (not (is_list(Ps) andalso Ps =/= [])) of
        true -> lists:reverse(Acc);
        false ->
            P = al_car(Ps),
            xae_t12_raw_param_tys(
                al_cdr(Ps),
                al_cons(case ((is_list(P) andalso P =/= []) andalso al_pairp(al_cdr(P))) of
                    true -> al_car(al_cdr(P));
                    false -> nil
                end, Acc)
            )
    end.

%% Walks a list of expressions for the T12 static audits.
xae_t12_walk_list(Xs, Env, Noms, Smap, Fsigs) ->
    case (is_list(Xs) andalso Xs =/= []) of
        true -> xae_t12_walk(al_car(Xs), Env, Noms, Smap, Fsigs),
        xae_t12_walk_list(al_cdr(Xs), Env, Noms, Smap, Fsigs);
        false -> true
    end.

%% Records one typed binder's audited static type, forgetting any outer name it shadows.
xae_t12_bind_one(P, Env, Noms, Smap, Tpset) ->
    case (is_atom(P) andalso (not (P =:= nil orelse P =:= []))) of
        true -> al_put(Env, string:lowercase(al_str(P)), nil);
        false -> case ((is_list(P) andalso P =/= []) andalso
            is_atom(al_car(P)) andalso
            (not al_null(al_car(P))) andalso
            al_pairp(al_cdr(P))) of
            true -> al_put(Env, string:lowercase(al_str(al_car(P))), xae_t12_static_ty(al_car(al_cdr(P)), Smap, Tpset, Noms));
            false -> Env
        end
    end.

%% Extends a scope with every binder of a parameter or binder list, typed entries included.
xae_t12_bind_params(Ps, Env, Noms, Smap, Tpset) ->
    case (not (is_list(Ps) andalso Ps =/= [])) of
        true -> Env;
        false ->
            xae_t12_bind_params(
                al_cdr(Ps),
                xae_t12_bind_one(al_car(Ps), Env, Noms, Smap, Tpset),
                Noms,
                Smap,
                Tpset
            )
    end.

%% Audits a `def`/`def-`/`defun`/`defun-local` body under a scope built from its typed parameters.
xae_t12_walk_def(Args, Env, Noms, Smap, Fsigs) ->
    case ((not (is_list(Args) andalso Args =/= [])) orelse (not al_pairp(al_cdr(Args)))) of
        true -> true;
        false ->
            Hinfo = xae_parse_fn_hdr(al_car(Args)),
            Tpset = al_at(Hinfo, 2),
            xae_t12_walk_list(
                al_cdr(al_cdr(Args)),
                xae_t12_bind_params(al_car(al_cdr(Args)), Env, Noms, Smap, Tpset),
                Noms,
                Smap,
                Fsigs
            )
    end.

%% Audits a `lambda` body under a scope extended with its own binders.
xae_t12_walk_lambda(Args, Env, Noms, Smap, Fsigs) ->
    case (not (is_list(Args) andalso Args =/= [])) of
        true -> true;
        false ->
            xae_t12_walk_list(
                al_cdr(Args),
                xae_t12_bind_params(al_car(Args), Env, Noms, Smap, #{}),
                Noms,
                Smap,
                Fsigs
            )
    end.

%% Audits `let` / `let*` / `par-let`: sequential scope for `let*`, parallel scope for `let`/`par-let`.
xae_t12_walk_let(Hn, Args, Env, Noms, Smap, Fsigs) ->
    case (not (is_list(Args) andalso Args =/= [])) of
        true -> true;
        false -> case (Hn =:= "let*") of
            true -> xae_t12_walk_letstar_bnds(al_car(Args), al_cdr(Args), Env, Noms, Smap, Fsigs);
            false -> xae_t12_walk_bnd_inits(al_car(Args), Env, Noms, Smap, Fsigs),
            xae_t12_walk_list(al_cdr(Args), xae_t12_bind_bnds(al_car(Args), Env, Noms, Smap), Noms, Smap, Fsigs)
        end
    end.

%% Walks `let*` bindings sequentially so each binding's static type is visible to later initializers.
xae_t12_walk_letstar_bnds(Bnds, Body, Env, Noms, Smap, Fsigs) ->
    case (not (is_list(Bnds) andalso Bnds =/= [])) of
        true -> xae_t12_walk_list(Body, Env, Noms, Smap, Fsigs);
        false ->
            B = al_car(Bnds),
            case (is_list(B) andalso B =/= []) of
                true -> xae_t12_walk_list(al_cdr(B), Env, Noms, Smap, Fsigs);
                false -> true
            end,
            xae_t12_walk_letstar_bnds(
                al_cdr(Bnds),
                Body,
                case (is_list(B) andalso B =/= []) of
                    true -> xae_t12_bind_one(al_car(B), Env, Noms, Smap, #{});
                    false -> Env
                end,
                Noms,
                Smap,
                Fsigs
            )
    end.

%% Walks the initializer expressions of a binding list.
xae_t12_walk_bnd_inits(Bnds, Env, Noms, Smap, Fsigs) ->
    case (not (is_list(Bnds) andalso Bnds =/= [])) of
        true -> true;
        false ->
            case al_pairp(al_car(Bnds)) of
                true -> xae_t12_walk_list(al_cdr(al_car(Bnds)), Env, Noms, Smap, Fsigs);
                false -> true
            end,
            xae_t12_walk_bnd_inits(al_cdr(Bnds), Env, Noms, Smap, Fsigs)
    end.

%% Extends a scope with every binding-list left-hand side, typed `(x T)` forms included.
xae_t12_bind_bnds(Bnds, Env, Noms, Smap) ->
    case (not (is_list(Bnds) andalso Bnds =/= [])) of
        true -> Env;
        false ->
            xae_t12_bind_bnds(
                al_cdr(Bnds),
                case al_pairp(al_car(Bnds)) of
                    true -> xae_t12_bind_one(al_car(al_car(Bnds)), Env, Noms, Smap, #{});
                    false -> Env
                end,
                Noms,
                Smap
            )
    end.

%% Audits `bind` / `mv-let`: the producer in the outer scope, the body under the extended one.
xae_t12_walk_bind(Args, Env, Noms, Smap, Fsigs) ->
    case ((not (is_list(Args) andalso Args =/= [])) orelse (not al_pairp(al_cdr(Args)))) of
        true -> true;
        false ->
            xae_t12_walk(al_car(al_cdr(Args)), Env, Noms, Smap, Fsigs),
            xae_t12_walk_list(
                al_cdr(al_cdr(Args)),
                xae_t12_bind_params(al_car(Args), Env, Noms, Smap, #{}),
                Noms,
                Smap,
                Fsigs
            )
    end.

%% Walks only the bodies of clause lists whose binders this audit does not model, with a cleared scope so a
%% pattern variable can never be mistaken for an outer binding.
% -spec xae_t12_walk_cl_bodies(any(), any(), any(), any(), any(), boolean()) -> any().
xae_t12_walk_cl_bodies(Cls, Env, Noms, Smap, Fsigs, Clear) ->
    case (not (is_list(Cls) andalso Cls =/= [])) of
        true -> true;
        false ->
            case al_pairp(al_car(Cls)) of
                true ->
                    xae_t12_walk_list(
                        al_cdr(al_car(Cls)),
                        case al_truthy(Clear) of
                            true -> #{};
                            false -> Env
                        end,
                        Noms,
                        Smap,
                        Fsigs
                    );
                false -> true
            end,
            xae_t12_walk_cl_bodies(al_cdr(Cls), Env, Noms, Smap, Fsigs, Clear)
    end.

%% Audits `if` with flow-sensitive narrowing on the true and false branches.
xae_t12_walk_if(Args, Env, Noms, Smap, Fsigs) ->
    case (not (is_list(Args) andalso Args =/= [])) of
        true -> true;
        false ->
            C = al_car(Args),
            xae_t12_walk(C, Env, Noms, Smap, Fsigs),
            case al_pairp(al_cdr(Args)) of
                true -> xae_t12_walk(al_car(al_cdr(Args)), xae_t12_narrow_env(C, true, Env), Noms, Smap, Fsigs);
                false -> true
            end,
            case al_pairp(al_cdr(al_cdr(Args))) of
                true -> xae_t12_walk(al_nth(2, Args), xae_t12_narrow_env(C, nil, Env), Noms, Smap, Fsigs);
                false -> true
            end
    end.

%% Audits `cond` clauses sequentially, propagating negated test narrowings to subsequent arms.
xae_t12_walk_cond(Cls, Env, Noms, Smap, Fsigs) ->
    case (not (is_list(Cls) andalso Cls =/= [])) of
        true -> true;
        false ->
            Cl = al_car(Cls),
            case (not (is_list(Cl) andalso Cl =/= [])) of
                true -> xae_t12_walk_cond(al_cdr(Cls), Env, Noms, Smap, Fsigs);
                false ->
                    Test = al_car(Cl),
                    xae_t12_walk(Test, Env, Noms, Smap, Fsigs),
                    xae_t12_walk_list(al_cdr(Cl), xae_t12_narrow_env(Test, true, Env), Noms, Smap, Fsigs),
                    xae_t12_walk_cond(al_cdr(Cls), xae_t12_narrow_env(Test, nil, Env), Noms, Smap, Fsigs)
            end
    end.

%% Audits one `case`: its scrutinee, the arm keys when the scrutinee has a closed singleton-union type, and
%% every arm body.
xae_t12_walk_case(Args, Env, Noms, Smap, Fsigs) ->
    case (not (is_list(Args) andalso Args =/= [])) of
        true -> true;
        false ->
            Ty = xae_t12_expr_ty(al_car(Args), Env, Fsigs, Smap, Noms),
            xae_t12_walk(al_car(Args), Env, Noms, Smap, Fsigs),
            case ((is_list(Ty) andalso Ty =/= []) andalso (al_car(Ty) =:= syms)) of
                true -> xae_t12_chk_case_arms(al_cdr(Ty), al_cdr(Args), nil);
                false -> case ((is_list(Ty) andalso Ty =/= []) andalso (al_car(Ty) =:= 'syms-inf')) of
                    true -> xae_t12_chk_case_arms(al_cdr(Ty), al_cdr(Args), true);
                    false -> true
                end
            end,
            xae_t12_walk_cl_bodies(al_cdr(Args), Env, Noms, Smap, Fsigs, nil)
    end.

%% Statically rejects `(vec-set s i v)` / `(put s i v)` on a value whose static type is a declared struct or
%% ADT (a closed union with such a member included): structs are vectors at run time, so the write would reach
%% a field slot past its declared type and its invariant.  The seal is unconditional, matching the compiler,
%% `alien-verify` and `alien-lean`.
xae_t12_walk_store(Op, Args, Env, Noms, Smap, Fsigs) ->
    Ty = case (is_list(Args) andalso Args =/= []) of
        true -> xae_t12_env_ty(al_car(Args), Env);
        false -> nil
    end,
    case ((is_list(Ty) andalso Ty =/= []) andalso (al_car(Ty) =:= nom)) of
        true -> xae_raise(("Type error: " ++ (Op ++ (" on a value of struct or ADT type " ++ (al_cdr(Ty) ++ " is not allowed (it would bypass that type's declared field invariants)")))));
        false -> true
    end,
    xae_t12_walk_list(Args, Env, Noms, Smap, Fsigs).

%% Audits short-circuit `and` / `or` operands sequentially, propagating truthy or falsy narrowings forward.
% -spec xae_t12_walk_sc(any(), boolean(), any(), any(), any(), any()) -> any().
xae_t12_walk_sc(Args, Pol, Env, Noms, Smap, Fsigs) ->
    case (not (is_list(Args) andalso Args =/= [])) of
        true -> true;
        false ->
            xae_t12_walk(al_car(Args), Env, Noms, Smap, Fsigs),
            xae_t12_walk_sc(al_cdr(Args), Pol, xae_t12_narrow_env(al_car(Args), Pol, Env), Noms, Smap, Fsigs)
    end.

%% Walks one expression for the Wave-T12 static audits, threading the scope of names whose static type is a
%% closed singleton union or a declared struct/ADT.
xae_t12_walk(E, Env, Noms, Smap, Fsigs) ->
    case (not (is_list(E) andalso E =/= [])) of
        true -> true;
        false -> case (not (is_atom(al_car(E)) andalso (not al_null(al_car(E))))) of
            true -> xae_t12_walk_list(E, Env, Noms, Smap, Fsigs);
            false -> Hn = string:lowercase(al_str(al_car(E))),
            Args = al_cdr(E),
            case ((Hn =:= "quote") orelse (Hn =:= "__xa_vec_lit") orelse (Hn =:= "quasiquote")) of
                true -> true;
                false -> case (Hn =:= "pack-dyn") of
                    true -> case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args))) of
                        true -> xae_t12_walk(al_car(al_cdr(Args)), Env, Noms, Smap, Fsigs);
                        false -> true
                    end;
                    false -> case ((Hn =:= "def") orelse (Hn =:= "def-") orelse (Hn =:= "defun") orelse (Hn =:= "defun-local")) of
                        true -> xae_t12_walk_def(Args, Env, Noms, Smap, Fsigs);
                        false -> case (Hn =:= "lambda") of
                            true -> xae_t12_walk_lambda(Args, Env, Noms, Smap, Fsigs);
                            false -> case ((Hn =:= "let") orelse (Hn =:= "let*") orelse (Hn =:= "par-let")) of
                                true -> xae_t12_walk_let(Hn, Args, Env, Noms, Smap, Fsigs);
                                false -> case ((Hn =:= "bind") orelse (Hn =:= "mv-let")) of
                                    true -> xae_t12_walk_bind(Args, Env, Noms, Smap, Fsigs);
                                    false -> case (Hn =:= "if") of
                                        true -> xae_t12_walk_if(Args, Env, Noms, Smap, Fsigs);
                                        false -> case (Hn =:= "cond") of
                                            true -> xae_t12_walk_cond(Args, Env, Noms, Smap, Fsigs);
                                            false -> case ((Hn =:= "and") andalso (not maps:is_key("and", Env))) of
                                                true -> xae_t12_walk_sc(Args, true, Env, Noms, Smap, Fsigs);
                                                false -> case ((Hn =:= "or") andalso (not maps:is_key("or", Env))) of
                                                    true -> xae_t12_walk_sc(Args, nil, Env, Noms, Smap, Fsigs);
                                                    false -> case (Hn =:= "case") of
                                                        true -> xae_t12_walk_case(Args, Env, Noms, Smap, Fsigs);
                                                        false -> case (Hn =:= "vec-set") of
                                                            true -> xae_t12_walk_store("vec-set", Args, Env, Noms, Smap, Fsigs);
                                                            false -> case (Hn =:= "put") of
                                                                true -> xae_t12_walk_store("put", Args, Env, Noms, Smap, Fsigs);
                                                                false -> case (Hn =:= "match") of
                                                                    true -> case (is_list(Args) andalso Args =/= []) of
                                                                        true -> xae_t12_walk(al_car(Args), Env, Noms, Smap, Fsigs);
                                                                        false -> true
                                                                    end,
                                                                    xae_t12_walk_cl_bodies(al_cdr(Args), Env, Noms, Smap, Fsigs, true);
                                                                    false -> case (Hn =:= "recv-match") of
                                                                        true -> xae_t12_walk_cl_bodies(Args, Env, Noms, Smap, Fsigs, true);
                                                                        false -> case ((Hn =:= "struct") orelse
                                                                            (Hn =:= "defstruct") orelse
                                                                            (Hn =:= "data") orelse
                                                                            (Hn =:= "type") orelse
                                                                            (Hn =:= "trait") orelse
                                                                            (Hn =:= "export") orelse
                                                                            (Hn =:= "import") orelse
                                                                            (Hn =:= "defmacro")) of
                                                                            true -> true;
                                                                            false -> xae_t12_walk_list(Args, Env, Noms, Smap, Fsigs)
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
            end
        end
    end.

%% True when one field spec declares a refinement invariant, descending through grouped field lists and `data`
%% variant specs.
xae_t12_field_refined_p(Sp, Smap) ->
    case (not (is_list(Sp) andalso Sp =/= [])) of
        true -> nil;
        false -> case (is_atom(al_car(Sp)) andalso
            (not al_null(al_car(Sp))) andalso
            al_pairp(al_cdr(Sp)) andalso
            al_null(al_cdr(al_cdr(Sp)))) of
            true -> (not al_null(xae_t12_refine_of(al_car(al_cdr(Sp)), Smap, #{})));
            false -> xae_t12_any_refined_field_p(Sp, Smap)
        end
    end.

%% True when any element of a field or variant list declares a refinement invariant.
% -spec xae_t12_any_refined_field_p(any(), any()) -> boolean().
xae_t12_any_refined_field_p(Xs, Smap) ->
    case (not (is_list(Xs) andalso Xs =/= [])) of
        true -> nil;
        false -> case al_truthy(xae_t12_field_refined_p(al_car(Xs), Smap)) of
            true -> true;
            false -> xae_t12_any_refined_field_p(al_cdr(Xs), Smap)
        end
    end.

%% Collects the lowercase names of every declared struct and ADT: the Wave-T12 struct-write seal is
%% unconditional, so a `vec-set` into any value whose static type is a declared `struct` or `data` type is
%% rejected here exactly as the compiler, `alien-verify` and `alien-lean` reject it, whether or not the
%% declaration carries a refinement field invariant.
xae_t12_collect_noms(Forms, Acc, Smap) ->
    case (not (is_list(Forms) andalso Forms =/= [])) of
        true -> Acc;
        false ->
            F = al_car(Forms),
            case (not ((is_list(F) andalso F =/= []) andalso is_atom(al_car(F)) andalso (not al_null(al_car(F))))) of
                true -> xae_t12_collect_noms(al_cdr(Forms), Acc, Smap);
                false ->
                    Hn = string:lowercase(al_str(al_car(F))),
                    case (((Hn =:= "progn") orelse (Hn =:= "module")) andalso al_truthy(xae_proper_list_p(F))) of
                        true -> xae_t12_collect_noms(al_cdr(Forms), xae_t12_collect_noms(al_cdr(F), Acc, Smap), Smap);
                        false -> case ((Hn =:= "__xa_mod_top") andalso (xae_proper_list_len_loop(F, 0) >= 3)) of
                            true -> xae_t12_collect_noms(al_cdr(Forms), xae_t12_collect_noms([al_nth(2, F)], Acc, Smap), Smap);
                            false -> case (((Hn =:= "struct") orelse (Hn =:= "defstruct") orelse (Hn =:= "data")) andalso
                                al_pairp(al_cdr(F))) of
                                true -> xae_t12_collect_noms(al_cdr(Forms), xae_t12_add_nom(al_car(al_cdr(F)), Acc), Smap);
                                false -> xae_t12_collect_noms(al_cdr(Forms), Acc, Smap)
                            end
                        end
                    end
            end
    end.

%% Records one declaration header's lowercase type name, accepting both plain and generic `(Name T ...)` headers.
xae_t12_add_nom(Hdr, Acc) ->
    case (is_atom(Hdr) andalso (not (Hdr =:= nil orelse Hdr =:= []))) of
        true -> al_put(Acc, string:lowercase(al_str(Hdr)), true);
        false -> case ((is_list(Hdr) andalso Hdr =/= []) andalso
            is_atom(al_car(Hdr)) andalso
            (not al_null(al_car(Hdr)))) of
            true -> al_put(Acc, string:lowercase(al_str(al_car(Hdr))), true);
            false -> Acc
        end
    end.

%% Node budget of the free-variable scan of an alias predicate; a predicate past the budget is accepted, so
%% the check never turns a pathological but legal predicate into an evaluation error.  Mirrors
%% `xa-ref-fv-lim` in `src/xa_comp_refine.aln`.
xae_t12_fv_lim() ->
    2048.

%% Binding special forms the free-variable scan models exactly.
% -spec xae_t12_fv_binder_head_p(string()) -> boolean().
xae_t12_fv_binder_head_p(S) ->
    ((S =:= "let") orelse (S =:= "let*") orelse (S =:= "lambda")).

%% Binding forms the scan does not model; meeting one makes the whole predicate pass unchecked rather than
%% risk rejecting a name those forms bind.
% -spec xae_t12_fv_opaque_head_p(string()) -> boolean().
xae_t12_fv_opaque_head_p(S) ->
    ((S =:= "bind") orelse
        (S =:= "mv-let") orelse
        (S =:= "match") orelse
        (S =:= "recv-match") orelse
        (S =:= "par-let") orelse
        (S =:= "with-arena") orelse
        (S =:= "case") orelse
        (S =:= "quote") orelse
        (S =:= "for")).

%% Names that are values in their own right rather than references: `t`, `nil`, `_`, a keyword, an effect token.
% -spec xae_t12_fv_literal_sym_p(any()) -> boolean().
xae_t12_fv_literal_sym_p(X) ->
    case (X =:= nil orelse X =:= []) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (X =:= true) of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    begin
                        S = string:lowercase(al_str(X)),
                        ((S =:= "t") orelse
                            (S =:= "nil") orelse
                            (S =:= "_") orelse
                            ((al_len(S) > 0) andalso ((al_at(S, 0) =:= 58) orelse (al_at(S, 0) =:= 33))))
                    end
            end
    end.

%% Name bound by one `let` binding or `lambda` parameter entry (`x`, `(x e)`, `((x T) e)`, `(x T pred)`).
xae_t12_fv_bnd_name(B) ->
    case is_atom(B) of
        true -> B;
        false -> case (not (is_list(B) andalso B =/= [])) of
            true -> nil;
            false -> case is_atom(al_car(B)) of
                true -> al_car(B);
                false -> case (al_pairp(al_car(B)) andalso is_atom(al_car(al_car(B)))) of
                    true -> al_car(al_car(B));
                    false -> nil
                end
            end
        end
    end.

%% Adds every name a binding or parameter list introduces to the scope map.
xae_t12_fv_add_names(Bs, Sc) ->
    case (not (is_list(Bs) andalso Bs =/= [])) of
        true -> Sc;
        false ->
            Nm = xae_t12_fv_bnd_name(al_car(Bs)),
            xae_t12_fv_add_names(
                al_cdr(Bs),
                case (is_atom(Nm) andalso (not (Nm =:= nil orelse Nm =:= []))) of
                    true -> al_put(Sc, string:lowercase(al_str(Nm)), true);
                    false -> Sc
                end
            )
    end.

%% Pushes every initializer expression of a `let` binding list onto the scan worklist under scope `sc`.
xae_t12_fv_push_inits(Bs, Sc, Stk) ->
    case (not (is_list(Bs) andalso Bs =/= [])) of
        true -> Stk;
        false ->
            B = al_car(Bs),
            xae_t12_fv_push_inits(
                al_cdr(Bs),
                Sc,
                case ((is_list(B) andalso B =/= []) andalso al_pairp(al_cdr(B))) of
                    true -> al_cons(al_cons(al_nth(1, B), Sc), Stk);
                    false -> Stk
                end
            )
    end.

%% Pushes every form of a body list onto the scan worklist under scope `sc`.
xae_t12_fv_push_body(Es, Sc, Stk) ->
    case (not (is_list(Es) andalso Es =/= [])) of
        true -> Stk;
        false -> xae_t12_fv_push_body(al_cdr(Es), Sc, al_cons(al_cons(al_car(Es), Sc), Stk))
    end.

%% Body forms of a `lambda`, skipping the parameter list and an optional `-> RetType` annotation, whose two
%% tokens are types rather than expressions.
xae_t12_fv_lam_body(E) ->
    Rest = al_cdr(al_cdr(E)),
    case ((is_list(Rest) andalso Rest =/= []) andalso
        is_atom(al_car(Rest)) andalso
        (not al_null(al_car(Rest))) andalso
        (string:lowercase(al_str(al_car(Rest))) =:= "->")) of
        true -> al_cdr(al_cdr(Rest));
        false -> Rest
    end.

%% Worklist scan of an alias predicate rejecting any free value name: only the alias binder, a name bound
%% inside the predicate and a call head (a function name) may appear.  A refined alias is expanded at every
%% use site, so a free name would silently capture whatever the use site happens to bind under that name
%% (`(type EqY (i64 p (= p y)))` used on `(def f ((x EqY) (y i64)) ...)` would read the caller's `y`).
% -spec xae_t12_fv_scan(any(), any(), string(), integer()) -> any().
xae_t12_fv_scan(Stk, Bsym, Ctx, N) ->
    case (not (is_list(Stk) andalso Stk =/= [])) of
        true -> true;
        false -> case (N > xae_t12_fv_lim()) of
            true -> true;
            false -> It = al_car(Stk),
            E = al_car(It),
            Sc = al_cdr(It),
            Rem = al_cdr(Stk),
            case al_truthy(xae_t12_fv_literal_sym_p(E)) of
                true -> xae_t12_fv_scan(Rem, Bsym, Ctx, al_wrap((N + 1)));
                false -> case is_atom(E) of
                    true -> case ((string:lowercase(al_str(E)) =:= string:lowercase(al_str(Bsym))) orelse
                        maps:is_key(string:lowercase(al_str(E)), Sc)) of
                        true -> xae_t12_fv_scan(Rem, Bsym, Ctx, al_wrap((N + 1)));
                        false -> xae_raise(("Type error: refinement predicate in " ++ (Ctx ++ (" references free variable " ++ (al_str(E) ++ ("; only the binder " ++ (al_str(Bsym) ++ " and function names may appear")))))))
                    end;
                    false -> case (not (is_list(E) andalso E =/= [])) of
                        true -> xae_t12_fv_scan(Rem, Bsym, Ctx, al_wrap((N + 1)));
                        false -> case (not al_truthy(xae_proper_list_p(E))) of
                            true -> xae_t12_fv_scan(Rem, Bsym, Ctx, al_wrap((N + 1)));
                            false -> case (not is_atom(al_car(E))) of
                                true -> xae_t12_fv_scan(xae_t12_fv_push_body(E, Sc, Rem), Bsym, Ctx, al_wrap((N + 1)));
                                false -> case al_truthy(xae_t12_fv_opaque_head_p(string:lowercase(al_str(al_car(E))))) of
                                    true -> true;
                                    false -> case al_truthy(xae_t12_fv_binder_head_p(string:lowercase(al_str(al_car(E))))) of
                                        true -> Hs = string:lowercase(al_str(al_car(E))),
                                        Bs = al_nth(1, E),
                                        Nsc = xae_t12_fv_add_names(Bs, Sc),
                                        case (Hs =:= "lambda") of
                                            true -> xae_t12_fv_scan(xae_t12_fv_push_body(xae_t12_fv_lam_body(E), Nsc, Rem), Bsym, Ctx, al_wrap((N + 1)));
                                            false ->
                                                xae_t12_fv_scan(
                                                    xae_t12_fv_push_inits(
                                                        Bs,
                                                        case (Hs =:= "let") of
                                                            true -> Sc;
                                                            false -> Nsc
                                                        end,
                                                        xae_t12_fv_push_body(al_cdr(al_cdr(E)), Nsc, Rem)
                                                    ),
                                                    Bsym,
                                                    Ctx,
                                                    al_wrap((N + 1))
                                                )
                                        end;
                                        false -> xae_t12_fv_scan(xae_t12_fv_push_body(al_cdr(E), Sc, Rem), Bsym, Ctx, al_wrap((N + 1)))
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Runs the free-variable check over every predicate of one refined alias.
% -spec xae_t12_fv_chk_preds(any(), any(), string()) -> any().
xae_t12_fv_chk_preds(Ps, Bsym, Ctx) ->
    case (not (is_list(Ps) andalso Ps =/= [])) of
        true -> true;
        false ->
            _R = xae_t12_fv_scan([al_cons(al_car(Ps), #{})], Bsym, Ctx, 0),
            xae_t12_fv_chk_preds(al_cdr(Ps), Bsym, Ctx)
    end.

%% Checks one `(type Name Target)` form: a refined target may only constrain its own binder, so a predicate
%% naming anything else is rejected before the alias can capture it at a use site, and a predicate that names
%% a refined alias (its own or another's) is refused rather than re-entering the alias being expanded.
xae_t12_chk_alias_fv(F, Smap, Rtab) ->
    case (not ((is_list(F) andalso F =/= []) andalso
        (xae_proper_list_len_loop(F, 0) =:= 3) andalso
        al_truthy(xae_t12_refine_shape_p(al_nth(2, F))))) of
        true -> true;
        false ->
            Tgt = al_nth(2, F),
            Hdr = al_nth(1, F),
            Nm = case (is_atom(Hdr) andalso (not (Hdr =:= nil orelse Hdr =:= []))) of
                true -> string:lowercase(al_str(Hdr));
                false -> case ((is_list(Hdr) andalso Hdr =/= []) andalso
                    is_atom(al_car(Hdr)) andalso
                    (not al_null(al_car(Hdr)))) of
                    true -> string:lowercase(al_str(al_car(Hdr)));
                    false -> ""
                end
            end,
            Tpset = case ((is_list(Hdr) andalso Hdr =/= []) andalso al_truthy(xae_proper_list_p(Hdr))) of
                true -> xae_tparam_set(al_cdr(Hdr), #{});
                false -> #{}
            end,
            case (not al_truthy(xae_t12_refine_base_p(al_car(Tgt), Smap, Tpset))) of
                true -> true;
                false ->
                    Hit = xae_t12_names_alias(al_cdr(al_cdr(Tgt)), Rtab, string:lowercase(al_str(al_car(al_cdr(Tgt))))),
                    case (Hit =:= nil orelse Hit =:= []) of
                        true -> xae_t12_fv_chk_preds(al_cdr(al_cdr(Tgt)), al_car(al_cdr(Tgt)), ("type " ++ Nm));
                        false -> xae_raise(("Type error: refinement predicate of " ++ (Nm ++ (" may not name the refined type alias " ++ Hit))))
                    end
            end
    end.

%% First refined-alias name mentioned anywhere inside a predicate, in a value or a type position alike; such a
%% predicate would re-enter the alias being expanded, so it fails closed instead of growing without bound.
%% The refinement's own binder is exempt: it is a local binding that may legally share an alias's spelling.
% -spec xae_t12_names_alias(any(), any(), string()) -> any().
xae_t12_names_alias(E, Rtab, Bnd) ->
    case (is_atom(E) andalso
        (not (E =:= nil orelse E =:= [])) andalso
        (not (string:lowercase(al_str(E)) =:= Bnd)) andalso
        maps:is_key(string:lowercase(al_str(E)), Rtab)) of
        true -> string:lowercase(al_str(E));
        false -> case (not (is_list(E) andalso E =/= [])) of
            true -> nil;
            false -> Hd = xae_t12_names_alias(al_car(E), Rtab, Bnd),
            case (Hd =:= nil orelse Hd =:= []) of
                true -> xae_t12_names_alias(al_cdr(E), Rtab, Bnd);
                false -> Hd
            end
        end
    end.

%% Collects the lowercase name of every refined `(type Name (Base b pred ...))` alias in a program, so the
%% self-reference check knows which names re-enter a refinement.
xae_t12_collect_ref_aliases(Forms, Smap, Acc) ->
    case (not (is_list(Forms) andalso Forms =/= [])) of
        true -> Acc;
        false ->
            F = al_car(Forms),
            case (not ((is_list(F) andalso F =/= []) andalso is_atom(al_car(F)) andalso (not al_null(al_car(F))))) of
                true -> xae_t12_collect_ref_aliases(al_cdr(Forms), Smap, Acc);
                false ->
                    Hn = string:lowercase(al_str(al_car(F))),
                    case (((Hn =:= "progn") orelse (Hn =:= "module")) andalso al_truthy(xae_proper_list_p(F))) of
                        true -> xae_t12_collect_ref_aliases(al_cdr(Forms), Smap, xae_t12_collect_ref_aliases(al_cdr(F), Smap, Acc));
                        false -> case ((Hn =:= "__xa_mod_top") andalso (xae_proper_list_len_loop(F, 0) >= 3)) of
                            true -> xae_t12_collect_ref_aliases(
                                al_cdr(Forms),
                                Smap,
                                xae_t12_collect_ref_aliases([al_nth(2, F)], Smap, Acc)
                            );
                            false -> case ((Hn =:= "type") andalso
                                (xae_proper_list_len_loop(F, 0) =:= 3) andalso
                                al_truthy(xae_t12_refine_shape_p(al_nth(2, F)))) of
                                true -> xae_t12_collect_ref_aliases(al_cdr(Forms), Smap, xae_t12_add_nom(al_nth(1, F), Acc));
                                false -> xae_t12_collect_ref_aliases(al_cdr(Forms), Smap, Acc)
                            end
                        end
                    end
            end
    end.

%% Walks a whole expanded program applying the alias capture check to every `(type ...)` declaration, inside
%% `progn`, `module` and rewritten `__xa_mod_top` wrappers alike.
xae_t12_chk_aliases(Forms, Smap, Rtab) ->
    case (not (is_list(Forms) andalso Forms =/= [])) of
        true -> true;
        false ->
            F = al_car(Forms),
            case ((is_list(F) andalso F =/= []) andalso is_atom(al_car(F)) andalso (not al_null(al_car(F)))) of
                true ->
                    Hn = string:lowercase(al_str(al_car(F))),
                    case (((Hn =:= "progn") orelse (Hn =:= "module")) andalso al_truthy(xae_proper_list_p(F))) of
                        true -> xae_t12_chk_aliases(al_cdr(F), Smap, Rtab);
                        false -> case ((Hn =:= "__xa_mod_top") andalso (xae_proper_list_len_loop(F, 0) >= 3)) of
                            true -> xae_t12_chk_aliases([al_nth(2, F)], Smap, Rtab);
                            false -> case (Hn =:= "type") of
                                true -> xae_t12_chk_alias_fv(F, Smap, Rtab);
                                false -> true
                            end
                        end
                    end;
                false -> true
            end,
            xae_t12_chk_aliases(al_cdr(Forms), Smap, Rtab)
    end.

%% Runs the Wave-T12 static audits over a whole expanded program, after type declarations are prescanned and
%% every annotation has already been validated. The singleton-symbol and length-variable flow checks
%% (`xae-t12s-program`, tools/eval/xa_eval_t12s.aln) run last.
xae_t12_static_program(Forms, Smap) ->
    xae_t12_chk_aliases(Forms, Smap, xae_t12_collect_ref_aliases(Forms, Smap, #{})),
    xae_t12_walk_list(
        Forms,
        #{},
        xae_t12_collect_noms(Forms, #{}, Smap),
        Smap,
        xae_t12_collect_fsigs(Forms, #{})
    ),
    xae_t12s_program(Forms, Smap).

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

al_sym(S) when is_list(S) -> list_to_atom(S);
al_sym(A) when is_atom(A) -> A.

al_pairp([_ | _]) -> true;
al_pairp(_) -> false.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

