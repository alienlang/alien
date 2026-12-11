% [Alien pure view (erlang) | 18 fns, 0 structs | 12 effectful]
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

%% Part 4: trait calls on newtype receivers resolve at the static newtype like compiled code (T21A.6), although the
%% values stay erased: direct calls, generics, inherited defaults, parameterized impls, pack-dyn and ->> steps.
% local
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_t21a_traits() ->
    Env = xae_make_env(),
    Hdr = "(newtype UserId i64) (newtype (Id a) i64)\n              (trait (W a) (w ((x a)) -> i64) (def w2 ((x a)) -> i64 (* 2 (w x))))\n              (impl (W UserId) (def w ((x UserId)) -> i64 (+ (userid-val x) 10)))\n              (impl (W i64) (def w ((x i64)) -> i64 (+ x 100)))\n              (impl ((a W)) (W (list a)) (def w ((xs (list a))) -> i64 (if (null xs) 0 (+ (w (car xs)) (w (cdr xs))))))\n              (impl ((a W)) (W (Id a)) (def w ((x (Id a))) -> i64 (+ (id-val x) 1000)))\n              (def (g (a W)) ((x a)) -> i64 (w x))\n              (def (sum-w (a W)) ((xs (list a)) (acc i64)) -> i64 (if (null xs) acc (sum-w (cdr xs) (+ acc (w (car xs))))))\n              (def via-dyn ((d (dyn W))) -> i64 (w d))\n              (struct Acct (owner UserId))\n              (type Uid UserId)\n              (def by-alias ((u Uid)) -> i64 (w u)) ",
    case al_truthy(xae_assert_run(
        "t21a-trait-newtype-receivers",
        (Hdr ++ "(let* ((u (make-userid 7)) ((i (Id i64)) (make-id 3)))\n                    (list (w u) (w 7) (w (acct-owner (make-acct u))) (w (userid-with-val u 8)) (w2 u) (w2 7)\n                          (g u) (g 7) (sum-w (list u (make-userid 1)) 0) (sum-w (list 1) 0)\n                          (w (list u (make-userid 2))) (w (list 1)) (w2 (list u)) (w i) (via-dyn (pack-dyn W u)) (via-dyn (pack-dyn W 7))\n                          (->> u w) (->> u (w)) (by-alias u)\n                          (let ((u 5)) (w u)) (let ((w (lambda ((z i64)) -> i64 z))) (w 4))))"),
        [17, 107, 17, 18, 34, 214, 17, 107, 28, 101, 29, 101, 34, 1003, 17, 107, 17, 17, 17, 105, 4],
        Env
    )) of
        true ->
            case al_truthy(xae_assert_err_msg(
                "t21a-trait-newtype-missing-impl",
                "(newtype UserId i64) (trait (W a) (w ((x a)) -> i64))\n         (impl (W i64) (def w ((x i64)) -> i64 x)) (struct Acct (owner UserId))\n         (w (acct-owner (make-acct (make-userid 7))))",
                "Type error: type userid does not implement trait w (calling trait method w)",
                Env
            )) of
                true ->
                    xae_assert_err_msg(
                        "t21a-trait-newtype-key-marker-forged",
                        "(newtype UserId i64) (trait (W a) (w ((x a)) -> i64))\n         (impl (W UserId) (def w ((x UserId)) -> i64 1)) (impl (W i64) (def w ((x i64)) -> i64 2))\n         (w (pack-dyn W 7 __xae_b_ntkey:userid))",
                        "Forbidden internal compiler op in user code: __xae_b_ntkey:userid",
                        Env
                    );
                false -> nil
            end;
        false -> nil
    end.

%% Part 5: a `pack-dyn` at a parameterized impl that binds a newtype builds its vtable from the specializations the
%% compiler monomorphizes (and checks the impl's constraints there), and a `->>` step keeps the newtype result of a
%% non-trait step and specializes a constrained generic, as compiled code does.
% local
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_t21a_traits_par() ->
    Env = xae_make_env(),
    Hdr = "(newtype UserId i64) (newtype (Box a) i64) (trait (W a) (w ((x a)) -> i64))\n              (impl (W UserId) (def w ((x UserId)) -> i64 17)) (impl (W i64) (def w ((x i64)) -> i64 107))\n              (impl ((a W)) (W (Box a)) (def w ((x (Box a))) -> i64 (+ 1000 (box-val x))))\n              (impl ((a W)) (W (list a)) (def w ((xs (list a))) -> i64 (if (null xs) 0 (+ (w (car xs)) (w (cdr xs))))))\n              (def via-dyn ((d (dyn W))) -> i64 (w d))\n              (def to-int ((x UserId)) -> i64 (userid-val x))\n              (def (g (a W)) ((x a)) -> i64 (w x)) (def (g2 (a W)) ((k i64) (x a)) -> i64 (+ k (w x))) ",
    case al_truthy(xae_assert_run(
        "t21a-trait-newtype-pack-par-impl",
        (Hdr ++ "(let (((b (Box UserId)) (make-box 3)) ((c (Box i64)) (make-box 4)) (u (make-userid 7)))\n                    (list (via-dyn (pack-dyn W b)) (via-dyn (pack-dyn W c)) (via-dyn (pack-dyn W (list u)))\n                          (via-dyn (pack-dyn W (list (list u) (list u u)))) (via-dyn (pack-dyn W (list b b)))\n                          (via-dyn (pack-dyn W (list 1)))))"),
        [1003, 1004, 17, 51, 2006, 107],
        Env
    )) of
        true ->
            case al_truthy(xae_assert_run(
                "t21a-trait-newtype-thread-steps",
                (Hdr ++ "(let ((u (make-userid 7)))\n                    (list (->> 7 make-userid w) (->> (make-userid 7) g) (->> 7 make-userid g) (->> u (g2 100))\n                          (->> 8 (userid-with-val u) w) (->> u to-int w) (->> 5 (g2 100)) (->> 7 g)))"),
                [17, 17, 17, 117, 17, 107, 207, 107],
                Env
            )) of
                true ->
                    xae_assert_err_msg(
                        "t21a-trait-newtype-pack-par-impl-missing",
                        "(newtype UserId i64) (newtype (Box a) i64) (trait (W a) (w ((x a)) -> i64))\n         (impl (W i64) (def w ((x i64)) -> i64 107)) (impl ((a W)) (W (Box a)) (def w ((x (Box a))) -> i64 1007))\n         (def via-dyn ((d (dyn W))) -> i64 (w d))\n         (let (((b (Box UserId)) (make-box 3))) (via-dyn (pack-dyn W b)))",
                        "Type error: type (box userid) does not implement trait w",
                        Env
                    );
                false -> nil
            end;
        false -> nil
    end.

%% Part 6: parameterized-impl constraints at a type mentioning a newtype are checked statically as the compiler checks
%% them (the erased value can no longer show its elements): to any depth, inline and `:where`, newtype or not, at
%% `pack-dyn`, direct and `->>` calls and constrained generic calls, with the compiler's diagnostics; instantiations
%% that satisfy them keep compiled results (W has no i64 impl, so no run-time check of erased elements may run).
% local
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_t21a_traits_cs() ->
    Env = xae_make_env(),
    Hdr = "(newtype UserId i64) (newtype Bad i64) (newtype (Box a) i64) (newtype (P2 a b) i64)\n              (trait (W a) (w ((x a)) -> i64)) (trait (S a) (s ((x a)) -> i64))\n              (trait (V a) (v ((x a)) -> i64)) (trait (U a) :super (V a) (u ((x a)) -> i64))\n              (impl (W UserId) (def w ((x UserId)) -> i64 17)) (impl (S i64) (def s ((x i64)) -> i64 5))\n              (impl (V UserId) (def v ((x UserId)) -> i64 1)) (impl (U UserId) (def u ((x UserId)) -> i64 2))\n              (impl ((a V)) (V (Box a)) (def v ((x (Box a))) -> i64 30))\n              (impl ((a U)) (U (Box a)) (def u ((x (Box a))) -> i64 40))\n              (impl ((a W)) (W (Box a)) (def w ((x (Box a))) -> i64 (+ 1000 (box-val x))))\n              (impl ((a W)) (W (list a)) (def w ((xs (list a))) -> i64 (if (null xs) 42 (+ (w (car xs)) (w (cdr xs))))))\n              (impl ((a W) (b S)) (W (P2 a b)) (def w ((x (P2 a b))) -> i64 77))\n              (struct (SBox a) (v a)) (impl ((a W)) (W (SBox a)) (def w ((x (SBox a))) -> i64 5))\n              (def via-dyn ((d (dyn W))) -> i64 (w d)) (def via-u ((d (dyn U))) -> i64 (+ (u d) (v d)))\n              (def (g (a W)) ((x a)) -> i64 5) (def (g2 a :where (W a)) ((x a)) -> i64 (w x)) ",
    Bx = "(let (((b (Box Bad)) (make-box 3)) ((bb (Box (Box Bad))) (make-box 4))) ",
    Nb = "does not implement trait w",
    case al_truthy(xae_assert_run(
        "t21a-trait-newtype-cs-hold",
        (Hdr ++ "(let* ((uid (make-userid 7)) ((b (Box UserId)) (make-box 3)) ((bb (Box (Box UserId))) (make-box 4))\n                         ((p (P2 UserId i64)) (make-p2 1)) ((xs (list (list UserId))) nil)\n                         ((s2 (SBox UserId)) (make-sbox (make-userid 2))))\n                    (list (via-dyn (pack-dyn W (list uid))) (w bb) (via-dyn (pack-dyn W bb)) (via-dyn (pack-dyn W p)) (w p)\n                          (g b) (g2 b) (g2 bb) (via-dyn (pack-dyn W (list b b))) (w xs) (via-dyn (pack-dyn W xs))\n                          (via-u (pack-dyn U b)) (u b) (->> b w) (->> bb g2) (via-dyn (pack-dyn W s2)) (w s2)))"),
        [59, 1004, 1004, 77, 77, 5, 1003, 1004, 2048, 42, 42, 70, 40, 1003, 1004, 5, 5],
        Env
    )) of
        true ->
            case al_truthy(xae_assert_err_msg(
                "t21a-cs-pack-nested",
                (Hdr ++ Bx ++ "(via-dyn (pack-dyn W bb)))"),
                ("type (box (box bad)) " ++ Nb),
                Env
            )) of
                true ->
                    case al_truthy(xae_assert_err_msg(
                        "t21a-cs-pack-list-of-box",
                        (Hdr ++ Bx ++ "(via-dyn (pack-dyn W (list b))))"),
                        ("type (list (box bad)) " ++ Nb),
                        Env
                    )) of
                        true ->
                            case al_truthy(xae_assert_err_msg(
                                "t21a-cs-pack-empty-nested-list",
                                (Hdr ++ "(let (((xs (list (list Bad))) nil)) (via-dyn (pack-dyn W xs)))"),
                                ("type (list (list bad)) " ++ Nb),
                                Env
                            )) of
                                true ->
                                    case al_truthy(xae_assert_err_msg(
                                        "t21a-cs-pack-where",
                                        "(newtype Bad i64) (newtype (Box a) i64) (trait (W a) (w ((x a)) -> i64)) (impl (W i64) (def w ((x i64)) -> i64 7))\n         (impl (a :where (W a)) (W (Box a)) (def w ((x (Box a))) -> i64 (+ 1000 (box-val x))))\n         (def via-dyn ((d (dyn W))) -> i64 (w d)) (let (((b (Box Bad)) (make-box 3))) (via-dyn (pack-dyn W b)))",
                                        ("type (box bad) " ++ Nb),
                                        Env
                                    )) of
                                        true ->
                                            case al_truthy(xae_assert_err_msg(
                                                "t21a-cs-pack-sibling-param",
                                                (Hdr ++ "(let (((p (P2 UserId str)) (make-p2 3))) (via-dyn (pack-dyn W p)))"),
                                                ("type (p2 userid str) " ++ Nb),
                                                Env
                                            )) of
                                                true ->
                                                    case al_truthy(xae_assert_err_msg(
                                                        "t21a-cs-pack-non-newtype-arg",
                                                        (Hdr ++ "(let (((c (Box str)) (make-box 3))) (via-dyn (pack-dyn W c)))"),
                                                        ("type (box str) " ++ Nb),
                                                        Env
                                                    )) of
                                                        true ->
                                                            case al_truthy(xae_assert_err_msg(
                                                                "t21a-cs-pack-struct",
                                                                (Hdr ++ "(let (((s (SBox Bad)) (make-sbox (make-bad 3)))) (via-dyn (pack-dyn W s)))"),
                                                                ("type (sbox bad) " ++ Nb),
                                                                Env
                                                            )) of
                                                                true ->
                                                                    case al_truthy(xae_assert_err_msg(
                                                                        "t21a-cs-call-struct",
                                                                        (Hdr ++ "(let (((s (SBox Bad)) (make-sbox (make-bad 3)))) (w s))"),
                                                                        ("type bad " ++ Nb),
                                                                        Env
                                                                    )) of
                                                                        true ->
                                                                            case al_truthy(xae_assert_err_msg("t21a-cs-call-elem", (Hdr ++ Bx ++ "(w b))"), ("type bad " ++ Nb), Env)) of
                                                                                true ->
                                                                                    case al_truthy(xae_assert_err_msg("t21a-cs-call-nested", (Hdr ++ Bx ++ "(w bb))"), ("type (box bad) " ++ Nb), Env)) of
                                                                                        true ->
                                                                                            case al_truthy(xae_assert_err_msg("t21a-cs-step-elem", (Hdr ++ Bx ++ "(->> b w))"), ("type bad " ++ Nb), Env)) of
                                                                                                true ->
                                                                                                    case al_truthy(xae_assert_err_msg("t21a-cs-generic", (Hdr ++ Bx ++ "(g b))"), ("type (box bad) " ++ Nb), Env)) of
                                                                                                        true ->
                                                                                                            case al_truthy(xae_assert_err_msg(
                                                                                                                "t21a-cs-generic-where",
                                                                                                                (Hdr ++ Bx ++ "(g2 b))"),
                                                                                                                ("type (box bad) " ++ Nb),
                                                                                                                Env
                                                                                                            )) of
                                                                                                                true ->
                                                                                                                    xae_assert_err_msg(
                                                                                                                        "t21a-cs-supertrait",
                                                                                                                        "(newtype UserId i64) (newtype (Box a) i64) (trait (V a) (v ((x a)) -> i64))\n         (trait (U a) :super (V a) (u ((x a)) -> i64)) (trait (Q a) (q ((x a)) -> i64))\n         (impl (V UserId) (def v ((x UserId)) -> i64 1)) (impl (U UserId) (def u ((x UserId)) -> i64 2))\n         (impl ((a Q)) (V (Box a)) (def v ((x (Box a))) -> i64 30)) (impl ((a U)) (U (Box a)) (def u ((x (Box a))) -> i64 40))\n         (let (((b (Box UserId)) (make-box 3))) (u b))",
                                                                                                                        "type (box userid) must implement supertrait v required by u",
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
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Part 7 program text: `(pack-dyn W xs)` of an empty list `xs` annotated `ty`.
% local
% -spec xae_t21a_cl_pack(string()) -> string().
xae_t21a_cl_pack(Ty) ->
    ("(let (((xs " ++ Ty ++ ") nil)) (via-dyn (pack-dyn W xs)))").

%% Part 7 program text: `body` with `b` bound to a `(Box ty)`.
% local
% -spec xae_t21a_cl_box(string(), string()) -> string().
xae_t21a_cl_box(Ty, Body) ->
    ("(let (((b (Box " ++ Ty ++ ")) (make-box 3))) " ++ Body ++ ")").

%% Part 7 program text: `body` inside an unconstrained generic over `x : (P2 UserId a)`, called at `(P2 UserId str)`.
% local
% -spec xae_t21a_cl_open(string()) -> string().
xae_t21a_cl_open(Body) ->
    ("(def (foo a) ((x (P2 UserId a))) -> i64 " ++ Body ++ ") (let (((p (P2 UserId str)) (make-p2 3))) (foo p))").

%% Part 7: the static checks judge every closed type as the compiler does (`fn`, option, tuple, `dyn`, `any` and the
%% bare built-in types implement no trait, so a run-time-only element check can no longer be skipped for them), and a
%% type variable of an unconstrained generic implements nothing, so no specialization is built at an open binding
%% (the compiler's diagnostics); blanket impls and constrained generics keep compiled results.
% local
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_t21a_traits_closed() ->
    Env = xae_make_env(),
    Hdr = "(newtype UserId i64) (newtype (Box a) i64) (newtype (P2 a b) i64) (newtype (P3 a b) i64)\n              (trait (W a) (w ((x a)) -> i64)) (trait (S a) (s ((x a)) -> i64))\n              (impl (W UserId) (def w ((x UserId)) -> i64 17)) (impl (S i64) (def s ((x i64)) -> i64 5))\n              (impl ((a W)) (W (Box a)) (def w ((x (Box a))) -> i64 (+ 1000 (box-val x))))\n              (impl ((a W)) (W (list a)) (def w ((xs (list a))) -> i64 (if (null xs) 42 (+ (w (car xs)) (w (cdr xs))))))\n              (impl ((a W) (b S)) (W (P2 a b)) (def w ((x (P2 a b))) -> i64 77))\n              (impl (a b) (W (P3 a b)) (def w ((x (P3 a b))) -> i64 23))\n              (def via-dyn ((d (dyn W))) -> i64 (w d)) (def (g (a W)) ((x a)) -> i64 5) ",
    Nb = " does not implement trait w",
    case al_truthy(xae_assert_err_msg(
        "t21a-closed-pack-list-fn",
        (Hdr ++ xae_t21a_cl_pack("(list (fn (UserId) i64))")),
        ("type (list (fn (userid) i64))" ++ Nb),
        Env
    )) of
        true ->
            case al_truthy(xae_assert_err_msg(
                "t21a-closed-pack-list-opt",
                (Hdr ++ xae_t21a_cl_pack("(list (? UserId))")),
                ("type (list (? userid))" ++ Nb),
                Env
            )) of
                true ->
                    case al_truthy(xae_assert_err_msg(
                        "t21a-closed-pack-list-tuple",
                        (Hdr ++ xae_t21a_cl_pack("(list (tuple UserId i64))")),
                        ("type (list (tuple userid i64))" ++ Nb),
                        Env
                    )) of
                        true ->
                            case al_truthy(xae_assert_err_msg(
                                "t21a-closed-pack-p2-fn",
                                (Hdr ++ xae_t21a_cl_pack("(P2 UserId (fn (i64) i64))")),
                                ("type (p2 userid (fn (i64) i64))" ++ Nb),
                                Env
                            )) of
                                true ->
                                    case al_truthy(xae_assert_err_msg(
                                        "t21a-closed-pack-box-i64-vec",
                                        (Hdr ++ xae_t21a_cl_box("i64-vec", "(via-dyn (pack-dyn W b))")),
                                        ("type (box i64-vec)" ++ Nb),
                                        Env
                                    )) of
                                        true ->
                                            case al_truthy(xae_assert_err_msg(
                                                "t21a-closed-pack-box-dyn",
                                                (Hdr ++ xae_t21a_cl_box("(dyn W)", "(via-dyn (pack-dyn W b))")),
                                                ("type (box | dyn:w|)" ++ Nb),
                                                Env
                                            )) of
                                                true ->
                                                    case al_truthy(xae_assert_err_msg(
                                                        "t21a-closed-pack-box-any",
                                                        (Hdr ++ xae_t21a_cl_box("any", "(via-dyn (pack-dyn W b))")),
                                                        ("type (box any)" ++ Nb),
                                                        Env
                                                    )) of
                                                        true ->
                                                            case al_truthy(xae_assert_err_msg(
                                                                "t21a-closed-call-box-any",
                                                                (Hdr ++ xae_t21a_cl_box("any", "(w b)")),
                                                                ("type any" ++ Nb),
                                                                Env
                                                            )) of
                                                                true ->
                                                                    case al_truthy(xae_assert_err_msg(
                                                                        "t21a-closed-call-box-fn",
                                                                        (Hdr ++ xae_t21a_cl_box("(fn (i64) i64)", "(w b)")),
                                                                        ("type (fn (i64) i64)" ++ Nb),
                                                                        Env
                                                                    )) of
                                                                        true ->
                                                                            case al_truthy(xae_assert_err_msg(
                                                                                "t21a-closed-call-box-dyn",
                                                                                (Hdr ++ xae_t21a_cl_box("(dyn S)", "(w b)")),
                                                                                ("type  dyn:s" ++ Nb),
                                                                                Env
                                                                            )) of
                                                                                true ->
                                                                                    case al_truthy(xae_assert_err_msg(
                                                                                        "t21a-closed-generic-box-i64-vec",
                                                                                        (Hdr ++ xae_t21a_cl_box("i64-vec", "(g b)")),
                                                                                        ("type (box i64-vec)" ++ Nb),
                                                                                        Env
                                                                                    )) of
                                                                                        true ->
                                                                                            case al_truthy(xae_assert_err_msg(
                                                                                                "t21a-closed-open-pack",
                                                                                                (Hdr ++ xae_t21a_cl_open("(via-dyn (pack-dyn W x))")),
                                                                                                "Type error: pack-dyn needs a statically known receiver type for trait w; annotate the operand",
                                                                                                Env
                                                                                            )) of
                                                                                                true ->
                                                                                                    case al_truthy(xae_assert_err_msg(
                                                                                                        "t21a-closed-open-call",
                                                                                                        (Hdr ++ xae_t21a_cl_open("(w x)")),
                                                                                                        "type a does not implement trait s",
                                                                                                        Env
                                                                                                    )) of
                                                                                                        true ->
                                                                                                            case al_truthy(xae_assert_err_msg(
                                                                                                                "t21a-closed-open-generic",
                                                                                                                (Hdr ++ xae_t21a_cl_open("(g x)")),
                                                                                                                ("type (p2 userid a)" ++ Nb),
                                                                                                                Env
                                                                                                            )) of
                                                                                                                true ->
                                                                                                                    case al_truthy(xae_assert_run(
                                                                                                                        "t21a-closed-hold",
                                                                                                                        (Hdr ++ "(def (cw (a W)) ((x (Box a))) -> i64 (w x))\n                  (def (cs (b S)) ((x (P2 UserId b))) -> i64 (via-dyn (pack-dyn W x)))\n                  (def (blanket b) ((x (P3 UserId b))) -> i64 (+ (w x) (via-dyn (pack-dyn W x))))\n                  (let (((b (Box UserId)) (make-box 3)) ((p (P2 UserId i64)) (make-p2 1))\n                        ((q (P3 UserId str)) (make-p3 2)) ((r (P3 UserId any)) (make-p3 4)))\n                    (list (cw b) (cs p) (blanket q) (w r)))"),
                                                                                                                        [1003, 77, 46, 23],
                                                                                                                        Env
                                                                                                                    )) of
                                                                                                                        true ->
                                                                                                                            xae_assert_run(
                                                                                                                                "t21a-closed-dyn-recv",
                                                                                                                                "(newtype UserId i64) (trait (Seq s) (:type Elem) (seq-len ((xs s)) -> i64)) (struct IntBox (v i64))\n         (impl (Seq IntBox) (:type Elem UserId) (def seq-len ((xs IntBox)) -> i64 (IntBox-v xs)))\n         (def use ((d (dyn (Seq (= (Elem) UserId))))) -> i64 (seq-len d))\n         (let ((d (pack-dyn (Seq (= (Elem) UserId)) (make-IntBox 7)))) (+ (use d) (seq-len d)))",
                                                                                                                                14,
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

%% Part 8 program header: impls over `(? a)`, `(pvec a)` and a generic newtype (the compiler's constructors) beside a
%% list impl constrained by S and a blanket impl over a generic newtype pair.
% local
% -spec xae_t21a_en_hdr() -> string().
xae_t21a_en_hdr() ->
    "(newtype UserId i64) (newtype (Id a) i64) (newtype (P3 a b) i64)\n   (trait (W a) (w ((x a)) -> i64) (def w2 ((x a)) -> i64 (+ 1 (w x))))\n   (trait (S a) (s ((x a)) -> i64)) (trait (U a) :super (S a) (u ((x a)) -> i64))\n   (impl (W i64) (def w ((x i64)) -> i64 7)) (impl (S i64) (def s ((x i64)) -> i64 9))\n   (impl (U i64) (def u ((x i64)) -> i64 11)) (impl (W UserId) (def w ((x UserId)) -> i64 17))\n   (impl ((a S)) (W (list a)) (def w ((xs (list a))) -> i64 (len xs)))\n   (impl ((a W)) (W (? a)) (def w ((x (? a))) -> i64 (if (null x) 0 (let (((y a) x)) (+ 100 (w y))))))\n   (impl ((a W)) (W (pvec a)) (def w ((xs (pvec a))) -> i64 (+ 200 (pvec-len xs))))\n   (impl ((a W)) (W (Id a)) (def w ((x (Id a))) -> i64 (+ 300 (id-val x))))\n   (impl (a b) (W (P3 a b)) (def w ((x (P3 a b))) -> i64 23))\n   (def via ((d (dyn W))) -> i64 (w d)) ".

%% Part 8 header for constrained generics at erased types: its `(? a)` impl never reads its element, so only the static
%% check at the call can reject a `str` element.
% local
% -spec xae_t21a_eg_hdr() -> string().
xae_t21a_eg_hdr() ->
    "(newtype (Id a) i64) (trait (W a) (w ((x a)) -> i64)) (impl (W i64) (def w ((x i64)) -> i64 7))\n   (impl ((a W)) (W (? a)) (def w ((x (? a))) -> i64 42))\n   (impl ((a W)) (W (Id a)) (def w ((x (Id a))) -> i64 (+ 300 (id-val x)))) (def via ((d (dyn W))) -> i64 (w d)) ".

%% Part 8: calls, `pack-dyn` and constrained generics at option, pvec and generic-newtype types resolve as compiled
%% code does (an inherited default included), a blanket `pack-dyn` at `(P3 UserId any)` specializes, and the bodies of
%% constrained generics and parameterized impls are checked for entailment by their bounds, all with the compiler's
%% exact diagnostics. A constrained generic called at `(? str)` or `(Id str)` is checked at the `str` it binds, and a
%% pvec never dispatches to a `vec` impl.
% local
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_t21a_traits_entail() ->
    Env = xae_make_env(),
    Hdr = xae_t21a_en_hdr(),
    Eg = xae_t21a_eg_hdr(),
    Ns = "Type error: type str does not implement trait w",
    Np = "Type error: type pvec does not implement trait w",
    Pv = "(trait (W a) (w ((x a)) -> i64)) (impl (W i64) (def w ((x i64)) -> i64 7)) ",
    Lk = "Type error: type parameter a lacks required trait constraint s",
    case al_truthy(xae_assert_run(
        "t21a-entail-hold",
        (Hdr ++ "(def (cg (a W)) ((x a)) -> i64 (w2 x))\n                  (def (ce (a U)) ((xs (list a))) -> i64 (+ (w xs) (via (pack-dyn W xs))))\n                  (def (cw a :where (W (list a))) ((xs (list a))) -> i64 (via (pack-dyn W xs)))\n                  (def (cf (b W)) ((x (? b))) -> i64 (+ (w x) (via (pack-dyn W x))))\n                  (def (cid (b W)) ((x (Id b))) -> i64 (+ (w x) (via (pack-dyn W x))))\n                  (def (ck (a W)) ((z (? (Id a)))) -> i64 (+ (w z) (via (pack-dyn W z))))\n                  (def (cq (b W)) ((x (? b)) (y b)) -> i64 (+ (w x) (w y) (via (pack-dyn W y))))\n                  (let (((o (? i64)) 5) ((n (? i64)) nil) ((ou (? UserId)) (make-userid 2))\n                        ((p (pvec i64)) (pvec-push (pvec-empty) 3)) ((i (Id i64)) (make-id 4)) ((r (P3 UserId any)) (make-p3 6))\n                        ((zi (? (Id i64))) (make-id 4)) ((zn (? (Id i64))) nil))\n                    (list (w o) (w n) (w2 o) (w2 n) (via (pack-dyn W o)) (via (pack-dyn W n)) (w ou) (via (pack-dyn W ou))\n                          (w p) (via (pack-dyn W p)) (w i) (w2 i) (via (pack-dyn W i)) (w r) (via (pack-dyn W r))\n                          (cg o) (cg i) (ce (list 1 2)) (cw (list 1 2 3))\n                          (cf o) (cf n) (cf ou) (cid i) (ck zi) (ck zn) (cq o 1)))"),
        [
            107,
            0,
            108,
            1,
            107,
            0,
            117,
            117,
            201,
            201,
            304,
            305,
            304,
            23,
            23,
            108,
            305,
            4,
            3,
            214,
            0,
            234,
            608,
            808,
            0,
            121
        ],
        Env
    )) of
        true ->
            case al_truthy(xae_assert_err_msg(
                "t21a-opt-gen-nil",
                (Eg ++ "(def (f (b W)) ((x (? b))) -> i64 (w x)) (let (((o (? str)) nil)) (f o))"),
                Ns,
                Env
            )) of
                true ->
                    case al_truthy(xae_assert_err_msg(
                        "t21a-opt-gen-val",
                        (Eg ++ "(def (f (b W)) ((x (? b))) -> i64 (w x)) (let (((o (? str)) \"s\")) (f o))"),
                        Ns,
                        Env
                    )) of
                        true ->
                            case al_truthy(xae_assert_err_msg(
                                "t21a-opt-gen-pack",
                                (Eg ++ "(def (f (b W)) ((x (? b))) -> i64 (via (pack-dyn W x))) (let (((o (? str)) \"s\")) (f o))"),
                                Ns,
                                Env
                            )) of
                                true ->
                                    case al_truthy(xae_assert_err_msg(
                                        "t21a-id-gen-call",
                                        (Eg ++ "(def (f (b W)) ((x (Id b))) -> i64 (w x)) (let (((i (Id str)) (make-id 4))) (f i))"),
                                        Ns,
                                        Env
                                    )) of
                                        true ->
                                            case al_truthy(xae_assert_err_msg(
                                                "t21a-id-gen-pack",
                                                (Eg ++ "(def (f (b W)) ((x (Id b))) -> i64 (via (pack-dyn W x))) (let (((i (Id str)) (make-id 4))) (f i))"),
                                                Ns,
                                                Env
                                            )) of
                                                true ->
                                                    case al_truthy(xae_assert_err_msg(
                                                        "t21a-pvec-vec",
                                                        (Pv ++ "(impl ((a W)) (W (vec a)) (def w ((xs (vec a))) -> i64 (+ 10 (len xs))))\n                 (let (((p (pvec i64)) (pvec-push (pvec-empty) 3))) (w p))"),
                                                        Np,
                                                        Env
                                                    )) of
                                                        true ->
                                                            case al_truthy(xae_assert_err_msg(
                                                                "t21a-pvec-none",
                                                                (Pv ++ "(let (((p (pvec i64)) (pvec-push (pvec-empty) 3))) (w p))"),
                                                                Np,
                                                                Env
                                                            )) of
                                                                true ->
                                                                    case al_truthy(xae_assert_err_msg(
                                                                        "t21a-entail-call",
                                                                        (Hdr ++ "(def (g (a W)) ((xs (list a))) -> i64 (w xs)) 1"),
                                                                        Lk,
                                                                        Env
                                                                    )) of
                                                                        true ->
                                                                            case al_truthy(xae_assert_err_msg(
                                                                                "t21a-entail-where",
                                                                                (Hdr ++ "(def (g a :where (W a)) ((xs (list a))) -> i64 (w xs)) 1"),
                                                                                Lk,
                                                                                Env
                                                                            )) of
                                                                                true ->
                                                                                    case al_truthy(xae_assert_err_msg(
                                                                                        "t21a-entail-let",
                                                                                        (Hdr ++ "(def (g (a W)) ((y a)) -> i64 (let (((xs (list a)) (list y))) (w xs))) 1"),
                                                                                        Lk,
                                                                                        Env
                                                                                    )) of
                                                                                        true ->
                                                                                            case al_truthy(xae_assert_err_msg(
                                                                                                "t21a-entail-step",
                                                                                                (Hdr ++ "(def (g (a W)) ((xs (list a))) -> i64 (->> xs w)) 1"),
                                                                                                Lk,
                                                                                                Env
                                                                                            )) of
                                                                                                true ->
                                                                                                    case al_truthy(xae_assert_err_msg(
                                                                                                        "t21a-entail-recv",
                                                                                                        (Hdr ++ "(def (g (a S)) ((xs (list a))) -> i64 (w (car xs))) 1"),
                                                                                                        "Type error: type parameter a lacks required trait constraint w",
                                                                                                        Env
                                                                                                    )) of
                                                                                                        true ->
                                                                                                            case al_truthy(xae_assert_err_msg(
                                                                                                                "t21a-entail-nested",
                                                                                                                (Hdr ++ "(def (g (a W)) ((xs (list (list a)))) -> i64 (w xs)) 1"),
                                                                                                                "Type error: type (list a) does not implement trait s",
                                                                                                                Env
                                                                                                            )) of
                                                                                                                true ->
                                                                                                                    case al_truthy(xae_assert_err_msg(
                                                                                                                        "t21a-entail-generic",
                                                                                                                        (Hdr ++ "(def (h (b S)) ((y b)) -> i64 (s y)) (def (g (a W)) ((x a)) -> i64 (h x)) 1"),
                                                                                                                        Lk,
                                                                                                                        Env
                                                                                                                    )) of
                                                                                                                        true ->
                                                                                                                            case al_truthy(xae_assert_err_msg(
                                                                                                                                "t21a-entail-impl",
                                                                                                                                (Hdr ++ "(trait (V a) (v ((x a)) -> i64)) (impl (a) (V (list a)) (def v ((xs (list a))) -> i64 (w xs))) 1"),
                                                                                                                                Lk,
                                                                                                                                Env
                                                                                                                            )) of
                                                                                                                                true ->
                                                                                                                                    case al_truthy(xae_assert_err_msg(
                                                                                                                                        "t21a-entail-pack",
                                                                                                                                        (Hdr ++ "(def (g (a W)) ((xs (list a))) -> i64 (via (pack-dyn W xs))) 1"),
                                                                                                                                        "Type error: constraint (w (list a)) is not entailed in g",
                                                                                                                                        Env
                                                                                                                                    )) of
                                                                                                                                        true ->
                                                                                                                                            case al_truthy(xae_assert_err_msg(
                                                                                                                                                "t21a-entail-pack-impl",
                                                                                                                                                (Hdr ++ "(trait (V a) (v ((x a)) -> i64))\n                  (impl (a) (V (list a)) (def v ((xs (list a))) -> i64 (via (pack-dyn W xs)))) 1"),
                                                                                                                                                "Type error: constraint (w (list a)) is not entailed in __xat_bimpl_v_list_v",
                                                                                                                                                Env
                                                                                                                                            )) of
                                                                                                                                                true ->
                                                                                                                                                    case al_truthy(xae_assert_err_msg(
                                                                                                                                                        "t21a-open-call",
                                                                                                                                                        (Hdr ++ "(def (f a) ((xs (list a))) -> i64 (w xs)) 1"),
                                                                                                                                                        "Type error: type a does not implement trait s",
                                                                                                                                                        Env
                                                                                                                                                    )) of
                                                                                                                                                        true ->
                                                                                                                                                            case al_truthy(xae_assert_err_msg(
                                                                                                                                                                "t21a-opt-call",
                                                                                                                                                                (Hdr ++ "(let (((o (? str)) nil)) (w o))"),
                                                                                                                                                                "Type error: type str does not implement trait w",
                                                                                                                                                                Env
                                                                                                                                                            )) of
                                                                                                                                                                true ->
                                                                                                                                                                    xae_assert_err_msg(
                                                                                                                                                                        "t21a-opt-pack",
                                                                                                                                                                        (Hdr ++ "(let (((o (? str)) nil)) (via (pack-dyn W o)))"),
                                                                                                                                                                        "Type error: type (? str) does not implement trait w",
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

%% Part 9 program header: a `(? a)` impl that never reads its element, a generic newtype, and blanket impls over
%% `pair` and a generic struct whose method dispatches on both fields.
% local
% -spec xae_t21a_mx_hdr() -> string().
xae_t21a_mx_hdr() ->
    "(newtype (Id a) i64) (struct (P2 a b) (l a) (r b))\n   (trait (W a) (w ((x a)) -> i64)) (impl (W i64) (def w ((x i64)) -> i64 7))\n   (impl ((a W)) (W (? a)) (def w ((x (? a))) -> i64 42))\n   (impl ((a W)) (W (Id a)) (def w ((x (Id a))) -> i64 (+ 300 (id-val x))))\n   (impl ((a W) (b W)) (W (pair a b)) (def w ((p (pair a b))) -> i64 555))\n   (impl ((a W) (b W)) (W (P2 a b)) (def w ((p (P2 a b))) -> i64 (+ (w (P2-l p)) (w (P2-r p)))))\n   (def via ((d (dyn W))) -> i64 (w d))\n   (def (fp (a W) (b W)) ((x (pair (Id a) b))) -> i64 (via (pack-dyn W x)))\n   (def (fq (a W) (b W) c) ((x (pair (Id a) b)) (y c)) -> i64 (via (pack-dyn W x)))\n   (def (fm (a W) (b W)) ((x (P2 (Id a) b))) -> i64 (via (pack-dyn W x)))\n   (def (fo (a W) (b W)) ((x (P2 (? a) b))) -> i64 (via (pack-dyn W x)))\n   (def (fx (a W) c) ((x (? a)) (y c)) -> i64 (+ (w x) (via (pack-dyn W x))))\n   (def (fi (a W) c) ((x (Id a)) (y c)) -> i64 (+ (w x) (via (pack-dyn W x))))\n   (def (fv (b W)) ((x (? b))) -> i64 (w x)) (def (fvp (b W)) ((x (? b))) -> i64 (via (pack-dyn W x)))\n   (def (fd (b W)) ((x (Id b))) -> i64 (w x)) (def (fdp (b W)) ((x (Id b))) -> i64 (via (pack-dyn W x)))\n   (def (fy (b W)) ((x (? b)) (y b)) -> i64 (w y)) ".

%% Part 9: a constrained generic's binding is matched argument by argument, so an argument of unknown type (a `vec`
%% literal) leaves the others checked; an `any` argument binds `any`, so `(? any)`, `(Id any)` and `(pair (Id i64) any)`
%% are rejected as compiled code rejects them; a `pack-dyn` at `(pair (Id a) b)` inside a template keeps the run-time
%% element check of `b` while its erased element still dispatches at `(Id a)`; and a specialization at one erased and
%% one plain type keeps the plain parameter's constraint.
% local
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_t21a_traits_bind() ->
    Env = xae_make_env(),
    Mx = xae_t21a_mx_hdr(),
    Ns = "Type error: type str does not implement trait w",
    Na = "Type error: type any does not implement trait w",
    case al_truthy(xae_assert_run(
        "t21a-bind-hold",
        (Mx ++ "(let (((p (pair (Id i64) i64)) (cons (make-id 1) 2)) ((q (P2 (Id i64) i64)) (make-p2 (make-id 1) 2))\n                       ((r (P2 (? i64) i64)) (make-p2 nil 2)) ((o (? i64)) 5) ((n (? i64)) nil) ((z any) 5))\n                   (list (fp p) (fp (cons (make-id 3) 4)) (fq p (vec 1 2)) (fm q) (fo r) (fx o (vec 1 2)) (fx n (vec 3))\n                         (fi (make-id 2) (vec 1)) (fy n z)))"),
        [555, 555, 555, 308, 49, 84, 84, 604, 7],
        Env
    )) of
        true ->
            case al_truthy(xae_assert_err_msg(
                "t21a-part-opt-call",
                (Mx ++ "(def (g (a W) c) ((x (? a)) (y c)) -> i64 (w x)) (let (((o (? str)) nil)) (g o (vec 1 2)))"),
                Ns,
                Env
            )) of
                true ->
                    case al_truthy(xae_assert_err_msg(
                        "t21a-part-opt-pack",
                        (Mx ++ "(def (g (a W) c) ((x (? a)) (y c)) -> i64 (via (pack-dyn W x))) (let (((o (? str)) nil)) (g o (vec 1 2)))"),
                        Ns,
                        Env
                    )) of
                        true ->
                            case al_truthy(xae_assert_err_msg(
                                "t21a-part-id-call",
                                (Mx ++ "(def (g (a W) c) ((x (Id a)) (y c)) -> i64 (w x)) (let (((i (Id str)) (make-id 4))) (g i (vec 1 2)))"),
                                Ns,
                                Env
                            )) of
                                true ->
                                    case al_truthy(xae_assert_err_msg(
                                        "t21a-part-id-pack",
                                        (Mx ++ "(let (((i (Id str)) (make-id 4))) (fi i (vec 1 2)))"),
                                        Ns,
                                        Env
                                    )) of
                                        true ->
                                            case al_truthy(xae_assert_err_msg(
                                                "t21a-part-pair-str",
                                                (Mx ++ "(let (((p (pair (Id i64) str)) (cons (make-id 1) \"s\"))) (fq p (vec 1 2)))"),
                                                Ns,
                                                Env
                                            )) of
                                                true ->
                                                    case al_truthy(xae_assert_err_msg("t21a-any-opt-val", (Mx ++ "(let (((o (? any)) \"s\")) (fv o))"), Na, Env)) of
                                                        true ->
                                                            case al_truthy(xae_assert_err_msg("t21a-any-opt-nil", (Mx ++ "(let (((o (? any)) nil)) (fv o))"), Na, Env)) of
                                                                true ->
                                                                    case al_truthy(xae_assert_err_msg("t21a-any-opt-pack", (Mx ++ "(let (((o (? any)) nil)) (fvp o))"), Na, Env)) of
                                                                        true ->
                                                                            case al_truthy(xae_assert_err_msg("t21a-any-id-call", (Mx ++ "(let (((i (Id any)) (make-id 4))) (fd i))"), Na, Env)) of
                                                                                true ->
                                                                                    case al_truthy(xae_assert_err_msg(
                                                                                        "t21a-any-id-pack",
                                                                                        (Mx ++ "(let (((i (Id any)) (make-id 4))) (fdp i))"),
                                                                                        Na,
                                                                                        Env
                                                                                    )) of
                                                                                        true ->
                                                                                            case al_truthy(xae_assert_err_msg(
                                                                                                "t21a-any-pair",
                                                                                                (Mx ++ "(let (((p (pair (Id i64) any)) (cons (make-id 1) \"s\"))) (fp p))"),
                                                                                                Na,
                                                                                                Env
                                                                                            )) of
                                                                                                true ->
                                                                                                    case al_truthy(xae_assert_err_msg("t21a-any-then-i64", (Mx ++ "(let (((o (? any)) nil)) (fy o 5))"), Na, Env)) of
                                                                                                        true ->
                                                                                                            case al_truthy(xae_assert_err_msg(
                                                                                                                "t21a-mixed-pack-rt",
                                                                                                                (Mx ++ "(fp (cons (make-id 1) \"s\"))"),
                                                                                                                (Ns ++ " (required by type parameter b of impl w for pair)"),
                                                                                                                Env
                                                                                                            )) of
                                                                                                                true ->
                                                                                                                    case al_truthy(xae_assert_err_msg(
                                                                                                                        "t21a-mixed-struct-rt",
                                                                                                                        (Mx ++ "(fm (make-p2 (make-id 1) \"s\"))"),
                                                                                                                        (Ns ++ " (required by type parameter b of impl w for p2)"),
                                                                                                                        Env
                                                                                                                    )) of
                                                                                                                        true ->
                                                                                                                            case al_truthy(xae_assert_run(
                                                                                                                                "t21a-bind-capture",
                                                                                                                                "(trait (W a) (w ((x a)) -> i64)) (impl (W i64) (def w ((x i64)) -> i64 7))\n         (impl ((a W)) (W (? a)) (def w ((x (? a))) -> i64 (if (null x) 0 (let (((y a) x)) (+ 100 (w y))))))\n         (struct (P2 a b) (l a) (r b))\n         (impl ((a W) (b W)) (W (P2 a b)) (def w ((p (P2 a b))) -> i64 (+ (w (P2-l p)) (w (P2-r p)))))\n         (def via ((d (dyn W))) -> i64 (w d)) (def (co (a W) (b W)) ((x (P2 (? a) b))) -> i64 (via (pack-dyn W x)))\n         (let (((qn (P2 (? i64) i64)) (make-p2 nil 2)) ((q5 (P2 (? i64) i64)) (make-p2 5 2))) (list (co qn) (co q5)))",
                                                                                                                                [7, 114],
                                                                                                                                Env
                                                                                                                            )) of
                                                                                                                                true ->
                                                                                                                                    xae_assert_run(
                                                                                                                                        "t21a-bind-two-param",
                                                                                                                                        "(newtype UserId i64) (newtype (Id a) i64) (trait (W a) (w ((x a)) -> i64))\n         (impl (W i64) (def w ((x i64)) -> i64 17)) (impl (W UserId) (def w ((x UserId)) -> i64 100))\n         (impl ((a W)) (W (Id a)) (def w ((x (Id a))) -> i64 (+ 900 (w (make-userid 0)))))\n         (impl ((a W)) (W (? a)) (def w ((x (? a))) -> i64 (if (null x) 0 (let (((y a) x)) (+ 1000 (w y))))))\n         (def (f (a W) (b W)) ((x a) (y b)) -> i64 (+ (w x) (w y))) (def (g (a W) c) ((x a) (z c)) -> i64 (w x))\n         (let (((u UserId) (make-userid 1)) ((iu (Id UserId)) (make-id 2)) ((ou (? UserId)) (make-userid 3)) ((z any) 5))\n           (list (f u 5) (f iu 5) (f ou 5) (f 5 u) (f ou iu) (g u z)))",
                                                                                                                                        [117, 1017, 1117, 117, 2100, 100],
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

%% Part 10: a type parameter keeps the first type that reaches it, and a later argument type consistent with it when
%% either mentions `any` (`any` and `(? any)` matching anything) keeps the binding complete, as compiled code infers
%% it: `(fc u y 2)` with `y : any`, the other orders and `(? c)` over `c := any` specialize at `UserId` (100), and one
%% argument over the same parameter twice, such as `(P2 (? any) i64)` at `(P2 (? a) a)`, keeps `a` bound to `any`,
%% which implements no trait.
% local
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_t21a_traits_anyb() ->
    Env = xae_make_env(),
    Mx = xae_t21a_mx_hdr(),
    Na = "Type error: type any does not implement trait w",
    case al_truthy(xae_assert_run(
        "t21a-anyb-hold",
        "(newtype UserId i64) (struct (P2 a b) (l a) (r b)) (trait (W a) (w ((x a)) -> i64))\n         (impl (W i64) (def w ((x i64)) -> i64 7)) (impl (W UserId) (def w ((x UserId)) -> i64 100))\n         (def (fc (a W) c) ((x a) (y c) (z c)) -> i64 (w x)) (def (fp (a W) c) ((x a) (y (P2 c c))) -> i64 (w x))\n         (def (fq (a W) c) ((x a) (y c) (z (? c))) -> i64 (w x)) (def (fo (a W) c) ((x a) (y (P2 c (? c)))) -> i64 (w x))\n         (let (((u UserId) (make-userid 1)) ((y any) 1) ((pa (P2 any i64)) (make-p2 1 2)) ((oa (? any)) nil)\n               ((oi (? i64)) nil) ((pb (P2 i64 any)) (make-p2 1 2)) ((ps (P2 (? any) i64)) (make-p2 nil 2)))\n           (list (fc u y 2) (fp u pa) (fc u 1 y) (fp u pb) (fc u oa oi) (fc u oi oa) (fc u oa 2) (fc u 2 oa) (fp u ps)\n                 (fq u y 6) (fo u pa)))",
        [100, 100, 100, 100, 100, 100, 100, 100, 100, 100, 100],
        Env
    )) of
        true ->
            case al_truthy(xae_assert_run(
                "t21a-anyb-opt-hold",
                (Mx ++ "(def (ga (a W)) ((x a) (y a)) -> i64 (w y)) (def (gp (a W)) ((x (P2 a a))) -> i64 (w (P2-l x)))\n                 (def (gr (a W)) ((x (P2 a (? a)))) -> i64 (w (P2-r x)))\n                 (let (((oi (? i64)) nil) ((oa (? any)) nil) ((q (P2 (Id i64) (Id any))) (make-p2 (make-id 1) (make-id 2)))\n                       ((r (P2 i64 (? any))) (make-p2 5 nil)))\n                   (list (ga oi oa) (gp q) (gr r)))"),
                [42, 301, 42],
                Env
            )) of
                true ->
                    case al_truthy(xae_assert_err_msg(
                        "t21a-anyb-opt-call",
                        (Mx ++ "(def (g (a W)) ((x (P2 (? a) a))) -> i64 (w (P2-l x))) (let (((p (P2 (? any) i64)) (make-p2 nil 5))) (g p))"),
                        Na,
                        Env
                    )) of
                        true ->
                            case al_truthy(xae_assert_err_msg(
                                "t21a-anyb-opt-pack",
                                (Mx ++ "(def (g (a W)) ((x (P2 (? a) a))) -> i64 (via (pack-dyn W x)))\n                 (let (((p (P2 (? any) i64)) (make-p2 nil 5))) (g p))"),
                                Na,
                                Env
                            )) of
                                true ->
                                    case al_truthy(xae_assert_err_msg(
                                        "t21a-anyb-id-pack",
                                        (Mx ++ "(def (g (a W)) ((x (P2 (Id a) a))) -> i64 (via (pack-dyn W x)))\n                 (let (((p (P2 (Id any) i64)) (make-p2 (make-id 1) 5))) (g p))"),
                                        Na,
                                        Env
                                    )) of
                                        true ->
                                            case al_truthy(xae_assert_err_msg(
                                                "t21a-anyb-pair-pack",
                                                (Mx ++ "(def (g (a W)) ((x (pair (? a) a))) -> i64 (via (pack-dyn W x))) (let (((p (pair (? any) i64)) (cons nil 5))) (g p))"),
                                                Na,
                                                Env
                                            )) of
                                                true ->
                                                    case al_truthy(xae_assert_err_msg(
                                                        "t21a-anyb-any-opt",
                                                        (Mx ++ "(def (g (a W)) ((x (P2 a (? a)))) -> i64 (w (P2-r x))) (let (((p (P2 any (? i64))) (make-p2 5 nil))) (g p))"),
                                                        Na,
                                                        Env
                                                    )) of
                                                        true ->
                                                            xae_assert_err_msg(
                                                                "t21a-anyb-id-any",
                                                                (Mx ++ "(def (g (a W)) ((x (P2 a a))) -> i64 (w (P2-l x)))\n                 (let (((p (P2 (Id any) (Id i64))) (make-p2 (make-id 1) (make-id 2)))) (g p))"),
                                                                "Type error: type (id any) does not implement trait w",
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
    end.

%% Part 11: newtype static trait dispatch & pack-dyn through cond/match/if-some/when-some/if-match/when-match.
% local
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_t21a_traits_ctrl() ->
    Env = xae_make_env(),
    Hdr = "(newtype Meter i64)\n              (trait (ShowX a) (sx ((x a)) -> str))\n              (impl (ShowX i64) (def sx ((x i64)) -> str (cat \"i:\" (str x))))\n              (impl (ShowX Meter) (def sx ((x Meter)) -> str (cat \"m:\" (str (meter-val x)))))\n              (data BoxM (BM (v Meter)))\n              (data (GBox a) (GB (v a)))\n              (def call-s ((d (dyn ShowX))) -> str (sx d)) ",
    case al_truthy(xae_assert_run(
        "t21a-ctrl-newtype-dispatch",
        (Hdr ++ "(def f-cond ((b bool) (m1 Meter) (m2 Meter)) -> str (sx (cond (b m1) (t m2))))\n                  (def f-is ((x (? Meter))) -> str (if-some (m x) (sx m) \"none\"))\n                  (def f-ws ((x (? Meter))) -> (? str) (when-some (m x) (sx m)))\n                  (def f-im ((b BoxM)) -> str (if-match (BM m) b (sx m) \"none\"))\n                  (def f-wm ((b BoxM)) -> (? str) (when-match (BM m) b (sx m)))\n                  (def f-ma ((b BoxM)) -> str (match b ((BM m) (sx m))))\n                  (def f-mg ((b (GBox Meter))) -> str (match b ((GB m) (sx m))))\n                  (def f-me ((k i64) (m1 Meter) (m2 Meter)) -> str (sx (match k (1 m1) (_ m2))))\n                  (def f-pd-c ((b bool) (m1 Meter) (m2 Meter)) -> str (call-s (pack-dyn ShowX (cond (b m1) (t m2)))))\n                  (def f-pd-m ((k i64) (m1 Meter) (m2 Meter)) -> str (call-s (pack-dyn ShowX (match k (1 m1) (_ m2)))))\n                  (let ((m5 (make-meter 5)) (m6 (make-meter 6)))\n                    (list (f-cond t m5 m6) (f-is nil) (f-is m5) (f-ws nil) (f-ws m5)\n                          (f-im (BM m5)) (f-wm (BM m5)) (f-ma (BM m5)) (f-mg (GB m5))\n                          (f-me 1 m5 m6) (f-pd-c t m5 m6) (f-pd-m 2 m5 m6)))"),
        ["m:5", "none", "m:5", nil, "m:5", "m:5", "m:5", "m:5", "m:5", "m:5", "m:5", "m:6"],
        Env
    )) of
        true ->
            xae_assert_err_msg(
                "t21a-ctrl-match-opt-no-narrow",
                (Hdr ++ "(def f ((x (? Meter))) -> str (match x (nil \"none\") (m (sx m)))) (f (make-meter 5))"),
                "Type error: type (? meter) does not implement trait showx",
                Env
            );
        false -> nil
    end.

%% Suite 23: Wave-T21 Pillar A compiler-native nominal newtypes.
% !caps: (!io !fs !net !exec !actors !jit !try)
xae_test_t21a() ->
    case al_truthy(xae_test_t21a_core()) of
        true ->
            case al_truthy(xae_test_t21a_guards_and_contracts()) of
                true ->
                    case al_truthy(xae_test_t21a_diagnostics()) of
                        true ->
                            case al_truthy(xae_test_t21a_traits()) of
                                true ->
                                    case al_truthy(xae_test_t21a_traits_par()) of
                                        true ->
                                            case al_truthy(xae_test_t21a_traits_cs()) of
                                                true ->
                                                    case al_truthy(xae_test_t21a_traits_closed()) of
                                                        true ->
                                                            case al_truthy(xae_test_t21a_traits_entail()) of
                                                                true ->
                                                                    case al_truthy(xae_test_t21a_traits_bind()) of
                                                                        true ->
                                                                            case al_truthy(xae_test_t21a_traits_anyb()) of
                                                                                true ->
                                                                                    xae_test_t21a_traits_ctrl();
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

