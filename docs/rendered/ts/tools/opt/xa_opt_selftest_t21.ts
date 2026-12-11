// [Alien pure view (ts) | 6 fns, 0 structs | 4 effectful]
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
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/** Build a depth-9 nested linear length expression `(+ 1 (+ 1 ...))` to verify the depth-8 parse budget. */
// local
function xaoStT21DeepLen(d: bigint): unknown {
  if ((d <= 0n)) {
    return sym("n");
  } else {
    return [sym("+"), 1n, xaoStT21DeepLen(al_wrap((d - 1n)))];
  }
}

/** Build a 9-variable map `v1..v9` to verify the 8-distinct-variable length budget. */
// local
function xaoStT21NineTpset(): unknown {
  return mapPut(mapPut(mapPut(mapPut(mapPut(mapPut(mapPut(mapPut(mapPut(new Map(), "v1", true), "v2", true), "v3", true), "v4", true), "v5", true), "v6", true), "v7", true), "v8", true), "v9", true);
}

/** Verify linear length grammar acceptance across all six families, `!`/`&`, `(? ...)`, `fn`, and return splitting. */
// local
/** @caps !io */
function xaoStT21LenGrammarOk(): boolean {
  const tp = mapPut(mapPut(new Map(), "m", true), "n", true);
  const tp9 = xaoStT21NineTpset();
  const okPos = xaoProperListAllP(
    [
      [sym("vec"), sym("i64"), [sym("+"), sym("m"), sym("n")]],
      [sym("!vec"), sym("i64"), [sym("+"), sym("m"), sym("n")]],
      [sym("&vec"), sym("i64"), [sym("+"), sym("m"), sym("n")]],
      [sym("i64-vec"), [sym("+"), sym("m"), 1n]],
      [sym("!i64-vec"), [sym("-"), sym("m"), 1n]],
      [sym("&i64-vec"), [sym("*"), 2n, sym("n")]],
      [sym("f64-vec"), [sym("*"), sym("n"), 3n]],
      [sym("!f64-vec"), [sym("+"), 1n, [sym("*"), 2n, sym("n")]]],
      [sym("&f64-vec"), [sym("-"), [sym("+"), sym("m"), sym("n")], 1n]],
      [sym("f32-vec"), [sym("+"), sym("m"), sym("n"), 1n, 2n, 3n, 4n, 5n, 6n]],
      [sym("!f32-vec"), [sym("*"), 0n, sym("n")]],
      [sym("&f32-vec"), [sym("*"), 1048576n, sym("n")]],
      [sym("i32-vec"), [sym("-"), [sym("+"), 1048576n, sym("n")], 1048576n]],
      [sym("!i32-vec"), [sym("+"), sym("m"), sym("n")]],
      [sym("&i32-vec"), [sym("-"), sym("m"), sym("n")]],
      [sym("u8-vec"), [sym("+"), [sym("*"), 2n, sym("m")], [sym("*"), 3n, sym("n")]]],
      [sym("!u8-vec"), [sym("+"), 1n, sym("n")]],
      [sym("&u8-vec"), [sym("+"), sym("m"), 0n]],
      [sym("?"), [sym("vec"), sym("i64"), [sym("+"), sym("m"), sym("n")]]],
      [sym("?"), [sym("f64-vec"), [sym("-"), sym("n"), 1n]]],
      [
        sym("fn"),
        [[sym("vec"), sym("i64"), sym("m")], [sym("vec"), sym("i64"), sym("n")]],
        [sym("vec"), sym("i64"), [sym("+"), sym("m"), sym("n")]]
      ],
      [sym("record"), [sym(":v"), [sym("vec"), sym("i64"), sym("n")]], [sym(":w"), [sym("f64-vec"), 4n]]]
    ],
    ((ty) => {
      return xaoTypeExprPWith(ty, tp, null);
    })
  );
  const ok8v = xaoTypeExprPWith(
    [
      sym("vec"),
      sym("i64"),
      [sym("+"), sym("v1"), sym("v2"), sym("v3"), sym("v4"), sym("v5"), sym("v6"), sym("v7"), sym("v8")]
    ],
    tp9,
    null
  );
  const ok9term = xaoTypeExprPWith(
    [
      sym("vec"),
      sym("i64"),
      [
        sym("+"),
        1n,
        [sym("+"), sym("v1"), sym("v2"), sym("v3"), sym("v4"), sym("v5"), sym("v6"), sym("v7"), sym("v8")]
      ]
    ],
    tp9,
    null
  );
  const okRetNosplit = (
    al_equal(xaoSplitRetRefinementWith([sym("f64-vec"), [sym("+"), sym("m"), sym("n")]], tp), cons([sym("f64-vec"), [sym("+"), sym("m"), sym("n")]], null)) &&
    (
      al_equal(xaoSplitRetRefinementWith([sym("!i64-vec"), [sym("-"), sym("n"), 1n]], tp), cons([sym("!i64-vec"), [sym("-"), sym("n"), 1n]], null)) &&
      al_equal(xaoSplitRetRefinementWith(
        [
          [sym("f64-vec"), [sym("+"), sym("m"), sym("n")]],
          [sym(">"), [sym("f64-vec-len"), sym("result")], 0n]
        ],
        tp
      ), cons(
        [sym("f64-vec"), [sym("+"), sym("m"), sym("n")]],
        [sym(">"), [sym("f64-vec-len"), sym("result")], 0n]
      ))
    )
  );
  return xaoStReport(
    "t21c-len-grammar-accept",
    (
      al_truthy(okPos)
        ? (al_truthy(ok8v) ? (al_truthy(ok9term) ? okRetNosplit : null) : null)
        : null
    ),
    "compound linear lengths across six families, !/&, (? ...), fn, 8 vars, 9-term sum, and return split"
  );
}

/** Verify linear length grammar rejections: C1 negative const, C2 nonlinear, C7 budgets/overflow, C8 ops, C9 record field. */
// local
/** @caps !io */
function xaoStT21LenGrammarRej(): boolean {
  const tp = mapPut(mapPut(new Map(), "m", true), "n", true);
  const tp9 = xaoStT21NineTpset();
  const okNeg = xaoProperListAllP(
    [
      [sym("vec"), sym("i64"), [sym("-"), 2n, 5n]],
      [sym("f64-vec"), [sym("-"), 0n, 1n]],
      [sym("vec"), sym("i64"), [sym("*"), sym("m"), sym("n")]],
      [sym("f64-vec"), [sym("*"), [sym("+"), sym("m"), 1n], [sym("+"), sym("n"), 1n]]],
      [sym("vec"), sym("i64"), [sym("/"), sym("n"), 2n]],
      [sym("vec"), sym("i64"), [sym("mod"), sym("n"), 2n]],
      [sym("vec"), sym("i64"), [sym("+"), sym("n")]],
      [sym("vec"), sym("i64"), [sym("+"), 1n, 2n, 3n, 4n, 5n, 6n, 7n, 8n, 9n]],
      [sym("vec"), sym("i64"), [sym("-"), sym("n")]],
      [sym("vec"), sym("i64"), [sym("-"), sym("m"), sym("n"), 1n]],
      [sym("vec"), sym("i64"), [sym("*"), -1n, sym("n")]],
      [sym("vec"), sym("i64"), [sym("*"), 1048577n, sym("n")]],
      [sym("vec"), sym("i64"), [sym("*"), 1048576n, [sym("*"), 2n, sym("n")]]],
      [sym("vec"), sym("i64"), [sym("+"), 1048576n, 1n]],
      [sym("vec"), sym("i64"), [sym("+"), sym("m"), sym("k")]],
      [sym("vec"), sym("n"), [sym("+"), sym("n"), 1n]],
      [sym("list"), [sym("i64-vec"), [sym("+"), sym("m"), sym("n")]]],
      [sym("record"), [sym(":v"), [sym("vec"), sym("i64"), [sym("+"), sym("m"), sym("n")]]]],
      [sym("vec"), sym("i64"), xaoStT21DeepLen(9n)]
    ],
    ((ty) => {
      return al_bool((xaoTypeExprPWith(ty, tp, true) === null));
    })
  );
  const ok9v = al_bool((xaoTypeExprPWith(
    [
      sym("vec"),
      sym("i64"),
      [
        sym("+"),
        sym("v1"),
        [sym("+"), sym("v2"), sym("v3"), sym("v4"), sym("v5"), sym("v6"), sym("v7"), sym("v8"), sym("v9")]
      ]
    ],
    tp9,
    true
  ) === null));
  return xaoStReport(
    "t21c-len-grammar-reject",
    (al_truthy(okNeg) ? ok9v : null),
    "C1 negative const, C2 nonlinear, C7 budgets/canon overflow, C8 ops, C9 record field, role clash rejected"
  );
}

/** Verify the six Pillar C builtins are pure and allocating (never total, never int/fix, never dropped, shadowing respected). */
// local
/** @caps !io */
function xaoStT21BuiltinsAndGuards(laws: unknown): boolean {
  const biOps = [
    sym("vec-append"),
    sym("vec-push"),
    sym("vec-sub"),
    sym("vec-take"),
    sym("vec-drop"),
    sym("vec-tail")
  ];
  const okPure = xaoProperListAllP(
    biOps,
    ((op) => {
      return xaoPureOpP(op);
    })
  );
  const okNontotal = (
    al_bool((xaoTotalExprP(
      [sym("vec-append"), sym("a"), sym("b")],
      mapPut(mapPut(new Map(), sym("a"), true), sym("b"), true),
      new Map()
    ) === null)) &&
    (
      al_bool((xaoTotalExprP([sym("vec-push"), sym("v"), 1n], mapPut(new Map(), sym("v"), true), new Map()) === null)) &&
      (
        al_bool((xaoTotalExprP([sym("vec-sub"), sym("v"), 0n, 1n], mapPut(new Map(), sym("v"), true), new Map()) === null)) &&
        (
          al_bool((xaoTotalExprP([sym("vec-take"), sym("v"), 1n], mapPut(new Map(), sym("v"), true), new Map()) === null)) &&
          (
            al_bool((xaoTotalExprP([sym("vec-drop"), sym("v"), 1n], mapPut(new Map(), sym("v"), true), new Map()) === null)) &&
            (
              al_bool((xaoTotalExprP([sym("vec-tail"), sym("v")], mapPut(new Map(), sym("v"), true), new Map()) === null)) &&
              (
                al_bool((xaoIntResultP([sym("vec-push"), sym("v"), 1n], new Map(), new Map()) === null)) &&
                al_bool((xaoFixResultP([sym("vec-tail"), sym("v")], new Map(), new Map()) === null))
              )
            )
          )
        )
      )
    )
  );
  const okShadow = (
    al_truthy(xaoPureExprP([sym("vec-append"), sym("a"), sym("b")]))
      ? (
        al_bool((xaoPureExprShP(
          [sym("vec-append"), sym("a"), sym("b")],
          mapPut(new Map(), sym("vec-append"), true),
          null
        ) === null)) &&
        (
          al_bool((xaoPureExprShP(
            [sym("vec-push"), sym("v"), sym("x")],
            mapPut(new Map(), sym("vec-push"), true),
            null
          ) === null)) &&
          (
            al_bool((xaoPureExprShP([sym("vec-sub"), sym("v"), 0n, 1n], mapPut(new Map(), sym("vec-sub"), true), null) === null)) &&
            (
              al_bool((xaoPureExprShP([sym("vec-take"), sym("v"), 1n], mapPut(new Map(), sym("vec-take"), true), null) === null)) &&
              (
                al_bool((xaoPureExprShP([sym("vec-drop"), sym("v"), 1n], mapPut(new Map(), sym("vec-drop"), true), null) === null)) &&
                al_bool((xaoPureExprShP([sym("vec-tail"), sym("v")], mapPut(new Map(), sym("vec-tail"), true), null) === null))
              )
            )
          )
        )
      )
      : null
  );
  return xaoAllPass(
    xaoStReport(
      "t21c-builtins-pure-nontotal-shadow",
      (al_truthy(okPure) ? (al_truthy(okNontotal) ? okShadow : null) : null),
      "six builtins are pure, non-total, non-int, and respect lexical shadowing"
    ),
    xaoStCheckProg(
      "t21c-no-drop-partial-and-guards-preserved",
      ("(def (f m n) ((a (vec i64 m)) (b (vec i64 n)) (k i64)) -> (vec i64 (+ m n))\n" + "  (let ((_dead (car (cons 1 (vec-tail a)))))\n" + "    (if (fx>= k 0) (vec-append a (vec-sub b (fx+ 0 0) (len b))) (vec-append a b))))\n" + "(def (g n) ((v (f64-vec n)) (x i64)) -> (f64-vec (+ n 1))\n" + "  (vec-push v (fx+ x 0)))\n" + "(def keep-guard ((a (vec i64)) (b (vec i64))) -> (vec i64)\n" + "  (if (fx= (len a) (len b)) (vec-append a b) (vec-append a b)))\n" + "(def keep-nonint ((v (vec i64))) -> i64\n" + "  (let ((x (vec-push v 1))) (fx+ x 0)))\n" + "(def (clash n) ((a (vec n (+ n 1)))) -> i64 (fx+ 1 2))\n" + "(def (bad-rec m n) ((r (record (:v (vec i64 (+ m n)))))) -> i64 (fx+ 1 2))\n"),
      [
        [
          sym("def"),
          [sym("f"), sym("m"), sym("n")],
          [
            [sym("a"), [sym("vec"), sym("i64"), sym("m")]],
            [sym("b"), [sym("vec"), sym("i64"), sym("n")]],
            [sym("k"), sym("i64")]
          ],
          sym("->"),
          [sym("vec"), sym("i64"), [sym("+"), sym("m"), sym("n")]],
          [
            sym("let"),
            [[sym("_dead"), [sym("car"), [sym("cons"), 1n, [sym("vec-tail"), sym("a")]]]]],
            [
              sym("if"),
              [sym("fx>="), sym("k"), 0n],
              [sym("vec-append"), sym("a"), [sym("vec-sub"), sym("b"), 0n, [sym("len"), sym("b")]]],
              [sym("vec-append"), sym("a"), sym("b")]
            ]
          ]
        ],
        [
          sym("def"),
          [sym("g"), sym("n")],
          [[sym("v"), [sym("f64-vec"), sym("n")]], [sym("x"), sym("i64")]],
          sym("->"),
          [sym("f64-vec"), [sym("+"), sym("n"), 1n]],
          [sym("vec-push"), sym("v"), sym("x")]
        ],
        [
          sym("def"),
          sym("keep-guard"),
          [[sym("a"), [sym("vec"), sym("i64")]], [sym("b"), [sym("vec"), sym("i64")]]],
          sym("->"),
          [sym("vec"), sym("i64")],
          [
            sym("if"),
            [sym("fx="), [sym("len"), sym("a")], [sym("len"), sym("b")]],
            [sym("vec-append"), sym("a"), sym("b")],
            [sym("vec-append"), sym("a"), sym("b")]
          ]
        ],
        [
          sym("def"),
          sym("keep-nonint"),
          [[sym("v"), [sym("vec"), sym("i64")]]],
          sym("->"),
          sym("i64"),
          [sym("let"), [[sym("x"), [sym("vec-push"), sym("v"), 1n]]], [sym("fx+"), sym("x"), 0n]]
        ],
        [
          sym("def"),
          [sym("clash"), sym("n")],
          [[sym("a"), [sym("vec"), sym("n"), [sym("+"), sym("n"), 1n]]]],
          sym("->"),
          sym("i64"),
          [sym("fx+"), 1n, 2n]
        ],
        [
          sym("def"),
          [sym("bad-rec"), sym("m"), sym("n")],
          [[sym("r"), [sym("record"), [sym(":v"), [sym("vec"), sym("i64"), [sym("+"), sym("m"), sym("n")]]]]]],
          sym("->"),
          sym("i64"),
          [sym("fx+"), 1n, 2n]
        ]
      ],
      laws
    ),
    xaoStCheckProg(
      "t21c-shadowed-builtin-opaque",
      ("(def vec-push (v x) !io (print x) v)\n" + "(def caller ((v (vec i64)) (x i64)) -> (vec i64) !io\n" + "  (if (fx= x 0) (vec-push v (fx+ x 0)) (vec-push v x)))\n" + "(def local-shadow ((v (vec i64)) (x i64)) -> i64\n" + "  (let ((vec-tail (lambda (u) (fx+ 1 2)))) (car (cons (fx+ x 0) (funcall vec-tail v)))))\n"),
      [
        [sym("def"), sym("vec-push"), [sym("v"), sym("x")], sym("!io"), [sym("print"), sym("x")], sym("v")],
        [
          sym("def"),
          sym("caller"),
          [[sym("v"), [sym("vec"), sym("i64")]], [sym("x"), sym("i64")]],
          sym("->"),
          [sym("vec"), sym("i64")],
          sym("!io"),
          [
            sym("if"),
            [sym("fx="), sym("x"), 0n],
            [sym("vec-push"), sym("v"), sym("x")],
            [sym("vec-push"), sym("v"), sym("x")]
          ]
        ],
        [
          sym("def"),
          sym("local-shadow"),
          [[sym("v"), [sym("vec"), sym("i64")]], [sym("x"), sym("i64")]],
          sym("->"),
          sym("i64"),
          [
            sym("let"),
            [[sym("vec-tail"), [sym("lambda"), [sym("u")], 3n]]],
            [sym("car"), [sym("cons"), sym("x"), [sym("funcall"), sym("vec-tail"), sym("v")]]]
          ]
        ]
      ],
      laws
    )
  );
}

/** Run all Wave-T21 Pillar C optimizer self-tests. */
/** @caps !io */
export function xaoStTestT21(laws: unknown): boolean {
  return xaoAllPass(xaoStT21LenGrammarOk(), xaoStT21LenGrammarRej(), xaoStT21BuiltinsAndGuards(laws));
}

