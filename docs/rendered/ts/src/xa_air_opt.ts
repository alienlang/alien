// [Alien pure view (ts) | 591 fns, 0 structs | 0 effectful]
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

/** List of integer basic-block IDs (e.g., RPO orderings and CFG successor lists). */
export type XaAirOptIntList = readonly bigint[];

/** List of SSA variable names used across DCE and fact-propagation passes. */
export type XaAirOptStrList = readonly string[];

/** SSA variable live use-count map (`vname -> refcount`) for backward DCE. */
export type XaAirOptUseMap = ReadonlyMap<string, bigint>;

/** String/SSA-name membership set used by persistent-LCA join intersections. */
export type XaAirOptStrSet = ReadonlyMap<string, boolean>;

/** Basic-block ID membership set used by RPO and CFG reachability traversals. */
export type XaAirOptIntSet = ReadonlyMap<bigint, boolean>;

/** String-to-string lookup map alias for optimizer metadata passes. */
export type XaAirOptStrMap = ReadonlyMap<string, string>;

/**
 * Wraps an integer modulo 2^61 into the signed 61-bit fixnum range [-2^60, 2^60-1].
 * Used by AIR-H constant folding to preserve wrapping h.fx.* arithmetic semantics.
 */
export function xaAirOptFxWrap(n: unknown): bigint {
  if (al_truthy(xaAirLFixnumFits(n))) {
    return n;
  } else {
    const m = 2305843009213693952n;
    const r = al_mod(n, m);
    if ((r >= 1152921504606846976n)) {
      return (r - m);
    } else {
      return r;
    }
  }
}

/** Tail-recursive helper searching for an exact power-of-two exponent in 1..60, or -1. */
export function xaAirOptPow2ExpLoop(n: unknown, p: unknown, k: bigint): bigint {
  if ((k > 60n)) {
    return -1n;
  } else if ((n === p)) {
    return k;
  } else if ((n < p)) {
    return -1n;
  } else {
    return xaAirOptPow2ExpLoop(n, (p * 2n), al_wrap((k + 1n)));
  }
}

/**
 * Returns the base-2 exponent for exact powers of two up to 2^60, or -1 otherwise.
 * Used by AIR-L strength reduction to lower constant l.mul into l.shl.
 */
export function xaAirOptPow2Exp(n: unknown): bigint {
  if (((!numberp(n)) || (n < 2n))) {
    return -1n;
  } else {
    return xaAirOptPow2ExpLoop(n, 2n, 1n);
  }
}

/** Computes 2^k via tail-recursive doubling for AIR-L constant left-shift folding. */
export function xaAirOptPow2Val(k: bigint, acc: unknown): unknown {
  if ((k <= 0n)) {
    return acc;
  } else {
    return xaAirOptPow2Val(al_wrap((k - 1n)), (acc * 2n));
  }
}

/**
 * Unsigned 64-bit less-than comparison on signed two's-complement integers.
 * Used to constant-fold AIR-L unsigned comparisons (l.ult/l.ule/l.ugt/l.uge).
 */
export function xaAirOptU64Lt(a: unknown, b: unknown): boolean {
  if (((a >= 0n) && (b < 0n))) {
    return true;
  } else if (((a < 0n) && (b >= 0n))) {
    return null;
  } else {
    return al_bool((a < b));
  }
}

/** Structural (equal) membership check over a list for fact deduplication and CFG queries. */
export function xaAirOptListHasEqP(xs: readonly unknown[], item: unknown): boolean {
  if ((xs === null)) {
    return null;
  } else if (al_equal(head(xs), item)) {
    return true;
  } else {
    return xaAirOptListHasEqP(tail(xs), item);
  }
}

/** Inserts a non-nil fact into a deduplicated fact list, leaving duplicates unchanged. */
export function xaAirOptFactsAdd(facts: readonly unknown[], f: unknown): readonly unknown[] {
  if ((f === null)) {
    return facts;
  } else if (al_truthy(xaAirOptListHasEqP(facts, f))) {
    return facts;
  } else {
    return cons(f, facts);
  }
}

/** Unions two fact lists into a single deduplicated fact list. */
export function xaAirOptFactsMerge(base: readonly unknown[], extra: readonly unknown[]): readonly unknown[] {
  if ((extra === null)) {
    return base;
  } else {
    return xaAirOptFactsMerge(xaAirOptFactsAdd(base, head(extra)), tail(extra));
  }
}

/** Tail-recursive filter removing attribute or fact entries matching a key (bare or pair). */
export function xaAirOptAttrsDelLoop(attrs: readonly unknown[], key: string, acc: readonly unknown[]): readonly unknown[] {
  if ((attrs === null)) {
    return reverse(acc);
  } else {
    const it = head(attrs);
    if (al_truthy((
      pairp(it)
        ? (
          al_equal(al_str(head(it)), key)
            ? true
            : (
              (al_len(key) > 0n)
                ? (
                  al_truthy((() => {
                    const c = al_at(key, 0n);
                    return (al_bool((c === 40n)) || al_bool((c === 39n)));
                  })())
                    ? al_equal(al_str(it), key)
                    : null
                )
                : null
            )
        )
        : al_equal(al_str(it), key)
    ))) {
      return xaAirOptAttrsDelLoop(tail(attrs), key, acc);
    } else {
      return xaAirOptAttrsDelLoop(tail(attrs), key, cons(it, acc));
    }
  }
}

/** Replaces or prepends a (key val) entry in an attribute list, dropping any prior binding. */
export function xaAirOptAttrsSet(attrs: readonly unknown[], key: string, val: unknown): readonly unknown[] {
  return cons([key, val], xaAirOptAttrsDelLoop(attrs, key, null));
}

/** Deletes all entries matching a key from an instruction or block attribute list. */
export function xaAirOptAttrsDel(attrs: readonly unknown[], key: string): readonly unknown[] {
  return xaAirOptAttrsDelLoop(attrs, key, null);
}

/**
 * Persistent-LCA fact-map: (vec hamt log depth)
 * log node: (vec key hamt-at-node prev-log) or nil when depth == 0.
 * Strictly monotonic updates allow O(|delta1| + |delta2|) exact join-point intersection.
 */
export function xaAirOptFmapEmpty(): readonly unknown[] {
  return [new Map(), null, 0n];
}

/** Looks up the proven fact list recorded for an SSA value name in a fact-map. */
export function xaAirOptFmapGet(fm: readonly unknown[], vn: string): readonly unknown[] {
  return (al_vec_ref(fm, 0n)).get(vn);
}

/** Stores a non-empty fact list in a fact-map while maintaining deterministic key order. */
export function xaAirOptFmapPut(fm: readonly unknown[], vn: string, flist: readonly unknown[]): readonly unknown[] {
  if ((flist === null)) {
    return fm;
  } else {
    const m = al_vec_ref(fm, 0n);
    const nm = mapPut(m, vn, flist);
    const nlog = [vn, nm, al_vec_ref(fm, 1n)];
    return [nm, nlog, al_wrap((al_vec_ref(fm, 2n) + 1n))];
  }
}

/** Records a non-empty fact list for an SSA value only if no entry already exists. */
export function xaAirOptFmapPutOnce(fm: readonly unknown[], vn: string, flist: readonly unknown[]): readonly unknown[] {
  if (((flist === null) || (al_vec_ref(fm, 0n)).has(vn))) {
    return fm;
  } else {
    return xaAirOptFmapPut(fm, vn, flist);
  }
}

/** Adds a single fact to an SSA value's entry in a fact-map without introducing duplicates. */
export function xaAirOptFmapAdd(fm: readonly unknown[], vn: unknown, f: unknown): readonly unknown[] {
  if (((vn === null) || (f === null))) {
    return fm;
  } else {
    const cur = xaAirOptFmapGet(fm, vn);
    const nfl = xaAirOptFactsAdd(cur, f);
    if (al_eq(nfl, cur)) {
      return fm;
    } else {
      return xaAirOptFmapPut(fm, vn, nfl);
    }
  }
}

/** Merges every fact from a list into an SSA value's entry in a fact-map. */
export function xaAirOptFmapAddList(fm: readonly unknown[], vn: unknown, flist: readonly unknown[]): readonly unknown[] {
  if ((flist === null)) {
    return fm;
  } else {
    return xaAirOptFmapAddList(xaAirOptFmapAdd(fm, vn, head(flist)), vn, tail(flist));
  }
}

/** Computes the set intersection of two fact lists for conservative CFG join-point merging. */
export function xaAirOptFactsInterLoop(fl1: readonly unknown[], fl2: readonly unknown[], acc: readonly unknown[]): readonly unknown[] {
  if ((fl1 === null)) {
    return reverse(acc);
  } else {
    const f = head(fl1);
    if (al_truthy(xaAirOptListHasEqP(fl2, f))) {
      return xaAirOptFactsInterLoop(tail(fl1), fl2, cons(f, acc));
    } else {
      return xaAirOptFactsInterLoop(tail(fl1), fl2, acc);
    }
  }
}

/** Walks keys in deterministic order to intersect fact lists common to both predecessor maps. */
export function xaAirOptFmapInterLoop(keys: XaAirOptStrList, m1: ReadonlyMap<unknown, unknown>, m2: ReadonlyMap<unknown, unknown>, acc: readonly unknown[]): readonly unknown[] {
  if ((keys === null)) {
    return acc;
  } else {
    const vn = head(keys);
    const fl1 = m1.get(vn);
    const fl2 = m2.get(vn);
    if (((fl1 === null) || (fl2 === null))) {
      return xaAirOptFmapInterLoop(tail(keys), m1, m2, acc);
    } else {
      const common = xaAirOptFactsInterLoop(fl1, fl2, null);
      return xaAirOptFmapInterLoop(tail(keys), m1, m2, ((common === null) ? acc : xaAirOptFmapPut(acc, vn, common)));
    }
  }
}

/** Walk two persistent update logs down to their lowest common ancestor (bounded step cap). */
export function xaAirOptLcaWalk(l1: unknown, d1: bigint, l2: unknown, d2: bigint, k1s: XaAirOptStrList, k2m: XaAirOptStrSet, steps: bigint): readonly unknown[] {
  if (al_eq(l1, l2)) {
    return [true, l1, d1, k1s, k2m];
  } else if ((steps >= 512n)) {
    return [null, null, 0n, null, null];
  } else if ((d1 > d2)) {
    return xaAirOptLcaWalk(al_vec_ref(l1, 2n), al_wrap((d1 - 1n)), l2, d2, cons(al_vec_ref(l1, 0n), k1s), k2m, al_wrap((steps + 1n)));
  } else if ((d2 > d1)) {
    return xaAirOptLcaWalk(l1, d1, al_vec_ref(l2, 2n), al_wrap((d2 - 1n)), k1s, mapPut(k2m, al_vec_ref(l2, 0n), true), al_wrap((steps + 1n)));
  } else {
    return xaAirOptLcaWalk(al_vec_ref(l1, 2n), al_wrap((d1 - 1n)), al_vec_ref(l2, 2n), al_wrap((d2 - 1n)), cons(al_vec_ref(l1, 0n), k1s), mapPut(k2m, al_vec_ref(l2, 0n), true), al_wrap((steps + 1n)));
  }
}

/** Intersects only the delta keys modified since the LCA of two persistent fact-maps. */
export function xaAirOptFmapInterDelta(k1s: XaAirOptStrList, k2m: XaAirOptStrSet, seen: XaAirOptStrSet, m1: ReadonlyMap<unknown, unknown>, m2: ReadonlyMap<unknown, unknown>, acc: readonly unknown[]): readonly unknown[] {
  if ((k1s === null)) {
    return acc;
  } else {
    const vn = head(k1s);
    if (((!k2m.has(vn)) || seen.has(vn))) {
      return xaAirOptFmapInterDelta(tail(k1s), k2m, seen, m1, m2, acc);
    } else {
      const nseen = mapPut(seen, vn, true);
      const fl1 = m1.get(vn);
      const fl2 = m2.get(vn);
      if (((fl1 === null) || (fl2 === null))) {
        return xaAirOptFmapInterDelta(tail(k1s), k2m, nseen, m1, m2, acc);
      } else {
        const common = xaAirOptFactsInterLoop(fl1, fl2, null);
        const cur = xaAirOptFmapGet(acc, vn);
        if (((common === null) || al_equal(common, cur))) {
          return xaAirOptFmapInterDelta(tail(k1s), k2m, nseen, m1, m2, acc);
        } else {
          return xaAirOptFmapInterDelta(tail(k1s), k2m, nseen, m1, m2, xaAirOptFmapPut(acc, vn, common));
        }
      }
    }
  }
}

/** Fallback cap only when two maps share no common ancestor within 512 log steps. */
export function xaAirOptJoinLimit(): bigint {
  return 1536n;
}

/** Intersects two predecessor fact-maps at a CFG join, dropping all facts above xa-air-opt-join-limit. */
export function xaAirOptFmapInter(fm1: readonly unknown[], fm2: readonly unknown[]): readonly unknown[] {
  if (al_eq(fm1, fm2)) {
    return fm1;
  } else {
    const d1 = al_vec_ref(fm1, 2n);
    const d2 = al_vec_ref(fm2, 2n);
    if (((d1 === 0n) || (d2 === 0n))) {
      return xaAirOptFmapEmpty();
    } else {
      const m1 = al_vec_ref(fm1, 0n);
      const m2 = al_vec_ref(fm2, 0n);
      if (al_eq(m1, m2)) {
        return fm1;
      } else {
        const lca = xaAirOptLcaWalk(al_vec_ref(fm1, 1n), d1, al_vec_ref(fm2, 1n), d2, null, new Map(), 0n);
        if (al_truthy(nth(0n, lca))) {
          const blog = nth(1n, lca);
          const bd = nth(2n, lca);
          const k1s = nth(3n, lca);
          const k2m = nth(4n, lca);
          const base = ((blog === null) ? xaAirOptFmapEmpty() : [al_vec_ref(blog, 1n), blog, bd]);
          if (((k1s === null) || (al_len(k2m) === 0n))) {
            return base;
          } else {
            return xaAirOptFmapInterDelta(k1s, k2m, new Map(), m1, m2, base);
          }
        } else {
          const n1 = al_len(m1);
          const n2 = al_len(m2);
          if (((n1 > xaAirOptJoinLimit()) || (n2 > xaAirOptJoinLimit()))) {
            return xaAirOptFmapEmpty();
          } else if ((n1 <= n2)) {
            return xaAirOptFmapInterLoop(mapKeys(m1), m1, m2, xaAirOptFmapEmpty());
          } else {
            return xaAirOptFmapInterLoop(mapKeys(m2), m2, m1, xaAirOptFmapEmpty());
          }
        }
      }
    }
  }
}

/** Persistent-LCA scalar map (for cint-m / shr1-m SSA metadata) */
export function xaAirOptPmapEmpty(): readonly unknown[] {
  return [new Map(), null, 0n];
}

/** Looks up a key in a persistent-LCA scalar map, returning `(t . val)` or `nil`. */
export function xaAirOptPmapGet(pm: readonly unknown[], k: string): unknown {
  return xaSbGet(k, al_vec_ref(pm, 0n));
}

/** Tests whether a key is bound in a persistent-LCA scalar map. */
export function xaAirOptPmapHasP(pm: readonly unknown[], k: string): boolean {
  return al_bool((al_vec_ref(pm, 0n)).has(k));
}

/** Inserts a key-value entry into a persistent-LCA scalar map if absent, recording a log node. */
export function xaAirOptPmapPut(pm: readonly unknown[], k: string, v: unknown): readonly unknown[] {
  if ((al_vec_ref(pm, 0n)).has(k)) {
    return pm;
  } else {
    return xaAirOptPmapAdd(pm, k, v);
  }
}

/** Extends a persistent scalar map when the caller already proved the key absent. */
export function xaAirOptPmapAdd(pm: readonly unknown[], k: string, v: unknown): readonly unknown[] {
  const nm = mapPut(al_vec_ref(pm, 0n), k, v);
  const nlog = [k, nm, al_vec_ref(pm, 1n)];
  return [nm, nlog, al_wrap((al_vec_ref(pm, 2n) + 1n))];
}

/** Intersects delta keys modified since the LCA of two persistent scalar maps. */
export function xaAirOptPmapInterDelta(k1s: XaAirOptStrList, k2m: XaAirOptStrSet, seen: XaAirOptStrSet, m1: ReadonlyMap<unknown, unknown>, m2: ReadonlyMap<unknown, unknown>, acc: readonly unknown[]): readonly unknown[] {
  if ((k1s === null)) {
    return acc;
  } else {
    const k = head(k1s);
    if (((!k2m.has(k)) || seen.has(k))) {
      return xaAirOptPmapInterDelta(tail(k1s), k2m, seen, m1, m2, acc);
    } else {
      const nseen = mapPut(seen, k, true);
      const h1 = xaSbGet(k, m1);
      const h2 = xaSbGet(k, m2);
      if (((!(h1 === null)) && (!(h2 === null)) && al_equal(tail(h1), tail(h2)))) {
        return xaAirOptPmapInterDelta(tail(k1s), k2m, nseen, m1, m2, xaAirOptPmapPut(acc, k, tail(h1)));
      } else {
        return xaAirOptPmapInterDelta(tail(k1s), k2m, nseen, m1, m2, acc);
      }
    }
  }
}

/** Intersects two scalar maps over an explicit key list when LCA fallback triggers. */
export function xaAirOptPmapInterKeys(keys: XaAirOptStrList, m1: ReadonlyMap<unknown, unknown>, m2: ReadonlyMap<unknown, unknown>, acc: readonly unknown[]): readonly unknown[] {
  if ((keys === null)) {
    return acc;
  } else {
    const k = head(keys);
    const h1 = xaSbGet(k, m1);
    const h2 = xaSbGet(k, m2);
    if (((!(h1 === null)) && (!(h2 === null)) && al_equal(tail(h1), tail(h2)))) {
      return xaAirOptPmapInterKeys(tail(keys), m1, m2, xaAirOptPmapPut(acc, k, tail(h1)));
    } else {
      return xaAirOptPmapInterKeys(tail(keys), m1, m2, acc);
    }
  }
}

/** Intersects two persistent-LCA scalar maps at a CFG join point. */
export function xaAirOptPmapInter(pm1: readonly unknown[], pm2: readonly unknown[]): readonly unknown[] {
  if (al_eq(pm1, pm2)) {
    return pm1;
  } else {
    const d1 = al_vec_ref(pm1, 2n);
    const d2 = al_vec_ref(pm2, 2n);
    if (((d1 === 0n) || (d2 === 0n))) {
      return xaAirOptPmapEmpty();
    } else {
      const m1 = al_vec_ref(pm1, 0n);
      const m2 = al_vec_ref(pm2, 0n);
      if (al_eq(m1, m2)) {
        return pm1;
      } else {
        const lca = xaAirOptLcaWalk(al_vec_ref(pm1, 1n), d1, al_vec_ref(pm2, 1n), d2, null, new Map(), 0n);
        if (al_truthy(nth(0n, lca))) {
          const blog = nth(1n, lca);
          const bd = nth(2n, lca);
          const k1s = nth(3n, lca);
          const k2m = nth(4n, lca);
          const base = ((blog === null) ? xaAirOptPmapEmpty() : [al_vec_ref(blog, 1n), blog, bd]);
          if (((k1s === null) || (al_len(k2m) === 0n))) {
            return base;
          } else {
            return xaAirOptPmapInterDelta(k1s, k2m, new Map(), m1, m2, base);
          }
        } else {
          const n1 = al_len(m1);
          const n2 = al_len(m2);
          if (((n1 > xaAirOptJoinLimit()) || (n2 > xaAirOptJoinLimit()))) {
            return xaAirOptPmapEmpty();
          } else if ((n1 <= n2)) {
            return xaAirOptPmapInterKeys(mapKeys(m1), m1, m2, xaAirOptPmapEmpty());
          } else {
            return xaAirOptPmapInterKeys(mapKeys(m2), m2, m1, xaAirOptPmapEmpty());
          }
        }
      }
    }
  }
}

/**
 * Generic operand substitution (subst maps vname -> operand)
 * Transitively resolves a 'var operand through a substitution map (capped at 64 hops against cycles).
 */
export function xaAirOptSubstResolve(opnd: unknown, subst: unknown, steps: unknown): unknown {
  if (((steps >= 64n) || (!pairp(opnd)) || (!(al_eq(head(opnd), sym("var")))))) {
    return opnd;
  } else {
    const rep = subst.get(nth(1n, opnd));
    if ((rep === null)) {
      return opnd;
    } else {
      return xaAirOptSubstResolve(rep, subst, al_wrap((steps + 1n)));
    }
  }
}

/** Rewrites a target's edge arguments only when an actual copy substitution is present. */
export function xaAirOptSubstBlkref(opnd: unknown, subst: unknown): unknown {
  if ((pairp(opnd) && al_eq(head(opnd), sym("blk-ref")))) {
    const args = nth(2n, opnd);
    const nargs = xaAirOptSubstOpsIfChanged(args, args, subst);
    if (al_eq(args, nargs)) {
      return opnd;
    } else {
      return [sym("blk-ref"), nth(1n, opnd), nargs];
    }
  } else {
    return opnd;
  }
}

/** Rewrites a single operand ('var, 'blk-ref, or 'sw-arm) through a value-substitution map. */
export function xaAirOptSubstOp(opnd: unknown, subst: unknown): unknown {
  if ((!pairp(opnd))) {
    return opnd;
  } else {
    const tag = head(opnd);
    if (al_eq(tag, sym("var"))) {
      return xaAirOptSubstResolve(opnd, subst, 0n);
    } else if (al_eq(tag, sym("blk-ref"))) {
      return xaAirOptSubstBlkref(opnd, subst);
    } else if (al_eq(tag, sym("sw-arm"))) {
      const r0 = xaAirOptSubstBlkref(nth(2n, opnd), subst);
      if (al_eq(r0, nth(2n, opnd))) {
        return opnd;
      } else {
        return [sym("sw-arm"), nth(1n, opnd), r0];
      }
    } else {
      return opnd;
    }
  }
}

/** Copies the known-unchanged prefix onto a reversed operand accumulator without looking up any substitutions. */
// local
function xaAirOptSubstOpsPrefixRev(ops: unknown, until: unknown, acc: unknown): unknown {
  if (al_eq(ops, until)) {
    return acc;
  } else {
    return xaAirOptSubstOpsPrefixRev(tail(ops), until, cons(head(ops), acc));
  }
}

/** Reuses unchanged operands, copying the prefix only at the first replacement. */
// local
function xaAirOptSubstOpsIfChanged(ops: unknown, orig: unknown, subst: unknown): unknown {
  if ((ops === null)) {
    return orig;
  } else {
    const op = head(ops);
    const next = xaAirOptSubstOp(op, subst);
    if (al_eq(op, next)) {
      return xaAirOptSubstOpsIfChanged(tail(ops), orig, subst);
    } else {
      return xaAirOptSubstOps(tail(ops), subst, cons(next, xaAirOptSubstOpsPrefixRev(orig, ops, null)));
    }
  }
}

/** Applies operand substitution across an instruction or terminator operand list in order. */
export function xaAirOptSubstOps(ops: unknown, subst: unknown, acc: unknown): unknown {
  if ((ops === null)) {
    return reverse(acc);
  } else {
    return xaAirOptSubstOps(tail(ops), subst, cons(xaAirOptSubstOp(head(ops), subst), acc));
  }
}

/** Checks whether any fact in a list is a ("len-of" v) whose referenced variable appears in subst. */
export function xaAirOptSubstFactsNeedP(facts: unknown, subst: unknown): unknown {
  if ((facts === null)) {
    return null;
  } else if ((pairp(head(facts)) &&
    al_equal(head(head(facts)), "len-of") &&
    pairp(tail(head(facts))) &&
    subst.has(nth(1n, head(facts))))) {
    return true;
  } else {
    return xaAirOptSubstFactsNeedP(tail(facts), subst);
  }
}

/** Rewrites ("len-of" v) variable references inside an instruction's fact list through subst (dropping non-var rewrites). */
export function xaAirOptSubstFacts(facts: unknown, subst: unknown, acc: unknown): unknown {
  if ((facts === null)) {
    return reverse(acc);
  } else {
    const f = head(facts);
    if ((pairp(f) && al_equal(head(f), "len-of") && pairp(tail(f)) && subst.has(nth(1n, f)))) {
      const rep = xaAirOptSubstResolve([sym("var"), nth(1n, f)], subst, 0n);
      return xaAirOptSubstFacts(tail(facts), subst, ((pairp(rep) && al_eq(head(rep), sym("var"))) ? cons(["len-of", head(tail(rep))], acc) : acc));
    } else {
      return xaAirOptSubstFacts(tail(facts), subst, cons(f, acc));
    }
  }
}

/**
 * Rewrites an instruction's operands and ("len-of" v) facts via a substitution map, keeping h.refine's first arg a 'var
 * so verifier invariants hold when a refined value folds to a constant.
 */
export function xaAirOptSubstInst(ins: unknown, subst: unknown): unknown {
  if ((al_len(subst) === 0n)) {
    return ins;
  } else {
    const ia = (pairp(ins) ? tail(ins) : null);
    const ib = (pairp(ia) ? tail(ia) : null);
    const ic = (pairp(ib) ? tail(ib) : null);
    const args = (pairp(ic) ? head(ic) : null);
    const id = (pairp(ic) ? tail(ic) : null);
    const facts = (pairp(id) ? head(id) : null);
    const nargs = xaAirOptSubstOpsIfChanged(args, args, subst);
    const nfacts = (
      (pairp(facts) && al_truthy(xaAirOptSubstFactsNeedP(facts, subst)))
        ? xaAirOptSubstFacts(facts, subst, null)
        : facts
    );
    if ((al_eq(nargs, args) && al_eq(nfacts, facts))) {
      return ins;
    } else {
      const op = (pairp(ib) ? head(ib) : null);
      const ie = (pairp(id) ? tail(id) : null);
      const ig = (pairp(ie) ? tail(ie) : null);
      const keptArgs = (
        ((!(al_eq(args, nargs))) &&
          pairp(nargs) &&
          (al_equal(op, "h.refine") || al_eq(op, sym("h.refine"))) &&
          (!(al_eq(xaAirVOpTag(head(nargs)), sym("var")))))
          ? cons(head(args), tail(nargs))
          : nargs
      );
      return xaAirMkInst(
        (pairp(ia) ? head(ia) : null),
        op,
        keptArgs,
        nfacts,
        (pairp(ie) ? head(ie) : null),
        (pairp(ig) ? head(ig) : null)
      );
    }
  }
}

/** Applies operand substitution to every instruction in a block's instruction vector. */
export function xaAirOptSubstInstsLoop(insts: unknown, i: unknown, n: unknown, subst: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return xaAirListToVec(reverse(acc));
  } else {
    return xaAirOptSubstInstsLoop(insts, al_wrap((i + 1n)), n, subst, cons(xaAirOptSubstInst(al_vec_ref(insts, i), subst), acc));
  }
}

/** Applies operand substitution to all operands and block-reference args of a block terminator. */
export function xaAirOptSubstTerm(term: unknown, subst: unknown): unknown {
  if (((term === null) || (al_len(subst) === 0n))) {
    return term;
  } else {
    const args = xaAirTermArgs(term);
    const nargs = xaAirOptSubstOpsIfChanged(args, args, subst);
    if (al_eq(nargs, args)) {
      return term;
    } else {
      return xaAirMkTerm(xaAirTermOp(term), nargs, xaAirTermSrc(term), xaAirTermAttrs(term));
    }
  }
}

/** Reuses unchanged instruction vectors without re-analyzing the unchanged prefix when an edit is found. */
// local
function xaAirOptSubstInstsIfChanged(insts: readonly unknown[], i: bigint, n: bigint, subst: unknown): unknown {
  if ((i >= n)) {
    return insts;
  } else {
    const ins = al_vec_ref(insts, i);
    const next = xaAirOptSubstInst(ins, subst);
    if (al_eq(ins, next)) {
      return xaAirOptSubstInstsIfChanged(insts, al_wrap((i + 1n)), n, subst);
    } else {
      return xaAirOptSubstInstsLoop(insts, al_wrap((i + 1n)), n, subst, cons(next, xaAirOptGvnPrefix(insts, 0n, i, null)));
    }
  }
}

/** Finalizes deferred copy/elision substitutions across every instruction and terminator in a block vector. */
export function xaAirOptApplySubstBlks(blocks: unknown, b: unknown, nb: unknown, subst: unknown, acc: unknown): unknown {
  if ((b >= nb)) {
    return xaAirListToVec(reverse(acc));
  } else {
    const blk = al_vec_ref(blocks, b);
    const ba = (pairp(blk) ? tail(blk) : null);
    const bb = (pairp(ba) ? tail(ba) : null);
    const bc = (pairp(bb) ? tail(bb) : null);
    const bd = (pairp(bc) ? tail(bc) : null);
    const insts = (pairp(bd) ? head(bd) : null);
    const be = (pairp(bd) ? tail(bd) : null);
    const term = (pairp(be) ? head(be) : null);
    const bf = (pairp(be) ? tail(be) : null);
    const ninsts = xaAirOptSubstInstsIfChanged(insts, 0n, al_len(insts), subst);
    const nterm = xaAirOptSubstTerm(term, subst);
    const nblk = (
      (al_eq(ninsts, insts) && al_eq(nterm, term))
        ? blk
        : xaAirMkBlk(
          (pairp(ba) ? head(ba) : null),
          (pairp(bb) ? head(bb) : null),
          (pairp(bc) ? head(bc) : null),
          ninsts,
          nterm,
          (pairp(bf) ? head(bf) : null)
        )
    );
    return xaAirOptApplySubstBlks(blocks, al_wrap((b + 1n)), nb, subst, cons(nblk, acc));
  }
}

/**
 * Rebuild valtbl, valord, blkidx cleanly from blocks vector
 * Registers a block's SSA parameters into the rebuilt value table and declaration-order list.
 */
export function xaAirOptRegParamsVt(params: unknown, blkId: unknown, valtbl: unknown, valordRev: unknown, vid: unknown): unknown {
  if ((params === null)) {
    return [valtbl, valordRev, vid];
  } else {
    const p = head(params);
    const pname = nth(0n, p);
    const pty = nth(1n, p);
    const pfacts = nth(2n, p);
    return xaAirOptRegParamsVt(tail(params), blkId, mapPut(valtbl, pname, [vid, pty, pfacts, blkId, -1n, "param"]), cons(pname, valordRev), al_wrap((vid + 1n)));
  }
}

/** Registers an instruction's destination SSA values into the rebuilt value table with def coordinates. */
export function xaAirOptRegDstsVt(dsts: unknown, op: unknown, facts: unknown, blkId: unknown, idx: unknown, valtbl: unknown, valordRev: unknown, vid: unknown): unknown {
  if ((dsts === null)) {
    return [valtbl, valordRev, vid];
  } else {
    const d = head(dsts);
    const dname = nth(0n, d);
    const dty = nth(1n, d);
    return xaAirOptRegDstsVt(tail(dsts), op, facts, blkId, idx, mapPut(valtbl, dname, [vid, dty, facts, blkId, idx, op]), cons(dname, valordRev), al_wrap((vid + 1n)));
  }
}

/**
 * Scans a block's instruction vector to populate the rebuilt value table and value-order list,
 * inlining the common 0-dst and 1-dst cases to avoid per-instruction helper tuple allocation and walking
 * the air-inst spine once for dsts, op and facts instead of once per accessor call.
 */
// local
function xaAirOptRegInstsVt(insts: readonly unknown[], i: bigint, n: bigint, blkId: bigint, valtbl: unknown, valordRev: unknown, vid: unknown): unknown {
  if ((i >= n)) {
    return [valtbl, valordRev, vid];
  } else {
    const ins = al_vec_ref(insts, i);
    const ia = (pairp(ins) ? tail(ins) : null);
    const dsts = (pairp(ia) ? head(ia) : null);
    if ((dsts === null)) {
      return xaAirOptRegInstsVt(insts, al_wrap((i + 1n)), n, blkId, valtbl, valordRev, vid);
    } else {
      const ib = (pairp(ia) ? tail(ia) : null);
      const op = (pairp(ib) ? head(ib) : null);
      const ic = (pairp(ib) ? tail(ib) : null);
      const id = (pairp(ic) ? tail(ic) : null);
      const facts = (pairp(id) ? head(id) : null);
      if ((tail(dsts) === null)) {
        const d = head(dsts);
        const dname = nth(0n, d);
        const dty = nth(1n, d);
        return xaAirOptRegInstsVt(insts, al_wrap((i + 1n)), n, blkId, mapPut(valtbl, dname, [vid, dty, facts, blkId, i, op]), cons(dname, valordRev), al_wrap((vid + 1n)));
      } else {
        const st = xaAirOptRegDstsVt(dsts, op, facts, blkId, i, valtbl, valordRev, vid);
        return xaAirOptRegInstsVt(insts, al_wrap((i + 1n)), n, blkId, nth(0n, st), nth(1n, st), nth(2n, st));
      }
    }
  }
}

/** Renumbers blocks contiguously from 0 while rebuilding blkidx, valtbl, and valord. */
export function xaAirOptRebuildBlksLoop(blocks: unknown, b: unknown, nb: unknown, blkAcc: unknown, valtbl: unknown, valordRev: unknown, vid: unknown, blkidx: unknown): unknown {
  if ((b >= nb)) {
    return [xaAirListToVec(reverse(blkAcc)), valtbl, reverse(valordRev), blkidx];
  } else {
    const blk0 = al_vec_ref(blocks, b);
    const ba = (pairp(blk0) ? tail(blk0) : null);
    const bid = (pairp(ba) ? head(ba) : null);
    const bb = (pairp(ba) ? tail(ba) : null);
    const bname = (pairp(bb) ? head(bb) : null);
    const bc = (pairp(bb) ? tail(bb) : null);
    const bparams = (pairp(bc) ? head(bc) : null);
    const bd = (pairp(bc) ? tail(bc) : null);
    const insts = (pairp(bd) ? head(bd) : null);
    const be = (pairp(bd) ? tail(bd) : null);
    const nblk = (
      (bid === b)
        ? blk0
        : xaAirMkBlk(
          b,
          bname,
          bparams,
          insts,
          (pairp(be) ? head(be) : null),
          (() => {
            const bf = (pairp(be) ? tail(be) : null);
            if (pairp(bf)) {
              return head(bf);
            } else {
              return null;
            }
          })()
        )
    );
    const nblkidx = mapPut(blkidx, bname, b);
    const stp = xaAirOptRegParamsVt(bparams, b, valtbl, valordRev, vid);
    const sti = xaAirOptRegInstsVt(insts, 0n, al_len(insts), b, nth(0n, stp), nth(1n, stp), nth(2n, stp));
    return xaAirOptRebuildBlksLoop(blocks, al_wrap((b + 1n)), nb, cons(nblk, blkAcc), nth(0n, sti), nth(1n, sti), nth(2n, sti), nblkidx);
  }
}

/** Reconstructs an AIR function record with fresh valtbl, valord, and blkidx after IR rewrites. */
export function xaAirOptRebuildFn(fn: unknown, blocks: unknown): unknown {
  const bi = xaAirOptRebuildBlksLoop(blocks, 0n, al_len(blocks), null, new Map(), null, 0n, new Map());
  return xaAirMkFn(
    xaAirFnName(fn),
    xaAirFnParams(fn),
    xaAirFnRets(fn),
    xaAirFnEffects(fn),
    xaAirFnCaps(fn),
    nth(0n, bi),
    nth(1n, bi),
    nth(2n, bi),
    nth(3n, bi),
    xaAirFnAttrs(fn)
  );
}

/**
 * The valtbl and valord walk of xa-air-opt-rebuild-blks-loop for blocks already numbered by position; returns
 * `(valtbl valord)`, or nil as soon as a block's id differs from its index. Walks the air-blk spine once for
 * id, params and insts.
 */
export function xaAirOptRebuildVtLoop(blocks: unknown, b: bigint, nb: bigint, valtbl: unknown, valordRev: unknown, vid: bigint): unknown {
  if ((b >= nb)) {
    return [valtbl, reverse(valordRev)];
  } else {
    const blk = al_vec_ref(blocks, b);
    const ba = (pairp(blk) ? tail(blk) : null);
    if ((!(al_equal((pairp(ba) ? head(ba) : null), b)))) {
      return null;
    } else {
      const bb = (pairp(ba) ? tail(ba) : null);
      const bc = (pairp(bb) ? tail(bb) : null);
      const bparams = (pairp(bc) ? head(bc) : null);
      const bd = (pairp(bc) ? tail(bc) : null);
      const insts = (pairp(bd) ? head(bd) : null);
      const stp = xaAirOptRegParamsVt(bparams, b, valtbl, valordRev, vid);
      const sti = xaAirOptRegInstsVt(insts, 0n, al_len(insts), b, nth(0n, stp), nth(1n, stp), nth(2n, stp));
      return xaAirOptRebuildVtLoop(blocks, al_wrap((b + 1n)), nb, nth(0n, sti), nth(1n, sti), nth(2n, sti));
    }
  }
}

/**
 * xa-air-opt-rebuild-fn for blocks whose `blkidx` (name -> index) is already known, as after pruning: rebuilds only
 * valtbl and valord, falling back to the full rebuild when a block id does not match its position.
 */
export function xaAirOptRebuildFnBi(fn: unknown, blocks: unknown, blkidx: unknown): unknown {
  const vr = xaAirOptRebuildVtLoop(blocks, 0n, al_len(blocks), new Map(), null, 0n);
  if ((vr === null)) {
    return xaAirOptRebuildFn(fn, blocks);
  } else {
    return xaAirMkFn(
      xaAirFnName(fn),
      xaAirFnParams(fn),
      xaAirFnRets(fn),
      xaAirFnEffects(fn),
      xaAirFnCaps(fn),
      blocks,
      nth(0n, vr),
      nth(1n, vr),
      blkidx,
      xaAirFnAttrs(fn)
    );
  }
}

/**
 * Fast RPO-only CFG helper (skips preds, in-edges, htargets, and idom)
 * Fast fixnum membership check over a short list of block IDs.
 */
export function xaAirOptIntInListP(x: unknown, xs: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else if ((head(xs) === x)) {
    return true;
  } else {
    return xaAirOptIntInListP(x, tail(xs));
  }
}

/** Populates a hash set from a list of block IDs when a block exceeds the linear dedup threshold. */
export function xaAirOptIntsToMap(xs: unknown, m: unknown): unknown {
  if ((xs === null)) {
    return m;
  } else {
    return xaAirOptIntsToMap(tail(xs), mapPut(m, head(xs), true));
  }
}

/** Scans terminator or h.catch.enter operands for blk-ref and sw-arm targets, deduplicating in first-seen order. */
export function xaAirOptBlkSuccsArgs(args: unknown, blkidx: unknown, acc: unknown, seen: unknown, cnt: unknown): unknown {
  if ((args === null)) {
    return [acc, seen, cnt];
  } else {
    const a = head(args);
    const tag = (pairp(a) ? head(a) : null);
    const bid = (al_eq(tag, sym("blk-ref")) ? blkidx.get(nth(1n, a)) : (al_eq(tag, sym("sw-arm")) ? (() => {
      const bref = nth(2n, a);
      if ((pairp(bref) && al_eq(head(bref), sym("blk-ref")))) {
        return blkidx.get(nth(1n, bref));
      } else {
        return null;
      }
    })() : null));
    if ((bid === null)) {
      return xaAirOptBlkSuccsArgs(tail(args), blkidx, acc, seen, cnt);
    } else if ((seen === null)) {
      if (al_truthy(xaAirOptIntInListP(bid, acc))) {
        return xaAirOptBlkSuccsArgs(tail(args), blkidx, acc, null, cnt);
      } else {
        const nacc = cons(bid, acc);
        const ncnt = al_wrap((cnt + 1n));
        const nseen = ((ncnt >= 8n) ? xaAirOptIntsToMap(nacc, new Map()) : null);
        return xaAirOptBlkSuccsArgs(tail(args), blkidx, nacc, nseen, ncnt);
      }
    } else if (seen.has(bid)) {
      return xaAirOptBlkSuccsArgs(tail(args), blkidx, acc, seen, cnt);
    } else {
      return xaAirOptBlkSuccsArgs(tail(args), blkidx, cons(bid, acc), mapPut(seen, bid, true), al_wrap((cnt + 1n)));
    }
  }
}

/** Scans block instructions for h.catch.enter and h.case targets without allocating per-block maps. */
export function xaAirOptBlkSuccsInsts(insts: unknown, i: unknown, n: unknown, blkidx: unknown, acc: unknown, seen: unknown, cnt: unknown): unknown {
  if ((i >= n)) {
    return acc;
  } else {
    const ins = al_vec_ref(insts, i);
    const op = xaAirInstOp(ins);
    if ((al_equal(op, "h.catch.enter") ||
      al_eq(op, sym("h.catch.enter")) ||
      al_equal(op, "h.case") ||
      al_eq(op, sym("h.case")))) {
      const res = xaAirOptBlkSuccsArgs(xaAirInstArgs(ins), blkidx, acc, seen, cnt);
      return xaAirOptBlkSuccsInsts(insts, al_wrap((i + 1n)), n, blkidx, nth(0n, res), nth(1n, res), nth(2n, res));
    } else {
      return xaAirOptBlkSuccsInsts(insts, al_wrap((i + 1n)), n, blkidx, acc, seen, cnt);
    }
  }
}

/** Checks whether any instruction in insts[i..n) is an h.case body-level dispatch. */
// local
function xaAirOptInstsHasHcaseP(insts: readonly unknown[], i: bigint, n: bigint): boolean {
  if ((i >= n)) {
    return null;
  } else {
    const op = xaAirInstOp(al_vec_ref(insts, i));
    if ((al_equal(op, "h.case") || al_eq(op, sym("h.case")))) {
      return true;
    } else {
      return xaAirOptInstsHasHcaseP(insts, al_wrap((i + 1n)), n);
    }
  }
}

/** Checks whether any block in `rpo` contains an h.case instruction whose arm targets must remain live. */
// local
function xaAirOptRpoHasHcaseP(rpo: unknown, blocks: readonly unknown[]): boolean {
  if ((rpo === null)) {
    return null;
  } else {
    const insts = xaAirBlkInsts(al_vec_ref(blocks, head(rpo)));
    if (al_truthy(xaAirOptInstsHasHcaseP(insts, 0n, al_len(insts)))) {
      return true;
    } else {
      return xaAirOptRpoHasHcaseP(tail(rpo), blocks);
    }
  }
}

/** Checks in O(B) whether any block carries the "handler" attribute (required for h.catch.enter targets). */
export function xaAirOptHasHandlerP(blocks: unknown, b: unknown, nb: unknown): unknown {
  if ((b >= nb)) {
    return null;
  } else {
    const blk = al_vec_ref(blocks, b);
    const ba = (pairp(blk) ? tail(blk) : null);
    const bb = (pairp(ba) ? tail(ba) : null);
    const bc = (pairp(bb) ? tail(bb) : null);
    const bd = (pairp(bc) ? tail(bc) : null);
    const be = (pairp(bd) ? tail(bd) : null);
    const bf = (pairp(be) ? tail(be) : null);
    if (al_truthy(xaAirOptTagsHasP((pairp(bf) ? head(bf) : null), "handler"))) {
      return true;
    } else {
      return xaAirOptHasHandlerP(blocks, al_wrap((b + 1n)), nb);
    }
  }
}

/**
 * Successor IDs of terminator operands with at most two distinct `blk-ref` targets (the `jump` / `br` shapes),
 * exactly as xa-air-opt-blk-succs-args lists them, without its bookkeeping tuple; 'slow for a `sw-arm` or a third
 * distinct target.
 */
export function xaAirOptBlkSuccs2(args: unknown, blkidx: unknown, s1: unknown, s2: unknown): unknown {
  if ((args === null)) {
    if ((s1 === null)) {
      return null;
    } else if ((s2 === null)) {
      return [s1];
    } else {
      return [s1, s2];
    }
  } else {
    const a = head(args);
    const tag = (pairp(a) ? head(a) : null);
    if (al_eq(tag, sym("blk-ref"))) {
      const bid = blkidx.get(nth(1n, a));
      if ((bid === null)) {
        return xaAirOptBlkSuccs2(tail(args), blkidx, s1, s2);
      } else if ((s1 === null)) {
        return xaAirOptBlkSuccs2(tail(args), blkidx, bid, null);
      } else if ((bid === s1)) {
        return xaAirOptBlkSuccs2(tail(args), blkidx, s1, s2);
      } else if ((s2 === null)) {
        return xaAirOptBlkSuccs2(tail(args), blkidx, s1, bid);
      } else if ((bid === s2)) {
        return xaAirOptBlkSuccs2(tail(args), blkidx, s1, s2);
      } else {
        return sym("slow");
      }
    } else if (al_eq(tag, sym("sw-arm"))) {
      return sym("slow");
    } else {
      return xaAirOptBlkSuccs2(tail(args), blkidx, s1, s2);
    }
  }
}

/** Collects a block's deduplicated successor IDs from its terminator and (only when scan-insts-p) h.catch.enter ops. */
export function xaAirOptBlkSuccsOpt(blk: unknown, blkidx: unknown, scanInstsP: unknown): unknown {
  const term = (al_truthy(scanInstsP) ? null : xaAirBlkTerm(blk));
  const fast = (
    (al_truthy(scanInstsP) || (blkidx === null) || (term === null))
      ? sym("slow")
      : xaAirOptBlkSuccs2(xaAirTermArgs(term), blkidx, null, null)
  );
  if ((!(al_eq(fast, sym("slow"))))) {
    return fast;
  } else {
    return xaAirOptBlkSuccsGen(blk, blkidx, scanInstsP);
  }
}

/** General case of xa-air-opt-blk-succs-opt. */
export function xaAirOptBlkSuccsGen(blk: unknown, blkidx: unknown, scanInstsP: unknown): unknown {
  if ((blkidx === null)) {
    return null;
  } else {
    const term = xaAirBlkTerm(blk);
    const tres = ((term === null) ? null : xaAirOptBlkSuccsArgs(xaAirTermArgs(term), blkidx, null, null, 0n));
    const acc0 = ((tres === null) ? null : nth(0n, tres));
    const seen0 = ((tres === null) ? null : nth(1n, tres));
    const cnt0 = ((tres === null) ? 0n : nth(2n, tres));
    const acc = (
      al_truthy(scanInstsP)
        ? (() => {
          const insts = xaAirBlkInsts(blk);
          return xaAirOptBlkSuccsInsts(insts, 0n, al_len(insts), blkidx, acc0, seen0, cnt0);
        })()
        : acc0
    );
    if (((acc === null) || (tail(acc) === null))) {
      return acc;
    } else {
      return reverse(acc);
    }
  }
}

/** Collects a block's deduplicated successor IDs directly from its terminator and any h.catch.enter ops. */
export function xaAirOptBlkSuccs(blk: unknown, blkidx: unknown): unknown {
  return xaAirOptBlkSuccsOpt(blk, blkidx, true);
}

/** Maps each reachable block ID in an RPO list to its 0-based RPO rank using direct map updates. */
export function xaAirOptBuildRpoNum(rpo: unknown, idx: unknown, m: unknown): unknown {
  if ((rpo === null)) {
    return m;
  } else {
    return xaAirOptBuildRpoNum(tail(rpo), al_wrap((idx + 1n)), mapPut(m, head(rpo), idx));
  }
}

/**
 * Fills a dense RPO rank table in place: slot `b` holds block `b`'s rank (-1 when unreachable) and the last slot the
 * number of reachable blocks.
 */
// local
/** @unique v: !i64-vec, -> !i64-vec */
function xaAirOptRnFill(rpo: unknown, idx: bigint, v: bigint[]): bigint[] {
  if ((rpo === null)) {
    return i64VecSet(v, al_wrap((al_len(v) - 1n)), idx);
  } else {
    return xaAirOptRnFill(tail(rpo), al_wrap((idx + 1n)), i64VecSet(v, head(rpo), idx));
  }
}

/**
 * RPO rank table of the reachable blocks `rpo` of an `nb`-block CFG: the dense table of xa-air-opt-rn-fill up to the
 * dense cap, else the block -> rank map. Read it only through xa-air-opt-rn-get, -has and -count.
 */
export function xaAirOptRpoRank(rpo: unknown, nb: bigint): unknown {
  if ((nb <= xaAirOptDenseCap())) {
    return xaAirOptRnFill(rpo, 0n, new Array(al_idx(al_wrap((nb + 1n)))).fill(-1n));
  } else {
    return xaAirOptBuildRpoNum(rpo, 0n, new Map());
  }
}

/** RPO rank of block `b` in a rank table, or nil when `b` is unreachable or not a block of the table's CFG. */
export function xaAirOptRnGet(rn: unknown, b: unknown): unknown {
  if (Array.isArray(rn)) {
    if ((numberp(b) && (b >= 0n) && (b < al_wrap((al_len(rn) - 1n))))) {
      const r = al_vec_ref(rn, b);
      if ((r < 0n)) {
        return null;
      } else {
        return r;
      }
    } else {
      return null;
    }
  } else {
    return rn.get(b);
  }
}

/** True when block `b` is reachable in a rank table. */
export function xaAirOptRnHas(rn: unknown, b: unknown): unknown {
  if (Array.isArray(rn)) {
    return al_bool((!(xaAirOptRnGet(rn, b) === null)));
  } else {
    return al_bool(rn.has(b));
  }
}

/** Number of reachable blocks recorded in a rank table. */
export function xaAirOptRnCount(rn: unknown): unknown {
  if (Array.isArray(rn)) {
    return al_vec_ref(rn, al_wrap((al_len(rn) - 1n)));
  } else {
    return al_len(rn);
  }
}

/** The block -> rank map of a rank table, for consumers outside this module (dominator construction). */
export function xaAirOptRnMap(rpo: unknown, rn: unknown): unknown {
  if (Array.isArray(rn)) {
    return xaAirOptBuildRpoNum(rpo, 0n, new Map());
  } else {
    return rn;
  }
}

/**
 * Successor list of block `s`: computed from the block when `succs` is nil, else read from the precomputed table (a
 * vector of successor lists indexed by block id, or a block -> successors map).
 */
export function xaAirOptSuccsAt(succs: unknown, s: unknown, blocks: unknown, blkidx: unknown, scanInstsP: unknown): unknown {
  if ((succs === null)) {
    return xaAirOptBlkSuccsOpt(al_vec_ref(blocks, s), blkidx, scanInstsP);
  } else if (vecp(succs)) {
    return al_vec_ref(succs, s);
  } else {
    return succs.get(s);
  }
}

/**
 * Iterative postorder DFS with dense visitation marks. The current cursor stays in arguments;
 * a saved frame whose last successor is being visited needs only its block ID.
 */
// local
/** @unique seen: !i64-vec */
function xaAirOptRpoDfsDense(b: unknown, edges: unknown, parents: unknown, seen: bigint[], post: unknown, blocks: unknown, blkidx: unknown, scanInstsP: unknown, succs: unknown): unknown {
  if ((edges === null)) {
    const next = cons(b, post);
    if ((parents === null)) {
      return next;
    } else {
      const frame = head(parents);
      if (pairp(frame)) {
        return xaAirOptRpoDfsDense(head(frame), tail(frame), tail(parents), seen, next, blocks, blkidx, scanInstsP, succs);
      } else {
        return xaAirOptRpoDfsDense(frame, null, tail(parents), seen, next, blocks, blkidx, scanInstsP, succs);
      }
    }
  } else {
    const s = head(edges);
    const more = tail(edges);
    if ((al_vec_ref(seen, s) === 0n)) {
      const ss = xaAirOptSuccsAt(succs, s, blocks, blkidx, scanInstsP);
      return xaAirOptRpoDfsDense(s, ss, cons(((more === null) ? b : cons(b, more)), parents), i64VecSet(seen, s, 1n), post, blocks, blkidx, scanInstsP, succs);
    } else {
      return xaAirOptRpoDfsDense(b, more, parents, seen, post, blocks, blkidx, scanInstsP, succs);
    }
  }
}

/** For large CFGs, build a sparse successor table instead of copying a large visitation vector in Stage 0. */
// local
function xaAirOptRpoSuccs(blocks: unknown, b: unknown, nb: unknown, blkidx: unknown, scanInstsP: unknown, acc: unknown): unknown {
  if ((b >= nb)) {
    return acc;
  } else {
    const ss = xaAirOptBlkSuccsOpt(al_vec_ref(blocks, b), blkidx, scanInstsP);
    return xaAirOptRpoSuccs(blocks, al_wrap((b + 1n)), nb, blkidx, scanInstsP, ((ss === null) ? acc : mapPut(acc, b, ss)));
  }
}

/**
 * Largest block or value count given a dense in-place `!i64-vec` scratch table: 4000 slots (32000 bytes) stay below the
 * 32 KiB young-generation object limit, and bound the whole-vector copy each `i64-vec-set` makes in the Stage-0 VM.
 */
export function xaAirOptDenseCap(): bigint {
  return 4000n;
}

/** Start RPO at entry, with bounded dense scratch space and a sparse fallback for larger CFGs. */
// local
function xaAirOptRpoDense(blocks: unknown, blkidx: unknown, scanInstsP: unknown, succs: unknown): unknown {
  const nb = al_len(blocks);
  if ((nb <= 0n)) {
    return null;
  } else {
    const s0 = xaAirOptSuccsAt(succs, 0n, blocks, blkidx, scanInstsP);
    if ((s0 === null)) {
      return [0n];
    } else if ((nb <= xaAirOptDenseCap())) {
      return xaAirOptRpoDfsDense(0n, s0, null, i64VecSet(new Array(al_idx(nb)).fill(0n), 0n, 1n), null, blocks, blkidx, scanInstsP, succs);
    } else {
      const sm = (
        (succs === null)
          ? xaAirOptRpoSuccs(blocks, 1n, nb, blkidx, scanInstsP, mapPut(new Map(), 0n, s0))
          : succs
      );
      return xaAirVDfsRpoLoop([cons(0n, s0)], mapPut(new Map(), 0n, true), null, sm);
    }
  }
}

/** Computes reachable RPO ordering and block-to-RPO-rank map from entry block 0, skipping instruction scans when no handler exists. */
export function xaAirOptBlksRpoOpt(blocks: unknown, blkidx: unknown, hasHnd: unknown): unknown {
  const rpo = xaAirOptRpoDense(blocks, blkidx, hasHnd, null);
  return cons(rpo, xaAirOptRpoRank(rpo, al_len(blocks)));
}

/** Computes reachable RPO ordering and block-to-RPO-rank map from entry block 0 without full CFG/idom. */
export function xaAirOptBlksRpo(blocks: unknown, blkidx: unknown): unknown {
  const hasHnd = xaAirOptHasHandlerP(blocks, 0n, al_len(blocks));
  return xaAirOptBlksRpoOpt(blocks, blkidx, hasHnd);
}

/** Returns the reachable RPO block list and RPO rank map for an AIR function. */
export function xaAirOptFnRpo(fn: unknown): unknown {
  return xaAirOptBlksRpo(xaAirFnBlocks(fn), xaAirFnBlkidx(fn));
}

/** Builds full CFG tables (succs, preds, in-edges), reachable RPO order, and immediate dominators. */
export function xaAirOptBlksCfgRpo(blocks: unknown, blkidx: unknown): unknown {
  const nb = al_len(blocks);
  const cfg = xaAirVBuildCfgLoop(blocks, 0n, nb, blkidx, new Map(), new Map(), new Map(), new Map(), new Map());
  const succsM = nth(1n, cfg);
  const predsM = nth(2n, cfg);
  const s0 = succsM.get(0n);
  const rpo = xaAirVDfsRpoLoop([cons(0n, s0)], mapPut(new Map(), 0n, true), null, succsM);
  const rpoNum = xaAirOptBuildRpoNum(rpo, 0n, new Map());
  const idom = xaAirVComputeIdomLoop(rpo, predsM, mapPut(new Map(), 0n, 0n), rpoNum);
  return [cfg, rpo, rpoNum, idom];
}

/**
 * Successor-list vector and predecessor map of blocks `b` down to 0, built like xa-air-v-build-cfg-desc (terminator then
 * handler edges, unique successors in first-seen order, predecessors in ascending block order).
 */
export function xaAirOptPriLoop(blocks: unknown, b: bigint, blkidx: unknown, succAcc: unknown, predsM: unknown): unknown {
  if ((b < 0n)) {
    return cons(xaAirListToVec(succAcc), predsM);
  } else {
    const blk = al_vec_ref(blocks, b);
    const term = xaAirBlkTerm(blk);
    const tedges = ((term === null) ? null : xaAirVTermEdgesLoop(xaAirTermArgs(term), blkidx, null));
    const insts = xaAirBlkInsts(blk);
    const cres = xaAirVCatchEdgesInsts(insts, 0n, xaAirVNinsts(insts), blkidx, null, null);
    const alledges = ((cres === null) ? tedges : xaAppendFast(tedges, head(cres)));
    const succs = xaAirVEdgesToSuccs(alledges, null);
    return xaAirOptPriLoop(blocks, al_wrap((b - 1n)), blkidx, cons(succs, succAcc), xaAirVAddPreds(b, succs, predsM));
  }
}

/**
 * `(preds-m rpo idom)` of xa-air-opt-blks-cfg-rpo (its `(nth 2 (nth 0 r))`, `(nth 1 r)` and `(nth 3 r)`), without the
 * edge, incoming-edge and handler-target tables, and with a dense RPO walk up to the dense cap.
 */
export function xaAirOptBlksPri(blocks: unknown, blkidx: unknown): unknown {
  const nb = al_len(blocks);
  if ((nb > xaAirOptDenseCap())) {
    const cr = xaAirOptBlksCfgRpo(blocks, blkidx);
    return [nth(2n, nth(0n, cr)), nth(1n, cr), nth(3n, cr)];
  } else {
    const sp = xaAirOptPriLoop(blocks, al_wrap((nb - 1n)), blkidx, null, new Map());
    const predsM = tail(sp);
    const rpo = xaAirOptRpoDense(blocks, blkidx, true, head(sp));
    const idom = xaAirVComputeIdomLoop(
      rpo,
      predsM,
      mapPut(new Map(), 0n, 0n),
      xaAirOptBuildRpoNum(rpo, 0n, new Map())
    );
    return [predsM, rpo, idom];
  }
}

/** Returns full CFG, RPO, and immediate-dominator tables for an AIR function. */
export function xaAirOptFnCfgRpo(fn: unknown): unknown {
  return xaAirOptBlksCfgRpo(xaAirFnBlocks(fn), xaAirFnBlkidx(fn));
}

/**
 * Remaps an RPO list of old block IDs through an old-to-new ID table (a map, or the dense table of
 * xa-air-opt-idm-fill), dropping omitted blocks in O(B).
 */
export function xaAirOptRemapRpo(rpo: unknown, idMap: unknown, acc: unknown): unknown {
  if ((rpo === null)) {
    return reverse(acc);
  } else if (Array.isArray(idMap)) {
    const nid = al_vec_ref(idMap, head(rpo));
    return xaAirOptRemapRpo(tail(rpo), idMap, ((nid < 0n) ? acc : cons(nid, acc)));
  } else {
    const nid = idMap.get(head(rpo));
    return xaAirOptRemapRpo(tail(rpo), idMap, ((nid === null) ? acc : cons(nid, acc)));
  }
}

/**
 * Fills the dense old -> new block ID table of a compaction that keeps block 0 and every reachable block not in
 * `absorbed` (nil for none), numbering kept blocks contiguously in index order; -1 marks a dropped block.
 */
// local
/** @unique v: !i64-vec, -> !i64-vec */
function xaAirOptIdmFill(b: bigint, nb: bigint, rpoNum: unknown, absorbed: unknown, next: bigint, v: bigint[]): bigint[] {
  if ((b >= nb)) {
    return v;
  } else if ((((b === 0n) || al_truthy(xaAirOptRnHas(rpoNum, b))) &&
    ((absorbed === null) || (!absorbed.has(b))))) {
    return xaAirOptIdmFill(al_wrap((b + 1n)), nb, rpoNum, absorbed, al_wrap((next + 1n)), i64VecSet(v, b, next));
  } else {
    return xaAirOptIdmFill(al_wrap((b + 1n)), nb, rpoNum, absorbed, next, v);
  }
}

/**
 * Old -> new block ID table for a compaction (see xa-air-opt-idm-fill): dense up to the dense cap, else the map the
 * renumbering loop built.
 */
export function xaAirOptIdmTable(nb: bigint, rpoNum: unknown, absorbed: unknown, idMap: unknown): unknown {
  if ((nb <= xaAirOptDenseCap())) {
    return xaAirOptIdmFill(0n, nb, rpoNum, absorbed, 0n, new Array(al_idx(nb)).fill(-1n));
  } else {
    return idMap;
  }
}

/** Initial old -> new ID map of a renumbering loop: none when xa-air-opt-idm-table rebuilds a dense table afterwards. */
export function xaAirOptIdmInit(nb: bigint): unknown {
  if ((nb <= xaAirOptDenseCap())) {
    return null;
  } else {
    return new Map();
  }
}

/**
 * Retains entry block 0 and reachable blocks while renumbering contiguously and recording old-to-new IDs in one pass
 * (only into a non-nil `id-map`).
 */
export function xaAirOptPruneRenumLoop(blocks: unknown, b: unknown, nb: unknown, rpoNum: unknown, nextId: unknown, blkAcc: unknown, blkidx: unknown, idMap: unknown): unknown {
  if ((b >= nb)) {
    return [xaAirListToVec(reverse(blkAcc)), blkidx, idMap];
  } else if (((b === 0n) || al_truthy(xaAirOptRnHas(rpoNum, b)))) {
    const blk0 = al_vec_ref(blocks, b);
    const ba = (pairp(blk0) ? tail(blk0) : null);
    const bb = (pairp(ba) ? tail(ba) : null);
    const bname = (pairp(bb) ? head(bb) : null);
    const nblk = (
      (b === nextId)
        ? blk0
        : (() => {
          const bc = (pairp(bb) ? tail(bb) : null);
          const bd = (pairp(bc) ? tail(bc) : null);
          const be = (pairp(bd) ? tail(bd) : null);
          const bf = (pairp(be) ? tail(be) : null);
          return xaAirMkBlk(
            nextId,
            bname,
            (pairp(bc) ? head(bc) : null),
            (pairp(bd) ? head(bd) : null),
            (pairp(be) ? head(be) : null),
            (pairp(bf) ? head(bf) : null)
          );
        })()
    );
    return xaAirOptPruneRenumLoop(blocks, al_wrap((b + 1n)), nb, rpoNum, al_wrap((nextId + 1n)), cons(nblk, blkAcc), mapPut(blkidx, bname, nextId), ((idMap === null) ? null : mapPut(idMap, b, nextId)));
  } else {
    return xaAirOptPruneRenumLoop(blocks, al_wrap((b + 1n)), nb, rpoNum, nextId, blkAcc, blkidx, idMap);
  }
}

/** Drops CFG-unreachable blocks via RPO reachability and renumbers surviving blocks in-place, preserving mapped RPO. */
export function xaAirOptPruneUnreachableWithRpo(blocks: unknown, blkidx: unknown, rrOpt: unknown): unknown {
  const nb = al_len(blocks);
  if ((nb <= 1n)) {
    return [blocks, blkidx, null, ((nb === 1n) ? [0n] : null)];
  } else {
    const rr0 = ((rrOpt === null) ? xaAirOptBlksRpo(blocks, blkidx) : rrOpt);
    const rr = (
      ((xaAirOptRnCount(tail(rr0)) < nb) && al_truthy(xaAirOptRpoHasHcaseP(head(rr0), blocks)))
        ? xaAirOptBlksRpoOpt(blocks, blkidx, true)
        : rr0
    );
    const rpo = head(rr);
    const rpoNum = tail(rr);
    if ((xaAirOptRnCount(rpoNum) === nb)) {
      return [blocks, blkidx, null, rpo];
    } else {
      const pr = xaAirOptPruneRenumLoop(blocks, 0n, nb, rpoNum, 0n, null, new Map(), xaAirOptIdmInit(nb));
      const nrpo = xaAirOptRemapRpo(rpo, xaAirOptIdmTable(nb, rpoNum, null, nth(2n, pr)), null);
      return [nth(0n, pr), nth(1n, pr), true, nrpo];
    }
  }
}

/** Prunes unreachable blocks without a precomputed RPO, returning `(blocks blkidx changed-p)`. */
export function xaAirOptPruneUnreachableCore(blocks: unknown, blkidx: unknown): unknown {
  const pr = xaAirOptPruneUnreachableWithRpo(blocks, blkidx, null);
  return [nth(0n, pr), nth(1n, pr), nth(2n, pr)];
}

/** Prunes unreachable blocks from an AIR function and rebuilds metadata when blocks are removed. */
export function xaAirOptPruneUnreachable(fn: unknown): unknown {
  const blocks = xaAirFnBlocks(fn);
  const pr = xaAirOptPruneUnreachableCore(blocks, xaAirFnBlkidx(fn));
  if ((nth(2n, pr) === null)) {
    return fn;
  } else {
    return xaAirOptRebuildFn(fn, nth(0n, pr));
  }
}

/**
 * Effect-safe DCE (shared between H and L)
 * Computes an instruction's effects using the descriptor already looked up by the caller.
 */
export function xaAirOptInstEffWithInfo(inst: readonly unknown[], info: readonly unknown[]): bigint {
  const attrs = xaAirInstAttrs(inst);
  const opEff = xaAirVOpEff(info);
  if ((attrs === null)) {
    return opEff;
  } else {
    return (opEff | tail(xaAirVAttrEffMask(attrs, 0n, null)));
  }
}

/** Computes base and explicit effects; unknown opcodes conservatively have every effect. */
export function xaAirOptInstEffMask(inst: readonly unknown[]): bigint {
  const info = xaAirOpInfo(xaAirInstOp(inst));
  if ((info === null)) {
    return 511n;
  } else {
    return xaAirOptInstEffWithInfo(inst, info);
  }
}

/** Identifies scoping/tagging ops (l.tag, catch/arena enter/exit, h.fuel) that DCE must never remove. */
export function xaAirOptProtectedOpP(opstr: string): boolean {
  return (
    al_equal(opstr, "l.tag") ||
    (
      al_equal(opstr, "h.catch.enter") ||
      (
        al_equal(opstr, "h.catch.exit") ||
        (
          al_equal(opstr, "h.arena.enter") ||
          (al_equal(opstr, "h.arena.exit") || al_equal(opstr, "h.fuel"))
        )
      )
    )
  );
}

/** Fast-path predicate for 0-effect, non-protected AIR-H/AIR-L ops that DCE may drop when unused and unattributed. */
export function xaAirOptDcePureFastP(opstr: unknown): unknown {
  if ((al_len(opstr) < 3n)) {
    return null;
  } else {
    const c0 = al_at(opstr, 0n);
    const c2 = al_at(opstr, 2n);
    if ((c0 === 104n)) {
      return (
        (al_bool((c2 === 99n)) && al_equal(opstr, "h.const")) ||
        (
          (al_bool((c2 === 105n)) && al_equal(opstr, "h.is")) ||
          (al_bool((c2 === 110n)) && al_equal(opstr, "h.null?"))
        )
      );
    } else if ((!(c0 === 108n))) {
      return null;
    } else if ((c2 === 97n)) {
      return (al_equal(opstr, "l.add") || al_equal(opstr, "l.and"));
    } else if ((c2 === 101n)) {
      return al_equal(opstr, "l.eq");
    } else if ((c2 === 102n)) {
      return al_equal(opstr, "l.fix.word");
    } else if ((c2 === 103n)) {
      return (al_equal(opstr, "l.gt") || al_equal(opstr, "l.ge"));
    } else if ((c2 === 108n)) {
      return (al_equal(opstr, "l.lt") || al_equal(opstr, "l.le"));
    } else if ((c2 === 109n)) {
      return al_equal(opstr, "l.mul");
    } else if ((c2 === 110n)) {
      return (al_equal(opstr, "l.ne") || (al_equal(opstr, "l.neg") || al_equal(opstr, "l.not")));
    } else if ((c2 === 111n)) {
      return al_equal(opstr, "l.or");
    } else if ((c2 === 115n)) {
      return (
        al_equal(opstr, "l.sub") ||
        (
          al_equal(opstr, "l.shl") ||
          (
            al_equal(opstr, "l.shr") ||
            (al_equal(opstr, "l.sar") || (al_equal(opstr, "l.select") || al_equal(opstr, "l.sext")))
          )
        )
      );
    } else if ((c2 === 117n)) {
      return (
        al_equal(opstr, "l.ult") ||
        (al_equal(opstr, "l.ule") || (al_equal(opstr, "l.ugt") || al_equal(opstr, "l.uge")))
      );
    } else if ((c2 === 118n)) {
      return al_equal(opstr, "l.val.bits");
    } else if ((c2 === 120n)) {
      return al_equal(opstr, "l.xor");
    } else if ((c2 === 122n)) {
      return al_equal(opstr, "l.zext");
    } else {
      return null;
    }
  }
}

/** Tests effects only after all destinations are known dead; retain every original DCE exclusion. */
// local
function xaAirOptDceDeadEffectsP(inst: unknown, single: unknown): unknown {
  const op = xaAirInstOp(inst);
  const opstr = (stringp(op) ? op : al_str(op));
  return al_or(
    (
      al_truthy(single)
        ? ((xaAirInstAttrs(inst) === null) ? xaAirOptDcePureFastP(opstr) : null)
        : null
    ),
    () => (
      al_bool((!al_truthy(xaAirOptProtectedOpP(opstr)))) &&
      al_bool(((xaAirOptInstEffMask(inst) & 510n) === 0n))
    )
  );
}

/**
 * Checks whether an instruction is dead and effect-safe to drop: non-protected, no non-read
 * effects (mask & 510 == 0), at least one destination, and zero remaining destination uses.
 */
export function xaAirOptDceDroppableP(inst: readonly unknown[], usesM: XaAirOptUseMap): boolean {
  const dsts = xaAirInstDsts(inst);
  if ((dsts === null)) {
    return null;
  } else if ((tail(dsts) === null)) {
    return ((!usesM.has(head(head(dsts)))) ? xaAirOptDceDeadEffectsP(inst, true) : null);
  } else {
    return (al_truthy(xaAirOptAllDstsUnusedP(dsts, usesM)) ? xaAirOptDceDeadEffectsP(inst, null) : null);
  }
}

/** Verifies that none of an instruction's destination SSA names appear in the live use-count map. */
export function xaAirOptAllDstsUnusedP(dsts: readonly unknown[], usesM: XaAirOptUseMap): boolean {
  if ((dsts === null)) {
    return true;
  } else if (usesM.has(xaAirVDstName(head(dsts)))) {
    return null;
  } else {
    return xaAirOptAllDstsUnusedP(tail(dsts), usesM);
  }
}

/** Counts uses directly from a worklist, without projecting a second list of SSA names. */
export function xaAirOptCountUsesOps(wl: readonly unknown[], usesM: XaAirOptUseMap): XaAirOptUseMap {
  if ((wl === null)) {
    return usesM;
  } else {
    const op = head(wl);
    const rem = tail(wl);
    if ((!pairp(op))) {
      return xaAirOptCountUsesOps(rem, usesM);
    } else {
      const tag = head(op);
      if (al_eq(tag, sym("var"))) {
        const v = head(tail(op));
        const c0 = usesM.get(v);
        return xaAirOptCountUsesOps(rem, mapPut(usesM, v, ((c0 === null) ? 1n : al_wrap((c0 + 1n)))));
      } else if (al_eq(tag, sym("blk-ref"))) {
        const args = nth(2n, op);
        return xaAirOptCountUsesOps(((rem === null) ? args : xaRevPrepend(args, rem)), usesM);
      } else if (al_eq(tag, sym("sw-arm"))) {
        const bref = nth(2n, op);
        if ((pairp(bref) && al_eq(head(bref), sym("blk-ref")))) {
          const args = nth(2n, bref);
          return xaAirOptCountUsesOps(((rem === null) ? args : xaRevPrepend(args, rem)), usesM);
        } else {
          return xaAirOptCountUsesOps(rem, usesM);
        }
      } else {
        return xaAirOptCountUsesOps(rem, usesM);
      }
    }
  }
}

/** Increments use counts in the live use-count map for each SSA variable referenced by an op. */
export function xaAirOptIncVarsUses(vars: XaAirOptStrList, usesM: XaAirOptUseMap): XaAirOptUseMap {
  if ((vars === null)) {
    return usesM;
  } else {
    const v = head(vars);
    const c0 = usesM.get(v);
    const c = ((c0 === null) ? 1n : al_wrap((c0 + 1n)));
    return xaAirOptIncVarsUses(tail(vars), mapPut(usesM, v, c));
  }
}

/**
 * Decrements operand use counts when DCE drops an instruction, deleting entries that hit zero
 * so newly dead upstream definitions are exposed within the same backward sweep.
 */
export function xaAirOptDecVarsUses(vars: XaAirOptStrList, usesM: XaAirOptUseMap): XaAirOptUseMap {
  if ((vars === null)) {
    return usesM;
  } else {
    const v = head(vars);
    const c = usesM.get(v);
    if ((c === null)) {
      return xaAirOptDecVarsUses(tail(vars), usesM);
    } else {
      return xaAirOptDecVarsUses(tail(vars), ((c <= 1n) ? mapDel(usesM, v) : mapPut(usesM, v, al_wrap((c - 1n)))));
    }
  }
}

/** Accumulates SSA variable use counts across all instructions in a basic block without intermediate list allocation. */
export function xaAirOptCountUsesInsts(insts: readonly unknown[], i: bigint, n: bigint, usesM: XaAirOptUseMap): XaAirOptUseMap {
  if ((i >= n)) {
    return usesM;
  } else {
    return xaAirOptCountUsesInsts(insts, al_wrap((i + 1n)), n, xaAirOptCountUsesOps(xaAirInstArgs(al_vec_ref(insts, i)), usesM));
  }
}

/** Computes whole-function SSA variable use counts across all instructions and terminators. */
export function xaAirOptCountUsesBlks(blocks: readonly unknown[], b: bigint, nb: bigint, usesM: XaAirOptUseMap): XaAirOptUseMap {
  if ((b >= nb)) {
    return usesM;
  } else {
    const blk = al_vec_ref(blocks, b);
    const ba = (pairp(blk) ? tail(blk) : null);
    const bb = (pairp(ba) ? tail(ba) : null);
    const bc = (pairp(bb) ? tail(bb) : null);
    const bd = (pairp(bc) ? tail(bc) : null);
    const insts = (pairp(bd) ? head(bd) : null);
    const be = (pairp(bd) ? tail(bd) : null);
    const term = (pairp(be) ? head(be) : null);
    const u1 = xaAirOptCountUsesInsts(insts, 0n, al_len(insts), usesM);
    const u2 = ((term === null) ? u1 : xaAirOptCountUsesOps(xaAirTermArgs(term), u1));
    return xaAirOptCountUsesBlks(blocks, al_wrap((b + 1n)), nb, u2);
  }
}

/**
 * Decrements SSA variable use counts directly from an operand worklist (descending into blk-ref and sw-arm args)
 * without allocating an intermediate var list, deleting entries that hit zero to expose upstream dead ops immediately.
 */
export function xaAirOptDecUsesOps(wl: readonly unknown[], usesM: XaAirOptUseMap): XaAirOptUseMap {
  if ((wl === null)) {
    return usesM;
  } else {
    const op = head(wl);
    const rem = tail(wl);
    if ((!pairp(op))) {
      return xaAirOptDecUsesOps(rem, usesM);
    } else {
      const tag = head(op);
      if (al_eq(tag, sym("var"))) {
        const v = head(tail(op));
        const c = usesM.get(v);
        if ((c === null)) {
          return xaAirOptDecUsesOps(rem, usesM);
        } else {
          return xaAirOptDecUsesOps(rem, ((c <= 1n) ? mapDel(usesM, v) : mapPut(usesM, v, al_wrap((c - 1n)))));
        }
      } else if (al_eq(tag, sym("blk-ref"))) {
        const args = nth(2n, op);
        return xaAirOptDecUsesOps(((rem === null) ? args : xaRevPrepend(args, rem)), usesM);
      } else if (al_eq(tag, sym("sw-arm"))) {
        const bref = nth(2n, op);
        if ((pairp(bref) && al_eq(head(bref), sym("blk-ref")))) {
          const args = nth(2n, bref);
          return xaAirOptDecUsesOps(((rem === null) ? args : xaRevPrepend(args, rem)), usesM);
        } else {
          return xaAirOptDecUsesOps(rem, usesM);
        }
      } else {
        return xaAirOptDecUsesOps(rem, usesM);
      }
    }
  }
}

/**
 * Sweeps a block's instructions backwards, deleting dead effect-safe ops and updating use counts.
 * Skips the untouched suffix until the first deletion, then builds only the shortened vector.
 */
export function xaAirOptDceFilterRev(insts: readonly unknown[], i: bigint, usesM: XaAirOptUseMap, acc: readonly unknown[], changed: boolean): readonly unknown[] {
  if ((i < 0n)) {
    return [(al_truthy(changed) ? xaAirListToVec(acc) : insts), usesM, changed];
  } else {
    const ins = al_vec_ref(insts, i);
    if (al_truthy(xaAirOptDceDroppableP(ins, usesM))) {
      return xaAirOptDceFilterRev(insts, al_wrap((i - 1n)), xaAirOptDecUsesOps(xaAirInstArgs(ins), usesM), (
        al_truthy(changed)
          ? acc
          : xaAirOptDceCopySuffix(insts, al_wrap((i + 1n)), al_wrap((al_len(insts) - 1n)), null)
      ), true);
    } else {
      return xaAirOptDceFilterRev(insts, al_wrap((i - 1n)), usesM, (al_truthy(changed) ? cons(ins, acc) : null), changed);
    }
  }
}

/** Copies the already-checked suffix only when a DCE deletion requires a new vector. */
export function xaAirOptDceCopySuffix(insts: readonly unknown[], start: bigint, i: bigint, acc: readonly unknown[]): readonly unknown[] {
  if ((i < start)) {
    return acc;
  } else {
    return xaAirOptDceCopySuffix(insts, start, al_wrap((i - 1n)), cons(al_vec_ref(insts, i), acc));
  }
}

/** Runs one reverse-RPO backward DCE sweep over blocks so cascading dead chains collapse in one pass. */
export function xaAirOptDceRevRpoBlks(revRpo: XaAirOptIntList, blocks: readonly unknown[], usesM: XaAirOptUseMap, blksM: ReadonlyMap<unknown, unknown>, changed: boolean): readonly unknown[] {
  if ((revRpo === null)) {
    return [blksM, usesM, changed];
  } else {
    const b = head(revRpo);
    const blk = al_vec_ref(blocks, b);
    const insts = xaAirBlkInsts(blk);
    const n = al_len(insts);
    if ((n === 0n)) {
      return xaAirOptDceRevRpoBlks(tail(revRpo), blocks, usesM, blksM, changed);
    } else {
      const fr = xaAirOptDceFilterRev(insts, al_wrap((n - 1n)), usesM, null, null);
      const ninsts = nth(0n, fr);
      const uses1 = nth(1n, fr);
      const bchg = nth(2n, fr);
      const nblksM = (
        (bchg === null)
          ? blksM
          : mapPut(blksM, b, xaAirMkBlk(
            xaAirBlkId(blk),
            xaAirBlkName(blk),
            xaAirBlkParams(blk),
            ninsts,
            xaAirBlkTerm(blk),
            xaAirBlkAttrs(blk)
          ))
      );
      return xaAirOptDceRevRpoBlks(tail(revRpo), blocks, uses1, nblksM, (al_truthy(changed) ? changed : bchg));
    }
  }
}

/** Runs one backward DCE sweep in reverse block-index order, rebuilding the block vector directly. */
export function xaAirOptDceRevIdxBlks(blocks: readonly unknown[], b: bigint, usesM: XaAirOptUseMap, acc: readonly unknown[], changed: boolean): [unknown, unknown] {
  if ((b < 0n)) {
    return cons(xaAirListToVec(acc), changed);
  } else {
    const blk = al_vec_ref(blocks, b);
    const insts = xaAirBlkInsts(blk);
    const n = al_len(insts);
    if ((n === 0n)) {
      return xaAirOptDceRevIdxBlks(blocks, al_wrap((b - 1n)), usesM, cons(blk, acc), changed);
    } else {
      const fr = xaAirOptDceFilterRev(insts, al_wrap((n - 1n)), usesM, null, null);
      const ninsts = nth(0n, fr);
      const uses1 = nth(1n, fr);
      const bchg = nth(2n, fr);
      const nblk = (
        (bchg === null)
          ? blk
          : xaAirMkBlk(
            xaAirBlkId(blk),
            xaAirBlkName(blk),
            xaAirBlkParams(blk),
            ninsts,
            xaAirBlkTerm(blk),
            xaAirBlkAttrs(blk)
          )
      );
      return xaAirOptDceRevIdxBlks(blocks, al_wrap((b - 1n)), uses1, cons(nblk, acc), (al_truthy(changed) ? changed : bchg));
    }
  }
}

/** Iterates reverse-index DCE up to a fixed pass limit until reaching a fixed point. */
export function xaAirOptDceLoopSt(blocks: readonly unknown[], remIters: bigint, anyChanged: boolean): [unknown, unknown] {
  if ((remIters <= 0n)) {
    return cons(blocks, anyChanged);
  } else {
    const nb = al_len(blocks);
    const usesM = xaAirOptCountUsesBlks(blocks, 0n, nb, new Map());
    const pr = xaAirOptDceRevIdxBlks(blocks, al_wrap((nb - 1n)), usesM, null, null);
    if ((tail(pr) === null)) {
      return cons(blocks, anyChanged);
    } else {
      return xaAirOptDceLoopSt(head(pr), al_wrap((remIters - 1n)), true);
    }
  }
}

/** Runs bounded reverse-index DCE and returns only the resulting block vector. */
export function xaAirOptDceLoop(blocks: readonly unknown[], remIters: bigint): readonly unknown[] {
  return head(xaAirOptDceLoopSt(blocks, remIters, null));
}

/**
 * Fact matching & disjointness helpers for H
 * Converts an AIR-H check kind name into its canonical fact form ("fix" or ("kind" k)).
 */
export function xaAirOptHKindToFact(k: unknown): unknown {
  if (al_equal(k, "fix")) {
    return "fix";
  } else if ((!(xaAirKindInfo(k) === null))) {
    return ["kind", k];
  } else {
    return null;
  }
}

/** Extracts the low-3-bit runtime value tag (0..7) implied by a single fact, or -1 if unknown. */
export function xaAirOptHFactTag(f: unknown): unknown {
  if (al_equal(f, "fix")) {
    return 0n;
  } else if ((pairp(f) && al_equal(head(f), "tag"))) {
    return nth(1n, f);
  } else if ((pairp(f) && al_equal(head(f), "kind"))) {
    const ki = xaAirKindInfo(nth(1n, f));
    if ((ki === null)) {
      return -1n;
    } else {
      return nth(1n, ki);
    }
  } else {
    return -1n;
  }
}

/** Returns the first concrete runtime value tag implied by a fact list, or -1 if none. */
export function xaAirOptHFactsKnownTag(flist: unknown): unknown {
  if ((flist === null)) {
    return -1n;
  } else {
    const tg = xaAirOptHFactTag(head(flist));
    if ((tg >= 0n)) {
      return tg;
    } else {
      return xaAirOptHFactsKnownTag(tail(flist));
    }
  }
}

/** Extracts the first explicit ("kind" k) entry from a fact list, or nil if absent. */
export function xaAirOptHFactsKnownKind(flist: unknown): unknown {
  if ((flist === null)) {
    return null;
  } else {
    const f = head(flist);
    if ((pairp(f) && al_equal(head(f), "kind"))) {
      return nth(1n, f);
    } else {
      return xaAirOptHFactsKnownKind(tail(flist));
    }
  }
}

/** Normalizes shorthand AIR-H kind aliases (str/sym/clo/struct) to canonical kind names. */
export function xaAirOptHKindNorm(k: unknown): unknown {
  if (al_equal(k, "str")) {
    return "string";
  } else if (al_equal(k, "sym")) {
    return "symbol";
  } else if (al_equal(k, "clo")) {
    return "closure";
  } else if (al_equal(k, "struct")) {
    return "vec";
  } else {
    return k;
  }
}

/** Checks whether a kind belongs to the vec family (vec, raw-f64-struct, or raw-i64-struct). */
export function xaAirOptHVecSubkindP(k: unknown): unknown {
  const kn = xaAirOptHKindNorm(k);
  return (al_equal(kn, "vec") || (al_equal(kn, "raw-f64-struct") || al_equal(kn, "raw-i64-struct")));
}

/** Maps a normalized AIR-H kind name to its runtime 3-bit value tag, or -1 if union/unknown. */
export function xaAirOptHKindTag(k: unknown): unknown {
  const kn = xaAirOptHKindNorm(k);
  if (al_equal(kn, "fix")) {
    return 0n;
  } else if (al_equal(kn, "nil")) {
    return 7n;
  } else {
    const ki = xaAirKindInfo(kn);
    if ((ki === null)) {
      return -1n;
    } else {
      return nth(1n, ki);
    }
  }
}

/** Verifies that a kind name is recognized (concrete tag or number/list union) before claiming disjointness. */
export function xaAirOptHKnownKindP(k: unknown): unknown {
  const kn = xaAirOptHKindNorm(k);
  return (al_equal(kn, "number") || (al_equal(kn, "list") || al_bool((xaAirOptHKindTag(kn) >= 0n))));
}

/** Tests whether a proven kind satisfies a target kind check, respecting vec/list/number subkinds. */
export function xaAirOptHKindSatisfyP(kk: unknown, kind: unknown): unknown {
  const k1 = xaAirOptHKindNorm(kk);
  const k2 = xaAirOptHKindNorm(kind);
  if (al_equal(k1, k2)) {
    return true;
  } else if (al_equal(k2, "vec")) {
    return xaAirOptHVecSubkindP(k1);
  } else if (al_equal(k2, "list")) {
    return (al_equal(k1, "pair") || al_equal(k1, "nil"));
  } else if (al_equal(k2, "number")) {
    return (al_equal(k1, "fix") || (al_equal(k1, "bigint") || al_equal(k1, "f64")));
  } else {
    return null;
  }
}

/** Tests whether a single proven fact ("fix", tag, or kind) entails a target kind check. */
export function xaAirOptHFactSatisfyP(f: unknown, kind: unknown): unknown {
  const k2 = xaAirOptHKindNorm(kind);
  if (al_equal(f, "fix")) {
    return (al_equal(k2, "fix") || al_equal(k2, "number"));
  } else if ((pairp(f) && al_equal(head(f), "tag"))) {
    const tg = nth(1n, f);
    if ((tg === 0n)) {
      return (al_equal(k2, "fix") || al_equal(k2, "number"));
    } else if ((tg === 1n)) {
      return (al_equal(k2, "pair") || al_equal(k2, "list"));
    } else if ((tg === 2n)) {
      return al_equal(k2, "string");
    } else if ((tg === 3n)) {
      return al_equal(k2, "symbol");
    } else if ((tg === 4n)) {
      return al_equal(k2, "closure");
    } else if ((tg === 6n)) {
      return (al_equal(k2, "bigint") || al_equal(k2, "number"));
    } else if ((tg === 7n)) {
      return (al_equal(k2, "list") || al_equal(k2, "nil"));
    } else {
      return null;
    }
  } else if ((pairp(f) && al_equal(head(f), "kind"))) {
    return xaAirOptHKindSatisfyP(nth(1n, f), k2);
  } else {
    return null;
  }
}

/** Checks if any fact on a value proves a target kind, enabling h.check elision and h.is true-folding. */
export function xaAirOptHFactsSatisfyP(flist: unknown, kind: unknown): unknown {
  if ((flist === null)) {
    return null;
  } else if (al_truthy(xaAirOptHFactSatisfyP(head(flist), kind))) {
    return true;
  } else {
    return xaAirOptHFactsSatisfyP(tail(flist), kind);
  }
}

/**
 * Tests whether two recognized AIR-H kinds are provably disjoint (handling union kinds and tag-5 subkinds)
 * so h.is can safely fold to false.
 */
export function xaAirOptHKindDisjointP(kk: unknown, kind: unknown): unknown {
  const k1 = xaAirOptHKindNorm(kk);
  const k2 = xaAirOptHKindNorm(kind);
  if (((!al_truthy(xaAirOptHKnownKindP(k1))) || (!al_truthy(xaAirOptHKnownKindP(k2))))) {
    return null;
  } else if (al_equal(k1, k2)) {
    return null;
  } else if (al_equal(k2, "vec")) {
    return al_bool((!al_truthy(xaAirOptHVecSubkindP(k1))));
  } else if (al_equal(k1, "vec")) {
    return al_bool((!al_truthy(xaAirOptHVecSubkindP(k2))));
  } else if (al_equal(k2, "number")) {
    return al_bool((!(al_equal(k1, "fix") || al_equal(k1, "bigint") || al_equal(k1, "f64"))));
  } else if (al_equal(k1, "number")) {
    return al_bool((!(al_equal(k2, "fix") || al_equal(k2, "bigint") || al_equal(k2, "f64"))));
  } else if (al_equal(k2, "list")) {
    return al_bool((!(al_equal(k1, "pair") || al_equal(k1, "nil"))));
  } else if (al_equal(k1, "list")) {
    return al_bool((!(al_equal(k2, "pair") || al_equal(k2, "nil"))));
  } else {
    const tg1 = xaAirOptHKindTag(k1);
    const tg2 = xaAirOptHKindTag(k2);
    if (((tg1 < 0n) || (tg2 < 0n))) {
      return null;
    } else if ((!(tg1 === tg2))) {
      return true;
    } else if ((tg1 === 5n)) {
      return al_bool((!(al_equal(k1, k2))));
    } else {
      return null;
    }
  }
}

/** Tests whether a single fact rules out a queried kind while keeping generic tag-5 heap objects conservative. */
export function xaAirOptHFactDisjointP(f: unknown, kind: unknown): unknown {
  const k2 = xaAirOptHKindNorm(kind);
  if (al_equal(f, "fix")) {
    return xaAirOptHKindDisjointP("fix", k2);
  } else if ((pairp(f) && al_equal(head(f), "kind"))) {
    return xaAirOptHKindDisjointP(nth(1n, f), k2);
  } else if ((pairp(f) && al_equal(head(f), "tag"))) {
    const tg = nth(1n, f);
    if ((tg === 0n)) {
      return xaAirOptHKindDisjointP("fix", k2);
    } else if ((tg === 1n)) {
      return xaAirOptHKindDisjointP("pair", k2);
    } else if ((tg === 2n)) {
      return xaAirOptHKindDisjointP("string", k2);
    } else if ((tg === 3n)) {
      return xaAirOptHKindDisjointP("symbol", k2);
    } else if ((tg === 4n)) {
      return xaAirOptHKindDisjointP("closure", k2);
    } else if ((tg === 6n)) {
      return xaAirOptHKindDisjointP("bigint", k2);
    } else if ((tg === 7n)) {
      return xaAirOptHKindDisjointP("nil", k2);
    } else if ((tg === 5n)) {
      if (al_equal(k2, "list")) {
        return true;
      } else if (al_equal(k2, "number")) {
        return null;
      } else {
        const ktg = xaAirOptHKindTag(k2);
        return (al_bool((ktg >= 0n)) && al_bool((!(ktg === 5n))));
      }
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Checks if any fact on a value is provably disjoint from a queried kind to fold h.is to false. */
export function xaAirOptHFactsDisjointP(flist: unknown, kind: unknown): unknown {
  if ((flist === null)) {
    return null;
  } else if (al_truthy(xaAirOptHFactDisjointP(head(flist), kind))) {
    return true;
  } else {
    return xaAirOptHFactsDisjointP(tail(flist), kind);
  }
}

/** Checks whether a fact list proves tag 7 (nil), allowing h.null? to fold to true. */
export function xaAirOptHFactsIsNilP(flist: unknown): unknown {
  return al_bool((xaAirOptHFactsKnownTag(flist) === 7n));
}

/** Checks whether a fact list proves a concrete non-7 tag or internal non-nil fact, allowing h.null? to fold to false. */
export function xaAirOptHFactsNonNilP(flist: unknown): unknown {
  return al_or(
    xaAirOptListHasEqP(flist, "non-nil"),
    () => (() => {
      const tg = xaAirOptHFactsKnownTag(flist);
      return (al_bool((tg >= 0n)) && al_bool((!(tg === 7n))));
    })()
  );
}

/** Retrieves known facts for an AIR-H operand from the fact-map or directly from immediate tags. */
export function xaAirOptHOpFacts(opnd: unknown, fm: unknown): unknown {
  if ((!pairp(opnd))) {
    return null;
  } else {
    const tag = head(opnd);
    if (al_eq(tag, sym("var"))) {
      return xaAirOptFmapGet(fm, nth(1n, opnd));
    } else if (al_eq(tag, sym("imm-nil"))) {
      return [["tag", 7n]];
    } else if ((al_eq(tag, sym("imm-t")) || al_eq(tag, sym("imm-sym")))) {
      return [["kind", "symbol"]];
    } else {
      return null;
    }
  }
}

/** Seeds a block's entry fact-map with facts already annotated on its SSA block parameters. */
export function xaAirOptHSeedParams(params: unknown, fm: unknown): unknown {
  if ((params === null)) {
    return fm;
  } else {
    const p = head(params);
    const nm = xaAirVParamName(p);
    const pf = xaAirVParamFacts(p);
    return xaAirOptHSeedParams(tail(params), xaAirOptFmapAddList(fm, nm, pf));
  }
}

/** Filter unreachable predecessors only when the rank map is supplied. The CFG already deduplicates edges. */
// local
function xaAirOptHFilterRpreds(preds: unknown, rpoNum: unknown, acc: unknown): unknown {
  if ((preds === null)) {
    return reverse(acc);
  } else {
    const p = head(preds);
    return xaAirOptHFilterRpreds(tail(preds), rpoNum, (al_truthy(xaAirOptRnHas(rpoNum, p)) ? cons(p, acc) : acc));
  }
}

/** The common fully reachable CFG can share its predecessor list directly. */
// local
function xaAirOptHRpreds(preds: unknown, rpoNum: unknown): unknown {
  if (((rpoNum === null) || (preds === null))) {
    return preds;
  } else if ((tail(preds) === null)) {
    if (al_truthy(xaAirOptRnHas(rpoNum, head(preds)))) {
      return preds;
    } else {
      return null;
    }
  } else {
    return xaAirOptHFilterRpreds(preds, rpoNum, null);
  }
}

/** Checks whether every reachable predecessor has finished single-pass RPO fact propagation. */
export function xaAirOptHAllDoneP(preds: unknown, doneM: unknown): unknown {
  if ((preds === null)) {
    return true;
  } else if ((!doneM.has(head(preds)))) {
    return null;
  } else {
    return xaAirOptHAllDoneP(tail(preds), doneM);
  }
}

/** Read a saved block exit or pre-catch field. An unprocessed predecessor has no snapshot. */
// local
function xaAirOptHExitField(exits: unknown, block: unknown, field: unknown): unknown {
  const snapshot = exits.get(block);
  if ((snapshot === null)) {
    return null;
  } else {
    return al_vec_ref(snapshot, field);
  }
}

/** Intersects exit fact-maps across all reachable predecessors of a CFG merge block. */
export function xaAirOptHInterPredsFm(preds: unknown, exitM: unknown, acc: unknown): unknown {
  if ((preds === null)) {
    return acc;
  } else {
    const pf = xaAirOptHExitField(exitM, head(preds), 0n);
    return xaAirOptHInterPredsFm(tail(preds), exitM, xaAirOptFmapInter(acc, pf));
  }
}

/** Intersects exit checked-value maps across all reachable predecessors so reused checks dominate the join. */
export function xaAirOptHInterPredsChk(preds: unknown, exits: unknown, acc: unknown): unknown {
  if ((preds === null)) {
    return acc;
  } else {
    const pc = xaAirOptHExitField(exits, head(preds), 1n);
    return xaAirOptHInterPredsChk(tail(preds), exits, xaAirOptFmapInter(acc, pc));
  }
}

/** Projects incoming branch-argument facts from one predecessor onto the target block's parameter names. */
export function xaAirOptHEdgeParamFacts(argOps: unknown, bparams: unknown, predFm: unknown, accM: unknown): unknown {
  if (((argOps === null) || (bparams === null))) {
    return accM;
  } else {
    const bp = head(bparams);
    const bnm = xaAirVParamName(bp);
    const af = xaAirOptHOpFacts(head(argOps), predFm);
    return xaAirOptHEdgeParamFacts(tail(argOps), tail(bparams), predFm, ((af === null) ? accM : mapPut(accM, bnm, af)));
  }
}

/** Intersects incoming edge-argument fact maps across multiple predecessors for each block parameter. */
export function xaAirOptHInterParamMaps(bparams: unknown, m1: unknown, m2: unknown, acc: unknown): unknown {
  if ((bparams === null)) {
    return acc;
  } else {
    const bnm = xaAirVParamName(head(bparams));
    const fl1 = m1.get(bnm);
    const fl2 = m2.get(bnm);
    if (((fl1 === null) || (fl2 === null))) {
      return xaAirOptHInterParamMaps(tail(bparams), m1, m2, acc);
    } else {
      const common = xaAirOptFactsInterLoop(fl1, fl2, null);
      return xaAirOptHInterParamMaps(tail(bparams), m1, m2, ((common === null) ? acc : mapPut(acc, bnm, common)));
    }
  }
}

/** Collects and intersects incoming branch-argument facts across all non-handler incoming edges. */
export function xaAirOptHCollectInParamFacts(inEdges: unknown, bparams: unknown, exitM: unknown, cur: unknown, hasAny: unknown): unknown {
  if ((inEdges === null)) {
    if (al_truthy(hasAny)) {
      return cur;
    } else {
      return new Map();
    }
  } else {
    const ed = head(inEdges);
    const pred = head(ed);
    const argOps = nth(1n, ed);
    const handlerP = nth(2n, ed);
    const pfm = xaAirOptHExitField(exitM, pred, 0n);
    if ((al_truthy(handlerP) || (argOps === null))) {
      return new Map();
    } else if ((pfm === null)) {
      return xaAirOptHCollectInParamFacts(tail(inEdges), bparams, exitM, cur, hasAny);
    } else {
      const pm = xaAirOptHEdgeParamFacts(argOps, bparams, pfm, new Map());
      if ((hasAny === null)) {
        return xaAirOptHCollectInParamFacts(tail(inEdges), bparams, exitM, pm, true);
      } else {
        return xaAirOptHCollectInParamFacts(tail(inEdges), bparams, exitM, xaAirOptHInterParamMaps(bparams, cur, pm, new Map()), true);
      }
    }
  }
}

/** Installs intersected incoming edge-argument facts for a block's parameters into its entry fact-map. */
export function xaAirOptHApplyEdgePfacts(bparams: unknown, pm: unknown, fm: unknown): unknown {
  if ((bparams === null)) {
    return fm;
  } else {
    const bnm = xaAirVParamName(head(bparams));
    const fl = pm.get(bnm);
    return xaAirOptHApplyEdgePfacts(tail(bparams), pm, ((fl === null) ? fm : xaAirOptFmapAddList(fm, bnm, fl)));
  }
}

/** Propagates (kind pair) up the h.car/h.cdr provenance chain once a child value is proven non-nil. */
export function xaAirOptHAddCarcdrParents(v: unknown, carcdrM: unknown, fm: unknown, steps: unknown): unknown {
  if (((steps >= 16n) || (al_len(carcdrM) === 0n))) {
    return fm;
  } else {
    const p = carcdrM.get(v);
    if ((p === null)) {
      return fm;
    } else {
      return xaAirOptHAddCarcdrParents(p, carcdrM, xaAirOptFmapAdd(fm, p, ["kind", "pair"]), al_wrap((steps + 1n)));
    }
  }
}

/**
 * Refines a single-predecessor block's entry fact-map along the true edge of an h.is or h.null? branch,
 * records internal `non-nil` along the false edge of an h.null? branch, propagates (kind pair) up any h.car/h.cdr
 * provenance chain when a value is proven non-nil, and on the true edge of `h.eq a b` shares each operand's type
 * facts with the other.
 */
export function xaAirOptHBranchEdgeFact(predBlk: unknown, curBname: unknown, condM: unknown, carcdrM: unknown, fm: unknown): unknown {
  const term = xaAirBlkTerm(predBlk);
  if (((!(term === null)) && al_equal(al_str(xaAirTermOp(term)), "br"))) {
    const targs = xaAirTermArgs(term);
    const cOp = nth(0n, targs);
    const tRef = nth(1n, targs);
    const fRef = nth(2n, targs);
    const tName = xaAirVOpArg1(tRef);
    const fName = xaAirVOpArg1(fRef);
    if ((al_eq(xaAirVOpTag(cOp), sym("var")) && (!(al_equal(tName, fName))))) {
      const ci = condM.get(xaAirVOpArg1(cOp));
      if ((ci === null)) {
        return fm;
      } else if (al_equal(curBname, tName)) {
        if (al_eq(head(ci), sym("is"))) {
          const kf = xaAirOptHKindToFact(nth(1n, ci));
          const vn = nth(2n, ci);
          if ((kf === null)) {
            return fm;
          } else {
            const fm1 = xaAirOptFmapAdd(fm, vn, kf);
            if (al_truthy(xaAirOptHFactsNonNilP([kf]))) {
              return xaAirOptHAddCarcdrParents(vn, carcdrM, fm1, 0n);
            } else {
              return fm1;
            }
          }
        } else if (al_eq(head(ci), sym("null"))) {
          return xaAirOptFmapAdd(fm, nth(1n, ci), ["tag", 7n]);
        } else if (al_eq(head(ci), sym("eq"))) {
          return xaAirOptHEqEdgeFacts(fm, carcdrM, nth(1n, ci), nth(2n, ci));
        } else {
          return fm;
        }
      } else if ((al_equal(curBname, fName) && al_eq(head(ci), sym("null")))) {
        const vn = nth(1n, ci);
        const fm1 = xaAirOptFmapAdd(fm, vn, "non-nil");
        return xaAirOptHAddCarcdrParents(vn, carcdrM, fm1, 0n);
      } else {
        return fm;
      }
    } else {
      return fm;
    }
  } else {
    return fm;
  }
}

/** Keeps only representation facts (fix, kind, tag, non-nil) that hold for every word identical to a value. */
export function xaAirOptHTypeFacts(flist: unknown, acc: unknown): unknown {
  if ((flist === null)) {
    return acc;
  } else {
    const f = head(flist);
    return xaAirOptHTypeFacts(tail(flist), (
      (al_equal(f, "fix") ||
        al_equal(f, "non-nil") ||
        (pairp(f) && (al_equal(head(f), "kind") || al_equal(head(f), "tag"))))
        ? cons(f, acc)
        : acc
    ));
  }
}

/**
 * True edge of `h.eq a b`: both operands are the same word, so each var operand inherits the other's representation
 * facts, and a non-nil operand proves pair sources along both operands' h.car/h.cdr provenance chains.
 */
export function xaAirOptHEqEdgeFacts(fm: unknown, carcdrM: unknown, aOp: unknown, bOp: unknown): unknown {
  const af = xaAirOptHTypeFacts(xaAirOptHOpFacts(aOp, fm), null);
  const bf = xaAirOptHTypeFacts(xaAirOptHOpFacts(bOp, fm), null);
  const an = (al_eq(xaAirVOpTag(aOp), sym("var")) ? xaAirVOpArg1(aOp) : null);
  const bn = (al_eq(xaAirVOpTag(bOp), sym("var")) ? xaAirVOpArg1(bOp) : null);
  const fm1 = ((an === null) ? fm : xaAirOptFmapAddList(fm, an, bf));
  const fm2 = ((bn === null) ? fm1 : xaAirOptFmapAddList(fm1, bn, af));
  if ((al_truthy(xaAirOptHFactsNonNilP(af)) || al_truthy(xaAirOptHFactsNonNilP(bf)))) {
    const fm3 = ((an === null) ? fm2 : xaAirOptHAddCarcdrParents(an, carcdrM, fm2, 0n));
    if ((bn === null)) {
      return fm3;
    } else {
      return xaAirOptHAddCarcdrParents(bn, carcdrM, fm3, 0n);
    }
  } else {
    return fm2;
  }
}

/**
 * Records the branch-condition descriptor of an `h.eq` result (keyed by its own SSA name, like the h.is and h.null?
 * descriptors) so its true edge can share facts between the operands.
 */
export function xaAirOptHNoteCondSrc(condM: unknown, opstr: unknown, d0: unknown, args: unknown): unknown {
  if ((stringp(d0) &&
    (al_len(opstr) === 4n) &&
    al_equal(opstr, "h.eq") &&
    pairp(args) &&
    pairp(tail(args)) &&
    (al_eq(xaAirVOpTag(nth(0n, args)), sym("var")) || al_eq(xaAirVOpTag(nth(1n, args)), sym("var"))))) {
    return mapPut(condM, d0, [sym("eq"), nth(0n, args), nth(1n, args)]);
  } else {
    return condM;
  }
}

/** Maps known call.rt runtime primitive names to their statically guaranteed return kind/fixnum fact. */
export function xaAirOptHRtProvenFact(rtn: unknown): unknown {
  if ((al_equal(rtn, "rt_b_f64") ||
    al_equal(rtn, "rt_b_f64_add") ||
    al_equal(rtn, "rt_b_f64_sub") ||
    al_equal(rtn, "rt_b_f64_mul") ||
    al_equal(rtn, "rt_b_f64_div") ||
    al_equal(rtn, "rt_b_f64_sqrt") ||
    al_equal(rtn, "rt_f64_box") ||
    al_equal(rtn, "rt_b_f64_vec_ref") ||
    al_equal(rtn, "rt_b_f64_vec_sum") ||
    al_equal(rtn, "rt_b_f64_vec_dot"))) {
    return ["kind", "f64"];
  } else if ((al_equal(rtn, "rt_b_f64_to_str") ||
    al_equal(rtn, "rt_b_number_to_string") ||
    al_equal(rtn, "rt_b_substring") ||
    al_equal(rtn, "rt_b_str") ||
    al_equal(rtn, "rt_b_string_downcase") ||
    al_equal(rtn, "rt_b_string_append") ||
    al_equal(rtn, "rt_str_append2") ||
    al_equal(rtn, "rt_b_symbol_to_string") ||
    al_equal(rtn, "rt_b_string_ref") ||
    al_equal(rtn, "rt_b_string_join") ||
    al_equal(rtn, "rt_b_slice_to_string") ||
    al_equal(rtn, "rt_b_format_sexp") ||
    al_equal(rtn, "rt_b_sha256") ||
    al_equal(rtn, "rt_str_range_to_str") ||
    al_equal(rtn, "rt_b_mmap_file") ||
    al_equal(rtn, "rt_b_read_file") ||
    al_equal(rtn, "rt_b_bytes_concat"))) {
    return ["kind", "string"];
  } else if ((al_equal(rtn, "rt_b_string_length") ||
    al_equal(rtn, "rt_b_vec_len") ||
    al_equal(rtn, "rt_b_char_code") ||
    al_equal(rtn, "rt_b_char_code_at") ||
    al_equal(rtn, "rt_b_map_len") ||
    al_equal(rtn, "rt_b_f64_vec_len") ||
    al_equal(rtn, "rt_b_len") ||
    al_equal(rtn, "rt_b_length") ||
    al_equal(rtn, "rt_b_string_find") ||
    al_equal(rtn, "rt_b_bytes_skip_ws") ||
    al_equal(rtn, "rt_b_bytes_scan_atom") ||
    al_equal(rtn, "rt_b_bytes_find_byte") ||
    al_equal(rtn, "rt_b_bytes_u32_at"))) {
    return "fix";
  } else if ((al_equal(rtn, "rt_b_make_map") ||
    al_equal(rtn, "rt_b_map_put") ||
    al_equal(rtn, "rt_fbip_map_put") ||
    al_equal(rtn, "rt_b_map_from_pairs") ||
    al_equal(rtn, "rt_b_map_merge") ||
    al_equal(rtn, "rt_b_map_del"))) {
    return ["kind", "map"];
  } else if ((al_equal(rtn, "rt_b_sym") ||
    al_equal(rtn, "rt_b_string_to_symbol") ||
    al_equal(rtn, "rt_str_range_to_sym") ||
    al_equal(rtn, "rt_intern_buf_ptr") ||
    al_equal(rtn, "rt_intern_buf"))) {
    return ["kind", "symbol"];
  } else if ((al_equal(rtn, "rt_b_f64_vec_from_list") ||
    al_equal(rtn, "rt_b_f64_vec_set") ||
    al_equal(rtn, "rt_fbip_f64_vec_set") ||
    al_equal(rtn, "rt_b_f64_vec_add") ||
    al_equal(rtn, "rt_b_f64_vec_mul") ||
    al_equal(rtn, "rt_b_f64_vec_scale") ||
    al_equal(rtn, "rt_b_f64_vec_axpy") ||
    al_equal(rtn, "rt_fbip_f64_vec_axpy"))) {
    return ["kind", "f64-vec"];
  } else {
    return null;
  }
}

/** Derives the proven output kind/fixnum/tag fact of an AIR-H defining instruction via prefix-char dispatch. */
export function xaAirOptHDefProvenFact(opstr: unknown, args: unknown): unknown {
  if ((al_len(opstr) < 3n)) {
    return null;
  } else {
    const c0 = al_at(opstr, 0n);
    const c2 = al_at(opstr, 2n);
    if ((c0 === 99n)) {
      if ((al_equal(opstr, "call.rt") && pairp(args) && al_eq(xaAirVOpTag(nth(0n, args)), sym("imm-sym")))) {
        return xaAirOptHRtProvenFact(al_str(xaAirVOpArg1(nth(0n, args))));
      } else {
        return null;
      }
    } else if ((!(c0 === 104n))) {
      return null;
    } else if ((c2 === 99n)) {
      if (al_equal(opstr, "h.const")) {
        const a0 = nth(0n, args);
        if ((al_eq(xaAirVOpTag(a0), sym("imm-i")) && al_truthy(xaAirLFixnumFits(xaAirVOpArg1(a0))))) {
          return "fix";
        } else if (al_eq(xaAirVOpTag(a0), sym("imm-nil"))) {
          return ["tag", 7n];
        } else if ((al_eq(xaAirVOpTag(a0), sym("imm-t")) || al_eq(xaAirVOpTag(a0), sym("imm-sym")))) {
          return ["kind", "symbol"];
        } else {
          return null;
        }
      } else if (al_equal(opstr, "h.cons")) {
        return ["kind", "pair"];
      } else if (al_equal(opstr, "h.clo.new")) {
        return ["kind", "closure"];
      } else if (al_equal(opstr, "h.check")) {
        return xaAirOptHKindToFact(xaAirVOpArg1(nth(0n, args)));
      } else {
        return null;
      }
    } else if ((c2 === 102n)) {
      if (al_equal(opstr, "h.f64.box")) {
        return ["kind", "f64"];
      } else if ((al_equal(opstr, "h.fx.add") ||
        al_equal(opstr, "h.fx.sub") ||
        al_equal(opstr, "h.fx.mul") ||
        al_equal(opstr, "h.fx.div") ||
        al_equal(opstr, "h.fx.mod") ||
        al_equal(opstr, "h.fx.and") ||
        al_equal(opstr, "h.fx.or") ||
        al_equal(opstr, "h.fx.xor") ||
        al_equal(opstr, "h.fx.shl") ||
        al_equal(opstr, "h.fx.shr"))) {
        return "fix";
      } else {
        return null;
      }
    } else if ((c2 === 109n)) {
      if ((al_equal(opstr, "h.map.put") || al_equal(opstr, "h.map.put.reuse"))) {
        return ["kind", "map"];
      } else {
        return null;
      }
    } else if ((c2 === 114n)) {
      if (al_equal(opstr, "h.refine")) {
        return xaAirVOpArg1(nth(1n, args));
      } else {
        return null;
      }
    } else if ((c2 === 115n)) {
      if (al_equal(opstr, "h.str.cat")) {
        return ["kind", "string"];
      } else if ((al_equal(opstr, "h.str.len") || al_equal(opstr, "h.str.byte"))) {
        return "fix";
      } else {
        return null;
      }
    } else if ((c2 === 118n)) {
      if (al_equal(opstr, "h.vec.len")) {
        return "fix";
      } else if ((al_equal(opstr, "h.vec.new") ||
        al_equal(opstr, "h.vec.set") ||
        al_equal(opstr, "h.vec.set.reuse"))) {
        return ["kind", "vec"];
      } else {
        return null;
      }
    } else {
      return null;
    }
  }
}

/** Builds the composite "var::kind" key used to remember dominating h.check outputs for copy reuse. */
export function xaAirOptHChkKey(vn: unknown, kind: unknown): unknown {
  return xaCat3(vn, "::", kind);
}

/** Materializes a folded AIR-H b1 constant as (h.eq nil nil) for true or (h.eq nil t) for false. */
export function xaAirOptHB1FoldInst(dsts: unknown, src: unknown, attrs: unknown, truthP: unknown): unknown {
  const rhs = (al_truthy(truthP) ? [[sym("imm-nil")], [sym("imm-nil")]] : [[sym("imm-nil")], [sym("imm-t")]]);
  return xaAirMkInst(dsts, "h.eq", rhs, null, src, attrs);
}

/** Extracts a known 61-bit fixnum constant from an 'imm-i operand or the propagated constant-int map. */
export function xaAirOptHOpIntConst(opnd: unknown, cintM: unknown): unknown {
  if ((!pairp(opnd))) {
    return null;
  } else if (al_eq(head(opnd), sym("imm-i"))) {
    const v = nth(1n, opnd);
    if ((numberp(v) && (!f64p(v)) && al_truthy(xaAirLFixnumFits(v)))) {
      return cons(true, v);
    } else {
      return null;
    }
  } else if (al_eq(head(opnd), sym("var"))) {
    return xaAirOptPmapGet(cintM, nth(1n, opnd));
  } else {
    return null;
  }
}

/** Checks whether an operand is a constant integer in [-2^20, 2^20] for overflow-free shr1 addition proofs. */
export function xaAirOptHOpSmallConstP(opnd: unknown, cintM: unknown): unknown {
  const c = xaAirOptHOpIntConst(opnd, cintM);
  return (
    al_bool((!(c === null))) &&
    (al_bool((tail(c) >= -1048576n)) && al_bool((tail(c) <= 1048576n)))
  );
}

/** Checks whether a 'var operand is known to come from a fixnum right-shift by 1..60 bits. */
export function xaAirOptHOpShr1P(opnd: unknown, shr1M: unknown): unknown {
  return (al_eq(xaAirVOpTag(opnd), sym("var")) ? xaAirOptPmapHasP(shr1M, xaAirVOpArg1(opnd)) : null);
}

/** Intersects two string-keyed maps, retaining only keys present in both with equal values. */
export function xaAirOptHInterSbLoop(keys: unknown, m1: unknown, m2: unknown, acc: unknown): unknown {
  if ((keys === null)) {
    return acc;
  } else {
    const k = head(keys);
    const h1 = xaSbGet(k, m1);
    const h2 = xaSbGet(k, m2);
    if (((!(h1 === null)) && (!(h2 === null)) && al_equal(tail(h1), tail(h2)))) {
      return xaAirOptHInterSbLoop(tail(keys), m1, m2, mapPut(acc, k, tail(h1)));
    } else {
      return xaAirOptHInterSbLoop(tail(keys), m1, m2, acc);
    }
  }
}

/** Intersects two metadata maps (cint-m or shr1-m) at a CFG join, bailing out above xa-air-opt-join-limit. */
export function xaAirOptHInterSb(m1: unknown, m2: unknown): unknown {
  if (((al_len(m1) === 0n) ||
    (al_len(m2) === 0n) ||
    (al_len(m1) > xaAirOptJoinLimit()) ||
    (al_len(m2) > xaAirOptJoinLimit()))) {
    return new Map();
  } else {
    return xaAirOptHInterSbLoop(mapKeys(m1), m1, m2, new Map());
  }
}

/** Intersects (cint-m . shr1-m) fixnum-range metadata pairs across all reachable predecessors. */
export function xaAirOptHInterPredsMeta(rpreds: unknown, exits: unknown, cur: unknown): unknown {
  if ((rpreds === null)) {
    return cur;
  } else {
    const pm = xaAirOptHExitField(exits, head(rpreds), 2n);
    if ((pm === null)) {
      return cons(xaAirOptPmapEmpty(), xaAirOptPmapEmpty());
    } else {
      return xaAirOptHInterPredsMeta(tail(rpreds), exits, cons(xaAirOptPmapInter(head(cur), head(pm)), xaAirOptPmapInter(tail(cur), tail(pm))));
    }
  }
}

/**
 * Intra-block AIR-H fact propagation: elides redundant h.check, folds h.is/h.null? (recording each folded test as
 * ('k truth) in cond-m, so the block loop can tell which branch edges are dead), proves shr1+small-const fixnum ops,
 * tracks h.car/h.cdr provenance, and snapshots pre-h.catch.enter facts.
 */
// local
function xaAirOptHFactsInsts(insts: readonly unknown[], i: bigint, n: bigint, fm: unknown, chkM: unknown, condM: unknown, carcdrM: unknown, cintM: unknown, shr1M: unknown, subst: unknown, preFm: unknown, preChk: unknown, hasCe: unknown, acc: unknown, chg: unknown): unknown {
  if ((i >= n)) {
    return [
      (al_truthy(chg) ? xaAirListToVec(reverse(acc)) : insts),
      fm,
      chkM,
      condM,
      cintM,
      shr1M,
      subst,
      chg,
      preFm,
      preChk,
      hasCe,
      carcdrM
    ];
  } else {
    const orig = al_vec_ref(insts, i);
    const ins0 = ((al_len(subst) === 0n) ? orig : xaAirOptSubstInst(orig, subst));
    const subChg = al_bool((!(al_eq(ins0, orig))));
    const ia = (pairp(ins0) ? tail(ins0) : null);
    const dsts = (pairp(ia) ? head(ia) : null);
    const ib = (pairp(ia) ? tail(ia) : null);
    const op = (pairp(ib) ? head(ib) : null);
    const ic = (pairp(ib) ? tail(ib) : null);
    const args = (pairp(ic) ? head(ic) : null);
    const id = (pairp(ic) ? tail(ic) : null);
    const facts0 = (pairp(id) ? head(id) : null);
    const ie = (pairp(id) ? tail(id) : null);
    const isrc = (pairp(ie) ? head(ie) : null);
    const ig = (pairp(ie) ? tail(ie) : null);
    const attrs = (pairp(ig) ? head(ig) : null);
    const opstr = (stringp(op) ? op : al_str(op));
    const d0 = (pairp(dsts) ? xaAirVDstName(head(dsts)) : null);
    const isCe = (al_bool((hasCe === null)) && al_equal(opstr, "h.catch.enter"));
    const npreFm = (al_truthy(isCe) ? fm : preFm);
    const npreChk = (al_truthy(isCe) ? chkM : preChk);
    const nhasCe = (al_truthy(hasCe) ? hasCe : isCe);
    if ((al_equal(opstr, "h.check") && pairp(dsts) && pairp(args) && pairp(tail(args)))) {
      const kind = xaAirVOpArg1(nth(0n, args));
      const xOp = nth(1n, args);
      const xf = xaAirOptHOpFacts(xOp, fm);
      const canElide = (
        al_truthy(xaAirOptHFactsSatisfyP(xf, kind))
          ? al_bool((!(al_truthy(xaAirOptTagsHasP(facts0, "unique")))))
          : null
      );
      if (al_truthy(canElide)) {
        if (al_eq(xaAirVOpTag(xOp), sym("var"))) {
          const xnm = xaAirVOpArg1(xOp);
          const chkh = xaAirOptFmapGet(chkM, xaAirOptHChkKey(xnm, kind));
          const rep = ((chkh === null) ? xnm : head(chkh));
          const nsubst = mapPut(subst, d0, [sym("var"), rep]);
          return xaAirOptHFactsInsts(insts, al_wrap((i + 1n)), n, fm, chkM, condM, carcdrM, cintM, shr1M, nsubst, npreFm, npreChk, nhasCe, (al_truthy(chg) ? acc : xaAirOptGvnPrefix(insts, 0n, i, null)), true);
        } else {
          const kf = xaAirOptHKindToFact(kind);
          const nfacts = ((kf === null) ? facts0 : xaAirOptFactsAdd(facts0, kf));
          const nins = xaAirMkInst(dsts, "h.const", [xOp], nfacts, isrc, attrs);
          const nfm = xaAirOptFmapAddList(fm, d0, nfacts);
          return xaAirOptHFactsInsts(insts, al_wrap((i + 1n)), n, nfm, chkM, condM, carcdrM, cintM, shr1M, subst, npreFm, npreChk, nhasCe, xaAirOptLSrAcc(insts, i, nins, acc, chg, true), true);
        }
      } else {
        const kf = xaAirOptHKindToFact(kind);
        const nfacts = ((kf === null) ? facts0 : xaAirOptFactsAdd(facts0, kf));
        const fchg = al_bool((!(al_equal(nfacts, facts0))));
        const nins = (al_truthy(fchg) ? xaAirMkInst(dsts, op, args, nfacts, isrc, attrs) : ins0);
        const fm1 = xaAirOptFmapAddList(fm, d0, nfacts);
        const xvar = (al_eq(xaAirVOpTag(xOp), sym("var")) ? xaAirVOpArg1(xOp) : null);
        const fm2 = (
          (stringp(xvar) && (!(kf === null)))
            ? (() => {
              const fm2a = xaAirOptFmapAdd(fm1, xvar, kf);
              if (al_truthy(xaAirOptHFactsNonNilP([kf]))) {
                return xaAirOptHAddCarcdrParents(xvar, carcdrM, fm2a, 0n);
              } else {
                return fm2a;
              }
            })()
            : fm1
        );
        const nchk = (stringp(xvar) ? xaAirOptFmapPutOnce(chkM, xaAirOptHChkKey(xvar, kind), [d0]) : chkM);
        return xaAirOptHFactsInsts(insts, al_wrap((i + 1n)), n, fm2, nchk, condM, carcdrM, cintM, shr1M, subst, npreFm, npreChk, nhasCe, xaAirOptLSrAcc(insts, i, nins, acc, chg, (al_truthy(subChg) ? subChg : fchg)), (al_truthy(chg) ? chg : (al_truthy(subChg) ? subChg : fchg)));
      }
    } else if ((al_equal(opstr, "h.is") && pairp(dsts) && pairp(args) && pairp(tail(args)))) {
      const kind = xaAirVOpArg1(nth(0n, args));
      const xOp = nth(1n, args);
      const xf = xaAirOptHOpFacts(xOp, fm);
      if (al_truthy(xaAirOptHFactsSatisfyP(xf, kind))) {
        const nins = xaAirOptHB1FoldInst(dsts, isrc, attrs, true);
        return xaAirOptHFactsInsts(insts, al_wrap((i + 1n)), n, fm, chkM, mapPut(condM, d0, [sym("k"), true]), carcdrM, cintM, shr1M, subst, npreFm, npreChk, nhasCe, xaAirOptLSrAcc(insts, i, nins, acc, chg, true), true);
      } else if (al_truthy(xaAirOptHFactsDisjointP(xf, kind))) {
        const nins = xaAirOptHB1FoldInst(dsts, isrc, attrs, null);
        return xaAirOptHFactsInsts(insts, al_wrap((i + 1n)), n, fm, chkM, mapPut(condM, d0, [sym("k"), null]), carcdrM, cintM, shr1M, subst, npreFm, npreChk, nhasCe, xaAirOptLSrAcc(insts, i, nins, acc, chg, true), true);
      } else {
        const ncond = (
          al_eq(xaAirVOpTag(xOp), sym("var"))
            ? mapPut(condM, d0, [sym("is"), kind, xaAirVOpArg1(xOp)])
            : condM
        );
        return xaAirOptHFactsInsts(insts, al_wrap((i + 1n)), n, fm, chkM, ncond, carcdrM, cintM, shr1M, subst, npreFm, npreChk, nhasCe, xaAirOptLSrAcc(insts, i, ins0, acc, chg, subChg), (al_truthy(chg) ? chg : subChg));
      }
    } else if ((al_equal(opstr, "h.null?") && pairp(dsts) && pairp(args))) {
      const xOp = nth(0n, args);
      const xf = xaAirOptHOpFacts(xOp, fm);
      if (al_truthy(xaAirOptHFactsIsNilP(xf))) {
        const nins = xaAirOptHB1FoldInst(dsts, isrc, attrs, true);
        return xaAirOptHFactsInsts(insts, al_wrap((i + 1n)), n, fm, chkM, mapPut(condM, d0, [sym("k"), true]), carcdrM, cintM, shr1M, subst, npreFm, npreChk, nhasCe, xaAirOptLSrAcc(insts, i, nins, acc, chg, true), true);
      } else if (al_truthy(xaAirOptHFactsNonNilP(xf))) {
        const nins = xaAirOptHB1FoldInst(dsts, isrc, attrs, null);
        return xaAirOptHFactsInsts(insts, al_wrap((i + 1n)), n, fm, chkM, mapPut(condM, d0, [sym("k"), null]), carcdrM, cintM, shr1M, subst, npreFm, npreChk, nhasCe, xaAirOptLSrAcc(insts, i, nins, acc, chg, true), true);
      } else {
        const ncond = (
          al_eq(xaAirVOpTag(xOp), sym("var"))
            ? mapPut(condM, d0, [sym("null"), xaAirVOpArg1(xOp)])
            : condM
        );
        return xaAirOptHFactsInsts(insts, al_wrap((i + 1n)), n, fm, chkM, ncond, carcdrM, cintM, shr1M, subst, npreFm, npreChk, nhasCe, xaAirOptLSrAcc(insts, i, ins0, acc, chg, subChg), (al_truthy(chg) ? chg : subChg));
      }
    } else {
      const singleDst = (pairp(dsts) && al_bool((tail(dsts) === null)));
      const pf0 = (al_truthy(singleDst) ? xaAirOptHDefProvenFact(opstr, args) : null);
      const pf = (
        ((pf0 === null) &&
          al_truthy(singleDst) &&
          (al_equal(opstr, "h.add") || al_equal(opstr, "h.sub")) &&
          pairp(args) &&
          pairp(tail(args)))
          ? (() => {
            const a0 = nth(0n, args);
            const a1 = nth(1n, args);
            if (((al_truthy(xaAirOptHOpSmallConstP(a0, cintM)) && al_truthy(xaAirOptHOpShr1P(a1, shr1M))) ||
              (al_truthy(xaAirOptHOpSmallConstP(a1, cintM)) && al_truthy(xaAirOptHOpShr1P(a0, shr1M))))) {
              return "fix";
            } else {
              return null;
            }
          })()
          : pf0
      );
      const nfacts = ((pf === null) ? facts0 : xaAirOptFactsAdd(facts0, pf));
      const er = xaAirOptHEnrichConsumer(opstr, args, attrs, fm);
      const nattrs = ((er === null) ? attrs : head(er));
      const postFact = tail(er);
      const fchg = (al_bool((!(al_equal(nfacts, facts0)))) || al_bool((!(al_equal(nattrs, attrs)))));
      const nins = (al_truthy(fchg) ? xaAirMkInst(dsts, op, args, nfacts, isrc, nattrs) : ins0);
      const fm1 = (stringp(d0) ? xaAirOptFmapAddList(fm, d0, nfacts) : fm);
      const fm1p = (
        (postFact === null)
          ? fm1
          : (() => {
            const v = head(postFact);
            const k = tail(postFact);
            const f = xaAirOptFmapAdd(fm1, v, ["kind", k]);
            if (al_equal(k, "pair")) {
              return xaAirOptHAddCarcdrParents(v, carcdrM, f, 0n);
            } else {
              return f;
            }
          })()
      );
      const nfm = (
        (al_equal(opstr, "h.refine") &&
          stringp(d0) &&
          pairp(args) &&
          al_eq(xaAirVOpTag(head(args)), sym("var")))
          ? xaAirOptFmapAddList(fm1p, d0, xaAirOptFmapGet(fm1p, xaAirVOpArg1(head(args))))
          : fm1p
      );
      const isAexit = al_equal(opstr, "h.arena.exit");
      const nchk = (al_truthy(isAexit) ? xaAirOptFmapEmpty() : chkM);
      const npreChk2 = ((al_truthy(isAexit) && al_truthy(nhasCe)) ? xaAirOptFmapEmpty() : npreChk);
      const ncarcdr = (al_truthy(isAexit) ? new Map() : ((al_truthy(singleDst) &&
        stringp(d0) &&
        (al_equal(opstr, "h.car") || al_equal(opstr, "h.cdr")) &&
        pairp(args) &&
        al_eq(xaAirVOpTag(nth(0n, args)), sym("var"))) ? mapPut(carcdrM, d0, xaAirVOpArg1(nth(0n, args))) : ((al_truthy(singleDst) &&
        stringp(d0) &&
        al_equal(opstr, "h.refine") &&
        pairp(args) &&
        al_eq(xaAirVOpTag(head(args)), sym("var"))) ? (() => {
        const p = carcdrM.get(xaAirVOpArg1(head(args)));
        if ((p === null)) {
          return carcdrM;
        } else {
          return mapPut(carcdrM, d0, p);
        }
      })() : carcdrM)));
      const ncint = (
        (stringp(d0) && al_equal(opstr, "h.const") && pairp(args))
          ? (() => {
            const c0 = xaAirOptHOpIntConst(nth(0n, args), cintM);
            if ((c0 === null)) {
              return cintM;
            } else {
              return xaAirOptPmapPut(cintM, d0, tail(c0));
            }
          })()
          : cintM
      );
      const nshr1 = ((stringp(d0) && al_equal(opstr, "h.fx.shr") && pairp(args) && pairp(tail(args))) ? (() => {
        const sh = xaAirOptHOpIntConst(nth(1n, args), cintM);
        if (((!(sh === null)) && (tail(sh) >= 1n) && (tail(sh) <= 60n))) {
          return xaAirOptPmapPut(shr1M, d0, true);
        } else {
          return shr1M;
        }
      })() : ((al_equal(opstr, "h.refine") &&
        stringp(d0) &&
        pairp(args) &&
        al_truthy(xaAirOptHOpShr1P(head(args), shr1M))) ? xaAirOptPmapPut(shr1M, d0, true) : shr1M));
      return xaAirOptHFactsInsts(insts, al_wrap((i + 1n)), n, nfm, nchk, xaAirOptHNoteCondSrc(condM, opstr, d0, args), ncarcdr, ncint, nshr1, subst, npreFm, npreChk2, nhasCe, xaAirOptLSrAcc(insts, i, nins, acc, chg, (al_truthy(subChg) ? subChg : fchg)), (al_truthy(chg) ? chg : (al_truthy(subChg) ? subChg : fchg)));
    }
  }
}

/** Checks whether an AIR-H opcode consumes two fixnum-fast-path operands (for k0/k1 fixnum attribute hints). */
export function xaAirOptHFix2OpP(opstr: unknown): unknown {
  if (((al_len(opstr) < 3n) || (!(al_at(opstr, 0n) === 104n)))) {
    return null;
  } else {
    const c2 = al_at(opstr, 2n);
    if ((c2 === 102n)) {
      return (
        al_equal(opstr, "h.fx.add") ||
        (
          al_equal(opstr, "h.fx.sub") ||
          (
            al_equal(opstr, "h.fx.mul") ||
            (
              al_equal(opstr, "h.fx.div") ||
              (
                al_equal(opstr, "h.fx.mod") ||
                (
                  al_equal(opstr, "h.fx.and") ||
                  (
                    al_equal(opstr, "h.fx.or") ||
                    (
                      al_equal(opstr, "h.fx.xor") ||
                      (
                        al_equal(opstr, "h.fx.shl") ||
                        (
                          al_equal(opstr, "h.fx.shr") ||
                          (
                            al_equal(opstr, "h.fx.eq") ||
                            (
                              al_equal(opstr, "h.fx.lt") ||
                              (al_equal(opstr, "h.fx.le") || (al_equal(opstr, "h.fx.gt") || al_equal(opstr, "h.fx.ge")))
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
      );
    } else if ((c2 === 97n)) {
      return al_equal(opstr, "h.add");
    } else if ((c2 === 100n)) {
      return al_equal(opstr, "h.div");
    } else if ((c2 === 103n)) {
      return (al_equal(opstr, "h.gt") || al_equal(opstr, "h.ge"));
    } else if ((c2 === 108n)) {
      return (al_equal(opstr, "h.lt") || al_equal(opstr, "h.le"));
    } else if ((c2 === 109n)) {
      return (al_equal(opstr, "h.mul") || al_equal(opstr, "h.mod"));
    } else if ((c2 === 110n)) {
      return al_equal(opstr, "h.num.eq");
    } else if ((c2 === 115n)) {
      return al_equal(opstr, "h.sub");
    } else {
      return null;
    }
  }
}

/**
 * Attaches flow-sensitive operand-kind attributes (`k0`/`k1`/`k2`/`non-nil`) from `fm` onto H-level
 * consumer instructions so H-to-L lowering elides redundant tag checks; returns `(attrs . (var . kind))`,
 * or nil to keep the existing attributes. The optional fact holds only after normal completion.
 */
export function xaAirOptHEnrichConsumer(opstr: unknown, args: unknown, attrs: unknown, fm: unknown): unknown {
  if (((args === null) || (al_len(opstr) < 3n))) {
    return null;
  } else {
    const c0 = al_at(opstr, 0n);
    const c2 = al_at(opstr, 2n);
    if ((c0 === 99n)) {
      if ((al_equal(opstr, "call.rt") &&
        al_eq(xaAirVOpTag(nth(0n, args)), sym("imm-sym")) &&
        pairp(tail(args)))) {
        const rtn = al_str(xaAirVOpArg1(nth(0n, args)));
        if ((al_equal(rtn, "rt_b_len") || al_equal(rtn, "rt_b_at"))) {
          const f1 = xaAirOptHOpFacts(nth(1n, args), fm);
          const a1 = (al_truthy(xaAirOptHFactsSatisfyP(f1, "string")) ? xaAirOptAttrsSet(attrs, "k1", "string") : (al_truthy(xaAirOptHFactsSatisfyP(f1, "vec")) ? xaAirOptAttrsSet(attrs, "k1", "vec") : attrs));
          const a2 = (
            (al_equal(rtn, "rt_b_at") &&
              pairp(tail(tail(args))) &&
              al_truthy(xaAirOptHFactsSatisfyP(xaAirOptHOpFacts(nth(2n, args), fm), "fix")))
              ? xaAirOptAttrsSet(a1, "k2", "fix")
              : a1
          );
          return cons(a2, null);
        } else if ((al_equal(rtn, "rt_b_f64") || al_equal(rtn, "rt_b_f64_to_str"))) {
          if (al_truthy(xaAirOptHFactsSatisfyP(xaAirOptHOpFacts(nth(1n, args), fm), "fix"))) {
            return cons(xaAirOptAttrsSet(attrs, "k1", "fix"), null);
          } else {
            return null;
          }
        } else {
          return null;
        }
      } else {
        return null;
      }
    } else if ((!(c0 === 104n))) {
      return null;
    } else if ((c2 === 99n)) {
      if ((al_equal(opstr, "h.car") || al_equal(opstr, "h.cdr"))) {
        const a0 = head(args);
        const f0 = xaAirOptHOpFacts(a0, fm);
        const v = (al_eq(xaAirVOpTag(a0), sym("var")) ? xaAirVOpArg1(a0) : null);
        if (al_truthy(xaAirOptHFactsSatisfyP(f0, "pair"))) {
          return cons(xaAirOptAttrsSet(attrs, "k0", "pair"), null);
        } else if (al_truthy(xaAirOptHFactsNonNilP(f0))) {
          return cons(xaAirOptAttrsSet(attrs, "non-nil", true), ((v === null) ? null : cons(v, "pair")));
        } else if (al_truthy(xaAirOptHFactsSatisfyP(f0, "list"))) {
          return cons(xaAirOptAttrsSet(attrs, "k0", "list"), null);
        } else {
          if ((v === null)) {
            return null;
          } else {
            return cons(attrs, cons(v, "list"));
          }
        }
      } else {
        return null;
      }
    } else if ((c2 === 118n)) {
      if (al_equal(opstr, "h.vec.len")) {
        if (al_truthy(xaAirOptHFactsSatisfyP(xaAirOptHOpFacts(nth(0n, args), fm), "vec"))) {
          return cons(xaAirOptAttrsSet(attrs, "k0", "vec"), null);
        } else {
          return null;
        }
      } else if ((al_equal(opstr, "h.vec.ref") && pairp(tail(args)))) {
        const a1 = (
          al_truthy(xaAirOptHFactsSatisfyP(xaAirOptHOpFacts(nth(0n, args), fm), "vec"))
            ? xaAirOptAttrsSet(attrs, "k0", "vec")
            : attrs
        );
        const a2 = (
          al_truthy(xaAirOptHFactsSatisfyP(xaAirOptHOpFacts(nth(1n, args), fm), "fix"))
            ? xaAirOptAttrsSet(a1, "k1", "fix")
            : a1
        );
        return cons(a2, null);
      } else {
        return null;
      }
    } else if ((c2 === 115n)) {
      if (al_equal(opstr, "h.str.len")) {
        if (al_truthy(xaAirOptHFactsSatisfyP(xaAirOptHOpFacts(nth(0n, args), fm), "string"))) {
          return cons(xaAirOptAttrsSet(attrs, "k0", "string"), null);
        } else {
          return null;
        }
      } else if ((al_equal(opstr, "h.str.byte") && pairp(tail(args)))) {
        const a1 = (
          al_truthy(xaAirOptHFactsSatisfyP(xaAirOptHOpFacts(nth(0n, args), fm), "string"))
            ? xaAirOptAttrsSet(attrs, "k0", "string")
            : attrs
        );
        const a2 = (
          al_truthy(xaAirOptHFactsSatisfyP(xaAirOptHOpFacts(nth(1n, args), fm), "fix"))
            ? xaAirOptAttrsSet(a1, "k1", "fix")
            : a1
        );
        return cons(a2, null);
      } else if ((al_equal(opstr, "h.sub") && pairp(tail(args)))) {
        const a1 = (
          al_truthy(xaAirOptHFactsSatisfyP(xaAirOptHOpFacts(nth(0n, args), fm), "fix"))
            ? xaAirOptAttrsSet(attrs, "k0", "fix")
            : attrs
        );
        const a2 = (
          al_truthy(xaAirOptHFactsSatisfyP(xaAirOptHOpFacts(nth(1n, args), fm), "fix"))
            ? xaAirOptAttrsSet(a1, "k1", "fix")
            : a1
        );
        return cons(a2, null);
      } else {
        return null;
      }
    } else if ((c2 === 109n)) {
      if ((al_equal(opstr, "h.map.get") && pairp(tail(args)))) {
        const a1 = (
          al_truthy(xaAirOptHFactsSatisfyP(xaAirOptHOpFacts(nth(0n, args), fm), "map"))
            ? xaAirOptAttrsSet(attrs, "k0", "map")
            : attrs
        );
        const a2 = (
          al_truthy(xaAirOptHFactsSatisfyP(xaAirOptHOpFacts(nth(1n, args), fm), "symbol"))
            ? xaAirOptAttrsSet(a1, "k1", "symbol")
            : a1
        );
        return cons(a2, null);
      } else if (((al_equal(opstr, "h.mul") || al_equal(opstr, "h.mod")) && pairp(tail(args)))) {
        const a1 = (
          al_truthy(xaAirOptHFactsSatisfyP(xaAirOptHOpFacts(nth(0n, args), fm), "fix"))
            ? xaAirOptAttrsSet(attrs, "k0", "fix")
            : attrs
        );
        const a2 = (
          al_truthy(xaAirOptHFactsSatisfyP(xaAirOptHOpFacts(nth(1n, args), fm), "fix"))
            ? xaAirOptAttrsSet(a1, "k1", "fix")
            : a1
        );
        return cons(a2, null);
      } else {
        return null;
      }
    } else if (((c2 === 102n) && al_equal(opstr, "h.f64.unbox"))) {
      if (al_truthy(xaAirOptHFactsSatisfyP(xaAirOptHOpFacts(nth(0n, args), fm), "f64"))) {
        return cons(xaAirOptAttrsSet(attrs, "k0", "f64"), null);
      } else {
        return null;
      }
    } else if ((pairp(tail(args)) && al_truthy(xaAirOptHFix2OpP(opstr)))) {
      const a1 = (
        al_truthy(xaAirOptHFactsSatisfyP(xaAirOptHOpFacts(nth(0n, args), fm), "fix"))
          ? xaAirOptAttrsSet(attrs, "k0", "fix")
          : attrs
      );
      const a2 = (
        al_truthy(xaAirOptHFactsSatisfyP(xaAirOptHOpFacts(nth(1n, args), fm), "fix"))
          ? xaAirOptAttrsSet(a1, "k1", "fix")
          : a1
      );
      return cons(a2, null);
    } else {
      return null;
    }
  }
}

/** Filters an internal fact list down to verifier-legal AIR facts (`"fix"` and `(kind K)`), dropping internal markers. */
export function xaAirOptHFilterIrFacts(flist: unknown, acc: unknown): unknown {
  if ((flist === null)) {
    return reverse(acc);
  } else {
    const f = head(flist);
    if ((al_equal(f, "fix") ||
      (pairp(f) &&
        al_equal(head(f), "kind") &&
        pairp(tail(f)) &&
        stringp(nth(1n, f)) &&
        (!(xaAirKindInfo(nth(1n, f)) === null))))) {
      return xaAirOptHFilterIrFacts(tail(flist), cons(f, acc));
    } else {
      return xaAirOptHFilterIrFacts(tail(flist), acc);
    }
  }
}

/** Merges converged IR-valid facts from `pm` onto a block's formal parameter specs; returns `(new-params . changed)`. */
export function xaAirOptHAttachParamFacts(bparams: unknown, pm: unknown, acc: unknown, chg: unknown): unknown {
  if ((bparams === null)) {
    return cons(reverse(acc), chg);
  } else {
    const p = head(bparams);
    const nm = xaAirVParamName(p);
    const ty = xaAirVParamType(p);
    const pf0 = xaAirVParamFacts(p);
    const add0 = pm.get(nm);
    const add = ((add0 === null) ? null : xaAirOptHFilterIrFacts(add0, null));
    const pf1 = ((add === null) ? pf0 : xaAirOptFactsMerge(pf0, add));
    const pchg = al_bool((!(al_equal(pf1, pf0))));
    return xaAirOptHAttachParamFacts(tail(bparams), pm, cons((al_truthy(pchg) ? [nm, ty, pf1] : p), acc), (al_truthy(chg) ? chg : pchg));
  }
}

/** Checks whether any reachable predecessor of block `b` has RPO rank >= `b`'s rank (indicating a back-edge). */
export function xaAirOptHHasBackedgeP(preds: unknown, brank: unknown, rpoNum: unknown): unknown {
  if ((preds === null)) {
    return null;
  } else {
    const pr = xaAirOptRnGet(rpoNum, head(preds));
    if (((!(pr === null)) && (pr >= brank))) {
      return true;
    } else {
      return xaAirOptHHasBackedgeP(tail(preds), brank, rpoNum);
    }
  }
}

/** Collects all non-entry, non-handler loop headers that carry block parameters eligible for fact fixpoint. */
export function xaAirOptHFindLhBparams(rpo: unknown, blocks: unknown, predsM: unknown, inEdgesM: unknown, rpoNum: unknown, acc: unknown): unknown {
  if ((rpo === null)) {
    return reverse(acc);
  } else {
    const b = head(rpo);
    const blk = al_vec_ref(blocks, b);
    if (((!(b === 0n)) &&
      pairp(xaAirBlkParams(blk)) &&
      (!(al_truthy(xaAirOptTagsHasP(xaAirBlkAttrs(blk), "handler")))) &&
      (!al_truthy(xaAirOptHHasHandlerInEdgeP(inEdgesM.get(b)))) &&
      al_truthy(xaAirOptHHasBackedgeP(predsM.get(b), xaAirOptRnGet(rpoNum, b), rpoNum)))) {
      return xaAirOptHFindLhBparams(tail(rpo), blocks, predsM, inEdgesM, rpoNum, cons(b, acc));
    } else {
      return xaAirOptHFindLhBparams(tail(rpo), blocks, predsM, inEdgesM, rpoNum, acc);
    }
  }
}

/** Fast fact-only instruction scan (no IR mutation) used inside the loop-header parameter fact fixpoint. */
export function xaAirOptHLhScanInsts(insts: unknown, i: unknown, n: unknown, fm: unknown, condM: unknown, carcdrM: unknown, preFm: unknown, hasCe: unknown): unknown {
  if ((i >= n)) {
    return [fm, condM, preFm, hasCe, carcdrM];
  } else {
    const ins = al_vec_ref(insts, i);
    const op = xaAirInstOp(ins);
    const opstr = (stringp(op) ? op : al_str(op));
    const dsts = xaAirInstDsts(ins);
    const args = xaAirInstArgs(ins);
    const facts0 = xaAirInstFacts(ins);
    const d0 = (pairp(dsts) ? xaAirVDstName(head(dsts)) : null);
    const isCe = (al_bool((hasCe === null)) && al_equal(opstr, "h.catch.enter"));
    const npre = (al_truthy(isCe) ? fm : preFm);
    const nce = (al_truthy(hasCe) ? hasCe : isCe);
    if ((al_equal(opstr, "h.check") && pairp(dsts) && pairp(args) && pairp(tail(args)))) {
      const kf = xaAirOptHKindToFact(xaAirVOpArg1(nth(0n, args)));
      const nf = ((kf === null) ? facts0 : xaAirOptFactsAdd(facts0, kf));
      const fm1 = xaAirOptFmapAddList(fm, d0, nf);
      const xop = nth(1n, args);
      const fm2 = (
        (al_eq(xaAirVOpTag(xop), sym("var")) && (!(kf === null)))
          ? (() => {
            const xv = xaAirVOpArg1(xop);
            const fm2a = xaAirOptFmapAdd(fm1, xv, kf);
            if (al_truthy(xaAirOptHFactsNonNilP([kf]))) {
              return xaAirOptHAddCarcdrParents(xv, carcdrM, fm2a, 0n);
            } else {
              return fm2a;
            }
          })()
          : fm1
      );
      return xaAirOptHLhScanInsts(insts, al_wrap((i + 1n)), n, fm2, condM, carcdrM, npre, nce);
    } else if ((al_equal(opstr, "h.is") && pairp(dsts) && pairp(args) && pairp(tail(args)))) {
      const xop = nth(1n, args);
      const nc = (
        al_eq(xaAirVOpTag(xop), sym("var"))
          ? mapPut(condM, d0, [sym("is"), xaAirVOpArg1(nth(0n, args)), xaAirVOpArg1(xop)])
          : condM
      );
      return xaAirOptHLhScanInsts(insts, al_wrap((i + 1n)), n, fm, nc, carcdrM, npre, nce);
    } else if ((al_equal(opstr, "h.null?") && pairp(dsts) && pairp(args))) {
      const xop = nth(0n, args);
      const nc = (
        al_eq(xaAirVOpTag(xop), sym("var"))
          ? mapPut(condM, d0, [sym("null"), xaAirVOpArg1(xop)])
          : condM
      );
      return xaAirOptHLhScanInsts(insts, al_wrap((i + 1n)), n, fm, nc, carcdrM, npre, nce);
    } else {
      const singleDst = (pairp(dsts) && al_bool((tail(dsts) === null)));
      const pf = (al_truthy(singleDst) ? xaAirOptHDefProvenFact(opstr, args) : null);
      const nf = ((pf === null) ? facts0 : xaAirOptFactsAdd(facts0, pf));
      const fm1 = (stringp(d0) ? xaAirOptFmapAddList(fm, d0, nf) : fm);
      const fm2 = (
        (al_equal(opstr, "h.refine") &&
          stringp(d0) &&
          pairp(args) &&
          al_eq(xaAirVOpTag(head(args)), sym("var")))
          ? xaAirOptFmapAddList(fm1, d0, xaAirOptFmapGet(fm1, xaAirVOpArg1(head(args))))
          : fm1
      );
      const fm3 = (
        ((al_equal(opstr, "h.car") || al_equal(opstr, "h.cdr")) &&
          pairp(args) &&
          al_eq(xaAirVOpTag(nth(0n, args)), sym("var")) &&
          al_truthy(xaAirOptHFactsNonNilP(xaAirOptHOpFacts(nth(0n, args), fm2))))
          ? (() => {
            const xv = xaAirVOpArg1(nth(0n, args));
            return xaAirOptHAddCarcdrParents(xv, carcdrM, xaAirOptFmapAdd(fm2, xv, ["kind", "pair"]), 0n);
          })()
          : fm2
      );
      const ncarcdr = ((al_truthy(singleDst) &&
        stringp(d0) &&
        (al_equal(opstr, "h.car") || al_equal(opstr, "h.cdr")) &&
        pairp(args) &&
        al_eq(xaAirVOpTag(nth(0n, args)), sym("var"))) ? mapPut(carcdrM, d0, xaAirVOpArg1(nth(0n, args))) : ((al_truthy(singleDst) &&
        stringp(d0) &&
        al_equal(opstr, "h.refine") &&
        pairp(args) &&
        al_eq(xaAirVOpTag(head(args)), sym("var"))) ? (() => {
        const p = carcdrM.get(xaAirVOpArg1(head(args)));
        if ((p === null)) {
          return carcdrM;
        } else {
          return mapPut(carcdrM, d0, p);
        }
      })() : carcdrM));
      return xaAirOptHLhScanInsts(insts, al_wrap((i + 1n)), n, fm3, xaAirOptHNoteCondSrc(condM, opstr, d0, args), ncarcdr, npre, nce);
    }
  }
}

/** Single RPO pass of the loop-header fact-only fixpoint computing block exit fact maps. */
export function xaAirOptHLhScanRpo(rpo: unknown, blocks: unknown, predsM: unknown, inEdgesM: unknown, rpoNum: unknown, idom: unknown, lhPfacts: unknown, exitM: unknown, condM: unknown, carcdrM: unknown): unknown {
  if ((rpo === null)) {
    return exitM;
  } else {
    const b = head(rpo);
    const blk = al_vec_ref(blocks, b);
    const bname = xaAirBlkName(blk);
    const bparams = xaAirBlkParams(blk);
    const insts = xaAirBlkInsts(blk);
    const inEdges = inEdgesM.get(b);
    const isHandler = al_or(
      xaAirOptHHasHandlerInEdgeP(inEdges),
      () => xaAirOptTagsHasP(xaAirBlkAttrs(blk), "handler")
    );
    const rpreds = (((b === 0n) || al_truthy(isHandler)) ? null : xaAirOptHRpreds(predsM.get(b), rpoNum));
    const allDone = ((rpreds === null) ? null : xaAirOptHAllDoneP(rpreds, exitM));
    const inFm = ((b === 0n) ? xaAirOptHSeedParams(bparams, xaAirOptFmapEmpty()) : (al_truthy(isHandler) ? (() => {
      const epf = xaAirOptHCollectInParamFacts(inEdges, bparams, exitM, new Map(), null);
      const pfm = xaAirOptHApplyEdgePfacts(bparams, epf, xaAirOptFmapEmpty());
      return xaAirOptHSeedParams(bparams, pfm);
    })() : ((pairp(rpreds) && (tail(rpreds) === null) && al_truthy(allDone)) ? (() => {
      const p = head(rpreds);
      const pfm = xaAirOptHExitField(exitM, p, 0n);
      const pfm1 = xaAirOptHBranchEdgeFact(al_vec_ref(blocks, p), bname, condM, carcdrM, pfm);
      const epf = (
        (bparams === null)
          ? new Map()
          : xaAirOptHCollectInParamFacts(inEdges, bparams, exitM, new Map(), null)
      );
      const pfm2 = ((bparams === null) ? pfm1 : xaAirOptHApplyEdgePfacts(bparams, epf, pfm1));
      if ((bparams === null)) {
        return pfm2;
      } else {
        return xaAirOptHSeedParams(bparams, pfm2);
      }
    })() : ((pairp(rpreds) && al_truthy(allDone)) ? (() => {
      const p0 = head(rpreds);
      const fm0 = xaAirOptHExitField(exitM, p0, 0n);
      const fm1 = xaAirOptHInterPredsFm(tail(rpreds), exitM, fm0);
      const epf = (
        (bparams === null)
          ? new Map()
          : xaAirOptHCollectInParamFacts(inEdges, bparams, exitM, new Map(), null)
      );
      const fm2 = ((bparams === null) ? fm1 : xaAirOptHApplyEdgePfacts(bparams, epf, fm1));
      if ((bparams === null)) {
        return fm2;
      } else {
        return xaAirOptHSeedParams(bparams, fm2);
      }
    })() : (() => {
      const dh = xaSbGet(b, idom);
      const dom = ((dh === null) ? 0n : tail(dh));
      const pfm = xaAirOptHExitField(exitM, dom, 3n);
      const fm1 = ((!(pfm === null)) ? pfm : xaAirOptHExitField(exitM, dom, 0n));
      const fm0 = ((fm1 === null) ? xaAirOptFmapEmpty() : fm1);
      const lpm = lhPfacts.get(b);
      const epf = ((!(lpm === null)) ? lpm : ((bparams === null) ? new Map() : xaAirOptHCollectInParamFacts(inEdges, bparams, exitM, new Map(), null)));
      const fm2 = ((bparams === null) ? fm0 : xaAirOptHApplyEdgePfacts(bparams, epf, fm0));
      if ((bparams === null)) {
        return fm2;
      } else {
        return xaAirOptHSeedParams(bparams, fm2);
      }
    })()))));
    const sr = xaAirOptHLhScanInsts(insts, 0n, al_len(insts), inFm, condM, carcdrM, null, null);
    const efm = nth(0n, sr);
    const ncond = nth(1n, sr);
    const ncarcdr = nth(4n, sr);
    const pre = (al_truthy(nth(3n, sr)) ? nth(2n, sr) : null);
    return xaAirOptHLhScanRpo(tail(rpo), blocks, predsM, inEdgesM, rpoNum, idom, lhPfacts, mapPut(exitM, b, [efm, null, null, pre]), ncond, ncarcdr);
  }
}

/** Filters a block-param fact map down to verifier-valid IR facts for each parameter. */
export function xaAirOptHFilterPmLoop(bparams: unknown, pm: unknown, acc: unknown): unknown {
  if ((bparams === null)) {
    return acc;
  } else {
    const nm = xaAirVParamName(head(bparams));
    const fl = pm.get(nm);
    const vfl = ((fl === null) ? null : xaAirOptHFilterIrFacts(fl, null));
    return xaAirOptHFilterPmLoop(tail(bparams), pm, ((vfl === null) ? acc : mapPut(acc, nm, vfl)));
  }
}

/** Updates candidate loop-header parameter fact maps from all incoming edges (forward + back-edges). */
export function xaAirOptHLhUpdateAll(lhs: unknown, blocks: unknown, inEdgesM: unknown, exitM: unknown, prevM: unknown, outM: unknown, chg: unknown): unknown {
  if ((lhs === null)) {
    return cons(outM, chg);
  } else {
    const b = head(lhs);
    const bparams = xaAirBlkParams(al_vec_ref(blocks, b));
    const epf0 = xaAirOptHCollectInParamFacts(inEdgesM.get(b), bparams, exitM, new Map(), null);
    const epf = xaAirOptHFilterPmLoop(bparams, epf0, new Map());
    const prev = prevM.get(b);
    const same = (al_bool((!(prev === null))) && al_equal(epf, prev));
    return xaAirOptHLhUpdateAll(tail(lhs), blocks, inEdgesM, exitM, prevM, mapPut(outM, b, epf), (al_truthy(chg) ? chg : al_bool((!al_truthy(same)))));
  }
}

/** Bounded monotonically-shrinking fixpoint proving inductive loop-header block-parameter facts. */
export function xaAirOptHLhFixpoint(lhs: unknown, rpo: unknown, blocks: unknown, predsM: unknown, inEdgesM: unknown, rpoNum: unknown, idom: unknown, curM: unknown, rem: unknown): unknown {
  if ((rem <= 0n)) {
    return new Map();
  } else {
    const exitM = xaAirOptHLhScanRpo(rpo, blocks, predsM, inEdgesM, rpoNum, idom, curM, new Map(), new Map(), new Map());
    const ur = xaAirOptHLhUpdateAll(lhs, blocks, inEdgesM, exitM, curM, new Map(), null);
    if ((tail(ur) === null)) {
      return head(ur);
    } else {
      return xaAirOptHLhFixpoint(lhs, rpo, blocks, predsM, inEdgesM, rpoNum, idom, head(ur), al_wrap((rem - 1n)));
    }
  }
}

/** Checks whether any incoming CFG edge to a block is an exception-handler edge. */
export function xaAirOptHHasHandlerInEdgeP(inEdges: unknown): unknown {
  if ((inEdges === null)) {
    return null;
  } else if (al_truthy(nth(2n, head(inEdges)))) {
    return true;
  } else {
    return xaAirOptHHasHandlerInEdgeP(tail(inEdges));
  }
}

/**
 * Tests whether the edge from processed predecessor `p` into block `bname` can be taken: `live-m` maps a block whose
 * `br` condition this fact pass folded to its only live successor's name, and a block entered only over dead edges to
 * 'none (all its out-edges are dead).
 */
export function xaAirOptHEdgeLiveP(p: unknown, liveM: unknown, bname: unknown): unknown {
  const lv = liveM.get(p);
  return (al_bool((lv === null)) || (stringp(lv) && al_equal(lv, bname)));
}

/** Keeps the predecessors in `ps` whose edge into block `bname` can still be taken (xa-air-opt-h-edge-live-p). */
export function xaAirOptHLivePreds(ps: unknown, liveM: unknown, bname: unknown, acc: unknown): unknown {
  if ((ps === null)) {
    return reverse(acc);
  } else {
    return xaAirOptHLivePreds(tail(ps), liveM, bname, (al_truthy(xaAirOptHEdgeLiveP(head(ps), liveM, bname)) ? cons(head(ps), acc) : acc));
  }
}

/** Keeps the incoming edges `(pred args handler-p)` of block `bname` that can still be taken. */
export function xaAirOptHLiveInEdges(eds: unknown, liveM: unknown, bname: unknown, acc: unknown): unknown {
  if ((eds === null)) {
    return reverse(acc);
  } else {
    return xaAirOptHLiveInEdges(tail(eds), liveM, bname, (al_truthy(xaAirOptHEdgeLiveP(head(head(eds)), liveM, bname)) ? cons(head(eds), acc) : acc));
  }
}

/**
 * Name of the only successor a two-way `br` can take once the fact pass folded its condition (('k truth) in
 * cond-m), or nil while both edges stay live.
 */
export function xaAirOptHDecidedSucc(term: unknown, condM: unknown): unknown {
  if (((!(term === null)) && al_equal(al_str(xaAirTermOp(term)), "br"))) {
    const targs = xaAirTermArgs(term);
    const cOp = nth(0n, targs);
    const tRef = nth(1n, targs);
    const fRef = nth(2n, targs);
    if ((al_eq(xaAirVOpTag(cOp), sym("var")) &&
      al_eq(xaAirVOpTag(tRef), sym("blk-ref")) &&
      al_eq(xaAirVOpTag(fRef), sym("blk-ref")) &&
      (!(al_equal(xaAirVOpArg1(tRef), xaAirVOpArg1(fRef)))))) {
      const ci = condM.get(xaAirVOpArg1(cOp));
      if ((!(pairp(ci) && al_eq(head(ci), sym("k"))))) {
        return null;
      } else if (al_truthy(nth(1n, ci))) {
        return xaAirVOpArg1(tRef);
      } else {
        return xaAirVOpArg1(fRef);
      }
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/**
 * Drives AIR-H forward fact propagation in RPO order, joining predecessors, isolating catch handlers,
 * and falling back to pre-catch immediate-dominator facts at loop headers. Value, parameter and fixnum facts join
 * only predecessors whose edge is live (`live-m`), so a cascade of joins left with one live edge folds in one walk;
 * reusable check results still intersect every CFG predecessor, as they must dominate until cfold drops dead edges.
 * A single snapshot per block contains exit facts, checks, integer metadata and the optional pre-catch state.
 */
// local
function xaAirOptHFactsRpoLoop(rpo: unknown, blocks: readonly unknown[], predsM: unknown, inEdgesM: unknown, rpoNum: unknown, idom: unknown, lhPfacts: unknown, exitM: unknown, condM: unknown, carcdrM: unknown, subst: unknown, blksM: unknown, liveM: unknown): unknown {
  if ((rpo === null)) {
    return [subst, blksM];
  } else {
    const b = head(rpo);
    const blk = al_vec_ref(blocks, b);
    const ba = (pairp(blk) ? tail(blk) : null);
    const bb = (pairp(ba) ? tail(ba) : null);
    const bname = (pairp(bb) ? head(bb) : null);
    const bc = (pairp(bb) ? tail(bb) : null);
    const bparams0 = (pairp(bc) ? head(bc) : null);
    const bd = (pairp(bc) ? tail(bc) : null);
    const insts = (pairp(bd) ? head(bd) : null);
    const be = (pairp(bd) ? tail(bd) : null);
    const term0 = (pairp(be) ? head(be) : null);
    const bf = (pairp(be) ? tail(be) : null);
    const battrs = (pairp(bf) ? head(bf) : null);
    const lpm = ((lhPfacts === null) ? null : lhPfacts.get(b));
    const ap = (
      ((lpm === null) || (bparams0 === null))
        ? cons(bparams0, null)
        : xaAirOptHAttachParamFacts(bparams0, lpm, null, null)
    );
    const bparams = head(ap);
    const pchg = tail(ap);
    const inEdges0 = inEdgesM.get(b);
    const isHandler = al_or(xaAirOptHHasHandlerInEdgeP(inEdges0), () => xaAirOptTagsHasP(battrs, "handler"));
    const rpreds = (((b === 0n) || al_truthy(isHandler)) ? null : xaAirOptHRpreds(predsM.get(b), rpoNum));
    const allDone = ((rpreds === null) ? null : xaAirOptHAllDoneP(rpreds, exitM));
    const lpreds = (
      (al_truthy(allDone) && (al_len(liveM) > 0n))
        ? xaAirOptHLivePreds(rpreds, liveM, bname, null)
        : rpreds
    );
    const deadP = (al_truthy(allDone) ? al_bool((lpreds === null)) : null);
    const fpreds = ((al_truthy(deadP) || al_eq(lpreds, rpreds)) ? rpreds : ((xaListLen(lpreds) === xaListLen(rpreds)) ? rpreds : lpreds));
    const inEdges = (al_eq(fpreds, rpreds) ? inEdges0 : xaAirOptHLiveInEdges(inEdges0, liveM, bname, null));
    const inMeta = (((b === 0n) || al_truthy(isHandler)) ? cons(xaAirOptPmapEmpty(), xaAirOptPmapEmpty()) : ((pairp(fpreds) && (tail(fpreds) === null) && al_truthy(allDone)) ? (() => {
      const pm = xaAirOptHExitField(exitM, head(fpreds), 2n);
      if ((pm === null)) {
        return cons(xaAirOptPmapEmpty(), xaAirOptPmapEmpty());
      } else {
        return pm;
      }
    })() : ((pairp(fpreds) && al_truthy(allDone)) ? (() => {
      const pm0 = xaAirOptHExitField(exitM, head(fpreds), 2n);
      if ((pm0 === null)) {
        return cons(xaAirOptPmapEmpty(), xaAirOptPmapEmpty());
      } else {
        return xaAirOptHInterPredsMeta(tail(fpreds), exitM, pm0);
      }
    })() : cons(xaAirOptPmapEmpty(), xaAirOptPmapEmpty()))));
    const inRes = ((b === 0n) ? cons(xaAirOptHSeedParams(bparams, xaAirOptFmapEmpty()), xaAirOptFmapEmpty()) : (al_truthy(isHandler) ? (() => {
      const epf = xaAirOptHCollectInParamFacts(inEdges, bparams, exitM, new Map(), null);
      const pfm = xaAirOptHApplyEdgePfacts(bparams, epf, xaAirOptFmapEmpty());
      return cons(xaAirOptHSeedParams(bparams, pfm), xaAirOptFmapEmpty());
    })() : ((pairp(fpreds) && (tail(fpreds) === null) && al_truthy(allDone)) ? (() => {
      const p = head(fpreds);
      const pfm = xaAirOptHExitField(exitM, p, 0n);
      const pchk = (
        (tail(rpreds) === null)
          ? xaAirOptHExitField(exitM, p, 1n)
          : xaAirOptHInterPredsChk(tail(rpreds), exitM, xaAirOptHExitField(exitM, head(rpreds), 1n))
      );
      const pfm1 = xaAirOptHBranchEdgeFact(al_vec_ref(blocks, p), bname, condM, carcdrM, pfm);
      const epf = (
        (bparams === null)
          ? new Map()
          : xaAirOptHCollectInParamFacts(inEdges, bparams, exitM, new Map(), null)
      );
      const pfm2 = ((bparams === null) ? pfm1 : xaAirOptHApplyEdgePfacts(bparams, epf, pfm1));
      return cons(((bparams === null) ? pfm2 : xaAirOptHSeedParams(bparams, pfm2)), pchk);
    })() : ((pairp(fpreds) && al_truthy(allDone)) ? (() => {
      const p0 = head(fpreds);
      const fm0 = xaAirOptHExitField(exitM, p0, 0n);
      const fm1 = xaAirOptHInterPredsFm(tail(fpreds), exitM, fm0);
      const ck1 = xaAirOptHInterPredsChk(tail(rpreds), exitM, xaAirOptHExitField(exitM, head(rpreds), 1n));
      const epf = (
        (bparams === null)
          ? new Map()
          : xaAirOptHCollectInParamFacts(inEdges, bparams, exitM, new Map(), null)
      );
      const fm2 = ((bparams === null) ? fm1 : xaAirOptHApplyEdgePfacts(bparams, epf, fm1));
      return cons(((bparams === null) ? fm2 : xaAirOptHSeedParams(bparams, fm2)), ck1);
    })() : (() => {
      const dh = xaSbGet(b, idom);
      const dom = ((dh === null) ? 0n : tail(dh));
      const snapshot = exitM.get(dom);
      const fm1 = ((snapshot === null) ? null : al_or(al_vec_ref(snapshot, 3n), () => al_vec_ref(snapshot, 0n)));
      const ck1 = ((snapshot === null) ? null : al_or(al_vec_ref(snapshot, 4n), () => al_vec_ref(snapshot, 1n)));
      const fm0 = ((fm1 === null) ? xaAirOptFmapEmpty() : fm1);
      const ck0 = ((ck1 === null) ? xaAirOptFmapEmpty() : ck1);
      return cons(((bparams === null) ? fm0 : xaAirOptHSeedParams(bparams, fm0)), ck0);
    })()))));
    const ir = xaAirOptHFactsInsts(insts, 0n, al_len(insts), head(inRes), tail(inRes), condM, carcdrM, head(inMeta), tail(inMeta), subst, null, null, null, null, null);
    const ninsts = head(ir);
    const ir1 = tail(ir);
    const efm = head(ir1);
    const ir2 = tail(ir1);
    const echk = head(ir2);
    const ir3 = tail(ir2);
    const ncond = head(ir3);
    const ir4 = tail(ir3);
    const ecint = head(ir4);
    const ir5 = tail(ir4);
    const eshr1 = head(ir5);
    const ir6 = tail(ir5);
    const nsubst = head(ir6);
    const ir7 = tail(ir6);
    const ichg = head(ir7);
    const ir8 = tail(ir7);
    const ir9 = tail(ir8);
    const ir10 = tail(ir9);
    const hasCe = head(ir10);
    const ncarcdr = head(tail(ir10));
    const nterm = xaAirOptSubstTerm(term0, nsubst);
    const bchg = (al_truthy(pchg) ? pchg : (al_truthy(ichg) ? ichg : al_bool((!(al_eq(nterm, term0))))));
    const nblksM = (
      al_truthy(bchg)
        ? mapPut(blksM, b, xaAirMkBlk(b, bname, bparams, ninsts, nterm, battrs))
        : blksM
    );
    const nlive = (
      al_truthy(deadP)
        ? mapPut(liveM, b, sym("none"))
        : (() => {
          const ls = xaAirOptHDecidedSucc(nterm, ncond);
          if ((ls === null)) {
            return liveM;
          } else {
            return mapPut(liveM, b, ls);
          }
        })()
    );
    return xaAirOptHFactsRpoLoop(tail(rpo), blocks, predsM, inEdgesM, rpoNum, idom, lhPfacts, mapPut(exitM, b, [
      efm,
      echk,
      cons(ecint, eshr1),
      (al_truthy(hasCe) ? head(ir8) : null),
      (al_truthy(hasCe) ? head(ir9) : null)
    ]), ncond, ncarcdr, nsubst, nblksM, nlive);
  }
}

/** Overlays a sparse map of modified blocks onto the original block vector to build the updated vector. */
export function xaAirOptHMergeBlks(blocks: unknown, b: unknown, nb: unknown, blksM: unknown, acc: unknown): unknown {
  if ((b >= nb)) {
    return xaAirListToVec(reverse(acc));
  } else {
    const nb1 = blksM.get(b);
    return xaAirOptHMergeBlks(blocks, al_wrap((b + 1n)), nb, blksM, cons(((nb1 === null) ? al_vec_ref(blocks, b) : nb1), acc));
  }
}

/** Builds succs, preds, and in-edges for AIR-H facts, skipping instruction scans when no handler block exists. */
export function xaAirOptHCfgLoop(blocks: unknown, b: unknown, nb: unknown, blkidx: unknown, hasHnd: unknown, succsM: unknown, predsM: unknown, inEdgesM: unknown): unknown {
  if ((b >= nb)) {
    return [succsM, predsM, inEdgesM];
  } else {
    const blk = al_vec_ref(blocks, b);
    const term = xaAirBlkTerm(blk);
    const tedges = ((term === null) ? null : xaAirVTermEdgesLoop(xaAirTermArgs(term), blkidx, null));
    const alledges = (
      al_truthy(hasHnd)
        ? (() => {
          const insts = xaAirBlkInsts(blk);
          const cres = xaAirVCatchEdgesInsts(insts, 0n, al_len(insts), blkidx, null, new Map());
          return xaAppendFast(tedges, head(cres));
        })()
        : tedges
    );
    const succs = xaAirVEdgesToSuccs(alledges, null);
    return xaAirOptHCfgLoop(blocks, al_wrap((b + 1n)), nb, blkidx, hasHnd, mapPut(succsM, b, succs), xaAirVAddPreds(b, succs, predsM), xaAirVAddInEdges(b, alledges, inEdgesM));
  }
}

/** Checks in O(B) whether any reachable block has a backedge (predecessor with RPO rank >= block's rank). */
export function xaAirOptHAnyBackedgeP(rpo: unknown, predsM: unknown, rpoNum: unknown): unknown {
  if ((rpo === null)) {
    return null;
  } else {
    const b = head(rpo);
    if (al_truthy(xaAirOptHHasBackedgeP(predsM.get(b), xaAirOptRnGet(rpoNum, b), rpoNum))) {
      return true;
    } else {
      return xaAirOptHAnyBackedgeP(tail(rpo), predsM, rpoNum);
    }
  }
}

/** Single-block AIR-H needs intra-block facts and substitutions but no predecessor or exit-state tables. */
// local
function xaAirOptHFactsOne(blocks: unknown): unknown {
  const blk = al_vec_ref(blocks, 0n);
  const params = xaAirBlkParams(blk);
  const insts = xaAirBlkInsts(blk);
  const term = xaAirBlkTerm(blk);
  const rr = cons([0n], mapPut(new Map(), 0n, 0n));
  const ir = xaAirOptHFactsInsts(insts, 0n, al_len(insts), xaAirOptHSeedParams(params, xaAirOptFmapEmpty()), xaAirOptFmapEmpty(), new Map(), new Map(), xaAirOptPmapEmpty(), xaAirOptPmapEmpty(), new Map(), null, null, null, null, null);
  const nt = xaAirOptSubstTerm(term, nth(6n, ir));
  if ((al_truthy(nth(7n, ir)) || (!(al_eq(term, nt))))) {
    return [[xaAirMkBlk(0n, xaAirBlkName(blk), params, head(ir), nt, xaAirBlkAttrs(blk))], true, rr];
  } else {
    return [blocks, null, rr];
  }
}

/**
 * Executes AIR-H fact propagation and guard elimination over a block vector and applies deferred substs.
 * Builds CFG without scanning instructions when no handler exists and skips idom computation on acyclic CFGs.
 */
export function xaAirOptHFactsWithRpo(blocks: unknown, blkidx: unknown): unknown {
  const nb = al_len(blocks);
  if ((nb <= 0n)) {
    return [blocks, null, null];
  } else if ((nb === 1n)) {
    return xaAirOptHFactsOne(blocks);
  } else {
    return xaAirOptHFactsMulti(blocks, blkidx, nb);
  }
}

/** Propagate facts where multiple blocks can contribute incoming facts or exceptional edges. */
// local
function xaAirOptHFactsMulti(blocks: unknown, blkidx: unknown, nb: bigint): unknown {
  const hasHnd = xaAirOptHasHandlerP(blocks, 0n, nb);
  const hcfg = xaAirOptHCfgLoop(blocks, 0n, nb, blkidx, hasHnd, new Map(), new Map(), new Map());
  const rpo = xaAirOptRpoDense(blocks, blkidx, hasHnd, nth(0n, hcfg));
  const rpoNum = xaAirOptRpoRank(rpo, nb);
  const rpoPair = cons(rpo, rpoNum);
  const predsM = nth(1n, hcfg);
  const inEdgesM = nth(2n, hcfg);
  const hasLoop = xaAirOptHAnyBackedgeP(rpo, predsM, rpoNum);
  const idom = (
    al_truthy(hasLoop)
      ? xaAirVComputeIdomLoop(rpo, predsM, mapPut(new Map(), 0n, 0n), xaAirOptRnMap(rpo, rpoNum))
      : new Map()
  );
  const lhs = (
    al_truthy(hasLoop)
      ? xaAirOptHFindLhBparams(rpo, blocks, predsM, inEdgesM, rpoNum, null)
      : null
  );
  const lhPfacts = (
    (lhs === null)
      ? null
      : xaAirOptHLhFixpoint(lhs, rpo, blocks, predsM, inEdgesM, rpoNum, idom, new Map(), 3n)
  );
  const allVis = al_bool((xaAirOptRnCount(rpoNum) === nb));
  const res = xaAirOptHFactsRpoLoop(rpo, blocks, predsM, inEdgesM, (al_truthy(allVis) ? null : rpoNum), idom, lhPfacts, new Map(), new Map(), new Map(), new Map(), new Map(), new Map());
  const subst = nth(0n, res);
  const blksM = nth(1n, res);
  const changed = al_bool((al_len(blksM) > 0n));
  const hasSubst = al_bool((al_len(subst) > 0n));
  if ((al_truthy(changed) || al_truthy(hasSubst))) {
    const next = (al_truthy(changed) ? xaAirOptHMergeBlks(blocks, 0n, nb, blksM, null) : blocks);
    return [
      (
        ((!al_truthy(hasSubst)) || al_truthy(allVis))
          ? next
          : xaAirOptApplySubstBlks(next, 0n, nb, subst, null)
      ),
      true,
      rpoPair
    ];
  } else {
    return [blocks, null, rpoPair];
  }
}

/** Runs AIR-H fact propagation over raw block arrays and returns `(blocks . changed-p)`. */
export function xaAirOptHFactsCore(blocks: unknown, blkidx: unknown): unknown {
  const r = xaAirOptHFactsWithRpo(blocks, blkidx);
  return cons(nth(0n, r), nth(1n, r));
}

/** Standalone AIR-H fact-propagation and redundant-check elimination pass on a function. */
export function xaAirOptHFacts(fn: unknown): unknown {
  const r = xaAirOptHFactsCore(xaAirFnBlocks(fn), xaAirFnBlkidx(fn));
  if ((tail(r) === null)) {
    return fn;
  } else {
    return xaAirOptRebuildFn(fn, head(r));
  }
}

/**
 * H-level Constant Folding & Branch Simplification
 * Resolves an AIR-H operand to a tagged constant (nil, case-folded sym, or 61-bit fix) from immediates or cval-m.
 */
export function xaAirOptHResolveCval(opnd: unknown, cvalM: unknown): unknown {
  if ((!pairp(opnd))) {
    return null;
  } else {
    const tag = head(opnd);
    if (al_eq(tag, sym("imm-nil"))) {
      return cons(null, null);
    } else if (al_eq(tag, sym("imm-t"))) {
      return cons(sym("sym"), "t");
    } else if (al_eq(tag, sym("imm-sym"))) {
      return cons(sym("sym"), stringDowncase(al_str(nth(1n, opnd))));
    } else if (al_eq(tag, sym("imm-i"))) {
      const n = nth(1n, opnd);
      if (al_truthy(xaAirLFixnumFits(n))) {
        return cons(sym("fix"), n);
      } else {
        return null;
      }
    } else if (al_eq(tag, sym("var"))) {
      return cvalM.get(nth(1n, opnd));
    } else if (al_eq(tag, sym("imm-data"))) {
      const literals = cvalM.get(sym("literal-vecs"));
      const v = ((literals === null) ? null : literals.get(al_str(nth(1n, opnd))));
      if ((v === null)) {
        return null;
      } else {
        return cons(sym("vec"), v);
      }
    } else {
      return null;
    }
  }
}

/** Evaluates h.eq statically for identical SSA vars or resolved constants (folding t with sym t, case-insensitive). */
export function xaAirOptHEvalEq(aOp: unknown, bOp: unknown, cvalM: unknown): unknown {
  if ((al_eq(xaAirVOpTag(aOp), sym("var")) &&
    al_eq(xaAirVOpTag(bOp), sym("var")) &&
    al_equal(xaAirVOpArg1(aOp), xaAirVOpArg1(bOp)))) {
    return cons(true, true);
  } else {
    const ca = xaAirOptHResolveCval(aOp, cvalM);
    const cb = xaAirOptHResolveCval(bOp, cvalM);
    if (((ca === null) || (cb === null))) {
      return null;
    } else {
      const ta = head(ca);
      const tb = head(cb);
      if ((!(al_eq(ta, tb)))) {
        return cons(true, null);
      } else if ((al_eq(ta, null) || al_eq(ta, true))) {
        return cons(true, true);
      } else if (al_eq(ta, sym("sym"))) {
        return cons(true, al_equal(tail(ca), tail(cb)));
      } else if (al_eq(ta, sym("fix"))) {
        return cons(true, al_bool((tail(ca) === tail(cb))));
      } else {
        return null;
      }
    }
  }
}

/** Constant-folds wrapping fixnum binary ops (h.fx.*), leaving division or modulo by zero unfolded. */
export function xaAirOptHEvalFxBin(opstr: unknown, a: unknown, b: unknown): unknown {
  if (al_equal(opstr, "h.fx.add")) {
    return cons(true, al_wrap((a + b)));
  } else if (al_equal(opstr, "h.fx.sub")) {
    return cons(true, al_wrap((a - b)));
  } else if (al_equal(opstr, "h.fx.mul")) {
    return cons(true, al_wrap((a * b)));
  } else if (al_equal(opstr, "h.fx.and")) {
    return cons(true, (a & b));
  } else if (al_equal(opstr, "h.fx.or")) {
    return cons(true, (a | b));
  } else if (al_equal(opstr, "h.fx.xor")) {
    return cons(true, (a ^ b));
  } else if (al_equal(opstr, "h.fx.shl")) {
    return cons(true, al_wrap((a << (b & 63n))));
  } else if (al_equal(opstr, "h.fx.shr")) {
    return cons(true, (a >> (b & 63n)));
  } else if ((al_equal(opstr, "h.fx.div") && (!(b === 0n)))) {
    return cons(true, al_wrap(al_div(a, b)));
  } else if ((al_equal(opstr, "h.fx.mod") && (!(b === 0n)))) {
    return cons(true, al_mod(a, b));
  } else {
    return null;
  }
}

/** Constant-folds fixnum and generic numeric comparisons on two known fixnums. */
export function xaAirOptHEvalFxCmp(opstr: unknown, a: unknown, b: unknown): unknown {
  if ((al_equal(opstr, "h.fx.eq") || al_equal(opstr, "h.num.eq"))) {
    return cons(true, al_bool((a === b)));
  } else if ((al_equal(opstr, "h.fx.lt") || al_equal(opstr, "h.lt"))) {
    return cons(true, al_bool((a < b)));
  } else if ((al_equal(opstr, "h.fx.le") || al_equal(opstr, "h.le"))) {
    return cons(true, al_bool((a <= b)));
  } else if ((al_equal(opstr, "h.fx.gt") || al_equal(opstr, "h.gt"))) {
    return cons(true, al_bool((a > b)));
  } else if ((al_equal(opstr, "h.fx.ge") || al_equal(opstr, "h.ge"))) {
    return cons(true, al_bool((a >= b)));
  } else {
    return null;
  }
}

/**
 * Constant-folds generic h.add/h.sub/h.mul on two fixnums only when the exact result fits in 61 bits
 * so BigInt-promoting arithmetic is never mis-folded.
 */
export function xaAirOptHEvalGenArith(opstr: unknown, a: unknown, b: unknown): unknown {
  const r = (al_equal(opstr, "h.add") ? (a + b) : (al_equal(opstr, "h.sub") ? (a - b) : (al_equal(opstr, "h.mul") ? (a * b) : null)));
  if ((numberp(r) && al_truthy(xaAirLFixnumFits(r)))) {
    return cons(true, r);
  } else {
    return null;
  }
}

/** Evaluates safe scalar projections of a boxed static vector, preserving errors on other operands. */
export function xaAirOptHCfoldVecRead(op: unknown, args: unknown, cvalM: unknown): unknown {
  const a = xaAirOptHResolveCval(head(args), cvalM);
  if ((!(al_eq(head(a), sym("vec"))))) {
    return null;
  } else {
    const v = tail(a);
    const n = al_len(v);
    if (al_equal(op, "h.vec.len")) {
      return cons(sym("fix"), n);
    } else {
      const idx = xaAirOptHResolveCval(nth(1n, args), cvalM);
      const i = tail(idx);
      if ((al_eq(head(idx), sym("fix")) && (i >= 0n) && (i < n))) {
        const e = al_vec_ref(v, i);
        if ((numberp(e) && (!f64p(e)) && al_truthy(xaAirLFixnumFits(e)))) {
          return cons(sym("fix"), e);
        } else {
          return null;
        }
      } else {
        return null;
      }
    }
  }
}

/** Intra-block AIR-H constant folding for immutable vector reads, predicates, and scalar arithmetic. */
export function xaAirOptHCfoldInsts(insts: unknown, i: unknown, n: unknown, cvalM: unknown, cb1M: unknown, acc: unknown, chg: unknown): unknown {
  if ((i >= n)) {
    return [(al_truthy(chg) ? xaAirListToVec(reverse(acc)) : insts), cvalM, cb1M, chg];
  } else {
    const ins = al_vec_ref(insts, i);
    const ia = (pairp(ins) ? tail(ins) : null);
    const dsts = (pairp(ia) ? head(ia) : null);
    const ib = (pairp(ia) ? tail(ia) : null);
    const op = (pairp(ib) ? head(ib) : null);
    const ic = (pairp(ib) ? tail(ib) : null);
    const args = (pairp(ic) ? head(ic) : null);
    const id = (pairp(ic) ? tail(ic) : null);
    const facts = (pairp(id) ? head(id) : null);
    const ie = (pairp(id) ? tail(id) : null);
    const src = (pairp(ie) ? head(ie) : null);
    const ig = (pairp(ie) ? tail(ie) : null);
    const attrs = (pairp(ig) ? head(ig) : null);
    const opstr = (stringp(op) ? op : al_str(op));
    const d0 = (pairp(dsts) ? xaAirVDstName(head(dsts)) : null);
    if ((al_equal(opstr, "h.const") && stringp(d0) && pairp(args))) {
      const cv = xaAirOptHResolveCval(nth(0n, args), cvalM);
      return xaAirOptHCfoldInsts(insts, al_wrap((i + 1n)), n, ((cv === null) ? cvalM : mapPut(cvalM, d0, cv)), cb1M, cons(ins, acc), chg);
    } else if ((al_equal(opstr, "h.refine") && stringp(d0) && pairp(args))) {
      const cv = xaAirOptHResolveCval(head(args), cvalM);
      return xaAirOptHCfoldInsts(insts, al_wrap((i + 1n)), n, (al_eq(head(cv), sym("vec")) ? mapPut(cvalM, d0, cv) : cvalM), cb1M, cons(ins, acc), chg);
    } else if ((stringp(d0) && pairp(args) && (al_equal(opstr, "h.vec.len") || al_equal(opstr, "h.vec.ref")))) {
      const cv = xaAirOptHCfoldVecRead(opstr, args, cvalM);
      if ((cv === null)) {
        return xaAirOptHCfoldInsts(insts, al_wrap((i + 1n)), n, cvalM, cb1M, cons(ins, acc), chg);
      } else {
        const ni = xaAirMkInst(dsts, "h.const", [[sym("imm-i"), tail(cv)]], ["fix"], src, null);
        return xaAirOptHCfoldInsts(insts, al_wrap((i + 1n)), n, mapPut(cvalM, d0, cv), cb1M, cons(ni, acc), true);
      }
    } else if ((al_equal(opstr, "h.is") &&
      stringp(d0) &&
      pairp(args) &&
      al_eq(xaAirVOpTag(head(args)), sym("imm-kind")) &&
      al_equal(xaAirVOpArg1(head(args)), "vec") &&
      al_eq(head(xaAirOptHResolveCval(nth(1n, args), cvalM)), sym("vec")))) {
      const ni = xaAirOptHB1FoldInst(dsts, src, attrs, true);
      return xaAirOptHCfoldInsts(insts, al_wrap((i + 1n)), n, cvalM, mapPut(cb1M, d0, sym("true")), cons(ni, acc), true);
    } else if ((al_equal(opstr, "h.null?") && stringp(d0) && pairp(args))) {
      const ca = xaAirOptHResolveCval(nth(0n, args), cvalM);
      if ((ca === null)) {
        return xaAirOptHCfoldInsts(insts, al_wrap((i + 1n)), n, cvalM, cb1M, cons(ins, acc), chg);
      } else {
        const truth = al_eq(head(ca), null);
        const nins = xaAirOptHB1FoldInst(dsts, src, attrs, truth);
        return xaAirOptHCfoldInsts(insts, al_wrap((i + 1n)), n, cvalM, mapPut(cb1M, d0, (al_truthy(truth) ? sym("true") : sym("false"))), cons(nins, acc), true);
      }
    } else if (((al_equal(opstr, "h.eq") || al_equal(opstr, "h.ne")) &&
      stringp(d0) &&
      pairp(args) &&
      pairp(tail(args)))) {
      const er = xaAirOptHEvalEq(nth(0n, args), nth(1n, args), cvalM);
      if ((er === null)) {
        return xaAirOptHCfoldInsts(insts, al_wrap((i + 1n)), n, cvalM, cb1M, cons(ins, acc), chg);
      } else {
        const truth = (al_equal(opstr, "h.eq") ? tail(er) : al_bool((!al_truthy(tail(er)))));
        const nins = xaAirOptHB1FoldInst(dsts, src, attrs, truth);
        return xaAirOptHCfoldInsts(insts, al_wrap((i + 1n)), n, cvalM, mapPut(cb1M, d0, (al_truthy(truth) ? sym("true") : sym("false"))), cons(nins, acc), true);
      }
    } else if ((stringp(d0) && pairp(args) && pairp(tail(args)))) {
      const ca = xaAirOptHResolveCval(nth(0n, args), cvalM);
      if (((!(ca === null)) && al_eq(head(ca), sym("fix")))) {
        const cb = xaAirOptHResolveCval(nth(1n, args), cvalM);
        if (((!(cb === null)) && al_eq(head(cb), sym("fix")))) {
          const av = tail(ca);
          const bv = tail(cb);
          const fxr = xaAirOptHEvalFxBin(opstr, av, bv);
          const gar = ((fxr === null) ? xaAirOptHEvalGenArith(opstr, av, bv) : fxr);
          if ((!(gar === null))) {
            const rv = xaAirOptFxWrap(tail(gar));
            const nf = xaAirOptFactsAdd(xaAirOptFactsDelUnique(facts), "fix");
            const nins = xaAirMkInst(dsts, "h.const", [[sym("imm-i"), rv]], nf, src, attrs);
            return xaAirOptHCfoldInsts(insts, al_wrap((i + 1n)), n, mapPut(cvalM, d0, cons(sym("fix"), rv)), cb1M, cons(nins, acc), true);
          } else {
            const cmpr = xaAirOptHEvalFxCmp(opstr, av, bv);
            if ((cmpr === null)) {
              return xaAirOptHCfoldInsts(insts, al_wrap((i + 1n)), n, cvalM, cb1M, cons(ins, acc), chg);
            } else {
              const truth = tail(cmpr);
              const nins = xaAirOptHB1FoldInst(dsts, src, attrs, truth);
              return xaAirOptHCfoldInsts(insts, al_wrap((i + 1n)), n, cvalM, mapPut(cb1M, d0, (al_truthy(truth) ? sym("true") : sym("false"))), cons(nins, acc), true);
            }
          }
        } else {
          return xaAirOptHCfoldInsts(insts, al_wrap((i + 1n)), n, cvalM, cb1M, cons(ins, acc), chg);
        }
      } else {
        return xaAirOptHCfoldInsts(insts, al_wrap((i + 1n)), n, cvalM, cb1M, cons(ins, acc), chg);
      }
    } else {
      return xaAirOptHCfoldInsts(insts, al_wrap((i + 1n)), n, cvalM, cb1M, cons(ins, acc), chg);
    }
  }
}

/** Strips "unique" and "young" ownership facts when folding a defining instruction into a constant. */
export function xaAirOptFactsDelUnique(facts: unknown): unknown {
  return xaAirOptAttrsDelLoop(xaAirOptAttrsDelLoop(facts, "unique", null), "young", null);
}

/** Rewrites a conditional br terminator into an unconditional jump when its b1 condition is statically known. */
export function xaAirOptCfoldTerm(term: unknown, cb1M: unknown): unknown {
  if (((!(term === null)) && al_equal(al_str(xaAirTermOp(term)), "br"))) {
    const args = xaAirTermArgs(term);
    const cOp = nth(0n, args);
    if (al_eq(xaAirVOpTag(cOp), sym("var"))) {
      const cv = cb1M.get(xaAirVOpArg1(cOp));
      if ((cv === null)) {
        return term;
      } else {
        const tgt = (al_eq(cv, sym("true")) ? nth(1n, args) : nth(2n, args));
        return xaAirMkTerm("jump", [tgt], xaAirTermSrc(term), xaAirTermAttrs(term));
      }
    } else {
      return term;
    }
  } else {
    return term;
  }
}

/** Runs AIR-H constant folding and branch simplification across blocks in RPO order. */
export function xaAirOptHCfoldRpoLoop(rpo: unknown, blocks: unknown, cvalM: unknown, cb1M: unknown, blksM: unknown): unknown {
  if ((rpo === null)) {
    return blksM;
  } else {
    const b = head(rpo);
    const blk = al_vec_ref(blocks, b);
    const insts = xaAirBlkInsts(blk);
    const ir = xaAirOptHCfoldInsts(insts, 0n, al_len(insts), cvalM, cb1M, null, null);
    const ncval = nth(1n, ir);
    const ncb1 = nth(2n, ir);
    const ichg = nth(3n, ir);
    const term0 = xaAirBlkTerm(blk);
    const nterm = xaAirOptCfoldTerm(term0, ncb1);
    const bchg = (al_truthy(ichg) ? ichg : al_bool((!(al_eq(nterm, term0)))));
    const nblksM = (
      al_truthy(bchg)
        ? mapPut(blksM, b, xaAirMkBlk(b, xaAirBlkName(blk), xaAirBlkParams(blk), nth(0n, ir), nterm, xaAirBlkAttrs(blk)))
        : blksM
    );
    return xaAirOptHCfoldRpoLoop(tail(rpo), blocks, ncval, ncb1, nblksM);
  }
}

/** Executes AIR-H constant folding and branch simplification on a block vector and merges modified blocks. */
export function xaAirOptHCfoldWithRpo(blocks: unknown, blkidx: unknown, rpoOpt: unknown, literals: unknown): unknown {
  const nb = al_len(blocks);
  if ((nb <= 0n)) {
    return cons(blocks, null);
  } else {
    const rpo = ((nb === 1n) ? [0n] : ((!(rpoOpt === null)) ? rpoOpt : head(xaAirOptBlksRpo(blocks, blkidx))));
    const cvals = ((literals === null) ? new Map() : mapPut(new Map(), sym("literal-vecs"), literals));
    const blksM = xaAirOptHCfoldRpoLoop(rpo, blocks, cvals, new Map(), new Map());
    if ((al_len(blksM) === 0n)) {
      return cons(blocks, null);
    } else {
      return cons(xaAirOptHMergeBlks(blocks, 0n, nb, blksM, null), true);
    }
  }
}

/** Runs AIR-H constant folding and branch simplification without a cached RPO, returning `(blocks . changed-p)`. */
export function xaAirOptHCfoldCore(blocks: unknown, blkidx: unknown): unknown {
  return xaAirOptHCfoldWithRpo(blocks, blkidx, null, null);
}

/** Standalone AIR-H constant-folding and branch-simplification pass on a function. */
export function xaAirOptHCfold(fn: unknown): unknown {
  const r = xaAirOptHCfoldCore(xaAirFnBlocks(fn), xaAirFnBlkidx(fn));
  if ((tail(r) === null)) {
    return fn;
  } else {
    return xaAirOptRebuildFn(fn, head(r));
  }
}

/** Single-pass reverse-RPO use-count DCE (max 2 passes if loop-carried; reuses updated uses-m) */
export function xaAirOptDceRpoLoopU(blocks: unknown, revRpo: unknown, usesM: unknown, remIters: unknown, anyChanged: unknown): unknown {
  if ((remIters <= 0n)) {
    return cons(blocks, anyChanged);
  } else {
    const nb = al_len(blocks);
    const res = xaAirOptDceRevRpoBlks(revRpo, blocks, usesM, new Map(), null);
    const blksM = nth(0n, res);
    const uses1 = nth(1n, res);
    const chg = nth(2n, res);
    if ((chg === null)) {
      return cons(blocks, anyChanged);
    } else {
      const nblocks = xaAirOptHMergeBlks(blocks, 0n, nb, blksM, null);
      if (((nb <= 1n) || (remIters <= 1n))) {
        return cons(nblocks, true);
      } else {
        return xaAirOptDceRpoLoopU(nblocks, revRpo, uses1, al_wrap((remIters - 1n)), true);
      }
    }
  }
}

/** Counts initial uses and runs the bounded reverse-RPO DCE fixpoint loop. */
export function xaAirOptDceRpoLoop(blocks: unknown, revRpo: unknown, remIters: unknown, anyChanged: unknown): unknown {
  if ((remIters <= 0n)) {
    return cons(blocks, anyChanged);
  } else {
    const usesM = xaAirOptCountUsesBlks(blocks, 0n, al_len(blocks), new Map());
    return xaAirOptDceRpoLoopU(blocks, revRpo, usesM, remIters, anyChanged);
  }
}

/**
 * Runs single-pass reverse-RPO effect-safe DCE (in SSA every def dominates its uses so one reverse-RPO sweep
 * with incremental use-count decrements collapses all dead instruction chains) reusing an optional RPO order.
 */
export function xaAirOptDceWithRpo(blocks: unknown, blkidx: unknown, rpoOpt: unknown): unknown {
  const nb = al_len(blocks);
  if ((nb <= 0n)) {
    return cons(blocks, null);
  } else {
    const revRpo = ((nb === 1n) ? [0n] : ((!(rpoOpt === null)) ? reverse(rpoOpt) : reverse(head(xaAirOptBlksRpo(blocks, blkidx)))));
    const dr = xaAirOptDceRpoLoop(blocks, revRpo, 1n, null);
    if ((tail(dr) === null)) {
      return cons(blocks, null);
    } else {
      return cons(head(dr), true);
    }
  }
}

/** Mark operands of a retained instruction or terminator in the reverse-SSA sweep. The set is local to this sweep. */
// local
/** @unique live: !map, -> !map */
function xaAirOptDceLiveOps(wl: unknown, live: ReadonlyMap<unknown, unknown>): ReadonlyMap<unknown, unknown> {
  if ((wl === null)) {
    return live;
  } else {
    const op = head(wl);
    const rem = tail(wl);
    if ((!pairp(op))) {
      return xaAirOptDceLiveOps(rem, live);
    } else {
      const tag = head(op);
      if (al_eq(tag, sym("var"))) {
        return xaAirOptDceLiveOps(rem, mapPut(live, head(tail(op)), 1n));
      } else if (al_eq(tag, sym("blk-ref"))) {
        const args = nth(2n, op);
        return xaAirOptDceLiveOps(((rem === null) ? args : xaRevPrepend(args, rem)), live);
      } else if (al_eq(tag, sym("sw-arm"))) {
        const bref = nth(2n, op);
        if ((pairp(bref) && al_eq(head(bref), sym("blk-ref")))) {
          const args = nth(2n, bref);
          return xaAirOptDceLiveOps(((rem === null) ? args : xaRevPrepend(args, rem)), live);
        } else {
          return xaAirOptDceLiveOps(rem, live);
        }
      } else {
        return xaAirOptDceLiveOps(rem, live);
      }
    }
  }
}

/**
 * Sweep one block backwards, retaining a unique mark set across both instructions and block boundaries.
 * In reverse RPO of reachable SSA, all uses of a result have already been seen at its def, including edge arguments.
 */
// local
/** @unique live: !map */
function xaAirOptDceLiveSweep(blocks: unknown, todo: unknown, live: ReadonlyMap<unknown, unknown>, edits: unknown, b: unknown, insts: unknown, i: unknown, acc: unknown, changed: unknown, dstTail: unknown): unknown {
  if ((i >= 0n)) {
    const ins = al_vec_ref(insts, i);
    const first = al_eq(dstTail, sym("start"));
    const ia = (pairp(ins) ? tail(ins) : null);
    const dsts = (al_truthy(first) ? (pairp(ia) ? head(ia) : null) : dstTail);
    const unused = (pairp(dsts) && al_bool((!live.has(head(head(dsts))))));
    if ((al_truthy(unused) && pairp(tail(dsts)))) {
      return xaAirOptDceLiveSweep(blocks, todo, live, edits, b, insts, i, acc, changed, tail(dsts));
    } else if ((al_truthy(unused) && al_truthy(xaAirOptDceDeadEffectsP(ins, first)))) {
      return xaAirOptDceLiveSweep(blocks, todo, live, edits, b, insts, al_wrap((i - 1n)), (
        al_truthy(changed)
          ? acc
          : xaAirOptDceCopySuffix(insts, al_wrap((i + 1n)), al_wrap((al_len(insts) - 1n)), null)
      ), true, sym("start"));
    } else {
      const ib = (pairp(ia) ? tail(ia) : null);
      const ic = (pairp(ib) ? tail(ib) : null);
      return xaAirOptDceLiveSweep(blocks, todo, xaAirOptDceLiveOps((pairp(ic) ? head(ic) : null), live), edits, b, insts, al_wrap((i - 1n)), (al_truthy(changed) ? cons(ins, acc) : null), changed, sym("start"));
    }
  } else {
    const nextEdits = (
      al_truthy(changed)
        ? (() => {
          const blk = al_vec_ref(blocks, b);
          const ba = (pairp(blk) ? tail(blk) : null);
          const bb = (pairp(ba) ? tail(ba) : null);
          const bc = (pairp(bb) ? tail(bb) : null);
          const bd = (pairp(bc) ? tail(bc) : null);
          const be = (pairp(bd) ? tail(bd) : null);
          const bf = (pairp(be) ? tail(be) : null);
          return mapPut(edits, b, xaAirMkBlk(
            (pairp(ba) ? head(ba) : null),
            (pairp(bb) ? head(bb) : null),
            (pairp(bc) ? head(bc) : null),
            xaAirListToVec(acc),
            (pairp(be) ? head(be) : null),
            (pairp(bf) ? head(bf) : null)
          ));
        })()
        : edits
    );
    if ((todo === null)) {
      if ((al_len(nextEdits) === 0n)) {
        return cons(blocks, null);
      } else {
        return cons(xaAirOptHMergeBlks(blocks, 0n, al_len(blocks), nextEdits, null), true);
      }
    } else {
      const nextB = head(todo);
      const blk = al_vec_ref(blocks, nextB);
      const ba = (pairp(blk) ? tail(blk) : null);
      const bb = (pairp(ba) ? tail(ba) : null);
      const bc = (pairp(bb) ? tail(bb) : null);
      const bd = (pairp(bc) ? tail(bc) : null);
      const nextInsts = (pairp(bd) ? head(bd) : null);
      const be = (pairp(bd) ? tail(bd) : null);
      const term = (pairp(be) ? head(be) : null);
      return xaAirOptDceLiveSweep(blocks, tail(todo), ((term === null) ? live : xaAirOptDceLiveOps(xaAirTermArgs(term), live)), nextEdits, nextB, nextInsts, al_wrap((al_len(nextInsts) - 1n)), null, null, sym("start"));
    }
  }
}

/** Start the reverse SSA sweep with no open block and a private mark set. */
// local
function xaAirOptDceLiveBlks(revRpo: unknown, blocks: unknown): unknown {
  return xaAirOptDceLiveSweep(blocks, revRpo, new Map(), new Map(), -1n, null, -1n, null, null, sym("start"));
}

/** DCE after unreachable pruning. Keep use-count semantics on exceptional CFGs, or if no full RPO is available. */
// local
function xaAirOptDceAfterPrune(pr: unknown, exceptional: unknown): unknown {
  const blocks = nth(0n, pr);
  const nb = al_len(blocks);
  const rpo = nth(3n, pr);
  if (((!al_truthy(exceptional)) && (nb === 1n))) {
    return xaAirOptDceLiveBlks([0n], blocks);
  } else if (((!al_truthy(exceptional)) && pairp(rpo) && (xaListLen(rpo) === nb))) {
    return xaAirOptDceLiveBlks(reverse(rpo), blocks);
  } else {
    return xaAirOptDceWithRpo(blocks, nth(1n, pr), rpo);
  }
}

/** Runs reverse-RPO effect-safe DCE without a cached RPO, returning `(blocks . changed-p)`. */
export function xaAirOptDceCore(blocks: unknown, blkidx: unknown): unknown {
  return xaAirOptDceWithRpo(blocks, blkidx, null);
}

/** Standalone reverse-RPO effect-safe DCE pass on an AIR function, rebuilding metadata if modified. */
export function xaAirOptDceFn(fn: unknown): unknown {
  const dr = xaAirOptDceCore(xaAirFnBlocks(fn), xaAirFnBlkidx(fn));
  if ((tail(dr) === null)) {
    return fn;
  } else {
    return xaAirOptRebuildFn(fn, head(dr));
  }
}

/**
 * H-level DCE & unreachable block pruning
 * Prunes CFG-unreachable blocks and runs reverse-RPO effect-safe DCE on an AIR-H function.
 */
export function xaAirOptHDce(fn: unknown): unknown {
  return xaAirOptDceFn(xaAirOptPruneUnreachable(fn));
}

/**
 * Bounded Leaf Inliner at AIR-H
 * Rejects AIR-H candidates with instrumentation, a special entry ABI, or dynamic return arity.
 */
export function xaAirOptHInlineFnForbiddenAttrP(fn: unknown): unknown {
  const attrs = xaAirFnAttrs(fn);
  return al_or(
    xaAirVHasAttrP(attrs, "noinline"),
    () => al_or(
      xaAirVHasAttrP(attrs, "entry"),
      () => al_or(
        xaAirVHasAttrP(attrs, "noguard"),
        () => al_or(
          xaAirVHasAttrP(attrs, "prof-fid"),
          () => al_or(
            xaAirVHasAttrP(attrs, "trace"),
            () => al_or(xaAirVHasAttrP(attrs, "noreturn"), () => xaAirVHasAttrP(attrs, "var-results"))
          )
        )
      )
    )
  );
}

/** Checks whether any destination SSA value carries the "unique" FBIP ownership fact (blocking inlining). */
export function xaAirOptHInlineDstsUniqueP(dsts: unknown, valtbl: unknown): unknown {
  if ((dsts === null)) {
    return null;
  } else if (al_truthy(xaAirVHasFactP(xaAirVValFacts(xaAirVDstName(head(dsts)), valtbl), "unique"))) {
    return true;
  } else {
    return xaAirOptHInlineDstsUniqueP(tail(dsts), valtbl);
  }
}

/** Verifies that none of a candidate callee's parameters carry "unique" ownership facts. */
export function xaAirOptHInlineParamsOkP(params: unknown, valtbl: unknown): unknown {
  if ((params === null)) {
    return true;
  } else {
    const p = head(params);
    const nm = xaAirVParamName(p);
    if ((al_truthy(xaAirVHasFactP(xaAirVParamFacts(p), "unique")) ||
      al_truthy(xaAirVHasFactP(xaAirVValFacts(nm, valtbl), "unique")))) {
      return null;
    } else {
      return xaAirOptHInlineParamsOkP(tail(params), valtbl);
    }
  }
}

/** Ensures every imm-data operand in a candidate callee references immutable data, including boxed vector literals. */
export function xaAirOptHInlineDataOkP(args: unknown, dataKinds: unknown): unknown {
  if ((args === null)) {
    return true;
  } else {
    const a = head(args);
    if (al_eq(xaAirVOpTag(a), sym("imm-data"))) {
      const dk = dataKinds.get(al_str(xaAirVOpArg1(a)));
      if ((al_equal(dk, "string") ||
        al_equal(dk, "symbol") ||
        al_equal(dk, "bigint") ||
        al_equal(dk, "vec"))) {
        return xaAirOptHInlineDataOkP(tail(args), dataKinds);
      } else {
        return null;
      }
    } else {
      return xaAirOptHInlineDataOkP(tail(args), dataKinds);
    }
  }
}

/**
 * Checks whether an instruction is safe to clone during AIR-H inlining: no calls, scoping/closure/case/low-level ops,
 * consuming ops, unique facts, disallowed op flags, or mutable data references. `h.refine` is allowed only in
 * multi-block DAG callees (`allow-refine-p`) and only when its input is a `val`-typed `'var` (so `bind-params`
 * always preserves `'var` invariants after parameter substitution).
 */
export function xaAirOptHInlineInstOkP(ins: unknown, valtbl: unknown, dataKinds: unknown, allowRefineP: unknown): unknown {
  const op = xaAirInstOp(ins);
  const opstr = al_str(op);
  const info = xaAirOpInfo(op);
  if ((info === null)) {
    return null;
  } else {
    const flags = xaAirVOpFlags(info);
    if (al_truthy(xaAirVAnyCallOpP(opstr))) {
      return null;
    } else if (al_equal(opstr, "h.refine")) {
      const args = xaAirInstArgs(ins);
      const a0 = (pairp(args) ? head(args) : null);
      const ty0 = (((!(a0 === null)) && al_eq(xaAirVOpTag(a0), sym("var"))) ? xaAirVOpType(a0, valtbl) : null);
      return (
        al_truthy(allowRefineP)
          ? (
            al_bool((!(ty0 === null))) &&
            (
              al_equal(al_str(ty0), "val") &&
              (
                al_bool((!(al_truthy(xaAirVHasFactP(xaAirInstFacts(ins), "unique"))))) &&
                al_bool((!(al_truthy(xaAirOptHInlineDstsUniqueP(xaAirInstDsts(ins), valtbl)))))
              )
            )
          )
          : null
      );
    } else if ((al_equal(opstr, "h.catch.enter") ||
      al_equal(opstr, "h.catch.exit") ||
      al_equal(opstr, "h.arena.enter") ||
      al_equal(opstr, "h.arena.exit") ||
      al_equal(opstr, "h.clo.new") ||
      al_equal(opstr, "h.case") ||
      al_equal(opstr, "l.alloca") ||
      al_equal(opstr, "l.clo.self") ||
      al_equal(opstr, "l.sys") ||
      al_equal(opstr, "l.tc.load") ||
      al_equal(opstr, "l.tc.store"))) {
      return null;
    } else if ((!((flags & 1510n) === 0n))) {
      return null;
    } else if (al_truthy(xaAirVIsConsumingP(ins))) {
      return null;
    } else if (al_truthy(xaAirVHasFactP(xaAirInstFacts(ins), "unique"))) {
      return null;
    } else if (al_truthy(xaAirOptHInlineDstsUniqueP(xaAirInstDsts(ins), valtbl))) {
      return null;
    } else if ((!(al_truthy(xaAirOptHInlineDataOkP(xaAirInstArgs(ins), dataKinds))))) {
      return null;
    } else {
      return true;
    }
  }
}

/** Verifies that every instruction in a candidate callee block passes AIR-H inline safety checks. */
export function xaAirOptHInlineInstsOkP(insts: unknown, i: unknown, n: unknown, valtbl: unknown, dataKinds: unknown, allowRefineP: unknown): unknown {
  if ((i >= n)) {
    return true;
  } else if ((!(al_truthy(xaAirOptHInlineInstOkP(al_vec_ref(insts, i), valtbl, dataKinds, allowRefineP))))) {
    return null;
  } else {
    return xaAirOptHInlineInstsOkP(insts, al_wrap((i + 1n)), n, valtbl, dataKinds, allowRefineP);
  }
}

/** Validates a candidate callee terminator: arity-matching ret, or jump/br/switch when multi-block inlining is enabled. */
export function xaAirOptHInlineTermOkP(term: unknown, nrets: unknown, dataKinds: unknown, allowCtrlP: unknown): unknown {
  if ((term === null)) {
    return null;
  } else {
    const opstr = al_str(xaAirTermOp(term));
    const targs = xaAirTermArgs(term);
    return (
      al_truthy(xaAirOptHInlineDataOkP(targs, dataKinds))
        ? (al_equal(opstr, "ret") ? al_bool((xaListLen(targs) === nrets)) : ((al_truthy(allowCtrlP) &&
          (al_equal(opstr, "jump") || al_equal(opstr, "br") || al_equal(opstr, "switch"))) ? true : null))
        : null
    );
  }
}

/** Verifies that every 'blk-ref and 'sw-arm target in a candidate terminator resolves in the callee's blkidx. */
export function xaAirOptHInlineTermRefsValidP(ops: unknown, blkidx: unknown): unknown {
  if ((ops === null)) {
    return true;
  } else {
    const op = head(ops);
    const tag = xaAirVOpTag(op);
    if (al_eq(tag, sym("blk-ref"))) {
      if ((blkidx.get(xaAirVOpArg1(op)) === null)) {
        return null;
      } else {
        return xaAirOptHInlineTermRefsValidP(tail(ops), blkidx);
      }
    } else if (al_eq(tag, sym("sw-arm"))) {
      const bref = xaAirVOpArg2(op);
      if (((!(al_eq(xaAirVOpTag(bref), sym("blk-ref")))) || (blkidx.get(xaAirVOpArg1(bref)) === null))) {
        return null;
      } else {
        return xaAirOptHInlineTermRefsValidP(tail(ops), blkidx);
      }
    } else {
      return xaAirOptHInlineTermRefsValidP(tail(ops), blkidx);
    }
  }
}

/** Checks whether block 0 has any incoming CFG edge, which disqualifies entry-block splicing during multi-block inlining. */
export function xaAirOptHInlineEntryHasPredP(blocks: unknown, b: unknown, nb: unknown, blkidx: unknown): unknown {
  if ((b >= nb)) {
    return null;
  } else {
    const succs = xaAirOptBlkSuccs(al_vec_ref(blocks, b), blkidx);
    if (al_truthy(xaAirOptListHasEqP(succs, 0n))) {
      return true;
    } else {
      return xaAirOptHInlineEntryHasPredP(blocks, al_wrap((b + 1n)), nb, blkidx);
    }
  }
}

/** Iterative three-color DFS (gray=1, black=2) detecting back-edges from one starting block in a callee CFG. */
export function xaAirOptHInlineDfsAcyclic(stk: unknown, color: unknown, blocks: unknown, blkidx: unknown): unknown {
  if ((stk === null)) {
    return cons(true, color);
  } else {
    const top = head(stk);
    const b = head(top);
    const rem = tail(top);
    if ((rem === null)) {
      return xaAirOptHInlineDfsAcyclic(tail(stk), mapPut(color, b, 2n), blocks, blkidx);
    } else {
      const s = head(rem);
      const nstk = cons(cons(b, tail(rem)), tail(stk));
      const sc = color.get(s);
      if (((!(sc === null)) && (sc === 1n))) {
        return cons(null, color);
      } else if (((!(sc === null)) && (sc === 2n))) {
        return xaAirOptHInlineDfsAcyclic(nstk, color, blocks, blkidx);
      } else {
        const ss = xaAirOptBlkSuccs(al_vec_ref(blocks, s), blkidx);
        return xaAirOptHInlineDfsAcyclic(cons(cons(s, ss), nstk), mapPut(color, s, 1n), blocks, blkidx);
      }
    }
  }
}

/** Runs three-color cycle detection across all blocks of a callee to prove its CFG is a DAG. */
export function xaAirOptHInlineAcyclicAllP(b: unknown, nb: unknown, color: unknown, blocks: unknown, blkidx: unknown): unknown {
  if ((b >= nb)) {
    return true;
  } else if ((!(color.get(b) === null))) {
    return xaAirOptHInlineAcyclicAllP(al_wrap((b + 1n)), nb, color, blocks, blkidx);
  } else {
    const ss = xaAirOptBlkSuccs(al_vec_ref(blocks, b), blkidx);
    const dr = xaAirOptHInlineDfsAcyclic([cons(b, ss)], mapPut(color, b, 1n), blocks, blkidx);
    if ((head(dr) === null)) {
      return null;
    } else {
      return xaAirOptHInlineAcyclicAllP(al_wrap((b + 1n)), nb, tail(dr), blocks, blkidx);
    }
  }
}

/** Proves a multi-block callee is acyclic and has an entry block with no predecessors before splicing. */
export function xaAirOptHInlineAcyclicP(blocks: unknown, blkidx: unknown): unknown {
  const nb = al_len(blocks);
  return (
    (!(al_truthy(xaAirOptHInlineEntryHasPredP(blocks, 0n, nb, blkidx))))
      ? xaAirOptHInlineAcyclicAllP(0n, nb, new Map(), blocks, blkidx)
      : null
  );
}

/**
 * Validates the instruction budget (`max-insts` whole-callee cap), presence of at least one return, and clone
 * safety of a DAG candidate. Multiple `ret` blocks are allowed: `xa-air-opt-h-inline-clone-term` converts each
 * into a `jump post-bname <retval>`, so all rets converge on the caller's split continuation block.
 */
export function xaAirOptHInlineMultiBlksOkP(blocks: unknown, b: unknown, nb: unknown, nrets: unknown, valtbl: unknown, blkidx: unknown, dataKinds: unknown, totInsts: unknown, retCount: unknown, maxInsts: unknown): unknown {
  if ((b >= nb)) {
    return al_bool((retCount >= 1n));
  } else {
    const blk = al_vec_ref(blocks, b);
    const insts = xaAirBlkInsts(blk);
    const ni = al_len(insts);
    const ntot = al_wrap((totInsts + ni));
    const term = xaAirBlkTerm(blk);
    const nret = (al_equal(al_str(xaAirTermOp(term)), "ret") ? al_wrap((retCount + 1n)) : retCount);
    if (((al_wrap((ntot + nb)) <= maxInsts) &&
      (!(al_truthy(xaAirVHasAttrP(xaAirBlkAttrs(blk), "handler")))) &&
      al_truthy(xaAirOptHInlineParamsOkP(xaAirBlkParams(blk), valtbl)) &&
      al_truthy(xaAirOptHInlineInstsOkP(insts, 0n, ni, valtbl, dataKinds, true)) &&
      al_truthy(xaAirOptHInlineTermOkP(term, nrets, dataKinds, true)) &&
      al_truthy(xaAirOptHInlineTermRefsValidP(xaAirTermArgs(term), blkidx)))) {
      return xaAirOptHInlineMultiBlksOkP(blocks, al_wrap((b + 1n)), nb, nrets, valtbl, blkidx, dataKinds, ntot, nret, maxInsts);
    } else {
      return null;
    }
  }
}

/**
 * Classifies a small leaf or bounded acyclic decision tree for inlining under the caller's growth budget. The raised
 * `320`-inst multi-block instruction cap and the 7..48-block window apply only to pure (`caps == 0`) callees (paired
 * with a 360-inst pure caller budget in `xa-air-opt-h-inline-insts`); impure callees keep the original `<= 35`
 * per-callee cap and the `<= 6`-block window.
 */
export function xaAirOptHInlineCalleeOkP(fn: unknown, dataKinds: unknown): unknown {
  if (al_truthy(xaAirOptHInlineFnForbiddenAttrP(fn))) {
    return null;
  } else {
    const blocks = xaAirFnBlocks(fn);
    const nb = al_len(blocks);
    const valtbl = xaAirFnValtbl(fn);
    const nrets = xaListLen(xaAirFnRets(fn));
    const pureP = al_equal(xaAirFnCaps(fn), 0n);
    const maxInsts = (al_truthy(pureP) ? 320n : 35n);
    if ((nb === 1n)) {
      const blk0 = al_vec_ref(blocks, 0n);
      const insts = xaAirBlkInsts(blk0);
      const term = xaAirBlkTerm(blk0);
      return (
        (!(al_truthy(xaAirVHasAttrP(xaAirBlkAttrs(blk0), "handler"))))
          ? (
            (al_len(insts) <= 20n)
              ? (
                al_truthy(xaAirOptHInlineTermOkP(term, nrets, dataKinds, null))
                  ? (
                    (xaListLen(xaAirBlkParams(blk0)) === xaListLen(xaAirFnParams(fn)))
                      ? (
                        al_truthy(xaAirOptHInlineParamsOkP(xaAirFnParams(fn), valtbl))
                          ? xaAirOptHInlineInstsOkP(insts, 0n, al_len(insts), valtbl, dataKinds, null)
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
    } else if (((nb >= 2n) && (nrets <= 1n) && ((al_truthy(pureP) && (nb <= 48n)) || (nb <= 6n)))) {
      const blk0 = al_vec_ref(blocks, 0n);
      const blkidx = xaAirFnBlkidx(fn);
      return (
        (xaListLen(xaAirBlkParams(blk0)) === xaListLen(xaAirFnParams(fn)))
          ? (
            al_truthy(xaAirOptHInlineMultiBlksOkP(blocks, 0n, nb, nrets, valtbl, blkidx, dataKinds, 0n, 0n, maxInsts))
              ? xaAirOptHInlineAcyclicP(blocks, blkidx)
              : null
          )
          : null
      );
    } else {
      return null;
    }
  }
}

/** Indexes static data kinds for cloning and retains boxed literal payloads for read folding. */
export function xaAirOptHInlineBuildDataKinds(dataList: unknown, acc: unknown): unknown {
  if ((dataList === null)) {
    return acc;
  } else {
    const d = head(dataList);
    const name = al_str(nth(0n, d));
    const kind = al_str(nth(1n, d));
    const payload = nth(2n, d);
    const next = mapPut(acc, name, kind);
    return xaAirOptHInlineBuildDataKinds(tail(dataList), (
      (al_equal(kind, "vec") && vecp(payload))
        ? (() => {
          const old = acc.get(sym("literal-vecs"));
          return mapPut(next, sym("literal-vecs"), mapPut(((old === null) ? new Map() : old), name, payload));
        })()
        : next
    ));
  }
}

/** Collects all module functions passing xa-air-opt-h-inline-callee-ok-p into a callee lookup map. */
export function xaAirOptHInlineBuildCands(fns: unknown, dataKinds: unknown, acc: unknown): unknown {
  if ((fns === null)) {
    return acc;
  } else {
    const fn = head(fns);
    const nacc = (al_truthy(xaAirOptHInlineCalleeOkP(fn, dataKinds)) ? mapPut(acc, xaAirFnName(fn), fn) : acc);
    return xaAirOptHInlineBuildCands(tail(fns), dataKinds, nacc);
  }
}

/** Verifies that call-site argument count and SSA types exactly match the callee's entry parameters. */
export function xaAirOptHInlineArgsMatchP(cargs: unknown, cparams: unknown, valtbl: unknown): unknown {
  if (((cargs === null) && (cparams === null))) {
    return true;
  } else if (((cargs === null) || (cparams === null))) {
    return null;
  } else {
    const aty = xaAirVOpType(head(cargs), valtbl);
    const pty = xaAirVParamType(head(cparams));
    if (((!(aty === null)) && al_truthy(xaAirTypeEqP(aty, pty)))) {
      return xaAirOptHInlineArgsMatchP(tail(cargs), tail(cparams), valtbl);
    } else {
      return null;
    }
  }
}

/** Verifies that call-site destination count and SSA types exactly match the callee's return signature. */
export function xaAirOptHInlineDstsMatchP(dsts: unknown, frets: unknown): unknown {
  if (((dsts === null) && (frets === null))) {
    return true;
  } else if (((dsts === null) || (frets === null))) {
    return null;
  } else {
    if (al_truthy(xaAirTypeEqP(xaAirVDstType(head(dsts)), head(frets)))) {
      return xaAirOptHInlineDstsMatchP(tail(dsts), tail(frets));
    } else {
      return null;
    }
  }
}

/** Substitutes a cloned callee 'var operand through the inliner's fresh-name/argument map. */
export function xaAirOptHInlineSubstOp(opnd: unknown, subst: unknown): unknown {
  if ((pairp(opnd) && al_eq(head(opnd), sym("var")))) {
    const rep = subst.get(nth(1n, opnd));
    if ((rep === null)) {
      return opnd;
    } else {
      return rep;
    }
  } else {
    return opnd;
  }
}

/** Applies the inliner's variable-renaming map across a list of cloned callee operands. */
export function xaAirOptHInlineSubstOps(ops: unknown, subst: unknown, acc: unknown): unknown {
  if ((ops === null)) {
    return reverse(acc);
  } else {
    return xaAirOptHInlineSubstOps(tail(ops), subst, cons(xaAirOptHInlineSubstOp(head(ops), subst), acc));
  }
}

/** Rewrites variable names inside ("len-of" v) facts on cloned instructions, dropping the fact if replaced by a non-var. */
export function xaAirOptHInlineRenameFact(f: unknown, subst: unknown): unknown {
  if ((pairp(f) && al_equal(head(f), "len-of") && pairp(tail(f)))) {
    const rep = xaAirOptHInlineSubstOp([sym("var"), nth(1n, f)], subst);
    if (al_eq(xaAirVOpTag(rep), sym("var"))) {
      return ["len-of", xaAirVOpArg1(rep)];
    } else {
      return null;
    }
  } else {
    return f;
  }
}

/** Renames all variable-bearing facts on a cloned callee instruction. */
export function xaAirOptHInlineRenameFacts(facts: unknown, subst: unknown, acc: unknown): unknown {
  if ((facts === null)) {
    return reverse(acc);
  } else {
    const nf = xaAirOptHInlineRenameFact(head(facts), subst);
    return xaAirOptHInlineRenameFacts(tail(facts), subst, ((nf === null) ? acc : cons(nf, acc)));
  }
}

/** Binds callee parameters to call-site args, materializing h.const temps for non-var val args to keep 'var invariants. */
export function xaAirOptHInlineBindParams(cparams: unknown, cargs: unknown, src: unknown, usedNames: unknown, curVt: unknown, cnt: unknown, inlSubst: unknown, acc: unknown, emitted: unknown): unknown {
  if ((cparams === null)) {
    return [usedNames, curVt, cnt, inlSubst, acc, emitted];
  } else {
    const p = head(cparams);
    const pname = xaAirVParamName(p);
    const pty = xaAirVParamType(p);
    const carg = head(cargs);
    if (al_eq(xaAirVOpTag(carg), sym("var"))) {
      return xaAirOptHInlineBindParams(tail(cparams), tail(cargs), src, usedNames, curVt, cnt, mapPut(inlSubst, pname, carg), acc, emitted);
    } else if (al_equal(al_str(pty), "val")) {
      const fr = xaAirOptFreshVar((pname + "_i"), cnt, usedNames);
      const tname = head(fr);
      const ncnt = tail(fr);
      const nused = mapPut(usedNames, tname, true);
      const pf = xaAirOptHDefProvenFact("h.const", [carg]);
      const nfacts = ((pf === null) ? null : [pf]);
      const cins = xaAirMkInst([[tname, "val"]], "h.const", [carg], nfacts, src, null);
      const ncurVt = mapPut(curVt, tname, [-1n, "val", nfacts, -1n, -1n, "h.const"]);
      const nsubst = mapPut(inlSubst, pname, [sym("var"), tname]);
      return xaAirOptHInlineBindParams(tail(cparams), tail(cargs), src, nused, ncurVt, ncnt, nsubst, cons(cins, acc), al_wrap((emitted + 1n)));
    } else {
      return xaAirOptHInlineBindParams(tail(cparams), tail(cargs), src, usedNames, curVt, cnt, mapPut(inlSubst, pname, carg), acc, emitted);
    }
  }
}

/** Allocates caller-unique SSA names for a cloned instruction's destinations and records them in inl-subst and valtbl. */
export function xaAirOptHInlineRenameDsts(cdsts: unknown, instFacts: unknown, op: unknown, usedNames: unknown, curVt: unknown, cnt: unknown, inlSubst: unknown, acc: unknown): unknown {
  if ((cdsts === null)) {
    return [reverse(acc), usedNames, curVt, cnt, inlSubst];
  } else {
    const d = head(cdsts);
    const dname = xaAirVDstName(d);
    const dty = xaAirVDstType(d);
    const fr = xaAirOptFreshVar((dname + "_i"), cnt, usedNames);
    const ndname = head(fr);
    const ncnt = tail(fr);
    const nused = mapPut(usedNames, ndname, true);
    const ncurVt = mapPut(curVt, ndname, [-1n, dty, instFacts, -1n, -1n, op]);
    const nsubst = mapPut(inlSubst, dname, [sym("var"), ndname]);
    return xaAirOptHInlineRenameDsts(tail(cdsts), instFacts, op, nused, ncurVt, ncnt, nsubst, cons([ndname, dty], acc));
  }
}

/** Clones a callee block's instructions into the caller with fresh destinations, substituted args, renamed facts, and source spans. */
export function xaAirOptHInlineCloneInsts(cinsts: unknown, i: unknown, n: unknown, callSrc: unknown, usedNames: unknown, curVt: unknown, cnt: unknown, inlSubst: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return [usedNames, curVt, cnt, inlSubst, acc];
  } else {
    const cins = al_vec_ref(cinsts, i);
    const op = xaAirInstOp(cins);
    const cfacts = xaAirInstFacts(cins);
    const nargs = xaAirOptHInlineSubstOps(xaAirInstArgs(cins), inlSubst, null);
    const dr = xaAirOptHInlineRenameDsts(xaAirInstDsts(cins), cfacts, op, usedNames, curVt, cnt, inlSubst, null);
    const ndsts = nth(0n, dr);
    const u1 = nth(1n, dr);
    const vt1 = nth(2n, dr);
    const cnt1 = nth(3n, dr);
    const sub1 = nth(4n, dr);
    const nfacts = xaAirOptHInlineRenameFacts(cfacts, sub1, null);
    const csrc = (() => {
      const s = xaAirInstSrc(cins);
      if ((s === null)) {
        return callSrc;
      } else {
        return s;
      }
    })();
    const nins = xaAirMkInst(ndsts, op, nargs, nfacts, csrc, xaAirInstAttrs(cins));
    return xaAirOptHInlineCloneInsts(cinsts, al_wrap((i + 1n)), n, callSrc, u1, vt1, cnt1, sub1, cons(nins, acc));
  }
}

/** Wires single-block callee return values to call destinations via ret-subst (for vars) or materialized const ops (for immediates). */
export function xaAirOptHInlineBindRets(dsts: unknown, srets: unknown, src: unknown, retSubst: unknown, acc: unknown, emitted: unknown): unknown {
  if ((dsts === null)) {
    return [retSubst, acc, emitted];
  } else {
    const d = head(dsts);
    const dname = xaAirVDstName(d);
    const dty = xaAirVDstType(d);
    const r = head(srets);
    if (al_eq(xaAirVOpTag(r), sym("var"))) {
      return xaAirOptHInlineBindRets(tail(dsts), tail(srets), src, mapPut(retSubst, dname, r), acc, emitted);
    } else if (al_equal(al_str(dty), "val")) {
      const pf = xaAirOptHDefProvenFact("h.const", [r]);
      const nfacts = ((pf === null) ? null : [pf]);
      const cins = xaAirMkInst([d], "h.const", [r], nfacts, src, null);
      return xaAirOptHInlineBindRets(tail(dsts), tail(srets), src, retSubst, cons(cins, acc), al_wrap((emitted + 1n)));
    } else if ((al_equal(al_str(dty), "i64") && al_eq(xaAirVOpTag(r), sym("imm-i")))) {
      const cins = xaAirMkInst([d], "l.add", [r, [sym("imm-i"), 0n]], null, src, null);
      return xaAirOptHInlineBindRets(tail(dsts), tail(srets), src, retSubst, cons(cins, acc), al_wrap((emitted + 1n)));
    } else {
      return xaAirOptHInlineBindRets(tail(dsts), tail(srets), src, mapPut(retSubst, dname, r), acc, emitted);
    }
  }
}

/** Sums instruction counts across a callee's blocks to enforce the per-caller 200-inst inlining budget. */
export function xaAirOptHInlineCountInstsBlks(blocks: unknown, b: unknown, nb: unknown, acc: unknown): unknown {
  if ((b >= nb)) {
    return acc;
  } else {
    return xaAirOptHInlineCountInstsBlks(blocks, al_wrap((b + 1n)), nb, al_wrap((acc + al_len(xaAirBlkInsts(al_vec_ref(blocks, b))))));
  }
}

/** Seeds the caller's used-block-name set so cloned callee blocks and split continuations never collide. */
export function xaAirOptHInlineSeedBnames(blocks: unknown, b: unknown, nb: unknown, acc: unknown): unknown {
  if ((b >= nb)) {
    return acc;
  } else {
    return xaAirOptHInlineSeedBnames(blocks, al_wrap((b + 1n)), nb, mapPut(acc, xaAirBlkName(al_vec_ref(blocks, b)), true));
  }
}

/** Allocates fresh caller-unique block names for every block of a multi-block callee. */
export function xaAirOptHInlineAllocBnames(blocks: unknown, b: unknown, nb: unknown, usedBnames: unknown, bCnt: unknown, bnameMap: unknown): unknown {
  if ((b >= nb)) {
    return [usedBnames, bCnt, bnameMap];
  } else {
    const oldBn = xaAirBlkName(al_vec_ref(blocks, b));
    const fr = xaAirOptFreshVar((oldBn + "_ib"), bCnt, usedBnames);
    const newBn = head(fr);
    const ncnt = tail(fr);
    return xaAirOptHInlineAllocBnames(blocks, al_wrap((b + 1n)), nb, mapPut(usedBnames, newBn, true), ncnt, mapPut(bnameMap, oldBn, newBn));
  }
}

/** Allocates fresh SSA names for a cloned non-entry callee block's parameters and updates inl-subst and valtbl. */
export function xaAirOptHInlineRenameBparams(bparams: unknown, usedNames: unknown, curVt: unknown, cnt: unknown, inlSubst: unknown, acc: unknown): unknown {
  if ((bparams === null)) {
    return [reverse(acc), usedNames, curVt, cnt, inlSubst];
  } else {
    const p = head(bparams);
    const pname = xaAirVParamName(p);
    const pty = xaAirVParamType(p);
    const pfacts = xaAirVParamFacts(p);
    const fr = xaAirOptFreshVar((pname + "_i"), cnt, usedNames);
    const npname = head(fr);
    const ncnt = tail(fr);
    const nused = mapPut(usedNames, npname, true);
    const ncurVt = mapPut(curVt, npname, [-1n, pty, pfacts, -1n, -1n, "param"]);
    const nsubst = mapPut(inlSubst, pname, [sym("var"), npname]);
    return xaAirOptHInlineRenameBparams(tail(bparams), nused, ncurVt, ncnt, nsubst, cons([npname, pty, pfacts], acc));
  }
}

/** Remaps a cloned 'blk-ref target label through bname-map and substitutes its block-argument operands. */
export function xaAirOptHInlineRewriteBlkRef(opnd: unknown, inlSubst: unknown, bnameMap: unknown): unknown {
  const oldBn = nth(1n, opnd);
  const newBn = bnameMap.get(oldBn);
  return [
    sym("blk-ref"),
    ((newBn === null) ? oldBn : newBn),
    xaAirOptHInlineSubstOps(nth(2n, opnd), inlSubst, null)
  ];
}

/** Rewrites a single terminator operand ('var, 'blk-ref, or 'sw-arm) for a cloned callee block. */
export function xaAirOptHInlineRewriteTermOp(opnd: unknown, inlSubst: unknown, bnameMap: unknown): unknown {
  if ((!pairp(opnd))) {
    return opnd;
  } else {
    const tag = head(opnd);
    if (al_eq(tag, sym("var"))) {
      return xaAirOptHInlineSubstOp(opnd, inlSubst);
    } else if (al_eq(tag, sym("blk-ref"))) {
      return xaAirOptHInlineRewriteBlkRef(opnd, inlSubst, bnameMap);
    } else if (al_eq(tag, sym("sw-arm"))) {
      const tgt = nth(2n, opnd);
      return [
        sym("sw-arm"),
        nth(1n, opnd),
        (
          (pairp(tgt) && al_eq(head(tgt), sym("blk-ref")))
            ? xaAirOptHInlineRewriteBlkRef(tgt, inlSubst, bnameMap)
            : tgt
        )
      ];
    } else {
      return opnd;
    }
  }
}

/** Rewrites all operands of a cloned callee block's non-return terminator. */
export function xaAirOptHInlineRewriteTermOps(ops: unknown, inlSubst: unknown, bnameMap: unknown, acc: unknown): unknown {
  if ((ops === null)) {
    return reverse(acc);
  } else {
    return xaAirOptHInlineRewriteTermOps(tail(ops), inlSubst, bnameMap, cons(xaAirOptHInlineRewriteTermOp(head(ops), inlSubst, bnameMap), acc));
  }
}

/** Clones a multi-block callee terminator, lowering ret into a jump to the caller's split continuation block. */
export function xaAirOptHInlineCloneTerm(term: unknown, postBname: unknown, callSrc: unknown, inlSubst: unknown, bnameMap: unknown): unknown {
  const opstr = al_str(xaAirTermOp(term));
  const targs = xaAirTermArgs(term);
  const tsrc = (() => {
    const s = xaAirTermSrc(term);
    if ((s === null)) {
      return callSrc;
    } else {
      return s;
    }
  })();
  if (al_equal(opstr, "ret")) {
    const srets = xaAirOptHInlineSubstOps(targs, inlSubst, null);
    return xaAirMkTerm("jump", [[sym("blk-ref"), postBname, srets]], tsrc, null);
  } else {
    return xaAirMkTerm(
      xaAirTermOp(term),
      xaAirOptHInlineRewriteTermOps(targs, inlSubst, bnameMap, null),
      tsrc,
      xaAirTermAttrs(term)
    );
  }
}

/** Clones a multi-block callee's blocks in RPO order into extra-blks-m so value renamings dominate all cloned uses. */
export function xaAirOptHInlineCloneBlksRpo(crpo: unknown, cblocks: unknown, bnameMap: unknown, postBname: unknown, callSrc: unknown, usedNames: unknown, curVt: unknown, cnt: unknown, inlSubst: unknown, nextBid: unknown, extraBlksM: unknown): unknown {
  if ((crpo === null)) {
    return [usedNames, curVt, cnt, inlSubst, nextBid, extraBlksM];
  } else {
    const cb = head(crpo);
    const cblk = al_vec_ref(cblocks, cb);
    const newBn = bnameMap.get(xaAirBlkName(cblk));
    const pr = (
      (cb === 0n)
        ? [null, usedNames, curVt, cnt, inlSubst]
        : xaAirOptHInlineRenameBparams(xaAirBlkParams(cblk), usedNames, curVt, cnt, inlSubst, null)
    );
    const nbparams = nth(0n, pr);
    const cinsts = xaAirBlkInsts(cblk);
    const cl = xaAirOptHInlineCloneInsts(cinsts, 0n, al_len(cinsts), callSrc, nth(1n, pr), nth(2n, pr), nth(3n, pr), nth(4n, pr), null);
    const ninsts = xaAirListToVec(reverse(nth(4n, cl)));
    const nterm = xaAirOptHInlineCloneTerm(xaAirBlkTerm(cblk), postBname, callSrc, nth(3n, cl), bnameMap);
    const __th_1 = cblk;
    const __th_2 = xaAirBlkAttrs(__th_1);
    const __th_3 = xaAirMkBlk(nextBid, newBn, nbparams, ninsts, nterm, __th_2);
    const __th_4 = mapPut(extraBlksM, nextBid, __th_3);
    return xaAirOptHInlineCloneBlksRpo(tail(crpo), cblocks, bnameMap, postBname, callSrc, nth(0n, cl), nth(1n, cl), nth(2n, cl), nth(3n, cl), al_wrap((nextBid + 1n)), __th_4);
  }
}

/**
 * Scans a caller block to inline eligible direct calls (enforcing caps, noinline, unique facts, types, and the 200-inst cap),
 * splicing single-block leaves inline and splitting the block around cloned multi-block DAG callees.
 */
export function xaAirOptHInlineInsts(insts: unknown, i: unknown, n: unknown, callerName: unknown, callerCaps: unknown, candMap: unknown, curBid: unknown, curBname: unknown, curBparams: unknown, curBattrs: unknown, origNb: unknown, usedNames: unknown, curVt: unknown, cnt: unknown, usedBnames: unknown, bCnt: unknown, nextBid: unknown, retSubst: unknown, added: unknown, blksM: unknown, extraBlksM: unknown, acc: unknown, chg: unknown): unknown {
  if ((i >= n)) {
    return [
      xaAirListToVec(reverse(acc)),
      curBid,
      curBname,
      curBparams,
      curBattrs,
      usedNames,
      curVt,
      cnt,
      usedBnames,
      bCnt,
      nextBid,
      retSubst,
      added,
      blksM,
      extraBlksM,
      chg
    ];
  } else {
    const orig = al_vec_ref(insts, i);
    const ins = ((al_len(retSubst) === 0n) ? orig : xaAirOptSubstInst(orig, retSubst));
    const subChg = al_bool((!(al_eq(ins, orig))));
    const op = xaAirInstOp(ins);
    const opstr = (stringp(op) ? op : al_str(op));
    const args = xaAirInstArgs(ins);
    const dsts = xaAirInstDsts(ins);
    const attrs = xaAirInstAttrs(ins);
    const callee = (
      (al_equal(opstr, "call") &&
        pairp(args) &&
        al_eq(xaAirVOpTag(head(args)), sym("imm-sym")) &&
        (!(al_truthy(xaAirVHasAttrP(attrs, "noinline")))) &&
        (!(al_truthy(xaAirVHasAttrP(attrs, "cap")))) &&
        (!(al_truthy(xaAirVHasAttrP(attrs, "caps")))) &&
        (!(al_truthy(xaAirVHasFactP(xaAirInstFacts(ins), "unique")))) &&
        (!(al_truthy(xaAirOptHInlineDstsUniqueP(dsts, curVt)))))
        ? (() => {
          const cn = al_str(xaAirVOpArg1(head(args)));
          if (al_equal(cn, callerName)) {
            return null;
          } else {
            return candMap.get(cn);
          }
        })()
        : null
    );
    if ((callee === null)) {
      return xaAirOptHInlineInsts(insts, al_wrap((i + 1n)), n, callerName, callerCaps, candMap, curBid, curBname, curBparams, curBattrs, origNb, usedNames, curVt, cnt, usedBnames, bCnt, nextBid, retSubst, added, blksM, extraBlksM, cons(ins, acc), (al_truthy(chg) ? chg : subChg));
    } else {
      const calleeCaps = (() => {
        const c = xaAirFnCaps(callee);
        if (numberp(c)) {
          return c;
        } else {
          return 0n;
        }
      })();
      const cargs = tail(args);
      const cblocks = xaAirFnBlocks(callee);
      const cnb = al_len(cblocks);
      const cblk0 = al_vec_ref(cblocks, 0n);
      const cparams = xaAirBlkParams(cblk0);
      const totCni = (
        (cnb === 1n)
          ? al_len(xaAirBlkInsts(cblk0))
          : xaAirOptHInlineCountInstsBlks(cblocks, 0n, cnb, 0n)
      );
      const estMax = al_wrap((totCni + al_wrap((xaListLen(cargs) + al_wrap((xaListLen(dsts) + cnb))))));
      const retsOk = (
        (cnb === 1n)
          ? al_bool((xaListLen(dsts) === xaListLen(xaAirTermArgs(xaAirBlkTerm(cblk0)))))
          : (
            al_bool((xaListLen(dsts) <= 1n)) &&
            al_bool((xaListLen(dsts) === xaListLen(xaAirFnRets(callee))))
          )
      );
      const callerBudget = ((calleeCaps === 0n) ? 360n : 200n);
      const canInline = (
        al_truthy(xaAirCapAllowedP(calleeCaps, callerCaps))
          ? (
            (al_wrap((added + estMax)) <= callerBudget)
              ? (
                al_truthy(xaAirOptHInlineArgsMatchP(cargs, cparams, curVt))
                  ? (al_truthy(retsOk) ? xaAirOptHInlineDstsMatchP(dsts, xaAirFnRets(callee)) : null)
                  : null
              )
              : null
          )
          : null
      );
      if ((canInline === null)) {
        return xaAirOptHInlineInsts(insts, al_wrap((i + 1n)), n, callerName, callerCaps, candMap, curBid, curBname, curBparams, curBattrs, origNb, usedNames, curVt, cnt, usedBnames, bCnt, nextBid, retSubst, added, blksM, extraBlksM, cons(ins, acc), (al_truthy(chg) ? chg : subChg));
      } else if ((cnb === 1n)) {
        const cinsts = xaAirBlkInsts(cblk0);
        const cni = al_len(cinsts);
        const retArgs = xaAirTermArgs(xaAirBlkTerm(cblk0));
        const csrc = xaAirInstSrc(ins);
        const bp = xaAirOptHInlineBindParams(cparams, cargs, csrc, usedNames, curVt, cnt, new Map(), acc, 0n);
        const cl = xaAirOptHInlineCloneInsts(cinsts, 0n, cni, csrc, nth(0n, bp), nth(1n, bp), nth(2n, bp), nth(3n, bp), nth(4n, bp));
        const srets = xaAirOptHInlineSubstOps(retArgs, nth(3n, cl), null);
        const br = xaAirOptHInlineBindRets(dsts, srets, csrc, retSubst, nth(4n, cl), 0n);
        const netAdded = al_wrap((al_wrap((cni + al_wrap((nth(5n, bp) + nth(2n, br))))) - 1n));
        return xaAirOptHInlineInsts(insts, al_wrap((i + 1n)), n, callerName, callerCaps, candMap, curBid, curBname, curBparams, curBattrs, origNb, nth(0n, cl), nth(1n, cl), nth(2n, cl), usedBnames, bCnt, nextBid, nth(0n, br), al_wrap((added + netAdded)), blksM, extraBlksM, nth(1n, br), true);
      } else {
        const csrc = xaAirInstSrc(ins);
        const bp = xaAirOptHInlineBindParams(cparams, cargs, csrc, usedNames, curVt, cnt, new Map(), acc, 0n);
        const u1 = nth(0n, bp);
        const vt1 = nth(1n, bp);
        const cnt1 = nth(2n, bp);
        const inlSub1 = nth(3n, bp);
        const preAcc = nth(4n, bp);
        const bpEmit = nth(5n, bp);
        const abn = xaAirOptHInlineAllocBnames(cblocks, 0n, cnb, usedBnames, bCnt, new Map());
        const ub1 = nth(0n, abn);
        const bc1 = nth(1n, abn);
        const bnameMap = nth(2n, abn);
        const postFr = xaAirOptFreshVar((curBname + "_post"), bc1, ub1);
        const postBn = head(postFr);
        const bc2 = tail(postFr);
        const ub2 = mapPut(ub1, postBn, true);
        const cb0Bn = bnameMap.get(xaAirBlkName(cblk0));
        const preTerm = xaAirMkTerm("jump", [[sym("blk-ref"), cb0Bn, null]], csrc, null);
        const preBlk = xaAirMkBlk(curBid, curBname, curBparams, xaAirListToVec(reverse(preAcc)), preTerm, curBattrs);
        const blksM1 = ((curBid < origNb) ? mapPut(blksM, curBid, preBlk) : blksM);
        const ex1 = ((curBid >= origNb) ? mapPut(extraBlksM, curBid, preBlk) : extraBlksM);
        const crpo = head(xaAirOptBlksRpo(cblocks, xaAirFnBlkidx(callee)));
        const clb = xaAirOptHInlineCloneBlksRpo(crpo, cblocks, bnameMap, postBn, csrc, u1, vt1, cnt1, inlSub1, nextBid, ex1);
        const u2 = nth(0n, clb);
        const vt2 = nth(1n, clb);
        const cnt2 = nth(2n, clb);
        const nextBid1 = nth(4n, clb);
        const ex2 = nth(5n, clb);
        const postBid = nextBid1;
        const nextBid2 = al_wrap((postBid + 1n));
        const postParams = (
          pairp(dsts)
            ? (() => {
              const d0 = head(dsts);
              return [[xaAirVDstName(d0), xaAirVDstType(d0), xaAirInstFacts(ins)]];
            })()
            : null
        );
        const netAdded = al_wrap((totCni + al_wrap((bpEmit + cnb))));
        return xaAirOptHInlineInsts(insts, al_wrap((i + 1n)), n, callerName, callerCaps, candMap, postBid, postBn, postParams, null, origNb, u2, vt2, cnt2, ub2, bc2, nextBid2, retSubst, al_wrap((added + netAdded)), blksM1, ex2, null, true);
      }
    }
  }
}

/** Walks caller blocks in RPO order to inline calls, rewrite terminators with ret-subst, and collect split blocks. */
export function xaAirOptHInlineRpoLoop(rpo: unknown, blocks: unknown, origNb: unknown, callerName: unknown, callerCaps: unknown, candMap: unknown, usedNames: unknown, curVt: unknown, cnt: unknown, usedBnames: unknown, bCnt: unknown, nextBid: unknown, retSubst: unknown, added: unknown, blksM: unknown, extraBlksM: unknown): unknown {
  if ((rpo === null)) {
    return [retSubst, blksM, extraBlksM, nextBid];
  } else {
    const b = head(rpo);
    const blk = al_vec_ref(blocks, b);
    const insts = xaAirBlkInsts(blk);
    const ir = xaAirOptHInlineInsts(insts, 0n, al_len(insts), callerName, callerCaps, candMap, b, xaAirBlkName(blk), xaAirBlkParams(blk), xaAirBlkAttrs(blk), origNb, usedNames, curVt, cnt, usedBnames, bCnt, nextBid, retSubst, added, blksM, extraBlksM, null, null);
    const ninsts = nth(0n, ir);
    const finBid = nth(1n, ir);
    const finBn = nth(2n, ir);
    const finBp = nth(3n, ir);
    const finBa = nth(4n, ir);
    const u1 = nth(5n, ir);
    const vt1 = nth(6n, ir);
    const cnt1 = nth(7n, ir);
    const ub1 = nth(8n, ir);
    const bc1 = nth(9n, ir);
    const nbid1 = nth(10n, ir);
    const rsub1 = nth(11n, ir);
    const add1 = nth(12n, ir);
    const blksM1 = nth(13n, ir);
    const ex1 = nth(14n, ir);
    const ichg = nth(15n, ir);
    const term0 = xaAirBlkTerm(blk);
    const nterm = xaAirOptSubstTerm(term0, rsub1);
    const bchg = (al_truthy(ichg) ? ichg : al_bool((!(al_eq(nterm, term0)))));
    const finBlk = (
      (al_truthy(bchg) || (finBid >= origNb))
        ? xaAirMkBlk(finBid, finBn, finBp, ninsts, nterm, finBa)
        : null
    );
    const nblksM = (((finBid < origNb) && (!(finBlk === null))) ? mapPut(blksM1, finBid, finBlk) : blksM1);
    const nex = ((finBid >= origNb) ? mapPut(ex1, finBid, finBlk) : ex1);
    return xaAirOptHInlineRpoLoop(tail(rpo), blocks, origNb, callerName, callerCaps, candMap, u1, vt1, cnt1, ub1, bc1, nbid1, rsub1, add1, nblksM, nex);
  }
}

/** Converts a block vector into a reversed list for O(N) appending of newly cloned inline blocks. */
export function xaAirOptVecToRevList(v: unknown, i: unknown, n: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return acc;
  } else {
    return xaAirOptVecToRevList(v, al_wrap((i + 1n)), n, cons(al_vec_ref(v, i), acc));
  }
}

/** Appends newly cloned callee and continuation blocks in ID order onto the caller's block vector. */
export function xaAirOptHInlineAppendExtra(b: unknown, endB: unknown, extraBlksM: unknown, acc: unknown): unknown {
  if ((b >= endB)) {
    return xaAirListToVec(reverse(acc));
  } else {
    return xaAirOptHInlineAppendExtra(al_wrap((b + 1n)), endB, extraBlksM, cons(extraBlksM.get(b), acc));
  }
}

/** Runs bounded leaf and small-DAG AIR-H inlining on one caller function and rebuilds metadata if modified. */
export function xaAirOptHInlineFn(fn: unknown, candMap: unknown): unknown {
  const blocks = xaAirFnBlocks(fn);
  const nb = al_len(blocks);
  if ((nb <= 0n)) {
    return fn;
  } else {
    const valtbl = (() => {
      const v = xaAirFnValtbl(fn);
      if (mapp(v)) {
        return v;
      } else {
        return new Map();
      }
    })();
    const usedNames = valtbl;
    const usedBnames = xaAirOptHInlineSeedBnames(blocks, 0n, nb, new Map());
    const callerCaps = (() => {
      const c = xaAirFnCaps(fn);
      if (numberp(c)) {
        return c;
      } else {
        return 0n;
      }
    })();
    const rpo = ((nb === 1n) ? [0n] : head(xaAirOptBlksRpo(blocks, xaAirFnBlkidx(fn))));
    const rr = xaAirOptHInlineRpoLoop(rpo, blocks, nb, xaAirFnName(fn), callerCaps, candMap, usedNames, valtbl, 0n, usedBnames, 0n, nb, new Map(), 0n, new Map(), new Map());
    const retSubst = nth(0n, rr);
    const blksM = nth(1n, rr);
    const extraBlksM = nth(2n, rr);
    const endBid = nth(3n, rr);
    if (((al_len(blksM) === 0n) && (al_len(extraBlksM) === 0n) && (al_len(retSubst) === 0n))) {
      return fn;
    } else {
      const blks0 = ((al_len(blksM) === 0n) ? blocks : xaAirOptHMergeBlks(blocks, 0n, nb, blksM, null));
      const blks1 = (
        (al_len(extraBlksM) === 0n)
          ? blks0
          : xaAirOptHInlineAppendExtra(nb, endBid, extraBlksM, xaAirOptVecToRevList(blks0, 0n, al_len(blks0), null))
      );
      const blks2 = (
        (al_len(retSubst) === 0n)
          ? blks1
          : xaAirOptApplySubstBlks(blks1, 0n, al_len(blks1), retSubst, null)
      );
      return xaAirOptRebuildFn(fn, blks2);
    }
  }
}

/** Applies AIR-H inlining to every function in a module's function list, preserving list identity when unchanged. */
export function xaAirOptHInlineFnsLoop(fns: unknown, orig: unknown, candMap: unknown, acc: unknown, chg: unknown): unknown {
  if ((fns === null)) {
    if (al_truthy(chg)) {
      return reverse(acc);
    } else {
      return orig;
    }
  } else {
    const fn = head(fns);
    const nfn = xaAirOptHInlineFn(fn, candMap);
    return xaAirOptHInlineFnsLoop(tail(fns), orig, candMap, cons(nfn, acc), (al_truthy(chg) ? chg : al_bool((!(al_eq(nfn, fn))))));
  }
}

/**
 * True when `callee` is a pure, single-return, non-forbidden acyclic callee whose tailcall we may devirtualize into
 * a plain `call` + `ret` sequence (so the existing inliner can splice it into the caller's block). Multi-block pure
 * DAG callees are allowed since `cand-map` already validates acyclicity, zero calls/tailcalls, and `<= 320` insts
 * (within the 360-inst pure caller budget). Callsite additionally requires `(null attrs)` to preserve `ret-guard`.
 */
export function xaAirOptHTcDevirtOkP(callee: unknown): unknown {
  return (
    al_bool((!(callee === null))) &&
    (
      al_bool((!al_truthy(xaAirOptHInlineFnForbiddenAttrP(callee)))) &&
      (al_equal(xaAirFnCaps(callee), 0n) && al_bool((xaListLen(xaAirFnRets(callee)) === 1n)))
    )
  );
}

/**
 * Rewrite one caller block whose terminator is `(tailcall (sym <leaf>) args...)` to the same block with a
 * trailing `(= tcd_N val (call (sym <leaf>) args...))` instruction and a `(ret (var tcd_N))` terminator.
 * Returns `(blk used-names cnt)`; unchanged when no eligible tailcall.
 */
export function xaAirOptHTcDevirtBlk(blk: unknown, callerName: unknown, callerRets: unknown, candMap: unknown, usedNames: unknown, cnt: unknown): unknown {
  const term = xaAirBlkTerm(blk);
  if ((term === null)) {
    return [blk, usedNames, cnt];
  } else {
    const opstr = al_str(xaAirTermOp(term));
    const isTc = (al_equal(opstr, "tailcall") || al_equal(opstr, "tailcall.u"));
    const targs = (al_truthy(isTc) ? xaAirTermArgs(term) : null);
    const first = (pairp(targs) ? head(targs) : null);
    const cnm = (
      (al_truthy(isTc) && (!(first === null)) && al_eq(xaAirVOpTag(first), sym("imm-sym")))
        ? al_str(xaAirVOpArg1(first))
        : null
    );
    const callee = (((cnm === null) || al_equal(cnm, callerName)) ? null : candMap.get(cnm));
    const ok = (
      (!(callee === null))
        ? (
          (xaAirTermAttrs(term) === null)
            ? (
              al_truthy(xaAirOptHTcDevirtOkP(callee))
                ? (al_equal(xaListLen(callerRets), 1n) && al_equal(head(callerRets), head(xaAirFnRets(callee))))
                : null
            )
            : null
        )
        : null
    );
    if ((!al_truthy(ok))) {
      return [blk, usedNames, cnt];
    } else {
      const dty = head(callerRets);
      const tsrc = xaAirTermSrc(term);
      const fr = xaAirOptFreshVar("tcd_", cnt, usedNames);
      const dname = head(fr);
      const ncnt = tail(fr);
      const nused = mapPut(usedNames, dname, true);
      const dst = [dname, dty, null];
      const callIns = xaAirMkInst([dst], "call", targs, null, tsrc, null);
      const oldInsts = xaAirBlkInsts(blk);
      const ni = al_len(oldInsts);
      const newInsts = xaAirListToVec(reverse(cons(callIns, xaAirOptVecToRevList(oldInsts, 0n, ni, null))));
      const newTerm = xaAirMkTerm("ret", [[sym("var"), dname]], tsrc, null);
      const newBlk = xaAirMkBlk(
        xaAirBlkId(blk),
        xaAirBlkName(blk),
        xaAirBlkParams(blk),
        newInsts,
        newTerm,
        xaAirBlkAttrs(blk)
      );
      return [newBlk, nused, ncnt];
    }
  }
}

/** Walk every block of `fn` running `xa-air-opt-h-tc-devirt-blk`; if any changed, rebuild the function. */
export function xaAirOptHTcDevirtFnLoop(blocks: unknown, i: unknown, n: unknown, callerName: unknown, callerRets: unknown, candMap: unknown, usedNames: unknown, cnt: unknown, acc: unknown, chg: unknown): unknown {
  if ((i >= n)) {
    return [xaAirListToVec(reverse(acc)), chg];
  } else {
    const blk = al_vec_ref(blocks, i);
    const dr = xaAirOptHTcDevirtBlk(blk, callerName, callerRets, candMap, usedNames, cnt);
    const nb = nth(0n, dr);
    const nused = nth(1n, dr);
    const ncnt = nth(2n, dr);
    return xaAirOptHTcDevirtFnLoop(blocks, al_wrap((i + 1n)), n, callerName, callerRets, candMap, nused, ncnt, cons(nb, acc), (al_truthy(chg) ? chg : al_bool((!(al_eq(nb, blk))))));
  }
}

/** Apply the tailcall-to-call+ret devirtualization across one caller's blocks and rebuild metadata if changed. */
export function xaAirOptHTcDevirtFn(fn: unknown, candMap: unknown): unknown {
  const blocks = xaAirFnBlocks(fn);
  const nb = al_len(blocks);
  const used = (() => {
    const v = xaAirFnValtbl(fn);
    if (mapp(v)) {
      return v;
    } else {
      return new Map();
    }
  })();
  const dr = xaAirOptHTcDevirtFnLoop(blocks, 0n, nb, xaAirFnName(fn), xaAirFnRets(fn), candMap, used, 0n, null, null);
  if ((nth(1n, dr) === null)) {
    return fn;
  } else {
    return xaAirOptRebuildFn(fn, nth(0n, dr));
  }
}

/** Devirt every function in the module list before the main inliner runs, preserving list identity when unchanged. */
export function xaAirOptHTcDevirtFnsLoop(fns: unknown, orig: unknown, candMap: unknown, acc: unknown, chg: unknown): unknown {
  if ((fns === null)) {
    if (al_truthy(chg)) {
      return reverse(acc);
    } else {
      return orig;
    }
  } else {
    const fn = head(fns);
    const nfn = xaAirOptHTcDevirtFn(fn, candMap);
    return xaAirOptHTcDevirtFnsLoop(tail(fns), orig, candMap, cons(nfn, acc), (al_truthy(chg) ? chg : al_bool((!(al_eq(nfn, fn))))));
  }
}

/**
 * Inline bounded calls among functions sharing the same data namespace, including a fused worker slice. Runs the
 * tailcall-to-call+ret devirtualization pre-pass first so tailcalls into pure leaf / multi-block pure DAG callees
 * become direct calls the inliner can splice. Rebuilds `cand-map` and runs a bounded second pass only when pass 1
 * actually changed a function so 2-hop pure DAG chains (A -> B -> C) collapse cleanly without wasting compile time.
 */
export function xaAirOptHInlineLocalFns(funcs: unknown, dataKinds: unknown): unknown {
  const candMap = xaAirOptHInlineBuildCands(funcs, dataKinds, new Map());
  if ((al_len(candMap) === 0n)) {
    return funcs;
  } else {
    const devirtFns = xaAirOptHTcDevirtFnsLoop(funcs, funcs, candMap, null, null);
    const candMap2 = (al_eq(devirtFns, funcs) ? candMap : xaAirOptHInlineBuildCands(devirtFns, dataKinds, new Map()));
    const pass1 = xaAirOptHInlineFnsLoop(devirtFns, devirtFns, candMap2, null, null);
    if (al_eq(pass1, devirtFns)) {
      return pass1;
    } else {
      const candP1 = xaAirOptHInlineBuildCands(pass1, dataKinds, new Map());
      const devirt2 = ((al_len(candP1) === 0n) ? pass1 : xaAirOptHTcDevirtFnsLoop(pass1, pass1, candP1, null, null));
      const candMap3 = (al_eq(devirt2, pass1) ? candP1 : xaAirOptHInlineBuildCands(devirt2, dataKinds, new Map()));
      if ((al_len(candMap3) === 0n)) {
        return devirt2;
      } else {
        return xaAirOptHInlineFnsLoop(devirt2, devirt2, candMap3, null, null);
      }
    }
  }
}

/** Resolve a statically made closure through the caller's SSA table, without following phi or mutable loads. */
export function xaAirOptHKnownCloOrigin(opnd: unknown, caller: unknown): unknown {
  if ((!(al_eq(xaAirVOpTag(opnd), sym("var"))))) {
    return null;
  } else {
    const ve = xaAirFnValtbl(caller).get(xaAirVOpArg1(opnd));
    if (((ve === null) || (!(al_equal(nth(5n, ve), "h.clo.new"))))) {
      return null;
    } else {
      return al_vec_ref(xaAirBlkInsts(al_vec_ref(xaAirFnBlocks(caller), nth(3n, ve))), nth(4n, ve));
    }
  }
}

/** Recognize the fixed-arity, capture-free, scalar closure ABI that is interchangeable with a direct call. */
export function xaAirOptHKnownCloCall(args: unknown, caller: unknown, targets: unknown): unknown {
  const origin = xaAirOptHKnownCloOrigin(head(args), caller);
  const ca = ((origin === null) ? null : xaAirInstArgs(origin));
  if (((ca === null) || pairp(tail(ca)))) {
    return null;
  } else {
    const callee = targets.get(xaAirVCalleeName(ca));
    if (((!(callee === null)) &&
      al_truthy(xaAirOptHInlineArgsMatchP(tail(args), xaAirFnParams(callee), xaAirFnValtbl(caller))))) {
      return cons(head(ca), tail(args));
    } else {
      return null;
    }
  }
}

/** Keep only semantic-free dynamic call attributes; never bypass an explicit noinline or effect override. */
export function xaAirOptHKnownCloAttrsP(attrs: unknown): unknown {
  return (
    al_bool((attrs === null)) ||
    (
      al_bool((tail(attrs) === null)) &&
      (
        pairp(head(attrs)) &&
        (al_equal(head(head(attrs)), "pure") || al_equal(head(attrs), ["cap", "dyn"]))
      )
    )
  );
}

/** Scan only instructions which might call a closure, avoiding operand/destination loads on other ops. */
export function xaAirOptHKnownCloInst(ins: unknown, caller: unknown, targets: unknown): unknown {
  const op = xaAirInstOp(ins);
  if ((al_equal(op, "call.clo") ||
    (al_equal(op, "call.rt") && al_equal(xaAirVCalleeName(xaAirInstArgs(ins)), "rt_b_funcall")))) {
    const args = xaAirInstArgs(ins);
    const dsts = xaAirInstDsts(ins);
    const cargs = (al_equal(op, "call.clo") ? args : tail(args));
    if ((pairp(cargs) &&
      pairp(dsts) &&
      (tail(dsts) === null) &&
      al_equal(xaAirVDstType(head(dsts)), "val") &&
      al_truthy(xaAirOptHKnownCloAttrsP(xaAirInstAttrs(ins))))) {
      const direct = xaAirOptHKnownCloCall(cargs, caller, targets);
      if ((direct === null)) {
        return ins;
      } else {
        return xaAirMkInst(dsts, "call", direct, xaAirInstFacts(ins), xaAirInstSrc(ins), null);
      }
    } else {
      return ins;
    }
  } else {
    return ins;
  }
}

/** A scalar closure target already clears the MV marker. Keep actual type guards and their error order. */
export function xaAirOptHKnownCloTerm(term: unknown, caller: unknown, targets: unknown): unknown {
  if (((!(term === null)) && al_equal(xaAirTermOp(term), "tailcall.clo"))) {
    const attrs = xaAirTermAttrs(term);
    const guard = xaAirVGetAttr(attrs, "ret-guard");
    const rest = ((pairp(head(attrs)) && al_equal(head(head(attrs)), "ret-guard")) ? tail(attrs) : attrs);
    const direct = (
      al_truthy(xaAirOptHKnownCloAttrsP(rest))
        ? xaAirOptHKnownCloCall(xaAirTermArgs(term), caller, targets)
        : null
    );
    if ((direct === null)) {
      return term;
    } else {
      return xaAirMkTerm(
        "tailcall",
        direct,
        xaAirTermSrc(term),
        (((guard === null) || al_equal(tail(guard), "any")) ? null : [["ret-guard", tail(guard)]])
      );
    }
  } else {
    return term;
  }
}

/** Rewrite known closure dispatches in one block; preserve the original vector on no change. */
export function xaAirOptHKnownCloInsts(insts: unknown, i: unknown, n: unknown, caller: unknown, targets: unknown, acc: unknown, changed: unknown): unknown {
  if ((i >= n)) {
    if (al_truthy(changed)) {
      return xaAirListToVec(reverse(acc));
    } else {
      return insts;
    }
  } else {
    const ins = al_vec_ref(insts, i);
    const next = xaAirOptHKnownCloInst(ins, caller, targets);
    return xaAirOptHKnownCloInsts(insts, al_wrap((i + 1n)), n, caller, targets, cons(next, acc), (al_truthy(changed) ? changed : al_bool((!(al_eq(ins, next))))));
  }
}

/** Find a local scalar tail target whose ABI already clears the multiple-value marker. */
export function xaAirOptHScalarTailTarget(term: unknown, targets: unknown): unknown {
  const op = xaAirTermOp(term);
  if ((al_equal(op, "tailcall") || al_equal(op, "tailcall.u"))) {
    return targets.get(xaAirVCalleeName(xaAirTermArgs(term)));
  } else {
    return null;
  }
}

/** Drop only the truncation-only guard on a fixed scalar target; preserve all real type guards. */
export function xaAirOptHScalarTailTerm(term: unknown, targets: unknown): unknown {
  if (((!(term === null)) &&
    al_equal(xaAirTermAttrs(term), [["ret-guard", "any"]]) &&
    al_truthy(xaAirOptHScalarTailTarget(term, targets)))) {
    return xaAirMkTerm(xaAirTermOp(term), xaAirTermArgs(term), xaAirTermSrc(term), null);
  } else {
    return term;
  }
}

/** Collect only changed blocks so a function with no specialized calls needs no metadata rebuild. */
export function xaAirOptHKnownCloBlks(blocks: unknown, b: unknown, nb: unknown, caller: unknown, targets: unknown, changes: unknown): unknown {
  if ((b >= nb)) {
    return changes;
  } else {
    const blk = al_vec_ref(blocks, b);
    const insts = xaAirBlkInsts(blk);
    const term = xaAirBlkTerm(blk);
    const i1 = xaAirOptHKnownCloInsts(insts, 0n, al_len(insts), caller, targets, null, null);
    const t1 = xaAirOptHScalarTailTerm(xaAirOptHKnownCloTerm(term, caller, targets), targets);
    return xaAirOptHKnownCloBlks(blocks, al_wrap((b + 1n)), nb, caller, targets, (
      (al_eq(insts, i1) && al_eq(term, t1))
        ? changes
        : mapPut(changes, b, xaAirMkBlk(b, xaAirBlkName(blk), xaAirBlkParams(blk), i1, t1, xaAirBlkAttrs(blk)))
    ));
  }
}

/** Drop an unused known static closure. M4b materializes it as an address, not a heap allocation. */
export function xaAirOptHKnownCloDeadP(ins: unknown, uses: unknown, targets: unknown): unknown {
  return (
    al_equal(xaAirInstOp(ins), "h.clo.new")
      ? (
        (tail(xaAirInstArgs(ins)) === null)
          ? (
            targets.has(xaAirVCalleeName(xaAirInstArgs(ins)))
              ? xaAirOptAllDstsUnusedP(xaAirInstDsts(ins), uses)
              : null
          )
          : null
      )
      : null
  );
}

/** Keep every live closure and all potentially allocating captured closures in the rebuilt block. */
export function xaAirOptHKnownCloLiveInsts(insts: unknown, i: unknown, n: unknown, uses: unknown, targets: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return xaAirListToVec(reverse(acc));
  } else {
    const ins = al_vec_ref(insts, i);
    return xaAirOptHKnownCloLiveInsts(insts, al_wrap((i + 1n)), n, uses, targets, (al_truthy(xaAirOptHKnownCloDeadP(ins, uses, targets)) ? acc : cons(ins, acc)));
  }
}

/** Remove now-unused static closure materializations only after counting uses across the whole rewritten CFG. */
export function xaAirOptHKnownCloLiveBlks(blocks: unknown, b: unknown, nb: unknown, uses: unknown, targets: unknown, acc: unknown): unknown {
  if ((b >= nb)) {
    return xaAirListToVec(reverse(acc));
  } else {
    const blk = al_vec_ref(blocks, b);
    const insts = xaAirBlkInsts(blk);
    const next = xaAirOptHKnownCloLiveInsts(insts, 0n, al_len(insts), uses, targets, null);
    return xaAirOptHKnownCloLiveBlks(blocks, al_wrap((b + 1n)), nb, uses, targets, cons(
      xaAirMkBlk(b, xaAirBlkName(blk), xaAirBlkParams(blk), next, xaAirBlkTerm(blk), xaAirBlkAttrs(blk)),
      acc
    ));
  }
}

/** Keep the original function when dispatch cannot be made direct. */
export function xaAirOptHKnownCloFn(fn: unknown, targets: unknown): unknown {
  const blocks = xaAirFnBlocks(fn);
  const nb = al_len(blocks);
  const changes = xaAirOptHKnownCloBlks(blocks, 0n, nb, fn, targets, new Map());
  if ((al_len(changes) === 0n)) {
    return fn;
  } else {
    const rewritten = xaAirOptHMergeBlks(blocks, 0n, nb, changes, null);
    const uses = xaAirOptCountUsesBlks(rewritten, 0n, nb, new Map());
    return xaAirOptRebuildFn(fn, xaAirOptHKnownCloLiveBlks(rewritten, 0n, nb, uses, targets, null));
  }
}

/** Index closure targets as well as non-variadic scalar direct callees in the current namespace. */
export function xaAirOptHKnownCloTargets(funcs: unknown, targets: unknown): unknown {
  if ((funcs === null)) {
    return targets;
  } else {
    const fn = head(funcs);
    const rets = xaAirFnRets(fn);
    return xaAirOptHKnownCloTargets(tail(funcs), (
      (al_equal(rets, ["val"]) &&
        al_equal(xaAirFnCaps(fn), 0n) &&
        (!al_truthy(xaAirOptHInlineFnForbiddenAttrP(fn))))
        ? mapPut(targets, xaAirFnName(fn), fn)
        : targets
    ));
  }
}

/** Apply static dispatch before inlining so newly direct calls can also be spliced. */
export function xaAirOptHKnownCloFns(funcs: unknown, targets: unknown, acc: unknown): unknown {
  if ((funcs === null)) {
    return reverse(acc);
  } else {
    return xaAirOptHKnownCloFns(tail(funcs), targets, cons(xaAirOptHKnownCloFn(head(funcs), targets), acc));
  }
}

/** Specialize static closures among local AIR-H definitions. */
export function xaAirOptHKnownCloLocal(funcs: unknown): unknown {
  const targets = xaAirOptHKnownCloTargets(funcs, new Map());
  if ((al_len(targets) === 0n)) {
    return funcs;
  } else {
    return xaAirOptHKnownCloFns(funcs, targets, null);
  }
}

/** Specialize known scalar calls before the existing sequential AIR-H inliner. */
export function xaAirOptHInlineM4bFns(funcs: unknown, dataKinds: unknown): unknown {
  return xaAirOptHInlineLocalFns(xaAirOptHKnownCloLocal(funcs), dataKinds);
}

/** Module-level AIR-H inlining pass, sharing immutable data with every function. */
export function xaAirOptHInlineMod(hmod: unknown): unknown {
  if ((!(pairp(hmod) && al_eq(head(hmod), sym("air-mod"))))) {
    return hmod;
  } else {
    const funcs = xaAirModFuncs(hmod);
    const dataKinds = xaAirOptHInlineBuildDataKinds(xaAirModData(hmod), new Map());
    const nfuns = xaAirOptHInlineLocalFns(funcs, dataKinds);
    if (al_eq(nfuns, funcs)) {
      return hmod;
    } else {
      return xaAirMkMod(xaAirModName(hmod), xaAirModData(hmod), nfuns, xaAirModAttrs(hmod));
    }
  }
}

/**
 * Public AIR-H Entry Points
 * Maps each non-entry empty passthrough block's name to its jump target, the index that drives
 * passthrough-only threading of empty join wrappers (such as `els_1 -> jump ifj_3`).
 */
export function xaAirOptHBuildPtMap(blocks: unknown, b: unknown, nb: unknown, ptM: unknown): unknown {
  if ((b >= nb)) {
    return ptM;
  } else {
    const blk = al_vec_ref(blocks, b);
    const pt = ((b === 0n) ? null : xaAirOptLPassthruTarget(blk));
    return xaAirOptHBuildPtMap(blocks, al_wrap((b + 1n)), nb, ((pt === null) ? ptM : mapPut(ptM, xaAirBlkName(blk), pt)));
  }
}

/**
 * Eliminates trivial empty passthrough blocks in AIR-H before fact narrowing and GVN, so empty join
 * wrappers do not destroy branch facts or GVN availability across short-circuit `(and ...)` / `(or ...)` paths.
 */
export function xaAirOptHPassthruCore(blocks: unknown): unknown {
  const nb = al_len(blocks);
  const ptM = xaAirOptHBuildPtMap(blocks, 0n, nb, new Map());
  if ((al_len(ptM) === 0n)) {
    return cons(blocks, null);
  } else {
    return xaAirOptLThreadBlksOpt(blocks, 0n, nb, ptM, new Map(), true, null, null);
  }
}

/** Registers newly appended PRE edge-split blocks into `blkidx` without scanning unchanged blocks. */
export function xaAirOptHPreBlkidx(blocks: unknown, i: unknown, nb: unknown, blkidx: unknown): unknown {
  if ((i >= nb)) {
    return blkidx;
  } else {
    return xaAirOptHPreBlkidx(blocks, al_wrap((i + 1n)), nb, mapPut(blkidx, xaAirBlkName(al_vec_ref(blocks, i)), i));
  }
}

/**
 * Runs the full AIR-H optimization pipeline on a single function (passthrough cleanup, fact narrowing,
 * GVN + jump threading, read-only PRE on threaded joins, constant folding, pruning, DCE, and iterative
 * refolding over any CFG whose joins lost predecessors until no further branch folds).
 */
export function xaAirOptHFnWithLiterals(fn: unknown, literals: unknown): unknown {
  const blocks0 = xaAirFnBlocks(fn);
  const blkidx0 = xaAirFnBlkidx(fn);
  const valtbl0 = xaAirFnValtbl(fn);
  const pt = xaAirOptHPassthruCore(blocks0);
  const fr = xaAirOptHFactsWithRpo(head(pt), blkidx0);
  const rr0 = nth(2n, fr);
  const nbh = al_len(nth(0n, fr));
  const hasHnd = ((nbh <= 1n) ? null : xaAirOptHasHandlerP(nth(0n, fr), 0n, nbh));
  const gv = xaAirOptGvnJt(nth(0n, fr), blkidx0, rr0, true, valtbl0, hasHnd, true);
  const pre = (
    al_truthy(nth(2n, gv))
      ? xaAirOptHPreAfterJt(nth(0n, gv), blkidx0, valtbl0, hasHnd)
      : cons(nth(0n, gv), null)
  );
  const preChg = tail(pre);
  const preBlks = head(pre);
  const blkidx1 = (
    (al_truthy(preChg) && (al_len(preBlks) > nbh))
      ? xaAirOptHPreBlkidx(preBlks, nbh, al_len(preBlks), blkidx0)
      : blkidx0
  );
  const gvRr = (al_truthy(preChg) ? null : nth(3n, gv));
  const cr = xaAirOptHCfoldWithRpo(preBlks, blkidx1, ((gvRr === null) ? null : head(gvRr)), literals);
  const pr = xaAirOptPruneUnreachableWithRpo(head(cr), blkidx1, ((al_truthy(preChg) || al_truthy(tail(cr))) ? null : gvRr));
  const hasHcase = (
    (!al_truthy(hasHnd))
      ? (
        (al_len(nth(0n, pr)) > 1n)
          ? (
            (!(al_eq(nth(3n, pr), ((gvRr === null) ? null : head(gvRr)))))
              ? xaAirOptRpoHasHcaseP(nth(3n, pr), nth(0n, pr))
              : null
          )
          : null
      )
      : null
  );
  const dr = xaAirOptDceAfterPrune(pr, (al_truthy(hasHnd) ? hasHnd : hasHcase));
  const rf = (
    (al_truthy(tail(pt)) ||
      al_truthy(nth(2n, gv)) ||
      al_truthy(preChg) ||
      al_truthy(tail(cr)) ||
      al_truthy(nth(2n, pr)))
      ? xaAirOptHRefoldLoop(head(dr), nth(1n, pr), al_wrap((al_len(head(dr)) + 2n)), null, literals)
      : null
  );
  if ((pairp(rf) && al_truthy(nth(1n, rf)))) {
    return xaAirOptRebuildFnBi(fn, nth(0n, rf), nth(2n, rf));
  } else if ((al_truthy(tail(pt)) ||
    al_truthy(nth(1n, fr)) ||
    al_truthy(nth(1n, gv)) ||
    al_truthy(preChg) ||
    al_truthy(tail(cr)) ||
    al_truthy(nth(2n, pr)) ||
    al_truthy(tail(dr)))) {
    return xaAirOptRebuildFnBi(fn, head(dr), nth(1n, pr));
  } else {
    return fn;
  }
}

/** Optimizes an isolated function without information about the enclosing module's data declarations. */
export function xaAirOptHFn(fn: unknown): unknown {
  return xaAirOptHFnWithLiterals(fn, null);
}

/**
 * Further AIR-H fact rounds over a CFG that the first round threaded, folded or pruned: a join that lost predecessors
 * gives its parameters the facts of the remaining edge arguments, so type tests that only now became decidable fold,
 * and cfold, pruning and DCE drop their dead tag-dispatch blocks (whose header or field loads on a now statically known
 * kind the AIR verifier rejects). Returns (blocks . changed).
 */
export function xaAirOptHRefold(blocks: unknown, blkidx: unknown): unknown {
  const r = xaAirOptHRefoldLoop(blocks, blkidx, al_wrap((al_len(blocks) + 2n)), null, null);
  return cons(nth(0n, r), nth(1n, r));
}

/**
 * One refold round (facts, cfold, pruning, DCE), repeated while its cfold turns a `br` into a `jump` (pruning only
 * follows such a fold): a join that fold strips of a predecessor gets its new facts from the next round's fact pass.
 * Each repeat removes a `br`, so the rounds stay below the block count `fuel` starts from and reach the fixed point.
 * Returns (blocks changed blkidx), `chg` saying an earlier round changed them and `blkidx` indexing the result.
 */
export function xaAirOptHRefoldLoop(blocks: unknown, blkidx: unknown, fuel: bigint, chg: unknown, literals: unknown): unknown {
  const fr = xaAirOptHFactsWithRpo(blocks, blkidx);
  const rr = nth(2n, fr);
  if ((nth(1n, fr) === null)) {
    return [blocks, chg, blkidx];
  } else {
    const fb = nth(0n, fr);
    const cr = xaAirOptHCfoldWithRpo(fb, blkidx, ((rr === null) ? null : head(rr)), literals);
    const pr = xaAirOptPruneUnreachableWithRpo(head(cr), blkidx, (al_truthy(tail(cr)) ? null : rr));
    const dr = xaAirOptDceWithRpo(nth(0n, pr), nth(1n, pr), nth(3n, pr));
    if (((fuel > 0n) &&
      (al_truthy(nth(2n, pr)) ||
        (al_truthy(tail(cr)) && al_truthy(xaAirOptHTermFoldedP(fb, head(cr), 0n, al_len(fb))))))) {
      return xaAirOptHRefoldLoop(head(dr), nth(1n, pr), al_wrap((fuel - 1n)), true, literals);
    } else {
      return [head(dr), true, nth(1n, pr)];
    }
  }
}

/**
 * Tests whether AIR-H constant folding turned a terminator of blocks `b`..`nb`-1 into a jump: cfold keeps every
 * terminator it does not fold `eq` to the one it read, so an identity change marks a removed CFG edge.
 */
export function xaAirOptHTermFoldedP(old: unknown, new_: unknown, b: bigint, nb: bigint): unknown {
  if ((b >= nb)) {
    return null;
  } else if ((!(al_eq(xaAirBlkTerm(al_vec_ref(old, b)), xaAirBlkTerm(al_vec_ref(new_, b)))))) {
    return true;
  } else {
    return xaAirOptHTermFoldedP(old, new_, al_wrap((b + 1n)), nb);
  }
}

/** Applies the per-function AIR-H optimization pipeline across a module's function list. */
export function xaAirOptHFnsLoop(fns: unknown, literals: unknown, acc: unknown): unknown {
  if ((fns === null)) {
    return reverse(acc);
  } else {
    return xaAirOptHFnsLoop(tail(fns), literals, cons(xaAirOptHFnWithLiterals(head(fns), literals), acc));
  }
}

/**
 * Runs the AIR-H module optimization pipeline: optional inlining, per-function passes, a second inline+cfold
 * round so freshly-folded constants (such as devirted tailcalls now returning a `h.const (data vec_N)` leaf
 * through a 1-block pure ADT constructor) can further propagate, and an effect fixpoint.
 */
export function xaAirOptHModOpts(hmod: unknown, noInlineP: unknown): unknown {
  if ((!(pairp(hmod) && al_eq(head(hmod), sym("air-mod"))))) {
    return xaAirErr("xa-air-opt-h-mod: expected air-mod record");
  } else {
    const kinds = xaAirOptHInlineBuildDataKinds(xaAirModData(hmod), new Map());
    const literals = kinds.get(sym("literal-vecs"));
    const hmod1 = (al_truthy(noInlineP) ? hmod : xaAirOptHInlineMod(hmod));
    const fns1 = xaAirOptHFnsLoop(xaAirModFuncs(hmod1), literals, null);
    const hmod2 = (
      al_truthy(noInlineP)
        ? hmod1
        : xaAirOptHInlineMod(xaAirMkMod(xaAirModName(hmod1), xaAirModData(hmod1), fns1, xaAirModAttrs(hmod1)))
    );
    const fns2 = (al_truthy(noInlineP) ? fns1 : xaAirOptHFnsLoop(xaAirModFuncs(hmod2), literals, null));
    const privP = xaAirVHasAttrP(xaAirModAttrs(hmod2), "privileged");
    const fns = xaAirLFixEffectsOpts(fns2, privP);
    return xaAirOk(xaAirMkMod(xaAirModName(hmod2), xaAirModData(hmod2), fns, xaAirModAttrs(hmod2)));
  }
}

/** Public AIR-H module optimizer entry point with bounded inlining enabled. */
export function xaAirOptHMod(hmod: unknown): unknown {
  return xaAirOptHModOpts(hmod, null);
}

/**
 * Tag-0 & constant-i64 helpers
 * Checks whether an i64 operand is provably a multiple of 8 (low 3 tag bits == 0) for tag0/mask optimizations.
 */
export function xaAirOptLOpTag0P(opnd: unknown, tag0M: unknown): unknown {
  if ((!pairp(opnd))) {
    return null;
  } else {
    const tag = head(opnd);
    if (al_eq(tag, sym("imm-i"))) {
      return al_bool((al_mod(nth(1n, opnd), 8n) === 0n));
    } else if (al_eq(tag, sym("var"))) {
      return al_bool(tag0M.has(nth(1n, opnd)));
    } else {
      return null;
    }
  }
}

/** Tail-recursive helper searching for an unsigned 64-bit power-of-two exponent in 1..63, or -1. */
export function xaAirOptU64Pow2ExpLoop(n: unknown, p: unknown, k: unknown): unknown {
  if ((k > 63n)) {
    return -1n;
  } else if ((n === p)) {
    return k;
  } else if ((n < p)) {
    return -1n;
  } else {
    return xaAirOptU64Pow2ExpLoop(n, (p * 2n), al_wrap((k + 1n)));
  }
}

/** Returns the base-2 exponent for powers of two in 2..2^63, or -1; used by constant div/rem strength reduction. */
export function xaAirOptU64Pow2Exp(n: unknown): unknown {
  if (((!numberp(n)) || f64p(n) || (n < 2n))) {
    return -1n;
  } else {
    return xaAirOptU64Pow2ExpLoop(n, 2n, 1n);
  }
}

/** Computes (ceil(log2(d)) . 2^ceil(log2(d))) for Granlund-Montgomery unsigned division magic synthesis. */
export function xaAirOptCeilLog2Pair(d: unknown, p: unknown, k: unknown): unknown {
  if ((d < p)) {
    return cons(k, p);
  } else {
    return xaAirOptCeilLog2Pair(d, (p * 2n), al_wrap((k + 1n)));
  }
}

/** Reinterprets a signed 64-bit integer as its unsigned [0, 2^64-1] value for udiv/urem constant folding. */
export function xaAirOptU64Wrap(n: unknown): unknown {
  if ((n < 0n)) {
    return (n + 18446744073709551616n);
  } else {
    return n;
  }
}

/** Wraps an unsigned 64-bit value [0, 2^64-1] back into signed two's-complement 64-bit range. */
export function xaAirOptI64Wrap(n: unknown): unknown {
  if ((n >= 9223372036854775808n)) {
    return (n - 18446744073709551616n);
  } else {
    return n;
  }
}

/** Allocates a fresh suffixed SSA or block name that does not collide with existing keys in valtbl. */
export function xaAirOptFreshVar(pfx: unknown, id: unknown, valtbl: unknown): unknown {
  const cand = (pfx + numberToString(id));
  if (((!(valtbl === null)) && valtbl.has(cand))) {
    return xaAirOptFreshVar(pfx, al_wrap((id + 1n)), valtbl);
  } else {
    return cons(cand, al_wrap((id + 1n)));
  }
}

/** Classifies an AIR-L val operand as statically 'k-nil or 'k-non-nil to detect boolean l.select patterns. */
export function xaAirOptValKind(opnd: unknown, defM: unknown): unknown {
  if ((!pairp(opnd))) {
    return null;
  } else {
    const tag = head(opnd);
    if (al_eq(tag, sym("imm-nil"))) {
      return sym("k-nil");
    } else if ((al_eq(tag, sym("imm-t")) ||
      al_eq(tag, sym("imm-sym")) ||
      al_eq(tag, sym("imm-i")) ||
      al_eq(tag, sym("imm-f")) ||
      al_eq(tag, sym("imm-str")) ||
      al_eq(tag, sym("imm-data")))) {
      return sym("k-non-nil");
    } else if (al_eq(tag, sym("var"))) {
      const d = defM.get(nth(1n, opnd));
      if ((d === null)) {
        return null;
      } else if (al_eq(head(d), sym("const-nil"))) {
        return sym("k-nil");
      } else if ((al_eq(head(d), sym("const-fix")) ||
        al_eq(head(d), sym("const-non-nil")) ||
        al_eq(head(d), sym("fix-word")))) {
        return sym("k-non-nil");
      } else {
        return null;
      }
    } else {
      return null;
    }
  }
}

/** Matches (l.eq v 7) or (l.ne v 7) (either argument order) representing a runtime nil-tag test. */
export function xaAirOptMatchEq7Var(opstr: unknown, args: unknown): unknown {
  if (((al_equal(opstr, "l.eq") || al_equal(opstr, "l.ne")) &&
    pairp(args) &&
    pairp(tail(args)) &&
    (tail(tail(args)) === null))) {
    const a0 = nth(0n, args);
    const a1 = nth(1n, args);
    if ((al_eq(xaAirVOpTag(a0), sym("var")) &&
      al_eq(xaAirVOpTag(a1), sym("imm-i")) &&
      (xaAirVOpArg1(a1) === 7n))) {
      return xaAirVOpArg1(a0);
    } else if ((al_eq(xaAirVOpTag(a1), sym("var")) &&
      al_eq(xaAirVOpTag(a0), sym("imm-i")) &&
      (xaAirVOpArg1(a0) === 7n))) {
      return xaAirVOpArg1(a1);
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Resolves an AIR-L i64 operand to a known integer constant from 'imm-i or the propagated ci64-m map. */
export function xaAirOptLOpConstI64(opnd: unknown, ci64M: unknown): unknown {
  if ((!pairp(opnd))) {
    return null;
  } else {
    const tag = head(opnd);
    if (al_eq(tag, sym("imm-i"))) {
      return cons(true, nth(1n, opnd));
    } else if (al_eq(tag, sym("var"))) {
      return xaSbGet(nth(1n, opnd), ci64M);
    } else {
      return null;
    }
  }
}

/** Constant-folds AIR-L binary i64 arithmetic/bitwise/shift ops when inputs and results fit in 61-bit fixnums. */
export function xaAirOptLEvalBin(opstr: unknown, a: unknown, b: unknown): unknown {
  if ((!(al_truthy(xaAirLFixnumFits(a)) && al_truthy(xaAirLFixnumFits(b))))) {
    return null;
  } else if (al_equal(opstr, "l.add")) {
    const r = (a + b);
    if (al_truthy(xaAirLFixnumFits(r))) {
      return cons(true, r);
    } else {
      return null;
    }
  } else if (al_equal(opstr, "l.sub")) {
    const r = (a - b);
    if (al_truthy(xaAirLFixnumFits(r))) {
      return cons(true, r);
    } else {
      return null;
    }
  } else if (al_equal(opstr, "l.mul")) {
    const r = (a * b);
    if (al_truthy(xaAirLFixnumFits(r))) {
      return cons(true, r);
    } else {
      return null;
    }
  } else if (al_equal(opstr, "l.and")) {
    return cons(true, (a & b));
  } else if (al_equal(opstr, "l.or")) {
    return cons(true, (a | b));
  } else if (al_equal(opstr, "l.xor")) {
    return cons(true, (a ^ b));
  } else if (al_equal(opstr, "l.sar")) {
    return cons(true, (a >> (b & 63n)));
  } else if (al_equal(opstr, "l.shr")) {
    if ((a >= 0n)) {
      return cons(true, (a >> (b & 63n)));
    } else {
      return null;
    }
  } else if (al_equal(opstr, "l.shl")) {
    const s = (b & 63n);
    if ((s === 0n)) {
      return cons(true, a);
    } else if ((a === 0n)) {
      return cons(true, 0n);
    } else if ((s > 60n)) {
      return null;
    } else {
      const r = (a * xaAirOptPow2Val(s, 1n));
      if (al_truthy(xaAirLFixnumFits(r))) {
        return cons(true, r);
      } else {
        return null;
      }
    }
  } else {
    return null;
  }
}

/** Constant-folds signed and unsigned AIR-L integer comparisons (l.eq..l.uge) on two integer constants. */
export function xaAirOptLEvalCmp(opstr: unknown, a: unknown, b: unknown): unknown {
  if (al_equal(opstr, "l.eq")) {
    return cons(true, al_bool((a === b)));
  } else if (al_equal(opstr, "l.ne")) {
    return cons(true, al_bool((!(a === b))));
  } else if (al_equal(opstr, "l.lt")) {
    return cons(true, al_bool((a < b)));
  } else if (al_equal(opstr, "l.le")) {
    return cons(true, al_bool((a <= b)));
  } else if (al_equal(opstr, "l.gt")) {
    return cons(true, al_bool((a > b)));
  } else if (al_equal(opstr, "l.ge")) {
    return cons(true, al_bool((a >= b)));
  } else if (al_equal(opstr, "l.ult")) {
    return cons(true, xaAirOptU64Lt(a, b));
  } else if (al_equal(opstr, "l.ule")) {
    return cons(true, ((a === b) ? true : xaAirOptU64Lt(a, b)));
  } else if (al_equal(opstr, "l.ugt")) {
    return cons(true, xaAirOptU64Lt(b, a));
  } else if (al_equal(opstr, "l.uge")) {
    return cons(true, ((a === b) ? true : xaAirOptU64Lt(b, a)));
  } else {
    return null;
  }
}

/** Returns the static boolean truth value for reflexive integer comparisons (x op x). */
export function xaAirOptLSameCmpTruth(opstr: unknown): unknown {
  if ((al_equal(opstr, "l.eq") ||
    al_equal(opstr, "l.le") ||
    al_equal(opstr, "l.ge") ||
    al_equal(opstr, "l.ule") ||
    al_equal(opstr, "l.uge"))) {
    return cons(true, true);
  } else if ((al_equal(opstr, "l.ne") ||
    al_equal(opstr, "l.lt") ||
    al_equal(opstr, "l.gt") ||
    al_equal(opstr, "l.ult") ||
    al_equal(opstr, "l.ugt"))) {
    return cons(true, null);
  } else {
    return null;
  }
}

/** Materializes a folded AIR-L b1 constant as (l.eq 0 0) for true or (l.eq 0 1) for false. */
export function xaAirOptLB1FoldInst(dsts: unknown, src: unknown, attrs: unknown, truthP: unknown): unknown {
  const rhs = (
    al_truthy(truthP)
      ? [[sym("imm-i"), 0n], [sym("imm-i"), 0n]]
      : [[sym("imm-i"), 0n], [sym("imm-i"), 1n]]
  );
  return xaAirMkInst(dsts, "l.eq", rhs, null, src, attrs);
}

/** Checks whether a val operand carries the "fix" fact, fast-pathing direct valtbl entries without map allocation. */
export function xaAirOptLValHasFixP(opnd: unknown, valtbl: unknown, blocks: unknown): unknown {
  if ((!(al_eq(xaAirVOpTag(opnd), sym("var"))))) {
    return null;
  } else {
    const vn = xaAirVOpArg1(opnd);
    const ent = xaAirVValEntry(vn, valtbl);
    if ((ent === null)) {
      return null;
    } else if (al_truthy(xaAirVHasFactP(nth(2n, ent), "fix"))) {
      return true;
    } else {
      const op0 = nth(5n, ent);
      const op = (stringp(op0) ? op0 : al_str(op0));
      if ((al_equal(op, "h.refine") || al_equal(op, "h.check"))) {
        return xaAirVChainHasFactLoop(vn, "fix", valtbl, blocks, new Map(), 0n);
      } else {
        return null;
      }
    }
  }
}

/** Predicate matching the AIR-L binary i64 arithmetic, bitwise, and shift opcodes handled by strength reduction. */
export function xaAirOptLBinOpP(opstr: unknown): unknown {
  if (((al_len(opstr) < 3n) || (!(al_at(opstr, 0n) === 108n)))) {
    return null;
  } else {
    const c2 = al_at(opstr, 2n);
    if ((c2 === 97n)) {
      return (al_equal(opstr, "l.add") || al_equal(opstr, "l.and"));
    } else if ((c2 === 109n)) {
      return al_equal(opstr, "l.mul");
    } else if ((c2 === 111n)) {
      return al_equal(opstr, "l.or");
    } else if ((c2 === 115n)) {
      return (
        al_equal(opstr, "l.sub") ||
        (al_equal(opstr, "l.shl") || (al_equal(opstr, "l.sar") || al_equal(opstr, "l.shr")))
      );
    } else if ((c2 === 120n)) {
      return al_equal(opstr, "l.xor");
    } else {
      return null;
    }
  }
}

/** Predicate matching the ten signed and unsigned AIR-L integer comparison opcodes. */
export function xaAirOptLCmpOpP(opstr: unknown): unknown {
  if (((al_len(opstr) < 3n) || (!(al_at(opstr, 0n) === 108n)))) {
    return null;
  } else {
    const c2 = al_at(opstr, 2n);
    if ((c2 === 101n)) {
      return al_equal(opstr, "l.eq");
    } else if ((c2 === 103n)) {
      return (al_equal(opstr, "l.gt") || al_equal(opstr, "l.ge"));
    } else if ((c2 === 108n)) {
      return (al_equal(opstr, "l.lt") || al_equal(opstr, "l.le"));
    } else if ((c2 === 110n)) {
      return al_equal(opstr, "l.ne");
    } else if ((c2 === 117n)) {
      return (
        al_equal(opstr, "l.ult") ||
        (al_equal(opstr, "l.ule") || (al_equal(opstr, "l.ugt") || al_equal(opstr, "l.uge")))
      );
    } else {
      return null;
    }
  }
}

/** Identify comparison results that the native backends already materialize as full-width 0 or 1. */
export function xaAirOptLCmpResultP(op: unknown, valtbl: unknown): unknown {
  return (
    al_eq(xaAirVOpTag(op), sym("var"))
      ? (() => {
        const defOp = al_str(nth(5n, xaAirVValEntry(xaAirVOpArg1(op), valtbl)));
        return al_or(xaAirOptLCmpOpP(defOp), () => al_equal(defOp, "l.fcmp"));
      })()
      : null
  );
}

/**
 * Bypass an SSA count mask at the shift use. AIR reduces every shift count modulo 64,
 * including shifts of narrow integers. Normal DCE handles an otherwise unused mask.
 */
export function xaAirOptLUnmaskShiftCount(op: unknown, valtbl: unknown, blocks: unknown): unknown {
  if ((!(al_eq(xaAirVOpTag(op), sym("var"))))) {
    return op;
  } else {
    const ent = xaAirVValEntry(xaAirVOpArg1(op), valtbl);
    if ((!(al_equal(al_str(nth(5n, ent)), "l.and")))) {
      return op;
    } else {
      const blk = xaAirVBlkAt(blocks, nth(3n, ent));
      const ins = xaAirVInstAt(xaAirBlkInsts(blk), nth(4n, ent));
      const args = xaAirInstArgs(ins);
      const a = nth(0n, args);
      const b = nth(1n, args);
      if (al_equal(a, [sym("imm-i"), 63n])) {
        return b;
      } else if (al_equal(b, [sym("imm-i"), 63n])) {
        return a;
      } else {
        return op;
      }
    }
  }
}

/** Remove a nearby block from the remaining layout, rebuilding only the short prefix scanned. */
export function xaAirOptRemoveNearbyBlock(ord: unknown, bid: unknown, budget: unknown, prefix: unknown): unknown {
  if (((ord === null) || (budget === 0n))) {
    return null;
  } else if ((head(ord) === bid)) {
    return cons(true, xaRevPrepend(prefix, tail(ord)));
  } else {
    return xaAirOptRemoveNearbyBlock(tail(ord), bid, al_wrap((budget - 1n)), cons(head(ord), prefix));
  }
}

/**
 * Recognize a hot single-block loop whose body can fall through to the condition.
 * Leave the exit immediately after the condition so the only loop branch is the backedge.
 */
export function xaAirOptLoopLayoutBody(head_2: unknown, ord: unknown, blks: unknown, bmap: unknown): unknown {
  const term = xaAirBlkTerm(head_2);
  const args = xaAirTermArgs(term);
  const take = nth(1n, args);
  if ((al_equal(al_str(xaAirTermOp(term)), "br") && (xaAirVOpArg2(take) === null))) {
    const bodyId = bmap.get(xaAirVOpArg1(take));
    const exitId = bmap.get(xaAirVOpArg1(nth(2n, args)));
    const rest = (
      ((bodyId === null) || (bodyId === 0n))
        ? null
        : xaAirOptRemoveNearbyBlock(ord, bodyId, 8n, null)
    );
    if ((pairp(tail(rest)) && al_equal(head(tail(rest)), exitId))) {
      const body = xaAirVBlkAt(blks, bodyId);
      const attrs = xaAirBlkAttrs(body);
      const back = xaAirBlkTerm(body);
      if (((xaAirBlkParams(body) === null) &&
        (!(al_truthy(xaAirVHasAttrP(attrs, "cold")))) &&
        (!(al_truthy(xaAirVHasAttrP(attrs, "handler")))) &&
        (!(al_truthy(xaAirVHasAttrP(attrs, "loop-header")))) &&
        al_equal(al_str(xaAirTermOp(back)), "jump") &&
        al_equal(xaAirVOpArg1(head(xaAirTermArgs(back))), xaAirBlkName(head_2)))) {
        return cons(bodyId, tail(rest));
      } else {
        return null;
      }
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/**
 * Rotate native block layout while leaving every CFG edge and its copies in place.
 * Record new loop-body alignment in the returned map for the x86-64 emitter.
 */
export function xaAirOptLoopLayout(ord: unknown, blks: unknown, bmap: unknown, acc: unknown, alignM: unknown): unknown {
  if ((ord === null)) {
    return cons(reverse(acc), alignM);
  } else {
    const bid = head(ord);
    const blk = xaAirVBlkAt(blks, bid);
    const attrs = xaAirBlkAttrs(blk);
    const rot = (
      ((bid > 0n) &&
        pairp(attrs) &&
        al_truthy(xaAirVHasAttrP(attrs, "loop-header")) &&
        (!(al_truthy(xaAirVHasAttrP(attrs, "cold")))) &&
        (!(al_truthy(xaAirVHasAttrP(attrs, "handler")))))
        ? xaAirOptLoopLayoutBody(blk, tail(ord), blks, bmap)
        : null
    );
    if ((rot === null)) {
      return xaAirOptLoopLayout(tail(ord), blks, bmap, cons(bid, acc), alignM);
    } else {
      const m = ((alignM === null) ? new Map() : alignM);
      return xaAirOptLoopLayout(tail(rot), blks, bmap, cons(bid, cons(head(rot), acc)), mapPut(mapPut(m, bid, sym("head")), head(rot), sym("body")));
    }
  }
}

/** Checks whether a single fact ("fix" or fixnum-bounded range) proves an i64 value fits in signed 61 bits. */
export function xaAirOptLFactFit61P(f: unknown): unknown {
  if (al_equal(f, "fix")) {
    return true;
  } else if ((pairp(f) && al_equal(head(f), "range") && pairp(tail(f)) && pairp(tail(tail(f))))) {
    return (al_truthy(xaAirLFixnumFits(nth(1n, f))) ? xaAirLFixnumFits(nth(2n, f)) : null);
  } else {
    return null;
  }
}

/** Checks whether any fact in a list proves an i64 value fits in signed 61 bits. */
export function xaAirOptLFactsFit61P(flist: unknown): unknown {
  if ((flist === null)) {
    return null;
  } else if (al_truthy(xaAirOptLFactFit61P(head(flist)))) {
    return true;
  } else {
    return xaAirOptLFactsFit61P(tail(flist));
  }
}

/** Tests whether an i64 operand is provably signed 61-bit so (l.sar (l.shl x 3) 3) can safely fold to x. */
export function xaAirOptLOpFit61P(opnd: unknown, fit61M: unknown, valtbl: unknown): unknown {
  if ((!pairp(opnd))) {
    return null;
  } else {
    const tag = head(opnd);
    if (al_eq(tag, sym("imm-i"))) {
      return xaAirLFixnumFits(nth(1n, opnd));
    } else if (al_eq(tag, sym("var"))) {
      const vn = nth(1n, opnd);
      return (fit61M.has(vn) ? true : xaAirOptLFactsFit61P(xaAirVValFacts(vn, valtbl)));
    } else {
      return null;
    }
  }
}

/** Identifies instructions that may mutate heap memory or trigger GC/calls, invalidating intra-block f64 forwarding. */
export function xaAirOptLSrKillsMemP(ins: unknown): unknown {
  const op = xaAirInstOp(ins);
  const opstr = al_str(op);
  const info = xaAirOpInfo(op);
  if ((info === null)) {
    return true;
  } else {
    const eff = xaAirOptInstEffWithInfo(ins, info);
    return al_or(
      xaAirVAnyCallOpP(opstr),
      () => (
        al_equal(opstr, "h.mv.call") ||
        (
          al_equal(opstr, "l.alloc.fill") ||
          (
            al_equal(opstr, "l.store") ||
            (
              al_equal(opstr, "l.storex") ||
              (
                al_equal(opstr, "l.store.wb") ||
                (
                  al_equal(opstr, "l.store.rel") ||
                  (
                    al_equal(opstr, "l.store.sc") ||
                    (
                      al_equal(opstr, "l.memcpy") ||
                      (
                        al_equal(opstr, "l.memset") ||
                        (
                          al_equal(opstr, "l.tc.store") ||
                          (
                            al_equal(opstr, "v.store") ||
                            (
                              al_equal(opstr, "l.cas") ||
                              (
                                al_equal(opstr, "l.xchg") ||
                                (
                                  al_equal(opstr, "l.xadd") ||
                                  (
                                    al_equal(opstr, "l.sys") ||
                                    (
                                      al_equal(opstr, "h.arena.enter") ||
                                      (
                                        al_equal(opstr, "h.arena.exit") ||
                                        (
                                          al_equal(opstr, "h.catch.enter") ||
                                          (
                                            al_equal(opstr, "h.catch.exit") ||
                                            (al_bool((!(al_equal(opstr, "l.alloc")))) && al_bool((!((eff & 130n) === 0n))))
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
            )
          )
        )
      )
    );
  }
}

/** Matches (l.val.bits (l.tag p k)) via def-m and returns tag k so (l.and ... 7) folds to a constant. */
export function xaAirOptLMatchTagValbits(xOp: unknown, defM: unknown): unknown {
  if ((!(al_eq(xaAirVOpTag(xOp), sym("var"))))) {
    return null;
  } else {
    const dx = defM.get(xaAirVOpArg1(xOp));
    if (((!(dx === null)) &&
      al_eq(head(dx), sym("val-bits")) &&
      al_eq(xaAirVOpTag(nth(1n, dx)), sym("var")))) {
      const dv = defM.get(xaAirVOpArg1(nth(1n, dx)));
      if (((!(dv === null)) && al_eq(head(dv), sym("tag")))) {
        return cons(true, nth(2n, dv));
      } else {
        return null;
      }
    } else {
      return null;
    }
  }
}

/** Matches chained wrapping i64 l.add/l.sub with constants via def-m, returning (base-op combined-imm) when signed 32-bit. */
export function xaAirOptLMatchAddImm(opstr: unknown, a0: unknown, a1: unknown, ca: unknown, cb: unknown, defM: unknown): unknown {
  if (((al_equal(opstr, "l.add") || al_equal(opstr, "l.sub")) &&
    al_eq(xaAirVOpTag(a0), sym("var")) &&
    (!(cb === null)) &&
    numberp(tail(cb)) &&
    (!f64p(tail(cb))))) {
    const da = defM.get(xaAirVOpArg1(a0));
    if (((!(da === null)) && al_eq(head(da), sym("add-imm")))) {
      const d1 = nth(2n, da);
      const k2 = tail(cb);
      const comb = (al_equal(opstr, "l.add") ? (d1 + k2) : (d1 - k2));
      if (((comb >= -2147483648n) && (comb <= 2147483647n))) {
        return [nth(1n, da), comb];
      } else {
        return null;
      }
    } else {
      return null;
    }
  } else if ((al_equal(opstr, "l.add") &&
    al_eq(xaAirVOpTag(a1), sym("var")) &&
    (!(ca === null)) &&
    numberp(tail(ca)) &&
    (!f64p(tail(ca))))) {
    const db = defM.get(xaAirVOpArg1(a1));
    if (((!(db === null)) && al_eq(head(db), sym("add-imm")))) {
      const comb = (nth(2n, db) + tail(ca));
      if (((comb >= -2147483648n) && (comb <= 2147483647n))) {
        return [nth(1n, db), comb];
      } else {
        return null;
      }
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Matches an f64 l.load against a tracked f64 store to a fresh l.alloc (directly or via l.tag) for box forwarding. */
export function xaAirOptLMatchF64Load(args: unknown, valtbl: unknown, defM: unknown, fstoreM: unknown): unknown {
  const mops = xaAirVMemOperands(args);
  const mty = nth(0n, mops);
  const baseOp = nth(1n, mops);
  const offOp = nth(2n, mops);
  if ((((mty === null) || al_equal(al_str(mty), "f64")) &&
    al_eq(xaAirVOpTag(baseOp), sym("var")) &&
    al_eq(xaAirVOpTag(offOp), sym("imm-i")))) {
    const bname = xaAirVOpArg1(baseOp);
    const loff = xaAirVOpArg1(offOp);
    const dh = fstoreM.get(bname);
    if (((!(dh === null)) && (loff === head(dh)))) {
      return tail(dh);
    } else {
      const dv = defM.get(bname);
      if (((!(dv === null)) && al_eq(head(dv), sym("tag")) && al_eq(xaAirVOpTag(nth(1n, dv)), sym("var")))) {
        const th = fstoreM.get(xaAirVOpArg1(nth(1n, dv)));
        if (((!(th === null)) && ((loff + nth(2n, dv)) === head(th)))) {
          return tail(th);
        } else {
          return null;
        }
      } else {
        return null;
      }
    }
  } else {
    return null;
  }
}

/** Tracks a single-entry f64 store to a freshly allocated l.alloc base at a constant offset for load forwarding. */
export function xaAirOptLUpdateFstore(args: unknown, valtbl: unknown, allocM: unknown): unknown {
  if ((allocM === null)) {
    return null;
  } else {
    const mops = xaAirVMemOperands(args);
    const mty = nth(0n, mops);
    const baseOp = nth(1n, mops);
    const offOp = nth(2n, mops);
    const valOp = nth(3n, mops);
    if ((((mty === null) || al_equal(al_str(mty), "f64")) &&
      (!(valOp === null)) &&
      al_equal(al_str(xaAirVOpType(valOp, valtbl)), "f64") &&
      al_eq(xaAirVOpTag(baseOp), sym("var")) &&
      al_eq(xaAirVOpTag(offOp), sym("imm-i")) &&
      allocM.has(xaAirVOpArg1(baseOp)))) {
      return mapPut(new Map(), xaAirVOpArg1(baseOp), cons(xaAirVOpArg1(offOp), valOp));
    } else {
      return null;
    }
  }
}

/** Records a type-safe copy/immediate replacement in subst and propagates tag0, ci64, def, and fit61 metadata. */
export function xaAirOptLCopyToOp(d0: unknown, repOp: unknown, d0ty: unknown, valtbl: unknown, tag0M: unknown, ci64M: unknown, defM: unknown, fit61M: unknown, subst: unknown): unknown {
  const isVar = al_eq(xaAirVOpTag(repOp), sym("var"));
  const sameTy = (al_truthy(isVar) ? al_equal(al_str(xaAirVOpType(repOp, valtbl)), d0ty) : null);
  const isI64Imm = (al_equal(d0ty, "i64") && al_eq(xaAirVOpTag(repOp), sym("imm-i")));
  const isF64Imm = (al_equal(d0ty, "f64") && al_eq(xaAirVOpTag(repOp), sym("imm-f")));
  const canSubst = (al_truthy(sameTy) ? sameTy : (al_truthy(isI64Imm) ? isI64Imm : isF64Imm));
  const nsubst = (al_truthy(canSubst) ? mapPut(subst, d0, repOp) : subst);
  const ntag0 = (
    (al_equal(d0ty, "i64") && al_truthy(xaAirOptLOpTag0P(repOp, tag0M)))
      ? mapPut(tag0M, d0, true)
      : tag0M
  );
  const rc = xaAirOptLOpConstI64(repOp, ci64M);
  const nci64 = ((al_equal(d0ty, "i64") && (!(rc === null))) ? mapPut(ci64M, d0, tail(rc)) : ci64M);
  const ndef = (
    al_truthy(isVar)
      ? (() => {
        const d = defM.get(xaAirVOpArg1(repOp));
        if ((d === null)) {
          return defM;
        } else {
          return mapPut(defM, d0, d);
        }
      })()
      : defM
  );
  const nfit = (
    (al_equal(d0ty, "i64") && al_truthy(xaAirOptLOpFit61P(repOp, fit61M, valtbl)))
      ? mapPut(fit61M, d0, true)
      : fit61M
  );
  return [nsubst, ntag0, nci64, ndef, nfit];
}

/**
 * Strength-reduces unsigned l.udiv/l.urem by constant d>1 into shift/mask (pow2) or Granlund-Montgomery
 * l.umulh multiply-shift sequences (with a - q*d subtraction for remainder).
 */
export function xaAirOptLEmitUdivremSr(isRem: unknown, dsts: unknown, a0: unknown, d: unknown, facts: unknown, src: unknown, attrs: unknown, valtbl: unknown, tmpId: unknown, acc: unknown): unknown {
  const p2k = xaAirOptU64Pow2Exp(d);
  if ((p2k >= 1n)) {
    const nins = (
      al_truthy(isRem)
        ? xaAirMkInst(dsts, "l.and", [a0, [sym("imm-i"), (d - 1n)]], facts, src, attrs)
        : xaAirMkInst(dsts, "l.shr", [a0, [sym("imm-i"), p2k]], facts, src, attrs)
    );
    return cons(cons(nins, acc), tmpId);
  } else {
    const lp = xaAirOptCeilLog2Pair(d, 2n, 1n);
    const l = head(lp);
    const pL = tail(lp);
    const s = al_wrap((l - 1n));
    const pS = al_div(pL, 2n);
    const w64 = 18446744073709551616n;
    const p64s = (w64 * pS);
    const r2 = (d - al_mod(p64s, d));
    const nworst = ((w64 - 1n) - al_mod(w64, d));
    const use2op = al_bool(((nworst * r2) < p64s));
    const qr = (al_truthy(isRem) ? xaAirOptFreshVar("_sr_q_", tmpId, valtbl) : cons(null, tmpId));
    const qv = head(qr);
    const id1 = tail(qr);
    const qDsts = (al_truthy(isRem) ? [[qv, "i64"]] : dsts);
    const qFacts = (al_truthy(isRem) ? null : facts);
    const qAttrs = (al_truthy(isRem) ? null : attrs);
    const qres = (
      al_truthy(use2op)
        ? (() => {
          const m2 = (al_div(p64s, d) + 1n);
          const tr1 = xaAirOptFreshVar("_sr_t_", id1, valtbl);
          const t1 = head(tr1);
          const id2 = tail(tr1);
          const i1 = xaAirMkInst([[t1, "i64"]], "l.umulh", [a0, [sym("imm-i"), m2]], null, src, null);
          const i2 = xaAirMkInst(qDsts, "l.shr", [[sym("var"), t1], [sym("imm-i"), s]], qFacts, src, qAttrs);
          return cons(cons(i2, cons(i1, acc)), id2);
        })()
        : (() => {
          const m1 = (al_div((w64 * (pL - d)), d) + 1n);
          const tr1 = xaAirOptFreshVar("_sr_t_", id1, valtbl);
          const t1 = head(tr1);
          const tr2 = xaAirOptFreshVar("_sr_t_", tail(tr1), valtbl);
          const t2 = head(tr2);
          const tr3 = xaAirOptFreshVar("_sr_t_", tail(tr2), valtbl);
          const t3 = head(tr3);
          const tr4 = xaAirOptFreshVar("_sr_t_", tail(tr3), valtbl);
          const t4 = head(tr4);
          const id2 = tail(tr4);
          const i1 = xaAirMkInst([[t1, "i64"]], "l.umulh", [a0, [sym("imm-i"), m1]], null, src, null);
          const i2 = xaAirMkInst([[t2, "i64"]], "l.sub", [a0, [sym("var"), t1]], null, src, null);
          const i3 = xaAirMkInst([[t3, "i64"]], "l.shr", [[sym("var"), t2], [sym("imm-i"), 1n]], null, src, null);
          const i4 = xaAirMkInst([[t4, "i64"]], "l.add", [[sym("var"), t1], [sym("var"), t3]], null, src, null);
          const i5 = xaAirMkInst(qDsts, "l.shr", [[sym("var"), t4], [sym("imm-i"), s]], qFacts, src, qAttrs);
          return cons(cons(i5, cons(i4, cons(i3, cons(i2, cons(i1, acc))))), id2);
        })()
    );
    if ((!al_truthy(isRem))) {
      return qres;
    } else {
      const qdr = xaAirOptFreshVar("_sr_qd_", tail(qres), valtbl);
      const qd = head(qdr);
      const ir1 = xaAirMkInst([[qd, "i64"]], "l.mul", [[sym("var"), qv], [sym("imm-i"), d]], null, src, null);
      const ir2 = xaAirMkInst(dsts, "l.sub", [a0, [sym("var"), qd]], facts, src, attrs);
      return cons(cons(ir2, cons(ir1, head(qres))), tail(qdr));
    }
  }
}

/** Searches for the minimal shift and magic multiplier (s . m) for signed 64-bit division by constant d. */
export function xaAirOptSdivMagicLoop(d: unknown, anc: unknown, p: unknown, p2: unknown): unknown {
  const r = al_mod(p2, d);
  const e = (d - r);
  if (((p >= 127n) || ((e * anc) < p2))) {
    return cons(al_wrap((p - 64n)), al_div((p2 + e), d));
  } else {
    return xaAirOptSdivMagicLoop(d, anc, al_wrap((p + 1n)), (p2 * 2n));
  }
}

/** Computes Hacker's Delight signed 64-bit division magic parameters for a positive constant divisor. */
export function xaAirOptSdivMagic(d: unknown): unknown {
  const h = 9223372036854775808n;
  const anc = ((h - 1n) - al_mod(h, d));
  return xaAirOptSdivMagicLoop(d, anc, 64n, 18446744073709551616n);
}

/** Truncate-toward-zero signed integer division matching x86-64 idiv semantics for l.sdiv constant folding. */
export function xaAirOptTruncSdiv(a: unknown, d: unknown): unknown {
  if ((a >= 0n)) {
    return al_div(a, d);
  } else {
    return (0n - al_div((0n - a), d));
  }
}

/** Truncate-toward-zero signed remainder matching x86-64 idiv semantics for l.srem constant folding. */
export function xaAirOptTruncSrem(a: unknown, d: unknown): unknown {
  if ((a >= 0n)) {
    return al_mod(a, d);
  } else {
    return (0n - al_mod((0n - a), d));
  }
}

/**
 * Strength-reduces signed l.sdiv/l.srem by constant d>1 into sign-biased shifts (pow2) or l.mulh plus
 * sign-correction sequences (with a - q*d subtraction for remainder).
 */
export function xaAirOptLEmitSdivremSr(isRem: unknown, dsts: unknown, a0: unknown, d: unknown, facts: unknown, src: unknown, attrs: unknown, valtbl: unknown, tmpId: unknown, acc: unknown): unknown {
  const p2k = xaAirOptU64Pow2Exp(d);
  const qr = (al_truthy(isRem) ? xaAirOptFreshVar("_sr_sq_", tmpId, valtbl) : cons(null, tmpId));
  const qv = head(qr);
  const id1 = tail(qr);
  const qDsts = (al_truthy(isRem) ? [[qv, "i64"]] : dsts);
  const qFacts = (al_truthy(isRem) ? null : facts);
  const qAttrs = (al_truthy(isRem) ? null : attrs);
  if ((p2k >= 1n)) {
    const qres = (
      (p2k === 1n)
        ? (() => {
          const tr1 = xaAirOptFreshVar("_sr_st_", id1, valtbl);
          const t1 = head(tr1);
          const tr2 = xaAirOptFreshVar("_sr_st_", tail(tr1), valtbl);
          const t2 = head(tr2);
          const id2 = tail(tr2);
          const i1 = xaAirMkInst([[t1, "i64"]], "l.shr", [a0, [sym("imm-i"), 63n]], null, src, null);
          const i2 = xaAirMkInst([[t2, "i64"]], "l.add", [a0, [sym("var"), t1]], null, src, null);
          const i3 = xaAirMkInst(qDsts, "l.sar", [[sym("var"), t2], [sym("imm-i"), 1n]], qFacts, src, qAttrs);
          return cons(cons(i3, cons(i2, cons(i1, acc))), id2);
        })()
        : (() => {
          const tr1 = xaAirOptFreshVar("_sr_st_", id1, valtbl);
          const t1 = head(tr1);
          const tr2 = xaAirOptFreshVar("_sr_st_", tail(tr1), valtbl);
          const t2 = head(tr2);
          const tr3 = xaAirOptFreshVar("_sr_st_", tail(tr2), valtbl);
          const t3 = head(tr3);
          const id2 = tail(tr3);
          const i1 = xaAirMkInst([[t1, "i64"]], "l.sar", [a0, [sym("imm-i"), 63n]], null, src, null);
          const i2 = xaAirMkInst(
            [[t2, "i64"]],
            "l.shr",
            [[sym("var"), t1], [sym("imm-i"), al_wrap((64n - p2k))]],
            null,
            src,
            null
          );
          const i3 = xaAirMkInst([[t3, "i64"]], "l.add", [a0, [sym("var"), t2]], null, src, null);
          const i4 = xaAirMkInst(qDsts, "l.sar", [[sym("var"), t3], [sym("imm-i"), p2k]], qFacts, src, qAttrs);
          return cons(cons(i4, cons(i3, cons(i2, cons(i1, acc)))), id2);
        })()
    );
    if ((!al_truthy(isRem))) {
      return qres;
    } else {
      const qdr = xaAirOptFreshVar("_sr_sqd_", tail(qres), valtbl);
      const qd = head(qdr);
      const ir1 = xaAirMkInst([[qd, "i64"]], "l.shl", [[sym("var"), qv], [sym("imm-i"), p2k]], null, src, null);
      const ir2 = xaAirMkInst(dsts, "l.sub", [a0, [sym("var"), qd]], facts, src, attrs);
      return cons(cons(ir2, cons(ir1, head(qres))), tail(qdr));
    }
  } else {
    const mg = xaAirOptSdivMagic(d);
    const s = head(mg);
    const ms = xaAirOptI64Wrap(tail(mg));
    const tr0 = xaAirOptFreshVar("_sr_sm_", id1, valtbl);
    const t0 = head(tr0);
    const id2 = tail(tr0);
    const i0 = xaAirMkInst([[t0, "i64"]], "l.mulh", [a0, [sym("imm-i"), ms]], null, src, null);
    const acc0 = cons(i0, acc);
    const fixPair = (
      (ms < 0n)
        ? (() => {
          const tr1 = xaAirOptFreshVar("_sr_sm_", id2, valtbl);
          const t1 = head(tr1);
          const ia = xaAirMkInst([[t1, "i64"]], "l.add", [[sym("var"), t0], a0], null, src, null);
          return [t1, cons(ia, acc0), tail(tr1)];
        })()
        : [t0, acc0, id2]
    );
    const v1 = nth(0n, fixPair);
    const acc1 = nth(1n, fixPair);
    const id3 = nth(2n, fixPair);
    const shPair = (
      (s > 0n)
        ? (() => {
          const tr2 = xaAirOptFreshVar("_sr_sm_", id3, valtbl);
          const t2 = head(tr2);
          const ish = xaAirMkInst([[t2, "i64"]], "l.sar", [[sym("var"), v1], [sym("imm-i"), s]], null, src, null);
          return [t2, cons(ish, acc1), tail(tr2)];
        })()
        : [v1, acc1, id3]
    );
    const v2 = nth(0n, shPair);
    const acc2 = nth(1n, shPair);
    const id4 = nth(2n, shPair);
    const trs = xaAirOptFreshVar("_sr_ss_", id4, valtbl);
    const ts = head(trs);
    const id5 = tail(trs);
    const isgn = xaAirMkInst([[ts, "i64"]], "l.shr", [a0, [sym("imm-i"), 63n]], null, src, null);
    const iq = xaAirMkInst(qDsts, "l.add", [[sym("var"), v2], [sym("var"), ts]], qFacts, src, qAttrs);
    const qres = cons(cons(iq, cons(isgn, acc2)), id5);
    if ((!al_truthy(isRem))) {
      return qres;
    } else {
      const qdr = xaAirOptFreshVar("_sr_sqd_", tail(qres), valtbl);
      const qd = head(qdr);
      const ir1 = xaAirMkInst([[qd, "i64"]], "l.mul", [[sym("var"), qv], [sym("imm-i"), d]], null, src, null);
      const ir2 = xaAirMkInst(dsts, "l.sub", [a0, [sym("var"), qd]], facts, src, attrs);
      return cons(cons(ir2, cons(ir1, head(qres))), tail(qdr));
    }
  }
}

/** Finds the b1 underlying an i64 zero-extension tested against a bit constant. */
export function xaAirOptLMatchZextB1(op: unknown, a: unknown, b: unknown, ca: unknown, cb: unknown, defM: unknown): unknown {
  if ((al_equal(op, "l.eq") || al_equal(op, "l.ne"))) {
    const rhsConst = (al_bool((!(cb === null))) && al_eq(xaAirVOpTag(a), sym("var")));
    const lhsConst = (al_bool((!(ca === null))) && al_eq(xaAirVOpTag(b), sym("var")));
    const d = (al_truthy(rhsConst) ? defM.get(xaAirVOpArg1(a)) : (al_truthy(lhsConst) ? defM.get(xaAirVOpArg1(b)) : null));
    const k = (al_truthy(rhsConst) ? cb : ca);
    if ((pairp(d) &&
      al_eq(head(d), sym("zext-b1")) &&
      (!(k === null)) &&
      ((tail(k) === 0n) || (tail(k) === 1n)))) {
      return cons(nth(1n, d), al_eq(al_equal(op, "l.eq"), al_bool((tail(k) === 1n))));
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Appends an instruction into the lazy-copied block accumulator, materializing the prefix only on first edit. */
export function xaAirOptLSrAcc(insts: unknown, i: unknown, ins: unknown, acc: unknown, chg: unknown, newChg: unknown): unknown {
  if (al_truthy(chg)) {
    return cons(ins, acc);
  } else if (al_truthy(newChg)) {
    return cons(ins, xaAirOptGvnPrefix(insts, 0n, i, null));
  } else {
    return null;
  }
}

/**
 * Intra-block AIR-L strength reduction and simplification: constant folding, algebraic identities, tag0/fit61
 * tracking, val.bits/fix.word and sar/shl round-trips, add/sub reassociation, f64 box forwarding, and div/rem lowering.
 */
// local
function xaAirOptLSrInsts(insts: readonly unknown[], i: bigint, n: bigint, valtbl: unknown, blocks: unknown, tag0M: unknown, ci64M: unknown, cb1M: unknown, notB1M: unknown, defM: unknown, subst: unknown, ext: unknown, tmpId: unknown, acc: unknown, chg: unknown): unknown {
  if ((i >= n)) {
    return [
      (al_truthy(chg) ? xaAirListToVec(reverse(acc)) : insts),
      tag0M,
      ci64M,
      cb1M,
      notB1M,
      defM,
      subst,
      nth(0n, ext),
      tmpId,
      chg,
      (al_bool((!(nth(1n, ext) === null))) && al_bool((nth(1n, ext)).has("__hcase__")))
    ];
  } else {
    const orig = al_vec_ref(insts, i);
    const ins = ((al_len(subst) === 0n) ? orig : xaAirOptSubstInst(orig, subst));
    const subChg = al_bool((!(al_eq(ins, orig))));
    const ia = (pairp(ins) ? tail(ins) : null);
    const dsts = (pairp(ia) ? head(ia) : null);
    const ib = (pairp(ia) ? tail(ia) : null);
    const iop = (pairp(ib) ? head(ib) : null);
    const ic = (pairp(ib) ? tail(ib) : null);
    const iargs = (pairp(ic) ? head(ic) : null);
    const id = (pairp(ic) ? tail(ic) : null);
    const ifacts = (pairp(id) ? head(id) : null);
    const ie = (pairp(id) ? tail(id) : null);
    const isrc = (pairp(ie) ? head(ie) : null);
    const ig = (pairp(ie) ? tail(ie) : null);
    const iattrs = (pairp(ig) ? head(ig) : null);
    const d0 = (pairp(dsts) ? xaAirVDstName(head(dsts)) : null);
    const fit61M = nth(0n, ext);
    const allocM = nth(1n, ext);
    const fstoreM = nth(2n, ext);
    if ((!stringp(d0))) {
      const op = iop;
      const opstr = (stringp(op) ? op : al_str(op));
      const nalloc = (
        al_equal(opstr, "h.case")
          ? mapPut(((allocM === null) ? new Map() : allocM), "__hcase__", true)
          : allocM
      );
      const nfstore = (al_equal(opstr, "l.store") ? xaAirOptLUpdateFstore(iargs, valtbl, nalloc) : (((!(fstoreM === null)) && al_truthy(xaAirOptLSrKillsMemP(ins))) ? null : fstoreM));
      const next = ((al_eq(nfstore, fstoreM) && al_eq(nalloc, allocM)) ? ext : [fit61M, nalloc, nfstore]);
      const nchg = (al_truthy(chg) ? chg : subChg);
      return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, tag0M, ci64M, cb1M, notB1M, defM, subst, next, tmpId, xaAirOptLSrAcc(insts, i, ins, acc, chg, subChg), nchg);
    } else {
      const op = iop;
      const opstr = (stringp(op) ? op : al_str(op));
      const olen = al_len(opstr);
      const c0 = ((olen >= 3n) ? al_at(opstr, 0n) : 0n);
      const c2 = ((olen >= 3n) ? al_at(opstr, 2n) : 0n);
      const args0 = iargs;
      const count0 = (
        ((c0 === 108n) &&
          (c2 === 115n) &&
          (al_equal(opstr, "l.shl") || al_equal(opstr, "l.shr") || al_equal(opstr, "l.sar")))
          ? nth(1n, args0)
          : null
      );
      const count1 = ((count0 === null) ? null : xaAirOptLUnmaskShiftCount(count0, valtbl, blocks));
      const args = (al_eq(count0, count1) ? args0 : [head(args0), xaAirOptSubstOp(count1, subst)]);
      const facts = ifacts;
      const attrs = iattrs;
      const subChg_2 = (al_truthy(subChg) ? subChg : al_bool((!(al_eq(args, args0)))));
      const ins_2 = (al_eq(args, args0) ? ins : xaAirMkInst(dsts, op, args, facts, isrc, attrs));
      const fstore1 = (((!(fstoreM === null)) && al_truthy(xaAirOptLSrKillsMemP(ins_2))) ? null : fstoreM);
      const ext1 = (al_eq(fstore1, fstoreM) ? ext : [fit61M, allocM, fstore1]);
      const accKeep = xaAirOptLSrAcc(insts, i, ins_2, acc, chg, subChg_2);
      const nchgKeep = (al_truthy(chg) ? chg : subChg_2);
      if ((c0 === 104n)) {
        if (((c2 === 99n) && al_equal(opstr, "h.const") && pairp(args))) {
          const a0 = nth(0n, args);
          const atag = xaAirVOpTag(a0);
          if ((al_eq(atag, sym("imm-i")) && al_truthy(xaAirLFixnumFits(xaAirVOpArg1(a0))))) {
            const nval = xaAirVOpArg1(a0);
            const nfacts = xaAirOptFactsAdd(facts, "fix");
            const fchg = al_bool((!(al_equal(nfacts, facts))));
            const nins = (al_truthy(fchg) ? xaAirMkInst(dsts, op, args, nfacts, isrc, attrs) : ins_2);
            const ndef = mapPut(defM, d0, [sym("const-fix"), nval]);
            return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, tag0M, ci64M, cb1M, notB1M, ndef, subst, ext1, tmpId, xaAirOptLSrAcc(insts, i, nins, acc, chg, (al_truthy(subChg_2) ? subChg_2 : fchg)), (al_truthy(nchgKeep) ? nchgKeep : fchg));
          } else if (al_eq(atag, sym("imm-nil"))) {
            const ndef = mapPut(defM, d0, [sym("const-nil")]);
            return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, tag0M, ci64M, cb1M, notB1M, ndef, subst, ext1, tmpId, accKeep, nchgKeep);
          } else if ((al_eq(atag, sym("imm-t")) ||
            al_eq(atag, sym("imm-sym")) ||
            al_eq(atag, sym("imm-i")) ||
            al_eq(atag, sym("imm-f")) ||
            al_eq(atag, sym("imm-str")) ||
            al_eq(atag, sym("imm-data")))) {
            const ndef = mapPut(defM, d0, [sym("const-non-nil")]);
            return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, tag0M, ci64M, cb1M, notB1M, ndef, subst, ext1, tmpId, accKeep, nchgKeep);
          } else {
            return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, tag0M, ci64M, cb1M, notB1M, defM, subst, ext1, tmpId, accKeep, nchgKeep);
          }
        } else if (((c2 === 99n) && al_equal(opstr, "h.case"))) {
          return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, tag0M, ci64M, cb1M, notB1M, defM, subst, [fit61M, mapPut(((allocM === null) ? new Map() : allocM), "__hcase__", true), fstore1], tmpId, accKeep, nchgKeep);
        } else {
          return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, tag0M, ci64M, cb1M, notB1M, defM, subst, ext1, tmpId, accKeep, nchgKeep);
        }
      } else if ((!(c0 === 108n))) {
        return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, tag0M, ci64M, cb1M, notB1M, defM, subst, ext1, tmpId, accKeep, nchgKeep);
      } else if (((c2 === 118n) && al_equal(opstr, "l.val.bits") && pairp(args))) {
        const a0 = nth(0n, args);
        const a0IsVar = al_eq(xaAirVOpTag(a0), sym("var"));
        const d = (al_truthy(a0IsVar) ? defM.get(xaAirVOpArg1(a0)) : null);
        if (((!(d === null)) && al_eq(head(d), sym("fix-word")))) {
          const wOp = nth(1n, d);
          if (al_truthy(xaAirOptLOpTag0P(wOp, tag0M))) {
            const cr = xaAirOptLCopyToOp(d0, wOp, "i64", valtbl, tag0M, ci64M, defM, fit61M, subst);
            const next = [nth(4n, cr), allocM, fstore1];
            return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, nth(1n, cr), nth(2n, cr), cb1M, notB1M, nth(3n, cr), nth(0n, cr), next, tmpId, xaAirOptLSrAcc(insts, i, ins_2, acc, chg, true), true);
          } else {
            return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, tag0M, ci64M, cb1M, notB1M, defM, subst, ext1, tmpId, accKeep, nchgKeep);
          }
        } else if (((!(d === null)) && al_eq(head(d), sym("const-fix")))) {
          const w = (nth(1n, d) * 8n);
          const nins = xaAirMkInst(dsts, "l.add", [[sym("imm-i"), w], [sym("imm-i"), 0n]], facts, isrc, attrs);
          const nsubst = mapPut(subst, d0, [sym("imm-i"), w]);
          const nci64 = mapPut(ci64M, d0, w);
          const ntag0 = mapPut(tag0M, d0, true);
          const nfit = (al_truthy(xaAirLFixnumFits(w)) ? mapPut(fit61M, d0, true) : fit61M);
          return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, ntag0, nci64, cb1M, notB1M, defM, nsubst, [nfit, allocM, fstore1], tmpId, xaAirOptLSrAcc(insts, i, nins, acc, chg, true), true);
        } else if ((al_eq(xaAirVOpTag(a0), sym("imm-nil")) ||
          ((!(d === null)) && al_eq(head(d), sym("const-nil"))))) {
          const nins = xaAirMkInst(dsts, "l.add", [[sym("imm-i"), 7n], [sym("imm-i"), 0n]], facts, isrc, attrs);
          const nsubst = mapPut(subst, d0, [sym("imm-i"), 7n]);
          const nci64 = mapPut(ci64M, d0, 7n);
          const nfit = mapPut(fit61M, d0, true);
          return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, tag0M, nci64, cb1M, notB1M, defM, nsubst, [nfit, allocM, fstore1], tmpId, xaAirOptLSrAcc(insts, i, nins, acc, chg, true), true);
        } else if (al_truthy(xaAirOptLValHasFixP(a0, valtbl, blocks))) {
          const ntag0 = mapPut(tag0M, d0, true);
          const ndef = mapPut(defM, d0, [sym("val-bits"), a0]);
          return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, ntag0, ci64M, cb1M, notB1M, ndef, subst, ext1, tmpId, accKeep, nchgKeep);
        } else {
          const ndef = mapPut(defM, d0, [sym("val-bits"), a0]);
          return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, tag0M, ci64M, cb1M, notB1M, ndef, subst, ext1, tmpId, accKeep, nchgKeep);
        }
      } else if (((c2 === 102n) && al_equal(opstr, "l.fix.word") && pairp(args))) {
        const a0 = nth(0n, args);
        const a0IsVar = al_eq(xaAirVOpTag(a0), sym("var"));
        const d = (al_truthy(a0IsVar) ? defM.get(xaAirVOpArg1(a0)) : null);
        if (((!(d === null)) &&
          al_eq(head(d), sym("val-bits")) &&
          al_truthy(xaAirOptLValHasFixP(nth(1n, d), valtbl, blocks)))) {
          const xOp = nth(1n, d);
          const cr = xaAirOptLCopyToOp(d0, xOp, "val", valtbl, tag0M, ci64M, defM, fit61M, subst);
          return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, nth(1n, cr), nth(2n, cr), cb1M, notB1M, nth(3n, cr), nth(0n, cr), ext1, tmpId, xaAirOptLSrAcc(insts, i, ins_2, acc, chg, true), true);
        } else if (al_truthy(xaAirOptLOpTag0P(a0, tag0M))) {
          const hasT0 = xaAirOptTagsHasP(attrs, "tag0");
          const nattrs = (al_truthy(hasT0) ? attrs : xaAirOptAttrsSet(attrs, "tag0", true));
          const nins = (al_truthy(hasT0) ? ins_2 : xaAirMkInst(dsts, op, args, facts, isrc, nattrs));
          const ndef = mapPut(defM, d0, [sym("fix-word"), a0]);
          return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, tag0M, ci64M, cb1M, notB1M, ndef, subst, ext1, tmpId, xaAirOptLSrAcc(insts, i, nins, acc, chg, (al_truthy(subChg_2) ? subChg_2 : al_bool((!al_truthy(hasT0))))), (al_truthy(nchgKeep) ? nchgKeep : al_bool((!al_truthy(hasT0)))));
        } else {
          const ndef = mapPut(defM, d0, [sym("fix-word"), a0]);
          return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, tag0M, ci64M, cb1M, notB1M, ndef, subst, ext1, tmpId, accKeep, nchgKeep);
        }
      } else if (((c2 === 97n) && al_equal(opstr, "l.alloc"))) {
        return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, tag0M, ci64M, cb1M, notB1M, defM, subst, [fit61M, mapPut(((allocM === null) ? new Map() : allocM), d0, true), fstore1], tmpId, accKeep, nchgKeep);
      } else if (((c2 === 116n) &&
        al_equal(opstr, "l.tag") &&
        pairp(args) &&
        pairp(tail(args)) &&
        al_eq(xaAirVOpTag(nth(1n, args)), sym("imm-i")))) {
        const ndef = mapPut(defM, d0, [sym("tag"), nth(0n, args), xaAirVOpArg1(nth(1n, args))]);
        return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, tag0M, ci64M, cb1M, notB1M, ndef, subst, ext1, tmpId, accKeep, nchgKeep);
      } else if (((c2 === 108n) &&
        al_equal(opstr, "l.load") &&
        (!(fstore1 === null)) &&
        al_equal(al_str(xaAirVDstType(head(dsts))), "f64") &&
        pairp(args))) {
        const fwd = xaAirOptLMatchF64Load(args, valtbl, defM, fstore1);
        if ((fwd === null)) {
          return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, tag0M, ci64M, cb1M, notB1M, defM, subst, ext1, tmpId, accKeep, nchgKeep);
        } else {
          const cr = xaAirOptLCopyToOp(d0, fwd, "f64", valtbl, tag0M, ci64M, defM, fit61M, subst);
          return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, nth(1n, cr), nth(2n, cr), cb1M, notB1M, nth(3n, cr), nth(0n, cr), ext1, tmpId, xaAirOptLSrAcc(insts, i, ins_2, acc, chg, true), true);
        }
      } else if (((c2 === 117n) &&
        al_equal(al_str(xaAirVDstType(head(dsts))), "i64") &&
        (al_equal(opstr, "l.udiv") || al_equal(opstr, "l.urem")) &&
        pairp(args) &&
        pairp(tail(args)) &&
        al_equal(al_str(xaAirVOpType(nth(0n, args), valtbl)), "i64"))) {
        const a0 = nth(0n, args);
        const a1 = nth(1n, args);
        const ca = xaAirOptLOpConstI64(a0, ci64M);
        const cb = xaAirOptLOpConstI64(a1, ci64M);
        const d = ((cb === null) ? null : tail(cb));
        const dOk = (
          al_bool((!(d === null))) &&
          (
            numberp(d) &&
            (al_bool((!f64p(d))) && (al_bool((d > 0n)) && al_bool((d < 18446744073709551616n))))
          )
        );
        const isRem = al_equal(opstr, "l.urem");
        if ((!al_truthy(dOk))) {
          return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, tag0M, ci64M, cb1M, notB1M, defM, subst, ext1, tmpId, accKeep, nchgKeep);
        } else if (((!(ca === null)) &&
          numberp(tail(ca)) &&
          (!f64p(tail(ca))) &&
          (xaAirOptU64Wrap(tail(ca)) >= 0n) &&
          (xaAirOptU64Wrap(tail(ca)) < 18446744073709551616n))) {
          const ua = xaAirOptU64Wrap(tail(ca));
          const urv = (al_truthy(isRem) ? al_mod(ua, d) : al_div(ua, d));
          const rv = xaAirOptI64Wrap(urv);
          const nins = xaAirMkInst(dsts, "l.add", [[sym("imm-i"), rv], [sym("imm-i"), 0n]], facts, isrc, attrs);
          const nsubst = mapPut(subst, d0, [sym("imm-i"), rv]);
          const nci64 = mapPut(ci64M, d0, rv);
          const ntag0 = ((al_mod(rv, 8n) === 0n) ? mapPut(tag0M, d0, true) : tag0M);
          const nfit = (al_truthy(xaAirLFixnumFits(rv)) ? mapPut(fit61M, d0, true) : fit61M);
          return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, ntag0, nci64, cb1M, notB1M, defM, nsubst, [nfit, allocM, fstore1], tmpId, xaAirOptLSrAcc(insts, i, nins, acc, chg, true), true);
        } else if ((d === 1n)) {
          if (al_truthy(isRem)) {
            const nins = xaAirMkInst(dsts, "l.add", [[sym("imm-i"), 0n], [sym("imm-i"), 0n]], facts, isrc, attrs);
            const nsubst = mapPut(subst, d0, [sym("imm-i"), 0n]);
            const nci64 = mapPut(ci64M, d0, 0n);
            const ntag0 = mapPut(tag0M, d0, true);
            const nfit = mapPut(fit61M, d0, true);
            return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, ntag0, nci64, cb1M, notB1M, defM, nsubst, [nfit, allocM, fstore1], tmpId, xaAirOptLSrAcc(insts, i, nins, acc, chg, true), true);
          } else {
            const nins = xaAirMkInst(dsts, "l.add", [a0, [sym("imm-i"), 0n]], facts, isrc, attrs);
            const cr = xaAirOptLCopyToOp(d0, a0, "i64", valtbl, tag0M, ci64M, defM, fit61M, subst);
            return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, nth(1n, cr), nth(2n, cr), cb1M, notB1M, nth(3n, cr), nth(0n, cr), [nth(4n, cr), allocM, fstore1], tmpId, xaAirOptLSrAcc(insts, i, nins, acc, chg, true), true);
          }
        } else {
          const acc0 = (al_truthy(chg) ? acc : xaAirOptGvnPrefix(insts, 0n, i, null));
          const sr = xaAirOptLEmitUdivremSr(isRem, dsts, a0, d, facts, isrc, attrs, valtbl, tmpId, acc0);
          return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, tag0M, ci64M, cb1M, notB1M, defM, subst, ext1, tail(sr), head(sr), true);
        }
      } else if (((c2 === 115n) &&
        al_equal(al_str(xaAirVDstType(head(dsts))), "i64") &&
        (al_equal(opstr, "l.sdiv") || al_equal(opstr, "l.srem")) &&
        pairp(args) &&
        pairp(tail(args)) &&
        al_equal(al_str(xaAirVOpType(nth(0n, args), valtbl)), "i64"))) {
        const a0 = nth(0n, args);
        const a1 = nth(1n, args);
        const ca = xaAirOptLOpConstI64(a0, ci64M);
        const cb = xaAirOptLOpConstI64(a1, ci64M);
        const d = ((cb === null) ? null : xaAirOptI64Wrap(tail(cb)));
        const dOk = (
          al_bool((!(d === null))) &&
          (
            numberp(d) &&
            (al_bool((!f64p(d))) && (al_bool((d > 0n)) && al_bool((d < 9223372036854775808n))))
          )
        );
        const isRem = al_equal(opstr, "l.srem");
        if ((!al_truthy(dOk))) {
          return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, tag0M, ci64M, cb1M, notB1M, defM, subst, ext1, tmpId, accKeep, nchgKeep);
        } else if (((!(ca === null)) && numberp(tail(ca)) && (!f64p(tail(ca))))) {
          const sa = xaAirOptI64Wrap(tail(ca));
          const rv = (al_truthy(isRem) ? xaAirOptTruncSrem(sa, d) : xaAirOptTruncSdiv(sa, d));
          const nins = xaAirMkInst(dsts, "l.add", [[sym("imm-i"), rv], [sym("imm-i"), 0n]], facts, isrc, attrs);
          const nsubst = mapPut(subst, d0, [sym("imm-i"), rv]);
          const nci64 = mapPut(ci64M, d0, rv);
          const ntag0 = ((al_mod(rv, 8n) === 0n) ? mapPut(tag0M, d0, true) : tag0M);
          const nfit = (al_truthy(xaAirLFixnumFits(rv)) ? mapPut(fit61M, d0, true) : fit61M);
          return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, ntag0, nci64, cb1M, notB1M, defM, nsubst, [nfit, allocM, fstore1], tmpId, xaAirOptLSrAcc(insts, i, nins, acc, chg, true), true);
        } else if ((d === 1n)) {
          if (al_truthy(isRem)) {
            const nins = xaAirMkInst(dsts, "l.add", [[sym("imm-i"), 0n], [sym("imm-i"), 0n]], facts, isrc, attrs);
            const nsubst = mapPut(subst, d0, [sym("imm-i"), 0n]);
            const nci64 = mapPut(ci64M, d0, 0n);
            const ntag0 = mapPut(tag0M, d0, true);
            const nfit = mapPut(fit61M, d0, true);
            return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, ntag0, nci64, cb1M, notB1M, defM, nsubst, [nfit, allocM, fstore1], tmpId, xaAirOptLSrAcc(insts, i, nins, acc, chg, true), true);
          } else {
            const nins = xaAirMkInst(dsts, "l.add", [a0, [sym("imm-i"), 0n]], facts, isrc, attrs);
            const cr = xaAirOptLCopyToOp(d0, a0, "i64", valtbl, tag0M, ci64M, defM, fit61M, subst);
            return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, nth(1n, cr), nth(2n, cr), cb1M, notB1M, nth(3n, cr), nth(0n, cr), [nth(4n, cr), allocM, fstore1], tmpId, xaAirOptLSrAcc(insts, i, nins, acc, chg, true), true);
          }
        } else {
          const acc0 = (al_truthy(chg) ? acc : xaAirOptGvnPrefix(insts, 0n, i, null));
          const sr = xaAirOptLEmitSdivremSr(isRem, dsts, a0, d, facts, isrc, attrs, valtbl, tmpId, acc0);
          return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, tag0M, ci64M, cb1M, notB1M, defM, subst, ext1, tail(sr), head(sr), true);
        }
      } else if ((al_equal(al_str(xaAirVDstType(head(dsts))), "i64") &&
        pairp(args) &&
        pairp(tail(args)) &&
        al_truthy(xaAirOptLBinOpP(opstr)))) {
        const a0 = nth(0n, args);
        const a1 = nth(1n, args);
        const ca = xaAirOptLOpConstI64(a0, ci64M);
        const cb = xaAirOptLOpConstI64(a1, ci64M);
        const cfold = (((!(ca === null)) && (!(cb === null))) ? xaAirOptLEvalBin(opstr, tail(ca), tail(cb)) : null);
        const addRe = (
          ((cfold === null) && (al_equal(opstr, "l.add") || al_equal(opstr, "l.sub")))
            ? xaAirOptLMatchAddImm(opstr, a0, a1, ca, cb, defM)
            : null
        );
        if ((!(cfold === null))) {
          const rv = tail(cfold);
          const nins = xaAirMkInst(dsts, "l.add", [[sym("imm-i"), rv], [sym("imm-i"), 0n]], facts, isrc, attrs);
          const nsubst = mapPut(subst, d0, [sym("imm-i"), rv]);
          const nci64 = mapPut(ci64M, d0, rv);
          const ntag0 = ((al_mod(rv, 8n) === 0n) ? mapPut(tag0M, d0, true) : tag0M);
          const nfit = (al_truthy(xaAirLFixnumFits(rv)) ? mapPut(fit61M, d0, true) : fit61M);
          return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, ntag0, nci64, cb1M, notB1M, defM, nsubst, [nfit, allocM, fstore1], tmpId, xaAirOptLSrAcc(insts, i, nins, acc, chg, true), true);
        } else if (((al_equal(opstr, "l.mul") &&
            (((!(ca === null)) && (tail(ca) === 0n)) || ((!(cb === null)) && (tail(cb) === 0n)))) ||
          (al_equal(opstr, "l.and") &&
            (((!(ca === null)) && (tail(ca) === 0n)) || ((!(cb === null)) && (tail(cb) === 0n)))) ||
          ((al_equal(opstr, "l.sub") || al_equal(opstr, "l.xor")) &&
            al_eq(xaAirVOpTag(a0), sym("var")) &&
            al_eq(xaAirVOpTag(a1), sym("var")) &&
            al_equal(xaAirVOpArg1(a0), xaAirVOpArg1(a1))))) {
          const nins = xaAirMkInst(dsts, "l.add", [[sym("imm-i"), 0n], [sym("imm-i"), 0n]], facts, isrc, attrs);
          const nsubst = mapPut(subst, d0, [sym("imm-i"), 0n]);
          const nci64 = mapPut(ci64M, d0, 0n);
          const ntag0 = mapPut(tag0M, d0, true);
          const nfit = mapPut(fit61M, d0, true);
          return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, ntag0, nci64, cb1M, notB1M, defM, nsubst, [nfit, allocM, fstore1], tmpId, xaAirOptLSrAcc(insts, i, nins, acc, chg, true), true);
        } else if ((((al_equal(opstr, "l.add") ||
              al_equal(opstr, "l.sub") ||
              al_equal(opstr, "l.or") ||
              al_equal(opstr, "l.xor")) &&
            (!(cb === null)) &&
            (tail(cb) === 0n)) ||
          ((al_equal(opstr, "l.shl") || al_equal(opstr, "l.sar") || al_equal(opstr, "l.shr")) &&
            (!(cb === null)) &&
            al_truthy(xaAirLFixnumFits(tail(cb))) &&
            ((tail(cb) & 63n) === 0n)) ||
          (al_equal(opstr, "l.mul") && (!(cb === null)) && (tail(cb) === 1n)) ||
          (al_equal(opstr, "l.and") && (!(cb === null)) && (tail(cb) === -1n)) ||
          ((al_equal(opstr, "l.and") || al_equal(opstr, "l.or")) &&
            al_eq(xaAirVOpTag(a0), sym("var")) &&
            al_eq(xaAirVOpTag(a1), sym("var")) &&
            al_equal(xaAirVOpArg1(a0), xaAirVOpArg1(a1))))) {
          const cr = xaAirOptLCopyToOp(d0, a0, "i64", valtbl, tag0M, ci64M, defM, fit61M, subst);
          return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, nth(1n, cr), nth(2n, cr), cb1M, notB1M, nth(3n, cr), nth(0n, cr), [nth(4n, cr), allocM, fstore1], tmpId, xaAirOptLSrAcc(insts, i, ins_2, acc, chg, true), true);
        } else if ((((al_equal(opstr, "l.add") || al_equal(opstr, "l.or") || al_equal(opstr, "l.xor")) &&
            (!(ca === null)) &&
            (tail(ca) === 0n)) ||
          (al_equal(opstr, "l.mul") && (!(ca === null)) && (tail(ca) === 1n)) ||
          (al_equal(opstr, "l.and") && (!(ca === null)) && (tail(ca) === -1n)))) {
          const cr = xaAirOptLCopyToOp(d0, a1, "i64", valtbl, tag0M, ci64M, defM, fit61M, subst);
          return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, nth(1n, cr), nth(2n, cr), cb1M, notB1M, nth(3n, cr), nth(0n, cr), [nth(4n, cr), allocM, fstore1], tmpId, xaAirOptLSrAcc(insts, i, ins_2, acc, chg, true), true);
        } else if ((!(addRe === null))) {
          const xOp = nth(0n, addRe);
          const comb = nth(1n, addRe);
          if ((comb === 0n)) {
            const cr = xaAirOptLCopyToOp(d0, xOp, "i64", valtbl, tag0M, ci64M, defM, fit61M, subst);
            return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, nth(1n, cr), nth(2n, cr), cb1M, notB1M, nth(3n, cr), nth(0n, cr), [nth(4n, cr), allocM, fstore1], tmpId, xaAirOptLSrAcc(insts, i, ins_2, acc, chg, true), true);
          } else {
            const useSub = (al_bool((comb < 0n)) && al_bool((comb >= -2147483647n)));
            const nins = (
              al_truthy(useSub)
                ? xaAirMkInst(dsts, "l.sub", [xOp, [sym("imm-i"), (0n - comb)]], facts, isrc, attrs)
                : xaAirMkInst(dsts, "l.add", [xOp, [sym("imm-i"), comb]], facts, isrc, attrs)
            );
            const isT0 = (al_truthy(xaAirOptLOpTag0P(xOp, tag0M)) ? al_bool((al_mod(comb, 8n) === 0n)) : null);
            const ntag0 = (al_truthy(isT0) ? mapPut(tag0M, d0, true) : tag0M);
            const ndef = mapPut(defM, d0, [sym("add-imm"), xOp, comb]);
            return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, ntag0, ci64M, cb1M, notB1M, ndef, subst, ext1, tmpId, xaAirOptLSrAcc(insts, i, nins, acc, chg, true), true);
          }
        } else if ((al_equal(opstr, "l.and") &&
          (((!(cb === null)) && (tail(cb) === 7n) && (!(xaAirOptLMatchTagValbits(a0, defM) === null))) ||
            ((!(ca === null)) && (tail(ca) === 7n) && (!(xaAirOptLMatchTagValbits(a1, defM) === null)))))) {
          const tv = (
            ((!(cb === null)) && (tail(cb) === 7n))
              ? xaAirOptLMatchTagValbits(a0, defM)
              : xaAirOptLMatchTagValbits(a1, defM)
          );
          const rv = tail(tv);
          const nins = xaAirMkInst(dsts, "l.add", [[sym("imm-i"), rv], [sym("imm-i"), 0n]], facts, isrc, attrs);
          const nsubst = mapPut(subst, d0, [sym("imm-i"), rv]);
          const nci64 = mapPut(ci64M, d0, rv);
          const nfit = mapPut(fit61M, d0, true);
          return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, tag0M, nci64, cb1M, notB1M, defM, nsubst, [nfit, allocM, fstore1], tmpId, xaAirOptLSrAcc(insts, i, nins, acc, chg, true), true);
        } else if ((al_equal(opstr, "l.and") &&
          (((!(cb === null)) &&
              (tail(cb) >= 0n) &&
              (tail(cb) <= 7n) &&
              al_truthy(xaAirOptLOpTag0P(a0, tag0M))) ||
            ((!(ca === null)) &&
              (tail(ca) >= 0n) &&
              (tail(ca) <= 7n) &&
              al_truthy(xaAirOptLOpTag0P(a1, tag0M)))))) {
          const nins = xaAirMkInst(dsts, "l.add", [[sym("imm-i"), 0n], [sym("imm-i"), 0n]], facts, isrc, attrs);
          const nsubst = mapPut(subst, d0, [sym("imm-i"), 0n]);
          const nci64 = mapPut(ci64M, d0, 0n);
          const ntag0 = mapPut(tag0M, d0, true);
          const nfit = mapPut(fit61M, d0, true);
          return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, ntag0, nci64, cb1M, notB1M, defM, nsubst, [nfit, allocM, fstore1], tmpId, xaAirOptLSrAcc(insts, i, nins, acc, chg, true), true);
        } else if ((al_equal(opstr, "l.sar") &&
          (!(cb === null)) &&
          (tail(cb) === 3n) &&
          al_eq(xaAirVOpTag(a0), sym("var")) &&
          al_truthy((() => {
            const da0 = defM.get(xaAirVOpArg1(a0));
            return (
              (!(da0 === null))
                ? (
                  al_eq(head(da0), sym("shl"))
                    ? ((nth(2n, da0) === 3n) ? xaAirOptLOpFit61P(nth(1n, da0), fit61M, valtbl) : null)
                    : null
                )
                : null
            );
          })()))) {
          const xOp = nth(1n, defM.get(xaAirVOpArg1(a0)));
          const cr = xaAirOptLCopyToOp(d0, xOp, "i64", valtbl, tag0M, ci64M, defM, fit61M, subst);
          return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, nth(1n, cr), nth(2n, cr), cb1M, notB1M, nth(3n, cr), nth(0n, cr), [nth(4n, cr), allocM, fstore1], tmpId, xaAirOptLSrAcc(insts, i, ins_2, acc, chg, true), true);
        } else if ((al_equal(opstr, "l.mul") &&
          (((!(cb === null)) && (xaAirOptPow2Exp(tail(cb)) >= 1n)) ||
            ((!(ca === null)) && (xaAirOptPow2Exp(tail(ca)) >= 1n))))) {
          const rightP = (al_bool((!(cb === null))) && al_bool((xaAirOptPow2Exp(tail(cb)) >= 1n)));
          const xOp = (al_truthy(rightP) ? a0 : a1);
          const k = xaAirOptPow2Exp((al_truthy(rightP) ? tail(cb) : tail(ca)));
          const nins = xaAirMkInst(dsts, "l.shl", [xOp, [sym("imm-i"), k]], facts, isrc, attrs);
          const isT0 = ((k >= 3n) ? true : xaAirOptLOpTag0P(xOp, tag0M));
          const ntag0 = (al_truthy(isT0) ? mapPut(tag0M, d0, true) : tag0M);
          const ndef = mapPut(defM, d0, [sym("shl"), xOp, k]);
          return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, ntag0, ci64M, cb1M, notB1M, ndef, subst, ext1, tmpId, xaAirOptLSrAcc(insts, i, nins, acc, chg, true), true);
        } else {
          const isT0 = (al_equal(opstr, "l.shl") ? al_or(
            (
              (!(cb === null))
                ? (al_truthy(xaAirLFixnumFits(tail(cb))) ? al_bool(((tail(cb) & 63n) >= 3n)) : null)
                : null
            ),
            () => xaAirOptLOpTag0P(a0, tag0M)
          ) : (al_equal(opstr, "l.mul") ? al_or(xaAirOptLOpTag0P(a0, tag0M), () => xaAirOptLOpTag0P(a1, tag0M)) : (al_equal(opstr, "l.and") ? (
            ((!(ca === null)) && (al_mod(tail(ca), 8n) === 0n))
              ? true
              : (
                ((!(cb === null)) && (al_mod(tail(cb), 8n) === 0n))
                  ? true
                  : (al_truthy(xaAirOptLOpTag0P(a0, tag0M)) ? xaAirOptLOpTag0P(a1, tag0M) : null)
              )
          ) : ((al_equal(opstr, "l.add") ||
            al_equal(opstr, "l.sub") ||
            al_equal(opstr, "l.or") ||
            al_equal(opstr, "l.xor")) ? (al_truthy(xaAirOptLOpTag0P(a0, tag0M)) ? xaAirOptLOpTag0P(a1, tag0M) : null) : null))));
          const ntag0 = (al_truthy(isT0) ? mapPut(tag0M, d0, true) : tag0M);
          const ndef = ((al_equal(opstr, "l.shl") && (!(cb === null)) && al_truthy(xaAirLFixnumFits(tail(cb)))) ? mapPut(defM, d0, [sym("shl"), a0, (tail(cb) & 63n)]) : ((al_equal(opstr, "l.add") &&
            al_eq(xaAirVOpTag(a0), sym("var")) &&
            (!(cb === null)) &&
            numberp(tail(cb)) &&
            (!f64p(tail(cb))) &&
            al_equal(al_str(xaAirVOpType(a0, valtbl)), "i64")) ? mapPut(defM, d0, [sym("add-imm"), a0, tail(cb)]) : ((al_equal(opstr, "l.add") &&
            al_eq(xaAirVOpTag(a1), sym("var")) &&
            (!(ca === null)) &&
            numberp(tail(ca)) &&
            (!f64p(tail(ca))) &&
            al_equal(al_str(xaAirVOpType(a1, valtbl)), "i64")) ? mapPut(defM, d0, [sym("add-imm"), a1, tail(ca)]) : ((al_equal(opstr, "l.sub") &&
            al_eq(xaAirVOpTag(a0), sym("var")) &&
            (!(cb === null)) &&
            numberp(tail(cb)) &&
            (!f64p(tail(cb))) &&
            al_equal(al_str(xaAirVOpType(a0, valtbl)), "i64")) ? mapPut(defM, d0, [sym("add-imm"), a0, (0n - tail(cb))]) : defM))));
          const isF61 = (al_equal(opstr, "l.sar") ? (
            (!(cb === null))
              ? (al_truthy(xaAirLFixnumFits(tail(cb))) ? al_bool(((tail(cb) & 63n) >= 3n)) : null)
              : null
          ) : (al_equal(opstr, "l.shr") ? (
            (!(cb === null))
              ? (al_truthy(xaAirLFixnumFits(tail(cb))) ? al_bool(((tail(cb) & 63n) >= 4n)) : null)
              : null
          ) : (al_equal(opstr, "l.and") ? (
            ((!(ca === null)) && (tail(ca) >= 0n) && (tail(ca) <= 1152921504606846975n))
              ? true
              : (
                ((!(cb === null)) && (tail(cb) >= 0n) && (tail(cb) <= 1152921504606846975n))
                  ? true
                  : (
                    al_truthy(xaAirOptLOpFit61P(a0, fit61M, valtbl))
                      ? xaAirOptLOpFit61P(a1, fit61M, valtbl)
                      : null
                  )
              )
          ) : ((al_equal(opstr, "l.or") || al_equal(opstr, "l.xor")) ? (
            al_truthy(xaAirOptLOpFit61P(a0, fit61M, valtbl))
              ? xaAirOptLOpFit61P(a1, fit61M, valtbl)
              : null
          ) : null))));
          const nfit = (al_truthy(isF61) ? mapPut(fit61M, d0, true) : fit61M);
          const next = (al_eq(nfit, fit61M) ? ext1 : [nfit, allocM, fstore1]);
          return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, ntag0, ci64M, cb1M, notB1M, ndef, subst, next, tmpId, accKeep, nchgKeep);
        }
      } else if (((al_equal(opstr, "l.add.ovf") || al_equal(opstr, "l.sub.ovf") || al_equal(opstr, "l.mul.ovf")) &&
        pairp(args) &&
        pairp(tail(args)))) {
        const t0A = xaAirOptLOpTag0P(nth(0n, args), tag0M);
        const t0B = xaAirOptLOpTag0P(nth(1n, args), tag0M);
        const isT0 = (al_equal(opstr, "l.mul.ovf") ? (al_truthy(t0A) ? t0A : t0B) : (al_truthy(t0A) ? t0B : null));
        const ntag0 = (al_truthy(isT0) ? mapPut(tag0M, d0, true) : tag0M);
        return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, ntag0, ci64M, cb1M, notB1M, defM, subst, ext1, tmpId, accKeep, nchgKeep);
      } else if ((pairp(args) && pairp(tail(args)) && al_truthy(xaAirOptLCmpOpP(opstr)))) {
        const a0 = nth(0n, args);
        const a1 = nth(1n, args);
        const ca = xaAirOptLOpConstI64(a0, ci64M);
        const cb = xaAirOptLOpConstI64(a1, ci64M);
        const res = ((al_eq(xaAirVOpTag(a0), sym("var")) &&
          al_eq(xaAirVOpTag(a1), sym("var")) &&
          al_equal(xaAirVOpArg1(a0), xaAirVOpArg1(a1))) ? xaAirOptLSameCmpTruth(opstr) : (((!(ca === null)) &&
          (!(cb === null)) &&
          al_truthy(xaAirLFixnumFits(tail(ca))) &&
          al_truthy(xaAirLFixnumFits(tail(cb)))) ? xaAirOptLEvalCmp(opstr, tail(ca), tail(cb)) : null));
        if ((!(res === null))) {
          const truth = tail(res);
          const nins = xaAirOptLB1FoldInst(dsts, isrc, attrs, truth);
          return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, tag0M, ci64M, mapPut(cb1M, d0, (al_truthy(truth) ? sym("true") : sym("false"))), notB1M, defM, subst, ext1, tmpId, xaAirOptLSrAcc(insts, i, nins, acc, chg, true), true);
        } else {
          const zb = xaAirOptLMatchZextB1(opstr, a0, a1, ca, cb, defM);
          const eq7v = ((zb === null) ? xaAirOptMatchEq7Var(opstr, args) : null);
          const vb = ((eq7v === null) ? null : defM.get(eq7v));
          const selOp = (
            ((!(vb === null)) &&
              al_eq(head(vb), sym("val-bits")) &&
              al_eq(xaAirVOpTag(nth(1n, vb)), sym("var")))
              ? defM.get(xaAirVOpArg1(nth(1n, vb)))
              : null
          );
          if ((pairp(zb) && al_truthy(tail(zb)))) {
            return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, tag0M, ci64M, cb1M, notB1M, defM, mapPut(subst, d0, head(zb)), ext1, tmpId, xaAirOptLSrAcc(insts, i, ins_2, acc, chg, true), true);
          } else if (pairp(zb)) {
            return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, tag0M, ci64M, cb1M, mapPut(notB1M, d0, head(zb)), defM, subst, ext1, tmpId, accKeep, nchgKeep);
          } else if (((!(selOp === null)) &&
            al_eq(head(selOp), sym("select-bool")) &&
            al_eq(xaAirVOpTag(nth(1n, selOp)), sym("var")))) {
            const flagOp = nth(1n, selOp);
            const tIsNil = nth(2n, selOp);
            const isEq = al_equal(opstr, "l.eq");
            if (al_eq(isEq, tIsNil)) {
              const cr = xaAirOptLCopyToOp(d0, flagOp, "b1", valtbl, tag0M, ci64M, defM, fit61M, subst);
              return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, nth(1n, cr), nth(2n, cr), cb1M, notB1M, nth(3n, cr), nth(0n, cr), ext1, tmpId, xaAirOptLSrAcc(insts, i, ins_2, acc, chg, true), true);
            } else {
              return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, tag0M, ci64M, cb1M, mapPut(notB1M, d0, flagOp), defM, subst, ext1, tmpId, accKeep, nchgKeep);
            }
          } else {
            return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, tag0M, ci64M, cb1M, notB1M, defM, subst, ext1, tmpId, accKeep, nchgKeep);
          }
        }
      } else if (((c2 === 115n) &&
        al_equal(opstr, "l.select") &&
        pairp(args) &&
        pairp(tail(args)) &&
        pairp(tail(tail(args))))) {
        const cOp = nth(0n, args);
        const cv = (al_eq(xaAirVOpTag(cOp), sym("var")) ? cb1M.get(xaAirVOpArg1(cOp)) : null);
        if ((!(cv === null))) {
          const arm = (al_eq(cv, sym("true")) ? nth(1n, args) : nth(2n, args));
          const cr = xaAirOptLCopyToOp(d0, arm, al_str(xaAirVDstType(head(dsts))), valtbl, tag0M, ci64M, defM, fit61M, subst);
          return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, nth(1n, cr), nth(2n, cr), cb1M, notB1M, nth(3n, cr), nth(0n, cr), [nth(4n, cr), allocM, fstore1], tmpId, xaAirOptLSrAcc(insts, i, ins_2, acc, chg, true), true);
        } else {
          const tk = xaAirOptValKind(nth(1n, args), defM);
          const fk = xaAirOptValKind(nth(2n, args), defM);
          const ndef = (
            ((!(tk === null)) && (!(fk === null)) && (!(al_eq(tk, fk))))
              ? mapPut(defM, d0, [sym("select-bool"), cOp, al_eq(tk, sym("k-nil"))])
              : defM
          );
          const nfit = (
            (al_equal(al_str(xaAirVDstType(head(dsts))), "i64") &&
              al_truthy(xaAirOptLOpFit61P(nth(1n, args), fit61M, valtbl)) &&
              al_truthy(xaAirOptLOpFit61P(nth(2n, args), fit61M, valtbl)))
              ? mapPut(fit61M, d0, true)
              : fit61M
          );
          const next = (al_eq(nfit, fit61M) ? ext1 : [nfit, allocM, fstore1]);
          return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, tag0M, ci64M, cb1M, notB1M, ndef, subst, next, tmpId, accKeep, nchgKeep);
        }
      } else if (((c2 === 122n) &&
        al_equal(opstr, "l.zext") &&
        al_equal(al_str(xaAirVDstType(head(dsts))), "i64") &&
        pairp(args))) {
        const sOp = (al_eq(xaAirVOpTag(head(args)), sym("imm-type")) ? nth(1n, args) : head(args));
        const cv = (
          ((!(sOp === null)) && al_eq(xaAirVOpTag(sOp), sym("var")))
            ? cb1M.get(xaAirVOpArg1(sOp))
            : null
        );
        if ((cv === null)) {
          const sty = ((sOp === null) ? null : al_str(xaAirVOpType(sOp, valtbl)));
          const isSmall = (al_equal(sty, "b1") || (al_equal(sty, "i8") || (al_equal(sty, "i16") || al_equal(sty, "i32"))));
          const nfit = (al_truthy(isSmall) ? mapPut(fit61M, d0, true) : fit61M);
          const ndef = (
            (al_equal(sty, "b1") && al_eq(xaAirVOpTag(sOp), sym("var")))
              ? mapPut(defM, d0, [sym("zext-b1"), sOp])
              : defM
          );
          const next = (al_eq(nfit, fit61M) ? ext1 : [nfit, allocM, fstore1]);
          return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, tag0M, ci64M, cb1M, notB1M, ndef, subst, next, tmpId, accKeep, nchgKeep);
        } else {
          const rv = (al_eq(cv, sym("true")) ? 1n : 0n);
          const nins = xaAirMkInst(dsts, "l.add", [[sym("imm-i"), rv], [sym("imm-i"), 0n]], facts, isrc, attrs);
          const nsubst = mapPut(subst, d0, [sym("imm-i"), rv]);
          const nci64 = mapPut(ci64M, d0, rv);
          const nfit = mapPut(fit61M, d0, true);
          return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, tag0M, nci64, cb1M, notB1M, defM, nsubst, [nfit, allocM, fstore1], tmpId, xaAirOptLSrAcc(insts, i, nins, acc, chg, true), true);
        }
      } else if (((c2 === 115n) &&
        al_equal(opstr, "l.sext") &&
        al_equal(al_str(xaAirVDstType(head(dsts))), "i64") &&
        pairp(args))) {
        const sOp = (al_eq(xaAirVOpTag(head(args)), sym("imm-type")) ? nth(1n, args) : head(args));
        const sty = ((sOp === null) ? null : al_str(xaAirVOpType(sOp, valtbl)));
        const isSmall = (al_equal(sty, "i8") || (al_equal(sty, "i16") || al_equal(sty, "i32")));
        const nfit = (al_truthy(isSmall) ? mapPut(fit61M, d0, true) : fit61M);
        const next = (al_eq(nfit, fit61M) ? ext1 : [nfit, allocM, fstore1]);
        return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, tag0M, ci64M, cb1M, notB1M, defM, subst, next, tmpId, accKeep, nchgKeep);
      } else {
        return xaAirOptLSrInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, tag0M, ci64M, cb1M, notB1M, defM, subst, ext1, tmpId, accKeep, nchgKeep);
      }
    }
  }
}

/** Inverts br targets when branching on a tracked negated b1, then folds constant branches into jumps. */
export function xaAirOptLSrTerm(term: unknown, notB1M: unknown, cb1M: unknown): unknown {
  const t1 = (
    ((!(term === null)) && al_equal(al_str(xaAirTermOp(term)), "br") && (al_len(notB1M) > 0n))
      ? (() => {
        const args = xaAirTermArgs(term);
        const cOp = nth(0n, args);
        if (al_eq(xaAirVOpTag(cOp), sym("var"))) {
          const origC = notB1M.get(xaAirVOpArg1(cOp));
          if ((origC === null)) {
            return term;
          } else {
            return xaAirMkTerm("br", [origC, nth(2n, args), nth(1n, args)], xaAirTermSrc(term), xaAirTermAttrs(term));
          }
        } else {
          return term;
        }
      })()
      : term
  );
  return xaAirOptCfoldTerm(t1, cb1M);
}

/** Drives AIR-L strength reduction across blocks in RPO order while keeping alloc/fstore tracking block-local. */
export function xaAirOptLSrRpoLoop(rpo: unknown, blocks: unknown, valtbl: unknown, tag0M: unknown, ci64M: unknown, cb1M: unknown, notB1M: unknown, defM: unknown, fit61M: unknown, subst: unknown, tmpId: unknown, blksM: unknown, cfgChg: unknown, hasHcase: unknown): unknown {
  if ((rpo === null)) {
    return [subst, blksM, cfgChg, hasHcase];
  } else {
    const b = head(rpo);
    const blk = al_vec_ref(blocks, b);
    const ba = (pairp(blk) ? tail(blk) : null);
    const bb = (pairp(ba) ? tail(ba) : null);
    const bname = (pairp(bb) ? head(bb) : null);
    const bc = (pairp(bb) ? tail(bb) : null);
    const bparams = (pairp(bc) ? head(bc) : null);
    const bd = (pairp(bc) ? tail(bc) : null);
    const insts = (pairp(bd) ? head(bd) : null);
    const be = (pairp(bd) ? tail(bd) : null);
    const origTerm = (pairp(be) ? head(be) : null);
    const bf = (pairp(be) ? tail(be) : null);
    const battrs = (pairp(bf) ? head(bf) : null);
    const ir = xaAirOptLSrInsts(insts, 0n, al_len(insts), valtbl, blocks, tag0M, ci64M, cb1M, notB1M, defM, subst, [fit61M, null, null], tmpId, null, null);
    const ir1 = tail(ir);
    const nt0 = head(ir1);
    const ir2 = tail(ir1);
    const nci = head(ir2);
    const ir3 = tail(ir2);
    const ncb1 = head(ir3);
    const ir4 = tail(ir3);
    const nnotb1 = head(ir4);
    const ir5 = tail(ir4);
    const ndef = head(ir5);
    const ir6 = tail(ir5);
    const nsubst = head(ir6);
    const ir7 = tail(ir6);
    const nfit = head(ir7);
    const ir8 = tail(ir7);
    const ntmp = head(ir8);
    const ir9 = tail(ir8);
    const ichg = head(ir9);
    const nhcase = (al_truthy(hasHcase) ? hasHcase : head(tail(ir9)));
    const term0 = ((al_len(nsubst) === 0n) ? origTerm : xaAirOptSubstTerm(origTerm, nsubst));
    const nterm = xaAirOptLSrTerm(term0, nnotb1, ncb1);
    const tchg = al_bool((!(al_eq(nterm, term0))));
    const bchg = (al_truthy(ichg) ? ichg : al_bool((!(al_eq(nterm, origTerm)))));
    const nblksM = (
      al_truthy(bchg)
        ? mapPut(blksM, b, xaAirMkBlk(b, bname, bparams, nth(0n, ir), nterm, battrs))
        : blksM
    );
    return xaAirOptLSrRpoLoop(tail(rpo), blocks, valtbl, nt0, nci, ncb1, nnotb1, ndef, nfit, nsubst, ntmp, nblksM, (al_truthy(cfgChg) ? cfgChg : tchg), nhcase);
  }
}

/**
 * Runs AIR-L strength reduction with a precomputed has-hnd flag so RPO avoids re-scanning handler attrs.
 * Returns (blocks changed rpo-pair has-hcase).
 */
export function xaAirOptLSrWithRpoOpt(blocks: unknown, valtbl: unknown, blkidx: unknown, hasHnd: unknown): unknown {
  const nb = al_len(blocks);
  if ((nb <= 0n)) {
    return [blocks, null, null, null];
  } else {
    const rpoPair = (
      (nb === 1n)
        ? cons([0n], mapPut(new Map(), 0n, 0n))
        : xaAirOptBlksRpoOpt(blocks, blkidx, hasHnd)
    );
    const rpo = head(rpoPair);
    const rr = xaAirOptLSrRpoLoop(rpo, blocks, valtbl, new Map(), new Map(), new Map(), new Map(), new Map(), new Map(), new Map(), 0n, new Map(), null, null);
    const subst = nth(0n, rr);
    const blksM = nth(1n, rr);
    const cfgChg = nth(2n, rr);
    const hasHcase = nth(3n, rr);
    if (((al_len(blksM) === 0n) && (al_len(subst) === 0n))) {
      return [blocks, null, rpoPair, hasHcase];
    } else {
      const blks0 = ((al_len(blksM) === 0n) ? blocks : xaAirOptHMergeBlks(blocks, 0n, nb, blksM, null));
      const allVis = al_bool((xaAirOptRnCount(tail(rpoPair)) === nb));
      const blks1 = (
        ((al_len(subst) === 0n) || al_truthy(allVis))
          ? blks0
          : xaAirOptApplySubstBlks(blks0, 0n, al_len(blks0), subst, null)
      );
      return [blks1, true, (al_truthy(cfgChg) ? null : rpoPair), hasHcase];
    }
  }
}

/** Runs AIR-L strength reduction over a block vector, merges edited blocks, and applies deferred substitutions. */
export function xaAirOptLSrWithRpo(blocks: unknown, valtbl: unknown, blkidx: unknown): unknown {
  const nb = al_len(blocks);
  return xaAirOptLSrWithRpoOpt(blocks, valtbl, blkidx, ((nb <= 1n) ? null : xaAirOptHasHandlerP(blocks, 0n, nb)));
}

/** Runs AIR-L strength reduction and algebraic simplification over raw block arrays, returning `(blocks . changed-p)`. */
export function xaAirOptLSrCore(blocks: unknown, valtbl: unknown, blkidx: unknown): unknown {
  const sr = xaAirOptLSrWithRpo(blocks, valtbl, blkidx);
  return cons(nth(0n, sr), nth(1n, sr));
}

/** Standalone AIR-L strength-reduction and algebraic-simplification pass on a function. */
export function xaAirOptLSr(fn: unknown): unknown {
  const sr = xaAirOptLSrCore(xaAirFnBlocks(fn), xaAirFnValtbl(fn), xaAirFnBlkidx(fn));
  if ((tail(sr) === null)) {
    return fn;
  } else {
    return xaAirOptRebuildFn(fn, head(sr));
  }
}

/**
 * Allocation Coalescing (straight-line barrier-free runs, total <= YOUNG_MAX=32768)
 * Extracts the constant 8-byte-aligned size (8..YOUNG_MAX) of an l.alloc eligible for coalescing, or -1.
 */
export function xaAirOptLConstAllocSize(ins: unknown): unknown {
  const op = xaAirInstOp(ins);
  if (al_equal((stringp(op) ? op : al_str(op)), "l.alloc")) {
    const args = xaAirInstArgs(ins);
    if ((pairp(args) &&
      pairp(tail(args)) &&
      al_eq(xaAirVOpTag(nth(0n, args)), sym("imm-i")) &&
      al_eq(xaAirVOpTag(nth(1n, args)), sym("imm-i")))) {
      const sz = xaAirVOpArg1(nth(0n, args));
      if (((sz >= 8n) && (sz <= xaAirYoungMax()) && (al_mod(sz, 8n) === 0n))) {
        return sz;
      } else {
        return -1n;
      }
    } else {
      return -1n;
    }
  } else {
    return -1n;
  }
}

/** Identifies instructions that may GC, trap, call, or write-barrier, terminating an allocation-coalescing run. */
export function xaAirOptLCoalesceBarrierP(ins: unknown): unknown {
  const op = xaAirInstOp(ins);
  const opstr = al_str(op);
  const info = xaAirOpInfo(op);
  if ((info === null)) {
    return true;
  } else {
    const flags = xaAirVOpFlags(info);
    const eff = xaAirOptInstEffWithInfo(ins, info);
    return (
      (!((eff & 508n) === 0n))
        ? true
        : (
          (!((flags & 1001n) === 0n))
            ? true
            : al_or(
              xaAirVAnyCallOpP(opstr),
              () => (
                al_equal(opstr, "h.mv.call") ||
                (
                  al_equal(opstr, "l.alloc") ||
                  (
                    al_equal(opstr, "l.alloc.fill") ||
                    (
                      al_equal(opstr, "l.store.wb") ||
                      (
                        al_equal(opstr, "l.memcpy") ||
                        (
                          al_equal(opstr, "l.memset") ||
                          (
                            al_equal(opstr, "l.tc.store") ||
                            (
                              al_equal(opstr, "l.sys") ||
                              (
                                al_equal(opstr, "h.arena.enter") ||
                                (
                                  al_equal(opstr, "h.arena.exit") ||
                                  (
                                    al_equal(opstr, "h.catch.enter") ||
                                    (al_equal(opstr, "h.catch.exit") || al_equal(opstr, "h.fuel"))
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
    );
  }
}

/** Strips prior alloc-batch-total and alloc-batch-member attributes so coalescing annotation stays idempotent. */
export function xaAirOptLStripBatchAttrs(attrs: unknown): unknown {
  return xaAirOptAttrsDel(xaAirOptAttrsDel(attrs, "alloc-batch-total"), "alloc-batch-member");
}

/** Clears stale allocation-coalescing attributes from an l.alloc instruction before re-marking. */
export function xaAirOptLClearBatchInst(ins: unknown): unknown {
  if (al_equal(al_str(xaAirInstOp(ins)), "l.alloc")) {
    return xaAirMkInst(
      xaAirInstDsts(ins),
      xaAirInstOp(ins),
      xaAirInstArgs(ins),
      xaAirInstFacts(ins),
      xaAirInstSrc(ins),
      xaAirOptLStripBatchAttrs(xaAirInstAttrs(ins))
    );
  } else {
    return ins;
  }
}

/** Rewrites a block's instructions to stamp coalesced l.alloc leaders with alloc-batch-total and followers with alloc-batch-member. */
export function xaAirOptLMarkBatchInsts(insts: unknown, i: unknown, n: unknown, batchMap: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return xaAirListToVec(reverse(acc));
  } else {
    const ins = xaAirOptLClearBatchInst(al_vec_ref(insts, i));
    const bval = batchMap.get(i);
    const nins = (
      (bval === null)
        ? ins
        : (() => {
          const nattrs = (
            al_eq(bval, sym("member"))
              ? xaAirOptAttrsSet(xaAirInstAttrs(ins), "alloc-batch-member", true)
              : xaAirOptAttrsSet(xaAirInstAttrs(ins), "alloc-batch-total", bval)
          );
          return xaAirMkInst(
            xaAirInstDsts(ins),
            xaAirInstOp(ins),
            xaAirInstArgs(ins),
            xaAirInstFacts(ins),
            xaAirInstSrc(ins),
            nattrs
          );
        })()
    );
    return xaAirOptLMarkBatchInsts(insts, al_wrap((i + 1n)), n, batchMap, cons(nins, acc));
  }
}

/** Records a completed run of 2+ barrier-free l.alloc instructions into the batch-annotation map. */
export function xaAirOptLFlushBatch(leaderIdx: unknown, members: unknown, total: unknown, batchMap: unknown): unknown {
  if (((leaderIdx < 0n) || (members === null))) {
    return batchMap;
  } else {
    return xaAirOptLFlushMembers(members, mapPut(((batchMap === null) ? new Map() : batchMap), leaderIdx, total));
  }
}

/** Marks every follower instruction index of a coalesced allocation batch as 'member. */
export function xaAirOptLFlushMembers(members: unknown, batchMap: unknown): unknown {
  if ((members === null)) {
    return batchMap;
  } else {
    return xaAirOptLFlushMembers(tail(members), mapPut(batchMap, head(members), sym("member")));
  }
}

/** Scans a block linearly to partition barrier-free constant l.alloc runs whose total size fits in YOUNG_MAX. */
export function xaAirOptLScanCoalesce(insts: unknown, i: unknown, n: unknown, leaderIdx: unknown, members: unknown, total: unknown, batchMap: unknown): unknown {
  if ((i >= n)) {
    return xaAirOptLFlushBatch(leaderIdx, members, total, batchMap);
  } else {
    const ins = al_vec_ref(insts, i);
    const sz = xaAirOptLConstAllocSize(ins);
    if ((sz > 0n)) {
      if (((leaderIdx >= 0n) && ((total + sz) <= xaAirYoungMax()))) {
        return xaAirOptLScanCoalesce(insts, al_wrap((i + 1n)), n, leaderIdx, cons(i, members), (total + sz), batchMap);
      } else {
        const bm1 = xaAirOptLFlushBatch(leaderIdx, members, total, batchMap);
        return xaAirOptLScanCoalesce(insts, al_wrap((i + 1n)), n, i, null, sz, bm1);
      }
    } else if (((leaderIdx >= 0n) && al_truthy(xaAirOptLCoalesceBarrierP(ins)))) {
      const bm1 = xaAirOptLFlushBatch(leaderIdx, members, total, batchMap);
      return xaAirOptLScanCoalesce(insts, al_wrap((i + 1n)), n, -1n, null, 0n, bm1);
    } else {
      return xaAirOptLScanCoalesce(insts, al_wrap((i + 1n)), n, leaderIdx, members, total, batchMap);
    }
  }
}

/** Annotates coalesced allocation batches within a single basic block. */
export function xaAirOptLCoalesceBlk(blk: unknown): unknown {
  const insts = xaAirBlkInsts(blk);
  const n = al_len(insts);
  if ((n < 2n)) {
    return cons(blk, null);
  } else {
    const bm = xaAirOptLScanCoalesce(insts, 0n, n, -1n, null, 0n, null);
    if ((bm === null)) {
      return cons(blk, null);
    } else {
      const ninsts = xaAirOptLMarkBatchInsts(insts, 0n, n, bm, null);
      return cons(
        xaAirMkBlk(
          xaAirBlkId(blk),
          xaAirBlkName(blk),
          xaAirBlkParams(blk),
          ninsts,
          xaAirBlkTerm(blk),
          xaAirBlkAttrs(blk)
        ),
        true
      );
    }
  }
}

/** Runs allocation-coalescing batch annotation across every block in a block vector. */
export function xaAirOptLCoalesceBlks(blocks: unknown, b: unknown, nb: unknown, acc: unknown, changed: unknown): unknown {
  if ((b >= nb)) {
    if ((changed === null)) {
      return cons(blocks, null);
    } else {
      return cons(xaAirListToVec(reverse(acc)), true);
    }
  } else {
    const br = xaAirOptLCoalesceBlk(al_vec_ref(blocks, b));
    return xaAirOptLCoalesceBlks(blocks, al_wrap((b + 1n)), nb, cons(head(br), acc), (al_truthy(changed) ? changed : tail(br)));
  }
}

/** Standalone AIR-L allocation-coalescing pass on a function (preserves valtbl/valord/blkidx). */
export function xaAirOptLCoalesce(fn: unknown): unknown {
  const blocks = xaAirFnBlocks(fn);
  const cr = xaAirOptLCoalesceBlks(blocks, 0n, al_len(blocks), null, null);
  if ((tail(cr) === null)) {
    return fn;
  } else {
    return xaAirMkFn(
      xaAirFnName(fn),
      xaAirFnParams(fn),
      xaAirFnRets(fn),
      xaAirFnEffects(fn),
      xaAirFnCaps(fn),
      head(cr),
      xaAirFnValtbl(fn),
      xaAirFnValord(fn),
      xaAirFnBlkidx(fn),
      xaAirFnAttrs(fn)
    );
  }
}

/**
 * L-level Jump Threading, Unreachable Block Pruning & Effect-Safe DCE
 * Detects an empty, parameterless, non-entry/non-handler/non-loop-header jump-only block and returns its target 'blk-ref.
 */
export function xaAirOptLPassthruTarget(blk: unknown): unknown {
  const ba = (pairp(blk) ? tail(blk) : null);
  const bb = (pairp(ba) ? tail(ba) : null);
  const bc = (pairp(bb) ? tail(bb) : null);
  const bparams = (pairp(bc) ? head(bc) : null);
  const bd = (pairp(bc) ? tail(bc) : null);
  const binsts = (pairp(bd) ? head(bd) : null);
  if ((((pairp(ba) ? head(ba) : null) === 0n) || pairp(bparams) || (!(al_len(binsts) === 0n)))) {
    return null;
  } else {
    const be = (pairp(bd) ? tail(bd) : null);
    const term = (pairp(be) ? head(be) : null);
    const bf = (pairp(be) ? tail(be) : null);
    const battrs = (pairp(bf) ? head(bf) : null);
    const targs = ((term === null) ? null : xaAirTermArgs(term));
    if (((!(term === null)) &&
      al_truthy((() => {
        const top = xaAirTermOp(term);
        return al_equal((stringp(top) ? top : al_str(top)), "jump");
      })()) &&
      pairp(targs) &&
      (!(al_truthy(xaAirOptTagsHasP(battrs, "handler")))) &&
      (!(al_truthy(xaAirOptTagsHasP(battrs, "loop-header")))))) {
      const tgt = head(targs);
      if ((al_eq(xaAirVOpTag(tgt), sym("blk-ref")) &&
        (!(al_equal(xaAirVOpArg1(tgt), (pairp(bb) ? head(bb) : null)))))) {
        return tgt;
      } else {
        return null;
      }
    } else {
      return null;
    }
  }
}

/** Finds a branch-join shape and its required single-use names before scanning any uses. */
export function xaAirOptLCbrCandidate(blk: unknown): unknown {
  const bparams = xaAirBlkParams(blk);
  const insts = xaAirBlkInsts(blk);
  if (((xaAirBlkId(blk) === 0n) || (!pairp(bparams)) || pairp(tail(bparams)) || (al_len(insts) > 2n))) {
    return null;
  } else {
    const bname = xaAirBlkName(blk);
    const battrs = xaAirBlkAttrs(blk);
    const term = xaAirBlkTerm(blk);
    if (((!(term === null)) &&
      al_truthy((() => {
        const top = xaAirTermOp(term);
        return al_equal((stringp(top) ? top : al_str(top)), "br");
      })()) &&
      pairp(xaAirTermArgs(term)) &&
      pairp(tail(xaAirTermArgs(term))) &&
      pairp(tail(tail(xaAirTermArgs(term)))) &&
      (!(al_truthy(xaAirOptTagsHasP(battrs, "handler")))) &&
      (!(al_truthy(xaAirOptTagsHasP(battrs, "loop-header")))))) {
      const targs = xaAirTermArgs(term);
      const cOp = nth(0n, targs);
      const tRef = nth(1n, targs);
      const fRef = nth(2n, targs);
      if ((al_eq(xaAirVOpTag(cOp), sym("var")) &&
        al_eq(xaAirVOpTag(tRef), sym("blk-ref")) &&
        al_eq(xaAirVOpTag(fRef), sym("blk-ref")) &&
        (!(al_equal(xaAirVOpArg1(tRef), bname))) &&
        (!(al_equal(xaAirVOpArg1(fRef), bname))))) {
        const p = xaAirVParamName(head(bparams));
        const pty = al_str(xaAirVParamType(head(bparams)));
        const cname = xaAirVOpArg1(cOp);
        const ni = al_len(insts);
        if (((ni === 0n) && al_equal(pty, "b1") && al_equal(cname, p))) {
          return cons([sym("b1-direct"), tRef, fRef], [p]);
        } else if (((ni === 2n) && al_equal(pty, "val"))) {
          const i0 = al_vec_ref(insts, 0n);
          const i1 = al_vec_ref(insts, 1n);
          const d0s = xaAirInstDsts(i0);
          const d1s = xaAirInstDsts(i1);
          if ((al_equal(al_str(xaAirInstOp(i0)), "l.val.bits") &&
            pairp(d0s) &&
            (tail(d0s) === null) &&
            al_equal(al_str(xaAirVDstType(head(d0s))), "i64") &&
            al_equal(xaAirInstArgs(i0), [[sym("var"), p]]) &&
            pairp(d1s) &&
            (tail(d1s) === null) &&
            al_equal(xaAirVDstName(head(d1s)), cname))) {
            const v1 = xaAirVDstName(head(d0s));
            const op1 = al_str(xaAirInstOp(i1));
            const eq7v = xaAirOptMatchEq7Var(op1, xaAirInstArgs(i1));
            if (al_equal(eq7v, v1)) {
              return cons([(al_equal(op1, "l.eq") ? sym("val-is-nil") : sym("val-not-nil")), tRef, fRef], [p, v1, cname]);
            } else {
              return null;
            }
          } else {
            return null;
          }
        } else {
          return null;
        }
      } else {
        return null;
      }
    } else {
      return null;
    }
  }
}

/** Tests only the SSA names whose single-use status matters for a threading candidate. */
export function xaAirOptLCbrSingleUsesP(names: unknown, usesM: unknown): unknown {
  return (
    (names === null)
      ? true
      : (al_equal(usesM.get(head(names)), 1n) ? xaAirOptLCbrSingleUsesP(tail(names), usesM) : null)
  );
}

/** Shares a whole-function use count lazily across the structurally eligible branch joins. */
export function xaAirOptLBuildPtCbrMaps(blocks: unknown, b: unknown, nb: unknown, usesM: unknown, ptM: unknown, cbrM: unknown): unknown {
  if ((b >= nb)) {
    return cons(ptM, cbrM);
  } else {
    const blk = al_vec_ref(blocks, b);
    const bname = xaAirBlkName(blk);
    const pt = xaAirOptLPassthruTarget(blk);
    const npt = ((pt === null) ? ptM : mapPut(ptM, bname, pt));
    const cand = ((pt === null) ? xaAirOptLCbrCandidate(blk) : null);
    const nu = (
      ((!(cand === null)) && (usesM === null))
        ? xaAirOptCountUsesBlks(blocks, 0n, nb, new Map())
        : usesM
    );
    const ncbr = (
      ((!(cand === null)) && al_truthy(xaAirOptLCbrSingleUsesP(tail(cand), nu)))
        ? mapPut(cbrM, bname, head(cand))
        : cbrM
    );
    return xaAirOptLBuildPtCbrMaps(blocks, al_wrap((b + 1n)), nb, nu, npt, ncbr);
  }
}

/**
 * First pass of xa-air-opt-l-pt-cbr-maps: the passthrough map plus the threading candidates in block order, each
 * `(bname shape . names)`, with `want` giving every candidate name a distinct counter slot below `nw`.
 * Returns `(pt-m cands-rev want nw)`.
 */
export function xaAirOptLPtCbrScan(blocks: unknown, b: unknown, nb: unknown, ptM: unknown, cands: unknown, want: unknown, nw: bigint): unknown {
  if ((b >= nb)) {
    return [ptM, cands, want, nw];
  } else {
    const blk = al_vec_ref(blocks, b);
    const bname = xaAirBlkName(blk);
    const pt = xaAirOptLPassthruTarget(blk);
    const cand = ((pt === null) ? xaAirOptLCbrCandidate(blk) : null);
    if ((!(pt === null))) {
      return xaAirOptLPtCbrScan(blocks, al_wrap((b + 1n)), nb, mapPut(ptM, bname, pt), cands, want, nw);
    } else if ((cand === null)) {
      return xaAirOptLPtCbrScan(blocks, al_wrap((b + 1n)), nb, ptM, cands, want, nw);
    } else {
      const wr = xaAirOptLCbrWantNames(tail(cand), want, nw);
      return xaAirOptLPtCbrScan(blocks, al_wrap((b + 1n)), nb, ptM, cons(cons(bname, cand), cands), head(wr), tail(wr));
    }
  }
}

/** Gives each not yet wanted name a fresh counter slot; returns `(want . nw)`. */
export function xaAirOptLCbrWantNames(names: unknown, want: unknown, nw: bigint): unknown {
  if ((names === null)) {
    return cons(want, nw);
  } else if (want.has(head(names))) {
    return xaAirOptLCbrWantNames(tail(names), want, nw);
  } else {
    return xaAirOptLCbrWantNames(tail(names), mapPut(want, head(names), nw), al_wrap((nw + 1n)));
  }
}

/**
 * Counts the uses of wanted names into their slots of `cnt` in place, walking operands exactly like
 * xa-air-opt-count-uses-ops (edge arguments of `blk-ref` and `sw-arm` operands included).
 */
// local
/** @unique cnt: !i64-vec, -> !i64-vec */
function xaAirOptLCbrCountOps(wl: unknown, want: unknown, cnt: bigint[]): bigint[] {
  if ((wl === null)) {
    return cnt;
  } else {
    const op = head(wl);
    const rem = tail(wl);
    if ((!pairp(op))) {
      return xaAirOptLCbrCountOps(rem, want, cnt);
    } else {
      const tag = head(op);
      if (al_eq(tag, sym("var"))) {
        const k = want.get(head(tail(op)));
        if ((k === null)) {
          return xaAirOptLCbrCountOps(rem, want, cnt);
        } else {
          return xaAirOptLCbrCountOps(rem, want, i64VecSet(cnt, k, al_wrap((al_vec_ref(cnt, k) + 1n))));
        }
      } else if (al_eq(tag, sym("blk-ref"))) {
        const args = nth(2n, op);
        return xaAirOptLCbrCountOps(((rem === null) ? args : xaRevPrepend(args, rem)), want, cnt);
      } else if (al_eq(tag, sym("sw-arm"))) {
        const bref = nth(2n, op);
        if ((pairp(bref) && al_eq(head(bref), sym("blk-ref")))) {
          const args = nth(2n, bref);
          return xaAirOptLCbrCountOps(((rem === null) ? args : xaRevPrepend(args, rem)), want, cnt);
        } else {
          return xaAirOptLCbrCountOps(rem, want, cnt);
        }
      } else {
        return xaAirOptLCbrCountOps(rem, want, cnt);
      }
    }
  }
}

/** Counts wanted-name uses over one block's instruction arguments. */
// local
/** @unique cnt: !i64-vec, -> !i64-vec */
function xaAirOptLCbrCountInsts(insts: unknown, i: bigint, n: bigint, want: unknown, cnt: bigint[]): bigint[] {
  if ((i >= n)) {
    return cnt;
  } else {
    return xaAirOptLCbrCountInsts(insts, al_wrap((i + 1n)), n, want, xaAirOptLCbrCountOps(xaAirInstArgs(al_vec_ref(insts, i)), want, cnt));
  }
}

/** Counts wanted-name uses over every block's instructions and terminator, like xa-air-opt-count-uses-blks. */
// local
/** @unique cnt: !i64-vec, -> !i64-vec */
function xaAirOptLCbrCountBlks(blocks: unknown, b: bigint, nb: bigint, want: unknown, cnt: bigint[]): bigint[] {
  if ((b >= nb)) {
    return cnt;
  } else {
    const blk = al_vec_ref(blocks, b);
    const insts = xaAirBlkInsts(blk);
    const term = xaAirBlkTerm(blk);
    return xaAirOptLCbrCountBlks(blocks, al_wrap((b + 1n)), nb, want, xaAirOptLCbrCountOps(((term === null) ? null : xaAirTermArgs(term)), want, xaAirOptLCbrCountInsts(insts, 0n, al_len(insts), want, cnt)));
  }
}

/** True when every name of a candidate has exactly one use in the counter slots. */
export function xaAirOptLCbrSingleSlotsP(names: unknown, want: unknown, cnt: unknown): unknown {
  return (
    (names === null)
      ? true
      : (
        (al_vec_ref(cnt, want.get(head(names))) === 1n)
          ? xaAirOptLCbrSingleSlotsP(tail(names), want, cnt)
          : null
      )
  );
}

/** Records each candidate whose names are all single-use (one candidate per block, so the visiting order is free). */
export function xaAirOptLCbrCollect(candsRev: unknown, want: unknown, cnt: unknown, cbrM: unknown): unknown {
  if ((candsRev === null)) {
    return cbrM;
  } else {
    const c = head(candsRev);
    return xaAirOptLCbrCollect(tail(candsRev), want, cnt, (
      al_truthy(xaAirOptLCbrSingleSlotsP(tail(tail(c)), want, cnt))
        ? mapPut(cbrM, head(c), head(tail(c)))
        : cbrM
    ));
  }
}

/**
 * Passthrough and boolean-select threading maps `(pt-m . cbr-m)`, equal to xa-air-opt-l-build-pt-cbr-maps' but counting
 * only the uses of the candidates' single-use names (in a dense counter vector) instead of every SSA name.
 */
export function xaAirOptLPtCbrMaps(blocks: unknown, nb: bigint): unknown {
  const sc = xaAirOptLPtCbrScan(blocks, 0n, nb, new Map(), null, new Map(), 0n);
  const cands = nth(1n, sc);
  const nw = nth(3n, sc);
  if ((cands === null)) {
    return cons(nth(0n, sc), new Map());
  } else if ((nw > xaAirOptDenseCap())) {
    return xaAirOptLBuildPtCbrMaps(blocks, 0n, nb, null, new Map(), new Map());
  } else {
    const cnt = xaAirOptLCbrCountBlks(blocks, 0n, nb, nth(2n, sc), new Array(al_idx(((nw === 0n) ? 1n : nw))).fill(0n));
    return cons(nth(0n, sc), xaAirOptLCbrCollect(cands, nth(2n, sc), cnt, new Map()));
  }
}

/** Scans a predecessor for selected booleans and local constants; resolves the truth of the given edge argument. */
export function xaAirOptLScanPredSelects(insts: unknown, i: unknown, n: unknown, defM: unknown, selM: unknown, argOp: unknown): unknown {
  if ((i >= n)) {
    const kind = xaAirOptValKind(argOp, defM);
    if (al_eq(kind, sym("k-nil"))) {
      return sym("nil-val");
    } else if (al_eq(kind, sym("k-non-nil"))) {
      return sym("non-nil-val");
    } else {
      return selM.get(xaAirVOpArg1(argOp));
    }
  } else {
    const ins = al_vec_ref(insts, i);
    const op = xaAirInstOp(ins);
    const opstr = (stringp(op) ? op : al_str(op));
    const dsts = xaAirInstDsts(ins);
    const args = xaAirInstArgs(ins);
    const d0 = (pairp(dsts) ? xaAirVDstName(head(dsts)) : null);
    if ((!stringp(d0))) {
      return xaAirOptLScanPredSelects(insts, al_wrap((i + 1n)), n, defM, selM, argOp);
    } else if ((al_equal(opstr, "h.const") && pairp(args))) {
      const atag = xaAirVOpTag(nth(0n, args));
      if (al_eq(atag, sym("imm-nil"))) {
        return xaAirOptLScanPredSelects(insts, al_wrap((i + 1n)), n, mapPut(defM, d0, [sym("const-nil")]), selM, argOp);
      } else if ((al_eq(atag, sym("imm-t")) ||
        al_eq(atag, sym("imm-sym")) ||
        al_eq(atag, sym("imm-i")) ||
        al_eq(atag, sym("imm-f")) ||
        al_eq(atag, sym("imm-str")) ||
        al_eq(atag, sym("imm-data")))) {
        return xaAirOptLScanPredSelects(insts, al_wrap((i + 1n)), n, mapPut(defM, d0, [sym("const-non-nil")]), selM, argOp);
      } else {
        return xaAirOptLScanPredSelects(insts, al_wrap((i + 1n)), n, defM, selM, argOp);
      }
    } else if (al_equal(opstr, "l.tag")) {
      return xaAirOptLScanPredSelects(insts, al_wrap((i + 1n)), n, mapPut(defM, d0, [sym("const-non-nil")]), selM, argOp);
    } else if ((al_equal(opstr, "l.select") && pairp(args) && pairp(tail(args)) && pairp(tail(tail(args))))) {
      const cOp = nth(0n, args);
      const tk = xaAirOptValKind(nth(1n, args), defM);
      const fk = xaAirOptValKind(nth(2n, args), defM);
      const nsel = (
        (al_eq(xaAirVOpTag(cOp), sym("var")) &&
          (!(tk === null)) &&
          (!(fk === null)) &&
          (!(al_eq(tk, fk))))
          ? mapPut(selM, d0, [cOp, al_eq(tk, sym("k-non-nil"))])
          : selM
      );
      return xaAirOptLScanPredSelects(insts, al_wrap((i + 1n)), n, defM, nsel, argOp);
    } else {
      return xaAirOptLScanPredSelects(insts, al_wrap((i + 1n)), n, defM, selM, argOp);
    }
  }
}

/** Follows chains of parameterless passthrough-jump blocks (up to 32 hops, cycle-guarded) to the final 'blk-ref. */
export function xaAirOptLResolveBlkref(bref: unknown, ptM: unknown, visited: unknown, steps: unknown): unknown {
  if (((steps >= 32n) || (!(pairp(bref) && al_eq(head(bref), sym("blk-ref")))))) {
    return bref;
  } else {
    const bname = nth(1n, bref);
    const bargs = nth(2n, bref);
    if (((!(bargs === null)) || visited.has(bname))) {
      return bref;
    } else {
      const tgt = ptM.get(bname);
      if ((tgt === null)) {
        return bref;
      } else {
        return xaAirOptLResolveBlkref(tgt, ptM, mapPut(visited, bname, true), al_wrap((steps + 1n)));
      }
    }
  }
}

/** Threads passthrough targets inside a single 'blk-ref or 'sw-arm operand. */
export function xaAirOptLThreadOp(opnd: unknown, ptM: unknown): unknown {
  if ((!pairp(opnd))) {
    return cons(opnd, null);
  } else {
    const tag = head(opnd);
    if (al_eq(tag, sym("blk-ref"))) {
      const res = xaAirOptLResolveBlkref(opnd, ptM, new Map(), 0n);
      return cons(res, al_bool((!(al_eq(res, opnd)))));
    } else if (al_eq(tag, sym("sw-arm"))) {
      const bref = nth(2n, opnd);
      const res = xaAirOptLResolveBlkref(bref, ptM, new Map(), 0n);
      if (al_eq(res, bref)) {
        return cons(opnd, null);
      } else {
        return cons([sym("sw-arm"), nth(1n, opnd), res], true);
      }
    } else {
      return cons(opnd, null);
    }
  }
}

/** Threads passthrough targets across an operand list for terminators or h.case instructions. */
export function xaAirOptLThreadOps(ops: unknown, ptM: unknown, acc: unknown, chg: unknown): unknown {
  if ((ops === null)) {
    return cons(reverse(acc), chg);
  } else {
    const r = xaAirOptLThreadOp(head(ops), ptM);
    return xaAirOptLThreadOps(tail(ops), ptM, cons(head(r), acc), (al_truthy(chg) ? chg : tail(r)));
  }
}

/** Threads one `br` arm passing branch condition `cname` (known `truth-p` on this arm) into a `b1-direct` cbr block. */
export function xaAirOptLThreadBrArm(bref: unknown, cname: unknown, truthP: unknown, ptM: unknown, cbrM: unknown): unknown {
  if ((!(al_eq(xaAirVOpTag(bref), sym("blk-ref"))))) {
    return cons(bref, null);
  } else {
    const bname = xaAirVOpArg1(bref);
    const bargs = xaAirVOpArg2(bref);
    if ((pairp(bargs) &&
      (tail(bargs) === null) &&
      al_eq(xaAirVOpTag(head(bargs)), sym("var")) &&
      al_equal(xaAirVOpArg1(head(bargs)), cname))) {
      const cbr = cbrM.get(bname);
      if (((!(cbr === null)) && al_eq(nth(0n, cbr), sym("b1-direct")))) {
        const raw = (al_truthy(truthP) ? nth(1n, cbr) : nth(2n, cbr));
        const res = ((al_len(ptM) === 0n) ? raw : xaAirOptLResolveBlkref(raw, ptM, new Map(), 0n));
        return cons(res, true);
      } else {
        return cons(bref, null);
      }
    } else {
      return cons(bref, null);
    }
  }
}

/** Rewrites a jump passing a b1 or boolean-selected val, or a br arm passing its own condition, into a cbr-m join block. */
export function xaAirOptLThreadCbrTerm(term: unknown, insts: unknown, ptM: unknown, cbrM: unknown): unknown {
  if (((term === null) || (al_len(cbrM) === 0n))) {
    return cons(term, null);
  } else {
    const top = al_str(xaAirTermOp(term));
    const targs = xaAirTermArgs(term);
    if ((al_equal(top, "br") &&
      pairp(targs) &&
      pairp(tail(targs)) &&
      pairp(tail(tail(targs))) &&
      al_eq(xaAirVOpTag(nth(0n, targs)), sym("var")))) {
      const cname = xaAirVOpArg1(nth(0n, targs));
      const tr = xaAirOptLThreadBrArm(nth(1n, targs), cname, true, ptM, cbrM);
      const fr = xaAirOptLThreadBrArm(nth(2n, targs), cname, null, ptM, cbrM);
      if ((al_truthy(tail(tr)) || al_truthy(tail(fr)))) {
        return cons(
          xaAirMkTerm("br", [nth(0n, targs), head(tr), head(fr)], xaAirTermSrc(term), xaAirTermAttrs(term)),
          true
        );
      } else {
        return cons(term, null);
      }
    } else if ((!(al_equal(top, "jump") &&
      pairp(targs) &&
      (tail(targs) === null) &&
      al_eq(xaAirVOpTag(head(targs)), sym("blk-ref"))))) {
      return cons(term, null);
    } else {
      const bref = head(targs);
      const bname = xaAirVOpArg1(bref);
      const bargs = xaAirVOpArg2(bref);
      const cbr = ((pairp(bargs) && (tail(bargs) === null)) ? cbrM.get(bname) : null);
      if ((cbr === null)) {
        return cons(term, null);
      } else {
        const argOp = head(bargs);
        const ckind = nth(0n, cbr);
        const tRef0 = nth(1n, cbr);
        const fRef0 = nth(2n, cbr);
        const tRef = ((al_len(ptM) === 0n) ? tRef0 : xaAirOptLResolveBlkref(tRef0, ptM, new Map(), 0n));
        const fRef = ((al_len(ptM) === 0n) ? fRef0 : xaAirOptLResolveBlkref(fRef0, ptM, new Map(), 0n));
        if ((!(al_eq(xaAirVOpTag(argOp), sym("var"))))) {
          return cons(term, null);
        } else if (al_eq(ckind, sym("b1-direct"))) {
          return cons(xaAirMkTerm("br", [argOp, tRef, fRef], xaAirTermSrc(term), xaAirTermAttrs(term)), true);
        } else {
          const si = xaAirOptLScanPredSelects(insts, 0n, al_len(insts), new Map(), new Map(), argOp);
          const wantNonNilForT = al_eq(ckind, sym("val-not-nil"));
          if ((si === null)) {
            return cons(term, null);
          } else if ((al_eq(si, sym("nil-val")) || al_eq(si, sym("non-nil-val")))) {
            const target = (al_eq(al_eq(si, sym("non-nil-val")), wantNonNilForT) ? tRef : fRef);
            return cons(xaAirMkTerm("jump", [target], xaAirTermSrc(term), xaAirTermAttrs(term)), true);
          } else {
            const flagOp = nth(0n, si);
            const flagToT = al_eq(nth(1n, si), wantNonNilForT);
            return cons(
              xaAirMkTerm(
                "br",
                [flagOp, (al_truthy(flagToT) ? tRef : fRef), (al_truthy(flagToT) ? fRef : tRef)],
                xaAirTermSrc(term),
                xaAirTermAttrs(term)
              ),
              true
            );
          }
        }
      }
    }
  }
}

/** Applies conditional-branch threading first and falls back to passthrough threading on jump/br/switch terminators. */
export function xaAirOptLThreadTerm(term: unknown, insts: unknown, ptM: unknown, cbrM: unknown): unknown {
  if ((term === null)) {
    return cons(null, null);
  } else {
    const cr = xaAirOptLThreadCbrTerm(term, insts, ptM, cbrM);
    const t1 = head(cr);
    const cchg = tail(cr);
    if ((!(cchg === null))) {
      return cr;
    } else {
      const opstr = al_str(xaAirTermOp(t1));
      if (((al_len(ptM) > 0n) &&
        (al_equal(opstr, "jump") || al_equal(opstr, "br") || al_equal(opstr, "switch")))) {
        const r = xaAirOptLThreadOps(xaAirTermArgs(t1), ptM, null, null);
        if ((tail(r) === null)) {
          return cons(t1, null);
        } else {
          return cons(xaAirMkTerm(xaAirTermOp(t1), head(r), xaAirTermSrc(t1), xaAirTermAttrs(t1)), true);
        }
      } else {
        return cons(t1, null);
      }
    }
  }
}

/** Threads passthrough block references embedded inside h.case instructions within a block. */
export function xaAirOptLThreadInsts(insts: unknown, i: unknown, n: unknown, ptM: unknown, acc: unknown, chg: unknown): unknown {
  if (((i >= n) || (al_len(ptM) === 0n))) {
    if (((chg === null) || (al_len(ptM) === 0n))) {
      return cons(insts, null);
    } else {
      return cons(xaAirListToVec(reverse(acc)), chg);
    }
  } else {
    const ins = al_vec_ref(insts, i);
    const op = xaAirInstOp(ins);
    const ir = (
      (al_equal(op, "h.case") || al_eq(op, sym("h.case")))
        ? (() => {
          const r = xaAirOptLThreadOps(xaAirInstArgs(ins), ptM, null, null);
          if ((tail(r) === null)) {
            return cons(ins, null);
          } else {
            return cons(
              xaAirMkInst(
                xaAirInstDsts(ins),
                op,
                head(r),
                xaAirInstFacts(ins),
                xaAirInstSrc(ins),
                xaAirInstAttrs(ins)
              ),
              true
            );
          }
        })()
        : cons(ins, null)
    );
    return xaAirOptLThreadInsts(insts, al_wrap((i + 1n)), n, ptM, cons(head(ir), acc), (al_truthy(chg) ? chg : tail(ir)));
  }
}

/** Applies instruction (optional h.case scan) and terminator jump threading across every block in a function. */
export function xaAirOptLThreadBlksOpt(blocks: unknown, b: unknown, nb: unknown, ptM: unknown, cbrM: unknown, scanInstsP: unknown, acc: unknown, chg: unknown): unknown {
  if ((b >= nb)) {
    return cons(xaAirListToVec(reverse(acc)), chg);
  } else {
    const blk = al_vec_ref(blocks, b);
    const ba = (pairp(blk) ? tail(blk) : null);
    const bb = (pairp(ba) ? tail(ba) : null);
    const bc = (pairp(bb) ? tail(bb) : null);
    const bd = (pairp(bc) ? tail(bc) : null);
    const insts = (pairp(bd) ? head(bd) : null);
    const be = (pairp(bd) ? tail(bd) : null);
    const bf = (pairp(be) ? tail(be) : null);
    const ir = (
      al_truthy(scanInstsP)
        ? xaAirOptLThreadInsts(insts, 0n, al_len(insts), ptM, null, null)
        : cons(insts, null)
    );
    const tr = xaAirOptLThreadTerm((pairp(be) ? head(be) : null), insts, ptM, cbrM);
    const bchg = al_or(tail(ir), () => tail(tr));
    const nblk = (
      (bchg === null)
        ? blk
        : xaAirMkBlk(
          (pairp(ba) ? head(ba) : null),
          (pairp(bb) ? head(bb) : null),
          (pairp(bc) ? head(bc) : null),
          head(ir),
          head(tr),
          (pairp(bf) ? head(bf) : null)
        )
    );
    return xaAirOptLThreadBlksOpt(blocks, al_wrap((b + 1n)), nb, ptM, cbrM, scanInstsP, cons(nblk, acc), (al_truthy(chg) ? chg : bchg));
  }
}

/** Applies instruction and terminator jump threading across every block in a function. */
export function xaAirOptLThreadBlks(blocks: unknown, b: unknown, nb: unknown, ptM: unknown, cbrM: unknown, acc: unknown, chg: unknown): unknown {
  return xaAirOptLThreadBlksOpt(blocks, b, nb, ptM, cbrM, true, acc, chg);
}

/** Orchestrates AIR-L passthrough and boolean-select conditional jump threading, optionally skipping h.case scans. */
export function xaAirOptLJumpThreadCoreOpt(blocks: unknown, scanInstsP: unknown): unknown {
  const nb = al_len(blocks);
  const maps = xaAirOptLPtCbrMaps(blocks, nb);
  const ptM = head(maps);
  const cbrM = tail(maps);
  if (((al_len(ptM) === 0n) && (al_len(cbrM) === 0n))) {
    return cons(blocks, null);
  } else {
    return xaAirOptLThreadBlksOpt(blocks, 0n, nb, ptM, cbrM, scanInstsP, null, null);
  }
}

/** Orchestrates AIR-L passthrough and boolean-select conditional jump threading over a block vector. */
export function xaAirOptLJumpThreadCore(blocks: unknown): unknown {
  return xaAirOptLJumpThreadCoreOpt(blocks, true);
}

/** Standalone AIR-L jump-threading pass on a function. */
export function xaAirOptLJumpThread(fn: unknown): unknown {
  const tr = xaAirOptLJumpThreadCore(xaAirFnBlocks(fn));
  if ((tail(tr) === null)) {
    return fn;
  } else {
    return xaAirOptRebuildFn(fn, head(tr));
  }
}

/** Combined AIR-L CFG cleanup pass: jump threading -> unreachable block pruning -> reverse-RPO DCE. */
export function xaAirOptLCfgDce(fn: unknown): unknown {
  const blocks0 = xaAirFnBlocks(fn);
  const blkidx0 = xaAirFnBlkidx(fn);
  const tr = xaAirOptLJumpThreadCore(blocks0);
  const pr = xaAirOptPruneUnreachableCore(head(tr), blkidx0);
  const dr = xaAirOptDceCore(nth(0n, pr), nth(1n, pr));
  if ((al_truthy(tail(tr)) || al_truthy(nth(2n, pr)) || al_truthy(tail(dr)))) {
    return xaAirOptRebuildFn(fn, head(dr));
  } else {
    return fn;
  }
}

/**
 * Fast-path predicate for common pure/read-only AIR-H and AIR-L ops that never act as GVN memory/GC barriers
 * when carrying no attribute overrides, dispatching by 1st and 3rd character to avoid xa-air-op-info scans.
 */
export function xaAirOptGvnNonbarrierFastP(op: unknown): unknown {
  if ((al_len(op) < 3n)) {
    return null;
  } else {
    const c0 = al_at(op, 0n);
    const c2 = al_at(op, 2n);
    if ((c0 === 104n)) {
      if ((c2 === 99n)) {
        return (al_equal(op, "h.const") || (al_equal(op, "h.car") || al_equal(op, "h.cdr")));
      } else if ((c2 === 101n)) {
        return al_equal(op, "h.eq");
      } else if ((c2 === 102n)) {
        return (
          al_equal(op, "h.fx.add") ||
          (
            al_equal(op, "h.fx.sub") ||
            (
              al_equal(op, "h.fx.mul") ||
              (
                al_equal(op, "h.fx.and") ||
                (
                  al_equal(op, "h.fx.or") ||
                  (
                    al_equal(op, "h.fx.xor") ||
                    (
                      al_equal(op, "h.fx.shl") ||
                      (
                        al_equal(op, "h.fx.shr") ||
                        (
                          al_equal(op, "h.fx.eq") ||
                          (
                            al_equal(op, "h.fx.lt") ||
                            (al_equal(op, "h.fx.gt") || (al_equal(op, "h.fx.le") || al_equal(op, "h.fx.ge")))
                          )
                        )
                      )
                    )
                  )
                )
              )
            )
          )
        );
      } else if ((c2 === 105n)) {
        return al_equal(op, "h.is");
      } else if ((c2 === 110n)) {
        return al_equal(op, "h.null?");
      } else if ((c2 === 114n)) {
        return al_equal(op, "h.refine");
      } else if ((c2 === 115n)) {
        return (al_equal(op, "h.str.len") || al_equal(op, "h.str.byte"));
      } else if ((c2 === 118n)) {
        return (al_equal(op, "h.vec.len") || al_equal(op, "h.vec.ref"));
      } else {
        return null;
      }
    } else if ((!(c0 === 108n))) {
      return null;
    } else if ((c2 === 97n)) {
      return (al_equal(op, "l.add") || (al_equal(op, "l.and") || al_equal(op, "l.add.ovf")));
    } else if ((c2 === 101n)) {
      return al_equal(op, "l.eq");
    } else if ((c2 === 102n)) {
      return (
        al_equal(op, "l.fix.word") ||
        (
          al_equal(op, "l.fadd") ||
          (
            al_equal(op, "l.fsub") ||
            (
              al_equal(op, "l.fmul") ||
              (
                al_equal(op, "l.fdiv") ||
                (al_equal(op, "l.fsqrt") || (al_equal(op, "l.fma") || al_equal(op, "l.fcmp")))
              )
            )
          )
        )
      );
    } else if ((c2 === 103n)) {
      return (al_equal(op, "l.gt") || al_equal(op, "l.ge"));
    } else if ((c2 === 108n)) {
      return (
        al_equal(op, "l.load") ||
        (
          al_equal(op, "l.loadx") ||
          (al_equal(op, "l.load.imm") || (al_equal(op, "l.lt") || al_equal(op, "l.le")))
        )
      );
    } else if ((c2 === 109n)) {
      return (al_equal(op, "l.mul") || al_equal(op, "l.mul.ovf"));
    } else if ((c2 === 110n)) {
      return (al_equal(op, "l.ne") || (al_equal(op, "l.neg") || al_equal(op, "l.not")));
    } else if ((c2 === 111n)) {
      return al_equal(op, "l.or");
    } else if ((c2 === 115n)) {
      return (
        al_equal(op, "l.sub") ||
        (
          al_equal(op, "l.sub.ovf") ||
          (
            al_equal(op, "l.shl") ||
            (
              al_equal(op, "l.shr") ||
              (al_equal(op, "l.sar") || (al_equal(op, "l.select") || al_equal(op, "l.sext")))
            )
          )
        )
      );
    } else if ((c2 === 116n)) {
      return (al_equal(op, "l.tag") || al_equal(op, "l.tc.load"));
    } else if ((c2 === 117n)) {
      return (
        al_equal(op, "l.ult") ||
        (al_equal(op, "l.ule") || (al_equal(op, "l.ugt") || al_equal(op, "l.uge")))
      );
    } else if ((c2 === 118n)) {
      return al_equal(op, "l.val.bits");
    } else if ((c2 === 120n)) {
      return al_equal(op, "l.xor");
    } else if ((c2 === 122n)) {
      return al_equal(op, "l.zext");
    } else {
      return null;
    }
  }
}

/**
 * Reuse is bounded by calls, allocation, mutation, synchronization and GC. In particular,
 * raw l.val.bits (and raw loads from heap memory) must not be kept live across a safepoint.
 */
export function xaAirOptGvnBarrierP(op: unknown, attrs: unknown): unknown {
  if (((attrs === null) && al_truthy(xaAirOptGvnNonbarrierFastP(op)))) {
    return null;
  } else {
    const info = xaAirOpInfo(op);
    return (
      (info === null)
        ? true
        : (
          (!((nth(4n, info) & 158n) === 0n))
            ? true
            : (
              (!((nth(5n, info) & 193n) === 0n))
                ? true
                : (
                  al_equal(op, "l.gc.check")
                    ? true
                    : (al_equal(op, "h.case") ? true : xaAirOptGvnSpecialAttrsP(attrs))
                )
            )
        )
    );
  }
}

/** Explicit effects, reuse, or safepoints must not be discarded or crossed by GVN. */
export function xaAirOptGvnSpecialAttrsP(attrs: unknown): unknown {
  if ((!pairp(attrs))) {
    return null;
  } else if (al_truthy(xaAirOptGvnSpecialKeyP(head(attrs)))) {
    return true;
  } else {
    return xaAirOptGvnSpecialAttrsP(tail(attrs));
  }
}

/** Tests one attribute entry (an atom, or a list headed by its key) against eff/effects/safepoint/reuse. */
export function xaAirOptGvnSpecialKeyP(it: unknown): unknown {
  const k = al_str((pairp(it) ? head(it) : it));
  return (
    al_equal(k, "eff") ||
    (al_equal(k, "effects") || (al_equal(k, "safepoint") || al_equal(k, "reuse")))
  );
}

/**
 * Tests whether an attribute or fact list has an entry keyed `key` (an atom, or a list headed by it), matching
 * xa-air-v-has-tag-p without printing list entries.
 */
export function xaAirOptTagsHasP(items: unknown, key: unknown): unknown {
  if ((!pairp(items))) {
    return null;
  } else if (al_equal(al_str((pairp(head(items)) ? head(head(items)) : head(items))), key)) {
    return true;
  } else {
    return xaAirOptTagsHasP(tail(items), key);
  }
}

/** True for AIR-H numeric comparison opcodes that are total, NaN-free, and trap-free when both operands carry fix facts. */
export function xaAirOptHFix2CmpP(op: unknown): unknown {
  if (((al_len(op) < 4n) || (!(al_at(op, 0n) === 104n)))) {
    return null;
  } else {
    const c2 = al_at(op, 2n);
    if ((c2 === 108n)) {
      return (al_equal(op, "h.lt") || al_equal(op, "h.le"));
    } else if ((c2 === 103n)) {
      return (al_equal(op, "h.gt") || al_equal(op, "h.ge"));
    } else if ((c2 === 110n)) {
      return al_equal(op, "h.num.eq");
    } else if ((c2 === 102n)) {
      return (
        al_equal(op, "h.fx.lt") ||
        (
          al_equal(op, "h.fx.le") ||
          (al_equal(op, "h.fx.gt") || (al_equal(op, "h.fx.ge") || al_equal(op, "h.fx.eq")))
        )
      );
    } else {
      return null;
    }
  }
}

/** Scans `attrs` once to confirm both `(k0 "fix")` and `(k1 "fix")` are present (`bits`: 1=k0, 2=k1). */
export function xaAirOptHBothFixAttrsLoop(attrs: unknown, bits: unknown): unknown {
  if ((bits === 3n)) {
    return true;
  } else if ((!pairp(attrs))) {
    return null;
  } else {
    const it = head(attrs);
    if ((pairp(it) && pairp(tail(it)) && al_equal(nth(1n, it), "fix"))) {
      const k = (stringp(head(it)) ? head(it) : al_str(head(it)));
      if (al_equal(k, "k0")) {
        return xaAirOptHBothFixAttrsLoop(tail(attrs), (bits | 1n));
      } else if (al_equal(k, "k1")) {
        return xaAirOptHBothFixAttrsLoop(tail(attrs), (bits | 2n));
      } else {
        return xaAirOptHBothFixAttrsLoop(tail(attrs), bits);
      }
    } else {
      return xaAirOptHBothFixAttrsLoop(tail(attrs), bits);
    }
  }
}

/** True when `attrs` carries both `(k0 "fix")` and `(k1 "fix")` from AIR-H fact narrowing. */
export function xaAirOptHBothFixAttrsP(attrs: unknown): unknown {
  return (pairp(attrs) ? xaAirOptHBothFixAttrsLoop(attrs, 0n) : null);
}

/** Returns the logical complement predicate key for proven-fixnum AIR-H comparisons (`lt <-> ge`, `le <-> gt`), else nil. */
export function xaAirOptGvnNegKey(key: unknown): unknown {
  if (((!stringp(key)) ||
    (al_len(key) < 11n) ||
    (!(al_at(key, 0n) === 104n)) ||
    (!(al_at(key, 2n) === 102n)))) {
    return null;
  } else {
    const p = al_sub(key, 0n, 11n);
    if (al_equal(p, "h.fxcmp.lt:")) {
      return ("h.fxcmp.ge:" + al_sub(key, 11n, al_len(key)));
    } else if (al_equal(p, "h.fxcmp.ge:")) {
      return ("h.fxcmp.lt:" + al_sub(key, 11n, al_len(key)));
    } else if (al_equal(p, "h.fxcmp.le:")) {
      return ("h.fxcmp.gt:" + al_sub(key, 11n, al_len(key)));
    } else if (al_equal(p, "h.fxcmp.gt:")) {
      return ("h.fxcmp.le:" + al_sub(key, 11n, al_len(key)));
    } else {
      return null;
    }
  }
}

/**
 * Selects only single-result expressions whose reuse never creates an effect or hoists a trap,
 * dispatching by prefix character to avoid scanning all op names on every instruction.
 */
export function xaAirOptGvnOpP(op: unknown, hi: unknown): unknown {
  if ((al_len(op) < 3n)) {
    return null;
  } else {
    const c0 = al_at(op, 0n);
    const c2 = al_at(op, 2n);
    if (al_truthy(hi)) {
      return (
        (c0 === 104n)
          ? ((c2 === 99n) ? (al_equal(op, "h.car") || al_equal(op, "h.cdr")) : ((c2 === 102n) ? (
            al_equal(op, "h.fx.lt") ||
            (
              al_equal(op, "h.fx.le") ||
              (al_equal(op, "h.fx.gt") || (al_equal(op, "h.fx.ge") || al_equal(op, "h.fx.eq")))
            )
          ) : ((c2 === 103n) ? (al_equal(op, "h.gt") || al_equal(op, "h.ge")) : ((c2 === 105n) ? al_equal(op, "h.is") : ((c2 === 108n) ? (al_equal(op, "h.lt") || al_equal(op, "h.le")) : ((c2 === 110n) ? (al_equal(op, "h.null?") || al_equal(op, "h.num.eq")) : ((c2 === 115n) ? (al_equal(op, "h.str.len") || al_equal(op, "h.str.byte")) : ((c2 === 118n) ? al_equal(op, "h.vec.len") : null))))))))
          : null
      );
    } else {
      return (
        (c0 === 108n)
          ? ((c2 === 97n) ? al_equal(op, "l.and") : ((c2 === 101n) ? al_equal(op, "l.eq") : ((c2 === 102n) ? al_equal(op, "l.fix.word") : ((c2 === 108n) ? (al_equal(op, "l.load.imm") || al_equal(op, "l.load")) : ((c2 === 110n) ? al_equal(op, "l.ne") : ((c2 === 117n) ? al_equal(op, "l.ult") : ((c2 === 118n) ? al_equal(op, "l.val.bits") : null)))))))
          : null
      );
    }
  }
}

/** Keys a proven-fixnum AIR-H comparison under canonical `h.fxcmp.<op>:` prefixes. */
export function xaAirOptGvnFxcmpKey(op: unknown, a: unknown, b: unknown): unknown {
  const atag = xaAirVOpTag(a);
  const btag = xaAirVOpTag(b);
  const ck = ((al_equal(op, "h.lt") || al_equal(op, "h.fx.lt")) ? "h.fxcmp.lt" : ((al_equal(op, "h.ge") || al_equal(op, "h.fx.ge")) ? "h.fxcmp.ge" : ((al_equal(op, "h.le") || al_equal(op, "h.fx.le")) ? "h.fxcmp.le" : ((al_equal(op, "h.gt") || al_equal(op, "h.fx.gt")) ? "h.fxcmp.gt" : ((al_equal(op, "h.num.eq") || al_equal(op, "h.fx.eq")) ? "h.fxcmp.eq" : null)))));
  if ((ck === null)) {
    return null;
  } else if ((al_eq(atag, sym("var")) && al_eq(btag, sym("var")))) {
    const an = xaAirVOpArg1(a);
    return (ck + ":v" + al_str(al_len(an)) + ":" + an + xaAirVOpArg1(b));
  } else if ((al_eq(atag, sym("var")) && al_eq(btag, sym("imm-i")))) {
    return (ck + ":vi:" + xaAirVOpArg1(a) + ":" + al_str(xaAirVOpArg1(b)));
  } else if ((al_eq(atag, sym("imm-i")) && al_eq(btag, sym("var")))) {
    return (ck + ":iv:" + al_str(xaAirVOpArg1(a)) + ":" + xaAirVOpArg1(b));
  } else {
    return null;
  }
}

/** Keys equality-to-immediate and unsigned bounds tests, preserving the direction of l.ult. */
export function xaAirOptGvnTestKey(op: unknown, a: unknown, b: unknown): unknown {
  if ((al_eq(xaAirVOpTag(a), sym("var")) && al_eq(xaAirVOpTag(b), sym("imm-i")))) {
    return (op + ":i" + al_str(xaAirVOpArg1(b)) + ":" + xaAirVOpArg1(a));
  } else if (((!(al_equal(op, "l.ult"))) &&
    al_eq(xaAirVOpTag(b), sym("var")) &&
    al_eq(xaAirVOpTag(a), sym("imm-i")))) {
    return (op + ":i" + al_str(xaAirVOpArg1(a)) + ":" + xaAirVOpArg1(b));
  } else if ((al_eq(xaAirVOpTag(a), sym("var")) && al_eq(xaAirVOpTag(b), sym("var")))) {
    const an = xaAirVOpArg1(a);
    return (op + ":v" + al_str(al_len(an)) + ":" + an + xaAirVOpArg1(b));
  } else {
    return null;
  }
}

/** Keys an eligible expression; length-prefix the arbitrary part of a two-name key. */
export function xaAirOptGvnKey(op: unknown, args: unknown, attrs: unknown, hi: unknown, valtbl: unknown): unknown {
  const a = head(args);
  const b = head(tail(args));
  const atag = xaAirVOpTag(a);
  const btag = xaAirVOpTag(b);
  if ((pairp(args) && (tail(args) === null) && al_eq(atag, sym("var")))) {
    return (op + ":" + xaAirVOpArg1(a));
  } else if ((al_truthy(hi) &&
    al_equal(op, "h.is") &&
    al_eq(atag, sym("imm-kind")) &&
    al_eq(btag, sym("var")))) {
    return (op + ":" + xaAirVOpArg1(a) + ":" + xaAirVOpArg1(b));
  } else if ((al_truthy(hi) &&
    al_equal(op, "h.str.byte") &&
    al_eq(atag, sym("var")) &&
    (al_eq(btag, sym("var")) || al_eq(btag, sym("imm-i"))))) {
    const an = xaAirVOpArg1(a);
    if (al_eq(btag, sym("var"))) {
      return ("h.str.byte:v" + al_str(al_len(an)) + ":" + an + xaAirVOpArg1(b));
    } else {
      return ("h.str.byte:i" + al_str(xaAirVOpArg1(b)) + ":" + an);
    }
  } else if ((al_truthy(hi) && al_truthy(xaAirOptHFix2CmpP(op)) && al_truthy(xaAirOptHBothFixAttrsP(attrs)))) {
    return xaAirOptGvnFxcmpKey(op, a, b);
  } else if (((!al_truthy(hi)) &&
    al_equal(op, "l.and") &&
    al_eq(atag, sym("var")) &&
    al_eq(btag, sym("imm-i")))) {
    const k = xaAirVOpArg1(b);
    if (al_equal(k, 7n)) {
      return ("l.and:7:" + xaAirVOpArg1(a));
    } else if (al_equal(k, 248n)) {
      return ("l.and:248:" + xaAirVOpArg1(a));
    } else {
      return null;
    }
  } else if (((!al_truthy(hi)) && (al_equal(op, "l.eq") || al_equal(op, "l.ne") || al_equal(op, "l.ult")))) {
    return xaAirOptGvnTestKey(op, a, b);
  } else if (((!al_truthy(hi)) &&
    (al_equal(op, "l.load.imm") || al_equal(op, "l.load")) &&
    al_eq(atag, sym("imm-type")) &&
    (al_eq(btag, sym("var")) || al_eq(btag, sym("imm-data"))) &&
    al_eq(xaAirVOpTag(nth(2n, args)), sym("imm-i")) &&
    (al_equal(op, "l.load.imm") ||
      al_eq(btag, sym("imm-data")) ||
      al_truthy(xaAirVTypeIsP(xaAirVValType(xaAirVOpArg1(b), valtbl), "val")) ||
      al_truthy(xaAirVHasFactP(xaAirVValFacts(xaAirVOpArg1(b), valtbl), "immutable"))))) {
    const ty = xaAirVOpArg1(a);
    return (op + (al_eq(btag, sym("var")) ? ":var:" : ":data:") + al_str(xaAirVOpArg1(nth(2n, args))) + ":" + (stringp(ty) ? ty : formatSexp(ty)) + ":" + xaAirVOpArg1(b));
  } else {
    return null;
  }
}

/** Scans for at least two potentially reusable expressions before building predecessor maps. */
export function xaAirOptGvnCandsInsts(insts: unknown, i: unknown, n: unknown, seen: unknown, hi: unknown): unknown {
  if (((i >= n) || (seen >= 2n))) {
    return seen;
  } else {
    const op0 = xaAirInstOp(al_vec_ref(insts, i));
    const op = (stringp(op0) ? op0 : al_str(op0));
    return xaAirOptGvnCandsInsts(insts, al_wrap((i + 1n)), n, (al_truthy(xaAirOptGvnOpP(op, hi)) ? al_wrap((seen + 1n)) : seen), hi);
  }
}

/** Avoids a dataflow pass on functions too small to have a redundant expression. */
export function xaAirOptGvnCandsBlksP(blocks: unknown, b: unknown, nb: unknown, seen: unknown, hi: unknown): unknown {
  if ((seen >= 2n)) {
    return true;
  } else if ((b >= nb)) {
    return null;
  } else {
    const insts = xaAirBlkInsts(al_vec_ref(blocks, b));
    const nseen = xaAirOptGvnCandsInsts(insts, 0n, al_len(insts), seen, hi);
    return xaAirOptGvnCandsBlksP(blocks, al_wrap((b + 1n)), nb, nseen, hi);
  }
}

/**
 * Source blocks are visited once, with all of a source's edges processed together. A duplicate can only be
 * the head of the predecessor list. Do not scan the accumulated fan-in of shared traps and switch targets.
 */
// local
function xaAirOptGvnPredAdd(s: unknown, b: bigint, m: unknown): unknown {
  const prev = m.get(s);
  if (al_eq(prev, sym("handler"))) {
    return m;
  } else if ((pairp(prev) && (head(prev) === b))) {
    return m;
  } else {
    return mapPut(m, s, cons(b, prev));
  }
}

/** Records a source block's blk-ref and sw-arm targets during the single RPO visit to that source. */
// local
function xaAirOptLSpredArgs(args: unknown, b: bigint, blkidx: unknown, spredM: unknown): unknown {
  if ((args === null)) {
    return spredM;
  } else {
    const a = head(args);
    const tag = (pairp(a) ? head(a) : null);
    const s = (al_eq(tag, sym("blk-ref")) ? blkidx.get(nth(1n, a)) : (al_eq(tag, sym("sw-arm")) ? (() => {
      const bref = nth(2n, a);
      if ((pairp(bref) && al_eq(head(bref), sym("blk-ref")))) {
        return blkidx.get(nth(1n, bref));
      } else {
        return null;
      }
    })() : null));
    return xaAirOptLSpredArgs(tail(args), b, blkidx, ((s === null) ? spredM : xaAirOptGvnPredAdd(s, b, spredM)));
  }
}

/** Marks body-level transfers because they do not execute the source block's normal exit. */
export function xaAirOptGvnAbnormalArgs(args: unknown, blkidx: unknown, preds: unknown): unknown {
  if ((args === null)) {
    return preds;
  } else {
    const a = head(args);
    const ref = (al_eq(xaAirVOpTag(a), sym("sw-arm")) ? nth(2n, a) : a);
    const s = (al_eq(xaAirVOpTag(ref), sym("blk-ref")) ? blkidx.get(nth(1n, ref)) : null);
    return xaAirOptGvnAbnormalArgs(tail(args), blkidx, ((s === null) ? preds : mapPut(preds, s, sym("handler"))));
  }
}

/**
 * Marks handler targets so they cannot inherit a source block's normal-exit state.
 * h.case is a body-level dispatch outside the optimizer's normal RPO model; skip GVN for that function.
 */
export function xaAirOptGvnBodyPreds(insts: unknown, i: unknown, n: unknown, blkidx: unknown, preds: unknown): unknown {
  if ((i >= n)) {
    return preds;
  } else {
    const ins = al_vec_ref(insts, i);
    const op = xaAirInstOp(ins);
    if ((al_equal(op, "h.case") || al_eq(op, sym("h.case")))) {
      return null;
    } else if ((al_equal(op, "h.catch.enter") || al_eq(op, sym("h.catch.enter")))) {
      return xaAirOptGvnBodyPreds(insts, al_wrap((i + 1n)), n, blkidx, xaAirOptGvnAbnormalArgs(xaAirInstArgs(ins), blkidx, preds));
    } else {
      return xaAirOptGvnBodyPreds(insts, al_wrap((i + 1n)), n, blkidx, preds);
    }
  }
}

/** Builds predecessor lists from reachable blocks, rejecting unmodelled transfers in the same scan. */
export function xaAirOptGvnPreds(rpo: unknown, blocks: unknown, blkidx: unknown, preds: unknown): unknown {
  if (((preds === null) || (rpo === null))) {
    return preds;
  } else {
    const b = head(rpo);
    const blk = al_vec_ref(blocks, b);
    const term = xaAirBlkTerm(blk);
    const p1 = ((term === null) ? preds : xaAirOptLSpredArgs(xaAirTermArgs(term), b, blkidx, preds));
    const insts = xaAirBlkInsts(blk);
    return xaAirOptGvnPreds(tail(rpo), blocks, blkidx, xaAirOptGvnBodyPreds(insts, 0n, al_len(insts), blkidx, p1));
  }
}

/** Records a value and its guaranteed facts so reuse cannot discard a stronger SSA fact. */
export function xaAirOptGvnDef(dst: unknown, facts: unknown): unknown {
  return [xaAirVDstName(dst), xaAirVDstType(dst), facts];
}

/** Copies an unchanged prefix into a reverse accumulator once GVN first edits a block. */
export function xaAirOptGvnPrefix(insts: unknown, i: unknown, end: unknown, acc: unknown): unknown {
  if ((i >= end)) {
    return acc;
  } else {
    return xaAirOptGvnPrefix(insts, al_wrap((i + 1n)), end, cons(al_vec_ref(insts, i), acc));
  }
}

/** Reuses an available definition or materializes a predicate whose outcome is known on this path. */
// local
function xaAirOptGvnInsts(insts: readonly unknown[], i: bigint, n: bigint, av: unknown, subst: unknown, tests: unknown, acc: unknown, chg: unknown, hi: unknown, valtbl: unknown): unknown {
  if ((i >= n)) {
    return [(al_truthy(chg) ? xaAirListToVec(reverse(acc)) : insts), av, subst, tests, chg];
  } else {
    const orig = al_vec_ref(insts, i);
    const ins = ((al_len(subst) === 0n) ? orig : xaAirOptSubstInst(orig, subst));
    const ia = (pairp(ins) ? tail(ins) : null);
    const dsts0 = (pairp(ia) ? head(ia) : null);
    const ib = (pairp(ia) ? tail(ia) : null);
    const op0 = (pairp(ib) ? head(ib) : null);
    const ic = (pairp(ib) ? tail(ib) : null);
    const iargs = (pairp(ic) ? head(ic) : null);
    const id = (pairp(ic) ? tail(ic) : null);
    const ie = (pairp(id) ? tail(id) : null);
    const op = (stringp(op0) ? op0 : al_str(op0));
    const eligible = xaAirOptGvnOpP(op, hi);
    const dsts = (al_truthy(eligible) ? dsts0 : null);
    const one = (pairp(dsts) && al_bool((tail(dsts) === null)));
    const facts = ((al_truthy(one) && pairp(id)) ? head(id) : null);
    const avM = al_vec_ref(av, 0n);
    const avNonempty = al_bool((al_len(avM) > 0n));
    const attrs = (
      (al_truthy(one) || al_truthy(avNonempty))
        ? (() => {
          const ig = (pairp(ie) ? tail(ie) : null);
          if (pairp(ig)) {
            return head(ig);
          } else {
            return null;
          }
        })()
        : null
    );
    const key = (
      (al_truthy(one) &&
        ((facts === null) ||
          (!(al_truthy(xaAirOptTagsHasP(facts, "unique")) || al_truthy(xaAirOptTagsHasP(facts, "young"))))) &&
        (!al_truthy(xaAirOptGvnSpecialAttrsP(attrs))))
        ? xaAirOptGvnKey(op, iargs, attrs, hi, valtbl)
        : null
    );
    const subChg = (al_truthy(chg) ? chg : al_bool((!(al_eq(orig, ins)))));
    if ((key === null)) {
      const next = (
        (al_truthy(avNonempty) && al_truthy(xaAirOptGvnBarrierP(op, attrs)))
          ? xaAirOptPmapEmpty()
          : av
      );
      const nacc = (al_truthy(chg) ? cons(ins, acc) : (al_truthy(subChg) ? cons(ins, xaAirOptGvnPrefix(insts, 0n, i, null)) : null));
      return xaAirOptGvnInsts(insts, al_wrap((i + 1n)), n, next, subst, tests, nacc, subChg, hi, valtbl);
    } else {
      const dst = head(dsts);
      const name = xaAirVDstName(dst);
      const hit = (al_truthy(avNonempty) ? avM.get(key) : null);
      const pred = (
        al_truthy(hi)
          ? (al_equal(op, "h.is") ? true : (al_equal(op, "h.null?") ? true : xaAirOptHFix2CmpP(op)))
          : (al_equal(op, "l.eq") || (al_equal(op, "l.ne") || al_equal(op, "l.ult")))
      );
      const known = ((al_truthy(pred) && al_truthy(avNonempty)) ? nth(3n, avM.get(("?" + key))) : null);
      if ((!(known === null))) {
        const src = (pairp(ie) ? head(ie) : null);
        const truth = al_eq(known, sym("true"));
        const prefix = (al_truthy(chg) ? acc : xaAirOptGvnPrefix(insts, 0n, i, null));
        return xaAirOptGvnInsts(insts, al_wrap((i + 1n)), n, av, subst, mapPut(tests, name, known), cons(
          (
            al_truthy(hi)
              ? xaAirOptHB1FoldInst(dsts, src, attrs, truth)
              : xaAirOptLB1FoldInst(dsts, src, attrs, truth)
          ),
          prefix
        ), true, hi, valtbl);
      } else if ((pairp(hit) &&
        al_truthy(xaAirTypeEqP(xaAirVDstType(dst), nth(1n, hit))) &&
        ((facts === null) || al_equal(facts, nth(2n, hit))))) {
        return xaAirOptGvnInsts(insts, al_wrap((i + 1n)), n, av, mapPut(subst, name, [sym("var"), head(hit)]), tests, (al_truthy(chg) ? acc : xaAirOptGvnPrefix(insts, 0n, i, null)), true, hi, valtbl);
      } else {
        const nacc = (al_truthy(chg) ? cons(ins, acc) : (al_truthy(subChg) ? cons(ins, xaAirOptGvnPrefix(insts, 0n, i, null)) : null));
        return xaAirOptGvnInsts(insts, al_wrap((i + 1n)), n, ((hit === null) ? xaAirOptPmapAdd(av, key, xaAirOptGvnDef(dst, facts)) : av), subst, (al_truthy(pred) ? mapPut(tests, name, key) : tests), nacc, subChg, hi, valtbl);
      }
    }
  }
}

/** Applies branch outcome (and logical complement for proven-fixnum AIR-H comparisons) on just the corresponding edge. */
export function xaAirOptGvnInEdge(state: unknown, bname: unknown): unknown {
  const av = head(state);
  const br = tail(state);
  if ((br === null)) {
    return av;
  } else {
    const key = nth(0n, br);
    const truth = (al_equal(bname, nth(1n, br)) ? sym("true") : (al_equal(bname, nth(2n, br)) ? sym("false") : null));
    if ((truth === null)) {
      return av;
    } else {
      const def = (al_vec_ref(av, 0n)).get(key);
      const av1 = xaAirOptPmapPut(av, ("?" + key), [head(def), nth(1n, def), nth(2n, def), truth]);
      const nkey = xaAirOptGvnNegKey(key);
      if ((nkey === null)) {
        return av1;
      } else {
        const ndef = (al_vec_ref(av, 0n)).get(nkey);
        const origin = ((ndef === null) ? def : ndef);
        return xaAirOptPmapPut(av1, ("?" + nkey), [
          head(origin),
          nth(1n, origin),
          nth(2n, origin),
          (al_eq(truth, sym("true")) ? sym("false") : sym("true"))
        ]);
      }
    }
  }
}

/**
 * Intersects available definitions at a CFG join. An unvisited predecessor (including a backedge)
 * supplies no facts. Equality of the defining SSA name ensures every retained value dominates.
 */
export function xaAirOptGvnInRest(preds: unknown, exitM: unknown, bname: unknown, av: unknown): unknown {
  if (((preds === null) || (al_len(al_vec_ref(av, 0n)) === 0n))) {
    return av;
  } else {
    const state = exitM.get(head(preds));
    if ((state === null)) {
      return xaAirOptPmapEmpty();
    } else {
      return xaAirOptGvnInRest(tail(preds), exitM, bname, xaAirOptPmapInter(av, xaAirOptGvnInEdge(state, bname)));
    }
  }
}

/** Starts handler or loop-entry paths without facts not proven on each incoming edge. */
export function xaAirOptGvnIn(preds: unknown, exitM: unknown, bname: unknown): unknown {
  if ((!pairp(preds))) {
    return xaAirOptPmapEmpty();
  } else {
    const state = exitM.get(head(preds));
    if ((state === null)) {
      return xaAirOptPmapEmpty();
    } else {
      const av0 = xaAirOptGvnInEdge(state, bname);
      if ((tail(preds) === null)) {
        return av0;
      } else {
        return xaAirOptGvnInRest(tail(preds), exitM, bname, av0);
      }
    }
  }
}

/** Describes a branch only if its defining test is still available after walking the block. */
export function xaAirOptGvnBranch(term: unknown, av: unknown, tests: unknown): unknown {
  if (((!(term === null)) &&
    al_equal(al_str(xaAirTermOp(term)), "br") &&
    (al_len(al_vec_ref(av, 0n)) > 0n))) {
    const args = xaAirTermArgs(term);
    const c = head(args);
    const name = (al_eq(xaAirVOpTag(c), sym("var")) ? xaAirVOpArg1(c) : null);
    const key = ((name === null) ? null : tests.get(name));
    const tn = xaAirVOpArg1(nth(1n, args));
    const fn = xaAirVOpArg1(nth(2n, args));
    if ((stringp(key) && (!(al_equal(tn, fn))) && al_equal(head((al_vec_ref(av, 0n)).get(key)), name))) {
      return [key, tn, fn];
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Folds a branch using its known predicate or collapses two identical edges. */
export function xaAirOptGvnTerm(term: unknown, av: unknown, tests: unknown): unknown {
  if (((!(term === null)) && al_equal(al_str(xaAirTermOp(term)), "br"))) {
    const args = xaAirTermArgs(term);
    const c = head(args);
    const name = (al_eq(xaAirVOpTag(c), sym("var")) ? xaAirVOpArg1(c) : null);
    const key = ((name === null) ? null : tests.get(name));
    const avM = al_vec_ref(av, 0n);
    const edge = ((stringp(key) && (al_len(avM) > 0n)) ? avM.get(("?" + key)) : null);
    const truth = (stringp(key) ? (al_equal(name, head(edge)) ? nth(3n, edge) : null) : key);
    const a = nth(1n, args);
    const b = nth(2n, args);
    if ((al_eq(truth, sym("true")) || al_equal(a, b))) {
      return xaAirMkTerm("jump", [a], xaAirTermSrc(term), xaAirTermAttrs(term));
    } else if (al_eq(truth, sym("false"))) {
      return xaAirMkTerm("jump", [b], xaAirTermSrc(term), xaAirTermAttrs(term));
    } else {
      return term;
    }
  } else {
    return term;
  }
}

/** True when a terminator names no successor block (`ret`, `trap`, tail calls): its block's exit state is never read. */
export function xaAirOptGvnNoSuccP(term: unknown): unknown {
  return ((term === null) ? true : xaAirOptGvnNoBlkrefP(xaAirTermArgs(term)));
}

/** True when no operand is a `blk-ref` or `sw-arm` CFG edge. */
export function xaAirOptGvnNoBlkrefP(args: unknown): unknown {
  if ((args === null)) {
    return true;
  } else if ((pairp(head(args)) &&
    (al_eq(head(head(args)), sym("blk-ref")) || al_eq(head(head(args)), sym("sw-arm"))))) {
    return null;
  } else {
    return xaAirOptGvnNoBlkrefP(tail(args));
  }
}

/**
 * Visits reachable blocks in RPO, keeping separate availability, copy, and predicate tables. An instruction-free
 * terminal (a shared trap or bare `ret`) cannot introduce a normal or exceptional successor. Rewrite any operands but
 * skip its potentially quadratic predecessor intersection, instruction walk, and unused exit-state insertion.
 */
// local
function xaAirOptGvnRpoOpt(rpo: unknown, blocks: readonly unknown[], predM: unknown, exitM: unknown, subst: unknown, tests: unknown, edits: unknown, cfgChg: unknown, hi: unknown, valtbl: unknown, hasHnd: unknown): unknown {
  if ((rpo === null)) {
    return [subst, edits, cfgChg, exitM, tests];
  } else {
    const b = head(rpo);
    const blk = al_vec_ref(blocks, b);
    const ba = (pairp(blk) ? tail(blk) : null);
    const bb = (pairp(ba) ? tail(ba) : null);
    const bname = (pairp(bb) ? head(bb) : null);
    const bc = (pairp(bb) ? tail(bb) : null);
    const bparams = (pairp(bc) ? head(bc) : null);
    const bd = (pairp(bc) ? tail(bc) : null);
    const insts = (pairp(bd) ? head(bd) : null);
    const ni = al_len(insts);
    const be = (pairp(bd) ? tail(bd) : null);
    const term0 = (pairp(be) ? head(be) : null);
    const bf = (pairp(be) ? tail(be) : null);
    const battrs = (pairp(bf) ? head(bf) : null);
    if (((ni === 0n) && al_truthy(xaAirOptGvnNoSuccP(term0)))) {
      const nt = ((al_len(subst) === 0n) ? term0 : xaAirOptSubstTerm(term0, subst));
      const ne = (al_eq(nt, term0) ? edits : mapPut(edits, b, xaAirMkBlk(b, bname, bparams, insts, nt, battrs)));
      return xaAirOptGvnRpoOpt(tail(rpo), blocks, predM, exitM, subst, tests, ne, cfgChg, hi, valtbl, hasHnd);
    } else {
      const preds = (
        ((b === 0n) || (al_truthy(hasHnd) && al_truthy(xaAirOptTagsHasP(battrs, "handler"))))
          ? null
          : predM.get(b)
      );
      const in_ = xaAirOptGvnIn(preds, exitM, bname);
      const ir = xaAirOptGvnInsts(insts, 0n, ni, in_, subst, tests, null, null, hi, valtbl);
      const av = nth(1n, ir);
      const nsubst = nth(2n, ir);
      const ntests = nth(3n, ir);
      const term = ((al_len(nsubst) === 0n) ? term0 : xaAirOptSubstTerm(term0, nsubst));
      const nterm = xaAirOptGvnTerm(term, av, ntests);
      const nedits = (
        (al_truthy(head(tail(tail(tail(tail(ir)))))) || (!(al_eq(nterm, term0))))
          ? mapPut(edits, b, xaAirMkBlk(b, bname, bparams, nth(0n, ir), nterm, battrs))
          : edits
      );
      const br = xaAirOptGvnBranch(nterm, av, ntests);
      return xaAirOptGvnRpoOpt(tail(rpo), blocks, predM, mapPut(exitM, b, cons(av, br)), nsubst, ntests, nedits, (al_truthy(cfgChg) ? cfgChg : al_bool((!(al_eq(nterm, term))))), hi, valtbl, hasHnd);
    }
  }
}

/** Compatibility wrapper running GVN RPO walk with handler checks enabled. */
export function xaAirOptGvnRpo(rpo: unknown, blocks: unknown, predM: unknown, exitM: unknown, subst: unknown, tests: unknown, edits: unknown, cfgChg: unknown, hi: unknown, valtbl: unknown): unknown {
  return xaAirOptGvnRpoOpt(rpo, blocks, predM, exitM, subst, tests, edits, cfgChg, hi, valtbl, true);
}

/** Builds predecessor lists from reachable blocks, skipping instruction scans when no handler/h.case is possible. */
export function xaAirOptGvnPredsOpt(rpo: unknown, blocks: unknown, blkidx: unknown, preds: unknown, scanInstsP: unknown): unknown {
  if (((preds === null) || (rpo === null))) {
    return preds;
  } else {
    const b = head(rpo);
    const blk = al_vec_ref(blocks, b);
    const ba = (pairp(blk) ? tail(blk) : null);
    const bb = (pairp(ba) ? tail(ba) : null);
    const bc = (pairp(bb) ? tail(bb) : null);
    const bd = (pairp(bc) ? tail(bc) : null);
    const be = (pairp(bd) ? tail(bd) : null);
    const term = (pairp(be) ? head(be) : null);
    const p1 = ((term === null) ? preds : xaAirOptLSpredArgs(xaAirTermArgs(term), b, blkidx, preds));
    const p2 = (
      al_truthy(scanInstsP)
        ? (() => {
          const insts = (pairp(bd) ? head(bd) : null);
          return xaAirOptGvnBodyPreds(insts, 0n, al_len(insts), blkidx, p1);
        })()
        : p1
    );
    return xaAirOptGvnPredsOpt(tail(rpo), blocks, blkidx, p2, scanInstsP);
  }
}

/**
 * Runs availability-driven GVN and branch folding with precomputed has-hnd and scan-body-p; returns (blocks changed
 * cfg-changed rpo-pair aux), preserving any RPO rebuilt here when edges did not change. aux is the
 * (exit-m tests pred-m rpo-pair cfg-changed) dataflow state for the jump threader whenever the RPO walk ran, else nil.
 */
export function xaAirOptGvnOptAux(blocks: unknown, blkidx: unknown, rrOpt: unknown, hi: unknown, valtbl: unknown, hasHnd: unknown, scanBodyP: unknown): unknown {
  const nb = al_len(blocks);
  if ((!(al_truthy(xaAirOptGvnCandsBlksP(blocks, 0n, nb, 0n, hi))))) {
    return [blocks, null, null, rrOpt, null];
  } else {
    const rrIn = ((rrOpt === null) ? xaAirOptBlksRpoOpt(blocks, blkidx, hasHnd) : rrOpt);
    const rpo = head(rrIn);
    const predM = xaAirOptGvnPredsOpt(rpo, blocks, blkidx, new Map(), (al_truthy(hi) ? hi : (al_truthy(hasHnd) ? hasHnd : scanBodyP)));
    if ((predM === null)) {
      return [blocks, null, null, rrIn, null];
    } else {
      const rr = xaAirOptGvnRpoOpt(rpo, blocks, predM, new Map(), new Map(), new Map(), new Map(), null, hi, valtbl, hasHnd);
      const subst = nth(0n, rr);
      const edits = nth(1n, rr);
      const aux = [nth(3n, rr), nth(4n, rr), predM, rrIn, nth(2n, rr)];
      if ((al_len(edits) === 0n)) {
        return [blocks, null, null, rrIn, aux];
      } else {
        const merged = xaAirOptHMergeBlks(blocks, 0n, nb, edits, null);
        const allVis = al_bool((xaListLen(rpo) === nb));
        const cfgChg = nth(2n, rr);
        return [
          (
            ((al_len(subst) === 0n) || al_truthy(allVis))
              ? merged
              : xaAirOptApplySubstBlks(merged, 0n, nb, subst, null)
          ),
          true,
          cfgChg,
          (al_truthy(cfgChg) ? null : rrIn),
          aux
        ];
      }
    }
  }
}

/**
 * Runs availability-driven GVN and branch folding with precomputed has-hnd and scan-body-p;
 * returns (blocks changed cfg-changed rpo-pair) preserving any RPO rebuilt here when edges did not change.
 */
export function xaAirOptGvnOpt(blocks: unknown, blkidx: unknown, rrOpt: unknown, hi: unknown, valtbl: unknown, hasHnd: unknown, scanBodyP: unknown): unknown {
  const r = xaAirOptGvnOptAux(blocks, blkidx, rrOpt, hi, valtbl, hasHnd, scanBodyP);
  return [nth(0n, r), nth(1n, r), nth(2n, r), nth(3n, r)];
}

/**
 * Jump threading over GVN facts (AIR-H and AIR-L)
 * A join instruction can be bypassed only when it is pure: no effects, no op flags, not protected, no explicit effects.
 */
export function xaAirOptJtPureInstsP(insts: unknown, i: unknown, n: unknown): unknown {
  if ((i >= n)) {
    return true;
  } else {
    const ins = al_vec_ref(insts, i);
    const op0 = xaAirInstOp(ins);
    const op = (stringp(op0) ? op0 : al_str(op0));
    const attrs = xaAirInstAttrs(ins);
    const info = xaAirOpInfo(op);
    if (((!(info === null)) &&
      (((nth(4n, info) === 0n) && (nth(5n, info) === 0n)) ||
        (al_truthy(xaAirOptHFix2CmpP(op)) && al_truthy(xaAirOptHBothFixAttrsP(attrs)))) &&
      (!al_truthy(xaAirOptProtectedOpP(op))) &&
      (!al_truthy(xaAirOptGvnSpecialAttrsP(attrs))))) {
      return xaAirOptJtPureInstsP(insts, al_wrap((i + 1n)), n);
    } else {
      return null;
    }
  }
}

/**
 * Returns (cond-name t-ref f-ref) when a block is a bypassable two-way join: not a handler or a loop header, at most
 * `lim` pure instructions, and a `br` on a var between two distinct blk-refs that are not the block itself.
 */
export function xaAirOptJtCand(blk: unknown, lim: bigint): unknown {
  const term = xaAirBlkTerm(blk);
  const insts = xaAirBlkInsts(blk);
  const battrs = xaAirBlkAttrs(blk);
  const bname = xaAirBlkName(blk);
  if (((!(term === null)) &&
    al_equal(al_str(xaAirTermOp(term)), "br") &&
    (al_len(insts) <= lim) &&
    (!(al_truthy(xaAirOptTagsHasP(battrs, "handler")))) &&
    (!(al_truthy(xaAirOptTagsHasP(battrs, "loop-header")))))) {
    const targs = xaAirTermArgs(term);
    const c = nth(0n, targs);
    const tr = nth(1n, targs);
    const fr = nth(2n, targs);
    if ((al_eq(xaAirVOpTag(c), sym("var")) &&
      al_eq(xaAirVOpTag(tr), sym("blk-ref")) &&
      al_eq(xaAirVOpTag(fr), sym("blk-ref")) &&
      (!(al_equal(xaAirVOpArg1(tr), xaAirVOpArg1(fr)))) &&
      (!(al_equal(xaAirVOpArg1(tr), bname))) &&
      (!(al_equal(xaAirVOpArg1(fr), bname))) &&
      al_truthy(xaAirOptJtPureInstsP(insts, 0n, al_len(insts))))) {
      return [xaAirVOpArg1(c), tr, fr];
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/**
 * Lists non-entry candidate joins: up to eight instructions at AIR-H, or no params or instructions at AIR-L.
 * Reject CFG backedges even without a loop-header attr: incoming args and GVN facts can refer to a prior
 * execution of the join, but the edge evaluator keys both executions by the same SSA names.
 */
export function xaAirOptJtFindCands(blocks: unknown, b: unknown, nb: unknown, predM: unknown, rpoNum: unknown, hi: unknown, acc: unknown): unknown {
  if ((b >= nb)) {
    return acc;
  } else {
    const blk = al_vec_ref(blocks, b);
    const lim = (al_truthy(hi) ? 8n : 0n);
    const ps = (
      ((b > 0n) &&
        (al_len(xaAirBlkInsts(blk)) <= lim) &&
        (al_truthy(hi) || (xaAirBlkParams(blk) === null)))
        ? predM.get(b)
        : null
    );
    const cand = (
      (pairp(ps) &&
        pairp(tail(ps)) &&
        (!(al_truthy(xaAirOptHHasBackedgeP(ps, xaAirOptRnGet(rpoNum, b), rpoNum)))))
        ? xaAirOptJtCand(blk, lim)
        : null
    );
    return xaAirOptJtFindCands(blocks, al_wrap((b + 1n)), nb, predM, rpoNum, hi, ((cand === null) ? acc : cons(cons(b, cand), acc)));
  }
}

/** Low three bits (the tag) of an integer word, BigInt-safe so an out-of-range constant can never reach `fxand`. */
export function xaAirOptJtLow3(n: unknown): unknown {
  if (al_truthy(xaAirLFixnumFits(n))) {
    return (n & 7n);
  } else {
    const r = al_mod(n, 8n);
    if ((r < 0n)) {
      return (r + 8n);
    } else {
      return r;
    }
  }
}

/**
 * Value info used by threading evaluation: ('b . n) exact word bits (always fixnum-sized), ('t . k) known low-3-bit
 * tag, or nil. Reads an immediate as a raw i64 (`raw`, AIR-L ops) or as a tagged fixnum (AIR-H ops and h.const);
 * a fixnum outside +-2^57 has a tagged word beyond the fixnum range, so it yields only its tag 0.
 */
export function xaAirOptJtImmInfo(o: unknown, raw: unknown): unknown {
  const tg = xaAirVOpTag(o);
  if (al_eq(tg, sym("imm-i"))) {
    const n = xaAirVOpArg1(o);
    if ((!(numberp(n) && (!f64p(n)) && al_truthy(xaAirLFixnumFits(n))))) {
      return null;
    } else if (al_truthy(raw)) {
      return cons(sym("b"), n);
    } else if (((n >= -144115188075855872n) && (n <= 144115188075855871n))) {
      return cons(sym("b"), (n * 8n));
    } else {
      return cons(true, 0n);
    }
  } else if (al_eq(tg, sym("imm-nil"))) {
    return cons(sym("b"), 7n);
  } else if ((al_eq(tg, sym("imm-t")) || al_eq(tg, sym("imm-sym")))) {
    return xaAirOptJtFactsInfo([["kind", "symbol"]]);
  } else {
    return null;
  }
}

/** Derives value info from a fact list (fix, tag or kind facts); a tag-7 value is exactly nil. */
export function xaAirOptJtFactsInfo(flist: unknown): unknown {
  const tg = xaAirOptHFactsKnownTag(flist);
  if ((tg === 7n)) {
    return cons(sym("b"), 7n);
  } else if ((tg >= 0n)) {
    return cons(true, tg);
  } else {
    return null;
  }
}

/** Value info proven by a val-producing definition: constants, pointer tagging, fixnum words, or its facts. */
export function xaAirOptJtDefInfo(ins: unknown): unknown {
  const op0 = xaAirInstOp(ins);
  const op = (stringp(op0) ? op0 : al_str(op0));
  const args = xaAirInstArgs(ins);
  if ((al_equal(op, "h.const") && pairp(args))) {
    const ci = xaAirOptJtImmInfo(head(args), null);
    if ((ci === null)) {
      return xaAirOptJtFactsInfo(xaAirInstFacts(ins));
    } else {
      return ci;
    }
  } else if ((al_equal(op, "l.tag") &&
    pairp(args) &&
    pairp(tail(args)) &&
    al_eq(xaAirVOpTag(nth(1n, args)), sym("imm-i")))) {
    const tg = xaAirVOpArg1(nth(1n, args));
    if ((!(numberp(tg) && (tg >= 0n) && (tg <= 6n)))) {
      return null;
    } else {
      return cons(true, tg);
    }
  } else if (al_equal(op, "l.fix.word")) {
    return cons(true, 0n);
  } else {
    return xaAirOptJtFactsInfo(xaAirInstFacts(ins));
  }
}

/** Records value info for val block parameters carrying fix/tag/kind facts. */
export function xaAirOptJtParamInfo(params: unknown, cst: unknown): unknown {
  if ((params === null)) {
    return cst;
  } else {
    const p = head(params);
    const inf = (al_equal(al_str(xaAirVParamType(p)), "val") ? xaAirOptJtFactsInfo(xaAirVParamFacts(p)) : null);
    return xaAirOptJtParamInfo(tail(params), ((inf === null) ? cst : mapPut(cst, xaAirVParamName(p), inf)));
  }
}

/** Records value info for every single-destination val definition in a block's instructions. */
export function xaAirOptJtInstInfo(insts: unknown, i: unknown, n: unknown, cst: unknown): unknown {
  if ((i >= n)) {
    return cst;
  } else {
    const ins = al_vec_ref(insts, i);
    const dsts = xaAirInstDsts(ins);
    const inf = (
      (pairp(dsts) && (tail(dsts) === null) && al_equal(al_str(xaAirVDstType(head(dsts))), "val"))
        ? xaAirOptJtDefInfo(ins)
        : null
    );
    return xaAirOptJtInstInfo(insts, al_wrap((i + 1n)), n, ((inf === null) ? cst : mapPut(cst, xaAirVDstName(head(dsts)), inf)));
  }
}

/** Records value info for one block's parameters and instructions unless the block was already scanned. */
export function xaAirOptJtScanBlk(blocks: unknown, b: unknown, cst: unknown): unknown {
  if ((!(cst.get(b) === null))) {
    return cst;
  } else {
    const blk = al_vec_ref(blocks, b);
    const c1 = xaAirOptJtParamInfo(xaAirBlkParams(blk), mapPut(cst, b, true));
    const insts = xaAirBlkInsts(blk);
    return xaAirOptJtInstInfo(insts, 0n, al_len(insts), c1);
  }
}

/** Records value info for a list of block ids. */
export function xaAirOptJtScanBlks(blocks: unknown, bs: unknown, cst: unknown): unknown {
  if ((!pairp(bs))) {
    return cst;
  } else {
    return xaAirOptJtScanBlks(blocks, tail(bs), xaAirOptJtScanBlk(blocks, head(bs), cst));
  }
}

/**
 * Builds the name -> value-info map from candidate joins and their predecessors only (where edge constants are
 * defined), keeping the threader linear in the size of the candidate neighbourhoods. AIR-H only: AIR-L joins have no
 * parameters, so constant operands could not differ between incoming edges.
 */
export function xaAirOptJtConstScan(cands: unknown, blocks: unknown, predM: unknown, cst: unknown): unknown {
  if ((cands === null)) {
    return cst;
  } else {
    const b = head(head(cands));
    return xaAirOptJtConstScan(tail(cands), blocks, predM, xaAirOptJtScanBlks(blocks, predM.get(b), xaAirOptJtScanBlk(blocks, b, cst)));
  }
}

/**
 * Resolves an operand to value info: evaluated join results first, then scanned definitions, declared facts, and
 * immediates. `cst` is (info-map . valtbl).
 */
export function xaAirOptJtInfo(o: unknown, raw: unknown, kap: unknown, cst: unknown): unknown {
  if (al_eq(xaAirVOpTag(o), sym("var"))) {
    const nm = xaAirVOpArg1(o);
    const k = xaAirOptJtAget(kap, nm);
    if ((!(k === null))) {
      return k;
    } else {
      const c = head(cst).get(nm);
      if ((c === null)) {
        return xaAirOptJtValFactsInfo(nm, tail(cst));
      } else {
        return c;
      }
    }
  } else {
    return xaAirOptJtImmInfo(o, raw);
  }
}

/** Value info from the declared facts of a val-typed SSA name, or nil for any other type. */
export function xaAirOptJtValFactsInfo(nm: unknown, valtbl: unknown): unknown {
  const e = xaAirVValEntry(nm, valtbl);
  if ((pairp(e) && al_truthy(xaAirVTypeIsP(nth(1n, e), "val")))) {
    return xaAirOptJtFactsInfo(nth(2n, e));
  } else {
    return null;
  }
}

/** Wraps a boolean as exact b1 value info. */
export function xaAirOptJtB1(v: unknown): unknown {
  return cons(sym("b"), (al_truthy(v) ? 1n : 0n));
}

/** Equality (`eqp`) or inequality of two operands: same var, two exact words, or a word whose tag rules out the other. */
export function xaAirOptJtEqInfo(eqp: unknown, a0: unknown, a1: unknown, a: unknown, b: unknown): unknown {
  const same = ((al_eq(xaAirVOpTag(a0), sym("var")) &&
    al_eq(xaAirVOpTag(a1), sym("var")) &&
    al_equal(xaAirVOpArg1(a0), xaAirVOpArg1(a1))) ? sym("yes") : (((a === null) || (b === null)) ? null : ((al_eq(head(a), sym("b")) && al_eq(head(b), sym("b"))) ? ((tail(a) === tail(b)) ? sym("yes") : sym("no")) : ((al_eq(head(a), sym("b")) && al_eq(head(b), true)) ? ((xaAirOptJtLow3(tail(a)) === tail(b)) ? null : sym("no")) : ((al_eq(head(a), true) && al_eq(head(b), sym("b"))) ? ((xaAirOptJtLow3(tail(b)) === tail(a)) ? null : sym("no")) : ((!(tail(a) === tail(b))) ? sym("no") : null))))));
  if ((same === null)) {
    return null;
  } else {
    return xaAirOptJtB1((al_truthy(eqp) ? al_eq(same, sym("yes")) : al_eq(same, sym("no"))));
  }
}

/** Bitwise and of two infos: fixnum-sized exact words fold, and masking a word with 7 yields its tag. */
export function xaAirOptJtAndInfo(a: unknown, b: unknown): unknown {
  if ((al_eq(head(a), sym("b")) && al_eq(head(b), sym("b")))) {
    if ((al_truthy(xaAirLFixnumFits(tail(a))) && al_truthy(xaAirLFixnumFits(tail(b))))) {
      return cons(sym("b"), (tail(a) & tail(b)));
    } else if ((tail(b) === 7n)) {
      return cons(sym("b"), xaAirOptJtLow3(tail(a)));
    } else if ((tail(a) === 7n)) {
      return cons(sym("b"), xaAirOptJtLow3(tail(b)));
    } else {
      return null;
    }
  } else if ((al_eq(head(a), true) && al_eq(head(b), sym("b")) && (tail(b) === 7n))) {
    return cons(sym("b"), tail(a));
  } else if ((al_eq(head(a), sym("b")) && al_eq(head(b), true) && (tail(a) === 7n))) {
    return cons(sym("b"), tail(b));
  } else {
    return null;
  }
}

/** Folds `h.is kind x` from x's value info through the AIR-H fact satisfaction and disjointness rules. */
export function xaAirOptJtIsInfo(kind: unknown, x: unknown): unknown {
  if ((x === null)) {
    return null;
  } else {
    const tg = (al_eq(head(x), sym("b")) ? xaAirOptJtLow3(tail(x)) : tail(x));
    const f = ((tg === 0n) ? "fix" : ["tag", tg]);
    if (al_truthy(xaAirOptHFactSatisfyP(f, kind))) {
      return xaAirOptJtB1(true);
    } else if (al_truthy(xaAirOptHFactDisjointP(f, kind))) {
      return xaAirOptJtB1(null);
    } else {
      return null;
    }
  }
}

/**
 * Evaluates one pure join instruction (operands already parameter-substituted) to value info, or nil when unknown.
 * `dty` is the result type and `oty` the operand type of a raw AIR-L op: arithmetic, masking and ordered comparisons
 * are evaluated only at i64, since narrower integer types wrap, and exact-word equality only on i64, val or ptr words.
 * `l.fix.word` clears the low three bits (as both backends do).
 */
export function xaAirOptJtEvalOp(op: unknown, args: unknown, kap: unknown, cst: unknown, dty: unknown, oty: unknown): unknown {
  const raw = (al_bool((al_len(op) > 1n)) && al_bool((al_at(op, 0n) === 108n)));
  const a0 = (pairp(args) ? head(args) : null);
  const a1 = ((pairp(args) && pairp(tail(args))) ? nth(1n, args) : null);
  const a = ((a0 === null) ? null : xaAirOptJtInfo(a0, raw, kap, cst));
  const b = ((a1 === null) ? null : xaAirOptJtInfo(a1, raw, kap, cst));
  if (al_equal(op, "h.const")) {
    return a;
  } else if (al_equal(op, "l.val.bits")) {
    if (al_eq(xaAirVOpTag(a0), sym("var"))) {
      return a;
    } else {
      return null;
    }
  } else if (al_equal(op, "l.fix.word")) {
    if ((pairp(a) && al_eq(head(a), sym("b")))) {
      return cons(sym("b"), (tail(a) - xaAirOptJtLow3(tail(a))));
    } else {
      return cons(true, 0n);
    }
  } else if (al_equal(op, "h.null?")) {
    if ((a === null)) {
      return null;
    } else if (al_eq(head(a), sym("b"))) {
      return xaAirOptJtB1(al_bool((tail(a) === 7n)));
    } else {
      return xaAirOptJtB1(al_bool((tail(a) === 7n)));
    }
  } else if (al_equal(op, "h.is")) {
    if (al_eq(xaAirVOpTag(a0), sym("imm-kind"))) {
      return xaAirOptJtIsInfo(xaAirVOpArg1(a0), b);
    } else {
      return null;
    }
  } else if ((al_equal(op, "h.eq") || al_equal(op, "h.ne"))) {
    return xaAirOptJtEqInfo(al_equal(op, "h.eq"), a0, a1, a, b);
  } else if ((al_equal(op, "l.eq") || al_equal(op, "l.ne"))) {
    const ok = al_or(
      xaAirVTypeIsP(oty, "i64"),
      () => al_or(xaAirVTypeIsP(oty, "val"), () => xaAirVTypeIsP(oty, "ptr"))
    );
    return xaAirOptJtEqInfo(al_equal(op, "l.eq"), a0, a1, (al_truthy(ok) ? a : null), (al_truthy(ok) ? b : null));
  } else if (((a === null) || (b === null))) {
    return null;
  } else if (al_equal(op, "l.and")) {
    if (al_truthy(xaAirVTypeIsP(dty, "i64"))) {
      return xaAirOptJtAndInfo(a, b);
    } else {
      return null;
    }
  } else if ((!(al_eq(head(a), sym("b")) && al_eq(head(b), sym("b"))))) {
    return null;
  } else if (al_truthy(xaAirOptLCmpOpP(op))) {
    if (al_truthy(xaAirVTypeIsP(oty, "i64"))) {
      return xaAirOptJtB1(tail(xaAirOptLEvalCmp(op, tail(a), tail(b))));
    } else {
      return null;
    }
  } else if (al_truthy(xaAirOptLBinOpP(op))) {
    if (al_truthy(xaAirVTypeIsP(dty, "i64"))) {
      const r = xaAirOptLEvalBin(op, tail(a), tail(b));
      if ((r === null)) {
        return null;
      } else {
        return cons(sym("b"), tail(r));
      }
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Type of the first SSA var among an instruction's operands, or nil when it has none. */
export function xaAirOptJtOpndTy(args: unknown, valtbl: unknown): unknown {
  if ((args === null)) {
    return null;
  } else if (al_eq(xaAirVOpTag(head(args)), sym("var"))) {
    return xaAirVValType(xaAirVOpArg1(head(args)), valtbl);
  } else {
    return xaAirOptJtOpndTy(tail(args), valtbl);
  }
}

/** Looks up a name in a small association list of (name . value) bindings, or nil. */
export function xaAirOptJtAget(al: unknown, nm: unknown): unknown {
  if ((al === null)) {
    return null;
  } else if (al_equal(head(head(al)), nm)) {
    return tail(head(al));
  } else {
    return xaAirOptJtAget(tail(al), nm);
  }
}

/** Tests whether an operand list mentions a var bound in `sig`. */
export function xaAirOptJtArgsBoundP(args: unknown, sig: unknown): unknown {
  if ((args === null)) {
    return null;
  } else if ((al_eq(xaAirVOpTag(head(args)), sym("var")) &&
    (!(xaAirOptJtAget(sig, xaAirVOpArg1(head(args))) === null)))) {
    return true;
  } else {
    return xaAirOptJtArgsBoundP(tail(args), sig);
  }
}

/** Substitutes join parameters (and earlier reused join results) in an operand list, keeping it when none applies. */
export function xaAirOptJtSubstArgs(args: unknown, sig: unknown): unknown {
  if (((sig === null) || (!(al_truthy(xaAirOptJtArgsBoundP(args, sig)))))) {
    return args;
  } else {
    return xaAirOptJtSubstArgsLoop(args, sig, null);
  }
}

/** Rebuilds an operand list with `sig` bindings applied. */
export function xaAirOptJtSubstArgsLoop(args: unknown, sig: unknown, acc: unknown): unknown {
  if ((args === null)) {
    return reverse(acc);
  } else {
    const a = head(args);
    const r = (al_eq(xaAirVOpTag(a), sym("var")) ? xaAirOptJtAget(sig, xaAirVOpArg1(a)) : null);
    return xaAirOptJtSubstArgsLoop(tail(args), sig, cons(((r === null) ? a : r), acc));
  }
}

/** Truth of GVN predicate `key` (or its logical complement) on the edge from a predecessor with exit state `st` into `bname`. */
export function xaAirOptJtKeyTruth(st: unknown, bname: unknown, key: unknown): unknown {
  const e = (al_vec_ref(head(st), 0n)).get(("?" + key));
  const tr = (pairp(e) ? nth(3n, e) : null);
  const br = tail(st);
  if ((!(tr === null))) {
    return tr;
  } else if (((br === null) || al_equal(nth(1n, br), nth(2n, br)))) {
    return null;
  } else if (al_equal(nth(0n, br), key)) {
    if (al_equal(bname, nth(1n, br))) {
      return sym("true");
    } else if (al_equal(bname, nth(2n, br))) {
      return sym("false");
    } else {
      return null;
    }
  } else {
    const nk = xaAirOptGvnNegKey(key);
    if (((!(nk === null)) && al_equal(nth(0n, br), nk))) {
      if (al_equal(bname, nth(1n, br))) {
        return sym("false");
      } else if (al_equal(bname, nth(2n, br))) {
        return sym("true");
      } else {
        return null;
      }
    } else {
      return null;
    }
  }
}

/**
 * Evaluates a join block's instructions along one edge: exact infos where computable, else GVN predicate truths and
 * available equivalent values from the predecessor's exit state `st`. `sig` and `kap` are association lists.
 * Returns (sig . kap).
 */
export function xaAirOptJtEvalInsts(insts: unknown, i: unknown, n: unknown, sig: unknown, kap: unknown, st: unknown, bname: unknown, hi: unknown, valtbl: unknown, cst: unknown): unknown {
  if ((i >= n)) {
    return cons(sig, kap);
  } else {
    const ins = al_vec_ref(insts, i);
    const op0 = xaAirInstOp(ins);
    const op = (stringp(op0) ? op0 : al_str(op0));
    const dsts = xaAirInstDsts(ins);
    const d0 = ((pairp(dsts) && (tail(dsts) === null)) ? xaAirVDstName(head(dsts)) : null);
    const args0 = xaAirInstArgs(ins);
    const args = xaAirOptJtSubstArgs(args0, sig);
    const rawP = (al_bool((al_len(op) > 1n)) && al_bool((al_at(op, 0n) === 108n)));
    const info = (
      (d0 === null)
        ? null
        : xaAirOptJtEvalOp(op, args, kap, cst, (al_truthy(rawP) ? xaAirVDstType(head(dsts)) : null), (al_truthy(rawP) ? xaAirOptJtOpndTy(args0, valtbl) : null))
    );
    const key = (
      (stringp(d0) && al_truthy(xaAirOptGvnOpP(op, hi)))
        ? xaAirOptGvnKey(op, args, xaAirInstAttrs(ins), hi, valtbl)
        : null
    );
    const tr = ((key === null) ? null : xaAirOptJtKeyTruth(st, bname, key));
    const hit = ((key === null) ? null : (al_vec_ref(head(st), 0n)).get(key));
    return xaAirOptJtEvalInsts(insts, al_wrap((i + 1n)), n, (pairp(hit) ? cons(cons(d0, [sym("var"), head(hit)]), sig) : sig), (((!(info === null)) && pairp(hit)) ? cons(cons(d0, info), cons(cons(head(hit), info), kap)) : ((!(info === null)) ? cons(cons(d0, info), kap) : (al_eq(tr, sym("true")) ? cons(cons(d0, xaAirOptJtB1(true)), kap) : (al_eq(tr, sym("false")) ? cons(cons(d0, xaAirOptJtB1(null)), kap) : kap)))), st, bname, hi, valtbl, cst);
  }
}

/**
 * Decides a join's branch condition on one edge: exact evaluated info, else the GVN predicate truth of the
 * (substituted) condition on the edge. Returns 'true, 'false or nil.
 */
export function xaAirOptJtCondTruth(c: unknown, sig: unknown, kap: unknown, tests: unknown, st: unknown, bname: unknown, cst: unknown): unknown {
  const r = xaAirOptJtAget(sig, c);
  const cop = ((r === null) ? [sym("var"), c] : r);
  const inf = xaAirOptJtInfo(cop, true, kap, cst);
  if ((pairp(inf) && al_eq(head(inf), sym("b")) && (tail(inf) === 0n))) {
    return sym("false");
  } else if ((pairp(inf) && al_eq(head(inf), sym("b")) && (tail(inf) === 1n))) {
    return sym("true");
  } else if ((!(al_eq(xaAirVOpTag(cop), sym("var"))))) {
    return null;
  } else {
    const tk = tests.get(xaAirVOpArg1(cop));
    if (stringp(tk)) {
      return xaAirOptJtKeyTruth(st, bname, tk);
    } else if ((al_eq(tk, sym("true")) || al_eq(tk, sym("false")))) {
      return tk;
    } else {
      return null;
    }
  }
}

/** Returns a predecessor terminator's single blk-ref to block `bname` (jump or br only), or nil. */
export function xaAirOptJtEdgeRef(pblk: unknown, bname: unknown): unknown {
  const term = xaAirBlkTerm(pblk);
  if ((term === null)) {
    return null;
  } else {
    const top = al_str(xaAirTermOp(term));
    if ((!(al_equal(top, "jump") || al_equal(top, "br")))) {
      return null;
    } else {
      return xaAirOptJtEdgeRefLoop(xaAirTermArgs(term), bname, null, 0n);
    }
  }
}

/** Scans terminator operands for blk-refs to `bname`, returning the ref only when there is exactly one. */
export function xaAirOptJtEdgeRefLoop(args: unknown, bname: unknown, found: unknown, cnt: bigint): unknown {
  if ((args === null)) {
    if ((cnt === 1n)) {
      return found;
    } else {
      return null;
    }
  } else if ((al_eq(xaAirVOpTag(head(args)), sym("blk-ref")) && al_equal(xaAirVOpArg1(head(args)), bname))) {
    return xaAirOptJtEdgeRefLoop(tail(args), bname, head(args), al_wrap((cnt + 1n)));
  } else {
    return xaAirOptJtEdgeRefLoop(tail(args), bname, found, cnt);
  }
}

/** Binds join parameter names to a predecessor's edge arguments as an association list. */
export function xaAirOptJtBindParams(params: unknown, args: unknown, sig: unknown): unknown {
  if (((params === null) || (args === null))) {
    return sig;
  } else {
    return xaAirOptJtBindParams(tail(params), tail(args), cons(cons(xaAirVParamName(head(params)), head(args)), sig));
  }
}

/**
 * Decides one predecessor edge into candidate `cand` = (b c t-ref f-ref): returns (p b s-ref o-name sig0) when the
 * branch outcome is known on that edge, else nil.
 */
export function xaAirOptJtDecideEdge(p: unknown, pref: unknown, cand: unknown, blk: unknown, st: unknown, tests: unknown, cst: unknown, hi: unknown, valtbl: unknown): unknown {
  const bparams = xaAirBlkParams(blk);
  const pargs = xaAirVOpArg2(pref);
  if ((!(xaListLen(bparams) === xaListLen(pargs)))) {
    return null;
  } else {
    const sig0 = xaAirOptJtBindParams(bparams, pargs, null);
    const bname = xaAirBlkName(blk);
    const insts = xaAirBlkInsts(blk);
    const ev = xaAirOptJtEvalInsts(insts, 0n, al_len(insts), sig0, null, st, bname, hi, valtbl, cst);
    const truth = xaAirOptJtCondTruth(nth(1n, cand), head(ev), tail(ev), tests, st, bname, cst);
    const tref = nth(2n, cand);
    const fref = nth(3n, cand);
    if (al_eq(truth, sym("true"))) {
      return [p, head(cand), tref, xaAirVOpArg1(fref), sig0];
    } else if (al_eq(truth, sym("false"))) {
      return [p, head(cand), fref, xaAirVOpArg1(tref), sig0];
    } else {
      return null;
    }
  }
}

/** Collects the decided predecessor edges of one candidate join. */
export function xaAirOptJtDecidePreds(preds: unknown, cand: unknown, blk: unknown, blocks: unknown, exitM: unknown, tests: unknown, cst: unknown, hi: unknown, valtbl: unknown, acc: unknown): unknown {
  if ((preds === null)) {
    return acc;
  } else {
    const p = head(preds);
    const st = exitM.get(p);
    const pref = (
      ((st === null) ||
        ((xaAirBlkParams(blk) === null) &&
          (tail(st) === null) &&
          (al_len(al_vec_ref(head(st), 0n)) === 0n)))
        ? null
        : xaAirOptJtEdgeRef(al_vec_ref(blocks, p), xaAirBlkName(blk))
    );
    const dec = ((pref === null) ? null : xaAirOptJtDecideEdge(p, pref, cand, blk, st, tests, cst, hi, valtbl));
    return xaAirOptJtDecidePreds(tail(preds), cand, blk, blocks, exitM, tests, cst, hi, valtbl, ((dec === null) ? acc : cons(dec, acc)));
  }
}

/** Collects decided edges across all candidate joins. */
export function xaAirOptJtDecideCands(cands: unknown, blocks: unknown, exitM: unknown, tests: unknown, predM: unknown, cst: unknown, hi: unknown, valtbl: unknown, acc: unknown): unknown {
  if ((cands === null)) {
    return acc;
  } else {
    const cand = head(cands);
    return xaAirOptJtDecideCands(tail(cands), blocks, exitM, tests, predM, cst, hi, valtbl, xaAirOptJtDecidePreds(predM.get(head(cand)), cand, al_vec_ref(blocks, head(cand)), blocks, exitM, tests, cst, hi, valtbl, acc));
  }
}

/** Maps a block's parameter and destination names to its id. */
export function xaAirOptJtBlkDefs(insts: unknown, i: unknown, n: unknown, b: unknown, m: unknown): unknown {
  if ((i >= n)) {
    return m;
  } else {
    return xaAirOptJtBlkDefs(insts, al_wrap((i + 1n)), n, b, xaAirOptJtDstsPut(xaAirInstDsts(al_vec_ref(insts, i)), b, m));
  }
}

/** Maps each destination name to block id `b`. */
export function xaAirOptJtDstsPut(dsts: unknown, b: unknown, m: unknown): unknown {
  if ((dsts === null)) {
    return m;
  } else {
    return xaAirOptJtDstsPut(tail(dsts), b, mapPut(m, xaAirVDstName(head(dsts)), b));
  }
}

/** Maps each block parameter name to block id `b`. */
export function xaAirOptJtParamsPut(params: unknown, b: unknown, m: unknown): unknown {
  if ((params === null)) {
    return m;
  } else {
    return xaAirOptJtParamsPut(tail(params), b, mapPut(m, xaAirVParamName(head(params)), b));
  }
}

/** Maps every name defined by a decided join (parameters and instruction results) to the join's id. */
export function xaAirOptJtDefsMap(decs: unknown, blocks: unknown, m: unknown): unknown {
  if ((decs === null)) {
    return m;
  } else {
    const b = nth(1n, head(decs));
    const blk = al_vec_ref(blocks, b);
    const insts = xaAirBlkInsts(blk);
    return xaAirOptJtDefsMap(tail(decs), blocks, xaAirOptJtBlkDefs(insts, 0n, al_len(insts), b, xaAirOptJtParamsPut(xaAirBlkParams(blk), b, m)));
  }
}

/** Records block `b` as a use site of the decided join defining SSA name `nm` (other than the join itself). */
export function xaAirOptJtUseName(nm: unknown, b: unknown, defsM: unknown, acc: unknown): unknown {
  const d = defsM.get(nm);
  if (((d === null) || (d === b))) {
    return acc;
  } else {
    const prev = acc.get(d);
    if ((pairp(prev) && (head(prev) === b))) {
      return acc;
    } else {
      return mapPut(acc, d, cons(b, prev));
    }
  }
}

/** Records use sites for the SSA names among a blk-ref's edge arguments. */
export function xaAirOptJtUseArgs(args: unknown, b: unknown, defsM: unknown, acc: unknown): unknown {
  if ((args === null)) {
    return acc;
  } else if (al_eq(xaAirVOpTag(head(args)), sym("var"))) {
    return xaAirOptJtUseArgs(tail(args), b, defsM, xaAirOptJtUseName(xaAirVOpArg1(head(args)), b, defsM, acc));
  } else {
    return xaAirOptJtUseArgs(tail(args), b, defsM, acc);
  }
}

/** Records use sites for every SSA name in an operand list, including blk-ref and sw-arm edge arguments. */
export function xaAirOptJtUseOps(ops: unknown, b: unknown, defsM: unknown, acc: unknown): unknown {
  if ((ops === null)) {
    return acc;
  } else {
    const op = head(ops);
    const tag = (pairp(op) ? head(op) : null);
    return xaAirOptJtUseOps(tail(ops), b, defsM, (al_eq(tag, sym("var")) ? xaAirOptJtUseName(nth(1n, op), b, defsM, acc) : (al_eq(tag, sym("blk-ref")) ? xaAirOptJtUseArgs(nth(2n, op), b, defsM, acc) : ((al_eq(tag, sym("sw-arm")) && pairp(nth(2n, op)) && al_eq(head(nth(2n, op)), sym("blk-ref"))) ? xaAirOptJtUseArgs(nth(2n, nth(2n, op)), b, defsM, acc) : acc))));
  }
}

/** Records the use sites in one block's instructions. */
export function xaAirOptJtUseInsts(insts: unknown, i: unknown, n: unknown, b: unknown, defsM: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return acc;
  } else {
    return xaAirOptJtUseInsts(insts, al_wrap((i + 1n)), n, b, defsM, xaAirOptJtUseOps(xaAirInstArgs(al_vec_ref(insts, i)), b, defsM, acc));
  }
}

/** Records the use sites in one block's instructions and terminator. */
export function xaAirOptJtUseBlk(blocks: unknown, b: unknown, defsM: unknown, acc: unknown): unknown {
  const blk = al_vec_ref(blocks, b);
  const insts = xaAirBlkInsts(blk);
  const a1 = xaAirOptJtUseInsts(insts, 0n, al_len(insts), b, defsM, acc);
  const term = xaAirBlkTerm(blk);
  if ((term === null)) {
    return a1;
  } else {
    return xaAirOptJtUseOps(xaAirTermArgs(term), b, defsM, a1);
  }
}

/** Maps each decided join id to the other blocks that use one of its names, scanning every block. */
export function xaAirOptJtUseBlocks(blocks: unknown, b: unknown, nb: unknown, defsM: unknown, acc: unknown): unknown {
  if ((b >= nb)) {
    return acc;
  } else {
    return xaAirOptJtUseBlocks(blocks, al_wrap((b + 1n)), nb, defsM, xaAirOptJtUseBlk(blocks, b, defsM, acc));
  }
}

/**
 * Same map, scanning only the RPO suffix after the earliest decided join: every reachable use of a join's names
 * is dominated by that join and so follows it in RPO, and unreachable blocks stay unreachable after threading.
 */
export function xaAirOptJtUseRpo(rpo: unknown, skip: bigint, blocks: unknown, defsM: unknown, acc: unknown): unknown {
  if ((rpo === null)) {
    return acc;
  } else if ((skip > 0n)) {
    return xaAirOptJtUseRpo(tail(rpo), al_wrap((skip - 1n)), blocks, defsM, acc);
  } else {
    return xaAirOptJtUseRpo(tail(rpo), 0n, blocks, defsM, xaAirOptJtUseBlk(blocks, head(rpo), defsM, acc));
  }
}

/** Smallest RPO position among the decided joins. */
export function xaAirOptJtMinRpo(decs: unknown, rpoNum: unknown, m: bigint): unknown {
  if ((decs === null)) {
    return m;
  } else {
    const r = xaAirOptRnGet(rpoNum, nth(1n, head(decs)));
    return xaAirOptJtMinRpo(tail(decs), rpoNum, (((!(r === null)) && (r < m)) ? r : m));
  }
}

/** Tests whether some decided edge bypasses a join whose names are used outside it (a dominance check is then needed). */
export function xaAirOptJtNeedDomP(decs: unknown, usesM: unknown): unknown {
  if ((decs === null)) {
    return null;
  } else if (pairp(usesM.get(nth(1n, head(decs))))) {
    return true;
  } else {
    return xaAirOptJtNeedDomP(tail(decs), usesM);
  }
}

/**
 * Substitutes the bypassed join's parameters in the chosen successor's edge arguments; 'bad if an argument names
 * one of the join's instruction results, which the predecessor cannot supply.
 */
export function xaAirOptJtSubstSargs(args: unknown, sig0: unknown, b: unknown, defsM: unknown, acc: unknown): unknown {
  if ((args === null)) {
    return reverse(acc);
  } else {
    const a = head(args);
    const nm = (al_eq(xaAirVOpTag(a), sym("var")) ? xaAirVOpArg1(a) : null);
    const r = ((nm === null) ? null : xaAirOptJtAget(sig0, nm));
    if ((!(r === null))) {
      return xaAirOptJtSubstSargs(tail(args), sig0, b, defsM, cons(r, acc));
    } else if ((stringp(nm) && al_equal(defsM.get(nm), b))) {
      return sym("bad");
    } else {
      return xaAirOptJtSubstSargs(tail(args), sig0, b, defsM, cons(a, acc));
    }
  }
}

/**
 * Intersects two dominator-tree paths (Cooper-Harvey-Kennedy) by RPO number; -1 stands for the virtual root that
 * joins the entry and handler roots.
 */
export function xaAirOptJtIsect(a: bigint, b: bigint, idom: unknown, rpoNum: unknown, fuel: bigint): bigint {
  if (((a < 0n) || (b < 0n) || (fuel <= 0n))) {
    return -1n;
  } else if ((a === b)) {
    return a;
  } else if ((xaAirOptRnGet(rpoNum, a) > xaAirOptRnGet(rpoNum, b))) {
    const pa = idom.get(a);
    if (((pa === null) || (pa === a))) {
      return -1n;
    } else {
      return xaAirOptJtIsect(pa, b, idom, rpoNum, al_wrap((fuel - 1n)));
    }
  } else {
    const pb = idom.get(b);
    if (((pb === null) || (pb === b))) {
      return -1n;
    } else {
      return xaAirOptJtIsect(a, pb, idom, rpoNum, al_wrap((fuel - 1n)));
    }
  }
}

/** Folds the processed predecessors of a block into its immediate-dominator candidate. */
export function xaAirOptJtIdomPreds(ps: unknown, cur: unknown, idom: unknown, rpoNum: unknown, fuel: bigint): unknown {
  if ((!pairp(ps))) {
    return cur;
  } else if ((idom.get(head(ps)) === null)) {
    return xaAirOptJtIdomPreds(tail(ps), cur, idom, rpoNum, fuel);
  } else if ((cur === null)) {
    return xaAirOptJtIdomPreds(tail(ps), head(ps), idom, rpoNum, fuel);
  } else {
    return xaAirOptJtIdomPreds(tail(ps), xaAirOptJtIsect(head(ps), cur, idom, rpoNum, fuel), idom, rpoNum, fuel);
  }
}

/**
 * One RPO pass of the iterative dominator computation; returns (idom . changed). Roots (entry, handler targets)
 * are their own immediate dominators.
 */
export function xaAirOptJtIdomPass(rpo: unknown, predM: unknown, idom: unknown, rpoNum: unknown, fuel: bigint, chg: unknown): unknown {
  if ((rpo === null)) {
    return cons(idom, chg);
  } else {
    const b = head(rpo);
    const ps = predM.get(b);
    if (((b === 0n) || (!pairp(ps)))) {
      return xaAirOptJtIdomPass(tail(rpo), predM, ((idom.get(b) === null) ? mapPut(idom, b, b) : idom), rpoNum, fuel, chg);
    } else {
      const nd = xaAirOptJtIdomPreds(ps, null, idom, rpoNum, fuel);
      if (((nd === null) || al_equal(nd, idom.get(b)))) {
        return xaAirOptJtIdomPass(tail(rpo), predM, idom, rpoNum, fuel, chg);
      } else {
        return xaAirOptJtIdomPass(tail(rpo), predM, mapPut(idom, b, nd), rpoNum, fuel, true);
      }
    }
  }
}

/** Computes immediate dominators over GVN's RPO and predecessor map, or nil if not stable within a few passes. */
export function xaAirOptJtIdom(rpo: unknown, predM: unknown, rpoNum: unknown, idom: unknown, rem: bigint): unknown {
  const r = xaAirOptJtIdomPass(rpo, predM, idom, rpoNum, al_wrap((xaAirOptRnCount(rpoNum) + 2n)), null);
  if ((tail(r) === null)) {
    return head(r);
  } else if ((rem <= 1n)) {
    return null;
  } else {
    return xaAirOptJtIdom(rpo, predM, rpoNum, head(r), al_wrap((rem - 1n)));
  }
}

/** Tests whether `o` dominates block `x` by walking x's immediate-dominator chain. */
export function xaAirOptJtDomP(o: bigint, x: bigint, idom: unknown, fuel: bigint): unknown {
  if ((o === x)) {
    return true;
  } else if ((fuel <= 0n)) {
    return null;
  } else {
    const p = idom.get(x);
    if (((p === null) || (p < 0n) || (p === x))) {
      return null;
    } else {
      return xaAirOptJtDomP(o, p, idom, al_wrap((fuel - 1n)));
    }
  }
}

/** Tests whether every block in `us` is dominated by `o`. */
export function xaAirOptJtAllDomP(us: unknown, o: unknown, idom: unknown, fuel: bigint): unknown {
  if ((us === null)) {
    return true;
  } else if (al_truthy(xaAirOptJtDomP(o, head(us), idom, fuel))) {
    return xaAirOptJtAllDomP(tail(us), o, idom, fuel);
  } else {
    return null;
  }
}

/**
 * A bypass of join `b` toward `s` keeps every outside use of b's names fresh when those uses lie in the dominator
 * subtree of the other successor `o`, `o` is entered only from `b`, and `s` is outside that subtree: any path from
 * `s` to such a use must then pass through `b`. `dm` is (idom . pred-m) over the unthreaded CFG.
 */
export function xaAirOptJtDomOkP(b: unknown, o: unknown, s: unknown, us: unknown, dm: unknown): unknown {
  const idom = head(dm);
  const ops = ((o === null) ? null : tail(dm).get(o));
  const fuel = al_wrap((al_len(idom) + 2n));
  return (
    (!(o === null))
      ? (
        (!(o === 0n))
          ? (
            (!(s === null))
              ? (
                pairp(ops)
                  ? (
                    (tail(ops) === null)
                      ? (
                        (head(ops) === b)
                          ? ((!(al_truthy(xaAirOptJtDomP(o, s, idom, fuel)))) ? xaAirOptJtAllDomP(us, o, idom, fuel) : null)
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

/** Maps only instruction-defined names (excluding block parameters) of decided joins to their join id. */
export function xaAirOptJtInstDefsMap(decs: unknown, blocks: unknown, m: unknown): unknown {
  if ((decs === null)) {
    return m;
  } else {
    const b = nth(1n, head(decs));
    const insts = xaAirBlkInsts(al_vec_ref(blocks, b));
    return xaAirOptJtInstDefsMap(tail(decs), blocks, xaAirOptJtBlkDefs(insts, 0n, al_len(insts), b, m));
  }
}

/**
 * Renames a join's block parameters with a fresh `__jt<bid>` suffix; returns `(renamed-params subst-map var-args)`
 * or nil if any renamed name collides with `valtbl`.
 */
export function xaAirOptJtRenameParams(params: unknown, sfx: unknown, valtbl: unknown, pacc: unknown, sm: unknown, vacc: unknown): unknown {
  if ((params === null)) {
    return [reverse(pacc), sm, reverse(vacc)];
  } else {
    const p = head(params);
    const nm = xaAirVParamName(p);
    const nnm = (nm + sfx);
    if ((!(xaAirVValEntry(nnm, valtbl) === null))) {
      return null;
    } else {
      const np = (
        (xaAirVParamFacts(p) === null)
          ? [nnm, xaAirVParamType(p)]
          : [nnm, xaAirVParamType(p), xaAirVParamFacts(p)]
      );
      return xaAirOptJtRenameParams(tail(params), sfx, valtbl, cons(np, pacc), mapPut(sm, nm, [sym("var"), nnm]), cons([sym("var"), nnm], vacc));
    }
  }
}

/** Reconstructs the predecessor's edge argument list in the exact order of `bparams` from `sig0`. */
export function xaAirOptJtSigArgs(bparams: unknown, sig0: unknown, acc: unknown): unknown {
  if ((bparams === null)) {
    return reverse(acc);
  } else {
    const v = xaAirOptJtAget(sig0, xaAirVParamName(head(bparams)));
    if ((v === null)) {
      return null;
    } else {
      return xaAirOptJtSigArgs(tail(bparams), sig0, cons(v, acc));
    }
  }
}

/**
 * Tests whether decided edge `p -> b -> s` qualifies for AIR-H single-pred parameter lifting:
 * `b` has parameters, zero instruction defs of `b` escape `b`, `s` is a non-handler/non-loop parameter-less
 * block whose sole predecessor is `b`, `s` dominates all outside uses of `b` and does not dominate `p`.
 */
export function xaAirOptJtLiftOkP(p: unknown, b: unknown, s: unknown, sref: unknown, blocks: unknown, us: unknown, instUsesM: unknown, cr: unknown, liftsM: unknown, liftTgtsM: unknown, valtbl: unknown): unknown {
  const blk = al_vec_ref(blocks, b);
  const bparams = xaAirBlkParams(blk);
  const idom = head(cr);
  const fuel = al_wrap((al_len(idom) + 2n));
  const prev = liftsM.get(b);
  if (((s === null) || (s === 0n) || (s === b) || (p === b) || (p === s))) {
    return null;
  } else if (((bparams === null) || pairp(xaAirVOpArg2(sref)))) {
    return null;
  } else if ((!(instUsesM.get(b) === null))) {
    return null;
  } else if ((!(prev === null))) {
    return (al_bool((nth(0n, prev) === s)) && al_bool((!(al_truthy(xaAirOptJtDomP(s, p, idom, fuel))))));
  } else if ((liftTgtsM.has(b) || liftTgtsM.has(s) || liftsM.has(s))) {
    return null;
  } else {
    const sblk = al_vec_ref(blocks, s);
    const sattrs = xaAirBlkAttrs(sblk);
    const sps = tail(cr).get(s);
    return (
      (xaAirBlkParams(sblk) === null)
        ? (
          (!(al_truthy(xaAirOptTagsHasP(sattrs, "handler"))))
            ? (
              (!(al_truthy(xaAirOptTagsHasP(sattrs, "loop-header"))))
                ? (
                  pairp(sps)
                    ? (
                      (tail(sps) === null)
                        ? (
                          (head(sps) === b)
                            ? (
                              (!(al_truthy(xaAirOptJtDomP(s, p, idom, fuel))))
                                ? (
                                  al_truthy(xaAirOptJtAllDomP(us, s, idom, fuel))
                                    ? al_bool((!(xaAirOptJtRenameParams(bparams, ("__jt" + al_str(b)), valtbl, null, new Map(), null) === null)))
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
}

/**
 * Validates decided edges, returning `(oks . lifts-m)` where `oks` are `(p join-name new-ref)` rewrites and
 * `lifts-m` maps lifted join ids `b -> (list s renamed-params subst-m var-args sname orig-params)`.
 */
export function xaAirOptJtValidLoop(decs: unknown, blocks: unknown, blkidx: unknown, defsM: unknown, usesM: unknown, instUsesM: unknown, cr: unknown, hi: unknown, valtbl: unknown, oks: unknown, liftsM: unknown, liftTgtsM: unknown): unknown {
  if ((decs === null)) {
    return cons(oks, liftsM);
  } else {
    const dec = head(decs);
    const p = nth(0n, dec);
    const b = nth(1n, dec);
    const sRef = nth(2n, dec);
    const sName = xaAirVOpArg1(sRef);
    const nargs = xaAirOptJtSubstSargs(xaAirVOpArg2(sRef), nth(4n, dec), b, defsM, null);
    const us = usesM.get(b);
    const ok = (al_eq(nargs, sym("bad")) ? null : ((us === null) ? true : ((cr === null) ? null : xaAirOptJtDomOkP(b, blkidx.get(nth(3n, dec)), blkidx.get(sName), us, cr))));
    if (al_truthy(ok)) {
      return xaAirOptJtValidLoop(tail(decs), blocks, blkidx, defsM, usesM, instUsesM, cr, hi, valtbl, cons([p, xaAirBlkName(al_vec_ref(blocks, b)), [sym("blk-ref"), sName, nargs]], oks), liftsM, liftTgtsM);
    } else {
      const s = ((al_truthy(hi) && (!(cr === null)) && (nargs === null)) ? blkidx.get(sName) : null);
      if (((!(s === null)) &&
        al_truthy(xaAirOptJtLiftOkP(p, b, s, sRef, blocks, us, instUsesM, cr, liftsM, liftTgtsM, valtbl)))) {
        const blk = al_vec_ref(blocks, b);
        const bparams = xaAirBlkParams(blk);
        const pargs = xaAirOptJtSigArgs(bparams, nth(4n, dec), null);
        if ((pargs === null)) {
          return xaAirOptJtValidLoop(tail(decs), blocks, blkidx, defsM, usesM, instUsesM, cr, hi, valtbl, oks, liftsM, liftTgtsM);
        } else {
          const prev = liftsM.get(b);
          const nlifts = (
            (!(prev === null))
              ? liftsM
              : (() => {
                const rn = xaAirOptJtRenameParams(bparams, ("__jt" + al_str(b)), valtbl, null, new Map(), null);
                return mapPut(liftsM, b, [s, nth(0n, rn), nth(1n, rn), nth(2n, rn), sName, bparams]);
              })()
          );
          const ntgts = ((!(prev === null)) ? liftTgtsM : mapPut(liftTgtsM, s, b));
          return xaAirOptJtValidLoop(tail(decs), blocks, blkidx, defsM, usesM, instUsesM, cr, hi, valtbl, cons([p, xaAirBlkName(blk), [sym("blk-ref"), sName, pargs]], oks), nlifts, ntgts);
        }
      } else {
        return xaAirOptJtValidLoop(tail(decs), blocks, blkidx, defsM, usesM, instUsesM, cr, hi, valtbl, oks, liftsM, liftTgtsM);
      }
    }
  }
}

/** Substitutes renamed parameters across all instructions of a lifted join block. */
export function xaAirOptJtSubstInstsVec(insts: unknown, i: unknown, n: unknown, sm: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return xaAirListToVec(reverse(acc));
  } else {
    return xaAirOptJtSubstInstsVec(insts, al_wrap((i + 1n)), n, sm, cons(xaAirOptSubstInst(al_vec_ref(insts, i), sm), acc));
  }
}

/** Builds `target-id -> orig-params` from `lifts-m` so `xa-air-opt-jt-apply` installs lifted parameters in O(1). */
export function xaAirOptJtLiftTgtsMap(ks: unknown, liftsM: unknown, m: unknown): unknown {
  if ((ks === null)) {
    return m;
  } else {
    const ent = liftsM.get(head(ks));
    return xaAirOptJtLiftTgtsMap(tail(ks), liftsM, mapPut(m, nth(0n, ent), nth(5n, ent)));
  }
}

/** Replaces terminator blk-refs to bypassed joins (assoc list name -> new ref) in one operand list. */
export function xaAirOptJtRewriteArgs(args: unknown, reps: unknown, acc: unknown): unknown {
  if ((args === null)) {
    return reverse(acc);
  } else {
    const a = head(args);
    const hit = (al_eq(xaAirVOpTag(a), sym("blk-ref")) ? xaAirOptJtRepGet(reps, xaAirVOpArg1(a)) : null);
    return xaAirOptJtRewriteArgs(tail(args), reps, cons(((hit === null) ? a : hit), acc));
  }
}

/** Looks up the replacement blk-ref recorded for a bypassed join name in a (name . ref) list. */
export function xaAirOptJtRepGet(reps: unknown, nm: unknown): unknown {
  if ((reps === null)) {
    return null;
  } else if (al_equal(head(head(reps)), nm)) {
    return tail(head(reps));
  } else {
    return xaAirOptJtRepGet(tail(reps), nm);
  }
}

/** Groups threading rewrites by predecessor id: p -> assoc list (join-name . new-ref). */
export function xaAirOptJtGroup(oks: unknown, m: unknown): unknown {
  if ((oks === null)) {
    return m;
  } else {
    const ok = head(oks);
    const p = nth(0n, ok);
    return xaAirOptJtGroup(tail(oks), mapPut(m, p, cons(cons(nth(1n, ok), nth(2n, ok)), m.get(p))));
  }
}

/**
 * Applies grouped terminator rewrites and any single-pred lifted parameters to the block vector,
 * rewriting terminator blk-refs before applying `sm` so threaded edges out of a lifted join rename cleanly.
 */
export function xaAirOptJtApply(blocks: unknown, b: unknown, nb: unknown, grp: unknown, liftsM: unknown, ltgtM: unknown, acc: unknown): unknown {
  if ((b >= nb)) {
    return xaAirListToVec(reverse(acc));
  } else {
    const blk = al_vec_ref(blocks, b);
    const reps = grp.get(b);
    const lift = ((liftsM === null) ? null : liftsM.get(b));
    const lpar = ((ltgtM === null) ? null : ltgtM.get(b));
    const nblk = (((reps === null) && (lift === null) && (lpar === null)) ? blk : ((!(lift === null)) ? (() => {
      const nparams = nth(1n, lift);
      const sm = nth(2n, lift);
      const vargs = nth(3n, lift);
      const sname = nth(4n, lift);
      const insts = xaAirBlkInsts(blk);
      const ninsts = xaAirOptJtSubstInstsVec(insts, 0n, al_len(insts), sm, null);
      const term0 = xaAirBlkTerm(blk);
      const reps1 = cons(cons(sname, [sym("blk-ref"), sname, vargs]), reps);
      const term1 = xaAirMkTerm(
        xaAirTermOp(term0),
        xaAirOptJtRewriteArgs(xaAirTermArgs(term0), reps1, null),
        xaAirTermSrc(term0),
        xaAirTermAttrs(term0)
      );
      const nterm = xaAirOptSubstTerm(term1, sm);
      return xaAirMkBlk(xaAirBlkId(blk), xaAirBlkName(blk), nparams, ninsts, nterm, xaAirBlkAttrs(blk));
    })() : (() => {
      const term = xaAirBlkTerm(blk);
      const nterm = (
        (reps === null)
          ? term
          : xaAirMkTerm(
            xaAirTermOp(term),
            xaAirOptJtRewriteArgs(xaAirTermArgs(term), reps, null),
            xaAirTermSrc(term),
            xaAirTermAttrs(term)
          )
      );
      const nparams = ((lpar === null) ? xaAirBlkParams(blk) : lpar);
      return xaAirMkBlk(
        xaAirBlkId(blk),
        xaAirBlkName(blk),
        nparams,
        xaAirBlkInsts(blk),
        nterm,
        xaAirBlkAttrs(blk)
      );
    })()));
    return xaAirOptJtApply(blocks, al_wrap((b + 1n)), nb, grp, liftsM, ltgtM, cons(nblk, acc));
  }
}

/**
 * Threads every predecessor edge whose target join's branch the GVN dataflow state decides, sending it straight to
 * the known successor; returns the rewritten blocks, or nil when nothing was threaded. AIR-H also bypasses joins
 * whose names are used later (dominance-checked on GVN's unchanged CFG, lifting parameters onto a single-pred target
 * when all outside uses lie under that target).
 */
export function xaAirOptJt(blocks: unknown, blkidx: unknown, aux: unknown, hi: unknown, valtbl: unknown): unknown {
  const exitM = nth(0n, aux);
  const tests = nth(1n, aux);
  const predM = nth(2n, aux);
  const rr = nth(3n, aux);
  const nb = al_len(blocks);
  const cands = (
    ((!al_truthy(hi)) && (al_len(tests) === 0n))
      ? null
      : xaAirOptJtFindCands(blocks, 0n, nb, predM, tail(rr), hi, null)
  );
  if ((cands === null)) {
    return null;
  } else {
    const cst = cons((al_truthy(hi) ? xaAirOptJtConstScan(cands, blocks, predM, new Map()) : new Map()), valtbl);
    const decs = xaAirOptJtDecideCands(cands, blocks, exitM, tests, predM, cst, hi, valtbl, null);
    if ((decs === null)) {
      return null;
    } else {
      const defsM = xaAirOptJtDefsMap(decs, blocks, new Map());
      const rpoOk = (al_bool((!(al_truthy(nth(4n, aux))))) && pairp(rr));
      const minRpo = (
        (al_truthy(rpoOk) && (al_len(defsM) > 0n))
          ? al_wrap((xaAirOptJtMinRpo(decs, tail(rr), nb) + 1n))
          : 0n
      );
      const usesM = ((al_len(defsM) === 0n) ? defsM : (al_truthy(rpoOk) ? xaAirOptJtUseRpo(head(rr), minRpo, blocks, defsM, new Map()) : xaAirOptJtUseBlocks(blocks, 0n, nb, defsM, new Map())));
      const needDom = (al_truthy(hi) ? (al_truthy(rpoOk) ? xaAirOptJtNeedDomP(decs, usesM) : null) : null);
      const idom = (al_truthy(needDom) ? xaAirOptJtIdom(head(rr), predM, tail(rr), new Map(), 6n) : null);
      const cr = ((idom === null) ? null : cons(idom, predM));
      const idefsM = ((cr === null) ? new Map() : xaAirOptJtInstDefsMap(decs, blocks, new Map()));
      const iusesM = ((al_len(idefsM) === 0n) ? idefsM : (al_truthy(rpoOk) ? xaAirOptJtUseRpo(head(rr), minRpo, blocks, idefsM, new Map()) : xaAirOptJtUseBlocks(blocks, 0n, nb, idefsM, new Map())));
      const vr = xaAirOptJtValidLoop(decs, blocks, blkidx, defsM, usesM, iusesM, cr, hi, valtbl, null, new Map(), new Map());
      const oks = head(vr);
      const liftsM = tail(vr);
      if ((oks === null)) {
        return null;
      } else {
        const hasLifts = al_bool((al_len(liftsM) > 0n));
        const ltgtM = (al_truthy(hasLifts) ? xaAirOptJtLiftTgtsMap(mapKeys(liftsM), liftsM, new Map()) : null);
        return xaAirOptJtApply(blocks, 0n, nb, xaAirOptJtGroup(oks, new Map()), (al_truthy(hasLifts) ? liftsM : null), ltgtM, null);
      }
    }
  }
}

/** Pure read-only AIR-H opcodes eligible for first-instruction Partial Redundancy Elimination across a join. */
export function xaAirOptHPreOpP(op: unknown): unknown {
  return (
    al_equal(op, "h.str.byte") ||
    (
      al_equal(op, "h.str.len") ||
      (al_equal(op, "h.vec.len") || (al_equal(op, "h.car") || al_equal(op, "h.cdr")))
    )
  );
}

/**
 * Classifies every predecessor of candidate join `s` into HIT `(p . (pref . vhit))` or MISS `(p . (pref . iargs))`.
 * Returns `(hits . misses)` or nil if any predecessor cannot be safely rewritten.
 */
export function xaAirOptHPreClassify(preds: unknown, sname: unknown, sparams: unknown, npar: unknown, op: unknown, iargs0: unknown, dty: unknown, f0: unknown, attrs: unknown, blocks: unknown, exitM: unknown, valtbl: unknown, hits: unknown, misses: unknown): unknown {
  if ((preds === null)) {
    return cons(hits, misses);
  } else {
    const p = head(preds);
    const st = exitM.get(p);
    const pref = ((st === null) ? null : xaAirOptJtEdgeRef(al_vec_ref(blocks, p), sname));
    if ((pref === null)) {
      return null;
    } else {
      const pargs = xaAirVOpArg2(pref);
      if ((!(xaListLen(pargs) === npar))) {
        return null;
      } else {
        const sig = xaAirOptJtBindParams(sparams, pargs, null);
        const iargs = xaAirOptJtSubstArgs(iargs0, sig);
        const key = xaAirOptGvnKey(op, iargs, attrs, true, valtbl);
        const hit = ((key === null) ? null : (al_vec_ref(head(st), 0n)).get(key));
        if ((pairp(hit) &&
          al_truthy(xaAirTypeEqP(dty, nth(1n, hit))) &&
          ((f0 === null) || al_equal(f0, nth(2n, hit))))) {
          return xaAirOptHPreClassify(tail(preds), sname, sparams, npar, op, iargs0, dty, f0, attrs, blocks, exitM, valtbl, cons([p, pref, head(hit)], hits), misses);
        } else {
          return xaAirOptHPreClassify(tail(preds), sname, sparams, npar, op, iargs0, dty, f0, attrs, blocks, exitM, valtbl, hits, cons([p, pref, iargs], misses));
        }
      }
    }
  }
}

/**
 * Checks that no predecessor in `preds` is the PRE split block `s` itself or was already touched by an
 * earlier insertion, which is what makes inserting into every missing predecessor safe.
 */
export function xaAirOptHPrePredsOkP(preds: unknown, s: unknown, touched: unknown): unknown {
  if ((preds === null)) {
    return true;
  } else if (((head(preds) === s) || touched.has(head(preds)))) {
    return null;
  } else {
    return xaAirOptHPrePredsOkP(tail(preds), s, touched);
  }
}

/** Marks every predecessor id in `preds` in `touched`. */
export function xaAirOptHPreMark(preds: unknown, touched: unknown): unknown {
  if ((preds === null)) {
    return touched;
  } else {
    return xaAirOptHPreMark(tail(preds), mapPut(touched, head(preds), true));
  }
}

/** Slices instructions `i..n` of `insts` into a fresh vector (dropping instruction 0 after PRE). */
export function xaAirOptHPreDrop0(insts: unknown, i: unknown, n: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return xaAirListToVec(reverse(acc));
  } else {
    return xaAirOptHPreDrop0(insts, al_wrap((i + 1n)), n, cons(al_vec_ref(insts, i), acc));
  }
}

/** Records terminator rewrites for every HIT predecessor of a PRE join (appending `(var vhit)` to the edge args). */
export function xaAirOptHPreHitReps(hits: unknown, sname: unknown, grp: unknown): unknown {
  if ((hits === null)) {
    return grp;
  } else {
    const h = head(hits);
    const ph = nth(0n, h);
    const nargs = xaAppendFast(xaAirVOpArg2(nth(1n, h)), [[sym("var"), nth(2n, h)]]);
    const nref = [sym("blk-ref"), sname, nargs];
    return xaAirOptHPreHitReps(tail(hits), sname, mapPut(grp, ph, cons(cons(sname, nref), grp.get(ph))));
  }
}

/** Scans joins `b..nb` for first-instruction read-only PRE candidates with >= 1 HIT pred and exactly 1 MISS pred. */
export function xaAirOptHPreScan(blocks: unknown, b: unknown, nb: unknown, blkidx: unknown, valtbl: unknown, predM: unknown, exitM: unknown, touched: unknown, grp: unknown, modS: unknown, newBlks: unknown, nextId: unknown): unknown {
  if ((b >= nb)) {
    return [grp, modS, reverse(newBlks)];
  } else {
    const blk = al_vec_ref(blocks, b);
    const sparams = xaAirBlkParams(blk);
    const insts = xaAirBlkInsts(blk);
    const sattrs = xaAirBlkAttrs(blk);
    const preds = (
      ((b > 0n) &&
        pairp(sparams) &&
        (al_len(insts) > 0n) &&
        (!touched.has(b)) &&
        (!(al_truthy(xaAirOptTagsHasP(sattrs, "handler")))) &&
        (!(al_truthy(xaAirOptTagsHasP(sattrs, "loop-header")))))
        ? predM.get(b)
        : null
    );
    if ((!(pairp(preds) && pairp(tail(preds)) && al_truthy(xaAirOptHPrePredsOkP(preds, b, touched))))) {
      return xaAirOptHPreScan(blocks, al_wrap((b + 1n)), nb, blkidx, valtbl, predM, exitM, touched, grp, modS, newBlks, nextId);
    } else {
      const ins0 = al_vec_ref(insts, 0n);
      const op0 = xaAirInstOp(ins0);
      const op = (stringp(op0) ? op0 : al_str(op0));
      const dsts = xaAirInstDsts(ins0);
      const f0 = xaAirInstFacts(ins0);
      const attrs = xaAirInstAttrs(ins0);
      const iargs0 = xaAirInstArgs(ins0);
      const sigChk = xaAirOptJtBindParams(sparams, sparams, null);
      if ((!(pairp(dsts) &&
        (tail(dsts) === null) &&
        al_truthy(xaAirOptHPreOpP(op)) &&
        al_truthy(xaAirOptJtArgsBoundP(iargs0, sigChk)) &&
        ((f0 === null) ||
          (!(al_truthy(xaAirOptTagsHasP(f0, "unique")) || al_truthy(xaAirOptTagsHasP(f0, "young"))))) &&
        (!al_truthy(xaAirOptGvnSpecialAttrsP(attrs)))))) {
        return xaAirOptHPreScan(blocks, al_wrap((b + 1n)), nb, blkidx, valtbl, predM, exitM, touched, grp, modS, newBlks, nextId);
      } else {
        const dst0 = head(dsts);
        const d0 = xaAirVDstName(dst0);
        const dty = xaAirVDstType(dst0);
        const sname = xaAirBlkName(blk);
        const cls = xaAirOptHPreClassify(preds, sname, sparams, xaListLen(sparams), op, iargs0, dty, f0, attrs, blocks, exitM, valtbl, null, null);
        if (((cls === null) ||
          (head(cls) === null) ||
          (tail(cls) === null) ||
          (!(tail(tail(cls)) === null)))) {
          return xaAirOptHPreScan(blocks, al_wrap((b + 1n)), nb, blkidx, valtbl, predM, exitM, touched, grp, modS, newBlks, nextId);
        } else {
          const hits = head(cls);
          const miss = head(tail(cls));
          const pm = nth(0n, miss);
          const pmRef = nth(1n, miss);
          const pmIargs = nth(2n, miss);
          const preName = ("__pre_" + al_str(b) + "_" + al_str(pm));
          const nd0 = (d0 + "__pre_" + al_str(pm));
          if ((blkidx.has(preName) || (!(xaAirVValEntry(nd0, valtbl) === null)))) {
            return xaAirOptHPreScan(blocks, al_wrap((b + 1n)), nb, blkidx, valtbl, predM, exitM, touched, grp, modS, newBlks, nextId);
          } else {
            const preIns = xaAirMkInst([[nd0, dty]], op, pmIargs, f0, xaAirInstSrc(ins0), attrs);
            const preArgs = xaAppendFast(xaAirVOpArg2(pmRef), [[sym("var"), nd0]]);
            const preTerm = xaAirMkTerm("jump", [[sym("blk-ref"), sname, preArgs]], xaAirInstSrc(ins0), null);
            const preBlk = xaAirMkBlk(nextId, preName, null, [preIns], preTerm, null);
            const newPar = ((f0 === null) ? [d0, dty] : [d0, dty, f0]);
            const sNblk = xaAirMkBlk(
              xaAirBlkId(blk),
              sname,
              xaAppendFast(sparams, [newPar]),
              xaAirOptHPreDrop0(insts, 1n, al_len(insts), null),
              xaAirBlkTerm(blk),
              sattrs
            );
            const grp1 = xaAirOptHPreHitReps(hits, sname, grp);
            const grp2 = mapPut(grp1, pm, cons(cons(sname, [sym("blk-ref"), preName, null]), grp1.get(pm)));
            const touched1 = xaAirOptHPreMark(preds, mapPut(touched, b, true));
            return xaAirOptHPreScan(blocks, al_wrap((b + 1n)), nb, blkidx, valtbl, predM, exitM, touched1, grp2, mapPut(modS, b, sNblk), cons(preBlk, newBlks), al_wrap((nextId + 1n)));
          }
        }
      }
    }
  }
}

/** Rebuilds the block vector with PRE terminator rewrites, updated joins, and appended edge-split blocks. */
export function xaAirOptHPreApply(blocks: unknown, b: unknown, nb: unknown, grp: unknown, modS: unknown, newBlks: unknown, acc: unknown): unknown {
  if ((b >= nb)) {
    return xaAirListToVec(xaAppendFast(reverse(acc), newBlks));
  } else {
    const mblk = modS.get(b);
    const blk = ((mblk === null) ? al_vec_ref(blocks, b) : mblk);
    const reps = grp.get(b);
    const nblk = (
      (reps === null)
        ? blk
        : (() => {
          const term = xaAirBlkTerm(blk);
          return xaAirMkBlk(
            xaAirBlkId(blk),
            xaAirBlkName(blk),
            xaAirBlkParams(blk),
            xaAirBlkInsts(blk),
            xaAirMkTerm(
              xaAirTermOp(term),
              xaAirOptJtRewriteArgs(xaAirTermArgs(term), reps, null),
              xaAirTermSrc(term),
              xaAirTermAttrs(term)
            ),
            xaAirBlkAttrs(blk)
          );
        })()
    );
    return xaAirOptHPreApply(blocks, al_wrap((b + 1n)), nb, grp, modS, newBlks, cons(nblk, acc));
  }
}

/**
 * Runs a fresh GVN pass after AIR-H jump threading and hoists partially redundant first-instruction
 * immutable reads (`h.str.byte`/`h.str.len`/`h.vec.len`/`h.car`/`h.cdr`) off hot paths via single-edge splits.
 */
export function xaAirOptHPreAfterJt(blocks: unknown, blkidx: unknown, valtbl: unknown, hasHnd: unknown): unknown {
  const g = xaAirOptGvnOptAux(blocks, blkidx, null, true, valtbl, hasHnd, true);
  const gb = nth(0n, g);
  const aux = nth(4n, g);
  if ((aux === null)) {
    return cons(gb, nth(1n, g));
  } else {
    const nb = al_len(gb);
    const pr = xaAirOptHPreScan(gb, 0n, nb, blkidx, valtbl, nth(2n, aux), nth(0n, aux), new Map(), new Map(), new Map(), null, nb);
    if ((nth(2n, pr) === null)) {
      return cons(gb, nth(1n, g));
    } else {
      return cons(xaAirOptHPreApply(gb, 0n, nb, nth(0n, pr), nth(1n, pr), nth(2n, pr), null), true);
    }
  }
}

/**
 * GVN followed by one jump-threading pass over its dataflow facts; returns (blocks changed cfg-changed rpo-pair) like
 * xa-air-opt-gvn-opt, with no RPO once edges were threaded. AIR-H reports the CFG change; AIR-L reports only GVN's
 * own, so its callers skip re-running jump-thread cleanup (which finds nothing new there) yet still re-walk for pruning.
 */
export function xaAirOptGvnJt(blocks: unknown, blkidx: unknown, rrOpt: unknown, hi: unknown, valtbl: unknown, hasHnd: unknown, scanBodyP: unknown): unknown {
  const g = xaAirOptGvnOptAux(blocks, blkidx, rrOpt, hi, valtbl, hasHnd, scanBodyP);
  const gb = nth(0n, g);
  const aux = nth(4n, g);
  const jb = ((aux === null) ? null : xaAirOptJt(gb, blkidx, aux, hi, valtbl));
  if ((jb === null)) {
    return [gb, nth(1n, g), nth(2n, g), nth(3n, g)];
  } else if (al_truthy(hi)) {
    return [jb, true, true, null];
  } else {
    return [jb, true, nth(2n, g), null];
  }
}

/** Runs availability-driven GVN and branch folding; returns (blocks changed cfg-changed rpo-pair). */
export function xaAirOptGvn(blocks: unknown, blkidx: unknown, rrOpt: unknown, hi: unknown, valtbl: unknown): unknown {
  const nb = al_len(blocks);
  return xaAirOptGvnOpt(blocks, blkidx, rrOpt, hi, valtbl, ((nb <= 1n) ? null : xaAirOptHasHandlerP(blocks, 0n, nb)), true);
}

/** Records every incoming blk-ref edge count, and edge arguments only for blocks that declare block parameters. */
export function xaAirOptLScAddEdgesOps(args: unknown, blocks: unknown, blkidx: unknown, inEdgesM: unknown, inCntM: unknown): unknown {
  if ((args === null)) {
    return cons(inEdgesM, inCntM);
  } else {
    const a = head(args);
    const tag = (pairp(a) ? head(a) : null);
    const bref = (al_eq(tag, sym("blk-ref")) ? a : ((al_eq(tag, sym("sw-arm")) && pairp(nth(2n, a)) && al_eq(head(nth(2n, a)), sym("blk-ref"))) ? nth(2n, a) : null));
    const tid = ((bref === null) ? null : blkidx.get(nth(1n, bref)));
    if ((tid === null)) {
      return xaAirOptLScAddEdgesOps(tail(args), blocks, blkidx, inEdgesM, inCntM);
    } else {
      const prevC = inCntM.get(tid);
      const nc = ((prevC === null) ? 1n : al_wrap((prevC + 1n)));
      const ne = (
        pairp(xaAirBlkParams(al_vec_ref(blocks, tid)))
          ? mapPut(inEdgesM, tid, cons(nth(2n, bref), inEdgesM.get(tid)))
          : inEdgesM
      );
      return xaAirOptLScAddEdgesOps(tail(args), blocks, blkidx, ne, mapPut(inCntM, tid, nc));
    }
  }
}

/** Marks abnormal targets from h.catch.enter or h.case instructions and flags blocks containing h.catch.enter. */
export function xaAirOptLScScanBodyInsts(insts: unknown, i: unknown, n: unknown, b: unknown, blkidx: unknown, abnormalM: unknown, hasCeM: unknown): unknown {
  if ((i >= n)) {
    return cons(abnormalM, hasCeM);
  } else {
    const ins = al_vec_ref(insts, i);
    const op = xaAirInstOp(ins);
    if ((al_equal(op, "h.catch.enter") || al_eq(op, sym("h.catch.enter")))) {
      return xaAirOptLScScanBodyInsts(insts, al_wrap((i + 1n)), n, b, blkidx, xaAirOptGvnAbnormalArgs(xaAirInstArgs(ins), blkidx, abnormalM), mapPut(hasCeM, b, true));
    } else if ((al_equal(op, "h.case") || al_eq(op, sym("h.case")))) {
      return xaAirOptLScScanBodyInsts(insts, al_wrap((i + 1n)), n, b, blkidx, xaAirOptGvnAbnormalArgs(xaAirInstArgs(ins), blkidx, abnormalM), hasCeM);
    } else {
      return xaAirOptLScScanBodyInsts(insts, al_wrap((i + 1n)), n, b, blkidx, abnormalM, hasCeM);
    }
  }
}

/** Scans reachable blocks in RPO to collect exact incoming edge lists/counts and abnormal/catch metadata. */
export function xaAirOptLScScanRpo(rpo: unknown, blocks: unknown, blkidx: unknown, scanBodyP: unknown, inEdgesM: unknown, inCntM: unknown, abnormalM: unknown, hasCeM: unknown): unknown {
  if ((rpo === null)) {
    return [inEdgesM, inCntM, abnormalM, hasCeM];
  } else {
    const b = head(rpo);
    const blk = al_vec_ref(blocks, b);
    const term = xaAirBlkTerm(blk);
    const er = (
      (term === null)
        ? cons(inEdgesM, inCntM)
        : xaAirOptLScAddEdgesOps(xaAirTermArgs(term), blocks, blkidx, inEdgesM, inCntM)
    );
    const br = (
      al_truthy(scanBodyP)
        ? (() => {
          const insts = xaAirBlkInsts(blk);
          return xaAirOptLScScanBodyInsts(insts, 0n, al_len(insts), b, blkidx, abnormalM, hasCeM);
        })()
        : cons(abnormalM, hasCeM)
    );
    return xaAirOptLScScanRpo(tail(rpo), blocks, blkidx, scanBodyP, head(er), tail(er), head(br), tail(br));
  }
}

/**
 * Checks whether a single fact on a block parameter is safely preserved when substituted with `rep-facts` at AIR-L:
 * `"fix"` is always safe to drop; `("kind" K)` and `("tag" T)` require the exact fact on `rep-facts` (needed by atomic
 * and offset-checked ops); all other facts (ownership, immutability, range, len-of, noescape, unknown) stay protected.
 */
export function xaAirOptLScFactCompatP(f: unknown, repFacts: unknown): unknown {
  if (al_equal(f, "fix")) {
    return true;
  } else if ((pairp(f) && (al_equal(head(f), "kind") || al_equal(head(f), "tag")))) {
    return xaAirOptListHasEqP(repFacts, f);
  } else {
    return null;
  }
}

/** Checks whether every fact in `facts` is preserved by `rep-facts` during AIR-L block-parameter elimination. */
export function xaAirOptLScFactsCompatP(facts: unknown, repFacts: unknown): unknown {
  if ((facts === null)) {
    return true;
  } else if ((!(al_truthy(xaAirOptLScFactCompatP(head(facts), repFacts))))) {
    return null;
  } else {
    return xaAirOptLScFactsCompatP(tail(facts), repFacts);
  }
}

/** Checks whether a single fact is an AIR-L candidate (safe to inspect against `rep-facts`). */
export function xaAirOptLScDroppableFactP(f: unknown): unknown {
  return (al_equal(f, "fix") || (pairp(f) && (al_equal(head(f), "kind") || al_equal(head(f), "tag"))));
}

/**
 * Checks whether a fact list carries any ownership, immutability, range, len-of, noescape, or unknown fact
 * that is not guaranteed to be preserved when replacing a block parameter at AIR-L.
 */
export function xaAirOptLScProtectedFactP(facts: unknown): unknown {
  if ((facts === null)) {
    return null;
  } else if ((!al_truthy(xaAirOptLScDroppableFactP(head(facts))))) {
    return true;
  } else {
    return xaAirOptLScProtectedFactP(tail(facts));
  }
}

/** Builds a membership set of a block's formal parameter names to prevent simultaneous-param substitution cycles. */
export function xaAirOptLScBparamSet(bparams: unknown, acc: unknown): unknown {
  if ((bparams === null)) {
    return acc;
  } else {
    return xaAirOptLScBparamSet(tail(bparams), mapPut(acc, xaAirVParamName(head(bparams)), true));
  }
}

/** Checks whether every incoming edge slot j passes either self (pname) or a single agreeing 'var name; returns rep or nil. */
export function xaAirOptLScCheckParam(edges: unknown, j: unknown, pname: unknown, rep: unknown): unknown {
  if ((edges === null)) {
    return rep;
  } else {
    const arg = nth(j, head(edges));
    if ((!(al_eq(xaAirVOpTag(arg), sym("var"))))) {
      return null;
    } else {
      const aname = xaAirVOpArg1(arg);
      if (al_equal(aname, pname)) {
        return xaAirOptLScCheckParam(tail(edges), j, pname, rep);
      } else if ((rep === null)) {
        return xaAirOptLScCheckParam(tail(edges), j, pname, aname);
      } else if (al_equal(rep, aname)) {
        return xaAirOptLScCheckParam(tail(edges), j, pname, rep);
      } else {
        return null;
      }
    }
  }
}

/**
 * Inspects one block's parameters for trivial single-pred or loop-invariant SSA definitions; returns (kept mask subst any-drop).
 * Path-compresses rep through subst so long trivial chains always resolve in 1 hop, and rejects immutable/const/unique/young reps.
 */
export function xaAirOptLScParamsLoop(bparams: unknown, j: unknown, edges: unknown, bpSet: unknown, bRpo: unknown, rpoNum: unknown, valtbl: unknown, origBlocks: unknown, keptAcc: unknown, maskAcc: unknown, subst: unknown, anyDrop: unknown): unknown {
  if ((bparams === null)) {
    return [reverse(keptAcc), reverse(maskAcc), subst, anyDrop];
  } else {
    const p = head(bparams);
    const pname = xaAirVParamName(p);
    const pty = xaAirVParamType(p);
    const pfacts = xaAirVParamFacts(p);
    const vfacts = xaAirVValFacts(pname, valtbl);
    const rep = (
      (al_truthy(xaAirOptLScProtectedFactP(pfacts)) || al_truthy(xaAirOptLScProtectedFactP(vfacts)))
        ? null
        : xaAirOptLScCheckParam(edges, j, pname, null)
    );
    const rootOp = (
      ((!(rep === null)) && (!bpSet.has(rep)))
        ? xaAirOptSubstResolve([sym("var"), rep], subst, 0n)
        : null
    );
    const rootNm = ((pairp(rootOp) && al_eq(head(rootOp), sym("var"))) ? head(tail(rootOp)) : null);
    const ve = (((!(rootNm === null)) && (!bpSet.has(rootNm))) ? valtbl.get(rootNm) : null);
    const defRpo = ((ve === null) ? null : xaAirOptRnGet(rpoNum, nth(3n, ve)));
    const ok = (
      (!(ve === null))
        ? (
          (!(defRpo === null))
            ? (
              (defRpo < bRpo)
                ? (
                  al_truthy(xaAirTypeEqP(pty, nth(1n, ve)))
                    ? (
                      al_truthy(xaAirOptLScFactsCompatP(pfacts, nth(2n, ve)))
                        ? (
                          al_truthy(xaAirOptLScFactsCompatP(vfacts, nth(2n, ve)))
                            ? (
                              al_bool((!(al_truthy(xaAirOptTagsHasP(nth(2n, ve), "unique"))))) &&
                              (
                                al_bool((!(al_truthy(xaAirOptTagsHasP(nth(2n, ve), "young"))))) &&
                                al_bool((!(al_truthy(xaAirVValImmutableP(rootNm, valtbl, origBlocks)))))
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
        )
        : null
    );
    if (al_truthy(ok)) {
      return xaAirOptLScParamsLoop(tail(bparams), al_wrap((j + 1n)), edges, bpSet, bRpo, rpoNum, valtbl, origBlocks, keptAcc, cons(null, maskAcc), mapPut(subst, pname, rootOp), true);
    } else {
      return xaAirOptLScParamsLoop(tail(bparams), al_wrap((j + 1n)), edges, bpSet, bRpo, rpoNum, valtbl, origBlocks, cons(p, keptAcc), cons(true, maskAcc), subst, anyDrop);
    }
  }
}

/** Collects all trivial and loop-invariant block parameters across reachable non-entry, non-handler blocks. */
export function xaAirOptLScFindElim(rpo: unknown, blocks: unknown, origBlocks: unknown, inEdgesM: unknown, abnormalM: unknown, rpoNum: unknown, valtbl: unknown, dropM: unknown, newBpM: unknown, subst: unknown): unknown {
  if ((rpo === null)) {
    return [dropM, newBpM, subst];
  } else {
    const b = head(rpo);
    const blk = al_vec_ref(blocks, b);
    const bparams = xaAirBlkParams(blk);
    if (((b === 0n) ||
      (bparams === null) ||
      abnormalM.has(b) ||
      al_truthy(xaAirOptTagsHasP(xaAirBlkAttrs(blk), "handler")))) {
      return xaAirOptLScFindElim(tail(rpo), blocks, origBlocks, inEdgesM, abnormalM, rpoNum, valtbl, dropM, newBpM, subst);
    } else {
      const edges = inEdgesM.get(b);
      if ((edges === null)) {
        return xaAirOptLScFindElim(tail(rpo), blocks, origBlocks, inEdgesM, abnormalM, rpoNum, valtbl, dropM, newBpM, subst);
      } else {
        const bpSet = xaAirOptLScBparamSet(bparams, new Map());
        const pr = xaAirOptLScParamsLoop(bparams, 0n, edges, bpSet, xaAirOptRnGet(rpoNum, b), rpoNum, valtbl, origBlocks, null, null, subst, null);
        if ((nth(3n, pr) === null)) {
          return xaAirOptLScFindElim(tail(rpo), blocks, origBlocks, inEdgesM, abnormalM, rpoNum, valtbl, dropM, newBpM, subst);
        } else {
          return xaAirOptLScFindElim(tail(rpo), blocks, origBlocks, inEdgesM, abnormalM, rpoNum, valtbl, mapPut(dropM, xaAirBlkName(blk), nth(1n, pr)), mapPut(newBpM, b, nth(0n, pr)), nth(2n, pr));
        }
      }
    }
  }
}

/** Filters a block-reference argument list according to a boolean keep-mask. */
export function xaAirOptLScFilterMask(args: unknown, mask: unknown, acc: unknown): unknown {
  if (((args === null) || (mask === null))) {
    return reverse(acc);
  } else {
    return xaAirOptLScFilterMask(tail(args), tail(mask), (al_truthy(head(mask)) ? cons(head(args), acc) : acc));
  }
}

/** Strips eliminated parameter slots from a single 'blk-ref operand without self-recursion. */
export function xaAirOptLScStripBlkref(opnd: unknown, dropM: unknown): unknown {
  if ((pairp(opnd) && al_eq(head(opnd), sym("blk-ref")))) {
    const mask = dropM.get(nth(1n, opnd));
    if ((mask === null)) {
      return opnd;
    } else {
      return [sym("blk-ref"), nth(1n, opnd), xaAirOptLScFilterMask(nth(2n, opnd), mask, null)];
    }
  } else {
    return opnd;
  }
}

/** Strips eliminated parameter slots from a single 'blk-ref or 'sw-arm operand. */
export function xaAirOptLScStripOp(opnd: unknown, dropM: unknown): unknown {
  if ((!pairp(opnd))) {
    return opnd;
  } else {
    const tag = head(opnd);
    if (al_eq(tag, sym("blk-ref"))) {
      return xaAirOptLScStripBlkref(opnd, dropM);
    } else if (al_eq(tag, sym("sw-arm"))) {
      const bref = nth(2n, opnd);
      const nbref = xaAirOptLScStripBlkref(bref, dropM);
      if (al_eq(nbref, bref)) {
        return opnd;
      } else {
        return [sym("sw-arm"), nth(1n, opnd), nbref];
      }
    } else {
      return opnd;
    }
  }
}

/** Strips eliminated parameter slots across a terminator's operand list, preserving identity when unchanged. */
export function xaAirOptLScStripOps(ops: unknown, dropM: unknown, acc: unknown, chg: unknown): unknown {
  if ((ops === null)) {
    if (al_truthy(chg)) {
      return reverse(acc);
    } else {
      return null;
    }
  } else {
    const o0 = head(ops);
    const o1 = xaAirOptLScStripOp(o0, dropM);
    return xaAirOptLScStripOps(tail(ops), dropM, cons(o1, acc), (al_truthy(chg) ? chg : al_bool((!(al_eq(o0, o1))))));
  }
}

/** Rewrites a terminator's blk-ref argument lists to match stripped target block parameters. */
export function xaAirOptLScStripTerm(term: unknown, dropM: unknown): unknown {
  if (((term === null) || (al_len(dropM) === 0n))) {
    return term;
  } else {
    const args = xaAirTermArgs(term);
    const nargs = xaAirOptLScStripOps(args, dropM, null, null);
    if ((nargs === null)) {
      return term;
    } else {
      return xaAirMkTerm(xaAirTermOp(term), nargs, xaAirTermSrc(term), xaAirTermAttrs(term));
    }
  }
}

/** Applies eliminated block params, stripped edge args, and transitive substitutions across reachable blocks. */
export function xaAirOptLScApplyRpo(rpo: unknown, blocks: unknown, dropM: unknown, newBpM: unknown, subst: unknown, blksM: unknown): unknown {
  if ((rpo === null)) {
    return blksM;
  } else {
    const b = head(rpo);
    const blk = al_vec_ref(blocks, b);
    const hasNbp = al_bool(newBpM.has(b));
    const bp1 = (al_truthy(hasNbp) ? newBpM.get(b) : xaAirBlkParams(blk));
    const insts0 = xaAirBlkInsts(blk);
    const insts1 = xaAirOptSubstInstsIfChanged(insts0, 0n, al_len(insts0), subst);
    const term0 = xaAirBlkTerm(blk);
    const term1 = xaAirOptLScStripTerm(term0, dropM);
    const term2 = xaAirOptSubstTerm(term1, subst);
    const nblksM = (
      (al_truthy(hasNbp) || (!(al_eq(insts1, insts0))) || (!(al_eq(term2, term0))))
        ? mapPut(blksM, b, xaAirMkBlk(b, xaAirBlkName(blk), bp1, insts1, term2, xaAirBlkAttrs(blk)))
        : blksM
    );
    return xaAirOptLScApplyRpo(tail(rpo), blocks, dropM, newBpM, subst, nblksM);
  }
}

/** Looks up a block's latest version from an edit overlay map or falls back to the original block vector. */
export function xaAirOptLScBlkAt(b: unknown, blocks: unknown, blksM: unknown): unknown {
  const eb = blksM.get(b);
  if ((eb === null)) {
    return al_vec_ref(blocks, b);
  } else {
    return eb;
  }
}

/** Checks whether target block tblk has compatible attributes for merging into a predecessor with cold flag cur-cold. */
export function xaAirOptLScMergeAttrsOkP(tattrs: unknown, curCold: unknown): unknown {
  return (
    (tattrs === null)
      ? true
      : (
        al_truthy(curCold)
          ? (pairp(tattrs) ? ((tail(tattrs) === null) ? xaAirOptTagsHasP(tattrs, "cold") : null) : null)
          : null
      )
  );
}

/** Checks whether a block's first instruction is a pinned op (such as h.refine) that must stay in the leading prefix. */
export function xaAirOptLScStartsPinnedP(insts: unknown): unknown {
  if ((al_len(insts) <= 0n)) {
    return null;
  } else {
    const op = xaAirInstOp(al_vec_ref(insts, 0n));
    const opstr = (stringp(op) ? op : al_str(op));
    const info = xaAirOpInfo(opstr);
    return (al_bool((!(info === null))) && al_bool((!((nth(5n, info) & 4n) === 0n))));
  }
}

/** Checks if a terminator is a parameterless unconditional jump and returns its target block ID, or nil. */
export function xaAirOptLScJumpTargetId(term: unknown, blkidx: unknown): unknown {
  if (((!(term === null)) && al_equal(al_str(xaAirTermOp(term)), "jump"))) {
    const targs = xaAirTermArgs(term);
    if ((pairp(targs) &&
      (tail(targs) === null) &&
      al_eq(xaAirVOpTag(head(targs)), sym("blk-ref")) &&
      (xaAirVOpArg2(head(targs)) === null))) {
      return blkidx.get(xaAirVOpArg1(head(targs)));
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Follows a chain of single-predecessor parameterless unconditional jumps from head block b, absorbing each target. */
export function xaAirOptLScMergeChain(b: unknown, curTerm: unknown, curCold: unknown, curHasCe: unknown, revAcc: unknown, blocks: unknown, blksM: unknown, blkidx: unknown, inCntM: unknown, abnormalM: unknown, hasCeM: unknown, absorbed: unknown, mergedAny: unknown): unknown {
  const tid = (al_truthy(curHasCe) ? null : xaAirOptLScJumpTargetId(curTerm, blkidx));
  if (((tid === null) ||
    (tid === 0n) ||
    (tid === b) ||
    absorbed.has(tid) ||
    abnormalM.has(tid) ||
    (!(al_equal(inCntM.get(tid), 1n))))) {
    return [revAcc, curTerm, absorbed, mergedAny];
  } else {
    const tblk = xaAirOptLScBlkAt(tid, blocks, blksM);
    const tparams = xaAirBlkParams(tblk);
    const tattrs = xaAirBlkAttrs(tblk);
    const ti = xaAirBlkInsts(tblk);
    const predNonempty = (
      al_truthy(mergedAny)
        ? pairp(revAcc)
        : al_bool((al_len(xaAirBlkInsts(xaAirOptLScBlkAt(b, blocks, blksM))) > 0n))
    );
    if (((!(tparams === null)) ||
      (!(al_truthy(xaAirOptLScMergeAttrsOkP(tattrs, curCold)))) ||
      (al_truthy(predNonempty) && al_truthy(xaAirOptLScStartsPinnedP(ti))))) {
      return [revAcc, curTerm, absorbed, mergedAny];
    } else {
      const baseRev = (
        al_truthy(mergedAny)
          ? revAcc
          : (() => {
            const bi = xaAirBlkInsts(xaAirOptLScBlkAt(b, blocks, blksM));
            return xaAirOptVecToRevList(bi, 0n, al_len(bi), null);
          })()
      );
      const nrev = xaAirOptVecToRevList(ti, 0n, al_len(ti), baseRev);
      return xaAirOptLScMergeChain(b, xaAirBlkTerm(tblk), curCold, al_bool(hasCeM.has(tid)), nrev, blocks, blksM, blkidx, inCntM, abnormalM, hasCeM, mapPut(absorbed, tid, true), true);
    }
  }
}

/** Merges single-predecessor unconditional-jump blocks in forward RPO order (always starting at chain heads). */
export function xaAirOptLScMergeRpo(rpo: unknown, blocks: unknown, blksM: unknown, blkidx: unknown, inCntM: unknown, abnormalM: unknown, hasCeM: unknown, mergedM: unknown, absorbed: unknown): unknown {
  if ((rpo === null)) {
    return cons(mergedM, absorbed);
  } else {
    const b = head(rpo);
    if (absorbed.has(b)) {
      return xaAirOptLScMergeRpo(tail(rpo), blocks, blksM, blkidx, inCntM, abnormalM, hasCeM, mergedM, absorbed);
    } else {
      const blk = xaAirOptLScBlkAt(b, blocks, blksM);
      const coldP = xaAirOptTagsHasP(xaAirBlkAttrs(blk), "cold");
      const mc = xaAirOptLScMergeChain(b, xaAirBlkTerm(blk), coldP, al_bool(hasCeM.has(b)), null, blocks, blksM, blkidx, inCntM, abnormalM, hasCeM, absorbed, null);
      if ((nth(3n, mc) === null)) {
        return xaAirOptLScMergeRpo(tail(rpo), blocks, blksM, blkidx, inCntM, abnormalM, hasCeM, mergedM, absorbed);
      } else {
        const nblk = xaAirMkBlk(
          b,
          xaAirBlkName(blk),
          xaAirBlkParams(blk),
          xaAirListToVec(reverse(nth(0n, mc))),
          nth(1n, mc),
          xaAirBlkAttrs(blk)
        );
        return xaAirOptLScMergeRpo(tail(rpo), blocks, blksM, blkidx, inCntM, abnormalM, hasCeM, mapPut(mergedM, b, nblk), nth(2n, mc));
      }
    }
  }
}

/** Compacts surviving reachable, non-absorbed blocks contiguously from 0 while recording old-to-new IDs and blkidx. */
export function xaAirOptLScCompactLoop(blocks: unknown, b: unknown, nb: unknown, rpoNum: unknown, blksM: unknown, mergedM: unknown, absorbed: unknown, nextId: unknown, acc: unknown, blkidx: unknown, idMap: unknown): unknown {
  if ((b >= nb)) {
    return [xaAirListToVec(reverse(acc)), blkidx, idMap];
  } else if ((((b === 0n) || al_truthy(xaAirOptRnHas(rpoNum, b))) && (!absorbed.has(b)))) {
    const mb = mergedM.get(b);
    const blk0 = ((!(mb === null)) ? mb : xaAirOptLScBlkAt(b, blocks, blksM));
    const bname = xaAirBlkName(blk0);
    const nblk = (
      (xaAirBlkId(blk0) === nextId)
        ? blk0
        : xaAirMkBlk(
          nextId,
          bname,
          xaAirBlkParams(blk0),
          xaAirBlkInsts(blk0),
          xaAirBlkTerm(blk0),
          xaAirBlkAttrs(blk0)
        )
    );
    return xaAirOptLScCompactLoop(blocks, al_wrap((b + 1n)), nb, rpoNum, blksM, mergedM, absorbed, al_wrap((nextId + 1n)), cons(nblk, acc), mapPut(blkidx, bname, nextId), ((idMap === null) ? null : mapPut(idMap, b, nextId)));
  } else {
    return xaAirOptLScCompactLoop(blocks, al_wrap((b + 1n)), nb, rpoNum, blksM, mergedM, absorbed, nextId, acc, blkidx, idMap);
  }
}

/** Recognizes a plain scalar instruction whose only destination is the requested SSA name. */
// local
function xaAirOptLGuardDefP(ins: unknown, name: unknown, op: unknown, ty: unknown): unknown {
  const ds = xaAirInstDsts(ins);
  return (
    pairp(ds) &&
    (
      al_bool((tail(ds) === null)) &&
      (
        al_equal(xaAirVDstName(head(ds)), name) &&
        (
          al_equal(xaAirVDstType(head(ds)), ty) &&
          (
            al_equal(xaAirInstOp(ins), op) &&
            (al_bool((xaAirInstFacts(ins) === null)) && al_bool((xaAirInstAttrs(ins) === null)))
          )
        )
      )
    )
  );
}

/**
 * Visits a nil-first list loop as pair-first instead. Only the two pure tag-test instructions move;
 * an exact nil test still distinguishes the normal loop exit from the original improper-list error.
 */
// local
function xaAirOptLPairFirst(blocks: unknown, blkidx: unknown, inCnt: unknown, valtbl: unknown): unknown {
  const p = al_at(blocks, 0n);
  const pi = xaAirBlkInsts(p);
  const pn = al_len(pi);
  const pt = xaAirBlkTerm(p);
  if (((pn >= 2n) &&
    al_equal(xaAirTermOp(pt), "br") &&
    (xaAirTermAttrs(pt) === null) &&
    al_truthy(xaAirOptTagsHasP(xaAirBlkAttrs(p), "loop-header")))) {
    const pa = xaAirTermArgs(pt);
    const nilTest = al_at(pi, al_wrap((pn - 1n)));
    const n = (
      (al_eq(xaAirVOpTag(head(pa)), sym("var")) &&
        al_truthy(xaAirOptLGuardDefP(nilTest, xaAirVOpArg1(head(pa)), "l.eq", "b1")))
        ? xaAirOptLKgfVarImm(xaAirInstArgs(nilTest))
        : null
    );
    const second = nth(2n, pa);
    const sid = (
      (pairp(n) && al_equal(tail(n), 7n) && (xaAirVOpArg2(second) === null))
        ? blkidx.get(xaAirVOpArg1(second))
        : null
    );
    if (((!(sid === null)) && (sid > 0n) && al_equal(inCnt.get(sid), 1n))) {
      const s = al_at(blocks, sid);
      const si = xaAirBlkInsts(s);
      const st = xaAirBlkTerm(s);
      if ((((al_len(si) === 2n) || (al_len(si) === 3n)) &&
        (xaAirBlkParams(s) === null) &&
        (xaAirBlkAttrs(s) === null) &&
        al_equal(xaAirTermOp(st), "br") &&
        (xaAirTermAttrs(st) === null))) {
        return xaAirOptLPairFirstRewrite(p, pi, pn, pa, n, s, si, st, blocks, blkidx, valtbl, nilTest);
      } else {
        return null;
      }
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/**
 * Hoist `word & 7 == 1` past `word == 7`, moving the original nil comparison
 * only when its old terminator is the sole user.
 */
// local
function xaAirOptLPairFirstRewrite(p: unknown, pi: unknown, pn: unknown, pa: unknown, n: unknown, s: unknown, si: unknown, st: unknown, blocks: unknown, blkidx: unknown, valtbl: unknown, nilTest: unknown): unknown {
  const sn = al_len(si);
  const ma = al_at(si, al_wrap((sn - 2n)));
  const te = al_at(si, al_wrap((sn - 1n)));
  const sa = xaAirTermArgs(st);
  const m = xaAirOptLKgfVarImm(xaAirInstArgs(ma));
  const c = xaAirOptLKgfVarImm(xaAirInstArgs(te));
  const err = nth(2n, sa);
  const errId = blkidx.get(xaAirVOpArg1(err));
  if ((pairp(m) &&
    al_equal(tail(m), 7n) &&
    pairp(c) &&
    al_equal(tail(c), 1n) &&
    al_truthy((
      (sn === 2n)
        ? al_equal(head(m), head(n))
        : (() => {
          const v = al_at(si, 0n);
          const pv = al_at(pi, al_wrap((pn - 2n)));
          return (
            al_truthy(xaAirOptLGuardDefP(v, head(m), "l.val.bits", "i64"))
              ? (
                al_truthy(xaAirOptLGuardDefP(pv, head(n), "l.val.bits", "i64"))
                  ? al_equal(xaAirInstArgs(v), xaAirInstArgs(pv))
                  : null
              )
              : null
          );
        })()
    )) &&
    al_equal(xaAirVValType(head(n), valtbl), "i64") &&
    al_truthy(xaAirOptLGuardDefP(ma, head(c), "l.and", "i64")) &&
    al_eq(xaAirVOpTag(head(sa)), sym("var")) &&
    al_truthy(xaAirOptLGuardDefP(te, xaAirVOpArg1(head(sa)), "l.eq", "b1")) &&
    (!(errId === null)) &&
    (errId > 0n) &&
    al_truthy((() => {
      const b = al_at(blocks, errId);
      return (
        al_bool((al_len(xaAirBlkInsts(b)) === 0n)) &&
        (
          al_equal(xaAirTermOp(xaAirBlkTerm(b)), "trap") &&
          al_equal(xaAirTermArgs(xaAirBlkTerm(b)), [[sym("imm-sym"), "pair"]])
        )
      );
    })()) &&
    al_truthy((() => {
      const name = xaAirVOpArg1(head(pa));
      return al_equal((xaAirOptLFdCountWant(blocks, 0n, al_len(blocks), mapPut(new Map(), name, true), new Map())).get(name), 1n);
    })()))) {
    const src = xaAirTermSrc(st);
    const si1 = [nilTest];
    const pi1 = xaAirListToVec(reverse(xaAirOptVecToRevList(si, 0n, sn, xaAirOptVecToRevList(pi, 0n, al_wrap((pn - 1n)), null))));
    const pt1 = xaAirMkTerm("br", [head(sa), nth(1n, sa), nth(2n, pa)], src, null);
    const st1 = xaAirMkTerm("br", [head(pa), nth(1n, pa), err], src, null);
    const p1 = xaAirMkBlk(0n, xaAirBlkName(p), xaAirBlkParams(p), pi1, pt1, xaAirBlkAttrs(p));
    const s1 = xaAirMkBlk(xaAirBlkId(s), xaAirBlkName(s), null, si1, st1, ["cold"]);
    return mapPut(mapPut(new Map(), 0n, p1), xaAirBlkId(s), s1);
  } else {
    return null;
  }
}

/**
 * Runs AIR-L trivial/loop-invariant block-parameter elimination, single-predecessor jump block merging,
 * and unreachable-block compaction; returns (blocks blkidx changed rpo-pair).
 */
export function xaAirOptLSimpCfgCore(blocks: unknown, origBlocks: unknown, blkidx: unknown, valtbl: unknown, rrOpt: unknown, hasHnd: unknown, hasHcase: unknown): unknown {
  const nb = al_len(blocks);
  if ((nb <= 1n)) {
    return [blocks, blkidx, null, ((nb === 1n) ? cons([0n], mapPut(new Map(), 0n, 0n)) : null)];
  } else {
    const rr = ((rrOpt === null) ? xaAirOptBlksRpoOpt(blocks, blkidx, hasHnd) : rrOpt);
    const rpo = head(rr);
    const rpoNum = tail(rr);
    const sc = xaAirOptLScScanRpo(rpo, blocks, blkidx, (al_truthy(hasHnd) ? hasHnd : hasHcase), new Map(), new Map(), new Map(), new Map());
    const inEdgesM = nth(0n, sc);
    const inCntM = nth(1n, sc);
    const abnormalM = nth(2n, sc);
    const hasCeM = nth(3n, sc);
    const rw = (
      (al_truthy(hasHnd) || al_truthy(hasHcase))
        ? null
        : xaAirOptLPairFirst(blocks, blkidx, inCntM, valtbl)
    );
    const bs = ((rw === null) ? blocks : xaAirOptHMergeBlks(blocks, 0n, nb, rw, null));
    const rr1 = ((rw === null) ? rr : xaAirOptBlksRpoOpt(bs, blkidx, null));
    const rpo1 = head(rr1);
    const rn1 = tail(rr1);
    const el = xaAirOptLScFindElim(rpo1, bs, origBlocks, inEdgesM, abnormalM, rn1, valtbl, new Map(), new Map(), new Map());
    const dropM = nth(0n, el);
    const newBpM = nth(1n, el);
    const subst = nth(2n, el);
    const blksM = (
      (al_len(dropM) === 0n)
        ? new Map()
        : xaAirOptLScApplyRpo(rpo1, bs, dropM, newBpM, subst, new Map())
    );
    const mr = xaAirOptLScMergeRpo(rpo1, bs, blksM, blkidx, inCntM, abnormalM, hasCeM, new Map(), new Map());
    const mergedM = head(mr);
    const absorbed = tail(mr);
    const hasUnreach = al_bool((xaAirOptRnCount(rn1) < nb));
    if (((al_len(dropM) === 0n) && (al_len(mergedM) === 0n) && (!al_truthy(hasUnreach)))) {
      return [bs, blkidx, al_bool((!(rw === null))), rr1];
    } else {
      const cp = xaAirOptLScCompactLoop(bs, 0n, nb, rn1, blksM, mergedM, absorbed, 0n, null, new Map(), xaAirOptIdmInit(nb));
      const nblks = nth(0n, cp);
      const nblkidx = nth(1n, cp);
      const idMap = xaAirOptIdmTable(nb, rn1, absorbed, nth(2n, cp));
      const nrpo = xaAirOptRemapRpo(rpo1, idMap, null);
      const nrpoNum = xaAirOptRpoRank(nrpo, al_len(nblks));
      return [nblks, nblkidx, true, cons(nrpo, nrpoNum)];
    }
  }
}

/** Extracts `(cond-var h-id c-id)` from a 0-arg `br` terminator between two distinct non-self blocks, else nil. */
export function xaAirOptLFdBr(blk: unknown, b: unknown, blkidx: unknown): unknown {
  const term = xaAirBlkTerm(blk);
  if (((term === null) ||
    (!(al_equal((() => {
      const o = xaAirTermOp(term);
      if (stringp(o)) {
        return o;
      } else {
        return al_str(o);
      }
    })(), "br"))))) {
    return null;
  } else {
    const targs = xaAirTermArgs(term);
    const c = nth(0n, targs);
    const tr = nth(1n, targs);
    const fr = nth(2n, targs);
    if ((al_eq(xaAirVOpTag(c), sym("var")) &&
      al_eq(xaAirVOpTag(tr), sym("blk-ref")) &&
      (xaAirVOpArg2(tr) === null) &&
      al_eq(xaAirVOpTag(fr), sym("blk-ref")) &&
      (xaAirVOpArg2(fr) === null))) {
      const hi = blkidx.get(xaAirVOpArg1(tr));
      const ci = blkidx.get(xaAirVOpArg1(fr));
      if (((!(hi === null)) &&
        (!(ci === null)) &&
        (!(hi === ci)) &&
        (!(hi === b)) &&
        (!(ci === b)) &&
        (hi > 0n) &&
        (ci > 0n))) {
        return [xaAirVOpArg1(c), hi, ci];
      } else {
        return null;
      }
    } else {
      return null;
    }
  }
}

/** Extracts `(tgt-id . edge-args)` from an unconditional `jump` terminator, else nil. */
export function xaAirOptLFdJump(blk: unknown, blkidx: unknown): unknown {
  const term = xaAirBlkTerm(blk);
  if (((term === null) ||
    (!(al_equal((() => {
      const o = xaAirTermOp(term);
      if (stringp(o)) {
        return o;
      } else {
        return al_str(o);
      }
    })(), "jump"))))) {
    return null;
  } else {
    const r = head(xaAirTermArgs(term));
    if (al_eq(xaAirVOpTag(r), sym("blk-ref"))) {
      const tid = blkidx.get(xaAirVOpArg1(r));
      if (((!(tid === null)) && (tid > 0n))) {
        return cons(tid, xaAirVOpArg2(r));
      } else {
        return null;
      }
    } else {
      return null;
    }
  }
}

/**
 * Fast zero-map probe checking whether any block in `blocks` starts two consecutive diamond shapes
 * `P->(h1,c1)->j1->(h2,c2)->j2` whose join `j1` has at most 3 instructions.
 */
export function xaAirOptLFdHasCandP(blocks: unknown, b: unknown, nb: unknown, blkidx: unknown): unknown {
  if ((b >= nb)) {
    return null;
  } else {
    const br1 = xaAirOptLFdBr(al_vec_ref(blocks, b), b, blkidx);
    if ((br1 === null)) {
      return xaAirOptLFdHasCandP(blocks, al_wrap((b + 1n)), nb, blkidx);
    } else {
      const j1a = xaAirOptLFdJump(al_vec_ref(blocks, nth(1n, br1)), blkidx);
      const j1b = ((j1a === null) ? null : xaAirOptLFdJump(al_vec_ref(blocks, nth(2n, br1)), blkidx));
      if (((!(j1b === null)) && (head(j1a) === head(j1b)))) {
        const bj1 = al_vec_ref(blocks, head(j1a));
        const br2 = ((al_len(xaAirBlkInsts(bj1)) <= 3n) ? xaAirOptLFdBr(bj1, head(j1a), blkidx) : null);
        if ((br2 === null)) {
          return xaAirOptLFdHasCandP(blocks, al_wrap((b + 1n)), nb, blkidx);
        } else {
          const j2a = xaAirOptLFdJump(al_vec_ref(blocks, nth(1n, br2)), blkidx);
          const j2b = ((j2a === null) ? null : xaAirOptLFdJump(al_vec_ref(blocks, nth(2n, br2)), blkidx));
          if (((!(j2b === null)) && (head(j2a) === head(j2b)))) {
            return true;
          } else {
            return xaAirOptLFdHasCandP(blocks, al_wrap((b + 1n)), nb, blkidx);
          }
        }
      } else {
        return xaAirOptLFdHasCandP(blocks, al_wrap((b + 1n)), nb, blkidx);
      }
    }
  }
}

/**
 * Tail-recursive counting worklist: `ops` is the operand list being scanned and `rest` the stack of operand lists
 * suspended at a nested blk-ref or sw-arm, keeping the nested walk free of non-tail direct self-recursion.
 */
export function xaAirOptLFdUseOpsWl(ops: unknown, rest: unknown, want: unknown, um: unknown): unknown {
  if ((ops === null)) {
    if ((rest === null)) {
      return um;
    } else {
      return xaAirOptLFdUseOpsWl(head(rest), tail(rest), want, um);
    }
  } else {
    const o = head(ops);
    const tg = (pairp(o) ? head(o) : null);
    if (al_eq(tg, sym("var"))) {
      const nm = nth(1n, o);
      if (((!(want === null)) && (!want.has(nm)))) {
        return xaAirOptLFdUseOpsWl(tail(ops), rest, want, um);
      } else {
        const c = um.get(nm);
        return xaAirOptLFdUseOpsWl(tail(ops), rest, want, mapPut(um, nm, ((c === null) ? 1n : al_wrap((c + 1n)))));
      }
    } else if (al_eq(tg, sym("blk-ref"))) {
      return xaAirOptLFdUseOpsWl(nth(2n, o), cons(tail(ops), rest), want, um);
    } else if ((al_eq(tg, sym("sw-arm")) && pairp(nth(2n, o)) && al_eq(head(nth(2n, o)), sym("blk-ref")))) {
      return xaAirOptLFdUseOpsWl(nth(2n, nth(2n, o)), cons(tail(ops), rest), want, um);
    } else {
      return xaAirOptLFdUseOpsWl(tail(ops), rest, want, um);
    }
  }
}

/** Increments SSA var use counts in `um` for an operand list (only for vars in `want` when `want` is non-nil). */
export function xaAirOptLFdUseOps(ops: unknown, want: unknown, um: unknown): unknown {
  return xaAirOptLFdUseOpsWl(ops, null, want, um);
}

/** Records canonical unattributed `l.eq`/`l.ne` definitions in `eq-m` across one block's instructions. */
export function xaAirOptLFdScanEq(insts: unknown, i: unknown, n: unknown, eqM: unknown): unknown {
  if ((i >= n)) {
    return eqM;
  } else {
    const ins = al_vec_ref(insts, i);
    const op0 = xaAirInstOp(ins);
    const op = (stringp(op0) ? op0 : al_str(op0));
    const dsts = xaAirInstDsts(ins);
    const args = xaAirInstArgs(ins);
    const eq1 = (
      (pairp(dsts) &&
        (tail(dsts) === null) &&
        (xaAirInstAttrs(ins) === null) &&
        (al_equal(op, "l.eq") || al_equal(op, "l.ne")) &&
        pairp(args) &&
        pairp(tail(args)))
        ? (() => {
          const k = xaAirOptGvnTestKey(op, nth(0n, args), nth(1n, args));
          if ((k === null)) {
            return eqM;
          } else {
            return mapPut(eqM, xaAirVDstName(head(dsts)), k);
          }
        })()
        : eqM
    );
    return xaAirOptLFdScanEq(insts, al_wrap((i + 1n)), n, eq1);
  }
}

/** Adds single-dst names of `insts` to `want` so global use counting ignores unrelated SSA variables. */
export function xaAirOptLFdAddWant(insts: unknown, i: unknown, n: unknown, want: unknown): unknown {
  if ((i >= n)) {
    return want;
  } else {
    const dsts = xaAirInstDsts(al_vec_ref(insts, i));
    return xaAirOptLFdAddWant(insts, al_wrap((i + 1n)), n, ((pairp(dsts) && (tail(dsts) === null)) ? mapPut(want, xaAirVDstName(head(dsts)), true) : want));
  }
}

/** Counts incoming terminator edges into each block id. */
export function xaAirOptLFdIncntOps(ops: unknown, blkidx: unknown, ic: unknown): unknown {
  if ((ops === null)) {
    return ic;
  } else {
    const o = head(ops);
    const tg = (pairp(o) ? head(o) : null);
    const bref = (al_eq(tg, sym("blk-ref")) ? o : ((al_eq(tg, sym("sw-arm")) && pairp(nth(2n, o)) && al_eq(head(nth(2n, o)), sym("blk-ref"))) ? nth(2n, o) : null));
    const tid = ((bref === null) ? null : blkidx.get(nth(1n, bref)));
    return xaAirOptLFdIncntOps(tail(ops), blkidx, (
      (tid === null)
        ? ic
        : (() => {
          const c = ic.get(tid);
          return mapPut(ic, tid, ((c === null) ? 1n : al_wrap((c + 1n))));
        })()
    ));
  }
}

/** Pass 1: builds `in-cnt-m` and `eq-def-m` across all blocks without counting unrelated SSA variable uses. */
export function xaAirOptLFdAnalyze1(blocks: unknown, b: unknown, nb: unknown, blkidx: unknown, ic: unknown, eqM: unknown): unknown {
  if ((b >= nb)) {
    return cons(ic, eqM);
  } else {
    const blk = al_vec_ref(blocks, b);
    const insts = xaAirBlkInsts(blk);
    const term = xaAirBlkTerm(blk);
    const targs = ((term === null) ? null : xaAirTermArgs(term));
    return xaAirOptLFdAnalyze1(blocks, al_wrap((b + 1n)), nb, blkidx, xaAirOptLFdIncntOps(targs, blkidx, ic), xaAirOptLFdScanEq(insts, 0n, al_len(insts), eqM));
  }
}

/**
 * Collects dst names of candidate diamond joins `j1` whose branch condition matches their predecessor diamond's,
 * returning `(want . any-candidate)` so a 0-instruction `j1` still reports a candidate and fusion stays local.
 */
export function xaAirOptLFdCollectWant(blocks: unknown, b: unknown, nb: unknown, blkidx: unknown, ic: unknown, eqM: unknown, want: unknown, cand: unknown): unknown {
  if ((b >= nb)) {
    return cons(want, cand);
  } else {
    const br1 = xaAirOptLFdBr(al_vec_ref(blocks, b), b, blkidx);
    if ((br1 === null)) {
      return xaAirOptLFdCollectWant(blocks, al_wrap((b + 1n)), nb, blkidx, ic, eqM, want, cand);
    } else {
      const h1 = nth(1n, br1);
      const c1b = nth(2n, br1);
      const j1a = (
        (al_equal(ic.get(h1), 1n) && al_equal(ic.get(c1b), 1n))
          ? xaAirOptLFdJump(al_vec_ref(blocks, h1), blkidx)
          : null
      );
      const j1b = ((j1a === null) ? null : xaAirOptLFdJump(al_vec_ref(blocks, c1b), blkidx));
      if (((!(j1b === null)) && (head(j1a) === head(j1b)) && al_equal(ic.get(head(j1a)), 2n))) {
        const j1 = head(j1a);
        const bj1 = al_vec_ref(blocks, j1);
        const j1i = xaAirBlkInsts(bj1);
        const br2 = ((al_len(j1i) <= 3n) ? xaAirOptLFdBr(bj1, j1, blkidx) : null);
        if (((!(br2 === null)) && al_truthy(xaAirOptLFdSameCondP(nth(0n, br1), nth(0n, br2), eqM)))) {
          return xaAirOptLFdCollectWant(blocks, al_wrap((b + 1n)), nb, blkidx, ic, eqM, xaAirOptLFdAddWant(j1i, 0n, al_len(j1i), want), true);
        } else {
          return xaAirOptLFdCollectWant(blocks, al_wrap((b + 1n)), nb, blkidx, ic, eqM, want, cand);
        }
      } else {
        return xaAirOptLFdCollectWant(blocks, al_wrap((b + 1n)), nb, blkidx, ic, eqM, want, cand);
      }
    }
  }
}

/**
 * Counts uses inside one block's instruction range `i..n`, restricted to the tiny `want` set of
 * candidate join-block SSA values so unrelated variables never enter the count map.
 */
export function xaAirOptLFdCountWantInsts(insts: unknown, i: unknown, n: unknown, want: unknown, um: unknown): unknown {
  if ((i >= n)) {
    return um;
  } else {
    return xaAirOptLFdCountWantInsts(insts, al_wrap((i + 1n)), n, want, xaAirOptLFdUseOps(xaAirInstArgs(al_vec_ref(insts, i)), want, um));
  }
}

/** Counts uses across all blocks restricted to `want`. */
export function xaAirOptLFdCountWant(blocks: unknown, b: unknown, nb: unknown, want: unknown, um: unknown): unknown {
  if ((b >= nb)) {
    return um;
  } else {
    const blk = al_vec_ref(blocks, b);
    const insts = xaAirBlkInsts(blk);
    const u1 = xaAirOptLFdCountWantInsts(insts, 0n, al_len(insts), want, um);
    const term = xaAirBlkTerm(blk);
    return xaAirOptLFdCountWant(blocks, al_wrap((b + 1n)), nb, want, ((term === null) ? u1 : xaAirOptLFdUseOps(xaAirTermArgs(term), want, u1)));
  }
}

/** Counts only candidate join definitions used by an arm; unrelated SSA values need no counts. */
export function xaAirOptLFdBlkUses(blk: unknown, want: unknown): unknown {
  const insts = xaAirBlkInsts(blk);
  const u1 = xaAirOptLFdCountWantInsts(insts, 0n, al_len(insts), want, new Map());
  const term = xaAirBlkTerm(blk);
  if ((term === null)) {
    return u1;
  } else {
    return xaAirOptLFdUseOps(xaAirTermArgs(term), want, u1);
  }
}

/**
 * Partitions `j1`'s instructions into `(h-insts . c-insts)` (dropping the redundant `br` condition `c2`),
 * returning nil if any instruction has effects or escapes beyond a single successor arm (`h2` or `c2b`).
 */
export function xaAirOptLFdSplitJ1(insts: unknown, i: unknown, n: unknown, c2: unknown, um: unknown, uh2: unknown, uc2: unknown, hAcc: unknown, cAcc: unknown): unknown {
  if ((i >= n)) {
    return cons(reverse(hAcc), reverse(cAcc));
  } else {
    const ins = al_vec_ref(insts, i);
    const dsts = xaAirInstDsts(ins);
    const op0 = xaAirInstOp(ins);
    const op = (stringp(op0) ? op0 : al_str(op0));
    const d0 = ((pairp(dsts) && (tail(dsts) === null)) ? xaAirVDstName(head(dsts)) : null);
    if ((d0 === null)) {
      return null;
    } else if ((al_equal(d0, c2) && al_equal(um.get(d0), 1n))) {
      return xaAirOptLFdSplitJ1(insts, al_wrap((i + 1n)), n, c2, um, uh2, uc2, hAcc, cAcc);
    } else if ((!((xaAirInstAttrs(ins) === null) && al_truthy(xaAirOptDcePureFastP(op))))) {
      return null;
    } else {
      const tot = um.get(d0);
      const nh = uh2.get(d0);
      const nc = uc2.get(d0);
      if (((!(nc === null)) && (nh === null) && al_equal(tot, nc))) {
        return xaAirOptLFdSplitJ1(insts, al_wrap((i + 1n)), n, c2, um, uh2, uc2, hAcc, cons(ins, cAcc));
      } else if (((!(nh === null)) && (nc === null) && al_equal(tot, nh))) {
        return xaAirOptLFdSplitJ1(insts, al_wrap((i + 1n)), n, c2, um, uh2, uc2, cons(ins, hAcc), cAcc);
      } else {
        return null;
      }
    }
  }
}

/** Builds substitution map `param-name -> arg-op` from block parameters and edge arguments. */
export function xaAirOptLFdSubstMap(params: unknown, args: unknown, sm: unknown): unknown {
  if (((params === null) || (args === null))) {
    return sm;
  } else {
    return xaAirOptLFdSubstMap(tail(params), tail(args), mapPut(sm, xaAirVParamName(head(params)), head(args)));
  }
}

/** Appends vector `v` of instructions onto reverse accumulator `acc` (optionally substituting with `sm`). */
export function xaAirOptLFdAppendVec(v: unknown, i: unknown, n: unknown, sm: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return acc;
  } else {
    const ins = al_vec_ref(v, i);
    return xaAirOptLFdAppendVec(v, al_wrap((i + 1n)), n, sm, cons(((sm === null) ? ins : xaAirOptSubstInst(ins, sm)), acc));
  }
}

/** Appends list `ls` of instructions onto reverse accumulator `acc` (optionally substituting with `sm`). */
export function xaAirOptLFdAppendList(ls: unknown, sm: unknown, acc: unknown): unknown {
  if ((ls === null)) {
    return acc;
  } else {
    const ins = head(ls);
    return xaAirOptLFdAppendList(tail(ls), sm, cons(((sm === null) ? ins : xaAirOptSubstInst(ins, sm)), acc));
  }
}

/** Substitutes an operand list with `sm` (or returns `args` unchanged when `sm` is nil). */
export function xaAirOptLFdSubstOps(args: unknown, sm: unknown, acc: unknown): unknown {
  if ((sm === null)) {
    return args;
  } else if ((args === null)) {
    return reverse(acc);
  } else {
    return xaAirOptLFdSubstOps(tail(args), sm, cons(xaAirOptSubstOp(head(args), sm), acc));
  }
}

/** True when two branch condition vars `c1` and `c2` are provably identical (`eq` or same pure `l.eq`/`l.ne` key). */
export function xaAirOptLFdSameCondP(c1: unknown, c2: unknown, eqM: unknown): unknown {
  return (
    al_equal(c1, c2)
      ? true
      : (() => {
        const k1 = eqM.get(c1);
        return (al_bool((!(k1 === null))) && al_equal(k1, eqM.get(c2)));
      })()
  );
}

/** True when a block has no handler or loop-header attribute. */
export function xaAirOptLFdPlainBlkP(blk: unknown): unknown {
  const a = xaAirBlkAttrs(blk);
  return (
    al_bool((!(al_truthy(xaAirOptTagsHasP(a, "handler"))))) &&
    al_bool((!(al_truthy(xaAirOptTagsHasP(a, "loop-header")))))
  );
}

/** Looks up current version of block `id` in `blks-m` fallback `blocks`. */
export function xaAirOptLFdGetBlk(id: unknown, blocks: unknown, blksM: unknown): unknown {
  const b = blksM.get(id);
  if ((b === null)) {
    return al_vec_ref(blocks, id);
  } else {
    return b;
  }
}

/** True when every edge argument in `args` is a `'var` operand (preserving var-only ops and `h.refine` dominance). */
export function xaAirOptLFdAllVarsP(args: unknown): unknown {
  if ((args === null)) {
    return true;
  } else if (al_eq(xaAirVOpTag(head(args)), sym("var"))) {
    return xaAirOptLFdAllVarsP(tail(args));
  } else {
    return null;
  }
}

/**
 * Rejects a join parameter whose value cannot be carried across the second diamond's arms once fused:
 * a `ptr` param would be re-read after an intervening safepoint (Rule P1) and any non-droppable fact
 * (`unique`, `young`, arena/immutable ownership) stops holding once the incoming value outlives the join.
 */
export function xaAirOptLFdParamFusableP(p: unknown): unknown {
  return (
    al_bool((!(al_truthy(xaAirVTypeIsP(xaAirVParamType(p), "ptr"))))) &&
    al_bool((!al_truthy(xaAirOptLScProtectedFactP(xaAirVParamFacts(p)))))
  );
}

/** Gates a join's whole parameter list for fusion, symmetric with `xa-air-opt-l-sc-params-loop`'s rejections. */
export function xaAirOptLFdParamsFusableP(ps: unknown): unknown {
  if ((ps === null)) {
    return true;
  } else if (al_truthy(xaAirOptLFdParamFusableP(head(ps)))) {
    return xaAirOptLFdParamsFusableP(tail(ps));
  } else {
    return null;
  }
}

/**
 * True when an instruction ends the lifetime of a value a fused arm would carry past it: `h.arena.exit`
 * kills every val of the closing arena region and a consuming reuse op invalidates its unique operand.
 */
export function xaAirOptLFdKillsCarriedP(ins: unknown): unknown {
  const op0 = xaAirInstOp(ins);
  const opstr = (stringp(op0) ? op0 : al_str(op0));
  return (
    al_equal(opstr, "h.arena.exit")
      ? true
      : ((!((xaAirVOpFlags(xaAirOpInfo(opstr)) & 64n) === 0n)) ? true : xaAirVIsConsumingP(ins))
  );
}

/** Scans `insts[i..n)` for any instruction that would kill a join-parameter value carried into the fused terminator. */
export function xaAirOptLFdKillsCarriedInstsP(insts: unknown, i: unknown, n: unknown): unknown {
  if ((i >= n)) {
    return null;
  } else if (al_truthy(xaAirOptLFdKillsCarriedP(al_vec_ref(insts, i)))) {
    return true;
  } else {
    return xaAirOptLFdKillsCarriedInstsP(insts, al_wrap((i + 1n)), n);
  }
}

/** True when either second-diamond arm kills a value that the join parameters would carry to the new terminator. */
export function xaAirOptLFdArmsKillP(h2i: unknown, c2i: unknown): unknown {
  return al_or(
    xaAirOptLFdKillsCarriedInstsP(h2i, 0n, al_len(h2i)),
    () => xaAirOptLFdKillsCarriedInstsP(c2i, 0n, al_len(c2i))
  );
}

/**
 * Attempts to fuse consecutive same-condition diamonds starting at header `p` (`c1`, `h1`, `c1b` -> `j1` -> ...).
 * Returns `(list blks-m dead-m fused-p)`.
 */
export function xaAirOptLFdFuseFrom(p: unknown, c1: unknown, h1: unknown, c1b: unknown, blocks: unknown, blkidx: unknown, ic: unknown, um: unknown, eqM: unknown, blksM: unknown, deadM: unknown, fused: unknown): unknown {
  const bh1 = xaAirOptLFdGetBlk(h1, blocks, blksM);
  const bc1 = xaAirOptLFdGetBlk(c1b, blocks, blksM);
  const j1a = xaAirOptLFdJump(bh1, blkidx);
  const j1b = ((j1a === null) ? null : xaAirOptLFdJump(bc1, blkidx));
  if (((j1b === null) || (!(head(j1a) === head(j1b))))) {
    return [blksM, deadM, fused];
  } else {
    const j1 = head(j1a);
    const bj1 = xaAirOptLFdGetBlk(j1, blocks, blksM);
    const j1i = xaAirBlkInsts(bj1);
    const br2 = (
      ((j1 === p) ||
        (j1 === h1) ||
        (j1 === c1b) ||
        deadM.has(j1) ||
        (al_len(j1i) > 3n) ||
        (!(al_equal(ic.get(j1), 2n))) ||
        (!al_truthy(xaAirOptLFdPlainBlkP(bj1))))
        ? null
        : xaAirOptLFdBr(bj1, j1, blkidx)
    );
    if (((br2 === null) || (!(al_truthy(xaAirOptLFdSameCondP(c1, nth(0n, br2), eqM)))))) {
      return [blksM, deadM, fused];
    } else {
      const c2 = nth(0n, br2);
      const h2 = nth(1n, br2);
      const c2b = nth(2n, br2);
      const bh2 = xaAirOptLFdGetBlk(h2, blocks, blksM);
      const bc2 = xaAirOptLFdGetBlk(c2b, blocks, blksM);
      const j2a = (
        (deadM.has(h2) ||
          deadM.has(c2b) ||
          blksM.has(h2) ||
          blksM.has(c2b) ||
          (h2 === p) ||
          (h2 === h1) ||
          (h2 === c1b) ||
          (c2b === p) ||
          (c2b === h1) ||
          (c2b === c1b) ||
          (!(al_equal(ic.get(h2), 1n))) ||
          (!(al_equal(ic.get(c2b), 1n))) ||
          pairp(xaAirBlkParams(bh2)) ||
          pairp(xaAirBlkParams(bc2)) ||
          (!al_truthy(xaAirOptLFdPlainBlkP(bh2))) ||
          (!al_truthy(xaAirOptLFdPlainBlkP(bc2))))
          ? null
          : xaAirOptLFdJump(bh2, blkidx)
      );
      const j2b = ((j2a === null) ? null : xaAirOptLFdJump(bc2, blkidx));
      if (((j2b === null) || (!(head(j2a) === head(j2b))))) {
        return [blksM, deadM, fused];
      } else {
        const j2 = head(j2a);
        const bj2 = xaAirOptLFdGetBlk(j2, blocks, blksM);
        const j1p = xaAirBlkParams(bj1);
        const j2p = xaAirBlkParams(bj2);
        if ((deadM.has(j2) ||
          blksM.has(j2) ||
          (j2 === p) ||
          (j2 === h1) ||
          (j2 === c1b) ||
          (j2 === j1) ||
          (j2 === h2) ||
          (j2 === c2b) ||
          (!(al_equal(ic.get(j2), 2n))) ||
          (!al_truthy(xaAirOptLFdPlainBlkP(bj2))) ||
          (!(xaListLen(j1p) === xaListLen(tail(j1a)))) ||
          (!(xaListLen(j1p) === xaListLen(tail(j1b)))) ||
          (!(xaListLen(j2p) === xaListLen(tail(j2a)))) ||
          (!(xaListLen(j2p) === xaListLen(tail(j2b)))) ||
          al_truthy(xaAirOptLScStartsPinnedP(xaAirBlkInsts(bh2))) ||
          al_truthy(xaAirOptLScStartsPinnedP(xaAirBlkInsts(bc2))) ||
          (pairp(j1p) &&
            ((!al_truthy(xaAirOptLFdParamsFusableP(j1p))) ||
              al_truthy(xaAirOptLFdArmsKillP(xaAirBlkInsts(bh2), xaAirBlkInsts(bc2))) ||
              (!(al_truthy(xaAirOptLFdAllVarsP(tail(j1a))) && al_truthy(xaAirOptLFdAllVarsP(tail(j1b))))))))) {
          return [blksM, deadM, fused];
        } else {
          const ni = al_len(j1i);
          const sp = (
            (ni === 0n)
              ? cons(null, null)
              : xaAirOptLFdSplitJ1(j1i, 0n, ni, c2, um, xaAirOptLFdBlkUses(bh2, um), xaAirOptLFdBlkUses(bc2, um), null, null)
          );
          if ((sp === null)) {
            return [blksM, deadM, fused];
          } else {
            const smH = ((j1p === null) ? null : xaAirOptLFdSubstMap(j1p, tail(j1a), new Map()));
            const smC = ((j1p === null) ? null : xaAirOptLFdSubstMap(j1p, tail(j1b), new Map()));
            const h1i = xaAirBlkInsts(bh1);
            const h2i = xaAirBlkInsts(bh2);
            const c1i = xaAirBlkInsts(bc1);
            const c2i = xaAirBlkInsts(bc2);
            const nh1i = xaAirListToVec(reverse(xaAirOptLFdAppendVec(h2i, 0n, al_len(h2i), smH, xaAirOptLFdAppendList(head(sp), smH, xaAirOptLFdAppendVec(h1i, 0n, al_len(h1i), null, null)))));
            const nc1i = xaAirListToVec(reverse(xaAirOptLFdAppendVec(c2i, 0n, al_len(c2i), smC, xaAirOptLFdAppendList(tail(sp), smC, xaAirOptLFdAppendVec(c1i, 0n, al_len(c1i), null, null)))));
            const j2name = xaAirBlkName(bj2);
            const nh1args = xaAppendFast(tail(j1a), xaAirOptLFdSubstOps(tail(j2a), smH, null));
            const nc1args = xaAppendFast(tail(j1b), xaAirOptLFdSubstOps(tail(j2b), smC, null));
            const nh1 = xaAirMkBlk(
              xaAirBlkId(bh1),
              xaAirBlkName(bh1),
              null,
              nh1i,
              xaAirMkTerm("jump", [[sym("blk-ref"), j2name, nh1args]], xaAirTermSrc(xaAirBlkTerm(bh1)), null),
              xaAirBlkAttrs(bh1)
            );
            const nc1 = xaAirMkBlk(
              xaAirBlkId(bc1),
              xaAirBlkName(bc1),
              null,
              nc1i,
              xaAirMkTerm("jump", [[sym("blk-ref"), j2name, nc1args]], xaAirTermSrc(xaAirBlkTerm(bc1)), null),
              xaAirBlkAttrs(bc1)
            );
            const nj2 = xaAirMkBlk(
              xaAirBlkId(bj2),
              j2name,
              xaAppendFast(j1p, j2p),
              xaAirBlkInsts(bj2),
              xaAirBlkTerm(bj2),
              xaAirBlkAttrs(bj2)
            );
            const bm1 = mapPut(mapPut(mapPut(blksM, h1, nh1), c1b, nc1), j2, nj2);
            const dm1 = mapPut(mapPut(mapPut(deadM, j1, true), h2, true), c2b, true);
            return xaAirOptLFdFuseFrom(p, c1, h1, c1b, blocks, blkidx, ic, um, eqM, bm1, dm1, true);
          }
        }
      }
    }
  }
}

/** Drives consecutive same-condition diamond fusion across all blocks `b..nb`. */
export function xaAirOptLFdLoop(blocks: unknown, b: unknown, nb: unknown, blkidx: unknown, ic: unknown, um: unknown, eqM: unknown, blksM: unknown, deadM: unknown, chg: unknown): unknown {
  if ((b >= nb)) {
    return cons(blksM, chg);
  } else if (deadM.has(b)) {
    return xaAirOptLFdLoop(blocks, al_wrap((b + 1n)), nb, blkidx, ic, um, eqM, blksM, deadM, chg);
  } else {
    const blk = xaAirOptLFdGetBlk(b, blocks, blksM);
    const br = xaAirOptLFdBr(blk, b, blkidx);
    if ((br === null)) {
      return xaAirOptLFdLoop(blocks, al_wrap((b + 1n)), nb, blkidx, ic, um, eqM, blksM, deadM, chg);
    } else {
      const h1 = nth(1n, br);
      const c1b = nth(2n, br);
      const bh1 = xaAirOptLFdGetBlk(h1, blocks, blksM);
      const bc1 = xaAirOptLFdGetBlk(c1b, blocks, blksM);
      if ((deadM.has(h1) ||
        deadM.has(c1b) ||
        (!(al_equal(ic.get(h1), 1n))) ||
        (!(al_equal(ic.get(c1b), 1n))) ||
        pairp(xaAirBlkParams(bh1)) ||
        pairp(xaAirBlkParams(bc1)) ||
        (!al_truthy(xaAirOptLFdPlainBlkP(bh1))) ||
        (!al_truthy(xaAirOptLFdPlainBlkP(bc1))))) {
        return xaAirOptLFdLoop(blocks, al_wrap((b + 1n)), nb, blkidx, ic, um, eqM, blksM, deadM, chg);
      } else {
        const fr = xaAirOptLFdFuseFrom(b, nth(0n, br), h1, c1b, blocks, blkidx, ic, um, eqM, blksM, deadM, null);
        return xaAirOptLFdLoop(blocks, al_wrap((b + 1n)), nb, blkidx, ic, um, eqM, nth(0n, fr), nth(1n, fr), (al_truthy(chg) ? chg : nth(2n, fr)));
      }
    }
  }
}

/** Rebuilds the block vector applying fused diamond updates from `blks-m`. */
export function xaAirOptLFdRebuild(blocks: unknown, b: unknown, nb: unknown, blksM: unknown, acc: unknown): unknown {
  if ((b >= nb)) {
    return xaAirListToVec(reverse(acc));
  } else {
    const u = blksM.get(b);
    return xaAirOptLFdRebuild(blocks, al_wrap((b + 1n)), nb, blksM, cons(((u === null) ? al_vec_ref(blocks, b) : u), acc));
  }
}

/**
 * Fuses consecutive same-condition AIR-L diamonds (such as repeated `vec-ref` mutable-vs-immutable kind checks)
 * into a single branch with straight-line hot loads and a unified cold fallback; zero-map fast exit when absent.
 */
export function xaAirOptLFuseDiamondsCore(blocks: unknown, blkidx: unknown, hasHnd: unknown, hasHcase: unknown): unknown {
  const nb = al_len(blocks);
  if ((al_truthy(hasHnd) ||
    al_truthy(hasHcase) ||
    (nb < 7n) ||
    (!(al_truthy(xaAirOptLFdHasCandP(blocks, 0n, nb, blkidx)))))) {
    return cons(blocks, null);
  } else {
    const an = xaAirOptLFdAnalyze1(blocks, 0n, nb, blkidx, new Map(), new Map());
    const ic = head(an);
    const eqM = tail(an);
    const wr = xaAirOptLFdCollectWant(blocks, 0n, nb, blkidx, ic, eqM, new Map(), null);
    const want = head(wr);
    if ((tail(wr) === null)) {
      return cons(blocks, null);
    } else {
      const um = ((al_len(want) === 0n) ? new Map() : xaAirOptLFdCountWant(blocks, 0n, nb, want, new Map()));
      const lr = xaAirOptLFdLoop(blocks, 0n, nb, blkidx, ic, um, eqM, new Map(), new Map(), null);
      if ((tail(lr) === null)) {
        return cons(blocks, null);
      } else {
        return cons(xaAirOptLFdRebuild(blocks, 0n, nb, head(lr), null), true);
      }
    }
  }
}

/**
 * Kind-Contradicted Guard Folding
 * Defining instruction of SSA value `vname` from its valtbl block/index, or nil for params and unknown names.
 */
export function xaAirOptLKgfDef(vname: unknown, valtbl: unknown, blocks: unknown): unknown {
  const ve = xaAirVValEntry(vname, valtbl);
  if ((ve === null)) {
    return null;
  } else {
    const db = nth(3n, ve);
    const di = nth(4n, ve);
    if ((numberp(db) && numberp(di) && (db >= 0n) && (di >= 0n) && (db < al_len(blocks)))) {
      const insts = xaAirBlkInsts(al_vec_ref(blocks, db));
      if ((di < xaAirVNinsts(insts))) {
        return xaAirVInstAt(insts, di);
      } else {
        return null;
      }
    } else {
      return null;
    }
  }
}

/** Mnemonic string of an instruction whose op may be a string or a symbol ("" for nil). */
export function xaAirOptLKgfOp(ins: unknown): unknown {
  if ((ins === null)) {
    return "";
  } else {
    const op = xaAirInstOp(ins);
    if (stringp(op)) {
      return op;
    } else {
      return al_str(op);
    }
  }
}

/** `(var-name . imm)` for a two-operand list holding one SSA var and one `imm-i` in either order, else nil. */
export function xaAirOptLKgfVarImm(args: unknown): unknown {
  if ((pairp(args) && pairp(tail(args)) && (tail(tail(args)) === null))) {
    const a = head(args);
    const b = nth(1n, args);
    if ((al_eq(xaAirVOpTag(a), sym("var")) && al_eq(xaAirVOpTag(b), sym("imm-i")))) {
      return cons(xaAirVOpArg1(a), xaAirVOpArg1(b));
    } else if ((al_eq(xaAirVOpTag(b), sym("var")) && al_eq(xaAirVOpTag(a), sym("imm-i")))) {
      return cons(xaAirVOpArg1(b), xaAirVOpArg1(a));
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Base SSA name of a raw tag-5 header read `(l.load (type i64) x (i -5))`, or nil for any other load. */
export function xaAirOptLKgfHdrBase(args: unknown): unknown {
  if ((pairp(args) &&
    pairp(tail(args)) &&
    pairp(tail(tail(args))) &&
    (tail(tail(tail(args))) === null) &&
    al_eq(xaAirVOpTag(head(args)), sym("imm-type")) &&
    al_equal(al_str(xaAirVOpArg1(head(args))), "i64") &&
    al_eq(xaAirVOpTag(nth(1n, args)), sym("var")) &&
    al_eq(xaAirVOpTag(nth(2n, args)), sym("imm-i")) &&
    al_equal(xaAirVOpArg1(nth(2n, args)), -5n))) {
    return xaAirVOpArg1(nth(1n, args));
  } else {
    return null;
  }
}

/** True when integer `x` is one of the subtag codes in `xs`. */
export function xaAirOptLKgfMemq(x: unknown, xs: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else if (al_equal(x, head(xs))) {
    return true;
  } else {
    return xaAirOptLKgfMemq(x, tail(xs));
  }
}

/**
 * True when every value admitted by kind spec `spec` (xa-air-h2l-kind-spec, the representation test `h.is`/`h.check`
 * lower to) fails a guard comparing the masked low tag (`mask` 7) or header subtag (`mask` 248) with `want`. A family
 * kind admits each of its members: "vec" and "struct" cover subtags 104, 120 and 152 (raw structs pass `vec` checks
 * and keep their raw subtag through `vec-set`), so a raw-struct predicate on a `vec` value never folds.
 */
export function xaAirOptLKgfContraP(spec: unknown, mask: unknown, want: unknown): unknown {
  if ((!pairp(spec))) {
    return null;
  } else if (al_equal(mask, 7n)) {
    if (al_eq(head(spec), sym("tag"))) {
      return al_bool((!(al_equal(tail(spec), want))));
    } else if (al_eq(head(spec), sym("subtags"))) {
      return al_bool((!(al_equal(want, 5n))));
    } else if (al_eq(head(spec), sym("word"))) {
      return al_bool((!(al_equal((tail(spec) & 7n), want))));
    } else {
      return null;
    }
  } else {
    return (
      al_eq(head(spec), sym("subtags")) &&
      al_bool((!(al_truthy(xaAirOptLKgfMemq(want, tail(spec))))))
    );
  }
}

/**
 * Static value of branch condition `cname` when it is an H-to-L fast-path guard that the tested value's `kind`
 * fact (the verifier's h.refine chain lookup) contradicts: `(l.eq (l.and (l.val.bits x) 7) tag)` or
 * `(l.eq (l.and (l.load i64 x -5) 248) subtag)` gives 'false (`l.ne` gives 'true); nil otherwise.
 */
export function xaAirOptLKgfCond(cname: unknown, valtbl: unknown, blocks: unknown): unknown {
  const ci = xaAirOptLKgfDef(cname, valtbl, blocks);
  const cop = xaAirOptLKgfOp(ci);
  const isEq = al_equal(cop, "l.eq");
  if ((!(al_truthy(isEq) || al_equal(cop, "l.ne")))) {
    return null;
  } else {
    const vk = xaAirOptLKgfVarImm(xaAirInstArgs(ci));
    if ((vk === null)) {
      return null;
    } else {
      const mi = xaAirOptLKgfDef(head(vk), valtbl, blocks);
      const mk = (al_equal(xaAirOptLKgfOp(mi), "l.and") ? xaAirOptLKgfVarImm(xaAirInstArgs(mi)) : null);
      const mask = ((mk === null) ? null : tail(mk));
      const si = (
        (al_equal(mask, 7n) || al_equal(mask, 248n))
          ? xaAirOptLKgfDef(head(mk), valtbl, blocks)
          : null
      );
      const sop = xaAirOptLKgfOp(si);
      const sargs = ((si === null) ? null : xaAirInstArgs(si));
      const x = ((al_equal(mask, 7n) &&
        al_equal(sop, "l.val.bits") &&
        pairp(sargs) &&
        (tail(sargs) === null) &&
        al_eq(xaAirVOpTag(head(sargs)), sym("var"))) ? xaAirVOpArg1(head(sargs)) : ((al_equal(mask, 248n) && al_equal(sop, "l.load")) ? xaAirOptLKgfHdrBase(sargs) : null));
      const kf = ((x === null) ? null : xaAirVChainGetFactLoop(x, "kind", valtbl, blocks, new Map(), 0n));
      const spec = (((kf === null) || (!stringp(tail(kf)))) ? null : xaAirH2lKindSpec(tail(kf)));
      const contra = xaAirOptLKgfContraP(spec, mask, tail(vk));
      if ((!al_truthy(contra))) {
        return null;
      } else if (al_truthy(isEq)) {
        return sym("false");
      } else {
        return sym("true");
      }
    }
  }
}

/** Collects `(block-index . folded-term)` for every `br` on a kind-contradicted guard (nil when none folds). */
export function xaAirOptLKgfScan(blocks: unknown, b: unknown, nb: unknown, valtbl: unknown, acc: unknown): unknown {
  if ((b >= nb)) {
    return acc;
  } else {
    const term = xaAirBlkTerm(al_vec_ref(blocks, b));
    const args = (((!(term === null)) && al_equal(al_str(xaAirTermOp(term)), "br")) ? xaAirTermArgs(term) : null);
    const cOp = (pairp(args) ? head(args) : null);
    const cv = (
      al_eq(xaAirVOpTag(cOp), sym("var"))
        ? xaAirOptLKgfCond(xaAirVOpArg1(cOp), valtbl, blocks)
        : null
    );
    return xaAirOptLKgfScan(blocks, al_wrap((b + 1n)), nb, valtbl, (
      (cv === null)
        ? acc
        : cons(cons(b, xaAirOptCfoldTerm(term, mapPut(new Map(), xaAirVOpArg1(cOp), cv))), acc)
    ));
  }
}

/** Copies the block vector, replacing the terminator of each block listed in `fm` (a block-index -> term map). */
export function xaAirOptLKgfRebuild(blocks: unknown, b: unknown, nb: unknown, fm: unknown, acc: unknown): unknown {
  if ((b >= nb)) {
    return xaAirListToVec(reverse(acc));
  } else {
    const blk = al_vec_ref(blocks, b);
    const nt = fm.get(b);
    return xaAirOptLKgfRebuild(blocks, al_wrap((b + 1n)), nb, fm, cons(
      (
        (nt === null)
          ? blk
          : xaAirMkBlk(
            xaAirBlkId(blk),
            xaAirBlkName(blk),
            xaAirBlkParams(blk),
            xaAirBlkInsts(blk),
            nt,
            xaAirBlkAttrs(blk)
          )
      ),
      acc
    ));
  }
}

/** Converts a `(block-index . term)` list into a block-index -> term map. */
export function xaAirOptLKgfPairsMap(fl: unknown, m: unknown): unknown {
  if ((fl === null)) {
    return m;
  } else {
    return xaAirOptLKgfPairsMap(tail(fl), mapPut(m, head(head(fl)), tail(head(fl))));
  }
}

/**
 * Folds fast-path guards whose tested tag or header subtag contradicts the operand's kind fact into jumps to the
 * generic path, so statically dead inline fast paths (fixed-offset loads past the known kind's bounds, e.g. `at`
 * on a map or a symbol-key `get` with an f64 key) are pruned before the AIR verifier sees them. Only contradicted
 * guards fold, never a passing one, so every surviving path keeps its dynamic checks. A folding function is cleaned
 * (xa-air-opt-l-cfg-dce) at once, so a guard block left with only its dead test empties into a pass-through the main
 * pipeline threads away; a surviving empty block would reach the backend as an orphan label after its branch
 * threading, which the ACR post-RA CFG check must treat as a possible landing-pad root.
 */
export function xaAirOptLKindGuardFold(fn: unknown): unknown {
  const blocks = xaAirFnBlocks(fn);
  const nb = al_len(blocks);
  if ((nb <= 1n)) {
    return fn;
  } else {
    const fl = xaAirOptLKgfScan(blocks, 0n, nb, xaAirFnValtbl(fn), null);
    if ((fl === null)) {
      return fn;
    } else {
      return xaAirOptLCfgDce(xaAirOptRebuildFn(fn, xaAirOptLKgfRebuild(blocks, 0n, nb, xaAirOptLKgfPairsMap(fl, new Map()), null)));
    }
  }
}

/**
 * Public AIR-L Entry Points
 * Main AIR-L pipeline: kind-contradicted guard folding, strength reduction, jump threading, CFG/param simplification,
 * availability GVN, consecutive same-condition diamond fusion, post-GVN CFG merge when edges changed, pruning, DCE,
 * and alloc coalescing.
 */
export function xaAirOptLFn(fn0: unknown): unknown {
  const fn = xaAirOptLKindGuardFold(fn0);
  const blocks0 = xaAirFnBlocks(fn);
  const valtbl0 = xaAirFnValtbl(fn);
  const blkidx0 = xaAirFnBlkidx(fn);
  const nb = al_len(blocks0);
  const hasHnd = ((nb <= 1n) ? null : xaAirOptHasHandlerP(blocks0, 0n, nb));
  const sr = xaAirOptLSrWithRpoOpt(blocks0, valtbl0, blkidx0, hasHnd);
  const srBlks = nth(0n, sr);
  const srChg = nth(1n, sr);
  const srRr = nth(2n, sr);
  const hasHcase = nth(3n, sr);
  const tr = ((nb <= 1n) ? cons(srBlks, null) : xaAirOptLJumpThreadCoreOpt(srBlks, hasHcase));
  const rr0 = ((al_truthy(tail(tr)) || al_truthy(hasHcase)) ? null : srRr);
  const sc = (
    (nb <= 1n)
      ? [head(tr), blkidx0, null, ((nb === 1n) ? cons([0n], mapPut(new Map(), 0n, 0n)) : null)]
      : xaAirOptLSimpCfgCore(head(tr), blocks0, blkidx0, valtbl0, rr0, (al_truthy(hasHnd) ? hasHnd : hasHcase), hasHcase)
  );
  const scBlks = nth(0n, sc);
  const scBlkidx = nth(1n, sc);
  const scChg = nth(2n, sc);
  const scRr = nth(3n, sc);
  const gv = xaAirOptGvnJt(scBlks, scBlkidx, scRr, null, valtbl0, hasHnd, hasHcase);
  const tr1 = (al_truthy(nth(2n, gv)) ? xaAirOptLJumpThreadCoreOpt(head(gv), hasHcase) : cons(head(gv), null));
  const fd = xaAirOptLFuseDiamondsCore(head(tr1), scBlkidx, hasHnd, hasHcase);
  const pr = xaAirOptPruneUnreachableWithRpo(head(fd), scBlkidx, ((al_truthy(tail(tr1)) || al_truthy(tail(fd))) ? null : nth(3n, gv)));
  const dr = xaAirOptDceAfterPrune(pr, (al_truthy(hasHnd) ? hasHnd : hasHcase));
  const cr = xaAirOptLCoalesceBlks(head(dr), 0n, al_len(head(dr)), null, null);
  if ((al_truthy(srChg) ||
    al_truthy(tail(tr)) ||
    al_truthy(scChg) ||
    al_truthy(nth(1n, gv)) ||
    al_truthy(tail(tr1)) ||
    al_truthy(tail(fd)) ||
    al_truthy(nth(2n, pr)) ||
    al_truthy(tail(dr)))) {
    return xaAirOptRebuildFnBi(fn, head(cr), nth(1n, pr));
  } else if (al_truthy(tail(cr))) {
    return xaAirMkFn(
      xaAirFnName(fn),
      xaAirFnParams(fn),
      xaAirFnRets(fn),
      xaAirFnEffects(fn),
      xaAirFnCaps(fn),
      head(cr),
      valtbl0,
      xaAirFnValord(fn),
      blkidx0,
      xaAirFnAttrs(fn)
    );
  } else {
    return fn;
  }
}

/** Applies the per-function AIR-L optimization pipeline across a module's function list. */
export function xaAirOptLFnsLoop(fns: unknown, acc: unknown): unknown {
  if ((fns === null)) {
    return reverse(acc);
  } else {
    return xaAirOptLFnsLoop(tail(fns), cons(xaAirOptLFn(head(fns)), acc));
  }
}

/** Public AIR-L module optimizer entry point: optimizes all functions and recomputes effect fixpoints. */
export function xaAirOptLMod(lmod: unknown): unknown {
  if ((!(pairp(lmod) && al_eq(head(lmod), sym("air-mod"))))) {
    return xaAirErr("xa-air-opt-l-mod: expected air-mod record");
  } else {
    const fns1 = xaAirOptLFnsLoop(xaAirModFuncs(lmod), null);
    const privP = xaAirVHasAttrP(xaAirModAttrs(lmod), "privileged");
    const fns = xaAirLFixEffectsOpts(fns1, privP);
    return xaAirOk(xaAirMkMod(xaAirModName(lmod), xaAirModData(lmod), fns, xaAirModAttrs(lmod)));
  }
}

/** Self-test helper looking up an optimized function record by name in an AIR module. */
export function xaAirOptStFindFn(mod: unknown, fname: unknown): unknown {
  return xaAirOptStFindFnLoop(xaAirModFuncs(mod), fname);
}

/** Tail-recursive function-list search backing xa-air-opt-st-find-fn. */
export function xaAirOptStFindFnLoop(fns: unknown, fname: unknown): unknown {
  if ((fns === null)) {
    return null;
  } else if (al_equal(xaAirFnName(head(fns)), fname)) {
    return head(fns);
  } else {
    return xaAirOptStFindFnLoop(tail(fns), fname);
  }
}

/** Self-test helper counting instructions with a given opcode within a single block. */
export function xaAirOptStCountOpInsts(insts: unknown, i: unknown, n: unknown, opname: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return acc;
  } else {
    const ok = al_equal(al_str(xaAirInstOp(al_vec_ref(insts, i))), opname);
    return xaAirOptStCountOpInsts(insts, al_wrap((i + 1n)), n, opname, (al_truthy(ok) ? al_wrap((acc + 1n)) : acc));
  }
}

/** Self-test helper counting total occurrences of an opcode across an AIR function. */
export function xaAirOptStCountOp(fn: unknown, opname: unknown): unknown {
  return xaAirOptStCountOpBlks(xaAirFnBlocks(fn), 0n, al_len(xaAirFnBlocks(fn)), opname, 0n);
}

/** Tail-recursive block loop backing xa-air-opt-st-count-op. */
export function xaAirOptStCountOpBlks(blocks: unknown, b: unknown, nb: unknown, opname: unknown, acc: unknown): unknown {
  if ((b >= nb)) {
    return acc;
  } else {
    const insts = xaAirBlkInsts(al_vec_ref(blocks, b));
    return xaAirOptStCountOpBlks(blocks, al_wrap((b + 1n)), nb, opname, xaAirOptStCountOpInsts(insts, 0n, al_len(insts), opname, acc));
  }
}

/** Self-test helper returning the first instruction matching an opcode name in a block. */
export function xaAirOptStFindInstOpLoop(insts: unknown, i: unknown, n: unknown, opname: unknown): unknown {
  if ((i >= n)) {
    return null;
  } else {
    const ins = al_vec_ref(insts, i);
    if (al_equal(al_str(xaAirInstOp(ins)), opname)) {
      return ins;
    } else {
      return xaAirOptStFindInstOpLoop(insts, al_wrap((i + 1n)), n, opname);
    }
  }
}

/** Self-test helper returning the first instruction matching an opcode across a function. */
export function xaAirOptStFindInst(fn: unknown, opname: unknown): unknown {
  return xaAirOptStFindInstBlks(xaAirFnBlocks(fn), 0n, al_len(xaAirFnBlocks(fn)), opname);
}

/** Tail-recursive block loop backing xa-air-opt-st-find-inst. */
export function xaAirOptStFindInstBlks(blocks: unknown, b: unknown, nb: unknown, opname: unknown): unknown {
  if ((b >= nb)) {
    return null;
  } else {
    const insts = xaAirBlkInsts(al_vec_ref(blocks, b));
    const r = xaAirOptStFindInstOpLoop(insts, 0n, al_len(insts), opname);
    if ((!(r === null))) {
      return r;
    } else {
      return xaAirOptStFindInstBlks(blocks, al_wrap((b + 1n)), nb, opname);
    }
  }
}

/** Self-test helper counting instructions in a block matching an opcode and (key . val) attribute. */
export function xaAirOptStCountAttrInsts(insts: unknown, i: unknown, n: unknown, opname: unknown, key: unknown, val: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return acc;
  } else {
    const ins = al_vec_ref(insts, i);
    const ah = xaAirVGetAttr(xaAirInstAttrs(ins), key);
    const ok = (
      al_equal(al_str(xaAirInstOp(ins)), opname) &&
      (al_bool((!(ah === null))) && al_equal(tail(ah), val))
    );
    return xaAirOptStCountAttrInsts(insts, al_wrap((i + 1n)), n, opname, key, val, (al_truthy(ok) ? al_wrap((acc + 1n)) : acc));
  }
}

/** Self-test helper counting instructions in a function matching an opcode and attribute value (e.g., tag0, alloc-batch-*). */
export function xaAirOptStCountAttr(fn: unknown, opname: unknown, key: unknown, val: unknown): unknown {
  return xaAirOptStCountAttrBlks(xaAirFnBlocks(fn), 0n, al_len(xaAirFnBlocks(fn)), opname, key, val, 0n);
}

/** Tail-recursive block loop backing xa-air-opt-st-count-attr. */
export function xaAirOptStCountAttrBlks(blocks: unknown, b: unknown, nb: unknown, opname: unknown, key: unknown, val: unknown, acc: unknown): unknown {
  if ((b >= nb)) {
    return acc;
  } else {
    const insts = xaAirBlkInsts(al_vec_ref(blocks, b));
    return xaAirOptStCountAttrBlks(blocks, al_wrap((b + 1n)), nb, opname, key, val, xaAirOptStCountAttrInsts(insts, 0n, al_len(insts), opname, key, val, acc));
  }
}

/** Self-test predicate checking whether a function contains an (h.const (i val)) matching a target integer. */
export function xaAirOptStHasConstIP(fn: unknown, val: unknown): unknown {
  return xaAirOptStHasConstBlks(xaAirFnBlocks(fn), 0n, al_len(xaAirFnBlocks(fn)), val);
}

/** Tail-recursive block loop backing xa-air-opt-st-has-const-i-p. */
export function xaAirOptStHasConstBlks(blocks: unknown, b: unknown, nb: unknown, val: unknown): unknown {
  if ((b >= nb)) {
    return null;
  } else {
    const insts = xaAirBlkInsts(al_vec_ref(blocks, b));
    if (al_truthy(xaAirOptStHasConstInsts(insts, 0n, al_len(insts), val))) {
      return true;
    } else {
      return xaAirOptStHasConstBlks(blocks, al_wrap((b + 1n)), nb, val);
    }
  }
}

/** Tail-recursive instruction scan checking for (h.const (i val)) inside a single block. */
export function xaAirOptStHasConstInsts(insts: unknown, i: unknown, n: unknown, val: unknown): unknown {
  if ((i >= n)) {
    return null;
  } else {
    const ins = al_vec_ref(insts, i);
    if ((al_equal(al_str(xaAirInstOp(ins)), "h.const") &&
      pairp(xaAirInstArgs(ins)) &&
      al_eq(xaAirVOpTag(head(xaAirInstArgs(ins))), sym("imm-i")) &&
      (xaAirVOpArg1(head(xaAirInstArgs(ins))) === val))) {
      return true;
    } else {
      return xaAirOptStHasConstInsts(insts, al_wrap((i + 1n)), n, val);
    }
  }
}

/** Self-test predicate verifying that every h.eq instruction in a block folded to (h.eq nil nil). */
export function xaAirOptStAllHeqTrueP(insts: unknown, i: unknown, n: unknown): unknown {
  if ((i >= n)) {
    return true;
  } else {
    const ins = al_vec_ref(insts, i);
    if (al_equal(al_str(xaAirInstOp(ins)), "h.eq")) {
      if (al_equal(xaAirInstArgs(ins), [[sym("imm-nil")], [sym("imm-nil")]])) {
        return xaAirOptStAllHeqTrueP(insts, al_wrap((i + 1n)), n);
      } else {
        return null;
      }
    } else {
      return xaAirOptStAllHeqTrueP(insts, al_wrap((i + 1n)), n);
    }
  }
}

/** Self-test helper returning the target block name of a named block's `jump` terminator, or nil. */
export function xaAirOptStJumpTarget(fn: unknown, bname: unknown): unknown {
  const b = xaAirFnBlkidx(fn).get(bname);
  if ((b === null)) {
    return null;
  } else {
    const term = xaAirBlkTerm(al_vec_ref(xaAirFnBlocks(fn), b));
    if (((!(term === null)) &&
      al_equal(al_str(xaAirTermOp(term)), "jump") &&
      al_eq(xaAirVOpTag(head(xaAirTermArgs(term))), sym("blk-ref")))) {
      return xaAirVOpArg1(head(xaAirTermArgs(term)));
    } else {
      return null;
    }
  }
}

/**
 * Self-test: tagged constants beyond +-2^57 only prove tag 0, raw words beyond the fixnum range give nothing, and
 * tag extraction and masking stay BigInt-safe.
 */
export function xaAirOptStJtBigintP(): unknown {
  return (
    al_equal(xaAirOptJtImmInfo([sym("imm-i"), 144115188075855872n], null), cons(true, 0n)) &&
    (
      al_equal(xaAirOptJtImmInfo([sym("imm-i"), -144115188075855872n], null), cons(sym("b"), -1152921504606846976n)) &&
      (
        al_bool((xaAirOptJtImmInfo([sym("imm-i"), 1152921504606846976n], true) === null)) &&
        (
          al_bool((xaAirOptJtLow3(-9223372036854775807n) === 1n)) &&
          (
            al_equal(xaAirOptJtAndInfo(cons(sym("b"), 9223372036854775807n), cons(sym("b"), 7n)), cons(sym("b"), 7n)) &&
            al_bool((xaAirOptJtAndInfo(cons(sym("b"), 9223372036854775807n), cons(sym("b"), 12n)) === null))
          )
        )
      )
    )
  );
}

/** Self-test: `l.fix.word` clears the low three bits of an exact word and proves tag 0 otherwise. */
export function xaAirOptStJtFixWordP(): unknown {
  const cst = cons(new Map(), new Map());
  return (
    al_equal(xaAirOptJtEvalOp("l.fix.word", [[sym("imm-i"), 7n]], null, cst, "val", null), cons(sym("b"), 0n)) &&
    (
      al_equal(xaAirOptJtEvalOp("l.fix.word", [[sym("imm-i"), 13n]], null, cst, "val", null), cons(sym("b"), 8n)) &&
      al_equal(xaAirOptJtEvalOp("l.fix.word", [[sym("var"), "w"]], [cons("w", cons(true, 5n))], cst, "val", "i64"), cons(true, 0n))
    )
  );
}

/** Self-test: raw arithmetic and ordered comparisons fold only at i64, never at a narrower wrapping width. */
export function xaAirOptStJtNarrowP(): unknown {
  const cst = cons(new Map(), new Map());
  const big = [[sym("imm-i"), 2147483647n], [sym("imm-i"), 1n]];
  const cmp = [[sym("imm-i"), 2147483648n], [sym("imm-i"), 0n]];
  return (
    al_bool((xaAirOptJtEvalOp("l.add", big, null, cst, "i32", "i32") === null)) &&
    (
      al_equal(xaAirOptJtEvalOp("l.add", big, null, cst, "i64", "i64"), cons(sym("b"), 2147483648n)) &&
      (
        al_bool((xaAirOptJtEvalOp("l.lt", cmp, null, cst, "b1", "i32") === null)) &&
        (
          al_equal(xaAirOptJtEvalOp("l.lt", cmp, null, cst, "b1", "i64"), cons(sym("b"), 0n)) &&
          al_bool((xaAirOptJtEvalOp("l.eq", cmp, null, cst, "b1", "i8") === null))
        )
      )
    )
  );
}

/**
 * Builds the test-chain blocks of the wide-join self-test: block t<i> compares x with i and on a match jumps to the
 * join with y, else falls through to t<i+1>; the last block passes nil, the only edge the join's null test decides.
 */
export function xaAirOptStWideBlks(i: bigint, n: bigint, acc: unknown): unknown {
  if ((i > n)) {
    return acc;
  } else {
    const si = al_str(i);
    const line = (
      (i === n)
        ? ("    (block t" + si + " ()\n      (= (nv val) (h.const nil))\n      (jump (j nv)))\n")
        : ("    (block t" + si + " ()\n      (= (k" + si + " val) (h.const (i " + si + ")))\n      (= (c" + si + " b1) (h.eq x k" + si + "))\n      (br c" + si + " (j y) t" + al_str(al_wrap((i + 1n))) + "))\n")
    );
    return xaAirOptStWideBlks(al_wrap((i + 1n)), n, (acc + line));
  }
}

/**
 * Self-test helper running the jump-threading dominance check for bypassing join `bn` toward `sn` (other successor
 * `on`, names used in block `un`) over a parsed function's own CFG; returns (ok . fuel-left).
 */
export function xaAirOptStJtDom(fn: unknown, bn: unknown, on: unknown, sn: unknown, un: unknown, fuel: bigint): unknown {
  const blocks = xaAirFnBlocks(fn);
  const blkidx = xaAirFnBlkidx(fn);
  const rr = xaAirOptBlksRpoOpt(blocks, blkidx, null);
  const pm = xaAirOptGvnPredsOpt(head(rr), blocks, blkidx, new Map(), true);
  const idom = xaAirOptJtIdom(head(rr), pm, tail(rr), new Map(), 6n);
  return cons(
    (
      (!(idom === null))
        ? xaAirOptJtDomOkP(blkidx.get(bn), blkidx.get(on), blkidx.get(sn), [blkidx.get(un)], cons(idom, pm))
        : null
    ),
    fuel
  );
}

/**
 * Self-test: a join fed by a 600-deep test chain threads its decided nil edge (the unused entry test only makes the
 * function big enough for GVN), and the dominance check behind that bypass walks only the other successor's own region
 * (no fuel spent) instead of the whole dominator chain.
 */
export function xaAirOptStJtWideJoinP(): unknown {
  const n = 600n;
  const src = ("(air-module jt_wide\n  (func w ((x val) (y val)) -> (val)\n    (attrs (effects trap))\n" + "    (block entry ((x val) (y val))\n      (= (q b1) (h.is (kind fix) x))\n      (jump t0))\n" + xaAirOptStWideBlks(0n, n, "") + "    (block j ((v val))\n      (= (z b1) (h.null? v))\n      (br z none some))\n" + "    (block none ()\n      (= (e val) (h.const (i 0)))\n      (ret e))\n" + "    (block some () (ret v))))\n");
  const pr = xaAirParseStr(src);
  const fn0 = (al_truthy(xaAirErrP(pr)) ? null : xaAirOptStFindFn(tail(pr), "w"));
  const dr = ((fn0 === null) ? null : xaAirOptStJtDom(fn0, "j", "some", "none", "some", 100n));
  const or1 = (al_truthy(xaAirErrP(pr)) ? pr : xaAirOptHMod(tail(pr)));
  const fn = (al_truthy(xaAirErrP(or1)) ? null : xaAirOptStFindFn(tail(or1), "w"));
  return (
    pairp(dr) &&
    (
      al_eq(head(dr), true) &&
      (
        al_bool((tail(dr) === 100n)) &&
        (al_bool((!(fn === null))) && al_equal(xaAirOptStJumpTarget(fn, ("t" + al_str(n))), "none"))
      )
    )
  );
}

/**
 * Self-test: a decided edge is not threaded past a join whose parameter is used where the other successor's path
 * merges with the taken one, and a use behind a diamond inside the other successor's region still threads.
 */
export function xaAirOptStJtMergeUseP(): unknown {
  const src = ("(air-module jt_merge\n" + "  (func m ((x val) (y val)) -> (val)\n" + "    (attrs (effects read trap))\n" + "    (block entry ((x val) (y val))\n" + "      (= (c0 b1) (h.is (kind pair) x))\n" + "      (br c0 isp notp))\n" + "    (block isp ()\n      (= (hd val) (h.car x))\n      (jump (join hd)))\n" + "    (block notp ()\n      (= (nv val) (h.const nil))\n      (jump (join nv)))\n" + "    (block join ((v val))\n      (= (z b1) (h.null? v))\n      (br z empty full))\n" + "    (block empty () (= (e0 val) (h.const (i 1))) (jump (tail e0)))\n" + "    (block full () (= (e1 val) (h.const (i 2))) (jump (tail e1)))\n" + "    (block tail ((k val)) (ret v)))\n" + "  (func d ((x val) (y val)) -> (val)\n" + "    (attrs (effects read trap))\n" + "    (block entry ((x val) (y val))\n" + "      (= (c0 b1) (h.is (kind pair) x))\n" + "      (br c0 isp notp))\n" + "    (block isp ()\n      (= (hd val) (h.car x))\n      (jump (join hd)))\n" + "    (block notp ()\n      (= (nv val) (h.const nil))\n      (jump (join nv)))\n" + "    (block join ((v val))\n      (= (z b1) (h.null? v))\n      (br z empty full))\n" + "    (block empty ()\n      (= (e val) (h.const (i 0)))\n      (ret e))\n" + "    (block full ()\n      (= (c1 b1) (h.is (kind fix) y))\n      (br c1 fa fb))\n" + "    (block fa () (= (a0 val) (h.const (i 1))) (jump (fj a0)))\n" + "    (block fb () (= (b0 val) (h.const (i 2))) (jump (fj b0)))\n" + "    (block fj ((k val)) (ret v))))\n");
  const pr = xaAirParseStr(src);
  const m0 = (al_truthy(xaAirErrP(pr)) ? null : xaAirOptStFindFn(tail(pr), "m"));
  const d0 = (al_truthy(xaAirErrP(pr)) ? null : xaAirOptStFindFn(tail(pr), "d"));
  const mr = ((m0 === null) ? null : xaAirOptStJtDom(m0, "join", "full", "empty", "tail", 100n));
  const dr = ((d0 === null) ? null : xaAirOptStJtDom(d0, "join", "full", "empty", "fj", 100n));
  const or1 = (al_truthy(xaAirErrP(pr)) ? pr : xaAirOptHMod(tail(pr)));
  const vr = (al_truthy(xaAirErrP(or1)) ? [null, null] : xaAirVerifyMod(tail(or1)));
  const m1 = (al_truthy(xaAirErrP(or1)) ? null : xaAirOptStFindFn(tail(or1), "m"));
  const d1 = (al_truthy(xaAirErrP(or1)) ? null : xaAirOptStFindFn(tail(or1), "d"));
  return (
    pairp(mr) &&
    (
      al_bool((head(mr) === null)) &&
      (
        pairp(dr) &&
        (
          al_eq(head(dr), true) &&
          (
            al_bool((!(head(vr) === null))) &&
            (
              al_bool((!(m1 === null))) &&
              (
                al_bool((!(d1 === null))) &&
                (
                  al_equal(xaAirOptStJumpTarget(m1, "notp"), "join") &&
                  al_equal(xaAirOptStJumpTarget(d1, "notp"), "empty")
                )
              )
            )
          )
        )
      )
    )
  );
}

/**
 * Self-test: after jump threading leaves a join with one predecessor, the second fact round folds the type tests on
 * its parameter, so AIR-L carries no header load on the now statically known pair for the verifier to reject.
 */
export function xaAirOptStRefoldE2eP(): unknown {
  const h0 = xaAirLowerStr(
    "opt_refold",
    ("(def rf (x) (let ((v (if x nil (cons x x)))) (if (null v) 0 (list (i64-vecp v) (mapp v) (pairp v)))))" + " (rf 1)")
  );
  const h1 = (al_truthy(xaAirErrP(h0)) ? h0 : xaAirOptHMod(tail(h0)));
  const hv = (al_truthy(xaAirErrP(h1)) ? [null, null] : xaAirVerifyMod(tail(h1)));
  const l0 = (al_truthy(xaAirErrP(h1)) ? h1 : xaAirH2lMod(tail(h1)));
  const l1 = (al_truthy(xaAirErrP(l0)) ? l0 : xaAirOptLMod(tail(l0)));
  const lv = (al_truthy(xaAirErrP(l1)) ? [null, null] : xaAirVerifyMod(tail(l1)));
  const fn = (al_truthy(xaAirErrP(h1)) ? null : xaAirOptStFindFn(tail(h1), "rf"));
  return (
    al_bool((!(head(hv) === null))) &&
    (
      al_bool((!(head(lv) === null))) &&
      (al_bool((!(fn === null))) && al_bool((xaAirOptStCountOp(fn, "h.is") === 0n)))
    )
  );
}

/**
 * Self-test helper: lowers `src` to AIR-H, optimizes it, and reports whether AIR-H and the optimized AIR-L both
 * verify and function `fname` keeps no h.is type test.
 */
export function xaAirOptStSrcFoldsP(modName: unknown, src: unknown, fname: unknown): unknown {
  const h0 = xaAirLowerStr(modName, src);
  const h1 = (al_truthy(xaAirErrP(h0)) ? h0 : xaAirOptHMod(tail(h0)));
  const hv = (al_truthy(xaAirErrP(h1)) ? [null, null] : xaAirVerifyMod(tail(h1)));
  const l0 = (al_truthy(xaAirErrP(h1)) ? h1 : xaAirH2lMod(tail(h1)));
  const l1 = (al_truthy(xaAirErrP(l0)) ? l0 : xaAirOptLMod(tail(l0)));
  const lv = (al_truthy(xaAirErrP(l1)) ? [null, null] : xaAirVerifyMod(tail(l1)));
  const fn = (al_truthy(xaAirErrP(h1)) ? null : xaAirOptStFindFn(tail(h1), fname));
  return (
    al_bool((!(head(hv) === null))) &&
    (
      al_bool((!(head(lv) === null))) &&
      (al_bool((!(fn === null))) && al_bool((xaAirOptStCountOp(fn, "h.is") === 0n)))
    )
  );
}

/**
 * Builds stages `i`..`n` of a refold cascade: stage i joins y with (cons v<i-1> z) on (i64-vecp v<i-1>), so its join
 * keeps a single live predecessor only once the previous stage's test folds.
 */
export function xaAirOptStCascadeLets(i: bigint, n: bigint, acc: unknown): unknown {
  if ((i > n)) {
    return acc;
  } else {
    const pv = ("v" + al_str(al_wrap((i - 1n))));
    return xaAirOptStCascadeLets(al_wrap((i + 1n)), n, (acc + " (let ((v" + al_str(i) + " (if (i64-vecp " + pv + ") y (cons " + pv + " z))))"));
  }
}

/** Appends `k` copies of `s` to `acc` (the closing parentheses of a generated cascade). */
export function xaAirOptStRepeatStr(s: unknown, k: bigint, acc: unknown): unknown {
  if ((k <= 0n)) {
    return acc;
  } else {
    return xaAirOptStRepeatStr(s, al_wrap((k - 1n)), (acc + s));
  }
}

/** Source of an `n`-stage refold cascade function `casc` (threading the nil edge of v0 starts it). */
export function xaAirOptStCascadeSrc(n: bigint): unknown {
  const vn = ("v" + al_str(n));
  return ("(def casc (x y z) (let ((v0 (if x nil (cons x x)))) (if (null v0) 0" + xaAirOptStCascadeLets(1n, n, "") + " (if (i64-vecp " + vn + ") 1 (if (pairp " + vn + ") (car " + vn + ") 3))" + xaAirOptStRepeatStr(")", n, "") + "))) (casc nil 1 2)");
}

/**
 * Self-test (rev-2 R21 HIGH-1): joins left with one predecessor in a cascade (the second only once the first one's
 * type test folds and its dead arm goes) fold every type test, for the two-stage reproducer and a 24-stage chain, so
 * AIR-L verifies instead of rejecting a header load on a statically known pair.
 */
export function xaAirOptStRefoldCascadeP(): unknown {
  return (
    al_truthy(xaAirOptStSrcFoldsP("opt_refold2", ("(def worker (x y z) (let ((v1 (if x nil (cons x x)))) (if (null v1) 0" + " (let ((v2 (if (i64-vecp v1) y (cons v1 z)))) (if (i64-vecp v2) 1 (if (pairp v2) (car v2) 3))))))" + " (worker nil 1 2)"), "worker"))
      ? xaAirOptStSrcFoldsP("opt_refold24", xaAirOptStCascadeSrc(24n), "casc")
      : null
  );
}

/**
 * Self-test: one fact pass folds a type test that only a dead edge kept open. Entry's test on the pair `p` folds
 * false, so join `j` takes `v` only from `b` and folds its own test in the same pass, the two-block dead arm `a`/`a2`
 * included; `j`'s check on `z` is elided to `z` itself, not to b's check result (which does not dominate `j` while
 * `a2` still enters it), so the pass output verifies. In `g` the first test stays open and nothing folds.
 */
export function xaAirOptStFactsDeadEdgeP(): unknown {
  const src = ("(air-module dedge\n" + "  (func f ((x val) (y val) (z val)) -> (val)\n" + "    (attrs (effects read alloc move hp trap))\n" + "    (block entry ((x val) (y val) (z val))\n" + "      (= (p val) (h.cons x y))\n" + "      (= (c1 b1) (h.is (kind i64-vec) p))\n" + "      (br c1 a b))\n" + "    (block a () (jump a2))\n" + "    (block a2 () (jump (j y)))\n" + "    (block b ()\n" + "      (= (k val) (h.check (kind pair) z))\n" + "      (= (q val) (h.cons p k))\n" + "      (jump (j q)))\n" + "    (block j ((v val))\n" + "      (= (k2 val) (h.check (kind pair) z))\n" + "      (= (c2 b1) (h.is (kind i64-vec) v))\n" + "      (br c2 t2 f2))\n" + "    (block t2 () (ret k2))\n" + "    (block f2 () (ret v)))\n" + "  (func g ((x val) (y val) (z val)) -> (val)\n" + "    (attrs (effects read alloc move hp trap))\n" + "    (block entry ((x val) (y val) (z val))\n" + "      (= (c1 b1) (h.is (kind i64-vec) x))\n" + "      (br c1 a b))\n" + "    (block a () (jump (j y)))\n" + "    (block b ()\n" + "      (= (q val) (h.cons x z))\n" + "      (jump (j q)))\n" + "    (block j ((v val))\n" + "      (= (c2 b1) (h.is (kind i64-vec) v))\n" + "      (br c2 t2 f2))\n" + "    (block t2 () (ret y))\n" + "    (block f2 () (ret v))))\n");
  const pr = xaAirParseStr(src);
  const m0 = (al_truthy(xaAirErrP(pr)) ? null : tail(pr));
  const f0 = ((m0 === null) ? null : xaAirOptStFindFn(m0, "f"));
  const g0 = ((m0 === null) ? null : xaAirOptStFindFn(m0, "g"));
  const f1 = ((f0 === null) ? null : xaAirOptHFacts(f0));
  const g1 = ((g0 === null) ? null : xaAirOptHFacts(g0));
  const vr = (
    ((f1 === null) || (g1 === null))
      ? [null, null]
      : xaAirVerifyMod(xaAirMkMod(xaAirModName(m0), xaAirModData(m0), [f1, g1], xaAirModAttrs(m0)))
  );
  return (
    al_bool((!(head(vr) === null))) &&
    (
      al_bool((xaAirOptStCountOp(f1, "h.is") === 0n)) &&
      (
        al_bool((xaAirOptStCountOp(f1, "h.check") === 1n)) &&
        al_bool((xaAirOptStCountOp(g1, "h.is") === 2n))
      )
    )
  );
}

/**
 * Self-test: refold repeats its round while one folds a branch. The entry branch on `(h.eq k1 k2)` of two distinct
 * constants is left to cfold (the fact pass only folds `cp`), and only the round after that fold sees join `j` with
 * one predecessor and folds its test on the pair `p`; a single round left that h.is for the AIR-L verifier.
 */
export function xaAirOptStRefoldRepeatP(): unknown {
  const src = ("(air-module rrep\n" + "  (func g ((x val) (y val)) -> (val)\n" + "    (attrs (effects read alloc move hp trap))\n" + "    (block entry ((x val) (y val))\n" + "      (= (p val) (h.cons x y))\n" + "      (= (cp b1) (h.is (kind pair) p))\n" + "      (= (k1 val) (h.const (i 1)))\n" + "      (= (k2 val) (h.const (i 2)))\n" + "      (= (c b1) (h.eq k1 k2))\n" + "      (br c a b))\n" + "    (block a () (jump (j y)))\n" + "    (block b () (jump (j p)))\n" + "    (block j ((v val))\n" + "      (= (c2 b1) (h.is (kind i64-vec) v))\n" + "      (br c2 t2 f2))\n" + "    (block t2 () (ret y))\n" + "    (block f2 () (ret v))))\n");
  const pr = xaAirParseStr(src);
  const m0 = (al_truthy(xaAirErrP(pr)) ? null : tail(pr));
  const f0 = ((m0 === null) ? null : xaAirOptStFindFn(m0, "g"));
  const rf = ((f0 === null) ? null : xaAirOptHRefold(xaAirFnBlocks(f0), xaAirFnBlkidx(f0)));
  const f1 = (pairp(rf) ? xaAirOptRebuildFn(f0, head(rf)) : null);
  const vr = (
    (f1 === null)
      ? [null, null]
      : xaAirVerifyMod(xaAirMkMod(xaAirModName(m0), xaAirModData(m0), [f1], xaAirModAttrs(m0)))
  );
  return (
    pairp(rf) &&
    (
      al_eq(tail(rf), true) &&
      (
        al_bool((!(head(vr) === null))) &&
        (
          al_bool((xaAirOptStCountOp(f1, "h.is") === 0n)) &&
          al_bool((xaAirFnBlkidx(f1).get("a") === null))
        )
      )
    )
  );
}

/**
 * Self-test (rev-2 R21 CRIT-1): a decided edge is not threaded past a join whose other successor is the entry block,
 * here the target of a self-TCO jump from the join. The call enters it with no CFG edge, so it dominates the taken
 * successor and every use, and threading `notp` to `s` would leave u's use of `v` undominated.
 */
export function xaAirOptStJtEntryOtherP(): unknown {
  const src = ("(air-module ce1\n" + "  (func bad_entry ((x val) (y val)) -> (val)\n" + "    (attrs (effects read trap div))\n" + "    (block entry ((x val) (y val)) (= (c0 b1) (h.is (kind pair) x)) (br c0 isp notp))\n" + "    (block isp () (= (hd val) (h.car x)) (jump (join hd)))\n" + "    (block notp () (= (nv val) (h.const nil)) (jump (join nv)))\n" + "    (block join ((v val)) (= (k val) (h.car v)) (= (z b1) (h.null? v)) (br z s (entry v y)))\n" + "    (block s () (= (t0 val) (h.const (i 1))) (jump u))\n" + "    (block u () (ret k))))\n");
  const pr = xaAirParseStr(src);
  const v0 = (al_truthy(xaAirErrP(pr)) ? [null, null] : xaAirVerifyMod(tail(pr)));
  const f0 = (al_truthy(xaAirErrP(pr)) ? null : xaAirOptStFindFn(tail(pr), "bad_entry"));
  const dr = ((f0 === null) ? null : xaAirOptStJtDom(f0, "join", "entry", "s", "u", 100n));
  const or1 = (al_truthy(xaAirErrP(pr)) ? pr : xaAirOptHMod(tail(pr)));
  const v1 = (al_truthy(xaAirErrP(or1)) ? [null, null] : xaAirVerifyMod(tail(or1)));
  const f1 = (al_truthy(xaAirErrP(or1)) ? null : xaAirOptStFindFn(tail(or1), "bad_entry"));
  return (
    al_bool((!(head(v0) === null))) &&
    (
      pairp(dr) &&
      (
        al_bool((head(dr) === null)) &&
        (
          al_bool((!(head(v1) === null))) &&
          (al_bool((!(f1 === null))) && al_equal(xaAirOptStJumpTarget(f1, "notp"), "join"))
        )
      )
    )
  );
}

/** Converts a self-test boolean assertion into nil on pass or the check's name string on failure. */
export function xaAirOptStCheck(ok: unknown, name: unknown): unknown {
  if (al_truthy(ok)) {
    return null;
  } else {
    return name;
  }
}

/** Builds the body of an n-block trivial parameter chain to verify path-compressed subst resolution > 64 hops. */
export function xaAirOptStChainBlks(i: unknown, n: unknown, acc: unknown): unknown {
  if ((i > n)) {
    return acc;
  } else {
    const si = al_str(i);
    const sn = al_str(al_wrap((i + 1n)));
    const line = (
      (i === n)
        ? ("    (block b" + si + " ((p" + si + " i64)) (ret p" + si + ")))\n")
        : ("    (block b" + si + " ((p" + si + " i64)) (jump (b" + sn + " p" + si + ")))\n")
    );
    return xaAirOptStChainBlks(al_wrap((i + 1n)), n, (acc + line));
  }
}

/** Verifies that a 68-block trivial block-param chain collapses to 1 block and passes AIR verification. */
export function xaAirOptStLongChainP(): unknown {
  const src = ("(air-module chain68\n  (func f ((x i64)) -> (i64)\n" + "    (block entry ((x i64)) (jump (b1 x)))\n" + xaAirOptStChainBlks(1n, 68n, "") + ")\n");
  const pr = xaAirParseStr(src);
  const or1 = (al_truthy(xaAirErrP(pr)) ? pr : xaAirOptLMod(tail(pr)));
  const vr = (al_truthy(xaAirErrP(or1)) ? [null, null] : xaAirVerifyMod(tail(or1)));
  const fn = (al_truthy(xaAirErrP(or1)) ? null : xaAirOptStFindFn(tail(or1), "f"));
  return (
    al_bool((!(head(vr) === null))) &&
    (al_bool((!(fn === null))) && al_bool((al_len(xaAirFnBlocks(fn)) === 1n)))
  );
}

/** Exercises M4b static closure dispatch, scalar tail truncation, and dynamic-call fallbacks. */
export function xaAirOptStCallSpecializationP(): unknown {
  const r = xaAirLowerStr(
    "call-test",
    ("(def s (x) (+ 1 (funcall (lambda (a) (fx+ a 2)) x)))\n" + "(def tt (x) -> any (let ((f (lambda (a) (fx+ a 2)))) (funcall f x)))\n" + "(def gg (x) -> i64 (funcall (lambda (a) (fx+ a 2)) x))\n" + "(def cap (x) (funcall (lambda (a) (fx+ a x)) 1))\n" + "(def bad (x) (funcall (lambda (a) (fx+ a 2)) x x))\n" + "(def mv (x) (bind (a b c) (funcall (lambda (a) (values a 2)) x) (list a b c)))\n" + "(def keep (x) (let ((f (lambda (a) (fx+ a 2)))) (list (funcall f x) f)))\n")
  );
  const fs = (al_truthy(xaAirErrP(r)) ? null : xaAirModFuncs(tail(r)));
  const f1 = xaAirOptHKnownCloLocal(fs);
  const m = xaAirMkMod("call-test", null, f1, null);
  const s = xaAirOptStFindFn(m, "s");
  const tt = xaAirOptStFindFn(m, "tt");
  const gg = xaAirOptStFindFn(m, "gg");
  const cap = xaAirOptStFindFn(m, "cap");
  const bad = xaAirOptStFindFn(m, "bad");
  const mv = xaAirOptStFindFn(m, "mv");
  const keep = xaAirOptStFindFn(m, "keep");
  return (
    al_truthy(s)
      ? (
        al_truthy(tt)
          ? (
            al_truthy(gg)
              ? (
                al_truthy(cap)
                  ? (
                    al_truthy(bad)
                      ? (
                        al_truthy(mv)
                          ? (
                            al_truthy(keep)
                              ? (
                                al_bool((xaAirOptStCountOp(s, "call") === 1n)) &&
                                (
                                  al_bool((xaAirOptStCountOp(s, "h.clo.new") === 0n)) &&
                                  (
                                    al_equal(xaAirTermOp(xaAirBlkTerm(al_vec_ref(xaAirFnBlocks(tt), 0n))), "tailcall") &&
                                    (
                                      al_bool((xaAirTermAttrs(xaAirBlkTerm(al_vec_ref(xaAirFnBlocks(tt), 0n))) === null)) &&
                                      (
                                        al_equal(xaAirTermAttrs(xaAirBlkTerm(al_vec_ref(xaAirFnBlocks(gg), 0n))), [["ret-guard", "fix"]]) &&
                                        (
                                          al_bool((xaAirOptStCountOp(cap, "h.clo.new") === 1n)) &&
                                          (
                                            al_bool((xaAirOptStCountOp(bad, "h.clo.new") === 1n)) &&
                                            (
                                              al_bool((xaAirOptStCountOp(mv, "h.clo.new") === 1n)) &&
                                              al_bool((xaAirOptStCountOp(keep, "h.clo.new") === 1n))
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
          )
          : null
      )
      : null
  );
}

/** Checks that DCE preserves untouched vectors and copies a retained suffix in order after a deletion. */
export function xaAirOptStDceVectorP(): unknown {
  const keep1 = xaAirMkInst([["v1", "i64"]], "l.add", [[sym("imm-i"), 1n], [sym("imm-i"), 2n]], null, null, null);
  const dead = xaAirMkInst([["v2", "i64"]], "l.add", [[sym("imm-i"), 3n], [sym("imm-i"), 4n]], null, null, null);
  const keep2 = xaAirMkInst([["v3", "i64"]], "l.add", [[sym("imm-i"), 5n], [sym("imm-i"), 6n]], null, null, null);
  const keep3 = xaAirMkInst([["v4", "i64"]], "l.add", [[sym("imm-i"), 7n], [sym("imm-i"), 8n]], null, null, null);
  const insts = [keep1, dead, keep2, keep3];
  const uses = new Map([["v1", 1n], ["v3", 1n], ["v4", 1n]]);
  const filtered = xaAirOptDceFilterRev(insts, 3n, uses, null, null);
  const kept = xaAirOptDceFilterRev(insts, 3n, mapPut(uses, "v2", 1n), null, null);
  return (
    al_equal(head(filtered), [keep1, keep2, keep3]) &&
    (al_eq(head(kept), insts) && al_bool((nth(2n, kept) === null)))
  );
}

/** Check every current shortcut member against the authoritative effects/flags, not the optimized path itself. */
export function xaAirOptStShortcutsP(ops: unknown): unknown {
  if ((ops === null)) {
    return true;
  } else {
    const op = head(ops);
    const info = xaAirOpInfo(op);
    const pure = xaAirOptDcePureFastP(op);
    return (
      (!(info === null))
        ? (
          al_truthy(xaAirOptGvnNonbarrierFastP(op))
            ? (
              (!(al_truthy(xaAirOptGvnBarrierP(op, [sym("test-metadata")]))))
                ? (
                  ((!al_truthy(pure)) ||
                    ((nth(4n, info) === 0n) && (nth(5n, info) === 0n) && (!al_truthy(xaAirOptProtectedOpP(op)))))
                    ? xaAirOptStShortcutsP(tail(ops))
                    : null
                )
                : null
            )
            : null
        )
        : null
    );
  }
}

/** Ensure shortcut opcodes keep their metadata contracts, including purity for the DCE subset. */
export function xaAirOptStOpShortcutsP(): unknown {
  return xaAirOptStShortcutsP([
    "h.const",
    "h.car",
    "h.cdr",
    "h.eq",
    "h.fx.add",
    "h.fx.sub",
    "h.fx.mul",
    "h.fx.and",
    "h.fx.or",
    "h.fx.xor",
    "h.fx.shl",
    "h.fx.shr",
    "h.fx.eq",
    "h.fx.lt",
    "h.fx.gt",
    "h.fx.le",
    "h.fx.ge",
    "h.is",
    "h.null?",
    "h.refine",
    "h.str.len",
    "h.str.byte",
    "h.vec.len",
    "h.vec.ref",
    "l.add",
    "l.and",
    "l.add.ovf",
    "l.eq",
    "l.fix.word",
    "l.fadd",
    "l.fsub",
    "l.fmul",
    "l.fdiv",
    "l.fsqrt",
    "l.fma",
    "l.fcmp",
    "l.gt",
    "l.ge",
    "l.load",
    "l.loadx",
    "l.load.imm",
    "l.lt",
    "l.le",
    "l.mul",
    "l.mul.ovf",
    "l.ne",
    "l.neg",
    "l.not",
    "l.or",
    "l.sub",
    "l.sub.ovf",
    "l.shl",
    "l.shr",
    "l.sar",
    "l.select",
    "l.sext",
    "l.tag",
    "l.tc.load",
    "l.ult",
    "l.ule",
    "l.ugt",
    "l.uge",
    "l.val.bits",
    "l.xor",
    "l.zext"
  ]);
}

/** Exercise GVN's own branch fold, not the later jump threader, on both edges and at their merge. */
export function xaAirOptStGvnPrecomputedComplementP(): unknown {
  const lt = "h.fxcmp.lt:vi:x:0";
  const ge = "h.fxcmp.ge:vi:x:0";
  const av = xaAirOptPmapAdd(xaAirOptPmapAdd(xaAirOptPmapEmpty(), lt, ["lt", "b1", null]), ge, ["ge", "b1", null]);
  const state = cons(av, [lt, "taken", "untaken"]);
  const tests = new Map([["lt", lt], ["ge", ge]]);
  const term = xaAirMkTerm(
    "br",
    [
      [sym("var"), "ge"],
      [sym("blk-ref"), "yes", [[sym("var"), "x"]]],
      [sym("blk-ref"), "no", [[sym("var"), "y"]]]
    ],
    null,
    null
  );
  const yes = xaAirOptGvnInEdge(state, "untaken");
  const no = xaAirOptGvnInEdge(state, "taken");
  const jyes = xaAirOptGvnTerm(term, yes, tests);
  const jno = xaAirOptGvnTerm(term, no, tests);
  return (
    al_equal(xaAirTermOp(jyes), "jump") &&
    (
      al_equal(xaAirTermArgs(jyes), [[sym("blk-ref"), "yes", [[sym("var"), "x"]]]]) &&
      (
        al_equal(xaAirTermOp(jno), "jump") &&
        (
          al_equal(xaAirTermArgs(jno), [[sym("blk-ref"), "no", [[sym("var"), "y"]]]]) &&
          al_eq(term, xaAirOptGvnTerm(term, xaAirOptPmapInter(yes, no), tests))
        )
      )
    )
  );
}

/** Verify that two successive fusions keep all three joins' edge values in SSA order. */
export function xaAirOptStFdChainP(): unknown {
  const src = ("(air-module fd_chain\n" + "  (func f ((test b1) (x i64) (y i64)) -> (i64)\n" + "    (block entry ((test b1) (x i64) (y i64)) (br test h1 c1))\n" + "    (block h1 () (jump j1 x))\n" + "    (block c1 () (jump j1 y))\n" + "    (block j1 ((a i64)) (br test h2 c2))\n" + "    (block h2 () (= (xh i64) (l.add a x)) (jump j2 xh))\n" + "    (block c2 () (= (yc i64) (l.sub a x)) (jump j2 yc))\n" + "    (block j2 ((b i64)) (br test h3 c3))\n" + "    (block h3 () (= (rh i64) (l.add a b)) (jump j3 rh))\n" + "    (block c3 () (= (rc i64) (l.sub a b)) (jump j3 rc))\n" + "    (block j3 ((r i64)) (= (s i64) (l.add a b)) (= (v i64) (l.add s r)) (ret v))))");
  const pr = xaAirParseStr(src);
  const m = (al_truthy(xaAirErrP(pr)) ? null : tail(pr));
  const fn = ((m === null) ? null : xaAirOptStFindFn(m, "f"));
  return (
    al_truthy(fn)
      ? (
        al_truthy(head(xaAirVerifyMod(m)))
          ? (() => {
            const idx = xaAirFnBlkidx(fn);
            const fd = xaAirOptLFuseDiamondsCore(xaAirFnBlocks(fn), idx, null, null);
            const p = xaAirOptPruneUnreachableCore(head(fd), idx);
            const f = xaAirOptRebuildFn(fn, nth(0n, p));
            const j = xaAirFnBlkidx(f).get("j3");
            return (
              al_truthy(tail(fd))
                ? (
                  (al_len(xaAirFnBlocks(f)) === 4n)
                    ? (
                      (!(j === null))
                        ? (
                          al_equal(xaAirBlkParams(al_vec_ref(xaAirFnBlocks(f), j)), [["a", "i64", null], ["b", "i64", null], ["r", "i64", null]])
                            ? head(xaAirVerifyMod(xaAirMkMod("fd_chain", null, [f], null)))
                            : null
                        )
                        : null
                    )
                    : null
                )
                : null
            );
          })()
          : null
      )
      : null
  );
}

/**
 * End-to-end optimizer self-test suite verifying AIR-H (facts, check elision, catch isolation, subkinds, cfold,
 * inlining/caps), AIR-L (strength reduction, div/rem, tag0, f64 box forwarding, jump threading, coalescing), and H->L.
 */
export function xaAirOptSelftest(): unknown {
  const hSrc = ("(air-module opt_h_test\n" + "  (func h_facts ((a val) (b val)) -> (val)\n" + "    (attrs (effects alloc trap))\n" + "    (block entry ((a val) (b val))\n" + "      (= (s val) (h.fx.add a b))\n" + "      (= (s2 val) (h.check (kind fix) s))\n" + "      (= (c0 b1) (h.is (kind fix) s2))\n" + "      (br c0 ok dead))\n" + "    (block ok ()\n" + "      (= (p val) (h.cons s2 b))\n" + "      (= (p2 val) (h.check (kind pair) p))\n" + "      (= (np b1) (h.null? p2))\n" + "      (br np dead ok2))\n" + "    (block ok2 ()\n" + "      (= (v val) (h.vec.new s2 b))\n" + "      (= (v2 val) (h.check (kind vec) v))\n" + "      (ret v2))\n" + "    (block dead ()\n" + "      (= (z val) (h.const (i 99)))\n" + "      (ret z)))\n" + "  (func h_refine_no_hoist ((x val)) -> (val)\n" + "    (attrs (effects trap))\n" + "    (block entry ((x val))\n" + "      (= (c0 b1) (h.is (kind pair) x))\n" + "      (br c0 then_b else_b))\n" + "    (block then_b ()\n" + "      (= (xr val) (h.refine x (fact (kind pair))))\n" + "      (= (xc val) (h.check (kind pair) xr))\n" + "      (ret xc))\n" + "    (block else_b ()\n" + "      (= (xe val) (h.check (kind pair) x))\n" + "      (ret xe)))\n" + "  (func h_caret_names ((x val)) -> (val)\n" + "    (attrs (effects trap))\n" + "    (block entry ((x val))\n" + "      (= (^r b1) (h.null? x))\n" + "      (= (r val) (h.cdr x))\n" + "      (br ^r none some))\n" + "    (block none ()\n" + "      (= (e val) (h.const (i 0)))\n" + "      (ret e))\n" + "    (block some () (ret r)))\n" + "  (func h_jt_join ((x val)) -> (val)\n" + "    (attrs (effects trap))\n" + "    (block entry ((x val))\n" + "      (= (c0 b1) (h.is (kind pair) x))\n" + "      (br c0 isp notp))\n" + "    (block isp ()\n" + "      (= (hd val) (h.car x))\n" + "      (jump (join hd)))\n" + "    (block notp ()\n" + "      (= (nv val) (h.const nil))\n" + "      (jump (join nv)))\n" + "    (block join ((v val))\n" + "      (= (z b1) (h.null? v))\n" + "      (br z empty full))\n" + "    (block empty ()\n" + "      (= (e val) (h.const (i 0)))\n" + "      (ret e))\n" + "    (block full () (ret v)))\n" + "  (func h_jt_loop ((x val)) -> (val)\n" + "    (attrs (effects alloc move hp trap div))\n" + "    (block entry ((x val))\n" + "      (= (z val) (h.const (i 0)))\n" + "      (= (one val) (h.const (i 1)))\n" + "      (= (empty val) (h.const nil))\n" + "      (= (start b1) (h.eq z z))\n" + "      (= (gate b1) (h.null? x))\n" + "      (br gate skip (head start empty z)))\n" + "    (block skip () (ret z))\n" + "    (block head ((prev b1) (v val) (n val))\n" + "      (= (next b1) (h.null? v))\n" + "      (br prev body (done n)))\n" + "    (block body ()\n" + "      (= (m val) (h.add n one))\n" + "      (jump (head next z m)))\n" + "    (block done ((total val)) (ret total)))\n" + "  (func h_cc_chain ((x val)) -> (val)\n" + "    (attrs (effects trap))\n" + "    (block entry ((x val))\n" + "      (= (r val) (h.cdr x))\n" + "      (= (z b1) (h.null? r))\n" + "      (br z none some))\n" + "    (block none ()\n" + "      (= (e val) (h.const (i 0)))\n" + "      (ret e))\n" + "    (block some ()\n" + "      (= (a val) (h.car x))\n" + "      (ret a)))\n" + "  (func h_eq_facts ((x val) (y val)) -> (val)\n" + "    (attrs (effects alloc trap))\n" + "    (block entry ((x val) (y val))\n" + "      (= (p val) (h.cons y y))\n" + "      (= (e b1) (h.eq x p))\n" + "      (br e same diff))\n" + "    (block same ()\n" + "      (= (a val) (h.car x))\n" + "      (ret a))\n" + "    (block diff () (ret y)))\n" + "  (func h_gvn_diamond ((x val) (f b1)) -> (val val)\n" + "    (block entry ((x val) (f b1))\n" + "      (= (a val) (h.car x))\n" + "      (br f yes no))\n" + "    (block yes () (jump join))\n" + "    (block no () (jump join))\n" + "    (block join ()\n" + "      (= (b val) (h.car x))\n" + "      (ret a b)))\n" + "  (func h_gvn_false ((x val)) -> (b1)\n" + "    (block entry ((x val))\n" + "      (= (a b1) (h.is (kind pair) x))\n" + "      (br a yes no))\n" + "    (block yes () (ret a))\n" + "    (block no ()\n" + "      (= (b b1) (h.is (kind pair) x))\n" + "      (ret b)))\n" + "  (func h_cfold_wrap ((x val)) -> (val)\n" + "    (attrs (effects alloc trap))\n" + "    (block entry ((x val))\n" + "      (= (hi val) (h.const (i 1152921504606846975)))\n" + "      (= (one val) (h.const (i 1)))\n" + "      (= (w val) (h.fx.add hi one))\n" + "      (= (big val) (h.add hi one))\n" + "      (= (c0 b1) (h.fx.lt w one))\n" + "      (br c0 yes_b no_b))\n" + "    (block yes_b ()\n" + "      (= (s val) (h.fx.add w big))\n" + "      (ret s))\n" + "    (block no_b ()\n" + "      (ret big)))\n" + "  (func h_catch_keep () -> (val)\n" + "    (attrs (effects alloc move hp trap))\n" + "    (block entry ()\n" + "      (h.catch.enter (blk hnd))\n" + "      (= (c b1) (h.eq nil nil))\n" + "      (br c ok dead))\n" + "    (block ok ()\n" + "      (h.catch.exit)\n" + "      (= (r val) (h.const (i 7)))\n" + "      (ret r))\n" + "    (block dead ()\n" + "      (h.catch.exit)\n" + "      (= (d val) (h.const (i 8)))\n" + "      (ret d))\n" + "    (block hnd ((hv val)) (attrs handler)\n" + "      (ret hv)))\n" + "  (func catch_leak ((x val)) -> (val)\n" + "    (attrs (effects alloc move hp trap))\n" + "    (block entry ((x val))\n" + "      (h.catch.enter (blk hnd))\n" + "      (= (r val) (call may_throw))\n" + "      (= (xf val) (h.check (kind fix) x))\n" + "      (h.catch.exit)\n" + "      (ret xf))\n" + "    (block hnd ((hv val)) (attrs handler)\n" + "      (= (x2 val) (h.check (kind fix) x))\n" + "      (ret x2)))\n" + "  (func vec_subkind ((s val)) -> (b1)\n" + "    (attrs (effects trap))\n" + "    (block entry ((s val))\n" + "      (= (v val) (h.check (kind vec) s))\n" + "      (= (is_rf b1) (h.is (kind raw-f64-struct) v))\n" + "      (ret is_rf)))\n" + "  (func h_eq_t_sym () -> (b1 b1)\n" + "    (block entry ()\n" + "      (= (ct val) (h.const t))\n" + "      (= (cst val) (h.const (sym t)))\n" + "      (= (e1 b1) (h.eq ct cst))\n" + "      (= (cfoo_u val) (h.const (sym FOO)))\n" + "      (= (cfoo_l val) (h.const (sym foo)))\n" + "      (= (e2 b1) (h.eq cfoo_u cfoo_l))\n" + "      (ret e1 e2)))\n" + "  (func h_inl_leaf ((x val)) -> (val)\n" + "    (attrs (effects alloc trap))\n" + "    (block entry ((x val))\n" + "      (= (c1 val) (h.const (i 1)))\n" + "      (= (r val) (h.fx.add x c1))\n" + "      (ret r)))\n" + "  (func h_inl_ret_nil ((x val)) -> (val)\n" + "    (block entry ((x val))\n" + "      (ret nil)))\n" + "  (func h_inl_noinline ((x val)) -> (val)\n" + "    (attrs noinline)\n" + "    (block entry ((x val))\n" + "      (ret x)))\n" + "  (func h_inl_cap_io ((x val)) -> (val)\n" + "    (attrs (caps io))\n" + "    (block entry ((x val))\n" + "      (ret x)))\n" + "  (func h_inl_2blk ((x val)) -> (val)\n" + "    (block entry ((x val))\n" + "      (jump (done x)))\n" + "    (block done ((y val))\n" + "      (ret y)))\n" + "  (func h_inl_diamond ((x val)) -> (val)\n" + "    (block entry ((x val))\n" + "      (= (c b1) (h.null? x))\n" + "      (br c tb fb))\n" + "    (block tb ()\n" + "      (= (t0 val) (h.const (i 10)))\n" + "      (jump (join t0)))\n" + "    (block fb ()\n" + "      (= (f0 val) (h.const (i 20)))\n" + "      (jump (join f0)))\n" + "    (block join ((res val))\n" + "      (ret res)))\n" + "  (func h_inl_loop ((x val)) -> (val)\n" + "    (block entry ((x val))\n" + "      (jump (hdr x)))\n" + "    (block hdr ((v val))\n" + "      (= (c b1) (h.null? v))\n" + "      (br c done hdr_loop))\n" + "    (block hdr_loop ()\n" + "      (jump (hdr v)))\n" + "    (block done ()\n" + "      (ret x)))\n" + "  (func h_inl_mv ((x val)) -> (val val)\n" + "    (block entry ((x val))\n" + "      (jump (done x)))\n" + "    (block done ((y val))\n" + "      (ret y x)))\n" + "  (func h_inl_caller ((a val) (b val)) -> (val val)\n" + "    (attrs (effects read write alloc move hp trap) (caps))\n" + "    (block entry ((a val) (b val))\n" + "      (= (r1 val) (call (sym h_inl_leaf) a))\n" + "      (= (r2 val) (call (sym h_inl_ret_nil) nil))\n" + "      (= (r3 val) (call (sym h_inl_noinline) r1))\n" + "      (= (r4 val) (call (sym h_inl_2blk) r2))\n" + "      (= (r5 val) (call (sym h_inl_diamond) r4))\n" + "      (= (r6 val) (h.cons r3 r5))\n" + "      (ret r6 r1)))\n" + "  (func h_inl_rej_multi ((x val)) -> (val val)\n" + "    (attrs (effects read write alloc move hp trap div))\n" + "    (block entry ((x val))\n" + "      (= (a val) (call (sym h_inl_loop) x))\n" + "      (= ((b val) (c val)) (call (sym h_inl_mv) a))\n" + "      (ret b c)))\n" + "  (func h_fxshr_add_fix ((x val)) -> (val val)\n" + "    (attrs (effects trap))\n" + "    (block entry ((x val))\n" + "      (= (xf val) (h.check (kind fix) x))\n" + "      (= (k1 val) (h.const (i 1)))\n" + "      (= (sh val) (h.fx.shr xf k1))\n" + "      (= (c1 val) (h.const (i 10)))\n" + "      (= (c5 val) (h.const (i 5)))\n" + "      (= (s1 val) (h.add sh c1))\n" + "      (= (s2 val) (h.sub c5 sh))\n" + "      (= (c2 val) (h.check (kind fix) s1))\n" + "      (= (c3 val) (h.check (kind fix) s2))\n" + "      (ret c2 c3)))\n" + "  (func h_inl_self ((n val)) -> (val)\n" + "    (attrs (effects read write alloc move hp trap div))\n" + "    (block entry ((n val))\n" + "      (= (r val) (call (sym h_inl_self) n))\n" + "      (ret r)))\n" + "  (func h_inl_cap_ok ((a val)) -> (val)\n" + "    (attrs (effects trap) (caps io))\n" + "    (block entry ((a val))\n" + "      (= (r val) (call (sym h_inl_cap_io) a))\n" + "      (ret r)))\n" + "  (func h_rt_facts ((a val) (b val)) -> (val val val val val)\n" + "    (attrs (effects read write alloc move hp trap div sync))\n" + "    (block entry ((a val) (b val))\n" + "      (= (f val) (call.rt (sym rt_b_f64_add) a b))\n" + "      (= (fc val) (h.check (kind f64) f))\n" + "      (= (s val) (call.rt (sym rt_b_f64_to_str) fc))\n" + "      (= (sc val) (h.check (kind string) s))\n" + "      (= (n val) (call.rt (sym rt_b_string_length) sc))\n" + "      (= (nc val) (h.check (kind fix) n))\n" + "      (= (m val) (call.rt (sym rt_b_make_map)))\n" + "      (= (mc val) (h.check (kind map) m))\n" + "      (= (y val) (call.rt (sym rt_b_sym) sc))\n" + "      (= (yc val) (h.check (kind symbol) y))\n" + "      (ret fc sc nc mc yc))))\n");
  const hp = xaAirParseStr(hSrc);
  const hr = (al_truthy(xaAirErrP(hp)) ? hp : xaAirOptHMod(tail(hp)));
  const hmod = (al_truthy(xaAirErrP(hr)) ? null : tail(hr));
  const hver = ((hmod === null) ? [null, ["parse/opt error"]] : xaAirVerifyMod(hmod));
  const fnHf = ((hmod === null) ? null : xaAirOptStFindFn(hmod, "h_facts"));
  const fnHn = ((hmod === null) ? null : xaAirOptStFindFn(hmod, "h_refine_no_hoist"));
  const fnHc = ((hmod === null) ? null : xaAirOptStFindFn(hmod, "h_cfold_wrap"));
  const fnHk = ((hmod === null) ? null : xaAirOptStFindFn(hmod, "h_catch_keep"));
  const fnCl = ((hmod === null) ? null : xaAirOptStFindFn(hmod, "catch_leak"));
  const fnVs = ((hmod === null) ? null : xaAirOptStFindFn(hmod, "vec_subkind"));
  const fnEq = ((hmod === null) ? null : xaAirOptStFindFn(hmod, "h_eq_t_sym"));
  const fnInlc = ((hmod === null) ? null : xaAirOptStFindFn(hmod, "h_inl_caller"));
  const fnInls = ((hmod === null) ? null : xaAirOptStFindFn(hmod, "h_inl_self"));
  const fnInlio = ((hmod === null) ? null : xaAirOptStFindFn(hmod, "h_inl_cap_ok"));
  const fnInlrj = ((hmod === null) ? null : xaAirOptStFindFn(hmod, "h_inl_rej_multi"));
  const fnFxshr = ((hmod === null) ? null : xaAirOptStFindFn(hmod, "h_fxshr_add_fix"));
  const fnRtf = ((hmod === null) ? null : xaAirOptStFindFn(hmod, "h_rt_facts"));
  const clHndInsts = (
    ((!(fnCl === null)) && (al_len(xaAirFnBlocks(fnCl)) >= 2n))
      ? xaAirBlkInsts(al_vec_ref(xaAirFnBlocks(fnCl), 1n))
      : null
  );
  const clHndChkKept = (
    al_bool((!(clHndInsts === null))) &&
    al_bool((xaAirOptStCountOpInsts(clHndInsts, 0n, al_len(clHndInsts), "h.check", 0n) === 1n))
  );
  const eqInsts = (
    ((!(fnEq === null)) && (al_len(xaAirFnBlocks(fnEq)) >= 1n))
      ? xaAirBlkInsts(al_vec_ref(xaAirFnBlocks(fnEq), 0n))
      : null
  );
  const refinedFlist = [["kind", "vec"], ["kind", "raw-f64-struct"]];
  const fxInst = ((fnHf === null) ? null : xaAirOptStFindInst(fnHf, "h.fx.add"));
  const consInst = ((fnHf === null) ? null : xaAirOptStFindInst(fnHf, "h.cons"));
  const vecInst = ((fnHf === null) ? null : xaAirOptStFindInst(fnHf, "h.vec.new"));
  const lSrc = ("(air-module opt_l_test\n" + "  (func l_sr_tag0 ((x i64) (fv val fix)) -> (val val i64)\n" + "    (attrs (effects trap))\n" + "    (block entry ((x i64) (fv val fix))\n" + "      (= (w0 i64) (l.val.bits fv))\n" + "      (= (w1 i64) (l.mul x (i 8)))\n" + "      (= (w2 i64) (l.add w0 w1))\n" + "      (= (w3 i64) (l.add w2 (i 0)))\n" + "      (= (fx0 val) (l.fix.word w3))\n" + "      (= (rt1 i64) (l.val.bits fx0))\n" + "      (= (rt2 val) (l.fix.word w0))\n" + "      (= (dead i64) (l.add (i 10) (i 20)))\n" + "      (= (cmp b1) (l.lt (i 3) (i 5)))\n" + "      (br cmp pt deadb))\n" + "    (block pt ()\n" + "      (jump (done fx0 rt2 rt1)))\n" + "    (block deadb ()\n" + "      (= (z i64) (l.sdiv x (i 0)))\n" + "      (ret fv fv x))\n" + "    (block done ((r0 val) (r1 val) (r2 i64))\n" + "      (ret r0 r1 r2)))\n" + "  (func l_coalesce_ok ((a val) (b val) (c val)) -> (val)\n" + "    (attrs (effects alloc move hp))\n" + "    (block entry ((a val) (b val) (c val))\n" + "      (= (p1 ptr) (l.alloc (i 24) (i 6152)))\n" + "      (l.store (type val) p1 (i 8) a)\n" + "      (l.store (type val) p1 (i 16) b)\n" + "      (= (v1 val) (l.tag p1 (i 1)))\n" + "      (= (p2 ptr) (l.alloc (i 24) (i 6152)))\n" + "      (l.store (type val) p2 (i 8) v1)\n" + "      (l.store (type val) p2 (i 16) c)\n" + "      (= (v2 val) (l.tag p2 (i 1)))\n" + "      (ret v2)))\n" + "  (func l_coalesce_barrier ((a val) (b val) (d i64) (d2 i64)) -> (val)\n" + "    (attrs (effects alloc move hp trap))\n" + "    (block entry ((a val) (b val) (d i64) (d2 i64))\n" + "      (= (p1 ptr) (l.alloc (i 24) (i 6152)))\n" + "      (l.store (type val) p1 (i 8) a)\n" + "      (l.store (type val) p1 (i 16) b)\n" + "      (= (v1 val) (l.tag p1 (i 1)))\n" + "      (= (q i64) (l.sdiv d d2))\n" + "      (= (p2 ptr) (l.alloc (i 24) (i 6152)))\n" + "      (l.store (type val) p2 (i 8) v1)\n" + "      (l.store (type val) p2 (i 16) b)\n" + "      (= (v2 val) (l.tag p2 (i 1)))\n" + "      (ret v2)))\n" + "  (func l_valbits_const ((x i64)) -> (i64)\n" + "    (block entry ((x i64))\n" + "      (= (c8 val) (h.const (i 8)))\n" + "      (= (w8 i64) (l.val.bits c8))\n" + "      (= (m i64) (l.mul x w8))\n" + "      (= (c0 val) (h.const (i 0)))\n" + "      (= (w0 i64) (l.val.bits c0))\n" + "      (= (r i64) (l.add m w0))\n" + "      (= (cn val) (h.const nil))\n" + "      (= (wn i64) (l.val.bits cn))\n" + "      (= (rn b1) (l.eq wn (i 7)))\n" + "      (br rn then_b else_b))\n" + "    (block then_b ()\n" + "      (ret r))\n" + "    (block else_b ()\n" + "      (ret x)))\n" + "  (func l_udivrem_sr ((x i64) (y i32)) -> (i64 i64 i64 i64 i64 i32)\n" + "    (attrs (effects trap))\n" + "    (block entry ((x i64) (y i32))\n" + "      (= (q8 i64) (l.udiv x (i 8)))\n" + "      (= (r8 i64) (l.urem x (i 8)))\n" + "      (= (q3 i64) (l.udiv x (i 3)))\n" + "      (= (r7 i64) (l.urem x (i 7)))\n" + "      (= (q0 i64) (l.udiv x (i 0)))\n" + "      (= (q32 i32) (l.udiv y (i 3)))\n" + "      (ret q8 r8 q3 r7 q0 q32)))\n" + "  (func l_cbr_select ((a f64) (b f64) (flag b1)) -> (i64)\n" + "    (block entry ((a f64) (b f64) (flag b1))\n" + "      (br flag fast slow))\n" + "    (block fast ()\n" + "      (= (c b1) (l.fcmp (sym ogt) a b))\n" + "      (= (vt val) (h.const t))\n" + "      (= (vn val) (h.const nil))\n" + "      (= (s val) (l.select c vt vn))\n" + "      (jump (join s)))\n" + "    (block slow ()\n" + "      (= (k b1) (l.fcmp (sym olt) a b))\n" + "      (= (vt2 val) (h.const t))\n" + "      (= (vn2 val) (h.const nil))\n" + "      (= (sv val) (l.select k vt2 vn2))\n" + "      (jump (join sv)))\n" + "    (block join ((r0 val))\n" + "      (= (bits i64) (l.val.bits r0))\n" + "      (= (is_nil b1) (l.eq bits (i 7)))\n" + "      (br is_nil f_blk t_blk))\n" + "    (block t_blk ()\n" + "      (ret (i 1)))\n" + "    (block f_blk ()\n" + "      (ret (i 0))))\n" + "  (func l_cbr_keep_multi ((a f64) (b f64)) -> (val)\n" + "    (block entry ((a f64) (b f64))\n" + "      (= (c b1) (l.fcmp (sym ogt) a b))\n" + "      (= (vt val) (h.const t))\n" + "      (= (vn val) (h.const nil))\n" + "      (= (s val) (l.select c vt vn))\n" + "      (jump (join s)))\n" + "    (block join ((r0 val))\n" + "      (= (bits i64) (l.val.bits r0))\n" + "      (= (is_nil b1) (l.eq bits (i 7)))\n" + "      (br is_nil f_blk t_blk))\n" + "    (block t_blk ()\n" + "      (ret r0))\n" + "    (block f_blk ()\n" + "      (ret r0)))\n" + "  (func l_tag_valbits_and7 () -> (i64)\n" + "    (attrs (effects alloc move hp))\n" + "    (block entry ()\n" + "      (= (p ptr) (l.alloc (i 16) (i 4312)))\n" + "      (= (v val) (l.tag p (i 5)))\n" + "      (= (b i64) (l.val.bits v))\n" + "      (= (tg i64) (l.and b (i 7)))\n" + "      (= (c b1) (l.eq tg (i 5)))\n" + "      (br c ok bad))\n" + "    (block ok ()\n" + "      (ret tg))\n" + "    (block bad ()\n" + "      (ret (i 0))))\n" + "  (func l_f64_box_fwd ((x f64)) -> (f64)\n" + "    (attrs (effects read write alloc move hp))\n" + "    (block entry ((x f64))\n" + "      (= (p ptr) (l.alloc (i 16) (i 4312)))\n" + "      (l.store (type f64) p (i 8) x)\n" + "      (= (v val) (l.tag p (i 5)))\n" + "      (= (y f64) (l.load (type f64) v (i 3)))\n" + "      (= (z f64) (l.fadd y x))\n" + "      (ret z)))\n" + "  (func l_f64_box_barrier ((x f64) (k i64)) -> (f64 val)\n" + "    (attrs (effects read write alloc move hp))\n" + "    (block entry ((x f64) (k i64))\n" + "      (= (p ptr) (l.alloc (i 16) (i 4312)))\n" + "      (l.store (type f64) p (i 8) x)\n" + "      (= (v val) (l.tag p (i 5)))\n" + "      (= (p2 ptr) (l.alloc (i 16) (i 4312)))\n" + "      (l.store (type i64) p2 (i 8) k)\n" + "      (= (v2 val) (l.tag p2 (i 5)))\n" + "      (= (y f64) (l.load (type f64) v (i 3)))\n" + "      (ret y v2)))\n" + "  (func l_sar_shl_61 ((b8 i8) (u i64)) -> (i64 i64)\n" + "    (block entry ((b8 i8) (u i64))\n" + "      (= (z i64) (l.zext (type i64) b8))\n" + "      (= (s1 i64) (l.shl z (i 3)))\n" + "      (= (r1 i64) (l.sar s1 (i 3)))\n" + "      (= (s2 i64) (l.shl u (i 3)))\n" + "      (= (r2 i64) (l.sar s2 (i 3)))\n" + "      (ret r1 r2)))\n" + "  (func l_masked_shifts ((x i64) (n i64) (w i32)) -> (i64 i32 i64)\n" + "    (block entry ((x i64) (n i64) (w i32))\n" + "      (= (m i64) (l.and (i 63) n))\n" + "      (jump (shift)))\n" + "    (block shift ()\n" + "      (= (a i64) (l.shr x m))\n" + "      (= (b i32) (l.sar w m))\n" + "      (ret a b m)))\n" + "  (func l_sdivrem_sr ((x i64) (fv val fix)) -> (i64 i64 i64 i64 i64 i64)\n" + "    (attrs (effects trap))\n" + "    (block entry ((x i64) (fv val fix))\n" + "      (= (q2 i64) (l.sdiv x (i 2)))\n" + "      (= (r4 i64) (l.srem x (i 4)))\n" + "      (= (q3 i64) (l.sdiv x (i 3)))\n" + "      (= (r7 i64) (l.srem x (i 7)))\n" + "      (= (q1b i64) (l.sdiv x (i 1000000007)))\n" + "      (= (wb i64) (l.val.bits fv))\n" + "      (= (tg0 i64) (l.and wb (i 7)))\n" + "      (ret q2 r4 q3 r7 q1b tg0)))\n" + "  (func l_add_sub_reassoc ((x i64)) -> (i64 i64 i64 i64)\n" + "    (block entry ((x i64))\n" + "      (= (a1 i64) (l.add x (i 8)))\n" + "      (= (a2 i64) (l.add a1 (i 16)))\n" + "      (= (b1 i64) (l.add x (i 10)))\n" + "      (= (b2 i64) (l.sub b1 (i 10)))\n" + "      (= (c1 i64) (l.add x (i 5)))\n" + "      (= (c2 i64) (l.sub c1 (i 12)))\n" + "      (= (d1 i64) (l.add x (i 2000000000)))\n" + "      (= (d2 i64) (l.add d1 (i 2000000000)))\n" + "      (ret a2 b2 c2 d2)))\n" + "  (func l_gvn_guard ((x i64) (n i64)) -> (i64)\n" + "    (block entry ((x i64) (n i64))\n" + "      (= (a b1) (l.ult x n))\n" + "      (br a yes no))\n" + "    (block yes ()\n" + "      (= (yt b1) (l.ult x n))\n" + "      (br yt (out (i 1)) wrong))\n" + "    (block no ()\n" + "      (= (nt b1) (l.ult x n))\n" + "      (br nt wrong (out (i 2))))\n" + "    (block wrong () (ret (i 3)))\n" + "    (block out ((v i64)) (ret v)))\n" + "  (func l_gvn_valload ((v val)) -> (i64 i64)\n" + "    (block entry ((v val))\n" + "      (= (a i64) (l.load (type i64) v (i -5)))\n" + "      (= (b i64) (l.load (type i64) v (i -5)))\n" + "      (ret a b)))\n" + "  (func l_jt_noparam ((x i64)) -> (i64)\n" + "    (block entry ((x i64))\n" + "      (= (c b1) (l.eq x (i 7)))\n" + "      (br c pa j))\n" + "    (block pa ()\n" + "      (= (y i64) (l.add x (i 1)))\n" + "      (= (e b1) (l.eq y (i 9)))\n" + "      (br e out j))\n" + "    (block out () (ret y))\n" + "    (block j ()\n" + "      (= (d b1) (l.eq x (i 7)))\n" + "      (br d yes no))\n" + "    (block yes () (ret (i 1)))\n" + "    (block no () (ret (i 2))))\n" + "  (func l_gvn_store ((p ptr)) -> (i64 i64)\n" + "    (block entry ((p ptr))\n" + "      (= (a i64) (l.load (type i64) p (i 0)))\n" + "      (l.store (type i64) p (i 0) (i 42))\n" + "      (= (b i64) (l.load (type i64) p (i 0)))\n" + "      (ret a b)))\n" + "  (func l_gvn_safepoint ((v val) (flag b1)) -> (i64 i64)\n" + "    (block entry ((v val) (flag b1))\n" + "      (= (a i64) (l.val.bits v))\n" + "      (br flag call_arm join))\n" + "    (block call_arm ()\n" + "      (= (w val) (call.rt (sym rt_b_cons) v v))\n" + "      (jump join))\n" + "    (block join ()\n" + "      (= (b i64) (l.val.bits v))\n" + "      (ret a b)))\n" + "  (func l_gvn_immutable ((v val (immutable))) -> (i64 i64)\n" + "    (block entry ((v val (immutable)))\n" + "      (= (a i64) (l.load.imm (type i64) v (i 0)))\n" + "      (= (b i64) (l.load.imm (type i64) v (i 0)))\n" + "      (ret a b)))\n" + "  (func l_zext_cmp ((f b1)) -> (b1)\n" + "    (block entry ((f b1))\n" + "      (= (w i64) (l.zext (type i64) f))\n" + "      (= (p b1) (l.eq (i 1) w))\n" + "      (ret p)))\n" + "  (func l_tag_cse_spred ((v val) (flag b1)) -> (i64 i64)\n" + "    (block entry ((v val) (flag b1))\n" + "      (= (b0 i64) (l.val.bits v))\n" + "      (= (t0 i64) (l.and b0 (i 7)))\n" + "      (br flag single_p other_p))\n" + "    (block single_p ()\n" + "      (= (b1 i64) (l.val.bits v))\n" + "      (= (t1 i64) (l.and b1 (i 7)))\n" + "      (jump (join t1)))\n" + "    (block other_p ()\n" + "      (jump (join t0)))\n" + "    (block join ((jv i64))\n" + "      (= (b2 i64) (l.val.bits v))\n" + "      (ret jv b2)))\n" + "  (func l_inv_bparam ((x val) (n i64)) -> (val i64)\n" + "    (block entry ((x val) (n i64))\n" + "      (jump (hdr x n)))\n" + "    (block hdr ((px val) (pn i64)) (attrs loop-header)\n" + "      (= (c b1) (l.gt pn (i 0)))\n" + "      (br c body done))\n" + "    (block body ()\n" + "      (= (n1 i64) (l.sub pn (i 1)))\n" + "      (jump (hdr px n1)))\n" + "    (block done ()\n" + "      (ret px pn)))\n" + "  (func l_merge_chain ((x i64)) -> (i64)\n" + "    (block entry ((x i64))\n" + "      (= (a i64) (l.add x (i 1)))\n" + "      (jump (b1 a)))\n" + "    (block b1 ((p1 i64))\n" + "      (= (b i64) (l.add p1 (i 2)))\n" + "      (jump (b2 b)))\n" + "    (block b2 ((p2 i64))\n" + "      (ret p2)))\n" + "  (func l_merge_cold_split ((x i64) (f b1)) -> (i64)\n" + "    (block entry ((x i64) (f b1))\n" + "      (br f hot_b cold_pre))\n" + "    (block hot_b ()\n" + "      (jump cold_dst))\n" + "    (block cold_pre ()\n" + "      (ret x))\n" + "    (block cold_dst () (attrs cold)\n" + "      (ret (i 0))))\n" + "  (func l_sc_imm_keep ((x val (immutable)) (v val)) -> (val)\n" + "    (attrs (effects write) (caps))\n" + "    (block entry ((x val (immutable)) (v val))\n" + "      (jump (b1 x)))\n" + "    (block b1 ((p val))\n" + "      (l.store.wb p (i 8) v)\n" + "      (ret p)))\n" + "  (func l_sc_const_keep ((v val)) -> (val)\n" + "    (attrs (effects write) (caps))\n" + "    (block entry ((v val))\n" + "      (= (c val) (h.const (i 0)))\n" + "      (jump (b1 c)))\n" + "    (block b1 ((p val))\n" + "      (l.store.wb p (i 8) v)\n" + "      (ret p)))\n" + "  (func l_sc_hrefine_keep ((x val)) -> (val i64)\n" + "    (attrs (effects) (caps))\n" + "    (block entry ((x val))\n" + "      (= (k i64) (l.val.bits x))\n" + "      (jump b1))\n" + "    (block b1 ()\n" + "      (= (rx val) (h.refine x (fact fix)))\n" + "      (ret rx k)))\n" + "  (func l_sc_hcase_keep ((x val) (a i64) (b i64)) -> (i64)\n" + "    (attrs (effects trap) (caps))\n" + "    (block entry ((x val) (a i64) (b i64))\n" + "      (h.case x (((i 1) (t1 b))) (default (t1 b)))\n" + "      (jump (t1 a)))\n" + "    (block t1 ((p i64))\n" + "      (ret p)))\n" + "  (func l_sc_lenof_rename ((x val) (base ptr)) -> (i64)\n" + "    (attrs (effects read) (caps))\n" + "    (block entry ((x val) (base ptr))\n" + "      (jump (b1 x)))\n" + "    (block b1 ((p val))\n" + "      (= (n i64) (l.load (type i64) base (i 0)) (facts (len-of p)))\n" + "      (ret n)))\n" + "  (func l_sc_atomic_tag ((x val)) -> (i64)\n" + "    (attrs (effects read sync) (caps))\n" + "    (block entry ((x val))\n" + "      (jump (b1 x)))\n" + "    (block b1 ((p val (tag 1)))\n" + "      (= (v i64) (l.load.acq (type i64) p (i 7)))\n" + "      (ret v)))\n" + "  (func l_sc_atomic_kind ((x val)) -> (i64)\n" + "    (attrs (effects read sync) (caps))\n" + "    (block entry ((x val))\n" + "      (jump (b1 x)))\n" + "    (block b1 ((p val (kind pair)))\n" + "      (= (v i64) (l.load.acq (type i64) p (i 7)))\n" + "      (ret v))))\n");
  const lp = xaAirParseStr(lSrc);
  const lr = (al_truthy(xaAirErrP(lp)) ? lp : xaAirOptLMod(tail(lp)));
  const lmod = (al_truthy(xaAirErrP(lr)) ? null : tail(lr));
  const lver = ((lmod === null) ? [null, ["parse/opt error"]] : xaAirVerifyMod(lmod));
  const fnLs = ((lmod === null) ? null : xaAirOptStFindFn(lmod, "l_sr_tag0"));
  const fnLc = ((lmod === null) ? null : xaAirOptStFindFn(lmod, "l_coalesce_ok"));
  const fnLb = ((lmod === null) ? null : xaAirOptStFindFn(lmod, "l_coalesce_barrier"));
  const fnLvc = ((lmod === null) ? null : xaAirOptStFindFn(lmod, "l_valbits_const"));
  const fnLud = ((lmod === null) ? null : xaAirOptStFindFn(lmod, "l_udivrem_sr"));
  const fnCbr = ((lmod === null) ? null : xaAirOptStFindFn(lmod, "l_cbr_select"));
  const fnCbk = ((lmod === null) ? null : xaAirOptStFindFn(lmod, "l_cbr_keep_multi"));
  const fnLtg = ((lmod === null) ? null : xaAirOptStFindFn(lmod, "l_tag_valbits_and7"));
  const fnLff = ((lmod === null) ? null : xaAirOptStFindFn(lmod, "l_f64_box_fwd"));
  const fnLfb = ((lmod === null) ? null : xaAirOptStFindFn(lmod, "l_f64_box_barrier"));
  const fnLss = ((lmod === null) ? null : xaAirOptStFindFn(lmod, "l_sar_shl_61"));
  const fnLsd = ((lmod === null) ? null : xaAirOptStFindFn(lmod, "l_sdivrem_sr"));
  const fnLms = ((lmod === null) ? null : xaAirOptStFindFn(lmod, "l_masked_shifts"));
  const fnLas = ((lmod === null) ? null : xaAirOptStFindFn(lmod, "l_add_sub_reassoc"));
  const fnLtc = ((lmod === null) ? null : xaAirOptStFindFn(lmod, "l_tag_cse_spred"));
  const fnGvh = ((hmod === null) ? null : xaAirOptStFindFn(hmod, "h_gvn_diamond"));
  const fnGvf = ((hmod === null) ? null : xaAirOptStFindFn(hmod, "h_gvn_false"));
  const fnGvg = ((lmod === null) ? null : xaAirOptStFindFn(lmod, "l_gvn_guard"));
  const fnGvs = ((lmod === null) ? null : xaAirOptStFindFn(lmod, "l_gvn_store"));
  const fnGva = ((lmod === null) ? null : xaAirOptStFindFn(lmod, "l_gvn_safepoint"));
  const fnGvi = ((lmod === null) ? null : xaAirOptStFindFn(lmod, "l_gvn_immutable"));
  const fnJtj = ((hmod === null) ? null : xaAirOptStFindFn(hmod, "h_jt_join"));
  const fnJtloop = ((hmod === null) ? null : xaAirOptStFindFn(hmod, "h_jt_loop"));
  const fnCrt = ((hmod === null) ? null : xaAirOptStFindFn(hmod, "h_caret_names"));
  const fnCcc = ((hmod === null) ? null : xaAirOptStFindFn(hmod, "h_cc_chain"));
  const fnEqf = ((hmod === null) ? null : xaAirOptStFindFn(hmod, "h_eq_facts"));
  const fnGvv = ((lmod === null) ? null : xaAirOptStFindFn(lmod, "l_gvn_valload"));
  const fnJtl = ((lmod === null) ? null : xaAirOptStFindFn(lmod, "l_jt_noparam"));
  const fnZb = ((lmod === null) ? null : xaAirOptStFindFn(lmod, "l_zext_cmp"));
  const fnInvp = ((lmod === null) ? null : xaAirOptStFindFn(lmod, "l_inv_bparam"));
  const fnMch = ((lmod === null) ? null : xaAirOptStFindFn(lmod, "l_merge_chain"));
  const fnMcs = ((lmod === null) ? null : xaAirOptStFindFn(lmod, "l_merge_cold_split"));
  const fnLenof = ((lmod === null) ? null : xaAirOptStFindFn(lmod, "l_sc_lenof_rename"));
  const lenofLd = ((fnLenof === null) ? null : xaAirOptStFindInst(fnLenof, "l.load"));
  const shlLvc = ((fnLvc === null) ? null : xaAirOptStFindInst(fnLvc, "l.shl"));
  const e2eSrc = "(def sum2 ((x fixnum)) (+ (fx+ x 10) 0)) (sum2 32)";
  const e2eH0 = xaAirLowerStr("opt_e2e", e2eSrc);
  const e2eH1 = (al_truthy(xaAirErrP(e2eH0)) ? e2eH0 : xaAirOptHMod(tail(e2eH0)));
  const e2eHv = (al_truthy(xaAirErrP(e2eH1)) ? [null, null] : xaAirVerifyMod(tail(e2eH1)));
  const e2eL0 = (al_truthy(xaAirErrP(e2eH1)) ? e2eH1 : xaAirH2lMod(tail(e2eH1)));
  const e2eL1 = (al_truthy(xaAirErrP(e2eL0)) ? e2eL0 : xaAirOptLMod(tail(e2eL0)));
  const e2eLv = (al_truthy(xaAirErrP(e2eL1)) ? [null, null] : xaAirVerifyMod(tail(e2eL1)));
  const fnSum2 = (al_truthy(xaAirErrP(e2eL1)) ? null : xaAirOptStFindFn(tail(e2eL1), "sum2"));
  const capSrc = ("(air-module cap_rej_test\n" + "  (func cap_callee ((x val)) -> (val)\n" + "    (attrs (caps io))\n" + "    (block entry ((x val))\n" + "      (ret x)))\n" + "  (func cap_caller ((a val)) -> (val)\n" + "    (attrs (effects trap) (caps))\n" + "    (block entry ((a val))\n" + "      (= (r val) (call (sym cap_callee) a))\n" + "      (ret r))))\n");
  const capP = xaAirParseStr(capSrc);
  const capO = (al_truthy(xaAirErrP(capP)) ? capP : xaAirOptHMod(tail(capP)));
  const fnCapRej = (al_truthy(xaAirErrP(capO)) ? null : xaAirOptStFindFn(tail(capO), "cap_caller"));
  const effSrc = ("(air-module unpriv_eff_test\n" + "  (func f ((a val) (b val)) -> (val)\n" + "    (attrs (effects read write alloc move hp trap div) (caps))\n" + "    (block entry ((a val) (b val))\n" + "      (= (p val) (call.rt (sym rt_b_cons) a b) (eff read))\n" + "      (ret p))))\n");
  const effP = xaAirParseStr(effSrc);
  const effO = (al_truthy(xaAirErrP(effP)) ? effP : xaAirOptLMod(tail(effP)));
  const effV = (al_truthy(xaAirErrP(effO)) ? [null, null] : xaAirVerifyMod(tail(effO)));
  const fnEffUnpriv = (al_truthy(xaAirErrP(effO)) ? null : xaAirOptStFindFn(tail(effO), "f"));
  const checks = [
    xaAirOptStCheck(xaAirOptStDceVectorP(), "dce-vector-reuse"),
    xaAirOptStCheck(xaAirOptStOpShortcutsP(), "op-shortcuts-match-metadata"),
    xaAirOptStCheck(xaAirOptStGvnPrecomputedComplementP(), "h-gvn-precomputed-complement"),
    xaAirOptStCheck(xaAirOptStFdChainP(), "l-fuse-diamond-chain"),
    xaAirOptStCheck(al_bool((!(head(hver) === null))), "h-verify"),
    xaAirOptStCheck((al_bool((!(fnHf === null))) && al_bool((xaAirOptStCountOp(fnHf, "h.check") === 0n))), "h-check-elided"),
    xaAirOptStCheck((al_bool((!(fnHf === null))) && al_bool((al_len(xaAirFnBlocks(fnHf)) === 3n))), "h-dead-blk-pruned"),
    xaAirOptStCheck(((!(fxInst === null)) ? xaAirVHasFactP(xaAirInstFacts(fxInst), "fix") : null), "h-fact-fix"),
    xaAirOptStCheck(((!(consInst === null)) ? xaAirOptListHasEqP(xaAirInstFacts(consInst), ["kind", "pair"]) : null), "h-fact-pair"),
    xaAirOptStCheck(((!(vecInst === null)) ? xaAirOptListHasEqP(xaAirInstFacts(vecInst), ["kind", "vec"]) : null), "h-fact-vec"),
    xaAirOptStCheck((al_bool((!(fnHn === null))) && al_bool((xaAirOptStCountOp(fnHn, "h.check") === 1n))), "h-no-hoist-refine"),
    xaAirOptStCheck(((!(fnHc === null)) ? xaAirOptStHasConstIP(fnHc, -1152921504606846976n) : null), "h-fx-wrap-fold"),
    xaAirOptStCheck((al_bool((!(fnHc === null))) && al_bool((xaAirOptStCountOp(fnHc, "h.add") === 1n))), "h-bigint-kept"),
    xaAirOptStCheck((al_bool((!(fnHc === null))) && al_bool((al_len(xaAirFnBlocks(fnHc)) === 2n))), "h-br-folded"),
    xaAirOptStCheck((al_bool((!(fnHk === null))) && al_bool((al_len(xaAirFnBlocks(fnHk)) === 3n))), "h-catch-kept"),
    xaAirOptStCheck((
      (!(fnCl === null))
        ? (al_truthy(clHndChkKept) ? al_bool((xaAirOptStCountOp(fnCl, "h.check") === 2n)) : null)
        : null
    ), "h-catch-no-leak"),
    xaAirOptStCheck((
      (!(fnVs === null))
        ? (
          (xaAirOptStCountOp(fnVs, "h.is") === 1n)
            ? (
              (xaAirOptHFactsDisjointP([["kind", "vec"]], "raw-f64-struct") === null)
                ? (
                  al_truthy(xaAirOptHFactsSatisfyP([["kind", "raw-f64-struct"]], "vec"))
                    ? (
                      al_truthy(xaAirOptHFactsSatisfyP(refinedFlist, "raw-f64-struct"))
                        ? xaAirOptHFactsDisjointP(refinedFlist, "raw-i64-struct")
                        : null
                    )
                    : null
                )
                : null
            )
            : null
        )
        : null
    ), "h-vec-subkind-sym"),
    xaAirOptStCheck((
      (!(fnEq === null))
        ? (
          (!(eqInsts === null))
            ? (
              (xaAirOptStCountOp(fnEq, "h.eq") === 2n)
                ? xaAirOptStAllHeqTrueP(eqInsts, 0n, al_len(eqInsts))
                : null
            )
            : null
        )
        : null
    ), "h-eq-t-sym-fold"),
    xaAirOptStCheck(al_bool((!(head(lver) === null))), "l-verify"),
    xaAirOptStCheck((al_bool((!(fnLs === null))) && al_bool((xaAirOptStCountOp(fnLs, "l.mul") === 0n))), "l-sr-mul-to-shl"),
    xaAirOptStCheck((al_bool((!(fnLs === null))) && al_bool((xaAirOptStCountOp(fnLs, "l.shl") === 1n))), "l-sr-shl-emitted"),
    xaAirOptStCheck((
      al_bool((!(fnLs === null))) &&
      al_bool((xaAirOptStCountAttr(fnLs, "l.fix.word", "tag0", true) === 1n))
    ), "l-tag0-fixword"),
    xaAirOptStCheck((al_bool((!(fnLs === null))) && al_bool((xaAirOptStCountOp(fnLs, "l.val.bits") === 1n))), "l-roundtrip-valbits"),
    xaAirOptStCheck((al_bool((!(fnLs === null))) && al_bool((xaAirOptStCountOp(fnLs, "l.fix.word") === 1n))), "l-roundtrip-fixword"),
    xaAirOptStCheck((al_bool((!(fnLs === null))) && al_bool((al_len(xaAirFnBlocks(fnLs)) === 1n))), "l-jump-thread-prune"),
    xaAirOptStCheck((al_bool((!(fnLs === null))) && al_bool(((xaAirFnEffects(fnLs) & 32n) === 0n))), "l-fix-effects"),
    xaAirOptStCheck((
      al_bool((!(fnLc === null))) &&
      al_bool((xaAirOptStCountAttr(fnLc, "l.alloc", "alloc-batch-total", 48n) === 1n))
    ), "l-coalesce-leader"),
    xaAirOptStCheck((
      al_bool((!(fnLc === null))) &&
      al_bool((xaAirOptStCountAttr(fnLc, "l.alloc", "alloc-batch-member", true) === 1n))
    ), "l-coalesce-member"),
    xaAirOptStCheck((
      al_bool((!(fnLb === null))) &&
      al_bool((xaAirOptStCountAttr(fnLb, "l.alloc", "alloc-batch-member", true) === 0n))
    ), "l-coalesce-barrier"),
    xaAirOptStCheck((
      al_bool((!(fnLvc === null))) &&
      (
        al_bool((xaAirOptStCountOp(fnLvc, "l.val.bits") === 0n)) &&
        (
          al_bool((xaAirOptStCountOp(fnLvc, "l.mul") === 0n)) &&
          al_bool((xaAirOptStCountOp(fnLvc, "l.add") === 0n))
        )
      )
    ), "l-valbits-const-fold"),
    xaAirOptStCheck((al_bool((!(shlLvc === null))) && al_equal(nth(1n, xaAirInstArgs(shlLvc)), [sym("imm-i"), 6n])), "l-valbits-const-shl6"),
    xaAirOptStCheck((
      al_bool((!(fnLms === null))) &&
      (
        al_bool((xaAirOptStCountOp(fnLms, "l.and") === 1n)) &&
        (
          al_equal(nth(1n, xaAirInstArgs(xaAirOptStFindInst(fnLms, "l.shr"))), [sym("var"), "n"]) &&
          al_equal(nth(1n, xaAirInstArgs(xaAirOptStFindInst(fnLms, "l.sar"))), [sym("var"), "n"])
        )
      )
    ), "l-bypass-mod64-shift-count-only"),
    xaAirOptStCheck((al_bool((!(fnLvc === null))) && al_bool((al_len(xaAirFnBlocks(fnLvc)) === 1n))), "l-valbits-nil-prune"),
    xaAirOptStCheck((al_bool((!(fnSum2 === null))) && al_bool((xaAirOptStCountOp(fnSum2, "l.val.bits") === 2n))), "e2e-sum2-const-valbits"),
    xaAirOptStCheck((
      al_bool((!(fnLud === null))) &&
      (
        al_bool((xaAirOptStCountOp(fnLud, "l.udiv") === 2n)) &&
        (
          al_bool((xaAirOptStCountOp(fnLud, "l.urem") === 0n)) &&
          (
            al_bool((xaAirOptStCountOp(fnLud, "l.umulh") === 2n)) &&
            al_bool((xaAirOptStCountOp(fnLud, "l.and") === 1n))
          )
        )
      )
    ), "l-udivrem-sr"),
    xaAirOptStCheck((
      al_bool((!(fnCbr === null))) &&
      (
        al_bool((xaAirOptStCountOp(fnCbr, "l.select") === 0n)) &&
        al_bool((xaAirOptStCountOp(fnCbr, "l.val.bits") === 0n))
      )
    ), "l-cbr-select-elim"),
    xaAirOptStCheck((al_bool((!(fnCbk === null))) && al_bool((xaAirOptStCountOp(fnCbk, "l.select") === 1n))), "l-cbr-keep-multi-use"),
    xaAirOptStCheck(xaAirOptStCallSpecializationP(), "h-known-call-specialization"),
    xaAirOptStCheck((
      al_bool((!(fnInlc === null))) &&
      (
        al_bool((xaAirOptStCountOp(fnInlc, "call") === 1n)) &&
        (
          al_bool((al_len(xaAirFnBlocks(fnInlc)) >= 5n)) &&
          al_bool((xaAirOptStCountOp(fnInlc, "h.fx.add") === 1n))
        )
      )
    ), "h-inline-leaf-multiblk"),
    xaAirOptStCheck((al_bool((!(fnInlrj === null))) && al_bool((xaAirOptStCountOp(fnInlrj, "call") === 2n))), "h-inline-reject-loop-mv"),
    xaAirOptStCheck((al_bool((!(fnFxshr === null))) && al_bool((xaAirOptStCountOp(fnFxshr, "h.check") === 1n))), "h-fxshr-add-fix"),
    xaAirOptStCheck((al_bool((!(fnInls === null))) && al_bool((xaAirOptStCountOp(fnInls, "call") === 1n))), "h-inline-no-self"),
    xaAirOptStCheck((al_bool((!(fnInlio === null))) && al_bool((xaAirOptStCountOp(fnInlio, "call") === 0n))), "h-inline-caps-ok"),
    xaAirOptStCheck((al_bool((!(fnCapRej === null))) && al_bool((xaAirOptStCountOp(fnCapRej, "call") === 1n))), "h-inline-caps-reject"),
    xaAirOptStCheck((al_bool((!(fnRtf === null))) && al_bool((xaAirOptStCountOp(fnRtf, "h.check") === 0n))), "h-rt-proven-facts"),
    xaAirOptStCheck((
      al_bool((!(fnLtg === null))) &&
      (
        al_bool((xaAirOptStCountOp(fnLtg, "l.and") === 0n)) &&
        al_bool((al_len(xaAirFnBlocks(fnLtg)) === 1n))
      )
    ), "l-tag-valbits-and7"),
    xaAirOptStCheck((al_bool((!(fnLff === null))) && al_bool((xaAirOptStCountOp(fnLff, "l.load") === 0n))), "l-f64-box-fwd"),
    xaAirOptStCheck((al_bool((!(fnLfb === null))) && al_bool((xaAirOptStCountOp(fnLfb, "l.load") === 1n))), "l-f64-box-barrier"),
    xaAirOptStCheck((
      al_bool((!(fnLss === null))) &&
      (
        al_bool((xaAirOptStCountOp(fnLss, "l.sar") === 1n)) &&
        al_bool((xaAirOptStCountOp(fnLss, "l.shl") === 1n))
      )
    ), "l-sar-shl-61"),
    xaAirOptStCheck((
      al_bool((!(fnLsd === null))) &&
      (
        al_bool((xaAirOptStCountOp(fnLsd, "l.sdiv") === 0n)) &&
        (
          al_bool((xaAirOptStCountOp(fnLsd, "l.srem") === 0n)) &&
          (
            al_bool((xaAirOptStCountOp(fnLsd, "l.mulh") === 3n)) &&
            al_bool((xaAirOptStCountOp(fnLsd, "l.and") === 0n))
          )
        )
      )
    ), "l-sdivrem-sr-tag0"),
    xaAirOptStCheck((
      al_bool((!(fnLas === null))) &&
      (
        al_bool((xaAirOptStCountOp(fnLas, "l.add") === 3n)) &&
        al_bool((xaAirOptStCountOp(fnLas, "l.sub") === 1n))
      )
    ), "l-add-sub-reassoc"),
    xaAirOptStCheck((
      al_bool((!(fnLtc === null))) &&
      (
        al_bool((xaAirOptStCountOp(fnLtc, "l.val.bits") === 1n)) &&
        al_bool((xaAirOptStCountOp(fnLtc, "l.and") === 1n))
      )
    ), "l-tag-cse-at-join"),
    xaAirOptStCheck((al_truthy(fnGvh) ? al_bool((xaAirOptStCountOp(fnGvh, "h.car") === 1n)) : null), "h-gvn-diamond"),
    xaAirOptStCheck((
      al_truthy(fnGvf)
        ? (
          al_bool((xaAirOptStCountOp(fnGvf, "h.is") === 1n)) &&
          al_bool((xaAirOptStCountOp(fnGvf, "h.eq") === 1n))
        )
        : null
    ), "h-gvn-false-edge"),
    xaAirOptStCheck((
      al_truthy(fnGvg)
        ? (
          al_bool((xaAirOptStCountOp(fnGvg, "l.ult") === 1n)) &&
          al_bool((xaAirFnBlkidx(fnGvg).get("wrong") === null))
        )
        : null
    ), "l-gvn-both-bounds-edges"),
    xaAirOptStCheck((al_truthy(fnGvs) ? al_bool((xaAirOptStCountOp(fnGvs, "l.load") === 2n)) : null), "l-gvn-mutable-load"),
    xaAirOptStCheck((al_truthy(fnGva) ? al_bool((xaAirOptStCountOp(fnGva, "l.val.bits") === 2n)) : null), "l-gvn-safepoint-arm"),
    xaAirOptStCheck((al_truthy(fnGvi) ? al_bool((xaAirOptStCountOp(fnGvi, "l.load.imm") === 1n)) : null), "l-gvn-immutable-load"),
    xaAirOptStCheck((
      al_truthy(fnJtj)
        ? (
          al_equal(xaAirOptStJumpTarget(fnJtj, "notp"), "empty") &&
          al_bool((xaAirOptStCountOp(fnJtj, "h.null?") === 1n))
        )
        : null
    ), "h-jt-decided-nil-edge"),
    xaAirOptStCheck((al_truthy(fnJtloop) ? al_equal(xaAirOptStJumpTarget(fnJtloop, "body"), "head") : null), "h-jt-unannotated-loop"),
    xaAirOptStCheck((al_truthy(fnCcc) ? al_bool((xaAirOptStCountAttr(fnCcc, "h.car", "k0", "pair") === 1n)) : null), "h-cdr-non-nil-pair-src"),
    xaAirOptStCheck((al_truthy(fnEqf) ? al_bool((xaAirOptStCountAttr(fnEqf, "h.car", "k0", "pair") === 1n)) : null), "h-eq-edge-shares-facts"),
    xaAirOptStCheck((al_truthy(fnGvv) ? al_bool((xaAirOptStCountOp(fnGvv, "l.load") === 1n)) : null), "l-gvn-val-base-load"),
    xaAirOptStCheck((
      al_truthy(fnJtl)
        ? (
          al_bool((xaAirFnBlkidx(fnJtl).get("j") === null)) &&
          al_bool((xaAirOptStCountOp(fnJtl, "l.eq") === 2n))
        )
        : null
    ), "l-jt-paramless-join"),
    xaAirOptStCheck((al_truthy(fnCrt) ? al_bool((xaAirOptStCountOp(fnCrt, "h.cdr") === 1n)) : null), "h-caret-ssa-names"),
    xaAirOptStCheck(xaAirOptStJtBigintP(), "jt-bigint-words"),
    xaAirOptStCheck(xaAirOptStJtFixWordP(), "jt-fix-word-masks"),
    xaAirOptStCheck(xaAirOptStJtNarrowP(), "jt-narrow-int-no-fold"),
    xaAirOptStCheck(xaAirOptStJtWideJoinP(), "jt-wide-join-region-walk"),
    xaAirOptStCheck(xaAirOptStJtMergeUseP(), "jt-merge-use-not-threaded"),
    xaAirOptStCheck(xaAirOptStRefoldE2eP(), "h-refold-single-pred-kind"),
    xaAirOptStCheck(xaAirOptStJtEntryOtherP(), "jt-entry-other-not-threaded"),
    xaAirOptStCheck(xaAirOptStRefoldCascadeP(), "h-refold-cascade-fixpoint"),
    xaAirOptStCheck(xaAirOptStRefoldRepeatP(), "h-refold-repeat-after-cfold"),
    xaAirOptStCheck(xaAirOptStFactsDeadEdgeP(), "h-facts-dead-edge-joins"),
    xaAirOptStCheck((
      al_truthy(fnZb)
        ? (
          al_bool((xaAirOptStCountOp(fnZb, "l.zext") === 0n)) &&
          al_bool((xaAirOptStCountOp(fnZb, "l.eq") === 0n))
        )
        : null
    ), "l-zext-b1-cmp"),
    xaAirOptStCheck((
      al_truthy(fnInvp)
        ? al_bool((xaListLen(xaAirBlkParams(al_vec_ref(xaAirFnBlocks(fnInvp), 1n))) === 1n))
        : null
    ), "l-inv-bparam-elim"),
    xaAirOptStCheck((al_truthy(fnMch) ? al_bool((al_len(xaAirFnBlocks(fnMch)) === 1n)) : null), "l-merge-chain-1blk"),
    xaAirOptStCheck((al_truthy(fnMcs) ? al_bool((!(xaAirFnBlkidx(fnMcs).get("cold_dst") === null))) : null), "l-merge-cold-kept"),
    xaAirOptStCheck((al_truthy(lenofLd) ? xaAirOptListHasEqP(xaAirInstFacts(lenofLd), ["len-of", "x"]) : null), "l-sc-lenof-renamed"),
    xaAirOptStCheck(xaAirOptStLongChainP(), "l-sc-chain68"),
    xaAirOptStCheck(xaAirOptStW8OptP(), "w8-h-jt-pre-nan-l-fuse-dia"),
    xaAirOptStCheck(xaAirOptStW8FdGatesP(), "w8-l-fuse-dia-safety-gates"),
    xaAirOptStCheck(al_bool((!(head(e2eHv) === null))), "e2e-h-verify"),
    xaAirOptStCheck(al_bool((!(head(e2eLv) === null))), "e2e-l-verify"),
    xaAirOptStCheck((
      al_bool((!(head(effV) === null))) &&
      (al_bool((!(fnEffUnpriv === null))) && al_bool((xaAirFnEffects(fnEffUnpriv) === 127n)))
    ), "l-unpriv-callrt-no-eff-forge"),
    xaAirOptStCheck((() => {
      const er = xaAirOptBlksRpoOpt([], null, null);
      return (al_bool((head(er) === null)) && al_bool((xaAirOptRnCount(tail(er)) === 0n)));
    })(), "rpo-empty-blocks"),
    xaAirOptStCheck(xaAirOptStHcaseKeptP(), "h-l-hcase-targets-kept")
  ];
  const fails = xaAirOptStCollectFails(checks, null);
  if ((fails === null)) {
    return [true, "xa-air-opt-selftest", xaListLen(checks)];
  } else {
    return [null, "xa-air-opt-selftest", fails];
  }
}

/** Self-test: both AIR-H and AIR-L optimizers preserve h.case arm target blocks and stay verifier-clean. */
// local
function xaAirOptStHcaseKeptP(): unknown {
  const src = "(air-module st_hcase (func f ((x val)) -> (val) (attrs (effects trap) (caps)) (block entry ((x val)) (= (r val) (h.case x (foo (b1)) (default (b2)))) (ret r)) (block b1 () (ret x)) (block b2 () (ret x))))";
  const pr = xaAirParseStr(src);
  const ho = (al_truthy(xaAirErrP(pr)) ? pr : xaAirOptHMod(tail(pr)));
  const hv = (al_truthy(xaAirErrP(ho)) ? [null, null] : xaAirVerifyMod(tail(ho)));
  const hfn = (al_truthy(xaAirErrP(ho)) ? null : xaAirOptStFindFn(tail(ho), "f"));
  const lo = (al_truthy(xaAirErrP(pr)) ? pr : xaAirOptLMod(tail(pr)));
  const lv = (al_truthy(xaAirErrP(lo)) ? [null, null] : xaAirVerifyMod(tail(lo)));
  const lfn = (al_truthy(xaAirErrP(lo)) ? null : xaAirOptStFindFn(tail(lo), "f"));
  return (
    al_bool((!(head(hv) === null))) &&
    (
      al_bool((!(hfn === null))) &&
      (
        al_bool((al_len(xaAirFnBlocks(hfn)) === 3n)) &&
        (
          al_bool((!(head(lv) === null))) &&
          (al_bool((!(lfn === null))) && al_bool((al_len(xaAirFnBlocks(lfn)) === 3n)))
        )
      )
    )
  );
}

/**
 * Tests AIR-H fixnum-cmp complement + passthrough threading + first-inst read-only PRE, NaN safety for non-fixnum
 * comparisons, and AIR-L consecutive same-condition diamond fusion (all verified by xa-air-verify-mod).
 */
export function xaAirOptStW8OptP(): unknown {
  const hsrc = ("(air-module w8_h\n" + "  (func jt_pre ((s val ((kind string))) (i0 val (fix)) (n val (fix))) -> (val)\n" + "    (attrs (effects read trap))\n" + "    (block entry ((s val ((kind string))) (i0 val (fix)) (n val (fix)))\n" + "      (= (c1 b1) (h.lt i0 n))\n" + "      (br c1 and_2 els_1))\n" + "    (block and_2 ()\n" + "      (= (v2 val) (h.str.byte s i0))\n" + "      (= (v3 val) (h.const (i 59)))\n" + "      (= (c4 b1) (h.num.eq v2 v3))\n" + "      (br c4 thn_0 els_1))\n" + "    (block thn_0 ()\n" + "      (= (v5 val) (h.const (i 1)))\n" + "      (= (r5 val) (h.fx.add i0 v5))\n" + "      (jump ifj_3 r5))\n" + "    (block els_1 ()\n" + "      (jump ifj_3 i0))\n" + "    (block ifj_3 ((mr val))\n" + "      (= (c7 b1) (h.ge mr n))\n" + "      (br c7 thn_4 els_5))\n" + "    (block thn_4 ()\n" + "      (= (z val) (h.const (i 0)))\n" + "      (ret z))\n" + "    (block els_5 ()\n" + "      (= (v9 val) (h.str.byte s mr))\n" + "      (ret v9)))\n" + "  (func lift_chain ((flag b1) (x val (fix)) (y val (fix)) (n val (fix))) -> (val)\n" + "    (attrs (effects trap))\n" + "    (block entry ((flag b1) (x val (fix)) (y val (fix)) (n val (fix)))\n" + "      (br flag e1 p3))\n" + "    (block p3 () (jump b2 y))\n" + "    (block e1 ()\n" + "      (= (c0 b1) (h.lt x n))\n" + "      (br c0 p1 p2))\n" + "    (block p1 () (jump b x))\n" + "    (block p2 () (jump b y))\n" + "    (block b ((mr val))\n" + "      (= (cb b1) (h.ge mr n))\n" + "      (br cb (b2 mr) s))\n" + "    (block s () (ret mr))\n" + "    (block b2 ((k val))\n" + "      (= (c2 b1) (h.lt k n))\n" + "      (br c2 t2 (o2 k)))\n" + "    (block t2 () (ret x))\n" + "    (block o2 ((r val)) (ret r)))\n" + "  (func nan_safe ((a val) (b val)) -> (val)\n" + "    (attrs (effects trap))\n" + "    (block entry ((a val) (b val))\n" + "      (= (c1 b1) (h.lt a b))\n" + "      (br c1 t1 f1))\n" + "    (block t1 ()\n" + "      (= (r1 val) (h.const (i 1)))\n" + "      (ret r1))\n" + "    (block f1 ()\n" + "      (= (c2 b1) (h.ge a b))\n" + "      (br c2 t2 f2))\n" + "    (block t2 ()\n" + "      (= (r2 val) (h.const (i 2)))\n" + "      (ret r2))\n" + "    (block f2 ()\n" + "      (= (r3 val) (h.const (i 3)))\n" + "      (ret r3))))");
  const hp = xaAirParseStr(hsrc);
  const ho = (al_truthy(xaAirErrP(hp)) ? hp : xaAirOptHModOpts(tail(hp), true));
  const hv = (al_truthy(xaAirErrP(ho)) ? [null, null] : xaAirVerifyMod(tail(ho)));
  const fPre = (al_truthy(xaAirErrP(ho)) ? null : xaAirOptStFindFn(tail(ho), "jt_pre"));
  const fNan = (al_truthy(xaAirErrP(ho)) ? null : xaAirOptStFindFn(tail(ho), "nan_safe"));
  const lsrc = ("(air-module w8_l\n" + "  (func fuse_dia ((x val) (k i64)) -> (val)\n" + "    (attrs (effects read))\n" + "    (block entry ((x val) (k i64))\n" + "      (= (c1 b1) (l.eq k (i 104)))\n" + "      (br c1 h1 c1b))\n" + "    (block h1 ()\n" + "      (= (a1 val) (l.load (type val) x (i 19)))\n" + "      (jump j1 a1))\n" + "    (block c1b () (attrs cold)\n" + "      (= (b1 val) (l.load (type val) x (i 11)))\n" + "      (jump j1 b1))\n" + "    (block j1 ((p1 val))\n" + "      (= (k2 val) (h.const (i 2)))\n" + "      (= (c2 b1) (l.eq k (i 104)))\n" + "      (br c2 h2 c2b))\n" + "    (block h2 ()\n" + "      (= (a2 val) (l.load (type val) x (i 27)))\n" + "      (jump j2 a2))\n" + "    (block c2b () (attrs cold)\n" + "      (= (b2 val) (l.load (type val) k2 (i 0)))\n" + "      (jump j2 b2))\n" + "    (block j2 ((p2 val))\n" + "      (ret p1))))");
  const lp = xaAirParseStr(lsrc);
  const lo = (al_truthy(xaAirErrP(lp)) ? lp : xaAirOptLMod(tail(lp)));
  const lv = (al_truthy(xaAirErrP(lo)) ? [null, null] : xaAirVerifyMod(tail(lo)));
  const fFd = (al_truthy(xaAirErrP(lo)) ? null : xaAirOptStFindFn(tail(lo), "fuse_dia"));
  return (
    al_bool((!(hv === null))) &&
    (
      al_bool((!(head(hv) === null))) &&
      (
        al_bool((!(fPre === null))) &&
        (
          al_bool((xaAirFnBlkidx(fPre).get("els_1") === null)) &&
          (
            al_bool((xaListLen(xaAirBlkParams(al_vec_ref(xaAirFnBlocks(fPre), xaAirFnBlkidx(fPre).get("els_5")))) === 2n)) &&
            (
              al_bool((!(fNan === null))) &&
              (
                al_bool((xaAirOptStCountOp(fNan, "h.lt") === 1n)) &&
                (
                  al_bool((xaAirOptStCountOp(fNan, "h.ge") === 1n)) &&
                  (
                    al_bool((!(lv === null))) &&
                    (
                      al_bool((!(head(lv) === null))) &&
                      (
                        al_bool((!(fFd === null))) &&
                        (
                          al_bool((xaAirFnBlkidx(fFd).get("j1") === null)) &&
                          al_bool((xaAirOptStCountOp(fFd, "l.eq") === 1n))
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
  );
}

/**
 * Regression gate for AIR-L diamond fusion safety: every join parameter that is `ptr`-typed or carries a
 * non-droppable fact (`unique`, `young`), every arm that kills carried values (`h.arena.exit`, consuming
 * reuse), and every arm whose leading instruction is pinned (`h.refine`) must block fusion, keeping `j1`
 * alive and `xa-air-verify-mod` clean after `xa-air-opt-l-mod`.
 */
export function xaAirOptStW8FdGatesP(): unknown {
  const src = ("(air-module w8_fd_gates\n" + "  (func fd_arena ((x val) (y val) (k i64)) -> (val)\n" + "    (attrs (effects read write alloc move hp trap div))\n" + "    (block entry ((x val) (y val) (k i64))\n" + "      (h.arena.enter)\n" + "      (= (c1 b1) (l.eq k (i 104)))\n" + "      (br c1 h1 c1b))\n" + "    (block h1 ()\n" + "      (= (a1 val) (call.rt (sym rt_b_cons) x y))\n" + "      (jump j1 a1))\n" + "    (block c1b ()\n" + "      (= (b1 val) (call.rt (sym rt_b_cons) y x))\n" + "      (jump j1 b1))\n" + "    (block j1 ((p1 val))\n" + "      (= (k2 val) (h.const (i 2)))\n" + "      (= (c2 b1) (l.eq k (i 104)))\n" + "      (br c2 h2 c2b))\n" + "    (block h2 ()\n" + "      (= (v1 val) (l.load (type val) p1 (i 7)))\n" + "      (= (r1 val) (h.arena.exit v1))\n" + "      (jump j2 r1))\n" + "    (block c2b ()\n" + "      (= (v2 val) (l.load (type val) p1 (i 15)))\n" + "      (= (r2 val) (h.arena.exit k2))\n" + "      (jump j2 r2))\n" + "    (block j2 ((p2 val))\n" + "      (ret p2)))\n" + "  (func fd_ptr ((x val) (y val) (k i64)) -> (val)\n" + "    (attrs (effects read write alloc move hp trap div))\n" + "    (block entry ((x val) (y val) (k i64))\n" + "      (= (c1 b1) (l.eq k (i 104)))\n" + "      (br c1 h1 c1b))\n" + "    (block h1 ()\n" + "      (= (a1 ptr) (l.addr x))\n" + "      (jump j1 a1))\n" + "    (block c1b ()\n" + "      (= (b1 ptr) (l.addr y))\n" + "      (jump j1 b1))\n" + "    (block j1 ((p1 ptr))\n" + "      (= (k2 val) (h.const (i 2)))\n" + "      (= (c2 b1) (l.eq k (i 104)))\n" + "      (br c2 h2 c2b))\n" + "    (block h2 ()\n" + "      (= (v1 val) (l.load (type val) p1 (i 8)))\n" + "      (= (r1 val) (call.rt (sym rt_b_cons) v1 x))\n" + "      (jump j2 r1))\n" + "    (block c2b ()\n" + "      (= (v2 val) (l.load (type val) p1 (i 8)))\n" + "      (= (r2 val) (call.rt (sym rt_b_cons) v2 k2))\n" + "      (jump j2 r2))\n" + "    (block j2 ((p2 val))\n" + "      (ret p2)))\n" + "  (func fd_unique ((x val) (idx val (fix)) (k i64)) -> (val)\n" + "    (attrs (effects read write alloc move hp trap div))\n" + "    (block entry ((x val) (idx val (fix)) (k i64))\n" + "      (= (c1 b1) (l.eq k (i 104)))\n" + "      (br c1 h1 c1b))\n" + "    (block h1 ()\n" + "      (= (p0 ptr) (l.alloc (i 32) (i 8296)))\n" + "      (l.store (type i64) p0 (i 8) (i 2))\n" + "      (l.store (type val) p0 (i 16) x)\n" + "      (l.store (type val) p0 (i 24) x)\n" + "      (= (a1 val) (l.tag p0 (i 5)) (facts unique))\n" + "      (jump j1 a1))\n" + "    (block c1b ()\n" + "      (= (p0b ptr) (l.alloc (i 32) (i 8296)))\n" + "      (l.store (type i64) p0b (i 8) (i 2))\n" + "      (l.store (type val) p0b (i 16) x)\n" + "      (l.store (type val) p0b (i 24) idx)\n" + "      (= (b1 val) (l.tag p0b (i 5)) (facts unique))\n" + "      (jump j1 b1))\n" + "    (block j1 ((p1 val (unique)))\n" + "      (= (k2 val) (h.const (i 2)))\n" + "      (= (c2 b1) (l.eq k (i 104)))\n" + "      (br c2 h2 c2b))\n" + "    (block h2 ()\n" + "      (= (r1 val) (call.rt (sym rt_fbip_vec_set) p1 idx x) (reuse t))\n" + "      (jump j2 r1))\n" + "    (block c2b ()\n" + "      (= (r2 val) (l.load (type val) k2 (i 0)))\n" + "      (jump j2 r2))\n" + "    (block j2 ((p2 val))\n" + "      (ret p2)))\n" + "  (func fd_young ((x val) (y val) (k i64)) -> (val)\n" + "    (attrs (effects read write alloc move hp trap div))\n" + "    (block entry ((x val) (y val) (k i64))\n" + "      (= (c1 b1) (l.eq k (i 104)))\n" + "      (br c1 h1 c1b))\n" + "    (block h1 ()\n" + "      (= (p0 ptr) (l.alloc (i 24) (i 6152)))\n" + "      (l.store (type val) p0 (i 8) x)\n" + "      (l.store (type val) p0 (i 16) y)\n" + "      (= (a1 val) (l.tag p0 (i 1)) (facts young))\n" + "      (jump j1 a1))\n" + "    (block c1b ()\n" + "      (= (p0b ptr) (l.alloc (i 24) (i 6152)))\n" + "      (l.store (type val) p0b (i 8) y)\n" + "      (l.store (type val) p0b (i 16) x)\n" + "      (= (b1 val) (l.tag p0b (i 1)) (facts young))\n" + "      (jump j1 b1))\n" + "    (block j1 ((p1 val (young)))\n" + "      (= (k2 val) (h.const (i 2)))\n" + "      (= (c2 b1) (l.eq k (i 104)))\n" + "      (br c2 h2 c2b))\n" + "    (block h2 ()\n" + "      (= (r1 val) (call.rt (sym rt_b_cons) p1 x))\n" + "      (jump j2 r1))\n" + "    (block c2b ()\n" + "      (= (r2 val) (call.rt (sym rt_b_cons) p1 k2))\n" + "      (jump j2 r2))\n" + "    (block j2 ((p2 val))\n" + "      (ret p1)))\n" + "  (func fd_refine ((x val) (y val) (k i64)) -> (val)\n" + "    (attrs (effects read))\n" + "    (block entry ((x val) (y val) (k i64))\n" + "      (= (c1 b1) (l.eq k (i 104)))\n" + "      (br c1 h1 c1b))\n" + "    (block h1 ()\n" + "      (= (a1 val) (l.load (type val) x (i 19)))\n" + "      (jump j1 a1))\n" + "    (block c1b ()\n" + "      (= (b1 val) (l.load (type val) y (i 11)))\n" + "      (jump j1 b1))\n" + "    (block j1 ((p1 val))\n" + "      (= (k2 val) (h.const (i 2)))\n" + "      (= (c2 b1) (l.eq k (i 104)))\n" + "      (br c2 h2 c2b))\n" + "    (block h2 ()\n" + "      (= (r1 val) (h.refine p1 (tag 0)))\n" + "      (jump j2 r1))\n" + "    (block c2b ()\n" + "      (= (r2 val) (l.load (type val) k2 (i 0)))\n" + "      (jump j2 r2))\n" + "    (block j2 ((p2 val))\n" + "      (ret p2))))");
  const pr = xaAirParseStr(src);
  const pv = (al_truthy(xaAirErrP(pr)) ? [null, null] : xaAirVerifyMod(tail(pr)));
  const lo = (al_truthy(xaAirErrP(pr)) ? pr : xaAirOptLMod(tail(pr)));
  const lv = (al_truthy(xaAirErrP(lo)) ? [null, null] : xaAirVerifyMod(tail(lo)));
  const names = ["fd_arena", "fd_ptr", "fd_unique", "fd_young", "fd_refine"];
  return (
    (!(head(pv) === null))
      ? (
        (!al_truthy(xaAirErrP(lo)))
          ? ((!(head(lv) === null)) ? xaAirOptStW8FdJoinsKeptP(tail(lo), names) : null)
          : null
      )
      : null
  );
}

/** Confirms each named function still owns its unfused `j1` join block after the AIR-L pipeline ran. */
export function xaAirOptStW8FdJoinsKeptP(m: unknown, names: unknown): unknown {
  if ((names === null)) {
    return true;
  } else {
    const fn = xaAirOptStFindFn(m, head(names));
    if (((fn === null) || (xaAirFnBlkidx(fn).get("j1") === null))) {
      return null;
    } else {
      return xaAirOptStW8FdJoinsKeptP(m, tail(names));
    }
  }
}

/** Filters a list of self-test check outcomes to collect only non-nil failure names. */
export function xaAirOptStCollectFails(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    return xaAirOptStCollectFails(tail(xs), ((head(xs) === null) ? acc : cons(head(xs), acc)));
  }
}

