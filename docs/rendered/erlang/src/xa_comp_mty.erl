% [Alien pure view (erlang) | 87 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_mty_spec_p/1, xa_mty_marker_spec/1, xa_mty_legacy_inner_p/1, xa_mty_members_loop/3, xa_mty_members/2, xa_mty_nom/1, xa_mty_var_classes/2, xa_mty_nom_classes/2, xa_mty_base_classes/2, xa_mty_nt_classes/2, xa_mty_nt_may_p/4, xa_mty_classes/2, xa_mty_atoms/4, xa_mty_atoms_of/3, xa_mty_has_any_p/1, xa_mty_pfx_p/2, xa_mty_ty_term/2, xa_mty_sub_p/3, xa_mty_holes_p/3, xa_mty_claim_p/2, xa_mty_exact_loop/2, xa_mty_field_types/2, xa_mty_exact_p/3, xa_mty_vecp_cls_p/1, xa_mty_vec_sym_p/2, xa_mty_nom_may_p/4, xa_mty_str_may_p/4, xa_mty_recs_disjoint_p/3, xa_mty_lacks_req_p/2, xa_mty_sing_clash_p/3, xa_mty_tm_may_p/4, xa_mty_tm_covers_p/5, xa_mty_tms_may_p/4, xa_mty_tms_covers_p/5, xa_mty_ty_info/2, xa_mty_pat_rec_disjoint_p/4, xa_mty_omits_req_p/2, xa_mty_pat_key_clash_p/3, xa_mty_err/2, xa_mty_raw_disp/1, xa_mty_fmt/2, xa_mty_lit_may_p/2, xa_mty_sums_may_p/4, xa_mty_sum_may_p/4, xa_mty_sums_covers_p/4, xa_mty_sum_covers_p/4, xa_mty_sub_ok_p/3, xa_mty_ty_covers_all_p/3, xa_mty_covers_atoms_p/5, xa_mty_rec_fields_ok_p/3, xa_mty_all_listed_p/2, xa_mty_rec_covers_p/5, xa_mty_uncovered/5, xa_mty_any_may_p/4, xa_mty_atom_disp/3, xa_mty_chk_admissible/5, xa_mty_adm_loop/8, xa_mty_rec_members/2, xa_mty_chk_rec_single/3, xa_mty_chk_rec_arm/7, xa_mty_chk_rec_opt_only/3, xa_mty_chk_reach/8, xa_mty_info_missing/2, xa_mty_chk_exhaust/6, xa_mty_arm_loop/8, xa_mty_analyze/4, xa_mty_cx/2, xa_mty_res_idx/5, xa_mty_join_all/3, xa_mty_drop_nil/2, xa_mty_join_raw/3, xa_mty_clip/5, xa_mty_same_adt_p/3, xa_mty_residual/3, xa_mty_chk_adm_at/3, xa_mty_binder_type/4, xa_mty_open_adt/2, xa_mty_no_eff_params_p/1, xa_mty_nils/2, xa_mty_member_field/4, xa_mty_field_cands/7, xa_mty_field_type/5, xa_mty_nonnil/2, xa_mty_sync/4, xa_mty_msrc/5, xa_mty_eval_dflt/5, xa_mty_eval/6]).

%% Marker spec heads the checker types itself.
xa_mty_spec_p(Q) ->
    case (is_list(Q) andalso Q =/= []) of
        true ->
            case is_atom(al_car(Q)) of
                true ->
                    case (not al_null(al_car(Q))) of
                        true ->
                            xa_str_in(
                                al_str(al_car(Q)),
                                "__xa_many",
                                "__xa_mty",
                                "__xa_msrc",
                                "__xa_mexh",
                                "__xa_nn",
                                "__xa_mdflt",
                                "__xa_mfld",
                                "__xa_mchk"
                            );
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Spec of a Wave-T18 marker `(__xa_uniq nil e nil (quote spec))` given its argument list, else nil.
xa_mty_marker_spec(Args) ->
    case ((is_list(Args) andalso Args =/= []) andalso
        al_null(al_car(Args)) andalso
        al_pairp(al_cdr(Args)) andalso
        al_pairp(al_cdr(al_cdr(Args))) andalso
        al_null(al_nth(2, Args)) andalso
        al_pairp(al_cdr(al_cdr(al_cdr(Args)))) andalso
        al_null(al_cdr(al_cdr(al_cdr(al_cdr(Args)))))) of
        true ->
            Q = al_nth(3, Args),
            case ((is_list(Q) andalso Q =/= []) andalso
                (al_car(Q) =:= quote) andalso
                al_pairp(al_cdr(Q)) andalso
                al_truthy(xa_mty_spec_p(al_nth(1, Q)))) of
                true -> al_nth(1, Q);
                false -> nil
            end;
        false -> nil
    end.

%% True for a marker whose wrapped code the legacy mono pass types as written (a typed match chain or a field
%% default); the other markers wrap compiler reads the legacy pass leaves unknown.
xa_mty_legacy_inner_p(Args) ->
    Spec = xa_mty_marker_spec(Args),
    case (is_list(Spec) andalso Spec =/= []) of
        true ->
            xa_str_in(al_str(al_car(Spec)), "__xa_mexh", "__xa_mdflt");
        false -> nil
    end.

%% Explicit-stack flattening of a type into its members: `or` and `?` are spread, `?` adds `"nil"`; `any` is nil.
xa_mty_members_loop(Stk, Subst, Acc) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> lists:reverse(Acc);
        false ->
            D = xa_gtyp_deref(al_car(Stk), Subst),
            Rem = al_cdr(Stk),
            case ((is_list(D) andalso D =/= []) andalso (al_car(D) =:= "?")) of
                true -> xa_mty_members_loop([al_nth(1, D) | al_cons("nil", Rem)], Subst, Acc);
                false -> case ((is_list(D) andalso D =/= []) andalso (al_car(D) =:= "or") andalso al_pairp(al_nth(1, D))) of
                    true -> xa_mty_members_loop(xa_append_fast(al_nth(1, D), Rem), Subst, Acc);
                    false -> case al_truthy(xa_gtyp_or_member_p(D, Acc)) of
                        true -> xa_mty_members_loop(Rem, Subst, Acc);
                        false -> xa_mty_members_loop(Rem, Subst, al_cons(D, Acc))
                    end
                end
            end
    end.

%% Members of type `t0`.
xa_mty_members(T0, Subst) ->
    xa_mty_members_loop([T0], Subst, nil).

%% Nominal (struct or ADT) name a member denotes, else nil.
xa_mty_nom(M) ->
    case (is_list(M) andalso al_truthy(xa_typ_is_struct_p(M))) of
        true -> al_sub(M, 7, al_len(M));
        false -> case ((is_list(M) andalso M =/= []) andalso
            (al_car(M) =:= "g") andalso
            is_list(al_nth(1, M)) andalso
            al_null(xa_gtrec_name_p(al_nth(1, M))) andalso
            al_null(xa_str_in(al_nth(1, M), "vec", "list", "pvec", "map", "pair", "tuple", "pid", "future"))) of
            true -> al_nth(1, M);
            false -> nil
        end
    end.

%% Variant classes `"D:<variant>"` of an ADT's raw variant list.
xa_mty_var_classes(Rawvars, Acc) ->
    case (Rawvars =:= nil orelse Rawvars =:= []) of
        true -> lists:reverse(Acc);
        false ->
            V = al_car(Rawvars),
            xa_mty_var_classes(
                al_cdr(Rawvars),
                al_cons(("D:" ++ string:lowercase(al_str(case (is_list(V) andalso V =/= []) of
                    true -> al_car(V);
                    false -> V
                end))), Acc)
            )
    end.

%% Classes of a nominal: one per variant for an ADT, `"S"` for a struct.
xa_mty_nom_classes(Nm, St0) ->
    Tm = xa_sb_get_val((" ?typmeta:" ++ Nm), St0),
    case ((is_list(Tm) andalso Tm =/= []) andalso al_truthy(al_nth(3, Tm))) of
        true -> xa_mty_var_classes(al_nth(2, Tm), nil);
        false -> ["S"]
    end.

%% Classes a base-type string occupies.
xa_mty_base_classes(M, St0) ->
    case al_truthy(xa_nt_code_p(M)) of
        true -> xa_mty_nt_classes(xa_nt_code_name(M), St0);
        false -> case al_truthy(xa_str_in(M, "i64", "fixnum")) of
            true -> ["FIX"];
            false -> case al_truthy(xa_str_in(M, "int", "integer")) of
                true -> ["FIX", "BIG"];
                false -> case al_truthy(xa_str_in(M, "num", "number")) of
                    true -> ["FIX", "BIG", "F64"];
                    false -> case (M =:= "f64") of
                        true -> ["F64"];
                        false -> case (M =:= "str") of
                            true -> ["STR"];
                            false -> case (M =:= "sym") of
                                true -> ["SYM", "T"];
                                false -> case al_truthy(xa_sym_lit_p(M)) of
                                    true -> [("SYM:" ++ xa_sym_lit_name(M))];
                                    false -> case (M =:= "bool") of
                                        true -> ["T", "NIL"];
                                        false -> case (M =:= "nil") of
                                            true -> ["NIL"];
                                            false -> case (M =:= "list") of
                                                true -> ["NIL", "PAIR"];
                                                false -> case (M =:= "pair") of
                                                    true -> ["PAIR"];
                                                    false -> case al_truthy(xa_str_in(M, "vec", "tuple")) of
                                                        true -> ["VEC"];
                                                        false -> case (M =:= "pvec") of
                                                            true -> ["PVEC"];
                                                            false -> case (M =:= "map") of
                                                                true -> ["MAP"];
                                                                false -> case al_truthy(xa_typ_is_struct_p(M)) of
                                                                    true -> xa_mty_nom_classes(al_sub(M, 7, al_len(M)), St0);
                                                                    false -> [("K:" ++ M)]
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

%% Classes of a newtype member: those of its erased base (a newtype has no runtime identity of its own).
xa_mty_nt_classes(N, St0) ->
    C = xa_nte_name_code(N, St0),
    case (C =:= 0) of
        true -> ["ANY"];
        false -> case (C =:= 1) of
            true -> xa_mty_base_classes("i64", St0);
            false -> case is_list(C) of
                true -> xa_mty_base_classes(C, St0);
                false -> ["ANY"]
            end
        end
    end.

%% Whether newtype pattern member `n` may accept class `cls`: exactly when its erased base's test does.
xa_mty_nt_may_p(N, M, Cls, Cx) ->
    C = xa_nte_name_code(N, al_nth(1, Cx)),
    case (C =:= 0) of
        true -> true;
        false -> case (C =:= 1) of
            true -> xa_mty_str_may_p("i64", M, Cls, Cx);
            false -> case is_list(C) of
                true -> xa_mty_str_may_p(C, M, Cls, Cx);
                false -> true
            end
        end
    end.

%% Runtime classes of one member; unknown and parametric members are `"ANY"`.
xa_mty_classes(M, St0) ->
    case (M =:= nil orelse M =:= []) of
        true -> ["ANY"];
        false -> case is_list(M) of
            true -> xa_mty_base_classes(M, St0);
            false -> case ((is_list(M) andalso M =/= []) andalso (al_car(M) =:= "g")) of
                true -> Nm = al_nth(1, M),
                case (not al_null(xa_nt_rep(Nm, St0))) of
                    true -> xa_mty_nt_classes(Nm, St0);
                    false -> case al_truthy(xa_gtrec_name_p(Nm)) of
                        true -> ["R"];
                        false -> case (Nm =:= "list") of
                            true -> ["NIL", "PAIR"];
                            false -> case (Nm =:= "pair") of
                                true -> ["PAIR"];
                                false -> case al_truthy(xa_str_in(Nm, "vec", "tuple")) of
                                    true -> ["VEC"];
                                    false -> case (Nm =:= "pvec") of
                                        true -> ["PVEC"];
                                        false -> case (Nm =:= "map") of
                                            true -> ["MAP"];
                                            false -> case al_truthy(xa_str_in(Nm, "pid", "future")) of
                                                true -> [("K:" ++ Nm)];
                                                false -> xa_mty_nom_classes(Nm, St0)
                                            end
                                        end
                                    end
                                end
                            end
                        end
                    end
                end;
                false -> case ((is_list(M) andalso M =/= []) andalso (al_car(M) =:= "h")) of
                    true -> case (al_nth(1, M) =:= "vec") of
                        true -> ["VEC"];
                        false -> ["NIL", "PAIR"]
                    end;
                    false -> case ((is_list(M) andalso M =/= []) andalso (al_car(M) =:= "fn")) of
                        true -> ["K:fn"];
                        false -> ["ANY"]
                    end
                end
            end
        end
    end.

%% Atoms `(index . class)` of members `ms`.
xa_mty_atoms(Ms, I, St0, Acc) ->
    case (Ms =:= nil orelse Ms =:= []) of
        true -> lists:reverse(Acc);
        false -> xa_mty_atoms(al_cdr(Ms), (I + 1), St0, xa_mty_atoms_of(xa_mty_classes(al_car(Ms), St0), I, Acc))
    end.

%% Prepends one member's atoms.
xa_mty_atoms_of(Cs, I, Acc) ->
    case (Cs =:= nil orelse Cs =:= []) of
        true -> Acc;
        false -> xa_mty_atoms_of(al_cdr(Cs), I, al_cons(al_cons(I, al_car(Cs)), Acc))
    end.

%% True when an atom list holds an `"ANY"` atom.
xa_mty_has_any_p(Atoms) ->
    case (Atoms =:= nil orelse Atoms =:= []) of
        true -> nil;
        false -> case (al_cdr(al_car(Atoms)) =:= "ANY") of
            true -> true;
            false -> xa_mty_has_any_p(al_cdr(Atoms))
        end
    end.

%% True when string `s` starts with `pfx`.
xa_mty_pfx_p(S, Pfx) ->
    case is_list(S) of
        true ->
            case (al_len(S) >= al_len(Pfx)) of true -> string_eq_at(S, 0, Pfx); false -> nil end;
        false -> nil
    end.

%% Evaluates a raw pattern type into `(term . refined-p)`; the expander wraps types naming a refined alias in
%% `(__xa_refined T)` because refinement aliases are erased to their base before this point.
xa_mty_ty_term(Rawt, Cx) ->
    case (xa_mpat_hn(Rawt) =:= "__xa_refined") of
        true -> al_cons(xa_gtyp_raw_eval(al_nth(1, Rawt), al_nth(2, Cx), al_nth(1, Cx), nil), true);
        false -> [xa_gtyp_raw_eval(Rawt, al_nth(2, Cx), al_nth(1, Cx), nil)]
    end.

%% True when member `m` is statically a subtype of `tm`. `any` is never a subtype of a narrower type, and neither is a
%% member with an `any` hole (`(vec any)`, `(fn (any) i64)`) unless it equals `tm`: gradual unification would accept
%% it, but the runtime test checks no element, so the pattern would launder `any` into the narrower type.
xa_mty_sub_p(M, Tm, Cx) ->
    case (Tm =:= nil orelse Tm =:= []) of
        true -> true;
        false -> case (M =:= nil orelse M =:= []) of
            true -> nil;
            false -> case (M =:= Tm) of
                true -> true;
                false -> case al_truthy(xa_mty_holes_p([M], al_nth(0, Cx), 0)) of
                    true -> nil;
                    false -> (not al_null(al_car(xa_gtyp_unify_one(M, Tm, al_nth(3, Cx)))))
                end
            end
        end
    end.

%% True when a type term holds an `any` (nil) or unresolved variable slot below its top level, or is a bare container
%% (`vec`, `list`, `map`, `fn`, ...) whose elements are unknown.
xa_mty_holes_p(Stk, Subst, N) ->
    case ((Stk =:= nil orelse Stk =:= []) orelse (N > 4096)) of
        true -> nil;
        false ->
            D = xa_gtyp_deref(al_car(Stk), Subst),
            Rem = al_cdr(Stk),
            case ((is_list(D) andalso D =/= []) andalso
                al_truthy(xa_str_in(al_car(D), "g", "h")) andalso
                al_pairp(al_cdr(D)) andalso
                al_pairp(al_cdr(al_cdr(D)))) of
                true -> case al_truthy(xa_mpat_member_equal_p(nil, al_nth(2, D))) of
                    true -> true;
                    false -> xa_mty_holes_p(xa_append_fast(al_nth(2, D), Rem), Subst, (N + 1))
                end;
                false -> case ((is_list(D) andalso D =/= []) andalso (al_car(D) =:= "fn")) of
                    true -> case (al_truthy(xa_mpat_member_equal_p(nil, al_nth(1, D))) orelse al_null(al_nth(2, D))) of
                        true -> true;
                        false -> xa_mty_holes_p(al_cons(al_nth(2, D), xa_append_fast(al_nth(1, D), Rem)), Subst, (N + 1))
                    end;
                    false -> case ((is_list(D) andalso D =/= []) andalso al_truthy(xa_str_in(al_car(D), "?", "or"))) of
                        true -> xa_mty_holes_p(xa_append_fast(xa_mty_members(D, Subst), Rem), Subst, (N + 1));
                        false -> case ((is_list(D) andalso D =/= []) andalso (al_car(D) =:= "uv")) of
                            true -> true;
                            false -> case (is_list(D) andalso
                                al_truthy(xa_str_in(D, "vec", "list", "map", "pvec", "pair", "tuple", "fn", "pid", "future"))) of
                                true -> true;
                                false -> xa_mty_holes_p(Rem, Subst, (N + 1))
                            end
                        end
                    end
                end
            end
    end.

%% True when a type carries an effect claim of either polarity (what a runtime test cannot check).
xa_mty_claim_p(T0, Subst) ->
    case xa_gtyp_eff_claim_pol_p([al_cons(T0, true)], Subst, 0) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            xa_gtyp_eff_claim_pol_p([[T0]], Subst, 0)
    end.

%% Explicit-stack exactness: passing the emitted test implies membership. Scalars, strict `bool`, singletons,
%% `any`, bare containers and monomorphic nominals are exact; records are exact when closed or anonymously open
%% with exact fields; parameterized types and row-variable records are not.
xa_mty_exact_loop(Stk, Cx) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> true;
        false ->
            D = xa_gtyp_deref(al_car(Stk), al_nth(0, Cx)),
            Rem = al_cdr(Stk),
            case (D =:= nil orelse D =:= []) of
                true -> xa_mty_exact_loop(Rem, Cx);
                false -> case ((is_list(D) andalso D =/= []) andalso ((al_car(D) =:= "?") orelse (al_car(D) =:= "or"))) of
                    true -> xa_mty_exact_loop(xa_append_fast(xa_mty_members(D, al_nth(0, Cx)), Rem), Cx);
                    false -> case al_truthy(xa_nt_code_p(D)) of
                        true -> nil;
                        false -> case ((is_list(D) andalso D =/= []) andalso
                            (al_car(D) =:= "g") andalso
                            (not al_null(xa_nt_rep(al_nth(1, D), al_nth(1, Cx))))) of
                            true -> nil;
                            false -> case is_list(D) of
                                true -> case al_truthy(xa_typ_is_struct_p(D)) of
                                    true ->
                                        Tm = xa_sb_get_val((" ?typmeta:" ++ al_sub(D, 7, al_len(D))), al_nth(1, Cx)),
                                        case ((Tm =:= nil orelse Tm =:= []) orelse (al_nth(0, Tm) =:= 0)) of
                                            true -> xa_mty_exact_loop(Rem, Cx);
                                            false -> nil
                                        end;
                                    false -> xa_mty_exact_loop(Rem, Cx)
                                end;
                                false -> case ((is_list(D) andalso D =/= []) andalso
                                    (al_car(D) =:= "g") andalso
                                    al_truthy(xa_gtrec_name_p(al_nth(1, D)))) of
                                    true -> Fv = xa_gtrec_flat(D, al_nth(0, Cx)),
                                    case al_null(xa_gtrec_f_row(Fv)) of
                                        true -> xa_mty_exact_loop(xa_mty_field_types(xa_gtrec_f_fields(Fv), Rem), Cx);
                                        false -> nil
                                    end;
                                    false -> nil
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Pushes the types of record fields onto a worklist.
xa_mty_field_types(Fs, Rem) ->
    case (Fs =:= nil orelse Fs =:= []) of
        true -> Rem;
        false -> xa_mty_field_types(al_cdr(Fs), al_cons(al_nth(2, al_car(Fs)), Rem))
    end.

%% Exactness of a pattern type term (claims make any type inexact).
xa_mty_exact_p(Tm, Refined, Cx) ->
    case (Refined =:= nil orelse Refined =:= []) of
        true ->
            case al_null(xa_mty_claim_p(Tm, al_nth(0, Cx))) of
                true ->
                    xa_mty_exact_loop([Tm], Cx);
                false -> nil
            end;
        false -> nil
    end.

%% Classes the plain-vector predicate `vecp` passes.
xa_mty_vecp_cls_p(Cls) ->
    case (Cls =:= "VEC") of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (Cls =:= "S") of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    case (Cls =:= "PVEC") of
                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                        _ ->
                            xa_mty_pfx_p(Cls, "D:")
                    end
            end
    end.

%% True when a vector member's slot 0 may hold a nominal header (a struct's tag symbol or an ADT's integer tag), so a
%% forged nominal value may hide in it.
xa_mty_vec_sym_p(M, Subst) ->
    case is_list(M) of
        true -> true;
        false -> case ((is_list(M) andalso M =/= []) andalso (al_car(M) =:= "g") andalso al_pairp(al_nth(2, M))) of
            true -> E = xa_gtyp_deref(al_car(al_nth(2, M)), Subst),
            case (E =:= nil orelse E =:= []) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case xa_str_in(E, "sym", "i64", "fixnum", "int", "integer", "num", "number") of
                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                        _ ->
                            case xa_sym_lit_p(E) of
                                AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                                _ ->
                                    case (is_list(E) andalso E =/= []) of
                                        true ->
                                            xa_str_in(al_car(E), "or", "?", "tp", "uv");
                                        false -> nil
                                    end
                            end
                    end
            end;
            false -> true
        end
    end.

%% Nominal predicate inclusion: the nominal's own atoms, plus symbol-admitting plain vectors (forgeries).
xa_mty_nom_may_p(Nm, M, Cls, Cx) ->
    case case (Cls =:= "VEC") of true -> xa_mty_vec_sym_p(M, al_nth(0, Cx)); false -> nil end of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (xa_mty_nom(M) =:= Nm) of
                true ->
                    case (Cls =:= "S") of
                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                        _ ->
                            xa_mty_pfx_p(Cls, "D:")
                    end;
                false -> nil
            end
    end.

%% Predicate inclusion for a base-type string member `tm` of a pattern type.
xa_mty_str_may_p(Tm, M, Cls, Cx) ->
    case al_truthy(xa_nt_code_p(Tm)) of
        true -> xa_mty_nt_may_p(xa_nt_code_name(Tm), M, Cls, Cx);
        false -> case al_truthy(xa_str_in(Tm, "i64", "fixnum")) of
            true -> (Cls =:= "FIX");
            false -> case al_truthy(xa_str_in(Tm, "int", "integer")) of
                true -> xa_str_in(Cls, "FIX", "BIG");
                false -> case al_truthy(xa_str_in(Tm, "num", "number")) of
                    true -> xa_str_in(Cls, "FIX", "BIG", "F64");
                    false -> case (Tm =:= "f64") of
                        true -> (Cls =:= "F64");
                        false -> case (Tm =:= "str") of
                            true -> (Cls =:= "STR");
                            false -> case (Tm =:= "sym") of
                                true -> case (Cls =:= "SYM") of
                                    AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                    _ ->
                                        case (Cls =:= "T") of
                                            AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                            _ ->
                                                xa_mty_pfx_p(Cls, "SYM:")
                                        end
                                end;
                                false -> case al_truthy(xa_sym_lit_p(Tm)) of
                                    true -> ((Cls =:= "SYM") orelse (Cls =:= ("SYM:" ++ xa_sym_lit_name(Tm))));
                                    false -> case (Tm =:= "bool") of
                                        true -> xa_str_in(Cls, "T", "NIL");
                                        false -> case (Tm =:= "nil") of
                                            true -> (Cls =:= "NIL");
                                            false -> case (Tm =:= "list") of
                                                true -> xa_str_in(Cls, "NIL", "PAIR");
                                                false -> case (Tm =:= "pair") of
                                                    true -> (Cls =:= "PAIR");
                                                    false -> case al_truthy(xa_str_in(Tm, "vec", "tuple")) of
                                                        true -> xa_mty_vecp_cls_p(Cls);
                                                        false -> case (Tm =:= "pvec") of
                                                            true -> (Cls =:= "PVEC");
                                                            false -> case (Tm =:= "map") of
                                                                true -> xa_str_in(Cls, "MAP", "R");
                                                                false -> case al_truthy(xa_typ_is_struct_p(Tm)) of
                                                                    true -> xa_mty_nom_may_p(al_sub(Tm, 7, al_len(Tm)), M, Cls, Cx);
                                                                    false -> (Cls =:= ("K:" ++ Tm))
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

%% True when a record type member `tm` and a record member `m` are provably disjoint: a closed side lacks a key the
%% other requires, or a shared key carries two different singleton symbol types.
xa_mty_recs_disjoint_p(Tm, M, Cx) ->
    A = xa_gtrec_flat(Tm, al_nth(0, Cx)),
    B = xa_gtrec_flat(M, al_nth(0, Cx)),
    case xa_mty_lacks_req_p(xa_gtrec_f_fields(A), B) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case xa_mty_lacks_req_p(xa_gtrec_f_fields(B), A) of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    xa_mty_sing_clash_p(xa_gtrec_f_fields(A), xa_gtrec_f_fields(B), al_nth(0, Cx))
            end
    end.

%% True when closed record view `fv` lacks a key that field list `fs` requires.
xa_mty_lacks_req_p(Fs, Fv) ->
    case al_truthy(xa_gtrec_f_open(Fv)) of
        true -> nil;
        false -> case (Fs =:= nil orelse Fs =:= []) of
            true -> nil;
            false -> case (al_truthy(al_nth(1, al_car(Fs))) andalso
                al_null(xa_gtrec_field(xa_gtrec_f_fields(Fv), al_car(al_car(Fs))))) of
                true -> true;
                false -> xa_mty_lacks_req_p(al_cdr(Fs), Fv)
            end
        end
    end.

%% True when some key of `as` and `bs` has two different singleton symbol types.
xa_mty_sing_clash_p(As, Bs, Subst) ->
    case (As =:= nil orelse As =:= []) of
        true -> nil;
        false ->
            F = al_car(As),
            G = xa_gtrec_field(Bs, al_car(F)),
            X = xa_gtyp_deref(al_nth(2, F), Subst),
            Y = case (G =:= nil orelse G =:= []) of
                true -> nil;
                false -> xa_gtyp_deref(al_nth(2, G), Subst)
            end,
            case (al_truthy(xa_sym_lit_p(X)) andalso al_truthy(xa_sym_lit_p(Y)) andalso (not (X =:= Y))) of
                true -> true;
                false -> xa_mty_sing_clash_p(al_cdr(As), Bs, Subst)
            end
    end.

%% Predicate inclusion for one member `tm` of a pattern type against atom `(m . cls)`.
xa_mty_tm_may_p(Tm, M, Cls, Cx) ->
    case al_truthy(xa_trdyn_mty_opaque_p(Tm, M)) of
        true -> xa_mty_err(Cx, ("dyn values are opaque; call a trait method of " ++ xa_trdyn_mty_trait(M)));
        false -> case (Tm =:= nil orelse Tm =:= []) of
            true -> true;
            false -> case (Cls =:= "ANY") of
                true -> true;
                false -> case is_list(Tm) of
                    true -> xa_mty_str_may_p(Tm, M, Cls, Cx);
                    false -> case ((is_list(Tm) andalso Tm =/= []) andalso (al_car(Tm) =:= "g")) of
                        true -> Nm = al_nth(1, Tm),
                        case al_truthy(xa_gtrec_name_p(Nm)) of
                            true -> ((Cls =:= "MAP") orelse ((Cls =:= "R") andalso al_null(xa_mty_recs_disjoint_p(Tm, M, Cx))));
                            false -> case (Nm =:= "list") of
                                true -> xa_str_in(Cls, "NIL", "PAIR");
                                false -> case (Nm =:= "pair") of
                                    true -> (Cls =:= "PAIR");
                                    false -> case al_truthy(xa_str_in(Nm, "vec", "tuple")) of
                                        true -> xa_mty_vecp_cls_p(Cls);
                                        false -> case (Nm =:= "pvec") of
                                            true -> (Cls =:= "PVEC");
                                            false -> case (Nm =:= "map") of
                                                true -> xa_str_in(Cls, "MAP", "R");
                                                false -> case al_truthy(xa_str_in(Nm, "pid", "future")) of
                                                    true -> (Cls =:= ("K:" ++ Nm));
                                                    false -> case (not al_null(xa_nt_rep(Nm, al_nth(1, Cx)))) of
                                                        true -> xa_mty_nt_may_p(Nm, M, Cls, Cx);
                                                        false -> xa_mty_nom_may_p(Nm, M, Cls, Cx)
                                                    end
                                                end
                                            end
                                        end
                                    end
                                end
                            end
                        end;
                        false -> case ((is_list(Tm) andalso Tm =/= []) andalso (al_car(Tm) =:= "fn")) of
                            true -> (Cls =:= "K:fn");
                            false -> true
                        end
                    end
                end
            end
        end
    end.

%% True when every value of atom `(m . cls)` passes member `tm`'s test and is a value of `tm` (`ex`: the whole
%% pattern type is exact).
xa_mty_tm_covers_p(Tm, M, Cls, Ex, Cx) ->
    case (Tm =:= nil orelse Tm =:= []) of
        true -> true;
        false -> case (Cls =:= "ANY") of
            true -> nil;
            false -> case al_null(xa_mty_tm_may_p(Tm, M, Cls, Cx)) of
                true -> nil;
                false -> case (Cls =:= "R") of
                    true -> xa_mty_sub_p(M, Tm, Cx);
                    false -> case ((Cls =:= "VEC") andalso (not al_null(xa_mty_nom(Tm)))) of
                        true -> nil;
                        false -> case ((Cls =:= "MAP") andalso
                            (is_list(Tm) andalso Tm =/= []) andalso
                            (al_car(Tm) =:= "g") andalso
                            al_truthy(xa_gtrec_name_p(al_nth(1, Tm)))) of
                            true -> nil;
                            false -> case Ex of
                                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                _ ->
                                    xa_mty_sub_p(M, Tm, Cx)
                            end
                        end
                    end
                end
            end
        end
    end.

%% True when some member of `tms` satisfies `xa-mty-tm-may-p`.
xa_mty_tms_may_p(Tms, M, Cls, Cx) ->
    case (Tms =:= nil orelse Tms =:= []) of
        true -> nil;
        false -> case al_truthy(xa_mty_tm_may_p(al_car(Tms), M, Cls, Cx)) of
            true -> true;
            false -> xa_mty_tms_may_p(al_cdr(Tms), M, Cls, Cx)
        end
    end.

%% True when some member of `tms` covers the atom.
xa_mty_tms_covers_p(Tms, M, Cls, Ex, Cx) ->
    case (Tms =:= nil orelse Tms =:= []) of
        true -> nil;
        false -> case al_truthy(xa_mty_tm_covers_p(al_car(Tms), M, Cls, Ex, Cx)) of
            true -> true;
            false -> xa_mty_tms_covers_p(al_cdr(Tms), M, Cls, Ex, Cx)
        end
    end.

%% `(members . exact-p)` of a raw pattern type.
xa_mty_ty_info(Rawt, Cx) ->
    Tr = xa_mty_ty_term(Rawt, Cx),
    al_cons(xa_mty_members(al_car(Tr), al_nth(0, Cx)), xa_mty_exact_p(al_car(Tr), al_cdr(Tr), Cx)).

%% True when a record pattern summary (fields `fs`, closed flag) can never match record member `m`.
xa_mty_pat_rec_disjoint_p(Closed, Fs, M, Cx) ->
    Fv = xa_gtrec_flat(M, al_nth(0, Cx)),
    case case al_truthy(Closed) of
        true ->
            xa_mty_omits_req_p(xa_gtrec_f_fields(Fv), Fs);
        false -> nil
    end of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            xa_mty_pat_key_clash_p(Fs, Fv, Cx)
    end.

%% True when a closed pattern's field summaries `fs` omit a required key of record fields `rfs`.
xa_mty_omits_req_p(Rfs, Fs) ->
    case (Rfs =:= nil orelse Rfs =:= []) of
        true -> nil;
        false -> case (al_truthy(al_nth(1, al_car(Rfs))) andalso al_null(assoc(al_car(al_car(Rfs)), Fs))) of
            true -> true;
            false -> xa_mty_omits_req_p(al_cdr(Rfs), Fs)
        end
    end.

%% True when a required pattern key is missing from a closed record, or a singleton literal sub-pattern meets a
%% different singleton field type.
xa_mty_pat_key_clash_p(Fs, Fv, Cx) ->
    case (Fs =:= nil orelse Fs =:= []) of
        true -> nil;
        false ->
            Pf = al_car(Fs),
            Rf = xa_gtrec_field(xa_gtrec_f_fields(Fv), al_car(Pf)),
            Sub = al_nth(2, Pf),
            Ft = case (Rf =:= nil orelse Rf =:= []) of
                true -> nil;
                false -> xa_gtyp_deref(al_nth(2, Rf), al_nth(0, Cx))
            end,
            case ((Rf =:= nil orelse Rf =:= []) andalso
                al_null(xa_gtrec_f_open(Fv)) andalso
                (al_nth(1, Pf) =:= "req")) of
                true -> true;
                false -> case ((al_car(Sub) =:= "sym") andalso
                    al_truthy(xa_sym_lit_p(Ft)) andalso
                    (not (Ft =:= ("sym:" ++ al_nth(1, Sub))))) of
                    true -> true;
                    false -> xa_mty_pat_key_clash_p(al_cdr(Fs), Fv, Cx)
                end
            end
    end.

%% Raises a checker diagnostic in the current function.
xa_mty_err(Cx, Msg) ->
    error(("Type error in " ++ (al_nth(4, Cx) ++ (": " ++ Msg)))).

%% Display of a raw pattern type (a refined alias shows its own name).
xa_mty_raw_disp(Rawt) ->
    case ((xa_mpat_hn(Rawt) =:= "__xa_refined") andalso
        al_pairp(al_cdr(al_cdr(Rawt))) andalso
        is_list(al_nth(2, Rawt))) of
        true -> al_nth(2, Rawt);
        false -> format_sexp(Rawt)
    end.

%% Display of a checker type term.
xa_mty_fmt(T0, Cx) ->
    case (T0 =:= nil orelse T0 =:= []) of
        true -> "any";
        false -> xa_gtyp_fmt_eval(T0, al_nth(0, Cx), nil)
    end.

%% Predicate inclusion for a literal pattern of kind `k`.
xa_mty_lit_may_p(K, Cls) ->
    case (K =:= "str") of
        true -> (Cls =:= "STR");
        false -> case (K =:= "fix") of
            true -> (Cls =:= "FIX");
            false -> case (K =:= "big") of
                true -> (Cls =:= "BIG");
                false -> case (K =:= "f64") of
                    true -> (Cls =:= "F64");
                    false -> case (K =:= "vec") of
                        true -> xa_mty_vecp_cls_p(Cls);
                        false -> true
                    end
                end
            end
        end
    end.

%% True when some summary of `ss` may match the atom.
xa_mty_sums_may_p(Ss, M, Cls, Cx) ->
    case (Ss =:= nil orelse Ss =:= []) of
        true -> nil;
        false -> case al_truthy(xa_mty_sum_may_p(al_car(Ss), M, Cls, Cx)) of
            true -> true;
            false -> xa_mty_sums_may_p(al_cdr(Ss), M, Cls, Cx)
        end
    end.

%% True when a value of atom `(m . cls)` may match an arm with summary `s`.
xa_mty_sum_may_p(S, M, Cls, Cx) ->
    K = al_car(S),
    case (K =:= "or") of
        true -> xa_mty_sums_may_p(al_nth(1, S), M, Cls, Cx);
        false -> case (K =:= "w") of
            true -> true;
            false -> case (Cls =:= "ANY") of
                true -> true;
                false -> case (K =:= "nil") of
                    true -> (Cls =:= "NIL");
                    false -> case (K =:= "t") of
                        true -> (Cls =:= "T");
                        false -> case (K =:= "sym") of
                            true -> ((Cls =:= "SYM") orelse (Cls =:= ("SYM:" ++ al_nth(1, S))));
                            false -> case (K =:= "lit") of
                                true -> xa_mty_lit_may_p(al_nth(1, S), Cls);
                                false -> case (K =:= "pair") of
                                    true -> (Cls =:= "PAIR");
                                    false -> case (K =:= "vec") of
                                        true -> xa_mty_vecp_cls_p(Cls);
                                        false -> case (K =:= "ty") of
                                            true -> xa_mty_tms_may_p(al_car(xa_mty_ty_info(al_nth(1, S), Cx)), M, Cls, Cx);
                                            false -> case (K =:= "rec") of
                                                true -> ((Cls =:= "MAP") orelse
                                                    ((Cls =:= "R") andalso al_null(xa_mty_pat_rec_disjoint_p(al_nth(1, S), al_nth(2, S), M, Cx))));
                                                false -> case (K =:= "var") of
                                                    true -> case case (Cls =:= "VEC") of true -> xa_mty_vec_sym_p(M, al_nth(0, Cx)); false -> nil end of
                                                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                                        _ ->
                                                            ((Cls =:= ("D:" ++ al_nth(2, S))) andalso (xa_mty_nom(M) =:= al_nth(1, S)))
                                                    end;
                                                    false -> case (K =:= "struct") of
                                                        true -> case case (Cls =:= "VEC") of true -> xa_mty_vec_sym_p(M, al_nth(0, Cx)); false -> nil end of
                                                            AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                                            _ ->
                                                                ((Cls =:= "S") andalso (xa_mty_nom(M) =:= al_nth(1, S)))
                                                        end;
                                                        false -> true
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

%% True when some summary of `ss` covers the atom.
xa_mty_sums_covers_p(Ss, M, Cls, Cx) ->
    case (Ss =:= nil orelse Ss =:= []) of
        true -> nil;
        false -> case al_truthy(xa_mty_sum_covers_p(al_car(Ss), M, Cls, Cx)) of
            true -> true;
            false -> xa_mty_sums_covers_p(al_cdr(Ss), M, Cls, Cx)
        end
    end.

%% True when every value of atom `(m . cls)` matches an (unguarded) arm with summary `s`.
xa_mty_sum_covers_p(S, M, Cls, Cx) ->
    K = al_car(S),
    case (K =:= "or") of
        true -> xa_mty_sums_covers_p(al_nth(1, S), M, Cls, Cx);
        false -> case (K =:= "w") of
            true -> true;
            false -> case (K =:= "nil") of
                true -> (Cls =:= "NIL");
                false -> case (K =:= "t") of
                    true -> (Cls =:= "T");
                    false -> case (K =:= "sym") of
                        true -> (Cls =:= ("SYM:" ++ al_nth(1, S)));
                        false -> case (K =:= "pair") of
                            true -> case al_truthy(al_nth(1, S)) of true -> (Cls =:= "PAIR"); false -> nil end;
                            false -> case (K =:= "ty") of
                                true -> case al_truthy(al_nth(2, S)) of
                                    true ->
                                        begin
                                            Ti = xa_mty_ty_info(al_nth(1, S), Cx),
                                            xa_mty_tms_covers_p(al_car(Ti), M, Cls, al_cdr(Ti), Cx)
                                        end;
                                    false -> nil
                                end;
                                false -> case (K =:= "rec") of
                                    true -> xa_mty_rec_covers_p(al_nth(1, S), al_nth(2, S), M, Cls, Cx);
                                    false -> case (K =:= "var") of
                                        true -> case al_truthy(al_nth(3, S)) of
                                            true ->
                                                ((Cls =:= ("D:" ++ al_nth(2, S))) andalso (xa_mty_nom(M) =:= al_nth(1, S)));
                                            false -> nil
                                        end;
                                        false -> case (K =:= "struct") of
                                            true -> case al_truthy(al_nth(2, S)) of
                                                true ->
                                                    ((Cls =:= "S") andalso (xa_mty_nom(M) =:= al_nth(1, S)));
                                                false -> nil
                                            end;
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
    end.

%% True when a record field sub-pattern summary accepts every value of field type `ft`.
xa_mty_sub_ok_p(Sub, Ft, Cx) ->
    D = xa_gtyp_deref(Ft, al_nth(0, Cx)),
    case (al_car(Sub) =:= "w") of
        true -> true;
        false -> case (al_car(Sub) =:= "sym") of
            true -> (D =:= ("sym:" ++ al_nth(1, Sub)));
            false -> case (al_car(Sub) =:= "nil") of
                true -> (D =:= "nil");
                false -> case (al_car(Sub) =:= "rec") of
                    true -> case al_truthy(xa_gtrec_term_p(D)) of
                        true ->
                            xa_mty_rec_covers_p(al_nth(1, Sub), al_nth(2, Sub), D, "R", Cx);
                        false -> nil
                    end;
                    false -> case (al_car(Sub) =:= "ty") of
                        true -> case al_truthy(al_nth(2, Sub)) of
                            true ->
                                xa_mty_ty_covers_all_p(al_nth(1, Sub), D, Cx);
                            false -> nil
                        end;
                        false -> nil
                    end
                end
            end
        end
    end.

%% True when type pattern `rawt` covers every atom of type `d` (a nested type pattern on a record field).
xa_mty_ty_covers_all_p(Rawt, D, Cx) ->
    Ti = xa_mty_ty_info(Rawt, Cx),
    Ms = xa_mty_members(D, al_nth(0, Cx)),
    xa_mty_covers_atoms_p(xa_mty_atoms(Ms, 0, al_nth(1, Cx), nil), Ms, al_car(Ti), al_cdr(Ti), Cx).

%% True when every atom is covered by some member of `tms`.
xa_mty_covers_atoms_p(Atoms, Ms, Tms, Ex, Cx) ->
    case (Atoms =:= nil orelse Atoms =:= []) of
        true -> true;
        false -> case al_truthy(xa_mty_tms_covers_p(Tms, al_nth(al_car(al_car(Atoms)), Ms), al_cdr(al_car(Atoms)), Ex, Cx)) of
            true -> xa_mty_covers_atoms_p(al_cdr(Atoms), Ms, Tms, Ex, Cx);
            false -> nil
        end
    end.

%% True when every pattern field summary matches every value of record view `fv`.
xa_mty_rec_fields_ok_p(Fs, Fv, Cx) ->
    case (Fs =:= nil orelse Fs =:= []) of
        true -> true;
        false ->
            Pf = al_car(Fs),
            Mode = al_nth(1, Pf),
            Rf = xa_gtrec_field(xa_gtrec_f_fields(Fv), al_car(Pf)),
            Ok = case (Rf =:= nil orelse Rf =:= []) of
                true -> ((Mode =:= "dflt") orelse
                    ((Mode =:= "opt") andalso
                        ((al_car(al_nth(2, Pf)) =:= "w") orelse
                            ((al_car(al_nth(2, Pf)) =:= "nil") andalso al_null(xa_gtrec_f_open(Fv))))));
                false -> case al_truthy(al_nth(1, Rf)) of
                    true -> xa_mty_sub_ok_p(al_nth(2, Pf), al_nth(2, Rf), Cx);
                    false -> case (Mode =:= "req") of
                        true -> nil;
                        false -> case (Mode =:= "dflt") of
                            true -> true;
                            false -> ((al_car(al_nth(2, Pf)) =:= "w") andalso true)
                        end
                    end
                end
            end,
            case al_truthy(Ok) of true -> xa_mty_rec_fields_ok_p(al_cdr(Fs), Fv, Cx); false -> nil end
    end.

%% True when every key of record fields `rfs` is listed in pattern fields `fs`.
xa_mty_all_listed_p(Rfs, Fs) ->
    case (Rfs =:= nil orelse Rfs =:= []) of
        true -> true;
        false -> case al_null(assoc(al_car(al_car(Rfs)), Fs)) of
            true -> nil;
            false -> xa_mty_all_listed_p(al_cdr(Rfs), Fs)
        end
    end.

%% Record pattern coverage: a closed pattern listing every key of a closed record, or an open pattern listing only
%% keys the record declares, with irrefutable (or the field's singleton) sub-patterns; `(record &open)` covers maps.
xa_mty_rec_covers_p(Closed, Fs, M, Cls, Cx) ->
    case (Cls =:= "MAP") of
        true -> ((not al_truthy(Closed)) andalso (Fs =:= nil orelse Fs =:= []));
        false -> case (Cls =:= "R") of
            true -> Fv = xa_gtrec_flat(M, al_nth(0, Cx)),
            case ((not al_truthy(Closed)) orelse
                (al_null(xa_gtrec_f_open(Fv)) andalso al_truthy(xa_mty_all_listed_p(xa_gtrec_f_fields(Fv), Fs)))) of
                true ->
                    xa_mty_rec_fields_ok_p(Fs, Fv, Cx);
                false -> nil
            end;
            false -> nil
        end
    end.

%% Atoms of `atoms` not covered by any summary of `sums`.
xa_mty_uncovered(Atoms, Sums, Ms, Cx, Acc) ->
    case (Atoms =:= nil orelse Atoms =:= []) of
        true -> lists:reverse(Acc);
        false ->
            A = al_car(Atoms),
            xa_mty_uncovered(
                al_cdr(Atoms),
                Sums,
                Ms,
                Cx,
                case al_truthy(xa_mty_sums_covers_p(Sums, al_nth(al_car(A), Ms), al_cdr(A), Cx)) of
                    true -> Acc;
                    false -> al_cons(A, Acc)
                end
            )
    end.

%% True when summary `s` may match some atom of `atoms`.
xa_mty_any_may_p(S, Atoms, Ms, Cx) ->
    case (Atoms =:= nil orelse Atoms =:= []) of
        true -> nil;
        false -> case al_truthy(xa_mty_sum_may_p(S, al_nth(al_car(al_car(Atoms)), Ms), al_cdr(al_car(Atoms)), Cx)) of
            true -> true;
            false -> xa_mty_any_may_p(S, al_cdr(Atoms), Ms, Cx)
        end
    end.

%% Display of an atom for the exhaustiveness diagnostic.
xa_mty_atom_disp(A, Ms, Cx) ->
    Cls = al_cdr(A),
    M = al_nth(al_car(A), Ms),
    case (Cls =:= "FIX") of
        true -> "i64";
        false -> case (Cls =:= "BIG") of
            true -> "int outside i64";
            false -> case (Cls =:= "F64") of
                true -> "f64";
                false -> case (Cls =:= "STR") of
                    true -> "str";
                    false -> case (Cls =:= "SYM") of
                        true -> "sym";
                        false -> case (Cls =:= "T") of
                            true -> "t";
                            false -> case (Cls =:= "NIL") of
                                true -> "nil";
                                false -> case (Cls =:= "PAIR") of
                                    true -> "non-empty list";
                                    false -> case al_truthy(xa_mty_pfx_p(Cls, "SYM:")) of
                                        true -> ("'" ++ al_sub(Cls, 4, al_len(Cls)));
                                        false -> case al_truthy(xa_mty_pfx_p(Cls, "D:")) of
                                            true -> ("variant " ++ (al_sub(Cls, 2, al_len(Cls)) ++ (" of " ++ xa_mty_fmt(M, Cx))));
                                            false -> xa_mty_fmt(M, Cx)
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

%% Admissibility (rule 2) of a top-level type pattern against the residual atoms.
xa_mty_chk_admissible(S, Res, Ms, St, Cx) ->
    Tr = xa_mty_ty_term(al_nth(1, S), Cx),
    Tms = xa_mty_members(al_car(Tr), al_nth(0, Cx)),
    Ex = xa_mty_exact_p(al_car(Tr), al_cdr(Tr), Cx),
    xa_mty_adm_loop(Res, Tms, al_car(Tr), Ex, al_nth(1, S), Ms, St, Cx).

%% Walks the residual atoms for `xa-mty-chk-admissible`.
xa_mty_adm_loop(Res, Tms, Term, Ex, Rawt, Ms, St, Cx) ->
    case (Res =:= nil orelse Res =:= []) of
        true -> true;
        false ->
            A = al_car(Res),
            M = al_nth(al_car(A), Ms),
            Cls = al_cdr(A),
            case (al_truthy(xa_mty_tms_may_p(Tms, M, Cls, Cx)) andalso
                (Ex =:= nil orelse Ex =:= []) andalso
                ((Cls =:= "ANY") orelse al_null(xa_mty_sub_p(M, Term, Cx)))) of
                true ->
                    xa_mty_err(
                        Cx,
                        ("type pattern " ++ (xa_mty_raw_disp(Rawt) ++ (" cannot be decided against " ++ (xa_mty_fmt(St, Cx) ++ (": " ++ (xa_mty_fmt(M, Cx) ++ (" passes the same runtime test (match " ++ (xa_mty_fmt(M, Cx) ++ " first or test the elements)"))))))))
                    );
                false -> xa_mty_adm_loop(al_cdr(Res), Tms, Term, Ex, Rawt, Ms, St, Cx)
            end
    end.

%% Record members of `ms`.
xa_mty_rec_members(Ms, Acc) ->
    case (Ms =:= nil orelse Ms =:= []) of
        true -> lists:reverse(Acc);
        false -> case (al_pairp(al_car(Ms)) andalso
            (al_car(al_car(Ms)) =:= "g") andalso
            al_truthy(xa_gtrec_name_p(al_nth(1, al_car(Ms))))) of
            true -> xa_mty_rec_members(al_cdr(Ms), al_cons(al_car(Ms), Acc));
            false -> xa_mty_rec_members(al_cdr(Ms), Acc)
        end
    end.

%% Record pattern rules (rule 5) against a scrutinee with exactly one record member `r`: unknown keys and
%% `:opt` on a required key.
xa_mty_chk_rec_single(Fs, R, Cx) ->
    case (Fs =:= nil orelse Fs =:= []) of
        true -> true;
        false ->
            Pf = al_car(Fs),
            Fv = xa_gtrec_flat(R, al_nth(0, Cx)),
            Rf = xa_gtrec_field(xa_gtrec_f_fields(Fv), al_car(Pf)),
            case ((Rf =:= nil orelse Rf =:= []) andalso al_null(xa_gtrec_f_open(Fv))) of
                true -> xa_mty_err(
                    Cx,
                    ("record pattern key " ++ (al_car(Pf) ++ (" is not a key of " ++ xa_mty_fmt(R, Cx))))
                );
                false -> case ((not (Rf =:= nil orelse Rf =:= [])) andalso
                    al_truthy(al_nth(1, Rf)) andalso
                    (not (al_nth(1, Pf) =:= "req"))) of
                    true -> xa_mty_err(
                        Cx,
                        ("key " ++ (al_car(Pf) ++ (" is required in " ++ (xa_mty_fmt(R, Cx) ++ "; drop :opt"))))
                    );
                    false -> xa_mty_chk_rec_single(al_cdr(Fs), R, Cx)
                end
            end
    end.

%% Rule 5 for a top-level record arm `i`.
xa_mty_chk_rec_arm(S, Pat, I, Atoms, Ms, St, Cx) ->
    Rms = xa_mty_rec_members(Ms, nil),
    case ((is_list(Rms) andalso Rms =/= []) andalso
        al_null(al_cdr(Rms)) andalso
        al_null(xa_mty_has_any_p(Atoms)) andalso
        (xa_list_len(Ms) =:= 1)) of
        true -> xa_mty_chk_rec_single(al_nth(2, S), al_car(Rms), Cx);
        false -> case ((is_list(Rms) andalso Rms =/= []) andalso al_null(al_cdr(Rms))) of
            true -> xa_mty_chk_rec_opt_only(al_nth(2, S), al_car(Rms), Cx);
            false -> true
        end
    end.

%% `:opt` on a key the single record member requires.
xa_mty_chk_rec_opt_only(Fs, R, Cx) ->
    case (Fs =:= nil orelse Fs =:= []) of
        true -> true;
        false ->
            Pf = al_car(Fs),
            Rf = xa_gtrec_field(xa_gtrec_f_fields(xa_gtrec_flat(R, al_nth(0, Cx))), al_car(Pf)),
            case ((not (Rf =:= nil orelse Rf =:= [])) andalso
                al_truthy(al_nth(1, Rf)) andalso
                (not (al_nth(1, Pf) =:= "req"))) of
                true ->
                    xa_mty_err(
                        Cx,
                        ("key " ++ (al_car(Pf) ++ (" is required in " ++ (xa_mty_fmt(R, Cx) ++ "; drop :opt"))))
                    );
                false -> xa_mty_chk_rec_opt_only(al_cdr(Fs), R, Cx)
            end
    end.

%% Reachability (rule 8) and the never-matching arm diagnostic (rule 5).
xa_mty_chk_reach(S, Pat, I, Res, Atoms, Ms, St, Cx) ->
    case al_truthy(xa_mty_any_may_p(S, Res, Ms, Cx)) of
        true -> true;
        false -> case al_null(xa_mty_any_may_p(S, Atoms, Ms, Cx)) of
            true -> xa_mty_err(
                Cx,
                ("match arm " ++ (al_str(I) ++ (" (" ++ (format_sexp(Pat) ++ (") can never match " ++ xa_mty_fmt(St, Cx))))))
            );
            false -> xa_mty_err(
                Cx,
                ("unreachable match arm " ++ (al_str(I) ++ (" (" ++ (format_sexp(Pat) ++ "): every value it matches is matched by an earlier arm"))))
            )
        end
    end.

%% Missing variants recorded by the expander's matrix for data type `d`, or `'all` when `d` has no entry.
xa_mty_info_missing(D, Info) ->
    case (Info =:= nil orelse Info =:= []) of
        true -> all;
        false -> case (al_car(al_car(Info)) =:= D) of
            true -> al_nth(2, al_car(Info));
            false -> xa_mty_info_missing(D, al_cdr(Info))
        end
    end.

%% Exhaustiveness (rule 7): every residual atom must be covered by the variant matrix, unless an `any` atom exists.
xa_mty_chk_exhaust(Res, Atoms, Ms, St, Info, Cx) ->
    case al_truthy(xa_mty_has_any_p(Atoms)) of
        true -> true;
        false -> case (Res =:= nil orelse Res =:= []) of
            true -> true;
            false -> A = al_car(Res),
            Cls = al_cdr(A),
            Miss = case al_truthy(xa_mty_pfx_p(Cls, "D:")) of
                true -> xa_mty_info_missing(xa_mty_nom(al_nth(al_car(A), Ms)), Info);
                false -> all
            end,
            case ((not (Miss =:= all)) andalso
                al_null(xa_mpat_member_equal_p(al_sub(Cls, 2, al_len(Cls)), Miss))) of
                true -> xa_mty_chk_exhaust(al_cdr(Res), Atoms, Ms, St, Info, Cx);
                false ->
                    xa_mty_err(
                        Cx,
                        ("non-exhaustive match on " ++ (xa_mty_fmt(St, Cx) ++ (": missing " ++ xa_mty_atom_disp(A, Ms, Cx))))
                    )
            end
        end
    end.

%% Walks the arms of a typed match: admissibility, record rules, reachability, then exhaustiveness.
xa_mty_arm_loop(Arms, I, Res, Atoms, Ms, St, Info, Cx) ->
    case (Arms =:= nil orelse Arms =:= []) of
        true -> xa_mty_chk_exhaust(Res, Atoms, Ms, St, Info, Cx);
        false ->
            A = al_car(Arms),
            Pat = al_nth(0, A),
            S = al_nth(1, A),
            _Adm = case (al_car(S) =:= "ty") of
                true -> xa_mty_chk_admissible(S, Res, Ms, St, Cx);
                false -> true
            end,
            _Rec = case (al_car(S) =:= "rec") of
                true -> xa_mty_chk_rec_arm(S, Pat, I, Atoms, Ms, St, Cx);
                false -> true
            end,
            _Reach = case al_truthy(al_nth(3, A)) of
                true -> true;
                false -> xa_mty_chk_reach(S, Pat, I, Res, Atoms, Ms, St, Cx)
            end,
            Nres = case al_truthy(al_nth(2, A)) of
                true -> Res;
                false -> xa_mty_uncovered(Res, [S], Ms, Cx, nil)
            end,
            xa_mty_arm_loop(al_cdr(Arms), (I + 1), Nres, Atoms, Ms, St, Info, Cx)
    end.

%% Analysis of a typed match over scrutinee type `st`.
xa_mty_analyze(St, Arms, Info, Cx) ->
    Ms = xa_mty_members(St, al_nth(0, Cx)),
    Atoms = xa_mty_atoms(Ms, 0, al_nth(1, Cx), nil),
    xa_mty_arm_loop(Arms, 1, Atoms, Atoms, Ms, St, Info, Cx).

%% Analysis context from the checker state and the current `dyn`.
xa_mty_cx(State, Dyn) ->
    [al_car(Dyn), al_at(State, 3), al_at(State, 7), Dyn, al_at(State, 0)].

%% Distinct member indices of `atoms` whose atom passes `pred` over `(m cls)` (`kind` selects the predicate).
xa_mty_res_idx(Atoms, Ms, Tms, Cx, Acc) ->
    case (Atoms =:= nil orelse Atoms =:= []) of
        true -> lists:reverse(Acc);
        false ->
            A = al_car(Atoms),
            xa_mty_res_idx(
                al_cdr(Atoms),
                Ms,
                Tms,
                Cx,
                case (al_null(xa_mpat_member_equal_p(al_car(A), Acc)) andalso
                    al_truthy(xa_mty_tms_may_p(Tms, al_nth(al_car(A), Ms), al_cdr(A), Cx))) of
                    true -> al_cons(al_car(A), Acc);
                    false -> Acc
                end
            )
    end.

%% Join of candidate types; a `nil` candidate makes the join of the others optional (`str` + `nil` = `(? str)`)
%% rather than leaving it to the gradual join.
xa_mty_join_all(Ts, Dflt, Dyn) ->
    case al_truthy(xa_mpat_member_equal_p("nil", Ts)) of
        true ->
            R = xa_mty_join_raw(xa_mty_drop_nil(Ts, nil), "nil", Dyn),
            al_cons(case (al_car(R) =:= "nil") of
    true -> "nil";
    false -> xa_gtyp_mk_opt(al_car(R))
end, al_cdr(R));
        false -> xa_mty_join_raw(Ts, Dflt, Dyn)
    end.

%% Candidates other than `nil`.
xa_mty_drop_nil(Ts, Acc) ->
    case (Ts =:= nil orelse Ts =:= []) of
        true -> lists:reverse(Acc);
        false -> case (al_car(Ts) =:= "nil") of
            true -> xa_mty_drop_nil(al_cdr(Ts), Acc);
            false -> xa_mty_drop_nil(al_cdr(Ts), al_cons(al_car(Ts), Acc))
        end
    end.

%% Joins a list of types into one `(type . dyn)`; an empty list yields `dflt`.
xa_mty_join_raw(Ts, Dflt, Dyn) ->
    case (Ts =:= nil orelse Ts =:= []) of
        true -> al_cons(Dflt, Dyn);
        false -> case al_null(al_cdr(Ts)) of
            true -> al_cons(al_car(Ts), Dyn);
            false -> R = xa_gtyp_join2(al_car(Ts), al_nth(1, Ts), Dyn),
            xa_mty_join_raw(al_cons(al_car(R), al_cdr(al_cdr(Ts))), Dflt, al_cdr(R))
        end
    end.

%% Clips each candidate member to the pattern type: a member already a subtype keeps its type, else the type.
xa_mty_clip(Idxs, Ms, Term, Cx, Acc) ->
    case (Idxs =:= nil orelse Idxs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            M = al_nth(al_car(Idxs), Ms),
            xa_mty_clip(
                al_cdr(Idxs),
                Ms,
                Term,
                Cx,
                al_cons(case (al_truthy(xa_mty_sub_p(M, Term, Cx)) orelse al_truthy(xa_mty_same_adt_p(M, Term, Cx))) of
                    true -> M;
                    false -> Term
                end, Acc)
            )
    end.

%% True when member `m` applies the parameterized nominal that a bare `"struct:<n>"` pattern type names (the variant
%% arm of a `(D T)` member): the bare name unifies with no instance, so the member keeps its own type arguments.
xa_mty_same_adt_p(M, Term, Cx) ->
    D = xa_gtyp_deref(M, al_nth(0, Cx)),
    (is_list(Term) andalso
        (is_list(D) andalso D =/= []) andalso
        (al_car(D) =:= "g") andalso
        al_pairp(al_cdr(D)) andalso
        is_list(al_nth(1, D)) andalso
        (Term =:= ("struct:" ++ al_nth(1, D)))).

%% Residual atoms of type `st` after the prior unguarded arm summaries `pri`, with its members: `(atoms . ms)`.
xa_mty_residual(St, Pri, Cx) ->
    Ms = xa_mty_members(St, al_nth(0, Cx)),
    Atoms = xa_mty_atoms(Ms, 0, al_nth(1, Cx), nil),
    al_cons(case (Pri =:= nil orelse Pri =:= []) of
    true -> Atoms;
    false -> xa_mty_uncovered(Atoms, Pri, Ms, Cx, nil)
end, Ms).

%% Admissibility (rule 2) of a type-pattern marker over the static type `st` of the value it reads (the residual
%% after `priors` at the top of an arm, the projection's type when nested); variant narrowing markers carry a fourth
%% element and are exempt, since their arm's header test decides them.
xa_mty_chk_adm_at(St, Spec, Cx) ->
    Rs = xa_mty_residual(St, al_nth(2, Spec), Cx),
    xa_mty_chk_admissible(["ty", al_nth(1, Spec), true], al_car(Rs), al_cdr(Rs), St, Cx).

%% Rule 4 binder type under `(: x T)`: the join of the residual members whose atoms may pass `T`, each clipped to
%% `T`; returns `(type . dyn)`.
xa_mty_binder_type(St, Rawt, Pri, Cx) ->
    Tr = xa_mty_ty_term(Rawt, Cx),
    Term = xa_mty_open_adt(al_car(Tr), Cx),
    Rs = xa_mty_residual(St, Pri, Cx),
    Tms = xa_mty_members(Term, al_nth(0, Cx)),
    Idxs = xa_mty_res_idx(al_car(Rs), al_cdr(Rs), Tms, Cx, nil),
    xa_mty_join_all(xa_mty_clip(Idxs, al_cdr(Rs), Term, Cx, nil), Term, al_nth(3, Cx)).

%% A bare `"struct:<n>"` naming a parameterized ADT with no effect parameter becomes `(n ? ...)`, so an `any` member
%% clipped to a variant arm's type still reaches that ADT's accessors; any other type is returned unchanged.
xa_mty_open_adt(Term, Cx) ->
    N = case (is_list(Term) andalso (al_len(Term) > 7) andalso (al_sub(Term, 0, 7) =:= "struct:")) of
        true -> al_sub(Term, 7, al_len(Term));
        false -> ""
    end,
    Tm = case (N =:= "") of
        true -> nil;
        false -> xa_sb_get_val((" ?typmeta:" ++ N), al_nth(1, Cx))
    end,
    case ((is_list(Tm) andalso Tm =/= []) andalso
        (al_nth(0, Tm) > 0) andalso
        al_truthy(xa_mty_no_eff_params_p(al_nth(1, Tm)))) of
        true -> ["g", N, xa_mty_nils(al_nth(0, Tm), nil)];
        false -> Term
    end.

%% True when no declared parameter name carries the effect `!` prefix.
xa_mty_no_eff_params_p(Ps) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> true;
        false -> case (is_list(al_car(Ps)) andalso (al_len(al_car(Ps)) > 0) andalso (al_at(al_car(Ps), 0) =:= 33)) of
            true -> nil;
            false -> xa_mty_no_eff_params_p(al_cdr(Ps))
        end
    end.

%% A list of `n` gradual (`nil`) type arguments.
xa_mty_nils(N, Acc) ->
    case (N > 0) of
        true -> xa_mty_nils((N - 1), al_cons(nil, Acc));
        false -> Acc
    end.

%% Field type of key `k` (mode `req`, `opt`, `dflt`) contributed by one member, or `'none` when it contributes
%% nothing (a closed record lacking the key under `req`/`dflt`, a non-map member); under `opt` such a record
%% contributes `nil`, the value an absent key binds.
xa_mty_member_field(M, K, Mode, Cx) ->
    case (M =:= nil orelse M =:= []) of
        true -> nil;
        false -> case ((is_list(M) andalso M =/= []) andalso
            (al_car(M) =:= "g") andalso
            al_truthy(xa_gtrec_name_p(al_nth(1, M)))) of
            true -> Fv = xa_gtrec_flat(M, al_nth(0, Cx)),
            Rf = xa_gtrec_field(xa_gtrec_f_fields(Fv), K),
            case (Rf =:= nil orelse Rf =:= []) of
                true -> case al_truthy(xa_gtrec_f_open(Fv)) of
                    true -> nil;
                    false -> case (Mode =:= "opt") of
                        true -> "nil";
                        false -> none
                    end
                end;
                false -> case ((Mode =:= "opt") andalso al_null(al_nth(1, Rf))) of
                    true -> xa_gtyp_mk_opt(al_nth(2, Rf));
                    false -> al_nth(2, Rf)
                end
            end;
            false -> case ((is_list(M) andalso M =/= []) andalso
                (al_car(M) =:= "g") andalso
                (al_nth(1, M) =:= "map") andalso
                al_pairp(al_cdr(al_nth(2, M)))) of
                true -> V = al_nth(1, al_nth(2, M)),
                case (Mode =:= "opt") of
                    true -> xa_gtyp_mk_opt(V);
                    false -> V
                end;
                false -> case (M =:= "map") of
                    true -> nil;
                    false -> none
                end
            end
        end
    end.

%% Field types of the residual members (distinct indices) of a record position.
xa_mty_field_cands(Atoms, Ms, K, Mode, Cx, Seen, Acc) ->
    case (Atoms =:= nil orelse Atoms =:= []) of
        true -> lists:reverse(Acc);
        false ->
            I = al_car(al_car(Atoms)),
            case al_truthy(xa_mpat_member_equal_p(I, Seen)) of
                true -> xa_mty_field_cands(al_cdr(Atoms), Ms, K, Mode, Cx, Seen, Acc);
                false ->
                    Ft = xa_mty_member_field(al_nth(I, Ms), K, Mode, Cx),
                    xa_mty_field_cands(
                        al_cdr(Atoms),
                        Ms,
                        K,
                        Mode,
                        Cx,
                        al_cons(I, Seen),
                        case (Ft =:= none) of
                            true -> Acc;
                            false -> al_cons(Ft, Acc)
                        end
                    )
            end
    end.

%% Rule 4 field type over every record, map and `any` member the position may hold; returns `(type . dyn)`.
xa_mty_field_type(St, K, Mode, Pri, Cx) ->
    Rs = xa_mty_residual(St, Pri, Cx),
    xa_mty_join_all(
        xa_mty_field_cands(al_car(Rs), al_cdr(Rs), al_str(K), string:lowercase(al_str(Mode)), Cx, nil, nil),
        nil,
        al_nth(3, Cx)
    ).

%% Non-`nil` part of a type (for `__xa_nn`).
xa_mty_nonnil(T0, Subst) ->
    D = xa_gtyp_deref(T0, Subst),
    case ((is_list(D) andalso D =/= []) andalso (al_car(D) =:= "?")) of
        true -> al_nth(1, D);
        false -> D
    end.

%% Synchronously types expression `e` in `env`; returns `(type . dyn)`.
xa_mty_sync(E, Env, State, Dyn) ->
    xa_gtyp_eval(E, Env, nil, State, Dyn).

%% Joins the types of several static descriptors (one per `or` alternative); returns `(type . dyn)`.
xa_mty_msrc(Sdxs, Env, State, Dyn, Acc) ->
    case (Sdxs =:= nil orelse Sdxs =:= []) of
        true -> xa_mty_join_all(lists:reverse(Acc), nil, Dyn);
        false ->
            R = xa_mty_sync(al_car(Sdxs), Env, State, Dyn),
            xa_mty_msrc(al_cdr(Sdxs), Env, State, al_cdr(R), al_cons(al_car(R), Acc))
    end.

%% Types a defaulted field's default against the field type (rule 5 default diagnostic); returns `(type . dyn)`.
xa_mty_eval_dflt(Spec, E, Env, State, Dyn) ->
    Mr = xa_mty_sync(al_nth(1, Spec), Env, State, Dyn),
    Fr = xa_mty_field_type(al_car(Mr), al_nth(2, Spec), dflt, al_nth(3, Spec), xa_mty_cx(State, al_cdr(Mr))),
    Exp = al_car(Fr),
    Dr = xa_mty_sync(E, Env, State, al_cdr(Fr)),
    case (Exp =:= nil orelse Exp =:= []) of
        true -> Dr;
        false -> case al_truthy(al_car(xa_gtyp_unify_one(al_car(Dr), Exp, al_cdr(Dr)))) of
            true -> al_cons(Exp, al_cdr(Dr));
            false -> xa_mty_err(
                xa_mty_cx(State, al_cdr(Dr)),
                ("record pattern default for " ++ (al_str(al_nth(2, Spec)) ++ (" expected " ++ (xa_mty_fmt(Exp, xa_mty_cx(State, al_cdr(Dr))) ++ (", got " ++ xa_mty_fmt(al_car(Dr), xa_mty_cx(State, al_cdr(Dr))))))))
            )
        end
    end.

%% Evaluates a Wave-T18 marker for the generic checker (dispatched from `xa-gtyp-eval-uniq` before any ADT field
%% marker): binder types come from the spec, never from the wrapped probe read.
xa_mty_eval(Spec, Args, Env, Kstk, State, Dyn) ->
    Hd = al_str(al_car(Spec)),
    E = al_nth(1, Args),
    case (Hd =:= "__xa_many") of
        true -> xa_gtyp_cont(nil, Env, Kstk, State, Dyn);
        false -> case (Hd =:= "__xa_nn") of
            true -> R = xa_mty_sync(E, Env, State, Dyn),
            xa_gtyp_cont(xa_mty_nonnil(al_car(R), al_car(al_cdr(R))), Env, Kstk, State, al_cdr(R));
            false -> case (Hd =:= "__xa_mty") of
                true -> R_1 = xa_mty_sync(E, Env, State, Dyn),
                Cx = xa_mty_cx(State, al_cdr(R_1)),
                _Adm = case al_pairp(al_cdr(al_cdr(al_cdr(Spec)))) of
                    true -> true;
                    false -> xa_mty_chk_adm_at(al_car(R_1), Spec, Cx)
                end,
                Bt = xa_mty_binder_type(al_car(R_1), al_nth(1, Spec), al_nth(2, Spec), Cx),
                xa_gtyp_cont(al_car(Bt), Env, Kstk, State, al_cdr(Bt));
                false -> case (Hd =:= "__xa_msrc") of
                    true -> R_2 = xa_mty_msrc(al_cdr(Spec), Env, State, Dyn, nil),
                    xa_gtyp_cont(al_car(R_2), Env, Kstk, State, al_cdr(R_2));
                    false -> case (Hd =:= "__xa_mfld") of
                        true -> R_3 = xa_mty_sync(al_nth(1, Spec), Env, State, Dyn),
                        Ft = xa_mty_field_type(
                            al_car(R_3),
                            al_nth(2, Spec),
                            al_nth(3, Spec),
                            al_nth(4, Spec),
                            xa_mty_cx(State, al_cdr(R_3))
                        ),
                        xa_gtyp_cont(al_car(Ft), Env, Kstk, State, al_cdr(Ft));
                        false -> case (Hd =:= "__xa_mdflt") of
                            true -> R_4 = xa_mty_eval_dflt(Spec, E, Env, State, Dyn),
                            xa_gtyp_cont(al_car(R_4), Env, Kstk, State, al_cdr(R_4));
                            false -> case (Hd =:= "__xa_mchk") of
                                true -> R_5 = xa_mty_sync(al_nth(1, Spec), Env, State, Dyn),
                                xa_gtyp_cont("bool", Env, Kstk, State, al_cdr(R_5));
                                false -> R_6 = xa_mty_sync(al_nth(1, Spec), Env, State, Dyn),
                                _A = xa_mty_analyze(al_car(R_6), al_nth(2, Spec), al_nth(3, Spec), xa_mty_cx(State, al_cdr(R_6))),
                                xa_gtyp_eval(E, Env, Kstk, State, al_cdr(R_6))
                            end
                        end
                    end
                end
            end
        end
    end.

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

al_at(nil, _) -> nil;
al_at({al_vec, L}, I) ->
    Len = length(L),
    K = case I < 0 of true -> Len + I; false -> I end,
    lists:nth(K + 1, L);
al_at(L, I) when is_list(L) ->
    Len = length(L),
    K = case I < 0 of true -> Len + I; false -> I end,
    lists:nth(K + 1, L).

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

