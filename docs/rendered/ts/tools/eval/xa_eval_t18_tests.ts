// [Alien pure view (ts) | 8 fns, 0 structs | 8 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_truthy = (x: any) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)

/** Suite 20: Wave-T18 Pillar A reference-evaluator verification tests. */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeTestT18(): unknown {
  return (
    al_truthy(xaeTestT18ContractExamples())
      ? (
        al_truthy(xaeTestT18RecordSemantics())
          ? (
            al_truthy(xaeTestT18TypePatterns())
              ? (
                al_truthy(xaeTestT18TypedMatches())
                  ? (
                    al_truthy(xaeTestT18BindingForms())
                      ? (al_truthy(xaeTestT18DiagnosticsA()) ? xaeTestT18DiagnosticsB() : null)
                      : null
                  )
                  : null
              )
              : null
          )
          : null
      )
      : null
  );
}

/** Suite 20 part 1: all Contract Section 7 worked examples (exact values and Match failure cases). */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeTestT18ContractExamples(): unknown {
  return (
    al_truthy(xaeAssertRun(
      "t18-contract-route",
      "(type Req (record (:method str) (:path str) (:timeout :opt i64)))\n       (def route ((q Req)) -> i64\n         (match q\n           ((record (:method \"GET\") (:path p) (:timeout :opt tmo 5000)) (+ (len p) tmo))\n           ((record (:method m) (:path _) (:timeout :opt _)) (len m))))\n       (list (route (map ':method \"GET\" ':path \"/ab\"))\n             (route (map ':method \"GET\" ':path \"/ab\" ':timeout 7))\n             (route (map ':method \"POST\" ':path \"/\")))",
      [5003n, 10n, 4n],
      xaeMakeEnv()
    ))
      ? (
        al_truthy(xaeAssertRun(
          "t18-contract-describe-vals",
          "(def describe (v)\n         (match v\n           (nil 0)\n           ((: n i64) n)\n           ((: s str) (len s))\n           ((record (:path p) &open) (len p))))\n       (list (describe nil)\n             (describe 7)\n             (describe \"abc\")\n             (describe (map ':path \"xy\" ':z 1)))",
          [0n, 7n, 3n, 2n],
          xaeMakeEnv()
        ))
          ? (
            al_truthy(xaeAssertErrMsg(
              "t18-contract-describe-sym-fail",
              "(def describe (v)\n         (match v\n           (nil 0)\n           ((: n i64) n)\n           ((: s str) (len s))\n           ((record (:path p) &open) (len p))))\n       (describe 'q)",
              "Match failure",
              xaeMakeEnv()
            ))
              ? (
                al_truthy(xaeAssertErrMsg(
                  "t18-contract-describe-bigint-fail",
                  "(def describe (v)\n         (match v\n           (nil 0)\n           ((: n i64) n)\n           ((: s str) (len s))\n           ((record (:path p) &open) (len p))))\n       (describe (* 1152921504606846976 4))",
                  "Match failure",
                  xaeMakeEnv()
                ))
                  ? xaeAssertRun(
                    "t18-contract-f-g-h",
                    "(def f (v) (match v ((record (:a x)) x) (_ 'no)))\n       (def g (v) (if-match (record (:a (: x i64)) &open) v (* x 2) -1))\n       (def h (a b) (if-some ((x a) (y (+ x b))) (list x y) 'none))\n       (list (f (map ':a 1))\n             (f (map ':a 1 ':b 2))\n             (f (map ':a nil))\n             (f (map))\n             (g (map ':a 4 ':q 0))\n             (g (map ':a \"s\"))\n             (h 1 2)\n             (h nil 2))",
                    [1n, sym("no"), null, sym("no"), 8n, -1n, [1n, 3n], sym("none")],
                    xaeMakeEnv()
                  )
                  : null
              )
              : null
          )
          : null
      )
      : null
  );
}

/** Suite 20 part 2: record pattern puns, closed/open, present-nil vs absent, two-phase defaults, and enclosing scope. */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeTestT18RecordSemantics(): unknown {
  return (
    al_truthy(xaeAssertRun(
      "t18-rec-puns-open-empty",
      "(def r1 (v)\n         (match v\n           ((record) 'empty)\n           ((record (:host) (:port :opt port 80)) (list host port))\n           ((record (:host) &open) (list 'open host))\n           ((record &open) 'any-map)\n           (_ 'not-map)))\n       (list (r1 (map))\n             (r1 (map ':host \"a\"))\n             (r1 (map ':host \"a\" ':port 443))\n             (r1 (map ':host \"a\" ':port nil))\n             (r1 (map ':host \"a\" ':extra 1))\n             (r1 (map ':z 9))\n             (r1 42))",
      [
        sym("empty"),
        ["a", 80n],
        ["a", 443n],
        ["a", null],
        [sym("open"), "a"],
        sym("any-map"),
        sym("not-map")
      ],
      xaeMakeEnv()
    ))
      ? (
        al_truthy(xaeAssertRun(
          "t18-rec-opt-subpat-absent-nil",
          "(def r2 (v)\n         (match v\n           ((record (:k :opt nil)) 'nil-or-absent)\n           ((record (:k :opt x)) (list 'val x))\n           (_ 'other)))\n       (list (r2 (map)) (r2 (map ':k nil)) (r2 (map ':k 5)) (r2 (map ':k 5 ':b 1)))",
          [sym("nil-or-absent"), sym("nil-or-absent"), [sym("val"), 5n], sym("other")],
          xaeMakeEnv()
        ))
          ? (
            al_truthy(xaeAssertRun(
              "t18-rec-two-phase-no-premature-dflt",
              "(def r3 (v)\n         (match v\n           ((record (:a (record (:x :opt x (error \"should-not-run\")))) (:b \"ok\")) x)\n           ((record (:a _) (:b s)) s)\n           (_ 'miss)))\n       (list (r3 (map ':a (map) ':b \"no\"))\n             (r3 (map ':a (map ':x 9) ':b \"ok\")))",
              ["no", 9n],
              xaeMakeEnv()
            ))
              ? (
                al_truthy(xaeAssertErrMsg(
                  "t18-rec-trapping-dflt-propagates",
                  "(match (map ':a 1)\n         ((record (:a x) (:b :opt y (error \"boom-dflt\"))) (list x y))\n         (_ 'fallback))",
                  "boom-dflt",
                  xaeMakeEnv()
                ))
                  ? (
                    al_truthy(xaeAssertErrMsg(
                      "t18-rec-wildcard-dflt-still-runs",
                      "(match (map ':a 1)\n         ((record (:a _) (:b :opt _ (error \"wild-dflt\"))) 'ok)\n         (_ 'fallback))",
                      "wild-dflt",
                      xaeMakeEnv()
                    ))
                      ? (
                        al_truthy(xaeAssertRun(
                          "t18-rec-dflt-enclosing-scope",
                          "(let ((a 100))\n         (match (map ':a 1)\n           ((record (:a a) (:b :opt b (+ a 5))) (list a b))\n           (_ 'no)))",
                          [1n, 105n],
                          xaeMakeEnv()
                        ))
                          ? xaeAssertRun(
                            "t18-rec-when-guard-fallthrough-and-nested-or",
                            "(def r4 (v)\n         (match v\n           ((record (:a x) (:b :opt y 10)) :when (> (+ x y) 20) (list 'big x y))\n           ((or (record (:a x) &open) (cons x _)) (list 'small x))\n           (_ 'none)))\n       (list (r4 (map ':a 5))\n             (r4 (map ':a 15))\n             (r4 (cons 7 nil)))",
                            [[sym("small"), 5n], [sym("big"), 15n, 10n], [sym("small"), 7n]],
                            xaeMakeEnv()
                          )
                          : null
                      )
                      : null
                  )
                  : null
              )
              : null
          )
          : null
      )
      : null
  );
}

/** Suite 20 part 3: type patterns (: p T) across all Contract Section 3 types, strict bool, aliases, structs, ADTs. */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeTestT18TypePatterns(): unknown {
  return (
    al_truthy(xaeAssertRun(
      "t18-ty-scalars-and-strict-bool",
      "(def ty1 (v)\n         (match v\n           ((: b bool) (list 'bool b))\n           ((: n i64) (list 'i64 n))\n           ((: bi int) (list 'big (> bi 0)))\n           ((: f f64) (list 'f64 f))\n           ((: s str) (list 'str s))\n           ((: q 'ok) 'lit-ok)\n           ((: y sym) (list 'sym y))\n           (_ 'other)))\n       (list (ty1 t) (ty1 nil) (ty1 42)\n             (ty1 (* 1152921504606846976 2))\n             (ty1 1.5) (ty1 \"hi\") (ty1 'ok) (ty1 'foo) (ty1 ':kw))",
      [
        [sym("bool"), true],
        [sym("bool"), null],
        [sym("i64"), 42n],
        [sym("big"), true],
        [sym("f64"), 1.5],
        [sym("str"), "hi"],
        sym("lit-ok"),
        [sym("sym"), sym("foo")],
        [sym("sym"), sym(":kw")]
      ],
      xaeMakeEnv()
    ))
      ? (
        al_truthy(xaeAssertRun(
          "t18-ty-strict-bool-inside-opt-or-record",
          "(def bcheck (v)\n         (match v\n           ((: x (record (:flag bool))) (list 'rec-bool (get x ':flag)))\n           ((: x (or bool str)) (list 'or-bs x))\n           ((: x (? bool)) (list 'opt-b x))\n           (_ 'not-bool)))\n       (list (bcheck (map ':flag t))\n             (bcheck (map ':flag nil))\n             (bcheck (map ':flag 1))\n             (bcheck 1)\n             (bcheck \"ok\")\n             (bcheck t)\n             (bcheck nil))",
          [
            [sym("rec-bool"), true],
            [sym("rec-bool"), null],
            sym("not-bool"),
            sym("not-bool"),
            [sym("or-bs"), "ok"],
            [sym("or-bs"), true],
            [sym("or-bs"), null]
          ],
          xaeMakeEnv()
        ))
          ? (
            al_truthy(xaeAssertRun(
              "t18-ty-sym-rejects-nil-and-containers",
              "(def ccheck (v)\n         (match v\n           ((: _ nil) 'is-nil)\n           ((: s sym) (list 'sym s))\n           ((: xs (list i64)) (list 'list (len xs)))\n           ((: vv (vec i64)) (list 'vec (len vv)))\n           ((: m (map sym i64)) (list 'map (len m)))\n           ((: iv i64-vec) (list 'i64v (i64-vec-len iv)))\n           ((: f fn) 'is-fn)\n           ((: _ any) 'any)))\n       (list (ccheck nil) (ccheck t) (ccheck '(\"not-i64\"))\n             (ccheck #(\"not-i64\")) (ccheck (map \"k\" \"v\"))\n             (ccheck (i64-vec-from-list '(1 2 3)))\n             (ccheck (lambda (x) x))\n             (ccheck 99))",
              [
                sym("is-nil"),
                [sym("sym"), true],
                [sym("list"), 1n],
                [sym("vec"), 1n],
                [sym("map"), 1n],
                [sym("i64v"), 3n],
                sym("is-fn"),
                sym("any")
              ],
              xaeMakeEnv()
            ))
              ? xaeAssertRun(
                "t18-ty-struct-adt-alias-and-nested",
                "(struct Pt (x i64) (y i64))\n       (data Sh (Ci (r i64)) (Sq (s i64)))\n       (type Cfg (record (:k str) (:n :opt i64)))\n       (def scheck (v)\n         (match v\n           ((: (Pt x y) Pt) (+ x y))\n           ((: s Sh) (match s ((Ci r) (* r 10)) ((Sq a) (* a 100))))\n           ((: (record (:k k) (:n :opt n 3)) Cfg) (+ (len k) n))\n           ((: x (or i64 str)) (if (stringp x) (len x) x))\n           (_ -1)))\n       (list (scheck (make-Pt 2 5))\n             (scheck (Ci 3))\n             (scheck (Sq 4))\n             (scheck (map ':k \"ab\"))\n             (scheck (map ':k \"ab\" ':n 10))\n             (scheck (map ':k \"ab\" ':n \"bad\"))\n             (scheck (map ':k \"ab\" ':extra 1))\n             (scheck 8)\n             (scheck \"hello\"))",
                [7n, 30n, 400n, 5n, 12n, -1n, -1n, 8n, 5n],
                xaeMakeEnv()
              )
              : null
          )
          : null
      )
      : null
  );
}

/** Suite 20 part 4: typed matches (nil beside ADT, multi-ADT variants, literal t, untyped fallback preserved). */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeTestT18TypedMatches(): unknown {
  return (
    al_truthy(xaeAssertRun(
      "t18-typed-nil-beside-adt",
      "(data Opt (Some (v i64)) (None))\n       (def unopt (x)\n         (match x\n           (nil -1)\n           (None 0)\n           ((Some v) v)))\n       (list (unopt nil) (unopt (None)) (unopt (Some 42)))",
      [-1n, 0n, 42n],
      xaeMakeEnv()
    ))
      ? (
        al_truthy(xaeAssertErrMsg(
          "t18-typed-nil-beside-adt-fallthrough",
          "(data Opt (Some (v i64)) (None))\n       (match \"bad\"\n         (nil -1)\n         ((Some v) v))",
          "Match failure",
          xaeMakeEnv()
        ))
          ? (
            al_truthy(xaeAssertRun(
              "t18-typed-multi-adt-variants",
              "(data A (A1 (x i64)) (A2))\n       (data B (B1 (y str)) (B2))\n       (def mix (v)\n         (match v\n           ((A1 x) x)\n           (A2 0)\n           ((B1 y) (len y))\n           (B2 -2)))\n       (list (mix (A1 9)) (mix (A2)) (mix (B1 \"abc\")) (mix (B2)))",
              [9n, 0n, 3n, -2n],
              xaeMakeEnv()
            ))
              ? (
                al_truthy(xaeAssertErrMsg(
                  "t18-typed-multi-adt-fallthrough",
                  "(data A (A1 (x i64)))\n       (data B (B1 (y i64)))\n       (match 123 ((A1 x) x) ((B1 y) y))",
                  "Match failure",
                  xaeMakeEnv()
                ))
                  ? xaeAssertRun(
                    "t18-typed-literal-t-not-wildcard-and-untyped-nil",
                    "(def t1 (v)\n         (match v\n           (t 'was-true)\n           ((: n i64) n)\n           (_ 'other)))\n       (def untyped (v) (match v (1 'one) (2 'two)))\n       (list (t1 t) (t1 5) (t1 \"x\") (untyped 99))",
                    [sym("was-true"), 5n, sym("other"), null],
                    xaeMakeEnv()
                  )
                  : null
              )
              : null
          )
          : null
      )
      : null
  );
}

/** Suite 20 part 5: if-some, when-some, if-match, when-match, modules, macros, and reserved-name checks. */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeTestT18BindingForms(): unknown {
  return (
    al_truthy(xaeAssertRun(
      "t18-if-some-and-when-some",
      "(def f1 (a) (if-some (x a) (+ x 1) 0))\n       (def f2 (a) (if-some (x a) (+ x 1)))\n       (def f3 (a b) (if-some ((x a) ((y i64) (if b (+ x b) nil))) (+ x y) -1))\n       (def f4 (a) (when-some (x a) (+ x 10) (* x 2)))\n       (def f5 (a b) (when-some ((x a) (y (+ x b))) (list x y)))\n       (list (f1 5) (f1 nil) (f2 5) (f2 nil)\n             (f3 3 4) (f3 3 nil) (f3 nil 4)\n             (f4 6) (f4 nil) (f5 2 3) (f5 nil 3))",
      [6n, 0n, 6n, null, 10n, -1n, -1n, 12n, null, [2n, 5n], null],
      xaeMakeEnv()
    ))
      ? (
        al_truthy(xaeAssertRun(
          "t18-if-match-and-when-match-scoping",
          "(let ((x 99))\n         (list\n           (if-match (record (:a x)) (map ':a 7) x (+ x 1))\n           (if-match (record (:a x)) (map ':b 7) x (+ x 1))\n           (if-match (: n i64) \"nope\" n)\n           (when-match (record (:a x) (:b :opt y 5)) (map ':a 3) (+ x y))\n           (when-match (record (:a x)) (map ':b 3) (+ x 1))))",
          [7n, 100n, null, 8n, null],
          xaeMakeEnv()
        ))
          ? (
            al_truthy(xaeAssertRun(
              "t18-modules-and-macros-with-t18",
              "(module m\n         (export run)\n         (def dflt-val () 40)\n         (def run (v)\n           (if-some ((m0 v))\n             (if-match (record (:a a) (:b :opt b (dflt-val))) m0\n               (+ a b)\n               -1)\n             -2)))\n       (import m)\n       (defmacro add1 (e) `(+ ,e 1))\n       (list (m/run (map ':a 2))\n             (m/run nil)\n             (match (map ':a 10)\n               ((record (:a x) (:b :opt y (add1 4))) (+ x y))))",
              [42n, -2n, 15n],
              xaeMakeEnv()
            ))
              ? (
                al_truthy(xaeAssertErrMsg(
                  "t18-reserved-defmacro-if-some",
                  "(defmacro if-some (a b) b)",
                  "Cannot define defmacro with reserved name: if-some",
                  xaeMakeEnv()
                ))
                  ? (
                    al_truthy(xaeAssertErrMsg(
                      "t18-reserved-defmacro-when-some",
                      "(defmacro when-some (a b) b)",
                      "Cannot define defmacro with reserved name: when-some",
                      xaeMakeEnv()
                    ))
                      ? (
                        al_truthy(xaeAssertErrMsg(
                          "t18-reserved-defmacro-if-match",
                          "(defmacro if-match (a b) b)",
                          "Cannot define defmacro with reserved name: if-match",
                          xaeMakeEnv()
                        ))
                          ? (
                            al_truthy(xaeAssertErrMsg(
                              "t18-reserved-defmacro-when-match",
                              "(defmacro when-match (a b) b)",
                              "Cannot define defmacro with reserved name: when-match",
                              xaeMakeEnv()
                            ))
                              ? (
                                al_truthy(xaeAssertErrMsg(
                                  "t18-thread-bad-if-some",
                                  "(->> 1 (if-some (x 2)))",
                                  "Invalid ->> step:",
                                  xaeMakeEnv()
                                ))
                                  ? (
                                    al_truthy(xaeAssertErrMsg(
                                      "t18-thread-bad-when-match",
                                      "(->> 1 (when-match _ 2))",
                                      "Invalid ->> step:",
                                      xaeMakeEnv()
                                    ))
                                      ? xaeAssertErrMsg("t18-thread-bad-nil-head", "(->> 1 (nil 2))", "Invalid ->> step:", xaeMakeEnv())
                                      : null
                                  )
                                  : null
                              )
                              : null
                          )
                          : null
                      )
                      : null
                  )
                  : null
              )
              : null
          )
          : null
      )
      : null
  );
}

/** Suite 20 part 6: exact Section 6 diagnostics for record patterns, type patterns, and reserved variants. */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeTestT18DiagnosticsA(): unknown {
  return (
    al_truthy(xaeAssertErrMsg(
      "t18-diag-non-kw-key",
      "(def f (v) (match v ((record (foo x)) x)))",
      "Match error: record pattern key must be a keyword symbol, got foo",
      xaeMakeEnv()
    ))
      ? (
        al_truthy(xaeAssertErrMsg(
          "t18-diag-dup-key",
          "(def f (v) (match v ((record (:a x) (:a y)) x)))",
          "Match error: duplicate record pattern key :a",
          xaeMakeEnv()
        ))
          ? (
            al_truthy(xaeAssertErrMsg(
              "t18-diag-malformed-fpat",
              "(def f (v) (match v ((record (:a :bad x)) x)))",
              "Match error: malformed record field pattern (:a :bad x), expected (:k), (:k p), (:k :opt p) or (:k :opt binder default)",
              xaeMakeEnv()
            ))
              ? (
                al_truthy(xaeAssertErrMsg(
                  "t18-diag-dflt-refutable",
                  "(def f (v) (match v ((record (:a :opt (cons x y) 1)) x)))",
                  "Match error: record pattern default for :a needs a binder or _ (a refutable pattern cannot follow a default)",
                  xaeMakeEnv()
                ))
                  ? (
                    al_truthy(xaeAssertErrMsg(
                      "t18-diag-pun-t",
                      "(def f (v) (match v ((record (:t)) 1)))",
                      "Match error: record pattern pun (:t) cannot bind t; write (:t name)",
                      xaeMakeEnv()
                    ))
                      ? (
                        al_truthy(xaeAssertErrMsg(
                          "t18-diag-pun-nil",
                          "(def f (v) (match v ((record (:nil)) 1)))",
                          "Match error: record pattern pun (:nil) cannot bind nil; write (:nil name)",
                          xaeMakeEnv()
                        ))
                          ? (
                            al_truthy(xaeAssertErrMsg(
                              "t18-diag-dflt-binder-nil",
                              "(def f (v) (match v ((record (:a :opt nil 5)) 1)))",
                              "Match error: record pattern pun (:a :opt nil 5) cannot bind nil; write (:a name)",
                              xaeMakeEnv()
                            ))
                              ? (
                                al_truthy(xaeAssertErrMsg(
                                  "t18-diag-dflt-in-or",
                                  "(def f (v) (match v ((or (record (:a :opt x 1)) (record (:a x))) x)))",
                                  "Match error: record pattern defaults are not allowed inside an or pattern",
                                  xaeMakeEnv()
                                ))
                                  ? (
                                    al_truthy(xaeAssertErrMsg(
                                      "t18-diag-open-not-last",
                                      "(def f (v) (match v ((record &open (:a x)) x)))",
                                      "Match error: &open must end a record pattern",
                                      xaeMakeEnv()
                                    ))
                                      ? (
                                        al_truthy(xaeAssertErrMsg(
                                          "t18-diag-dup-pun-var",
                                          "(def f (v) (match v ((record (:a) (:b a)) a)))",
                                          "Match error: duplicate pattern variable a",
                                          xaeMakeEnv()
                                        ))
                                          ? (
                                            al_truthy(xaeAssertErrMsg(
                                              "t18-diag-pun-nullary-variant",
                                              "(data Sh (Ci (r f64)) (None0)) (def f (r) (match r ((record (:None0)) None0)))",
                                              "Match error: record pattern pun (:none0) names a variant; write (:none0 name)",
                                              xaeMakeEnv()
                                            ))
                                              ? (
                                                al_truthy(xaeAssertErrMsg(
                                                  "t18-diag-pun-bare-nullary-variant",
                                                  "(data Opt (Some i64) None) (def f (r) (match r ((record (:none)) none)))",
                                                  "Match error: record pattern pun (:none) names a variant; write (:none name)",
                                                  xaeMakeEnv()
                                                ))
                                                  ? (
                                                    al_truthy(xaeAssertErrMsg(
                                                      "t18-diag-dflt-binder-variant",
                                                      "(data Opt (Some i64) None) (def f (r) (match r ((record (:x :opt none 0)) 1)))",
                                                      "Match error: record pattern default for :x needs a binder or _ (a variant is not a binder)",
                                                      xaeMakeEnv()
                                                    ))
                                                      ? xaeAssertRun(
                                                        "t18-explicit-binder-for-variant-key-ok",
                                                        "(data Sh (Ci (r f64)) (None0)) (def f (r) (match r ((record (:None0 v)) v))) (f (map ':None0 42))",
                                                        42n,
                                                        xaeMakeEnv()
                                                      )
                                                      : null
                                                  )
                                                  : null
                                              )
                                              : null
                                          )
                                          : null
                                      )
                                      : null
                                  )
                                  : null
                              )
                              : null
                          )
                          : null
                      )
                      : null
                  )
                  : null
              )
              : null
          )
          : null
      )
      : null
  );
}

/** Suite 20 part 7: exact Section 6 diagnostics for type patterns, reserved variants, and binding forms. */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeTestT18DiagnosticsB(): unknown {
  return (
    al_truthy(xaeAssertErrMsg(
      "t18-diag-bad-ty-pat",
      "(def f (v) (match v ((: x) x)))",
      "Match error: type pattern expects (: pattern type), got (: x)",
      xaeMakeEnv()
    ))
      ? (
        al_truthy(xaeAssertErrMsg(
          "t18-diag-unknown-ty",
          "(def f (v) (match v ((: x NoSuchType) x)))",
          "Match error: type pattern cannot test nosuchtype",
          xaeMakeEnv()
        ))
          ? (
            al_truthy(xaeAssertErrMsg(
              "t18-diag-tparam-ty",
              "(def (f a) ((v a)) (match v ((: x a) x)))",
              "Match error: type pattern cannot test a",
              xaeMakeEnv()
            ))
              ? (
                al_truthy(xaeAssertErrMsg(
                  "t18-diag-reserved-var-record",
                  "(data Bad (record (x i64)))",
                  "Data error: reserved variant name record",
                  xaeMakeEnv()
                ))
                  ? (
                    al_truthy(xaeAssertErrMsg(
                      "t18-diag-reserved-var-colon",
                      "(data Bad (: (x i64)))",
                      "Data error: reserved variant name :",
                      xaeMakeEnv()
                    ))
                      ? (
                        al_truthy(xaeAssertErrMsg(
                          "t18-diag-if-some-bad-bnds",
                          "(def f (e) (if-some ((x i64) e) x 0))",
                          "if-some: expected (var expr) or ((var expr) ...) with valid variable symbols",
                          xaeMakeEnv()
                        ))
                          ? (
                            al_truthy(xaeAssertErrMsg(
                              "t18-diag-when-some-bad-bnds",
                              "(def f (e) (when-some (nil e) 1))",
                              "when-some: expected (var expr) or ((var expr) ...) with valid variable symbols",
                              xaeMakeEnv()
                            ))
                              ? (
                                al_truthy(xaeAssertErrMsg(
                                  "t18-diag-if-some-too-many-else",
                                  "(def f (e) (if-some (x e) x 1 2))",
                                  "if-some: expected at most 1 else expression",
                                  xaeMakeEnv()
                                ))
                                  ? (
                                    al_truthy(xaeAssertErrMsg(
                                      "t18-diag-if-match-bad-arity",
                                      "(def f (e) (if-match x e))",
                                      "if-match: expected (if-match pattern expr then [else])",
                                      xaeMakeEnv()
                                    ))
                                      ? xaeAssertErrMsg(
                                        "t18-diag-when-match-bad-arity",
                                        "(def f (e) (when-match x e))",
                                        "when-match: expected (when-match pattern expr body ...)",
                                        xaeMakeEnv()
                                      )
                                      : null
                                  )
                                  : null
                              )
                              : null
                          )
                          : null
                      )
                      : null
                  )
                  : null
              )
              : null
          )
          : null
      )
      : null
  );
}

