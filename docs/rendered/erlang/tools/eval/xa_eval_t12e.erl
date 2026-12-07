% [Alien pure view (erlang) | 64 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xae_t12e_cap_name_p/1, xae_t12e_all_caps_p/1, xae_t12e_cap_names/2, xae_t12e_eff_of/1, xae_t12e_union/2, xae_t12e_eff_disp/1, xae_t12e_join/2, xae_t12e_skey/0, xae_t12e_struct/2, xae_t12e_field_tys/2, xae_t12e_hdr_params/2, xae_t12e_add_struct/2, xae_t12e_collect_structs/2, xae_t12e_sole_eff_param/1, xae_t12e_app_sty/4, xae_t12e_nom_disp/1, xae_t12e_fn_effs/2, xae_t12e_sym_sty/2, xae_t12e_lambda_sty/3, xae_t12e_field_effs/3, xae_t12e_ctor_effs/6, xae_t12e_ctor_sty/4, xae_t12e_noms_join/4, xae_t12e_lit_sty/4, xae_t12e_bi_effs/1, xae_t12e_cap_parts/4, xae_t12e_push_all/3, xae_t12e_shadow/2, xae_t12e_shadow_bnds/2, xae_t12e_push_inits/3, xae_t12e_push_arms/3, xae_t12e_head_effs/4, xae_t12e_scan/3, xae_t12e_top_defs/2, xae_t12e_def_effs/2, xae_t12e_effs_round/4, xae_t12e_effmap/4, xae_t12e_claim_p/4, xae_t12e_claim_app_p/5, xae_t12e_pos_eff_arg_p/4, xae_t12e_param_pol/4, xae_t12e_push_pol/3, xae_t12e_push_nested/7, xae_t12e_occ/5, xae_t12e_struct_claim_p/3, xae_t12e_tpset/2, xae_t12e_fields_claim_p/4, xae_t12e_nom_pure_bad_p/4, xae_t12e_elem_of/4, xae_t12e_src_elem/1, xae_t12e_src_disp/1, xae_t12e_eff_src_bad_p/4, xae_t12e_tgt_disp/4, xae_t12e_under_map/2, xae_t12e_flow_bad/5, xae_t12e_fn_eff/3, xae_t12e_chk_arg/5, xae_t12e_ctor_sigs/4, xae_t12e_pseudo_params/2, xae_t12e_callee_ptes/3, xae_t12e_chk_each/6, xae_t12e_chk_funcall/5, xae_t12e_chk_apply/4, xae_t12e_butlast/2]).

%% Capability names a definite effect clause may carry (`!dyn` admits every effect, so it is never definite).
% -spec xae_t12e_cap_name_p(any()) -> boolean().
xae_t12e_cap_name_p(S) ->
    (is_list(S) andalso
        ((S =:= "!io") orelse
            (S =:= "!fs-ro") orelse
            (S =:= "!fs-rw") orelse
            (S =:= "!fs") orelse
            (S =:= "!net") orelse
            (S =:= "!exec") orelse
            (S =:= "!actors") orelse
            (S =:= "!jit") orelse
            (S =:= "!try") orelse
            (S =:= "!ffi"))).

%% True when every element of a proper list is a capability name.
% -spec xae_t12e_all_caps_p(any()) -> boolean().
xae_t12e_all_caps_p(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case (not (is_list(Xs) andalso Xs =/= [])) of
            true -> nil;
            false -> case al_truthy(xae_t12e_cap_name_p(xae_t12s_nm(al_car(Xs)))) of
                true -> xae_t12e_all_caps_p(al_cdr(Xs));
                false -> nil
            end
        end
    end.

%% Lowercase capability names of a capability list.
xae_t12e_cap_names(Xs, Acc) ->
    case (not (is_list(Xs) andalso Xs =/= [])) of
        true -> xae_t12s_uniq(lists:reverse(Acc), nil);
        false -> xae_t12e_cap_names(al_cdr(Xs), al_cons(xae_t12s_nm(al_car(Xs)), Acc))
    end.

%% Definite effect set of an effect clause or effect type argument: `!pure` is the empty set (nil), a capability
%% or a non-empty capability list is its names; an effect variable, `!dyn`, `()` or anything else is `unk`.
xae_t12e_eff_of(X) ->
    Nm = xae_t12s_nm(X),
    case (Nm =:= "!pure") of
        true -> nil;
        false -> case al_truthy(xae_t12e_cap_name_p(Nm)) of
            true -> [Nm];
            false -> case ((is_list(X) andalso X =/= []) andalso
                al_truthy(xae_proper_list_p(X)) andalso
                al_truthy(xae_t12e_all_caps_p(X))) of
                true -> xae_t12e_cap_names(X, nil);
                false -> unk
            end
        end
    end.

%% Union of two effect name lists.
xae_t12e_union(A, B) ->
    xae_t12s_uniq((A ++ B), nil).

%% Compiler-style display of an effect set: `()` when empty, the single name, or a parenthesized list.
% -spec xae_t12e_eff_disp(any()) -> string().
xae_t12e_eff_disp(Effs) ->
    case (Effs =:= nil orelse Effs =:= []) of
        true -> "()";
        false -> case al_null(al_cdr(Effs)) of
            true -> al_car(Effs);
            false -> ("(" ++ xae_t12e_join(Effs, "") ++ ")")
        end
    end.

%% Space-separated join of effect names.
% -spec xae_t12e_join(any(), string()) -> string().
xae_t12e_join(Xs, Acc) ->
    case (not (is_list(Xs) andalso Xs =/= [])) of
        true -> Acc;
        false ->
            xae_t12e_join(
                al_cdr(Xs),
                case (Acc =:= "") of
                    true -> al_car(Xs);
                    false -> (Acc ++ " " ++ al_car(Xs))
                end
            )
    end.

%% Key under which the audit stores its struct table in its private copy of the declaration map.
xae_t12e_skey() ->
    '__xa_t12s_structs'.

%% Struct table entry #(params fields) of a lowercase struct name, or nil (params are lowercase strings, `!e` kept).
xae_t12e_struct(Nm, Smap) ->
    Tbl = maps:get(xae_t12e_skey(), Smap, nil),
    case (Tbl =:= nil orelse Tbl =:= []) of
        true -> nil;
        false -> maps:get(Nm, Tbl, nil)
    end.

%% Field type expressions of a struct form's field list, or `bad` when a field is not a plain `(name T ...)` spec.
xae_t12e_field_tys(Fs, Acc) ->
    case (Fs =:= nil orelse Fs =:= []) of
        true -> lists:reverse(Acc);
        false -> case ((is_list(Fs) andalso Fs =/= []) andalso
            al_pairp(al_car(Fs)) andalso
            al_truthy(xae_t12s_nm(al_car(al_car(Fs)))) andalso
            al_pairp(al_cdr(al_car(Fs))) andalso
            al_truthy(xae_proper_list_p(al_car(Fs)))) of
            true -> xae_t12e_field_tys(al_cdr(Fs), al_cons(al_car(al_cdr(al_car(Fs))), Acc));
            false -> bad
        end
    end.

%% Lowercase names of a struct header's parameters.
xae_t12e_hdr_params(Ps, Acc) ->
    case (not (is_list(Ps) andalso Ps =/= [])) of
        true -> lists:reverse(Acc);
        false -> xae_t12e_hdr_params(al_cdr(Ps), al_cons(xae_t12s_nm(al_car(Ps)), Acc))
    end.

%% Records one `struct` / `defstruct` form in the struct table; a malformed one, or a name declared twice, is
%% recorded as `bad` so no check relies on it.
xae_t12e_add_struct(F, Acc) ->
    Hdr = al_car(al_cdr(F)),
    Nm = case (is_list(Hdr) andalso Hdr =/= []) of
        true -> xae_t12s_nm(al_car(Hdr));
        false -> xae_t12s_nm(Hdr)
    end,
    Ps = case (is_list(Hdr) andalso Hdr =/= []) of
        true -> xae_t12e_hdr_params(al_cdr(Hdr), nil);
        false -> nil
    end,
    Fs = xae_t12e_field_tys(al_cdr(al_cdr(F)), nil),
    case (Nm =:= nil orelse Nm =:= []) of
        true -> Acc;
        false -> case (maps:is_key(Nm, Acc) orelse (Fs =:= bad) orelse (not al_truthy(xae_proper_list_p(F)))) of
            true -> al_put(Acc, Nm, bad);
            false -> al_put(Acc, Nm, al_vec([Ps, Fs]))
        end
    end.

%% Collects every top-level struct declaration (inside `progn`, `module` and `__xa_mod_top` wrappers).
xae_t12e_collect_structs(Forms, Acc) ->
    case (not (is_list(Forms) andalso Forms =/= [])) of
        true -> Acc;
        false ->
            F = al_car(Forms),
            Hn = xae_t12s_hd(F),
            case (((Hn =:= "progn") orelse (Hn =:= "module")) andalso al_truthy(xae_proper_list_p(F))) of
                true -> xae_t12e_collect_structs(al_cdr(Forms), xae_t12e_collect_structs(al_cdr(F), Acc));
                false -> case ((Hn =:= "__xa_mod_top") andalso (xae_proper_list_len_loop(F, 0) >= 3)) of
                    true -> xae_t12e_collect_structs(al_cdr(Forms), xae_t12e_collect_structs([al_nth(2, F)], Acc));
                    false -> case (((Hn =:= "struct") orelse (Hn =:= "defstruct")) andalso al_pairp(al_cdr(F))) of
                        true -> xae_t12e_collect_structs(al_cdr(Forms), xae_t12e_add_struct(F, Acc));
                        false -> xae_t12e_collect_structs(al_cdr(Forms), Acc)
                    end
                end
            end
    end.

%% The one effect parameter of a struct whose header declares exactly that (`(struct (Router !e) ...)`), or nil.
xae_t12e_sole_eff_param(St) ->
    case ((is_tuple(St) andalso element(1, St) =:= al_vec) andalso
        al_pairp(al_at(St, 0)) andalso
        al_null(al_cdr(al_at(St, 0))) andalso
        is_list(al_car(al_at(St, 0))) andalso
        (al_len(al_car(al_at(St, 0))) > 1) andalso
        (al_at(al_car(al_at(St, 0)), 0) =:= 33)) of
        true -> al_car(al_at(St, 0));
        false -> nil
    end.

%% Static type of an annotation the T12 table does not cover: `(S E)` on a struct whose only parameter is an effect
%% parameter, with a definite effect argument, is `#(nom s effs)`; a `fn` type with a definite effect clause is
%% `#(fnref effs)`; anything else is unknown.
% -spec xae_t12e_app_sty(any(), string(), any(), any()) -> any().
xae_t12e_app_sty(Et, Hd, Smap, Tpset) ->
    N = xae_proper_list_len_loop(al_cdr(Et), 0),
    case maps:is_key(Hd, Tpset) of
        true -> nil;
        false -> case (((Hd =:= "fn") orelse (Hd =:= "function")) andalso (N =:= 3)) of
            true -> Ef = xae_t12e_eff_of(al_nth(3, Et)),
            case (Ef =:= unk) of
                true -> nil;
                false -> al_vec([fnref, Ef])
            end;
            false -> case ((N =:= 1) andalso (not al_null(xae_t12e_sole_eff_param(xae_t12e_struct(Hd, Smap))))) of
                true -> Ef_1 = xae_t12e_eff_of(al_car(al_cdr(Et))),
                case (Ef_1 =:= unk) of
                    true -> nil;
                    false -> al_vec([nom, Hd, Ef_1])
                end;
                false -> nil
            end
        end
    end.

%% Display of a nominal effect type, `(router !io)`.
% -spec xae_t12e_nom_disp(any()) -> string().
xae_t12e_nom_disp(S) ->
    ("(" ++ al_at(S, 1) ++ " " ++ xae_t12e_eff_disp(al_at(S, 2)) ++ ")").

%% Lower bound on the effects a reference to top-level function `nm` carries (nil when none is known).
% -spec xae_t12e_fn_effs(string(), any()) -> any().
xae_t12e_fn_effs(Nm, Cx) ->
    al_map_get_or(xae_t12s_cx_effmap(Cx), Nm, nil).

%% Static type of a free symbol naming a top-level function with a known non-empty effect, or nil.
% -spec xae_t12e_sym_sty(string(), any()) -> any().
xae_t12e_sym_sty(Nm, Cx) ->
    Ef = xae_t12e_fn_effs(Nm, Cx),
    case (Ef =:= nil orelse Ef =:= []) of
        true -> nil;
        false -> al_vec([fnref, Ef])
    end.

%% Static type of a `lambda` literal whose body definitely performs an effect, or nil.
xae_t12e_lambda_sty(Args, Env, Cx) ->
    case (not (is_list(Args) andalso Args =/= [])) of
        true -> nil;
        false ->
            Ef = xae_t12e_scan(
                xae_t12e_push_all(xae_t12s_body(al_cdr(Args)), xae_t12s_bind_params(al_car(Args), Env, Cx), nil),
                Cx,
                nil
            ),
            case (Ef =:= nil orelse Ef =:= []) of
                true -> nil;
                false -> al_vec([fnref, Ef])
            end
    end.

%% Effects one constructor argument lends the struct's effect parameter `ep` through field type `fty`: a `fn`
%% field whose effect clause is `ep` takes the argument's function effects, a `(S2 ep)` field its nominal effects.
% -spec xae_t12e_field_effs(any(), string(), any()) -> any().
xae_t12e_field_effs(Fty, Ep, S) ->
    case (not ((is_list(Fty) andalso Fty =/= []) andalso al_truthy(xae_proper_list_p(Fty)))) of
        true -> nil;
        false -> case (((xae_t12s_hd(Fty) =:= "fn") orelse (xae_t12s_hd(Fty) =:= "function")) andalso
            (xae_proper_list_len_loop(Fty, 0) =:= 4) andalso
            (xae_t12s_nm(al_nth(3, Fty)) =:= Ep) andalso
            (xae_t12s_tag(S) =:= fnref)) of
            true -> al_at(S, 1);
            false -> case ((xae_proper_list_len_loop(Fty, 0) =:= 2) andalso
                (xae_t12s_nm(al_car(al_cdr(Fty))) =:= Ep) andalso
                (xae_t12s_tag(S) =:= nom) andalso
                (xae_t12s_hd(Fty) =:= al_at(S, 1))) of
                true -> al_at(S, 2);
                false -> nil
            end
        end
    end.

%% Union of the effects every constructor argument lends the effect parameter, a lower bound on the instance's.
% -spec xae_t12e_ctor_effs(any(), any(), string(), any(), any(), any()) -> any().
xae_t12e_ctor_effs(Ftys, Args, Ep, Env, Cx, Acc) ->
    case ((not (is_list(Ftys) andalso Ftys =/= [])) orelse (not (is_list(Args) andalso Args =/= []))) of
        true -> Acc;
        false ->
            xae_t12e_ctor_effs(
                al_cdr(Ftys),
                al_cdr(Args),
                Ep,
                Env,
                Cx,
                xae_t12e_union(Acc, xae_t12e_field_effs(al_car(Ftys), Ep, xae_t12s_sty(al_car(Args), Env, Cx)))
            )
    end.

%% Static type of `(make-S a ...)` for a struct whose only parameter is an effect parameter: `#(nom s effs)` with
%% the effects its arguments lend that parameter (a lower bound), or nil for any other call.
% -spec xae_t12e_ctor_sty(string(), any(), any(), any()) -> any().
xae_t12e_ctor_sty(Hn, Args, Env, Cx) ->
    case (not ((al_len(Hn) > 5) andalso (al_sub(Hn, 0, 5) =:= "make-"))) of
        true -> nil;
        false ->
            Sn = al_sub(Hn, 5, al_len(Hn)),
            St = xae_t12e_struct(Sn, xae_t12s_cx_smap(Cx)),
            Ep = xae_t12e_sole_eff_param(St),
            case ((Ep =:= nil orelse Ep =:= []) orelse
                (al_map_get_or(xae_t12s_cx_counts(Cx), Hn, 0) > 0) orelse
                (not (xae_proper_list_len_loop(Args, 0) =:= xae_proper_list_len_loop(al_at(St, 1), 0)))) of
                true -> nil;
                false -> al_vec([nom, Sn, xae_t12e_ctor_effs(al_at(St, 1), Args, Ep, Env, Cx, nil)])
            end
    end.

%% Nominal element type shared by every element of a container literal, effects unioned, or nil when an element
%% is not a nominal effect type of the same struct.
xae_t12e_noms_join(Xs, Env, Cx, Acc) ->
    case (not (is_list(Xs) andalso Xs =/= [])) of
        true -> Acc;
        false ->
            S = xae_t12s_sty(al_car(Xs), Env, Cx),
            case (not (xae_t12s_tag(S) =:= nom)) of
                true -> nil;
                false -> case (Acc =:= nil orelse Acc =:= []) of
                    true -> xae_t12e_noms_join(al_cdr(Xs), Env, Cx, S);
                    false -> case (al_at(S, 1) =:= al_at(Acc, 1)) of
                        true -> xae_t12e_noms_join(
                            al_cdr(Xs),
                            Env,
                            Cx,
                            al_vec([nom, al_at(S, 1), xae_t12e_union(al_at(Acc, 2), al_at(S, 2))])
                        );
                        false -> nil
                    end
                end
            end
    end.

%% Static type of a `(vec e ...)` / `(list e ...)` literal of nominal effect values: `#(vlit nom n)` or `#(llit nom)`
%% (flow checks only: `car` of a heterogeneous list keeps its first element's type, never this join).
% -spec xae_t12e_lit_sty(string(), any(), any(), any()) -> any().
xae_t12e_lit_sty(Hn, Args, Env, Cx) ->
    J = case (is_list(Args) andalso Args =/= []) of
        true -> xae_t12e_noms_join(Args, Env, Cx, nil);
        false -> nil
    end,
    case (J =:= nil orelse J =:= []) of
        true -> nil;
        false -> case (Hn =:= "vec") of
            true -> al_vec([vlit, J, xae_proper_list_len_loop(Args, 0)]);
            false -> al_vec([llit, J])
        end
    end.

%% Effects every call of a builtin performs, from the capability table the runtime check uses (`xae-bi-cap-name`,
%% mirroring the compiler's `xa-op-required-cap`): `!io`, `!fs-rw`, ... or the parts of a composite such as `io+fs-ro`.
% -spec xae_t12e_bi_effs(string()) -> any().
xae_t12e_bi_effs(Hn) ->
    Cn = xae_bi_cap_name(Hn),
    case (Cn =:= nil orelse Cn =:= []) of
        true -> nil;
        false -> xae_t12e_cap_parts(Cn, 0, 0, nil)
    end.

%% Splits a capability name on `+` into `!`-prefixed effect names.
% -spec xae_t12e_cap_parts(string(), integer(), integer(), any()) -> any().
xae_t12e_cap_parts(Cn, Start, I, Acc) ->
    case (I >= al_len(Cn)) of
        true -> lists:reverse(al_cons(("!" ++ al_sub(Cn, Start, I)), Acc));
        false -> case (al_at(Cn, I) =:= 43) of
            true -> xae_t12e_cap_parts(
                Cn,
                al_wrap((I + 1)),
                al_wrap((I + 1)),
                al_cons(("!" ++ al_sub(Cn, Start, I)), Acc)
            );
            false -> xae_t12e_cap_parts(Cn, Start, al_wrap((I + 1)), Acc)
        end
    end.

%% Pushes every expression of a body onto the effect-scan worklist under scope `env`.
xae_t12e_push_all(Xs, Env, Rem) ->
    case (not (is_list(Xs) andalso Xs =/= [])) of
        true -> Rem;
        false -> xae_t12e_push_all(al_cdr(Xs), Env, al_cons(al_cons(al_car(Xs), Env), Rem))
    end.

%% Scope with every symbol of a binder list or pattern bound as an unknown local (over-shadowing only hides calls).
xae_t12e_shadow(X, Env) ->
    xae_t12s_bind_all_syms([X], Env).

%% Scope with the name of every `let` binding bound as an unknown local.
xae_t12e_shadow_bnds(Bnds, Env) ->
    case (not (is_list(Bnds) andalso Bnds =/= [])) of
        true -> Env;
        false ->
            Nm = xae_t12s_bnd_name(al_car(Bnds)),
            xae_t12e_shadow_bnds(
                al_cdr(Bnds),
                case (Nm =:= nil orelse Nm =:= []) of
                    true -> Env;
                    false -> al_put(Env, Nm, nil)
                end
            )
    end.

%% Pushes every `let` binding initializer onto the effect-scan worklist under scope `env`.
xae_t12e_push_inits(Bnds, Env, Rem) ->
    case (not (is_list(Bnds) andalso Bnds =/= [])) of
        true -> Rem;
        false ->
            xae_t12e_push_inits(
                al_cdr(Bnds),
                Env,
                case (al_pairp(al_car(Bnds)) andalso al_pairp(al_cdr(al_car(Bnds)))) of
                    true -> al_cons(al_cons(al_car(al_cdr(al_car(Bnds))), Env), Rem);
                    false -> Rem
                end
            )
    end.

%% Pushes the bodies of `case` clauses (never their unevaluated keys) onto the effect-scan worklist.
xae_t12e_push_arms(Cls, Env, Rem) ->
    case (not (is_list(Cls) andalso Cls =/= [])) of
        true -> Rem;
        false ->
            xae_t12e_push_arms(
                al_cdr(Cls),
                Env,
                case al_pairp(al_car(Cls)) of
                    true -> xae_t12e_push_all(al_cdr(al_car(Cls)), Env, Rem);
                    false -> Rem
                end
            )
    end.

%% Effects the head call of one form performs itself: an unshadowed effectful builtin, a top-level function with a
%% known effect, or `funcall` / `apply` of a local whose declared `fn` type carries one.
% -spec xae_t12e_head_effs(string(), any(), any(), any()) -> any().
xae_t12e_head_effs(Hn, Args, Env, Cx) ->
    case maps:is_key(Hn, Env) of
        true -> nil;
        false -> case al_truthy(xae_t12s_bi_p(Hn, Env, Cx)) of
            true -> case (((Hn =:= "funcall") orelse (Hn =:= "apply")) andalso
                (is_list(Args) andalso Args =/= []) andalso
                is_atom(al_car(Args))) of
                true ->
                    S = xae_t12s_sty(al_car(Args), Env, Cx),
                    case (xae_t12s_tag(S) =:= fnref) of
                        true -> al_at(S, 1);
                        false -> nil
                    end;
                false -> xae_t12e_bi_effs(Hn)
            end;
            false -> xae_t12e_fn_effs(Hn, Cx)
        end
    end.

%% Worklist scan collecting a lower bound on the effects evaluating the queued `(expr . scope)` items performs.
%% Bodies of `lambda`s an expression merely creates are latent and skipped, except a `lambda` applied directly by
%% `funcall`; quoted data, `case` keys, nested definitions and pattern-binding forms are skipped too.
xae_t12e_scan(Stk, Cx, Acc) ->
    case (not (is_list(Stk) andalso Stk =/= [])) of
        true -> Acc;
        false ->
            E = al_car(al_car(Stk)),
            Env = al_cdr(al_car(Stk)),
            Rem = al_cdr(Stk),
            Hn = xae_t12s_hd(E),
            case (not (is_list(E) andalso E =/= [])) of
                true -> xae_t12e_scan(Rem, Cx, Acc);
                false -> case (Hn =:= nil orelse Hn =:= []) of
                    true -> xae_t12e_scan(xae_t12e_push_all(E, Env, Rem), Cx, Acc);
                    false -> case maps:is_key(Hn, Env) of
                        true -> xae_t12e_scan(xae_t12e_push_all(al_cdr(E), Env, Rem), Cx, Acc);
                        false -> case (al_truthy(xae_t12s_opaque_p(Hn)) orelse
                            al_truthy(xae_t12s_def_head_p(Hn)) orelse
                            (Hn =:= "lambda") orelse
                            (Hn =:= "match") orelse
                            (Hn =:= "recv-match")) of
                            true -> xae_t12e_scan(Rem, Cx, Acc);
                            false -> case (((Hn =:= "let") orelse (Hn =:= "let*") orelse (Hn =:= "par-let")) andalso al_pairp(al_cdr(E))) of
                                true -> Env2 = xae_t12e_shadow_bnds(al_car(al_cdr(E)), Env),
                                xae_t12e_scan(
                                    xae_t12e_push_inits(
                                        al_car(al_cdr(E)),
                                        case (Hn =:= "let*") of
                                            true -> Env2;
                                            false -> Env
                                        end,
                                        xae_t12e_push_all(al_cdr(al_cdr(E)), Env2, Rem)
                                    ),
                                    Cx,
                                    Acc
                                );
                                false -> case (((Hn =:= "bind") orelse (Hn =:= "mv-let")) andalso
                                    al_pairp(al_cdr(E)) andalso
                                    al_pairp(al_cdr(al_cdr(E)))) of
                                    true -> xae_t12e_scan(
                                        al_cons(al_cons(al_nth(2, E), Env), xae_t12e_push_all(al_cdr(al_cdr(al_cdr(E))), xae_t12e_shadow(al_car(al_cdr(E)), Env), Rem)),
                                        Cx,
                                        Acc
                                    );
                                    false -> case ((Hn =:= "let") orelse
                                        (Hn =:= "let*") orelse
                                        (Hn =:= "par-let") orelse
                                        (Hn =:= "bind") orelse
                                        (Hn =:= "mv-let")) of
                                        true -> xae_t12e_scan(Rem, Cx, Acc);
                                        false -> case (Hn =:= "case") of
                                            true -> xae_t12e_scan(
                                                case al_pairp(al_cdr(E)) of
                                                    true -> al_cons(al_cons(al_car(al_cdr(E)), Env), xae_t12e_push_arms(al_cdr(al_cdr(E)), Env, Rem));
                                                    false -> Rem
                                                end,
                                                Cx,
                                                Acc
                                            );
                                            false -> case ((Hn =:= "funcall") andalso
                                                al_truthy(xae_t12s_bi_p(Hn, Env, Cx)) andalso
                                                al_pairp(al_cdr(E)) andalso
                                                (xae_t12s_hd(al_car(al_cdr(E))) =:= "lambda") andalso
                                                al_pairp(al_cdr(al_car(al_cdr(E))))) of
                                                true -> xae_t12e_scan(
                                                    xae_t12e_push_all(
                                                        xae_t12s_body(al_cdr(al_cdr(al_car(al_cdr(E))))),
                                                        xae_t12s_bind_params(al_car(al_cdr(al_car(al_cdr(E)))), Env, Cx),
                                                        xae_t12e_push_all(al_cdr(al_cdr(E)), Env, Rem)
                                                    ),
                                                    Cx,
                                                    Acc
                                                );
                                                false -> xae_t12e_scan(
                                                    xae_t12e_push_all(al_cdr(E), Env, Rem),
                                                    Cx,
                                                    xae_t12e_union(Acc, xae_t12e_head_effs(Hn, al_cdr(E), Env, Cx))
                                                )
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

%% Top-level definitions in program order (inside `progn`, `module` and `__xa_mod_top` wrappers).
xae_t12e_top_defs(Forms, Acc) ->
    case (not (is_list(Forms) andalso Forms =/= [])) of
        true -> Acc;
        false ->
            F = al_car(Forms),
            Hn = xae_t12s_hd(F),
            case (((Hn =:= "progn") orelse (Hn =:= "module")) andalso al_truthy(xae_proper_list_p(F))) of
                true -> xae_t12e_top_defs(al_cdr(Forms), xae_t12e_top_defs(al_cdr(F), Acc));
                false -> case ((Hn =:= "__xa_mod_top") andalso (xae_proper_list_len_loop(F, 0) >= 3)) of
                    true -> xae_t12e_top_defs(al_cdr(Forms), xae_t12e_top_defs([al_nth(2, F)], Acc));
                    false -> case (al_truthy(xae_t12s_def_head_p(Hn)) andalso (not al_null(xae_t12s_def_name(F)))) of
                        true -> xae_t12e_top_defs(al_cdr(Forms), al_cons(F, Acc));
                        false -> xae_t12e_top_defs(al_cdr(Forms), Acc)
                    end
                end
            end
    end.

%% Effects one top-level definition's body definitely performs, under the current effect table; nil for a name
%% defined more than once or a header with effect parameters (its effect depends on the call).
xae_t12e_def_effs(F, Cx) ->
    Hinfo = xae_parse_fn_hdr(al_car(al_cdr(F))),
    Nm = xae_t12s_def_name(F),
    case ((al_map_get_or(xae_t12s_cx_counts(Cx), Nm, 0) > 1) orelse (not al_null(al_at(Hinfo, 3)))) of
        true -> nil;
        false ->
            Cx2 = al_vec([
                al_str(al_at(Hinfo, 0)),
                al_at(Hinfo, 2),
                xae_t12s_cx_sigs(Cx),
                xae_t12s_cx_smap(Cx),
                xae_t12s_cx_counts(Cx),
                xae_t12s_cx_effmap(Cx)
            ]),
            xae_t12e_scan(
                xae_t12e_push_all(
                    xae_t12s_body(al_cdr(al_cdr(al_cdr(F)))),
                    xae_t12s_bind_params(al_nth(2, F), #{}, Cx2),
                    nil
                ),
                Cx2,
                nil
            )
    end.

%% One round over the top-level definitions: returns (values effmap changed).
% -spec xae_t12e_effs_round(any(), any(), any(), boolean()) -> any().
xae_t12e_effs_round(Defs, Cx, Effmap, Changed) ->
    case (not (is_list(Defs) andalso Defs =/= [])) of
        true -> {values, Effmap, Changed};
        false ->
            Cx1 = al_vec([nil, #{}, xae_t12s_cx_sigs(Cx), xae_t12s_cx_smap(Cx), xae_t12s_cx_counts(Cx), Effmap]),
            Nm = xae_t12s_def_name(al_car(Defs)),
            Old = al_map_get_or(Effmap, Nm, nil),
            New = xae_t12e_union(Old, xae_t12e_def_effs(al_car(Defs), Cx1)),
            case (xae_proper_list_len_loop(New, 0) =:= xae_proper_list_len_loop(Old, 0)) of
                true -> xae_t12e_effs_round(al_cdr(Defs), Cx, Effmap, Changed);
                false -> xae_t12e_effs_round(al_cdr(Defs), Cx, al_put(Effmap, Nm, New), true)
            end
    end.

%% Least fixpoint of the per-definition effect lower bounds across the call graph (bounded rounds; stopping early
%% only leaves effects out, which never refuses a program).
% -spec xae_t12e_effmap(any(), any(), any(), integer()) -> any().
xae_t12e_effmap(Defs, Cx, Effmap, Rounds) ->
    case (Rounds =< 0) of
        true -> Effmap;
        false ->
            {values, M2, Changed} = xae_t12e_effs_round(Defs, Cx, Effmap, nil),
            case al_truthy(Changed) of
                true -> xae_t12e_effmap(Defs, Cx, M2, al_wrap((Rounds - 1)));
                false -> M2
            end
    end.

%% True when an annotation makes a definite POSITIVE effect claim that the compiler's `xa-gtyp-eff-claim-p` also
%% sees: a definite effect argument of a declared struct, a `fn` type with a definite effect clause (or a claiming
%% result), a builtin container, nullable or handle wrapping one, or a declared struct whose fields claim one.
% -spec xae_t12e_claim_p(any(), any(), any(), integer()) -> boolean().
xae_t12e_claim_p(Te, Tps, Cx, Depth) ->
    Et = xae_t12s_resolve(Te, xae_t12s_cx_smap(Cx), Tps, 32),
    case ((Depth =< 0) orelse (Et =:= nil orelse Et =:= [])) of
        true -> nil;
        false -> case is_atom(Et) of
            true -> case maps:is_key(xae_t12s_nm(Et), Tps) of
                true -> nil;
                false -> xae_t12e_struct_claim_p(xae_t12s_nm(Et), Cx, Depth)
            end;
            false -> case (not ((is_list(Et) andalso Et =/= []) andalso
                al_truthy(xae_proper_list_p(Et)) andalso
                al_truthy(xae_t12s_nm(al_car(Et))))) of
                true -> nil;
                false -> case maps:is_key(xae_t12s_hd(Et), Tps) of
                    true -> nil;
                    false -> xae_t12e_claim_app_p(Et, xae_t12s_hd(Et), Tps, Cx, Depth)
                end
            end
        end
    end.

%% `xae-t12e-claim-p` for a type constructor application.
% -spec xae_t12e_claim_app_p(any(), string(), any(), any(), integer()) -> boolean().
xae_t12e_claim_app_p(Et, Hd, Tps, Cx, Depth) ->
    N = xae_proper_list_len_loop(al_cdr(Et), 0),
    case ((Hd =:= "fn") orelse (Hd =:= "function")) of
        true -> case (N =:= 3) of
            true -> case (not (xae_t12e_eff_of(al_nth(3, Et)) =:= unk)) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    xae_t12e_claim_p(al_nth(2, Et), Tps, Cx, al_wrap((Depth - 1)))
            end;
            false -> case (N =:= 2) of
                true -> xae_t12e_claim_p(al_nth(2, Et), Tps, Cx, al_wrap((Depth - 1)));
                false -> nil
            end
        end;
        false -> case ((Hd =:= "vec") orelse
            (Hd =:= "list") orelse
            (Hd =:= "pvec") orelse
            (Hd =:= "?") orelse
            (Hd =:= "pid")) of
            true -> case (N >= 1) of
                true ->
                    xae_t12e_claim_p(al_car(al_cdr(Et)), Tps, Cx, al_wrap((Depth - 1)));
                false -> nil
            end;
            false -> case (Hd =:= "map") of
                true -> case (N =:= 2) of
                    true ->
                        xae_t12e_claim_p(al_nth(2, Et), Tps, Cx, al_wrap((Depth - 1)));
                    false -> nil
                end;
                false -> case al_vecp(xae_t12e_struct(Hd, xae_t12s_cx_smap(Cx))) of
                    true -> case xae_t12e_pos_eff_arg_p(Hd, al_cdr(Et), 0, xae_t12s_cx_smap(Cx)) of
                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                        _ ->
                            xae_t12e_struct_claim_p(Hd, Cx, Depth)
                    end;
                    false -> nil
                end
            end
        end
    end.

%% True when some definite effect argument (`!pure`, a capability or a capability list) of `(S a0 a1 ...)` sits at a
%% parameter of struct `S` that occurs in a positive position of its fields: an effect parameter used only where the
%% holder supplies values (a callback's parameter) makes no positive claim, as in the compiler's variance rule.
% -spec xae_t12e_pos_eff_arg_p(string(), any(), integer(), any()) -> boolean().
xae_t12e_pos_eff_arg_p(Sn, Args, Idx, Smap) ->
    case (not (is_list(Args) andalso Args =/= [])) of
        true -> nil;
        false -> case ((is_atom(al_car(Args)) orelse al_pairp(al_car(Args))) andalso
            (not (xae_t12e_eff_of(al_car(Args)) =:= unk)) andalso
            al_truthy(al_car(xae_t12e_param_pol(Sn, Idx, Smap, 6)))) of
            true -> true;
            false -> xae_t12e_pos_eff_arg_p(Sn, al_cdr(Args), al_wrap((Idx + 1)), Smap)
        end
    end.

%% Polarity of parameter `idx` of declared struct `sn` across its field types, as `(positive-p . negative-p)`: a field
%% reads positively, a function type's parameters flip, its result and effect keep the polarity, builtin containers
%% keep it, a nested declared struct applies its own parameter's polarity, and any other type constructor is not
%% looked into (no occurrence). Depth-bounded; an unknown struct or index is `(nil . nil)`.
% -spec xae_t12e_param_pol(string(), integer(), any(), integer()) -> any().
xae_t12e_param_pol(Sn, Idx, Smap, Depth) ->
    St = xae_t12e_struct(Sn, Smap),
    case ((Depth =< 0) orelse
        (not (is_tuple(St) andalso element(1, St) =:= al_vec)) orelse
        (Idx >= xae_proper_list_len_loop(al_at(St, 0), 0))) of
        true -> [nil];
        false ->
            xae_t12e_occ(
                xae_t12e_push_pol(al_at(St, 1), true, nil),
                al_nth(Idx, al_at(St, 0)),
                Smap,
                Depth,
                [nil]
            )
    end.

%% Pushes each type of a list onto the polarity worklist with polarity `pol`.
% -spec xae_t12e_push_pol(any(), boolean(), any()) -> any().
xae_t12e_push_pol(Xs, Pol, Rem) ->
    case (not (is_list(Xs) andalso Xs =/= [])) of
        true -> Rem;
        false -> xae_t12e_push_pol(al_cdr(Xs), Pol, al_cons(al_cons(al_car(Xs), Pol), Rem))
    end.

%% Pushes the arguments of a nested declared struct application, each with the polarity its parameter has there.
% -spec xae_t12e_push_nested(string(), any(), integer(), boolean(), any(), integer(), any()) -> any().
xae_t12e_push_nested(Sn, Args, Idx, Pol, Smap, Depth, Rem) ->
    case (not (is_list(Args) andalso Args =/= [])) of
        true -> Rem;
        false ->
            Pp = xae_t12e_param_pol(Sn, Idx, Smap, al_wrap((Depth - 1))),
            R1 = case al_truthy(al_car(Pp)) of
                true -> al_cons(al_cons(al_car(Args), Pol), Rem);
                false -> Rem
            end,
            R2 = case al_truthy(al_cdr(Pp)) of
                true -> al_cons(al_cons(al_car(Args), (not al_truthy(Pol))), R1);
                false -> R1
            end,
            xae_t12e_push_nested(Sn, al_cdr(Args), al_wrap((Idx + 1)), Pol, Smap, Depth, R2)
    end.

%% Worklist of `(type . positive-p)` items accumulating whether parameter `target` occurs positively / negatively.
% -spec xae_t12e_occ(any(), any(), any(), integer(), any()) -> any().
xae_t12e_occ(Stk, Target, Smap, Depth, Acc) ->
    case (not (is_list(Stk) andalso Stk =/= [])) of
        true -> Acc;
        false ->
            Ty = al_car(al_car(Stk)),
            Pol = al_cdr(al_car(Stk)),
            Rem = al_cdr(Stk),
            Hd = xae_t12s_hd(Ty),
            case is_atom(Ty) of
                true -> xae_t12e_occ(
                    Rem,
                    Target,
                    Smap,
                    Depth,
                    case (xae_t12s_nm(Ty) =:= Target) of
                        true ->
                            case al_truthy(Pol) of
                                true -> al_cons(true, al_cdr(Acc));
                                false -> al_cons(al_car(Acc), true)
                            end;
                        false -> Acc
                    end
                );
                false -> case (not ((is_list(Ty) andalso Ty =/= []) andalso al_truthy(xae_proper_list_p(Ty)))) of
                    true -> xae_t12e_occ(Rem, Target, Smap, Depth, Acc);
                    false -> case (Hd =:= nil orelse Hd =:= []) of
                        true -> xae_t12e_occ(xae_t12e_push_pol(Ty, Pol, Rem), Target, Smap, Depth, Acc);
                        false -> case ((Hd =:= "fn") orelse (Hd =:= "function")) of
                            true -> xae_t12e_occ(
                                xae_t12e_push_pol(
                                    case al_pairp(al_cdr(Ty)) of
                                        true -> al_cdr(al_cdr(Ty));
                                        false -> nil
                                    end,
                                    Pol,
                                    xae_t12e_push_pol(
                                        case al_pairp(al_cdr(Ty)) of
                                            true -> al_car(al_cdr(Ty));
                                            false -> nil
                                        end,
                                        (not al_truthy(Pol)),
                                        Rem
                                    )
                                ),
                                Target,
                                Smap,
                                Depth,
                                Acc
                            );
                            false -> case ((Hd =:= "vec") orelse
                                (Hd =:= "list") orelse
                                (Hd =:= "pvec") orelse
                                (Hd =:= "?") orelse
                                (Hd =:= "map") orelse
                                (Hd =:= "or")) of
                                true -> xae_t12e_occ(xae_t12e_push_pol(al_cdr(Ty), Pol, Rem), Target, Smap, Depth, Acc);
                                false -> case al_vecp(xae_t12e_struct(Hd, Smap)) of
                                    true -> xae_t12e_occ(
                                        xae_t12e_push_nested(Hd, al_cdr(Ty), 0, Pol, Smap, Depth, Rem),
                                        Target,
                                        Smap,
                                        Depth,
                                        Acc
                                    );
                                    false -> xae_t12e_occ(Rem, Target, Smap, Depth, Acc)
                                end
                            end
                        end
                    end
                end
            end
    end.

%% True when a declared struct's own field types make a definite positive claim (its own parameters claim nothing).
% -spec xae_t12e_struct_claim_p(any(), any(), integer()) -> boolean().
xae_t12e_struct_claim_p(Nm, Cx, Depth) ->
    St = case (Nm =:= nil orelse Nm =:= []) of
        true -> nil;
        false -> xae_t12e_struct(Nm, xae_t12s_cx_smap(Cx))
    end,
    case (is_tuple(St) andalso element(1, St) =:= al_vec) of
        true ->
            xae_t12e_fields_claim_p(al_at(St, 1), xae_t12e_tpset(al_at(St, 0), #{}), Cx, al_wrap((Depth - 1)));
        false -> nil
    end.

%% Set of a struct header's parameter names.
xae_t12e_tpset(Ps, Acc) ->
    case (not (is_list(Ps) andalso Ps =/= [])) of
        true -> Acc;
        false ->
            xae_t12e_tpset(
                al_cdr(Ps),
                case al_null(al_car(Ps)) of
                    true -> Acc;
                    false -> al_put(Acc, al_car(Ps), true)
                end
            )
    end.

%% True when some field type makes a definite positive claim.
% -spec xae_t12e_fields_claim_p(any(), any(), any(), integer()) -> boolean().
xae_t12e_fields_claim_p(Ftys, Tps, Cx, Depth) ->
    case (not (is_list(Ftys) andalso Ftys =/= [])) of
        true -> nil;
        false -> case al_truthy(xae_t12e_claim_p(al_car(Ftys), Tps, Cx, Depth)) of
            true -> true;
            false -> xae_t12e_fields_claim_p(al_cdr(Ftys), Tps, Cx, Depth)
        end
    end.

%% True when nominal source `s` (`#(nom n effs)`) with a non-empty effect lower bound meets a target that resolves
%% to the same struct applied to `!pure`.
% -spec xae_t12e_nom_pure_bad_p(any(), any(), any(), any()) -> boolean().
xae_t12e_nom_pure_bad_p(Te, Tps, S, Cx) ->
    Et = xae_t12s_resolve(Te, xae_t12s_cx_smap(Cx), Tps, 32),
    case (xae_t12s_tag(S) =:= nom) of
        true ->
            case (not al_null(al_at(S, 2))) of
                true ->
                    case (is_list(Et) andalso Et =/= []) of
                        true ->
                            case al_truthy(xae_proper_list_p(Et)) of
                                true ->
                                    case (xae_proper_list_len_loop(Et, 0) =:= 2) of
                                        true ->
                                            case (xae_t12s_hd(Et) =:= al_at(S, 1)) of
                                                true ->
                                                    case (not maps:is_key(al_at(S, 1), Tps)) of
                                                        true ->
                                                            case al_null(xae_t12e_eff_of(al_car(al_cdr(Et)))) of
                                                                true ->
                                                                    case (not (xae_t12e_eff_of(al_car(al_cdr(Et))) =:= unk)) of
                                                                        true ->
                                                                            al_car(xae_t12e_param_pol(al_at(S, 1), 0, xae_t12s_cx_smap(Cx), 6));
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
    end.

%% Element type of a resolved `(vec T ...)` / `(list T)` target with head `hd`, or nil.
% -spec xae_t12e_elem_of(any(), any(), any(), string()) -> any().
xae_t12e_elem_of(Te, Tps, Cx, Hd) ->
    Et = xae_t12s_resolve(Te, xae_t12s_cx_smap(Cx), Tps, 32),
    case ((is_list(Et) andalso Et =/= []) andalso
        al_truthy(xae_proper_list_p(Et)) andalso
        (xae_t12s_hd(Et) =:= Hd) andalso
        al_pairp(al_cdr(Et)) andalso
        ((Hd =:= "vec") orelse al_null(al_cdr(al_cdr(Et))))) of
        true -> al_car(al_cdr(Et));
        false -> nil
    end.

%% Element type of a source container type: a vector or list literal's join, or a declared container's element.
xae_t12e_src_elem(S) ->
    Tg = xae_t12s_tag(S),
    case ((Tg =:= vlit) orelse (Tg =:= llit) orelse (Tg =:= lst)) of
        true -> al_at(S, 1);
        false -> case ((Tg =:= bare) andalso (al_len(S) > 3)) of
            true -> al_at(S, 3);
            false -> case ((Tg =:= vn) andalso (al_len(S) > 4)) of
                true -> al_at(S, 4);
                false -> nil
            end
        end
    end.

%% Display of a source type for an effect-flow diagnostic, `(vec (router !io))` style.
% -spec xae_t12e_src_disp(any()) -> string().
xae_t12e_src_disp(S) ->
    Tg = xae_t12s_tag(S),
    case (Tg =:= nom) of
        true -> xae_t12e_nom_disp(S);
        false -> case (Tg =:= vlit) of
            true -> ("(vec " ++ xae_t12e_nom_disp(al_at(S, 1)) ++ ")");
            false -> case ((Tg =:= llit) orelse (Tg =:= lst)) of
                true -> ("(list " ++ xae_t12e_src_disp(al_at(S, 1)) ++ ")");
                false -> case (Tg =:= any) of
                    true -> "any";
                    false -> xae_t12s_disp(S)
                end
            end
        end
    end.

%% True when a source value carrying a definite effect cannot flow into the target: a nominal effect value, or a
%% vector / list whose nominal elements carry one, against the same struct applied to `!pure`.
% -spec xae_t12e_eff_src_bad_p(any(), any(), any(), any()) -> boolean().
xae_t12e_eff_src_bad_p(Te, Tps, S, Cx) ->
    Tg = xae_t12s_tag(S),
    case (Tg =:= nom) of
        true -> xae_t12e_nom_pure_bad_p(Te, Tps, S, Cx);
        false -> case ((Tg =:= vlit) orelse (Tg =:= bare) orelse (Tg =:= vn)) of
            true -> El = xae_t12e_elem_of(Te, Tps, Cx, "vec"),
            case (not (El =:= nil orelse El =:= [])) of
                true ->
                    xae_t12e_nom_pure_bad_p(El, Tps, xae_t12e_src_elem(S), Cx);
                false -> nil
            end;
            false -> case ((Tg =:= llit) orelse (Tg =:= lst)) of
                true -> El_1 = xae_t12e_elem_of(Te, Tps, Cx, "list"),
                case (not (El_1 =:= nil orelse El_1 =:= [])) of
                    true ->
                        xae_t12e_nom_pure_bad_p(El_1, Tps, xae_t12e_src_elem(S), Cx);
                    false -> nil
                end;
                false -> nil
            end
        end
    end.

%% Display of a target annotation: call-site length and type parameters print as `_`, and a bare declared struct
%% prints as `struct:<name>`, as in the compiler's diagnostics.
% -spec xae_t12e_tgt_disp(any(), any(), any(), boolean()) -> string().
xae_t12e_tgt_disp(Te, Tps, Cx, Call) ->
    Et = xae_t12s_resolve(Te, xae_t12s_cx_smap(Cx), Tps, 32),
    case (is_atom(Et) andalso
        (not maps:is_key(xae_t12s_nm(Et), Tps)) andalso
        al_vecp(xae_t12e_struct(xae_t12s_nm(Et), xae_t12s_cx_smap(Cx)))) of
        true -> ("struct:" ++ xae_t12s_nm(Et));
        false -> case (Et =:= nil orelse Et =:= []) of
            true -> xae_t12s_fmt(Te);
            false -> case al_truthy(Call) of
                true -> xae_t12s_fmt(xae_t12s_subst(Et, xae_t12e_under_map(maps:keys(Tps), #{})));
                false -> xae_t12s_fmt(Et)
            end
        end
    end.

%% Maps each type parameter name to the `_` placeholder.
xae_t12e_under_map(Ks, Acc) ->
    case (not (is_list(Ks) andalso Ks =/= [])) of
        true -> Acc;
        false -> xae_t12e_under_map(al_cdr(Ks), al_put(Acc, al_car(Ks), '_'))
    end.

%% Error text when source type `s` cannot flow into target annotation `te` for an effect reason, else nil: a value
%% with a definite effect against a `!pure` claim, or a definitely-`any` value against any definite positive claim.
% -spec xae_t12e_flow_bad(any(), any(), any(), any(), boolean()) -> any().
xae_t12e_flow_bad(Te, Tps, S, Cx, Call) ->
    case ((Te =:= nil orelse Te =:= []) orelse (S =:= nil orelse S =:= [])) of
        true -> nil;
        false -> case (xae_t12s_tag(S) =:= any) of
            true -> case al_truthy(xae_t12e_claim_p(Te, Tps, Cx, 8)) of
                true -> ("expected " ++ xae_t12e_tgt_disp(Te, Tps, Cx, Call) ++ ", got any");
                false -> nil
            end;
            false -> case al_truthy(xae_t12e_eff_src_bad_p(Te, Tps, S, Cx)) of
                true -> ("expected " ++ xae_t12e_tgt_disp(Te, Tps, Cx, Call) ++ ", got " ++ xae_t12e_src_disp(S));
                false -> nil
            end
        end
    end.

%% Definite effect set of a target that resolves to a `fn` type with a definite effect clause (nil for `!pure`),
%% or `unk` for every other target.
xae_t12e_fn_eff(Te, Tps, Cx) ->
    Et = xae_t12s_resolve(Te, xae_t12s_cx_smap(Cx), Tps, 32),
    case ((is_list(Et) andalso Et =/= []) andalso
        al_truthy(xae_proper_list_p(Et)) andalso
        ((xae_t12s_hd(Et) =:= "fn") orelse (xae_t12s_hd(Et) =:= "function")) andalso
        (xae_proper_list_len_loop(Et, 0) =:= 4)) of
        true -> xae_t12e_eff_of(al_nth(3, Et));
        false -> unk
    end.

%% Checks one call argument of static type `s` against parameter annotation `te`. A `fn` parameter with a definite
%% effect clause refuses a definitely-`any` value, and a pure one also a function with a definite effect, with the
%% compiler's capability diagnostics; every other target goes through `xae-t12e-flow-bad`.
% -spec xae_t12e_chk_arg(string(), any(), any(), any(), any()) -> any().
xae_t12e_chk_arg(Callee, Te, Tps, S, Cx) ->
    Fe = case (Te =:= nil orelse Te =:= []) of
        true -> unk;
        false -> xae_t12e_fn_eff(Te, Tps, Cx)
    end,
    case (Te =:= nil orelse Te =:= []) of
        true -> true;
        false -> case (Fe =:= unk) of
            true -> Bad = xae_t12e_flow_bad(Te, Tps, S, Cx, true),
            case (Bad =:= nil orelse Bad =:= []) of
                true -> true;
                false -> xae_t12s_fail(Cx, ("argument to " ++ Callee ++ " " ++ Bad))
            end;
            false -> case (xae_t12s_tag(S) =:= any) of
                true -> xae_raise(("Capability error in " ++ xae_t12s_cx_fn(Cx) ++ ": polymorphic or dynamic effect argument to " ++ Callee ++ " exceeds expected " ++ xae_t12e_eff_disp(Fe)));
                false -> case ((Fe =:= nil orelse Fe =:= []) andalso
                    (xae_t12s_tag(S) =:= fnref) andalso
                    (not al_null(al_at(S, 1)))) of
                    true -> xae_raise(("Capability error in " ++ xae_t12s_cx_fn(Cx) ++ ": argument to " ++ Callee ++ " has effect " ++ xae_t12e_eff_disp(al_at(S, 1)) ++ " exceeding expected ()"));
                    false -> true
                end
            end
        end
    end.

%% Constructor signatures for structs without parameters: `make-<s>` takes the declared field types in order
%% (a generic struct's fields mention its parameters, so its constructor is not checked this way).
xae_t12e_ctor_sigs(Ks, Smap, Counts, Sigs) ->
    case (not (is_list(Ks) andalso Ks =/= [])) of
        true -> Sigs;
        false ->
            St = xae_t12e_struct(al_car(Ks), Smap),
            Cn = ("make-" ++ al_car(Ks)),
            xae_t12e_ctor_sigs(
                al_cdr(Ks),
                Smap,
                Counts,
                case ((is_tuple(St) andalso element(1, St) =:= al_vec) andalso
                    al_null(al_at(St, 0)) andalso
                    (not maps:is_key(Cn, Sigs)) andalso
                    (al_map_get_or(Counts, Cn, 0) =:= 0)) of
                    true ->
                        al_put(Sigs, Cn, al_vec([
                    #{},
                    xae_t12s_param_stys(xae_t12e_pseudo_params(al_at(St, 1), nil), Smap, #{}, nil),
                    nil,
                    xae_proper_list_len_loop(al_at(St, 1), 0),
                    al_at(St, 1)
                ]));
                    false -> Sigs
                end
            )
    end.

%% Field types as `(f T)` pseudo parameter specs, for `xae-t12s-param-stys`.
xae_t12e_pseudo_params(Ftys, Acc) ->
    case (not (is_list(Ftys) andalso Ftys =/= [])) of
        true -> lists:reverse(Acc);
        false -> xae_t12e_pseudo_params(al_cdr(Ftys), al_cons([f, al_car(Ftys)], Acc))
    end.

%% Raw parameter annotations and type-parameter set of a callee form whose signature is certain: an unshadowed
%% top-level definition (or generated constructor) name, or a `lambda` literal with a positional parameter list.
xae_t12e_callee_ptes(F, Env, Cx) ->
    case is_atom(F) of
        true -> Nm = xae_t12s_nm(F),
        Sig = case ((Nm =:= nil orelse Nm =:= []) orelse maps:is_key(Nm, Env)) of
            true -> nil;
            false -> maps:get(Nm, xae_t12s_cx_sigs(Cx), nil)
        end,
        case (is_tuple(Sig) andalso element(1, Sig) =:= al_vec) of
            true -> al_cons(al_at(Sig, 4), al_at(Sig, 0));
            false -> nil
        end;
        false -> case ((xae_t12s_hd(F) =:= "lambda") andalso
            (not maps:is_key("lambda", Env)) andalso
            al_pairp(al_cdr(F)) andalso
            (not al_truthy(xae_t12s_variadic_p(al_car(al_cdr(F)))))) of
            true -> al_cons(xae_t12_raw_param_tys(al_car(al_cdr(F)), nil), xae_t12s_cx_tps(Cx));
            false -> nil
        end
    end.

%% Checks each argument against the matching parameter annotation for the effect-claim rules only.
% -spec xae_t12e_chk_each(string(), any(), any(), any(), any(), any()) -> any().
xae_t12e_chk_each(Callee, Ptes, Tps, Args, Env, Cx) ->
    case ((not (is_list(Ptes) andalso Ptes =/= [])) orelse (not (is_list(Args) andalso Args =/= []))) of
        true -> true;
        false ->
            xae_t12e_chk_arg(Callee, al_car(Ptes), Tps, xae_t12s_sty(al_car(Args), Env, Cx), Cx),
            xae_t12e_chk_each(Callee, al_cdr(Ptes), Tps, al_cdr(Args), Env, Cx)
    end.

%% Checks `(funcall f a ...)` of a callee with a certain signature against its parameters' effect claims, reporting
%% the compiler's `argument to funcall` / `argument to apply` diagnostics.
% -spec xae_t12e_chk_funcall(string(), any(), any(), any(), any()) -> any().
xae_t12e_chk_funcall(Callee, F, Args, Env, Cx) ->
    Pr = xae_t12e_callee_ptes(F, Env, Cx),
    case ((Pr =:= nil orelse Pr =:= []) orelse
        (not (xae_proper_list_len_loop(al_car(Pr), 0) =:= xae_proper_list_len_loop(Args, 0)))) of
        true -> true;
        false -> xae_t12e_chk_each(Callee, al_car(Pr), al_cdr(Pr), Args, Env, Cx)
    end.

%% Checks `(apply f a ... (list b ...))` whose spread argument is a literal list, as the call it spreads into.
xae_t12e_chk_apply(F, Rest, Env, Cx) ->
    Lst = xae_t12s_last(Rest),
    case ((xae_t12s_hd(Lst) =:= "list") andalso
        (not maps:is_key("list", Env)) andalso
        al_truthy(xae_proper_list_p(Lst))) of
        true -> xae_t12e_chk_funcall("apply", F, (xae_t12e_butlast(Rest, nil) ++ al_cdr(Lst)), Env, Cx);
        false -> true
    end.

%% All but the last element of a non-empty proper list.
xae_t12e_butlast(Xs, Acc) ->
    case (not al_pairp(al_cdr(Xs))) of
        true -> lists:reverse(Acc);
        false -> xae_t12e_butlast(al_cdr(Xs), al_cons(al_car(Xs), Acc))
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

al_pairp([_ | _]) -> true;
al_pairp(_) -> false.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

al_vecp({al_vec, _}) -> true;
al_vecp(_) -> false.

