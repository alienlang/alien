% [Alien pure view (erlang) | 14 fns, 0 structs | 14 effectful]
-module(alien_mod).
-export([xae_test_t12/0, xae_test_t12_sing/0, xae_test_t12_sing_pos/0, xae_test_t12_case/0, xae_test_t12_case_bad/0, xae_test_t12_len/0, xae_test_t12_len_bad/0, xae_test_t12_refine/0, xae_test_t12_refine_bad/0, xae_test_t12_fields/0, xae_test_t12_vecset/0, xae_test_t12_binder/0, xae_test_t12_static/0, xae_test_t12_static_bad/0]).

%% Suite 18: Wave-T12 evaluator surface features. Each part is a separate assertion group so no self-test
%% function approaches the function size cap.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_t12() ->
    case al_truthy(xae_test_t12_sing()) of
        true ->
            case al_truthy(xae_test_t12_sing_pos()) of
                true ->
                    case al_truthy(xae_test_t12_case()) of
                        true ->
                            case al_truthy(xae_test_t12_case_bad()) of
                                true ->
                                    case al_truthy(xae_test_t12_len()) of
                                        true ->
                                            case al_truthy(xae_test_t12_len_bad()) of
                                                true ->
                                                    case al_truthy(xae_test_t12_refine()) of
                                                        true ->
                                                            case al_truthy(xae_test_t12_refine_bad()) of
                                                                true ->
                                                                    case al_truthy(xae_test_t12_fields()) of
                                                                        true ->
                                                                            case al_truthy(xae_test_t12_vecset()) of
                                                                                true ->
                                                                                    case al_truthy(xae_test_t12_binder()) of
                                                                                        true ->
                                                                                            case al_truthy(xae_test_t12_static()) of true -> xae_test_t12_static_bad(); false -> nil end;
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
    end.

%% Suite 18 part 1: a singleton symbol literal type guards its one inhabitant, widens into `sym`, and never
%% accepts a different symbol or a non-symbol (`sym` does not narrow into a singleton).
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_t12_sing() ->
    case al_truthy(xae_assert_run("t12-sing-accept", "(def f ((x 'ok)) -> i64 1) (f 'ok)", 1, xae_make_env())) of
        true ->
            case al_truthy(xae_assert_run("t12-sing-case-insensitive", "(def f ((x 'ok)) -> i64 1) (f 'OK)", 1, xae_make_env())) of
                true ->
                    case al_truthy(xae_assert_err_msg(
                        "t12-sing-reject-other-sym",
                        "(def f ((x 'ok)) -> i64 1) (f 'nope)",
                        "Type error: expected 'ok",
                        xae_make_env()
                    )) of
                        true ->
                            case al_truthy(xae_assert_err_msg(
                                "t12-sing-reject-nonsym",
                                "(def f ((x 'ok)) -> i64 1) (f 3)",
                                "Type error: expected 'ok",
                                xae_make_env()
                            )) of
                                true ->
                                    case al_truthy(xae_assert_err_msg(
                                        "t12-sing-reject-nil",
                                        "(def f ((x 'ok)) -> i64 1) (f nil)",
                                        "Type error: expected 'ok",
                                        xae_make_env()
                                    )) of
                                        true ->
                                            case al_truthy(xae_assert_run(
                                                "t12-sing-widen-into-sym",
                                                "(def narrow ((x 'ok)) -> sym x) (def wide ((s sym)) -> i64 1) (wide (narrow 'ok))",
                                                1,
                                                xae_make_env()
                                            )) of
                                                true ->
                                                    case al_truthy(xae_assert_err_msg(
                                                        "t12-sing-runtime-guard-from-any",
                                                        "(def wide ((s any)) -> 'ok s) (wide 'other)",
                                                        "Type error: expected 'ok",
                                                        xae_make_env()
                                                    )) of
                                                        true ->
                                                            case al_truthy(xae_assert_run(
                                                                "t12-sing-union-members",
                                                                "(def f ((m (or 'get 'post 'put 'delete))) -> i64 1) (list (f 'get) (f 'delete))",
                                                                [1, 1],
                                                                xae_make_env()
                                                            )) of
                                                                true ->
                                                                    case al_truthy(xae_assert_err_msg(
                                                                        "t12-sing-union-reject",
                                                                        "(def f ((m (or 'get 'post))) -> i64 1) (f 'patch)",
                                                                        "Type error: expected 'get | 'post",
                                                                        xae_make_env()
                                                                    )) of
                                                                        true ->
                                                                            xae_assert_run(
                                                                                "t12-sing-mixed-union",
                                                                                "(def f ((m (or 'ok str))) -> i64 1) (list (f 'ok) (f \"s\"))",
                                                                                [1, 1],
                                                                                xae_make_env()
                                                                            );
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
    end.

%% Suite 18 part 2: singleton types are legal in every type position the shared Wave-T12 contract names.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_t12_sing_pos() ->
    case al_truthy(xae_assert_run("t12-sing-pos-return", "(def f ((x i64)) -> 'ok 'ok) (f 1)", ok, xae_make_env())) of
        true ->
            case al_truthy(xae_assert_run(
                "t12-sing-pos-opt",
                "(def f ((x (? 'ok))) -> i64 1) (list (f 'ok) (f nil))",
                [1, 1],
                xae_make_env()
            )) of
                true ->
                    case al_truthy(xae_assert_run(
                        "t12-sing-pos-list-vec-pvec",
                        "(def f ((a (list 'ok)) (b (vec 'ok)) (c (pvec 'ok))) -> i64 1)\n       (f (list 'ok) (vec 'ok) (pvec-push (pvec-empty) 'ok))",
                        1,
                        xae_make_env()
                    )) of
                        true ->
                            case al_truthy(xae_assert_run(
                                "t12-sing-pos-map-tuple",
                                "(def f ((m (map str 'ok)) (p (tuple 'ok i64))) -> i64 1)\n       (f (map \"k\" 'ok) (vec 'ok 2))",
                                1,
                                xae_make_env()
                            )) of
                                true ->
                                    case al_truthy(xae_assert_run(
                                        "t12-sing-pos-fn-and-values",
                                        "(def f ((g (fn ('ok) i64))) -> (values 'ok i64) (values 'ok (g 'ok)))\n       (mv-let (a b) (f (lambda ((x 'ok)) -> i64 7)) (list a b))",
                                        [ok, 7],
                                        xae_make_env()
                                    )) of
                                        true ->
                                            case al_truthy(xae_assert_run(
                                                "t12-sing-pos-struct-and-data",
                                                "(struct S (k 'ok) (n i64)) (data D (Leaf (k 'ok)) (Node (n i64)))\n       (list (S-k (make-S 'ok 1)) (Leaf-k (Leaf 'ok)))",
                                                [ok, ok],
                                                xae_make_env()
                                            )) of
                                                true ->
                                                    case al_truthy(xae_assert_err_msg(
                                                        "t12-sing-pos-struct-field-guard",
                                                        "(struct S (k 'ok)) (make-S 'nope)",
                                                        "Type error: expected 'ok",
                                                        xae_make_env()
                                                    )) of
                                                        true ->
                                                            case al_truthy(xae_assert_run(
                                                                "t12-sing-pos-alias-and-bind",
                                                                "(type Status (or 'ok 'err)) (def f ((s Status)) -> i64 1)\n       (bind (a) (values 'err) (f a))",
                                                                1,
                                                                xae_make_env()
                                                            )) of
                                                                true ->
                                                                    case al_truthy(xae_assert_run(
                                                                        "t12-sing-pos-lambda-and-future",
                                                                        "(def f ((g (fn () (future 'ok)))) -> i64 1) (f (lambda () -> (future 'ok) (future 'ok)))",
                                                                        1,
                                                                        xae_make_env()
                                                                    )) of
                                                                        true ->
                                                                            case al_truthy(xae_assert_err_msg(
                                                                                "t12-sing-reject-quoted-nil",
                                                                                "(def f ((x 'nil)) -> i64 1) 1",
                                                                                "Type error: invalid singleton symbol literal type",
                                                                                xae_make_env()
                                                                            )) of
                                                                                true ->
                                                                                    case al_truthy(xae_assert_err_msg(
                                                                                        "t12-sing-reject-quoted-t",
                                                                                        "(def f ((x 't)) -> i64 1) 1",
                                                                                        "Type error: invalid singleton symbol literal type",
                                                                                        xae_make_env()
                                                                                    )) of
                                                                                        true ->
                                                                                            case al_truthy(xae_assert_err_msg(
                                                                                                "t12-sing-reject-quoted-list",
                                                                                                "(def f ((x '(a b))) -> i64 1) 1",
                                                                                                "Type error: invalid singleton symbol literal type",
                                                                                                xae_make_env()
                                                                                            )) of
                                                                                                true ->
                                                                                                    case al_truthy(xae_assert_err_msg(
                                                                                                        "t12-sing-reject-quoted-str",
                                                                                                        "(def f ((x '\"s\")) -> i64 1) 1",
                                                                                                        "Type error: invalid singleton symbol literal type",
                                                                                                        xae_make_env()
                                                                                                    )) of
                                                                                                        true ->
                                                                                                            xae_assert_err_msg(
                                                                                                                "t12-sing-reject-quoted-num",
                                                                                                                "(def f ((x '3)) -> i64 1) 1",
                                                                                                                "Type error: invalid singleton symbol literal type",
                                                                                                                xae_make_env()
                                                                                                            );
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
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Suite 18 part 3: accepted `case` forms over a closed singleton union (exhaustive, multi-key arms, and a
%% `t` / `else` arm that absorbs the rest). Case keys are unevaluated datums, so they are spelled bare.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_t12_case() ->
    case al_truthy(xae_assert_run(
        "t12-case-exhaustive",
        "(def code ((m (or 'get 'post 'put 'delete))) -> i64\n         (case m ((get) 200) ((post) 201) ((put) 200) ((delete) 204)))\n       (list (code 'get) (code 'post) (code 'put) (code 'delete))",
        [200, 201, 200, 204],
        xae_make_env()
    )) of
        true ->
            case al_truthy(xae_assert_run(
                "t12-case-multi-key-arm",
                "(def code ((m (or 'get 'post 'put 'delete))) -> i64\n         (case m ((get put) 200) ((post) 201) ((delete) 204)))\n       (list (code 'get) (code 'put) (code 'delete))",
                [200, 200, 204],
                xae_make_env()
            )) of
                true ->
                    case al_truthy(xae_assert_run(
                        "t12-case-t-arm-covers",
                        "(def code ((m (or 'get 'post 'put 'delete))) -> i64 (case m ((get) 200) (t 500)))\n       (list (code 'get) (code 'delete))",
                        [200, 500],
                        xae_make_env()
                    )) of
                        true ->
                            case al_truthy(xae_assert_run(
                                "t12-case-else-arm-covers",
                                "(def code ((m (or 'get 'post 'put 'delete))) -> i64 (case m ((get) 200) (else 500)))\n       (list (code 'get) (code 'put))",
                                [200, 500],
                                xae_make_env()
                            )) of
                                true ->
                                    case al_truthy(xae_assert_run(
                                        "t12-case-singleton-scrutinee",
                                        "(def code ((m 'ok)) -> i64 (case m ((ok) 1))) (code 'ok)",
                                        1,
                                        xae_make_env()
                                    )) of
                                        true ->
                                            case al_truthy(xae_assert_run(
                                                "t12-case-mixed-union-needs-no-coverage",
                                                "(def code ((m (or 'ok str))) -> i64 (case m ((ok) 1) (else 2))) (code \"x\")",
                                                2,
                                                xae_make_env()
                                            )) of
                                                true ->
                                                    case al_truthy(xae_assert_run(
                                                        "t12-case-plain-sym-unchecked",
                                                        "(def code ((m sym)) -> i64 (case m ((get) 1) (else 2))) (code 'zzz)",
                                                        2,
                                                        xae_make_env()
                                                    )) of
                                                        true ->
                                                            xae_assert_run(
                                                                "t12-case-shadowed-binder-unchecked",
                                                                "(def code ((m (or 'get 'post))) -> i64 (let ((m 'anything)) (case m ((zzz) 1) (else 2)))) (code 'get)",
                                                                2,
                                                                xae_make_env()
                                                            );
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
    end.

%% Suite 18 part 4: the static `case` rejections over a closed singleton union.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_t12_case_bad() ->
    case al_truthy(xae_assert_err_msg(
        "t12-case-missing-member",
        "(def code ((m (or 'get 'post 'put 'delete))) -> i64\n         (case m ((get) 200) ((post) 201) ((put) 200)))\n       1",
        "Type error: non-exhaustive case over 'get | 'post | 'put | 'delete: missing 'delete",
        xae_make_env()
    )) of
        true ->
            case al_truthy(xae_assert_err_msg(
                "t12-case-typo-key",
                "(def code ((m (or 'get 'post 'put 'delete))) -> i64\n         (case m ((geet) 200) ((post) 201) ((put) 200) ((delete) 204)))\n       1",
                "Type error: unreachable case arm key 'geet: not a member of 'get | 'post | 'put | 'delete",
                xae_make_env()
            )) of
                true ->
                    case al_truthy(xae_assert_err_msg(
                        "t12-case-duplicate-across-arms",
                        "(def code ((m (or 'get 'post))) -> i64 (case m ((get) 1) ((post) 2) ((get) 3)))\n       1",
                        "Duplicate case key get",
                        xae_make_env()
                    )) of
                        true ->
                            case al_truthy(xae_assert_err_msg(
                                "t12-case-duplicate-within-arm",
                                "(def code ((m (or 'get 'post))) -> i64 (case m ((get get) 1) ((post) 2)))\n       1",
                                "Duplicate case key get",
                                xae_make_env()
                            )) of
                                true ->
                                    case al_truthy(xae_assert_err_msg(
                                        "t12-case-quoted-key-rejected",
                                        "(def code ((m (or 'get 'post))) -> i64 (case m (('get) 1) ((post) 2)))\n       1",
                                        "never matches a symbol",
                                        xae_make_env()
                                    )) of
                                        true ->
                                            case al_truthy(xae_assert_err_msg(
                                                "t12-case-non-symbol-key",
                                                "(def code ((m (or 'get 'post))) -> i64 (case m ((3) 1) ((get) 2) ((post) 3)))\n       1",
                                                "Type error: unreachable case arm key 3",
                                                xae_make_env()
                                            )) of
                                                true ->
                                                    xae_assert_err_msg(
                                                        "t12-case-missing-two-members",
                                                        "(def code ((m (or 'get 'post 'put))) -> i64 (case m ((get) 1)))\n       1",
                                                        "missing 'post | 'put",
                                                        xae_make_env()
                                                    );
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

%% Suite 18 part 5: a header length variable erases to the plain container at run time while binding every
%% parameter (and the declared return) that names it to one common length, across all six families.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_t12_len() ->
    case al_truthy(xae_assert_run(
        "t12-len-dot-accepted",
        "(def (dot N) ((a (f64-vec N)) (b (f64-vec N))) -> f64 (f64-vec-dot a b))\n       (dot (f64-vec-from-list (list 1.0 2.0 3.0)) (f64-vec-from-list (list 1.0 1.0 1.0)))",
        6.0,
        xae_make_env()
    )) of
        true ->
            case al_truthy(xae_assert_run(
                "t12-len-single-param",
                "(def (norm1 N) ((a (f64-vec N))) -> i64 (f64-vec-len a))\n       (norm1 (f64-vec-from-list (list 1.0 2.0)))",
                2,
                xae_make_env()
            )) of
                true ->
                    case al_truthy(xae_assert_run(
                        "t12-len-families",
                        "(def (fa N) ((a (f64-vec N)) (b (f64-vec N))) -> i64 1)\n       (def (fb N) ((a (i64-vec N)) (b (i64-vec N))) -> i64 2)\n       (def (fc N) ((a (f32-vec N)) (b (f32-vec N))) -> i64 3)\n       (def (fd N) ((a (i32-vec N)) (b (i32-vec N))) -> i64 4)\n       (def (fe N) ((a (u8-vec N)) (b (u8-vec N))) -> i64 5)\n       (def (ff E N) ((a (vec E N)) (b (vec E N))) -> i64 6)\n       (list (fa (f64-vec-from-list (list 1.0)) (f64-vec-from-list (list 2.0)))\n             (fb (i64-vec-make 2 0) (i64-vec-make 2 1))\n             (fc (f32-vec-make 2 0.0) (f32-vec-make 2 1.0))\n             (fd (i32-vec-make 3 0) (i32-vec-make 3 1))\n             (fe (u8-vec-make 4 0) (u8-vec-make 4 1))\n             (ff (vec 1 2) (vec 3 4)))",
                        [1, 2, 3, 4, 5, 6],
                        xae_make_env()
                    )) of
                        true ->
                            case al_truthy(xae_assert_run(
                                "t12-len-unique-spellings",
                                "(def (fa N) ((a (!f64-vec N))) -> i64 (f64-vec-len a))\n       (def (fb E N) ((a (!vec E N))) -> i64 (vec-len a))\n       (list (fa (f64-vec-from-list (list 1.0 2.0))) (fb (vec 1 2 3)))",
                                [2, 3],
                                xae_make_env()
                            )) of
                                true ->
                                    case al_truthy(xae_assert_run(
                                        "t12-len-literal-path-preserved",
                                        "(def f ((v (f64-vec 2))) -> i64 1) (f (f64-vec-from-list (list 1.0 2.0)))",
                                        1,
                                        xae_make_env()
                                    )) of
                                        true ->
                                            case al_truthy(xae_assert_run(
                                                "t12-len-return-annotation",
                                                "(def (idv N) ((a (f64-vec N))) -> (f64-vec N) a)\n       (f64-vec-len (idv (f64-vec-from-list (list 1.0 2.0 3.0))))",
                                                3,
                                                xae_make_env()
                                            )) of
                                                true ->
                                                    xae_assert_run(
                                                        "t12-len-erased-representation",
                                                        "(def (idv N) ((a (f64-vec N))) -> (f64-vec N) a)\n       (f64-vecp (idv (f64-vec-from-list (list 1.0))))",
                                                        true,
                                                        xae_make_env()
                                                    );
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

%% Suite 18 part 6: length-variable rejections, static and dynamic.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_t12_len_bad() ->
    case al_truthy(xae_assert_err_msg(
        "t12-len-mismatch-traps",
        "(def (dot N) ((a (f64-vec N)) (b (f64-vec N))) -> f64 1.0)\n       (dot (f64-vec-from-list (list 1.0 2.0 3.0)) (f64-vec-from-list (list 1.0 2.0)))",
        "Type error: length variable n in dot: expected 3, got 2",
        xae_make_env()
    )) of
        true ->
            case al_truthy(xae_assert_err_msg(
                "t12-len-mismatch-traps-vec",
                "(def (eqv E N) ((a (vec E N)) (b (vec E N))) -> i64 1) (eqv (vec 1 2) (vec 1))",
                "Type error: length variable n in eqv: expected 2, got 1",
                xae_make_env()
            )) of
                true ->
                    case al_truthy(xae_assert_err_msg(
                        "t12-len-return-mismatch-traps",
                        "(def mk (xs) (f64-vec-from-list xs)) (def (grow N) ((a (f64-vec N))) -> (f64-vec N) (mk (list 1.0 2.0 3.0 4.0)))\n       (grow (f64-vec-from-list (list 1.0 2.0)))",
                        "Runtime type error",
                        xae_make_env()
                    )) of
                        true ->
                            case al_truthy(xae_assert_err_msg(
                                "t12-len-undeclared-var",
                                "(def f ((a (f64-vec n))) -> i64 1) 1",
                                "Type error: undeclared length variable n in",
                                xae_make_env()
                            )) of
                                true ->
                                    case al_truthy(xae_assert_err_msg(
                                        "t12-len-undeclared-var-vec",
                                        "(def f ((a (vec i64 k))) -> i64 1) 1",
                                        "Type error: undeclared length variable k in",
                                        xae_make_env()
                                    )) of
                                        true ->
                                            case al_truthy(xae_assert_err_msg(
                                                "t12-len-undeclared-in-generic",
                                                "(def (f N) ((a (f64-vec N)) (b (f64-vec M))) -> i64 1) 1",
                                                "Type error: undeclared length variable m in",
                                                xae_make_env()
                                            )) of
                                                true ->
                                                    case al_truthy(xae_assert_err_msg(
                                                        "t12-len-literal-range-still-checked",
                                                        "(def f ((a (f64-vec 99999999))) -> i64 1) 1",
                                                        "length index 99999999 is out of range",
                                                        xae_make_env()
                                                    )) of
                                                        true ->
                                                            xae_assert_err_msg(
                                                                "t12-len-float-index-still-rejected",
                                                                "(def f ((v (f64-vec 4.0))) -> i64 1) 1",
                                                                "Type error: type f64-vec expects 0 type arguments, got 1",
                                                                xae_make_env()
                                                            );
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
    end.

%% Suite 18 part 7: refinement type aliases and inline refinements expand into entry and exit contracts that
%% only fire under --check-contracts, while the base type's ordinary runtime guard always applies.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_t12_refine() ->
    case al_truthy(xae_assert_run(
        "t12-refine-alias-in-range",
        "(type Port (i64 p (and (>= p 1) (<= p 65535)))) (def bindp ((x Port)) -> i64 x) (bindp 80)",
        80,
        xae_make_env_ct()
    )) of
        true ->
            case al_truthy(xae_assert_err_msg(
                "t12-refine-alias-out-of-range",
                "(type Port (i64 p (and (>= p 1) (<= p 65535)))) (def bindp ((x Port)) -> i64 x) (bindp 0)",
                "Contract violation (requires) in bindp",
                xae_make_env_ct()
            )) of
                true ->
                    case al_truthy(xae_assert_run(
                        "t12-refine-not-checked-without-flag",
                        "(type Port (i64 p (and (>= p 1) (<= p 65535)))) (def bindp ((x Port)) -> i64 x) (bindp 0)",
                        0,
                        xae_make_env()
                    )) of
                        true ->
                            case al_truthy(xae_assert_err_msg(
                                "t12-refine-base-guard-always-applies",
                                "(type Port (i64 p (and (>= p 1) (<= p 65535)))) (def bindp ((x Port)) -> i64 x) (bindp \"80\")",
                                "Type error: expected i64",
                                xae_make_env()
                            )) of
                                true ->
                                    case al_truthy(xae_assert_run(
                                        "t12-refine-chained-alias-ok",
                                        "(type Port (i64 p (and (>= p 1) (<= p 65535)))) (type PrivPort (Port p (<= p 1023)))\n       (def bindp ((x PrivPort)) -> i64 x) (bindp 80)",
                                        80,
                                        xae_make_env_ct()
                                    )) of
                                        true ->
                                            case al_truthy(xae_assert_err_msg(
                                                "t12-refine-chained-alias-outer",
                                                "(type Port (i64 p (and (>= p 1) (<= p 65535)))) (type PrivPort (Port p (<= p 1023)))\n       (def bindp ((x PrivPort)) -> i64 x) (bindp 8080)",
                                                "Contract violation (requires) in bindp",
                                                xae_make_env_ct()
                                            )) of
                                                true ->
                                                    case al_truthy(xae_assert_err_msg(
                                                        "t12-refine-chained-alias-inner",
                                                        "(type Port (i64 p (and (>= p 1) (<= p 65535)))) (type PrivPort (Port p (<= p 1023)))\n       (def bindp ((x PrivPort)) -> i64 x) (bindp 0)",
                                                        "Contract violation (requires) in bindp",
                                                        xae_make_env_ct()
                                                    )) of
                                                        true ->
                                                            case al_truthy(xae_assert_run(
                                                                "t12-refine-multi-predicate-ok",
                                                                "(type Even (i64 n (>= n 0) (= (mod n 2) 0))) (def half ((x Even)) -> i64 (/ x 2)) (half 10)",
                                                                5,
                                                                xae_make_env_ct()
                                                            )) of
                                                                true ->
                                                                    case al_truthy(xae_assert_err_msg(
                                                                        "t12-refine-multi-predicate-second",
                                                                        "(type Even (i64 n (>= n 0) (= (mod n 2) 0))) (def half ((x Even)) -> i64 (/ x 2)) (half 7)",
                                                                        "Contract violation (requires) in half",
                                                                        xae_make_env_ct()
                                                                    )) of
                                                                        true ->
                                                                            case al_truthy(xae_assert_run(
                                                                                "t12-refine-anonymous-param-and-return",
                                                                                "(def f ((p (i64 v (>= v 0)))) -> (i64 r (>= r 0)) p) (f 3)",
                                                                                3,
                                                                                xae_make_env_ct()
                                                                            )) of
                                                                                true ->
                                                                                    case al_truthy(xae_assert_err_msg(
                                                                                        "t12-refine-anonymous-param-violation",
                                                                                        "(def f ((p (i64 v (>= v 0)))) -> (i64 r (>= r 0)) p) (f -1)",
                                                                                        "Contract violation (requires) in f",
                                                                                        xae_make_env_ct()
                                                                                    )) of
                                                                                        true ->
                                                                                            case al_truthy(xae_assert_err_msg(
                                                                                                "t12-refine-anonymous-return-violation",
                                                                                                "(def f ((p (i64 v (>= v 0)))) -> (i64 r (> r 0)) 0) (f 1)",
                                                                                                "Contract violation (ensures) in f",
                                                                                                xae_make_env_ct()
                                                                                            )) of
                                                                                                true ->
                                                                                                    case al_truthy(xae_assert_run(
                                                                                                        "t12-refine-alias-return-ok",
                                                                                                        "(type Port (i64 p (and (>= p 1) (<= p 65535)))) (def pick () -> Port 443) (pick)",
                                                                                                        443,
                                                                                                        xae_make_env_ct()
                                                                                                    )) of
                                                                                                        true ->
                                                                                                            case al_truthy(xae_assert_err_msg(
                                                                                                                "t12-refine-alias-return-violation",
                                                                                                                "(type Port (i64 p (and (>= p 1) (<= p 65535)))) (def pick () -> Port 0) (pick)",
                                                                                                                "Contract violation (ensures) in pick",
                                                                                                                xae_make_env_ct()
                                                                                                            )) of
                                                                                                                true ->
                                                                                                                    case al_truthy(xae_assert_run(
                                                                                                                        "t12-refine-module-scoped",
                                                                                                                        "(module Net (export serve) (type Port (i64 p (and (>= p 1) (<= p 65535))))\n         (def serve ((x Port)) -> i64 x))\n       (module Use (export run) (import Net) (def run ((k i64)) -> i64 (Net/serve k)))\n       (import Use)\n       (Use/run 443)",
                                                                                                                        443,
                                                                                                                        xae_make_env_ct()
                                                                                                                    )) of
                                                                                                                        true ->
                                                                                                                            case al_truthy(xae_assert_err_msg(
                                                                                                                                "t12-refine-module-scoped-violation",
                                                                                                                                "(module Net (export serve) (type Port (i64 p (and (>= p 1) (<= p 65535))))\n         (def serve ((x Port)) -> i64 x))\n       (module Use (export run) (import Net) (def run ((k i64)) -> i64 (Net/serve k)))\n       (import Use)\n       (Use/run 0)",
                                                                                                                                "Contract violation (requires) in",
                                                                                                                                xae_make_env_ct()
                                                                                                                            )) of
                                                                                                                                true ->
                                                                                                                                    xae_assert_run(
                                                                                                                                        "t12-refine-str-base",
                                                                                                                                        "(type NonEmptyStr (str s (> (len s) 0))) (def g ((h NonEmptyStr)) -> i64 (len h)) (g \"ab\")",
                                                                                                                                        2,
                                                                                                                                        xae_make_env_ct()
                                                                                                                                    );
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

%% Suite 18 part 8: refinement rejections, including the preserved alias cycle detection.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_t12_refine_bad() ->
    case al_truthy(xae_assert_err_msg(
        "t12-refine-cycle-still-detected",
        "(type A (B x (> x 0))) (type B (A y (> y 0))) (def f ((z A)) -> i64 z) 1",
        "Type error: cyclic type alias",
        xae_make_env()
    )) of
        true ->
            case al_truthy(xae_assert_err_msg(
                "t12-refine-self-cycle",
                "(type A (A x (> x 0))) (def f ((z A)) -> i64 z) 1",
                "Type error: cyclic type alias",
                xae_make_env()
            )) of
                true ->
                    case al_truthy(xae_assert_err_msg(
                        "t12-refine-unknown-base",
                        "(def f ((x (Bogus b (> b 0)))) -> i64 1) 1",
                        "Type error: ",
                        xae_make_env()
                    )) of
                        true ->
                            case al_truthy(xae_assert_run(
                                "t12-refine-not-a-refinement-two-arg-generic",
                                "(type (Boxed a b) (pair a b)) (def f ((x (Boxed i64 (list str)))) -> i64 1)\n       (f (cons 1 (list \"a\")))",
                                1,
                                xae_make_env()
                            )) of
                                true ->
                                    case al_truthy(xae_assert_run(
                                        "t12-refine-vec-len-two-arg-still-a-vec",
                                        "(def f ((x (vec i64 2))) -> i64 1) (f (vec 1 2))",
                                        1,
                                        xae_make_env()
                                    )) of
                                        true ->
                                            case al_truthy(xae_assert_err_msg(
                                                "t12-refine-free-variable-capture-rejected",
                                                "(type EqY (i64 p (= p y))) (def f ((x EqY) (y i64)) -> i64 x) (f 3 3)",
                                                "Type error: refinement predicate in type eqy references free variable y",
                                                xae_make_env()
                                            )) of
                                                true ->
                                                    case al_truthy(xae_assert_err_msg(
                                                        "t12-refine-free-variable-capture-rejected-module",
                                                        "(module M (export P q) (type P (i64 p (>= p k))) (def q ((x P)) -> i64 x)) (import M) (M/q 5)",
                                                        "Type error: refinement predicate in type m/p references free variable k",
                                                        xae_make_env()
                                                    )) of
                                                        true ->
                                                            case al_truthy(xae_assert_err_msg(
                                                                "t12-refine-self-referential-alias-rejected",
                                                                "(type LoopPort (i64 p (funcall (lambda ((y LoopPort)) -> bool (> y 0)) p))) (def f ((x LoopPort)) -> i64 x) (f 5)",
                                                                "Type error: refinement predicate of loopport may not name the refined type alias loopport",
                                                                xae_make_env()
                                                            )) of
                                                                true ->
                                                                    case al_truthy(xae_assert_run(
                                                                        "t12-refine-predicate-local-let-binding-ok",
                                                                        "(type Ok1 (i64 p (let ((q 2)) (>= p q)))) (def g ((x Ok1)) -> i64 x) (g 5)",
                                                                        5,
                                                                        xae_make_env_ct()
                                                                    )) of
                                                                        true ->
                                                                            case al_truthy(xae_assert_run(
                                                                                "t12-refine-predicate-lambda-binding-ok",
                                                                                "(type Ok3 (i64 p ((lambda (q) (>= q 0)) p))) (def g ((x Ok3)) -> i64 x) (g 5)",
                                                                                5,
                                                                                xae_make_env_ct()
                                                                            )) of
                                                                                true ->
                                                                                    xae_assert_run(
                                                                                        "t12-refine-predicate-call-head-ok",
                                                                                        "(def pos ((n i64)) -> bool (> n 0)) (type Ok2 (i64 p (pos p))) (def g ((x Ok2)) -> i64 x) (g 5)",
                                                                                        5,
                                                                                        xae_make_env_ct()
                                                                                    );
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
    end.

%% Suite 18 part 9: struct and ADT field invariants, enforced under --check-contracts on the generated
%% constructors and on the functional updaters.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_t12_fields() ->
    case al_truthy(xae_assert_run(
        "t12-field-struct-ok",
        "(type NonEmptyStr (str s (> (len s) 0))) (type Port (i64 p (and (>= p 1) (<= p 65535))))\n       (struct Endpoint (host NonEmptyStr) (port Port))\n       (Endpoint-port (make-Endpoint \"h\" 443))",
        443,
        xae_make_env_ct()
    )) of
        true ->
            case al_truthy(xae_assert_err_msg(
                "t12-field-struct-ctor-violation",
                "(type Port (i64 p (and (>= p 1) (<= p 65535))))\n       (struct Endpoint (host str) (port Port)) (make-Endpoint \"h\" 0)",
                "Contract violation (requires) in make-endpoint",
                xae_make_env_ct()
            )) of
                true ->
                    case al_truthy(xae_assert_err_msg(
                        "t12-field-struct-ctor-host-violation",
                        "(type NonEmptyStr (str s (> (len s) 0)))\n       (struct Endpoint (host NonEmptyStr) (port i64)) (make-Endpoint \"\" 1)",
                        "Contract violation (requires) in make-endpoint",
                        xae_make_env_ct()
                    )) of
                        true ->
                            case al_truthy(xae_assert_run(
                                "t12-field-struct-updater-ok",
                                "(type Port (i64 p (and (>= p 1) (<= p 65535))))\n       (struct Endpoint (host str) (port Port))\n       (Endpoint-port (Endpoint-with-port (make-Endpoint \"h\" 1) 8080))",
                                8080,
                                xae_make_env_ct()
                            )) of
                                true ->
                                    case al_truthy(xae_assert_err_msg(
                                        "t12-field-struct-updater-violation",
                                        "(type Port (i64 p (and (>= p 1) (<= p 65535))))\n       (struct Endpoint (host str) (port Port))\n       (Endpoint-with-port (make-Endpoint \"h\" 1) 70000)",
                                        "Contract violation (requires) in endpoint-with-port",
                                        xae_make_env_ct()
                                    )) of
                                        true ->
                                            case al_truthy(xae_assert_run(
                                                "t12-field-inline-raw-struct-ok",
                                                "(struct Interval (lo i64) (hi (i64 h (>= h 0)))) (Interval-hi (make-Interval 0 5))",
                                                5,
                                                xae_make_env_ct()
                                            )) of
                                                true ->
                                                    case al_truthy(xae_assert_err_msg(
                                                        "t12-field-inline-raw-struct-violation",
                                                        "(struct Interval (lo i64) (hi (i64 h (>= h 0)))) (make-Interval 0 -1)",
                                                        "Contract violation (requires) in make-interval",
                                                        xae_make_env_ct()
                                                    )) of
                                                        true ->
                                                            case al_truthy(xae_assert_err_msg(
                                                                "t12-field-inline-raw-updater-violation",
                                                                "(struct Interval (lo i64) (hi (i64 h (>= h 0)))) (Interval-with-hi (make-Interval 0 1) -3)",
                                                                "Contract violation (requires) in interval-with-hi",
                                                                xae_make_env_ct()
                                                            )) of
                                                                true ->
                                                                    case al_truthy(xae_assert_run(
                                                                        "t12-field-inline-raw-no-flag",
                                                                        "(struct Interval (lo i64) (hi (i64 h (>= h 0)))) (Interval-hi (make-Interval 0 -1))",
                                                                        -1,
                                                                        xae_make_env()
                                                                    )) of
                                                                        true ->
                                                                            case al_truthy(xae_assert_run(
                                                                                "t12-field-data-variant-ok",
                                                                                "(type Port (i64 p (and (>= p 1) (<= p 65535))))\n       (data Addr (Tcp (host str) (port Port)) (Unix (path str))) (Tcp-port (Tcp \"h\" 443))",
                                                                                443,
                                                                                xae_make_env_ct()
                                                                            )) of
                                                                                true ->
                                                                                    case al_truthy(xae_assert_err_msg(
                                                                                        "t12-field-data-variant-violation",
                                                                                        "(type Port (i64 p (and (>= p 1) (<= p 65535))))\n       (data Addr (Tcp (host str) (port Port)) (Unix (path str))) (Tcp \"h\" 0)",
                                                                                        "Contract violation (requires) in tcp",
                                                                                        xae_make_env_ct()
                                                                                    )) of
                                                                                        true ->
                                                                                            xae_assert_err_msg(
                                                                                                "t12-field-data-inline-violation",
                                                                                                "(data Span (Range (lo i64) (hi (i64 h (>= h 0))))) (Range 0 -4)",
                                                                                                "Contract violation (requires) in range",
                                                                                                xae_make_env_ct()
                                                                                            );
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
    end.

%% Suite 18 part 10: `vec-set` on a value whose static type is a declared struct or ADT is an unconditional
%% static error, whether or not the declaration carries a refinement field invariant, matching the compiler,
%% `alien-verify` and `alien-lean`; `vec-set` on an ordinary vector, an untyped binder or a shadowing lambda
%% parameter keeps working.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_t12_vecset() ->
    case al_truthy(xae_assert_err_msg(
        "t12-vecset-struct-rejected",
        "(type Port (i64 p (and (>= p 1) (<= p 65535))))\n       (struct Endpoint (host str) (port Port))\n       (def hack ((e Endpoint)) -> i64 (progn (vec-set e 2 -1) 0)) 1",
        "Type error: vec-set on a value of struct or ADT type endpoint is not allowed",
        xae_make_env()
    )) of
        true ->
            case al_truthy(xae_assert_err_msg(
                "t12-vecset-adt-rejected",
                "(data Addr (Tcp (host str) (port (i64 p (>= p 1))))) (def hack ((a Addr)) -> i64 (progn (vec-set a 2 -1) 0)) 1",
                "Type error: vec-set on a value of struct or ADT type addr is not allowed",
                xae_make_env()
            )) of
                true ->
                    case al_truthy(xae_assert_err_msg(
                        "t12-vecset-struct-alias-rejected",
                        "(struct Endpoint (host str) (port (i64 p (>= p 1)))) (type EP Endpoint)\n       (def hack ((e EP)) -> i64 (progn (vec-set e 2 -1) 0)) 1",
                        "Type error: vec-set on a value of struct or ADT type endpoint is not allowed",
                        xae_make_env()
                    )) of
                        true ->
                            case al_truthy(xae_assert_err_msg(
                                "t12-vecset-invariant-free-struct-rejected",
                                "(struct Pt (x i64) (y str)) (def bump ((p Pt)) -> Pt (vec-set p 1 42)) (Pt-x (bump (make-Pt 41 \"a\")))",
                                "Type error: vec-set on a value of struct or ADT type pt is not allowed",
                                xae_make_env()
                            )) of
                                true ->
                                    case al_truthy(xae_assert_err_msg(
                                        "t12-vecset-invariant-free-adt-rejected",
                                        "(data Shape (Circle (r i64)) (Sq (s i64))) (def hack ((s Shape)) -> i64 (progn (vec-set s 1 -1) 0)) 1",
                                        "Type error: vec-set on a value of struct or ADT type shape is not allowed",
                                        xae_make_env()
                                    )) of
                                        true ->
                                            case al_truthy(xae_assert_err_msg(
                                                "t12-put-struct-rejected",
                                                "(struct Pt (x i64) (y str)) (def bump ((p Pt)) -> Pt (put p 1 42)) (Pt-x (bump (make-Pt 1 \"a\")))",
                                                "Type error: put on a value of struct or ADT type pt is not allowed",
                                                xae_make_env()
                                            )) of
                                                true ->
                                                    case al_truthy(xae_assert_err_msg(
                                                        "t12-vecset-union-member-rejected",
                                                        "(struct Pt1 (x i64)) (struct Pt2 (x i64))\n       (def poison ((p (or Pt1 Pt2))) -> i64 (vec-len (vec-set p 1 \"NOT-AN-INT\"))) (poison (make-Pt1 1))",
                                                        "Type error: vec-set on a value of struct or ADT type pt1 is not allowed",
                                                        xae_make_env()
                                                    )) of
                                                        true ->
                                                            case al_truthy(xae_assert_run(
                                                                "t12-vecset-invariant-free-struct-updater-ok",
                                                                "(struct Pt (x i64) (y str)) (def bump ((p Pt)) -> Pt (Pt-with-x p 42)) (Pt-x (bump (make-Pt 41 \"a\")))",
                                                                42,
                                                                xae_make_env()
                                                            )) of
                                                                true ->
                                                                    case al_truthy(xae_assert_run(
                                                                        "t12-vecset-plain-vec-ok",
                                                                        "(def put1 ((v vec)) -> vec (vec-set v 0 9)) (vec-ref (put1 (vec 1 2)) 0)",
                                                                        9,
                                                                        xae_make_env()
                                                                    )) of
                                                                        true ->
                                                                            case al_truthy(xae_assert_run(
                                                                                "t12-vecset-untyped-binder-ok",
                                                                                "(def put1 (v) -> i64 (vec-ref (vec-set v 0 9) 0)) (put1 (vec 1 2))",
                                                                                9,
                                                                                xae_make_env()
                                                                            )) of
                                                                                true ->
                                                                                    xae_assert_run(
                                                                                        "t12-vecset-lambda-shadow-ok",
                                                                                        "(struct Endpoint (host str) (port (i64 p (>= p 1))))\n       (def ok1 ((e Endpoint)) -> i64 ((lambda (e) -> i64 (vec-ref (vec-set e 0 9) 0)) (vec 1 2)))\n       (ok1 (make-Endpoint \"h\" 1))",
                                                                                        9,
                                                                                        xae_make_env()
                                                                                    );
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
    end.

%% Suite 18 part 11: a refinement binder is a local binding, never a type reference, so it may carry the same
%% name as its own alias (which module qualification would otherwise collide with) and may be reused at every
%% level of a chain; genuine alias cycles, including one through a refinement base, are still rejected.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_t12_binder() ->
    case al_truthy(xae_assert_run(
        "t12-binder-equals-alias-name",
        "(type P (i64 p (>= p 1))) (def q ((x P)) -> i64 x) (q 5)",
        5,
        xae_make_env_ct()
    )) of
        true ->
            case al_truthy(xae_assert_err_msg(
                "t12-binder-equals-alias-name-violation",
                "(type P (i64 p (>= p 1))) (def q ((x P)) -> i64 x) (q 0)",
                "Contract violation (requires) in q: (>= x 1)",
                xae_make_env_ct()
            )) of
                true ->
                    case al_truthy(xae_assert_run(
                        "t12-binder-equals-alias-name-module",
                        "(module M (export P q) (type P (i64 p (>= p 1))) (def q ((x P)) -> i64 x))\n       (import M) (M/q 5)",
                        5,
                        xae_make_env_ct()
                    )) of
                        true ->
                            case al_truthy(xae_assert_err_msg(
                                "t12-binder-equals-alias-name-module-violation",
                                "(module M (export P q) (type P (i64 p (>= p 1))) (def q ((x P)) -> i64 x))\n       (import M) (M/q 0)",
                                "Contract violation (requires) in m/q: (>= x 1)",
                                xae_make_env_ct()
                            )) of
                                true ->
                                    case al_truthy(xae_assert_run(
                                        "t12-binder-equals-alias-name-struct-field",
                                        "(type Port (i64 port (>= port 1))) (struct Ep (port Port)) (Ep-port (make-Ep 443))",
                                        443,
                                        xae_make_env_ct()
                                    )) of
                                        true ->
                                            case al_truthy(xae_assert_run(
                                                "t12-binder-reused-across-chain",
                                                "(type Port (i64 port (>= port 1))) (type PrivPort (Port port (<= port 1023)))\n       (def b ((x PrivPort)) -> i64 x) (b 80)",
                                                80,
                                                xae_make_env_ct()
                                            )) of
                                                true ->
                                                    case al_truthy(xae_assert_err_msg(
                                                        "t12-binder-reused-chain-outer-violation",
                                                        "(type Port (i64 port (>= port 1))) (type PrivPort (Port port (<= port 1023)))\n       (def b ((x PrivPort)) -> i64 x) (b 8080)",
                                                        "Contract violation (requires) in b: (<= x 1023)",
                                                        xae_make_env_ct()
                                                    )) of
                                                        true ->
                                                            case al_truthy(xae_assert_err_msg(
                                                                "t12-binder-reused-chain-inner-violation",
                                                                "(type Port (i64 port (>= port 1))) (type PrivPort (Port port (<= port 1023)))\n       (def b ((x PrivPort)) -> i64 x) (b 0)",
                                                                "Contract violation (requires) in b: (>= x 1)",
                                                                xae_make_env_ct()
                                                            )) of
                                                                true ->
                                                                    case al_truthy(xae_assert_run(
                                                                        "t12-binder-reused-chain-module",
                                                                        "(module M (export PrivPort b) (type Port (i64 port (>= port 1)))\n         (type PrivPort (Port port (<= port 1023))) (def b ((x PrivPort)) -> i64 x))\n       (import M) (M/b 80)",
                                                                        80,
                                                                        xae_make_env_ct()
                                                                    )) of
                                                                        true ->
                                                                            case al_truthy(xae_assert_err_msg(
                                                                                "t12-binder-reused-chain-module-violation",
                                                                                "(module M (export PrivPort b) (type Port (i64 port (>= port 1)))\n         (type PrivPort (Port port (<= port 1023))) (def b ((x PrivPort)) -> i64 x))\n       (import M) (M/b 8080)",
                                                                                "Contract violation (requires) in m/b: (<= x 1023)",
                                                                                xae_make_env_ct()
                                                                            )) of
                                                                                true ->
                                                                                    case al_truthy(xae_assert_run(
                                                                                        "t12-binder-named-like-another-alias",
                                                                                        "(type Lim (i64 n (<= n 9))) (type Small (i64 lim (<= lim 3)))\n       (def f ((a Lim) (b Small)) -> i64 (+ a b)) (f 9 3)",
                                                                                        12,
                                                                                        xae_make_env_ct()
                                                                                    )) of
                                                                                        true ->
                                                                                            case al_truthy(xae_assert_run(
                                                                                                "t12-singleton-payload-named-like-alias",
                                                                                                "(type ok i64) (type S 'ok) (def f ((x S)) -> i64 1) (f 'ok)",
                                                                                                1,
                                                                                                xae_make_env()
                                                                                            )) of
                                                                                                true ->
                                                                                                    case al_truthy(xae_assert_run(
                                                                                                        "t12-singleton-payload-equal-to-own-alias",
                                                                                                        "(type ok 'ok) (def f ((x ok)) -> i64 1) (f 'ok)",
                                                                                                        1,
                                                                                                        xae_make_env()
                                                                                                    )) of
                                                                                                        true ->
                                                                                                            case al_truthy(xae_assert_err_msg(
                                                                                                                "t12-binder-cycle-through-refinement-base",
                                                                                                                "(type A (B x (> x 0))) (type B (A y (> y 0))) (def f ((z A)) -> i64 z) 1",
                                                                                                                "Type error: cyclic type alias",
                                                                                                                xae_make_env()
                                                                                                            )) of
                                                                                                                true ->
                                                                                                                    case al_truthy(xae_assert_err_msg(
                                                                                                                        "t12-binder-self-cycle-with-matching-binder",
                                                                                                                        "(type A (A a (> a 0))) (def f ((z A)) -> i64 z) 1",
                                                                                                                        "Type error: cyclic type alias",
                                                                                                                        xae_make_env()
                                                                                                                    )) of
                                                                                                                        true ->
                                                                                                                            case al_truthy(xae_assert_err_msg(
                                                                                                                                "t14-decl-list-typo-rejected",
                                                                                                                                "(def f ((xs (list (or 'get 'post)))) -> i64 (if (pairp xs) (case (car xs) ((get) 1) ((geet) 2) (t 0)) 0)) 1",
                                                                                                                                "Type error: unreachable case arm key 'geet",
                                                                                                                                xae_make_env()
                                                                                                                            )) of
                                                                                                                                true ->
                                                                                                                                    case al_truthy(xae_assert_err_msg(
                                                                                                                                        "t14-decl-generic-typo-rejected",
                                                                                                                                        "(def (id a) ((x a)) -> a x) (def f ((m (or 'get 'post))) -> i64 (case (id m) ((get) 1) ((geet) 2) (t 0))) 1",
                                                                                                                                        "Type error: unreachable case arm key 'geet",
                                                                                                                                        xae_make_env()
                                                                                                                                    )) of
                                                                                                                                        true ->
                                                                                                                                            case al_truthy(xae_assert_err_msg(
                                                                                                                                                "t14-decl-opt-narrow-typo-rejected",
                                                                                                                                                "(def f ((m (? (or 'get 'post)))) -> i64 (if m (case m ((get) 1) ((geet) 2) (t 0)) 0)) 1",
                                                                                                                                                "Type error: unreachable case arm key 'geet",
                                                                                                                                                xae_make_env()
                                                                                                                                            )) of
                                                                                                                                                true ->
                                                                                                                                                    case al_truthy(xae_assert_run(
                                                                                                                                                        "t14-false-branch-narrow-ok",
                                                                                                                                                        "(def f ((x (or 'get 'post 'put))) -> i64 (if (eq x 'get) 0 (case x ((post) 2) ((put) 3)))) (f 'put)",
                                                                                                                                                        3,
                                                                                                                                                        xae_make_env()
                                                                                                                                                    )) of
                                                                                                                                                        true ->
                                                                                                                                                            case al_truthy(xae_assert_run(
                                                                                                                                                                "t14-false-branch-cond-ok",
                                                                                                                                                                "(def f ((x (or 'get 'post 'put))) -> i64 (cond ((eq x 'get) 1) ((eq x 'post) 2) (t (case x ((put) 3))))) (f 'put)",
                                                                                                                                                                3,
                                                                                                                                                                xae_make_env()
                                                                                                                                                            )) of
                                                                                                                                                                true ->
                                                                                                                                                                    case al_truthy(xae_assert_err_msg(
                                                                                                                                                                        "t14-ref-opt-param-violation",
                                                                                                                                                                        "(type Port (i64 p (and (>= p 1) (<= p 65535)))) (def f ((p (? Port))) -> i64 (if p p 0)) (f 0)",
                                                                                                                                                                        "Contract violation (requires) in f",
                                                                                                                                                                        xae_make_env_ct()
                                                                                                                                                                    )) of
                                                                                                                                                                        true ->
                                                                                                                                                                            case al_truthy(xae_assert_run(
                                                                                                                                                                                "t14-ref-opt-nil-ok",
                                                                                                                                                                                "(type Port (i64 p (and (>= p 1) (<= p 65535)))) (def f ((p (? Port))) -> (? Port) p) (list (f nil) (f 80))",
                                                                                                                                                                                [nil, 80],
                                                                                                                                                                                xae_make_env_ct()
                                                                                                                                                                            )) of
                                                                                                                                                                                true ->
                                                                                                                                                                                    case al_truthy(xae_assert_err_msg(
                                                                                                                                                                                        "t14-ref-values-slot1-violation",
                                                                                                                                                                                        "(type Port (i64 p (and (>= p 1) (<= p 65535)))) (def f ((a i64) (b i64)) -> (values Port Port) (values a b)) (f 80 0)",
                                                                                                                                                                                        "Contract violation (ensures) in f",
                                                                                                                                                                                        xae_make_env_ct()
                                                                                                                                                                                    )) of
                                                                                                                                                                                        true ->
                                                                                                                                                                                            case al_truthy(xae_assert_err_msg(
                                                                                                                                                                                                "t14-ref-let-violation",
                                                                                                                                                                                                "(type Port (i64 p (and (>= p 1) (<= p 65535)))) (def f ((x i64)) -> i64 (let (((p Port) x)) p)) (f 0)",
                                                                                                                                                                                                "Contract violation (let) in let",
                                                                                                                                                                                                xae_make_env_ct()
                                                                                                                                                                                            )) of
                                                                                                                                                                                                true ->
                                                                                                                                                                                                    case al_truthy(xae_assert_err_msg(
                                                                                                                                                                                                        "t14-ref-letstar-violation",
                                                                                                                                                                                                        "(type Port (i64 p (and (>= p 1) (<= p 65535)))) (def f ((x i64)) -> i64 (let* (((p Port) x) ((q Port) (+ p 1))) q)) (f 65535)",
                                                                                                                                                                                                        "Contract violation (let*) in let*",
                                                                                                                                                                                                        xae_make_env_ct()
                                                                                                                                                                                                    )) of
                                                                                                                                                                                                        true ->
                                                                                                                                                                                                            xae_assert_err_msg(
                                                                                                                                                                                                                "t14-ref-bind-violation",
                                                                                                                                                                                                                "(type Port (i64 p (and (>= p 1) (<= p 65535)))) (def f ((x i64)) -> i64 (bind ((p Port) (q Port)) (values x 0) (+ p q))) (f 80)",
                                                                                                                                                                                                                "Contract violation (bind) in bind",
                                                                                                                                                                                                                xae_make_env_ct()
                                                                                                                                                                                                            );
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
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Suite 18 part 12: the static singleton and length checks (`xa_eval_t12s.aln`) accept every flow the compiler
%% accepts: equality narrowing, singleton joins, matching and forwarded lengths, and a header that keeps its length
%% and value parameters apart. Uncalled definitions are checked too, so each program also defines a bad-free body.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_t12_static() ->
    case al_truthy(xae_assert_run(
        "t12s-eq-narrow-both-branches",
        "(def g ((m 'get)) -> i64 1) (def p ((m 'post)) -> i64 2)\n       (def f ((m (or 'get 'post))) -> i64 (if (eq m 'get) (g m) (p m))) (list (f 'get) (f 'post))",
        [1, 2],
        xae_make_env()
    )) of
        true ->
            case al_truthy(xae_assert_run(
                "t12s-sym-narrowed-by-eq",
                "(def g ((m 'get)) -> i64 1) (def f ((s sym)) -> i64 (if (equal 'get s) (g s) 0)) (f 'get)",
                1,
                xae_make_env()
            )) of
                true ->
                    case al_truthy(xae_assert_run(
                        "t12s-unmodeled-test-forgets",
                        "(def g ((m 'get)) -> i64 1) (def f ((s sym)) -> i64 (if (symbolp s) 0 (g s))) (f 'x)",
                        0,
                        xae_make_env()
                    )) of
                        true ->
                            case al_truthy(xae_assert_run(
                                "t12s-shadowed-callee",
                                "(def g ((m 'get)) -> i64 1) (def f ((s sym)) -> i64 (let ((g (lambda (x) 7))) (funcall g s))) (f 'x)",
                                7,
                                xae_make_env()
                            )) of
                                true ->
                                    case al_truthy(xae_assert_run(
                                        "t12s-len-forward-and-keep",
                                        "(def (dot N) ((a (f64-vec N)) (b (f64-vec N))) -> f64 (f64-vec-dot a b))\n       (def (twice N) ((a (f64-vec N))) -> (f64-vec N) (f64-vec-add a a))\n       (def (fwd N) ((a (f64-vec N))) -> f64 (dot (twice a) a))\n       (fwd (f64-vec-from-list (list 1.0 2.0)))",
                                        10.0,
                                        xae_make_env()
                                    )) of
                                        true ->
                                            case al_truthy(xae_assert_run(
                                                "t12s-router-pure-literal",
                                                "(struct (Router !e) (h (fn (i64) i64 !e))) (def inc ((x i64)) -> i64 (+ x 1))\n       (def (pure-run N) ((rs (vec (Router !pure) N))) -> i64 (funcall (Router-h (vec-ref rs 0)) 41))\n       (pure-run (vec (make-Router inc) (make-Router (lambda ((x i64)) -> i64 (* x 2)))))",
                                                42,
                                                xae_make_env()
                                            )) of
                                                true ->
                                                    case al_truthy(xae_assert_run(
                                                        "t12s-runtime-effect-poly-keeps-context",
                                                        "(def (app !e) ((f (fn (i64) i64 !e)) (x i64)) -> i64 !e (funcall f x))\n       (def sq ((x i64)) -> i64 (* x x))\n       (def main () -> i64 !io (+ (sq 2) (app (lambda ((x i64)) -> i64 (print-err x) x) 3)))\n       (main)",
                                                        7,
                                                        xae_make_env()
                                                    )) of
                                                        true ->
                                                            xae_assert_run(
                                                                "t12s-roles-separate",
                                                                "(def (f N E) ((v (vec E N)) (d E)) -> E (if (fx> (len v) 0) (vec-ref v 0) d)) (f (vec 5) 0)",
                                                                5,
                                                                xae_make_env()
                                                            );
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
    end.

%% Suite 18 part 13: the static checks reject, before anything runs, the flows the compiler rejects, with the
%% compiler's wording: a plain `sym` or an extra member into a singleton, a typed actor handle's protocol, an
%% unindexed vector into a length-indexed parameter (the `!pure` router laundering case), an `!io` router literal
%% or an untyped (`any`) value into a `!pure` router, length mismatches, and a header parameter used in both roles.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_t12_static_bad() ->
    case al_truthy(xae_assert_err_msg(
        "t12s-sym-return",
        "(def wide ((s sym)) -> 'ok s) 1",
        "Type error in wide: return expected 'ok, got sym",
        xae_make_env()
    )) of
        true ->
            case al_truthy(xae_assert_err_msg(
                "t12s-eq-false-branch",
                "(def g ((m 'get)) -> i64 1) (def f ((m (or 'get 'post))) -> i64 (if (eq m 'get) 0 (g m))) 1",
                "argument to g expected 'get, got 'post",
                xae_make_env()
            )) of
                true ->
                    case al_truthy(xae_assert_err_msg(
                        "t12s-pid-protocol",
                        "(def f ((p (pid 'get))) -> bool !actors (send (car (list p)) 'post)) 1",
                        "argument to send expected 'get, got 'post",
                        xae_make_env()
                    )) of
                        true ->
                            case al_truthy(xae_assert_err_msg(
                                "t12s-router-laundering",
                                "(struct (Router !e) (h (fn (i64) i64 !e))) (def io-fn ((x i64)) -> i64 !io (print \"PWNED\") x)\n       (def as-vec ((v vec)) -> vec v)\n       (def (pure-run N) ((rs (vec (Router !pure) N))) -> i64 (funcall (Router-h (vec-ref rs 0)) 41))\n       (def main () -> i64 !io (pure-run (as-vec (vec (make-Router io-fn))))) (main)",
                                "argument to pure-run expected (vec (router ()) _), got vec",
                                xae_make_env()
                            )) of
                                true ->
                                    case al_truthy(xae_assert_err_msg(
                                        "t12s-router-literal-effect",
                                        "(struct (Router !e) (h (fn (i64) i64 !e))) (def io-fn ((x i64)) -> i64 !io (print \"PWNED\") x)\n       (def (pure-run N) ((rs (vec (Router !pure) N))) -> i64 (funcall (Router-h (vec-ref rs 0)) 41))\n       (def main () -> i64 !io (pure-run (vec (make-Router io-fn)))) (main)",
                                        "argument to pure-run expected (vec (router ()) _), got (vec (router !io))",
                                        xae_make_env()
                                    )) of
                                        true ->
                                            case al_truthy(xae_assert_err_msg(
                                                "t12s-router-any-param",
                                                "(struct (Router !e) (h (fn (i64) i64 !e))) (def pure-r ((r (Router !pure))) -> i64 (funcall (Router-h r) 41))\n       (def launder (x) -> i64 (pure-r x)) 1",
                                                "Type error in launder: argument to pure-r expected (router ()), got any",
                                                xae_make_env()
                                            )) of
                                                true ->
                                                    case al_truthy(xae_assert_err_msg(
                                                        "t12s-runtime-capability-stop",
                                                        "(struct (Router !e) (h (fn (i64) i64 !e))) (def io-fn ((x i64)) -> i64 !io (print \"PWNED\") x)\n       (def pure-r ((r (Router !pure))) -> i64 (funcall (Router-h r) 41)) (def mk () (make-Router io-fn))\n       (def main () -> i64 !io (pure-r (mk))) (main)",
                                                        "Capability error: print requires !io",
                                                        xae_make_env()
                                                    )) of
                                                        true ->
                                                            case al_truthy(xae_assert_err_msg(
                                                                "t12s-rigid-mismatch",
                                                                "(def (dot N) ((a (f64-vec N)) (b (f64-vec N))) -> f64 (f64-vec-dot a b))\n       (def (bad M N) ((a (f64-vec M)) (b (f64-vec N))) -> f64 (dot a b)) 1",
                                                                "length mismatch: m vs n",
                                                                xae_make_env()
                                                            )) of
                                                                true ->
                                                                    case al_truthy(xae_assert_err_msg(
                                                                        "t12s-rigid-return-literal",
                                                                        "(def (grow N) ((a (f64-vec N))) -> (f64-vec N) (f64-vec-from-list (list 1.0 2.0 3.0 4.0))) 1",
                                                                        "Type error in grow: return expected (f64-vec n), got (f64-vec 4)",
                                                                        xae_make_env()
                                                                    )) of
                                                                        true ->
                                                                            xae_assert_err_msg(
                                                                                "t12s-role-clash",
                                                                                "(def (bad A) ((a (f64-vec A)) (b A)) -> i64 1) 1",
                                                                                "parameter a is used both as a vector length and as a value type",
                                                                                xae_make_env()
                                                                            );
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
    end.

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

