% [Alien pure view (erlang) | 81 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_bor_head_p/1, xa_bor_type_p/1, xa_bor_tail/1, xa_bor_erase/1, xa_bor_to_bang/1, xa_bor_valid_bang_p/1, xa_bor_base/1, xa_bor_pos_msg/0, xa_bor_chk_not_here/1, xa_bor_chk_lambda_param/1, xa_bor_slot_p/1, xa_bor_mk_slot/1, xa_bor_param_slot/1, xa_bor_any_p/1, xa_bor_mask/3, xa_bor_mask_merge/5, xa_bor_env_pu/3, xa_bor_val_p/1, xa_bor_err/2, xa_bor_err_slot/3, xa_bor_read/5, xa_bor_alias_slot/1, xa_bor_bind_alias_list/6, xa_bor_store_ctor_p/1, xa_bor_call_arg/4, xa_bor_collect_lent/4, xa_bor_cast_binder/1, xa_bor_build_ext/5, xa_bor_drop/2, xa_bor_tv/1, xa_bor_tree_has_loop/1, xa_bor_chk_trait_sig/4, xa_bor_chk_type_name/1, xa_bor_uniq_only/1, xa_bor_uniq_only_loop/2, xa_bor_collect_bexp/3, xa_bor_collect_bchk/3, xa_bor_mod_bchk/1, xa_bor_emit_lines/3, xa_bor_fmt_xao/3, xa_bor_record_xb/3, xa_bor_cap60/3, xa_bor_chk_trait_rec/3, xa_bor_exp_param_tys/3, xa_bor_utbl_bmask/2, xa_bor_cmod_with_ext/1, xa_borp_thunk_p/1, xa_borp_thunks_p/1, xa_borp_shape_p/1, xa_borp_thunk_bodies/2, xa_borp_in_branch_p/1, xa_borp_err/3, xa_borp_eval/6, xa_borp_chk_result/3, xa_borp_uid_name/3, xa_borp_outer_dead/7, xa_borp_cont/6, xa_borp_chk_setq/3, xa_borp_acr_push_all/3, xa_borp_acr_push_cond/3, xa_borp_acr_push_case/3, xa_borp_acr_set_syms/3, xa_borp_acr_shadow_bnds/2, xa_borp_acr_push_rhss/3, xa_borp_acr_last/1, xa_borp_acr_bor_cond/3, xa_borp_acr_bor_case/3, xa_borp_acr_bor_bnds/4, xa_borp_acr_bor_mvlet/3, xa_borp_acr_bor_stk/1, xa_borp_acr_uniq_rhs_p/1, xa_borp_acr_rhs_tag/2, xa_borp_acr_bind_let/3, xa_borp_acr_push_letstar/5, xa_borp_acr_thunk_stk/2, xa_borp_acr_chk_thunks/3, xa_borp_acr_walk/2, xa_borp_acr_seed_params/3, xa_borp_acr_scan_funs/3, xa_borp_acr_scan/4, xa_borp_acr_reject/1]).

%% True for the exact borrow head names (lowercased). Matching is by whole name, never by prefix, so `&rest`,
%% `&open` and other `&` markers are never mistaken for a borrow type.
xa_bor_head_p(S) ->
    xa_str_in(
        S,
        "&vec",
        "&map",
        "&record",
        "&strbuf",
        "&i64-vec",
        "&f64-vec",
        "&f32-vec",
        "&i32-vec",
        "&u8-vec"
    ).

%% True when a raw type expression is a borrow type: a bare borrow symbol (`&strbuf`) or an application headed by
%% one (`(&vec i64)`).
xa_bor_type_p(Typ) ->
    case al_truthy(xa_nt_ntb_p(Typ)) of
        true -> true;
        false -> case (is_atom(Typ) andalso (not (Typ =:= nil orelse Typ =:= []))) of
            true -> xa_bor_head_p(string:lowercase(al_str(Typ)));
            false -> case ((is_list(Typ) andalso Typ =/= []) andalso
                is_atom(al_car(Typ)) andalso
                (not al_null(al_car(Typ)))) of
                true -> xa_bor_head_p(string:lowercase(al_str(al_car(Typ))));
                false -> nil
            end
        end
    end.

%% Name of a borrow head with its leading `&` removed (`&vec` -> `vec`).
xa_bor_tail(S) ->
    N = al_str(S),
    al_sub(N, 1, al_len(N)).

%% The base type a borrow type erases to: `(&vec T)` -> `(vec T)`, `&strbuf` -> `strbuf`, `(&record ...)` ->
%% `(record ...)`. Any other type is returned unchanged.
xa_bor_erase(Typ) ->
    case al_truthy(xa_nt_ntb_p(Typ)) of
        true -> al_nth(1, Typ);
        false -> case al_null(xa_bor_type_p(Typ)) of
            true -> Typ;
            false -> case (is_list(Typ) andalso Typ =/= []) of
                true -> al_cons(al_sym(xa_bor_tail(al_car(Typ))), al_cdr(Typ));
                false -> al_sym(xa_bor_tail(Typ))
            end
        end
    end.

%% The `!` spelling of a borrow type, whose shape rules `xa-type-unique-base` already enforces.
xa_bor_to_bang(Typ) ->
    case (is_list(Typ) andalso Typ =/= []) of
        true -> al_cons(al_sym(("!" ++ xa_bor_tail(al_car(Typ)))), al_cdr(Typ));
        false -> al_sym(("!" ++ xa_bor_tail(Typ)))
    end.

%% True when the `!` spelling of a borrow type is a well-formed unique type (the same arities `!` accepts), so
%% `xa-type-unique-base` on it cannot fail.
xa_bor_valid_bang_p(Bang) ->
    case (is_list(Bang) andalso Bang =/= []) of
        true ->
            case al_truthy(xa_proper_list_p(Bang)) of
                true ->
                    begin
                        S = string:lowercase(al_str(al_car(Bang))),
                        Base = al_sub(S, 1, al_len(S)),
                        Argc = xa_list_len(al_cdr(Bang)),
                        case (Base =:= "record") of
                            true -> true;
                            false -> case (Base =:= "vec") of
                                true -> ((Argc =:= 1) orelse ((Argc =:= 2) andalso (not al_null(xa_vecn_parse(Bang)))));
                                false -> case (Base =:= "map") of
                                    true -> (Argc =:= 2);
                                    false -> case al_truthy(xa_vecn_packed_kind_p(Base)) of
                                        true -> ((Argc =:= 1) andalso (not al_null(xa_vecn_parse(Bang))));
                                        false -> nil
                                    end
                                end
                            end
                        end
                    end;
                false -> nil
            end;
        false ->
            S_1 = string:lowercase(al_str(Bang)),
            xa_type_fbip_base_p(al_sub(S_1, 1, al_len(S_1)))
    end.

%% Container base code of a borrow type (`"vec"`, `"map"`, `"strbuf"`, a packed kind), raising
%% `Type error: invalid borrow type <t>` for a malformed one.
xa_bor_base(Typ) ->
    Bang = case al_truthy(xa_nt_ntb_p(Typ)) of
        true -> xa_bor_to_bang(al_nth(2, Typ));
        false -> xa_bor_to_bang(Typ)
    end,
    case al_truthy(xa_bor_valid_bang_p(Bang)) of
        true -> xa_type_unique_base(Bang);
        false -> error(("Type error: invalid borrow type " ++ al_str(Typ)))
    end.

%% Message for a borrow type outside the top level of a `def` parameter.
xa_bor_pos_msg() ->
    "Type error: borrow annotation & is only allowed at the top level of a def parameter".

%% Rejects a borrow type in a non-parameter position (a return, binder, field or `&rest` type): returns `t`
%% when `typ` is not a borrow type.
xa_bor_chk_not_here(Typ) ->
    case al_truthy(xa_bor_type_p(Typ)) of
        true -> error(xa_bor_pos_msg());
        false -> true
    end.

%% Rejects a borrow type on a lambda or `bind` parameter.
xa_bor_chk_lambda_param(Typ) ->
    case al_truthy(xa_bor_type_p(Typ)) of
        true -> error("Type error: borrow annotation & is not supported in lambda/bind");
        false -> true
    end.

%% True for a borrow slot: `(bor . base)` in a uniqueness table or `(bor base fname)` in a checker environment.
xa_bor_slot_p(X) ->
    ((is_list(X) andalso X =/= []) andalso (al_car(X) =:= 'bor')).

%% Uniqueness-table slot for a borrow parameter of container base `base`.
xa_bor_mk_slot(Base) ->
    al_cons('bor', Base).

%% Uniqueness-table slot of one parameter's raw type: a base string for `!`, `(bor . base)` for `&`, else nil.
xa_bor_param_slot(Rawt) ->
    case al_truthy(xa_type_is_unique_p(Rawt)) of
        true -> xa_type_unique_base(Rawt);
        false -> case al_truthy(xa_bor_type_p(Rawt)) of
            true -> xa_bor_mk_slot(xa_bor_base(Rawt));
            false -> nil
        end
    end.

%% True when a uniqueness list holds at least one borrow slot.
xa_bor_any_p(Pu) ->
    case (Pu =:= nil orelse Pu =:= []) of
        true -> nil;
        false -> case al_truthy(xa_bor_slot_p(al_car(Pu))) of
            true -> true;
            false -> xa_bor_any_p(al_cdr(Pu))
        end
    end.

%% 60-bit borrow mask of a uniqueness list: bit `i` set for a borrow slot at parameter index `i < 60`. A borrow at
%% index 60 or above is checked inside its unit but never published (a cross-unit caller then consumes, which is
%% sound).
xa_bor_mask(Pu, Idx, Acc) ->
    case ((Pu =:= nil orelse Pu =:= []) orelse (Idx >= 60)) of
        true -> Acc;
        false -> case al_truthy(xa_bor_slot_p(al_car(Pu))) of
            true -> xa_bor_mask(al_cdr(Pu), (Idx + 1), (Acc bor al_wrap((1 bsl (Idx band 63)))));
            false -> xa_bor_mask(al_cdr(Pu), (Idx + 1), Acc)
        end
    end.

%% Decodes a cross-unit borrow mask into a uniqueness list of arity `ar`, keeping every slot `pu0` already gives
%% and turning a set bit over a nil slot into `(bor . "!any")`.
xa_bor_mask_merge(Bmask, Pu0, Idx, Ar, Acc) ->
    case (Idx >= Ar) of
        true -> lists:reverse(Acc);
        false ->
            S0 = case (is_list(Pu0) andalso Pu0 =/= []) of
                true -> al_car(Pu0);
                false -> nil
            end,
            Bit = ((Idx < 60) andalso (not ((Bmask band al_wrap((1 bsl (Idx band 63)))) =:= 0))),
            S1 = case (al_truthy(Bit) andalso (S0 =:= nil orelse S0 =:= [])) of
                true -> xa_bor_mk_slot("!any");
                false -> S0
            end,
            xa_bor_mask_merge(
                Bmask,
                case (is_list(Pu0) andalso Pu0 =/= []) of
                    true -> al_cdr(Pu0);
                    false -> nil
                end,
                (Idx + 1),
                Ar,
                al_cons(S1, Acc)
            )
    end.

%% Checker-environment form of a function's uniqueness list: every borrow slot `(bor . base)` becomes
%% `(bor base fname)` so later diagnostics can name the borrowing function.
xa_bor_env_pu(Pu, Fname, Acc) ->
    case (Pu =:= nil orelse Pu =:= []) of
        true -> lists:reverse(Acc);
        false ->
            S = al_car(Pu),
            xa_bor_env_pu(
                al_cdr(Pu),
                Fname,
                al_cons(case al_truthy(xa_bor_slot_p(S)) of
                    true -> ['bor', al_cdr(S), Fname];
                    false -> S
                end, Acc)
            )
    end.

%% True for a `ubor` checker value (a borrowed container read outside a borrow position).
xa_bor_val_p(V) ->
    ((is_list(V) andalso V =/= []) andalso (al_car(V) =:= ubor)).

%% Raises the borrow-escape diagnostic for value `v` with `verb` (`be returned`, `be stored in vec` ...).
xa_bor_err(V, Verb) ->
    error(("Borrow error: borrowed parameter " ++ (al_nth(3, V) ++ (" of " ++ (al_nth(4, V) ++ (" cannot " ++ Verb)))))).

%% Raises the borrow-escape diagnostic for a borrowed environment entry slot `(bor base fname)` read as `nm`.
xa_bor_err_slot(Nm, Slot, Verb) ->
    xa_bor_err([ubor, al_nth(1, Slot), 0, Nm, al_nth(2, Slot)], Verb).

%% Reads a borrowed variable: a read inside a closure body is a capture (checked first, so even a borrow position
%% inside a `lambda` is rejected); a borrow position yields `'shared`; anything else yields a `ubor` value.
xa_bor_read(Nm, Slot, Vuid, BorrowP, Env) ->
    case (Vuid < xa_uq_env_lamfloor(Env)) of
        true -> xa_bor_err_slot(Nm, Slot, "be captured by a closure");
        false -> case al_truthy(BorrowP) of
            true -> shared;
            false -> [ubor, al_nth(1, Slot), Vuid, Nm, al_nth(2, Slot)]
        end
    end.

%% Environment slot 0 of a borrowed alias bound from `ubor` value `v`: the alias obeys the same rules.
xa_bor_alias_slot(V) ->
    ['bor', al_nth(1, V), al_nth(4, V)].

%% Binds every name of `pnames` as a borrowed alias with slot `slot` (an `mv-let` destructuring a borrowed value).
xa_bor_bind_alias_list(Pnames, Vars, Ld, Ad, Uid, Slot) ->
    case (Pnames =:= nil orelse Pnames =:= []) of
        true -> al_cons(Vars, Uid);
        false ->
            xa_bor_bind_alias_list(
                al_cdr(Pnames),
                xa_avl_put(al_str(al_car(Pnames)), [Slot, Ld, Ad, Uid], Vars),
                Ld,
                Ad,
                (Uid + 1),
                Slot
            )
    end.

%% Builtins that store an argument inside the container they build or update.
xa_bor_store_ctor_p(Fname) ->
    case is_list(Fname) of
        true ->
            xa_str_in(
                Fname,
                "cons",
                "list",
                "list*",
                "vec",
                "map",
                "make-map",
                "pvec",
                "pvec-conj",
                "pvec-set",
                "append",
                "put",
                "map-put",
                "vec-set",
                "vec-set!",
                "vec-push",
                "vec-make",
                "__xa_par_vec",
                "make-vec",
                "hash-set",
                "send",
                "spawn",
                "atom",
                "reset!",
                "box",
                "set-box!"
            );
        false -> nil
    end.

%% Decides a `ubor` value reaching a call argument of `fname` at 1-based index `i` with uniqueness slot `pt`:
%% a borrow slot re-lends (accepted, `t`); a result-position form (`return-val`, `values`, `catch-return`)
%% returns it; a constructor stores it; any other slot passes it to a non-borrowing parameter.
xa_bor_call_arg(V, Pt, I, Fname) ->
    case al_truthy(xa_bor_slot_p(Pt)) of
        true -> true;
        false -> case al_truthy(xa_str_in(
            case is_list(Fname) of
                true -> Fname;
                false -> ""
            end,
            "return-val",
            "values",
            "catch-return"
        )) of
            true -> xa_bor_err(V, "be returned");
            false -> case ((Pt =:= nil orelse Pt =:= []) andalso al_truthy(xa_bor_store_ctor_p(Fname))) of
                true -> xa_bor_err(V, ("be stored in " ++ Fname));
                false -> xa_bor_err(
                    V,
                    ("be passed to non-borrowing parameter " ++ (al_str(I) ++ (" of " ++ case is_list(Fname) of
                        true -> Fname;
                        false -> "funcall"
                    end)))
                )
            end
        end
    end.

%% Collects `(vuid . name)` for every bare-symbol `!T` variable an argument list lends to a borrow slot of `pu`,
%% so the call's `chk-borrows` frame rejects a sibling argument that consumes or updates it.
xa_bor_collect_lent(Args, Pu, Env, Acc) ->
    case ((Args =:= nil orelse Args =:= []) orelse (Pu =:= nil orelse Pu =:= [])) of
        true -> Acc;
        false ->
            A0 = al_car(Args),
            case (al_truthy(xa_bor_slot_p(al_car(Pu))) andalso
                is_atom(A0) andalso
                (not (A0 =:= nil orelse A0 =:= []))) of
                true ->
                    Hit = xa_avl_get(al_str(A0), xa_uq_env_vars(Env)),
                    case ((not (Hit =:= nil orelse Hit =:= [])) andalso is_list(al_nth(0, al_cdr(Hit)))) of
                        true ->
                            xa_bor_collect_lent(
                                al_cdr(Args),
                                al_cdr(Pu),
                                Env,
                                al_cons(al_cons(al_nth(3, al_cdr(Hit)), al_str(A0)), Acc)
                            );
                        false -> xa_bor_collect_lent(al_cdr(Args), al_cdr(Pu), Env, Acc)
                    end;
                false -> xa_bor_collect_lent(al_cdr(Args), al_cdr(Pu), Env, Acc)
            end
    end.

%% Binder name of the `let` / `let*` frame directly under a `uniq-cast` frame, for the unique-binder diagnostic.
xa_bor_cast_binder(Rem) ->
    case (Rem =:= nil orelse Rem =:= []) of
        true -> "?";
        false ->
            Fr = al_car(Rem),
            case ((al_car(Fr) =:= 'let-bnd') orelse (al_car(Fr) =:= 'letstar-bnd')) of
                true -> al_str(xa_mac_bnd_var(al_nth(1, Fr)));
                false -> case (al_car(Fr) =:= 'par-branch') of
                    true -> ("par-let branch " ++ al_str(al_nth(1, Fr)));
                    false -> "?"
                end
            end
    end.

%% Uniqueness-table update for the cross-unit borrow masks ` ?xb <name>` the linker seeded into `globs`: a callee
%% without a local entry in `utbl0` (no XIF1 stub) gets `(bor . "!any")` slots, merged with any ` ?xu` slots
%% `utbl` already holds for it, so a caller lends rather than consumes.
xa_bor_build_ext(Ks, Globs, Funs, Utbl0, Utbl) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Utbl;
        false ->
            K = al_car(Ks),
            case (is_list(K) andalso (al_len(K) >= 6) andalso al_truthy(string_eq_at(K, 0, " ?xb "))) of
                true ->
                    Nm = al_sub(K, 5, al_len(K)),
                    Vhit = xa_sb_get(K, Globs),
                    Bmask = case (Vhit =:= nil orelse Vhit =:= []) of
                        true -> 0;
                        false -> al_cdr(Vhit)
                    end,
                    Fhit = xa_sb_get(Nm, Funs),
                    case (is_number(Bmask) andalso
                        (Bmask > 0) andalso
                        (not (Fhit =:= nil orelse Fhit =:= [])) andalso
                        al_null(xa_sb_has_p(Nm, Utbl0)) andalso
                        (al_nth(1, al_cdr(Fhit)) > 0)) of
                        true ->
                            Old = xa_sb_get_val(Nm, Utbl),
                            Pu0 = case (is_list(Old) andalso Old =/= []) of
                                true -> al_car(Old);
                                false -> nil
                            end,
                            Pu = xa_bor_mask_merge(Bmask, Pu0, 0, al_nth(1, al_cdr(Fhit)), nil),
                            Ut1 = xa_sb_put(
                                " ?has_uniq",
                                true,
                                xa_sb_put(
                                    Nm,
                                    al_cons(Pu, case (is_list(Old) andalso Old =/= []) of
                                        true -> al_cdr(Old);
                                        false -> nil
                                    end),
                                    Utbl
                                )
                            ),
                            xa_bor_build_ext(al_cdr(Ks), Globs, Funs, Utbl0, Ut1);
                        false -> xa_bor_build_ext(al_cdr(Ks), Globs, Funs, Utbl0, Utbl)
                    end;
                false -> xa_bor_build_ext(al_cdr(Ks), Globs, Funs, Utbl0, Utbl)
            end
    end.

%% Value of a `drop-shared` frame tagged `tag`: a `ubor` value assigned by `__xa_setq` escapes (`be stored by
%% assignment`), one that is the value arm of `and` / `or` stays borrowed for the enclosing join, and every other
%% dropped value is `'shared`.
xa_bor_drop(Val, Tag) ->
    case al_null(xa_bor_val_p(Val)) of
        true -> shared;
        false -> case (Tag =:= setq) of
            true -> xa_bor_err(Val, "be stored by assignment");
            false -> case (Tag =:= andor) of
                true -> Val;
                false -> shared
            end
        end
    end.

%% Value a body-less `cond` clause contributes: its test value when that is borrowed (the clause returns it), else
%% `'shared`.
xa_bor_tv(Val) ->
    case al_truthy(xa_bor_val_p(Val)) of
        true -> Val;
        false -> shared
    end.

%% Explicit-stack scan: true when any symbol inside a type tree is a borrow head, for positions such as trait method
%% signatures where a borrow may appear at no depth.
xa_bor_tree_has_loop(Stk) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> nil;
        false ->
            X = al_car(Stk),
            case (is_atom(X) andalso (not (X =:= nil orelse X =:= []))) of
                true -> case al_truthy(xa_bor_head_p(string:lowercase(al_str(X)))) of
                    true -> true;
                    false -> xa_bor_tree_has_loop(al_cdr(Stk))
                end;
                false -> case (is_list(X) andalso X =/= []) of
                    true -> xa_bor_tree_has_loop([al_car(X) | al_cons(al_cdr(X), al_cdr(Stk))]);
                    false -> xa_bor_tree_has_loop(al_cdr(Stk))
                end
            end
    end.

%% Rejects a borrow type anywhere in a trait method's parameter or return types.
xa_bor_chk_trait_sig(Ps, Ret, Mdisp, Tdisp) ->
    case al_truthy(xa_bor_tree_has_loop([Ps, Ret])) of
        true -> error(("Trait error: borrow annotation & is not supported in the signature of method " ++ (Mdisp ++ (" of trait " ++ Tdisp))));
        false -> true
    end.

%% Rejects a user type name beginning with `&` (borrow heads are reserved spellings).
xa_bor_chk_type_name(Nm) ->
    case (is_list(Nm) andalso (al_len(Nm) > 0) andalso (al_at(Nm, 0) =:= 38)) of
        true -> error("Struct error: type names may not begin with &");
        false -> true
    end.

%% The `!T` part of a uniqueness list: borrow slots become nil, and a list with no `!T` slot left becomes nil, for
%% consumers (contract pre-state copies) that only track owned parameters.
xa_bor_uniq_only(Pu) ->
    case al_null(xa_uq_any_nonnull_p(Pu)) of
        true -> nil;
        false -> xa_bor_uniq_only_loop(Pu, nil)
    end.

%% Worker of `xa-bor-uniq-only`.
xa_bor_uniq_only_loop(Pu, Acc) ->
    case (Pu =:= nil orelse Pu =:= []) of
        true -> lists:reverse(Acc);
        false ->
            xa_bor_uniq_only_loop(
                al_cdr(Pu),
                al_cons(case is_list(al_car(Pu)) of
                    true -> al_car(Pu);
                    false -> nil
                end, Acc)
            )
    end.

%% `(name . bmask)` pairs of every public function `names` whose uniqueness slots carry a borrow (`UNIQ_BORROW`).
xa_bor_collect_bexp(Names, Utbl, Acc) ->
    case ((Names =:= nil orelse Names =:= []) orelse (Utbl =:= nil orelse Utbl =:= [])) of
        true -> Acc;
        false ->
            Fname = al_car(Names),
            Uhit = begin
                H1 = xa_sb_get(Fname, Utbl),
                case (H1 =:= nil orelse H1 =:= []) of
                    true -> xa_sb_get(string:lowercase(Fname), Utbl);
                    false -> H1
                end
            end,
            Bm = case ((Uhit =:= nil orelse Uhit =:= []) orelse al_null(al_cdr(Uhit))) of
                true -> 0;
                false -> xa_bor_mask(al_car(al_cdr(Uhit)), 0, 0)
            end,
            xa_bor_collect_bexp(
                al_cdr(Names),
                Utbl,
                case (Bm > 0) of
                    true -> al_cons(al_cons(string:lowercase(Fname), Bm), Acc);
                    false -> Acc
                end
            )
    end.

%% `(name . bmask)` pairs of the ` ?xb <name>` extern borrow masks this unit's callers were checked against
%% (`UNIQ_BORROW_CHECKED`).
xa_bor_collect_bchk(Ks, Globs, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Acc;
        false ->
            K = al_car(Ks),
            case (is_list(K) andalso (al_len(K) >= 6) andalso al_truthy(string_eq_at(K, 0, " ?xb "))) of
                true ->
                    Vhit = xa_sb_get(K, Globs),
                    Bm = case (Vhit =:= nil orelse Vhit =:= []) of
                        true -> 0;
                        false -> al_cdr(Vhit)
                    end,
                    xa_bor_collect_bchk(
                        al_cdr(Ks),
                        Globs,
                        case (is_number(Bm) andalso (Bm > 0)) of
                            true -> al_cons(al_cons(al_sub(K, 5, al_len(K)), Bm), Acc);
                            false -> Acc
                        end
                    );
                false -> xa_bor_collect_bchk(al_cdr(Ks), Globs, Acc)
            end
    end.

%% Checked borrow pairs of a module (empty without globals).
xa_bor_mod_bchk(Mod) ->
    Globs = xa_cmod_xcmglobs(Mod),
    case (Globs =:= nil orelse Globs =:= []) of
        true -> nil;
        false -> xa_bor_collect_bchk(maps:keys(Globs), Globs, nil)
    end.

%% Prepends one `<tag> <name> <mask>` XAO1 line per pair (sorted by name) onto `acc`.
xa_bor_emit_lines(Tag, Pairs, Acc) ->
    case (Pairs =:= nil orelse Pairs =:= []) of
        true -> Acc;
        false ->
            P = al_car(Pairs),
            xa_bor_emit_lines(
                Tag,
                al_cdr(Pairs),
                al_cons(xa_cat5(Tag, xa_xao_esc(al_car(P)), " ", al_str(al_cdr(P)), "\n"), Acc)
            )
    end.

%% XAO1 borrow lines of a unit: `UNIQ_BORROW` for public borrowing functions, `UNIQ_BORROW_CHECKED` for checked
%% externs, each only for a non-zero mask (a borrow-free unit's XAO1 text is unchanged).
xa_bor_fmt_xao(Pubs, Mod, Acc) ->
    _Th1 = Acc,
    _Th2 = xa_bor_emit_lines(
        "UNIQ_BORROW ",
        xa_xao_sort_pairs(xa_bor_collect_bexp(Pubs, xa_cmod_utbl(Mod), nil), nil),
        _Th1
    ),
    xa_bor_emit_lines("UNIQ_BORROW_CHECKED ", xa_xao_sort_pairs(xa_bor_mod_bchk(Mod), nil), _Th2).

%% Records an imported sibling's published borrow mask under ` ?xb <name>` (from its XIF1 stub), so this unit's
%% `UNIQ_BORROW_CHECKED` names every borrow its callers relied on. A `&` at index 60 or above has no bit: the stub's
%% slot is dropped to an ordinary parameter by `xa-bor-cap60`.
xa_bor_record_xb(Name, Pu, Mod) ->
    Bm = xa_bor_mask(Pu, 0, 0),
    case (Bm > 0) of
        true ->
            xa_cmod_upd(
                Mod,
                ':globs',
                xa_sb_put((" ?xb " ++ string:lowercase(Name)), Bm, xa_cmod_xcmglobs(Mod))
            );
        false -> Mod
    end.

%% A cross-unit uniqueness list with every borrow slot at index 60 or above turned into an ordinary parameter: such a
%% borrow is never published, so a caller in another unit must consume rather than lend (sound, only less precise).
xa_bor_cap60(Pu, Idx, Acc) ->
    case (Pu =:= nil orelse Pu =:= []) of
        true -> lists:reverse(Acc);
        false ->
            xa_bor_cap60(
                al_cdr(Pu),
                (Idx + 1),
                al_cons(case ((Idx >= 60) andalso al_truthy(xa_bor_slot_p(al_car(Pu)))) of
                    true -> nil;
                    false -> al_car(Pu)
                end, Acc)
            )
    end.

%% Alias-expanded twin of `xa-bor-chk-trait-sig` over a parsed trait method record `(mlow mdisp params ret ...)`
%% (`params` as `(name . type)` pairs): Pass A runs before alias expansion, so a `(type BV (&vec i64))` alias in a
%% method signature is expanded through the trait context's alias table before the borrow ban is applied.
xa_bor_chk_trait_rec(Rec, Tdisp, Ctx) ->
    xa_bor_chk_trait_sig(
        xa_bor_exp_param_tys(al_nth(2, Rec), Ctx, nil),
        xa_tr_exp_ty(al_nth(3, Rec), nil, Ctx),
        al_nth(1, Rec),
        Tdisp
    ).

%% Alias-expanded types of `(name . type)` parameter pairs.
xa_bor_exp_param_tys(Ps, Ctx, Acc) ->
    case (not (is_list(Ps) andalso Ps =/= [])) of
        true -> lists:reverse(Acc);
        false ->
            P = al_car(Ps),
            xa_bor_exp_param_tys(
                al_cdr(Ps),
                Ctx,
                case (is_list(P) andalso P =/= []) of
                    true -> al_cons(xa_tr_exp_ty(al_cdr(P), nil, Ctx), Acc);
                    false -> Acc
                end
            )
    end.

%% 60-bit borrow mask of `fname` in uniqueness table `ut` (0 when `ut` is nil or `fname` has no `&` parameters).
xa_bor_utbl_bmask(Fname, Ut) ->
    case (Ut =:= nil orelse Ut =:= []) of
        true -> 0;
        false ->
            Uhit = xa_uq_utbl_get(Fname, Ut),
            case ((is_list(Uhit) andalso Uhit =/= []) andalso
                al_pairp(al_cdr(Uhit)) andalso
                al_pairp(al_car(al_cdr(Uhit)))) of
                true -> xa_bor_mask(al_car(al_cdr(Uhit)), 0, 0);
                false -> 0
            end
    end.

%% Returns `cmod` with cross-unit ` ?xu`/` ?xb` masks merged into its uniqueness table (a no-op when absent).
xa_bor_cmod_with_ext(Cmod) ->
    Ut0 = xa_cmod_utbl(Cmod),
    Ut1 = xa_uq_build_tbl(xa_cmod_xcmfuns(Cmod), Ut0, xa_cmod_xcmglobs(Cmod)),
    case (Ut1 =:= Ut0) of
        true -> Cmod;
        false -> xa_cmod_set_utbl(Cmod, Ut1)
    end.

%% True when `th` is a zero-arg compiler-generated `par-let` thunk `(lambda () body)`.
xa_borp_thunk_p(Th) ->
    ((is_list(Th) andalso Th =/= []) andalso
        is_atom(al_car(Th)) andalso
        (al_str(al_car(Th)) =:= "lambda") andalso
        al_pairp(al_cdr(Th)) andalso
        al_null(al_nth(1, Th)) andalso
        al_pairp(al_cdr(al_cdr(Th))) andalso
        al_null(al_cdr(al_cdr(al_cdr(Th))))).

%% True when every element of `ths` is a `(lambda () body)` thunk.
xa_borp_thunks_p(Ths) ->
    case (Ths =:= nil orelse Ths =:= []) of
        true -> true;
        false -> case al_null((is_list(Ths) andalso Ths =/= [])) of
            true -> nil;
            false -> case al_truthy(xa_borp_thunk_p(al_car(Ths))) of
                true -> xa_borp_thunks_p(al_cdr(Ths));
                false -> nil
            end
        end
    end.

%% True when `args` of `__xa_par_run` is the compiler-generated shape `((__xa_par_vec (lambda () body) ...))`.
xa_borp_shape_p(Args) ->
    case (is_list(Args) andalso Args =/= []) of
        true ->
            case al_null(al_cdr(Args)) of
                true ->
                    begin
                        V = al_car(Args),
                        case (is_list(V) andalso V =/= []) of
                            true ->
                                case is_atom(al_car(V)) of
                                    true ->
                                        case (al_str(al_car(V)) =:= "__xa_par_vec") of
                                            true ->
                                                case al_pairp(al_cdr(V)) of true -> xa_borp_thunks_p(al_cdr(V)); false -> nil end;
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

%% Extracts the list of branch body expressions from a validated `__xa_par_vec` thunk list.
xa_borp_thunk_bodies(Ths, Acc) ->
    case (Ths =:= nil orelse Ths =:= []) of
        true -> lists:reverse(Acc);
        false -> xa_borp_thunk_bodies(al_cdr(Ths), al_cons(al_nth(2, al_car(Ths)), Acc))
    end.

%% True when `kstk` contains an enclosing `par-branch` frame (lexically nested `par-let`).
xa_borp_in_branch_p(Kstk) ->
    case (Kstk =:= nil orelse Kstk =:= []) of
        true -> nil;
        false -> case (al_pairp(al_car(Kstk)) andalso (al_car(al_car(Kstk)) =:= 'par-branch')) of
            true -> true;
            false -> xa_borp_in_branch_p(al_cdr(Kstk))
        end
    end.

%% Raises one of the exact Pillar B diagnostics (B1, B2, B3, B4) for a branch index or function name.
xa_borp_err(Kind, Ctx, Vnm) ->
    error(case (Kind =:= b1) of
    true -> ("Borrow error: par-let branch " ++ (al_str(Ctx) ++ (" cannot return the borrowed variable " ++ Vnm)));
    false -> case (Kind =:= b2) of
        true -> ("Borrow error: par-let branch " ++ (al_str(Ctx) ++ (" cannot consume or update the outer unique variable " ++ (Vnm ++ "; par-let branches may only read it"))));
        false -> case (Kind =:= b3) of
            true -> ("Borrow error: par-let branch " ++ (al_str(Ctx) ++ (" cannot assign the outer variable " ++ Vnm)));
            false -> ("Borrow error: par-let in " ++ (Ctx ++ (" reads the outer unique variable " ++ (Vnm ++ ", which is not yet supported under --acr"))))
        end
    end
end).

%% Enters a compiler-generated `par-let` under the outer lambda floor, or falls back to closure capture when lexically nested.
xa_borp_eval(Args, Env, Dead, Uid, Kstk, State) ->
    case al_truthy(xa_borp_in_branch_p(Kstk)) of
        true ->
            xa_uq_eval_fn_args(
                Args,
                0,
                nil,
                "__xa_par_run",
                Env,
                Dead,
                Uid,
                al_cons(['ret-shared'], Kstk),
                State
            );
        false ->
            Bodies = xa_borp_thunk_bodies(al_cdr(al_car(Args)), nil),
            xa_uq_eval(
                al_car(Bodies),
                nil,
                Env,
                Dead,
                Uid,
                al_cons(['par-branch', 1, al_cdr(Bodies), Dead, Uid, Env], Kstk),
                State
            )
    end.

%% Rejects a `par-let` branch result that is a borrowed `ubor` or an outer `!T` owner (`vuid < floor`) with B1.
xa_borp_chk_result(I, Val, Floor) ->
    case al_truthy(xa_bor_val_p(Val)) of
        true -> xa_borp_err(b1, I, al_nth(3, Val));
        false -> case ((is_list(Val) andalso Val =/= []) andalso
            (al_car(Val) =:= uvar) andalso
            (al_nth(2, Val) < Floor)) of
            true -> xa_borp_err(b1, I, al_nth(3, Val));
            false -> true
        end
    end.

%% Finds the outer variable name bound to `target-uid` in `vars` (or `"?"` if absent).
xa_borp_uid_name(Ks, Vars, TargetUid) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> "?";
        false ->
            K = al_car(Ks),
            Ent = maps:get(K, Vars, nil),
            case ((is_list(Ent) andalso Ent =/= []) andalso (al_nth(3, Ent) =:= TargetUid)) of
                true -> K;
                false -> xa_borp_uid_name(al_cdr(Ks), Vars, TargetUid)
            end
    end.

%% Rejects any outer unique variable (`uid < floor` live before `par-let`) consumed inside branch `i` with B2.
xa_borp_outer_dead(I, Us, Stop, PreDead, Floor, Env, Found) ->
    case ((Us =:= nil orelse Us =:= []) orelse (Us =:= Stop)) of
        true ->
            case (Found =:= nil orelse Found =:= []) of
                true -> true;
                false ->
                    Vars = xa_uq_env_vars(Env),
                    xa_borp_err(
                        b2,
                        I,
                        xa_borp_uid_name(
                            case (Vars =:= nil orelse Vars =:= []) of
                                true -> nil;
                                false -> maps:keys(Vars)
                            end,
                            Vars,
                            Found
                        )
                    )
            end;
        false ->
            U = al_car(Us),
            Hit = ((U < Floor) andalso al_null(xa_uq_dead_has_p(U, PreDead))),
            xa_borp_outer_dead(
                I,
                al_cdr(Us),
                Stop,
                PreDead,
                Floor,
                Env,
                case al_truthy(Hit) of
                    true -> U;
                    false -> Found
                end
            )
    end.

%% Continuation for a `par-branch` frame: enforces B1/B2 on branch `i`, then advances to the next branch or exits with `'shared`.
xa_borp_cont(Fr, Val, Dead, Uid, Rem, State) ->
    I = al_nth(1, Fr),
    Bodies = al_nth(2, Fr),
    PreDead = al_nth(3, Fr),
    Floor = al_nth(4, Fr),
    Env = al_nth(5, Fr),
    _Rchk = xa_borp_chk_result(I, Val, Floor),
    _Dchk = xa_borp_outer_dead(I, al_cdr(Dead), al_cdr(PreDead), PreDead, Floor, Env, nil),
    case (Bodies =:= nil orelse Bodies =:= []) of
        true -> xa_uq_cont(shared, PreDead, Uid, Rem, State);
        false ->
            xa_uq_eval(
                al_car(Bodies),
                nil,
                Env,
                PreDead,
                Uid,
                al_cons(['par-branch', (I + 1), al_cdr(Bodies), PreDead, Uid, Env], Rem),
                State
            )
    end.

%% Rejects `__xa_setq` of a global (`hit` nil) or outer local (`vuid < floor`) inside any enclosing `par-branch` with B3.
xa_borp_chk_setq(Vn, Hit, Kstk) ->
    case (Kstk =:= nil orelse Kstk =:= []) of
        true -> true;
        false -> case (al_pairp(al_car(Kstk)) andalso (al_car(al_car(Kstk)) =:= 'par-branch')) of
            true -> Fr = al_car(Kstk),
            I = al_nth(1, Fr),
            Floor = al_nth(4, Fr),
            case ((Hit =:= nil orelse Hit =:= []) orelse (al_nth(3, al_cdr(Hit)) < Floor)) of
                true -> xa_borp_err(b3, I, Vn);
                false -> xa_borp_chk_setq(Vn, Hit, al_cdr(Kstk))
            end;
            false -> xa_borp_chk_setq(Vn, Hit, al_cdr(Kstk))
        end
    end.

%% Pushes every expression of `xs` paired with `uenv` onto `stk`.
xa_borp_acr_push_all(Xs, Uenv, Stk) ->
    case (not (is_list(Xs) andalso Xs =/= [])) of
        true -> Stk;
        false -> xa_borp_acr_push_all(al_cdr(Xs), Uenv, al_cons(al_cons(al_car(Xs), Uenv), Stk))
    end.

%% Pushes every clause expression list of `cond` (`cls`) paired with `uenv` onto `stk`.
xa_borp_acr_push_cond(Cls, Uenv, Stk) ->
    case (not (is_list(Cls) andalso Cls =/= [])) of
        true -> Stk;
        false ->
            Cl = al_car(Cls),
            xa_borp_acr_push_cond(
                al_cdr(Cls),
                Uenv,
                case (is_list(Cl) andalso Cl =/= []) of
                    true -> xa_borp_acr_push_all(Cl, Uenv, Stk);
                    false -> Stk
                end
            )
    end.

%% Pushes every clause body of `case` (`cls`, skipping literal datum heads) paired with `uenv` onto `stk`.
xa_borp_acr_push_case(Cls, Uenv, Stk) ->
    case (not (is_list(Cls) andalso Cls =/= [])) of
        true -> Stk;
        false ->
            Cl = al_car(Cls),
            xa_borp_acr_push_case(
                al_cdr(Cls),
                Uenv,
                case ((is_list(Cl) andalso Cl =/= []) andalso al_pairp(al_cdr(Cl))) of
                    true -> xa_borp_acr_push_all(al_cdr(Cl), Uenv, Stk);
                    false -> Stk
                end
            )
    end.

%% Shadows every symbol name in `syms` to `val` inside `uenv`.
xa_borp_acr_set_syms(Syms, Val, Uenv) ->
    case (not (is_list(Syms) andalso Syms =/= [])) of
        true -> Uenv;
        false -> xa_borp_acr_set_syms(al_cdr(Syms), Val, xa_sb_put(al_str(al_car(Syms)), Val, Uenv))
    end.

%% Shadows every binder of a `let` binding list to `nil` inside `uenv`.
xa_borp_acr_shadow_bnds(Bnds, Uenv) ->
    case (not (is_list(Bnds) andalso Bnds =/= [])) of
        true -> Uenv;
        false ->
            B = al_car(Bnds),
            xa_borp_acr_shadow_bnds(
                al_cdr(Bnds),
                case (is_list(B) andalso B =/= []) of
                    true -> xa_sb_put(al_str(xa_mac_bnd_var(B)), nil, Uenv);
                    false -> Uenv
                end
            )
    end.

%% Pushes every initializer RHS of a `let` binding list paired with `uenv` onto `stk`.
xa_borp_acr_push_rhss(Bnds, Uenv, Stk) ->
    case (not (is_list(Bnds) andalso Bnds =/= [])) of
        true -> Stk;
        false ->
            B = al_car(Bnds),
            xa_borp_acr_push_rhss(
                al_cdr(Bnds),
                Uenv,
                case ((is_list(B) andalso B =/= []) andalso al_pairp(al_cdr(B))) of
                    true -> al_cons(al_cons(al_nth(1, B), Uenv), Stk);
                    false -> Stk
                end
            )
    end.

%% Last element of a non-empty proper list, or `nil`.
xa_borp_acr_last(Xs) ->
    case (not (is_list(Xs) andalso Xs =/= [])) of
        true -> nil;
        false -> case (not al_pairp(al_cdr(Xs))) of
            true -> al_car(Xs);
            false -> xa_borp_acr_last(al_cdr(Xs))
        end
    end.

%% Pushes the result expression of each `cond` clause onto `stk` for borrow-alias propagation.
xa_borp_acr_bor_cond(Cls, Uenv, Stk) ->
    case (not (is_list(Cls) andalso Cls =/= [])) of
        true -> Stk;
        false ->
            Cl = al_car(Cls),
            xa_borp_acr_bor_cond(
                al_cdr(Cls),
                Uenv,
                case (is_list(Cl) andalso Cl =/= []) of
                    true ->
                        al_cons(al_cons(case al_pairp(al_cdr(Cl)) of
                    true -> xa_borp_acr_last(al_cdr(Cl));
                    false -> al_car(Cl)
                end, Uenv), Stk);
                    false -> Stk
                end
            )
    end.

%% Pushes the result expression of each `case` clause onto `stk` for borrow-alias propagation.
xa_borp_acr_bor_case(Cls, Uenv, Stk) ->
    case (not (is_list(Cls) andalso Cls =/= [])) of
        true -> Stk;
        false ->
            Cl = al_car(Cls),
            xa_borp_acr_bor_case(
                al_cdr(Cls),
                Uenv,
                case ((is_list(Cl) andalso Cl =/= []) andalso al_pairp(al_cdr(Cl))) of
                    true -> al_cons(al_cons(xa_borp_acr_last(al_cdr(Cl)), Uenv), Stk);
                    false -> Stk
                end
            )
    end.

%% Updates `uenv` for one `let` / `let*` binding in borrow-alias propagation (keeping `'bor` for borrowed aliases).
xa_borp_acr_bor_bnds(Bnds, BaseUenv, CurUenv, StarP) ->
    case (not (is_list(Bnds) andalso Bnds =/= [])) of
        true -> CurUenv;
        false ->
            B = al_car(Bnds),
            case (not ((is_list(B) andalso B =/= []) andalso al_pairp(al_cdr(B)))) of
                true -> xa_borp_acr_bor_bnds(al_cdr(Bnds), BaseUenv, CurUenv, StarP);
                false ->
                    Vn = al_str(xa_mac_bnd_var(B)),
                    Rhs = al_nth(1, B),
                    Lu = case al_truthy(StarP) of
                        true -> CurUenv;
                        false -> BaseUenv
                    end,
                    Isb = case (not (Lu =:= nil orelse Lu =:= [])) of
                        true ->
                            xa_borp_acr_bor_stk([al_cons(Rhs, Lu)]);
                        false -> nil
                    end,
                    xa_borp_acr_bor_bnds(
                        al_cdr(Bnds),
                        BaseUenv,
                        xa_sb_put(
                            Vn,
                            case al_truthy(Isb) of
                                true -> 'bor';
                                false -> nil
                            end,
                            CurUenv
                        ),
                        StarP
                    )
            end
    end.

%% Updates `uenv` for an `mv-let` inside borrow-alias propagation (propagating `'bor` when the producer can return a borrow).
xa_borp_acr_bor_mvlet(Vars, Prod, Uenv) ->
    Isb = case (not (Uenv =:= nil orelse Uenv =:= [])) of
        true ->
            xa_borp_acr_bor_stk([al_cons(Prod, Uenv)]);
        false -> nil
    end,
    xa_borp_acr_set_syms(
        xa_pure_param_names(Vars, nil),
        case al_truthy(Isb) of
            true -> 'bor';
            false -> nil
        end,
        Uenv
    ).

%% Explicit-stack predicate: true when `expr` can evaluate to a borrowed alias of a `'bor` variable in `uenv`.
xa_borp_acr_bor_stk(Stk) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> nil;
        false ->
            E = al_car(al_car(Stk)),
            Uenv = al_cdr(al_car(Stk)),
            Rem = al_cdr(Stk),
            case (Uenv =:= nil orelse Uenv =:= []) of
                true -> xa_borp_acr_bor_stk(Rem);
                false -> case is_atom(E) of
                    true -> case (xa_sb_get_val(al_str(E), Uenv) =:= 'bor') of
                        true -> true;
                        false -> xa_borp_acr_bor_stk(Rem)
                    end;
                    false -> case (not ((is_list(E) andalso E =/= []) andalso is_atom(al_car(E)))) of
                        true -> xa_borp_acr_bor_stk(Rem);
                        false -> Hn = al_str(al_car(E)),
                        Args = al_cdr(E),
                        case ((Hn =:= "quote") orelse
                            (Hn =:= "__xa_vec_lit") orelse
                            (Hn =:= "lambda") orelse
                            (Hn =:= "function")) of
                            true -> xa_borp_acr_bor_stk(Rem);
                            false -> case (Hn =:= "__xa_uniq") of
                                true -> case ((is_list(Args) andalso Args =/= []) andalso
                                    al_null(al_car(Args)) andalso
                                    al_pairp(al_cdr(Args))) of
                                    true -> xa_borp_acr_bor_stk(al_cons(al_cons(al_nth(1, Args), Uenv), Rem));
                                    false -> xa_borp_acr_bor_stk(Rem)
                                end;
                                false -> case ((Hn =:= "progn") orelse (Hn =:= "with-arena")) of
                                    true -> xa_borp_acr_bor_stk(
                                        case (is_list(Args) andalso Args =/= []) of
                                            true -> al_cons(al_cons(xa_borp_acr_last(Args), Uenv), Rem);
                                            false -> Rem
                                        end
                                    );
                                    false -> case (Hn =:= "if") of
                                        true -> S1 = case al_pairp(al_cdr(Args)) of
                                            true -> al_cons(al_cons(al_nth(1, Args), Uenv), Rem);
                                            false -> Rem
                                        end,
                                        S2 = case (al_pairp(al_cdr(Args)) andalso al_pairp(al_cdr(al_cdr(Args)))) of
                                            true -> al_cons(al_cons(al_nth(2, Args), Uenv), S1);
                                            false -> S1
                                        end,
                                        xa_borp_acr_bor_stk(S2);
                                        false -> case (Hn =:= "cond") of
                                            true -> xa_borp_acr_bor_stk(xa_borp_acr_bor_cond(Args, Uenv, Rem));
                                            false -> case (Hn =:= "case") of
                                                true -> xa_borp_acr_bor_stk(
                                                    case (is_list(Args) andalso Args =/= []) of
                                                        true -> xa_borp_acr_bor_case(al_cdr(Args), Uenv, Rem);
                                                        false -> Rem
                                                    end
                                                );
                                                false -> case (Hn =:= "and") of
                                                    true -> xa_borp_acr_bor_stk(
                                                        case (is_list(Args) andalso Args =/= []) of
                                                            true -> al_cons(al_cons(xa_borp_acr_last(Args), Uenv), Rem);
                                                            false -> Rem
                                                        end
                                                    );
                                                    false -> case (Hn =:= "or") of
                                                        true -> xa_borp_acr_bor_stk(xa_borp_acr_push_all(Args, Uenv, Rem));
                                                        false -> case ((Hn =:= "let") orelse (Hn =:= "let*")) of
                                                            true -> case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args))) of
                                                                true ->
                                                                    U2 = xa_borp_acr_bor_bnds(al_car(Args), Uenv, Uenv, (Hn =:= "let*")),
                                                                    xa_borp_acr_bor_stk(al_cons(al_cons(xa_borp_acr_last(al_cdr(Args)), U2), Rem));
                                                                false -> xa_borp_acr_bor_stk(Rem)
                                                            end;
                                                            false -> case (Hn =:= "mv-let") of
                                                                true -> case ((is_list(Args) andalso Args =/= []) andalso
                                                                    al_pairp(al_cdr(Args)) andalso
                                                                    al_pairp(al_cdr(al_cdr(Args)))) of
                                                                    true ->
                                                                        U2_1 = xa_borp_acr_bor_mvlet(al_car(Args), al_nth(1, Args), Uenv),
                                                                        xa_borp_acr_bor_stk(al_cons(al_cons(xa_borp_acr_last(al_cdr(al_cdr(Args))), U2_1), Rem));
                                                                    false -> xa_borp_acr_bor_stk(Rem)
                                                                end;
                                                                false -> xa_borp_acr_bor_stk(Rem)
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

%% True when `rhs` is a `(__xa_uniq non-nil ...)` unique binding wrapper.
xa_borp_acr_uniq_rhs_p(Rhs) ->
    ((is_list(Rhs) andalso Rhs =/= []) andalso
        is_atom(al_car(Rhs)) andalso
        (al_str(al_car(Rhs)) =:= "__xa_uniq") andalso
        al_pairp(al_cdr(Rhs)) andalso
        (not al_null(al_car(al_cdr(Rhs))))).

%% Ownership tag (`'uniq`, `'bor`, or `nil`) for a binding initialized by `rhs` under `uenv`.
xa_borp_acr_rhs_tag(Rhs, Uenv) ->
    case al_truthy(xa_borp_acr_uniq_rhs_p(Rhs)) of
        true -> uniq;
        false -> case ((not (Uenv =:= nil orelse Uenv =:= [])) andalso
            al_truthy(xa_borp_acr_bor_stk([al_cons(Rhs, Uenv)]))) of
            true -> 'bor';
            false -> nil
        end
    end.

%% Builds the post-binding `uenv` for a parallel `let` binding list.
xa_borp_acr_bind_let(Bnds, OuterUenv, CurUenv) ->
    case (not (is_list(Bnds) andalso Bnds =/= [])) of
        true -> CurUenv;
        false ->
            B = al_car(Bnds),
            case (not (is_list(B) andalso B =/= [])) of
                true -> xa_borp_acr_bind_let(al_cdr(Bnds), OuterUenv, CurUenv);
                false ->
                    Vn = al_str(xa_mac_bnd_var(B)),
                    Tag = case al_pairp(al_cdr(B)) of
                        true -> xa_borp_acr_rhs_tag(al_nth(1, B), OuterUenv);
                        false -> nil
                    end,
                    xa_borp_acr_bind_let(al_cdr(Bnds), OuterUenv, xa_sb_put(Vn, Tag, CurUenv))
            end
    end.

%% Pushes `let*` initializers and body with sequential `uenv` updates (`shadow-only` shadows to `nil` inside thunks).
xa_borp_acr_push_letstar(Bnds, Body, Uenv, Stk, ShadowOnly) ->
    case (not (is_list(Bnds) andalso Bnds =/= [])) of
        true -> xa_borp_acr_push_all(Body, Uenv, Stk);
        false ->
            B = al_car(Bnds),
            case (not (is_list(B) andalso B =/= [])) of
                true -> xa_borp_acr_push_letstar(al_cdr(Bnds), Body, Uenv, Stk, ShadowOnly);
                false ->
                    Vn = al_str(xa_mac_bnd_var(B)),
                    Hasr = al_pairp(al_cdr(B)),
                    Stk1 = case al_truthy(Hasr) of
                        true -> al_cons(al_cons(al_nth(1, B), Uenv), Stk);
                        false -> Stk
                    end,
                    Tag = case (al_truthy(ShadowOnly) orelse (Hasr =:= nil orelse Hasr =:= [])) of
                        true -> nil;
                        false -> xa_borp_acr_rhs_tag(al_nth(1, B), Uenv)
                    end,
                    xa_borp_acr_push_letstar(al_cdr(Bnds), Body, xa_sb_put(Vn, Tag, Uenv), Stk1, ShadowOnly)
            end
    end.

%% Explicit-stack scan over a `par-let` thunk body raising B4 on any unshadowed reference to a variable in `uenv`.
xa_borp_acr_thunk_stk(Stk, Fn) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> true;
        false ->
            E = al_car(al_car(Stk)),
            Uenv = al_cdr(al_car(Stk)),
            Rem = al_cdr(Stk),
            case (Uenv =:= nil orelse Uenv =:= []) of
                true -> xa_borp_acr_thunk_stk(Rem, Fn);
                false -> case is_atom(E) of
                    true -> case (not al_null(xa_sb_get_val(al_str(E), Uenv))) of
                        true -> xa_borp_err(b4, Fn, al_str(E));
                        false -> xa_borp_acr_thunk_stk(Rem, Fn)
                    end;
                    false -> case (not (is_list(E) andalso E =/= [])) of
                        true -> xa_borp_acr_thunk_stk(Rem, Fn);
                        false -> case (not is_atom(al_car(E))) of
                            true -> xa_borp_acr_thunk_stk(
                                al_cons(al_cons(al_car(E), Uenv), xa_borp_acr_push_all(al_cdr(E), Uenv, Rem)),
                                Fn
                            );
                            false -> Hn = al_str(al_car(E)),
                            Args = al_cdr(E),
                            case ((Hn =:= "quote") orelse (Hn =:= "__xa_vec_lit") orelse (Hn =:= "function")) of
                                true -> xa_borp_acr_thunk_stk(Rem, Fn);
                                false -> case (Hn =:= "__xa_uniq") of
                                    true -> xa_borp_acr_thunk_stk(
                                        case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args))) of
                                            true -> al_cons(al_cons(al_nth(1, Args), Uenv), Rem);
                                            false -> Rem
                                        end,
                                        Fn
                                    );
                                    false -> case (Hn =:= "let") of
                                        true -> case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args))) of
                                            true ->
                                                U2 = xa_borp_acr_shadow_bnds(al_car(Args), Uenv),
                                                S1 = xa_borp_acr_push_all(al_cdr(Args), U2, Rem),
                                                xa_borp_acr_thunk_stk(xa_borp_acr_push_rhss(al_car(Args), Uenv, S1), Fn);
                                            false -> xa_borp_acr_thunk_stk(Rem, Fn)
                                        end;
                                        false -> case (Hn =:= "let*") of
                                            true -> case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args))) of
                                                true -> xa_borp_acr_thunk_stk(xa_borp_acr_push_letstar(al_car(Args), al_cdr(Args), Uenv, Rem, true), Fn);
                                                false -> xa_borp_acr_thunk_stk(Rem, Fn)
                                            end;
                                            false -> case (Hn =:= "mv-let") of
                                                true -> case ((is_list(Args) andalso Args =/= []) andalso
                                                    al_pairp(al_cdr(Args)) andalso
                                                    al_pairp(al_cdr(al_cdr(Args)))) of
                                                    true ->
                                                        U2_1 = xa_borp_acr_set_syms(xa_pure_param_names(al_car(Args), nil), nil, Uenv),
                                                        S1_1 = xa_borp_acr_push_all(al_cdr(al_cdr(Args)), U2_1, Rem),
                                                        xa_borp_acr_thunk_stk(al_cons(al_cons(al_nth(1, Args), Uenv), S1_1), Fn);
                                                    false -> xa_borp_acr_thunk_stk(Rem, Fn)
                                                end;
                                                false -> case (Hn =:= "lambda") of
                                                    true -> case (is_list(Args) andalso Args =/= []) of
                                                        true ->
                                                            Lh = xa_parse_lambda_hdr(Args),
                                                            U2_2 = xa_borp_acr_set_syms(al_nth(1, Lh), nil, Uenv),
                                                            xa_borp_acr_thunk_stk(xa_borp_acr_push_all(al_nth(4, Lh), U2_2, Rem), Fn);
                                                        false -> xa_borp_acr_thunk_stk(Rem, Fn)
                                                    end;
                                                    false -> case (Hn =:= "case") of
                                                        true -> case (is_list(Args) andalso Args =/= []) of
                                                            true ->
                                                                xa_borp_acr_thunk_stk(
                                                                    al_cons(al_cons(al_car(Args), Uenv), xa_borp_acr_push_case(al_cdr(Args), Uenv, Rem)),
                                                                    Fn
                                                                );
                                                            false -> xa_borp_acr_thunk_stk(Rem, Fn)
                                                        end;
                                                        false -> case (Hn =:= "cond") of
                                                            true -> xa_borp_acr_thunk_stk(xa_borp_acr_push_cond(Args, Uenv, Rem), Fn);
                                                            false -> case (Hn =:= "__xa_setq") of
                                                                true -> _Chk = case ((is_list(Args) andalso Args =/= []) andalso
                                                                    is_atom(al_car(Args)) andalso
                                                                    (not al_null(xa_sb_get_val(al_str(al_car(Args)), Uenv)))) of
                                                                    true -> xa_borp_err(b4, Fn, al_str(al_car(Args)));
                                                                    false -> true
                                                                end,
                                                                xa_borp_acr_thunk_stk(
                                                                    case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args))) of
                                                                        true -> al_cons(al_cons(al_nth(1, Args), Uenv), Rem);
                                                                        false -> Rem
                                                                    end,
                                                                    Fn
                                                                );
                                                                false -> case al_truthy(xa_str_in(
                                                                    Hn,
                                                                    "progn",
                                                                    "with-arena",
                                                                    "__xa_while",
                                                                    "if",
                                                                    "and",
                                                                    "or",
                                                                    "catch-return",
                                                                    "return-val",
                                                                    "values"
                                                                )) of
                                                                    true -> xa_borp_acr_thunk_stk(xa_borp_acr_push_all(Args, Uenv, Rem), Fn);
                                                                    false -> _Hchk = case (al_null(xa_bi_alias_p(Hn)) andalso (not al_null(xa_sb_get_val(Hn, Uenv)))) of
                                                                        true -> xa_borp_err(b4, Fn, Hn);
                                                                        false -> true
                                                                    end,
                                                                    xa_borp_acr_thunk_stk(xa_borp_acr_push_all(Args, Uenv, Rem), Fn)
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

%% Checks every thunk of a `par-let` for references to outer unique/borrowed vars in `uenv`.
xa_borp_acr_chk_thunks(Ths, Uenv, Fn) ->
    case ((Ths =:= nil orelse Ths =:= []) orelse (Uenv =:= nil orelse Uenv =:= [])) of
        true -> true;
        false ->
            _Ok = xa_borp_acr_thunk_stk([al_cons(al_nth(2, al_car(Ths)), Uenv)], Fn),
            xa_borp_acr_chk_thunks(al_cdr(Ths), Uenv, Fn)
    end.

%% Explicit-stack walker over a function body or top-level form tracking `!T`/`&T` bindings and checking every `par-let`.
xa_borp_acr_walk(Stk, Fn) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> true;
        false ->
            E = al_car(al_car(Stk)),
            Uenv = al_cdr(al_car(Stk)),
            Rem = al_cdr(Stk),
            case (not (is_list(E) andalso E =/= [])) of
                true -> xa_borp_acr_walk(Rem, Fn);
                false -> case (not is_atom(al_car(E))) of
                    true -> xa_borp_acr_walk(al_cons(al_cons(al_car(E), Uenv), xa_borp_acr_push_all(al_cdr(E), Uenv, Rem)), Fn);
                    false -> Hn = al_str(al_car(E)),
                    Args = al_cdr(E),
                    case ((Hn =:= "quote") orelse (Hn =:= "__xa_vec_lit") orelse (Hn =:= "function")) of
                        true -> xa_borp_acr_walk(Rem, Fn);
                        false -> case ((Hn =:= "__xa_par_run") andalso al_truthy(xa_borp_shape_p(Args))) of
                            true -> Ths = al_cdr(al_car(Args)),
                            _Chk = xa_borp_acr_chk_thunks(Ths, Uenv, Fn),
                            Bodies = xa_borp_thunk_bodies(Ths, nil),
                            xa_borp_acr_walk(xa_borp_acr_push_all(Bodies, nil, Rem), Fn);
                            false -> case (Hn =:= "__xa_uniq") of
                                true -> xa_borp_acr_walk(
                                    case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args))) of
                                        true -> al_cons(al_cons(al_nth(1, Args), Uenv), Rem);
                                        false -> Rem
                                    end,
                                    Fn
                                );
                                false -> case (Hn =:= "let") of
                                    true -> case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args))) of
                                        true ->
                                            U2 = xa_borp_acr_bind_let(al_car(Args), Uenv, Uenv),
                                            S1 = xa_borp_acr_push_all(al_cdr(Args), U2, Rem),
                                            xa_borp_acr_walk(xa_borp_acr_push_rhss(al_car(Args), Uenv, S1), Fn);
                                        false -> xa_borp_acr_walk(Rem, Fn)
                                    end;
                                    false -> case (Hn =:= "let*") of
                                        true -> case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args))) of
                                            true -> xa_borp_acr_walk(xa_borp_acr_push_letstar(al_car(Args), al_cdr(Args), Uenv, Rem, nil), Fn);
                                            false -> xa_borp_acr_walk(Rem, Fn)
                                        end;
                                        false -> case (Hn =:= "mv-let") of
                                            true -> case ((is_list(Args) andalso Args =/= []) andalso
                                                al_pairp(al_cdr(Args)) andalso
                                                al_pairp(al_cdr(al_cdr(Args)))) of
                                                true ->
                                                    Isb = case (not (Uenv =:= nil orelse Uenv =:= [])) of
                                                        true ->
                                                            xa_borp_acr_bor_stk([al_cons(al_nth(1, Args), Uenv)]);
                                                        false -> nil
                                                    end,
                                                    U2_1 = xa_borp_acr_set_syms(
                                                        xa_pure_param_names(al_car(Args), nil),
                                                        case al_truthy(Isb) of
                                                            true -> 'bor';
                                                            false -> nil
                                                        end,
                                                        Uenv
                                                    ),
                                                    S1_1 = xa_borp_acr_push_all(al_cdr(al_cdr(Args)), U2_1, Rem),
                                                    xa_borp_acr_walk(al_cons(al_cons(al_nth(1, Args), Uenv), S1_1), Fn);
                                                false -> xa_borp_acr_walk(Rem, Fn)
                                            end;
                                            false -> case (Hn =:= "lambda") of
                                                true -> case (is_list(Args) andalso Args =/= []) of
                                                    true ->
                                                        Lh = xa_parse_lambda_hdr(Args),
                                                        xa_borp_acr_walk(xa_borp_acr_push_all(al_nth(4, Lh), nil, Rem), Fn);
                                                    false -> xa_borp_acr_walk(Rem, Fn)
                                                end;
                                                false -> case (Hn =:= "case") of
                                                    true -> case (is_list(Args) andalso Args =/= []) of
                                                        true ->
                                                            xa_borp_acr_walk(
                                                                al_cons(al_cons(al_car(Args), Uenv), xa_borp_acr_push_case(al_cdr(Args), Uenv, Rem)),
                                                                Fn
                                                            );
                                                        false -> xa_borp_acr_walk(Rem, Fn)
                                                    end;
                                                    false -> case (Hn =:= "cond") of
                                                        true -> xa_borp_acr_walk(xa_borp_acr_push_cond(Args, Uenv, Rem), Fn);
                                                        false -> case (Hn =:= "__xa_setq") of
                                                            true -> xa_borp_acr_walk(
                                                                case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args))) of
                                                                    true -> al_cons(al_cons(al_nth(1, Args), Uenv), Rem);
                                                                    false -> Rem
                                                                end,
                                                                Fn
                                                            );
                                                            false -> xa_borp_acr_walk(xa_borp_acr_push_all(Args, Uenv, Rem), Fn)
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

%% Seeds a function's `!T` and `&T` parameters into its initial ACR scan environment.
xa_borp_acr_seed_params(Params, Pu, Uenv) ->
    case ((not (is_list(Params) andalso Params =/= [])) orelse (not (is_list(Pu) andalso Pu =/= []))) of
        true -> Uenv;
        false ->
            Slot = al_car(Pu),
            Tag = case is_list(Slot) of
                true -> uniq;
                false -> case al_truthy(xa_bor_slot_p(Slot)) of
                    true -> 'bor';
                    false -> nil
                end
            end,
            U1 = case (Tag =:= nil orelse Tag =:= []) of
                true -> Uenv;
                false -> xa_sb_put(al_str(al_car(Params)), Tag, Uenv)
            end,
            xa_borp_acr_seed_params(al_cdr(Params), al_cdr(Pu), U1)
    end.

%% Scans every function body in `names` for `xa-borp-acr-scan`.
xa_borp_acr_scan_funs(Names, Funs, Utbl) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> true;
        false ->
            Fn = al_car(Names),
            Frec = xa_sb_get_val(Fn, Funs),
            case ((Frec =:= nil orelse Frec =:= []) orelse al_null(al_nth(3, Frec))) of
                true -> xa_borp_acr_scan_funs(al_cdr(Names), Funs, Utbl);
                false ->
                    Uhit = xa_uq_utbl_get(Fn, Utbl),
                    Pu = case ((Uhit =:= nil orelse Uhit =:= []) orelse al_null(al_cdr(Uhit))) of
                        true -> nil;
                        false -> al_car(al_cdr(Uhit))
                    end,
                    Uenv = xa_borp_acr_seed_params(al_nth(2, Frec), Pu, nil),
                    _Ok = xa_borp_acr_walk(xa_borp_acr_push_all(al_nth(3, Frec), Uenv, nil), Fn),
                    xa_borp_acr_scan_funs(al_cdr(Names), Funs, Utbl)
            end
    end.

%% Walks every function body and top-level form of a module for `xa-borp-acr-reject`.
xa_borp_acr_scan(Names, Funs, Utbl, Tops) ->
    _Ok = xa_borp_acr_scan_funs(Names, Funs, Utbl),
    xa_borp_acr_walk(xa_borp_acr_push_all(Tops, nil, nil), "<top-level>").

%% Pure post-preparation ACR scan rejecting any `par-let` that reads an outer `!T` or `&T` variable with B4.
%% Fast-skips modules with no unique/borrow signatures or uses; mutates nothing.
xa_borp_acr_reject(Mod) ->
    Names = xa_cmod_xcmfunord(Mod),
    Funs = xa_cmod_xcmfuns(Mod),
    Globs = xa_cmod_xcmglobs(Mod),
    Utbl = xa_uq_build_tbl(Funs, xa_cmod_utbl(Mod), Globs),
    Tops = xa_cmod_xcmtops(Mod),
    case (al_null(xa_uq_utbl_nonempty_p(Utbl)) andalso
        al_truthy(case al_truthy(xa_sb_has_p(" ?saw_uq_scan", Utbl)) of
            true -> al_null(xa_sb_has_p(" ?has_uniq_use", Utbl));
            false -> (al_null(xa_uq_scan_funs_uses_p(Names, Funs)) andalso al_null(xa_uq_scan_exprs_p(Tops)))
        end)) of
        true -> true;
        false -> xa_borp_acr_scan(Names, Funs, Utbl, Tops)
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

