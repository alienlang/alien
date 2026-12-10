% [Alien pure view (erlang) | 30 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xar_t21a_newtype_form_p/1, xar_t21a_field_name/1, xar_t21a_unwrap_base/3, xar_t21a_prescan_newtype/4, xar_t21a_compact_add_topfns/2, xar_t21a_resolve_call/3, xar_t21a_call_p/3, xar_t21a_erl_call_p/3, xar_t21a_resolve_erl_call/3, xar_t21a_render_pjtr_decl/4, xar_t21a_render_go_decl/3, xar_t21a_render_cpp_decl/3, xar_t21a_render_sw_decl/4, xar_t21a_render_kt_decl/4, xar_t21a_render_erl_decl/6, xar_t21a_pjtr_call/5, xar_t21a_go_call/4, xar_t21a_cpp_call/4, xar_t21a_sw_call/4, xar_t21a_kt_call/4, xar_t21a_erl_call/4]).

%% True when `f` is a well-formed `(newtype Hdr Base [field])` declaration.
% -spec xar_t21a_newtype_form_p(any()) -> boolean().
xar_t21a_newtype_form_p(F) ->
    case (is_list(F) andalso F =/= []) of
        true ->
            case is_atom(al_car(F)) of
                true ->
                    case (al_str(al_car(F)) =:= "newtype") of
                        true ->
                            case (xar_proper_list_len(F) >= 3) of
                                true ->
                                    xar_core_m_type_hdr_p(al_car(al_cdr(F)));
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Extract the lowercased field name of a `(newtype Hdr Base [field])` form (default `"val"`).
% -spec xar_t21a_field_name(any()) -> string().
xar_t21a_field_name(F) ->
    case ((xar_proper_list_len(F) >= 4) andalso
        is_atom(al_nth(3, F)) andalso
        (not al_null(al_nth(3, F)))) of
        true -> string:lowercase(al_str(al_nth(3, F)));
        false -> "val"
    end.

%% Unwrap a refinement `(Base x pred ...)` and detect `!`-prefixed affine bases, returning `(values base-clean is-affine)`.
xar_t21a_unwrap_base(Base, Stbl, ModCtx) ->
    B1 = case al_truthy(xar_t12_refine_p(Base, Stbl, ModCtx)) of
        true -> xar_t12_refine_base(Base);
        false -> Base
    end,
    IsAff = case (is_atom(B1) andalso (not (B1 =:= nil orelse B1 =:= []))) of
        true -> S = al_str(B1),
        ((al_len(S) > 1) andalso (al_at(S, 0) =:= 33));
        false -> case ((is_list(B1) andalso B1 =/= []) andalso is_atom(al_car(B1)) andalso (not al_null(al_car(B1)))) of
            true -> S_1 = al_str(al_car(B1)),
            ((al_len(S_1) > 1) andalso (al_at(S_1, 0) =:= 33));
            false -> nil
        end
    end,
    {values, B1, IsAff}.

%% Prescan a `(newtype Hdr Base [field])` declaration into `stbl` with its type header and generated helper keys.
xar_t21a_prescan_newtype(F, Stbl, Cases, ModPfx) ->
    {values, _Nsym, Nraw, Tps} = xar_split_type_hdr(al_car(al_cdr(F))),
    Nlow = string:lowercase(Nraw),
    Pbase = xar_pascal_base_for(Nraw, Cases),
    Field = xar_t21a_field_name(F),
    Base = al_nth(2, F),
    Key = case (ModPfx =:= nil orelse ModPfx =:= []) of
        true -> Nlow;
        false -> (ModPfx ++ "/" ++ Nlow)
    end,
    MkKey = case (ModPfx =:= nil orelse ModPfx =:= []) of
        true -> ("make-" ++ Nlow);
        false -> (ModPfx ++ "/make-" ++ Nlow)
    end,
    AccKey = (Key ++ "-" ++ Field),
    UpdKey = (Key ++ "-with-" ++ Field),
    PredKey = (Key ++ "-p"),
    Rec = al_vec([Nraw, Tps, Base, Field]),
    St00 = al_put(al_put(al_put(al_put(Stbl, "__has_newtype", true), ("__type_" ++ Key), true), ("__is_newtype_" ++ Key), Rec), ("__pascal_" ++ Key), Pbase),
    St0 = al_put(al_put(al_put(al_put(al_put(St00, (case (ModPfx =:= nil orelse ModPfx =:= []) of
    true -> "__top_type_";
    false -> "__mod_type_"
end ++ Key), true), ("__nt_make_" ++ MkKey), Key), ("__nt_acc_" ++ AccKey), Key), ("__nt_with_" ++ UpdKey), Key), ("__nt_pred_" ++ PredKey), Key),
    St1 = case (Tps =:= nil orelse Tps =:= []) of
        true -> St0;
        false -> xar_add_tparams_map(Tps, al_put(St0, ("__type_tparams_" ++ Key), Tps))
    end,
    St2 = xar_mod_put_def(
        xar_mod_put_def(
            xar_mod_put_def(
                xar_mod_put_def(xar_mod_put_def(St1, ModPfx, Nlow), ModPfx, ("make-" ++ Nlow)),
                ModPfx,
                (Nlow ++ "-p")
            ),
            ModPfx,
            (Nlow ++ "-" ++ Field)
        ),
        ModPfx,
        (Nlow ++ "-with-" ++ Field)
    ),
    St2.

%% Register newtype helper names in the compact-mode top-level shadow set so they are never renamed.
xar_t21a_compact_add_topfns(F, Acc) ->
    {values, _Nsym, Nraw, _Tps} = xar_split_type_hdr(al_car(al_cdr(F))),
    case (al_len(Nraw) =:= 0) of
        true -> Acc;
        false ->
            Sn = string:lowercase(Nraw),
            Fn = xar_t21a_field_name(F),
            al_put(al_put(al_put(al_put(Acc, ("make-" ++ Sn), true), (Sn ++ "-p"), true), (Sn ++ "-" ++ Fn), true), (Sn ++ "-with-" ++ Fn), true)
    end.

%% Look up canonical key `k` across `__nt_make_`, `__nt_acc_`, `__nt_with_`, `__nt_pred_` in `stbl`.
% local
% -spec xar_t21a_lookup_helper_key(string(), any()) -> any().
xar_t21a_lookup_helper_key(K, Stbl) ->
    case maps:is_key(("__nt_make_" ++ K), Stbl) of
        true -> Nk = maps:get(("__nt_make_" ++ K), Stbl, nil),
        al_vec([make, Nk, maps:get(("__is_newtype_" ++ Nk), Stbl, nil)]);
        false -> case maps:is_key(("__nt_acc_" ++ K), Stbl) of
            true -> Nk_1 = maps:get(("__nt_acc_" ++ K), Stbl, nil),
            al_vec([acc, Nk_1, maps:get(("__is_newtype_" ++ Nk_1), Stbl, nil)]);
            false -> case maps:is_key(("__nt_with_" ++ K), Stbl) of
                true -> Nk_2 = maps:get(("__nt_with_" ++ K), Stbl, nil),
                al_vec([with, Nk_2, maps:get(("__is_newtype_" ++ Nk_2), Stbl, nil)]);
                false -> case maps:is_key(("__nt_pred_" ++ K), Stbl) of
                    true -> Nk_3 = maps:get(("__nt_pred_" ++ K), Stbl, nil),
                    al_vec([pred, Nk_3, maps:get(("__is_newtype_" ++ Nk_3), Stbl, nil)]);
                    false -> nil
                end
            end
        end
    end.

%% Resolve a call head `hn` (qualified, module-local, unqualified import, or top-level) to `#(kind nt-key nt-rec)` or nil.
% -spec xar_t21a_resolve_call(string(), any(), any()) -> any().
xar_t21a_resolve_call(Hn, Env, Stbl) ->
    case ((Stbl =:= nil orelse Stbl =:= []) orelse
        (not maps:is_key("__has_newtype", Stbl)) orelse
        (not is_list(Hn))) of
        true -> nil;
        false ->
            N = al_len(Hn),
            Sl = case ((Hn =:= "/") orelse (Hn =:= "fx/") orelse (Hn =:= "f64/")) of
                true -> -1;
                false -> xar_last_slash_loop(Hn, 0, N, -1)
            end,
            case ((Sl > 0) andalso (al_wrap((Sl + 1)) < N)) of
                true ->
                    Pfx = string:lowercase(al_sub(Hn, 0, Sl)),
                    Meml = string:lowercase(al_sub(Hn, al_wrap((Sl + 1)), N)),
                    Al = case (Env =:= nil orelse Env =:= []) of
                        true -> nil;
                        false -> xar_env_aliases(Env)
                    end,
                    Tm = case (Al =:= nil orelse Al =:= []) of
                        true -> Pfx;
                        false -> al_map_get_or(Al, Pfx, Pfx)
                    end,
                    xar_t21a_lookup_helper_key((Tm ++ "/" ++ Meml), Stbl);
                false ->
                    Low = string:lowercase(Hn),
                    Cm = case (Env =:= nil orelse Env =:= []) of
                        true -> nil;
                        false -> xar_env_curmod(Env)
                    end,
                    H1 = case (Cm =:= nil orelse Cm =:= []) of
                        true -> nil;
                        false -> xar_t21a_lookup_helper_key((Cm ++ "/" ++ Low), Stbl)
                    end,
                    case (not (H1 =:= nil orelse H1 =:= [])) of
                        true -> H1;
                        false ->
                            Uq = case (Env =:= nil orelse Env =:= []) of
                                true -> nil;
                                false -> xar_env_unqual(Env)
                            end,
                            Tm_1 = case (Uq =:= nil orelse Uq =:= []) of
                                true -> nil;
                                false -> maps:get(Low, Uq, nil)
                            end,
                            H2 = case (Tm_1 =:= nil orelse Tm_1 =:= []) of
                                true -> nil;
                                false -> xar_t21a_lookup_helper_key((Tm_1 ++ "/" ++ Low), Stbl)
                            end,
                            case (not (H2 =:= nil orelse H2 =:= [])) of
                                true -> H2;
                                false -> xar_t21a_lookup_helper_key(Low, Stbl)
                            end
                    end
            end
    end.

%% True when `hn` is an unshadowed call to a declared newtype helper (`make-<n>`, `<n>-<f>`, `<n>-with-<f>`, `<n>-p`).
% -spec xar_t21a_call_p(string(), any(), any()) -> boolean().
xar_t21a_call_p(Hn, Env, Stbl) ->
    ((not (Stbl =:= nil orelse Stbl =:= [])) andalso
        maps:is_key("__has_newtype", Stbl) andalso
        al_null(maps:get(Hn, xar_env_rmap(Env), nil)) andalso
        (not al_null(xar_t21a_resolve_call(Hn, Env, Stbl)))).

%% True when `hn` is an unshadowed Erlang call to a declared newtype helper.
% -spec xar_t21a_erl_call_p(string(), any(), any()) -> boolean().
xar_t21a_erl_call_p(Hn, Env, Stbl) ->
    ((not (Stbl =:= nil orelse Stbl =:= [])) andalso
        maps:is_key("__has_newtype", Stbl) andalso
        al_null(maps:get(Hn, xar_erl_env_rmap(Env), nil)) andalso
        (not al_null(xar_t21a_resolve_erl_call(Hn, Env, Stbl)))).

%% Resolve an Erlang call head `hn` against Erlang's `env` aliases/curmod/unqual to `#(kind nt-key nt-rec)` or nil.
% -spec xar_t21a_resolve_erl_call(string(), any(), any()) -> any().
xar_t21a_resolve_erl_call(Hn, Env, Stbl) ->
    case ((Stbl =:= nil orelse Stbl =:= []) orelse
        (not maps:is_key("__has_newtype", Stbl)) orelse
        (not is_list(Hn))) of
        true -> nil;
        false ->
            N = al_len(Hn),
            Sl = case ((Hn =:= "/") orelse (Hn =:= "fx/") orelse (Hn =:= "f64/")) of
                true -> -1;
                false -> xar_last_slash_loop(Hn, 0, N, -1)
            end,
            case ((Sl > 0) andalso (al_wrap((Sl + 1)) < N)) of
                true ->
                    Pfx = string:lowercase(al_sub(Hn, 0, Sl)),
                    Meml = string:lowercase(al_sub(Hn, al_wrap((Sl + 1)), N)),
                    Al = xar_erl_env_aliases(Env),
                    Tm = case (Al =:= nil orelse Al =:= []) of
                        true -> Pfx;
                        false -> al_map_get_or(Al, Pfx, Pfx)
                    end,
                    xar_t21a_lookup_helper_key((Tm ++ "/" ++ Meml), Stbl);
                false ->
                    Low = string:lowercase(Hn),
                    Cm = xar_erl_env_curmod(Env),
                    H1 = case (Cm =:= nil orelse Cm =:= []) of
                        true -> nil;
                        false -> xar_t21a_lookup_helper_key((Cm ++ "/" ++ Low), Stbl)
                    end,
                    case (not (H1 =:= nil orelse H1 =:= [])) of
                        true -> H1;
                        false ->
                            Uq = xar_erl_env_unqual(Env),
                            Tm_1 = case (Uq =:= nil orelse Uq =:= []) of
                                true -> nil;
                                false -> maps:get(Low, Uq, nil)
                            end,
                            H2 = case (Tm_1 =:= nil orelse Tm_1 =:= []) of
                                true -> nil;
                                false -> xar_t21a_lookup_helper_key((Tm_1 ++ "/" ++ Low), Stbl)
                            end,
                            case (not (H2 =:= nil orelse H2 =:= [])) of
                                true -> H2;
                                false -> xar_t21a_lookup_helper_key(Low, Stbl)
                            end
                    end
            end
    end.

%% Classify a clean newtype base type into `'int`, `'bool`, `'float`, `'str`, `'fn`, `'tparam`, or `'heap`.
% local
% -spec xar_t21a_base_kind(any(), any(), any(), integer()) -> atom().
xar_t21a_base_kind(Base, Tpset, Stbl, Depth) ->
    case (Depth > 16) of
        true -> heap;
        false -> case (is_atom(Base) andalso (not (Base =:= nil orelse Base =:= []))) of
            true -> Raw = string:lowercase(al_str(Base)),
            S = case ((al_len(Raw) > 1) andalso (al_at(Raw, 0) =:= 33)) of
                true -> al_sub(Raw, 1, al_len(Raw));
                false -> Raw
            end,
            case ((not (Tpset =:= nil orelse Tpset =:= [])) andalso maps:is_key(S, Tpset)) of
                true -> tparam;
                false -> case ((S =:= "i64") orelse (S =:= "int") orelse (S =:= "fixnum")) of
                    true -> int;
                    false -> case ((S =:= "bool") orelse (S =:= "boolean")) of
                        true -> bool;
                        false -> case ((S =:= "f64") orelse
                            (S =:= "float") orelse
                            (S =:= "f32") orelse
                            (S =:= "num") orelse
                            (S =:= "number")) of
                            true -> float;
                            false -> case ((S =:= "str") orelse (S =:= "string") orelse (S =:= "sym") orelse (S =:= "symbol")) of
                                true -> str;
                                false -> case ((not (Stbl =:= nil orelse Stbl =:= [])) andalso maps:is_key(("__is_newtype_" ++ S), Stbl)) of
                                    true -> Nr = maps:get(("__is_newtype_" ++ S), Stbl, nil),
                                    xar_t21a_base_kind(al_at(Nr, 2), #{}, Stbl, al_wrap((Depth + 1)));
                                    false -> case ((not (Stbl =:= nil orelse Stbl =:= [])) andalso maps:is_key(("__type_target_" ++ S), Stbl)) of
                                        true -> xar_t21a_base_kind(maps:get(("__type_target_" ++ S), Stbl, nil), #{}, Stbl, al_wrap((Depth + 1)));
                                        false -> heap
                                    end
                                end
                            end
                        end
                    end
                end
            end;
            false -> case ((is_list(Base) andalso Base =/= []) andalso
                is_atom(al_car(Base)) andalso
                (not al_null(al_car(Base)))) of
                true -> Raw_1 = string:lowercase(al_str(al_car(Base))),
                S_1 = case ((al_len(Raw_1) > 1) andalso (al_at(Raw_1, 0) =:= 33)) of
                    true -> al_sub(Raw_1, 1, al_len(Raw_1));
                    false -> Raw_1
                end,
                case ((S_1 =:= "fn") orelse (S_1 =:= "function")) of
                    true -> fn;
                    false -> case ((not (Stbl =:= nil orelse Stbl =:= [])) andalso maps:is_key(("__is_newtype_" ++ S_1), Stbl)) of
                        true -> Nr_1 = maps:get(("__is_newtype_" ++ S_1), Stbl, nil),
                        xar_t21a_base_kind(al_at(Nr_1, 2), #{}, Stbl, al_wrap((Depth + 1)));
                        false -> heap
                    end
                end;
                false -> heap
            end
        end
    end.

%% True when `tvlow` occurs as a free type symbol inside `expr`.
% local
% -spec xar_t21a_sym_occurs_p(string(), any()) -> boolean().
xar_t21a_sym_occurs_p(Tvlow, Expr) ->
    case (is_atom(Expr) andalso (not (Expr =:= nil orelse Expr =:= []))) of
        true -> (string:lowercase(al_str(Expr)) =:= Tvlow);
        false -> case (is_list(Expr) andalso Expr =/= []) of
            true -> case xar_t21a_sym_occurs_p(Tvlow, al_car(Expr)) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    xar_t21a_sym_occurs_p(Tvlow, al_cdr(Expr))
            end;
            false -> nil
        end
    end.

%% Return the rendered PascalCase type vars of `tparams` that do not appear in `base` (Rust PhantomData slots).
% local
xar_t21a_phantom_tvars(Vtps, Tvars, Base, Acc) ->
    case ((Vtps =:= nil orelse Vtps =:= []) orelse (Tvars =:= nil orelse Tvars =:= [])) of
        true -> lists:reverse(Acc);
        false ->
            xar_t21a_phantom_tvars(
                al_cdr(Vtps),
                al_cdr(Tvars),
                Base,
                case al_truthy(xar_t21a_sym_occurs_p(string:lowercase(al_car(Vtps)), Base)) of
                    true -> Acc;
                    false -> al_cons(al_car(Tvars), Acc)
                end
            )
    end.

%% Build the Rust `#[derive(...)]` attribute line gated by Section 8.2 rules for `base-clean` and `is-affine`.
% local
% -spec xar_t21a_rust_derive_line(any(), boolean(), any(), any()) -> string().
xar_t21a_rust_derive_line(BaseClean, IsAffine, Tpset, Stbl) ->
    Bk = xar_t21a_base_kind(BaseClean, Tpset, Stbl, 0),
    case (Bk =:= fn) of
        true -> "";
        false -> case al_truthy(IsAffine) of
            true -> "#[derive(Debug)]\n";
            false -> case ((Bk =:= int) orelse (Bk =:= bool)) of
                true -> "#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash)]\n";
                false -> case (Bk =:= float) of
                    true -> "#[derive(Clone, Copy, Debug, PartialEq)]\n";
                    false -> case (Bk =:= str) of
                        true -> "#[derive(Clone, Debug, PartialEq, Eq, Hash)]\n";
                        false -> "#[derive(Clone, Debug, PartialEq)]\n"
                    end
                end
            end
        end
    end.

%% Format a Rust `PhantomData<...>` tuple field suffix for unused generic type parameters, or `""` when none.
% local
% -spec xar_t21a_rust_phantom_field(any()) -> string().
xar_t21a_rust_phantom_field(Ptvs) ->
    case (Ptvs =:= nil orelse Ptvs =:= []) of
        true -> "";
        false -> case al_null(al_cdr(Ptvs)) of
            true -> (", pub std::marker::PhantomData<" ++ al_car(Ptvs) ++ ">");
            false -> (", pub std::marker::PhantomData<(" ++ string_join(Ptvs, ", ") ++ ")>")
        end
    end.

%% True when a declared newtype has any phantom value type parameters (for Rust constructor calls).
% local
% -spec xar_t21a_has_phantom_p(any(), any(), any()) -> boolean().
xar_t21a_has_phantom_p(NtRec, Stbl, ModCtx) ->
    Vtps = xar_value_tparams(al_at(NtRec, 1)),
    case (Vtps =:= nil orelse Vtps =:= []) of
        true -> nil;
        false ->
            {values, Bclean, _Aff} = xar_t21a_unwrap_base(al_at(NtRec, 2), Stbl, ModCtx),
            (not al_null(xar_t21a_phantom_tvars(Vtps, Vtps, Bclean, nil)))
    end.

%% Render `(newtype Hdr Base [field])` in Python, JavaScript, TypeScript, or Rust.
% -spec xar_t21a_render_pjtr_decl(any(), any(), any(), any()) -> string().
xar_t21a_render_pjtr_decl(Form, Env, Stbl, Lang) ->
    {values, _Nsym, Nraw, Tparams} = xar_split_type_hdr(al_car(al_cdr(Form))),
    {values, Bclean, IsAff} = xar_t21a_unwrap_base(al_nth(2, Form), Stbl, xar_env_to_mod_ctx(Env)),
    Kw = xar_env_kw(Env),
    Cname = xar_lookup_pascal_in(Nraw, Env, Stbl, Kw, Lang),
    {values, Tvars, Tpset} = xar_disambig_tparams(Tparams, Kw, nil),
    StblTp = xar_stbl_rust_dyn(xar_stbl_with_hdr_params(Stbl, Tpset, Tparams), Lang),
    Rhs0 = xar_render_type_in(Bclean, Lang, Kw, Env, StblTp),
    Tgen = case (Tvars =:= nil orelse Tvars =:= []) of
        true -> "";
        false -> ("<" ++ string_join(Tvars, ", ") ++ ">")
    end,
    case (Lang =:= "py") of
        true -> PyRhs = case (xar_t21a_base_kind(Bclean, Tpset, Stbl, 0) =:= tparam) of
            true -> "Any";
            false -> Rhs0
        end,
        (Cname ++ " = NewType(\"" ++ Cname ++ "\", " ++ PyRhs ++ ")\n\n");
        false -> case (Lang =:= "js") of
            true -> Tmpl = case (Tvars =:= nil orelse Tvars =:= []) of
                true -> "";
                false -> ("@template " ++ string_join(Tvars, ", ") ++ " ")
            end,
            ("/** " ++ Tmpl ++ "@typedef {" ++ xar_sanitize_comment(Rhs0, true) ++ "} " ++ xar_sanitize_comment(Cname, true) ++ " */\n\n");
            false -> case (Lang =:= "ts") of
                true -> ("export type " ++ Cname ++ Tgen ++ " = " ++ Rhs0 ++ " & { readonly __brand: \"" ++ Cname ++ "\" };\n\n");
                false -> Drv = xar_t21a_rust_derive_line(Bclean, IsAff, Tpset, Stbl),
                Ptvs = xar_t21a_phantom_tvars(xar_value_tparams(Tparams), Tvars, Bclean, nil),
                Ph = xar_t21a_rust_phantom_field(Ptvs),
                ("#[repr(transparent)]\n" ++ Drv ++ "pub struct " ++ Cname ++ Tgen ++ "(pub " ++ Rhs0 ++ Ph ++ ");\n\n")
            end
        end
    end.

%% Render `(newtype Hdr Base [field])` in Go (`type UserId int64`, or generic `type Tagged[A any] struct{ Val A }` + constructor).
% -spec xar_t21a_render_go_decl(any(), any(), any()) -> string().
xar_t21a_render_go_decl(Form, Env, Stbl) ->
    {values, _Nsym, Nraw, Tparams} = xar_split_type_hdr(al_car(al_cdr(Form))),
    {values, Bclean, _Aff} = xar_t21a_unwrap_base(al_nth(2, Form), Stbl, xar_env_to_mod_ctx(Env)),
    Kw = xar_env_kw(Env),
    Cname = xar_go_lookup_pascal(Nraw, Env, Stbl, Kw),
    Fraw = xar_t21a_field_name(Form),
    {values, Tvars, Tpset} = xar_disambig_tparams(Tparams, Kw, nil),
    StblTp = xar_stbl_with_hdr_params(Stbl, Tpset, Tparams),
    Rhs = xar_strip_blk_cmts(xar_go_render_type_tp(Bclean, Kw, Env, StblTp, Tpset)),
    case (Tvars =:= nil orelse Tvars =:= []) of
        true -> ("type " ++ Cname ++ " " ++ Rhs ++ "\n\n");
        false ->
            Fnm = xar_pascal_ident(Fraw, Kw),
            Tdecl = ("[" ++ string_join(xar_map_list(Tvars, fun(Tv) -> (Tv ++ " any") end), ", ") ++ "]"),
            Targs = ("[" ++ string_join(Tvars, ", ") ++ "]"),
            MkName = xar_go_sanitize_ident(("make-" ++ Nraw), Kw),
            ("type " ++ Cname ++ Tdecl ++ " struct{ " ++ Fnm ++ " " ++ Rhs ++ " }\n\n" ++ "func " ++ MkName ++ Tdecl ++ "(v " ++ Rhs ++ ") " ++ Cname ++ Targs ++ " {\n" ++ "\treturn " ++ Cname ++ Targs ++ "{" ++ Fnm ++ ": v}\n}\n\n")
    end.

%% Render `(newtype Hdr Base [field])` in C++20 (`struct UserId { int64_t val; bool operator==(...) const = default; };`).
% -spec xar_t21a_render_cpp_decl(any(), any(), any()) -> string().
xar_t21a_render_cpp_decl(Form, Env, Stbl) ->
    {values, _Nsym, Nraw, Tparams} = xar_split_type_hdr(al_car(al_cdr(Form))),
    {values, Bclean, _Aff} = xar_t21a_unwrap_base(al_nth(2, Form), Stbl, xar_env_to_mod_ctx(Env)),
    Kw = xar_env_kw(Env),
    Cm = xar_env_curmod(Env),
    Cname = xar_cpp_decl_pascal(Nraw, Cm, Stbl, Kw),
    Fraw = xar_t21a_field_name(Form),
    Fnm = xar_cpp_sanitize_ident(Fraw, Kw),
    {values, Tvars, Tpset} = xar_disambig_tparams(Tparams, Kw, nil),
    StblTp = xar_stbl_with_hdr_params(Stbl, Tpset, Tparams),
    Rhs = xar_strip_blk_cmts(xar_cpp_render_type_tp(Bclean, Kw, Env, StblTp, Tpset)),
    Tdecl = case (Tvars =:= nil orelse Tvars =:= []) of
        true -> "";
        false -> ("template <" ++ string_join(xar_map_list(Tvars, fun(Tv) -> ("typename " ++ Tv) end), ", ") ++ ">\n")
    end,
    EqOp = case (xar_t21a_base_kind(Bclean, Tpset, Stbl, 0) =:= fn) of
        true -> "";
        false -> (" bool operator==(const " ++ Cname ++ "&) const = default;")
    end,
    (Tdecl ++ "struct " ++ Cname ++ " { " ++ Rhs ++ " " ++ Fnm ++ ";" ++ EqOp ++ " };\n\n").

%% Render `(newtype Hdr Base [field])` in Swift (`struct UserId: Hashable { var val: Int64 }`, `Equatable` for floats).
% -spec xar_t21a_render_sw_decl(any(), integer(), any(), any()) -> string().
xar_t21a_render_sw_decl(Form, Lvl, Env, Stbl) ->
    {values, _Nsym, Nraw, Tparams} = xar_split_type_hdr(al_car(al_cdr(Form))),
    {values, Bclean, _Aff} = xar_t21a_unwrap_base(al_nth(2, Form), Stbl, xar_env_to_mod_ctx(Env)),
    Kw = xar_env_kw(Env),
    Pad = xar_sw_indent(Lvl),
    Cname = xar_sw_lookup_pascal(Nraw, Env, Stbl, Kw),
    Fraw = xar_t21a_field_name(Form),
    Fnm = xar_sw_sanitize_ident(Fraw, Kw),
    {values, Tvars, Tpset} = xar_disambig_tparams(Tparams, Kw, nil),
    StblTp = xar_stbl_with_hdr_params(Stbl, Tpset, Tparams),
    Rhs = xar_strip_blk_cmts(xar_sw_render_type_tp(Bclean, Kw, Env, StblTp, Tpset)),
    Tgen = case (Tvars =:= nil orelse Tvars =:= []) of
        true -> "";
        false -> ("<" ++ string_join(Tvars, ", ") ++ ">")
    end,
    Bk = xar_t21a_base_kind(Bclean, Tpset, Stbl, 0),
    Proto = case ((Bk =:= fn) orelse (Bk =:= tparam)) of
        true -> "";
        false -> case (Bk =:= float) of
            true -> ": Equatable";
            false -> ": Hashable"
        end
    end,
    (Pad ++ "struct " ++ Cname ++ Tgen ++ Proto ++ " { var " ++ Fnm ++ ": " ++ Rhs ++ " }\n\n").

%% Format a Kotlin newtype property name, backtick-quoting `val` (and other Kotlin keywords) per Section 8.2.
% local
% -spec xar_t21a_kt_field_ident(string(), any()) -> string().
xar_t21a_kt_field_ident(Fraw, Kw) ->
    case ((Fraw =:= "val") orelse maps:is_key(Fraw, Kw)) of
        true -> ("`" ++ Fraw ++ "`");
        false -> xar_kt_sanitize_ident(Fraw, Kw)
    end.

%% Render `(newtype Hdr Base [field])` in Kotlin (`@JvmInline value class UserId(val \`val\`: Long)`).
% -spec xar_t21a_render_kt_decl(any(), integer(), any(), any()) -> string().
xar_t21a_render_kt_decl(Form, Lvl, Env, Stbl) ->
    {values, _Nsym, Nraw, Tparams} = xar_split_type_hdr(al_car(al_cdr(Form))),
    {values, Bclean, _Aff} = xar_t21a_unwrap_base(al_nth(2, Form), Stbl, xar_env_to_mod_ctx(Env)),
    Kw = xar_env_kw(Env),
    Pad = xar_kt_indent(Lvl),
    Cname = xar_kt_lookup_pascal(Nraw, Env, Stbl, Kw),
    Fraw = xar_t21a_field_name(Form),
    Fnm = xar_t21a_kt_field_ident(Fraw, Kw),
    {values, Tvars, Tpset} = xar_disambig_tparams(Tparams, Kw, nil),
    StblTp = xar_stbl_with_hdr_params(Stbl, Tpset, Tparams),
    Rhs = xar_strip_blk_cmts(xar_kt_render_type_tp(Bclean, Kw, Env, StblTp, Tpset)),
    Tgen = case (Tvars =:= nil orelse Tvars =:= []) of
        true -> "";
        false -> ("<" ++ string_join(Tvars, ", ") ++ ">")
    end,
    (Pad ++ "@JvmInline value class " ++ Cname ++ Tgen ++ "(val " ++ Fnm ++ ": " ++ Rhs ++ ")\n\n").

%% Render `(newtype Hdr Base [field])` in Erlang (`-opaque userid() :: integer().`).
% -spec xar_t21a_render_erl_decl(any(), any(), any(), any(), any(), any()) -> string().
xar_t21a_render_erl_decl(Form, Env, Stbl, Doc, Annotate, PosKey) ->
    {values, _Nsym, Nraw, Tparams0} = xar_split_type_hdr(al_car(al_cdr(Form))),
    {values, Tparams, _Evs} = xar_partition_tparams(Tparams0),
    {values, Bclean, _Aff} = xar_t21a_unwrap_base(al_nth(2, Form), Stbl, xar_env_to_mod_ctx(Env)),
    Kw = xar_erl_env_kw(Env),
    Cm = xar_erl_env_curmod(Env),
    Tatom = xar_erl_flat_fn_name(Nraw, Cm, Kw, Stbl),
    Tpset = case (Tparams =:= nil orelse Tparams =:= []) of
        true -> nil;
        false -> xar_tparam_strs_to_set(Tparams, #{})
    end,
    StblTp = xar_stbl_with_hdr_params(Stbl, Tpset, Tparams0),
    Tvars = xar_erl_alias_tparams_vars(Tparams, Bclean, nil),
    Rhs = xar_erl_render_type(Bclean, Env, StblTp, Tpset),
    Ann = case al_truthy(Annotate) of
        true -> xar_erl_annotate_line(Form);
        false -> ""
    end,
    Spos = case (Stbl =:= nil orelse Stbl =:= []) of
        true -> nil;
        false -> maps:get("__erl_safe_pos", Stbl, nil)
    end,
    Pfx = case ((not (Spos =:= nil orelse Spos =:= [])) andalso maps:is_key(PosKey, Spos)) of
        true -> "-opaque ";
        false -> "%% -opaque "
    end,
    (Ann ++ Doc ++ Pfx ++ Tatom ++ "(" ++ string_join(Tvars, ", ") ++ ") :: " ++ Rhs ++ ".\n\n").

%% Render a base representation predicate check in Python/JS/TS for `(<n>-p v)`.
% local
% -spec xar_t21a_pjtr_pred(string(), any(), any(), any(), string()) -> string().
xar_t21a_pjtr_pred(V, BaseClean, Tpset, Stbl, Lang) ->
    Bk = xar_t21a_base_kind(BaseClean, Tpset, Stbl, 0),
    case (Lang =:= "py") of
        true -> case (Bk =:= int) of
            true -> ("(isinstance(" ++ V ++ ", int) and not isinstance(" ++ V ++ ", bool))");
            false -> case (Bk =:= float) of
                true -> ("isinstance(" ++ V ++ ", float)");
                false -> case (Bk =:= bool) of
                    true -> ("isinstance(" ++ V ++ ", bool)");
                    false -> case (Bk =:= str) of
                        true -> ("isinstance(" ++ V ++ ", str)");
                        false -> case (Bk =:= tparam) of
                            true -> "True";
                            false -> "True"
                        end
                    end
                end
            end
        end;
        false -> case al_truthy(xar_str_eq2(Lang, "js", "ts")) of
            true -> case (Bk =:= int) of
                true -> ("(typeof " ++ V ++ " === \"bigint\")");
                false -> case (Bk =:= float) of
                    true -> ("(typeof " ++ V ++ " === \"number\")");
                    false -> case (Bk =:= bool) of
                        true -> ("(typeof " ++ V ++ " === \"boolean\")");
                        false -> case (Bk =:= str) of
                            true -> ("(typeof " ++ V ++ " === \"string\")");
                            false -> "true"
                        end
                    end
                end
            end;
            false -> "true"
        end
    end.

%% Render a newtype helper call (`make-<n>`, `<n>-<field>`, `<n>-with-<field>`, `<n>-p`) in Python, JS, TS, or Rust.
% -spec xar_t21a_pjtr_call(string(), any(), any(), any(), string()) -> string().
xar_t21a_pjtr_call(Hn, Args, Env, Stbl, Lang) ->
    Hit = xar_t21a_resolve_call(Hn, Env, Stbl),
    Kind = al_at(Hit, 0),
    Nkey = al_at(Hit, 1),
    Rec = al_at(Hit, 2),
    Kw = xar_env_kw(Env),
    Cname = xar_lookup_pascal_in(Nkey, Env, Stbl, Kw, Lang),
    Tparams = al_at(Rec, 1),
    Tpset = xar_tparam_strs_to_set(xar_value_tparams(Tparams), #{}),
    Vals = xar_render_expr_list(Args, Env, Stbl, Lang, nil),
    A0 = case (is_list(Vals) andalso Vals =/= []) of
        true -> al_car(Vals);
        false -> ""
    end,
    A1 = case ((is_list(Vals) andalso Vals =/= []) andalso al_pairp(al_cdr(Vals))) of
        true -> al_car(al_cdr(Vals));
        false -> A0
    end,
    {values, Bclean, _Aff} = xar_t21a_unwrap_base(al_at(Rec, 2), Stbl, xar_env_to_mod_ctx(Env)),
    case ((Kind =:= make) orelse (Kind =:= with)) of
        true -> V = case (Kind =:= make) of
            true -> A0;
            false -> A1
        end,
        case (Lang =:= "py") of
            true -> (Cname ++ "(" ++ V ++ ")");
            false -> case (Lang =:= "js") of
                true -> V;
                false -> case (Lang =:= "ts") of
                    true -> Vtps = xar_value_tparams(Tparams),
                    Targs = case (Vtps =:= nil orelse Vtps =:= []) of
                        true -> "";
                        false -> ("<" ++ string_join(xar_map_list(Vtps, fun(_T) -> "any" end), ", ") ++ ">")
                    end,
                    ("(" ++ V ++ " as " ++ Cname ++ Targs ++ ")");
                    false -> case al_truthy(xar_t21a_has_phantom_p(Rec, Stbl, xar_env_to_mod_ctx(Env))) of
                        true -> (Cname ++ "(" ++ V ++ ", std::marker::PhantomData)");
                        false -> (Cname ++ "(" ++ V ++ ")")
                    end
                end
            end
        end;
        false -> case (Kind =:= acc) of
            true -> case ((Lang =:= "py") orelse (Lang =:= "js")) of
                true -> A0;
                false -> case (Lang =:= "ts") of
                    true -> Bstr = case (xar_t21a_base_kind(Bclean, Tpset, Stbl, 0) =:= tparam) of
                        true -> "any";
                        false -> xar_render_type_in(Bclean, "ts", Kw, Env, Stbl)
                    end,
                    ("(" ++ A0 ++ " as " ++ Bstr ++ ")");
                    false -> (xar_wrap_recv(A0) ++ ".0")
                end
            end;
            false -> xar_t21a_pjtr_pred(A0, Bclean, Tpset, Stbl, Lang)
        end
    end.

%% Render a newtype helper call in Go (`UserId(x)` / `int64(u)` for non-generic; `makeTagged(x)` / `u.Val` for generic).
% -spec xar_t21a_go_call(string(), any(), any(), any()) -> string().
xar_t21a_go_call(Hn, Args, Env, Stbl) ->
    Hit = xar_t21a_resolve_call(Hn, Env, Stbl),
    Kind = al_at(Hit, 0),
    Nkey = al_at(Hit, 1),
    Rec = al_at(Hit, 2),
    Kw = xar_env_kw(Env),
    Cname = xar_go_lookup_pascal(Nkey, Env, Stbl, Kw),
    Vtps = xar_value_tparams(al_at(Rec, 1)),
    IsGen = (not (Vtps =:= nil orelse Vtps =:= [])),
    Fnm = xar_pascal_ident(al_at(Rec, 3), Kw),
    Vals = xar_go_render_expr_list(Args, Env, Stbl, nil),
    A0 = case (is_list(Vals) andalso Vals =/= []) of
        true -> al_car(Vals);
        false -> ""
    end,
    A1 = case ((is_list(Vals) andalso Vals =/= []) andalso al_pairp(al_cdr(Vals))) of
        true -> al_car(al_cdr(Vals));
        false -> A0
    end,
    {values, Bclean, _Aff} = xar_t21a_unwrap_base(al_at(Rec, 2), Stbl, xar_env_to_mod_ctx(Env)),
    case ((Kind =:= make) orelse (Kind =:= with)) of
        true -> RawA = case (Kind =:= make) of
            true -> case (is_list(Args) andalso Args =/= []) of
                true -> al_car(Args);
                false -> nil
            end;
            false -> case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args))) of
                true -> al_car(al_cdr(Args));
                false -> nil
            end
        end,
        V0 = case (Kind =:= make) of
            true -> A0;
            false -> A1
        end,
        V = case (al_truthy(IsGen) andalso is_number(RawA)) of
            true -> ("int64(" ++ V0 ++ ")");
            false -> V0
        end,
        case al_truthy(IsGen) of
            true -> (xar_go_sanitize_ident(("make-" ++ al_at(Rec, 0)), Kw) ++ "(" ++ V ++ ")");
            false -> (Cname ++ "(" ++ V ++ ")")
        end;
        false -> case (Kind =:= acc) of
            true -> case al_truthy(IsGen) of
                true -> (xar_go_wrap_recv(A0) ++ "." ++ Fnm);
                false ->
                    Bstr = xar_strip_blk_cmts(xar_go_render_type(Bclean, Kw, Env, Stbl)),
                    (Bstr ++ "(" ++ A0 ++ ")")
            end;
            false -> "true"
        end
    end.

%% Render a newtype helper call in C++20 (`UserId{x}` / `u.val`).
% -spec xar_t21a_cpp_call(string(), any(), any(), any()) -> string().
xar_t21a_cpp_call(Hn, Args, Env, Stbl) ->
    Hit = xar_t21a_resolve_call(Hn, Env, Stbl),
    Kind = al_at(Hit, 0),
    Nkey = al_at(Hit, 1),
    Rec = al_at(Hit, 2),
    Kw = xar_env_kw(Env),
    Cname = xar_cpp_lookup_pascal(Nkey, Env, Stbl, Kw),
    Fnm = xar_cpp_sanitize_ident(al_at(Rec, 3), Kw),
    Vals = xar_cpp_render_expr_list(Args, Env, Stbl, nil),
    A0 = case (is_list(Vals) andalso Vals =/= []) of
        true -> al_car(Vals);
        false -> ""
    end,
    A1 = case ((is_list(Vals) andalso Vals =/= []) andalso al_pairp(al_cdr(Vals))) of
        true -> al_car(al_cdr(Vals));
        false -> A0
    end,
    case ((Kind =:= make) orelse (Kind =:= with)) of
        true -> V = case (Kind =:= make) of
            true -> A0;
            false -> A1
        end,
        HasPh = xar_t21a_has_phantom_p(Rec, Stbl, xar_env_to_mod_ctx(Env)),
        Targs = case al_truthy(HasPh) of
            true -> ("<" ++ string_join(xar_map_list(xar_value_tparams(al_at(Rec, 1)), fun(_T) -> "AlVal" end), ", ") ++ ">");
            false -> ""
        end,
        (Cname ++ Targs ++ "{" ++ V ++ "}");
        false -> case (Kind =:= acc) of
            true -> (xar_cpp_wrap_recv(A0) ++ "." ++ Fnm);
            false -> "true"
        end
    end.

%% Render a newtype helper call in Swift (`UserId(val: x)` / `u.val`).
% -spec xar_t21a_sw_call(string(), any(), any(), any()) -> string().
xar_t21a_sw_call(Hn, Args, Env, Stbl) ->
    Hit = xar_t21a_resolve_call(Hn, Env, Stbl),
    Kind = al_at(Hit, 0),
    Nkey = al_at(Hit, 1),
    Rec = al_at(Hit, 2),
    Kw = xar_env_kw(Env),
    Cname = xar_sw_lookup_pascal(Nkey, Env, Stbl, Kw),
    Fnm = xar_sw_sanitize_ident(al_at(Rec, 3), Kw),
    Vals = xar_sw_render_expr_list(Args, Env, Stbl, nil),
    A0 = case (is_list(Vals) andalso Vals =/= []) of
        true -> al_car(Vals);
        false -> ""
    end,
    A1 = case ((is_list(Vals) andalso Vals =/= []) andalso al_pairp(al_cdr(Vals))) of
        true -> al_car(al_cdr(Vals));
        false -> A0
    end,
    case ((Kind =:= make) orelse (Kind =:= with)) of
        true -> V = case (Kind =:= make) of
            true -> A0;
            false -> A1
        end,
        (Cname ++ "(" ++ Fnm ++ ": " ++ V ++ ")");
        false -> case (Kind =:= acc) of
            true -> (xar_sw_wrap_recv(A0) ++ "." ++ Fnm);
            false -> "true"
        end
    end.

%% Render a newtype helper call in Kotlin (`UserId(x)` / ``u.`val` ``).
% -spec xar_t21a_kt_call(string(), any(), any(), any()) -> string().
xar_t21a_kt_call(Hn, Args, Env, Stbl) ->
    Hit = xar_t21a_resolve_call(Hn, Env, Stbl),
    Kind = al_at(Hit, 0),
    Nkey = al_at(Hit, 1),
    Rec = al_at(Hit, 2),
    Kw = xar_env_kw(Env),
    Cname = xar_kt_lookup_pascal(Nkey, Env, Stbl, Kw),
    Fnm = xar_t21a_kt_field_ident(al_at(Rec, 3), Kw),
    Vals = xar_kt_render_expr_list(Args, Env, Stbl, nil),
    A0 = case (is_list(Vals) andalso Vals =/= []) of
        true -> al_car(Vals);
        false -> ""
    end,
    A1 = case ((is_list(Vals) andalso Vals =/= []) andalso al_pairp(al_cdr(Vals))) of
        true -> al_car(al_cdr(Vals));
        false -> A0
    end,
    case ((Kind =:= make) orelse (Kind =:= with)) of
        true -> V = case (Kind =:= make) of
            true -> A0;
            false -> A1
        end,
        (Cname ++ "(" ++ V ++ ")");
        false -> case (Kind =:= acc) of
            true -> (xar_kt_wrap_recv(A0) ++ "." ++ Fnm);
            false -> "true"
        end
    end.

%% Render a newtype helper call in Erlang (`make`/`acc`/`with` erase to identity, `pred` to base guard).
% -spec xar_t21a_erl_call(string(), any(), any(), any()) -> any().
xar_t21a_erl_call(Hn, Args, Env, Stbl) ->
    Hit = xar_t21a_resolve_erl_call(Hn, Env, Stbl),
    Kind = al_at(Hit, 0),
    Rec = al_at(Hit, 2),
    Tpset = xar_tparam_strs_to_set(xar_value_tparams(al_at(Rec, 1)), #{}),
    {values, Avals, U1} = xar_erl_expr_list(Args, Env, Stbl, nil),
    A0 = case (is_list(Avals) andalso Avals =/= []) of
        true -> al_car(Avals);
        false -> "nil"
    end,
    A1 = case ((is_list(Avals) andalso Avals =/= []) andalso al_pairp(al_cdr(Avals))) of
        true -> al_car(al_cdr(Avals));
        false -> "nil"
    end,
    {values, Bclean, _Aff} = xar_t21a_unwrap_base(al_at(Rec, 2), Stbl, xar_env_to_mod_ctx(Env)),
    case ((Kind =:= make) orelse (Kind =:= acc)) of
        true -> {values, A0, U1};
        false -> case (Kind =:= with) of
            true -> {values, A1, U1};
            false -> Bk = xar_t21a_base_kind(Bclean, Tpset, Stbl, 0),
            {values, case (Bk =:= int) of
    true -> ("is_integer(" ++ A0 ++ ")");
    false -> case (Bk =:= float) of
        true -> ("is_float(" ++ A0 ++ ")");
        false -> case (Bk =:= bool) of
            true -> ("is_boolean(" ++ A0 ++ ")");
            false -> case (Bk =:= str) of
                true -> ("is_list(" ++ A0 ++ ")");
                false -> "true"
            end
        end
    end
end, U1}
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

