// [Alien pure view (ts) | 326 fns, 0 structs | 0 effectful]
// effects: pmap=2
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x: any): string => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_truthy = (x: any) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x: any): any => (x ? true : null); // Alien predicates return true or null (nil)
const al_or = (a: any, b: any) => (al_truthy(a) ? a : b()); // Alien `or`: first non-nil operand
const al_eq = (a: any, b: any): any => (a === b ? true : null); // eq: identity (numbers by value; returns true or null)
function al_equal(a: any, b: any): any { // equal: structural; returns true or null
  if (a === b) return true;
  if (Array.isArray(a) !== Array.isArray(b)) return null;
  if (a instanceof Map && b instanceof Map) return (a.size === b.size && [...a].every(([k, v]) => b.has(k) && al_equal(v, b.get(k)) === true)) ? true : null;
  if (a && b && typeof a === "object" && typeof b === "object") {
    if (a.constructor !== b.constructor) return null;
    const ka = Object.keys(a), kb = Object.keys(b);
    return (ka.length === kb.length && ka.every((k) => Object.prototype.hasOwnProperty.call(b, k) && al_equal(a[k], b[k]) === true)) ? true : null;
  }
  return null;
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
function al_len(v: any): any { // len: strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
  return BigInt(typeof v === "string" ? al_bytes(v).length : (v instanceof Map ? v.size : v.length));
}
function al_sub(s: any, i: any, j: any): any { // sub: byte-string slice. APPROXIMATE: a cut inside a multi-byte character decodes to U+FFFD (JS strings cannot hold raw bytes)
  if (typeof s !== "string") return s.slice(al_idx(i), al_idx(j));
  return new TextDecoder().decode(al_bytes(s).slice(al_idx(i), al_idx(j)));
}
function al_vec_ref(v: any, i: any): any { // negative i counts from the end; out of range is an error
  const k = i < 0 ? v.length + al_idx(i) : al_idx(i);
  if (k < 0 || k >= v.length) throw new Error("Index out of bounds");
  return (v instanceof Uint8Array || v instanceof Int32Array) ? BigInt(v[k]) : v[k]; // integer-typed arrays hold Numbers: widen to BigInt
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
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/**
 * Maps one capability name to its bitmask (`io`=1, `fs-ro`=2, `fs-rw`=4, `fs`=6, `net`=8, `exec`=16,
 * `actors`=32, `jit`=64, `try`=128, `dyn`=256, `ffi`=512; composites `io+ffi`, `io+fs-ro`, `io+fs-rw` OR theirs).
 */
export function xaCapOneMask(c: unknown): unknown {
  return xaStrCase(
    c,
    "io"(1n),
    "fs-ro"(2n),
    "fs-rw"(4n),
    "fs"(6n),
    "net"(8n),
    "exec"(16n),
    "actors"(32n),
    "jit"(64n),
    "try"(128n),
    "dyn"(256n),
    "ffi"(512n),
    "io+ffi"(513n),
    "io+fs-ro"(3n),
    "io+fs-rw"(5n),
    t(0n)
  );
}

/** Folds a list of capability names into a combined capability bitmask. */
export function xaCapsToMaskLoop(caps: unknown, acc: unknown): unknown {
  if ((caps === null)) {
    return acc;
  } else {
    return xaCapsToMaskLoop(tail(caps), (acc | xaCapOneMask(head(caps))));
  }
}

/** Converts a list of capability name strings into a single integer bitmask. */
export function xaCapsToMask(caps: unknown): unknown {
  return xaCapsToMaskLoop(caps, 0n);
}

/** Decodes a capability bitmask back into its ordered list of capability name strings. */
export function xaMaskToCaps(mask: unknown): unknown {
  const c9 = ((!(al_equal((mask & 512n), 0n))) ? ["ffi"] : null);
  const c8 = ((!(al_equal((mask & 256n), 0n))) ? cons("dyn", c9) : c9);
  const c7 = ((!(al_equal((mask & 128n), 0n))) ? cons("try", c8) : c8);
  const c6 = ((!(al_equal((mask & 64n), 0n))) ? cons("jit", c7) : c7);
  const c5 = ((!(al_equal((mask & 32n), 0n))) ? cons("actors", c6) : c6);
  const c4 = ((!(al_equal((mask & 16n), 0n))) ? cons("exec", c5) : c5);
  const c3 = ((!(al_equal((mask & 8n), 0n))) ? cons("net", c4) : c4);
  const c2 = ((!(al_equal((mask & 4n), 0n))) ? cons("fs-rw", c3) : c3);
  const c1 = ((!(al_equal((mask & 2n), 0n))) ? cons("fs-ro", c2) : c2);
  if ((!(al_equal((mask & 1n), 0n)))) {
    return cons("io", c1);
  } else {
    return c1;
  }
}

/** Inserts a non-nil string into a small deduplicated capability/callee list. */
export function xaFncapAddCap(c: unknown, acc: unknown): unknown {
  if ((c === null)) {
    return acc;
  } else if (stringp(c)) {
    if (al_truthy(xaStrInListP(c, acc))) {
      return acc;
    } else {
      return cons(c, acc);
    }
  } else if (al_truthy(xaFncapCapMemberP(c, acc))) {
    return acc;
  } else {
    return cons(c, acc);
  }
}

/**
 * Structural membership test for a non-string capability item, so an instantiated call-site effect
 * variable `("euv" e)` merges into an effect union without tripping the string-only fast path.
 */
export function xaFncapCapMemberP(c: unknown, xs: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else if (al_equal(head(xs), c)) {
    return true;
  } else {
    return xaFncapCapMemberP(c, tail(xs));
  }
}

/** Unions two deduplicated string lists used during per-function capability and escape scanning. */
export function xaFncapUnionCaps(cs: unknown, acc: unknown): unknown {
  if ((cs === null)) {
    return acc;
  } else {
    return xaFncapUnionCaps(tail(cs), xaFncapAddCap(head(cs), acc));
  }
}

/** Separates `"dyn"` from concrete capability names in a function's declared capability list. */
export function xaFncapSplitDyn(cs: unknown, hasdyn: unknown, acc: unknown): unknown {
  if ((cs === null)) {
    return cons(hasdyn, reverse(acc));
  } else if (al_equal(head(cs), "dyn")) {
    return xaFncapSplitDyn(tail(cs), true, acc);
  } else {
    return xaFncapSplitDyn(tail(cs), hasdyn, cons(head(cs), acc));
  }
}

/** Looks up an external `.xao2` function's recorded capability bitmask under `" ?xc <name>"` in `globs`. */
export function xaFncapExtLookup(nm: unknown, globs: unknown): unknown {
  if ((globs === null)) {
    return null;
  } else {
    const h1 = xaSbGet((" ?xc " + stringDowncase(nm)), globs);
    if ((al_bool((h1 === null)) === null)) {
      return h1;
    } else {
      return xaSbGet((" ?xc " + nm), globs);
    }
  }
}

/** Pushes all test and body expressions of `cond` clauses onto the per-function capability scan stack. */
export function xaFncapPushCond(cls: unknown, bnd: unknown, stk: unknown): unknown {
  if ((cls === null)) {
    return stk;
  } else {
    const cl = head(cls);
    const s1 = (pairp(cl) ? xaPushExprsWith(bnd, stk, cl) : stk);
    return xaFncapPushCond(tail(cls), bnd, s1);
  }
}

/** Pushes all `case` clause bodies onto the per-function capability scan stack. */
export function xaFncapPushCase(cls: unknown, bnd: unknown, stk: unknown): unknown {
  if ((cls === null)) {
    return stk;
  } else {
    const cl = head(cls);
    const s1 = (pairp(cl) ? xaPushExprsWith(bnd, stk, tail(cl)) : stk);
    return xaFncapPushCase(tail(cls), bnd, s1);
  }
}

/** Pushes `let` initializer RHS expressions onto the per-function capability scan stack. */
export function xaFncapPushLetRhss(bnds: unknown, bnd: unknown, stk: unknown): unknown {
  if ((bnds === null)) {
    return stk;
  } else {
    const b = head(bnds);
    const s1 = ((pairp(b) && pairp(tail(b))) ? cons(cons(nth(1n, b), bnd), stk) : stk);
    return xaFncapPushLetRhss(tail(bnds), bnd, s1);
  }
}

/** Sequentially pushes `let*` initializer RHSs while extending lexical shadowing `bnd` for capability scanning. */
export function xaFncapPushLetstar(bnds: unknown, bnd: unknown, stk: unknown): unknown {
  if ((bnds === null)) {
    return cons(bnd, stk);
  } else {
    const b = head(bnds);
    if (((pairp(b) === null) || (pairp(tail(b)) === null))) {
      return xaFncapPushLetstar(tail(bnds), bnd, stk);
    } else {
      const s1 = cons(cons(nth(1n, b), bnd), stk);
      const nm = al_str(xaMacBndVar(b));
      return xaFncapPushLetstar(tail(bnds), xaAvlPut(nm, true, bnd), s1);
    }
  }
}

/**
 * Scan state: (caps_mask calset callist ind effesc escfns esclams pmapfns pmaplams escbis hasu targs evars)
 * Allocates an empty 13-slot capability scan state seeded with initial capability mask `caps0`.
 */
export function xaFncapStNew(caps0: unknown): unknown {
  return [caps0, null, null, null, null, null, null, null, null, null, 0n, null, null];
}

/** Sets a required capability's bit in slot 0 of the capability scan state. */
export function xaFncapStCap(st: unknown, rc: unknown): unknown {
  if ((rc === null)) {
    return st;
  } else {
    const cm = xaCapOneMask(rc);
    const oldm = nth(0n, st);
    if (al_equal((oldm & cm), cm)) {
      return st;
    } else {
      return [
        (oldm | cm),
        nth(1n, st),
        nth(2n, st),
        nth(3n, st),
        nth(4n, st),
        nth(5n, st),
        nth(6n, st),
        nth(7n, st),
        nth(8n, st),
        nth(9n, st),
        nth(10n, st),
        nth(11n, st),
        nth(12n, st)
      ];
    }
  }
}

/** Bitwise-ORs a capability bitmask directly into slot 0 of the capability scan state. */
export function xaFncapStMask(st: unknown, mask: unknown): unknown {
  const oldm = nth(0n, st);
  if (al_equal((oldm & mask), mask)) {
    return st;
  } else {
    return [
      (oldm | mask),
      nth(1n, st),
      nth(2n, st),
      nth(3n, st),
      nth(4n, st),
      nth(5n, st),
      nth(6n, st),
      nth(7n, st),
      nth(8n, st),
      nth(9n, st),
      nth(10n, st),
      nth(11n, st),
      nth(12n, st)
    ];
  }
}

/** Unions invoked polymorphic effect variable names `evs` into slot 12 (`evars`) of the capability scan state. */
export function xaFncapStEvars(st: unknown, evs: unknown): unknown {
  if ((evs === null)) {
    return st;
  } else {
    return [
      nth(0n, st),
      nth(1n, st),
      nth(2n, st),
      nth(3n, st),
      nth(4n, st),
      nth(5n, st),
      nth(6n, st),
      nth(7n, st),
      nth(8n, st),
      nth(9n, st),
      nth(10n, st),
      nth(11n, st),
      xaFncapUnionCaps(evs, nth(12n, st))
    ];
  }
}

/** Records a typed-effect call-site argument entry in slot 11 (`targs`) of the capability scan state. */
export function xaFncapStTarg(st: unknown, item: unknown): unknown {
  return [
    nth(0n, st),
    nth(1n, st),
    nth(2n, st),
    nth(3n, st),
    nth(4n, st),
    nth(5n, st),
    nth(6n, st),
    nth(7n, st),
    nth(8n, st),
    nth(9n, st),
    nth(10n, st),
    cons(item, nth(11n, st)),
    nth(12n, st)
  ];
}

/** Records a direct user-function call dependency in slots 1–2 of the capability scan state. */
export function xaFncapStCallee(st: unknown, hn: unknown): unknown {
  if ((!(xaSbHasP(hn, nth(1n, st)) === null))) {
    return st;
  } else {
    return [
      nth(0n, st),
      xaAvlPut(hn, true, nth(1n, st)),
      cons(hn, nth(2n, st)),
      nth(3n, st),
      nth(4n, st),
      nth(5n, st),
      nth(6n, st),
      nth(7n, st),
      nth(8n, st),
      nth(9n, st),
      nth(10n, st),
      nth(11n, st),
      nth(12n, st)
    ];
  }
}

/**
 * Marks slot 3 (`ind`) when a function performs an indirect/dynamic closure call whose target carries no
 * tracked effect; `t` always wins over an earlier effect-tracked `'tracked` marker.
 */
export function xaFncapStInd(st: unknown): unknown {
  if (al_eq(nth(3n, st), true)) {
    return st;
  } else {
    return [
      nth(0n, st),
      nth(1n, st),
      nth(2n, st),
      true,
      nth(4n, st),
      nth(5n, st),
      nth(6n, st),
      nth(7n, st),
      nth(8n, st),
      nth(9n, st),
      nth(10n, st),
      nth(11n, st),
      nth(12n, st)
    ];
  }
}

/**
 * Marks slot 3 (`ind`) as an EFFECT-TRACKED dynamic closure call: the target's effect is published by a
 * type the effect checker already charges the caller for (a callback read out of an `(Router !e)` field,
 * say), so `!dyn` isolation does not have to cover it even when the module has escaping effectful closures.
 */
export function xaFncapStIndTracked(st: unknown): unknown {
  if ((nth(3n, st) === null)) {
    return [
      nth(0n, st),
      nth(1n, st),
      nth(2n, st),
      sym("tracked"),
      nth(4n, st),
      nth(5n, st),
      nth(6n, st),
      nth(7n, st),
      nth(8n, st),
      nth(9n, st),
      nth(10n, st),
      nth(11n, st),
      nth(12n, st)
    ];
  } else {
    return st;
  }
}

/**
 * Joins two indirection markers: an untracked call (`t`) wins over an effect-tracked one (`'tracked`),
 * which wins over no indirection at all.
 */
export function xaFncapIndJoin(a: unknown, b: unknown): unknown {
  if ((al_eq(a, true) || al_eq(b, true))) {
    return true;
  } else if (((a === null) && (b === null))) {
    return null;
  } else if ((((a === null) || al_eq(a, sym("tracked"))) && ((b === null) || al_eq(b, sym("tracked"))))) {
    return sym("tracked");
  } else {
    return true;
  }
}

/** Records an effectful builtin escaping as a first-class value (setting `effesc`, `caps_mask`, and `escbis`). */
export function xaFncapStEscbi(st: unknown, nm: unknown, rc: unknown): unknown {
  const nc = (nth(0n, st) | xaCapOneMask(rc));
  const nb = xaFncapAddCap(nm, nth(9n, st));
  return [
    nc,
    nth(1n, st),
    nth(2n, st),
    nth(3n, st),
    true,
    nth(5n, st),
    nth(6n, st),
    nth(7n, st),
    nth(8n, st),
    nb,
    nth(10n, st),
    nth(11n, st),
    nth(12n, st)
  ];
}

/**
 * Records an effect-carrying parameter or binding escaping as a first-class value: same bookkeeping as
 * `xa-fncap-st-escbi`, but tagged so the `!dyn` diagnostic does not call it an effectful builtin.
 */
export function xaFncapStEscpv(st: unknown, nm: unknown, rc: unknown): unknown {
  return xaFncapStEscbi(st, (" ?pv " + nm), rc);
}

/** Records a user function escaping as a first-class value in `escfns` (slot 5) for post-fixpoint effect checks. */
export function xaFncapStEscfn(st: unknown, nm: unknown): unknown {
  const nf = xaFncapAddCap(nm, nth(5n, st));
  return [
    nth(0n, st),
    nth(1n, st),
    nth(2n, st),
    nth(3n, st),
    nth(4n, st),
    nf,
    nth(6n, st),
    nth(7n, st),
    nth(8n, st),
    nth(9n, st),
    nth(10n, st),
    nth(11n, st),
    nth(12n, st)
  ];
}

/** Records an escaping `lambda` `(bnd body)` in `esclams` (slot 6) for deferred nested effect analysis. */
export function xaFncapStEsclam(st: unknown, nbnd: unknown, lbody: unknown): unknown {
  return [
    nth(0n, st),
    nth(1n, st),
    nth(2n, st),
    nth(3n, st),
    nth(4n, st),
    nth(5n, st),
    cons([nbnd, lbody], nth(6n, st)),
    nth(7n, st),
    nth(8n, st),
    nth(9n, st),
    nth(10n, st),
    nth(11n, st),
    nth(12n, st)
  ];
}

/**
 * Records a user function passed as a parallel worker (`pmap`/`pmap-vec`/`pfold`/`par-let`/`future`) for
 * purity verification.
 */
export function xaFncapStPmapfn(st: unknown, nm: unknown): unknown {
  const np = xaFncapAddCap(nm, nth(7n, st));
  return [
    nth(0n, st),
    nth(1n, st),
    nth(2n, st),
    nth(3n, st),
    nth(4n, st),
    nth(5n, st),
    nth(6n, st),
    np,
    nth(8n, st),
    nth(9n, st),
    nth(10n, st),
    nth(11n, st),
    nth(12n, st)
  ];
}

/** Records an inline lambda passed as a parallel worker in `pmaplams` (slot 8) for worker-purity verification. */
export function xaFncapStPmaplam(st: unknown, nbnd: unknown, lbody: unknown): unknown {
  return [
    nth(0n, st),
    nth(1n, st),
    nth(2n, st),
    nth(3n, st),
    nth(4n, st),
    nth(5n, st),
    nth(6n, st),
    nth(7n, st),
    cons([nbnd, lbody], nth(8n, st)),
    nth(9n, st),
    nth(10n, st),
    nth(11n, st),
    nth(12n, st)
  ];
}

/**
 * Sets bitmask flags in `hasu` (slot 10): bit 1 marks real uniqueness/arena use, bit 2 marks a typed
 * `let`/`let*`/`lambda`/`bind` annotation wrapper requiring `xa-gtyp-check-mod-lim` and post-typecheck stripping.
 */
export function xaFncapStUniqBit(st: unknown, bit: unknown): unknown {
  const old = nth(10n, st);
  if (((old & bit) === bit)) {
    return st;
  } else {
    return [
      nth(0n, st),
      nth(1n, st),
      nth(2n, st),
      nth(3n, st),
      nth(4n, st),
      nth(5n, st),
      nth(6n, st),
      nth(7n, st),
      nth(8n, st),
      nth(9n, st),
      (old | bit),
      nth(11n, st),
      nth(12n, st)
    ];
  }
}

/**
 * Sets bit 1 of `hasu` (slot 10) when `__xa_uniq`, `with-arena`, or a `!T` lambda param is encountered to
 * trigger uniqueness checking.
 */
export function xaFncapStUniq(st: unknown): unknown {
  return xaFncapStUniqBit(st, 1n);
}

/** Parses a raw parameter type as an explicit effect-annotated `(fn (A ...) R eff)` (unwrapping `(? ...)`), returning `("eff" mask evars)` or `nil`. */
export function xaFncapRawtFnEff(rawt: unknown): unknown {
  if ((pairp(rawt) &&
    al_truthy(xaProperListP(rawt)) &&
    symbolp(head(rawt)) &&
    al_equal(stringDowncase(al_str(head(rawt))), "?") &&
    al_equal(xaListLen(tail(rawt)), 1n))) {
    return xaFncapRawtFnEff(nth(1n, rawt));
  } else if ((pairp(rawt) &&
    al_truthy(xaProperListP(rawt)) &&
    symbolp(head(rawt)) &&
    al_equal(stringDowncase(al_str(head(rawt))), "or"))) {
    return xaFncapRawtOrFnEff(tail(rawt));
  } else if ((pairp(rawt) &&
    al_truthy(xaProperListP(rawt)) &&
    symbolp(head(rawt)) &&
    al_equal(stringDowncase(al_str(head(rawt))), "fn") &&
    al_equal(xaListLen(tail(rawt)), 3n))) {
    return xaParseFnTypeEff(nth(3n, rawt), null, null);
  } else {
    return null;
  }
}

/**
 * Returns the effect spec of the first effect-annotated `(fn ...)` member of a union annotation, so a
 * union-wrapped callback (`(or (fn (i64) i64 !e) i64)`) still counts as an effect-carrying parameter.
 */
export function xaFncapRawtOrFnEff(ms: unknown): unknown {
  if ((pairp(ms) === null)) {
    return null;
  } else {
    const pe = xaFncapRawtFnEff(head(ms));
    if ((pe === null)) {
      return xaFncapRawtOrFnEff(tail(ms));
    } else {
      return pe;
    }
  }
}

/**
 * Builds initial lexical binding map `bnd0` mapping each parameter to `("eff" mask evars)` if effect-annotated,
 * to `("eff" mask evars "cont")` if it is a CONTAINER of effect-polymorphic callbacks, else `t`. A `"cont"`
 * entry is read only by the effect-tracking test (`xa-fncap-eff-tracked-p`): every escape rule keeps
 * ignoring it, because merely projecting a callback out of such a parameter is not an escape.
 * Binds `nm` to `val` in `bnd`, recording `" ?has_eff_bnd"` whenever `val` carries an effect or tracked status.
 */
export function xaFncapPutBnd(nm: unknown, val: unknown, bnd: unknown): unknown {
  if (al_eq(val, true)) {
    return xaAvlPut(nm, true, bnd);
  } else {
    return xaAvlPut(" ?has_eff_bnd", true, xaAvlPut(nm, val, bnd));
  }
}

/** Seeds the capability scanner's lexical binding map `bnd` from function parameters with effect-annotated entries marked. */
export function xaFncapInitBnd(params: unknown, rawps: unknown, acc: unknown): unknown {
  if ((params === null)) {
    return acc;
  } else {
    const nm = al_str(head(params));
    const rt = (pairp(rawps) ? head(rawps) : null);
    const pe = xaFncapRawtFnEff(rt);
    const ce = ((pe === null) ? xaFncapRawtContEff(rt) : null);
    const rnext = (pairp(rawps) ? tail(rawps) : null);
    return xaFncapInitBnd(tail(params), rnext, xaFncapPutBnd(nm, ((!(pe === null)) ? pe : ((!(ce === null)) ? ce : true)), acc));
  }
}

/**
 * Effect spec of a parameter whose effect-polymorphic callbacks sit inside a container type
 * (`(list (fn (A) R !e))`, `(map K (fn (A) R !e))`), tagged `"cont"`, or `nil` when it carries none or when any
 * other slot of it could hold an unannotated callable (`xa-fncap-rawt-calls-eff-p`), which a projection could read.
 */
export function xaFncapRawtContEff(rawt: unknown): unknown {
  const pe = xaFncapRawtArgEff(rawt);
  if ((pairp(pe) && (!(nth(2n, pe) === null)) && al_truthy(xaFncapRawtCallsEffP([rawt])))) {
    return ["eff", nth(1n, pe), nth(2n, pe), "cont"];
  } else {
    return null;
  }
}

/**
 * Extends `bnd` with lambda parameters from `rawps` as plain opaque bindings, never trusting a `(fn ... eff)`
 * annotation on them: nothing verifies what a caller passes to a lambda, so calling one must stay an `ind`/`!dyn` call.
 */
export function xaFncapBindLamParams(rawps: unknown, bnd: unknown): unknown {
  if ((rawps === null)) {
    return bnd;
  } else {
    const p = head(rawps);
    if ((pairp(p) && symbolp(head(p)) && pairp(tail(p)))) {
      return xaFncapBindLamParams(tail(rawps), xaAvlPut(al_str(head(p)), true, bnd));
    } else if (symbolp(p)) {
      return xaFncapBindLamParams(tail(rawps), xaAvlPut(al_str(p), true, bnd));
    } else {
      return xaFncapBindLamParams(tail(rawps), bnd);
    }
  }
}

/**
 * True when `ps` is a proper list of plain 2-element `(param type)` pairs with no `&rest`, refinements, or
 * `error` parameter shadowing the builtin `error`.
 */
export function xaFncapStubParamsOkP(ps: unknown): unknown {
  if ((ps === null)) {
    return true;
  } else if ((pairp(ps) === null)) {
    return null;
  } else {
    const p = head(ps);
    if ((pairp(p) &&
      al_truthy(xaProperListP(p)) &&
      al_equal(xaListLen(p), 2n) &&
      symbolp(head(p)) &&
      (!(al_equal(stringDowncase(al_str(head(p))), "error"))) &&
      (!(al_equal(stringDowncase(al_str(head(p))), "&rest"))))) {
      return xaFncapStubParamsOkP(tail(ps));
    } else {
      return null;
    }
  }
}

/**
 * True when `val` is a literal 5-element `(lambda ((p0 T0) ...) -> R (error "<msg>"))` stub with no header
 * contracts/refinements and unshadowed builtin `error` (not in `bnd`, `funs`, or its own parameters), so its
 * declared effect annotation stays sound even under `--no-typecheck`.
 */
export function xaFncapPureErrLamP(val: unknown, bnd: unknown, funs: unknown): unknown {
  return (
    pairp(val)
      ? (
        al_truthy(xaProperListP(val))
          ? (
            al_equal(xaListLen(val), 5n)
              ? (
                symbolp(head(val))
                  ? (
                    al_equal(stringDowncase(al_str(head(val))), "lambda")
                      ? (
                        al_truthy(xaFncapStubParamsOkP(nth(1n, val)))
                          ? (
                            symbolp(nth(2n, val))
                              ? (
                                al_equal(al_str(nth(2n, val)), "->")
                                  ? (
                                    (xaSbHasP("error", bnd) === null)
                                      ? (
                                        (xaSbHasP("error", funs) === null)
                                          ? (() => {
                                            const body = nth(4n, val);
                                            return (
                                              pairp(body)
                                                ? (
                                                  al_truthy(xaProperListP(body))
                                                    ? (
                                                      al_equal(xaListLen(body), 2n) &&
                                                      (symbolp(head(body)) && (al_equal(al_str(head(body)), "error") && stringp(nth(1n, body))))
                                                    )
                                                    : null
                                                )
                                                : null
                                            );
                                          })()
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

/**
 * Extracts an explicit `(fn ... eff)` effect annotation from a typed `let` binding's 3-arg `(__xa_uniq _ rhs (quote T))`
 * RHS, trusting it only for a literal lambda whose body the checker itself walks (or an unshadowed pure
 * `(error "<msg>")` stub when `--no-typecheck` is set), never for an opaque value.
 */
export function xaFncapLetBndPeff(b: unknown, notc: unknown, bnd: unknown, funs: unknown): unknown {
  if (((pairp(b) === null) || (pairp(tail(b)) === null))) {
    return null;
  } else {
    const rhs = nth(1n, b);
    if ((pairp(rhs) &&
      symbolp(head(rhs)) &&
      al_equal(al_str(head(rhs)), "__xa_uniq") &&
      pairp(tail(rhs)) &&
      pairp(tail(tail(rhs))) &&
      pairp(tail(tail(tail(rhs)))) &&
      pairp(nth(3n, rhs)) &&
      al_equal(head(nth(3n, rhs)), sym("quote")) &&
      pairp(tail(nth(3n, rhs))))) {
      const pe = xaFncapRawtFnEff(nth(1n, nth(3n, rhs)));
      const val = nth(2n, rhs);
      if ((pairp(val) &&
        symbolp(head(val)) &&
        al_equal(stringDowncase(al_str(head(val))), "lambda") &&
        ((notc === null) ||
          ((!(al_eq(funs, sym("no-funs")))) && al_truthy(xaFncapPureErrLamP(val, bnd, funs)))))) {
        return pe;
      } else {
        return null;
      }
    } else {
      return null;
    }
  }
}

/** Extends `bnd` with parallel `let` bindings, preserving typed `(fn ... eff)` annotations when typechecking is enabled. */
export function xaFncapBindLetBnds(bnds: unknown, bnd: unknown, notc: unknown): unknown {
  if ((bnds === null)) {
    return bnd;
  } else {
    const b = head(bnds);
    if ((pairp(b) && pairp(tail(b)))) {
      const nm = al_str(xaMacBndVar(b));
      const pe = xaFncapLetBndPeff(b, notc, bnd, sym("no-funs"));
      return xaFncapBindLetBnds(tail(bnds), xaFncapPutBnd(nm, ((pe === null) ? true : pe), bnd), notc);
    } else {
      return xaFncapBindLetBnds(tail(bnds), bnd, notc);
    }
  }
}

/** Sequentially pushes `let*` initializer RHSs while extending `bnd` with explicit `(fn ... eff)` annotations when typechecking is enabled. */
export function xaFncapPushLetstarEff(bnds: unknown, bnd: unknown, stk: unknown, notc: unknown): unknown {
  if ((bnds === null)) {
    return cons(bnd, stk);
  } else {
    const b = head(bnds);
    if (((pairp(b) === null) || (pairp(tail(b)) === null))) {
      return xaFncapPushLetstarEff(tail(bnds), bnd, stk, notc);
    } else {
      const s1 = cons(cons(nth(1n, b), bnd), stk);
      const nm = al_str(xaMacBndVar(b));
      const pe = xaFncapLetBndPeff(b, notc, bnd, sym("no-funs"));
      return xaFncapPushLetstarEff(tail(bnds), xaFncapPutBnd(nm, ((pe === null) ? true : pe), bnd), s1, notc);
    }
  }
}

/**
 * Effect carried by a parameter whose EFFECT-POLYMORPHIC callbacks sit INSIDE a container
 * (`(list (fn (A) R !e))`, `(map K (fn (A) R !e))`, `(tuple i64 (fn (A) R !e))`), so an effectful function
 * may be built into such an argument exactly as it may be passed directly, bounded by the effect the call
 * site instantiates. Only the argument-checking path uses this wider search; a parameter's own binding
 * keeps the narrow `xa-fncap-rawt-fn-eff` reading, and a nominal effect argument such as `(Router !e)` is
 * left to the precise generic checker.
 */
export function xaFncapRawtArgEff(rawt: unknown): unknown {
  const direct = xaFncapRawtFnEff(rawt);
  if ((!(direct === null))) {
    return direct;
  } else if (((pairp(rawt) === null) || (xaProperListP(rawt) === null) || (symbolp(head(rawt)) === null))) {
    return null;
  } else {
    const hs = stringDowncase(al_str(head(rawt)));
    if (al_equal(hs, "fn")) {
      return null;
    } else {
      return xaFncapRawtArgEffList(tail(rawt), null);
    }
  }
}

/**
 * Returns the single EFFECT-POLYMORPHIC callback effect a container type's arguments agree on, `nil` when
 * there is none, or `'multi` when two different ones appear (which no single positional effect can
 * describe). Only an effect variable widens the escape rule: a container of concretely effectful callbacks
 * keeps the historical "cannot escape as first-class value without !dyn" treatment.
 */
export function xaFncapRawtArgEffList(xs: unknown, acc: unknown): unknown {
  if ((pairp(xs) === null)) {
    return acc;
  } else {
    const pe = xaFncapRawtArgEff(head(xs));
    if (al_eq(pe, sym("multi"))) {
      return sym("multi");
    } else if (((pe === null) || (nth(2n, pe) === null))) {
      return xaFncapRawtArgEffList(tail(xs), acc);
    } else if ((acc === null)) {
      return xaFncapRawtArgEffList(tail(xs), pe);
    } else if (al_equal(acc, pe)) {
      return xaFncapRawtArgEffList(tail(xs), acc);
    } else {
      return sym("multi");
    }
  }
}

/**
 * Collects `(idx . ("eff" mask evars))` entries for all effect-carrying parameters of `rawps`.
 * Effect an argument at this parameter must satisfy. A direct `(fn ... eff)` annotation always counts; a
 * container's element effect counts only when the callee itself declares every effect variable it names,
 * because only then can the callee propagate that effect to its own caller.
 */
export function xaFncapParamEff(rawt: unknown, decl: unknown): unknown {
  const direct = xaFncapRawtFnEff(rawt);
  if ((!(direct === null))) {
    return direct;
  } else {
    const pe = xaFncapRawtArgEff(rawt);
    if ((pairp(pe) && al_truthy(xaFncapEvarsAllInP(nth(2n, pe), decl)))) {
      return pe;
    } else {
      return null;
    }
  }
}

/** Tests whether every effect variable name in `evs` is declared in `target`. */
export function xaFncapEvarsAllInP(evs: unknown, target: unknown): unknown {
  if ((evs === null)) {
    return true;
  } else if ((stringp(head(evs)) && al_truthy(xaStrInListP(head(evs), target)))) {
    return xaFncapEvarsAllInP(tail(evs), target);
  } else {
    return null;
  }
}

export function xaFncapEffParamsLoop(rawps: unknown, idx: unknown, decl: unknown, acc: unknown): unknown {
  if ((rawps === null)) {
    return reverse(acc);
  } else {
    const pe = xaFncapParamEff(head(rawps), decl);
    return xaFncapEffParamsLoop(tail(rawps), (idx + 1n), decl, ((pe === null) ? acc : cons(cons(idx, pe), acc)));
  }
}

/** Looks up the list of effect-annotated `(idx . eff)` parameters for `callee` from `stypes` (`nil` if none). */
export function xaFncapCalleeEffParams(callee: unknown, stypes: unknown): unknown {
  if ((stypes === null)) {
    return null;
  } else {
    const ghit = xaSbGetVal((" ?gfn:" + callee), stypes);
    if ((ghit === null)) {
      return null;
    } else {
      return xaFncapEffParamsLoop(head(ghit), 0n, xaSbGetVal((" ?fneffdecl:" + callee), stypes), null);
    }
  }
}

/** Returns the `("eff" mask evars)` spec for positional index `idx` from an `eps` alist, or `nil`. */
export function xaFncapEffParamAt(idx: unknown, eps: unknown): unknown {
  if ((eps === null)) {
    return null;
  } else if (al_equal(head(head(eps)), idx)) {
    return tail(head(eps));
  } else {
    return xaFncapEffParamAt(idx, tail(eps));
  }
}

/**
 * Checks whether `bnd` binds `nm` to an unshadowed effect-annotated parameter `("eff" mask evars)`, returning it or `nil`.
 * A `"cont"` container binding is deliberately NOT returned here: projecting a callback out of a container
 * is not a call of it and not an escape of it, so every caller of this lookup keeps its previous behavior.
 */
export function xaFncapBndPeff(nm: unknown, bnd: unknown): unknown {
  const pe = xaFncapBndPeffAny(nm, bnd);
  if (((!(pe === null)) && (xaNthSafe(3n, pe) === null))) {
    return pe;
  } else {
    return null;
  }
}

/**
 * Same lookup as `xa-fncap-bnd-peff`, but container (`"cont"`) bindings count too: used only to decide
 * whether a dynamic call target is effect-tracked.
 */
export function xaFncapBndPeffAny(nm: unknown, bnd: unknown): unknown {
  const bh = xaAvlGet(nm, bnd);
  if (((!(bh === null)) && pairp(tail(bh)) && al_equal(head(tail(bh)), "eff"))) {
    return tail(bh);
  } else {
    return null;
  }
}

/**
 * Builtins that read a callback back out of a container: the effect an effect-tracked container publishes
 * travels with the element, so calling that element is still an accounted dynamic call.
 */
export function xaFncapProjBiP(bn: unknown): unknown {
  return xaStrIn(
    bn,
    "car",
    "cdr",
    "at",
    "vec-ref",
    "pvec-get",
    "get",
    "get-or",
    "map-get",
    "map-get-or",
    "vec-get-or",
    "pvec-get-or",
    "list-head-or",
    "first",
    "second",
    "third",
    "last",
    "rest"
  );
}

/**
 * True when module function `fn` publishes an effect variable in its declared return type, EVERY such variable
 * also occurs in one of its parameter types, and every callable slot of that return type is an effect-annotated
 * function type (`xa-fncap-rawt-calls-eff-p`), so whatever a projection reads out of the result carries an effect
 * the call site binds from an argument (a generated `Router-routes` field accessor, say). A return effect variable
 * no parameter mentions is bound by nothing at a call site (`(def (get-h !e) ((r any)) -> (fn (map) map !e) ...)`),
 * and an `any` or effect-less slot (`(pair (fn (i64) i64 !e) any)`) charges no effect, so neither makes a dynamic
 * call through the result effect-tracked.
 */
export function xaFncapFnRetEvarsP(fn: unknown, stypes: unknown): unknown {
  const ghit = ((stypes === null) ? null : xaSbGetVal((" ?gfn:" + fn), stypes));
  if ((ghit === null)) {
    return null;
  } else {
    const revs = xaFncapRawtEvars([tail(ghit)], null);
    return (
      (!(revs === null))
        ? (
          al_truthy(xaFncapEvarsAllInP(revs, xaFncapRawtEvars(head(ghit), null)))
            ? xaFncapRawtCallsEffP([tail(ghit)])
            : null
        )
        : null
    );
  }
}

/**
 * True when every component of the raw types in worklist `stk` that can hold a callable is a function type with an
 * explicit effect annotation. Scalars qualify; `any`, a bare `fn`, an effect-less `(fn (A) R)`, a bare container
 * name, a type parameter and a nominal type do not, since a call through such a slot charges no known effect.
 */
export function xaFncapRawtCallsEffP(stk: unknown): unknown {
  if ((stk === null)) {
    return true;
  } else {
    const x = head(stk);
    const rem = tail(stk);
    if (numberp(x)) {
      return xaFncapRawtCallsEffP(rem);
    } else if (symbolp(x)) {
      if (al_truthy(xaFncapRawtScalarP(stringDowncase(al_str(x))))) {
        return xaFncapRawtCallsEffP(rem);
      } else {
        return null;
      }
    } else if (((pairp(x) === null) || (xaProperListP(x) === null) || (symbolp(head(x)) === null))) {
      return null;
    } else {
      const hs = stringDowncase(al_str(head(x)));
      if (al_equal(hs, "fn")) {
        if ((xaFncapRawtFnEff(x) === null)) {
          return null;
        } else {
          return xaFncapRawtCallsEffP(rem);
        }
      } else if (al_truthy(xaStrIn(hs, "list", "vec", "pvec", "pair", "tuple", "?", "or", "values", "map", "future"))) {
        return xaFncapRawtCallsEffP(xaRevPrepend(tail(x), rem));
      } else if (al_truthy(xaFncapRawtScalarP(hs))) {
        return xaFncapRawtCallsEffP(rem);
      } else {
        return null;
      }
    }
  }
}

/** Base type names whose values are never callable (numbers, strings, symbols, actor handles, strbuf, packed vectors). */
export function xaFncapRawtScalarP(s: unknown): unknown {
  return al_or(
    xaStrIn(s, "i64", "f64", "f32", "i32", "u8", "bool", "str", "sym", "nil", "slice", "strbuf", "pid"),
    () => xaStrIn(s, "i64-vec", "f64-vec", "f32-vec", "i32-vec", "u8-vec")
  );
}

/**
 * Collects the effect variables a worklist of raw types passes as NOMINAL effect arguments (the `!e` of
 * `(r (Router !e))` or `(r (Router (!e !io)))`). A function type's own effect slot is skipped: the typed-effect
 * argument checks already cover a callback passed there, while nothing outside the type checker sees a nominal arg.
 */
export function xaFncapRawtNomEvars(stk: unknown, acc: unknown): unknown {
  if ((stk === null)) {
    return acc;
  } else {
    const x = head(stk);
    const rem = tail(stk);
    if (symbolp(x)) {
      const ev = xaEffTokenName(x);
      return xaFncapRawtNomEvars(rem, (stringp(ev) ? xaFncapAddCap(ev, acc) : acc));
    } else if (((pairp(x) === null) || (xaProperListP(x) === null))) {
      return xaFncapRawtNomEvars(rem, acc);
    } else if ((symbolp(head(x)) && al_equal(stringDowncase(al_str(head(x))), "fn"))) {
      const ps = xaNthSafe(1n, x);
      const r1 = cons(xaNthSafe(2n, x), rem);
      return xaFncapRawtNomEvars((al_truthy(xaProperListP(ps)) ? xaRevPrepend(ps, r1) : r1), acc);
    } else if (al_truthy(xaEffListTargP(x))) {
      return xaFncapRawtNomEvars(xaRevPrepend(x, rem), acc);
    } else {
      return xaFncapRawtNomEvars(xaRevPrepend(tail(x), rem), acc);
    }
  }
}

/**
 * True when module function `fn` declares an effect variable that one of its parameters takes as a nominal
 * effect argument (`(r (Router !e))`). Only a DIRECT call lets the type checker instantiate that variable from
 * the argument and charge the caller for it, so a `funcall`/`apply`/`spawn` naming `fn` is an unaccounted
 * dynamic call (`(funcall dispatch io-router req)` would otherwise run the `!io` handler uncharged).
 */
export function xaFncapFnNomEvarsP(fn: unknown, stypes: unknown): unknown {
  const ghit = ((stypes === null) ? null : xaSbGetVal((" ?gfn:" + fn), stypes));
  return (
    al_bool((!(ghit === null))) &&
    (
      al_bool((!(xaSbGetVal((" ?fneffdecl:" + fn), stypes) === null))) &&
      al_bool((!(xaFncapRawtNomEvars(head(ghit), null) === null)))
    )
  );
}

/**
 * Tests whether a dynamic call target expression is EFFECT-TRACKED: an effect-annotated binding, a
 * projection out of one, or a call to a function whose declared return type publishes an effect variable.
 * The effect checker already charges the caller for such a call, so it is not the unaccounted `any`-typed
 * dynamic call that `!dyn` isolation exists to catch; `xa-fncap-pass2-loop` exempts it.
 */
export function xaFncapEffTrackedP(e: unknown, bnd: unknown, stypes: unknown, depth: unknown): unknown {
  if ((depth > 8n)) {
    return null;
  } else if (symbolp(e)) {
    const bh = xaAvlGet(al_str(e), bnd);
    return (
      al_bool((!(bh === null))) &&
      (
        al_eq(tail(bh), sym("tracked-val")) ||
        al_bool((!(xaFncapBndPeffAny(al_str(e), bnd) === null)))
      )
    );
  } else if (((pairp(e) === null) ||
    (xaProperListP(e) === null) ||
    (symbolp(head(e)) === null) ||
    (pairp(tail(e)) === null))) {
    return null;
  } else if ((!(xaSbHasP(al_str(head(e)), bnd) === null))) {
    return null;
  } else {
    const hn = stringDowncase(al_str(head(e)));
    if (al_truthy(xaFncapFnRetEvarsP(hn, stypes))) {
      return true;
    } else if (al_equal(xaBiName(hn), "nth")) {
      return xaFncapEffTrackedP(xaNthSafe(2n, e), bnd, stypes, (depth + 1n));
    } else if (al_truthy(xaFncapProjBiP(xaBiName(hn)))) {
      return xaFncapEffTrackedP(nth(1n, e), bnd, stypes, (depth + 1n));
    } else {
      return null;
    }
  }
}

/**
 * Marks `bnd` as being OUTSIDE the enclosing function's return position, so an effect-polymorphic value
 * escaping here is not covered by the declared return type's effect variables. Only a function whose return
 * type publishes an effect variable pays for the marker, so the common path allocates nothing.
 */
export function xaFncapNoret(bnd: unknown, effctx: unknown): unknown {
  if (((xaNthSafe(4n, effctx) === null) || (!(xaSbHasP(" ?noret", bnd) === null)))) {
    return bnd;
  } else {
    return xaAvlPut(" ?noret", true, bnd);
  }
}

/**
 * Pure constructors that build the returned value itself (including the in-place field update a generated
 * struct updater emits): return-position status propagates into their arguments and into nothing else, so a
 * callback reaching the return value through one of them is still published by the declared return type.
 * `values` is excluded on purpose: nothing here says WHICH component a callback lands in, and C2's
 * `(values (NoBox 0) (vec-set slot 0 f))` hides `f` in the component that publishes no effect.
 */
export function xaFncapRetCtorP(hn: unknown, bnd: unknown): unknown {
  return (
    (xaSbHasP(hn, bnd) === null)
      ? xaStrIn(
        xaBiName(hn),
        "list",
        "vec",
        "__xa_vec_lit",
        "cons",
        "tuple",
        "pair",
        "vec-set",
        "put",
        "map-put",
        "__xa_raw_i64_struct",
        "__xa_raw_f64_struct"
      )
      : null
  );
}

/**
 * Fast-guarded wrapper around `xa-fncap-eff-tracked-p` skipping the walk when neither `bnd` has effect-tracked
 * bindings nor the module declares any return-effect-polymorphic functions.
 */
export function xaFncapEffTrackedCtxP(rhs: unknown, bnd: unknown, effctx: unknown): unknown {
  const idx = xaNthSafe(6n, effctx);
  if (((!(idx === null)) && (al_at(idx, 3n) === null) && (xaSbHasP(" ?has_eff_bnd", bnd) === null))) {
    return null;
  } else {
    return xaFncapEffTrackedP(rhs, bnd, nth(0n, effctx), 0n);
  }
}

/**
 * Binding value a `let`/`let*` name takes in the capability scanner: a trusted explicit `(fn ... eff)`
 * annotation when there is one, `'tracked-val` when the initializer is an effect-tracked projection (so
 * calling the name later stays an accounted dynamic call), else an opaque `t`.
 */
export function xaFncapLetBndVal(b: unknown, rhs: unknown, bnd: unknown, funs: unknown, effctx: unknown): unknown {
  const pe = xaFncapLetBndPeff(b, xaNthSafe(3n, effctx), bnd, funs);
  if ((!(pe === null))) {
    return pe;
  } else if (al_truthy(xaFncapEffTrackedCtxP(rhs, bnd, effctx))) {
    return sym("tracked-val");
  } else {
    return true;
  }
}

/** Verifies every effect variable in `evars` is declared in `effdecl-set` on `curfn`, raising a capability error if missing. */
export function xaFncapChkEvarsDecl(evars: unknown, effdeclSet: unknown, curfn: unknown, what: unknown): unknown {
  if ((evars === null)) {
    return true;
  } else if (((!(effdeclSet === null)) && al_truthy(xaSbHasP(head(evars), effdeclSet)))) {
    return xaFncapChkEvarsDecl(tail(evars), effdeclSet, curfn, what);
  } else {
    throw new Error(("Capability error in " + (curfn + (": " + (what + (" requires effect !" + (head(evars) + (" not declared on " + curfn))))))));
  }
}

/** Formats a capability bitmask as `()`, `!cap`, or `(!c1 !c2 ...)` for effect error diagnostics. */
export function xaFncapFmtMaskLoop(cs: unknown, acc: unknown): unknown {
  if ((cs === null)) {
    return (acc + ")");
  } else {
    const sep = (al_equal(al_len(acc), 1n) ? "" : " ");
    return xaFncapFmtMaskLoop(tail(cs), (acc + (sep + ("!" + head(cs)))));
  }
}

/** Formats a capability bitmask into readable surface syntax (`()`, `!io`, `(!io !fs)`). */
export function xaFncapFmtMask(mask: unknown): unknown {
  if (al_equal(mask, 0n)) {
    return "()";
  } else {
    const cs = xaMaskToCaps(mask);
    if ((tail(cs) === null)) {
      return ("!" + head(cs));
    } else {
      return xaFncapFmtMaskLoop(cs, "(");
    }
  }
}

/** Tests whether any effect variable in `evs` appears in `target-list`. */
export function xaFncapAnyInListP(evs: unknown, targetList: unknown): unknown {
  if (((evs === null) || (targetList === null))) {
    return null;
  } else if (al_truthy(xaStrInListP(head(evs), targetList))) {
    return true;
  } else {
    return xaFncapAnyInListP(tail(evs), targetList);
  }
}

/**
 * Classifies higher-order builtins (`spawn`=0, `xa-try`=1, `pmap`=2, `funcall`/`apply`=3, `pmap-vec`=4,
 * `pfold`=5, `__xa_future`=6, `__xa_par_run`=7), stripping `__xa_b_` builtin aliases.
 */
export function xaFncapHoKind(hn0: unknown): unknown {
  const hn = xaBiName(hn0);
  if ((al_len(hn) < 4n)) {
    return null;
  } else {
    switch (al_at(hn, 0n)) {
      case 95n:
      {
        if (al_equal(hn, "__xa_future")) {
          return 6n;
        } else if (al_equal(hn, "__xa_par_run")) {
          return 7n;
        } else {
          return null;
        }
      }
      case 97n:
      {
        if (al_equal(hn, "apply")) {
          return 3n;
        } else {
          return null;
        }
      }
      case 102n:
      {
        if (al_equal(hn, "funcall")) {
          return 3n;
        } else {
          return null;
        }
      }
      case 112n:
      {
        if (al_equal(hn, "pmap")) {
          return 2n;
        } else if (al_equal(hn, "pmap-vec")) {
          return 4n;
        } else if (al_equal(hn, "pfold")) {
          return 5n;
        } else {
          return null;
        }
      }
      case 115n:
      {
        if (al_equal(hn, "spawn")) {
          return 0n;
        } else {
          return null;
        }
      }
      case 120n:
      {
        if (al_equal(hn, "xa-try")) {
          return 1n;
        } else {
          return null;
        }
      }
      default:
      {
        return null;
      }
    }
  }
}

/** Returns the capability required directly by a higher-order op (`"actors"` for `spawn`/`pmap`, `"try"` for `xa-try`). */
export function xaFncapHoReq(kind: unknown): unknown {
  if ((al_equal(kind, 0n) || al_equal(kind, 2n))) {
    return "actors";
  } else if (al_equal(kind, 1n)) {
    return "try";
  } else {
    return null;
  }
}

/** Recognizes an inline `(lambda ...)` argument so higher-order calls can analyze its body directly. */
export function xaFncapIsInlineLamP(x: unknown): unknown {
  return (pairp(x) && (symbolp(head(x)) && (al_equal(al_str(head(x)), "lambda") && pairp(tail(x)))));
}

/**
 * Identifies parallel worker forms (`pmap`, `pmap-vec`, `pfold`, `__xa_future`, `__xa_par_run`) whose
 * worker must be pure.
 */
export function xaFncapPureWorkerKindP(kind: unknown): unknown {
  return (
    al_equal(kind, 2n) ||
    (al_equal(kind, 4n) || (al_equal(kind, 5n) || (al_equal(kind, 6n) || al_equal(kind, 7n))))
  );
}

/**
 * Validates a worker argument passed to a parallel form, rejecting effectful builtins and `extern-c` foreign
 * functions (`stypes`) and recording user fns/lambdas for purity checks.
 */
export function xaFncapScanPureArg(targ: unknown, kind: unknown, bnd: unknown, funs: unknown, stypes: unknown, st: unknown, sr: unknown): unknown {
  if ((symbolp(targ) && (xaSbHasP(al_str(targ), bnd) === null))) {
    const tn = al_str(targ);
    if (al_truthy(xaSbHasP(tn, funs))) {
      return cons(xaFncapStPmapfn(st, tn), sr);
    } else {
      const extP = xaExternCP(tn, stypes);
      const rc = (al_truthy(extP) ? "ffi" : xaOpRequiredCap(tn));
      const thk = (al_truthy(extP) ? null : xaFncapHoKind(tn));
      if ((!(rc === null))) {
        throw new Error((
  al_equal(kind, 2n)
    ? "Capability error: pmap worker function must be pure"
    : "Capability error: worker function must be pure"
));
      } else if ((al_equal(thk, 4n) || al_equal(thk, 5n) || al_equal(thk, 6n) || al_equal(thk, 7n))) {
        throw new Error(("Capability error: " + (tn + " cannot be used as first-class value (worker purity requires direct call)")));
      } else if (al_equal(thk, 2n)) {
        throw new Error("Capability error: indirect pmap call cannot verify worker purity");
      } else if (((!(thk === null)) || (xaBuiltinInfo(tn) === null))) {
        return cons(xaFncapStPmaplam(st, bnd, [[sym("funcall"), null]]), sr);
      } else {
        return cons(st, sr);
      }
    }
  } else if ((symbolp(targ) && (!(xaFncapBndPeff(al_str(targ), bnd) === null)))) {
    const pe = xaFncapBndPeff(al_str(targ), bnd);
    if ((al_equal(nth(1n, pe), 0n) && (nth(2n, pe) === null))) {
      return cons(st, sr);
    } else {
      throw new Error((
  al_equal(kind, 2n)
    ? "Capability error: pmap worker function must be pure"
    : "Capability error: worker function must be pure"
));
    }
  } else if (al_truthy(xaFncapIsInlineLamP(targ))) {
    const lh = xaParseLambdaHdr(tail(targ));
    const _lhok = xaChkLamHdrTypes(lh);
    const nbnd = xaSymSetAddList(nth(1n, lh), bnd);
    const lbody = nth(4n, lh);
    const st1 = (al_truthy(xaUqPsHasUniqP(nth(0n, lh))) ? xaFncapStUniq(st) : st);
    const st2 = (
      (al_truthy(xaPureTypedBinderP(nth(0n, lh))) || al_truthy(nth(2n, lh)))
        ? xaFncapStUniqBit(st1, 2n)
        : st1
    );
    return cons(xaFncapStPmaplam(st2, nbnd, lbody), sr);
  } else {
    return cons(xaFncapStPmaplam(st, bnd, [[sym("funcall"), null]]), cons(cons(targ, bnd), sr));
  }
}

/** Scans every thunk inside `(__xa_par_vec ...)` for `par-let` worker purity. */
export function xaFncapScanParVec(elems: unknown, kind: unknown, bnd: unknown, funs: unknown, stypes: unknown, st: unknown, sr: unknown): unknown {
  if ((elems === null)) {
    return cons(st, sr);
  } else {
    const res = xaFncapScanPureArg(head(elems), kind, bnd, funs, stypes, st, sr);
    return xaFncapScanParVec(tail(elems), kind, bnd, funs, stypes, head(res), tail(res));
  }
}

/**
 * Analyzes higher-order calls (`spawn`, `xa-try`, `funcall`/`apply`, `pmap*`, `pfold`, `par-let`, `future`)
 * for caps, indirection, and worker purity.
 */
export function xaFncapScanHo(kind: unknown, args: unknown, bnd: unknown, rem: unknown, funs: unknown, st: unknown, effctx: unknown): unknown {
  const st0 = xaFncapStCap(st, xaFncapHoReq(kind));
  const nbd = xaFncapNoret(bnd, effctx);
  if ((pairp(args) === null)) {
    if (al_equal(kind, 7n)) {
      return xaFncapScanLoop(rem, funs, xaFncapStPmaplam(st0, bnd, [[sym("funcall"), null]]), effctx);
    } else {
      return xaFncapScanLoop(rem, funs, st0, effctx);
    }
  } else if (al_equal(kind, 7n)) {
    const a0 = head(args);
    if (((tail(args) === null) &&
      pairp(a0) &&
      symbolp(head(a0)) &&
      al_equal(al_str(head(a0)), "__xa_par_vec"))) {
      const pr = xaFncapScanParVec(tail(a0), kind, bnd, funs, nth(0n, effctx), st0, rem);
      return xaFncapScanLoop(tail(pr), funs, head(pr), effctx);
    } else {
      return xaFncapScanLoop(xaPushExprsWith(nbd, rem, args), funs, xaFncapStPmaplam(st0, bnd, [[sym("funcall"), null]]), effctx);
    }
  } else if (al_equal(kind, 5n)) {
    const rest1 = tail(args);
    if (pairp(rest1)) {
      const sr0 = xaPushExprsWith(nbd, rem, tail(rest1));
      const p0 = xaFncapScanPureArg(head(args), kind, bnd, funs, nth(0n, effctx), st0, sr0);
      const p1 = xaFncapScanPureArg(head(rest1), kind, bnd, funs, nth(0n, effctx), head(p0), tail(p0));
      return xaFncapScanLoop(tail(p1), funs, head(p1), effctx);
    } else {
      const p0 = xaFncapScanPureArg(head(args), kind, bnd, funs, nth(0n, effctx), st0, rem);
      return xaFncapScanLoop(tail(p0), funs, head(p0), effctx);
    }
  } else if (al_truthy(xaFncapPureWorkerKindP(kind))) {
    const sr0 = xaPushExprsWith(nbd, rem, tail(args));
    const p0 = xaFncapScanPureArg(head(args), kind, bnd, funs, nth(0n, effctx), st0, sr0);
    return xaFncapScanLoop(tail(p0), funs, head(p0), effctx);
  } else {
    const targ = head(args);
    const sr = xaPushExprsWith(nbd, rem, tail(args));
    if ((symbolp(targ) && (!(xaFncapBndPeff(al_str(targ), bnd) === null)))) {
      const pe = xaFncapBndPeff(al_str(targ), bnd);
      const _evok = xaFncapChkEvarsDecl(nth(2n, pe), nth(2n, effctx), nth(1n, effctx), ("calling " + al_str(targ)));
      return xaFncapScanLoop(sr, funs, xaFncapStEvars(xaFncapStMask(st0, nth(1n, pe)), nth(2n, pe)), effctx);
    } else if ((symbolp(targ) && (xaSbHasP(al_str(targ), bnd) === null))) {
      const tn = al_str(targ);
      if (al_truthy(xaSbHasP(tn, funs))) {
        return xaFncapScanLoop(sr, funs, xaFncapStCallee((al_truthy(xaFncapFnNomEvarsP(tn, nth(0n, effctx))) ? xaFncapStInd(st0) : st0), tn), effctx);
      } else {
        const extP = xaExternCP(tn, nth(0n, effctx));
        const rc = (al_truthy(extP) ? "ffi" : xaOpRequiredCap(tn));
        const thk = (al_truthy(extP) ? null : xaFncapHoKind(tn));
        if ((!(rc === null))) {
          if (al_equal(thk, 2n)) {
            throw new Error("Capability error: indirect pmap call cannot verify worker purity");
          } else {
            const st1 = xaFncapStCap(st0, rc);
            const st2 = ((al_truthy(extP) || (!(thk === null))) ? xaFncapStInd(st1) : st1);
            return xaFncapScanLoop(sr, funs, st2, effctx);
          }
        } else if ((al_equal(thk, 4n) || al_equal(thk, 5n) || al_equal(thk, 6n) || al_equal(thk, 7n))) {
          throw new Error(("Capability error: " + (tn + " cannot be used as first-class value (worker purity requires direct call)")));
        } else if (((!(thk === null)) || (xaBuiltinInfo(tn) === null))) {
          return xaFncapScanLoop(sr, funs, xaFncapStInd(st0), effctx);
        } else {
          return xaFncapScanLoop(sr, funs, st0, effctx);
        }
      }
    } else if (al_truthy(xaFncapIsInlineLamP(targ))) {
      const lh = xaParseLambdaHdr(tail(targ));
      const _lhok = xaChkLamHdrTypes(lh);
      const nbnd = xaSymSetAddList(nth(1n, lh), bnd);
      const lbody = nth(4n, lh);
      const st1 = (al_truthy(xaUqPsHasUniqP(nth(0n, lh))) ? xaFncapStUniq(st0) : st0);
      const st2 = xaFncapStUniqBit(st1, ((al_truthy(xaPureTypedBinderP(nth(0n, lh))) || al_truthy(nth(2n, lh))) ? 10n : 8n));
      return xaFncapScanLoop(xaPushExprsWith(nbnd, sr, lbody), funs, st2, effctx);
    } else {
      return xaFncapScanLoop(cons(cons(targ, nbd), sr), funs, (
        (al_equal(kind, 3n) &&
          (xaNthSafe(3n, effctx) === null) &&
          al_truthy(xaFncapEffTrackedCtxP(targ, bnd, effctx)))
          ? xaFncapStIndTracked(st0)
          : xaFncapStInd(st0)
      ), effctx);
    }
  }
}

/**
 * Checks direct call arguments against a callee's effect-annotated parameters, expanding an inline
 * container constructor in an effect-checked position first so its elements are checked one by one.
 */
export function xaFncapScanEffArgs(callee: unknown, args: unknown, idx: unknown, eps: unknown, bnd: unknown, funs: unknown, stypes: unknown, notc: unknown, st: unknown, sr: unknown): unknown {
  const ex = xaFncapExpandEffArgs(args, idx, eps, bnd, null, null, idx);
  return xaFncapScanEffArgsLoop(callee, head(ex), idx, tail(ex), bnd, funs, stypes, notc, st, sr);
}

/**
 * Expands an inline container constructor sitting in an effect-checked argument position into its own
 * elements (each inheriting the container's element effect), returning `(args . eps)` for one flat
 * tail-recursive scan. The non-element parts of the constructor (a `put` receiver and key) follow the
 * elements with no effect entry, so they are still scanned as ordinary arguments. Everything else is
 * passed through unchanged.
 */
export function xaFncapExpandEffArgs(args: unknown, idx: unknown, eps: unknown, bnd: unknown, aacc: unknown, eacc: unknown, nidx: unknown): unknown {
  if ((args === null)) {
    return cons(reverse(aacc), eacc);
  } else {
    const a = head(args);
    const pe = xaFncapEffParamAt(idx, eps);
    const sp = ((pe === null) ? null : xaFncapContSplit(a, bnd));
    if ((!(sp === null))) {
      const es = head(sp);
      const os = tail(sp);
      const ne = xaListLen(es);
      return xaFncapExpandEffArgs(tail(args), (idx + 1n), eps, bnd, xaRevPrepend(os, xaRevPrepend(es, aacc)), xaFncapAllEffEps(es, nidx, pe, eacc), (nidx + (ne + xaListLen(os))));
    } else {
      return xaFncapExpandEffArgs(tail(args), (idx + 1n), eps, bnd, cons(a, aacc), ((pe === null) ? eacc : cons(cons(nidx, pe), eacc)), (nidx + 1n));
    }
  }
}

/** Worker of `xa-fncap-scan-eff-args` partitioning already-expanded call arguments into `targs` vs normal */
export function xaFncapScanEffArgsLoop(callee: unknown, args: unknown, idx: unknown, eps: unknown, bnd: unknown, funs: unknown, stypes: unknown, notc: unknown, st: unknown, sr: unknown): unknown {
  if ((args === null)) {
    return cons(st, sr);
  } else {
    const a = head(args);
    const pe = xaFncapEffParamAt(idx, eps);
    if ((pe === null)) {
      return xaFncapScanEffArgsLoop(callee, tail(args), (idx + 1n), eps, bnd, funs, stypes, notc, st, cons(cons(a, bnd), sr));
    } else {
      const emask = nth(1n, pe);
      const eevars = nth(2n, pe);
      const ecnt = xaNthSafe(3n, pe);
      if (((a === null) || numberp(a) || stringp(a))) {
        return xaFncapScanEffArgsLoop(callee, tail(args), (idx + 1n), eps, bnd, funs, stypes, notc, st, sr);
      } else if (al_truthy(xaFncapIsInlineLamP(a))) {
        const lh = xaParseLambdaHdr(tail(a));
        const _lhok = xaChkLamHdrTypes(lh);
        const nbnd = xaSymSetAddList(nth(1n, lh), bnd);
        const st1 = (al_truthy(xaUqPsHasUniqP(nth(0n, lh))) ? xaFncapStUniq(st) : st);
        const st2 = (
          (al_truthy(xaPureTypedBinderP(nth(0n, lh))) || al_truthy(nth(2n, lh)))
            ? xaFncapStUniqBit(st1, 2n)
            : st1
        );
        const st3 = xaFncapStTarg(st2, [callee, emask, eevars, sym("lam"), [nbnd, nth(4n, lh)], ecnt]);
        return xaFncapScanEffArgsLoop(callee, tail(args), (idx + 1n), eps, bnd, funs, stypes, notc, st3, sr);
      } else if ((symbolp(a) && (!(xaFncapBndPeff(al_str(a), bnd) === null)))) {
        const st1 = xaFncapStTarg(st, [callee, emask, eevars, sym("peff"), xaFncapBndPeff(al_str(a), bnd), ecnt]);
        return xaFncapScanEffArgsLoop(callee, tail(args), (idx + 1n), eps, bnd, funs, stypes, notc, st1, sr);
      } else if ((symbolp(a) && (xaSbHasP(al_str(a), bnd) === null))) {
        const sn = al_str(a);
        if (al_truthy(xaSbHasP(sn, funs))) {
          return xaFncapScanEffArgsLoop(callee, tail(args), (idx + 1n), eps, bnd, funs, stypes, notc, ((!(xaFncapCalleeEffParams(sn, stypes) === null)) ? xaFncapStTarg(xaFncapStCallee(xaFncapStInd(st), sn), [callee, emask, eevars, sym("dyn"), null, ecnt]) : (((!(stypes === null)) && (!(xaSbGetVal((" ?fneffdecl:" + sn), stypes) === null))) ? xaFncapStTarg(xaFncapStInd(st), [callee, emask, eevars, sym("dyn"), null, ecnt]) : xaFncapStTarg(st, [callee, emask, eevars, sym("fn"), sn, ecnt]))), sr);
        } else if ((!(xaBuiltinInfo(xaBiName(sn)) === null))) {
          const extP = xaExternCP(sn, stypes);
          const rc = (al_truthy(extP) ? "ffi" : xaOpRequiredCap(sn));
          const thk = (al_truthy(extP) ? null : xaFncapHoKind(sn));
          const bm = ((rc === null) ? 0n : xaCapOneMask(rc));
          if ((al_equal(thk, 2n) ||
            al_equal(thk, 4n) ||
            al_equal(thk, 5n) ||
            al_equal(thk, 6n) ||
            al_equal(thk, 7n))) {
            throw new Error(("Capability error: " + (sn + " cannot be used as first-class value (worker purity requires direct call)")));
          } else if ((!(thk === null))) {
            return xaFncapScanEffArgsLoop(callee, tail(args), (idx + 1n), eps, bnd, funs, stypes, notc, xaFncapStTarg(xaFncapStMask(xaFncapStInd(st), bm), [callee, emask, eevars, sym("dyn"), null, ecnt]), sr);
          } else {
            return xaFncapScanEffArgsLoop(callee, tail(args), (idx + 1n), eps, bnd, funs, stypes, notc, xaFncapStTarg(st, [callee, emask, eevars, sym("bi"), cons(sn, bm), ecnt]), sr);
          }
        } else {
          return xaFncapScanEffArgsLoop(callee, tail(args), (idx + 1n), eps, bnd, funs, stypes, notc, xaFncapStTarg(xaFncapStInd(st), [callee, emask, eevars, sym("dyn"), null, ecnt]), cons(cons(a, bnd), sr));
        }
      } else {
        return xaFncapScanEffArgsLoop(callee, tail(args), (idx + 1n), eps, bnd, funs, stypes, notc, xaFncapStTarg((
          ((notc === null) && al_truthy(xaFncapEffTrackedP(a, bnd, stypes, 0n)))
            ? xaFncapStIndTracked(st)
            : xaFncapStInd(st)
        ), [callee, emask, eevars, sym("dyn"), null, ecnt]), cons(cons(a, bnd), sr));
      }
    }
  }
}

/**
 * Classifies an inline container constructor argument whose elements land in a parameter whose element
 * type carries the callee's effect: `1` for a `list`/`vec` literal (every argument is an element), `2` for
 * a `put`/`map-put` insertion (only the value is), `0` for anything else.
 */
export function xaFncapContKind(a: unknown, bnd: unknown): unknown {
  if (((pairp(a) === null) ||
    (symbolp(head(a)) === null) ||
    (xaProperListP(a) === null) ||
    (pairp(tail(a)) === null) ||
    (!(xaSbHasP(al_str(head(a)), bnd) === null)))) {
    return 0n;
  } else {
    const bn = xaBiName(al_str(head(a)));
    if (al_truthy(xaStrIn(bn, "list", "vec", "__xa_vec_lit"))) {
      return 1n;
    } else if ((al_truthy(xaStrIn(bn, "put", "map-put")) && al_equal(xaListLen(tail(a)), 3n))) {
      return 2n;
    } else {
      return 0n;
    }
  }
}

/**
 * Recognizes an inline container constructor argument (`(list ...)`, `(vec ...)`, `#(...)`,
 * `(put m k v)`) whose elements land in a parameter whose element type carries the callee's effect, so
 * each element is checked against that effect instead of counting as an unconstrained escape.
 */
export function xaFncapContainerCtorP(a: unknown, bnd: unknown): unknown {
  return al_bool((xaFncapContKind(a, bnd) > 0n));
}

/** Tags each argument of a `list`/`vec` literal as an element candidate for `xa-fncap-cont-split-loop`. */
export function xaFncapContItems(xs: unknown, acc: unknown): unknown {
  if ((pairp(xs) === null)) {
    return reverse(acc);
  } else {
    return xaFncapContItems(tail(xs), cons(cons(head(xs), true), acc));
  }
}

/**
 * Worklist flattening nested container constructors into `(elems . others)`: an item marked an element
 * candidate becomes an element unless it is itself a container, in which case its own parts are queued.
 * `n` bounds the work so a pathological literal cannot blow up the scan; exceeding it gives up (`nil`),
 * which leaves the argument opaque exactly as before this expansion existed.
 */
export function xaFncapContSplitLoop(stk: unknown, bnd: unknown, elems: unknown, others: unknown, n: unknown): unknown {
  if ((stk === null)) {
    return cons(reverse(elems), reverse(others));
  } else if ((n > 512n)) {
    return null;
  } else {
    const it = head(stk);
    const x = head(it);
    const rem = tail(stk);
    const k = xaFncapContKind(x, bnd);
    if (al_equal(k, 1n)) {
      return xaFncapContSplitLoop(xaAppendFast(xaFncapContItems(tail(x), null), rem), bnd, elems, others, (n + 1n));
    } else if (al_equal(k, 2n)) {
      const as = tail(x);
      return xaFncapContSplitLoop(cons(cons(nth(0n, as), null), cons(cons(nth(1n, as), null), cons(cons(nth(2n, as), true), rem))), bnd, elems, others, (n + 1n));
    } else if ((tail(it) === null)) {
      return xaFncapContSplitLoop(rem, bnd, elems, cons(x, others), (n + 1n));
    } else {
      return xaFncapContSplitLoop(rem, bnd, cons(x, elems), others, (n + 1n));
    }
  }
}

/**
 * Splits a container-constructor argument into the element expressions that inherit the parameter's
 * element effect and the remaining sub-expressions that stay ordinary arguments, flattening nested
 * containers so `(list (list io-fn))` and `(put (make-map) "k" io-fn)` are checked element by element.
 * Returns `(elems . others)`, or `nil` when the argument is not a container constructor.
 */
export function xaFncapContSplit(a: unknown, bnd: unknown): unknown {
  if ((xaFncapContainerCtorP(a, bnd) === null)) {
    return null;
  } else {
    return xaFncapContSplitLoop([cons(a, true)], bnd, null, null, 0n);
  }
}

/**
 * Prepends onto `acc` a positional effect entry for EVERY element of a container constructor, each
 * carrying the element effect `pe` of the parameter the container flows into, tagged `"cont"` so the
 * module-wide laundering check can tell a closure built into a container from one passed directly.
 */
export function xaFncapAllEffEps(xs: unknown, idx: unknown, pe: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return acc;
  } else {
    return xaFncapAllEffEps(tail(xs), (idx + 1n), pe, cons(cons(idx, ["eff", nth(1n, pe), nth(2n, pe), "cont"]), acc));
  }
}

/**
 * Returns `(name . eps)` when the target of a `funcall`/`apply`/`spawn` is an unshadowed user function with
 * effect-typed callback parameters (whose arguments must be checked like a direct call's), else `nil`.
 */
export function xaFncapCbTarget(args: unknown, bnd: unknown, funs: unknown, stypes: unknown): unknown {
  if ((pairp(args) &&
    symbolp(head(args)) &&
    (!(head(args) === null)) &&
    (xaSbHasP(al_str(head(args)), bnd) === null))) {
    const tn = al_str(head(args));
    if (al_truthy(xaSbHasP(tn, funs))) {
      const eps = xaFncapCalleeEffParams(tn, stypes);
      if ((eps === null)) {
        return null;
      } else {
        return cons(tn, eps);
      }
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/**
 * Records an unchecked dynamic (`'dyn`, plus `ind`) argument for every effect-typed parameter at index >= `from`
 * (the ones an `apply`/`spawn` feeds from a runtime list).
 */
export function xaFncapDynEffParams(callee: unknown, eps: unknown, from: unknown, st: unknown): unknown {
  if ((eps === null)) {
    return st;
  } else if ((head(head(eps)) >= from)) {
    const pe = tail(head(eps));
    return xaFncapDynEffParams(callee, tail(eps), from, xaFncapStTarg(xaFncapStInd(st), [callee, nth(1n, pe), nth(2n, pe), sym("dyn"), null]));
  } else {
    return xaFncapDynEffParams(callee, tail(eps), from, st);
  }
}

/**
 * Scans `(funcall F a ...)`, `(apply F a ... xs)` or `(spawn F xs)` for a user function F with effect-typed
 * callback parameters: positional arguments get the direct-call typed-effect checks, list-fed ones count as `'dyn`.
 */
export function xaFncapScanHoCb(bn: unknown, cbt: unknown, args: unknown, bnd: unknown, rem: unknown, funs: unknown, st: unknown, effctx: unknown): unknown {
  const tn = head(cbt);
  const eps = tail(cbt);
  const rest = tail(args);
  const nrest = xaListLen(rest);
  const abnd = xaFncapNoret(bnd, effctx);
  const npos = (al_equal(bn, "funcall") ? nrest : ((al_equal(bn, "apply") && (nrest > 0n)) ? (nrest - 1n) : 0n));
  const td = xaTakeDrop(rest, npos, null);
  const pr = xaFncapScanEffArgs(tn, head(td), 0n, eps, abnd, funs, nth(0n, effctx), xaNthSafe(3n, effctx), xaFncapStCallee(st, tn), xaPushExprsWith(abnd, rem, tail(td)));
  const st1 = (al_equal(bn, "funcall") ? head(pr) : xaFncapDynEffParams(tn, eps, npos, head(pr)));
  const st2 = (al_truthy(xaFncapFnNomEvarsP(tn, nth(0n, effctx))) ? xaFncapStInd(st1) : st1);
  return xaFncapScanLoop(tail(pr), funs, st2, effctx);
}

/**
 * Pushes only compound expressions and symbols from `xs` paired with `bnd` onto the capability scan stack,
 * skipping inert literals (numbers, strings, `nil`, `t`, floats).
 */
export function xaFncapPushExprs(bnd: unknown, acc: unknown, xs: unknown): unknown {
  if ((xs === null)) {
    return acc;
  } else {
    const x = head(xs);
    return xaFncapPushExprs(bnd, ((pairp(x) || symbolp(x)) ? cons(cons(x, bnd), acc) : acc), tail(xs));
  }
}

/** Sets `hasu` bit 16 on capability scan state `st` when `nm` names a function with `!unique` parameters in `fidx`. */
export function xaFncapMarkUqName(st: unknown, nm: unknown, effctx: unknown): unknown {
  const idx = xaNthSafe(6n, effctx);
  if (((idx === null) || (al_len(idx) < 5n))) {
    return st;
  } else {
    const up = al_at(idx, 4n);
    if ((up === null)) {
      return st;
    } else if (head(up).has(nm)) {
      return xaFncapStUniqBit(st, 16n);
    } else if ((al_truthy(xaStrHasUpperP(nm, 0n, al_len(nm))) && tail(up).has(stringDowncase(nm)))) {
      return xaFncapStUniqBit(st, 16n);
    } else {
      return st;
    }
  }
}

/** True when any name in list `nms` matches an entry in string-keyed uniqueness table `up` `(exact-map . low-map)`. */
export function xaFncapNamesInUpP(nms: unknown, up: unknown): unknown {
  if ((nms === null)) {
    return null;
  } else {
    const nm = head(nms);
    if ((head(up).has(nm) ||
      (al_truthy(xaStrHasUpperP(nm, 0n, al_len(nm))) && tail(up).has(stringDowncase(nm))))) {
      return true;
    } else {
      return xaFncapNamesInUpP(tail(nms), up);
    }
  }
}

/** True when any typed-effect argument in `targs` (recursing into `'lamrec`) references a `!unique`-param function in `up`. */
export function xaFncapTargsInUpP(stk: unknown, up: unknown): unknown {
  if ((stk === null)) {
    return null;
  } else {
    const ta = head(stk);
    const rem = tail(stk);
    const kind = nth(3n, ta);
    const aval = nth(4n, ta);
    if (al_eq(kind, sym("fn"))) {
      if ((head(up).has(aval) ||
        (al_truthy(xaStrHasUpperP(aval, 0n, al_len(aval))) && tail(up).has(stringDowncase(aval))))) {
        return true;
      } else {
        return xaFncapTargsInUpP(rem, up);
      }
    } else if (al_eq(kind, sym("lamrec"))) {
      return xaFncapTargsInUpP(xaAppendFast(nth(9n, aval), rem), up);
    } else {
      return xaFncapTargsInUpP(rem, up);
    }
  }
}

/** Builds a string-keyed `(exact-map . low-map)` of `!unique`-parameter function names from `utbl` for fused scanning. */
export function xaFncapBuildUpstrLoop(ks: unknown, utbl: unknown, em: unknown, lm: unknown): unknown {
  if ((ks === null)) {
    if ((al_len(em) === 0n)) {
      return null;
    } else {
      return cons(em, lm);
    }
  } else {
    const fn = head(ks);
    const uhit = xaSbGetVal(fn, utbl);
    if ((pairp(uhit) && (!(head(uhit) === null)))) {
      return xaFncapBuildUpstrLoop(tail(ks), utbl, mapPut(em, fn, true), mapPut(lm, stringDowncase(fn), true));
    } else {
      return xaFncapBuildUpstrLoop(tail(ks), utbl, em, lm);
    }
  }
}

/** Builds the string-keyed `!unique`-parameter set from `utbl`'s `" ?uq_pfns"` list (falling back to all `utbl` keys). */
export function xaFncapBuildUpstr(utbl: unknown): unknown {
  if ((utbl === null)) {
    return null;
  } else {
    const pfns = xaSbGetVal(" ?uq_pfns", utbl);
    if ((!(pfns === null))) {
      return xaFncapBuildUpstrLoop(pfns, utbl, new Map(), new Map());
    } else {
      return xaFncapBuildUpstrLoop(mapKeys(utbl), utbl, new Map(), new Map());
    }
  }
}

/**
 * True when capability summary `rec1` needs uniqueness checking (uses `with-arena`/`__xa_uniq`/unique lambda or
 * references any `!unique`-parameter function via calls, escapes, parallel workers, or typed-effect args).
 */
export function xaFncapRecNeedsUqP(rec1: unknown, fidx: unknown): unknown {
  const h = nth(9n, rec1);
  if ((!((h & 17n) === 0n))) {
    return true;
  } else if (((fidx === null) || (al_len(fidx) < 5n) || (al_at(fidx, 4n) === null))) {
    return null;
  } else {
    const up = al_at(fidx, 4n);
    return al_or(
      xaFncapNamesInUpP(nth(2n, rec1), up),
      () => al_or(
        xaFncapNamesInUpP(nth(6n, rec1), up),
        () => ((!(nth(10n, rec1) === null)) ? xaFncapTargsInUpP(nth(10n, rec1), up) : null)
      )
    );
  }
}

/**
 * Scans a non-special call form `(hn args...)`, validating `xa-try` thunk arity, higher-order calls,
 * `extern-c` calls, local effect variables, and callee typed-effect arguments.
 */
export function xaFncapScanCall(hn: unknown, args: unknown, bnd: unknown, rem: unknown, funs: unknown, st: unknown, effctx: unknown): unknown {
  const abnd = (
    ((xaNthSafe(4n, effctx) === null) || al_truthy(xaFncapRetCtorP(hn, bnd)))
      ? bnd
      : xaFncapNoret(bnd, effctx)
  );
  const s1 = xaFncapPushExprs(abnd, rem, args);
  const st_2 = xaFncapMarkUqName(st, hn, effctx);
  if (((al_equal(hn, "__xa_b_xa-try") ||
      (al_equal(hn, "xa-try") &&
        (xaSbHasP(hn, bnd) === null) &&
        (xaSbGetVal(hn, funs) === null) &&
        (xaExternCP(hn, nth(0n, effctx)) === null))) &&
    pairp(args) &&
    (tail(args) === null) &&
    al_truthy(xaFncapIsInlineLamP(head(args))) &&
    pairp(head(tail(head(args)))))) {
    throw new Error(("Type error: xa-try expects a 0-argument thunk, got " + (al_str(xaListLen(head(tail(head(args))))) + "-arg lambda")));
  } else if ((al_equal(hn, "__xa_par_run") || al_equal(hn, "__xa_future"))) {
    return xaFncapScanHo(xaFncapHoKind(hn), args, bnd, rem, funs, st_2, effctx);
  } else if ((al_equal(hn, "__xa_par_vec") || al_equal(hn, "__xa_par_ref"))) {
    return xaFncapScanLoop(s1, funs, st_2, effctx);
  } else {
    const bh = xaAvlGet(hn, bnd);
    if ((!(bh === null))) {
      const bv = tail(bh);
      if ((pairp(bv) && al_equal(head(bv), "eff") && (xaNthSafe(3n, bv) === null))) {
        const _evok = xaFncapChkEvarsDecl(nth(2n, bv), nth(2n, effctx), nth(1n, effctx), ("calling " + hn));
        const st1 = xaFncapStEvars(xaFncapStMask(st_2, nth(1n, bv)), nth(2n, bv));
        return xaFncapScanLoop(s1, funs, st1, effctx);
      } else if (al_eq(bv, sym("local-lam"))) {
        return xaFncapScanLoop(s1, funs, st_2, effctx);
      } else {
        return xaFncapScanLoop(s1, funs, xaFncapStInd(st_2), effctx);
      }
    } else if (al_truthy(xaExternCP(hn, nth(0n, effctx)))) {
      return xaFncapScanLoop(s1, funs, xaFncapStCap(st_2, "ffi"), effctx);
    } else {
      const frec = xaSbGetVal(hn, funs);
      if ((!(frec === null))) {
        if ((xaListLen(args) === nth(1n, frec))) {
          const st1 = xaFncapStCallee(st_2, hn);
          const idx = xaNthSafe(6n, effctx);
          const eps = (
            (!(idx === null))
              ? (() => {
                const epm = al_at(idx, 2n);
                if ((epm === null)) {
                  return null;
                } else {
                  return epm.get(hn);
                }
              })()
              : xaFncapCalleeEffParams(hn, nth(0n, effctx))
          );
          if ((eps === null)) {
            return xaFncapScanLoop(s1, funs, st1, effctx);
          } else {
            const pr = xaFncapScanEffArgs(hn, args, 0n, eps, abnd, funs, nth(0n, effctx), xaNthSafe(3n, effctx), st1, rem);
            return xaFncapScanLoop(tail(pr), funs, head(pr), effctx);
          }
        } else {
          return xaFncapScanLoop(s1, funs, xaFncapStInd(st_2), effctx);
        }
      } else {
        const hk = xaFncapHoKind(hn);
        const cbt = (
          (al_equal(hk, 0n) || al_equal(hk, 3n))
            ? xaFncapCbTarget(args, bnd, funs, nth(0n, effctx))
            : null
        );
        if ((!(cbt === null))) {
          return xaFncapScanHoCb(xaBiName(hn), cbt, args, bnd, rem, funs, xaFncapStCap(st_2, xaFncapHoReq(hk)), effctx);
        } else if ((!(hk === null))) {
          return xaFncapScanHo(hk, args, bnd, rem, funs, st_2, effctx);
        } else {
          const bn = xaBiName(hn);
          const s2 = (
            ((al_equal(bn, "null") || al_equal(bn, "not") || al_equal(bn, "functionp")) &&
              pairp(args) &&
              (tail(args) === null) &&
              symbolp(head(args)) &&
              al_truthy(xaSbHasP(" ?has_eff_bnd", bnd)) &&
              (!(xaFncapBndPeff(al_str(head(args)), bnd) === null)))
              ? rem
              : s1
          );
          return xaFncapScanLoop(s2, funs, xaFncapStCap(st_2, xaOpCallRequiredCap(hn, args)), effctx);
        }
      }
    }
  }
}

/** Tests whether symbol name `nm` appears in a list of binding symbols `syms`. */
export function xaFncapSymInListP(nm: unknown, syms: unknown): unknown {
  if ((syms === null)) {
    return null;
  } else if ((symbolp(head(syms)) && al_equal(al_str(head(syms)), nm))) {
    return true;
  } else {
    return xaFncapSymInListP(nm, tail(syms));
  }
}

/** Counts bindings in `bnds` whose bound variable name equals `nm` to detect duplicate parallel `let` binders. */
export function xaFncapDupBndP(nm: unknown, bnds: unknown, cnt: unknown): unknown {
  if ((pairp(bnds) === null)) {
    return al_bool((cnt > 1n));
  } else if ((pairp(head(bnds)) &&
    symbolp(xaMacBndVar(head(bnds))) &&
    al_equal(al_str(xaMacBndVar(head(bnds))), nm))) {
    return xaFncapDupBndP(nm, tail(bnds), (cnt + 1n));
  } else {
    return xaFncapDupBndP(nm, tail(bnds), cnt);
  }
}

/** Tests whether any parameter spec in a lambda's `rawps` carries an explicit `(fn ... eff)` effect annotation. */
export function xaFncapLamHasEffParamP(rawps: unknown): unknown {
  if ((pairp(rawps) === null)) {
    return null;
  } else if ((pairp(head(rawps)) &&
    pairp(tail(head(rawps))) &&
    (!(xaFncapRawtFnEff(nth(1n, head(rawps))) === null)))) {
    return true;
  } else {
    return xaFncapLamHasEffParamP(tail(rawps));
  }
}

/** Pushes every RHS of a `let` binding list onto the direct-call escape-check stack, returning `'bad` on malformed entries. */
export function xaFncapDirectPushLetRhss(bnds: unknown, inLam: unknown, stk: unknown): unknown {
  if ((bnds === null)) {
    return stk;
  } else if ((pairp(bnds) === null)) {
    return sym("bad");
  } else {
    const b = head(bnds);
    if (((pairp(b) === null) || (pairp(tail(b)) === null))) {
      return sym("bad");
    } else {
      return xaFncapDirectPushLetRhss(tail(bnds), inLam, cons(cons(nth(1n, b), inLam), stk));
    }
  }
}

/** Checks whether any binding in a `let` binding list shadows `nm`, returning `'bad` on malformed binding lists. */
export function xaFncapDirectLetShadowsP(bnds: unknown, nm: unknown): unknown {
  if ((bnds === null)) {
    return null;
  } else if ((pairp(bnds) === null)) {
    return sym("bad");
  } else if (((pairp(head(bnds)) === null) || (symbolp(xaMacBndVar(head(bnds))) === null))) {
    return sym("bad");
  } else if (al_equal(al_str(xaMacBndVar(head(bnds))), nm)) {
    return true;
  } else {
    return xaFncapDirectLetShadowsP(tail(bnds), nm);
  }
}

/** Sequentially pushes `let*` RHSs (and `body` if `nm` is never shadowed) onto the direct-call escape-check stack. */
export function xaFncapDirectPushLetstar(bnds: unknown, body: unknown, nm: unknown, inLam: unknown, stk: unknown): unknown {
  if ((bnds === null)) {
    return xaPushExprsWith(inLam, stk, body);
  } else if ((pairp(bnds) === null)) {
    return sym("bad");
  } else {
    const b = head(bnds);
    if (((pairp(b) === null) || (pairp(tail(b)) === null) || (symbolp(xaMacBndVar(b)) === null))) {
      return sym("bad");
    } else {
      const s1 = cons(cons(nth(1n, b), inLam), stk);
      if (al_equal(al_str(xaMacBndVar(b)), nm)) {
        return s1;
      } else {
        return xaFncapDirectPushLetstar(tail(bnds), body, nm, inLam, s1);
      }
    }
  }
}

/** Pushes all `cond` clause expressions onto the direct-call escape-check stack, returning `'bad` on malformed clauses. */
export function xaFncapDirectPushCond(cls: unknown, inLam: unknown, stk: unknown): unknown {
  if ((cls === null)) {
    return stk;
  } else if (((pairp(cls) === null) || (pairp(head(cls)) === null) || (xaProperListP(head(cls)) === null))) {
    return sym("bad");
  } else {
    return xaFncapDirectPushCond(tail(cls), inLam, xaPushExprsWith(inLam, stk, head(cls)));
  }
}

/** Pushes all `case` clause bodies (skipping key datums) onto the direct-call escape-check stack, returning `'bad` on malformed clauses. */
export function xaFncapDirectPushCase(cls: unknown, inLam: unknown, stk: unknown): unknown {
  if ((cls === null)) {
    return stk;
  } else if (((pairp(cls) === null) || (pairp(head(cls)) === null) || (xaProperListP(head(cls)) === null))) {
    return sym("bad");
  } else {
    return xaFncapDirectPushCase(tail(cls), inLam, xaPushExprsWith(inLam, stk, tail(head(cls))));
  }
}

/**
 * Explicit-stack escape verifier proving local binding `nm` is never mutated, never captured by any nested `lambda`,
 * and never referenced outside direct same-level call head position `(nm arg ...)`.
 */
export function xaFncapVarDirectLoop(stk: unknown, nm: unknown): unknown {
  if ((stk === null)) {
    return true;
  } else {
    const it = head(stk);
    const rem = tail(stk);
    const expr = head(it);
    const inLam = tail(it);
    if (symbolp(expr)) {
      if (al_equal(al_str(expr), nm)) {
        return null;
      } else {
        return xaFncapVarDirectLoop(rem, nm);
      }
    } else if ((pairp(expr) === null)) {
      return xaFncapVarDirectLoop(rem, nm);
    } else if ((xaProperListP(expr) === null)) {
      return null;
    } else {
      const hd = head(expr);
      const args = tail(expr);
      if ((symbolp(hd) === null)) {
        return xaFncapVarDirectLoop(xaPushExprsWith(inLam, rem, expr), nm);
      } else {
        switch (hd) {
          case sym("quote"):
          {
            return xaFncapVarDirectLoop(rem, nm);
          }
          case sym("let"):
          {
            if (((pairp(args) === null) || (pairp(tail(args)) === null))) {
              return null;
            } else {
              const s1 = xaFncapDirectPushLetRhss(head(args), inLam, rem);
              const sh = xaFncapDirectLetShadowsP(head(args), nm);
              if ((al_eq(s1, sym("bad")) || al_eq(sh, sym("bad")))) {
                return null;
              } else {
                return xaFncapVarDirectLoop((al_truthy(sh) ? s1 : xaPushExprsWith(inLam, s1, tail(args))), nm);
              }
            }
          }
          case sym("let*"):
          {
            if (((pairp(args) === null) || (pairp(tail(args)) === null))) {
              return null;
            } else {
              const s1 = xaFncapDirectPushLetstar(head(args), tail(args), nm, inLam, rem);
              if (al_eq(s1, sym("bad"))) {
                return null;
              } else {
                return xaFncapVarDirectLoop(s1, nm);
              }
            }
          }
          case sym("mv-let"):
          case sym("bind"):
          {
            if (((pairp(args) === null) ||
              (pairp(tail(args)) === null) ||
              (pairp(tail(tail(args))) === null) ||
              (xaProperListP(head(args)) === null))) {
              return null;
            } else {
              const sh = xaFncapSymInListP(nm, xaPureParamNames(head(args), null));
              const s1 = cons(
                cons(nth(1n, args), inLam),
                (al_truthy(sh) ? rem : xaPushExprsWith(inLam, rem, tail(tail(args))))
              );
              return xaFncapVarDirectLoop(s1, nm);
            }
          }
          case sym("lambda"):
          {
            if ((pairp(args) === null)) {
              return null;
            } else {
              const lh = xaParseLambdaHdr(args);
              if (al_truthy(xaFncapSymInListP(nm, nth(1n, lh)))) {
                return xaFncapVarDirectLoop(rem, nm);
              } else {
                return xaFncapVarDirectLoop(xaPushExprsWith(true, rem, nth(4n, lh)), nm);
              }
            }
          }
          case sym("cond"):
          {
            const s1 = xaFncapDirectPushCond(args, inLam, rem);
            if (al_eq(s1, sym("bad"))) {
              return null;
            } else {
              return xaFncapVarDirectLoop(s1, nm);
            }
          }
          case sym("case"):
          {
            if ((pairp(args) === null)) {
              return null;
            } else {
              const s1 = xaFncapDirectPushCase(tail(args), inLam, cons(cons(head(args), inLam), rem));
              if (al_eq(s1, sym("bad"))) {
                return null;
              } else {
                return xaFncapVarDirectLoop(s1, nm);
              }
            }
          }
          case sym("if"):
          case sym("and"):
          case sym("or"):
          case sym("progn"):
          case sym("catch-return"):
          case sym("return-val"):
          case sym("values"):
          case sym("with-arena"):
          {
            return xaFncapVarDirectLoop(xaPushExprsWith(inLam, rem, args), nm);
          }
          default:
          {
            const hn = al_str(hd);
            if (al_equal(hn, "__xa_vec_lit")) {
              return xaFncapVarDirectLoop(rem, nm);
            } else if (al_equal(hn, "__xa_setq")) {
              if (((pairp(args) === null) || (pairp(tail(args)) === null) || (symbolp(head(args)) === null))) {
                return null;
              } else if (al_equal(al_str(head(args)), nm)) {
                return null;
              } else {
                return xaFncapVarDirectLoop(cons(cons(nth(1n, args), inLam), rem), nm);
              }
            } else if (al_equal(hn, "__xa_uniq")) {
              if (((pairp(args) === null) || (pairp(tail(args)) === null))) {
                return null;
              } else {
                return xaFncapVarDirectLoop(cons(cons(nth(1n, args), inLam), rem), nm);
              }
            } else if (al_equal(hn, "__xa_while")) {
              return xaFncapVarDirectLoop(xaPushExprsWith(inLam, rem, args), nm);
            } else if (al_equal(hn, nm)) {
              if (al_truthy(inLam)) {
                return null;
              } else {
                return xaFncapVarDirectLoop(xaPushExprsWith(inLam, rem, args), nm);
              }
            } else {
              return xaFncapVarDirectLoop(xaPushExprsWith(inLam, rem, args), nm);
            }
          }
        }
      }
    }
  }
}

/**
 * Processes parallel `let` bindings for `xa-fncap-scan-loop`: inlines non-escaping local lambda bodies directly into
 * the enclosing scan state (binding `'local-lam` in `nbnd`) so direct calls require no `!dyn`. An initializer is
 * scanned outside return position, and a name bound to an effect-tracked projection keeps that status.
 */
export function xaFncapScanLetBnds(bnds: unknown, allb: unknown, body: unknown, obnd: unknown, nbnd: unknown, funs: unknown, st: unknown, stk: unknown, effctx: unknown): unknown {
  if ((pairp(bnds) === null)) {
    return [nbnd, st, stk];
  } else {
    const b = head(bnds);
    if (((pairp(b) === null) || (pairp(tail(b)) === null))) {
      return xaFncapScanLetBnds(tail(bnds), allb, body, obnd, nbnd, funs, st, stk, effctx);
    } else {
      const v0 = head(b);
      const rhs = nth(1n, b);
      const nm = al_str(xaMacBndVar(b));
      if ((symbolp(v0) &&
        (!(v0 === null)) &&
        (tail(tail(b)) === null) &&
        al_truthy(xaFncapIsInlineLamP(rhs)) &&
        (xaFncapDupBndP(nm, allb, 0n) === null) &&
        al_truthy((() => {
          const lh = xaParseLambdaHdr(tail(rhs));
          return (
            (xaFncapLamHasEffParamP(nth(0n, lh)) === null)
              ? xaFncapVarDirectLoop(xaPushExprsWith(null, null, body), nm)
              : null
          );
        })()))) {
        const lh = xaParseLambdaHdr(tail(rhs));
        const lbnd = xaFncapBindLamParams(nth(0n, lh), obnd);
        const st1 = (al_truthy(xaUqPsHasUniqP(nth(0n, lh))) ? xaFncapStUniq(st) : st);
        const st2 = xaFncapStUniqBit(st1, ((al_truthy(xaPureTypedBinderP(nth(0n, lh))) || al_truthy(nth(2n, lh))) ? 10n : 8n));
        const stk1 = xaPushExprsWith(lbnd, stk, nth(4n, lh));
        return xaFncapScanLetBnds(tail(bnds), allb, body, obnd, xaAvlPut(nm, sym("local-lam"), nbnd), funs, st2, stk1, effctx);
      } else {
        return xaFncapScanLetBnds(tail(bnds), allb, body, obnd, xaFncapPutBnd(nm, xaFncapLetBndVal(b, rhs, obnd, funs, effctx), nbnd), funs, st, cons(cons(rhs, xaFncapNoret(obnd, effctx)), stk), effctx);
      }
    }
  }
}

/**
 * Processes sequential `let*` bindings for `xa-fncap-scan-loop`, inlining non-escaping local lambda bodies directly
 * into the enclosing scan state (binding `'local-lam`) when remaining bindings and body only direct-call it.
 */
export function xaFncapScanLetstarBnds(bnds: unknown, body: unknown, cbnd: unknown, funs: unknown, st: unknown, stk: unknown, effctx: unknown): unknown {
  if ((pairp(bnds) === null)) {
    return [cbnd, st, stk];
  } else {
    const b = head(bnds);
    if (((pairp(b) === null) || (pairp(tail(b)) === null))) {
      return xaFncapScanLetstarBnds(tail(bnds), body, cbnd, funs, st, stk, effctx);
    } else {
      const v0 = head(b);
      const rhs = nth(1n, b);
      const nm = al_str(xaMacBndVar(b));
      const tail_2 = tail(bnds);
      if ((symbolp(v0) &&
        (!(v0 === null)) &&
        (tail(tail(b)) === null) &&
        al_truthy(xaFncapIsInlineLamP(rhs)) &&
        al_truthy((() => {
          const lh = xaParseLambdaHdr(tail(rhs));
          return (
            (xaFncapLamHasEffParamP(nth(0n, lh)) === null)
              ? (() => {
                const s0 = xaFncapDirectPushLetstar(tail_2, body, nm, null, null);
                return ((!(al_eq(s0, sym("bad")))) ? xaFncapVarDirectLoop(s0, nm) : null);
              })()
              : null
          );
        })()))) {
        const lh = xaParseLambdaHdr(tail(rhs));
        const lbnd = xaFncapBindLamParams(nth(0n, lh), cbnd);
        const st1 = (al_truthy(xaUqPsHasUniqP(nth(0n, lh))) ? xaFncapStUniq(st) : st);
        const st2 = xaFncapStUniqBit(st1, ((al_truthy(xaPureTypedBinderP(nth(0n, lh))) || al_truthy(nth(2n, lh))) ? 10n : 8n));
        const stk1 = xaPushExprsWith(lbnd, stk, nth(4n, lh));
        return xaFncapScanLetstarBnds(tail_2, body, xaAvlPut(nm, sym("local-lam"), cbnd), funs, st2, stk1, effctx);
      } else {
        return xaFncapScanLetstarBnds(tail_2, body, xaFncapPutBnd(nm, xaFncapLetBndVal(b, rhs, cbnd, funs, effctx), cbnd), funs, st, cons(cons(rhs, xaFncapNoret(cbnd, effctx)), stk), effctx);
      }
    }
  }
}

/** Component types of a declared `(values T0 T1 ...)` return type, or `nil` for any other return type. */
export function xaFncapValuesComps(rawret: unknown): unknown {
  if ((pairp(rawret) &&
    al_truthy(xaProperListP(rawret)) &&
    symbolp(head(rawret)) &&
    al_equal(stringDowncase(al_str(head(rawret))), "values"))) {
    return tail(rawret);
  } else {
    return null;
  }
}

/**
 * Pushes the operands of a `(values ...)`, keeping return-position status only on the components whose
 * declared return-type slot publishes an effect variable. C2 hid an effectful callback in the `(vec any)`
 * component of a `(values (Box !e) (vec any))` return, which publishes none and must not be covered.
 */
export function xaFncapPushValuesLoop(args: unknown, idx: unknown, comps: unknown, bnd: unknown, nbnd: unknown, stk: unknown): unknown {
  if ((pairp(args) === null)) {
    return stk;
  } else {
    return xaFncapPushValuesLoop(tail(args), (idx + 1n), comps, bnd, nbnd, cons(
      cons(head(args), ((xaFncapRawtEvars([xaNthSafe(idx, comps)], null) === null) ? nbnd : bnd)),
      stk
    ));
  }
}

/** Entry point of `xa-fncap-push-values-loop`, skipped when the function publishes no effect variable at all. */
export function xaFncapPushValues(args: unknown, bnd: unknown, rem: unknown, effctx: unknown): unknown {
  if ((xaNthSafe(4n, effctx) === null)) {
    return xaPushExprsWith(bnd, rem, args);
  } else {
    return xaFncapPushValuesLoop(args, 0n, xaFncapValuesComps(xaNthSafe(5n, effctx)), bnd, xaFncapNoret(bnd, effctx), rem);
  }
}

/**
 * Explicit-stack per-function capability/effect scanner tracking caps, callees, escapes (escaping `!e` callbacks need
 * `!e` declared), parallel workers, typed-effect args, and `!T`/typed binders (alias-expanded `!` binders rejected).
 */
export function xaFncapScanLoop(stk: unknown, funs: unknown, st: unknown, effctx: unknown): unknown {
  if ((stk === null)) {
    return st;
  } else {
    const it = head(stk);
    const rem = tail(stk);
    const expr = head(it);
    const bnd = tail(it);
    if (symbolp(expr)) {
      const nm = al_str(expr);
      const bh = xaAvlGet(nm, bnd);
      if ((bh === null)) {
        if ((((al_len(nm) > 0n) &&
            (al_at(nm, 0n) === 95n) &&
            (al_equal(nm, "__xa_par_run") || al_equal(nm, "__xa_future"))) ||
          al_eq(expr, sym("pmap")) ||
          al_eq(expr, sym("pmap-vec")) ||
          al_eq(expr, sym("pfold")))) {
          throw new Error(("Capability error: " + (nm + " cannot be used as first-class value (worker purity requires direct call)")));
        } else {
          const st0 = xaFncapMarkUqName(st, nm, effctx);
          const rc = (al_truthy(xaExternCP(nm, nth(0n, effctx))) ? "ffi" : xaOpRequiredCap(nm));
          if ((!(rc === null))) {
            return xaFncapScanLoop(rem, funs, xaFncapStEscbi(st0, nm, rc), effctx);
          } else if (al_truthy(xaSbHasP(nm, funs))) {
            return xaFncapScanLoop(rem, funs, xaFncapStEscfn(st0, nm), effctx);
          } else {
            return xaFncapScanLoop(rem, funs, st0, effctx);
          }
        }
      } else if ((xaSbHasP(" ?has_eff_bnd", bnd) === null)) {
        return xaFncapScanLoop(rem, funs, st, effctx);
      } else {
        const bv = tail(bh);
        if ((pairp(bv) &&
          al_equal(head(bv), "eff") &&
          (xaNthSafe(3n, bv) === null) &&
          ((!(al_equal(nth(1n, bv), 0n))) || (!(nth(2n, bv) === null))))) {
          const _evok = xaFncapChkEvarsDecl(nth(2n, bv), nth(2n, effctx), nth(1n, effctx), ("escaping " + nm));
          const retok = (
            (xaSbHasP(" ?noret", bnd) === null)
              ? xaFncapEvarsAllInP(nth(2n, bv), xaNthSafe(4n, effctx))
              : null
          );
          const st1 = xaFncapStEvars(xaFncapStMask(st, nth(1n, bv)), nth(2n, bv));
          return xaFncapScanLoop(rem, funs, ((!(al_equal(nth(1n, bv), 0n))) ? xaFncapStEscpv(st1, nm, head(xaMaskToCaps(nth(1n, bv)))) : (al_truthy(retok) ? st1 : xaFncapStEscpv(st1, nm, "dyn"))), effctx);
        } else {
          return xaFncapScanLoop(rem, funs, st, effctx);
        }
      }
    } else if ((pairp(expr) === null)) {
      return xaFncapScanLoop(rem, funs, st, effctx);
    } else {
      const hd = head(expr);
      const args = tail(expr);
      if ((symbolp(hd) === null)) {
        return xaFncapScanLoop(xaPushExprsWith(bnd, rem, expr), funs, xaFncapStInd(st), effctx);
      } else {
        switch (hd) {
          case sym("quote"):
          {
            return xaFncapScanLoop(rem, funs, st, effctx);
          }
          case sym("let"):
          {
            if (((pairp(args) === null) || (pairp(tail(args)) === null))) {
              return xaFncapScanLoop(rem, funs, st, effctx);
            } else {
              const bnds = head(args);
              const body = tail(args);
              const lr = xaFncapScanLetBnds(bnds, bnds, body, bnd, bnd, funs, st, rem, effctx);
              return xaFncapScanLoop(xaPushExprsWith(nth(0n, lr), nth(2n, lr), body), funs, nth(1n, lr), effctx);
            }
          }
          case sym("let*"):
          {
            if (((pairp(args) === null) || (pairp(tail(args)) === null))) {
              return xaFncapScanLoop(rem, funs, st, effctx);
            } else {
              const body = tail(args);
              const lr = xaFncapScanLetstarBnds(head(args), body, bnd, funs, st, rem, effctx);
              return xaFncapScanLoop(xaPushExprsWith(nth(0n, lr), nth(2n, lr), body), funs, nth(1n, lr), effctx);
            }
          }
          case sym("mv-let"):
          case sym("bind"):
          {
            if (((pairp(args) === null) || (pairp(tail(args)) === null) || (pairp(tail(tail(args))) === null))) {
              return xaFncapScanLoop(rem, funs, st, effctx);
            } else {
              const _uqok = xaChkBinderUniqLoop(head(args));
              const _nvok = xaChkBinderNotValuesLoop(head(args));
              const nbnd = xaSymSetAddList(xaPureParamNames(head(args), null), bnd);
              const st1 = (al_truthy(xaPureTypedBinderP(head(args))) ? xaFncapStUniqBit(st, 10n) : st);
              const s1 = cons(cons(nth(1n, args), xaFncapNoret(bnd, effctx)), xaPushExprsWith(nbnd, rem, tail(tail(args))));
              return xaFncapScanLoop(s1, funs, st1, effctx);
            }
          }
          case sym("lambda"):
          {
            if ((pairp(args) === null)) {
              return xaFncapScanLoop(rem, funs, st, effctx);
            } else {
              const lh = xaParseLambdaHdr(args);
              const _rtok = (
                (al_truthy(nth(2n, lh)) && al_truthy(xaLamRetHasUniqP(nth(3n, lh))))
                  ? (() => { throw new Error("Type error: uniqueness annotation ! is not supported in lambda return type"); })()
                  : true
              );
              const _lhok = xaChkLamHdrTypes(lh);
              const nbnd = xaSymSetAddList(nth(1n, lh), bnd);
              const st1 = (al_truthy(xaUqPsHasUniqP(nth(0n, lh))) ? xaFncapStUniq(st) : st);
              const st2 = xaFncapStUniqBit(st1, ((al_truthy(xaPureTypedBinderP(nth(0n, lh))) || al_truthy(nth(2n, lh))) ? 10n : 8n));
              return xaFncapScanLoop(rem, funs, xaFncapStEsclam(st2, nbnd, nth(4n, lh)), effctx);
            }
          }
          case sym("cond"):
          {
            return xaFncapScanLoop(xaFncapPushCond(args, bnd, rem), funs, st, effctx);
          }
          case sym("case"):
          {
            if ((pairp(args) === null)) {
              return xaFncapScanLoop(rem, funs, st, effctx);
            } else {
              const s1 = cons(cons(head(args), bnd), rem);
              return xaFncapScanLoop(xaFncapPushCase(tail(args), bnd, s1), funs, st, effctx);
            }
          }
          case sym("if"):
          {
            const s1 = (
              (pairp(args) &&
                symbolp(head(args)) &&
                al_truthy(xaSbHasP(" ?has_eff_bnd", bnd)) &&
                (!(xaFncapBndPeff(al_str(head(args)), bnd) === null)))
                ? xaFncapPushExprs(bnd, rem, tail(args))
                : xaFncapPushExprs(bnd, rem, args)
            );
            return xaFncapScanLoop(s1, funs, st, effctx);
          }
          case sym("and"):
          case sym("or"):
          case sym("progn"):
          case sym("catch-return"):
          case sym("return-val"):
          {
            return xaFncapScanLoop(xaFncapPushExprs(bnd, rem, args), funs, st, effctx);
          }
          case sym("values"):
          {
            return xaFncapScanLoop(xaFncapPushValues(args, bnd, rem, effctx), funs, st, effctx);
          }
          case sym("with-arena"):
          {
            return xaFncapScanLoop(xaPushExprsWith(bnd, rem, args), funs, xaFncapStUniq(st), effctx);
          }
          default:
          {
            const hn = al_str(hd);
            if (((al_len(hn) > 0n) && (al_at(hn, 0n) === 95n))) {
              if (al_equal(hn, "__xa_vec_lit")) {
                return xaFncapScanLoop(rem, funs, st, effctx);
              } else if (al_equal(hn, "__xa_setq")) {
                const s1 = (pairp(tail(args)) ? cons(cons(nth(1n, args), bnd), rem) : rem);
                return xaFncapScanLoop(s1, funs, xaFncapStUniqBit(st, 4n), effctx);
              } else if (al_equal(hn, "__xa_uniq")) {
                const s1 = (pairp(tail(args)) ? cons(cons(nth(1n, args), bnd), rem) : rem);
                const b1 = ((pairp(args) && (!(head(args) === null))) ? 1n : 0n);
                const b2 = ((pairp(tail(args)) && pairp(tail(tail(args)))) ? 2n : 0n);
                const bits = (8n | (b1 | b2));
                const st1 = xaFncapStUniqBit(st, bits);
                return xaFncapScanLoop(s1, funs, st1, effctx);
              } else if (al_equal(hn, "__xa_while")) {
                return xaFncapScanLoop(xaPushExprsWith(bnd, rem, args), funs, st, effctx);
              } else {
                return xaFncapScanCall(hn, args, bnd, rem, funs, st, effctx);
              }
            } else {
              return xaFncapScanCall(hn, args, bnd, rem, funs, st, effctx);
            }
          }
        }
      }
    }
  }
}

/** Extracts `'lam` payload `(nbnd lbody)` entries from `targs` onto `acc` for transitive worklist scanning. */
export function xaFncapTargsLams(targs: unknown, acc: unknown): unknown {
  if ((targs === null)) {
    return acc;
  } else {
    const ta = head(targs);
    return xaFncapTargsLams(tail(targs), (al_eq(nth(3n, ta), sym("lam")) ? cons(nth(4n, ta), acc) : acc));
  }
}

/**
 * Bitwise-ORs required capability masks of escaping effectful builtins from typed-effect callbacks into `mask`;
 * a name an `(extern-c ...)` of the module binds (`stypes`) is a foreign function, charged `!ffi`.
 */
export function xaFncapEscbisMask(escbis: unknown, stypes: unknown, mask: unknown): unknown {
  if ((escbis === null)) {
    return mask;
  } else {
    const rc = (al_truthy(xaExternCP(head(escbis), stypes)) ? "ffi" : xaOpRequiredCap(head(escbis)));
    return xaFncapEscbisMask(tail(escbis), stypes, ((rc === null) ? mask : (mask | xaCapOneMask(rc))));
  }
}

/**
 * Explicit-worklist analyzer computing transitive caps, indirection, escaping/worker refs, nested typed-effect
 * args, invoked effect variables, and nested escaping lambdas of an escaping or worker lambda.
 */
export function xaFncapAnalyzeLamWork(work: unknown, funs: unknown, caps: unknown, ind: unknown, effesc: unknown, callist: unknown, escfns: unknown, pmapfns: unknown, pmaplams: unknown, escbis: unknown, hasu: unknown, targs: unknown, evars: unknown, esclams: unknown, effctx: unknown): unknown {
  if ((work === null)) {
    return [caps, ind, effesc, callist, escfns, pmapfns, pmaplams, escbis, hasu, targs, evars, esclams];
  } else {
    const lam = head(work);
    const nbnd = nth(0n, lam);
    const lbody = nth(1n, lam);
    const lst = xaFncapScanLoop(xaPushExprsWith(nbnd, null, lbody), funs, xaFncapStNew(0n), effctx);
    const nwork0 = xaAppendFast(nth(6n, lst), tail(work));
    const nwork = xaFncapTargsLams(nth(11n, lst), nwork0);
    return xaFncapAnalyzeLamWork(nwork, funs, (nth(0n, lst) | caps), (al_truthy(ind) ? ind : nth(3n, lst)), (al_truthy(effesc) ? effesc : nth(4n, lst)), xaFncapUnionCaps(nth(2n, lst), callist), xaFncapUnionCaps(nth(5n, lst), escfns), xaFncapUnionCaps(nth(7n, lst), pmapfns), xaAppendFast(nth(8n, lst), pmaplams), xaFncapUnionCaps(nth(9n, lst), escbis), (hasu | nth(10n, lst)), xaAppendFast(nth(11n, lst), targs), xaFncapUnionCaps(nth(12n, lst), evars), xaAppendFast(nth(6n, lst), esclams), effctx);
  }
}

/**
 * Analyzes all typed-effect call-site arguments (`'lam` entries scanned into `'lamrec` records that keep slot 5, the
 * container-expansion flag `xa-fncap-targs-cont-ee-p` reads), propagating worker-purity targets, indirection, `hasu`,
 * and nested escaping closures/fns/builtins while keeping outer callbacks out of `esclams`.
 */
export function xaFncapAnalyzeTargsLoop(todo: unknown, funs: unknown, effctx: unknown, ind: unknown, effesc: unknown, escfns: unknown, pmapfns: unknown, pmaplams: unknown, escbis: unknown, hasu: unknown, esclams: unknown, acc: unknown): unknown {
  if ((todo === null)) {
    return [ind, pmapfns, pmaplams, hasu, reverse(acc), effesc, escfns, escbis, esclams];
  } else {
    const ta = head(todo);
    const kind = nth(3n, ta);
    if (al_eq(kind, sym("lam"))) {
      const lr = xaFncapAnalyzeLamWork([nth(4n, ta)], funs, 0n, null, null, null, null, null, null, null, 0n, null, null, null, effctx);
      const ntodo = xaAppendFast(nth(9n, lr), tail(todo));
      const nta = [nth(0n, ta), nth(1n, ta), nth(2n, ta), sym("lamrec"), lr, xaNthSafe(5n, ta)];
      return xaFncapAnalyzeTargsLoop(ntodo, funs, effctx, (al_truthy(ind) ? ind : nth(1n, lr)), (al_truthy(effesc) ? effesc : nth(2n, lr)), xaFncapUnionCaps(nth(4n, lr), escfns), xaFncapUnionCaps(nth(5n, lr), pmapfns), xaAppendFast(nth(6n, lr), pmaplams), xaFncapUnionCaps(nth(7n, lr), escbis), (hasu | nth(8n, lr)), xaAppendFast(nth(11n, lr), esclams), cons(nta, acc));
    } else {
      return xaFncapAnalyzeTargsLoop(tail(todo), funs, effctx, ind, effesc, escfns, pmapfns, pmaplams, escbis, hasu, esclams, cons(ta, acc));
    }
  }
}

/**
 * Analyzes a list of captured lambdas individually (including nested typed-effect call args) and aggregates
 * their combined capabilities, dependencies, uniqueness flags, and analyzed typed-effect arguments.
 */
export function xaFncapAnalyzeLams(lams: unknown, funs: unknown, caps: unknown, ind: unknown, callist: unknown, escfns: unknown, pmapfns: unknown, pmaplams: unknown, hasu: unknown, targs: unknown, effctx: unknown, acc: unknown): unknown {
  if ((lams === null)) {
    return [caps, ind, callist, escfns, pmapfns, pmaplams, hasu, reverse(acc), targs];
  } else {
    const r0 = xaFncapAnalyzeLamWork([head(lams)], funs, 0n, null, null, null, null, null, null, null, 0n, null, null, null, effctx);
    const tr = (
      (nth(9n, r0) === null)
        ? [null, null, null, 0n, null, null, null, null, null]
        : xaFncapAnalyzeTargsLoop(nth(9n, r0), funs, effctx, null, null, null, null, null, null, 0n, null, null)
    );
    const atargs = nth(4n, tr);
    const r = [
      nth(0n, r0),
      al_or(nth(1n, r0), () => nth(0n, tr)),
      al_or(nth(2n, r0), () => nth(5n, tr)),
      nth(3n, r0),
      xaFncapUnionCaps(nth(6n, tr), nth(4n, r0)),
      xaFncapUnionCaps(nth(1n, tr), nth(5n, r0)),
      xaAppendFast(nth(2n, tr), nth(6n, r0)),
      xaFncapUnionCaps(nth(7n, tr), nth(7n, r0)),
      (nth(8n, r0) | nth(3n, tr)),
      atargs,
      nth(10n, r0)
    ];
    return xaFncapAnalyzeLams(tail(lams), funs, (nth(0n, r) | caps), (al_truthy(ind) ? ind : nth(1n, r)), xaFncapUnionCaps(nth(3n, r), callist), xaFncapUnionCaps(nth(4n, r), escfns), xaFncapUnionCaps(nth(5n, r), pmapfns), xaAppendFast(nth(6n, r), pmaplams), (hasu | nth(8n, r)), xaAppendFast(atargs, targs), effctx, cons(r, acc));
  }
}

/**
 * Tests whether any callee dependency is an external declaration lacking `.xao2` capability metadata
 * (forcing conservative `ind`).
 */
export function xaFncapHasUnknownExtP(deps: unknown, funs: unknown, globs: unknown): unknown {
  if ((deps === null)) {
    return null;
  } else {
    const d = head(deps);
    const frec = xaSbGetVal(d, funs);
    if (((!(frec === null)) && (nth(3n, frec) === null) && (xaFncapExtLookup(d, globs) === null))) {
      return true;
    } else {
      return xaFncapHasUnknownExtP(tail(deps), funs, globs);
    }
  }
}

/**
 * Transitively analyzes nested parallel-worker lambdas discovered inside outer parallel workers,
 * preserving all nested typed-effect arguments for capability propagation and checking.
 */
export function xaFncapCollectPlamsLoop(todo: unknown, funs: unknown, ind: unknown, pmapfns: unknown, pelams: unknown, hasu: unknown, ptargs: unknown, effctx: unknown): unknown {
  if ((todo === null)) {
    return [ind, pmapfns, pelams, hasu, ptargs];
  } else {
    const pr = xaFncapAnalyzeLams(todo, funs, 0n, null, null, null, null, null, 0n, null, effctx, null);
    return xaFncapCollectPlamsLoop(nth(5n, pr), funs, (al_truthy(ind) ? ind : nth(1n, pr)), xaFncapUnionCaps(nth(4n, pr), pmapfns), xaAppendFast(nth(7n, pr), pelams), (hasu | nth(6n, pr)), xaAppendFast(nth(8n, pr), ptargs), effctx);
  }
}

/**
 * Pushes a function body onto the scan stack, marking every form but the last as outside return position:
 * only the value the function actually returns is published by its declared return type, so a callback
 * escaping into an earlier statement is not covered by the return type's effect variables.
 */
export function xaFncapPushBodyLoop(bnd: unknown, nbnd: unknown, exprs: unknown, acc: unknown): unknown {
  if ((pairp(exprs) === null)) {
    return acc;
  } else if ((pairp(tail(exprs)) === null)) {
    return cons(cons(head(exprs), bnd), acc);
  } else {
    return xaFncapPushBodyLoop(bnd, nbnd, tail(exprs), cons(cons(head(exprs), nbnd), acc));
  }
}

/**
 * Entry point of `xa-fncap-push-body-loop`, skipped entirely when the function publishes no effect
 * variable in its return type (then no escape is ever covered and the marker would only cost work).
 */
export function xaFncapPushBody(bnd: unknown, exprs: unknown, effctx: unknown): unknown {
  if ((xaNthSafe(4n, effctx) === null)) {
    return xaPushExprsWith(bnd, null, exprs);
  } else {
    return xaFncapPushBodyLoop(bnd, xaFncapNoret(bnd, effctx), exprs, null);
  }
}

/** Scans an expression list and all nested escaping/worker/typed-effect lambdas into an 11-slot function capability summary record. */
export function xaFncapScanExprs(exprs: unknown, bnd0: unknown, funs: unknown, globs: unknown, effctx: unknown): unknown {
  const st0 = xaFncapScanLoop(xaFncapPushBody(bnd0, exprs, effctx), funs, xaFncapStNew(0n), effctx);
  if (((nth(6n, st0) === null) && (nth(8n, st0) === null) && (nth(11n, st0) === null))) {
    const prop0 = xaFncapUnionCaps(nth(5n, st0), nth(2n, st0));
    const ownInd = xaFncapIndJoin(nth(3n, st0), (al_truthy(xaFncapHasUnknownExtP(prop0, funs, globs)) ? true : null));
    return [
      nth(0n, st0),
      ownInd,
      prop0,
      nth(4n, st0),
      nth(5n, st0),
      null,
      nth(7n, st0),
      null,
      nth(9n, st0),
      nth(10n, st0),
      null
    ];
  } else {
    const tr = xaFncapAnalyzeTargsLoop(nth(11n, st0), funs, effctx, null, null, null, null, null, null, 0n, null, null);
    const allElamRaw = xaAppendFast(nth(8n, tr), nth(6n, st0));
    const er = xaFncapAnalyzeLams(allElamRaw, funs, 0n, null, null, null, null, null, 0n, null, effctx, null);
    const allPlams = xaAppendFast(nth(2n, tr), xaAppendFast(nth(8n, st0), nth(5n, er)));
    const pr = xaFncapCollectPlamsLoop(allPlams, funs, null, null, null, 0n, null, effctx);
    const allTargs = xaAppendFast(nth(4n, tr), xaAppendFast(nth(8n, er), nth(4n, pr)));
    const allEffesc = al_or(nth(4n, st0), () => nth(5n, tr));
    const allEscfns = xaFncapUnionCaps(nth(6n, tr), nth(5n, st0));
    const allEscbis = xaFncapUnionCaps(nth(7n, tr), nth(9n, st0));
    const prop0 = xaFncapUnionCaps(nth(3n, er), xaFncapUnionCaps(nth(2n, er), xaFncapUnionCaps(allEscfns, nth(2n, st0))));
    const ownInd = xaFncapIndJoin(nth(3n, st0), xaFncapIndJoin(nth(1n, er), xaFncapIndJoin(nth(0n, tr), xaFncapIndJoin(nth(0n, pr), (al_truthy(xaFncapHasUnknownExtP(prop0, funs, globs)) ? true : null)))));
    const caps0 = (xaFncapEscbisMask(nth(7n, tr), nth(0n, effctx), 0n) | (nth(0n, er) | nth(0n, st0)));
    const allPfns = xaFncapUnionCaps(nth(1n, tr), xaFncapUnionCaps(nth(1n, pr), xaFncapUnionCaps(nth(4n, er), nth(7n, st0))));
    const hasu = (nth(10n, st0) | (nth(6n, er) | (nth(3n, tr) | nth(3n, pr))));
    return [
      caps0,
      ownInd,
      prop0,
      allEffesc,
      allEscfns,
      nth(7n, er),
      allPfns,
      nth(2n, pr),
      allEscbis,
      hasu,
      allTargs
    ];
  }
}

/**
 * Collects every effect variable a raw type expression mentions, so an escaping effect-polymorphic value
 * is allowed exactly when the function's declared return type publishes that effect to its caller.
 */
export function xaFncapRawtEvars(stk: unknown, acc: unknown): unknown {
  if ((stk === null)) {
    return acc;
  } else {
    const x = head(stk);
    const rem = tail(stk);
    if (symbolp(x)) {
      const ev = xaEffTokenName(x);
      return xaFncapRawtEvars(rem, (stringp(ev) ? xaFncapAddCap(ev, acc) : acc));
    } else if (pairp(x)) {
      return xaFncapRawtEvars(cons(head(x), cons(tail(x), rem)), acc);
    } else {
      return xaFncapRawtEvars(rem, acc);
    }
  }
}

/** Early-out predicate testing whether a raw type expression tree contains any `!e` effect variable token. */
export function xaFncapRawtHasEvarP(stk: unknown): unknown {
  if ((stk === null)) {
    return null;
  } else {
    const x = head(stk);
    const rem = tail(stk);
    if (symbolp(x)) {
      if (stringp(xaEffTokenName(x))) {
        return true;
      } else {
        return xaFncapRawtHasEvarP(rem);
      }
    } else if (pairp(x)) {
      return xaFncapRawtHasEvarP(cons(head(x), cons(tail(x), rem)));
    } else {
      return xaFncapRawtHasEvarP(rem);
    }
  }
}

/** True when any element of a raw parameter type list is a compound list (only compound types can carry `(fn ... eff)`). */
export function xaFncapRawpsHasPairP(ps: unknown): unknown {
  if ((ps === null)) {
    return null;
  } else if (pairp(head(ps))) {
    return true;
  } else {
    return xaFncapRawpsHasPairP(tail(ps));
  }
}

/** Single pass over `stypes` keys indexing `" ?gfn:"` and `" ?fneffdecl:"` entries and detecting return-effect polymorphism. */
export function xaFncapIndexStypes(ks: unknown, stypes: unknown, gfn: unknown, fneff: unknown, retp: unknown): unknown {
  if ((ks === null)) {
    return [gfn, fneff, retp];
  } else {
    const k = head(ks);
    const n = al_len(k);
    if (((n >= 6n) && al_truthy(stringEqAt(k, 0n, " ?gfn:")))) {
      const fn = al_sub(k, 6n, n);
      const g = stypes.get(k);
      const nretp = ((al_truthy(retp) || (tail(g) === null)) ? retp : xaFncapRawtHasEvarP([tail(g)]));
      return xaFncapIndexStypes(tail(ks), stypes, mapPut(gfn, fn, g), fneff, nretp);
    } else if (((n >= 12n) && al_truthy(stringEqAt(k, 0n, " ?fneffdecl:")))) {
      return xaFncapIndexStypes(tail(ks), stypes, gfn, mapPut(fneff, al_sub(k, 12n, n), stypes.get(k)), retp);
    } else {
      return xaFncapIndexStypes(tail(ks), stypes, gfn, fneff, retp);
    }
  }
}

/** Precomputes effect-annotated parameter lists for every function in `gfn` that declares compound parameter types. */
export function xaFncapBuildEpm(ks: unknown, gfn: unknown, fneff: unknown, acc: unknown): unknown {
  if ((ks === null)) {
    return acc;
  } else {
    const fn = head(ks);
    const rawps = head(gfn.get(fn));
    if (al_truthy(xaFncapRawpsHasPairP(rawps))) {
      const eps = xaFncapEffParamsLoop(rawps, 0n, ((fneff === null) ? null : fneff.get(fn)), null);
      return xaFncapBuildEpm(tail(ks), gfn, fneff, ((eps === null) ? acc : mapPut(acc, fn, eps)));
    } else {
      return xaFncapBuildEpm(tail(ks), gfn, fneff, acc);
    }
  }
}

/** Builds compact lookup tables `#(gfn-idx fneff-idx eff-params-idx has-ret-evars-p upstr)` once per `xa-check-fn-caps-mod`. */
export function xaFncapBuildIdx(stypes: unknown, upstr: unknown): unknown {
  if (((stypes === null) ||
    ((xaSbHasP(" ?has_gen", stypes) === null) && (xaSbHasP(" ?has_fneffdecl", stypes) === null)))) {
    return [null, null, null, null, upstr];
  } else {
    const ir = xaFncapIndexStypes(mapKeys(stypes), stypes, new Map(), new Map(), null);
    const gfn0 = nth(0n, ir);
    const fneff0 = nth(1n, ir);
    const retp = nth(2n, ir);
    const gfn = ((al_len(gfn0) === 0n) ? null : gfn0);
    const fneff = ((al_len(fneff0) === 0n) ? null : fneff0);
    const epm0 = ((gfn === null) ? null : xaFncapBuildEpm(mapKeys(gfn), gfn, fneff, new Map()));
    const epm = (((epm0 === null) || (al_len(epm0) === 0n)) ? null : epm0);
    return [gfn, fneff, epm, retp, upstr];
  }
}

/** Scans one function into `(rec1 . has5-p)`, or `nil` for extern/bodyless declarations, using precomputed `fidx`. */
export function xaFncapInitOne(fn: unknown, fncaps: unknown, funs: unknown, globs: unknown, stypes: unknown, notc: unknown, fidx: unknown): unknown {
  const frec = xaSbGetVal(fn, funs);
  if (((frec === null) || (nth(3n, frec) === null))) {
    return null;
  } else {
    const params = nth(2n, frec);
    const body = nth(3n, frec);
    const gfn = ((fidx === null) ? null : al_at(fidx, 0n));
    const fneff = ((fidx === null) ? null : al_at(fidx, 1n));
    const ghit = ((!(fidx === null)) ? ((gfn === null) ? null : gfn.get(fn)) : ((stypes === null) ? null : xaSbGetVal((" ?gfn:" + fn), stypes)));
    const rawps = ((ghit === null) ? null : head(ghit));
    const bnd0 = xaFncapInitBnd(params, rawps, null);
    const efdecl = ((!(fidx === null)) ? ((fneff === null) ? null : fneff.get(fn)) : (((stypes === null) || (xaSbHasP(" ?has_fneffdecl", stypes) === null)) ? null : xaSbGetVal((" ?fneffdecl:" + fn), stypes)));
    const efset = ((efdecl === null) ? null : xaStrListToAvl(efdecl, null));
    const retefs = (
      ((ghit === null) || (tail(ghit) === null) || ((!(fidx === null)) && (al_at(fidx, 3n) === null)))
        ? null
        : xaFncapRawtEvars([tail(ghit)], null)
    );
    const effctx = [stypes, fn, efset, notc, retefs, ((ghit === null) ? null : tail(ghit)), fidx];
    const rec = xaFncapScanExprs(body, bnd0, funs, globs, effctx);
    const chit = xaSbGet(fn, fncaps);
    const cspec = (((chit === null) || (tail(chit) === null)) ? null : tail(chit));
    const dcaps = ((cspec === null) ? null : head(cspec));
    const rec1 = (
      al_truthy(xaStrInListP("dyn", dcaps))
        ? (() => {
          const c1 = (256n | nth(0n, rec));
          return [
            c1,
            nth(1n, rec),
            nth(2n, rec),
            nth(3n, rec),
            nth(4n, rec),
            nth(5n, rec),
            nth(6n, rec),
            nth(7n, rec),
            nth(8n, rec),
            nth(9n, rec),
            nth(10n, rec)
          ];
        })()
        : rec
    );
    return cons(rec1, al_bool((!(tail(tail(tail(tail(frec)))) === null))));
  }
}

/** True when a scanned function summary may need post-typecheck let/lambda annotation stripping. */
export function xaFncapRecNeedsLaP(rec1: unknown, has5: unknown): unknown {
  return (
    al_truthy(has5)
      ? has5
      : (
        al_bool((!((nth(9n, rec1) & 10n) === 0n))) ||
        (
          al_bool((!(nth(5n, rec1) === null))) ||
          (al_bool((!(nth(7n, rec1) === null))) || al_bool((!(nth(10n, rec1) === null))))
        )
      )
  );
}

/** Sequential capability-summary scanner over `names`, collecting `tbl`, `depnames`, `hasu`, and per-feature function sets. */
export function xaFncapInitInfoSeq(names: unknown, fncaps: unknown, funs: unknown, globs: unknown, stypes: unknown, notc: unknown, fidx: unknown, tbl: unknown, depnames: unknown, hasu: unknown, uqfns: unknown, lafns: unknown, sqfns: unknown): unknown {
  if ((names === null)) {
    return [tbl, reverse(depnames), hasu, uqfns, reverse(lafns), reverse(sqfns)];
  } else {
    const fn = head(names);
    const r = xaFncapInitOne(fn, fncaps, funs, globs, stypes, notc, fidx);
    if ((r === null)) {
      return xaFncapInitInfoSeq(tail(names), fncaps, funs, globs, stypes, notc, fidx, tbl, depnames, hasu, uqfns, lafns, sqfns);
    } else {
      const rec1 = head(r);
      const has5 = tail(r);
      const h = nth(9n, rec1);
      const ndep = (((nth(2n, rec1) === null) && (nth(10n, rec1) === null)) ? depnames : cons(fn, depnames));
      const nuq = (al_truthy(xaFncapRecNeedsUqP(rec1, fidx)) ? mapPut(uqfns, fn, true) : uqfns);
      const nla = (al_truthy(xaFncapRecNeedsLaP(rec1, has5)) ? cons(fn, lafns) : lafns);
      const nsq = (((h & 4n) === 0n) ? sqfns : cons(fn, sqfns));
      return xaFncapInitInfoSeq(tail(names), fncaps, funs, globs, stypes, notc, fidx, xaSbPut(fn, rec1, tbl), ndep, (hasu | h), nuq, nla, nsq);
    }
  }
}

/** Worker loop scanning one slice of function names into IPC-safe `(fn rec1 has5)` or `('deep . fn)` entries. */
export function xaFncapInitChunkLoop(names: unknown, fncaps: unknown, funs: unknown, globs: unknown, stypes: unknown, notc: unknown, fidx: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return reverse(acc);
  } else {
    const fn = head(names);
    const r = xaFncapInitOne(fn, fncaps, funs, globs, stypes, notc, fidx);
    if ((r === null)) {
      return xaFncapInitChunkLoop(tail(names), fncaps, funs, globs, stypes, notc, fidx, acc);
    } else {
      const rec1 = head(r);
      const has5 = tail(r);
      return xaFncapInitChunkLoop(tail(names), fncaps, funs, globs, stypes, notc, fidx, cons((al_truthy(xaAstExceedsDepthP(rec1, 200n)) ? cons(sym("deep"), fn) : [fn, rec1, has5]), acc));
    }
  }
}

/** `pmap-vec` worker entry scanning one slice of functions for `xa-fncap-init-info-par`. */
export function xaFncapInitChunkWorker(task: unknown): unknown {
  return xaFncapInitChunkLoop(al_at(task, 0n), al_at(task, 1n), al_at(task, 2n), al_at(task, 3n), al_at(task, 4n), al_at(task, 5n), al_at(task, 6n), null);
}

/** Builds the vector of chunk tasks for parallel `xa-fncap-init-info-par`. */
export function xaFncapMkInitTasks(chunks: unknown, fncaps: unknown, funs: unknown, globs: unknown, stypes: unknown, notc: unknown, fidx: unknown, acc: unknown): unknown {
  if ((chunks === null)) {
    return xaAirListToVec(reverse(acc));
  } else {
    return xaFncapMkInitTasks(tail(chunks), fncaps, funs, globs, stypes, notc, fidx, cons([head(chunks), fncaps, funs, globs, stypes, notc, fidx], acc));
  }
}

/** Merges one chunk's `(fn rec1 has5)` / `('deep . fn)` records into the capability summary tables in exact order. */
export function xaFncapMergeInitItems(items: unknown, tbl: unknown, depnames: unknown, hasu: unknown, uqfns: unknown, lafns: unknown, sqfns: unknown, fncaps: unknown, funs: unknown, globs: unknown, stypes: unknown, notc: unknown, fidx: unknown): unknown {
  if ((items === null)) {
    return [tbl, depnames, hasu, uqfns, lafns, sqfns];
  } else {
    const it = head(items);
    if (al_eq(head(it), sym("deep"))) {
      const fn = tail(it);
      const r = xaFncapInitOne(fn, fncaps, funs, globs, stypes, notc, fidx);
      const rec1 = head(r);
      const has5 = tail(r);
      const h = nth(9n, rec1);
      const ndep = (((nth(2n, rec1) === null) && (nth(10n, rec1) === null)) ? depnames : cons(fn, depnames));
      const nuq = (al_truthy(xaFncapRecNeedsUqP(rec1, fidx)) ? mapPut(uqfns, fn, true) : uqfns);
      const nla = (al_truthy(xaFncapRecNeedsLaP(rec1, has5)) ? cons(fn, lafns) : lafns);
      const nsq = (((h & 4n) === 0n) ? sqfns : cons(fn, sqfns));
      return xaFncapMergeInitItems(tail(items), xaSbPut(fn, rec1, tbl), ndep, (hasu | h), nuq, nla, nsq, fncaps, funs, globs, stypes, notc, fidx);
    } else {
      const fn = nth(0n, it);
      const rec1 = nth(1n, it);
      const has5 = nth(2n, it);
      const h = nth(9n, rec1);
      const ndep = (((nth(2n, rec1) === null) && (nth(10n, rec1) === null)) ? depnames : cons(fn, depnames));
      const nuq = (al_truthy(xaFncapRecNeedsUqP(rec1, fidx)) ? mapPut(uqfns, fn, true) : uqfns);
      const nla = (al_truthy(xaFncapRecNeedsLaP(rec1, has5)) ? cons(fn, lafns) : lafns);
      const nsq = (((h & 4n) === 0n) ? sqfns : cons(fn, sqfns));
      return xaFncapMergeInitItems(tail(items), xaSbPut(fn, rec1, tbl), ndep, (hasu | h), nuq, nla, nsq, fncaps, funs, globs, stypes, notc, fidx);
    }
  }
}

/** Merges all parallel chunk vectors from `xa-fncap-init-info-par` in exact chunk order. */
export function xaFncapMergeInitVec(resVec: unknown, idx: unknown, n: unknown, tbl: unknown, depnames: unknown, hasu: unknown, uqfns: unknown, lafns: unknown, sqfns: unknown, fncaps: unknown, funs: unknown, globs: unknown, stypes: unknown, notc: unknown, fidx: unknown): unknown {
  if ((idx >= n)) {
    return [tbl, reverse(depnames), hasu, uqfns, reverse(lafns), reverse(sqfns)];
  } else {
    const m = xaFncapMergeInitItems(al_at(resVec, idx), tbl, depnames, hasu, uqfns, lafns, sqfns, fncaps, funs, globs, stypes, notc, fidx);
    return xaFncapMergeInitVec(resVec, al_wrap((idx + 1n)), n, nth(0n, m), nth(1n, m), nth(2n, m), nth(3n, m), nth(4n, m), nth(5n, m), fncaps, funs, globs, stypes, notc, fidx);
  }
}

/**
 * Scans all module functions to build initial capability records using precomputed `fidx`, parallelizing via
 * `pmap-vec` only for large non-sandbox modules (>=1024 defs) so small/medium compiles stay single-threaded with no extra GC.
 */
export function xaFncapInitInfoPar(names: unknown, fncaps: unknown, funs: unknown, globs: unknown, stypes: unknown, notc: unknown, fidx: unknown, sb: unknown): unknown {
  const n = xaListLen(names);
  if (((sb === null) && (n >= 1024n))) {
    const nw = 8n;
    const chunks = xaO2SplitNamesLoop(names, nw, al_wrap(al_div(n, nw)), al_mod(n, nw), null);
    const tasks = xaFncapMkInitTasks(chunks, fncaps, funs, globs, stypes, notc, fidx, null);
    const rv = pmapVec(xaFncapInitChunkWorker, tasks);
    return xaFncapMergeInitVec(rv, 0n, al_len(rv), new Map(), null, 0n, new Map(), null, null, fncaps, funs, globs, stypes, notc, fidx);
  } else {
    return xaFncapInitInfoSeq(names, fncaps, funs, globs, stypes, notc, fidx, new Map(), null, 0n, new Map(), null, null);
  }
}

/**
 * Scans all module functions to build initial capability records (adding bit 256 for `!dyn`, seeding effect-annotated
 * params in `bnd0`) and tracks uniqueness/typed-binder usage.
 */
export function xaFncapInitInfo(names: unknown, fncaps: unknown, funs: unknown, globs: unknown, stypes: unknown, tbl: unknown, depnames: unknown, hasu: unknown, notc: unknown): unknown {
  const fidx = xaFncapBuildIdx(stypes, null);
  const r = xaFncapInitInfoSeq(names, fncaps, funs, globs, stypes, notc, fidx, ((tbl === null) ? new Map() : tbl), depnames, hasu, new Map(), null, null);
  return [nth(0n, r), nth(1n, r), nth(2n, r)];
}

/** Bitwise-ORs inferred capability masks from all direct and external `.xao2` dependencies into `mask`. */
export function xaFncapMergeDeps(deps: unknown, info: unknown, globs: unknown, mask: unknown): unknown {
  if ((deps === null)) {
    return mask;
  } else {
    const d = head(deps);
    const irec = xaSbGetVal(d, info);
    if ((!(irec === null))) {
      return xaFncapMergeDeps(tail(deps), info, globs, (nth(0n, irec) | mask));
    } else {
      const xhit = xaFncapExtLookup(d, globs);
      if ((xhit === null)) {
        return xaFncapMergeDeps(tail(deps), info, globs, mask);
      } else {
        return xaFncapMergeDeps(tail(deps), info, globs, (tail(xhit) | mask));
      }
    }
  }
}

/** Explicit-worklist helper computing the transitive capability bitmask of analyzed typed-effect arguments. */
export function xaFncapTargMaskWork(stk: unknown, info: unknown, globs: unknown, stypes: unknown, acc: unknown): unknown {
  if ((stk === null)) {
    return acc;
  } else {
    const ta = head(stk);
    const rem = tail(stk);
    const kind = nth(3n, ta);
    const aval = nth(4n, ta);
    if (al_eq(kind, sym("fn"))) {
      return xaFncapTargMaskWork(rem, info, globs, stypes, (acc | xaFncapFnMask(aval, info, globs)));
    } else if (al_eq(kind, sym("bi"))) {
      return xaFncapTargMaskWork(rem, info, globs, stypes, (acc | tail(aval)));
    } else if (al_eq(kind, sym("peff"))) {
      return xaFncapTargMaskWork(rem, info, globs, stypes, (acc | nth(1n, aval)));
    } else if (al_eq(kind, sym("lamrec"))) {
      const m1 = xaFncapMergeDeps(nth(3n, aval), info, globs, nth(0n, aval));
      const m2 = xaFncapMergeDeps(nth(4n, aval), info, globs, m1);
      const nrem = xaAppendFast(nth(9n, aval), rem);
      return xaFncapTargMaskWork(nrem, info, globs, stypes, (acc | m2));
    } else {
      return xaFncapTargMaskWork(rem, info, globs, stypes, acc);
    }
  }
}

/**
 * Explicit-worklist predicate testing whether any typed-effect arg (including those nested in analyzed lambda
 * arguments) passes an unchecked dynamic value (`'dyn`).
 */
export function xaFncapTargsHasDynP(stk: unknown): unknown {
  if ((stk === null)) {
    return null;
  } else {
    const ta = head(stk);
    const kind = nth(3n, ta);
    if (al_eq(kind, sym("dyn"))) {
      return true;
    } else if (al_eq(kind, sym("lamrec"))) {
      return xaFncapTargsHasDynP(xaAppendFast(nth(9n, nth(4n, ta)), tail(stk)));
    } else {
      return xaFncapTargsHasDynP(tail(stk));
    }
  }
}

/** Explicit-worklist predicate testing whether any typed-effect arg invokes a polymorphic effect var, effect-poly fn, or dynamic call (`ind`). */
export function xaFncapTargsHasPolyOrIndP(stk: unknown, funs: unknown, info: unknown, globs: unknown, stypes: unknown): unknown {
  if ((stk === null)) {
    return null;
  } else {
    const ta = head(stk);
    const rem = tail(stk);
    const kind = nth(3n, ta);
    const aval = nth(4n, ta);
    if (al_eq(kind, sym("dyn"))) {
      return true;
    } else if ((al_eq(kind, sym("peff")) && (!(nth(2n, aval) === null)))) {
      return true;
    } else if (al_eq(kind, sym("fn"))) {
      const irec = xaSbGetVal(aval, info);
      if ((((!(stypes === null)) && (!(xaSbGetVal((" ?fneffdecl:" + aval), stypes) === null))) ||
        al_truthy(xaFncapUnknownExtP(aval, funs, info, globs)) ||
        ((!(irec === null)) && al_truthy(nth(1n, irec))))) {
        return true;
      } else {
        return xaFncapTargsHasPolyOrIndP(rem, funs, info, globs, stypes);
      }
    } else if (al_eq(kind, sym("lamrec"))) {
      if ((al_truthy(nth(1n, aval)) || (!(nth(10n, aval) === null)))) {
        return true;
      } else {
        return xaFncapTargsHasPolyOrIndP(xaAppendFast(nth(9n, aval), rem), funs, info, globs, stypes);
      }
    } else {
      return xaFncapTargsHasPolyOrIndP(rem, funs, info, globs, stypes);
    }
  }
}

/** Propagates polymorphic call-site argument capability masks into the caller's bitmask when `callee` declares `!e` or `!dyn`. */
export function xaFncapMergeTargs(targs: unknown, fncaps: unknown, info: unknown, globs: unknown, stypes: unknown, mask: unknown): unknown {
  if ((targs === null)) {
    return mask;
  } else {
    const ta = head(targs);
    const callee = nth(0n, ta);
    const eevars = nth(2n, ta);
    const cdecl = (
      ((eevars === null) || (stypes === null))
        ? null
        : xaSbGetVal((" ?fneffdecl:" + callee), stypes)
    );
    const prop = al_or(
      xaFncapAnyInListP(eevars, cdecl),
      () => ((!(eevars === null)) ? xaFncapFnHasdynP(callee, fncaps, info, globs) : null)
    );
    if (al_truthy(prop)) {
      const am = xaFncapTargMaskWork([ta], info, globs, stypes, 0n);
      return xaFncapMergeTargs(tail(targs), fncaps, info, globs, stypes, (mask | am));
    } else {
      return xaFncapMergeTargs(tail(targs), fncaps, info, globs, stypes, mask);
    }
  }
}

/** Enforces monomorphic and polymorphic capability bounds on all typed-effect call-site arguments in `targs`. */
export function xaFncapCheckTargsLoop(fn: unknown, effdeclSet: unknown, targs: unknown, funs: unknown, fncaps: unknown, info: unknown, globs: unknown, stypes: unknown): unknown {
  if ((targs === null)) {
    return true;
  } else {
    const ta = head(targs);
    const callee = nth(0n, ta);
    const emask = nth(1n, ta);
    const eevars = nth(2n, ta);
    const kind = nth(3n, ta);
    const aval = nth(4n, ta);
    const amask = xaFncapTargMaskWork([ta], info, globs, stypes, 0n);
    if ((eevars === null)) {
      if ((!(al_equal((amask & emask), amask)))) {
        throw new Error(("Capability error in " + (fn + (": argument to " + (callee + (" has effect " + (xaFncapFmtMask(amask) + (" exceeding expected " + xaFncapFmtMask(emask)))))))));
      } else if (al_truthy(xaFncapTargsHasPolyOrIndP([ta], funs, info, globs, stypes))) {
        throw new Error(("Capability error in " + (fn + (": polymorphic or dynamic effect argument to " + (callee + (" exceeds expected " + xaFncapFmtMask(emask)))))));
      } else {
        return xaFncapCheckTargsLoop(fn, effdeclSet, tail(targs), funs, fncaps, info, globs, stypes);
      }
    } else {
      const cdecl = ((stypes === null) ? null : xaSbGetVal((" ?fneffdecl:" + callee), stypes));
      const prop = al_or(xaFncapAnyInListP(eevars, cdecl), () => xaFncapFnHasdynP(callee, fncaps, info, globs));
      const _evok = ((al_eq(kind, sym("peff")) && al_truthy(prop)) ? xaFncapChkEvarsDecl(nth(2n, aval), effdeclSet, fn, ("call to " + callee)) : ((al_eq(kind, sym("lamrec")) && al_truthy(prop) && (!(nth(10n, aval) === null))) ? xaFncapChkEvarsDecl(nth(10n, aval), effdeclSet, fn, ("call to " + callee)) : true));
      return xaFncapCheckTargsLoop(fn, effdeclSet, tail(targs), funs, fncaps, info, globs, stypes);
    }
  }
}

/** Tests whether any typed-effect call-site argument passes an effectful callable into a `!dyn` callee (escaping effects). */
export function xaFncapTargsDynEeP(targs: unknown, funs: unknown, fncaps: unknown, info: unknown, globs: unknown, stypes: unknown): unknown {
  if ((targs === null)) {
    return null;
  } else {
    const ta = head(targs);
    const callee = nth(0n, ta);
    const eevars = nth(2n, ta);
    if (((!(eevars === null)) &&
      al_truthy(xaFncapFnHasdynP(callee, fncaps, info, globs)) &&
      ((!(al_equal(xaFncapTargMaskWork([ta], info, globs, stypes, 0n), 0n))) ||
        al_truthy(xaFncapTargsHasPolyOrUnkP([ta], funs, info, globs))))) {
      return true;
    } else {
      return xaFncapTargsDynEeP(tail(targs), funs, fncaps, info, globs, stypes);
    }
  }
}

/**
 * Tests whether any typed-effect call-site argument admitted an EFFECTFUL (or effect-unknown) callable where it
 * becomes a first-class value the callee hands back: a container expanded at an effect-checked parameter, or a
 * parameter whose effect variable the callee publishes in its declared return type, so the callable may come
 * back out through the return value (a generated constructor such as `make-Router` or `HBox` always does, and
 * so does `(def (wrap !e) ((f (fn (i64) i64 !e))) -> (fn (i64) i64 !e) !e f)`). Either way the closure can reach
 * an `any`-typed or otherwise untyped slot, where an unaccounted dynamic call invokes it with no effect charged.
 * Marking the module `has-ee` forces every such unaccounted dynamic call to declare `!dyn` (and every parallel
 * worker to stay free of dynamic calls), while an effect-tracked one stays legal. `encl` names the function whose
 * arguments `targs` are (nil at top level): a merely polymorphic argument it re-publishes is left to its callers.
 */
export function xaFncapTargsContEeP(targs: unknown, encl: unknown, funs: unknown, info: unknown, globs: unknown, stypes: unknown): unknown {
  if ((targs === null)) {
    return null;
  } else {
    const ta = head(targs);
    const cont = al_bool((!(xaNthSafe(5n, ta) === null)));
    if (((al_truthy(cont) || al_truthy(xaFncapRetPubsEvarsP(nth(0n, ta), nth(2n, ta), stypes))) &&
      ((!(al_equal(xaFncapTargMaskWork([ta], info, globs, stypes, 0n), 0n))) ||
        (al_truthy(xaFncapTargsHasPolyOrUnkP([ta], funs, info, globs)) &&
          (al_truthy(cont) || (xaFncapTargRepubP(ta, encl, funs, info, globs, stypes) === null)))))) {
      return true;
    } else {
      return xaFncapTargsContEeP(tail(targs), encl, funs, info, globs, stypes);
    }
  }
}

/**
 * True when a polymorphic typed-effect argument `ta` carries only effect variables (a parameter's own `!e`, or
 * those a lambda calls through) that the enclosing function `encl` publishes in its declared return type, as
 * `(acr-child-spec id start)` does passing `start` on to `make-ChildSpec`. The callable then leaves `encl` only
 * with a value whose type names those variables, so every caller instantiating them with an effectful callable
 * is itself marked by `xa-fncap-targs-cont-ee-p`, the same rule that lets `encl` return such a value at all.
 */
export function xaFncapTargRepubP(ta: unknown, encl: unknown, funs: unknown, info: unknown, globs: unknown, stypes: unknown): unknown {
  const kind = nth(3n, ta);
  const aval = nth(4n, ta);
  const evs = (al_eq(kind, sym("peff")) ? nth(2n, aval) : ((al_eq(kind, sym("lamrec")) &&
    (xaFncapTargsHasPolyOrUnkP(nth(9n, aval), funs, info, globs) === null)) ? nth(10n, aval) : null));
  const ghit = (((encl === null) || (stypes === null)) ? null : xaSbGetVal((" ?gfn:" + encl), stypes));
  return (
    al_bool((!(evs === null))) &&
    (
      al_bool((!(ghit === null))) &&
      al_bool((xaGtypEvarsMinus(evs, xaFncapRawtEvars([tail(ghit)], null), null) === null))
    )
  );
}

/**
 * True when `callee`'s declared return type mentions one of the effect variables `evs` that a typed-effect
 * parameter of it carries, so a callable passed at that parameter may be returned or built into the result.
 */
export function xaFncapRetPubsEvarsP(callee: unknown, evs: unknown, stypes: unknown): unknown {
  if (((evs === null) || (stypes === null))) {
    return null;
  } else {
    const ghit = xaSbGetVal((" ?gfn:" + callee), stypes);
    return ((!(ghit === null)) ? xaFncapAnyInListP(evs, xaFncapRawtEvars([tail(ghit)], null)) : null);
  }
}

/** Module-wide `xa-fncap-targs-cont-ee-p` sweep across every analyzed function record. */
export function xaFncapAnyContEeP(names: unknown, funs: unknown, info: unknown, globs: unknown, stypes: unknown): unknown {
  if ((names === null)) {
    return null;
  } else {
    const rec = xaSbGetVal(head(names), info);
    if (((!(rec === null)) &&
      al_truthy(xaFncapTargsContEeP(nth(10n, rec), head(names), funs, info, globs, stypes)))) {
      return true;
    } else {
      return xaFncapAnyContEeP(tail(names), funs, info, globs, stypes);
    }
  }
}

/** Runs one inter-procedural capability propagation sweep across functions with dependencies or polymorphic effect calls. */
export function xaFncapFpStep(names: unknown, fncaps: unknown, info: unknown, globs: unknown, stypes: unknown, changed: unknown): unknown {
  if ((names === null)) {
    return cons(changed, info);
  } else {
    const fn = head(names);
    const rec = xaSbGetVal(fn, info);
    if ((rec === null)) {
      return xaFncapFpStep(tail(names), fncaps, info, globs, stypes, changed);
    } else {
      const ocaps = nth(0n, rec);
      const ncaps0 = xaFncapMergeDeps(nth(2n, rec), info, globs, ocaps);
      const ncaps = xaFncapMergeTargs(nth(10n, rec), fncaps, info, globs, stypes, ncaps0);
      if ((!(al_equal(ncaps, ocaps)))) {
        const nrec = [
          ncaps,
          nth(1n, rec),
          nth(2n, rec),
          nth(3n, rec),
          nth(4n, rec),
          nth(5n, rec),
          nth(6n, rec),
          nth(7n, rec),
          nth(8n, rec),
          nth(9n, rec),
          nth(10n, rec)
        ];
        return xaFncapFpStep(tail(names), fncaps, xaSbPut(fn, nrec, info), globs, stypes, true);
      } else {
        return xaFncapFpStep(tail(names), fncaps, info, globs, stypes, changed);
      }
    }
  }
}

/** Iterates `xa-fncap-fp-step` to a least fixpoint computing transitive capability masks across the call graph. */
export function xaFncapFpLoop(names: unknown, fncaps: unknown, info: unknown, globs: unknown, stypes: unknown): unknown {
  if ((names === null)) {
    return info;
  } else {
    const st = xaFncapFpStep(names, fncaps, info, globs, stypes, null);
    if (al_truthy(head(st))) {
      return xaFncapFpLoop(names, fncaps, tail(st), globs, stypes);
    } else {
      return tail(st);
    }
  }
}

/** Verifies every capability declared on a function (other than `!dyn`) is permitted by the module's `--caps` allowlist. */
export function xaFncapChkDeclAllowed(fn: unknown, dcaps: unknown, allowed: unknown): unknown {
  if ((dcaps === null)) {
    return true;
  } else {
    const dc = head(dcaps);
    if ((al_equal(dc, "dyn") || al_truthy(xaCapAllowedP(dc, allowed)))) {
      return xaFncapChkDeclAllowed(fn, tail(dcaps), allowed);
    } else {
      throw new Error(("Capability error in " + (fn + (": declared !" + (dc + " not allowed by module --caps")))));
    }
  }
}

/** Verifies every transitively required capability is declared on the function (enforcing pure-by-default semantics). */
export function xaFncapChkInfCaps(fn: unknown, icaps: unknown, deffcaps: unknown, hasdecl: unknown, rawstr: unknown): unknown {
  if ((icaps === null)) {
    return true;
  } else {
    const ic = head(icaps);
    if (al_truthy(xaCapAllowedP(ic, deffcaps))) {
      return xaFncapChkInfCaps(fn, tail(icaps), deffcaps, hasdecl, rawstr);
    } else if (al_truthy(hasdecl)) {
      throw new Error(("Capability error in " + (fn + (": requires !" + (ic + (" not in " + rawstr))))));
    } else {
      throw new Error(("Capability error in " + (fn + (": requires !" + (ic + (" (functions are pure by default; annotate !" + (ic + " if intended)")))))));
    }
  }
}

/** Looks up a function's transitive capability bitmask from local `info` or external `.xao2` `globs`. */
export function xaFncapFnMask(nm: unknown, info: unknown, globs: unknown): unknown {
  const irec = xaSbGetVal(nm, info);
  if ((!(irec === null))) {
    return nth(0n, irec);
  } else {
    const xhit = xaFncapExtLookup(nm, globs);
    if ((xhit === null)) {
      return 0n;
    } else {
      return tail(xhit);
    }
  }
}

/**
 * Checks whether a function is an external declaration with no `.xao2` capability summary (treated as
 * potentially effectful).
 */
export function xaFncapUnknownExtP(nm: unknown, funs: unknown, info: unknown, globs: unknown): unknown {
  return (
    (xaSbHasP(nm, info) === null)
      ? (
        (xaFncapExtLookup(nm, globs) === null)
          ? (() => {
            const frec = xaSbGetVal(nm, funs);
            return (al_bool((!(frec === null))) && al_bool((nth(3n, frec) === null)));
          })()
          : null
      )
      : null
  );
}

/** Tests whether a local or external function carries the `!dyn` dynamic-effect permission. */
export function xaFncapFnHasdynP(nm: unknown, fncaps: unknown, info: unknown, globs: unknown): unknown {
  const irec = xaSbGetVal(nm, info);
  if ((!(irec === null))) {
    if ((!(al_equal((nth(0n, irec) & 256n), 0n)))) {
      return true;
    } else {
      const chit = xaSbGet(nm, fncaps);
      if (((chit === null) || (tail(chit) === null))) {
        return null;
      } else {
        return head(xaFncapSplitDyn(head(tail(chit)), null, null));
      }
    }
  } else {
    const xhit = xaFncapExtLookup(nm, globs);
    if ((xhit === null)) {
      return null;
    } else {
      return al_bool((!(al_equal((tail(xhit) & 256n), 0n))));
    }
  }
}

/**
 * Enforces that every user function passed as a parallel worker
 * (`pmap`/`pmap-vec`/`pfold`/`par-let`/`future`) is strictly pure.
 */
export function xaFncapCheckPmapfns(fn: unknown, pmapfns: unknown, funs: unknown, info: unknown, globs: unknown): unknown {
  if ((pmapfns === null)) {
    return true;
  } else {
    const pfn = head(pmapfns);
    if (((!(al_equal(xaFncapFnMask(pfn, info, globs), 0n))) ||
      al_truthy(xaFncapUnknownExtP(pfn, funs, info, globs)))) {
      throw new Error(("Capability error in " + (fn + (": pmap target " + (pfn + " must be pure")))));
    } else {
      return xaFncapCheckPmapfns(fn, tail(pmapfns), funs, info, globs);
    }
  }
}

/** Tests whether any dependency of a lambda is effectful, unknown-extern, or (when `chk-dyn`) carries `!dyn`. */
export function xaFncapAnyDepEffP(deps: unknown, funs: unknown, info: unknown, globs: unknown, chkDyn: unknown, fncaps: unknown): unknown {
  if ((deps === null)) {
    return null;
  } else {
    const d = head(deps);
    if (((!(al_equal(xaFncapFnMask(d, info, globs), 0n))) ||
      al_truthy(xaFncapUnknownExtP(d, funs, info, globs)) ||
      (al_truthy(chkDyn) && al_truthy(xaFncapFnHasdynP(d, fncaps, info, globs))))) {
      return true;
    } else {
      return xaFncapAnyDepEffP(tail(deps), funs, info, globs, chkDyn, fncaps);
    }
  }
}

/**
 * Explicit-worklist predicate testing whether any typed-effect arg inside an escaping or worker lambda
 * invokes a polymorphic effect var or passes an unknown external function (excluding plain `'dyn` indirection,
 * which already sets `ind` and is enforced by pass 2 and `xa-fncap-check-pmap-ind`).
 */
export function xaFncapTargsHasPolyOrUnkP(stk: unknown, funs: unknown, info: unknown, globs: unknown): unknown {
  if ((stk === null)) {
    return null;
  } else {
    const ta = head(stk);
    const rem = tail(stk);
    const kind = nth(3n, ta);
    const aval = nth(4n, ta);
    if ((al_eq(kind, sym("peff")) && (!(nth(2n, aval) === null)))) {
      return true;
    } else if ((al_eq(kind, sym("fn")) && al_truthy(xaFncapUnknownExtP(aval, funs, info, globs)))) {
      return true;
    } else if (al_eq(kind, sym("lamrec"))) {
      if ((!(nth(10n, aval) === null))) {
        return true;
      } else {
        return xaFncapTargsHasPolyOrUnkP(xaAppendFast(nth(9n, aval), rem), funs, info, globs);
      }
    } else {
      return xaFncapTargsHasPolyOrUnkP(rem, funs, info, globs);
    }
  }
}

/**
 * Decides whether a lambda record can perform or escape any side effect (directly or via callees,
 * polymorphic effect vars, nested typed-effect calls, or nested escapes).
 */
export function xaFncapLamEffP(lam: unknown, funs: unknown, info: unknown, globs: unknown, fncaps: unknown, stypes: unknown): unknown {
  return (
    (!(al_equal(nth(0n, lam), 0n)))
      ? true
      : al_or(
        nth(2n, lam),
        () => (
          (!(nth(7n, lam) === null))
            ? true
            : (
              (!(xaNthSafe(10n, lam) === null))
                ? true
                : (
                  (!(al_equal(xaFncapTargMaskWork(nth(9n, lam), info, globs, stypes, 0n), 0n)))
                    ? true
                    : al_or(
                      xaFncapTargsHasPolyOrUnkP(nth(9n, lam), funs, info, globs),
                      () => al_or(
                        xaFncapAnyDepEffP(nth(3n, lam), funs, info, globs, true, fncaps),
                        () => al_or(
                          xaFncapAnyDepEffP(nth(4n, lam), funs, info, globs, true, fncaps),
                          () => xaFncapAnyDepEffP(nth(5n, lam), funs, info, globs, true, fncaps)
                        )
                      )
                    )
                )
            )
        )
      )
  );
}

/** Enforces that every inline parallel-worker lambda is strictly pure. */
export function xaFncapCheckPelams(fn: unknown, pelams: unknown, funs: unknown, info: unknown, globs: unknown, fncaps: unknown, stypes: unknown): unknown {
  if ((pelams === null)) {
    return true;
  } else if (al_truthy(xaFncapLamEffP(head(pelams), funs, info, globs, fncaps, stypes))) {
    throw new Error(("Capability error in " + (fn + ": pmap worker function must be pure")));
  } else {
    return xaFncapCheckPelams(fn, tail(pelams), funs, info, globs, fncaps, stypes);
  }
}

/**
 * Describes an escaping first-class value in the `!dyn` diagnostic: an effect-carrying parameter or
 * binding recorded by `xa-fncap-st-escpv` reads as one (a struct field carrying both `!e` and a concrete
 * effect is not a builtin), every other entry is an effectful builtin.
 */
export function xaFncapEscWhat(nm: unknown): unknown {
  if (((al_len(nm) > 5n) && al_equal(al_sub(nm, 0n, 5n), " ?pv "))) {
    return ("effect-carrying value " + al_sub(nm, 5n, al_len(nm)));
  } else {
    return ("effectful builtin " + nm);
  }
}

/**
 * Enforces that effectful builtins cannot escape as first-class values from non-`!dyn` functions and tracks
 * module-wide `has-ee`.
 */
export function xaFncapCheckEscbis(fn: unknown, hasdyn: unknown, istop: unknown, escbis: unknown, hasEe: unknown): unknown {
  if ((escbis === null)) {
    return hasEe;
  } else if (((istop === null) && (hasdyn === null))) {
    throw new Error(("Capability error in " + (fn + (": " + (xaFncapEscWhat(head(escbis)) + " cannot escape as first-class value without !dyn")))));
  } else {
    return true;
  }
}

/**
 * Enforces that effectful user functions cannot escape as first-class values from non-`!dyn` functions and
 * updates `has-ee`.
 */
export function xaFncapCheckEscfns(fn: unknown, hasdyn: unknown, istop: unknown, escfns: unknown, funs: unknown, info: unknown, globs: unknown, hasEe: unknown): unknown {
  if ((escfns === null)) {
    return hasEe;
  } else {
    const efn = head(escfns);
    if (((!(al_equal(xaFncapFnMask(efn, info, globs), 0n))) ||
      al_truthy(xaFncapUnknownExtP(efn, funs, info, globs)))) {
      if (((istop === null) && (hasdyn === null))) {
        throw new Error(("Capability error in " + (fn + (": effectful function " + (efn + " cannot escape as first-class value without !dyn")))));
      } else {
        return xaFncapCheckEscfns(fn, hasdyn, istop, tail(escfns), funs, info, globs, true);
      }
    } else {
      return xaFncapCheckEscfns(fn, hasdyn, istop, tail(escfns), funs, info, globs, hasEe);
    }
  }
}

/** Enforces that effectful closures cannot escape as first-class values from non-`!dyn` functions and updates `has-ee`. */
export function xaFncapCheckElams(fn: unknown, hasdyn: unknown, istop: unknown, elams: unknown, funs: unknown, info: unknown, globs: unknown, fncaps: unknown, stypes: unknown, hasEe: unknown): unknown {
  if ((elams === null)) {
    return hasEe;
  } else if (al_truthy(xaFncapLamEffP(head(elams), funs, info, globs, fncaps, stypes))) {
    if (((istop === null) && (hasdyn === null))) {
      throw new Error(("Capability error in " + (fn + ": effectful closure cannot escape as first-class value without !dyn")));
    } else {
      return xaFncapCheckElams(fn, hasdyn, istop, tail(elams), funs, info, globs, fncaps, stypes, true);
    }
  } else {
    return xaFncapCheckElams(fn, hasdyn, istop, tail(elams), funs, info, globs, fncaps, stypes, hasEe);
  }
}

/**
 * Checks whether any external `.xao2` dependency carries `!dyn` (bit 256), propagating `has-ee` across
 * compilation units.
 */
export function xaFncapDepsExtDyneffP(deps: unknown, info: unknown, globs: unknown): unknown {
  if ((deps === null)) {
    return null;
  } else {
    const d = head(deps);
    if ((xaSbHasP(d, info) === null)) {
      const xhit = xaFncapExtLookup(d, globs);
      if (((!(xhit === null)) && numberp(tail(xhit)) && (!(al_equal((tail(xhit) & 256n), 0n))))) {
        return true;
      } else {
        return xaFncapDepsExtDyneffP(tail(deps), info, globs);
      }
    } else {
      return xaFncapDepsExtDyneffP(tail(deps), info, globs);
    }
  }
}

/**
 * Pass 1 of capability enforcement: checks declared caps, typed-effect call-site bounds, parallel-worker purity,
 * effectful escapes, and records ` ?xf <fn>` masks.
 */
export function xaFncapPass1Loop(names: unknown, fncaps: unknown, funs: unknown, info: unknown, globs: unknown, stypes: unknown, checkModP: unknown, allowedMod: unknown, hasModcaps: unknown, hasEe: unknown): unknown {
  if ((names === null)) {
    return cons(hasEe, globs);
  } else {
    const fn = head(names);
    const rec = xaSbGetVal(fn, info);
    if ((rec === null)) {
      return xaFncapPass1Loop(tail(names), fncaps, funs, info, globs, stypes, checkModP, allowedMod, hasModcaps, hasEe);
    } else {
      const chit = xaSbGet(fn, fncaps);
      const cspec = (((chit === null) || (tail(chit) === null)) ? null : tail(chit));
      const hasdecl = al_bool((!(cspec === null)));
      const dcaps = (al_truthy(hasdecl) ? head(cspec) : null);
      const rawstr = (al_truthy(hasdecl) ? tail(cspec) : "");
      const hasdyn = xaStrInListP("dyn", dcaps);
      const efdecl = (
        ((stypes === null) || (xaSbHasP(" ?has_fneffdecl", stypes) === null))
          ? null
          : xaSbGetVal((" ?fneffdecl:" + fn), stypes)
      );
      const efset = ((efdecl === null) ? null : xaStrListToAvl(efdecl, null));
      const _mck = (
        (al_truthy(checkModP) && al_truthy(hasModcaps))
          ? xaFncapChkDeclAllowed(fn, dcaps, allowedMod)
          : true
      );
      const _tck = xaFncapCheckTargsLoop(fn, efset, nth(10n, rec), funs, fncaps, info, globs, stypes);
      const _pfk = xaFncapCheckPmapfns(fn, nth(6n, rec), funs, info, globs);
      const _plk = xaFncapCheckPelams(fn, nth(7n, rec), funs, info, globs, fncaps, stypes);
      const ee1 = xaFncapCheckEscbis(fn, hasdyn, null, nth(8n, rec), hasEe);
      const ee2 = xaFncapCheckEscfns(fn, hasdyn, null, nth(4n, rec), funs, info, globs, ee1);
      const ee3 = xaFncapCheckElams(fn, hasdyn, null, nth(5n, rec), funs, info, globs, fncaps, stypes, ee2);
      const imask = nth(0n, rec);
      const _cck = (
        al_equal(imask, 0n)
          ? true
          : xaFncapChkInfCaps(fn, xaMaskToCaps(imask), dcaps, hasdecl, rawstr)
      );
      const ee4 = (
        al_truthy(ee3)
          ? ee3
          : al_or(
            xaFncapTargsDynEeP(nth(10n, rec), funs, fncaps, info, globs, stypes),
            () => xaFncapDepsExtDyneffP(nth(2n, rec), info, globs)
          )
      );
      const dmask = xaCapsToMask(dcaps);
      const globs1 = xaSbPut(
        (" ?xd " + stringDowncase(fn)),
        dmask,
        xaSbPut((" ?xf " + stringDowncase(fn)), imask, globs)
      );
      return xaFncapPass1Loop(tail(names), fncaps, funs, info, globs1, stypes, checkModP, allowedMod, hasModcaps, ee4);
    }
  }
}

/**
 * Checks whether any parallel-worker lambda performs an indirect/dynamic closure call, directly or through a callee
 * it calls (`xa-fncap-deps-poly-or-ind-p`).
 */
export function xaFncapPelamsIndP(pelams: unknown, info: unknown, stypes: unknown): unknown {
  if ((pelams === null)) {
    return null;
  } else if (al_truthy(nth(1n, head(pelams)))) {
    return true;
  } else if (al_truthy(xaFncapDepsPolyOrIndP(nth(3n, head(pelams)), info, stypes))) {
    return true;
  } else {
    return xaFncapPelamsIndP(tail(pelams), info, stypes);
  }
}

/**
 * True when one of the direct callees `deps` of a parallel worker is effect-polymorphic (` ?fneffdecl:`), so its
 * effect at the call depends on arguments this pass cannot see (`(dispatch r x)` on an `(Router !io)`), or makes an
 * effect-tracked dynamic call of its own (`ind` = `'tracked`), whose callback the type checker charges only to that
 * callee's caller. Once effectful closures escape, either can run one inside the worker, which must stay pure. A
 * callee with an untracked dynamic call is left to pass 2, which requires `!dyn` of it (and so purity checks reject it).
 */
export function xaFncapDepsPolyOrIndP(deps: unknown, info: unknown, stypes: unknown): unknown {
  if ((deps === null)) {
    return null;
  } else if (al_truthy(xaFncapDepPolyOrIndP(head(deps), info, stypes))) {
    return true;
  } else {
    return xaFncapDepsPolyOrIndP(tail(deps), info, stypes);
  }
}

/** One callee of `xa-fncap-deps-poly-or-ind-p`. */
export function xaFncapDepPolyOrIndP(d: unknown, info: unknown, stypes: unknown): unknown {
  const irec = xaSbGetVal(d, info);
  return (
    (al_bool((!(irec === null))) && al_eq(nth(1n, irec), sym("tracked"))) ||
    (
      al_bool((!(stypes === null))) &&
      al_bool((!(xaSbGetVal((" ?fneffdecl:" + d), stypes) === null)))
    )
  );
}

/**
 * Checks whether any parallel-worker target function performs an indirect/dynamic or effect-polymorphic call, itself
 * or through a direct callee (`xa-fncap-deps-poly-or-ind-p`); a worker with effect-typed callback parameters counts
 * too, since its arguments (list elements, fold accumulators) are unchecked.
 */
export function xaFncapPmapfnsIndP(pmapfns: unknown, info: unknown, stypes: unknown): unknown {
  if ((pmapfns === null)) {
    return null;
  } else {
    const pfn = head(pmapfns);
    const irec = xaSbGetVal(pfn, info);
    if ((((!(irec === null)) && al_truthy(nth(1n, irec))) ||
      ((!(irec === null)) && al_truthy(xaFncapDepsPolyOrIndP(nth(2n, irec), info, stypes))) ||
      ((!(stypes === null)) && (!(xaSbGetVal((" ?fneffdecl:" + pfn), stypes) === null))) ||
      (!(xaFncapCalleeEffParams(pfn, stypes) === null)))) {
      return true;
    } else {
      return xaFncapPmapfnsIndP(tail(pmapfns), info, stypes);
    }
  }
}

/** Rejects dynamic closure calls inside parallel workers whenever the module has escaping effectful closures (`has-ee`). */
export function xaFncapCheckPmapInd(fn: unknown, pmapfns: unknown, pelams: unknown, info: unknown, stypes: unknown, hasEe: unknown, hasPi: unknown): unknown {
  if (((pmapfns === null) && (pelams === null))) {
    return hasPi;
  } else {
    const lInd = xaFncapPelamsIndP(pelams, info, stypes);
    const fInd = xaFncapPmapfnsIndP(pmapfns, info, stypes);
    if ((al_truthy(lInd) && al_truthy(hasEe))) {
      throw new Error("Capability error: pmap worker lambda cannot perform dynamic closure call when module has escaping effectful closures");
    } else if ((al_truthy(fInd) && al_truthy(hasEe))) {
      throw new Error(("Capability error in " + (fn + ": pmap target cannot perform dynamic closure call when module has escaping effectful closures")));
    } else {
      return (al_truthy(hasPi) ? hasPi : (al_truthy(lInd) ? lInd : fInd));
    }
  }
}

/** Maps each parameter symbol of a function to its 0-based positional index (keyed by name string) in an AVL table. */
export function xaFncapParamIdxMap(pnames: unknown, idx: unknown, acc: unknown): unknown {
  if ((pnames === null)) {
    return acc;
  } else {
    return xaFncapParamIdxMap(tail(pnames), (idx + 1n), xaAvlPut(al_str(head(pnames)), idx, acc));
  }
}

/** Checks whether an integer parameter index is already recorded in `xs`. */
export function xaFncapIntInListP(x: unknown, xs: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else if (al_equal(x, head(xs))) {
    return true;
  } else {
    return xaFncapIntInListP(x, tail(xs));
  }
}

/**
 * Walks a function body to verify all dynamic calls target unshadowed parameters of the function directly,
 * returning the list of invoked parameter indices or `'bad` if any other indirect call occurs.
 */
export function xaFncapParamIndLoop(stk: unknown, pmap: unknown, pset: unknown, funs: unknown, info: unknown, globs: unknown, stypes: unknown, pidxs: unknown): unknown {
  if ((stk === null)) {
    return pidxs;
  } else {
    const it = head(stk);
    const rem = tail(stk);
    const expr = head(it);
    const sh = tail(it);
    if ((pairp(expr) === null)) {
      return xaFncapParamIndLoop(rem, pmap, pset, funs, info, globs, stypes, pidxs);
    } else {
      const hd = head(expr);
      const args = tail(expr);
      if ((symbolp(hd) === null)) {
        return sym("bad");
      } else {
        switch (hd) {
          case sym("quote"):
          {
            return xaFncapParamIndLoop(rem, pmap, pset, funs, info, globs, stypes, pidxs);
          }
          case sym("let"):
          {
            if (((pairp(args) === null) || (pairp(tail(args)) === null))) {
              return xaFncapParamIndLoop(rem, pmap, pset, funs, info, globs, stypes, pidxs);
            } else {
              const bnds = head(args);
              const s1 = xaFncapPushLetRhss(bnds, sh, rem);
              const nsh = xaSymSetAddList(xaO2LetBndNames(bnds, null), sh);
              return xaFncapParamIndLoop(xaPushExprsWith(nsh, s1, tail(args)), pmap, pset, funs, info, globs, stypes, pidxs);
            }
          }
          case sym("let*"):
          {
            if (((pairp(args) === null) || (pairp(tail(args)) === null))) {
              return xaFncapParamIndLoop(rem, pmap, pset, funs, info, globs, stypes, pidxs);
            } else {
              const lr = xaFncapPushLetstar(head(args), sh, rem);
              return xaFncapParamIndLoop(xaPushExprsWith(head(lr), tail(lr), tail(args)), pmap, pset, funs, info, globs, stypes, pidxs);
            }
          }
          case sym("mv-let"):
          case sym("bind"):
          {
            if (((pairp(args) === null) || (pairp(tail(args)) === null) || (pairp(tail(tail(args))) === null))) {
              return xaFncapParamIndLoop(rem, pmap, pset, funs, info, globs, stypes, pidxs);
            } else {
              const nsh = xaSymSetAddList(xaPureParamNames(head(args), null), sh);
              const s1 = cons(cons(nth(1n, args), sh), xaPushExprsWith(nsh, rem, tail(tail(args))));
              return xaFncapParamIndLoop(s1, pmap, pset, funs, info, globs, stypes, pidxs);
            }
          }
          case sym("lambda"):
          {
            if ((pairp(args) === null)) {
              return xaFncapParamIndLoop(rem, pmap, pset, funs, info, globs, stypes, pidxs);
            } else {
              const lh = xaParseLambdaHdr(args);
              const allb = xaSymSetAddList(nth(1n, lh), xaSymSetAddList(pset, sh));
              const lr = xaFncapAnalyzeLamWork([[allb, nth(4n, lh)]], funs, 0n, null, null, null, null, null, null, null, 0n, null, null, null, [stypes, "", null]);
              if ((al_truthy(nth(1n, lr)) || al_truthy(xaFncapHasUnknownExtP(nth(3n, lr), funs, globs)))) {
                return sym("bad");
              } else {
                return xaFncapParamIndLoop(rem, pmap, pset, funs, info, globs, stypes, pidxs);
              }
            }
          }
          case sym("cond"):
          {
            return xaFncapParamIndLoop(xaFncapPushCond(args, sh, rem), pmap, pset, funs, info, globs, stypes, pidxs);
          }
          case sym("case"):
          {
            if ((pairp(args) === null)) {
              return xaFncapParamIndLoop(rem, pmap, pset, funs, info, globs, stypes, pidxs);
            } else {
              return xaFncapParamIndLoop(cons(cons(head(args), sh), xaFncapPushCase(tail(args), sh, rem)), pmap, pset, funs, info, globs, stypes, pidxs);
            }
          }
          case sym("if"):
          case sym("and"):
          case sym("or"):
          case sym("progn"):
          case sym("catch-return"):
          case sym("return-val"):
          case sym("values"):
          case sym("with-arena"):
          {
            return xaFncapParamIndLoop(xaPushExprsWith(sh, rem, args), pmap, pset, funs, info, globs, stypes, pidxs);
          }
          default:
          {
            const hn = al_str(hd);
            if (al_equal(hn, "__xa_vec_lit")) {
              return xaFncapParamIndLoop(rem, pmap, pset, funs, info, globs, stypes, pidxs);
            } else if ((al_equal(hn, "__xa_setq") || al_equal(hn, "__xa_uniq"))) {
              const s1 = (pairp(tail(args)) ? cons(cons(nth(1n, args), sh), rem) : rem);
              return xaFncapParamIndLoop(s1, pmap, pset, funs, info, globs, stypes, pidxs);
            } else if (al_equal(hn, "__xa_while")) {
              return xaFncapParamIndLoop(xaPushExprsWith(sh, rem, args), pmap, pset, funs, info, globs, stypes, pidxs);
            } else if (al_truthy(xaSbHasP(hn, sh))) {
              return sym("bad");
            } else if ((!(xaAvlGet(hn, pmap) === null))) {
              const pidx = tail(xaAvlGet(hn, pmap));
              const np = (al_truthy(xaFncapIntInListP(pidx, pidxs)) ? pidxs : cons(pidx, pidxs));
              return xaFncapParamIndLoop(xaPushExprsWith(sh, rem, args), pmap, pset, funs, info, globs, stypes, np);
            } else if ((!(xaSbGetVal(hn, funs) === null))) {
              const frec = xaSbGetVal(hn, funs);
              if (((xaListLen(args) === nth(1n, frec)) &&
                (xaFncapUnknownExtP(hn, funs, info, globs) === null) &&
                (xaFncapCalleeEffParams(hn, stypes) === null) &&
                ((stypes === null) || (xaSbGetVal((" ?fneffdecl:" + hn), stypes) === null)))) {
                return xaFncapParamIndLoop(xaPushExprsWith(sh, rem, args), pmap, pset, funs, info, globs, stypes, pidxs);
              } else {
                return sym("bad");
              }
            } else {
              const hk = xaFncapHoKind(hn);
              if ((hk === null)) {
                return xaFncapParamIndLoop(xaPushExprsWith(sh, rem, args), pmap, pset, funs, info, globs, stypes, pidxs);
              } else if (al_equal(hk, 3n)) {
                if ((pairp(args) === null)) {
                  return sym("bad");
                } else {
                  const t0 = head(args);
                  const s1 = xaPushExprsWith(sh, rem, tail(args));
                  if ((symbolp(t0) && (xaSbHasP(al_str(t0), sh) === null))) {
                    const tn = al_str(t0);
                    const ph = xaAvlGet(tn, pmap);
                    if ((!(ph === null))) {
                      const pidx = tail(ph);
                      const np = (al_truthy(xaFncapIntInListP(pidx, pidxs)) ? pidxs : cons(pidx, pidxs));
                      return xaFncapParamIndLoop(s1, pmap, pset, funs, info, globs, stypes, np);
                    } else if ((al_truthy(xaSbHasP(tn, funs)) &&
                      (xaFncapUnknownExtP(tn, funs, info, globs) === null) &&
                      ((stypes === null) || (xaSbGetVal((" ?fneffdecl:" + tn), stypes) === null)))) {
                      return xaFncapParamIndLoop(s1, pmap, pset, funs, info, globs, stypes, pidxs);
                    } else if (((!(xaBuiltinInfo(xaBiName(tn)) === null)) &&
                      (xaFncapHoKind(tn) === null) &&
                      (xaExternCP(tn, stypes) === null))) {
                      return xaFncapParamIndLoop(s1, pmap, pset, funs, info, globs, stypes, pidxs);
                    } else {
                      return sym("bad");
                    }
                  } else if (al_truthy(xaFncapIsInlineLamP(t0))) {
                    const lh = xaParseLambdaHdr(tail(t0));
                    const nsh = xaSymSetAddList(nth(1n, lh), sh);
                    return xaFncapParamIndLoop(xaPushExprsWith(nsh, s1, nth(4n, lh)), pmap, pset, funs, info, globs, stypes, pidxs);
                  } else {
                    return sym("bad");
                  }
                }
              } else if ((al_equal(hk, 0n) || al_equal(hk, 1n))) {
                if ((pairp(args) === null)) {
                  return sym("bad");
                } else {
                  const t0 = head(args);
                  const s1 = xaPushExprsWith(sh, rem, tail(args));
                  if (al_truthy(xaFncapIsInlineLamP(t0))) {
                    const lh = xaParseLambdaHdr(tail(t0));
                    const nsh = xaSymSetAddList(nth(1n, lh), sh);
                    return xaFncapParamIndLoop(xaPushExprsWith(nsh, s1, nth(4n, lh)), pmap, pset, funs, info, globs, stypes, pidxs);
                  } else if ((symbolp(t0) &&
                    (xaSbHasP(al_str(t0), sh) === null) &&
                    al_truthy(xaSbHasP(al_str(t0), funs)) &&
                    (xaFncapUnknownExtP(al_str(t0), funs, info, globs) === null) &&
                    ((stypes === null) || (xaSbGetVal((" ?fneffdecl:" + al_str(t0)), stypes) === null)))) {
                    return xaFncapParamIndLoop(s1, pmap, pset, funs, info, globs, stypes, pidxs);
                  } else {
                    return sym("bad");
                  }
                }
              } else {
                return xaFncapParamIndLoop(xaPushExprsWith(sh, rem, args), pmap, pset, funs, info, globs, stypes, pidxs);
              }
            }
          }
        }
      }
    }
  }
}

/**
 * Seeds candidate non-`!dyn` indirect-calling functions whose only dynamic calls target unshadowed parameters
 * (a function passing an unchecked `'dyn` value to an effect-typed callback parameter never qualifies).
 */
export function xaFncapInitCands(names: unknown, fncaps: unknown, funs: unknown, info: unknown, globs: unknown, stypes: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return acc;
  } else {
    const fn = head(names);
    const rec = xaSbGetVal(fn, info);
    if (((rec === null) || (nth(1n, rec) === null) || al_truthy(xaFncapTargsHasDynP(nth(10n, rec))))) {
      return xaFncapInitCands(tail(names), fncaps, funs, info, globs, stypes, acc);
    } else {
      const chit = xaSbGet(fn, fncaps);
      const cspec = (((chit === null) || (tail(chit) === null)) ? null : tail(chit));
      const dcaps = ((cspec === null) ? null : head(cspec));
      const hasdyn = xaStrInListP("dyn", dcaps);
      if (al_truthy(hasdyn)) {
        return xaFncapInitCands(tail(names), fncaps, funs, info, globs, stypes, acc);
      } else {
        const frec = xaSbGetVal(fn, funs);
        if (((frec === null) || (nth(3n, frec) === null))) {
          return xaFncapInitCands(tail(names), fncaps, funs, info, globs, stypes, acc);
        } else {
          const pnames = xaPureParamNames(nth(2n, frec), null);
          const pmap = xaFncapParamIdxMap(pnames, 0n, null);
          const pidxs = xaFncapParamIndLoop(xaPushExprsWith(null, null, nth(3n, frec)), pmap, pnames, funs, info, globs, stypes, null);
          if ((al_eq(pidxs, sym("bad")) || (pidxs === null))) {
            return xaFncapInitCands(tail(names), fncaps, funs, info, globs, stypes, acc);
          } else {
            return xaFncapInitCands(tail(names), fncaps, funs, info, globs, stypes, xaSbPut(fn, cons(true, pidxs), acc));
          }
        }
      }
    }
  }
}

/** Pushes a list of expressions tagged with `(sh . all-lex)` onto the call-site verification stack. */
export function xaFncapSPush(exprs: unknown, sh: unknown, allLex: unknown, stk: unknown): unknown {
  if ((exprs === null)) {
    return stk;
  } else {
    return xaFncapSPush(tail(exprs), sh, allLex, cons([head(exprs), sh, allLex], stk));
  }
}

/** Pushes `let` RHS expressions onto the call-site verification stack. */
export function xaFncapSPushLetRhss(bnds: unknown, sh: unknown, allLex: unknown, stk: unknown): unknown {
  if ((bnds === null)) {
    return stk;
  } else {
    const b = head(bnds);
    const s1 = ((pairp(b) && pairp(tail(b))) ? cons([nth(1n, b), sh, allLex], stk) : stk);
    return xaFncapSPushLetRhss(tail(bnds), sh, allLex, s1);
  }
}

/** Pushes sequential `let*` RHS expressions onto the call-site verification stack, returning `(final-sh final-lex . stk)`. */
export function xaFncapSPushLetstar(bnds: unknown, sh: unknown, allLex: unknown, stk: unknown): unknown {
  if ((bnds === null)) {
    return cons(cons(sh, allLex), stk);
  } else {
    const b = head(bnds);
    const s1 = ((pairp(b) && pairp(tail(b))) ? cons([nth(1n, b), sh, allLex], stk) : stk);
    const bns = xaO2LetBndNames([b], null);
    const nsh = xaSymSetAddList(bns, sh);
    const nlex = xaSymSetAddList(bns, allLex);
    return xaFncapSPushLetstar(tail(bnds), nsh, nlex, s1);
  }
}

/** Pushes `cond` clause expressions onto the call-site verification stack. */
export function xaFncapSPushCond(cls: unknown, sh: unknown, allLex: unknown, stk: unknown): unknown {
  if ((cls === null)) {
    return stk;
  } else {
    const cl = head(cls);
    const s1 = (pairp(cl) ? xaFncapSPush(cl, sh, allLex, stk) : stk);
    return xaFncapSPushCond(tail(cls), sh, allLex, s1);
  }
}

/** Pushes `case` arm bodies onto the call-site verification stack. */
export function xaFncapSPushCase(cls: unknown, sh: unknown, allLex: unknown, stk: unknown): unknown {
  if ((cls === null)) {
    return stk;
  } else {
    const cl = head(cls);
    const s1 = (pairp(cl) ? xaFncapSPush(tail(cl), sh, allLex, stk) : stk);
    return xaFncapSPushCase(tail(cls), sh, allLex, s1);
  }
}

/**
 * Tests whether one argument passed to a candidate pure HO function is statically pure and indirection-free (a function
 * with effect-typed callback parameters never is: the candidate calls it with unchecked arguments).
 */
export function xaFncapPureHoArgP(arg: unknown, sh: unknown, allLex: unknown, curFn: unknown, curPmap: unknown, targetFn: unknown, targetIdx: unknown, funs: unknown, info: unknown, globs: unknown, fncaps: unknown, stypes: unknown): unknown {
  if (((!(curFn === null)) &&
    al_equal(curFn, targetFn) &&
    symbolp(arg) &&
    (xaSbHasP(al_str(arg), sh) === null))) {
    const ph = xaAvlGet(al_str(arg), curPmap);
    return (al_bool((!(ph === null))) && al_equal(tail(ph), targetIdx));
  } else if (al_truthy(xaFncapIsInlineLamP(arg))) {
    const lh = xaParseLambdaHdr(tail(arg));
    const nbnd = xaSymSetAddList(nth(1n, lh), allLex);
    const lr = xaFncapAnalyzeLamWork([[nbnd, nth(4n, lh)]], funs, 0n, null, null, null, null, null, null, null, 0n, null, null, null, [stypes, ((curFn === null) ? "<top-level>" : curFn), null]);
    return (
      al_bool((nth(1n, lr) === null)) &&
      (
        al_bool((xaFncapLamEffP(lr, funs, info, globs, fncaps, stypes) === null)) &&
        al_bool((xaFncapHasUnknownExtP(nth(3n, lr), funs, globs) === null))
      )
    );
  } else if ((symbolp(arg) && (xaSbHasP(al_str(arg), allLex) === null))) {
    const anm = al_str(arg);
    if (al_truthy(xaSbHasP(anm, funs))) {
      const arec = xaSbGetVal(anm, info);
      return (
        al_equal(xaFncapFnMask(anm, info, globs), 0n) &&
        (
          al_bool((xaFncapUnknownExtP(anm, funs, info, globs) === null)) &&
          (
            al_bool((xaFncapFnHasdynP(anm, fncaps, info, globs) === null)) &&
            (
              (al_bool((stypes === null)) || al_bool((xaSbGetVal((" ?fneffdecl:" + anm), stypes) === null))) &&
              (
                al_bool((!(arec === null))) &&
                (al_bool((nth(1n, arec) === null)) && al_bool((xaFncapCalleeEffParams(anm, stypes) === null)))
              )
            )
          )
        )
      );
    } else {
      return (
        al_bool((!(xaBuiltinInfo(xaBiName(anm)) === null))) &&
        (
          al_bool((xaExternCP(anm, stypes) === null)) &&
          (al_bool((xaOpRequiredCap(anm) === null)) && al_bool((xaFncapHoKind(anm) === null)))
        )
      );
    }
  } else {
    return null;
  }
}

/** Verifies every dynamically-called parameter index of `target-fn` receives a statically pure argument at one call site. */
export function xaFncapCandArgsOkP(pidxs: unknown, args: unknown, sh: unknown, allLex: unknown, curFn: unknown, curPmap: unknown, targetFn: unknown, funs: unknown, info: unknown, globs: unknown, fncaps: unknown, stypes: unknown): unknown {
  if ((pidxs === null)) {
    return true;
  } else if (al_truthy(xaFncapPureHoArgP(nth(head(pidxs), args), sh, allLex, curFn, curPmap, targetFn, head(pidxs), funs, info, globs, fncaps, stypes))) {
    return xaFncapCandArgsOkP(tail(pidxs), args, sh, allLex, curFn, curPmap, targetFn, funs, info, globs, fncaps, stypes);
  } else {
    return null;
  }
}

/** Walks expressions to disqualify any candidate HO function that escapes as a value or receives a non-pure arg. */
export function xaFncapVerifySitesLoop(stk: unknown, curFn: unknown, curPmap: unknown, funs: unknown, info: unknown, globs: unknown, fncaps: unknown, stypes: unknown, cands: unknown): unknown {
  if (((stk === null) || (cands === null))) {
    return cands;
  } else {
    const it = head(stk);
    const rem = tail(stk);
    const expr = nth(0n, it);
    const sh = nth(1n, it);
    const allLex = nth(2n, it);
    if (symbolp(expr)) {
      const nm = al_str(expr);
      if (((xaSbHasP(nm, allLex) === null) && (!(xaSbGetVal(nm, cands) === null)))) {
        return xaFncapVerifySitesLoop(rem, curFn, curPmap, funs, info, globs, fncaps, stypes, xaSbPut(nm, null, cands));
      } else {
        return xaFncapVerifySitesLoop(rem, curFn, curPmap, funs, info, globs, fncaps, stypes, cands);
      }
    } else if ((pairp(expr) === null)) {
      return xaFncapVerifySitesLoop(rem, curFn, curPmap, funs, info, globs, fncaps, stypes, cands);
    } else {
      const hd = head(expr);
      const args = tail(expr);
      if ((symbolp(hd) === null)) {
        return xaFncapVerifySitesLoop(xaFncapSPush(expr, sh, allLex, rem), curFn, curPmap, funs, info, globs, fncaps, stypes, cands);
      } else {
        switch (hd) {
          case sym("quote"):
          {
            return xaFncapVerifySitesLoop(rem, curFn, curPmap, funs, info, globs, fncaps, stypes, cands);
          }
          case sym("let"):
          {
            if (((pairp(args) === null) || (pairp(tail(args)) === null))) {
              return xaFncapVerifySitesLoop(rem, curFn, curPmap, funs, info, globs, fncaps, stypes, cands);
            } else {
              const bnds = head(args);
              const s1 = xaFncapSPushLetRhss(bnds, sh, allLex, rem);
              const bns = xaO2LetBndNames(bnds, null);
              const nsh = xaSymSetAddList(bns, sh);
              const nlex = xaSymSetAddList(bns, allLex);
              return xaFncapVerifySitesLoop(xaFncapSPush(tail(args), nsh, nlex, s1), curFn, curPmap, funs, info, globs, fncaps, stypes, cands);
            }
          }
          case sym("let*"):
          {
            if (((pairp(args) === null) || (pairp(tail(args)) === null))) {
              return xaFncapVerifySitesLoop(rem, curFn, curPmap, funs, info, globs, fncaps, stypes, cands);
            } else {
              const lr = xaFncapSPushLetstar(head(args), sh, allLex, rem);
              const nsh = head(head(lr));
              const nlex = tail(head(lr));
              return xaFncapVerifySitesLoop(xaFncapSPush(tail(args), nsh, nlex, tail(lr)), curFn, curPmap, funs, info, globs, fncaps, stypes, cands);
            }
          }
          case sym("mv-let"):
          case sym("bind"):
          {
            if (((pairp(args) === null) || (pairp(tail(args)) === null) || (pairp(tail(tail(args))) === null))) {
              return xaFncapVerifySitesLoop(rem, curFn, curPmap, funs, info, globs, fncaps, stypes, cands);
            } else {
              const pns = xaPureParamNames(head(args), null);
              const nsh = xaSymSetAddList(pns, sh);
              const nlex = xaSymSetAddList(pns, allLex);
              const s1 = cons([nth(1n, args), sh, allLex], xaFncapSPush(tail(tail(args)), nsh, nlex, rem));
              return xaFncapVerifySitesLoop(s1, curFn, curPmap, funs, info, globs, fncaps, stypes, cands);
            }
          }
          case sym("lambda"):
          {
            if ((pairp(args) === null)) {
              return xaFncapVerifySitesLoop(rem, curFn, curPmap, funs, info, globs, fncaps, stypes, cands);
            } else {
              const lh = xaParseLambdaHdr(args);
              const pns = nth(1n, lh);
              const nsh = xaSymSetAddList(pns, sh);
              const nlex = xaSymSetAddList(pns, allLex);
              return xaFncapVerifySitesLoop(xaFncapSPush(nth(4n, lh), nsh, nlex, rem), curFn, curPmap, funs, info, globs, fncaps, stypes, cands);
            }
          }
          case sym("cond"):
          {
            return xaFncapVerifySitesLoop(xaFncapSPushCond(args, sh, allLex, rem), curFn, curPmap, funs, info, globs, fncaps, stypes, cands);
          }
          case sym("case"):
          {
            if ((pairp(args) === null)) {
              return xaFncapVerifySitesLoop(rem, curFn, curPmap, funs, info, globs, fncaps, stypes, cands);
            } else {
              return xaFncapVerifySitesLoop(cons([head(args), sh, allLex], xaFncapSPushCase(tail(args), sh, allLex, rem)), curFn, curPmap, funs, info, globs, fncaps, stypes, cands);
            }
          }
          case sym("if"):
          case sym("and"):
          case sym("or"):
          case sym("progn"):
          case sym("catch-return"):
          case sym("return-val"):
          case sym("values"):
          case sym("with-arena"):
          {
            return xaFncapVerifySitesLoop(xaFncapSPush(args, sh, allLex, rem), curFn, curPmap, funs, info, globs, fncaps, stypes, cands);
          }
          default:
          {
            const hn = al_str(hd);
            if (al_equal(hn, "__xa_vec_lit")) {
              return xaFncapVerifySitesLoop(rem, curFn, curPmap, funs, info, globs, fncaps, stypes, cands);
            } else if ((al_equal(hn, "__xa_setq") || al_equal(hn, "__xa_uniq"))) {
              const s1 = (pairp(tail(args)) ? cons([nth(1n, args), sh, allLex], rem) : rem);
              return xaFncapVerifySitesLoop(s1, curFn, curPmap, funs, info, globs, fncaps, stypes, cands);
            } else if (al_equal(hn, "__xa_while")) {
              return xaFncapVerifySitesLoop(xaFncapSPush(args, sh, allLex, rem), curFn, curPmap, funs, info, globs, fncaps, stypes, cands);
            } else if (((xaSbHasP(hn, allLex) === null) && (!(xaSbGetVal(hn, cands) === null)))) {
              const ce = xaSbGetVal(hn, cands);
              const frec = xaSbGetVal(hn, funs);
              const ok = (
                (!(frec === null))
                  ? (
                    (xaListLen(args) === nth(1n, frec))
                      ? xaFncapCandArgsOkP(tail(ce), args, sh, allLex, curFn, curPmap, hn, funs, info, globs, fncaps, stypes)
                      : null
                  )
                  : null
              );
              const cands1 = (al_truthy(ok) ? cands : xaSbPut(hn, null, cands));
              return xaFncapVerifySitesLoop(xaFncapSPush(args, sh, allLex, rem), curFn, curPmap, funs, info, globs, fncaps, stypes, cands1);
            } else {
              return xaFncapVerifySitesLoop(xaFncapSPush(args, sh, allLex, rem), curFn, curPmap, funs, info, globs, fncaps, stypes, cands);
            }
          }
        }
      }
    }
  }
}

/** Runs call-site and escape verification for candidate pure HO functions across all module function bodies. */
export function xaFncapVerifyAllFns(names: unknown, funs: unknown, info: unknown, globs: unknown, fncaps: unknown, stypes: unknown, cands: unknown): unknown {
  if (((names === null) || (cands === null))) {
    return cands;
  } else {
    const fn = head(names);
    const frec = xaSbGetVal(fn, funs);
    if (((frec === null) || (nth(3n, frec) === null))) {
      return xaFncapVerifyAllFns(tail(names), funs, info, globs, fncaps, stypes, cands);
    } else {
      const pnames = xaPureParamNames(nth(2n, frec), null);
      const pmap = xaFncapParamIdxMap(pnames, 0n, null);
      const plex = xaSymSetAddList(pnames, null);
      const cands1 = xaFncapVerifySitesLoop(xaFncapSPush(nth(3n, frec), null, plex, null), fn, pmap, funs, info, globs, fncaps, stypes, cands);
      return xaFncapVerifyAllFns(tail(names), funs, info, globs, fncaps, stypes, cands1);
    }
  }
}

/**
 * Computes verified pure-HO candidates for whole-program `has-ee` builds (functions whose only dynamic calls
 * target unshadowed parameters, never escape as values, and receive only statically pure indirection-free args).
 */
export function xaFncapSafeIndInfo(names: unknown, funs: unknown, info: unknown, globs: unknown, fncaps: unknown, stypes: unknown, xcmtops: unknown): unknown {
  const __th_1 = null;
  const __th_2 = xaFncapInitCands(names, fncaps, funs, info, globs, stypes, __th_1);
  const __th_3 = xaFncapVerifyAllFns(names, funs, info, globs, fncaps, stypes, __th_2);
  return xaFncapVerifySitesLoop(xaFncapSPush(xcmtops, null, null, null), null, null, funs, info, globs, fncaps, stypes, __th_3);
}

/**
 * Pass 2 of capability enforcement: requires `!dyn` on any function making an UNACCOUNTED dynamic closure
 * call when `has-ee` is set. A call whose target the effect checker already charges (`'tracked`, a callback
 * read out of an effect-parameterized container or struct field) is exempt, and never counts as the
 * `PURE_IND_CALL` an escaping effectful closure may not be linked against.
 */
export function xaFncapPass2Loop(names: unknown, fncaps: unknown, info: unknown, stypes: unknown, hasEe: unknown, hasPi: unknown, safeInfo: unknown): unknown {
  if ((names === null)) {
    return hasPi;
  } else {
    const fn = head(names);
    const rec = xaSbGetVal(fn, info);
    if ((rec === null)) {
      return xaFncapPass2Loop(tail(names), fncaps, info, stypes, hasEe, hasPi, safeInfo);
    } else {
      const pi0 = xaFncapCheckPmapInd(fn, nth(6n, rec), nth(7n, rec), info, stypes, hasEe, hasPi);
      if ((nth(1n, rec) === null)) {
        return xaFncapPass2Loop(tail(names), fncaps, info, stypes, hasEe, pi0, safeInfo);
      } else {
        const chit = xaSbGet(fn, fncaps);
        const cspec = (((chit === null) || (tail(chit) === null)) ? null : tail(chit));
        const dcaps = ((cspec === null) ? null : head(cspec));
        const trkd = al_eq(nth(1n, rec), sym("tracked"));
        const hasdyn = xaStrInListP("dyn", dcaps);
        if (al_truthy(hasEe)) {
          if ((al_truthy(hasdyn) ||
            al_truthy(trkd) ||
            ((!(safeInfo === null)) && (!(xaSbGetVal(fn, safeInfo) === null))))) {
            return xaFncapPass2Loop(tail(names), fncaps, info, stypes, hasEe, pi0, safeInfo);
          } else {
            throw new Error(("Capability error in " + (fn + ": dynamic closure call requires !dyn when module has escaping effectful closures")));
          }
        } else {
          return xaFncapPass2Loop(tail(names), fncaps, info, stypes, hasEe, (al_truthy(pi0) ? pi0 : (al_bool((hasdyn === null)) && al_bool((trkd === null)))), safeInfo);
        }
      }
    }
  }
}

/** Collects verified non-escaping `'fn` target names from `targs` (recursing into `'lamrec`) into `globs` as `" ?xcok <name>" -> mask`. */
export function xaFncapMarkTargsCloOk(stk: unknown, info: unknown, globs: unknown, acc: unknown): unknown {
  if ((stk === null)) {
    return acc;
  } else {
    const ta = head(stk);
    const rem = tail(stk);
    const kind = nth(3n, ta);
    const aval = nth(4n, ta);
    if (al_eq(kind, sym("fn"))) {
      const m = xaFncapFnMask(aval, info, globs);
      return xaFncapMarkTargsCloOk(rem, info, globs, ((!(al_equal(m, 0n))) ? xaSbPut((" ?xcok " + stringDowncase(aval)), m, acc) : acc));
    } else if (al_eq(kind, sym("lamrec"))) {
      return xaFncapMarkTargsCloOk(xaAppendFast(nth(9n, aval), rem), info, globs, acc);
    } else {
      return xaFncapMarkTargsCloOk(rem, info, globs, acc);
    }
  }
}

/** Records `" ?xcok <name>"` for every verified effect-typed/effect-poly `'fn` argument across all functions in `info`. */
export function xaFncapMarkAllCloOk(names: unknown, info: unknown, globs: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return acc;
  } else {
    const rec = xaSbGetVal(head(names), info);
    return xaFncapMarkAllCloOk(tail(names), info, globs, (
      ((rec === null) || (nth(10n, rec) === null))
        ? acc
        : xaFncapMarkTargsCloOk(nth(10n, rec), info, globs, acc)
    ));
  }
}

/**
 * Records `" ?xsafe <fn>" -> pidxs` in `globs` for every verified pure higher-order candidate in `safe-info` (its
 * dynamically called parameter indices), so `xa-gtyp-chk-pure-ho-args` checks each argument passed there against the
 * types the checker inferred, including the parameters of an unannotated lambda, which this pass cannot see.
 */
export function xaFncapMarkSafe(names: unknown, safeInfo: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return acc;
  } else {
    const ce = xaSbGetVal(head(names), safeInfo);
    return xaFncapMarkSafe(tail(names), safeInfo, (
      (pairp(ce) && pairp(tail(ce)))
        ? xaSbPut((" ?xsafe " + stringDowncase(head(names))), tail(ce), acc)
        : acc
    ));
  }
}

/**
 * Top-level per-function capability verifier enforcing pure-by-default, effect-annotated/polymorphic function
 * bounds, `!dyn` isolation, worker purity, and `.xao2` ` ?xf`/` ?xe`/` ?xi` metadata.
 */
export function xaCheckFnCapsMod(mod: unknown, checkModP: unknown): unknown {
  "Enforce pure-by-default functions, effect-checked closures, !dyn, and cross-XAO2 caps across module.";
  const _cbv = xaFfiCheckCallbacksEarly(mod);
  const names = xaCmodXcmfunord(mod);
  const funs = xaCmodXcmfuns(mod);
  const globs0 = xaCmodXcmglobs(mod);
  const fncaps = xaCmodFncaps(mod);
  const tt0 = xaCmodTyptbl(mod);
  const stypes = ((tt0 === null) ? null : head(tail(tt0)));
  const modcaps = xaCmodCaps(mod);
  const hasmc = al_bool((!(modcaps === null)));
  const allowed = (al_truthy(hasmc) ? tail(modcaps) : null);
  const notc = al_bool((!(xaNthSafe(6n, xaCmodCflags(mod)) === null)));
  const utPre = xaUqBuildTbl(funs, xaCmodUtbl(mod), globs0);
  const upstr = xaFncapBuildUpstr(utPre);
  const fidx = xaFncapBuildIdx(stypes, upstr);
  const ir = xaFncapInitInfoPar(names, fncaps, funs, globs0, stypes, notc, fidx, xaCmodSandboxP(mod));
  const info0 = nth(0n, ir);
  const depnames = nth(1n, ir);
  const hasu0 = nth(2n, ir);
  const uqfns = nth(3n, ir);
  const lafns = nth(4n, ir);
  const sqfns = nth(5n, ir);
  const info1 = xaFncapFpLoop(depnames, fncaps, info0, globs0, stypes);
  const trec = xaFncapScanExprs(xaCmodXcmtops(mod), null, funs, globs0, [stypes, "<top-level>", null, notc, null, null, fidx]);
  const hasu = (hasu0 | nth(9n, trec));
  const p1 = xaFncapPass1Loop(names, fncaps, funs, info1, globs0, stypes, checkModP, allowed, hasmc, null);
  const ee1 = head(p1);
  const globs1 = tail(p1);
  const _ttg = xaFncapCheckTargsLoop("<top-level>", null, nth(10n, trec), funs, fncaps, info1, globs0, stypes);
  const _tpf = xaFncapCheckPmapfns("<top-level>", nth(6n, trec), funs, info1, globs0);
  const _tpl = xaFncapCheckPelams("<top-level>", nth(7n, trec), funs, info1, globs0, fncaps, stypes);
  const ee2 = xaFncapCheckEscbis("<top-level>", null, true, nth(8n, trec), ee1);
  const ee3 = xaFncapCheckEscfns("<top-level>", null, true, nth(4n, trec), funs, info1, globs0, ee2);
  const ee4 = xaFncapCheckElams("<top-level>", null, true, nth(5n, trec), funs, info1, globs0, fncaps, stypes, ee3);
  const hasEe = (
    al_truthy(ee4)
      ? ee4
      : al_or(
        xaFncapTargsDynEeP(nth(10n, trec), funs, fncaps, info1, globs0, stypes),
        () => al_or(
          xaFncapDepsExtDyneffP(nth(2n, trec), info1, globs0),
          () => al_or(
            xaFncapTargsContEeP(nth(10n, trec), null, funs, info1, globs0, stypes),
            () => xaFncapAnyContEeP(names, funs, info1, globs0, stypes)
          )
        )
      )
  );
  const pi0 = xaFncapCheckPmapInd("<top-level>", nth(6n, trec), nth(7n, trec), info1, stypes, hasEe, null);
  const _tind = (
    (al_eq(nth(1n, trec), true) && al_truthy(hasEe))
      ? (() => { throw new Error("Capability error: top-level dynamic closure call not allowed when module has escaping effectful closures"); })()
      : (() => {
        const tmask0 = xaFncapMergeDeps(nth(2n, trec), info1, globs0, nth(0n, trec));
        const tmask = xaFncapMergeTargs(nth(10n, trec), fncaps, info1, globs0, stypes, tmask0);
        if ((!(al_equal((tmask & 256n), 0n)))) {
          throw new Error("Capability error in <top-level>: requires !dyn (top-level has no !dyn declaration)");
        } else {
          return true;
        }
      })()
  );
  const safeInfo = (
    (al_truthy(hasEe) && al_equal(xaCmodXcmobjpfx(mod), ""))
      ? xaFncapSafeIndInfo(names, funs, info1, globs0, fncaps, stypes, xaCmodXcmtops(mod))
      : null
  );
  const pi1 = xaFncapPass2Loop(names, fncaps, info1, stypes, hasEe, pi0, safeInfo);
  const hasPi = (al_truthy(pi1) ? pi1 : al_eq(nth(1n, trec), true));
  const globs1b = xaFncapMarkTargsCloOk(nth(10n, trec), info1, globs0, xaFncapMarkAllCloOk(names, info1, globs0, globs1));
  const globs1c = ((safeInfo === null) ? globs1b : xaFncapMarkSafe(mapKeys(safeInfo), safeInfo, globs1b));
  const globs2 = xaSbPut(
    " ?xi ",
    (al_truthy(hasPi) ? 1n : 0n),
    xaSbPut(" ?xe ", (al_truthy(hasEe) ? 1n : 0n), globs1c)
  );
  const mod1 = xaCmodWithV(mod, mapPut(tail(tail(tail(mod))), 2n, globs2));
  const hasRealU = al_bool((!(al_equal((hasu & 1n), 0n))));
  const hasLetAnn = al_bool((!(al_equal((hasu & 2n), 0n))));
  const ut0 = xaCmodUtbl(mod1);
  const ut1 = (al_truthy(xaSbHasP(" ?saw_uq_scan", ut0)) ? ut0 : xaSbPut(" ?saw_uq_scan", true, ut0));
  const ut2 = (
    (al_truthy(hasRealU) && (xaSbHasP(" ?has_uniq_use", ut1) === null))
      ? xaSbPut(" ?has_uniq_use", true, ut1)
      : ut1
  );
  const ut3 = (
    ((globs0 === null) && (xaSbHasP(" ?no_xu", ut2) === null))
      ? xaSbPut(" ?no_xu", true, ut2)
      : ut2
  );
  const ut4 = xaSbPut(
    " ?saw_uq_mentions",
    true,
    xaSbPut(
      " ?uq_hasu_funs",
      ((al_len(uqfns) === 0n) ? null : uqfns),
      xaSbPut(" ?saw_uq_hasu", true, xaSbPut(" ?setq_fns", sqfns, xaSbPut(" ?saw_setq_scan", true, ut3)))
    )
  );
  const mod2 = xaCmodSetUtbl(mod1, ut4);
  if (al_truthy(hasLetAnn)) {
    const tt = xaCmodTyptbl(mod2);
    const ft = ((tt === null) ? null : head(tt));
    const __th_1 = ((tt === null) ? null : head(tail(tt)));
    const __th_2 = xaSbPut(" ?has_gen", true, __th_1);
    const __th_3 = xaSbPut(" ?has_let_ann", true, __th_2);
    const __th_4 = xaSbPut(" ?let_ann_fns", lafns, __th_3);
    const __th_5 = [ft, __th_4];
    return xaCmodSetTyptbl(mod2, __th_5);
  } else {
    return mod2;
  }
}

/** Tests whether unique variable id `uid` has already been consumed in the `dead` state `(map . uid-list)`. */
export function xaUqDeadHasP(uid: unknown, dead: unknown): unknown {
  return xaSbHasP(uid, head(dead));
}

/** Marks unique variable id `uid` as consumed in `dead` (idempotently recording it in both map and branch log). */
export function xaUqDeadMark(uid: unknown, dead: unknown): unknown {
  if (al_truthy(xaUqDeadHasP(uid, dead))) {
    return dead;
  } else {
    return cons(xaSbPut(uid, true, head(dead)), cons(uid, tail(dead)));
  }
}

/** Joins consumed uids produced inside a branch (stopping at pre-branch tail) into acc. */
export function xaUqDeadJoin(brUids: unknown, stopUids: unknown, acc: unknown): unknown {
  if (((brUids === null) || al_eq(brUids, stopUids))) {
    return acc;
  } else {
    return xaUqDeadJoin(tail(brUids), stopUids, xaUqDeadMark(head(brUids), acc));
  }
}

/** Extracts the lexical variable ownership AVL map from slot 0 of a uniqueness environment. */
export function xaUqEnvVars(env: unknown): unknown {
  return nth(0n, env);
}

/** Extracts the enclosing `__xa_while` loop nesting depth from slot 1 of a uniqueness environment. */
export function xaUqEnvLdepth(env: unknown): unknown {
  return nth(1n, env);
}

/** Extracts the enclosing `with-arena` nesting depth from slot 2 of a uniqueness environment. */
export function xaUqEnvAdepth(env: unknown): unknown {
  return nth(2n, env);
}

/**
 * Extracts the closure-entry `uid` floor from slot 3 of a uniqueness environment to reject capturing outer
 * `!T` variables.
 */
export function xaUqEnvLamfloor(env: unknown): unknown {
  return nth(3n, env);
}

/** Replaces slot 0 (`vars`) in a uniqueness environment while preserving loop/arena/lambda depths. */
export function xaUqEnvSetVars(env: unknown, nvars: unknown): unknown {
  return [nvars, xaUqEnvLdepth(env), xaUqEnvAdepth(env), xaUqEnvLamfloor(env)];
}

/** Binds a list of non-unique (shared) variables into `vars` with monotonically increasing uids. */
export function xaUqBindSharedList(syms: unknown, vars: unknown, ld: unknown, ad: unknown, uid: unknown): unknown {
  if ((syms === null)) {
    return cons(vars, uid);
  } else {
    const nm = al_str(head(syms));
    return xaUqBindSharedList(tail(syms), xaAvlPut(nm, [null, ld, ad, uid], vars), ld, ad, (uid + 1n));
  }
}

/** Binds a function's formal parameters with their optional `!T` unique container base types at depth 0. */
export function xaUqBindParams(params: unknown, puniques: unknown, vars: unknown, uid: unknown): unknown {
  if ((params === null)) {
    return cons(vars, uid);
  } else {
    const nm = al_str(head(params));
    const ub = ((puniques === null) ? null : head(puniques));
    const rpu = ((puniques === null) ? null : tail(puniques));
    const ent = [ub, 0n, 0n, uid];
    return xaUqBindParams(tail(params), rpu, xaAvlPut(nm, ent, vars), (uid + 1n));
  }
}

/** Consumes a `'uvar` ownership token into `'ufresh` (rejecting double-use or consuming outer unique vars inside loops). */
export function xaUqConsumeAny(val: unknown, env: unknown, dead: unknown, fn: unknown): unknown {
  if ((pairp(val) && al_eq(head(val), sym("uvar")))) {
    const ubase = nth(1n, val);
    const vuid = nth(2n, val);
    const vnm = nth(3n, val);
    const vbld = nth(4n, val);
    if (al_truthy(xaUqDeadHasP(vuid, dead))) {
      throw new Error(("Uniqueness error: aliased/double use of unique variable " + vnm));
    } else if ((vbld < xaUqEnvLdepth(env))) {
      throw new Error(("Uniqueness error: cannot consume outer unique variable " + (vnm + " inside loop")));
    } else {
      return cons([sym("ufresh"), ubase], xaUqDeadMark(vuid, dead));
    }
  } else {
    return cons(val, dead);
  }
}

/**
 * Requires a value to be an unconsumed unique handle matching `want` (or `"!any"`), consuming `'uvar` and
 * verifying container base type.
 */
export function xaUqConsumeToUniq(val: unknown, want: unknown, msg: unknown, env: unknown, dead: unknown): unknown {
  if (al_eq(val, sym("err"))) {
    return cons((al_equal(want, "!any") ? sym("err") : [sym("ufresh"), want]), dead);
  } else if ((pairp(val) && al_eq(head(val), sym("uvar")))) {
    const ubase = nth(1n, val);
    const vuid = nth(2n, val);
    const vnm = nth(3n, val);
    const vbld = nth(4n, val);
    if ((!(al_equal(want, "!any") || al_equal(ubase, want)))) {
      throw new Error((msg + (" (expected !" + (want + (", got !" + (ubase + ")"))))));
    } else if (al_truthy(xaUqDeadHasP(vuid, dead))) {
      throw new Error(("Uniqueness error: aliased/double use of unique variable " + vnm));
    } else if ((vbld < xaUqEnvLdepth(env))) {
      throw new Error(("Uniqueness error: cannot consume outer unique variable " + (vnm + " inside loop")));
    } else {
      return cons([sym("ufresh"), ubase], xaUqDeadMark(vuid, dead));
    }
  } else if ((pairp(val) && al_eq(head(val), sym("ufresh")))) {
    const ubase = nth(1n, val);
    if ((al_equal(want, "!any") || al_equal(ubase, want))) {
      return cons(val, dead);
    } else {
      throw new Error((msg + (" (expected !" + (want + (", got !" + (ubase + ")"))))));
    }
  } else {
    throw new Error(msg);
  }
}

/**
 * Joins uniqueness ownership results across control-flow branches: preserves `'ufresh` only when both
 * reachable branches yield the same `!T`.
 */
export function xaUqJoinVals(v1: unknown, v2: unknown): unknown {
  if (al_eq(v1, sym("err"))) {
    return v2;
  } else if (al_eq(v2, sym("err"))) {
    return v1;
  } else if ((pairp(v1) &&
    pairp(v2) &&
    al_eq(head(v1), sym("ufresh")) &&
    al_eq(head(v2), sym("ufresh")) &&
    al_equal(nth(1n, v1), nth(1n, v2)))) {
    return v1;
  } else {
    return sym("shared");
  }
}

/** Unary read-only builtins (predicates, lengths, sums) that borrow a `!T` argument without consuming ownership. */
export function xaUqRo1argP(hn: unknown): unknown {
  return xaStrIn(
    hn,
    "null",
    "not",
    "pairp",
    "symbolp",
    "stringp",
    "numberp",
    "functionp",
    "futurep",
    "vecp",
    "pvecp",
    "__xa_plain_vec_p",
    "mapp",
    "pidp",
    "slicep",
    "f64p",
    "i64-vecp",
    "f64-vecp",
    "f32-vecp",
    "i32-vecp",
    "u8-vecp",
    "len",
    "length",
    "vec-len",
    "i64-vec-len",
    "f64-vec-len",
    "f32-vec-len",
    "i32-vec-len",
    "u8-vec-len",
    "map-len",
    "map-keys",
    "strbuf-len",
    "strbuf-to-str",
    "strbufp",
    "i64-vec-sum",
    "f64-vec-sum",
    "f32-vec-sum",
    "i32-vec-sum",
    "u8-vec-sum"
  );
}

/**
 * Binary read-only builtins (indexing, map lookups, equality, dot products) that borrow `!T` arguments
 * without consuming ownership.
 */
export function xaUqRo2argP(hn: unknown): unknown {
  return xaStrIn(
    hn,
    "vec-ref",
    "__xa_par_ref",
    "i64-vec-ref",
    "f64-vec-ref",
    "f32-vec-ref",
    "i32-vec-ref",
    "u8-vec-ref",
    "at",
    "get",
    "has",
    "map-get",
    "map-has",
    "eq",
    "equal",
    "f64-vec-dot",
    "f32-vec-dot",
    "i32-vec-dot",
    "__xa_raw_f64_ref",
    "__xa_raw_i64_ref"
  );
}

/**
 * Maps fresh-allocating container constructors (`vec`, `make-map`, `*-vec-make`/`from-list`/`add`/`scale`)
 * to their `!T` base type.
 */
export function xaUqFreshProdType(hn: unknown, argc: unknown): unknown {
  if ((al_equal(argc, 1n) && al_equal(hn, "strbuf-new"))) {
    return "strbuf";
  } else if (al_truthy(xaStrIn(hn, "vec", "__xa_par_vec"))) {
    return "vec";
  } else if ((al_truthy(xaStrIn(hn, "make-map", "map")) && al_equal(argc, 0n))) {
    return "map";
  } else if (((al_equal(argc, 2n) && al_truthy(xaStrIn(hn, "i64-vec-make", "ffi-read-i64-vec"))) ||
    (al_equal(argc, 1n) && al_equal(hn, "i64-vec-from-list")))) {
    return "i64-vec";
  } else if (((al_equal(argc, 1n) && al_equal(hn, "f64-vec-from-list")) ||
    (al_equal(argc, 2n) &&
      al_truthy(xaStrIn(hn, "f64-vec-add", "f64-vec-mul", "f64-vec-scale", "ffi-read-f64-vec"))))) {
    return "f64-vec";
  } else if (((al_equal(argc, 1n) && al_equal(hn, "f32-vec-from-list")) ||
    (al_equal(argc, 2n) && al_truthy(xaStrIn(hn, "f32-vec-make", "f32-vec-add", "f32-vec-scale"))))) {
    return "f32-vec";
  } else if (((al_equal(argc, 1n) && al_equal(hn, "i32-vec-from-list")) ||
    (al_equal(argc, 2n) && al_truthy(xaStrIn(hn, "i32-vec-make", "i32-vec-add"))))) {
    return "i32-vec";
  } else if (((al_equal(argc, 1n) && al_equal(hn, "u8-vec-from-list")) ||
    (al_equal(argc, 2n) &&
      al_truthy(xaStrIn(hn, "u8-vec-make", "ffi-read-bytes", "sys-fd-read-bytes"))))) {
    return "u8-vec";
  } else {
    return null;
  }
}

/** Recognizes fresh-allocating SIMD builtins that only borrow their input vectors read-only. */
export function xaUqFreshRoP(hn: unknown, argc: unknown): unknown {
  return (
    al_equal(argc, 2n)
      ? xaStrIn(
        hn,
        "f64-vec-add",
        "f64-vec-mul",
        "f64-vec-scale",
        "f32-vec-add",
        "f32-vec-scale",
        "i32-vec-add"
      )
      : null
  );
}

/**
 * Maps an in-place container updater (`*-vec-set`, `f64-vec-axpy`, `map-put`, `map-del`, `put`) to the `!T`
 * base type it returns.
 */
export function xaUqUpdResultBase(hn: unknown, vbase: unknown): unknown {
  if (al_equal(hn, "i64-vec-set")) {
    return "i64-vec";
  } else if ((al_equal(hn, "f64-vec-set") ||
    al_equal(hn, "f64-vec-axpy") ||
    al_equal(hn, "ffi-read-f64-vec-into!"))) {
    return "f64-vec";
  } else if (al_equal(hn, "f32-vec-set")) {
    return "f32-vec";
  } else if (al_equal(hn, "i32-vec-set")) {
    return "i32-vec";
  } else if (al_truthy(xaStrIn(hn, "u8-vec-set", "u8-vec-copy-str"))) {
    return "u8-vec";
  } else if (al_equal(hn, "vec-set")) {
    return "vec";
  } else if ((al_equal(hn, "map-put") || al_equal(hn, "map-del") || al_equal(hn, "del"))) {
    return "map";
  } else {
    return vbase;
  }
}

/**
 * Returns the argument index of the consumed container target for an in-place updater (`2` for
 * `f64-vec-axpy`, `0` for `*-set`/`put`/`del`, else `-1`).
 */
export function xaUqUpdTargetIdx(hn: unknown, argc: unknown): unknown {
  if ((al_truthy(xaStrbufUpdateP(hn, argc)) || (al_equal(argc, 1n) && al_equal(hn, "strbuf-clear!")))) {
    return 0n;
  } else if ((al_equal(argc, 3n) && al_equal(hn, "f64-vec-axpy"))) {
    return 2n;
  } else if (((al_equal(argc, 3n) &&
      (al_equal(hn, "put") ||
        al_equal(hn, "vec-set") ||
        al_equal(hn, "i64-vec-set") ||
        al_equal(hn, "f64-vec-set") ||
        al_equal(hn, "f32-vec-set") ||
        al_equal(hn, "i32-vec-set") ||
        al_equal(hn, "u8-vec-set") ||
        al_equal(hn, "u8-vec-copy-str") ||
        al_equal(hn, "map-put") ||
        al_equal(hn, "ffi-read-f64-vec-into!"))) ||
    (al_equal(argc, 2n) && (al_equal(hn, "map-del") || al_equal(hn, "del"))))) {
    return 0n;
  } else {
    return -1n;
  }
}

/**
 * Looks up a variable in the uniqueness env, rejecting use-after-consume and closure capture, returning
 * `'shared` on borrow or `'uvar` on move.
 */
export function xaUqSymReadableEnt(nm: unknown, borrowP: unknown, env: unknown, dead: unknown): unknown {
  const hit = xaAvlGet(nm, xaUqEnvVars(env));
  if ((hit === null)) {
    return sym("shared");
  } else {
    const ent = tail(hit);
    const ubase = nth(0n, ent);
    if ((ubase === null)) {
      return sym("shared");
    } else {
      const vbld = nth(1n, ent);
      const vbad = nth(2n, ent);
      const vuid = nth(3n, ent);
      if (al_truthy(xaUqDeadHasP(vuid, dead))) {
        throw new Error(((
  al_truthy(borrowP)
    ? "Uniqueness error: use after consume of "
    : "Uniqueness error: aliased/double use of unique variable "
) + nm));
      } else if ((vuid <= xaUqEnvLamfloor(env))) {
        throw new Error(("Uniqueness error: cannot capture unique variable in closure: " + nm));
      } else if (al_truthy(borrowP)) {
        return sym("shared");
      } else {
        return [sym("uvar"), ubase, vuid, nm, vbld, vbad];
      }
    }
  }
}

/** Tests whether a function's parameter-uniqueness list contains at least one `!T` parameter. */
export function xaUqAnyNonnullP(xs: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else if ((al_bool((head(xs) === null)) === null)) {
    return true;
  } else {
    return xaUqAnyNonnullP(tail(xs));
  }
}

/** Looks up a function's uniqueness signature in `utbl` (trying exact name then lowercased name). */
export function xaUqUtblGet(fname: unknown, utbl: unknown): unknown {
  const h = xaSbGet(fname, utbl);
  if ((h === null)) {
    return xaSbGet(stringDowncase(fname), utbl);
  } else {
    return h;
  }
}

/** Checks whether a named function requires any `!unique` parameter in `utbl`. */
export function xaUqHasUniqParamP(fname: unknown, state: unknown): unknown {
  const uhit = xaUqUtblGet(fname, nth(1n, state));
  return (
    (!(uhit === null))
      ? ((!(tail(uhit) === null)) ? xaUqAnyNonnullP(head(tail(uhit))) : null)
      : null
  );
}

/**
 * Rejects first-class value references to functions with `!unique` parameters (which cannot be checked
 * across `funcall`/`apply`).
 */
export function xaUqChkFnVal(sym_2: unknown, env: unknown, state: unknown): unknown {
  const nm = al_str(sym_2);
  if (((xaSbHasP(nm, xaUqEnvVars(env)) === null) && al_truthy(xaUqHasUniqParamP(nm, state)))) {
    throw new Error(("Uniqueness error: function with !unique parameter cannot escape as a first-class value or be called via funcall/apply: " + nm));
  } else {
    return true;
  }
}

/** Rejects `(function 'fn)` references to functions with `!unique` parameters. */
export function xaUqChkQuoteFn(arg: unknown, env: unknown, state: unknown): unknown {
  if ((pairp(arg) &&
    symbolp(head(arg)) &&
    al_equal(al_str(head(arg)), "quote") &&
    pairp(tail(arg)) &&
    symbolp(nth(1n, arg)))) {
    const qnm = al_str(nth(1n, arg));
    if (al_truthy(xaUqHasUniqParamP(qnm, state))) {
      throw new Error(("Uniqueness error: function with !unique parameter cannot escape as a first-class value or be called via funcall/apply: " + qnm));
    } else {
      return true;
    }
  } else {
    return true;
  }
}

/** Evaluates a sequence of forms in the uniqueness checker, forwarding only the final form's ownership result. */
export function xaUqEvalSeq(forms: unknown, env: unknown, dead: unknown, uid: unknown, kstk: unknown, state: unknown): unknown {
  if ((forms === null)) {
    return xaUqCont(sym("shared"), dead, uid, kstk, state);
  } else if ((tail(forms) === null)) {
    return xaUqEval(head(forms), null, env, dead, uid, kstk, state);
  } else {
    return xaUqEval(head(forms), null, env, dead, uid, cons([sym("seq"), tail(forms), env], kstk), state);
  }
}

/**
 * Core explicit-stack affine/linear uniqueness checker evaluating literals, variable borrows/moves, and
 * special/call forms.
 */
export function xaUqEval(expr: unknown, borrowP: unknown, env: unknown, dead: unknown, uid: unknown, kstk: unknown, state: unknown): unknown {
  if (((expr === null) || numberp(expr) || stringp(expr) || al_eq(expr, true))) {
    return xaUqCont(sym("shared"), dead, uid, kstk, state);
  } else if (symbolp(expr)) {
    const _fchk = xaUqChkFnVal(expr, env, state);
    return xaUqCont(xaUqSymReadableEnt(al_str(expr), borrowP, env, dead), dead, uid, kstk, state);
  } else if ((pairp(expr) === null)) {
    return xaUqCont(sym("shared"), dead, uid, kstk, state);
  } else {
    const hd = head(expr);
    const args = tail(expr);
    if ((symbolp(hd) === null)) {
      return xaUqEvalFnArgs(expr, 0n, null, null, env, dead, uid, kstk, state);
    } else {
      const hn = al_str(hd);
      if ((al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit"))) {
        return xaUqCont(sym("shared"), dead, uid, kstk, state);
      } else {
        return xaUqEvalForm(hn, args, borrowP, env, dead, uid, kstk, state);
      }
    }
  }
}

/**
 * Recognizes compiler-generated `(__xa_par_ref gsym idx)` extraction forms inside `par-let` to restore `!T`
 * fresh ownership.
 */
export function xaUqParRefFormP(rhs: unknown): unknown {
  return (
    pairp(rhs) &&
    (
      symbolp(head(rhs)) &&
      (
        al_equal(al_str(head(rhs)), "__xa_par_ref") &&
        (
          pairp(tail(rhs)) &&
          (
            symbolp(head(tail(rhs))) &&
            (
              pairp(tail(tail(rhs))) &&
              (numberp(head(tail(tail(rhs)))) && al_bool((tail(tail(tail(rhs))) === null)))
            )
          )
        )
      )
    )
  );
}

/**
 * Special-form dispatcher for the uniqueness checker handling `__xa_uniq`, `with-arena`, `let*`, `mv-let`,
 * `lambda`, loops, branches, and calls.
 */
export function xaUqEvalForm(hn: unknown, args: unknown, borrowP: unknown, env: unknown, dead: unknown, uid: unknown, kstk: unknown, state: unknown): unknown {
  if (al_equal(hn, "__xa_uniq")) {
    const ubase = (pairp(args) ? head(args) : null);
    const rhs = (pairp(tail(args)) ? nth(1n, args) : null);
    if (al_truthy(xaCcCopyTagP(xaNthSafe(2n, args)))) {
      return xaUqEval(rhs, null, env, dead, uid, cons([sym("ret-fresh"), ubase], kstk), state);
    } else if (((ubase === null) && al_eq(xaNthSafe(2n, args), sym("cc-borrow")))) {
      return xaUqEval(rhs, true, env, dead, uid, cons([sym("ret-shared")], kstk), state);
    } else if ((ubase === null)) {
      if (pairp(tail(args))) {
        return xaUqEval(rhs, borrowP, env, dead, uid, kstk, state);
      } else {
        return xaUqCont(sym("shared"), dead, uid, kstk, state);
      }
    } else if ((pairp(tail(args)) && al_truthy(xaUqParRefFormP(rhs)))) {
      return xaUqEvalRoArgs(tail(rhs), env, dead, uid, cons([sym("ret-fresh"), ubase], kstk), state);
    } else {
      return xaUqEval(rhs, null, env, dead, uid, cons([sym("uniq-cast"), ubase, env], kstk), state);
    }
  } else if (al_equal(hn, "progn")) {
    return xaUqEvalSeq(args, env, dead, uid, kstk, state);
  } else if (al_equal(hn, "with-arena")) {
    const aenv = [xaUqEnvVars(env), xaUqEnvLdepth(env), (xaUqEnvAdepth(env) + 1n), xaUqEnvLamfloor(env)];
    return xaUqEvalSeq(args, aenv, dead, uid, kstk, state);
  } else if (al_equal(hn, "let")) {
    if (((pairp(args) === null) || (pairp(tail(args)) === null))) {
      return xaUqCont(sym("shared"), dead, uid, kstk, state);
    } else {
      return xaUqEvalLet(head(args), tail(args), env, dead, uid, kstk, state);
    }
  } else if (al_equal(hn, "let*")) {
    if (((pairp(args) === null) || (pairp(tail(args)) === null))) {
      return xaUqCont(sym("shared"), dead, uid, kstk, state);
    } else {
      return xaUqEvalLetstar(head(args), tail(args), env, dead, uid, kstk, state);
    }
  } else if (al_equal(hn, "mv-let")) {
    if (((pairp(args) === null) || (pairp(tail(args)) === null) || (pairp(tail(tail(args))) === null))) {
      return xaUqCont(sym("shared"), dead, uid, kstk, state);
    } else {
      return xaUqEval(nth(1n, args), null, env, dead, uid, cons([sym("mvlet"), head(args), tail(tail(args)), env], kstk), state);
    }
  } else if (al_equal(hn, "lambda")) {
    if ((pairp(args) === null)) {
      return xaUqCont(sym("shared"), dead, uid, kstk, state);
    } else {
      const lh = xaParseLambdaHdr(args);
      const ps = nth(0n, lh);
      const _lchk = (
        al_truthy(tail(xaParseParamUniques(ps, null, null)))
          ? (() => { throw new Error("Uniqueness error: lambda cannot have !unique parameters"); })()
          : true
      );
      const pnames = nth(1n, lh);
      const pr = xaUqBindSharedList(pnames, xaUqEnvVars(env), xaUqEnvLdepth(env), xaUqEnvAdepth(env), uid);
      const lenv = [head(pr), xaUqEnvLdepth(env), xaUqEnvAdepth(env), uid];
      return xaUqEvalSeq(nth(4n, lh), lenv, dead, tail(pr), cons([sym("lambda-done")], kstk), state);
    }
  } else if (al_equal(hn, "__xa_while")) {
    const wenv = [xaUqEnvVars(env), (xaUqEnvLdepth(env) + 1n), xaUqEnvAdepth(env), xaUqEnvLamfloor(env)];
    if ((pairp(args) === null)) {
      return xaUqCont(sym("shared"), dead, uid, kstk, state);
    } else {
      const tst = head(args);
      return xaUqEval(tst, symbolp(tst), wenv, dead, uid, cons([sym("while-body"), tail(args), wenv], kstk), state);
    }
  } else if (al_equal(hn, "if")) {
    return xaUqEvalIf(args, env, dead, uid, kstk, state);
  } else if (al_equal(hn, "cond")) {
    return xaUqEvalCond(args, env, dead, tail(dead), null, sym("err"), uid, kstk, state);
  } else if (al_equal(hn, "case")) {
    return xaUqEvalCase(args, env, dead, uid, kstk, state);
  } else if (al_equal(hn, "and")) {
    return xaUqEvalAndor(true, args, borrowP, env, dead, uid, kstk, state);
  } else if (al_equal(hn, "or")) {
    return xaUqEvalAndor(null, args, null, env, dead, uid, kstk, state);
  } else if (al_equal(hn, "__xa_setq")) {
    return xaUqEvalSetq(args, env, dead, uid, kstk, state);
  } else if (al_equal(hn, "function")) {
    const _fnchk = (
      pairp(args)
        ? (
          symbolp(head(args))
            ? xaUqChkFnVal(head(args), env, state)
            : xaUqChkQuoteFn(head(args), env, state)
        )
        : true
    );
    return xaUqCont(sym("shared"), dead, uid, kstk, state);
  } else if ((al_equal(hn, "catch-return") || al_equal(hn, "return-val") || al_equal(hn, "values"))) {
    if (al_equal(hn, "return-val")) {
      return xaUqEvalFnArgs(args, 0n, null, null, env, dead, uid, cons([sym("ret-err")], kstk), state);
    } else {
      return xaUqEvalFnArgs(args, 0n, null, null, env, dead, uid, cons([sym("drop-shared"), env], kstk), state);
    }
  } else {
    return xaUqEvalCall(hn, args, borrowP, env, dead, uid, kstk, state);
  }
}

/**
 * Initiates parallel `let` uniqueness checking by evaluating initializers sequentially under outer `env`
 * before binding all vars.
 */
export function xaUqEvalLet(bnds: unknown, body: unknown, env: unknown, dead: unknown, uid: unknown, kstk: unknown, state: unknown): unknown {
  if ((bnds === null)) {
    return xaUqEvalSeq(body, env, dead, uid, kstk, state);
  } else {
    const b0 = head(bnds);
    if (((pairp(b0) === null) || (pairp(tail(b0)) === null))) {
      return xaUqEvalLet(tail(bnds), body, env, dead, uid, kstk, state);
    } else {
      return xaUqEval(nth(1n, b0), null, env, dead, uid, cons([sym("let-bnd"), b0, null, tail(bnds), body, env], kstk), state);
    }
  }
}

/** Initiates sequential `let*` uniqueness checking binding each initializer's ownership before evaluating the next. */
export function xaUqEvalLetstar(bnds: unknown, body: unknown, env: unknown, dead: unknown, uid: unknown, kstk: unknown, state: unknown): unknown {
  if ((bnds === null)) {
    return xaUqEvalSeq(body, env, dead, uid, kstk, state);
  } else {
    const b0 = head(bnds);
    if (((pairp(b0) === null) || (pairp(tail(b0)) === null))) {
      return xaUqEvalLetstar(tail(bnds), body, env, dead, uid, kstk, state);
    } else {
      return xaUqEval(nth(1n, b0), null, env, dead, uid, cons([sym("letstar-bnd"), b0, tail(bnds), body, env], kstk), state);
    }
  }
}

/** Uniqueness checker step for `if`: borrows bare-symbol conditions and branches on the pre-branch `dead` state. */
export function xaUqEvalIf(args: unknown, env: unknown, dead: unknown, uid: unknown, kstk: unknown, state: unknown): unknown {
  const argc = xaListLen(args);
  if (((argc < 2n) || (argc > 3n))) {
    return xaUqEvalFnArgs(args, 0n, null, null, env, dead, uid, cons([sym("drop-shared"), env], kstk), state);
  } else {
    const tst = head(args);
    const els = (al_equal(argc, 3n) ? nth(2n, args) : null);
    return xaUqEval(tst, symbolp(tst), env, dead, uid, cons([sym("if-thn"), nth(1n, args), els, al_equal(argc, 3n), env], kstk), state);
  }
}

/** Uniqueness checker driver for `cond` threading test-consumed `dead` states and joining consumed uids across arms. */
export function xaUqEvalCond(cls: unknown, env: unknown, tdead: unknown, rootuids: unknown, accdead: unknown, accval: unknown, uid: unknown, kstk: unknown, state: unknown): unknown {
  if ((cls === null)) {
    const fdead = ((accdead === null) ? tdead : xaUqDeadJoin(tail(tdead), rootuids, accdead));
    return xaUqCont(((accdead === null) ? sym("shared") : xaUqJoinVals(accval, sym("shared"))), fdead, uid, kstk, state);
  } else {
    const cl = head(cls);
    if ((pairp(cl) === null)) {
      return xaUqEvalCond(tail(cls), env, tdead, rootuids, accdead, accval, uid, kstk, state);
    } else {
      const tst = head(cl);
      const hasb = pairp(tail(cl));
      const isdef = (
        al_truthy(hasb)
          ? ((tail(cls) === null) ? xaTypCondCatchAllP(tst, xaUqEnvVars(env), nth(0n, state)) : null)
          : null
      );
      return xaUqEval(tst, (al_truthy(hasb) ? symbolp(tst) : null), env, tdead, uid, cons([sym("cond-tst"), cl, tail(cls), isdef, env, rootuids, accdead, accval], kstk), state);
    }
  }
}

/** Uniqueness checker entry for `case`: borrows bare-symbol keys before branching across arms via `xa-uq-eval-case-cls`. */
export function xaUqEvalCase(args: unknown, env: unknown, dead: unknown, uid: unknown, kstk: unknown, state: unknown): unknown {
  if ((pairp(args) === null)) {
    return xaUqCont(sym("shared"), dead, uid, kstk, state);
  } else {
    const keye = head(args);
    return xaUqEval(keye, symbolp(keye), env, dead, uid, cons([sym("case-key"), tail(args), env], kstk), state);
  }
}

/** Evaluates every `case` clause against the pre-branch `dead` state and joins their consumed sets and ownership values. */
export function xaUqEvalCaseCls(cls: unknown, hasdef: unknown, predead: unknown, accdead: unknown, accval: unknown, env: unknown, uid: unknown, kstk: unknown, state: unknown): unknown {
  if ((cls === null)) {
    const fdead = ((accdead === null) ? predead : (al_truthy(hasdef) ? accdead : xaUqDeadJoin(tail(predead), tail(predead), accdead)));
    const fval = ((accdead === null) ? sym("shared") : (al_truthy(hasdef) ? accval : xaUqJoinVals(accval, sym("shared"))));
    return xaUqCont(fval, fdead, uid, kstk, state);
  } else {
    const cl = head(cls);
    if (((pairp(cl) === null) || (pairp(tail(cl)) === null))) {
      return xaUqEvalCaseCls(tail(cls), hasdef, predead, accdead, accval, env, uid, kstk, state);
    } else {
      const nd = (al_truthy(hasdef) ? hasdef : xaCaseIsDefHeadP(head(cl)));
      return xaUqEvalSeq(tail(cl), env, predead, uid, cons([sym("case-cl"), tail(cls), nd, predead, accdead, accval, env], kstk), state);
    }
  }
}

/**
 * Uniqueness checker step for short-circuiting `and`/`or` (borrowing prefix symbol tests in `and` and
 * joining consumed sets).
 */
export function xaUqEvalAndor(isand: unknown, args: unknown, borrowP: unknown, env: unknown, dead: unknown, uid: unknown, kstk: unknown, state: unknown): unknown {
  if ((args === null)) {
    return xaUqCont(sym("shared"), dead, uid, kstk, state);
  } else if ((tail(args) === null)) {
    return xaUqEval(head(args), (al_truthy(isand) ? borrowP : null), env, dead, uid, kstk, state);
  } else {
    const e0 = head(args);
    return xaUqEval(e0, (al_truthy(isand) ? symbolp(e0) : null), env, dead, uid, cons([sym("andor"), isand, tail(args), (al_truthy(isand) ? borrowP : null), env], kstk), state);
  }
}

/** Enforces `with-arena` outer-mutation bans and rejects assigning to `!unique` variables in `__xa_setq`. */
export function xaUqEvalSetq(args: unknown, env: unknown, dead: unknown, uid: unknown, kstk: unknown, state: unknown): unknown {
  if ((pairp(args) === null)) {
    return xaUqCont(sym("shared"), dead, uid, kstk, state);
  } else {
    const v = head(args);
    if (symbolp(v)) {
      const vn = al_str(v);
      const hit = xaAvlGet(vn, xaUqEnvVars(env));
      if (((xaUqEnvAdepth(env) > 0n) && ((hit === null) || (nth(2n, tail(hit)) < xaUqEnvAdepth(env))))) {
        throw new Error("with-arena forbids mutating outer/global state");
      } else if (((!(hit === null)) && (!(nth(0n, tail(hit)) === null)))) {
        throw new Error(("Uniqueness error: cannot assign to unique variable " + vn));
      } else if (pairp(tail(args))) {
        return xaUqEval(nth(1n, args), null, env, dead, uid, cons([sym("drop-shared"), env], kstk), state);
      } else {
        return xaUqCont(sym("shared"), dead, uid, kstk, state);
      }
    } else if (pairp(tail(args))) {
      return xaUqEval(nth(1n, args), null, env, dead, uid, cons([sym("drop-shared"), env], kstk), state);
    } else {
      return xaUqCont(sym("shared"), dead, uid, kstk, state);
    }
  }
}

/** Evaluates call arguments left-to-right in the uniqueness checker, validating each `!T` parameter slot via `call-arg`. */
export function xaUqEvalFnArgs(args: unknown, idx: unknown, pu: unknown, fname: unknown, env: unknown, dead: unknown, uid: unknown, kstk: unknown, state: unknown): unknown {
  if ((args === null)) {
    return xaUqCont(sym("shared"), dead, uid, kstk, state);
  } else {
    const pt = ((pu === null) ? null : head(pu));
    const rpu = ((pu === null) ? null : tail(pu));
    return xaUqEval(head(args), null, env, dead, uid, cons([sym("call-arg"), pt, tail(args), (idx + 1n), rpu, fname, env], kstk), state);
  }
}

/** Collects `(vuid . var-name)` pairs for every bare-symbol `!T` argument borrowed by a call so sibling args cannot consume them. */
export function xaUqCollectRoBorrows(args: unknown, env: unknown, acc: unknown): unknown {
  if ((args === null)) {
    return acc;
  } else {
    const a0 = head(args);
    if (symbolp(a0)) {
      const nm = al_str(a0);
      const hit = xaAvlGet(nm, xaUqEnvVars(env));
      if (((!(hit === null)) && (!(nth(0n, tail(hit)) === null)))) {
        return xaUqCollectRoBorrows(tail(args), env, cons(cons(nth(3n, tail(hit)), nm), acc));
      } else {
        return xaUqCollectRoBorrows(tail(args), env, acc);
      }
    } else {
      return xaUqCollectRoBorrows(tail(args), env, acc);
    }
  }
}

/** Verifies that no `!T` variable borrowed by an earlier argument of a call was consumed by a later sibling argument. */
export function xaUqCheckBorrows(borrows: unknown, dead: unknown): unknown {
  if ((borrows === null)) {
    return true;
  } else {
    const b = head(borrows);
    if (al_truthy(xaUqDeadHasP(head(b), dead))) {
      throw new Error(("Uniqueness error: cannot consume borrowed unique variable " + (tail(b) + " in sibling argument")));
    } else {
      return xaUqCheckBorrows(tail(borrows), dead);
    }
  }
}

/** Evaluates read-only builtin arguments, borrowing bare-symbol `!T` variables while rejecting consumption in sibling args. */
export function xaUqEvalRoArgsLoop(args: unknown, env: unknown, dead: unknown, uid: unknown, kstk: unknown, state: unknown): unknown {
  if ((args === null)) {
    return xaUqCont(sym("shared"), dead, uid, kstk, state);
  } else {
    const a0 = head(args);
    return xaUqEval(a0, symbolp(a0), env, dead, uid, cons([sym("ro-arg"), tail(args), env], kstk), state);
  }
}

/** Entry point for read-only builtin argument evaluation that guards all borrowed `!T` symbols against sibling consumption. */
export function xaUqEvalRoArgs(args: unknown, env: unknown, dead: unknown, uid: unknown, kstk: unknown, state: unknown): unknown {
  const bs = xaUqCollectRoBorrows(args, env, null);
  return xaUqEvalRoArgsLoop(args, env, dead, uid, ((bs === null) ? kstk : cons([sym("chk-borrows"), bs], kstk)), state);
}

/**
 * Call dispatcher for the uniqueness checker handling parallel ops, user fns with `!T` params/returns,
 * read-only borrows, updaters, and fresh constructors.
 */
export function xaUqEvalCall(hn: unknown, args: unknown, borrowP: unknown, env: unknown, dead: unknown, uid: unknown, kstk: unknown, state: unknown): unknown {
  if (al_equal(hn, "__xa_par_vec")) {
    return xaUqEvalFnArgs(args, 0n, null, null, env, dead, uid, cons([sym("ret-fresh"), "vec"], kstk), state);
  } else if (al_equal(hn, "__xa_par_ref")) {
    if (al_equal(xaListLen(args), 2n)) {
      return xaUqEvalRoArgs(args, env, dead, uid, kstk, state);
    } else {
      return xaUqEvalFnArgs(args, 0n, null, null, env, dead, uid, cons([sym("ret-shared")], kstk), state);
    }
  } else if ((al_equal(hn, "__xa_par_run") || al_equal(hn, "__xa_future"))) {
    return xaUqEvalFnArgs(args, 0n, null, null, env, dead, uid, cons([sym("ret-shared")], kstk), state);
  } else {
    const isBi = xaBiAliasP(hn);
    const bhn = (al_truthy(isBi) ? xaBiName(hn) : hn);
    const vars = xaUqEnvVars(env);
    const funs = nth(0n, state);
    if (((isBi === null) && (!(xaSbHasP(hn, vars) === null)))) {
      const _chk = xaUqSymReadableEnt(hn, null, env, dead);
      return xaUqEvalFnArgs(args, 0n, null, null, env, dead, uid, cons([sym("ret-shared")], kstk), state);
    } else {
      const stypes = xaNthSafe(4n, state);
      if (((al_equal(bhn, "map-get-or") || al_equal(bhn, "get-or") || al_equal(bhn, "vec-get-or")) &&
        al_equal(xaListLen(args), 3n) &&
        (al_truthy(isBi) || (stypes === null) || (xaSbGetVal((" ?user_std:" + bhn), stypes) === null)))) {
        const roPair = [nth(0n, args), nth(1n, args)];
        const bs = xaUqCollectRoBorrows(roPair, env, null);
        const k1 = cons([sym("ret-shared")], kstk);
        const k2 = ((bs === null) ? k1 : cons([sym("chk-borrows"), bs], k1));
        return xaUqEvalRoArgsLoop(roPair, env, dead, uid, cons([sym("call-arg"), null, [nth(2n, args)], 2n, null, bhn, env], k2), state);
      } else {
        const frec = (
          al_truthy(isBi)
            ? null
            : (() => {
              const fh0 = xaSbGetVal(hn, funs);
              if ((fh0 === null)) {
                return xaSbGetVal(stringDowncase(hn), funs);
              } else {
                return fh0;
              }
            })()
        );
        if ((!(frec === null))) {
          const utbl = nth(1n, state);
          const uhit = xaUqUtblGet(hn, utbl);
          const pu = (((uhit === null) || (tail(uhit) === null)) ? null : head(tail(uhit)));
          const ru = (((uhit === null) || (tail(uhit) === null)) ? null : tail(tail(uhit)));
          return xaUqEvalFnArgs(args, 0n, pu, hn, env, dead, uid, cons([sym("ret-fn"), ru], kstk), state);
        } else {
          const argc = xaListLen(args);
          if ((al_equal(bhn, "error") || al_equal(bhn, "__xa_contract_fail"))) {
            return xaUqEvalFnArgs(args, 0n, null, null, env, dead, uid, cons([sym("ret-err")], kstk), state);
          } else if (((al_equal(argc, 1n) && al_truthy(xaUqRo1argP(bhn))) ||
            (al_equal(argc, 2n) && al_truthy(xaUqRo2argP(bhn))) ||
            (al_equal(argc, 3n) &&
              al_truthy(xaStrIn(bhn, "u8-vec-find", "__xa_raw_f64_struct_p", "__xa_raw_i64_struct_p"))))) {
            return xaUqEvalRoArgs(args, env, dead, uid, kstk, state);
          } else {
            const tidx = xaUqUpdTargetIdx(bhn, argc);
            if ((tidx >= 0n)) {
              return xaUqEvalUpd(bhn, args, argc, tidx, env, dead, uid, kstk, state);
            } else {
              const fprod = xaUqFreshProdType(bhn, argc);
              if ((!(fprod === null))) {
                if (al_truthy(xaUqFreshRoP(bhn, argc))) {
                  return xaUqEvalRoArgs(args, env, dead, uid, cons([sym("ret-fresh"), fprod], kstk), state);
                } else {
                  return xaUqEvalFnArgs(args, 0n, null, null, env, dead, uid, cons([sym("ret-fresh"), fprod], kstk), state);
                }
              } else {
                const _qchk = (
                  ((al_equal(bhn, "funcall") || al_equal(bhn, "apply")) && pairp(args))
                    ? xaUqChkQuoteFn(head(args), env, state)
                    : true
                );
                return xaUqEvalFnArgs(args, 0n, null, null, env, dead, uid, cons([sym("ret-shared")], kstk), state);
              }
            }
          }
        }
      }
    }
  }
}

/**
 * Evaluates in-place container updaters (`*-vec-set`, `f64-vec-axpy`, `map-put`, `map-del`, `put`),
 * consuming the target and propagating `'ufresh`.
 */
export function xaUqEvalUpd(hn: unknown, args: unknown, argc: unknown, tidx: unknown, env: unknown, dead: unknown, uid: unknown, kstk: unknown, state: unknown): unknown {
  const targ = nth(tidx, args);
  if (symbolp(targ)) {
    const _fchk = xaUqChkFnVal(targ, env, state);
    const _alive = xaUqSymReadableEnt(al_str(targ), null, env, dead);
    if (al_equal(hn, "f64-vec-axpy")) {
      return xaUqEval(nth(0n, args), null, env, dead, uid, cons([sym("upd-sym-axpy"), targ, nth(1n, args), env], kstk), state);
    } else {
      return xaUqEvalFnArgs(tail(args), 0n, null, null, env, dead, uid, cons([sym("upd-sym-finish"), hn, targ, env], kstk), state);
    }
  } else if (al_equal(hn, "f64-vec-axpy")) {
    return xaUqEval(nth(0n, args), null, env, dead, uid, cons([sym("upd-cmpd-axpy"), nth(1n, args), nth(2n, args), env], kstk), state);
  } else {
    return xaUqEval(head(args), null, env, dead, uid, cons([sym("upd-cmpd-target"), hn, tail(args), env], kstk), state);
  }
}

/**
 * Primary continuation handler for `xa-uq-eval` managing sequences, `__xa_uniq` casts, `let`/`let*`,
 * `mv-let`, `lambda`, and loops.
 */
export function xaUqCont(val: unknown, dead: unknown, uid: unknown, kstk: unknown, state: unknown): unknown {
  if ((kstk === null)) {
    return [val, dead, uid];
  } else {
    const fr = head(kstk);
    const rem = tail(kstk);
    const kind = head(fr);
    if (al_eq(kind, sym("seq"))) {
      const c = xaUqConsumeAny(val, nth(2n, fr), dead, nth(3n, state));
      return xaUqEvalSeq(nth(1n, fr), nth(2n, fr), tail(c), uid, rem, state);
    } else if (al_eq(kind, sym("uniq-cast"))) {
      const ubase = nth(1n, fr);
      const msg = ("Uniqueness error: non-unique value bound to !" + ubase);
      const c = xaUqConsumeToUniq(val, ubase, msg, nth(2n, fr), dead);
      return xaUqCont(head(c), tail(c), uid, rem, state);
    } else if (al_eq(kind, sym("let-bnd"))) {
      const b0 = nth(1n, fr);
      const done = nth(2n, fr);
      const btodo = nth(3n, fr);
      const body = nth(4n, fr);
      const env = nth(5n, fr);
      const c = xaUqConsumeAny(val, env, dead, nth(3n, state));
      const vn = al_str(xaMacBndVar(b0));
      const rhs = nth(1n, b0);
      const isuniq = (pairp(rhs) && (symbolp(head(rhs)) && al_equal(al_str(head(rhs)), "__xa_uniq")));
      const ubase = (al_truthy(isuniq) ? head(tail(rhs)) : null);
      const ndone = cons([vn, ubase], done);
      if ((btodo === null)) {
        const pr = xaUqBindLetList(reverse(ndone), xaUqEnvVars(env), xaUqEnvLdepth(env), xaUqEnvAdepth(env), uid);
        return xaUqEvalSeq(body, xaUqEnvSetVars(env, head(pr)), tail(c), tail(pr), rem, state);
      } else {
        const bn = head(btodo);
        return xaUqEval(nth(1n, bn), null, env, tail(c), uid, cons([sym("let-bnd"), bn, ndone, tail(btodo), body, env], rem), state);
      }
    } else if (al_eq(kind, sym("letstar-bnd"))) {
      const b0 = nth(1n, fr);
      const btodo = nth(2n, fr);
      const body = nth(3n, fr);
      const env = nth(4n, fr);
      const c = xaUqConsumeAny(val, env, dead, nth(3n, state));
      const vn = al_str(xaMacBndVar(b0));
      const rhs = nth(1n, b0);
      const ubase = (
        (pairp(rhs) && symbolp(head(rhs)) && al_equal(al_str(head(rhs)), "__xa_uniq"))
          ? head(tail(rhs))
          : null
      );
      const ent = [ubase, xaUqEnvLdepth(env), xaUqEnvAdepth(env), uid];
      const nenv = xaUqEnvSetVars(env, xaAvlPut(vn, ent, xaUqEnvVars(env)));
      return xaUqEvalLetstar(btodo, body, nenv, tail(c), (uid + 1n), rem, state);
    } else if (al_eq(kind, sym("mvlet"))) {
      const env = nth(3n, fr);
      const c = xaUqConsumeAny(val, env, dead, nth(3n, state));
      const pnames = xaPureParamNames(nth(1n, fr), null);
      const pr = xaUqBindSharedList(pnames, xaUqEnvVars(env), xaUqEnvLdepth(env), xaUqEnvAdepth(env), uid);
      return xaUqEvalSeq(nth(2n, fr), xaUqEnvSetVars(env, head(pr)), tail(c), tail(pr), rem, state);
    } else if (al_eq(kind, sym("lambda-done"))) {
      return xaUqCont(sym("shared"), dead, uid, rem, state);
    } else if (al_eq(kind, sym("while-body"))) {
      const wenv = nth(2n, fr);
      const c = xaUqConsumeAny(val, wenv, dead, nth(3n, state));
      return xaUqEvalSeq(nth(1n, fr), wenv, tail(c), uid, cons([sym("drop-shared"), wenv], rem), state);
    } else if (al_eq(kind, sym("drop-shared"))) {
      const c = xaUqConsumeAny(val, nth(1n, fr), dead, nth(3n, state));
      return xaUqCont(sym("shared"), tail(c), uid, rem, state);
    } else {
      return xaUqCont2(kind, fr, val, dead, uid, rem, state);
    }
  }
}

/**
 * Branch continuation handler for `xa-uq-eval` joining consumed uid sets and ownership tokens across `if`,
 * `cond`, and `case` arms.
 */
export function xaUqCont2(kind: unknown, fr: unknown, val: unknown, dead: unknown, uid: unknown, rem: unknown, state: unknown): unknown {
  if (al_eq(kind, sym("if-thn"))) {
    const env = nth(4n, fr);
    const c = xaUqConsumeAny(val, env, dead, nth(3n, state));
    const predead = tail(c);
    return xaUqEval(nth(1n, fr), null, env, predead, uid, cons([sym("if-els"), nth(2n, fr), nth(3n, fr), predead, env], rem), state);
  } else if (al_eq(kind, sym("if-els"))) {
    const env = nth(4n, fr);
    const c = xaUqConsumeAny(val, env, dead, nth(3n, state));
    const predead = nth(3n, fr);
    if (al_truthy(nth(2n, fr))) {
      return xaUqEval(nth(1n, fr), null, env, predead, uid, cons([sym("if-done"), head(c), tail(c), predead, env], rem), state);
    } else {
      return xaUqCont(xaUqJoinVals(head(c), sym("shared")), tail(c), uid, rem, state);
    }
  } else if (al_eq(kind, sym("if-done"))) {
    const env = nth(4n, fr);
    const c = xaUqConsumeAny(val, env, dead, nth(3n, state));
    const predead = nth(3n, fr);
    const jdead = xaUqDeadJoin(tail(tail(c)), tail(predead), nth(2n, fr));
    return xaUqCont(xaUqJoinVals(nth(1n, fr), head(c)), jdead, uid, rem, state);
  } else if (al_eq(kind, sym("cond-tst"))) {
    const cl = nth(1n, fr);
    const rest = nth(2n, fr);
    const isdef = nth(3n, fr);
    const env = nth(4n, fr);
    const rootuids = nth(5n, fr);
    const accdead = nth(6n, fr);
    const accval = nth(7n, fr);
    const hasb = pairp(tail(cl));
    const ctst = (al_truthy(hasb) ? cons(val, dead) : xaUqConsumeAny(val, env, dead, nth(3n, state)));
    const ntdead = tail(ctst);
    if (al_truthy(hasb)) {
      return xaUqEvalSeq(tail(cl), env, ntdead, uid, cons([sym("cond-arm"), rest, isdef, ntdead, rootuids, accdead, accval, env], rem), state);
    } else {
      const naccdead = ((accdead === null) ? ntdead : xaUqDeadJoin(tail(ntdead), rootuids, accdead));
      const naccval = ((accdead === null) ? sym("shared") : xaUqJoinVals(accval, sym("shared")));
      return xaUqEvalCond(rest, env, ntdead, rootuids, naccdead, naccval, uid, rem, state);
    }
  } else if (al_eq(kind, sym("cond-arm"))) {
    const rest = nth(1n, fr);
    const isdef = nth(2n, fr);
    const ntdead = nth(3n, fr);
    const rootuids = nth(4n, fr);
    const accdead = nth(5n, fr);
    const accval = nth(6n, fr);
    const env = nth(7n, fr);
    const c = xaUqConsumeAny(val, env, dead, nth(3n, state));
    const naccdead = ((accdead === null) ? tail(c) : xaUqDeadJoin(tail(tail(c)), rootuids, accdead));
    const naccval = ((accdead === null) ? head(c) : xaUqJoinVals(accval, head(c)));
    if (al_truthy(isdef)) {
      const fdead = xaUqDeadJoin(tail(ntdead), rootuids, naccdead);
      return xaUqCont(naccval, fdead, uid, rem, state);
    } else {
      return xaUqEvalCond(rest, env, ntdead, rootuids, naccdead, naccval, uid, rem, state);
    }
  } else if (al_eq(kind, sym("case-key"))) {
    const env = nth(2n, fr);
    const c = xaUqConsumeAny(val, env, dead, nth(3n, state));
    return xaUqEvalCaseCls(nth(1n, fr), null, tail(c), null, sym("err"), env, uid, rem, state);
  } else if (al_eq(kind, sym("case-cl"))) {
    const env = nth(6n, fr);
    const c = xaUqConsumeAny(val, env, dead, nth(3n, state));
    const predead = nth(3n, fr);
    const accdead = nth(4n, fr);
    const accval = nth(5n, fr);
    const naccdead = ((accdead === null) ? tail(c) : xaUqDeadJoin(tail(tail(c)), tail(predead), accdead));
    const naccval = ((accdead === null) ? head(c) : xaUqJoinVals(accval, head(c)));
    return xaUqEvalCaseCls(nth(1n, fr), nth(2n, fr), predead, naccdead, naccval, env, uid, rem, state);
  } else {
    return xaUqCont3(kind, fr, val, dead, uid, rem, state);
  }
}

/**
 * Call/short-circuit continuation handler for `xa-uq-eval` managing `and`/`or`, `!T` call arguments,
 * borrows, and return-ownership frames.
 */
export function xaUqCont3(kind: unknown, fr: unknown, val: unknown, dead: unknown, uid: unknown, rem: unknown, state: unknown): unknown {
  if (al_eq(kind, sym("andor"))) {
    const isand = nth(1n, fr);
    const rest = nth(2n, fr);
    const borrowP = nth(3n, fr);
    const env = nth(4n, fr);
    const c = (al_truthy(isand) ? cons(val, dead) : xaUqConsumeAny(val, env, dead, nth(3n, state)));
    if ((tail(rest) === null)) {
      return xaUqEval(head(rest), borrowP, env, tail(c), uid, (al_truthy(borrowP) ? rem : cons([sym("drop-shared"), env], rem)), state);
    } else {
      return xaUqEvalAndor(isand, rest, borrowP, env, tail(c), uid, rem, state);
    }
  } else if (al_eq(kind, sym("call-arg"))) {
    const pt = nth(1n, fr);
    const rest = nth(2n, fr);
    const idx = nth(3n, fr);
    const rpu = nth(4n, fr);
    const fname = nth(5n, fr);
    const env = nth(6n, fr);
    const c = (
      (pt === null)
        ? xaUqConsumeAny(val, env, dead, nth(3n, state))
        : (() => {
          const emsg = (
            al_equal(pt, "!any")
              ? ("Uniqueness error: non-unique value passed to !T param of " + fname)
              : ("Uniqueness error: non-unique value passed to !param of " + (fname + (" (expected !" + (pt + ")"))))
          );
          return xaUqConsumeToUniq(val, pt, emsg, env, dead);
        })()
    );
    return xaUqEvalFnArgs(rest, idx, rpu, fname, env, tail(c), uid, rem, state);
  } else if (al_eq(kind, sym("ro-arg"))) {
    const rest = nth(1n, fr);
    const env = nth(2n, fr);
    const c = xaUqConsumeAny(val, env, dead, nth(3n, state));
    return xaUqEvalRoArgsLoop(rest, env, tail(c), uid, rem, state);
  } else if (al_eq(kind, sym("chk-borrows"))) {
    const _ok = xaUqCheckBorrows(nth(1n, fr), dead);
    return xaUqCont(val, dead, uid, rem, state);
  } else if (al_eq(kind, sym("ret-shared"))) {
    return xaUqCont(sym("shared"), dead, uid, rem, state);
  } else if (al_eq(kind, sym("ret-err"))) {
    return xaUqCont(sym("err"), dead, uid, rem, state);
  } else if (al_eq(kind, sym("ret-fresh"))) {
    return xaUqCont([sym("ufresh"), nth(1n, fr)], dead, uid, rem, state);
  } else if (al_eq(kind, sym("ret-fn"))) {
    const ru = nth(1n, fr);
    return xaUqCont(((ru === null) ? sym("shared") : [sym("ufresh"), ru]), dead, uid, rem, state);
  } else {
    return xaUqCont4(kind, fr, val, dead, uid, rem, state);
  }
}

/**
 * Updater continuation handler for `xa-uq-eval` completing symbol and compound-target `f64-vec-axpy` and
 * `*-set`/`put` ownership transfers.
 */
export function xaUqCont4(kind: unknown, fr: unknown, val: unknown, dead: unknown, uid: unknown, rem: unknown, state: unknown): unknown {
  if (al_eq(kind, sym("upd-sym-axpy"))) {
    const targ = nth(1n, fr);
    const a1 = nth(2n, fr);
    const env = nth(3n, fr);
    const c = xaUqConsumeAny(val, env, dead, nth(3n, state));
    return xaUqEval(a1, symbolp(a1), env, tail(c), uid, cons([sym("upd-sym-finish"), "f64-vec-axpy", targ, env], rem), state);
  } else if (al_eq(kind, sym("upd-sym-finish"))) {
    const hn = nth(1n, fr);
    const targ = nth(2n, fr);
    const env = nth(3n, fr);
    const cs = (
      al_equal(hn, "f64-vec-axpy")
        ? cons(val, dead)
        : xaUqConsumeAny(val, env, dead, nth(3n, state))
    );
    const c1 = xaUqSymReadableEnt(al_str(targ), null, env, tail(cs));
    if ((pairp(c1) && al_eq(head(c1), sym("uvar")))) {
      const cu = xaUqConsumeAny(c1, env, tail(cs), nth(3n, state));
      return xaUqCont([sym("ufresh"), xaUqUpdResultBase(hn, nth(1n, c1))], tail(cu), uid, rem, state);
    } else {
      return xaUqCont(sym("shared"), tail(cs), uid, rem, state);
    }
  } else if (al_eq(kind, sym("upd-cmpd-axpy"))) {
    const a1 = nth(1n, fr);
    const a2 = nth(2n, fr);
    const env = nth(3n, fr);
    const c = xaUqConsumeAny(val, env, dead, nth(3n, state));
    const bs = xaUqCollectRoBorrows([a1], env, null);
    return xaUqEval(a1, symbolp(a1), env, tail(c), uid, cons([sym("upd-cmpd-axpy2"), a2, env, bs], rem), state);
  } else if (al_eq(kind, sym("upd-cmpd-axpy2"))) {
    const env = nth(2n, fr);
    const bs = nth(3n, fr);
    const c = xaUqConsumeAny(val, env, dead, nth(3n, state));
    const k3 = cons([sym("upd-cmpd-axpy3"), env], rem);
    return xaUqEval(nth(1n, fr), null, env, tail(c), uid, ((bs === null) ? k3 : cons([sym("chk-borrows"), bs], k3)), state);
  } else if (al_eq(kind, sym("upd-cmpd-axpy3"))) {
    const env = nth(1n, fr);
    const c = xaUqConsumeAny(val, env, dead, nth(3n, state));
    const wasu = (pairp(head(c)) && al_eq(head(head(c)), sym("ufresh")));
    return xaUqCont((al_truthy(wasu) ? [sym("ufresh"), "f64-vec"] : sym("shared")), tail(c), uid, rem, state);
  } else if (al_eq(kind, sym("upd-cmpd-target"))) {
    const hn = nth(1n, fr);
    const rest = nth(2n, fr);
    const env = nth(3n, fr);
    const c = xaUqConsumeAny(val, env, dead, nth(3n, state));
    const v0 = head(c);
    const resbase = ((pairp(v0) && al_eq(head(v0), sym("ufresh"))) ? xaUqUpdResultBase(hn, nth(1n, v0)) : null);
    return xaUqEvalFnArgs(rest, 0n, null, null, env, tail(c), uid, cons([sym("upd-cmpd-done"), resbase], rem), state);
  } else {
    const resbase = nth(1n, fr);
    return xaUqCont(((resbase === null) ? sym("shared") : [sym("ufresh"), resbase]), dead, uid, rem, state);
  }
}

/** Binds all parallel `let` variables (shared or `!T`) into `vars` with fresh monotonic uids. */
export function xaUqBindLetList(pairs: unknown, vars: unknown, ld: unknown, ad: unknown, uid: unknown): unknown {
  if ((pairs === null)) {
    return cons(vars, uid);
  } else {
    const p = head(pairs);
    const vn = nth(0n, p);
    const ub = nth(1n, p);
    const ent = [ub, ld, ad, uid];
    return xaUqBindLetList(tail(pairs), xaAvlPut(vn, ent, vars), ld, ad, (uid + 1n));
  }
}

/** Checks whether a function name in `utbl` declares at least one `!unique` parameter. */
export function xaUqFnHasUparamP(nm: unknown, utbl: unknown): unknown {
  const uhit = xaUqUtblGet(nm, utbl);
  return (
    (!(uhit === null))
      ? ((!(tail(uhit) === null)) ? xaUqAnyNonnullP(head(tail(uhit))) : null)
      : null
  );
}

/** Inserts `nm` and its lowercased spelling into the `(sym-map . low-map)` lookup pair for `!unique`-param functions. */
export function xaUqUpsetAdd(nm: unknown, sm: unknown, lm: unknown): unknown {
  const low = stringDowncase(nm);
  const sm1 = mapPut(sm, stringToSymbol(nm), true);
  const sm2 = (al_equal(low, nm) ? sm1 : mapPut(sm1, stringToSymbol(low), true));
  return cons(sm2, mapPut(lm, low, true));
}

/** Builds the `(sym-map . low-map)` pair from an explicit list of candidate `!unique`-param function names. */
export function xaUqUpsetFromList(fns: unknown, utbl: unknown, sm: unknown, lm: unknown): unknown {
  if ((fns === null)) {
    if ((al_len(sm) === 0n)) {
      return null;
    } else {
      return cons(sm, lm);
    }
  } else {
    const fn = head(fns);
    if (al_truthy(xaUqFnHasUparamP(fn, utbl))) {
      const pr = xaUqUpsetAdd(fn, sm, lm);
      return xaUqUpsetFromList(tail(fns), utbl, head(pr), tail(pr));
    } else {
      return xaUqUpsetFromList(tail(fns), utbl, sm, lm);
    }
  }
}

/** Fallback builder scanning all non-metadata keys of `utbl` for `!unique`-param functions. */
export function xaUqUpsetFromKeys(ks: unknown, utbl: unknown, sm: unknown, lm: unknown): unknown {
  if ((ks === null)) {
    if ((al_len(sm) === 0n)) {
      return null;
    } else {
      return cons(sm, lm);
    }
  } else {
    const k = head(ks);
    if ((stringp(k) &&
      (!((al_len(k) >= 2n) && al_truthy(stringEqAt(k, 0n, " ?")))) &&
      al_truthy(xaUqFnHasUparamP(k, utbl)))) {
      const pr = xaUqUpsetAdd(k, sm, lm);
      return xaUqUpsetFromKeys(tail(ks), utbl, head(pr), tail(pr));
    } else {
      return xaUqUpsetFromKeys(tail(ks), utbl, sm, lm);
    }
  }
}

/** Builds the module's `(sym-map . low-map)` of `!unique`-param functions (or `nil` when none exist). */
export function xaUqBuildUpset(utbl: unknown): unknown {
  if ((utbl === null)) {
    return null;
  } else if (al_truthy(xaSbHasP(" ?saw_fnmeta", utbl))) {
    return xaUqUpsetFromList(xaSbGetVal(" ?uq_pfns", utbl), utbl, new Map(), new Map());
  } else {
    return xaUqUpsetFromKeys(mapKeys(utbl), utbl, new Map(), new Map());
  }
}

/** Tests whether symbol `a` matches any `!unique`-param function name (exact or case-folded). */
export function xaUqSymInUpsetP(a: unknown, sm: unknown, lm: unknown): unknown {
  if (sm.has(a)) {
    return true;
  } else {
    const s = al_str(a);
    const n = al_len(s);
    return (al_truthy(xaStrHasUpperP(s, 0n, n)) ? al_bool(lm.has(stringDowncase(s))) : null);
  }
}

/** Spine-walking step testing whether any symbol in a non-datum expression list mentions a `!unique`-param function. */
export function xaUqMentionsSpine(e: unknown, stk: unknown, sm: unknown, lm: unknown): unknown {
  if (pairp(e)) {
    const a = head(e);
    if (pairp(a)) {
      return xaUqMentionsSpine(tail(e), cons(a, stk), sm, lm);
    } else if (symbolp(a)) {
      if (al_truthy(xaUqSymInUpsetP(a, sm, lm))) {
        return true;
      } else {
        return xaUqMentionsSpine(tail(e), stk, sm, lm);
      }
    } else {
      return xaUqMentionsSpine(tail(e), stk, sm, lm);
    }
  } else if ((symbolp(e) && al_truthy(xaUqSymInUpsetP(e, sm, lm)))) {
    return true;
  } else {
    return xaUqMentionsLoop(stk, sm, lm);
  }
}

/** Explicit-stack scan testing whether an expression list mentions any `!unique`-param function (including `(quote f)`). */
export function xaUqMentionsLoop(stk: unknown, sm: unknown, lm: unknown): unknown {
  if ((stk === null)) {
    return null;
  } else {
    const e = head(stk);
    if ((pairp(e) === null)) {
      if ((symbolp(e) && al_truthy(xaUqSymInUpsetP(e, sm, lm)))) {
        return true;
      } else {
        return xaUqMentionsLoop(tail(stk), sm, lm);
      }
    } else if (al_eq(head(e), sym("quote"))) {
      if ((pairp(tail(e)) && symbolp(head(tail(e))) && al_truthy(xaUqSymInUpsetP(head(tail(e)), sm, lm)))) {
        return true;
      } else {
        return xaUqMentionsLoop(tail(stk), sm, lm);
      }
    } else if (al_eq(head(e), sym("__xa_vec_lit"))) {
      return xaUqMentionsLoop(tail(stk), sm, lm);
    } else {
      return xaUqMentionsSpine(e, tail(stk), sm, lm);
    }
  }
}

/**
 * Runs affine/linear uniqueness and `with-arena` purity checking on a slice of function names, skipping functions
 * proven free of `!unique` signatures, `with-arena`/`__xa_uniq`/unique lambdas, and `!unique`-param references.
 */
export function xaUqCheckFunsFast(names: unknown, funs: unknown, utbl: unknown, globs: unknown, stypes: unknown, sawHasu: unknown, hasuMap: unknown, upset: unknown): unknown {
  if ((names === null)) {
    return true;
  } else {
    const fn = head(names);
    const frec = xaSbGetVal(fn, funs);
    if (((frec === null) || (nth(3n, frec) === null))) {
      return xaUqCheckFunsFast(tail(names), funs, utbl, globs, stypes, sawHasu, hasuMap, upset);
    } else {
      const params = nth(2n, frec);
      const body = nth(3n, frec);
      const uhit = xaUqUtblGet(fn, utbl);
      const pu = (((uhit === null) || (tail(uhit) === null)) ? null : head(tail(uhit)));
      const ru = (((uhit === null) || (tail(uhit) === null)) ? null : tail(tail(uhit)));
      const need = (
        (!(pu === null))
          ? true
          : (
            (!(ru === null))
              ? true
              : al_or(
                (
                  al_truthy(sawHasu)
                    ? (al_bool((!(hasuMap === null))) && al_bool(hasuMap.has(fn)))
                    : xaUqScanExprsP(body)
                ),
                () => ((!(upset === null)) ? xaUqMentionsLoop(body, head(upset), tail(upset)) : null)
              )
          )
      );
      if ((need === null)) {
        return xaUqCheckFunsFast(tail(names), funs, utbl, globs, stypes, sawHasu, hasuMap, upset);
      } else {
        const bp = xaUqBindParams(params, pu, null, 1n);
        const env0 = [head(bp), 0n, 0n, 0n];
        const res = xaUqEvalSeq(body, env0, cons(null, null), tail(bp), null, [funs, utbl, globs, fn, stypes]);
        const _rchk = (
          (ru === null)
            ? true
            : xaUqConsumeToUniq(nth(0n, res), ru, ("Uniqueness error in " + (fn + (": return must be unique !" + ru))), env0, nth(1n, res))
        );
        return xaUqCheckFunsFast(tail(names), funs, utbl, globs, stypes, sawHasu, hasuMap, upset);
      }
    }
  }
}

/** `pmap-vec` worker entry checking uniqueness over one slice of functions (returns `t` or raises on first error). */
export function xaUqCheckChunkWorker(task: unknown): unknown {
  return xaUqCheckFunsFast(al_at(task, 0n), al_at(task, 1n), al_at(task, 2n), al_at(task, 3n), al_at(task, 4n), al_at(task, 5n), al_at(task, 6n), al_at(task, 7n));
}

/** Builds the vector of chunk tasks for parallel `xa-uq-check-funs-par`. */
export function xaUqMkCheckTasks(chunks: unknown, funs: unknown, utbl: unknown, globs: unknown, stypes: unknown, sawHasu: unknown, hasuMap: unknown, upset: unknown, acc: unknown): unknown {
  if ((chunks === null)) {
    return xaAirListToVec(reverse(acc));
  } else {
    return xaUqMkCheckTasks(tail(chunks), funs, utbl, globs, stypes, sawHasu, hasuMap, upset, cons([head(chunks), funs, utbl, globs, stypes, sawHasu, hasuMap, upset], acc));
  }
}

/**
 * Runs uniqueness checking across `names`, parallelizing via `pmap-vec` only for large modules (>=1024 non-sandbox
 * functions) so smaller compiles never pay an early multicore promotion barrier.
 */
export function xaUqCheckFunsPar(names: unknown, funs: unknown, utbl: unknown, globs: unknown, stypes: unknown, sb: unknown): unknown {
  const sawHasu = xaSbHasP(" ?saw_uq_hasu", utbl);
  const sawMent = xaSbHasP(" ?saw_uq_mentions", utbl);
  const hasuMap = (al_truthy(sawHasu) ? xaSbGetVal(" ?uq_hasu_funs", utbl) : null);
  const upset = (al_truthy(sawMent) ? null : xaUqBuildUpset(utbl));
  const n = xaListLen(names);
  if (((sb === null) && (!(upset === null)) && (n >= 1024n))) {
    const nw = 8n;
    const chunks = xaO2SplitNamesLoop(names, nw, al_wrap(al_div(n, nw)), al_mod(n, nw), null);
    const tasks = xaUqMkCheckTasks(chunks, funs, utbl, globs, stypes, sawHasu, hasuMap, upset, null);
    const _rv = pmapVec(xaUqCheckChunkWorker, tasks);
    return true;
  } else {
    return xaUqCheckFunsFast(names, funs, utbl, globs, stypes, sawHasu, hasuMap, upset);
  }
}

/**
 * Runs affine/linear uniqueness and `with-arena` purity checking on every function body, verifying `!T`
 * return annotations.
 */
export function xaUqCheckFunsLoop(names: unknown, funs: unknown, utbl: unknown, globs: unknown, stypes: unknown): unknown {
  return xaUqCheckFunsPar(names, funs, utbl, globs, stypes, true);
}

/** Runs affine/linear uniqueness and `with-arena` purity checking across top-level expressions. */
export function xaUqCheckTopsLoop(tops: unknown, funs: unknown, utbl: unknown, globs: unknown, stypes: unknown, dead: unknown, uid: unknown): unknown {
  if ((tops === null)) {
    return true;
  } else {
    const e = head(tops);
    const res = xaUqEval(e, null, [null, 0n, 0n, 0n], dead, uid, null, [funs, utbl, globs, "<top-level>", stypes]);
    const c = xaUqConsumeAny(nth(0n, res), [null, 0n, 0n, 0n], nth(1n, res), "<top-level>");
    return xaUqCheckTopsLoop(tail(tops), funs, utbl, globs, stypes, tail(c), nth(2n, res));
  }
}

/** Decodes an external `.xao2` ` ?xu <fn>` bitmask into a parameter-uniqueness list (`"!any"` for set bits). */
export function xaUqMaskToPu(umask: unknown, idx: unknown, ar: unknown, acc: unknown): unknown {
  if ((idx >= ar)) {
    return reverse(acc);
  } else {
    const isU = ((idx < 60n) ? al_bool((!(al_equal((umask & al_wrap((1n << (idx & 63n)))), 0n)))) : null);
    return xaUqMaskToPu(umask, (idx + 1n), ar, cons((al_truthy(isU) ? "!any" : null), acc));
  }
}

/**
 * Populates `utbl` with external `.xao2` ` ?xu <fn>` uniqueness parameter masks so cross-module calls
 * enforce `!T` ownership.
 */
export function xaUqBuildTblLoop(ks: unknown, globs: unknown, funs: unknown, utbl: unknown): unknown {
  if ((ks === null)) {
    return utbl;
  } else {
    const k = head(ks);
    if (((al_len(k) >= 6n) && al_equal(al_sub(k, 0n, 5n), " ?xu "))) {
      const nm = al_sub(k, 5n, al_len(k));
      const vhit = xaSbGet(k, globs);
      const umask = ((vhit === null) ? 0n : tail(vhit));
      if ((numberp(umask) && (umask > 0n))) {
        const fhit = xaSbGet(nm, funs);
        if (((!(fhit === null)) && (xaSbHasP(nm, utbl) === null))) {
          const ar = nth(1n, tail(fhit));
          if ((ar > 0n)) {
            const pu = xaUqMaskToPu(umask, 0n, ar, null);
            const ut1 = xaSbPut(" ?has_uniq", true, xaSbPut(nm, cons(pu, null), utbl));
            const ut2 = (
              al_truthy(xaSbHasP(" ?saw_fnmeta", ut1))
                ? xaSbPut(" ?uq_pfns", cons(nm, xaSbGetVal(" ?uq_pfns", ut1)), ut1)
                : ut1
            );
            return xaUqBuildTblLoop(tail(ks), globs, funs, ut2);
          } else {
            return xaUqBuildTblLoop(tail(ks), globs, funs, utbl);
          }
        } else {
          return xaUqBuildTblLoop(tail(ks), globs, funs, utbl);
        }
      } else {
        return xaUqBuildTblLoop(tail(ks), globs, funs, utbl);
      }
    } else {
      return xaUqBuildTblLoop(tail(ks), globs, funs, utbl);
    }
  }
}

/** Augments the module's uniqueness table with external `.xao2` uniqueness metadata from `globs`. */
export function xaUqBuildTbl(funs: unknown, utbl: unknown, globs: unknown): unknown {
  if (((globs === null) || al_truthy(xaSbHasP(" ?no_xu", utbl)))) {
    return utbl;
  } else {
    return xaUqBuildTblLoop(mapKeys(globs), globs, funs, utbl);
  }
}

/** Fallback scan checking whether any entry in `utbl` holds a non-nil uniqueness signature. */
export function xaUqUtblAnyNonnilP(ks: unknown, utbl: unknown): unknown {
  if ((ks === null)) {
    return null;
  } else if ((!(xaSbGetVal(head(ks), utbl) === null))) {
    return true;
  } else {
    return xaUqUtblAnyNonnilP(tail(ks), utbl);
  }
}

/** Fast-path check testing whether the module has any `!T`-annotated function signatures. */
export function xaUqUtblNonemptyP(utbl: unknown): unknown {
  if ((utbl === null)) {
    return null;
  } else if ((al_truthy(xaSbHasP(" ?saw_fnmeta", utbl)) || al_truthy(xaSbHasP(" ?saw_uq_scan", utbl)))) {
    return xaSbHasP(" ?has_uniq", utbl);
  } else {
    return xaUqUtblAnyNonnilP(mapKeys(utbl), utbl);
  }
}

/**
 * Checks whether a `lambda` parameter list contains any `!T` uniqueness annotation (which triggers
 * uniqueness checking to reject it).
 */
export function xaUqPsHasUniqP(ps: unknown): unknown {
  if ((pairp(ps) === null)) {
    return null;
  } else {
    const p = head(ps);
    if ((pairp(p) && pairp(tail(p)) && al_truthy(xaTypeIsUniqueP(nth(1n, p))))) {
      return true;
    } else {
      return xaUqPsHasUniqP(tail(ps));
    }
  }
}

/** Fast-path scan detecting whether an expression tree uses `__xa_uniq`, `with-arena`, or `!T` lambda params. */
export function xaUqScanExprsP(stk: unknown): unknown {
  if ((stk === null)) {
    return null;
  } else {
    const e = head(stk);
    const rem = tail(stk);
    if ((pairp(e) === null)) {
      return xaUqScanExprsP(rem);
    } else {
      const hd = head(e);
      const args = tail(e);
      if (symbolp(hd)) {
        const hn = al_str(hd);
        if (al_equal(hn, "with-arena")) {
          return true;
        } else if (al_equal(hn, "__xa_uniq")) {
          if ((pairp(args) && (!(head(args) === null)))) {
            return true;
          } else {
            return xaUqScanExprsP((pairp(tail(args)) ? cons(nth(1n, args), rem) : rem));
          }
        } else if ((al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit"))) {
          return xaUqScanExprsP(rem);
        } else if (al_equal(hn, "lambda")) {
          if ((pairp(args) && al_truthy(xaUqPsHasUniqP(head(args))))) {
            return true;
          } else {
            const lbody = (pairp(args) ? nth(4n, xaParseLambdaHdr(args)) : null);
            return xaUqScanExprsP((pairp(lbody) ? cons(lbody, rem) : rem));
          }
        } else {
          return xaUqScanExprsP((pairp(args) ? cons(args, rem) : rem));
        }
      } else {
        const s1 = (pairp(args) ? cons(args, rem) : rem);
        const s2 = (pairp(hd) ? cons(hd, s1) : s1);
        return xaUqScanExprsP(s2);
      }
    }
  }
}

/** Fast-path scan checking whether any function body in the module requires running the uniqueness/arena checker. */
export function xaUqScanFunsUsesP(names: unknown, funs: unknown): unknown {
  if ((names === null)) {
    return null;
  } else {
    const frec = xaSbGetVal(head(names), funs);
    if (((!(frec === null)) && (!(nth(3n, frec) === null)) && al_truthy(xaUqScanExprsP(nth(3n, frec))))) {
      return true;
    } else {
      return xaUqScanFunsUsesP(tail(names), funs);
    }
  }
}

/**
 * Top-level uniqueness (`!vec`/`!map`/`!*-vec`) and `with-arena` purity verifier, fast-skipping modules
 * with no unique or arena constructs.
 */
export function xaCheckUniqueMod(mod: unknown): unknown {
  "Enforce linear uniqueness (!vec/!map/!*-vec) and with-arena purity across module.";
  const names = xaCmodXcmfunord(mod);
  const funs = xaCmodXcmfuns(mod);
  const globs = xaCmodXcmglobs(mod);
  const utbl = xaUqBuildTbl(funs, xaCmodUtbl(mod), globs);
  const tops = xaCmodXcmtops(mod);
  if (((xaUqUtblNonemptyP(utbl) === null) &&
    al_truthy((
      al_truthy(xaSbHasP(" ?saw_uq_scan", utbl))
        ? al_bool((xaSbHasP(" ?has_uniq_use", utbl) === null))
        : (al_bool((xaUqScanFunsUsesP(names, funs) === null)) && al_bool((xaUqScanExprsP(tops) === null)))
    )))) {
    return mod;
  } else {
    const tt = xaCmodTyptbl(mod);
    const stypes = ((tt === null) ? null : head(tail(tt)));
    const _ok1 = xaUqCheckFunsPar(names, funs, utbl, globs, stypes, xaCmodSandboxP(mod));
    const _ok2 = xaUqCheckTopsLoop(tops, funs, utbl, globs, stypes, cons(null, null), 1n);
    return mod;
  }
}

/** Rest-map entry of a name: `(fixed-count . lambda-p)`, or `nil` when the name is not a variadic callee. */
export function xaRstlGet(nm: unknown, rmap: unknown): unknown {
  const hit = xaSbGet(nm, rmap);
  if ((hit === null)) {
    return null;
  } else {
    return tail(hit);
  }
}

/** Fixed-parameter count of a rest-map entry, or `-1` for a plain or shadowed name. */
export function xaRstlK(ent: unknown): unknown {
  if ((ent === null)) {
    return -1n;
  } else {
    return head(ent);
  }
}

/** Shadows a binder name so a local binding of a variadic function name never packs its call sites. */
export function xaRstlMask(nm: unknown, rmap: unknown): unknown {
  return xaSbPut(nm, cons(-1n, null), rmap);
}

/** Shadows one binder spec (bare `x` or typed `(x T)`) in the rest map. */
export function xaRstlMaskBinder(b: unknown, rmap: unknown): unknown {
  const nm = xaChkBinderName(b);
  if ((nm === null)) {
    return rmap;
  } else {
    return xaRstlMask(al_str(nm), rmap);
  }
}

/** Shadows every binder of a `lambda`, `bind`, or `mv-let` parameter list. */
export function xaRstlMaskBinders(bs: unknown, rmap: unknown): unknown {
  if ((pairp(bs) === null)) {
    return rmap;
  } else {
    return xaRstlMaskBinders(tail(bs), xaRstlMaskBinder(head(bs), rmap));
  }
}

/** Drops the `&rest` marker from a parameter list, leaving the rest binder as the final fixed parameter. */
export function xaRstlStripLoop(ps: unknown, acc: unknown): unknown {
  if ((pairp(ps) === null)) {
    return reverse(acc);
  } else if (al_truthy(xaRestMarkerP(head(ps)))) {
    return xaRstlStripLoop(tail(ps), acc);
  } else {
    return xaRstlStripLoop(tail(ps), cons(head(ps), acc));
  }
}

/** Compiled parameter list of a variadic function or lambda: the `&rest` marker names no slot of its own. */
export function xaRstlStripParams(ps: unknown): unknown {
  if ((xaRestMarkerIdx(ps, 0n) < 0n)) {
    return ps;
  } else {
    return xaRstlStripLoop(ps, null);
  }
}

/** Fixed-parameter count a `(lambda ...)` literal declares before `&rest`, or `-1` when it is not variadic. */
export function xaRstlLamRidx(e: unknown): unknown {
  if ((pairp(e) &&
    al_truthy(xaProperListP(e)) &&
    symbolp(head(e)) &&
    al_equal(stringDowncase(al_str(head(e))), "lambda") &&
    pairp(tail(e)) &&
    al_truthy(xaProperListP(nth(1n, e))))) {
    return xaRestMarkerIdx(nth(1n, e), 0n);
  } else {
    return -1n;
  }
}

/** Builds the rest list of one call site: `nil` for no extra arguments, else a shadow-proof `list` call. */
export function xaRstlPack(xs: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else {
    return cons(sym("__xa_b_list"), xs);
  }
}

/** Splits a call's argument list after the `k` fixed arguments, returning `(fixed . extra)`. */
export function xaRstlSplit(args: unknown, k: unknown, acc: unknown): unknown {
  if (((k <= 0n) || (pairp(args) === null))) {
    return cons(reverse(acc), args);
  } else {
    return xaRstlSplit(tail(args), (k - 1n), cons(head(args), acc));
  }
}

/** Builds `(nth i tmp)` accessors for the fixed arguments an `apply` rest list still has to supply. */
export function xaRstlNths(tmp: unknown, i: unknown, n: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return reverse(acc);
  } else {
    return xaRstlNths(tmp, (i + 1n), n, cons([sym("__xa_b_nth"), i, tmp], acc));
  }
}

/** Builds `(cdr (cdr ... tmp))` dropping the `n` leading elements an `apply` rest list spends on fixed arguments. */
export function xaRstlCdrs(e: unknown, n: unknown): unknown {
  if ((n <= 0n)) {
    return e;
  } else {
    return xaRstlCdrs([sym("__xa_b_cdr"), e], (n - 1n));
  }
}

/**
 * Rebuilds a variadic call from its final argument list: `("d" . hd)` is a direct call and
 * `("f" hd . callee)` a `funcall`/`apply` head whose callee expression is already rewritten.
 */
export function xaRstlRebuild(shape: unknown, args: unknown): unknown {
  if (al_equal(head(shape), "d")) {
    return cons(tail(shape), args);
  } else {
    return cons(head(tail(shape)), cons(tail(tail(shape)), args));
  }
}

/**
 * True when a rewritten `apply` tail is syntactically a proper list, so the lowering can skip the runtime
 * check: the shadow-proof `__xa_b_list` the packer emits, a literal `nil`, a `list` call naming the builtin
 * (no local binder and no module function or global called `list`, see `xa-rstl-mask-user-builtins`), and
 * a quoted proper list are the only shapes proven here.
 */
export function xaRstlTailProperP(e: unknown, rmap: unknown): unknown {
  if ((e === null)) {
    return true;
  } else if ((pairp(e) === null)) {
    return null;
  } else if ((xaProperListP(e) === null)) {
    return null;
  } else if ((symbolp(head(e)) === null)) {
    return null;
  } else {
    const hn = stringDowncase(al_str(head(e)));
    if (al_equal(hn, "__xa_b_list")) {
      return true;
    } else if (al_equal(hn, "quote")) {
      return (pairp(tail(e)) ? xaProperListP(nth(1n, e)) : null);
    } else if (al_equal(hn, "list")) {
      return al_bool((xaRstlGet("list", rmap) === null));
    } else {
      return null;
    }
  }
}

/**
 * Re-raises `apply`'s own diagnostic for a tail the guard has just proved is not a proper list. The packed
 * call shape has no runtime `apply` op left to raise it, so the runtime one is called on a tail that is
 * certain to fail, which words the error exactly as the evaluator does. `error` and `str` never run: they
 * only give this branch the diverging type the call's result type needs.
 */
export function xaRstlApplyRaise(): unknown {
  return [
    sym("__xa_b_error"),
    [sym("__xa_b_str"), [sym("__xa_b_apply"), sym("__xa_b_list"), sym("__xa_rest_apply_tail")]]
  ];
}

/** Wraps a lowered `apply` body in the proper-list guard, leaving a statically proven tail untouched. */
export function xaRstlApplyGuard(body: unknown, proper: unknown): unknown {
  if (al_truthy(proper)) {
    return body;
  } else {
    return [sym("if"), [sym("xa-std-proper-list-p"), sym("__xa_rest_apply_tail")], body, xaRstlApplyRaise()];
  }
}

/**
 * Rewrites `(apply f a1 ... an L)` when every fixed argument is supplied syntactically: the surplus
 * leading arguments are appended in front of `L` to form the packed rest list.
 */
export function xaRstlApplyWide(shape: unknown, lead: unknown, k: unknown, tail_2: unknown): unknown {
  const sp = xaRstlSplit(lead, k, null);
  const extra = tail(sp);
  const rst = ((extra === null) ? tail_2 : [sym("__xa_b_append"), xaRstlPack(extra), tail_2]);
  return xaRstlRebuild(shape, xaAppendFast(head(sp), [rst]));
}

/** Temporary name holding the i-th leading argument of a narrow `apply` rewrite. */
export function xaRstlTmpSym(i: unknown): unknown {
  return stringToSymbol(("__xa_rest_apply_a" + al_str(i)));
}

/**
 * Binds each leading `apply` argument to its own temporary, in source order, so hoisting the rest list
 * out in front of them cannot reorder their side effects.
 */
export function xaRstlApplyBnds(lead: unknown, i: unknown, acc: unknown): unknown {
  if ((pairp(lead) === null)) {
    return reverse(acc);
  } else {
    return xaRstlApplyBnds(tail(lead), (i + 1n), cons([xaRstlTmpSym(i), head(lead)], acc));
  }
}

/** The temporaries standing in for the leading `apply` arguments, in order. */
export function xaRstlApplyNames(lead: unknown, i: unknown, acc: unknown): unknown {
  if ((pairp(lead) === null)) {
    return reverse(acc);
  } else {
    return xaRstlApplyNames(tail(lead), (i + 1n), cons(xaRstlTmpSym(i), acc));
  }
}

/**
 * Diagnostic for an `apply` whose rest list is too short to cover the callee's fixed parameters, worded
 * exactly as the evaluator and the runtime's own arity errors word it, trailing newline included, so an
 * `xa-try` sees the same message in every mode. A tail that is not a proper list never reaches here:
 * `xa-rstl-apply-guard` has already raised `apply`'s own diagnostic for it.
 */
export function xaRstlApplyErr(shape: unknown, k: unknown, nlead: unknown): unknown {
  return [
    sym("__xa_b_error"),
    [
      sym("__xa_b_cat"),
      [
        sym("__xa_b_cat"),
        ("Arity mismatch: " + ((al_equal(head(shape), "d") ? al_str(tail(shape)) : "function") + (" expects at least " + (al_str(k) + (al_equal(k, 1n) ? " argument, got " : " arguments, got "))))),
        [
          sym("__xa_b_number-to-string"),
          [sym("__xa_b_fx+"), nlead, [sym("__xa_b_len"), sym("__xa_rest_apply_tail")]]
        ]
      ],
      "\n"
    ]
  ];
}

/**
 * Rewrites `(apply f a1 ... an L)` when `L` still has to supply `need` fixed arguments: temporaries bind
 * the leading arguments and then `L`, the proper-list guard rejects a tail `apply` would reject, a second
 * guard rejects a list too short to cover the fixed parameters, and the remaining elements of `L` become
 * the missing fixed arguments plus the packed rest list.
 */
export function xaRstlApplyNarrow(shape: unknown, lead: unknown, need: unknown, tail_2: unknown, proper: unknown): unknown {
  const nlead = xaListLen(lead);
  const bnds = xaAppendFast(xaRstlApplyBnds(lead, 0n, null), [[sym("__xa_rest_apply_tail"), tail_2]]);
  const call = xaRstlRebuild(shape, xaAppendFast(
    xaRstlApplyNames(lead, 0n, null),
    xaAppendFast(
      xaRstlNths(sym("__xa_rest_apply_tail"), 0n, need, null),
      [xaRstlCdrs(sym("__xa_rest_apply_tail"), need)]
    )
  ));
  const short = [
    sym("if"),
    [sym("__xa_b_pairp"), xaRstlCdrs(sym("__xa_rest_apply_tail"), (need - 1n))],
    call,
    xaRstlApplyErr(shape, (nlead + need), nlead)
  ];
  return [sym("let*"), bnds, xaRstlApplyGuard(short, proper)];
}

/**
 * Rewrites one `apply` argument list `(a1 ... an L)` against a variadic callee with `k` fixed parameters.
 * A tail that is not statically a proper list is bound to a temporary and checked once before it is
 * sliced or forwarded: the packed call shape replaces the runtime `apply` op, so without that check a
 * non-list or dotted tail would silently land in the rest slot instead of raising.
 */
export function xaRstlMkApply(shape: unknown, args: unknown, k: unknown, rmap: unknown): unknown {
  const n = (xaListLen(args) - 1n);
  const sp = xaRstlSplit(args, n, null);
  const lead = head(sp);
  const tl = head(tail(sp));
  const proper = xaRstlTailProperP(tl, rmap);
  if ((n < k)) {
    return xaRstlApplyNarrow(shape, lead, (k - n), tl, proper);
  } else if (al_truthy(proper)) {
    return xaRstlApplyWide(shape, lead, k, tl);
  } else {
    return [
      sym("let*"),
      xaAppendFast(xaRstlApplyBnds(lead, 0n, null), [[sym("__xa_rest_apply_tail"), tl]]),
      xaRstlApplyGuard(xaRstlApplyWide(shape, xaRstlApplyNames(lead, 0n, null), k, sym("__xa_rest_apply_tail")), null)
    ];
  }
}

/** Packs a direct or `funcall` variadic call site from its rewritten argument list. */
export function xaRstlMkCall(shape: unknown, args: unknown, k: unknown): unknown {
  const sp = xaRstlSplit(args, k, null);
  return xaRstlRebuild(shape, xaAppendFast(head(sp), [xaRstlPack(tail(sp))]));
}

/**
 * Raises the diagnostic for a `&rest` function or lambda value that leaves the statically packable call
 * positions. Its compiled signature is the packed `fixed + 1` one, so letting the reference escape would
 * call it against the un-packed source shape.
 */
export function xaRstlEscapeErr(): unknown {
  throw new Error(("Type error: a &rest function or lambda must be called directly, through funcall/apply, " + "or bound by let/let*; it cannot escape as a value"));
}

/** Rewrites a list of expressions, then hands the rebuilt list to the frame on top of the stack. */
export function xaRstlList(xs: unknown, rmap: unknown, kstk: unknown): unknown {
  if ((pairp(xs) === null)) {
    return xaRstlCont(null, kstk);
  } else {
    return xaRstlExpr(head(xs), rmap, cons([0n, null, tail(xs), rmap], kstk));
  }
}

/** Rewrites the callee of a `funcall`/`apply`, where a `&rest` lambda name or literal is a legal operand. */
export function xaRstlCallee(e: unknown, rmap: unknown, kstk: unknown): unknown {
  if (symbolp(e)) {
    return xaRstlCont(e, kstk);
  } else if ((xaRstlLamRidx(e) >= 0n)) {
    return xaRstlLambda(e, rmap, kstk);
  } else {
    return xaRstlExpr(e, rmap, kstk);
  }
}

/**
 * Rewrites a `(lambda params . body)` literal, dropping its `&rest` marker and masking its parameters.
 * The marker is validated here because stripping it runs before the typechecker sees the lambda. The
 * `-> RetType` and capability prefixes are spliced back untouched: a type expression is not an expression,
 * so walking it would pack or reject a type whose head happens to name a variadic function.
 */
export function xaRstlLambda(e: unknown, rmap: unknown, kstk: unknown): unknown {
  const ps = nth(1n, e);
  const ridx = xaRestMarkerIdx(ps, 0n);
  const _sh = ((ridx < 0n) ? true : xaChkRestTail(xaNthCdrSafe((ridx + 1n), ps)));
  const _ty = ((ridx < 0n) ? true : xaChkRestTailType(xaNthCdrSafe((ridx + 1n), ps)));
  const sig = xaSplitDefunSig(tail(tail(e)));
  const pre0 = [head(e), xaRstlStripParams(ps)];
  const pre1 = (al_truthy(head(sig)) ? xaAppendFast(pre0, [sym("->"), nth(1n, sig)]) : pre0);
  const pre = (al_truthy(nth(2n, sig)) ? xaAppendFast(pre1, [nth(3n, sig)]) : pre1);
  return xaRstlList(nth(4n, sig), xaRstlMaskBinders(ps, rmap), cons([1n, pre], kstk));
}

/** The `n`-th tail of a list, or `nil` when the list is shorter (used to reach a `&rest` tail). */
export function xaNthCdrSafe(n: unknown, xs: unknown): unknown {
  if ((n <= 0n)) {
    return xs;
  } else if (pairp(xs)) {
    return xaNthCdrSafe((n - 1n), tail(xs));
  } else {
    return null;
  }
}

/** Rewrites `let`/`let*` bindings left to right, threading `&rest` lambda bindings into the body scope. */
export function xaRstlLet(hd: unknown, bnds: unknown, body: unknown, rmapInit: unknown, rmapBody: unknown, star: unknown, kstk: unknown): unknown {
  if ((pairp(bnds) === null)) {
    return xaRstlList(body, rmapBody, cons([1n, [hd, null]], kstk));
  } else {
    const b0 = head(bnds);
    return xaRstlInit(nth(1n, b0), rmapInit, cons(
      [2n, hd, null, tail(bnds), body, rmapInit, rmapBody, star, head(b0), xaRstlInitRidx(nth(1n, b0))],
      kstk
    ));
  }
}

/**
 * Unwraps the `__xa_uniq` tag the macro rewriter puts around a typed `let`/`let*` initializer, returning
 * the initializer it wraps or `nil` when the expression is not such a wrapper.
 */
export function xaRstlUniqInner(e: unknown): unknown {
  if ((pairp(e) &&
    al_truthy(xaProperListP(e)) &&
    symbolp(head(e)) &&
    al_equal(al_str(head(e)), "__xa_uniq") &&
    al_equal(xaListLen(e), 4n))) {
    return nth(2n, e);
  } else {
    return null;
  }
}

/**
 * Fixed-parameter count a `let`/`let*` initializer declares, seen through the `__xa_uniq` tag a typed
 * binder adds, or `-1` when the initializer is not a `&rest` lambda.
 */
export function xaRstlInitRidx(e: unknown): unknown {
  const k = xaRstlLamRidx(e);
  if ((k >= 0n)) {
    return k;
  } else {
    return xaRstlLamRidx(xaRstlUniqInner(e));
  }
}

/**
 * Rewrites a `let` binding initializer, where a `&rest` lambda literal is a legal right-hand side, both
 * bare and inside the `__xa_uniq` tag a typed binder wraps it in.
 */
export function xaRstlInit(e: unknown, rmap: unknown, kstk: unknown): unknown {
  const inner = xaRstlUniqInner(e);
  if ((xaRstlLamRidx(e) >= 0n)) {
    return xaRstlLambda(e, rmap, kstk);
  } else if ((xaRstlLamRidx(inner) >= 0n)) {
    return xaRstlLambda(inner, rmap, cons([9n, [head(e), nth(1n, e)], [nth(3n, e)]], kstk));
  } else {
    return xaRstlExpr(e, rmap, kstk);
  }
}

/**
 * Binds one `let`/`let*` variable in the body scope: a `&rest` lambda initializer records its fixed
 * count so its call sites pack, every other initializer only shadows the name.
 */
export function xaRstlBindVar(bvar: unknown, k: unknown, rmap: unknown): unknown {
  const nm = xaChkBinderName(bvar);
  if ((nm === null)) {
    return rmap;
  } else if ((k >= 0n)) {
    return xaSbPut(al_str(nm), cons(k, true), rmap);
  } else {
    return xaRstlMask(al_str(nm), rmap);
  }
}

/** Rewrites `case` clause bodies, keeping each clause's datum head intact. */
export function xaRstlCaseCls(pfx: unknown, done: unknown, todo: unknown, rmap: unknown, kstk: unknown): unknown {
  if ((pairp(todo) === null)) {
    return xaRstlCont(xaAppendFast(pfx, reverse(done)), kstk);
  } else {
    const cl = head(todo);
    if ((pairp(cl) === null)) {
      return xaRstlCaseCls(pfx, cons(cl, done), tail(todo), rmap, kstk);
    } else {
      return xaRstlList(tail(cl), rmap, cons([5n, pfx, done, tail(todo), rmap, head(cl)], kstk));
    }
  }
}

/** Rewrites `cond` clauses, where the test and every body form is an ordinary expression. */
export function xaRstlCondCls(pfx: unknown, done: unknown, todo: unknown, rmap: unknown, kstk: unknown): unknown {
  if ((pairp(todo) === null)) {
    return xaRstlCont(xaAppendFast(pfx, reverse(done)), kstk);
  } else {
    const cl = head(todo);
    if ((pairp(cl) === null)) {
      return xaRstlCondCls(pfx, cons(cl, done), tail(todo), rmap, kstk);
    } else {
      return xaRstlList(cl, rmap, cons([7n, pfx, done, tail(todo), rmap], kstk));
    }
  }
}

/** Fixed-parameter count of a `funcall`/`apply` callee expression, or `-1` when it is not variadic. */
export function xaRstlCalleeK(e: unknown, rmap: unknown): unknown {
  if (symbolp(e)) {
    return xaRstlK(xaRstlGet(al_str(e), rmap));
  } else if (pairp(e)) {
    return xaRstlLamRidx(e);
  } else {
    return -1n;
  }
}

/**
 * Call shape a rewritten variadic callee rebuilds into: a direct call for a module function named by a
 * symbol, otherwise a shadow-proof `funcall` on the closure value.
 */
export function xaRstlCalleeShape(orig: unknown, rewritten: unknown, rmap: unknown): unknown {
  const ent = (symbolp(orig) ? xaRstlGet(al_str(orig), rmap) : null);
  if ((symbolp(orig) && (!(ent === null)) && (tail(ent) === null))) {
    return cons("d", orig);
  } else {
    return cons("f", cons(sym("__xa_b_funcall"), rewritten));
  }
}

/**
 * Rejects a `&rest` function used as a `->>` pipeline step, where the threaded value would silently
 * become one more fixed argument instead of a packed rest element.
 */
export function xaRstlThreadChk(steps: unknown, rmap: unknown): unknown {
  if ((pairp(steps) === null)) {
    return true;
  } else {
    const s = head(steps);
    const nm = (symbolp(s) ? al_str(s) : ((pairp(s) && symbolp(head(s))) ? al_str(head(s)) : null));
    if (((!(nm === null)) && (xaRstlK(xaRstlGet(nm, rmap)) >= 0n))) {
      throw new Error(("Type error: &rest function " + (nm + " cannot be a ->> pipeline step")));
    } else {
      return xaRstlThreadChk(tail(steps), rmap);
    }
  }
}

/**
 * Rewrites one expression, packing every statically known variadic call site it contains. A `&rest`
 * lambda literal in head position is an immediate application, so it packs like a `funcall` instead of
 * being walked as an escaping operand.
 */
export function xaRstlExpr(e: unknown, rmap: unknown, kstk: unknown): unknown {
  if (symbolp(e)) {
    if ((xaRstlK(xaRstlGet(al_str(e), rmap)) >= 0n)) {
      return xaRstlEscapeErr();
    } else {
      return xaRstlCont(e, kstk);
    }
  } else if ((pairp(e) === null)) {
    return xaRstlCont(e, kstk);
  } else if ((xaProperListP(e) === null)) {
    return xaRstlCont(e, kstk);
  } else if ((xaRstlLamRidx(head(e)) >= 0n)) {
    return xaRstlCallee(head(e), rmap, cons([8n, tail(e), rmap, xaRstlLamRidx(head(e)), null, head(e)], kstk));
  } else if ((symbolp(head(e)) === null)) {
    return xaRstlList(e, rmap, kstk);
  } else {
    return xaRstlForm(head(e), al_str(head(e)), tail(e), rmap, kstk);
  }
}

/**
 * True when a name is bound by an enclosing binder or masked as a module definition, so a head spelled
 * `funcall` or `apply` names that value instead of the builtin.
 */
export function xaRstlShadowedP(nm: unknown, rmap: unknown): unknown {
  return al_bool((!(xaSbGet(nm, rmap) === null)));
}

/**
 * Dispatches one compound form: `quote` and `#(...)` literals are data and stay untouched, binding forms
 * rescope the rest map, an unshadowed `funcall`/`apply` resolves its callee first, and every other head
 * falls through to a plain argument rewrite. A shadowed `funcall`/`apply` (a local binder, or a module
 * function masked by `xa-rstl-mask-user-builtins`) names that value, not the builtin: the call is an
 * ordinary call whose operands are all ordinary arguments, so a `&rest` name among them escapes exactly
 * as it would into any other function.
 */
export function xaRstlForm(hd: unknown, hn: unknown, args: unknown, rmap: unknown, kstk: unknown): unknown {
  if ((al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit"))) {
    return xaRstlCont(cons(hd, args), kstk);
  } else if (al_equal(hn, "lambda")) {
    if ((xaRestMarkerIdx((pairp(args) ? head(args) : null), 0n) >= 0n)) {
      return xaRstlEscapeErr();
    } else {
      return xaRstlLambda(cons(hd, args), rmap, kstk);
    }
  } else if (((al_equal(hn, "let") || al_equal(hn, "let*")) && pairp(args))) {
    return xaRstlLet(hd, head(args), tail(args), rmap, rmap, al_equal(hn, "let*"), kstk);
  } else if (((al_equal(hn, "bind") || al_equal(hn, "mv-let")) && pairp(args) && pairp(tail(args)))) {
    return xaRstlExpr(nth(1n, args), rmap, cons([6n, hd, head(args), tail(tail(args)), rmap], kstk));
  } else if ((al_equal(hn, "case") && pairp(args))) {
    return xaRstlExpr(head(args), rmap, cons([4n, hd, tail(args), rmap], kstk));
  } else if (al_equal(hn, "cond")) {
    return xaRstlCondCls([hd], null, args, rmap, kstk);
  } else if (al_equal(hn, "->>")) {
    const _ok = xaRstlThreadChk((pairp(args) ? tail(args) : null), rmap);
    return xaRstlList(args, rmap, cons([1n, [hd]], kstk));
  } else if (((al_equal(hn, "funcall") || al_equal(hn, "apply")) &&
    pairp(args) &&
    (xaRstlShadowedP(hn, rmap) === null) &&
    (xaRstlCalleeK(head(args), rmap) >= 0n) &&
    (al_equal(hn, "funcall") || pairp(tail(args))))) {
    return xaRstlCallee(head(args), rmap, cons(
      [8n, tail(args), rmap, xaRstlCalleeK(head(args), rmap), al_equal(hn, "apply"), head(args)],
      kstk
    ));
  } else {
    const k = xaRstlK(xaRstlGet(hn, rmap));
    if ((k < 0n)) {
      return xaRstlList(args, rmap, cons([1n, [hd]], kstk));
    } else {
      return xaRstlList(args, rmap, cons([3n, cons("d", hd), k, null, rmap], kstk));
    }
  }
}

/** Continuation handler rebuilding each rewritten form and packing the variadic call sites. */
export function xaRstlCont(val: unknown, kstk: unknown): unknown {
  if ((kstk === null)) {
    return val;
  } else {
    const fr = head(kstk);
    const rem = tail(kstk);
    const kind = head(fr);
    if (al_equal(kind, 0n)) {
      const ndone = cons(val, nth(1n, fr));
      const todo = nth(2n, fr);
      if ((pairp(todo) === null)) {
        return xaRstlCont(reverse(ndone), rem);
      } else {
        return xaRstlExpr(head(todo), nth(3n, fr), cons([0n, ndone, tail(todo), nth(3n, fr)], rem));
      }
    } else if (al_equal(kind, 1n)) {
      return xaRstlCont(xaAppendFast(nth(1n, fr), val), rem);
    } else if (al_equal(kind, 2n)) {
      const hd = nth(1n, fr);
      const bvar = nth(8n, fr);
      const ndone = cons([bvar, val], nth(2n, fr));
      const btodo = nth(3n, fr);
      const body = nth(4n, fr);
      const star = nth(7n, fr);
      const nbodyMap = xaRstlBindVar(bvar, nth(9n, fr), nth(6n, fr));
      const ninitMap = (al_truthy(star) ? nbodyMap : nth(5n, fr));
      if ((pairp(btodo) === null)) {
        return xaRstlList(body, nbodyMap, cons([1n, [hd, reverse(ndone)]], rem));
      } else {
        return xaRstlInit(nth(1n, head(btodo)), ninitMap, cons(
          [
            2n,
            hd,
            ndone,
            tail(btodo),
            body,
            ninitMap,
            nbodyMap,
            star,
            head(head(btodo)),
            xaRstlInitRidx(nth(1n, head(btodo)))
          ],
          rem
        ));
      }
    } else if (al_equal(kind, 3n)) {
      return xaRstlCont((
        (nth(3n, fr) === null)
          ? xaRstlMkCall(nth(1n, fr), val, nth(2n, fr))
          : xaRstlMkApply(nth(1n, fr), val, nth(2n, fr), nth(4n, fr))
      ), rem);
    } else if (al_equal(kind, 4n)) {
      return xaRstlCaseCls([nth(1n, fr), val], null, nth(2n, fr), nth(3n, fr), rem);
    } else if (al_equal(kind, 5n)) {
      return xaRstlCaseCls(nth(1n, fr), cons(cons(nth(5n, fr), val), nth(2n, fr)), nth(3n, fr), nth(4n, fr), rem);
    } else if (al_equal(kind, 6n)) {
      return xaRstlList(nth(3n, fr), xaRstlMaskBinders(nth(2n, fr), nth(4n, fr)), cons([1n, [nth(1n, fr), nth(2n, fr), val]], rem));
    } else if (al_equal(kind, 7n)) {
      return xaRstlCondCls(nth(1n, fr), cons(val, nth(2n, fr)), nth(3n, fr), nth(4n, fr), rem);
    } else if (al_equal(kind, 8n)) {
      return xaRstlList(nth(1n, fr), nth(2n, fr), cons(
        [3n, xaRstlCalleeShape(nth(5n, fr), val, nth(2n, fr)), nth(3n, fr), nth(4n, fr), nth(2n, fr)],
        rem
      ));
    } else {
      return xaRstlCont(xaAppendFast(nth(1n, fr), cons(val, nth(2n, fr))), rem);
    }
  }
}

/** Rewrites one top-level expression or function body form list. */
export function xaRstlBody(body: unknown, rmap: unknown): unknown {
  return xaRstlList(body, rmap, null);
}

/**
 * Collects variadic functions as rest-map entries keyed by function name, reading the fixed-parameter
 * counts `xa-scan-record-rest` (own definitions) and `xa-xif-apply-sig-if` (imported sibling signatures)
 * stored under `" ?rest:<name>"`. A name already in `acc` that carries no entry is masked, so a local
 * non-variadic definition shadows a same-named imported variadic one instead of packing its call sites.
 */
export function xaRstlCollect(names: unknown, st0: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return acc;
  } else {
    const fn = head(names);
    const rhit = xaSbGet((" ?rest:" + fn), st0);
    return xaRstlCollect(tail(names), st0, ((!(rhit === null)) ? xaSbPut(fn, cons(tail(rhit), null), acc) : ((xaRstlGet(fn, acc) === null) ? acc : xaRstlMask(fn, acc))));
  }
}

/**
 * Cheap structural pre-check for a `&rest` marker anywhere in code, so a module with no variadic function
 * and no `&rest` lambda skips the rewrite entirely. `quote` and `#(...)` data are skipped: a datum is never a
 * parameter list, and `quote` / `__xa_vec_lit` are rejected as binder names, so no parameter list starts
 * with them. A `quasiquote` template is not data (its unquoted operands are code), so `xa-rstl-has-rest-qq`
 * searches it whole. Atoms are tested in place by the spine walker below (the inline `eq` is
 * `xa-rest-marker-p`), so the scan allocates one stack cell per nested list rather than two per cons.
 */
export function xaRstlHasRestLoop(stk: unknown): unknown {
  if ((stk === null)) {
    return null;
  } else {
    const e = head(stk);
    if ((pairp(e) === null)) {
      if (al_eq(e, sym("&rest"))) {
        return true;
      } else {
        return xaRstlHasRestLoop(tail(stk));
      }
    } else if (al_truthy(xaRstlDatumFormP(e))) {
      return xaRstlHasRestLoop(tail(stk));
    } else if (al_eq(head(e), sym("quasiquote"))) {
      return xaRstlHasRestQq(tail(e), null, tail(stk));
    } else if ((al_eq(head(e), sym("case")) && pairp(tail(e)))) {
      return xaRstlHasRestCase(tail(tail(e)), cons(head(tail(e)), tail(stk)));
    } else {
      return xaRstlHasRestSpine(e, tail(stk));
    }
  }
}

/**
 * Searches an unexpanded `quasiquote` template for `xa-rstl-has-rest-loop`, then resumes its stack `stk`.
 * The pre-check of `xa-air-rest-apply-plp-p` runs before quasiquote expansion, and a `,`/`,@` operand is code
 * even inside a `quote` or `#(...)` sub-template (`` `#(,x) `` and `` `(quote ,x) `` both evaluate `x`), so
 * nothing in the template is skipped as a datum: every atom is tested, and nested lists and raw vectors wait on
 * the template's own worklist `qs`. A `&rest` symbol that is only template data is a harmless false positive.
 */
export function xaRstlHasRestQq(e: unknown, qs: unknown, stk: unknown): unknown {
  if (pairp(e)) {
    const a = head(e);
    if ((pairp(a) || vecp(a))) {
      return xaRstlHasRestQq(tail(e), cons(a, qs), stk);
    } else if (al_eq(a, sym("&rest"))) {
      return true;
    } else {
      return xaRstlHasRestQq(tail(e), qs, stk);
    }
  } else if (vecp(e)) {
    return xaRstlHasRestQq(xaQqVecToList(e, (al_len(e) - 1n), null), qs, stk);
  } else if (al_eq(e, sym("&rest"))) {
    return true;
  } else if (pairp(qs)) {
    return xaRstlHasRestQq(head(qs), tail(qs), stk);
  } else {
    return xaRstlHasRestLoop(stk);
  }
}

/**
 * Walks the clauses of a `case` form for `xa-rstl-has-rest-loop`, mirroring `xa-rstl-case-cls`: a clause head
 * is a datum, possibly the symbol `quote` (a clause written `'(...)` matches the symbol `quote`), so only that
 * head is skipped and every body form is pushed as code instead of the clause being skipped as a quoted list.
 */
export function xaRstlHasRestCase(cls: unknown, stk: unknown): unknown {
  if ((pairp(cls) === null)) {
    if (al_eq(cls, sym("&rest"))) {
      return true;
    } else {
      return xaRstlHasRestLoop(stk);
    }
  } else if (pairp(head(cls))) {
    return xaRstlHasRestCase(tail(cls), xaRstlPushForms(tail(head(cls)), stk));
  } else if (al_eq(head(cls), sym("&rest"))) {
    return true;
  } else {
    return xaRstlHasRestCase(tail(cls), stk);
  }
}

/** Pushes every form of a body list (and a dotted tail atom) onto the `xa-rstl-has-rest-loop` stack. */
export function xaRstlPushForms(xs: unknown, stk: unknown): unknown {
  if (pairp(xs)) {
    return xaRstlPushForms(tail(xs), cons(head(xs), stk));
  } else if ((xs === null)) {
    return stk;
  } else {
    return cons(xs, stk);
  }
}

/**
 * Walks one list spine for `xa-rstl-has-rest-loop`: an atom element or dotted tail is tested on the spot and
 * every nested list is pushed for the outer loop.
 */
export function xaRstlHasRestSpine(e: unknown, stk: unknown): unknown {
  if (pairp(e)) {
    const a = head(e);
    if (pairp(a)) {
      return xaRstlHasRestSpine(tail(e), cons(a, stk));
    } else if (al_eq(a, sym("&rest"))) {
      return true;
    } else {
      return xaRstlHasRestSpine(tail(e), stk);
    }
  } else if (al_eq(e, sym("&rest"))) {
    return true;
  } else {
    return xaRstlHasRestLoop(stk);
  }
}

/** True for a `(quote ...)` or `(__xa_vec_lit ...)` literal, whose contents are data rather than code. */
export function xaRstlDatumFormP(e: unknown): unknown {
  const h = head(e);
  return (al_eq(h, sym("quote")) || al_eq(h, sym("__xa_vec_lit")));
}

/** True when any function body or top-level form still contains a `&rest` lambda. */
export function xaRstlAnyLamRestP(names: unknown, funs: unknown, tops: unknown): unknown {
  if (al_truthy(xaRstlHasRestLoop(tops))) {
    return true;
  } else if ((names === null)) {
    return null;
  } else {
    const frec = xaSbGetVal(head(names), funs);
    if (((!(frec === null)) && al_truthy(xaRstlHasRestLoop(nth(3n, frec))))) {
      return true;
    } else {
      return xaRstlAnyLamRestP(tail(names), funs, tops);
    }
  }
}

/**
 * Lowers one function record: compiled parameters lose the `&rest` marker, the recorded arity becomes
 * `fixed + 1`, and the body's variadic call sites pack their extra arguments.
 */
export function xaRstlFnLoop(names: unknown, funs: unknown, rmap: unknown): unknown {
  if ((names === null)) {
    return funs;
  } else {
    const fn = head(names);
    const frec = xaSbGetVal(fn, funs);
    if ((frec === null)) {
      return xaRstlFnLoop(tail(names), funs, rmap);
    } else {
      const ps = xaRstlStripParams(nth(2n, frec));
      const nbody = xaRstlBody(nth(3n, frec), xaRstlMaskBinders(nth(2n, frec), rmap));
      const nrec = [nth(0n, frec), xaListLen(ps), ps, nbody];
      return xaRstlFnLoop(tail(names), xaSbPut(fn, nrec, funs), rmap);
    }
  }
}

/**
 * Masks one builtin name the module redefines as a function or global (a variadic user definition keeps its
 * own rest-map entry).
 */
export function xaRstlMaskUserName(nm: unknown, funs: unknown, globs: unknown, rmap: unknown): unknown {
  if (((al_truthy(xaSbHasP(nm, funs)) || al_truthy(xaSbHasP(nm, globs))) &&
    (xaRstlGet(nm, rmap) === null))) {
    return xaRstlMask(nm, rmap);
  } else {
    return rmap;
  }
}

/**
 * Rest map the rewrite runs with: a module function or global named `list`, `apply` or `funcall` shadows
 * the builtin, so the name is masked. `xa-rstl-tail-proper-p` then stops taking a `(list ...)` tail of
 * `apply` as a proven proper list, and a call through a user `apply`/`funcall` is an ordinary call.
 */
export function xaRstlMaskUserBuiltins(funs: unknown, globs: unknown, rmap: unknown): unknown {
  return xaRstlMaskUserName("funcall", funs, globs, xaRstlMaskUserName("apply", funs, globs, xaRstlMaskUserName("list", funs, globs, rmap)));
}

/**
 * Lowers every `&rest` function, lambda and call site of a scanned module to fixed arity, leaving the
 * module unchanged when it declares no variadic function, imports none, and contains no `&rest` lambda.
 * Imported variadic siblings (` ?rest_ext`, filled from their XIF1 stubs) are collected first so a
 * cross-unit call packs exactly like a same-file one; the module's own definitions override them. The
 * pass runs once per module: `" ?rest_lowered"` records that its variadic call sites are packed, so the
 * safety-net call in `xa-air-l-scan-cmod` never packs a second rest list around the first, and the soft
 * `" ?rest_none"` (which `xa-typ-st-has-only-ho-p` ignores, so no typing decision changes) records that the
 * scan found nothing, so that call does not rescan the module either.
 */
export function xaRstlLowerCmod(cmod: unknown): unknown {
  const tt = xaCmodTyptbl(cmod);
  const ft = ((tt === null) ? null : head(tt));
  const st0 = ((tt === null) ? null : head(tail(tt)));
  if ((al_truthy(xaSbHasP(" ?rest_lowered", st0)) || al_truthy(xaSbHasP(" ?rest_none", st0)))) {
    return cmod;
  } else {
    const names = xaCmodXcmfunord(cmod);
    const funs = xaCmodXcmfuns(cmod);
    const tops = xaCmodXcmtops(cmod);
    const rmap = (
      al_truthy(xaRestAnyP(st0))
        ? xaRstlCollect(names, st0, xaRstlCollect(xaSbGetVal(" ?rest_ext", st0), st0, null))
        : null
    );
    if (((!(rmap === null)) || al_truthy(xaRstlAnyLamRestP(names, funs, tops)))) {
      const rmap1 = xaRstlMaskUserBuiltins(funs, xaCmodXcmglobs(cmod), rmap);
      return xaCmodUpd(
        xaCmodSetTyptbl(cmod, [ft, xaSbPut(" ?rest_lowered", true, st0)]),
        _funs,
        xaRstlFnLoop(names, funs, rmap1),
        _tops,
        xaRstlBody(tops, rmap1)
      );
    } else if ((st0 === null)) {
      return cmod;
    } else {
      return xaCmodSetTyptbl(cmod, [ft, xaSbPut(" ?rest_none", true, st0)]);
    }
  }
}

/**
 * Splits a `(trait ...)` form's arguments for `xa-check-internal-loop`: validates the header, `:super` clauses
 * and body-less method headers with `xa-chk-decl-loop`, while pushing default `(def ...)` / `(defun ...)`
 * members onto `rem` as top-level forms so quoted literals (`'ok`) and expressions in their bodies are checked
 * as code rather than rejected as declaration binders.
 */
export function xaChkTraitArgs(args: unknown, rem: unknown): unknown {
  if ((pairp(args) === null)) {
    return rem;
  } else {
    const it = head(args);
    if ((pairp(it) &&
      symbolp(head(it)) &&
      al_truthy((() => {
        const h = stringDowncase(al_str(head(it)));
        return (al_equal(h, "def") || al_equal(h, "defun"));
      })()))) {
      return xaChkTraitArgs(tail(args), cons(cons(it, true), rem));
    } else {
      const _dok = xaChkDeclLoop([it]);
      return xaChkTraitArgs(tail(args), rem);
    }
  }
}

/** Counts the `!`-prefixed effect parameters of one declaration's type-parameter list. */
export function xaGtypEvNeff(tps: unknown, n: unknown): unknown {
  if ((pairp(tps) === null)) {
    return n;
  } else {
    return xaGtypEvNeff(tail(tps), (
      (stringp(head(tps)) && (al_len(head(tps)) > 1n) && (al_at(head(tps), 0n) === 33n))
        ? (n + 1n)
        : n
    ));
  }
}

/**
 * Total effect parameters across every variance declaration: each changing fixpoint pass demotes at least one of
 * them, so this count plus one bounds `xa-gtyp-ev-fix` without ever truncating a converging iteration.
 */
export function xaGtypEvNparams(decls: unknown, n: unknown): unknown {
  if ((decls === null)) {
    return n;
  } else {
    return xaGtypEvNparams(tail(decls), xaGtypEvNeff(nth(1n, head(decls)), n));
  }
}

/**
 * Folds one normalized operand base into the exactness class of an arithmetic or comparison call: `exact` while
 * every known operand is `i64`/`int`, `f64` while every one is `f64`, nil while none is known, and `bad` on a
 * `num` operand or an exact-with-float mix, both of which the runtime, `alien-verify` and Lean 4 reject.
 */
export function xaNumExactJoin(acc: unknown, t0: unknown): unknown {
  if (al_eq(acc, sym("bad"))) {
    return sym("bad");
  } else if (al_equal(t0, "num")) {
    return sym("bad");
  } else if ((al_equal(t0, "i64") || al_equal(t0, "int"))) {
    if (((acc === null) || al_eq(acc, sym("exact")))) {
      return sym("exact");
    } else {
      return sym("bad");
    }
  } else if (al_equal(t0, "f64")) {
    if (((acc === null) || al_eq(acc, sym("f64")))) {
      return sym("f64");
    } else {
      return sym("bad");
    }
  } else {
    return acc;
  }
}

/** The one diagnostic both passes raise when an arithmetic or comparison call mixes exactness. */
export function xaNumExactErr(fname: unknown, hn: unknown): unknown {
  throw new Error(("Type error in " + (fname + (": operands of " + (hn + " must be all exact integers or all f64")))));
}

/** Exactness class of a generic-pass builtin call's already-inferred argument types. */
export function xaGtypNumFold(args: unknown, subst: unknown, acc: unknown): unknown {
  if ((args === null)) {
    return acc;
  } else {
    return xaGtypNumFold(tail(args), subst, xaNumExactJoin(acc, xaGtypDeref(head(args), subst)));
  }
}

/**
 * Argument gate of the generic arithmetic and comparison builtins: the exactness rule, then the known-non-numeric
 * check (`=` keeps its gradual argument contract and is held only to exactness).
 */
export function xaGtypChkNumOps(hn: unknown, args: unknown, state: unknown, dyn: unknown): unknown {
  const _x = (
    al_eq(xaGtypNumFold(args, head(dyn), null), sym("bad"))
      ? xaNumExactErr(al_vec_ref(state, 0n), hn)
      : true
  );
  if (al_equal(hn, "=")) {
    return dyn;
  } else {
    return xaGtypChkNumArgs(hn, args, state, dyn);
  }
}

/** Exactness class of a Pass A builtin call's operands, read through the generic checker's base normalization. */
export function xaTypNumFold(args: unknown, env: unknown, state: unknown, acc: unknown): unknown {
  if ((pairp(args) === null)) {
    return acc;
  } else {
    return xaTypNumFold(tail(args), env, state, xaNumExactJoin(acc, xaGtypNormBase(xaTypInferVal(head(args), env, state))));
  }
}

/**
 * Expected argument type at position `idx` of a builtin call, gated by the all-operand exactness rule of the
 * arithmetic and comparison builtins: at position 0 a `num` operand or an exact-with-float mix is rejected
 * before any single position is checked, because the runtime traps on both.
 */
export function xaTypBiArgk(hn: unknown, argc: unknown, args: unknown, idx: unknown, env: unknown, state: unknown): unknown {
  const _x = (
    (al_equal(idx, 0n) &&
      al_truthy(xaStrIn(hn, "+", "-", "*", "/", "<", "<=", ">", ">=", "=")) &&
      al_eq(xaTypNumFold(args, env, state, null), sym("bad")))
      ? xaNumExactErr(head(state), hn)
      : true
  );
  return xaTypBuiltinArgType(hn, argc, idx);
}

/** Lowercase names of a symbol list, dropping every element that is not a symbol. */
export function xaTrLows(xs: unknown, acc: unknown): unknown {
  if ((pairp(xs) === null)) {
    return reverse(acc);
  } else {
    return xaTrLows(tail(xs), (symbolp(head(xs)) ? cons(stringDowncase(al_str(head(xs))), acc) : acc));
  }
}

/**
 * Constraint slot of a blanket-impl coherence record: one `("<tparam>" "<trait>" ...)` entry per constrained type
 * parameter, the shape `xal-xif-impl-constraints-p` validates (an unconstrained parameter contributes none).
 */
export function xaTrBimplCons(xs: unknown, acc: unknown): unknown {
  if ((pairp(xs) === null)) {
    return reverse(acc);
  } else {
    const e = ((pairp(head(xs)) && al_truthy(xaProperListP(head(xs)))) ? xaTrLows(head(xs), null) : null);
    return xaTrBimplCons(tail(xs), ((xaListLen(e) >= 2n) ? cons(e, acc) : acc));
  }
}

/**
 * Validates the optional constraint slot of a seeded `__xa_impl_meta` record, mirroring
 * `xal-xif-impl-constraints-p` in `tools/xa_xao_linker.aln` so both ends accept the same records.
 */
export function xaTrValidImplConsP(cs: unknown): unknown {
  if ((cs === null)) {
    return true;
  } else if ((pairp(cs) === null)) {
    return null;
  } else if ((pairp(head(cs)) &&
    al_truthy(xaProperListP(head(cs))) &&
    (xaListLen(head(cs)) >= 2n) &&
    al_truthy(xaTrValidSupersP(head(cs))))) {
    return xaTrValidImplConsP(tail(cs));
  } else {
    return null;
  }
}

