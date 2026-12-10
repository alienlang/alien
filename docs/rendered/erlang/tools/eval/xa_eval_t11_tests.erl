% [Alien pure view (erlang) | 14 fns, 0 structs | 14 effectful]
-module(alien_mod).
-export([xae_test_t11/0, xae_test_t11_fix/0, xae_test_t11_num/0, xae_test_t11_num_pos/0, xae_test_t11_num_trait/0, xae_test_t11_cov/0, xae_test_t11_super/0, xae_test_t11_dflt/0, xae_test_t11_par/0, xae_test_t11_par_dispatch/0, xae_test_t11_par_coherence/0, xae_test_t11_review/0, xae_test_t11_review_names_eff/0, xae_test_t11_review_constraints/0]).

%% Suite 17: Wave-T11 evaluator parity: the exact numeric types `int` (fixnum or BigInt) and `num` (any number) in
%% every type position, covariant effect arguments, supertraits, default methods and parameterized impls.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_t11() ->
    case al_truthy(xae_test_t11_num()) of
        true ->
            case al_truthy(xae_test_t11_num_pos()) of
                true ->
                    case al_truthy(xae_test_t11_num_trait()) of
                        true ->
                            case al_truthy(xae_test_t11_cov()) of
                                true ->
                                    case al_truthy(xae_test_t11_super()) of
                                        true ->
                                            case al_truthy(xae_test_t11_dflt()) of
                                                true ->
                                                    case al_truthy(xae_test_t11_par()) of
                                                        true ->
                                                            case al_truthy(xae_test_t11_review()) of true -> xae_test_t11_fix(); false -> nil end;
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

%% Suite 17 part 9 (Wave-T11 adversarial review fixes): the real `fixnump` builtin and its narrowing
%% (Tools-H4), and inline refinement contracts on trait default and impl methods (Tools-H5).
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_t11_fix() ->
    case al_truthy(xae_assert_run(
        "t11-fix-fixnump-basics",
        "(list (fixnump 42) (fixnump 0) (fixnump -7)\n             (fixnump 1000000000000000000000000) (fixnump -1000000000000000000000000)\n             (fixnump 1.5) (fixnump \"42\") (fixnump 'k) (fixnump nil) (fixnump (list 1)))",
        [true, true, true, nil, nil, nil, nil, nil, nil, nil],
        xae_make_env()
    )) of
        true ->
            case al_truthy(xae_assert_run(
                "t11-fix-fixnump-boundaries",
                "(list (fixnump 1152921504606846975) (fixnump 1152921504606846976)\n             (fixnump -1152921504606846976) (fixnump -1152921504606846977))",
                [true, nil, true, nil],
                xae_make_env()
            )) of
                true ->
                    case al_truthy(xae_assert_run(
                        "t11-fix-fixnump-narrowing",
                        "(def f ((x int)) -> int (if (fixnump x) (fx+ x 1) 0))\n       (list (f 41) (f 1000000000000000000000000))",
                        [42, 0],
                        xae_make_env()
                    )) of
                        true ->
                            case al_truthy(xae_assert_run("t11-fix-fixnump-shadowed-locally", "(let ((fixnump 7)) fixnump)", 7, xae_make_env())) of
                                true ->
                                    case al_truthy(xae_assert_run(
                                        "t11-fix-default-ret-refinement",
                                        "(trait (Ab a) (v ((x a)) -> i64)\n         (def absv ((x a)) -> (i64 (>= result 0))\n           (let ((n (v x))) (if (fx>= n 0) n (fx- 0 n)))))\n       (impl (Ab i64) (def v ((x i64)) -> i64 x))\n       (list (absv 5) (absv -5))",
                                        [5, 5],
                                        xae_make_env_ct()
                                    )) of
                                        true ->
                                            case al_truthy(xae_assert_err_msg(
                                                "t11-fix-default-ret-refinement-enforced",
                                                "(trait (Ab a) (v ((x a)) -> i64) (def absv ((x a)) -> (i64 (>= result 0)) -1))\n       (impl (Ab i64) (def v ((x i64)) -> i64 x))\n       (absv 5)",
                                                "Contract violation (ensures) in absv: (>= result 0)",
                                                xae_make_env_ct()
                                            )) of
                                                true ->
                                                    case al_truthy(xae_assert_run(
                                                        "t11-fix-impl-param-refinement",
                                                        "(trait (Sc a) (sc ((x a) (y i64)) -> i64))\n       (impl (Sc i64) (def sc ((x i64) (y i64 (> y 0))) -> i64 (fx+ x y)))\n       (sc 1 2)",
                                                        3,
                                                        xae_make_env_ct()
                                                    )) of
                                                        true ->
                                                            case al_truthy(xae_assert_err_msg(
                                                                "t11-fix-impl-param-refinement-enforced",
                                                                "(trait (Sc a) (sc ((x a) (y i64)) -> i64))\n       (impl (Sc i64) (def sc ((x i64) (y i64 (> y 0))) -> i64 (fx+ x y)))\n       (sc 1 0)",
                                                                "Contract violation (requires) in sc: (> y 0)",
                                                                xae_make_env_ct()
                                                            )) of
                                                                true ->
                                                                    case al_truthy(xae_assert_run(
                                                                        "t11-fix-impl-ret-refinement",
                                                                        "(trait (Sc a) (sc ((x a)) -> (i64 (>= result 0))))\n       (impl (Sc i64) (def sc ((x i64)) -> (i64 (>= result 0)) 7))\n       (sc 1)",
                                                                        7,
                                                                        xae_make_env_ct()
                                                                    )) of
                                                                        true ->
                                                                            xae_assert_err_msg(
                                                                                "t11-fix-impl-ret-refinement-sig",
                                                                                "(trait (Sc a) (sc ((x a)) -> i64))\n       (impl (Sc i64) (def sc ((x i64)) -> (i64 (>= result 0)) 7))\n       (sc 1)",
                                                                                "Impl error: method sc of trait sc for i64 must return i64",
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
    end.

%% Suite 17 part 1: the `int` and `num` runtime guards on def parameters and returns, with their error wording.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_t11_num() ->
    case al_truthy(xae_assert_run(
        "t11-int-accepts-fixnum-and-bigint",
        "(def f ((x int)) -> int x)\n       (let ((big (* 1000000000000 1000000000000 1000)))\n         (list (f 5) (f -7) (equal (f big) big) (equal (f (- 0 big)) (- 0 big))))",
        [5, -7, true, true],
        xae_make_env()
    )) of
        true ->
            case al_truthy(xae_assert_err_msg(
                "t11-int-rejects-f64",
                "(def f ((x int)) x) (f 1.5)",
                "Type error: expected int, got f64",
                xae_make_env()
            )) of
                true ->
                    case al_truthy(xae_assert_err_msg(
                        "t11-int-rejects-str",
                        "(def f ((x int)) x) (f \"7\")",
                        "Type error: expected int, got string",
                        xae_make_env()
                    )) of
                        true ->
                            case al_truthy(xae_assert_err_msg(
                                "t11-int-rejects-sym",
                                "(def f ((x int)) x) (f 'k)",
                                "Type error: expected int, got symbol",
                                xae_make_env()
                            )) of
                                true ->
                                    case al_truthy(xae_assert_run(
                                        "t11-num-accepts-all-number-kinds",
                                        "(def g ((x num)) -> num x)\n       (let ((big (* 1000000000000 1000000000000 1000)))\n         (list (g 1) (g 2.5) (equal (g big) big) (g -0.5)))",
                                        [1, 2.5, true, -0.5],
                                        xae_make_env()
                                    )) of
                                        true ->
                                            case al_truthy(xae_assert_err_msg(
                                                "t11-num-rejects-str",
                                                "(def g ((x num)) x) (g \"1\")",
                                                "Type error: expected num, got string",
                                                xae_make_env()
                                            )) of
                                                true ->
                                                    case al_truthy(xae_assert_err_msg(
                                                        "t11-num-rejects-nil",
                                                        "(def g ((x num)) x) (g nil)",
                                                        "Type error: expected num, got nil",
                                                        xae_make_env()
                                                    )) of
                                                        true ->
                                                            case al_truthy(xae_assert_err_msg(
                                                                "t11-int-return-rejects-f64",
                                                                "(def h (x) -> int x) (h 2.5)",
                                                                "Type error: expected int, got f64",
                                                                xae_make_env()
                                                            )) of
                                                                true ->
                                                                    case al_truthy(xae_assert_err_msg(
                                                                        "t11-num-return-rejects-str",
                                                                        "(def h (x) -> num x) (h \"s\")",
                                                                        "Type error: expected num, got string",
                                                                        xae_make_env()
                                                                    )) of
                                                                        true ->
                                                                            case al_truthy(xae_assert_run(
                                                                                "t11-int-widens-i64-annotations",
                                                                                "(def add ((a int) (b int)) -> int (+ a b))\n       (def via-i64 ((x i64)) -> int (add x x))\n       (list (via-i64 21) (equal (add (* 1000000000000 1000000000000) 0) (* 1000000000000 1000000000000)))",
                                                                                [42, true],
                                                                                xae_make_env()
                                                                            )) of
                                                                                true ->
                                                                                    case al_truthy(xae_assert_err_msg(
                                                                                        "t11-i64-overflow-message-kept",
                                                                                        "(def f ((x i64)) x) (f (* 1000000000000 1000000000000))",
                                                                                        "i64 overflow: value is outside the 61-bit i64 range",
                                                                                        xae_make_env()
                                                                                    )) of
                                                                                        true ->
                                                                                            case al_truthy(xae_assert_err_msg(
                                                                                                "t11-fixnum-overflow-message-kept",
                                                                                                "(def f (x) -> fixnum x) (f (* 1000000000000 1000000000000))",
                                                                                                "i64 overflow: value is outside the 61-bit i64 range",
                                                                                                xae_make_env()
                                                                                            )) of
                                                                                                true ->
                                                                                                    case al_truthy(xae_assert_run(
                                                                                                        "t11-number-is-num-synonym",
                                                                                                        "(def f ((x number)) -> number x) (list (f 1) (f 1.5))",
                                                                                                        [1, 1.5],
                                                                                                        xae_make_env()
                                                                                                    )) of
                                                                                                        true ->
                                                                                                            case al_truthy(xae_assert_run(
                                                                                                                "t11-num-alias-shadows-builtin",
                                                                                                                "(type num i64) (def f ((k num)) -> num (+ k 1)) (f 41)",
                                                                                                                42,
                                                                                                                xae_make_env()
                                                                                                            )) of
                                                                                                                true ->
                                                                                                                    case al_truthy(xae_assert_run(
                                                                                                                        "t11-num-alias-mixed-case-shadows-builtin",
                                                                                                                        "(type Num i64) (def f ((k Num)) -> Num (+ k 1)) (f 41)",
                                                                                                                        42,
                                                                                                                        xae_make_env()
                                                                                                                    )) of
                                                                                                                        true ->
                                                                                                                            xae_assert_err_msg(
                                                                                                                                "t11-num-alias-shadow-rejects-f64",
                                                                                                                                "(type num i64) (def f ((k num)) -> num (+ k 1)) (f 1.5)",
                                                                                                                                "Type error",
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
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Suite 17 part 2: `int` / `num` in lambda, binder, field, optional, union, container, fn, tuple, values, alias and
%% effect-parameterized positions.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_t11_num_pos() ->
    case al_truthy(xae_assert_run(
        "t11-lambda-params-and-returns",
        "(let ((f (lambda ((x int) (y num)) -> num (if (f64p y) y (+ x y))))\n             (g (lambda ((x num)) -> int 3)))\n         (list (f 1 2) (f 1 0.5) (g 2.5)))",
        [3, 0.5, 3],
        xae_make_env()
    )) of
        true ->
            case al_truthy(xae_assert_err_msg(
                "t11-lambda-int-param-rejects-f64",
                "((lambda ((x int)) x) 1.5)",
                "Type error: lambda parameter x failed runtime type check",
                xae_make_env()
            )) of
                true ->
                    case al_truthy(xae_assert_err_msg(
                        "t11-lambda-num-return-rejects-str",
                        "((lambda (x) -> num x) \"s\")",
                        "Type error: expected num, got string",
                        xae_make_env()
                    )) of
                        true ->
                            case al_truthy(xae_assert_run(
                                "t11-typed-binders",
                                "(let (((a int) 1) ((b num) 2.5))\n         (let* (((c int) (+ a 1)) ((d (? int)) nil))\n           (bind ((x int) (y num)) (values 4 0.5)\n             (mv-let ((p int) (q num)) (values 5 6)\n               (list a b c d x y p q)))))",
                                [1, 2.5, 2, nil, 4, 0.5, 5, 6],
                                xae_make_env()
                            )) of
                                true ->
                                    case al_truthy(xae_assert_err_msg(
                                        "t11-binder-type-validated",
                                        "(let (((a (list nope)) nil)) a)",
                                        "Type error: unknown type nope",
                                        xae_make_env()
                                    )) of
                                        true ->
                                            case al_truthy(xae_assert_run(
                                                "t11-struct-and-data-fields",
                                                "(struct Acct (id int) (bal num))\n       (data Amt (Whole (n int)) (Frac (x num)))\n       (let ((a (make-acct (* 1000000000000 1000000000000) 2.5)))\n         (list (acct-bal a) (equal (acct-id a) (* 1000000000000 1000000000000))\n               (whole-n (Whole 3)) (frac-x (Frac 0.25))))",
                                                [2.5, true, 3, 0.25],
                                                xae_make_env()
                                            )) of
                                                true ->
                                                    case al_truthy(xae_assert_err_msg(
                                                        "t11-struct-int-field-rejects-f64",
                                                        "(struct Acct (id int)) (make-acct 1.5)",
                                                        "Type error: expected int, got f64",
                                                        xae_make_env()
                                                    )) of
                                                        true ->
                                                            case al_truthy(xae_assert_err_msg(
                                                                "t11-data-num-field-rejects-str",
                                                                "(data Amt (Frac (x num))) (Frac \"q\")",
                                                                "Type error: expected num, got string",
                                                                xae_make_env()
                                                            )) of
                                                                true ->
                                                                    case al_truthy(xae_assert_run(
                                                                        "t11-optional-int",
                                                                        "(def f ((x (? int))) -> (? int) x) (list (f nil) (f 4) (equal (f (* 1000000000000 1000000000000)) (* 1000000000000 1000000000000)))",
                                                                        [nil, 4, true],
                                                                        xae_make_env()
                                                                    )) of
                                                                        true ->
                                                                            case al_truthy(xae_assert_err_msg(
                                                                                "t11-optional-int-rejects-f64",
                                                                                "(def f ((x (? int))) x) (f 1.5)",
                                                                                "Type error: expected (? int), got f64",
                                                                                xae_make_env()
                                                                            )) of
                                                                                true ->
                                                                                    case al_truthy(xae_assert_err_msg(
                                                                                        "t11-optional-num-rejects-str",
                                                                                        "(def f ((x (? num))) x) (f \"s\")",
                                                                                        "Type error: expected (? num), got string",
                                                                                        xae_make_env()
                                                                                    )) of
                                                                                        true ->
                                                                                            case al_truthy(xae_assert_run(
                                                                                                "t11-union-int-str",
                                                                                                "(def f ((x (or int str))) -> (or int str) x) (list (f 1) (f \"s\") (equal (f (* 1000000000000 1000000000000)) (* 1000000000000 1000000000000)))",
                                                                                                [1, "s", true],
                                                                                                xae_make_env()
                                                                                            )) of
                                                                                                true ->
                                                                                                    case al_truthy(xae_assert_err_msg(
                                                                                                        "t11-union-int-str-rejects-f64",
                                                                                                        "(def f ((x (or int str))) x) (f 1.5)",
                                                                                                        "Type error: expected int | str, got f64",
                                                                                                        xae_make_env()
                                                                                                    )) of
                                                                                                        true ->
                                                                                                            case al_truthy(xae_assert_err_msg(
                                                                                                                "t11-union-num-sym-rejects-str",
                                                                                                                "(def f ((x (or num sym))) x) (f \"s\")",
                                                                                                                "Type error: expected num | sym, got string",
                                                                                                                xae_make_env()
                                                                                                            )) of
                                                                                                                true ->
                                                                                                                    case al_truthy(xae_assert_run(
                                                                                                                        "t11-containers-fn-tuple-values",
                                                                                                                        "(def l ((xs (list int))) -> (list num) xs)\n       (def v ((xs (vec num))) -> (vec num) xs)\n       (def m ((xs (map str int))) -> (map str int) xs)\n       (def p ((xs (pvec int))) -> (pvec int) xs)\n       (def ap ((f (fn (int) num)) (x int)) -> num (funcall f x))\n       (def tp ((x (tuple int num))) -> (tuple int num) x)\n       (def two ((x int)) -> (values int num) (values x 0.5))\n       (mv-let (a b) (two 7)\n         (list (l (list 1 2)) (len (v (vec 1 2.5))) (len (m (map))) (pvec-len (p (pvec-push (pvec-push (pvec-empty) 1) 2)))\n               (ap (lambda ((n int)) -> num (+ n n)) 4) (len (tp (vec 1 2.5))) a b))",
                                                                                                                        [[1, 2], 2, 0, 2, 8, 2, 7, 0.5],
                                                                                                                        xae_make_env()
                                                                                                                    )) of
                                                                                                                        true ->
                                                                                                                            case al_truthy(xae_assert_run(
                                                                                                                                "t11-alias-and-effect-parameterized",
                                                                                                                                "(type I int)\n       (type (Cb !e) (fn (int) num !e))\n       (struct (Job !e) (cb (Cb !e)) (n int))\n       (def run ((j (Job !io)) (k I)) -> num (funcall (job-cb j) (+ k (job-n j))))\n       (run (make-job (lambda ((x int)) -> num x) 2) 3)",
                                                                                                                                5,
                                                                                                                                xae_make_env()
                                                                                                                            )) of
                                                                                                                                true ->
                                                                                                                                    xae_assert_err_msg(
                                                                                                                                        "t11-alias-int-rejects-f64",
                                                                                                                                        "(type I int) (def f ((x I)) x) (f 1.5)",
                                                                                                                                        "Type error: expected int, got f64",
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
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Suite 17 part 3: trait dispatch on `int` / `num` impls under the most-specific-impl rule.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_t11_num_trait() ->
    case al_truthy(xae_assert_run(
        "t11-impl-int-catches-fixnum-and-bigint",
        "(trait (Show a) (shw ((x a)) -> str))\n       (impl (Show int) (def shw ((x int)) -> str \"int\"))\n       (impl (Show f64) (def shw ((x f64)) -> str \"f64\"))\n       (list (shw 1) (shw (* 1000000000000 1000000000000)) (shw 1.5))",
        ["int", "int", "f64"],
        xae_make_env()
    )) of
        true ->
            case al_truthy(xae_assert_run(
                "t11-impl-num-catches-every-number",
                "(trait (Show a) (shw ((x a)) -> str))\n       (impl (Show num) (def shw ((x num)) -> str \"num\"))\n       (list (shw 1) (shw (* 1000000000000 1000000000000)) (shw 1.5))",
                ["num", "num", "num"],
                xae_make_env()
            )) of
                true ->
                    case al_truthy(xae_assert_run(
                        "t11-most-specific-impl-wins",
                        "(trait (Show a) (shw ((x a)) -> str))\n       (impl (Show num) (def shw ((x num)) -> str \"num\"))\n       (impl (Show int) (def shw ((x int)) -> str \"int\"))\n       (impl (Show i64) (def shw ((x i64)) -> str \"i64\"))\n       (list (shw 1) (shw (* 1000000000000 1000000000000)) (shw 1.5))",
                        ["i64", "int", "num"],
                        xae_make_env()
                    )) of
                        true ->
                            case al_truthy(xae_assert_err_msg(
                                "t11-num-impl-does-not-catch-str",
                                "(trait (Show a) (shw ((x a)) -> str))\n       (impl (Show num) (def shw ((x num)) -> str \"num\"))\n       (shw \"s\")",
                                "Type error: type str does not implement trait show (calling trait method shw)",
                                xae_make_env()
                            )) of
                                true ->
                                    case al_truthy(xae_assert_run(
                                        "t11-constrained-generic-on-int",
                                        "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord int) (def cmp ((x int) (y int)) -> i64 (if (< x y) -1 (if (= x y) 0 1))))\n       (def (mx (a Ord)) ((x a) (y a)) -> a (if (> (cmp x y) 0) x y))\n       (def wrap ((p int) (q int)) -> int (mx p q))\n       (list (mx 3 9) (equal (mx 3 (* 1000000000000 1000000000000)) (* 1000000000000 1000000000000)) (wrap 4 2))",
                                        [9, true, 4],
                                        xae_make_env()
                                    )) of
                                        true ->
                                            case al_truthy(xae_assert_run(
                                                "t11-constrained-generic-on-num",
                                                "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord num) (def cmp ((x num) (y num)) -> i64 (if (f64p x) -1 1)))\n       (def (mx (a Ord)) ((x a) (y a)) -> a (if (> (cmp x y) 0) x y))\n       (def wrap ((p num) (q num)) -> num (mx p q))\n       (list (wrap 1 2.5) (wrap 3.5 2))",
                                                [1, 2],
                                                xae_make_env()
                                            )) of
                                                true ->
                                                    case al_truthy(xae_assert_err_msg(
                                                        "t11-int-impl-rejects-f64-generic-arg",
                                                        "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord int) (def cmp ((x int) (y int)) -> i64 0))\n       (def (mx (a Ord)) ((x a)) -> a x)\n       (def wrap ((p any)) (mx p))\n       (wrap 1.5)",
                                                        "Type error: type f64 does not implement trait ord (required by type parameter a)",
                                                        xae_make_env()
                                                    )) of
                                                        true ->
                                                            case al_truthy(xae_assert_err_msg(
                                                                "t11-int-impl-param-rejects-f64-second-arg",
                                                                "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord int) (def cmp ((x int) (y int)) -> i64 0))\n       (def g ((p any) (q any)) (cmp p q))\n       (g 1 2.5)",
                                                                "Type error: argument 2 of trait method cmp expects int but got f64",
                                                                xae_make_env()
                                                            )) of
                                                                true ->
                                                                    case al_truthy(xae_assert_err_msg(
                                                                        "t11-bigint-into-i64-impl-keeps-overflow-message",
                                                                        "(trait (Show a) (shw ((x a)) -> str))\n       (impl (Show i64) (def shw ((x i64)) -> str \"i\"))\n       (def g ((v any)) (shw v))\n       (g (* 1000000000000 1000000000000))",
                                                                        "i64 overflow: value is outside the 61-bit i64 range",
                                                                        xae_make_env()
                                                                    )) of
                                                                        true ->
                                                                            case al_truthy(xae_assert_run(
                                                                                "t11-static-join-i64-into-int",
                                                                                "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord int) (def cmp ((x int) (y int)) -> i64 (if (< x y) -1 1)))\n       (def (mx (a Ord)) ((x a) (y a)) -> a (if (> (cmp x y) 0) x y))\n       (def w ((p int)) -> int (mx p 1))\n       (list (w 5) (w -5))",
                                                                                [5, 1],
                                                                                xae_make_env()
                                                                            )) of
                                                                                true ->
                                                                                    case al_truthy(xae_assert_err_msg(
                                                                                        "t11-static-i64-f64-impls-conflict",
                                                                                        "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 0))\n       (impl (Ord f64) (def cmp ((x f64) (y f64)) -> i64 0))\n       (def (mx (a Ord)) ((x a) (y a)) -> a x)\n       (def main () (mx 1 2.5))",
                                                                                        "Type error: type parameter a is bound to both i64 and f64 in the same call",
                                                                                        xae_make_env()
                                                                                    )) of
                                                                                        true ->
                                                                                            case al_truthy(xae_assert_run(
                                                                                                "t11-static-i64-f64-join-under-num-impl",
                                                                                                "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord num) (def cmp ((x num) (y num)) -> i64 (if (f64p x) 1 -1)))\n       (def (mx (a Ord)) ((x a) (y a)) -> a (if (> (cmp x y) 0) x y))\n       (list (mx 1 2.5) (mx 2.5 1) (cmp 1 2.5) (cmp 2.5 1))",
                                                                                                [2.5, 2.5, -1, 1],
                                                                                                xae_make_env()
                                                                                            )) of
                                                                                                true ->
                                                                                                    case al_truthy(xae_assert_err_msg(
                                                                                                        "t11-static-int-arg-into-i64-impl",
                                                                                                        "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 0))\n       (def g ((p int)) -> i64 (cmp 1 p))\n       1",
                                                                                                        "Type error: type int does not implement trait ord (calling trait method cmp)",
                                                                                                        xae_make_env()
                                                                                                    )) of
                                                                                                        true ->
                                                                                                            xae_assert_run(
                                                                                                                "t11-int-and-num-publish-impl-names",
                                                                                                                "(trait (Show a) (shw ((x a)) -> str))\n       (impl (Show int) (def shw ((x int)) -> str \"int\"))\n       (impl (Show num) (def shw ((x num)) -> str \"num\"))\n       (list (__xat_impl_show_int_shw 1) (__xat_impl_show_num_shw 1.5))",
                                                                                                                ["int", "num"],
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

%% Suite 17 part 4: covariant effect arguments in impl signatures (narrower flows into wider, never the reverse).
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_t11_cov() ->
    case al_truthy(xae_assert_run(
        "t11-cov-return-narrower-effects-accepted",
        "(struct (Router !e) (h (fn (i64) i64 !e)))\n       (trait (Mk a) (mk ((x a)) -> (Router (!io !fs))))\n       (impl (Mk i64) (def mk ((x i64)) -> (Router !io) (make-router (lambda ((n i64)) -> i64 (+ n x)))))\n       (funcall (router-h (mk 2)) 40)",
        42,
        xae_make_env()
    )) of
        true ->
            case al_truthy(xae_assert_run(
                "t11-cov-pure-flows-anywhere",
                "(struct (Router !e) (h (fn (i64) i64 !e)))\n       (trait (Mk a) (mk ((x a)) -> (Router !io)))\n       (impl (Mk i64) (def mk ((x i64)) -> (Router !pure) (make-router (lambda ((n i64)) -> i64 n))))\n       (funcall (router-h (mk 1)) 7)",
                7,
                xae_make_env()
            )) of
                true ->
                    case al_truthy(xae_assert_err_msg(
                        "t11-cov-return-wider-effects-rejected",
                        "(struct (Router !e) (h (fn (i64) i64 !e)))\n       (trait (Mk a) (mk ((x a)) -> (Router !io)))\n       (impl (Mk i64) (def mk ((x i64)) -> (Router (!io !fs)) (make-router (lambda ((n i64)) -> i64 n))))\n       1",
                        "Impl error: method mk of trait mk for i64 must return (router !io), got (router (!io !fs))",
                        xae_make_env()
                    )) of
                        true ->
                            case al_truthy(xae_assert_run(
                                "t11-cov-param-wider-effects-accepted",
                                "(struct (Router !e) (h (fn (i64) i64 !e)))\n       (trait (Run a) (run ((x a) (r (Router !io))) -> i64))\n       (impl (Run i64) (def run ((x i64) (r (Router (!io !net)))) -> i64 (funcall (router-h r) x)))\n       (run 5 (make-router (lambda ((n i64)) -> i64 (* n 2))))",
                                10,
                                xae_make_env()
                            )) of
                                true ->
                                    case al_truthy(xae_assert_err_msg(
                                        "t11-cov-param-narrower-effects-rejected",
                                        "(struct (Router !e) (h (fn (i64) i64 !e)))\n       (trait (Run a) (run ((x a) (r (Router (!io !net)))) -> i64))\n       (impl (Run i64) (def run ((x i64) (r (Router !io))) -> i64 1))\n       1",
                                        "Impl error: parameter r of method run of trait run for i64 must have type (router (!io !net)), got (router !io)",
                                        xae_make_env()
                                    )) of
                                        true ->
                                            case al_truthy(xae_assert_run(
                                                "t11-cov-fn-effect-clause",
                                                "(trait (Mk a) (mk ((x a)) -> (fn (i64) i64 !io)))\n       (impl (Mk i64) (def mk ((x i64)) -> (fn (i64) i64) (lambda ((n i64)) -> i64 (+ n x))))\n       (funcall (mk 1) 2)",
                                                3,
                                                xae_make_env()
                                            )) of
                                                true ->
                                                    case al_truthy(xae_assert_err_msg(
                                                        "t11-cov-fn-effect-clause-reverse-rejected",
                                                        "(trait (Mk a) (mk ((x a)) -> (fn (i64) i64)))\n       (impl (Mk i64) (def mk ((x i64)) -> (fn (i64) i64 !io) (lambda ((n i64)) -> i64 n)))\n       1",
                                                        "Impl error: method mk of trait mk for i64 must return (fn (i64) i64), got (fn (i64) i64 !io)",
                                                        xae_make_env()
                                                    )) of
                                                        true ->
                                                            case al_truthy(xae_assert_err_msg(
                                                                "t11-cov-impl-extra-effect-rejected",
                                                                "(trait (Emit a) (emit ((x a)) -> i64 !io))\n       (impl (Emit i64) (def emit ((x i64)) -> i64 (!io !fs) x))\n       1",
                                                                "Impl error: method emit of trait emit for i64 declares effects that differ from the trait",
                                                                xae_make_env()
                                                            )) of
                                                                true ->
                                                                    case al_truthy(xae_assert_err_msg(
                                                                        "t11-cov-pure-arg-into-pure-only-rejected",
                                                                        "(struct (Router !e) (h (fn (i64) i64 !e)))\n       (trait (Mk a) (mk ((x a)) -> (Router !pure)))\n       (impl (Mk i64) (def mk ((x i64)) -> (Router !io) (make-router (lambda ((n i64)) -> i64 n))))\n       1",
                                                                        "Impl error: method mk of trait mk for i64 must return (router !pure), got (router !io)",
                                                                        xae_make_env()
                                                                    )) of
                                                                        true ->
                                                                            case al_truthy(xae_assert_err_msg(
                                                                                "t11-cov-impl-effect-subset-still-rejected",
                                                                                "(trait (Emit a) (emit ((x a)) -> i64 (!io !fs)))\n       (impl (Emit i64) (def emit ((x i64)) -> i64 !fs (+ x 1)))\n       1",
                                                                                "Impl error: method emit of trait emit for i64 declares effects that differ from the trait",
                                                                                xae_make_env()
                                                                            )) of
                                                                                true ->
                                                                                    case al_truthy(xae_assert_err_msg(
                                                                                        "t11-cov-impl-dropped-effect-still-rejected",
                                                                                        "(trait (Emit a) (emit ((x a)) -> i64 !io))\n       (impl (Emit i64) (def emit ((x i64)) -> i64 x))\n       1",
                                                                                        "Impl error: method emit of trait emit for i64 declares effects that differ from the trait",
                                                                                        xae_make_env()
                                                                                    )) of
                                                                                        true ->
                                                                                            begin
                                                                                                Sm = al_put(al_put(al_put(#{}, xae_evar_key("router"), [co]), xae_evar_key("box"), [inv, co]), xae_evar_key("sink"), [inv]),
                                                                                                case al_truthy(xae_assert_ok(
                                                                                                    "t11-cov-flows-helper",
                                                                                                    [
                                                                                                        xae_ty_flows_p([router, '!io'], [router, ['!io', '!fs']], Sm),
                                                                                                        xae_ty_flows_p([router, ['!io', '!fs']], [router, '!io'], Sm),
                                                                                                        xae_ty_flows_p([router, '!pure'], [router, '!io'], Sm),
                                                                                                        xae_ty_flows_p([list, [router, '!pure']], [list, [router, '!io']], Sm),
                                                                                                        xae_ty_flows_p([box, i64, '!io'], [box, i64, ['!io', '!fs']], Sm),
                                                                                                        xae_ty_flows_p([box, i64, '!io'], [box, int, '!io'], Sm),
                                                                                                        xae_ty_flows_p(
                                                                                                            [fn, [[router, ['!io', '!fs']]], [router, '!pure']],
                                                                                                            [fn, [[router, '!io']], [router, '!io']],
                                                                                                            Sm
                                                                                                        ),
                                                                                                        xae_ty_flows_p([fn, [[router, '!io']], i64], [fn, [[router, ['!io', '!fs']]], i64], Sm),
                                                                                                        xae_ty_flows_p([sink, '!pure'], [sink, '!io'], Sm),
                                                                                                        xae_ty_flows_p([sink, ['!fs', '!io']], [sink, ['!io', '!fs']], Sm),
                                                                                                        xae_ty_flows_p([undeclared, '!pure'], [undeclared, '!io'], Sm)
                                                                                                    ],
                                                                                                    [true, nil, true, nil, true, nil, true, nil, nil, true, nil]
                                                                                                )) of
                                                                                                    true ->
                                                                                                        xae_assert_ok(
                                                                                                            "t11-cov-join-unions-effects",
                                                                                                            [
                                                                                                                string:lowercase(xae_format_sexp(xae_ty_join([router, '!io'], [router, '!fs'], Sm))),
                                                                                                                string:lowercase(xae_format_sexp(xae_ty_join([router, '!pure'], [router, '!io'], Sm))),
                                                                                                                string:lowercase(xae_format_sexp(xae_ty_join([box, i64, ['!io', '!fs']], [box, i64, '!net'], Sm))),
                                                                                                                xae_ty_join([router, '!io'], [other, '!io'], Sm),
                                                                                                                xae_ty_join([box, i64, '!io'], [box, str, '!io'], Sm),
                                                                                                                xae_ty_join([list, [router, '!io']], [list, [router, '!fs']], Sm),
                                                                                                                xae_ty_join([sink, '!io'], [sink, '!fs'], Sm),
                                                                                                                string:lowercase(xae_format_sexp(xae_ty_join([sink, ['!io', '!fs']], [sink, ['!fs', '!io']], Sm)))
                                                                                                            ],
                                                                                                            [
                                                                                                                "(router (!io !fs))",
                                                                                                                "(router !io)",
                                                                                                                "(box i64 (!io !fs !net))",
                                                                                                                'xae-no-join',
                                                                                                                'xae-no-join',
                                                                                                                'xae-no-join',
                                                                                                                'xae-no-join',
                                                                                                                "(sink (!io !fs))"
                                                                                                            ]
                                                                                                        );
                                                                                                    false -> nil
                                                                                                end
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

%% Suite 17 part 5: supertraits (validation, cycles, required supertrait impls and transitive constraint grants).
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_t11_super() ->
    case al_truthy(xae_assert_run(
        "t11-super-transitive-grant",
        "(trait (Eq a) (eqv ((x a) (y a)) -> bool))\n       (trait (Show a) (shw ((x a)) -> str))\n       (trait (Ord a) :super ((Eq a) (Show a)) (cmp ((x a) (y a)) -> i64))\n       (trait (Rank a) :super (Ord a) (rank ((x a)) -> i64))\n       (impl (Eq i64) (def eqv ((x i64) (y i64)) -> bool (= x y)))\n       (impl (Show i64) (def shw ((x i64)) -> str (str x)))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (if (< x y) -1 (if (= x y) 0 1))))\n       (impl (Rank i64) (def rank ((x i64)) -> i64 x))\n       (def (desc (a Rank)) ((x a) (y a)) -> str\n         (cat (if (eqv x y) \"eq\" \"ne\") \":\" (shw x) \":\" (str (cmp x y)) \":\" (str (rank y))))\n       (list (desc 1 1) (desc 1 2))",
        ["eq:1:0:1", "ne:1:-1:2"],
        xae_make_env()
    )) of
        true ->
            case al_truthy(xae_assert_run(
                "t11-super-declared-after-use",
                "(trait (Ord a) :super (Eq a) (cmp ((x a) (y a)) -> i64))\n       (trait (Eq a) (eqv ((x a) (y a)) -> bool))\n       (impl (Eq str) (def eqv ((x str) (y str)) -> bool (equal x y)))\n       (impl (Ord str) (def cmp ((x str) (y str)) -> i64 (if (equal x y) 0 1)))\n       (def (same (a Ord)) ((x a) (y a)) -> bool (eqv x y))\n       (list (same \"a\" \"a\") (same \"a\" \"b\"))",
                [true, nil],
                xae_make_env()
            )) of
                true ->
                    case al_truthy(xae_assert_err_msg(
                        "t11-super-grant-excludes-unrelated-trait",
                        "(trait (Eq a) (eqv ((x a) (y a)) -> bool))\n       (trait (Hash a) (hsh ((x a)) -> i64))\n       (trait (Ord a) :super (Eq a) (cmp ((x a) (y a)) -> i64))\n       (def (f (a Ord)) ((x a)) -> i64 (hsh x))\n       1",
                        "Type error: type parameter a lacks required trait constraint hash",
                        xae_make_env()
                    )) of
                        true ->
                            case al_truthy(xae_assert_err_msg(
                                "t11-super-unknown",
                                "(trait (Ord a) :super (Nope a) (cmp ((x a) (y a)) -> i64)) 1",
                                "Trait error: unknown supertrait nope of trait ord",
                                xae_make_env()
                            )) of
                                true ->
                                    case al_truthy(xae_assert_err_msg(
                                        "t11-super-cycle-two",
                                        "(trait (A x) :super (B x) (fa ((v x)) -> i64))\n       (trait (B x) :super (A x) (fb ((v x)) -> i64))\n       1",
                                        "Trait error: supertrait cycle: a -> b -> a",
                                        xae_make_env()
                                    )) of
                                        true ->
                                            case al_truthy(xae_assert_err_msg(
                                                "t11-super-cycle-three",
                                                "(trait (A x) :super (B x) (fa ((v x)) -> i64))\n       (trait (B x) :super (C x) (fb ((v x)) -> i64))\n       (trait (C x) :super (A x) (fc ((v x)) -> i64))\n       1",
                                                "Trait error: supertrait cycle: a -> b -> c -> a",
                                                xae_make_env()
                                            )) of
                                                true ->
                                                    case al_truthy(xae_assert_err_msg(
                                                        "t11-super-cycle-self",
                                                        "(trait (A x) :super (A x) (fa ((v x)) -> i64)) 1",
                                                        "Trait error: supertrait cycle: a -> a",
                                                        xae_make_env()
                                                    )) of
                                                        true ->
                                                            case al_truthy(xae_assert_err_msg(
                                                                "t11-super-cycle-behind-chain",
                                                                "(trait (Top x) :super (A x) (ft ((v x)) -> i64))\n       (trait (A x) :super (B x) (fa ((v x)) -> i64))\n       (trait (B x) :super (A x) (fb ((v x)) -> i64))\n       1",
                                                                "Trait error: supertrait cycle: a -> b -> a",
                                                                xae_make_env()
                                                            )) of
                                                                true ->
                                                                    case al_truthy(xae_assert_err_msg(
                                                                        "t11-super-impl-required",
                                                                        "(struct Pt (x i64))\n       (trait (Eq a) (eqv ((x a) (y a)) -> bool))\n       (trait (Ord a) :super (Eq a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord Pt) (def cmp ((x Pt) (y Pt)) -> i64 0))\n       1",
                                                                        "Impl error: impl of trait ord for pt requires an impl of supertrait eq for pt",
                                                                        xae_make_env()
                                                                    )) of
                                                                        true ->
                                                                            case al_truthy(xae_assert_run(
                                                                                "t11-super-impl-satisfied-by-wider-numeric-impl",
                                                                                "(trait (Eq a) (eqv ((x a) (y a)) -> bool))\n       (trait (Ord a) :super (Eq a) (cmp ((x a) (y a)) -> i64))\n       (impl (Eq num) (def eqv ((x num) (y num)) -> bool (= x y)))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (if (< x y) -1 1)))\n       (list (cmp 1 2) (eqv 2 2))",
                                                                                [-1, true],
                                                                                xae_make_env()
                                                                            )) of
                                                                                true ->
                                                                                    case al_truthy(xae_assert_err_msg(
                                                                                        "t11-super-wrong-type-parameter",
                                                                                        "(trait (Eq a) (eqv ((x a) (y a)) -> bool))\n       (trait (Ord a) :super (Eq b) (cmp ((x a) (y a)) -> i64))\n       1",
                                                                                        "Trait error: supertrait eq of trait ord must be applied to type parameter a",
                                                                                        xae_make_env()
                                                                                    )) of
                                                                                        true ->
                                                                                            case al_truthy(xae_assert_err_msg(
                                                                                                "t11-super-duplicate",
                                                                                                "(trait (Eq a) (eqv ((x a) (y a)) -> bool))\n       (trait (Ord a) :super ((Eq a) (Eq a)) (cmp ((x a) (y a)) -> i64))\n       1",
                                                                                                "Trait error: duplicate supertrait eq in trait ord",
                                                                                                xae_make_env()
                                                                                            )) of
                                                                                                true ->
                                                                                                    xae_assert_run(
                                                                                                        "t11-super-only-marker-trait",
                                                                                                        "(trait (Eq a) (eqv ((x a) (y a)) -> bool))\n       (trait (Show a) (shw ((x a)) -> str))\n       (trait (Both a) :super ((Eq a) (Show a)))\n       (impl (Eq i64) (def eqv ((x i64) (y i64)) -> bool (= x y)))\n       (impl (Show i64) (def shw ((x i64)) -> str (str x)))\n       (impl (Both i64))\n       (def (f (a Both)) ((x a)) -> str (if (eqv x x) (shw x) \"?\"))\n       (f 9)",
                                                                                                        "9",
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
    end.

%% Suite 17 part 6: default methods (inherited, overridden, calling own and supertrait methods, and their checks).
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_t11_dflt() ->
    case al_truthy(xae_assert_run(
        "t11-default-inherited-and-overridden",
        "(trait (Eq a)\n         (eqv ((x a) (y a)) -> bool)\n         (def neqv ((x a) (y a)) -> bool (not (eqv x y))))\n       (impl (Eq i64) (def eqv ((x i64) (y i64)) -> bool (= x y)))\n       (impl (Eq str)\n         (def eqv ((x str) (y str)) -> bool (equal x y))\n         (def neqv ((x str) (y str)) -> bool t))\n       (list (neqv 1 1) (neqv 1 2) (neqv \"a\" \"a\") (__xat_impl_eq_i64_neqv 3 4))",
        [nil, true, true, true],
        xae_make_env()
    )) of
        true ->
            case al_truthy(xae_assert_run(
                "t11-default-calls-supertrait-method",
                "(trait (Show a) (shw ((x a)) -> str))\n       (trait (Pretty a) :super (Show a)\n         (def pretty ((x a)) -> str (cat \"<\" (shw x) \">\"))\n         (def twice ((x a)) -> str (cat (pretty x) (pretty x))))\n       (impl (Show i64) (def shw ((x i64)) -> str (str x)))\n       (impl (Pretty i64))\n       (impl (Show sym) (def shw ((x sym)) -> str (str x)))\n       (impl (Pretty sym) (def pretty ((x sym)) -> str \"S\"))\n       (list (pretty 5) (twice 6) (twice 'q))",
                ["<5>", "<6><6>", "SS"],
                xae_make_env()
            )) of
                true ->
                    case al_truthy(xae_assert_run(
                        "t11-default-in-constrained-generic",
                        "(trait (Eq a) (eqv ((x a) (y a)) -> bool) (def neqv ((x a) (y a)) -> bool (not (eqv x y))))\n       (impl (Eq i64) (def eqv ((x i64) (y i64)) -> bool (= x y)))\n       (def (diff (a Eq)) ((x a) (y a)) -> bool (neqv x y))\n       (list (diff 1 2) (diff 3 3))",
                        [true, nil],
                        xae_make_env()
                    )) of
                        true ->
                            case al_truthy(xae_assert_err_msg(
                                "t11-default-unrelated-trait-call-rejected",
                                "(trait (Hash a) (hsh ((x a)) -> i64))\n       (trait (Eq a) (eqv ((x a) (y a)) -> bool) (def h2 ((x a)) -> i64 (hsh x)))\n       1",
                                "Type error: type parameter a lacks required trait constraint hash",
                                xae_make_env()
                            )) of
                                true ->
                                    case al_truthy(xae_assert_err_msg(
                                        "t11-default-needs-body",
                                        "(trait (Eq a) (eqv ((x a) (y a)) -> bool) (def neqv ((x a) (y a)) -> bool)) 1",
                                        "Trait error: default method neqv of trait eq has no body",
                                        xae_make_env()
                                    )) of
                                        true ->
                                            case al_truthy(xae_assert_err_msg(
                                                "t11-default-needs-return-type",
                                                "(trait (Eq a) (def neqv ((x a) (y a)) t)) 1",
                                                "Trait error: method neqv of trait eq must declare a return type",
                                                xae_make_env()
                                            )) of
                                                true ->
                                                    case al_truthy(xae_assert_err_msg(
                                                        "t11-default-needs-self-param",
                                                        "(trait (Eq a) (def neqv ((x i64)) -> bool t)) 1",
                                                        "Trait error: method neqv of trait eq must take a parameter of type a",
                                                        xae_make_env()
                                                    )) of
                                                        true ->
                                                            case al_truthy(xae_assert_err_msg(
                                                                "t11-default-duplicate-name",
                                                                "(trait (Eq a) (eqv ((x a) (y a)) -> bool) (def eqv ((x a) (y a)) -> bool t)) 1",
                                                                "Trait error: duplicate method eqv in trait eq",
                                                                xae_make_env()
                                                            )) of
                                                                true ->
                                                                    case al_truthy(xae_assert_err_msg(
                                                                        "t11-default-return-guard",
                                                                        "(trait (Show a) (def shw ((x a)) -> str 5))\n       (impl (Show i64))\n       (shw 1)",
                                                                        "Runtime type error",
                                                                        xae_make_env()
                                                                    )) of
                                                                        true ->
                                                                            case al_truthy(xae_assert_err_msg(
                                                                                "t11-non-default-still-required",
                                                                                "(trait (Eq a) (eqv ((x a) (y a)) -> bool) (def neqv ((x a) (y a)) -> bool (not (eqv x y))))\n       (impl (Eq i64) (def neqv ((x i64) (y i64)) -> bool t))\n       1",
                                                                                "Impl error: impl of trait eq for i64 is missing method eqv",
                                                                                xae_make_env()
                                                                            )) of
                                                                                true ->
                                                                                    case al_truthy(xae_assert_err_msg(
                                                                                        "t11-empty-impl-needs-all-defaults",
                                                                                        "(trait (Eq a) (eqv ((x a) (y a)) -> bool) (def neqv ((x a) (y a)) -> bool t))\n       (impl (Eq i64))\n       1",
                                                                                        "Impl error: impl of trait eq for i64 defines no methods",
                                                                                        xae_make_env()
                                                                                    )) of
                                                                                        true ->
                                                                                            xae_assert_run(
                                                                                                "t11-default-in-module-trait",
                                                                                                "(module Cmp\n         (export Eq eqv neqv)\n         (trait (Eq a) (eqv ((x a) (y a)) -> bool) (def neqv ((x a) (y a)) -> bool (not (eqv x y)))))\n       (import Cmp)\n       (impl (Cmp/Eq i64) (def eqv ((x i64) (y i64)) -> bool (= x y)))\n       (list (Cmp/neqv 1 2) (Cmp/eqv 1 1))",
                                                                                                [true, true],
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
    end.

%% Suite 17 part 7: parameterized impls (recursive element dispatch, element constraints, empty containers,
%% coherence and target validation), run as two halves in sequence.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_t11_par() ->
    case al_truthy(xae_test_t11_par_dispatch()) of
        true ->
            xae_test_t11_par_coherence();
        false -> nil
    end.

%% First half of suite 17 part 7: recursive element dispatch over lists, pairs, vectors, generic structs and
%% ADTs, plus the missing-element-impl constraint errors each of those shapes reports.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_t11_par_dispatch() ->
    case al_truthy(xae_assert_run(
        "t11-par-list-recursive-dispatch",
        "(struct Pt (x i64))\n       (trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord Pt) (def cmp ((p Pt) (q Pt)) -> i64 (if (< (pt-x p) (pt-x q)) -1 (if (= (pt-x p) (pt-x q)) 0 1))))\n       (impl ((a Ord)) (Ord (list a))\n         (def cmp ((xs (list a)) (ys (list a))) -> i64\n           (cond\n             ((null xs) (if (null ys) 0 -1))\n             ((null ys) 1)\n             (t (let ((c (cmp (car xs) (car ys)))) (if (= c 0) (cmp (cdr xs) (cdr ys)) c))))))\n       (list (cmp (list (make-pt 1) (make-pt 2)) (list (make-pt 1) (make-pt 3)))\n             (cmp (list (make-pt 4)) (list (make-pt 4)))\n             (cmp (list (list (make-pt 2))) (list (list (make-pt 1))))\n             (cmp nil nil)\n             (cmp nil (list (make-pt 1))))",
        [-1, 0, 1, 0, -1],
        xae_make_env()
    )) of
        true ->
            case al_truthy(xae_assert_err_msg(
                "t11-par-list-missing-element-impl",
                "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 0))\n       (impl ((a Ord)) (Ord (list a)) (def cmp ((xs (list a)) (ys (list a))) -> i64 0))\n       (cmp (list \"s\") (list \"t\"))",
                "Type error: type str does not implement trait ord (required by type parameter a of impl ord for list)",
                xae_make_env()
            )) of
                true ->
                    case al_truthy(xae_assert_err_msg(
                        "t11-par-list-missing-impl-in-second-arg",
                        "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 0))\n       (impl ((a Ord)) (Ord (list a)) (def cmp ((xs (list a)) (ys (list a))) -> i64 0))\n       (cmp (list 1) (list 'k))",
                        "Type error: type sym does not implement trait ord (required by type parameter a of impl ord for list)",
                        xae_make_env()
                    )) of
                        true ->
                            case al_truthy(xae_assert_run(
                                "t11-par-empty-list-vacuous",
                                "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl ((a Ord)) (Ord (list a)) (def cmp ((xs (list a)) (ys (list a))) -> i64 (len xs)))\n       (cmp nil nil)",
                                0,
                                xae_make_env()
                            )) of
                                true ->
                                    case al_truthy(xae_assert_run(
                                        "t11-par-pair-and-vec",
                                        "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (if (< x y) -1 (if (= x y) 0 1))))\n       (impl (Ord str) (def cmp ((x str) (y str)) -> i64 (if (equal x y) 0 1)))\n       (impl ((a Ord) (b Ord)) (Ord (pair a b))\n         (def cmp ((p (pair a b)) (q (pair a b))) -> i64\n           (let ((c (cmp (car p) (car q)))) (if (= c 0) (cmp (cdr p) (cdr q)) c))))\n       (impl ((a Ord)) (Ord (vec a))\n         (def cmp ((v (vec a)) (w (vec a))) -> i64 (if (= (len v) 0) 0 (cmp (at v 0) (at w 0)))))\n       (list (cmp (cons 1 \"x\") (cons 1 \"x\")) (cmp (cons 1 2) (cons 1 3)) (cmp (vec 5) (vec 4)) (cmp (vec) (vec)))",
                                        [0, -1, 1, 0],
                                        xae_make_env()
                                    )) of
                                        true ->
                                            case al_truthy(xae_assert_run(
                                                "t11-par-list-vs-pair-vs-bool",
                                                "(trait (Kind a) (kind ((x a)) -> str))\n       (impl (Kind bool) (def kind ((x bool)) -> str \"bool\"))\n       (impl ((a Kind)) (Kind (list a)) (def kind ((x (list a))) -> str \"list\"))\n       (impl ((a Kind) (b Kind)) (Kind (pair a b)) (def kind ((x (pair a b))) -> str \"pair\"))\n       (list (kind nil) (kind t) (kind (list t nil)) (kind (cons t t)) (kind (cons t (cons t t))))",
                                                ["bool", "bool", "list", "pair", "list"],
                                                xae_make_env()
                                            )) of
                                                true ->
                                                    case al_truthy(xae_assert_err_msg(
                                                        "t11-par-pair-missing-second-impl",
                                                        "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 0))\n       (impl ((a Ord) (b Ord)) (Ord (pair a b)) (def cmp ((p (pair a b)) (q (pair a b))) -> i64 0))\n       (cmp (cons 1 'k) (cons 1 'k))",
                                                        "Type error: type sym does not implement trait ord (required by type parameter b of impl ord for pair)",
                                                        xae_make_env()
                                                    )) of
                                                        true ->
                                                            case al_truthy(xae_assert_run(
                                                                "t11-par-generic-struct-and-adt",
                                                                "(struct (Box a) (v a))\n       (data (Opt a) (Some (v a)) (None))\n       (trait (Show a) (shw ((x a)) -> str))\n       (impl (Show i64) (def shw ((x i64)) -> str (str x)))\n       (impl ((a Show)) (Show (Box a)) (def shw ((b (Box a))) -> str (cat \"[\" (shw (box-v b)) \"]\")))\n       (impl ((a Show)) (Show (Opt a))\n         (def shw ((o (Opt a))) -> str (if (some-p o) (cat \"Some \" (shw (some-v o))) \"None\")))\n       (list (shw (make-box (make-box 7))) (shw (Some (make-box 2))) (shw (None)) (__xat_impl_show_box_shw (make-box 1)))",
                                                                ["[[7]]", "Some [2]", "None", "[1]"],
                                                                xae_make_env()
                                                            )) of
                                                                true ->
                                                                    case al_truthy(xae_assert_err_msg(
                                                                        "t11-par-generic-struct-missing-impl",
                                                                        "(struct (Box a) (v a))\n       (trait (Show a) (shw ((x a)) -> str))\n       (impl ((a Show)) (Show (Box a)) (def shw ((b (Box a))) -> str \"box\"))\n       (shw (make-box \"s\"))",
                                                                        "Type error: type str does not implement trait show (required by type parameter a of impl show for box)",
                                                                        xae_make_env()
                                                                    )) of
                                                                        true ->
                                                                            xae_assert_err_msg(
                                                                                "t11-par-adt-missing-impl",
                                                                                "(data (Opt a) (Some (v a)) (None))\n       (trait (Show a) (shw ((x a)) -> str))\n       (impl ((a Show)) (Show (Opt a)) (def shw ((o (Opt a))) -> str \"o\"))\n       (list (shw (None)) (shw (Some 1.5)))",
                                                                                "Type error: type f64 does not implement trait show (required by type parameter a of impl show for opt)",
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

%% Second half of suite 17 part 7: impl coherence (duplicate and overlapping impls), target-type validation,
%% constraint and type-parameter well-formedness, supertrait requirements, trait defaults and module impls.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_t11_par_coherence() ->
    case al_truthy(xae_assert_err_msg(
        "t11-par-overlap-rejected",
        "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl ((a Ord)) (Ord (list a)) (def cmp ((xs (list a)) (ys (list a))) -> i64 0))\n       (impl ((b Ord)) (Ord (list b)) (def cmp ((xs (list b)) (ys (list b))) -> i64 1))\n       1",
        "Impl error: duplicate impl of trait ord for list",
        xae_make_env()
    )) of
        true ->
            case al_truthy(xae_assert_err_msg(
                "t11-par-overlaps-plain-generic-impl",
                "(struct (Box a) (v a))\n       (trait (Show a) (shw ((x a)) -> str))\n       (impl ((a Show)) (Show (Box a)) (def shw ((b (Box a))) -> str \"par\"))\n       (impl (Show Box) (def shw ((b Box)) -> str \"plain\"))\n       1",
                "Impl error: duplicate impl of trait show for box",
                xae_make_env()
            )) of
                true ->
                    case al_truthy(xae_assert_err_msg(
                        "t11-par-target-arity",
                        "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl ((a Ord)) (Ord (pair a)) (def cmp ((p (pair a)) (q (pair a))) -> i64 0))\n       1",
                        "Impl error: target type (pair a) of impl ord expects 2 type arguments",
                        xae_make_env()
                    )) of
                        true ->
                            case al_truthy(xae_assert_err_msg(
                                "t11-par-target-arg-not-a-parameter",
                                "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl ((a Ord)) (Ord (list i64)) (def cmp ((p (list i64)) (q (list i64))) -> i64 0))\n       1",
                                "Impl error: type argument i64 of the target of impl ord for list must be a distinct type parameter of the impl",
                                xae_make_env()
                            )) of
                                true ->
                                    case al_truthy(xae_assert_err_msg(
                                        "t11-par-unknown-constraint-trait",
                                        "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl ((a Nope)) (Ord (list a)) (def cmp ((p (list a)) (q (list a))) -> i64 0))\n       1",
                                        "Impl error: unknown trait nope in constraint on type parameter a of impl ord for list",
                                        xae_make_env()
                                    )) of
                                        true ->
                                            case al_truthy(xae_assert_err_msg(
                                                "t11-par-unknown-constructor",
                                                "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl ((a Ord)) (Ord (Nope a)) (def cmp ((p (Nope a)) (q (Nope a))) -> i64 0))\n       1",
                                                "Impl error: invalid target type (nope a) for trait ord",
                                                xae_make_env()
                                            )) of
                                                true ->
                                                    case al_truthy(xae_assert_err_msg(
                                                        "t11-par-unused-type-parameter",
                                                        "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n       (impl ((a Ord) (b Ord)) (Ord (list a)) (def cmp ((p (list a)) (q (list a))) -> i64 0))\n       1",
                                                        "Impl error: type parameter b of impl ord for list does not appear in its target type",
                                                        xae_make_env()
                                                    )) of
                                                        true ->
                                                            case al_truthy(xae_assert_err_msg(
                                                                "t11-par-super-impl-required",
                                                                "(trait (Eq a) (eqv ((x a) (y a)) -> bool))\n       (trait (Ord a) :super (Eq a) (cmp ((x a) (y a)) -> i64))\n       (impl ((a Ord)) (Ord (list a)) (def cmp ((p (list a)) (q (list a))) -> i64 0))\n       1",
                                                                "Impl error: impl of trait ord for list requires an impl of supertrait eq for list",
                                                                xae_make_env()
                                                            )) of
                                                                true ->
                                                                    case al_truthy(xae_assert_run(
                                                                        "t11-par-generic-and-defaults",
                                                                        "(trait (Show a) (shw ((x a)) -> str) (def shw2 ((x a)) -> str (cat (shw x) (shw x))))\n       (impl (Show i64) (def shw ((x i64)) -> str (str x)))\n       (impl ((a Show)) (Show (list a))\n         (def shw ((xs (list a))) -> str (if (null xs) \"\" (cat (shw (car xs)) \",\" (shw (cdr xs))))))\n       (def (both (a Show)) ((x a)) -> str (shw2 x))\n       (list (shw (list 1 2)) (both (list 3)) (both 4) (__xat_impl_show_list_shw2 (list 5)))",
                                                                        ["1,2,", "3,3,", "44", "5,5,"],
                                                                        xae_make_env()
                                                                    )) of
                                                                        true ->
                                                                            case al_truthy(xae_assert_err_msg(
                                                                                "t11-par-generic-arg-constraint",
                                                                                "(trait (Show a) (shw ((x a)) -> str))\n       (impl (Show i64) (def shw ((x i64)) -> str (str x)))\n       (impl ((a Show)) (Show (list a)) (def shw ((xs (list a))) -> str \"l\"))\n       (def (f (a Show)) ((x a)) -> str (shw x))\n       (def g ((v any)) (f v))\n       (g (list \"s\" 1))",
                                                                                "Type error: type str does not implement trait show (required by type parameter a of impl show for list)",
                                                                                xae_make_env()
                                                                            )) of
                                                                                true ->
                                                                                    xae_assert_run(
                                                                                        "t11-par-impl-in-module",
                                                                                        "(module Sh\n         (export Show shw)\n         (trait (Show a) (shw ((x a)) -> str))\n         (impl (Show i64) (def shw ((x i64)) -> str (str x)))\n         (impl ((a Show)) (Show (list a))\n           (def shw ((xs (list a))) -> str (if (null xs) \".\" (cat (shw (car xs)) (shw (cdr xs)))))))\n       (import Sh)\n       (Sh/shw (list 1 2))",
                                                                                        "12.",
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

%% Suite 17 part 8: regression cases for the Wave-T11 adversarial review (reserved type names, effect-parameter
%% variance, order-independent supertrait audit and dispatch, element-constraint shapes and cost, impl type
%% scopes), run as two halves in sequence.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_t11_review() ->
    case al_truthy(xae_test_t11_review_names_eff()) of
        true ->
            xae_test_t11_review_constraints();
        false -> nil
    end.

%% First half of suite 17 part 8: user declarations shadowing the `num`/`number` builtins, rejected type
%% parameter names, effect-parameter variance, and the order-independent supertrait audit and dispatch.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_t11_review_names_eff() ->
    case al_truthy(xae_assert_run(
        "t11-h1-struct-num-shadows-builtin",
        "(struct Num (a i64)) (def f ((x Num)) -> i64 (num-a x)) (f (make-num 5))",
        5,
        xae_make_env()
    )) of
        true ->
            case al_truthy(xae_assert_run(
                "t11-h1-data-number-shadows-builtin",
                "(data Number (Lit (v i64))) (def f ((x Number)) -> i64 (match x ((Lit v) v))) (f (Lit 7))",
                7,
                xae_make_env()
            )) of
                true ->
                    case al_truthy(xae_assert_run(
                        "t11-h1-generic-struct-num-shadows-builtin",
                        "(struct (Num a) (v a)) (def f ((x (Num i64))) -> i64 (num-v x)) (f (make-num 4))",
                        4,
                        xae_make_env()
                    )) of
                        true ->
                            case al_truthy(xae_assert_run(
                                "t11-h1-trait-num-shadows-builtin",
                                "(trait (Num a) (f ((x a)) -> i64)) (impl (Num i64) (def f ((x i64)) -> i64 x)) (f 3)",
                                3,
                                xae_make_env()
                            )) of
                                true ->
                                    case al_truthy(xae_assert_run(
                                        "t11-h1-undeclared-num-stays-builtin",
                                        "(def g ((x num)) -> num x) (list (g 1) (g 2.5))",
                                        [1, 2.5],
                                        xae_make_env()
                                    )) of
                                        true ->
                                            case al_truthy(xae_assert_err_msg(
                                                "t11-h3-trait-tyvar-num-rejected",
                                                "(trait (Ord num) (f ((x num)) -> i64)) 1",
                                                "Trait error: invalid type parameter num in trait ord",
                                                xae_make_env()
                                            )) of
                                                true ->
                                                    case al_truthy(xae_assert_err_msg(
                                                        "t11-h3-trait-tyvar-number-rejected",
                                                        "(trait (Ord number) (f ((x number)) -> i64)) 1",
                                                        "Trait error: invalid type parameter number in trait ord",
                                                        xae_make_env()
                                                    )) of
                                                        true ->
                                                            case al_truthy(xae_assert_err_msg(
                                                                "t11-h3-generic-tparam-num-rejected",
                                                                "(def (pick (num Show)) ((x num)) -> i64 1) 1",
                                                                "Type error: invalid type parameter num in pick",
                                                                xae_make_env()
                                                            )) of
                                                                true ->
                                                                    case al_truthy(xae_assert_err_msg(
                                                                        "t11-h3-param-impl-tparam-num-rejected",
                                                                        "(trait (Show a) (shw ((x a)) -> str))\n       (impl ((num Show)) (Show (list num)) (def shw ((x (list num))) -> str \"k\")) 1",
                                                                        "Type error: invalid type parameter num in impl show",
                                                                        xae_make_env()
                                                                    )) of
                                                                        true ->
                                                                            case al_truthy(xae_assert_run(
                                                                                "t11-h1-module-struct-num-kept",
                                                                                "(module M (export Num make-num num-val mk) (struct Num (val i64)) (def mk ((x i64)) -> Num (make-num x)))\n       (import M)\n       (M/num-val (M/mk 3))",
                                                                                3,
                                                                                xae_make_env()
                                                                            )) of
                                                                                true ->
                                                                                    case al_truthy(xae_assert_run("t11-h1-older-shadowing-unchanged", "(struct int (val i64)) 7", 7, xae_make_env())) of
                                                                                        true ->
                                                                                            case al_truthy(xae_assert_run(
                                                                                                "t11-h2-positive-only-widening-accepted",
                                                                                                "(struct (Src !e) (h (fn (i64) i64 !e)) (k (list (fn () i64 !e))))\n       (trait (Mk a) (mk ((x a)) -> (Src !io)))\n       (impl (Mk i64) (def mk ((x i64)) -> (Src !pure) (make-src (lambda ((n i64)) -> i64 (+ n x)) nil)))\n       (funcall (src-h (mk 1)) 2)",
                                                                                                3,
                                                                                                xae_make_env()
                                                                                            )) of
                                                                                                true ->
                                                                                                    case al_truthy(xae_assert_err_msg(
                                                                                                        "t11-h2-negative-occurrence-widening-rejected",
                                                                                                        "(struct (Sink !e) (h (fn ((fn (i64) i64 !e)) i64)))\n       (trait (Mk a) (mk ((x a)) -> (Sink !io)))\n       (impl (Mk i64) (def mk ((x i64)) -> (Sink !pure) (make-sink (lambda ((cb (fn (i64) i64))) -> i64 (funcall cb x)))))\n       1",
                                                                                                        "Impl error: method mk of trait mk for i64 must return (sink !io), got (sink !pure)",
                                                                                                        xae_make_env()
                                                                                                    )) of
                                                                                                        true ->
                                                                                                            case al_truthy(xae_assert_err_msg(
                                                                                                                "t11-h2-review-leak-program-rejected",
                                                                                                                "(struct (Sink !e) (h (fn ((fn (i64) i64 !e)) i64)))\n       (trait (Mk a) (mk ((x a)) -> (Sink !io)))\n       (impl (Mk i64) (def mk ((x i64)) -> (Sink !pure) (make-sink (lambda ((cb (fn (i64) i64))) -> i64 (funcall cb x)))))\n       (def run-pure ((s (Sink !io))) -> i64 !io\n         (funcall (sink-h s) (lambda ((n i64)) -> i64 (progn (print \"LEAKED-IO\") n))))\n       (run-pure (mk 1))",
                                                                                                                "Impl error: method mk of trait mk for i64 must return (sink !io), got (sink !pure)",
                                                                                                                xae_make_env()
                                                                                                            )) of
                                                                                                                true ->
                                                                                                                    case al_truthy(xae_assert_err_msg(
                                                                                                                        "t11-h2-mutable-container-invariant",
                                                                                                                        "(struct (Bag !e) (v (vec (fn () i64 !e))))\n       (trait (Mk a) (mk ((x a)) -> (Bag !io)))\n       (impl (Mk i64) (def mk ((x i64)) -> (Bag !pure) (make-bag (vec))))\n       1",
                                                                                                                        "Impl error: method mk of trait mk for i64 must return (bag !io), got (bag !pure)",
                                                                                                                        xae_make_env()
                                                                                                                    )) of
                                                                                                                        true ->
                                                                                                                            case al_truthy(xae_assert_err_msg(
                                                                                                                                "t11-h2-negative-via-nested-type-invariant",
                                                                                                                                "(struct (Sink !e) (h (fn ((fn (i64) i64 !e)) i64)))\n       (data (Wrap !e) (W (s (Sink !e))))\n       (trait (Mk a) (mk ((x a)) -> (Wrap !io)))\n       (impl (Mk i64) (def mk ((x i64)) -> (Wrap !pure) (W (make-sink (lambda ((cb (fn (i64) i64))) -> i64 1)))))\n       1",
                                                                                                                                "Impl error: method mk of trait mk for i64 must return (wrap !io), got (wrap !pure)",
                                                                                                                                xae_make_env()
                                                                                                                            )) of
                                                                                                                                true ->
                                                                                                                                    case al_truthy(xae_assert_run(
                                                                                                                                        "t11-h2-exact-match-under-invariance-accepted",
                                                                                                                                        "(struct (Sink !e) (h (fn ((fn (i64) i64 !e)) i64)))\n       (trait (Mk a) (mk ((x a)) -> (Sink (!io !fs))))\n       (impl (Mk i64) (def mk ((x i64)) -> (Sink (!fs !io)) (make-sink (lambda ((cb (fn (i64) i64 (!fs !io)))) -> i64 x))))\n       (sink-p (mk 1))",
                                                                                                                                        true,
                                                                                                                                        xae_make_env()
                                                                                                                                    )) of
                                                                                                                                        true ->
                                                                                                                                            case al_truthy(xae_assert_run(
                                                                                                                                                "t11-m1-subtrait-impl-before-supertrait-impl",
                                                                                                                                                "(trait (B a) :super (A a) (fb ((x a)) -> i64))\n       (trait (A a) (fa ((x a)) -> i64))\n       (impl (B i64) (def fb ((x i64)) -> i64 2))\n       (impl (A i64) (def fa ((x i64)) -> i64 1))\n       (def (g (q B)) ((x q)) -> i64 (+ (fa x) (fb x)))\n       (g 1)",
                                                                                                                                                3,
                                                                                                                                                xae_make_env()
                                                                                                                                            )) of
                                                                                                                                                true ->
                                                                                                                                                    case al_truthy(xae_assert_run(
                                                                                                                                                        "t11-m1-supertrait-impl-first",
                                                                                                                                                        "(trait (B a) :super (A a) (fb ((x a)) -> i64))\n       (trait (A a) (fa ((x a)) -> i64))\n       (impl (A i64) (def fa ((x i64)) -> i64 1))\n       (impl (B i64) (def fb ((x i64)) -> i64 2))\n       (def (g (q B)) ((x q)) -> i64 (+ (fa x) (fb x)))\n       (g 1)",
                                                                                                                                                        3,
                                                                                                                                                        xae_make_env()
                                                                                                                                                    )) of
                                                                                                                                                        true ->
                                                                                                                                                            case al_truthy(xae_assert_run(
                                                                                                                                                                "t11-m2-bigint-and-fixnum-either-order",
                                                                                                                                                                "(trait (Ord a) (cmp ((x a) (y a)) -> str))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> str \"i64\"))\n       (impl (Ord int) (def cmp ((x int) (y int)) -> str \"int\"))\n       (def id (x) x)\n       (let ((big (* 1000000000000 1000000000000 1000)))\n         (list (cmp (id big) (id 1)) (cmp (id 1) (id big)) (cmp (id 1) (id 2))))",
                                                                                                                                                                ["int", "int", "i64"],
                                                                                                                                                                xae_make_env()
                                                                                                                                                            )) of
                                                                                                                                                                true ->
                                                                                                                                                                    case al_truthy(xae_assert_run(
                                                                                                                                                                        "t11-m2-f64-and-fixnum-either-order",
                                                                                                                                                                        "(trait (Ord a) (cmp ((x a) (y a)) -> str))\n       (impl (Ord num) (def cmp ((x num) (y num)) -> str \"num\"))\n       (impl (Ord f64) (def cmp ((x f64) (y f64)) -> str \"f64\"))\n       (def id (x) x)\n       (list (cmp (id 1) (id 2.5)) (cmp (id 2.5) (id 1)) (cmp (id 1.5) (id 2.5)))",
                                                                                                                                                                        ["num", "num", "f64"],
                                                                                                                                                                        xae_make_env()
                                                                                                                                                                    )) of
                                                                                                                                                                        true ->
                                                                                                                                                                            case al_truthy(xae_assert_run(
                                                                                                                                                                                "t11-m2-generic-binding-dispatches-on-join",
                                                                                                                                                                                "(trait (Ord a) (cmp ((x a) (y a)) -> str))\n       (impl (Ord int) (def cmp ((x int) (y int)) -> str \"int\"))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> str \"i64\"))\n       (def (g (a Ord)) ((x a) (y a)) -> str (cmp x y))\n       (let ((big (* 1000000000000 1000000000000 1000)))\n         (list (g 1 big) (g big 1) (g 1 2)))",
                                                                                                                                                                                ["int", "int", "i64"],
                                                                                                                                                                                xae_make_env()
                                                                                                                                                                            )) of
                                                                                                                                                                                true ->
                                                                                                                                                                                    xae_assert_err_msg(
                                                                                                                                                                                        "t11-m2-non-joining-args-still-rejected",
                                                                                                                                                                                        "(trait (Ord a) (cmp ((x a) (y a)) -> str))\n       (impl (Ord i64) (def cmp ((x i64) (y i64)) -> str \"i64\"))\n       (impl (Ord str) (def cmp ((x str) (y str)) -> str \"str\"))\n       (def id (x) x)\n       (cmp (id \"s\") (id 1))",
                                                                                                                                                                                        "Type error: argument 2 of trait method cmp expects str but got i64",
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

%% Second half of suite 17 part 8: the element constraint carried by every container-shaped field, supertrait
%% impl constraints, lambdas typed with a trait or impl type parameter, dispatch cost, and signature errors.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_t11_review_constraints() ->
    case al_truthy(xae_assert_err_msg(
        "t11-m3-review-box-all-shapes",
        "(trait (Ord a) (cmp ((x a)) -> str))\n       (impl (Ord i64) (def cmp ((x i64)) -> str \"i64\"))\n       (struct (Box u) (v (vec u)) (m (map str u)) (o (? u)) (f (fn (u) u)) (p (pair u u)))\n       (impl ((e Ord)) (Ord (Box e)) (def cmp ((x (Box e))) -> str \"box\"))\n       (cmp (make-box (vec \"s\") (put (map) \"k\" \"s\") \"s\" (lambda (q) q) (cons \"a\" \"b\")))",
        "Type error: type str does not implement trait ord (required by type parameter e of impl ord for box)",
        xae_make_env()
    )) of
        true ->
            case al_truthy(xae_assert_run(
                "t11-m3-shapes-accepted-when-valid",
                "(trait (Ord a) (cmp ((x a)) -> str))\n       (impl (Ord i64) (def cmp ((x i64)) -> str \"i64\"))\n       (struct (Box u) (v (vec u)) (m (map str u)) (o (? u)) (f (fn (u) u)) (p (pair u u)) (q (pvec u))\n         (t (tuple u str)) (n (list (list u))))\n       (impl ((e Ord)) (Ord (Box e)) (def cmp ((x (Box e))) -> str \"box\"))\n       (list (cmp (make-box (vec 1) (put (map) \"k\" 2) nil (lambda (q) \"s\") (cons 3 4) (pvec-push (pvec-empty) 5)\n                            (vec 6 \"x\") (list (list 7))))\n             (cmp (make-box (vec) (map) 1 (lambda (q) q) (cons 1 2) (pvec-empty) (vec 1 \"y\") nil)))",
                ["box", "box"],
                xae_make_env()
            )) of
                true ->
                    case al_truthy(xae_assert_err_msg(
                        "t11-m3-vec-field",
                        "(trait (Ord a) (cmp ((x a)) -> str)) (impl (Ord i64) (def cmp ((x i64)) -> str \"i\"))\n       (struct (Box u) (v (vec u))) (impl ((e Ord)) (Ord (Box e)) (def cmp ((x (Box e))) -> str \"b\"))\n       (cmp (make-box (vec 'k)))",
                        "Type error: type sym does not implement trait ord (required by type parameter e of impl ord for box)",
                        xae_make_env()
                    )) of
                        true ->
                            case al_truthy(xae_assert_err_msg(
                                "t11-m3-map-value-field",
                                "(trait (Ord a) (cmp ((x a)) -> str)) (impl (Ord i64) (def cmp ((x i64)) -> str \"i\"))\n       (struct (Box u) (m (map str u))) (impl ((e Ord)) (Ord (Box e)) (def cmp ((x (Box e))) -> str \"b\"))\n       (cmp (make-box (put (map) \"k\" 1.5)))",
                                "Type error: type f64 does not implement trait ord (required by type parameter e of impl ord for box)",
                                xae_make_env()
                            )) of
                                true ->
                                    case al_truthy(xae_assert_err_msg(
                                        "t11-m3-optional-field",
                                        "(trait (Ord a) (cmp ((x a)) -> str)) (impl (Ord i64) (def cmp ((x i64)) -> str \"i\"))\n       (struct (Box u) (o (? u))) (impl ((e Ord)) (Ord (Box e)) (def cmp ((x (Box e))) -> str \"b\"))\n       (cmp (make-box \"s\"))",
                                        "Type error: type str does not implement trait ord (required by type parameter e of impl ord for box)",
                                        xae_make_env()
                                    )) of
                                        true ->
                                            case al_truthy(xae_assert_err_msg(
                                                "t11-m3-pair-cdr-field",
                                                "(trait (Ord a) (cmp ((x a)) -> str)) (impl (Ord i64) (def cmp ((x i64)) -> str \"i\"))\n       (struct (Box u) (p (pair i64 u))) (impl ((e Ord)) (Ord (Box e)) (def cmp ((x (Box e))) -> str \"b\"))\n       (cmp (make-box (cons \"not-checked\" 'k)))",
                                                "Type error: type sym does not implement trait ord (required by type parameter e of impl ord for box)",
                                                xae_make_env()
                                            )) of
                                                true ->
                                                    case al_truthy(xae_assert_err_msg(
                                                        "t11-m3-nested-list-field",
                                                        "(trait (Ord a) (cmp ((x a)) -> str)) (impl (Ord i64) (def cmp ((x i64)) -> str \"i\"))\n       (data (Tree u) (Node (kids (list (list u)))))\n       (impl ((e Ord)) (Ord (Tree e)) (def cmp ((x (Tree e))) -> str \"t\"))\n       (cmp (Node (list (list \"s\"))))",
                                                        "Type error: type str does not implement trait ord (required by type parameter e of impl ord for tree)",
                                                        xae_make_env()
                                                    )) of
                                                        true ->
                                                            case al_truthy(xae_assert_err_msg(
                                                                "t11-m4-supertrait-impl-constraints",
                                                                "(trait (Show a) (sh ((x a)) -> str))\n       (trait (Eq a) (eqv ((x a) (y a)) -> bool))\n       (trait (Ord a) :super (Eq a) (cmp ((x a)) -> str))\n       (impl (Eq i64) (def eqv ((x i64) (y i64)) -> bool (= x y)))\n       (impl (Ord i64) (def cmp ((x i64)) -> str \"i64\"))\n       (impl ((e Show)) (Eq (list e)) (def eqv ((x (list e)) (y (list e))) -> bool t))\n       (impl ((e Ord)) (Ord (list e)) (def cmp ((x (list e))) -> str \"list\"))\n       (cmp (list 1))",
                                                                "Type error: type i64 does not implement trait show (required by type parameter e of impl eq for list)",
                                                                xae_make_env()
                                                            )) of
                                                                true ->
                                                                    case al_truthy(xae_assert_run(
                                                                        "t11-m4-supertrait-impl-constraints-met",
                                                                        "(trait (Show a) (sh ((x a)) -> str))\n       (trait (Eq a) (eqv ((x a) (y a)) -> bool))\n       (trait (Ord a) :super (Eq a) (cmp ((x a)) -> str))\n       (impl (Show i64) (def sh ((x i64)) -> str (str x)))\n       (impl (Eq i64) (def eqv ((x i64) (y i64)) -> bool (= x y)))\n       (impl (Ord i64) (def cmp ((x i64)) -> str \"i64\"))\n       (impl ((e Show)) (Eq (list e)) (def eqv ((x (list e)) (y (list e))) -> bool t))\n       (impl ((e Ord)) (Ord (list e)) (def cmp ((x (list e))) -> str \"list\"))\n       (def (g (q Ord)) ((x q)) -> str (if (eqv x x) (cmp x) \"ne\"))\n       (list (cmp (list 1)) (g (list 1)))",
                                                                        ["list", "list"],
                                                                        xae_make_env()
                                                                    )) of
                                                                        true ->
                                                                            case al_truthy(xae_assert_run(
                                                                                "t11-m5-default-body-lambda-typed-with-trait-param",
                                                                                "(trait (A a) (def fd ((x a)) -> i64 (let ((f (lambda ((y a)) -> i64 1))) (funcall f x))))\n       (impl (A str))\n       (fd \"s\")",
                                                                                1,
                                                                                xae_make_env()
                                                                            )) of
                                                                                true ->
                                                                                    case al_truthy(xae_assert_run(
                                                                                        "t11-m5-par-impl-body-lambda-typed-with-impl-param",
                                                                                        "(trait (Ord a) (cmp ((x a)) -> str))\n       (impl (Ord i64) (def cmp ((x i64)) -> str \"i64\"))\n       (impl ((e Ord)) (Ord (list e))\n         (def cmp ((x (list e))) -> str (let ((f (lambda ((y e)) -> str (cmp y)))) (funcall f (car x)))))\n       (cmp (list 1))",
                                                                                        "i64",
                                                                                        xae_make_env()
                                                                                    )) of
                                                                                        true ->
                                                                                            case al_truthy(xae_assert_run(
                                                                                                "t11-m7-50k-element-recursive-traversal",
                                                                                                "(trait (Sum a) (total ((x a) (acc i64)) -> i64))\n       (impl (Sum i64) (def total ((x i64) (acc i64)) -> i64 (+ x acc)))\n       (impl ((a Sum)) (Sum (list a))\n         (def total ((xs (list a)) (acc i64)) -> i64 (if (null xs) acc (total (cdr xs) (total (car xs) acc)))))\n       (def mk ((n i64) (acc (list i64))) -> (list i64) (if (= n 0) acc (mk (- n 1) (cons n acc))))\n       (total (mk 50000 nil) 0)",
                                                                                                1250025000,
                                                                                                xae_make_env()
                                                                                            )) of
                                                                                                true ->
                                                                                                    case al_truthy(xae_assert_err_msg(
                                                                                                        "t11-m7-bad-late-element-rejected-when-reached",
                                                                                                        "(trait (Sum a) (total ((x a) (acc i64)) -> i64))\n       (impl (Sum i64) (def total ((x i64) (acc i64)) -> i64 (+ x acc)))\n       (impl ((a Sum)) (Sum (list a))\n         (def total ((xs (list a)) (acc i64)) -> i64 (if (null xs) acc (total (cdr xs) (total (car xs) acc)))))\n       (total (list 1 2 3 \"s\" 5) 0)",
                                                                                                        "Type error: type str does not implement trait sum (required by type parameter a of impl sum for list)",
                                                                                                        xae_make_env()
                                                                                                    )) of
                                                                                                        true ->
                                                                                                            case al_truthy(xae_assert_err_msg(
                                                                                                                "t11-l1-effect-shaped-bang-type-in-signature",
                                                                                                                "(trait (Tq a) (m ((x a) (v !io)) -> i64)) 1",
                                                                                                                "Trait error: uniqueness annotation ! is not supported in the signature of method m of trait tq",
                                                                                                                xae_make_env()
                                                                                                            )) of
                                                                                                                true ->
                                                                                                                    case al_truthy(xae_assert_err_msg(
                                                                                                                        "t11-l1-bang-return-in-signature",
                                                                                                                        "(trait (Tq a) (m ((x a)) -> !a)) 1",
                                                                                                                        "Trait error: uniqueness annotation ! is not supported in the signature of method m of trait tq",
                                                                                                                        xae_make_env()
                                                                                                                    )) of
                                                                                                                        true ->
                                                                                                                            xae_assert_err_msg(
                                                                                                                                "t11-l5-bodyless-default-with-effect",
                                                                                                                                "(trait (A a) (fa ((x a)) -> i64) (def fd ((x a)) -> i64 !io)) 1",
                                                                                                                                "Trait error: default method fd of trait a has no body",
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
                    end;
                false -> nil
            end;
        false -> nil
    end.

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

