% [Alien pure view (erlang) | 28 fns, 0 structs | 0 effectful]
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
                                                    false -> case al_truthy(string_eq_at(Low, 0, "__xa_")) of
                                                        true -> nil;
                                                        false -> case al_truthy(string_eq_at(Low, 0, "__xam_")) of
                                                            true -> nil;
                                                            false -> case al_truthy(string_eq_at(Low, 0, "xa-std-")) of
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
            false -> al_cons(progn, Body)
        end
    end.

%% Validates a 2-element (var expr) binding pair with a legal local binder, erroring with the caller's name.
% local
check_binding_pair(Bnd, Who) ->
    case ((is_list(Bnd) andalso Bnd =/= []) andalso
        al_pairp(al_cdr(Bnd)) andalso
        al_null(al_cdr(al_cdr(Bnd))) andalso
        al_truthy(valid_binder_p(al_car(Bnd)))) of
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
                true -> [Hd | al_cons(Acc, al_cdr(Step))];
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

%% Prepends the reversed steps to the final target form in a single pass.
% local
doto_body(Rev, Tail) ->
    case (Rev =:= nil orelse Rev =:= []) of
        true -> Tail;
        false -> doto_body(al_cdr(Rev), al_cons(al_car(Rev), Tail))
    end.

%% Rewrites each doto step in source order, then builds the body ending in the shared target.
% local
doto_steps(Vsym, Steps, Acc) ->
    case (Steps =:= nil orelse Steps =:= []) of
        true -> doto_body(Acc, [Vsym]);
        false -> doto_steps(Vsym, al_cdr(Steps), al_cons(thread_step(Vsym, al_car(Steps), "doto"), Acc))
    end.

%% Classifies each legacy result once, preserving the original error and evaluating each initializer once.
% local
expand_let_ok(Bnds, Body, Rgs, Vgs, Idx) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> seq_body(Body);
        false ->
            B = al_car(Bnds),
            Rsym = al_sym((al_str(Rgs) ++ "_" ++ al_str(Idx))),
            Rest = expand_let_ok(al_cdr(Bnds), Body, Rgs, Vgs, (Idx + 1)),
            [
                'let',
                [[Rsym, al_car(al_cdr(B))]],
                [
                    match,
                    Rsym,
                    [
                        ['or', [cons, [quote, ok], Vgs], [cons, true, Vgs], [vec, [quote, ok], Vgs]],
                        ['let', [[al_car(B), Vgs]], Rest]
                    ],
                    [['or', [cons, [quote, err], '_'], [cons, nil, '_'], [vec, [quote, err], '_']], Rsym],
                    ['_', [error, "let-ok: expected ok/err result"]]
                ]
            ]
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
        false -> al_cons([Name, al_car(Forms)], as_thread_bindings(Name, al_cdr(Forms)))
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

%% Pre-validates every (var expr) entry in a binding list for a named macro before expansion.
% local
check_bnds_for(Bnds, Who) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> true;
        false ->
            _B = check_binding_pair(al_car(Bnds), Who),
            check_bnds_for(al_cdr(Bnds), Who)
    end.

%% Permits callable non-special, non-macro symbols (excluding _) for bind-fn and ADT constructors.
% local
valid_fn_sym_p(S) ->
    case al_null(valid_sym_p(S)) of
        true -> nil;
        false ->
            Low = string:lowercase(al_str(S)),
            ((not (Low =:= "_")) andalso
                ((string_find(Low, "|", 0) >= 0) orelse
                    (string_find(
                        "|if|let|let*|cond|case|match|recv-match|and|or|lambda|progn|def|defun|def-|defun-local|defmacro|struct|defstruct|data|module|import|export|bind|mv-let|values|setq|defvar|while|with-arena|catch-return|return-val|par-let|future|->>|macros/when|macros/unless|macros/if-let|macros/when-let|macros/->|macros/doto|macros/let-ok|macros/cond-let|macros/some->|macros/as->|macros/cond->|macros/and-let*|macros/let-result|macros/let-some|macros/newtype|macros/do-with|",
                        ("|" ++ (Low ++ "|")),
                        0
                    ) < 0)))
    end.

%% Parses optional (C1 C2) constructor pair plus bindings/body for let-result and let-some,
%% validating constructor symbols, proper-list bindings, and non-empty body.
% local
parse_adt_let(Arg1, Rest, DefC1, DefC2, Who) ->
    Hc = ((is_list(Arg1) andalso Arg1 =/= []) andalso
        is_atom(al_car(Arg1)) andalso
        al_pairp(al_cdr(Arg1)) andalso
        is_atom(al_nth(1, Arg1)) andalso
        al_null(al_cdr(al_cdr(Arg1)))),
    C1 = case al_truthy(Hc) of
        true -> al_car(Arg1);
        false -> al_sym(DefC1)
    end,
    C2 = case al_truthy(Hc) of
        true -> al_nth(1, Arg1);
        false -> al_sym(DefC2)
    end,
    Bnds = case al_truthy(Hc) of
        true ->
            case (is_list(Rest) andalso Rest =/= []) of
                true -> al_car(Rest);
                false -> error((Who ++ ": expected bindings and body"))
            end;
        false -> Arg1
    end,
    Body = case al_truthy(Hc) of
        true -> al_cdr(Rest);
        false -> Rest
    end,
    case (al_truthy(Hc) andalso
        (not (al_truthy(valid_fn_sym_p(C1)) andalso al_truthy(valid_fn_sym_p(C2))))) of
        true -> error((Who ++ ": invalid constructor pair " ++ format_sexp(Arg1)));
        false -> case (al_truthy(Hc) andalso (string:lowercase(al_str(C1)) =:= string:lowercase(al_str(C2)))) of
            true -> error((Who ++ ": constructor pair must be distinct " ++ format_sexp(Arg1)));
            false -> case al_null(proper_list_p(Bnds)) of
                true -> error((Who ++ ": bindings must be a proper list"));
                false -> case al_null(proper_list_p(Body)) of
                    true -> error((Who ++ ": body must be a proper list"));
                    false -> case (Body =:= nil orelse Body =:= []) of
                        true -> error((Who ++ ": expected body"));
                        false -> _Ok = check_bnds_for(Bnds, Who),
                        [C1, C2, Bnds, Body]
                    end
                end
            end
        end
    end.

%% Expands let-result into nested hygienic match forms that short-circuit Err values without re-invoking err-ctor.
% local
expand_let_result(Bnds, Body, Rgs, Idx, OkCtor, ErrCtor) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> seq_body(Body);
        false ->
            B = al_car(Bnds),
            Var = al_car(B),
            Expr = al_nth(1, B),
            Rsym = al_sym((al_str(Rgs) ++ ("_" ++ al_str(Idx)))),
            Rest = expand_let_result(al_cdr(Bnds), Body, Rgs, (Idx + 1), OkCtor, ErrCtor),
            [
                'let',
                [[Rsym, Expr]],
                [match, Rsym, [[ErrCtor, '_'], Rsym], adt_let_success_arm(OkCtor, Var, Rsym, Rest)]
            ]
    end.

%% Expands let-some into nested hygienic match forms that short-circuit None values without re-invoking none-ctor.
% local
expand_let_some(Bnds, Body, Ogs, Idx, SomeCtor, NoneCtor) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> seq_body(Body);
        false ->
            B = al_car(Bnds),
            Var = al_car(B),
            Expr = al_nth(1, B),
            Osym = al_sym((al_str(Ogs) ++ ("_" ++ al_str(Idx)))),
            Rest = expand_let_some(al_cdr(Bnds), Body, Ogs, (Idx + 1), SomeCtor, NoneCtor),
            [
                'let',
                [[Osym, Expr]],
                [match, Osym, [[NoneCtor], Osym], adt_let_success_arm(SomeCtor, Var, Osym, Rest)]
            ]
    end.

%% Expands only the required short-circuit checks. A user binding can be the test itself because nil is
%% returned unconditionally on failure. A final body-less initializer is already the result.
% local
expand_and_let(Bnds, Body) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true ->
            case (Body =:= nil orelse Body =:= []) of
                true -> [quote, true];
                false -> seq_body(Body)
            end;
        false ->
            B = al_car(Bnds),
            Rem = al_cdr(Bnds),
            Var = al_car(B),
            case ((Rem =:= nil orelse Rem =:= []) andalso (Body =:= nil orelse Body =:= [])) of
                true -> al_car(al_cdr(B));
                false -> ['let', [B], ['if', Var, expand_and_let(Rem, Body), nil]]
            end
    end.

%% Checks that a symbol is a legal user type or type-parameter name, excluding builtins and '_'.
% local
valid_type_ident_p(S) ->
    case al_truthy(valid_binder_p(S)) of
        true ->
            begin
                Low = string:lowercase(al_str(S)),
                ((string_find(Low, "|", 0) >= 0) orelse
                    (string_find(
                        "|any|t|nil|_|?|or|tuple|future|i64|int|fixnum|f64|float|bool|boolean|str|string|sym|symbol|slice|f64-vec|i64-vec|f32-vec|i32-vec|u8-vec|vec|vector|pvec|map|pid|pair|list|fn|function|values|struct|data|type|module|import|",
                        ("|" ++ (Low ++ "|")),
                        0
                    ) < 0))
            end;
        false -> nil
    end.

%% Validates generic newtype type parameters and rejects duplicates (case-insensitively, including the type name).
% local
check_newtype_tparams(Ps, Seen) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> true;
        false ->
            Tp = al_car(Ps),
            Low = case al_truthy(valid_type_ident_p(Tp)) of
                true -> string:lowercase(al_str(Tp));
                false -> error(("newtype: invalid type parameter " ++ format_sexp(Tp)))
            end,
            case al_truthy(member(Low, Seen)) of
                true -> error(("newtype: duplicate type parameter " ++ format_sexp(Tp)));
                false -> check_newtype_tparams(al_cdr(Ps), al_cons(Low, Seen))
            end
    end.

%% Validates a newtype header as either a plain type identifier or (Name tp1 ...) with >=1 unique type params.
% local
check_newtype_hdr(Hdr) ->
    case is_atom(Hdr) of
        true -> case al_truthy(valid_type_ident_p(Hdr)) of
            true -> true;
            false -> error(("newtype: invalid type name " ++ format_sexp(Hdr)))
        end;
        false -> case ((is_list(Hdr) andalso Hdr =/= []) andalso
            al_truthy(proper_list_p(Hdr)) andalso
            al_truthy(valid_type_ident_p(al_car(Hdr)))) of
            true -> case al_pairp(al_cdr(Hdr)) of
                true -> check_newtype_tparams(al_cdr(Hdr), [string:lowercase(al_str(al_car(Hdr)))]);
                false -> error(("newtype: generic type header expects at least 1 type parameter " ++ format_sexp(Hdr)))
            end;
            false -> error(("newtype: invalid type header " ++ format_sexp(Hdr)))
        end
    end.

%% Permits base type symbols including qualified module types and !-prefixed linear types while rejecting '_'.
% local
valid_type_sym_p(S) ->
    case is_atom(S) of
        true ->
            begin
                Low = string:lowercase(al_str(S)),
                N = al_len(Low),
                case (N > 0) of
                    true ->
                        case (not (Low =:= "_")) of
                            true ->
                                case (not (al_at(Low, 0) == 47)) of
                                    true ->
                                        case (not (al_at(Low, (N - 1)) == 47)) of
                                            true ->
                                                case (al_at(Low, 0) == 33) of
                                                    true ->
                                                        case (N > 1) of
                                                            true ->
                                                                begin
                                                                    Base = al_sub(Low, 1, N),
                                                                    P = al_try_parse_lisp(Base),
                                                                    case (not (Base =:= "_")) of
                                                                        true ->
                                                                            case (not (al_at(Base, 0) == 47)) of
                                                                                true ->
                                                                                    case (al_at(P, 0) =:= ok) of
                                                                                        true ->
                                                                                            case (al_at(P, 1) =:= [al_sym(Base)]) of true -> valid_sym_p(al_sym(Base)); false -> nil end;
                                                                                        false -> nil
                                                                                    end;
                                                                                false -> nil
                                                                            end;
                                                                        false -> nil
                                                                    end
                                                                end;
                                                            false -> nil
                                                        end;
                                                    false -> valid_sym_p(S)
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
    end.

%% Detects whether any non-final do-with binding shadows a symbol bind-fn so expansion can hoist it safely.
% local
do_with_shadowed_p(BfLow, Bnds) ->
    case ((Bnds =:= nil orelse Bnds =:= []) orelse al_null(al_cdr(Bnds))) of
        true -> nil;
        false ->
            case (string:lowercase(al_str(al_car(al_car(Bnds)))) =:= BfLow) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    do_with_shadowed_p(BfLow, al_cdr(Bnds))
            end
    end.

%% Right-folds do-with bindings into nested direct bind calls with fresh hygienic gensyms for '_' discards.
% local
expand_do_with(Bf, Bnds, Body, Dgs, Idx) ->
    case (Bnds =:= nil orelse Bnds =:= []) of
        true -> seq_body(Body);
        false ->
            B = al_car(Bnds),
            Var = al_car(B),
            P = case (al_str(Var) =:= "_") of
                true -> al_sym((al_str(Dgs) ++ ("_" ++ al_str(Idx))));
                false -> Var
            end,
            K = [lambda, [P], expand_do_with(Bf, al_cdr(Bnds), Body, Dgs, (Idx + 1))],
            [Bf, al_nth(1, B), K]
    end.

%% Evaluates body forms in sequence when cond is truthy and returns nil otherwise.
% @macro
when_(Cond, Body) ->
    ['if', Cond, seq_body(Body), nil].

%% Evaluates body forms in sequence only when cond is nil, returning nil when truthy.
% @macro
unless(Cond, Body) ->
    ['if', Cond, nil, seq_body(Body)].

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
    Val = 'val#',
    Then = case (Body =:= nil orelse Body =:= []) of
        true -> nil;
        false -> ['let', [[al_car(Bnd), Val]], seq_body(Body)]
    end,
    ['let', [[Val, al_car(al_cdr(Bnd))]], ['if', Val, Then, nil]].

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
            ['let' | al_cons([[Vs, Expr]], Forms)]
    end.

%% Sequential result-unwrapping let* that short-circuits on (err . _)/(nil . _)/#(err _) values.
% @macro
let_ok(Bnds, Body) ->
    case al_null(proper_list_p(Bnds)) of
        true -> error("let-ok: bindings must be a proper list");
        false ->
            _Ok = check_bnds_for(Bnds, "let-ok"),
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
                    _Ok = check_bnds_for(Bindings, "and-let*"),
                    expand_and_let(Bindings, Body)
            end
    end.

%% Short-circuiting sequential binder over Result ADTs; defaults to result/Ok and result/Err,
%% or accepts an explicit leading (OkCtor ErrCtor) pair for custom or module-local Result types.
% @macro
let_result(Arg1, Rest) ->
    P = parse_adt_let(Arg1, Rest, "result/Ok", "result/Err", "let-result"),
    expand_let_result(al_nth(2, P), al_nth(3, P), 'r#', 0, al_nth(0, P), al_nth(1, P)).

%% Short-circuiting sequential binder over Option ADTs; defaults to result/Some and result/None,
%% or accepts an explicit leading (SomeCtor NoneCtor) pair for custom or module-local Option types.
% @macro
let_some(Arg1, Rest) ->
    P = parse_adt_let(Arg1, Rest, "result/Some", "result/None", "let-some"),
    expand_let_some(al_nth(2, P), al_nth(3, P), 'o#', 0, al_nth(0, P), al_nth(1, P)).

%% Defines a zero-overhead nominal single-field struct wrapper (top-level only; inside (module ...),
%% write (struct Name ((field BaseType))) directly since modules expand before user macros).
% @macro
newtype(Hdr, BaseType, Rest) ->
    _H = check_newtype_hdr(Hdr),
    _T = case (al_truthy(valid_type_sym_p(BaseType)) orelse
        ((is_list(BaseType) andalso BaseType =/= []) andalso
            al_truthy(proper_list_p(BaseType)) andalso
            al_truthy(valid_type_sym_p(al_car(BaseType))) andalso
            al_pairp(al_cdr(BaseType)))) of
        true -> true;
        false -> error(("newtype: invalid base type " ++ format_sexp(BaseType)))
    end,
    Field = case (Rest =:= nil orelse Rest =:= []) of
        true -> val;
        false -> case ((is_list(Rest) andalso Rest =/= []) andalso al_null(al_cdr(Rest))) of
            true -> F = al_car(Rest),
            case (al_truthy(valid_binder_p(F)) andalso
                (not (al_str(F) =:= "_")) andalso
                (not (string:lowercase(al_str(F)) =:= "p"))) of
                true -> F;
                false -> error(("newtype: invalid field name " ++ format_sexp(F)))
            end;
            false -> error("newtype: expected (newtype Name BaseType [field-name])")
        end
    end,
    [struct, Hdr, [[Field, BaseType]]].

%% Generic monadic do-notation parameterized by a binary bind function; supports '_' discards,
%% direct calls for unshadowed symbol bind-fns, and single-evaluation hoisting even on empty bindings.
% @macro
do_with(BindFn, Bindings, Body) ->
    case (not (al_truthy(valid_fn_sym_p(BindFn)) orelse
        ((is_list(BindFn) andalso BindFn =/= []) andalso al_truthy(proper_list_p(BindFn))))) of
        true -> error(("do-with: invalid bind function " ++ format_sexp(BindFn)));
        false -> case al_null(proper_list_p(Bindings)) of
            true -> error("do-with: bindings must be a proper list");
            false -> case al_null(proper_list_p(Body)) of
                true -> error("do-with: body must be a proper list");
                false -> case (Body =:= nil orelse Body =:= []) of
                    true -> error("do-with: expected body");
                    false -> _Bs = check_bnds_for(Bindings, "do-with"),
                    case (Bindings =:= nil orelse Bindings =:= []) of
                        true -> ['let', [['bf#', BindFn]], seq_body(Body)];
                        false -> case (is_atom(BindFn) andalso
                            al_null(do_with_shadowed_p(string:lowercase(al_str(BindFn)), Bindings))) of
                            true -> expand_do_with(BindFn, Bindings, Body, 'd#', 0);
                            false -> Bfsym = 'bf#',
                            ['let', [[Bfsym, BindFn]], expand_do_with(Bfsym, Bindings, Body, 'd#', 0)]
                        end
                    end
                end
            end
        end
    end.

%% Emits the success arm, binding '_' lexically instead of treating it as a match wildcard.
% local
adt_let_success_arm(Ctor, Var, Scrutinee, Rest) ->
    case (Var =:= '_') of
        true ->
            Payload = al_sym((al_str(Scrutinee) ++ "_value")),
            [[Ctor, Payload], ['let', [[Var, Payload]], Rest]];
        false -> [[Ctor, Var], Rest]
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

al_try_parse_lisp(S) when is_list(S) -> alien_rt:try_parse_lisp(S);
al_try_parse_lisp(_) -> erlang:error(badarg).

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

