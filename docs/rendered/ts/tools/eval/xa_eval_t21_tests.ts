// [Alien pure view (ts) | 5 fns, 0 structs | 5 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const al_truthy = (x: any) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)

/** Suite 22: Wave-T21 Pillar C reference-evaluator tests, split into focused groups below the function cap. */
/** @caps (!io !fs !net !exec !actors !jit !try) */
export function xaeTestT21c(): unknown {
  return (
    al_truthy(xaeTestT21cBuiltinsValues())
      ? (
        al_truthy(xaeTestT21cSigned64AndPrecedence())
          ? (al_truthy(xaeTestT21cGrammarAndDiags()) ? xaeTestT21cGuardsAndNonneg() : null)
          : null
      )
      : null
  );
}

/** Suite 22 part 1: six-family value parity, fresh empty allocations, first-class use, and user shadowing. */
// local
/** @caps (!io !fs !net !exec !actors !jit !try) */
function xaeTestT21cBuiltinsValues(): unknown {
  return (
    al_truthy(xaeAssertRun(
      "t21c-vec-ops-and-fresh",
      "(let* ((a (vec 1 2))\n              (b (vec 3))\n              (ap (vec-append a b))\n              (pu (vec-push ap 4))\n              (su (vec-sub pu 1 3))\n              (tk (vec-take pu 2))\n              (dr (vec-drop pu 2))\n              (tl (vec-tail pu))\n              (e1 (vec-sub a 0 0))\n              (e2 (vec-sub a 0 0))\n              (e3 (vec-append (vec) (vec)))\n              (ap2 (funcall vec-append a b))\n              (pu2 (apply vec-push (list ap2 4))))\n         (list ap pu su tk dr tl pu2 (eq e1 e2) (eq e1 e3) (eq a (vec-sub a 0 2))))",
      [
        [1n, 2n, 3n],
        [1n, 2n, 3n, 4n],
        [2n, 3n],
        [1n, 2n],
        [3n, 4n],
        [2n, 3n, 4n],
        [1n, 2n, 3n, 4n],
        null,
        null,
        null
      ],
      xaeMakeEnv()
    ))
      ? (
        al_truthy(xaeAssertRun(
          "t21c-packed-six-families",
          "(let* ((i64v (vec-push (vec-append (i64-vec-from-list '(10)) (i64-vec-from-list '(20))) 30))\n              (f64v (vec-push (vec-append (f64-vec-from-list '(1.0)) (f64-vec-from-list '(2.5))) 4))\n              (f32v (vec-push (vec-append (f32-vec-from-list '(1.0)) (f32-vec-from-list '(2.0))) 3))\n              (i32v (vec-push (vec-append (i32-vec-from-list '(-5)) (i32-vec-from-list '(7))) 9))\n              (u8v (vec-push (vec-append (u8-vec-from-list '(1 2)) (u8-vec-from-list '(250))) 255))\n              (ei1 (vec-take i64v 0))\n              (ei2 (vec-take i64v 0)))\n         (list (i64-vec-len i64v) (i64-vec-ref (vec-tail i64v) 1)\n               (f64-vec-len f64v) (f64-vec-ref (vec-sub f64v 1 3) 1)\n               (f32-vec-len f32v) (f32-vec-ref (vec-drop f32v 2) 0)\n               (i32-vec-len i32v) (i32-vec-ref (vec-take i32v 2) 0)\n               (u8-vec-len u8v) (u8-vec-ref (vec-sub u8v 2 4) 1)\n               (eq ei1 ei2)))",
          [3n, 30n, 3n, 4.0, 3n, 3.0, 3n, -5n, 4n, 255n, null],
          xaeMakeEnv()
        ))
          ? xaeAssertRun(
            "t21c-shadowing-ok",
            "(def vec-push (a b) (+ a b))\n       (let ((vec-tail (lambda (x) (* x 10))))\n         (list (vec-push 3 4) (vec-tail 5)))",
            [7n, 50n],
            xaeMakeEnv()
          )
          : null
      )
      : null
  );
}

/** Suite 22 part 2: exact signed 64-bit i64-vec lanes and all five error precedence levels. */
// local
/** @caps (!io !fs !net !exec !actors !jit !try) */
function xaeTestT21cSigned64AndPrecedence(): unknown {
  return (
    al_truthy(xaeAssertRun(
      "t21c-signed64-exact-bounds",
      "(let* ((v0 (i64-vec-make 0 0))\n              (v1 (vec-push v0 9223372036854775807))\n              (v2 (vec-push v1 -9223372036854775808))\n              (v3 (vec-append v1 (vec-tail v2))))\n         (list (i64-vec-ref v3 0) (i64-vec-ref v3 1)))",
      [9223372036854775807n, -9223372036854775808n],
      xaeMakeEnv()
    ))
      ? (
        al_truthy(xaeAssertErrMsg(
          "t21c-signed64-hi-rej",
          "(vec-push (i64-vec-make 0 0) 9223372036854775808)",
          "Expected integer",
          xaeMakeEnv()
        ))
          ? (
            al_truthy(xaeAssertErrMsg(
              "t21c-signed64-lo-rej",
              "(vec-push (i64-vec-make 0 0) -9223372036854775809)",
              "Expected integer",
              xaeMakeEnv()
            ))
              ? (
                al_truthy(xaeAssertErrMsg(
                  "t21c-prec1-bad-arg0",
                  "(vec-sub 42 -1 \"bad\")",
                  "Runtime type error",
                  xaeMakeEnv()
                ))
                  ? (
                    al_truthy(xaeAssertErrMsg(
                      "t21c-prec1-raw-struct-not-vec",
                      "(struct Pt (x i64) (y i64)) (vec-tail (make-Pt 1 2))",
                      "Runtime type error",
                      xaeMakeEnv()
                    ))
                      ? (
                        al_truthy(xaeAssertErrMsg(
                          "t21c-prec2-family-mismatch",
                          "(vec-append (vec 1) (i64-vec-make 1 1))",
                          "Runtime type error",
                          xaeMakeEnv()
                        ))
                          ? (
                            al_truthy(xaeAssertErrMsg(
                              "t21c-prec2-sub-hi-before-lo-oob",
                              "(vec-sub (vec 1 2) -1 \"bad\")",
                              "Runtime type error",
                              xaeMakeEnv()
                            ))
                              ? (
                                al_truthy(xaeAssertErrMsg(
                                  "t21c-prec2-bigint-index",
                                  "(vec-take (vec 1 2) 1152921504606846976)",
                                  "Runtime type error",
                                  xaeMakeEnv()
                                ))
                                  ? (
                                    al_truthy(xaeAssertErrMsg(
                                      "t21c-prec3-i32-range",
                                      "(vec-push (i32-vec-make 0 0) 2147483648)",
                                      "i32 element out of range (expected -2147483648..2147483647)",
                                      xaeMakeEnv()
                                    ))
                                      ? (
                                        al_truthy(xaeAssertErrMsg(
                                          "t21c-prec3-u8-range",
                                          "(vec-push (u8-vec-make 0 0) 256)",
                                          "u8 element out of range (expected 0..255)",
                                          xaeMakeEnv()
                                        ))
                                          ? (
                                            al_truthy(xaeAssertErrMsg(
                                              "t21c-prec3-f64-nonnum",
                                              "(vec-push (f64-vec-make 0 0.0) \"no\")",
                                              "expected an f64 value, got string",
                                              xaeMakeEnv()
                                            ))
                                              ? (
                                                al_truthy(xaeAssertErrMsg(
                                                  "t21c-prec3-f32-nonnum",
                                                  "(vec-push (f32-vec-make 0 0.0) \"no\")",
                                                  "Expected integer",
                                                  xaeMakeEnv()
                                                ))
                                                  ? (
                                                    al_truthy(xaeAssertErrMsg(
                                                      "t21c-prec4-sub-neg",
                                                      "(vec-sub (vec 1 2) -1 1)",
                                                      "Index out of bounds",
                                                      xaeMakeEnv()
                                                    ))
                                                      ? (
                                                        al_truthy(xaeAssertErrMsg(
                                                          "t21c-prec4-sub-lo-gt-hi",
                                                          "(vec-sub (vec 1 2) 2 1)",
                                                          "Index out of bounds",
                                                          xaeMakeEnv()
                                                        ))
                                                          ? (
                                                            al_truthy(xaeAssertErrMsg(
                                                              "t21c-prec4-drop-gt-len",
                                                              "(vec-drop (vec 1 2) 3)",
                                                              "Index out of bounds",
                                                              xaeMakeEnv()
                                                            ))
                                                              ? xaeAssertErrMsg("t21c-prec4-tail-empty", "(vec-tail (vec))", "Index out of bounds", xaeMakeEnv())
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
          )
          : null
      )
      : null
  );
}

/** Suite 22 part 3: compound length grammar, budgets, role checks, bar-quoted names, and C1-C3/C7-C9 diagnostics. */
// local
/** @caps (!io !fs !net !exec !actors !jit !try) */
function xaeTestT21cGrammarAndDiags(): unknown {
  return (
    al_truthy(xaeAssertErrMsg(
      "t21c-c1-negative-const",
      "(def f ((v (vec i64 (- 1 2)))) -> i64 0) 0",
      "Type error: length -1 is negative",
      xaeMakeEnv()
    ))
      ? (
        al_truthy(xaeAssertErrMsg(
          "t21c-c2-nonlinear",
          "(def (f M N) ((a (vec i64 M)) (b (vec i64 N)) (c (vec i64 (* M N)))) -> i64 0) 0",
          "Type error: nonlinear length (* m n)",
          xaeMakeEnv()
        ))
          ? (
            al_truthy(xaeAssertErrMsg(
              "t21c-c3-unanchored",
              "(def (f M N) ((c (vec i64 (+ M N)))) -> i64 0) 0",
              "has no guaranteed-present anchor",
              xaeMakeEnv()
            ))
              ? (
                al_truthy(xaeAssertErrMsg(
                  "t21c-c3-nullable-anchor-rej",
                  "(def (f N) ((a (? (vec i64 N))) (b (vec i64 (+ N 1)))) -> i64 0) 0",
                  "has no guaranteed-present anchor",
                  xaeMakeEnv()
                ))
                  ? (
                    al_truthy(xaeAssertErrMsg(
                      "t21c-c7-canon-bound-rej",
                      "(def (f N) ((a (vec i64 N)) (b (vec i64 (* 1048576 (* 2 N))))) -> i64 0) 0",
                      "exceeds the length budget",
                      xaeMakeEnv()
                    ))
                      ? (
                        al_truthy(xaeAssertErrMsg(
                          "t21c-c7-too-many-vars-rej",
                          "(def (f a b c d e g h j k) ((v (vec i64 (+ a b c d e g h (+ j k))))) -> i64 0) 0",
                          "exceeds the length budget",
                          xaeMakeEnv()
                        ))
                          ? (
                            al_truthy(xaeAssertErrMsg(
                              "t21c-c8-bad-op-rej",
                              "(def (f N) ((a (vec i64 N)) (b (vec i64 (/ N 2)))) -> i64 0) 0",
                              "is not a length operator",
                              xaeMakeEnv()
                            ))
                              ? (
                                al_truthy(xaeAssertErrMsg(
                                  "t21c-c9-record-compound-rej",
                                  "(def (f N) ((r (record (:v (vec i64 (+ N 1)))))) -> i64 0) 0",
                                  "Type error: record field length (+ n 1) must be a length variable or a literal",
                                  xaeMakeEnv()
                                ))
                                  ? (
                                    al_truthy(xaeAssertErrMsg(
                                      "t21c-undeclared-cancelled-var",
                                      "(def (f N) ((a (vec i64 N)) (b (vec i64 (+ N (- K K))))) -> i64 0) 0",
                                      "Type error: undeclared length variable k in",
                                      xaeMakeEnv()
                                    ))
                                      ? (
                                        al_truthy(xaeAssertErrMsg(
                                          "t21c-role-clash-compound",
                                          "(def (f N) ((a (vec N N)) (b (vec i64 (+ N 1)))) -> i64 0) 0",
                                          "is used both as a vector length and as a value type",
                                          xaeMakeEnv()
                                        ))
                                          ? (
                                            al_truthy(xaeAssertRun(
                                              "t21c-bar-quoted-name-no-collision",
                                              "(def (f |L:(+ 1 n)|) ((a (vec i64 |L:(+ 1 n)|)) (b (vec i64 (+ |L:(+ 1 n)| 1)))) -> i64 (len b))\n       (f (vec 1 2) (vec 1 2 3))",
                                              3n,
                                              xaeMakeEnv()
                                            ))
                                              ? xaeAssertRun(
                                                "t21c-9term-sum-and-module-ok",
                                                "(module mc\n         (export join9 mk1)\n         (def (join9 a b c d e f g h)\n              ((va (vec i64 a)) (vb (vec i64 b)) (vc (vec i64 c)) (vd (vec i64 d))\n               (ve (vec i64 e)) (vf (vec i64 f)) (vg (vec i64 g)) (vh (vec i64 h))\n               (tot (vec i64 (+ 1 (+ a b c d e f g h))))) -> i64\n           (len tot))\n         (def (mk1 N) ((v (i64-vec N))) -> (i64-vec (+ N 1))\n           (vec-push v 99)))\n       (import mc)\n       (let ((z (vec)) (u (vec 1)))\n         (list (mc/join9 u z z z z z z z (vec 1 2))\n               (i64-vec-ref (mc/mk1 (i64-vec-make 1 7)) 1)))",
                                                [2n, 99n],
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
  );
}

/** Suite 22 part 4: three-phase entry guards, self-anchors, record-field anchors, nullable compounds, and return nonneg. */
// local
/** @caps (!io !fs !net !exec !actors !jit !try) */
function xaeTestT21cGuardsAndNonneg(): unknown {
  return (
    al_truthy(xaeAssertRun(
      "t21c-guard-ok-and-self-anchor",
      "(def (sum-join M N) ((v (&vec i64 (+ M N))) (a (&vec i64 M)) (b (&vec i64 N))) -> (vec i64 (+ M N))\n         (vec-append a b))\n       (def (half-odd N) ((v (vec i64 (+ 1 (* 2 N))))) -> (vec i64 N)\n         (vec-take v (/ (- (len v) 1) 2)))\n       (def (rec-plus1 N) ((r (record (:a (vec i64 N)))) (b (vec i64 (+ N 1)))) -> (vec i64 (+ N 1))\n         b)\n       (def (opt-plus1 N) ((a (vec i64 N)) (b (? (vec i64 (+ N 1))))) -> i64\n         (if (null b) (len a) (len b)))\n       (list (len (sum-join (vec 1 2 3) (vec 1 2) (vec 3)))\n             (len (half-odd (vec 1 2 3 4 5)))\n             (len (rec-plus1 (map ':a (vec 1 2)) (vec 1 2 3)))\n             (opt-plus1 (vec 1 2) nil)\n             (opt-plus1 (vec 1 2) (vec 1 2 3)))",
      [3n, 2n, 3n, 2n, 3n],
      xaeMakeEnv()
    ))
      ? (
        al_truthy(xaeAssertErrMsg(
          "t21c-guard-param-mismatch-trap",
          "(def (f M N) ((a (vec i64 M)) (b (vec i64 N)) (c (vec i64 (+ M N)))) -> i64 1)\n       (f (vec 1 2) (vec 3) (vec 1 2))",
          "Runtime type error",
          xaeMakeEnv()
        ))
          ? (
            al_truthy(xaeAssertErrMsg(
              "t21c-guard-self-anchor-div-trap",
              "(def (f N) ((v (vec i64 (+ 1 (* 2 N))))) -> i64 (len v))\n       (f (vec 1 2 3 4))",
              "Runtime type error",
              xaeMakeEnv()
            ))
              ? (
                al_truthy(xaeAssertErrMsg(
                  "t21c-guard-self-anchor-min-trap",
                  "(def (f N) ((v (vec i64 (+ 2 N)))) -> i64 (len v))\n       (f (vec 1))",
                  "Runtime type error",
                  xaeMakeEnv()
                ))
                  ? (
                    al_truthy(xaeAssertErrMsg(
                      "t21c-guard-rec-anchor-trap",
                      "(def (f N) ((r (record (:a (vec i64 N)))) (b (vec i64 (+ N 1)))) -> i64 (len b))\n       (f (map ':a (vec 1 2)) (vec 1 2))",
                      "Runtime type error",
                      xaeMakeEnv()
                    ))
                      ? (
                        al_truthy(xaeAssertErrMsg(
                          "t21c-guard-nullable-mismatch-trap",
                          "(def (f N) ((a (vec i64 N)) (b (? (vec i64 (+ N 1))))) -> i64 1)\n       (f (vec 1 2) (vec 1 2))",
                          "Runtime type error",
                          xaeMakeEnv()
                        ))
                          ? (
                            al_truthy(xaeAssertErrMsg(
                              "t21c-nullable-param-nonneg-traps-even-on-nil",
                              "(def (f N) ((a (vec i64 N)) (b (? (vec i64 (- N 1))))) -> i64\n         (progn (error \"BODY_RAN\") 0))\n       (f (vec) nil)",
                              "Runtime type error",
                              xaeMakeEnv()
                            ))
                              ? (
                                al_truthy(xaeAssertRun(
                                  "t21c-nullable-param-nonneg-ok-on-nil-when-ge0",
                                  "(def (f N) ((a (vec i64 N)) (b (? (vec i64 (- N 1))))) -> i64\n         (if (null b) (len a) (len b)))\n       (list (f (vec 1) nil) (f (vec 1 2) (vec 9)))",
                                  [1n, 1n],
                                  xaeMakeEnv()
                                ))
                                  ? (
                                    al_truthy(xaeAssertErrMsg(
                                      "t21c-ret-opt-nonneg-traps-before-body",
                                      "(def (f N) ((a (vec i64 N))) -> (? (vec i64 (- N 1)))\n         (progn (error \"BODY_RAN\") nil))\n       (f (vec))",
                                      "Runtime type error",
                                      xaeMakeEnv()
                                    ))
                                      ? (
                                        al_truthy(xaeAssertErrMsg(
                                          "t21c-ret-only-nonneg-traps-before-body",
                                          "(def (my-tail N) ((a (vec i64 N))) -> (vec i64 (- N 1))\n         (progn (error \"BODY_RAN\") (vec-tail a)))\n       (my-tail (vec))",
                                          "Runtime type error",
                                          xaeMakeEnv()
                                        ))
                                          ? (
                                            al_truthy(xaeAssertErrMsg(
                                              "t21c-ret-len-mismatch-trap",
                                              "(def (bad-grow N) ((a (vec i64 N))) -> (vec i64 (+ N 1)) a)\n       (bad-grow (vec 1 2))",
                                              "Runtime type error",
                                              xaeMakeEnv()
                                            ))
                                              ? (
                                                al_truthy(xaeAssertErrMsg(
                                                  "t21c-ret-self-anchor-mismatch-trap",
                                                  "(def (bad-half N) ((v (vec i64 (+ 1 (* 2 N))))) -> (vec i64 N) v)\n       (bad-half (vec 1 2 3))",
                                                  "Runtime type error",
                                                  xaeMakeEnv()
                                                ))
                                                  ? xaeAssertRun(
                                                    "t21c-len-expr-make-ok",
                                                    "(def (zeros N) ((v (i64-vec N))) -> (i64-vec N)\n         (i64-vec-make (len v) 0))\n       (i64-vec-len (zeros (i64-vec-make 4 7)))",
                                                    4n,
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
  );
}

