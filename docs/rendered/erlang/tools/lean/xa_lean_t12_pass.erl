% [Alien pure view (erlang) | 100 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xal_t12_struct_invariant/3, xal_t12_field_facts/3, xal_t12_desugar_forms/1, xal_t12_ctor_ref_names/1]).

%% Pairs an error message with the failure convention the pass uses throughout.
% local
% -spec xal_t12_err(string()) -> {boolean(), any()}.
xal_t12_err(Msg) ->
    al_cons(nil, Msg).

%% Is this top-level form a function declaration the pass must rewrite?
% local
% -spec xal_t12_defun_form_p(any()) -> boolean().
xal_t12_defun_form_p(F) ->
    case (is_list(F) andalso F =/= []) of
        true ->
            case al_truthy(xal_proper_list_p(F)) of
                true ->
                    case (xal_proper_list_len(F) >= 4) of
                        true ->
                            case xaln_tag_p(F, def) of
                                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                _ ->
                                    case xaln_tag_p(F, 'def-') of
                                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                        _ ->
                                            case xaln_tag_p(F, defun) of
                                                AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                                                _ ->
                                                    xaln_tag_p(F, 'defun-local')
                                            end
                                    end
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Lowercased head name of a top-level form, or the empty string for anything unreadable.
% local
% -spec xal_t12_head_name(any()) -> string().
xal_t12_head_name(F) ->
    case ((is_list(F) andalso F =/= []) andalso
        al_truthy(xal_proper_list_p(F)) andalso
        is_atom(al_car(F)) andalso
        (not al_null(al_car(F))) andalso
        (not (al_car(F) =:= true))) of
        true -> string:lowercase(al_str(al_car(F)));
        false -> ""
    end.

%% A declaration is pure when it carries no capability spec or an explicitly pure one; only a pure
%% function may ASSUME an implicit precondition, matching the existing literal length-index gate.
% local
% -spec xal_t12_pure_p(boolean(), any()) -> boolean().
xal_t12_pure_p(Hascap, Rawcap) ->
    case (Hascap =:= nil orelse Hascap =:= []) of
        true -> true;
        false ->
            Cv = xal_parse_fn_cap_spec(Rawcap),
            ((not (Cv =:= nil orelse Cv =:= [])) andalso (al_at(Cv, 0) =:= pure))
    end.

%% Classifies a 0-arity `(type N target)` target as a Wave-T12 declaration: a closed singleton
%% symbol union, a refinement, or nil when the target belongs to the existing alias machinery.
% local
% -spec xal_t12_alias_kind(any(), any()) -> atom() | nil.
xal_t12_alias_kind(Target, Tmap) ->
    case (not al_null(xal_t12_symset_kind(Target))) of
        true -> symset;
        false -> case al_truthy(xal_t12_refine_form_p(Target, Tmap)) of
            true -> refine;
            false -> nil
        end
    end.

%% Collects the Wave-T12 alias declarations, keyed by name, and reports the malformed spellings
%% (a bad quoted datum, a one-arm union, a duplicate member, a zero-predicate refinement).
% local
% -spec xal_t12_collect_aliases(any(), any(), #{any() => any()}) -> {boolean(), any()}.
xal_t12_collect_aliases(Forms, Tmap, Acc) ->
    case (not (is_list(Forms) andalso Forms =/= [])) of
        true -> al_cons(true, Acc);
        false ->
            F = al_car(Forms),
            case (not ((xal_t12_head_name(F) =:= "type") andalso
                (xal_proper_list_len(F) =:= 3) andalso
                is_atom(al_car(al_cdr(F))) andalso
                (not al_null(al_car(al_cdr(F)))))) of
                true -> xal_t12_collect_aliases(al_cdr(Forms), Tmap, Acc);
                false ->
                    Nm = al_car(al_cdr(F)),
                    Target = al_nth(2, F),
                    Serr = xal_t12_symtype_error(Target),
                    Oerr = case al_truthy(xal_t12_refine_form_p(Target, Tmap)) of
                        true -> xal_t12_refine_open_error(Target);
                        false -> nil
                    end,
                    case (not (Serr =:= nil orelse Serr =:= [])) of
                        true -> xal_t12_err(Serr);
                        false -> case al_truthy(xal_t12_refine_zero_pred_p(Target, Tmap)) of
                            true -> xal_t12_err(("Type error: refinement type alias " ++ al_str(Nm) ++ " declares a binder but no predicate: " ++ format_sexp(Target)));
                            false -> case (not (Oerr =:= nil orelse Oerr =:= [])) of
                                true -> xal_t12_err(Oerr);
                                false -> K = xal_t12_alias_kind(Target, Tmap),
                                case (K =:= nil orelse K =:= []) of
                                    true -> xal_t12_collect_aliases(al_cdr(Forms), Tmap, Acc);
                                    false -> xal_t12_collect_aliases(al_cdr(Forms), Tmap, al_put(Acc, Nm, al_cons(K, Target)))
                                end
                            end
                        end
                    end
            end
    end.

%% Forwards a plain `(type M2 M1)` alias onto M1's Wave-T12 meaning, so a value of type M2 carries
%% the same implicit facts.  Without this a union reached through a second alias would be typed but
%% carry no entry disjunction, which is exactly the hypothesis the `case` translation relies on.
% local
% -spec xal_t12_forward_aliases(any(), #{any() => any()}, integer()) -> #{any() => any()}.
xal_t12_forward_aliases(Forms, Acc, N) ->
    case (N =< 0) of
        true -> Acc;
        false ->
            Next = xal_t12_forward_pass(Forms, Acc),
            case (al_len(Next) =:= al_len(Acc)) of
                true -> Acc;
                false -> xal_t12_forward_aliases(Forms, Next, al_wrap((N - 1)))
            end
    end.

%% One forwarding pass over the declaration list.
% local
% -spec xal_t12_forward_pass(any(), #{any() => any()}) -> #{any() => any()}.
xal_t12_forward_pass(Forms, Acc) ->
    case (not (is_list(Forms) andalso Forms =/= [])) of
        true -> Acc;
        false ->
            F = al_car(Forms),
            case ((xal_t12_head_name(F) =:= "type") andalso
                (xal_proper_list_len(F) =:= 3) andalso
                is_atom(al_car(al_cdr(F))) andalso
                (not al_null(al_car(al_cdr(F)))) andalso
                (not maps:is_key(al_car(al_cdr(F)), Acc)) andalso
                is_atom(al_nth(2, F)) andalso
                (not al_null(al_nth(2, F))) andalso
                maps:is_key(al_nth(2, F), Acc)) of
                true -> xal_t12_forward_pass(
                    al_cdr(Forms),
                    al_put(Acc, al_car(al_cdr(F)), maps:get(al_nth(2, F), Acc, nil))
                );
                false -> case ((xal_t12_head_name(F) =:= "type") andalso
                    (xal_proper_list_len(F) =:= 3) andalso
                    is_atom(al_car(al_cdr(F))) andalso
                    (not al_null(al_car(al_cdr(F)))) andalso
                    (not maps:is_key(al_car(al_cdr(F)), Acc)) andalso
                    al_pairp(al_nth(2, F)) andalso
                    al_truthy(xal_proper_list_p(al_nth(2, F))) andalso
                    is_atom(al_car(al_nth(2, F))) andalso
                    al_truthy(xal_t18_compound_ctr_head_p(xal_unbang_type_str(al_car(al_nth(2, F))))) andalso
                    al_truthy(xal_t18_has_ref_anywhere_p(al_nth(2, F), Acc, nil, 16))) of
                    true -> xal_t12_forward_pass(al_cdr(Forms), al_put(Acc, al_car(al_cdr(F)), al_cons(ctr, al_nth(2, F))));
                    false -> xal_t12_forward_pass(al_cdr(Forms), Acc)
                end
            end
    end.

%% Resolves every declared refinement alias eagerly, so a direct or mutual cycle is rejected even
%% when nothing in the program ever uses the alias.
% local
% -spec xal_t12_validate_aliases(any(), #{any() => any()}, any()) -> string() | nil.
xal_t12_validate_aliases(Ks, Amap, Tmap) ->
    case (not (is_list(Ks) andalso Ks =/= [])) of
        true -> nil;
        false ->
            K = al_car(Ks),
            Ent = maps:get(K, Amap, nil),
            R = case (al_car(Ent) =:= refine) of
                true -> xal_t12_resolve_refine(al_cdr(Ent), Amap, Tmap, al_put(#{}, K, true), 32);
                false -> [true]
            end,
            case al_null(al_car(R)) of
                true -> al_cdr(R);
                false -> xal_t12_validate_aliases(al_cdr(Ks), Amap, Tmap)
            end
    end.

%% Expands one refinement alias chain into `(base . predicates)`, substituting each outer binder
%% into the inherited predicates and rejecting direct or mutual cycles with a clear message.
% local
% -spec xal_t12_resolve_refine(any(), #{any() => any()}, any(), #{any() => boolean()}, integer()) -> {boolean(), any()}.
xal_t12_resolve_refine(Ty, Amap, Tmap, Active, Depth) ->
    case (Depth =< 0) of
        true -> xal_t12_err("Type error: refinement type alias expansion depth exceeded");
        false -> case (not al_truthy(xal_t12_refine_form_p(Ty, Tmap))) of
            true -> xal_t12_err(("Type error: malformed refinement type " ++ format_sexp(Ty)));
            false -> Base = al_car(Ty),
            Binder = al_car(al_cdr(Ty)),
            Own = al_cdr(al_cdr(Ty)),
            case maps:is_key(Base, Active) of
                true -> xal_t12_err(("Type error: cyclic refinement type alias involving " ++ al_str(Base)));
                false -> case (maps:is_key(Base, Amap) andalso (al_car(maps:get(Base, Amap, nil)) =:= refine)) of
                    true -> Inner = xal_t12_resolve_refine(
                        al_cdr(maps:get(Base, Amap, nil)),
                        Amap,
                        Tmap,
                        al_put(Active, Base, true),
                        al_wrap((Depth - 1))
                    ),
                    case al_null(al_car(Inner)) of
                        true -> Inner;
                        false ->
                            Ib = al_car(al_cdr(Inner)),
                            Ipreds = al_cdr(al_cdr(Inner)),
                            Ibinder = al_car(al_cdr(al_cdr(maps:get(Base, Amap, nil)))),
                            Lifted = xal_t12_subst_list(Ipreds, Ibinder, Binder, nil),
                            [true | al_cons(Ib, xal_append_fast(Lifted, Own))]
                    end;
                    false -> case maps:is_key(Base, Amap) of
                        true -> xal_t12_err(("Type error: refinement base " ++ al_str(Base) ++ " is a singleton symbol type, which carries no refinable value"));
                        false -> [true | al_cons(Base, Own)]
                    end
                end
            end
        end
    end.

%% Resolves a declared alias name used in a value position into its Wave-T12 meaning:
%% `(symset . <type>)` keeps a type, `(refine base . preds)` erases to the base plus predicates.
% local
% -spec xal_t12_lookup_alias(any(), #{any() => any()}, any()) -> {any(), any()} | nil.
xal_t12_lookup_alias(Ty, Amap, Tmap) ->
    case (is_atom(Ty) andalso (not (Ty =:= nil orelse Ty =:= [])) andalso maps:is_key(Ty, Amap)) of
        true -> maps:get(Ty, Amap, nil);
        false -> nil
    end.

%% Membership disjunction of a closed singleton symbol union over a subject expression; this is
%% the exact fact `'ok` / `(or 'get 'post)` means, in the form the contract pipeline translates.
% local
% -spec xal_t12_symset_fact(list(string()), any(), list(any())) -> any().
xal_t12_symset_fact(Members, Subject, Acc) ->
    case (Members =:= nil orelse Members =:= []) of
        true ->
            Xs = lists:reverse(Acc),
            case (Xs =:= nil orelse Xs =:= []) of
                true -> nil;
                false -> case al_null(al_cdr(Xs)) of
                    true -> al_car(Xs);
                    false -> al_cons('or', Xs)
                end
            end;
        false ->
            xal_t12_symset_fact(
                al_cdr(Members),
                Subject,
                al_cons([eq, Subject, [quote, al_sym(al_car(Members))]], Acc)
            )
    end.

%% Rewrites one annotated type and returns `(vec 'ok new-type fact)`, where `fact` is the implicit
%% contract the annotation contributes over `subject` (nil when it contributes none).
% local
% -spec xal_t12_rw_type(any(), any(), #{any() => any()}, any(), #{any() => any()}) -> list(any()).
xal_t12_rw_type(Ty, Subject, Amap, Tmap, Srefs) ->
    Serr = xal_t12_symtype_error(Ty),
    Al = xal_t12_lookup_alias(Ty, Amap, Tmap),
    case (not (Serr =:= nil orelse Serr =:= [])) of
        true -> al_vec([nil, Serr]);
        false -> case ((not (Al =:= nil orelse Al =:= [])) andalso (al_car(Al) =:= symset)) of
            true -> xal_t12_sym_subject(al_cdr(Al), Subject);
            false -> case ((not (Al =:= nil orelse Al =:= [])) andalso (al_car(Al) =:= ctr)) of
                true -> Cr = xal_t18_rw_container(al_cdr(Al), Subject, Amap, Tmap),
                case (al_at(Cr, 0) =:= none) of
                    true -> al_vec([ok, Ty, nil]);
                    false -> Cr
                end;
                false -> case (not (Al =:= nil orelse Al =:= [])) of
                    true -> R = xal_t12_resolve_refine(al_cdr(Al), Amap, Tmap, al_put(#{}, Ty, true), 32),
                    case al_null(al_car(R)) of
                        true -> al_vec([nil, al_cdr(R)]);
                        false ->
                            al_vec([
                                ok,
                                al_car(al_cdr(R)),
                                xal_t12_conj(xal_t12_subst_list(al_cdr(al_cdr(R)), al_car(al_cdr(al_cdr(Al))), Subject, nil))
                            ])
                    end;
                    false -> case ((is_list(Ty) andalso Ty =/= []) andalso
                        al_truthy(xal_proper_list_p(Ty)) andalso
                        (xal_proper_list_len(Ty) =:= 2) andalso
                        is_atom(al_car(Ty)) andalso
                        (string:lowercase(al_str(al_car(Ty))) =:= "?") andalso
                        (not al_null(xal_t12_lookup_alias(al_car(al_cdr(Ty)), Amap, Tmap))) andalso
                        (al_car(xal_t12_lookup_alias(al_car(al_cdr(Ty)), Amap, Tmap)) =:= refine)) of
                        true -> Inner = al_car(al_cdr(Ty)),
                        Ial = xal_t12_lookup_alias(Inner, Amap, Tmap),
                        R_1 = xal_t12_resolve_refine(al_cdr(Ial), Amap, Tmap, al_put(#{}, Inner, true), 32),
                        case al_null(al_car(R_1)) of
                            true -> al_vec([nil, al_cdr(R_1)]);
                            false ->
                                al_vec([
                                    ok,
                                    ['?', al_car(al_cdr(R_1))],
                                    [
                                        'if',
                                        [null, Subject],
                                        true,
                                        xal_t12_conj(xal_t12_subst_list(al_cdr(al_cdr(R_1)), al_car(al_cdr(al_cdr(Ial))), Subject, nil))
                                    ]
                                ])
                        end;
                        false -> case (not al_null(xal_t12_symset_kind(Ty))) of
                            true -> xal_t12_sym_subject(Ty, Subject);
                            false -> case al_truthy(xal_t12_refine_form_p(Ty, Tmap)) of
                                true -> al_vec([
                                    nil,
                                    ("Type error: inline refinement type " ++ format_sexp(Ty) ++ " is not allowed in parameter or return position; declare a (type ...) alias")
                                ]);
                                false -> case al_truthy(xal_t12_refine_zero_pred_p(Ty, Tmap)) of
                                    true -> al_vec([
                                        nil,
                                        ("Type error: refinement type declares a binder but no predicate: " ++ format_sexp(Ty))
                                    ]);
                                    false -> case (not al_null(xal_t12_struct_invariant(Ty, Subject, Srefs))) of
                                        true -> al_vec([ok, Ty, xal_t12_struct_invariant(Ty, Subject, Srefs)]);
                                        false -> case ((is_list(Ty) andalso Ty =/= []) andalso
                                            al_truthy(xal_proper_list_p(Ty)) andalso
                                            (xal_proper_list_len(Ty) =:= 2) andalso
                                            is_atom(al_car(Ty)) andalso
                                            (string:lowercase(al_str(al_car(Ty))) =:= "?") andalso
                                            (not al_null(xal_t12_struct_invariant(al_car(al_cdr(Ty)), Subject, Srefs)))) of
                                            true -> al_vec([
                                                ok,
                                                Ty,
                                                ['if', [null, Subject], true, xal_t12_struct_invariant(al_car(al_cdr(Ty)), Subject, Srefs)]
                                            ]);
                                            false -> Cr_1 = xal_t18_rw_container(Ty, Subject, Amap, Tmap),
                                            case (al_at(Cr_1, 0) =:= none) of
                                                true -> al_vec([ok, Ty, nil]);
                                                false -> Cr_1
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

%% Keeps a closed singleton symbol union as a type and pairs it with its membership disjunction.
% local
% -spec xal_t12_sym_subject(any(), any()) -> list(any()).
xal_t12_sym_subject(Ty, Subject) ->
    K = xal_t12_symset_kind(Ty),
    case (K =:= nil orelse K =:= []) of
        true -> al_vec([nil, ("Type error: not a closed singleton symbol union: " ++ format_sexp(Ty))]);
        false -> al_vec([ok, Ty, xal_t12_symset_fact(xal_t12_symset_members(K), Subject, nil)])
    end.

%% Conjoins every refined-field invariant of a declared struct or ADT, instantiated at the
%% accessors of one subject value, so the invariant travels with the value through contracts.
% -spec xal_t12_struct_invariant(any(), any(), #{any() => any()}) -> any().
xal_t12_struct_invariant(Ty, Subject, Srefs) ->
    case (not (is_atom(Ty) andalso (not (Ty =:= nil orelse Ty =:= [])) andalso maps:is_key(Ty, Srefs))) of
        true -> nil;
        false -> xal_t12_conj(xal_t12_field_facts(maps:get(Ty, Srefs, nil), Subject, nil))
    end.

%% Instantiates each `(accessor . predicates)` entry of a type's invariant list at `subject`.
% -spec xal_t12_field_facts(any(), any(), list(any())) -> list(any()).
xal_t12_field_facts(Entries, Subject, Acc) ->
    case (not (is_list(Entries) andalso Entries =/= [])) of
        true -> lists:reverse(Acc);
        false ->
            E = al_car(Entries),
            AccSym = al_car(E),
            Binder = al_car(al_cdr(E)),
            Preds = al_cdr(al_cdr(E)),
            Term = [AccSym, Subject],
            xal_t12_field_facts(
                al_cdr(Entries),
                Subject,
                xal_rev_append(lists:reverse(xal_t12_subst_list(Preds, Binder, Term, nil)), Acc)
            )
    end.

%% Fresh binder for a field invariant derived from a symbol-union field type, which has no
%% user-written binder of its own.
% local
% -spec xal_t12_field_binder() -> atom().
xal_t12_field_binder() ->
    '__xal_t12_fv'.

%% Rewrites one field type and yields `(vec 'ok new-type binder preds)`; `binder` is nil when the
%% field carries no Wave-T12 invariant.
% local
% -spec xal_t12_rw_field_type(any(), #{any() => any()}, any()) -> list(any()).
xal_t12_rw_field_type(Ty, Amap, Tmap) ->
    B = xal_t12_field_binder(),
    NtHit = case al_truthy(xal_t21a_ntbase_p(Ty)) of
        true -> nil;
        false -> xal_t21a_field_ntref(Ty, Amap, B)
    end,
    Serr = xal_t12_symtype_error(Ty),
    Al = xal_t12_lookup_alias(Ty, Amap, Tmap),
    case al_truthy(xal_t21a_ntbase_p(Ty)) of
        true -> xal_t21a_rw_ntbase(Ty, Amap, Tmap);
        false -> case (not (NtHit =:= nil orelse NtHit =:= [])) of
            true -> NtHit;
            false -> case (not (Serr =:= nil orelse Serr =:= [])) of
                true -> al_vec([nil, Serr]);
                false -> case ((not (Al =:= nil orelse Al =:= [])) andalso (al_car(Al) =:= symset)) of
                    true -> al_vec([
                        ok,
                        al_cdr(Al),
                        B,
                        [xal_t12_symset_fact(xal_t12_symset_members(xal_t12_symset_kind(al_cdr(Al))), B, nil)]
                    ]);
                    false -> case ((not (Al =:= nil orelse Al =:= [])) andalso (al_car(Al) =:= ctr)) of
                        true -> al_vec([
                            nil,
                            ("Lean verify error: refined container " ++ al_str(Ty) ++ " is only modelled at function parameter and return boundaries")
                        ]);
                        false -> case (not (Al =:= nil orelse Al =:= [])) of
                            true -> R = xal_t12_resolve_refine(al_cdr(Al), Amap, Tmap, al_put(#{}, Ty, true), 32),
                            case al_null(al_car(R)) of
                                true -> al_vec([nil, al_cdr(R)]);
                                false -> al_vec([ok, al_car(al_cdr(R)), al_car(al_cdr(al_cdr(Al))), al_cdr(al_cdr(R))])
                            end;
                            false -> case ((is_list(Ty) andalso Ty =/= []) andalso
                                al_truthy(xal_proper_list_p(Ty)) andalso
                                (xal_proper_list_len(Ty) =:= 2) andalso
                                is_atom(al_car(Ty)) andalso
                                (string:lowercase(al_str(al_car(Ty))) =:= "?") andalso
                                (not al_null(xal_t12_lookup_alias(al_car(al_cdr(Ty)), Amap, Tmap))) andalso
                                (al_car(xal_t12_lookup_alias(al_car(al_cdr(Ty)), Amap, Tmap)) =:= refine)) of
                                true -> Inner = al_car(al_cdr(Ty)),
                                Ial = xal_t12_lookup_alias(Inner, Amap, Tmap),
                                R_1 = xal_t12_resolve_refine(al_cdr(Ial), Amap, Tmap, al_put(#{}, Inner, true), 32),
                                case al_null(al_car(R_1)) of
                                    true -> al_vec([nil, al_cdr(R_1)]);
                                    false ->
                                        al_vec([
                                            ok,
                                            ['?', al_car(al_cdr(R_1))],
                                            al_car(al_cdr(al_cdr(Ial))),
                                            [['if', [null, al_car(al_cdr(al_cdr(Ial)))], true, xal_t12_conj(al_cdr(al_cdr(R_1)))]]
                                        ])
                                end;
                                false -> case (not al_null(xal_t12_symset_kind(Ty))) of
                                    true -> al_vec([ok, Ty, B, [xal_t12_symset_fact(xal_t12_symset_members(xal_t12_symset_kind(Ty)), B, nil)]]);
                                    false -> case (al_truthy(xal_t12_refine_form_p(Ty, Tmap)) andalso
                                        (not al_null(xal_t12_lookup_alias(al_car(Ty), Amap, Tmap))) andalso
                                        (al_car(xal_t12_lookup_alias(al_car(Ty), Amap, Tmap)) =:= refine)) of
                                        true -> al_vec([
                                            nil,
                                            ("Type error: inline refined field may not refine the refinement alias " ++ al_str(al_car(Ty)) ++ "; declare a named (type ...) chain instead")
                                        ]);
                                        false -> case (al_truthy(xal_t12_refine_form_p(Ty, Tmap)) andalso
                                            (not al_null(xal_t12_refine_open_error(Ty)))) of
                                            true -> al_vec([nil, xal_t12_refine_open_error(Ty)]);
                                            false -> case al_truthy(xal_t12_refine_form_p(Ty, Tmap)) of
                                                true -> R_2 = xal_t12_resolve_refine(Ty, Amap, Tmap, #{}, 32),
                                                case al_null(al_car(R_2)) of
                                                    true -> al_vec([nil, al_cdr(R_2)]);
                                                    false -> al_vec([ok, al_car(al_cdr(R_2)), al_car(al_cdr(Ty)), al_cdr(al_cdr(R_2))])
                                                end;
                                                false -> case al_truthy(xal_t12_refine_zero_pred_p(Ty, Tmap)) of
                                                    true -> al_vec([nil, ("Type error: refined field declares a binder but no predicate: " ++ format_sexp(Ty))]);
                                                    false -> case (not al_null(xal_t18_check_field_ctr(Ty, Amap, Tmap))) of
                                                        true -> al_vec([nil, xal_t18_check_field_ctr(Ty, Amap, Tmap)]);
                                                        false -> al_vec([ok, Ty, nil, nil])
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

%% Rewrites fields for constructor checks, retaining their proofs only in the ADT model.
% local
% -spec xal_t12_rw_fields(any(), integer(), fun((any()) -> any()), #{any() => any()}, any(), boolean(), list(any()), list(any()), list(any())) -> {boolean(), any()}.
xal_t12_rw_fields(Fs, Idx, Accfn, Amap, Tmap, Adt, Facc, Iacc, Cacc) ->
    case (not (is_list(Fs) andalso Fs =/= [])) of
        true -> al_cons(true, al_vec([lists:reverse(Facc), lists:reverse(Iacc), lists:reverse(Cacc)]));
        false ->
            Fld = al_car(Fs),
            case (not ((is_list(Fld) andalso Fld =/= []) andalso
                al_truthy(xal_proper_list_p(Fld)) andalso
                (xal_proper_list_len(Fld) =:= 2) andalso
                is_atom(al_car(Fld)) andalso
                (not al_null(al_car(Fld))))) of
                true ->
                    xal_t12_rw_fields(
                        al_cdr(Fs),
                        al_wrap((Idx + 1)),
                        Accfn,
                        Amap,
                        Tmap,
                        Adt,
                        al_cons(Fld, Facc),
                        Iacc,
                        Cacc
                    );
                false ->
                    R = xal_t12_rw_field_type(al_car(al_cdr(Fld)), Amap, Tmap),
                    case al_null(al_at(R, 0)) of
                        true -> xal_t12_err(al_at(R, 1));
                        false -> case al_null(al_at(R, 2)) of
                            true -> xal_t12_rw_fields(
                                al_cdr(Fs),
                                al_wrap((Idx + 1)),
                                Accfn,
                                Amap,
                                Tmap,
                                Adt,
                                al_cons(Fld, Facc),
                                Iacc,
                                Cacc
                            );
                            false -> Base = al_at(R, 1),
                            Binder = al_at(R, 2),
                            Preds = al_at(R, 3),
                            Ty = case al_truthy(Adt) of
                                true -> xal_t14_ref_type(Base, Binder, Preds);
                                false -> Base
                            end,
                            Nf = [al_car(Fld), Ty],
                            Ent = [Accfn(al_car(Fld)) | al_cons(Binder, Preds)],
                            Cent = [Idx | al_cons(Binder, Preds)],
                            xal_t12_rw_fields(
                                al_cdr(Fs),
                                al_wrap((Idx + 1)),
                                Accfn,
                                Amap,
                                Tmap,
                                Adt,
                                al_cons(Nf, Facc),
                                al_cons(Ent, Iacc),
                                al_cons(Cent, Cacc)
                            )
                        end
                    end
            end
    end.

%% Rewrites a `struct` declaration, recording its accessor invariants (for parameter and return
%% positions) and its constructor and `-with-` obligations.
% local
% -spec xal_t12_rw_struct(any(), #{any() => any()}, any(), #{any() => any()}, #{any() => any()}) -> {boolean(), any()}.
xal_t12_rw_struct(F, Amap, Tmap, Srefs, Crefs) ->
    Hdr = case al_pairp(al_cdr(F)) of
        true -> xal_parse_type_header(al_car(al_cdr(F)));
        false -> nil
    end,
    case (Hdr =:= nil orelse Hdr =:= []) of
        true -> al_cons(true, al_vec([F, Srefs, Crefs]));
        false ->
            Sn = al_at(Hdr, 0),
            Fields = xal_defstruct_raw_fields_with(al_cdr(al_cdr(F)), Tmap, al_at(Hdr, 2)),
            R = xal_t12_rw_fields(
                Fields,
                0,
                fun(Fn) -> xal_struct_op_sym_get(Sn, Fn) end,
                xal_t12_amap_minus_tparams(Amap, al_at(Hdr, 1)),
                Tmap,
                nil,
                nil,
                nil,
                nil
            ),
            case al_null(al_car(R)) of
                true -> R;
                false ->
                    Info = al_cdr(R),
                    Nfs = al_at(Info, 0),
                    Ents = al_at(Info, 1),
                    Cents = al_at(Info, 2),
                    Nf = case ((is_list(Nfs) andalso Nfs =/= []) andalso
                        al_null(al_cdr(Nfs)) andalso
                        al_pairp(al_car(Nfs)) andalso
                        al_pairp(al_car(al_car(Nfs)))) of
                        true -> [al_car(F), al_car(al_cdr(F)), Nfs];
                        false -> [al_car(F) | al_cons(al_car(al_cdr(F)), Nfs)]
                    end,
                    case (Ents =:= nil orelse Ents =:= []) of
                        true -> al_cons(true, al_vec([F, Srefs, Crefs]));
                        false ->
                            al_cons(true, al_vec([
    Nf,
    al_put(Srefs, Sn, Ents),
    xal_t12_add_setter_refs(Sn, Cents, al_put(Crefs, xal_struct_op_sym_make(Sn), Cents), Nfs)
]))
                    end
            end
    end.

%% A declaration's own type parameters shadow same-named aliases inside its fields, as in the compiler: `a` in
%% `(data (G a) (Mk (v a)))` is the parameter even when `(type a ...)` declares a refinement.
% local
% -spec xal_t12_amap_minus_tparams(#{any() => any()}, any()) -> #{any() => any()}.
xal_t12_amap_minus_tparams(Amap, Tps) ->
    case (not (is_list(Tps) andalso Tps =/= [])) of
        true -> Amap;
        false -> case (is_atom(al_car(Tps)) andalso maps:is_key(al_car(Tps), Amap)) of
            true -> xal_t12_amap_minus_tparams(maps:remove(al_car(Tps), Amap), al_cdr(Tps));
            false -> xal_t12_amap_minus_tparams(Amap, al_cdr(Tps))
        end
    end.

%% Registers the `-with-<field>` obligation of every refined field: the setter takes the record
%% first, so the checked argument sits at index 1.
% local
% -spec xal_t12_add_setter_refs(any(), any(), #{any() => any()}, any()) -> #{any() => any()}.
xal_t12_add_setter_refs(Sn, Cents, Crefs, Nfs) ->
    case (not (is_list(Cents) andalso Cents =/= [])) of
        true -> Crefs;
        false ->
            E = al_car(Cents),
            Fidx = al_car(E),
            Fld = al_nth(Fidx, Nfs),
            Setter = xal_struct_op_sym_set(Sn, al_car(Fld)),
            xal_t12_add_setter_refs(Sn, al_cdr(Cents), al_put(Crefs, Setter, [al_cons(1, al_cdr(E))]), Nfs)
    end.

%% Rewrites one `data` variant, registering its constructor obligations under the variant name.
% local
% -spec xal_t12_rw_variant(any(), #{any() => any()}, any(), #{any() => any()}, list(any())) -> {boolean(), any()}.
xal_t12_rw_variant(V, Amap, Tmap, Crefs, Acc) ->
    case (not ((is_list(V) andalso V =/= []) andalso
        al_truthy(xal_proper_list_p(V)) andalso
        is_atom(al_car(V)) andalso
        (not al_null(al_car(V))))) of
        true -> [true | al_cons(al_cons(V, Acc), Crefs)];
        false ->
            Vn = al_car(V),
            R = xal_t12_rw_fields(
                al_cdr(V),
                0,
                fun(Fn) -> xal_sym_perm((al_str(Vn) ++ "-" ++ al_str(Fn))) end,
                Amap,
                Tmap,
                true,
                nil,
                nil,
                nil
            ),
            case al_null(al_car(R)) of
                true -> R;
                false ->
                    Info = al_cdr(R),
                    Cents = al_at(Info, 2),
                    Nv = case (Cents =:= nil orelse Cents =:= []) of
                        true -> V;
                        false -> al_cons(Vn, al_at(Info, 0))
                    end,
                    [true | al_cons(al_cons(Nv, Acc), case (Cents =:= nil orelse Cents =:= []) of
    true -> Crefs;
    false -> al_put(Crefs, Vn, Cents)
end)]
            end
    end.

%% Rewrites every variant of a `data` declaration in order.
% local
% -spec xal_t12_rw_variants(any(), #{any() => any()}, any(), #{any() => any()}, list(any())) -> {boolean(), any()}.
xal_t12_rw_variants(Vs, Amap, Tmap, Crefs, Acc) ->
    case (not (is_list(Vs) andalso Vs =/= [])) of
        true -> [true | al_cons(lists:reverse(Acc), Crefs)];
        false ->
            R = xal_t12_rw_variant(al_car(Vs), Amap, Tmap, Crefs, Acc),
            case al_null(al_car(R)) of
                true -> R;
                false -> xal_t12_rw_variants(al_cdr(Vs), Amap, Tmap, al_cdr(al_cdr(R)), al_car(al_cdr(R)))
            end
    end.

%% Rewrites a `data` declaration's refined variant fields and collects the constructor obligations.
%% The original form is kept untouched when no variant field carried a Wave-T12 annotation.
% local
% -spec xal_t12_rw_data(any(), #{any() => any()}, any(), #{any() => any()}) -> {boolean(), any()}.
xal_t12_rw_data(F, Amap, Tmap, Crefs) ->
    Hdr = case al_pairp(al_cdr(F)) of
        true -> xal_parse_type_header(al_car(al_cdr(F)));
        false -> nil
    end,
    R = xal_t12_rw_variants(
        al_cdr(al_cdr(F)),
        xal_t12_amap_minus_tparams(
            Amap,
            case (Hdr =:= nil orelse Hdr =:= []) of
                true -> nil;
                false -> al_at(Hdr, 1)
            end
        ),
        Tmap,
        Crefs,
        nil
    ),
    case al_null(al_car(R)) of
        true -> R;
        false -> case (al_cdr(al_cdr(R)) =:= Crefs) of
            true -> [true | al_cons(F, Crefs)];
            false -> [true | al_cons([al_car(F) | al_cons(al_car(al_cdr(F)), al_car(al_cdr(R)))], al_cdr(al_cdr(R)))]
        end
    end.

%% Rewrites a raw parameter list element by element, preserving the `(x T)` / `(x T pred)` /
%% bare-symbol / `&rest` spellings and accumulating one implicit fact per Wave-T12 annotation.
% local
% -spec xal_t12_rw_params(any(), #{any() => any()}, any(), #{any() => any()}, list(any()), list(any())) -> {boolean(), any()}.
xal_t12_rw_params(Ps, Amap, Tmap, Srefs, Pacc, Facts) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> [true | al_cons(lists:reverse(Pacc), lists:reverse(Facts))];
        false -> case (not (is_list(Ps) andalso Ps =/= [])) of
            true -> [true | al_cons(xal_append_fast(lists:reverse(Pacc), Ps), lists:reverse(Facts))];
            false -> case al_truthy(xal_rest_sym_p(al_car(Ps))) of
                true -> case al_truthy(xal_t12_rest_has_t12_p(al_cdr(Ps), Amap, Tmap)) of
                    true -> xal_t12_err("Type error: a Wave-T12 refinement or singleton symbol type is not allowed on a &rest parameter");
                    false -> [true | al_cons(xal_append_fast(lists:reverse(Pacc), Ps), lists:reverse(Facts))]
                end;
                false -> P = al_car(Ps),
                case (not ((is_list(P) andalso P =/= []) andalso
                    al_truthy(xal_proper_list_p(P)) andalso
                    ((xal_proper_list_len(P) =:= 2) orelse (xal_proper_list_len(P) =:= 3)) andalso
                    is_atom(al_car(P)) andalso
                    (not al_null(al_car(P))))) of
                    true -> xal_t12_rw_params(al_cdr(Ps), Amap, Tmap, Srefs, al_cons(P, Pacc), Facts);
                    false ->
                        R = xal_t12_rw_type(al_car(al_cdr(P)), al_car(P), Amap, Tmap, Srefs),
                        case al_null(al_at(R, 0)) of
                            true -> xal_t12_err(al_at(R, 1));
                            false ->
                                Np = case (xal_proper_list_len(P) =:= 2) of
                                    true -> [al_car(P), al_at(R, 1)];
                                    false -> [al_car(P), al_at(R, 1), al_nth(2, P)]
                                end,
                                xal_t12_rw_params(
                                    al_cdr(Ps),
                                    Amap,
                                    Tmap,
                                    Srefs,
                                    al_cons(Np, Pacc),
                                    case al_null(al_at(R, 2)) of
                                        true -> Facts;
                                        false -> al_cons(al_at(R, 2), Facts)
                                    end
                                )
                        end
                end
            end
        end
    end.

%% Does a `&rest` tail carry a Wave-T12 annotation the pass cannot model? Such a parameter is
%% rejected rather than silently losing its refinement.
% local
% -spec xal_t12_rest_has_t12_p(any(), #{any() => any()}, any()) -> boolean().
xal_t12_rest_has_t12_p(Rest, Amap, Tmap) ->
    case (not (is_list(Rest) andalso Rest =/= [])) of
        true -> nil;
        false -> case (al_pairp(al_car(Rest)) andalso
            al_truthy(xal_proper_list_p(al_car(Rest))) andalso
            (xal_proper_list_len(al_car(Rest)) =:= 2)) of
            true -> Ty = al_car(al_cdr(al_car(Rest))),
            case (not al_null(xal_t12_lookup_alias(Ty, Amap, Tmap))) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case (not al_null(xal_t12_symset_kind(Ty))) of
                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                        _ ->
                            xal_t12_refine_form_p(Ty, Tmap)
                    end
            end;
            false -> nil
        end
    end.

%% Rewrites a declared return type into its base plus the implicit `ensures` obligation on `result`.
% local
% -spec xal_t12_rw_ret(any(), #{any() => any()}, any(), #{any() => any()}) -> list(any()).
xal_t12_rw_ret(Rawret, Amap, Tmap, Srefs) ->
    case (Rawret =:= nil orelse Rawret =:= []) of
        true -> al_vec([ok, Rawret, nil]);
        false -> xal_t12_rw_type(Rawret, result, Amap, Tmap, Srefs)
    end.

%% Reports a length index that is not at the TOP LEVEL of a parameter or return type; nested
%% occurrences stay rejected exactly as they are for a literal index.
% local
% -spec xal_t12_nested_lenvar_p(any(), boolean(), any()) -> boolean().
xal_t12_nested_lenvar_p(Ty, TopP, Tparams) ->
    case (not (is_list(Ty) andalso Ty =/= [])) of
        true -> nil;
        false -> case (not al_truthy(xal_proper_list_p(Ty))) of
            true -> nil;
            false -> case ((not al_truthy(TopP)) andalso
                ((not al_null(xal_t12_type_lenvar(Ty, Tparams))) orelse
                    al_truthy(begin
                        P = xal_t12_vec_type_parts(Ty),
                        case (not (P =:= nil orelse P =:= [])) of
                            true ->
                                xal_t21c_lin_shape_p(al_cdr(P));
                            false -> nil
                        end
                    end))) of
                true -> true;
                false -> xal_t12_nested_lenvar_list(al_cdr(Ty), Tparams)
            end
        end
    end.

%% Walks the type-argument list looking for a nested length index.
% local
% -spec xal_t12_nested_lenvar_list(any(), any()) -> boolean().
xal_t12_nested_lenvar_list(Xs, Tparams) ->
    case (not (is_list(Xs) andalso Xs =/= [])) of
        true -> nil;
        false -> case al_truthy(xal_t12_nested_lenvar_p(al_car(Xs), nil, Tparams)) of
            true -> true;
            false -> xal_t12_nested_lenvar_list(al_cdr(Xs), Tparams)
        end
    end.

%% Collects the parameters whose top-level type carries length variable `lv` on a MODELLED base,
%% in declaration order; float lanes contribute nothing, so they never become an anchor.
% local
% -spec xal_t12_lenvar_params(any(), any(), any(), any(), list(any())) -> list(any()).
xal_t12_lenvar_params(Names, Types, Lv, Tparams, Acc) ->
    case ((not (is_list(Names) andalso Names =/= [])) orelse (not (is_list(Types) andalso Types =/= []))) of
        true -> lists:reverse(Acc);
        false ->
            Ty = al_car(Types),
            xal_t12_lenvar_params(
                al_cdr(Names),
                al_cdr(Types),
                Lv,
                Tparams,
                case ((xal_t12_type_lenvar(Ty, Tparams) =:= Lv) andalso
                    (not al_null(xal_t12_len_term(Ty, al_car(Names))))) of
                    true -> al_cons(al_cons(al_car(Names), Ty), Acc);
                    false -> Acc
                end
            )
    end.

%% Emits one relational entry precondition per non-anchor parameter sharing a length variable.
%% Only the EQUALITY is assumed, never an absolute length, which mirrors the compiled entry guard.
% local
% -spec xal_t12_lenvar_reqs(list(any()), any(), list(any())) -> list(any()).
xal_t12_lenvar_reqs(Ps, Anchor, Acc) ->
    case (not (is_list(Ps) andalso Ps =/= [])) of
        true -> lists:reverse(Acc);
        false ->
            P = al_car(Ps),
            Lt = xal_t12_len_term(al_cdr(P), al_car(P)),
            At0 = xal_t12_len_term(al_cdr(Anchor), al_car(Anchor)),
            xal_t12_lenvar_reqs(al_cdr(Ps), Anchor, al_cons(['=', Lt, At0], Acc))
    end.

%% Builds the implicit length facts of one length variable: the entry preconditions for its
%% parameters and, when the return type carries it, the length-preserving proof obligation.
% local
% -spec xal_t12_lenvar_facts(any(), any(), any(), any(), any()) -> list(any()).
xal_t12_lenvar_facts(Lv, Names, Types, Rawret, Tparams) ->
    Ps = xal_t12_lenvar_params(Names, Types, Lv, Tparams, nil),
    RetHas = (xal_t12_type_lenvar(Rawret, Tparams) =:= Lv),
    RetModelled = case al_truthy(RetHas) of
        true ->
            (not al_null(xal_t12_len_term(Rawret, result)));
        false -> nil
    end,
    case (al_truthy(RetHas) andalso (RetModelled =:= nil orelse RetModelled =:= [])) of
        true -> al_vec([
            nil,
            ("Type error: length variable " ++ al_str(Lv) ++ " appears in an unmodelled float-lane return type, which carries no provable " ++ "length obligation")
        ]);
        false -> case (al_truthy(RetHas) andalso (Ps =:= nil orelse Ps =:= [])) of
            true -> al_vec([
                nil,
                ("Type error: length variable " ++ al_str(Lv) ++ " appears in the return type with no modelled anchor parameter to discharge it")
            ]);
            false -> case (Ps =:= nil orelse Ps =:= []) of
                true -> al_vec([ok, nil, nil]);
                false -> Anchor = al_car(Ps),
                Reqs = xal_t12_lenvar_reqs(al_cdr(Ps), Anchor, nil),
                Ens = case al_truthy(RetModelled) of
                    true -> [['=', xal_t12_len_term(Rawret, result), xal_t12_len_term(al_cdr(Anchor), al_car(Anchor))]];
                    false -> nil
                end,
                al_vec([ok, Reqs, Ens])
            end
        end
    end.

%% Rejects a header parameter used as a length variable and an element type variable at once, in
%% ANY position: a bare `(b N)` parameter, a nested `(vec (list N) N)` element, or a `-> N` return.
% local
% -spec xal_t12_lenvar_elem_clash(any(), any(), any()) -> boolean().
xal_t12_lenvar_elem_clash(Types, Lv, Rawret) ->
    case (not (is_list(Types) andalso Types =/= [])) of
        true -> xal_t12_ty_nonlen_mentions_p(Rawret, Lv);
        false -> case al_truthy(xal_t12_ty_nonlen_mentions_p(al_car(Types), Lv)) of
            true -> true;
            false -> xal_t12_lenvar_elem_clash(al_cdr(Types), Lv, Rawret)
        end
    end.

%% Walks every header type parameter, validating it and accumulating its implicit length facts.
% local
% -spec xal_t12_lenvar_loop(any(), any(), any(), any(), any(), list(any()), list(any())) -> {boolean(), any()}.
xal_t12_lenvar_loop(Tps, Names, Types, Rawret, Tparams, Racc, Eacc) ->
    case (not (is_list(Tps) andalso Tps =/= [])) of
        true -> [true | al_cons(lists:reverse(Racc), lists:reverse(Eacc))];
        false ->
            Lv = al_car(Tps),
            case (al_null(xal_t12_lenvar_params(Names, Types, Lv, Tparams, nil)) andalso
                (not (xal_t12_type_lenvar(Rawret, Tparams) =:= Lv)) andalso
                al_null(xal_t12_lenvar_any_p(Types, Lv, Tparams))) of
                true -> xal_t12_lenvar_loop(al_cdr(Tps), Names, Types, Rawret, Tparams, Racc, Eacc);
                false -> case al_truthy(xal_t12_lenvar_elem_clash(Types, Lv, Rawret)) of
                    true -> xal_t12_err(("Type error: header parameter " ++ al_str(Lv) ++ " is used as both a length variable and an element type variable"));
                    false -> R = xal_t12_lenvar_facts(Lv, Names, Types, Rawret, Tparams),
                    case al_null(al_at(R, 0)) of
                        true -> xal_t12_err(al_at(R, 1));
                        false ->
                            xal_t12_lenvar_loop(
                                al_cdr(Tps),
                                Names,
                                Types,
                                Rawret,
                                Tparams,
                                xal_rev_append(lists:reverse(al_at(R, 1)), Racc),
                                xal_rev_append(lists:reverse(al_at(R, 2)), Eacc)
                            )
                    end
                end
            end
    end.

%% Does any parameter type mention `lv` in its top-level length slot, modelled lane or not?
% local
% -spec xal_t12_lenvar_any_p(any(), any(), any()) -> boolean().
xal_t12_lenvar_any_p(Types, Lv, Tparams) ->
    case (not (is_list(Types) andalso Types =/= [])) of
        true -> nil;
        false -> case (xal_t12_type_lenvar(al_car(Types), Tparams) =:= Lv) of
            true -> true;
            false -> xal_t12_lenvar_any_p(al_cdr(Types), Lv, Tparams)
        end
    end.

%% Rejects a free (header-unbound) length symbol and a nested length index anywhere in a signature.
% local
% -spec xal_t12_check_len_shapes(any(), any(), any()) -> string() | nil.
xal_t12_check_len_shapes(Types, Rawret, Tparams) ->
    case (is_list(Types) andalso Types =/= []) of
        true -> Fv = xal_t12_free_lenvar(al_car(Types), Tparams),
        case (not (Fv =:= nil orelse Fv =:= [])) of
            true -> ("Type error: free length variable " ++ al_str(Fv) ++ " is not bound by the enclosing generic header");
            false -> case al_truthy(xal_t12_nested_lenvar_p(al_car(Types), true, Tparams)) of
                true -> "Type error: a length index is only allowed at the top level of a parameter or return type";
                false -> xal_t12_check_len_shapes(al_cdr(Types), Rawret, Tparams)
            end
        end;
        false -> Fv_1 = xal_t12_free_lenvar(Rawret, Tparams),
        case (not (Fv_1 =:= nil orelse Fv_1 =:= [])) of
            true -> ("Type error: free length variable " ++ al_str(Fv_1) ++ " is not bound by the enclosing generic header");
            false -> case al_truthy(xal_t12_nested_lenvar_p(Rawret, true, Tparams)) of
                true -> "Type error: a length index is only allowed at the top level of a parameter or return type";
                false -> nil
            end
        end
    end.

%% Is this expression a `case` form? Its key lists are DATUM lists, never calls, so the walker
%% must not descend into them.
% local
% -spec xal_t12_case_form_p(any()) -> boolean().
xal_t12_case_form_p(E) ->
    case (is_list(E) andalso E =/= []) of
        true ->
            case al_truthy(xal_proper_list_p(E)) of
                true ->
                    ((xal_proper_list_len(E) >= 2) andalso (al_car(E) =:= 'case'));
                false -> nil
            end;
        false -> nil
    end.

%% Pushes the scrutinee and every clause BODY of a `case` onto the walk stack, skipping the keys.
% local
% -spec xal_t12_push_case(any(), list(any())) -> list(any()).
xal_t12_push_case(Cls, Stk) ->
    case (not (is_list(Cls) andalso Cls =/= [])) of
        true -> Stk;
        false ->
            Cl = al_car(Cls),
            xal_t12_push_case(
                al_cdr(Cls),
                case ((is_list(Cl) andalso Cl =/= []) andalso al_pairp(al_cdr(Cl))) of
                    true -> xal_rev_append(al_cdr(Cl), Stk);
                    false -> Stk
                end
            )
    end.

%% Is this expression a `match` form?  Its PATTERNS are binder syntax, not calls: `(Wrap m)` names a
%% constructor pattern, so descending into it would read a constructor application that is not there.
% local
% -spec xal_t12_match_form_p(any()) -> boolean().
xal_t12_match_form_p(E) ->
    case (is_list(E) andalso E =/= []) of
        true ->
            case al_truthy(xal_proper_list_p(E)) of
                true ->
                    ((xal_proper_list_len(E) >= 2) andalso
                        ((al_car(E) =:= match) orelse (al_car(E) =:= 'recv-match')));
                false -> nil
            end;
        false -> nil
    end.

%% Pushes only the guard and body of every `match` clause, never its pattern.
% local
% -spec xal_t12_push_match(any(), list(any())) -> list(any()).
xal_t12_push_match(Cls, Stk) ->
    case (not (is_list(Cls) andalso Cls =/= [])) of
        true -> Stk;
        false ->
            Sr = xal_split_match_clause(al_car(Cls)),
            xal_t12_push_match(
                al_cdr(Cls),
                case al_null(al_at(Sr, 0)) of
                    true -> Stk;
                    false ->
                        xal_rev_append(
                            al_at(Sr, 4),
                            case al_truthy(al_at(Sr, 2)) of
                                true -> al_cons(al_at(Sr, 3), Stk);
                                false -> Stk
                            end
                        )
                end
            )
    end.

%% Collects every compound subexpression of a body, treating `case` key lists and `match` patterns
%% as opaque data so a key or pattern named like an operator can never be mistaken for a call.
% local
% -spec xal_t12_walk(list(any()), list(any())) -> list(any()).
xal_t12_walk(Stk, Acc) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Acc;
        false ->
            E = al_car(Stk),
            Rem = al_cdr(Stk),
            case al_truthy(xal_t12_case_form_p(E)) of
                true -> xal_t12_walk(al_cons(al_car(al_cdr(E)), xal_t12_push_case(al_cdr(al_cdr(E)), Rem)), al_cons(E, Acc));
                false -> case al_truthy(xal_t12_match_form_p(E)) of
                    true -> xal_t12_walk(al_cons(al_car(al_cdr(E)), xal_t12_push_match(al_cdr(al_cdr(E)), Rem)), Acc);
                    false -> case ((is_list(E) andalso E =/= []) andalso
                        al_truthy(xal_proper_list_p(E)) andalso
                        is_atom(al_car(E)) andalso
                        (not al_null(al_car(E)))) of
                        true -> xal_t12_walk(xal_rev_append(al_cdr(E), Rem), al_cons(E, Acc));
                        false -> case (is_list(E) andalso E =/= []) of
                            true -> xal_t12_walk([al_car(E) | al_cons(al_cdr(E), Rem)], Acc);
                            false -> xal_t12_walk(Rem, Acc)
                        end
                    end
                end
            end
    end.

%% Every compound node of a function body, in an unspecified but stable order.
% local
% -spec xal_t12_body_nodes(any()) -> list(any()).
xal_t12_body_nodes(Body) ->
    xal_t12_walk([Body], nil).

%% Is every symbol occurring in an argument position of this expression a function parameter?
%% Only such an expression can be lifted into a contract, where no local binding is in scope.
% local
% -spec xal_t12_params_only_p(any(), #{any() => boolean()}) -> boolean().
xal_t12_params_only_p(E, Pset) ->
    case al_truthy(xal_t12_quote_form_p(E)) of
        true -> true;
        false -> case (is_atom(E) andalso (not (E =:= nil orelse E =:= [])) andalso (not (E =:= true))) of
            true -> maps:is_key(E, Pset);
            false -> case (not (is_list(E) andalso E =/= [])) of
                true -> true;
                false -> case (not al_truthy(xal_proper_list_p(E))) of
                    true -> nil;
                    false -> case is_atom(al_car(E)) of
                        true -> xal_t12_params_only_list(al_cdr(E), Pset);
                        false -> nil
                    end
                end
            end
        end
    end.

%% Applies the parameter-scope test across an argument list.
% local
% -spec xal_t12_params_only_list(any(), #{any() => boolean()}) -> boolean().
xal_t12_params_only_list(Xs, Pset) ->
    case (not (is_list(Xs) andalso Xs =/= [])) of
        true -> true;
        false -> case al_truthy(xal_t12_params_only_p(al_car(Xs), Pset)) of
            true -> xal_t12_params_only_list(al_cdr(Xs), Pset);
            false -> nil
        end
    end.

%% Turns one constructor entry into the obligation its argument must satisfy, or reports that the
%% argument is not expressible as a contract term in parameter scope.
% local
% -spec xal_t12_ctor_obls(any(), any(), #{any() => boolean()}, string(), list(any())) -> {boolean(), any()}.
xal_t12_ctor_obls(Ents, Args, Pset, What, Acc) ->
    case (not (is_list(Ents) andalso Ents =/= [])) of
        true -> al_cons(true, lists:reverse(Acc));
        false ->
            E = al_car(Ents),
            Idx = al_car(E),
            Binder = al_car(al_cdr(E)),
            Preds = al_cdr(al_cdr(E)),
            case (Idx >= xal_proper_list_len(Args)) of
                true -> al_cons(true, lists:reverse(Acc));
                false ->
                    A = al_nth(Idx, Args),
                    case (not al_truthy(xal_t12_params_only_p(A, Pset))) of
                        true -> xal_t12_err(("Lean verify error: cannot discharge the field invariant of " ++ What ++ " because argument " ++ format_sexp(A) ++ " is not expressible over the function parameters"));
                        false ->
                            xal_t12_ctor_obls(
                                al_cdr(Ents),
                                Args,
                                Pset,
                                What,
                                xal_rev_append(lists:reverse(xal_t12_subst_list(Preds, Binder, A, nil)), Acc)
                            )
                    end
            end
    end.

%% Collects the field-invariant obligations of every constructor and `-with-` call in a body, so a
%% value that would violate its declared invariant is refuted by the kernel instead of accepted.
% local
% -spec xal_t12_collect_ctor_ens(list(any()), #{any() => any()}, #{any() => boolean()}, list(any())) -> {boolean(), any()}.
xal_t12_collect_ctor_ens(Nodes, Crefs, Pset, Acc) ->
    case (Nodes =:= nil orelse Nodes =:= []) of
        true -> al_cons(true, lists:reverse(Acc));
        false ->
            E = al_car(Nodes),
            case (not ((is_list(E) andalso E =/= []) andalso
                al_truthy(xal_proper_list_p(E)) andalso
                is_atom(al_car(E)) andalso
                maps:is_key(al_car(E), Crefs))) of
                true -> xal_t12_collect_ctor_ens(al_cdr(Nodes), Crefs, Pset, Acc);
                false ->
                    R = xal_t12_ctor_obls(maps:get(al_car(E), Crefs, nil), al_cdr(E), Pset, al_str(al_car(E)), nil),
                    case al_null(al_car(R)) of
                        true -> R;
                        false -> xal_t12_collect_ctor_ens(al_cdr(Nodes), Crefs, Pset, xal_rev_append(lists:reverse(al_cdr(R)), Acc))
                    end
            end
    end.

%% A raw positional vector write could install a field value violating a declared invariant, so it
%% is rejected on any value whose static type is a declared `struct` or `data` type.
% local
% -spec xal_t12_check_vec_set(list(any()), #{any() => any()}, #{any() => boolean()}) -> string() | nil.
xal_t12_check_vec_set(Nodes, Tyof, Decls) ->
    case (Nodes =:= nil orelse Nodes =:= []) of
        true -> nil;
        false ->
            E = al_car(Nodes),
            case (not ((is_list(E) andalso E =/= []) andalso
                al_truthy(xal_proper_list_p(E)) andalso
                (xal_proper_list_len(E) >= 2) andalso
                is_atom(al_car(E)) andalso
                ((al_car(E) =:= 'vec-set') orelse
                    (al_car(E) =:= 'vec-set!') orelse
                    (al_car(E) =:= 'pvec-set') orelse
                    (al_car(E) =:= put)) andalso
                is_atom(al_car(al_cdr(E))) andalso
                maps:is_key(al_car(al_cdr(E)), Tyof) andalso
                maps:is_key(maps:get(al_car(al_cdr(E)), Tyof, nil), Decls))) of
                true -> xal_t12_check_vec_set(al_cdr(Nodes), Tyof, Decls);
                false -> ("Lean verify error: " ++ al_str(al_car(E)) ++ " on a value of declared type " ++ al_str(maps:get(al_car(al_cdr(E)), Tyof, nil)) ++ " is rejected: a raw positional write could violate a field invariant")
            end
    end.

%% Validates one `case` arm key against a symbol-kinded scrutinee, returning the key's name or an
%% error.  A quoted key is the two-element datum `(quote s)`, which `h.equal` never matches
%% against a symbol, so it is rejected rather than silently translated.
% local
% -spec xal_t12_case_key(any(), any(), boolean()) -> {boolean(), any()}.
xal_t12_case_key(K, Members, Closed) ->
    case al_truthy(xal_t12_quote_form_p(K)) of
        true -> xal_t12_err(("Lean verify error: quoted-symbol case key " ++ format_sexp(K) ++ " can never match a symbol scrutinee; write the bare key (" ++ format_sexp(al_car(al_cdr(K))) ++ ")"));
        false -> case (not al_truthy(xal_t12_sym_ok_p(K))) of
            true -> case al_truthy(Closed) of
                true -> xal_t12_err(("Lean verify error: unreachable case key " ++ format_sexp(K) ++ " against a closed singleton symbol union"));
                false -> [true]
            end;
            false -> case (al_truthy(Closed) andalso al_null(xal_t12_member_p(al_str(K), Members))) of
                true -> xal_t12_err(("Lean verify error: unreachable case key " ++ al_str(K) ++ " is not a member of the closed singleton symbol union"));
                false -> al_cons(true, al_str(K))
            end
        end
    end.

%% Walks one arm's key list, rejecting duplicates within the arm and across arms.
% local
% -spec xal_t12_case_keys(any(), any(), boolean(), #{string() => boolean()}) -> {boolean(), any()}.
xal_t12_case_keys(Ks, Members, Closed, Seen) ->
    case (not (is_list(Ks) andalso Ks =/= [])) of
        true -> al_cons(true, Seen);
        false ->
            R = xal_t12_case_key(al_car(Ks), Members, Closed),
            case al_null(al_car(R)) of
                true -> R;
                false -> case al_null(al_cdr(R)) of
                    true -> xal_t12_case_keys(al_cdr(Ks), Members, Closed, Seen);
                    false -> case maps:is_key(al_cdr(R), Seen) of
                        true -> xal_t12_err(("Lean verify error: duplicate case key " ++ al_cdr(R) ++ " in a case over a symbol scrutinee"));
                        false -> xal_t12_case_keys(al_cdr(Ks), Members, Closed, al_put(Seen, al_cdr(R), true))
                    end
                end
            end
    end.

%% Validates every arm of one `case`, returning the set of covered members and whether a `t`/`else`
%% catch-all arm is present.  A catch-all always satisfies coverage and is never redundant.
% local
% -spec xal_t12_case_arms(any(), any(), boolean(), #{string() => boolean()}, boolean()) -> {boolean(), any()}.
xal_t12_case_arms(Cls, Members, Closed, Seen, CatchAll) ->
    case (not (is_list(Cls) andalso Cls =/= [])) of
        true -> [true | al_cons(Seen, CatchAll)];
        false ->
            Cl = al_car(Cls),
            case (not ((is_list(Cl) andalso Cl =/= []) andalso al_pairp(al_cdr(Cl)))) of
                true -> xal_t12_case_arms(al_cdr(Cls), Members, Closed, Seen, CatchAll);
                false ->
                    Keys = al_car(Cl),
                    case ((Keys =:= true) orelse (Keys =:= 'else')) of
                        true -> xal_t12_case_arms(al_cdr(Cls), Members, Closed, Seen, true);
                        false ->
                            R = xal_t12_case_keys(
                                case ((is_list(Keys) andalso Keys =/= []) andalso al_truthy(xal_proper_list_p(Keys))) of
                                    true -> Keys;
                                    false -> [Keys]
                                end,
                                Members,
                                Closed,
                                Seen
                            ),
                            case al_null(al_car(R)) of
                                true -> R;
                                false -> xal_t12_case_arms(al_cdr(Cls), Members, Closed, al_cdr(R), CatchAll)
                            end
                    end
            end
    end.

%% Names the first union member no arm covers, so the diagnostic points at the missing arm.
% local
% -spec xal_t12_first_uncovered(any(), #{string() => boolean()}) -> string() | nil.
xal_t12_first_uncovered(Members, Seen) ->
    case (not (is_list(Members) andalso Members =/= [])) of
        true -> nil;
        false -> case maps:is_key(al_car(Members), Seen) of
            true -> xal_t12_first_uncovered(al_cdr(Members), Seen);
            false -> al_car(Members)
        end
    end.

%% Checks one `case` whose scrutinee is a symbol-kinded local: a closed union must be covered by its arms
%% or by a catch-all, and a plain `sym` scrutinee always needs a catch-all. A narrowed closed union (`inf` = t)
%% stays open under a catch-all while enforcing exact coverage without one.
% local
% -spec xal_t12_check_one_case(any(), any(), boolean(), boolean()) -> string() | nil.
xal_t12_check_one_case(E, Members, Closed, Inf) ->
    Hasdef = xal_t12_case_has_default_p(al_cdr(al_cdr(E))),
    StrictKeys = case al_truthy(Closed) of
        true ->
            (not (al_truthy(Hasdef) andalso al_truthy(Inf)));
        false -> nil
    end,
    R = xal_t12_case_arms(al_cdr(al_cdr(E)), Members, StrictKeys, #{}, nil),
    case al_null(al_car(R)) of
        true -> al_cdr(R);
        false -> case al_truthy(al_cdr(al_cdr(R))) of
            true -> nil;
            false -> case (not al_truthy(Closed)) of
                true -> ("Lean verify error: case on the plain sym scrutinee " ++ format_sexp(al_car(al_cdr(E))) ++ " needs a t/else arm; a bare sym is not a closed union");
                false -> Miss = xal_t12_first_uncovered(Members, al_car(al_cdr(R))),
                case (Miss =:= nil orelse Miss =:= []) of
                    true -> nil;
                    false -> ("Lean verify error: case over a closed singleton symbol union does not cover member " ++ Miss ++ " and has no t/else arm")
                end
            end
        end
    end.

%% True when any clause of a `case` form is a `t`/`else` catch-all.
% local
% -spec xal_t12_case_has_default_p(any()) -> boolean().
xal_t12_case_has_default_p(Cls) ->
    case (not (is_list(Cls) andalso Cls =/= [])) of
        true -> nil;
        false -> case (al_pairp(al_car(Cls)) andalso
            ((al_car(al_car(Cls)) =:= true) orelse (al_car(al_car(Cls)) =:= 'else'))) of
            true -> true;
            false -> xal_t12_case_has_default_p(al_cdr(Cls))
        end
    end.

%% Narrows `symof` (mapping local -> `(vec closed-p members inf-p)`) under a branch condition and polarity.
% local
% -spec xal_t12_narrow_symof(any(), boolean(), #{any() => any()}) -> #{any() => any()}.
xal_t12_narrow_symof(CondE, Pol, Symof) ->
    case (not ((is_list(CondE) andalso CondE =/= []) andalso
        al_truthy(xal_proper_list_p(CondE)) andalso
        is_atom(al_car(CondE)))) of
        true -> Symof;
        false ->
            Hd = al_car(CondE),
            Args = al_cdr(CondE),
            N = xal_proper_list_len(al_cdr(CondE)),
            case ((Hd =:= 'not') andalso (N =:= 1)) of
                true -> xal_t12_narrow_symof(al_car(Args), (not al_truthy(Pol)), Symof);
                false -> case ((Hd =:= 'and') andalso al_truthy(Pol)) of
                    true -> xal_t12_narrow_symof_list(Args, true, Symof);
                    false -> case ((Hd =:= 'or') andalso (not al_truthy(Pol))) of
                        true -> xal_t12_narrow_symof_list(Args, nil, Symof);
                        false -> case (((Hd =:= eq) orelse (Hd =:= equal)) andalso (N =:= 2)) of
                            true -> A = al_nth(0, Args),
                            B = al_nth(1, Args),
                            An = xal_t12_symlit_name(A),
                            Bn = xal_t12_symlit_name(B),
                            V = case (is_atom(A) andalso (not (Bn =:= nil orelse Bn =:= []))) of
                                true -> A;
                                false -> case (is_atom(B) andalso (not (An =:= nil orelse An =:= []))) of
                                    true -> B;
                                    false -> nil
                                end
                            end,
                            Nm = case (An =:= nil orelse An =:= []) of
                                true -> Bn;
                                false -> An
                            end,
                            case ((V =:= nil orelse V =:= []) orelse
                                (Nm =:= nil orelse Nm =:= []) orelse
                                (not maps:is_key(V, Symof))) of
                                true -> Symof;
                                false ->
                                    Ent = maps:get(V, Symof, nil),
                                    case al_null(al_at(Ent, 0)) of
                                        true ->
                                            case al_truthy(Pol) of
                                                true -> al_put(Symof, V, al_vec([true, [Nm], true]));
                                                false -> Symof
                                            end;
                                        false ->
                                            Ms = al_at(Ent, 1),
                                            case al_truthy(Pol) of
                                                true ->
                                                    case al_truthy(xal_t12_member_p(Nm, Ms)) of
                                                        true -> al_put(Symof, V, al_vec([true, [Nm], true]));
                                                        false -> Symof
                                                    end;
                                                false ->
                                                    Rest = xal_t12_drop_member(Nm, Ms, nil),
                                                    case (Rest =:= nil orelse Rest =:= []) of
                                                        true -> Symof;
                                                        false -> al_put(Symof, V, al_vec([true, Rest, true]))
                                                    end
                                            end
                                    end
                            end;
                            false -> Symof
                        end
                    end
                end
            end
    end.

%% Folds `xal-t12-narrow-symof` across a list of conjuncts or negated disjuncts.
% local
% -spec xal_t12_narrow_symof_list(any(), boolean(), #{any() => any()}) -> #{any() => any()}.
xal_t12_narrow_symof_list(Cs, Pol, Symof) ->
    case (not (is_list(Cs) andalso Cs =/= [])) of
        true -> Symof;
        false -> xal_t12_narrow_symof_list(al_cdr(Cs), Pol, xal_t12_narrow_symof(al_car(Cs), Pol, Symof))
    end.

%% Walks an expression list validating every `case` with flow-sensitive `symof` narrowing.
% local
% -spec xal_t12_check_cases_list(any(), #{any() => any()}) -> string() | nil.
xal_t12_check_cases_list(Es, Symof) ->
    case (not (is_list(Es) andalso Es =/= [])) of
        true -> nil;
        false ->
            M = xal_t12_check_cases_expr(al_car(Es), Symof),
            case (M =:= nil orelse M =:= []) of
                true -> xal_t12_check_cases_list(al_cdr(Es), Symof);
                false -> M
            end
    end.

%% Walks `cond` clauses sequentially, propagating negated test narrowings to subsequent clauses.
% local
% -spec xal_t12_check_cases_cond(any(), #{any() => any()}) -> string() | nil.
xal_t12_check_cases_cond(Cls, Symof) ->
    case (not (is_list(Cls) andalso Cls =/= [])) of
        true -> nil;
        false ->
            Cl = al_car(Cls),
            case (not (is_list(Cl) andalso Cl =/= [])) of
                true -> xal_t12_check_cases_cond(al_cdr(Cls), Symof);
                false ->
                    Test = al_car(Cl),
                    M1 = xal_t12_check_cases_expr(Test, Symof),
                    case (not (M1 =:= nil orelse M1 =:= [])) of
                        true -> M1;
                        false ->
                            M2 = xal_t12_check_cases_list(al_cdr(Cl), xal_t12_narrow_symof(Test, true, Symof)),
                            case (not (M2 =:= nil orelse M2 =:= [])) of
                                true -> M2;
                                false -> xal_t12_check_cases_cond(al_cdr(Cls), xal_t12_narrow_symof(Test, nil, Symof))
                            end
                    end
            end
    end.

%% Walks `case` clause bodies without descending into datum key lists.
% local
% -spec xal_t12_check_cases_cls(any(), #{any() => any()}) -> string() | nil.
xal_t12_check_cases_cls(Cls, Symof) ->
    case (not (is_list(Cls) andalso Cls =/= [])) of
        true -> nil;
        false ->
            Cl = al_car(Cls),
            case ((is_list(Cl) andalso Cl =/= []) andalso al_pairp(al_cdr(Cl))) of
                true ->
                    M = xal_t12_check_cases_list(al_cdr(Cl), Symof),
                    case (M =:= nil orelse M =:= []) of
                        true -> xal_t12_check_cases_cls(al_cdr(Cls), Symof);
                        false -> M
                    end;
                false -> xal_t12_check_cases_cls(al_cdr(Cls), Symof)
            end
    end.

%% Walks `match` clause guards and bodies, skipping patterns.
% local
% -spec xal_t12_check_cases_match(any(), #{any() => any()}) -> string() | nil.
xal_t12_check_cases_match(Cls, Symof) ->
    case (not (is_list(Cls) andalso Cls =/= [])) of
        true -> nil;
        false ->
            Sr = xal_split_match_clause(al_car(Cls)),
            case al_null(al_at(Sr, 0)) of
                true -> xal_t12_check_cases_match(al_cdr(Cls), Symof);
                false ->
                    M1 = case al_truthy(al_at(Sr, 2)) of
                        true -> xal_t12_check_cases_expr(al_at(Sr, 3), Symof);
                        false -> nil
                    end,
                    case (not (M1 =:= nil orelse M1 =:= [])) of
                        true -> M1;
                        false ->
                            M2 = xal_t12_check_cases_list(al_at(Sr, 4), Symof),
                            case (M2 =:= nil orelse M2 =:= []) of
                                true -> xal_t12_check_cases_match(al_cdr(Cls), Symof);
                                false -> M2
                            end
                    end
            end
    end.

%% Flow-sensitive `case` audit over one expression, narrowing `symof` across `if`, `cond`, `and` and `or`.
% local
% -spec xal_t12_check_cases_expr(any(), #{any() => any()}) -> string() | nil.
xal_t12_check_cases_expr(E, Symof) ->
    case (not ((is_list(E) andalso E =/= []) andalso al_truthy(xal_proper_list_p(E)))) of
        true -> nil;
        false ->
            Hd = al_car(E),
            Args = al_cdr(E),
            case (not is_atom(Hd)) of
                true -> xal_t12_check_cases_list(E, Symof);
                false -> case (Hd =:= quote) of
                    true -> nil;
                    false -> case ((Hd =:= 'if') andalso (xal_proper_list_len(Args) >= 2)) of
                        true -> C = al_nth(0, Args),
                        M1 = xal_t12_check_cases_expr(C, Symof),
                        case (not (M1 =:= nil orelse M1 =:= [])) of
                            true -> M1;
                            false ->
                                M2 = xal_t12_check_cases_expr(al_nth(1, Args), xal_t12_narrow_symof(C, true, Symof)),
                                case (not (M2 =:= nil orelse M2 =:= [])) of
                                    true -> M2;
                                    false -> case (xal_proper_list_len(Args) >= 3) of
                                        true -> xal_t12_check_cases_expr(al_nth(2, Args), xal_t12_narrow_symof(C, nil, Symof));
                                        false -> nil
                                    end
                                end
                        end;
                        false -> case (Hd =:= 'cond') of
                            true -> xal_t12_check_cases_cond(Args, Symof);
                            false -> case al_truthy(xal_t12_case_form_p(E)) of
                                true -> M1_1 = xal_t12_check_cases_expr(al_car(al_cdr(E)), Symof),
                                case (not (M1_1 =:= nil orelse M1_1 =:= [])) of
                                    true -> M1_1;
                                    false ->
                                        M2_1 = case (is_atom(al_car(al_cdr(E))) andalso maps:is_key(al_car(al_cdr(E)), Symof)) of
                                            true ->
                                                Ent = maps:get(al_car(al_cdr(E)), Symof, nil),
                                                xal_t12_check_one_case(E, al_at(Ent, 1), al_at(Ent, 0), al_at(Ent, 2));
                                            false -> nil
                                        end,
                                        case (not (M2_1 =:= nil orelse M2_1 =:= [])) of
                                            true -> M2_1;
                                            false -> xal_t12_check_cases_cls(al_cdr(al_cdr(E)), Symof)
                                        end
                                end;
                                false -> case al_truthy(xal_t12_match_form_p(E)) of
                                    true -> M1_2 = xal_t12_check_cases_expr(al_car(al_cdr(E)), Symof),
                                    case (M1_2 =:= nil orelse M1_2 =:= []) of
                                        true -> xal_t12_check_cases_match(al_cdr(al_cdr(E)), Symof);
                                        false -> M1_2
                                    end;
                                    false -> xal_t12_check_cases_list(Args, Symof)
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Statically known length descriptor of one argument: `(lit . k)` when the caller's declared type
%% carries a literal length, `(var . M)` for a rigid caller length variable, nil when unknown.
% local
% -spec xal_t12_arg_len_desc(any(), #{any() => any()}, any()) -> any().
xal_t12_arg_len_desc(A, Tyof, Tparams) ->
    case (not (is_atom(A) andalso maps:is_key(A, Tyof))) of
        true -> nil;
        false ->
            Ty = maps:get(A, Tyof, nil),
            Parts = xal_t12_vec_type_parts(Ty),
            case (Parts =:= nil orelse Parts =:= []) of
                true -> nil;
                false -> case (not al_null(xal_vec_len_lit_p(al_cdr(Parts)))) of
                    true -> al_cons(lit, al_cdr(Parts));
                    false -> case (not al_null(xal_t12_type_lenvar(Ty, Tparams))) of
                        true -> al_cons(var, al_cdr(Parts));
                        false -> nil
                    end
                end
            end
    end.

%% Prints a length descriptor for the rejection message.
% local
% -spec xal_t12_desc_str(any()) -> string().
xal_t12_desc_str(D) ->
    case (al_car(D) =:= lit) of
        true -> al_str(al_cdr(D));
        false -> ("rigid " ++ al_str(al_cdr(D)))
    end.

%% Compares the caller-side descriptors bound to ONE callee length variable, rejecting a call that
%% would instantiate it two different ways.
% local
% -spec xal_t12_check_one_lv(any(), any(), any(), any(), #{any() => any()}, any(), any(), boolean(), boolean()) -> string() | nil.
xal_t12_check_one_lv(Descs, Args, Lv, Callee, Tyof, Tparams, Known, Modelled, Unknown) ->
    case (not (is_list(Descs) andalso Descs =/= [])) of
        true ->
            case (al_truthy(Unknown) andalso (Modelled =:= nil orelse Modelled =:= [])) of
                true -> ("Type error: call to " ++ al_str(Callee) ++ " cannot pin length variable " ++ al_str(Lv) ++ " on an unmodelled float lane; no proof obligation would check it");
                false -> nil
            end;
        false ->
            D = al_car(Descs),
            A = case (is_list(Args) andalso Args =/= []) of
                true -> al_car(Args);
                false -> nil
            end,
            Hit = ((is_list(D) andalso D =/= []) andalso (al_car(D) =:= Lv)),
            Cur = case al_truthy(Hit) of
                true -> xal_t12_arg_len_desc(A, Tyof, Tparams);
                false -> nil
            end,
            Rest = case (is_list(Args) andalso Args =/= []) of
                true -> al_cdr(Args);
                false -> nil
            end,
            Mod2 = case Modelled of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case al_truthy(Hit) of true -> al_cdr(D); false -> nil end
            end,
            Unk2 = case Unknown of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    case al_truthy(Hit) of true -> (Cur =:= nil orelse Cur =:= []); false -> nil end
            end,
            case (Cur =:= nil orelse Cur =:= []) of
                true -> xal_t12_check_one_lv(al_cdr(Descs), Rest, Lv, Callee, Tyof, Tparams, Known, Mod2, Unk2);
                false -> case (Known =:= nil orelse Known =:= []) of
                    true -> xal_t12_check_one_lv(al_cdr(Descs), Rest, Lv, Callee, Tyof, Tparams, Cur, Mod2, Unk2);
                    false -> case (Known =:= Cur) of
                        true -> xal_t12_check_one_lv(al_cdr(Descs), Rest, Lv, Callee, Tyof, Tparams, Known, Mod2, Unk2);
                        false -> ("Type error: call to " ++ al_str(Callee) ++ " instantiates length variable " ++ al_str(Lv) ++ " as both " ++ xal_t12_desc_str(Known) ++ " and " ++ xal_t12_desc_str(Cur))
                    end
                end
            end
    end.

%% Checks every length variable a callee binds, at one call site.
% local
% -spec xal_t12_check_call_lvs(any(), any(), any(), any(), #{any() => any()}, any()) -> string() | nil.
xal_t12_check_call_lvs(Lvs, Descs, Args, Callee, Tyof, Tparams) ->
    case (not (is_list(Lvs) andalso Lvs =/= [])) of
        true -> nil;
        false ->
            Msg = xal_t12_check_one_lv(Descs, Args, al_car(Lvs), Callee, Tyof, Tparams, nil, nil, nil),
            case (Msg =:= nil orelse Msg =:= []) of
                true -> xal_t12_check_call_lvs(al_cdr(Lvs), Descs, Args, Callee, Tyof, Tparams);
                false -> Msg
            end
    end.

%% Validates length agreement at every call to a length-indexed callee inside one body.
% local
% -spec xal_t12_check_calls(list(any()), #{any() => any()}, #{any() => any()}, any()) -> string() | nil.
xal_t12_check_calls(Nodes, Lvsigs, Tyof, Tparams) ->
    case (Nodes =:= nil orelse Nodes =:= []) of
        true -> nil;
        false ->
            E = al_car(Nodes),
            case (not ((is_list(E) andalso E =/= []) andalso
                al_truthy(xal_proper_list_p(E)) andalso
                is_atom(al_car(E)) andalso
                maps:is_key(al_car(E), Lvsigs))) of
                true -> xal_t12_check_calls(al_cdr(Nodes), Lvsigs, Tyof, Tparams);
                false ->
                    Sig = maps:get(al_car(E), Lvsigs, nil),
                    Msg = xal_t12_check_call_lvs(al_car(Sig), al_cdr(Sig), al_cdr(E), al_car(E), Tyof, Tparams),
                    case (Msg =:= nil orelse Msg =:= []) of
                        true -> xal_t12_check_calls(al_cdr(Nodes), Lvsigs, Tyof, Tparams);
                        false -> Msg
                    end
            end
    end.

%% Builds `name -> declared type` for the fixed parameters, used by the length-descriptor and
%% raw-positional-write checks.
% local
% -spec xal_t12_type_env(any(), any(), #{any() => any()}) -> #{any() => any()}.
xal_t12_type_env(Names, Types, Acc) ->
    case ((not (is_list(Names) andalso Names =/= [])) orelse (not (is_list(Types) andalso Types =/= []))) of
        true -> Acc;
        false ->
            xal_t12_type_env(
                al_cdr(Names),
                al_cdr(Types),
                case al_null(al_car(Types)) of
                    true -> Acc;
                    false -> al_put(Acc, al_car(Names), al_car(Types))
                end
            )
    end.

%% Resolves one parameter's symbol-kind entry: `(vec t members nil)` for a closed singleton symbol
%% union, `(vec nil nil nil)` for a plain `sym`, nil when the parameter is not symbol-kinded.
% local
% -spec xal_t12_sym_entry(any(), #{any() => any()}, any()) -> any().
xal_t12_sym_entry(Ty, Amap, Tmap) ->
    Al = xal_t12_lookup_alias(Ty, Amap, Tmap),
    Eff = case ((not (Al =:= nil orelse Al =:= [])) andalso (al_car(Al) =:= symset)) of
        true -> al_cdr(Al);
        false -> Ty
    end,
    K = xal_t12_symset_kind(Eff),
    case (not (K =:= nil orelse K =:= [])) of
        true -> al_vec([true, xal_t12_symset_members(K), nil]);
        false -> case (is_atom(Ty) andalso
            (not (Ty =:= nil orelse Ty =:= [])) andalso
            al_truthy(begin
                S = xal_unbang_type_str(Ty),
                ((S =:= "sym") orelse (S =:= "symbol"))
            end)) of
            true -> al_vec([nil, nil, nil]);
            false -> nil
        end
    end.

%% Builds the symbol-scrutinee environment the `case` audit consults.
% local
% -spec xal_t12_sym_env(any(), any(), #{any() => any()}, any(), #{any() => any()}) -> #{any() => any()}.
xal_t12_sym_env(Names, Types, Amap, Tmap, Acc) ->
    case ((not (is_list(Names) andalso Names =/= [])) orelse (not (is_list(Types) andalso Types =/= []))) of
        true -> Acc;
        false ->
            E = xal_t12_sym_entry(al_car(Types), Amap, Tmap),
            xal_t12_sym_env(
                al_cdr(Names),
                al_cdr(Types),
                Amap,
                Tmap,
                case (E =:= nil orelse E =:= []) of
                    true -> Acc;
                    false -> al_put(Acc, al_car(Names), E)
                end
            )
    end.

%% Maps a parameter name to its declared type SYMBOL, for the declared-struct/ADT write guard.
% local
% -spec xal_t12_decl_env(any(), any(), #{any() => any()}) -> #{any() => any()}.
xal_t12_decl_env(Names, Types, Acc) ->
    case ((not (is_list(Names) andalso Names =/= [])) orelse (not (is_list(Types) andalso Types =/= []))) of
        true -> Acc;
        false ->
            xal_t12_decl_env(
                al_cdr(Names),
                al_cdr(Types),
                case (is_atom(al_car(Types)) andalso (not al_null(al_car(Types)))) of
                    true -> al_put(Acc, al_car(Names), al_car(Types));
                    false -> Acc
                end
            )
    end.

%% Wraps a list of contract expressions as `(requires ...)` or `(ensures ...)` forms.
% local
% -spec xal_t12_contract_forms(atom(), any(), list(any())) -> list(any()).
xal_t12_contract_forms(Kw, Xs, Acc) ->
    case (not (is_list(Xs) andalso Xs =/= [])) of
        true -> lists:reverse(Acc);
        false -> xal_t12_contract_forms(Kw, al_cdr(Xs), al_cons([Kw, al_car(Xs)], Acc))
    end.

%% Runs the three body audits of one function: flow-sensitive `case` well-formedness over symbol scrutinees,
%% the raw positional write guard, and static call-site length agreement.
% local
% -spec xal_t12_body_audits(any(), list(any()), #{any() => any()}, #{any() => any()}, #{any() => boolean()}, #{any() => any()}, any(), #{any() => any()}) -> string() | nil.
xal_t12_body_audits(Bforms, Nodes, Symof, Tyof, Decls, Lvsigs, Tparams, Denv) ->
    M1 = xal_t12_check_cases_list(Bforms, Symof),
    case (not (M1 =:= nil orelse M1 =:= [])) of
        true -> M1;
        false ->
            M2 = xal_t12_check_vec_set(Nodes, Denv, Decls),
            case (not (M2 =:= nil orelse M2 =:= [])) of
                true -> M2;
                false -> xal_t12_check_calls(Nodes, Lvsigs, Tyof, Tparams)
            end
    end.

%% Rewrites one `def`/`def-`/`defun`/`defun-local`: erases Wave-T12 annotations to their base
%% types and prepends the implicit `requires` (pure functions only) and `ensures` they denote.
% local
% -spec xal_t12_rw_defun(any(), #{any() => any()}, any(), #{any() => any()}, #{any() => any()}, #{any() => boolean()}, #{any() => any()}) -> {boolean(), any()}.
xal_t12_rw_defun(F, Amap, Tmap, Srefs, Crefs, Decls, Lvsigs) ->
    Hres = xal_parse_defun_header_checked(al_car(al_cdr(F))),
    Praw = al_nth(2, F),
    case (al_null(al_car(Hres)) orelse (not al_truthy(xal_proper_list_p(Praw)))) of
        true -> al_cons(true, F);
        false ->
            Hr = al_cdr(Hres),
            Tparams = al_at(Hr, 1),
            Sig = xal_mod_split_defun_sig(al_cdr(al_cdr(al_cdr(F)))),
            Hasret = al_at(Sig, 0),
            Rawret = al_at(Sig, 1),
            Hascap = al_at(Sig, 2),
            Rawcap = al_at(Sig, 3),
            Bforms = al_at(Sig, 4),
            Pinfo = xal_parse_param_list_with(Praw, true),
            case al_null(al_car(Pinfo)) of
                true -> al_cons(true, F);
                false ->
                    Info = al_cdr(Pinfo),
                    Names = al_at(Info, 0),
                    Types = al_at(Info, 1),
                    HasCmp = xal_t21c_sig_has_compound_p(
                        Types,
                        case al_truthy(Hasret) of
                            true -> Rawret;
                            false -> nil
                        end
                    ),
                    ShapeMsg = case al_truthy(HasCmp) of
                        true -> nil;
                        false ->
                            xal_t12_check_len_shapes(
                                Types,
                                case al_truthy(Hasret) of
                                    true -> Rawret;
                                    false -> nil
                                end,
                                Tparams
                            )
                    end,
                    case (not (ShapeMsg =:= nil orelse ShapeMsg =:= [])) of
                        true -> xal_t12_err(ShapeMsg);
                        false ->
                            xal_t12_rw_defun_in(
                                F,
                                Hr,
                                Praw,
                                Tparams,
                                Hasret,
                                Rawret,
                                Hascap,
                                Rawcap,
                                Bforms,
                                Names,
                                Types,
                                Amap,
                                Tmap,
                                Srefs,
                                Crefs,
                                Decls,
                                Lvsigs
                            )
                    end
            end
    end.

%% Second half of the function rewrite: fact generation, body audits and reassembly.
% local
% -spec xal_t12_rw_defun_in(any(), any(), any(), any(), boolean(), any(), boolean(), any(), any(), any(), any(), #{any() => any()}, any(), #{any() => any()}, #{any() => any()}, #{any() => boolean()}, #{any() => any()}) -> {boolean(), any()}.
xal_t12_rw_defun_in(F, Hr, Praw, Tparams, Hasret, Rawret, Hascap, Rawcap, Bforms, Names, Types, Amap, Tmap, Srefs, Crefs, Decls, Lvsigs) ->
    Lvr = case al_truthy(xal_t21c_sig_has_compound_p(
        Types,
        case al_truthy(Hasret) of
            true -> Rawret;
            false -> nil
        end
    )) of
        true ->
            xal_t21c_vlen_sig_facts(
                Names,
                Types,
                case al_truthy(Hasret) of
                    true -> Rawret;
                    false -> nil
                end,
                Tparams,
                al_str(al_at(Hr, 0))
            );
        false ->
            xal_t12_lenvar_loop(
                Tparams,
                Names,
                Types,
                case al_truthy(Hasret) of
                    true -> Rawret;
                    false -> nil
                end,
                Tparams,
                nil,
                nil
            )
    end,
    Pr = xal_t12_rw_params(Praw, Amap, Tmap, Srefs, nil, nil),
    Rr = xal_t12_rw_ret(
        case al_truthy(Hasret) of
            true -> Rawret;
            false -> nil
        end,
        Amap,
        Tmap,
        Srefs
    ),
    case al_null(al_car(Lvr)) of
        true -> Lvr;
        false -> case al_null(al_car(Pr)) of
            true -> Pr;
            false -> case al_null(al_at(Rr, 0)) of
                true -> xal_t12_err(al_at(Rr, 1));
                false -> Scope = xal_t12_scope_info(Bforms),
                Counts = al_car(Scope),
                Als = al_cdr(Scope),
                Pset = xal_t12_drop_shadowed(maps:keys(Counts), xal_t12_syms_loop([Names], #{}), Counts),
                Nodes = xal_t12_body_nodes(Bforms),
                Tyof = xal_t12_scope_env(xal_t12_type_env(Names, Types, #{}), Counts, Als, 4),
                Denv = xal_t12_scope_env(xal_t12_decl_env(Names, Types, #{}), Counts, Als, 4),
                Symof = xal_t12_scope_env(xal_t12_sym_env(Names, Types, Amap, Tmap, #{}), Counts, Als, 4),
                Audit = xal_t12_body_audits(Bforms, Nodes, Symof, Tyof, Decls, Lvsigs, Tparams, Denv),
                Ctor = case (Audit =:= nil orelse Audit =:= []) of
                    true -> xal_t12_collect_ctor_ens(Nodes, Crefs, Pset, nil);
                    false -> [true]
                end,
                case (not (Audit =:= nil orelse Audit =:= [])) of
                    true -> xal_t12_err(Audit);
                    false -> case al_null(al_car(Ctor)) of
                        true -> Ctor;
                        false -> PureP = xal_t12_pure_p(Hascap, Rawcap),
                        Reqs = case al_truthy(PureP) of
                            true -> xal_append_fast(al_cdr(al_cdr(Pr)), al_car(al_cdr(Lvr)));
                            false -> nil
                        end,
                        Ens = xal_append_fast(
                            case al_null(al_at(Rr, 2)) of
                                true -> nil;
                                false -> [al_at(Rr, 2)]
                            end,
                            xal_append_fast(al_cdr(al_cdr(Lvr)), al_cdr(Ctor))
                        ),
                        Cforms = xal_append_fast(
                            xal_t12_contract_forms(requires, Reqs, nil),
                            xal_t12_contract_forms(ensures, Ens, nil)
                        ),
                        Tail = xal_append_fast(Cforms, Bforms),
                        Withcap = case al_truthy(Hascap) of
                            true -> al_cons(Rawcap, Tail);
                            false -> Tail
                        end,
                        Nrest = case al_truthy(Hasret) of
                            true -> ['->' | al_cons(al_at(Rr, 1), Withcap)];
                            false -> Withcap
                        end,
                        [true | [al_car(F) | [al_car(al_cdr(F)) | al_cons(al_car(al_cdr(Pr)), Nrest)]]]
                    end
                end
            end
        end
    end.

%% `xal-collect-type-names-loop` pre-scans only `struct` and `data`, so the pass adds the 0-arity
%% `(type ...)` alias names itself: a refinement may chain on another refined alias, and a binder
%% may not shadow a declared type name.
% local
% -spec xal_t12_add_alias_names(any(), any()) -> any().
xal_t12_add_alias_names(Forms, Tmap) ->
    case (not (is_list(Forms) andalso Forms =/= [])) of
        true -> Tmap;
        false ->
            F = al_car(Forms),
            case ((xal_t12_head_name(F) =:= "type") andalso
                (xal_proper_list_len(F) >= 3) andalso
                is_atom(al_car(al_cdr(F))) andalso
                (not al_null(al_car(al_cdr(F)))) andalso
                (not (al_car(al_cdr(F)) =:= true))) of
                true -> xal_t12_add_alias_names(al_cdr(Forms), al_put(Tmap, al_car(al_cdr(F)), 0));
                false -> xal_t12_add_alias_names(al_cdr(Forms), Tmap)
            end
    end.

%% Collects the names of every declared `struct` and `data` type, whose values may only be built
%% through their generated constructors.
% local
% -spec xal_t12_collect_decls(any(), #{any() => boolean()}) -> #{any() => boolean()}.
xal_t12_collect_decls(Forms, Acc) ->
    case (not (is_list(Forms) andalso Forms =/= [])) of
        true -> Acc;
        false ->
            F = al_car(Forms),
            Hn = xal_t12_head_name(F),
            case (((Hn =:= "struct") orelse (Hn =:= "defstruct") orelse (Hn =:= "data")) andalso
                (xal_proper_list_len(F) >= 2)) of
                true ->
                    Hdr = xal_parse_type_header(al_car(al_cdr(F))),
                    xal_t12_collect_decls(
                        al_cdr(Forms),
                        case (Hdr =:= nil orelse Hdr =:= []) of
                            true -> Acc;
                            false -> al_put(Acc, al_at(Hdr, 0), true)
                        end
                    );
                false -> xal_t12_collect_decls(al_cdr(Forms), Acc)
            end
    end.

%% Per-parameter length-variable descriptor list of one signature (nil where a parameter carries
%% no length variable), paired with the distinct length variables the signature binds.
% local
% -spec xal_t12_sig_descs(any(), any(), list(any()), list(any())) -> {any(), any()}.
xal_t12_sig_descs(Types, Tparams, Acc, Lvs) ->
    case (not (is_list(Types) andalso Types =/= [])) of
        true -> al_cons(lists:reverse(Lvs), lists:reverse(Acc));
        false ->
            Lv = xal_t12_type_lenvar(al_car(Types), Tparams),
            xal_t12_sig_descs(
                al_cdr(Types),
                Tparams,
                al_cons(case (Lv =:= nil orelse Lv =:= []) of
                    true -> nil;
                    false -> al_cons(Lv, (not al_null(xal_t12_len_term(al_car(Types), x))))
                end, Acc),
                case ((Lv =:= nil orelse Lv =:= []) orelse (not al_null(member(Lv, Lvs)))) of
                    true -> Lvs;
                    false -> al_cons(Lv, Lvs)
                end
            )
    end.

%% Builds the table of length-indexed callee signatures the call-site agreement check consults.
% local
% -spec xal_t12_collect_lvsigs(any(), #{any() => any()}) -> #{any() => any()}.
xal_t12_collect_lvsigs(Forms, Acc) ->
    case (not (is_list(Forms) andalso Forms =/= [])) of
        true -> Acc;
        false ->
            F = al_car(Forms),
            case (not al_truthy(xal_t12_defun_form_p(F))) of
                true -> xal_t12_collect_lvsigs(al_cdr(Forms), Acc);
                false ->
                    Hres = xal_parse_defun_header_checked(al_car(al_cdr(F))),
                    Pinfo = case al_truthy(xal_proper_list_p(al_nth(2, F))) of
                        true -> xal_parse_param_list_with(al_nth(2, F), true);
                        false -> [nil]
                    end,
                    case (al_null(al_car(Hres)) orelse al_null(al_car(Pinfo)) orelse al_null(al_at(al_cdr(Hres), 1))) of
                        true -> xal_t12_collect_lvsigs(al_cdr(Forms), Acc);
                        false ->
                            Hr = al_cdr(Hres),
                            Sd = xal_t12_sig_descs(al_at(al_cdr(Pinfo), 1), al_at(Hr, 1), nil, nil),
                            xal_t12_collect_lvsigs(
                                al_cdr(Forms),
                                case al_null(al_car(Sd)) of
                                    true -> Acc;
                                    false -> al_put(Acc, al_at(Hr, 0), Sd)
                                end
                            )
                    end
            end
    end.

%% First rewriting pass: `struct` and `data` declarations, which must be known before any function
%% can reference their field invariants.
% local
% -spec xal_t12_pass_decls(any(), #{any() => any()}, any(), list(any()), #{any() => any()}, #{any() => any()}) -> {boolean(), any()}.
xal_t12_pass_decls(Forms, Amap, Tmap, Acc, Srefs, Crefs) ->
    case (not (is_list(Forms) andalso Forms =/= [])) of
        true -> al_cons(true, al_vec([lists:reverse(Acc), Srefs, Crefs]));
        false ->
            F = al_car(Forms),
            Hn = xal_t12_head_name(F),
            case (((Hn =:= "struct") orelse (Hn =:= "defstruct")) andalso (xal_proper_list_len(F) >= 2)) of
                true -> R = xal_t12_rw_struct(F, Amap, Tmap, Srefs, Crefs),
                case al_null(al_car(R)) of
                    true -> R;
                    false ->
                        xal_t12_pass_decls(
                            al_cdr(Forms),
                            Amap,
                            Tmap,
                            al_cons(al_at(al_cdr(R), 0), Acc),
                            al_at(al_cdr(R), 1),
                            al_at(al_cdr(R), 2)
                        )
                end;
                false -> case ((Hn =:= "data") andalso (xal_proper_list_len(F) >= 2)) of
                    true -> R_1 = xal_t12_rw_data(F, Amap, Tmap, Crefs),
                    case al_null(al_car(R_1)) of
                        true -> R_1;
                        false ->
                            xal_t12_pass_decls(
                                al_cdr(Forms),
                                Amap,
                                Tmap,
                                al_cons(al_car(al_cdr(R_1)), Acc),
                                Srefs,
                                al_cdr(al_cdr(R_1))
                            )
                    end;
                    false -> xal_t12_pass_decls(al_cdr(Forms), Amap, Tmap, al_cons(F, Acc), Srefs, Crefs)
                end
            end
    end.

%% Second rewriting pass: every function declaration, plus removal of the consumed Wave-T12
%% `(type ...)` alias forms, which have no meaning left once their targets are inlined.
% local
% -spec xal_t12_pass_defuns(any(), #{any() => any()}, any(), #{any() => any()}, #{any() => any()}, #{any() => boolean()}, #{any() => any()}, list(any())) -> {boolean(), any()}.
xal_t12_pass_defuns(Forms, Amap, Tmap, Srefs, Crefs, Decls, Lvsigs, Acc) ->
    case (not (is_list(Forms) andalso Forms =/= [])) of
        true -> al_cons(true, lists:reverse(Acc));
        false ->
            F = al_car(Forms),
            case ((xal_t12_head_name(F) =:= "type") andalso
                (xal_proper_list_len(F) =:= 3) andalso
                is_atom(al_car(al_cdr(F))) andalso
                maps:is_key(al_car(al_cdr(F)), Amap) andalso
                (al_car(maps:get(al_car(al_cdr(F)), Amap, nil)) =:= refine)) of
                true -> R = xal_t12_rw_field_type(al_car(al_cdr(F)), Amap, Tmap),
                case al_null(al_at(R, 0)) of
                    true -> xal_t12_err(al_at(R, 1));
                    false ->
                        xal_t12_pass_defuns(
                            al_cdr(Forms),
                            Amap,
                            Tmap,
                            Srefs,
                            Crefs,
                            Decls,
                            Lvsigs,
                            al_cons([type, al_car(al_cdr(F)), xal_t14_ref_type(al_at(R, 1), al_at(R, 2), al_at(R, 3))], Acc)
                        )
                end;
                false -> case ((xal_t12_head_name(F) =:= "type") andalso
                    (xal_proper_list_len(F) =:= 3) andalso
                    is_atom(al_car(al_cdr(F))) andalso
                    maps:is_key(al_car(al_cdr(F)), Amap) andalso
                    (al_car(maps:get(al_car(al_cdr(F)), Amap, nil)) =:= ctr)) of
                    true -> Cr = xal_t18_rw_container(al_cdr(maps:get(al_car(al_cdr(F)), Amap, nil)), '__xal_a', Amap, Tmap),
                    case (al_at(Cr, 0) =:= ok) of
                        true ->
                            xal_t12_pass_defuns(
                                al_cdr(Forms),
                                Amap,
                                Tmap,
                                Srefs,
                                Crefs,
                                Decls,
                                Lvsigs,
                                al_cons([type, al_car(al_cdr(F)), al_at(Cr, 1)], Acc)
                            );
                        false -> xal_t12_err(al_at(Cr, 1))
                    end;
                    false -> case al_truthy(xal_t12_defun_form_p(F)) of
                        true -> R_1 = xal_t12_rw_defun(F, Amap, Tmap, Srefs, Crefs, Decls, Lvsigs),
                        case al_null(al_car(R_1)) of
                            true -> R_1;
                            false ->
                                xal_t12_pass_defuns(
                                    al_cdr(Forms),
                                    Amap,
                                    Tmap,
                                    Srefs,
                                    Crefs,
                                    Decls,
                                    Lvsigs,
                                    al_cons(al_cdr(R_1), Acc)
                                )
                        end;
                        false -> xal_t12_pass_defuns(al_cdr(Forms), Amap, Tmap, Srefs, Crefs, Decls, Lvsigs, al_cons(F, Acc))
                    end
                end
            end
    end.

%% Rejects a singleton symbol literal left in a container, map, option or any other nested type
%% position, where nothing can discharge its membership fact.
% local
% -spec xal_t12_check_nested(any()) -> string() | nil.
xal_t12_check_nested(Forms) ->
    case (not (is_list(Forms) andalso Forms =/= [])) of
        true -> nil;
        false ->
            F = al_car(Forms),
            case ((xal_t12_head_name(F) =:= "type") andalso
                (xal_proper_list_len(F) =:= 3) andalso
                al_truthy(xal_t12_nested_symlit_p(al_nth(2, F), true))) of
                true -> ("Type error: singleton symbol type is only valid in parameter, return, field and " ++ "alias positions, not nested in " ++ format_sexp(al_nth(2, F)));
                false -> xal_t12_check_nested(al_cdr(Forms))
            end
    end.

%% Entry point: desugars Wave-T12 features #4, #5 and #6 into the existing implicit-contract
%% pipeline, leaving every other form untouched.  Runs before type-alias expansion, so the rest of
%% the extractor only ever sees syntax it already models.
% -spec xal_t12_desugar_forms(any()) -> {boolean(), any()}.
xal_t12_desugar_forms(Forms) ->
    Tmap = xal_t12_add_alias_names(Forms, xal_collect_type_names_loop(Forms, #{})),
    xal_let_ok(
        (amap0(xal_t12_collect_aliases(Forms, Tmap, #{})))(),
        begin
            Amap = xal_t12_forward_aliases(Forms, amap0, 8),
            Nested = xal_t12_check_nested(Forms),
            Cyc = xal_t12_validate_aliases(maps:keys(Amap), Amap, Tmap),
            Hyg = case (Nested =:= nil orelse Nested =:= []) of
                true -> xal_t12_check_binders(Forms, Tmap, xal_t12_collect_blocked(Forms, #{}));
                false -> nil
            end,
            Pre = case (not (Nested =:= nil orelse Nested =:= [])) of
                true -> Nested;
                false -> case (not (Cyc =:= nil orelse Cyc =:= [])) of
                    true -> Cyc;
                    false -> Hyg
                end
            end,
            case (not (Pre =:= nil orelse Pre =:= [])) of
                true -> xal_t12_err(Pre);
                false ->
                    xal_let_ok(
                        (d1(xal_t12_pass_decls(Forms, xal_t21a_with_ntrefs(Forms, Amap, Tmap), Tmap, nil, #{}, #{})))(),
                        begin
                            Forms1 = al_at(d1, 0),
                            Srefs = al_at(d1, 1),
                            Crefs = al_at(d1, 2),
                            xal_t12_pass_defuns(
                                Forms1,
                                Amap,
                                Tmap,
                                Srefs,
                                Crefs,
                                xal_t12_collect_decls(Forms1, #{}),
                                xal_t12_collect_lvsigs(Forms1, #{}),
                                nil
                            )
                        end
                    )
            end
        end
    ).

%% Binder names introduced by one `let`-style binding list, paired with the bare symbol each is
%% bound to when there is one, which is what makes an alias resolvable.
% local
% -spec xal_t12_let_binders(any(), #{any() => integer()}, #{any() => any()}) -> {any(), any()}.
xal_t12_let_binders(Binds, Counts, Als) ->
    case (not (is_list(Binds) andalso Binds =/= [])) of
        true -> al_cons(Counts, Als);
        false ->
            B = al_car(Binds),
            Lp = case ((is_list(B) andalso B =/= []) andalso (xal_proper_list_len(B) =:= 2)) of
                true -> xal_let_lhs_parts(al_car(B));
                false -> nil
            end,
            case (Lp =:= nil orelse Lp =:= []) of
                true ->
                    xal_t12_let_binders(
                        al_cdr(Binds),
                        case (is_list(B) andalso B =/= []) of
                            true -> xal_t12_bump(Counts, xal_let_lhs_sym(al_car(B)));
                            false -> Counts
                        end,
                        Als
                    );
                false ->
                    V = al_at(Lp, 0),
                    Rhs = al_car(al_cdr(B)),
                    xal_t12_let_binders(
                        al_cdr(Binds),
                        xal_t12_bump(Counts, V),
                        case (is_atom(Rhs) andalso (not (Rhs =:= nil orelse Rhs =:= [])) andalso (not (Rhs =:= true))) of
                            true -> al_put(Als, V, Rhs);
                            false -> Als
                        end
                    )
            end
    end.

%% Counts one more lexical binding of a name; a name bound more than once never yields an alias.
% local
% -spec xal_t12_bump(#{any() => integer()}, any()) -> #{any() => integer()}.
xal_t12_bump(Counts, V) ->
    case (not (is_atom(V) andalso (not (V =:= nil orelse V =:= [])) andalso (not (V =:= true)))) of
        true -> Counts;
        false -> al_put(Counts, V, al_wrap((1 + al_map_get_or(Counts, V, 0))))
    end.

%% Counts every symbol appearing in a binder region (a `bind` variable list, a lambda parameter
%% list or a `match` pattern), deliberately over-collecting so shadowing is never missed.
% local
% -spec xal_t12_bump_all(any(), #{any() => integer()}) -> #{any() => integer()}.
xal_t12_bump_all(E, Counts) ->
    xal_t12_bump_keys(maps:keys(xal_t12_syms_loop([E], #{})), Counts).

%% Folds a collected symbol set into the shadowing counts.
% local
% -spec xal_t12_bump_keys(any(), #{any() => integer()}) -> #{any() => integer()}.
xal_t12_bump_keys(Ks, Counts) ->
    case (not (is_list(Ks) andalso Ks =/= [])) of
        true -> Counts;
        false -> xal_t12_bump_keys(al_cdr(Ks), xal_t12_bump(Counts, al_car(Ks)))
    end.

%% Walks a body recording every lexically bound name and every single-binding `let` alias of a
%% bare symbol.  The constructor, `case` and call-site audits all read this, so a parameter whose
%% name is shadowed anywhere loses its meaning and an alias of a parameter gains it.
% local
% -spec xal_t12_scope_loop(list(any()), #{any() => integer()}, #{any() => any()}) -> {any(), any()}.
xal_t12_scope_loop(Stk, Counts, Als) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> al_cons(Counts, Als);
        false ->
            E = al_car(Stk),
            Rem = al_cdr(Stk),
            case (not (is_list(E) andalso E =/= [])) of
                true -> xal_t12_scope_loop(Rem, Counts, Als);
                false -> case (not al_truthy(xal_proper_list_p(E))) of
                    true -> xal_t12_scope_loop([al_car(E) | al_cons(al_cdr(E), Rem)], Counts, Als);
                    false -> case (is_atom(al_car(E)) andalso
                        (xal_proper_list_len(E) >= 2) andalso
                        ((al_car(E) =:= 'let') orelse (al_car(E) =:= 'let*') orelse (al_car(E) =:= 'par-let')) andalso
                        al_truthy(xal_proper_list_p(al_car(al_cdr(E))))) of
                        true -> R = xal_t12_let_binders(al_car(al_cdr(E)), Counts, Als),
                        xal_t12_scope_loop(xal_rev_append(al_cdr(E), Rem), al_car(R), al_cdr(R));
                        false -> case (is_atom(al_car(E)) andalso
                            (xal_proper_list_len(E) >= 2) andalso
                            ((al_car(E) =:= bind) orelse (al_car(E) =:= 'mv-let') orelse (al_car(E) =:= lambda))) of
                            true -> xal_t12_scope_loop(
                                xal_rev_append(al_cdr(al_cdr(E)), Rem),
                                xal_t12_bump_all(al_car(al_cdr(E)), Counts),
                                Als
                            );
                            false -> case al_truthy(xal_t12_match_form_p(E)) of
                                true -> xal_t12_scope_loop(
                                    xal_rev_append(al_cdr(al_cdr(E)), al_cons(al_car(al_cdr(E)), Rem)),
                                    xal_t12_bump_all(xal_t12_match_pats(al_cdr(al_cdr(E)), nil), Counts),
                                    Als
                                );
                                false -> xal_t12_scope_loop(
                                    case al_pairp(al_car(E)) of
                                        true -> al_cons(al_car(E), xal_rev_append(al_cdr(E), Rem));
                                        false -> xal_rev_append(al_cdr(E), Rem)
                                    end,
                                    Counts,
                                    Als
                                )
                            end
                        end
                    end
                end
            end
    end.

%% Collects every `match` clause pattern of one form, for the shadowing count.
% local
% -spec xal_t12_match_pats(any(), list(any())) -> list(any()).
xal_t12_match_pats(Cls, Acc) ->
    case (not (is_list(Cls) andalso Cls =/= [])) of
        true -> lists:reverse(Acc);
        false ->
            Sr = xal_split_match_clause(al_car(Cls)),
            xal_t12_match_pats(
                al_cdr(Cls),
                case al_truthy(al_at(Sr, 0)) of
                    true -> al_cons(al_at(Sr, 1), Acc);
                    false -> Acc
                end
            )
    end.

%% Scope summary of one function body.
% local
% -spec xal_t12_scope_info(any()) -> {any(), any()}.
xal_t12_scope_info(Body) ->
    xal_t12_scope_loop([Body], #{}, #{}).

%% Drops every shadowed name from an environment: inside the body that name no longer denotes the
%% parameter, so no fact about the parameter may be attached to it.
% local
% -spec xal_t12_drop_shadowed(any(), #{any() => any()}, #{any() => integer()}) -> #{any() => any()}.
xal_t12_drop_shadowed(Ks, Env, Counts) ->
    case (not (is_list(Ks) andalso Ks =/= [])) of
        true -> Env;
        false ->
            xal_t12_drop_shadowed(
                al_cdr(Ks),
                case maps:is_key(al_car(Ks), Counts) of
                    true -> maps:remove(al_car(Ks), Env);
                    false -> Env
                end,
                Counts
            )
    end.

%% Extends an environment with the `let` aliases that resolve to an entry already in it, so a
%% `(let ((x m)) ...)` alias of a parameter is audited exactly as the parameter is.
% local
% -spec xal_t12_add_aliases(any(), #{any() => any()}, #{any() => any()}, #{any() => integer()}) -> #{any() => any()}.
xal_t12_add_aliases(Ks, Env, Als, Counts) ->
    case (not (is_list(Ks) andalso Ks =/= [])) of
        true -> Env;
        false ->
            K = al_car(Ks),
            Src = maps:get(K, Als, nil),
            xal_t12_add_aliases(
                al_cdr(Ks),
                case ((al_map_get_or(Counts, K, 0) =:= 1) andalso maps:is_key(Src, Env)) of
                    true -> al_put(Env, K, maps:get(Src, Env, nil));
                    false -> Env
                end,
                Als,
                Counts
            )
    end.

%% Applies shadowing and aliasing to one environment, repeated so a chain of aliases resolves.
% local
% -spec xal_t12_scope_env(#{any() => any()}, #{any() => integer()}, #{any() => any()}, integer()) -> #{any() => any()}.
xal_t12_scope_env(Env, Counts, Als, N) ->
    E0 = xal_t12_drop_shadowed(maps:keys(Counts), Env, Counts),
    xal_t12_scope_env_loop(E0, Als, Counts, N).

%% Iterates alias resolution to a fixed depth so `(let ((x m) (y x)) ...)` resolves `y` too.
% local
% -spec xal_t12_scope_env_loop(#{any() => any()}, #{any() => any()}, #{any() => integer()}, integer()) -> #{any() => any()}.
xal_t12_scope_env_loop(Env, Als, Counts, N) ->
    case (N =< 0) of
        true -> Env;
        false ->
            xal_t12_scope_env_loop(
                xal_t12_add_aliases(maps:keys(Als), Env, Als, Counts),
                Als,
                Counts,
                al_wrap((N - 1))
            )
    end.

%% Names a refinement binder may not shadow: declared nominal `struct`/`data` names plus every
%% `data` variant name. Type aliases are per-declaration and do not block binders in sibling aliases.
% local
% -spec xal_t12_collect_blocked(any(), #{any() => boolean()}) -> #{any() => boolean()}.
xal_t12_collect_blocked(Forms, Acc) ->
    case (not (is_list(Forms) andalso Forms =/= [])) of
        true -> Acc;
        false ->
            F = al_car(Forms),
            Hn = xal_t12_head_name(F),
            case (not ((xal_proper_list_len(F) >= 2) andalso
                ((Hn =:= "struct") orelse (Hn =:= "defstruct") orelse (Hn =:= "data")))) of
                true -> xal_t12_collect_blocked(al_cdr(Forms), Acc);
                false ->
                    Hdr = xal_parse_type_header(al_car(al_cdr(F))),
                    A1 = case (Hdr =:= nil orelse Hdr =:= []) of
                        true -> Acc;
                        false -> al_put(Acc, al_at(Hdr, 0), true)
                    end,
                    xal_t12_collect_blocked(
                        al_cdr(Forms),
                        case (Hn =:= "data") of
                            true -> xal_t12_add_variant_names(al_cdr(al_cdr(F)), A1);
                            false -> A1
                        end
                    )
            end
    end.

%% Adds every `data` variant name to the blocked-binder set.
% local
% -spec xal_t12_add_variant_names(any(), #{any() => boolean()}) -> #{any() => boolean()}.
xal_t12_add_variant_names(Vs, Acc) ->
    case (not (is_list(Vs) andalso Vs =/= [])) of
        true -> Acc;
        false ->
            V = al_car(Vs),
            xal_t12_add_variant_names(
                al_cdr(Vs),
                case (is_atom(V) andalso (not (V =:= nil orelse V =:= [])) andalso (not (V =:= true))) of
                    true -> al_put(Acc, V, true);
                    false -> case ((is_list(V) andalso V =/= []) andalso is_atom(al_car(V)) andalso (not al_null(al_car(V)))) of
                        true -> al_put(Acc, al_car(V), true);
                        false -> Acc
                    end
                end
            )
    end.

%% Walks one declaration for refinement shapes, checking binder hygiene and the predicate cap.
%% `self` is the enclosing alias name, the one name a binder is allowed to shadow.
% local
% -spec xal_t12_binder_scan(list(any()), any(), #{any() => boolean()}, any()) -> string() | nil.
xal_t12_binder_scan(Stk, Tmap, Blocked, Self) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> nil;
        false ->
            E = al_car(Stk),
            Rem = al_cdr(Stk),
            case (not (is_list(E) andalso E =/= [])) of
                true -> xal_t12_binder_scan(Rem, Tmap, Blocked, Self);
                false -> case (not al_truthy(xal_proper_list_p(E))) of
                    true -> xal_t12_binder_scan([al_car(E) | al_cons(al_cdr(E), Rem)], Tmap, Blocked, Self);
                    false -> case al_truthy(xal_t12_refine_form_p(E, Tmap)) of
                        true -> Msg = xal_t12_binder_scan_one(E, Tmap, Blocked, Self),
                        case (Msg =:= nil orelse Msg =:= []) of
                            true -> xal_t12_binder_scan(Rem, Tmap, Blocked, Self);
                            false -> Msg
                        end;
                        false -> xal_t12_binder_scan(xal_rev_append(E, Rem), Tmap, Blocked, Self)
                    end
                end
            end
    end.

%% Hygiene and cap verdict for one refinement shape.
% local
% -spec xal_t12_binder_scan_one(any(), any(), #{any() => boolean()}, any()) -> string() | nil.
xal_t12_binder_scan_one(E, Tmap, Blocked, Self) ->
    Hyg = xal_t12_binder_hygiene_error(al_car(al_cdr(E)), Blocked, Self),
    Cap = xal_t12_pred_cap_error(E),
    case (Hyg =:= nil orelse Hyg =:= []) of
        true -> Cap;
        false -> Hyg
    end.

%% Checks every alias target and every struct or ADT field of the program for binder hygiene and
%% the shared predicate cap, before any rewriting happens.
% local
% -spec xal_t12_check_binders(any(), any(), #{any() => boolean()}) -> string() | nil.
xal_t12_check_binders(Forms, Tmap, Blocked) ->
    case (not (is_list(Forms) andalso Forms =/= [])) of
        true -> nil;
        false ->
            F = al_car(Forms),
            Hn = xal_t12_head_name(F),
            Self = case ((Hn =:= "type") andalso (xal_proper_list_len(F) >= 3) andalso is_atom(al_car(al_cdr(F)))) of
                true -> al_car(al_cdr(F));
                false -> nil
            end,
            Msg = case ((not (Self =:= nil orelse Self =:= [])) orelse
                (Hn =:= "struct") orelse
                (Hn =:= "defstruct") orelse
                (Hn =:= "data")) of
                true -> xal_t12_binder_scan([al_cdr(al_cdr(F))], Tmap, Blocked, Self);
                false -> nil
            end,
            case (Msg =:= nil orelse Msg =:= []) of
                true -> xal_t12_check_binders(al_cdr(Forms), Tmap, Blocked);
                false -> Msg
            end
    end.

%% Constructor, struct maker and `-with-` updater names whose arguments carry a Wave-T12 field obligation, keyed for
%% the Wave-T14-1 fail-closed scan of code the Lean model never extracts. Malformed declarations yield an empty set;
%% the main pass reports them.
% -spec xal_t12_ctor_ref_names(any()) -> #{any() => boolean()}.
xal_t12_ctor_ref_names(Forms) ->
    Tmap = xal_t12_add_alias_names(Forms, xal_collect_type_names_loop(Forms, #{})),
    Ar = xal_t12_collect_aliases(Forms, Tmap, #{}),
    case al_null(al_car(Ar)) of
        true -> #{};
        false ->
            D1 = xal_t12_pass_decls(
                Forms,
                xal_t21a_with_ntrefs(Forms, xal_t12_forward_aliases(Forms, al_cdr(Ar), 8), Tmap),
                Tmap,
                nil,
                #{},
                #{}
            ),
            case al_null(al_car(D1)) of
                true -> #{};
                false -> xal_t12_keys_set(maps:keys(al_at(al_cdr(D1), 2)), #{})
            end
    end.

%% Folds a key list into a name set.
% local
% -spec xal_t12_keys_set(list(any()), #{any() => boolean()}) -> #{any() => boolean()}.
xal_t12_keys_set(Ks, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Acc;
        false -> xal_t12_keys_set(al_cdr(Ks), al_put(Acc, al_car(Ks), true))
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

