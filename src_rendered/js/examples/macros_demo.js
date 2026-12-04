// [Alien pure view (js) | 13 fns, 0 structs | 1 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s) => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_bool = (x) => (x ? true : null); // Alien predicates return true or null (nil)
function al_bytes(s) { // UTF-8 bytes of a string; a lone surrogate U+DC80..U+DCFF stands for the raw byte 0x80..0xFF
  const out = [];
  for (const ch of s) {
    const c = ch.codePointAt(0);
    if (c >= 0xDC80 && c <= 0xDCFF) out.push(c - 0xDC00);
    else for (const b of new TextEncoder().encode(ch)) out.push(b);
  }
  return Uint8Array.from(out);
}
function al_idx(i) { // integer index (BigInt) -> JS Number for array/string access; a float index is an error as in Alien
  if (typeof i !== "bigint") throw new TypeError("index must be an integer");
  return Number(i);
}
function al_at(v, i) { // at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
  if (v === null) return null;
  const b = typeof v === "string" ? al_bytes(v) : v; // strings are byte strings (UTF-8)
  const k = i < 0 ? b.length + al_idx(i) : al_idx(i);
  if (k < 0 || k >= b.length) throw new Error("Index out of bounds");
  return (b instanceof Uint8Array || b instanceof Int32Array) ? BigInt(b[k]) : b[k]; // integer-typed arrays hold Numbers: widen to BigInt
}
function al_map_get_or(m, k, d) { // preserves nil values when key is present
  if (!(m instanceof Map)) throw new TypeError("map-get-or: expected map");
  return m.has(k) ? m.get(k) : d;
}
function al_div(a, b) { // integers (BigInt): floored division (rounds toward -infinity); f64: true division; mixing is an error
  if (typeof a === "bigint" && typeof b === "bigint") {
    if (b === 0n) throw new Error("division by zero");
    const q = a / b; return (a % b !== 0n && (a < 0n) !== (b < 0n)) ? q - 1n : q;
  }
  if (typeof a === "number" && typeof b === "number") return a / b;
  throw new TypeError("Cannot mix integer and float operands");
}
function al_mod(a, b) { // integer floored modulo: result has the sign of b
  if (typeof a !== "bigint" || typeof b !== "bigint") throw new TypeError("mod expects integer operands");
  if (b === 0n) throw new Error("division by zero");
  const m = a % b;
  return (m !== 0n && (m < 0n) !== (b < 0n)) ? m + b : m;
}

// import macros

// import result as result

/** Map associating string keys with 64-bit integer scores for lookup demos. */
/** @typedef {ReadonlyMap<string, bigint>} ScoreMap */

/** Nullable score used by the nil-short-circuiting macro examples. */
/** @typedef {(bigint | null)} OptScore */

/** Fixed-shape card pairing an entry label with its normalized score. */
/** @typedef {[string, bigint]} ScoreCard */

/** Closed-union payload of a parse-positive result: the accepted score or its error message. */
/** @typedef {(bigint | string)} ParseOut */

newtype(score, i64);

/** Increments a number by 1; used as a bare-symbol step in some-> demos. */
// local
/** @param {bigint} n @returns {bigint} */
function inc(n) {
  return (n + 1n);
}

/** Doubles a number; used as a bare-symbol step in -> and cond-> demos. */
// local
/** @param {bigint} n @returns {bigint} */
function dbl(n) {
  return (n * 2n);
}

/** Returns the map value only when strictly positive, yielding nil otherwise as a typed (? i64). */
// local
/** @param {ScoreMap} m @param {string} key @returns {OptScore} */
function lookupPos(m, key) {
  const v = al_map_get_or(m, key, 0n);
  if ((v > 0n)) {
    return v;
  } else {
    return null;
  }
}

/** Halves even integers and returns nil for odd ones as (? i64) to drive nil-short-circuiting pipelines. */
// local
/** @param {bigint} n @returns {OptScore} */
function safeHalf(n) {
  if ((al_mod(n, 2n) === 0n)) {
    return al_div(n, 2n);
  } else {
    return null;
  }
}

/** Narrows a nullable OptScore to a guaranteed i64 via flow-sensitive null checking. */
// local
/** @param {OptScore} v @param {bigint} fallback @returns {bigint} */
function scoreOr(v, fallback) {
  if ((!(v === null))) {
    return v;
  } else {
    return fallback;
  }
}

/** Splits an integer into quotient and remainder using statically checked multiple return values. */
// local
/** @param {bigint} n @returns {[bigint, bigint]} */
function splitScore(n) {
  return [al_div(n, 2n), al_mod(n, 2n)];
}

/** Packs a label and narrowed optional score into a fixed-arity heterogeneous (tuple str i64). */
// local
/** @param {string} label @param {OptScore} v @returns {ScoreCard} */
function makeScoreCard(label, v) {
  return [label, scoreOr(v, 0n)];
}

/** Applies an effect-polymorphic unary transform (fn (i64) i64 !e) to an integer score. */
// local
/** @param {((a0: bigint) => bigint)} f @param {bigint} n @caps !e @returns {bigint} */
function applyScore(f, n) {
  return f(n);
}

/**
 * Wraps positive numbers in (ok . n) and others in (err . msg) to exercise let-ok unwrapping,
 * widening each payload into the closed union (or i64 str).
 */
// local
/** @param {bigint} n @returns {[string, ParseOut]} */
function parsePositive(n) {
  if ((n > 0n)) {
    const v = n;
    return cons(sym("ok"), v);
  } else {
    const v = "non-positive";
    return cons(sym("err"), v);
  }
}

/** Narrows a let-ok payload to i64 by ruling out the str alternative, falling back to 0 on a message. */
// local
/** @param {ParseOut} v @returns {bigint} */
function parseOutI64(v) {
  if (stringp(v)) {
    return 0n;
  } else {
    return v;
  }
}

/** Wraps positive integers in result/Ok and non-positive ones in result/Err for let-result demos. */
// local
/** @param {bigint} n @returns {result.Result<bigint, string>} */
function checkPosRes(n) {
  if ((n > 0n)) {
    return result.ok(n);
  } else {
    return result.err("non-positive");
  }
}

/** Looks up a strictly positive score as a typed Option for let-some and do-with demos. */
// local
/** @param {ScoreMap} m @param {string} key @returns {result.Option<bigint>} */
function lookupPosOpt(m, key) {
  const v = al_map_get_or(m, key, 0n);
  if ((v > 0n)) {
    return result.some(v);
  } else {
    return result.none();
  }
}

/** Exercises all 16 standard macros from lib/macros.aln alongside T7 typed helpers and returns a tagged summary list. */
/** @returns {readonly unknown[]} */
function demo() {
  const scores = new Map([["alpha", 10n], ["beta", 0n]]);
  const a = when(al_bool((3n > 2n)), 10n, 11n);
  const b = unless(null, 22n);
  const c = ifLet(v(lookupPos(scores, "alpha")), (v * 3n), 0n);
  const d = whenLet(v(lookupPos(scores, "alpha")), (v + 5n));
  const e = to(3n, 4n, dbl);
  const f = doto([1n, 2n], car(), cdr());
  const g = letOk(
    x(parsePositive(7n))(y(parsePositive((parseOutI64(x) + 3n)))),
    cons(sym("ok"), (parseOutI64(y) * 2n))
  );
  const h = condLet(
    v(lookupPos(scores, "beta"), (v + 100n)),
    v(lookupPos(scores, "alpha"), (v + 5n)),
    else_(0n)
  );
  const i = someTo(scores, lookupPos("alpha"), safeHalf, inc);
  const j = someTo(scores, lookupPos("beta"), safeHalf, inc);
  const k = asTo(3n, n, (n + 7n), (n * 2n), (100n - n));
  const l = condTo(10n, al_bool((2n > 1n)), 5n, al_bool((2n < 1n)), 99n, true, dbl);
  const m = andLetStar((x(lookupPos(scores, "alpha")))(y(safeHalf(x))), (x + y));
  const nt = scoreVal(makeScore(42n));
  const lr = letResult(x(checkPosRes(7n))(y(checkPosRes((x + 3n)))), result.ok((y * 2n)));
  const ls = letSome((x(lookupPosOpt(scores, "alpha")))(y(result.some(5n))), result.some((x + y)));
  const dw = doWith(
    result.optionAndThen,
    (x(lookupPosOpt(scores, "alpha")))(_(result.some(0n)), y(result.some(2n))),
    result.some((x * y))
  );
  const card = makeScoreCard("alpha", lookupPos(scores, "alpha"));
  const boosted = applyScore(((x) => {
    return (x + 1n);
  }), al_at(card, 1n));
  const splitSum = (() => {
    const [q, r] = splitScore(boosted);
    return (q + r);
  })();
  return [
    sym("macros-ok"),
    [sym("when"), a, sym("unless"), b, sym("if-let"), c, sym("when-let"), d],
    [sym("thread"), e, sym("doto"), f, sym("let-ok"), g, sym("cond-let"), h],
    [sym("some-ok"), i, sym("some-nil"), j, sym("as"), k, sym("cond"), l, sym("and-let"), m],
    [
      sym("newtype"),
      nt,
      sym("let-result"),
      result.resultUnwrapOr(lr, 0n),
      sym("let-some"),
      result.optionUnwrapOr(ls, 0n),
      sym("do-with"),
      result.optionUnwrapOr(dw, 0n)
    ],
    [sym("card-label"), al_at(card, 0n), sym("boosted"), boosted, sym("split-sum"), splitSum]
  ];
}

