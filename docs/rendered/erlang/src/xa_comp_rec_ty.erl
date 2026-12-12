% [Alien pure view (erlang) | 133 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_gtrec_name_p/1, xa_gtrec_term_p/1, xa_gtrec_rigid/0, xa_gtrec_lit/0, xa_gtrec_shape_loop/2, xa_gtrec_req_tag/1, xa_gtrec_shape/2, xa_gtrec_field_types/2, xa_gtrec_mk/4, xa_gtrec_shape_fields/3, xa_gtrec_zip/3, xa_gtrec_view/1, xa_gtrec_row_name/1, xa_gtrec_merge_one/4, xa_gtrec_merge_fields/3, xa_gtrec_flat_loop/6, xa_gtrec_flat/2, xa_gtrec_f_fields/1, xa_gtrec_f_open/1, xa_gtrec_f_row/1, xa_gtrec_f_rigid_p/1, xa_gtrec_of_flat/1, xa_gtrec_resolved_fix/1, xa_gtrec_field/2, xa_gtrec_field_put/5, xa_gtrec_field_del/3, xa_gtrec_raw_row/3, xa_gtrec_raw_start/4, xa_gtrec_raw_cont/5, xa_gtrec_zip_types/3, xa_gtrec_from_code/1, xa_gtrec_cmp/6, xa_gtrec_all_opt_p/1, xa_gtrec_push_pairs/2, xa_gtrec_row_occurs_p/3, xa_gtrec_unify_rr/5, xa_gtrec_neg_claim_p/2, xa_gtrec_common_type/3, xa_gtrec_push_to_one/3, xa_gtrec_open_or_any_p/1, xa_gtrec_unify_rm/5, xa_gtrec_empty_builder_p/2, xa_gtrec_unify_mr/5, xa_gtrec_unify/5, xa_gtrec_claim_pairs/3, xa_gtrec_inv_eq_push/4, xa_gtrec_req_eq_p/2, xa_gtrec_cast_bad_loop/3, xa_gtrec_row_var_p/1, xa_gtrec_push_inside/3, xa_gtrec_cast_bad_p/2, xa_gtrec_top_rec_p/2, xa_gtrec_top_any_p/4, xa_gtrec_map_boundary_p/3, xa_gtrec_uncheck_actual_p/2, xa_gtrec_chk_binder_cast/4, xa_gtrec_join_closed/5, xa_gtrec_join_common/5, xa_gtrec_join_rr/4, xa_gtrec_join/4, xa_gtrec_op_name/1, xa_gtrec_op_arity/1, xa_gtrec_key_lit/2, xa_gtrec_empty_map_expr_p/1, xa_gtrec_op_site_p/6, xa_gtrec_err/2, xa_gtrec_no_key/3, xa_gtrec_read_type/1, xa_gtrec_join_all/4, xa_gtrec_key_union/2, xa_gtrec_lit_names/2, xa_gtrec_get_union/5, xa_gtrec_op_get/4, xa_gtrec_fits/3, xa_gtrec_op_get_or/5, xa_gtrec_bad_val/5, xa_gtrec_put_rigid_keys/5, xa_gtrec_widen_map/5, xa_gtrec_op_put/6, xa_gtrec_op_del/5, xa_gtrec_key_types/2, xa_gtrec_op_keys/2, xa_gtrec_merge_closed/4, xa_gtrec_op_merge/3, xa_gtrec_merge_widen/3, xa_gtrec_bind_widen/2, xa_gtrec_op/5, xa_gtrec_narrow_has/3, xa_gtrec_fmt_fields/3, xa_gtrec_fmt/2, xa_gtrec_why_pairs/3, xa_gtrec_why_missing/2, xa_gtrec_why_optreq/2, xa_gtrec_why_rr/3, xa_gtrec_why_neg_extra/2, xa_gtrec_why/3, xa_gtrec_raise_why/4, xa_gtrec_narrow_has_env/4, xa_air_ptw_pick_params/4, xa_air_ptw_seed_est/3, xa_air_ptw_local_sites_ok_p/7, xa_air_ptw_wrap_checks/7, xa_air_ptw_ext_tc_set/4, xa_air_opt_br_select_fn/1, xa_air_opt_st_r1_brs_check/0]).

%% True for a reserved record term name (`" rec:<shape>"`).
xa_gtrec_name_p(Nm) ->
    case is_list(Nm) of
        true ->
            case (al_len(Nm) >= 6) of true -> string_eq_at(Nm, 0, " rec:"); false -> nil end;
        false -> nil
    end.

%% True for a record term `("g" " rec:<shape>" args)`.
xa_gtrec_term_p(T0) ->
    case (is_list(T0) andalso T0 =/= []) of
        true ->
            case (al_car(T0) =:= "g") of
                true ->
                    case al_pairp(al_cdr(T0)) of true -> xa_gtrec_name_p(al_nth(1, T0)); false -> nil end;
                false -> nil
            end;
        false -> nil
    end.

%% Mode leaf of a record built from an annotation (rigid: unknown keys are errors).
xa_gtrec_rigid() ->
    " rec-rigid".

%% Mode leaf of a record inferred from a literal (growable by `put`).
xa_gtrec_lit() ->
    " rec-lit".

%% Appends the `:<len>:<key>:<r|o>` segment of every sorted field to the shape string `acc`.
xa_gtrec_shape_loop(Fields, Acc) ->
    case (Fields =:= nil orelse Fields =:= []) of
        true -> Acc;
        false ->
            K = al_car(al_car(Fields)),
            xa_gtrec_shape_loop(
                al_cdr(Fields),
                (Acc ++ (":" ++ (al_str(al_len(K)) ++ (":" ++ (K ++ xa_gtrec_req_tag(al_nth(1, al_car(Fields))))))))
            )
    end.

%% Shape tag of a field's requiredness: `:r` required, `:h` required only by `has` narrowing (still deletable),
%% `:o` optional.
xa_gtrec_req_tag(Rq) ->
    case (Rq =:= has) of
        true -> ":h";
        false -> case al_truthy(Rq) of
            true -> ":r";
            false -> ":o"
        end
    end.

%% Injective shape name of a record: open flag, then each sorted key length-prefixed with its requiredness.
xa_gtrec_shape(Fields, OpenP) ->
    xa_gtrec_shape_loop(
        Fields,
        (" rec:" ++ case al_truthy(OpenP) of
            true -> "o";
            false -> "c"
        end)
    ).

%% Field types of a field list, in order.
xa_gtrec_field_types(Fields, Acc) ->
    case (Fields =:= nil orelse Fields =:= []) of
        true -> lists:reverse(Acc);
        false -> xa_gtrec_field_types(al_cdr(Fields), al_cons(al_nth(2, al_car(Fields)), Acc))
    end.

%% Builds a record term from sorted fields `((key req type) ...)`, the open flag, the row (nil when none) and
%% the mode leaf. A row variable makes the record open.
xa_gtrec_mk(Fields, OpenP, Row, Mode) ->
    [
        "g",
        xa_gtrec_shape(
            Fields,
            case OpenP of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    (not (Row =:= nil orelse Row =:= []))
            end
        ),
        xa_append_fast(
            xa_gtrec_field_types(Fields, nil),
            [
                case (Row =:= nil orelse Row =:= []) of
                    true -> " rec-nil";
                    false -> Row
                end,
                Mode
            ]
        )
    ].

%% Parses the `:<len>:<key>:<r|o>` segments of a shape name from index `i` into `((key req) ...)`.
xa_gtrec_shape_fields(Nm, I, Acc) ->
    case (I >= al_len(Nm)) of
        true -> lists:reverse(Acc);
        false ->
            J = string_find(Nm, ":", (I + 1)),
            Kl = xa_parse_uint_str(al_sub(Nm, (I + 1), J), 0, 0),
            K = al_sub(Nm, (J + 1), (J + (1 + Kl))),
            Rq = al_at(Nm, (J + (2 + Kl))),
            xa_gtrec_shape_fields(
                Nm,
                (J + (3 + Kl)),
                al_cons([
                    K,
                    case (Rq =:= 114) of
                        true -> true;
                        false -> case (Rq =:= 104) of
                            true -> has;
                            false -> nil
                        end
                    end
                ], Acc)
            )
    end.

%% Zips parsed `(key req)` pairs with their argument types into fields; returns `(fields . rest-args)`.
xa_gtrec_zip(Krs, Args, Acc) ->
    case (Krs =:= nil orelse Krs =:= []) of
        true -> al_cons(lists:reverse(Acc), Args);
        false ->
            xa_gtrec_zip(
                al_cdr(Krs),
                al_cdr(Args),
                al_cons([al_car(al_car(Krs)), al_nth(1, al_car(Krs)), al_car(Args)], Acc)
            )
    end.

%% Unflattened view `(fields open-p row mode)` of a record term (`row` nil when the slot holds `" rec-nil"`).
xa_gtrec_view(T0) ->
    Nm = al_nth(1, T0),
    Z = xa_gtrec_zip(xa_gtrec_shape_fields(Nm, 6, nil), al_nth(2, T0), nil),
    Rest = al_cdr(Z),
    Row = case (is_list(Rest) andalso Rest =/= []) of
        true -> al_car(Rest);
        false -> nil
    end,
    Mode = case ((is_list(Rest) andalso Rest =/= []) andalso al_pairp(al_cdr(Rest))) of
        true -> al_nth(1, Rest);
        false -> xa_gtrec_rigid()
    end,
    [
        al_car(Z),
        (al_at(Nm, 5) =:= 111),
        case (Row =:= " rec-nil") of
            true -> nil;
            false -> Row
        end,
        Mode
    ].

%% Display name of a row variable term for diagnostics.
xa_gtrec_row_name(Row) ->
    case ((is_list(Row) andalso Row =/= []) andalso (al_car(Row) =:= "tp")) of
        true -> al_str(al_nth(1, Row));
        false -> "r"
    end.

%% Inserts field `f` into sorted fields `xs`, raising the row-label clash when the key is already present.
xa_gtrec_merge_one(F, Xs, Pre, Row) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> xa_rev_prepend(Pre, [F]);
        false -> case (al_car(F) =:= al_car(al_car(Xs))) of
            true -> error(("Type error: row " ++ (xa_gtrec_row_name(Row) ++ (" already lacks key " ++ al_car(F)))));
            false -> case al_truthy(xa_rec_str_lt(al_car(F), al_car(al_car(Xs)))) of
                true -> xa_rev_prepend(Pre, al_cons(F, Xs));
                false -> xa_gtrec_merge_one(F, al_cdr(Xs), al_cons(al_car(Xs), Pre), Row)
            end
        end
    end.

%% Merges the fields a bound row contributes into the outer fields (duplicate labels rejected).
xa_gtrec_merge_fields(Fields, Extra, Row) ->
    case (Extra =:= nil orelse Extra =:= []) of
        true -> Fields;
        false -> xa_gtrec_merge_fields(xa_gtrec_merge_one(al_car(Extra), Fields, nil, Row), al_cdr(Extra), Row)
    end.

%% Flattening worker: follows bound rows, merging their fields, until an unbound row variable, a rigid row, an
%% anonymous open tail (`any`), or the end of a closed record.
xa_gtrec_flat_loop(Fields, OpenP, Row, Mode, Subst, N) ->
    case (Row =:= nil orelse Row =:= []) of
        true -> [Fields, OpenP, nil, Mode];
        false ->
            D = xa_gtyp_deref(Row, Subst),
            case (N > 64) of
                true -> error("Type error: record row chain exceeds the type size budget");
                false -> case al_truthy(xa_gtrec_term_p(D)) of
                    true -> V = xa_gtrec_view(D),
                    xa_gtrec_flat_loop(
                        xa_gtrec_merge_fields(Fields, al_nth(0, V), Row),
                        al_nth(1, V),
                        al_nth(2, V),
                        Mode,
                        Subst,
                        (N + 1)
                    );
                    false -> case ((D =:= nil orelse D =:= []) orelse is_list(D)) of
                        true -> [Fields, true, nil, Mode];
                        false -> [Fields, true, D, Mode]
                    end
                end
            end
    end.

%% Flattened view `(fields open-p row mode)` of a record term under `subst`: bound rows are merged in, so `row` is
%% nil (closed or anonymous open) or an unbound / rigid row variable.
xa_gtrec_flat(T0, Subst) ->
    V = xa_gtrec_view(T0),
    xa_gtrec_flat_loop(al_nth(0, V), al_nth(1, V), al_nth(2, V), al_nth(3, V), Subst, 0).

%% Fields of a flattened view.
xa_gtrec_f_fields(Fv) ->
    al_nth(0, Fv).

%% True when a flattened view is open (an anonymous tail or a row variable).
xa_gtrec_f_open(Fv) ->
    case al_nth(1, Fv) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            (not al_null(al_nth(2, Fv)))
    end.

%% Row variable of a flattened view, or nil.
xa_gtrec_f_row(Fv) ->
    al_nth(2, Fv).

%% True when a flattened view comes from an annotation (rigid mode).
xa_gtrec_f_rigid_p(Fv) ->
    (not (al_nth(3, Fv) =:= " rec-lit")).

%% Rebuilds a term from a flattened view.
xa_gtrec_of_flat(Fv) ->
    xa_gtrec_mk(al_nth(0, Fv), al_nth(1, Fv), al_nth(2, Fv), al_nth(3, Fv)).

%% Normalizes a resolved record term (every row already substituted) into one flat term, so `xa-gtyp-resolve-eval`
%% never leaves a record nested in another's row slot; any other term is returned unchanged.
xa_gtrec_resolved_fix(T0) ->
    case (al_truthy(xa_gtrec_term_p(T0)) andalso
        al_truthy(xa_gtrec_term_p(al_nth(2, xa_gtrec_view(T0))))) of
        true -> xa_gtrec_of_flat(xa_gtrec_flat(T0, nil));
        false -> T0
    end.

%% Field of key `k` in sorted fields, or nil.
xa_gtrec_field(Fields, K) ->
    case (Fields =:= nil orelse Fields =:= []) of
        true -> nil;
        false -> case (al_car(al_car(Fields)) =:= K) of
            true -> al_car(Fields);
            false -> xa_gtrec_field(al_cdr(Fields), K)
        end
    end.

%% Fields with the entry of key `k` replaced (or inserted) by `(k req tp)`.
xa_gtrec_field_put(Fields, K, Req, Tp, Pre) ->
    case (Fields =:= nil orelse Fields =:= []) of
        true -> xa_rev_prepend(Pre, [[K, Req, Tp]]);
        false -> case (al_car(al_car(Fields)) =:= K) of
            true -> xa_rev_prepend(Pre, al_cons([K, Req, Tp], al_cdr(Fields)));
            false -> case al_truthy(xa_rec_str_lt(K, al_car(al_car(Fields)))) of
                true -> xa_rev_prepend(Pre, al_cons([K, Req, Tp], Fields));
                false -> xa_gtrec_field_put(al_cdr(Fields), K, Req, Tp, al_cons(al_car(Fields), Pre))
            end
        end
    end.

%% Fields without key `k`.
xa_gtrec_field_del(Fields, K, Acc) ->
    case (Fields =:= nil orelse Fields =:= []) of
        true -> lists:reverse(Acc);
        false -> case (al_car(al_car(Fields)) =:= K) of
            true -> xa_rev_prepend(Acc, al_cdr(Fields));
            false -> xa_gtrec_field_del(al_cdr(Fields), K, al_cons(al_car(Fields), Acc))
        end
    end.

%% Row term of a raw row variable name: its binding in `tmap` (an instantiated variable at a call site, a skolem in
%% its own body, `xa-gtyp-lr-get`), else a rigid `("tp" r)` when it is a declared type parameter, else nil (anonymous).
xa_gtrec_raw_row(Rv, Tmap, St0) ->
    case (Rv =:= nil orelse Rv =:= []) of
        true -> nil;
        false ->
            Hit = xa_gtyp_lr_get(Rv, Tmap),
            case (not (Hit =:= nil orelse Hit =:= [])) of
                true -> al_cdr(Hit);
                false -> case al_truthy(xa_sb_has_p(Rv, xa_sb_get_val(" ?all_tparams", St0))) of
                    true -> ["tp", Rv];
                    false -> nil
                end
            end
    end.

%% Starts evaluating a raw record annotation: parses it, then evaluates each field type through the raw
%% evaluator's frame kind 11 (`xa-gtrec-raw-cont`), building `("g" " rec:<shape>" ...)` in rigid mode.
xa_gtrec_raw_start(Rawt, Tmap, St0, Kstk) ->
    Pr = xa_rec_parse(Rawt),
    Fields = xa_rec_p_fields(Pr),
    Row = xa_gtrec_raw_row(xa_rec_p_row(Pr), Tmap, St0),
    OpenP = xa_rec_p_open(Pr),
    case (Fields =:= nil orelse Fields =:= []) of
        true -> xa_gtyp_raw_cont(xa_gtrec_mk(nil, OpenP, Row, xa_gtrec_rigid()), Tmap, St0, Kstk);
        false ->
            xa_gtyp_raw_eval(
                al_nth(2, al_car(Fields)),
                Tmap,
                St0,
                al_cons([11, Fields, nil, al_cdr(Fields), OpenP, Row], Kstk)
            )
    end.

%% Frame kind 11 of `xa-gtyp-raw-cont`: records the evaluated type of the current field and either evaluates the
%% next field type or assembles the record term.
xa_gtrec_raw_cont(Val, Tmap, St0, Fr, Rem) ->
    Done = al_cons(Val, al_nth(2, Fr)),
    Todo = al_nth(3, Fr),
    case (Todo =:= nil orelse Todo =:= []) of
        true ->
            xa_gtyp_raw_cont(
                xa_gtrec_mk(
                    xa_gtrec_zip_types(al_nth(1, Fr), lists:reverse(Done), nil),
                    al_nth(4, Fr),
                    al_nth(5, Fr),
                    xa_gtrec_rigid()
                ),
                Tmap,
                St0,
                Rem
            );
        false ->
            xa_gtyp_raw_eval(
                al_nth(2, al_car(Todo)),
                Tmap,
                St0,
                al_cons([11, al_nth(1, Fr), Done, al_cdr(Todo), al_nth(4, Fr), al_nth(5, Fr)], Rem)
            )
    end.

%% Pairs parsed raw fields `(key req rawT)` with their evaluated types.
xa_gtrec_zip_types(Fields, Ts, Acc) ->
    case (Fields =:= nil orelse Fields =:= []) of
        true -> lists:reverse(Acc);
        false ->
            xa_gtrec_zip_types(
                al_cdr(Fields),
                al_cdr(Ts),
                al_cons([al_car(al_car(Fields)), al_nth(1, al_car(Fields)), al_car(Ts)], Acc)
            )
    end.

%% Generic term of a record mono code (`"rec:<canon>"`), for signatures the checker reads from the mono table.
xa_gtrec_from_code(C) ->
    xa_gtyp_raw_eval(xa_rec_code_tree(C), nil, nil, nil).

%% Walks two sorted field lists (actual `as`, expected `es`) into `(ok pairs extra-actual missing-expected)`;
%% `ok` turns nil when an expected required key is only optional in the actual.
xa_gtrec_cmp(As, Es, Ok, Pairs, Extra, Missing) ->
    case ((As =:= nil orelse As =:= []) andalso (Es =:= nil orelse Es =:= [])) of
        true -> [Ok, Pairs, lists:reverse(Extra), lists:reverse(Missing)];
        false -> case ((Es =:= nil orelse Es =:= []) orelse
            ((not (As =:= nil orelse As =:= [])) andalso
                al_truthy(xa_rec_str_lt(al_car(al_car(As)), al_car(al_car(Es)))))) of
            true -> xa_gtrec_cmp(al_cdr(As), Es, Ok, Pairs, al_cons(al_car(As), Extra), Missing);
            false -> case ((As =:= nil orelse As =:= []) orelse
                al_truthy(xa_rec_str_lt(al_car(al_car(Es)), al_car(al_car(As))))) of
                true -> xa_gtrec_cmp(As, al_cdr(Es), Ok, Pairs, Extra, al_cons(al_car(Es), Missing));
                false -> A = al_car(As),
                E = al_car(Es),
                xa_gtrec_cmp(
                    al_cdr(As),
                    al_cdr(Es),
                    case al_truthy(Ok) of
                        true ->
                            case al_null(al_nth(1, E)) of
                                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                _ ->
                                    al_nth(1, A)
                            end;
                        false -> nil
                    end,
                    al_cons(al_cons(al_nth(2, A), al_nth(2, E)), Pairs),
                    Extra,
                    Missing
                )
            end
        end
    end.

%% True when every field of `fs` is optional.
xa_gtrec_all_opt_p(Fs) ->
    case (Fs =:= nil orelse Fs =:= []) of
        true -> true;
        false -> case al_truthy(al_nth(1, al_car(Fs))) of
            true -> nil;
            false -> xa_gtrec_all_opt_p(al_cdr(Fs))
        end
    end.

%% Pushes every `(actual . expected)` pair onto the unifier worklist.
xa_gtrec_push_pairs(Ps, Rem) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> Rem;
        false -> xa_gtrec_push_pairs(al_cdr(Ps), al_cons(al_car(Ps), Rem))
    end.

%% True when unbound row variable `rv` occurs in the actual's field types or row.
xa_gtrec_row_occurs_p(Rv, Fa, Subst) ->
    case (is_list(Rv) andalso Rv =/= []) of
        true ->
            case (al_car(Rv) =:= "uv") of
                true ->
                    xa_gtyp_occurs_p(
                        al_nth(1, Rv),
                        al_cons(case al_null(xa_gtrec_f_row(Fa)) of
                            true -> " rec-nil";
                            false -> xa_gtrec_f_row(Fa)
                        end, xa_gtrec_field_types(xa_gtrec_f_fields(Fa), nil)),
                        Subst
                    );
                false -> nil
            end;
        false -> nil
    end.

%% Record-against-record subtyping (Section 4.3): width rules for closed / open / row-polymorphic expected
%% records, optional-key rules, row binding (a rigid row absorbs no label), then covariant field pairs. An extra
%% actual field owing a negative effect claim is never forgotten: neither an anonymous `&open` tail nor a row
%% variable (whose generic body may widen it to a map) may absorb it, so the tail of every open record owes none.
xa_gtrec_unify_rr(Fa, Fe, Rem, Subst, N) ->
    C = xa_gtrec_cmp(xa_gtrec_f_fields(Fa), xa_gtrec_f_fields(Fe), true, nil, nil, nil),
    Extra = al_nth(2, C),
    Missing = al_nth(3, C),
    AOpen = xa_gtrec_f_open(Fa),
    Erow = xa_gtrec_f_row(Fe),
    Arow = xa_gtrec_f_row(Fa),
    case al_null(al_nth(0, C)) of
        true -> al_cons(nil, Subst);
        false -> case al_null(xa_gtrec_all_opt_p(Missing)) of
            true -> al_cons(nil, Subst);
            false -> case ((not (Missing =:= nil orelse Missing =:= [])) andalso al_truthy(AOpen)) of
                true -> al_cons(nil, Subst);
                false -> case (al_null(xa_gtrec_f_open(Fe)) andalso
                    (al_truthy(AOpen) orelse (not (Extra =:= nil orelse Extra =:= [])))) of
                    true -> al_cons(nil, Subst);
                    false -> case al_truthy(xa_gtrec_neg_claim_p(Extra, Subst)) of
                        true -> al_cons(nil, Subst);
                        false -> case (Erow =:= nil orelse Erow =:= []) of
                            true -> xa_gtyp_unify_loop_n(xa_gtrec_push_pairs(al_nth(1, C), Rem), Subst, N);
                            false -> case (al_car(Erow) =:= "uv") of
                                true -> case al_truthy(xa_gtrec_row_occurs_p(Erow, Fa, Subst)) of
                                    true -> al_cons(nil, Subst);
                                    false ->
                                        xa_gtyp_unify_loop_n(
                                            xa_gtrec_push_pairs(al_nth(1, C), Rem),
                                            xa_avl_put(
                                                xa_gtyp_uv_key(al_nth(1, Erow)),
                                                xa_gtrec_mk(Extra, al_nth(1, Fa), Arow, al_nth(3, Fa)),
                                                Subst
                                            ),
                                            N
                                        )
                                end;
                                false -> case ((Extra =:= nil orelse Extra =:= []) andalso
                                    (not (Arow =:= nil orelse Arow =:= [])) andalso
                                    (xa_gtyp_deref(Arow, Subst) =:= Erow)) of
                                    true -> xa_gtyp_unify_loop_n(xa_gtrec_push_pairs(al_nth(1, C), Rem), Subst, N);
                                    false -> al_cons(nil, Subst)
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% True when some field type of a record makes a NEGATIVE effect claim, which widening to a map would erase.
xa_gtrec_neg_claim_p(Fields, Subst) ->
    case (Fields =:= nil orelse Fields =:= []) of
        true -> nil;
        false -> case al_truthy(xa_gtyp_eff_claim_neg_p(al_nth(2, al_car(Fields)), Subst)) of
            true -> true;
            false -> xa_gtrec_neg_claim_p(al_cdr(Fields), Subst)
        end
    end.

%% Common type of all field types when they are equal, else nil (gradual `any`); the value type a closed record
%% binds an open `(map K V)` value variable to.
xa_gtrec_common_type(Fields, Subst, Acc) ->
    case (Fields =:= nil orelse Fields =:= []) of
        true -> Acc;
        false -> case (Acc =:= none) of
            true -> xa_gtrec_common_type(
                al_cdr(Fields),
                Subst,
                xa_gtyp_resolve_eval(al_nth(2, al_car(Fields)), Subst, nil)
            );
            false -> case (xa_gtyp_resolve_eval(al_nth(2, al_car(Fields)), Subst, nil) =:= Acc) of
                true -> xa_gtrec_common_type(al_cdr(Fields), Subst, Acc);
                false -> nil
            end
        end
    end.

%% Pushes `(field-type . v)` for every field.
xa_gtrec_push_to_one(Fields, V, Rem) ->
    case (Fields =:= nil orelse Fields =:= []) of
        true -> Rem;
        false -> xa_gtrec_push_to_one(al_cdr(Fields), V, al_cons(al_cons(al_nth(2, al_car(Fields)), V), Rem))
    end.

%% True when a type is unknown or an unbound unification variable.
xa_gtrec_open_or_any_p(D) ->
    ((D =:= nil orelse D =:= []) orelse
        ((is_list(D) andalso D =/= []) andalso (al_car(D) =:= "uv"))).

%% Record actual against a non-record expected type: widening to bare `map` (and `any`), to `(map K V)` for closed
%% records (`sym <: K`, fields `<: V`), to `(map any any)` only for open ones, never when a field makes a negative
%% effect claim.
xa_gtrec_unify_rm(T1, T2, Rem, Subst, N) ->
    Fa = xa_gtrec_flat(T1, Subst),
    Fs = xa_gtrec_f_fields(Fa),
    case al_truthy(xa_gtrec_neg_claim_p(Fs, Subst)) of
        true -> al_cons(nil, Subst);
        false -> case (T2 =:= "map") of
            true -> xa_gtyp_unify_loop_n(Rem, Subst, N);
            false -> case ((is_list(T2) andalso T2 =/= []) andalso
                ((al_car(T2) =:= "g") orelse (al_car(T2) =:= "m")) andalso
                (al_nth(1, T2) =:= "map") andalso
                (xa_list_len(al_nth(2, T2)) =:= 2)) of
                true -> Dk = xa_gtyp_deref(al_nth(0, al_nth(2, T2)), Subst),
                Dv = xa_gtyp_deref(al_nth(1, al_nth(2, T2)), Subst),
                case al_truthy(xa_gtrec_f_open(Fa)) of
                    true -> case (al_truthy(xa_gtrec_open_or_any_p(Dk)) andalso al_truthy(xa_gtrec_open_or_any_p(Dv))) of
                        true -> xa_gtyp_unify_loop_n([al_cons(nil, Dk) | al_cons(al_cons(nil, Dv), Rem)], Subst, N);
                        false -> al_cons(nil, Subst)
                    end;
                    false -> case ((is_list(Dv) andalso Dv =/= []) andalso (al_car(Dv) =:= "uv")) of
                        true -> Ct = xa_gtrec_common_type(Fs, Subst, none),
                        xa_gtyp_unify_loop_n(
                            al_cons(al_cons("sym", Dk), Rem),
                            xa_avl_put(
                                xa_gtyp_uv_key(al_nth(1, Dv)),
                                case (Ct =:= none) of
                                    true -> nil;
                                    false -> Ct
                                end,
                                Subst
                            ),
                            N
                        );
                        false -> xa_gtyp_unify_loop_n(al_cons(al_cons("sym", Dk), xa_gtrec_push_to_one(Fs, Dv, Rem)), Subst, N)
                    end
                end;
                false -> al_cons(nil, Subst)
            end
        end
    end.

%% True for an empty inferred map builder `("m" "map" (uv uv))` (a fresh `(make-map)`), which is exactly the
%% closed empty record.
xa_gtrec_empty_builder_p(T1, Subst) ->
    case (is_list(T1) andalso T1 =/= []) of
        true ->
            case (al_car(T1) =:= "m") of
                true ->
                    case (al_nth(1, T1) =:= "map") of
                        true ->
                            case (xa_list_len(al_nth(2, T1)) =:= 2) of
                                true ->
                                    case al_truthy(xa_gtrec_open_or_any_p(xa_gtyp_deref(al_nth(0, al_nth(2, T1)), Subst))) of
                                        true ->
                                            xa_gtrec_open_or_any_p(xa_gtyp_deref(al_nth(1, al_nth(2, T1)), Subst));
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

%% Non-record actual against an expected record nested inside a type: an empty builder is the closed empty record;
%% anything else (a bare or typed map) proves no key and is rejected. A bare `map` is accepted only at a top-level
%% guarded boundary (`xa-gtrec-map-boundary-p`, from `xa-gtyp-unify-one`).
xa_gtrec_unify_mr(T1, T2, Rem, Subst, N) ->
    case al_truthy(xa_gtrec_empty_builder_p(T1, Subst)) of
        true -> xa_gtrec_unify_rr([nil, nil, nil, " rec-lit"], xa_gtrec_flat(T2, Subst), Rem, Subst, N);
        false -> al_cons(nil, Subst)
    end.

%% Entry of `xa-gtyp-unify-loop-n` when either side is a record (`t1` actual, `t2` expected, both dereferenced).
xa_gtrec_unify(T1, T2, Rem, Subst, N) ->
    case (al_truthy(xa_gtrec_term_p(T1)) andalso al_truthy(xa_gtrec_term_p(T2))) of
        true -> xa_gtrec_unify_rr(xa_gtrec_flat(T1, Subst), xa_gtrec_flat(T2, Subst), Rem, Subst, N);
        false -> case al_truthy(xa_gtrec_term_p(T1)) of
            true -> xa_gtrec_unify_rm(T1, T2, Rem, Subst, N);
            false -> xa_gtrec_unify_mr(T1, T2, Rem, Subst, N)
        end
    end.

%% Key-paired children of two record terms for the any-against-claim walk (`xa-gtyp-any-claim-push`): records of
%% different shapes pair field types by key, never by position, and share their row slots.
xa_gtrec_claim_pairs(A, B, Rem) ->
    Va = xa_gtrec_view(A),
    Vb = xa_gtrec_view(B),
    C = xa_gtrec_cmp(al_nth(0, Va), al_nth(0, Vb), true, nil, nil, nil),
    Rows = case ((not al_null(al_nth(2, Va))) andalso (not al_null(al_nth(2, Vb)))) of
        true -> al_cons(al_cons(al_nth(2, Va), al_nth(2, Vb)), Rem);
        false -> Rem
    end,
    xa_gtrec_push_pairs(al_nth(1, C), Rows).

%% Invariant (`(pid ...)`) equality of two records: same keys, requiredness and openness, identical row, field
%% types compared pairwise; returns the extended worklist or `'fail`. The mode leaf is ignored, so a literal record
%% meets the same declared record.
xa_gtrec_inv_eq_push(A, B, Subst, Rem) ->
    Fa = xa_gtrec_flat(A, Subst),
    Fb = xa_gtrec_flat(B, Subst),
    C = xa_gtrec_cmp(xa_gtrec_f_fields(Fa), xa_gtrec_f_fields(Fb), true, nil, nil, nil),
    Ra = xa_gtrec_f_row(Fa),
    Rb = xa_gtrec_f_row(Fb),
    case (al_truthy(al_nth(0, C)) andalso
        al_null(al_nth(2, C)) andalso
        al_null(al_nth(3, C)) andalso
        (xa_gtrec_f_open(Fa) =:= xa_gtrec_f_open(Fb)) andalso
        al_truthy(xa_gtrec_req_eq_p(xa_gtrec_f_fields(Fa), xa_gtrec_f_fields(Fb))) andalso
        ((Ra =:= Rb) orelse
            ((is_list(Ra) andalso Ra =/= []) andalso (al_car(Ra) =:= "uv")) orelse
            ((is_list(Rb) andalso Rb =/= []) andalso (al_car(Rb) =:= "uv")))) of
        true -> xa_gtrec_push_pairs(al_nth(1, C), Rem);
        false -> fail
    end.

%% True when two key-equal sorted field lists agree on requiredness.
xa_gtrec_req_eq_p(As, Bs) ->
    case ((As =:= nil orelse As =:= []) orelse (Bs =:= nil orelse Bs =:= [])) of
        true -> true;
        false -> case (not (al_null(al_nth(1, al_car(As))) =:= al_null(al_nth(1, al_car(Bs))))) of
            true -> nil;
            false -> xa_gtrec_req_eq_p(al_cdr(As), al_cdr(Bs))
        end
    end.

%% Explicit-stack test that a type holds a record somewhere an unchecked value would forge it: a record with a
%% named row (at any depth, even directly at a guarded boundary), or any record nested inside a container (whose
%% shallow guard never checks elements, length-indexed vectors included) or returned by a function type (a `functionp`
%% guard never checks results). `(? record)` at the top keeps the boundary guard and is allowed, and a `(pid M)` holds
%% no message value (its senders are checked), so it is not a container here.
xa_gtrec_cast_bad_loop(Stk, Subst, N) ->
    case ((Stk =:= nil orelse Stk =:= []) orelse (N > 4096)) of
        true -> nil;
        false ->
            T0 = xa_gtyp_deref(al_car(al_car(Stk)), Subst),
            Inside = al_cdr(al_car(Stk)),
            Rem = al_cdr(Stk),
            case al_truthy(xa_gtrec_term_p(T0)) of
                true -> Fv = xa_gtrec_flat(T0, Subst),
                case (al_truthy(Inside) orelse
                    al_truthy(xa_gtrec_row_var_p(al_nth(2, xa_gtrec_view(T0)))) orelse
                    (not al_null(xa_gtrec_f_row(Fv)))) of
                    true -> true;
                    false ->
                        xa_gtrec_cast_bad_loop(
                            xa_gtrec_push_inside(xa_gtrec_field_types(xa_gtrec_f_fields(Fv), nil), nil, Rem),
                            Subst,
                            (N + 1)
                        )
                end;
                false -> case ((is_list(T0) andalso T0 =/= []) andalso (al_car(T0) =:= "?")) of
                    true -> xa_gtrec_cast_bad_loop(al_cons(al_cons(al_nth(1, T0), Inside), Rem), Subst, (N + 1));
                    false -> case ((is_list(T0) andalso T0 =/= []) andalso (al_car(T0) =:= "g") andalso (al_nth(1, T0) =:= "pid")) of
                        true -> xa_gtrec_cast_bad_loop(Rem, Subst, (N + 1));
                        false -> case ((is_list(T0) andalso T0 =/= []) andalso (al_car(T0) =:= "vn")) of
                            true -> xa_gtrec_cast_bad_loop(al_cons(al_cons(al_nth(2, T0), true), Rem), Subst, (N + 1));
                            false -> case ((is_list(T0) andalso T0 =/= []) andalso (al_car(T0) =:= "fn")) of
                                true -> xa_gtrec_cast_bad_loop(al_cons(al_cons(al_nth(2, T0), true), Rem), Subst, (N + 1));
                                false -> case ((is_list(T0) andalso T0 =/= []) andalso
                                    ((al_car(T0) =:= "g") orelse (al_car(T0) =:= "m") orelse (al_car(T0) =:= "h"))) of
                                    true -> xa_gtrec_cast_bad_loop(
                                        xa_gtrec_push_inside(
                                            case (al_car(T0) =:= "h") of
                                                true -> xa_gtyp_het_elems(T0);
                                                false -> al_nth(2, T0)
                                            end,
                                            true,
                                            Rem
                                        ),
                                        Subst,
                                        (N + 1)
                                    );
                                    false -> case ((is_list(T0) andalso T0 =/= []) andalso
                                        ((al_car(T0) =:= "or") orelse (al_car(T0) =:= "values"))) of
                                        true -> xa_gtrec_cast_bad_loop(xa_gtrec_push_inside(al_nth(1, T0), Inside, Rem), Subst, (N + 1));
                                        false -> xa_gtrec_cast_bad_loop(Rem, Subst, (N + 1))
                                    end
                                end
                            end
                        end
                    end
                end
            end
    end.

%% True when a record's row slot holds a row variable term (instantiated or rigid), whatever it is bound to: the
%% cast checks run after an unknown actual already bound open variables to `any`.
xa_gtrec_row_var_p(Row) ->
    ((is_list(Row) andalso Row =/= []) andalso
        ((al_car(Row) =:= "uv") orelse (al_car(Row) =:= "tp"))).

%% Pushes each type of `xs` with the inside-container flag.
xa_gtrec_push_inside(Xs, Inside, Rem) ->
    case al_null((is_list(Xs) andalso Xs =/= [])) of
        true -> Rem;
        false -> xa_gtrec_push_inside(al_cdr(Xs), Inside, al_cons(al_cons(al_car(Xs), Inside), Rem))
    end.

%% True when no unknown value may be cast to `t2` even at a guarded boundary (a named row, or a record nested in
%% a container); joined into `xa-gtyp-eff-cast-bad-p`.
xa_gtrec_cast_bad_p(T2, Subst) ->
    xa_gtrec_cast_bad_loop([[T2]], Subst, 0).

%% True when a declared type holds a record at the top (directly, nullable, or as a union member), the binder
%% positions that reject an implicit cast.
xa_gtrec_top_rec_p(Declt, Subst) ->
    xa_gtrec_top_any_p([Declt], Subst, rec, 0).

%% Explicit-stack test that some member of the types in `stk`, looking through `?` and `or`, is a record (`what`
%% `'rec`) or an unchecked map-like actual (`'unchecked`: unknown, bare `map`, or a typed/inferred map).
xa_gtrec_top_any_p(Stk, Subst, What, N) ->
    case ((Stk =:= nil orelse Stk =:= []) orelse (N > 256)) of
        true -> nil;
        false ->
            D = xa_gtyp_deref(al_car(Stk), Subst),
            case ((What =:= rec) andalso al_truthy(xa_gtrec_term_p(D))) of
                true -> true;
                false -> case ((What =:= unchecked) andalso
                    ((D =:= nil orelse D =:= []) orelse
                        (D =:= "map") orelse
                        ((is_list(D) andalso D =/= []) andalso
                            ((al_car(D) =:= "g") orelse (al_car(D) =:= "m")) andalso
                            (al_nth(1, D) =:= "map")))) of
                    true -> true;
                    false -> case ((is_list(D) andalso D =/= []) andalso (al_car(D) =:= "?")) of
                        true -> xa_gtrec_top_any_p(al_cons(al_nth(1, D), al_cdr(Stk)), Subst, What, (N + 1));
                        false -> case al_truthy(xa_gtyp_or_p(D)) of
                            true -> xa_gtrec_top_any_p(xa_append_fast(al_nth(1, D), al_cdr(Stk)), Subst, What, (N + 1));
                            false -> xa_gtrec_top_any_p(al_cdr(Stk), Subst, What, (N + 1))
                        end
                    end
                end
            end
    end.

%% True when a bare `map` (or `(? map)`) actual meets a record (or `(? record)`) at a top-level guarded boundary
%% (parameter, return or struct field): the runtime predicate checks it, so the gradual cast is allowed there.
xa_gtrec_map_boundary_p(T1, T2, Subst) ->
    D1 = xa_gtyp_deref(T1, Subst),
    D2 = xa_gtyp_deref(T2, Subst),
    case ((D1 =:= "map") orelse
        ((is_list(D1) andalso D1 =/= []) andalso
            (al_car(D1) =:= "?") andalso
            (xa_gtyp_deref(al_nth(1, D1), Subst) =:= "map"))) of
        true ->
            case (al_truthy(xa_gtrec_term_p(D2)) orelse
                ((is_list(D2) andalso D2 =/= []) andalso
                    (al_car(D2) =:= "?") andalso
                    al_truthy(xa_gtrec_term_p(xa_gtyp_deref(al_nth(1, D2), Subst))))) of
                true ->
                    al_null(xa_gtyp_eff_cast_bad_p(D2, Subst));
                false -> nil
            end;
        false -> nil
    end.

%% True for an actual a record binder cannot accept without a runtime guard: unknown, a bare `map`, or a typed or
%% inferred non-record map, also as a nullable or union member.
xa_gtrec_uncheck_actual_p(Cval, Subst) ->
    case al_null(xa_gtyp_deref(Cval, Subst)) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            xa_gtrec_top_any_p([Cval], Subst, unchecked, 0)
    end.

%% Rejects an implicit cast of an unchecked value into a record at an unguarded binder (`let`, `bind`, `setq`):
%% only parameters, returns and struct fields carry the runtime guard a cast needs.
xa_gtrec_chk_binder_cast(Cval, Declt, Subst, What) ->
    case (al_truthy(xa_gtrec_top_rec_p(Declt, Subst)) andalso
        al_truthy(xa_gtrec_uncheck_actual_p(Cval, Subst))) of
        true -> error(("Type error: cannot cast an untyped value into (record ...) at a " ++ (What ++ "; pass it through a typed function parameter")));
        false -> true
    end.

%% Joins the fields of two closed records: union of keys, a key on one side only (or optional on either) optional,
%% field types joined. Returns `(fields . dyn)`.
xa_gtrec_join_closed(As, Bs, Dyn, StrictP, Acc) ->
    case ((As =:= nil orelse As =:= []) andalso (Bs =:= nil orelse Bs =:= [])) of
        true -> al_cons(lists:reverse(Acc), Dyn);
        false -> case ((Bs =:= nil orelse Bs =:= []) orelse
            ((not (As =:= nil orelse As =:= [])) andalso
                al_truthy(xa_rec_str_lt(al_car(al_car(As)), al_car(al_car(Bs)))))) of
            true -> xa_gtrec_join_closed(
                al_cdr(As),
                Bs,
                Dyn,
                StrictP,
                al_cons([al_car(al_car(As)), nil, al_nth(2, al_car(As))], Acc)
            );
            false -> case ((As =:= nil orelse As =:= []) orelse
                al_truthy(xa_rec_str_lt(al_car(al_car(Bs)), al_car(al_car(As))))) of
                true -> xa_gtrec_join_closed(
                    As,
                    al_cdr(Bs),
                    Dyn,
                    StrictP,
                    al_cons([al_car(al_car(Bs)), nil, al_nth(2, al_car(Bs))], Acc)
                );
                false -> Jr = xa_gtyp_join2_strict(al_nth(2, al_car(As)), al_nth(2, al_car(Bs)), Dyn, StrictP),
                xa_gtrec_join_closed(
                    al_cdr(As),
                    al_cdr(Bs),
                    al_cdr(Jr),
                    StrictP,
                    al_cons([
                        al_car(al_car(As)),
                        case (al_truthy(al_nth(1, al_car(As))) andalso al_truthy(al_nth(1, al_car(Bs)))) of
                            true -> true;
                            false -> nil
                        end,
                        al_car(Jr)
                    ], Acc)
                )
            end
        end
    end.

%% Joins the common explicit keys of two records with an open side (keys on one side only drop into the open tail).
xa_gtrec_join_common(As, Bs, Dyn, StrictP, Acc) ->
    case ((As =:= nil orelse As =:= []) orelse (Bs =:= nil orelse Bs =:= [])) of
        true -> al_cons(lists:reverse(Acc), Dyn);
        false -> case al_truthy(xa_rec_str_lt(al_car(al_car(As)), al_car(al_car(Bs)))) of
            true -> xa_gtrec_join_common(al_cdr(As), Bs, Dyn, StrictP, Acc);
            false -> case al_truthy(xa_rec_str_lt(al_car(al_car(Bs)), al_car(al_car(As)))) of
                true -> xa_gtrec_join_common(As, al_cdr(Bs), Dyn, StrictP, Acc);
                false -> Jr = xa_gtyp_join2_strict(al_nth(2, al_car(As)), al_nth(2, al_car(Bs)), Dyn, StrictP),
                xa_gtrec_join_common(
                    al_cdr(As),
                    al_cdr(Bs),
                    al_cdr(Jr),
                    StrictP,
                    al_cons([
                        al_car(al_car(As)),
                        case (al_truthy(al_nth(1, al_car(As))) andalso al_truthy(al_nth(1, al_car(Bs)))) of
                            true -> true;
                            false -> nil
                        end,
                        al_car(Jr)
                    ], Acc)
                )
            end
        end
    end.

%% Join of two records (Section 4.3): closed with closed over the union of keys; with an open side over the common
%% keys, keeping a row only when both rows are the same variable and no key was dropped (a dropped key would let the
%% shared row later claim it at another type). Mode is rigid iff both are rigid. Never fails.
xa_gtrec_join_rr(D1, D2, Dyn, StrictP) ->
    F1 = xa_gtrec_flat(D1, al_car(Dyn)),
    F2 = xa_gtrec_flat(D2, al_car(Dyn)),
    Mode = case (al_truthy(xa_gtrec_f_rigid_p(F1)) andalso al_truthy(xa_gtrec_f_rigid_p(F2))) of
        true -> xa_gtrec_rigid();
        false -> xa_gtrec_lit()
    end,
    case (al_null(xa_gtrec_f_open(F1)) andalso al_null(xa_gtrec_f_open(F2))) of
        true ->
            Jr = xa_gtrec_join_closed(xa_gtrec_f_fields(F1), xa_gtrec_f_fields(F2), Dyn, StrictP, nil),
            al_cons(xa_gtrec_mk(al_car(Jr), nil, nil, Mode), al_cdr(Jr));
        false ->
            Jr_1 = xa_gtrec_join_common(xa_gtrec_f_fields(F1), xa_gtrec_f_fields(F2), Dyn, StrictP, nil),
            R1 = xa_gtrec_f_row(F1),
            Nj = xa_list_len(al_car(Jr_1)),
            Row = case ((not (R1 =:= nil orelse R1 =:= [])) andalso
                (R1 =:= xa_gtrec_f_row(F2)) andalso
                (Nj =:= xa_list_len(xa_gtrec_f_fields(F1))) andalso
                (Nj =:= xa_list_len(xa_gtrec_f_fields(F2)))) of
                true -> R1;
                false -> nil
            end,
            al_cons(xa_gtrec_mk(al_car(Jr_1), true, Row, Mode), al_cdr(Jr_1))
    end.

%% Join of a record with any other type: two records join structurally; a record with a map widens to bare `map`;
%% with a closed union it joins into the union (as does a record whose fields make a negative effect claim, which
%% widening would erase); anything else is gradual `any`, exactly as the map literal a record
%% literal replaces joined before Wave-T15 (so `(if c 'streamed (map ':streamed t))` keeps compiling).
xa_gtrec_join(D1, D2, Dyn, StrictP) ->
    case (al_truthy(xa_gtrec_term_p(D1)) andalso al_truthy(xa_gtrec_term_p(D2))) of
        true -> xa_gtrec_join_rr(D1, D2, Dyn, StrictP);
        false -> case al_truthy(xa_gtrec_neg_claim_p(
            xa_gtrec_f_fields(
                xa_gtrec_flat(
                    case al_truthy(xa_gtrec_term_p(D1)) of
                        true -> D1;
                        false -> D2
                    end,
                    al_car(Dyn)
                )
            ),
            al_car(Dyn)
        )) of
            true -> al_cons(xa_gtyp_mk_or_in([D1, D2], al_car(Dyn)), Dyn);
            false -> case ((D1 =:= "map") orelse (D2 =:= "map")) of
                true -> al_cons("map", Dyn);
                false -> case (((is_list(D1) andalso D1 =/= []) andalso
                        ((al_car(D1) =:= "g") orelse (al_car(D1) =:= "m")) andalso
                        (al_nth(1, D1) =:= "map")) orelse
                    ((is_list(D2) andalso D2 =/= []) andalso
                        ((al_car(D2) =:= "g") orelse (al_car(D2) =:= "m")) andalso
                        (al_nth(1, D2) =:= "map"))) of
                    true -> al_cons("map", Dyn);
                    false -> case (al_truthy(xa_gtyp_or_p(D1)) orelse al_truthy(xa_gtyp_or_p(D2))) of
                        true -> al_cons(xa_gtyp_mk_or_in([D1, D2], al_car(Dyn)), Dyn);
                        false -> al_cons(nil, Dyn)
                    end
                end
            end
        end
    end.

%% Record operation a (builtin-resolved) call name denotes, or nil.
xa_gtrec_op_name(Hn) ->
    case al_truthy(xa_str_in(Hn, "get", "map-get")) of
        true -> "get";
        false -> case al_truthy(xa_str_in(Hn, "get-or", "map-get-or")) of
            true -> "get-or";
            false -> case al_truthy(xa_str_in(Hn, "has", "map-has")) of
                true -> "has";
                false -> case al_truthy(xa_str_in(Hn, "put", "map-put")) of
                    true -> "put";
                    false -> case al_truthy(xa_str_in(Hn, "del", "map-del")) of
                        true -> "del";
                        false -> case al_truthy(xa_str_in(Hn, "len", "map-len")) of
                            true -> "len";
                            false -> case (Hn =:= "map-keys") of
                                true -> "keys";
                                false -> case (Hn =:= "map-merge") of
                                    true -> "merge";
                                    false -> nil
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Arity each record operation takes.
xa_gtrec_op_arity(Op) ->
    case al_truthy(xa_str_in(Op, "get", "has", "del", "merge")) of
        true -> 2;
        false -> case al_truthy(xa_str_in(Op, "get-or", "put")) of
            true -> 3;
            false -> 1
        end
    end.

%% Keyword name a key's type pins (`"sym::host"` -> `":host"`), else nil.
xa_gtrec_key_lit(Kt, Subst) ->
    D = xa_gtyp_deref(Kt, Subst),
    case (al_truthy(xa_sym_lit_p(D)) andalso
        (al_len(xa_sym_lit_name(D)) > 1) andalso
        (al_at(xa_sym_lit_name(D), 0) =:= 58)) of
        true -> xa_sym_lit_name(D);
        false -> nil
    end.

%% True for an empty map literal `(make-map)` / `(map)` (unshadowed spelling), the start of a literal chain.
xa_gtrec_empty_map_expr_p(E) ->
    case (is_list(E) andalso E =/= []) of
        true ->
            case al_null(al_cdr(E)) of
                true ->
                    case is_atom(al_car(E)) of
                        true ->
                            xa_str_in(xa_bi_name(al_str(al_car(E))), "make-map", "map");
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% True when a call is a record operation site: a record operation of the right arity whose map argument is a
%% record, or the first `put` of a keyword-key literal chain. `user-p` marks a user definition of the name.
xa_gtrec_op_site_p(Hn, Argc, ArgsOrig, ArgVals, UserP, Subst) ->
    Op = xa_gtrec_op_name(xa_bi_name(Hn)),
    case (not (Op =:= nil orelse Op =:= [])) of
        true ->
            case (UserP =:= nil orelse UserP =:= []) of
                true ->
                    case (Argc =:= xa_gtrec_op_arity(Op)) of
                        true ->
                            case xa_gtrec_term_p(xa_gtyp_deref(al_car(ArgVals), Subst)) of
                                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                _ ->
                                    case case (Op =:= "merge") of
                                        true ->
                                            xa_gtrec_term_p(xa_gtyp_deref(al_nth(1, ArgVals), Subst));
                                        false -> nil
                                    end of
                                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                        _ ->
                                            case (Op =:= "put") of
                                                true ->
                                                    case (is_list(ArgsOrig) andalso ArgsOrig =/= []) of
                                                        true ->
                                                            case al_truthy(xa_gtrec_empty_map_expr_p(al_car(ArgsOrig))) of
                                                                true ->
                                                                    (not al_null(xa_gtrec_key_lit(al_nth(1, ArgVals), Subst)));
                                                                false -> nil
                                                            end;
                                                        false -> nil
                                                    end;
                                                false -> nil
                                            end
                                    end
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Raises a record diagnostic inside function `fn`.
xa_gtrec_err(State, Msg) ->
    error(("Type error in " ++ (al_at(State, 0) ++ (": " ++ Msg)))).

%% `record has no key :k (declared keys: ...)`.
xa_gtrec_no_key(State, K, Fields) ->
    xa_gtrec_err(
        State,
        ("record has no key " ++ (K ++ (" (declared keys: " ++ (xa_rec_join_keys(xa_rec_field_keys(Fields, nil), "") ++ ")"))))
    ).

%% Value type of a field read: the field type, nullable when the key is optional.
xa_gtrec_read_type(F) ->
    case al_truthy(al_nth(1, F)) of
        true -> al_nth(2, F);
        false -> xa_gtyp_mk_opt(al_nth(2, F))
    end.

%% Join of every field's read type plus `acc` (`'none` when nothing joined yet); returns `(type . dyn)`.
xa_gtrec_join_all(Fields, Acc, Dyn, StrictP) ->
    case (Fields =:= nil orelse Fields =:= []) of
        true -> al_cons(case (Acc =:= none) of
    true -> "nil";
    false -> Acc
end, Dyn);
        false -> case (Acc =:= none) of
            true -> xa_gtrec_join_all(al_cdr(Fields), al_nth(2, al_car(Fields)), Dyn, StrictP);
            false -> Jr = xa_gtyp_join2_strict(Acc, al_nth(2, al_car(Fields)), Dyn, StrictP),
            xa_gtrec_join_all(al_cdr(Fields), al_car(Jr), al_cdr(Jr), StrictP)
        end
    end.

%% Keyword names of a closed union of keyword singletons (`(or ':a ':b)`), else nil.
xa_gtrec_key_union(Kt, Subst) ->
    D = xa_gtyp_deref(Kt, Subst),
    Ms = xa_sym_members_gen(D),
    case (al_truthy(xa_gtyp_or_p(D)) andalso (is_list(Ms) andalso Ms =/= [])) of
        true -> xa_gtrec_lit_names(Ms, nil);
        false -> nil
    end.

%% Names of singleton members.
xa_gtrec_lit_names(Ms, Acc) ->
    case (Ms =:= nil orelse Ms =:= []) of
        true -> lists:reverse(Acc);
        false -> xa_gtrec_lit_names(al_cdr(Ms), al_cons(xa_sym_lit_name(al_car(Ms)), Acc))
    end.

%% `get` over a union of keys: the join of the named fields' read types; an undeclared member is an error on a
%% rigid record and contributes `nil` on a literal one.
xa_gtrec_get_union(Ks, Fv, Acc, State, Dyn) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true ->
            al_cons(case (Acc =:= none) of
    true -> "nil";
    false -> Acc
end, Dyn);
        false ->
            F = xa_gtrec_field(xa_gtrec_f_fields(Fv), al_car(Ks)),
            Tp = case (not (F =:= nil orelse F =:= [])) of
                true -> xa_gtrec_read_type(F);
                false -> case al_truthy(xa_gtrec_f_rigid_p(Fv)) of
                    true -> xa_gtrec_no_key(State, al_car(Ks), xa_gtrec_f_fields(Fv));
                    false -> "nil"
                end
            end,
            Jr = case (Acc =:= none) of
                true -> al_cons(Tp, Dyn);
                false -> xa_gtyp_join2_strict(Acc, Tp, Dyn, true)
            end,
            xa_gtrec_get_union(al_cdr(Ks), Fv, al_car(Jr), State, al_cdr(Jr))
    end.

%% Types `(get r k)` (Section 4.4).
xa_gtrec_op_get(Fv, Kt, State, Dyn) ->
    K = xa_gtrec_key_lit(Kt, al_car(Dyn)),
    Ks = case (K =:= nil orelse K =:= []) of
        true -> xa_gtrec_key_union(Kt, al_car(Dyn));
        false -> nil
    end,
    Fs = xa_gtrec_f_fields(Fv),
    case (not (K =:= nil orelse K =:= [])) of
        true -> F = xa_gtrec_field(Fs, K),
        case (not (F =:= nil orelse F =:= [])) of
            true -> al_cons(xa_gtrec_read_type(F), Dyn);
            false -> case al_truthy(xa_gtrec_f_rigid_p(Fv)) of
                true -> xa_gtrec_no_key(State, K, Fs);
                false -> al_cons("nil", Dyn)
            end
        end;
        false -> case (not (Ks =:= nil orelse Ks =:= [])) of
            true -> xa_gtrec_get_union(Ks, Fv, none, State, Dyn);
            false -> case (al_truthy(xa_gtrec_f_open(Fv)) andalso al_truthy(al_at(State, 10))) of
                true -> xa_gtrec_err(State, "dynamic-key read of an open record is any, rejected under --strict-types");
                false -> case al_truthy(xa_gtrec_f_open(Fv)) of
                    true -> al_cons(nil, Dyn);
                    false -> Jr = xa_gtrec_join_all(Fs, none, Dyn, al_at(State, 10)),
                    al_cons(xa_gtyp_mk_opt(al_car(Jr)), al_cdr(Jr))
                end
            end
        end
    end.

%% Checks that a value of type `vt` fits field type `ft`, returning the updated dyn or nil. `put` and `get-or` carry
%% no runtime guard, so an unchecked value never fits a record-typed field, and an unknown one never fits a type
%% making an effect claim, a named row or a record inside a container (`xa-gtyp-eff-cast-bad-p`).
xa_gtrec_fits(Vt, Ft, Dyn) ->
    D = xa_gtyp_deref(Vt, al_car(Dyn)),
    case (D =:= "__err__") of
        true -> Dyn;
        false -> case (al_truthy(xa_gtrec_top_rec_p(Ft, al_car(Dyn))) andalso
            al_truthy(xa_gtrec_uncheck_actual_p(Vt, al_car(Dyn)))) of
            true -> nil;
            false -> case (D =:= nil orelse D =:= []) of
                true -> case al_truthy(xa_gtyp_eff_cast_bad_p(Ft, al_car(Dyn))) of
                    true -> nil;
                    false -> Dyn
                end;
                false -> Ur = xa_gtyp_compat_one(Vt, Ft, Dyn),
                case al_truthy(al_car(Ur)) of
                    true -> al_cdr(Ur);
                    false -> nil
                end
            end
        end
    end.

%% Types `(get-or r k d)` (Section 4.4): presence-based, the default must fit the field's type on a declared record;
%% on an inferred literal record (pre-Wave-T15 map code such as a `'not-found` sentinel) the two types join.
xa_gtrec_op_get_or(Fv, Kt, Dt, State, Dyn) ->
    K = xa_gtrec_key_lit(Kt, al_car(Dyn)),
    Fs = xa_gtrec_f_fields(Fv),
    Dd = xa_gtyp_deref(Dt, al_car(Dyn)),
    Sp = al_at(State, 10),
    case ((K =:= nil orelse K =:= []) andalso al_truthy(xa_gtrec_f_open(Fv)) andalso al_truthy(Sp)) of
        true -> xa_gtrec_err(State, "dynamic-key read of an open record is any, rejected under --strict-types");
        false -> case (K =:= nil orelse K =:= []) of
            true -> case al_truthy(xa_gtrec_f_open(Fv)) of
                true -> al_cons(nil, Dyn);
                false -> xa_gtrec_join_all(Fs, Dt, Dyn, Sp)
            end;
            false -> case al_null(xa_gtrec_field(Fs, K)) of
                true -> case al_truthy(xa_gtrec_f_rigid_p(Fv)) of
                    true -> xa_gtrec_no_key(State, K, Fs);
                    false -> al_cons(Dt, Dyn)
                end;
                false -> F = xa_gtrec_field(Fs, K),
                Ft = al_nth(2, F),
                Fit = case (Dd =:= "nil") of
                    true -> Dyn;
                    false -> xa_gtrec_fits(Dt, Ft, Dyn)
                end,
                case (al_null(al_nth(1, F)) andalso al_truthy(xa_gtyp_ja_wash_p(Dt, Ft, al_car(Dyn)))) of
                    true -> xa_gtyp_join2_strict(xa_gtrec_read_type(F), Dt, Dyn, Sp);
                    false -> case ((Fit =:= nil orelse Fit =:= []) andalso
                        al_null(xa_gtrec_f_rigid_p(Fv)) andalso
                        al_null(xa_gtyp_eff_cast_bad_p(Ft, al_car(Dyn)))) of
                        true -> xa_gtyp_join2_strict(xa_gtrec_read_type(F), Dt, Dyn, Sp);
                        false -> case (Fit =:= nil orelse Fit =:= []) of
                            true -> xa_gtrec_err(
                                State,
                                ("default for record key " ++ (K ++ (" expects " ++ (xa_gtyp_fmt_eval(Ft, al_car(Dyn), nil) ++ (", got " ++ xa_gtyp_fmt_eval(Dt, al_car(Dyn), nil))))))
                            );
                            false -> case ((Dd =:= "nil") andalso al_null(al_nth(1, F))) of
                                true -> al_cons(xa_gtyp_mk_opt(Ft), Fit);
                                false -> al_cons(Ft, Fit)
                            end
                        end
                    end
                end
            end
        end
    end.

%% `record key :k expects T, got V`.
xa_gtrec_bad_val(State, K, Ft, Vt, Subst) ->
    xa_gtrec_err(
        State,
        ("record key " ++ (K ++ (" expects " ++ (xa_gtyp_fmt_eval(Ft, Subst, nil) ++ (", got " ++ xa_gtyp_fmt_eval(Vt, Subst, nil))))))
    ).

%% Checks `put` of value type `vt` into every named key of a rigid record (a literal or a union key).
xa_gtrec_put_rigid_keys(Ks, Fv, Vt, State, Dyn) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Dyn;
        false ->
            F = xa_gtrec_field(xa_gtrec_f_fields(Fv), al_car(Ks)),
            case (F =:= nil orelse F =:= []) of
                true -> xa_gtrec_no_key(State, al_car(Ks), xa_gtrec_f_fields(Fv));
                false ->
                    D1 = xa_gtrec_fits(Vt, al_nth(2, F), Dyn),
                    case (D1 =:= nil orelse D1 =:= []) of
                        true -> xa_gtrec_bad_val(State, al_car(Ks), al_nth(2, F), Vt, al_car(Dyn));
                        false -> xa_gtrec_put_rigid_keys(al_cdr(Ks), Fv, Vt, State, D1)
                    end
            end
    end.

%% Map type a literal record widens to once a non-literal key is written: `(map (K join sym) (V join fields))`.
xa_gtrec_widen_map(Fs, Kt, Vt, Dyn, StrictP) ->
    case al_truthy(xa_gtrec_neg_claim_p(Fs, al_car(Dyn))) of
        true -> error("Type error: a record whose fields make a negative effect claim cannot widen to a map");
        false ->
            Jk = xa_gtyp_join2_strict(Kt, "sym", Dyn, StrictP),
            Jv = case (Vt =:= none) of
                true -> xa_gtrec_join_all(Fs, none, al_cdr(Jk), StrictP);
                false -> xa_gtrec_join_all(Fs, Vt, al_cdr(Jk), StrictP)
            end,
            al_cons(["g", "map", [al_car(Jk), al_car(Jv)]], al_cdr(Jv))
    end.

%% Types `(put r k v)` (Section 4.4): rigid records keep their type and check the value; literal records grow or
%% replace the field; a non-literal key widens a literal record to a map.
xa_gtrec_op_put(T0, Fv, Kt, Vt, State, Dyn) ->
    K = xa_gtrec_key_lit(Kt, al_car(Dyn)),
    Ks = case (K =:= nil orelse K =:= []) of
        true -> xa_gtrec_key_union(Kt, al_car(Dyn));
        false -> [K]
    end,
    Pv = xa_gtyp_primary_type(Vt, al_car(Dyn)),
    case al_truthy(xa_gtrec_f_rigid_p(Fv)) of
        true -> case (Ks =:= nil orelse Ks =:= []) of
            true ->
                xa_gtrec_err(
                    State,
                    ("put on a record needs a declared key, got " ++ xa_gtyp_fmt_eval(Kt, al_car(Dyn), nil))
                );
            false -> al_cons(xa_gtyp_resolve_eval(T0, al_car(Dyn), nil), xa_gtrec_put_rigid_keys(Ks, Fv, Pv, State, Dyn))
        end;
        false -> case (not (K =:= nil orelse K =:= [])) of
            true -> al_cons(xa_gtrec_mk(
    xa_gtrec_field_put(xa_gtrec_f_fields(Fv), K, true, Pv, nil),
    al_nth(1, Fv),
    al_nth(2, Fv),
    al_nth(3, Fv)
), Dyn);
            false -> xa_gtrec_widen_map(xa_gtrec_f_fields(Fv), Kt, Pv, Dyn, al_at(State, 10))
        end
    end.

%% Types `(del r k)` (Section 4.4): a rigid record may drop only an optional declared key; a literal record removes
%% the field functionally.
xa_gtrec_op_del(T0, Fv, Kt, State, Dyn) ->
    K = xa_gtrec_key_lit(Kt, al_car(Dyn)),
    Fs = xa_gtrec_f_fields(Fv),
    F = case (K =:= nil orelse K =:= []) of
        true -> nil;
        false -> xa_gtrec_field(Fs, K)
    end,
    case ((K =:= nil orelse K =:= []) andalso al_truthy(xa_gtrec_f_rigid_p(Fv))) of
        true -> xa_gtrec_err(
            State,
            ("del on a record needs a declared key, got " ++ xa_gtyp_fmt_eval(Kt, al_car(Dyn), nil))
        );
        false -> case (K =:= nil orelse K =:= []) of
            true -> xa_gtrec_widen_map(Fs, Kt, none, Dyn, al_at(State, 10));
            false -> case ((F =:= nil orelse F =:= []) andalso al_truthy(xa_gtrec_f_rigid_p(Fv))) of
                true -> xa_gtrec_no_key(State, K, Fs);
                false -> case (F =:= nil orelse F =:= []) of
                    true -> al_cons(T0, Dyn);
                    false -> case (al_truthy(xa_gtrec_f_rigid_p(Fv)) andalso (al_nth(1, F) =:= has)) of
                        true -> al_cons(xa_gtrec_mk(
    xa_gtrec_field_put(Fs, K, nil, al_nth(2, F), nil),
    al_nth(1, Fv),
    al_nth(2, Fv),
    al_nth(3, Fv)
), Dyn);
                        false -> case al_truthy(xa_gtrec_f_rigid_p(Fv)) of
                            true -> case al_truthy(al_nth(1, F)) of
                                true -> xa_gtrec_err(State, ("cannot delete required record key " ++ K));
                                false -> al_cons(xa_gtyp_resolve_eval(T0, al_car(Dyn), nil), Dyn)
                            end;
                            false -> al_cons(xa_gtrec_mk(xa_gtrec_field_del(Fs, K, nil), al_nth(1, Fv), al_nth(2, Fv), al_nth(3, Fv)), Dyn)
                        end
                    end
                end
            end
        end
    end.

%% Singleton key types of a field list.
xa_gtrec_key_types(Fields, Acc) ->
    case (Fields =:= nil orelse Fields =:= []) of
        true -> lists:reverse(Acc);
        false -> xa_gtrec_key_types(al_cdr(Fields), al_cons(xa_sym_mk(al_car(al_car(Fields))), Acc))
    end.

%% Types `(map-keys r)`: a closed record lists the closed union of its keys (marked inferred for a literal record,
%% so the Wave-T12 open-dispatch rule applies under a catch-all); an open record lists `any`.
xa_gtrec_op_keys(Fv, Dyn) ->
    case al_truthy(xa_gtrec_f_open(Fv)) of
        true -> al_cons(["g", "list", [nil]], Dyn);
        false -> case al_null(xa_gtrec_f_fields(Fv)) of
            true -> al_cons("nil", Dyn);
            false -> al_cons([
    "g",
    "list",
    [
        xa_gtyp_mk_or_k(
            xa_gtrec_key_types(xa_gtrec_f_fields(Fv), nil),
            case al_truthy(xa_gtrec_f_rigid_p(Fv)) of
                true -> nil;
                false -> inf
            end
        )
    ]
], Dyn)
        end
    end.

%% Merges two closed records' fields (Section 4.4): a key in one side keeps that side's field; in both with a
%% required right field takes the right field; with an optional right field joins both value types and is
%% required iff it is required in either input.
xa_gtrec_merge_closed(As, Bs, Dyn, Acc) ->
    case ((As =:= nil orelse As =:= []) andalso (Bs =:= nil orelse Bs =:= [])) of
        true -> al_cons(lists:reverse(Acc), Dyn);
        false -> case ((Bs =:= nil orelse Bs =:= []) orelse
            ((not (As =:= nil orelse As =:= [])) andalso
                al_truthy(xa_rec_str_lt(al_car(al_car(As)), al_car(al_car(Bs)))))) of
            true -> xa_gtrec_merge_closed(al_cdr(As), Bs, Dyn, al_cons(al_car(As), Acc));
            false -> case ((As =:= nil orelse As =:= []) orelse
                al_truthy(xa_rec_str_lt(al_car(al_car(Bs)), al_car(al_car(As))))) of
                true -> xa_gtrec_merge_closed(As, al_cdr(Bs), Dyn, al_cons(al_car(Bs), Acc));
                false -> case al_truthy(al_nth(1, al_car(Bs))) of
                    true -> xa_gtrec_merge_closed(al_cdr(As), al_cdr(Bs), Dyn, al_cons(al_car(Bs), Acc));
                    false -> Jr = xa_gtyp_join2_strict(al_nth(2, al_car(As)), al_nth(2, al_car(Bs)), Dyn, true),
                    xa_gtrec_merge_closed(
                        al_cdr(As),
                        al_cdr(Bs),
                        al_cdr(Jr),
                        al_cons([al_car(al_car(As)), al_nth(1, al_car(As)), al_car(Jr)], Acc)
                    )
                end
            end
        end
    end.

%% Types `(map-merge r1 r2)`: two closed records merge per key; anything else widens to `map`.
xa_gtrec_op_merge(T1, T2, Dyn) ->
    D1 = xa_gtyp_deref(T1, al_car(Dyn)),
    D2 = xa_gtyp_deref(T2, al_car(Dyn)),
    case (al_truthy(xa_gtrec_term_p(D1)) andalso
        al_truthy(xa_gtrec_term_p(D2)) andalso
        al_null(xa_gtrec_f_open(xa_gtrec_flat(D1, al_car(Dyn)))) andalso
        al_null(xa_gtrec_f_open(xa_gtrec_flat(D2, al_car(Dyn))))) of
        true ->
            F1 = xa_gtrec_flat(D1, al_car(Dyn)),
            F2 = xa_gtrec_flat(D2, al_car(Dyn)),
            Mr = xa_gtrec_merge_closed(xa_gtrec_f_fields(F1), xa_gtrec_f_fields(F2), Dyn, nil),
            al_cons(xa_gtrec_mk(
    al_car(Mr),
    nil,
    nil,
    case (al_truthy(xa_gtrec_f_rigid_p(F1)) andalso al_truthy(xa_gtrec_f_rigid_p(F2))) of
        true -> xa_gtrec_rigid();
        false -> xa_gtrec_lit()
    end
), al_cdr(Mr));
        false -> xa_gtrec_merge_widen(D1, D2, Dyn)
    end.

%% `map-merge` result that widens to `map`; a record operand whose fields make a negative effect claim refuses.
xa_gtrec_merge_widen(D1, D2, Dyn) ->
    case ((al_truthy(xa_gtrec_term_p(D1)) andalso
            al_truthy(xa_gtrec_neg_claim_p(xa_gtrec_f_fields(xa_gtrec_flat(D1, al_car(Dyn))), al_car(Dyn)))) orelse
        (al_truthy(xa_gtrec_term_p(D2)) andalso
            al_truthy(xa_gtrec_neg_claim_p(xa_gtrec_f_fields(xa_gtrec_flat(D2, al_car(Dyn))), al_car(Dyn))))) of
        true -> error("Type error: a record whose fields make a negative effect claim cannot widen to a map");
        false -> al_cons("map", Dyn)
    end.

%% Type a unification variable binds to for actual `t1`: a closed literal record (inferred from `(map ':k v ...)`)
%% widens to `(map sym V)` like the map literal it replaces, so generic code over keyword maps (`(pick (map ':a 1)
%% (map ':b 2))`, a fold accumulator) keeps typing as before Wave-T15; declared records and negative claims stay.
xa_gtrec_bind_widen(T1, Subst) ->
    case al_null(xa_gtrec_term_p(T1)) of
        true -> T1;
        false ->
            Fv = xa_gtrec_flat(T1, Subst),
            case (al_truthy(xa_gtrec_f_rigid_p(Fv)) orelse
                al_truthy(xa_gtrec_f_open(Fv)) orelse
                al_truthy(xa_gtrec_neg_claim_p(xa_gtrec_f_fields(Fv), Subst))) of
                true -> T1;
                false ->
                    Ct = xa_gtrec_common_type(xa_gtrec_f_fields(Fv), Subst, none),
                    [
                        "g",
                        "map",
                        [
                            "sym",
                            case (Ct =:= none) of
                                true -> nil;
                                false -> Ct
                            end
                        ]
                    ]
            end
    end.

%% Types a record operation site (`xa-gtrec-op-site-p`); returns `(type . dyn)`. The first `put` of a literal
%% chain `(map ':k v ...)` starts a closed literal record.
xa_gtrec_op(Hn, ArgsOrig, ArgVals, State, Dyn) ->
    Op = xa_gtrec_op_name(xa_bi_name(Hn)),
    T0 = xa_gtyp_deref(al_car(ArgVals), al_car(Dyn)),
    case (Op =:= "merge") of
        true -> xa_gtrec_op_merge(al_nth(0, ArgVals), al_nth(1, ArgVals), Dyn);
        false -> case ((Op =:= "put") andalso al_null(xa_gtrec_term_p(T0))) of
            true -> al_cons(xa_gtrec_mk(
    [
        [
            xa_gtrec_key_lit(al_nth(1, ArgVals), al_car(Dyn)),
            true,
            xa_gtyp_primary_type(al_nth(2, ArgVals), al_car(Dyn))
        ]
    ],
    nil,
    nil,
    xa_gtrec_lit()
), Dyn);
            false -> Fv = xa_gtrec_flat(T0, al_car(Dyn)),
            case (Op =:= "get") of
                true -> xa_gtrec_op_get(Fv, al_nth(1, ArgVals), State, Dyn);
                false -> case (Op =:= "get-or") of
                    true -> xa_gtrec_op_get_or(Fv, al_nth(1, ArgVals), al_nth(2, ArgVals), State, Dyn);
                    false -> case (Op =:= "has") of
                        true -> al_cons("bool", Dyn);
                        false -> case (Op =:= "put") of
                            true -> xa_gtrec_op_put(T0, Fv, al_nth(1, ArgVals), al_nth(2, ArgVals), State, Dyn);
                            false -> case (Op =:= "del") of
                                true -> xa_gtrec_op_del(T0, Fv, al_nth(1, ArgVals), State, Dyn);
                                false -> case (Op =:= "len") of
                                    true -> al_cons("i64", Dyn);
                                    false -> xa_gtrec_op_keys(Fv, Dyn)
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% `has` narrowing (Section 4.4.1): in the true branch of `(has r ':k)` on a local record `r`, an optional `:k`
%% becomes required (tagged `'has`, so `del` may still drop it). Returns the narrowed type, or nil when nothing narrows.
xa_gtrec_narrow_has(Cur, K, Subst) ->
    D = xa_gtyp_deref(Cur, Subst),
    case al_null(xa_gtrec_term_p(D)) of
        true -> nil;
        false ->
            Fv = xa_gtrec_flat(D, Subst),
            F = xa_gtrec_field(xa_gtrec_f_fields(Fv), K),
            case ((F =:= nil orelse F =:= []) orelse al_truthy(al_nth(1, F))) of
                true -> nil;
                false ->
                    xa_gtrec_mk(
                        xa_gtrec_field_put(xa_gtrec_f_fields(Fv), K, has, al_nth(2, F), nil),
                        al_nth(1, Fv),
                        al_nth(2, Fv),
                        al_nth(3, Fv)
                    )
            end
    end.

%% Formats the fields of a record for diagnostics (`(:host str) (:timeout :opt i64)`).
xa_gtrec_fmt_fields(Fields, Subst, Acc) ->
    case (Fields =:= nil orelse Fields =:= []) of
        true -> Acc;
        false ->
            F = al_car(Fields),
            S = ("(" ++ (al_car(F) ++ (case al_truthy(al_nth(1, F)) of
    true -> " ";
    false -> " :opt "
end ++ (xa_gtyp_fmt_eval(al_nth(2, F), Subst, nil) ++ ")")))),
            xa_gtrec_fmt_fields(
                al_cdr(Fields),
                Subst,
                case (Acc =:= "") of
                    true -> S;
                    false -> (Acc ++ (" " ++ S))
                end
            )
    end.

%% Surface spelling of a record term (`(record (:host str) (:port i64) &open)`).
xa_gtrec_fmt(T0, Subst) ->
    Fv = xa_gtrec_flat(T0, Subst),
    Body = xa_gtrec_fmt_fields(xa_gtrec_f_fields(Fv), Subst, ""),
    Tail = case (not al_null(xa_gtrec_f_row(Fv))) of
        true -> ("&open " ++ xa_gtrec_row_name(xa_gtrec_f_row(Fv)));
        false -> case al_truthy(xa_gtrec_f_open(Fv)) of
            true -> "&open";
            false -> ""
        end
    end,
    ("(record" ++ (case (Body =:= "") of
    true -> "";
    false -> (" " ++ Body)
end ++ (case (Tail =:= "") of
    true -> "";
    false -> (" " ++ Tail)
end ++ ")"))).

%% First field type mismatch between paired actual/expected field types, as a `record key :k expects ...` message.
xa_gtrec_why_pairs(As, Es, Subst) ->
    case ((As =:= nil orelse As =:= []) orelse (Es =:= nil orelse Es =:= [])) of
        true -> nil;
        false -> case al_truthy(xa_rec_str_lt(al_car(al_car(As)), al_car(al_car(Es)))) of
            true -> xa_gtrec_why_pairs(al_cdr(As), Es, Subst);
            false -> case al_truthy(xa_rec_str_lt(al_car(al_car(Es)), al_car(al_car(As)))) of
                true -> xa_gtrec_why_pairs(As, al_cdr(Es), Subst);
                false -> case al_null(al_car(xa_gtyp_unify_loop([al_cons(al_nth(2, al_car(As)), al_nth(2, al_car(Es)))], Subst))) of
                    true -> case xa_gtrec_why(al_nth(2, al_car(As)), al_nth(2, al_car(Es)), Subst) of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            ("record key " ++ (al_car(al_car(Es)) ++ (" expects " ++ (xa_gtyp_fmt_eval(al_nth(2, al_car(Es)), Subst, nil) ++ (", got " ++ xa_gtyp_fmt_eval(al_nth(2, al_car(As)), Subst, nil))))))
                    end;
                    false -> xa_gtrec_why_pairs(al_cdr(As), al_cdr(Es), Subst)
                end
            end
        end
    end.

%% First required expected field missing from the actual, or an optional one an open actual cannot rule out.
xa_gtrec_why_missing(Missing, AOpen) ->
    case (Missing =:= nil orelse Missing =:= []) of
        true -> nil;
        false -> case al_truthy(al_nth(1, al_car(Missing))) of
            true -> ("record is missing required key " ++ al_car(al_car(Missing)));
            false -> case al_truthy(AOpen) of
                true -> ("open record may hold key " ++ (al_car(al_car(Missing)) ++ " at another type"));
                false -> xa_gtrec_why_missing(al_cdr(Missing), AOpen)
            end
        end
    end.

%% First expected required key that is only optional in the actual.
xa_gtrec_why_optreq(As, Es) ->
    case ((As =:= nil orelse As =:= []) orelse (Es =:= nil orelse Es =:= [])) of
        true -> nil;
        false -> case al_truthy(xa_rec_str_lt(al_car(al_car(As)), al_car(al_car(Es)))) of
            true -> xa_gtrec_why_optreq(al_cdr(As), Es);
            false -> case al_truthy(xa_rec_str_lt(al_car(al_car(Es)), al_car(al_car(As)))) of
                true -> xa_gtrec_why_optreq(As, al_cdr(Es));
                false -> case (al_truthy(al_nth(1, al_car(Es))) andalso al_null(al_nth(1, al_car(As)))) of
                    true -> ("optional record key " ++ (al_car(al_car(As)) ++ (" cannot satisfy required key " ++ al_car(al_car(Es)))));
                    false -> xa_gtrec_why_optreq(al_cdr(As), al_cdr(Es))
                end
            end
        end
    end.

%% Explanation of why actual record `fa` does not fit expected record `fe`, or nil.
xa_gtrec_why_rr(Fa, Fe, Subst) ->
    C = xa_gtrec_cmp(xa_gtrec_f_fields(Fa), xa_gtrec_f_fields(Fe), true, nil, nil, nil),
    AOpen = xa_gtrec_f_open(Fa),
    case xa_gtrec_why_optreq(xa_gtrec_f_fields(Fa), xa_gtrec_f_fields(Fe)) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case xa_gtrec_why_missing(al_nth(3, C), AOpen) of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    case case (al_null(xa_gtrec_f_open(Fe)) andalso al_pairp(al_nth(2, C))) of
                        true -> ("closed record does not accept key " ++ al_car(al_car(al_nth(2, C))));
                        false -> nil
                    end of
                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                        _ ->
                            case case (al_null(xa_gtrec_f_open(Fe)) andalso al_truthy(AOpen)) of
                                true -> ("open record " ++ (xa_gtrec_fmt(xa_gtrec_of_flat(Fa), Subst) ++ " does not fit a closed record"));
                                false -> nil
                            end of
                                AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                _ ->
                                    case case (al_pairp(xa_gtrec_f_row(Fe)) andalso
                                        (al_car(xa_gtrec_f_row(Fe)) =:= "tp") andalso
                                        al_pairp(al_nth(2, C))) of
                                        true -> ("row " ++ (xa_gtrec_row_name(xa_gtrec_f_row(Fe)) ++ (" is rigid and absorbs no key; got " ++ al_car(al_car(al_nth(2, C))))));
                                        false -> nil
                                    end of
                                        AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5;
                                        _ ->
                                            case xa_gtrec_why_neg_extra(al_nth(2, C), Subst) of
                                                AlOr_6 when AlOr_6 =/= nil, AlOr_6 =/= false -> AlOr_6;
                                                _ ->
                                                    xa_gtrec_why_pairs(xa_gtrec_f_fields(Fa), xa_gtrec_f_fields(Fe), Subst)
                                            end
                                    end
                            end
                    end
            end
    end.

%% First extra actual field owing a negative effect claim, which an open expected record or row would forget.
xa_gtrec_why_neg_extra(Extra, Subst) ->
    case (Extra =:= nil orelse Extra =:= []) of
        true -> nil;
        false -> case al_truthy(xa_gtyp_eff_claim_neg_p(al_nth(2, al_car(Extra)), Subst)) of
            true -> ("record key " ++ (al_car(al_car(Extra)) ++ " carries a negative effect claim and cannot be forgotten by an open record or row"));
            false -> xa_gtrec_why_neg_extra(al_cdr(Extra), Subst)
        end
    end.

%% Explanation of a record-related mismatch between an actual and an expected type (or nil when neither side is a
%% record): missing / extra / optional keys, wrong field types, and maps that prove no record key.
xa_gtrec_why(Ta, Te, Subst) ->
    A = xa_gtyp_deref(Ta, Subst),
    E = xa_gtyp_deref(Te, Subst),
    case ((is_list(E) andalso E =/= []) andalso
        (al_car(E) =:= "?") andalso
        al_truthy(xa_gtrec_term_p(xa_gtyp_deref(al_nth(1, E), Subst)))) of
        true -> xa_gtrec_why(A, al_nth(1, E), Subst);
        false -> case (al_truthy(xa_gtrec_term_p(A)) andalso al_truthy(xa_gtrec_term_p(E))) of
            true -> xa_gtrec_why_rr(xa_gtrec_flat(A, Subst), xa_gtrec_flat(E, Subst), Subst);
            false -> case (al_truthy(xa_gtrec_term_p(E)) andalso
                (is_list(A) andalso A =/= []) andalso
                ((al_car(A) =:= "g") orelse (al_car(A) =:= "m")) andalso
                (al_nth(1, A) =:= "map")) of
                true -> (xa_gtyp_fmt_eval(A, Subst, nil) ++ (" does not prove the keys of " ++ xa_gtrec_fmt(E, Subst)));
                false -> case (al_truthy(xa_gtrec_term_p(A)) andalso
                    al_truthy(xa_gtrec_neg_claim_p(xa_gtrec_f_fields(xa_gtrec_flat(A, Subst)), Subst))) of
                    true -> ("record " ++ (xa_gtrec_fmt(A, Subst) ++ " carries a negative effect claim and cannot widen to a map"));
                    false -> nil
                end
            end
        end
    end.

%% Raises the precise record mismatch message for an actual/expected pair when one applies (prefixed by the
%% checker's usual `Type error in <fn>:`), else returns nil so the caller raises its generic mismatch.
xa_gtrec_raise_why(State, Ta, Te, Subst) ->
    W = xa_gtrec_why(Ta, Te, Subst),
    case (W =:= nil orelse W =:= []) of
        true -> nil;
        false -> xa_gtrec_err(State, W)
    end.

%% Rebinds local `vnm` to its `has`-narrowed record type in `env` (unchanged when nothing narrows).
xa_gtrec_narrow_has_env(Vnm, K, Env, Dyn) ->
    Hit = xa_avl_get(Vnm, al_car(Env)),
    case (Hit =:= nil orelse Hit =:= []) of
        true -> Env;
        false ->
            Nt = xa_gtrec_narrow_has(al_cdr(Hit), K, al_car(Dyn)),
            case (Nt =:= nil orelse Nt =:= []) of
                true -> Env;
                false -> xa_gtyp_env_put(Vnm, Nt, Env)
            end
    end.

%% True when `fs` does not statically rule out a tag-5 PTW packed-vector / strbuf container.
% local
xa_air_ptw_param_facts_ok_p(Fs) ->
    case (Fs =:= nil orelse Fs =:= []) of
        true -> true;
        false ->
            F = al_car(Fs),
            case ((al_str(F) =:= "fix") orelse (al_str(F) =:= "non-ptr")) of
                true -> nil;
                false -> case ((is_list(F) andalso F =/= []) andalso
                    (al_str(al_car(F)) =:= "tag") andalso
                    al_pairp(al_cdr(F)) andalso
                    (not (al_nth(1, F) == 5))) of
                    true -> nil;
                    false -> case ((is_list(F) andalso F =/= []) andalso
                        (al_str(al_car(F)) =:= "kind") andalso
                        al_pairp(al_cdr(F))) of
                        true -> K = al_str(al_nth(1, F)),
                        case ((K =:= "f64-vec") orelse
                            (K =:= "f32-vec") orelse
                            (K =:= "i64-vec") orelse
                            (K =:= "i32-vec") orelse
                            (K =:= "u8-vec") orelse
                            (K =:= "strbuf")) of
                            true -> xa_air_ptw_param_facts_ok_p(al_cdr(Fs));
                            false -> nil
                        end;
                        false -> xa_air_ptw_param_facts_ok_p(al_cdr(Fs))
                    end
                end
            end
    end.

%% Multi-param PTW helpers shared with `xa_comp_rec.aln`.
xa_air_ptw_pick_params(Params, Idx, Limit, Acc) ->
    case ((Params =:= nil orelse Params =:= []) orelse (Limit =< 0)) of
        true -> lists:reverse(Acc);
        false ->
            P = al_car(Params),
            case ((al_str(xa_air_v_param_type(P)) =:= "val") andalso
                al_truthy(xa_air_ptw_param_facts_ok_p(xa_air_v_param_facts(P)))) of
                true ->
                    xa_air_ptw_pick_params(
                        al_cdr(Params),
                        al_wrap((Idx + 1)),
                        al_wrap((Limit - 1)),
                        al_cons(al_cons(Idx, xa_air_v_param_name(P)), Acc)
                    );
                false -> xa_air_ptw_pick_params(al_cdr(Params), al_wrap((Idx + 1)), Limit, Acc)
            end
    end.

xa_air_ptw_seed_est(Plist, Sk, Acc) ->
    case (Plist =:= nil orelse Plist =:= []) of
        true -> Acc;
        false -> xa_air_ptw_seed_est(al_cdr(Plist), Sk, al_put(Acc, al_cdr(al_car(Plist)), Sk))
    end.

% local
xa_air_ptw_local_xfer(Insts, I, N, St) ->
    case (I >= N) of
        true -> St;
        false ->
            Ins = xa_air_v_inst_at(Insts, I),
            Op = xa_air_pwf_op(Ins),
            Args = xa_air_inst_args(Ins),
            Dst = xa_air_pwf_dst(Ins),
            case ((Op =:= "l.copy") orelse (Op =:= "h.refine")) of
                true -> V = case (is_list(Args) andalso Args =/= []) of
                    true -> xa_air_pwf_var(al_car(Args));
                    false -> nil
                end,
                Vk = case (V =:= nil orelse V =:= []) of
                    true -> nil;
                    false -> maps:get(V, St, nil)
                end,
                St1 = case (Dst =:= nil orelse Dst =:= []) of
                    true -> St;
                    false -> case (Vk =:= nil orelse Vk =:= []) of
                        true -> xa_air_pwf_kill(St, Dst);
                        false -> al_put(St, Dst, Vk)
                    end
                end,
                xa_air_ptw_local_xfer(Insts, al_wrap((I + 1)), N, St1);
                false -> case ((Op =:= "call.rt") andalso al_truthy(xa_air_ptw_fbip_rt_p(xa_air_v_callee_name(Args)))) of
                    true -> Fk = xa_air_pwf_rt_kind(xa_air_v_callee_name(Args)),
                    V_1 = case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args))) of
                        true -> xa_air_pwf_var(al_nth(1, Args));
                        false -> nil
                    end,
                    St1_1 = case ((not (V_1 =:= nil orelse V_1 =:= [])) andalso
                        (maps:get(V_1, St, nil) =:= Fk) andalso
                        (not (Dst =:= nil orelse Dst =:= []))) of
                        true -> al_put(St, Dst, Fk);
                        false -> xa_air_ptw_kill_dsts(xa_air_inst_dsts(Ins), St)
                    end,
                    xa_air_ptw_local_xfer(Insts, al_wrap((I + 1)), N, St1_1);
                    false -> xa_air_ptw_local_xfer(Insts, al_wrap((I + 1)), N, xa_air_ptw_kill_dsts(xa_air_inst_dsts(Ins), St))
                end
            end
    end.

% local
xa_air_ptw_local_pass(Rpo, Blocks, Preds, Deadf, Exits, EntrySt, StrictP) ->
    case (Rpo =:= nil orelse Rpo =:= []) of
        true -> Exits;
        false ->
            B = al_car(Rpo),
            case maps:is_key(B, Deadf) of
                true -> xa_air_ptw_local_pass(al_cdr(Rpo), Blocks, Preds, Deadf, Exits, EntrySt, StrictP);
                false ->
                    Blk = al_at(Blocks, B),
                    Es = maps:get(B, Preds, nil),
                    Bps = xa_air_blk_params(Blk),
                    St0 = case ((B =:= 0) andalso (Es =:= nil orelse Es =:= [])) of
                        true -> EntrySt;
                        false -> case (B =:= 0) of
                            true -> al_cdr(xa_air_ptw_join_edges(Es, Exits, Bps, EntrySt, #{}, nil, StrictP, Deadf));
                            false -> Jr = xa_air_ptw_join_edges(Es, Exits, Bps, #{}, #{}, true, StrictP, Deadf),
                            xa_air_ptw_merge_params(maps:keys(al_cdr(Jr)), al_cdr(Jr), xa_air_ptw_kill_params(Bps, al_car(Jr)))
                        end
                    end,
                    Insts = xa_air_blk_insts(Blk),
                    St1 = xa_air_ptw_local_xfer(Insts, 0, xa_air_v_ninsts(Insts), St0),
                    xa_air_ptw_local_pass(al_cdr(Rpo), Blocks, Preds, Deadf, al_put(Exits, B, St1), EntrySt, StrictP)
            end
    end.

% local
xa_air_ptw_local_fp(Rpo, Blocks, Preds, Deadf, Est, Exits, Prev, Rounds) ->
    case (Rounds =< 0) of
        true -> nil;
        false ->
            Nex = xa_air_ptw_local_pass(
                Rpo,
                Blocks,
                Preds,
                Deadf,
                Exits,
                Est,
                (not (Prev =:= nil orelse Prev =:= []))
            ),
            case ((not (Prev =:= nil orelse Prev =:= [])) andalso (Nex =:= Prev)) of
                true -> Nex;
                false -> xa_air_ptw_local_fp(Rpo, Blocks, Preds, Deadf, Est, Nex, Nex, al_wrap((Rounds - 1)))
            end
    end.

xa_air_ptw_local_sites_ok_p(Rpo, Blocks, Preds, Deadf, Sites, Plist, Sk) ->
    Est = xa_air_ptw_seed_est(Plist, Sk, #{}),
    Ex = xa_air_ptw_local_fp(Rpo, Blocks, Preds, Deadf, Est, #{}, nil, 8),
    case (not (Ex =:= nil orelse Ex =:= [])) of
        true ->
            xa_air_ptw_sites_ok_p(Sites, Ex);
        false -> nil
    end.

%% Emit chained `(tag==5, subtag==sub, rt_w1d_vec_writable)` guard blocks for each `(pidx . _)` in `plist`.
xa_air_ptw_wrap_checks(Plist, K, Bid, Wvs, Sub, Fbref, Acc) ->
    case (Plist =:= nil orelse Plist =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Vp = al_nth(al_car(al_car(Plist)), Wvs),
            Ks = case (K =:= 0) of
                true -> "";
                false -> ("_" ++ al_str(K))
            end,
            Nxt = case al_null(al_cdr(Plist)) of
                true -> "ptw_go";
                false -> ("ptw_tg_" ++ al_str(al_wrap((K + 1))))
            end,
            VVb = ("ptw_vb" ++ Ks),
            VT = ("ptw_t" ++ Ks),
            VTc = ("ptw_tc" ++ Ks),
            VH = ("ptw_h" ++ Ks),
            VSt = ("ptw_st" ++ Ks),
            VHc = ("ptw_hc" ++ Ks),
            VOb = ("ptw_ob" ++ Ks),
            VOw = ("ptw_ow" ++ Ks),
            VOc = ("ptw_oc" ++ Ks),
            BTg = xa_air_mk_blk(
                Bid,
                ("ptw_tg" ++ Ks),
                nil,
                xa_air_list_to_vec(
                    [
                        xa_air_mk_inst([[VVb, "i64"]], "l.val.bits", [Vp], nil, nil, nil),
                        xa_air_mk_inst([[VT, "i64"]], "l.and", [[var, VVb], ['imm-i', 7]], nil, nil, nil),
                        xa_air_mk_inst([[VTc, "b1"]], "l.eq", [[var, VT], ['imm-i', 5]], nil, nil, nil)
                    ]
                ),
                xa_air_mk_term("br", [[var, VTc], ['blk-ref', ("ptw_hd" ++ Ks), nil], Fbref], nil, nil),
                nil
            ),
            BHd = xa_air_mk_blk(
                al_wrap((Bid + 1)),
                ("ptw_hd" ++ Ks),
                nil,
                xa_air_list_to_vec(
                    [
                        xa_air_mk_inst([[VH, "i64"]], "l.load", [['imm-type', "i64"], Vp, ['imm-i', -5]], nil, nil, nil),
                        xa_air_mk_inst([[VSt, "i64"]], "l.and", [[var, VH], ['imm-i', 248]], nil, nil, nil),
                        xa_air_mk_inst([[VHc, "b1"]], "l.eq", [[var, VSt], ['imm-i', Sub]], nil, nil, nil)
                    ]
                ),
                xa_air_mk_term("br", [[var, VHc], ['blk-ref', ("ptw_ow" ++ Ks), nil], Fbref], nil, nil),
                nil
            ),
            BOw = xa_air_mk_blk(
                al_wrap((Bid + 2)),
                ("ptw_ow" ++ Ks),
                nil,
                xa_air_list_to_vec(
                    [
                        xa_air_mk_inst([[VOb, "i64"]], "l.sub", [[var, VVb], ['imm-i', 5]], nil, nil, nil),
                        xa_air_mk_inst(
                            [[VOw, "i64"]],
                            "call.rt",
                            [['imm-sym', "rt_w1d_vec_writable"], [var, VOb]],
                            nil,
                            nil,
                            nil
                        ),
                        xa_air_mk_inst([[VOc, "b1"]], "l.ne", [[var, VOw], ['imm-i', 0]], nil, nil, nil)
                    ]
                ),
                xa_air_mk_term("br", [[var, VOc], ['blk-ref', Nxt, nil], Fbref], nil, nil),
                nil
            ),
            xa_air_ptw_wrap_checks(
                al_cdr(Plist),
                al_wrap((K + 1)),
                al_wrap((Bid + 3)),
                Wvs,
                Sub,
                Fbref,
                [BOw | [BHd | al_cons(BTg, Acc)]]
            )
    end.

%% True when any callee in `cs` is an external tailcall or reaches a candidate already in `ext-tc`.
% local
xa_air_ptw_has_ext_tc_p(Cs, Cands, RoFns, ExtTc) ->
    case (Cs =:= nil orelse Cs =:= []) of
        true -> nil;
        false ->
            C = al_car(Cs),
            Tag = al_car(C),
            Cn = al_car(al_cdr(C)),
            case (maps:is_key(Cn, ExtTc) orelse
                ((Tag =:= tc) andalso (not maps:is_key(Cn, Cands)) andalso (not maps:is_key(Cn, RoFns)))) of
                true -> true;
                false -> xa_air_ptw_has_ext_tc_p(al_cdr(Cs), Cands, RoFns, ExtTc)
            end
    end.

%% One fixpoint pass marking candidates in `ks` that can exit via an external `tailcall`.
% local
xa_air_ptw_ext_tc_step(Ks, Cands, RoFns, ExtTc, Chg) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> al_cons(ExtTc, Chg);
        false ->
            Nm = al_car(Ks),
            case maps:is_key(Nm, ExtTc) of
                true -> xa_air_ptw_ext_tc_step(al_cdr(Ks), Cands, RoFns, ExtTc, Chg);
                false ->
                    R = maps:get(Nm, Cands, nil),
                    case al_truthy(xa_air_ptw_has_ext_tc_p(al_at(R, 5), Cands, RoFns, ExtTc)) of
                        true -> xa_air_ptw_ext_tc_step(al_cdr(Ks), Cands, RoFns, al_put(ExtTc, Nm, true), true);
                        false -> xa_air_ptw_ext_tc_step(al_cdr(Ks), Cands, RoFns, ExtTc, Chg)
                    end
            end
    end.

%% Compute the closed set of candidates in `cands` that may transitively exit via an external `tailcall` (fails closed).
xa_air_ptw_ext_tc_set(Cands, RoFns, ExtTc, Rounds) ->
    case (Rounds =< 0) of
        true -> Cands;
        false ->
            Pr = xa_air_ptw_ext_tc_step(maps:keys(Cands), Cands, RoFns, ExtTc, nil),
            case al_truthy(al_cdr(Pr)) of
                true -> xa_air_ptw_ext_tc_set(Cands, RoFns, al_car(Pr), al_wrap((Rounds - 1)));
                false -> al_car(Pr)
            end
    end.

%% Collect all parameter and instruction destination names in `blocks` into map `taken` for fresh SSA naming.
% local
% -spec xa_air_brs_taken_insts(any(), integer(), integer(), any()) -> any().
xa_air_brs_taken_insts(Insts, I, N, Taken) ->
    case (I >= N) of
        true -> Taken;
        false ->
            Ds = xa_air_inst_dsts(xa_air_v_inst_at(Insts, I)),
            xa_air_brs_taken_insts(
                Insts,
                al_wrap((I + 1)),
                N,
                case (is_list(Ds) andalso Ds =/= []) of
                    true -> xa_air_brs_taken_params(Ds, Taken);
                    false -> Taken
                end
            )
    end.

%% Collect all block parameter and instruction destination names across `blocks[i..nb-1]`.
% local
% -spec xa_air_brs_taken_blks(any(), integer(), integer(), any()) -> any().
xa_air_brs_taken_blks(Blocks, I, Nb, Taken) ->
    case (I >= Nb) of
        true -> Taken;
        false ->
            Blk = al_at(Blocks, I),
            T1 = xa_air_brs_taken_params(xa_air_blk_params(Blk), Taken),
            Insts = xa_air_blk_insts(Blk),
            xa_air_brs_taken_blks(
                Blocks,
                al_wrap((I + 1)),
                Nb,
                xa_air_brs_taken_insts(Insts, 0, xa_air_v_ninsts(Insts), T1)
            )
    end.

%% Insert block parameter names into `taken`.
% local
xa_air_brs_taken_params(Ps, Taken) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> Taken;
        false -> xa_air_brs_taken_params(al_cdr(Ps), al_put(Taken, xa_air_v_dst_name(al_car(Ps)), true))
    end.

%% Build a map from block name to block vector for `blocks[i..nb-1]`.
% local
% -spec xa_air_brs_blk_map(any(), integer(), integer(), any()) -> any().
xa_air_brs_blk_map(Blocks, I, Nb, M) ->
    case (I >= Nb) of
        true -> M;
        false ->
            Blk = al_at(Blocks, I),
            xa_air_brs_blk_map(Blocks, al_wrap((I + 1)), Nb, al_put(M, xa_air_blk_name(Blk), Blk))
    end.

%% Pick a fresh SSA name `brc_<k>` not in `taken`: returns `(name k1 taken1)`.
% local
% -spec xa_air_brs_fresh(integer(), any()) -> any().
xa_air_brs_fresh(K, Taken) ->
    Nm = ("brc_" ++ al_str(K)),
    case maps:is_key(Nm, Taken) of
        true -> xa_air_brs_fresh(al_wrap((K + 1)), Taken);
        false -> [Nm, al_wrap((K + 1)), al_put(Taken, Nm, true)]
    end.

%% True when `op` is a valid typed operand for an `l.select` arm of type `ty` (`val` or `i64`).
% local
xa_air_brs_arm_ok_p(Op, Ty) ->
    Tag = xa_air_v_op_tag(Op),
    case (Tag =:= var) of
        true -> true;
        false -> case (Ty =:= "i64") of
            true -> (Tag =:= 'imm-i');
            false -> case (Ty =:= "val") of
                true -> ((Tag =:= 'imm-nil') orelse (Tag =:= 'imm-t'));
                false -> nil
            end
        end
    end.

%% True when `ins` is a pure zero-effect scalar `h.const` (`(i N)`, `nil`, or `t`) safe to hoist into a dominating `br`.
% local
xa_air_brs_simple_const_p(Ins) ->
    Op = xa_air_opt_licm_opstr(xa_air_inst_op(Ins)),
    Dsts = xa_air_inst_dsts(Ins),
    Args = xa_air_inst_args(Ins),
    case (Op =:= "h.const") of
        true ->
            case al_null(xa_air_inst_attrs(Ins)) of
                true ->
                    case (is_list(Dsts) andalso Dsts =/= []) of
                        true ->
                            case al_null(al_cdr(Dsts)) of
                                true ->
                                    case (is_list(Args) andalso Args =/= []) of
                                        true ->
                                            case al_null(al_cdr(Args)) of
                                                true ->
                                                    begin
                                                        Tag = xa_air_v_op_tag(al_car(Args)),
                                                        ((Tag =:= 'imm-i') orelse (Tag =:= 'imm-nil') orelse (Tag =:= 'imm-t'))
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

%% Replace occurrences of `(var old-nm)` with `(var new-nm)` across jump argument list `args`.
% local
xa_air_brs_subst_args(Args, OldNm, NewNm, Acc) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> lists:reverse(Acc);
        false ->
            A = al_car(Args),
            xa_air_brs_subst_args(
                al_cdr(Args),
                OldNm,
                NewNm,
                al_cons(case (al_truthy(xa_air_opt_licm_var_p(A)) andalso (xa_air_v_op_arg1(A) =:= OldNm)) of
                    true -> [var, NewNm];
                    false -> A
                end, Acc)
            )
    end.

%% Count occurrences of `(var nm)` inside operand list `ops` (Stage-0 tail-only worklist).
% local
% -spec xa_air_brs_count_in_ops(any(), any(), integer()) -> integer().
xa_air_brs_count_in_ops(Ops, Nm, Acc) ->
    case (Ops =:= nil orelse Ops =:= []) of
        true -> Acc;
        false ->
            A = al_car(Ops),
            T0 = xa_air_v_op_tag(A),
            case ((T0 =:= var) andalso (xa_air_v_op_arg1(A) =:= Nm)) of
                true -> xa_air_brs_count_in_ops(al_cdr(Ops), Nm, al_wrap((Acc + 1)));
                false -> case (T0 =:= 'blk-ref') of
                    true -> xa_air_brs_count_in_ops(xa_append_fast(al_nth(2, A), al_cdr(Ops)), Nm, Acc);
                    false -> case (T0 =:= 'sw-arm') of
                        true -> xa_air_brs_count_in_ops(al_cons(al_nth(2, A), al_cdr(Ops)), Nm, Acc);
                        false -> xa_air_brs_count_in_ops(al_cdr(Ops), Nm, Acc)
                    end
                end
            end
    end.

%% Accumulate total SSA variable use counts across operand list `ops` into `uses-m` (Stage-0 tail-only worklist).
% local
xa_air_brs_add_uses_ops(Ops, UsesM) ->
    case (Ops =:= nil orelse Ops =:= []) of
        true -> UsesM;
        false ->
            A = al_car(Ops),
            T0 = xa_air_v_op_tag(A),
            case (T0 =:= var) of
                true -> Nm = xa_air_v_op_arg1(A),
                C = maps:get(Nm, UsesM, nil),
                xa_air_brs_add_uses_ops(
                    al_cdr(Ops),
                    al_put(UsesM, Nm, case (C =:= nil orelse C =:= []) of
                        true -> 1;
                        false -> al_wrap((C + 1))
                    end)
                );
                false -> case (T0 =:= 'blk-ref') of
                    true -> xa_air_brs_add_uses_ops(xa_append_fast(al_nth(2, A), al_cdr(Ops)), UsesM);
                    false -> case (T0 =:= 'sw-arm') of
                        true -> xa_air_brs_add_uses_ops(al_cons(al_nth(2, A), al_cdr(Ops)), UsesM);
                        false -> xa_air_brs_add_uses_ops(al_cdr(Ops), UsesM)
                    end
                end
            end
    end.

%% Accumulate SSA variable uses across instructions `insts[i..n-1]`.
% local
% -spec xa_air_brs_add_uses_insts(any(), integer(), integer(), any()) -> any().
xa_air_brs_add_uses_insts(Insts, I, N, UsesM) ->
    case (I >= N) of
        true -> UsesM;
        false ->
            xa_air_brs_add_uses_insts(
                Insts,
                al_wrap((I + 1)),
                N,
                xa_air_brs_add_uses_ops(xa_air_inst_args(xa_air_v_inst_at(Insts, I)), UsesM)
            )
    end.

%% Build a function-wide map from SSA variable name to total use count across `blocks[i..nb-1]`.
% local
% -spec xa_air_brs_count_uses_blks(any(), integer(), integer(), any()) -> any().
xa_air_brs_count_uses_blks(Blocks, I, Nb, UsesM) ->
    case (I >= Nb) of
        true -> UsesM;
        false ->
            Blk = al_at(Blocks, I),
            Insts = xa_air_blk_insts(Blk),
            U1 = xa_air_brs_add_uses_insts(Insts, 0, xa_air_v_ninsts(Insts), UsesM),
            Tm = xa_air_blk_term(Blk),
            xa_air_brs_count_uses_blks(
                Blocks,
                al_wrap((I + 1)),
                Nb,
                case (Tm =:= nil orelse Tm =:= []) of
                    true -> U1;
                    false -> xa_air_brs_add_uses_ops(xa_air_term_args(Tm), U1)
                end
            )
    end.

%% Resolve branch target `bref` through at most one 0-param non-handler empty or 1-const `(jump J ...)` block,
%% refusing to bypass any 1-const block whose defined SSA value is referenced outside its own jump args.
%% Returns `(target-name hoisted-insts jump-args k1 taken1)`.
% local
% -spec xa_air_brs_resolve_arm(any(), any(), any(), any(), integer(), any()) -> any().
xa_air_brs_resolve_arm(Bref, BlkName, Bmap, UsesM, K, Taken) ->
    Tgt = al_nth(1, Bref),
    Args = al_nth(2, Bref),
    B = case ((Args =:= nil orelse Args =:= []) andalso (not (Tgt =:= BlkName))) of
        true -> maps:get(Tgt, Bmap, nil);
        false -> nil
    end,
    Tm = case (B =:= nil orelse B =:= []) of
        true -> nil;
        false -> xa_air_blk_term(B)
    end,
    Tas = case (Tm =:= nil orelse Tm =:= []) of
        true -> nil;
        false -> xa_air_term_args(Tm)
    end,
    case ((not (B =:= nil orelse B =:= [])) andalso
        al_null(xa_air_blk_params(B)) andalso
        (not al_truthy(xa_air_opt_tags_has_p(xa_air_blk_attrs(B), "handler"))) andalso
        (not (Tm =:= nil orelse Tm =:= [])) andalso
        (xa_air_opt_licm_opstr(xa_air_term_op(Tm)) =:= "jump") andalso
        (is_list(Tas) andalso Tas =/= []) andalso
        al_null(al_cdr(Tas)) andalso
        al_pairp(al_car(Tas)) andalso
        (al_car(al_car(Tas)) =:= 'blk-ref') andalso
        (not (al_nth(1, al_car(Tas)) =:= Tgt)) andalso
        (not (al_nth(1, al_car(Tas)) =:= BlkName))) of
        true ->
            Jref = al_car(Tas),
            Jnm = al_nth(1, Jref),
            Jargs = al_nth(2, Jref),
            Insts = xa_air_blk_insts(B),
            Ni = xa_air_v_ninsts(Insts),
            case (Ni =:= 0) of
                true -> [Jnm, nil, Jargs, K, Taken];
                false -> case ((Ni =:= 1) andalso al_truthy(xa_air_brs_simple_const_p(xa_air_v_inst_at(Insts, 0)))) of
                    true -> Ins0 = xa_air_v_inst_at(Insts, 0),
                    D0 = al_car(xa_air_inst_dsts(Ins0)),
                    OldNm = xa_air_v_dst_name(D0),
                    TotU = begin
                        U = maps:get(OldNm, UsesM, nil),
                        case (U =:= nil orelse U =:= []) of
                            true -> 0;
                            false -> U
                        end
                    end,
                    JU = xa_air_brs_count_in_ops(Jargs, OldNm, 0),
                    case (not (TotU =:= JU)) of
                        true -> [Tgt, nil, Args, K, Taken];
                        false ->
                            Fr = xa_air_brs_fresh(K, Taken),
                            Nm = al_nth(0, Fr),
                            Cins = xa_air_mk_inst(
                                [al_cons(Nm, al_cdr(D0))],
                                "h.const",
                                xa_air_inst_args(Ins0),
                                xa_air_inst_facts(Ins0),
                                xa_air_inst_src(Ins0),
                                nil
                            ),
                            Nargs = xa_air_brs_subst_args(Jargs, OldNm, Nm, nil),
                            [Jnm, [Cins], Nargs, al_nth(1, Fr), al_nth(2, Fr)]
                    end;
                    false -> [Tgt, nil, Args, K, Taken]
                end
            end;
        false -> [Tgt, nil, Args, K, Taken]
    end.

%% True when `fs` is a single `fix` fact list (`'(fix)` or `'("fix")`).
% local
xa_air_brs_fix_only_p(Fs) ->
    ((is_list(Fs) andalso Fs =/= []) andalso
        al_null(al_cdr(Fs)) andalso
        (al_str(al_car(Fs)) =:= "fix")).

%% True when `op` is a `var` in `fix-m` (freshly hoisted `h.const (i N)` with `fix` fact).
% local
xa_air_brs_is_fix_op_p(Op, FixM) ->
    case al_truthy(xa_air_opt_licm_var_p(Op)) of
        true ->
            maps:is_key(xa_air_v_op_arg1(Op), FixM);
        false -> nil
    end.

%% Record hoisted `(h.const (i N))` var names into `fix-m` so `l.select` safely preserves `(facts fix)`.
% local
xa_air_brs_mark_fix(Cinsts, FixM) ->
    case (Cinsts =:= nil orelse Cinsts =:= []) of
        true -> FixM;
        false ->
            Ins = al_car(Cinsts),
            A0 = al_car(xa_air_inst_args(Ins)),
            Nm = xa_air_v_dst_name(al_car(xa_air_inst_dsts(Ins))),
            xa_air_brs_mark_fix(
                al_cdr(Cinsts),
                case ((xa_air_v_op_tag(A0) =:= 'imm-i') andalso
                    al_truthy(xa_air_v_has_fact_p(xa_air_inst_facts(Ins), "fix"))) of
                    true -> al_put(FixM, Nm, true);
                    false -> FixM
                end
            )
    end.

%% Match `(tps, targs, fargs)` of a same-target `br cond (T targs) (T fargs)` into `(sels rargs k taken)` or nil.
% local
% -spec xa_air_brs_match(any(), any(), any(), any(), integer(), integer(), any(), any(), any(), any()) -> any().
xa_air_brs_match(CondOp, Tps, Targs, Fargs, Ndiff, K, Taken, FixM, Sels, Rargs) ->
    case ((Tps =:= nil orelse Tps =:= []) andalso
        (Targs =:= nil orelse Targs =:= []) andalso
        (Fargs =:= nil orelse Fargs =:= [])) of
        true -> [lists:reverse(Sels), lists:reverse(Rargs), K, Taken];
        false -> case ((Tps =:= nil orelse Tps =:= []) orelse
            (Targs =:= nil orelse Targs =:= []) orelse
            (Fargs =:= nil orelse Fargs =:= [])) of
            true -> nil;
            false -> case (al_car(Targs) =:= al_car(Fargs)) of
                true -> xa_air_brs_match(
                    CondOp,
                    al_cdr(Tps),
                    al_cdr(Targs),
                    al_cdr(Fargs),
                    Ndiff,
                    K,
                    Taken,
                    FixM,
                    Sels,
                    al_cons(al_car(Targs), Rargs)
                );
                false -> case (Ndiff >= 2) of
                    true -> nil;
                    false -> P = al_car(Tps),
                    Ty = xa_air_opt_licm_opstr(al_nth(1, P)),
                    Pfs = case (xa_list_len(P) >= 3) of
                        true -> al_nth(2, P);
                        false -> nil
                    end,
                    Ta = al_car(Targs),
                    Fa = al_car(Fargs),
                    BothFix = case (Ty =:= "val") of
                        true ->
                            case al_truthy(xa_air_brs_is_fix_op_p(Ta, FixM)) of
                                true ->
                                    xa_air_brs_is_fix_op_p(Fa, FixM);
                                false -> nil
                            end;
                        false -> nil
                    end,
                    FactsOk = case (Pfs =:= nil orelse Pfs =:= []) of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            case al_truthy(BothFix) of true -> xa_air_brs_fix_only_p(Pfs); false -> nil end
                    end,
                    case (al_truthy(FactsOk) andalso
                        ((Ty =:= "val") orelse (Ty =:= "i64")) andalso
                        al_truthy(xa_air_brs_arm_ok_p(Ta, Ty)) andalso
                        al_truthy(xa_air_brs_arm_ok_p(Fa, Ty))) of
                        true ->
                            Fr = xa_air_brs_fresh(K, Taken),
                            Nm = al_nth(0, Fr),
                            Sfs = case al_truthy(BothFix) of
                                true -> ["fix"];
                                false -> nil
                            end,
                            Ins = xa_air_mk_inst([[Nm, Ty]], "l.select", [CondOp, Ta, Fa], Sfs, nil, nil),
                            xa_air_brs_match(
                                CondOp,
                                al_cdr(Tps),
                                al_cdr(Targs),
                                al_cdr(Fargs),
                                al_wrap((Ndiff + 1)),
                                al_nth(1, Fr),
                                al_nth(2, Fr),
                                FixM,
                                al_cons(Ins, Sels),
                                al_cons([var, Nm], Rargs)
                            );
                        false -> nil
                    end
                end
            end
        end
    end.

%% Append a small list of `h.const`/`l.select` instructions onto `insts` (vector).
% local
xa_air_brs_append_insts(Insts, Extra) ->
    case (Extra =:= nil orelse Extra =:= []) of
        true -> Insts;
        false ->
            N = xa_air_v_ninsts(Insts),
            Lst = xa_air_brs_insts_to_list(Insts, 0, N, nil),
            xa_air_list_to_vec(xa_append_fast(Lst, Extra))
    end.

%% Convert instruction vector `insts[i..n-1]` into a list.
% local
% -spec xa_air_brs_insts_to_list(any(), integer(), integer(), any()) -> any().
xa_air_brs_insts_to_list(Insts, I, N, Acc) ->
    case (I >= N) of
        true -> lists:reverse(Acc);
        false -> xa_air_brs_insts_to_list(Insts, al_wrap((I + 1)), N, al_cons(xa_air_v_inst_at(Insts, I), Acc))
    end.

%% Rewrite same-target and 1-const-diamond `(br c T E)` blocks in `blocks[i..nb-1]` to `l.select` + `(jump (J r...))`.
%% Same-target `(br c T T)` folds directly to `T` without bypassing `T` (preserving SSA defs inside `T`).
% local
% -spec xa_air_brs_rewrite_blks(any(), integer(), integer(), any(), any(), integer(), any(), any(), any()) -> any().
xa_air_brs_rewrite_blks(Blocks, I, Nb, Bmap, UsesM, K, Taken, Acc, Changed) ->
    case (I >= Nb) of
        true -> al_cons(Changed, xa_air_list_to_vec(lists:reverse(Acc)));
        false ->
            Blk = al_at(Blocks, I),
            Bnm = xa_air_blk_name(Blk),
            Term = xa_air_blk_term(Blk),
            Targs = case (Term =:= nil orelse Term =:= []) of
                true -> nil;
                false -> xa_air_term_args(Term)
            end,
            IsBr = case (not (Term =:= nil orelse Term =:= [])) of
                true ->
                    case (xa_air_opt_licm_opstr(xa_air_term_op(Term)) =:= "br") of
                        true ->
                            case (xa_list_len(Targs) =:= 3) of
                                true ->
                                    case al_truthy(xa_air_opt_licm_var_p(al_nth(0, Targs))) of
                                        true ->
                                            (al_pairp(al_nth(1, Targs)) andalso
                                                (al_car(al_nth(1, Targs)) =:= 'blk-ref') andalso
                                                al_pairp(al_nth(2, Targs)) andalso
                                                (al_car(al_nth(2, Targs)) =:= 'blk-ref'));
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end,
            RawSame = case al_truthy(IsBr) of
                true ->
                    (al_nth(1, al_nth(1, Targs)) =:= al_nth(1, al_nth(2, Targs)));
                false -> nil
            end,
            R1 = case (not al_truthy(IsBr)) of
                true -> nil;
                false -> case al_truthy(RawSame) of
                    true -> [al_nth(1, al_nth(1, Targs)), nil, al_nth(2, al_nth(1, Targs)), K, Taken];
                    false -> xa_air_brs_resolve_arm(al_nth(1, Targs), Bnm, Bmap, UsesM, K, Taken)
                end
            end,
            R2 = case (not al_truthy(IsBr)) of
                true -> nil;
                false -> case al_truthy(RawSame) of
                    true -> [al_nth(1, al_nth(2, Targs)), nil, al_nth(2, al_nth(2, Targs)), K, Taken];
                    false -> xa_air_brs_resolve_arm(al_nth(2, Targs), Bnm, Bmap, UsesM, al_nth(3, R1), al_nth(4, R1))
                end
            end,
            SameJ = case al_truthy(IsBr) of
                true ->
                    ((al_nth(0, R1) =:= al_nth(0, R2)) andalso (not (al_nth(0, R1) =:= Bnm)));
                false -> nil
            end,
            Tblk = case al_truthy(SameJ) of
                true -> maps:get(al_nth(0, R1), Bmap, nil);
                false -> nil
            end,
            TblkOk = ((not (Tblk =:= nil orelse Tblk =:= [])) andalso
                (not al_truthy(xa_air_opt_tags_has_p(xa_air_blk_attrs(Tblk), "handler")))),
            FixM = case (not al_truthy(TblkOk)) of
                true -> #{};
                false -> xa_air_brs_mark_fix(al_nth(1, R2), xa_air_brs_mark_fix(al_nth(1, R1), #{}))
            end,
            M = case (not al_truthy(TblkOk)) of
                true -> nil;
                false ->
                    xa_air_brs_match(
                        al_nth(0, Targs),
                        xa_air_blk_params(Tblk),
                        al_nth(2, R1),
                        al_nth(2, R2),
                        0,
                        al_nth(3, R2),
                        al_nth(4, R2),
                        FixM,
                        nil,
                        nil
                    )
            end,
            case (M =:= nil orelse M =:= []) of
                true ->
                    xa_air_brs_rewrite_blks(
                        Blocks,
                        al_wrap((I + 1)),
                        Nb,
                        Bmap,
                        UsesM,
                        K,
                        Taken,
                        al_cons(Blk, Acc),
                        Changed
                    );
                false ->
                    Extra = xa_append_fast(al_nth(1, R1), xa_append_fast(al_nth(1, R2), al_nth(0, M))),
                    Ninsts = xa_air_brs_append_insts(xa_air_blk_insts(Blk), Extra),
                    Nterm = xa_air_opt_loop_jump(['blk-ref', al_nth(0, R1), al_nth(1, M)]),
                    Nblk = xa_air_mk_blk(xa_air_blk_id(Blk), Bnm, xa_air_blk_params(Blk), Ninsts, Nterm, xa_air_blk_attrs(Blk)),
                    xa_air_brs_rewrite_blks(
                        Blocks,
                        al_wrap((I + 1)),
                        Nb,
                        Bmap,
                        UsesM,
                        al_nth(2, M),
                        al_nth(3, M),
                        al_cons(Nblk, Acc),
                        true
                    )
            end
    end.

%% Fast O(nb) zero-allocation pre-check: true iff `blocks[i..nb-1]` contains at least one `br` terminator.
% local
% -spec xa_air_brs_has_br_p(any(), integer(), integer()) -> boolean().
xa_air_brs_has_br_p(Blocks, I, Nb) ->
    case (I >= Nb) of
        true -> nil;
        false ->
            Tm = xa_air_blk_term(al_at(Blocks, I)),
            case ((not (Tm =:= nil orelse Tm =:= [])) andalso
                (xa_air_opt_licm_opstr(xa_air_term_op(Tm)) =:= "br")) of
                true -> true;
                false -> xa_air_brs_has_br_p(Blocks, al_wrap((I + 1)), Nb)
            end
    end.

%% Bounded fixpoint driver collapsing cascading same-target and 1-const-diamond branches to `l.select` + `jump`.
% local
% -spec xa_air_opt_br_select_loop(any(), integer(), any()) -> any().
xa_air_opt_br_select_loop(Fn, Rem, AnyChg) ->
    Blocks = xa_air_fn_blocks(Fn),
    Nb = al_len(Blocks),
    case ((Rem =< 0) orelse (Nb < 2) orelse (not al_truthy(xa_air_brs_has_br_p(Blocks, 0, Nb)))) of
        true -> al_cons(AnyChg, Fn);
        false ->
            Bmap = xa_air_brs_blk_map(Blocks, 0, Nb, #{}),
            UsesM = xa_air_brs_count_uses_blks(Blocks, 0, Nb, #{}),
            Taken = xa_air_brs_taken_blks(Blocks, 0, Nb, xa_air_brs_taken_params(xa_air_fn_params(Fn), #{})),
            Res = xa_air_brs_rewrite_blks(Blocks, 0, Nb, Bmap, UsesM, 0, Taken, nil, nil),
            case al_truthy(al_car(Res)) of
                true ->
                    xa_air_opt_br_select_loop(
                        xa_air_opt_l_cfg_dce(xa_air_opt_rebuild_fn(Fn, al_cdr(Res))),
                        al_wrap((Rem - 1)),
                        true
                    );
                false -> al_cons(AnyChg, Fn)
            end
    end.

%% Same-target and 1-const-diamond `br` -> `l.select` + `jump` if-conversion so `cmp + l.select` fuses to `cmovcc`/`csel`/`select`.
xa_air_opt_br_select_fn(Fn) ->
    R1 = xa_air_opt_br_select_loop(Fn, 6, nil),
    case (not al_truthy(al_car(R1))) of
        true -> al_cdr(R1);
        false -> al_cdr(xa_air_opt_br_select_loop(xa_air_opt_l_fn_core(al_cdr(R1)), 2, nil))
    end.

%% Regression test for `xa-air-opt-br-select-fn` 1-const-diamond if-conversion, `(facts fix)` preservation,
%% and SSA dominance preservation on same-target `(br c arm arm)` where `arm` defines a value used in `join`.
xa_air_opt_st_r1_brs_check() ->
    Src = ("(air-module r1_brs_st\n" ++ "  (func f_brs ((b i64)) -> (val)\n" ++ "    (block entry ((b i64)) (= (c b1) (l.eq b (i 0))) (br c thn els))\n" ++ "    (block thn () (= (v1 val) (h.const (i 1000)) (facts fix)) (jump join v1))\n" ++ "    (block els () (= (v2 val) (h.const (i 1800)) (facts fix)) (jump join v2))\n" ++ "    (block join ((r val (fix))) (ret r)))\n" ++ "  (func f_brs_dom ((b i64)) -> (val)\n" ++ "    (block entry ((b i64)) (= (c b1) (l.eq b (i 0))) (br c arm arm))\n" ++ "    (block arm () (= (x val) (h.const (i 1000)) (facts fix)) (jump join))\n" ++ "    (block join () (ret x))))\n"),
    Pr = xa_air_parse_str(Src),
    M0 = case al_truthy(xa_air_err_p(Pr)) of
        true -> nil;
        false -> al_cdr(Pr)
    end,
    Fn0 = case (M0 =:= nil orelse M0 =:= []) of
        true -> nil;
        false -> xa_air_opt_st_find_fn(M0, "f_brs")
    end,
    Fn1 = case (Fn0 =:= nil orelse Fn0 =:= []) of
        true -> nil;
        false -> xa_air_opt_br_select_fn(Fn0)
    end,
    Fd0 = case (M0 =:= nil orelse M0 =:= []) of
        true -> nil;
        false -> xa_air_opt_st_find_fn(M0, "f_brs_dom")
    end,
    Fd1 = case (Fd0 =:= nil orelse Fd0 =:= []) of
        true -> nil;
        false -> xa_air_opt_br_select_fn(Fd0)
    end,
    M1 = case ((Fn1 =:= nil orelse Fn1 =:= []) orelse (Fd1 =:= nil orelse Fd1 =:= [])) of
        true -> nil;
        false -> xa_air_mk_mod(xa_air_mod_name(M0), xa_air_mod_data(M0), [Fn1, Fd1], xa_air_mod_attrs(M0))
    end,
    xa_air_opt_st_check(
        case (not (M1 =:= nil orelse M1 =:= [])) of
            true ->
                case al_truthy(al_car(xa_air_verify_mod_opts(M1, true))) of
                    true ->
                        ((xa_air_opt_st_count_op(Fn1, "l.select") =:= 1) andalso
                            (al_len(xa_air_fn_blocks(Fn1)) =:= 1) andalso
                            (xa_air_opt_st_count_op(Fd1, "h.const") =:= 1));
                    false -> nil
                end;
            false -> nil
        end,
        "r1-brs-const-diamond-fix"
    ).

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

