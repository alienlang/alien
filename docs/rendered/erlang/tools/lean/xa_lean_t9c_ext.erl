% [Alien pure view (erlang) | 67 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([]).

%% True when any element of `xs` satisfies `xal-t9c-dynamic-ann-p`.
% local
% -spec xal_t9c_any_compat_list_p(any()) -> boolean().
xal_t9c_any_compat_list_p(Xs) ->
    case (not (is_list(Xs) andalso Xs =/= [])) of
        true -> nil;
        false -> case al_truthy(xal_t9c_dynamic_ann_p(al_car(Xs))) of
            true -> true;
            false -> xal_t9c_any_compat_list_p(al_cdr(Xs))
        end
    end.

%% Identifies dynamic slots for the tag-only fallback. xat9-audit checks structural compatibility first.
% local
% -spec xal_t9c_dynamic_ann_p(any()) -> boolean().
xal_t9c_dynamic_ann_p(Ann) ->
    case (is_atom(Ann) andalso
        (not (Ann =:= nil orelse Ann =:= [])) andalso
        (string:lowercase(al_str(Ann)) =:= "any")) of
        true -> true;
        false -> case (not ((is_list(Ann) andalso Ann =/= []) andalso
            al_truthy(xal_proper_list_p(Ann)) andalso
            is_atom(al_car(Ann)) andalso
            (not al_null(al_car(Ann))))) of
            true -> nil;
            false -> H = string:lowercase(al_str(al_car(Ann))),
            N = xal_proper_list_len(Ann),
            case ((N =:= 2) andalso
                ((H =:= "list") orelse (H =:= "vec") orelse (H =:= "pvec") orelse (H =:= "?"))) of
                true -> xal_t9c_dynamic_ann_p(al_nth(1, Ann));
                false -> case ((N =:= 3) andalso (H =:= "vec") andalso is_number(al_nth(2, Ann))) of
                    true -> xal_t9c_dynamic_ann_p(al_nth(1, Ann));
                    false -> case ((N =:= 3) andalso ((H =:= "pair") orelse (H =:= "map"))) of
                        true -> case al_truthy(xal_t9c_dynamic_ann_p(al_nth(1, Ann))) of
                            true ->
                                xal_t9c_dynamic_ann_p(al_nth(2, Ann));
                            false -> nil
                        end;
                        false -> case ((N >= 3) andalso ((H =:= "fn") orelse (H =:= "function"))) of
                            true -> xal_t9c_dynamic_ann_p(al_nth(2, Ann));
                            false -> case (H =:= "or") of
                                true -> xal_t9c_any_compat_list_p(al_cdr(Ann));
                                false -> nil
                            end
                        end
                    end
                end
            end
        end
    end.

%% True when `ann` is `any` or `(map K V)` whose value type `V` is `any`-compatible.
% local
% -spec xal_t9c_map_val_any_p(any()) -> boolean().
xal_t9c_map_val_any_p(Ann) ->
    case (Ann =:= nil orelse Ann =:= []) of
        true -> true;
        false -> case al_truthy(xal_t9c_dynamic_ann_p(Ann)) of
            true -> true;
            false -> case ((is_list(Ann) andalso Ann =/= []) andalso
                al_truthy(xal_proper_list_p(Ann)) andalso
                (xal_proper_list_len(Ann) =:= 3) andalso
                is_atom(al_car(Ann)) andalso
                (string:lowercase(al_str(al_car(Ann))) =:= "map")) of
                true -> xal_t9c_dynamic_ann_p(al_nth(2, Ann));
                false -> nil
            end
        end
    end.

%% True when every non-`any`-compatible typed parameter in `ps` has a known inferred argument type in `atys`.
% local
% -spec xal_t9c_psig_all_known_p(list(any()), list(any())) -> boolean().
xal_t9c_psig_all_known_p(Ps, Atys) ->
    case ((not (is_list(Ps) andalso Ps =/= [])) orelse (not (is_list(Atys) andalso Atys =/= []))) of
        true -> true;
        false -> case ((not al_null(al_cdr(al_car(Ps)))) andalso
            (not al_truthy(xal_t9c_dynamic_ann_p(al_cdr(al_car(Ps))))) andalso
            al_null(al_car(Atys))) of
            true -> nil;
            false -> xal_t9c_psig_all_known_p(al_cdr(Ps), al_cdr(Atys))
        end
    end.

%% Inside a generic body, checks non-receiver parameters of a trait method call against caller type variables
%% after substituting the solved receiver type `rsub`.
% local
% -spec xal_t9c_check_trait_nonrecv(any(), list(any()), string(), #{string() => any()}, list(any()), string()) -> {boolean(), any()}.
xal_t9c_check_trait_nonrecv(Tps, Atys, Tvlow, Rsub, Ctx, Hn) ->
    case ((not (is_list(Tps) andalso Tps =/= [])) orelse (Atys =:= nil orelse Atys =:= [])) of
        true -> al_cons(true, true);
        false -> Pty = al_nth(1, al_car(Tps)),
        case (is_atom(Pty) andalso
            (not (Pty =:= nil orelse Pty =:= [])) andalso
            (string:lowercase(al_str(Pty)) =:= Tvlow)) of
            true -> xal_t9c_check_trait_nonrecv(al_cdr(Tps), al_cdr(Atys), Tvlow, Rsub, Ctx, Hn);
            false ->
                Spty = xal_t9c_subst(Pty, Rsub),
                Dty = xal_t9c_ty_of(Spty, al_at(Ctx, 5), al_at(Ctx, 7)),
                Aty = al_car(Atys),
                case ((not (Pty =:= nil orelse Pty =:= [])) andalso
                    (not al_truthy(xal_t9c_any_ann_p(Pty))) andalso
                    al_truthy(xal_t9c_ty_mentions_caller_tv_p(Aty, al_at(Ctx, 5))) andalso
                    (not ((not (Dty =:= nil orelse Dty =:= [])) andalso al_truthy(xal_t9c_ty_compat_p(Dty, Aty))))) of
                    true -> al_cons(nil, ("Trait error: an argument to trait method " ++ Hn ++ " of a caller type variable does not have its declared type inside a constrained generic"));
                    false -> xal_t9c_check_trait_nonrecv(al_cdr(Tps), al_cdr(Atys), Tvlow, Rsub, Ctx, Hn)
                end
        end
    end.

%% Inside a generic body, checks every concrete (non-type-variable) parameter of a constrained generic call so a
%% caller type variable cannot be passed where the callee declares a concrete type like `i64`.
% local
% -spec xal_t9c_check_gen_nonvar(any(), list(any()), #{string() => any()}, list(any()), string()) -> {boolean(), any()}.
xal_t9c_check_gen_nonvar(Ps, Atys, Tvset, Ctx, Hn) ->
    case ((not (is_list(Ps) andalso Ps =/= [])) orelse (Atys =:= nil orelse Atys =:= [])) of
        true -> al_cons(true, true);
        false -> P = al_car(Ps),
        Pty = case ((is_list(P) andalso P =/= []) andalso
            al_truthy(xal_proper_list_p(P)) andalso
            al_truthy(begin
                N = xal_proper_list_len(P),
                ((N =:= 2) orelse (N =:= 3))
            end)) of
            true -> al_nth(1, P);
            false -> nil
        end,
        case ((Pty =:= nil orelse Pty =:= []) orelse
            al_truthy(xal_t9c_dynamic_ann_p(xat9_expand_ann(Pty, al_at(Ctx, 9), #{}))) orelse
            al_truthy(xal_t9c_ty_mentions_tv_p(Pty, Tvset))) of
            true -> xal_t9c_check_gen_nonvar(al_cdr(Ps), al_cdr(Atys), Tvset, Ctx, Hn);
            false ->
                Dty = xal_t9c_ty_of(Pty, #{}, al_at(Ctx, 7)),
                Aty = al_car(Atys),
                case (al_truthy(xal_t9c_ty_mentions_caller_tv_p(Aty, al_at(Ctx, 5))) andalso
                    (not ((not (Dty =:= nil orelse Dty =:= [])) andalso al_truthy(xal_t9c_ty_compat_p(Dty, Aty))))) of
                    true -> al_cons(nil, ("Trait error: an argument to generic " ++ Hn ++ " of a caller type variable does not have its declared type inside a constrained generic"));
                    false -> xal_t9c_check_gen_nonvar(al_cdr(Ps), al_cdr(Atys), Tvset, Ctx, Hn)
                end
        end
    end.

%% Union of two caller-TV string lists without duplicates.
% local
% -spec xal_t9c_tvs_union(list(string()), list(string())) -> list(string()).
xal_t9c_tvs_union(A, B) ->
    case (A =:= nil orelse A =:= []) of
        true -> B;
        false -> case al_truthy(xal_t9c_str_mem_p(al_car(A), B)) of
            true -> xal_t9c_tvs_union(al_cdr(A), B);
            false -> xal_t9c_tvs_union(al_cdr(A), al_cons(al_car(A), B))
        end
    end.

%% True when every caller TV name in `xs` appears in `allowed`.
% local
% -spec xal_t9c_str_subset_p(list(string()), list(string())) -> boolean().
xal_t9c_str_subset_p(Xs, Allowed) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case (not al_truthy(xal_t9c_str_mem_p(al_car(Xs), Allowed))) of
            true -> nil;
            false -> xal_t9c_str_subset_p(al_cdr(Xs), Allowed)
        end
    end.

%% Collects all caller type variable names from `tvmap` mentioned anywhere in type annotation `ann`.
% local
% -spec xal_t9c_ann_tvs(any(), #{string() => any()}, list(string())) -> list(string()).
xal_t9c_ann_tvs(Ann, Tvmap, Acc) ->
    case (is_atom(Ann) andalso (not (Ann =:= nil orelse Ann =:= []))) of
        true -> Low = string:lowercase(al_str(Ann)),
        case (maps:is_key(Low, Tvmap) andalso (not al_truthy(xal_t9c_str_mem_p(Low, Acc)))) of
            true -> al_cons(Low, Acc);
            false -> Acc
        end;
        false -> case (is_list(Ann) andalso Ann =/= []) of
            true -> xal_t9c_ann_tvs(al_cdr(Ann), Tvmap, xal_t9c_ann_tvs(al_car(Ann), Tvmap, Acc));
            false -> Acc
        end
    end.

%% Extracts declared parameter annotation (or nil if untyped) from one parameter form.
% local
% -spec xal_t9c_raw_param_ann(any()) -> any().
xal_t9c_raw_param_ann(P) ->
    case ((is_list(P) andalso P =/= []) andalso
        al_truthy(xal_proper_list_p(P)) andalso
        al_truthy(begin
            N = xal_proper_list_len(P),
            ((N =:= 2) orelse (N =:= 3))
        end) andalso
        is_atom(al_car(P)) andalso
        (not al_null(al_car(P)))) of
        true -> al_nth(1, P);
        false -> nil
    end.

%% Extracts the binder symbol from a plain or typed parameter/binding form, or nil.
% local
% -spec xal_t9c_raw_binder_sym(any()) -> any().
xal_t9c_raw_binder_sym(P) ->
    case ((is_list(P) andalso P =/= []) andalso is_atom(al_car(P)) andalso (not al_null(al_car(P)))) of
        true -> al_car(P);
        false -> case (is_atom(P) andalso (not (P =:= nil orelse P =:= []))) of
            true -> P;
            false -> nil
        end
    end.

%% Seeds caller-TV environment from generic parameter list `ps`.
% local
% -spec xal_t9c_raw_param_tvenv(any(), #{string() => any()}, #{string() => any()}) -> #{string() => any()}.
xal_t9c_raw_param_tvenv(Ps, Tvmap, Acc) ->
    case (not (is_list(Ps) andalso Ps =/= [])) of
        true -> Acc;
        false ->
            P = al_car(Ps),
            Ann = xal_t9c_raw_param_ann(P),
            Tvs = case (Ann =:= nil orelse Ann =:= []) of
                true -> nil;
                false -> xal_t9c_ann_tvs(Ann, Tvmap, nil)
            end,
            xal_t9c_raw_param_tvenv(
                al_cdr(Ps),
                Tvmap,
                case ((not (Tvs =:= nil orelse Tvs =:= [])) andalso
                    (is_list(P) andalso P =/= []) andalso
                    is_atom(al_car(P))) of
                    true -> al_put(Acc, string:lowercase(al_str(al_car(P))), Tvs);
                    false -> Acc
                end
            )
    end.

%% Seeds known-concrete (non-TV, non-`any`) parameter names from generic parameter list `ps`.
% local
% -spec xal_t9c_raw_param_cenv(any(), #{string() => any()}, #{string() => boolean()}) -> #{string() => boolean()}.
xal_t9c_raw_param_cenv(Ps, Tvmap, Acc) ->
    case (not (is_list(Ps) andalso Ps =/= [])) of
        true -> Acc;
        false ->
            P = al_car(Ps),
            Nm = xal_t9c_raw_binder_sym(P),
            Ann = xal_t9c_raw_param_ann(P),
            Conc = ((not (Nm =:= nil orelse Nm =:= [])) andalso
                (not (Ann =:= nil orelse Ann =:= [])) andalso
                (not al_truthy(xal_t9c_dynamic_ann_p(Ann))) andalso
                al_null(xal_t9c_ann_tvs(Ann, Tvmap, nil))),
            xal_t9c_raw_param_cenv(
                al_cdr(Ps),
                Tvmap,
                case al_truthy(Conc) of
                    true -> al_put(Acc, string:lowercase(al_str(Nm)), true);
                    false -> Acc
                end
            )
    end.

%% Seeds `any`-valued map parameter names from generic parameter list `ps`.
% local
% -spec xal_t9c_raw_param_amaps(any(), #{string() => boolean()}) -> #{string() => boolean()}.
xal_t9c_raw_param_amaps(Ps, Acc) ->
    case (not (is_list(Ps) andalso Ps =/= [])) of
        true -> Acc;
        false ->
            P = al_car(Ps),
            Nm = xal_t9c_raw_binder_sym(P),
            Ann = xal_t9c_raw_param_ann(P),
            xal_t9c_raw_param_amaps(
                al_cdr(Ps),
                case ((not (Nm =:= nil orelse Nm =:= [])) andalso al_truthy(xal_t9c_map_val_any_p(Ann))) of
                    true -> al_put(Acc, string:lowercase(al_str(Nm)), true);
                    false -> Acc
                end
            )
    end.

%% Records lowercase local binder names from parameter list `ps` into `locs`.
% local
% -spec xal_t9c_raw_add_locs(any(), #{string() => boolean()}) -> #{string() => boolean()}.
xal_t9c_raw_add_locs(Ps, Locs) ->
    case (not (is_list(Ps) andalso Ps =/= [])) of
        true -> Locs;
        false ->
            Nm = xal_t9c_raw_binder_sym(al_car(Ps)),
            xal_t9c_raw_add_locs(
                al_cdr(Ps),
                case (Nm =:= nil orelse Nm =:= []) of
                    true -> Locs;
                    false -> al_put(Locs, string:lowercase(al_str(Nm)), true)
                end
            )
    end.

%% Removes parameter names in `ps` from environment map `env`.
% local
% -spec xal_t9c_raw_drop_ps(any(), #{string() => any()}) -> #{string() => any()}.
xal_t9c_raw_drop_ps(Ps, Env) ->
    case (not (is_list(Ps) andalso Ps =/= [])) of
        true -> Env;
        false ->
            Nm = xal_t9c_raw_binder_sym(al_car(Ps)),
            xal_t9c_raw_drop_ps(
                al_cdr(Ps),
                case (Nm =:= nil orelse Nm =:= []) of
                    true -> Env;
                    false -> maps:remove(string:lowercase(al_str(Nm)), Env)
                end
            )
    end.

%% Removes parameter names in `ps` from bool map `env`.
% local
% -spec xal_t9c_raw_drop_ps_b(any(), #{string() => boolean()}) -> #{string() => boolean()}.
xal_t9c_raw_drop_ps_b(Ps, Env) ->
    case (not (is_list(Ps) andalso Ps =/= [])) of
        true -> Env;
        false ->
            Nm = xal_t9c_raw_binder_sym(al_car(Ps)),
            xal_t9c_raw_drop_ps_b(
                al_cdr(Ps),
                case (Nm =:= nil orelse Nm =:= []) of
                    true -> Env;
                    false -> maps:remove(string:lowercase(al_str(Nm)), Env)
                end
            )
    end.

%% Tags pattern variables in `pat` with `stags` in `tvenv` (or removes them when `stags` is empty).
% local
% -spec xal_t9c_raw_tag_pat(any(), list(string()), #{string() => any()}) -> #{string() => any()}.
xal_t9c_raw_tag_pat(Pat, Stags, Tvenv) ->
    case (is_atom(Pat) andalso (not (Pat =:= nil orelse Pat =:= [])) andalso (not (Pat =:= true))) of
        true -> Low = string:lowercase(al_str(Pat)),
        case ((Low =:= "_") orelse (Low =:= "nil")) of
            true -> Tvenv;
            false -> case (Stags =:= nil orelse Stags =:= []) of
                true -> maps:remove(Low, Tvenv);
                false -> al_put(Tvenv, Low, Stags)
            end
        end;
        false -> case (is_list(Pat) andalso Pat =/= []) of
            true -> Hd = al_car(Pat),
            case (is_atom(Hd) andalso
                (not (Hd =:= nil orelse Hd =:= [])) andalso
                ((Hd =:= quote) orelse (Hd =:= 'or'))) of
                true ->
                    case (Hd =:= 'or') of
                        true -> xal_t9c_raw_tag_pat_list(al_cdr(Pat), Stags, Tvenv);
                        false -> Tvenv
                    end;
                false -> xal_t9c_raw_tag_pat_list(al_cdr(Pat), Stags, Tvenv)
            end;
            false -> Tvenv
        end
    end.

%% Tags every sub-pattern in `ps` with `stags`.
% local
% -spec xal_t9c_raw_tag_pat_list(any(), list(string()), #{string() => any()}) -> #{string() => any()}.
xal_t9c_raw_tag_pat_list(Ps, Stags, Tvenv) ->
    case (not (is_list(Ps) andalso Ps =/= [])) of
        true -> Tvenv;
        false -> xal_t9c_raw_tag_pat_list(al_cdr(Ps), Stags, xal_t9c_raw_tag_pat(al_car(Ps), Stags, Tvenv))
    end.

%% Records lowercase symbol names from pattern tree `pat` into `locs`.
% local
% -spec xal_t9c_raw_pat_locs(any(), #{string() => boolean()}) -> #{string() => boolean()}.
xal_t9c_raw_pat_locs(Pat, Locs) ->
    case (is_atom(Pat) andalso (not (Pat =:= nil orelse Pat =:= [])) andalso (not (Pat =:= true))) of
        true -> al_put(Locs, string:lowercase(al_str(Pat)), true);
        false -> case (is_list(Pat) andalso Pat =/= []) of
            true -> xal_t9c_raw_pat_locs(al_cdr(Pat), xal_t9c_raw_pat_locs(al_car(Pat), Locs));
            false -> Locs
        end
    end.

%% Clears pattern variable names in `pat` from bool map `env`.
% local
% -spec xal_t9c_raw_pat_drop_b(any(), #{string() => boolean()}) -> #{string() => boolean()}.
xal_t9c_raw_pat_drop_b(Pat, Env) ->
    case (is_atom(Pat) andalso (not (Pat =:= nil orelse Pat =:= [])) andalso (not (Pat =:= true))) of
        true -> maps:remove(string:lowercase(al_str(Pat)), Env);
        false -> case (is_list(Pat) andalso Pat =/= []) of
            true -> xal_t9c_raw_pat_drop_b(al_cdr(Pat), xal_t9c_raw_pat_drop_b(al_car(Pat), Env));
            false -> Env
        end
    end.

%% Last element of proper non-empty list `xs`, or nil.
% local
% -spec xal_t9c_raw_last(any()) -> any().
xal_t9c_raw_last(Xs) ->
    case (not (is_list(Xs) andalso Xs =/= [])) of
        true -> nil;
        false -> case al_null(al_cdr(Xs)) of
            true -> al_car(Xs);
            false -> xal_t9c_raw_last(al_cdr(Xs))
        end
    end.

%% Total polymorphic builtins returning a fixed scalar type independent of operand type variables.
% local
% -spec xal_t9c_poly_scalar_p(string()) -> boolean().
xal_t9c_poly_scalar_p(Hn) ->
    case xat9_length_p(Hn) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case xat9_predicate_p(Hn) of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    (Hn =:= "str")
            end
    end.

%% True when expression `e` evaluates to an `any`-valued map (`(map)`, `amaps` variable, or `put`/`del` over one).
% local
% -spec xal_t9c_any_map_p(any(), #{string() => boolean()}, #{string() => boolean()}) -> boolean().
xal_t9c_any_map_p(E, Locs, Amaps) ->
    case (is_atom(E) andalso (not (E =:= nil orelse E =:= []))) of
        true -> al_map_get_or(Amaps, string:lowercase(al_str(E)), nil);
        false -> case (not ((is_list(E) andalso E =/= []) andalso
            al_truthy(xal_proper_list_p(E)) andalso
            is_atom(al_car(E)) andalso
            (not al_null(al_car(E))))) of
            true -> nil;
            false -> Hn = string:lowercase(al_str(al_car(E))),
            case maps:is_key(Hn, Locs) of
                true -> nil;
                false -> case ((Hn =:= "map") orelse (Hn =:= "make-map")) of
                    true -> true;
                    false -> case (((Hn =:= "put") orelse (Hn =:= "map-put") orelse (Hn =:= "del") orelse (Hn =:= "map-del")) andalso
                        al_pairp(al_cdr(E))) of
                        true -> xal_t9c_any_map_p(al_car(al_cdr(E)), Locs, Amaps);
                        false -> nil
                    end
                end
            end
        end
    end.

%% True when `e` is a gradual map lookup (`get`/`map-get` on any map, or `get-or`/`map-get-or` on an `any`-valued map).
% local
% -spec xal_t9c_any_map_get_p(any(), #{string() => boolean()}, #{string() => boolean()}) -> boolean().
xal_t9c_any_map_get_p(E, Locs, Amaps) ->
    case (not ((is_list(E) andalso E =/= []) andalso
        al_truthy(xal_proper_list_p(E)) andalso
        is_atom(al_car(E)) andalso
        (not al_null(al_car(E))) andalso
        al_pairp(al_cdr(E)))) of
        true -> nil;
        false ->
            Hn = string:lowercase(al_str(al_car(E))),
            case (not maps:is_key(Hn, Locs)) of
                true ->
                    case (Hn =:= "get") of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            case (Hn =:= "map-get") of
                                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                _ ->
                                    case ((Hn =:= "get-or") orelse (Hn =:= "map-get-or")) of
                                        true ->
                                            xal_t9c_any_map_p(al_car(al_cdr(E)), Locs, Amaps);
                                        false -> nil
                                    end
                            end
                    end;
                false -> nil
            end
    end.

%% Union of caller TVs across all expressions in list `es`.
% local
% -spec xal_t9c_tvs_items(any(), #{string() => any()}, #{string() => boolean()}, #{string() => boolean()}, list(any()), list(string())) -> list(string()).
xal_t9c_tvs_items(Es, Tvenv, Locs, Amaps, Ctx, Acc) ->
    case (not (is_list(Es) andalso Es =/= [])) of
        true -> Acc;
        false ->
            xal_t9c_tvs_items(
                al_cdr(Es),
                Tvenv,
                Locs,
                Amaps,
                Ctx,
                xal_t9c_tvs_union(xal_t9c_tvs_of(al_car(Es), Tvenv, Locs, Amaps, Ctx), Acc)
            )
    end.

%% Union of caller TVs across every `cond` clause's result expression.
% local
% -spec xal_t9c_tvs_cond(any(), #{string() => any()}, #{string() => boolean()}, #{string() => boolean()}, list(any()), list(string())) -> list(string()).
xal_t9c_tvs_cond(Cls, Tvenv, Locs, Amaps, Ctx, Acc) ->
    case (not (is_list(Cls) andalso Cls =/= [])) of
        true -> Acc;
        false ->
            C = al_car(Cls),
            R = case ((is_list(C) andalso C =/= []) andalso al_truthy(xal_proper_list_p(C))) of
                true -> xal_t9c_raw_last(C);
                false -> nil
            end,
            xal_t9c_tvs_cond(
                al_cdr(Cls),
                Tvenv,
                Locs,
                Amaps,
                Ctx,
                case (R =:= nil orelse R =:= []) of
                    true -> Acc;
                    false -> xal_t9c_tvs_union(xal_t9c_tvs_of(R, Tvenv, Locs, Amaps, Ctx), Acc)
                end
            )
    end.

%% Union of caller TVs across every `case` clause's body result.
% local
% -spec xal_t9c_tvs_case(any(), #{string() => any()}, #{string() => boolean()}, #{string() => boolean()}, list(any()), list(string())) -> list(string()).
xal_t9c_tvs_case(Cls, Tvenv, Locs, Amaps, Ctx, Acc) ->
    case (not (is_list(Cls) andalso Cls =/= [])) of
        true -> Acc;
        false ->
            C = al_car(Cls),
            R = case ((is_list(C) andalso C =/= []) andalso
                al_truthy(xal_proper_list_p(C)) andalso
                al_pairp(al_cdr(C))) of
                true -> xal_t9c_raw_last(al_cdr(C));
                false -> nil
            end,
            xal_t9c_tvs_case(
                al_cdr(Cls),
                Tvenv,
                Locs,
                Amaps,
                Ctx,
                case (R =:= nil orelse R =:= []) of
                    true -> Acc;
                    false -> xal_t9c_tvs_union(xal_t9c_tvs_of(R, Tvenv, Locs, Amaps, Ctx), Acc)
                end
            )
    end.

%% Union of caller TVs across every `match` clause's body result under pattern-tagged binders.
% local
% -spec xal_t9c_tvs_match(any(), list(string()), #{string() => any()}, #{string() => boolean()}, #{string() => boolean()}, list(any()), list(string())) -> list(string()).
xal_t9c_tvs_match(Cls, Stags, Tvenv, Locs, Amaps, Ctx, Acc) ->
    case (not (is_list(Cls) andalso Cls =/= [])) of
        true -> Acc;
        false ->
            Sp = xal_split_match_clause(al_car(Cls)),
            case al_null(al_at(Sp, 0)) of
                true -> xal_t9c_tvs_match(al_cdr(Cls), Stags, Tvenv, Locs, Amaps, Ctx, Acc);
                false ->
                    Ntv = xal_t9c_raw_tag_pat(al_at(Sp, 1), Stags, Tvenv),
                    Nloc = xal_t9c_raw_pat_locs(al_at(Sp, 1), Locs),
                    Nam = xal_t9c_raw_pat_drop_b(al_at(Sp, 1), Amaps),
                    R = xal_t9c_raw_last(al_at(Sp, 4)),
                    xal_t9c_tvs_match(
                        al_cdr(Cls),
                        Stags,
                        Tvenv,
                        Locs,
                        Amaps,
                        Ctx,
                        case (R =:= nil orelse R =:= []) of
                            true -> Acc;
                            false -> xal_t9c_tvs_union(xal_t9c_tvs_of(R, Ntv, Nloc, Nam, Ctx), Acc)
                        end
                    )
            end
    end.

%% Threads caller-TV environment, locals, and `any`-maps through a `let`/`let*`/`par-let` binding list.
% local
% -spec xal_t9c_tvs_binds(any(), boolean(), #{string() => any()}, #{string() => any()}, #{string() => boolean()}, #{string() => boolean()}, #{string() => boolean()}, #{string() => boolean()}, list(any())) -> list(any()).
xal_t9c_tvs_binds(Bs, Seq, Itv, Ctv, Iloc, Cloc, Iam, Cam, Ctx) ->
    case (not (is_list(Bs) andalso Bs =/= [])) of
        true -> al_vec([Ctv, Cloc, Cam]);
        false ->
            B = al_car(Bs),
            Ut = case al_truthy(Seq) of
                true -> Ctv;
                false -> Itv
            end,
            Ul = case al_truthy(Seq) of
                true -> Cloc;
                false -> Iloc
            end,
            Ua = case al_truthy(Seq) of
                true -> Cam;
                false -> Iam
            end,
            case (not ((is_list(B) andalso B =/= []) andalso
                al_truthy(xal_proper_list_p(B)) andalso
                (xal_proper_list_len(B) =:= 2))) of
                true -> xal_t9c_tvs_binds(al_cdr(Bs), Seq, Itv, Ctv, Iloc, Cloc, Iam, Cam, Ctx);
                false ->
                    Bv = al_car(B),
                    Nm = xal_t9c_raw_binder_sym(Bv),
                    Ann = xal_t9c_raw_param_ann(Bv),
                    Itvs = xal_t9c_tvs_of(al_nth(1, B), Ut, Ul, Ua, Ctx),
                    IsAm = case case (not (Ann =:= nil orelse Ann =:= [])) of
                        true ->
                            xal_t9c_map_val_any_p(Ann);
                        false -> nil
                    end of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            case (Ann =:= nil orelse Ann =:= []) of
                                true ->
                                    xal_t9c_any_map_p(al_nth(1, B), Ul, Ua);
                                false -> nil
                            end
                    end,
                    Ntv = case (Nm =:= nil orelse Nm =:= []) of
                        true -> Ctv;
                        false -> case (Itvs =:= nil orelse Itvs =:= []) of
                            true -> maps:remove(string:lowercase(al_str(Nm)), Ctv);
                            false -> al_put(Ctv, string:lowercase(al_str(Nm)), Itvs)
                        end
                    end,
                    Nloc = case (Nm =:= nil orelse Nm =:= []) of
                        true -> Cloc;
                        false -> al_put(Cloc, string:lowercase(al_str(Nm)), true)
                    end,
                    Nam = case (Nm =:= nil orelse Nm =:= []) of
                        true -> Cam;
                        false -> case al_truthy(IsAm) of
                            true -> al_put(Cam, string:lowercase(al_str(Nm)), true);
                            false -> maps:remove(string:lowercase(al_str(Nm)), Cam)
                        end
                    end,
                    xal_t9c_tvs_binds(al_cdr(Bs), Seq, Itv, Ntv, Iloc, Nloc, Iam, Nam, Ctx)
            end
    end.

%% Binds every variable in `bind`/`mv-let` parameter list `ps` to `tvs` when producer is not a literal `(values ...)`.
% local
% -spec xal_t9c_tvs_bind_all(any(), list(string()), #{string() => any()}) -> #{string() => any()}.
xal_t9c_tvs_bind_all(Ps, Tvs, Tvenv) ->
    case (not (is_list(Ps) andalso Ps =/= [])) of
        true -> Tvenv;
        false ->
            Nm = xal_t9c_raw_binder_sym(al_car(Ps)),
            xal_t9c_tvs_bind_all(
                al_cdr(Ps),
                Tvs,
                case (Nm =:= nil orelse Nm =:= []) of
                    true -> Tvenv;
                    false -> case (Tvs =:= nil orelse Tvs =:= []) of
                        true -> maps:remove(string:lowercase(al_str(Nm)), Tvenv);
                        false -> al_put(Tvenv, string:lowercase(al_str(Nm)), Tvs)
                    end
                end
            )
    end.

%% Binds each variable in `bind`/`mv-let` parameter list `ps` to the caller TVs of its matching `(values ...)` element.
% local
% -spec xal_t9c_tvs_bind_vals(any(), any(), #{string() => any()}, #{string() => any()}, #{string() => boolean()}, #{string() => boolean()}, list(any())) -> #{string() => any()}.
xal_t9c_tvs_bind_vals(Ps, Vs, Itv, Ctv, Locs, Amaps, Ctx) ->
    case ((not (is_list(Ps) andalso Ps =/= [])) orelse (not (is_list(Vs) andalso Vs =/= []))) of
        true -> Ctv;
        false ->
            Nm = xal_t9c_raw_binder_sym(al_car(Ps)),
            Tvs = xal_t9c_tvs_of(al_car(Vs), Itv, Locs, Amaps, Ctx),
            xal_t9c_tvs_bind_vals(
                al_cdr(Ps),
                al_cdr(Vs),
                Itv,
                case (Nm =:= nil orelse Nm =:= []) of
                    true -> Ctv;
                    false -> case (Tvs =:= nil orelse Tvs =:= []) of
                        true -> maps:remove(string:lowercase(al_str(Nm)), Ctv);
                        false -> al_put(Ctv, string:lowercase(al_str(Nm)), Tvs)
                    end
                end,
                Locs,
                Amaps,
                Ctx
            )
    end.

%% Extracts caller TVs flowing into a constrained generic call's return type from matching arguments.
% local
% -spec xal_t9c_tvs_gen_call(list(any()), any(), #{string() => any()}, #{string() => boolean()}, #{string() => boolean()}, list(any())) -> list(string()).
xal_t9c_tvs_gen_call(G, Args, Tvenv, Locs, Amaps, Ctx) ->
    Sig = al_at(G, 5),
    RawRt = case ((is_list(Sig) andalso Sig =/= []) andalso (al_car(Sig) =:= '->') andalso al_pairp(al_cdr(Sig))) of
        true -> al_car(al_cdr(Sig));
        false -> nil
    end,
    Tvset = xal_t9c_tvset(al_at(G, 2), #{}),
    case (RawRt =:= nil orelse RawRt =:= []) of
        true -> xal_t9c_tvs_items(Args, Tvenv, Locs, Amaps, Ctx, nil);
        false -> case (not al_truthy(xal_t9c_ty_mentions_tv_p(RawRt, Tvset))) of
            true -> nil;
            false -> xal_t9c_tvs_items(Args, Tvenv, Locs, Amaps, Ctx, nil)
        end
    end.

%% Computes all caller type variables an expression can evaluate to inside a constrained generic body,
%% unioning across `if`/`cond`/`case`/`match`/`and`/`or`/`when`/`let`/`bind` and binder flows.
% local
% -spec xal_t9c_tvs_of(any(), #{string() => any()}, #{string() => boolean()}, #{string() => boolean()}, list(any())) -> list(string()).
xal_t9c_tvs_of(E, Tvenv, Locs, Amaps, Ctx) ->
    case (al_len(Tvenv) =:= 0) of
        true -> nil;
        false -> case (is_atom(E) andalso (not (E =:= nil orelse E =:= []))) of
            true -> al_map_get_or(Tvenv, string:lowercase(al_str(E)), nil);
            false -> case (not (is_list(E) andalso E =/= [])) of
                true -> nil;
                false -> case (not (al_truthy(xal_proper_list_p(E)) andalso is_atom(al_car(E)))) of
                    true -> xal_t9c_tvs_items(E, Tvenv, Locs, Amaps, Ctx, nil);
                    false -> case al_truthy(xal_t9c_any_map_get_p(E, Locs, Amaps)) of
                        true -> nil;
                        false -> Hn = string:lowercase(al_str(al_car(E))),
                        case ((Hn =:= "quote") orelse (Hn =:= "quasiquote") orelse (Hn =:= "__xa_vec_lit")) of
                            true -> nil;
                            false -> case ((Hn =:= "if") andalso (xal_proper_list_len(E) =:= 4)) of
                                true -> xal_t9c_tvs_union(
                                    xal_t9c_tvs_of(al_nth(2, E), Tvenv, Locs, Amaps, Ctx),
                                    xal_t9c_tvs_of(al_nth(3, E), Tvenv, Locs, Amaps, Ctx)
                                );
                                false -> case ((Hn =:= "if") andalso (xal_proper_list_len(E) =:= 3)) of
                                    true -> xal_t9c_tvs_of(al_nth(2, E), Tvenv, Locs, Amaps, Ctx);
                                    false -> case (Hn =:= "cond") of
                                        true -> xal_t9c_tvs_cond(al_cdr(E), Tvenv, Locs, Amaps, Ctx, nil);
                                        false -> case ((Hn =:= "case") andalso (xal_proper_list_len(E) >= 2)) of
                                            true -> xal_t9c_tvs_case(al_cdr(al_cdr(E)), Tvenv, Locs, Amaps, Ctx, nil);
                                            false -> case ((Hn =:= "match") andalso (xal_proper_list_len(E) >= 2)) of
                                                true -> xal_t9c_tvs_match(
                                                    al_cdr(al_cdr(E)),
                                                    xal_t9c_tvs_of(al_car(al_cdr(E)), Tvenv, Locs, Amaps, Ctx),
                                                    Tvenv,
                                                    Locs,
                                                    Amaps,
                                                    Ctx,
                                                    nil
                                                );
                                                false -> case (((Hn =:= "progn") orelse
                                                        (Hn =:= "with-arena") orelse
                                                        (Hn =:= "when") orelse
                                                        (Hn =:= "unless") orelse
                                                        (Hn =:= "and")) andalso
                                                    al_pairp(al_cdr(E))) of
                                                    true -> xal_t9c_tvs_of(xal_t9c_raw_last(al_cdr(E)), Tvenv, Locs, Amaps, Ctx);
                                                    false -> case ((Hn =:= "or") orelse (Hn =:= "values")) of
                                                        true -> xal_t9c_tvs_items(al_cdr(E), Tvenv, Locs, Amaps, Ctx, nil);
                                                        false -> case (((Hn =:= "let") orelse (Hn =:= "let*") orelse (Hn =:= "par-let")) andalso
                                                            (xal_proper_list_len(E) >= 3) andalso
                                                            al_truthy(xal_proper_list_p(al_car(al_cdr(E))))) of
                                                            true -> Br = xal_t9c_tvs_binds(al_car(al_cdr(E)), (Hn =:= "let*"), Tvenv, Tvenv, Locs, Locs, Amaps, Amaps, Ctx),
                                                            xal_t9c_tvs_of(xal_t9c_raw_last(al_cdr(al_cdr(E))), al_at(Br, 0), al_at(Br, 1), al_at(Br, 2), Ctx);
                                                            false -> case (((Hn =:= "bind") orelse (Hn =:= "mv-let")) andalso
                                                                (xal_proper_list_len(E) >= 4) andalso
                                                                al_truthy(xal_proper_list_p(al_car(al_cdr(E))))) of
                                                                true -> Ps = al_car(al_cdr(E)),
                                                                Prod = al_nth(2, E),
                                                                Vs = case ((is_list(Prod) andalso Prod =/= []) andalso
                                                                    al_truthy(xal_proper_list_p(Prod)) andalso
                                                                    (al_car(Prod) =:= values)) of
                                                                    true -> al_cdr(Prod);
                                                                    false -> nil
                                                                end,
                                                                Base = xal_t9c_raw_drop_ps(Ps, Tvenv),
                                                                Ntv = case (Vs =:= nil orelse Vs =:= []) of
                                                                    true -> xal_t9c_tvs_bind_all(Ps, xal_t9c_tvs_of(Prod, Tvenv, Locs, Amaps, Ctx), Base);
                                                                    false -> xal_t9c_tvs_bind_vals(Ps, Vs, Tvenv, Base, Locs, Amaps, Ctx)
                                                                end,
                                                                xal_t9c_tvs_of(
                                                                    xal_t9c_raw_last(al_cdr(al_cdr(al_cdr(E)))),
                                                                    Ntv,
                                                                    xal_t9c_raw_add_locs(Ps, Locs),
                                                                    xal_t9c_raw_drop_ps_b(Ps, Amaps),
                                                                    Ctx
                                                                );
                                                                false -> case ((Hn =:= "lambda") andalso
                                                                    (xal_proper_list_len(E) >= 3) andalso
                                                                    al_truthy(xal_proper_list_p(al_car(al_cdr(E))))) of
                                                                    true -> Rest = al_cdr(al_cdr(E)),
                                                                    HasRt = ((is_list(Rest) andalso Rest =/= []) andalso
                                                                        (al_car(Rest) =:= '->') andalso
                                                                        al_pairp(al_cdr(Rest))),
                                                                    Ert = case al_truthy(HasRt) of
                                                                        true -> xat9_expand_ann(al_car(al_cdr(Rest)), al_at(Ctx, 9), xat9_vars(maps:keys(al_at(Ctx, 5)), #{}));
                                                                        false -> nil
                                                                    end,
                                                                    B = case al_truthy(HasRt) of
                                                                        true -> al_cdr(al_cdr(Rest));
                                                                        false -> Rest
                                                                    end,
                                                                    case (al_truthy(Ert) andalso al_truthy(xal_t9c_dynamic_ann_p(Ert))) of
                                                                        true -> nil;
                                                                        false ->
                                                                            xal_t9c_tvs_of(
                                                                                xal_t9c_raw_last(B),
                                                                                xal_t9c_raw_drop_ps(al_car(al_cdr(E)), Tvenv),
                                                                                xal_t9c_raw_add_locs(al_car(al_cdr(E)), Locs),
                                                                                xal_t9c_raw_drop_ps_b(al_car(al_cdr(E)), Amaps),
                                                                                Ctx
                                                                            )
                                                                    end;
                                                                    false -> case (maps:is_key(Hn, al_at(Ctx, 0)) andalso (not maps:is_key(Hn, Locs))) of
                                                                        true -> Trec = maps:get(maps:get(Hn, al_at(Ctx, 0), nil), al_at(Ctx, 1), nil),
                                                                        Tm = xal_t9c_find_method(al_at(Trec, 2), Hn),
                                                                        Tvs = al_put(#{}, string:lowercase(al_str(al_at(Trec, 1))), true),
                                                                        case ((not (Tm =:= nil orelse Tm =:= [])) andalso
                                                                            (not al_truthy(xal_t9c_ty_mentions_tv_p(al_at(Tm, 2), Tvs)))) of
                                                                            true -> nil;
                                                                            false -> xal_t9c_tvs_items(al_cdr(E), Tvenv, Locs, Amaps, Ctx, nil)
                                                                        end;
                                                                        false -> case (maps:is_key(Hn, al_at(Ctx, 3)) andalso (not maps:is_key(Hn, Locs))) of
                                                                            true -> xal_t9c_tvs_gen_call(maps:get(Hn, al_at(Ctx, 3), nil), al_cdr(E), Tvenv, Locs, Amaps, Ctx);
                                                                            false -> case ((not maps:is_key(Hn, Locs)) andalso
                                                                                al_truthy(xat9_fixed_ret_p(al_map_get_or(al_at(Ctx, 9), al_car(E), nil)))) of
                                                                                true -> nil;
                                                                                false -> case (maps:is_key(Hn, al_at(Ctx, 8)) andalso (not maps:is_key(Hn, Locs))) of
                                                                                    true -> nil;
                                                                                    false -> case (al_truthy(xal_t9c_poly_scalar_p(Hn)) andalso (not maps:is_key(Hn, Locs))) of
                                                                                        true -> nil;
                                                                                        false -> xal_t9c_tvs_items(al_cdr(E), Tvenv, Locs, Amaps, Ctx, nil)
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
                end
            end
        end
    end.

%% Checks a list of join-branch expressions `es`, returning `t` if they mix a caller-TV branch with a non-nil concrete branch.
% local
% -spec xal_t9c_mixed_arms_p(any(), #{string() => any()}, #{string() => boolean()}, #{string() => boolean()}, list(any()), boolean(), boolean()) -> boolean().
xal_t9c_mixed_arms_p(Es, Tvenv, Locs, Amaps, Ctx, HasTv, HasConc) ->
    case (al_truthy(HasTv) andalso al_truthy(HasConc)) of
        true -> true;
        false -> case (not (is_list(Es) andalso Es =/= [])) of
            true -> nil;
            false -> Arm = al_car(Es),
            Mx = xal_t9c_mixed_join_p(Arm, Tvenv, Locs, Amaps, Ctx),
            case al_truthy(Mx) of
                true -> true;
                false ->
                    Tvs = xal_t9c_tvs_of(Arm, Tvenv, Locs, Amaps, Ctx),
                    Nt = case HasTv of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            (not (Tvs =:= nil orelse Tvs =:= []))
                    end,
                    Nc = case HasConc of
                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                        _ ->
                            ((Tvs =:= nil orelse Tvs =:= []) andalso (not (Arm =:= nil orelse Arm =:= [])))
                    end,
                    xal_t9c_mixed_arms_p(al_cdr(Es), Tvenv, Locs, Amaps, Ctx, Nt, Nc)
            end
        end
    end.

%% Extracts result expressions from `cond` clauses for gradual-join detection.
% local
% -spec xal_t9c_cond_results(any(), list(any())) -> list(any()).
xal_t9c_cond_results(Cls, Acc) ->
    case (not (is_list(Cls) andalso Cls =/= [])) of
        true -> lists:reverse(Acc);
        false ->
            C = al_car(Cls),
            R = case ((is_list(C) andalso C =/= []) andalso al_truthy(xal_proper_list_p(C))) of
                true -> xal_t9c_raw_last(C);
                false -> nil
            end,
            xal_t9c_cond_results(
                al_cdr(Cls),
                case (is_list(C) andalso C =/= []) of
                    true -> al_cons(R, Acc);
                    false -> Acc
                end
            )
    end.

%% Extracts body result expressions from `case` clauses for gradual-join detection.
% local
% -spec xal_t9c_case_results(any(), list(any())) -> list(any()).
xal_t9c_case_results(Cls, Acc) ->
    case (not (is_list(Cls) andalso Cls =/= [])) of
        true -> lists:reverse(Acc);
        false ->
            C = al_car(Cls),
            R = case ((is_list(C) andalso C =/= []) andalso
                al_truthy(xal_proper_list_p(C)) andalso
                al_pairp(al_cdr(C))) of
                true -> xal_t9c_raw_last(al_cdr(C));
                false -> nil
            end,
            xal_t9c_case_results(
                al_cdr(Cls),
                case ((is_list(C) andalso C =/= []) andalso al_pairp(al_cdr(C))) of
                    true -> al_cons(R, Acc);
                    false -> Acc
                end
            )
    end.

%% Detects a gradual match join using each arm's own lexical scope.
% local
% -spec xal_t9c_mixed_match_p(any(), list(string()), #{string() => any()}, #{string() => boolean()}, #{string() => boolean()}, list(any()), boolean(), boolean()) -> boolean().
xal_t9c_mixed_match_p(Cls, Stags, Tvenv, Locs, Amaps, Ctx, HasTv, HasConc) ->
    case (al_truthy(HasTv) andalso al_truthy(HasConc)) of
        true -> true;
        false -> case (not (is_list(Cls) andalso Cls =/= [])) of
            true -> nil;
            false -> Sp = xal_split_match_clause(al_car(Cls)),
            case al_null(al_at(Sp, 0)) of
                true -> xal_t9c_mixed_match_p(al_cdr(Cls), Stags, Tvenv, Locs, Amaps, Ctx, HasTv, HasConc);
                false ->
                    Ntv = xal_t9c_raw_tag_pat(al_at(Sp, 1), Stags, Tvenv),
                    Nloc = xal_t9c_raw_pat_locs(al_at(Sp, 1), Locs),
                    Nam = xal_t9c_raw_pat_drop_b(al_at(Sp, 1), Amaps),
                    R = xal_t9c_raw_last(al_at(Sp, 4)),
                    Tagged = (not al_null(xal_t9c_tvs_of(R, Ntv, Nloc, Nam, Ctx))),
                    case xal_t9c_mixed_join_p(R, Ntv, Nloc, Nam, Ctx) of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            xal_t9c_mixed_match_p(
                                al_cdr(Cls),
                                Stags,
                                Tvenv,
                                Locs,
                                Amaps,
                                Ctx,
                                case HasTv of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> Tagged end,
                                case HasConc of
                                    AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                                    _ ->
                                        (not al_truthy(Tagged))
                                end
                            )
                    end
            end
        end
    end.

%% True when a `cond` clause list includes a `t`, `else`, or `otherwise` catch-all arm.
% local
% -spec xal_t9c_cond_has_def_p(any()) -> boolean().
xal_t9c_cond_has_def_p(Cls) ->
    case (not (is_list(Cls) andalso Cls =/= [])) of
        true -> nil;
        false ->
            C = al_car(Cls),
            case ((is_list(C) andalso C =/= []) andalso
                is_atom(al_car(C)) andalso
                ((al_car(C) =:= true) orelse (al_car(C) =:= 'else') orelse (al_car(C) =:= otherwise))) of
                true -> true;
                false -> xal_t9c_cond_has_def_p(al_cdr(Cls))
            end
    end.

%% True when a `case` clause list includes an `else` or `t` default arm with a body.
% local
% -spec xal_t9c_case_has_def_p(any()) -> boolean().
xal_t9c_case_has_def_p(Cls) ->
    case (not (is_list(Cls) andalso Cls =/= [])) of
        true -> nil;
        false ->
            C = al_car(Cls),
            case ((is_list(C) andalso C =/= []) andalso
                al_pairp(al_cdr(C)) andalso
                is_atom(al_car(C)) andalso
                ((al_car(C) =:= 'else') orelse (al_car(C) =:= true))) of
                true -> true;
                false -> xal_t9c_case_has_def_p(al_cdr(Cls))
            end
    end.

%% True when expanded parameter annotation `epty` is a function type or nullable function type.
% local
% -spec xal_t9c_fn_slot_p(any()) -> boolean().
xal_t9c_fn_slot_p(Epty) ->
    case xat9_fn_type_p(Epty) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (is_list(Epty) andalso Epty =/= []) of
                true ->
                    case (al_car(Epty) =:= '?') of
                        true ->
                            case al_pairp(al_cdr(Epty)) of true -> xat9_fn_type_p(al_car(al_cdr(Epty))); false -> nil end;
                        false -> nil
                    end;
                false -> nil
            end
    end.

%% True when `arg` is a gradual join that the compiler accepts at `epty` (never a tail-lambda join at a fn slot).
% local
% -spec xal_t9c_arg_mixed_ok_p(any(), any(), #{string() => any()}, #{string() => boolean()}, #{string() => boolean()}, list(any())) -> boolean().
xal_t9c_arg_mixed_ok_p(Epty, Arg, Tvenv, Locs, Amaps, Ctx) ->
    case al_truthy(xal_t9c_mixed_join_p(Arg, Tvenv, Locs, Amaps, Ctx)) of
        true ->
            (not (al_truthy(xal_t9c_fn_slot_p(Epty)) andalso al_truthy(xat9_tail_lambda_p(Arg))));
        false -> nil
    end.

%% True when `xat9-type` infers a definite, caller-TV-free type for `e` under `xenv`.
% local
% -spec xal_t9c_gradual_p(any(), #{atom() => any()}, list(any())) -> boolean().
xal_t9c_gradual_p(E, Xenv, Xctx) ->
    xat9_gradual_free_p(E, Xenv, al_at(Xctx, 1), al_at(Xctx, 0)).

%% True when `arg` is a gradual-join form (`if`, `cond`, `case`, `or`, nested `if`, or wrapper) mixing a caller-TV
%% branch with a non-nil concrete branch, so the compiler infers `any` at a plain callee parameter.
% local
% -spec xal_t9c_mixed_join_p(any(), #{string() => any()}, #{string() => boolean()}, #{string() => boolean()}, list(any())) -> boolean().
xal_t9c_mixed_join_p(Arg, Tvenv, Locs, Amaps, Ctx) ->
    case (not ((is_list(Arg) andalso Arg =/= []) andalso
        al_truthy(xal_proper_list_p(Arg)) andalso
        is_atom(al_car(Arg)) andalso
        (not al_null(al_car(Arg))))) of
        true -> nil;
        false ->
            Hn = string:lowercase(al_str(al_car(Arg))),
            N = xal_proper_list_len(Arg),
            case ((Hn =:= "if") andalso (N =:= 4)) of
                true -> A = al_nth(2, Arg),
                B = al_nth(3, Arg),
                case ((A =:= nil orelse A =:= []) orelse (B =:= nil orelse B =:= [])) of
                    true ->
                        (not al_null(xal_t9c_tvs_of(
    case A of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> B end,
    Tvenv,
    Locs,
    Amaps,
    Ctx
)));
                    false -> xal_t9c_mixed_arms_p([A, B], Tvenv, Locs, Amaps, Ctx, nil, nil)
                end;
                false -> case (Hn =:= "cond") of
                    true -> case (not al_truthy(xal_t9c_cond_has_def_p(al_cdr(Arg)))) of
                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                        _ ->
                            xal_t9c_mixed_arms_p(xal_t9c_cond_results(al_cdr(Arg), nil), Tvenv, Locs, Amaps, Ctx, nil, nil)
                    end;
                    false -> case ((Hn =:= "case") andalso (N >= 2)) of
                        true -> case (not al_truthy(xal_t9c_case_has_def_p(al_cdr(al_cdr(Arg))))) of
                            AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                            _ ->
                                xal_t9c_mixed_arms_p(
                                    xal_t9c_case_results(al_cdr(al_cdr(Arg)), nil),
                                    Tvenv,
                                    Locs,
                                    Amaps,
                                    Ctx,
                                    nil,
                                    nil
                                )
                        end;
                        false -> case ((Hn =:= "match") andalso (N >= 2)) of
                            true -> xal_t9c_mixed_match_p(
                                al_cdr(al_cdr(Arg)),
                                xal_t9c_tvs_of(al_car(al_cdr(Arg)), Tvenv, Locs, Amaps, Ctx),
                                Tvenv,
                                Locs,
                                Amaps,
                                Ctx,
                                nil,
                                nil
                            );
                            false -> case (Hn =:= "or") of
                                true -> xal_t9c_mixed_arms_p(al_cdr(Arg), Tvenv, Locs, Amaps, Ctx, nil, nil);
                                false -> case (((Hn =:= "progn") orelse (Hn =:= "with-arena")) andalso al_pairp(al_cdr(Arg))) of
                                    true -> xal_t9c_mixed_join_p(xal_t9c_raw_last(al_cdr(Arg)), Tvenv, Locs, Amaps, Ctx);
                                    false -> case (((Hn =:= "let") orelse (Hn =:= "let*") orelse (Hn =:= "par-let")) andalso
                                        (N >= 3) andalso
                                        al_truthy(xal_proper_list_p(al_car(al_cdr(Arg))))) of
                                        true -> Br = xal_t9c_tvs_binds(al_car(al_cdr(Arg)), (Hn =:= "let*"), Tvenv, Tvenv, Locs, Locs, Amaps, Amaps, Ctx),
                                        xal_t9c_mixed_join_p(
                                            xal_t9c_raw_last(al_cdr(al_cdr(Arg))),
                                            al_at(Br, 0),
                                            al_at(Br, 1),
                                            al_at(Br, 2),
                                            Ctx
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

%% Checks arguments of a plain def / struct / data / direct lambda call against concrete parameter annotations.
% local
% -spec xal_t9c_raw_check_pargs(string(), list(any()), any(), #{string() => any()}, #{string() => boolean()}, #{string() => boolean()}, #{atom() => any()}, list(any()), list(any())) -> {boolean(), any()}.
xal_t9c_raw_check_pargs(Hn, Ps, Args, Tvenv, Locs, Amaps, Xenv, Xctx, Ctx) ->
    case ((not (is_list(Ps) andalso Ps =/= [])) orelse (not (is_list(Args) andalso Args =/= []))) of
        true -> al_cons(true, true);
        false -> Ann = xat9_expand_ann(al_cdr(al_car(Ps)), al_at(Ctx, 9), #{}),
        case (Ann =:= '__xat9_budget_err') of
            true -> al_cons(nil, "Type alias expansion size limit exceeded");
            false -> case ((not (Ann =:= nil orelse Ann =:= [])) andalso
                (not al_truthy(xal_t9c_dynamic_ann_p(Ann))) andalso
                (not al_null(xal_t9c_tvs_of(al_car(Args), Tvenv, Locs, Amaps, Ctx))) andalso
                (not (al_truthy(xat9_slot_ok_p(Ann, al_car(Args), Xenv, al_at(Xctx, 0))) andalso
                    (not (al_truthy(xal_t9c_fn_slot_p(Ann)) andalso al_truthy(xat9_tail_lambda_p(al_car(Args))))))) andalso
                (not al_truthy(xal_t9c_arg_mixed_ok_p(Ann, al_car(Args), Tvenv, Locs, Amaps, Ctx)))) of
                true -> al_cons(nil, ("Trait error: an argument to " ++ Hn ++ " of a caller type variable does not have its declared type inside a constrained generic"));
                false -> xal_t9c_raw_check_pargs(Hn, al_cdr(Ps), al_cdr(Args), Tvenv, Locs, Amaps, Xenv, Xctx, Ctx)
            end
        end
    end.

%% Checks typed binders of `bind` / `mv-let` against their producer components, refusing concrete relabeling.
% local
% -spec xal_t9c_raw_check_bind_ps(any(), any(), any(), list(string()), #{string() => any()}, #{string() => any()}, #{string() => boolean()}, #{string() => boolean()}, #{atom() => any()}, list(any()), list(any())) -> {boolean(), any()}.
xal_t9c_raw_check_bind_ps(Ps, Vs, Prod, Ptvs, Tvmap, Tvenv, Locs, Amaps, Xenv, Xctx, Ctx) ->
    case (not (is_list(Ps) andalso Ps =/= [])) of
        true -> al_cons(true, true);
        false ->
            P = al_car(Ps),
            Ann = xat9_expand_ann(xal_t9c_raw_param_ann(P), al_at(Ctx, 9), al_at(Xctx, 1)),
            Vexpr = case (is_list(Vs) andalso Vs =/= []) of
                true -> al_car(Vs);
                false -> Prod
            end,
            Itvs = case (Vs =:= nil orelse Vs =:= []) of
                true -> Ptvs;
                false -> case (is_list(Vs) andalso Vs =/= []) of
                    true -> xal_t9c_tvs_of(al_car(Vs), Tvenv, Locs, Amaps, Ctx);
                    false -> nil
                end
            end,
            case (Ann =:= '__xat9_budget_err') of
                true -> al_cons(nil, "Type alias expansion size limit exceeded");
                false -> case ((not (Ann =:= nil orelse Ann =:= [])) andalso
                    (not al_truthy(xal_t9c_dynamic_ann_p(Ann))) andalso
                    (not al_truthy(xal_t9c_str_subset_p(Itvs, xal_t9c_ann_tvs(Ann, Tvmap, nil)))) andalso
                    (not (al_truthy(xat9_slot_ok_p(Ann, Vexpr, Xenv, al_at(Xctx, 0))) andalso
                        (not (al_truthy(xal_t9c_fn_slot_p(Ann)) andalso al_truthy(xat9_tail_lambda_p(Vexpr))))))) of
                    true -> al_cons(nil, "Trait error: typed bind declares another type than its value of a caller type variable inside a constrained generic");
                    false -> xal_t9c_raw_check_bind_ps(
                        al_cdr(Ps),
                        case (is_list(Vs) andalso Vs =/= []) of
                            true -> al_cdr(Vs);
                            false -> nil
                        end,
                        Prod,
                        Ptvs,
                        Tvmap,
                        Tvenv,
                        Locs,
                        Amaps,
                        Xenv,
                        Xctx,
                        Ctx
                    )
                end
            end
    end.

%% Builds `(nil . ann)` parameter list from a lambda's parameter list for direct-call argument checking.
% local
% -spec xal_t9c_lam_psig(any(), list(any())) -> list(any()).
xal_t9c_lam_psig(Ps, Acc) ->
    case (not (is_list(Ps) andalso Ps =/= [])) of
        true -> lists:reverse(Acc);
        false -> xal_t9c_lam_psig(al_cdr(Ps), al_cons(al_cons(nil, xal_t9c_raw_param_ann(al_car(Ps))), Acc))
    end.

%% Walks raw `let`/`let*`/`par-let` bindings checking initializers and typed relabeling against caller TVs.
% local
% -spec xal_t9c_raw_check_binds(any(), boolean(), #{string() => any()}, #{string() => any()}, #{string() => boolean()}, #{string() => boolean()}, #{string() => boolean()}, #{string() => boolean()}, #{atom() => any()}, #{atom() => any()}, list(any()), #{string() => any()}, list(any())) -> {boolean(), any()}.
xal_t9c_raw_check_binds(Bs, Seq, Itv, Ctv, Iloc, Cloc, Iam, Cam, Ix, Cx, Xctx, Tvmap, Ctx) ->
    case (not (is_list(Bs) andalso Bs =/= [])) of
        true -> al_cons(true, al_vec([Ctv, Cloc, Cam, Cx]));
        false ->
            B = al_car(Bs),
            Ut = case al_truthy(Seq) of
                true -> Ctv;
                false -> Itv
            end,
            Ul = case al_truthy(Seq) of
                true -> Cloc;
                false -> Iloc
            end,
            Ua = case al_truthy(Seq) of
                true -> Cam;
                false -> Iam
            end,
            Ux = case al_truthy(Seq) of
                true -> Cx;
                false -> Ix
            end,
            case (not ((is_list(B) andalso B =/= []) andalso
                al_truthy(xal_proper_list_p(B)) andalso
                (xal_proper_list_len(B) =:= 2))) of
                true -> xal_t9c_raw_check_binds(al_cdr(Bs), Seq, Itv, Ctv, Iloc, Cloc, Iam, Cam, Ix, Cx, Xctx, Tvmap, Ctx);
                false ->
                    Ir = xal_t9c_raw_check_expr(al_nth(1, B), Ut, Ul, Ua, Ux, Xctx, Tvmap, Ctx),
                    case al_null(al_car(Ir)) of
                        true -> Ir;
                        false ->
                            Bv = al_car(B),
                            Ann = xat9_expand_ann(xal_t9c_raw_param_ann(Bv), al_at(Ctx, 9), al_at(Xctx, 1)),
                            Nm = xal_t9c_raw_binder_sym(Bv),
                            Itvs = xal_t9c_tvs_of(al_nth(1, B), Ut, Ul, Ua, Ctx),
                            IsAm = case case (not (Ann =:= nil orelse Ann =:= [])) of
                                true ->
                                    xal_t9c_map_val_any_p(Ann);
                                false -> nil
                            end of
                                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                _ ->
                                    case (Ann =:= nil orelse Ann =:= []) of
                                        true ->
                                            xal_t9c_any_map_p(al_nth(1, B), Ul, Ua);
                                        false -> nil
                                    end
                            end,
                            case (Ann =:= '__xat9_budget_err') of
                                true -> al_cons(nil, "Type alias expansion size limit exceeded");
                                false -> case ((not (Ann =:= nil orelse Ann =:= [])) andalso
                                    (not al_truthy(xal_t9c_dynamic_ann_p(Ann))) andalso
                                    (not al_truthy(xal_t9c_str_subset_p(Itvs, xal_t9c_ann_tvs(Ann, Tvmap, nil)))) andalso
                                    (not (al_truthy(xat9_slot_ok_p(Ann, al_nth(1, B), Ux, al_at(Xctx, 0))) andalso
                                        (not (al_truthy(xal_t9c_fn_slot_p(Ann)) andalso al_truthy(xat9_tail_lambda_p(al_nth(1, B)))))))) of
                                    true -> al_cons(nil, "Trait error: typed binding declares another type than its value of a caller type variable inside a constrained generic");
                                    false -> Rty = xat9_type(al_nth(1, B), Ux, al_at(Xctx, 0)),
                                    case al_truthy(xat9_budget_err_msg(Rty)) of
                                        true -> al_cons(nil, xat9_budget_err_msg(Rty));
                                        false ->
                                            Ntv = case (Nm =:= nil orelse Nm =:= []) of
                                                true -> Ctv;
                                                false -> case (Itvs =:= nil orelse Itvs =:= []) of
                                                    true -> maps:remove(string:lowercase(al_str(Nm)), Ctv);
                                                    false -> al_put(Ctv, string:lowercase(al_str(Nm)), Itvs)
                                                end
                                            end,
                                            Nloc = case (Nm =:= nil orelse Nm =:= []) of
                                                true -> Cloc;
                                                false -> al_put(Cloc, string:lowercase(al_str(Nm)), true)
                                            end,
                                            Nam = case (Nm =:= nil orelse Nm =:= []) of
                                                true -> Cam;
                                                false -> case al_truthy(IsAm) of
                                                    true -> al_put(Cam, string:lowercase(al_str(Nm)), true);
                                                    false -> maps:remove(string:lowercase(al_str(Nm)), Cam)
                                                end
                                            end,
                                            Nx = xat9_let_bind_one(Bv, Rty, Cx, al_at(Xctx, 0), al_at(Xctx, 1)),
                                            xal_t9c_raw_check_binds(al_cdr(Bs), Seq, Itv, Ntv, Iloc, Nloc, Iam, Nam, Ix, Nx, Xctx, Tvmap, Ctx)
                                    end
                                end
                            end
                    end
            end
    end.

%% Walks a list of raw expressions inside a constrained generic body.
% local
% -spec xal_t9c_raw_check_items(any(), #{string() => any()}, #{string() => boolean()}, #{string() => boolean()}, #{atom() => any()}, list(any()), #{string() => any()}, list(any())) -> {boolean(), any()}.
xal_t9c_raw_check_items(Es, Tvenv, Locs, Amaps, Xenv, Xctx, Tvmap, Ctx) ->
    case (not (is_list(Es) andalso Es =/= [])) of
        true -> al_cons(true, true);
        false ->
            R = xal_t9c_raw_check_expr(al_car(Es), Tvenv, Locs, Amaps, Xenv, Xctx, Tvmap, Ctx),
            case al_null(al_car(R)) of
                true -> R;
                false -> xal_t9c_raw_check_items(al_cdr(Es), Tvenv, Locs, Amaps, Xenv, Xctx, Tvmap, Ctx)
            end
    end.

%% Rejects any operand carrying a caller type variable at an operand-typed builtin unless gradual.
% local
% -spec xal_t9c_raw_check_op_args(string(), any(), #{string() => any()}, #{string() => boolean()}, #{string() => boolean()}, #{atom() => any()}, list(any()), list(any())) -> {boolean(), any()}.
xal_t9c_raw_check_op_args(Hn, Args, Tvenv, Locs, Amaps, Xenv, Xctx, Ctx) ->
    case (not (is_list(Args) andalso Args =/= [])) of
        true -> al_cons(true, true);
        false -> case ((not al_null(xal_t9c_tvs_of(al_car(Args), Tvenv, Locs, Amaps, Ctx))) andalso
            (not al_truthy(xal_t9c_gradual_p(al_car(Args), Xenv, Xctx)))) of
            true -> al_cons(nil, ("Trait error: " ++ Hn ++ " takes a value of a caller type variable inside a constrained generic"));
            false -> xal_t9c_raw_check_op_args(Hn, al_cdr(Args), Tvenv, Locs, Amaps, Xenv, Xctx, Ctx)
        end
    end.

%% Walks raw `match` clauses tagging pattern variables with scrutinee caller TVs.
% local
% -spec xal_t9c_raw_check_match(any(), list(string()), any(), #{string() => any()}, #{string() => boolean()}, #{string() => boolean()}, #{atom() => any()}, list(any()), #{string() => any()}, list(any())) -> {boolean(), any()}.
xal_t9c_raw_check_match(Cls, Stags, Sty, Tvenv, Locs, Amaps, Xenv, Xctx, Tvmap, Ctx) ->
    case (not (is_list(Cls) andalso Cls =/= [])) of
        true -> al_cons(true, true);
        false ->
            Sp = xal_split_match_clause(al_car(Cls)),
            case al_null(al_at(Sp, 0)) of
                true -> xal_t9c_raw_check_match(al_cdr(Cls), Stags, Sty, Tvenv, Locs, Amaps, Xenv, Xctx, Tvmap, Ctx);
                false ->
                    Ntv = xal_t9c_raw_tag_pat(al_at(Sp, 1), Stags, Tvenv),
                    Nloc = xal_t9c_raw_pat_locs(al_at(Sp, 1), Locs),
                    Nam = xal_t9c_raw_pat_drop_b(al_at(Sp, 1), Amaps),
                    Nx = xat9_pattern_types(al_at(Sp, 1), Sty, Xenv, al_at(Xctx, 0)),
                    Gr = case al_truthy(al_at(Sp, 2)) of
                        true -> xal_t9c_raw_check_expr(al_at(Sp, 3), Ntv, Nloc, Nam, Nx, Xctx, Tvmap, Ctx);
                        false -> al_cons(true, true)
                    end,
                    case al_null(al_car(Gr)) of
                        true -> Gr;
                        false ->
                            Br = xal_t9c_raw_check_items(al_at(Sp, 4), Ntv, Nloc, Nam, Nx, Xctx, Tvmap, Ctx),
                            case al_null(al_car(Br)) of
                                true -> Br;
                                false -> xal_t9c_raw_check_match(al_cdr(Cls), Stags, Sty, Tvenv, Locs, Amaps, Xenv, Xctx, Tvmap, Ctx)
                            end
                    end
            end
    end.

%% Walks raw `case` clauses skipping datum key lists.
% local
% -spec xal_t9c_raw_check_case(any(), #{string() => any()}, #{string() => boolean()}, #{string() => boolean()}, #{atom() => any()}, list(any()), #{string() => any()}, list(any())) -> {boolean(), any()}.
xal_t9c_raw_check_case(Cls, Tvenv, Locs, Amaps, Xenv, Xctx, Tvmap, Ctx) ->
    case (not (is_list(Cls) andalso Cls =/= [])) of
        true -> al_cons(true, true);
        false ->
            C = al_car(Cls),
            case (not ((is_list(C) andalso C =/= []) andalso
                al_truthy(xal_proper_list_p(C)) andalso
                al_pairp(al_cdr(C)))) of
                true -> xal_t9c_raw_check_case(al_cdr(Cls), Tvenv, Locs, Amaps, Xenv, Xctx, Tvmap, Ctx);
                false ->
                    R = xal_t9c_raw_check_items(al_cdr(C), Tvenv, Locs, Amaps, Xenv, Xctx, Tvmap, Ctx),
                    case al_null(al_car(R)) of
                        true -> R;
                        false -> xal_t9c_raw_check_case(al_cdr(Cls), Tvenv, Locs, Amaps, Xenv, Xctx, Tvmap, Ctx)
                    end
            end
    end.

%% Walks raw `cond` clauses checking all test and body forms while threading flow narrowing into `xenv`.
% local
% -spec xal_t9c_raw_check_cond(any(), #{string() => any()}, #{string() => boolean()}, #{string() => boolean()}, #{atom() => any()}, list(any()), #{string() => any()}, list(any())) -> {boolean(), any()}.
xal_t9c_raw_check_cond(Cls, Tvenv, Locs, Amaps, Xenv, Xctx, Tvmap, Ctx) ->
    case (not (is_list(Cls) andalso Cls =/= [])) of
        true -> al_cons(true, true);
        false ->
            C = al_car(Cls),
            case (not ((is_list(C) andalso C =/= []) andalso al_truthy(xal_proper_list_p(C)))) of
                true -> xal_t9c_raw_check_cond(al_cdr(Cls), Tvenv, Locs, Amaps, Xenv, Xctx, Tvmap, Ctx);
                false ->
                    Tr = xal_t9c_raw_check_expr(al_car(C), Tvenv, Locs, Amaps, Xenv, Xctx, Tvmap, Ctx),
                    case al_null(al_car(Tr)) of
                        true -> Tr;
                        false ->
                            Br = xal_t9c_raw_check_items(
                                al_cdr(C),
                                Tvenv,
                                Locs,
                                Amaps,
                                xat9_narrow(al_car(C), true, Xenv, al_at(Xctx, 0)),
                                Xctx,
                                Tvmap,
                                Ctx
                            ),
                            case al_null(al_car(Br)) of
                                true -> Br;
                                false ->
                                    xal_t9c_raw_check_cond(
                                        al_cdr(Cls),
                                        Tvenv,
                                        Locs,
                                        Amaps,
                                        xat9_narrow(al_car(C), nil, Xenv, al_at(Xctx, 0)),
                                        Xctx,
                                        Tvmap,
                                        Ctx
                                    )
                            end
                    end
            end
    end.

%% Builds `(nil . ann)` parameter list for a constrained generic, keeping only concrete (non-callee-TV) annotations.
% local
% -spec xal_t9c_gen_conc_psig(any(), #{string() => any()}, list(any())) -> list(any()).
xal_t9c_gen_conc_psig(Ps, Tvset, Acc) ->
    case (not (is_list(Ps) andalso Ps =/= [])) of
        true -> lists:reverse(Acc);
        false ->
            Ann = xal_t9c_raw_param_ann(al_car(Ps)),
            Keep = case ((not (Ann =:= nil orelse Ann =:= [])) andalso
                (not al_truthy(xal_t9c_ty_mentions_tv_p(Ann, Tvset)))) of
                true -> Ann;
                false -> nil
            end,
            xal_t9c_gen_conc_psig(al_cdr(Ps), Tvset, al_cons(al_cons(nil, Keep), Acc))
    end.

%% Checks a non-symbol-headed call, validating direct `((lambda ps ...) args...)` parameter types.
% local
% -spec xal_t9c_raw_check_non_sym(any(), #{string() => any()}, #{string() => boolean()}, #{string() => boolean()}, #{atom() => any()}, list(any()), #{string() => any()}, list(any())) -> {boolean(), any()}.
xal_t9c_raw_check_non_sym(E, Tvenv, Locs, Amaps, Xenv, Xctx, Tvmap, Ctx) ->
    Hd = al_car(E),
    IsLam = case (is_list(Hd) andalso Hd =/= []) of
        true ->
            case al_truthy(xal_proper_list_p(Hd)) of
                true ->
                    case (xal_proper_list_len(Hd) >= 3) of
                        true ->
                            case (al_car(Hd) =:= lambda) of true -> xal_proper_list_p(al_car(al_cdr(Hd))); false -> nil end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end,
    Lr = case al_truthy(IsLam) of
        true ->
            xal_t9c_raw_check_pargs(
                "lambda",
                xal_t9c_lam_psig(al_car(al_cdr(Hd)), nil),
                al_cdr(E),
                Tvenv,
                Locs,
                Amaps,
                Xenv,
                Xctx,
                Ctx
            );
        false -> al_cons(true, true)
    end,
    case al_null(al_car(Lr)) of
        true -> Lr;
        false -> xal_t9c_raw_check_items(E, Tvenv, Locs, Amaps, Xenv, Xctx, Tvmap, Ctx)
    end.

%% Pre-substitution caller-TV flow check over one raw expression inside a constrained generic body.
% local
% -spec xal_t9c_raw_check_expr(any(), #{string() => any()}, #{string() => boolean()}, #{string() => boolean()}, #{atom() => any()}, list(any()), #{string() => any()}, list(any())) -> {boolean(), any()}.
xal_t9c_raw_check_expr(E, Tvenv, Locs, Amaps, Xenv, Xctx, Tvmap, Ctx) ->
    case (not (is_list(E) andalso E =/= [])) of
        true -> al_cons(true, true);
        false -> case (not al_truthy(xal_proper_list_p(E))) of
            true -> al_cons(true, true);
            false -> case (not is_atom(al_car(E))) of
                true -> xal_t9c_raw_check_non_sym(E, Tvenv, Locs, Amaps, Xenv, Xctx, Tvmap, Ctx);
                false -> Hn = string:lowercase(al_str(al_car(E))),
                case ((Hn =:= "quote") orelse (Hn =:= "quasiquote") orelse (Hn =:= "__xa_vec_lit")) of
                    true -> al_cons(true, true);
                    false -> case ((Hn =:= "if") andalso (xal_proper_list_len(E) >= 3)) of
                        true -> Cr = xal_t9c_raw_check_expr(al_car(al_cdr(E)), Tvenv, Locs, Amaps, Xenv, Xctx, Tvmap, Ctx),
                        case al_null(al_car(Cr)) of
                            true -> Cr;
                            false ->
                                Tr = xal_t9c_raw_check_expr(
                                    al_nth(2, E),
                                    Tvenv,
                                    Locs,
                                    Amaps,
                                    xat9_narrow(al_car(al_cdr(E)), true, Xenv, al_at(Xctx, 0)),
                                    Xctx,
                                    Tvmap,
                                    Ctx
                                ),
                                case (al_null(al_car(Tr)) orelse (xal_proper_list_len(E) < 4)) of
                                    true -> Tr;
                                    false ->
                                        xal_t9c_raw_check_expr(
                                            al_nth(3, E),
                                            Tvenv,
                                            Locs,
                                            Amaps,
                                            xat9_narrow(al_car(al_cdr(E)), nil, Xenv, al_at(Xctx, 0)),
                                            Xctx,
                                            Tvmap,
                                            Ctx
                                        )
                                end
                        end;
                        false -> case (((Hn =:= "when") orelse (Hn =:= "unless")) andalso (xal_proper_list_len(E) >= 2)) of
                            true -> Cr_1 = xal_t9c_raw_check_expr(al_car(al_cdr(E)), Tvenv, Locs, Amaps, Xenv, Xctx, Tvmap, Ctx),
                            case al_null(al_car(Cr_1)) of
                                true -> Cr_1;
                                false ->
                                    xal_t9c_raw_check_items(
                                        al_cdr(al_cdr(E)),
                                        Tvenv,
                                        Locs,
                                        Amaps,
                                        xat9_narrow(al_car(al_cdr(E)), (Hn =:= "when"), Xenv, al_at(Xctx, 0)),
                                        Xctx,
                                        Tvmap,
                                        Ctx
                                    )
                            end;
                            false -> case (((Hn =:= "let") orelse (Hn =:= "let*") orelse (Hn =:= "par-let")) andalso
                                (xal_proper_list_len(E) >= 3) andalso
                                al_truthy(xal_proper_list_p(al_car(al_cdr(E))))) of
                                true -> Br = xal_t9c_raw_check_binds(
                                    al_car(al_cdr(E)),
                                    (Hn =:= "let*"),
                                    Tvenv,
                                    Tvenv,
                                    Locs,
                                    Locs,
                                    Amaps,
                                    Amaps,
                                    Xenv,
                                    Xenv,
                                    Xctx,
                                    Tvmap,
                                    Ctx
                                ),
                                case al_null(al_car(Br)) of
                                    true -> Br;
                                    false ->
                                        xal_t9c_raw_check_items(
                                            al_cdr(al_cdr(E)),
                                            al_at(al_cdr(Br), 0),
                                            al_at(al_cdr(Br), 1),
                                            al_at(al_cdr(Br), 2),
                                            al_at(al_cdr(Br), 3),
                                            Xctx,
                                            Tvmap,
                                            Ctx
                                        )
                                end;
                                false -> case (((Hn =:= "bind") orelse (Hn =:= "mv-let")) andalso
                                    (xal_proper_list_len(E) >= 4) andalso
                                    al_truthy(xal_proper_list_p(al_car(al_cdr(E))))) of
                                    true -> Ps = al_car(al_cdr(E)),
                                    Prod = al_nth(2, E),
                                    Vs = case ((is_list(Prod) andalso Prod =/= []) andalso
                                        al_truthy(xal_proper_list_p(Prod)) andalso
                                        (al_car(Prod) =:= values)) of
                                        true -> al_cdr(Prod);
                                        false -> nil
                                    end,
                                    Ptvs = xal_t9c_tvs_of(Prod, Tvenv, Locs, Amaps, Ctx),
                                    Base = xal_t9c_raw_drop_ps(Ps, Tvenv),
                                    Ntv = case (Vs =:= nil orelse Vs =:= []) of
                                        true -> xal_t9c_tvs_bind_all(Ps, Ptvs, Base);
                                        false -> xal_t9c_tvs_bind_vals(Ps, Vs, Tvenv, Base, Locs, Amaps, Ctx)
                                    end,
                                    Nloc = xal_t9c_raw_add_locs(Ps, Locs),
                                    Nam = xal_t9c_raw_drop_ps_b(Ps, Amaps),
                                    Vts = xat9_values_types(Prod, Xenv, al_at(Xctx, 0)),
                                    Pr = case al_truthy(xat9_budget_err_msg(Vts)) of
                                        true -> al_cons(nil, xat9_budget_err_msg(Vts));
                                        false -> xal_t9c_raw_check_expr(Prod, Tvenv, Locs, Amaps, Xenv, Xctx, Tvmap, Ctx)
                                    end,
                                    case al_null(al_car(Pr)) of
                                        true -> Pr;
                                        false ->
                                            Cr_2 = xal_t9c_raw_check_bind_ps(Ps, Vs, Prod, Ptvs, Tvmap, Tvenv, Locs, Amaps, Xenv, Xctx, Ctx),
                                            case al_null(al_car(Cr_2)) of
                                                true -> Cr_2;
                                                false ->
                                                    xal_t9c_raw_check_items(
                                                        al_cdr(al_cdr(al_cdr(E))),
                                                        Ntv,
                                                        Nloc,
                                                        Nam,
                                                        xat9_bind_types(Ps, Vts, Xenv, al_at(Xctx, 0), al_at(Xctx, 1)),
                                                        Xctx,
                                                        Tvmap,
                                                        Ctx
                                                    )
                                            end
                                    end;
                                    false -> case ((Hn =:= "lambda") andalso
                                        (xal_proper_list_len(E) >= 3) andalso
                                        al_truthy(xal_proper_list_p(al_car(al_cdr(E))))) of
                                        true -> Rest = al_cdr(al_cdr(E)),
                                        B = case ((is_list(Rest) andalso Rest =/= []) andalso
                                            (al_car(Rest) =:= '->') andalso
                                            al_pairp(al_cdr(Rest))) of
                                            true -> al_cdr(al_cdr(Rest));
                                            false -> Rest
                                        end,
                                        xal_t9c_raw_check_items(
                                            B,
                                            xal_t9c_raw_drop_ps(al_car(al_cdr(E)), Tvenv),
                                            xal_t9c_raw_add_locs(al_car(al_cdr(E)), Locs),
                                            xal_t9c_raw_drop_ps_b(al_car(al_cdr(E)), Amaps),
                                            xat9_bind_types(al_car(al_cdr(E)), nil, Xenv, al_at(Xctx, 0), al_at(Xctx, 1)),
                                            Xctx,
                                            Tvmap,
                                            Ctx
                                        );
                                        false -> case ((Hn =:= "match") andalso (xal_proper_list_len(E) >= 2)) of
                                            true -> Sr = xal_t9c_raw_check_expr(al_car(al_cdr(E)), Tvenv, Locs, Amaps, Xenv, Xctx, Tvmap, Ctx),
                                            case al_null(al_car(Sr)) of
                                                true -> Sr;
                                                false ->
                                                    Sty = xat9_type(al_car(al_cdr(E)), Xenv, al_at(Xctx, 0)),
                                                    case al_truthy(xat9_budget_err_msg(Sty)) of
                                                        true -> al_cons(nil, xat9_budget_err_msg(Sty));
                                                        false ->
                                                            xal_t9c_raw_check_match(
                                                                al_cdr(al_cdr(E)),
                                                                xal_t9c_tvs_of(al_car(al_cdr(E)), Tvenv, Locs, Amaps, Ctx),
                                                                Sty,
                                                                Tvenv,
                                                                Locs,
                                                                Amaps,
                                                                Xenv,
                                                                Xctx,
                                                                Tvmap,
                                                                Ctx
                                                            )
                                                    end
                                            end;
                                            false -> case ((Hn =:= "case") andalso (xal_proper_list_len(E) >= 2)) of
                                                true -> Sr_1 = xal_t9c_raw_check_expr(al_car(al_cdr(E)), Tvenv, Locs, Amaps, Xenv, Xctx, Tvmap, Ctx),
                                                case al_null(al_car(Sr_1)) of
                                                    true -> Sr_1;
                                                    false -> xal_t9c_raw_check_case(al_cdr(al_cdr(E)), Tvenv, Locs, Amaps, Xenv, Xctx, Tvmap, Ctx)
                                                end;
                                                false -> case (Hn =:= "cond") of
                                                    true -> xal_t9c_raw_check_cond(al_cdr(E), Tvenv, Locs, Amaps, Xenv, Xctx, Tvmap, Ctx);
                                                    false -> Pr_1 = case maps:is_key(Hn, Locs) of
                                                        true -> al_cons(true, true);
                                                        false -> case maps:is_key(Hn, al_at(Ctx, 8)) of
                                                            true -> xal_t9c_raw_check_pargs(
                                                                Hn,
                                                                maps:get(Hn, al_at(Ctx, 8), nil),
                                                                al_cdr(E),
                                                                Tvenv,
                                                                Locs,
                                                                Amaps,
                                                                Xenv,
                                                                Xctx,
                                                                Ctx
                                                            );
                                                            false -> case maps:is_key(Hn, al_at(Ctx, 3)) of
                                                                true -> G = maps:get(Hn, al_at(Ctx, 3), nil),
                                                                xal_t9c_raw_check_pargs(
                                                                    Hn,
                                                                    xal_t9c_gen_conc_psig(al_at(G, 4), xal_t9c_tvset(al_at(G, 2), #{}), nil),
                                                                    al_cdr(E),
                                                                    Tvenv,
                                                                    Locs,
                                                                    Amaps,
                                                                    Xenv,
                                                                    Xctx,
                                                                    Ctx
                                                                );
                                                                false -> case al_truthy(xal_t9c_operand_op_p(Hn)) of
                                                                    true -> xal_t9c_raw_check_op_args(Hn, al_cdr(E), Tvenv, Locs, Amaps, Xenv, Xctx, Ctx);
                                                                    false -> al_cons(true, true)
                                                                end
                                                            end
                                                        end
                                                    end,
                                                    case al_null(al_car(Pr_1)) of
                                                        true -> Pr_1;
                                                        false -> xal_t9c_raw_check_items(al_cdr(E), Tvenv, Locs, Amaps, Xenv, Xctx, Tvmap, Ctx)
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

%% Classifies a TV-mentioning return type as `'bare`, `'opt`, `'list`, `'vec`, or nil if concrete arms are permitted.
% local
% -spec xal_t9c_ret_tv_kind(any(), #{string() => any()}) -> any().
xal_t9c_ret_tv_kind(RawRet, Tvmap) ->
    case (is_atom(RawRet) andalso
        (not (RawRet =:= nil orelse RawRet =:= [])) andalso
        maps:is_key(string:lowercase(al_str(RawRet)), Tvmap)) of
        true -> bare;
        false -> case (not ((is_list(RawRet) andalso RawRet =/= []) andalso
            al_truthy(xal_proper_list_p(RawRet)) andalso
            is_atom(al_car(RawRet)) andalso
            (not al_null(al_car(RawRet))))) of
            true -> nil;
            false -> H = string:lowercase(al_str(al_car(RawRet))),
            N = xal_proper_list_len(RawRet),
            case ((N =:= 2) andalso (H =:= "?")) of
                true -> case (not al_null(xal_t9c_ret_tv_kind(al_nth(1, RawRet), Tvmap))) of
                    true -> opt;
                    false -> nil
                end;
                false -> case ((N =:= 2) andalso (H =:= "list")) of
                    true -> case (not al_null(xal_t9c_ret_tv_kind(al_nth(1, RawRet), Tvmap))) of
                        true -> list;
                        false -> nil
                    end;
                    false -> case (((N =:= 2) orelse (N =:= 3)) andalso ((H =:= "vec") orelse (H =:= "pvec"))) of
                        true -> case (not al_null(xal_t9c_ret_tv_kind(al_nth(1, RawRet), Tvmap))) of
                            true -> vec;
                            false -> nil
                        end;
                        false -> case ((N =:= 3) andalso (H =:= "pair")) of
                            true -> case ((not al_null(xal_t9c_ret_tv_kind(al_nth(1, RawRet), Tvmap))) orelse
                                (not al_null(xal_t9c_ret_tv_kind(al_nth(2, RawRet), Tvmap)))) of
                                true -> bare;
                                false -> nil
                            end;
                            false -> case ((N =:= 2) andalso al_pairp(al_nth(1, RawRet))) of
                                true -> xal_t9c_ret_tv_kind(al_car(RawRet), Tvmap);
                                false -> nil
                            end
                        end
                    end
                end
            end
        end
    end.

%% True for builtins that always return a concrete scalar type (i64/bool/str), never `any` or a caller TV.
% local
% -spec xal_t9c_conc_builtin_p(string()) -> boolean().
xal_t9c_conc_builtin_p(Hn) ->
    case xal_t9c_poly_scalar_p(Hn) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case xal_t9c_operand_op_p(Hn) of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    ((Hn =:= "/") orelse (Hn =:= "mod") orelse (Hn =:= "=") orelse (Hn =:= "char-code"))
            end
    end.

%% True when expression `e` (with no caller TVs) definitely has a concrete non-`any` static type.
% local
% -spec xal_t9c_expr_concrete_p(any(), #{string() => any()}, #{string() => boolean()}, #{string() => boolean()}, #{string() => boolean()}, list(any())) -> boolean().
xal_t9c_expr_concrete_p(E, Tvenv, Cenv, Locs, Amaps, Ctx) ->
    case (E =:= nil orelse E =:= []) of
        true -> nil;
        false -> case (is_number(E) orelse is_list(E) orelse (E =:= true)) of
            true -> true;
            false -> case is_atom(E) of
                true -> al_map_get_or(Cenv, string:lowercase(al_str(E)), nil);
                false -> case (not ((is_list(E) andalso E =/= []) andalso
                    al_truthy(xal_proper_list_p(E)) andalso
                    is_atom(al_car(E)) andalso
                    (not al_null(al_car(E))))) of
                    true -> nil;
                    false -> Hn = string:lowercase(al_str(al_car(E))),
                    case ((Hn =:= "quote") orelse (Hn =:= "quasiquote") orelse (Hn =:= "__xa_vec_lit")) of
                        true -> true;
                        false -> case ((Hn =:= "list") orelse (Hn =:= "vec")) of
                            true -> al_pairp(al_cdr(E));
                            false -> case ((Hn =:= "cons") orelse (Hn =:= "tuple") orelse (Hn =:= "map") orelse (Hn =:= "make-map")) of
                                true -> true;
                                false -> case (((Hn =:= "car") orelse (Hn =:= "cdr") orelse (Hn =:= "at") orelse (Hn =:= "vec-ref")) andalso
                                    al_pairp(al_cdr(E))) of
                                    true -> xal_t9c_expr_concrete_p(al_car(al_cdr(E)), Tvenv, Cenv, Locs, Amaps, Ctx);
                                    false -> case ((Hn =:= "nth") andalso al_pairp(al_cdr(E)) andalso al_pairp(al_cdr(al_cdr(E)))) of
                                        true -> xal_t9c_expr_concrete_p(al_nth(2, E), Tvenv, Cenv, Locs, Amaps, Ctx);
                                        false -> case (((Hn =:= "progn") orelse (Hn =:= "with-arena")) andalso al_pairp(al_cdr(E))) of
                                            true -> xal_t9c_expr_concrete_p(xal_t9c_raw_last(al_cdr(E)), Tvenv, Cenv, Locs, Amaps, Ctx);
                                            false -> case maps:is_key(Hn, Locs) of
                                                true -> nil;
                                                false -> case al_truthy(xal_t9c_conc_builtin_p(Hn)) of
                                                    true -> true;
                                                    false -> case maps:is_key(Hn, al_at(Ctx, 0)) of
                                                        true -> Trec = maps:get(maps:get(Hn, al_at(Ctx, 0), nil), al_at(Ctx, 1), nil),
                                                        Tm = xal_t9c_find_method(al_at(Trec, 2), Hn),
                                                        Tvs = al_put(#{}, string:lowercase(al_str(al_at(Trec, 1))), true),
                                                        ((not (Tm =:= nil orelse Tm =:= [])) andalso
                                                            (not al_truthy(xal_t9c_dynamic_ann_p(al_at(Tm, 2)))) andalso
                                                            (not al_truthy(xal_t9c_ty_mentions_tv_p(al_at(Tm, 2), Tvs))));
                                                        false -> case maps:is_key(Hn, al_at(Ctx, 3)) of
                                                            true -> G = maps:get(Hn, al_at(Ctx, 3), nil),
                                                            Sig = al_at(G, 5),
                                                            Rt = case ((is_list(Sig) andalso Sig =/= []) andalso (al_car(Sig) =:= '->') andalso al_pairp(al_cdr(Sig))) of
                                                                true -> al_car(al_cdr(Sig));
                                                                false -> nil
                                                            end,
                                                            Tvset = xal_t9c_tvset(al_at(G, 2), #{}),
                                                            ((not (Rt =:= nil orelse Rt =:= [])) andalso
                                                                (not al_truthy(xal_t9c_dynamic_ann_p(Rt))) andalso
                                                                (not al_truthy(xal_t9c_ty_mentions_tv_p(Rt, Tvset))));
                                                            false -> case maps:is_key(Hn, al_at(Ctx, 4)) of
                                                                true -> (not al_null(maps:get(Hn, al_at(Ctx, 4), nil)));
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
    end.

%% Threads `tvenv`, `cenv`, `locs`, and `amaps` through `let`/`let*`/`par-let` bindings for return-position checks.
% local
% -spec xal_t9c_ret_binds(any(), boolean(), #{string() => any()}, #{string() => any()}, #{string() => boolean()}, #{string() => boolean()}, #{string() => boolean()}, #{string() => boolean()}, #{string() => boolean()}, #{string() => boolean()}, #{string() => any()}, list(any())) -> list(any()).
xal_t9c_ret_binds(Bs, Seq, Itv, Ctv, Ic, Cc, Iloc, Cloc, Iam, Cam, Tvmap, Ctx) ->
    case (not (is_list(Bs) andalso Bs =/= [])) of
        true -> al_vec([Ctv, Cc, Cloc, Cam]);
        false ->
            B = al_car(Bs),
            Ut = case al_truthy(Seq) of
                true -> Ctv;
                false -> Itv
            end,
            Uc = case al_truthy(Seq) of
                true -> Cc;
                false -> Ic
            end,
            Ul = case al_truthy(Seq) of
                true -> Cloc;
                false -> Iloc
            end,
            Ua = case al_truthy(Seq) of
                true -> Cam;
                false -> Iam
            end,
            case (not ((is_list(B) andalso B =/= []) andalso
                al_truthy(xal_proper_list_p(B)) andalso
                (xal_proper_list_len(B) =:= 2))) of
                true -> xal_t9c_ret_binds(al_cdr(Bs), Seq, Itv, Ctv, Ic, Cc, Iloc, Cloc, Iam, Cam, Tvmap, Ctx);
                false ->
                    Bv = al_car(B),
                    Nm = xal_t9c_raw_binder_sym(Bv),
                    Ann = xat9_expand_ann(xal_t9c_raw_param_ann(Bv), al_at(Ctx, 9), xat9_vars(maps:keys(Tvmap), #{})),
                    Itvs = xal_t9c_tvs_of(al_nth(1, B), Ut, Ul, Ua, Ctx),
                    Iconc = case ((not (Ann =:= nil orelse Ann =:= [])) andalso (not (Ann =:= any))) of
                        true -> ((not al_truthy(xal_t9c_dynamic_ann_p(Ann))) andalso al_null(xal_t9c_ann_tvs(Ann, Tvmap, nil)));
                        false ->
                            case (Itvs =:= nil orelse Itvs =:= []) of
                                true ->
                                    xal_t9c_expr_concrete_p(al_nth(1, B), Ut, Uc, Ul, Ua, Ctx);
                                false -> nil
                            end
                    end,
                    IsAm = case case (not (Ann =:= nil orelse Ann =:= [])) of
                        true ->
                            xal_t9c_map_val_any_p(Ann);
                        false -> nil
                    end of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            case (Ann =:= nil orelse Ann =:= []) of
                                true ->
                                    xal_t9c_any_map_p(al_nth(1, B), Ul, Ua);
                                false -> nil
                            end
                    end,
                    Ntv = case (Nm =:= nil orelse Nm =:= []) of
                        true -> Ctv;
                        false -> case (Itvs =:= nil orelse Itvs =:= []) of
                            true -> maps:remove(string:lowercase(al_str(Nm)), Ctv);
                            false -> al_put(Ctv, string:lowercase(al_str(Nm)), Itvs)
                        end
                    end,
                    Nc = case (Nm =:= nil orelse Nm =:= []) of
                        true -> Cc;
                        false -> case al_truthy(Iconc) of
                            true -> al_put(Cc, string:lowercase(al_str(Nm)), true);
                            false -> maps:remove(string:lowercase(al_str(Nm)), Cc)
                        end
                    end,
                    Nloc = case (Nm =:= nil orelse Nm =:= []) of
                        true -> Cloc;
                        false -> al_put(Cloc, string:lowercase(al_str(Nm)), true)
                    end,
                    Nam = case (Nm =:= nil orelse Nm =:= []) of
                        true -> Cam;
                        false -> case al_truthy(IsAm) of
                            true -> al_put(Cam, string:lowercase(al_str(Nm)), true);
                            false -> maps:remove(string:lowercase(al_str(Nm)), Cam)
                        end
                    end,
                    xal_t9c_ret_binds(al_cdr(Bs), Seq, Itv, Ntv, Ic, Nc, Iloc, Nloc, Iam, Nam, Tvmap, Ctx)
            end
    end.

%% Checks every expression in `es` at a TV-typed return position.
% local
% -spec xal_t9c_check_ret_list(any(), any(), #{string() => any()}, #{string() => boolean()}, #{string() => boolean()}, #{string() => boolean()}, #{string() => any()}, list(any()), string()) -> {boolean(), any()}.
xal_t9c_check_ret_list(Es, Rkind, Tvenv, Cenv, Locs, Amaps, Tvmap, Ctx, Gname) ->
    case (not (is_list(Es) andalso Es =/= [])) of
        true -> al_cons(true, true);
        false ->
            R = xal_t9c_check_ret_tv(al_car(Es), Rkind, Tvenv, Cenv, Locs, Amaps, Tvmap, Ctx, Gname),
            case al_null(al_car(R)) of
                true -> R;
                false -> xal_t9c_check_ret_list(al_cdr(Es), Rkind, Tvenv, Cenv, Locs, Amaps, Tvmap, Ctx, Gname)
            end
    end.

%% Checks every `match` clause body result at a TV-typed return position.
% local
% -spec xal_t9c_check_ret_match(any(), list(string()), any(), #{string() => any()}, #{string() => boolean()}, #{string() => boolean()}, #{string() => boolean()}, #{string() => any()}, list(any()), string()) -> {boolean(), any()}.
xal_t9c_check_ret_match(Cls, Stags, Rkind, Tvenv, Cenv, Locs, Amaps, Tvmap, Ctx, Gname) ->
    case (not (is_list(Cls) andalso Cls =/= [])) of
        true -> al_cons(true, true);
        false ->
            Sp = xal_split_match_clause(al_car(Cls)),
            case (al_null(al_at(Sp, 0)) orelse (al_at(Sp, 1) =:= '__xt18a_end')) of
                true -> xal_t9c_check_ret_match(al_cdr(Cls), Stags, Rkind, Tvenv, Cenv, Locs, Amaps, Tvmap, Ctx, Gname);
                false ->
                    Ntv = xal_t9c_raw_tag_pat(al_at(Sp, 1), Stags, Tvenv),
                    Nc = xal_t9c_raw_pat_drop_b(al_at(Sp, 1), Cenv),
                    Nloc = xal_t9c_raw_pat_locs(al_at(Sp, 1), Locs),
                    Nam = xal_t9c_raw_pat_drop_b(al_at(Sp, 1), Amaps),
                    R = xal_t9c_check_ret_tv(xal_t9c_raw_last(al_at(Sp, 4)), Rkind, Ntv, Nc, Nloc, Nam, Tvmap, Ctx, Gname),
                    case al_null(al_car(R)) of
                        true -> R;
                        false -> xal_t9c_check_ret_match(al_cdr(Cls), Stags, Rkind, Tvenv, Cenv, Locs, Amaps, Tvmap, Ctx, Gname)
                    end
            end
    end.

%% Walks every result position of `e` when a constrained generic declares a TV-typed return (`rkind`),
%% rejecting concrete values (and `nil` at non-nullable returns) that cannot inhabit the caller type variable.
% local
% -spec xal_t9c_check_ret_tv(any(), any(), #{string() => any()}, #{string() => boolean()}, #{string() => boolean()}, #{string() => boolean()}, #{string() => any()}, list(any()), string()) -> {boolean(), any()}.
xal_t9c_check_ret_tv(E, Rkind, Tvenv, Cenv, Locs, Amaps, Tvmap, Ctx, Gname) ->
    Err = al_cons(nil, ("Trait error: concrete return value of generic " ++ Gname ++ " does not match its declared type variable return type")),
    case (E =:= nil orelse E =:= []) of
        true -> case ((Rkind =:= opt) orelse (Rkind =:= list)) of
            true -> al_cons(true, true);
            false -> Err
        end;
        false -> case (not ((is_list(E) andalso E =/= []) andalso
            al_truthy(xal_proper_list_p(E)) andalso
            is_atom(al_car(E)) andalso
            (not al_null(al_car(E))))) of
            true -> Etvs = xal_t9c_tvs_of(E, Tvenv, Locs, Amaps, Ctx),
            case ((Etvs =:= nil orelse Etvs =:= []) andalso
                al_truthy(xal_t9c_expr_concrete_p(E, Tvenv, Cenv, Locs, Amaps, Ctx))) of
                true -> Err;
                false -> al_cons(true, true)
            end;
            false -> Hn = string:lowercase(al_str(al_car(E))),
            N = xal_proper_list_len(E),
            case ((Hn =:= "list") andalso (N =:= 1)) of
                true -> case (Rkind =:= list) of
                    true -> al_cons(true, true);
                    false -> Err
                end;
                false -> case ((Hn =:= "vec") andalso (N =:= 1)) of
                    true -> case (Rkind =:= vec) of
                        true -> al_cons(true, true);
                        false -> Err
                    end;
                    false -> case (((Hn =:= "progn") orelse (Hn =:= "with-arena")) andalso al_pairp(al_cdr(E))) of
                        true -> xal_t9c_check_ret_tv(
                            xal_t9c_raw_last(al_cdr(E)),
                            Rkind,
                            Tvenv,
                            Cenv,
                            Locs,
                            Amaps,
                            Tvmap,
                            Ctx,
                            Gname
                        );
                        false -> case ((Hn =:= "if") andalso (N =:= 4)) of
                            true -> xal_t9c_check_ret_list(
                                [al_nth(2, E), al_nth(3, E)],
                                Rkind,
                                Tvenv,
                                Cenv,
                                Locs,
                                Amaps,
                                Tvmap,
                                Ctx,
                                Gname
                            );
                            false -> case ((Hn =:= "if") andalso (N =:= 3)) of
                                true -> xal_t9c_check_ret_list([al_nth(2, E), nil], Rkind, Tvenv, Cenv, Locs, Amaps, Tvmap, Ctx, Gname);
                                false -> case (((Hn =:= "when") orelse (Hn =:= "unless")) andalso al_pairp(al_cdr(E))) of
                                    true -> xal_t9c_check_ret_list(
                                        [xal_t9c_raw_last(al_cdr(E)), nil],
                                        Rkind,
                                        Tvenv,
                                        Cenv,
                                        Locs,
                                        Amaps,
                                        Tvmap,
                                        Ctx,
                                        Gname
                                    );
                                    false -> case (Hn =:= "cond") of
                                        true -> xal_t9c_check_ret_list(
                                            xal_t9c_cond_results(al_cdr(E), nil),
                                            Rkind,
                                            Tvenv,
                                            Cenv,
                                            Locs,
                                            Amaps,
                                            Tvmap,
                                            Ctx,
                                            Gname
                                        );
                                        false -> case ((Hn =:= "case") andalso (N >= 2)) of
                                            true -> xal_t9c_check_ret_list(
                                                xal_t9c_case_results(al_cdr(al_cdr(E)), nil),
                                                Rkind,
                                                Tvenv,
                                                Cenv,
                                                Locs,
                                                Amaps,
                                                Tvmap,
                                                Ctx,
                                                Gname
                                            );
                                            false -> case ((Hn =:= "match") andalso (N >= 2)) of
                                                true -> xal_t9c_check_ret_match(
                                                    al_cdr(al_cdr(E)),
                                                    xal_t9c_tvs_of(al_car(al_cdr(E)), Tvenv, Locs, Amaps, Ctx),
                                                    Rkind,
                                                    Tvenv,
                                                    Cenv,
                                                    Locs,
                                                    Amaps,
                                                    Tvmap,
                                                    Ctx,
                                                    Gname
                                                );
                                                false -> case (Hn =:= "or") of
                                                    true -> case al_null(al_cdr(E)) of
                                                        true -> xal_t9c_check_ret_tv(nil, Rkind, Tvenv, Cenv, Locs, Amaps, Tvmap, Ctx, Gname);
                                                        false -> case al_null(al_cdr(al_cdr(E))) of
                                                            true -> xal_t9c_check_ret_tv(al_car(al_cdr(E)), Rkind, Tvenv, Cenv, Locs, Amaps, Tvmap, Ctx, Gname);
                                                            false -> Etvs_1 = xal_t9c_tvs_of(E, Tvenv, Locs, Amaps, Ctx),
                                                            case ((Etvs_1 =:= nil orelse Etvs_1 =:= []) andalso
                                                                al_truthy(xal_t9c_expr_concrete_p(xal_t9c_raw_last(al_cdr(E)), Tvenv, Cenv, Locs, Amaps, Ctx))) of
                                                                true -> Err;
                                                                false -> al_cons(true, true)
                                                            end
                                                        end
                                                    end;
                                                    false -> case ((Hn =:= "and") andalso al_pairp(al_cdr(E))) of
                                                        true -> xal_t9c_check_ret_list(
                                                            case (N > 2) of
                                                                true -> [xal_t9c_raw_last(al_cdr(E)), nil];
                                                                false -> al_cdr(E)
                                                            end,
                                                            Rkind,
                                                            Tvenv,
                                                            Cenv,
                                                            Locs,
                                                            Amaps,
                                                            Tvmap,
                                                            Ctx,
                                                            Gname
                                                        );
                                                        false -> case (((Hn =:= "let") orelse (Hn =:= "let*") orelse (Hn =:= "par-let")) andalso
                                                            (N >= 3) andalso
                                                            al_truthy(xal_proper_list_p(al_car(al_cdr(E))))) of
                                                            true -> Br = xal_t9c_ret_binds(
                                                                al_car(al_cdr(E)),
                                                                (Hn =:= "let*"),
                                                                Tvenv,
                                                                Tvenv,
                                                                Cenv,
                                                                Cenv,
                                                                Locs,
                                                                Locs,
                                                                Amaps,
                                                                Amaps,
                                                                Tvmap,
                                                                Ctx
                                                            ),
                                                            xal_t9c_check_ret_tv(
                                                                xal_t9c_raw_last(al_cdr(al_cdr(E))),
                                                                Rkind,
                                                                al_at(Br, 0),
                                                                al_at(Br, 1),
                                                                al_at(Br, 2),
                                                                al_at(Br, 3),
                                                                Tvmap,
                                                                Ctx,
                                                                Gname
                                                            );
                                                            false -> case (((Hn =:= "bind") orelse (Hn =:= "mv-let")) andalso
                                                                (N >= 4) andalso
                                                                al_truthy(xal_proper_list_p(al_car(al_cdr(E))))) of
                                                                true -> Ps = al_car(al_cdr(E)),
                                                                Prod = al_nth(2, E),
                                                                Vs = case ((is_list(Prod) andalso Prod =/= []) andalso
                                                                    al_truthy(xal_proper_list_p(Prod)) andalso
                                                                    (al_car(Prod) =:= values)) of
                                                                    true -> al_cdr(Prod);
                                                                    false -> nil
                                                                end,
                                                                Base = xal_t9c_raw_drop_ps(Ps, Tvenv),
                                                                Ntv = case (Vs =:= nil orelse Vs =:= []) of
                                                                    true -> xal_t9c_tvs_bind_all(Ps, xal_t9c_tvs_of(Prod, Tvenv, Locs, Amaps, Ctx), Base);
                                                                    false -> xal_t9c_tvs_bind_vals(Ps, Vs, Tvenv, Base, Locs, Amaps, Ctx)
                                                                end,
                                                                xal_t9c_check_ret_tv(
                                                                    xal_t9c_raw_last(al_cdr(al_cdr(al_cdr(E)))),
                                                                    Rkind,
                                                                    Ntv,
                                                                    xal_t9c_raw_drop_ps_b(Ps, Cenv),
                                                                    xal_t9c_raw_add_locs(Ps, Locs),
                                                                    xal_t9c_raw_drop_ps_b(Ps, Amaps),
                                                                    Tvmap,
                                                                    Ctx,
                                                                    Gname
                                                                );
                                                                false -> Etvs_2 = xal_t9c_tvs_of(E, Tvenv, Locs, Amaps, Ctx),
                                                                case ((Etvs_2 =:= nil orelse Etvs_2 =:= []) andalso
                                                                    al_truthy(xal_t9c_expr_concrete_p(E, Tvenv, Cenv, Locs, Amaps, Ctx))) of
                                                                    true -> Err;
                                                                    false -> al_cons(true, true)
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

%% Skips leading contract clauses (`requires`/`ensures`/`decreases`) to locate body expression forms.
% local
% -spec xal_t9c_raw_body_exprs(any()) -> any().
xal_t9c_raw_body_exprs(Es) ->
    case (not (is_list(Es) andalso Es =/= [])) of
        true -> nil;
        false -> case al_truthy(begin
            H = xal_t9c_head(al_car(Es)),
            ((H =:= "requires") orelse (H =:= "ensures") orelse (H =:= "decreases"))
        end) of
            true -> xal_t9c_raw_body_exprs(al_cdr(Es));
            false -> Es
        end
    end.

%% Pre-substitution caller-TV flow and return-type audit of one constrained generic body: refuses caller-TV flows
%% through control/binder forms, typed relabels, direct lambdas, and concrete returns at TV-typed return positions.
% local
% -spec xal_t9c_check_generic_raw(list(any()), #{string() => any()}, list(any())) -> {boolean(), any()}.
xal_t9c_check_generic_raw(G, Tvmap, Cctx) ->
    Tvenv = xal_t9c_raw_param_tvenv(al_at(G, 4), Tvmap, #{}),
    Cenv = xal_t9c_raw_param_cenv(al_at(G, 4), Tvmap, #{}),
    Locs = xal_t9c_raw_add_locs(al_at(G, 4), #{}),
    Amaps = xal_t9c_raw_param_amaps(al_at(G, 4), #{}),
    Sig = al_at(G, 5),
    HasRet = ((is_list(Sig) andalso Sig =/= []) andalso (al_car(Sig) =:= '->') andalso al_pairp(al_cdr(Sig))),
    RawRet = case al_truthy(HasRet) of
        true -> al_car(al_cdr(Sig));
        false -> nil
    end,
    Bexprs = xal_t9c_raw_body_exprs(al_at(G, 6)),
    Blast = xal_t9c_raw_last(Bexprs),
    Gname = string:lowercase(al_str(al_at(G, 1))),
    Vars = xat9_vars(al_at(G, 2), #{}),
    Esigs = al_put(al_at(Cctx, 9), '__xat9_vars', Vars),
    Xctx = al_vec([Esigs, Vars]),
    Xenv = xat9_bind_types(al_at(G, 4), nil, #{}, Esigs, Vars),
    ShapeError = xat9_audit(Gname, Vars, al_at(G, 4), Bexprs, RawRet, al_at(Cctx, 9)),
    Br = case al_truthy(ShapeError) of
        true -> al_cons(nil, ShapeError);
        false -> xal_t9c_raw_check_items(Bexprs, Tvenv, Locs, Amaps, Xenv, Xctx, Tvmap, Cctx)
    end,
    case al_null(al_car(Br)) of
        true -> Br;
        false ->
            ExpRet = case al_truthy(HasRet) of
                true -> xat9_expand_ann(RawRet, al_at(Cctx, 9), Vars);
                false -> nil
            end,
            RetTvs = case al_truthy(HasRet) of
                true -> xal_t9c_ann_tvs(ExpRet, Tvmap, nil);
                false -> nil
            end,
            Btvs = case (Blast =:= nil orelse Blast =:= []) of
                true -> nil;
                false -> xal_t9c_tvs_of(Blast, Tvenv, Locs, Amaps, Cctx)
            end,
            Rkind = case (al_truthy(HasRet) andalso
                (not (RetTvs =:= nil orelse RetTvs =:= [])) andalso
                (not al_truthy(xal_t9c_dynamic_ann_p(ExpRet)))) of
                true -> xal_t9c_ret_tv_kind(ExpRet, Tvmap);
                false -> nil
            end,
            case (ExpRet =:= '__xat9_budget_err') of
                true -> al_cons(nil, "Type alias expansion size limit exceeded");
                false -> case (al_truthy(HasRet) andalso
                    (not al_truthy(xal_t9c_dynamic_ann_p(ExpRet))) andalso
                    (not (Blast =:= nil orelse Blast =:= [])) andalso
                    (not al_truthy(xal_t9c_str_subset_p(Btvs, RetTvs))) andalso
                    (not (al_truthy(xat9_slot_ok_p(ExpRet, Blast, Xenv, al_at(Xctx, 0))) andalso
                        (not (al_truthy(xal_t9c_fn_slot_p(ExpRet)) andalso al_truthy(xat9_tail_lambda_p(Blast))))))) of
                    true -> al_cons(nil, ("Trait error: return value of generic " ++ Gname ++ " of a caller type variable does not match its declared return type"));
                    false -> case ((not (Rkind =:= nil orelse Rkind =:= [])) andalso (is_list(Bexprs) andalso Bexprs =/= [])) of
                        true -> xal_t9c_check_ret_tv(Blast, Rkind, Tvenv, Cenv, Locs, Amaps, Tvmap, Cctx, Gname);
                        false -> al_cons(true, true)
                    end
                end
            end
    end.

%% Round 53/55/57 T9C negative extraction parity cases (kept in shard so `xal-st-t9c-extract-negs` stays under cap).
% local
% -spec xal_st_t9c_r55_negs() -> list(string()).
xal_st_t9c_r55_negs() ->
    S = xal_st_t9c_r16_sink(),
    [
        (S ++ "(impl (Ord bool) (def cmp ((x bool) (y bool)) -> i64 (if x 1 0))) (def (bad (b Sh)) ((x b)) -> i64 (cmp (fx= (car (list x)) 0) t)) (def top () -> i64 (bad 5))"),
        (S ++ "(impl (Ord bool) (def cmp ((x bool) (y bool)) -> i64 (if x 1 0))) (def (bad (b Sh)) ((x b)) -> i64 (cmp (< (car (list x)) 1) t)) (def top () -> i64 (bad 5))"),
        (S ++ "(impl (Ord str) (def cmp ((x str) (y str)) -> i64 0)) (def (bad (b Sh)) ((x b)) -> i64 (cmp (cat (car (list x)) \"a\") \"a\")) (def top () -> i64 (bad 5))"),
        (S ++ "(def h ((v i64)) -> i64 v) (def (bad (b Sh)) ((x b)) -> i64 (cmp (h (car (list x))) 0)) (def top () -> i64 (bad 5))"),
        (S ++ "(struct Box (v i64)) (def (bad (b Sh)) ((x b)) -> i64 (cmp (Box-v (make-Box (car (list x)))) 0)) (def top () -> i64 (bad 5))"),
        (S ++ "(struct Box (v i64)) (def (bad (b Sh)) ((x b) (bx Box)) -> i64 (cmp (Box-v (Box-with-v bx (car (list x)))) 0)) (def top ((bx Box)) -> i64 (bad 5 bx))"),
        (S ++ "(trait (Ord2 a) (cmp2 ((x a) (k i64)) -> i64)) (impl (Ord2 i64) (def cmp2 ((x i64) (k i64)) -> i64 k)) (def (bad (b Sh)) ((x b)) -> i64 (cmp2 1 x)) (def top () -> i64 (bad 5))"),
        (S ++ "(def (gk (a Ord)) ((x a) (k i64)) -> i64 (cmp x x)) (def (bad (b Sh)) ((x b)) -> i64 (gk 1 x)) (def top () -> i64 (bad 5))"),
        (S ++ "(def (bad (b Sh)) ((x b)) -> i64 x) (def top () -> i64 (bad 5))"),
        (S ++ "(def (bad (b Sh)) ((x b) (c bool)) -> i64 (if c x 0)) (def top () -> i64 (bad 5 t))"),
        (S ++ "(def (bad (b Sh)) ((x b) (c bool)) -> i64 (cond (c x) (t 0))) (def top () -> i64 (bad 5 t))"),
        (S ++ "(def (bad (b Sh)) ((x b) (k i64)) -> i64 (case k (1 x) (else 0))) (def top () -> i64 (bad 5 1))"),
        (S ++ "(def (bad (b Sh)) ((x b)) -> i64 (and t x)) (def top () -> i64 (bad 5))"),
        (S ++ "(def (bad (b Sh)) ((x b)) -> i64 (or nil x)) (def top () -> i64 (bad 5))"),
        (S ++ "(def (bad (b Sh)) ((x b) (c bool)) -> i64 (if c (progn x) 0)) (def top () -> i64 (bad 5 t))"),
        (S ++ "(def (bad (b Sh)) ((x b)) -> i64 ((lambda ((v i64)) v) x)) (def top () -> i64 (bad 5))"),
        (S ++ "(def (bad (b Sh)) ((x b)) -> i64 (bind ((u i64) (w i64)) (values x x) u)) (def top () -> i64 (bad 5))"),
        (S ++ "(def (bad (b Sh)) ((x b)) -> i64 (mv-let ((u i64) (w i64)) (values x x) u)) (def top () -> i64 (bad 5))"),
        (S ++ "(def h ((v i64)) -> i64 v) (def (bad (b Sh)) ((x b)) -> i64 (h (or nil x))) (def top () -> i64 (bad 5))"),
        (S ++ "(def h ((v i64)) -> i64 v) (def (bad (b Sh)) ((x b)) -> i64 (bind (u) (values x) (h u))) (def top () -> i64 (bad 5))"),
        (S ++ "(def h ((v i64)) -> i64 v) (data (Opt a) (Som (v a)) (Non)) (def (bad (b Sh)) ((x b)) -> i64 (match (Som x) ((Som y) (h y)) (Non 0))) (def top () -> i64 (bad 5))"),
        (S ++ "(def h ((v i64)) -> i64 v) (def (bad (b Sh)) ((x b)) -> i64 (h (at (vec x) 0))) (def top () -> i64 (bad 5))"),
        (S ++ "(def h ((v i64)) -> i64 v) (def (bad (b Sh)) ((x b)) -> i64 (h (nth 0 (list x)))) (def top () -> i64 (bad 5))"),
        (S ++ "(def h ((v i64)) -> i64 v) (def (bad (b Sh)) ((x b)) -> i64 (h (cdr (cons 1 x)))) (def top () -> i64 (bad 5))"),
        (S ++ "(def (bad (b Sh)) ((x b)) -> b 0) (def top () -> i64 (bad 5))"),
        (S ++ "(def (bad (b Sh)) ((x b)) -> b (progn 0)) (def top () -> i64 (bad 5))"),
        (S ++ "(def (bad (b Sh)) ((x b)) -> b (fx+ 0 0)) (def top () -> i64 (bad 5))"),
        (S ++ "(def (bad (b Sh)) ((x b)) -> (list b) (list 0)) (def top () -> i64 (len (bad 5)))"),
        (S ++ "(def (bad (b Sh)) ((x b) (c bool)) -> b (if c x 0)) (def top () -> i64 (bad 5 t))"),
        (S ++ "(module mm (export h) (def h ((v i64)) -> i64 v)) (import mm) (def (bad (b Sh)) ((x b)) -> i64 (progn (mm/h x) 0)) (def top () -> i64 (bad 5))"),
        (S ++ "(module mm (export Pt make-Pt Pt-x) (struct Pt (x i64))) (import mm) (def (bad (b Sh)) ((x b)) -> i64 (progn (mm/make-Pt x) 0)) (def top () -> i64 (bad 5))"),
        (S ++ "(trait (Ord3 a) (cmp3 ((x a) (k (list any))) -> i64)) (impl (Ord3 i64) (def cmp3 ((x i64) (k (list any))) -> i64 0)) (def (bad (b Sh)) ((x b)) -> i64 (cmp3 1 (list x))) (def top () -> i64 (bad 5))"),
        (S ++ "(def hf ((f (fn () i64))) -> i64 0) (def (bad (b Sh)) ((x b) (c bool)) -> i64 (hf (if c (lambda () x) (lambda () 0)))) (def top () -> i64 (bad 5 t))"),
        (S ++ "(def (bad (b Sh)) ((x b) (c bool)) -> (fn () b) (lambda () (if c x 0))) (def top () -> i64 (progn (bad 5 t) 0))"),
        (S ++ "(def (bad (b Sh)) ((x b) (k i64)) -> b (case k (1 x))) (def top () -> i64 (bad 5 1))"),
        (S ++ "(def (bad (b Sh)) ((x b)) -> i64 (progn (list-head-or x 0) 0)) (def top () -> i64 (bad 5))"),
        (S ++ "(type (D0 a) (pair a a)) (type (D1 a) (D0 (D0 a))) (type (D2 a) (D1 (D1 a))) (type (D3 a) (D2 (D2 a))) (type (D4 a) (D3 (D3 a))) (type (D5 a) (D4 (D4 a))) (def (bad (b Sh)) ((x b) (y (D5 i64))) -> i64 0) (def top () -> i64 0)"),
        (S ++ "(def h ((v i64)) -> i64 v) (def (bad (b Sh)) ((x b)) -> i64 (let (((u any) x)) (h u))) (def top () -> i64 (bad 5))"),
        (S ++ "(def h ((v i64)) -> i64 v) (def (bad (b Sh)) ((x b)) -> i64 (let (((u (? any)) x)) (h u))) (def top () -> i64 (bad 5))"),
        (S ++ "(type AnyT any) (def h ((v i64)) -> i64 v) (def (bad (b Sh)) ((x b)) -> i64 (let (((u AnyT) x)) (h u))) (def top () -> i64 (bad 5))"),
        (S ++ "(def (bad (b Sh)) ((x b)) -> b (let (((u any) 0)) u)) (def top () -> i64 (bad 5))"),
        (S ++ "(def hlf ((fs (list (fn () i64)))) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (hlf (list (lambda () x) (lambda () 0)))) (def top () -> i64 (bad 5))"),
        (S ++ "(def hvf ((fs (vec (fn () i64)))) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (hvf (vec (lambda () x) (lambda () 0)))) (def top () -> i64 (bad 5))"),
        (S ++ "(def hlf ((fs (list (fn () i64)))) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (hlf (reverse (list (lambda () x) (lambda () 0))))) (def top () -> i64 (bad 5))"),
        (S ++ "(def (dup a) ((v a)) -> (pair a a) (cons v v)) (def h ((v i64)) -> i64 v) (def (bad (b Sh)) ((x b)) -> i64 (h (dup (dup (dup (dup (dup (dup (dup (dup (dup (dup (dup (dup (dup (dup 1)))))))))))))))) (def top () -> i64 0)"),
        (S ++ "(def hli ((xs (list i64))) -> i64 0) (def (bad (b Sh)) ((x b) (m (map str any))) -> i64 (hli (append (list x) (get m \"k\")))) (def top ((m (map str any))) -> i64 (bad 5 m))"),
        (S ++ "(def hli ((xs (list i64))) -> i64 0) (def (bad (b Sh)) ((x b) (ys list)) -> i64 (hli (append (list x) ys))) (def top ((ys list)) -> i64 (bad 5 ys))"),
        (S ++ "(def hli ((xs (list i64))) -> i64 0) (def (bad (b Sh)) ((x b) (m (map str any))) -> i64 (hli (append (list 0) (get m \"k\") (list x)))) (def top ((m (map str any))) -> i64 (bad 5 m))"),
        (S ++ "(def hli ((xs (list i64))) -> i64 0) (def (bad (b Sh)) ((x b) (ws (list any))) -> i64 (hli (append (list x) ws))) (def top ((ws (list any))) -> i64 (bad 5 ws))"),
        (S ++ "(def hli ((xs (list i64))) -> i64 0) (def (bad (b Sh)) ((x b) (tp (tuple i64 str))) -> i64 (hli (list x (vec-ref tp 0)))) (def top ((tp (tuple i64 str))) -> i64 (bad 5 tp))"),
        (S ++ "(def (bad (b Sh)) ((x b) (tp (tuple i64 str))) -> (list i64) (list x (vec-ref tp 0))) (def top ((tp (tuple i64 str))) -> i64 (len (bad 5 tp)))"),
        (S ++ "(def hlf ((fs (list (fn () i64)))) -> i64 0) (def (bad (b Sh)) ((x b) (tp (tuple (fn () i64) str))) -> i64 (hlf (list (lambda () x) (vec-ref tp 0)))) (def top ((tp (tuple (fn () i64) str))) -> i64 (bad 5 tp))"),
        (S ++ "(def hli ((xs (list i64))) -> i64 0) (def (bad (b Sh)) ((x b) (pl (pair i64 (list i64)))) -> i64 (hli (list x (nth 1 pl)))) (def top ((pl (pair i64 (list i64)))) -> i64 (bad 5 pl))"),
        (S ++ "(def hli ((xs (list i64))) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (hli (append (append (append (append (append (append (append (append (append (append (append (append (append (append (append (append (append (append (append (append (append (append (append (append (list x) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)) (list 0)))) (def top () -> i64 (bad 5))"),
        (S ++ "(def h ((v i64)) -> i64 v) (def (bad (b Sh)) ((x b)) -> i64 (let (((tp (tuple b i64)) (vec x 0))) (h (vec-get-or tp 0 0)))) (def top () -> i64 (bad 5))"),
        (S ++ "(def h ((v i64)) -> i64 v) (def (bad (b Sh)) ((x b)) -> i64 (let (((tp (tuple b i64)) (vec x 0))) (h (vec-get-or tp -2 \"s\")))) (def top () -> i64 (bad 5))"),
        (S ++ "(def hli ((xs (list i64))) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (hli (cons ((lambda (z) z) x) (list 0)))) (def top () -> i64 (bad 5))"),
        (S ++ "(def hm ((m (map str i64))) -> i64 0) (def (bad (b Sh)) ((x b) (m (map str i64))) -> i64 (hm (put m \"k\" ((lambda (z) z) x)))) (def top ((m (map str i64))) -> i64 (bad 5 m))"),
        (S ++ "(def (bad (b Sh)) ((x b)) -> (list i64) (append (list 0) (list ((lambda (z) z) x)))) (def top () -> i64 (len (bad 5)))"),
        (S ++ "(def hv ((v (vec i64))) -> i64 0) (def (bad (b Sh)) ((x b) (v (vec i64))) -> i64 (hv (vec-set v 0 ((lambda (z) z) x)))) (def top ((v (vec i64))) -> i64 (bad 5 v))"),
        (S ++ "(def hm ((m (map str i64))) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let* ((m (map)) (m2 (put m \"k\" x))) (hm m))) (def top () -> i64 (bad 5))"),
        (S ++ "(def (pk a) ((m (map str a)) (v a)) -> (map str a) (put m \"k\" v)) (def hm ((m (map str i64))) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let ((m (map))) (progn (pk m x) (hm m)))) (def top () -> i64 (bad 5))"),
        (S ++ "(def hvf ((fs (vec (fn (i64) i64)))) -> i64 0) (def (bad (b Sh)) ((x b) d) -> i64 (let (((v (vec (fn (b) i64))) (vec (lambda ((q b)) 0)))) (hvf (vec-set v 0 d)))) (def top () -> i64 (bad 5 0))"),
        (S ++ "(def hmf ((m (map str (fn (i64) i64)))) -> i64 0) (def (bad (b Sh)) ((x b) d) -> i64 (let (((m (map str (fn (b) i64))) (put (map) \"a\" (lambda ((q b)) 0)))) (hmf (put m \"k\" d)))) (def top () -> i64 (bad 5 0))"),
        (S ++ "(def hf ((f (fn (i64) i64))) -> i64 0) (def (bad (b Sh)) ((x b) d) -> i64 (let (((tp (tuple (fn (b) i64) i64)) (vec (lambda ((q b)) 0) 0))) (hf (vec-get-or tp 0 d)))) (def top () -> i64 (bad 5 0))"),
        (S ++ "(def hf ((f (fn (i64) i64))) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let (((tp (tuple (fn (b) i64) i64)) (vec (lambda ((q b)) 0) 0))) (hf (vec-get-or tp 0 (lambda (q) q))))) (def top () -> i64 (bad 5))"),
        (S ++ "(def (g (b Sh)) ((x b) (xs (list i64))) -> i64 (let ((y (car xs))) (if (functionp y) 1 0))) (def top ((xs (list i64))) -> i64 (g 5 xs))"),
        (S ++ "(def (g (b Sh)) ((x b) (xs (list i64))) -> i64 (let (((y i64) (car xs))) (if (functionp y) 1 0))) (def top ((xs (list i64))) -> i64 (g 5 xs))"),
        (S ++ "(def (g (b Sh)) ((x b) (xs (list i64))) -> i64 (let ((x (car xs))) (if (functionp x) 1 0))) (def top ((xs (list i64))) -> i64 (g 5 xs))"),
        (S ++ "(impl (Sh bool) (def shw ((x bool)) -> i64 (if x 1 0))) (def (g (b Sh)) ((x b)) -> bool (functionp x)) (def top () -> i64 (if (g t) 1 0))"),
        (S ++ "(def hm ((m (map str i64))) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let ((m (map))) (let ((m2 (put m \"k\" x))) (hm m)))) (def top () -> i64 (bad 5))"),
        (S ++ "(def hm ((m (map str i64))) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let ((m (map))) (let ((f (lambda () (put m \"k\" x)))) (hm m)))) (def top () -> i64 (bad 5))"),
        (S ++ "(def hm ((m (map str i64))) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let ((m (map))) (hm m) (put m \"k\" x) 0)) (def top () -> i64 (bad 5))"),
        (S ++ "(def hm ((m (map str i64))) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let* ((m (map)) (m2 (if t (put m \"k\" x) m))) (hm m))) (def top () -> i64 (bad 5))"),
        (S ++ "(data (D a) (functionp (v a)) (Nn)) (def h ((n i64)) -> i64 (ensures (= result 0)) (if (functionp n) 1 0)) (def top () -> i64 (h 3))"),
        (S ++ "(def (functionp a) ((v a)) -> bool t) (def h ((n i64)) -> i64 (ensures (= result 0)) (if (functionp n) 1 0)) (def top () -> i64 (h 3))"),
        (S ++ "(def- (functionp a) ((v a)) -> bool t) (def h ((n i64)) -> i64 (ensures (= result 0)) (if (functionp n) 1 0)) (def top () -> i64 (h 3))"),
        (S ++ "(defun-local (functionp a) ((v a)) -> bool t) (def h ((n i64)) -> i64 (ensures (= result 0)) (if (functionp n) 1 0)) (def top () -> i64 (h 3))"),
        (S ++ "(data (D a) (functionp (v a)) (Nn)) (def (g (b Sh)) ((x b) (n i64)) -> i64 (ensures (= result 0)) (if (functionp n) 1 0)) (def top () -> i64 (g 5 3))"),
        (S ++ "(def hm ((m (map str i64))) -> i64 0) (def (pk a) ((m (map str a)) (v a)) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let* ((m (map)) (m2 (if (null x) m m))) (progn (pk m2 x) (hm m)))) (def top () -> i64 (bad 5))"),
        (S ++ "(def hm ((m (map str i64))) -> i64 0) (def (pk a) ((m (map str a)) (v a)) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let* ((m (map)) (m2 (if (null x) m (map)))) (progn (pk m2 x) (hm m)))) (def top () -> i64 (bad 5))"),
        (S ++ "(def hm ((m (map str i64))) -> i64 0) (def (pk a) ((m (map str a)) (v a)) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let* ((m (map)) (m2 (or m m))) (progn (pk m2 x) (hm m)))) (def top () -> i64 (bad 5))"),
        (S ++ "(def hm ((m (map str i64))) -> i64 0) (def (pk a) ((m (map str a)) (v a)) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let* ((m (map)) (m2 (cond ((null x) m) (t m)))) (progn (pk m2 x) (hm m)))) (def top () -> i64 (bad 5))"),
        (S ++ "(def hm ((m (map str i64))) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let* ((m (map)) (vv (vec m))) (let (((mb (map str b)) (vec-ref vv 0))) (hm m)))) (def top () -> i64 (bad 5))"),
        (S ++ "(def hm ((m (map str i64))) -> i64 0) (def (pk a) ((m (map str a)) (v a)) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let* ((m (map)) (ll (list m))) (progn (pk (car ll) x) (hm m)))) (def top () -> i64 (bad 5))"),
        (S ++ "(def hm ((m (map str i64))) -> i64 0) (def (pk a) ((m (map str a)) (v a)) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let* ((m (map)) (vv (vec m))) (progn (pk (vec-get-or vv 0 m) x) (hm m)))) (def top () -> i64 (bad 5))"),
        (S ++ "(def hm ((m (map str i64))) -> i64 0) (def (pk a) ((m (map str a)) (v a)) -> i64 0) (struct (Bx a) (v a)) (def (bad (b Sh)) ((x b)) -> i64 (let* ((m (map)) (bx (make-Bx m))) (progn (pk (Bx-v bx) x) (hm m)))) (def top () -> i64 (bad 5))"),
        (S ++ "(def hm ((m (map str i64))) -> i64 0) (def (pk a) ((m (map str a)) (v a)) -> i64 0) (data (Op a) (Sm (v a)) (Nn)) (def (bad (b Sh)) ((x b)) -> i64 (let* ((m (map)) (o (Sm m))) (progn (match o ((Sm mm) (pk mm x)) (Nn 0)) (hm m)))) (def top () -> i64 (bad 5))"),
        (S ++ "(def hm ((m (map str i64))) -> i64 0) (def (pk a) ((m (map str a)) (v a)) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let ((m (if (null x) (map) (map)))) (progn (pk m x) (hm m)))) (def top () -> i64 (bad 5))"),
        (S ++ "(def hm ((m (map str i64))) -> i64 0) (def (pk a) ((m (map str a)) (v a)) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let ((m (or nil (map)))) (progn (pk m x) (hm m)))) (def top () -> i64 (bad 5))"),
        (S ++ "(def hm ((m (map str i64))) -> i64 0) (def (bad (b Sh)) ((x b)) -> i64 (let ((m (map))) (progn (vec (hm m) (put m \"k\" x)) 0))) (def top () -> i64 (bad 5))")
    ].

%% Round 53/55/57/63/65/67 T9C positive extraction parity controls: gradual joins, map get, narrowing, T12 refinements.
% local
% -spec xal_st_t9c_r55_poss() -> list(string()).
xal_st_t9c_r55_poss() ->
    S = xal_st_t9c_r16_sink(),
    [
        (S ++ "(impl (Ord bool) (def cmp ((x bool) (y bool)) -> i64 (if x 1 0))) (def (good (b Sh)) ((xs (list b))) -> i64 (cmp (null xs) nil)) (def top ((w (list i64))) -> i64 (good w))"),
        (S ++ "(def (gk (a Ord)) ((x a) (k (list any))) -> i64 (cmp x x)) (def (good (b Sh)) ((x b)) -> i64 (gk 1 (list x))) (def top () -> i64 (good 5))"),
        (S ++ "(def h ((v i64)) -> i64 v) (def (good (b Sh)) ((x b)) -> i64 (h (get (put (map) \"k\" x) \"k\"))) (def top () -> i64 (good 5))"),
        (S ++ "(def h ((v i64)) -> i64 v) (def (good (b Sh)) ((x b) (c bool)) -> i64 (h (cond (c x) (t 0)))) (def top () -> i64 (good 5 t))"),
        (S ++ "(def h ((v i64)) -> i64 v) (def (good (b Sh)) ((x b)) -> i64 (h (or x 0))) (def top () -> i64 (good 5))"),
        (S ++ "(def ap ((f (fn () any))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (ap (lambda () x))) (def top () -> i64 (good 5))"),
        (S ++ "(def hf ((f (fn () i64))) -> i64 0) (def (good (b Sh)) ((x b) (c bool)) -> i64 (let ((f (if c (lambda () x) (lambda () 0)))) (hf f))) (def top () -> i64 (good 5 t))"),
        (S ++ "(def (good (b Sh)) ((x b) (c bool)) -> b (let (((u (or b str)) (if c x \"s\"))) (if (stringp u) x u))) (def top () -> i64 (good 5 t))"),
        (S ++ "(def (good (b Sh)) ((x b) (a any)) -> b (if a x a)) (def top () -> i64 (good 5 1))"),
        (S ++ "(def (good (b Sh)) ((m (map str b))) -> i64 (get m \"k\")) (def top ((m (map str i64))) -> i64 (good m))"),
        (S ++ "(type Pz (i64 b (> b 0))) (def h ((v Pz)) -> i64 v) (def (good (b Sh)) ((x b)) -> i64 (h 1)) (def top () -> i64 (good 5))"),
        (S ++ "(def h ((v i64)) -> i64 v) (def (good (b Sh)) ((x b) (c bool)) -> i64 (let (((u any) (if c x 0))) (h u))) (def top () -> i64 (good 5 t))"),
        (S ++ "(def hli ((xs (list i64))) -> i64 0) (def (good (b Sh)) ((x b) (m (map str (list i64)))) -> i64 (hli (append (get m \"k\") (list x)))) (def top ((m (map str (list i64)))) -> i64 (good 5 m))"),
        (S ++ "(trait (Ap a) (apf ((x a) (f (fn () i64))) -> i64)) (impl (Ap i64) (def apf ((x i64) (f (fn () i64))) -> i64 0)) (def (good (b Sh) (c2 Ap)) ((x b) (y c2) (c bool)) -> i64 (apf y (if c (lambda () x) (lambda () 0)))) (def top () -> i64 (good 5 1 t))"),
        (S ++ "(def hf ((f (fn () i64))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (hf (lambda () -> any x))) (def top () -> i64 (good 5))"),
        (S ++ "(def hf ((f (fn () i64))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (hf (car (list (lambda () x) (lambda () 0))))) (def top () -> i64 (good 5))"),
        (S ++ "(def hf ((f (fn () i64))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (hf (cadr (list (lambda () 0) (lambda () x))))) (def top () -> i64 (good 5))"),
        (S ++ "(def hf ((f (fn () i64))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (hf (nth 1 (list (lambda () 0) (lambda () x))))) (def top () -> i64 (good 5))"),
        (S ++ "(def hf ((f (fn () i64))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (hf (at (vec (lambda () 0) (lambda () x)) 1))) (def top () -> i64 (good 5))"),
        (S ++ "(def hlf ((fs (list (fn () i64)))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (hlf (cdr (list (lambda () 0) (lambda () x))))) (def top () -> i64 (good 5))"),
        (S ++ "(def hli ((xs (list i64))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (hli (list x (mod 5 2)))) (def top () -> i64 (good 5))"),
        (S ++ "(def hli ((xs (list i64))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (hli (list x 9223372036854775807))) (def top () -> i64 (good 5))"),
        (S ++ "(def hm ((m (map str any))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (hm (put (put (map) \"k\" x) \"j\" 0))) (def top () -> i64 (good 5))"),
        (S ++ "(def hf ((f (fn () (list i64)))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (hf (lambda () -> (list any) (list x)))) (def top () -> i64 (good 5))"),
        (S ++ "(def hf ((f (fn () i64))) -> i64 0) (def (good (b Sh)) ((x b) (m (map str any))) -> i64 (hf (car (append (list (lambda () x)) (get m \"k\"))))) (def top ((m (map str any))) -> i64 (good 5 m))"),
        (S ++ "(def h ((v i64)) -> i64 v) (def (good (b Sh)) ((x b)) -> i64 (let (((tp (tuple b i64)) (vec x 0))) (h (vec-get-or tp 1 0)))) (def top () -> i64 (good 5))"),
        (S ++ "(data (Op a) (Sm a) (Nn)) (def ho ((o (Op any))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (ho (Sm x))) (def top () -> i64 (good 5))"),
        (S ++ "(data (Op a) (Sm a) (Nn)) (def ho ((o (Op i64))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (ho (Sm x))) (def top () -> i64 (good 5))"),
        (S ++ "(struct (Box a) (v a)) (def (good (b Sh)) ((x b)) -> (Box any) (make-Box x)) (def top () -> i64 (progn (good 5) 0))"),
        (S ++ "(def h ((v i64)) -> i64 v) (def (good (b Sh)) ((x b)) -> i64 (h (car (cdr (list x 0))))) (def top () -> i64 (good 5))"),
        (S ++ "(def h ((v i64)) -> i64 v) (def (good (b Sh)) ((x b)) -> i64 (h (vec-ref (vec-set (vec x 0) 1 0) 0))) (def top () -> i64 (good 5))"),
        (S ++ "(def hlf ((fs (list (fn (i64) i64)))) -> i64 0) (def (good (b Sh)) ((x b) d) -> i64 (let (((l (list (fn (b) i64))) (list (lambda ((q b)) 0)))) (hlf (append (list d) l)))) (def top () -> i64 (good 5 0))"),
        (S ++ "(def hmf ((m (map str (fn (i64) i64)))) -> i64 0) (def (good (b Sh)) ((x b) d) -> i64 (let* ((m (map)) (m2 (put m \"b\" d)) (m3 (put m2 \"a\" (lambda ((q b)) 0)))) (hmf m3))) (def top () -> i64 (good 5 0))"),
        (S ++ "(def hm ((m (map str i64))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (let ((m (map))) (put m \"k\" x) (hm m))) (def top () -> i64 (good 5))"),
        (S ++ "(impl (Sh str) (def shw ((x str)) -> i64 2)) (def (good (b Sh)) ((x b)) -> bool (functionp x)) (def top () -> i64 (if (good \"a\") 1 0))"),
        (S ++ "(def hm ((m (map str i64))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (let ((m (map))) (progn (vec (put m \"k\" x) (hm m)) 0))) (def top () -> i64 (good 5))"),
        (S ++ "(def hm ((m (map str i64))) -> i64 0) (def (good (b Sh)) ((x b)) -> i64 (let ((m (map))) (progn (list (put m \"k\" x) (hm m)) 0))) (def top () -> i64 (good 5))"),
        (S ++ "(def hm ((m (map str i64))) -> i64 0) (def (pk a) ((m (map str a)) (v a)) -> i64 0) (def (idm a) ((m (map str a))) -> (map str a) m) (def (good (b Sh)) ((x b)) -> i64 (let* ((m (map)) (m2 (idm m))) (progn (pk m2 x) (hm m)))) (def top () -> i64 (good 5))"),
        (S ++ "(data (D a) (functionp (v a)) (Nn)) (def h ((n i64)) -> i64 (if (functionp n) 1 0)) (def top () -> i64 (h 3))")
    ].

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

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

al_pairp([_ | _]) -> true;
al_pairp(_) -> false.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

