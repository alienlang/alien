% [Alien pure view (erlang) | 9 fns, 0 structs | 2 effectful]
% effects: sys-exec=1
-module(alien_mod).
-export([xat_t21c_air_func/2, xat_t21c_guard_shape/2, xat_t21c_guard_case/2, xat_t21c_ret_guards/1, xat_t21c_compound_type_p/1, xat_t21c_type_tree/1, xat_t21c_def_types/2, xat_t21c_source_guard/1, xat_phase0_t21_selfcheck/1]).

%% Isolates a named AIR function so a worker cannot satisfy an assertion about its wrapper.
% -spec xat_t21c_air_func(string(), string()) -> string().
xat_t21c_air_func(Air, Name) ->
    At0 = string_find(Air, ("\n  (func " ++ (Name ++ " ")), 0),
    case (At0 < 0) of
        true -> "";
        false ->
            End = string_find(Air, "\n  (func ", (At0 + 1)),
            al_sub(Air, At0, case (End < 0) of
    true -> al_len(Air);
    false -> End
end)
    end.

%% Checks that typed guard rewrapping took place and the specific wrapper still has the relation.
% -spec xat_t21c_guard_shape(string(), boolean()) -> boolean().
xat_t21c_guard_shape(Air, Dual) ->
    Name = case al_truthy(Dual) of
        true -> "dual-tail";
        false -> "cw-tail"
    end,
    Fn = xat_t21c_air_func(Air, Name),
    Anchor = string_find(Fn, "(sym rt_b_len)", 0),
    Sum = case (Anchor < 0) of
        true -> -1;
        false -> string_find(Fn, "(h.add ", Anchor)
    end,
    Test = case (Sum < 0) of
        true -> -1;
        false -> string_find(Fn, "(h.ge ", Sum)
    end,
    Worker = "__air_lam_dual-tail_f64",
    Target = case al_truthy(Dual) of
        true -> ("(tailcall (sym " ++ (Worker ++ ")"));
        false -> "(sym rt_b_print)"
    end,
    case (Test >= 0) of
        true ->
            case (string_find(Fn, Target, Test) >= 0) of
                true ->
                    case al_truthy(Dual) of
                        true -> (not (xat_t21c_air_func(Air, Worker) =:= ""));
                        false -> (string_find(Fn, "__struct_t21guardbox", 0) < 0)
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Inspects the live -O2 AIR of one guard fixture before relying on its runtime result.
% !caps: !exec
xat_t21c_guard_case(Cfg, Dual) ->
    Stem = case al_truthy(Dual) of
        true -> "dual";
        false -> "cw_rewrap"
    end,
    Src = (maps:get("regress-dir", Cfg, nil) ++ ("/t21c_ret_only_guard_" ++ (Stem ++ "_trap.aln"))),
    Argv = [
        maps:get("cli", Cfg, nil),
        "--compiler",
        maps:get("compiler", Cfg, nil),
        "-O2",
        "--emit-air",
        "--file",
        Src
    ],
    Ex = sys_exec(Argv, ""),
    case (not (al_nth(0, Ex) =:= 0)) of
        true -> (Src ++ (": failed to emit AIR: " ++ al_nth(2, Ex)));
        false -> case (not al_truthy(xat_t21c_guard_shape(al_nth(1, Ex), Dual))) of
            true -> (Src ++ ": missing rewrap or its return-only guard");
            false -> nil
        end
    end.

%% Both paths must retain the return-only entry precondition after closed-world rewriting.
% !caps: !exec
xat_t21c_ret_guards(Cfg) ->
    case xat_t21c_guard_case(Cfg, nil) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            xat_t21c_guard_case(Cfg, true)
    end.

%% Identifies the vector length slots whose compound syntax Stage-0 may only skip in declarations.
xat_t21c_compound_type_p(Ty) ->
    case ((not (is_list(Ty) andalso Ty =/= [])) orelse (not is_atom(al_car(Ty)))) of
        true -> nil;
        false ->
            Raw = string:lowercase(al_str(al_car(Ty))),
            Nm = case ((al_len(Raw) > 1) andalso ((al_at(Raw, 0) == 33) orelse (al_at(Raw, 0) == 38))) of
                true -> al_sub(Raw, 1, al_len(Raw));
                false -> Raw
            end,
            N = xat_list_len(Ty),
            (((Nm =:= "vec") andalso (N == 3) andalso al_pairp(al_nth(2, Ty))) orelse
                ((N == 2) andalso
                    al_pairp(al_nth(1, Ty)) andalso
                    ((Nm =:= "i64-vec") orelse
                        (Nm =:= "f64-vec") orelse
                        (Nm =:= "f32-vec") orelse
                        (Nm =:= "i32-vec") orelse
                        (Nm =:= "u8-vec"))))
    end.

%% Scans type trees separately from value expressions, including nested type arguments.
xat_t21c_type_tree(Stk) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> nil;
        false -> case al_truthy(xat_t21c_compound_type_p(al_car(Stk))) of
            true -> format_sexp(al_car(Stk));
            false -> case al_pairp(al_car(Stk)) of
                true -> xat_t21c_type_tree([al_car(al_car(Stk)) | al_cons(al_cdr(al_car(Stk)), al_cdr(Stk))]);
                false -> xat_t21c_type_tree(al_cdr(Stk))
            end
        end
    end.

%% Extracts a definition's type slots without scanning its body in type mode.
xat_t21c_def_types(Params, Tail) ->
    P = xat_t21c_type_tree([Params]),
    case al_truthy(P) of
        true -> P;
        false -> case ((is_list(Tail) andalso Tail =/= []) andalso
            (al_car(Tail) =:= '->') andalso
            al_pairp(al_cdr(Tail))) of
            true -> xat_t21c_type_tree([al_nth(1, Tail)]);
            false -> nil
        end
    end.

%% Finds the first feature Stage-0 cannot run, ignoring quoted data and compiler-internal strings.
xat_t21c_source_guard(Stk) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> nil;
        false ->
            X = al_car(Stk),
            Rest = al_cdr(Stk),
            Hd = case (is_list(X) andalso X =/= []) of
                true -> al_car(X);
                false -> nil
            end,
            case (not (is_list(X) andalso X =/= [])) of
                true -> xat_t21c_source_guard(Rest);
                false -> case (Hd =:= quote) of
                    true -> xat_t21c_source_guard(Rest);
                    false -> case ((Hd =:= 'vec-append') orelse
                        (Hd =:= 'vec-push') orelse
                        (Hd =:= 'vec-sub') orelse
                        (Hd =:= 'vec-take') orelse
                        (Hd =:= 'vec-drop') orelse
                        (Hd =:= 'vec-tail')) of
                        true -> al_str(Hd);
                        false -> case (((Hd =:= def) orelse (Hd =:= 'def-') orelse (Hd =:= defun) orelse (Hd =:= 'defun-local')) andalso
                            al_pairp(al_cdr(X)) andalso
                            al_pairp(al_cdr(al_cdr(X)))) of
                            true -> Tail = al_cdr(al_cdr(al_cdr(X))),
                            Bad = xat_t21c_def_types(al_nth(2, X), Tail),
                            case al_truthy(Bad) of
                                true -> Bad;
                                false -> xat_t21c_source_guard(al_cons(Tail, Rest))
                            end;
                            false -> xat_t21c_source_guard([Hd | al_cons(al_cdr(X), Rest)])
                        end
                    end
                end
            end
    end.

%% Checks both rejection paths before using the Stage-0 source guard on the compiler corpus.
xat_phase0_t21_selfcheck(Forms) ->
    case (not (xat_t21c_source_guard([[def, x, nil, ['vec-tail', v]]]) =:= "vec-tail")) of
        true -> "call guard did not reject";
        false -> case al_null(xat_t21c_source_guard([[def, x, [[v, [vec, i64, ['+', 1, n]]]], v]])) of
            true -> "annotation guard did not reject";
            false -> case al_truthy(xat_t21c_source_guard([[def, x, nil, [quote, ['vec-tail', v]]]])) of
                true -> "guard rejected quoted data";
                false -> xat_t21c_source_guard(Forms)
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

