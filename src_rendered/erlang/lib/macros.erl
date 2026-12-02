% [Alien pure view (erlang) | 17 fns, 0 structs | 0 effectful]
-module(macros).
-export([]).

% module macros

%% Verifies a list is nil-terminated so macro validators reject dotted binding or clause lists.
% local
proper_list_p(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case (is_list(Xs) andalso Xs =/= []) of
            true -> proper_list_p(al_cdr(Xs));
            false -> nil
        end
    end.

%% Rejects non-symbols, booleans, keywords (:), effects (!), reader forms, and reserved
%% compiler/stdlib prefixes (__xa_, __xam_, xa-std-) so macro expansions cannot forge internals.
% local
valid_sym_p(S) ->
    case (al_null(is_atom(S)) orelse (S =:= nil orelse S =:= []) orelse (S =:= true)) of
        true -> nil;
        false ->
            Low = string:lowercase(al_str(S)),
            N = al_len(Low),
            case (N == 0) of
                true -> nil;
                false -> case (Low =:= "nil") of
                    true -> nil;
                    false -> case (Low =:= "t") of
                        true -> nil;
                        false -> case (al_at(Low, 0) == 58) of
                            true -> nil;
                            false -> case (al_at(Low, 0) == 33) of
                                true -> nil;
                                false -> case (Low =:= "&rest") of
                                    true -> nil;
                                    false -> case (Low =:= "quote") of
                                        true -> nil;
                                        false -> case (Low =:= "quasiquote") of
                                            true -> nil;
                                            false -> case (Low =:= "unquote") of
                                                true -> nil;
                                                false -> case (Low =:= "unquote-splicing") of
                                                    true -> nil;
                                                    false -> case ((N >= 5) andalso (al_sub(Low, 0, 5) =:= "__xa_")) of
                                                        true -> nil;
                                                        false -> case ((N >= 6) andalso (al_sub(Low, 0, 6) =:= "__xam_")) of
                                                            true -> nil;
                                                            false -> case ((N >= 7) andalso (al_sub(Low, 0, 7) =:= "xa-std-")) of
                                                                true -> nil;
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
            end
    end.

%% Restricts valid-sym-p to unqualified local variable names by forbidding module-qualified '/'.
% local
valid_binder_p(S) ->
    case al_truthy(valid_sym_p(S)) of true -> (string_find(al_str(S), "/", 0) < 0); false -> nil end.

%% Lowers a macro body list into nil, a bare single form, or (progn ...) to keep expansions minimal.
% local
seq_body(Body) ->
    case (Body =:= nil orelse Body =:= []) of
        true -> nil;
        false -> case al_null(al_cdr(Body)) of
            true -> al_car(Body);
            false -> [progn | Body]
        end
    end.

%% Validates a 2-element (var expr) binding pair with a legal local binder, erroring with the caller's name.
% local
check_binding_pair(Bnd, Who) ->
    case ((is_list(Bnd) andalso Bnd =/= []) andalso al_pairp(al_cdr(Bnd)) andalso al_null(al_cdr(al_cdr(Bnd))) andalso al_truthy(valid_binder_p(al_car(Bnd)))) of
        true -> true;
        false -> error((Who ++ ": expected binding (var expr) with a valid variable symbol"))
    end.

%% Permits plain or module-qualified non-reserved symbols as callable heads in threading/doto steps.
% local
valid_step_head_sym_p(S) ->
    valid_sym_p(S).

%% Inserts the threaded accumulator as the first argument of a bare symbol or call list step.
% local
thread_step(Acc, Step, Who) ->
    case is_atom(Step) of
        true -> case al_truthy(valid_step_head_sym_p(Step)) of
            true -> [Step, Acc];
            false -> error((Who ++ (": invalid step " ++ format_sexp(Step))))
        end;
        false -> case ((is_list(Step) andalso Step =/= []) andalso al_truthy(proper_list_p(Step))) of
            true -> Hd = al_car(Step),
            case ((is_list(Hd) andalso Hd =/= []) orelse al_truthy(valid_step_head_sym_p(Hd))) of
                true -> [Hd | [Acc | al_cdr(Step)]];
                false -> error((Who ++ (": invalid step head in " ++ format_sexp(Step))))
            end;
            false -> error((Who ++ (": invalid step " ++ format_sexp(Step))))
        end
    end.

%% Left-folds threading steps via thread-step to build the nested expansion of ->.
% local
thread_first_loop(Acc, Steps) ->
    case (Steps =:= nil orelse Steps =:= []) of
        true -> Acc;
        false -> thread_first_loop(thread_step(Acc, al_car(Steps), "->"), al_cdr(Steps))
    end.

%% Rewrites each doto step to take the shared target gensym as its first argument in original order.
% local
doto_steps(Vsym, Steps, Acc) ->
    case (Steps =:= nil orelse Steps =:= []) of
        true -> lists:reverse(Acc);
        false -> doto_steps(Vsym, al_cdr(Steps), [thread_step(Vsym, al_car(Steps), "doto") | Acc])
    end.

%% Pre-validates every (var expr) entry in a let-ok binding list before expansion.
% local
check_let_ok_bnds(Bnds) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> true;
        false ->
            _B = check_binding_pair(al_car(Bnds), "let-ok"),
            check_let_ok_bnds(al_cdr(Bnds))
    end.

%% Expands let-ok into nested hygienic match forms that short-circuit on err/nil pairs or #(err _)
%% and unwrap ok/t payloads, raising a runtime error on any unrecognized result shape.
% local
expand_let_ok(Bnds, Body, Rgs, Vgs, Idx) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> seq_body(Body);
        false ->
            B = al_car(Bnds),
            Var = al_car(B),
            Expr = al_nth(1, B),
            Rsym = al_sym((al_str(Rgs) ++ ("_" ++ al_str(Idx)))),
            Vsym = al_sym((al_str(Vgs) ++ ("_" ++ al_str(Idx)))),
            Rest = expand_let_ok(al_cdr(Bnds), Body, Rgs, Vgs, (Idx + 1)),
            ['let', [[Rsym, Expr]], ['if', [match, Rsym, [['or', [cons, [quote, err], '_'], [cons, nil, '_'], [vec, [quote, err], '_']], [quote, true]], ['_', nil]], Rsym, ['let', [[Var, [match, Rsym, [[cons, [quote, ok], Vsym], Vsym], [[cons, true, Vsym], Vsym], [[vec, [quote, ok], Vsym], Vsym], ['_', [error, "let-ok: expected ok/err result"]]]]], Rest]]]
    end.

%% Expands cond-let into nested hygienic let/if checks, requiring (else ...) to be last
%% and returning the tested value directly when a clause has no body forms.
% local
expand_cond_let(Clauses, Tgs, Idx) ->
    case (Clauses =:= nil orelse Clauses =:= []) of
        true -> nil;
        false ->
            Cl = al_car(Clauses),
            Rem = al_cdr(Clauses),
            case (al_null((is_list(Cl) andalso Cl =/= [])) orelse al_null(proper_list_p(Cl))) of
                true -> error(("cond-let: invalid clause " ++ format_sexp(Cl)));
                false -> case (is_atom(al_car(Cl)) andalso (string:lowercase(al_str(al_car(Cl))) =:= "else")) of
                    true -> case (not (Rem =:= nil orelse Rem =:= [])) of
                        true -> error("cond-let: else clause must be last");
                        false -> seq_body(al_cdr(Cl))
                    end;
                    false -> case al_null(al_pairp(al_cdr(Cl))) of
                        true -> error(("cond-let: clause must be (var expr body...) or (else ...): " ++ format_sexp(Cl)));
                        false -> Var = al_car(Cl),
                        Expr = al_nth(1, Cl),
                        Body = al_cdr(al_cdr(Cl)),
                        case al_null(valid_binder_p(Var)) of
                            true -> error(("cond-let: invalid binding variable " ++ format_sexp(Var)));
                            false ->
                                Tsym = al_sym((al_str(Tgs) ++ ("_" ++ al_str(Idx)))),
                                ThenExpr = case (Body =:= nil orelse Body =:= []) of
                                    true -> Tsym;
                                    false -> ['let', [[Var, Tsym]], seq_body(Body)]
                                end,
                                ElseExpr = expand_cond_let(Rem, Tgs, (Idx + 1)),
                                ['let', [[Tsym, Expr]], ['if', Tsym, ThenExpr, ElseExpr]]
                        end
                    end
                end
            end
    end.

%% Expands some-> into short-circuiting let/if steps that return nil on the first nil intermediate.
% local
expand_some_thread(X, Forms, Sgs, Idx) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> X;
        false ->
            Ssym = al_sym((al_str(Sgs) ++ ("_" ++ al_str(Idx)))),
            StepExpr = thread_step(Ssym, al_car(Forms), "some->"),
            Rest = al_cdr(Forms),
            NextExpr = case (Rest =:= nil orelse Rest =:= []) of
                true -> StepExpr;
                false -> expand_some_thread(StepExpr, Rest, Sgs, (Idx + 1))
            end,
            ['let', [[Ssym, X]], ['if', Ssym, NextExpr, nil]]
    end.

%% Turns as-> step forms into sequential let* re-bindings of the user-chosen placeholder symbol.
% local
as_thread_bindings(Name, Forms) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> nil;
        false -> [[Name, al_car(Forms)] | as_thread_bindings(Name, al_cdr(Forms))]
    end.

%% Expands cond-> test/step pairs into sequential conditional updates, rejecting odd clause counts.
% local
expand_cond_thread(Acc, Clauses, Vgs, Idx) ->
    case (Clauses =:= nil orelse Clauses =:= []) of
        true -> Acc;
        false -> case al_null(al_cdr(Clauses)) of
            true -> error("cond->: expected an even number of test/form clauses");
            false -> Test = al_car(Clauses),
            Step = al_car(al_cdr(Clauses)),
            Rest = al_cdr(al_cdr(Clauses)),
            StepExpr = thread_step(Acc, Step, "cond->"),
            Branch = ['if', Test, StepExpr, Acc],
            case (Rest =:= nil orelse Rest =:= []) of
                true -> Branch;
                false ->
                    Vsym = al_sym((al_str(Vgs) ++ ("_" ++ al_str(Idx)))),
                    ['let', [[Vsym, Branch]], expand_cond_thread(Vsym, Rest, Vgs, (Idx + 1))]
            end
        end
    end.

%% Pre-validates every (var expr) entry in an and-let* binding list before expansion.
% local
check_and_let_bnds(Bnds) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> true;
        false ->
            _B = check_binding_pair(al_car(Bnds), "and-let*"),
            check_and_let_bnds(al_cdr(Bnds))
    end.

%% Builds the short-circuiting let/if chain for and-let*, yielding the last bound value when
%% body is empty or t when both bindings and body are empty.
% local
expand_and_let(Bnds, Body, Vgs, Idx, LastVsym) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true ->
            case (not (Body =:= nil orelse Body =:= [])) of
                true -> seq_body(Body);
                false -> case (LastVsym =:= nil orelse LastVsym =:= []) of
                    true -> [quote, true];
                    false -> LastVsym
                end
            end;
        false ->
            B = al_car(Bnds),
            Var = al_car(B),
            Expr = al_nth(1, B),
            Vsym = al_sym((al_str(Vgs) ++ ("_" ++ al_str(Idx)))),
            Rem = al_cdr(Bnds),
            Rest = expand_and_let(Rem, Body, Vgs, (Idx + 1), Vsym),
            ThenExpr = case ((Rem =:= nil orelse Rem =:= []) andalso (Body =:= nil orelse Body =:= [])) of
                true -> Vsym;
                false -> ['let', [[Var, Vsym]], Rest]
            end,
            ['let', [[Vsym, Expr]], ['if', Vsym, ThenExpr, nil]]
    end.

%% Evaluates body forms in sequence when cond is truthy and returns nil otherwise.
% @macro
when_(Cond, Body) ->
    case (Body =:= nil orelse Body =:= []) of
        true -> ['if', Cond, nil, nil];
        false -> case al_null(al_cdr(Body)) of
            true -> ['if', Cond, al_car(Body), nil];
            false -> ['if', Cond, ([progn] ++ Body), nil]
        end
    end.

%% Evaluates body forms in sequence only when cond is nil, returning nil when truthy.
% @macro
unless(Cond, Body) ->
    case (Body =:= nil orelse Body =:= []) of
        true -> ['if', Cond, nil, nil];
        false -> case al_null(al_cdr(Body)) of
            true -> ['if', Cond, nil, al_car(Body)];
            false -> ['if', Cond, nil, ([progn] ++ Body)]
        end
    end.

%% Evaluates the binding expression once into a hygienic temp; binds the var in then if truthy,
%% or evaluates the optional single else expression (default nil) otherwise.
% @macro
if_let(Bnd, Then, Else) ->
    _Ok = check_binding_pair(Bnd, "if-let"),
    case ((is_list(Else) andalso Else =/= []) andalso al_pairp(al_cdr(Else))) of
        true -> error("if-let: expected at most 1 else expression");
        false ->
            ElseExpr = case (Else =:= nil orelse Else =:= []) of
                true -> nil;
                false -> al_car(Else)
            end,
            ['let', [['val#', al_nth(1, Bnd)]], ['if', 'val#', ['let', [[al_car(Bnd), 'val#']], Then], ElseExpr]]
    end.

%% Evaluates the binding expression once and runs body with the var bound when truthy, else nil.
% @macro
when_let(Bnd, Body) ->
    _Ok = check_binding_pair(Bnd, "when-let"),
    case (Body =:= nil orelse Body =:= []) of
        true -> ['let', [['val#', al_nth(1, Bnd)]], ['if', 'val#', nil, nil]];
        false -> case al_null(al_cdr(Body)) of
            true -> ['let', [['val#', al_nth(1, Bnd)]], ['if', 'val#', ['let', [[al_car(Bnd), 'val#']], al_car(Body)], nil]];
            false -> ['let', [['val#', al_nth(1, Bnd)]], ['if', 'val#', ['let', [[al_car(Bnd), 'val#']], ([progn] ++ Body)], nil]]
        end
    end.

%% Thread-first macro: pipes x as the first argument through each successive step form or symbol.
% @macro
a__to_(X, Steps) ->
    thread_first_loop(X, Steps).

%% Evaluates expr once, threads it as the first argument into each step, and returns that original value.
% @macro
doto(Expr, Steps) ->
    case (Steps =:= nil orelse Steps =:= []) of
        true -> Expr;
        false ->
            Vs = 'v#',
            Forms = doto_steps(Vs, Steps, nil),
            (['let'] ++ [[[Vs, Expr]]] ++ Forms ++ [Vs])
    end.

%% Sequential result-unwrapping let* that short-circuits on (err . _)/(nil . _)/#(err _) values.
% @macro
let_ok(Bnds, Body) ->
    case al_null(proper_list_p(Bnds)) of
        true -> error("let-ok: bindings must be a proper list");
        false ->
            _Ok = check_let_ok_bnds(Bnds),
            expand_let_ok(Bnds, Body, 'r#', 'v#', 0)
    end.

%% Sequential conditional binding form executing the first truthy clause, with optional final (else ...).
% @macro
cond_let(Clauses) ->
    expand_cond_let(Clauses, 't#', 0).

%% Nil-safe thread-first pipeline that short-circuits and returns nil if x or any step yields nil.
% @macro
some_to_(X, Forms) ->
    case al_null(proper_list_p(Forms)) of
        true -> error("some->: steps must be a proper list");
        false -> expand_some_thread(X, Forms, 's#', 0)
    end.

%% Threads expr through forms by re-binding name in a let*, allowing placement in any argument slot.
% @macro
as_to_(Expr, Name, Forms) ->
    case al_null(valid_binder_p(Name)) of
        true -> error(("as->: invalid binding variable " ++ format_sexp(Name)));
        false ->
            case al_null(proper_list_p(Forms)) of
                true -> error("as->: forms must be a proper list");
                false ->
                    case (Forms =:= nil orelse Forms =:= []) of
                        true -> Expr;
                        false -> ['let*', ([[Name, Expr]] ++ as_thread_bindings(Name, Forms)), Name]
                    end
            end
    end.

%% Threads expr through test/form pairs, applying each step (thread-first) only when its test is truthy.
% @macro
cond_to_(Expr, Clauses) ->
    case al_null(proper_list_p(Clauses)) of
        true -> error("cond->: clauses must be a proper list");
        false ->
            case (Clauses =:= nil orelse Clauses =:= []) of
                true -> Expr;
                false ->
                    Vgs = 'v#',
                    V0 = al_sym((al_str(Vgs) ++ "_0")),
                    ['let', [[V0, Expr]], expand_cond_thread(V0, Clauses, Vgs, 1)]
            end
    end.

%% SRFI-2 style short-circuiting sequential let*.
%% Evaluates each (var expr) left-to-right; if any expr is nil, returns nil
%% immediately without evaluating remaining bindings or body.
%% When all bindings are truthy:
%%   - non-empty body -> evaluates (progn ,@body)
%%   - empty body, non-empty bindings -> returns the last bound var's value
%%   - empty bindings and empty body -> returns t
% @macro
and_let_star_(Bindings, Body) ->
    case al_null(proper_list_p(Bindings)) of
        true -> error("and-let*: bindings must be a proper list");
        false ->
            case al_null(proper_list_p(Body)) of
                true -> error("and-let*: body must be a proper list");
                false ->
                    _Ok = check_and_let_bnds(Bindings),
                    expand_and_let(Bindings, Body, 'a#', 0, nil)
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

