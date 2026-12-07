% [Alien pure view (erlang) | 7 fns, 0 structs | 7 effectful]
-module(alien_mod).
-export([xao_st_test_t18/1]).

%% Verifies `xao-collect-match-subpat-vars` on type patterns and record patterns (puns, subpats, defaults, keys).
% local
% !caps: !io
% -spec xao_st_t18_binders() -> boolean().
xao_st_t18_binders() ->
    V1 = xao_collect_match_subpat_vars([':', x, i64], nil),
    V2 = xao_collect_match_subpat_vars([':', x, ['or', i64, str]], nil),
    V3 = xao_collect_match_subpat_vars(
        [record, [':host'], [':port', p], [':timeout', ':opt', tmo, ['+', a, 1]], '&open'],
        nil
    ),
    V4 = xao_collect_match_subpat_vars(
        [record, [':_'], [':t'], [':nil'], [':a', ':opt', '_', ['+', b, 1]]],
        nil
    ),
    V5 = xao_collect_match_subpat_vars([record, [':a', [':', x, i64]], [':b', ':opt', [cons, y, z]]], nil),
    xao_st_report(
        "t18-pattern-binder-collection",
        ((V1 =:= [x]) andalso
            (V2 =:= [x]) andalso
            (not al_null(member(host, V3))) andalso
            (not al_null(member(p, V3))) andalso
            (not al_null(member(tmo, V3))) andalso
            (al_len(V3) =:= 3) andalso
            (V4 =:= nil orelse V4 =:= []) andalso
            (not al_null(member(x, V5))) andalso
            (not al_null(member(y, V5))) andalso
            (not al_null(member(z, V5))) andalso
            (al_len(V5) =:= 3)),
        "(: p T) collects only p; record collects puns, subpats, and default binders only"
    ).

%% Verifies reserved-name and ->> bad-head parity for if-some/when-some/if-match/when-match and default ->> checks.
% local
% !caps: !io
% -spec xao_st_t18_reserved_and_thread() -> boolean().
xao_st_t18_reserved_and_thread() ->
    xao_st_report(
        "t18-reserved-and-thread-heads",
        case al_truthy(xao_macro_reserved_p('if-some')) of
            true ->
                case al_truthy(xao_macro_reserved_p('when-some')) of
                    true ->
                        case al_truthy(xao_macro_reserved_p('if-match')) of
                            true ->
                                case al_truthy(xao_macro_reserved_p('when-match')) of
                                    true ->
                                        case al_truthy(xao_thread_bad_head_p("if-some")) of
                                            true ->
                                                case al_truthy(xao_thread_bad_head_p("when-some")) of
                                                    true ->
                                                        case al_truthy(xao_thread_bad_head_p("if-match")) of
                                                            true ->
                                                                case al_truthy(xao_thread_bad_head_p("when-match")) of
                                                                    true ->
                                                                        case al_null(al_car(xao_parse_program("(def f () (->> 1 (if-some (x 2))))"))) of
                                                                            true ->
                                                                                case al_null(al_car(xao_parse_program("(def f () (->> 1 (when-match _ 2)))"))) of
                                                                                    true ->
                                                                                        case al_null(al_car(xao_parse_program("(def f (v) (match v ((record (:a :opt x (->>))) x)))"))) of
                                                                                            true ->
                                                                                                al_car(xao_parse_program("(def f (v) (match v ((record (:a :opt x (->> 1 inc))) x)))"));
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
                end;
            false -> nil
        end,
        "if-some/when-some/if-match/when-match reserved and bad ->> heads; defaults checked for ->>"
    ).

%% Verifies purity tracking of record defaults and the four binding forms (with exact binder scoping).
% local
% !caps: !io
% -spec xao_st_t18_purity() -> boolean().
xao_st_t18_purity() ->
    xao_st_report(
        "t18-purity-defaults-and-binding-forms",
        case al_truthy(xao_pure_expr_p([match, v, [[record, [':a', x], [':b', ':opt', y, ['+', 1, 2]]], ['+', x, y]]])) of
            true ->
                case al_null(xao_pure_expr_p([match, v, [[record, [':a', x], [':b', ':opt', y, [print, 1]]], ['+', x, y]]])) of
                    true ->
                        case al_truthy(xao_pure_expr_p(['if-some', [[x, 1], [y, ['+', x, 2]]], ['+', x, y], 0])) of
                            true ->
                                case al_null(xao_pure_expr_p(['if-some', [[x, 1], [y, [print, x]]], ['+', x, y], 0])) of
                                    true ->
                                        case al_null(xao_pure_expr_p(['if-some', [x, 1], x, [print, 0]])) of
                                            true ->
                                                case al_truthy(xao_pure_expr_p(['when-some', [x, 1], ['+', x, 2]])) of
                                                    true ->
                                                        case al_truthy(xao_pure_expr_p(['if-match', [record, [':a', x], [':b', ':opt', y, ['+', 1, 2]]], v, ['+', x, y], 0])) of
                                                            true ->
                                                                case al_null(xao_pure_expr_p(['if-match', [record, [':a', x], [':b', ':opt', y, [print, 1]]], v, ['+', x, y], 0])) of
                                                                    true ->
                                                                        xao_pure_expr_p(['when-match', [':', x, i64], v, ['+', x, 1]]);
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
        end,
        "record defaults and if-some/when-some/if-match/when-match purity classification"
    ).

%% Verifies optimizations never rewrite inside a type of (: p T) or a record key, never rewrite a
%% variable/builtin shadowed by a record pun or pattern binder, and DO rewrite defaults in enclosing scope.
% local
% !caps: (!io !fs-ro !try)
% -spec xao_st_t18_pattern_rewrites(any()) -> boolean().
xao_st_t18_pattern_rewrites(Laws) ->
    xao_all_pass(
        xao_st_t15_chk(
            "t18-no-rewrite-in-type-or-key",
            ("(type Pos (i64 it (> it (fx+ 0 0))))\n" ++ "(def f ((v any) (n i64)) -> i64 (match v ((: x (i64 it (> it (fx+ 1 0)))) (fx+ n 0)) ((record (:a x)) (fx+ n 0)) (_ 0)))\n"),
            [
                "(: x (i64 it (> it (fx+ 1 0))))",
                "(record (:a x))",
                "((: x (i64 it (> it (fx+ 1 0)))) n)",
                "((record (:a x)) n)"
            ],
            ["(fx+ n 0)"],
            1,
            Laws
        ),
        xao_st_t15_chk(
            "t18-type-name-does-not-shadow-body",
            "(def f ((i64 i64) v) -> i64 (match v ((: x i64) (fx+ i64 0)) (_ 0)))\n",
            ["((: x i64) i64)"],
            ["(fx+ i64 0)"],
            1,
            Laws
        ),
        xao_st_t15_chk(
            "t18-pun-shadows-builtin-and-litget",
            ("(def f ((x i64) v) (match v ((record (:fx+)) (fx+ x 0)) ((record (:get)) (get (map ':a 1) ':a)) (_ 0)))\n" ++ xao_st_t15_sib()),
            [
                "((record (:fx+)) (fx+ x 0))",
                "((record (:get)) (get (map ':a 1) ':a))",
                "(def sib ((x i64)) -> i64 7)"
            ],
            nil,
            1,
            Laws
        ),
        xao_st_t15_chk(
            "t18-default-rewritten-in-enclosing-scope-body-shadowed",
            "(def f ((x i64) v) (match v ((record (:a :opt x (fx+ x 0))) (fx* x 8)) ((record (:x)) (fx* x 8)) (_ 0)))\n",
            ["((record (:a :opt x x)) (fx* x 8))", "((record (:x)) (fx* x 8))"],
            ["(fx+ x 0)"],
            1,
            Laws
        ),
        xao_st_t15_chk(
            "t18-nested-default-rewritten-and-taint-safe",
            "(def g ((x i64) (bi int) v) (match v ((record (:k (record (:m :opt m (fx+ x 0)))) (:q :opt q (fx* bi 8))) (list m q)) (_ nil)))\n",
            ["(:m :opt m x)", "(:q :opt q (fx* bi 8))"],
            ["(fx+ x 0)"],
            1,
            Laws
        )
    ).

%% Verifies scoping, shadowing, taint, and optimization for if-some, when-some, if-match, and when-match.
% local
% !caps: (!io !fs-ro !try)
% -spec xao_st_t18_binding_forms(any()) -> boolean().
xao_st_t18_binding_forms(Laws) ->
    xao_all_pass(
        xao_st_t15_chk(
            "t18-if-some-sequential-shadow-and-else-scope",
            "(def f ((a i64) b) (if-some ((fx+ b) (y (fx+ a 0))) (fx+ a 0) (fx+ a 0)))\n",
            ["(if-some ((fx+ b) (y (fx+ a 0))) (fx+ a 0) a)"],
            nil,
            1,
            Laws
        ),
        xao_st_t15_chk(
            "t18-if-some-and-when-some-rewrites",
            ("(def f1 ((a i64)) (if-some (x (fx+ a 0)) (fx+ a 0) (fx+ a 0)))\n" ++ "(def f2 ((a i64)) (when-some ((x (fx+ a 0)) ((y i64) (fx+ a 0))) (fx+ y 0)))\n"),
            ["(if-some (x a) a a)", "(when-some ((x a) ((y i64) a)) y)"],
            ["(fx+ a 0)", "(fx+ y 0)"],
            2,
            Laws
        ),
        xao_st_t15_chk(
            "t18-if-match-scoping-and-default-rewrite",
            ("(def m1 ((x i64) v) (if-match (record (:a :opt x (fx+ x 0))) v (fx* x 8) (fx+ x 0)))\n" ++ "(def m2 ((x i64) v) (if-match (record (:fx+)) v (fx+ x 0) (fx+ x 0)))\n" ++ "(def m3 ((x i64) v) (when-match (: y i64) (fx+ x 0) (fx+ x 0)))\n"),
            [
                "(if-match (record (:a :opt x x)) v (fx* x 8) x)",
                "(if-match (record (:fx+)) v (fx+ x 0) x)",
                "(when-match (: y i64) x x)"
            ],
            nil,
            3,
            Laws
        )
    ).

%% Verifies that the independent congruence verifier accepts legal default rewrites and rejects forged type/key/binder rewrites.
% local
% !caps: !io
% -spec xao_st_t18_verifier(any()) -> boolean().
xao_st_t18_verifier(Laws) ->
    Lmap = xao_build_law_map(Laws),
    Iv = al_put(#{}, x, fix),
    xao_st_report(
        "t18-pattern-congruence-verifier",
        case al_truthy(xao_t18_vstep_pat(
            [record, [':a', ':opt', y, ['fx+', x, 0]]],
            [record, [':a', ':opt', y, x]],
            'fxadd-zero-r',
            fwd,
            Lmap,
            nil,
            #{},
            Iv,
            nil
        )) of
            true ->
                (al_null(xao_t18_vstep_pat(
                        [':', y, ['fx+', x, 0]],
                        [':', y, x],
                        'fxadd-zero-r',
                        fwd,
                        Lmap,
                        nil,
                        #{},
                        Iv,
                        nil
                    )) andalso
                    al_null(xao_t18_vstep_pat(
                        [record, [':a', y]],
                        [record, [':b', y]],
                        'fxadd-zero-r',
                        fwd,
                        Lmap,
                        nil,
                        #{},
                        Iv,
                        nil
                    )) andalso
                    al_null(xao_t18_vstep_pat(
                        [record, [':a', ':opt', y, x]],
                        [record, [':a', ':opt', z, x]],
                        'fxadd-zero-r',
                        fwd,
                        Lmap,
                        nil,
                        #{},
                        Iv,
                        nil
                    )));
            false -> nil
        end,
        "verifier accepts default rewrites and rejects forged type, key, or binder changes"
    ).

%% Wave-T18 Pillar A gate for alien-opt.
% !caps: (!io !fs-ro !try)
% -spec xao_st_test_t18(any()) -> boolean().
xao_st_test_t18(Laws) ->
    xao_all_pass(
        xao_st_t18_binders(),
        xao_st_t18_reserved_and_thread(),
        xao_st_t18_purity(),
        xao_st_t18_pattern_rewrites(Laws),
        xao_st_t18_binding_forms(Laws),
        xao_st_t18_verifier(Laws)
    ).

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

al_car([H | _]) -> H;
al_car(_) -> nil.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

