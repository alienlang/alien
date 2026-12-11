// [Alien pure view (ts) | 7 fns, 0 structs | 7 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_truthy = (x: any) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x: any): any => (x ? true : null); // Alien predicates return true or null (nil)
function al_equal(a: any, b: any): any { // equal: structural (NaN != NaN even in shared containers); returns true or null
  if (a === null || typeof a !== "object") return a === b ? true : null;
  if (b === null || typeof b !== "object") return null;
  if (Array.isArray(a) !== Array.isArray(b)) return null;
  if (a instanceof Map && b instanceof Map) return (a.size === b.size && [...a].every(([k, v]) => b.has(k) && al_equal(k, k) === true && al_equal(v, b.get(k)) === true)) ? true : null;
  if (a.constructor !== b.constructor) return null;
  const ka = Object.keys(a), kb = Object.keys(b);
  return (ka.length === kb.length && ka.every((k) => Object.prototype.hasOwnProperty.call(b, k) && al_equal(a[k], b[k]) === true)) ? true : null;
}
function al_bytes(s: any): any { // UTF-8 bytes of a string; a lone surrogate U+DC80..U+DCFF stands for the raw byte 0x80..0xFF
  const out: number[] = [];
  for (const ch of s) {
    const c = ch.codePointAt(0)!;
    if (c >= 0xDC80 && c <= 0xDCFF) out.push(c - 0xDC00);
    else for (const b of new TextEncoder().encode(ch)) out.push(b);
  }
  return Uint8Array.from(out);
}
function al_len(v: any): any { // len: nil -> 0n, strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
  if (v === null) return 0n;
  return BigInt(typeof v === "string" ? al_bytes(v).length : (v instanceof Map ? v.size : v.length));
}

/** Verifies `xao-collect-match-subpat-vars` on type patterns and record patterns (puns, subpats, defaults, keys). */
// local
/** @caps !io */
function xaoStT18Binders(): boolean {
  const v1 = xaoCollectMatchSubpatVars([sym(":"), sym("x"), sym("i64")], null);
  const v2 = xaoCollectMatchSubpatVars([sym(":"), sym("x"), [sym("or"), sym("i64"), sym("str")]], null);
  const v3 = xaoCollectMatchSubpatVars(
    [
      sym("record"),
      [sym(":host")],
      [sym(":port"), sym("p")],
      [sym(":timeout"), sym(":opt"), sym("tmo"), [sym("+"), sym("a"), 1n]],
      sym("&open")
    ],
    null
  );
  const v4 = xaoCollectMatchSubpatVars(
    [
      sym("record"),
      [sym(":_")],
      [sym(":t")],
      [sym(":nil")],
      [sym(":a"), sym(":opt"), sym("_"), [sym("+"), sym("b"), 1n]]
    ],
    null
  );
  const v5 = xaoCollectMatchSubpatVars(
    [
      sym("record"),
      [sym(":a"), [sym(":"), sym("x"), sym("i64")]],
      [sym(":b"), sym(":opt"), [sym("cons"), sym("y"), sym("z")]]
    ],
    null
  );
  return xaoStReport(
    "t18-pattern-binder-collection",
    (
      al_equal(v1, [sym("x")]) &&
      (
        al_equal(v2, [sym("x")]) &&
        (
          al_bool((!(member(sym("host"), v3) === null))) &&
          (
            al_bool((!(member(sym("p"), v3) === null))) &&
            (
              al_bool((!(member(sym("tmo"), v3) === null))) &&
              (
                al_bool((al_len(v3) === 3n)) &&
                (
                  al_bool((v4 === null)) &&
                  (
                    al_bool((!(member(sym("x"), v5) === null))) &&
                    (
                      al_bool((!(member(sym("y"), v5) === null))) &&
                      (al_bool((!(member(sym("z"), v5) === null))) && al_bool((al_len(v5) === 3n)))
                    )
                  )
                )
              )
            )
          )
        )
      )
    ),
    "(: p T) collects only p; record collects puns, subpats, and default binders only"
  );
}

/** Verifies reserved-name and ->> bad-head parity for if-some/when-some/if-match/when-match and default ->> checks. */
// local
/** @caps !io */
function xaoStT18ReservedAndThread(): boolean {
  return xaoStReport(
    "t18-reserved-and-thread-heads",
    (
      al_truthy(xaoMacroReservedP(sym("if-some")))
        ? (
          al_truthy(xaoMacroReservedP(sym("when-some")))
            ? (
              al_truthy(xaoMacroReservedP(sym("if-match")))
                ? (
                  al_truthy(xaoMacroReservedP(sym("when-match")))
                    ? (
                      al_truthy(xaoThreadBadHeadP("if-some"))
                        ? (
                          al_truthy(xaoThreadBadHeadP("when-some"))
                            ? (
                              al_truthy(xaoThreadBadHeadP("if-match"))
                                ? (
                                  al_truthy(xaoThreadBadHeadP("when-match"))
                                    ? (
                                      (head(xaoParseProgram("(def f () (->> 1 (if-some (x 2))))")) === null)
                                        ? (
                                          (head(xaoParseProgram("(def f () (->> 1 (when-match _ 2)))")) === null)
                                            ? (
                                              (head(xaoParseProgram("(def f (v) (match v ((record (:a :opt x (->>))) x)))")) === null)
                                                ? head(xaoParseProgram("(def f (v) (match v ((record (:a :opt x (->> 1 inc))) x)))"))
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
    ),
    "if-some/when-some/if-match/when-match reserved and bad ->> heads; defaults checked for ->>"
  );
}

/** Verifies purity tracking of record defaults and the four binding forms (with exact binder scoping). */
// local
/** @caps !io */
function xaoStT18Purity(): boolean {
  return xaoStReport(
    "t18-purity-defaults-and-binding-forms",
    (
      al_truthy(xaoPureExprP(
        [
          sym("match"),
          sym("v"),
          [
            [sym("record"), [sym(":a"), sym("x")], [sym(":b"), sym(":opt"), sym("y"), [sym("+"), 1n, 2n]]],
            [sym("+"), sym("x"), sym("y")]
          ]
        ]
      ))
        ? (
          (xaoPureExprP(
            [
              sym("match"),
              sym("v"),
              [
                [sym("record"), [sym(":a"), sym("x")], [sym(":b"), sym(":opt"), sym("y"), [sym("print"), 1n]]],
                [sym("+"), sym("x"), sym("y")]
              ]
            ]
          ) === null)
            ? (
              al_truthy(xaoPureExprP(
                [
                  sym("if-some"),
                  [[sym("x"), 1n], [sym("y"), [sym("+"), sym("x"), 2n]]],
                  [sym("+"), sym("x"), sym("y")],
                  0n
                ]
              ))
                ? (
                  (xaoPureExprP(
                    [
                      sym("if-some"),
                      [[sym("x"), 1n], [sym("y"), [sym("print"), sym("x")]]],
                      [sym("+"), sym("x"), sym("y")],
                      0n
                    ]
                  ) === null)
                    ? (
                      (xaoPureExprP([sym("if-some"), [sym("x"), 1n], sym("x"), [sym("print"), 0n]]) === null)
                        ? (
                          al_truthy(xaoPureExprP([sym("when-some"), [sym("x"), 1n], [sym("+"), sym("x"), 2n]]))
                            ? (
                              al_truthy(xaoPureExprP(
                                [
                                  sym("if-match"),
                                  [sym("record"), [sym(":a"), sym("x")], [sym(":b"), sym(":opt"), sym("y"), [sym("+"), 1n, 2n]]],
                                  sym("v"),
                                  [sym("+"), sym("x"), sym("y")],
                                  0n
                                ]
                              ))
                                ? (
                                  (xaoPureExprP(
                                    [
                                      sym("if-match"),
                                      [sym("record"), [sym(":a"), sym("x")], [sym(":b"), sym(":opt"), sym("y"), [sym("print"), 1n]]],
                                      sym("v"),
                                      [sym("+"), sym("x"), sym("y")],
                                      0n
                                    ]
                                  ) === null)
                                    ? xaoPureExprP([sym("when-match"), [sym(":"), sym("x"), sym("i64")], sym("v"), [sym("+"), sym("x"), 1n]])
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
    ),
    "record defaults and if-some/when-some/if-match/when-match purity classification"
  );
}

/**
 * Verifies optimizations never rewrite inside a type of (: p T) or a record key, never rewrite a
 * variable/builtin shadowed by a record pun or pattern binder, and DO rewrite defaults in enclosing scope.
 */
// local
/** @caps (!io !fs-ro !try) */
function xaoStT18PatternRewrites(laws: unknown): boolean {
  return xaoAllPass(
    xaoStT15Chk(
      "t18-no-rewrite-in-type-or-key",
      ("(type Pos (i64 it (> it (fx+ 0 0))))\n" + "(def f ((v any) (n i64)) -> i64 (match v ((: x (i64 it (> it (fx+ 1 0)))) (fx+ n 0)) ((record (:a x)) (fx+ n 0)) (_ 0)))\n"),
      [
        "(: x (i64 it (> it (fx+ 1 0))))",
        "(record (:a x))",
        "((: x (i64 it (> it (fx+ 1 0)))) n)",
        "((record (:a x)) n)"
      ],
      ["(fx+ n 0)"],
      1n,
      laws
    ),
    xaoStT15Chk(
      "t18-type-name-does-not-shadow-body",
      "(def f ((i64 i64) v) -> i64 (match v ((: x i64) (fx+ i64 0)) (_ 0)))\n",
      ["((: x i64) i64)"],
      ["(fx+ i64 0)"],
      1n,
      laws
    ),
    xaoStT15Chk(
      "t18-pun-shadows-builtin-and-litget",
      ("(def f ((x i64) v) (match v ((record (:fx+)) (fx+ x 0)) ((record (:get)) (get (map ':a 1) ':a)) (_ 0)))\n" + xaoStT15Sib()),
      [
        "((record (:fx+)) (fx+ x 0))",
        "((record (:get)) (get (map ':a 1) ':a))",
        "(def sib ((x i64)) -> i64 7)"
      ],
      null,
      1n,
      laws
    ),
    xaoStT15Chk(
      "t18-default-rewritten-in-enclosing-scope-body-shadowed",
      "(def f ((x i64) v) (match v ((record (:a :opt x (fx+ x 0))) (fx* x 8)) ((record (:x)) (fx* x 8)) (_ 0)))\n",
      ["((record (:a :opt x x)) (fx* x 8))", "((record (:x)) (fx* x 8))"],
      ["(fx+ x 0)"],
      1n,
      laws
    ),
    xaoStT15Chk(
      "t18-nested-default-rewritten-and-taint-safe",
      "(def g ((x i64) (bi int) v) (match v ((record (:k (record (:m :opt m (fx+ x 0)))) (:q :opt q (fx* bi 8))) (list m q)) (_ nil)))\n",
      ["(:m :opt m x)", "(:q :opt q (fx* bi 8))"],
      ["(fx+ x 0)"],
      1n,
      laws
    )
  );
}

/** Verifies scoping, shadowing, taint, and optimization for if-some, when-some, if-match, and when-match. */
// local
/** @caps (!io !fs-ro !try) */
function xaoStT18BindingForms(laws: unknown): boolean {
  return xaoAllPass(
    xaoStT15Chk(
      "t18-if-some-sequential-shadow-and-else-scope",
      "(def f ((a i64) b) (if-some ((fx+ b) (y (fx+ a 0))) (fx+ a 0) (fx+ a 0)))\n",
      ["(if-some ((fx+ b) (y (fx+ a 0))) (fx+ a 0) a)"],
      null,
      1n,
      laws
    ),
    xaoStT15Chk(
      "t18-if-some-and-when-some-rewrites",
      ("(def f1 ((a i64)) (if-some (x (fx+ a 0)) (fx+ a 0) (fx+ a 0)))\n" + "(def f2 ((a i64)) (when-some ((x (fx+ a 0)) ((y i64) (fx+ a 0))) (fx+ y 0)))\n"),
      ["(if-some (x a) a a)", "(when-some ((x a) ((y i64) a)) y)"],
      ["(fx+ a 0)", "(fx+ y 0)"],
      2n,
      laws
    ),
    xaoStT15Chk(
      "t18-if-match-scoping-and-default-rewrite",
      ("(def m1 ((x i64) v) (if-match (record (:a :opt x (fx+ x 0))) v (fx* x 8) (fx+ x 0)))\n" + "(def m2 ((x i64) v) (if-match (record (:fx+)) v (fx+ x 0) (fx+ x 0)))\n" + "(def m3 ((x i64) v) (when-match (: y i64) (fx+ x 0) (fx+ x 0)))\n"),
      [
        "(if-match (record (:a :opt x x)) v (fx* x 8) x)",
        "(if-match (record (:fx+)) v (fx+ x 0) x)",
        "(when-match (: y i64) x x)"
      ],
      null,
      3n,
      laws
    )
  );
}

/** Verifies that the independent congruence verifier accepts legal default rewrites and rejects forged type/key/binder rewrites. */
// local
/** @caps !io */
function xaoStT18Verifier(laws: unknown): boolean {
  const lmap = xaoBuildLawMap(laws);
  const iv = mapPut(new Map(), sym("x"), sym("fix"));
  return xaoStReport(
    "t18-pattern-congruence-verifier",
    (
      al_truthy(xaoT18VstepPat(
        [sym("record"), [sym(":a"), sym(":opt"), sym("y"), [sym("fx+"), sym("x"), 0n]]],
        [sym("record"), [sym(":a"), sym(":opt"), sym("y"), sym("x")]],
        sym("fxadd-zero-r"),
        sym("fwd"),
        lmap,
        null,
        new Map(),
        iv,
        null
      ))
        ? (
          al_bool((xaoT18VstepPat(
            [sym(":"), sym("y"), [sym("fx+"), sym("x"), 0n]],
            [sym(":"), sym("y"), sym("x")],
            sym("fxadd-zero-r"),
            sym("fwd"),
            lmap,
            null,
            new Map(),
            iv,
            null
          ) === null)) &&
          (
            al_bool((xaoT18VstepPat(
              [sym("record"), [sym(":a"), sym("y")]],
              [sym("record"), [sym(":b"), sym("y")]],
              sym("fxadd-zero-r"),
              sym("fwd"),
              lmap,
              null,
              new Map(),
              iv,
              null
            ) === null)) &&
            al_bool((xaoT18VstepPat(
              [sym("record"), [sym(":a"), sym(":opt"), sym("y"), sym("x")]],
              [sym("record"), [sym(":a"), sym(":opt"), sym("z"), sym("x")]],
              sym("fxadd-zero-r"),
              sym("fwd"),
              lmap,
              null,
              new Map(),
              iv,
              null
            ) === null))
          )
        )
        : null
    ),
    "verifier accepts default rewrites and rejects forged type, key, or binder changes"
  );
}

/** Wave-T18 Pillar A gate for alien-opt. */
/** @caps (!io !fs-ro !try) */
export function xaoStTestT18(laws: unknown): boolean {
  return xaoAllPass(
    xaoStT18Binders(),
    xaoStT18ReservedAndThread(),
    xaoStT18Purity(),
    xaoStT18PatternRewrites(laws),
    xaoStT18BindingForms(laws),
    xaoStT18Verifier(laws)
  );
}

