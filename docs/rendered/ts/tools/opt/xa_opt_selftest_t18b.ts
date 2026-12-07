// [Alien pure view (ts) | 3 fns, 0 structs | 3 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_truthy = (x: any) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)

/** Check that the optimizer separates type positions, effect arguments and expression positions. */
// local
/** @caps !io */
function xaoStT18bShapes(): boolean {
  return xaoStReport(
    "t18b-effect-arguments-and-reservations",
    (
      al_truthy(xaoFnHdrValidP([sym("lookup"), sym("a"), sym("!e"), sym(":where"), [sym("store"), sym("a"), sym("!e")]]))
        ? (
          al_truthy(xaoFnHdrValidP([sym("lookup"), sym("a"), sym(":where"), [sym("store"), sym("a"), [sym("!io"), sym("!fs")]]]))
            ? (
              (!(al_truthy(xaoFnHdrValidP([sym("lookup"), sym("a"), sym(":where"), [sym("store"), sym("!io")]]))))
                ? (
                  (!(al_truthy(xaoFnHdrValidP([sym("lookup"), sym("a"), sym(":where"), [sym("store"), sym("a"), sym("!io"), sym("b")]]))))
                    ? (
                      al_truthy(xaoOptTraitFormP(
                        [
                          sym("trait"),
                          [sym("store"), sym("s"), sym("!e")],
                          [sym("fetch"), [[sym("x"), sym("s")]], sym("->"), sym("str"), sym("!e")]
                        ]
                      ))
                        ? (
                          al_truthy(xaoOptParamImplFormP(
                            [
                              sym("impl"),
                              [sym("s"), sym("!e"), sym(":where"), [sym("store"), sym("s"), sym("!e")]],
                              [sym("store"), [sym("cached"), sym("s")], sym("!e")]
                            ]
                          ))
                            ? (
                              al_truthy(xaoOptImplFormP([sym("impl"), [sym("store"), sym("db"), [sym("!io"), sym("!fs")]]]))
                                ? (
                                  al_truthy(xaoTypeExprPWith(
                                    [sym("dyn"), [sym("store"), sym("!io"), [sym("="), [sym("item")], sym("i64")]]],
                                    null,
                                    true
                                  ))
                                    ? (al_truthy(xaoMacroReservedP(sym("pack-dyn"))) ? xaoThreadBadHeadP("pack-dyn") : null)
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
    "effectful trait headers, dyn associated bindings, and reserved pack-dyn"
  );
}

/** Exercise the ordinary program path: a pack's receiver optimizes, but its spec and impl bodies do not. */
// local
/** @caps (!io !fs-ro !try) */
function xaoStT18bOpaque(laws: unknown): boolean {
  return xaoStT15Chk(
    "t18b-pack-rewrites-only-operand",
    ("(trait (store s !e) (fetch ((x s)) -> i64 !e))\n" + "(impl (store i64) (def fetch ((x i64)) -> i64 (fx+ 5 6)))\n" + "(impl (store str (!io !fs)) (def fetch ((x str)) -> i64 (!io !fs) (fx+ 7 8)))\n" + "(impl (a !e :where (store a !e)) (store (list a) !e) (def fetch ((x (list a))) -> i64 !e (fx+ 9 10)))\n" + "(def wrapped () -> (dyn store) (pack-dyn (store !pure) (fx+ 1 2)))\n"),
    ["(trait (store s !e)", "(fx+ 5 6)", "(fx+ 7 8)", "(fx+ 9 10)", "(pack-dyn (store !pure) 3)"],
    ["(fx+ 1 2)"],
    1n,
    laws
  );
}

/** Run both syntax and non-vacuous rewrite regressions for the T18B optimizer path. */
/** @caps (!io !fs-ro !try) */
export function xaoStTestT18b(laws: unknown): boolean {
  return xaoAllPass(xaoStT18bShapes(), xaoStT18bOpaque(laws));
}

