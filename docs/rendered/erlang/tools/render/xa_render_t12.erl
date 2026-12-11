% [Alien pure view (erlang) | 46 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xar_t12_sym_lit_p/1, xar_t12_sym_lit_name/1, xar_t12_sym_union_names/1, xar_t12_sym_cmt/1, xar_t12_sym_union_str/2, xar_t12_sym_union_alsym/1, xar_t12_sym_union_erl/3, xar_t12_len_var_p/3, xar_t12_vec_tail_len_sym/3, xar_t12_prim_vec_len_sym/3, xar_t12_len_cmt_s/1, xar_t12_len_ident/2, xar_t12_sym_len_str/6, xar_t12_strip_len_tps/3, xar_t12_len_tparams/2, xar_t12_tpset_with_lens/2, xar_t12_atomic_base_p/1, xar_t12_refine_base_ok_p/3, xar_t12_refine_p/3, xar_t12_refine_base/1, xar_t12_sexp_str/1, xar_t12_sexp_items/2, xar_t12_refine_note/1, xar_t12_refine_decorate/3, xar_t12_or_str/5, xar_t12_case_fallback/1, xar_t12_ty_flags_list/5, xar_t12_item_tys/2, xar_t12_variant_tys/2, xar_t12_prescan_flags/2, xar_t15_kstem_coll_p/4, xar_t15_match_pat_st/2]).

%% Recognize a singleton symbol literal in type position (the reader delivers `'ok` as `(quote ok)`),
%% the type whose only inhabitant is that symbol; `'nil` and `'t` stay literals, never types.
% -spec xar_t12_sym_lit_p(any()) -> boolean().
xar_t12_sym_lit_p(Ty) ->
    case (is_list(Ty) andalso Ty =/= []) of
        true ->
            case al_truthy(xar_proper_list_p(Ty)) of
                true ->
                    (al_pairp(al_cdr(Ty)) andalso
                        al_null(al_cdr(al_cdr(Ty))) andalso
                        is_atom(al_car(Ty)) andalso
                        (not al_null(al_car(Ty))) andalso
                        (not (al_car(Ty) =:= true)) andalso
                        (al_str(al_car(Ty)) =:= "quote") andalso
                        is_atom(al_car(al_cdr(Ty))) andalso
                        (not al_null(al_car(al_cdr(Ty)))) andalso
                        (not (al_car(al_cdr(Ty)) =:= true)));
                false -> nil
            end;
        false -> nil
    end.

%% Case-normalized member name of a singleton symbol literal, since Alien symbols are
%% case-insensitive and every target spells the member in one canonical casing.
% -spec xar_t12_sym_lit_name(any()) -> string().
xar_t12_sym_lit_name(Ty) ->
    string:lowercase(al_str(al_car(al_cdr(Ty)))).

%% Walk a flattened union's alternatives, giving up as soon as one is not a singleton symbol literal
%% so a mixed union such as `(or 'ok str)` still renders member by member.
% local
xar_t12_sym_names_loop(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false -> case ((is_list(Xs) andalso Xs =/= []) andalso al_truthy(xar_t12_sym_lit_p(al_car(Xs)))) of
            true -> xar_t12_sym_names_loop(al_cdr(Xs), al_cons(xar_t12_sym_lit_name(al_car(Xs)), Acc));
            false -> nil
        end
    end.

%% Member names of a closed union whose every alternative is a singleton, nil otherwise.
xar_t12_sym_union_names(Xs) ->
    case al_truthy(xar_proper_list_p(Xs)) of
        true -> xar_t12_sym_names_loop(Xs, nil);
        false -> nil
    end.

%% Join member names back into their Alien spelling (`'get | 'post`) for the targets that keep the
%% closed member list in a provenance comment.
% local
xar_t12_sym_tick_join(Names, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> string_join(lists:reverse(Acc), " | ");
        false -> xar_t12_sym_tick_join(al_cdr(Names), al_cons(("'" ++ al_car(Names)), Acc))
    end.

%% `/* 'get | 'post */` provenance comment appended by Rust, Go and C++20, sanitized against block-comment breakout.
% -spec xar_t12_sym_cmt(any()) -> string().
xar_t12_sym_cmt(Names) ->
    (" /* " ++ xar_cpp_sanitize_comment(xar_t12_sym_tick_join(Names, nil), true) ++ " */").

%% Join member names as double-quoted string literals, the shape Python `Literal[...]` and the
%% TypeScript/JavaScript literal unions both need.
% local
% -spec xar_t12_sym_quoted_join(any(), string(), any()) -> any().
xar_t12_sym_quoted_join(Names, Sep, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> string_join(lists:reverse(Acc), Sep);
        false -> xar_t12_sym_quoted_join(al_cdr(Names), Sep, al_cons(xar_escape_str(al_car(Names)), Acc))
    end.

%% Render a closed singleton union for Python (`Literal[...]`), TypeScript and JavaScript (literal
%% string unions, matching how both already spell `sym`) or Rust (`Symbol` plus the member comment).
% -spec xar_t12_sym_union_str(any(), string()) -> string().
xar_t12_sym_union_str(Names, Lang) ->
    case (Lang =:= "py") of
        true -> ("Literal[" ++ xar_t12_sym_quoted_join(Names, ", ", nil) ++ "]");
        false -> case (Lang =:= "ts") of
            true -> xar_t12_sym_quoted_join(Names, " | ", nil);
            false -> case (Lang =:= "js") of
                true -> case al_null(al_cdr(Names)) of
                    true -> xar_t12_sym_quoted_join(Names, " | ", nil);
                    false -> ("(" ++ xar_t12_sym_quoted_join(Names, " | ", nil) ++ ")")
                end;
                false -> ("Symbol" ++ xar_t12_sym_cmt(Names))
            end
        end
    end.

%% Go and C++20 both model an Alien symbol as `AlSym`, so a closed singleton union keeps that type
%% and carries its member list in a comment.
% -spec xar_t12_sym_union_alsym(any()) -> string().
xar_t12_sym_union_alsym(Names) ->
    ("AlSym" ++ xar_t12_sym_cmt(Names)).

%% Erlang is the one target whose type language carries singleton symbols natively: a closed union of
%% singletons is an atom union in its `-type` / `-spec`.
% -spec xar_t12_sym_union_erl(any(), any(), any()) -> string().
xar_t12_sym_union_erl(Names, Kw, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> string_join(lists:reverse(Acc), " | ");
        false -> xar_t12_sym_union_erl(al_cdr(Names), Kw, al_cons(xar_erl_atom_ident(al_car(Names), Kw), Acc))
    end.

%% Recognize a declared header length variable in a vector annotation's length slot: a bare symbol
%% the enclosing generic header introduced, as opposed to today's integer literal length.
% -spec xar_t12_len_var_p(any(), any(), any()) -> boolean().
xar_t12_len_var_p(X, Stbl, Tpset) ->
    case is_atom(X) of
        true ->
            case (not (X =:= nil orelse X =:= [])) of
                true ->
                    case (not (X =:= true)) of
                        true ->
                            begin
                                Nm = string:lowercase(al_str(X)),
                                case ((not (Tpset =:= nil orelse Tpset =:= [])) andalso maps:is_key(Nm, Tpset)) of
                                    AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                    _ ->
                                        xar_all_tparams_has_p(Nm, Stbl)
                                end
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Symbolic or compound linear length of `(vec T L)` / `(pvec T L)`, or "" when none.
% -spec xar_t12_vec_tail_len_sym(any(), any(), any()) -> string().
xar_t12_vec_tail_len_sym(Args, Stbl, Tpset) ->
    case ((is_list(Args) andalso Args =/= []) andalso
        al_pairp(al_cdr(Args)) andalso
        al_null(al_cdr(al_cdr(Args)))) of
        true ->
            Slot = al_car(al_cdr(Args)),
            case al_truthy(xar_t12_len_var_p(Slot, Stbl, Tpset)) of
                true -> al_str(Slot);
                false -> case al_truthy(xar_t21_compound_len_p(Slot, Stbl, Tpset)) of
                    true -> xar_t21_len_raw_str(Slot);
                    false -> ""
                end
            end;
        false -> ""
    end.

%% Symbolic or compound linear length of a packed `(f64-vec L)`-style annotation, or "" when none.
% -spec xar_t12_prim_vec_len_sym(any(), any(), any()) -> string().
xar_t12_prim_vec_len_sym(Args, Stbl, Tpset) ->
    case ((is_list(Args) andalso Args =/= []) andalso al_null(al_cdr(Args))) of
        true ->
            Slot = al_car(Args),
            case al_truthy(xar_t12_len_var_p(Slot, Stbl, Tpset)) of
                true -> al_str(Slot);
                false -> case al_truthy(xar_t21_compound_len_p(Slot, Stbl, Tpset)) of
                    true -> xar_t21_len_raw_str(Slot);
                    false -> ""
                end
            end;
        false -> ""
    end.

%% `/* len=N */` provenance comment for a symbolic length, sanitized against block-comment breakout.
% -spec xar_t12_len_cmt_s(string()) -> string().
xar_t12_len_cmt_s(S) ->
    (" /* len=" ++ xar_cpp_sanitize_comment(S, true) ++ " */").

%% Comment spelling of a symbolic or compound vector length, pascal-casing variable identifiers while keeping compound forms intact.
% -spec xar_t12_len_ident(string(), any()) -> string().
xar_t12_len_ident(S, Kw) ->
    xar_t21_len_ident(S, Kw).

%% Python, JavaScript, TypeScript and Rust spelling of a vector whose length is a header length
%% variable: erasable everywhere, so only the provenance tag each target can carry survives.
% -spec xar_t12_sym_len_str(string(), string(), string(), string(), string(), boolean()) -> string().
xar_t12_sym_len_str(Base, Elem, TsArr, Slen, Lang, Packed) ->
    Unsized = case al_truthy(Packed) of
        true -> Base;
        false -> ("Vec<" ++ Elem ++ ">")
    end,
    case (Lang =:= "py") of
        true -> ("Annotated[" ++ case al_truthy(Packed) of
    true -> Base;
    false -> ("list[" ++ Elem ++ "]")
end ++ ", " ++ xar_escape_str(Slen) ++ "]");
        false -> case (Lang =:= "js") of
            true -> case al_truthy(Packed) of
                true -> Base;
                false -> ("Array<" ++ Elem ++ ">")
            end;
            false -> case (Lang =:= "ts") of
                true -> (case al_truthy(Packed) of
    true -> Base;
    false -> TsArr
end ++ xar_t12_len_cmt_s(Slen));
                false -> (Unsized ++ xar_t12_len_cmt_s(Slen))
            end
        end
    end.

%% Signature forms of a declaration (its parameter list and any `-> R`), the only places a length
%% variable may be used, so a same-named body local can never be mistaken for one.
% local
xar_t12_sig_forms(Form) ->
    case (not (al_pairp(al_cdr(Form)) andalso al_pairp(al_cdr(al_cdr(Form))))) of
        true -> nil;
        false ->
            Params = al_car(al_cdr(al_cdr(Form))),
            Rest = al_cdr(al_cdr(al_cdr(Form))),
            HasRet = ((is_list(Rest) andalso Rest =/= []) andalso
                is_atom(al_car(Rest)) andalso
                (al_car(Rest) =:= '->') andalso
                al_pairp(al_cdr(Rest))),
            case al_truthy(HasRet) of
                true -> [Params, al_car(al_cdr(Rest))];
                false -> [Params]
            end
    end.

%% Split a form into its length slot (nil when it is not a length-indexed vector) and the subforms
%% still to walk, so `(f64-vec N)` and `(f64-vec (+ M N))` never file length variables as ordinary type uses.
% local
xar_t12_split_len_slot(F) ->
    {values, _Isb, Hn} = xar_strip_bang(string:lowercase(al_str(al_car(F)))),
    Args = al_cdr(F),
    case (al_truthy(xar_prim_vec_head_p(Hn)) andalso
        (is_list(Args) andalso Args =/= []) andalso
        al_null(al_cdr(Args)) andalso
        (is_atom(al_car(Args)) orelse al_truthy(xar_t21_len_shape_p(al_car(Args))))) of
        true -> {values, al_car(Args), nil};
        false -> case (((Hn =:= "vec") orelse (Hn =:= "pvec")) andalso
            (is_list(Args) andalso Args =/= []) andalso
            al_pairp(al_cdr(Args)) andalso
            al_null(al_cdr(al_cdr(Args))) andalso
            (is_atom(al_car(al_cdr(Args))) orelse al_truthy(xar_t21_len_shape_p(al_car(al_cdr(Args)))))) of
            true -> {values, al_car(al_cdr(Args)), [al_car(Args)]};
            false -> {values, nil, F}
        end
    end.

%% Collect the lowercased symbols a signature uses as a vector length and the ones it uses anywhere
%% else, the two sets that separate a length variable from an ordinary type variable.
% local
xar_t12_scan_loop(Stk, Lens, Others) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> {values, Lens, Others};
        false ->
            F = al_car(Stk),
            Rem = al_cdr(Stk),
            case (is_atom(F) andalso (not (F =:= nil orelse F =:= [])) andalso (not (F =:= true))) of
                true -> xar_t12_scan_loop(Rem, Lens, al_put(Others, string:lowercase(al_str(F)), true));
                false -> case (not ((is_list(F) andalso F =/= []) andalso
                    al_truthy(xar_proper_list_p(F)) andalso
                    is_atom(al_car(F)) andalso
                    (not al_null(al_car(F))) andalso
                    (not (al_car(F) =:= true)))) of
                    true -> xar_t12_scan_loop(
                        case (is_list(F) andalso F =/= []) of
                            true -> xar_push_list_rev(F, Rem);
                            false -> Rem
                        end,
                        Lens,
                        Others
                    );
                    false -> {values, Lslot, Subs} = xar_t12_split_len_slot(F),
                    xar_t12_scan_loop(
                        xar_push_list_rev(Subs, Rem),
                        case (Lslot =:= nil orelse Lslot =:= []) of
                            true -> Lens;
                            false -> case is_atom(Lslot) of
                                true -> al_put(Lens, string:lowercase(al_str(Lslot)), true);
                                false -> xar_t21_collect_len_vars(Lslot, Lens)
                            end
                        end,
                        Others
                    )
                end
            end
    end.

%% Keep the header parameters that occur only in length slots, in declaration order.
% local
xar_t12_pick_len_tps(Tps, Lens, Others, Acc) ->
    case (Tps =:= nil orelse Tps =:= []) of
        true -> lists:reverse(Acc);
        false -> case (maps:is_key(al_car(Tps), Lens) andalso (not maps:is_key(al_car(Tps), Others))) of
            true -> xar_t12_pick_len_tps(al_cdr(Tps), Lens, Others, al_cons(al_car(Tps), Acc));
            false -> xar_t12_pick_len_tps(al_cdr(Tps), Lens, Others, Acc)
        end
    end.

%% Drop a declaration's length variables from the generic parameter list a target renders.
xar_t12_strip_len_tps(Tps, Lens, Acc) ->
    case (Tps =:= nil orelse Tps =:= []) of
        true -> lists:reverse(Acc);
        false -> case al_truthy(xar_str_in_list_p(al_car(Tps), Lens)) of
            true -> xar_t12_strip_len_tps(al_cdr(Tps), Lens, Acc);
            false -> xar_t12_strip_len_tps(al_cdr(Tps), Lens, al_cons(al_car(Tps), Acc))
        end
    end.

%% Length variables of a declaration: the value type parameters it uses only as a vector length, an
%% erasable annotation Rust and Go could never infer at a call site if it stayed a generic parameter.
xar_t12_len_tparams(Form, Tps) ->
    case (Tps =:= nil orelse Tps =:= []) of
        true -> nil;
        false ->
            {values, Lens, Others} = xar_t12_scan_loop(xar_t12_sig_forms(Form), #{}, #{}),
            xar_t12_pick_len_tps(Tps, Lens, Others, nil)
    end.

%% Re-admit erased length variables to the scoped type-parameter set, so `(f64-vec N)` still resolves
%% its length while no target declares `N` as a generic parameter.
% local
xar_t12_tpset_lens_loop(Lens, M) ->
    case (Lens =:= nil orelse Lens =:= []) of
        true -> M;
        false ->
            xar_t12_tpset_lens_loop(
                al_cdr(Lens),
                case maps:is_key(al_car(Lens), M) of
                    true -> M;
                    false -> al_put(M, al_car(Lens), al_car(Lens))
                end
            )
    end.

%% Scoped type-parameter set extended with a declaration's erased length variables.
xar_t12_tpset_with_lens(Tpset, Lens) ->
    case (Lens =:= nil orelse Lens =:= []) of
        true -> Tpset;
        false ->
            xar_t12_tpset_lens_loop(
                Lens,
                case (Tpset =:= nil orelse Tpset =:= []) of
                    true -> #{};
                    false -> Tpset
                end
            )
    end.

%% Atomic bases a refinement may constrain: the primitive types that take no type arguments.
% -spec xar_t12_atomic_base_p(string()) -> boolean().
xar_t12_atomic_base_p(Nm) ->
    ((Nm =:= "i64") orelse
        (Nm =:= "int") orelse
        (Nm =:= "fixnum") orelse
        (Nm =:= "num") orelse
        (Nm =:= "number") orelse
        (Nm =:= "f64") orelse
        (Nm =:= "float") orelse
        (Nm =:= "bool") orelse
        (Nm =:= "boolean") orelse
        (Nm =:= "str") orelse
        (Nm =:= "string") orelse
        (Nm =:= "sym") orelse
        (Nm =:= "symbol") orelse
        (Nm =:= "slice") orelse
        (Nm =:= "any") orelse
        (Nm =:= "val")).

%% A refinement base names a non-parameterized type: an atomic type, a 0-arity user type, or another
%% refinement alias.
% -spec xar_t12_refine_base_ok_p(string(), any(), any()) -> boolean().
xar_t12_refine_base_ok_p(Nm, Stbl, ModCtx) ->
    case xar_t12_atomic_base_p(Nm) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            xar_has_zero_type_in_ctx_p(Nm, Stbl, ModCtx)
    end.

%% Every element of a list is a pair: the shape that tells a refinement's predicates apart from the
%% length of `(vec T N)` and from a parameterized constructor's type arguments.
% local
% -spec xar_t12_all_pairs_p(any()) -> boolean().
xar_t12_all_pairs_p(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case ((is_list(Xs) andalso Xs =/= []) andalso al_pairp(al_car(Xs))) of
            true -> xar_t12_all_pairs_p(al_cdr(Xs));
            false -> nil
        end
    end.

%% Recognize a refinement type expression `(Base b p1 p2 ...)`: at least three elements, a fresh
%% symbol binder, and pair predicates over it read as an implicit conjunction.
% -spec xar_t12_refine_p(any(), any(), any()) -> boolean().
xar_t12_refine_p(Ty, Stbl, ModCtx) ->
    case (is_list(Ty) andalso Ty =/= []) of
        true ->
            case al_truthy(xar_proper_list_p(Ty)) of
                true ->
                    case (xar_proper_list_len(Ty) >= 3) of
                        true ->
                            case is_atom(al_car(Ty)) of
                                true ->
                                    case (not al_null(al_car(Ty))) of
                                        true ->
                                            case (not (al_car(Ty) =:= true)) of
                                                true ->
                                                    case is_atom(al_car(al_cdr(Ty))) of
                                                        true ->
                                                            case (not al_null(al_car(al_cdr(Ty)))) of
                                                                true ->
                                                                    case (not (al_car(al_cdr(Ty)) =:= true)) of
                                                                        true ->
                                                                            case al_truthy(xar_t12_all_pairs_p(al_cdr(al_cdr(Ty)))) of
                                                                                true ->
                                                                                    xar_t12_refine_base_ok_p(string:lowercase(al_str(al_car(Ty))), Stbl, ModCtx);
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
            end;
        false -> nil
    end.

%% Base type a refinement constrains, the type every target actually represents.
xar_t12_refine_base(Ty) ->
    al_car(Ty).

%% Print one predicate back in Alien spelling, so each target's refinement note reads identically and
%% needs no target expression renderer.
% -spec xar_t12_sexp_str(any()) -> string().
xar_t12_sexp_str(X) ->
    case (X =:= nil orelse X =:= []) of
        true -> "nil";
        false -> case (X =:= true) of
            true -> "t";
            false -> case is_list(X) of
                true -> xar_escape_str(X);
                false -> case is_atom(X) of
                    true -> al_str(X);
                    false -> case (is_list(X) andalso X =/= []) of
                        true -> ("(" ++ xar_t12_sexp_items(X, nil) ++ ")");
                        false -> al_str(X)
                    end
                end
            end
        end
    end.

%% Print the elements of a (possibly dotted) predicate list separated by single spaces.
xar_t12_sexp_items(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> string_join(lists:reverse(Acc), " ");
        false -> case (is_list(Xs) andalso Xs =/= []) of
            true -> xar_t12_sexp_items(al_cdr(Xs), al_cons(xar_t12_sexp_str(al_car(Xs)), Acc));
            false -> string_join(lists:reverse(al_cons((". " ++ xar_t12_sexp_str(Xs)), Acc)), " ")
        end
    end.

%% Join a refinement's predicates with commas, the implicit conjunction spelled out.
% local
xar_t12_preds_join(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> string_join(lists:reverse(Acc), ", ");
        false -> xar_t12_preds_join(al_cdr(Xs), al_cons(xar_t12_sexp_str(al_car(Xs)), Acc))
    end.

%% Human-readable refinement note (`refine p: (>= p 1), (<= p 65535)`) every target carries in the
%% form its syntax allows.
% -spec xar_t12_refine_note(any()) -> string().
xar_t12_refine_note(Ty) ->
    ("refine " ++ al_str(al_car(al_cdr(Ty))) ++ ": " ++ xar_t12_preds_join(al_cdr(al_cdr(Ty)), nil)).

%% Attach a refinement note to its rendered base type: a Python `Annotated` tag, a block comment for
%% TypeScript, Rust, Go and C++20, and the bare base for JavaScript (its types live inside JSDoc,
%% which a nested block comment would close) and Erlang (which has no block comment at all).
% -spec xar_t12_refine_decorate(string(), string(), string()) -> string().
xar_t12_refine_decorate(Base, Note, Lang) ->
    case (Lang =:= "py") of
        true -> ("Annotated[" ++ Base ++ ", " ++ xar_escape_str(Note) ++ "]");
        false -> case ((Lang =:= "js") orelse (Lang =:= "erl")) of
            true -> Base;
            false -> (Base ++ " /* " ++ xar_cpp_sanitize_comment(Note, true) ++ " */")
        end
    end.

%% Render a closed union for Python, JavaScript, TypeScript or Rust: an all-singleton union becomes
%% the target's own literal union, anything else keeps the existing member-by-member spelling.
% -spec xar_t12_or_str(any(), string(), any(), any(), any()) -> string().
xar_t12_or_str(Args, Lang, Kw, Env, Stbl) ->
    Mems = xar_flatten_or_args(Args),
    Sn = xar_t12_sym_union_names(Mems),
    case (not (Sn =:= nil orelse Sn =:= [])) of
        true -> xar_t12_sym_union_str(Sn, Lang);
        false ->
            Ts = xar_dedup_strs(xar_render_type_list_in(Mems, Lang, Kw, Env, Stbl, nil)),
            case (Ts =:= nil orelse Ts =:= []) of
                true -> xar_render_type_in(any, Lang, Kw, Env, Stbl);
                false -> case al_null(al_cdr(Ts)) of
                    true -> al_car(Ts);
                    false -> case (Lang =:= "py") of
                        true -> string_join(Ts, " | ");
                        false -> case (Lang =:= "js") of
                            true -> ("(" ++ string_join(Ts, " | ") ++ ")");
                            false -> case (Lang =:= "ts") of
                                true -> string_join(Ts, " | ");
                                false -> ("AlienVal<(" ++ string_join(Ts, ", ") ++ ")>")
                            end
                        end
                    end
                end
            end
    end.

%% Value a non-exhaustive `case` chain falls back to: Rust's `None` cannot stand in for the arms' own
%% type, so a Rust chain ends in a diverging `unreachable!()` the way the Go view already panics.
% -spec xar_t12_case_fallback(string()) -> string().
xar_t12_case_fallback(Lang) ->
    case (Lang =:= "rust") of
        true -> "unreachable!(\"non-exhaustive case\")";
        false -> xar_lit_nil(Lang)
    end.

%% Record which typing names a Python view must import for one annotation: `Literal` for a singleton
%% symbol union, `Annotated` for a refinement.
% local
xar_t12_ty_flags(Ty, Stbl, ModCtx, HasSym, HasRef) ->
    case al_truthy(xar_t12_sym_lit_p(Ty)) of
        true -> {values, true, HasRef};
        false -> case al_truthy(xar_t12_refine_p(Ty, Stbl, ModCtx)) of
            true -> {values, HasSym, true};
            false -> case ((is_list(Ty) andalso Ty =/= []) andalso al_truthy(xar_proper_list_p(Ty))) of
                true -> xar_t12_ty_flags_list(al_cdr(Ty), Stbl, ModCtx, HasSym, HasRef);
                false -> {values, HasSym, HasRef}
            end
        end
    end.

%% Fold the typing-import scan across a type expression's arguments.
xar_t12_ty_flags_list(Tys, Stbl, ModCtx, HasSym, HasRef) ->
    case (not (is_list(Tys) andalso Tys =/= [])) of
        true -> {values, HasSym, HasRef};
        false ->
            {values, S1, R1} = xar_t12_ty_flags(al_car(Tys), Stbl, ModCtx, HasSym, HasRef),
            xar_t12_ty_flags_list(al_cdr(Tys), Stbl, ModCtx, S1, R1)
    end.

%% Annotated type positions of one declaration (parameter and field types, `-> R`, alias targets),
%% the only places Wave-T12 types may appear, so a quoted value never triggers a typing import.
% local
xar_t12_decl_tys(F, Acc) ->
    Hn = string:lowercase(al_str(al_car(F))),
    case ((Hn =:= "def") orelse (Hn =:= "def-") orelse (Hn =:= "defun") orelse (Hn =:= "defun-local")) of
        true -> xar_t12_item_tys(xar_t12_sig_forms(F), Acc);
        false -> case ((Hn =:= "struct") orelse (Hn =:= "defstruct")) of
            true -> case al_pairp(al_cdr(al_cdr(F))) of
                true -> xar_t12_item_tys(al_cdr(al_cdr(F)), Acc);
                false -> Acc
            end;
            false -> case (Hn =:= "data") of
                true -> xar_t12_variant_tys(al_cdr(al_cdr(F)), Acc);
                false -> case ((Hn =:= "lambda") orelse (Hn =:= "bind")) of
                    true -> case al_pairp(al_cdr(F)) of
                        true -> xar_t12_item_tys([al_car(al_cdr(F))], Acc);
                        false -> Acc
                    end;
                    false -> case (Hn =:= "type") of
                        true -> case (al_pairp(al_cdr(F)) andalso al_pairp(al_cdr(al_cdr(F)))) of
                            true -> al_cons(al_car(al_cdr(al_cdr(F))), Acc);
                            false -> Acc
                        end;
                        false -> Acc
                    end
                end
            end
        end
    end.

%% Harvest the annotated type of each `(name Type)` item, descending one level into parameter and
%% field lists while leaving a bare `(x)` or untyped binder alone.
xar_t12_item_tys(Items, Acc) ->
    case (not (is_list(Items) andalso Items =/= [])) of
        true -> Acc;
        false -> case (al_pairp(al_car(Items)) andalso al_truthy(xar_proper_list_p(al_car(Items)))) of
            true -> xar_t12_item_tys(al_cdr(Items), xar_t12_item_tys(al_car(Items), Acc));
            false -> case (al_pairp(al_car(Items)) andalso is_atom(al_car(al_car(Items)))) of
                true -> xar_t12_item_tys(al_cdr(Items), Acc);
                false -> xar_t12_item_tys(al_cdr(Items), al_cons(al_car(Items), Acc))
            end
        end
    end.

%% Harvest every `data` variant's field types.
xar_t12_variant_tys(Vars, Acc) ->
    case (not (is_list(Vars) andalso Vars =/= [])) of
        true -> Acc;
        false ->
            xar_t12_variant_tys(
                al_cdr(Vars),
                case (al_pairp(al_car(Vars)) andalso al_pairp(al_cdr(al_car(Vars)))) of
                    true -> xar_t12_item_tys(al_cdr(al_car(Vars)), Acc);
                    false -> Acc
                end
            )
    end.

%% Walk every form for Wave-T12 annotations, so the Python view imports `Literal` and `Annotated`
%% exactly when a singleton union or a refinement needs the name.
% local
xar_t12_flags_loop(Stk, Stbl, HasSym, HasRef) ->
    case (not (is_list(Stk) andalso Stk =/= [])) of
        true -> {values, HasSym, HasRef};
        false ->
            F = al_car(Stk),
            Rem = al_cdr(Stk),
            case (not (is_list(F) andalso F =/= [])) of
                true -> xar_t12_flags_loop(Rem, Stbl, HasSym, HasRef);
                false ->
                    Tys = case (is_atom(al_car(F)) andalso (not al_null(al_car(F))) andalso (not (al_car(F) =:= true))) of
                        true -> xar_t12_decl_tys(F, nil);
                        false -> nil
                    end,
                    {values, S1, R1} = xar_t12_ty_flags_list(Tys, Stbl, #{}, HasSym, HasRef),
                    xar_t12_flags_loop(xar_push_list_rev(F, Rem), Stbl, S1, R1)
            end
    end.

%% Flag a program that annotates a singleton symbol union or a refinement anywhere, the two
%% Wave-T12 shapes whose Python spelling needs a `typing` import.
xar_t12_prescan_flags(Forms, Stbl) ->
    {values, HasSym, HasRef} = xar_t12_flags_loop([Forms], Stbl, nil, nil),
    S1 = case al_truthy(HasSym) of
        true -> al_put(Stbl, "__has_sym_lit", true);
        false -> Stbl
    end,
    case al_truthy(HasRef) of
        true -> al_put(S1, "__has_refine", true);
        false -> S1
    end.

%% True when any field in `fields` has a different lowercase key than `klow` that sanitizes to the same `kstem`.
% -spec xar_t15_kstem_coll_p(any(), string(), string(), any()) -> boolean().
xar_t15_kstem_coll_p(Fields, Klow, Kstem, Kw) ->
    case (not (is_list(Fields) andalso Fields =/= [])) of
        true -> nil;
        false -> case al_truthy(begin
            K2 = al_str(al_car(al_car(Fields))),
            ((not (string:lowercase(K2) =:= Klow)) andalso
                (xar_pascal_ident(al_sub(K2, 1, al_len(K2)), Kw) =:= Kstem))
        end) of
            true -> true;
            false -> xar_t15_kstem_coll_p(al_cdr(Fields), Klow, Kstem, Kw)
        end
    end.

%% Bind `match` pattern variables into `st`, using ADT variant field types when known and shadowing outer bindings.
xar_t15_match_pat_st(Pat, St) ->
    case (is_atom(Pat) andalso (not (Pat =:= nil orelse Pat =:= [])) andalso (not (Pat =:= true))) of
        true -> Low = string:lowercase(al_str(Pat)),
        case ((Low =:= "_") orelse (Low =:= "else")) of
            true -> St;
            false -> xar_t15_var(St, Pat, nil)
        end;
        false -> case ((is_list(Pat) andalso Pat =/= []) andalso
            is_atom(al_car(Pat)) andalso
            (not al_null(al_car(Pat)))) of
            true -> Sig = xar_t15_find(
                maps:get("registry", St, nil),
                "sig/",
                al_car(Pat),
                maps:get("scope", St, nil),
                maps:get("imports", St, nil)
            ),
            xar_t15_match_pat_fields(
                al_cdr(Pat),
                case al_truthy(Sig) of
                    true -> al_car(al_cdr(Sig));
                    false -> nil
                end,
                St
            );
            false -> St
        end
    end.

%% Bind constructor pattern field variables to their variant field types (or nil when untyped/nested).
% local
xar_t15_match_pat_fields(Ps, Ftys, St) ->
    case (not (is_list(Ps) andalso Ps =/= [])) of
        true -> St;
        false ->
            P = al_car(Ps),
            Ft = case (is_list(Ftys) andalso Ftys =/= []) of
                true -> al_car(Ftys);
                false -> nil
            end,
            xar_t15_match_pat_fields(
                al_cdr(Ps),
                case (is_list(Ftys) andalso Ftys =/= []) of
                    true -> al_cdr(Ftys);
                    false -> nil
                end,
                case (is_atom(P) andalso
                    (not (P =:= nil orelse P =:= [])) andalso
                    (not (P =:= true)) andalso
                    (not (string:lowercase(al_str(P)) =:= "_"))) of
                    true -> xar_t15_var(St, P, Ft);
                    false -> xar_t15_match_pat_st(P, St)
                end
            )
    end.

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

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

