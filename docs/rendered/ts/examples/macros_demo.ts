// [Alien pure view (ts) | 17 fns, 0 structs | 1 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
type AlRecord<T> = ReadonlyMap<symbol, T[keyof T]>;
function cons<A, B>(a: A, b: B): [A, B] { return [a, b]; }
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x: any): string => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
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
function al_idx(i: any): number { // integer index (BigInt) -> JS Number for array/string access; a float index is an error as in Alien
  if (typeof i !== "bigint") throw new TypeError("index must be an integer");
  return Number(i);
}
function al_at(v: any, i: any): any { // at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
  if (v === null) return null;
  const b = typeof v === "string" ? al_bytes(v) : v; // strings are byte strings (UTF-8)
  const k = i < 0 ? b.length + al_idx(i) : al_idx(i);
  if (k < 0 || k >= b.length) throw new Error("Index out of bounds");
  return (b instanceof Uint8Array || b instanceof Int32Array) ? BigInt(b[k]) : b[k]; // integer-typed arrays hold Numbers: widen to BigInt
}
function al_len(v: any): any { // len: nil -> 0n, strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
  if (v === null) return 0n;
  return BigInt(typeof v === "string" ? al_bytes(v).length : (v instanceof Map ? v.size : v.length));
}
function al_map_get_or(m: any, k: any, d: any): any { // preserves nil values when key is present
  if (!(m instanceof Map)) throw new TypeError("map-get-or: expected map");
  return m.has(k) ? m.get(k) : d;
}
function al_div(a: any, b: any): any { // integers (BigInt): floored division (rounds toward -infinity); f64: true division; mixing is an error
  if (typeof a === "bigint" && typeof b === "bigint") {
    if (b === 0n) throw new Error("division by zero");
    const q = a / b; return (a % b !== 0n && (a < 0n) !== (b < 0n)) ? q - 1n : q;
  }
  if (typeof a === "number" && typeof b === "number") return a / b;
  throw new TypeError("Cannot mix integer and float operands");
}
function al_mod(a: any, b: any): any { // integer floored modulo: result has the sign of b
  if (typeof a !== "bigint" || typeof b !== "bigint") throw new TypeError("mod expects integer operands");
  if (b === 0n) throw new Error("division by zero");
  const m = a % b;
  return (m !== 0n && (m < 0n) !== (b < 0n)) ? m + b : m;
}

import * as macros from "./macros";

import * as result from "./result";

/** Map associating string keys with 64-bit integer scores for lookup demos. */
export type ScoreMap = ReadonlyMap<string, bigint>;

/** Nullable score used by the nil-short-circuiting macro examples. */
export type OptScore = bigint | null;

/** Fixed-shape card pairing an entry label with its normalized score. */
export type ScoreCard = [string, bigint];

/** Closed-union payload of a parse-positive result: the accepted score or its error message. */
export type ParseOut = bigint | string;

/** Request record demonstrating Wave-T18A structural record patterns with an optional :timeout field. */
export type JobReq = AlRecord<{ ":kind": string; ":path": string; ":timeout"?: bigint | null }>;

/** Closed union matched exhaustively via nil, (: p T) type patterns, and open record patterns. */
export type EventPayload = bigint | string | JobReq | null;

/** Strict element type for tagged demo summary rows (zero explicit 'any'). */
export type DemoAtom = string | bigint | readonly bigint[] | [string, ParseOut] | null;

/** Strict top-level entry in the demo summary list. */
export type DemoRow = string | readonly DemoAtom[];

export type Score = bigint & { readonly __brand: "Score" };

/** Increments a number by 1; used as a bare-symbol step in some-> demos. */
// local
function inc(n: bigint): bigint {
  return (n + 1n);
}

/** Doubles a number; used as a bare-symbol step in -> and cond-> demos. */
// local
function dbl(n: bigint): bigint {
  return (n * 2n);
}

/** Returns the map value only when strictly positive, yielding nil otherwise as a typed (? i64). */
// local
function lookupPos(m: ScoreMap, key: string): OptScore {
  const v = al_map_get_or(m, key, 0n);
  if ((v > 0n)) {
    return v;
  } else {
    return null;
  }
}

/** Halves even integers and returns nil for odd ones as (? i64) to drive nil-short-circuiting pipelines. */
// local
function safeHalf(n: bigint): OptScore {
  if ((al_mod(n, 2n) === 0n)) {
    return al_div(n, 2n);
  } else {
    return null;
  }
}

/** Narrows a nullable OptScore to a guaranteed i64 via flow-sensitive null checking. */
// local
function scoreOr(v: OptScore, fallback: bigint): bigint {
  if ((!(v === null))) {
    return v;
  } else {
    return fallback;
  }
}

/** Splits an integer into quotient and remainder using statically checked multiple return values. */
// local
function splitScore(n: bigint): [bigint, bigint] {
  return [al_div(n, 2n), al_mod(n, 2n)];
}

/** Packs a label and narrowed optional score into a fixed-arity heterogeneous (tuple str i64). */
// local
function makeScoreCard(label: string, v: OptScore): ScoreCard {
  return [label, scoreOr(v, 0n)];
}

/** Applies an effect-polymorphic unary transform (fn (i64) i64 !e) to an integer score. */
// local
/** @caps !e */
function applyScore(f: ((a0: bigint) => bigint), n: bigint): bigint {
  return f(n);
}

/**
 * Wraps positive numbers in (ok . n) and others in (err . msg) to exercise let-ok unwrapping,
 * widening each payload into the closed union (or i64 str).
 */
// local
function parsePositive(n: bigint): [string, ParseOut] {
  if ((n > 0n)) {
    const v: ParseOut = n;
    return cons(sym("ok"), v);
  } else {
    const v: ParseOut = "non-positive";
    return cons(sym("err"), v);
  }
}

/** Narrows a let-ok payload to i64 by ruling out the str alternative, falling back to 0 on a message. */
// local
function parseOutI64(v: ParseOut): bigint {
  if (stringp(v)) {
    return 0n;
  } else {
    return v;
  }
}

/** Wraps positive integers in result/Ok and non-positive ones in result/Err for let-result demos. */
// local
function checkPosRes(n: bigint): result.Result<bigint, string> {
  if ((n > 0n)) {
    return result.ok(n);
  } else {
    return result.err("non-positive");
  }
}

/** Looks up a strictly positive score as a typed Option for let-some and do-with demos. */
// local
function lookupPosOpt(m: ScoreMap, key: string): result.Option<bigint> {
  const v = al_map_get_or(m, key, 0n);
  if ((v > 0n)) {
    return result.some(v);
  } else {
    return result.none();
  }
}

/** Routes a JobReq exhaustively using Wave-T18A structural record patterns and an :opt default. */
// local
function routeJob(q: JobReq): bigint {
  const __xar_t18_tmp183 = q;
  const __xar_t18_tmp184 = (__xar_t18_tmp183 instanceof Map);
  const __xar_t18_tmp185 = (al_truthy(__xar_t18_tmp184) ? ((__xar_t18_tmp183).get(sym(":kind")) ?? null) : null);
  const __xar_t18_tmp186 = (
    al_truthy(__xar_t18_tmp184)
      ? ((__xar_t18_tmp185 === null) ? (__xar_t18_tmp183).has(sym(":kind")) : true)
      : null
  );
  const __xar_t18_tmp187 = (
    al_truthy((al_truthy(__xar_t18_tmp184) ? __xar_t18_tmp186 : null))
      ? (al_equal(__xar_t18_tmp185, "GET") === true)
      : null
  );
  const __xar_t18_tmp188 = (al_truthy(__xar_t18_tmp187) ? ((__xar_t18_tmp183).get(sym(":path")) ?? null) : null);
  const __xar_t18_tmp189 = (
    al_truthy(__xar_t18_tmp187)
      ? ((__xar_t18_tmp188 === null) ? (__xar_t18_tmp183).has(sym(":path")) : true)
      : null
  );
  const __xar_t18_tmp190 = (al_truthy(__xar_t18_tmp187) ? __xar_t18_tmp189 : null);
  const __xar_t18_tmp191 = (al_truthy(__xar_t18_tmp190) ? ((__xar_t18_tmp183).get(sym(":timeout")) ?? null) : null);
  const __xar_t18_tmp192 = (
    al_truthy(__xar_t18_tmp190)
      ? ((__xar_t18_tmp191 === null) ? (__xar_t18_tmp183).has(sym(":timeout")) : true)
      : null
  );
  if ((al_truthy(__xar_t18_tmp190) &&
    (BigInt((__xar_t18_tmp183).size) === (((al_truthy(__xar_t18_tmp192) ? 1n : 0n)) + (1n) + (1n))))) {
    const __xar_t18_tmp193 = (al_truthy(__xar_t18_tmp192) ? __xar_t18_tmp191 : 5000n);
    const p = __xar_t18_tmp188;
    const tmo = __xar_t18_tmp193;
    return (al_len(p) + tmo);
  } else {
    const __xar_t18_tmp184_2 = (__xar_t18_tmp183 instanceof Map);
    const __xar_t18_tmp185_2 = (al_truthy(__xar_t18_tmp184_2) ? ((__xar_t18_tmp183).get(sym(":kind")) ?? null) : null);
    const __xar_t18_tmp186_2 = (
      al_truthy(__xar_t18_tmp184_2)
        ? ((__xar_t18_tmp185_2 === null) ? (__xar_t18_tmp183).has(sym(":kind")) : true)
        : null
    );
    const __xar_t18_tmp187_2 = (al_truthy(__xar_t18_tmp184_2) ? __xar_t18_tmp186_2 : null);
    const __xar_t18_tmp188_2 = (al_truthy(__xar_t18_tmp187_2) ? ((__xar_t18_tmp183).get(sym(":path")) ?? null) : null);
    const __xar_t18_tmp189_2 = (
      al_truthy(__xar_t18_tmp187_2)
        ? ((__xar_t18_tmp188_2 === null) ? (__xar_t18_tmp183).has(sym(":path")) : true)
        : null
    );
    const __xar_t18_tmp190_2 = (al_truthy(__xar_t18_tmp187_2) ? __xar_t18_tmp189_2 : null);
    const __xar_t18_tmp191_2 = (al_truthy(__xar_t18_tmp190_2) ? ((__xar_t18_tmp183).get(sym(":timeout")) ?? null) : null);
    const __xar_t18_tmp192_2 = (
      al_truthy(__xar_t18_tmp190_2)
        ? ((__xar_t18_tmp191_2 === null) ? (__xar_t18_tmp183).has(sym(":timeout")) : true)
        : null
    );
    if ((al_truthy(__xar_t18_tmp190_2) &&
      (BigInt((__xar_t18_tmp183).size) === (((al_truthy(__xar_t18_tmp192_2) ? 1n : 0n)) + (1n) + (1n))))) {
      const k = __xar_t18_tmp185_2;
      return al_len(k);
    } else {
      throw new Error("Match failure");
    }
  }
}

/** Summarizes an EventPayload exhaustively via nil, (: p T) type patterns, and an open record pattern. */
// local
function describePayload(v: EventPayload): bigint {
  const __xar_t18_tmp183 = v;
  if ((__xar_t18_tmp183 === null)) {
    return 0n;
  } else if ((typeof __xar_t18_tmp183 === "bigint" && __xar_t18_tmp183 >= -(1n << 60n) && __xar_t18_tmp183 < (1n << 60n))) {
    const n = (__xar_t18_tmp183 as bigint);
    return n;
  } else if ((__xar_t18_tmp183 === true || typeof __xar_t18_tmp183 === "symbol")) {
    const tag = __xar_t18_tmp183;
    return al_len(al_str(tag));
  } else {
    const __xar_t18_tmp184 = (__xar_t18_tmp183 instanceof Map);
    const __xar_t18_tmp185 = (al_truthy(__xar_t18_tmp184) ? ((__xar_t18_tmp183).get(sym(":path")) ?? null) : null);
    const __xar_t18_tmp186 = (
      al_truthy(__xar_t18_tmp184)
        ? ((__xar_t18_tmp185 === null) ? (__xar_t18_tmp183).has(sym(":path")) : true)
        : null
    );
    if ((al_truthy(__xar_t18_tmp184) && al_truthy(__xar_t18_tmp186))) {
      const p = __xar_t18_tmp185;
      return al_len(p);
    } else {
      throw new Error("Match failure");
    }
  }
}

/** Exercises Wave-T18A record patterns, :opt defaults, typed union match, and if-some/when-some/if-match. */
// local
function demoT18a(scores: ScoreMap): readonly DemoAtom[] {
  const getDflt: JobReq = new Map<any, any>([[sym(":kind"), "GET"], [sym(":path"), "/jobs"]]);
  const getFast: JobReq = new Map<any, any>([[sym(":kind"), "GET"], [sym(":path"), "/jobs"], [sym(":timeout"), 75n]]);
  const postReq: JobReq = new Map<any, any>([[sym(":kind"), "POST"], [sym(":path"), "/jobs"]]);
  const pNil: EventPayload = null;
  const pInt: EventPayload = 17n;
  const pSym: EventPayload = sym("hello");
  const pReq: EventPayload = getDflt;
  const rDflt = routeJob(getDflt);
  const rFast = routeJob(getFast);
  const rPost = routeJob(postReq);
  const uSum = ((describePayload(pNil) + describePayload(pInt)) + (describePayload(pSym) + describePayload(pReq)));
  const isChain = (() => {
    const __xar_t18_tmp183 = lookupPos(scores, "alpha");
    const __xar_t18_tmp184 = (
      (__xar_t18_tmp183 === null)
        ? null
        : (() => {
          const x = __xar_t18_tmp183;
          return safeHalf(x);
        })()
    );
    if ((__xar_t18_tmp184 === null)) {
      return 0n;
    } else {
      const y = __xar_t18_tmp184;
      const x = __xar_t18_tmp183;
      return (x + y);
    }
  })();
  const wsHit = (() => {
    const __xar_t18_tmp183 = lookupPos(scores, "alpha");
    if ((__xar_t18_tmp183 === null)) {
      return null;
    } else {
      const x = __xar_t18_tmp183;
      return (x + 2n);
    }
  })();
  const imRec = (() => {
    const __xar_t18_tmp183 = getDflt;
    const __xar_t18_tmp184 = (__xar_t18_tmp183 instanceof Map);
    const __xar_t18_tmp185 = (al_truthy(__xar_t18_tmp184) ? ((__xar_t18_tmp183).get(sym(":kind")) ?? null) : null);
    const __xar_t18_tmp186 = (
      al_truthy(__xar_t18_tmp184)
        ? ((__xar_t18_tmp185 === null) ? (__xar_t18_tmp183).has(sym(":kind")) : true)
        : null
    );
    const __xar_t18_tmp187 = (
      al_truthy((al_truthy(__xar_t18_tmp184) ? __xar_t18_tmp186 : null))
        ? (al_equal(__xar_t18_tmp185, "GET") === true)
        : null
    );
    const __xar_t18_tmp188 = (al_truthy(__xar_t18_tmp187) ? ((__xar_t18_tmp183).get(sym(":timeout")) ?? null) : null);
    const __xar_t18_tmp189 = (
      al_truthy(__xar_t18_tmp187)
        ? ((__xar_t18_tmp188 === null) ? (__xar_t18_tmp183).has(sym(":timeout")) : true)
        : null
    );
    if (al_truthy(__xar_t18_tmp187)) {
      const __xar_t18_tmp190 = (al_truthy(__xar_t18_tmp189) ? __xar_t18_tmp188 : 250n);
      const tmo = __xar_t18_tmp190;
      return tmo;
    } else {
      return 0n;
    }
  })();
  const imTy = (() => {
    const __xar_t18_tmp183 = pInt;
    if ((typeof __xar_t18_tmp183 === "bigint" && __xar_t18_tmp183 >= -(1n << 60n) && __xar_t18_tmp183 < (1n << 60n))) {
      const n = (__xar_t18_tmp183 as bigint);
      return (n * 2n);
    } else {
      return 0n;
    }
  })();
  return [
    sym("t18a"),
    sym("route-dflt"),
    rDflt,
    sym("route-fast"),
    rFast,
    sym("route-post"),
    rPost,
    sym("union-sum"),
    uSum,
    sym("if-some"),
    isChain,
    sym("when-some"),
    scoreOr(wsHit, 0n),
    sym("if-match-rec"),
    imRec,
    sym("if-match-ty"),
    imTy
  ];
}

/** Widens any DemoAtom value uniformly so heterogeneous summary rows check under --strict-types. */
// local
function da(x: DemoAtom): DemoAtom {
  return x;
}

/** Exercises all 15 standard macros from lib/macros.aln alongside compiler-native newtype and typed forms. */
export function demo(): readonly DemoRow[] {
  const scores: ScoreMap = new Map<any, any>([["alpha", 10n], ["beta", 0n]]);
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
  const nt = ((42n as Score) as bigint);
  const lr = (() => {
    // let-result: short-circuits on Err
    const x = unwrapOk(checkPosRes(7n));
    const y = unwrapOk(checkPosRes((x + 3n)));
    return result.ok((y * 2n));
  })();
  const ls = (() => {
    // let-some: short-circuits on None
    const x = unwrapSome(lookupPosOpt(scores, "alpha"));
    const y = unwrapSome(result.some(5n));
    return result.some((x + y));
  })();
  const dw = doWith(
    result.optionAndThen,
    (x(lookupPosOpt(scores, "alpha")))(_(result.some(0n)), y(result.some(2n))),
    result.some((x * y))
  );
  const card = makeScoreCard("alpha", lookupPos(scores, "alpha"));
  const boosted = applyScore(((x: bigint): bigint => {
    return (x + 1n);
  }), al_at(card, 1n));
  const splitSum = (() => {
    const [q, r]: [bigint, bigint] = splitScore(boosted);
    return (q + r);
  })();
  const r1: readonly DemoAtom[] = [
    da(sym("when")),
    da(a),
    da(sym("unless")),
    da(b),
    da(sym("if-let")),
    da(c),
    da(sym("when-let")),
    da(d)
  ];
  const r2: readonly DemoAtom[] = [sym("thread"), e, sym("doto"), f, sym("let-ok"), g, sym("cond-let"), h];
  const r3: readonly DemoAtom[] = [
    da(sym("some-ok")),
    da(i),
    da(sym("some-nil")),
    da(j),
    da(sym("as")),
    da(k),
    da(sym("cond")),
    da(l),
    da(sym("and-let")),
    da(m)
  ];
  const r4: readonly DemoAtom[] = [
    da(sym("newtype")),
    da(nt),
    da(sym("let-result")),
    da(result.resultUnwrapOr(lr, 0n)),
    da(sym("let-some")),
    da(result.optionUnwrapOr(ls, 0n)),
    da(sym("do-with")),
    da(result.optionUnwrapOr(dw, 0n))
  ];
  const r5: readonly DemoAtom[] = [sym("card-label"), al_at(card, 0n), sym("boosted"), boosted, sym("split-sum"), splitSum];
  const r6: readonly DemoAtom[] = demoT18a(scores);
  return [sym("macros-ok"), r1, r2, r3, r4, r5, r6];
}

