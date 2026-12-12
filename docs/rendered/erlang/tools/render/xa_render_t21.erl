% [Alien pure view (erlang) | 31 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xar_t21_bor_head_p/1, xar_t21_bor_type_p/1, xar_t21_bor_base_head/1, xar_t21_bor_erase/1, xar_t21_bor_view/5, xar_t21_bor_view_cpp/4, xar_t21_py_bor_imports/1, xar_t21_bor_comment/3, xar_t21_prescan_borfns/3, xar_t21_rust_bor_slots/3, xar_t21_rust_bor_vars/2, xar_t21_rust_bor_let_vars/3, xar_t21_rust_bor_shadow/2, xar_t21_pat_binders/2, xar_t21_rust_is_bor_var_p/2, xar_t21_rust_bor_call_args/5]).

%% True for any `&`-prefixed borrow head (built-in or user type), excluding `&rest` and `&open`.
% -spec xar_t21_bor_head_p(string()) -> boolean().
xar_t21_bor_head_p(S) ->
    (is_list(S) andalso
        (al_len(S) > 1) andalso
        (al_at(S, 0) =:= 38) andalso
        (not (S =:= "&rest")) andalso
        (not (S =:= "&open"))).

%% True when a raw Alien type expression is a read-only borrow type (`&i64-vec`, `(&vec T)`, `&Buf`, ...).
% -spec xar_t21_bor_type_p(any()) -> boolean().
xar_t21_bor_type_p(Ty) ->
    case (is_atom(Ty) andalso (not (Ty =:= nil orelse Ty =:= []))) of
        true -> xar_t21_bor_head_p(string:lowercase(al_str(Ty)));
        false -> case ((is_list(Ty) andalso Ty =/= []) andalso is_atom(al_car(Ty)) andalso (not al_null(al_car(Ty)))) of
            true -> xar_t21_bor_head_p(string:lowercase(al_str(al_car(Ty))));
            false -> nil
        end
    end.

%% Lowercased base head name of a borrow type with its leading `&` removed (`(&vec i64)` -> `"vec"`).
% -spec xar_t21_bor_base_head(any()) -> string().
xar_t21_bor_base_head(Ty) ->
    S = string:lowercase(al_str(case (is_list(Ty) andalso Ty =/= []) of
    true -> al_car(Ty);
    false -> Ty
end)),
    case al_truthy(xar_t21_bor_head_p(S)) of
        true -> al_sub(S, 1, al_len(S));
        false -> S
    end.

%% Strip the leading `&` from a borrow type while preserving original symbol casing (`&Buf` -> `Buf`).
xar_t21_bor_erase(Ty) ->
    case (is_atom(Ty) andalso
        (not (Ty =:= nil orelse Ty =:= [])) andalso
        al_truthy(xar_t21_bor_head_p(string:lowercase(al_str(Ty))))) of
        true -> S = al_str(Ty),
        al_sym(al_sub(S, 1, al_len(S)));
        false -> case ((is_list(Ty) andalso Ty =/= []) andalso
            is_atom(al_car(Ty)) andalso
            (not al_null(al_car(Ty))) andalso
            al_truthy(xar_t21_bor_head_p(string:lowercase(al_str(al_car(Ty)))))) of
            true -> S_1 = al_str(al_car(Ty)),
            al_cons(al_sym(al_sub(S_1, 1, al_len(S_1))), al_cdr(Ty));
            false -> Ty
        end
    end.

%% Wrap a Python borrowed sequence type with `Annotated[..., N]` when a vector length annotation is present.
% local
% -spec xar_t21_py_sized(string(), integer(), string()) -> string().
xar_t21_py_sized(Base, Vlen, Slen) ->
    case (al_len(Slen) > 0) of
        true -> xar_t12_sym_len_str(Base, "", "", Slen, "py", true);
        false -> case (Vlen >= 0) of
            true -> ("Annotated[" ++ Base ++ ", " ++ al_str(Vlen) ++ "]");
            false -> Base
        end
    end.

%% Render a borrowed parameter type in Python (`Sequence[T]`, `Mapping[K, V]`, `Strbuf`, record/newtype).
% local
% -spec xar_t21_bor_view_py(any(), string(), any(), any(), any()) -> string().
xar_t21_bor_view_py(Ety, Head, Kw, Env, Stbl) ->
    StblSub = xar_stbl_rust_dyn(Stbl, "py"),
    case (Head =:= "vec") of
        true -> case (is_list(Ety) andalso Ety =/= []) of
            true ->
                Args = xar_strip_eff_type_args(al_cdr(Ety), "vec", Stbl, xar_env_to_mod_ctx(Env)),
                Elem = case (is_list(Args) andalso Args =/= []) of
                    true -> xar_render_type_in(al_car(Args), "py", Kw, Env, StblSub);
                    false -> "Any"
                end,
                Vlen = xar_vec_tail_len(Args),
                Slen = xar_t12_len_ident(xar_t12_vec_tail_len_sym(Args, Stbl, xar_eff_tpset(nil, Stbl)), Kw),
                xar_t21_py_sized(("Sequence[" ++ Elem ++ "]"), Vlen, Slen);
            false -> "Sequence[Any]"
        end;
        false -> case (Head =:= "map") of
            true -> case (is_list(Ety) andalso Ety =/= []) of
                true ->
                    Args_1 = xar_strip_eff_type_args(al_cdr(Ety), "map", Stbl, xar_env_to_mod_ctx(Env)),
                    Kt = case (is_list(Args_1) andalso Args_1 =/= []) of
                        true -> xar_render_type_in(al_car(Args_1), "py", Kw, Env, StblSub);
                        false -> "Any"
                    end,
                    Vt = case ((is_list(Args_1) andalso Args_1 =/= []) andalso al_pairp(al_cdr(Args_1))) of
                        true -> xar_render_type_in(al_car(al_cdr(Args_1)), "py", Kw, Env, StblSub);
                        false -> "Any"
                    end,
                    ("Mapping[" ++ Kt ++ ", " ++ Vt ++ "]");
                false -> "Mapping[Any, Any]"
            end;
            false -> case ((Head =:= "i64-vec") orelse
                (Head =:= "i32-vec") orelse
                (Head =:= "u8-vec") orelse
                (Head =:= "f64-vec") orelse
                (Head =:= "f32-vec")) of
                true -> Base = case ((Head =:= "f64-vec") orelse (Head =:= "f32-vec")) of
                    true -> "Sequence[float]";
                    false -> "Sequence[int]"
                end,
                Args_2 = case (is_list(Ety) andalso Ety =/= []) of
                    true -> al_cdr(Ety);
                    false -> nil
                end,
                Vlen_1 = case (is_list(Ety) andalso Ety =/= []) of
                    true -> xar_prim_vec_len(Args_2);
                    false -> -1
                end,
                Slen_1 = case (is_list(Ety) andalso Ety =/= []) of
                    true -> xar_t12_len_ident(xar_t12_prim_vec_len_sym(Args_2, Stbl, xar_eff_tpset(nil, Stbl)), Kw);
                    false -> ""
                end,
                xar_t21_py_sized(Base, Vlen_1, Slen_1);
                false -> xar_render_type_in(Ety, "py", Kw, Env, Stbl)
            end
        end
    end.

%% Append an optional length comment to a TypeScript borrowed packed-vector view.
% local
% -spec xar_t21_ts_sized(string(), any(), any(), any()) -> string().
xar_t21_ts_sized(Base, Ety, Kw, Stbl) ->
    case (not (is_list(Ety) andalso Ety =/= [])) of
        true -> Base;
        false ->
            Args = al_cdr(Ety),
            Vlen = xar_prim_vec_len(Args),
            Slen = xar_t12_len_ident(xar_t12_prim_vec_len_sym(Args, Stbl, xar_eff_tpset(nil, Stbl)), Kw),
            case (al_len(Slen) > 0) of
                true -> xar_t12_sym_len_str(Base, "", "", Slen, "ts", true);
                false -> case (Vlen >= 0) of
                    true -> (Base ++ xar_len_cmt(Vlen));
                    false -> Base
                end
            end
    end.

%% Render a borrowed parameter type in TypeScript (`readonly T[]`, `ReadonlyMap<K, V>`, `Readonly<...>`).
% local
% -spec xar_t21_bor_view_ts(any(), string(), any(), any(), any()) -> string().
xar_t21_bor_view_ts(Ety, Head, Kw, Env, Stbl) ->
    case ((Head =:= "vec") orelse (Head =:= "map")) of
        true -> xar_render_type_in(Ety, "ts", Kw, Env, Stbl);
        false -> case (Head =:= "i64-vec") of
            true -> xar_t21_ts_sized("readonly bigint[]", Ety, Kw, Stbl);
            false -> case (Head =:= "u8-vec") of
                true -> xar_t21_ts_sized("Readonly<Uint8Array>", Ety, Kw, Stbl);
                false -> case (Head =:= "i32-vec") of
                    true -> xar_t21_ts_sized("Readonly<Int32Array>", Ety, Kw, Stbl);
                    false -> case (Head =:= "f64-vec") of
                        true -> xar_t21_ts_sized("Readonly<Float64Array>", Ety, Kw, Stbl);
                        false -> case (Head =:= "f32-vec") of
                            true -> xar_t21_ts_sized("Readonly<Float32Array>", Ety, Kw, Stbl);
                            false -> case (Head =:= "record") of
                                true -> R = xar_render_type_in(Ety, "ts", Kw, Env, Stbl),
                                case ((al_len(R) >= 12) andalso (al_sub(R, 0, 12) =:= "ReadonlyMap<")) of
                                    true -> R;
                                    false -> ("Readonly<" ++ R ++ ">")
                                end;
                                false -> ("Readonly<" ++ xar_render_type_in(Ety, "ts", Kw, Env, Stbl) ++ ">")
                            end
                        end
                    end
                end
            end
        end
    end.

%% Render a borrowed parameter type in Rust (`&[T]`, `&HashMap<K, V>`, `&HashMap<Val, Val>`, `&Strbuf`, `&Buf`).
% local
% -spec xar_t21_bor_view_rust(any(), string(), any(), any(), any()) -> string().
xar_t21_bor_view_rust(Ety, Head, Kw, Env, Stbl) ->
    StblSub = xar_stbl_rust_dyn(Stbl, "rust"),
    case (Head =:= "vec") of
        true -> case (is_list(Ety) andalso Ety =/= []) of
            true ->
                Args = xar_strip_eff_type_args(al_cdr(Ety), "vec", Stbl, xar_env_to_mod_ctx(Env)),
                Elem = case (is_list(Args) andalso Args =/= []) of
                    true -> xar_render_type_in(al_car(Args), "rust", Kw, Env, StblSub);
                    false -> "Val"
                end,
                ("&[" ++ Elem ++ "]");
            false -> "&[Val]"
        end;
        false -> case (Head =:= "i64-vec") of
            true -> "&[i64]";
            false -> case (Head =:= "u8-vec") of
                true -> "&[u8]";
                false -> case (Head =:= "i32-vec") of
                    true -> "&[i32]";
                    false -> case (Head =:= "f64-vec") of
                        true -> "&[f64]";
                        false -> case (Head =:= "f32-vec") of
                            true -> "&[f32]";
                            false -> ("&" ++ xar_render_type_in(Ety, "rust", Kw, Env, Stbl))
                        end
                    end
                end
            end
        end
    end.

%% Render a parameter type for shared targets (`py`, `js`, `ts`, `rust`), applying idiomatic borrow views for `&T`.
% -spec xar_t21_bor_view(any(), string(), any(), any(), any()) -> string().
xar_t21_bor_view(Ty, Lang, Kw, Env, Stbl) ->
    case (not al_truthy(xar_t21_bor_type_p(Ty))) of
        true -> xar_render_type_in(Ty, Lang, Kw, Env, Stbl);
        false ->
            Ety = xar_t21_bor_erase(Ty),
            Head = xar_t21_bor_base_head(Ty),
            case (Lang =:= "py") of
                true -> xar_t21_bor_view_py(Ety, Head, Kw, Env, Stbl);
                false -> case (Lang =:= "ts") of
                    true -> xar_t21_bor_view_ts(Ety, Head, Kw, Env, Stbl);
                    false -> case (Lang =:= "rust") of
                        true -> xar_t21_bor_view_rust(Ety, Head, Kw, Env, Stbl);
                        false -> xar_render_type_in(Ety, Lang, Kw, Env, Stbl)
                    end
                end
            end
    end.

%% Index of the first ` /* ` comment outside every `<...>` and `(...)` of rendered C++ type `b` (the trailing record
%% or length note that must follow the `&`), or -1. Element comments such as `std::vector<AlMap /* record */>` stay put.
% local
% -spec xar_t21_cpp_top_cmt(string(), integer(), integer()) -> integer().
xar_t21_cpp_top_cmt(B, I, Depth) ->
    case (al_wrap((I + 1)) >= al_len(B)) of
        true -> -1;
        false -> case ((al_at(B, I) =:= 47) andalso (al_at(B, al_wrap((I + 1))) =:= 42)) of
            true -> case (Depth =:= 0) of
                true ->
                    case ((I > 0) andalso (al_at(B, al_wrap((I - 1))) =:= 32)) of
                        true -> al_wrap((I - 1));
                        false -> I
                    end;
                false ->
                    E = string_find(B, "*/", al_wrap((I + 2))),
                    case (E < 0) of
                        true -> -1;
                        false -> xar_t21_cpp_top_cmt(B, al_wrap((E + 2)), Depth)
                    end
            end;
            false -> case ((al_at(B, I) =:= 60) orelse (al_at(B, I) =:= 40)) of
                true -> xar_t21_cpp_top_cmt(B, al_wrap((I + 1)), al_wrap((Depth + 1)));
                false -> case (((al_at(B, I) =:= 62) andalso (not ((I > 0) andalso (al_at(B, al_wrap((I - 1))) =:= 45)))) orelse
                    (al_at(B, I) =:= 41)) of
                    true -> xar_t21_cpp_top_cmt(B, al_wrap((I + 1)), al_wrap((Depth - 1)));
                    false -> xar_t21_cpp_top_cmt(B, al_wrap((I + 1)), Depth)
                end
            end
        end
    end.

%% Render a borrowed C++20 parameter type as `const T&`, keeping a trailing top-level block comment outside `&`.
% -spec xar_t21_bor_view_cpp(any(), any(), any(), any()) -> string().
xar_t21_bor_view_cpp(Ty, Kw, Env, Stbl) ->
    B = xar_cpp_render_type(xar_t21_bor_erase(Ty), Kw, Env, Stbl),
    Cpos = xar_t21_cpp_top_cmt(B, 0, 0),
    case (Cpos >= 0) of
        true -> ("const " ++ al_sub(B, 0, Cpos) ++ "&" ++ al_sub(B, Cpos, al_len(B)));
        false -> ("const " ++ B ++ "&")
    end.

%% Emit Python `from collections.abc import ...` line when rendered output uses `Sequence[` or `Mapping[`.
% -spec xar_t21_py_bor_imports(string()) -> string().
xar_t21_py_bor_imports(Body) ->
    HasSeq = xar_str_contains_p(Body, "Sequence["),
    HasMap = xar_str_contains_p(Body, "Mapping["),
    case (al_truthy(HasSeq) andalso al_truthy(HasMap)) of
        true -> "from collections.abc import Mapping, Sequence\n";
        false -> case al_truthy(HasSeq) of
            true -> "from collections.abc import Sequence\n";
            false -> case al_truthy(HasMap) of
                true -> "from collections.abc import Mapping\n";
                false -> ""
            end
        end
    end.

%% Collect `"name: &type"` labels for every borrowed parameter of a `def` parameter list.
% local
xar_t21_bor_param_notes(Params, Pnames, Acc) ->
    case ((not (is_list(Params) andalso Params =/= [])) orelse
        (not (is_list(Pnames) andalso Pnames =/= []))) of
        true -> lists:reverse(Acc);
        false -> case (is_atom(al_car(Params)) andalso (string:lowercase(al_str(al_car(Params))) =:= "&rest")) of
            true -> xar_t21_bor_param_notes(al_cdr(Params), Pnames, Acc);
            false -> {values, _Sym, HasTy, Ty, _Hp, _Pr} = xar_split_typed_param(al_car(Params)),
            xar_t21_bor_param_notes(
                al_cdr(Params),
                al_cdr(Pnames),
                case (al_truthy(HasTy) andalso al_truthy(xar_t21_bor_type_p(Ty))) of
                    true -> al_cons((al_car(Pnames) ++ ": " ++ format_sexp(Ty)), Acc);
                    false -> Acc
                end
            )
        end
    end.

%% Build one comment line naming borrowed parameters for Go (`// &borrow: ...`) or Erlang (`% &borrow: ...`), or `""`.
% -spec xar_t21_bor_comment(any(), any(), string()) -> string().
xar_t21_bor_comment(Params, Pnames, Pfx) ->
    Notes = xar_t21_bor_param_notes(Params, Pnames, nil),
    case (Notes =:= nil orelse Notes =:= []) of
        true -> "";
        false -> (Pfx ++ xar_sanitize_comment(string_join(Notes, ", "), nil) ++ "\n")
    end.

%% Build the per-parameter boolean list indicating which parameter positions of a `def` are `&` borrows.
% local
xar_t21_param_bor_flags(Ps, Acc) ->
    case (not (is_list(Ps) andalso Ps =/= [])) of
        true -> lists:reverse(Acc);
        false -> case (is_atom(al_car(Ps)) andalso (string:lowercase(al_str(al_car(Ps))) =:= "&rest")) of
            true -> xar_t21_param_bor_flags(al_cdr(Ps), Acc);
            false -> {values, _Sym, HasTy, Ty, _Hp, _Pr} = xar_split_typed_param(al_car(Ps)),
            xar_t21_param_bor_flags(
                al_cdr(Ps),
                al_cons(case al_truthy(HasTy) of true -> xar_t21_bor_type_p(Ty); false -> nil end, Acc)
            )
        end
    end.

%% True when any entry in boolean list `xs` is non-nil.
% local
% -spec xar_t21_any_true_p(any()) -> boolean().
xar_t21_any_true_p(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case al_truthy(al_car(Xs)) of
            true -> true;
            false -> xar_t21_any_true_p(al_cdr(Xs))
        end
    end.

%% Prescan all top-level and module definitions to record `__borfn_<key>` borrow-slot flags in `stbl`.
xar_t21_prescan_borfns(Forms, Stbl, ModPfx) ->
    case (not (is_list(Forms) andalso Forms =/= [])) of
        true -> Stbl;
        false ->
            F = al_car(Forms),
            Rem = al_cdr(Forms),
            case (not ((is_list(F) andalso F =/= []) andalso is_atom(al_car(F)))) of
                true -> xar_t21_prescan_borfns(Rem, Stbl, ModPfx);
                false ->
                    Hn = string:lowercase(al_str(al_car(F))),
                    Flen = xar_proper_list_len(F),
                    case ((Hn =:= "module") andalso (Flen >= 2) andalso is_atom(al_car(al_cdr(F)))) of
                        true -> xar_t21_prescan_borfns(
                            Rem,
                            xar_t21_prescan_borfns(al_cdr(al_cdr(F)), Stbl, string:lowercase(al_str(al_car(al_cdr(F))))),
                            ModPfx
                        );
                        false -> case ((Flen >= 3) andalso
                            ((Hn =:= "def") orelse (Hn =:= "defun") orelse (Hn =:= "def-") orelse (Hn =:= "defun-local")) andalso
                            al_truthy(xar_fn_hdr_p(al_car(al_cdr(F)))) andalso
                            al_pairp(al_car(al_cdr(al_cdr(F))))) of
                            true -> {values, _Fsym, Fraw, _Tps} = xar_split_fn_hdr(al_car(al_cdr(F))),
                            Flags = xar_t21_param_bor_flags(al_car(al_cdr(al_cdr(F))), nil),
                            Low = string:lowercase(Fraw),
                            Key = case (ModPfx =:= nil orelse ModPfx =:= []) of
                                true -> Low;
                                false -> (ModPfx ++ "/" ++ Low)
                            end,
                            xar_t21_prescan_borfns(
                                Rem,
                                case al_truthy(xar_t21_any_true_p(Flags)) of
                                    true -> al_put(Stbl, ("__borfn_" ++ Key), Flags);
                                    false -> Stbl
                                end,
                                ModPfx
                            );
                            false -> xar_t21_prescan_borfns(Rem, Stbl, ModPfx)
                        end
                    end
            end
    end.

%% Resolve the `__borfn_<key>` borrow-slot list for callee `raw` in `env`/`stbl`, or `nil` if none or locally shadowed.
% -spec xar_t21_rust_bor_slots(string(), any(), any()) -> any().
xar_t21_rust_bor_slots(Raw, Env, Stbl) ->
    case ((Stbl =:= nil orelse Stbl =:= []) orelse
        (not is_list(Raw)) orelse
        ((not (Env =:= nil orelse Env =:= [])) andalso
            al_truthy(begin
                U = xar_env_used(Env),
                ((not (U =:= nil orelse U =:= [])) andalso maps:is_key(("__xar_loc_" ++ Raw), U))
            end))) of
        true -> nil;
        false ->
            Low = string:lowercase(Raw),
            Sl = xar_last_slash_loop(Low, 0, al_len(Low), -1),
            case (Sl > 0) of
                true ->
                    Pfx = al_sub(Low, 0, Sl),
                    Mem = al_sub(Low, al_wrap((Sl + 1)), al_len(Low)),
                    Al = case (Env =:= nil orelse Env =:= []) of
                        true -> nil;
                        false -> xar_env_aliases(Env)
                    end,
                    Tm = case (Al =:= nil orelse Al =:= []) of
                        true -> Pfx;
                        false -> al_map_get_or(Al, Pfx, Pfx)
                    end,
                    case maps:get(("__borfn_" ++ Tm ++ "/" ++ Mem), Stbl, nil) of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            maps:get(("__borfn_" ++ Low), Stbl, nil)
                    end;
                false ->
                    Cm = case (Env =:= nil orelse Env =:= []) of
                        true -> nil;
                        false -> xar_env_curmod(Env)
                    end,
                    Hcm = case (Cm =:= nil orelse Cm =:= []) of
                        true -> nil;
                        false -> maps:get(("__borfn_" ++ Cm ++ "/" ++ Low), Stbl, nil)
                    end,
                    case (not (Hcm =:= nil orelse Hcm =:= [])) of
                        true -> Hcm;
                        false ->
                            Uq = case (Env =:= nil orelse Env =:= []) of
                                true -> nil;
                                false -> xar_env_unqual(Env)
                            end,
                            Tm_1 = case (Uq =:= nil orelse Uq =:= []) of
                                true -> nil;
                                false -> maps:get(Low, Uq, nil)
                            end,
                            Huq = case (Tm_1 =:= nil orelse Tm_1 =:= []) of
                                true -> nil;
                                false -> maps:get(("__borfn_" ++ Tm_1 ++ "/" ++ Low), Stbl, nil)
                            end,
                            case (not (Huq =:= nil orelse Huq =:= [])) of
                                true -> Huq;
                                false -> maps:get(("__borfn_" ++ Low), Stbl, nil)
                            end
                    end
            end
    end.

%% Build the initial `__cur_bor_vars` map (`low-name -> base-head`) from a Rust function's parameters.
% local
xar_t21_bor_vars_loop(Ps, Acc) ->
    case (not (is_list(Ps) andalso Ps =/= [])) of
        true -> Acc;
        false -> case (is_atom(al_car(Ps)) andalso (string:lowercase(al_str(al_car(Ps))) =:= "&rest")) of
            true -> xar_t21_bor_vars_loop(al_cdr(Ps), Acc);
            false -> {values, Sym, HasTy, Ty, _Hp, _Pr} = xar_split_typed_param(al_car(Ps)),
            Nm = string:lowercase(al_str(Sym)),
            xar_t21_bor_vars_loop(
                al_cdr(Ps),
                case (al_truthy(HasTy) andalso al_truthy(xar_t21_bor_type_p(Ty))) of
                    true -> al_put(Acc, Nm, xar_t21_bor_base_head(Ty));
                    false -> Acc
                end
            )
        end
    end.

%% Attach `__cur_bor_vars` to `stbl` for a Rust function body (clearing any enclosing borrow-var map).
xar_t21_rust_bor_vars(Params, Stbl) ->
    Bm = xar_t21_bor_vars_loop(Params, #{}),
    al_put(case (Stbl =:= nil orelse Stbl =:= []) of
    true -> #{};
    false -> Stbl
end, "__cur_bor_vars", Bm).

%% Update `__cur_bor_vars` across a Rust `let` or `par-let` binding list (propagating borrow aliases, clearing shadows).
% local
xar_t21_bor_let_loop(Bnds, OuterBm, Acc) ->
    case (not (is_list(Bnds) andalso Bnds =/= [])) of
        true -> Acc;
        false ->
            B = al_car(Bnds),
            Lhs = case (is_list(B) andalso B =/= []) of
                true -> al_car(B);
                false -> B
            end,
            Rhs = case ((is_list(B) andalso B =/= []) andalso al_pairp(al_cdr(B))) of
                true -> al_car(al_cdr(B));
                false -> nil
            end,
            {values, Sym, _Ht, _Ty} = xar_split_let_lhs(Lhs),
            Nm = string:lowercase(al_str(Sym)),
            Rtag = case (is_atom(Rhs) andalso (not (Rhs =:= nil orelse Rhs =:= []))) of
                true -> maps:get(string:lowercase(al_str(Rhs)), OuterBm, nil);
                false -> nil
            end,
            xar_t21_bor_let_loop(
                al_cdr(Bnds),
                OuterBm,
                case is_list(Rtag) of
                    true -> al_put(Acc, Nm, Rtag);
                    false -> maps:remove(Nm, Acc)
                end
            )
    end.

%% Update `__cur_bor_vars` sequentially across a Rust `let*` binding list.
% local
xar_t21_bor_letstar_loop(Bnds, Bm) ->
    case (not (is_list(Bnds) andalso Bnds =/= [])) of
        true -> Bm;
        false ->
            B = al_car(Bnds),
            Lhs = case (is_list(B) andalso B =/= []) of
                true -> al_car(B);
                false -> B
            end,
            Rhs = case ((is_list(B) andalso B =/= []) andalso al_pairp(al_cdr(B))) of
                true -> al_car(al_cdr(B));
                false -> nil
            end,
            {values, Sym, _Ht, _Ty} = xar_split_let_lhs(Lhs),
            Nm = string:lowercase(al_str(Sym)),
            Rtag = case (is_atom(Rhs) andalso (not (Rhs =:= nil orelse Rhs =:= []))) of
                true -> maps:get(string:lowercase(al_str(Rhs)), Bm, nil);
                false -> nil
            end,
            xar_t21_bor_letstar_loop(
                al_cdr(Bnds),
                case is_list(Rtag) of
                    true -> al_put(Bm, Nm, Rtag);
                    false -> maps:remove(Nm, Bm)
                end
            )
    end.

%% Propagate or shadow `__cur_bor_vars` in `stbl` for Rust `let` / `par-let` / `let*` scopes.
% -spec xar_t21_rust_bor_let_vars(any(), any(), boolean()) -> any().
xar_t21_rust_bor_let_vars(Stbl, Bnds, IsStar) ->
    case ((Stbl =:= nil orelse Stbl =:= []) orelse (not maps:is_key("__cur_bor_vars", Stbl))) of
        true -> Stbl;
        false ->
            Bm = maps:get("__cur_bor_vars", Stbl, nil),
            case ((Bm =:= nil orelse Bm =:= []) orelse (al_len(Bm) =:= 0)) of
                true -> Stbl;
                false ->
                    al_put(Stbl, "__cur_bor_vars", case al_truthy(IsStar) of
    true -> xar_t21_bor_letstar_loop(Bnds, Bm);
    false -> xar_t21_bor_let_loop(Bnds, Bm, Bm)
end)
            end
    end.

%% Clear shadowed parameter names from `__cur_bor_vars` inside a Rust `lambda` or `mv-let`.
% local
xar_t21_bor_del_params(Ps, Bm) ->
    case (not (is_list(Ps) andalso Ps =/= [])) of
        true -> Bm;
        false -> case (is_atom(al_car(Ps)) andalso (string:lowercase(al_str(al_car(Ps))) =:= "&rest")) of
            true -> xar_t21_bor_del_params(al_cdr(Ps), Bm);
            false -> {values, Sym, _Ht, _Ty} = xar_split_typed_item(al_car(Ps)),
            xar_t21_bor_del_params(al_cdr(Ps), maps:remove(string:lowercase(al_str(Sym)), Bm))
        end
    end.

%% Remove shadowed binder names from `__cur_bor_vars` in `stbl`.
xar_t21_rust_bor_shadow(Stbl, Ps) ->
    case ((Stbl =:= nil orelse Stbl =:= []) orelse (not maps:is_key("__cur_bor_vars", Stbl))) of
        true -> Stbl;
        false ->
            Bm = maps:get("__cur_bor_vars", Stbl, nil),
            case ((Bm =:= nil orelse Bm =:= []) orelse (al_len(Bm) =:= 0)) of
                true -> Stbl;
                false -> al_put(Stbl, "__cur_bor_vars", xar_t21_bor_del_params(Ps, Bm))
            end
    end.

%% Collect binder variable symbols from a list of match sub-patterns.
% local
xar_t21_pat_binders_list(Ps, Acc) ->
    case (not (is_list(Ps) andalso Ps =/= [])) of
        true -> Acc;
        false -> xar_t21_pat_binders_list(al_cdr(Ps), xar_t21_pat_binders(al_car(Ps), Acc))
    end.

%% Collect binder variable symbols from `(record ...)` pattern fields (supporting `:k`, `(:k)`, `(:k pat)`, and `:opt`).
% local
xar_t21_pat_rec_binders(Fs, Acc) ->
    case (not (is_list(Fs) andalso Fs =/= [])) of
        true -> Acc;
        false ->
            F = al_car(Fs),
            xar_t21_pat_rec_binders(
                al_cdr(Fs),
                case (F =:= '&open') of
                    true -> Acc;
                    false -> case (is_atom(F) andalso (al_len(al_str(F)) > 1) andalso (al_at(al_str(F), 0) =:= 58)) of
                        true -> al_cons(al_sym(al_sub(al_str(F), 1, al_len(al_str(F)))), Acc);
                        false -> case (is_list(F) andalso F =/= []) of
                            true -> N = xar_proper_list_len(F),
                            K = al_car(F),
                            Ks = case is_atom(K) of
                                true -> al_str(K);
                                false -> ""
                            end,
                            Opt = (al_pairp(al_cdr(F)) andalso (al_car(al_cdr(F)) =:= ':opt')),
                            case ((N =:= 1) andalso (al_len(Ks) > 1) andalso (al_at(Ks, 0) =:= 58)) of
                                true -> al_cons(al_sym(al_sub(Ks, 1, al_len(Ks))), Acc);
                                false -> case (al_truthy(Opt) andalso al_pairp(al_cdr(al_cdr(F)))) of
                                    true -> xar_t21_pat_binders(al_nth(2, F), Acc);
                                    false -> case ((not al_truthy(Opt)) andalso al_pairp(al_cdr(F))) of
                                        true -> xar_t21_pat_binders(al_car(al_cdr(F)), Acc);
                                        false -> Acc
                                    end
                                end
                            end;
                            false -> Acc
                        end
                    end
                end
            )
    end.

%% Collect all binder variable symbols introduced by a `match`/`recv-match` pattern so shadowed Rust borrows are cleared.
xar_t21_pat_binders(Pat, Acc) ->
    case ((Pat =:= nil orelse Pat =:= []) orelse
        (Pat =:= true) orelse
        is_number(Pat) orelse
        is_list(Pat)) of
        true -> Acc;
        false -> case is_atom(Pat) of
            true -> S = al_str(Pat),
            case ((S =:= "_") orelse
                (S =:= "else") orelse
                (S =:= "nil") orelse
                (S =:= "t") orelse
                ((al_len(S) > 0) andalso (al_at(S, 0) =:= 58))) of
                true -> Acc;
                false -> al_cons(Pat, Acc)
            end;
            false -> case ((is_list(Pat) andalso Pat =/= []) andalso is_atom(al_car(Pat))) of
                true -> Hn = string:lowercase(al_str(al_car(Pat))),
                Args = al_cdr(Pat),
                case ((Hn =:= "quote") orelse (Hn =:= "quasiquote")) of
                    true -> Acc;
                    false -> case (Hn =:= ":") of
                        true -> case (is_list(Args) andalso Args =/= []) of
                            true -> xar_t21_pat_binders(al_car(Args), Acc);
                            false -> Acc
                        end;
                        false -> case (Hn =:= "record") of
                            true -> xar_t21_pat_rec_binders(Args, Acc);
                            false -> xar_t21_pat_binders_list(Args, Acc)
                        end
                    end
                end;
                false -> case (is_list(Pat) andalso Pat =/= []) of
                    true -> xar_t21_pat_binders_list(Pat, Acc);
                    false -> Acc
                end
            end
        end
    end.

%% True when raw expression `arg` is a borrowed variable in the current Rust function (`__cur_bor_vars`).
% -spec xar_t21_rust_is_bor_var_p(any(), any()) -> boolean().
xar_t21_rust_is_bor_var_p(Arg, Stbl) ->
    case is_atom(Arg) of
        true ->
            case (not (Arg =:= nil orelse Arg =:= [])) of
                true ->
                    case (not (Stbl =:= nil orelse Stbl =:= [])) of
                        true ->
                            begin
                                Bm = maps:get("__cur_bor_vars", Stbl, nil),
                                ((not (Bm =:= nil orelse Bm =:= [])) andalso
                                    is_list(maps:get(string:lowercase(al_str(Arg)), Bm, nil)))
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Wrap Rust call arguments in `&arg` for `&` borrow slots, leaving re-lent borrowed variables bare.
xar_t21_rust_bor_call_args(RawArgs, Vals, Slots, Stbl, Acc) ->
    case (Vals =:= nil orelse Vals =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Raw = case (is_list(RawArgs) andalso RawArgs =/= []) of
                true -> al_car(RawArgs);
                false -> nil
            end,
            V = al_car(Vals),
            IsBor = case (is_list(Slots) andalso Slots =/= []) of true -> al_car(Slots); false -> nil end,
            Nv = case (al_truthy(IsBor) andalso (not al_truthy(xar_t21_rust_is_bor_var_p(Raw, Stbl)))) of
                true -> ("&" ++ xar_wrap_recv(V));
                false -> V
            end,
            xar_t21_rust_bor_call_args(
                case (is_list(RawArgs) andalso RawArgs =/= []) of
                    true -> al_cdr(RawArgs);
                    false -> nil
                end,
                al_cdr(Vals),
                case (is_list(Slots) andalso Slots =/= []) of
                    true -> al_cdr(Slots);
                    false -> nil
                end,
                Stbl,
                al_cons(Nv, Acc)
            )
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

al_sym(S) when is_list(S) -> list_to_atom(S);
al_sym(A) when is_atom(A) -> A.

al_pairp([_ | _]) -> true;
al_pairp(_) -> false.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

