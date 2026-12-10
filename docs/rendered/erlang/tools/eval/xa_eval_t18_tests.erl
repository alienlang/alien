% [Alien pure view (erlang) | 8 fns, 0 structs | 8 effectful]
-module(alien_mod).
-export([xae_test_t18/0, xae_test_t18_contract_examples/0, xae_test_t18_record_semantics/0, xae_test_t18_type_patterns/0, xae_test_t18_typed_matches/0, xae_test_t18_binding_forms/0, xae_test_t18_diagnostics_a/0, xae_test_t18_diagnostics_b/0]).

%% Suite 20: Wave-T18 Pillar A reference-evaluator verification tests.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_t18() ->
    case al_truthy(xae_test_t18_contract_examples()) of
        true ->
            case al_truthy(xae_test_t18_record_semantics()) of
                true ->
                    case al_truthy(xae_test_t18_type_patterns()) of
                        true ->
                            case al_truthy(xae_test_t18_typed_matches()) of
                                true ->
                                    case al_truthy(xae_test_t18_binding_forms()) of
                                        true ->
                                            case al_truthy(xae_test_t18_diagnostics_a()) of
                                                true ->
                                                    xae_test_t18_diagnostics_b();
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

%% Suite 20 part 1: all Contract Section 7 worked examples (exact values and Match failure cases).
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_t18_contract_examples() ->
    case al_truthy(xae_assert_run(
        "t18-contract-route",
        "(type Req (record (:method str) (:path str) (:timeout :opt i64)))\n       (def route ((q Req)) -> i64\n         (match q\n           ((record (:method \"GET\") (:path p) (:timeout :opt tmo 5000)) (+ (len p) tmo))\n           ((record (:method m) (:path _) (:timeout :opt _)) (len m))))\n       (list (route (map ':method \"GET\" ':path \"/ab\"))\n             (route (map ':method \"GET\" ':path \"/ab\" ':timeout 7))\n             (route (map ':method \"POST\" ':path \"/\")))",
        [5003, 10, 4],
        xae_make_env()
    )) of
        true ->
            case al_truthy(xae_assert_run(
                "t18-contract-describe-vals",
                "(def describe (v)\n         (match v\n           (nil 0)\n           ((: n i64) n)\n           ((: s str) (len s))\n           ((record (:path p) &open) (len p))))\n       (list (describe nil)\n             (describe 7)\n             (describe \"abc\")\n             (describe (map ':path \"xy\" ':z 1)))",
                [0, 7, 3, 2],
                xae_make_env()
            )) of
                true ->
                    case al_truthy(xae_assert_err_msg(
                        "t18-contract-describe-sym-fail",
                        "(def describe (v)\n         (match v\n           (nil 0)\n           ((: n i64) n)\n           ((: s str) (len s))\n           ((record (:path p) &open) (len p))))\n       (describe 'q)",
                        "Match failure",
                        xae_make_env()
                    )) of
                        true ->
                            case al_truthy(xae_assert_err_msg(
                                "t18-contract-describe-bigint-fail",
                                "(def describe (v)\n         (match v\n           (nil 0)\n           ((: n i64) n)\n           ((: s str) (len s))\n           ((record (:path p) &open) (len p))))\n       (describe (* 1152921504606846976 4))",
                                "Match failure",
                                xae_make_env()
                            )) of
                                true ->
                                    xae_assert_run(
                                        "t18-contract-f-g-h",
                                        "(def f (v) (match v ((record (:a x)) x) (_ 'no)))\n       (def g (v) (if-match (record (:a (: x i64)) &open) v (* x 2) -1))\n       (def h (a b) (if-some ((x a) (y (+ x b))) (list x y) 'none))\n       (list (f (map ':a 1))\n             (f (map ':a 1 ':b 2))\n             (f (map ':a nil))\n             (f (map))\n             (g (map ':a 4 ':q 0))\n             (g (map ':a \"s\"))\n             (h 1 2)\n             (h nil 2))",
                                        [1, no, nil, no, 8, -1, [1, 3], none],
                                        xae_make_env()
                                    );
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Suite 20 part 2: record pattern puns, closed/open, present-nil vs absent, two-phase defaults, and enclosing scope.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_t18_record_semantics() ->
    case al_truthy(xae_assert_run(
        "t18-rec-puns-open-empty",
        "(def r1 (v)\n         (match v\n           ((record) 'empty)\n           ((record (:host) (:port :opt port 80)) (list host port))\n           ((record (:host) &open) (list 'open host))\n           ((record &open) 'any-map)\n           (_ 'not-map)))\n       (list (r1 (map))\n             (r1 (map ':host \"a\"))\n             (r1 (map ':host \"a\" ':port 443))\n             (r1 (map ':host \"a\" ':port nil))\n             (r1 (map ':host \"a\" ':extra 1))\n             (r1 (map ':z 9))\n             (r1 42))",
        [empty, ["a", 80], ["a", 443], ["a", nil], [open, "a"], 'any-map', 'not-map'],
        xae_make_env()
    )) of
        true ->
            case al_truthy(xae_assert_run(
                "t18-rec-opt-subpat-absent-nil",
                "(def r2 (v)\n         (match v\n           ((record (:k :opt nil)) 'nil-or-absent)\n           ((record (:k :opt x)) (list 'val x))\n           (_ 'other)))\n       (list (r2 (map)) (r2 (map ':k nil)) (r2 (map ':k 5)) (r2 (map ':k 5 ':b 1)))",
                ['nil-or-absent', 'nil-or-absent', [val, 5], other],
                xae_make_env()
            )) of
                true ->
                    case al_truthy(xae_assert_run(
                        "t18-rec-two-phase-no-premature-dflt",
                        "(def r3 (v)\n         (match v\n           ((record (:a (record (:x :opt x (error \"should-not-run\")))) (:b \"ok\")) x)\n           ((record (:a _) (:b s)) s)\n           (_ 'miss)))\n       (list (r3 (map ':a (map) ':b \"no\"))\n             (r3 (map ':a (map ':x 9) ':b \"ok\")))",
                        ["no", 9],
                        xae_make_env()
                    )) of
                        true ->
                            case al_truthy(xae_assert_err_msg(
                                "t18-rec-trapping-dflt-propagates",
                                "(match (map ':a 1)\n         ((record (:a x) (:b :opt y (error \"boom-dflt\"))) (list x y))\n         (_ 'fallback))",
                                "boom-dflt",
                                xae_make_env()
                            )) of
                                true ->
                                    case al_truthy(xae_assert_err_msg(
                                        "t18-rec-wildcard-dflt-still-runs",
                                        "(match (map ':a 1)\n         ((record (:a _) (:b :opt _ (error \"wild-dflt\"))) 'ok)\n         (_ 'fallback))",
                                        "wild-dflt",
                                        xae_make_env()
                                    )) of
                                        true ->
                                            case al_truthy(xae_assert_run(
                                                "t18-rec-dflt-enclosing-scope",
                                                "(let ((a 100))\n         (match (map ':a 1)\n           ((record (:a a) (:b :opt b (+ a 5))) (list a b))\n           (_ 'no)))",
                                                [1, 105],
                                                xae_make_env()
                                            )) of
                                                true ->
                                                    xae_assert_run(
                                                        "t18-rec-when-guard-fallthrough-and-nested-or",
                                                        "(def r4 (v)\n         (match v\n           ((record (:a x) (:b :opt y 10)) :when (> (+ x y) 20) (list 'big x y))\n           ((or (record (:a x) &open) (cons x _)) (list 'small x))\n           (_ 'none)))\n       (list (r4 (map ':a 5))\n             (r4 (map ':a 15))\n             (r4 (cons 7 nil)))",
                                                        [[small, 5], [big, 15, 10], [small, 7]],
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

%% Suite 20 part 3: type patterns (: p T) across all Contract Section 3 types, strict bool, aliases, structs, ADTs.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_t18_type_patterns() ->
    case al_truthy(xae_assert_run(
        "t18-ty-scalars-and-strict-bool",
        "(def ty1 (v)\n         (match v\n           ((: b bool) (list 'bool b))\n           ((: n i64) (list 'i64 n))\n           ((: bi int) (list 'big (> bi 0)))\n           ((: f f64) (list 'f64 f))\n           ((: s str) (list 'str s))\n           ((: q 'ok) 'lit-ok)\n           ((: y sym) (list 'sym y))\n           (_ 'other)))\n       (list (ty1 t) (ty1 nil) (ty1 42)\n             (ty1 (* 1152921504606846976 2))\n             (ty1 1.5) (ty1 \"hi\") (ty1 'ok) (ty1 'foo) (ty1 ':kw))",
        [
            [bool, true],
            [bool, nil],
            [i64, 42],
            [big, true],
            [f64, 1.5],
            [str, "hi"],
            'lit-ok',
            [sym, foo],
            [sym, ':kw']
        ],
        xae_make_env()
    )) of
        true ->
            case al_truthy(xae_assert_run(
                "t18-ty-strict-bool-inside-opt-or-record",
                "(def bcheck (v)\n         (match v\n           ((: x (record (:flag bool))) (list 'rec-bool (get x ':flag)))\n           ((: x (or bool str)) (list 'or-bs x))\n           ((: x (? bool)) (list 'opt-b x))\n           (_ 'not-bool)))\n       (list (bcheck (map ':flag t))\n             (bcheck (map ':flag nil))\n             (bcheck (map ':flag 1))\n             (bcheck 1)\n             (bcheck \"ok\")\n             (bcheck t)\n             (bcheck nil))",
                [
                    ['rec-bool', true],
                    ['rec-bool', nil],
                    'not-bool',
                    'not-bool',
                    ['or-bs', "ok"],
                    ['or-bs', true],
                    ['or-bs', nil]
                ],
                xae_make_env()
            )) of
                true ->
                    case al_truthy(xae_assert_run(
                        "t18-ty-sym-rejects-nil-and-containers",
                        "(def ccheck (v)\n         (match v\n           ((: _ nil) 'is-nil)\n           ((: s sym) (list 'sym s))\n           ((: xs (list i64)) (list 'list (len xs)))\n           ((: vv (vec i64)) (list 'vec (len vv)))\n           ((: m (map sym i64)) (list 'map (len m)))\n           ((: iv i64-vec) (list 'i64v (i64-vec-len iv)))\n           ((: f fn) 'is-fn)\n           ((: _ any) 'any)))\n       (list (ccheck nil) (ccheck t) (ccheck '(\"not-i64\"))\n             (ccheck #(\"not-i64\")) (ccheck (map \"k\" \"v\"))\n             (ccheck (i64-vec-from-list '(1 2 3)))\n             (ccheck (lambda (x) x))\n             (ccheck 99))",
                        ['is-nil', [sym, true], [list, 1], [vec, 1], [map, 1], [i64v, 3], 'is-fn', any],
                        xae_make_env()
                    )) of
                        true ->
                            xae_assert_run(
                                "t18-ty-struct-adt-alias-and-nested",
                                "(struct Pt (x i64) (y i64))\n       (data Sh (Ci (r i64)) (Sq (s i64)))\n       (type Cfg (record (:k str) (:n :opt i64)))\n       (def scheck (v)\n         (match v\n           ((: (Pt x y) Pt) (+ x y))\n           ((: s Sh) (match s ((Ci r) (* r 10)) ((Sq a) (* a 100))))\n           ((: (record (:k k) (:n :opt n 3)) Cfg) (+ (len k) n))\n           ((: x (or i64 str)) (if (stringp x) (len x) x))\n           (_ -1)))\n       (list (scheck (make-Pt 2 5))\n             (scheck (Ci 3))\n             (scheck (Sq 4))\n             (scheck (map ':k \"ab\"))\n             (scheck (map ':k \"ab\" ':n 10))\n             (scheck (map ':k \"ab\" ':n \"bad\"))\n             (scheck (map ':k \"ab\" ':extra 1))\n             (scheck 8)\n             (scheck \"hello\"))",
                                [7, 30, 400, 5, 12, -1, -1, 8, 5],
                                xae_make_env()
                            );
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Suite 20 part 4: typed matches (nil beside ADT, multi-ADT variants, literal t, untyped fallback preserved).
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_t18_typed_matches() ->
    case al_truthy(xae_assert_run(
        "t18-typed-nil-beside-adt",
        "(data Opt (Some (v i64)) (None))\n       (def unopt (x)\n         (match x\n           (nil -1)\n           (None 0)\n           ((Some v) v)))\n       (list (unopt nil) (unopt (None)) (unopt (Some 42)))",
        [-1, 0, 42],
        xae_make_env()
    )) of
        true ->
            case al_truthy(xae_assert_err_msg(
                "t18-typed-nil-beside-adt-fallthrough",
                "(data Opt (Some (v i64)) (None))\n       (match \"bad\"\n         (nil -1)\n         ((Some v) v))",
                "Match failure",
                xae_make_env()
            )) of
                true ->
                    case al_truthy(xae_assert_run(
                        "t18-typed-multi-adt-variants",
                        "(data A (A1 (x i64)) (A2))\n       (data B (B1 (y str)) (B2))\n       (def mix (v)\n         (match v\n           ((A1 x) x)\n           (A2 0)\n           ((B1 y) (len y))\n           (B2 -2)))\n       (list (mix (A1 9)) (mix (A2)) (mix (B1 \"abc\")) (mix (B2)))",
                        [9, 0, 3, -2],
                        xae_make_env()
                    )) of
                        true ->
                            case al_truthy(xae_assert_err_msg(
                                "t18-typed-multi-adt-fallthrough",
                                "(data A (A1 (x i64)))\n       (data B (B1 (y i64)))\n       (match 123 ((A1 x) x) ((B1 y) y))",
                                "Match failure",
                                xae_make_env()
                            )) of
                                true ->
                                    xae_assert_run(
                                        "t18-typed-literal-t-not-wildcard-and-untyped-nil",
                                        "(def t1 (v)\n         (match v\n           (t 'was-true)\n           ((: n i64) n)\n           (_ 'other)))\n       (def untyped (v) (match v (1 'one) (2 'two)))\n       (list (t1 t) (t1 5) (t1 \"x\") (untyped 99))",
                                        ['was-true', 5, other, nil],
                                        xae_make_env()
                                    );
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Suite 20 part 5: if-some, when-some, if-match, when-match, modules, macros, and reserved-name checks.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_t18_binding_forms() ->
    case al_truthy(xae_assert_run(
        "t18-if-some-and-when-some",
        "(def f1 (a) (if-some (x a) (+ x 1) 0))\n       (def f2 (a) (if-some (x a) (+ x 1)))\n       (def f3 (a b) (if-some ((x a) ((y i64) (if b (+ x b) nil))) (+ x y) -1))\n       (def f4 (a) (when-some (x a) (+ x 10) (* x 2)))\n       (def f5 (a b) (when-some ((x a) (y (+ x b))) (list x y)))\n       (list (f1 5) (f1 nil) (f2 5) (f2 nil)\n             (f3 3 4) (f3 3 nil) (f3 nil 4)\n             (f4 6) (f4 nil) (f5 2 3) (f5 nil 3))",
        [6, 0, 6, nil, 10, -1, -1, 12, nil, [2, 5], nil],
        xae_make_env()
    )) of
        true ->
            case al_truthy(xae_assert_run(
                "t18-if-match-and-when-match-scoping",
                "(let ((x 99))\n         (list\n           (if-match (record (:a x)) (map ':a 7) x (+ x 1))\n           (if-match (record (:a x)) (map ':b 7) x (+ x 1))\n           (if-match (: n i64) \"nope\" n)\n           (when-match (record (:a x) (:b :opt y 5)) (map ':a 3) (+ x y))\n           (when-match (record (:a x)) (map ':b 3) (+ x 1))))",
                [7, 100, nil, 8, nil],
                xae_make_env()
            )) of
                true ->
                    case al_truthy(xae_assert_run(
                        "t18-modules-and-macros-with-t18",
                        "(module m\n         (export run)\n         (def dflt-val () 40)\n         (def run (v)\n           (if-some ((m0 v))\n             (if-match (record (:a a) (:b :opt b (dflt-val))) m0\n               (+ a b)\n               -1)\n             -2)))\n       (import m)\n       (defmacro add1 (e) `(+ ,e 1))\n       (list (m/run (map ':a 2))\n             (m/run nil)\n             (match (map ':a 10)\n               ((record (:a x) (:b :opt y (add1 4))) (+ x y))))",
                        [42, -2, 15],
                        xae_make_env()
                    )) of
                        true ->
                            case al_truthy(xae_assert_err_msg(
                                "t18-reserved-defmacro-if-some",
                                "(defmacro if-some (a b) b)",
                                "Cannot define defmacro with reserved name: if-some",
                                xae_make_env()
                            )) of
                                true ->
                                    case al_truthy(xae_assert_err_msg(
                                        "t18-reserved-defmacro-when-some",
                                        "(defmacro when-some (a b) b)",
                                        "Cannot define defmacro with reserved name: when-some",
                                        xae_make_env()
                                    )) of
                                        true ->
                                            case al_truthy(xae_assert_err_msg(
                                                "t18-reserved-defmacro-if-match",
                                                "(defmacro if-match (a b) b)",
                                                "Cannot define defmacro with reserved name: if-match",
                                                xae_make_env()
                                            )) of
                                                true ->
                                                    case al_truthy(xae_assert_err_msg(
                                                        "t18-reserved-defmacro-when-match",
                                                        "(defmacro when-match (a b) b)",
                                                        "Cannot define defmacro with reserved name: when-match",
                                                        xae_make_env()
                                                    )) of
                                                        true ->
                                                            case al_truthy(xae_assert_err_msg(
                                                                "t18-thread-bad-if-some",
                                                                "(->> 1 (if-some (x 2)))",
                                                                "Invalid ->> step:",
                                                                xae_make_env()
                                                            )) of
                                                                true ->
                                                                    case al_truthy(xae_assert_err_msg(
                                                                        "t18-thread-bad-when-match",
                                                                        "(->> 1 (when-match _ 2))",
                                                                        "Invalid ->> step:",
                                                                        xae_make_env()
                                                                    )) of
                                                                        true ->
                                                                            xae_assert_err_msg(
                                                                                "t18-thread-bad-nil-head",
                                                                                "(->> 1 (nil 2))",
                                                                                "Invalid ->> step:",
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

%% Suite 20 part 6: exact Section 6 diagnostics for record patterns, type patterns, and reserved variants.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_t18_diagnostics_a() ->
    case al_truthy(xae_assert_err_msg(
        "t18-diag-non-kw-key",
        "(def f (v) (match v ((record (foo x)) x)))",
        "Match error: record pattern key must be a keyword symbol, got foo",
        xae_make_env()
    )) of
        true ->
            case al_truthy(xae_assert_err_msg(
                "t18-diag-dup-key",
                "(def f (v) (match v ((record (:a x) (:a y)) x)))",
                "Match error: duplicate record pattern key :a",
                xae_make_env()
            )) of
                true ->
                    case al_truthy(xae_assert_err_msg(
                        "t18-diag-malformed-fpat",
                        "(def f (v) (match v ((record (:a :bad x)) x)))",
                        "Match error: malformed record field pattern (:a :bad x), expected (:k), (:k p), (:k :opt p) or (:k :opt binder default)",
                        xae_make_env()
                    )) of
                        true ->
                            case al_truthy(xae_assert_err_msg(
                                "t18-diag-dflt-refutable",
                                "(def f (v) (match v ((record (:a :opt (cons x y) 1)) x)))",
                                "Match error: record pattern default for :a needs a binder or _ (a refutable pattern cannot follow a default)",
                                xae_make_env()
                            )) of
                                true ->
                                    case al_truthy(xae_assert_err_msg(
                                        "t18-diag-pun-t",
                                        "(def f (v) (match v ((record (:t)) 1)))",
                                        "Match error: record pattern pun (:t) cannot bind t; write (:t name)",
                                        xae_make_env()
                                    )) of
                                        true ->
                                            case al_truthy(xae_assert_err_msg(
                                                "t18-diag-pun-nil",
                                                "(def f (v) (match v ((record (:nil)) 1)))",
                                                "Match error: record pattern pun (:nil) cannot bind nil; write (:nil name)",
                                                xae_make_env()
                                            )) of
                                                true ->
                                                    case al_truthy(xae_assert_err_msg(
                                                        "t18-diag-dflt-binder-nil",
                                                        "(def f (v) (match v ((record (:a :opt nil 5)) 1)))",
                                                        "Match error: record pattern pun (:a :opt nil 5) cannot bind nil; write (:a name)",
                                                        xae_make_env()
                                                    )) of
                                                        true ->
                                                            case al_truthy(xae_assert_err_msg(
                                                                "t18-diag-dflt-in-or",
                                                                "(def f (v) (match v ((or (record (:a :opt x 1)) (record (:a x))) x)))",
                                                                "Match error: record pattern defaults are not allowed inside an or pattern",
                                                                xae_make_env()
                                                            )) of
                                                                true ->
                                                                    case al_truthy(xae_assert_err_msg(
                                                                        "t18-diag-open-not-last",
                                                                        "(def f (v) (match v ((record &open (:a x)) x)))",
                                                                        "Match error: &open must end a record pattern",
                                                                        xae_make_env()
                                                                    )) of
                                                                        true ->
                                                                            case al_truthy(xae_assert_err_msg(
                                                                                "t18-diag-dup-pun-var",
                                                                                "(def f (v) (match v ((record (:a) (:b a)) a)))",
                                                                                "Match error: duplicate pattern variable a",
                                                                                xae_make_env()
                                                                            )) of
                                                                                true ->
                                                                                    case al_truthy(xae_assert_err_msg(
                                                                                        "t18-diag-pun-nullary-variant",
                                                                                        "(data Sh (Ci (r f64)) (None0)) (def f (r) (match r ((record (:None0)) None0)))",
                                                                                        "Match error: record pattern pun (:none0) names a variant; write (:none0 name)",
                                                                                        xae_make_env()
                                                                                    )) of
                                                                                        true ->
                                                                                            case al_truthy(xae_assert_err_msg(
                                                                                                "t18-diag-pun-bare-nullary-variant",
                                                                                                "(data Opt (Some i64) None) (def f (r) (match r ((record (:none)) none)))",
                                                                                                "Match error: record pattern pun (:none) names a variant; write (:none name)",
                                                                                                xae_make_env()
                                                                                            )) of
                                                                                                true ->
                                                                                                    case al_truthy(xae_assert_err_msg(
                                                                                                        "t18-diag-dflt-binder-variant",
                                                                                                        "(data Opt (Some i64) None) (def f (r) (match r ((record (:x :opt none 0)) 1)))",
                                                                                                        "Match error: record pattern default for :x needs a binder or _ (a variant is not a binder)",
                                                                                                        xae_make_env()
                                                                                                    )) of
                                                                                                        true ->
                                                                                                            xae_assert_run(
                                                                                                                "t18-explicit-binder-for-variant-key-ok",
                                                                                                                "(data Sh (Ci (r f64)) (None0)) (def f (r) (match r ((record (:None0 v)) v))) (f (map ':None0 42))",
                                                                                                                42,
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

%% Suite 20 part 7: exact Section 6 diagnostics for type patterns, reserved variants, and binding forms.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_t18_diagnostics_b() ->
    case al_truthy(xae_assert_err_msg(
        "t18-diag-bad-ty-pat",
        "(def f (v) (match v ((: x) x)))",
        "Match error: type pattern expects (: pattern type), got (: x)",
        xae_make_env()
    )) of
        true ->
            case al_truthy(xae_assert_err_msg(
                "t18-diag-unknown-ty",
                "(def f (v) (match v ((: x NoSuchType) x)))",
                "Match error: type pattern cannot test nosuchtype",
                xae_make_env()
            )) of
                true ->
                    case al_truthy(xae_assert_err_msg(
                        "t18-diag-tparam-ty",
                        "(def (f a) ((v a)) (match v ((: x a) x)))",
                        "Match error: type pattern cannot test a",
                        xae_make_env()
                    )) of
                        true ->
                            case al_truthy(xae_assert_err_msg(
                                "t18-diag-reserved-var-record",
                                "(data Bad (record (x i64)))",
                                "Data error: reserved variant name record",
                                xae_make_env()
                            )) of
                                true ->
                                    case al_truthy(xae_assert_err_msg(
                                        "t18-diag-reserved-var-colon",
                                        "(data Bad (: (x i64)))",
                                        "Data error: reserved variant name :",
                                        xae_make_env()
                                    )) of
                                        true ->
                                            case al_truthy(xae_assert_err_msg(
                                                "t18-diag-if-some-bad-bnds",
                                                "(def f (e) (if-some ((x i64) e) x 0))",
                                                "if-some: expected (var expr) or ((var expr) ...) with valid variable symbols",
                                                xae_make_env()
                                            )) of
                                                true ->
                                                    case al_truthy(xae_assert_err_msg(
                                                        "t18-diag-when-some-bad-bnds",
                                                        "(def f (e) (when-some (nil e) 1))",
                                                        "when-some: expected (var expr) or ((var expr) ...) with valid variable symbols",
                                                        xae_make_env()
                                                    )) of
                                                        true ->
                                                            case al_truthy(xae_assert_err_msg(
                                                                "t18-diag-if-some-too-many-else",
                                                                "(def f (e) (if-some (x e) x 1 2))",
                                                                "if-some: expected at most 1 else expression",
                                                                xae_make_env()
                                                            )) of
                                                                true ->
                                                                    case al_truthy(xae_assert_err_msg(
                                                                        "t18-diag-if-match-bad-arity",
                                                                        "(def f (e) (if-match x e))",
                                                                        "if-match: expected (if-match pattern expr then [else])",
                                                                        xae_make_env()
                                                                    )) of
                                                                        true ->
                                                                            xae_assert_err_msg(
                                                                                "t18-diag-when-match-bad-arity",
                                                                                "(def f (e) (when-match x e))",
                                                                                "when-match: expected (when-match pattern expr body ...)",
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

