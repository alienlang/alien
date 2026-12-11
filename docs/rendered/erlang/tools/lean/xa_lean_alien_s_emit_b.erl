% [Alien pure view (erlang) | 45 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xal_as_emit_stmts/4, xal_as_emit_module/2]).

%% Removes binding names declared by `let`/`let*`/`let-mv` from `scope` when scanning shadowed inner bodies.
% local
% -spec xal_as_drop_bind_names(list(any()), #{string() => integer()}) -> #{string() => integer()}.
xal_as_drop_bind_names(Bs, Scope) ->
    case (Bs =:= nil orelse Bs =:= []) of
        true -> Scope;
        false ->
            B = al_car(Bs),
            xal_as_drop_bind_names(
                al_cdr(Bs),
                case ((is_list(B) andalso B =/= []) andalso is_atom(al_car(B))) of
                    true ->
                        Nm = al_str(al_car(B)),
                        case maps:is_key(Nm, Scope) of
                            true -> maps:remove(Nm, Scope);
                            false -> Scope
                        end;
                    false -> Scope
                end
            )
    end.

%% Collects ordered distinct outer lexical `lid`s assigned by `set!` in a statement list, respecting shadowing.
% local
% -spec xal_as_assigned_lids_loop(list(any()), #{string() => integer()}, #{integer() => boolean()}, list(integer())) -> {list(integer()), #{integer() => boolean()}}.
xal_as_assigned_lids_loop(Stmts, Scope, Seen, Acc) ->
    case (Stmts =:= nil orelse Stmts =:= []) of
        true -> al_cons(Acc, Seen);
        false ->
            S = al_car(Stmts),
            Rest = al_cdr(Stmts),
            case (not ((is_list(S) andalso S =/= []) andalso is_atom(al_car(S)))) of
                true -> xal_as_assigned_lids_loop(Rest, Scope, Seen, Acc);
                false ->
                    Op = al_car(S),
                    case (Op =:= 'set!') of
                        true -> Nm = al_str(al_nth(1, S)),
                        Lid = al_map_get_or(Scope, Nm, -1),
                        case ((Lid >= 0) andalso (not maps:is_key(Lid, Seen))) of
                            true -> xal_as_assigned_lids_loop(Rest, Scope, al_put(Seen, Lid, true), al_cons(Lid, Acc));
                            false -> xal_as_assigned_lids_loop(Rest, Scope, Seen, Acc)
                        end;
                        false -> case ((Op =:= 'let') orelse (Op =:= 'let*')) of
                            true -> Sc1 = xal_as_drop_bind_names(al_nth(1, S), Scope),
                            R1 = xal_as_assigned_lids_loop(al_cdr(al_cdr(S)), Sc1, Seen, Acc),
                            xal_as_assigned_lids_loop(Rest, Scope, al_cdr(R1), al_car(R1));
                            false -> case (Op =:= 'let-mv') of
                                true -> Sc1_1 = xal_as_drop_bind_names(al_nth(1, S), Scope),
                                R1_1 = xal_as_assigned_lids_loop(al_cdr(al_cdr(al_cdr(S))), Sc1_1, Seen, Acc),
                                xal_as_assigned_lids_loop(Rest, Scope, al_cdr(R1_1), al_car(R1_1));
                                false -> case (Op =:= 'if') of
                                    true -> R1_2 = xal_as_assigned_lids_loop([al_nth(2, S)], Scope, Seen, Acc),
                                    R2 = case (xal_proper_list_len(S) =:= 4) of
                                        true -> xal_as_assigned_lids_loop([al_nth(3, S)], Scope, al_cdr(R1_2), al_car(R1_2));
                                        false -> R1_2
                                    end,
                                    xal_as_assigned_lids_loop(Rest, Scope, al_cdr(R2), al_car(R2));
                                    false -> case (Op =:= while) of
                                        true -> R1_3 = xal_as_assigned_lids_loop(al_cdr(al_cdr(S)), Scope, Seen, Acc),
                                        xal_as_assigned_lids_loop(Rest, Scope, al_cdr(R1_3), al_car(R1_3));
                                        false -> case (Op =:= progn) of
                                            true -> R1_4 = xal_as_assigned_lids_loop(al_cdr(S), Scope, Seen, Acc),
                                            xal_as_assigned_lids_loop(Rest, Scope, al_cdr(R1_4), al_car(R1_4));
                                            false -> xal_as_assigned_lids_loop(Rest, Scope, Seen, Acc)
                                        end
                                    end
                                end
                            end
                        end
                    end
            end
    end.

%% Returns ordered list of outer lexical `lid`s assigned by `set!` in `stmts`.
% local
% -spec xal_as_assigned_lids(list(any()), #{string() => integer()}) -> list(integer()).
xal_as_assigned_lids(Stmts, Scope) ->
    lists:reverse(al_car(xal_as_assigned_lids_loop(Stmts, Scope, #{}, nil))).

%% Returns true if `stmts` contains a `(break)` outside any nested `(while ...)`.
% local
% -spec xal_as_has_break_p(list(any())) -> boolean().
xal_as_has_break_p(Stmts) ->
    case (Stmts =:= nil orelse Stmts =:= []) of
        true -> nil;
        false ->
            S = al_car(Stmts),
            case (not ((is_list(S) andalso S =/= []) andalso is_atom(al_car(S)))) of
                true -> xal_as_has_break_p(al_cdr(Stmts));
                false ->
                    Op = al_car(S),
                    case (Op =:= break) of
                        true -> true;
                        false -> case (Op =:= while) of
                            true -> xal_as_has_break_p(al_cdr(Stmts));
                            false -> case ((Op =:= 'let') orelse (Op =:= 'let*')) of
                                true -> case xal_as_has_break_p(al_cdr(al_cdr(S))) of
                                    AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                    _ ->
                                        xal_as_has_break_p(al_cdr(Stmts))
                                end;
                                false -> case (Op =:= 'let-mv') of
                                    true -> case xal_as_has_break_p(al_cdr(al_cdr(al_cdr(S)))) of
                                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                        _ ->
                                            xal_as_has_break_p(al_cdr(Stmts))
                                    end;
                                    false -> case (Op =:= 'if') of
                                        true -> case xal_as_has_break_p([al_nth(2, S)]) of
                                            AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                                            _ ->
                                                case case (xal_proper_list_len(S) =:= 4) of
                                                    true ->
                                                        xal_as_has_break_p([al_nth(3, S)]);
                                                    false -> nil
                                                end of
                                                    AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                                    _ ->
                                                        xal_as_has_break_p(al_cdr(Stmts))
                                                end
                                        end;
                                        false -> case (Op =:= progn) of
                                            true -> case xal_as_has_break_p(al_cdr(S)) of
                                                AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5;
                                                _ ->
                                                    xal_as_has_break_p(al_cdr(Stmts))
                                            end;
                                            false -> xal_as_has_break_p(al_cdr(Stmts))
                                        end
                                    end
                                end
                            end
                        end
                    end
            end
    end.

%% Returns true if `stmt` definitely exits via `return` or `break` on all control-flow paths.
% local
% -spec xal_as_stmt_exits_p(any()) -> boolean().
xal_as_stmt_exits_p(S) ->
    case (not ((is_list(S) andalso S =/= []) andalso is_atom(al_car(S)))) of
        true -> nil;
        false ->
            Op = al_car(S),
            case ((Op =:= return) orelse (Op =:= break)) of
                true -> true;
                false -> case ((Op =:= 'if') andalso (xal_proper_list_len(S) =:= 4)) of
                    true -> case al_truthy(xal_as_stmt_exits_p(al_nth(2, S))) of
                        true ->
                            xal_as_stmt_exits_p(al_nth(3, S));
                        false -> nil
                    end;
                    false -> case ((Op =:= 'let') orelse (Op =:= 'let*')) of
                        true -> xal_as_stmts_exit_p(al_cdr(al_cdr(S)));
                        false -> case (Op =:= 'let-mv') of
                            true -> xal_as_stmts_exit_p(al_cdr(al_cdr(al_cdr(S))));
                            false -> case (Op =:= progn) of
                                true -> xal_as_stmts_exit_p(al_cdr(S));
                                false -> nil
                            end
                        end
                    end
                end
            end
    end.

%% Returns true if any statement in `stmts` definitely exits before falling through.
% local
% -spec xal_as_stmts_exit_p(list(any())) -> boolean().
xal_as_stmts_exit_p(Stmts) ->
    case (Stmts =:= nil orelse Stmts =:= []) of
        true -> nil;
        false ->
            case xal_as_stmt_exits_p(al_car(Stmts)) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    xal_as_stmts_exit_p(al_cdr(Stmts))
            end
    end.

%% Returns true if any expression or statement in worklist `wl` invokes an `io-active-p` op or `uses-io` callee.
% local
% -spec xal_as_uses_oracle_p(list(any()), list()) -> boolean().
xal_as_uses_oracle_p(Wl, Ectx) ->
    case (Wl =:= nil orelse Wl =:= []) of
        true -> nil;
        false ->
            X = al_car(Wl),
            Rest = al_cdr(Wl),
            case (not ((is_list(X) andalso X =/= []) andalso
                al_truthy(xal_proper_list_p(X)) andalso
                is_atom(al_car(X)))) of
                true -> xal_as_uses_oracle_p(Rest, Ectx);
                false ->
                    Op = al_car(X),
                    case al_truthy(xal_as_io_active_p(Op, al_at(Ectx, 3), al_at(Ectx, 4))) of
                        true -> true;
                        false -> case (Op =:= 'call-leaf') of
                            true -> Cal = maps:get(al_str(al_nth(1, X)), al_at(Ectx, 2), nil),
                            case al_truthy(al_at(Cal, 4)) of
                                true -> true;
                                false -> xal_as_uses_oracle_p(xal_append_fast(al_cdr(al_cdr(X)), Rest), Ectx)
                            end;
                            false -> case ((Op =:= 'let') orelse (Op =:= 'let*')) of
                                true -> xal_as_uses_oracle_p(
                                    xal_as_push_let_inits(al_nth(1, X), xal_append_fast(al_cdr(al_cdr(X)), Rest)),
                                    Ectx
                                );
                                false -> case (Op =:= 'let-mv') of
                                    true -> true;
                                    false -> xal_as_uses_oracle_p(xal_append_fast(al_cdr(X), Rest), Ectx)
                                end
                            end
                        end
                    end
            end
    end.

%% Builds a membership map `lid -> t` for a list of `lid`s.
% local
% -spec xal_as_lid_set(list(integer()), #{integer() => boolean()}) -> #{integer() => boolean()}.
xal_as_lid_set(Lids, Acc) ->
    case (Lids =:= nil orelse Lids =:= []) of
        true -> Acc;
        false -> xal_as_lid_set(al_cdr(Lids), al_put(Acc, al_car(Lids), true))
    end.

%% Collects all symbol names occurring anywhere inside forms `wl` into a set for conservative outer-ref filtering.
% local
% -spec xal_as_collect_syms(list(any()), #{string() => boolean()}) -> #{string() => boolean()}.
xal_as_collect_syms(Wl, Acc) ->
    case (Wl =:= nil orelse Wl =:= []) of
        true -> Acc;
        false ->
            X = al_car(Wl),
            Rest = al_cdr(Wl),
            case is_atom(X) of
                true -> xal_as_collect_syms(Rest, al_put(Acc, al_str(X), true));
                false -> case (is_list(X) andalso X =/= []) of
                    true -> xal_as_collect_syms([al_car(X) | al_cons(al_cdr(X), Rest)], Acc);
                    false -> xal_as_collect_syms(Rest, Acc)
                end
            end
    end.

%% Collects outer read-only scalar `(cons 'scalar lid)` and slice `(cons 'slice snm)` bindings referenced by a loop.
% local
% -spec xal_as_loop_outer_refs(#{string() => integer()}, #{string() => string()}, #{integer() => boolean()}, #{string() => boolean()}) -> list({atom(), any()}).
xal_as_loop_outer_refs(Scope, RoSlices, MutSet, Syms) ->
    Sks = maps:keys(Scope),
    ScRefs = xal_as_filter_sc_refs(Sks, Scope, MutSet, Syms, #{}, nil),
    SlRefs = xal_as_filter_sl_refs(maps:keys(RoSlices), Syms, nil),
    xal_append_fast(ScRefs, SlRefs).

%% Filters outer read-only scalar `lid`s referenced in `syms`.
% local
% -spec xal_as_filter_sc_refs(list(string()), #{string() => integer()}, #{integer() => boolean()}, #{string() => boolean()}, #{integer() => boolean()}, list({atom(), any()})) -> list({atom(), any()}).
xal_as_filter_sc_refs(Ks, Scope, MutSet, Syms, Seen, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Nm = al_car(Ks),
            Lid = maps:get(Nm, Scope, nil),
            case (maps:is_key(Nm, Syms) andalso
                (not maps:is_key(Lid, MutSet)) andalso
                (not maps:is_key(Lid, Seen))) of
                true ->
                    xal_as_filter_sc_refs(
                        al_cdr(Ks),
                        Scope,
                        MutSet,
                        Syms,
                        al_put(Seen, Lid, true),
                        al_cons(al_cons(scalar, Lid), Acc)
                    );
                false -> xal_as_filter_sc_refs(al_cdr(Ks), Scope, MutSet, Syms, Seen, Acc)
            end
    end.

%% Filters outer read-only slice names referenced in `syms`.
% local
% -spec xal_as_filter_sl_refs(list(string()), #{string() => boolean()}, list({atom(), any()})) -> list({atom(), any()}).
xal_as_filter_sl_refs(Ks, Syms, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Nm = al_car(Ks),
            xal_as_filter_sl_refs(
                al_cdr(Ks),
                Syms,
                case maps:is_key(Nm, Syms) of
                    true -> al_cons(al_cons(slice, Nm), Acc);
                    false -> Acc
                end
            )
    end.

%% Collects current Lean variable strings for a list of `lid`s from `est.vals`.
% local
% -spec xal_as_lid_vars(list(integer()), #{integer() => string()}, list(string())) -> list(string()).
xal_as_lid_vars(Lids, Vals, Acc) ->
    case (Lids =:= nil orelse Lids =:= []) of
        true -> lists:reverse(Acc);
        false -> xal_as_lid_vars(al_cdr(Lids), Vals, al_cons(maps:get(al_car(Lids), Vals, nil), Acc))
    end.

%% Builds a list of `"Word"` type strings matching the length of `lids`.
% local
% -spec xal_as_word_types(list(integer()), list(string())) -> list(string()).
xal_as_word_types(Lids, Acc) ->
    case (Lids =:= nil orelse Lids =:= []) of
        true -> Acc;
        false -> xal_as_word_types(al_cdr(Lids), al_cons("Word", Acc))
    end.

%% Allocates fresh Lean variable names for every `lid` in `lids`, returning `(vec vars-list new-vals est')`.
% local
% -spec xal_as_fresh_lids(list(integer()), #{integer() => string()}, list(), list(string())) -> list().
xal_as_fresh_lids(Lids, Vals, Est, Acc) ->
    case (Lids =:= nil orelse Lids =:= []) of
        true -> al_vec([lists:reverse(Acc), Vals, Est]);
        false ->
            Fv = xal_as_fresh_var("lv", Est),
            xal_as_fresh_lids(
                al_cdr(Lids),
                al_put(Vals, al_car(Lids), al_car(Fv)),
                al_cdr(Fv),
                al_cons(al_car(Fv), Acc)
            )
    end.

%% Emits a return expression `v` with MutState `ms` in the active control-flow `mode`.
% local
% -spec xal_as_emit_ret_val(string(), string(), list()) -> string().
xal_as_emit_ret_val(V, Ms, Mode) ->
    K = al_at(Mode, 0),
    case (K =:= fn) of
        true -> ("SRes.ok " ++ V ++ " " ++ Ms);
        false -> case (K =:= loop) of
            true -> ("SRes.ok (Flow.ret " ++ V ++ ") " ++ Ms);
            false -> case (K =:= 'join-brk') of
                true -> ("SRes.ok (Flow.ret (Flow.ret " ++ V ++ ")) " ++ Ms);
                false -> ("SRes.ok (Flow.ret " ++ V ++ ") " ++ Ms)
            end
        end
    end.

%% Emits a break exit with loop state `ls` and MutState `ms` in the active control-flow `mode`.
% local
% -spec xal_as_emit_break_val(string(), string(), list()) -> string().
xal_as_emit_break_val(Ls, Ms, Mode) ->
    case (al_at(Mode, 0) =:= 'join-brk') of
        true -> ("SRes.ok (Flow.ret (Flow.next " ++ Ls ++ ")) " ++ Ms);
        false -> ("SRes.ok (Flow.next " ++ Ls ++ ") " ++ Ms)
    end.

%% Emits the fallthrough exit at the end of a statement sequence for the active `mode`.
% local
% -spec xal_as_emit_fallthrough(list(), list(), list()) -> {string(), list()}.
xal_as_emit_fallthrough(Ectx, Est, Mode) ->
    K = al_at(Mode, 0),
    Ms = xal_as_pack_ms(al_at(Ectx, 5), al_at(Est, 4)),
    case (K =:= loop) of
        true -> Lfn = al_at(Mode, 1),
        Fvar = al_at(Mode, 2),
        UseIo = al_at(Mode, 3),
        InvArgs = al_at(Mode, 4),
        Mlids = al_at(Mode, 5),
        Mvars = xal_as_lid_vars(Mlids, al_at(Est, 3), nil),
        Msvars = xal_as_live_vars(al_at(Ectx, 5), al_at(Est, 4), nil),
        A0 = case al_truthy(UseIo) of
            true -> [Fvar | al_cons("oracle", InvArgs)];
            false -> al_cons(Fvar, InvArgs)
        end,
        AllArgs = xal_append_fast(A0, xal_append_fast(Mvars, Msvars)),
        al_cons((Lfn ++ " " ++ xal_join(AllArgs, " ")), Est);
        false -> case ((K =:= join) orelse (K =:= 'join-brk')) of
            true -> Jv = xal_as_tuple_val(xal_as_lid_vars(al_at(Mode, 1), al_at(Est, 3), nil)),
            al_cons(("SRes.ok (Flow.next " ++ Jv ++ ") " ++ Ms), Est);
            false -> al_cons(("SRes.trap " ++ Ms), Est)
        end
    end.

%% Evaluates parallel `let` initializers in `outer-est`, then binds all fresh `lid`s simultaneously.
% local
% -spec xal_as_emit_let_inits(list(any()), list(), #{string() => integer()}, list(), list(list()), list({string(), string()})) -> list().
xal_as_emit_let_inits(Bs, Ectx, OuterScope, Est, Steps, Inits) ->
    case (Bs =:= nil orelse Bs =:= []) of
        true -> al_vec([lists:reverse(Inits), Est, Steps]);
        false ->
            B = al_car(Bs),
            Nm = al_str(al_car(B)),
            R = xal_as_emit_expr(al_nth(2, B), Ectx, xal_as_replace_scope(Est, OuterScope), Steps),
            Fv = xal_as_fresh_var(xal_as_var_base(Nm), al_at(R, 1)),
            Step = al_vec(['let-val', al_car(Fv), "Word", al_at(R, 0)]),
            xal_as_emit_let_inits(
                al_cdr(Bs),
                Ectx,
                OuterScope,
                al_cdr(Fv),
                al_cons(Step, al_at(R, 2)),
                al_cons(al_cons(Nm, al_car(Fv)), Inits)
            )
    end.

%% Applies collected `(src-nm . lean-var)` pairs to `est` to create the body scope of parallel `let`.
% local
% -spec xal_as_apply_let_binds(list({string(), string()}), list()) -> list().
xal_as_apply_let_binds(Inits, Est) ->
    case (Inits =:= nil orelse Inits =:= []) of
        true -> Est;
        false ->
            xal_as_apply_let_binds(
                al_cdr(Inits),
                xal_as_bind_scalar(Est, al_car(al_car(Inits)), al_cdr(al_car(Inits)))
            )
    end.

%% Evaluates sequential `let*` bindings left-to-right, extending `est` after each binding.
% local
% -spec xal_as_emit_letstar_binds(list(any()), list(), list(), list(list())) -> {list(), list(list())}.
xal_as_emit_letstar_binds(Bs, Ectx, Est, Steps) ->
    case (Bs =:= nil orelse Bs =:= []) of
        true -> al_cons(Est, Steps);
        false ->
            B = al_car(Bs),
            Nm = al_str(al_car(B)),
            R = xal_as_emit_expr(al_nth(2, B), Ectx, Est, Steps),
            Fv = xal_as_fresh_var(xal_as_var_base(Nm), al_at(R, 1)),
            E2 = xal_as_bind_scalar(al_cdr(Fv), Nm, al_car(Fv)),
            Step = al_vec(['let-val', al_car(Fv), "Word", al_at(R, 0)]),
            xal_as_emit_letstar_binds(al_cdr(Bs), Ectx, E2, al_cons(Step, al_at(R, 2)))
    end.

%% Emits a `let-mv` multi-value ISA binding step (`x64-cpuid`, `x64-rdrand`, `x64-rdseed`, `a64-rndr`, `a64-rndrrs`).
% local
% -spec xal_as_emit_let_mv(list(any()), list(any()), list(), list(), list(list())) -> {list(), list(list())}.
xal_as_emit_let_mv(Bs, Mve, Ectx, Est, Steps) ->
    Op = al_car(Mve),
    Ar = xal_as_emit_expr_list(al_cdr(Mve), Ectx, Est, Steps, nil),
    Avals = al_at(Ar, 0),
    E1 = al_at(Ar, 1),
    St1 = al_at(Ar, 2),
    IoCur = maps:get("io", al_at(E1, 4), nil),
    OpS = case (Op =:= 'x64-cpuid') of
        true -> ("(IoOp.x64Cpuid " ++ al_nth(0, Avals) ++ " " ++ al_nth(1, Avals) ++ ")");
        false -> case (Op =:= 'x64-rdrand') of
            true -> "IoOp.x64Rdrand";
            false -> case (Op =:= 'x64-rdseed') of
                true -> "IoOp.x64Rdseed";
                false -> case (Op =:= 'a64-rndr') of
                    true -> "IoOp.a64Rndr";
                    false -> "IoOp.a64Rndrrs"
                end
            end
        end
    end,
    Helper = case (Op =:= 'x64-cpuid') of
        true -> "sIsaQuad";
        false -> "sIsaPair"
    end,
    Br = xal_as_alloc_mv_vars(Bs, E1, nil),
    Bvars = al_car(Br),
    E2 = al_cdr(Br),
    Nio = xal_as_fresh_var("io", E2),
    E3 = xal_as_set_live(al_cdr(Nio), "io", al_car(Nio)),
    Rhs = (Helper ++ " oracle " ++ OpS ++ " " ++ IoCur),
    TupVar = xal_as_fresh_var("mv", E3),
    E4 = al_cdr(TupVar),
    SCall = al_vec(['let-tuple', [al_car(TupVar), al_car(Nio)], Rhs]),
    SUnp = al_vec(['let-tuple', Bvars, al_car(TupVar)]),
    [E4 | [SUnp | al_cons(SCall, St1)]].

%% Allocates fresh Lean vars and binds `lid`s for `(let-mv ((nm i64) ...) ...)`.
% local
% -spec xal_as_alloc_mv_vars(list(any()), list(), list(string())) -> {list(string()), list()}.
xal_as_alloc_mv_vars(Bs, Est, Acc) ->
    case (Bs =:= nil orelse Bs =:= []) of
        true -> al_cons(lists:reverse(Acc), Est);
        false ->
            Nm = al_str(al_car(al_car(Bs))),
            Fv = xal_as_fresh_var(xal_as_var_base(Nm), Est),
            E1 = xal_as_bind_scalar(al_cdr(Fv), Nm, al_car(Fv)),
            xal_as_alloc_mv_vars(al_cdr(Bs), E1, al_cons(al_car(Fv), Acc))
    end.

%% Emits a list of `i64` argument expressions left-to-right, returning `(vec vals-list est' steps')`.
% local
% -spec xal_as_emit_expr_list(list(any()), list(), list(), list(list()), list(string())) -> list().
xal_as_emit_expr_list(Xs, Ectx, Est, Steps, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> al_vec([lists:reverse(Acc), Est, Steps]);
        false ->
            R = xal_as_emit_expr(al_car(Xs), Ectx, Est, Steps),
            xal_as_emit_expr_list(al_cdr(Xs), Ectx, al_at(R, 1), al_at(R, 2), al_cons(al_at(R, 0), Acc))
    end.

%% Emits a void ISA statement (`a64-msr!`, `x64-out*!`, `x64-wrmsr!`, cache maintenance, AArch64 barriers).
% local
% -spec xal_as_emit_isa_stmt(list(any()), atom(), list(), list(), list(list())) -> {list(), list(list())}.
xal_as_emit_isa_stmt(S, Op, Ectx, Est, Steps) ->
    R = case (Op =:= 'a64-msr!') of
        true -> Si = xal_as_sysreg_info(al_str(al_nth(1, S))),
        Sr = case (Si =:= nil orelse Si =:= []) of
            true -> "";
            false -> al_car(Si)
        end,
        Rv = xal_as_emit_expr(al_nth(2, S), Ectx, Est, Steps),
        al_vec([("(IoOp.a64Msr \"" ++ Sr ++ "\" " ++ al_at(Rv, 0) ++ ")"), al_at(Rv, 1), al_at(Rv, 2)]);
        false -> case ((Op =:= 'x64-out8!') orelse
            (Op =:= 'x64-out16!') orelse
            (Op =:= 'x64-out32!') orelse
            (Op =:= 'x64-wrmsr!')) of
            true -> R1 = xal_as_emit_expr(al_nth(1, S), Ectx, Est, Steps),
            R2 = xal_as_emit_expr(al_nth(2, S), Ectx, al_at(R1, 1), al_at(R1, 2)),
            Ops = case (Op =:= 'x64-out8!') of
                true -> ("(IoOp.x64Out 1 " ++ al_at(R1, 0) ++ " " ++ al_at(R2, 0) ++ ")");
                false -> case (Op =:= 'x64-out16!') of
                    true -> ("(IoOp.x64Out 2 " ++ al_at(R1, 0) ++ " " ++ al_at(R2, 0) ++ ")");
                    false -> case (Op =:= 'x64-out32!') of
                        true -> ("(IoOp.x64Out 4 " ++ al_at(R1, 0) ++ " " ++ al_at(R2, 0) ++ ")");
                        false -> ("(IoOp.x64Wrmsr " ++ al_at(R1, 0) ++ " " ++ al_at(R2, 0) ++ ")")
                    end
                end
            end,
            al_vec([Ops, al_at(R2, 1), al_at(R2, 2)]);
            false -> case ((Op =:= 'a64-dc-cvac') orelse (Op =:= 'a64-dc-civac') orelse (Op =:= 'a64-ic-ivau')) of
                true -> R1_1 = xal_as_emit_expr(al_nth(1, S), Ectx, Est, Steps),
                Ctor = case (Op =:= 'a64-dc-cvac') of
                    true -> "IoOp.a64DcCvac";
                    false -> case (Op =:= 'a64-dc-civac') of
                        true -> "IoOp.a64DcCivac";
                        false -> "IoOp.a64IcIvau"
                    end
                end,
                al_vec([("(" ++ Ctor ++ " " ++ al_at(R1_1, 0) ++ ")"), al_at(R1_1, 1), al_at(R1_1, 2)]);
                false -> Ctor_1 = case (Op =:= 'a64-dsb-sy') of
                    true -> "IoOp.a64DsbSy";
                    false -> case (Op =:= 'a64-dsb-ish') of
                        true -> "IoOp.a64DsbIsh";
                        false -> case (Op =:= 'a64-dsb-ishst') of
                            true -> "IoOp.a64DsbIshst";
                            false -> "IoOp.a64Isb"
                        end
                    end
                end,
                al_vec([Ctor_1, Est, Steps])
            end
        end
    end,
    E1 = al_at(R, 1),
    St1 = al_at(R, 2),
    IoCur = maps:get("io", al_at(E1, 4), nil),
    Nio = xal_as_fresh_var("io", E1),
    E2 = xal_as_set_live(al_cdr(Nio), "io", al_car(Nio)),
    Step = al_vec(['let-val', al_car(Nio), "IoEnv σ", ("sIsaVoid oracle " ++ al_at(R, 0) ++ " " ++ IoCur)]),
    [E2 | al_cons(Step, St1)].

%% Emits a memory-write, MMIO-write, atomic, or fence statement, returning `(cons est' steps')`.
% local
% -spec xal_as_emit_mem_stmt(list(any()), atom(), list(), list(), list(list())) -> {list(), list(list())}.
xal_as_emit_mem_stmt(S, Op, Ectx, Est, Steps) ->
    case ((Op =:= 'put!') orelse
        (Op =:= 'put-u16!') orelse
        (Op =:= 'put-u32!') orelse
        (Op =:= 'put-u64!')) of
        true -> W = case (Op =:= 'put!') of
            true -> 1;
            false -> case (Op =:= 'put-u16!') of
                true -> 2;
                false -> case (Op =:= 'put-u32!') of
                    true -> 4;
                    false -> 8
                end
            end
        end,
        Snm = al_str(al_nth(1, S)),
        Ri = xal_as_emit_expr(al_nth(2, S), Ectx, Est, Steps),
        Rv = xal_as_emit_expr(al_nth(3, S), Ectx, al_at(Ri, 1), al_at(Ri, 2)),
        E1 = al_at(Rv, 1),
        Svar = xal_as_slice_cur_var(Snm, Ectx, E1),
        Ms = xal_as_pack_ms(al_at(Ectx, 5), al_at(E1, 4)),
        Ns = xal_as_fresh_var(xal_as_var_base(Snm), E1),
        E2 = xal_as_set_live(al_cdr(Ns), Snm, al_car(Ns)),
        Step = al_vec([
            'opt-val',
            al_car(Ns),
            ("Slice.store " ++ al_str(W) ++ " " ++ Svar ++ " " ++ al_at(Ri, 0) ++ " " ++ al_at(Rv, 0)),
            Ms
        ]),
        [E2 | al_cons(Step, al_at(Rv, 2))];
        false -> case (Op =:= 'field-put!') of
            true -> Srec = maps:get(al_str(al_nth(1, S)), al_at(Ectx, 1), nil),
            Frec = maps:get(al_str(al_nth(2, S)), al_at(Srec, 5), nil),
            Snm_1 = al_str(al_nth(3, S)),
            Ri_1 = xal_as_emit_expr(al_nth(4, S), Ectx, Est, Steps),
            Rv_1 = xal_as_emit_expr(al_nth(5, S), Ectx, al_at(Ri_1, 1), al_at(Ri_1, 2)),
            E1_1 = al_at(Rv_1, 1),
            Svar_1 = xal_as_slice_cur_var(Snm_1, Ectx, E1_1),
            Ms_1 = xal_as_pack_ms(al_at(Ectx, 5), al_at(E1_1, 4)),
            Ns_1 = xal_as_fresh_var(xal_as_var_base(Snm_1), E1_1),
            E2_1 = xal_as_set_live(al_cdr(Ns_1), Snm_1, al_car(Ns_1)),
            Expr = ("Slice.fieldStore " ++ al_str(al_at(Frec, 1)) ++ " " ++ al_str(al_at(Frec, 2)) ++ " " ++ Svar_1 ++ " " ++ al_at(Ri_1, 0) ++ " " ++ al_at(Rv_1, 0)),
            Step_1 = al_vec(['opt-val', al_car(Ns_1), Expr, Ms_1]),
            [E2_1 | al_cons(Step_1, al_at(Rv_1, 2))];
            false -> case ((Op =:= 'mmio-put-u8!') orelse
                (Op =:= 'mmio-put-u16!') orelse
                (Op =:= 'mmio-put-u32!') orelse
                (Op =:= 'mmio-put-u64!')) of
                true -> W_1 = case (Op =:= 'mmio-put-u8!') of
                    true -> 1;
                    false -> case (Op =:= 'mmio-put-u16!') of
                        true -> 2;
                        false -> case (Op =:= 'mmio-put-u32!') of
                            true -> 4;
                            false -> 8
                        end
                    end
                end,
                Snm_2 = al_str(al_nth(1, S)),
                Ri_2 = xal_as_emit_expr(al_nth(2, S), Ectx, Est, Steps),
                Rv_2 = xal_as_emit_expr(al_nth(3, S), Ectx, al_at(Ri_2, 1), al_at(Ri_2, 2)),
                E1_2 = al_at(Rv_2, 1),
                Svar_2 = xal_as_slice_cur_var(Snm_2, Ectx, E1_2),
                Ms_2 = xal_as_pack_ms(al_at(Ectx, 5), al_at(E1_2, 4)),
                case (al_at(Ectx, 3) =:= "trace") of
                    true ->
                        IoCur = maps:get("io", al_at(E1_2, 4), nil),
                        Nio = xal_as_fresh_var("io", E1_2),
                        E2_2 = xal_as_set_live(al_cdr(Nio), "io", al_car(Nio)),
                        Expr_1 = ("Slice.mmioStore " ++ al_str(W_1) ++ " oracle " ++ Svar_2 ++ " " ++ al_at(Ri_2, 0) ++ " " ++ al_at(Rv_2, 0) ++ " " ++ IoCur),
                        Step_2 = al_vec(['opt-val', al_car(Nio), Expr_1, Ms_2]),
                        [E2_2 | al_cons(Step_2, al_at(Rv_2, 2))];
                    false ->
                        Ns_2 = xal_as_fresh_var(xal_as_var_base(Snm_2), E1_2),
                        E2_3 = xal_as_set_live(al_cdr(Ns_2), Snm_2, al_car(Ns_2)),
                        Expr_2 = ("Slice.mmioStoreRam " ++ al_str(W_1) ++ " " ++ Svar_2 ++ " " ++ al_at(Ri_2, 0) ++ " " ++ al_at(Rv_2, 0)),
                        Step_3 = al_vec(['opt-val', al_car(Ns_2), Expr_2, Ms_2]),
                        [E2_3 | al_cons(Step_3, al_at(Rv_2, 2))]
                end;
                false -> case (Op =:= 'atomic-store-rel-u64!') of
                    true -> Snm_3 = al_str(al_nth(1, S)),
                    Ri_3 = xal_as_emit_expr(al_nth(2, S), Ectx, Est, Steps),
                    Rv_3 = xal_as_emit_expr(al_nth(3, S), Ectx, al_at(Ri_3, 1), al_at(Ri_3, 2)),
                    E1_3 = al_at(Rv_3, 1),
                    Svar_3 = xal_as_slice_cur_var(Snm_3, Ectx, E1_3),
                    Ms_3 = xal_as_pack_ms(al_at(Ectx, 5), al_at(E1_3, 4)),
                    Ns_3 = xal_as_fresh_var(xal_as_var_base(Snm_3), E1_3),
                    E2_4 = xal_as_set_live(al_cdr(Ns_3), Snm_3, al_car(Ns_3)),
                    Step_4 = al_vec([
                        'opt-val',
                        al_car(Ns_3),
                        ("Slice.atomicStoreRel " ++ Svar_3 ++ " " ++ al_at(Ri_3, 0) ++ " " ++ al_at(Rv_3, 0)),
                        Ms_3
                    ]),
                    [E2_4 | al_cons(Step_4, al_at(Rv_3, 2))];
                    false -> case ((Op =:= 'atomic-xadd-u64!') orelse (Op =:= 'atomic-cas-u64!')) of
                        true -> R = xal_as_emit_expr(S, Ectx, Est, Steps),
                        al_cons(al_at(R, 1), al_at(R, 2));
                        false -> case ((Op =:= 'fence-acq') orelse (Op =:= 'fence-rel') orelse (Op =:= 'fence-seq')) of
                            true -> case al_truthy(xal_as_io_active_p(Op, al_at(Ectx, 3), al_at(Ectx, 4))) of
                                true ->
                                    Kind = case (Op =:= 'fence-acq') of
                                        true -> "FenceKind.acq";
                                        false -> case (Op =:= 'fence-rel') of
                                            true -> "FenceKind.rel";
                                            false -> "FenceKind.seq"
                                        end
                                    end,
                                    IoCur_1 = maps:get("io", al_at(Est, 4), nil),
                                    Nio_1 = xal_as_fresh_var("io", Est),
                                    E2_5 = xal_as_set_live(al_cdr(Nio_1), "io", al_car(Nio_1)),
                                    Step_5 = al_vec(['let-val', al_car(Nio_1), "IoEnv σ", ("sFence oracle " ++ Kind ++ " " ++ IoCur_1)]),
                                    [E2_5 | al_cons(Step_5, Steps)];
                                false -> al_cons(Est, Steps)
                            end;
                            false -> xal_as_emit_isa_stmt(S, Op, Ectx, Est, Steps)
                        end
                    end
                end
            end
        end
    end.

%% Formats a single Lean parameter binding `(nm : Ty)`, prefixing `_` when unused in `body`.
% local
% -spec xal_as_fmt_param(string(), string(), string()) -> string().
xal_as_fmt_param(Nm, Ty, Body) ->
    Pnm = case al_truthy(xal_as_ident_used_p(Nm, Body)) of
        true -> Nm;
        false -> ("_" ++ Nm)
    end,
    ("(" ++ Pnm ++ " : " ++ Ty ++ ")").

%% Builds the parameter declarations and caller argument list for a `while` loop helper.
% local
% -spec xal_as_setup_loop_outer(list({atom(), any()}), list(), list(), #{integer() => string()}, #{string() => string()}, list(), list({string(), string()}), list(string())) -> list().
xal_as_setup_loop_outer(Refs, Ectx, CallerEst, LoopVals, LoopRo, Est, PDecls, CArgs) ->
    case (Refs =:= nil orelse Refs =:= []) of
        true -> al_vec([lists:reverse(PDecls), lists:reverse(CArgs), LoopVals, LoopRo, Est]);
        false ->
            Rf = al_car(Refs),
            K = al_car(Rf),
            Id = al_cdr(Rf),
            case (K =:= scalar) of
                true ->
                    Fv = xal_as_fresh_var("lp", Est),
                    Cval = maps:get(Id, al_at(CallerEst, 3), nil),
                    xal_as_setup_loop_outer(
                        al_cdr(Refs),
                        Ectx,
                        CallerEst,
                        al_put(LoopVals, Id, al_car(Fv)),
                        LoopRo,
                        al_cdr(Fv),
                        al_cons(al_cons(al_car(Fv), "Word"), PDecls),
                        al_cons(Cval, CArgs)
                    );
                false ->
                    Fv_1 = xal_as_fresh_var(xal_as_var_base(Id), Est),
                    Cval_1 = maps:get(Id, al_at(Ectx, 8), nil),
                    xal_as_setup_loop_outer(
                        al_cdr(Refs),
                        Ectx,
                        CallerEst,
                        LoopVals,
                        al_put(LoopRo, Id, al_car(Fv_1)),
                        al_cdr(Fv_1),
                        al_cons(al_cons(al_car(Fv_1), "Slice"), PDecls),
                        al_cons(Cval_1, CArgs)
                    )
            end
    end.

%% Builds mutable scalar parameter declarations for a `while` loop helper.
% local
% -spec xal_as_setup_loop_mut(list(integer()), list(), #{integer() => string()}, list(), list({string(), string()}), list(string())) -> list().
xal_as_setup_loop_mut(Mlids, CallerEst, LoopVals, Est, PDecls, CArgs) ->
    case (Mlids =:= nil orelse Mlids =:= []) of
        true -> al_vec([lists:reverse(PDecls), lists:reverse(CArgs), LoopVals, Est]);
        false ->
            Lid = al_car(Mlids),
            Fv = xal_as_fresh_var("lm", Est),
            Cval = maps:get(Lid, al_at(CallerEst, 3), nil),
            xal_as_setup_loop_mut(
                al_cdr(Mlids),
                CallerEst,
                al_put(LoopVals, Lid, al_car(Fv)),
                al_cdr(Fv),
                al_cons(al_cons(al_car(Fv), "Word"), PDecls),
                al_cons(Cval, CArgs)
            )
    end.

%% Builds MutState slot parameter declarations for a `while` loop helper.
% local
% -spec xal_as_setup_loop_ms(list({string(), atom()}), list(), #{string() => string()}, list(), list({string(), string()}), list(string())) -> list().
xal_as_setup_loop_ms(Mslots, CallerEst, LoopLive, Est, PDecls, CArgs) ->
    case (Mslots =:= nil orelse Mslots =:= []) of
        true -> al_vec([lists:reverse(PDecls), lists:reverse(CArgs), LoopLive, Est]);
        false ->
            Sl = al_car(Mslots),
            K = al_car(Sl),
            IsIo = (al_cdr(Sl) =:= io),
            Fv = xal_as_fresh_var(
                case al_truthy(IsIo) of
                    true -> "io";
                    false -> xal_as_var_base(K)
                end,
                Est
            ),
            Cval = maps:get(K, al_at(CallerEst, 4), nil),
            xal_as_setup_loop_ms(
                al_cdr(Mslots),
                CallerEst,
                al_put(LoopLive, K, al_car(Fv)),
                al_cdr(Fv),
                al_cons(al_cons(al_car(Fv), case al_truthy(IsIo) of
                    true -> "IoEnv σ";
                    false -> "Slice"
                end), PDecls),
                al_cons(Cval, CArgs)
            )
    end.

%% Formats `(name . type)` parameter list into Lean signature arguments, blanking unused ones.
% local
% -spec xal_as_fmt_param_list(list({string(), string()}), string(), list(string())) -> list(string()).
xal_as_fmt_param_list(Ps, Body, Acc) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> lists:reverse(Acc);
        false ->
            xal_as_fmt_param_list(
                al_cdr(Ps),
                Body,
                al_cons(xal_as_fmt_param(al_car(al_car(Ps)), al_cdr(al_car(Ps)), Body), Acc)
            )
    end.

%% Extracts just the Lean parameter name strings from a `(name . type)` list.
% local
% -spec xal_as_param_names(list({string(), string()}), list(string())) -> list(string()).
xal_as_param_names(Ps, Acc) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> lists:reverse(Acc);
        false -> xal_as_param_names(al_cdr(Ps), al_cons(al_car(al_car(Ps)), Acc))
    end.

%% Emits a `(while cond body...)` loop as an exported `<fn>_loop_<k> (fuel : Nat)` helper plus caller match.
% local
% -spec xal_as_emit_while(list(any()), list(any()), list(), list(), list()) -> {string(), list()}.
xal_as_emit_while(S, Rest, Ectx, Est, Mode) ->
    CondE = al_nth(1, S),
    Body = al_cdr(al_cdr(S)),
    Mlids = xal_as_assigned_lids(Body, al_at(Est, 2)),
    Syms = xal_as_collect_syms(al_cons(CondE, Body), #{}),
    Orefs = xal_as_loop_outer_refs(al_at(Est, 2), al_at(Ectx, 8), xal_as_lid_set(Mlids, #{}), Syms),
    LoopIo = case al_truthy(al_at(Ectx, 6)) of
        true ->
            xal_as_uses_oracle_p(al_cons(CondE, Body), Ectx);
        false -> nil
    end,
    K = al_at(Est, 6),
    Lfn = (al_at(Ectx, 0) ++ "_loop_" ++ al_str(K)),
    E0 = al_vec([
        al_at(Est, 0),
        al_at(Est, 1),
        al_at(Est, 2),
        al_at(Est, 3),
        al_at(Est, 4),
        al_at(Est, 5),
        al_wrap((K + 1))
    ]),
    Fvr = xal_as_fresh_var("f", E0),
    Fvar = al_car(Fvr),
    Outr = xal_as_setup_loop_outer(Orefs, Ectx, Est, #{}, #{}, al_cdr(Fvr), nil, nil),
    Mutr = xal_as_setup_loop_mut(Mlids, Est, al_at(Outr, 2), al_at(Outr, 4), nil, nil),
    Msr = xal_as_setup_loop_ms(al_at(Ectx, 5), Est, #{}, al_at(Mutr, 3), nil, nil),
    LEctx = al_vec([
        al_at(Ectx, 0),
        al_at(Ectx, 1),
        al_at(Ectx, 2),
        al_at(Ectx, 3),
        al_at(Ectx, 4),
        al_at(Ectx, 5),
        al_at(Ectx, 6),
        al_at(Ectx, 7),
        al_at(Outr, 3),
        al_at(Ectx, 9)
    ]),
    LEst0 = al_vec([
        al_at(al_at(Msr, 3), 0),
        al_at(al_at(Msr, 3), 1),
        al_at(Est, 2),
        al_at(Mutr, 2),
        al_at(Msr, 2),
        al_at(al_at(Msr, 3), 5),
        al_at(al_at(Msr, 3), 6)
    ]),
    LMode = al_vec([
        loop,
        (al_at(Ectx, 9) ++ "." ++ Lfn),
        Fvar,
        LoopIo,
        xal_as_param_names(al_at(Outr, 0), nil),
        Mlids
    ]),
    Rc = xal_as_emit_expr(CondE, LEctx, LEst0, nil),
    EstC = al_at(Rc, 1),
    Rb = xal_as_emit_stmts(Body, LEctx, EstC, LMode),
    EstB = al_cdr(Rb),
    ExitLs = xal_as_tuple_val(xal_as_lid_vars(Mlids, al_at(EstC, 3), nil)),
    ExitMs = xal_as_pack_ms(al_at(Ectx, 5), al_at(EstC, 4)),
    StepBody = xal_as_wrap_steps(
        al_at(Rc, 2),
        ("if !(" ++ al_at(Rc, 0) ++ ") then\n" ++ "  SRes.ok (Flow.next " ++ ExitLs ++ ") " ++ ExitMs ++ "\n" ++ "else\n" ++ xal_as_indent(al_car(Rb), "  "))
    ),
    FPat = case al_truthy(xal_as_ident_used_p(Fvar, StepBody)) of
        true -> Fvar;
        false -> "_"
    end,
    ZeroMs = xal_as_pack_ms(al_at(Ectx, 5), al_at(LEst0, 4)),
    LBody = ("match fuel with\n" ++ "| 0 => SRes.outOfFuel " ++ ZeroMs ++ "\n" ++ "| " ++ FPat ++ " + 1 =>\n" ++ xal_as_indent(StepBody, "  ")),
    AllPdecls = xal_append_fast(al_at(Outr, 0), xal_append_fast(al_at(Mutr, 0), al_at(Msr, 0))),
    SigParts = xal_append_fast(
        xal_append_fast(
            case al_truthy(al_at(Ectx, 6)) of
                true -> ["{σ : Type}"];
                false -> nil
            end,
            al_cons("(fuel : Nat)", case al_truthy(LoopIo) of
                true -> ["(oracle : σ → IoOp → IoReply × σ)"];
                false -> nil
            end)
        ),
        xal_as_fmt_param_list(AllPdecls, LBody, nil)
    ),
    LTy = xal_as_tuple_type(xal_as_word_types(Mlids, nil)),
    Ldef = ("def " ++ Lfn ++ " " ++ xal_join(SigParts, " ") ++ " : SRes (Flow Word (" ++ LTy ++ ")) (" ++ al_at(Ectx, 7) ++ ") :=\n" ++ xal_as_indent(LBody, "  ")),
    EstAfterDef = al_vec([
        al_at(EstB, 0),
        al_at(EstB, 1),
        al_at(Est, 2),
        al_at(Est, 3),
        al_at(Est, 4),
        al_cons(Ldef, al_at(EstB, 5)),
        al_at(EstB, 6)
    ]),
    CallArgs = xal_append_fast(
        al_cons("defaultFuel", case al_truthy(LoopIo) of
            true -> ["oracle"];
            false -> nil
        end),
        xal_append_fast(al_at(Outr, 1), xal_append_fast(al_at(Mutr, 1), al_at(Msr, 1)))
    ),
    CallS = (al_at(Ectx, 9) ++ "." ++ Lfn ++ " " ++ xal_join(CallArgs, " ")),
    Fl = xal_as_fresh_lids(Mlids, al_at(EstAfterDef, 3), EstAfterDef, nil),
    Fm = xal_as_fresh_slots(al_at(Ectx, 5), al_at(al_at(Fl, 2), 4), al_at(Fl, 2), nil),
    ENext = al_vec([
        al_at(al_at(Fm, 2), 0),
        al_at(al_at(Fm, 2), 1),
        al_at(Est, 2),
        al_at(Fl, 1),
        al_at(Fm, 1),
        al_at(al_at(Fm, 2), 5),
        al_at(al_at(Fm, 2), 6)
    ]),
    Rr = xal_as_emit_stmts(Rest, Ectx, ENext, Mode),
    RetArm = xal_as_emit_ret_val("rv_w", "ms_w", Mode),
    MatchS = ("match " ++ CallS ++ " with\n" ++ "| SRes.trap ms_t => SRes.trap ms_t\n" ++ "| SRes.outOfFuel ms_o => SRes.outOfFuel ms_o\n" ++ "| SRes.ok (Flow.ret rv_w) ms_w => " ++ RetArm ++ "\n" ++ "| SRes.ok (Flow.next " ++ xal_as_tuple_pat(al_at(Fl, 0), al_car(Rr)) ++ ") " ++ xal_as_tuple_pat(al_at(Fm, 0), al_car(Rr)) ++ " =>\n" ++ xal_as_indent(al_car(Rr), "  ")),
    al_cons(MatchS, al_cdr(Rr)).

%% Emits an `(if cond then [else])` statement followed by `rest`, avoiding Flow joins on single-fallthrough guards.
% local
% -spec xal_as_emit_if_stmt(list(any()), list(any()), list(), list(), list()) -> {string(), list()}.
xal_as_emit_if_stmt(S, Rest, Ectx, Est, Mode) ->
    HasElse = (xal_proper_list_len(S) =:= 4),
    Rc = xal_as_emit_expr(al_nth(1, S), Ectx, Est, nil),
    Cv = al_at(Rc, 0),
    E1 = al_at(Rc, 1),
    Stc = al_at(Rc, 2),
    TArm = al_nth(2, S),
    EArm = case al_truthy(HasElse) of
        true -> al_nth(3, S);
        false -> nil
    end,
    TExits = xal_as_stmt_exits_p(TArm),
    EExits = case al_truthy(HasElse) of true -> xal_as_stmt_exits_p(EArm); false -> nil end,
    case ((Rest =:= nil orelse Rest =:= []) orelse (al_truthy(TExits) andalso al_truthy(EExits))) of
        true -> Rt = xal_as_emit_stmts([TArm], Ectx, E1, Mode),
        Et = al_cdr(Rt),
        E1b = al_vec([
            al_at(Et, 0),
            al_at(Et, 1),
            al_at(E1, 2),
            al_at(E1, 3),
            al_at(E1, 4),
            al_at(Et, 5),
            al_at(Et, 6)
        ]),
        Re = xal_as_emit_stmts(
            case al_truthy(HasElse) of
                true -> [EArm];
                false -> nil
            end,
            Ectx,
            E1b,
            Mode
        ),
        al_cons(xal_as_wrap_steps(
    Stc,
    ("if " ++ Cv ++ " then\n" ++ xal_as_indent(al_car(Rt), "  ") ++ "\nelse\n" ++ xal_as_indent(al_car(Re), "  "))
), al_cdr(Re));
        false -> case al_truthy(TExits) of
            true -> Rt_1 = xal_as_emit_stmts([TArm], Ectx, E1, Mode),
            Et_1 = al_cdr(Rt_1),
            E1b_1 = al_vec([
                al_at(Et_1, 0),
                al_at(Et_1, 1),
                al_at(E1, 2),
                al_at(E1, 3),
                al_at(E1, 4),
                al_at(Et_1, 5),
                al_at(Et_1, 6)
            ]),
            Re_1 = xal_as_emit_stmts(
                case al_truthy(HasElse) of
                    true -> al_cons(EArm, Rest);
                    false -> Rest
                end,
                Ectx,
                E1b_1,
                Mode
            ),
            al_cons(xal_as_wrap_steps(
    Stc,
    ("if " ++ Cv ++ " then\n" ++ xal_as_indent(al_car(Rt_1), "  ") ++ "\nelse\n" ++ xal_as_indent(al_car(Re_1), "  "))
), al_cdr(Re_1));
            false -> case al_truthy(EExits) of
                true -> Rt_2 = xal_as_emit_stmts(al_cons(TArm, Rest), Ectx, E1, Mode),
                Et_2 = al_cdr(Rt_2),
                E1b_2 = al_vec([
                    al_at(Et_2, 0),
                    al_at(Et_2, 1),
                    al_at(E1, 2),
                    al_at(E1, 3),
                    al_at(E1, 4),
                    al_at(Et_2, 5),
                    al_at(Et_2, 6)
                ]),
                Re_2 = xal_as_emit_stmts([EArm], Ectx, E1b_2, Mode),
                al_cons(xal_as_wrap_steps(
    Stc,
    ("if " ++ Cv ++ " then\n" ++ xal_as_indent(al_car(Rt_2), "  ") ++ "\nelse\n" ++ xal_as_indent(al_car(Re_2), "  "))
), al_cdr(Re_2));
                false -> xal_as_emit_if_join(Cv, Stc, TArm, EArm, HasElse, Rest, Ectx, E1, Mode)
            end
        end
    end.

%% Emits a two-way falling-through `if` statement joined cleanly via `SRes (Flow ... JoinState) MutState`.
% local
% -spec xal_as_emit_if_join(string(), list(list()), any(), any(), boolean(), list(any()), list(), list(), list()) -> {string(), list()}.
xal_as_emit_if_join(Cv, Stc, TArm, EArm, HasElse, Rest, Ectx, E1, Mode) ->
    Both = case al_truthy(HasElse) of
        true -> [TArm, EArm];
        false -> [TArm]
    end,
    Jlids = xal_as_assigned_lids(Both, al_at(E1, 2)),
    InLoop = ((al_at(Mode, 0) =:= loop) orelse (al_at(Mode, 0) =:= 'join-brk')),
    HasBrk = case al_truthy(InLoop) of true -> xal_as_has_break_p(Both); false -> nil end,
    LoopMlids = case (al_at(Mode, 0) =:= loop) of
        true -> al_at(Mode, 5);
        false -> case (al_at(Mode, 0) =:= 'join-brk') of
            true -> al_at(Mode, 2);
            false -> nil
        end
    end,
    Jmode = case al_truthy(HasBrk) of
        true -> al_vec(['join-brk', Jlids, LoopMlids]);
        false -> al_vec([join, Jlids])
    end,
    Rt = xal_as_emit_stmts([TArm], Ectx, E1, Jmode),
    Et = al_cdr(Rt),
    E1b = al_vec([
        al_at(Et, 0),
        al_at(Et, 1),
        al_at(E1, 2),
        al_at(E1, 3),
        al_at(E1, 4),
        al_at(Et, 5),
        al_at(Et, 6)
    ]),
    Re = xal_as_emit_stmts(
        case al_truthy(HasElse) of
            true -> [EArm];
            false -> nil
        end,
        Ectx,
        E1b,
        Jmode
    ),
    Ee = al_cdr(Re),
    EJoin = al_vec([
        al_at(Ee, 0),
        al_at(Ee, 1),
        al_at(E1, 2),
        al_at(E1, 3),
        al_at(E1, 4),
        al_at(Ee, 5),
        al_at(Ee, 6)
    ]),
    Fl = xal_as_fresh_lids(Jlids, al_at(EJoin, 3), EJoin, nil),
    Fm = xal_as_fresh_slots(al_at(Ectx, 5), al_at(al_at(Fl, 2), 4), al_at(Fl, 2), nil),
    ENext = al_vec([
        al_at(al_at(Fm, 2), 0),
        al_at(al_at(Fm, 2), 1),
        al_at(E1, 2),
        al_at(Fl, 1),
        al_at(Fm, 1),
        al_at(al_at(Fm, 2), 5),
        al_at(al_at(Fm, 2), 6)
    ]),
    Rr = xal_as_emit_stmts(Rest, Ectx, ENext, Mode),
    IfExpr = ("(if " ++ Cv ++ " then\n" ++ xal_as_indent(al_car(Rt), "  ") ++ "\nelse\n" ++ xal_as_indent(al_car(Re), "  ") ++ ")"),
    Arms = case al_truthy(HasBrk) of
        true -> ("| SRes.ok (Flow.ret (Flow.ret rv_j)) ms_j => " ++ xal_as_emit_ret_val("rv_j", "ms_j", Mode) ++ "\n" ++ "| SRes.ok (Flow.ret (Flow.next ls_j)) ms_j => " ++ xal_as_emit_break_val("ls_j", "ms_j", Mode) ++ "\n");
        false -> ("| SRes.ok (Flow.ret rv_j) ms_j => " ++ xal_as_emit_ret_val("rv_j", "ms_j", Mode) ++ "\n")
    end,
    MatchS = ("match " ++ IfExpr ++ " with\n" ++ "| SRes.trap ms_t => SRes.trap ms_t\n" ++ "| SRes.outOfFuel ms_o => SRes.outOfFuel ms_o\n" ++ Arms ++ "| SRes.ok (Flow.next " ++ xal_as_tuple_pat(al_at(Fl, 0), al_car(Rr)) ++ ") " ++ xal_as_tuple_pat(al_at(Fm, 0), al_car(Rr)) ++ " =>\n" ++ xal_as_indent(al_car(Rr), "  ")),
    al_cons(xal_as_wrap_steps(Stc, MatchS), al_cdr(Rr)).

%% Emits a Typed Alien-S statement sequence in `mode`, returning `(cons lean-expr-str est')`.
% -spec xal_as_emit_stmts(list(any()), list(), list(), list()) -> {string(), list()}.
xal_as_emit_stmts(Stmts, Ectx, Est, Mode) ->
    case (Stmts =:= nil orelse Stmts =:= []) of
        true -> xal_as_emit_fallthrough(Ectx, Est, Mode);
        false ->
            S = al_car(Stmts),
            Rest = al_cdr(Stmts),
            Op = al_car(S),
            case (Op =:= 'xa-as-restore-scope') of
                true -> xal_as_emit_stmts(Rest, Ectx, xal_as_replace_scope(Est, al_nth(1, S)), Mode);
                false -> case (Op =:= return) of
                    true -> R = xal_as_emit_expr(al_nth(1, S), Ectx, Est, nil),
                    E1 = al_at(R, 1),
                    Ms = xal_as_pack_ms(al_at(Ectx, 5), al_at(E1, 4)),
                    al_cons(xal_as_wrap_steps(al_at(R, 2), xal_as_emit_ret_val(al_at(R, 0), Ms, Mode)), E1);
                    false -> case (Op =:= break) of
                        true -> Mlids = case (al_at(Mode, 0) =:= loop) of
                            true -> al_at(Mode, 5);
                            false -> al_at(Mode, 2)
                        end,
                        Ls = xal_as_tuple_val(xal_as_lid_vars(Mlids, al_at(Est, 3), nil)),
                        Ms_1 = xal_as_pack_ms(al_at(Ectx, 5), al_at(Est, 4)),
                        al_cons(xal_as_emit_break_val(Ls, Ms_1, Mode), Est);
                        false -> case (Op =:= 'set!') of
                            true -> Nm = al_str(al_nth(1, S)),
                            Lid = maps:get(Nm, al_at(Est, 2), nil),
                            R_1 = xal_as_emit_expr(al_nth(2, S), Ectx, Est, nil),
                            Fv = xal_as_fresh_var(xal_as_var_base(Nm), al_at(R_1, 1)),
                            E2 = xal_as_set_val(al_cdr(Fv), Lid, al_car(Fv)),
                            Rr = xal_as_emit_stmts(Rest, Ectx, E2, Mode),
                            Step = al_vec(['let-val', al_car(Fv), "Word", al_at(R_1, 0)]),
                            al_cons(xal_as_wrap_steps(al_cons(Step, al_at(R_1, 2)), al_car(Rr)), al_cdr(Rr));
                            false -> case (Op =:= progn) of
                                true -> xal_as_emit_stmts(xal_append_fast(al_cdr(S), Rest), Ectx, Est, Mode);
                                false -> case (Op =:= 'let') of
                                    true -> Saved = al_at(Est, 2),
                                    Ir = xal_as_emit_let_inits(al_nth(1, S), Ectx, Saved, Est, nil, nil),
                                    E1_1 = xal_as_apply_let_binds(al_at(Ir, 0), al_at(Ir, 1)),
                                    Rr_1 = xal_as_emit_stmts(
                                        xal_append_fast(al_cdr(al_cdr(S)), al_cons(['xa-as-restore-scope', Saved], Rest)),
                                        Ectx,
                                        E1_1,
                                        Mode
                                    ),
                                    al_cons(xal_as_wrap_steps(al_at(Ir, 2), al_car(Rr_1)), al_cdr(Rr_1));
                                    false -> case (Op =:= 'let*') of
                                        true -> Saved_1 = al_at(Est, 2),
                                        Br = xal_as_emit_letstar_binds(al_nth(1, S), Ectx, Est, nil),
                                        Rr_2 = xal_as_emit_stmts(
                                            xal_append_fast(al_cdr(al_cdr(S)), al_cons(['xa-as-restore-scope', Saved_1], Rest)),
                                            Ectx,
                                            al_car(Br),
                                            Mode
                                        ),
                                        al_cons(xal_as_wrap_steps(al_cdr(Br), al_car(Rr_2)), al_cdr(Rr_2));
                                        false -> case (Op =:= 'let-mv') of
                                            true -> Saved_2 = al_at(Est, 2),
                                            Br_1 = xal_as_emit_let_mv(al_nth(1, S), al_nth(2, S), Ectx, Est, nil),
                                            Rr_3 = xal_as_emit_stmts(
                                                xal_append_fast(al_cdr(al_cdr(al_cdr(S))), al_cons(['xa-as-restore-scope', Saved_2], Rest)),
                                                Ectx,
                                                al_car(Br_1),
                                                Mode
                                            ),
                                            al_cons(xal_as_wrap_steps(al_cdr(Br_1), al_car(Rr_3)), al_cdr(Rr_3));
                                            false -> case (Op =:= 'if') of
                                                true -> xal_as_emit_if_stmt(S, Rest, Ectx, Est, Mode);
                                                false -> case (Op =:= while) of
                                                    true -> xal_as_emit_while(S, Rest, Ectx, Est, Mode);
                                                    false -> Mr = xal_as_emit_mem_stmt(S, Op, Ectx, Est, nil),
                                                    Rr_4 = xal_as_emit_stmts(Rest, Ectx, al_car(Mr), Mode),
                                                    al_cons(xal_as_wrap_steps(al_cdr(Mr), al_car(Rr_4)), al_cdr(Rr_4))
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

%% Seeds initial emitter state `(scope vals live ro-slices param-decls)` from a leaf's parameter list.
% local
% -spec xal_as_seed_leaf_params(list(list()), #{string() => boolean()}, list(), #{string() => string()}, list({string(), string()})) -> list().
xal_as_seed_leaf_params(Params, MsSet, Est, Ro, Pdecls) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> al_vec([Est, Ro, lists:reverse(Pdecls)]);
        false ->
            P = al_car(Params),
            Nm = al_at(P, 0),
            K = al_at(P, 1),
            Lnm = xal_as_var_base(Nm),
            case (K =:= i64) of
                true -> xal_as_seed_leaf_params(
                    al_cdr(Params),
                    MsSet,
                    xal_as_bind_scalar(Est, Nm, Lnm),
                    Ro,
                    al_cons(al_cons(Lnm, "Word"), Pdecls)
                );
                false -> case maps:is_key(Nm, MsSet) of
                    true -> xal_as_seed_leaf_params(
                        al_cdr(Params),
                        MsSet,
                        xal_as_set_live(Est, Nm, Lnm),
                        Ro,
                        al_cons(al_cons(Lnm, "Slice"), Pdecls)
                    );
                    false -> xal_as_seed_leaf_params(
                        al_cdr(Params),
                        MsSet,
                        Est,
                        al_put(Ro, Nm, Lnm),
                        al_cons(al_cons(Lnm, "Slice"), Pdecls)
                    )
                end
            end
    end.

%% Builds a membership map `slot-key -> t` from `mslots`.
% local
% -spec xal_as_mslot_set(list({string(), atom()}), #{string() => boolean()}) -> #{string() => boolean()}.
xal_as_mslot_set(Mslots, Acc) ->
    case (Mslots =:= nil orelse Mslots =:= []) of
        true -> Acc;
        false -> xal_as_mslot_set(al_cdr(Mslots), al_put(Acc, al_car(al_car(Mslots)), true))
    end.

%% Emits all `<fn>_loop_<k>` helpers and the top-level Lean `def` for one analyzed leaf record.
% local
% -spec xal_as_emit_leaf(list(), #{string() => list()}, #{string() => list()}, string(), string() | nil, string()) -> string().
xal_as_emit_leaf(Lrec, Smap, Lmap, MmioModel, IsaOracle, ModName) ->
    Nm = al_at(Lrec, 0),
    Params = al_at(Lrec, 1),
    IsrP = al_at(Lrec, 2),
    Body = al_at(Lrec, 3),
    UsesIo = al_at(Lrec, 4),
    Mslots = al_at(Lrec, 6),
    FnId = xal_as_fn_ident(Nm),
    MsTy = xal_as_tuple_type(xal_as_mslots_types(Mslots, nil)),
    Est0 = al_vec([
        0,
        0,
        #{},
        #{},
        case al_truthy(UsesIo) of
            true -> al_put(#{}, "io", "io");
            false -> #{}
        end,
        nil,
        0
    ]),
    Seed = xal_as_seed_leaf_params(Params, xal_as_mslot_set(Mslots, #{}), Est0, #{}, nil),
    Ectx = al_vec([FnId, Smap, Lmap, MmioModel, IsaOracle, Mslots, UsesIo, MsTy, al_at(Seed, 1), ModName]),
    Rr = xal_as_emit_stmts(Body, Ectx, al_at(Seed, 0), al_vec([fn])),
    BodyS = al_car(Rr),
    Loops = lists:reverse(al_at(al_cdr(Rr), 5)),
    PBase = xal_as_fmt_param_list(al_at(Seed, 2), BodyS, nil),
    PIo = case al_truthy(UsesIo) of
        true ->
            [
                xal_as_fmt_param("oracle", "σ → IoOp → IoReply × σ", BodyS),
                xal_as_fmt_param("io", "IoEnv σ", BodyS)
            ];
        false -> nil
    end,
    PAll = xal_append_fast(
        case al_truthy(UsesIo) of
            true -> ["{σ : Type}"];
            false -> nil
        end,
        xal_append_fast(PBase, PIo)
    ),
    SigArgs = case (PAll =:= nil orelse PAll =:= []) of
        true -> "";
        false -> (" " ++ xal_join(PAll, " "))
    end,
    IsrHdr = case al_truthy(IsrP) of
        true -> "-- (attrs isr)\n";
        false -> ""
    end,
    Fdef = (IsrHdr ++ "def " ++ FnId ++ SigArgs ++ " : SRes Word (" ++ MsTy ++ ") :=\n" ++ xal_as_indent(BodyS, "  ")),
    Blocks = xal_append_fast(Loops, [Fdef]),
    xal_join(Blocks, "\n\n").

%% Emits `sizeof` and per-field `off_<field>` Lean `Word` constants for one `struct-layout`.
% local
% -spec xal_as_emit_struct_consts(list()) -> string().
xal_as_emit_struct_consts(Srec) ->
    Snm = xal_as_fn_ident(al_at(Srec, 0)),
    Sz = al_at(Srec, 1),
    Flist = al_at(Srec, 4),
    Hdr = ("def " ++ Snm ++ "_sizeof : Word := " ++ xal_as_emit_lit(Sz)),
    Fdefs = xal_as_emit_field_consts(Snm, Flist, nil),
    xal_join(al_cons(Hdr, Fdefs), "\n").

%% Emits `def <Struct>_off_<field> : Word := ...` lines for all fields of a struct.
% local
% -spec xal_as_emit_field_consts(string(), list(list()), list(string())) -> list(string()).
xal_as_emit_field_consts(Snm, Flist, Acc) ->
    case (Flist =:= nil orelse Flist =:= []) of
        true -> lists:reverse(Acc);
        false ->
            F = al_car(Flist),
            Fid = xal_as_fn_ident(al_at(F, 0)),
            xal_as_emit_field_consts(
                Snm,
                al_cdr(Flist),
                al_cons(("def " ++ Snm ++ "_off_" ++ Fid ++ " : Word := " ++ xal_as_emit_lit(al_at(F, 1))), Acc)
            )
    end.

%% Emits Lean code for all structs in `slist`.
% local
% -spec xal_as_emit_structs(list(list()), list(string())) -> list(string()).
xal_as_emit_structs(Slist, Acc) ->
    case (Slist =:= nil orelse Slist =:= []) of
        true -> lists:reverse(Acc);
        false -> xal_as_emit_structs(al_cdr(Slist), al_cons(xal_as_emit_struct_consts(al_car(Slist)), Acc))
    end.

%% Emits Lean code for all leaves in topological order.
% local
% -spec xal_as_emit_leaves(list(list()), #{string() => list()}, #{string() => list()}, string(), string() | nil, string(), list(string())) -> list(string()).
xal_as_emit_leaves(Leaves, Smap, Lmap, MmioModel, IsaOracle, ModName, Acc) ->
    case (Leaves =:= nil orelse Leaves =:= []) of
        true -> lists:reverse(Acc);
        false ->
            xal_as_emit_leaves(
                al_cdr(Leaves),
                Smap,
                Lmap,
                MmioModel,
                IsaOracle,
                ModName,
                al_cons(xal_as_emit_leaf(al_car(Leaves), Smap, Lmap, MmioModel, IsaOracle, ModName), Acc)
            )
    end.

%% Counts ISR and privileged leaves in an analyzed leaf list for `--stats`.
% local
% -spec xal_as_count_leaf_flags(list(list()), integer(), integer()) -> {integer(), integer()}.
xal_as_count_leaf_flags(Leaves, Isr, Priv) ->
    case (Leaves =:= nil orelse Leaves =:= []) of
        true -> al_cons(Isr, Priv);
        false ->
            L = al_car(Leaves),
            xal_as_count_leaf_flags(
                al_cdr(Leaves),
                case al_truthy(al_at(L, 2)) of
                    true -> al_wrap((Isr + 1));
                    false -> Isr
                end,
                case al_truthy(al_at(L, 7)) of
                    true -> al_wrap((Priv + 1));
                    false -> Priv
                end
            )
    end.

%% Translates an analyzed Typed Alien-S module into complete Lean 4 source and returns `(vec lean-str stats-vec)`.
% -spec xal_as_emit_module(list(), #{string() => any()}) -> list().
xal_as_emit_module(Amod, Cfg) ->
    Slist = al_at(Amod, 0),
    Smap = al_at(Amod, 1),
    Leaves = al_at(Amod, 2),
    Lmap = al_at(Amod, 3),
    UsesUnchk = al_at(Amod, 4),
    ModName = al_map_get_or(Cfg, "module", "AlienSExtracted"),
    ImportPre = al_map_get_or(Cfg, "import-prelude", nil),
    PreMod = al_map_get_or(Cfg, "prelude-module", "AlienSModel"),
    MmioModel = al_map_get_or(Cfg, "mmio-model", "trace"),
    IsaOracle = al_map_get_or(Cfg, "isa-oracle", nil),
    Hdr = ("-- Generated by alien-lean --alien-s (AlienSModel v1, Init-only Lean 4.36.0)\n" ++ "-- mmio_model=" ++ MmioModel ++ " isa_oracle=" ++ case (IsaOracle =:= nil orelse IsaOracle =:= []) of
    true -> "none";
    false -> IsaOracle
end ++ "\n" ++ case al_truthy(UsesUnchk) of
    true -> "-- PROVENANCE: --model-unchecked-as-checked enabled; at-unchecked modeled as checked Slice.load 1.\n";
    false -> ""
end ++ "\n" ++ case al_truthy(ImportPre) of
    true -> ("import " ++ PreMod ++ "\n\nnamespace " ++ ModName ++ "\n\nopen " ++ PreMod ++ "\n\n");
    false -> ("namespace " ++ ModName ++ "\n\n" ++ xal_as_prelude_body() ++ "\n")
end),
    SParts = xal_as_emit_structs(Slist, nil),
    LParts = xal_as_emit_leaves(Leaves, Smap, Lmap, MmioModel, IsaOracle, ModName, nil),
    AllParts = xal_append_fast(SParts, LParts),
    Body = xal_join(AllParts, "\n\n"),
    Out = (Hdr ++ Body ++ "\n\nend " ++ ModName ++ "\n"),
    Fcnt = xal_as_count_leaf_flags(Leaves, 0, 0),
    Stats = al_vec([
        xal_proper_list_len(Slist),
        xal_proper_list_len(Leaves),
        al_car(Fcnt),
        al_cdr(Fcnt),
        xal_count_lines(Out)
    ]),
    al_vec([Out, Stats]).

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

