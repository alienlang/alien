% [Alien pure view (erlang) | 4 fns, 0 structs | 4 effectful]
-module(alien_mod).
-export([xae_test_t21a/0]).

%% Part 1: basic, generic, phantom, effect-param, affine, chained, and module-scoped newtypes with erased semantics.
% local
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_t21a_core() ->
    Env = xae_make_env(),
    case al_truthy(xae_assert_run(
        "t21a-basic-erased-values",
        "(newtype UserId i64)\n         (newtype Price f64 amount)\n         (newtype (Id a) i64)\n         (newtype (Tagged a) a)\n         (newtype Scores (vec i64))\n         (let ((u (make-userid 42))\n               (p (make-price 3.5))\n               (id (make-id 7))\n               (tg (make-tagged \"hi\"))\n               (sc (make-scores (vec 10 20))))\n           (list u (vecp u) (equal u 42)\n                 (userid-val u) (userid-with-val u 99) (userid-p u) (userid-p \"bad\")\n                 (price-amount p) (price-with-amount p 1.25) (price-p 2.5) (price-p 1)\n                 (id-val id) (id-p 9) (id-p \"x\")\n                 (tagged-val tg) (tagged-p \"any\") (tagged-p 123) (tagged-p nil)\n                 (at (scores-val sc) 1)))",
        [42, nil, true, 42, 99, true, nil, 3.5, 1.25, true, nil, 7, true, nil, "hi", true, true, true, 20],
        Env
    )) of
        true ->
            case al_truthy(xae_assert_run(
                "t21a-effparam-and-affine",
                "(newtype (Cb !e) (fn (i64) i64 !e))\n         (newtype Buf (!vec i64))\n         (newtype (Ids a) (!vec a))\n         (def- peek ((b &Buf)) -> i64 (vec-ref (buf-val b) 0))\n         (def- fill ((b !Buf)) -> Buf (make-buf (vec-set (buf-val b) 0 9)))\n         (def- id-buf ((b Buf)) -> Buf b)\n         (def- peek-ids ((x (&Ids i64))) -> i64 (vec-ref (ids-val x) 0))\n         (def- keep-ids ((x (!Ids i64))) -> (Ids i64) x)\n         (def run ((c (Cb !pure)) (b !Buf)) -> i64\n           (let (((b2 !Buf) (id-buf b))\n                 ((ids (!Ids i64)) (keep-ids (make-ids (vec 3 4)))))\n             (+ (funcall (cb-val c) 10) (+ (peek b2) (+ (peek (fill b2)) (peek-ids ids))))))\n         (run (make-cb (lambda ((x i64)) -> i64 (+ x 5))) (make-buf (vec 7 8)))",
                34,
                Env
            )) of
                true ->
                    case al_truthy(xae_assert_run(
                        "t21a-module-borrow-unique-newtype",
                        "(module bm\n           (export Buf make-buf buf-val peek)\n           (newtype Buf (!vec i64))\n           (def peek ((b &Buf)) -> i64 (vec-ref (buf-val b) 0)))\n         (import bm :as m)\n         (def- read-m ((b &m/Buf)) -> i64 (m/peek b))\n         (def- pass-m ((b !m/Buf)) -> m/Buf b)\n         (read-m (pass-m (m/make-buf (vec 42 1))))",
                        42,
                        Env
                    )) of
                        true ->
                            case al_truthy(xae_assert_run(
                                "t21a-chain-and-reverse-order",
                                "(newtype Outer Inner)\n         (newtype Inner i64)\n         (def f ((x Outer)) -> i64 (outer-val x))\n         (list (f (make-outer (make-inner 55))) (outer-p 55) (outer-p \"no\"))",
                                [55, true, nil],
                                Env
                            )) of
                                true ->
                                    case al_truthy(xae_assert_run(
                                        "t21a-module-newtype",
                                        "(module acct\n           (export UserId make-userid userid-val userid-with-val userid-p)\n           (newtype UserId i64))\n         (import acct :as a)\n         (def f ((u a/UserId)) -> i64 (a/userid-val (a/userid-with-val u (+ (a/userid-val u) 1))))\n         (list (f (a/make-userid 41)) (a/userid-p 41) (a/userid-p \"x\"))",
                                        [42, true, nil],
                                        Env
                                    )) of
                                        true ->
                                            case al_truthy(xae_assert_run(
                                                "t21a-struct-with-newtype-fields",
                                                "(newtype Meters f64)\n         (struct Pt (x Meters) (y Meters))\n         (let ((p (make-pt (make-meters 1.5) (make-meters 2.5))))\n           (f64+ (meters-val (pt-x p)) (meters-val (pt-y p))))",
                                                4.0,
                                                Env
                                            )) of
                                                true ->
                                                    case al_truthy(xae_assert_run(
                                                        "t21a-macros-import-compat",
                                                        "(import macros)\n         (newtype Score i64)\n         (score-val (make-score 42))",
                                                        42,
                                                        Env
                                                    )) of
                                                        true ->
                                                            case al_truthy(xae_assert_run(
                                                                "t21a-macros-qualified-compat",
                                                                "(import macros :as m)\n         (m/newtype Score i64)\n         (macros/newtype Bonus i64 pts)\n         (+ (score-val (make-score 40)) (bonus-pts (make-bonus 2)))",
                                                                42,
                                                                Env
                                                            )) of
                                                                true ->
                                                                    case al_truthy(xae_assert_run(
                                                                        "t21a-type-patterns",
                                                                        "(newtype UserId i64)\n         (newtype Outer UserId)\n         (newtype Flag bool)\n         (newtype (Id a) i64)\n         (newtype (Tagged a) a)\n         (module pm (export Key make-key key-val) (newtype Key i64))\n         (import pm :as p)\n         (def f ((x (or UserId str))) -> i64\n           (match x ((: u UserId) (userid-val u)) ((: s str) (len s))))\n         (def f-chain ((x (or Outer str))) -> i64\n           (match x ((: u Outer) (userid-val (outer-val u))) ((: s str) 0)))\n         (def f-opt ((x (? UserId))) -> i64\n           (match x ((: u (? UserId)) (if (null u) -1 (userid-val u))) (_ -2)))\n         (def f-or ((x any)) -> i64\n           (match x ((: u (or UserId str)) (if (stringp u) 100 (userid-val u))) (_ -9)))\n         (def f-gen ((x (or (Id str) str))) -> i64\n           (match x ((: u (Id str)) (id-val u)) ((: s str) 0)))\n         (def f-any ((x any)) -> bool\n           (match x ((: u (Tagged i64)) t) (_ nil)))\n         (def f-bool ((x (or Flag i64))) -> i64\n           (match x ((: b Flag) (if (flag-val b) 1 0)) ((: n i64) n)))\n         (def f-mod ((x (or p/Key str))) -> i64\n           (match x ((: k p/Key) (p/key-val k)) ((: s str) 0)))\n         (list (f (make-userid 42)) (f \"abc\")\n               (f-chain (make-outer (make-userid 7))) (f-chain \"no\")\n               (f-opt (make-userid 9)) (f-opt nil)\n               (f-or (make-userid 11)) (f-or \"hi\") (f-or 3.5)\n               (f-gen (make-id 5)) (f-gen \"x\")\n               (f-any \"anything\") (f-any nil)\n               (f-bool (make-flag t)) (f-bool (make-flag nil)) (f-bool 88)\n               (f-mod (p/make-key 19)) (f-mod \"z\"))",
                                                                        [42, 3, 7, 0, 9, -1, 11, 100, -9, 5, 0, true, true, 1, 0, 88, 19, 0],
                                                                        Env
                                                                    )) of
                                                                        true ->
                                                                            case al_truthy(xae_assert_run(
                                                                                "t21a-newtype-as-binder-and-param",
                                                                                "(def f ((newtype i64)) -> i64 (+ newtype 1))\n         (def g () -> i64\n           (let ((newtype 5))\n             (let* ((newtype (+ newtype 10))\n                    (fn-nt (lambda ((newtype i64)) -> i64 (+ newtype 2))))\n               (+ (funcall fn-nt newtype) (f 41)))))\n         (let ((newtype (lambda ((x i64)) -> i64 (+ x 3))))\n           (list (f 41) (g) (newtype 10)))",
                                                                                [42, 59, 13],
                                                                                Env
                                                                            )) of
                                                                                true ->
                                                                                    xae_assert_run(
                                                                                        "t21a-macro-generated-newtype",
                                                                                        "(defmacro def-nt (n) `(newtype ,n i64))\n         (def-nt GenId)\n         (genid-val (make-genid 77))",
                                                                                        77,
                                                                                        Env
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

%% Part 2: runtime representation guards on helpers and refined newtypes under --check-contracts.
% local
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_t21a_guards_and_contracts() ->
    Env = xae_make_env(),
    EnvCt = xae_make_env_ct(),
    case al_truthy(xae_assert_err_msg(
        "t21a-guard-make-bigint-overflow",
        "(newtype UserId i64) (make-userid 9999999999999999999999)",
        "i64 overflow",
        Env
    )) of
        true ->
            case al_truthy(xae_assert_err_msg(
                "t21a-guard-make-mismatch",
                "(newtype UserId i64) (make-userid \"bad\")",
                "Type error: expected i64, got str",
                Env
            )) of
                true ->
                    case al_truthy(xae_assert_err_msg(
                        "t21a-guard-acc-mismatch",
                        "(newtype UserId i64) (userid-val \"bad\")",
                        "Type error: expected i64, got str",
                        Env
                    )) of
                        true ->
                            case al_truthy(xae_assert_err_msg(
                                "t21a-guard-with-first-mismatch",
                                "(newtype UserId i64) (userid-with-val \"bad\" 10)",
                                "Type error: expected i64, got str",
                                Env
                            )) of
                                true ->
                                    case al_truthy(xae_assert_err_msg(
                                        "t21a-guard-with-second-mismatch",
                                        "(newtype UserId i64) (userid-with-val (make-userid 1) \"bad\")",
                                        "Type error: expected i64, got str",
                                        Env
                                    )) of
                                        true ->
                                            case al_truthy(xae_assert_err_msg(
                                                "t21a-guard-f64-mismatch",
                                                "(newtype Price f64 amount) (make-price \"bad\")",
                                                "Runtime type error",
                                                Env
                                            )) of
                                                true ->
                                                    case al_truthy(xae_assert_run(
                                                        "t21a-refined-unchecked",
                                                        "(newtype Port (i64 p (and (>= p 1) (<= p 65535))))\n         (list (port-val (make-port 0)) (port-p 0) (port-p \"bad\"))",
                                                        [0, true, nil],
                                                        Env
                                                    )) of
                                                        true ->
                                                            case al_truthy(xae_assert_run(
                                                                "t21a-refined-checked-ok",
                                                                "(newtype Port (i64 p (and (>= p 1) (<= p 65535))))\n         (let ((p (make-port 80)))\n           (list (port-val p) (port-val (port-with-val p 443)) (port-p 0)))",
                                                                [80, 443, true],
                                                                EnvCt
                                                            )) of
                                                                true ->
                                                                    case al_truthy(xae_assert_err_msg(
                                                                        "t21a-refined-checked-make-trap",
                                                                        "(newtype Port (i64 p (and (>= p 1) (<= p 65535))))\n         (make-port 0)",
                                                                        "Contract violation (requires) in make-port",
                                                                        EnvCt
                                                                    )) of
                                                                        true ->
                                                                            xae_assert_err_msg(
                                                                                "t21a-refined-checked-with-trap",
                                                                                "(newtype Port (i64 p (and (>= p 1) (<= p 65535))))\n         (port-with-val (make-port 80) 70000)",
                                                                                "Contract violation (requires) in port-with-val",
                                                                                EnvCt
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

%% Part 3: exact Section 2.10 diagnostics 1-9, 10 (reserved defmacro), 16 (cycles), 17 (length param), and ->>.
% local
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_t21a_diagnostics() ->
    Env = xae_make_env(),
    case al_truthy(xae_assert_err_msg(
        "t21a-diag-1-invalid-type-name",
        "(newtype or i64)",
        "newtype: invalid type name or",
        Env
    )) of
        true ->
            case al_truthy(xae_assert_err_msg(
                "t21a-diag-2-invalid-type-header",
                "(newtype 123 i64)",
                "newtype: invalid type header 123",
                Env
            )) of
                true ->
                    case al_truthy(xae_assert_err_msg(
                        "t21a-diag-3-empty-generic-header",
                        "(newtype (Box) i64)",
                        "newtype: generic type header expects at least 1 type parameter (box)",
                        Env
                    )) of
                        true ->
                            case al_truthy(xae_assert_err_msg(
                                "t21a-diag-4-invalid-type-param",
                                "(newtype (Box tuple) (list tuple))",
                                "newtype: invalid type parameter tuple",
                                Env
                            )) of
                                true ->
                                    case al_truthy(xae_assert_err_msg(
                                        "t21a-diag-5-dup-type-param",
                                        "(newtype (Bad a a) a)",
                                        "newtype: duplicate type parameter a",
                                        Env
                                    )) of
                                        true ->
                                            case al_truthy(xae_assert_err_msg(
                                                "t21a-diag-6-invalid-base-nil",
                                                "(newtype Bad !nil)",
                                                "newtype: invalid base type !nil",
                                                Env
                                            )) of
                                                true ->
                                                    case al_truthy(xae_assert_err_msg(
                                                        "t21a-diag-6-invalid-base-123",
                                                        "(newtype Bad !123)",
                                                        "newtype: invalid base type !123",
                                                        Env
                                                    )) of
                                                        true ->
                                                            case al_truthy(xae_assert_err_msg(
                                                                "t21a-diag-7-invalid-field-p",
                                                                "(newtype Bad i64 p)",
                                                                "newtype: invalid field name p",
                                                                Env
                                                            )) of
                                                                true ->
                                                                    case al_truthy(xae_assert_err_msg(
                                                                        "t21a-diag-7-invalid-field-underscore",
                                                                        "(newtype Bad i64 _)",
                                                                        "newtype: invalid field name _",
                                                                        Env
                                                                    )) of
                                                                        true ->
                                                                            case al_truthy(xae_assert_err_msg(
                                                                                "t21a-diag-8-arity-short",
                                                                                "(newtype Bad)",
                                                                                "newtype: expected (newtype Name BaseType [field-name])",
                                                                                Env
                                                                            )) of
                                                                                true ->
                                                                                    case al_truthy(xae_assert_err_msg(
                                                                                        "t21a-diag-8-arity-extra",
                                                                                        "(newtype Bad i64 val extra)",
                                                                                        "newtype: expected (newtype Name BaseType [field-name])",
                                                                                        Env
                                                                                    )) of
                                                                                        true ->
                                                                                            case al_truthy(xae_assert_err_msg(
                                                                                                "t21a-diag-9-nested",
                                                                                                "(def f () (newtype Bad i64) 1) (f)",
                                                                                                "newtype: a newtype declaration is only allowed at top level or directly inside a module",
                                                                                                Env
                                                                                            )) of
                                                                                                true ->
                                                                                                    case al_truthy(xae_assert_err_msg(
                                                                                                        "t21a-diag-9-nested-let",
                                                                                                        "(let ((x 1)) (newtype Foo i64) x)",
                                                                                                        "newtype: a newtype declaration is only allowed at top level or directly inside a module",
                                                                                                        Env
                                                                                                    )) of
                                                                                                        true ->
                                                                                                            case al_truthy(xae_assert_err_msg(
                                                                                                                "t21a-diag-10-defmacro-reserved",
                                                                                                                "(defmacro newtype (x) x)",
                                                                                                                "Cannot define defmacro with reserved name: newtype",
                                                                                                                Env
                                                                                                            )) of
                                                                                                                true ->
                                                                                                                    case al_truthy(xae_assert_err_msg(
                                                                                                                        "t21a-diag-14-bang-non-fbip",
                                                                                                                        "(newtype UserId i64) (def f ((u !UserId)) -> i64 0) 1",
                                                                                                                        "Type error: !userid is not a unique type: newtype userid erases to i64, which has no unique form",
                                                                                                                        Env
                                                                                                                    )) of
                                                                                                                        true ->
                                                                                                                            case al_truthy(xae_assert_err_msg(
                                                                                                                                "t21a-diag-15-amp-non-fbip",
                                                                                                                                "(newtype UserId i64) (def f ((u &UserId)) -> i64 0) 1",
                                                                                                                                "Type error: &userid is not a borrow type: newtype userid erases to i64, which has no borrowed form",
                                                                                                                                Env
                                                                                                                            )) of
                                                                                                                                true ->
                                                                                                                                    case al_truthy(xae_assert_err_msg(
                                                                                                                                        "t24-diag-14-bang-plain-container",
                                                                                                                                        "(newtype Scores f64-vec) (def f ((u !Scores)) -> i64 0) 1",
                                                                                                                                        "Type error: !scores is not a unique type: newtype scores erases to f64-vec, which has no unique form",
                                                                                                                                        Env
                                                                                                                                    )) of
                                                                                                                                        true ->
                                                                                                                                            case al_truthy(xae_assert_run(
                                                                                                                                                "t24-amp-plain-container-bases",
                                                                                                                                                "(newtype Names (vec str)) (newtype Ids i64-vec) (newtype Tab (map str i64)) (newtype Text strbuf)\n         (def- nn ((n &Names)) -> i64 (vec-len (names-val n)))\n         (def- il ((m &Ids)) -> i64 (i64-vec-len (ids-val m)))\n         (def- tg ((m &Tab)) -> i64 (map-get-or (tab-val m) \"a\" 0))\n         (def- relend ((n &Names)) -> i64 (+ (nn n) (nn n)))\n         (list (relend (make-names (vec \"a\" \"b\"))) (il (make-ids (i64-vec-make 3 0)))\n               (tg (make-tab (put (map) \"a\" 7))))",
                                                                                                                                                [4, 3, 7],
                                                                                                                                                Env
                                                                                                                                            )) of
                                                                                                                                                true ->
                                                                                                                                                    case al_truthy(xae_assert_run(
                                                                                                                                                        "t24-qq-pack-dyn-macro",
                                                                                                                                                        "(trait (Get a) (get-v ((x a)) -> i64))\n         (impl (Get i64) (def get-v ((x i64)) -> i64 (+ x 1)))\n         (defmacro pk (e) `(pack-dyn Get ,e))\n         (defmacro pkt (tr e) `(pack-dyn ,tr ,e))\n         (list (get-v (pk 41)) (get-v (pkt Get 1)))",
                                                                                                                                                        [42, 2],
                                                                                                                                                        Env
                                                                                                                                                    )) of
                                                                                                                                                        true ->
                                                                                                                                                            case al_truthy(xae_assert_err_msg(
                                                                                                                                                                "t24-qq-pack-dyn-unknown-trait",
                                                                                                                                                                "(trait (Get a) (get-v ((x a)) -> i64))\n         (impl (Get i64) (def get-v ((x i64)) -> i64 (+ x 1)))\n         (defmacro pkt (tr e) `(pack-dyn ,tr ,e))\n         (get-v (pkt Nope 1))",
                                                                                                                                                                "Type error: unknown trait nope in a dyn type",
                                                                                                                                                                Env
                                                                                                                                                            )) of
                                                                                                                                                                true ->
                                                                                                                                                                    case al_truthy(xae_assert_err_msg(
                                                                                                                                                                        "t21a-diag-14-bang-param-non-fbip",
                                                                                                                                                                        "(newtype (Id a) i64) (def f ((u (!Id str))) -> i64 0) 1",
                                                                                                                                                                        "Type error: !id is not a unique type: newtype id erases to i64, which has no unique form",
                                                                                                                                                                        Env
                                                                                                                                                                    )) of
                                                                                                                                                                        true ->
                                                                                                                                                                            case al_truthy(xae_assert_err_msg(
                                                                                                                                                                                "t21a-diag-15-amp-param-non-fbip",
                                                                                                                                                                                "(newtype (Id a) i64) (def f ((u (&Id str))) -> i64 0) 1",
                                                                                                                                                                                "Type error: &id is not a borrow type: newtype id erases to i64, which has no borrowed form",
                                                                                                                                                                                Env
                                                                                                                                                                            )) of
                                                                                                                                                                                true ->
                                                                                                                                                                                    case al_truthy(xae_assert_err_msg(
                                                                                                                                                                                        "t21a-diag-14-bang-f64-non-fbip",
                                                                                                                                                                                        "(newtype Price f64 amount) (def f ((p !Price)) -> i64 0) 1",
                                                                                                                                                                                        "Type error: !price is not a unique type: newtype price erases to f64, which has no unique form",
                                                                                                                                                                                        Env
                                                                                                                                                                                    )) of
                                                                                                                                                                                        true ->
                                                                                                                                                                                            case al_truthy(xae_assert_err_msg(
                                                                                                                                                                                                "t21a-diag-15-amp-f64-non-fbip",
                                                                                                                                                                                                "(newtype Price f64 amount) (def f ((p &Price)) -> i64 0) 1",
                                                                                                                                                                                                "Type error: &price is not a borrow type: newtype price erases to f64, which has no borrowed form",
                                                                                                                                                                                                Env
                                                                                                                                                                                            )) of
                                                                                                                                                                                                true ->
                                                                                                                                                                                                    case al_truthy(xae_assert_err_msg(
                                                                                                                                                                                                        "t21a-diag-16-cycle-2",
                                                                                                                                                                                                        "(newtype A B) (newtype B A) 1",
                                                                                                                                                                                                        "newtype: cyclic newtype definition a -> b -> a",
                                                                                                                                                                                                        Env
                                                                                                                                                                                                    )) of
                                                                                                                                                                                                        true ->
                                                                                                                                                                                                            case al_truthy(xae_assert_err_msg(
                                                                                                                                                                                                                "t21a-diag-16-cycle-self",
                                                                                                                                                                                                                "(newtype A A) 1",
                                                                                                                                                                                                                "newtype: cyclic newtype definition a -> a",
                                                                                                                                                                                                                Env
                                                                                                                                                                                                            )) of
                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                    case al_truthy(xae_assert_err_msg(
                                                                                                                                                                                                                        "t21a-diag-17-len-param-vec",
                                                                                                                                                                                                                        "(newtype (Buf N) (vec i64 N)) 1",
                                                                                                                                                                                                                        "newtype: length parameter n is not supported in a newtype header",
                                                                                                                                                                                                                        Env
                                                                                                                                                                                                                    )) of
                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                            case al_truthy(xae_assert_err_msg(
                                                                                                                                                                                                                                "t21a-diag-17-len-param-f64vec",
                                                                                                                                                                                                                                "(newtype (Buf N) (f64-vec N)) 1",
                                                                                                                                                                                                                                "newtype: length parameter n is not supported in a newtype header",
                                                                                                                                                                                                                                Env
                                                                                                                                                                                                                            )) of
                                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                                    xae_assert_err_msg("t21a-thread-bad-head", "(->> 1 (newtype UserId))", "Invalid ->> step", Env);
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
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Suite 23: Wave-T21 Pillar A compiler-native nominal newtypes.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_t21a() ->
    case al_truthy(xae_test_t21a_core()) of
        true ->
            case al_truthy(xae_test_t21a_guards_and_contracts()) of
                true ->
                    xae_test_t21a_diagnostics();
                false -> nil
            end;
        false -> nil
    end.

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

