% [Alien pure view (erlang) | 6 fns, 0 structs | 4 effectful]
-module(alien_mod).
-export([xao_st_test_t21/1]).

%% Build a depth-9 nested linear length expression `(+ 1 (+ 1 ...))` to verify the depth-8 parse budget.
% local
% -spec xao_st_t21_deep_len(integer()) -> any().
xao_st_t21_deep_len(D) ->
    case (D =< 0) of
        true -> n;
        false -> ['+', 1, xao_st_t21_deep_len(al_wrap((D - 1)))]
    end.

%% Build a 9-variable map `v1..v9` to verify the 8-distinct-variable length budget.
% local
xao_st_t21_nine_tpset() ->
    al_put(al_put(al_put(al_put(al_put(al_put(al_put(al_put(al_put(#{}, "v1", true), "v2", true), "v3", true), "v4", true), "v5", true), "v6", true), "v7", true), "v8", true), "v9", true).

%% Verify linear length grammar acceptance across all six families, `!`/`&`, `(? ...)`, `fn`, and return splitting.
% local
% !caps: !io
% -spec xao_st_t21_len_grammar_ok() -> boolean().
xao_st_t21_len_grammar_ok() ->
    Tp = al_put(al_put(#{}, "m", true), "n", true),
    Tp9 = xao_st_t21_nine_tpset(),
    OkPos = xao_proper_list_all_p(
        [
            [vec, i64, ['+', m, n]],
            ['!vec', i64, ['+', m, n]],
            ['&vec', i64, ['+', m, n]],
            ['i64-vec', ['+', m, 1]],
            ['!i64-vec', ['-', m, 1]],
            ['&i64-vec', ['*', 2, n]],
            ['f64-vec', ['*', n, 3]],
            ['!f64-vec', ['+', 1, ['*', 2, n]]],
            ['&f64-vec', ['-', ['+', m, n], 1]],
            ['f32-vec', ['+', m, n, 1, 2, 3, 4, 5, 6]],
            ['!f32-vec', ['*', 0, n]],
            ['&f32-vec', ['*', 1048576, n]],
            ['i32-vec', ['-', ['+', 1048576, n], 1048576]],
            ['!i32-vec', ['+', m, n]],
            ['&i32-vec', ['-', m, n]],
            ['u8-vec', ['+', ['*', 2, m], ['*', 3, n]]],
            ['!u8-vec', ['+', 1, n]],
            ['&u8-vec', ['+', m, 0]],
            ['?', [vec, i64, ['+', m, n]]],
            ['?', ['f64-vec', ['-', n, 1]]],
            [fn, [[vec, i64, m], [vec, i64, n]], [vec, i64, ['+', m, n]]],
            [record, [':v', [vec, i64, n]], [':w', ['f64-vec', 4]]]
        ],
        fun(Ty) -> xao_type_expr_p_with(Ty, Tp, nil) end
    ),
    Ok8v = xao_type_expr_p_with([vec, i64, ['+', v1, v2, v3, v4, v5, v6, v7, v8]], Tp9, nil),
    Ok9term = xao_type_expr_p_with([vec, i64, ['+', 1, ['+', v1, v2, v3, v4, v5, v6, v7, v8]]], Tp9, nil),
    OkRetNosplit = ((xao_split_ret_refinement_with(['f64-vec', ['+', m, n]], Tp) =:= [['f64-vec', ['+', m, n]]]) andalso
        (xao_split_ret_refinement_with(['!i64-vec', ['-', n, 1]], Tp) =:= [['!i64-vec', ['-', n, 1]]]) andalso
        (xao_split_ret_refinement_with([['f64-vec', ['+', m, n]], ['>', ['f64-vec-len', result], 0]], Tp) =:= al_cons(['f64-vec', ['+', m, n]], ['>', ['f64-vec-len', result], 0]))),
    xao_st_report(
        "t21c-len-grammar-accept",
        case al_truthy(OkPos) of
            true ->
                case al_truthy(Ok8v) of
                    true ->
                        case al_truthy(Ok9term) of true -> OkRetNosplit; false -> nil end;
                    false -> nil
                end;
            false -> nil
        end,
        "compound linear lengths across six families, !/&, (? ...), fn, 8 vars, 9-term sum, and return split"
    ).

%% Verify linear length grammar rejections: C1 negative const, C2 nonlinear, C7 budgets/overflow, C8 ops, C9 record field.
% local
% !caps: !io
% -spec xao_st_t21_len_grammar_rej() -> boolean().
xao_st_t21_len_grammar_rej() ->
    Tp = al_put(al_put(#{}, "m", true), "n", true),
    Tp9 = xao_st_t21_nine_tpset(),
    OkNeg = xao_proper_list_all_p(
        [
            [vec, i64, ['-', 2, 5]],
            ['f64-vec', ['-', 0, 1]],
            [vec, i64, ['*', m, n]],
            ['f64-vec', ['*', ['+', m, 1], ['+', n, 1]]],
            [vec, i64, ['/', n, 2]],
            [vec, i64, [mod, n, 2]],
            [vec, i64, ['+', n]],
            [vec, i64, ['+', 1, 2, 3, 4, 5, 6, 7, 8, 9]],
            [vec, i64, ['-', n]],
            [vec, i64, ['-', m, n, 1]],
            [vec, i64, ['*', -1, n]],
            [vec, i64, ['*', 1048577, n]],
            [vec, i64, ['*', 1048576, ['*', 2, n]]],
            [vec, i64, ['+', 1048576, 1]],
            [vec, i64, ['+', m, k]],
            [vec, n, ['+', n, 1]],
            [list, ['i64-vec', ['+', m, n]]],
            [record, [':v', [vec, i64, ['+', m, n]]]],
            [vec, i64, xao_st_t21_deep_len(9)]
        ],
        fun(Ty) -> al_null(xao_type_expr_p_with(Ty, Tp, true)) end
    ),
    Ok9v = al_null(xao_type_expr_p_with([vec, i64, ['+', v1, ['+', v2, v3, v4, v5, v6, v7, v8, v9]]], Tp9, true)),
    xao_st_report(
        "t21c-len-grammar-reject",
        case al_truthy(OkNeg) of true -> Ok9v; false -> nil end,
        "C1 negative const, C2 nonlinear, C7 budgets/canon overflow, C8 ops, C9 record field, role clash rejected"
    ).

%% Verify the six Pillar C builtins are pure and allocating (never total, never int/fix, never dropped, shadowing respected).
% local
% !caps: !io
% -spec xao_st_t21_builtins_and_guards(any()) -> boolean().
xao_st_t21_builtins_and_guards(Laws) ->
    BiOps = ['vec-append', 'vec-push', 'vec-sub', 'vec-take', 'vec-drop', 'vec-tail'],
    OkPure = xao_proper_list_all_p(BiOps, fun(Op) -> xao_pure_op_p(Op) end),
    OkNontotal = (al_null(xao_total_expr_p(['vec-append', a, b], al_put(al_put(#{}, a, true), b, true), #{})) andalso
        al_null(xao_total_expr_p(['vec-push', v, 1], al_put(#{}, v, true), #{})) andalso
        al_null(xao_total_expr_p(['vec-sub', v, 0, 1], al_put(#{}, v, true), #{})) andalso
        al_null(xao_total_expr_p(['vec-take', v, 1], al_put(#{}, v, true), #{})) andalso
        al_null(xao_total_expr_p(['vec-drop', v, 1], al_put(#{}, v, true), #{})) andalso
        al_null(xao_total_expr_p(['vec-tail', v], al_put(#{}, v, true), #{})) andalso
        al_null(xao_int_result_p(['vec-push', v, 1], #{}, #{})) andalso
        al_null(xao_fix_result_p(['vec-tail', v], #{}, #{}))),
    OkShadow = case al_truthy(xao_pure_expr_p(['vec-append', a, b])) of
        true ->
            (al_null(xao_pure_expr_sh_p(['vec-append', a, b], al_put(#{}, 'vec-append', true), nil)) andalso
                al_null(xao_pure_expr_sh_p(['vec-push', v, x], al_put(#{}, 'vec-push', true), nil)) andalso
                al_null(xao_pure_expr_sh_p(['vec-sub', v, 0, 1], al_put(#{}, 'vec-sub', true), nil)) andalso
                al_null(xao_pure_expr_sh_p(['vec-take', v, 1], al_put(#{}, 'vec-take', true), nil)) andalso
                al_null(xao_pure_expr_sh_p(['vec-drop', v, 1], al_put(#{}, 'vec-drop', true), nil)) andalso
                al_null(xao_pure_expr_sh_p(['vec-tail', v], al_put(#{}, 'vec-tail', true), nil)));
        false -> nil
    end,
    xao_all_pass(
        xao_st_report(
            "t21c-builtins-pure-nontotal-shadow",
            case al_truthy(OkPure) of
                true ->
                    case al_truthy(OkNontotal) of true -> OkShadow; false -> nil end;
                false -> nil
            end,
            "six builtins are pure, non-total, non-int, and respect lexical shadowing"
        ),
        xao_st_check_prog(
            "t21c-no-drop-partial-and-guards-preserved",
            ("(def (f m n) ((a (vec i64 m)) (b (vec i64 n)) (k i64)) -> (vec i64 (+ m n))\n" ++ "  (let ((_dead (car (cons 1 (vec-tail a)))))\n" ++ "    (if (fx>= k 0) (vec-append a (vec-sub b (fx+ 0 0) (len b))) (vec-append a b))))\n" ++ "(def (g n) ((v (f64-vec n)) (x i64)) -> (f64-vec (+ n 1))\n" ++ "  (vec-push v (fx+ x 0)))\n" ++ "(def keep-guard ((a (vec i64)) (b (vec i64))) -> (vec i64)\n" ++ "  (if (fx= (len a) (len b)) (vec-append a b) (vec-append a b)))\n" ++ "(def keep-nonint ((v (vec i64))) -> i64\n" ++ "  (let ((x (vec-push v 1))) (fx+ x 0)))\n" ++ "(def (clash n) ((a (vec n (+ n 1)))) -> i64 (fx+ 1 2))\n" ++ "(def (bad-rec m n) ((r (record (:v (vec i64 (+ m n)))))) -> i64 (fx+ 1 2))\n"),
            [
                [
                    def,
                    [f, m, n],
                    [[a, [vec, i64, m]], [b, [vec, i64, n]], [k, i64]],
                    '->',
                    [vec, i64, ['+', m, n]],
                    [
                        'let',
                        [['_dead', [car, [cons, 1, ['vec-tail', a]]]]],
                        ['if', ['fx>=', k, 0], ['vec-append', a, ['vec-sub', b, 0, [len, b]]], ['vec-append', a, b]]
                    ]
                ],
                [def, [g, n], [[v, ['f64-vec', n]], [x, i64]], '->', ['f64-vec', ['+', n, 1]], ['vec-push', v, x]],
                [
                    def,
                    'keep-guard',
                    [[a, [vec, i64]], [b, [vec, i64]]],
                    '->',
                    [vec, i64],
                    ['if', ['fx=', [len, a], [len, b]], ['vec-append', a, b], ['vec-append', a, b]]
                ],
                [
                    def,
                    'keep-nonint',
                    [[v, [vec, i64]]],
                    '->',
                    i64,
                    ['let', [[x, ['vec-push', v, 1]]], ['fx+', x, 0]]
                ],
                [def, [clash, n], [[a, [vec, n, ['+', n, 1]]]], '->', i64, ['fx+', 1, 2]],
                [def, ['bad-rec', m, n], [[r, [record, [':v', [vec, i64, ['+', m, n]]]]]], '->', i64, ['fx+', 1, 2]]
            ],
            Laws
        ),
        xao_st_check_prog(
            "t21c-shadowed-builtin-opaque",
            ("(def vec-push (v x) !io (print x) v)\n" ++ "(def caller ((v (vec i64)) (x i64)) -> (vec i64) !io\n" ++ "  (if (fx= x 0) (vec-push v (fx+ x 0)) (vec-push v x)))\n" ++ "(def local-shadow ((v (vec i64)) (x i64)) -> i64\n" ++ "  (let ((vec-tail (lambda (u) (fx+ 1 2)))) (car (cons (fx+ x 0) (funcall vec-tail v)))))\n"),
            [
                [def, 'vec-push', [v, x], '!io', [print, x], v],
                [
                    def,
                    caller,
                    [[v, [vec, i64]], [x, i64]],
                    '->',
                    [vec, i64],
                    '!io',
                    ['if', ['fx=', x, 0], ['vec-push', v, x], ['vec-push', v, x]]
                ],
                [
                    def,
                    'local-shadow',
                    [[v, [vec, i64]], [x, i64]],
                    '->',
                    i64,
                    ['let', [['vec-tail', [lambda, [u], 3]]], [car, [cons, x, [funcall, 'vec-tail', v]]]]
                ]
            ],
            Laws
        )
    ).

%% Run all Wave-T21 Pillar C optimizer self-tests.
% !caps: !io
% -spec xao_st_test_t21(any()) -> boolean().
xao_st_test_t21(Laws) ->
    xao_all_pass(
        xao_st_t21_len_grammar_ok(),
        xao_st_t21_len_grammar_rej(),
        xao_st_t21_builtins_and_guards(Laws)
    ).

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

al_wrap(X) when is_integer(X) ->
    ((X + (1 bsl 60)) band ((1 bsl 61) - 1)) - (1 bsl 60).

al_put(M, K, V) when is_map(M) -> maps:put(K, V, M);
al_put({al_vec, L}, I, V) ->
    Len = length(L),
    K = case I < 0 of true -> Len + I; false -> I end,
    {Prefix, [_ | Suffix]} = lists:split(K, L),
    {al_vec, Prefix ++ [V | Suffix]}.

al_cons(H, nil) -> [H];
al_cons(H, T) -> [H | T].

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

