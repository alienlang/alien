// [Alien pure view (js) | 29 fns, 0 structs | 18 effectful]
// effects: sys-exec=4
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s) => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x) => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_truthy = (x) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x) => (x ? true : null); // Alien predicates return true or null (nil)
const al_eq = (a, b) => (a === b ? true : null); // eq: identity (numbers by value; returns true or null)
function al_equal(a, b) { // equal: structural (NaN != NaN even in shared containers); returns true or null
  if (a === null || typeof a !== "object") return a === b ? true : null;
  if (b === null || typeof b !== "object") return null;
  if (Array.isArray(a) !== Array.isArray(b)) return null;
  if (a instanceof Map && b instanceof Map) return (a.size === b.size && [...a].every(([k, v]) => b.has(k) && al_equal(k, k) === true && al_equal(v, b.get(k)) === true)) ? true : null;
  if (a.constructor !== b.constructor) return null;
  const ka = Object.keys(a), kb = Object.keys(b);
  return (ka.length === kb.length && ka.every((k) => Object.prototype.hasOwnProperty.call(b, k) && al_equal(a[k], b[k]) === true)) ? true : null;
}
const al_wrap = (x) => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/**
 * Byte-exact round-trip assertion: optimize `src` and require both the emitted program text to equal
 * `expected-text` exactly and exactly `rc` verified def rewrites, so preservation and a fired optimization
 * are proven in one check rather than separately.
 */
// local
/** @param {string} name @param {string} src @param {string} expectedText @param {bigint} rc @caps !io @returns {boolean} */
function xaoStT12Roundtrip(name, src, expectedText, rc, laws) {
  const pres = xaoParseLisp(src);
  if ((head(pres) === null)) {
    return xaoStReport(name, null, tail(pres));
  } else {
    const [oforms, _dc, rcnt, vcnt, _on, _nn] = xaoOptimizeProgram(tail(pres), laws, 4n, 250n);
    const out = xaoFormatOut(oforms);
    const pass = (al_equal(out, expectedText) && (al_bool((rcnt === rc)) && al_bool((vcnt === rc))));
    return xaoStReport(
      name,
      pass,
      (out + " (rewritten=" + al_str(rcnt) + " verified=" + al_str(vcnt) + " expected-rewrites=" + al_str(rc) + ")")
    );
  }
}

/**
 * Every needle must appear verbatim in the emitted text; used to pin exact annotation spellings without
 * restating a whole program.
 */
// local
/** @param {string} txt @param {readonly string[]} needles @returns {boolean} */
function xaoStT12AllInP(txt, needles) {
  if ((needles === null)) {
    return true;
  } else if (al_truthy(xaoStrContainsP(txt, head(needles)))) {
    return xaoStT12AllInP(txt, tail(needles));
  } else {
    return null;
  }
}

/**
 * No needle may appear in the emitted text; used to pin spellings the optimizer must never introduce, such as a
 * bare case key silently turned into a quoted one.
 */
// local
/** @param {string} txt @param {readonly string[]} needles @returns {boolean} */
function xaoStT12NoneInP(txt, needles) {
  if ((needles === null)) {
    return true;
  } else if (al_truthy(xaoStrContainsP(txt, head(needles)))) {
    return null;
  } else {
    return xaoStT12NoneInP(txt, tail(needles));
  }
}

/**
 * Spelling assertion over an optimized program: every `present` string must survive verbatim, no `absent`
 * string may appear, and exactly `rc` defs must have been rewritten and verified.
 */
// local
/** @param {string} name @param {string} src @param {readonly string[]} present @param {readonly string[]} absent @param {bigint} rc @caps !io @returns {boolean} */
function xaoStT12TextCheck(name, src, present, absent, rc, laws) {
  const pres = xaoParseLisp(src);
  if ((head(pres) === null)) {
    return xaoStReport(name, null, tail(pres));
  } else {
    const [oforms, _dc, rcnt, vcnt, _on, _nn] = xaoOptimizeProgram(tail(pres), laws, 4n, 250n);
    const out = xaoFormatOut(oforms);
    const pass = (
      al_truthy(xaoStT12AllInP(out, present))
        ? (
          al_truthy(xaoStT12NoneInP(out, absent))
            ? (al_bool((rcnt === rc)) && al_bool((vcnt === rc)))
            : null
        )
        : null
    );
    return xaoStReport(name, pass, (out + " (rewritten=" + al_str(rcnt) + ")"));
  }
}

/**
 * Source of the feature #4 round-trip program: singleton and union aliases, a mixed union, singleton struct and
 * ADT fields, an exhaustive bare-key case, a singleton return type, and one foldable body elsewhere.
 */
// local
/** @returns {string} */
function xaoStT12SymSrc() {
  return ("(type method (or 'get 'post 'put 'delete))\n" + "(type ok 'ok)\n" + "(type mixed (or 'ok str))\n" + "(struct resp (status 'ok) (code i64))\n" + "(data verb (getv (m 'get)) (postv (m 'post)))\n" + "(def code ((m method)) -> i64 (case m ((get) 200) ((post) (fx+ 200 1)) ((put) 200) ((delete) 204)))\n" + "(def ok1 ((x ok)) -> 'ok x)\n" + "(def mixed-id ((x mixed)) -> i64 (fx* (fx+ 1 2) 1))\n");
}

/**
 * Expected emission of the feature #4 program: every singleton type, union and case arm identical, with only the
 * two foldable bodies rewritten.
 */
// local
/** @returns {string} */
function xaoStT12SymExpected() {
  return ("(type method (or 'get 'post 'put 'delete))\n\n" + "(type ok 'ok)\n\n" + "(type mixed (or 'ok str))\n\n" + "(struct resp (status 'ok) (code i64))\n\n" + "(data verb (getv (m 'get)) (postv (m 'post)))\n\n" + "(def code ((m method)) -> i64 (case m ((get) 200) ((post) 201) ((put) 200) ((delete) 204)))\n\n" + "(def ok1 ((x ok)) -> 'ok x)\n\n" + "(def mixed-id ((x mixed)) -> i64 3)\n");
}

/**
 * Feature #4 negatives: a singleton nested in a container, `'nil`, `'t`, a one-arm union and a duplicated union
 * member are all malformed, so the def carrying one is kept verbatim while a sibling def still optimizes.
 */
// local
/** @caps !io @returns {boolean} */
function xaoStT12SymNegatives(laws) {
  return xaoAllPass(
    xaoStCheckProg(
      "t12-sym-nested-vec-kept",
      "(def f ((a (vec 'ok))) -> i64 (fx+ 1 2)) (def g ((x i64)) -> i64 (fx+ 3 4))",
      [
        [
          sym("def"),
          sym("f"),
          [[sym("a"), [sym("vec"), [sym("quote"), sym("ok")]]]],
          sym("->"),
          sym("i64"),
          [sym("fx+"), 1n, 2n]
        ],
        [sym("def"), sym("g"), [[sym("x"), sym("i64")]], sym("->"), sym("i64"), 7n]
      ],
      laws
    ),
    xaoStCheckProg(
      "t12-sym-nested-opt-kept",
      "(def f ((a (? 'ok))) -> i64 (fx+ 1 2)) (def g ((x i64)) -> i64 (fx+ 3 4))",
      [
        [
          sym("def"),
          sym("f"),
          [[sym("a"), [sym("?"), [sym("quote"), sym("ok")]]]],
          sym("->"),
          sym("i64"),
          [sym("fx+"), 1n, 2n]
        ],
        [sym("def"), sym("g"), [[sym("x"), sym("i64")]], sym("->"), sym("i64"), 7n]
      ],
      laws
    ),
    xaoStCheckProg(
      "t12-sym-nested-union-kept",
      "(def f ((a (vec (or 'get 'post)))) -> i64 (fx+ 1 2)) (def g ((x i64)) -> i64 (fx+ 3 4))",
      [
        [
          sym("def"),
          sym("f"),
          [[sym("a"), [sym("vec"), [sym("or"), [sym("quote"), sym("get")], [sym("quote"), sym("post")]]]]],
          sym("->"),
          sym("i64"),
          [sym("fx+"), 1n, 2n]
        ],
        [sym("def"), sym("g"), [[sym("x"), sym("i64")]], sym("->"), sym("i64"), 7n]
      ],
      laws
    ),
    xaoStCheckProg(
      "t12-sym-quoted-nil-t-kept",
      "(def f ((a 'nil)) -> i64 (fx+ 1 2)) (def h ((a 't)) -> i64 (fx+ 1 2)) (def g ((x i64)) -> i64 (fx+ 3 4))",
      [
        [
          sym("def"),
          sym("f"),
          [[sym("a"), [sym("quote"), null]]],
          sym("->"),
          sym("i64"),
          [sym("fx+"), 1n, 2n]
        ],
        [
          sym("def"),
          sym("h"),
          [[sym("a"), [sym("quote"), true]]],
          sym("->"),
          sym("i64"),
          [sym("fx+"), 1n, 2n]
        ],
        [sym("def"), sym("g"), [[sym("x"), sym("i64")]], sym("->"), sym("i64"), 7n]
      ],
      laws
    ),
    xaoStCheckProg(
      "t12-sym-union-arity-dup-kept",
      "(def f ((a (or 'get))) -> i64 (fx+ 1 2)) (def h ((a (or 'get 'get))) -> i64 (fx+ 1 2)) (def g ((x i64)) -> i64 (fx+ 3 4))",
      [
        [
          sym("def"),
          sym("f"),
          [[sym("a"), [sym("or"), [sym("quote"), sym("get")]]]],
          sym("->"),
          sym("i64"),
          [sym("fx+"), 1n, 2n]
        ],
        [
          sym("def"),
          sym("h"),
          [[sym("a"), [sym("or"), [sym("quote"), sym("get")], [sym("quote"), sym("get")]]]],
          sym("->"),
          sym("i64"),
          [sym("fx+"), 1n, 2n]
        ],
        [sym("def"), sym("g"), [[sym("x"), sym("i64")]], sym("->"), sym("i64"), 7n]
      ],
      laws
    )
  );
}

/**
 * Feature #4 grammar acceptance at the type-expression level: singleton literals and closed or mixed unions are
 * types in parameter, return and union positions only, and only a real non-`nil`, non-`t` symbol qualifies.
 */
// local
/** @caps !io @returns {boolean} */
function xaoStT12SymGrammar() {
  return xaoStReport(
    "t12-sym-type-grammar",
    (
      al_truthy(xaoTypeExprPWith([sym("quote"), sym("ok")], null, null))
        ? (
          al_truthy(xaoTypeExprPWith([sym("or"), [sym("quote"), sym("get")], [sym("quote"), sym("post")]], null, null))
            ? (
              al_truthy(xaoTypeExprPWith(
                [
                  sym("or"),
                  [sym("quote"), sym("get")],
                  [sym("quote"), sym("post")],
                  [sym("quote"), sym("put")],
                  [sym("quote"), sym("delete")]
                ],
                null,
                null
              ))
                ? (
                  al_truthy(xaoTypeExprPWith([sym("or"), [sym("quote"), sym("ok")], sym("str")], null, null))
                    ? (
                      al_truthy(xaoTypeExprPWith([sym("or"), [sym("or"), sym("i64"), sym("str")], sym("bool")], null, null))
                        ? (
                          al_bool((xaoTypeExprPWith([sym("quote"), null], null, true) === null)) &&
                          (
                            al_bool((xaoTypeExprPWith([sym("quote"), true], null, true) === null)) &&
                            (
                              al_bool((xaoTypeExprPWith([sym("quote"), 3n], null, true) === null)) &&
                              (
                                al_bool((xaoTypeExprPWith([sym("quote"), "s"], null, true) === null)) &&
                                (
                                  al_bool((xaoTypeExprPWith([sym("quote"), [sym("a"), sym("b")]], null, true) === null)) &&
                                  (
                                    al_bool((xaoTypeExprPWith([sym("quote"), stringToSymbol("")], null, true) === null)) &&
                                    (
                                      al_bool((xaoTypeExprPWith([sym("or"), [sym("quote"), sym("get")]], null, true) === null)) &&
                                      (
                                        al_bool((xaoTypeExprPWith([sym("or"), [sym("quote"), sym("get")], [sym("quote"), sym("get")]], null, true) === null)) &&
                                        (
                                          al_bool((xaoTypeExprPWith([sym("vec"), [sym("quote"), sym("ok")]], null, true) === null)) &&
                                          (
                                            al_bool((xaoTypeExprPWith([sym("map"), sym("str"), [sym("quote"), sym("ok")]], null, true) === null)) &&
                                            (
                                              al_bool((xaoTypeExprPWith([sym("?"), [sym("quote"), sym("ok")]], null, true) === null)) &&
                                              (
                                                al_bool((xaoTypeExprPWith([sym("list"), [sym("quote"), sym("ok")]], null, true) === null)) &&
                                                (
                                                  al_bool((xaoTypeExprPWith(
                                                    [sym("vec"), [sym("or"), [sym("quote"), sym("get")], [sym("quote"), sym("post")]]],
                                                    null,
                                                    true
                                                  ) === null)) &&
                                                  (
                                                    al_bool((xaoTypeExprPWith(
                                                      [sym("or"), [sym("or"), [sym("quote"), sym("get")], [sym("quote"), sym("post")]], sym("str")],
                                                      null,
                                                      true
                                                    ) === null)) &&
                                                    (
                                                      al_bool((xaoTypeExprPWith(
                                                        [
                                                          sym("or"),
                                                          [sym("or"), [sym("quote"), sym("get")], [sym("quote"), sym("post")]],
                                                          [sym("quote"), sym("put")]
                                                        ],
                                                        null,
                                                        true
                                                      ) === null)) &&
                                                      al_bool((xaoTypeExprPWith(
                                                        [
                                                          sym("or"),
                                                          [sym("or"), [sym("quote"), sym("get")], [sym("quote"), sym("post")]],
                                                          [sym("quote"), sym("get")]
                                                        ],
                                                        null,
                                                        true
                                                      ) === null))
                                                    )
                                                  )
                                                )
                                              )
                                            )
                                          )
                                        )
                                      )
                                    )
                                  )
                                )
                              )
                            )
                          )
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
    ),
    "singleton symbol types accepted in type positions, rejected nested and for non-symbol quotes"
  );
}

/**
 * Wave-T12 #4: singleton symbol literal types, closed and mixed unions, and `case` arms over them survive
 * optimization untouched while unrelated bodies in the same source are still folded.
 */
/** @caps !io @returns {boolean} */
function xaoStTestT12SymbolTypes(laws) {
  return xaoAllPass(
    xaoStT12Roundtrip("t12-sym-type-roundtrip", xaoStT12SymSrc(), xaoStT12SymExpected(), 2n, laws),
    xaoStT12TextCheck("t12-case-keys-bare-vs-quoted", "(def pick ((m sym)) -> i64 (case m ((get) (fx+ 100 1)) (('get) (fx+ 200 2)) ((post put) 3) (t (fx+ 0 0))))", ["(case m ((get) 101) (('get) 202) ((post put) 3) (t 0))"], ["(('get) 101)", "((get) 202)", "((quote get) 101)"], 1n, laws),
    xaoStT12TextCheck("t12-case-arms-order-kept", "(def code ((m (or 'get 'post 'put 'delete))) -> i64 (case m ((get) (fx* 100 2)) ((post) 201) ((put) 200) ((delete) (fx+ 200 4))))", [
      "((m (or 'get 'post 'put 'delete)))",
      "(case m ((get) 200) ((post) 201) ((put) 200) ((delete) 204))"
    ], ["((get post)", "((post) 200)"], 1n, laws),
    xaoStT12SymNegatives(laws),
    xaoStT12SymGrammar()
  );
}

/**
 * Source of the feature #5 round-trip program: all six length-indexed families and their `!`-unique spellings
 * carrying a symbolic length, a length-preserving return type, and two foldable bodies.
 */
// local
/** @returns {string} */
function xaoStT12VlenSrc() {
  return ("(def (dot n) ((a (f64-vec n)) (b (f64-vec n))) -> f64 (f64-vec-ref a 0))\n" + "(def (at2 n) ((a (i64-vec n)) (b (i64-vec n)) (i i64)) -> i64 (i64-vec-ref b i))\n" + "(def (copyv n) ((a (i64-vec n))) -> (i64-vec n) a)\n" + "(def (gen e n) ((a (vec e n))) -> (vec e n) a)\n" + "(def (packs n) ((a (u8-vec n)) (b (!u8-vec n)) (c (i32-vec n)) (d (f32-vec n)) (g (!f64-vec n)) (h (!vec i64 n))) -> i64 (fx* (fx+ 1 2) 7))\n" + "(def lits ((a (i64-vec 4)) (b (f64-vec 8))) -> i64 (fx+ 10 0))\n");
}

/**
 * Expected emission of the feature #5 program: every symbolic length parameter still in its slot, never dropped
 * and never erased to the unindexed form, with only the two foldable bodies rewritten.
 */
// local
/** @returns {string} */
function xaoStT12VlenExpected() {
  return ("(def (dot n) ((a (f64-vec n)) (b (f64-vec n))) -> f64 (f64-vec-ref a 0))\n\n" + "(def (at2 n) ((a (i64-vec n)) (b (i64-vec n)) (i i64)) -> i64 (i64-vec-ref b i))\n\n" + "(def (copyv n) ((a (i64-vec n))) -> (i64-vec n) a)\n\n" + "(def (gen e n) ((a (vec e n))) -> (vec e n) a)\n\n" + "(def (packs n) ((a (u8-vec n)) (b (!u8-vec n)) (c (i32-vec n)) (d (f32-vec n)) (g (!f64-vec n)) (h (!vec i64 n))) -> i64 21)\n\n" + "(def lits ((a (i64-vec 4)) (b (f64-vec 8))) -> i64 10)\n");
}

/**
 * Feature #5 negatives: a free length symbol and a binder used as both element type and length are malformed, so
 * the def is kept verbatim; literal lengths and their existing bounds keep today's behaviour.
 */
// local
/** @caps !io @returns {boolean} */
function xaoStT12VlenNegatives(laws) {
  return xaoAllPass(
    xaoStCheckProg(
      "t12-vlen-free-symbol-kept",
      "(def f ((a (i64-vec m))) -> i64 (fx+ 1 2)) (def g ((x i64)) -> i64 (fx+ 3 4))",
      [
        [
          sym("def"),
          sym("f"),
          [[sym("a"), [sym("i64-vec"), sym("m")]]],
          sym("->"),
          sym("i64"),
          [sym("fx+"), 1n, 2n]
        ],
        [sym("def"), sym("g"), [[sym("x"), sym("i64")]], sym("->"), sym("i64"), 7n]
      ],
      laws
    ),
    xaoStCheckProg(
      "t12-vlen-elem-len-clash-kept",
      "(def (f n) ((a (vec n n))) -> i64 (fx+ 1 2)) (def g ((x i64)) -> i64 (fx+ 3 4))",
      [
        [
          sym("def"),
          [sym("f"), sym("n")],
          [[sym("a"), [sym("vec"), sym("n"), sym("n")]]],
          sym("->"),
          sym("i64"),
          [sym("fx+"), 1n, 2n]
        ],
        [sym("def"), sym("g"), [[sym("x"), sym("i64")]], sym("->"), sym("i64"), 7n]
      ],
      laws
    ),
    xaoStReport(
      "t12-vlen-literal-unchanged",
      (
        al_truthy(xaoTypeExprPWith([sym("i64-vec"), 0n], null, null))
          ? (
            al_truthy(xaoTypeExprPWith([sym("i64-vec"), 1048576n], null, null))
              ? (
                al_truthy(xaoTypeExprPWith([sym("vec"), sym("i64"), 4n], null, null))
                  ? (
                    al_bool((xaoTypeExprPWith([sym("i64-vec"), 1048577n], null, true) === null)) &&
                    (
                      al_bool((xaoTypeExprPWith([sym("i64-vec"), -1n], null, true) === null)) &&
                      al_bool((xaoTypeExprPWith([sym("i64-vec"), f64("4.0")], null, true) === null))
                    )
                  )
                  : null
              )
              : null
          )
          : null
      ),
      "literal length indexes and their 0..1048576 bound unchanged"
    )
  );
}

/**
 * Wave-T12 #5: a symbolic length parameter bound by a generic header is accepted in every length-indexed family
 * and preserved exactly, while a free or doubly-bound symbol still fails closed.
 */
/** @caps !io @returns {boolean} */
function xaoStTestT12LengthVars(laws) {
  const tpN = mapPut(mapPut(new Map(), "n", true), "e", true);
  return xaoAllPass(
    xaoStT12Roundtrip("t12-vlen-roundtrip", xaoStT12VlenSrc(), xaoStT12VlenExpected(), 2n, laws),
    xaoStReport(
      "t12-vlen-grammar",
      (
        al_truthy(xaoProperListAllP(
          [
            [sym("i64-vec"), sym("n")],
            [sym("!i64-vec"), sym("n")],
            [sym("f64-vec"), sym("n")],
            [sym("!f64-vec"), sym("n")],
            [sym("f32-vec"), sym("n")],
            [sym("!f32-vec"), sym("n")],
            [sym("i32-vec"), sym("n")],
            [sym("!i32-vec"), sym("n")],
            [sym("u8-vec"), sym("n")],
            [sym("!u8-vec"), sym("n")],
            [sym("vec"), sym("i64"), sym("n")],
            [sym("vec"), sym("e"), sym("n")],
            [sym("!vec"), sym("i64"), sym("n")]
          ],
          ((ty) => {
            return xaoTypeExprPWith(ty, tpN, null);
          })
        ))
          ? xaoProperListAllP(
            [
              [sym("i64-vec"), sym("m")],
              [sym("f64-vec"), sym("m")],
              [sym("vec"), sym("i64"), sym("m")],
              [sym("!vec"), sym("i64"), sym("m")],
              [sym("vec"), sym("n"), sym("n")],
              [sym("vec"), sym("e"), sym("e")]
            ],
            ((ty) => {
              return al_bool((xaoTypeExprPWith(ty, tpN, true) === null));
            })
          )
          : null
      ),
      "symbolic lengths accepted only for header-bound binders, never free, never dual-purpose"
    ),
    xaoStT12VlenNegatives(laws)
  );
}

/**
 * Source of the feature #6 round-trip program: single and multi-predicate refined aliases, a chained alias, a
 * refined string alias, refined struct and ADT fields, an inline refined field, and one foldable body.
 */
// local
/** @returns {string} */
function xaoStT12RefineSrc() {
  return ("(type port (i64 p (and (>= p 1) (<= p 65535))))\n" + "(type port2 (i64 p (>= p 1) (<= p 65535)))\n" + "(type privport (port p (<= p 1023)))\n" + "(type nonemptystr (str s (> (string-length s) 0)))\n" + "(struct endpoint (host nonemptystr) (port port))\n" + "(struct interval (lo i64) (hi (i64 h (>= h 0))))\n" + "(data bounds (range (lo port) (hi port)))\n" + "(def usei ((x i64) (y i64)) -> i64 (fx* (fx+ 1 2) x))\n");
}

/**
 * Expected emission of the feature #6 program: every predicate kept in its original order and shape, the
 * multi-predicate list never folded into a different form, with only the foldable body rewritten.
 */
// local
/** @returns {string} */
function xaoStT12RefineExpected() {
  return ("(type port (i64 p (and (>= p 1) (<= p 65535))))\n\n" + "(type port2 (i64 p (>= p 1) (<= p 65535)))\n\n" + "(type privport (port p (<= p 1023)))\n\n" + "(type nonemptystr (str s (> (string-length s) 0)))\n\n" + "(struct endpoint (host nonemptystr) (port port))\n\n" + "(struct interval (lo i64) (hi (i64 h (>= h 0))))\n\n" + "(data bounds (range (lo port) (hi port)))\n\n" + "(def usei ((x i64) (y i64)) -> i64 (fx* 3 x))\n");
}

/**
 * Feature #6 negatives: a predicate-less alias and an alias cycle are malformed declarations, so the whole
 * program is kept verbatim, and a refined alias nested in a container still fails closed per def.
 */
// local
/** @caps !io @returns {boolean} */
function xaoStT12RefineNegatives(laws) {
  return xaoAllPass(
    xaoStCheckProg(
      "t12-refine-zero-pred-kept",
      "(type bad (i64 p)) (def g ((x i64)) -> i64 (fx+ 3 4))",
      [
        [sym("type"), sym("bad"), [sym("i64"), sym("p")]],
        [sym("def"), sym("g"), [[sym("x"), sym("i64")]], sym("->"), sym("i64"), [sym("fx+"), 3n, 4n]]
      ],
      laws
    ),
    xaoStCheckProg(
      "t12-refine-alias-cycle-kept",
      "(type a (b p (>= p 1))) (type b (a p (>= p 2))) (def g ((x i64)) -> i64 (fx+ 3 4))",
      [
        [sym("type"), sym("a"), [sym("b"), sym("p"), [sym(">="), sym("p"), 1n]]],
        [sym("type"), sym("b"), [sym("a"), sym("p"), [sym(">="), sym("p"), 2n]]],
        [sym("def"), sym("g"), [[sym("x"), sym("i64")]], sym("->"), sym("i64"), [sym("fx+"), 3n, 4n]]
      ],
      laws
    ),
    xaoStCheckProg(
      "t12-refine-nested-kept",
      "(type port (i64 p (>= p 1))) (def f ((a (? port))) -> i64 (fx+ 1 2)) (def g ((x i64)) -> i64 (fx+ 3 4))",
      [
        [sym("type"), sym("port"), [sym("i64"), sym("p"), [sym(">="), sym("p"), 1n]]],
        [
          sym("def"),
          sym("f"),
          [[sym("a"), [sym("?"), sym("port")]]],
          sym("->"),
          sym("i64"),
          [sym("fx+"), 1n, 2n]
        ],
        [sym("def"), sym("g"), [[sym("x"), sym("i64")]], sym("->"), sym("i64"), 7n]
      ],
      laws
    )
  );
}

/**
 * Wave-T12 #6: refinement type aliases and inline refined struct or ADT fields are accepted and emitted back with
 * every predicate intact, while the existing inline parameter and return refinements keep working as before.
 */
/** @caps !io @returns {boolean} */
function xaoStTestT12Refinements(laws) {
  return xaoAllPass(
    xaoStT12Roundtrip("t12-refine-roundtrip", xaoStT12RefineSrc(), xaoStT12RefineExpected(), 1n, laws),
    xaoStT12TextCheck("t12-refine-inline-param-unchanged", "(def f ((x i64 (> x 0)) (y i64)) -> (i64 (> result 0)) (fx+ (fx* 2 3) x))", ["(def f ((x i64 (> x 0)) (y i64)) -> (i64 (> result 0)) (fx+ 6 x))"], null, 1n, laws),
    xaoStReport(
      "t12-refine-grammar",
      (
        al_truthy(xaoTypeExprPWith([sym("i64"), sym("p"), [sym(">="), sym("p"), 1n]], null, null))
          ? (
            al_truthy(xaoTypeExprPWith(
              [sym("i64"), sym("p"), [sym("and"), [sym(">="), sym("p"), 1n], [sym("<="), sym("p"), 65535n]]],
              null,
              null
            ))
              ? (
                al_truthy(xaoTypeExprPWith(
                  [sym("i64"), sym("p"), [sym(">="), sym("p"), 1n], [sym("<="), sym("p"), 65535n]],
                  null,
                  null
                ))
                  ? (
                    al_truthy(xaoTypeExprPWith(
                      [sym("str"), sym("s"), [sym(">"), [sym("string-length"), sym("s")], 0n]],
                      null,
                      null
                    ))
                      ? (
                        al_bool((xaoTypeExprPWith([sym("i64"), sym("p")], null, true) === null)) &&
                        (
                          al_bool((xaoTypeExprPWith([sym("i64"), sym("i64"), [sym(">="), sym("i64"), 1n]], null, true) === null)) &&
                          (
                            al_bool((xaoTypeExprPWith([sym("i64"), true, [sym(">="), true, 1n]], null, true) === null)) &&
                            (
                              al_bool((xaoTypeExprPWith([sym("i64"), sym("p"), 7n], null, true) === null)) &&
                              (
                                al_bool((xaoTypeExprPWith([sym("?"), [sym("i64"), sym("p"), [sym(">="), sym("p"), 1n]]], null, true) === null)) &&
                                al_bool((xaoTypeExprPWith([sym("vec"), [sym("i64"), sym("p"), [sym(">="), sym("p"), 1n]]], null, true) === null))
                              )
                            )
                          )
                        )
                      )
                      : null
                  )
                  : null
              )
              : null
          )
          : null
      ),
      "refinement shapes accepted in declaration positions, rejected nested and without a predicate"
    ),
    xaoStT12RefineNegatives(laws)
  );
}

/**
 * Wave-T12 adversarial review regressions: every finding of the independent audit of the first T12 commit is
 * pinned here, so an accepted new form can never reopen an `int`/`num` fail-closed guard, fabricate a struct
 * accessor name, widen the refinement reading, or bypass the nested-singleton rejection in return position.
 */
/** @caps !io @returns {boolean} */
function xaoStTestT12Review(laws) {
  return xaoAllPass(
    xaoStCheckProg(
      "t12-refine-int-num-fail-closed",
      "(type PosInt (int p (>= p 0))) (def f ((x (int p (>= p 0)))) -> i64 (fx* (fx+ x 1) 8)) (def g ((x PosInt)) -> i64 (fx* (fx+ x 1) 8)) (def h ((x i64)) -> i64 (fx* (fx+ x 1) 8))",
      [
        [sym("type"), sym("posint"), [sym("int"), sym("p"), [sym(">="), sym("p"), 0n]]],
        [
          sym("def"),
          sym("f"),
          [[sym("x"), [sym("int"), sym("p"), [sym(">="), sym("p"), 0n]]]],
          sym("->"),
          sym("i64"),
          [sym("fx*"), [sym("fx+"), sym("x"), 1n], 8n]
        ],
        [
          sym("def"),
          sym("g"),
          [[sym("x"), sym("posint")]],
          sym("->"),
          sym("i64"),
          [sym("fx*"), [sym("fx+"), sym("x"), 1n], 8n]
        ],
        [
          sym("def"),
          sym("h"),
          [[sym("x"), sym("i64")]],
          sym("->"),
          sym("i64"),
          [sym("fxshl"), [sym("fx+"), sym("x"), 1n], 3n]
        ]
      ],
      laws
    ),
    xaoStReport(
      "t12-declared-kind-through-refinement",
      (
        al_eq(xaoDeclaredTypeKind([sym("int"), sym("p"), [sym(">="), sym("p"), 0n]]), sym("exact-int")) &&
        (
          al_eq(xaoDeclaredTypeKind([sym("integer"), sym("p"), [sym(">="), sym("p"), 0n]]), sym("exact-int")) &&
          (
            al_eq(xaoDeclaredTypeKind([sym("num"), sym("p"), [sym(">="), sym("p"), 0n]]), sym("num")) &&
            (
              al_eq(xaoDeclaredTypeKind([sym("number"), sym("p"), [sym(">="), sym("p"), 0n]]), sym("num")) &&
              (
                al_bool((xaoDeclaredTypeKind([sym("i64"), sym("p"), [sym(">="), sym("p"), 0n]]) === null)) &&
                (
                  al_eq(xaoDeclaredTypeKindAl(sym("myint"), mapPut(new Map(), "myint", [sym("alias"), null, sym("int")])), sym("exact-int")) &&
                  al_bool((xaoDeclaredTypeKindAl(sym("myi64"), mapPut(new Map(), "myi64", [sym("alias"), null, sym("i64")])) === null))
                )
              )
            )
          )
        )
      ),
      "int and num keep their fail-closed kind through a refinement base and through a declared alias"
    ),
    xaoStCheckProg(
      "t12-struct-alias-accessor-not-total",
      "(type Port (i64 p (>= p 1))) (struct S (p Port)) (def bad () (if s-port 1 1)) (def real () (if s-p 1 1))",
      [
        [sym("type"), sym("port"), [sym("i64"), sym("p"), [sym(">="), sym("p"), 1n]]],
        [sym("struct"), sym("s"), [sym("p"), sym("port")]],
        [sym("def"), sym("bad"), null, [sym("if"), sym("s-port"), 1n, 1n]],
        [sym("def"), sym("real"), null, 1n]
      ],
      laws
    ),
    xaoStCheckProg(
      "t12-refine-head-not-an-expression",
      "(def g1 ((x (MyType a (!vec i64)))) -> i64 (fx+ 1 2)) (def g2 ((x (if p (> p 0)))) -> i64 (fx+ 1 2)) (def g3 ((x (fx+ p (> p 0)))) -> i64 (fx+ 1 2)) (def g4 ((x i64)) -> i64 (fx+ 3 4))",
      [
        [
          sym("def"),
          sym("g1"),
          [[sym("x"), [sym("mytype"), sym("a"), [sym("!vec"), sym("i64")]]]],
          sym("->"),
          sym("i64"),
          [sym("fx+"), 1n, 2n]
        ],
        [
          sym("def"),
          sym("g2"),
          [[sym("x"), [sym("if"), sym("p"), [sym(">"), sym("p"), 0n]]]],
          sym("->"),
          sym("i64"),
          [sym("fx+"), 1n, 2n]
        ],
        [
          sym("def"),
          sym("g3"),
          [[sym("x"), [sym("fx+"), sym("p"), [sym(">"), sym("p"), 0n]]]],
          sym("->"),
          sym("i64"),
          [sym("fx+"), 1n, 2n]
        ],
        [sym("def"), sym("g4"), [[sym("x"), sym("i64")]], sym("->"), sym("i64"), 7n]
      ],
      laws
    ),
    xaoStCheckProg(
      "t12-sym-nested-in-return-kept",
      "(def r1 ((x i64)) -> (vec (or 'get 'post)) (fx+ 1 2)) (def r2 ((x i64)) -> (i64-vec 'ok) (fx+ 1 2)) (def ok1 ((x i64)) -> (or 'get 'post) (fx+ 1 2)) (def ok2 ((x i64)) -> (i64 (> result 0)) (fx+ 1 2))",
      [
        [
          sym("def"),
          sym("r1"),
          [[sym("x"), sym("i64")]],
          sym("->"),
          [sym("vec"), [sym("or"), [sym("quote"), sym("get")], [sym("quote"), sym("post")]]],
          [sym("fx+"), 1n, 2n]
        ],
        [
          sym("def"),
          sym("r2"),
          [[sym("x"), sym("i64")]],
          sym("->"),
          [sym("i64-vec"), [sym("quote"), sym("ok")]],
          [sym("fx+"), 1n, 2n]
        ],
        [
          sym("def"),
          sym("ok1"),
          [[sym("x"), sym("i64")]],
          sym("->"),
          [sym("or"), [sym("quote"), sym("get")], [sym("quote"), sym("post")]],
          3n
        ],
        [
          sym("def"),
          sym("ok2"),
          [[sym("x"), sym("i64")]],
          sym("->"),
          [sym("i64"), [sym(">"), sym("result"), 0n]],
          3n
        ]
      ],
      laws
    ),
    xaoStCheckProg(
      "t12-refine-container-base-accepted",
      "(type NonEmptyList (list xs (> (len xs) 0))) (type NonEmptyIVec (i64-vec v (> (i64-vec-len v) 0))) (def use ((x i64)) -> i64 (fx* (fx+ 1 2) x))",
      [
        [
          sym("type"),
          sym("nonemptylist"),
          [sym("list"), sym("xs"), [sym(">"), [sym("len"), sym("xs")], 0n]]
        ],
        [
          sym("type"),
          sym("nonemptyivec"),
          [sym("i64-vec"), sym("v"), [sym(">"), [sym("i64-vec-len"), sym("v")], 0n]]
        ],
        [
          sym("def"),
          sym("use"),
          [[sym("x"), sym("i64")]],
          sym("->"),
          sym("i64"),
          [sym("fx*"), 3n, sym("x")]
        ]
      ],
      laws
    ),
    xaoStCheckProg(
      "t12-vlen-elem-clash-kept",
      "(def (f N) ((a (i64-vec N)) (b N)) -> i64 (fx+ 1 2)) (def (g N) ((a (vec (list N) N))) -> i64 (fx+ 1 2)) (def (h N) ((a (i64-vec N)) (b (map str N))) -> i64 (fx+ 1 2)) (def (i N) ((a (i64-vec N)) (b (fn (N) i64))) -> i64 (fx+ 1 2)) (def (j N) ((a (i64-vec N))) -> N (fx+ 1 2)) (def (k N) ((a (i64-vec N))) -> i64 (fx+ 1 2))",
      [
        [
          sym("def"),
          [sym("f"), sym("n")],
          [[sym("a"), [sym("i64-vec"), sym("n")]], [sym("b"), sym("n")]],
          sym("->"),
          sym("i64"),
          [sym("fx+"), 1n, 2n]
        ],
        [
          sym("def"),
          [sym("g"), sym("n")],
          [[sym("a"), [sym("vec"), [sym("list"), sym("n")], sym("n")]]],
          sym("->"),
          sym("i64"),
          [sym("fx+"), 1n, 2n]
        ],
        [
          sym("def"),
          [sym("h"), sym("n")],
          [[sym("a"), [sym("i64-vec"), sym("n")]], [sym("b"), [sym("map"), sym("str"), sym("n")]]],
          sym("->"),
          sym("i64"),
          [sym("fx+"), 1n, 2n]
        ],
        [
          sym("def"),
          [sym("i"), sym("n")],
          [[sym("a"), [sym("i64-vec"), sym("n")]], [sym("b"), [sym("fn"), [sym("n")], sym("i64")]]],
          sym("->"),
          sym("i64"),
          [sym("fx+"), 1n, 2n]
        ],
        [
          sym("def"),
          [sym("j"), sym("n")],
          [[sym("a"), [sym("i64-vec"), sym("n")]]],
          sym("->"),
          sym("n"),
          [sym("fx+"), 1n, 2n]
        ],
        [
          sym("def"),
          [sym("k"), sym("n")],
          [[sym("a"), [sym("i64-vec"), sym("n")]]],
          sym("->"),
          sym("i64"),
          3n
        ]
      ],
      laws
    ),
    xaoStCheckProg(
      "t12-vlen-clash-through-alias-kept",
      "(type (VN k) (i64-vec k)) (def (o N) ((a (VN N)) (b N)) -> i64 (fx+ 1 2)) (def (p N) ((a (VN N)) (b (VN N))) -> i64 (fx+ 1 2))",
      [
        [sym("type"), [sym("vn"), sym("k")], [sym("i64-vec"), sym("k")]],
        [
          sym("def"),
          [sym("o"), sym("n")],
          [[sym("a"), [sym("vn"), sym("n")]], [sym("b"), sym("n")]],
          sym("->"),
          sym("i64"),
          [sym("fx+"), 1n, 2n]
        ],
        [
          sym("def"),
          [sym("p"), sym("n")],
          [[sym("a"), [sym("vn"), sym("n")]], [sym("b"), [sym("vn"), sym("n")]]],
          sym("->"),
          sym("i64"),
          3n
        ]
      ],
      laws
    ),
    xaoStTestT12BinderShadow(laws)
  );
}

/**
 * Merge-review Tools-MEDIUM-2: the reader folds symbol case, so `(type P (int p (>= p 0)))` writes a refinement
 * whose binder IS the alias being declared. That spelling is legal (the binder shadows the alias inside the
 * predicate), and misreading it as a malformed applied type used to make alien-opt a whole-program no-op. Pinned
 * here with the shadowing rules it must NOT relax and with the per-def `int` protection it must NOT lose.
 */
// local
/** @caps !io @returns {boolean} */
function xaoStTestT12BinderShadow(laws) {
  return xaoAllPass(
    xaoStCheckProg(
      "t12-refine-binder-shadows-own-alias",
      "(type P (int p (>= p 0))) (def g ((x P)) -> i64 (fx* (fx+ x 1) 8)) (def h ((x i64)) -> i64 (fx* (fx+ x 1) 8))",
      [
        [sym("type"), sym("p"), [sym("int"), sym("p"), [sym(">="), sym("p"), 0n]]],
        [
          sym("def"),
          sym("g"),
          [[sym("x"), sym("p")]],
          sym("->"),
          sym("i64"),
          [sym("fx*"), [sym("fx+"), sym("x"), 1n], 8n]
        ],
        [
          sym("def"),
          sym("h"),
          [[sym("x"), sym("i64")]],
          sym("->"),
          sym("i64"),
          [sym("fxshl"), [sym("fx+"), sym("x"), 1n], 3n]
        ]
      ],
      laws
    ),
    xaoStCheckProg(
      "t12-refine-binder-shadows-own-alias-in-module",
      "(module m (export P) (type P (i64 p (>= p 1))) (def pid ((x P)) -> i64 (fx* (fx+ x 1) 8))) (def h ((x i64)) -> i64 (fx* (fx+ x 1) 8))",
      [
        [
          sym("module"),
          sym("m"),
          [sym("export"), sym("p")],
          [sym("type"), sym("p"), [sym("i64"), sym("p"), [sym(">="), sym("p"), 1n]]],
          [
            sym("def"),
            sym("pid"),
            [[sym("x"), sym("p")]],
            sym("->"),
            sym("i64"),
            [sym("fxshl"), [sym("fx+"), sym("x"), 1n], 3n]
          ]
        ],
        [
          sym("def"),
          sym("h"),
          [[sym("x"), sym("i64")]],
          sym("->"),
          sym("i64"),
          [sym("fxshl"), [sym("fx+"), sym("x"), 1n], 3n]
        ]
      ],
      laws
    ),
    xaoStCheckProg(
      "t12-refine-inline-binder-shadow-kept",
      "(type P (int p (>= p 0))) (def f ((x (int p (>= p 0)))) -> i64 (fx* (fx+ x 1) 8)) (def h ((x i64)) -> i64 (fx* (fx+ x 1) 8))",
      [
        [sym("type"), sym("p"), [sym("int"), sym("p"), [sym(">="), sym("p"), 0n]]],
        [
          sym("def"),
          sym("f"),
          [[sym("x"), [sym("int"), sym("p"), [sym(">="), sym("p"), 0n]]]],
          sym("->"),
          sym("i64"),
          [sym("fx*"), [sym("fx+"), sym("x"), 1n], 8n]
        ],
        [
          sym("def"),
          sym("h"),
          [[sym("x"), sym("i64")]],
          sym("->"),
          sym("i64"),
          [sym("fxshl"), [sym("fx+"), sym("x"), 1n], 3n]
        ]
      ],
      laws
    ),
    xaoStCheckProg(
      "t12-refine-binder-shadows-other-decl-kept",
      "(struct Foo (a i64)) (type Bad (i64 Foo (> Foo 0))) (def h ((x i64)) -> i64 (fx* (fx+ x 1) 8))",
      [
        [sym("struct"), sym("foo"), [sym("a"), sym("i64")]],
        [sym("type"), sym("bad"), [sym("i64"), sym("foo"), [sym(">"), sym("foo"), 0n]]],
        [
          sym("def"),
          sym("h"),
          [[sym("x"), sym("i64")]],
          sym("->"),
          sym("i64"),
          [sym("fx*"), [sym("fx+"), sym("x"), 1n], 8n]
        ]
      ],
      laws
    ),
    xaoStCheckProg(
      "t12-refine-self-base-kept",
      "(type P (P p (> p 0))) (def h ((x i64)) -> i64 (fx* (fx+ x 1) 8))",
      [
        [sym("type"), sym("p"), [sym("p"), sym("p"), [sym(">"), sym("p"), 0n]]],
        [
          sym("def"),
          sym("h"),
          [[sym("x"), sym("i64")]],
          sym("->"),
          sym("i64"),
          [sym("fx*"), [sym("fx+"), sym("x"), 1n], 8n]
        ]
      ],
      laws
    ),
    xaoStCheckProg(
      "t14-refine-per-decl-binder-scoping",
      "(type P (i64 p (>= p 1))) (type Q (i64 p (<= p 10))) (def h ((x P) (y Q)) -> i64 (fx* (fx+ x 1) 8))",
      [
        [sym("type"), sym("p"), [sym("i64"), sym("p"), [sym(">="), sym("p"), 1n]]],
        [sym("type"), sym("q"), [sym("i64"), sym("p"), [sym("<="), sym("p"), 10n]]],
        [
          sym("def"),
          sym("h"),
          [[sym("x"), sym("p")], [sym("y"), sym("q")]],
          sym("->"),
          sym("i64"),
          [sym("fxshl"), [sym("fx+"), sym("x"), 1n], 3n]
        ]
      ],
      laws
    )
  );
}

/**
 * Compare optimized forms under a law set that includes TRUSTED custom laws, where the verified count is the
 * custom marker rather than the rewrite count, so the plain program assertion cannot be used.
 */
// local
/** @param {string} name @param {string} src @param {string} expected @caps !io @returns {boolean} */
function xaoStT12ProgLaws(name, src, expected, laws) {
  const pres = xaoParseLisp(src);
  if ((head(pres) === null)) {
    return xaoStReport(name, null, tail(pres));
  } else {
    const [oforms, _d, _r, _v, _on, _nn] = xaoOptimizeProgram(tail(pres), laws, 4n, 250n);
    const out = xaoFormatOut(oforms);
    return xaoStReport(name, al_equal(out, expected), (out + " (expected " + expected + ")"));
  }
}

/**
 * The built-in law set plus one trusted custom strength-reduction law: a custom law is NOT blocked by a merely
 * non-integer operand, so it is the sharpest probe that an `int`/`num` taint really reached the operand.
 */
// local
function xaoStT12CustomLaws(laws) {
  const r = xaoParseLawForms([[sym("law"), sym("t12-shr"), [sym("x")], [sym("fx*"), sym("x"), 8n], [sym("fxshl"), sym("x"), 3n]]]);
  if ((head(r) === null)) {
    return laws;
  } else {
    return xaoAppendFast(laws, tail(r));
  }
}

/**
 * Compile and run the original and the optimized program and require identical exit status and output. A rewrite
 * that erased a runtime trap would show up here as a passing optimized binary against a trapping original.
 */
// local
/** @param {string} name @param {string} src @caps (!io !fs !exec !try) @returns {boolean} */
function xaoStT12LiveParity(name, src, laws, tmpDir) {
  const comp = xaoResolveCompiler();
  if ((comp === null)) {
    return xaoStReport(name, null, "alien-compiler binary not found");
  } else {
    const op = xaoPathJoin(tmpDir, (name + "-o.aln"));
    const np = xaoPathJoin(tmpDir, (name + "-n.aln"));
    const ob = xaoPathJoin(tmpDir, (name + "-o.elf"));
    const nb = xaoPathJoin(tmpDir, (name + "-n.elf"));
    const pres = xaoParseLisp(src);
    if ((head(pres) === null)) {
      return xaoStReport(name, null, tail(pres));
    } else {
      const [oforms, _d, _r, _v, _on, _nn] = xaoOptimizeProgram(tail(pres), laws, 4n, 250n);
      writeFile(op, src);
      writeFile(np, xaoFormatOut(oforms));
      const c1 = sysExec(
        [comp, "--call", "xa-compile-air-m4b-elf-packed", "--aln-file-arg", op, "--out-elf", ob],
        ""
      );
      const c2 = sysExec(
        [comp, "--call", "xa-compile-air-m4b-elf-packed", "--aln-file-arg", np, "--out-elf", nb],
        ""
      );
      if (((!(head(c1) === 0n)) || (!(head(c2) === 0n)))) {
        return xaoStReport(name, null, ("compile failed rc1=" + al_str(head(c1)) + " rc2=" + al_str(head(c2))));
      } else {
        const r1 = sysExec([ob], "");
        const r2 = sysExec([nb], "");
        return xaoStReport(
          name,
          (al_bool((head(r1) === head(r2))) && al_equal(nth(1n, r1), nth(1n, r2))),
          ("orig rc=" + al_str(head(r1)) + " vs opt rc=" + al_str(head(r2)) + " stdout " + (al_equal(nth(1n, r1), nth(1n, r2)) ? "EXACT" : "MISMATCH"))
        );
      }
    }
  }
}

/** Build a closed singleton symbol union of `n` distinct arms, for the Wave-T12 512-arm cap check. */
// local
/** @param {bigint} n */
function xaoStT12SymUnion(n, acc) {
  if ((n <= 0n)) {
    return cons(sym("or"), acc);
  } else {
    return xaoStT12SymUnion(al_wrap((n - 1n)), cons([sym("quote"), stringToSymbol(("s" + al_str(n)))], acc));
  }
}

/** Build a refinement over `i64` carrying `n` predicates, for the Wave-T12 64-predicate cap check. */
// local
/** @param {bigint} n */
function xaoStT12RefineOf(n, acc) {
  if ((n <= 0n)) {
    return cons(sym("i64"), cons(sym("p"), acc));
  } else {
    return xaoStT12RefineOf(al_wrap((n - 1n)), cons([sym(">"), sym("p"), n], acc));
  }
}

/**
 * Second-review regressions: an `int`/`num` reached through a plain, refined or GENERIC alias in a return type,
 * struct field, ADT field or parameter must keep its fail-closed taint even against a trusted custom law, and a
 * type form alien-opt cannot fully classify must leave its def verbatim instead of exposing it to any law.
 */
/** @caps (!io !fs !exec !try) @returns {boolean} */
function xaoStTestT12ReviewB(laws, tmpDir) {
  const claws = xaoStT12CustomLaws(laws);
  return xaoAllPass(
    xaoStT12ProgLaws("t12-alias-num-return-taint", "(type MyNum num) (def gn () -> MyNum (f64/ 0.0 0.0)) (def f () (fx* (gn) 8)) (def ctl ((x i64)) -> i64 (fx* x 8))", ("(type mynum num)\n\n(def gn nil -> mynum (f64/ 0.0 0.0))\n\n" + "(def f nil (fx* (gn) 8))\n\n(def ctl ((x i64)) -> i64 (fxshl x 3))\n"), claws),
    xaoStT12ProgLaws("t12-generic-alias-param-taint", "(type (Id a) a) (def f ((x (Id num))) (fx* x 8)) (def ctl ((x i64)) -> i64 (fx* x 8))", ("(type (id a) a)\n\n(def f ((x (id num))) (fx* x 8))\n\n" + "(def ctl ((x i64)) -> i64 (fxshl x 3))\n"), claws),
    xaoStT12ProgLaws("t12-refined-alias-field-taint", "(type PosInt (int p (>= p 0))) (type PosNum (num p (>= p 0))) (struct S (v PosInt)) (data D (A (n PosNum))) (def r1 () -> PosInt 5) (def u1 ((s S)) (fx* (s-v s) 8)) (def u2 ((d D)) (fx* (a-n d) 8)) (def u3 () (fx* (r1) 8))", ("(type posint (int p (>= p 0)))\n\n(type posnum (num p (>= p 0)))\n\n" + "(struct s (v posint))\n\n(data d (a (n posnum)))\n\n(def r1 nil -> posint 5)\n\n" + "(def u1 ((s s)) (fx* (s-v s) 8))\n\n(def u2 ((d d)) (fx* (a-n d) 8))\n\n" + "(def u3 nil (fx* (r1) 8))\n"), claws),
    xaoStT12ProgLaws("t12-unclassified-type-exempt-from-custom-laws", "(def u1 ((x (UndefBase p (>= p 0)))) -> i64 (fx* x 8)) (def u2 ((m (or (or 'get 'post) 'put))) -> i64 (fx* 2 8)) (def ctl ((x i64)) -> i64 (fx* x 8))", ("(def u1 ((x (undefbase p (>= p 0)))) -> i64 (fx* x 8))\n\n" + "(def u2 ((m (or (or 'get 'post) 'put))) -> i64 (fx* 2 8))\n\n" + "(def ctl ((x i64)) -> i64 (fxshl x 3))\n"), claws),
    xaoStT12ProgLaws("t12-nested-symbolic-length-kept", "(def (f N) ((a (list (i64-vec N))) (x i64)) -> i64 (fx* x 8)) (def (g N) ((a (i64-vec N)) (x i64)) -> i64 (fx* x 8)) (def h ((a (list (i64-vec 4))) (x i64)) -> i64 (fx* x 8))", ("(def (f n) ((a (list (i64-vec n))) (x i64)) -> i64 (fx* x 8))\n\n" + "(def (g n) ((a (i64-vec n)) (x i64)) -> i64 (fxshl x 3))\n\n" + "(def h ((a (list (i64-vec 4))) (x i64)) -> i64 (fxshl x 3))\n"), claws),
    xaoStCheckProg(
      "t12-refine-binder-must-be-fresh",
      "(type Bad (i64 _ (> _ 0))) (def ok ((x i64)) -> i64 (fx+ 3 4))",
      [
        [sym("type"), sym("bad"), [sym("i64"), sym("_"), [sym(">"), sym("_"), 0n]]],
        [sym("def"), sym("ok"), [[sym("x"), sym("i64")]], sym("->"), sym("i64"), [sym("fx+"), 3n, 4n]]
      ],
      laws
    ),
    xaoStCheckProg(
      "t12-refine-binder-not-a-type-name",
      "(struct Foo (a i64)) (type Bad (i64 Foo (> Foo 0))) (def ok ((x i64)) -> i64 (fx+ 3 4))",
      [
        [sym("struct"), sym("foo"), [sym("a"), sym("i64")]],
        [sym("type"), sym("bad"), [sym("i64"), sym("foo"), [sym(">"), sym("foo"), 0n]]],
        [sym("def"), sym("ok"), [[sym("x"), sym("i64")]], sym("->"), sym("i64"), [sym("fx+"), 3n, 4n]]
      ],
      laws
    ),
    xaoStT12ProgLaws("t12-inline-refinement-type-kept", "(def a1 ((x (i64 p (> p 0)))) -> i64 (fx* x 8)) (def a2 ((x i64)) -> (i64 r (> r 0)) (fx* x 8)) (def b1 ((x i64 (> x 0))) -> i64 (fx* x 8)) (def b2 ((x i64)) -> (i64 (> result 0)) (fx* x 8))", ("(def a1 ((x (i64 p (> p 0)))) -> i64 (fx* x 8))\n\n" + "(def a2 ((x i64)) -> (i64 r (> r 0)) (fx* x 8))\n\n" + "(def b1 ((x i64 (> x 0))) -> i64 (fxshl x 3))\n\n" + "(def b2 ((x i64)) -> (i64 (> result 0)) (fxshl x 3))\n"), claws),
    xaoStReport(
      "t12-grammar-caps",
      (
        al_truthy(xaoTypeExprPWith(xaoStT12SymUnion(512n, null), null, null))
          ? (
            (xaoTypeExprPWith(xaoStT12SymUnion(513n, null), null, true) === null)
              ? (
                al_truthy(xaoTypeExprPWith(xaoStT12RefineOf(64n, null), null, null))
                  ? al_bool((xaoTypeExprPWith(xaoStT12RefineOf(65n, null), null, true) === null))
                  : null
              )
              : null
          )
          : null
      ),
      "closed symbol union capped at 512 arms, refinement capped at 64 predicates"
    ),
    xaoStT12LiveParity("t12-live-alias-int-return", ("(type MyNum i64)\n" + "(def gn () -> MyNum 7)\n" + "(def f () (let ((y (gn))) (- (+ y 1) (+ y 1))))\n" + "(def xa-cli-main () !io (print (f)) 0)\n"), (() => {
      const r = xaoParseLawForms(
        [
          [
            sym("law"),
            sym("t12-sub-self"),
            [sym("x")],
            [sym("-"), [sym("+"), sym("x"), 1n], [sym("+"), sym("x"), 1n]],
            0n
          ]
        ]
      );
      if ((head(r) === null)) {
        return laws;
      } else {
        return xaoAppendFast(laws, tail(r));
      }
    })(), tmpDir),
    xaoStT12LiveParity("t12-live-generic-alias-param", ("(type (Id a) a)\n" + "(def f ((x (Id i64))) (- (+ x 1) (+ x 1)))\n" + "(def xa-cli-main () !io (print (f 7)) 0)\n"), (() => {
      const r = xaoParseLawForms(
        [
          [
            sym("law"),
            sym("t12-sub-self"),
            [sym("x")],
            [sym("-"), [sym("+"), sym("x"), 1n], [sym("+"), sym("x"), 1n]],
            0n
          ]
        ]
      );
      if ((head(r) === null)) {
        return laws;
      } else {
        return xaoAppendFast(laws, tail(r));
      }
    })(), tmpDir)
  );
}

/** Wave-T14 match-binder taint part 1: direct int/num/i64 ADT & struct fields, aliases, refinements, and generic ADTs. */
// local
/** @caps !io @returns {boolean} */
function xaoStTestT14MatchBasic(claws) {
  return xaoAllPass(
    xaoStT12ProgLaws("t14-match-int-num-i64-fields", ("(data Box (Wrap (val int))) (data NBox (NWrap (val num))) (data IBox (IWrap (val i64)))\n" + "(struct S (a int) (b i64) (c num))\n" + "(def f1 ((b Box)) (match b ((Wrap v) (fx* v 8))))\n" + "(def f2 ((b NBox)) (match b ((NWrap v) (fx* v 8))))\n" + "(def f3 ((b IBox)) (match b ((IWrap v) (fx* v 8))))\n" + "(def f4 ((s S)) (match s ((S x y z) (list (fx* x 8) (fx* y 8) (fx* z 8)))))\n"), ("(data box (wrap (val int)))\n\n(data nbox (nwrap (val num)))\n\n(data ibox (iwrap (val i64)))\n\n" + "(struct s (a int) (b i64) (c num))\n\n" + "(def f1 ((b box)) (match b ((wrap v) (fx* v 8))))\n\n" + "(def f2 ((b nbox)) (match b ((nwrap v) (fx* v 8))))\n\n" + "(def f3 ((b ibox)) (match b ((iwrap v) (fxshl v 3))))\n\n" + "(def f4 ((s s)) (match s ((s x y z) (list (fx* x 8) (fxshl y 3) (fx* z 8)))))\n"), claws),
    xaoStT12ProgLaws("t14-match-alias-refined-fields", ("(type MyInt int) (type PosInt (int p (>= p 0))) (type (Id a) a) (type PosI64 (i64 p (>= p 0)))\n" + "(data ABox (A1 (v MyInt)) (A2 (v PosInt)) (A3 (v (Id num))) (A4 (v PosI64)))\n" + "(def f ((b ABox)) (match b ((A1 v) (fx* v 8)) ((A2 v) (fx* v 8)) ((A3 v) (fx* v 8)) ((A4 v) (fx* v 8))))\n"), ("(type myint int)\n\n(type posint (int p (>= p 0)))\n\n(type (id a) a)\n\n(type posi64 (i64 p (>= p 0)))\n\n" + "(data abox (a1 (v myint)) (a2 (v posint)) (a3 (v (id num))) (a4 (v posi64)))\n\n" + "(def f ((b abox)) (match b ((a1 v) (fx* v 8)) ((a2 v) (fx* v 8)) ((a3 v) (fx* v 8)) ((a4 v) (fxshl v 3))))\n"), claws),
    xaoStT12ProgLaws("t14-match-generic-adt-and-unknown", ("(data (GBox a) (GWrap (val a))) (data UBox (UWrap val))\n" + "(data (Tagged a) (Tag (id i64) (val a)))\n" + "(type GBoxInt (GBox int)) (type GBoxI64 (GBox i64))\n" + "(def f1 ((b (GBox int))) (match b ((GWrap v) (fx* v 8))))\n" + "(def f2 ((b (GBox num))) (match b ((GWrap v) (fx* v 8))))\n" + "(def f3 ((b (GBox any))) (match b ((GWrap v) (fx* v 8))))\n" + "(def (f4 a) ((b (GBox a))) (match b ((GWrap v) (fx* v 8))))\n" + "(def f5 (b) (match b ((GWrap v) (fx* v 8))))\n" + "(def f6 ((b (GBox i64))) (match b ((GWrap v) (fx* v 8))))\n" + "(def f7 ((b GBoxInt)) (match b ((GWrap v) (fx* v 8))))\n" + "(def f8 ((b GBoxI64)) (match b ((GWrap v) (fx* v 8))))\n" + "(def f9 ((b UBox)) (match b ((UWrap v) (fx* v 8))))\n" + "(def f10 ((t (Tagged i64))) (match t ((Tag id v) (list (fx* id 8) (fx* v 8)))))\n"), ("(data (gbox a) (gwrap (val a)))\n\n(data ubox (uwrap val))\n\n" + "(data (tagged a) (tag (id i64) (val a)))\n\n" + "(type gboxint (gbox int))\n\n(type gboxi64 (gbox i64))\n\n" + "(def f1 ((b (gbox int))) (match b ((gwrap v) (fx* v 8))))\n\n" + "(def f2 ((b (gbox num))) (match b ((gwrap v) (fx* v 8))))\n\n" + "(def f3 ((b (gbox any))) (match b ((gwrap v) (fx* v 8))))\n\n" + "(def (f4 a) ((b (gbox a))) (match b ((gwrap v) (fx* v 8))))\n\n" + "(def f5 (b) (match b ((gwrap v) (fx* v 8))))\n\n" + "(def f6 ((b (gbox i64))) (match b ((gwrap v) (fx* v 8))))\n\n" + "(def f7 ((b gboxint)) (match b ((gwrap v) (fx* v 8))))\n\n" + "(def f8 ((b gboxi64)) (match b ((gwrap v) (fx* v 8))))\n\n" + "(def f9 ((b ubox)) (match b ((uwrap v) (fx* v 8))))\n\n" + "(def f10 ((t (tagged i64))) (match t ((tag id v) (list (fxshl id 3) (fx* v 8)))))\n"), claws)
  );
}

/**
 * Wave-T14 match-binder taint part 2: nested patterns, wildcards, or-patterns, module-qualified variants,
 * shadowing/non-leakage, escape through match return values, and review triggers (alias shadowing tparam,
 * unchecked generic type arguments and list/vec elements, and recv-match top-level binders).
 */
// local
/** @caps !io @returns {boolean} */
function xaoStTestT14MatchAdvanced(claws) {
  return xaoAllPass(
    xaoStT12ProgLaws("t14-match-nested-or-wildcard", ("(data (GBox a) (GWrap (val a))) (data IBox (IWrap (val i64))) (data Pair2 (MkP (a int) (b i64)))\n" + "(data Mix (MInt (x int)) (MI64 (y i64)) (MI64B (z i64)))\n" + "(def n1 ((bb (GBox (GBox int)))) (match bb ((GWrap (GWrap v)) (fx* v 8))))\n" + "(def n2 ((bb (GBox IBox))) (match bb ((GWrap (IWrap v)) (fx* v 8))))\n" + "(def n3 ((xs (list int)) (ys (list i64))) (list (match xs ((cons h _) (fx* h 8)) (_ 0)) (match ys ((cons h _) (fx* h 8)) (_ 0))))\n" + "(def n4 ((p Pair2)) (match p ((MkP _ y) (fx* y 8))))\n" + "(def o1 ((m Mix)) (match m ((or (MInt v) (MI64 v)) (fx* v 8)) (_ 0)))\n" + "(def o2 ((m Mix)) (match m ((or (MI64 v) (MInt v)) (fx* v 8)) (_ 0)))\n" + "(def o3 ((m Mix)) (match m ((or (MI64 v) (MI64B v)) (fx* v 8)) (_ 0)))\n"), ("(data (gbox a) (gwrap (val a)))\n\n(data ibox (iwrap (val i64)))\n\n(data pair2 (mkp (a int) (b i64)))\n\n" + "(data mix (mint (x int)) (mi64 (y i64)) (mi64b (z i64)))\n\n" + "(def n1 ((bb (gbox (gbox int)))) (match bb ((gwrap (gwrap v)) (fx* v 8))))\n\n" + "(def n2 ((bb (gbox ibox))) (match bb ((gwrap (iwrap v)) (fxshl v 3))))\n\n" + "(def n3 ((xs (list int)) (ys (list i64))) (list (match xs ((cons h _) (fx* h 8)) (_ 0)) (match ys ((cons h _) (fx* h 8)) (_ 0))))\n\n" + "(def n4 ((p pair2)) (match p ((mkp _ y) (fxshl y 3))))\n\n" + "(def o1 ((m mix)) (match m ((or (mint v) (mi64 v)) (fx* v 8)) (_ 0)))\n\n" + "(def o2 ((m mix)) (match m ((or (mi64 v) (mint v)) (fx* v 8)) (_ 0)))\n\n" + "(def o3 ((m mix)) (match m ((or (mi64 v) (mi64b v)) (fxshl v 3)) (_ 0)))\n"), claws),
    xaoStT12ProgLaws("t14-match-module-qualified", ("(module m (export Box Wrap IBox IWrap GBox GWrap) (type PrivInt int)\n" + "  (data Box (Wrap (val PrivInt))) (data IBox (IWrap (val i64))) (data (GBox a) (GWrap (val a)))\n" + "  (def inside ((b Box)) (match b ((Wrap v) (fx* v 8)))))\n" + "(import m :as mm)\n" + "(def q1 ((b m/Box)) (match b ((m/Wrap v) (fx* v 8))))\n" + "(def q2 ((b mm/Box)) (match b ((mm/Wrap v) (fx* v 8))))\n" + "(def q3 ((b m/IBox)) (match b ((m/IWrap v) (fx* v 8))))\n" + "(def q4 ((b (m/GBox int))) (match b ((mm/GWrap v) (fx* v 8))))\n" + "(def q5 ((b (m/GBox i64))) (match b ((mm/GWrap v) (fx* v 8))))\n"), ("(module m (export box wrap ibox iwrap gbox gwrap) (type privint int) " + "(data box (wrap (val privint))) (data ibox (iwrap (val i64))) (data (gbox a) (gwrap (val a))) " + "(def inside ((b box)) (match b ((wrap v) (fx* v 8)))))\n\n" + "(import m :as mm)\n\n" + "(def q1 ((b m/box)) (match b ((m/wrap v) (fx* v 8))))\n\n" + "(def q2 ((b mm/box)) (match b ((mm/wrap v) (fx* v 8))))\n\n" + "(def q3 ((b m/ibox)) (match b ((m/iwrap v) (fxshl v 3))))\n\n" + "(def q4 ((b (m/gbox int))) (match b ((mm/gwrap v) (fx* v 8))))\n\n" + "(def q5 ((b (m/gbox i64))) (match b ((mm/gwrap v) (fx* v 8))))\n"), claws),
    xaoStT12ProgLaws("t14-match-review-tparam-shadow-and-unchecked", ("(type a i64)\n" + "(type MyI i64)\n" + "(data Mono (MkMono (x MyI)))\n" + "(data (GBox a) (GWrap (val a)))\n" + "(def o7 ((b (GBox int))) -> int (match (if (null b) b b) ((GWrap v) (fx* v 8))))\n" + "(def o10 ((b any)) (match b ((GWrap v) (fx* v 8)) (_ 0)))\n" + "(def o11 (b) (match b ((GWrap v) (fx* v 8)) (_ 0)))\n" + "(def o16 ((b (GBox i64))) (match b ((GWrap v) (fx* v 8))))\n" + "(def o19 ((xs (list i64))) (match xs ((cons h _) (fx* h 8)) (_ 0)))\n" + "(def (f MyI) ((m Mono) (b (GBox MyI))) (list (match m ((MkMono x) (fx* x 8))) (match b ((GWrap v) (fx* v 8)))))\n" + "(def rv () !actors (recv-match (m (fx* m 8))))\n"), ("(type a i64)\n\n(type myi i64)\n\n(data mono (mkmono (x myi)))\n\n(data (gbox a) (gwrap (val a)))\n\n" + "(def o7 ((b (gbox int))) -> int (match b ((gwrap v) (fx* v 8))))\n\n" + "(def o10 ((b any)) (match b ((gwrap v) (fx* v 8)) (_ 0)))\n\n" + "(def o11 (b) (match b ((gwrap v) (fx* v 8)) (_ 0)))\n\n" + "(def o16 ((b (gbox i64))) (match b ((gwrap v) (fx* v 8))))\n\n" + "(def o19 ((xs (list i64))) (match xs ((cons h _) (fx* h 8)) (_ 0)))\n\n" + "(def (f myi) ((m mono) (b (gbox myi))) (list (match m ((mkmono x) (fxshl x 3))) (match b ((gwrap v) (fx* v 8)))))\n\n" + "(def rv nil !actors (recv-match (m (fx* m 8))))\n"), claws),
    xaoStT12ProgLaws("t14-match-shadowing-and-escape", ("(data Box (Wrap (val int)) (Plain (n i64)))\n" + "(def s1 ((b Box) (v i64)) (list (match b ((Wrap v) (list (let ((v 5)) (fx* v 8)) (fx* v 8))) ((Plain _) (fx* v 8))) (fx* v 8)))\n" + "(def s2 ((b Box)) (fx* (match b ((Wrap v) v) ((Plain n) n)) 8))\n" + "(def s3 ((b Box)) (let ((x (match b ((Wrap v) v) ((Plain n) n)))) (fx* x 8)))\n" + "(def s4 ((b Box)) (match b ((Wrap v) :when (> (fx* v 8) 0) 1) (_ 0)))\n"), ("(data box (wrap (val int)) (plain (n i64)))\n\n" + "(def s1 ((b box) (v i64)) (list (match b ((wrap v) (list (let ((v 5)) (fxshl v 3)) (fx* v 8))) ((plain _) (fxshl v 3))) (fxshl v 3)))\n\n" + "(def s2 ((b box)) (fx* (match b ((wrap v) v) ((plain n) n)) 8))\n\n" + "(def s3 ((b box)) (let ((x (match b ((wrap v) v) ((plain n) n)))) (fx* x 8)))\n\n" + "(def s4 ((b box)) (match b ((wrap v) :when (> (fx* v 8) 0) 1) (_ 0)))\n"), claws)
  );
}

/**
 * Wave-T14 live BigInt parity tests: verify original and custom-law-optimized binaries produce identical results
 * across monomorphic int, generic (Box int)/(Box i64) with alias shadowing and untyped construction, and list cons.
 */
// local
/** @caps (!io !fs !exec !try) @returns {boolean} */
function xaoStTestT14MatchLive(laws, tmpDir) {
  const blaws = (() => {
    const r = xaoParseLawForms([[sym("law"), sym("t14-big"), [sym("x")], [sym("*"), sym("x"), 8n], [sym("fxshl"), sym("x"), 3n]]]);
    if ((head(r) === null)) {
      return laws;
    } else {
      return xaoAppendFast(laws, tail(r));
    }
  })();
  return xaoAllPass(
    xaoStT12LiveParity("t14-live-match-bigint-parity", ("(data MBox (MWrap (val int)))\n" + "(data (GBox a) (GWrap (val a)))\n" + "(def f1 ((b MBox)) -> int (match b ((MWrap v) (* v 8))))\n" + "(def f2 ((b (GBox int))) -> int (match b ((GWrap v) (* v 8))))\n" + "(def f3 ((bb (GBox (GBox int)))) -> int (match bb ((GWrap (GWrap v)) (* v 8))))\n" + "(def xa-cli-main () !io\n" + "  (let ((big 1000000000000000000000))\n" + "    (print (f1 (MWrap big)))\n" + "    (print (f2 (GWrap big)))\n" + "    (print (f3 (GWrap (GWrap big))))\n" + "    0))\n"), blaws, tmpDir),
    xaoStT12LiveParity("t14-live-review-triggers-parity", ("(type a i64)\n" + "(data (GBox a) (GWrap (val a)))\n" + "(data IBox (IWrap (val i64)))\n" + "(def o7 ((b (GBox int))) -> int (match (if (null b) b b) ((GWrap v) (* v 8))))\n" + "(def o10 ((b any)) (match b ((GWrap v) (* v 8)) (_ 0)))\n" + "(def o11 (b) (match b ((GWrap v) (* v 8)) (_ 0)))\n" + "(def o16 ((b (GBox i64))) (match b ((GWrap v) (* v 8))))\n" + "(def o18 ((b IBox)) (match b ((IWrap v) (* v 8))))\n" + "(def o19 ((xs (list i64))) (match xs ((cons h _) (* h 8)) (_ 0)))\n" + "(def wrap (x) (GWrap x))\n" + "(def mkl (x) (list x))\n" + "(def xa-cli-main () !io\n" + "  (let ((big 1000000000000000000000))\n" + "    (print (o7 (GWrap big)))\n" + "    (print (o10 (GWrap big)))\n" + "    (print (o11 (GWrap big)))\n" + "    (print (o16 (wrap big)))\n" + "    (print (o18 (IWrap 5)))\n" + "    (print (o19 (mkl big)))\n" + "    0))\n"), blaws, tmpDir),
    xaoStT12LiveParity("t14-live-raw-struct-and-generic-accessor-parity", ("(struct S (x i64))\n" + "(data (GBox a) (GWrap (val a)))\n" + "(data OuterG (OGWrap (inner (GBox int))))\n" + "(def f ((s S)) (match s ((S x) (* x 8))))\n" + "(def g ((s S)) (* (S-x s) 8))\n" + "(def param-gbox ((b (GBox int))) (* (GWrap-val b) 8))\n" + "(def match-gacc ((o OuterG)) (match o ((OGWrap b) (* (GWrap-val b) 8))))\n" + "(def xa-cli-main () !io\n" + "  (let ((s (make-S 2000000000000000000)) (big 1000000000000000000000))\n" + "    (print (f s))\n" + "    (print (g s))\n" + "    (print (param-gbox (GWrap big)))\n" + "    (print (match-gacc (OGWrap (GWrap big))))\n" + "    0))\n"), blaws, tmpDir)
  );
}

/**
 * Wave-T12 acceptance and preservation gate: alien-opt must never corrupt the three new surface forms while it
 * keeps optimizing the rest of the same program.
 */
/** @caps (!io !fs !exec !try) @returns {boolean} */
function xaoStTestT12(laws, tmpDir) {
  const claws = xaoStT12CustomLaws(laws);
  return xaoAllPass(
    xaoStTestT12SymbolTypes(laws),
    xaoStTestT12LengthVars(laws),
    xaoStTestT12Refinements(laws),
    xaoStTestT12Review(laws),
    xaoStTestT12ReviewB(laws, tmpDir),
    xaoStTestT14MatchBasic(claws),
    xaoStTestT14MatchAdvanced(claws),
    xaoStTestT14MatchLive(laws, tmpDir)
  );
}

