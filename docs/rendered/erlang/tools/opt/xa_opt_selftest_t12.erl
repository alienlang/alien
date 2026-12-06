% [Alien pure view (erlang) | 29 fns, 0 structs | 18 effectful]
% effects: sys-exec=4
-module(alien_mod).
-export([xao_st_test_t12_symbol_types/1, xao_st_test_t12_length_vars/1, xao_st_test_t12_refinements/1, xao_st_test_t12_review/1, xao_st_test_t12_review_b/2, xao_st_test_t12/2]).

%% Byte-exact round-trip assertion: optimize `src` and require both the emitted program text to equal
%% `expected-text` exactly and exactly `rc` verified def rewrites, so preservation and a fired optimization
%% are proven in one check rather than separately.
% local
% !caps: !io
% -spec xao_st_t12_roundtrip(string(), string(), string(), integer(), any()) -> boolean().
xao_st_t12_roundtrip(Name, Src, ExpectedText, Rc, Laws) ->
    Pres = xao_parse_lisp(Src),
    case al_null(al_car(Pres)) of
        true -> xao_st_report(Name, nil, al_cdr(Pres));
        false ->
            {values, Oforms, _Dc, Rcnt, Vcnt, _On, _Nn} = xao_optimize_program(al_cdr(Pres), Laws, 4, 250),
            Out = xao_format_out(Oforms),
            Pass = ((Out =:= ExpectedText) andalso (Rcnt =:= Rc) andalso (Vcnt =:= Rc)),
            xao_st_report(
                Name,
                Pass,
                (Out ++ " (rewritten=" ++ al_str(Rcnt) ++ " verified=" ++ al_str(Vcnt) ++ " expected-rewrites=" ++ al_str(Rc) ++ ")")
            )
    end.

%% Every needle must appear verbatim in the emitted text; used to pin exact annotation spellings without
%% restating a whole program.
% local
% -spec xao_st_t12_all_in_p(string(), list(string())) -> boolean().
xao_st_t12_all_in_p(Txt, Needles) ->
    case (Needles =:= nil orelse Needles =:= []) of
        true -> true;
        false -> case al_truthy(xao_str_contains_p(Txt, al_car(Needles))) of
            true -> xao_st_t12_all_in_p(Txt, al_cdr(Needles));
            false -> nil
        end
    end.

%% No needle may appear in the emitted text; used to pin spellings the optimizer must never introduce, such as a
%% bare case key silently turned into a quoted one.
% local
% -spec xao_st_t12_none_in_p(string(), list(string())) -> boolean().
xao_st_t12_none_in_p(Txt, Needles) ->
    case (Needles =:= nil orelse Needles =:= []) of
        true -> true;
        false -> case al_truthy(xao_str_contains_p(Txt, al_car(Needles))) of
            true -> nil;
            false -> xao_st_t12_none_in_p(Txt, al_cdr(Needles))
        end
    end.

%% Spelling assertion over an optimized program: every `present` string must survive verbatim, no `absent`
%% string may appear, and exactly `rc` defs must have been rewritten and verified.
% local
% !caps: !io
% -spec xao_st_t12_text_check(string(), string(), list(string()), list(string()), integer(), any()) -> boolean().
xao_st_t12_text_check(Name, Src, Present, Absent, Rc, Laws) ->
    Pres = xao_parse_lisp(Src),
    case al_null(al_car(Pres)) of
        true -> xao_st_report(Name, nil, al_cdr(Pres));
        false ->
            {values, Oforms, _Dc, Rcnt, Vcnt, _On, _Nn} = xao_optimize_program(al_cdr(Pres), Laws, 4, 250),
            Out = xao_format_out(Oforms),
            Pass = case al_truthy(xao_st_t12_all_in_p(Out, Present)) of
                true ->
                    case al_truthy(xao_st_t12_none_in_p(Out, Absent)) of
                        true ->
                            ((Rcnt =:= Rc) andalso (Vcnt =:= Rc));
                        false -> nil
                    end;
                false -> nil
            end,
            xao_st_report(Name, Pass, (Out ++ " (rewritten=" ++ al_str(Rcnt) ++ ")"))
    end.

%% Source of the feature #4 round-trip program: singleton and union aliases, a mixed union, singleton struct and
%% ADT fields, an exhaustive bare-key case, a singleton return type, and one foldable body elsewhere.
% local
% -spec xao_st_t12_sym_src() -> string().
xao_st_t12_sym_src() ->
    ("(type method (or 'get 'post 'put 'delete))\n" ++ "(type ok 'ok)\n" ++ "(type mixed (or 'ok str))\n" ++ "(struct resp (status 'ok) (code i64))\n" ++ "(data verb (getv (m 'get)) (postv (m 'post)))\n" ++ "(def code ((m method)) -> i64 (case m ((get) 200) ((post) (fx+ 200 1)) ((put) 200) ((delete) 204)))\n" ++ "(def ok1 ((x ok)) -> 'ok x)\n" ++ "(def mixed-id ((x mixed)) -> i64 (fx* (fx+ 1 2) 1))\n").

%% Expected emission of the feature #4 program: every singleton type, union and case arm identical, with only the
%% two foldable bodies rewritten.
% local
% -spec xao_st_t12_sym_expected() -> string().
xao_st_t12_sym_expected() ->
    ("(type method (or 'get 'post 'put 'delete))\n\n" ++ "(type ok 'ok)\n\n" ++ "(type mixed (or 'ok str))\n\n" ++ "(struct resp (status 'ok) (code i64))\n\n" ++ "(data verb (getv (m 'get)) (postv (m 'post)))\n\n" ++ "(def code ((m method)) -> i64 (case m ((get) 200) ((post) 201) ((put) 200) ((delete) 204)))\n\n" ++ "(def ok1 ((x ok)) -> 'ok x)\n\n" ++ "(def mixed-id ((x mixed)) -> i64 3)\n").

%% Feature #4 negatives: a singleton nested in a container, `'nil`, `'t`, a one-arm union and a duplicated union
%% member are all malformed, so the def carrying one is kept verbatim while a sibling def still optimizes.
% local
% !caps: !io
% -spec xao_st_t12_sym_negatives(any()) -> boolean().
xao_st_t12_sym_negatives(Laws) ->
    xao_all_pass(
        xao_st_check_prog(
            "t12-sym-nested-vec-kept",
            "(def f ((a (vec 'ok))) -> i64 (fx+ 1 2)) (def g ((x i64)) -> i64 (fx+ 3 4))",
            [[def, f, [[a, [vec, [quote, ok]]]], '->', i64, ['fx+', 1, 2]], [def, g, [[x, i64]], '->', i64, 7]],
            Laws
        ),
        xao_st_check_prog(
            "t12-sym-nested-opt-kept",
            "(def f ((a (? 'ok))) -> i64 (fx+ 1 2)) (def g ((x i64)) -> i64 (fx+ 3 4))",
            [[def, f, [[a, ['?', [quote, ok]]]], '->', i64, ['fx+', 1, 2]], [def, g, [[x, i64]], '->', i64, 7]],
            Laws
        ),
        xao_st_check_prog(
            "t12-sym-nested-union-kept",
            "(def f ((a (vec (or 'get 'post)))) -> i64 (fx+ 1 2)) (def g ((x i64)) -> i64 (fx+ 3 4))",
            [
                [def, f, [[a, [vec, ['or', [quote, get], [quote, post]]]]], '->', i64, ['fx+', 1, 2]],
                [def, g, [[x, i64]], '->', i64, 7]
            ],
            Laws
        ),
        xao_st_check_prog(
            "t12-sym-quoted-nil-t-kept",
            "(def f ((a 'nil)) -> i64 (fx+ 1 2)) (def h ((a 't)) -> i64 (fx+ 1 2)) (def g ((x i64)) -> i64 (fx+ 3 4))",
            [
                [def, f, [[a, [quote, nil]]], '->', i64, ['fx+', 1, 2]],
                [def, h, [[a, [quote, true]]], '->', i64, ['fx+', 1, 2]],
                [def, g, [[x, i64]], '->', i64, 7]
            ],
            Laws
        ),
        xao_st_check_prog(
            "t12-sym-union-arity-dup-kept",
            "(def f ((a (or 'get))) -> i64 (fx+ 1 2)) (def h ((a (or 'get 'get))) -> i64 (fx+ 1 2)) (def g ((x i64)) -> i64 (fx+ 3 4))",
            [
                [def, f, [[a, ['or', [quote, get]]]], '->', i64, ['fx+', 1, 2]],
                [def, h, [[a, ['or', [quote, get], [quote, get]]]], '->', i64, ['fx+', 1, 2]],
                [def, g, [[x, i64]], '->', i64, 7]
            ],
            Laws
        )
    ).

%% Feature #4 grammar acceptance at the type-expression level: singleton literals and closed or mixed unions are
%% types in parameter, return and union positions only, and only a real non-`nil`, non-`t` symbol qualifies.
% local
% !caps: !io
% -spec xao_st_t12_sym_grammar() -> boolean().
xao_st_t12_sym_grammar() ->
    xao_st_report(
        "t12-sym-type-grammar",
        case al_truthy(xao_type_expr_p_with([quote, ok], nil, nil)) of
            true ->
                case al_truthy(xao_type_expr_p_with(['or', [quote, get], [quote, post]], nil, nil)) of
                    true ->
                        case al_truthy(xao_type_expr_p_with(['or', [quote, get], [quote, post], [quote, put], [quote, delete]], nil, nil)) of
                            true ->
                                case al_truthy(xao_type_expr_p_with(['or', [quote, ok], str], nil, nil)) of
                                    true ->
                                        case al_truthy(xao_type_expr_p_with(['or', ['or', i64, str], bool], nil, nil)) of
                                            true ->
                                                (al_null(xao_type_expr_p_with([quote, nil], nil, true)) andalso
                                                    al_null(xao_type_expr_p_with([quote, true], nil, true)) andalso
                                                    al_null(xao_type_expr_p_with([quote, 3], nil, true)) andalso
                                                    al_null(xao_type_expr_p_with([quote, "s"], nil, true)) andalso
                                                    al_null(xao_type_expr_p_with([quote, [a, b]], nil, true)) andalso
                                                    al_null(xao_type_expr_p_with([quote, al_sym("")], nil, true)) andalso
                                                    al_null(xao_type_expr_p_with(['or', [quote, get]], nil, true)) andalso
                                                    al_null(xao_type_expr_p_with(['or', [quote, get], [quote, get]], nil, true)) andalso
                                                    al_null(xao_type_expr_p_with([vec, [quote, ok]], nil, true)) andalso
                                                    al_null(xao_type_expr_p_with([map, str, [quote, ok]], nil, true)) andalso
                                                    al_null(xao_type_expr_p_with(['?', [quote, ok]], nil, true)) andalso
                                                    al_null(xao_type_expr_p_with([list, [quote, ok]], nil, true)) andalso
                                                    al_null(xao_type_expr_p_with([vec, ['or', [quote, get], [quote, post]]], nil, true)) andalso
                                                    al_null(xao_type_expr_p_with(['or', ['or', [quote, get], [quote, post]], str], nil, true)) andalso
                                                    al_null(xao_type_expr_p_with(['or', ['or', [quote, get], [quote, post]], [quote, put]], nil, true)) andalso
                                                    al_null(xao_type_expr_p_with(['or', ['or', [quote, get], [quote, post]], [quote, get]], nil, true)));
                                            false -> nil
                                        end;
                                    false -> nil
                                end;
                            false -> nil
                        end;
                    false -> nil
                end;
            false -> nil
        end,
        "singleton symbol types accepted in type positions, rejected nested and for non-symbol quotes"
    ).

%% Wave-T12 #4: singleton symbol literal types, closed and mixed unions, and `case` arms over them survive
%% optimization untouched while unrelated bodies in the same source are still folded.
% !caps: !io
% -spec xao_st_test_t12_symbol_types(any()) -> boolean().
xao_st_test_t12_symbol_types(Laws) ->
    xao_all_pass(
        xao_st_t12_roundtrip(
            "t12-sym-type-roundtrip",
            xao_st_t12_sym_src(),
            xao_st_t12_sym_expected(),
            2,
            Laws
        ),
        xao_st_t12_text_check(
            "t12-case-keys-bare-vs-quoted",
            "(def pick ((m sym)) -> i64 (case m ((get) (fx+ 100 1)) (('get) (fx+ 200 2)) ((post put) 3) (t (fx+ 0 0))))",
            ["(case m ((get) 101) (('get) 202) ((post put) 3) (t 0))"],
            ["(('get) 101)", "((get) 202)", "((quote get) 101)"],
            1,
            Laws
        ),
        xao_st_t12_text_check(
            "t12-case-arms-order-kept",
            "(def code ((m (or 'get 'post 'put 'delete))) -> i64 (case m ((get) (fx* 100 2)) ((post) 201) ((put) 200) ((delete) (fx+ 200 4))))",
            [
                "((m (or 'get 'post 'put 'delete)))",
                "(case m ((get) 200) ((post) 201) ((put) 200) ((delete) 204))"
            ],
            ["((get post)", "((post) 200)"],
            1,
            Laws
        ),
        xao_st_t12_sym_negatives(Laws),
        xao_st_t12_sym_grammar()
    ).

%% Source of the feature #5 round-trip program: all six length-indexed families and their `!`-unique spellings
%% carrying a symbolic length, a length-preserving return type, and two foldable bodies.
% local
% -spec xao_st_t12_vlen_src() -> string().
xao_st_t12_vlen_src() ->
    ("(def (dot n) ((a (f64-vec n)) (b (f64-vec n))) -> f64 (f64-vec-ref a 0))\n" ++ "(def (at2 n) ((a (i64-vec n)) (b (i64-vec n)) (i i64)) -> i64 (i64-vec-ref b i))\n" ++ "(def (copyv n) ((a (i64-vec n))) -> (i64-vec n) a)\n" ++ "(def (gen e n) ((a (vec e n))) -> (vec e n) a)\n" ++ "(def (packs n) ((a (u8-vec n)) (b (!u8-vec n)) (c (i32-vec n)) (d (f32-vec n)) (g (!f64-vec n)) (h (!vec i64 n))) -> i64 (fx* (fx+ 1 2) 7))\n" ++ "(def lits ((a (i64-vec 4)) (b (f64-vec 8))) -> i64 (fx+ 10 0))\n").

%% Expected emission of the feature #5 program: every symbolic length parameter still in its slot, never dropped
%% and never erased to the unindexed form, with only the two foldable bodies rewritten.
% local
% -spec xao_st_t12_vlen_expected() -> string().
xao_st_t12_vlen_expected() ->
    ("(def (dot n) ((a (f64-vec n)) (b (f64-vec n))) -> f64 (f64-vec-ref a 0))\n\n" ++ "(def (at2 n) ((a (i64-vec n)) (b (i64-vec n)) (i i64)) -> i64 (i64-vec-ref b i))\n\n" ++ "(def (copyv n) ((a (i64-vec n))) -> (i64-vec n) a)\n\n" ++ "(def (gen e n) ((a (vec e n))) -> (vec e n) a)\n\n" ++ "(def (packs n) ((a (u8-vec n)) (b (!u8-vec n)) (c (i32-vec n)) (d (f32-vec n)) (g (!f64-vec n)) (h (!vec i64 n))) -> i64 21)\n\n" ++ "(def lits ((a (i64-vec 4)) (b (f64-vec 8))) -> i64 10)\n").

%% Feature #5 negatives: a free length symbol and a binder used as both element type and length are malformed, so
%% the def is kept verbatim; literal lengths and their existing bounds keep today's behaviour.
% local
% !caps: !io
% -spec xao_st_t12_vlen_negatives(any()) -> boolean().
xao_st_t12_vlen_negatives(Laws) ->
    xao_all_pass(
        xao_st_check_prog(
            "t12-vlen-free-symbol-kept",
            "(def f ((a (i64-vec m))) -> i64 (fx+ 1 2)) (def g ((x i64)) -> i64 (fx+ 3 4))",
            [[def, f, [[a, ['i64-vec', m]]], '->', i64, ['fx+', 1, 2]], [def, g, [[x, i64]], '->', i64, 7]],
            Laws
        ),
        xao_st_check_prog(
            "t12-vlen-elem-len-clash-kept",
            "(def (f n) ((a (vec n n))) -> i64 (fx+ 1 2)) (def g ((x i64)) -> i64 (fx+ 3 4))",
            [[def, [f, n], [[a, [vec, n, n]]], '->', i64, ['fx+', 1, 2]], [def, g, [[x, i64]], '->', i64, 7]],
            Laws
        ),
        xao_st_report(
            "t12-vlen-literal-unchanged",
            case al_truthy(xao_type_expr_p_with(['i64-vec', 0], nil, nil)) of
                true ->
                    case al_truthy(xao_type_expr_p_with(['i64-vec', 1048576], nil, nil)) of
                        true ->
                            case al_truthy(xao_type_expr_p_with([vec, i64, 4], nil, nil)) of
                                true ->
                                    (al_null(xao_type_expr_p_with(['i64-vec', 1048577], nil, true)) andalso
                                        al_null(xao_type_expr_p_with(['i64-vec', -1], nil, true)) andalso
                                        al_null(xao_type_expr_p_with(['i64-vec', al_f64("4.0")], nil, true)));
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end,
            "literal length indexes and their 0..1048576 bound unchanged"
        )
    ).

%% Wave-T12 #5: a symbolic length parameter bound by a generic header is accepted in every length-indexed family
%% and preserved exactly, while a free or doubly-bound symbol still fails closed.
% !caps: !io
% -spec xao_st_test_t12_length_vars(any()) -> boolean().
xao_st_test_t12_length_vars(Laws) ->
    TpN = al_put(al_put(#{}, "n", true), "e", true),
    xao_all_pass(
        xao_st_t12_roundtrip(
            "t12-vlen-roundtrip",
            xao_st_t12_vlen_src(),
            xao_st_t12_vlen_expected(),
            2,
            Laws
        ),
        xao_st_report(
            "t12-vlen-grammar",
            case al_truthy(xao_proper_list_all_p(
                [
                    ['i64-vec', n],
                    ['!i64-vec', n],
                    ['f64-vec', n],
                    ['!f64-vec', n],
                    ['f32-vec', n],
                    ['!f32-vec', n],
                    ['i32-vec', n],
                    ['!i32-vec', n],
                    ['u8-vec', n],
                    ['!u8-vec', n],
                    [vec, i64, n],
                    [vec, e, n],
                    ['!vec', i64, n]
                ],
                fun(Ty) -> xao_type_expr_p_with(Ty, TpN, nil) end
            )) of
                true ->
                    xao_proper_list_all_p(
                        [['i64-vec', m], ['f64-vec', m], [vec, i64, m], ['!vec', i64, m], [vec, n, n], [vec, e, e]],
                        fun(Ty_1) -> al_null(xao_type_expr_p_with(Ty_1, TpN, true)) end
                    );
                false -> nil
            end,
            "symbolic lengths accepted only for header-bound binders, never free, never dual-purpose"
        ),
        xao_st_t12_vlen_negatives(Laws)
    ).

%% Source of the feature #6 round-trip program: single and multi-predicate refined aliases, a chained alias, a
%% refined string alias, refined struct and ADT fields, an inline refined field, and one foldable body.
% local
% -spec xao_st_t12_refine_src() -> string().
xao_st_t12_refine_src() ->
    ("(type port (i64 p (and (>= p 1) (<= p 65535))))\n" ++ "(type port2 (i64 p (>= p 1) (<= p 65535)))\n" ++ "(type privport (port p (<= p 1023)))\n" ++ "(type nonemptystr (str s (> (string-length s) 0)))\n" ++ "(struct endpoint (host nonemptystr) (port port))\n" ++ "(struct interval (lo i64) (hi (i64 h (>= h 0))))\n" ++ "(data bounds (range (lo port) (hi port)))\n" ++ "(def usei ((x i64) (y i64)) -> i64 (fx* (fx+ 1 2) x))\n").

%% Expected emission of the feature #6 program: every predicate kept in its original order and shape, the
%% multi-predicate list never folded into a different form, with only the foldable body rewritten.
% local
% -spec xao_st_t12_refine_expected() -> string().
xao_st_t12_refine_expected() ->
    ("(type port (i64 p (and (>= p 1) (<= p 65535))))\n\n" ++ "(type port2 (i64 p (>= p 1) (<= p 65535)))\n\n" ++ "(type privport (port p (<= p 1023)))\n\n" ++ "(type nonemptystr (str s (> (string-length s) 0)))\n\n" ++ "(struct endpoint (host nonemptystr) (port port))\n\n" ++ "(struct interval (lo i64) (hi (i64 h (>= h 0))))\n\n" ++ "(data bounds (range (lo port) (hi port)))\n\n" ++ "(def usei ((x i64) (y i64)) -> i64 (fx* 3 x))\n").

%% Feature #6 negatives: a predicate-less alias and an alias cycle are malformed declarations, so the whole
%% program is kept verbatim, and a refined alias nested in a container still fails closed per def.
% local
% !caps: !io
% -spec xao_st_t12_refine_negatives(any()) -> boolean().
xao_st_t12_refine_negatives(Laws) ->
    xao_all_pass(
        xao_st_check_prog(
            "t12-refine-zero-pred-kept",
            "(type bad (i64 p)) (def g ((x i64)) -> i64 (fx+ 3 4))",
            [[type, bad, [i64, p]], [def, g, [[x, i64]], '->', i64, ['fx+', 3, 4]]],
            Laws
        ),
        xao_st_check_prog(
            "t12-refine-alias-cycle-kept",
            "(type a (b p (>= p 1))) (type b (a p (>= p 2))) (def g ((x i64)) -> i64 (fx+ 3 4))",
            [
                [type, a, [b, p, ['>=', p, 1]]],
                [type, b, [a, p, ['>=', p, 2]]],
                [def, g, [[x, i64]], '->', i64, ['fx+', 3, 4]]
            ],
            Laws
        ),
        xao_st_check_prog(
            "t12-refine-nested-kept",
            "(type port (i64 p (>= p 1))) (def f ((a (? port))) -> i64 (fx+ 1 2)) (def g ((x i64)) -> i64 (fx+ 3 4))",
            [
                [type, port, [i64, p, ['>=', p, 1]]],
                [def, f, [[a, ['?', port]]], '->', i64, ['fx+', 1, 2]],
                [def, g, [[x, i64]], '->', i64, 7]
            ],
            Laws
        )
    ).

%% Wave-T12 #6: refinement type aliases and inline refined struct or ADT fields are accepted and emitted back with
%% every predicate intact, while the existing inline parameter and return refinements keep working as before.
% !caps: !io
% -spec xao_st_test_t12_refinements(any()) -> boolean().
xao_st_test_t12_refinements(Laws) ->
    xao_all_pass(
        xao_st_t12_roundtrip(
            "t12-refine-roundtrip",
            xao_st_t12_refine_src(),
            xao_st_t12_refine_expected(),
            1,
            Laws
        ),
        xao_st_t12_text_check(
            "t12-refine-inline-param-unchanged",
            "(def f ((x i64 (> x 0)) (y i64)) -> (i64 (> result 0)) (fx+ (fx* 2 3) x))",
            ["(def f ((x i64 (> x 0)) (y i64)) -> (i64 (> result 0)) (fx+ 6 x))"],
            nil,
            1,
            Laws
        ),
        xao_st_report(
            "t12-refine-grammar",
            case al_truthy(xao_type_expr_p_with([i64, p, ['>=', p, 1]], nil, nil)) of
                true ->
                    case al_truthy(xao_type_expr_p_with([i64, p, ['and', ['>=', p, 1], ['<=', p, 65535]]], nil, nil)) of
                        true ->
                            case al_truthy(xao_type_expr_p_with([i64, p, ['>=', p, 1], ['<=', p, 65535]], nil, nil)) of
                                true ->
                                    case al_truthy(xao_type_expr_p_with([str, s, ['>', ['string-length', s], 0]], nil, nil)) of
                                        true ->
                                            (al_null(xao_type_expr_p_with([i64, p], nil, true)) andalso
                                                al_null(xao_type_expr_p_with([i64, i64, ['>=', i64, 1]], nil, true)) andalso
                                                al_null(xao_type_expr_p_with([i64, true, ['>=', true, 1]], nil, true)) andalso
                                                al_null(xao_type_expr_p_with([i64, p, 7], nil, true)) andalso
                                                al_null(xao_type_expr_p_with(['?', [i64, p, ['>=', p, 1]]], nil, true)) andalso
                                                al_null(xao_type_expr_p_with([vec, [i64, p, ['>=', p, 1]]], nil, true)));
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end,
            "refinement shapes accepted in declaration positions, rejected nested and without a predicate"
        ),
        xao_st_t12_refine_negatives(Laws)
    ).

%% Wave-T12 adversarial review regressions: every finding of the independent audit of the first T12 commit is
%% pinned here, so an accepted new form can never reopen an `int`/`num` fail-closed guard, fabricate a struct
%% accessor name, widen the refinement reading, or bypass the nested-singleton rejection in return position.
% !caps: !io
% -spec xao_st_test_t12_review(any()) -> boolean().
xao_st_test_t12_review(Laws) ->
    xao_all_pass(
        xao_st_check_prog(
            "t12-refine-int-num-fail-closed",
            "(type PosInt (int p (>= p 0))) (def f ((x (int p (>= p 0)))) -> i64 (fx* (fx+ x 1) 8)) (def g ((x PosInt)) -> i64 (fx* (fx+ x 1) 8)) (def h ((x i64)) -> i64 (fx* (fx+ x 1) 8))",
            [
                [type, posint, [int, p, ['>=', p, 0]]],
                [def, f, [[x, [int, p, ['>=', p, 0]]]], '->', i64, ['fx*', ['fx+', x, 1], 8]],
                [def, g, [[x, posint]], '->', i64, ['fx*', ['fx+', x, 1], 8]],
                [def, h, [[x, i64]], '->', i64, [fxshl, ['fx+', x, 1], 3]]
            ],
            Laws
        ),
        xao_st_report(
            "t12-declared-kind-through-refinement",
            ((xao_declared_type_kind([int, p, ['>=', p, 0]]) =:= 'exact-int') andalso
                (xao_declared_type_kind([integer, p, ['>=', p, 0]]) =:= 'exact-int') andalso
                (xao_declared_type_kind([num, p, ['>=', p, 0]]) =:= num) andalso
                (xao_declared_type_kind([number, p, ['>=', p, 0]]) =:= num) andalso
                al_null(xao_declared_type_kind([i64, p, ['>=', p, 0]])) andalso
                (xao_declared_type_kind_al(myint, al_put(#{}, "myint", al_vec([alias, nil, int]))) =:= 'exact-int') andalso
                al_null(xao_declared_type_kind_al(myi64, al_put(#{}, "myi64", al_vec([alias, nil, i64]))))),
            "int and num keep their fail-closed kind through a refinement base and through a declared alias"
        ),
        xao_st_check_prog(
            "t12-struct-alias-accessor-not-total",
            "(type Port (i64 p (>= p 1))) (struct S (p Port)) (def bad () (if s-port 1 1)) (def real () (if s-p 1 1))",
            [
                [type, port, [i64, p, ['>=', p, 1]]],
                [struct, s, [p, port]],
                [def, bad, nil, ['if', 's-port', 1, 1]],
                [def, real, nil, 1]
            ],
            Laws
        ),
        xao_st_check_prog(
            "t12-refine-head-not-an-expression",
            "(def g1 ((x (MyType a (!vec i64)))) -> i64 (fx+ 1 2)) (def g2 ((x (if p (> p 0)))) -> i64 (fx+ 1 2)) (def g3 ((x (fx+ p (> p 0)))) -> i64 (fx+ 1 2)) (def g4 ((x i64)) -> i64 (fx+ 3 4))",
            [
                [def, g1, [[x, [mytype, a, ['!vec', i64]]]], '->', i64, ['fx+', 1, 2]],
                [def, g2, [[x, ['if', p, ['>', p, 0]]]], '->', i64, ['fx+', 1, 2]],
                [def, g3, [[x, ['fx+', p, ['>', p, 0]]]], '->', i64, ['fx+', 1, 2]],
                [def, g4, [[x, i64]], '->', i64, 7]
            ],
            Laws
        ),
        xao_st_check_prog(
            "t12-sym-nested-in-return-kept",
            "(def r1 ((x i64)) -> (vec (or 'get 'post)) (fx+ 1 2)) (def r2 ((x i64)) -> (i64-vec 'ok) (fx+ 1 2)) (def ok1 ((x i64)) -> (or 'get 'post) (fx+ 1 2)) (def ok2 ((x i64)) -> (i64 (> result 0)) (fx+ 1 2))",
            [
                [def, r1, [[x, i64]], '->', [vec, ['or', [quote, get], [quote, post]]], ['fx+', 1, 2]],
                [def, r2, [[x, i64]], '->', ['i64-vec', [quote, ok]], ['fx+', 1, 2]],
                [def, ok1, [[x, i64]], '->', ['or', [quote, get], [quote, post]], 3],
                [def, ok2, [[x, i64]], '->', [i64, ['>', result, 0]], 3]
            ],
            Laws
        ),
        xao_st_check_prog(
            "t12-refine-container-base-accepted",
            "(type NonEmptyList (list xs (> (len xs) 0))) (type NonEmptyIVec (i64-vec v (> (i64-vec-len v) 0))) (def use ((x i64)) -> i64 (fx* (fx+ 1 2) x))",
            [
                [type, nonemptylist, [list, xs, ['>', [len, xs], 0]]],
                [type, nonemptyivec, ['i64-vec', v, ['>', ['i64-vec-len', v], 0]]],
                [def, use, [[x, i64]], '->', i64, ['fx*', 3, x]]
            ],
            Laws
        ),
        xao_st_check_prog(
            "t12-vlen-elem-clash-kept",
            "(def (f N) ((a (i64-vec N)) (b N)) -> i64 (fx+ 1 2)) (def (g N) ((a (vec (list N) N))) -> i64 (fx+ 1 2)) (def (h N) ((a (i64-vec N)) (b (map str N))) -> i64 (fx+ 1 2)) (def (i N) ((a (i64-vec N)) (b (fn (N) i64))) -> i64 (fx+ 1 2)) (def (j N) ((a (i64-vec N))) -> N (fx+ 1 2)) (def (k N) ((a (i64-vec N))) -> i64 (fx+ 1 2))",
            [
                [def, [f, n], [[a, ['i64-vec', n]], [b, n]], '->', i64, ['fx+', 1, 2]],
                [def, [g, n], [[a, [vec, [list, n], n]]], '->', i64, ['fx+', 1, 2]],
                [def, [h, n], [[a, ['i64-vec', n]], [b, [map, str, n]]], '->', i64, ['fx+', 1, 2]],
                [def, [i, n], [[a, ['i64-vec', n]], [b, [fn, [n], i64]]], '->', i64, ['fx+', 1, 2]],
                [def, [j, n], [[a, ['i64-vec', n]]], '->', n, ['fx+', 1, 2]],
                [def, [k, n], [[a, ['i64-vec', n]]], '->', i64, 3]
            ],
            Laws
        ),
        xao_st_check_prog(
            "t12-vlen-clash-through-alias-kept",
            "(type (VN k) (i64-vec k)) (def (o N) ((a (VN N)) (b N)) -> i64 (fx+ 1 2)) (def (p N) ((a (VN N)) (b (VN N))) -> i64 (fx+ 1 2))",
            [
                [type, [vn, k], ['i64-vec', k]],
                [def, [o, n], [[a, [vn, n]], [b, n]], '->', i64, ['fx+', 1, 2]],
                [def, [p, n], [[a, [vn, n]], [b, [vn, n]]], '->', i64, 3]
            ],
            Laws
        ),
        xao_st_test_t12_binder_shadow(Laws)
    ).

%% Merge-review Tools-MEDIUM-2: the reader folds symbol case, so `(type P (int p (>= p 0)))` writes a refinement
%% whose binder IS the alias being declared. That spelling is legal (the binder shadows the alias inside the
%% predicate), and misreading it as a malformed applied type used to make alien-opt a whole-program no-op. Pinned
%% here with the shadowing rules it must NOT relax and with the per-def `int` protection it must NOT lose.
% local
% !caps: !io
% -spec xao_st_test_t12_binder_shadow(any()) -> boolean().
xao_st_test_t12_binder_shadow(Laws) ->
    xao_all_pass(
        xao_st_check_prog(
            "t12-refine-binder-shadows-own-alias",
            "(type P (int p (>= p 0))) (def g ((x P)) -> i64 (fx* (fx+ x 1) 8)) (def h ((x i64)) -> i64 (fx* (fx+ x 1) 8))",
            [
                [type, p, [int, p, ['>=', p, 0]]],
                [def, g, [[x, p]], '->', i64, ['fx*', ['fx+', x, 1], 8]],
                [def, h, [[x, i64]], '->', i64, [fxshl, ['fx+', x, 1], 3]]
            ],
            Laws
        ),
        xao_st_check_prog(
            "t12-refine-binder-shadows-own-alias-in-module",
            "(module m (export P) (type P (i64 p (>= p 1))) (def pid ((x P)) -> i64 (fx* (fx+ x 1) 8))) (def h ((x i64)) -> i64 (fx* (fx+ x 1) 8))",
            [
                [
                    module,
                    m,
                    [export, p],
                    [type, p, [i64, p, ['>=', p, 1]]],
                    [def, pid, [[x, p]], '->', i64, [fxshl, ['fx+', x, 1], 3]]
                ],
                [def, h, [[x, i64]], '->', i64, [fxshl, ['fx+', x, 1], 3]]
            ],
            Laws
        ),
        xao_st_check_prog(
            "t12-refine-inline-binder-shadow-kept",
            "(type P (int p (>= p 0))) (def f ((x (int p (>= p 0)))) -> i64 (fx* (fx+ x 1) 8)) (def h ((x i64)) -> i64 (fx* (fx+ x 1) 8))",
            [
                [type, p, [int, p, ['>=', p, 0]]],
                [def, f, [[x, [int, p, ['>=', p, 0]]]], '->', i64, ['fx*', ['fx+', x, 1], 8]],
                [def, h, [[x, i64]], '->', i64, [fxshl, ['fx+', x, 1], 3]]
            ],
            Laws
        ),
        xao_st_check_prog(
            "t12-refine-binder-shadows-other-decl-kept",
            "(struct Foo (a i64)) (type Bad (i64 Foo (> Foo 0))) (def h ((x i64)) -> i64 (fx* (fx+ x 1) 8))",
            [
                [struct, foo, [a, i64]],
                [type, bad, [i64, foo, ['>', foo, 0]]],
                [def, h, [[x, i64]], '->', i64, ['fx*', ['fx+', x, 1], 8]]
            ],
            Laws
        ),
        xao_st_check_prog(
            "t12-refine-self-base-kept",
            "(type P (P p (> p 0))) (def h ((x i64)) -> i64 (fx* (fx+ x 1) 8))",
            [[type, p, [p, p, ['>', p, 0]]], [def, h, [[x, i64]], '->', i64, ['fx*', ['fx+', x, 1], 8]]],
            Laws
        ),
        xao_st_check_prog(
            "t14-refine-per-decl-binder-scoping",
            "(type P (i64 p (>= p 1))) (type Q (i64 p (<= p 10))) (def h ((x P) (y Q)) -> i64 (fx* (fx+ x 1) 8))",
            [
                [type, p, [i64, p, ['>=', p, 1]]],
                [type, q, [i64, p, ['<=', p, 10]]],
                [def, h, [[x, p], [y, q]], '->', i64, [fxshl, ['fx+', x, 1], 3]]
            ],
            Laws
        )
    ).

%% Compare optimized forms under a law set that includes TRUSTED custom laws, where the verified count is the
%% custom marker rather than the rewrite count, so the plain program assertion cannot be used.
% local
% !caps: !io
% -spec xao_st_t12_prog_laws(string(), string(), string(), any()) -> boolean().
xao_st_t12_prog_laws(Name, Src, Expected, Laws) ->
    Pres = xao_parse_lisp(Src),
    case al_null(al_car(Pres)) of
        true -> xao_st_report(Name, nil, al_cdr(Pres));
        false ->
            {values, Oforms, _D, _R, _V, _On, _Nn} = xao_optimize_program(al_cdr(Pres), Laws, 4, 250),
            Out = xao_format_out(Oforms),
            xao_st_report(Name, (Out =:= Expected), (Out ++ " (expected " ++ Expected ++ ")"))
    end.

%% The built-in law set plus one trusted custom strength-reduction law: a custom law is NOT blocked by a merely
%% non-integer operand, so it is the sharpest probe that an `int`/`num` taint really reached the operand.
% local
xao_st_t12_custom_laws(Laws) ->
    R = xao_parse_law_forms([[law, 't12-shr', [x], ['fx*', x, 8], [fxshl, x, 3]]]),
    case al_null(al_car(R)) of
        true -> Laws;
        false -> xao_append_fast(Laws, al_cdr(R))
    end.

%% Compile and run the original and the optimized program and require identical exit status and output. A rewrite
%% that erased a runtime trap would show up here as a passing optimized binary against a trapping original.
% local
% !caps: (!io !fs !exec !try)
% -spec xao_st_t12_live_parity(string(), string(), any(), any()) -> boolean().
xao_st_t12_live_parity(Name, Src, Laws, TmpDir) ->
    Comp = xao_resolve_compiler(),
    case (Comp =:= nil orelse Comp =:= []) of
        true -> xao_st_report(Name, nil, "alien-compiler binary not found");
        false ->
            Op = xao_path_join(TmpDir, (Name ++ "-o.aln")),
            Np = xao_path_join(TmpDir, (Name ++ "-n.aln")),
            Ob = xao_path_join(TmpDir, (Name ++ "-o.elf")),
            Nb = xao_path_join(TmpDir, (Name ++ "-n.elf")),
            Pres = xao_parse_lisp(Src),
            case al_null(al_car(Pres)) of
                true -> xao_st_report(Name, nil, al_cdr(Pres));
                false ->
                    {values, Oforms, _D, _R, _V, _On, _Nn} = xao_optimize_program(al_cdr(Pres), Laws, 4, 250),
                    write_file(Op, Src),
                    write_file(Np, xao_format_out(Oforms)),
                    C1 = sys_exec(
                        [Comp, "--call", "xa-compile-air-m4b-elf-packed", "--aln-file-arg", Op, "--out-elf", Ob],
                        ""
                    ),
                    C2 = sys_exec(
                        [Comp, "--call", "xa-compile-air-m4b-elf-packed", "--aln-file-arg", Np, "--out-elf", Nb],
                        ""
                    ),
                    case ((not (al_car(C1) =:= 0)) orelse (not (al_car(C2) =:= 0))) of
                        true ->
                            xao_st_report(
                                Name,
                                nil,
                                ("compile failed rc1=" ++ al_str(al_car(C1)) ++ " rc2=" ++ al_str(al_car(C2)))
                            );
                        false ->
                            R1 = sys_exec([Ob], ""),
                            R2 = sys_exec([Nb], ""),
                            xao_st_report(
                                Name,
                                ((al_car(R1) =:= al_car(R2)) andalso (al_nth(1, R1) =:= al_nth(1, R2))),
                                ("orig rc=" ++ al_str(al_car(R1)) ++ " vs opt rc=" ++ al_str(al_car(R2)) ++ " stdout " ++ case (al_nth(1, R1) =:= al_nth(1, R2)) of
                                    true -> "EXACT";
                                    false -> "MISMATCH"
                                end)
                            )
                    end
            end
    end.

%% Build a closed singleton symbol union of `n` distinct arms, for the Wave-T12 512-arm cap check.
% local
% -spec xao_st_t12_sym_union(integer(), any()) -> any().
xao_st_t12_sym_union(N, Acc) ->
    case (N =< 0) of
        true -> al_cons('or', Acc);
        false -> xao_st_t12_sym_union(al_wrap((N - 1)), al_cons([quote, al_sym(("s" ++ al_str(N)))], Acc))
    end.

%% Build a refinement over `i64` carrying `n` predicates, for the Wave-T12 64-predicate cap check.
% local
% -spec xao_st_t12_refine_of(integer(), any()) -> any().
xao_st_t12_refine_of(N, Acc) ->
    case (N =< 0) of
        true -> [i64 | al_cons(p, Acc)];
        false -> xao_st_t12_refine_of(al_wrap((N - 1)), al_cons(['>', p, N], Acc))
    end.

%% Second-review regressions: an `int`/`num` reached through a plain, refined or GENERIC alias in a return type,
%% struct field, ADT field or parameter must keep its fail-closed taint even against a trusted custom law, and a
%% type form alien-opt cannot fully classify must leave its def verbatim instead of exposing it to any law.
% !caps: (!io !fs !exec !try)
% -spec xao_st_test_t12_review_b(any(), any()) -> boolean().
xao_st_test_t12_review_b(Laws, TmpDir) ->
    Claws = xao_st_t12_custom_laws(Laws),
    xao_all_pass(
        xao_st_t12_prog_laws(
            "t12-alias-num-return-taint",
            "(type MyNum num) (def gn () -> MyNum (f64/ 0.0 0.0)) (def f () (fx* (gn) 8)) (def ctl ((x i64)) -> i64 (fx* x 8))",
            ("(type mynum num)\n\n(def gn nil -> mynum (f64/ 0.0 0.0))\n\n" ++ "(def f nil (fx* (gn) 8))\n\n(def ctl ((x i64)) -> i64 (fxshl x 3))\n"),
            Claws
        ),
        xao_st_t12_prog_laws(
            "t12-generic-alias-param-taint",
            "(type (Id a) a) (def f ((x (Id num))) (fx* x 8)) (def ctl ((x i64)) -> i64 (fx* x 8))",
            ("(type (id a) a)\n\n(def f ((x (id num))) (fx* x 8))\n\n" ++ "(def ctl ((x i64)) -> i64 (fxshl x 3))\n"),
            Claws
        ),
        xao_st_t12_prog_laws(
            "t12-refined-alias-field-taint",
            "(type PosInt (int p (>= p 0))) (type PosNum (num p (>= p 0))) (struct S (v PosInt)) (data D (A (n PosNum))) (def r1 () -> PosInt 5) (def u1 ((s S)) (fx* (s-v s) 8)) (def u2 ((d D)) (fx* (a-n d) 8)) (def u3 () (fx* (r1) 8))",
            ("(type posint (int p (>= p 0)))\n\n(type posnum (num p (>= p 0)))\n\n" ++ "(struct s (v posint))\n\n(data d (a (n posnum)))\n\n(def r1 nil -> posint 5)\n\n" ++ "(def u1 ((s s)) (fx* (s-v s) 8))\n\n(def u2 ((d d)) (fx* (a-n d) 8))\n\n" ++ "(def u3 nil (fx* (r1) 8))\n"),
            Claws
        ),
        xao_st_t12_prog_laws(
            "t12-unclassified-type-exempt-from-custom-laws",
            "(def u1 ((x (UndefBase p (>= p 0)))) -> i64 (fx* x 8)) (def u2 ((m (or (or 'get 'post) 'put))) -> i64 (fx* 2 8)) (def ctl ((x i64)) -> i64 (fx* x 8))",
            ("(def u1 ((x (undefbase p (>= p 0)))) -> i64 (fx* x 8))\n\n" ++ "(def u2 ((m (or (or 'get 'post) 'put))) -> i64 (fx* 2 8))\n\n" ++ "(def ctl ((x i64)) -> i64 (fxshl x 3))\n"),
            Claws
        ),
        xao_st_t12_prog_laws(
            "t12-nested-symbolic-length-kept",
            "(def (f N) ((a (list (i64-vec N))) (x i64)) -> i64 (fx* x 8)) (def (g N) ((a (i64-vec N)) (x i64)) -> i64 (fx* x 8)) (def h ((a (list (i64-vec 4))) (x i64)) -> i64 (fx* x 8))",
            ("(def (f n) ((a (list (i64-vec n))) (x i64)) -> i64 (fx* x 8))\n\n" ++ "(def (g n) ((a (i64-vec n)) (x i64)) -> i64 (fxshl x 3))\n\n" ++ "(def h ((a (list (i64-vec 4))) (x i64)) -> i64 (fxshl x 3))\n"),
            Claws
        ),
        xao_st_check_prog(
            "t12-refine-binder-must-be-fresh",
            "(type Bad (i64 _ (> _ 0))) (def ok ((x i64)) -> i64 (fx+ 3 4))",
            [[type, bad, [i64, '_', ['>', '_', 0]]], [def, ok, [[x, i64]], '->', i64, ['fx+', 3, 4]]],
            Laws
        ),
        xao_st_check_prog(
            "t12-refine-binder-not-a-type-name",
            "(struct Foo (a i64)) (type Bad (i64 Foo (> Foo 0))) (def ok ((x i64)) -> i64 (fx+ 3 4))",
            [
                [struct, foo, [a, i64]],
                [type, bad, [i64, foo, ['>', foo, 0]]],
                [def, ok, [[x, i64]], '->', i64, ['fx+', 3, 4]]
            ],
            Laws
        ),
        xao_st_t12_prog_laws(
            "t12-inline-refinement-type-kept",
            "(def a1 ((x (i64 p (> p 0)))) -> i64 (fx* x 8)) (def a2 ((x i64)) -> (i64 r (> r 0)) (fx* x 8)) (def b1 ((x i64 (> x 0))) -> i64 (fx* x 8)) (def b2 ((x i64)) -> (i64 (> result 0)) (fx* x 8))",
            ("(def a1 ((x (i64 p (> p 0)))) -> i64 (fx* x 8))\n\n" ++ "(def a2 ((x i64)) -> (i64 r (> r 0)) (fx* x 8))\n\n" ++ "(def b1 ((x i64 (> x 0))) -> i64 (fxshl x 3))\n\n" ++ "(def b2 ((x i64)) -> (i64 (> result 0)) (fxshl x 3))\n"),
            Claws
        ),
        xao_st_report(
            "t12-grammar-caps",
            case al_truthy(xao_type_expr_p_with(xao_st_t12_sym_union(512, nil), nil, nil)) of
                true ->
                    case al_null(xao_type_expr_p_with(xao_st_t12_sym_union(513, nil), nil, true)) of
                        true ->
                            case al_truthy(xao_type_expr_p_with(xao_st_t12_refine_of(64, nil), nil, nil)) of
                                true ->
                                    al_null(xao_type_expr_p_with(xao_st_t12_refine_of(65, nil), nil, true));
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end,
            "closed symbol union capped at 512 arms, refinement capped at 64 predicates"
        ),
        xao_st_t12_live_parity(
            "t12-live-alias-int-return",
            ("(type MyNum i64)\n" ++ "(def gn () -> MyNum 7)\n" ++ "(def f () (let ((y (gn))) (- (+ y 1) (+ y 1))))\n" ++ "(def xa-cli-main () !io (print (f)) 0)\n"),
            begin
                R = xao_parse_law_forms([[law, 't12-sub-self', [x], ['-', ['+', x, 1], ['+', x, 1]], 0]]),
                case al_null(al_car(R)) of
                    true -> Laws;
                    false -> xao_append_fast(Laws, al_cdr(R))
                end
            end,
            TmpDir
        ),
        xao_st_t12_live_parity(
            "t12-live-generic-alias-param",
            ("(type (Id a) a)\n" ++ "(def f ((x (Id i64))) (- (+ x 1) (+ x 1)))\n" ++ "(def xa-cli-main () !io (print (f 7)) 0)\n"),
            begin
                R_1 = xao_parse_law_forms([[law, 't12-sub-self', [x], ['-', ['+', x, 1], ['+', x, 1]], 0]]),
                case al_null(al_car(R_1)) of
                    true -> Laws;
                    false -> xao_append_fast(Laws, al_cdr(R_1))
                end
            end,
            TmpDir
        )
    ).

%% Wave-T14 match-binder taint part 1: direct int/num/i64 ADT & struct fields, aliases, refinements, and generic ADTs.
% local
% !caps: !io
% -spec xao_st_test_t14_match_basic(any()) -> boolean().
xao_st_test_t14_match_basic(Claws) ->
    xao_all_pass(
        xao_st_t12_prog_laws(
            "t14-match-int-num-i64-fields",
            ("(data Box (Wrap (val int))) (data NBox (NWrap (val num))) (data IBox (IWrap (val i64)))\n" ++ "(struct S (a int) (b i64) (c num))\n" ++ "(def f1 ((b Box)) (match b ((Wrap v) (fx* v 8))))\n" ++ "(def f2 ((b NBox)) (match b ((NWrap v) (fx* v 8))))\n" ++ "(def f3 ((b IBox)) (match b ((IWrap v) (fx* v 8))))\n" ++ "(def f4 ((s S)) (match s ((S x y z) (list (fx* x 8) (fx* y 8) (fx* z 8)))))\n"),
            ("(data box (wrap (val int)))\n\n(data nbox (nwrap (val num)))\n\n(data ibox (iwrap (val i64)))\n\n" ++ "(struct s (a int) (b i64) (c num))\n\n" ++ "(def f1 ((b box)) (match b ((wrap v) (fx* v 8))))\n\n" ++ "(def f2 ((b nbox)) (match b ((nwrap v) (fx* v 8))))\n\n" ++ "(def f3 ((b ibox)) (match b ((iwrap v) (fxshl v 3))))\n\n" ++ "(def f4 ((s s)) (match s ((s x y z) (list (fx* x 8) (fxshl y 3) (fx* z 8)))))\n"),
            Claws
        ),
        xao_st_t12_prog_laws(
            "t14-match-alias-refined-fields",
            ("(type MyInt int) (type PosInt (int p (>= p 0))) (type (Id a) a) (type PosI64 (i64 p (>= p 0)))\n" ++ "(data ABox (A1 (v MyInt)) (A2 (v PosInt)) (A3 (v (Id num))) (A4 (v PosI64)))\n" ++ "(def f ((b ABox)) (match b ((A1 v) (fx* v 8)) ((A2 v) (fx* v 8)) ((A3 v) (fx* v 8)) ((A4 v) (fx* v 8))))\n"),
            ("(type myint int)\n\n(type posint (int p (>= p 0)))\n\n(type (id a) a)\n\n(type posi64 (i64 p (>= p 0)))\n\n" ++ "(data abox (a1 (v myint)) (a2 (v posint)) (a3 (v (id num))) (a4 (v posi64)))\n\n" ++ "(def f ((b abox)) (match b ((a1 v) (fx* v 8)) ((a2 v) (fx* v 8)) ((a3 v) (fx* v 8)) ((a4 v) (fxshl v 3))))\n"),
            Claws
        ),
        xao_st_t12_prog_laws(
            "t14-match-generic-adt-and-unknown",
            ("(data (GBox a) (GWrap (val a))) (data UBox (UWrap val))\n" ++ "(data (Tagged a) (Tag (id i64) (val a)))\n" ++ "(type GBoxInt (GBox int)) (type GBoxI64 (GBox i64))\n" ++ "(def f1 ((b (GBox int))) (match b ((GWrap v) (fx* v 8))))\n" ++ "(def f2 ((b (GBox num))) (match b ((GWrap v) (fx* v 8))))\n" ++ "(def f3 ((b (GBox any))) (match b ((GWrap v) (fx* v 8))))\n" ++ "(def (f4 a) ((b (GBox a))) (match b ((GWrap v) (fx* v 8))))\n" ++ "(def f5 (b) (match b ((GWrap v) (fx* v 8))))\n" ++ "(def f6 ((b (GBox i64))) (match b ((GWrap v) (fx* v 8))))\n" ++ "(def f7 ((b GBoxInt)) (match b ((GWrap v) (fx* v 8))))\n" ++ "(def f8 ((b GBoxI64)) (match b ((GWrap v) (fx* v 8))))\n" ++ "(def f9 ((b UBox)) (match b ((UWrap v) (fx* v 8))))\n" ++ "(def f10 ((t (Tagged i64))) (match t ((Tag id v) (list (fx* id 8) (fx* v 8)))))\n"),
            ("(data (gbox a) (gwrap (val a)))\n\n(data ubox (uwrap val))\n\n" ++ "(data (tagged a) (tag (id i64) (val a)))\n\n" ++ "(type gboxint (gbox int))\n\n(type gboxi64 (gbox i64))\n\n" ++ "(def f1 ((b (gbox int))) (match b ((gwrap v) (fx* v 8))))\n\n" ++ "(def f2 ((b (gbox num))) (match b ((gwrap v) (fx* v 8))))\n\n" ++ "(def f3 ((b (gbox any))) (match b ((gwrap v) (fx* v 8))))\n\n" ++ "(def (f4 a) ((b (gbox a))) (match b ((gwrap v) (fx* v 8))))\n\n" ++ "(def f5 (b) (match b ((gwrap v) (fx* v 8))))\n\n" ++ "(def f6 ((b (gbox i64))) (match b ((gwrap v) (fx* v 8))))\n\n" ++ "(def f7 ((b gboxint)) (match b ((gwrap v) (fx* v 8))))\n\n" ++ "(def f8 ((b gboxi64)) (match b ((gwrap v) (fx* v 8))))\n\n" ++ "(def f9 ((b ubox)) (match b ((uwrap v) (fx* v 8))))\n\n" ++ "(def f10 ((t (tagged i64))) (match t ((tag id v) (list (fxshl id 3) (fx* v 8)))))\n"),
            Claws
        )
    ).

%% Wave-T14 match-binder taint part 2: nested patterns, wildcards, or-patterns, module-qualified variants,
%% shadowing/non-leakage, escape through match return values, and review triggers (alias shadowing tparam,
%% unchecked generic type arguments and list/vec elements, and recv-match top-level binders).
% local
% !caps: !io
% -spec xao_st_test_t14_match_advanced(any()) -> boolean().
xao_st_test_t14_match_advanced(Claws) ->
    xao_all_pass(
        xao_st_t12_prog_laws(
            "t14-match-nested-or-wildcard",
            ("(data (GBox a) (GWrap (val a))) (data IBox (IWrap (val i64))) (data Pair2 (MkP (a int) (b i64)))\n" ++ "(data Mix (MInt (x int)) (MI64 (y i64)) (MI64B (z i64)))\n" ++ "(def n1 ((bb (GBox (GBox int)))) (match bb ((GWrap (GWrap v)) (fx* v 8))))\n" ++ "(def n2 ((bb (GBox IBox))) (match bb ((GWrap (IWrap v)) (fx* v 8))))\n" ++ "(def n3 ((xs (list int)) (ys (list i64))) (list (match xs ((cons h _) (fx* h 8)) (_ 0)) (match ys ((cons h _) (fx* h 8)) (_ 0))))\n" ++ "(def n4 ((p Pair2)) (match p ((MkP _ y) (fx* y 8))))\n" ++ "(def o1 ((m Mix)) (match m ((or (MInt v) (MI64 v)) (fx* v 8)) (_ 0)))\n" ++ "(def o2 ((m Mix)) (match m ((or (MI64 v) (MInt v)) (fx* v 8)) (_ 0)))\n" ++ "(def o3 ((m Mix)) (match m ((or (MI64 v) (MI64B v)) (fx* v 8)) (_ 0)))\n"),
            ("(data (gbox a) (gwrap (val a)))\n\n(data ibox (iwrap (val i64)))\n\n(data pair2 (mkp (a int) (b i64)))\n\n" ++ "(data mix (mint (x int)) (mi64 (y i64)) (mi64b (z i64)))\n\n" ++ "(def n1 ((bb (gbox (gbox int)))) (match bb ((gwrap (gwrap v)) (fx* v 8))))\n\n" ++ "(def n2 ((bb (gbox ibox))) (match bb ((gwrap (iwrap v)) (fxshl v 3))))\n\n" ++ "(def n3 ((xs (list int)) (ys (list i64))) (list (match xs ((cons h _) (fx* h 8)) (_ 0)) (match ys ((cons h _) (fx* h 8)) (_ 0))))\n\n" ++ "(def n4 ((p pair2)) (match p ((mkp _ y) (fxshl y 3))))\n\n" ++ "(def o1 ((m mix)) (match m ((or (mint v) (mi64 v)) (fx* v 8)) (_ 0)))\n\n" ++ "(def o2 ((m mix)) (match m ((or (mi64 v) (mint v)) (fx* v 8)) (_ 0)))\n\n" ++ "(def o3 ((m mix)) (match m ((or (mi64 v) (mi64b v)) (fxshl v 3)) (_ 0)))\n"),
            Claws
        ),
        xao_st_t12_prog_laws(
            "t14-match-module-qualified",
            ("(module m (export Box Wrap IBox IWrap GBox GWrap) (type PrivInt int)\n" ++ "  (data Box (Wrap (val PrivInt))) (data IBox (IWrap (val i64))) (data (GBox a) (GWrap (val a)))\n" ++ "  (def inside ((b Box)) (match b ((Wrap v) (fx* v 8)))))\n" ++ "(import m :as mm)\n" ++ "(def q1 ((b m/Box)) (match b ((m/Wrap v) (fx* v 8))))\n" ++ "(def q2 ((b mm/Box)) (match b ((mm/Wrap v) (fx* v 8))))\n" ++ "(def q3 ((b m/IBox)) (match b ((m/IWrap v) (fx* v 8))))\n" ++ "(def q4 ((b (m/GBox int))) (match b ((mm/GWrap v) (fx* v 8))))\n" ++ "(def q5 ((b (m/GBox i64))) (match b ((mm/GWrap v) (fx* v 8))))\n"),
            ("(module m (export box wrap ibox iwrap gbox gwrap) (type privint int) " ++ "(data box (wrap (val privint))) (data ibox (iwrap (val i64))) (data (gbox a) (gwrap (val a))) " ++ "(def inside ((b box)) (match b ((wrap v) (fx* v 8)))))\n\n" ++ "(import m :as mm)\n\n" ++ "(def q1 ((b m/box)) (match b ((m/wrap v) (fx* v 8))))\n\n" ++ "(def q2 ((b mm/box)) (match b ((mm/wrap v) (fx* v 8))))\n\n" ++ "(def q3 ((b m/ibox)) (match b ((m/iwrap v) (fxshl v 3))))\n\n" ++ "(def q4 ((b (m/gbox int))) (match b ((mm/gwrap v) (fx* v 8))))\n\n" ++ "(def q5 ((b (m/gbox i64))) (match b ((mm/gwrap v) (fx* v 8))))\n"),
            Claws
        ),
        xao_st_t12_prog_laws(
            "t14-match-review-tparam-shadow-and-unchecked",
            ("(type a i64)\n" ++ "(type MyI i64)\n" ++ "(data Mono (MkMono (x MyI)))\n" ++ "(data (GBox a) (GWrap (val a)))\n" ++ "(def o7 ((b (GBox int))) -> int (match (if (null b) b b) ((GWrap v) (fx* v 8))))\n" ++ "(def o10 ((b any)) (match b ((GWrap v) (fx* v 8)) (_ 0)))\n" ++ "(def o11 (b) (match b ((GWrap v) (fx* v 8)) (_ 0)))\n" ++ "(def o16 ((b (GBox i64))) (match b ((GWrap v) (fx* v 8))))\n" ++ "(def o19 ((xs (list i64))) (match xs ((cons h _) (fx* h 8)) (_ 0)))\n" ++ "(def (f MyI) ((m Mono) (b (GBox MyI))) (list (match m ((MkMono x) (fx* x 8))) (match b ((GWrap v) (fx* v 8)))))\n" ++ "(def rv () !actors (recv-match (m (fx* m 8))))\n"),
            ("(type a i64)\n\n(type myi i64)\n\n(data mono (mkmono (x myi)))\n\n(data (gbox a) (gwrap (val a)))\n\n" ++ "(def o7 ((b (gbox int))) -> int (match b ((gwrap v) (fx* v 8))))\n\n" ++ "(def o10 ((b any)) (match b ((gwrap v) (fx* v 8)) (_ 0)))\n\n" ++ "(def o11 (b) (match b ((gwrap v) (fx* v 8)) (_ 0)))\n\n" ++ "(def o16 ((b (gbox i64))) (match b ((gwrap v) (fx* v 8))))\n\n" ++ "(def o19 ((xs (list i64))) (match xs ((cons h _) (fx* h 8)) (_ 0)))\n\n" ++ "(def (f myi) ((m mono) (b (gbox myi))) (list (match m ((mkmono x) (fxshl x 3))) (match b ((gwrap v) (fx* v 8)))))\n\n" ++ "(def rv nil !actors (recv-match (m (fx* m 8))))\n"),
            Claws
        ),
        xao_st_t12_prog_laws(
            "t14-match-shadowing-and-escape",
            ("(data Box (Wrap (val int)) (Plain (n i64)))\n" ++ "(def s1 ((b Box) (v i64)) (list (match b ((Wrap v) (list (let ((v 5)) (fx* v 8)) (fx* v 8))) ((Plain _) (fx* v 8))) (fx* v 8)))\n" ++ "(def s2 ((b Box)) (fx* (match b ((Wrap v) v) ((Plain n) n)) 8))\n" ++ "(def s3 ((b Box)) (let ((x (match b ((Wrap v) v) ((Plain n) n)))) (fx* x 8)))\n" ++ "(def s4 ((b Box)) (match b ((Wrap v) :when (> (fx* v 8) 0) 1) (_ 0)))\n"),
            ("(data box (wrap (val int)) (plain (n i64)))\n\n" ++ "(def s1 ((b box) (v i64)) (list (match b ((wrap v) (list (let ((v 5)) (fxshl v 3)) (fx* v 8))) ((plain _) (fxshl v 3))) (fxshl v 3)))\n\n" ++ "(def s2 ((b box)) (fx* (match b ((wrap v) v) ((plain n) n)) 8))\n\n" ++ "(def s3 ((b box)) (let ((x (match b ((wrap v) v) ((plain n) n)))) (fx* x 8)))\n\n" ++ "(def s4 ((b box)) (match b ((wrap v) :when (> (fx* v 8) 0) 1) (_ 0)))\n"),
            Claws
        )
    ).

%% Wave-T14 live BigInt parity tests: verify original and custom-law-optimized binaries produce identical results
%% across monomorphic int, generic (Box int)/(Box i64) with alias shadowing and untyped construction, and list cons.
% local
% !caps: (!io !fs !exec !try)
% -spec xao_st_test_t14_match_live(any(), any()) -> boolean().
xao_st_test_t14_match_live(Laws, TmpDir) ->
    Blaws = begin
        R = xao_parse_law_forms([[law, 't14-big', [x], ['*', x, 8], [fxshl, x, 3]]]),
        case al_null(al_car(R)) of
            true -> Laws;
            false -> xao_append_fast(Laws, al_cdr(R))
        end
    end,
    xao_all_pass(
        xao_st_t12_live_parity(
            "t14-live-match-bigint-parity",
            ("(data MBox (MWrap (val int)))\n" ++ "(data (GBox a) (GWrap (val a)))\n" ++ "(def f1 ((b MBox)) -> int (match b ((MWrap v) (* v 8))))\n" ++ "(def f2 ((b (GBox int))) -> int (match b ((GWrap v) (* v 8))))\n" ++ "(def f3 ((bb (GBox (GBox int)))) -> int (match bb ((GWrap (GWrap v)) (* v 8))))\n" ++ "(def xa-cli-main () !io\n" ++ "  (let ((big 1000000000000000000000))\n" ++ "    (print (f1 (MWrap big)))\n" ++ "    (print (f2 (GWrap big)))\n" ++ "    (print (f3 (GWrap (GWrap big))))\n" ++ "    0))\n"),
            Blaws,
            TmpDir
        ),
        xao_st_t12_live_parity(
            "t14-live-review-triggers-parity",
            ("(type a i64)\n" ++ "(data (GBox a) (GWrap (val a)))\n" ++ "(data IBox (IWrap (val i64)))\n" ++ "(def o7 ((b (GBox int))) -> int (match (if (null b) b b) ((GWrap v) (* v 8))))\n" ++ "(def o10 ((b any)) (match b ((GWrap v) (* v 8)) (_ 0)))\n" ++ "(def o11 (b) (match b ((GWrap v) (* v 8)) (_ 0)))\n" ++ "(def o16 ((b (GBox i64))) (match b ((GWrap v) (* v 8))))\n" ++ "(def o18 ((b IBox)) (match b ((IWrap v) (* v 8))))\n" ++ "(def o19 ((xs (list i64))) (match xs ((cons h _) (* h 8)) (_ 0)))\n" ++ "(def wrap (x) (GWrap x))\n" ++ "(def mkl (x) (list x))\n" ++ "(def xa-cli-main () !io\n" ++ "  (let ((big 1000000000000000000000))\n" ++ "    (print (o7 (GWrap big)))\n" ++ "    (print (o10 (GWrap big)))\n" ++ "    (print (o11 (GWrap big)))\n" ++ "    (print (o16 (wrap big)))\n" ++ "    (print (o18 (IWrap 5)))\n" ++ "    (print (o19 (mkl big)))\n" ++ "    0))\n"),
            Blaws,
            TmpDir
        ),
        xao_st_t12_live_parity(
            "t14-live-raw-struct-and-generic-accessor-parity",
            ("(struct S (x i64))\n" ++ "(data (GBox a) (GWrap (val a)))\n" ++ "(data OuterG (OGWrap (inner (GBox int))))\n" ++ "(def f ((s S)) (match s ((S x) (* x 8))))\n" ++ "(def g ((s S)) (* (S-x s) 8))\n" ++ "(def param-gbox ((b (GBox int))) (* (GWrap-val b) 8))\n" ++ "(def match-gacc ((o OuterG)) (match o ((OGWrap b) (* (GWrap-val b) 8))))\n" ++ "(def xa-cli-main () !io\n" ++ "  (let ((s (make-S 2000000000000000000)) (big 1000000000000000000000))\n" ++ "    (print (f s))\n" ++ "    (print (g s))\n" ++ "    (print (param-gbox (GWrap big)))\n" ++ "    (print (match-gacc (OGWrap (GWrap big))))\n" ++ "    0))\n"),
            Blaws,
            TmpDir
        )
    ).

%% Wave-T12 acceptance and preservation gate: alien-opt must never corrupt the three new surface forms while it
%% keeps optimizing the rest of the same program.
% !caps: (!io !fs !exec !try)
% -spec xao_st_test_t12(any(), any()) -> boolean().
xao_st_test_t12(Laws, TmpDir) ->
    Claws = xao_st_t12_custom_laws(Laws),
    xao_all_pass(
        xao_st_test_t12_symbol_types(Laws),
        xao_st_test_t12_length_vars(Laws),
        xao_st_test_t12_refinements(Laws),
        xao_st_test_t12_review(Laws),
        xao_st_test_t12_review_b(Laws, TmpDir),
        xao_st_test_t14_match_basic(Claws),
        xao_st_test_t14_match_advanced(Claws),
        xao_st_test_t14_match_live(Laws, TmpDir)
    ).

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

al_wrap(X) when is_integer(X) ->
    ((X + (1 bsl 60)) band ((1 bsl 61) - 1)) - (1 bsl 60).

al_vec(Xs) -> {al_vec, Xs}.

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

al_int(X) when is_integer(X) -> X;
al_int(X) when is_float(X) -> trunc(X);
al_int(S) when is_list(S) ->
    case string:to_integer(string:trim(S, leading)) of
        {N, _} when is_integer(N) -> N;
        _ -> 0
    end.

al_f64(X) when is_float(X) -> X;
al_f64(X) when is_integer(X) ->
    try float(X)
    catch
        error:badarg -> case X < 0 of true -> al_neg_inf; false -> al_inf end;
        error:badarith -> case X < 0 of true -> al_neg_inf; false -> al_inf end
    end;
al_f64(S) when is_list(S) ->
    case string:to_float(S) of
        {F, _} when is_float(F) -> F;
        _ -> al_f64(al_int(S))
    end.

al_sym(S) when is_list(S) -> list_to_atom(S);
al_sym(A) when is_atom(A) -> A.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

