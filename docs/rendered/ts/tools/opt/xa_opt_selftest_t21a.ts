// [Alien pure view (ts) | 4 fns, 0 structs | 4 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_truthy = (x: any) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x: any): any => (x ? true : null); // Alien predicates return true or null (nil)

/** Check that `newtype` is reserved for macros and rejected as a `->>` step head. */
// local
/** @caps !io */
function xaoStT21aReserved(): boolean {
  const badTh = xaoParseProgram("(def f ((x i64)) -> i64 (->> x (newtype UserId)))");
  const ok = (
    al_truthy(xaoMacroReservedP(sym("newtype")))
      ? (al_truthy(xaoThreadBadHeadP("newtype")) ? al_bool((head(badTh) === null)) : null)
      : null
  );
  return xaoStReport(
    "t21a-newtype-reserved-and-thread-bad-head",
    ok,
    "newtype reserved in xao-macro-reserved-p, xao-thread-bad-head-p, and rejected in ->>"
  );
}

/** Check that top-level and module newtypes pass through untouched and helper calls stay opaque while pure args optimize. */
// local
/** @caps (!io !fs-ro !try) */
function xaoStT21aPassthrough(laws: unknown): boolean {
  return xaoStT15Chk(
    "t21a-newtype-passthrough-and-opaque-helpers",
    ("(newtype UserId i64)\n" + "(newtype Price f64 amount)\n" + "(newtype (Id a) i64)\n" + "(newtype (Cb !e) (fn (i64) i64 !e))\n" + "(newtype Port (i64 p (and (>= p 1) (<= p 65535))))\n" + "(newtype Buf (!vec i64))\n" + "(module acct (export UserId make-userid userid-val) (newtype UserId i64))\n" + "(def use-nt ((u UserId) (p Price)) -> i64 (fx+ (userid-val (make-userid (fx+ 1 2))) (fx+ (userid-val u) 0)))\n" + "(def use-buf ((b !Buf)) -> Buf (buf-with-val b (buf-val b)))\n"),
    [
      "(newtype userid i64)",
      "(newtype price f64 amount)",
      "(newtype (id a) i64)",
      "(newtype (cb !e) (fn (i64) i64 !e))",
      "(newtype port (i64 p (and (>= p 1) (<= p 65535))))",
      "(newtype buf (!vec i64))",
      "(make-userid 3)",
      "(userid-val u)",
      "(buf-with-val b (buf-val b))"
    ],
    ["(fx+ 1 2)"],
    1n,
    laws
  );
}

/** Check that a newtype over exact `int` taints its accessor so fixnum-only laws do not rewrite across it. */
// local
/** @caps (!io !fs-ro !try) */
function xaoStT21aTaint(laws: unknown): boolean {
  return xaoStT15Chk(
    "t21a-newtype-int-accessor-tainted",
    ("(newtype BigId int)\n" + "(def bad ((x BigId)) -> i64 (fx* (bigid-val x) 8))\n" + "(def ok ((n i64)) -> i64 (fx+ n 0))\n"),
    ["(newtype bigid int)", "(fx* (bigid-val x) 8)", "(def ok ((n i64)) -> i64 n)"],
    ["(fx+ n 0)"],
    1n,
    laws
  );
}

/** Run all Wave-T21 Pillar A optimizer self-tests. */
/** @caps (!io !fs-ro !try) */
export function xaoStTestT21a(laws: unknown): boolean {
  return xaoAllPass(xaoStT21aReserved(), xaoStT21aPassthrough(laws), xaoStT21aTaint(laws));
}

