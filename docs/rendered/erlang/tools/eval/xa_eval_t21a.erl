% [Alien pure view (erlang) | 75 fns, 0 structs | 1 effectful]
-module(alien_mod).
-export([xae_t21a_ntbase_tag/0, xae_t21a_ntbase_p/1, xae_t21a_carrier_r2_p/1, xae_t21a_carrier_args_p/1, xae_t21a_carrier_p/1, xae_t21a_unwrap_carrier_r2/1, xae_t21a_prescan_carrier/4, xae_t21a_desugar_forms/1, xae_t21a_finalize_prescan/2, xae_t21a_sym_amp_p/1, xae_t21a_qual_nt_head_p/2, xae_t21a_erased_name/2, xae_t21a_validate_qual_sym/4, xae_t21a_validate_qual_app/7, xae_t21a_mod_rw_qual_sym/3, xae_t21a_extract_bind_lhs/2, xae_t21a_bang_nt_ok_p/2, xae_t21a_qual_nt_ok_p/3, xae_t21a_is_newtype_p/2, xae_t21a_type_pat_test/3, xae_t21a_eval_nt_ok_p/4, xae_t21a_eval_newtype/2, xae_t21a_chk_helper_redefs/2, xae_t21a_chk_extern_name/2]).

%% Unforgeable marker function tagging the base type of a desugared newtype carrier `(struct Hdr (field (<tag> Base)))`.
xae_t21a_ntbase_tag() ->
    nil.

%% True when `x` is a carrier base wrapper `(<xae-t21a-ntbase-tag> Base)`.
% -spec xae_t21a_ntbase_p(any()) -> boolean().
xae_t21a_ntbase_p(X) ->
    ((is_list(X) andalso X =/= []) andalso
        (al_car(X) =:= fun xae_t21a_ntbase_tag/0) andalso
        al_pairp(al_cdr(X)) andalso
        al_null(al_cdr(al_cdr(X)))).

%% True when a struct field-spec list `r2` is a single newtype carrier field `((field (<tag> Base)))`.
% -spec xae_t21a_carrier_r2_p(any()) -> boolean().
xae_t21a_carrier_r2_p(R2) ->
    case (is_list(R2) andalso R2 =/= []) of
        true ->
            case al_null(al_cdr(R2)) of
                true ->
                    begin
                        F0 = al_car(R2),
                        case (is_list(F0) andalso F0 =/= []) of
                            true ->
                                case is_atom(al_car(F0)) of
                                    true ->
                                        case (not al_null(al_car(F0))) of
                                            true ->
                                                case al_pairp(al_cdr(F0)) of
                                                    true ->
                                                        case al_null(al_cdr(al_cdr(F0))) of
                                                            true ->
                                                                xae_t21a_ntbase_p(al_car(al_cdr(F0)));
                                                            false -> nil
                                                        end;
                                                    false -> nil
                                                end;
                                            false -> nil
                                        end;
                                    false -> nil
                                end;
                            false -> nil
                        end
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% True when `args` of a `(struct ...)` form is a desugared newtype carrier `(Hdr (field (<tag> Base)))`.
% -spec xae_t21a_carrier_args_p(any()) -> boolean().
xae_t21a_carrier_args_p(Args) ->
    case (is_list(Args) andalso Args =/= []) of
        true ->
            xae_t21a_carrier_r2_p(al_cdr(Args));
        false -> nil
    end.

%% True when top-level form `f` is a desugared newtype carrier `(struct Hdr (field (<tag> Base)))`.
% -spec xae_t21a_carrier_p(any()) -> boolean().
xae_t21a_carrier_p(F) ->
    case (is_list(F) andalso F =/= []) of
        true ->
            case is_atom(al_car(F)) of
                true ->
                    case (not al_null(al_car(F))) of
                        true ->
                            case (string:lowercase(al_str(al_car(F))) =:= "struct") of
                                true ->
                                    xae_t21a_carrier_args_p(al_cdr(F));
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Unwrap a carrier field list `((field (<tag> Base)))` to `((field Base))` for generic struct field readers.
xae_t21a_unwrap_carrier_r2(R2) ->
    F0 = al_car(R2),
    [[al_car(F0), al_car(al_cdr(al_car(al_cdr(F0))))]].

%% Record newtype base metadata into `smap` during type prescanning when `f` is a desugared newtype carrier.
% -spec xae_t21a_prescan_carrier(any(), string(), any(), any()) -> any().
xae_t21a_prescan_carrier(F, Nm, Tps, Smap) ->
    case (not al_truthy(xae_t21a_carrier_p(F))) of
        true -> Smap;
        false ->
            F0 = al_nth(2, F),
            Field = al_car(F0),
            Base = al_car(al_cdr(al_car(al_cdr(F0)))),
            Prev = al_map_get_or(Smap, '__nt_names', nil),
            al_put(al_put(Smap, al_sym(("__nt_base:" ++ Nm)), al_vec([Tps, Base, Field])), '__nt_names', al_cons(Nm, Prev))
    end.

%% Rejects non-symbols, booleans, keywords, `!`-prefixed names, reader forms, and internal prefixes.
% local
% -spec xae_t21a_valid_sym_p(any()) -> boolean().
xae_t21a_valid_sym_p(S) ->
    case (al_null(is_atom(S)) orelse (S =:= nil orelse S =:= []) orelse (S =:= true)) of
        true -> nil;
        false ->
            Low = string:lowercase(al_str(S)),
            N = al_len(Low),
            case (N =:= 0) of
                true -> nil;
                false -> case ((Low =:= "nil") orelse (Low =:= "t")) of
                    true -> nil;
                    false -> case ((al_at(Low, 0) =:= 58) orelse (al_at(Low, 0) =:= 33)) of
                        true -> nil;
                        false -> case ((Low =:= "&rest") orelse
                            (Low =:= "quote") orelse
                            (Low =:= "quasiquote") orelse
                            (Low =:= "unquote") orelse
                            (Low =:= "unquote-splicing")) of
                            true -> nil;
                            false -> case (al_truthy(xae_str_pfx_p(Low, "__xa_")) orelse
                                al_truthy(xae_str_pfx_p(Low, "__xam_")) orelse
                                al_truthy(xae_str_pfx_p(Low, "xa-std-"))) of
                                true -> nil;
                                false -> true
                            end
                        end
                    end
                end
            end
    end.

%% Restricts `xae-t21a-valid-sym-p` to unqualified local binder names (no `/`).
% local
% -spec xae_t21a_valid_binder_p(any()) -> boolean().
xae_t21a_valid_binder_p(S) ->
    case al_truthy(xae_t21a_valid_sym_p(S)) of
        true ->
            (string_find(al_str(S), "/", 0) < 0);
        false -> nil
    end.

%% Legal user type or type-parameter identifier: excludes builtins, `_`, and declaration keywords.
% local
% -spec xae_t21a_valid_type_ident_p(any()) -> boolean().
xae_t21a_valid_type_ident_p(S) ->
    case al_truthy(xae_t21a_valid_binder_p(S)) of
        true ->
            begin
                Low = string:lowercase(al_str(S)),
                ((string_find(Low, "|", 0) >= 0) orelse
                    (string_find(
                        "|any|t|nil|_|?|or|tuple|future|i64|int|num|number|fixnum|f64|float|bool|boolean|str|string|sym|symbol|slice|strbuf|f64-vec|i64-vec|f32-vec|i32-vec|u8-vec|vec|vector|pvec|map|pid|pair|list|fn|function|values|struct|defstruct|data|type|newtype|trait|impl|record|dyn|pack-dyn|module|import|export|",
                        ("|" ++ Low ++ "|"),
                        0
                    ) < 0))
            end;
        false -> nil
    end.

%% Legal `!e` effect parameter in a newtype header (excludes capabilities, `!pure`, `!unique`, and FBIP bases).
% local
% -spec xae_t21a_valid_eff_param_p(any()) -> boolean().
xae_t21a_valid_eff_param_p(S) ->
    case is_atom(S) of
        true ->
            case (not (S =:= nil orelse S =:= [])) of
                true ->
                    case (not (S =:= true)) of
                        true ->
                            begin
                                Low = string:lowercase(al_str(S)),
                                N = al_len(Low),
                                case (N > 1) of
                                    true ->
                                        case (al_at(Low, 0) =:= 33) of
                                            true ->
                                                case (string_find(Low, "/", 0) < 0) of
                                                    true ->
                                                        begin
                                                            Tail = al_sub(Low, 1, N),
                                                            case (not (Tail =:= "pure")) of
                                                                true ->
                                                                    case (not (Tail =:= "unique")) of
                                                                        true ->
                                                                            case (not al_truthy(xae_cap_name_valid_p(Tail))) of
                                                                                true ->
                                                                                    case (not al_truthy(xae_type_fbip_base_p(Tail))) of
                                                                                        true ->
                                                                                            case (not (Tail =:= "record")) of
                                                                                                true ->
                                                                                                    case (not (Tail =:= "strbuf")) of
                                                                                                        true ->
                                                                                                            xae_t21a_valid_binder_p(al_sym(Tail));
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
                                                            end
                                                        end;
                                                    false -> nil
                                                end;
                                            false -> nil
                                        end;
                                    false -> nil
                                end
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Legal base-type symbol: plain or qualified non-reserved symbols, or `!`-prefixed valid symbols (rejecting `!nil`, `!123`).
% local
% -spec xae_t21a_valid_type_sym_p(any()) -> boolean().
xae_t21a_valid_type_sym_p(S) ->
    case is_atom(S) of
        true ->
            case (not (S =:= nil orelse S =:= [])) of
                true ->
                    case (not (S =:= true)) of
                        true ->
                            begin
                                Low = string:lowercase(al_str(S)),
                                N = al_len(Low),
                                case (N > 0) of
                                    true ->
                                        case (not (Low =:= "_")) of
                                            true ->
                                                case (not (al_at(Low, 0) =:= 47)) of
                                                    true ->
                                                        case (not (al_at(Low, al_wrap((N - 1))) =:= 47)) of
                                                            true ->
                                                                case (al_at(Low, 0) =:= 33) of
                                                                    true ->
                                                                        case (N > 1) of
                                                                            true ->
                                                                                begin
                                                                                    Base = al_sub(Low, 1, N),
                                                                                    P = al_try_parse_lisp(Base),
                                                                                    case (not (Base =:= "_")) of
                                                                                        true ->
                                                                                            case (not (al_at(Base, 0) =:= 47)) of
                                                                                                true ->
                                                                                                    case (al_at(P, 0) =:= ok) of
                                                                                                        true ->
                                                                                                            case (al_at(P, 1) =:= [al_sym(Base)]) of
                                                                                                                true ->
                                                                                                                    xae_t21a_valid_sym_p(al_sym(Base));
                                                                                                                false -> nil
                                                                                                            end;
                                                                                                        false -> nil
                                                                                                    end;
                                                                                                false -> nil
                                                                                            end;
                                                                                        false -> nil
                                                                                    end
                                                                                end;
                                                                            false -> nil
                                                                        end;
                                                                    false -> xae_t21a_valid_sym_p(S)
                                                                end;
                                                            false -> nil
                                                        end;
                                                    false -> nil
                                                end;
                                            false -> nil
                                        end;
                                    false -> nil
                                end
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Validates newtype header parameters and rejects duplicates (case-insensitively, including the type name).
% local
xae_t21a_check_tparams(Ps, Seen, Acc) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Tp = al_car(Ps),
            Ok = case xae_t21a_valid_type_ident_p(Tp) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    xae_t21a_valid_eff_param_p(Tp)
            end,
            Low = case al_truthy(Ok) of
                true -> string:lowercase(al_str(Tp));
                false -> xae_raise(("newtype: invalid type parameter " ++ xae_format_sexp(Tp)))
            end,
            case maps:is_key(Low, Seen) of
                true -> xae_raise(("newtype: duplicate type parameter " ++ xae_format_sexp(Tp)));
                false -> xae_t21a_check_tparams(al_cdr(Ps), al_put(Seen, Low, true), al_cons(Low, Acc))
            end
    end.

%% Validates a newtype header (`Name` or `(Name tp1 ...)`), returning the list of lowercased parameter names.
% local
xae_t21a_check_hdr(Hdr) ->
    case (is_atom(Hdr) andalso (not (Hdr =:= nil orelse Hdr =:= []))) of
        true -> case al_truthy(xae_t21a_valid_type_ident_p(Hdr)) of
            true -> nil;
            false -> xae_raise(("newtype: invalid type name " ++ xae_format_sexp(Hdr)))
        end;
        false -> case ((is_list(Hdr) andalso Hdr =/= []) andalso
            al_truthy(xae_proper_list_p(Hdr)) andalso
            al_truthy(xae_t21a_valid_type_ident_p(al_car(Hdr)))) of
            true -> case al_pairp(al_cdr(Hdr)) of
                true -> xae_t21a_check_tparams(al_cdr(Hdr), al_put(#{}, string:lowercase(al_str(al_car(Hdr))), true), nil);
                false -> xae_raise(("newtype: generic type header expects at least 1 type parameter " ++ xae_format_sexp(Hdr)))
            end;
            false -> xae_raise(("newtype: invalid type header " ++ xae_format_sexp(Hdr)))
        end
    end.

%% Raises message 17 if any symbol inside a vector length expression names a header type parameter in `tpset`.
% local
% -spec xae_t21a_chk_len_expr(any(), any()) -> boolean().
xae_t21a_chk_len_expr(E, Tpset) ->
    case (is_atom(E) andalso (not (E =:= nil orelse E =:= []))) of
        true -> Low = string:lowercase(al_str(E)),
        case maps:is_key(Low, Tpset) of
            true -> xae_raise(("newtype: length parameter " ++ Low ++ " is not supported in a newtype header"));
            false -> true
        end;
        false -> case (is_list(E) andalso E =/= []) of
            true -> xae_t21a_chk_len_expr(al_car(E), Tpset),
            xae_t21a_chk_len_expr(al_cdr(E), Tpset);
            false -> true
        end
    end.

%% Recursively scans a newtype base type for any header type parameter used as a vector length index (message 17).
% local
% -spec xae_t21a_chk_no_len_param(any(), any()) -> boolean().
xae_t21a_chk_no_len_param(Ty, Tpset) ->
    case (not ((is_list(Ty) andalso Ty =/= []) andalso
        al_truthy(xae_proper_list_p(Ty)) andalso
        is_atom(al_car(Ty)) andalso
        (not al_null(al_car(Ty))))) of
        true -> true;
        false ->
            Hs = xae_unbang_type_str(al_car(Ty)),
            Args = al_cdr(Ty),
            N = xae_proper_list_len_loop(Args, 0),
            case (((Hs =:= "vec") orelse (Hs =:= "vector")) andalso (N =:= 2)) of
                true -> xae_t21a_chk_no_len_param(al_car(Args), Tpset),
                xae_t21a_chk_len_expr(al_car(al_cdr(Args)), Tpset);
                false -> case (al_truthy(xae_typed_vec_head_p(Hs)) andalso (N =:= 1)) of
                    true -> xae_t21a_chk_len_expr(al_car(Args), Tpset);
                    false -> xae_t21a_chk_no_len_list(Args, Tpset)
                end
            end
    end.

%% Helper walking child type expressions for `xae-t21a-chk-no-len-param`.
% local
% -spec xae_t21a_chk_no_len_list(any(), any()) -> boolean().
xae_t21a_chk_no_len_list(Xs, Tpset) ->
    case (not (is_list(Xs) andalso Xs =/= [])) of
        true -> true;
        false ->
            xae_t21a_chk_no_len_param(al_car(Xs), Tpset),
            xae_t21a_chk_no_len_list(al_cdr(Xs), Tpset)
    end.

%% Validates a `(newtype Hdr Base [field])` form (messages 1-8 and 17) and emits `(struct Hdr (field (<tag> Base)))`.
% local
xae_t21a_desugar_one(F) ->
    case ((not al_truthy(xae_proper_list_p(F))) orelse
        (not al_pairp(al_cdr(F))) orelse
        (not al_pairp(al_cdr(al_cdr(F))))) of
        true -> xae_raise("newtype: expected (newtype Name BaseType [field-name])");
        false ->
            Hdr = al_car(al_cdr(F)),
            Base = al_nth(2, F),
            Rest = al_cdr(al_cdr(al_cdr(F))),
            Tps = xae_t21a_check_hdr(Hdr),
            _Bt = case (al_truthy(xae_t21a_valid_type_sym_p(Base)) orelse
                ((is_list(Base) andalso Base =/= []) andalso
                    al_truthy(xae_proper_list_p(Base)) andalso
                    al_truthy(xae_t21a_valid_type_sym_p(al_car(Base))) andalso
                    al_pairp(al_cdr(Base)))) of
                true -> true;
                false -> xae_raise(("newtype: invalid base type " ++ xae_format_sexp(Base)))
            end,
            Field = case (Rest =:= nil orelse Rest =:= []) of
                true -> val;
                false -> case ((is_list(Rest) andalso Rest =/= []) andalso al_null(al_cdr(Rest))) of
                    true -> Fn = al_car(Rest),
                    case (al_truthy(xae_t21a_valid_binder_p(Fn)) andalso
                        (not (al_str(Fn) =:= "_")) andalso
                        (not (string:lowercase(al_str(Fn)) =:= "p"))) of
                        true -> Fn;
                        false -> xae_raise(("newtype: invalid field name " ++ xae_format_sexp(Fn)))
                    end;
                    false -> xae_raise("newtype: expected (newtype Name BaseType [field-name])")
                end
            end,
            _Nl = case (Tps =:= nil orelse Tps =:= []) of
                true -> true;
                false -> xae_t21a_chk_no_len_param(Base, xae_tparam_set(Tps, #{}))
            end,
            [struct, Hdr, [Field, [fun xae_t21a_ntbase_tag/0, Base]]]
    end.

%% True when `hd` names `newtype`, `macros/newtype`, or `<alias>/newtype` for an active `macros` alias in `maliases`.
% local
% -spec xae_t21a_newtype_head_p(any(), any()) -> boolean().
xae_t21a_newtype_head_p(Hd, Maliases) ->
    case is_atom(Hd) of
        true ->
            case (not (Hd =:= nil orelse Hd =:= [])) of
                true ->
                    begin
                        S = string:lowercase(al_str(Hd)),
                        ((S =:= "newtype") orelse
                            ((al_len(S) > 8) andalso
                                (al_sub(S, al_wrap((al_len(S) - 8)), al_len(S)) =:= "/newtype") andalso
                                maps:is_key(al_sub(S, 0, al_wrap((al_len(S) - 8))), Maliases)))
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% True when `forms` defines an explicit `(module macros ...)` declaration.
% local
% -spec xae_t21a_has_macros_mod_p(any()) -> boolean().
xae_t21a_has_macros_mod_p(Forms) ->
    case (not (is_list(Forms) andalso Forms =/= [])) of
        true -> nil;
        false ->
            F = al_car(Forms),
            case ((is_list(F) andalso F =/= []) andalso
                is_atom(al_car(F)) andalso
                (not al_null(al_car(F))) andalso
                (string:lowercase(al_str(al_car(F))) =:= "module") andalso
                al_pairp(al_cdr(F)) andalso
                is_atom(al_car(al_cdr(F))) andalso
                (not al_null(al_car(al_cdr(F)))) andalso
                (string:lowercase(al_str(al_car(al_cdr(F)))) =:= "macros")) of
                true -> true;
                false -> xae_t21a_has_macros_mod_p(al_cdr(Forms))
            end
    end.

%% Extract the `:as` alias from an `(import macros ...)` form, returning `(is-macros-import . alias-or-nil)`.
% local
xae_t21a_parse_macros_import(F) ->
    case ((is_list(F) andalso F =/= []) andalso
        is_atom(al_car(F)) andalso
        (not al_null(al_car(F))) andalso
        (string:lowercase(al_str(al_car(F))) =:= "import") andalso
        al_pairp(al_cdr(F)) andalso
        is_atom(al_car(al_cdr(F))) andalso
        (not al_null(al_car(al_cdr(F)))) andalso
        (string:lowercase(al_str(al_car(al_cdr(F)))) =:= "macros") andalso
        al_truthy(xae_proper_list_p(F))) of
        true -> al_cons(true, xae_t21a_find_as_alias(al_cdr(al_cdr(F))));
        false -> [nil]
    end.

%% Scan import option list for `:as <sym>` and return the lowercased alias string or nil.
% local
xae_t21a_find_as_alias(Opts) ->
    case (not (is_list(Opts) andalso Opts =/= [])) of
        true -> nil;
        false -> case (is_atom(al_car(Opts)) andalso
            (not al_null(al_car(Opts))) andalso
            (string:lowercase(al_str(al_car(Opts))) =:= ":as") andalso
            al_pairp(al_cdr(Opts)) andalso
            is_atom(al_car(al_cdr(Opts))) andalso
            (not al_null(al_car(al_cdr(Opts))))) of
            true -> string:lowercase(al_str(al_car(al_cdr(Opts))));
            false -> xae_t21a_find_as_alias(al_cdr(Opts))
        end
    end.

%% Walk `let`/`let*`/`par-let` binding initializers (skipping binding pair heads like `(newtype 5)`) for `xae-t21a-chk-nested`.
% local
% -spec xae_t21a_chk_nested_bnds(any(), any()) -> boolean().
xae_t21a_chk_nested_bnds(Bnds, Maliases) ->
    case (not (is_list(Bnds) andalso Bnds =/= [])) of
        true -> true;
        false ->
            B = al_car(Bnds),
            case ((is_list(B) andalso B =/= []) andalso al_pairp(al_cdr(B))) of
                true -> xae_t21a_chk_nested_list(al_cdr(B), Maliases);
                false -> true
            end,
            xae_t21a_chk_nested_bnds(al_cdr(Bnds), Maliases)
    end.

%% Reject any nested `(newtype Name Base ...)` declaration (2+ args) in expression position (message 9),
%% while allowing binders, parameters, and 1-arg forms named `newtype`.
% local
% -spec xae_t21a_chk_nested(any(), any()) -> boolean().
xae_t21a_chk_nested(E, Maliases) ->
    case (not (is_list(E) andalso E =/= [])) of
        true -> true;
        false ->
            Hd = al_car(E),
            case (is_atom(Hd) andalso (not (Hd =:= nil orelse Hd =:= []))) of
                true -> Hn = string:lowercase(al_str(Hd)),
                case ((Hn =:= "quote") orelse
                    (Hn =:= "quasiquote") orelse
                    (Hn =:= "__xa_vec_lit") orelse
                    (Hn =:= "defmacro") orelse
                    (Hn =:= "struct") orelse
                    (Hn =:= "defstruct") orelse
                    (Hn =:= "data") orelse
                    (Hn =:= "type")) of
                    true -> true;
                    false -> case (((Hn =:= "def") orelse (Hn =:= "def-") orelse (Hn =:= "defun") orelse (Hn =:= "defun-local")) andalso
                        al_pairp(al_cdr(E)) andalso
                        al_pairp(al_cdr(al_cdr(E)))) of
                        true -> xae_t21a_chk_nested_list(al_cdr(al_cdr(al_cdr(E))), Maliases);
                        false -> case ((Hn =:= "lambda") andalso al_pairp(al_cdr(E))) of
                            true -> xae_t21a_chk_nested_list(al_cdr(al_cdr(E)), Maliases);
                            false -> case (((Hn =:= "let") orelse (Hn =:= "let*") orelse (Hn =:= "par-let")) andalso al_pairp(al_cdr(E))) of
                                true -> xae_t21a_chk_nested_bnds(al_car(al_cdr(E)), Maliases),
                                xae_t21a_chk_nested_list(al_cdr(al_cdr(E)), Maliases);
                                false -> case (al_truthy(xae_t21a_newtype_head_p(Hd, Maliases)) andalso
                                    al_pairp(al_cdr(E)) andalso
                                    al_pairp(al_cdr(al_cdr(E)))) of
                                    true -> xae_raise("newtype: a newtype declaration is only allowed at top level or directly inside a module");
                                    false -> xae_t21a_chk_nested_list(al_cdr(E), Maliases)
                                end
                            end
                        end
                    end
                end;
                false -> xae_t21a_chk_nested(Hd, Maliases),
                xae_t21a_chk_nested_list(al_cdr(E), Maliases)
            end
    end.

%% Walk a list of sub-expressions for `xae-t21a-chk-nested`.
% local
% -spec xae_t21a_chk_nested_list(any(), any()) -> boolean().
xae_t21a_chk_nested_list(Xs, Maliases) ->
    case (not (is_list(Xs) andalso Xs =/= [])) of
        true -> true;
        false ->
            xae_t21a_chk_nested(al_car(Xs), Maliases),
            xae_t21a_chk_nested_list(al_cdr(Xs), Maliases)
    end.

%% Desugar one scope's forms (top level or module body), returning `(values out-forms found-newtype-p)`.
% local
% -spec xae_t21a_desugar_scope(any(), any(), boolean(), boolean(), any(), boolean()) -> any().
xae_t21a_desugar_scope(Forms, Maliases, HasMm, InMod, Acc, Found) ->
    case (not (is_list(Forms) andalso Forms =/= [])) of
        true -> {values, lists:reverse(Acc), Found};
        false ->
            F = al_car(Forms),
            case (not (is_list(F) andalso F =/= [])) of
                true -> xae_t21a_desugar_scope(al_cdr(Forms), Maliases, HasMm, InMod, al_cons(F, Acc), Found);
                false -> case al_truthy(xae_t21a_newtype_head_p(al_car(F), Maliases)) of
                    true -> xae_t21a_desugar_scope(
                        al_cdr(Forms),
                        Maliases,
                        HasMm,
                        InMod,
                        al_cons(xae_t21a_desugar_one(F), Acc),
                        true
                    );
                    false -> case ((not al_truthy(InMod)) andalso
                        is_atom(al_car(F)) andalso
                        (not al_null(al_car(F))) andalso
                        (string:lowercase(al_str(al_car(F))) =:= "module") andalso
                        al_pairp(al_cdr(F)) andalso
                        al_truthy(xae_proper_list_p(F))) of
                        true -> {values, Mbody, Mfound} = xae_t21a_desugar_scope(al_cdr(al_cdr(F)), al_put(#{}, "macros", true), HasMm, true, nil, nil),
                        Mbody2 = case (al_truthy(Mfound) andalso (not al_truthy(HasMm))) of
                            true -> xae_t21a_strip_macros_imports(Mbody, nil);
                            false -> Mbody
                        end,
                        xae_t21a_desugar_scope(
                            al_cdr(Forms),
                            Maliases,
                            HasMm,
                            InMod,
                            al_cons([al_car(F) | al_cons(al_car(al_cdr(F)), Mbody2)], Acc),
                            case Found of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> Mfound end
                        );
                        false -> Mi = xae_t21a_parse_macros_import(F),
                        case al_truthy(al_car(Mi)) of
                            true ->
                                Ma2 = case al_null(al_cdr(Mi)) of
                                    true -> Maliases;
                                    false -> al_put(Maliases, al_cdr(Mi), true)
                                end,
                                xae_t21a_desugar_scope(al_cdr(Forms), Ma2, HasMm, InMod, al_cons(F, Acc), Found);
                            false ->
                                xae_t21a_chk_nested(F, Maliases),
                                xae_t21a_desugar_scope(al_cdr(Forms), Maliases, HasMm, InMod, al_cons(F, Acc), Found)
                        end
                    end
                end
            end
    end.

%% Drop synthetic `(import macros ...)` directives when no `(module macros ...)` is defined and newtype was used.
% local
xae_t21a_strip_macros_imports(Forms, Acc) ->
    case (not (is_list(Forms) andalso Forms =/= [])) of
        true -> lists:reverse(Acc);
        false ->
            Mi = xae_t21a_parse_macros_import(al_car(Forms)),
            xae_t21a_strip_macros_imports(
                al_cdr(Forms),
                case al_truthy(al_car(Mi)) of
                    true -> Acc;
                    false -> al_cons(al_car(Forms), Acc)
                end
            )
    end.

%% Entry point called by `xae-eval-program` to desugar compiler-native `newtype` declarations across top level and modules.
xae_t21a_desugar_forms(Forms) ->
    HasMm = xae_t21a_has_macros_mod_p(Forms),
    {values, Out, Found} = xae_t21a_desugar_scope(Forms, al_put(#{}, "macros", true), HasMm, nil, nil, nil),
    case (al_truthy(Found) andalso (not al_truthy(HasMm))) of
        true -> xae_t21a_strip_macros_imports(Out, nil);
        false -> Out
    end.

%% Extract the base target newtype name of `ty` (unwrapping refinements, `!`, and type aliases), or nil if non-newtype.
% local
% -spec xae_t21a_base_target(any(), any(), any(), integer()) -> any().
xae_t21a_base_target(Ty, Tpset, Smap, Depth) ->
    case (Depth > 32) of
        true -> nil;
        false -> case (is_atom(Ty) andalso (not (Ty =:= nil orelse Ty =:= []))) of
            true -> S = xae_unbang_type_str(Ty),
            case maps:is_key(S, Tpset) of
                true -> nil;
                false -> case maps:is_key(al_sym(("__nt_base:" ++ S)), Smap) of
                    true -> S;
                    false -> case (not al_null(xae_lookup_alias(S, Smap))) of
                        true -> Ar = xae_lookup_alias(S, Smap),
                        case al_null(al_at(Ar, 0)) of
                            true -> xae_t21a_base_target(al_at(Ar, 1), #{}, Smap, al_wrap((Depth + 1)));
                            false -> nil
                        end;
                        false -> nil
                    end
                end
            end;
            false -> case ((is_list(Ty) andalso Ty =/= []) andalso is_atom(al_car(Ty)) andalso (not al_null(al_car(Ty)))) of
                true -> Hs = xae_unbang_type_str(al_car(Ty)),
                case maps:is_key(al_sym(("__nt_base:" ++ Hs)), Smap) of
                    true -> Hs;
                    false -> case al_truthy(xae_t12_refine_p(Ty, Smap, Tpset)) of
                        true -> xae_t21a_base_target(al_car(Ty), Tpset, Smap, al_wrap((Depth + 1)));
                        false -> case (not al_null(xae_lookup_alias(Hs, Smap))) of
                            true -> Ar_1 = xae_lookup_alias(Hs, Smap),
                            xae_t21a_base_target(
                                al_at(Ar_1, 1),
                                xae_tparam_set(al_at(Ar_1, 0), #{}),
                                Smap,
                                al_wrap((Depth + 1))
                            );
                            false -> nil
                        end
                    end
                end;
                false -> nil
            end
        end
    end.

%% Slice an ordered cycle path starting at `target`, returning `("a" "b" ... "a")`.
% local
% -spec xae_t21a_cycle_slice(xae_str_list(), string()) -> xae_str_list().
xae_t21a_cycle_slice(Path, Target) ->
    case (not (is_list(Path) andalso Path =/= [])) of
        true -> [Target];
        false -> case (al_car(Path) =:= Target) of
            true -> (Path ++ [Target]);
            false -> xae_t21a_cycle_slice(al_cdr(Path), Target)
        end
    end.

%% True when `target` already appears in `path`.
% local
% -spec xae_t21a_in_path_p(xae_str_list(), string()) -> boolean().
xae_t21a_in_path_p(Path, Target) ->
    case (is_list(Path) andalso Path =/= []) of
        true ->
            case (al_car(Path) =:= Target) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    xae_t21a_in_path_p(al_cdr(Path), Target)
            end;
        false -> nil
    end.

%% Follow newtype base links from `nm`, raising message 16 on any cycle.
% local
% -spec xae_t21a_check_one_cycle(string(), xae_str_list(), any()) -> boolean().
xae_t21a_check_one_cycle(Nm, Path, Smap) ->
    Rec = maps:get(al_sym(("__nt_base:" ++ Nm)), Smap, nil),
    case (Rec =:= nil orelse Rec =:= []) of
        true -> true;
        false ->
            Tpset = xae_tparam_set(al_at(Rec, 0), #{}),
            Nxt = xae_t21a_base_target(al_at(Rec, 1), Tpset, Smap, 0),
            case (Nxt =:= nil orelse Nxt =:= []) of
                true -> true;
                false -> case al_truthy(xae_t21a_in_path_p(Path, Nxt)) of
                    true -> xae_raise(("newtype: cyclic newtype definition " ++ string_join(xae_t21a_cycle_slice(Path, Nxt), " -> ")));
                    false -> xae_t21a_check_one_cycle(Nxt, (Path ++ [Nxt]), Smap)
                end
            end
    end.

%% True when a newtype's raw base (or chain target) is `!`-prefixed (affine newtype), following newtype chains with the
%% type aliases of each base expanded as the compiler expands them before it collects newtype bases.
% local
% -spec xae_t21a_base_affine_p(any(), any(), any(), integer()) -> boolean().
xae_t21a_base_affine_p(Ty, Tpset, Smap, Depth) ->
    case (Depth > 32) of
        true -> nil;
        false ->
            Ex = xae_t21a_unwrap_nt(xae_t21a_ta_exp(Ty, Tpset, #{}, nil, Smap, 0), Tpset, Smap),
            Hd = case (is_atom(Ex) andalso (not (Ex =:= nil orelse Ex =:= []))) of
                true -> Ex;
                false -> case ((is_list(Ex) andalso Ex =/= []) andalso is_atom(al_car(Ex)) andalso (not al_null(al_car(Ex)))) of
                    true -> al_car(Ex);
                    false -> nil
                end
            end,
            S = case (Hd =:= nil orelse Hd =:= []) of
                true -> "";
                false -> string:lowercase(al_str(Hd))
            end,
            case (Hd =:= nil orelse Hd =:= []) of
                true -> nil;
                false -> case al_truthy(xae_sym_bang_p(Hd)) of
                    true -> true;
                    false -> case (is_atom(Ex) andalso maps:is_key(S, Tpset)) of
                        true -> nil;
                        false -> case maps:is_key(al_sym(("__nt_base:" ++ S)), Smap) of
                            true -> Rec = maps:get(al_sym(("__nt_base:" ++ S)), Smap, nil),
                            xae_t21a_base_affine_p(
                                al_at(Rec, 1),
                                xae_tparam_set(al_at(Rec, 0), #{}),
                                Smap,
                                al_wrap((Depth + 1))
                            );
                            false -> nil
                        end
                    end
                end
            end
    end.

%% The nominal `N` for a `(struct N)` the alias expansion wrote for newtype `N`, unless the header parameters `tpset`
%% shadow `N`, as the compiler's `xa-ta-unwrap-nt` gives it back at every use site; any other type is unchanged.
% local
xae_t21a_unwrap_nt(Ty, Tpset, Smap) ->
    case ((is_list(Ty) andalso Ty =/= []) andalso
        is_atom(al_car(Ty)) andalso
        (string:lowercase(al_str(al_car(Ty))) =:= "struct") andalso
        al_pairp(al_cdr(Ty)) andalso
        al_null(al_cdr(al_cdr(Ty))) andalso
        is_atom(al_car(al_cdr(Ty))) andalso
        (not al_null(al_car(al_cdr(Ty))))) of
        true ->
            S = string:lowercase(al_str(al_car(al_cdr(Ty)))),
            case (maps:is_key(al_sym(("__nt_base:" ++ S)), Smap) andalso (not maps:is_key(S, Tpset))) of
                true -> al_car(al_cdr(Ty));
                false -> Ty
            end;
        false -> Ty
    end.

%% Type `ty` with its aliases expanded like the compiler's `xa-ta-exp-eval`: an alias becomes its target with the
%% (already expanded) arguments substituted (`sub`), the header parameters `tpset` shadow aliases, and inside an alias
%% body (`inbody`) a bare name of a 0-arity struct, ADT or newtype becomes the capture-free `(struct Name)`, which
%% `xae-t21a-unwrap-nt` turns back into a newtype, so an alias that names a newtype stands for that newtype.
% local
% -spec xae_t21a_ta_exp(any(), any(), any(), boolean(), any(), integer()) -> any().
xae_t21a_ta_exp(Ty, Tpset, Sub, Inbody, Smap, Depth) ->
    case (Depth > 32) of
        true -> Ty;
        false -> case (is_atom(Ty) andalso (not (Ty =:= nil orelse Ty =:= []))) of
            true -> S = string:lowercase(al_str(Ty)),
            Ar = case (maps:is_key(S, Sub) orelse maps:is_key(S, Tpset)) of
                true -> nil;
                false -> xae_lookup_alias(S, Smap)
            end,
            case maps:is_key(S, Sub) of
                true -> maps:get(S, Sub, nil);
                false -> case maps:is_key(S, Tpset) of
                    true -> Ty;
                    false -> case ((not (Ar =:= nil orelse Ar =:= [])) andalso al_null(al_at(Ar, 0))) of
                        true -> xae_t21a_ta_exp(al_at(Ar, 1), #{}, #{}, true, Smap, al_wrap((Depth + 1)));
                        false -> case (al_truthy(Inbody) andalso
                            (Ar =:= nil orelse Ar =:= []) andalso
                            (xae_lookup_tdecl_arity(S, Smap) =:= 0)) of
                            true -> [struct, Ty];
                            false -> Ty
                        end
                    end
                end
            end;
            false -> case ((is_list(Ty) andalso Ty =/= []) andalso
                al_truthy(xae_proper_list_p(Ty)) andalso
                is_atom(al_car(Ty)) andalso
                (not al_null(al_car(Ty)))) of
                true -> Hs = string:lowercase(al_str(al_car(Ty))),
                case ((Hs =:= "struct") orelse (Hs =:= "quote")) of
                    true -> Ty;
                    false ->
                        Ar_1 = xae_lookup_alias(Hs, Smap),
                        Args = xae_t21a_ta_exp_list(al_cdr(Ty), Tpset, Sub, Inbody, Smap, Depth, nil),
                        case ((not (Ar_1 =:= nil orelse Ar_1 =:= [])) andalso
                            (xae_proper_list_len_loop(al_at(Ar_1, 0), 0) =:= xae_proper_list_len_loop(Args, 0))) of
                            true ->
                                xae_t21a_ta_exp(
                                    al_at(Ar_1, 1),
                                    #{},
                                    xae_t15r_zip_map(al_at(Ar_1, 0), Args, #{}),
                                    true,
                                    Smap,
                                    al_wrap((Depth + 1))
                                );
                            false -> al_cons(al_car(Ty), Args)
                        end
                end;
                false -> Ty
            end
        end
    end.

%% Each element of type list `ts` expanded by `xae-t21a-ta-exp`, in order.
% local
% -spec xae_t21a_ta_exp_list(any(), any(), any(), boolean(), any(), integer(), any()) -> any().
xae_t21a_ta_exp_list(Ts, Tpset, Sub, Inbody, Smap, Depth, Acc) ->
    case (not (is_list(Ts) andalso Ts =/= [])) of
        true -> lists:reverse(Acc);
        false ->
            xae_t21a_ta_exp_list(
                al_cdr(Ts),
                Tpset,
                Sub,
                Inbody,
                Smap,
                Depth,
                al_cons(xae_t21a_ta_exp(al_car(Ts), Tpset, Sub, Inbody, Smap, al_wrap((Depth + 1))), Acc)
            )
    end.

%% Compute and memoize the erased runtime descriptor `__nt_erased:<nm>` for one newtype (after cycle checks).
% local
% -spec xae_t21a_erase_one(string(), any()) -> any().
xae_t21a_erase_one(Nm, Smap) ->
    Ek = al_sym(("__nt_erased:" ++ Nm)),
    case maps:is_key(Ek, Smap) of
        true -> Smap;
        false ->
            Rec = maps:get(al_sym(("__nt_base:" ++ Nm)), Smap, nil),
            case (Rec =:= nil orelse Rec =:= []) of
                true -> Smap;
                false ->
                    Tpset = xae_tparam_set(al_at(Rec, 0), #{}),
                    Base = al_at(Rec, 1),
                    Nxt = xae_t21a_base_target(Base, Tpset, Smap, 0),
                    Sm1 = case (Nxt =:= nil orelse Nxt =:= []) of
                        true -> Smap;
                        false -> xae_t21a_erase_one(Nxt, Smap)
                    end,
                    Pt = xae_norm_type(Base, Tpset, Sm1),
                    Aff = xae_t21a_base_affine_p(Base, Tpset, Sm1, 0),
                    al_put(al_put(Sm1, Ek, Pt), al_sym(("__nt_affine:" ++ Nm)), Aff)
            end
    end.

%% Check all prescanned newtypes for cycles (message 16) and populate `__nt_erased:<n>` and `__nt_affine:<n>`.
xae_t21a_finalize_prescan(NtNames, Smap) ->
    case (NtNames =:= nil orelse NtNames =:= []) of
        true -> Smap;
        false ->
            _Chk = xae_t21a_check_cycles_all(NtNames, Smap),
            xae_t21a_erase_all(NtNames, Smap)
    end.

%% Helper running cycle detection over all prescanned newtype names.
% local
% -spec xae_t21a_check_cycles_all(any(), any()) -> boolean().
xae_t21a_check_cycles_all(Nms, Smap) ->
    case (not (is_list(Nms) andalso Nms =/= [])) of
        true -> true;
        false ->
            xae_t21a_check_one_cycle(al_car(Nms), [al_car(Nms)], Smap),
            xae_t21a_check_cycles_all(al_cdr(Nms), Smap)
    end.

%% Helper computing erased runtime descriptors for all prescanned newtype names.
% local
xae_t21a_erase_all(Nms, Smap) ->
    case (not (is_list(Nms) andalso Nms =/= [])) of
        true -> Smap;
        false -> xae_t21a_erase_all(al_cdr(Nms), xae_t21a_erase_one(al_car(Nms), Smap))
    end.

%% True when `x` is a `&`-prefixed borrow type symbol (`&Buf`, `&Ids`), excluding `&rest` and `&open`.
% -spec xae_t21a_sym_amp_p(any()) -> boolean().
xae_t21a_sym_amp_p(X) ->
    case is_atom(X) of
        true ->
            case (not (X =:= nil orelse X =:= [])) of
                true ->
                    begin
                        S = string:lowercase(al_str(X)),
                        ((al_len(S) > 1) andalso
                            (al_at(S, 0) =:= 38) andalso
                            (not (S =:= "&rest")) andalso
                            (not (S =:= "&open")))
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% True when `hd` is a `!`- or `&`-prefixed symbol whose tail names a declared newtype in `smap`.
% -spec xae_t21a_qual_nt_head_p(any(), any()) -> boolean().
xae_t21a_qual_nt_head_p(Hd, Smap) ->
    case (al_truthy(xae_sym_bang_p(Hd)) orelse al_truthy(xae_t21a_sym_amp_p(Hd))) of
        true ->
            begin
                S = string:lowercase(al_str(Hd)),
                ((al_len(S) > 1) andalso maps:is_key(al_sym(("__nt_erased:" ++ al_sub(S, 1, al_len(S)))), Smap))
            end;
        false -> nil
    end.

%% Human-readable erased base name of declared newtype `nm` in `smap` for diagnostics 14 and 15.
% -spec xae_t21a_erased_name(string(), any()) -> string().
xae_t21a_erased_name(Nm, Smap) ->
    Pt = maps:get(al_sym(("__nt_erased:" ++ Nm)), Smap, nil),
    case (Pt =:= 1) of
        true -> "i64";
        false -> case (Pt =:= 0) of
            true -> "any";
            false -> case (is_list(Pt) andalso Pt =/= []) of
                true -> case al_truthy(xae_or_pt_p(Pt)) of
                    true -> "or";
                    false -> case al_truthy(xae_opt_pt_p(Pt)) of
                        true -> "?";
                        false -> al_str(al_car(Pt))
                    end
                end;
                false -> case is_list(Pt) of
                    true -> case al_truthy(xae_str_pfx_p(Pt, "opt:")) of
                        true -> ("(? " ++ al_sub(Pt, 4, al_len(Pt)) ++ ")");
                        false -> case al_truthy(xae_str_pfx_p(Pt, "tup:")) of
                            true -> "tuple";
                            false -> case al_truthy(xae_str_pfx_p(Pt, "sym:")) of
                                true -> ("'" ++ al_sub(Pt, 4, al_len(Pt)));
                                false -> Pt
                            end
                        end
                    end;
                    false -> "any"
                end
            end
        end
    end.

%% Raise diagnostic 14 (`!N`) or 15 (`&N`) when newtype `tail` does not erase to an FBIP container base.
% local
% -spec xae_t21a_raise_bad_qual(boolean(), string(), any()) -> any().
xae_t21a_raise_bad_qual(IsAmp, Tail, Smap) ->
    Bn = xae_t21a_erased_name(Tail, Smap),
    case al_truthy(IsAmp) of
        true -> xae_raise(("Type error: &" ++ Tail ++ " is not a borrow type: newtype " ++ Tail ++ " erases to " ++ Bn ++ ", which has no borrowed form"));
        false -> xae_raise(("Type error: !" ++ Tail ++ " is not a unique type: newtype " ++ Tail ++ " erases to " ++ Bn ++ ", which has no unique form"))
    end.

%% Validate a bare `!N` or `&N` newtype annotation, enforcing FBIP base eligibility, top-level placement, and 0-arity.
% -spec xae_t21a_validate_qual_sym(boolean(), string(), any(), any()) -> boolean().
xae_t21a_validate_qual_sym(IsAmp, Tail, Smap, Intarg) ->
    case ((not al_truthy(IsAmp)) andalso al_truthy(Intarg)) of
        true -> xae_raise("Type error: uniqueness annotation ! is only allowed at top level");
        false -> case (al_truthy(IsAmp) andalso al_truthy(Intarg)) of
            true -> xae_raise(("Type error: unknown type &" ++ Tail));
            false -> case (not al_truthy(xae_t21a_qual_nt_ok_p(IsAmp, Tail, Smap))) of
                true -> xae_t21a_raise_bad_qual(IsAmp, Tail, Smap);
                false -> Ar = xae_lookup_tdecl_arity(Tail, Smap),
                case ((not (Ar =:= nil orelse Ar =:= [])) andalso (Ar =:= 0)) of
                    true -> true;
                    false ->
                        xae_raise(
                            ("Type error: type " ++ Tail ++ " expects " ++ al_str(Ar) ++ case (Ar =:= 1) of
                                true -> " type argument, got 0";
                                false -> " type arguments, got 0"
                            end)
                        )
                end
            end
        end
    end.

%% Validate a parameterized `(!N a ...)` or `(&N a ...)` newtype annotation, enforcing FBIP base, arity, and args.
% -spec xae_t21a_validate_qual_app(boolean(), string(), any(), any(), any(), any(), any()) -> boolean().
xae_t21a_validate_qual_app(IsAmp, Tail, Args, Smap, Tpset, Effset, Intarg) ->
    case ((not al_truthy(IsAmp)) andalso al_truthy(Intarg)) of
        true -> xae_raise("Type error: uniqueness annotation ! is only allowed at top level");
        false -> case (al_truthy(IsAmp) andalso al_truthy(Intarg)) of
            true -> xae_raise(("Type error: unknown parameterized type &" ++ Tail));
            false -> case (not al_truthy(xae_t21a_qual_nt_ok_p(IsAmp, Tail, Smap))) of
                true -> xae_t21a_raise_bad_qual(IsAmp, Tail, Smap);
                false -> Ar = xae_lookup_tdecl_arity(Tail, Smap),
                N = xae_proper_list_len_loop(Args, 0),
                case ((Ar =:= nil orelse Ar =:= []) orelse (not (N =:= Ar))) of
                    true ->
                        xae_raise(
                            ("Type error: type " ++ Tail ++ " expects " ++ al_str(Ar) ++ case (Ar =:= 1) of
                                true -> " type argument, got ";
                                false -> " type arguments, got "
                            end ++ al_str(N))
                        );
                    false ->
                        xae_validate_targ_list_pos(
                            Args,
                            xae_lookup_tdecl_params(Tail, Smap),
                            nil,
                            Tail,
                            Smap,
                            Tpset,
                            Effset
                        )
                end
            end
        end
    end.

%% Rewrite a `!`- or `&`-prefixed type symbol inside a module, qualifying non-builtin user newtype names.
xae_t21a_mod_rw_qual_sym(Texpr, Tpset, Env) ->
    S = al_str(Texpr),
    Low = string:lowercase(S),
    N = al_len(S),
    case ((N =< 1) orelse maps:is_key(Low, Tpset)) of
        true -> Texpr;
        false ->
            Pfx = al_sub(S, 0, 1),
            Tail = al_sub(S, 1, N),
            Tlow = al_sub(Low, 1, N),
            case (al_truthy(xae_type_fbip_base_p(Tlow)) orelse
                (Tlow =:= "record") orelse
                (Tlow =:= "strbuf") orelse
                (Tlow =:= "rest") orelse
                (Tlow =:= "open") orelse
                (Tlow =:= "pure") orelse
                al_truthy(xae_cap_name_valid_p(Tlow))) of
                true -> Texpr;
                false ->
                    Rw = xae_mod_rw_sym(al_sym(Tail), Tpset, true, Env),
                    case (string:lowercase(al_str(Rw)) =:= Tlow) of
                        true -> Texpr;
                        false -> al_sym((Pfx ++ al_str(Rw)))
                    end
            end
    end.

%% Extract a let/let* typed binding variable while permitting `!N` / `(!N ...)` newtypes validated by `smap`.
xae_t21a_extract_bind_lhs(Lhs, Smap) ->
    case is_atom(Lhs) of
        true -> Lhs;
        false -> case ((is_list(Lhs) andalso Lhs =/= []) andalso
            is_atom(al_car(Lhs)) andalso
            al_pairp(al_cdr(Lhs)) andalso
            al_null(al_cdr(al_cdr(Lhs)))) of
            true -> Ty = al_car(al_cdr(Lhs)),
            case ((is_atom(Ty) andalso al_truthy(xae_t21a_qual_nt_head_p(Ty, Smap))) orelse
                ((is_list(Ty) andalso Ty =/= []) andalso
                    is_atom(al_car(Ty)) andalso
                    al_truthy(xae_t21a_qual_nt_head_p(al_car(Ty), Smap)))) of
                true -> al_car(Lhs);
                false -> xae_extract_bind_lhs(Lhs)
            end;
            false -> nil
        end
    end.

%% True when `s` (without leading `!`) names a declared newtype whose erased base is an FBIP container type.
% -spec xae_t21a_bang_nt_ok_p(string(), any()) -> boolean().
xae_t21a_bang_nt_ok_p(S, Smap) ->
    case (not maps:is_key(al_sym(("__nt_erased:" ++ S)), Smap)) of
        true -> nil;
        false ->
            Pt = maps:get(al_sym(("__nt_erased:" ++ S)), Smap, nil),
            case is_list(Pt) of
                true ->
                    case xae_type_fbip_base_p(Pt) of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            case (Pt =:= "strbuf") of
                                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                _ ->
                                    case xae_str_pfx_p(Pt, "rec:") of
                                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                                        _ ->
                                            case xae_str_pfx_p(Pt, "vecn:") of
                                                AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                                _ ->
                                                    case xae_str_pfx_p(Pt, "i64vn:") of
                                                        AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5;
                                                        _ ->
                                                            case xae_str_pfx_p(Pt, "f64vn:") of
                                                                AlOr_6 when AlOr_6 =/= nil, AlOr_6 =/= false -> AlOr_6;
                                                                _ ->
                                                                    case xae_str_pfx_p(Pt, "f32vn:") of
                                                                        AlOr_7 when AlOr_7 =/= nil, AlOr_7 =/= false -> AlOr_7;
                                                                        _ ->
                                                                            case xae_str_pfx_p(Pt, "i32vn:") of
                                                                                AlOr_8 when AlOr_8 =/= nil, AlOr_8 =/= false -> AlOr_8;
                                                                                _ ->
                                                                                    xae_str_pfx_p(Pt, "u8vn:")
                                                                            end
                                                                    end
                                                            end
                                                    end
                                            end
                                    end
                            end
                    end;
                false -> nil
            end
    end.

%% True when `!N` (an affine container base) or `&N` (any container base with a borrowed form, affine or plain)
%% is admissible for newtype `s`, matching the compiler's messages 14 and 15.
% -spec xae_t21a_qual_nt_ok_p(boolean(), string(), any()) -> boolean().
xae_t21a_qual_nt_ok_p(IsAmp, S, Smap) ->
    case al_truthy(xae_t21a_bang_nt_ok_p(S, Smap)) of
        true ->
            case IsAmp of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    (not al_null(al_map_get_or(Smap, al_sym(("__nt_affine:" ++ S)), nil)))
            end;
        false -> nil
    end.

%% True when lowercase name `low` is a declared newtype in `smap`.
% -spec xae_t21a_is_newtype_p(string(), any()) -> boolean().
xae_t21a_is_newtype_p(Low, Smap) ->
    maps:is_key(al_sym(("__nt_erased:" ++ Low)), Smap).

%% Evaluates a type-pattern runtime test `(: p N)` for declared newtype `low` using its erased base representation
%% (strict `bool` matching `xae-t18-leaf-test`, `t` when base erases to `any`, else `xae-type-ok-p`).
% -spec xae_t21a_type_pat_test(string(), any(), any()) -> boolean().
xae_t21a_type_pat_test(Low, Val, Smap) ->
    Pt = maps:get(al_sym(("__nt_erased:" ++ Low)), Smap, nil),
    case ((Pt =:= "bool") orelse (Pt =:= "opt:bool")) of
        true -> ((Val =:= true) orelse (Val =:= nil orelse Val =:= []));
        false -> xae_type_ok_p(Pt, Val, Smap)
    end.

%% Internal evaluator form `(__xae_b_nt_ok_p base-pt expr)` implementing `<n>-p` as the base representation test.
% !caps: (!io !fs !net !exec !actors !jit !try)
% -spec xae_t21a_eval_nt_ok_p(any(), any(), any(), integer()) -> any().
xae_t21a_eval_nt_ok_p(Args, Lenv, Genv, D) ->
    {values, V, Ng1} = xae_eval_nt_d(al_car(al_cdr(Args)), Lenv, Genv, D),
    {values, xae_type_ok_p(al_car(Args), V, xae_genv_structs(Ng1)), Ng1}.

%% Evaluates a desugared newtype carrier `(struct Hdr (field (<tag> Base)))`, binding erased guarded identity helpers.
xae_t21a_eval_newtype(Args, Genv) ->
    Hinfo = xae_parse_type_hdr(al_car(Args), "Struct error"),
    Nstr = al_at(Hinfo, 0),
    _Dchk = xae_chk_struct_redecl(Nstr, xae_genv_structs(Genv)),
    Ntparams = al_at(Hinfo, 1),
    Tparams = al_at(Hinfo, 2),
    Tpset = xae_tparam_set(Tparams, #{}),
    Sname = al_sym(Nstr),
    F0 = al_car(al_cdr(Args)),
    FieldSym = al_car(F0),
    Fstr = string:lowercase(al_str(FieldSym)),
    Base = al_car(al_cdr(al_car(al_cdr(F0)))),
    Smap = xae_genv_structs(Genv),
    Smap0 = xae_smap_add_all_tparams(
        al_put(al_put(al_put(Smap, al_sym(("__typ_decl:" ++ Nstr)), Ntparams), al_sym(("__typ_params:" ++ Nstr)), Tparams), al_sym(("__stype:" ++ Nstr)), true),
        Tparams
    ),
    RawFields = [[FieldSym, Base]],
    _Vbase = xae_strip_param_types(RawFields, "newtype", Smap0, Tpset),
    BasePt = case maps:is_key(al_sym(("__nt_erased:" ++ Nstr)), Smap0) of
        true -> maps:get(al_sym(("__nt_erased:" ++ Nstr)), Smap0, nil);
        false -> xae_norm_type(Base, Tpset, Smap0)
    end,
    IsAff = al_map_get_or(Smap0, al_sym(("__nt_affine:" ++ Nstr)), xae_t21a_base_affine_p(Base, Tpset, Smap0, 0)),
    Freqs = xae_t12_field_reqs(RawFields, [FieldSym], Smap0, Tpset),
    Fupds = xae_t12_field_upd_reqs(RawFields, Smap0, Tpset),
    Fens = xae_t12_preds_for(Base, Smap0, Tpset, result),
    Tsc = xae_t12_tscope(Tpset),
    Mp = xae_split_mod_prefix(Nstr),
    Mksym = al_sym((al_car(Mp) ++ "make-" ++ al_cdr(Mp))),
    Accsym = al_sym((Nstr ++ "-" ++ Fstr)),
    Updsym = al_sym((Nstr ++ "-with-" ++ Fstr)),
    Predsym = al_sym((Nstr ++ "-p")),
    _Rm = xae_chk_reserved_name(Mksym),
    _Ra = xae_chk_reserved_name(Accsym),
    _Ru = xae_chk_reserved_name(Updsym),
    _Rp = xae_chk_reserved_name(Predsym),
    G1 = xae_genv_with_structs(Genv, Smap0),
    G2 = xae_env_define_global(
        Mksym,
        xae_make_clo_t(
            [FieldSym],
            [FieldSym],
            Tsc,
            G1,
            al_str(Mksym),
            Freqs,
            nil,
            nil,
            xae_opt_pts([BasePt]),
            nil
        ),
        G1
    ),
    G3 = xae_env_define_global(
        Accsym,
        xae_make_clo_t(
            ['__xa_sv'],
            ['__xa_sv'],
            Tsc,
            G2,
            al_str(Accsym),
            nil,
            Fens,
            nil,
            xae_opt_pts([BasePt]),
            nil
        ),
        G2
    ),
    G4 = xae_env_define_global(
        Updsym,
        xae_make_clo_t(
            ['__xa_sv', '__xa_snv'],
            ['__xa_snv'],
            Tsc,
            G3,
            al_str(Updsym),
            case (is_list(Fupds) andalso Fupds =/= []) of
                true -> al_car(Fupds);
                false -> nil
            end,
            nil,
            nil,
            xae_opt_pts([BasePt, BasePt]),
            nil
        ),
        G3
    ),
    G5 = case al_truthy(IsAff) of
        true -> G4;
        false ->
            xae_env_define_global(
                Predsym,
                xae_make_clo([v], [['__xae_b_nt_ok_p', BasePt, v]], nil, G4, al_str(Predsym)),
                G4
            )
    end,
    {values, Sname, G5}.

%% Generated helper names of newtype `nm` in the finalized prescan `smap`: `make-<n>`, `<n>-p` (not for an affine
%% newtype), `<n>-<field>` and `<n>-with-<field>`, exactly the globals `xae-t21a-eval-newtype` binds.
% local
% -spec xae_t21a_helper_names(string(), any()) -> any().
xae_t21a_helper_names(Nm, Smap) ->
    Rec = maps:get(al_sym(("__nt_base:" ++ Nm)), Smap, nil),
    case (Rec =:= nil orelse Rec =:= []) of
        true -> nil;
        false ->
            Fstr = string:lowercase(al_str(al_at(Rec, 2))),
            Mp = xae_split_mod_prefix(Nm),
            Tl = [(Nm ++ "-" ++ Fstr), (Nm ++ "-with-" ++ Fstr)],
            al_cons((al_car(Mp) ++ "make-" ++ al_cdr(Mp)), case al_truthy(maps:get(al_sym(("__nt_affine:" ++ Nm)), Smap, nil)) of
    true -> Tl;
    false -> al_cons((Nm ++ "-p"), Tl)
end)
    end.

%% Raises the helper collision diagnostic the compiler raises for generated name `h` of newtype `nm`.
% local
% -spec xae_t21a_helper_clash(string(), string()) -> any().
xae_t21a_helper_clash(H, Nm) ->
    xae_raise(("newtype: helper " ++ H ++ " of newtype " ++ Nm ++ " collides with another definition of " ++ H ++ " in this unit")).

%% Adds helper names `hs` of newtype `nm` to map `hm` (`helper -> newtype`); a name another newtype or an earlier helper
%% of `nm` itself generates raises (`(newtype Make i64 make)` names its constructor and accessor `make-make`).
% local
% -spec xae_t21a_helper_put(any(), string(), any()) -> any().
xae_t21a_helper_put(Hs, Nm, Hm) ->
    case (not (is_list(Hs) andalso Hs =/= [])) of
        true -> Hm;
        false -> case maps:is_key(al_car(Hs), Hm) of
            true -> xae_t21a_helper_clash(al_car(Hs), Nm);
            false -> xae_t21a_helper_put(al_cdr(Hs), Nm, al_put(Hm, al_car(Hs), Nm))
        end
    end.

%% Helper map of the newtype names `nms` in declaration order; a repeated name (`seen`) is skipped, so a redeclared
%% newtype is the duplicate type evaluation reports.
% local
xae_t21a_helper_map(Nms, Smap, Hm, Seen) ->
    case (not (is_list(Nms) andalso Nms =/= [])) of
        true -> Hm;
        false -> case maps:is_key(al_car(Nms), Seen) of
            true -> xae_t21a_helper_map(al_cdr(Nms), Smap, Hm, Seen);
            false -> xae_t21a_helper_map(
                al_cdr(Nms),
                Smap,
                xae_t21a_helper_put(xae_t21a_helper_names(al_car(Nms), Smap), al_car(Nms), Hm),
                al_put(Seen, al_car(Nms), true)
            )
        end
    end.

%% Lowercase name of a field or variant spec (a symbol, or the head of a list spec), or "" when it has none.
% local
% -spec xae_t21a_spec_name(any()) -> string().
xae_t21a_spec_name(Spec) ->
    X = case (is_list(Spec) andalso Spec =/= []) of
        true -> al_car(Spec);
        false -> Spec
    end,
    case (is_atom(X) andalso (not (X =:= nil orelse X =:= []))) of
        true -> string:lowercase(al_str(X));
        false -> ""
    end.

%% Accessor `<s>-<f>` and updater `<s>-with-<f>` names of struct fields `fields`, newest first onto `acc`.
% local
% -spec xae_t21a_field_names(string(), any(), any()) -> any().
xae_t21a_field_names(S, Fields, Acc) ->
    case (not (is_list(Fields) andalso Fields =/= [])) of
        true -> Acc;
        false ->
            Fnm = xae_t21a_spec_name(al_car(Fields)),
            xae_t21a_field_names(
                S,
                al_cdr(Fields),
                case (Fnm =:= "") of
                    true -> Acc;
                    false -> [(S ++ "-with-" ++ Fnm) | al_cons((S ++ "-" ++ Fnm), Acc)]
                end
            )
    end.

%% Constructor `<v>`, predicate `<v>-p` and accessor `<v>-<field>` names of ADT variants `vars`, newest first onto `acc`.
% local
xae_t21a_variant_names(Vars, Acc) ->
    case (not (is_list(Vars) andalso Vars =/= [])) of
        true -> Acc;
        false ->
            V = al_car(Vars),
            Vn = xae_t21a_spec_name(V),
            xae_t21a_variant_names(
                al_cdr(Vars),
                case (Vn =:= "") of
                    true -> Acc;
                    false ->
                        xae_t21a_vfield_names(
                            Vn,
                            case (is_list(V) andalso V =/= []) of
                                true -> al_cdr(V);
                                false -> nil
                            end,
                            [(Vn ++ "-p") | al_cons(Vn, Acc)]
                        )
                end
            )
    end.

%% Accessor names `<v>-<field>` of one variant's fields, newest first onto `acc`.
% local
% -spec xae_t21a_vfield_names(string(), any(), any()) -> any().
xae_t21a_vfield_names(V, Fields, Acc) ->
    case (not (is_list(Fields) andalso Fields =/= [])) of
        true -> Acc;
        false ->
            Fnm = xae_t21a_spec_name(al_car(Fields)),
            xae_t21a_vfield_names(
                V,
                al_cdr(Fields),
                case (Fnm =:= "") of
                    true -> Acc;
                    false -> al_cons((V ++ "-" ++ Fnm), Acc)
                end
            )
    end.

%% Helper names a struct or data declaration `f` (head `hn`) binds, in the compiler's emission order (struct: `make-<s>`,
%% `<s>-p`, then each field's accessor and updater; data: `<t>-p`, then each variant's constructor, predicate and
%% accessors), its fields read as `xae-eval-defstruct` reads them (`xae-defstruct-raw-fields` under the header's type
%% parameters); nil for a malformed header or a type named like a newtype, whose redeclaration evaluation reports.
% local
% -spec xae_t21a_decl_names(string(), any(), any()) -> any().
xae_t21a_decl_names(Hn, F, Smap) ->
    Hdr = al_car(al_cdr(F)),
    H = xae_def_hdr_name(Hdr),
    Nm = case (H =:= nil orelse H =:= []) of
        true -> "";
        false -> string:lowercase(al_str(H))
    end,
    case ((Nm =:= "") orelse (not al_null(maps:get(al_sym(("__nt_base:" ++ Nm)), Smap, nil)))) of
        true -> nil;
        false -> case (Hn =:= "data") of
            true -> lists:reverse(xae_t21a_variant_names(al_cdr(al_cdr(F)), [(Nm ++ "-p")]));
            false -> Mp = xae_split_mod_prefix(Nm),
            Tps = case (is_list(Hdr) andalso Hdr =/= []) of
                true -> xae_collect_sym_strs(al_cdr(Hdr), nil);
                false -> nil
            end,
            lists:reverse(xae_t21a_field_names(
    Nm,
    xae_defstruct_raw_fields(al_cdr(al_cdr(F)), xae_tparam_set(Tps, #{}), Smap),
    [(Nm ++ "-p"), (al_car(Mp) ++ "make-" ++ al_cdr(Mp))]
))
        end
    end.

%% Global names top-level form `f` (head `hn`) binds other than newtype helpers: a `def` family name, or the helpers
%% of a struct or ADT declaration.
% local
% -spec xae_t21a_form_names(string(), any(), any()) -> any().
xae_t21a_form_names(Hn, F, Smap) ->
    case ((Hn =:= "def") orelse (Hn =:= "def-") orelse (Hn =:= "defun") orelse (Hn =:= "defun-local")) of
        true -> Nm = xae_def_hdr_name(al_car(al_cdr(F))),
        case (Nm =:= nil orelse Nm =:= []) of
            true -> nil;
            false -> [string:lowercase(al_str(Nm))]
        end;
        false -> case al_truthy(xae_t21a_carrier_p(F)) of
            true -> nil;
            false -> case ((Hn =:= "struct") orelse (Hn =:= "defstruct") orelse (Hn =:= "data")) of
                true -> xae_t21a_decl_names(Hn, F, Smap);
                false -> nil
            end
        end
    end.

%% Raises when one of `names` is a generated helper of map `hm`.
% local
% -spec xae_t21a_chk_names(any(), any()) -> boolean().
xae_t21a_chk_names(Names, Hm) ->
    case (not (is_list(Names) andalso Names =/= [])) of
        true -> true;
        false -> case maps:is_key(al_car(Names), Hm) of
            true -> xae_t21a_helper_clash(al_car(Names), maps:get(al_car(Names), Hm, nil));
            false -> xae_t21a_chk_names(al_cdr(Names), Hm)
        end
    end.

%% Checks every top-level form of `forms` (module wrappers removed, `progn` bodies spliced) against helper map `hm`.
% local
% -spec xae_t21a_chk_defs(any(), any(), any()) -> boolean().
xae_t21a_chk_defs(Forms, Hm, Smap) ->
    case (not (is_list(Forms) andalso Forms =/= [])) of
        true -> true;
        false ->
            F = al_car(Forms),
            Hn = case ((is_list(F) andalso F =/= []) andalso
                is_atom(al_car(F)) andalso
                (not al_null(al_car(F))) andalso
                al_pairp(al_cdr(F))) of
                true -> string:lowercase(al_str(al_car(F)));
                false -> ""
            end,
            case ((Hn =:= "__xa_mod_top") andalso al_pairp(al_cdr(al_cdr(F)))) of
                true -> xae_t21a_chk_defs(al_cons(al_nth(2, F), al_cdr(Forms)), Hm, Smap);
                false -> case ((Hn =:= "progn") andalso al_truthy(xae_proper_list_p(F))) of
                    true -> xae_t21a_chk_defs((al_cdr(F) ++ al_cdr(Forms)), Hm, Smap);
                    false -> _C = xae_t21a_chk_names(xae_t21a_form_names(Hn, F, Smap), Hm),
                    xae_t21a_chk_defs(al_cdr(Forms), Hm, Smap)
                end
            end
    end.

%% Rejects a program in which a generated newtype helper shares its name with another top-level definition (a `def`,
%% a struct or ADT helper, or another newtype's helper), like the compiler: compiled code erases every call of such a
%% name to the helper while its checker would type the call with the other definition. Every extern-c binding is then
%% checked against all defined functions (`xae-t21a-chk-externs`). `smap` is the finalized prescan.
% -spec xae_t21a_chk_helper_redefs(any(), any()) -> boolean().
xae_t21a_chk_helper_redefs(Forms, Smap) ->
    Nms = al_map_get_or(Smap, '__nt_names', nil),
    Hm = case (Nms =:= nil orelse Nms =:= []) of
        true -> #{};
        false -> xae_t21a_helper_map(lists:reverse(Nms), Smap, #{}, #{})
    end,
    _H = case (Nms =:= nil orelse Nms =:= []) of
        true -> true;
        false -> xae_t21a_chk_defs(Forms, Hm, Smap)
    end,
    xae_t21a_chk_externs(Forms, Hm, Smap).

%% Raises the compiler's `--out-obj` diagnostic for the first extern-c binding (source order) whose name a top-level
%% definition also takes, as FFI validation finds it among the defined functions: a `def`, a struct, ADT or newtype
%% helper (`hm`), or a public function of the embedded stdlib.
% local
% -spec xae_t21a_chk_externs(any(), any(), any()) -> boolean().
xae_t21a_chk_externs(Forms, Hm, Smap) ->
    Ext = al_at(xae_t21a_top_names(Forms, Smap, al_vec([nil, Hm]), nil), 0),
    case (Ext =:= nil orelse Ext =:= []) of
        true -> true;
        false ->
            xae_t21a_chk_extern_hits(
                lists:reverse(Ext),
                al_at(xae_t21a_top_names(Forms, Smap, al_vec([nil, Hm]), true), 1)
            )
    end.

%% Folds top-level `forms` (module wrappers removed, `progn` bodies spliced) into `#(externs defined)`: the extern-c
%% binding names, newest first, and (only when `defs-p`) the set of every other defined function name.
% local
% -spec xae_t21a_top_names(any(), any(), any(), boolean()) -> any().
xae_t21a_top_names(Forms, Smap, Acc, DefsP) ->
    case (not (is_list(Forms) andalso Forms =/= [])) of
        true -> Acc;
        false ->
            F = al_car(Forms),
            Hn = case ((is_list(F) andalso F =/= []) andalso
                is_atom(al_car(F)) andalso
                (not al_null(al_car(F))) andalso
                al_pairp(al_cdr(F))) of
                true -> string:lowercase(al_str(al_car(F)));
                false -> ""
            end,
            case ((Hn =:= "__xa_mod_top") andalso al_pairp(al_cdr(al_cdr(F)))) of
                true -> xae_t21a_top_names(al_cons(al_nth(2, F), al_cdr(Forms)), Smap, Acc, DefsP);
                false -> case ((Hn =:= "progn") andalso al_truthy(xae_proper_list_p(F))) of
                    true -> xae_t21a_top_names((al_cdr(F) ++ al_cdr(Forms)), Smap, Acc, DefsP);
                    false -> case ((Hn =:= "extern-c") andalso
                        is_atom(al_car(al_cdr(F))) andalso
                        (not al_null(al_car(al_cdr(F))))) of
                        true -> xae_t21a_top_names(
                            al_cdr(Forms),
                            Smap,
                            al_vec([al_cons(al_car(al_cdr(F)), al_at(Acc, 0)), al_at(Acc, 1)]),
                            DefsP
                        );
                        false -> case (not al_truthy(DefsP)) of
                            true -> xae_t21a_top_names(al_cdr(Forms), Smap, Acc, DefsP);
                            false -> xae_t21a_top_names(
                                al_cdr(Forms),
                                Smap,
                                al_vec([al_at(Acc, 0), xae_t21a_put_names(xae_t21a_form_names(Hn, F, Smap), al_at(Acc, 1))]),
                                DefsP
                            )
                        end
                    end
                end
            end
    end.

%% Adds each name of `names` to set `m`.
% local
xae_t21a_put_names(Names, M) ->
    case (not (is_list(Names) andalso Names =/= [])) of
        true -> M;
        false -> xae_t21a_put_names(al_cdr(Names), al_put(M, al_car(Names), true))
    end.

%% Raises for the first extern-c binding of `exts` named like a member of `defs` or a public stdlib function.
% local
% -spec xae_t21a_chk_extern_hits(any(), any()) -> boolean().
xae_t21a_chk_extern_hits(Exts, Defs) ->
    case (not (is_list(Exts) andalso Exts =/= [])) of
        true -> true;
        false -> case al_truthy(begin
            Low = string:lowercase(al_str(al_car(Exts))),
            case maps:is_key(Low, Defs) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    xae_t21a_std_fn_p(Low)
            end
        end) of
            true -> xae_raise(("FFI error: extern-c binding " ++ al_str(al_car(Exts)) ++ " collides with a defined function"));
            false -> xae_t21a_chk_extern_hits(al_cdr(Exts), Defs)
        end
    end.

%% True for a public function the compiler's embedded stdlib defines in every unit (the `src/xa_stdlib_embed.aln`
%% defuns without an `xa-` prefix), which FFI validation counts among the defined functions.
% local
% -spec xae_t21a_std_fn_p(string()) -> boolean().
xae_t21a_std_fn_p(Low) ->
    xae_t21a_str_in_p(
        Low,
        [
            "pvec-empty",
            "pvecp",
            "pvec-len",
            "pvec-ref",
            "pvec-set",
            "pvec-push",
            "map-get-or",
            "get-or",
            "vec-get-or",
            "pvec-get-or",
            "list-head-or",
            "try-parse-lisp"
        ]
    ).

%% Raises the compiler's `--out-obj` diagnostic when extern-c binding `aname` takes the name of a generated newtype
%% helper of the program (FFI validation finds every helper among the defined functions); returns t otherwise.
% -spec xae_t21a_chk_extern_name(any(), any()) -> boolean().
xae_t21a_chk_extern_name(Aname, Smap) ->
    case al_truthy(xae_t21a_helper_of_p(string:lowercase(al_str(Aname)), al_map_get_or(Smap, '__nt_names', nil), Smap)) of
        true -> xae_raise(("FFI error: extern-c binding " ++ al_str(Aname) ++ " collides with a defined function"));
        false -> true
    end.

%% True when lowercase name `h` is a generated helper of one of the newtype names `nms`.
% local
% -spec xae_t21a_helper_of_p(string(), any(), any()) -> boolean().
xae_t21a_helper_of_p(H, Nms, Smap) ->
    case (is_list(Nms) andalso Nms =/= []) of
        true ->
            case xae_t21a_str_in_p(H, xae_t21a_helper_names(al_car(Nms), Smap)) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    xae_t21a_helper_of_p(H, al_cdr(Nms), Smap)
            end;
        false -> nil
    end.

%% True when string `s` is an element of list `xs`.
% local
% -spec xae_t21a_str_in_p(string(), any()) -> boolean().
xae_t21a_str_in_p(S, Xs) ->
    case (is_list(Xs) andalso Xs =/= []) of
        true ->
            case (al_car(Xs) =:= S) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    xae_t21a_str_in_p(S, al_cdr(Xs))
            end;
        false -> nil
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

al_sym(S) when is_list(S) -> list_to_atom(S);
al_sym(A) when is_atom(A) -> A.

al_pairp([_ | _]) -> true;
al_pairp(_) -> false.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

