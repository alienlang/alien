% [Alien pure view (erlang) | 57 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xal_t21a_ntbase_p/1, xal_t21a_strip_ntbase/1, xal_t21a_flat_field/1, xal_t21a_present_p/2, xal_t21a_desugar/1, xal_t21a_with_ntrefs/3, xal_t21a_rw_ntbase/3, xal_t21a_field_ntref/3, xal_t21a_parse_nt_struct/5, xal_t21a_nt_srec_p/1, xal_t21a_resolve_tenv/2, xal_t21a_nt_guard_pred/1, xal_t21a_nt_kind_p/2, xal_t21a_ref_tenv/3, xal_t21a_emit_nt_aval/3, xal_t21a_nt_base_kind/3, xal_t21a_nt_cmp_kind_p/3, xal_t21a_nt_opt_inner_p/2, xal_t21a_pred_nt/2, xal_t21a_typed_pred/5, xal_t21a_nt_cmp_term/3]).

%% True when `f` is a raw `(newtype ...)` or `(macros/newtype ...)` declaration (or `<alias>/newtype`).
% local
% -spec xal_t21a_raw_head_p(any(), any()) -> boolean().
xal_t21a_raw_head_p(F, Aliases) ->
    case (is_list(F) andalso F =/= []) of
        true ->
            case al_truthy(xal_proper_list_p(F)) of
                true ->
                    case is_atom(al_car(F)) of
                        true ->
                            case (not al_null(al_car(F))) of
                                true ->
                                    begin
                                        H = string:lowercase(al_str(al_car(F))),
                                        ((H =:= "newtype") orelse
                                            (H =:= "macros/newtype") orelse
                                            ((not (Aliases =:= nil orelse Aliases =:= [])) andalso maps:is_key(H, Aliases)))
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% True when `ty` is an internal `(__xa_ntbase <base>)` newtype carrier marker.
% -spec xal_t21a_ntbase_p(any()) -> boolean().
xal_t21a_ntbase_p(Ty) ->
    case (is_list(Ty) andalso Ty =/= []) of
        true ->
            case al_truthy(xal_proper_list_p(Ty)) of
                true ->
                    ((xal_proper_list_len(Ty) =:= 2) andalso
                        is_atom(al_car(Ty)) andalso
                        (not al_null(al_car(Ty))) andalso
                        (string:lowercase(al_str(al_car(Ty))) =:= "__xa_ntbase"));
                false -> nil
            end;
        false -> nil
    end.

%% Extracts `(cons field base)` from a carrier field spec `(field (__xa_ntbase base))`,
%% `(field (__xa_ntbase base) pred ...)` (post-refinement-desugar shape), or parenthesized `((...))`.
% local
xal_t21a_carrier_field(F) ->
    case ((is_list(F) andalso F =/= []) andalso
        al_truthy(xal_proper_list_p(F)) andalso
        (xal_proper_list_len(F) =:= 3) andalso
        is_atom(al_car(F)) andalso
        ((al_car(F) =:= struct) orelse (al_car(F) =:= defstruct))) of
        true ->
            F2 = al_nth(2, F),
            Fld = case ((is_list(F2) andalso F2 =/= []) andalso
                al_truthy(xal_proper_list_p(F2)) andalso
                (xal_proper_list_len(F2) =:= 1) andalso
                al_pairp(al_car(F2))) of
                true -> al_car(F2);
                false -> F2
            end,
            Fln = case ((is_list(Fld) andalso Fld =/= []) andalso al_truthy(xal_proper_list_p(Fld))) of
                true -> xal_proper_list_len(Fld);
                false -> 0
            end,
            case ((Fln >= 2) andalso
                is_atom(al_car(Fld)) andalso
                (not al_null(al_car(Fld))) andalso
                al_truthy(xal_t21a_ntbase_p(al_car(al_cdr(Fld))))) of
                true ->
                    Inner = al_car(al_cdr(al_car(al_cdr(Fld)))),
                    case (Fln =:= 2) of
                        true -> al_cons(al_car(Fld), Inner);
                        false -> [al_car(Fld) | [Inner | al_cons('nt-b', xal_t12_subst_list(al_cdr(al_cdr(Fld)), al_car(Fld), 'nt-b', nil))]]
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Unwraps `(__xa_ntbase base)` (and any refinement wrapper) for trait-pass struct field scans.
xal_t21a_strip_ntbase(Ty) ->
    T1 = case al_truthy(xal_t21a_ntbase_p(Ty)) of
        true -> al_car(al_cdr(Ty));
        false -> Ty
    end,
    case al_truthy(xal_t12_refine_form_p(T1, nil)) of
        true -> al_car(T1);
        false -> T1
    end.

%% Unwraps `(__xa_ntbase ...)` inside a single flattened `(field type)` struct spec for trait-pass scans.
xal_t21a_flat_field(Fld) ->
    case ((is_list(Fld) andalso Fld =/= []) andalso
        al_truthy(xal_proper_list_p(Fld)) andalso
        (xal_proper_list_len(Fld) >= 2) andalso
        al_truthy(xal_t21a_ntbase_p(al_car(al_cdr(Fld))))) of
        true -> [al_car(Fld), xal_t21a_strip_ntbase(al_car(al_cdr(Fld)))];
        false -> Fld
    end.

%% True when `f` is a compiler `--macroexpand` newtype carrier `(struct hdr (field (__xa_ntbase base)))`.
% local
% -spec xal_t21a_carrier_p(any()) -> boolean().
xal_t21a_carrier_p(F) ->
    (not al_null(xal_t21a_carrier_field(F))).

%% Collects `"<alias>/newtype"` keys from `(import macros :as <alias>)` forms in the current scope.
% local
xal_t21a_macro_aliases(Forms, Acc) ->
    case (not (is_list(Forms) andalso Forms =/= [])) of
        true -> Acc;
        false ->
            F = al_car(Forms),
            xal_t21a_macro_aliases(
                al_cdr(Forms),
                case ((is_list(F) andalso F =/= []) andalso
                    al_truthy(xal_proper_list_p(F)) andalso
                    (xal_proper_list_len(F) >= 4) andalso
                    is_atom(al_car(F)) andalso
                    (string:lowercase(al_str(al_car(F))) =:= "import") andalso
                    is_atom(al_nth(1, F)) andalso
                    (string:lowercase(al_str(al_nth(1, F))) =:= "macros") andalso
                    is_atom(al_nth(2, F)) andalso
                    (string:lowercase(al_str(al_nth(2, F))) =:= ":as") andalso
                    is_atom(al_nth(3, F)) andalso
                    (not al_null(al_nth(3, F)))) of
                    true -> al_put(Acc, (string:lowercase(al_str(al_nth(3, F))) ++ "/newtype"), true);
                    false -> Acc
                end
            )
    end.

%% Fast-path scan: true when `forms` (top-level or directly inside any `(module ...)`) contains a newtype or carrier.
% -spec xal_t21a_present_p(any(), any()) -> boolean().
xal_t21a_present_p(Forms, Aliases) ->
    case (not (is_list(Forms) andalso Forms =/= [])) of
        true -> nil;
        false -> case (al_truthy(xal_t21a_raw_head_p(al_car(Forms), Aliases)) orelse
            al_truthy(xal_t21a_carrier_p(al_car(Forms)))) of
            true -> true;
            false -> case (al_pairp(al_car(Forms)) andalso
                al_truthy(xal_proper_list_p(al_car(Forms))) andalso
                (al_car(al_car(Forms)) =:= module) andalso
                al_pairp(al_cdr(al_car(Forms))) andalso
                al_truthy(begin
                    Mb = al_cdr(al_cdr(al_car(Forms))),
                    xal_t21a_present_p(Mb, xal_t21a_macro_aliases(Mb, Aliases))
                end)) of
                true -> true;
                false -> xal_t21a_present_p(al_cdr(Forms), Aliases)
            end
        end
    end.

%% Reserved type names that a newtype declaration cannot shadow.
% local
% -spec xal_t21a_reserved_type_p(string()) -> boolean().
xal_t21a_reserved_type_p(S) ->
    case xal_reserved_type_name_p(al_sym(S)) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            ((S =:= "or") orelse
                (S =:= "?") orelse
                (S =:= "tuple") orelse
                (S =:= "fn") orelse
                (S =:= "function") orelse
                (S =:= "record") orelse
                (S =:= "!record") orelse
                (S =:= "values") orelse
                (S =:= "dyn") orelse
                (S =:= "t") orelse
                (S =:= "nil") orelse
                (S =:= "_") orelse
                (S =:= "newtype"))
    end.

%% True for a valid newtype name symbol.
% local
% -spec xal_t21a_valid_type_name_p(any()) -> boolean().
xal_t21a_valid_type_name_p(S) ->
    case is_atom(S) of
        true ->
            case (not (S =:= nil orelse S =:= [])) of
                true ->
                    case (not (S =:= true)) of
                        true ->
                            begin
                                Low = string:lowercase(al_str(S)),
                                ((al_len(Low) > 0) andalso
                                    (not (al_at(Low, 0) =:= 58)) andalso
                                    (not (al_at(Low, 0) =:= 33)) andalso
                                    (not (al_at(Low, 0) =:= 38)) andalso
                                    (not al_truthy(xal_t21a_reserved_type_p(Low))))
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% True for a packed vector base name.
% local
% -spec xal_t21a_packed_vec_p(string()) -> boolean().
xal_t21a_packed_vec_p(S) ->
    ((S =:= "i64-vec") orelse
        (S =:= "f64-vec") orelse
        (S =:= "f32-vec") orelse
        (S =:= "i32-vec") orelse
        (S =:= "u8-vec")).

%% True for a `!`-prefixed FBIP container base name.
% local
% -spec xal_t21a_bang_base_p(string()) -> boolean().
xal_t21a_bang_base_p(Rest) ->
    case (Rest =:= "vec") of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (Rest =:= "map") of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    case (Rest =:= "strbuf") of
                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                        _ ->
                            case (Rest =:= "record") of
                                AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                _ ->
                                    xal_t21a_packed_vec_p(Rest)
                            end
                    end
            end
    end.

%% True for a valid newtype parameter: plain type variable `a` or effect variable `!e`.
% local
% -spec xal_t21a_valid_tparam_p(any()) -> boolean().
xal_t21a_valid_tparam_p(P) ->
    case is_atom(P) of
        true ->
            case (not (P =:= nil orelse P =:= [])) of
                true ->
                    case (not (P =:= true)) of
                        true ->
                            begin
                                Low = string:lowercase(al_str(P)),
                                case (al_len(Low) =:= 0) of
                                    true -> nil;
                                    false -> case (al_at(Low, 0) =:= 33) of
                                        true -> Rest = al_sub(Low, 1, al_len(Low)),
                                        ((al_len(Rest) > 0) andalso
                                            (not (Rest =:= "pure")) andalso
                                            (not (Rest =:= "unique")) andalso
                                            (not al_truthy(xal_t21a_bang_base_p(Rest))) andalso
                                            (not al_truthy(member(Rest, ["io", "fs", "fs-ro", "fs-rw", "net", "exec", "actors", "jit", "try", "dyn", "ffi"]))));
                                        false -> ((not (al_at(Low, 0) =:= 58)) andalso
                                            (not (al_at(Low, 0) =:= 38)) andalso
                                            (not al_truthy(xal_t21a_reserved_type_p(Low))))
                                    end
                                end
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Validates a non-empty list of newtype parameters with no duplicates.
% local
% -spec xal_t21a_chk_tparams(any(), any()) -> xal_respair().
xal_t21a_chk_tparams(Tps, Seen) ->
    case (Tps =:= nil orelse Tps =:= []) of
        true -> al_cons(true, true);
        false -> case (not (is_list(Tps) andalso Tps =/= [])) of
            true -> al_cons(nil, "newtype: invalid type header");
            false -> case (not al_truthy(xal_t21a_valid_tparam_p(al_car(Tps)))) of
                true -> al_cons(nil, ("newtype: invalid type parameter " ++ al_str(al_car(Tps))));
                false -> case maps:is_key(string:lowercase(al_str(al_car(Tps))), Seen) of
                    true -> al_cons(nil, ("newtype: duplicate type parameter " ++ al_str(al_car(Tps))));
                    false -> xal_t21a_chk_tparams(al_cdr(Tps), al_put(Seen, string:lowercase(al_str(al_car(Tps))), true))
                end
            end
        end
    end.

%% Validates a newtype header `Name` or `(Name tparam ...)`, returning `(cons t (cons name tparams))`.
% local
% -spec xal_t21a_chk_hdr(any()) -> xal_respair().
xal_t21a_chk_hdr(Hdr) ->
    case is_atom(Hdr) of
        true -> case al_truthy(xal_t21a_valid_type_name_p(Hdr)) of
            true -> [true | [Hdr]];
            false -> al_cons(nil, ("newtype: invalid type name " ++ al_str(Hdr)))
        end;
        false -> case ((is_list(Hdr) andalso Hdr =/= []) andalso al_truthy(xal_proper_list_p(Hdr))) of
            true -> case (not al_truthy(xal_t21a_valid_type_name_p(al_car(Hdr)))) of
                true -> al_cons(nil, ("newtype: invalid type name " ++ al_str(al_car(Hdr))));
                false -> case al_null(al_cdr(Hdr)) of
                    true -> al_cons(nil, ("newtype: generic type header expects at least 1 type parameter " ++ al_str(Hdr)));
                    false -> xal_let_ok(
                        (a__ok(xal_t21a_chk_tparams(al_cdr(Hdr), #{})))(),
                        [true | al_cons(al_car(Hdr), al_cdr(Hdr))]
                    )
                end
            end;
            false -> al_cons(nil, ("newtype: invalid type header " ++ al_str(Hdr)))
        end
    end.

%% Validates the surface base type expression of a newtype declaration.
% local
% -spec xal_t21a_chk_base(any()) -> xal_respair().
xal_t21a_chk_base(Base) ->
    case (is_atom(Base) andalso (not (Base =:= nil orelse Base =:= [])) andalso (not (Base =:= true))) of
        true -> Low = string:lowercase(al_str(Base)),
        case ((al_at(Low, 0) =:= 33) andalso
            (not ((al_len(Low) > 1) andalso al_truthy(xal_t21a_bang_base_p(al_sub(Low, 1, al_len(Low))))))) of
            true -> al_cons(nil, ("newtype: invalid base type " ++ al_str(Base)));
            false -> al_cons(true, Base)
        end;
        false -> case ((is_list(Base) andalso Base =/= []) andalso
            al_truthy(xal_proper_list_p(Base)) andalso
            (not al_null(al_car(Base)))) of
            true -> al_cons(true, Base);
            false -> al_cons(nil, ("newtype: invalid base type " ++ al_str(Base)))
        end
    end.

%% Validates the field name of a newtype declaration (rejecting `p`, `_`, keywords, booleans).
% local
% -spec xal_t21a_chk_field(any()) -> xal_respair().
xal_t21a_chk_field(Fld) ->
    case (is_atom(Fld) andalso
        (not (Fld =:= nil orelse Fld =:= [])) andalso
        (not (Fld =:= true)) andalso
        al_truthy(begin
            Low = string:lowercase(al_str(Fld)),
            ((al_len(Low) > 0) andalso
                (not (Low =:= "p")) andalso
                (not (Low =:= "_")) andalso
                (not (al_at(Low, 0) =:= 58)) andalso
                (not (al_at(Low, 0) =:= 33)) andalso
                (not (al_at(Low, 0) =:= 38)))
        end)) of
        true -> al_cons(true, Fld);
        false -> al_cons(nil, ("newtype: invalid field name " ++ al_str(Fld)))
    end.

%% Rejects any newtype header type parameter used as a vector length index in `base` (message 17).
% local
% -spec xal_t21a_chk_no_len_param(any(), any()) -> xal_respair().
xal_t21a_chk_no_len_param(Stk, TpSet) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> al_cons(true, true);
        false -> case al_pairp(al_car(Stk)) of
            true -> E = al_car(Stk),
            case (al_truthy(xal_proper_list_p(E)) andalso is_atom(al_car(E)) andalso (not al_null(al_car(E)))) of
                true ->
                    H = xal_unbang_type_str(al_car(E)),
                    Ln = xal_proper_list_len(E),
                    case (((H =:= "vec") orelse (H =:= "vector")) andalso
                        (Ln =:= 3) andalso
                        is_atom(al_nth(2, E)) andalso
                        maps:is_key(string:lowercase(al_str(al_nth(2, E))), TpSet)) of
                        true -> al_cons(nil, ("newtype: length parameter " ++ al_str(al_nth(2, E)) ++ " is not supported in a newtype header"));
                        false -> case (al_truthy(xal_t21a_packed_vec_p(H)) andalso
                            (Ln =:= 2) andalso
                            is_atom(al_nth(1, E)) andalso
                            maps:is_key(string:lowercase(al_str(al_nth(1, E))), TpSet)) of
                            true -> al_cons(nil, ("newtype: length parameter " ++ al_str(al_nth(1, E)) ++ " is not supported in a newtype header"));
                            false -> xal_t21a_chk_no_len_param(xal_append_fast(al_cdr(E), al_cdr(Stk)), TpSet)
                        end
                    end;
                false -> xal_t21a_chk_no_len_param([al_car(E) | al_cons(al_cdr(E), al_cdr(Stk))], TpSet)
            end;
            false -> xal_t21a_chk_no_len_param(al_cdr(Stk), TpSet)
        end
    end.

%% Builds a lowercase string set from a list of parameter symbols.
% local
xal_t21a_sym_set(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false -> xal_t21a_sym_set(al_cdr(Xs), al_put(Acc, string:lowercase(al_str(al_car(Xs))), true))
    end.

%% Strips a leading `!` uniqueness sigil from an affine newtype base type so Lean models its pure value.
% local
xal_t21a_strip_affine_base(Base) ->
    case (is_atom(Base) andalso (not (Base =:= nil orelse Base =:= []))) of
        true -> S = string:lowercase(al_str(Base)),
        case ((al_len(S) > 1) andalso
            (al_at(S, 0) =:= 33) andalso
            al_truthy(xal_t21a_bang_base_p(al_sub(S, 1, al_len(S))))) of
            true -> al_sym(al_sub(al_str(Base), 1, al_len(al_str(Base))));
            false -> Base
        end;
        false -> case ((is_list(Base) andalso Base =/= []) andalso
            al_truthy(xal_proper_list_p(Base)) andalso
            is_atom(al_car(Base)) andalso
            (not al_null(al_car(Base)))) of
            true -> S_1 = string:lowercase(al_str(al_car(Base))),
            case ((al_len(S_1) > 1) andalso
                (al_at(S_1, 0) =:= 33) andalso
                al_truthy(xal_t21a_bang_base_p(al_sub(S_1, 1, al_len(S_1))))) of
                true -> al_cons(al_sym(al_sub(al_str(al_car(Base)), 1, al_len(al_str(al_car(Base))))), al_cdr(Base));
                false -> Base
            end;
            false -> Base
        end
    end.

%% Parses either a raw `(newtype hdr base [field])` or carrier `(struct hdr (field (__xa_ntbase base)))`
%% into `(cons t (vec name tparams hdr base field))`, or `(cons nil err)`.
% local
% -spec xal_t21a_parse_decl(any()) -> xal_respair().
xal_t21a_parse_decl(F) ->
    Cf = xal_t21a_carrier_field(F),
    IsCar = (not (Cf =:= nil orelse Cf =:= [])),
    Ln = xal_proper_list_len(F),
    case ((not al_truthy(IsCar)) andalso (not ((Ln =:= 3) orelse (Ln =:= 4)))) of
        true -> al_cons(nil, "newtype: expected (newtype Name BaseType [field-name])");
        false ->
            Hdr = al_nth(1, F),
            Base = case al_truthy(IsCar) of
                true -> al_cdr(Cf);
                false -> al_nth(2, F)
            end,
            Fld = case al_truthy(IsCar) of
                true -> al_car(Cf);
                false -> case (Ln =:= 4) of
                    true -> al_nth(3, F);
                    false -> val
                end
            end,
            xal_t21a_check_decl(Hdr, Base, Fld)
    end.

%% Validates parsed newtype components (header, base, field, no length params) and returns `(cons t decl-vec)`.
% local
% -spec xal_t21a_check_decl(any(), any(), any()) -> xal_respair().
xal_t21a_check_decl(Hdr, Base, Fld) ->
    xal_let_ok(
        (hp(xal_t21a_chk_hdr(Hdr)))(a__b(xal_t21a_chk_base(Base)), a__f(xal_t21a_chk_field(Fld)), a__l(xal_t21a_chk_no_len_param([Base], xal_t21a_sym_set(al_cdr(hp), #{})))),
        al_cons(true, al_vec([al_car(hp), al_cdr(hp), Hdr, xal_t21a_strip_affine_base(Base), Fld]))
    ).

%% Strips refinement wrapper `(Base binder pred ...)` to inspect the head type symbol.
% local
xal_t21a_unrefine(Base) ->
    case al_truthy(xal_t12_refine_form_p(Base, nil)) of
        true -> al_car(Base);
        false -> Base
    end.

%% Walks local newtype chains to detect cyclic declarations.
% local
% -spec xal_t21a_check_cycle_one(string(), #{string() => any()}, list(string())) -> xal_respair().
xal_t21a_check_cycle_one(Nm, Ntmap, Vis) ->
    case al_truthy(member(Nm, Vis)) of
        true -> al_cons(nil, ("newtype: cyclic newtype definition " ++ string_join(lists:reverse(al_cons(Nm, Vis)), " -> ")));
        false ->
            D = maps:get(Nm, Ntmap, nil),
            Base = xal_t21a_unrefine(al_at(D, 3)),
            Bhead = case (is_atom(Base) andalso (not (Base =:= nil orelse Base =:= []))) of
                true -> string:lowercase(al_str(Base));
                false -> case ((is_list(Base) andalso Base =/= []) andalso
                    is_atom(al_car(Base)) andalso
                    (not al_null(al_car(Base)))) of
                    true -> string:lowercase(al_str(al_car(Base)));
                    false -> ""
                end
            end,
            case ((al_len(Bhead) > 0) andalso maps:is_key(Bhead, Ntmap)) of
                true -> xal_t21a_check_cycle_one(Bhead, Ntmap, al_cons(Nm, Vis));
                false -> al_cons(true, Base)
            end
    end.

%% Checks every declared newtype in `names` for cycles.
% local
% -spec xal_t21a_check_cycles(any(), any()) -> xal_respair().
xal_t21a_check_cycles(Names, Ntmap) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> al_cons(true, true);
        false ->
            xal_let_ok(
                (a__ok(xal_t21a_check_cycle_one(al_car(Names), Ntmap, nil)))(),
                xal_t21a_check_cycles(al_cdr(Names), Ntmap)
            )
    end.

%% Strips `&` or `!` from a type naming a declared newtype in `ntmap` (parameter/return annotations).
% local
xal_t21a_erase_nt_type(Ty, Ntmap) ->
    case (is_atom(Ty) andalso (not (Ty =:= nil orelse Ty =:= []))) of
        true -> S = string:lowercase(al_str(Ty)),
        case ((al_len(S) > 1) andalso
            ((al_at(S, 0) =:= 38) orelse (al_at(S, 0) =:= 33)) andalso
            maps:is_key(al_sub(S, 1, al_len(S)), Ntmap)) of
            true -> al_sym(al_sub(al_str(Ty), 1, al_len(al_str(Ty))));
            false -> Ty
        end;
        false -> case ((is_list(Ty) andalso Ty =/= []) andalso al_truthy(xal_proper_list_p(Ty))) of
            true -> Hd = al_car(Ty),
            case (is_atom(Hd) andalso (not (Hd =:= nil orelse Hd =:= []))) of
                true ->
                    S_1 = string:lowercase(al_str(Hd)),
                    case ((al_len(S_1) > 1) andalso
                        ((al_at(S_1, 0) =:= 38) orelse (al_at(S_1, 0) =:= 33)) andalso
                        maps:is_key(al_sub(S_1, 1, al_len(S_1)), Ntmap)) of
                        true -> al_cons(al_sym(al_sub(al_str(Hd), 1, al_len(al_str(Hd)))), xal_t21a_erase_nt_types(al_cdr(Ty), Ntmap, nil));
                        false -> al_cons(Hd, xal_t21a_erase_nt_types(al_cdr(Ty), Ntmap, nil))
                    end;
                false -> Ty
            end;
            false -> Ty
        end
    end.

%% Maps `xal-t21a-erase-nt-type` over a list of type expressions.
% local
xal_t21a_erase_nt_types(Xs, Ntmap, Acc) ->
    case (not (is_list(Xs) andalso Xs =/= [])) of
        true -> lists:reverse(Acc);
        false -> xal_t21a_erase_nt_types(al_cdr(Xs), Ntmap, al_cons(xal_t21a_erase_nt_type(al_car(Xs), Ntmap), Acc))
    end.

%% Erases `&N`/`!N` in a `def`/`def-` parameter list.
% local
xal_t21a_erase_params(Ps, Ntmap, Acc) ->
    case (not (is_list(Ps) andalso Ps =/= [])) of
        true -> xal_t18c_lean_rev_tail(Acc, Ps);
        false ->
            P = al_car(Ps),
            xal_t21a_erase_params(
                al_cdr(Ps),
                Ntmap,
                al_cons(case ((is_list(P) andalso P =/= []) andalso al_pairp(al_cdr(P))) of
                    true -> [al_car(P) | al_cons(xal_t21a_erase_nt_type(al_car(al_cdr(P)), Ntmap), al_cdr(al_cdr(P)))];
                    false -> P
                end, Acc)
            )
    end.

%% Erases `&N`/`!N` in a `def`/`def-` return type annotation.
% local
xal_t21a_erase_ret(Rest, Ntmap) ->
    case ((is_list(Rest) andalso Rest =/= []) andalso
        is_atom(al_car(Rest)) andalso
        (string:lowercase(al_str(al_car(Rest))) =:= "->") andalso
        al_pairp(al_cdr(Rest))) of
        true -> [al_car(Rest) | al_cons(xal_t21a_erase_nt_type(al_car(al_cdr(Rest)), Ntmap), al_cdr(al_cdr(Rest)))];
        false -> Rest
    end.

%% Applies `&N`/`!N` erasure to one sibling `def`/`def-` form when newtypes exist in scope.
% local
xal_t21a_erase_form(F, Ntmap) ->
    case (al_len(Ntmap) =:= 0) of
        true -> F;
        false -> case (not ((is_list(F) andalso F =/= []) andalso
            al_truthy(xal_proper_list_p(F)) andalso
            is_atom(al_car(F)) andalso
            (not al_null(al_car(F))) andalso
            al_pairp(al_cdr(F)))) of
            true -> F;
            false -> H = string:lowercase(al_str(al_car(F))),
            case (((H =:= "def") orelse (H =:= "def-") orelse (H =:= "defun") orelse (H =:= "defun-local")) andalso
                al_pairp(al_cdr(al_cdr(F)))) of
                true -> [al_car(F) | [al_car(al_cdr(F)) | al_cons(xal_t21a_erase_params(al_nth(2, F), Ntmap, nil), xal_t21a_erase_ret(al_cdr(al_cdr(al_cdr(F))), Ntmap))]];
                false -> F
            end
        end
    end.

%% First pass over a scope collecting and validating every newtype / carrier declaration.
% local
% -spec xal_t21a_collect_scope(any(), any(), any(), any()) -> xal_respair().
xal_t21a_collect_scope(Forms, Aliases, Ntmap, Order) ->
    case (not (is_list(Forms) andalso Forms =/= [])) of
        true -> al_cons(true, al_vec([Ntmap, lists:reverse(Order)]));
        false ->
            F = al_car(Forms),
            case (al_truthy(xal_t21a_raw_head_p(F, Aliases)) orelse al_truthy(xal_t21a_carrier_p(F))) of
                true ->
                    xal_let_ok(
                        (d(xal_t21a_parse_decl(F)))(),
                        begin
                            Nlow = string:lowercase(al_str(al_at(d, 0))),
                            xal_t21a_collect_scope(al_cdr(Forms), Aliases, al_put(Ntmap, Nlow, d), al_cons(Nlow, Order))
                        end
                    );
                false -> xal_t21a_collect_scope(al_cdr(Forms), Aliases, Ntmap, Order)
            end
    end.

%% Second pass over a scope rewriting each newtype into its canonical carrier `(struct hdr (fld (__xa_ntbase base)))`.
% local
% -spec xal_t21a_rewrite_scope(any(), any(), any(), any()) -> xal_respair().
xal_t21a_rewrite_scope(Forms, Aliases, Ntmap, Acc) ->
    case (not (is_list(Forms) andalso Forms =/= [])) of
        true -> al_cons(true, lists:reverse(Acc));
        false ->
            F = al_car(Forms),
            case (al_truthy(xal_t21a_raw_head_p(F, Aliases)) orelse al_truthy(xal_t21a_carrier_p(F))) of
                true -> xal_let_ok(
                    (d(xal_t21a_parse_decl(F)))(),
                    begin
                        Carrier = [struct, al_at(d, 2), [al_at(d, 4), [al_sym("__xa_ntbase"), al_at(d, 3)]]],
                        xal_t21a_rewrite_scope(al_cdr(Forms), Aliases, Ntmap, al_cons(Carrier, Acc))
                    end
                );
                false -> case ((is_list(F) andalso F =/= []) andalso
                    al_truthy(xal_proper_list_p(F)) andalso
                    (al_car(F) =:= module) andalso
                    al_pairp(al_cdr(F))) of
                    true -> xal_let_ok(
                        (mb2(xal_t21a_desugar_scope(al_cdr(al_cdr(F)), xal_t21a_macro_aliases(al_cdr(al_cdr(F)), Aliases))))(),
                        xal_t21a_rewrite_scope(
                            al_cdr(Forms),
                            Aliases,
                            Ntmap,
                            al_cons([module | al_cons(al_car(al_cdr(F)), mb2)], Acc)
                        )
                    );
                    false -> case ((is_list(F) andalso F =/= []) andalso
                        al_truthy(xal_proper_list_p(F)) andalso
                        is_atom(al_car(F)) andalso
                        (string:lowercase(al_str(al_car(F))) =:= "__xa_newtype_meta")) of
                        true -> xal_t21a_rewrite_scope(al_cdr(Forms), Aliases, Ntmap, Acc);
                        false -> xal_t21a_rewrite_scope(al_cdr(Forms), Aliases, Ntmap, al_cons(xal_t21a_erase_form(F, Ntmap), Acc))
                    end
                end
            end
    end.

%% Normalizes all newtype declarations and carriers within one scope (top-level or module body).
% local
% -spec xal_t21a_desugar_scope(any(), any()) -> xal_respair().
xal_t21a_desugar_scope(Forms, Aliases) ->
    xal_let_ok(
        (col(xal_t21a_collect_scope(Forms, Aliases, #{}, nil)))(a__cyc(xal_t21a_check_cycles(al_at(col, 1), al_at(col, 0)))),
        xal_t21a_rewrite_scope(Forms, Aliases, al_at(col, 0), nil)
    ).

%% Top-level Wave-T21 Pillar A normalization pass for alien-lean: fast-paths when no newtype or carrier is present.
% -spec xal_t21a_desugar(any()) -> xal_respair().
xal_t21a_desugar(Forms) ->
    Aliases = xal_t21a_macro_aliases(Forms, #{}),
    case (not al_truthy(xal_t21a_present_p(Forms, Aliases))) of
        true -> al_cons(true, Forms);
        false -> xal_t21a_desugar_scope(Forms, Aliases)
    end.

%% Extracts `(vec acc-sym binder preds)` from a refined newtype carrier `(struct Name (fld (__xa_ntbase (Base b p ...))))`.
% local
xal_t21a_collect_nt_refs_loop(Forms, Amap, Tmap, Acc) ->
    case (not (is_list(Forms) andalso Forms =/= [])) of
        true -> Acc;
        false ->
            F = al_car(Forms),
            Cf = xal_t21a_carrier_field(F),
            case (Cf =:= nil orelse Cf =:= []) of
                true -> xal_t21a_collect_nt_refs_loop(al_cdr(Forms), Amap, Tmap, Acc);
                false ->
                    Hdr = xal_parse_type_header(al_car(al_cdr(F))),
                    case ((Hdr =:= nil orelse Hdr =:= []) orelse (not al_null(al_at(Hdr, 1)))) of
                        true -> xal_t21a_collect_nt_refs_loop(al_cdr(Forms), Amap, Tmap, Acc);
                        false ->
                            Sn = al_at(Hdr, 0),
                            Fld = al_car(Cf),
                            Base = al_cdr(Cf),
                            R = xal_t12_rw_field_type(Base, Amap, Tmap),
                            case (al_null(al_at(R, 0)) orelse al_null(al_at(R, 2))) of
                                true -> xal_t21a_collect_nt_refs_loop(al_cdr(Forms), Amap, Tmap, Acc);
                                false ->
                                    AccSym = xal_struct_op_sym_get(Sn, Fld),
                                    xal_t21a_collect_nt_refs_loop(
                                        al_cdr(Forms),
                                        Amap,
                                        Tmap,
                                        al_put(Acc, Sn, al_vec([AccSym, al_at(R, 2), al_at(R, 3)]))
                                    )
                            end
                    end
            end
    end.

%% Attaches the map of refined newtype invariants under `'__xal_t21a_ntrefs` in `amap` for `xal-t12-pass-decls`.
xal_t21a_with_ntrefs(Forms, Amap, Tmap) ->
    Ntrefs = xal_t21a_collect_nt_refs_loop(Forms, Amap, Tmap, #{}),
    case (al_len(Ntrefs) =:= 0) of
        true -> Amap;
        false -> al_put(Amap, '__xal_t21a_ntrefs', Ntrefs)
    end.

%% Rewrites a carrier field type `(__xa_ntbase Base)` via `xal-t12-rw-field-type`, preserving the `__xa_ntbase` wrapper.
xal_t21a_rw_ntbase(Ty, Amap, Tmap) ->
    R = xal_t12_rw_field_type(al_car(al_cdr(Ty)), Amap, Tmap),
    case al_null(al_at(R, 0)) of
        true -> R;
        false -> al_vec([ok, [al_sym("__xa_ntbase"), al_at(R, 1)], al_at(R, 2), al_at(R, 3)])
    end.

%% Propagates a refined newtype's invariant onto a struct/ADT field typed `Port` or `(? Port)`.
%% Returns `(vec 'ok ty b preds)` when `ty` names a refined newtype in `amap`, or nil otherwise.
xal_t21a_field_ntref(Ty, Amap, B) ->
    Ntrefs = case (Amap =:= nil orelse Amap =:= []) of
        true -> nil;
        false -> al_map_get_or(Amap, '__xal_t21a_ntrefs', nil)
    end,
    case (Ntrefs =:= nil orelse Ntrefs =:= []) of
        true -> nil;
        false -> case (is_atom(Ty) andalso maps:is_key(Ty, Ntrefs)) of
            true -> Ent = maps:get(Ty, Ntrefs, nil),
            al_vec([ok, Ty, B, xal_t12_subst_list(al_at(Ent, 2), al_at(Ent, 1), [al_at(Ent, 0), B], nil)]);
            false -> case ((is_list(Ty) andalso Ty =/= []) andalso
                al_truthy(xal_proper_list_p(Ty)) andalso
                (xal_proper_list_len(Ty) =:= 2) andalso
                is_atom(al_car(Ty)) andalso
                (string:lowercase(al_str(al_car(Ty))) =:= "?") andalso
                is_atom(al_car(al_cdr(Ty))) andalso
                maps:is_key(al_car(al_cdr(Ty)), Ntrefs)) of
                true -> Ent_1 = maps:get(al_car(al_cdr(Ty)), Ntrefs, nil),
                Ps = xal_t12_subst_list(al_at(Ent_1, 2), al_at(Ent_1, 1), [al_at(Ent_1, 0), B], nil),
                al_vec([ok, Ty, B, [['if', [null, B], true, xal_t12_conj(Ps)]]]);
                false -> nil
            end
        end
    end.

%% Parses a 1-field newtype carrier `(struct sn (fld (__xa_ntbase base)))` into an 8-slot `srec` whose slot 7
%% marks it as a newtype holding `(cons base nil)` (resolved to `(cons erased-base guard-pred)` once `smap` is built).
xal_t21a_parse_nt_struct(Sn, Raw, Tparams, Eparams, AllParams) ->
    case ((is_list(Raw) andalso Raw =/= []) andalso
        al_null(al_cdr(Raw)) andalso
        al_pairp(al_car(Raw)) andalso
        al_truthy(xal_proper_list_p(al_car(Raw))) andalso
        (xal_proper_list_len(al_car(Raw)) =:= 2) andalso
        is_atom(al_car(al_car(Raw))) andalso
        (not al_null(al_car(al_car(Raw)))) andalso
        al_truthy(xal_t21a_ntbase_p(al_car(al_cdr(al_car(Raw)))))) of
        true ->
            Fld = al_car(al_car(Raw)),
            Base = al_car(al_cdr(al_car(al_cdr(al_car(Raw))))),
            al_vec([Sn, [Fld], [Base], true, Tparams, Eparams, AllParams, [Base]]);
        false -> nil
    end.

%% True when a parsed struct descriptor `srec` represents a Wave-T21 Pillar A newtype.
% -spec xal_t21a_nt_srec_p(any()) -> boolean().
xal_t21a_nt_srec_p(Srec) ->
    ((is_tuple(Srec) andalso element(1, Srec) =:= al_vec) andalso
        (al_len(Srec) >= 8) andalso
        (not al_null(al_at(Srec, 7)))).

%% Follows a chain of newtype `srec`s in `smap` to obtain the final erased base type.
% local
% -spec xal_t21a_erased_base(any(), any(), integer()) -> any().
xal_t21a_erased_base(Ty, Smap, Depth) ->
    case (Depth =< 0) of
        true -> Ty;
        false -> case (is_atom(Ty) andalso
            (not (Smap =:= nil orelse Smap =:= [])) andalso
            maps:is_key(Ty, Smap) andalso
            al_truthy(xal_t21a_nt_srec_p(maps:get(Ty, Smap, nil)))) of
            true -> xal_t21a_erased_base(al_car(al_at(maps:get(Ty, Smap, nil), 7)), Smap, al_wrap((Depth - 1)));
            false -> case ((is_list(Ty) andalso Ty =/= []) andalso
                al_truthy(xal_proper_list_p(Ty)) andalso
                is_atom(al_car(Ty)) andalso
                (not (Smap =:= nil orelse Smap =:= [])) andalso
                maps:is_key(al_car(Ty), Smap) andalso
                al_truthy(xal_t21a_nt_srec_p(maps:get(al_car(Ty), Smap, nil)))) of
                true -> Sr = maps:get(al_car(Ty), Smap, nil),
                Bt = al_car(al_at(Sr, 7)),
                Tps = al_at(Sr, 4),
                case (is_atom(Bt) andalso (not al_null(member(Bt, Tps)))) of
                    true -> any;
                    false -> xal_t21a_erased_base(Bt, Smap, al_wrap((Depth - 1)))
                end;
                false -> Ty
            end
        end
    end.

%% Resolves one newtype `srec`'s slot 7 to `(cons erased-base guard-pred-str)` using the full `smap`/`dmap`.
%% Uses `xal-aval-union-member-pred` so non-`any` bases (`bool`, `fn`, `struct`, `data`, unknown) never fall back to `true`.
% local
xal_t21a_resolve_srec(Srec, Smap, Dmap) ->
    case (not al_truthy(xal_t21a_nt_srec_p(Srec))) of
        true -> Srec;
        false ->
            Tparams = al_at(Srec, 4),
            RawB = al_car(al_at(Srec, 7)),
            Eb = case (is_atom(RawB) andalso (not al_null(member(RawB, Tparams)))) of
                true -> any;
                false -> xal_t21a_erased_base(RawB, Smap, 32)
            end,
            TenvS = al_vec([Smap, Dmap, nil, nil, Tparams]),
            GpStr = xal_aval_union_member_pred(Eb, TenvS),
            al_vec([
                al_at(Srec, 0),
                al_at(Srec, 1),
                al_at(Srec, 2),
                al_at(Srec, 3),
                al_at(Srec, 4),
                al_at(Srec, 5),
                al_at(Srec, 6),
                al_cons(Eb, GpStr)
            ])
    end.

%% Updates every newtype `srec` in `smap` with its resolved `(erased-base . guard-pred)`.
% local
xal_t21a_resolve_smap_loop(Ks, Smap0, Dmap, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Acc;
        false ->
            K = al_car(Ks),
            xal_t21a_resolve_smap_loop(
                al_cdr(Ks),
                Smap0,
                Dmap,
                al_put(Acc, K, xal_t21a_resolve_srec(maps:get(K, Smap0, nil), Smap0, Dmap))
            )
    end.

%% Updates every newtype `(cons 'struct srec)` entry in `tdecls` to match the resolved `smap`.
% local
xal_t21a_resolve_tdecls_loop(Tdecls, Smap, Acc) ->
    case (Tdecls =:= nil orelse Tdecls =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Td = al_car(Tdecls),
            xal_t21a_resolve_tdecls_loop(
                al_cdr(Tdecls),
                Smap,
                al_cons(case ((al_car(Td) =:= struct) andalso al_truthy(xal_t21a_nt_srec_p(al_cdr(Td)))) of
                    true -> al_cons(struct, maps:get(al_at(al_cdr(Td), 0), Smap, nil));
                    false -> Td
                end, Acc)
            )
    end.

%% Resolves all newtype `srec`s in `(values tdecls tenv)` after `xal-collect-parsed-loop`.
xal_t21a_resolve_tenv(Tdecls, Tenv0) ->
    Smap0 = al_at(Tenv0, 0),
    Dmap = al_at(Tenv0, 1),
    Smap1 = xal_t21a_resolve_smap_loop(maps:keys(Smap0), Smap0, Dmap, #{}),
    Tdecls1 = xal_t21a_resolve_tdecls_loop(Tdecls, Smap1, nil),
    Tenv1 = al_vec([Smap1, Dmap, al_at(Tenv0, 2), al_at(Tenv0, 3)]),
    {values, Tdecls1, Tenv1}.

%% Returns the erased-base `AVal -> Bool` guard predicate for a newtype `srec` (never `aIsRawStruct`/`aIsBoxedStruct`).
% -spec xal_t21a_nt_guard_pred(any()) -> string().
xal_t21a_nt_guard_pred(Srec) ->
    Info = al_at(Srec, 7),
    case ((is_list(Info) andalso Info =/= []) andalso is_list(al_cdr(Info))) of
        true -> al_cdr(Info);
        false -> "(aIsUnmodelledTag \"unknown\")"
    end.

%% True when internal kind `k` denotes a declared Wave-T21A newtype `(list 'struct Name nil)` in `smap`.
% -spec xal_t21a_nt_kind_p(any(), any()) -> boolean().
xal_t21a_nt_kind_p(K, Smap) ->
    case (is_list(K) andalso K =/= []) of
        true ->
            case (al_car(K) =:= struct) of
                true ->
                    case al_pairp(al_cdr(K)) of
                        true ->
                            case (not (Smap =:= nil orelse Smap =:= [])) of
                                true ->
                                    case maps:is_key(al_car(al_cdr(K)), Smap) of
                                        true ->
                                            xal_t21a_nt_srec_p(maps:get(al_car(al_cdr(K)), Smap, nil));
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

%% Builds the type environment for translating a refined ADT variant field predicate over a newtype `base`.
xal_t21a_ref_tenv(Base, Smap, Dmap) ->
    al_vec([
        Smap,
        Dmap,
        nil,
        case al_truthy(xal_t21a_nt_kind_p(Base, Smap)) of
            true -> xal_reg_struct_ops(maps:get(al_car(al_cdr(Base)), Smap, nil), #{});
            false -> nil
        end
    ]).

%% Emits the erased untyped `AVal` helper definitions (`make_<n>`, `<n>_p`, `<n>_<field>`, `<n>_with_<field>`)
%% for a newtype `srec`, using guarded identities and the erased base's representation predicate (zero `AVal.rawStruct`).
% -spec xal_t21a_emit_nt_aval(any(), any(), any()) -> string().
xal_t21a_emit_nt_aval(Srec, Smap, Dmap) ->
    Sn = al_at(Srec, 0),
    Fld = al_car(al_at(Srec, 1)),
    Tparams = al_at(Srec, 4),
    Info = al_at(Srec, 7),
    Eb = case (is_list(Info) andalso Info =/= []) of
        true -> al_car(Info);
        false -> al_car(al_at(Srec, 2))
    end,
    TenvS = al_vec([Smap, Dmap, nil, nil, Tparams]),
    MkLname = xal_lean_ident(xal_struct_op_sym_make(Sn)),
    PLname = xal_lean_ident(xal_struct_op_sym_pred(Sn)),
    ALname = xal_lean_ident(xal_struct_op_sym_get(Sn, Fld)),
    ULname = xal_lean_ident(xal_struct_op_sym_set(Sn, Fld)),
    Fvar = xal_lean_var(Fld),
    MkBody = xal_aval_wrap_val_guard(Eb, Fvar, Fvar, TenvS, nil),
    AccBody = xal_aval_wrap_val_guard(Eb, "v", "v", TenvS, nil),
    UInner = xal_aval_wrap_val_guard(Eb, "nv", "nv", TenvS, nil),
    UBody = xal_aval_wrap_val_guard(Eb, "v", UInner, TenvS, nil),
    VParam = case (UBody =:= UInner) of
        true -> "(_v : AVal)";
        false -> "(v : AVal)"
    end,
    Gpred = xal_aval_union_member_pred(Eb, TenvS),
    MkDef = ("@[simp] def " ++ MkLname ++ " (" ++ Fvar ++ " : AVal) : AVal := " ++ MkBody ++ "\n"),
    PDef = case (Gpred =:= "(fun _ => true)") of
        true -> ("@[simp] def " ++ PLname ++ " (_v : AVal) : AVal := aTrue\n");
        false -> ("@[simp] def " ++ PLname ++ " (v : AVal) : AVal := if " ++ Gpred ++ " v then aTrue else AVal.nil\n")
    end,
    ADef = ("@[simp] def " ++ ALname ++ " (v : AVal) : AVal := " ++ AccBody ++ "\n"),
    UDef = ("@[simp] def " ++ ULname ++ " " ++ VParam ++ " (nv : AVal) : AVal := " ++ UBody ++ "\n"),
    (MkDef ++ PDef ++ ADef ++ UDef ++ "\n").

%% True when `k` is the kind of a non-generic newtype `(struct N nil)` declared in `smap`.
% local
% -spec xal_t21a_nt_mono_kind_p(any(), any()) -> boolean().
xal_t21a_nt_mono_kind_p(K, Smap) ->
    case al_truthy(xal_t21a_nt_kind_p(K, Smap)) of
        true ->
            (al_pairp(al_cdr(al_cdr(K))) andalso al_null(al_nth(2, K)));
        false -> nil
    end.

%% Peels a newtype chain (`A` over `UserId` over `i64`) down to its erased base: `(cons base-kind field-read-text)`,
%% reading one field per link (`((x).val).val`); nil for a non-newtype kind or a chain deeper than `depth`.
% local
% -spec xal_t21a_nt_peel(any(), any(), any(), any(), integer()) -> any().
xal_t21a_nt_peel(K, S, Smap, Dmap, Depth) ->
    case (Depth =< 0) of
        true -> nil;
        false -> case (not al_truthy(xal_t21a_nt_mono_kind_p(K, Smap))) of
            true -> nil;
            false -> Sr = maps:get(al_car(al_cdr(K)), Smap, nil),
            Fk = case al_pairp(al_at(Sr, 2)) of
                true -> xal_type_kind(al_car(al_at(Sr, 2)), Smap, Dmap);
                false -> nil
            end,
            S1 = ("(" ++ S ++ ")." ++ xal_lean_ident(al_car(al_at(Sr, 1)))),
            case (Fk =:= nil orelse Fk =:= []) of
                true -> nil;
                false -> case al_truthy(xal_t21a_nt_mono_kind_p(Fk, Smap)) of
                    true -> xal_t21a_nt_peel(Fk, S1, Smap, Dmap, al_wrap((Depth - 1)));
                    false -> al_cons(Fk, S1)
                end
            end
        end
    end.

%% Erased base kind of the non-generic newtype kind `k` (`'int` for `UserId` over `i64`, also through a chain), or nil.
xal_t21a_nt_base_kind(K, Smap, Dmap) ->
    R = xal_t21a_nt_peel(K, "x", Smap, Dmap, 16),
    case (R =:= nil orelse R =:= []) of
        true -> nil;
        false -> al_car(R)
    end.

%% True when `op` compares two values of the one newtype kind `k` faithfully: comparing the peeled erased bases is
%% equality of the values, which `=` models for an `i64` base and `equal` for an `i64` or `str` base (a `bool` base
%% is excluded: an erased `bool` accepts any truthy value, which Lean `Bool` cannot represent).
% -spec xal_t21a_nt_cmp_kind_p(any(), any(), any()) -> boolean().
xal_t21a_nt_cmp_kind_p(Op, K, Tenv) ->
    Bk = xal_t21a_nt_base_kind(K, xal_tenv_smap(Tenv), xal_tenv_dmap(Tenv)),
    case (Bk =:= nil orelse Bk =:= []) of
        true -> nil;
        false -> case (Op =:= '=') of
            true -> (Bk =:= int);
            false -> case (Op =:= equal) of
                true -> ((Bk =:= int) orelse (Bk =:= str));
                false -> nil
            end
        end
    end.

%% True when the inner kind of a typed `(? N)` is an unrefined non-generic newtype over a symbol-named `i64`, `str`
%% or `sym` base, so `Option N` models it exactly (a refined base keeps failing closed).
% -spec xal_t21a_nt_opt_inner_p(any(), any()) -> boolean().
xal_t21a_nt_opt_inner_p(Ik, Smap) ->
    case al_truthy(xal_t21a_nt_kind_p(Ik, Smap)) of
        true ->
            case al_pairp(al_cdr(al_cdr(Ik))) of
                true ->
                    case al_null(al_nth(2, Ik)) of
                        true ->
                            begin
                                Info = al_at(maps:get(al_car(al_cdr(Ik)), Smap, nil), 7),
                                case (is_list(Info) andalso Info =/= []) of
                                    true ->
                                        case is_atom(al_car(Info)) of
                                            true ->
                                                case (not al_null(al_car(Info))) of
                                                    true ->
                                                        begin
                                                            Sk = xal_scalar_kind(al_car(Info)),
                                                            ((Sk =:= int) orelse (Sk =:= str) orelse (Sk =:= sym))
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

%% Newtype name symbol whose `<n>-p` predicate is `hd`, or nil.
xal_t21a_pred_nt(Hd, Smap) ->
    S = case (is_atom(Hd) andalso (not (Hd =:= nil orelse Hd =:= []))) of
        true -> al_str(Hd);
        false -> ""
    end,
    N = al_len(S),
    case ((N < 3) orelse
        (Smap =:= nil orelse Smap =:= []) orelse
        (not (al_sub(S, al_wrap((N - 2)), N) =:= "-p"))) of
        true -> nil;
        false ->
            Nm = al_sym(al_sub(S, 0, al_wrap((N - 2)))),
            case (maps:is_key(Nm, Smap) andalso
                al_truthy(xal_t21a_nt_srec_p(maps:get(Nm, Smap, nil))) andalso
                (al_str(xal_struct_op_sym_pred(Nm)) =:= S)) of
                true -> Nm;
                false -> nil
            end
    end.

%% Typed `(<n>-p e)` with `e` statically of newtype kind `N` (never `(? N)` or a union): the erased representation
%% test always holds for a guarded `N`, so the result is `true`, applied to the translated operand so Lean still
%% elaborates every obligation inside `e` (a callee's `requires`); any other operand fails closed (nil).
xal_t21a_typed_pred(Nm, Args, Vt, Tsigs, Tenv) ->
    case (not ((is_list(Args) andalso Args =/= []) andalso al_null(al_cdr(Args)))) of
        true -> nil;
        false ->
            R = xal_typed_expr(al_car(Args), Vt, Tsigs, Tenv, nil, nil),
            case ((not (R =:= nil orelse R =:= [])) andalso
                al_truthy(xal_t21a_nt_kind_p(al_car(R), xal_tenv_smap(Tenv))) andalso
                al_pairp(al_cdr(al_cdr(al_car(R)))) andalso
                al_null(al_nth(2, al_car(R))) andalso
                (al_str(al_car(al_cdr(al_car(R)))) =:= al_str(Nm))) of
                true -> al_cons(bool, ("((fun (_ : " ++ xal_kind_lean_type(al_car(R)) ++ ") => true) " ++ al_cdr(R) ++ ")"));
                false -> nil
            end
    end.

%% Operand text of a comparison: a newtype-kind operand is read down to its erased base through every chain link
%% (`((a).val).val`), so Lean compares base values that `omega` and `simp` see directly; other kinds are unchanged.
% -spec xal_t21a_nt_cmp_term(any(), any(), any()) -> string().
xal_t21a_nt_cmp_term(K, S, Tenv) ->
    R = xal_t21a_nt_peel(K, S, xal_tenv_smap(Tenv), xal_tenv_dmap(Tenv), 16),
    case (R =:= nil orelse R =:= []) of
        true -> S;
        false -> al_cdr(R)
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

al_sym(S) when is_list(S) -> list_to_atom(S);
al_sym(A) when is_atom(A) -> A.

al_pairp([_ | _]) -> true;
al_pairp(_) -> false.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

