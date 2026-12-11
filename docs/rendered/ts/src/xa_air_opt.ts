// [Alien pure view (ts) | 241 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
function mapPut(m: any, k: any, v: any): any { const out = new Map(m); out.set(k, v); return out; }
function mapDel(m: any, k: any): any { const out = new Map(m); out.delete(k); return out; }
function cons<A, B>(a: A, b: B): [A, B] { return [a, b]; }
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x: any): string => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_truthy = (x: any) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x: any): any => (x ? true : null); // Alien predicates return true or null (nil)
const al_or = (a: any, b: any) => (al_truthy(a) ? a : b()); // Alien `or`: first non-nil operand
const al_eq = (a: any, b: any): any => (a === b ? true : null); // eq: identity (numbers by value; returns true or null)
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
  return ((al_vec_ref(fm, 0n)).get(vn) ?? null);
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
    const fl1 = (m1.get(vn) ?? null);
    const fl2 = (m2.get(vn) ?? null);
    if (((fl1 === null) || (fl2 === null))) {
      return xaAirOptFmapInterLoop(tail(keys), m1, m2, acc);
    } else {
      const common = xaAirOptFactsInterLoop(fl1, fl2, null);
      return xaAirOptFmapInterLoop(tail(keys), m1, m2, ((common === null) ? acc : xaAirOptFmapPut(acc, vn, common)));
    }
  }
}

/**
 * Walk two persistent update logs down to their lowest common ancestor (bounded step cap), collecting `l2` keys in a
 * plain list to avoid HAMT allocations on ancestor or tiny-delta joins.
 */
export function xaAirOptLcaWalk(l1: unknown, d1: bigint, l2: unknown, d2: bigint, k1s: XaAirOptStrList, k2s: XaAirOptStrList, steps: bigint): readonly unknown[] {
  if (al_eq(l1, l2)) {
    return [true, l1, d1, k1s, k2s];
  } else if ((steps >= 512n)) {
    return [null, null, 0n, null, null];
  } else if ((d1 > d2)) {
    return xaAirOptLcaWalk(al_vec_ref(l1, 2n), al_wrap((d1 - 1n)), l2, d2, cons(al_vec_ref(l1, 0n), k1s), k2s, al_wrap((steps + 1n)));
  } else if ((d2 > d1)) {
    return xaAirOptLcaWalk(l1, d1, al_vec_ref(l2, 2n), al_wrap((d2 - 1n)), k1s, cons(al_vec_ref(l2, 0n), k2s), al_wrap((steps + 1n)));
  } else {
    return xaAirOptLcaWalk(al_vec_ref(l1, 2n), al_wrap((d1 - 1n)), al_vec_ref(l2, 2n), al_wrap((d2 - 1n)), cons(al_vec_ref(l1, 0n), k1s), cons(al_vec_ref(l2, 0n), k2s), al_wrap((steps + 1n)));
  }
}

/** Linear membership test for tiny LCA delta lists (<= 4 keys), avoiding map allocation on common if/else joins. */
// local
function xaAirOptLcaMemP(k: string, xs: unknown): boolean {
  if ((xs === null)) {
    return null;
  } else if (al_equal(head(xs), k)) {
    return true;
  } else {
    return xaAirOptLcaMemP(k, tail(xs));
  }
}

/** Builds a `!map` membership set from `xs` in place when an LCA delta list exceeds the linear scan threshold. */
// local
/** @unique acc: !map, -> !map */
function xaAirOptLcaToSet(xs: unknown, acc: ReadonlyMap<unknown, unknown>): ReadonlyMap<unknown, unknown> {
  if ((xs === null)) {
    return acc;
  } else {
    return xaAirOptLcaToSet(tail(xs), mapPut(acc, head(xs), true));
  }
}

/** Returns `k2s` unchanged for <= 4 keys (linear scan), else a `!map` set for O(1) lookup. */
// local
function xaAirOptLcaK2(k2s: unknown): unknown {
  const t1 = (pairp(k2s) ? tail(k2s) : null);
  const t2 = (pairp(t1) ? tail(t1) : null);
  const t3 = (pairp(t2) ? tail(t2) : null);
  const t4 = (pairp(t3) ? tail(t3) : null);
  if ((t4 === null)) {
    return k2s;
  } else {
    return xaAirOptLcaToSet(k2s, new Map());
  }
}

/** Membership test against either a tiny delta list or a hash set produced by `xa-air-opt-lca-k2`. */
// local
function xaAirOptLcaHasP(k: string, k2: unknown): boolean {
  if (mapp(k2)) {
    return al_bool(k2.has(k));
  } else {
    return xaAirOptLcaMemP(k, k2);
  }
}

/** Intersects only the delta keys modified since the LCA of two persistent fact-maps. */
/** @unique seen: !map */
export function xaAirOptFmapInterDelta(k1s: XaAirOptStrList, k2: unknown, seen: ReadonlyMap<unknown, unknown>, m1: ReadonlyMap<unknown, unknown>, m2: ReadonlyMap<unknown, unknown>, acc: readonly unknown[]): readonly unknown[] {
  if ((k1s === null)) {
    return acc;
  } else {
    const vn = head(k1s);
    if (((!(al_truthy(xaAirOptLcaHasP(vn, k2)))) || seen.has(vn))) {
      return xaAirOptFmapInterDelta(tail(k1s), k2, seen, m1, m2, acc);
    } else {
      const fl1 = (m1.get(vn) ?? null);
      const fl2 = (m2.get(vn) ?? null);
      if (((fl1 === null) || (fl2 === null))) {
        return xaAirOptFmapInterDelta(tail(k1s), k2, mapPut(seen, vn, true), m1, m2, acc);
      } else {
        const common = xaAirOptFactsInterLoop(fl1, fl2, null);
        const cur = xaAirOptFmapGet(acc, vn);
        if (((common === null) || al_equal(common, cur))) {
          return xaAirOptFmapInterDelta(tail(k1s), k2, mapPut(seen, vn, true), m1, m2, acc);
        } else {
          return xaAirOptFmapInterDelta(tail(k1s), k2, mapPut(seen, vn, true), m1, m2, xaAirOptFmapPut(acc, vn, common));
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
        const lca = xaAirOptLcaWalk(al_vec_ref(fm1, 1n), d1, al_vec_ref(fm2, 1n), d2, null, null, 0n);
        if (al_truthy(nth(0n, lca))) {
          const blog = nth(1n, lca);
          const bd = nth(2n, lca);
          const k1s = nth(3n, lca);
          const k2s = nth(4n, lca);
          if (((k1s === null) && al_eq(blog, al_vec_ref(fm1, 1n)))) {
            return fm1;
          } else if (((k2s === null) && al_eq(blog, al_vec_ref(fm2, 1n)))) {
            return fm2;
          } else if (((k1s === null) || (k2s === null))) {
            if ((blog === null)) {
              return xaAirOptFmapEmpty();
            } else {
              return [al_vec_ref(blog, 1n), blog, bd];
            }
          } else if ((tail(k1s) === null)) {
            const k = head(k1s);
            const base = ((blog === null) ? xaAirOptFmapEmpty() : [al_vec_ref(blog, 1n), blog, bd]);
            if (al_truthy(xaAirOptLcaMemP(k, k2s))) {
              const fl1 = (m1.get(k) ?? null);
              const fl2 = (m2.get(k) ?? null);
              if (((fl1 === null) || (fl2 === null))) {
                return base;
              } else {
                const common = xaAirOptFactsInterLoop(fl1, fl2, null);
                if (((common === null) || al_equal(common, xaAirOptFmapGet(base, k)))) {
                  return base;
                } else {
                  return xaAirOptFmapPut(base, k, common);
                }
              }
            } else {
              return base;
            }
          } else {
            return xaAirOptFmapInterDelta(k1s, xaAirOptLcaK2(k2s), new Map(), m1, m2, ((blog === null) ? xaAirOptFmapEmpty() : [al_vec_ref(blog, 1n), blog, bd]));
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
/** @unique seen: !map */
export function xaAirOptPmapInterDelta(k1s: XaAirOptStrList, k2: unknown, seen: ReadonlyMap<unknown, unknown>, m1: ReadonlyMap<unknown, unknown>, m2: ReadonlyMap<unknown, unknown>, acc: readonly unknown[]): readonly unknown[] {
  if ((k1s === null)) {
    return acc;
  } else {
    const k = head(k1s);
    if (((!(al_truthy(xaAirOptLcaHasP(k, k2)))) || seen.has(k))) {
      return xaAirOptPmapInterDelta(tail(k1s), k2, seen, m1, m2, acc);
    } else {
      const h1 = xaSbGet(k, m1);
      const h2 = xaSbGet(k, m2);
      if (((!(h1 === null)) && (!(h2 === null)) && al_equal(tail(h1), tail(h2)))) {
        return xaAirOptPmapInterDelta(tail(k1s), k2, mapPut(seen, k, true), m1, m2, xaAirOptPmapPut(acc, k, tail(h1)));
      } else {
        return xaAirOptPmapInterDelta(tail(k1s), k2, mapPut(seen, k, true), m1, m2, acc);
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
        const lca = xaAirOptLcaWalk(al_vec_ref(pm1, 1n), d1, al_vec_ref(pm2, 1n), d2, null, null, 0n);
        if (al_truthy(nth(0n, lca))) {
          const blog = nth(1n, lca);
          const bd = nth(2n, lca);
          const k1s = nth(3n, lca);
          const k2s = nth(4n, lca);
          if (((k1s === null) && al_eq(blog, al_vec_ref(pm1, 1n)))) {
            return pm1;
          } else if (((k2s === null) && al_eq(blog, al_vec_ref(pm2, 1n)))) {
            return pm2;
          } else if (((k1s === null) || (k2s === null))) {
            if ((blog === null)) {
              return xaAirOptPmapEmpty();
            } else {
              return [al_vec_ref(blog, 1n), blog, bd];
            }
          } else if ((tail(k1s) === null)) {
            const k = head(k1s);
            const base = ((blog === null) ? xaAirOptPmapEmpty() : [al_vec_ref(blog, 1n), blog, bd]);
            if (al_truthy(xaAirOptLcaMemP(k, k2s))) {
              const v1 = (m1.get(k) ?? null);
              if (al_equal(v1, (m2.get(k) ?? null))) {
                return xaAirOptPmapAdd(base, k, v1);
              } else {
                return base;
              }
            } else {
              return base;
            }
          } else {
            return xaAirOptPmapInterDelta(k1s, xaAirOptLcaK2(k2s), new Map(), m1, m2, ((blog === null) ? xaAirOptPmapEmpty() : [al_vec_ref(blog, 1n), blog, bd]));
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
    const rep = (subst.get(nth(1n, opnd)) ?? null);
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
    const args = xaAirInstArgs(ins);
    const facts = xaAirInstFacts(ins);
    const nargs = xaAirOptSubstOpsIfChanged(args, args, subst);
    const nfacts = (
      (pairp(facts) && al_truthy(xaAirOptSubstFactsNeedP(facts, subst)))
        ? xaAirOptSubstFacts(facts, subst, null)
        : facts
    );
    if ((al_eq(nargs, args) && al_eq(nfacts, facts))) {
      return ins;
    } else {
      const op = xaAirInstOp(ins);
      const keptArgs = (
        ((!(al_eq(args, nargs))) &&
          pairp(nargs) &&
          (al_equal(op, "h.refine") || al_eq(op, sym("h.refine"))) &&
          (!(al_eq(xaAirVOpTag(head(nargs)), sym("var")))))
          ? cons(head(args), tail(nargs))
          : nargs
      );
      return xaAirMkInst(xaAirInstDsts(ins), op, keptArgs, nfacts, xaAirInstSrc(ins), xaAirInstAttrs(ins));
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
export function xaAirOptSubstInstsIfChanged(insts: readonly unknown[], i: bigint, n: bigint, subst: unknown): unknown {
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

/** True when some block parameter carries a `len-of` fact naming a substituted value. */
export function xaAirOptSubstParamsNeedP(ps: unknown, subst: unknown): unknown {
  if ((ps === null)) {
    return null;
  } else if ((pairp(head(ps)) &&
    pairp(tail(head(ps))) &&
    pairp(tail(tail(head(ps)))) &&
    al_truthy(xaAirOptSubstFactsNeedP(nth(2n, head(ps)), subst)))) {
    return true;
  } else {
    return xaAirOptSubstParamsNeedP(tail(ps), subst);
  }
}

/**
 * Block parameters with their `len-of` facts rewritten through subst (the same list when none needs it), so an
 * eliminated or renamed referent never leaves a dangling parameter fact.
 */
export function xaAirOptSubstParams(ps: unknown, subst: unknown): unknown {
  if ((!(al_truthy(xaAirOptSubstParamsNeedP(ps, subst))))) {
    return ps;
  } else {
    return xaAirOptSubstParamsLoop(ps, subst, null);
  }
}

/** Tail-recursive list loop backing xa-air-opt-subst-params. */
export function xaAirOptSubstParamsLoop(ps: unknown, subst: unknown, acc: unknown): unknown {
  if ((ps === null)) {
    return reverse(acc);
  } else {
    const p = head(ps);
    return xaAirOptSubstParamsLoop(tail(ps), subst, cons(
      (
        (pairp(p) && pairp(tail(p)) && pairp(tail(tail(p))))
          ? [nth(0n, p), nth(1n, p), xaAirOptSubstFacts(nth(2n, p), subst, null)]
          : p
      ),
      acc
    ));
  }
}

/**
 * Finalizes deferred copy/elision substitutions across every instruction, terminator and block-parameter `len-of`
 * fact in a block vector.
 */
export function xaAirOptApplySubstBlks(blocks: unknown, b: unknown, nb: unknown, subst: unknown, acc: unknown): unknown {
  if ((b >= nb)) {
    return xaAirListToVec(reverse(acc));
  } else {
    const blk = al_vec_ref(blocks, b);
    const insts = xaAirBlkInsts(blk);
    const term = xaAirBlkTerm(blk);
    const ninsts = xaAirOptSubstInstsIfChanged(insts, 0n, al_len(insts), subst);
    const nterm = xaAirOptSubstTerm(term, subst);
    const params = xaAirBlkParams(blk);
    const nparams = xaAirOptSubstParams(params, subst);
    const nblk = (
      (al_eq(ninsts, insts) && al_eq(nterm, term) && al_eq(nparams, params))
        ? blk
        : xaAirMkBlk(xaAirBlkId(blk), xaAirBlkName(blk), nparams, ninsts, nterm, xaAirBlkAttrs(blk))
    );
    return xaAirOptApplySubstBlks(blocks, al_wrap((b + 1n)), nb, subst, cons(nblk, acc));
  }
}

/** Copies all entries of `src` (key list `ks`) into a fresh unique `!map` `dst`. */
/** @unique dst: !map, -> !map */
export function xaAirCopyToUmap(ks: unknown, src: unknown, dst: ReadonlyMap<unknown, unknown>): ReadonlyMap<unknown, unknown> {
  if ((ks === null)) {
    return dst;
  } else {
    return xaAirCopyToUmap(tail(ks), src, mapPut(dst, head(ks), (src.get(head(ks)) ?? null)));
  }
}

/**
 * Unified in-place `!map` builder for `xa-air-opt-rebuild-blks-loop` and `xa-air-opt-rebuild-vt-loop` (`full-p`:
 * renumber blocks + build `blkidx`, else check `bid == b` and return `(valtbl valord)` or `nil`).
 */
// local
/** @unique valtbl: !map, blkidx: !map */
function xaAirOptRebuildU(blocks: readonly unknown[], b: bigint, nb: bigint, fullP: unknown, blkAcc: unknown, bparams: unknown, curB: bigint, insts: unknown, i: bigint, ni: bigint, dsts: unknown, iop: unknown, ifacts: unknown, valtbl: ReadonlyMap<unknown, unknown>, valordRev: unknown, vid: bigint, blkidx: ReadonlyMap<unknown, unknown>): unknown {
  if (pairp(dsts)) {
    const d = head(dsts);
    return xaAirOptRebuildU(blocks, b, nb, fullP, blkAcc, null, curB, insts, i, ni, tail(dsts), iop, ifacts, mapPut(valtbl, head(d), [vid, head(tail(d)), ifacts, curB, al_wrap((i - 1n)), iop]), cons(head(d), valordRev), al_wrap((vid + 1n)), blkidx);
  } else if (pairp(bparams)) {
    const p = head(bparams);
    return xaAirOptRebuildU(blocks, b, nb, fullP, blkAcc, tail(bparams), curB, insts, i, ni, null, null, null, mapPut(valtbl, head(p), [vid, head(tail(p)), nth(2n, p), curB, -1n, "param"]), cons(head(p), valordRev), al_wrap((vid + 1n)), blkidx);
  } else if ((i < ni)) {
    const ins = al_vec_ref(insts, i);
    const ds = xaAirInstDsts(ins);
    if ((ds === null)) {
      return xaAirOptRebuildU(blocks, b, nb, fullP, blkAcc, null, curB, insts, al_wrap((i + 1n)), ni, null, null, null, valtbl, valordRev, vid, blkidx);
    } else {
      const op = xaAirInstOp(ins);
      const facts = xaAirInstFacts(ins);
      const d0 = head(ds);
      if ((tail(ds) === null)) {
        return xaAirOptRebuildU(blocks, b, nb, fullP, blkAcc, null, curB, insts, al_wrap((i + 1n)), ni, null, null, null, mapPut(valtbl, head(d0), [vid, head(tail(d0)), facts, curB, i, op]), cons(head(d0), valordRev), al_wrap((vid + 1n)), blkidx);
      } else {
        return xaAirOptRebuildU(blocks, b, nb, fullP, blkAcc, null, curB, insts, al_wrap((i + 1n)), ni, ds, op, facts, valtbl, valordRev, vid, blkidx);
      }
    }
  } else if ((b >= nb)) {
    if (al_truthy(fullP)) {
      return [xaAirListToVec(reverse(blkAcc)), valtbl, reverse(valordRev), blkidx];
    } else {
      return [valtbl, reverse(valordRev)];
    }
  } else {
    const blk0 = al_vec_ref(blocks, b);
    const bid = xaAirBlkId(blk0);
    if (((!al_truthy(fullP)) && (!(al_equal(bid, b))))) {
      return null;
    } else {
      const bname = xaAirBlkName(blk0);
      const bps = xaAirBlkParams(blk0);
      const is = xaAirBlkInsts(blk0);
      const nblk = (
        ((!al_truthy(fullP)) || (bid === b))
          ? blk0
          : xaAirMkBlk(b, bname, bps, is, xaAirBlkTerm(blk0), xaAirBlkAttrs(blk0))
      );
      return xaAirOptRebuildU(blocks, al_wrap((b + 1n)), nb, fullP, (al_truthy(fullP) ? cons(nblk, blkAcc) : null), bps, b, is, 0n, al_len(is), null, null, null, valtbl, valordRev, vid, (al_truthy(fullP) ? mapPut(blkidx, bname, b) : blkidx));
    }
  }
}

/** Renumbers blocks contiguously from 0 while rebuilding blkidx, valtbl, and valord. */
export function xaAirOptRebuildBlksLoop(blocks: unknown, b: unknown, nb: unknown, blkAcc: unknown, valtbl: unknown, valordRev: unknown, vid: unknown, blkidx: unknown): unknown {
  return xaAirOptRebuildU(blocks, b, nb, true, blkAcc, null, b, null, 0n, 0n, null, null, null, ((al_len(valtbl) === 0n) ? new Map() : xaAirCopyToUmap(mapKeys(valtbl), valtbl, new Map())), valordRev, vid, ((al_len(blkidx) === 0n) ? new Map() : xaAirCopyToUmap(mapKeys(blkidx), blkidx, new Map())));
}

/** Reconstructs an AIR function record with fresh valtbl, valord, and blkidx after IR rewrites. */
export function xaAirOptRebuildFn(fn: unknown, blocks: unknown): unknown {
  const bi = xaAirOptRebuildU(blocks, 0n, al_len(blocks), true, null, null, 0n, null, 0n, 0n, null, null, null, new Map(), null, 0n, new Map());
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
 * `(valtbl valord)`, or nil as soon as a block's id differs from its index.
 */
export function xaAirOptRebuildVtLoop(blocks: unknown, b: bigint, nb: bigint, valtbl: unknown, valordRev: unknown, vid: bigint): unknown {
  return xaAirOptRebuildU(blocks, b, nb, null, null, null, b, null, 0n, 0n, null, null, null, ((al_len(valtbl) === 0n) ? new Map() : xaAirCopyToUmap(mapKeys(valtbl), valtbl, new Map())), valordRev, vid, new Map());
}

/**
 * xa-air-opt-rebuild-fn for blocks whose `blkidx` (name -> index) is already known, as after pruning: rebuilds only
 * valtbl and valord, falling back to the full rebuild when a block id does not match its position.
 */
export function xaAirOptRebuildFnBi(fn: unknown, blocks: unknown, blkidx: unknown): unknown {
  const vr = xaAirOptRebuildU(blocks, 0n, al_len(blocks), null, null, null, 0n, null, 0n, 0n, null, null, null, new Map(), null, 0n, new Map());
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
    const bid = (al_eq(tag, sym("blk-ref")) ? (blkidx.get(nth(1n, a)) ?? null) : (al_eq(tag, sym("sw-arm")) ? (() => {
      const bref = nth(2n, a);
      if ((pairp(bref) && al_eq(head(bref), sym("blk-ref")))) {
        return (blkidx.get(nth(1n, bref)) ?? null);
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
export function xaAirOptRpoHasHcaseP(rpo: unknown, blocks: readonly unknown[]): boolean {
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

/**
 * True for a packed `f64` / `f32` vector setter routine (in place or copying): it reads only the `f64` payload of its
 * lane value (the third argument) and stores it raw.
 */
export function xaAirOptFsetRtP(rtn: unknown): unknown {
  return (
    al_equal(rtn, "rt_fbip_f64_vec_set") ||
    (
      al_equal(rtn, "rt_b_f64_vec_set") ||
      (
        al_equal(rtn, "rt_fbip_f32_vec_set") ||
        (
          al_equal(rtn, "rt_b_f32_vec_set") ||
          (al_equal(rtn, "rt_ffi_write_f64") || al_equal(rtn, "rt_ffi_write_f32"))
        )
      )
    )
  );
}

/**
 * The set `ok` of value names plus every `val` parameter of a reachable non-entry block that each reachable incoming
 * terminator edge feeds a name of the result: the greatest fixpoint over the reachable parameter graph, so a
 * loop-carried parameter fed only by itself and `ok` names joins it while unreachable blocks and dead cycles never do.
 * `bps` maps block names to parameter lists. A function with an `h.case` or `h.catch.enter` (whose targets take values
 * outside terminator edges) or a `handler` block gets `ok` unchanged.
 */
export function xaAirOptEdgeFedParams(blocks: unknown, nb: unknown, bps: unknown, ok: unknown): unknown {
  if (((nb <= 1n) ||
    al_truthy(xaAirOptEfpBailP(blocks, 0n, nb)) ||
    al_truthy(xaAirOptHasHandlerP(blocks, 0n, nb)))) {
    return ok;
  } else {
    const rpo = xaAirOptRpoDense(blocks, xaAirOptEfpBidx(blocks, 0n, nb, new Map()), null, null);
    const cs = xaAirOptEfpCands(rpo, blocks, ok, new Map());
    if ((al_len(cs) === 0n)) {
      return ok;
    } else {
      const inc = xaAirOptEfpIncoming(rpo, blocks, bps, new Map());
      return xaAirOptEfpMerge(mapKeys(cs), xaAirOptEfpFix(mapKeys(cs), cs, inc, ok, null), ok);
    }
  }
}

/** Block-name to index map over `blocks` from `b` to `nb`. */
// local
function xaAirOptEfpBidx(blocks: unknown, b: unknown, nb: unknown, acc: unknown): unknown {
  if ((b >= nb)) {
    return acc;
  } else {
    return xaAirOptEfpBidx(blocks, al_wrap((b + 1n)), nb, mapPut(acc, xaAirBlkName(al_vec_ref(blocks, b)), b));
  }
}

/** True when a block of `blocks` from `b` holds an `h.case` or `h.catch.enter`. */
// local
function xaAirOptEfpBailP(blocks: unknown, b: unknown, nb: unknown): unknown {
  if ((b >= nb)) {
    return null;
  } else if (al_truthy((() => {
    const ins = xaAirBlkInsts(al_vec_ref(blocks, b));
    return al_or(xaAirOptInstsHasHcaseP(ins, 0n, al_len(ins)), () => xaAirOptEfpCatchP(ins, 0n));
  })())) {
    return true;
  } else {
    return xaAirOptEfpBailP(blocks, al_wrap((b + 1n)), nb);
  }
}

/** True when an instruction of `ins` from `i` is an `h.catch.enter`. */
// local
function xaAirOptEfpCatchP(ins: unknown, i: unknown): unknown {
  if ((i >= al_len(ins))) {
    return null;
  } else if (al_equal(al_str(xaAirInstOp(al_vec_ref(ins, i))), "h.catch.enter")) {
    return true;
  } else {
    return xaAirOptEfpCatchP(ins, al_wrap((i + 1n)));
  }
}

/** The `val` parameters of reachable non-entry blocks in `rpo` not in `ok`, as a set. */
// local
function xaAirOptEfpCands(rpo: unknown, blocks: unknown, ok: unknown, acc: unknown): unknown {
  if ((rpo === null)) {
    return acc;
  } else if ((head(rpo) === 0n)) {
    return xaAirOptEfpCands(tail(rpo), blocks, ok, acc);
  } else {
    return xaAirOptEfpCands(tail(rpo), blocks, ok, xaAirOptEfpCandPs(xaAirBlkParams(al_vec_ref(blocks, head(rpo))), ok, acc));
  }
}

/** xa-air-opt-efp-cands over one parameter list. */
// local
function xaAirOptEfpCandPs(ps: unknown, ok: unknown, acc: unknown): unknown {
  if ((ps === null)) {
    return acc;
  } else if ((al_equal(al_str(nth(1n, head(ps))), "val") && (!(ok.has(nth(0n, head(ps))))))) {
    return xaAirOptEfpCandPs(tail(ps), ok, mapPut(acc, nth(0n, head(ps)), true));
  } else {
    return xaAirOptEfpCandPs(tail(ps), ok, acc);
  }
}

/** Map of each parameter to the operands the terminator edges of reachable blocks `rpo` pass it (`bps`: block parameters). */
// local
function xaAirOptEfpIncoming(rpo: unknown, blocks: unknown, bps: unknown, acc: unknown): unknown {
  if ((rpo === null)) {
    return acc;
  } else {
    const term = xaAirBlkTerm(al_vec_ref(blocks, head(rpo)));
    return xaAirOptEfpIncoming(tail(rpo), blocks, bps, ((term === null) ? acc : xaAirOptEfpOps(xaAirTermArgs(term), bps, acc)));
  }
}

/** Adds the edges of a terminator operand list `ops` (`blk-ref`, also inside `sw-arm`) to the incoming map `acc`. */
// local
function xaAirOptEfpOps(ops: unknown, bps: unknown, acc: unknown): unknown {
  if ((ops === null)) {
    return acc;
  } else {
    const o = head(ops);
    if ((pairp(o) && al_eq(head(o), sym("blk-ref")))) {
      return xaAirOptEfpOps(tail(ops), bps, xaAirOptEfpEdge(nth(2n, o), (bps.get(nth(1n, o)) ?? null), acc));
    } else if ((pairp(o) && al_eq(head(o), sym("sw-arm")))) {
      return xaAirOptEfpOps(cons(nth(2n, o), tail(ops)), bps, acc);
    } else {
      return xaAirOptEfpOps(tail(ops), bps, acc);
    }
  }
}

/**
 * Adds each edge argument of `args` to the incoming operands of its parameter in `ps`; a parameter left without an
 * argument gets a nil operand, which no name matches.
 */
// local
function xaAirOptEfpEdge(args: unknown, ps: unknown, acc: unknown): unknown {
  if ((!pairp(ps))) {
    return acc;
  } else {
    const p = nth(0n, head(ps));
    return xaAirOptEfpEdge((pairp(args) ? tail(args) : null), tail(ps), mapPut(acc, p, cons((pairp(args) ? head(args) : null), (acc.get(p) ?? null))));
  }
}

/** True when every operand of `ops` is a variable named in `ok` or in the candidate set `cs`. */
// local
function xaAirOptEfpAllP(ops: unknown, cs: unknown, ok: unknown): unknown {
  if ((ops === null)) {
    return true;
  } else if ((pairp(head(ops)) &&
    al_eq(head(head(ops)), sym("var")) &&
    (ok.has(nth(1n, head(ops))) || cs.has(nth(1n, head(ops)))))) {
    return xaAirOptEfpAllP(tail(ops), cs, ok);
  } else {
    return null;
  }
}

/**
 * Greatest fixpoint: drops from `cs` each candidate of `ks` without incoming edges or with an incoming operand outside
 * `ok` and `cs`, rescanning until a pass drops nothing (`chg`). Returns the final candidate set.
 */
// local
function xaAirOptEfpFix(ks: unknown, cs: unknown, inc: unknown, ok: unknown, chg: unknown): unknown {
  if ((ks === null)) {
    if (al_truthy(chg)) {
      return xaAirOptEfpFix(mapKeys(cs), cs, inc, ok, null);
    } else {
      return cs;
    }
  } else if (al_truthy((() => {
    const ops = (inc.get(head(ks)) ?? null);
    return (pairp(ops) ? xaAirOptEfpAllP(ops, cs, ok) : null);
  })())) {
    return xaAirOptEfpFix(tail(ks), cs, inc, ok, chg);
  } else {
    return xaAirOptEfpFix(tail(ks), mapDel(cs, head(ks)), inc, ok, true);
  }
}

/** `ok` plus the names of `ks` that the final candidate set `cs` holds. */
// local
function xaAirOptEfpMerge(ks: unknown, cs: unknown, ok: unknown): unknown {
  if ((ks === null)) {
    return ok;
  } else if (cs.has(head(ks))) {
    return xaAirOptEfpMerge(tail(ks), cs, mapPut(ok, head(ks), true));
  } else {
    return xaAirOptEfpMerge(tail(ks), cs, ok);
  }
}

/** Checks in O(B) whether any block carries the "handler" attribute (required for h.catch.enter targets). */
export function xaAirOptHasHandlerP(blocks: unknown, b: unknown, nb: unknown): unknown {
  if ((b >= nb)) {
    return null;
  } else if (al_truthy(xaAirOptTagsHasP(xaAirBlkAttrs(al_vec_ref(blocks, b)), "handler"))) {
    return true;
  } else {
    return xaAirOptHasHandlerP(blocks, al_wrap((b + 1n)), nb);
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
      const bid = (blkidx.get(nth(1n, a)) ?? null);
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
/** @unique m: !map, -> !map */
export function xaAirOptBuildRpoNum(rpo: unknown, idx: unknown, m: ReadonlyMap<unknown, unknown>): ReadonlyMap<unknown, unknown> {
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
    return (rn.get(b) ?? null);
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
    return (succs.get(s) ?? null);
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
export function xaAirOptRpoDense(blocks: unknown, blkidx: unknown, scanInstsP: unknown, succs: unknown): unknown {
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
  const s0 = (succsM.get(0n) ?? null);
  const rpo = xaAirVDfsRpoLoop([cons(0n, s0)], mapPut(new Map(), 0n, true), null, succsM);
  const rpoNum = xaAirOptBuildRpoNum(rpo, 0n, new Map());
  const idom = xaAirVComputeIdomLoop(rpo, predsM, mapPut(new Map(), 0n, 0n), rpoNum);
  return [cfg, rpo, rpoNum, idom];
}

/** Successor-list vector and predecessor map of blocks `b` down to 0 using `!map`, skipping catch scans without handlers. */
/** @unique predsM: !map */
export function xaAirOptPriLoop(blocks: unknown, b: bigint, blkidx: unknown, hasHnd: unknown, succAcc: unknown, predsM: ReadonlyMap<unknown, unknown>): unknown {
  if ((b < 0n)) {
    return cons(xaAirListToVec(succAcc), predsM);
  } else {
    const blk = al_vec_ref(blocks, b);
    const term = xaAirBlkTerm(blk);
    const tedges = ((term === null) ? null : xaAirVTermEdgesLoop(xaAirTermArgs(term), blkidx, null));
    const alledges = (
      al_truthy(hasHnd)
        ? (() => {
          const insts = xaAirBlkInsts(blk);
          const cres = xaAirVCatchEdgesInsts(insts, 0n, xaAirVNinsts(insts), blkidx, null, null);
          if ((cres === null)) {
            return tedges;
          } else {
            return xaAppendFast(tedges, head(cres));
          }
        })()
        : tedges
    );
    const succs = xaAirVEdgesToSuccs(alledges, null);
    return xaAirOptPriLoop(blocks, al_wrap((b - 1n)), blkidx, hasHnd, cons(succs, succAcc), xaAirOptAddPredsU(b, succs, predsM));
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
    const hasHnd = xaAirOptHasHandlerP(blocks, 0n, nb);
    const sp = xaAirOptPriLoop(blocks, al_wrap((nb - 1n)), blkidx, hasHnd, null, new Map());
    const predsM = tail(sp);
    const rpo = xaAirOptRpoDense(blocks, blkidx, hasHnd, head(sp));
    const idom = xaAirOptIdomDense(rpo, predsM, nb, xaAirOptRpoRank(rpo, nb));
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
    const nid = (idMap.get(head(rpo)) ?? null);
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
    const bname = xaAirBlkName(blk0);
    const nblk = (
      (b === nextId)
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
export function xaAirOptInstEffWithInfo(inst: unknown, info: readonly unknown[]): bigint {
  const attrs = xaAirInstAttrs(inst);
  const opEff = xaAirVOpEff(info);
  if ((attrs === null)) {
    return opEff;
  } else {
    return (opEff | tail(xaAirVAttrEffMask(attrs, 0n, null)));
  }
}

/** Computes base and explicit effects; unknown opcodes conservatively have every effect. */
export function xaAirOptInstEffMask(inst: unknown): bigint {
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
export function xaAirOptDceDroppableP(inst: unknown, usesM: XaAirOptUseMap): boolean {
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
        const c0 = (usesM.get(v) ?? null);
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
    const c0 = (usesM.get(v) ?? null);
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
    const c = (usesM.get(v) ?? null);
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
    const insts = xaAirBlkInsts(blk);
    const term = xaAirBlkTerm(blk);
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
        const c = (usesM.get(v) ?? null);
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
 * Fact matching & disjointness helpers shared by AIR-H, GVN and AIR-L.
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

/**
 * Records the branch-condition descriptors the AIR-H fact pass reads from `cond-m`, keyed by each result's SSA name:
 * `h.eq` as `('eq a b)` (its true edge shares the operands' facts), and the raw low-tag chain of the `case` type
 * dispatch, `(l.val.bits x)` as `('bits x-op)` and `(l.and bits 7)` as `('lowtag x-op)`, so a test of that tag folds.
 */
export function xaAirOptHNoteCondSrc(condM: unknown, opstr: unknown, d0: unknown, args: unknown): unknown {
  if ((!(stringp(d0) && pairp(args)))) {
    return condM;
  } else {
    const n = al_len(opstr);
    if (((n === 4n) &&
      al_equal(opstr, "h.eq") &&
      pairp(tail(args)) &&
      (al_eq(xaAirVOpTag(nth(0n, args)), sym("var")) || al_eq(xaAirVOpTag(nth(1n, args)), sym("var"))))) {
      return mapPut(condM, d0, [sym("eq"), nth(0n, args), nth(1n, args)]);
    } else if (((n === 10n) && al_equal(opstr, "l.val.bits") && (tail(args) === null))) {
      return mapPut(condM, d0, [sym("bits"), head(args)]);
    } else if (((n === 5n) && al_equal(opstr, "l.and"))) {
      const vk = xaAirOptLKgfVarImm(args);
      const src = ((pairp(vk) && al_equal(tail(vk), 7n)) ? (condM.get(head(vk)) ?? null) : null);
      if ((pairp(src) && al_eq(head(src), sym("bits")))) {
        return mapPut(condM, d0, [sym("lowtag"), nth(1n, src)]);
      } else {
        return condM;
      }
    } else {
      return condM;
    }
  }
}

/** `(x-op . k)` for an `l.eq` / `l.ne` comparing the low tag recorded for `x-op` with the constant `k`, else nil. */
export function xaAirOptHLowtagTest(condM: unknown, args: unknown): unknown {
  const vk = xaAirOptLKgfVarImm(args);
  const src = (pairp(vk) ? (condM.get(head(vk)) ?? null) : null);
  if ((pairp(src) && al_eq(head(src), sym("lowtag")))) {
    return cons(nth(1n, src), tail(vk));
  } else {
    return null;
  }
}

/**
 * Classifies the tests the AIR-H fact pass can decide, only when their operand spines support the specialized
 * paths: `h.check`, `h.is`, `h.null?`, and a raw low-tag `l.eq` / `l.ne` (xa-air-opt-h-lowtag-test).
 */
export function xaAirOptHFactsInstClass(opstr: unknown, dsts: unknown, args: unknown, condM: unknown): unknown {
  if ((!(pairp(dsts) && pairp(args)))) {
    return null;
  } else if ((al_equal(opstr, "h.check") && pairp(tail(args)))) {
    return sym("check");
  } else if ((al_equal(opstr, "h.is") && pairp(tail(args)))) {
    return sym("is");
  } else if (al_equal(opstr, "h.null?")) {
    return sym("null");
  } else if (((al_equal(opstr, "l.eq") || al_equal(opstr, "l.ne")) &&
    pairp(xaAirOptHLowtagTest(condM, args)))) {
    return sym("lowtag");
  } else {
    return null;
  }
}

/**
 * `(x-op . kind)` of a classified test: the tested operand with the queried kind (`h.is`), nil (`h.null?`), or for a
 * raw low-tag test the pair `(k . eq-p)` of the constant compared against and whether the test is an `l.eq`.
 */
export function xaAirOptHFactsTestSpec(class_: unknown, opstr: unknown, args: unknown, condM: unknown): unknown {
  if (al_eq(class_, sym("is"))) {
    return cons(nth(1n, args), xaAirVOpArg1(nth(0n, args)));
  } else if (al_eq(class_, sym("lowtag"))) {
    const lt = xaAirOptHLowtagTest(condM, args);
    return cons(head(lt), cons(tail(lt), al_equal(opstr, "l.eq")));
  } else {
    return cons(nth(0n, args), null);
  }
}

/**
 * Returns a predicate's proven boolean result, or 'unknown when the facts cannot fold it. A raw low-tag test folds
 * either way once the facts name the operand's tag (xa-air-opt-h-facts-known-tag), as a decided `h.is` does.
 */
export function xaAirOptHFactsTestTruth(class_: unknown, xf: unknown, kind: unknown): unknown {
  if (al_eq(class_, sym("is"))) {
    if (al_truthy(xaAirOptHFactsSatisfyP(xf, kind))) {
      return true;
    } else if (al_truthy(xaAirOptHFactsDisjointP(xf, kind))) {
      return null;
    } else {
      return sym("unknown");
    }
  } else if (al_eq(class_, sym("lowtag"))) {
    const tg = xaAirOptHFactsKnownTag(xf);
    if ((tg < 0n)) {
      return sym("unknown");
    } else if (al_truthy(tail(kind))) {
      return al_equal(tg, head(kind));
    } else {
      return al_bool((!(al_equal(tg, head(kind)))));
    }
  } else if (al_truthy(xaAirOptHFactsIsNilP(xf))) {
    return true;
  } else if (al_truthy(xaAirOptHFactsNonNilP(xf))) {
    return null;
  } else {
    return sym("unknown");
  }
}

/**
 * Records the variable tested by an unfolded `h.is` or `h.null?` so its outgoing edges can learn different facts; an
 * unfolded raw low-tag test records nothing.
 */
export function xaAirOptHFactsTestSource(class_: unknown, condM: unknown, d0: unknown, xOp: unknown, kind: unknown): unknown {
  if ((!(al_eq(xaAirVOpTag(xOp), sym("var"))))) {
    return condM;
  } else if (al_eq(class_, sym("is"))) {
    return mapPut(condM, d0, [sym("is"), kind, xaAirVOpArg1(xOp)]);
  } else if (al_eq(class_, sym("null"))) {
    return mapPut(condM, d0, [sym("null"), xaAirVOpArg1(xOp)]);
  } else {
    return condM;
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
    const dsts = (al_truthy(first) ? xaAirInstDsts(ins) : dstTail);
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
      return xaAirOptDceLiveSweep(blocks, todo, xaAirOptDceLiveOps(xaAirInstArgs(ins), live), edits, b, insts, al_wrap((i - 1n)), (al_truthy(changed) ? cons(ins, acc) : null), changed, sym("start"));
    }
  } else {
    const nextEdits = (
      al_truthy(changed)
        ? (() => {
          const blk = al_vec_ref(blocks, b);
          return mapPut(edits, b, xaAirMkBlk(
            xaAirBlkId(blk),
            xaAirBlkName(blk),
            xaAirBlkParams(blk),
            xaAirListToVec(acc),
            xaAirBlkTerm(blk),
            xaAirBlkAttrs(blk)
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
      const nextInsts = xaAirBlkInsts(blk);
      const term = xaAirBlkTerm(blk);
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
export function xaAirOptDceAfterPrune(pr: unknown, exceptional: unknown): unknown {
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

/** Canonical ordered strict predicate of an `l.fcmp` operand list, "olt" or "ogt" (aliases included), else nil. */
export function xaAirOptLFmmPred(args: unknown): unknown {
  const p = (
    (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-sym")))
      ? al_str(xaAirVOpArg1(head(args)))
      : ""
  );
  if ((al_equal(p, "olt") || al_equal(p, "lt") || al_equal(p, "<"))) {
    return "olt";
  } else if ((al_equal(p, "ogt") || al_equal(p, "gt") || al_equal(p, ">"))) {
    return "ogt";
  } else {
    return null;
  }
}

/** The `l.fcmp` instruction of `insts` that defines `c` (scanning back from index `i`), or nil. */
export function xaAirOptLFmmDef(insts: unknown, i: bigint, c: unknown): unknown {
  if ((i < 0n)) {
    return null;
  } else {
    const ins = al_vec_ref(insts, i);
    const ds = xaAirInstDsts(ins);
    if ((pairp(ds) && al_equal(al_str(head(head(ds))), al_str(c)))) {
      if (al_equal(al_str(xaAirInstOp(ins)), "l.fcmp")) {
        return ins;
      } else {
        return null;
      }
    } else {
      return xaAirOptLFmmDef(insts, al_wrap((i - 1n)), c);
    }
  }
}

/** Index of the only position where operand lists `xs` and `ys` (equal length) differ, else -1. */
export function xaAirOptLFmmDiff(xs: unknown, ys: unknown, i: bigint, k: bigint): bigint {
  if (((xs === null) && (ys === null))) {
    return k;
  } else if (((xs === null) || (ys === null))) {
    return -1n;
  } else if (al_equal(head(xs), head(ys))) {
    return xaAirOptLFmmDiff(tail(xs), tail(ys), al_wrap((i + 1n)), k);
  } else if ((k >= 0n)) {
    return -1n;
  } else {
    return xaAirOptLFmmDiff(tail(xs), tail(ys), al_wrap((i + 1n)), i);
  }
}

/** `(op p q)` computing what a `br` on `l.fcmp pred x y` passes (`tv` when true, `fv` when false), or nil. */
export function xaAirOptLFmmSel(pred: unknown, x: unknown, y: unknown, tv: unknown, fv: unknown): unknown {
  if ((al_equal(tv, x) && al_equal(fv, y))) {
    return [(al_equal(pred, "olt") ? "l.fmin" : "l.fmax"), x, y];
  } else if ((al_equal(tv, y) && al_equal(fv, x))) {
    return [(al_equal(pred, "olt") ? "l.fmax" : "l.fmin"), y, x];
  } else {
    return null;
  }
}

/** Copy of operand list `xs` with position `k` replaced by `op`. */
export function xaAirOptLFmmPut(xs: unknown, k: bigint, op: unknown, i: bigint, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    return xaAirOptLFmmPut(tail(xs), k, op, al_wrap((i + 1n)), cons(((i === k) ? op : head(xs)), acc));
  }
}

/**
 * `(args k1 k2)` locating the one differing operand of two operand lists: top-level position k1 (k2 = -1), or
 * position k2 inside the `blk-ref` both lists hold at k1 (same target). Nil unless exactly one operand differs.
 */
export function xaAirOptLFmmPath(xs: unknown, ys: unknown): unknown {
  const k1 = xaAirOptLFmmDiff(xs, ys, 0n, -1n);
  if ((k1 < 0n)) {
    return null;
  } else {
    const a = nth(k1, xs);
    const b = nth(k1, ys);
    if ((al_eq(xaAirVOpTag(a), sym("blk-ref")) &&
      al_eq(xaAirVOpTag(b), sym("blk-ref")) &&
      al_equal(xaAirVOpArg1(a), xaAirVOpArg1(b)))) {
      const k2 = xaAirOptLFmmDiff(xaAirVOpArg2(a), xaAirVOpArg2(b), 0n, -1n);
      if ((k2 < 0n)) {
        return null;
      } else {
        return [xs, k1, k2];
      }
    } else {
      return [xs, k1, -1n];
    }
  }
}

/** The operand at path `p` (xa-air-opt-l-fmm-path) of operand list `xs`. */
export function xaAirOptLFmmAt(xs: unknown, p: unknown): unknown {
  if ((nth(2n, p) < 0n)) {
    return nth(nth(1n, p), xs);
  } else {
    return nth(nth(2n, p), xaAirVOpArg2(nth(nth(1n, p), xs)));
  }
}

/** Operand list `xs` with the operand at path `p` replaced by `op`. */
export function xaAirOptLFmmSet(xs: unknown, p: unknown, op: unknown): unknown {
  const k1 = nth(1n, p);
  const k2 = nth(2n, p);
  if ((k2 < 0n)) {
    return xaAirOptLFmmPut(xs, k1, op, 0n, null);
  } else {
    const r = nth(k1, xs);
    return xaAirOptLFmmPut(xs, k1, [sym("blk-ref"), xaAirVOpArg1(r), xaAirOptLFmmPut(xaAirVOpArg2(r), k2, op, 0n, null)], 0n, null);
  }
}

/** The empty, parameterless and attribute-free block the argument-free target `r` names, or nil. */
export function xaAirOptLFmmArm(r: unknown, blocks: unknown, blkidx: unknown): unknown {
  const bi = ((xaAirVOpArg2(r) === null) ? (blkidx.get(xaAirVOpArg1(r)) ?? null) : null);
  if ((bi === null)) {
    return null;
  } else {
    const b = al_vec_ref(blocks, bi);
    if (((xaAirBlkParams(b) === null) &&
      (al_len(xaAirBlkInsts(b)) === 0n) &&
      (xaAirBlkAttrs(b) === null) &&
      (!(xaAirBlkTerm(b) === null)))) {
      return b;
    } else {
      return null;
    }
  }
}

/**
 * `(term-op attrs src t-args f-args path)` of the select a `br` with targets `r1` / `r2` performs (see the section
 * comment), or nil: one block J reached with different arguments, or two empty arms with matching terminators.
 */
export function xaAirOptLFmmShape(r1: unknown, r2: unknown, term: unknown, blocks: unknown, blkidx: unknown): unknown {
  if (al_equal(xaAirVOpArg1(r1), xaAirVOpArg1(r2))) {
    const p = xaAirOptLFmmPath([r1], [r2]);
    if ((p === null)) {
      return null;
    } else {
      return ["jump", null, xaAirTermSrc(term), [r1], [r2], p];
    }
  } else {
    const b1 = xaAirOptLFmmArm(r1, blocks, blkidx);
    const b2 = ((b1 === null) ? null : xaAirOptLFmmArm(r2, blocks, blkidx));
    const t1 = ((b2 === null) ? null : xaAirBlkTerm(b1));
    const t2 = ((b2 === null) ? null : xaAirBlkTerm(b2));
    const op = ((b2 === null) ? "" : al_str(xaAirTermOp(t1)));
    if (((!(b2 === null)) &&
      al_equal(op, al_str(xaAirTermOp(t2))) &&
      (al_equal(op, "ret") ||
        al_equal(op, "jump") ||
        al_equal(op, "tailcall") ||
        al_equal(op, "tailcall.u")) &&
      al_equal(xaAirTermAttrs(t1), xaAirTermAttrs(t2)))) {
      const p = xaAirOptLFmmPath(xaAirTermArgs(t1), xaAirTermArgs(t2));
      if ((p === null)) {
        return null;
      } else {
        return [op, xaAirTermAttrs(t1), xaAirTermSrc(t1), xaAirTermArgs(t1), xaAirTermArgs(t2), p];
      }
    } else {
      return null;
    }
  }
}

/**
 * Name of the block parameter receiving the selected value at path `p` of operand list `xs` (the parameter of the
 * `blk-ref` target at the inner position), or nil when the value leaves through a `ret` / `tailcall` operand.
 */
export function xaAirOptLFmmDest(xs: unknown, p: unknown, blocks: unknown, blkidx: unknown): unknown {
  if ((nth(2n, p) < 0n)) {
    return null;
  } else {
    const bi = (blkidx.get(xaAirVOpArg1(nth(nth(1n, p), xs))) ?? null);
    if ((bi === null)) {
      return null;
    } else {
      return xaAirVParamName(nth(nth(2n, p), xaAirBlkParams(al_vec_ref(blocks, bi))));
    }
  }
}

/** Pushes onto `acc` the names of the parameters of `tparams` that edge arguments `as` pass `(var n)` to. */
export function xaAirOptLFmmFlowArgs(as: unknown, tparams: unknown, n: unknown, acc: unknown): unknown {
  if (((!pairp(as)) || (!pairp(tparams)))) {
    return acc;
  } else {
    return xaAirOptLFmmFlowArgs(tail(as), tail(tparams), n, (
      (al_eq(xaAirVOpTag(head(as)), sym("var")) && al_equal(xaAirVOpArg1(head(as)), n))
        ? cons(xaAirVParamName(head(tparams)), acc)
        : acc
    ));
  }
}

/** Pushes onto `acc` the parameters that the `blk-ref` operands among `ops` pass `(var n)` to. */
export function xaAirOptLFmmFlowRefs(ops: unknown, n: unknown, blocks: unknown, blkidx: unknown, acc: unknown): unknown {
  if ((!pairp(ops))) {
    return acc;
  } else {
    const o = head(ops);
    const bi = (al_eq(xaAirVOpTag(o), sym("blk-ref")) ? (blkidx.get(xaAirVOpArg1(o)) ?? null) : null);
    return xaAirOptLFmmFlowRefs(tail(ops), n, blocks, blkidx, (
      (bi === null)
        ? acc
        : xaAirOptLFmmFlowArgs(xaAirVOpArg2(o), xaAirBlkParams(al_vec_ref(blocks, bi)), n, acc)
    ));
  }
}

/** Pushes onto `acc` every block parameter some terminator of blocks b..nb-1 passes `(var n)` to. */
export function xaAirOptLFmmFlows(blocks: unknown, b: bigint, nb: bigint, n: unknown, blkidx: unknown, acc: unknown): unknown {
  if ((b >= nb)) {
    return acc;
  } else {
    const tm = xaAirBlkTerm(al_vec_ref(blocks, b));
    return xaAirOptLFmmFlows(blocks, al_wrap((b + 1n)), nb, n, blkidx, ((tm === null) ? acc : xaAirOptLFmmFlowRefs(xaAirTermArgs(tm), n, blocks, blkidx, acc)));
  }
}

/**
 * True when a name of worklist `wl` reaches, through block-parameter edges, operand name `xn` or `yn`: the select is
 * a loop-carried reduction. A walk past `fuel` names counts as one (keeping the branch is always correct).
 */
export function xaAirOptLFmmCarriedP(wl: unknown, seen: unknown, blocks: unknown, blkidx: unknown, xn: unknown, yn: unknown, fuel: bigint): unknown {
  if ((wl === null)) {
    return null;
  } else if (seen.has(head(wl))) {
    return xaAirOptLFmmCarriedP(tail(wl), seen, blocks, blkidx, xn, yn, fuel);
  } else if ((al_equal(head(wl), xn) || al_equal(head(wl), yn) || (fuel <= 0n))) {
    return true;
  } else {
    return xaAirOptLFmmCarriedP(xaAirOptLFmmFlows(blocks, 0n, al_len(blocks), head(wl), blkidx, tail(wl)), mapPut(seen, head(wl), true), blocks, blkidx, xn, yn, al_wrap((fuel - 1n)));
  }
}

/**
 * Set of the names worklist `wl` reaches through block-parameter edges (at most `fuel` names): where the selected
 * value travels once its `br` becomes a select.
 */
export function xaAirOptLFmmReach(wl: unknown, seen: unknown, blocks: unknown, blkidx: unknown, fuel: bigint): unknown {
  if (((wl === null) || (fuel <= 0n))) {
    return seen;
  } else if (seen.has(head(wl))) {
    return xaAirOptLFmmReach(tail(wl), seen, blocks, blkidx, fuel);
  } else {
    return xaAirOptLFmmReach(xaAirOptLFmmFlows(blocks, 0n, al_len(blocks), head(wl), blkidx, tail(wl)), mapPut(seen, head(wl), true), blocks, blkidx, al_wrap((fuel - 1n)));
  }
}

/**
 * The instruction defining SSA name `n` according to `valtbl` (checked against `blocks`), or nil for a block
 * parameter, an unknown name or a stale entry.
 */
export function xaAirOptLFmmDefInst(n: unknown, blocks: unknown, valtbl: unknown): unknown {
  const ve = (valtbl.get(n) ?? null);
  const bi = (pairp(ve) ? nth(3n, ve) : null);
  const ii = (pairp(ve) ? nth(4n, ve) : null);
  const insts = (
    (numberp(bi) && numberp(ii) && (bi >= 0n) && (bi < al_len(blocks)) && (ii >= 0n))
      ? xaAirBlkInsts(al_vec_ref(blocks, bi))
      : null
  );
  const ins = (((!(insts === null)) && (ii < al_len(insts))) ? al_vec_ref(insts, ii) : null);
  const ds = ((ins === null) ? null : xaAirInstDsts(ins));
  if ((pairp(ds) && al_equal(al_str(head(head(ds))), al_str(n)))) {
    return ins;
  } else {
    return null;
  }
}

/** Base name `n` with `h.refine` / `l.copy` renamings peeled (at most `k` steps), so one vector has one name. */
export function xaAirOptLFmmBase(n: unknown, blocks: unknown, valtbl: unknown, k: bigint): unknown {
  const ins = ((k > 0n) ? xaAirOptLFmmDefInst(n, blocks, valtbl) : null);
  const op = ((ins === null) ? "" : al_str(xaAirInstOp(ins)));
  const a = ((ins === null) ? null : xaAirInstArgs(ins));
  if (((al_equal(op, "h.refine") || al_equal(op, "l.copy")) &&
    pairp(a) &&
    al_eq(xaAirVOpTag(head(a)), sym("var")))) {
    return xaAirOptLFmmBase(xaAirVOpArg1(head(a)), blocks, valtbl, al_wrap((k - 1n)));
  } else {
    return n;
  }
}

/**
 * Integer of immediate operand `op` when its magnitude is below 2^28, or nil: with every affine coefficient and
 * constant also kept below 2^28 (xa-air-opt-l-fmm-lin-ok), no product of two of them reaches the 61-bit fixnum range.
 */
export function xaAirOptLFmmImm(op: unknown): unknown {
  const v = ((pairp(op) && al_eq(xaAirVOpTag(op), sym("imm-i"))) ? xaAirVOpArg1(op) : null);
  if ((numberp(v) && (v < 268435456n) && (v > -268435456n))) {
    return v;
  } else {
    return null;
  }
}

/**
 * Affine form `(root k c)` of integer operand `op`: its word is `k * U(root) + c`, U(root) the integer of a fixnum val
 * root (word `8 * U`) or the word of an i64 root, through `l.val.bits`, `l.fix.word`, `h.refine`, `l.add` / `l.sub`,
 * constant `l.mul` / `l.shl`, exact `l.sar`, and join parameters (xa-air-opt-l-fmm-lin-param). `(nil 0 c)` is a
 * constant, nil unknown (past `fuel` levels or terms beyond 2^28). One query memoizes every name it reaches
 * (xa-air-opt-l-fmm-lin-m), so a shared operand DAG costs time linear in its size.
 */
export function xaAirOptLFmmLin(op: unknown, blocks: unknown, blkidx: unknown, valtbl: unknown, fuel: bigint): unknown {
  return head(xaAirOptLFmmLinM(op, blocks, blkidx, valtbl, fuel, new Map()));
}

/**
 * xa-air-opt-l-fmm-lin as `(form . memo)`, where `memo` maps each SSA name already analyzed to its form ('none for
 * unknown).
 */
export function xaAirOptLFmmLinM(op: unknown, blocks: unknown, blkidx: unknown, valtbl: unknown, fuel: bigint, memo: unknown): unknown {
  const c = xaAirOptLFmmImm(op);
  if ((!(c === null))) {
    return cons([null, 0n, c], memo);
  } else if (((fuel <= 0n) || (!pairp(op)) || (!(al_eq(xaAirVOpTag(op), sym("var")))))) {
    return cons(null, memo);
  } else {
    return xaAirOptLFmmLinMemo(xaAirVOpArg1(op), blocks, blkidx, valtbl, fuel, memo);
  }
}

/**
 * `(form . memo)` of SSA name `n`: its memo entry, or xa-air-opt-l-fmm-lin-name's result recorded under `n`. The name
 * is marked 'none while it is being analyzed, so a cycle through join parameters reads it as unknown.
 */
export function xaAirOptLFmmLinMemo(n: unknown, blocks: unknown, blkidx: unknown, valtbl: unknown, fuel: bigint, memo: unknown): unknown {
  const hit = (memo.get(n) ?? null);
  if ((!(hit === null))) {
    return cons((al_eq(hit, sym("none")) ? null : hit), memo);
  } else {
    const r = xaAirOptLFmmLinName(n, blocks, blkidx, valtbl, al_wrap((fuel - 1n)), mapPut(memo, n, sym("none")));
    return cons(head(r), mapPut(tail(r), n, ((head(r) === null) ? sym("none") : head(r))));
  }
}

/** `(form . memo)` of SSA name `n` from its defining instruction, or as a block parameter (xa-air-opt-l-fmm-lin-param). */
export function xaAirOptLFmmLinName(n: unknown, blocks: unknown, blkidx: unknown, valtbl: unknown, fuel: bigint, memo: unknown): unknown {
  const ins = xaAirOptLFmmDefInst(n, blocks, valtbl);
  const o = ((ins === null) ? "" : al_str(xaAirInstOp(ins)));
  const a = ((ins === null) ? null : xaAirInstArgs(ins));
  if ((ins === null)) {
    return xaAirOptLFmmLinParam(n, blocks, blkidx, valtbl, fuel, memo);
  } else if ((al_equal(o, "l.val.bits") ||
    al_equal(o, "l.fix.word") ||
    al_equal(o, "h.refine") ||
    al_equal(o, "l.copy"))) {
    return xaAirOptLFmmLinM(head(a), blocks, blkidx, valtbl, fuel, memo);
  } else if (al_equal(o, "h.const")) {
    const k = xaAirOptLFmmImm(head(a));
    return cons(((k === null) ? null : xaAirOptLFmmLinOk([null, 0n, al_wrap((8n * k))])), memo);
  } else if ((al_equal(o, "l.add") ||
    al_equal(o, "l.sub") ||
    al_equal(o, "l.mul") ||
    al_equal(o, "l.shl") ||
    al_equal(o, "l.sar"))) {
    return xaAirOptLFmmLinBin(o, a, blocks, blkidx, valtbl, fuel, memo);
  } else {
    return cons(null, memo);
  }
}

/** `(form . memo)` of binary AIR-L integer op `o` on operand list `a` (xa-air-opt-l-fmm-lin-arith of both forms). */
export function xaAirOptLFmmLinBin(o: unknown, a: unknown, blocks: unknown, blkidx: unknown, valtbl: unknown, fuel: bigint, memo: unknown): unknown {
  const p = xaAirOptLFmmLinM(head(a), blocks, blkidx, valtbl, fuel, memo);
  const q = xaAirOptLFmmLinM(nth(1n, a), blocks, blkidx, valtbl, fuel, tail(p));
  return cons(xaAirOptLFmmLinOk(xaAirOptLFmmLinArith(o, head(p), head(q))), tail(q));
}

/**
 * Affine form `l` when its coefficient and constant stay below 2^28 (so a product of two terms stays below 2^56),
 * else nil.
 */
export function xaAirOptLFmmLinOk(l: unknown): unknown {
  if ((pairp(l) &&
    (nth(1n, l) < 268435456n) &&
    (nth(1n, l) > -268435456n) &&
    (nth(2n, l) < 268435456n) &&
    (nth(2n, l) > -268435456n))) {
    return l;
  } else {
    return null;
  }
}

/**
 * Affine form of AIR-L integer op `o` (l.add, l.sub, l.mul, l.shl, l.sar) of affine operands `p` and `q`, or nil:
 * products and shifts need a constant factor (shifts by at most 28), and a right shift only applies when it divides
 * both terms exactly.
 */
export function xaAirOptLFmmLinArith(o: unknown, p: unknown, q: unknown): unknown {
  if (((p === null) || (q === null))) {
    return null;
  } else if (al_equal(o, "l.add")) {
    return xaAirOptLFmmLinSum(p, q, 1n);
  } else if (al_equal(o, "l.sub")) {
    return xaAirOptLFmmLinSum(p, q, -1n);
  } else if ((al_equal(o, "l.mul") && (head(q) === null))) {
    return [head(p), al_wrap((nth(1n, p) * nth(2n, q))), al_wrap((nth(2n, p) * nth(2n, q)))];
  } else if ((al_equal(o, "l.mul") && (head(p) === null))) {
    return [head(q), al_wrap((nth(1n, q) * nth(2n, p))), al_wrap((nth(2n, q) * nth(2n, p)))];
  } else if (((!(head(q) === null)) || (nth(2n, q) < 0n) || (nth(2n, q) > 28n))) {
    return null;
  } else if (al_equal(o, "l.shl")) {
    return [
      head(p),
      al_wrap((nth(1n, p) * al_wrap((1n << (nth(2n, q) & 63n))))),
      al_wrap((nth(2n, p) * al_wrap((1n << (nth(2n, q) & 63n)))))
    ];
  } else if ((al_equal(o, "l.sar") &&
    (al_mod(nth(1n, p), al_wrap((1n << (nth(2n, q) & 63n)))) === 0n) &&
    (al_mod(nth(2n, p), al_wrap((1n << (nth(2n, q) & 63n)))) === 0n))) {
    return [
      head(p),
      al_wrap(al_div(nth(1n, p), al_wrap((1n << (nth(2n, q) & 63n))))),
      al_wrap(al_div(nth(2n, p), al_wrap((1n << (nth(2n, q) & 63n)))))
    ];
  } else {
    return null;
  }
}

/** Affine `p + s * q` (s = 1 or -1) when the operands share their root or one is a constant, else nil. */
export function xaAirOptLFmmLinSum(p: unknown, q: unknown, s: bigint): unknown {
  if ((head(q) === null)) {
    return [head(p), nth(1n, p), al_wrap((nth(2n, p) + al_wrap((s * nth(2n, q)))))];
  } else if ((head(p) === null)) {
    return [head(q), al_wrap((s * nth(1n, q))), al_wrap((nth(2n, p) + al_wrap((s * nth(2n, q)))))];
  } else if (al_equal(head(p), head(q))) {
    const k = al_wrap((nth(1n, p) + al_wrap((s * nth(1n, q)))));
    return [((k === 0n) ? null : head(p)), k, al_wrap((nth(2n, p) + al_wrap((s * nth(2n, q)))))];
  } else {
    return null;
  }
}

/**
 * `(form . memo)` of block parameter `n`: itself as a root (`k` 8 for a val, 1 for an i64) in a loop header, an entry
 * block or when its incoming values disagree, else the common form of the values its non-cold predecessors pass.
 */
export function xaAirOptLFmmLinParam(n: unknown, blocks: unknown, blkidx: unknown, valtbl: unknown, fuel: bigint, memo: unknown): unknown {
  const ve = (valtbl.get(n) ?? null);
  const bi = (pairp(ve) ? nth(3n, ve) : null);
  const root = [n, ((pairp(ve) && al_truthy(xaAirVTypeIsP(nth(1n, ve), "val"))) ? 8n : 1n), 0n];
  const tb = ((numberp(bi) && (bi >= 0n) && (bi < al_len(blocks))) ? al_vec_ref(blocks, bi) : null);
  if (((tb === null) || al_truthy(xaAirVHasAttrP(xaAirBlkAttrs(tb), "loop-header")))) {
    return cons(root, memo);
  } else {
    const u = xaAirOptLFmmLinIn(blocks, 0n, al_len(blocks), tb, n, blkidx, valtbl, fuel, cons(sym("none"), memo));
    return cons(((al_eq(head(u), sym("none")) || al_eq(head(u), sym("mixed"))) ? root : head(u)), tail(u));
  }
}

/**
 * Unifies the affine forms of the values the terminators of the non-cold blocks b..nb-1 pass to parameter `n` of
 * block `tb`, from state `st` = `(acc . memo)`: `acc` is `'none` before any value, then their common form, or `'mixed`
 * once one differs.
 */
export function xaAirOptLFmmLinIn(blocks: unknown, b: bigint, nb: bigint, tb: unknown, n: unknown, blkidx: unknown, valtbl: unknown, fuel: bigint, st: unknown): unknown {
  if (((b >= nb) || al_eq(head(st), sym("mixed")))) {
    return st;
  } else {
    const blk = al_vec_ref(blocks, b);
    const tm = xaAirBlkTerm(blk);
    const ops = (
      ((tm === null) || al_truthy(xaAirVHasAttrP(xaAirBlkAttrs(blk), "cold")))
        ? null
        : xaAirOptLFmmEdgeArgs(xaAirTermArgs(tm), xaAirBlkName(tb), xaAirOptLFmmParamPos(xaAirBlkParams(tb), n, 0n), null)
    );
    return xaAirOptLFmmLinIn(blocks, al_wrap((b + 1n)), nb, tb, n, blkidx, valtbl, fuel, xaAirOptLFmmLinJoin(ops, blocks, blkidx, valtbl, fuel, st));
  }
}

/** Folds the affine forms of operands `ops` into unification state `st` (see xa-air-opt-l-fmm-lin-in). */
export function xaAirOptLFmmLinJoin(ops: unknown, blocks: unknown, blkidx: unknown, valtbl: unknown, fuel: bigint, st: unknown): unknown {
  if (((!pairp(ops)) || al_eq(head(st), sym("mixed")))) {
    return st;
  } else {
    const r = xaAirOptLFmmLinM(head(ops), blocks, blkidx, valtbl, fuel, tail(st));
    const l = head(r);
    const acc = head(st);
    return xaAirOptLFmmLinJoin(tail(ops), blocks, blkidx, valtbl, fuel, cons(
      ((l === null) ? sym("mixed") : (al_eq(acc, sym("none")) ? l : (al_equal(acc, l) ? acc : sym("mixed")))),
      tail(r)
    ));
  }
}

/** Index of the parameter named `n` in block parameter list `ps` (from `i`), or -1. */
export function xaAirOptLFmmParamPos(ps: unknown, n: unknown, i: bigint): bigint {
  if ((!pairp(ps))) {
    return -1n;
  } else if (al_equal(xaAirVParamName(head(ps)), n)) {
    return i;
  } else {
    return xaAirOptLFmmParamPos(tail(ps), n, al_wrap((i + 1n)));
  }
}

/** Pushes onto `acc` the operand at position `k` of every `blk-ref` to block `name` among terminator operands `ops`. */
export function xaAirOptLFmmEdgeArgs(ops: unknown, name: unknown, k: bigint, acc: unknown): unknown {
  if (((!pairp(ops)) || (k < 0n))) {
    return acc;
  } else if ((al_eq(xaAirVOpTag(head(ops)), sym("blk-ref")) &&
    al_equal(xaAirVOpArg1(head(ops)), name) &&
    (k < xaListLen(xaAirVOpArg2(head(ops)))))) {
    return xaAirOptLFmmEdgeArgs(tail(ops), name, k, cons(nth(k, xaAirVOpArg2(head(ops))), acc));
  } else {
    return xaAirOptLFmmEdgeArgs(tail(ops), name, k, acc);
  }
}

/**
 * Per-iteration step of induction root `r` in U(r) units: the common `c / k0` of the incoming values of `r` affine in
 * `r` itself (`(r k0 c)`, a latch's update), or nil when there is none, they differ or the step is 0.
 */
export function xaAirOptLFmmIvStep(r: unknown, k0: bigint, blocks: unknown, blkidx: unknown, valtbl: unknown): unknown {
  const ve = (valtbl.get(r) ?? null);
  const bi = (pairp(ve) ? nth(3n, ve) : null);
  const tb = ((numberp(bi) && (bi >= 0n) && (bi < al_len(blocks))) ? al_vec_ref(blocks, bi) : null);
  const pos = ((tb === null) ? -1n : xaAirOptLFmmParamPos(xaAirBlkParams(tb), r, 0n));
  const ins = ((pos < 0n) ? null : xaAirOptLFmmAllIn(blocks, 0n, al_len(blocks), xaAirBlkName(tb), pos, null));
  const st = xaAirOptLFmmSteps(ins, r, k0, blocks, blkidx, valtbl, sym("none"));
  if ((al_eq(st, sym("none")) || al_eq(st, sym("mixed")) || (st === 0n))) {
    return null;
  } else {
    return st;
  }
}

/** Every operand the terminators of blocks b..nb-1 pass at position `k` to block `name`. */
export function xaAirOptLFmmAllIn(blocks: unknown, b: bigint, nb: bigint, name: unknown, k: bigint, acc: unknown): unknown {
  if ((b >= nb)) {
    return acc;
  } else {
    const tm = xaAirBlkTerm(al_vec_ref(blocks, b));
    return xaAirOptLFmmAllIn(blocks, al_wrap((b + 1n)), nb, name, k, ((tm === null) ? acc : xaAirOptLFmmEdgeArgs(xaAirTermArgs(tm), name, k, acc)));
  }
}

/** Folds the steps of the incoming values `ops` of root `r` (xa-air-opt-l-fmm-iv-step) into `acc`. */
export function xaAirOptLFmmSteps(ops: unknown, r: unknown, k0: bigint, blocks: unknown, blkidx: unknown, valtbl: unknown, acc: unknown): unknown {
  if (((!pairp(ops)) || al_eq(acc, sym("mixed")))) {
    return acc;
  } else {
    const l = xaAirOptLFmmLin(head(ops), blocks, blkidx, valtbl, 24n);
    return xaAirOptLFmmSteps(tail(ops), r, k0, blocks, blkidx, valtbl, (((l === null) || (!(al_equal(head(l), r)))) ? acc : (((!(nth(1n, l) === k0)) || (!(al_mod(nth(2n, l), k0) === 0n))) ? sym("mixed") : ((al_eq(acc, sym("none")) || (acc === al_wrap(al_div(nth(2n, l), k0)))) ? al_wrap(al_div(nth(2n, l), k0)) : sym("mixed")))));
  }
}

/**
 * Affine byte offset `(root k c)` of memory instruction `ins` (`disp` for l.load / l.store, `idx * scale + disp` for
 * l.loadx / l.storex), or nil.
 */
export function xaAirOptLFmmAddr(ins: unknown, blocks: unknown, blkidx: unknown, valtbl: unknown): unknown {
  const o = al_str(xaAirInstOp(ins));
  const a = xaAirInstArgs(ins);
  if (((al_equal(o, "l.load") || al_equal(o, "l.store")) && (!(xaAirOptLFmmImm(nth(2n, a)) === null)))) {
    return [null, 0n, xaAirOptLFmmImm(nth(2n, a))];
  } else if ((al_equal(o, "l.loadx") || al_equal(o, "l.storex"))) {
    const l = xaAirOptLFmmLin(nth(2n, a), blocks, blkidx, valtbl, 24n);
    const s = xaAirOptLFmmImm(nth(3n, a));
    const d = xaAirOptLFmmImm(nth(4n, a));
    if (((l === null) || (s === null) || (d === null))) {
      return null;
    } else {
      return xaAirOptLFmmLinOk([head(l), al_wrap((nth(1n, l) * s)), al_wrap((al_wrap((nth(2n, l) * s)) + d))]);
    }
  } else {
    return null;
  }
}

/**
 * Pushes onto `acc` `(base addr)` (canonical base, xa-air-opt-l-fmm-addr) for every `l.store` / `l.storex` of `insts`
 * from index `i` whose stored value (its last operand) is a name of set `vals`.
 */
export function xaAirOptLFmmBlkStores(insts: readonly unknown[], i: bigint, blocks: unknown, blkidx: unknown, vals: unknown, valtbl: unknown, acc: unknown): unknown {
  if ((i >= al_len(insts))) {
    return acc;
  } else {
    const ins = al_vec_ref(insts, i);
    const op = al_str(xaAirInstOp(ins));
    const a = xaAirInstArgs(ins);
    const v = (
      ((al_equal(op, "l.store") || al_equal(op, "l.storex")) && pairp(a) && pairp(tail(a)))
        ? head(reverse(a))
        : null
    );
    return xaAirOptLFmmBlkStores(insts, al_wrap((i + 1n)), blocks, blkidx, vals, valtbl, (
      ((!(v === null)) &&
        al_eq(xaAirVOpTag(v), sym("var")) &&
        vals.has(xaAirVOpArg1(v)) &&
        al_eq(xaAirVOpTag(nth(1n, a)), sym("var")))
        ? cons(
          [
            xaAirOptLFmmBase(xaAirVOpArg1(nth(1n, a)), blocks, valtbl, 8n),
            xaAirOptLFmmAddr(ins, blocks, blkidx, valtbl)
          ],
          acc
        )
        : acc
    ));
  }
}

/** xa-air-opt-l-fmm-blk-stores over blocks b..nb-1. */
export function xaAirOptLFmmMemScan(blocks: unknown, b: bigint, nb: bigint, blkidx: unknown, vals: unknown, valtbl: unknown, acc: unknown): unknown {
  if ((b >= nb)) {
    return acc;
  } else {
    return xaAirOptLFmmMemScan(blocks, al_wrap((b + 1n)), nb, blkidx, vals, valtbl, xaAirOptLFmmBlkStores(xaAirBlkInsts(al_vec_ref(blocks, b)), 0n, blocks, blkidx, vals, valtbl, acc));
  }
}

/**
 * `(base addr)` of every `l.load` / `l.loadx` that names of worklist `wl` are, or are computed from through
 * instruction operands (at most `fuel` names, block parameters ending a path), pushed onto `acc`.
 */
export function xaAirOptLFmmLoads(wl: unknown, seen: unknown, blocks: unknown, blkidx: unknown, valtbl: unknown, fuel: bigint, acc: unknown): unknown {
  if (((wl === null) || (fuel <= 0n))) {
    return acc;
  } else if (((head(wl) === null) || seen.has(head(wl)))) {
    return xaAirOptLFmmLoads(tail(wl), seen, blocks, blkidx, valtbl, fuel, acc);
  } else {
    const ins = xaAirOptLFmmDefInst(head(wl), blocks, valtbl);
    const op = ((ins === null) ? "" : al_str(xaAirInstOp(ins)));
    const a = ((ins === null) ? null : xaAirInstArgs(ins));
    const ld = (
      (al_equal(op, "l.load") || al_equal(op, "l.loadx")) &&
      (pairp(tail(a)) && al_eq(xaAirVOpTag(nth(1n, a)), sym("var")))
    );
    return xaAirOptLFmmLoads(xaAirOptLFmmVarNames(a, tail(wl)), mapPut(seen, head(wl), true), blocks, blkidx, valtbl, al_wrap((fuel - 1n)), (
      al_truthy(ld)
        ? cons(
          [
            xaAirOptLFmmBase(xaAirVOpArg1(nth(1n, a)), blocks, valtbl, 8n),
            xaAirOptLFmmAddr(ins, blocks, blkidx, valtbl)
          ],
          acc
        )
        : acc
    ));
  }
}

/** Pushes onto `acc` the names of the `(var n)` operands of operand list `ops`. */
export function xaAirOptLFmmVarNames(ops: unknown, acc: unknown): unknown {
  if ((!pairp(ops))) {
    return acc;
  } else if (al_eq(xaAirVOpTag(head(ops)), sym("var"))) {
    return xaAirOptLFmmVarNames(tail(ops), cons(xaAirVOpArg1(head(ops)), acc));
  } else {
    return xaAirOptLFmmVarNames(tail(ops), acc);
  }
}

/**
 * True when load `ld` reads, a whole positive number of iterations later, the element store `st` writes (both
 * `(base addr)`): one base and root, one nonzero coefficient `k`, and `(c_st - c_ld) / (k * step)` an integer >= 1.
 */
export function xaAirOptLFmmLagP(st: unknown, ld: unknown, blocks: unknown, blkidx: unknown, valtbl: unknown): unknown {
  const sa = nth(1n, st);
  const la = nth(1n, ld);
  const r = (pairp(sa) ? head(sa) : null);
  const k = (pairp(sa) ? nth(1n, sa) : 0n);
  const ve = ((r === null) ? null : (valtbl.get(r) ?? null));
  const dlt = (
    ((!(r === null)) &&
      al_equal(head(st), head(ld)) &&
      pairp(la) &&
      al_equal(head(la), r) &&
      (nth(1n, la) === k) &&
      (!(k === 0n)))
      ? xaAirOptLFmmIvStep(r, ((pairp(ve) && al_truthy(xaAirVTypeIsP(nth(1n, ve), "val"))) ? 8n : 1n), blocks, blkidx, valtbl)
      : null
  );
  const u = ((dlt === null) ? 0n : al_wrap((k * dlt)));
  const d = ((dlt === null) ? 0n : al_wrap((nth(2n, sa) - nth(2n, la))));
  return (
    al_bool((!(u === 0n))) &&
    (al_bool((al_mod(d, u) === 0n)) && al_bool((al_wrap(al_div(d, u)) >= 1n)))
  );
}

/** True when some store of `sts` and load of `lds` satisfy xa-air-opt-l-fmm-lag-p. */
export function xaAirOptLFmmAnyLagP(sts: unknown, lds: unknown, allLds: unknown, blocks: unknown, blkidx: unknown, valtbl: unknown): unknown {
  if ((!pairp(sts))) {
    return null;
  } else if ((!pairp(lds))) {
    return xaAirOptLFmmAnyLagP(tail(sts), allLds, allLds, blocks, blkidx, valtbl);
  } else if (al_truthy(xaAirOptLFmmLagP(head(sts), head(lds), blocks, blkidx, valtbl))) {
    return true;
  } else {
    return xaAirOptLFmmAnyLagP(sts, tail(lds), allLds, blocks, blkidx, valtbl);
  }
}

/**
 * True when the select is carried through memory: a value it reaches (xa-air-opt-l-fmm-reach from `dst`) is stored to
 * an element that a load feeding operand `x` or `y` reads on a later iteration of the store's induction variable
 * (xa-air-opt-l-fmm-lag-p: a projected Gauss-Seidel sweep reads v[i-1] after writing v[i] = max(...) on the iteration
 * before). A select would put its latency on that recurrence every iteration, while a predicted branch whose taken arm
 * is a fresh load breaks the chain; an in-place v[i] = min(v[i], d) or a store to other elements keeps its select.
 */
export function xaAirOptLFmmMemCarriedP(blocks: unknown, blkidx: unknown, valtbl: unknown, dst: unknown, x: unknown, y: unknown): unknown {
  const vals = xaAirOptLFmmReach([dst], new Map(), blocks, blkidx, 64n);
  const sts = xaAirOptLFmmMemScan(blocks, 0n, al_len(blocks), blkidx, vals, valtbl, null);
  const lds = (
    pairp(sts)
      ? xaAirOptLFmmLoads(xaAirOptLFmmVarNames([x, y], null), new Map(), blocks, blkidx, valtbl, 96n, null)
      : null
  );
  return xaAirOptLFmmAnyLagP(sts, lds, lds, blocks, blkidx, valtbl);
}

/** `(sel shape fcmp-inst)` when block `blk` ends in a fusable min/max `br` (see the section comment), else nil. */
export function xaAirOptLFmmMatch(blk: unknown, blocks: unknown, blkidx: unknown, valtbl: unknown): unknown {
  const term = xaAirBlkTerm(blk);
  const targs = (((!(term === null)) && al_equal(al_str(xaAirTermOp(term)), "br")) ? xaAirTermArgs(term) : null);
  const shp = (
    (pairp(targs) &&
      (xaListLen(targs) === 3n) &&
      al_eq(xaAirVOpTag(nth(0n, targs)), sym("var")) &&
      al_eq(xaAirVOpTag(nth(1n, targs)), sym("blk-ref")) &&
      al_eq(xaAirVOpTag(nth(2n, targs)), sym("blk-ref")))
      ? xaAirOptLFmmShape(nth(1n, targs), nth(2n, targs), term, blocks, blkidx)
      : null
  );
  const insts = xaAirBlkInsts(blk);
  const ci = (
    (shp === null)
      ? null
      : xaAirOptLFmmDef(insts, al_wrap((al_len(insts) - 1n)), xaAirVOpArg1(nth(0n, targs)))
  );
  const cargs = ((ci === null) ? null : xaAirInstArgs(ci));
  const pred = (((ci === null) || (!(xaListLen(cargs) === 3n))) ? null : xaAirOptLFmmPred(cargs));
  const tv = ((pred === null) ? null : xaAirOptLFmmAt(nth(3n, shp), nth(5n, shp)));
  const fv = ((pred === null) ? null : xaAirOptLFmmAt(nth(4n, shp), nth(5n, shp)));
  if (((!(pred === null)) &&
    al_eq(xaAirVOpTag(tv), sym("var")) &&
    al_eq(xaAirVOpTag(fv), sym("var")) &&
    al_truthy(xaAirVTypeIsP(xaAirVOpType(tv, valtbl), "f64")) &&
    al_truthy(xaAirVTypeIsP(xaAirVOpType(fv, valtbl), "f64")))) {
    const sel = xaAirOptLFmmSel(pred, nth(1n, cargs), nth(2n, cargs), tv, fv);
    const dst = ((sel === null) ? null : xaAirOptLFmmDest(nth(3n, shp), nth(5n, shp), blocks, blkidx));
    if ((sel === null)) {
      return null;
    } else if (((!(dst === null)) &&
      al_truthy(xaAirOptLFmmCarriedP([dst], new Map(), blocks, blkidx, xaAirVOpArg1(nth(1n, cargs)), xaAirVOpArg1(nth(2n, cargs)), 64n)))) {
      return null;
    } else if (((!(dst === null)) &&
      al_truthy(xaAirOptLFmmMemCarriedP(blocks, blkidx, valtbl, dst, nth(1n, cargs), nth(2n, cargs))))) {
      return null;
    } else {
      return [sel, shp, ci];
    }
  } else {
    return null;
  }
}

/**
 * Block `blk` rewritten for match `m` (xa-air-opt-l-fmm-match): the select appended as `(= (nm f64) (op p q))` and
 * the `br` replaced by the arms' common terminator taking `nm` at the differing operand.
 */
export function xaAirOptLFmmRewrite(blk: unknown, m: unknown, nm: unknown): unknown {
  const sel = nth(0n, m);
  const shp = nth(1n, m);
  const insts = xaAirBlkInsts(blk);
  const si = xaAirMkInst(
    [[nm, "f64"]],
    nth(0n, sel),
    [nth(1n, sel), nth(2n, sel)],
    null,
    xaAirInstSrc(nth(2n, m)),
    null
  );
  return xaAirMkBlk(
    xaAirBlkId(blk),
    xaAirBlkName(blk),
    xaAirBlkParams(blk),
    xaAirOptLicmVecAppend(insts, 0n, al_len(insts), [si], null),
    xaAirMkTerm(
      nth(0n, shp),
      xaAirOptLFmmSet(nth(3n, shp), nth(5n, shp), [sym("var"), nm]),
      nth(2n, shp),
      nth(1n, shp)
    ),
    xaAirBlkAttrs(blk)
  );
}

/** First `(name . n)` with name `fmm_<n>` (n counting up) unused by the value table and the block index. */
export function xaAirOptLFmmFresh(n: bigint, valtbl: unknown, blkidx: unknown): unknown {
  const nm = ("fmm_" + al_str(n));
  if (((!((valtbl.get(nm) ?? null) === null)) || (!((blkidx.get(nm) ?? null) === null)))) {
    return xaAirOptLFmmFresh(al_wrap((n + 1n)), valtbl, blkidx);
  } else {
    return cons(nm, n);
  }
}

/** Rewrites every fusable block from index `b` on: `(blocks-in-order . changed)`. */
export function xaAirOptLFmmScan(blocks: unknown, b: bigint, nb: bigint, valtbl: unknown, blkidx: unknown, n: bigint, acc: unknown, changed: unknown): unknown {
  if ((b >= nb)) {
    return cons(reverse(acc), changed);
  } else {
    const blk = al_vec_ref(blocks, b);
    const m = xaAirOptLFmmMatch(blk, blocks, blkidx, valtbl);
    if ((m === null)) {
      return xaAirOptLFmmScan(blocks, al_wrap((b + 1n)), nb, valtbl, blkidx, n, cons(blk, acc), changed);
    } else {
      const nr = xaAirOptLFmmFresh(n, valtbl, blkidx);
      return xaAirOptLFmmScan(blocks, al_wrap((b + 1n)), nb, valtbl, blkidx, al_wrap((tail(nr) + 1n)), cons(xaAirOptLFmmRewrite(blk, m, head(nr)), acc), true);
    }
  }
}

/**
 * Fuses every branchy f64 min/max `br` of `fn` into l.fmin / l.fmax. It runs on the cleaned CFG (after
 * xa-air-opt-l-fn-core: threaded joins, no dead arm code); a rewrite only drops edges (a duplicate one, or the edges to
 * two arms the block replicates), so block ids stay valid. Arms left without a predecessor are pruned, and DCE drops
 * each `l.fcmp` the `br` was its only use of.
 */
export function xaAirOptLFminmaxFn(fn: unknown): unknown {
  const blocks = xaAirFnBlocks(fn);
  if ((al_len(blocks) <= 1n)) {
    return fn;
  } else {
    const r = xaAirOptLFmmScan(blocks, 0n, al_len(blocks), xaAirFnValtbl(fn), xaAirFnBlkidx(fn), 0n, null, null);
    if ((tail(r) === null)) {
      return fn;
    } else {
      return xaAirOptDceFn(xaAirOptPruneUnreachable(xaAirOptRebuildFnBi(fn, xaAirListToVec(head(r)), xaAirFnBlkidx(fn))));
    }
  }
}

/** Counts incoming edges into `!map` `pm` for every `blk-ref` operand in `args`, including the target each `sw-arm` wraps. */
/** @unique pm: !map, -> !map */
export function xaAirOptLDpCountOps(args: unknown, blkidx: unknown, pm: ReadonlyMap<unknown, unknown>): ReadonlyMap<unknown, unknown> {
  if ((!pairp(args))) {
    return pm;
  } else {
    const o = head(args);
    const tag = xaAirVOpTag(o);
    const bref = (al_eq(tag, sym("sw-arm")) ? xaAirVOpArg2(o) : o);
    const tname = ((pairp(bref) && al_eq(xaAirVOpTag(bref), sym("blk-ref"))) ? xaAirVOpArg1(bref) : null);
    const tid = ((tname === null) ? null : (blkidx.get(tname) ?? null));
    return xaAirOptLDpCountOps(tail(args), blkidx, (
      (tid === null)
        ? pm
        : (() => {
          const c = (pm.get(tid) ?? null);
          return mapPut(pm, tid, al_wrap((((c === null) ? 0n : c) + 1n)));
        })()
    ));
  }
}

/** Scans instructions i..n-1 of a block to count abnormal edges (`h.case`/`h.catch.enter`) into `!map` `pm`. */
/** @unique pm: !map, -> !map */
export function xaAirOptLDpCountInsts(insts: readonly unknown[], i: bigint, n: bigint, blkidx: unknown, pm: ReadonlyMap<unknown, unknown>): ReadonlyMap<unknown, unknown> {
  if ((i >= n)) {
    return pm;
  } else {
    const ins = al_vec_ref(insts, i);
    const op0 = xaAirInstOp(ins);
    const op = (stringp(op0) ? op0 : al_str(op0));
    return xaAirOptLDpCountInsts(insts, al_wrap((i + 1n)), n, blkidx, (
      ((al_len(op) > 1n) &&
        (al_at(op, 0n) === 104n) &&
        (al_equal(op, "h.case") || al_equal(op, "h.catch.enter")))
        ? xaAirOptLDpCountOps(xaAirInstArgs(ins), blkidx, pm)
        : pm
    ));
  }
}

/** Counts all incoming CFG edges for blocks b..nb-1 into `!map` `pm`; entry (0) and handler blocks are pinned to >= 2. */
/** @unique pm: !map, -> !map */
export function xaAirOptLDpPredCounts(blocks: readonly unknown[], b: bigint, nb: bigint, blkidx: unknown, pm: ReadonlyMap<unknown, unknown>): ReadonlyMap<unknown, unknown> {
  if ((b >= nb)) {
    return pm;
  } else {
    const blk = al_vec_ref(blocks, b);
    const insts = xaAirBlkInsts(blk);
    const tm = xaAirBlkTerm(blk);
    const pm1: ReadonlyMap<unknown, unknown> = xaAirOptLDpCountInsts(insts, 0n, al_len(insts), blkidx, (
      ((b === 0n) || al_truthy(xaAirOptTagsHasP(xaAirBlkAttrs(blk), "handler")))
        ? mapPut(pm, b, 2n)
        : pm
    )); // !unique
    return xaAirOptLDpPredCounts(blocks, al_wrap((b + 1n)), nb, blkidx, ((tm === null) ? pm1 : xaAirOptLDpCountOps(xaAirTermArgs(tm), blkidx, pm1)));
  }
}

/** True when SSA var `vx` is defined strictly after `vy` in RPO/instruction order (so `vy` dominates `vx`). */
export function xaAirOptLDpAfterP(vx: unknown, vy: unknown, valtbl: unknown, rpoPos: unknown): unknown {
  const ex = xaAirVValEntry(vx, valtbl);
  const ey = xaAirVValEntry(vy, valtbl);
  if (((ex === null) || (ey === null))) {
    return null;
  } else {
    const rx = xaAirOptRnGet(rpoPos, nth(3n, ex));
    const ry = xaAirOptRnGet(rpoPos, nth(3n, ey));
    return (
      al_bool((!(rx === null))) &&
      (
        al_bool((!(ry === null))) &&
        (al_bool((rx > ry)) || (al_bool((rx === ry)) && al_bool((nth(4n, ex) > nth(4n, ey)))))
      )
    );
  }
}

/** True when SSA var `v` has plain `i64` type and no special refinement facts. */
export function xaAirOptLDpPlainI64P(v: unknown, valtbl: unknown): unknown {
  const e = xaAirVValEntry(v, valtbl);
  return (
    (!(e === null))
      ? (al_truthy(xaAirVTypeIsP(nth(1n, e), "i64")) ? al_bool((nth(2n, e) === null)) : null)
      : null
  );
}

/** Chooses `(from-var . rep-opnd)` for an `a == b` branch predicate on plain `i64` operands, else nil. */
export function xaAirOptLDpEqPair(a: unknown, b: unknown, valtbl: unknown, rpoPos: unknown): unknown {
  const ta = xaAirVOpTag(a);
  const tb = xaAirVOpTag(b);
  if ((al_eq(ta, sym("var")) &&
    al_eq(tb, sym("imm-i")) &&
    al_truthy((() => {
      const k = xaAirVOpArg1(b);
      return (numberp(k) ? ((!f64p(k)) ? xaAirLFixnumFits(k) : null) : null);
    })()) &&
    al_truthy(xaAirOptLDpPlainI64P(xaAirVOpArg1(a), valtbl)))) {
    return cons(xaAirVOpArg1(a), b);
  } else if ((al_eq(tb, sym("var")) &&
    al_eq(ta, sym("imm-i")) &&
    al_truthy((() => {
      const k = xaAirVOpArg1(a);
      return (numberp(k) ? ((!f64p(k)) ? xaAirLFixnumFits(k) : null) : null);
    })()) &&
    al_truthy(xaAirOptLDpPlainI64P(xaAirVOpArg1(b), valtbl)))) {
    return cons(xaAirVOpArg1(b), a);
  } else if ((al_eq(ta, sym("var")) &&
    al_eq(tb, sym("var")) &&
    al_truthy((() => {
      const va = xaAirVOpArg1(a);
      const vb = xaAirVOpArg1(b);
      return (
        (!(al_equal(va, vb)))
          ? (al_truthy(xaAirOptLDpPlainI64P(va, valtbl)) ? xaAirOptLDpPlainI64P(vb, valtbl) : null)
          : null
      );
    })()))) {
    const va = xaAirVOpArg1(a);
    const vb = xaAirVOpArg1(b);
    if (al_truthy(xaAirOptLDpAfterP(va, vb, valtbl, rpoPos))) {
      return cons(va, b);
    } else if (al_truthy(xaAirOptLDpAfterP(vb, va, valtbl, rpoPos))) {
      return cons(vb, a);
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** True when instruction `(op attrs)` is an AIR-L/SIMD non-call op that cannot trigger GC (plain ALU, load, store, etc.). */
export function xaAirOptLDpNoncallNogcP(op: unknown, attrs: unknown): unknown {
  return (
    (!al_truthy(xaAirOptGvnSpecialAttrsP(attrs)))
      ? (
        (al_len(op) >= 3n)
          ? (
            ((al_at(op, 0n) === 108n) || (al_at(op, 0n) === 118n))
              ? (
                (al_at(op, 1n) === 46n)
                  ? (() => {
                    const info = xaAirOpInfo(op);
                    return (
                      al_bool((!(info === null))) &&
                      (
                        al_equal(nth(0n, info), "l") &&
                        (
                          al_bool(((nth(4n, info) & 156n) === 0n)) &&
                          (
                            al_bool(((nth(5n, info) & 193n) === 0n)) &&
                            (
                              al_bool((!(al_equal(op, "l.gc.check")))) &&
                              (al_bool((!(al_equal(op, "l.store.wb")))) && al_bool((!(al_equal(op, "l.sys")))))
                            )
                          )
                        )
                      )
                    );
                  })()
                  : null
              )
              : null
          )
          : null
      )
      : null
  );
}

/** True when `call.rt` has explicit `("nogc" t)`, zero GC/alloc/io effects, and no safepoint attribute. */
export function xaAirOptLDpNogcCallP(op: unknown, attrs: unknown): unknown {
  return (
    al_equal(op, "call.rt")
      ? (
        pairp(attrs)
          ? (
            al_truthy((() => {
              const ng = xaAirVGetAttr(attrs, "nogc");
              return (al_bool((!(ng === null))) && al_bool((!(tail(ng) === null))));
            })())
              ? (
                al_bool(((tail(xaAirVAttrEffMask(attrs, 0n, null)) & 28n) === 0n)) &&
                al_bool((!(al_truthy(xaAirVHasAttrP(attrs, "safepoint")))))
              )
              : null
          )
          : null
      )
      : null
  );
}

/** Key for pure `l.ptr.add` (base var + offset var/imm) or nil. */
export function xaAirOptLDpPtrKey(args: unknown): unknown {
  if ((!(pairp(args) && pairp(tail(args))))) {
    return null;
  } else {
    const a = head(args);
    const b = nth(1n, args);
    if ((!(al_eq(xaAirVOpTag(a), sym("var"))))) {
      return null;
    } else {
      const bn = xaAirVOpArg1(a);
      const tb = xaAirVOpTag(b);
      if (al_eq(tb, sym("var"))) {
        return ("v" + al_str(al_len(bn)) + ":" + bn + xaAirVOpArg1(b));
      } else if (al_eq(tb, sym("imm-i"))) {
        return ("i" + al_str(xaAirVOpArg1(b)) + ":" + bn);
      } else {
        return null;
      }
    }
  }
}

/** Key for pure `l.add` of an `i64` var and a small integer immediate, else nil. */
export function xaAirOptLDpAddKey(args: unknown): unknown {
  if ((!(pairp(args) && pairp(tail(args))))) {
    return null;
  } else {
    const a = head(args);
    const b = nth(1n, args);
    if ((al_eq(xaAirVOpTag(a), sym("var")) &&
      al_eq(xaAirVOpTag(b), sym("imm-i")) &&
      numberp(xaAirVOpArg1(b)) &&
      (!f64p(xaAirVOpArg1(b))))) {
      return (al_str(xaAirVOpArg1(b)) + ":" + xaAirVOpArg1(a));
    } else if ((al_eq(xaAirVOpTag(b), sym("var")) &&
      al_eq(xaAirVOpTag(a), sym("imm-i")) &&
      numberp(xaAirVOpArg1(a)) &&
      (!f64p(xaAirVOpArg1(a))))) {
      return (al_str(xaAirVOpArg1(a)) + ":" + xaAirVOpArg1(b));
    } else {
      return null;
    }
  }
}

/** Applies both global CSE substitutions (`gsubst`) and local path-conditioned substitutions (`lsubst`) to `ins`. */
export function xaAirOptLDpSubstInst(ins: unknown, gsubst: unknown, lsubst: unknown): unknown {
  const i1 = ((al_len(gsubst) === 0n) ? ins : xaAirOptSubstInst(ins, gsubst));
  if ((al_len(lsubst) === 0n)) {
    return i1;
  } else {
    return xaAirOptSubstInst(i1, lsubst);
  }
}

/** Applies both `gsubst` and `lsubst` to terminator `term`. */
export function xaAirOptLDpSubstTerm(term: unknown, gsubst: unknown, lsubst: unknown): unknown {
  const t1 = ((al_len(gsubst) === 0n) ? term : xaAirOptSubstTerm(term, gsubst));
  if ((al_len(lsubst) === 0n)) {
    return t1;
  } else {
    return xaAirOptSubstTerm(t1, lsubst);
  }
}

/** Records `ubnd` and `add1-of-zext32` metadata for a kept `l.add` instruction on `i64`. */
export function xaAirOptLDpAddMeta(d0: unknown, args: unknown, ubnd: unknown, zext32: unknown, add1: unknown): unknown {
  const a = head(args);
  const b = nth(1n, args);
  const av = (al_eq(xaAirVOpTag(a), sym("var")) ? xaAirVOpArg1(a) : null);
  const bv = (al_eq(xaAirVOpTag(b), sym("var")) ? xaAirVOpArg1(b) : null);
  const ai = (al_eq(xaAirVOpTag(a), sym("imm-i")) ? xaAirVOpArg1(a) : null);
  const bi = (al_eq(xaAirVOpTag(b), sym("imm-i")) ? xaAirVOpArg1(b) : null);
  const baseV = (((!(av === null)) && numberp(bi) && (!f64p(bi))) ? av : (((!(bv === null)) && numberp(ai) && (!f64p(ai))) ? bv : null));
  const cImm = (((!(av === null)) && numberp(bi) && (!f64p(bi))) ? bi : (((!(bv === null)) && numberp(ai) && (!f64p(ai))) ? ai : null));
  const ub0 = ((baseV === null) ? null : (ubnd.get(baseV) ?? null));
  const ubnd1 = (
    ((!(ub0 === null)) && (cImm >= 0n) && ((ub0 + cImm) <= 4294967295n))
      ? mapPut(ubnd, d0, (ub0 + cImm))
      : ubnd
  );
  const add11 = (((!(baseV === null)) && (cImm === 1n) && zext32.has(baseV)) ? mapPut(add1, d0, baseV) : add1);
  return cons(ubnd1, add11);
}

/** True when `(op args)` produces a value proven in `[0, 4294967295]` (u32-bounded). */
export function xaAirOptLDpU32OpP(op: unknown, args: unknown, valtbl: unknown): unknown {
  return al_or(
    (
      al_equal(op, "l.zext")
        ? (
          pairp(args)
            ? (
              pairp(tail(args))
                ? (() => {
                  const sty = al_str(xaAirVOpType(nth(1n, args), valtbl));
                  return (al_equal(sty, "i32") || (al_equal(sty, "i16") || (al_equal(sty, "i8") || al_equal(sty, "b1"))));
                })()
                : null
            )
            : null
        )
        : null
    ),
    () => (
      al_equal(op, "l.and")
        ? (
          pairp(args)
            ? (
              pairp(tail(args))
                ? (() => {
                  const b = nth(1n, args);
                  return (
                    al_eq(xaAirVOpTag(b), sym("imm-i")) &&
                    (
                      numberp(xaAirVOpArg1(b)) &&
                      (
                        al_bool((!f64p(xaAirVOpArg1(b)))) &&
                        (al_bool((xaAirVOpArg1(b) >= 0n)) && al_bool((xaAirVOpArg1(b) <= 4294967295n)))
                      )
                    )
                  );
                })()
                : null
            )
            : null
        )
        : null
    )
  );
}

/** Empty 8-slot dom-prop state `#(lsubst ubnd zext32 add1 ptr-m add-m cmp-m srng)`. */
// local
function xaAirOptLDpEmptySt(): unknown {
  return [new Map(), new Map(), new Map(), new Map(), new Map(), new Map(), new Map(), new Map()];
}

/** True when no instruction in `insts[i..n)` can trigger GC or a safepoint (allows preserving `ptr-m` across `idom`). */
// local
function xaAirOptLDpBlkNogcP(insts: readonly unknown[], i: bigint, n: bigint): unknown {
  if ((i >= n)) {
    return true;
  } else {
    const ins = al_vec_ref(insts, i);
    const op = al_str(xaAirInstOp(ins));
    const attrs = xaAirInstAttrs(ins);
    if ((al_truthy(xaAirOptLDpNoncallNogcP(op, attrs)) || al_truthy(xaAirOptLDpNogcCallP(op, attrs)))) {
      return xaAirOptLDpBlkNogcP(insts, al_wrap((i + 1n)), n);
    } else {
      return null;
    }
  }
}

/** True when every block in `blocks[b..nb)` is completely GC-free (no safepoints, allocs, or GC calls). */
// local
function xaAirOptLDpFnNogcP(blocks: readonly unknown[], b: bigint, nb: bigint): unknown {
  if ((b >= nb)) {
    return true;
  } else {
    const insts = xaAirBlkInsts(al_vec_ref(blocks, b));
    if (al_truthy(xaAirOptLDpBlkNogcP(insts, 0n, al_len(insts)))) {
      return xaAirOptLDpFnNogcP(blocks, al_wrap((b + 1n)), nb);
    } else {
      return null;
    }
  }
}

/** Strips mutable CSE maps from `st`; keeps pure `ptr-m`/`add-m` across `idom`/loops only in GC-free `no-tc` functions. */
// local
function xaAirOptLDpPureSt(st: unknown, nogcNotcP: unknown): unknown {
  return [
    al_at(st, 0n),
    al_at(st, 1n),
    al_at(st, 2n),
    al_at(st, 3n),
    (al_truthy(nogcNotcP) ? al_at(st, 4n) : new Map()),
    (al_truthy(nogcNotcP) ? al_at(st, 5n) : new Map()),
    al_at(st, 6n),
    al_at(st, 7n)
  ];
}

/** True when `opnd` is an `i64` SSA variable or signed 64-bit integer immediate. */
export function xaAirOptLDpI64OpP(opnd: unknown, valtbl: unknown): unknown {
  const tg = xaAirVOpTag(opnd);
  if (al_eq(tg, sym("imm-i"))) {
    return xaAirOptKbWordP(xaAirVOpArg1(opnd));
  } else if (al_eq(tg, sym("var"))) {
    return xaAirVTypeIsP(xaAirVValType(xaAirVOpArg1(opnd), valtbl), "i64");
  } else {
    return null;
  }
}

/** Signed interval `(lo . hi)` (nil = unbounded) for an `i64` operand under `srng`, else nil. */
export function xaAirOptLDpOpSrng(opnd: unknown, srng: unknown): unknown {
  const tg = xaAirVOpTag(opnd);
  if (al_eq(tg, sym("imm-i"))) {
    const k = xaAirVOpArg1(opnd);
    if (al_truthy(xaAirOptKbWordP(k))) {
      return cons(k, k);
    } else {
      return null;
    }
  } else if (al_eq(tg, sym("var"))) {
    return (srng.get(xaAirVOpArg1(opnd)) ?? null);
  } else {
    return null;
  }
}

/** Intersects `[nlo, nhi]` into `srng[vn]` (ignoring contradictory intervals where `lo > hi`). */
export function xaAirOptLDpSrngTighten(srng: unknown, vn: unknown, nlo: unknown, nhi: unknown): unknown {
  if (((nlo === null) && (nhi === null))) {
    return srng;
  } else {
    const old = (srng.get(vn) ?? null);
    const olo = ((old === null) ? null : head(old));
    const ohi = ((old === null) ? null : tail(old));
    const lo = ((olo === null) ? nlo : ((nlo === null) ? olo : ((nlo > olo) ? nlo : olo)));
    const hi = ((ohi === null) ? nhi : ((nhi === null) ? ohi : ((nhi < ohi) ? nhi : ohi)));
    if (((!(lo === null)) && (!(hi === null)) && (lo > hi))) {
      return srng;
    } else {
      return mapPut(srng, vn, cons(lo, hi));
    }
  }
}

/**
 * Wrapping-safe signed interval shift by constant `delta` (`var + delta` on 64-bit signed i64).
 * Pre-checks operand bounds before adding so intermediate sums never exceed signed 64-bit range.
 */
// local
function xaAirOptLDpSrngShift(old: unknown, delta: unknown): unknown {
  if (((old === null) || (!al_truthy(xaAirOptKbWordP(delta))))) {
    return null;
  } else {
    const olo = head(old);
    const ohi = tail(old);
    if ((((!(olo === null)) && (!al_truthy(xaAirOptKbWordP(olo)))) ||
      ((!(ohi === null)) && (!al_truthy(xaAirOptKbWordP(ohi)))) ||
      ((!(olo === null)) && (!(ohi === null)) && (olo > ohi)))) {
      return null;
    } else if ((delta === 0n)) {
      return old;
    } else if ((delta < 0n)) {
      if (((!(olo === null)) && (olo >= (-9223372036854775808n - delta)))) {
        const lo = (olo + delta);
        const hi = ((ohi === null) ? (9223372036854775807n + delta) : (ohi + delta));
        if ((lo <= hi)) {
          return cons(lo, hi);
        } else {
          return null;
        }
      } else {
        return null;
      }
    } else {
      if (((!(ohi === null)) && (ohi <= (9223372036854775807n - delta)))) {
        const lo = ((olo === null) ? (-9223372036854775808n + delta) : (olo + delta));
        const hi = (ohi + delta);
        if ((lo <= hi)) {
          return cons(lo, hi);
        } else {
          return null;
        }
      } else {
        return null;
      }
    }
  }
}

/** Updates `srng` for one `i64`-producing instruction (`l.add`/`l.sub`/`l.and`/`l.zext`/`l.shl`/`l.shr`/`l.ctz`/`l.clz`/`l.popcnt`). */
export function xaAirOptLDpSrngInst(d0: unknown, op: unknown, args: unknown, valtbl: unknown, srng: unknown): unknown {
  const c2 = (
    ((al_len(op) >= 5n) && (al_at(op, 0n) === 108n) && (al_at(op, 1n) === 46n))
      ? al_at(op, 2n)
      : 0n
  );
  if ((!((c2 === 97n) ||
    (c2 === 115n) ||
    (c2 === 122n) ||
    (c2 === 99n) ||
    (c2 === 112n) ||
    (c2 === 110n) ||
    (c2 === 118n)))) {
    return srng;
  } else if (al_equal(op, "l.val.bits")) {
    if ((pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("var")))) {
      const vn = xaAirVOpArg1(head(args));
      const fs = xaAirVValFacts(vn, valtbl);
      const rg = (al_truthy(xaAirVHasFactP(fs, "fix")) ? xaAirOptKbParamRng(fs) : null);
      if (((!(rg === null)) &&
        ((head(rg) * 8n) >= -9223372036854775808n) &&
        ((tail(rg) * 8n) <= 9223372036854775807n))) {
        return mapPut(srng, d0, cons((head(rg) * 8n), (tail(rg) * 8n)));
      } else {
        return srng;
      }
    } else {
      return srng;
    }
  } else if ((al_equal(op, "l.ctz") || al_equal(op, "l.clz") || al_equal(op, "l.popcnt"))) {
    return mapPut(srng, d0, cons(0n, 64n));
  } else if ((al_equal(op, "l.neg") && pairp(args))) {
    const old = xaAirOptLDpOpSrng(head(args), srng);
    if (((!(old === null)) &&
      (!(head(old) === null)) &&
      (!(tail(old) === null)) &&
      (head(old) > -9223372036854775808n))) {
      return mapPut(srng, d0, cons((0n - tail(old)), (0n - head(old))));
    } else {
      return srng;
    }
  } else if ((!(pairp(args) && pairp(tail(args))))) {
    return srng;
  } else if ((al_equal(op, "l.add") || al_equal(op, "l.sub"))) {
    const a = head(args);
    const b = nth(1n, args);
    const subP = al_equal(op, "l.sub");
    const ta = xaAirVOpTag(a);
    const tb = xaAirVOpTag(b);
    if ((al_eq(ta, sym("imm-i")) &&
      al_eq(tb, sym("imm-i")) &&
      al_truthy(xaAirOptKbWordP(xaAirVOpArg1(a))) &&
      al_truthy(xaAirOptKbWordP(xaAirVOpArg1(b))))) {
      const v = xaAirOptKbWrap((al_truthy(subP) ? (xaAirVOpArg1(a) - xaAirVOpArg1(b)) : (xaAirVOpArg1(a) + xaAirVOpArg1(b))));
      return mapPut(srng, d0, cons(v, v));
    } else if ((al_eq(ta, sym("var")) &&
      al_eq(tb, sym("imm-i")) &&
      al_truthy(xaAirOptKbWordP(xaAirVOpArg1(b))))) {
      const k = xaAirVOpArg1(b);
      const r = (
        (al_truthy(subP) && (k === -9223372036854775808n))
          ? null
          : xaAirOptLDpSrngShift((srng.get(xaAirVOpArg1(a)) ?? null), (al_truthy(subP) ? (0n - k) : k))
      );
      if ((r === null)) {
        return srng;
      } else {
        return mapPut(srng, d0, r);
      }
    } else if (((!al_truthy(subP)) &&
      al_eq(tb, sym("var")) &&
      al_eq(ta, sym("imm-i")) &&
      al_truthy(xaAirOptKbWordP(xaAirVOpArg1(a))))) {
      const r = xaAirOptLDpSrngShift((srng.get(xaAirVOpArg1(b)) ?? null), xaAirVOpArg1(a));
      if ((r === null)) {
        return srng;
      } else {
        return mapPut(srng, d0, r);
      }
    } else if ((al_eq(ta, sym("var")) && al_eq(tb, sym("var")))) {
      const r = xaAirOptLDpSrngBinop(subP, (srng.get(xaAirVOpArg1(a)) ?? null), (srng.get(xaAirVOpArg1(b)) ?? null));
      if ((r === null)) {
        return srng;
      } else {
        return mapPut(srng, d0, r);
      }
    } else {
      return srng;
    }
  } else if (al_equal(op, "l.and")) {
    const a = head(args);
    const b = nth(1n, args);
    const k = ((al_eq(xaAirVOpTag(b), sym("imm-i")) &&
      al_truthy(xaAirOptKbWordP(xaAirVOpArg1(b))) &&
      (xaAirVOpArg1(b) >= 0n)) ? xaAirVOpArg1(b) : ((al_eq(xaAirVOpTag(a), sym("imm-i")) &&
      al_truthy(xaAirOptKbWordP(xaAirVOpArg1(a))) &&
      (xaAirVOpArg1(a) >= 0n)) ? xaAirVOpArg1(a) : null));
    if ((k === null)) {
      return srng;
    } else {
      return mapPut(srng, d0, cons(0n, k));
    }
  } else if (al_equal(op, "l.zext")) {
    const w = xaAirOptKbWidth(xaAirVOpType(nth(1n, args), valtbl));
    if ((w > 0n)) {
      return mapPut(srng, d0, cons(0n, (xaAirOptKbPow2(w) - 1n)));
    } else {
      return srng;
    }
  } else if (al_equal(op, "l.sext")) {
    const w = xaAirOptKbWidth(xaAirVOpType(nth(1n, args), valtbl));
    if ((w > 0n)) {
      const h = xaAirOptKbPow2(al_wrap((w - 1n)));
      return mapPut(srng, d0, cons((0n - h), (h - 1n)));
    } else {
      return srng;
    }
  } else if ((al_equal(op, "l.shl") &&
    al_eq(xaAirVOpTag(head(args)), sym("var")) &&
    al_eq(xaAirVOpTag(nth(1n, args)), sym("imm-i")) &&
    al_truthy(xaAirOptKbWordP(xaAirVOpArg1(nth(1n, args)))))) {
    const k = xaAirOptKbShcount(xaAirVOpArg1(nth(1n, args)));
    const old = (srng.get(xaAirVOpArg1(head(args))) ?? null);
    if (((!(old === null)) && (!(head(old) === null)) && (!(tail(old) === null)) && (k <= 62n))) {
      const p2 = xaAirOptKbPow2(k);
      const lo = (head(old) * p2);
      const hi = (tail(old) * p2);
      if (((lo >= -9223372036854775808n) && (hi <= 9223372036854775807n))) {
        return mapPut(srng, d0, cons(lo, hi));
      } else {
        return srng;
      }
    } else {
      return srng;
    }
  } else if ((al_equal(op, "l.sar") &&
    al_eq(xaAirVOpTag(nth(1n, args)), sym("imm-i")) &&
    al_truthy(xaAirOptKbWordP(xaAirVOpArg1(nth(1n, args)))))) {
    const k = xaAirOptKbShcount(xaAirVOpArg1(nth(1n, args)));
    const old = xaAirOptLDpOpSrng(head(args), srng);
    const lo0 = (((!(old === null)) && (!(head(old) === null))) ? head(old) : -9223372036854775808n);
    const hi0 = (((!(old === null)) && (!(tail(old) === null))) ? tail(old) : 9223372036854775807n);
    return mapPut(srng, d0, cons(xaAirDpSarExact(lo0, k), xaAirDpSarExact(hi0, k)));
  } else if ((al_equal(op, "l.shr") &&
    al_eq(xaAirVOpTag(nth(1n, args)), sym("imm-i")) &&
    al_truthy(xaAirOptKbWordP(xaAirVOpArg1(nth(1n, args)))))) {
    const k = xaAirOptKbShcount(xaAirVOpArg1(nth(1n, args)));
    if ((k >= 1n)) {
      const old = xaAirOptLDpOpSrng(head(args), srng);
      const nn = (al_bool((!(old === null))) && (al_bool((!(head(old) === null))) && al_bool((head(old) >= 0n))));
      const nlo = (al_truthy(nn) ? xaAirOptKbShr(head(old), k) : 0n);
      const nhi = (
        (al_truthy(nn) && (!(tail(old) === null)))
          ? xaAirOptKbShr(tail(old), k)
          : (xaAirOptKbPow2(al_wrap((64n - k))) - 1n)
      );
      return mapPut(srng, d0, cons(nlo, nhi));
    } else {
      return srng;
    }
  } else {
    return srng;
  }
}

/** Evaluates an `i64` comparison `op` on intervals `ra`/`rb`; returns `'true`, `'false`, or nil. */
export function xaAirOptLDpEvalSrngCmp(op: unknown, a: unknown, b: unknown, srng: unknown): unknown {
  const ra = xaAirOptLDpOpSrng(a, srng);
  const rb = xaAirOptLDpOpSrng(b, srng);
  if (((ra === null) && (rb === null))) {
    return null;
  } else {
    const alo = ((ra === null) ? null : head(ra));
    const ahi = ((ra === null) ? null : tail(ra));
    const blo = ((rb === null) ? null : head(rb));
    const bhi = ((rb === null) ? null : tail(rb));
    const nn = (
      al_bool((!(alo === null))) &&
      (al_bool((alo >= 0n)) && (al_bool((!(blo === null))) && al_bool((blo >= 0n))))
    );
    const sop = ((al_truthy(nn) && al_equal(op, "l.ult")) ? "l.lt" : ((al_truthy(nn) && al_equal(op, "l.ule")) ? "l.le" : ((al_truthy(nn) && al_equal(op, "l.ugt")) ? "l.gt" : ((al_truthy(nn) && al_equal(op, "l.uge")) ? "l.ge" : op))));
    if (al_equal(sop, "l.lt")) {
      if (((!(ahi === null)) && (!(blo === null)) && (ahi < blo))) {
        return sym("true");
      } else if (((!(alo === null)) && (!(bhi === null)) && (alo >= bhi))) {
        return sym("false");
      } else {
        return null;
      }
    } else if (al_equal(sop, "l.le")) {
      if (((!(ahi === null)) && (!(blo === null)) && (ahi <= blo))) {
        return sym("true");
      } else if (((!(alo === null)) && (!(bhi === null)) && (alo > bhi))) {
        return sym("false");
      } else {
        return null;
      }
    } else if (al_equal(sop, "l.gt")) {
      if (((!(alo === null)) && (!(bhi === null)) && (alo > bhi))) {
        return sym("true");
      } else if (((!(ahi === null)) && (!(blo === null)) && (ahi <= blo))) {
        return sym("false");
      } else {
        return null;
      }
    } else if (al_equal(sop, "l.ge")) {
      if (((!(alo === null)) && (!(bhi === null)) && (alo >= bhi))) {
        return sym("true");
      } else if (((!(ahi === null)) && (!(blo === null)) && (ahi < blo))) {
        return sym("false");
      } else {
        return null;
      }
    } else if ((al_equal(sop, "l.eq") || al_equal(sop, "l.ne"))) {
      const eqp = al_equal(sop, "l.eq");
      if (((!(alo === null)) &&
        (!(ahi === null)) &&
        (!(blo === null)) &&
        (!(bhi === null)) &&
        (alo === ahi) &&
        (blo === bhi) &&
        (alo === blo))) {
        if (al_truthy(eqp)) {
          return sym("true");
        } else {
          return sym("false");
        }
      } else if ((((!(ahi === null)) && (!(blo === null)) && (ahi < blo)) ||
        ((!(bhi === null)) && (!(alo === null)) && (bhi < alo)))) {
        if (al_truthy(eqp)) {
          return sym("false");
        } else {
          return sym("true");
        }
      } else {
        return null;
      }
    } else {
      return null;
    }
  }
}

/** Logical negation of a comparison opcode string for false-edge refinement. */
// local
function xaAirOptLDpNegCmp(op: unknown): unknown {
  if (al_equal(op, "l.lt")) {
    return "l.ge";
  } else if (al_equal(op, "l.ge")) {
    return "l.lt";
  } else if (al_equal(op, "l.le")) {
    return "l.gt";
  } else if (al_equal(op, "l.gt")) {
    return "l.le";
  } else if (al_equal(op, "l.ult")) {
    return "l.uge";
  } else if (al_equal(op, "l.uge")) {
    return "l.ult";
  } else if (al_equal(op, "l.ule")) {
    return "l.ugt";
  } else if (al_equal(op, "l.ugt")) {
    return "l.ule";
  } else if (al_equal(op, "l.eq")) {
    return "l.ne";
  } else if (al_equal(op, "l.ne")) {
    return "l.eq";
  } else {
    return "";
  }
}

/** Refines `srng` from an `i64` comparison `(op a b)` holding with polarity `pol`. */
export function xaAirOptLDpSrngEdge(cinfo: unknown, pol: unknown, valtbl: unknown, srng: unknown): unknown {
  const op0 = head(cinfo);
  const op = (al_truthy(pol) ? op0 : xaAirOptLDpNegCmp(op0));
  const a = nth(1n, cinfo);
  const b = nth(2n, cinfo);
  if ((!(al_truthy(xaAirOptLDpI64OpP(a, valtbl)) && al_truthy(xaAirOptLDpI64OpP(b, valtbl))))) {
    return srng;
  } else {
    const ra = xaAirOptLDpOpSrng(a, srng);
    const rb = xaAirOptLDpOpSrng(b, srng);
    const av = (
      (al_eq(xaAirVOpTag(a), sym("var")) && al_truthy(xaAirOptLDpPlainI64P(xaAirVOpArg1(a), valtbl)))
        ? xaAirVOpArg1(a)
        : null
    );
    const bv = (
      (al_eq(xaAirVOpTag(b), sym("var")) && al_truthy(xaAirOptLDpPlainI64P(xaAirVOpArg1(b), valtbl)))
        ? xaAirVOpArg1(b)
        : null
    );
    const alo = ((ra === null) ? null : head(ra));
    const ahi = ((ra === null) ? null : tail(ra));
    const blo = ((rb === null) ? null : head(rb));
    const bhi = ((rb === null) ? null : tail(rb));
    if (al_equal(op, "l.lt")) {
      const s1 = (
        (al_truthy(av) && (!(bhi === null)) && (bhi > -9223372036854775808n))
          ? xaAirOptLDpSrngTighten(srng, av, null, (bhi - 1n))
          : srng
      );
      if ((al_truthy(bv) && (!(alo === null)) && (alo < 9223372036854775807n))) {
        return xaAirOptLDpSrngTighten(s1, bv, (alo + 1n), null);
      } else {
        return s1;
      }
    } else if (al_equal(op, "l.le")) {
      const s1 = ((al_truthy(av) && (!(bhi === null))) ? xaAirOptLDpSrngTighten(srng, av, null, bhi) : srng);
      if ((al_truthy(bv) && (!(alo === null)))) {
        return xaAirOptLDpSrngTighten(s1, bv, alo, null);
      } else {
        return s1;
      }
    } else if (al_equal(op, "l.gt")) {
      return xaAirOptLDpSrngEdge(["l.lt", b, a], true, valtbl, srng);
    } else if (al_equal(op, "l.ge")) {
      return xaAirOptLDpSrngEdge(["l.le", b, a], true, valtbl, srng);
    } else if (al_equal(op, "l.ult")) {
      const s1 = (
        (al_truthy(av) &&
          (!(blo === null)) &&
          (blo >= 0n) &&
          (!(bhi === null)) &&
          (bhi >= 1n) &&
          (bhi <= 9223372036854775807n))
          ? xaAirOptLDpSrngTighten(srng, av, 0n, (bhi - 1n))
          : srng
      );
      if ((al_truthy(bv) &&
        (!(alo === null)) &&
        (alo >= 0n) &&
        (!(blo === null)) &&
        (blo >= 0n) &&
        (alo < 9223372036854775807n))) {
        return xaAirOptLDpSrngTighten(s1, bv, (alo + 1n), null);
      } else {
        return s1;
      }
    } else if (al_equal(op, "l.ule")) {
      const s1 = (
        (al_truthy(av) &&
          (!(blo === null)) &&
          (blo >= 0n) &&
          (!(bhi === null)) &&
          (bhi >= 0n) &&
          (bhi <= 9223372036854775807n))
          ? xaAirOptLDpSrngTighten(srng, av, 0n, bhi)
          : srng
      );
      if ((al_truthy(bv) && (!(alo === null)) && (alo >= 0n) && (!(blo === null)) && (blo >= 0n))) {
        return xaAirOptLDpSrngTighten(s1, bv, alo, null);
      } else {
        return s1;
      }
    } else if (al_equal(op, "l.ugt")) {
      const s1 = (
        (al_truthy(bv) &&
          (!(alo === null)) &&
          (alo >= 0n) &&
          (!(ahi === null)) &&
          (ahi >= 1n) &&
          (ahi <= 9223372036854775807n))
          ? xaAirOptLDpSrngTighten(srng, bv, 0n, (ahi - 1n))
          : srng
      );
      if ((al_truthy(av) &&
        (!(alo === null)) &&
        (alo >= 0n) &&
        (!(blo === null)) &&
        (blo >= 0n) &&
        (blo < 9223372036854775807n))) {
        return xaAirOptLDpSrngTighten(s1, av, (blo + 1n), null);
      } else {
        return s1;
      }
    } else if (al_equal(op, "l.uge")) {
      const s1 = (
        (al_truthy(bv) &&
          (!(alo === null)) &&
          (alo >= 0n) &&
          (!(ahi === null)) &&
          (ahi >= 0n) &&
          (ahi <= 9223372036854775807n))
          ? xaAirOptLDpSrngTighten(srng, bv, 0n, ahi)
          : srng
      );
      if ((al_truthy(av) && (!(alo === null)) && (alo >= 0n) && (!(blo === null)) && (blo >= 0n))) {
        return xaAirOptLDpSrngTighten(s1, av, blo, null);
      } else {
        return s1;
      }
    } else if (al_equal(op, "l.eq")) {
      const s1 = ((al_truthy(av) && (!(rb === null))) ? xaAirOptLDpSrngTighten(srng, av, blo, bhi) : srng);
      if ((al_truthy(bv) && (!(ra === null)))) {
        return xaAirOptLDpSrngTighten(s1, bv, alo, ahi);
      } else {
        return s1;
      }
    } else {
      return srng;
    }
  }
}

/** Key for pure `l.add`/`l.sub` of an `i64` var and an integer immediate, normalized to `delta:var`. */
// local
function xaAirOptLDpSubKey(args: unknown): unknown {
  if ((pairp(args) &&
    pairp(tail(args)) &&
    al_eq(xaAirVOpTag(head(args)), sym("var")) &&
    al_eq(xaAirVOpTag(nth(1n, args)), sym("imm-i")))) {
    const k = xaAirVOpArg1(nth(1n, args));
    if ((al_truthy(xaAirOptKbWordP(k)) && (k > -9223372036854775808n))) {
      return (al_str((0n - k)) + ":" + xaAirVOpArg1(head(args)));
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** True when every predecessor of `tid` in `ps` is either `from-b` or dominated by `tid` (backedge). */
// local
function xaAirOptLDpAllEntryOrBeP(ps: unknown, fromB: unknown, tid: unknown, idom: unknown): unknown {
  if ((ps === null)) {
    return true;
  } else if (((head(ps) === fromB) || al_truthy(xaAirVDomP(tid, head(ps), idom)))) {
    return xaAirOptLDpAllEntryOrBeP(tail(ps), fromB, tid, idom);
  } else {
    return null;
  }
}

/** True when `from-b -> tid` is the unique non-backedge entry into natural loop header `tid`. */
export function xaAirOptLDpLoopEntryP(fromB: unknown, tid: unknown, predsM: unknown, idom: unknown): unknown {
  const ps = (predsM.get(tid) ?? null);
  return (
    pairp(ps)
      ? (
        (!(al_truthy(xaAirVDomP(tid, fromB, idom))))
          ? xaAirOptLDpAllEntryOrBeP(ps, fromB, tid, idom)
          : null
      )
      : null
  );
}

/**
 * Walks instructions i..n-1 of one block updating local state `st = #(lsubst ubnd zext32 add1 ptr-m add-m cmp-m srng)`
 * and global CSE map `gsubst`. Returns `(new-insts st1 gsubst1 chg)`.
 */
export function xaAirOptLDpInsts(insts: readonly unknown[], i: bigint, n: bigint, st: unknown, gsubst: unknown, valtbl: unknown, noTcP: unknown, blocks: unknown, acc: unknown, chg: unknown): unknown {
  if ((i >= n)) {
    return [(al_truthy(chg) ? xaAirListToVec(reverse(acc)) : insts), st, gsubst, chg];
  } else {
    const lsubst = al_at(st, 0n);
    const ubnd = al_at(st, 1n);
    const zext32 = al_at(st, 2n);
    const add1 = al_at(st, 3n);
    const ptrM = al_at(st, 4n);
    const addM = al_at(st, 5n);
    const cmpM = al_at(st, 6n);
    const srng = al_at(st, 7n);
    const orig = al_vec_ref(insts, i);
    const ins = xaAirOptLDpSubstInst(orig, gsubst, lsubst);
    const subChg = (al_truthy(chg) ? chg : al_bool((!(al_eq(orig, ins)))));
    const dsts = xaAirInstDsts(ins);
    const one = (pairp(dsts) && al_bool((tail(dsts) === null)));
    const d0 = (al_truthy(one) ? xaAirVDstName(head(dsts)) : null);
    const dty0 = (al_truthy(one) ? xaAirVDstType(head(dsts)) : "");
    const dty = (stringp(dty0) ? dty0 : al_str(dty0));
    const op0 = xaAirInstOp(ins);
    const op = (stringp(op0) ? op0 : al_str(op0));
    const args = xaAirInstArgs(ins);
    const attrs = xaAirInstAttrs(ins);
    const facts = xaAirInstFacts(ins);
    const hasPtr = al_bool((al_len(ptrM) > 0n));
    const hasAdd = al_bool((al_len(addM) > 0n));
    const keepPtr = ((al_truthy(hasPtr) || al_truthy(hasAdd)) ? xaAirOptLDpNoncallNogcP(op, attrs) : true);
    const keepAdd = (al_truthy(keepPtr) ? keepPtr : (al_truthy(noTcP) ? xaAirOptLDpNogcCallP(op, attrs) : null));
    const ptrM0 = (((!al_truthy(hasPtr)) || al_truthy(keepPtr)) ? ptrM : new Map());
    const addM0 = (((!al_truthy(hasAdd)) || al_truthy(keepAdd)) ? addM : new Map());
    const srng1 = (
      (al_truthy(one) && al_equal(dty, "i64"))
        ? xaAirOptLDpSrngInst(d0, op, args, valtbl, srng)
        : srng
    );
    const dpEx = (
      (al_truthy(one) && al_equal(dty, "i64"))
        ? xaAirOptDpTrackI64(d0, op, args, valtbl, ptrM0, srng1)
        : null
    );
    const ptrM1 = ((dpEx === null) ? ptrM0 : head(dpEx));
    const srng2 = ((dpEx === null) ? srng1 : tail(dpEx));
    const keepAcc = (al_truthy(chg) ? cons(ins, acc) : (al_truthy(subChg) ? cons(ins, xaAirOptGvnPrefix(insts, 0n, i, null)) : null));
    if ((al_truthy(one) &&
      al_equal(op, "l.i64.to.ptr") &&
      al_equal(dty, "ptr") &&
      (facts === null) &&
      (attrs === null) &&
      pairp(args) &&
      al_eq(xaAirVOpTag(head(args)), sym("var")))) {
      const pk = ("pfi:" + xaAirVOpArg1(head(args)));
      const hit = (ptrM1.get(pk) ?? null);
      if ((!(hit === null))) {
        return xaAirOptLDpInsts(insts, al_wrap((i + 1n)), n, [lsubst, ubnd, zext32, add1, ptrM1, addM0, cmpM, srng], mapPut(gsubst, d0, [sym("var"), hit]), valtbl, noTcP, blocks, (al_truthy(chg) ? acc : xaAirOptGvnPrefix(insts, 0n, i, null)), true);
      } else {
        return xaAirOptLDpInsts(insts, al_wrap((i + 1n)), n, [lsubst, ubnd, zext32, add1, mapPut(ptrM1, pk, d0), addM0, cmpM, srng], gsubst, valtbl, noTcP, blocks, keepAcc, subChg);
      }
    } else if ((al_truthy(one) &&
      al_equal(op, "l.ptr.add") &&
      al_equal(dty, "ptr") &&
      (facts === null) &&
      (attrs === null))) {
      const pk = xaAirOptLDpPtrKey(args);
      const hit = ((pk === null) ? null : (ptrM1.get(pk) ?? null));
      if ((!(hit === null))) {
        return xaAirOptLDpInsts(insts, al_wrap((i + 1n)), n, [lsubst, ubnd, zext32, add1, ptrM1, addM0, cmpM, srng], mapPut(gsubst, d0, [sym("var"), hit]), valtbl, noTcP, blocks, (al_truthy(chg) ? acc : xaAirOptGvnPrefix(insts, 0n, i, null)), true);
      } else {
        return xaAirOptLDpInsts(insts, al_wrap((i + 1n)), n, [lsubst, ubnd, zext32, add1, ((pk === null) ? ptrM1 : mapPut(ptrM1, pk, d0)), addM0, cmpM, srng], gsubst, valtbl, noTcP, blocks, keepAcc, subChg);
      }
    } else if ((al_truthy(one) &&
      (al_equal(op, "l.add") || al_equal(op, "l.sub")) &&
      al_equal(dty, "i64") &&
      (facts === null) &&
      (attrs === null))) {
      const ak = (al_equal(op, "l.add") ? xaAirOptLDpAddKey(args) : xaAirOptLDpSubKey(args));
      const hit = ((ak === null) ? null : (addM0.get(ak) ?? null));
      if ((!(hit === null))) {
        return xaAirOptLDpInsts(insts, al_wrap((i + 1n)), n, [lsubst, ubnd, zext32, add1, ptrM1, addM0, cmpM, srng2], mapPut(gsubst, d0, [sym("var"), hit]), valtbl, noTcP, blocks, (al_truthy(chg) ? acc : xaAirOptGvnPrefix(insts, 0n, i, null)), true);
      } else {
        const am = (al_equal(op, "l.add") ? xaAirOptLDpAddMeta(d0, args, ubnd, zext32, add1) : cons(ubnd, add1));
        return xaAirOptLDpInsts(insts, al_wrap((i + 1n)), n, [
          lsubst,
          head(am),
          zext32,
          tail(am),
          ptrM1,
          ((ak === null) ? addM0 : mapPut(addM0, ak, d0)),
          cmpM,
          srng2
        ], gsubst, valtbl, noTcP, blocks, keepAcc, subChg);
      }
    } else if ((al_truthy(one) && al_equal(dty, "i64") && al_truthy(xaAirOptLDpU32OpP(op, args, valtbl)))) {
      return xaAirOptLDpInsts(insts, al_wrap((i + 1n)), n, [lsubst, ubnd, mapPut(zext32, d0, true), add1, ptrM1, addM0, cmpM, srng2], gsubst, valtbl, noTcP, blocks, keepAcc, subChg);
    } else if ((al_truthy(one) && al_equal(dty, "b1") && pairp(args) && pairp(tail(args)))) {
      const a0 = head(args);
      const a1 = nth(1n, args);
      const ubHit = (
        (al_len(ubnd) > 0n)
          ? (
            (al_equal(op, "l.ugt") || al_equal(op, "l.ule"))
              ? (
                al_eq(xaAirVOpTag(a0), sym("var"))
                  ? (
                    al_eq(xaAirVOpTag(a1), sym("imm-i"))
                      ? (() => {
                        const u = (ubnd.get(xaAirVOpArg1(a0)) ?? null);
                        const m = xaAirVOpArg1(a1);
                        return (al_bool((!(u === null))) && (numberp(m) && (al_bool((!f64p(m))) && al_bool((m >= u)))));
                      })()
                      : null
                  )
                  : null
              )
              : null
          )
          : null
      );
      const i64Cmp = (
        (!al_truthy(ubHit))
          ? (
            (attrs === null)
              ? (
                al_truthy(xaAirOptLCmpOpP(op))
                  ? (al_truthy(xaAirOptLDpI64OpP(a0, valtbl)) ? xaAirOptLDpI64OpP(a1, valtbl) : null)
                  : null
              )
              : null
          )
          : null
      );
      const sev0 = (
        (al_truthy(i64Cmp) &&
          ((al_len(srng) > 0n) ||
            (al_eq(xaAirVOpTag(a0), sym("imm-i")) && al_eq(xaAirVOpTag(a1), sym("imm-i")))))
          ? xaAirOptLDpEvalSrngCmp(op, a0, a1, srng)
          : null
      );
      const sev = (
        ((sev0 === null) &&
          al_truthy(i64Cmp) &&
          al_equal(op, "l.ult") &&
          (al_len(srng) > 0n) &&
          al_truthy(xaAirDpUltNonnegAddP(a0, a1, srng, blocks, valtbl)))
          ? sym("false")
          : sev0
      );
      const shl3Rw = (
        (al_truthy(ubHit) || (!(sev === null)))
          ? null
          : xaAirOptDpCmpShl3(op, a0, a1, attrs, ptrM1, blocks)
      );
      if (al_truthy(ubHit)) {
        const truth = al_equal(op, "l.ule");
        const nins = xaAirOptLB1FoldInst(dsts, xaAirInstSrc(ins), attrs, truth);
        return xaAirOptLDpInsts(insts, al_wrap((i + 1n)), n, [lsubst, ubnd, zext32, add1, ptrM1, addM0, mapPut(cmpM, d0, cons(sym("const"), truth)), srng], gsubst, valtbl, noTcP, blocks, cons(nins, (al_truthy(chg) ? acc : xaAirOptGvnPrefix(insts, 0n, i, null))), true);
      } else if ((!(sev === null))) {
        const truth = al_eq(sev, sym("true"));
        const nins = xaAirOptLB1FoldInst(dsts, xaAirInstSrc(ins), attrs, truth);
        return xaAirOptLDpInsts(insts, al_wrap((i + 1n)), n, [lsubst, ubnd, zext32, add1, ptrM1, addM0, mapPut(cmpM, d0, cons(sym("const"), truth)), srng], gsubst, valtbl, noTcP, blocks, cons(nins, (al_truthy(chg) ? acc : xaAirOptGvnPrefix(insts, 0n, i, null))), true);
      } else if ((!(shl3Rw === null))) {
        const nins = xaAirMkInst(
          dsts,
          nth(0n, shl3Rw),
          [nth(1n, shl3Rw), nth(2n, shl3Rw)],
          facts,
          xaAirInstSrc(ins),
          null
        );
        return xaAirOptLDpInsts(insts, al_wrap((i + 1n)), n, [lsubst, ubnd, zext32, add1, ptrM1, addM0, mapPut(cmpM, d0, shl3Rw), srng], gsubst, valtbl, noTcP, blocks, cons(nins, (al_truthy(chg) ? acc : xaAirOptGvnPrefix(insts, 0n, i, null))), true);
      } else if (((al_len(add1) > 0n) &&
        (al_equal(op, "l.ge") || al_equal(op, "l.lt")) &&
        (attrs === null) &&
        al_eq(xaAirVOpTag(a1), sym("var")) &&
        add1.has(xaAirVOpArg1(a1)))) {
        const yv = (add1.get(xaAirVOpArg1(a1)) ?? null);
        const nop = (al_equal(op, "l.ge") ? "l.gt" : "l.le");
        const nins = xaAirMkInst(dsts, nop, [a0, [sym("var"), yv]], facts, xaAirInstSrc(ins), attrs);
        return xaAirOptLDpInsts(insts, al_wrap((i + 1n)), n, [lsubst, ubnd, zext32, add1, ptrM1, addM0, mapPut(cmpM, d0, [nop, a0, [sym("var"), yv]]), srng], gsubst, valtbl, noTcP, blocks, cons(nins, (al_truthy(chg) ? acc : xaAirOptGvnPrefix(insts, 0n, i, null))), true);
      } else if (al_truthy(i64Cmp)) {
        return xaAirOptLDpInsts(insts, al_wrap((i + 1n)), n, [lsubst, ubnd, zext32, add1, ptrM1, addM0, mapPut(cmpM, d0, [op, a0, a1]), srng], gsubst, valtbl, noTcP, blocks, keepAcc, subChg);
      } else {
        const st1 = (
          (al_eq(ptrM1, ptrM) && al_eq(addM0, addM) && al_eq(srng2, srng))
            ? st
            : [lsubst, ubnd, zext32, add1, ptrM1, addM0, cmpM, srng2]
        );
        return xaAirOptLDpInsts(insts, al_wrap((i + 1n)), n, st1, gsubst, valtbl, noTcP, blocks, keepAcc, subChg);
      }
    } else {
      const st1 = (
        (al_eq(ptrM1, ptrM) && al_eq(addM0, addM) && al_eq(srng2, srng))
          ? st
          : [lsubst, ubnd, zext32, add1, ptrM1, addM0, cmpM, srng2]
      );
      return xaAirOptLDpInsts(insts, al_wrap((i + 1n)), n, st1, gsubst, valtbl, noTcP, blocks, keepAcc, subChg);
    }
  }
}

/** Substitutes `(var from) -> rep` inside one `blk-ref` operand's edge arguments. */
export function xaAirOptLDpSubstBref(bref: unknown, from: unknown, rep: unknown): unknown {
  if (((from === null) ||
    (!(al_eq(xaAirVOpTag(bref), sym("blk-ref")))) ||
    (xaAirVOpArg2(bref) === null))) {
    return bref;
  } else {
    const sm = mapPut(new Map(), from, rep);
    const oargs = xaAirVOpArg2(bref);
    const nargs = xaAirOptSubstOps(oargs, sm, null);
    if (al_equal(nargs, oargs)) {
      return bref;
    } else {
      return [sym("blk-ref"), xaAirVOpArg1(bref), nargs];
    }
  }
}

/**
 * Records edge-refined state for target `bref` when its target has 1 pred (binding param intervals from edge args),
 * or is a natural loop header whose sole non-backedge pred is `from-b` (seeding proven inductive IV intervals).
 */
export function xaAirOptLDpPushEdge(fromB: unknown, bref: unknown, cfg: unknown, st: unknown, inM: unknown): unknown {
  const blocks = al_at(cfg, 0n);
  const blkidx = al_at(cfg, 1n);
  const predCnt = al_at(cfg, 2n);
  const predsM = al_at(cfg, 3n);
  const idom = al_at(cfg, 4n);
  const hasHnd = al_at(cfg, 7n);
  const tname = xaAirVOpArg1(bref);
  const tid = (blkidx.get(tname) ?? null);
  const pc = ((tid === null) ? null : (predCnt.get(tid) ?? null));
  if (((!(pc === null)) && (pc === 1n))) {
    const ps = xaAirBlkParams(al_vec_ref(blocks, tid));
    const ea = xaAirVOpArg2(bref);
    const st1 = (
      (pairp(ps) && pairp(ea))
        ? vecSet(st, 7n, xaAirOptLDpBindParams(ps, ea, al_at(st, 7n), al_at(st, 7n)))
        : st
    );
    return mapPut(inM, tid, st1);
  } else if (((!al_truthy(hasHnd)) &&
    (!(tid === null)) &&
    (tid > 0n) &&
    (!(al_truthy(xaAirOptTagsHasP(xaAirBlkAttrs(al_vec_ref(blocks, tid)), "handler")))) &&
    al_truthy(xaAirOptLDpLoopEntryP(fromB, tid, predsM, idom)))) {
    const pst = xaAirOptLDpPureSt(st, al_at(cfg, 9n));
    const lsrng = xaAirOptLDpLoopSrng(fromB, tid, cfg, al_at(pst, 7n), al_at(pst, 6n));
    return mapPut(inM, tid, vecSet(pst, 7n, lsrng));
  } else {
    return inM;
  }
}

/**
 * Applies branch predicate facts to `term` (folding constant branches, substituting equalities into edge args,
 * and pushing refined states to single-entry successors). Returns `(nterm in-m1 term-chg)`.
 */
export function xaAirOptLDpTerm(fromB: unknown, term0: unknown, st: unknown, gsubst: unknown, cfg: unknown, inM: unknown): unknown {
  if ((term0 === null)) {
    return [term0, inM, null];
  } else {
    const lsubst = al_at(st, 0n);
    const srng = al_at(st, 7n);
    const valtbl = al_at(cfg, 5n);
    const rpoPos = al_at(cfg, 6n);
    const term = xaAirOptLDpSubstTerm(term0, gsubst, lsubst);
    const op = al_str(xaAirTermOp(term));
    const args = xaAirTermArgs(term);
    const tchg0 = al_bool((!(al_eq(term, term0))));
    if ((al_equal(op, "jump") && pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("blk-ref")))) {
      return [term, xaAirOptLDpPushEdge(fromB, head(args), cfg, st, inM), tchg0];
    } else if ((al_equal(op, "br") &&
      pairp(args) &&
      pairp(tail(args)) &&
      pairp(tail(tail(args))) &&
      al_eq(xaAirVOpTag(head(args)), sym("var")) &&
      al_eq(xaAirVOpTag(nth(1n, args)), sym("blk-ref")) &&
      al_eq(xaAirVOpTag(nth(2n, args)), sym("blk-ref")))) {
      const cn = xaAirVOpArg1(head(args));
      const cinfo = ((al_at(st, 6n)).get(cn) ?? null);
      const tref = nth(1n, args);
      const fref = nth(2n, args);
      const tn = xaAirVOpArg1(tref);
      const fn = xaAirVOpArg1(fref);
      if ((pairp(cinfo) && al_eq(head(cinfo), sym("const")))) {
        const picked = (al_truthy(tail(cinfo)) ? tref : fref);
        const nt = xaAirMkTerm("jump", [picked], xaAirTermSrc(term), xaAirTermAttrs(term));
        return [nt, xaAirOptLDpPushEdge(fromB, picked, cfg, st, inM), true];
      } else if (al_equal(tn, fn)) {
        if (al_equal(xaAirVOpArg2(tref), xaAirVOpArg2(fref))) {
          const nt = xaAirMkTerm("jump", [tref], xaAirTermSrc(term), xaAirTermAttrs(term));
          return [nt, xaAirOptLDpPushEdge(fromB, tref, cfg, st, inM), true];
        } else {
          return [term, xaAirOptLDpPushEdge(fromB, [sym("blk-ref"), tn, null], cfg, st, inM), tchg0];
        }
      } else if ((pairp(cinfo) && (al_equal(head(cinfo), "l.eq") || al_equal(head(cinfo), "l.ne")))) {
        const eqOnTrue = al_equal(head(cinfo), "l.eq");
        const ep = xaAirOptLDpEqPair(nth(1n, cinfo), nth(2n, cinfo), valtbl, rpoPos);
        const srT = xaAirOptLDpSrngEdge(cinfo, true, valtbl, srng);
        const srF = xaAirOptLDpSrngEdge(cinfo, null, valtbl, srng);
        const pm104 = xaAirOptDpSub104Edge(cinfo, al_at(st, 4n));
        const stT0 = (() => {
          const s0 = vecSet(st, 7n, srT);
          if ((al_truthy(eqOnTrue) && (!(al_eq(pm104, al_at(st, 4n)))))) {
            return vecSet(s0, 4n, pm104);
          } else {
            return s0;
          }
        })();
        const stF0 = (() => {
          const s0 = vecSet(st, 7n, srF);
          if (((!al_truthy(eqOnTrue)) && (!(al_eq(pm104, al_at(st, 4n)))))) {
            return vecSet(s0, 4n, pm104);
          } else {
            return s0;
          }
        })();
        const stT = (
          (al_truthy(eqOnTrue) && (!(ep === null)))
            ? vecSet(stT0, 0n, mapPut(lsubst, head(ep), tail(ep)))
            : stT0
        );
        const stF = (
          ((!al_truthy(eqOnTrue)) && (!(ep === null)))
            ? vecSet(stF0, 0n, mapPut(lsubst, head(ep), tail(ep)))
            : stF0
        );
        const ntref = (
          (al_truthy(eqOnTrue) && (!(ep === null)))
            ? xaAirOptLDpSubstBref(tref, head(ep), tail(ep))
            : tref
        );
        const nfref = (
          ((!al_truthy(eqOnTrue)) && (!(ep === null)))
            ? xaAirOptLDpSubstBref(fref, head(ep), tail(ep))
            : fref
        );
        const nt = (
          (al_eq(ntref, tref) && al_eq(nfref, fref))
            ? term
            : xaAirMkTerm("br", [head(args), ntref, nfref], xaAirTermSrc(term), xaAirTermAttrs(term))
        );
        const in1 = xaAirOptLDpPushEdge(fromB, ntref, cfg, stT, inM);
        const in2 = xaAirOptLDpPushEdge(fromB, nfref, cfg, stF, in1);
        return [nt, in2, (al_truthy(tchg0) ? tchg0 : al_bool((!(al_eq(nt, term)))))];
      } else if (pairp(cinfo)) {
        const srT = xaAirOptLDpSrngEdge(cinfo, true, valtbl, srng);
        const srF = xaAirOptLDpSrngEdge(cinfo, null, valtbl, srng);
        const ubT = (
          ((al_equal(head(cinfo), "l.ult") || al_equal(head(cinfo), "l.ule")) &&
            al_eq(xaAirVOpTag(nth(1n, cinfo)), sym("var")) &&
            al_eq(xaAirVOpTag(nth(2n, cinfo)), sym("imm-i")) &&
            al_truthy(xaAirOptLDpPlainI64P(xaAirVOpArg1(nth(1n, cinfo)), valtbl)))
            ? (() => {
              const vn = xaAirVOpArg1(nth(1n, cinfo));
              const k = xaAirVOpArg1(nth(2n, cinfo));
              const u = ((al_equal(head(cinfo), "l.ult") && numberp(k) && (!f64p(k)) && (k >= 1n) && (k <= 4294967295n)) ? (k - 1n) : ((al_equal(head(cinfo), "l.ule") && numberp(k) && (!f64p(k)) && (k >= 0n) && (k <= 4294967294n)) ? k : -1n));
              if ((u >= 0n)) {
                return mapPut(al_at(st, 1n), vn, u);
              } else {
                return al_at(st, 1n);
              }
            })()
            : al_at(st, 1n)
        );
        const stT = [al_at(st, 0n), ubT, al_at(st, 2n), al_at(st, 3n), al_at(st, 4n), al_at(st, 5n), al_at(st, 6n), srT];
        const stF = vecSet(st, 7n, srF);
        const in1 = xaAirOptLDpPushEdge(fromB, tref, cfg, stT, inM);
        const in2 = xaAirOptLDpPushEdge(fromB, fref, cfg, stF, in1);
        return [term, in2, tchg0];
      } else {
        const in1 = xaAirOptLDpPushEdge(fromB, tref, cfg, st, inM);
        const in2 = xaAirOptLDpPushEdge(fromB, fref, cfg, st, in1);
        return [term, in2, tchg0];
      }
    } else {
      return [term, inM, tchg0];
    }
  }
}

/** RPO block walk for `xa-air-opt-l-dom-prop-fn` with dominator-tree (`idom`) pure-fact inheritance. */
export function xaAirOptLDpRpo(rpo: unknown, cfg: unknown, inM: unknown, exitM: unknown, gsubst: unknown, edits: unknown, cfgChg: unknown): unknown {
  if ((rpo === null)) {
    return [edits, cfgChg];
  } else {
    const b = head(rpo);
    const blocks = al_at(cfg, 0n);
    const idom = al_at(cfg, 4n);
    const valtbl = al_at(cfg, 5n);
    const noTcP = al_at(cfg, 8n);
    const blk = al_vec_ref(blocks, b);
    const st00 = (inM.get(b) ?? null);
    const st0 = ((!(st00 === null)) ? st00 : (((b > 0n) &&
      (!(al_truthy(al_at(cfg, 7n)))) &&
      (!(al_truthy(xaAirOptTagsHasP(xaAirBlkAttrs(blk), "handler"))))) ? (() => {
      const id = (idom.get(b) ?? null);
      const pst = ((id === null) ? null : (exitM.get(id) ?? null));
      if ((pst === null)) {
        return xaAirOptLDpEmptySt();
      } else {
        return xaAirOptLDpPureSt(pst, al_at(cfg, 9n));
      }
    })() : xaAirOptLDpEmptySt()));
    const insts = xaAirBlkInsts(blk);
    const ir = xaAirOptLDpInsts(insts, 0n, al_len(insts), st0, gsubst, valtbl, noTcP, blocks, null, null);
    const st1 = nth(1n, ir);
    const gsubst1 = nth(2n, ir);
    const tr = xaAirOptLDpTerm(b, xaAirBlkTerm(blk), st1, gsubst1, cfg, inM);
    const bchg = al_or(nth(3n, ir), () => nth(2n, tr));
    const nt = nth(0n, tr);
    const fc = (
      al_bool((!(xaAirBlkTerm(blk) === null))) &&
      al_bool((!(al_equal(al_str(xaAirTermOp(xaAirBlkTerm(blk))), al_str(xaAirTermOp(nt))))))
    );
    const nedits = (
      al_truthy(bchg)
        ? mapPut(edits, b, xaAirMkBlk(b, xaAirBlkName(blk), xaAirBlkParams(blk), nth(0n, ir), nt, xaAirBlkAttrs(blk)))
        : edits
    );
    return xaAirOptLDpRpo(tail(rpo), cfg, nth(1n, tr), mapPut(exitM, b, st1), gsubst1, nedits, (al_truthy(cfgChg) ? cfgChg : fc));
  }
}

/** AIR-L dominating predicated value propagation, signed/unsigned interval folding, and pure CSE (`-O2`/`no-tc`/`noguard`). */
export function xaAirOptLDomPropFn(fn: unknown): unknown {
  const attrs = xaAirFnAttrs(fn);
  const blocks = xaAirFnBlocks(fn);
  const nb = al_len(blocks);
  if (((nb === 0n) ||
    ((nb === 1n) && (al_len(xaAirBlkInsts(al_vec_ref(blocks, 0n))) < 2n)) ||
    (!(al_truthy(xaAirVHasAttrP(attrs, "loop-opt")) ||
      al_truthy(xaAirVHasAttrP(attrs, "no-tc")) ||
      al_truthy(xaAirVHasAttrP(attrs, "noguard")))))) {
    return fn;
  } else {
    const blkidx = xaAirFnBlkidx(fn);
    const valtbl = xaAirFnValtbl(fn);
    const hasHnd = ((nb <= 1n) ? null : xaAirOptHasHandlerP(blocks, 0n, nb));
    const pri = ((nb <= 1n) ? [new Map(), [0n], mapPut(new Map(), 0n, 0n)] : xaAirOptBlksPri(blocks, blkidx));
    const predsM = nth(0n, pri);
    const rpo = nth(1n, pri);
    const idom = nth(2n, pri);
    const rpoPos = xaAirOptBuildRpoNum(rpo, 0n, new Map());
    const predCnt = xaAirOptLDpPredCounts(blocks, 0n, nb, blkidx, new Map());
    const noTcP = xaAirVHasAttrP(attrs, "no-tc");
    const nogcNotcP = (al_truthy(noTcP) ? xaAirOptLDpFnNogcP(blocks, 0n, nb) : null);
    const cfg = [blocks, blkidx, predCnt, predsM, idom, valtbl, rpoPos, hasHnd, noTcP, nogcNotcP];
    const res = xaAirOptLDpRpo(rpo, cfg, new Map(), new Map(), new Map(), new Map(), null);
    const edits = nth(0n, res);
    if ((al_len(edits) === 0n)) {
      return fn;
    } else {
      const nfn = xaAirOptRebuildFnBi(fn, xaAirOptHMergeBlks(blocks, 0n, nb, edits, null), blkidx);
      if (al_truthy(nth(1n, res))) {
        return xaAirOptLCfgDce(nfn);
      } else {
        return nfn;
      }
    }
  }
}

