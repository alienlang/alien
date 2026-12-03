// [Alien pure view (ts) | 519 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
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

/** List of physical register names for target register descriptors and ABI pools. */
export type XaAirRaRegList = readonly string[];

/** Canonical sorted ascending deduplicated integer set used by liveness and CFG passes. */
export type XaAirRaIset = readonly bigint[];

/** Sorted integer position vector used for safepoint, call, and clobber binary searches. */
export type XaAirRaIntVec = readonly bigint[];

/** Register-name to 0-based index map used by target descriptors. */
export type XaAirRaRegIdxMap = ReadonlyMap<string, bigint>;

/** Integer membership set used by worklists and handler must-spill maps. */
export type XaAirRaIntSet = ReadonlyMap<bigint, boolean>;

/** String/register membership set used for physical register tracking. */
export type XaAirRaStrSet = ReadonlyMap<string, boolean>;

/** Integer-to-integer map alias (e.g. block order positions, raw slot sizes). */
export type XaAirRaIntMap = ReadonlyMap<bigint, bigint>;

/** Pair of fixnum integers (e.g. `[start . end]` live spans and slot tallies). */
export type XaAirRaIntPair = [bigint, bigint];

/** Map from vreg ID to its `[start . end]` linear live-interval span pair. */
export type XaAirRaSpanMap = ReadonlyMap<bigint, XaAirRaIntPair>;

/** Amortized-O(1) two-list FIFO queue `(cons front back)` parameterized by element type. */
export type XaAirRaQueue<A> = [readonly A[], readonly A[]];

/** Checked strict-less-than comparator function type for polymorphic sorting. */
export type XaAirRaCmp<A> = ((a0: A, a1: A) => boolean);

/** Normalizes a list or vector into a vector for O(1) indexed access in RA passes. */
export function xaAirRaToVec(xs: unknown): readonly unknown[] {
  if (vecp(xs)) {
    return xs;
  } else {
    return xaAirListToVec(xs);
  }
}

/** Returns the element count of either a vector or a plain list. */
export function xaAirRaVlen(v: unknown): bigint {
  if (vecp(v)) {
    return al_len(v);
  } else {
    return xaListLen(v);
  }
}

/** Indexed element lookup that works uniformly over vectors and lists. */
export function xaAirRaVref(v: unknown, i: bigint): unknown {
  if (vecp(v)) {
    return al_vec_ref(v, i);
  } else {
    return nth(i, v);
  }
}

/** Structural membership predicate over a list using `equal`. */
export function xaAirRaInListP<A>(x: A, xs: readonly A[]): boolean {
  if ((xs === null)) {
    return null;
  } else if (al_equal(x, head(xs))) {
    return true;
  } else {
    return xaAirRaInListP(x, tail(xs));
  }
}

/** Prepends an element to a list only if an `equal` entry is not already present. */
export function xaAirRaAddUnique<A>(x: A, xs: readonly A[]): readonly A[] {
  if (al_truthy(xaAirRaInListP(x, xs))) {
    return xs;
  } else {
    return cons(x, xs);
  }
}

/** Tail-recursively drops all elements `equal` to the target while preserving order. */
export function xaAirRaFilterNeq<A>(x: A, xs: readonly A[], acc: readonly A[]): readonly A[] {
  if ((xs === null)) {
    return reverse(acc);
  } else if (al_equal(x, head(xs))) {
    return xaAirRaFilterNeq(x, tail(xs), acc);
  } else {
    return xaAirRaFilterNeq(x, tail(xs), cons(head(xs), acc));
  }
}

/** Accumulator loop indexing list elements to their 0-based positions for O(1) class lookup. */
export function xaAirRaMapFromListLoop<A>(xs: readonly A[], idx: bigint, m: ReadonlyMap<A, bigint>): ReadonlyMap<A, bigint> {
  if ((xs === null)) {
    return m;
  } else {
    return xaAirRaMapFromListLoop(tail(xs), al_wrap((idx + 1n)), mapPut(m, head(xs), idx));
  }
}

/** Builds an element-to-index map from a register or symbol list for fast membership tests. */
export function xaAirRaMapFromList<A>(xs: readonly A[]): ReadonlyMap<A, bigint> {
  return xaAirRaMapFromListLoop(xs, 0n, new Map());
}

/** Inserts every item of a list into a boolean set map used by worklists and checks. */
export function xaAirRaWlSetLoop<A>(xs: readonly A[], m: ReadonlyMap<A, boolean>): ReadonlyMap<A, boolean> {
  if ((xs === null)) {
    return m;
  } else {
    return xaAirRaWlSetLoop(tail(xs), mapPut(m, head(xs), true));
  }
}

/** Rounds a byte size up to the next multiple of the required stack alignment boundary. */
export function xaAirRaAlignUp(n: bigint, align: bigint): bigint {
  if (((align <= 1n) || (n <= 0n))) {
    if ((n < 0n)) {
      return 0n;
    } else {
      return n;
    }
  } else {
    const rem = al_mod(n, align);
    if ((rem === 0n)) {
      return n;
    } else {
      return al_wrap((n + al_wrap((align - rem))));
    }
  }
}

/** Fixnum maximum used for extending live-interval endpoints and frame alignment. */
export function xaAirRaMax2(a: bigint, b: bigint): bigint {
  if ((a >= b)) {
    return a;
  } else {
    return b;
  }
}

/** Fixnum minimum used for tracking earliest live-interval start positions. */
export function xaAirRaMin2(a: bigint, b: bigint): bigint {
  if ((a <= b)) {
    return a;
  } else {
    return b;
  }
}

/**
 * Two-list FIFO queue: (cons front back)
 * Returns true when both front and back stacks of the amortized-O(1) FIFO queue are empty.
 */
export function xaAirRaQEmptyP<A>(q: XaAirRaQueue<A>): boolean {
  return (al_bool((head(q) === null)) && al_bool((tail(q) === null)));
}

/** Enqueues an item at the back of the two-list FIFO worklist queue in O(1). */
export function xaAirRaQPush<A>(x: A, q: XaAirRaQueue<A>): XaAirRaQueue<A> {
  return cons(head(q), cons(x, tail(q)));
}

/** Enqueues every element of a list in order onto the FIFO worklist queue. */
export function xaAirRaQPushList<A>(xs: readonly A[], q: XaAirRaQueue<A>): XaAirRaQueue<A> {
  if ((xs === null)) {
    return q;
  } else {
    return xaAirRaQPushList(tail(xs), xaAirRaQPush(head(xs), q));
  }
}

/** Dequeues the head item and returns `(cons item next-queue)`, reversing the back stack when needed. */
export function xaAirRaQPop<A>(q: XaAirRaQueue<A>): [A, XaAirRaQueue<A>] {
  const front = head(q);
  const back = tail(q);
  if ((!(front === null))) {
    return cons(head(front), cons(tail(front), back));
  } else {
    const nf = reverse(back);
    return cons(head(nf), cons(tail(nf), front));
  }
}

/**
 * Sorted ascending integer lists (deduplicated)
 * Two-pointer merge loop computing the deduplicated union of two sorted integer sets.
 */
export function xaAirRaIsetUnionLoop(a: XaAirRaIset, b: XaAirRaIset, acc: XaAirRaIset): XaAirRaIset {
  if ((a === null)) {
    return xaRevPrepend(acc, b);
  } else if ((b === null)) {
    return xaRevPrepend(acc, a);
  } else {
    const x = head(a);
    const y = head(b);
    if ((x < y)) {
      return xaAirRaIsetUnionLoop(tail(a), b, cons(x, acc));
    } else if ((x > y)) {
      return xaAirRaIsetUnionLoop(a, tail(b), cons(y, acc));
    } else {
      return xaAirRaIsetUnionLoop(tail(a), tail(b), cons(x, acc));
    }
  }
}

/** Computes the sorted set union of two deduplicated integer lists for dataflow liveness. */
export function xaAirRaIsetUnion(a: XaAirRaIset, b: XaAirRaIset): XaAirRaIset {
  if ((a === null)) {
    return b;
  } else if ((b === null)) {
    return a;
  } else {
    return xaAirRaIsetUnionLoop(a, b, null);
  }
}

/** Two-pointer merge loop subtracting sorted integer set `b` from `a`. */
export function xaAirRaIsetDiffLoop(a: XaAirRaIset, b: XaAirRaIset, acc: XaAirRaIset): XaAirRaIset {
  if ((a === null)) {
    return reverse(acc);
  } else if ((b === null)) {
    return xaRevPrepend(acc, a);
  } else {
    const x = head(a);
    const y = head(b);
    if ((x < y)) {
      return xaAirRaIsetDiffLoop(tail(a), b, cons(x, acc));
    } else if ((x > y)) {
      return xaAirRaIsetDiffLoop(a, tail(b), acc);
    } else {
      return xaAirRaIsetDiffLoop(tail(a), tail(b), acc);
    }
  }
}

/** Computes the sorted set difference `a \ b` used for live-out minus block defs/params. */
export function xaAirRaIsetDiff(a: XaAirRaIset, b: XaAirRaIset): XaAirRaIset {
  if ((a === null)) {
    return null;
  } else if ((b === null)) {
    return a;
  } else {
    return xaAirRaIsetDiffLoop(a, b, null);
  }
}

/** Linear equality check on canonical sorted integer sets for liveness fixpoint detection. */
export function xaAirRaIsetEqP(a: XaAirRaIset, b: XaAirRaIset): boolean {
  if (((a === null) && (b === null))) {
    return true;
  } else if (((a === null) || (b === null))) {
    return null;
  } else if ((head(a) === head(b))) {
    return xaAirRaIsetEqP(tail(a), tail(b));
  } else {
    return null;
  }
}

/** Early-exit membership test on a sorted ascending integer set. */
export function xaAirRaIsetHasP(a: XaAirRaIset, x: bigint): boolean {
  if ((a === null)) {
    return null;
  } else if ((head(a) === x)) {
    return true;
  } else if ((head(a) > x)) {
    return null;
  } else {
    return xaAirRaIsetHasP(tail(a), x);
  }
}

/**
 * 60-bit fixnum bitmask helpers (valid for element IDs in 0..59)
 * Computes bitwise `a & ~b` on 60-bit fixnum bitmasks for fast small-CFG liveness.
 */
export function xaAirRaBmAndnot(a: bigint, b: bigint): bigint {
  return (a ^ (a & b));
}

/** Encodes integer IDs into a 60-bit bitmask, returning `-1` if any ID falls outside `0..59`. */
export function xaAirRaBmFromListLoop(xs: readonly unknown[], acc: bigint): bigint {
  if ((xs === null)) {
    return acc;
  } else {
    const x = head(xs);
    if (((!numberp(x)) || (x < 0n) || (x >= 60n))) {
      return -1n;
    } else {
      return xaAirRaBmFromListLoop(tail(xs), (acc | al_wrap((1n << (x & 63n)))));
    }
  }
}

/** Extracts set bit indices from a bitmask into an ascending integer list, skipping zero bytes in O(1). */
export function xaAirRaBmPushLoop(m: bigint, v: bigint, acc: XaAirRaIset): XaAirRaIset {
  if ((m === 0n)) {
    return acc;
  } else if (((m & 255n) === 0n)) {
    return xaAirRaBmPushLoop((m >> 8n), al_wrap((v + 8n)), acc);
  } else {
    const nacc = ((!((m & 1n) === 0n)) ? cons(v, acc) : acc);
    return xaAirRaBmPushLoop((m >> 1n), al_wrap((v + 1n)), nacc);
  }
}

/** Extracts set bit indices from a bitmask into an ascending integer list. */
export function xaAirRaBmToListLoop(m: bigint, v: bigint, acc: XaAirRaIset): XaAirRaIset {
  return reverse(xaAirRaBmPushLoop(m, v, acc));
}

/** Converts a 60-bit liveness bitmask back into the canonical sorted integer-set list. */
export function xaAirRaBmToList(m: unknown): XaAirRaIset {
  if (((m === null) || (m === 0n))) {
    return null;
  } else {
    return reverse(xaAirRaBmPushLoop(m, 0n, null));
  }
}

/**
 * Sparse 32-bit chunk-set helpers: canonical sorted list of `(widx . mask32)` pairs (ascending `widx >= 0`, `mask32 != 0`)
 * representing non-negative integer sets via 32-bit fixnum bitmasks with zero division (`fxshr v 5`, `fxand v 31`).
 * Tests whether `(widx, bit)` is set in a sorted sparse 32-bit chunk-set.
 */
export function xaAirRaCsetHasP(cs: unknown, widx: bigint, bit: bigint): boolean {
  if ((cs === null)) {
    return null;
  } else if ((head(head(cs)) === widx)) {
    return al_bool((!((tail(head(cs)) & bit) === 0n)));
  } else if ((head(head(cs)) > widx)) {
    return null;
  } else {
    return xaAirRaCsetHasP(tail(cs), widx, bit);
  }
}

/** Inserts `(widx, bit)` into a sorted sparse 32-bit chunk-set, returning `cs` unchanged if already present. */
export function xaAirRaCsetAddLoop(cs: unknown, widx: bigint, bit: bigint, acc: unknown): unknown {
  if ((cs === null)) {
    return xaRevPrepend(acc, [cons(widx, bit)]);
  } else if ((head(head(cs)) < widx)) {
    return xaAirRaCsetAddLoop(tail(cs), widx, bit, cons(head(cs), acc));
  } else if ((head(head(cs)) === widx)) {
    const m = tail(head(cs));
    if ((!((m & bit) === 0n))) {
      return xaRevPrepend(acc, cs);
    } else {
      return xaRevPrepend(acc, cons(cons(widx, (m | bit)), tail(cs)));
    }
  } else {
    return xaRevPrepend(acc, cons(cons(widx, bit), cs));
  }
}

/** Adds non-negative integer `v` to a sorted sparse 32-bit chunk-set. */
export function xaAirRaCsetAdd(cs: unknown, v: bigint): unknown {
  const widx = (v >> 5n);
  const bit = al_wrap((1n << ((v & 31n) & 63n)));
  if (al_truthy(xaAirRaCsetHasP(cs, widx, bit))) {
    return cs;
  } else {
    return xaAirRaCsetAddLoop(cs, widx, bit, null);
  }
}

/** Two-pointer merge computing the union of two sorted sparse 32-bit chunk-sets. */
export function xaAirRaCsetUnionLoop(a: unknown, b: unknown, acc: unknown): unknown {
  if ((a === null)) {
    return xaRevPrepend(acc, b);
  } else if ((b === null)) {
    return xaRevPrepend(acc, a);
  } else {
    const pa = head(a);
    const pb = head(b);
    const wa = head(pa);
    const wb = head(pb);
    if ((wa < wb)) {
      return xaAirRaCsetUnionLoop(tail(a), b, cons(pa, acc));
    } else if ((wa > wb)) {
      return xaAirRaCsetUnionLoop(a, tail(b), cons(pb, acc));
    } else {
      return xaAirRaCsetUnionLoop(tail(a), tail(b), cons(cons(wa, (tail(pa) | tail(pb))), acc));
    }
  }
}

/** Computes the bitwise union of two sorted sparse 32-bit chunk-sets. */
export function xaAirRaCsetUnion(a: unknown, b: unknown): unknown {
  if ((a === null)) {
    return b;
  } else if ((b === null)) {
    return a;
  } else {
    return xaAirRaCsetUnionLoop(a, b, null);
  }
}

/** Two-pointer merge computing the difference `a \ b` on sorted sparse 32-bit chunk-sets, dropping zero masks. */
export function xaAirRaCsetDiffLoop(a: unknown, b: unknown, acc: unknown): unknown {
  if ((a === null)) {
    return reverse(acc);
  } else if ((b === null)) {
    return xaRevPrepend(acc, a);
  } else {
    const pa = head(a);
    const pb = head(b);
    const wa = head(pa);
    const wb = head(pb);
    if ((wa < wb)) {
      return xaAirRaCsetDiffLoop(tail(a), b, cons(pa, acc));
    } else if ((wa > wb)) {
      return xaAirRaCsetDiffLoop(a, tail(b), acc);
    } else {
      const nm = xaAirRaBmAndnot(tail(pa), tail(pb));
      return xaAirRaCsetDiffLoop(tail(a), tail(b), ((nm === 0n) ? acc : cons(cons(wa, nm), acc)));
    }
  }
}

/** Computes the set difference `a \ b` of two sorted sparse 32-bit chunk-sets. */
export function xaAirRaCsetDiff(a: unknown, b: unknown): unknown {
  if ((a === null)) {
    return null;
  } else if ((b === null)) {
    return a;
  } else {
    return xaAirRaCsetDiffLoop(a, b, null);
  }
}

/** Structural equality check on canonical sorted sparse 32-bit chunk-sets. */
export function xaAirRaCsetEqP(a: unknown, b: unknown): boolean {
  if (((a === null) && (b === null))) {
    return true;
  } else if (((a === null) || (b === null))) {
    return null;
  } else if (((head(head(a)) === head(head(b))) && (tail(head(a)) === tail(head(b))))) {
    return xaAirRaCsetEqP(tail(a), tail(b));
  } else {
    return null;
  }
}

/** Decodes all set bits of a sorted sparse 32-bit chunk-set into a canonical ascending integer list. */
export function xaAirRaCsetToListLoop(cs: unknown, acc: unknown): XaAirRaIset {
  if ((cs === null)) {
    return reverse(acc);
  } else {
    const p = head(cs);
    return xaAirRaCsetToListLoop(tail(cs), xaAirRaBmPushLoop(tail(p), al_wrap((head(p) << 5n)), acc));
  }
}

/** Converts a sparse 32-bit chunk-set into the canonical sorted integer-set list. */
export function xaAirRaCsetToList(cs: unknown): XaAirRaIset {
  if ((cs === null)) {
    return null;
  } else {
    return xaAirRaCsetToListLoop(cs, null);
  }
}

/**
 * Tail-recursive bottom-up merge sort
 * Strict-less-than comparator for ascending integer sorting.
 */
export function xaAirRaCmpIntLt(a: bigint, b: bigint): boolean {
  return al_bool((a < b));
}

/** Strict-less-than comparator ordering live intervals by start position, breaking ties by vreg ID. */
export function xaAirRaCmpIvStartLt(a: readonly unknown[], b: readonly unknown[]): boolean {
  const sa = al_vec_ref(a, 2n);
  const sb = al_vec_ref(b, 2n);
  if ((sa === sb)) {
    return al_bool((al_vec_ref(a, 0n) < al_vec_ref(b, 0n)));
  } else {
    return al_bool((sa < sb));
  }
}

/** Strict-less-than comparator ordering pairs by their integer `car`. */
export function xaAirRaCmpPairCarLt(a: [unknown, unknown], b: [unknown, unknown]): boolean {
  return al_bool((head(a) < head(b)));
}

/** Strict-less-than comparator ordering strings via fast length-first reverse-byte order. */
export function xaAirRaCmpStrLt(a: string, b: string): boolean {
  return al_bool((xaStrCmp(a, b) < 0n));
}

/** Dispatches strict-less-than comparison for merge sort across ints, interval starts, pairs, and strings. */
export function xaAirRaCmpLt(cmpKind: unknown, a: unknown, b: unknown): boolean {
  if (al_eq(cmpKind, sym("int"))) {
    return xaAirRaCmpIntLt(a, b);
  } else if (al_eq(cmpKind, sym("iv-start"))) {
    return xaAirRaCmpIvStartLt(a, b);
  } else if (al_eq(cmpKind, sym("pair-car-int"))) {
    return xaAirRaCmpPairCarLt(a, b);
  } else if (al_eq(cmpKind, sym("str"))) {
    return xaAirRaCmpStrLt(a, b);
  } else {
    return null;
  }
}

/** Tail-recursive stable merge of two sorted runs under a checked comparator function. */
export function xaAirRaMsortMergeBy<A>(xs: readonly A[], ys: readonly A[], lt: XaAirRaCmp<A>, acc: readonly A[]): readonly A[] {
  if ((xs === null)) {
    return xaRevPrepend(acc, ys);
  } else if ((ys === null)) {
    return xaRevPrepend(acc, xs);
  } else if (al_truthy(lt(head(ys), head(xs)))) {
    return xaAirRaMsortMergeBy(xs, tail(ys), lt, cons(head(ys), acc));
  } else {
    return xaAirRaMsortMergeBy(tail(xs), ys, lt, cons(head(xs), acc));
  }
}

/** Tail-recursive stable merge of two sorted runs under the selected comparator kind. */
export function xaAirRaMsortMerge(a: readonly unknown[], b: readonly unknown[], cmpKind: unknown, acc: readonly unknown[]): readonly unknown[] {
  if ((a === null)) {
    return xaRevPrepend(acc, b);
  } else if ((b === null)) {
    return xaRevPrepend(acc, a);
  } else if (al_truthy(xaAirRaCmpLt(cmpKind, head(b), head(a)))) {
    return xaAirRaMsortMerge(a, tail(b), cmpKind, cons(head(b), acc));
  } else {
    return xaAirRaMsortMerge(tail(a), b, cmpKind, cons(head(a), acc));
  }
}

/** Wraps each input element into a singleton run to seed bottom-up merge sort. */
export function xaAirRaMsortWrap<A>(xs: readonly A[], acc: readonly (readonly A[])[]): readonly (readonly A[])[] {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    return xaAirRaMsortWrap(tail(xs), cons([head(xs)], acc));
  }
}

/** Merges adjacent pairs of sorted runs for one bottom-up merge-sort level using a checked comparator. */
export function xaAirRaMsortPassBy<A>(runs: readonly (readonly A[])[], lt: XaAirRaCmp<A>, acc: readonly (readonly A[])[]): readonly (readonly A[])[] {
  if ((runs === null)) {
    return reverse(acc);
  } else if ((tail(runs) === null)) {
    return reverse(cons(head(runs), acc));
  } else {
    return xaAirRaMsortPassBy(tail(tail(runs)), lt, cons(xaAirRaMsortMergeBy(head(runs), head(tail(runs)), lt, null), acc));
  }
}

/** Repeatedly merges runs until a single fully sorted list remains under a checked comparator. */
export function xaAirRaMsortOuterBy<A>(runs: readonly (readonly A[])[], lt: XaAirRaCmp<A>): readonly A[] {
  if ((runs === null)) {
    return null;
  } else if ((tail(runs) === null)) {
    return head(runs);
  } else {
    return xaAirRaMsortOuterBy(xaAirRaMsortPassBy(runs, lt, null), lt);
  }
}

/** Stable, polymorphic tail-recursive bottom-up merge sort parameterized by a checked comparator. */
export function xaAirRaSortBy<A>(xs: readonly A[], lt: XaAirRaCmp<A>): readonly A[] {
  if (((xs === null) || (tail(xs) === null))) {
    return xs;
  } else {
    return xaAirRaMsortOuterBy(xaAirRaMsortWrap(xs, null), lt);
  }
}

/** Direct interval comparator ordering live intervals by start position, breaking ties by vreg ID. */
export function xaAirRaIvLt(a: readonly unknown[], b: readonly unknown[]): boolean {
  const sa = al_vec_ref(a, 2n);
  const sb = al_vec_ref(b, 2n);
  if ((sa === sb)) {
    return al_bool((al_vec_ref(a, 0n) < al_vec_ref(b, 0n)));
  } else {
    return al_bool((sa < sb));
  }
}

/** Tail-recursive stable merge of two sorted interval runs without indirect comparator dispatch. */
export function xaAirRaMsortMergeIvs(xs: readonly unknown[], ys: readonly unknown[], acc: readonly unknown[]): readonly unknown[] {
  if ((xs === null)) {
    return xaRevPrepend(acc, ys);
  } else if ((ys === null)) {
    return xaRevPrepend(acc, xs);
  } else if (al_truthy(xaAirRaIvLt(head(ys), head(xs)))) {
    return xaAirRaMsortMergeIvs(xs, tail(ys), cons(head(ys), acc));
  } else {
    return xaAirRaMsortMergeIvs(tail(xs), ys, cons(head(xs), acc));
  }
}

/** Collects one maximal non-decreasing natural run of intervals from `xs`, returning `(run . rest)`. */
export function xaAirRaIvTakeRun(xs: readonly unknown[], prev: readonly unknown[], acc: readonly unknown[]): unknown {
  if ((xs === null)) {
    return cons(reverse(acc), null);
  } else {
    const cur = head(xs);
    if (al_truthy(xaAirRaIvLt(cur, prev))) {
      return cons(reverse(acc), xs);
    } else {
      return xaAirRaIvTakeRun(tail(xs), cur, cons(cur, acc));
    }
  }
}

/** Partitions an interval list into maximal non-decreasing natural runs so nearly-sorted SSA intervals run in O(N). */
export function xaAirRaIvNaturalRuns(xs: readonly unknown[], acc: readonly unknown[]): readonly unknown[] {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    const first = head(xs);
    const r = xaAirRaIvTakeRun(tail(xs), first, [first]);
    return xaAirRaIvNaturalRuns(tail(r), cons(head(r), acc));
  }
}

/** Merges adjacent pairs of sorted interval runs for one bottom-up merge-sort level. */
export function xaAirRaMsortPassIvs(runs: readonly unknown[], acc: readonly unknown[]): readonly unknown[] {
  if ((runs === null)) {
    return reverse(acc);
  } else if ((tail(runs) === null)) {
    return reverse(cons(head(runs), acc));
  } else {
    return xaAirRaMsortPassIvs(tail(tail(runs)), cons(xaAirRaMsortMergeIvs(head(runs), head(tail(runs)), null), acc));
  }
}

/** Repeatedly merges interval runs until one fully sorted interval list remains. */
export function xaAirRaMsortOuterIvs(runs: readonly unknown[]): readonly unknown[] {
  if ((runs === null)) {
    return null;
  } else if ((tail(runs) === null)) {
    return head(runs);
  } else {
    return xaAirRaMsortOuterIvs(xaAirRaMsortPassIvs(runs, null));
  }
}

/** Specialized natural-run bottom-up merge sort for live intervals ordered by `(start, vid)`. */
export function xaAirRaSortIvs(ivs: readonly unknown[]): readonly unknown[] {
  if (((ivs === null) || (tail(ivs) === null))) {
    return ivs;
  } else {
    const runs = xaAirRaIvNaturalRuns(ivs, null);
    if ((tail(runs) === null)) {
      return head(runs);
    } else {
      return xaAirRaMsortOuterIvs(runs);
    }
  }
}

/** Merges adjacent pairs of sorted runs for one bottom-up merge-sort level. */
export function xaAirRaMsortPass(runs: readonly unknown[], cmpKind: unknown, acc: readonly unknown[]): readonly unknown[] {
  if ((runs === null)) {
    return reverse(acc);
  } else if ((tail(runs) === null)) {
    return reverse(cons(head(runs), acc));
  } else {
    return xaAirRaMsortPass(tail(tail(runs)), cmpKind, cons(xaAirRaMsortMerge(head(runs), head(tail(runs)), cmpKind, null), acc));
  }
}

/** Repeatedly merges runs until a single fully sorted list remains. */
export function xaAirRaMsortOuter(runs: readonly unknown[], cmpKind: unknown): readonly unknown[] {
  if ((runs === null)) {
    return null;
  } else if ((tail(runs) === null)) {
    return head(runs);
  } else {
    return xaAirRaMsortOuter(xaAirRaMsortPass(runs, cmpKind, null), cmpKind);
  }
}

/** Stable, tail-recursive bottom-up merge sort used to order intervals and integer sets. */
export function xaAirRaSort(xs: readonly unknown[], cmpKind: unknown): readonly unknown[] {
  if (((xs === null) || (tail(xs) === null))) {
    return xs;
  } else if (al_eq(cmpKind, sym("int"))) {
    return xaAirRaSortBy(xs, xaAirRaCmpIntLt);
  } else if (al_eq(cmpKind, sym("iv-start"))) {
    return xaAirRaSortIvs(xs);
  } else if (al_eq(cmpKind, sym("pair-car-int"))) {
    return xaAirRaSortBy(xs, xaAirRaCmpPairCarLt);
  } else if (al_eq(cmpKind, sym("str"))) {
    return xaAirRaSortBy(xs, xaAirRaCmpStrLt);
  } else {
    return xaAirRaMsortOuter(xaAirRaMsortWrap(xs, null), cmpKind);
  }
}

/** Collapses adjacent duplicate integers in an already-sorted list. */
export function xaAirRaDedupSortedIntLoop(xs: XaAirRaIset, prev: bigint, hasPrev: boolean, acc: XaAirRaIset): XaAirRaIset {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    const x = head(xs);
    if ((al_truthy(hasPrev) && (x === prev))) {
      return xaAirRaDedupSortedIntLoop(tail(xs), prev, hasPrev, acc);
    } else {
      return xaAirRaDedupSortedIntLoop(tail(xs), x, true, cons(x, acc));
    }
  }
}

/** Canonicalizes an arbitrary integer list into a sorted, deduplicated integer set. */
export function xaAirRaIsetFromList(xs: XaAirRaIset): XaAirRaIset {
  if ((xs === null)) {
    return null;
  } else {
    return xaAirRaDedupSortedIntLoop(xaAirRaSortBy(xs, xaAirRaCmpIntLt), 0n, null, null);
  }
}

/**
 * Iterative tail-recursive skew min-heap: node = (vec key val left right)
 * Min-heap ordering comparator breaking key ties deterministically on numeric values.
 */
export function xaAirRaHeapLt(k1: bigint, v1: unknown, k2: bigint, v2: unknown): boolean {
  if ((k1 === k2)) {
    if ((numberp(v1) && numberp(v2))) {
      return al_bool((v1 < v2));
    } else {
      return null;
    }
  } else {
    return al_bool((k1 < k2));
  }
}

/** Rebuilds skew-heap nodes along the merge spine while swapping children to preserve amortized balance. */
export function xaAirRaHeapUp(acc: unknown, stk: readonly unknown[]): unknown {
  if ((stk === null)) {
    return acc;
  } else {
    const fr = head(stk);
    return xaAirRaHeapUp([al_vec_ref(fr, 0n), al_vec_ref(fr, 1n), acc, al_vec_ref(fr, 2n)], tail(stk));
  }
}

/** Iteratively descends the right spines of two skew heaps onto an explicit continuation stack. */
export function xaAirRaHeapDown(h1: unknown, h2: unknown, stk: readonly unknown[]): unknown {
  if ((h1 === null)) {
    return xaAirRaHeapUp(h2, stk);
  } else if ((h2 === null)) {
    return xaAirRaHeapUp(h1, stk);
  } else if (al_truthy(xaAirRaHeapLt(al_vec_ref(h1, 0n), al_vec_ref(h1, 1n), al_vec_ref(h2, 0n), al_vec_ref(h2, 1n)))) {
    return xaAirRaHeapDown(al_vec_ref(h1, 3n), h2, cons([al_vec_ref(h1, 0n), al_vec_ref(h1, 1n), al_vec_ref(h1, 2n)], stk));
  } else {
    return xaAirRaHeapDown(h1, al_vec_ref(h2, 3n), cons([al_vec_ref(h2, 0n), al_vec_ref(h2, 1n), al_vec_ref(h2, 2n)], stk));
  }
}

/** Merges two skew min-heaps in amortized O(log n) for spill-slot expiration and recycling. */
export function xaAirRaHeapMerge(h1: unknown, h2: unknown): unknown {
  if ((h1 === null)) {
    return h2;
  } else if ((h2 === null)) {
    return h1;
  } else {
    return xaAirRaHeapDown(h1, h2, null);
  }
}

/** Inserts a `(key, val)` entry into the skew min-heap by merging a singleton node. */
export function xaAirRaHeapPush(h: unknown, k: bigint, v: unknown): readonly unknown[] {
  return xaAirRaHeapMerge(h, [k, v, null, null]);
}

/** Reads the minimum key at the root of a non-empty skew min-heap. */
export function xaAirRaHeapMinKey(h: readonly unknown[]): bigint {
  return al_vec_ref(h, 0n);
}

/** Reads the payload value associated with the root of a non-empty skew min-heap. */
export function xaAirRaHeapMinVal(h: readonly unknown[]): unknown {
  return al_vec_ref(h, 1n);
}

/** Removes the minimum root node by merging its left and right sub-heaps. */
export function xaAirRaHeapPop(h: readonly unknown[]): unknown {
  return xaAirRaHeapMerge(al_vec_ref(h, 2n), al_vec_ref(h, 3n));
}

/** Binary search on sorted int vector: returns t iff any x in v satisfies lo < x < hi */
export function xaAirRaVecAnyBetweenLoop(v: XaAirRaIntVec, lo: bigint, hi: bigint, l: bigint, r: bigint): boolean {
  if ((l > r)) {
    return null;
  } else {
    const mid = (al_wrap((l + r)) >> 1n);
    const x = al_vec_ref(v, mid);
    if ((x <= lo)) {
      return xaAirRaVecAnyBetweenLoop(v, lo, hi, al_wrap((mid + 1n)), r);
    } else if ((x >= hi)) {
      return xaAirRaVecAnyBetweenLoop(v, lo, hi, l, al_wrap((mid - 1n)));
    } else {
      return true;
    }
  }
}

/**
 * Entry point checking via binary search whether any sorted position lies strictly inside `(lo, hi)`.
 * Used to detect safepoint, call, and register-clobber crossings over a live interval.
 */
export function xaAirRaVecAnyBetweenP(v: unknown, lo: bigint, hi: bigint): boolean {
  if (((v === null) || (al_len(v) === 0n) || (al_wrap((lo + 1n)) >= hi))) {
    return null;
  } else {
    return xaAirRaVecAnyBetweenLoop(v, lo, hi, 0n, al_wrap((al_len(v) - 1n)));
  }
}

/**
 * Binary search over sorted int vector index range [l, r): index of the first element strictly greater than `x`
 * (`r` when none is).
 */
export function xaAirRaVecFirstGt(v: XaAirRaIntVec, x: bigint, l: bigint, r: bigint): bigint {
  if ((l >= r)) {
    return l;
  } else {
    const mid = (al_wrap((l + r)) >> 1n);
    if ((al_vec_ref(v, mid) <= x)) {
      return xaAirRaVecFirstGt(v, x, al_wrap((mid + 1n)), r);
    } else {
      return xaAirRaVecFirstGt(v, x, l, mid);
    }
  }
}

/** Membership test on a sorted int vector (nil or empty vectors contain nothing). */
export function xaAirRaVecHasP(v: unknown, x: bigint): boolean {
  if (((v === null) || (al_len(v) === 0n))) {
    return null;
  } else {
    const k = xaAirRaVecFirstGt(v, al_wrap((x - 1n)), 0n, al_len(v));
    return (al_bool((k < al_len(v))) && al_bool((al_vec_ref(v, k) === x)));
  }
}

/** Assigns consecutive 60-bit fixnum bit masks to each register name in `regs`, returning `(vec next-idx mask rbits overflow-p)`. */
export function xaAirRaTgtAssignBits(regs: XaAirRaRegList, idx: bigint, mask: bigint, rbits: XaAirRaRegIdxMap, ovf: boolean): unknown {
  if ((regs === null)) {
    return [idx, mask, rbits, ovf];
  } else {
    const r = head(regs);
    if (rbits.has(r)) {
      return xaAirRaTgtAssignBits(tail(regs), idx, (mask | rbits.get(r)), rbits, ovf);
    } else if ((idx < 60n)) {
      const b = al_wrap((1n << (idx & 63n)));
      return xaAirRaTgtAssignBits(tail(regs), al_wrap((idx + 1n)), (mask | b), mapPut(rbits, r, b), ovf);
    } else {
      return xaAirRaTgtAssignBits(tail(regs), idx, mask, rbits, true);
    }
  }
}

/** Constructs a target register descriptor with pre-indexed class maps, combined pools, and 60-bit register bitmasks. */
export function xaAirRaMkTarget(name: string, root: XaAirRaRegList, rawsave: XaAirRaRegList, scratch: XaAirRaRegList, fp: XaAirRaRegList, fpsave: XaAirRaRegList, pinned: XaAirRaRegList, reserved: XaAirRaRegList, stackAlign: bigint, args: XaAirRaRegList, rets: XaAirRaRegList): readonly unknown[] {
  const b0 = xaAirRaTgtAssignBits(root, 0n, 0n, new Map(), null);
  const rootMask = al_vec_ref(b0, 1n);
  const b1 = xaAirRaTgtAssignBits(rawsave, al_vec_ref(b0, 0n), 0n, al_vec_ref(b0, 2n), al_vec_ref(b0, 3n));
  const rawsaveMask = al_vec_ref(b1, 1n);
  const b2 = xaAirRaTgtAssignBits(scratch, al_vec_ref(b1, 0n), 0n, al_vec_ref(b1, 2n), al_vec_ref(b1, 3n));
  const scratchMask = al_vec_ref(b2, 1n);
  const b3 = xaAirRaTgtAssignBits(fp, al_vec_ref(b2, 0n), 0n, al_vec_ref(b2, 2n), al_vec_ref(b2, 3n));
  const fpMask = al_vec_ref(b3, 1n);
  const b4 = xaAirRaTgtAssignBits(fpsave, al_vec_ref(b3, 0n), 0n, al_vec_ref(b3, 2n), al_vec_ref(b3, 3n));
  const fpsaveMask = al_vec_ref(b4, 1n);
  const rbits = al_vec_ref(b4, 2n);
  const bmOk = al_bool((!(al_truthy(al_vec_ref(b4, 3n)))));
  const valUnprot = xaAppendFast(scratch, root);
  const rawUnprot = xaAppendFast(scratch, rawsave);
  const fpUnprot = xaAppendFast(fp, fpsave);
  const allCaller = xaAppendFast(scratch, fp);
  const rawProtRoot = xaAppendFast(rawsave, root);
  const rawUnprotRoot = xaAppendFast(rawUnprot, root);
  return [sym("ra-target"), name, root, rawsave, scratch, fp, fpsave, pinned, reserved, stackAlign, args, rets, xaAirRaMapFromList(root), xaAirRaMapFromList(rawsave), xaAirRaMapFromList(scratch), xaAirRaMapFromList(fp), xaAirRaMapFromList(fpsave), xaAirRaMapFromList(pinned), xaAirRaMapFromList(reserved), valUnprot, rawUnprot, fpUnprot, allCaller, rbits, (scratchMask | fpMask), rootMask, (scratchMask | rootMask), rawsaveMask, (scratchMask | rawsaveMask), (rawsaveMask | rootMask), ((scratchMask | rawsaveMask) | rootMask), fpsaveMask, (fpMask | fpsaveMask), fpMask, rawProtRoot, rawUnprotRoot, bmOk];
}

/** Accessor for the target architecture name (e.g. `"x86-64"` or `"aarch64"`). */
export function xaAirRaTgtName(tgt: readonly unknown[]): string {
  return al_vec_ref(tgt, 1n);
}

/** Accessor for callee-saved GPRs scanned as GC roots across safepoints. */
export function xaAirRaTgtRoot(tgt: readonly unknown[]): XaAirRaRegList {
  return al_vec_ref(tgt, 2n);
}

/** Accessor for callee-saved GPRs reserved for raw non-GC integers across calls/safepoints. */
export function xaAirRaTgtRawsave(tgt: readonly unknown[]): XaAirRaRegList {
  return al_vec_ref(tgt, 3n);
}

/** Accessor for caller-saved GPRs clobbered across calls and safepoints. */
export function xaAirRaTgtScratch(tgt: readonly unknown[]): XaAirRaRegList {
  return al_vec_ref(tgt, 4n);
}

/** Accessor for caller-saved FP/SIMD registers clobbered across calls and safepoints. */
export function xaAirRaTgtFp(tgt: readonly unknown[]): XaAirRaRegList {
  return al_vec_ref(tgt, 5n);
}

/** Accessor for callee-saved FP registers preserved across calls and safepoints. */
export function xaAirRaTgtFpsave(tgt: readonly unknown[]): XaAirRaRegList {
  return al_vec_ref(tgt, 6n);
}

/** Accessor for ABI/runtime-pinned registers (e.g. heap/frame/stack pointers) never allocatable. */
export function xaAirRaTgtPinned(tgt: readonly unknown[]): XaAirRaRegList {
  return al_vec_ref(tgt, 7n);
}

/** Accessor for dedicated scratch registers reserved for parallel-copy cycle breaking and fixups. */
export function xaAirRaTgtReserved(tgt: readonly unknown[]): XaAirRaRegList {
  return al_vec_ref(tgt, 8n);
}

/** Accessor for the target's minimum stack frame alignment in bytes (8 on x86-64, 16 on AArch64). */
export function xaAirRaTgtStackAlign(tgt: readonly unknown[]): bigint {
  return al_vec_ref(tgt, 9n);
}

/** Accessor for the ordered integer ABI argument registers used when lowering call uses. */
export function xaAirRaTgtArgs(tgt: readonly unknown[]): XaAirRaRegList {
  return al_vec_ref(tgt, 10n);
}

/** Accessor for the ordered integer ABI return registers used when lowering call/ret defs. */
export function xaAirRaTgtRets(tgt: readonly unknown[]): XaAirRaRegList {
  return al_vec_ref(tgt, 11n);
}

/** Accessor for the pre-concatenated `scratch + root` register pool for non-crossing GC values. */
export function xaAirRaTgtValUnprot(tgt: readonly unknown[]): XaAirRaRegList {
  return al_vec_ref(tgt, 19n);
}

/** Accessor for the pre-concatenated `scratch + rawsave` register pool for non-crossing raw ints. */
export function xaAirRaTgtRawUnprot(tgt: readonly unknown[]): XaAirRaRegList {
  return al_vec_ref(tgt, 20n);
}

/** Accessor for the pre-concatenated `fp + fpsave` register pool for non-crossing FP values. */
export function xaAirRaTgtFpUnprot(tgt: readonly unknown[]): XaAirRaRegList {
  return al_vec_ref(tgt, 21n);
}

/** Accessor for the pre-concatenated `scratch + fp` caller-saved register clobber list. */
export function xaAirRaTgtAllCaller(tgt: readonly unknown[]): XaAirRaRegList {
  return al_vec_ref(tgt, 22n);
}

/** Accessor for the map from allocatable physical register names to single-bit 60-bit fixnum masks. */
export function xaAirRaTgtRegBits(tgt: readonly unknown[]): XaAirRaRegIdxMap {
  return al_vec_ref(tgt, 23n);
}

/** Accessor for the 60-bit bitmask covering all caller-saved (`scratch + fp`) registers. */
export function xaAirRaTgtAllCallerMask(tgt: readonly unknown[]): bigint {
  return al_vec_ref(tgt, 24n);
}

/** Accessor for the pre-concatenated `rawsave + root` pool used when root regs are unlocked for raw ints. */
export function xaAirRaTgtRawProtRoot(tgt: readonly unknown[]): XaAirRaRegList {
  return al_vec_ref(tgt, 34n);
}

/** Accessor for the pre-concatenated `scratch + rawsave + root` pool for non-crossing raw ints when roots are unlocked. */
export function xaAirRaTgtRawUnprotRoot(tgt: readonly unknown[]): XaAirRaRegList {
  return al_vec_ref(tgt, 35n);
}

/** True when every allocatable physical register of `tgt` fits inside the 60-bit register bitmask. */
export function xaAirRaTgtBitmaskOkP(tgt: readonly unknown[]): boolean {
  return al_vec_ref(tgt, 36n);
}

/** O(1) predicate testing whether a physical register belongs to the target's GC root class. */
export function xaAirRaTgtIsRootP(tgt: readonly unknown[], r: unknown): boolean {
  return al_bool((al_vec_ref(tgt, 12n)).has(r));
}

/** O(1) predicate testing whether a physical register belongs to the callee-saved raw GPR class. */
export function xaAirRaTgtIsRawsaveP(tgt: readonly unknown[], r: unknown): boolean {
  return al_bool((al_vec_ref(tgt, 13n)).has(r));
}

/** O(1) predicate testing whether a physical register belongs to the caller-saved GPR class. */
export function xaAirRaTgtIsScratchP(tgt: readonly unknown[], r: unknown): boolean {
  return al_bool((al_vec_ref(tgt, 14n)).has(r));
}

/** O(1) predicate testing whether a physical register belongs to the caller-saved FP/SIMD class. */
export function xaAirRaTgtIsFpP(tgt: readonly unknown[], r: unknown): boolean {
  return al_bool((al_vec_ref(tgt, 15n)).has(r));
}

/** O(1) predicate testing whether a physical register belongs to the callee-saved FP class. */
export function xaAirRaTgtIsFpsaveP(tgt: readonly unknown[], r: unknown): boolean {
  return al_bool((al_vec_ref(tgt, 16n)).has(r));
}

/** O(1) predicate testing whether a physical register is runtime-pinned and forbidden to RA. */
export function xaAirRaTgtIsPinnedP(tgt: readonly unknown[], r: unknown): boolean {
  return al_bool((al_vec_ref(tgt, 17n)).has(r));
}

/** O(1) predicate testing whether a physical register is reserved for lowering temporaries. */
export function xaAirRaTgtIsReservedP(tgt: readonly unknown[], r: unknown): boolean {
  return al_bool((al_vec_ref(tgt, 18n)).has(r));
}

/** Classifies a physical register name into its target register class symbol for legality checks. */
export function xaAirRaTgtRegClass(tgt: readonly unknown[], r: unknown): string {
  if (al_truthy(xaAirRaTgtIsRootP(tgt, r))) {
    return sym("root");
  } else if (al_truthy(xaAirRaTgtIsRawsaveP(tgt, r))) {
    return sym("rawsave");
  } else if (al_truthy(xaAirRaTgtIsScratchP(tgt, r))) {
    return sym("scratch");
  } else if (al_truthy(xaAirRaTgtIsFpP(tgt, r))) {
    return sym("fp");
  } else if (al_truthy(xaAirRaTgtIsFpsaveP(tgt, r))) {
    return sym("fpsave");
  } else if (al_truthy(xaAirRaTgtIsPinnedP(tgt, r))) {
    return sym("pinned");
  } else if (al_truthy(xaAirRaTgtIsReservedP(tgt, r))) {
    return sym("reserved");
  } else {
    return sym("unknown");
  }
}

/** Defines the x86-64 target register descriptor (root `rbx/r14/r15`, pinned `r12/r13/rbp/rsp`, reserved `r11`). */
export function xaAirRaTargetX64(): unknown {
  return xaAirRaMkTarget("x86-64", ["rbx", "r14", "r15"], null, ["rax", "rcx", "rdx", "rsi", "rdi", "r8", "r9", "r10"], ["xmm0", "xmm1", "xmm2", "xmm3", "xmm4", "xmm5", "xmm6", "xmm7", "xmm8", "xmm9", "xmm10", "xmm11", "xmm12", "xmm13", "xmm14", "xmm15"], null, ["r12", "r13", "rbp", "rsp"], ["r11"], 8n, ["rdi", "rsi", "rdx", "rcx", "r8", "r9"], ["rax", "rdx", "rcx", "r8"]);
}

/** Defines the AArch64 target register descriptor (root `x19..x22`, rawsave `x23..x25`, fpsave `d8..d15`, reserved `x16/x17`). */
export function xaAirRaTargetA64(): unknown {
  return xaAirRaMkTarget("aarch64", ["x19", "x20", "x21", "x22"], ["x23", "x24", "x25"], ["x0", "x1", "x2", "x3", "x4", "x5", "x6", "x7", "x8", "x9", "x10", "x11", "x12", "x13", "x14", "x15"], ["d0", "d1", "d2", "d3", "d4", "d5", "d6", "d7", "d16", "d17", "d18", "d19", "d20", "d21", "d22", "d23", "d24", "d25", "d26", "d27", "d28", "d29"], ["d8", "d9", "d10", "d11", "d12", "d13", "d14", "d15"], ["x26", "x27", "x28", "x29", "x30", "sp", "x18"], ["x16", "x17"], 16n, ["x0", "x1", "x2", "x3", "x4", "x5", "x6", "x7"], ["x0", "x1", "x2", "x3", "x4", "x5", "x6", "x7"]);
}

/**
 * vreg: (vec vid name rep-type)
 * Constructs a virtual register record after normalizing its AIR representation type.
 */
export function xaAirRaMkVreg(vid: unknown, name: unknown, repType: unknown): unknown {
  return [vid, name, xaAirRaNormRep(repType)];
}

/** Accessor for the dense integer virtual register ID. */
export function xaAirRaVregId(v: unknown): unknown {
  return al_vec_ref(v, 0n);
}

/** Accessor for the source AIR variable name associated with a vreg. */
export function xaAirRaVregName(v: unknown): unknown {
  return al_vec_ref(v, 1n);
}

/** Accessor for the normalized representation string (`"val"`, `"i64"`, `"f64"`, `"ptr"`, `"b1"`, `"simd"`). */
export function xaAirRaVregRep(v: unknown): unknown {
  return al_vec_ref(v, 2n);
}

/**
 * use / def operands
 * Constructs an instruction use operand pairing a vreg ID with its register constraint.
 */
export function xaAirRaMkUse(vid: unknown, constraint: unknown): unknown {
  return [sym("use"), vid, constraint];
}

/** Constructs an instruction def operand pairing a vreg ID with its register/tied/early constraint. */
export function xaAirRaMkDef(vid: unknown, constraint: unknown): unknown {
  return [sym("def"), vid, constraint];
}

/** Accessor for the vreg ID inside a MIR use or def operand. */
export function xaAirRaOpndVid(o: unknown): unknown {
  return al_vec_ref(o, 1n);
}

/** Accessor for the allocation constraint (`'any`, `'fp`, `'scratch`, `'early`, `(fixed r)`, `(tied i)`) on an operand. */
export function xaAirRaOpndCon(o: unknown): unknown {
  return al_vec_ref(o, 2n);
}

/**
 * minst: (vec op uses defs clobbers flags)
 * flags bitmask: 1=safepoint, 2=call, 4=flag-def, 8=flag-use,
 *                16=arena-enter, 32=arena-exit, 64=catch-enter, 128=catch-exit
 */
export function xaAirRaMkMinst(op: unknown, uses: unknown, defs: unknown, clobbers: unknown, flags: unknown): unknown {
  return [op, uses, defs, clobbers, flags];
}

/** Accessor for the MIR instruction opcode string. */
export function xaAirRaMinstOp(mi: unknown): unknown {
  return al_vec_ref(mi, 0n);
}

/** Accessor for the MIR instruction's list of use operands. */
export function xaAirRaMinstUses(mi: unknown): unknown {
  return al_vec_ref(mi, 1n);
}

/** Accessor for the MIR instruction's list of def operands. */
export function xaAirRaMinstDefs(mi: unknown): unknown {
  return al_vec_ref(mi, 2n);
}

/** Accessor for the list of physical registers explicitly clobbered by a MIR instruction. */
export function xaAirRaMinstClobbers(mi: unknown): unknown {
  return al_vec_ref(mi, 3n);
}

/** Accessor for the MIR instruction's effect/control bitmask (safepoint, call, flags, arena, catch). */
export function xaAirRaMinstFlags(mi: unknown): unknown {
  return al_vec_ref(mi, 4n);
}

/**
 * mblk: (vec bid name cold-p params minsts succs edge-copies handler-p)
 * Constructs a standard (non-handler) MIR basic block with its instructions stored as a vector.
 */
export function xaAirRaMkMblk(bid: unknown, name: unknown, coldP: unknown, params: unknown, minsts: unknown, succs: unknown, edgeCopies: unknown): unknown {
  return [bid, name, coldP, params, xaAirRaToVec(minsts), succs, edgeCopies, null];
}

/** Constructs a MIR basic block with an explicit catch-handler flag for must-spill enforcement. */
export function xaAirRaMkMblkH(bid: unknown, name: unknown, coldP: unknown, handlerP: unknown, params: unknown, minsts: unknown, succs: unknown, edgeCopies: unknown): unknown {
  return [bid, name, coldP, params, xaAirRaToVec(minsts), succs, edgeCopies, al_bool((!(handlerP === null)))];
}

/** Accessor for the dense integer block ID. */
export function xaAirRaMblkId(b: unknown): unknown {
  return al_vec_ref(b, 0n);
}

/** Accessor for the symbolic/string block label name. */
export function xaAirRaMblkName(b: unknown): unknown {
  return al_vec_ref(b, 1n);
}

/** Accessor for the cold-block attribute used to push slow paths to the end of RPO layout. */
export function xaAirRaMblkColdP(b: unknown): unknown {
  return al_vec_ref(b, 2n);
}

/** Accessor for the block's SSA parameter vreg IDs. */
export function xaAirRaMblkParams(b: unknown): unknown {
  return al_vec_ref(b, 3n);
}

/** Accessor for the block's vector of MIR instructions (including its lowered terminator). */
export function xaAirRaMblkMinsts(b: unknown): unknown {
  return al_vec_ref(b, 4n);
}

/** Accessor for the block's sorted successor block IDs (including abnormal catch edges). */
export function xaAirRaMblkSuccs(b: unknown): unknown {
  return al_vec_ref(b, 5n);
}

/** Accessor for outgoing SSA block-argument parallel copies `((succ-bid ((dst . src) ...)) ...)`. */
export function xaAirRaMblkEdgeCopies(b: unknown): unknown {
  return al_vec_ref(b, 6n);
}

/** Returns true if the block carries the catch-handler flag at index 7. */
export function xaAirRaMblkHandlerP(b: unknown): unknown {
  return al_vec_ref(b, 7n);
}

/**
 * mfn: (vec 'ra-mfn name vregs blks has-safepoint has-catch attrs)
 * Constructs a MIR function record with vreg and block vectors plus safepoint/catch summary flags.
 */
export function xaAirRaMkMfn(name: unknown, vregs: unknown, blks: unknown, hasSafepoint: unknown, hasCatch: unknown, attrs: unknown): unknown {
  return [sym("ra-mfn"), name, xaAirRaToVec(vregs), xaAirRaToVec(blks), hasSafepoint, hasCatch, attrs];
}

/** Accessor for the MIR function name. */
export function xaAirRaMfnName(f: unknown): unknown {
  return al_vec_ref(f, 1n);
}

/** Accessor for the MIR function's vreg descriptor vector. */
export function xaAirRaMfnVregs(f: unknown): unknown {
  return al_vec_ref(f, 2n);
}

/** Accessor for the MIR function's MIR basic block vector. */
export function xaAirRaMfnBlks(f: unknown): unknown {
  return al_vec_ref(f, 3n);
}

/** Accessor for whether the function contains any safepoint (forcing a GC-counted frame). */
export function xaAirRaMfnHasSafepoint(f: unknown): unknown {
  return al_vec_ref(f, 4n);
}

/** Accessor for whether the function uses exception catching (forcing full callee-saved preservation). */
export function xaAirRaMfnHasCatch(f: unknown): unknown {
  return al_vec_ref(f, 5n);
}

/** Accessor for the function-level AIR attributes propagated onto the MIR function. */
export function xaAirRaMfnAttrs(f: unknown): unknown {
  return al_vec_ref(f, 6n);
}

/**
 * Canonicalizes AIR value types (including narrow ints, f32/f64, and vector forms) to allocator rep strings.
 * Already-canonical lowercase spellings (the common case) return without allocating a downcased copy.
 */
export function xaAirRaNormRep(ty: unknown): unknown {
  if (stringp(ty)) {
    if (al_equal(ty, "val")) {
      return "val";
    } else if (al_equal(ty, "i64")) {
      return "i64";
    } else if (al_equal(ty, "ptr")) {
      return "ptr";
    } else if (al_equal(ty, "f64")) {
      return "f64";
    } else if (al_equal(ty, "b1")) {
      return "b1";
    } else {
      return xaAirRaNormRepSlow(ty);
    }
  } else if (symbolp(ty)) {
    return xaAirRaNormRep(stringDowncase(symbolToString(ty)));
  } else if ((pairp(ty) && (al_equal(head(ty), sym("vec")) || al_equal(head(ty), sym("v"))))) {
    return "simd";
  } else {
    return "val";
  }
}

/** Case-insensitive fallback of `xa-air-ra-norm-rep` for string types outside the canonical fast path. */
export function xaAirRaNormRepSlow(ty: unknown): unknown {
  const s = stringDowncase(ty);
  if (al_equal(s, "val")) {
    return "val";
  } else if ((al_equal(s, "i64") || al_equal(s, "i32") || al_equal(s, "i16") || al_equal(s, "i8"))) {
    return "i64";
  } else if ((al_equal(s, "f64") || al_equal(s, "f32"))) {
    return "f64";
  } else if (al_equal(s, "ptr")) {
    return "ptr";
  } else if (al_equal(s, "b1")) {
    return "b1";
  } else if (al_equal(s, "simd")) {
    return "simd";
  } else {
    return "val";
  }
}

/** Maps a normalized rep string into the allocator's four register/spill classes: `val`, `fp`, `simd`, or `raw-int`. */
export function xaAirRaRepKind(rep: unknown): unknown {
  if (stringp(rep)) {
    if (al_equal(rep, "val")) {
      return sym("val");
    } else if ((al_equal(rep, "i64") || al_equal(rep, "ptr") || al_equal(rep, "b1"))) {
      return sym("raw-int");
    } else if (al_equal(rep, "f64")) {
      return sym("fp");
    } else if (al_equal(rep, "simd")) {
      return sym("simd");
    } else {
      const nr = xaAirRaNormRepSlow(rep);
      if (al_equal(nr, "val")) {
        return sym("val");
      } else if (al_equal(nr, "f64")) {
        return sym("fp");
      } else if (al_equal(nr, "simd")) {
        return sym("simd");
      } else {
        return sym("raw-int");
      }
    }
  } else {
    const nr = xaAirRaNormRep(rep);
    if (al_equal(nr, "val")) {
      return sym("val");
    } else if (al_equal(nr, "f64")) {
      return sym("fp");
    } else if (al_equal(nr, "simd")) {
      return sym("simd");
    } else {
      return sym("raw-int");
    }
  }
}

/**
 * AIR -> Mock-MIR Bridge (xa-air-ra-from-air-fn)
 * Assigns dense sequential vreg IDs to ordered AIR variables and builds name-to-vid and vid-to-rep maps.
 */
export function xaAirRaBridgeVregsLoop(vars: unknown, valtbl: unknown, vid: unknown, vmap: unknown, vrepM: unknown, acc: unknown): unknown {
  if ((vars === null)) {
    return [vmap, vrepM, xaAirListToVec(reverse(acc))];
  } else {
    const nm = head(vars);
    const ty = xaAirVValType(nm, valtbl);
    const rep = xaAirRaNormRep(((ty === null) ? "val" : ty));
    return xaAirRaBridgeVregsLoop(tail(vars), valtbl, al_wrap((vid + 1n)), mapPut(vmap, nm, vid), mapPut(vrepM, vid, rep), cons(xaAirRaMkVreg(vid, nm, rep), acc));
  }
}

/** Maps every AIR block label name to its dense integer block ID. */
export function xaAirRaBridgeBlkMapLoop(blocks: unknown, i: unknown, n: unknown, bmap: unknown): unknown {
  if ((i >= n)) {
    return bmap;
  } else {
    const blk = xaAirVBlkAt(blocks, i);
    const bname = xaAirBlkName(blk);
    return xaAirRaBridgeBlkMapLoop(blocks, al_wrap((i + 1n)), n, mapPut(bmap, bname, i));
  }
}

/** Resolves an AIR block's formal parameter names to their assigned MIR vreg IDs. */
export function xaAirRaBridgeParamVids(params: unknown, vmap: unknown, acc: unknown): unknown {
  if ((params === null)) {
    return reverse(acc);
  } else {
    const nm = xaAirVParamName(head(params));
    const vid = vmap.get(nm);
    return xaAirRaBridgeParamVids(tail(params), vmap, ((vid === null) ? acc : cons(vid, acc)));
  }
}

/** Builds a block-indexed vector of formal parameter vreg ID lists for edge-copy construction. */
export function xaAirRaBridgeBlkParamVidsLoop(blocks: unknown, i: unknown, n: unknown, vmap: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return xaAirListToVec(reverse(acc));
  } else {
    const blk = xaAirVBlkAt(blocks, i);
    return xaAirRaBridgeBlkParamVidsLoop(blocks, al_wrap((i + 1n)), n, vmap, cons(xaAirRaBridgeParamVids(xaAirBlkParams(blk), vmap, null), acc));
  }
}

/** Classifies high-level AIR heap/runtime ops that may trigger GC and therefore act as safepoints. */
export function xaAirRaBridgeIsHGcOpP(opstr: unknown): unknown {
  return (al_equal(opstr, "h.cons") || (al_equal(opstr, "h.vec.new") || (al_equal(opstr, "h.vec.set") || (al_equal(opstr, "h.vec.set.reuse") || (al_equal(opstr, "h.map.put") || (al_equal(opstr, "h.map.put.reuse") || (al_equal(opstr, "h.rev.reuse") || (al_equal(opstr, "h.str.cat") || (al_equal(opstr, "h.struct.new") || (al_equal(opstr, "h.clo.new") || (al_equal(opstr, "h.f64.box") || (al_equal(opstr, "h.add") || (al_equal(opstr, "h.sub") || (al_equal(opstr, "h.mul") || (al_equal(opstr, "h.div") || (al_equal(opstr, "h.mod") || (al_equal(opstr, "h.equal") || (al_equal(opstr, "l.alloc") || (al_equal(opstr, "l.alloc.fill") || (al_equal(opstr, "h.car") || (al_equal(opstr, "h.cdr") || (al_equal(opstr, "h.vec.ref") || (al_equal(opstr, "h.map.get") || al_equal(opstr, "h.catch.exit"))))))))))))))))))))))));
}

/** Classifies AIR comparison and overflow-arithmetic ops that define hardware condition flags. */
export function xaAirRaBridgeIsFlagDefOpP(opstr: unknown): unknown {
  return (al_equal(opstr, "l.add.ovf") || (al_equal(opstr, "l.sub.ovf") || (al_equal(opstr, "l.mul.ovf") || (al_equal(opstr, "l.add.c") || (al_equal(opstr, "l.sub.c") || (al_equal(opstr, "l.eq") || (al_equal(opstr, "l.ne") || (al_equal(opstr, "l.lt") || (al_equal(opstr, "l.le") || (al_equal(opstr, "l.gt") || (al_equal(opstr, "l.ge") || (al_equal(opstr, "l.ult") || (al_equal(opstr, "l.ule") || (al_equal(opstr, "l.ugt") || (al_equal(opstr, "l.uge") || (al_equal(opstr, "l.fcmp") || (al_equal(opstr, "h.is") || (al_equal(opstr, "h.null?") || (al_equal(opstr, "h.lt") || (al_equal(opstr, "h.le") || (al_equal(opstr, "h.gt") || (al_equal(opstr, "h.ge") || (al_equal(opstr, "h.eq") || al_equal(opstr, "h.ne"))))))))))))))))))))))));
}

/** Classifies AIR binary ops lowered to destructive two-address x86-64 instructions needing a tied def. */
export function xaAirRaBridgeIsX642addrP(opstr: unknown): unknown {
  return (al_equal(opstr, "l.add") || (al_equal(opstr, "l.sub") || (al_equal(opstr, "l.and") || (al_equal(opstr, "l.or") || (al_equal(opstr, "l.xor") || (al_equal(opstr, "l.shl") || (al_equal(opstr, "l.shr") || (al_equal(opstr, "l.sar") || (al_equal(opstr, "l.add.ovf") || (al_equal(opstr, "l.sub.ovf") || (al_equal(opstr, "h.fx.add") || (al_equal(opstr, "h.fx.sub") || (al_equal(opstr, "h.fx.and") || (al_equal(opstr, "h.fx.or") || (al_equal(opstr, "h.fx.xor") || (al_equal(opstr, "l.fadd") || (al_equal(opstr, "l.fsub") || (al_equal(opstr, "l.fmul") || al_equal(opstr, "l.fdiv")))))))))))))))))));
}

/** Resolves an AIR instruction's destination names to their MIR vreg IDs. */
export function xaAirRaBridgeDstVids(dsts: unknown, vmap: unknown, acc: unknown): unknown {
  if ((dsts === null)) {
    return reverse(acc);
  } else {
    const vid = vmap.get(xaAirVDstName(head(dsts)));
    return xaAirRaBridgeDstVids(tail(dsts), vmap, ((vid === null) ? acc : cons(vid, acc)));
  }
}

/**
 * Build uses preserving raw argument positions!
 * For calls: handles closure arg0 (`clo-reg`) + separate GPR vs FP arg register indices.
 */
export function xaAirRaBridgeBuildUsesRaw(rawArgs: unknown, rawIdx: unknown, vmap: unknown, vrepM: unknown, opstr: unknown, target: unknown, callP: unknown, cloCallP: unknown, x64P: unknown, gidx: unknown, fidx: unknown, acc: unknown): unknown {
  if ((rawArgs === null)) {
    return reverse(acc);
  } else {
    const a = head(rawArgs);
    if ((!(al_eq(xaAirVOpTag(a), sym("var"))))) {
      return xaAirRaBridgeBuildUsesRaw(tail(rawArgs), al_wrap((rawIdx + 1n)), vmap, vrepM, opstr, target, callP, cloCallP, x64P, gidx, fidx, acc);
    } else {
      const vid = vmap.get(xaAirVOpArg1(a));
      if ((vid === null)) {
        return xaAirRaBridgeBuildUsesRaw(tail(rawArgs), al_wrap((rawIdx + 1n)), vmap, vrepM, opstr, target, callP, cloCallP, x64P, gidx, fidx, acc);
      } else {
        const rep0 = vrepM.get(vid);
        const rep = ((rep0 === null) ? "val" : rep0);
        const rk = xaAirRaRepKind(rep);
        const targs = xaAirRaTgtArgs(target);
        const tfp = xaAirRaTgtFp(target);
        const cloReg = (al_truthy(x64P) ? "r10" : "x9");
        const sdivP = (al_equal(opstr, "l.sdiv") || (al_equal(opstr, "l.udiv") || (al_equal(opstr, "l.srem") || al_equal(opstr, "l.urem"))));
        const mulhP = (al_equal(opstr, "l.mulh") || al_equal(opstr, "l.umulh"));
        const shiftP = (al_equal(opstr, "l.shl") || (al_equal(opstr, "l.shr") || al_equal(opstr, "l.sar")));
        const con = ((al_truthy(cloCallP) && (rawIdx === 0n)) ? [sym("fixed"), cloReg] : (al_truthy(callP) ? (al_eq(rk, sym("fp")) ? ((fidx < 8n) ? [sym("fixed"), nth(fidx, tfp)] : sym("fp")) : (al_eq(rk, sym("simd")) ? sym("fp") : ((gidx < xaListLen(targs)) ? [sym("fixed"), nth(gidx, targs)] : sym("any")))) : ((al_truthy(x64P) && (al_truthy(sdivP) || al_truthy(mulhP)) && (rawIdx === 0n)) ? [sym("fixed"), "rax"] : ((al_truthy(x64P) && al_truthy(sdivP) && (rawIdx === 1n)) ? sym("scratch") : ((al_truthy(x64P) && al_truthy(shiftP) && (rawIdx === 1n)) ? [sym("fixed"), "rcx"] : ((al_eq(rk, sym("fp")) || al_eq(rk, sym("simd"))) ? sym("fp") : sym("any")))))));
        const gidx1 = ((al_truthy(callP) && (!(al_truthy(cloCallP) && (rawIdx === 0n))) && (!(al_eq(rk, sym("fp")))) && (!(al_eq(rk, sym("simd"))))) ? al_wrap((gidx + 1n)) : gidx);
        const fidx1 = ((al_truthy(callP) && al_eq(rk, sym("fp"))) ? al_wrap((fidx + 1n)) : fidx);
        return xaAirRaBridgeBuildUsesRaw(tail(rawArgs), al_wrap((rawIdx + 1n)), vmap, vrepM, opstr, target, callP, cloCallP, x64P, gidx1, fidx1, cons(xaAirRaMkUse(vid, con), acc));
      }
    }
  }
}

/** Build defs separating GPR vs FP return regs and checking raw arg0 for tied0 */
export function xaAirRaBridgeBuildDefs(dvids: unknown, idx: unknown, vrepM: unknown, opstr: unknown, target: unknown, callP: unknown, retP: unknown, tied0Ok: unknown, x64P: unknown, gidx: unknown, fidx: unknown, acc: unknown): unknown {
  if ((dvids === null)) {
    return reverse(acc);
  } else {
    const vid = head(dvids);
    const rep0 = vrepM.get(vid);
    const rep = ((rep0 === null) ? "val" : rep0);
    const rk = xaAirRaRepKind(rep);
    const trets = xaAirRaTgtRets(target);
    const tfp = xaAirRaTgtFp(target);
    const sdivP = (al_equal(opstr, "l.sdiv") || al_equal(opstr, "l.udiv"));
    const sremP = (al_equal(opstr, "l.srem") || al_equal(opstr, "l.urem"));
    const mulhP = (al_equal(opstr, "l.mulh") || al_equal(opstr, "l.umulh"));
    const con = (((idx === 0n) && al_truthy(x64P) && al_truthy(sdivP)) ? [sym("fixed"), "rax"] : (((idx === 0n) && al_truthy(x64P) && (al_truthy(sremP) || al_truthy(mulhP))) ? [sym("fixed"), "rdx"] : (((idx === 0n) && al_truthy(tied0Ok)) ? [sym("tied"), 0n] : ((al_truthy(callP) || al_truthy(retP)) ? (al_eq(rk, sym("fp")) ? ((fidx < 8n) ? [sym("fixed"), nth(fidx, tfp)] : sym("fp")) : (al_eq(rk, sym("simd")) ? sym("fp") : ((gidx < xaListLen(trets)) ? [sym("fixed"), nth(gidx, trets)] : sym("any")))) : ((al_eq(rk, sym("fp")) || al_eq(rk, sym("simd"))) ? sym("fp") : sym("any"))))));
    const gidx1 = (((al_truthy(callP) || al_truthy(retP)) && (!(al_eq(rk, sym("fp")))) && (!(al_eq(rk, sym("simd"))))) ? al_wrap((gidx + 1n)) : gidx);
    const fidx1 = (((al_truthy(callP) || al_truthy(retP)) && al_eq(rk, sym("fp"))) ? al_wrap((fidx + 1n)) : fidx);
    return xaAirRaBridgeBuildDefs(tail(dvids), al_wrap((idx + 1n)), vrepM, opstr, target, callP, retP, tied0Ok, x64P, gidx1, fidx1, cons(xaAirRaMkDef(vid, con), acc));
  }
}

/** Checks whether raw argument 0 is a variable operand so x86-64 two-address ops can legally tie def0 to use0. */
export function xaAirRaBridgeRawArg0VarP(rawArgs: unknown): unknown {
  return (pairp(rawArgs) && al_eq(xaAirVOpTag(head(rawArgs)), sym("var")));
}

/** Lowers one AIR instruction into a MIR instruction with ABI constraints, clobber sets, and effect flags. */
export function xaAirRaBridgeInst(ins: unknown, vmap: unknown, vrepM: unknown, target: unknown): unknown {
  const op = xaAirInstOp(ins);
  const opstr = String(op);
  const x64P = al_equal(xaAirRaTgtName(target), "x86-64");
  const rawArgs = xaAirInstArgs(ins);
  const defVids = xaAirRaBridgeDstVids(xaAirInstDsts(ins), vmap, null);
  const attrs = xaAirInstAttrs(ins);
  const callP = xaAirVAnyCallOpP(opstr);
  const cloCallP = (al_equal(opstr, "call.clo") || al_equal(opstr, "h.mv.call"));
  const ngAttr = xaAirVGetAttr(attrs, "nogc");
  const aeres = xaAirVAttrEffMask(attrs, 0n, null);
  const nogcCallP = (al_equal(opstr, "call.rt") && (al_bool((!(ngAttr === null))) && (al_bool((!(tail(ngAttr) === null))) && (al_bool(((tail(aeres) & 28n) === 0n)) && al_bool((xaAirVHasAttrP(attrs, "safepoint") === null))))));
  const arenaEnterP = al_equal(opstr, "h.arena.enter");
  const arenaExitP = al_equal(opstr, "h.arena.exit");
  const catchEnterP = al_equal(opstr, "h.catch.enter");
  const catchExitP = al_equal(opstr, "h.catch.exit");
  const safepointP = al_or((al_truthy(callP) ? al_bool((!al_truthy(nogcCallP))) : null), () => (al_truthy(arenaExitP) ? arenaExitP : (al_truthy(catchEnterP) ? catchEnterP : (al_truthy(catchExitP) ? catchExitP : xaAirRaBridgeIsHGcOpP(opstr)))));
  const flagDefP = xaAirRaBridgeIsFlagDefOpP(opstr);
  const flagUseP = al_equal(opstr, "l.select");
  const f0 = (al_truthy(safepointP) ? 1n : 0n);
  const f1 = (al_truthy(callP) ? (f0 | 2n) : f0);
  const f2 = (al_truthy(flagDefP) ? (f1 | 4n) : f1);
  const f3 = (al_truthy(flagUseP) ? (f2 | 8n) : f2);
  const f4 = (al_truthy(arenaEnterP) ? (f3 | 16n) : f3);
  const f5 = (al_truthy(arenaExitP) ? (f4 | 32n) : f4);
  const f6 = (al_truthy(catchEnterP) ? (f5 | 64n) : f5);
  const flags = (al_truthy(catchExitP) ? (f6 | 128n) : f6);
  const sdivP = (al_equal(opstr, "l.sdiv") || (al_equal(opstr, "l.udiv") || (al_equal(opstr, "l.srem") || al_equal(opstr, "l.urem"))));
  const mulClobP = (al_equal(opstr, "l.mulh") || (al_equal(opstr, "l.umulh") || (al_equal(opstr, "l.mul.ovf") || (al_equal(opstr, "h.fx.div") || al_equal(opstr, "h.fx.mod")))));
  const sysP = al_equal(opstr, "l.sys");
  const clobbers = ((al_truthy(callP) || al_truthy(arenaExitP) || al_truthy(safepointP) || al_truthy(arenaEnterP)) ? xaAirRaTgtAllCaller(target) : ((al_truthy(x64P) && al_truthy(sysP)) ? ["rax", "rcx", "r11"] : (al_truthy(sysP) ? xaAirRaTgtScratch(target) : ((al_truthy(x64P) && (al_truthy(sdivP) || al_truthy(mulClobP))) ? ["rax", "rdx"] : null))));
  const uses = xaAirRaBridgeBuildUsesRaw(rawArgs, 0n, vmap, vrepM, opstr, target, callP, cloCallP, x64P, 0n, 0n, null);
  const tied0Ok = (al_truthy(x64P) ? (al_truthy(xaAirRaBridgeIsX642addrP(opstr)) ? (al_truthy(xaAirRaBridgeRawArg0VarP(rawArgs)) ? (pairp(uses) && pairp(defVids)) : null) : null) : null);
  const defs = xaAirRaBridgeBuildDefs(defVids, 0n, vrepM, opstr, target, callP, null, tied0Ok, x64P, 0n, 0n, null);
  return xaAirRaMkMinst(opstr, uses, defs, clobbers, flags);
}

/** Lowers all body instructions of an AIR block into an ordered list of MIR instructions. */
export function xaAirRaBridgeInstsLoop(insts: unknown, i: unknown, n: unknown, vmap: unknown, vrepM: unknown, target: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return reverse(acc);
  } else {
    return xaAirRaBridgeInstsLoop(insts, al_wrap((i + 1n)), n, vmap, vrepM, target, cons(xaAirRaBridgeInst(xaAirVInstAt(insts, i), vmap, vrepM, target), acc));
  }
}

/** Zips successor block parameter vregs with branch variable arguments to form `(dst . src)` edge-copy pairs. */
export function xaAirRaBridgeEdgePairs(params: unknown, args: unknown, vmap: unknown, acc: unknown): unknown {
  if (((params === null) || (args === null))) {
    return reverse(acc);
  } else {
    const pvid = head(params);
    const aop = head(args);
    if (al_eq(xaAirVOpTag(aop), sym("var"))) {
      const vid = vmap.get(xaAirVOpArg1(aop));
      if ((vid === null)) {
        return xaAirRaBridgeEdgePairs(tail(params), tail(args), vmap, acc);
      } else {
        return xaAirRaBridgeEdgePairs(tail(params), tail(args), vmap, cons(cons(pvid, vid), acc));
      }
    } else {
      return xaAirRaBridgeEdgePairs(tail(params), tail(args), vmap, acc);
    }
  }
}

/** Extracts successor block IDs and edge-copy lists from branch/switch target operands. */
export function xaAirRaBridgeBlkRefsLoop(xs: unknown, bmap: unknown, bpvids: unknown, vmap: unknown, succsAcc: unknown, ecAcc: unknown): unknown {
  if ((xs === null)) {
    return cons(reverse(succsAcc), reverse(ecAcc));
  } else {
    const it = head(xs);
    const bref = (al_eq(xaAirVOpTag(it), sym("sw-arm")) ? xaAirVOpArg2(it) : it);
    if (al_eq(xaAirVOpTag(bref), sym("blk-ref"))) {
      const bname = xaAirVOpArg1(bref);
      const bargs = xaAirVOpArg2(bref);
      const sbid = bmap.get(bname);
      if ((sbid === null)) {
        return xaAirRaBridgeBlkRefsLoop(tail(xs), bmap, bpvids, vmap, succsAcc, ecAcc);
      } else {
        const sparams = ((vecp(bpvids) && (sbid < al_len(bpvids))) ? al_vec_ref(bpvids, sbid) : null);
        const pairs = xaAirRaBridgeEdgePairs(sparams, bargs, vmap, null);
        return xaAirRaBridgeBlkRefsLoop(tail(xs), bmap, bpvids, vmap, cons(sbid, succsAcc), ((pairs === null) ? ecAcc : cons([sbid, pairs], ecAcc)));
      }
    } else {
      return xaAirRaBridgeBlkRefsLoop(tail(xs), bmap, bpvids, vmap, succsAcc, ecAcc);
    }
  }
}

/** Scans block body instructions for `h.case` dispatch ops to collect their target successors and edge copies. */
export function xaAirRaBridgeHcaseRefsInsts(insts: unknown, i: unknown, n: unknown, bmap: unknown, bpvids: unknown, vmap: unknown, succsAcc: unknown, ecAcc: unknown): unknown {
  if ((i >= n)) {
    return cons(succsAcc, ecAcc);
  } else {
    const ins = xaAirVInstAt(insts, i);
    const opstr = String(xaAirInstOp(ins));
    if (al_equal(opstr, "h.case")) {
      const refs = xaAirRaBridgeBlkRefsLoop(xaAirInstArgs(ins), bmap, bpvids, vmap, null, null);
      return xaAirRaBridgeHcaseRefsInsts(insts, al_wrap((i + 1n)), n, bmap, bpvids, vmap, xaAppendFast(succsAcc, head(refs)), xaAppendFast(ecAcc, tail(refs)));
    } else {
      return xaAirRaBridgeHcaseRefsInsts(insts, al_wrap((i + 1n)), n, bmap, bpvids, vmap, succsAcc, ecAcc);
    }
  }
}

/**
 * Compute catch handler targets & active catch stack per block on air-fn
 * Simulates `h.catch.enter`/`h.catch.exit` stack updates across a block and records abnormal edges to active handlers.
 */
export function xaAirRaBridgeCatchStepInsts(insts: unknown, i: unknown, n: unknown, bmap: unknown, cstk: unknown, abnAcc: unknown, htargetsAcc: unknown, pushedFull: unknown): unknown {
  if ((i >= n)) {
    return [cstk, abnAcc, htargetsAcc];
  } else {
    const ins = xaAirVInstAt(insts, i);
    const opstr = String(xaAirInstOp(ins));
    if (al_equal(opstr, "h.catch.enter")) {
      const refs = xaAirRaBridgeBlkRefsLoop(xaAirInstArgs(ins), bmap, [], new Map(), null, null);
      const hid = (pairp(head(refs)) ? head(head(refs)) : null);
      if ((hid === null)) {
        return xaAirRaBridgeCatchStepInsts(insts, al_wrap((i + 1n)), n, bmap, cstk, abnAcc, htargetsAcc, pushedFull);
      } else {
        return xaAirRaBridgeCatchStepInsts(insts, al_wrap((i + 1n)), n, bmap, cons(hid, cstk), cons(hid, abnAcc), cons([hid, cstk], htargetsAcc), null);
      }
    } else if (al_equal(opstr, "h.catch.exit")) {
      return xaAirRaBridgeCatchStepInsts(insts, al_wrap((i + 1n)), n, bmap, (pairp(cstk) ? tail(cstk) : null), abnAcc, htargetsAcc, null);
    } else {
      const callP = xaAirVAnyCallOpP(opstr);
      if ((al_truthy(callP) && pairp(cstk))) {
        if (al_truthy(pushedFull)) {
          return xaAirRaBridgeCatchStepInsts(insts, al_wrap((i + 1n)), n, bmap, cstk, abnAcc, htargetsAcc, true);
        } else {
          return xaAirRaBridgeCatchStepInsts(insts, al_wrap((i + 1n)), n, bmap, cstk, xaAppendFast(cstk, abnAcc), htargetsAcc, true);
        }
      } else {
        return xaAirRaBridgeCatchStepInsts(insts, al_wrap((i + 1n)), n, bmap, cstk, abnAcc, htargetsAcc, pushedFull);
      }
    }
  }
}

/** Collects normal CFG successors of an AIR block for forward catch-stack propagation. */
export function xaAirRaBridgeCatchSuccs(blocks: unknown, blk: unknown, bmap: unknown): unknown {
  const insts = xaAirBlkInsts(blk);
  const term = xaAirBlkTerm(blk);
  const hr = xaAirRaBridgeHcaseRefsInsts(insts, 0n, xaAirVNinsts(insts), bmap, [], new Map(), null, null);
  const tr = ((term === null) ? cons(null, null) : xaAirRaBridgeBlkRefsLoop(xaAirTermArgs(term), bmap, [], new Map(), null, null));
  return xaAirRaIsetFromList(xaAppendFast(head(hr), head(tr)));
}

/** Seeds unvisited successor blocks onto the catch-stack BFS worklist with the outgoing catch stack. */
export function xaAirRaBridgeCatchWlPush(targets: unknown, cstk: unknown, cstkIn: unknown, q: unknown, vis: unknown): unknown {
  if ((targets === null)) {
    return [cstkIn, q, vis];
  } else {
    const tb = head(targets);
    if ((!vis.has(tb))) {
      return xaAirRaBridgeCatchWlPush(tail(targets), cstk, mapPut(cstkIn, tb, cstk), xaAirRaQPush(tb, q), mapPut(vis, tb, true));
    } else {
      return xaAirRaBridgeCatchWlPush(tail(targets), cstk, cstkIn, q, vis);
    }
  }
}

/** Enqueues newly discovered catch handler blocks with the enclosing catch stack active before `h.catch.enter`. */
export function xaAirRaBridgeCatchPropHandlers(htargets: unknown, cstkIn: unknown, q: unknown, vis: unknown): unknown {
  if ((htargets === null)) {
    return [cstkIn, q, vis];
  } else {
    const h = head(htargets);
    const res = xaAirRaBridgeCatchWlPush([nth(0n, h)], nth(1n, h), cstkIn, q, vis);
    return xaAirRaBridgeCatchPropHandlers(tail(htargets), nth(0n, res), nth(1n, res), nth(2n, res));
  }
}

/** Runs forward BFS over the AIR CFG to compute abnormal control-flow edges from throwing blocks to active handlers. */
export function xaAirRaBridgeCatchWl(q: unknown, vis: unknown, blocks: unknown, bmap: unknown, cstkIn: unknown, abnEdgesM: unknown): unknown {
  if (al_truthy(xaAirRaQEmptyP(q))) {
    return abnEdgesM;
  } else {
    const pop = xaAirRaQPop(q);
    const bid = head(pop);
    const q1 = tail(pop);
    const blk = xaAirVBlkAt(blocks, bid);
    const insts = xaAirBlkInsts(blk);
    const term = xaAirBlkTerm(blk);
    const tmOp = ((term === null) ? "" : String(xaAirTermOp(term)));
    const stk0 = cstkIn.get(bid);
    const sr = xaAirRaBridgeCatchStepInsts(insts, 0n, xaAirVNinsts(insts), bmap, stk0, null, null, null);
    const stk1 = nth(0n, sr);
    const abn0 = nth(1n, sr);
    const htargets = nth(2n, sr);
    const abn2 = ((pairp(stk1) && al_equal(tmOp, "h.catch-ret")) ? xaAppendFast(stk1, abn0) : abn0);
    const abnM1 = ((abn2 === null) ? abnEdgesM : mapPut(abnEdgesM, bid, xaAirRaIsetFromList(abn2)));
    const succs = xaAirRaBridgeCatchSuccs(blocks, blk, bmap);
    const pr1 = xaAirRaBridgeCatchWlPush(succs, stk1, cstkIn, q1, vis);
    const pr2 = xaAirRaBridgeCatchPropHandlers(htargets, nth(0n, pr1), nth(1n, pr1), nth(2n, pr1));
    return xaAirRaBridgeCatchWl(nth(1n, pr2), nth(2n, pr2), blocks, bmap, nth(0n, pr2), abnM1);
  }
}

/** Returns true if any MIR instruction in a list has at least one bit set from the given flags mask. */
export function xaAirRaBridgeAnyFlagP(minsts: unknown, mask: unknown): unknown {
  if ((minsts === null)) {
    return null;
  } else if ((!((xaAirRaMinstFlags(head(minsts)) & mask) === 0n))) {
    return true;
  } else {
    return xaAirRaBridgeAnyFlagP(tail(minsts), mask);
  }
}

/** Lowers every AIR block (body, terminator, normal/abnormal successors, edge copies) and tracks function-wide safepoint/catch flags. */
export function xaAirRaBridgeBlocksLoop(blocks: unknown, i: unknown, n: unknown, bmap: unknown, bpvids: unknown, vmap: unknown, vrepM: unknown, abnEdgesM: unknown, target: unknown, blkAcc: unknown, spP: unknown, catchP: unknown): unknown {
  if ((i >= n)) {
    return [xaAirListToVec(reverse(blkAcc)), spP, catchP];
  } else {
    const blk = xaAirVBlkAt(blocks, i);
    const bname = xaAirBlkName(blk);
    const battrs = xaAirBlkAttrs(blk);
    const coldP = xaAirVHasAttrP(battrs, "cold");
    const handlerP = xaAirVHasAttrP(battrs, "handler");
    const params = al_vec_ref(bpvids, i);
    const insts = xaAirBlkInsts(blk);
    const minstsBody = xaAirRaBridgeInstsLoop(insts, 0n, xaAirVNinsts(insts), vmap, vrepM, target, null);
    const tm = xaAirBlkTerm(blk);
    const tmOp = String(xaAirTermOp(tm));
    const tmArgs = xaAirTermArgs(tm);
    const tcallP = xaAirVTailcallOpP(tmOp);
    const cloTcallP = al_equal(tmOp, "tailcall.clo");
    const retP = al_equal(tmOp, "ret");
    const brP = al_equal(tmOp, "br");
    const cretP = al_equal(tmOp, "h.catch-ret");
    const userTrapP = (al_equal(tmOp, "trap") && (pairp(tmArgs) && al_equal(xaAirVOpArg1(head(tmArgs)), "user")));
    const x64P = al_equal(xaAirRaTgtName(target), "x86-64");
    const tmUses = xaAirRaBridgeBuildUsesRaw(tmArgs, 0n, vmap, vrepM, tmOp, target, (al_truthy(retP) ? retP : tcallP), cloTcallP, x64P, 0n, 0n, null);
    const tmFlags = ((al_truthy(brP) ? 8n : 0n) | ((al_truthy(cretP) || al_truthy(userTrapP)) ? 1n : 0n));
    const tmMinst = xaAirRaMkMinst(tmOp, tmUses, null, null, tmFlags);
    const minsts = xaAppendFast(minstsBody, [tmMinst]);
    const hcaseRefs = xaAirRaBridgeHcaseRefsInsts(insts, 0n, xaAirVNinsts(insts), bmap, bpvids, vmap, null, null);
    const trefs = xaAirRaBridgeBlkRefsLoop(tmArgs, bmap, bpvids, vmap, null, null);
    const abnSuccs = abnEdgesM.get(i);
    const succs = xaAirRaIsetFromList(xaAppendFast(abnSuccs, xaAppendFast(head(hcaseRefs), head(trefs))));
    const ecs = xaAppendFast(tail(hcaseRefs), tail(trefs));
    const blkCatch = (al_truthy(handlerP) ? handlerP : al_or(xaAirRaBridgeAnyFlagP(minsts, 64n), () => al_or(xaAirRaBridgeAnyFlagP(minsts, 128n), () => cretP)));
    const blkSp = (al_truthy(blkCatch) ? blkCatch : xaAirRaBridgeAnyFlagP(minsts, 1n));
    const mblk = xaAirRaMkMblkH(i, bname, coldP, handlerP, params, minsts, succs, ecs);
    return xaAirRaBridgeBlocksLoop(blocks, al_wrap((i + 1n)), n, bmap, bpvids, vmap, vrepM, abnEdgesM, target, cons(mblk, blkAcc), (al_truthy(spP) ? spP : blkSp), (al_truthy(catchP) ? catchP : blkCatch));
  }
}

/** Fast pre-check detecting whether any AIR block has the `handler` attribute so non-catching functions skip catch BFS. */
export function xaAirRaBlocksHaveHandlerP(blocks: unknown, i: unknown, n: unknown): unknown {
  if ((i >= n)) {
    return null;
  } else if (al_truthy(xaAirVHasAttrP(xaAirBlkAttrs(xaAirVBlkAt(blocks, i)), "handler"))) {
    return true;
  } else {
    return xaAirRaBlocksHaveHandlerP(blocks, al_wrap((i + 1n)), n);
  }
}

/** Top-level AIR-to-MIR bridge producing a complete `ra-mfn` ready for RPO, liveness, and register allocation. */
export function xaAirRaFromAirFn(airFn: unknown, target: unknown): unknown {
  const blocks = xaAirFnBlocks(airFn);
  const nblks = xaAirVNblks(blocks);
  const valtbl = xaAirFnValtbl(airFn);
  const vars = xaAirVOrderedVars(airFn);
  const vr = xaAirRaBridgeVregsLoop(vars, valtbl, 0n, new Map(), new Map(), null);
  const vmap = nth(0n, vr);
  const vrepM = nth(1n, vr);
  const vregs = nth(2n, vr);
  const bmap = xaAirRaBridgeBlkMapLoop(blocks, 0n, nblks, new Map());
  const bpvids = xaAirRaBridgeBlkParamVidsLoop(blocks, 0n, nblks, vmap, null);
  const abnEdgesM = (((nblks === 0n) || (!(al_truthy(xaAirRaBlocksHaveHandlerP(blocks, 0n, nblks))))) ? new Map() : xaAirRaBridgeCatchWl(xaAirRaQPush(0n, cons(null, null)), mapPut(new Map(), 0n, true), blocks, bmap, mapPut(new Map(), 0n, null), new Map()));
  const bres = xaAirRaBridgeBlocksLoop(blocks, 0n, nblks, bmap, bpvids, vmap, vrepM, abnEdgesM, target, null, null, null);
  return xaAirRaMkMfn(xaAirFnName(airFn), vregs, nth(0n, bres), nth(1n, bres), nth(2n, bres), xaAirFnAttrs(airFn));
}

/** Returns true if `needle` occurs anywhere inside `hay` (non-allocating native substring search). */
export function xaAirRaStrHasP(hay: unknown, needle: unknown): unknown {
  return al_bool((stringFind(hay, needle, 0n) >= 0n));
}

/** Heuristically identifies cold blocks (cold/handler attr, trap/tailcall terminator, or slow/err/oob label) to defer in layout. */
export function xaAirRaRpoColdBlkP(blk: unknown): unknown {
  return al_or(xaAirRaMblkColdP(blk), () => al_or(xaAirRaMblkHandlerP(blk), () => (() => {
  const minsts = xaAirRaMblkMinsts(blk);
  const nm = al_len(minsts);
  const tmOp = ((nm > 0n) ? xaAirRaMinstOp(al_vec_ref(minsts, al_wrap((nm - 1n)))) : "");
  return al_or(xaAirVTailcallOpP(tmOp), () => (al_equal(tmOp, "trap") ? true : (() => {
  const low = stringDowncase(String(xaAirRaMblkName(blk)));
  return al_or(xaAirRaStrHasP(low, "slow"), () => al_or(xaAirRaStrHasP(low, "err"), () => al_or(xaAirRaStrHasP(low, "trap"), () => al_or(xaAirRaStrHasP(low, "oob"), () => xaAirRaStrHasP(low, "fail")))));
})()));
})()));
}

/** Evaluates `xa-air-ra-rpo-cold-blk-p` once per block into a vector so successor ordering never re-derives it per edge. */
export function xaAirRaRpoColdVecLoop(blks: unknown, i: unknown, n: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return xaAirListToVec(reverse(acc));
  } else {
    return xaAirRaRpoColdVecLoop(blks, al_wrap((i + 1n)), n, cons(xaAirRaRpoColdBlkP(al_vec_ref(blks, i)), acc));
  }
}

/**
 * Orders DFS successors with cold blocks pushed first so reverse postorder places hot paths before cold paths
 * (`cold-v` holds the precomputed per-block cold predicate).
 */
export function xaAirRaRpoSplitSuccs(succs: unknown, coldV: unknown, hotAcc: unknown, coldAcc: unknown): unknown {
  if ((succs === null)) {
    return xaAppendFast(reverse(coldAcc), reverse(hotAcc));
  } else {
    const s = head(succs);
    const coldP = ((s >= 0n) ? ((s < al_len(coldV)) ? al_vec_ref(coldV, s) : null) : null);
    if (al_truthy(coldP)) {
      return xaAirRaRpoSplitSuccs(tail(succs), coldV, hotAcc, cons(s, coldAcc));
    } else {
      return xaAirRaRpoSplitSuccs(tail(succs), coldV, cons(s, hotAcc), coldAcc);
    }
  }
}

/**
 * Returns the DFS-path successor of loop header `hd` on the explicit stack (frames top first): the block of the
 * frame directly above hd's frame, i.e. the successor of hd whose subtree just closed a back edge to hd.
 */
export function xaAirRaRpoPathChild(frames: unknown, hd: unknown): unknown {
  if ((frames === null)) {
    return null;
  } else if ((head(head(frames)) === hd)) {
    return hd;
  } else if ((pairp(tail(frames)) && (head(head(tail(frames))) === hd))) {
    return head(head(frames));
  } else {
    return xaAirRaRpoPathChild(tail(frames), hd);
  }
}

/**
 * Finds loop headers by an explicit-stack DFS from entry: a successor still on the stack closes a back edge, and the
 * header's successor on the current DFS path is recorded as inside the loop (`heads`: header -> in-loop successors).
 */
export function xaAirRaRpoHeadsLoop(stk: unknown, blks: unknown, nblks: unknown, vis: unknown, onstk: unknown, heads: unknown): unknown {
  if ((stk === null)) {
    return heads;
  } else {
    const top = head(stk);
    const remStk = tail(stk);
    const bid = head(top);
    const remSuccs = tail(top);
    if ((remSuccs === null)) {
      return xaAirRaRpoHeadsLoop(remStk, blks, nblks, vis, mapPut(onstk, bid, null), heads);
    } else {
      const s = head(remSuccs);
      const nstk = cons(cons(bid, tail(remSuccs)), remStk);
      if (((s < 0n) || (s >= nblks))) {
        return xaAirRaRpoHeadsLoop(nstk, blks, nblks, vis, onstk, heads);
      } else if ((!(onstk.get(s) === null))) {
        const child = xaAirRaRpoPathChild(nstk, s);
        const cur = heads.get(s);
        return xaAirRaRpoHeadsLoop(nstk, blks, nblks, vis, onstk, mapPut(heads, s, ((child === null) ? cur : cons(child, cur))));
      } else if (vis.has(s)) {
        return xaAirRaRpoHeadsLoop(nstk, blks, nblks, vis, onstk, heads);
      } else {
        return xaAirRaRpoHeadsLoop(cons(cons(s, xaAirRaMblkSuccs(al_vec_ref(blks, s))), nstk), blks, nblks, mapPut(vis, s, true), mapPut(onstk, s, true), heads);
      }
    }
  }
}

/** Membership test of a block id in a small id list. */
export function xaAirRaRpoMemP(x: unknown, xs: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else if ((head(xs) === x)) {
    return true;
  } else {
    return xaAirRaRpoMemP(x, tail(xs));
  }
}

/** Splits a loop header's successors into those outside the loop and the in-loop ones (recorded DFS path children). */
export function xaAirRaRpoLoopSplit(succs: unknown, inl: unknown, outAcc: unknown, inAcc: unknown): unknown {
  if ((succs === null)) {
    return xaAppendFast(reverse(outAcc), reverse(inAcc));
  } else {
    const s = head(succs);
    if (al_truthy(xaAirRaRpoMemP(s, inl))) {
      return xaAirRaRpoLoopSplit(tail(succs), inl, outAcc, cons(s, inAcc));
    } else {
      return xaAirRaRpoLoopSplit(tail(succs), inl, cons(s, outAcc), inAcc);
    }
  }
}

/**
 * DFS successor order of block `bid`: cold successors first, then hot ones; at a loop header the successors leaving
 * the loop precede those inside it, so reverse postorder lays the loop body out right after its header (intervals of
 * loop-carried values then cover only the loop, not the code after it).
 */
export function xaAirRaRpoOrderSuccs(bid: unknown, blks: unknown, coldV: unknown, heads: unknown, nblks: unknown): unknown {
  const ss = xaAirRaRpoSplitSuccs(xaAirRaMblkSuccs(al_vec_ref(blks, bid)), coldV, null, null);
  if ((pairp(ss) && pairp(tail(ss)) && heads.has(bid))) {
    return xaAirRaRpoLoopSplit(ss, heads.get(bid), null, null);
  } else {
    return ss;
  }
}

/** Iterative explicit-stack DFS building reverse postorder over reachable CFG blocks. */
export function xaAirRaRpoDfsLoop(stk: unknown, blks: unknown, coldV: unknown, heads: unknown, nblks: unknown, vis: unknown, rpo: unknown): unknown {
  if ((stk === null)) {
    return cons(vis, rpo);
  } else {
    const top = head(stk);
    const remStk = tail(stk);
    const bid = head(top);
    const remSuccs = tail(top);
    if ((remSuccs === null)) {
      return xaAirRaRpoDfsLoop(remStk, blks, coldV, heads, nblks, vis, cons(bid, rpo));
    } else {
      const s = head(remSuccs);
      const nstk = cons(cons(bid, tail(remSuccs)), remStk);
      if (((s >= 0n) && (s < nblks) && (!vis.has(s)))) {
        const ssuccs = xaAirRaRpoOrderSuccs(s, blks, coldV, heads, nblks);
        return xaAirRaRpoDfsLoop(cons(cons(s, ssuccs), nstk), blks, coldV, heads, nblks, mapPut(vis, s, true), rpo);
      } else {
        return xaAirRaRpoDfsLoop(nstk, blks, coldV, heads, nblks, vis, rpo);
      }
    }
  }
}

/** Appends RPO traversals of any unreachable blocks after reachable blocks so every block gets a linear span. */
export function xaAirRaRpoUnreachedLoop(i: unknown, nblks: unknown, blks: unknown, coldV: unknown, heads: unknown, vis: unknown, acc: unknown): unknown {
  if ((i >= nblks)) {
    return acc;
  } else if ((!vis.has(i))) {
    const ssuccs = xaAirRaRpoOrderSuccs(i, blks, coldV, heads, nblks);
    const res = xaAirRaRpoDfsLoop([cons(i, ssuccs)], blks, coldV, heads, nblks, mapPut(vis, i, true), null);
    return xaAirRaRpoUnreachedLoop(al_wrap((i + 1n)), nblks, blks, coldV, heads, head(res), xaAppendFast(acc, tail(res)));
  } else {
    return xaAirRaRpoUnreachedLoop(al_wrap((i + 1n)), nblks, blks, coldV, heads, vis, acc);
  }
}

/** Stable partition separating non-cold blocks ahead of explicitly `cold`-marked blocks. */
export function xaAirRaRpoPartitionCold(order: unknown, blks: unknown, hotAcc: unknown, coldAcc: unknown): unknown {
  if ((order === null)) {
    return xaAppendFast(reverse(hotAcc), reverse(coldAcc));
  } else {
    const bid = head(order);
    const coldP = xaAirRaMblkColdP(al_vec_ref(blks, bid));
    if (al_truthy(coldP)) {
      return xaAirRaRpoPartitionCold(tail(order), blks, hotAcc, cons(bid, coldAcc));
    } else {
      return xaAirRaRpoPartitionCold(tail(order), blks, cons(bid, hotAcc), coldAcc);
    }
  }
}

/** Bitmask-backed loop-header DFS for CFGs with `<= 60` blocks (zero vis/onstk map allocations). */
export function xaAirRaRpoHeadsBmLoop(stk: unknown, blks: unknown, nblks: unknown, vis: unknown, onstk: unknown, heads: unknown): unknown {
  if ((stk === null)) {
    return heads;
  } else {
    const top = head(stk);
    const remStk = tail(stk);
    const bid = head(top);
    const remSuccs = tail(top);
    if ((remSuccs === null)) {
      return xaAirRaRpoHeadsBmLoop(remStk, blks, nblks, vis, xaAirRaBmAndnot(onstk, al_wrap((1n << (bid & 63n)))), heads);
    } else {
      const s = head(remSuccs);
      const nstk = cons(cons(bid, tail(remSuccs)), remStk);
      if (((s < 0n) || (s >= nblks))) {
        return xaAirRaRpoHeadsBmLoop(nstk, blks, nblks, vis, onstk, heads);
      } else {
        const sbit = al_wrap((1n << (s & 63n)));
        if ((!((onstk & sbit) === 0n))) {
          const child = xaAirRaRpoPathChild(nstk, s);
          const cur = heads.get(s);
          return xaAirRaRpoHeadsBmLoop(nstk, blks, nblks, vis, onstk, mapPut(heads, s, ((child === null) ? cur : cons(child, cur))));
        } else if ((!((vis & sbit) === 0n))) {
          return xaAirRaRpoHeadsBmLoop(nstk, blks, nblks, vis, onstk, heads);
        } else {
          return xaAirRaRpoHeadsBmLoop(cons(cons(s, xaAirRaMblkSuccs(al_vec_ref(blks, s))), nstk), blks, nblks, (vis | sbit), (onstk | sbit), heads);
        }
      }
    }
  }
}

/** Bitmask-backed explicit-stack DFS building reverse postorder for CFGs with `<= 60` blocks. */
export function xaAirRaRpoDfsBmLoop(stk: unknown, blks: unknown, coldV: unknown, heads: unknown, nblks: unknown, vis: unknown, rpo: unknown): unknown {
  if ((stk === null)) {
    return cons(vis, rpo);
  } else {
    const top = head(stk);
    const remStk = tail(stk);
    const bid = head(top);
    const remSuccs = tail(top);
    if ((remSuccs === null)) {
      return xaAirRaRpoDfsBmLoop(remStk, blks, coldV, heads, nblks, vis, cons(bid, rpo));
    } else {
      const s = head(remSuccs);
      const nstk = cons(cons(bid, tail(remSuccs)), remStk);
      if (((s >= 0n) && (s < nblks) && ((vis & al_wrap((1n << (s & 63n)))) === 0n))) {
        const ssuccs = xaAirRaRpoOrderSuccs(s, blks, coldV, heads, nblks);
        return xaAirRaRpoDfsBmLoop(cons(cons(s, ssuccs), nstk), blks, coldV, heads, nblks, (vis | al_wrap((1n << (s & 63n)))), rpo);
      } else {
        return xaAirRaRpoDfsBmLoop(nstk, blks, coldV, heads, nblks, vis, rpo);
      }
    }
  }
}

/** Bitmask-backed unreachable-block RPO collector for CFGs with `<= 60` blocks. */
export function xaAirRaRpoUnreachedBmLoop(i: unknown, nblks: unknown, blks: unknown, coldV: unknown, heads: unknown, vis: unknown, acc: unknown): unknown {
  if ((i >= nblks)) {
    return acc;
  } else if (((vis & al_wrap((1n << (i & 63n)))) === 0n)) {
    const ssuccs = xaAirRaRpoOrderSuccs(i, blks, coldV, heads, nblks);
    const res = xaAirRaRpoDfsBmLoop([cons(i, ssuccs)], blks, coldV, heads, nblks, (vis | al_wrap((1n << (i & 63n)))), null);
    return xaAirRaRpoUnreachedBmLoop(al_wrap((i + 1n)), nblks, blks, coldV, heads, head(res), xaAppendFast(acc, tail(res)));
  } else {
    return xaAirRaRpoUnreachedBmLoop(al_wrap((i + 1n)), nblks, blks, coldV, heads, vis, acc);
  }
}

/** Computes `(rpo-order . cold-v)` with entry block 0 first and cold/unreachable blocks last, using 60-bit vis masks for `<= 60` blocks. */
export function xaAirRaRpoOrderWithCold(mfn: unknown): unknown {
  const blks = xaAirRaMfnBlks(mfn);
  const nblks = al_len(blks);
  if ((nblks === 0n)) {
    return cons(null, []);
  } else {
    const coldV = xaAirRaRpoColdVecLoop(blks, 0n, nblks, null);
    const allRpo = ((nblks <= 60n) ? (() => {
  const heads = xaAirRaRpoHeadsBmLoop([cons(0n, xaAirRaMblkSuccs(al_vec_ref(blks, 0n)))], blks, nblks, 1n, 1n, new Map());
  const s0 = xaAirRaRpoOrderSuccs(0n, blks, coldV, heads, nblks);
  const res0 = xaAirRaRpoDfsBmLoop([cons(0n, s0)], blks, coldV, heads, nblks, 1n, null);
  return xaAirRaRpoUnreachedBmLoop(1n, nblks, blks, coldV, heads, head(res0), tail(res0));
})() : (() => {
  const heads = xaAirRaRpoHeadsLoop([cons(0n, xaAirRaMblkSuccs(al_vec_ref(blks, 0n)))], blks, nblks, mapPut(new Map(), 0n, true), mapPut(new Map(), 0n, true), new Map());
  const s0 = xaAirRaRpoOrderSuccs(0n, blks, coldV, heads, nblks);
  const res0 = xaAirRaRpoDfsLoop([cons(0n, s0)], blks, coldV, heads, nblks, mapPut(new Map(), 0n, true), null);
  return xaAirRaRpoUnreachedLoop(1n, nblks, blks, coldV, heads, head(res0), tail(res0));
})());
    return cons(allRpo, coldV);
  }
}

/** Computes the linear block order for interval numbering with entry block 0 first and cold/unreachable blocks last. */
export function xaAirRaRpoOrder(mfn: unknown): unknown {
  return head(xaAirRaRpoOrderWithCold(mfn));
}

/** Extracts all vreg IDs from a MIR operand list for per-block use/def scanning. */
export function xaAirRaLivOpndsVids(opnds: unknown, acc: unknown): unknown {
  if ((opnds === null)) {
    return acc;
  } else {
    return xaAirRaLivOpndsVids(tail(opnds), cons(xaAirRaOpndVid(head(opnds)), acc));
  }
}

/** Records upward-exposed uses (vregs read before being defined earlier in the same block). */
export function xaAirRaLivScanUses(uvids: unknown, defM: unknown, useM: unknown, useAcc: unknown): unknown {
  if ((uvids === null)) {
    return cons(useM, useAcc);
  } else {
    const v = head(uvids);
    if (((!defM.has(v)) && (!useM.has(v)))) {
      return xaAirRaLivScanUses(tail(uvids), defM, mapPut(useM, v, true), cons(v, useAcc));
    } else {
      return xaAirRaLivScanUses(tail(uvids), defM, useM, useAcc);
    }
  }
}

/** Records vregs defined within a block so later uses in the block are not marked upward-exposed. */
export function xaAirRaLivScanDefs(dvids: unknown, defM: unknown, defAcc: unknown): unknown {
  if ((dvids === null)) {
    return cons(defM, defAcc);
  } else {
    const v = head(dvids);
    if ((!defM.has(v))) {
      return xaAirRaLivScanDefs(tail(dvids), mapPut(defM, v, true), cons(v, defAcc));
    } else {
      return xaAirRaLivScanDefs(tail(dvids), defM, defAcc);
    }
  }
}

/** Records upward-exposed uses directly from MIR use operands without allocating an intermediate vid list. */
export function xaAirRaLivScanUseOpnds(opnds: unknown, defM: unknown, useM: unknown, useAcc: unknown): unknown {
  if ((opnds === null)) {
    return cons(useM, useAcc);
  } else {
    const v = xaAirRaOpndVid(head(opnds));
    if (((!defM.has(v)) && (!useM.has(v)))) {
      return xaAirRaLivScanUseOpnds(tail(opnds), defM, mapPut(useM, v, true), cons(v, useAcc));
    } else {
      return xaAirRaLivScanUseOpnds(tail(opnds), defM, useM, useAcc);
    }
  }
}

/** Records block definitions directly from MIR def operands without allocating an intermediate vid list. */
export function xaAirRaLivScanDefOpnds(opnds: unknown, defM: unknown, defAcc: unknown): unknown {
  if ((opnds === null)) {
    return cons(defM, defAcc);
  } else {
    const v = xaAirRaOpndVid(head(opnds));
    if ((!defM.has(v))) {
      return xaAirRaLivScanDefOpnds(tail(opnds), mapPut(defM, v, true), cons(v, defAcc));
    } else {
      return xaAirRaLivScanDefOpnds(tail(opnds), defM, defAcc);
    }
  }
}

/** Computes a block's sorted `(use-set . def-set)` summary by scanning its MIR instructions forward. */
export function xaAirRaLivBlkUdInsts(minsts: unknown, i: unknown, n: unknown, useM: unknown, defM: unknown, useAcc: unknown, defAcc: unknown): unknown {
  if ((i >= n)) {
    return cons(xaAirRaIsetFromList(useAcc), xaAirRaIsetFromList(defAcc));
  } else {
    const mi = al_vec_ref(minsts, i);
    const r1 = xaAirRaLivScanUseOpnds(xaAirRaMinstUses(mi), defM, useM, useAcc);
    const r2 = xaAirRaLivScanDefOpnds(xaAirRaMinstDefs(mi), defM, defAcc);
    return xaAirRaLivBlkUdInsts(minsts, al_wrap((i + 1n)), n, head(r1), head(r2), tail(r1), tail(r2));
  }
}

/** Collects source vreg IDs read by outgoing SSA edge copies on a single CFG edge. */
export function xaAirRaLivEcSrcs(pairs: unknown, acc: unknown): unknown {
  if ((pairs === null)) {
    return acc;
  } else {
    return xaAirRaLivEcSrcs(tail(pairs), cons(tail(head(pairs)), acc));
  }
}

/** Builds a per-successor map of sorted edge-copy source vreg sets for a block. */
export function xaAirRaLivEcMapLoop(ecs: unknown, ecMap: unknown): unknown {
  if ((ecs === null)) {
    return ecMap;
  } else {
    const e = head(ecs);
    const sbid = nth(0n, e);
    const srcs = xaAirRaIsetFromList(xaAirRaLivEcSrcs(nth(1n, e), null));
    const prev = ecMap.get(sbid);
    const merged = ((prev === null) ? srcs : xaAirRaIsetUnion(prev, srcs));
    return xaAirRaLivEcMapLoop(tail(ecs), mapPut(ecMap, sbid, merged));
  }
}

/** Populates reverse CFG predecessor lists so liveness changes propagate backward to predecessors. */
export function xaAirRaLivAddPreds(succs: unknown, bid: unknown, nblks: unknown, predsMap: unknown): unknown {
  if ((succs === null)) {
    return predsMap;
  } else {
    const s = head(succs);
    if (((s >= 0n) && (s < nblks))) {
      const cur = predsMap.get(s);
      const upd = (al_truthy(xaAirRaInListP(bid, cur)) ? cur : cons(bid, cur));
      return xaAirRaLivAddPreds(tail(succs), bid, nblks, mapPut(predsMap, s, upd));
    } else {
      return xaAirRaLivAddPreds(tail(succs), bid, nblks, predsMap);
    }
  }
}

/** Precomputes per-block use, def, param, edge-copy, and predecessor tables before the general liveness worklist. */
export function xaAirRaLivPrecomputeLoop(blks: unknown, i: unknown, nblks: unknown, useAcc: unknown, defAcc: unknown, paramAcc: unknown, ecAcc: unknown, predsMap: unknown): unknown {
  if ((i >= nblks)) {
    return [xaAirListToVec(reverse(useAcc)), xaAirListToVec(reverse(defAcc)), xaAirListToVec(reverse(paramAcc)), xaAirListToVec(reverse(ecAcc)), predsMap];
  } else {
    const blk = al_vec_ref(blks, i);
    const minsts = xaAirRaMblkMinsts(blk);
    const ud = xaAirRaLivBlkUdInsts(minsts, 0n, al_len(minsts), new Map(), new Map(), null, null);
    const pIset = xaAirRaIsetFromList(xaAirRaMblkParams(blk));
    const ecMap = xaAirRaLivEcMapLoop(xaAirRaMblkEdgeCopies(blk), new Map());
    const pm1 = xaAirRaLivAddPreds(xaAirRaMblkSuccs(blk), i, nblks, predsMap);
    return xaAirRaLivPrecomputeLoop(blks, al_wrap((i + 1n)), nblks, cons(head(ud), useAcc), cons(tail(ud), defAcc), cons(pIset, paramAcc), cons(ecMap, ecAcc), pm1);
  }
}

/** Converts the predecessor adjacency map into a block-indexed vector for O(1) lookup during iteration. */
export function xaAirRaLivPredsVecLoop(i: unknown, nblks: unknown, predsMap: unknown, acc: unknown): unknown {
  if ((i >= nblks)) {
    return xaAirListToVec(reverse(acc));
  } else {
    const cur = predsMap.get(i);
    return xaAirRaLivPredsVecLoop(al_wrap((i + 1n)), nblks, predsMap, cons(((cur === null) ? null : reverse(cur)), acc));
  }
}

/** Enqueues predecessor blocks onto the liveness FIFO queue while deduplicating via `in-wl`. */
export function xaAirRaLivQPush(bs: unknown, q: unknown, inWl: unknown): unknown {
  if ((bs === null)) {
    return cons(q, inWl);
  } else {
    const b = head(bs);
    if ((!inWl.has(b))) {
      return xaAirRaLivQPush(tail(bs), xaAirRaQPush(b, q), mapPut(inWl, b, true));
    } else {
      return xaAirRaLivQPush(tail(bs), q, inWl);
    }
  }
}

/** Evaluates `live-out(B) = U_{S in succs(B)} ((live-in(S) \ params(S)) U ec-srcs(B->S))` on sorted integer sets. */
export function xaAirRaLivComputeOut(succs: unknown, nblks: unknown, liveIn: unknown, paramVec: unknown, ecMap: unknown, acc: unknown): unknown {
  if ((succs === null)) {
    return acc;
  } else {
    const s = head(succs);
    if (((s >= 0n) && (s < nblks))) {
      const sIn = liveIn.get(s);
      const sParams = al_vec_ref(paramVec, s);
      const ecSrcs = ecMap.get(s);
      const edgeLive = xaAirRaIsetUnion(xaAirRaIsetDiff(sIn, sParams), ecSrcs);
      return xaAirRaLivComputeOut(tail(succs), nblks, liveIn, paramVec, ecMap, xaAirRaIsetUnion(acc, edgeLive));
    } else {
      return xaAirRaLivComputeOut(tail(succs), nblks, liveIn, paramVec, ecMap, acc);
    }
  }
}

/** Backward chaotic worklist computing sorted-set `live-in`/`live-out` fixpoints with an iteration cap against DoS. */
export function xaAirRaLivWlLoop(q: unknown, inWl: unknown, blks: unknown, nblks: unknown, useVec: unknown, defVec: unknown, paramVec: unknown, ecVec: unknown, predsVec: unknown, liveIn: unknown, liveOut: unknown, iters: unknown, maxIters: unknown): unknown {
  if (al_truthy(xaAirRaQEmptyP(q))) {
    return [liveIn, liveOut, iters, null];
  } else if (((maxIters > 0n) && (iters >= maxIters))) {
    return [liveIn, liveOut, iters, true];
  } else {
    const pop = xaAirRaQPop(q);
    const bid = head(pop);
    const q1 = tail(pop);
    const inWl1 = mapDel(inWl, bid);
    const blk = al_vec_ref(blks, bid);
    const succs = xaAirRaMblkSuccs(blk);
    const ecMap = al_vec_ref(ecVec, bid);
    const newOut = xaAirRaLivComputeOut(succs, nblks, liveIn, paramVec, ecMap, null);
    const newIn = xaAirRaIsetUnion(al_vec_ref(useVec, bid), xaAirRaIsetDiff(newOut, al_vec_ref(defVec, bid)));
    const oldIn = liveIn.get(bid);
    const oldOut = liveOut.get(bid);
    const liveOut1 = (al_truthy(xaAirRaIsetEqP(oldOut, newOut)) ? liveOut : mapPut(liveOut, bid, newOut));
    if (al_truthy(xaAirRaIsetEqP(oldIn, newIn))) {
      return xaAirRaLivWlLoop(q1, inWl1, blks, nblks, useVec, defVec, paramVec, ecVec, predsVec, liveIn, liveOut1, al_wrap((iters + 1n)), maxIters);
    } else {
      const liveIn1 = mapPut(liveIn, bid, newIn);
      const pr = xaAirRaLivQPush(al_vec_ref(predsVec, bid), q1, inWl1);
      return xaAirRaLivWlLoop(head(pr), tail(pr), blks, nblks, useVec, defVec, paramVec, ecVec, predsVec, liveIn1, liveOut1, al_wrap((iters + 1n)), maxIters);
    }
  }
}

/** Materializes a block-keyed liveness map into a dense vector indexed by block ID. */
export function xaAirRaLivMapToVecLoop(i: unknown, n: unknown, m: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return xaAirListToVec(reverse(acc));
  } else {
    return xaAirRaLivMapToVecLoop(al_wrap((i + 1n)), n, m, cons(m.get(i), acc));
  }
}

/** Checks whether every vreg ID fits in `0..59`, enabling the fast 60-bit fixnum bitmask liveness path. */
export function xaAirRaLivVregsBmOkP(vregs: unknown, i: unknown, n: unknown): unknown {
  if ((i >= n)) {
    return true;
  } else {
    const vid = xaAirRaVregId(al_vec_ref(vregs, i));
    if ((numberp(vid) && (vid >= 0n) && (vid < 60n))) {
      return xaAirRaLivVregsBmOkP(vregs, al_wrap((i + 1n)), n);
    } else {
      return null;
    }
  }
}

/** Accumulates upward-exposed uses into a 60-bit bitmask, returning `-1` on out-of-range vreg IDs. */
export function xaAirRaLivBmScanUses(opnds: unknown, defBm: unknown, useBm: unknown): unknown {
  if ((opnds === null)) {
    return useBm;
  } else if ((useBm < 0n)) {
    return -1n;
  } else {
    const v = xaAirRaOpndVid(head(opnds));
    if (((!numberp(v)) || (v < 0n) || (v >= 60n))) {
      return -1n;
    } else {
      const bit = al_wrap((1n << (v & 63n)));
      if (((defBm & bit) === 0n)) {
        return xaAirRaLivBmScanUses(tail(opnds), defBm, (useBm | bit));
      } else {
        return xaAirRaLivBmScanUses(tail(opnds), defBm, useBm);
      }
    }
  }
}

/** Accumulates block definitions into a 60-bit bitmask, returning `-1` on out-of-range vreg IDs. */
export function xaAirRaLivBmScanDefs(opnds: unknown, defBm: unknown): unknown {
  if ((opnds === null)) {
    return defBm;
  } else {
    const v = xaAirRaOpndVid(head(opnds));
    if (((!numberp(v)) || (v < 0n) || (v >= 60n))) {
      return -1n;
    } else {
      return xaAirRaLivBmScanDefs(tail(opnds), (defBm | al_wrap((1n << (v & 63n)))));
    }
  }
}

/** Computes a block's bitmask `(use-bm . def-bm)` pair, bailing out with `nil` if any vreg exceeds 59. */
export function xaAirRaLivBmBlkUdInsts(minsts: unknown, i: unknown, n: unknown, useBm: unknown, defBm: unknown): unknown {
  if ((i >= n)) {
    return cons(useBm, defBm);
  } else {
    const mi = al_vec_ref(minsts, i);
    const ubm = xaAirRaLivBmScanUses(xaAirRaMinstUses(mi), defBm, useBm);
    if ((ubm < 0n)) {
      return null;
    } else {
      const dbm = xaAirRaLivBmScanDefs(xaAirRaMinstDefs(mi), defBm);
      if ((dbm < 0n)) {
        return null;
      } else {
        return xaAirRaLivBmBlkUdInsts(minsts, al_wrap((i + 1n)), n, ubm, dbm);
      }
    }
  }
}

/** Encodes outgoing edge-copy source vregs into a 60-bit bitmask for the fast liveness path. */
export function xaAirRaLivBmEcSrcs(pairs: unknown, acc: unknown): unknown {
  if ((pairs === null)) {
    return acc;
  } else {
    const v = tail(head(pairs));
    if (((!numberp(v)) || (v < 0n) || (v >= 60n))) {
      return -1n;
    } else {
      return xaAirRaLivBmEcSrcs(tail(pairs), (acc | al_wrap((1n << (v & 63n)))));
    }
  }
}

/** Builds a per-successor map of edge-copy source bitmasks, returning `nil` if fallback to general sets is needed. */
export function xaAirRaLivBmEcMapLoop(ecs: unknown, ecMap: unknown): unknown {
  if ((ecs === null)) {
    return ecMap;
  } else {
    const e = head(ecs);
    const sbid = nth(0n, e);
    const srcs = xaAirRaLivBmEcSrcs(nth(1n, e), 0n);
    if ((srcs < 0n)) {
      return null;
    } else {
      const prev = ecMap.get(sbid);
      const merged = ((prev === null) ? srcs : (prev | srcs));
      return xaAirRaLivBmEcMapLoop(tail(ecs), mapPut(ecMap, sbid, merged));
    }
  }
}

/** Precomputes bitmask use/def/param/edge-copy tables and predecessor lists for small-vreg functions. */
export function xaAirRaLivBmPrecomputeLoop(blks: unknown, i: unknown, nblks: unknown, useAcc: unknown, defAcc: unknown, paramAcc: unknown, ecAcc: unknown, predsMap: unknown): unknown {
  if ((i >= nblks)) {
    return [xaAirListToVec(reverse(useAcc)), xaAirListToVec(reverse(defAcc)), xaAirListToVec(reverse(paramAcc)), xaAirListToVec(reverse(ecAcc)), predsMap];
  } else {
    const blk = al_vec_ref(blks, i);
    const minsts = xaAirRaMblkMinsts(blk);
    const ud = xaAirRaLivBmBlkUdInsts(minsts, 0n, al_len(minsts), 0n, 0n);
    if ((ud === null)) {
      return null;
    } else {
      const pBm = xaAirRaBmFromListLoop(xaAirRaMblkParams(blk), 0n);
      if ((pBm < 0n)) {
        return null;
      } else {
        const ecMap = xaAirRaLivBmEcMapLoop(xaAirRaMblkEdgeCopies(blk), new Map());
        if ((ecMap === null)) {
          return null;
        } else {
          const pm1 = xaAirRaLivAddPreds(xaAirRaMblkSuccs(blk), i, nblks, predsMap);
          return xaAirRaLivBmPrecomputeLoop(blks, al_wrap((i + 1n)), nblks, cons(head(ud), useAcc), cons(tail(ud), defAcc), cons(pBm, paramAcc), cons(ecMap, ecAcc), pm1);
        }
      }
    }
  }
}

/** Evaluates `live-out(B)` via O(1) bitwise `andnot`/`or` operations over successor bitmasks. */
export function xaAirRaLivBmComputeOut(succs: unknown, nblks: unknown, liveIn: unknown, paramVec: unknown, ecMap: unknown, acc: unknown): unknown {
  if ((succs === null)) {
    return acc;
  } else {
    const s = head(succs);
    if (((s >= 0n) && (s < nblks))) {
      const sIn0 = liveIn.get(s);
      const sIn = ((sIn0 === null) ? 0n : sIn0);
      const sParams = al_vec_ref(paramVec, s);
      const ec0 = ecMap.get(s);
      const ecSrcs = ((ec0 === null) ? 0n : ec0);
      const edgeLive = (xaAirRaBmAndnot(sIn, sParams) | ecSrcs);
      return xaAirRaLivBmComputeOut(tail(succs), nblks, liveIn, paramVec, ecMap, (acc | edgeLive));
    } else {
      return xaAirRaLivBmComputeOut(tail(succs), nblks, liveIn, paramVec, ecMap, acc);
    }
  }
}

/** Enqueues predecessor blocks onto the bitmask liveness queue using either a 60-bit or map worklist membership set. */
export function xaAirRaLivBmQPush(bs: unknown, q: unknown, inWl: unknown, bmWlP: unknown): unknown {
  if ((bs === null)) {
    return cons(q, inWl);
  } else {
    const b = head(bs);
    if (al_truthy(bmWlP)) {
      const bit = al_wrap((1n << (b & 63n)));
      if (((inWl & bit) === 0n)) {
        return xaAirRaLivBmQPush(tail(bs), xaAirRaQPush(b, q), (inWl | bit), true);
      } else {
        return xaAirRaLivBmQPush(tail(bs), q, inWl, true);
      }
    } else if ((!inWl.has(b))) {
      return xaAirRaLivBmQPush(tail(bs), xaAirRaQPush(b, q), mapPut(inWl, b, true), null);
    } else {
      return xaAirRaLivBmQPush(tail(bs), q, inWl, null);
    }
  }
}

/** Backward FIFO worklist solving liveness fixpoints using 60-bit integer bitmasks and bounded iterations. */
export function xaAirRaLivBmWlLoop(q: unknown, inWl: unknown, bmWlP: unknown, blks: unknown, nblks: unknown, useVec: unknown, defVec: unknown, paramVec: unknown, ecVec: unknown, predsVec: unknown, liveIn: unknown, liveOut: unknown, iters: unknown, maxIters: unknown): unknown {
  if (al_truthy(xaAirRaQEmptyP(q))) {
    return [liveIn, liveOut, iters, null];
  } else if (((maxIters > 0n) && (iters >= maxIters))) {
    return [liveIn, liveOut, iters, true];
  } else {
    const pop = xaAirRaQPop(q);
    const bid = head(pop);
    const q1 = tail(pop);
    const inWl1 = (al_truthy(bmWlP) ? xaAirRaBmAndnot(inWl, al_wrap((1n << (bid & 63n)))) : mapDel(inWl, bid));
    const blk = al_vec_ref(blks, bid);
    const succs = xaAirRaMblkSuccs(blk);
    const ecMap = al_vec_ref(ecVec, bid);
    const newOut = xaAirRaLivBmComputeOut(succs, nblks, liveIn, paramVec, ecMap, 0n);
    const newIn = (al_vec_ref(useVec, bid) | xaAirRaBmAndnot(newOut, al_vec_ref(defVec, bid)));
    const oldIn0 = liveIn.get(bid);
    const oldIn = ((oldIn0 === null) ? 0n : oldIn0);
    const oldOut0 = liveOut.get(bid);
    const oldOut = ((oldOut0 === null) ? 0n : oldOut0);
    const liveOut1 = ((oldOut === newOut) ? liveOut : mapPut(liveOut, bid, newOut));
    if ((oldIn === newIn)) {
      return xaAirRaLivBmWlLoop(q1, inWl1, bmWlP, blks, nblks, useVec, defVec, paramVec, ecVec, predsVec, liveIn, liveOut1, al_wrap((iters + 1n)), maxIters);
    } else {
      const liveIn1 = mapPut(liveIn, bid, newIn);
      const pr = xaAirRaLivBmQPush(al_vec_ref(predsVec, bid), q1, inWl1, bmWlP);
      return xaAirRaLivBmWlLoop(head(pr), tail(pr), bmWlP, blks, nblks, useVec, defVec, paramVec, ecVec, predsVec, liveIn1, liveOut1, al_wrap((iters + 1n)), maxIters);
    }
  }
}

/** Decodes each block's converged bitmask back into a canonical sorted integer-set list vector. */
export function xaAirRaLivBmMapToVecLoop(i: unknown, n: unknown, m: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return xaAirListToVec(reverse(acc));
  } else {
    return xaAirRaLivBmMapToVecLoop(al_wrap((i + 1n)), n, m, cons(xaAirRaBmToList(m.get(i)), acc));
  }
}

/** General unbounded-vreg backward liveness solver using sorted integer sets and a bounded FIFO worklist. */
export function xaAirRaLivenessGeneral(mfn: unknown, order: unknown, maxIters: unknown): unknown {
  const blks = xaAirRaMfnBlks(mfn);
  const nblks = al_len(blks);
  const pre = xaAirRaLivPrecomputeLoop(blks, 0n, nblks, null, null, null, null, new Map());
  const useVec = nth(0n, pre);
  const defVec = nth(1n, pre);
  const paramVec = nth(2n, pre);
  const ecVec = nth(3n, pre);
  const predsVec = xaAirRaLivPredsVecLoop(0n, nblks, nth(4n, pre), null);
  const initFront = reverse(order);
  const initQ = cons(initFront, null);
  const initInWl = xaAirRaWlSetLoop(initFront, new Map());
  const effMax = ((numberp(maxIters) && (maxIters > 0n)) ? maxIters : al_wrap((nblks * 32n)));
  const res = xaAirRaLivWlLoop(initQ, initInWl, blks, nblks, useVec, defVec, paramVec, ecVec, predsVec, new Map(), new Map(), 0n, effMax);
  return [xaAirRaLivMapToVecLoop(0n, nblks, nth(0n, res), null), xaAirRaLivMapToVecLoop(0n, nblks, nth(1n, res), null), nth(2n, res), nth(3n, res)];
}

/**
 * Sparse 32-bit chunk-set liveness solver for functions with `> 60` non-negative vregs.
 * Accumulates upward-exposed uses into a sparse 32-bit chunk-set, returning `'bad` on negative/non-int vreg IDs.
 */
export function xaAirRaLivCsScanUses(opnds: unknown, defCs: unknown, useCs: unknown): unknown {
  if ((opnds === null)) {
    return useCs;
  } else if (al_eq(useCs, sym("bad"))) {
    return sym("bad");
  } else {
    const v = xaAirRaOpndVid(head(opnds));
    if (((!numberp(v)) || (v < 0n))) {
      return sym("bad");
    } else {
      const widx = (v >> 5n);
      const bit = al_wrap((1n << ((v & 31n) & 63n)));
      if (al_truthy(xaAirRaCsetHasP(defCs, widx, bit))) {
        return xaAirRaLivCsScanUses(tail(opnds), defCs, useCs);
      } else {
        return xaAirRaLivCsScanUses(tail(opnds), defCs, (al_truthy(xaAirRaCsetHasP(useCs, widx, bit)) ? useCs : xaAirRaCsetAddLoop(useCs, widx, bit, null)));
      }
    }
  }
}

/** Accumulates block definitions into a sparse 32-bit chunk-set, returning `'bad` on negative/non-int vreg IDs. */
export function xaAirRaLivCsScanDefs(opnds: unknown, defCs: unknown): unknown {
  if ((opnds === null)) {
    return defCs;
  } else {
    const v = xaAirRaOpndVid(head(opnds));
    if (((!numberp(v)) || (v < 0n))) {
      return sym("bad");
    } else {
      return xaAirRaLivCsScanDefs(tail(opnds), xaAirRaCsetAdd(defCs, v));
    }
  }
}

/** Computes a block's chunk-set `(use-cs . def-cs)` summary, returning `nil` if any vreg ID is invalid. */
export function xaAirRaLivCsBlkUdInsts(minsts: unknown, i: unknown, n: unknown, useCs: unknown, defCs: unknown): unknown {
  if ((i >= n)) {
    return cons(useCs, defCs);
  } else {
    const mi = al_vec_ref(minsts, i);
    const ucs = xaAirRaLivCsScanUses(xaAirRaMinstUses(mi), defCs, useCs);
    if (al_eq(ucs, sym("bad"))) {
      return null;
    } else {
      const dcs = xaAirRaLivCsScanDefs(xaAirRaMinstDefs(mi), defCs);
      if (al_eq(dcs, sym("bad"))) {
        return null;
      } else {
        return xaAirRaLivCsBlkUdInsts(minsts, al_wrap((i + 1n)), n, ucs, dcs);
      }
    }
  }
}

/** Encodes a list of non-negative integer IDs into a sparse 32-bit chunk-set, returning `'bad` on invalid entries. */
export function xaAirRaCsetFromListLoop(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return acc;
  } else {
    const x = head(xs);
    if (((!numberp(x)) || (x < 0n))) {
      return sym("bad");
    } else {
      return xaAirRaCsetFromListLoop(tail(xs), xaAirRaCsetAdd(acc, x));
    }
  }
}

/** Encodes outgoing edge-copy source vregs into a sparse 32-bit chunk-set, returning `'bad` on invalid IDs. */
export function xaAirRaLivCsEcSrcs(pairs: unknown, acc: unknown): unknown {
  if ((pairs === null)) {
    return acc;
  } else {
    const v = tail(head(pairs));
    if (((!numberp(v)) || (v < 0n))) {
      return sym("bad");
    } else {
      return xaAirRaLivCsEcSrcs(tail(pairs), xaAirRaCsetAdd(acc, v));
    }
  }
}

/** Builds a per-successor map of edge-copy source chunk-sets, returning `nil` on invalid IDs. */
export function xaAirRaLivCsEcMapLoop(ecs: unknown, ecMap: unknown): unknown {
  if ((ecs === null)) {
    return ecMap;
  } else {
    const e = head(ecs);
    const sbid = nth(0n, e);
    const srcs = xaAirRaLivCsEcSrcs(nth(1n, e), null);
    if (al_eq(srcs, sym("bad"))) {
      return null;
    } else {
      const prev = ecMap.get(sbid);
      const merged = ((prev === null) ? srcs : xaAirRaCsetUnion(prev, srcs));
      return xaAirRaLivCsEcMapLoop(tail(ecs), mapPut(ecMap, sbid, merged));
    }
  }
}

/** Precomputes sparse 32-bit chunk-set use/def/param/edge-copy tables and predecessor lists for multi-word liveness. */
export function xaAirRaLivCsPrecomputeLoop(blks: unknown, i: unknown, nblks: unknown, useAcc: unknown, defAcc: unknown, paramAcc: unknown, ecAcc: unknown, predsMap: unknown): unknown {
  if ((i >= nblks)) {
    return [xaAirListToVec(reverse(useAcc)), xaAirListToVec(reverse(defAcc)), xaAirListToVec(reverse(paramAcc)), xaAirListToVec(reverse(ecAcc)), predsMap];
  } else {
    const blk = al_vec_ref(blks, i);
    const minsts = xaAirRaMblkMinsts(blk);
    const ud = xaAirRaLivCsBlkUdInsts(minsts, 0n, al_len(minsts), null, null);
    if ((ud === null)) {
      return null;
    } else {
      const pCs = xaAirRaCsetFromListLoop(xaAirRaMblkParams(blk), null);
      if (al_eq(pCs, sym("bad"))) {
        return null;
      } else {
        const ecMap = xaAirRaLivCsEcMapLoop(xaAirRaMblkEdgeCopies(blk), new Map());
        if ((ecMap === null)) {
          return null;
        } else {
          const pm1 = xaAirRaLivAddPreds(xaAirRaMblkSuccs(blk), i, nblks, predsMap);
          return xaAirRaLivCsPrecomputeLoop(blks, al_wrap((i + 1n)), nblks, cons(head(ud), useAcc), cons(tail(ud), defAcc), cons(pCs, paramAcc), cons(ecMap, ecAcc), pm1);
        }
      }
    }
  }
}

/** Evaluates `live-out(B)` via sparse 32-bit chunk-set `diff`/`union` over successor sets. */
export function xaAirRaLivCsComputeOut(succs: unknown, nblks: unknown, liveIn: unknown, paramVec: unknown, ecMap: unknown, acc: unknown): unknown {
  if ((succs === null)) {
    return acc;
  } else {
    const s = head(succs);
    if (((s >= 0n) && (s < nblks))) {
      const sIn = liveIn.get(s);
      const sParams = al_vec_ref(paramVec, s);
      const ecSrcs = ecMap.get(s);
      const edgeLive = xaAirRaCsetUnion(xaAirRaCsetDiff(sIn, sParams), ecSrcs);
      return xaAirRaLivCsComputeOut(tail(succs), nblks, liveIn, paramVec, ecMap, xaAirRaCsetUnion(acc, edgeLive));
    } else {
      return xaAirRaLivCsComputeOut(tail(succs), nblks, liveIn, paramVec, ecMap, acc);
    }
  }
}

/** Backward FIFO worklist solving liveness fixpoints with sparse 32-bit chunk-sets and bounded iterations. */
export function xaAirRaLivCsWlLoop(q: unknown, inWl: unknown, bmWlP: unknown, blks: unknown, nblks: unknown, useVec: unknown, defVec: unknown, paramVec: unknown, ecVec: unknown, predsVec: unknown, liveIn: unknown, liveOut: unknown, iters: unknown, maxIters: unknown): unknown {
  if (al_truthy(xaAirRaQEmptyP(q))) {
    return [liveIn, liveOut, iters, null];
  } else if (((maxIters > 0n) && (iters >= maxIters))) {
    return [liveIn, liveOut, iters, true];
  } else {
    const pop = xaAirRaQPop(q);
    const bid = head(pop);
    const q1 = tail(pop);
    const inWl1 = (al_truthy(bmWlP) ? xaAirRaBmAndnot(inWl, al_wrap((1n << (bid & 63n)))) : mapDel(inWl, bid));
    const blk = al_vec_ref(blks, bid);
    const succs = xaAirRaMblkSuccs(blk);
    const ecMap = al_vec_ref(ecVec, bid);
    const newOut = xaAirRaLivCsComputeOut(succs, nblks, liveIn, paramVec, ecMap, null);
    const newIn = xaAirRaCsetUnion(al_vec_ref(useVec, bid), xaAirRaCsetDiff(newOut, al_vec_ref(defVec, bid)));
    const oldIn = liveIn.get(bid);
    const oldOut = liveOut.get(bid);
    const liveOut1 = (al_truthy(xaAirRaCsetEqP(oldOut, newOut)) ? liveOut : mapPut(liveOut, bid, newOut));
    if (al_truthy(xaAirRaCsetEqP(oldIn, newIn))) {
      return xaAirRaLivCsWlLoop(q1, inWl1, bmWlP, blks, nblks, useVec, defVec, paramVec, ecVec, predsVec, liveIn, liveOut1, al_wrap((iters + 1n)), maxIters);
    } else {
      const liveIn1 = mapPut(liveIn, bid, newIn);
      const pr = xaAirRaLivBmQPush(al_vec_ref(predsVec, bid), q1, inWl1, bmWlP);
      return xaAirRaLivCsWlLoop(head(pr), tail(pr), bmWlP, blks, nblks, useVec, defVec, paramVec, ecVec, predsVec, liveIn1, liveOut1, al_wrap((iters + 1n)), maxIters);
    }
  }
}

/** Decodes each block's converged sparse 32-bit chunk-set back into a canonical sorted integer-set list vector. */
export function xaAirRaLivCsMapToVecLoop(i: unknown, n: unknown, m: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return xaAirListToVec(reverse(acc));
  } else {
    return xaAirRaLivCsMapToVecLoop(al_wrap((i + 1n)), n, m, cons(xaAirRaCsetToList(m.get(i)), acc));
  }
}

/** Sparse 32-bit chunk-set backward liveness solver falling back to `xa-air-ra-liveness-general` on invalid vreg IDs. */
export function xaAirRaLivenessChunked(mfn: unknown, order: unknown, maxIters: unknown): unknown {
  const blks = xaAirRaMfnBlks(mfn);
  const nblks = al_len(blks);
  const csPre = xaAirRaLivCsPrecomputeLoop(blks, 0n, nblks, null, null, null, null, new Map());
  if ((csPre === null)) {
    return xaAirRaLivenessGeneral(mfn, order, maxIters);
  } else {
    const useVec = nth(0n, csPre);
    const defVec = nth(1n, csPre);
    const paramVec = nth(2n, csPre);
    const ecVec = nth(3n, csPre);
    const predsVec = xaAirRaLivPredsVecLoop(0n, nblks, nth(4n, csPre), null);
    const initFront = reverse(order);
    const initQ = cons(initFront, null);
    const bmWlP = al_bool((nblks <= 60n));
    const initInWl = (al_truthy(bmWlP) ? (() => {
  const b0 = xaAirRaBmFromListLoop(initFront, 0n);
  if ((b0 < 0n)) {
    return xaAirRaWlSetLoop(initFront, new Map());
  } else {
    return b0;
  }
})() : xaAirRaWlSetLoop(initFront, new Map()));
    const effBmWlP = (al_truthy(bmWlP) ? numberp(initInWl) : null);
    const effMax = ((numberp(maxIters) && (maxIters > 0n)) ? maxIters : al_wrap((nblks * 32n)));
    const res = xaAirRaLivCsWlLoop(initQ, initInWl, effBmWlP, blks, nblks, useVec, defVec, paramVec, ecVec, predsVec, new Map(), new Map(), 0n, effMax);
    return [xaAirRaLivCsMapToVecLoop(0n, nblks, nth(0n, res), null), xaAirRaLivCsMapToVecLoop(0n, nblks, nth(1n, res), null), nth(2n, res), nth(3n, res)];
  }
}

/** Top-level liveness entry point dispatching to the 60-bit single-word solver (`<= 60` vregs), else the sparse 32-bit chunk-set solver. */
export function xaAirRaLiveness(mfn: unknown, order: unknown, maxIters: unknown): unknown {
  const blks = xaAirRaMfnBlks(mfn);
  const nblks = al_len(blks);
  const vregs = xaAirRaMfnVregs(mfn);
  const nv = al_len(vregs);
  if ((nblks === 0n)) {
    return [[], [], 0n, null];
  } else {
    const bmPre = (((nv <= 60n) && al_truthy(xaAirRaLivVregsBmOkP(vregs, 0n, nv))) ? xaAirRaLivBmPrecomputeLoop(blks, 0n, nblks, null, null, null, null, new Map()) : null);
    if ((bmPre === null)) {
      return xaAirRaLivenessChunked(mfn, order, maxIters);
    } else {
      const useVec = nth(0n, bmPre);
      const defVec = nth(1n, bmPre);
      const paramVec = nth(2n, bmPre);
      const ecVec = nth(3n, bmPre);
      const predsVec = xaAirRaLivPredsVecLoop(0n, nblks, nth(4n, bmPre), null);
      const initFront = reverse(order);
      const initQ = cons(initFront, null);
      const bmWlP = al_bool((nblks <= 60n));
      const initInWl = (al_truthy(bmWlP) ? (() => {
  const b0 = xaAirRaBmFromListLoop(initFront, 0n);
  if ((b0 < 0n)) {
    return xaAirRaWlSetLoop(initFront, new Map());
  } else {
    return b0;
  }
})() : xaAirRaWlSetLoop(initFront, new Map()));
      const effBmWlP = (al_truthy(bmWlP) ? numberp(initInWl) : null);
      const effMax = ((numberp(maxIters) && (maxIters > 0n)) ? maxIters : al_wrap((nblks * 32n)));
      const res = xaAirRaLivBmWlLoop(initQ, initInWl, effBmWlP, blks, nblks, useVec, defVec, paramVec, ecVec, predsVec, new Map(), new Map(), 0n, effMax);
      return [xaAirRaLivBmMapToVecLoop(0n, nblks, nth(0n, res), null), xaAirRaLivBmMapToVecLoop(0n, nblks, nth(1n, res), null), nth(2n, res), nth(3n, res)];
    }
  }
}

/** Accessor for the virtual register ID of a live interval. */
export function xaAirRaIvVid(iv: unknown): unknown {
  return al_vec_ref(iv, 0n);
}

/** Accessor for the normalized representation string of a live interval. */
export function xaAirRaIvRep(iv: unknown): unknown {
  return al_vec_ref(iv, 1n);
}

/** Accessor for the first linear program position where the interval is live (`-1` if unreferenced). */
export function xaAirRaIvStart(iv: unknown): unknown {
  return al_vec_ref(iv, 2n);
}

/** Accessor for the last linear program position where the interval is live. */
export function xaAirRaIvEnd(iv: unknown): unknown {
  return al_vec_ref(iv, 3n);
}

/** Accessor for whether the interval strictly spans at least one GC safepoint position. */
export function xaAirRaIvCrossesSp(iv: unknown): unknown {
  return al_vec_ref(iv, 4n);
}

/** Accessor for whether the interval strictly spans at least one call position. */
export function xaAirRaIvCrossesCall(iv: unknown): unknown {
  return al_vec_ref(iv, 5n);
}

/** Accessor for the interval's first fixed physical-register preference hint, or `nil`. */
export function xaAirRaIvFixed(iv: unknown): unknown {
  return al_vec_ref(iv, 6n);
}

/** Accessor for the source vreg ID that this interval prefers to coalesce with for two-address ops. */
export function xaAirRaIvTied(iv: unknown): unknown {
  return al_vec_ref(iv, 7n);
}

/** Accessor for the positive arena region ID where this vreg was defined, used for arena-exit scrubbing. */
export function xaAirRaIvArenaBorn(iv: unknown): unknown {
  return al_vec_ref(iv, 8n);
}

/** Accessor for whether this vreg must reside in a stack slot (e.g. catch-handler live-in). */
export function xaAirRaIvMustSpill(iv: unknown): unknown {
  return al_vec_ref(iv, 9n);
}

/**
 * Accessor for the hole-aware crossed positions (calls, safepoints and clobbering instructions the vreg stays live
 * across, ascending), or the symbol `span` when only the linear span is known (fast allocator, older records).
 */
export function xaAirRaIvXp(iv: unknown): unknown {
  if ((al_len(iv) > 11n)) {
    return al_vec_ref(iv, 11n);
  } else {
    return sym("span");
  }
}

/** Accessor for the vregs edge-copied into this interval's block parameter (its copy sources), or nil. */
export function xaAirRaIvEin(iv: unknown): unknown {
  if ((al_len(iv) > 12n)) {
    return al_vec_ref(iv, 12n);
  } else {
    return null;
  }
}

/** Accessor for the block parameters this interval's vreg is edge-copied into, or nil. */
export function xaAirRaIvEout(iv: unknown): unknown {
  if ((al_len(iv) > 13n)) {
    return al_vec_ref(iv, 13n);
  } else {
    return null;
  }
}

/** Accessor for the list of all built live intervals inside an `ra-ivinfo` bundle. */
export function xaAirRaIvinfoIvs(info: unknown): unknown {
  return al_vec_ref(info, 1n);
}

/** Accessor for the list of `(start . end)` hardware condition-flag live ranges. */
export function xaAirRaIvinfoFlagRanges(info: unknown): unknown {
  return al_vec_ref(info, 2n);
}

/** Accessor for the ordered list of linear safepoint instruction positions. */
export function xaAirRaIvinfoSafepoints(info: unknown): unknown {
  return al_vec_ref(info, 3n);
}

/** Accessor for the ordered list of linear non-tail call instruction positions. */
export function xaAirRaIvinfoCalls(info: unknown): unknown {
  return al_vec_ref(info, 4n);
}

/** Accessor for explicit `(pos . reg-list)` clobber records collected during interval numbering. */
export function xaAirRaIvinfoClobbers(info: unknown): unknown {
  return al_vec_ref(info, 5n);
}

/** Accessor for `(ae-pos res-vids closing-rid)` descriptors driving arena-exit root scrubbing. */
export function xaAirRaIvinfoArenaExits(info: unknown): unknown {
  return al_vec_ref(info, 6n);
}

/** Accessor for the map from block ID to `(blk-start . blk-end)` linear position bounds. */
export function xaAirRaIvinfoBlkSpans(info: unknown): unknown {
  return al_vec_ref(info, 7n);
}

/** Accessor for the set map of vregs forced to spill due to catch-handler live-in requirements. */
export function xaAirRaIvinfoMustSpillM(info: unknown): unknown {
  return al_vec_ref(info, 8n);
}

/** Accessor for linear positions where a MIR op illegally clobbers live hardware flags. */
export function xaAirRaIvinfoFlagClobs(info: unknown): unknown {
  return al_vec_ref(info, 9n);
}

/** Accessor for the ascending cold-safepoint positions (nil for bundles built before the full interval walk). */
export function xaAirRaIvinfoCsps(info: unknown): unknown {
  if ((al_len(info) > 10n)) {
    return al_vec_ref(info, 10n);
  } else {
    return null;
  }
}

/**
 * Assign unique deterministic integer region IDs (1, 2, ...) to each arena-enter site (bid . idx)
 * Packs a `(bid, inst-idx)` arena-enter coordinate into a unique integer map key.
 */
export function xaAirRaArenaIdKey(bid: unknown, idx: unknown): unknown {
  return al_wrap((al_wrap((bid * 65536n)) + idx));
}

/** Scans one block's instructions and assigns sequential positive region IDs to each `h.arena.enter` site. */
export function xaAirRaAssignArenaIdsInsts(minsts: unknown, i: unknown, n: unknown, bid: unknown, nextRid: unknown, idMap: unknown): unknown {
  if ((i >= n)) {
    return cons(nextRid, idMap);
  } else {
    const fl = xaAirRaMinstFlags(al_vec_ref(minsts, i));
    if ((!((fl & 16n) === 0n))) {
      return xaAirRaAssignArenaIdsInsts(minsts, al_wrap((i + 1n)), n, bid, al_wrap((nextRid + 1n)), mapPut(idMap, xaAirRaArenaIdKey(bid, i), nextRid));
    } else {
      return xaAirRaAssignArenaIdsInsts(minsts, al_wrap((i + 1n)), n, bid, nextRid, idMap);
    }
  }
}

/** Assigns deterministic integer arena region IDs across all blocks of a MIR function. */
export function xaAirRaAssignArenaIdsBlks(blks: unknown, i: unknown, n: unknown, nextRid: unknown, idMap: unknown): unknown {
  if ((i >= n)) {
    return idMap;
  } else {
    const blk = al_vec_ref(blks, i);
    const minsts = xaAirRaMblkMinsts(blk);
    const r = xaAirRaAssignArenaIdsInsts(minsts, 0n, al_len(minsts), i, nextRid, idMap);
    return xaAirRaAssignArenaIdsBlks(blks, al_wrap((i + 1n)), n, head(r), tail(r));
  }
}

/**
 * Forward CFG propagation of explicit arena region stack (list of enclosing rid ints, innermost at car)
 * Steps the enclosing arena region stack through a block's `h.arena.enter` pushes and `h.arena.exit` pops.
 */
export function xaAirRaArenaBlkDeltaStk(minsts: unknown, i: unknown, n: unknown, bid: unknown, idMap: unknown, stk: unknown): unknown {
  if ((i >= n)) {
    return stk;
  } else {
    const fl = xaAirRaMinstFlags(al_vec_ref(minsts, i));
    if ((!((fl & 16n) === 0n))) {
      const rid0 = idMap.get(xaAirRaArenaIdKey(bid, i));
      const rid = ((rid0 === null) ? 1n : rid0);
      return xaAirRaArenaBlkDeltaStk(minsts, al_wrap((i + 1n)), n, bid, idMap, cons(rid, stk));
    } else if ((!((fl & 32n) === 0n))) {
      return xaAirRaArenaBlkDeltaStk(minsts, al_wrap((i + 1n)), n, bid, idMap, (pairp(stk) ? tail(stk) : null));
    } else {
      return xaAirRaArenaBlkDeltaStk(minsts, al_wrap((i + 1n)), n, bid, idMap, stk);
    }
  }
}

/** Propagates a block's exit arena stack to unvisited CFG successors on the BFS queue. */
export function xaAirRaArenaPropSuccs(succs: unknown, outStk: unknown, nblks: unknown, arenaIn: unknown, q: unknown, vis: unknown): unknown {
  if ((succs === null)) {
    return [arenaIn, q, vis];
  } else {
    const s = head(succs);
    if (((s >= 0n) && (s < nblks) && (!vis.has(s)))) {
      return xaAirRaArenaPropSuccs(tail(succs), outStk, nblks, mapPut(arenaIn, s, outStk), xaAirRaQPush(s, q), mapPut(vis, s, true));
    } else {
      return xaAirRaArenaPropSuccs(tail(succs), outStk, nblks, arenaIn, q, vis);
    }
  }
}

/** Forward CFG BFS computing each reachable block's entry arena region stack. */
export function xaAirRaArenaWlLoop(q: unknown, vis: unknown, blks: unknown, nblks: unknown, idMap: unknown, arenaIn: unknown): unknown {
  if (al_truthy(xaAirRaQEmptyP(q))) {
    return arenaIn;
  } else {
    const pop = xaAirRaQPop(q);
    const bid = head(pop);
    const q1 = tail(pop);
    const blk = al_vec_ref(blks, bid);
    const inStk = arenaIn.get(bid);
    const minsts = xaAirRaMblkMinsts(blk);
    const outStk = xaAirRaArenaBlkDeltaStk(minsts, 0n, al_len(minsts), bid, idMap, inStk);
    const res = xaAirRaArenaPropSuccs(xaAirRaMblkSuccs(blk), outStk, nblks, arenaIn, q1, vis);
    return xaAirRaArenaWlLoop(nth(1n, res), nth(2n, res), blks, nblks, idMap, nth(0n, res));
  }
}

/** Builds the `(id-map . arena-in)` arena region context needed to tag arena-born vregs and exit sites. */
export function xaAirRaComputeArenaCfg(blks: unknown, order: unknown): unknown {
  const nblks = al_len(blks);
  if ((nblks === 0n)) {
    return cons(new Map(), new Map());
  } else {
    const idMap = xaAirRaAssignArenaIdsBlks(blks, 0n, nblks, 1n, new Map());
    if ((al_len(idMap) === 0n)) {
      return cons(idMap, new Map());
    } else {
      const initQ = xaAirRaQPush(0n, cons(null, null));
      const initVis = mapPut(new Map(), 0n, true);
      const arenaIn = xaAirRaArenaWlLoop(initQ, initVis, blks, nblks, idMap, mapPut(new Map(), 0n, null));
      return cons(idMap, arenaIn);
    }
  }
}

/** Marks non-parameter vregs live-in to any catch handler block as must-spill so unwinding restores them safely. */
export function xaAirRaComputeMustSpillLoop(blks: unknown, ord: unknown, liveIn: unknown, m: unknown): unknown {
  if ((ord === null)) {
    return m;
  } else {
    const bid = head(ord);
    const blk = al_vec_ref(blks, bid);
    if (al_truthy(xaAirRaMblkHandlerP(blk))) {
      const lin = al_vec_ref(liveIn, bid);
      const ps = xaAirRaIsetFromList(xaAirRaMblkParams(blk));
      const nonp = xaAirRaIsetDiff(lin, ps);
      return xaAirRaComputeMustSpillLoop(blks, tail(ord), liveIn, xaAirRaWlSetLoop(nonp, m));
    } else {
      return xaAirRaComputeMustSpillLoop(blks, tail(ord), liveIn, m);
    }
  }
}

/** Widens a vreg's `[start, end]` linear span to include `pos`, initializing it if first seen. */
export function xaAirRaIvExtendSpan(vid: bigint, pos: bigint, spans: XaAirRaSpanMap): XaAirRaSpanMap {
  const sp = spans.get(vid);
  if ((sp === null)) {
    return mapPut(spans, vid, cons(pos, pos));
  } else {
    const s0 = head(sp);
    const e0 = tail(sp);
    if (((pos >= s0) && (pos <= e0))) {
      return spans;
    } else {
      return mapPut(spans, vid, cons(xaAirRaMin2(s0, pos), xaAirRaMax2(e0, pos)));
    }
  }
}

/** Widens a vreg's `[start, end]` linear span to cover `[lo, hi]`, initializing it if first seen. */
export function xaAirRaIvExtendRange(vid: bigint, lo: bigint, hi: bigint, spans: XaAirRaSpanMap): XaAirRaSpanMap {
  const sp = spans.get(vid);
  if ((sp === null)) {
    return mapPut(spans, vid, cons(lo, hi));
  } else {
    const s0 = head(sp);
    const e0 = tail(sp);
    if (((s0 <= lo) && (e0 >= hi))) {
      return spans;
    } else {
      return mapPut(spans, vid, cons(xaAirRaMin2(s0, lo), xaAirRaMax2(e0, hi)));
    }
  }
}

/** Extends linear spans across `[lo, hi]` for every vreg ID in a list. */
export function xaAirRaIvExtendVidsRange(vids: XaAirRaIset, lo: bigint, hi: bigint, spans: XaAirRaSpanMap): XaAirRaSpanMap {
  if ((vids === null)) {
    return spans;
  } else {
    return xaAirRaIvExtendVidsRange(tail(vids), lo, hi, xaAirRaIvExtendRange(head(vids), lo, hi, spans));
  }
}

/**
 * Records a vreg's span start at its first sighting; the forward interval walk visits positions in non-decreasing
 * order, so the first sighting is the minimum (span ends are found by the reverse pass `xa-air-ra-iv-rev-blks`).
 */
export function xaAirRaIvNoteStart(vid: bigint, pos: bigint, starts: XaAirRaIntMap): XaAirRaIntMap {
  if (starts.has(vid)) {
    return starts;
  } else {
    return mapPut(starts, vid, pos);
  }
}

/**
 * Start update for an early-clobber def at `ipos`: the only event that can sit below an already-recorded start,
 * namely a normal def (`ipos+1`) of the same vreg listed earlier in the same instruction; keeps the minimum.
 */
export function xaAirRaIvNoteStartMin(vid: unknown, pos: unknown, starts: unknown): unknown {
  const cur = starts.get(vid);
  if (((cur === null) || (pos < cur))) {
    return mapPut(starts, vid, pos);
  } else {
    return starts;
  }
}

/** Records span starts for every vreg ID in a list (such as block live-in or live-out sets) at `pos`. */
export function xaAirRaIvNoteStartVids(vids: XaAirRaIset, pos: bigint, starts: XaAirRaIntMap): XaAirRaIntMap {
  if ((vids === null)) {
    return starts;
  } else {
    return xaAirRaIvNoteStartVids(tail(vids), pos, xaAirRaIvNoteStart(head(vids), pos, starts));
  }
}

/** Records span starts for an instruction's use operands at `ipos` and first fixed-register preferences. */
export function xaAirRaIvExtendUses(uses: unknown, ipos: unknown, spans: unknown, fixedM: unknown): unknown {
  if ((uses === null)) {
    return cons(spans, fixedM);
  } else {
    const u = head(uses);
    const vid = xaAirRaOpndVid(u);
    const con = xaAirRaOpndCon(u);
    const sp1 = xaAirRaIvNoteStart(vid, ipos, spans);
    const fm1 = ((pairp(con) && al_eq(head(con), sym("fixed")) && (!fixedM.has(vid))) ? mapPut(fixedM, vid, nth(1n, con)) : fixedM);
    return xaAirRaIvExtendUses(tail(uses), ipos, sp1, fm1);
  }
}

/** Records span starts for def operands (at `ipos` for early-clobber, `ipos+1` otherwise) plus fixed, tied, and arena metadata. */
export function xaAirRaIvExtendDefs(defs: unknown, uses: unknown, ipos: unknown, curRid: unknown, spans: unknown, fixedM: unknown, tiedM: unknown, arenaM: unknown): unknown {
  if ((defs === null)) {
    return [spans, fixedM, tiedM, arenaM];
  } else {
    const d = head(defs);
    const vid = xaAirRaOpndVid(d);
    const con = xaAirRaOpndCon(d);
    const dpos = (al_eq(con, sym("early")) ? ipos : al_wrap((ipos + 1n)));
    const sp1 = (al_eq(con, sym("early")) ? xaAirRaIvNoteStartMin(vid, dpos, spans) : xaAirRaIvNoteStart(vid, dpos, spans));
    const fm1 = ((pairp(con) && al_eq(head(con), sym("fixed")) && (!fixedM.has(vid))) ? mapPut(fixedM, vid, nth(1n, con)) : fixedM);
    const tm1 = ((pairp(con) && al_eq(head(con), sym("tied")) && pairp(tail(con))) ? (() => {
  const uidx = nth(1n, con);
  if ((numberp(uidx) && (uidx >= 0n) && (uidx < xaListLen(uses)))) {
    return mapPut(tiedM, vid, xaAirRaOpndVid(nth(uidx, uses)));
  } else {
    return tiedM;
  }
})() : tiedM);
    const am1 = ((!(curRid === null)) ? mapPut(arenaM, vid, curRid) : arenaM);
    return xaAirRaIvExtendDefs(tail(defs), uses, ipos, curRid, sp1, fm1, tm1, am1);
  }
}

/** Tags a block's formal parameter vregs with the innermost enclosing arena region ID active on block entry. */
export function xaAirRaIvMarkVidsArena(vids: unknown, rid: unknown, arenaM: unknown): unknown {
  if (((vids === null) || (rid === null))) {
    return arenaM;
  } else {
    return xaAirRaIvMarkVidsArena(tail(vids), rid, mapPut(arenaM, head(vids), rid));
  }
}

/**
 * Linearly numbers one block's instructions (2 slots per inst) while tracking spans, flag ranges/clobbers, safepoints,
 * calls, cold safepoints, hole-aware crossing metadata, and arena exits in a single pass.
 */
export function xaAirRaIvWalkInsts(minsts: unknown, i: unknown, n: unknown, blkStart: unknown, bid: unknown, idMap: unknown, astk: unknown, spans: unknown, fixedM: unknown, tiedM: unknown, arenaM: unknown, flagOpen: unknown, frAcc: unknown, spAcc: unknown, callAcc: unknown, clobAcc: unknown, aeAcc: unknown, fclobAcc: unknown, cspAcc: unknown, xpPosAcc: unknown, xpBidAcc: unknown, xpKindAcc: unknown, blkHasXp: unknown): unknown {
  if ((i >= n)) {
    const blkEnd = al_wrap((blkStart + al_wrap((2n * al_wrap((n + 1n))))));
    const frAcc1 = ((flagOpen === null) ? frAcc : cons(cons(flagOpen, blkEnd), frAcc));
    return [blkEnd, spans, fixedM, tiedM, arenaM, frAcc1, spAcc, callAcc, clobAcc, aeAcc, fclobAcc, cspAcc, xpPosAcc, xpBidAcc, xpKindAcc, blkHasXp];
  } else {
    const ipos = al_wrap((blkStart + al_wrap((2n * al_wrap((i + 1n))))));
    const mi = al_vec_ref(minsts, i);
    const uses = xaAirRaMinstUses(mi);
    const defs = xaAirRaMinstDefs(mi);
    const clobs = xaAirRaMinstClobbers(mi);
    const fl = xaAirRaMinstFlags(mi);
    const tcallP = (((fl & 3n) === 0n) ? null : xaAirVTailcallOpP(xaAirRaMinstOp(mi)));
    const cspP = al_bool((!((fl & 256n) === 0n)));
    const spP = (al_bool((!al_truthy(tcallP))) && (al_bool((!al_truthy(cspP))) && al_bool((!((fl & 1n) === 0n)))));
    const callP = (al_bool((!al_truthy(tcallP))) && al_bool((!((fl & 2n) === 0n))));
    const fdefP = al_bool((!((fl & 4n) === 0n)));
    const fuseP = al_bool((!((fl & 8n) === 0n)));
    const aenterP = al_bool((!((fl & 16n) === 0n)));
    const aexitP = al_bool((!((fl & 32n) === 0n)));
    const fclobAcc1 = (((!(flagOpen === null)) && (!al_truthy(fuseP)) && (al_truthy(fdefP) || al_truthy(callP) || al_truthy(xaAirRaInListP("flags", clobs)))) ? cons(ipos, fclobAcc) : fclobAcc);
    const frAcc1 = ((al_truthy(fuseP) && (!(flagOpen === null))) ? cons(cons(flagOpen, ipos), frAcc) : frAcc);
    const flagOpen1 = (al_truthy(fdefP) ? ipos : (al_truthy(fuseP) ? null : flagOpen));
    const closingRid = ((al_truthy(aexitP) && pairp(astk)) ? head(astk) : null);
    const astkAfterExit = ((al_truthy(aexitP) && pairp(astk)) ? tail(astk) : astk);
    const defRid = (pairp(astkAfterExit) ? head(astkAfterExit) : null);
    const ur = ((uses === null) ? null : xaAirRaIvExtendUses(uses, ipos, spans, fixedM));
    const sp1 = ((uses === null) ? spans : head(ur));
    const fm1 = ((uses === null) ? fixedM : tail(ur));
    const dr = ((defs === null) ? null : xaAirRaIvExtendDefs(defs, uses, ipos, defRid, sp1, fm1, tiedM, arenaM));
    const sp2 = ((defs === null) ? sp1 : al_vec_ref(dr, 0n));
    const fm2 = ((defs === null) ? fm1 : al_vec_ref(dr, 1n));
    const tm2 = ((pairp(defs) && (tail(defs) === null) && pairp(uses) && (tail(uses) === null)) ? xaAirRaIvCopyHint(xaAirRaMinstOp(mi), uses, defs, al_vec_ref(dr, 2n)) : ((defs === null) ? tiedM : al_vec_ref(dr, 2n)));
    const am2 = ((defs === null) ? arenaM : al_vec_ref(dr, 3n));
    const astkNext = (al_truthy(aenterP) ? (() => {
  const rid0 = idMap.get(xaAirRaArenaIdKey(bid, i));
  const rid = ((rid0 === null) ? 1n : rid0);
  return cons(rid, astkAfterExit);
})() : astkAfterExit);
    const spAcc1 = (al_truthy(spP) ? cons(ipos, spAcc) : spAcc);
    const callAcc1 = (al_truthy(callP) ? cons(ipos, callAcc) : callAcc);
    const clobAcc1 = ((clobs === null) ? clobAcc : cons(cons(ipos, clobs), clobAcc));
    const aeAcc1 = (al_truthy(aexitP) ? cons([ipos, xaAirRaLivOpndsVids(defs, null), closingRid], aeAcc) : aeAcc);
    const cspAcc1 = (al_truthy(cspP) ? cons(ipos, cspAcc) : cspAcc);
    const xpP = (al_truthy(spP) ? spP : (al_truthy(callP) ? callP : (al_truthy(cspP) ? cspP : al_bool((!(clobs === null))))));
    const xpPosAcc1 = (al_truthy(xpP) ? cons(ipos, xpPosAcc) : xpPosAcc);
    const xpBidAcc1 = (al_truthy(xpP) ? cons(bid, xpBidAcc) : xpBidAcc);
    const xpKindAcc1 = (al_truthy(xpP) ? cons((((al_truthy(spP) ? 1n : 0n) | (al_truthy(callP) ? 2n : 0n)) | (al_truthy(cspP) ? 4n : 0n)), xpKindAcc) : xpKindAcc);
    const blkHasXp1 = (al_truthy(blkHasXp) ? blkHasXp : xpP);
    return xaAirRaIvWalkInsts(minsts, al_wrap((i + 1n)), n, blkStart, bid, idMap, astkNext, sp2, fm2, tm2, am2, flagOpen1, frAcc1, spAcc1, callAcc1, clobAcc1, aeAcc1, fclobAcc1, cspAcc1, xpPosAcc1, xpBidAcc1, xpKindAcc1, blkHasXp1);
  }
}

/** Returns true for AIR-L ops that only re-type a register (the backend lowers them to a move or nothing). */
export function xaAirRaCopyOpP(op: unknown): unknown {
  return (al_bool((al_len(op) >= 10n)) && (al_bool((al_at(op, 0n) === 108n)) && (al_equal(op, "l.i64.to.ptr") || (al_equal(op, "l.ptr.to.i64") || (al_equal(op, "l.val.bits") || al_equal(op, "l.val.from.i64"))))));
}

/**
 * Records a coalescing preference for a re-typing op with one def and one use: the def prefers the source's
 * register, which linear scan can reuse when the source's interval ends at this instruction (no move).
 */
export function xaAirRaIvCopyHint(op: unknown, uses: unknown, defs: unknown, tiedM: unknown): unknown {
  if ((pairp(defs) && (tail(defs) === null) && pairp(uses) && (tail(uses) === null) && al_truthy(xaAirRaCopyOpP(op)))) {
    const dv = xaAirRaOpndVid(head(defs));
    const uv = xaAirRaOpndVid(head(uses));
    if ((numberp(dv) && numberp(uv) && (uv >= 0n) && (!tiedM.has(dv)))) {
      return mapPut(tiedM, dv, uv);
    } else {
      return tiedM;
    }
  } else {
    return tiedM;
  }
}

/**
 * Walks blocks in RPO order to assign linear positions and accumulate span starts, instruction metadata,
 * crossing positions, and edge-copy partner maps in a single pass.
 */
export function xaAirRaIvWalkBlks(ord: unknown, blks: unknown, liveIn: unknown, liveOut: unknown, idMap: unknown, arenaIn: unknown, hasArenaIn: unknown, singleBlkP: unknown, curPos: unknown, spans: unknown, fixedM: unknown, tiedM: unknown, arenaM: unknown, frAcc: unknown, spAcc: unknown, callAcc: unknown, clobAcc: unknown, aeAcc: unknown, fclobAcc: unknown, blkSpans: unknown, cspAcc: unknown, xpPosAcc: unknown, xpBidAcc: unknown, xpKindAcc: unknown, xpBlks: unknown, einM: unknown, eoutM: unknown): unknown {
  if ((ord === null)) {
    return [spans, fixedM, tiedM, arenaM, reverse(frAcc), reverse(spAcc), reverse(callAcc), reverse(clobAcc), reverse(aeAcc), reverse(fclobAcc), blkSpans, reverse(cspAcc), reverse(xpPosAcc), reverse(xpBidAcc), reverse(xpKindAcc), xpBlks, (al_truthy(singleBlkP) ? null : cons(einM, eoutM))];
  } else {
    const bid = head(ord);
    const blk = al_vec_ref(blks, bid);
    const blkStart = curPos;
    const inVids = al_vec_ref(liveIn, bid);
    const params = xaAirRaMblkParams(blk);
    const minsts = xaAirRaMblkMinsts(blk);
    const astk = (al_truthy(hasArenaIn) ? arenaIn.get(bid) : null);
    const inRid = (pairp(astk) ? head(astk) : null);
    const sp0 = xaAirRaIvNoteStartVids(inVids, blkStart, spans);
    const sp1 = xaAirRaIvNoteStartVids(params, blkStart, sp0);
    const am0 = xaAirRaIvMarkVidsArena(params, inRid, arenaM);
    const wres = xaAirRaIvWalkInsts(minsts, 0n, al_len(minsts), blkStart, bid, idMap, astk, sp1, fixedM, tiedM, am0, null, frAcc, spAcc, callAcc, clobAcc, aeAcc, fclobAcc, cspAcc, xpPosAcc, xpBidAcc, xpKindAcc, null);
    const blkEnd = al_vec_ref(wres, 0n);
    const sp2 = al_vec_ref(wres, 1n);
    const bs1 = mapPut(blkSpans, bid, cons(blkStart, blkEnd));
    const xpBlks1 = (al_truthy(al_vec_ref(wres, 15n)) ? mapPut(xpBlks, bid, true) : xpBlks);
    const ecs = (al_truthy(singleBlkP) ? null : xaAirRaMblkEdgeCopies(blk));
    const ecr = ((ecs === null) ? null : xaAirRaEcPartnerEcs(ecs, einM, eoutM));
    const ein1 = ((ecs === null) ? einM : head(ecr));
    const eout1 = ((ecs === null) ? eoutM : tail(ecr));
    return xaAirRaIvWalkBlks(tail(ord), blks, liveIn, liveOut, idMap, arenaIn, hasArenaIn, singleBlkP, blkEnd, sp2, al_vec_ref(wres, 2n), al_vec_ref(wres, 3n), al_vec_ref(wres, 4n), al_vec_ref(wres, 5n), al_vec_ref(wres, 6n), al_vec_ref(wres, 7n), al_vec_ref(wres, 8n), al_vec_ref(wres, 9n), al_vec_ref(wres, 10n), bs1, al_vec_ref(wres, 11n), al_vec_ref(wres, 12n), al_vec_ref(wres, 13n), al_vec_ref(wres, 14n), xpBlks1, ein1, eout1);
  }
}

/** Records a vreg's span end at its first sighting in the reverse walk (= its last forward position). */
export function xaAirRaIvNoteEnd(vid: unknown, pos: unknown, ends: unknown): unknown {
  if (ends.has(vid)) {
    return ends;
  } else {
    return mapPut(ends, vid, pos);
  }
}

/** Reverse-walk span ends for every vreg ID in a list at `pos`. */
export function xaAirRaIvNoteEndVids(vids: unknown, pos: unknown, ends: unknown): unknown {
  if ((vids === null)) {
    return ends;
  } else {
    return xaAirRaIvNoteEndVids(tail(vids), pos, xaAirRaIvNoteEnd(head(vids), pos, ends));
  }
}

/** Reverse-walk span ends for MIR operands sitting at `pos` (instruction uses). */
export function xaAirRaIvNoteEndUses(uses: unknown, pos: unknown, ends: unknown): unknown {
  if ((uses === null)) {
    return ends;
  } else {
    return xaAirRaIvNoteEndUses(tail(uses), pos, xaAirRaIvNoteEnd(xaAirRaOpndVid(head(uses)), pos, ends));
  }
}

/** Simultaneously records span ends and per-block last-use positions for MIR use operands. */
export function xaAirRaIvNoteEndUsesLu(uses: unknown, pos: unknown, ends: unknown, lu: unknown): unknown {
  if ((uses === null)) {
    return cons(ends, lu);
  } else {
    const vid = xaAirRaOpndVid(head(uses));
    return xaAirRaIvNoteEndUsesLu(tail(uses), pos, (ends.has(vid) ? ends : mapPut(ends, vid, pos)), (lu.has(vid) ? lu : mapPut(lu, vid, pos)));
  }
}

/**
 * Reverse-walk end update for a normal def at `ipos+1`: the only event that can sit above an already-recorded end,
 * namely an early-clobber def (`ipos`) of the same vreg listed earlier in the same instruction; keeps the maximum.
 */
export function xaAirRaIvNoteEndMax(vid: unknown, pos: unknown, ends: unknown): unknown {
  const cur = ends.get(vid);
  if ((cur === null)) {
    return mapPut(ends, vid, pos);
  } else if ((cur < pos)) {
    return mapPut(ends, vid, pos);
  } else {
    return ends;
  }
}

/** Reverse-walk span ends for def operands (`ipos` for early-clobber, `ipos+1` otherwise). */
export function xaAirRaIvNoteEndDefs(defs: unknown, ipos: unknown, ends: unknown): unknown {
  if ((defs === null)) {
    return ends;
  } else {
    const d = head(defs);
    return xaAirRaIvNoteEndDefs(tail(defs), ipos, (al_eq(xaAirRaOpndCon(d), sym("early")) ? xaAirRaIvNoteEnd(xaAirRaOpndVid(d), ipos, ends) : xaAirRaIvNoteEndMax(xaAirRaOpndVid(d), al_wrap((ipos + 1n)), ends)));
  }
}

/** Visits one block's instructions last-to-first (defs before uses) recording span ends. */
export function xaAirRaIvRevInsts(minsts: unknown, i: unknown, blkStart: unknown, ends: unknown): unknown {
  if ((i < 0n)) {
    return ends;
  } else {
    const ipos = al_wrap((blkStart + al_wrap((2n * al_wrap((i + 1n))))));
    const mi = al_vec_ref(minsts, i);
    const defs = xaAirRaMinstDefs(mi);
    const uses = xaAirRaMinstUses(mi);
    const e1 = ((defs === null) ? ends : xaAirRaIvNoteEndDefs(defs, ipos, ends));
    return xaAirRaIvRevInsts(minsts, al_wrap((i - 1n)), blkStart, ((uses === null) ? e1 : xaAirRaIvNoteEndUses(uses, ipos, e1)));
  }
}

/** Visits one xp-bearing block's instructions last-to-first, recording span ends AND per-block last-use map `lu`. */
export function xaAirRaIvRevInstsLu(minsts: unknown, i: unknown, blkStart: unknown, ends: unknown, lu: unknown): unknown {
  if ((i < 0n)) {
    return cons(ends, lu);
  } else {
    const ipos = al_wrap((blkStart + al_wrap((2n * al_wrap((i + 1n))))));
    const mi = al_vec_ref(minsts, i);
    const defs = xaAirRaMinstDefs(mi);
    const uses = xaAirRaMinstUses(mi);
    const e1 = ((defs === null) ? ends : xaAirRaIvNoteEndDefs(defs, ipos, ends));
    if ((uses === null)) {
      return xaAirRaIvRevInstsLu(minsts, al_wrap((i - 1n)), blkStart, e1, lu);
    } else {
      const r = xaAirRaIvNoteEndUsesLu(uses, ipos, e1, lu);
      return xaAirRaIvRevInstsLu(minsts, al_wrap((i - 1n)), blkStart, head(r), tail(r));
    }
  }
}

/**
 * Reverse of the forward interval walk over `rord` (reversed block order): records each vreg's max position in `ends`
 * and builds per-block last-use maps in `lu-m` for blocks containing interesting crossing positions in the same walk.
 */
export function xaAirRaIvRevBlks(rord: unknown, blks: unknown, liveIn: unknown, liveOut: unknown, blkSpans: unknown, xpBlks: unknown, ends: unknown, luM: unknown): unknown {
  if ((rord === null)) {
    return cons(ends, luM);
  } else {
    const bid = head(rord);
    const blk = al_vec_ref(blks, bid);
    const bs = blkSpans.get(bid);
    const blkStart = head(bs);
    const blkEnd = tail(bs);
    const lo = al_vec_ref(liveOut, bid);
    const minsts = xaAirRaMblkMinsts(blk);
    const e1 = xaAirRaIvNoteEndVids(lo, blkEnd, ends);
    if (xpBlks.has(bid)) {
      const lu0 = xaAirRaXpNoteVids(lo, blkEnd, new Map());
      const ir = xaAirRaIvRevInstsLu(minsts, al_wrap((al_len(minsts) - 1n)), blkStart, e1, lu0);
      const e3 = xaAirRaIvNoteEndVids(xaAirRaMblkParams(blk), al_wrap((blkStart + 1n)), head(ir));
      return xaAirRaIvRevBlks(tail(rord), blks, liveIn, liveOut, blkSpans, xpBlks, e3, mapPut(luM, bid, tail(ir)));
    } else {
      const e2 = xaAirRaIvRevInsts(minsts, al_wrap((al_len(minsts) - 1n)), blkStart, e1);
      const e3 = xaAirRaIvNoteEndVids(xaAirRaMblkParams(blk), al_wrap((blkStart + 1n)), e2);
      return xaAirRaIvRevBlks(tail(rord), blks, liveIn, liveOut, blkSpans, xpBlks, e3, luM);
    }
  }
}

/** Extends each vreg's span end in `ends` to at least `hi` for loop back-edge hole closing. */
export function xaAirRaIvExtendVidsEnd(vids: XaAirRaIset, hi: bigint, ends: XaAirRaIntMap): XaAirRaIntMap {
  if ((vids === null)) {
    return ends;
  } else {
    const vid = head(vids);
    const cur = ends.get(vid);
    const ends1 = (((cur === null) || (cur < hi)) ? mapPut(ends, vid, hi) : ends);
    return xaAirRaIvExtendVidsEnd(tail(vids), hi, ends1);
  }
}

/**
 * Drops a block's own parameters from its live-in list: liveness reports a parameter used in its block as
 * live-in (no instruction defines it), but the parameter is born at the block start, not carried around the loop.
 */
export function xaAirRaIvDropParams(vids: unknown, params: unknown, acc: unknown): unknown {
  if ((vids === null)) {
    return reverse(acc);
  } else if (al_truthy(xaAirRaInListP(head(vids), params))) {
    return xaAirRaIvDropParams(tail(vids), params, acc);
  } else {
    return xaAirRaIvDropParams(tail(vids), params, cons(head(vids), acc));
  }
}

/**
 * Extends all vregs live-in to a loop header (other than its own parameters) through the latch end `src-end`
 * (their starts are already `<= s-start` from the forward walk of the header's live-in set).
 */
export function xaAirRaIvBackedgeSuccs(succs: unknown, srcEnd: unknown, blks: unknown, blkSpans: unknown, liveIn: unknown, ends: unknown): unknown {
  if ((succs === null)) {
    return ends;
  } else {
    const sbid = head(succs);
    const sh = blkSpans.get(sbid);
    if ((sh === null)) {
      return xaAirRaIvBackedgeSuccs(tail(succs), srcEnd, blks, blkSpans, liveIn, ends);
    } else {
      const sStart = head(sh);
      if ((sStart <= srcEnd)) {
        const sparams = xaAirRaMblkParams(al_vec_ref(blks, sbid));
        const sIn0 = al_vec_ref(liveIn, sbid);
        const sIn = ((sparams === null) ? sIn0 : xaAirRaIvDropParams(sIn0, sparams, null));
        return xaAirRaIvBackedgeSuccs(tail(succs), srcEnd, blks, blkSpans, liveIn, xaAirRaIvExtendVidsEnd(sIn, srcEnd, ends));
      } else {
        return xaAirRaIvBackedgeSuccs(tail(succs), srcEnd, blks, blkSpans, liveIn, ends);
      }
    }
  }
}

/**
 * Closes loop lifetime holes across all blocks in RPO order so linear scan never reuses a loop-live location.
 * Only the header's live-ins are extended: a header parameter is dead from its last use until the back-edge
 * parallel copy rewrites it, and both backends emit edge copies on the edge itself (after the conditional
 * branch), where only the header's live-ins and the copy sources are live. Leaving the parameter's span short
 * lets the loop-carried update (`i' = i + k`, `acc' = fma(a, b, acc)`) take the parameter's register (tied),
 * so the back-edge copy is a self-move and the loop carries no register shuffles.
 */
export function xaAirRaIvBackedgeLoop(ord: unknown, blks: unknown, blkSpans: unknown, liveIn: unknown, ends: unknown): unknown {
  if ((ord === null)) {
    return ends;
  } else {
    const bid = head(ord);
    const blk = al_vec_ref(blks, bid);
    const bh = blkSpans.get(bid);
    const srcEnd = ((bh === null) ? 0n : tail(bh));
    const __th_1 = ends;
    const __th_2 = xaAirRaIvBackedgeSuccs(xaAirRaMblkSuccs(blk), srcEnd, blks, blkSpans, liveIn, __th_1);
    return xaAirRaIvBackedgeLoop(tail(ord), blks, blkSpans, liveIn, __th_2);
  }
}

/** Positions of the `(pos . regs)` explicit clobber records, in record order. */
export function xaAirRaXpClobPoss(clobList: unknown, acc: unknown): unknown {
  if ((clobList === null)) {
    return reverse(acc);
  } else {
    return xaAirRaXpClobPoss(tail(clobList), cons(head(head(clobList)), acc));
  }
}

/** Sorted, deduplicated positions of every instruction that is a call, a safepoint or declares register clobbers. */
export function xaAirRaXpPositions(spList: unknown, callList: unknown, clobList: unknown): unknown {
  return xaAirRaIsetUnion(xaAirRaIsetUnion(xaAirRaEnsureIset(spList), xaAirRaEnsureIset(callList)), xaAirRaEnsureIset(xaAirRaXpClobPoss(clobList, null)));
}

/**
 * Pairs each sorted interesting position with its block (walking the contiguous linear block order alongside) and its
 * kind bits (1 = safepoint, 2 = call, 4 = cold safepoint); returns `(bids . kinds)` lists parallel to `ips`, block -1
 * (all kinds) if none matched.
 */
export function xaAirRaXpPosInfo(ord: unknown, blkSpans: unknown, ips: unknown, spM: unknown, callM: unknown, cspM: unknown, bacc: unknown, kacc: unknown): unknown {
  if ((ips === null)) {
    return cons(reverse(bacc), reverse(kacc));
  } else if ((ord === null)) {
    return xaAirRaXpPosInfo(ord, blkSpans, tail(ips), spM, callM, cspM, cons(-1n, bacc), cons(7n, kacc));
  } else {
    const bs = blkSpans.get(head(ord));
    const p = head(ips);
    if (((!(bs === null)) && (p < tail(bs)))) {
      return xaAirRaXpPosInfo(ord, blkSpans, tail(ips), spM, callM, cspM, cons(head(ord), bacc), cons((((spM.has(p) ? 1n : 0n) | (callM.has(p) ? 2n : 0n)) | (cspM.has(p) ? 4n : 0n)), kacc));
    } else {
      return xaAirRaXpPosInfo(tail(ord), blkSpans, ips, spM, callM, cspM, bacc, kacc);
    }
  }
}

/** Records `pos` as the last need of every vreg in `vids` not seen yet (a reverse walk sees the last need first). */
export function xaAirRaXpNoteVids(vids: unknown, pos: unknown, m: unknown): unknown {
  if ((vids === null)) {
    return m;
  } else if (m.has(head(vids))) {
    return xaAirRaXpNoteVids(tail(vids), pos, m);
  } else {
    return xaAirRaXpNoteVids(tail(vids), pos, mapPut(m, head(vids), pos));
  }
}

/** Records `pos` as the last need of every use operand's vreg not seen yet. */
export function xaAirRaXpNoteUses(uses: unknown, pos: unknown, m: unknown): unknown {
  if ((uses === null)) {
    return m;
  } else if (m.has(xaAirRaOpndVid(head(uses)))) {
    return xaAirRaXpNoteUses(tail(uses), pos, m);
  } else {
    return xaAirRaXpNoteUses(tail(uses), pos, mapPut(m, xaAirRaOpndVid(head(uses)), pos));
  }
}

/** Reverse walk of one block's instructions recording each vreg's last use position. */
export function xaAirRaXpLastuseInsts(minsts: unknown, i: unknown, blkStart: unknown, m: unknown): unknown {
  if ((i < 0n)) {
    return m;
  } else {
    return xaAirRaXpLastuseInsts(minsts, al_wrap((i - 1n)), blkStart, xaAirRaXpNoteUses(xaAirRaMinstUses(al_vec_ref(minsts, i)), al_wrap((blkStart + al_wrap((2n * al_wrap((i + 1n)))))), m));
  }
}

/**
 * Per-block last-need maps (vreg -> block end when live-out, else its last use position) for the blocks holding
 * interesting positions, keyed by block id.
 */
export function xaAirRaXpLastuseBlks(bids: unknown, blks: unknown, blkSpans: unknown, liveOut: unknown, m: unknown): unknown {
  if ((bids === null)) {
    return m;
  } else {
    const bid = head(bids);
    if (((bid < 0n) || m.has(bid))) {
      return xaAirRaXpLastuseBlks(tail(bids), blks, blkSpans, liveOut, m);
    } else {
      const bs = blkSpans.get(bid);
      const lo = ((bid < al_len(liveOut)) ? al_vec_ref(liveOut, bid) : null);
      const minsts = xaAirRaMblkMinsts(al_vec_ref(blks, bid));
      return xaAirRaXpLastuseBlks(tail(bids), blks, blkSpans, liveOut, mapPut(m, bid, xaAirRaXpLastuseInsts(minsts, al_wrap((al_len(minsts) - 1n)), head(bs), xaAirRaXpNoteVids(lo, tail(bs), new Map()))));
    }
  }
}

/**
 * Hole-aware crossing scan of one vreg from index `k` (first interesting position after its start) while positions
 * stay below its end `e`; keeps the positions the vreg is still needed after. `cbid`/`clast` cache the block of the
 * previous position and the vreg's last need there (looked up once per block run in dense vector `lu-vec`).
 */
export function xaAirRaXpScanVid(vid: unknown, e: unknown, ipv: unknown, pbv: unknown, kv: unknown, luVec: unknown, k: unknown, n: unknown, cbid: unknown, clast: unknown, bits: unknown, acc: unknown): unknown {
  if ((k >= n)) {
    return cons(bits, reverse(acc));
  } else {
    const p = al_vec_ref(ipv, k);
    if ((p >= e)) {
      return cons(bits, reverse(acc));
    } else {
      const bid = al_vec_ref(pbv, k);
      const last = ((bid === cbid) ? clast : ((bid < 0n) ? null : (() => {
  const lu = al_vec_ref(luVec, bid);
  if ((lu === null)) {
    return null;
  } else {
    return lu.get(vid);
  }
})()));
      if (((bid < 0n) || ((!(last === null)) && (last > p)))) {
        return xaAirRaXpScanVid(vid, e, ipv, pbv, kv, luVec, al_wrap((k + 1n)), n, bid, last, (bits | al_vec_ref(kv, k)), cons(p, acc));
      } else {
        return xaAirRaXpScanVid(vid, e, ipv, pbv, kv, luVec, al_wrap((k + 1n)), n, bid, last, bits, acc);
      }
    }
  }
}

/**
 * Builds the hole-aware crossing context `(vec ipv pbv kv lu-vec)` from the interval walk results, or nil when the
 * function has no call, safepoint or clobbering instruction. Cold-safepoint positions (`csp-list`) get kind bit 4.
 */
export function xaAirRaXpContext(order: unknown, blks: unknown, liveOut: unknown, blkSpans: unknown, spList: unknown, callList: unknown, clobList: unknown, cspList: unknown): unknown {
  const ips = xaAirRaIsetUnion(xaAirRaXpPositions(spList, callList, clobList), xaAirRaEnsureIset(cspList));
  if ((ips === null)) {
    return null;
  } else {
    const pinfo = xaAirRaXpPosInfo(order, blkSpans, ips, xaAirRaWlSetLoop(spList, new Map()), xaAirRaWlSetLoop(callList, new Map()), xaAirRaWlSetLoop(cspList, new Map()), null, null);
    const luM = xaAirRaXpLastuseBlks(head(pinfo), blks, blkSpans, liveOut, new Map());
    const luVec = xaAirRaLivMapToVecLoop(0n, al_len(blks), luM, null);
    return [xaAirListToVec(ips), xaAirListToVec(head(pinfo)), xaAirListToVec(tail(pinfo)), luVec];
  }
}

/**
 * Linear positions of the cold-safepoint instructions (MIR flag 256: GC and caller-saved clobbers only on an
 * out-of-line slow path whose live caller-saved registers the backend saves per the RA save plan), ascending.
 */
export function xaAirRaCspPositions(ord: unknown, blks: unknown, blkSpans: unknown, acc: unknown): unknown {
  if ((ord === null)) {
    return reverse(acc);
  } else {
    const bid = head(ord);
    const bs = blkSpans.get(bid);
    const minsts = xaAirRaMblkMinsts(al_vec_ref(blks, bid));
    return xaAirRaCspPositions(tail(ord), blks, blkSpans, ((bs === null) ? acc : xaAirRaCspInsts(minsts, 0n, al_len(minsts), head(bs), acc)));
  }
}

/** Prepends the positions of one block's cold-safepoint instructions (reversed accumulation). */
export function xaAirRaCspInsts(minsts: unknown, i: unknown, n: unknown, blkStart: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return acc;
  } else {
    return xaAirRaCspInsts(minsts, al_wrap((i + 1n)), n, blkStart, (((xaAirRaMinstFlags(al_vec_ref(minsts, i)) & 256n) === 0n) ? acc : cons(al_wrap((blkStart + al_wrap((2n * al_wrap((i + 1n)))))), acc)));
  }
}

/** Records one edge copy `dst <- src` in the partner maps `(ein-m . eout-m)` (self-copies skipped). */
export function xaAirRaEcPartnerPairs(pairs: unknown, einM: unknown, eoutM: unknown): unknown {
  if ((pairs === null)) {
    return cons(einM, eoutM);
  } else {
    const d = head(head(pairs));
    const sv = tail(head(pairs));
    if ((d === sv)) {
      return xaAirRaEcPartnerPairs(tail(pairs), einM, eoutM);
    } else {
      return xaAirRaEcPartnerPairs(tail(pairs), mapPut(einM, d, xaAirRaAddUnique(sv, einM.get(d))), mapPut(eoutM, sv, xaAirRaAddUnique(d, eoutM.get(sv))));
    }
  }
}

/** Records every pair of one block's outgoing edge-copy lists in the partner maps. */
export function xaAirRaEcPartnerEcs(ecs: unknown, einM: unknown, eoutM: unknown): unknown {
  if ((ecs === null)) {
    return cons(einM, eoutM);
  } else {
    const r = xaAirRaEcPartnerPairs(nth(1n, head(ecs)), einM, eoutM);
    return xaAirRaEcPartnerEcs(tail(ecs), head(r), tail(r));
  }
}

/**
 * Edge-copy partner maps over the block order: `(ein-m . eout-m)` with ein-m = block parameter vid -> the vregs copied
 * into it and eout-m = vreg -> the block parameters it is copied into (copy-coalescing hints for linear scan).
 */
export function xaAirRaEcPartnerMaps(ord: unknown, blks: unknown, einM: unknown, eoutM: unknown): unknown {
  if ((ord === null)) {
    return cons(einM, eoutM);
  } else {
    const r = xaAirRaEcPartnerEcs(xaAirRaMblkEdgeCopies(al_vec_ref(blks, head(ord))), einM, eoutM);
    return xaAirRaEcPartnerMaps(tail(ord), blks, head(r), tail(r));
  }
}

/**
 * Materializes the final list of interval records with hole-aware safepoint/call crossing flags, crossed positions,
 * and optional entry-parameter preferences, skipping binary search for short or out-of-range spans.
 */
export function xaAirRaIvBuildListLoop(vregs: unknown, i: unknown, n: unknown, starts: unknown, ends: unknown, fixedM: unknown, tiedM: unknown, arenaM: unknown, mustSpillM: unknown, ipv: unknown, pbv: unknown, kv: unknown, luVec: unknown, np: unknown, firstIp: unknown, lastIp: unknown, einM: unknown, eoutM: unknown, prefM: unknown, hasFixed: unknown, hasTied: unknown, hasArena: unknown, hasMs: unknown, hasEc: unknown, hasPref: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return reverse(acc);
  } else {
    const vr = al_vec_ref(vregs, i);
    const vid = xaAirRaVregId(vr);
    const rep = xaAirRaVregRep(vr);
    const s0 = starts.get(vid);
    const s = ((s0 === null) ? -1n : s0);
    const e0 = ((s < 0n) ? -1n : ends.get(vid));
    const e = ((e0 === null) ? s : e0);
    const xr = (((np === 0n) || (s < 0n) || (e <= al_wrap((s + 1n))) || (e <= firstIp) || (s >= lastIp)) ? cons(0n, null) : xaAirRaXpScanVid(vid, e, ipv, pbv, kv, luVec, xaAirRaVecFirstGt(ipv, s, 0n, np), np, -2n, null, 0n, null));
    const crossSp = al_bool((!((head(xr) & 1n) === 0n)));
    const crossCall = (al_bool((!((head(xr) & 2n) === 0n))) || (al_bool((!((head(xr) & 4n) === 0n))) && al_eq(xaAirRaRepKind(rep), sym("simd"))));
    const fh = (al_truthy(hasFixed) ? fixedM.get(vid) : null);
    const th = (al_truthy(hasTied) ? tiedM.get(vid) : null);
    const ah = (al_truthy(hasArena) ? arenaM.get(vid) : null);
    const msh = (al_truthy(hasMs) ? al_bool(mustSpillM.has(vid)) : null);
    const ph = (al_truthy(hasPref) ? prefM.get(vid) : null);
    return xaAirRaIvBuildListLoop(vregs, al_wrap((i + 1n)), n, starts, ends, fixedM, tiedM, arenaM, mustSpillM, ipv, pbv, kv, luVec, np, firstIp, lastIp, einM, eoutM, prefM, hasFixed, hasTied, hasArena, hasMs, hasEc, hasPref, cons([vid, rep, s, e, crossSp, crossCall, fh, th, ah, msh, ph, tail(xr), (al_truthy(hasEc) ? einM.get(vid) : null), (al_truthy(hasEc) ? eoutM.get(vid) : null)], acc));
  }
}

/**
 * Builds full `ra-ivinfo` (intervals, flag ranges, safepoints, calls, clobbers, arena exits) with optional entry
 * parameter preferences fused into interval construction and a fast single-block bypass.
 */
export function xaAirRaBuildIntervalsWithPrefs(mfn: unknown, order: unknown, liveIn: unknown, liveOut: unknown, singleBlkP: unknown, prefM: unknown): unknown {
  const vregs = xaAirRaMfnVregs(mfn);
  const blks = xaAirRaMfnBlks(mfn);
  const nblks = al_len(blks);
  const acfg = (al_truthy(singleBlkP) ? (() => {
  const minsts0 = xaAirRaMblkMinsts(al_vec_ref(blks, 0n));
  return cons(tail(xaAirRaAssignArenaIdsInsts(minsts0, 0n, al_len(minsts0), 0n, 1n, new Map())), new Map());
})() : xaAirRaComputeArenaCfg(blks, order));
  const idMap = head(acfg);
  const arenaIn = tail(acfg);
  const hasArenaIn = al_bool((al_len(arenaIn) > 0n));
  const mustSpillM = ((al_truthy(singleBlkP) || (xaAirRaMfnHasCatch(mfn) === null)) ? new Map() : xaAirRaComputeMustSpillLoop(blks, order, liveIn, new Map()));
  const wres = xaAirRaIvWalkBlks(order, blks, liveIn, liveOut, idMap, arenaIn, hasArenaIn, singleBlkP, 0n, new Map(), new Map(), new Map(), new Map(), null, null, null, null, null, null, new Map(), null, null, null, null, new Map(), new Map(), new Map());
  const starts = al_vec_ref(wres, 0n);
  const fixedM = al_vec_ref(wres, 1n);
  const tiedM = al_vec_ref(wres, 2n);
  const arenaM = al_vec_ref(wres, 3n);
  const frList = al_vec_ref(wres, 4n);
  const spList = al_vec_ref(wres, 5n);
  const callList = al_vec_ref(wres, 6n);
  const clobList = al_vec_ref(wres, 7n);
  const aeList = al_vec_ref(wres, 8n);
  const fclobList = al_vec_ref(wres, 9n);
  const blkSpans = al_vec_ref(wres, 10n);
  const cspList = al_vec_ref(wres, 11n);
  const xpPosList = al_vec_ref(wres, 12n);
  const xpBidList = al_vec_ref(wres, 13n);
  const xpKindList = al_vec_ref(wres, 14n);
  const xpBlks = al_vec_ref(wres, 15n);
  const ecp = al_vec_ref(wres, 16n);
  const revr = xaAirRaIvRevBlks(reverse(order), blks, liveIn, liveOut, blkSpans, xpBlks, new Map(), new Map());
  const ends0 = head(revr);
  const luM = tail(revr);
  const ends1 = (al_truthy(singleBlkP) ? ends0 : xaAirRaIvBackedgeLoop(order, blks, blkSpans, liveIn, ends0));
  const hasXp = al_bool((!(xpPosList === null)));
  const ipv = (al_truthy(hasXp) ? xaAirListToVec(xpPosList) : null);
  const pbv = (al_truthy(hasXp) ? xaAirListToVec(xpBidList) : null);
  const kv = (al_truthy(hasXp) ? xaAirListToVec(xpKindList) : null);
  const luVec = (al_truthy(hasXp) ? xaAirRaLivMapToVecLoop(0n, nblks, luM, null) : null);
  const np = (al_truthy(hasXp) ? al_len(ipv) : 0n);
  const firstIp = ((np > 0n) ? al_vec_ref(ipv, 0n) : 0n);
  const lastIp = ((np > 0n) ? al_vec_ref(ipv, al_wrap((np - 1n))) : 0n);
  const hasEc = (al_bool((!(ecp === null))) && (al_bool((al_len(head(ecp)) > 0n)) || al_bool((al_len(tail(ecp)) > 0n))));
  const einM = (al_truthy(hasEc) ? head(ecp) : null);
  const eoutM = (al_truthy(hasEc) ? tail(ecp) : null);
  const hasPref = (al_bool((!(prefM === null))) && al_bool((al_len(prefM) > 0n)));
  const ivs = xaAirRaIvBuildListLoop(vregs, 0n, al_len(vregs), starts, ends1, fixedM, tiedM, arenaM, mustSpillM, ipv, pbv, kv, luVec, np, firstIp, lastIp, einM, eoutM, prefM, al_bool((al_len(fixedM) > 0n)), al_bool((al_len(tiedM) > 0n)), al_bool((al_len(arenaM) > 0n)), al_bool((al_len(mustSpillM) > 0n)), hasEc, hasPref, null);
  return [sym("ra-ivinfo"), ivs, frList, spList, callList, clobList, aeList, blkSpans, mustSpillM, fclobList, cspList, einM];
}

/** Builds full `ra-ivinfo` (intervals, flag ranges, safepoints, calls, clobbers, arena exits), with a fast single-block bypass. */
export function xaAirRaBuildIntervalsCore(mfn: unknown, order: unknown, liveIn: unknown, liveOut: unknown, singleBlkP: unknown): unknown {
  return xaAirRaBuildIntervalsWithPrefs(mfn, order, liveIn, liveOut, singleBlkP, null);
}

/**
 * Multi-block interval-construction entry point wrapping `xa-air-ra-build-intervals-core`; expects converged
 * `(live-in, live-out)` vectors satisfying `live-in[B] = use[B] U (live-out[B] \ def[B])`.
 */
export function xaAirRaBuildIntervals(mfn: unknown, order: unknown, liveIn: unknown, liveOut: unknown): unknown {
  return xaAirRaBuildIntervalsCore(mfn, order, liveIn, liveOut, null);
}

/** Returns true when a parallel-copy location is a stack/memory slot (`gc-slot`, `raw-slot`, `simd-slot`, or `scratch-slot`). */
export function xaAirRaParcopySlotP(loc: unknown): unknown {
  return (pairp(loc) && (al_eq(head(loc), sym("gc-slot")) || (al_eq(head(loc), sym("raw-slot")) || (al_eq(head(loc), sym("simd-slot")) || al_eq(head(loc), sym("scratch-slot"))))));
}

/** Prefix-matching helper used to classify FP and SIMD register names (non-allocating). */
export function xaAirRaParcopyStartsWithP(s: unknown, pfx: unknown): unknown {
  return stringEqAt(s, 0n, pfx);
}

/** Checks whether an ASCII code point is a decimal digit `'0'..'9'`. */
export function xaAirRaParcopyDigitP(cc: unknown): unknown {
  return (al_bool((cc >= 48n)) && al_bool((cc <= 57n)));
}

/** Identifies scalar/vector FP register names (`xmm*` on x86-64, `d<digit>*` on AArch64). */
export function xaAirRaParcopyFpRegP(loc: unknown): unknown {
  return (stringp(loc) ? al_or(xaAirRaParcopyStartsWithP(loc, "xmm"), () => ((al_len(loc) >= 2n) ? ((al_at(loc, 0n) === 100n) ? xaAirRaParcopyDigitP(al_at(loc, 1n)) : null) : null)) : null);
}

/** Identifies 128-bit+ SIMD locations (tagged SIMD slots, `ymm*`/`zmm*`, or AArch64 `q*`/`v*` regs). */
export function xaAirRaParcopySimdLocP(loc: unknown): unknown {
  if (pairp(loc)) {
    return (al_eq(head(loc), sym("simd-slot")) || (al_eq(head(loc), sym("raw-slot")) && (pairp(tail(tail(loc))) && al_eq(nth(2n, loc), sym("simd")))));
  } else if (stringp(loc)) {
    return al_or(xaAirRaParcopyStartsWithP(loc, "ymm"), () => al_or(xaAirRaParcopyStartsWithP(loc, "zmm"), () => ((al_len(loc) >= 2n) ? (((al_at(loc, 0n) === 113n) || (al_at(loc, 0n) === 118n)) ? xaAirRaParcopyDigitP(al_at(loc, 1n)) : null) : null)));
  } else {
    return null;
  }
}

/** Rejects parallel copies that touch the reserved cycle-break temp register or assign the same destination twice. */
export function xaAirRaParcopyValidate(copies: unknown, tmpReg: unknown, dsts: unknown): unknown {
  if ((copies === null)) {
    return null;
  } else {
    const p = head(copies);
    const d = head(p);
    const s = tail(p);
    if ((al_equal(d, tmpReg) || al_equal(s, tmpReg))) {
      return [sym("err"), ("parcopy tmp-reg conflict: " + formatSexp(tmpReg))];
    } else if (dsts.has(d)) {
      return [sym("err"), ("parcopy duplicate destination: " + formatSexp(d))];
    } else {
      return xaAirRaParcopyValidate(tail(copies), tmpReg, mapPut(dsts, d, true));
    }
  }
}

/** Drops trivial `dst == src` identity moves before parallel-copy scheduling. */
export function xaAirRaParcopyFilterSelf(copies: unknown, acc: unknown): unknown {
  if ((copies === null)) {
    return reverse(acc);
  } else {
    const p = head(copies);
    const d = head(p);
    const s = tail(p);
    if (al_equal(d, s)) {
      return xaAirRaParcopyFilterSelf(tail(copies), acc);
    } else {
      return xaAirRaParcopyFilterSelf(tail(copies), cons(p, acc));
    }
  }
}

/** Classifies any location belonging to the unified FP/SIMD register-and-slot partition. */
export function xaAirRaParcopyFpSimdP(loc: unknown): unknown {
  return al_or(xaAirRaParcopySimdLocP(loc), () => xaAirRaParcopyFpRegP(loc));
}

/** Checks whether an FP/SIMD copy partition touches any 16-byte SIMD location to select wide scratch temporaries. */
export function xaAirRaParcopyHasSimdP(copies: unknown): unknown {
  if ((copies === null)) {
    return null;
  } else if ((al_truthy(xaAirRaParcopySimdLocP(head(head(copies)))) || al_truthy(xaAirRaParcopySimdLocP(tail(head(copies)))))) {
    return true;
  } else {
    return xaAirRaParcopyHasSimdP(tail(copies));
  }
}

/**
 * Checks whether a copy partition names a 256-bit "ymm" register (x86-64 edges carrying AVX vectors), whose cycles
 * must break through the 32-byte `ymm-tmp` rather than a 16-byte temp.
 */
export function xaAirRaParcopyHasYmmP(copies: unknown): unknown {
  if ((copies === null)) {
    return null;
  } else if (((stringp(head(head(copies))) && al_truthy(xaAirRaParcopyStartsWithP(head(head(copies)), "ymm"))) || (stringp(tail(head(copies))) && al_truthy(xaAirRaParcopyStartsWithP(tail(head(copies)), "ymm"))))) {
    return true;
  } else {
    return xaAirRaParcopyHasYmmP(tail(copies));
  }
}

/** Splits parallel copies into initial FP/SIMD and GPR buckets while seeding the set of FP/SIMD-touched locations. */
export function xaAirRaParcopySeed(copies: unknown, fpLocs: unknown, fpSimdAcc: unknown, gprAcc: unknown): unknown {
  if ((copies === null)) {
    return [fpLocs, fpSimdAcc, reverse(gprAcc)];
  } else {
    const p = head(copies);
    const d = head(p);
    const s = tail(p);
    if ((al_truthy(xaAirRaParcopyFpSimdP(d)) || al_truthy(xaAirRaParcopyFpSimdP(s)))) {
      return xaAirRaParcopySeed(tail(copies), mapPut(mapPut(fpLocs, d, true), s, true), cons(p, fpSimdAcc), gprAcc);
    } else {
      return xaAirRaParcopySeed(tail(copies), fpLocs, fpSimdAcc, cons(p, gprAcc));
    }
  }
}

/** Iterates transitive closure over shared slots so any move touching an FP/SIMD-connected slot stays in the FP/SIMD partition. */
export function xaAirRaParcopyExpand(rem: unknown, fpLocs: unknown, fpSimdAcc: unknown, gprAcc: unknown, changed: unknown): unknown {
  if ((rem === null)) {
    if (al_truthy(changed)) {
      return xaAirRaParcopyExpand(reverse(gprAcc), fpLocs, fpSimdAcc, null, null);
    } else {
      return [reverse(gprAcc), reverse(fpSimdAcc)];
    }
  } else {
    const p = head(rem);
    const d = head(p);
    const s = tail(p);
    if ((fpLocs.has(d) || fpLocs.has(s))) {
      return xaAirRaParcopyExpand(tail(rem), mapPut(mapPut(fpLocs, d, true), s, true), cons(p, fpSimdAcc), gprAcc, true);
    } else {
      return xaAirRaParcopyExpand(tail(rem), fpLocs, fpSimdAcc, cons(p, gprAcc), changed);
    }
  }
}

/** Partition GPR vs unified FP/SIMD moves (with transitive slot-closure so shared raw-slots stay together) */
export function xaAirRaParcopyPartition(copies: unknown): unknown {
  const seeded = xaAirRaParcopySeed(copies, new Map(), null, null);
  return xaAirRaParcopyExpand(nth(2n, seeded), nth(0n, seeded), nth(1n, seeded), null, null);
}

/** Counts how many pending parallel copies still read each source location to find safe overwrite targets. */
export function xaAirRaParcopySrcCounts(rem: unknown, counts: unknown): unknown {
  if ((rem === null)) {
    return counts;
  } else {
    const s = tail(head(rem));
    const c0 = counts.get(s);
    const c = ((c0 === null) ? 0n : c0);
    return xaAirRaParcopySrcCounts(tail(rem), mapPut(counts, s, al_wrap((c + 1n))));
  }
}

/** Finds a pending copy whose destination has zero remaining readers so it can be emitted without clobbering live inputs. */
export function xaAirRaParcopyFindReady(rem: unknown, counts: unknown, prevRev: unknown): unknown {
  if ((rem === null)) {
    return null;
  } else {
    const p = head(rem);
    const d = head(p);
    const c0 = counts.get(d);
    const c = ((c0 === null) ? 0n : c0);
    if ((c === 0n)) {
      return cons(p, xaRevPrepend(prevRev, tail(rem)));
    } else {
      return xaAirRaParcopyFindReady(tail(rem), counts, cons(p, prevRev));
    }
  }
}

/** Picks a slot-targeted copy within a cycle so x86-64 can break memory cycles via `scratch-slot` instead of starving `r11`. */
export function xaAirRaParcopyFindSlotPair(rem: unknown): unknown {
  if ((rem === null)) {
    return null;
  } else if (al_truthy(xaAirRaParcopySlotP(head(head(rem))))) {
    return head(rem);
  } else {
    return xaAirRaParcopyFindSlotPair(tail(rem));
  }
}

/** Redirects all pending copies reading `old-src` to read from the cycle-break temporary `new-src`. */
export function xaAirRaParcopyRewriteSrc(rem: unknown, oldSrc: unknown, newSrc: unknown, acc: unknown): unknown {
  if ((rem === null)) {
    return reverse(acc);
  } else {
    const p = head(rem);
    if (al_equal(tail(p), oldSrc)) {
      return xaAirRaParcopyRewriteSrc(tail(rem), oldSrc, newSrc, cons(cons(head(p), newSrc), acc));
    } else {
      return xaAirRaParcopyRewriteSrc(tail(rem), oldSrc, newSrc, cons(p, acc));
    }
  }
}

/** Emit move lowering mem-to-mem via `mem-tmp` (never emitting mem-to-mem directly!) */
export function xaAirRaParcopyEmitMov(dst: unknown, src: unknown, memTmp: unknown, acc: unknown): unknown {
  if ((al_truthy(xaAirRaParcopySlotP(dst)) && al_truthy(xaAirRaParcopySlotP(src)))) {
    return cons([sym("mov"), dst, memTmp], cons([sym("mov"), memTmp, src], acc));
  } else {
    return cons([sym("mov"), dst, src], acc);
  }
}

/** Decrements the remaining-reader count for `src` in `counts` after emitting a ready copy. */
export function xaAirRaParcopyDecCount(counts: unknown, src: unknown): unknown {
  const c0 = counts.get(src);
  if (((c0 === null) || (c0 <= 1n))) {
    return mapDel(counts, src);
  } else {
    return mapPut(counts, src, al_wrap((c0 - 1n)));
  }
}

/**
 * Sequentializes a register-class copy partition by emitting ready moves (updating `counts` incrementally) and
 * breaking remaining cycles with bounded steps.
 */
export function xaAirRaParcopyLoop(rem: unknown, counts: unknown, cycleTmp: unknown, memTmp: unknown, slotCycleTmp: unknown, steps: unknown, maxSteps: unknown, acc: unknown): unknown {
  if ((rem === null)) {
    return reverse(acc);
  } else if ((steps >= maxSteps)) {
    return [sym("err"), "parcopy iteration cap exceeded"];
  } else {
    const ready = xaAirRaParcopyFindReady(rem, counts, null);
    if ((!(ready === null))) {
      const p = head(ready);
      const nrem = tail(ready);
      const ncounts = xaAirRaParcopyDecCount(counts, tail(p));
      return xaAirRaParcopyLoop(nrem, ncounts, cycleTmp, memTmp, slotCycleTmp, al_wrap((steps + 1n)), maxSteps, xaAirRaParcopyEmitMov(head(p), tail(p), memTmp, acc));
    } else {
      const slotP = xaAirRaParcopyFindSlotPair(rem);
      const useSlotBreak = (al_bool((!(slotP === null))) && al_bool((!(slotCycleTmp === null))));
      const p0 = (al_truthy(useSlotBreak) ? slotP : head(rem));
      const d0 = head(p0);
      const ctmp = (al_truthy(useSlotBreak) ? slotCycleTmp : cycleTmp);
      const nrem = xaAirRaParcopyRewriteSrc(rem, d0, ctmp, null);
      const acc1 = xaAirRaParcopyEmitMov(ctmp, d0, memTmp, acc);
      return xaAirRaParcopyLoop(nrem, xaAirRaParcopySrcCounts(nrem, new Map()), cycleTmp, memTmp, slotCycleTmp, al_wrap((steps + 1n)), maxSteps, acc1);
    }
  }
}

/** Runs the parallel-copy scheduler on one non-empty class partition with a `4*(N+1)` step bound. */
export function xaAirRaParcopyRunPart(part: unknown, cycleTmp: unknown, memTmp: unknown, slotCycleTmp: unknown): unknown {
  if ((part === null)) {
    return null;
  } else {
    return xaAirRaParcopyLoop(part, xaAirRaParcopySrcCounts(part, new Map()), cycleTmp, memTmp, slotCycleTmp, 0n, al_wrap((4n * al_wrap((1n + xaListLen(part))))), null);
  }
}

/** Top-level parallel-copy resolver validating inputs, partitioning GPR vs FP/SIMD copies, and emitting mem-to-mem-free moves. */
export function xaAirRaResolveParcopy(copies: unknown, tmpReg: unknown): unknown {
  if ((copies === null)) {
    return null;
  } else if ((tail(copies) === null)) {
    const p = head(copies);
    const d = head(p);
    const s = tail(p);
    if ((al_equal(d, tmpReg) || al_equal(s, tmpReg))) {
      return [sym("err"), ("parcopy tmp-reg conflict: " + formatSexp(tmpReg))];
    } else if (al_equal(d, s)) {
      return null;
    } else if ((al_truthy(xaAirRaParcopySlotP(d)) && al_truthy(xaAirRaParcopySlotP(s)))) {
      const memTmp = ((al_truthy(xaAirRaParcopyFpSimdP(d)) || al_truthy(xaAirRaParcopyFpSimdP(s))) ? ((al_truthy(xaAirRaParcopySimdLocP(d)) || al_truthy(xaAirRaParcopySimdLocP(s))) ? [sym("simd-tmp2")] : [sym("fp-tmp2")]) : (al_equal(tmpReg, "x16") ? "x17" : tmpReg));
      return [[sym("mov"), memTmp, s], [sym("mov"), d, memTmp]];
    } else {
      return [[sym("mov"), d, s]];
    }
  } else {
    const verr = xaAirRaParcopyValidate(copies, tmpReg, new Map());
    if ((!(verr === null))) {
      return verr;
    } else {
      const filtered = xaAirRaParcopyFilterSelf(copies, null);
      if ((filtered === null)) {
        return null;
      } else {
        const parts = xaAirRaParcopyPartition(filtered);
        const gprPart = nth(0n, parts);
        const fpSimdPart = nth(1n, parts);
        const isA64 = al_equal(tmpReg, "x16");
        const gprMemTmp = (al_truthy(isA64) ? "x17" : tmpReg);
        const gprSlotTmp = (al_truthy(isA64) ? null : [sym("scratch-slot")]);
        const rGpr = xaAirRaParcopyRunPart(gprPart, tmpReg, gprMemTmp, gprSlotTmp);
        if ((pairp(rGpr) && al_eq(head(rGpr), sym("err")))) {
          return rGpr;
        } else {
          const hasYmm = xaAirRaParcopyHasYmmP(fpSimdPart);
          const hasSimd = xaAirRaParcopyHasSimdP(fpSimdPart);
          const fpCycleTmp = (al_truthy(hasYmm) ? [sym("ymm-tmp")] : (al_truthy(hasSimd) ? [sym("simd-tmp")] : [sym("fp-tmp")]));
          const fpMemTmp = (al_truthy(hasSimd) ? [sym("simd-tmp2")] : [sym("fp-tmp2")]);
          const rFpSimd = xaAirRaParcopyRunPart(fpSimdPart, fpCycleTmp, fpMemTmp, null);
          if ((pairp(rFpSimd) && al_eq(head(rFpSimd), sym("err")))) {
            return rFpSimd;
          } else {
            return xaAppendFast(rGpr, rFpSimd);
          }
        }
      }
    }
  }
}

/**
 * Result record:
 * (vec 'ra-result mode target-name loc-map loc-vec counted-p n-gc-slots
 *      saved-roots saved-rawsave saved-fpsave raw-bytes total-frame-bytes
 *      scrub-plan parcopies moves order ivinfo save-plan)
 * Accessor for the allocator mode (`'full` or `'fast`) recorded in an `ra-result`.
 */
export function xaAirRaResMode(r: unknown): unknown {
  return al_vec_ref(r, 1n);
}

/** Accessor for the target architecture name recorded in an `ra-result`. */
export function xaAirRaResTargetName(r: unknown): unknown {
  return al_vec_ref(r, 2n);
}

/** Accessor for the vreg-ID-to-location map (physical register or stack slot) in an `ra-result`. */
export function xaAirRaResLocMap(r: unknown): unknown {
  return al_vec_ref(r, 3n);
}

/** Accessor for the dense vreg-index-ordered location vector in an `ra-result`. */
export function xaAirRaResLocVec(r: unknown): unknown {
  return al_vec_ref(r, 4n);
}

/** Accessor for whether the function requires a GC-counted root frame. */
export function xaAirRaResCountedP(r: unknown): unknown {
  return al_vec_ref(r, 5n);
}

/** Accessor for the total number of GC root slots (saved roots plus GC spills and alignment padding). */
export function xaAirRaResNGcSlots(r: unknown): unknown {
  return al_vec_ref(r, 6n);
}

/** Accessor for callee-saved root registers (paired with GC slot indices when counted, bare names otherwise). */
export function xaAirRaResSavedRoots(r: unknown): unknown {
  return al_vec_ref(r, 7n);
}

/** Accessor for callee-saved raw GPRs that must be preserved in the raw frame area. */
export function xaAirRaResSavedRawsave(r: unknown): unknown {
  return al_vec_ref(r, 8n);
}

/** Accessor for callee-saved FP registers that must be preserved in the raw frame area. */
export function xaAirRaResSavedFpsave(r: unknown): unknown {
  return al_vec_ref(r, 9n);
}

/** Accessor for the aligned byte size of the non-GC raw spill and callee-save frame area. */
export function xaAirRaResRawBytes(r: unknown): unknown {
  return al_vec_ref(r, 10n);
}

/** Accessor for the aligned total stack frame size (GC header + GC slots + raw area). */
export function xaAirRaResTotalFrameBytes(r: unknown): unknown {
  return al_vec_ref(r, 11n);
}

/** Accessor for the per-`h.arena.exit` list of dead root locations to zero before releasing an arena. */
export function xaAirRaResScrubPlan(r: unknown): unknown {
  return al_vec_ref(r, 12n);
}

/** Accessor for the resolved per-edge sequentialized move lists for all CFG block arguments. */
export function xaAirRaResParcopies(r: unknown): unknown {
  return al_vec_ref(r, 13n);
}

/** Accessor for pre/post-instruction constraint fixup, reload, spill, and tied-copy move records. */
export function xaAirRaResMoves(r: unknown): unknown {
  return al_vec_ref(r, 14n);
}

/** Accessor for the RPO block order used to linearize and allocate the function. */
export function xaAirRaResOrder(r: unknown): unknown {
  return al_vec_ref(r, 15n);
}

/** Accessor for the `ra-ivinfo` interval and instruction metadata bundle. */
export function xaAirRaResIvinfo(r: unknown): unknown {
  return al_vec_ref(r, 16n);
}

/** Accessor for the cold-safepoint save plan `((pos (reg save-loc rk) ...) ...)` (ascending positions; nil if none). */
export function xaAirRaResSavePlan(r: unknown): unknown {
  if ((al_len(r) > 17n)) {
    return al_vec_ref(r, 17n);
  } else {
    return null;
  }
}

/** Returns true if a location is a GC-traced stack slot `(gc-slot idx)`. */
export function xaAirRaGcSlotP(loc: unknown): unknown {
  return (pairp(loc) && al_eq(head(loc), sym("gc-slot")));
}

/** Returns true if a location is an untraced raw stack slot `(raw-slot idx)`. */
export function xaAirRaRawSlotP(loc: unknown): unknown {
  return (pairp(loc) && al_eq(head(loc), sym("raw-slot")));
}

/** Returns true if a location is either a GC stack slot or a raw stack slot. */
export function xaAirRaAnySlotP(loc: unknown): unknown {
  return al_or(xaAirRaGcSlotP(loc), () => xaAirRaRawSlotP(loc));
}

/**
 * Flag-liveness checks:
 * pre-inst moves (reload, fixup-in, tied-copy) at ipos: fstart < ipos <= fend
 * post-inst moves (spill, fixup-out) at dpos: fstart < dpos < fend
 */
export function xaAirRaInFlagPreP(pos: unknown, flagRanges: unknown): unknown {
  if ((flagRanges === null)) {
    return null;
  } else if (al_truthy((() => {
  const fr = head(flagRanges);
  return (al_bool((head(fr) < pos)) && al_bool((pos <= tail(fr))));
})())) {
    return true;
  } else {
    return xaAirRaInFlagPreP(pos, tail(flagRanges));
  }
}

/** Checks via linear scan whether a post-instruction move at `pos` lies strictly inside any live condition-flag range. */
export function xaAirRaInFlagPostP(pos: unknown, flagRanges: unknown): unknown {
  if ((flagRanges === null)) {
    return null;
  } else if (al_truthy((() => {
  const fr = head(flagRanges);
  return (al_bool((head(fr) < pos)) && al_bool((pos < tail(fr))));
})())) {
    return true;
  } else {
    return xaAirRaInFlagPostP(pos, tail(flagRanges));
  }
}

/** Advances a sorted flag-range cursor past ranges that ended strictly before `pos` for amortized-O(1) queries. */
export function xaAirRaAdvanceFr(pos: unknown, frs: unknown): unknown {
  if ((pairp(frs) && (tail(head(frs)) < pos))) {
    return xaAirRaAdvanceFr(pos, tail(frs));
  } else {
    return frs;
  }
}

/** Fast sorted-cursor flag-liveness test (`fstart < pos <= fend`) for pre-instruction moves. */
export function xaAirRaInFlagPreSortedP(pos: unknown, frs: unknown): unknown {
  if ((frs === null)) {
    return null;
  } else {
    const fr = head(frs);
    if ((head(fr) >= pos)) {
      return null;
    } else if ((pos <= tail(fr))) {
      return true;
    } else {
      return xaAirRaInFlagPreSortedP(pos, tail(frs));
    }
  }
}

/** Fast sorted-cursor flag-liveness test (`fstart < pos < fend`) for post-instruction moves. */
export function xaAirRaInFlagPostSortedP(pos: unknown, frs: unknown): unknown {
  if ((frs === null)) {
    return null;
  } else {
    const fr = head(frs);
    if ((head(fr) >= pos)) {
      return null;
    } else if ((pos < tail(fr))) {
      return true;
    } else {
      return xaAirRaInFlagPostSortedP(pos, tail(frs));
    }
  }
}

/**
 * Build compact clobber structure: (vec target call-sp-vec explicit-clob-map exp-pos-mask-m all-caller-mask any-clob-mask)
 * Calls and default safepoints (safepoints without explicit clobbers) share one sorted vector
 * for all scratch+fp regs instead of duplicating & sorting 24+ times per function.
 */
export function xaAirRaClobAddRegs(regs: unknown, pos: unknown, cmap: unknown): unknown {
  if ((regs === null)) {
    return cmap;
  } else {
    const r = head(regs);
    const cur = cmap.get(r);
    return xaAirRaClobAddRegs(tail(regs), pos, mapPut(cmap, r, cons(pos, cur)));
  }
}

/** Computes the 60-bit register bitmask for an explicit clobber register list using the target's `reg-bits` map. */
export function xaAirRaClobRegsMask(regs: unknown, rbits: unknown, acc: unknown): unknown {
  if ((regs === null)) {
    return acc;
  } else {
    const b = rbits.get(head(regs));
    return xaAirRaClobRegsMask(tail(regs), rbits, ((b === null) ? acc : (acc | b)));
  }
}

/** Records instruction-specific clobber lists, per-position clobber bitmasks, union explicit mask, and tracks which positions supplied explicit clobbers. */
export function xaAirRaClobAddExplicit(clobList: unknown, tgtAll: unknown, allPtr: unknown, allPos: unknown, cmap: unknown, posM: unknown, rbits: unknown, maskM: unknown, uMask: unknown): unknown {
  if ((clobList === null)) {
    return [cmap, posM, reverse(allPos), maskM, uMask];
  } else {
    const it = head(clobList);
    const pos = head(it);
    const regs = tail(it);
    if (((!(allPtr === null)) && al_eq(regs, allPtr))) {
      return xaAirRaClobAddExplicit(tail(clobList), tgtAll, allPtr, cons(pos, allPos), cmap, mapPut(posM, pos, true), rbits, maskM, uMask);
    } else if (al_equal(regs, tgtAll)) {
      return xaAirRaClobAddExplicit(tail(clobList), tgtAll, regs, cons(pos, allPos), cmap, mapPut(posM, pos, true), rbits, maskM, uMask);
    } else {
      const rm = xaAirRaClobRegsMask(regs, rbits, 0n);
      const prevM = maskM.get(pos);
      const mm1 = ((rm === 0n) ? maskM : mapPut(maskM, pos, ((prevM === null) ? rm : (prevM | rm))));
      return xaAirRaClobAddExplicit(tail(clobList), tgtAll, allPtr, allPos, xaAirRaClobAddRegs(regs, pos, cmap), mapPut(posM, pos, true), rbits, mm1, (uMask | rm));
    }
  }
}

/** Applies default caller-saved clobbers at safepoints that did not declare an explicit clobber list. */
export function xaAirRaClobFilterSps(sps: unknown, explicitPosM: unknown, acc: unknown): unknown {
  if ((sps === null)) {
    return reverse(acc);
  } else {
    const p = head(sps);
    if (explicitPosM.has(p)) {
      return xaAirRaClobFilterSps(tail(sps), explicitPosM, acc);
    } else {
      return xaAirRaClobFilterSps(tail(sps), explicitPosM, cons(p, acc));
    }
  }
}

export function xaAirRaStrictAscLoop(xs: unknown, prev: unknown): unknown {
  if ((xs === null)) {
    return true;
  } else if ((head(xs) <= prev)) {
    return null;
  } else {
    return xaAirRaStrictAscLoop(tail(xs), head(xs));
  }
}

export function xaAirRaEnsureIset(xs: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else if ((tail(xs) === null)) {
    return xs;
  } else if (al_truthy(xaAirRaStrictAscLoop(tail(xs), head(xs)))) {
    return xs;
  } else {
    return xaAirRaIsetFromList(xs);
  }
}

/** Sorts, deduplicates, and converts each register's clobber positions into a binary-searchable vector. */
export function xaAirRaClobFinalizeRegs(regs: unknown, cmap: unknown, out: unknown): unknown {
  if ((regs === null)) {
    return out;
  } else {
    const r = head(regs);
    const h = cmap.get(r);
    if ((h === null)) {
      return xaAirRaClobFinalizeRegs(tail(regs), cmap, out);
    } else {
      const sorted = xaAirRaIsetFromList(h);
      return xaAirRaClobFinalizeRegs(tail(regs), cmap, mapPut(out, r, xaAirListToVec(sorted)));
    }
  }
}

/** Builds the per-physical-register sorted clobber position table and per-position 60-bit clobber masks from calls, safepoints, and explicit clobbers. */
export function xaAirRaBuildClobMap(target: unknown, safepoints: unknown, calls: unknown, clobList: unknown): unknown {
  const hasExp = al_bool((!(clobList === null)));
  const tgtAll = xaAirRaTgtAllCaller(target);
  const rbits = xaAirRaTgtRegBits(target);
  const er = (al_truthy(hasExp) ? xaAirRaClobAddExplicit(clobList, tgtAll, null, null, new Map(), new Map(), rbits, new Map(), 0n) : [new Map(), new Map(), null, new Map(), 0n]);
  const expRaw = nth(0n, er);
  const expPosM = nth(1n, er);
  const allPos = nth(2n, er);
  const expMaskM = nth(3n, er);
  const expUMask = nth(4n, er);
  const defSps = (al_truthy(hasExp) ? xaAirRaClobFilterSps(safepoints, expPosM, null) : safepoints);
  const csp0 = xaAirRaIsetUnion(xaAirRaEnsureIset(calls), xaAirRaEnsureIset(defSps));
  const cspList = ((allPos === null) ? csp0 : xaAirRaIsetUnion(csp0, xaAirRaEnsureIset(allPos)));
  const cspVec = ((cspList === null) ? null : xaAirListToVec(cspList));
  const expOut = ((al_len(expRaw) === 0n) ? new Map() : xaAirRaClobFinalizeRegs(mapKeys(expRaw), expRaw, new Map()));
  const allMask = xaAirRaTgtAllCallerMask(target);
  const anyMask = (((cspVec === null) ? 0n : allMask) | expUMask);
  return [target, cspVec, expOut, expMaskM, allMask, anyMask];
}

/** Tests via binary search whether physical register `preg` is clobbered strictly inside live interval `(s, e)`. */
export function xaAirRaRegClobberedP(preg: unknown, s: unknown, e: unknown, clobMap: unknown): unknown {
  if ((s < 0n)) {
    return null;
  } else {
    const tgt = al_vec_ref(clobMap, 0n);
    const cspV = al_vec_ref(clobMap, 1n);
    const expM = al_vec_ref(clobMap, 2n);
    if (((!(cspV === null)) && (al_truthy(xaAirRaTgtIsScratchP(tgt, preg)) || al_truthy(xaAirRaTgtIsFpP(tgt, preg))) && al_truthy(xaAirRaVecAnyBetweenP(cspV, s, e)))) {
      return true;
    } else if ((al_len(expM) === 0n)) {
      return null;
    } else {
      const v = expM.get(preg);
      if ((v === null)) {
        return null;
      } else {
        return xaAirRaVecAnyBetweenP(v, s, e);
      }
    }
  }
}

/**
 * Walks crossed positions `ps`: a call or default safepoint (in `csp-v`) clobbers every scratch/FP register (`all-p`),
 * an explicit clobber list only the registers indexed in `ev`.
 */
export function xaAirRaRegClobberedAtLoop(ps: unknown, allP: unknown, cspV: unknown, ev: unknown): unknown {
  if ((ps === null)) {
    return null;
  } else if ((al_truthy(allP) && al_truthy(xaAirRaVecHasP(cspV, head(ps))))) {
    return true;
  } else if (((!(ev === null)) && al_truthy(xaAirRaVecHasP(ev, head(ps))))) {
    return true;
  } else {
    return xaAirRaRegClobberedAtLoop(tail(ps), allP, cspV, ev);
  }
}

/** True when physical register `preg` is clobbered at any of the positions in `ps`. */
export function xaAirRaRegClobberedAtP(preg: unknown, ps: unknown, clobMap: unknown): unknown {
  if ((ps === null)) {
    return null;
  } else {
    const tgt = al_vec_ref(clobMap, 0n);
    const cspV = al_vec_ref(clobMap, 1n);
    const expM = al_vec_ref(clobMap, 2n);
    const allP = ((!(cspV === null)) ? al_or(xaAirRaTgtIsScratchP(tgt, preg), () => xaAirRaTgtIsFpP(tgt, preg)) : null);
    return xaAirRaRegClobberedAtLoop(ps, allP, cspV, ((al_len(expM) === 0n) ? null : expM.get(preg)));
  }
}

/**
 * True when `preg` is clobbered by an instruction interval `iv` is live across: its hole-aware crossed positions when
 * known, else any clobber strictly inside its linear span.
 */
export function xaAirRaIvClobberedP(preg: unknown, iv: unknown, clobMap: unknown): unknown {
  const xp = xaAirRaIvXp(iv);
  if (al_eq(xp, sym("span"))) {
    return xaAirRaRegClobberedP(preg, xaAirRaIvStart(iv), xaAirRaIvEnd(iv), clobMap);
  } else {
    return xaAirRaRegClobberedAtP(preg, xp, clobMap);
  }
}

/**
 * Accumulates the 60-bit mask of all registers clobbered across crossed positions `ps` with early exit once every
 * relevant candidate register is already covered.
 */
export function xaAirRaXpClobMaskLoop(ps: unknown, cspV: unknown, expMaskM: unknown, hasExp: unknown, allMask: unknown, stopMask: unknown, acc: unknown): unknown {
  if ((ps === null)) {
    return acc;
  } else if (((!(stopMask === 0n)) && ((acc & stopMask) === stopMask))) {
    return acc;
  } else {
    const p = head(ps);
    const m1 = (((!(cspV === null)) && (!((acc & allMask) === allMask)) && al_truthy(xaAirRaVecHasP(cspV, p))) ? (acc | allMask) : acc);
    const em = (al_truthy(hasExp) ? expMaskM.get(p) : null);
    const m2 = ((em === null) ? m1 : (m1 | em));
    return xaAirRaXpClobMaskLoop(tail(ps), cspV, expMaskM, hasExp, allMask, stopMask, m2);
  }
}

/**
 * Computes the 60-bit clobber bitmask for `iv` restricted to `cand-mask` (`0` immediately when no clobber in the
 * function can intersect `cand-mask`, `-1` sentinel for span-only intervals or targets with `> 60` allocatable regs).
 */
export function xaAirRaIvClobMask(iv: unknown, candMask: bigint, clobMap: unknown): unknown {
  if ((!(al_truthy(xaAirRaTgtBitmaskOkP(al_vec_ref(clobMap, 0n)))))) {
    return -1n;
  } else {
    const anyMask = al_vec_ref(clobMap, 5n);
    if (((anyMask & candMask) === 0n)) {
      return 0n;
    } else {
      const xp = xaAirRaIvXp(iv);
      if ((xp === null)) {
        return 0n;
      } else if (al_eq(xp, sym("span"))) {
        return -1n;
      } else {
        const cspV = al_vec_ref(clobMap, 1n);
        const expMaskM = al_vec_ref(clobMap, 3n);
        const allMask = al_vec_ref(clobMap, 4n);
        return xaAirRaXpClobMaskLoop(xp, cspV, expMaskM, al_bool((al_len(expMaskM) > 0n)), allMask, (anyMask & candMask), 0n);
      }
    }
  }
}

/** O(1) bitmask membership test checking whether physical register `r` is in bitmask `mask`. */
export function xaAirRaRegInMaskP(r: unknown, mask: bigint, rbits: unknown): boolean {
  if ((mask === 0n)) {
    return null;
  } else {
    const b = rbits.get(r);
    return (al_bool((!(b === null))) && al_bool((!((mask & b) === 0n))));
  }
}

/** Candidate membership test using O(1) 60-bit bitmask when `bm-ok` holds, falling back to `cands` list scan otherwise. */
export function xaAirRaRegInCandsP(r: unknown, cands: unknown, candMask: bigint, rbits: unknown, bmOk: boolean): boolean {
  if (al_truthy(bmOk)) {
    return xaAirRaRegInMaskP(r, candMask, rbits);
  } else {
    return xaAirRaInListP(r, cands);
  }
}

/** O(1) bitmask clobber check with automatic fallback to `xa-air-ra-iv-clobbered-p` for span-only intervals. */
export function xaAirRaRegClobFastP(r: unknown, iv: unknown, cmask: bigint, rbits: unknown, clobMap: unknown): boolean {
  if ((cmask === 0n)) {
    return null;
  } else if ((cmask > 0n)) {
    return xaAirRaRegInMaskP(r, cmask, rbits);
  } else {
    return xaAirRaIvClobberedP(r, iv, clobMap);
  }
}

/** Allowed candidate register list and 60-bit bitmask `(cands . mask)` for an interval (zero list concatenation). */
export function xaAirRaCandRegsAndMaskOpt(iv: unknown, target: unknown, allowRawRootP: unknown): unknown {
  if (al_truthy(xaAirRaIvMustSpill(iv))) {
    return cons(null, 0n);
  } else {
    const rk = xaAirRaRepKind(xaAirRaIvRep(iv));
    const protectedP = al_or(xaAirRaIvCrossesSp(iv), () => xaAirRaIvCrossesCall(iv));
    if (al_eq(rk, sym("val"))) {
      if (al_truthy(protectedP)) {
        return cons(xaAirRaTgtRoot(target), al_vec_ref(target, 25n));
      } else {
        return cons(xaAirRaTgtValUnprot(target), al_vec_ref(target, 26n));
      }
    } else if (al_eq(rk, sym("raw-int"))) {
      if (al_truthy(protectedP)) {
        if (al_truthy(allowRawRootP)) {
          return cons(xaAirRaTgtRawProtRoot(target), al_vec_ref(target, 29n));
        } else {
          return cons(xaAirRaTgtRawsave(target), al_vec_ref(target, 27n));
        }
      } else if (al_truthy(allowRawRootP)) {
        return cons(xaAirRaTgtRawUnprotRoot(target), al_vec_ref(target, 30n));
      } else {
        return cons(xaAirRaTgtRawUnprot(target), al_vec_ref(target, 28n));
      }
    } else if (al_eq(rk, sym("fp"))) {
      if (al_truthy(protectedP)) {
        return cons(xaAirRaTgtFpsave(target), al_vec_ref(target, 31n));
      } else {
        return cons(xaAirRaTgtFpUnprot(target), al_vec_ref(target, 32n));
      }
    } else if (al_eq(rk, sym("simd"))) {
      if (al_truthy(protectedP)) {
        return cons(null, 0n);
      } else {
        return cons(xaAirRaTgtFp(target), al_vec_ref(target, 33n));
      }
    } else {
      return cons(null, 0n);
    }
  }
}

/**
 * Allowed candidate register list for an interval (never pinned, never reserved)
 * Raw values crossing EITHER safepoint OR call cannot live in scratch / fp!
 * When allow-raw-root-p is true (zero safepoints & max-stage==0 guaranteed),
 * tgt-root (rbx/r14/r15 on x64) are saved/restored in raw area and unlocked for raw-int/ptr.
 */
export function xaAirRaCandRegsOpt(iv: unknown, target: unknown, allowRawRootP: unknown): unknown {
  return head(xaAirRaCandRegsAndMaskOpt(iv, target, allowRawRootP));
}

/** Returns candidate registers for an interval under default policy (root registers withheld from raw ints). */
export function xaAirRaCandRegs(iv: unknown, target: unknown): unknown {
  return xaAirRaCandRegsOpt(iv, target, null);
}

/** Returns true if physical register `preg` has no active interval overlapping start position `s`. */
export function xaAirRaRegFreeAtP(preg: unknown, s: unknown, activeRegs: unknown): unknown {
  const info = activeRegs.get(preg);
  if ((info === null)) {
    return true;
  } else {
    return al_bool((head(info) < s));
  }
}

/** Selects the first candidate register that is both free at `s` and unclobbered under bitmask `cmask`. */
export function xaAirRaPickFreeRegFast(cands: unknown, iv: unknown, s: unknown, activeRegs: unknown, cmask: unknown, rbits: unknown, clobMap: unknown): unknown {
  if ((cands === null)) {
    return null;
  } else {
    const r = head(cands);
    if ((al_truthy(xaAirRaRegFreeAtP(r, s, activeRegs)) && (!(al_truthy(xaAirRaRegClobFastP(r, iv, cmask, rbits, clobMap)))))) {
      return r;
    } else {
      return xaAirRaPickFreeRegFast(tail(cands), iv, s, activeRegs, cmask, rbits, clobMap);
    }
  }
}

/** Selects the first candidate register that is both free at `s` and unclobbered wherever `iv` is live across. */
export function xaAirRaPickFreeReg(cands: unknown, iv: unknown, s: unknown, activeRegs: unknown, clobMap: unknown): unknown {
  if ((cands === null)) {
    return null;
  } else {
    const r = head(cands);
    if ((al_truthy(xaAirRaRegFreeAtP(r, s, activeRegs)) && (!(al_truthy(xaAirRaIvClobberedP(r, iv, clobMap)))))) {
      return r;
    } else {
      return xaAirRaPickFreeReg(tail(cands), iv, s, activeRegs, clobMap);
    }
  }
}

/** Moves stack slots whose active intervals ended strictly before `s` from the active min-heap to the free-slot heap. */
export function xaAirRaExpireSlots(actHeap: unknown, freeHeap: unknown, s: unknown): unknown {
  if (((actHeap === null) || (xaAirRaHeapMinKey(actHeap) >= s))) {
    return cons(actHeap, freeHeap);
  } else {
    const slot = xaAirRaHeapMinVal(actHeap);
    return xaAirRaExpireSlots(xaAirRaHeapPop(actHeap), xaAirRaHeapPush(freeHeap, slot, slot), s);
  }
}

/** Allocates the lowest-indexed recycled stack slot available at `s`, or allocates a fresh slot index. */
export function xaAirRaAllocSlot(actHeap: unknown, freeHeap: unknown, nextIdx: unknown, s: unknown, e: unknown): unknown {
  const exp = xaAirRaExpireSlots(actHeap, freeHeap, s);
  const act1 = head(exp);
  const free1 = tail(exp);
  if ((!(free1 === null))) {
    const slot = xaAirRaHeapMinVal(free1);
    const free2 = xaAirRaHeapPop(free1);
    const act2 = xaAirRaHeapPush(act1, e, slot);
    return [slot, act2, free2, nextIdx];
  } else {
    const act2 = xaAirRaHeapPush(act1, e, nextIdx);
    return [nextIdx, act2, free1, al_wrap((nextIdx + 1n))];
  }
}

/**
 * State for linear scan:
 * (vec loc-map active-regs gc-act gc-free gc-next raw-act raw-free raw-next raw-sizes weight-m)
 * Note: 16-byte SIMD raw slots are tracked separately in raw-sizes (sz=16) vs scalar (sz=8),
 * and we never share a 16-byte raw slot with an 8-byte slot unless sized >= 16; slot 9 holds lazy `weight-m`.
 * Assigns a GC or raw spill slot (tracking 16-byte SIMD slot sizes) to an interval in the linear-scan state.
 */
export function xaAirRaLsSpillIv(iv: unknown, allowGcP: unknown, st: unknown): unknown {
  const vid = xaAirRaIvVid(iv);
  const rk = xaAirRaRepKind(xaAirRaIvRep(iv));
  const s = xaAirRaIvStart(iv);
  const e = xaAirRaIvEnd(iv);
  const locMap = al_vec_ref(st, 0n);
  const activeRegs = al_vec_ref(st, 1n);
  const gcAct = al_vec_ref(st, 2n);
  const gcFree = al_vec_ref(st, 3n);
  const gcNext = al_vec_ref(st, 4n);
  const rawAct = al_vec_ref(st, 5n);
  const rawFree = al_vec_ref(st, 6n);
  const rawNext = al_vec_ref(st, 7n);
  const rawSizes = al_vec_ref(st, 8n);
  const wm = al_vec_ref(st, 9n);
  if ((al_truthy(allowGcP) && al_eq(rk, sym("val")))) {
    const ar = xaAirRaAllocSlot(gcAct, gcFree, gcNext, s, e);
    const slot = nth(0n, ar);
    const loc = [sym("gc-slot"), slot];
    return [mapPut(locMap, vid, loc), activeRegs, nth(1n, ar), nth(2n, ar), nth(3n, ar), rawAct, rawFree, rawNext, rawSizes, wm];
  } else {
    const ar = xaAirRaAllocSlot(rawAct, rawFree, rawNext, s, e);
    const slot = nth(0n, ar);
    const loc = [sym("raw-slot"), slot];
    const sz = (al_eq(rk, sym("simd")) ? 16n : 8n);
    const prevSz0 = rawSizes.get(slot);
    const prevSz = ((prevSz0 === null) ? 0n : prevSz0);
    const rs1 = ((sz > prevSz) ? mapPut(rawSizes, slot, sz) : rawSizes);
    return [mapPut(locMap, vid, loc), activeRegs, gcAct, gcFree, gcNext, nth(1n, ar), nth(2n, ar), nth(3n, ar), rs1, wm];
  }
}

/** Evicts the non-fixed interval currently holding `preg` to a fresh spill slot and assigns `preg` to `iv`. */
export function xaAirRaLsEvictAndTake(iv: unknown, preg: unknown, allowGcP: unknown, st: unknown): unknown {
  const vid = xaAirRaIvVid(iv);
  const e = xaAirRaIvEnd(iv);
  const locMap = al_vec_ref(st, 0n);
  const activeRegs = al_vec_ref(st, 1n);
  const gcAct = al_vec_ref(st, 2n);
  const gcFree = al_vec_ref(st, 3n);
  const gcNext = al_vec_ref(st, 4n);
  const rawAct = al_vec_ref(st, 5n);
  const rawFree = al_vec_ref(st, 6n);
  const rawNext = al_vec_ref(st, 7n);
  const rawSizes = al_vec_ref(st, 8n);
  const wm = al_vec_ref(st, 9n);
  const ah = activeRegs.get(preg);
  const otherEnd = head(ah);
  const otherIv = tail(ah);
  const otherVid = xaAirRaIvVid(otherIv);
  const otherRk = xaAirRaRepKind(xaAirRaIvRep(otherIv));
  if (al_equal(xaAirRaIvFixed(otherIv), preg)) {
    return null;
  } else if (al_truthy(xaAirRaAdjHeldP(otherIv, preg, xaAirRaIvStart(iv), locMap))) {
    return null;
  } else if ((al_truthy(allowGcP) && al_eq(otherRk, sym("val")))) {
    const slot = gcNext;
    const oloc = [sym("gc-slot"), slot];
    const gcAct1 = xaAirRaHeapPush(gcAct, otherEnd, slot);
    const lm1 = mapPut(mapPut(locMap, vid, preg), otherVid, oloc);
    const ar1 = mapPut(activeRegs, preg, cons(e, iv));
    return [lm1, ar1, gcAct1, gcFree, al_wrap((gcNext + 1n)), rawAct, rawFree, rawNext, rawSizes, wm];
  } else {
    const slot = rawNext;
    const oloc = [sym("raw-slot"), slot];
    const sz = (al_eq(otherRk, sym("simd")) ? 16n : 8n);
    const rs1 = mapPut(rawSizes, slot, sz);
    const rawAct1 = xaAirRaHeapPush(rawAct, otherEnd, slot);
    const lm1 = mapPut(mapPut(locMap, vid, preg), otherVid, oloc);
    const ar1 = mapPut(activeRegs, preg, cons(e, iv));
    return [lm1, ar1, gcAct, gcFree, gcNext, rawAct1, rawFree, al_wrap((rawNext + 1n)), rs1, wm];
  }
}

/** Builds a map from block ID to RPO position index for back-edge detection. */
export function xaAirRaOrdPosLoop(ord: unknown, idx: unknown, m: unknown): unknown {
  if ((ord === null)) {
    return m;
  } else {
    return xaAirRaOrdPosLoop(tail(ord), al_wrap((idx + 1n)), mapPut(m, head(ord), idx));
  }
}

/** Appends backward CFG edges `(hdr-pos . latch-pos)` and marks loop-header block IDs for one block's successors. */
export function xaAirRaBeSuccsLoop(succs: unknown, srcPos: unknown, ordPos: unknown, beAcc: unknown, hdrM: unknown): unknown {
  if ((succs === null)) {
    return cons(beAcc, hdrM);
  } else {
    const sbid = head(succs);
    const spos = ordPos.get(sbid);
    if (((!(spos === null)) && (spos <= srcPos))) {
      return xaAirRaBeSuccsLoop(tail(succs), srcPos, ordPos, cons(cons(spos, srcPos), beAcc), mapPut(hdrM, sbid, true));
    } else {
      return xaAirRaBeSuccsLoop(tail(succs), srcPos, ordPos, beAcc, hdrM);
    }
  }
}

/** Collects all backward RPO index ranges `(lo . hi)` and loop-header block IDs across `order`. */
export function xaAirRaCollectBackedges(ord: unknown, blks: unknown, ordPos: unknown, beAcc: unknown, hdrM: unknown): unknown {
  if ((ord === null)) {
    return cons(beAcc, hdrM);
  } else {
    const bid = head(ord);
    const blk = al_vec_ref(blks, bid);
    const srcPos = ordPos.get(bid);
    const sr = xaAirRaBeSuccsLoop(xaAirRaMblkSuccs(blk), srcPos, ordPos, beAcc, hdrM);
    return xaAirRaCollectBackedges(tail(ord), blks, ordPos, head(sr), tail(sr));
  }
}

/** Counts enclosing back-edge spans containing RPO index `pos` (clamped at depth 2). */
export function xaAirRaLoopDepth(pos: unknown, backedges: unknown, depth: unknown): unknown {
  if (((backedges === null) || (depth >= 2n))) {
    return depth;
  } else {
    const be = head(backedges);
    if (((head(be) <= pos) && (pos <= tail(be)))) {
      return xaAirRaLoopDepth(pos, tail(backedges), al_wrap((depth + 1n)));
    } else {
      return xaAirRaLoopDepth(pos, tail(backedges), depth);
    }
  }
}

/** Adds `delta` to `vid`'s accumulated spill weight in `wm`. */
export function xaAirRaWAdd(vid: unknown, delta: unknown, wm: unknown): unknown {
  const cur = wm.get(vid);
  return mapPut(wm, vid, ((cur === null) ? delta : al_wrap((cur + delta))));
}

/** Adds `delta` spill weight for every operand vreg in `opnds`. */
export function xaAirRaWOpnds(opnds: unknown, delta: unknown, wm: unknown): unknown {
  if ((opnds === null)) {
    return wm;
  } else {
    return xaAirRaWOpnds(tail(opnds), delta, xaAirRaWAdd(xaAirRaOpndVid(head(opnds)), delta, wm));
  }
}

/** Adds `delta` spill weight for every vreg ID in `vids`. */
export function xaAirRaWVids(vids: unknown, delta: unknown, wm: unknown): unknown {
  if ((vids === null)) {
    return wm;
  } else {
    return xaAirRaWVids(tail(vids), delta, xaAirRaWAdd(head(vids), delta, wm));
  }
}

/** Adds `delta` spill weight for source and destination vregs of edge-copy pairs. */
export function xaAirRaWEcPairs(pairs: unknown, delta: unknown, wm: unknown): unknown {
  if ((pairs === null)) {
    return wm;
  } else {
    const p = head(pairs);
    return xaAirRaWEcPairs(tail(pairs), delta, xaAirRaWAdd(head(p), delta, xaAirRaWAdd(tail(p), delta, wm)));
  }
}

/** Adds `delta` spill weight across all outgoing edge copies of a block. */
export function xaAirRaWEcs(ecs: unknown, delta: unknown, wm: unknown): unknown {
  if ((ecs === null)) {
    return wm;
  } else {
    return xaAirRaWEcs(tail(ecs), delta, xaAirRaWEcPairs(nth(1n, head(ecs)), delta, wm));
  }
}

/** Accumulates per-vreg spill weights across one block's MIR instructions. */
export function xaAirRaWInsts(minsts: unknown, i: unknown, n: unknown, bw: unknown, wm: unknown): unknown {
  if ((i >= n)) {
    return wm;
  } else {
    const mi = al_vec_ref(minsts, i);
    const __th_1 = wm;
    const __th_2 = xaAirRaWOpnds(xaAirRaMinstUses(mi), bw, __th_1);
    const __th_3 = xaAirRaWOpnds(xaAirRaMinstDefs(mi), bw, __th_2);
    return xaAirRaWInsts(minsts, al_wrap((i + 1n)), n, bw, __th_3);
  }
}

/** Accumulates loop-depth-weighted spill costs for all vregs across `order`. */
export function xaAirRaWBlks(ord: unknown, blks: unknown, ordPos: unknown, backedges: unknown, hdrM: unknown, wm: unknown): unknown {
  if ((ord === null)) {
    return wm;
  } else {
    const bid = head(ord);
    const blk = al_vec_ref(blks, bid);
    const pos = ordPos.get(bid);
    const bw = (al_truthy(xaAirRaMblkColdP(blk)) ? 1n : ((backedges === null) ? 8n : (() => {
  const d = xaAirRaLoopDepth(pos, backedges, 0n);
  if ((d === 0n)) {
    return 8n;
  } else if ((d === 1n)) {
    return 128n;
  } else {
    return 2048n;
  }
})()));
    const params = xaAirRaMblkParams(blk);
    const wm0 = ((pairp(params) && hdrM.has(bid)) ? xaAirRaWVids(params, al_wrap((2n * bw)), wm) : xaAirRaWVids(params, bw, wm));
    const minsts = xaAirRaMblkMinsts(blk);
    const __th_1 = wm0;
    const __th_2 = xaAirRaWInsts(minsts, 0n, al_len(minsts), bw, __th_1);
    const __th_3 = xaAirRaWEcs(xaAirRaMblkEdgeCopies(blk), bw, __th_2);
    return xaAirRaWBlks(tail(ord), blks, ordPos, backedges, hdrM, __th_3);
  }
}

/** Computes per-vreg loop-depth-weighted spill costs for multi-block linear-scan eviction. */
export function xaAirRaComputeWeights(order: unknown, blks: unknown): unknown {
  const ordPos = xaAirRaOrdPosLoop(order, 0n, new Map());
  const ber = xaAirRaCollectBackedges(order, blks, ordPos, null, new Map());
  return xaAirRaWBlks(order, blks, ordPos, head(ber), tail(ber), new Map());
}

/** Reads the accumulated spill weight for `vid`, defaulting to 0 when no weight table is active. */
export function xaAirRaIvWeight(vid: unknown, weightM: unknown): unknown {
  if ((weightM === null)) {
    return 0n;
  } else {
    const w = weightM.get(vid);
    if ((w === null)) {
      return 0n;
    } else {
      return w;
    }
  }
}

/**
 * Computes the smoothed spill-density `weight * 1024 / (16 + max(0, e - s))` (with block weights
 * 1/8/128/2048 for cold/depth0/depth1/depth2+) for linear-scan eviction decisions.
 */
export function xaAirRaIvDensity(iv: unknown, weightM: unknown): unknown {
  if ((weightM === null)) {
    return 0n;
  } else {
    const w = xaAirRaIvWeight(xaAirRaIvVid(iv), weightM);
    if ((w <= 0n)) {
      return 0n;
    } else {
      const s = xaAirRaIvStart(iv);
      const e = xaAirRaIvEnd(iv);
      const span = ((e > s) ? al_wrap((16n + al_wrap((e - s)))) : 16n);
      return al_wrap(al_div(al_wrap((w * 1024n)), span));
    }
  }
}

/** Binds `iv` to physical register `preg` in `loc-map` and updates its active endpoint in `active-regs`. */
export function xaAirRaLsAssignReg(iv: unknown, preg: unknown, st: unknown): unknown {
  const vid = xaAirRaIvVid(iv);
  const e = xaAirRaIvEnd(iv);
  const lm1 = mapPut(al_vec_ref(st, 0n), vid, preg);
  const ar1 = mapPut(al_vec_ref(st, 1n), preg, cons(e, iv));
  return [lm1, ar1, al_vec_ref(st, 2n), al_vec_ref(st, 3n), al_vec_ref(st, 4n), al_vec_ref(st, 5n), al_vec_ref(st, 6n), al_vec_ref(st, 7n), al_vec_ref(st, 8n), al_vec_ref(st, 9n)];
}

/**
 * Spill-density eviction heuristic picking the lowest-density (farthest-end tie-break) non-fixed, unclobbered
 * active register eligible when `(oend > e && ow <= iv-w)` or `2 * ow < iv-w`, while refusing to evict an interval
 * whose total loop-weighted spill cost exceeds 2x the incoming interval's weight.
 */
export function xaAirRaLsFindEvictCand(cands: unknown, iv: unknown, e: unknown, ivW: unknown, ivRawW: unknown, activeRegs: unknown, cmask: unknown, rbits: unknown, clobMap: unknown, weightM: unknown, locMap: unknown, bestPreg: unknown, bestW: unknown, bestEnd: unknown): unknown {
  if ((cands === null)) {
    return bestPreg;
  } else {
    const r = head(cands);
    const info = activeRegs.get(r);
    if (((!(info === null)) && (!(al_truthy(xaAirRaRegClobFastP(r, iv, cmask, rbits, clobMap)))))) {
      const oend = head(info);
      const oiv = tail(info);
      const oraw = xaAirRaIvWeight(xaAirRaIvVid(oiv), weightM);
      const ow = xaAirRaIvDensity(oiv, weightM);
      if (((!(al_equal(xaAirRaIvFixed(oiv), r))) && (!(al_truthy(xaAirRaAdjHeldP(oiv, r, xaAirRaIvStart(iv), locMap)))) && ((oraw < 128n) || (oraw <= al_wrap((ivRawW * 2n)))) && (((oend > e) && (ow <= ivW)) || (al_wrap((ow * 2n)) < ivW)) && ((bestPreg === null) || (ow < bestW) || ((ow === bestW) && (oend > bestEnd))))) {
        return xaAirRaLsFindEvictCand(tail(cands), iv, e, ivW, ivRawW, activeRegs, cmask, rbits, clobMap, weightM, locMap, r, ow, oend);
      } else {
        return xaAirRaLsFindEvictCand(tail(cands), iv, e, ivW, ivRawW, activeRegs, cmask, rbits, clobMap, weightM, locMap, bestPreg, bestW, bestEnd);
      }
    } else {
      return xaAirRaLsFindEvictCand(tail(cands), iv, e, ivW, ivRawW, activeRegs, cmask, rbits, clobMap, weightM, locMap, bestPreg, bestW, bestEnd);
    }
  }
}

/** True when an edge-copy source among `ps` owns register `preg`. */
export function xaAirRaAdjSrcLocP(ps: unknown, preg: unknown, locMap: unknown): unknown {
  if ((ps === null)) {
    return null;
  } else if (al_equal(locMap.get(head(ps)), preg)) {
    return true;
  } else {
    return xaAirRaAdjSrcLocP(tail(ps), preg, locMap);
  }
}

/**
 * True when active interval `oiv` may hold `preg` by edge-copy adjacency (it starts at `s`, where a source copied into
 * it owning `preg` ends): evicting it would hand `preg` to another interval touching that source, which only the
 * copy's own destination may do.
 */
export function xaAirRaAdjHeldP(oiv: unknown, preg: unknown, s: unknown, locMap: unknown): unknown {
  return ((xaAirRaIvStart(oiv) === s) ? xaAirRaAdjSrcLocP(xaAirRaIvEin(oiv), preg, locMap) : null);
}

/** Accessor for an interval's soft register preference (an entry parameter's incoming ABI register), or `nil`. */
export function xaAirRaIvPref(iv: unknown): unknown {
  return al_vec_ref(iv, 10n);
}

/** Representation of vreg vid (vregs are indexed by their dense IDs), or nil when the vector disagrees. */
export function xaAirRaVidRep(vregs: unknown, vid: unknown): unknown {
  if ((numberp(vid) && (vid >= 0n) && (vid < al_len(vregs)))) {
    const vr = al_vec_ref(vregs, vid);
    if ((xaAirRaVregId(vr) === vid)) {
      return xaAirRaVregRep(vr);
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/**
 * Maps entry-block parameter vregs to their incoming registers: GPR-class params take the target's integer
 * argument registers in order, FP/SIMD params the first 8 FP registers (the backends' entry ABI split).
 * A parameter whose representation is unknown stops the mapping (no guesses past it).
 */
export function xaAirRaParamPrefs(params: unknown, vregs: unknown, target: unknown, gidx: unknown, fidx: unknown, m: unknown): unknown {
  if ((params === null)) {
    return m;
  } else {
    const vid = head(params);
    const rep = xaAirRaVidRep(vregs, vid);
    if ((rep === null)) {
      return m;
    } else {
      const rk = xaAirRaRepKind(rep);
      const fpP = (al_eq(rk, sym("fp")) || al_eq(rk, sym("simd")));
      const args = xaAirRaTgtArgs(target);
      const reg = (al_truthy(fpP) ? ((fidx < 8n) ? nth(fidx, xaAirRaTgtFp(target)) : null) : ((gidx < xaListLen(args)) ? nth(gidx, args) : null));
      return xaAirRaParamPrefs(tail(params), vregs, target, (al_truthy(fpP) ? gidx : al_wrap((gidx + 1n))), (al_truthy(fpP) ? al_wrap((fidx + 1n)) : fidx), ((reg === null) ? m : mapPut(m, vid, reg)));
    }
  }
}

/**
 * Stores a soft register preference in slot 10 of the intervals in pref-m, copying only the list prefix
 * up to the last annotated interval (left counts the preferences still to place).
 */
export function xaAirRaAddPrefs(ivs: unknown, prefM: unknown, left: unknown, acc: unknown): unknown {
  if (((ivs === null) || (left <= 0n))) {
    return xaRevPrepend(acc, ivs);
  } else {
    const iv = head(ivs);
    const p = prefM.get(xaAirRaIvVid(iv));
    if ((p === null)) {
      return xaAirRaAddPrefs(tail(ivs), prefM, left, cons(iv, acc));
    } else {
      return xaAirRaAddPrefs(tail(ivs), prefM, al_wrap((left - 1n)), cons([al_vec_ref(iv, 0n), al_vec_ref(iv, 1n), al_vec_ref(iv, 2n), al_vec_ref(iv, 3n), al_vec_ref(iv, 4n), al_vec_ref(iv, 5n), al_vec_ref(iv, 6n), al_vec_ref(iv, 7n), al_vec_ref(iv, 8n), al_vec_ref(iv, 9n), p, xaAirRaIvXp(iv), xaAirRaIvEin(iv), xaAirRaIvEout(iv)], acc));
    }
  }
}

/** Attaches entry-parameter preferences so parameters stay in their incoming registers when those are free. */
export function xaAirRaPreferEntryParams(ivs: unknown, mfn: unknown, target: unknown): unknown {
  const blks = xaAirRaMfnBlks(mfn);
  const params = ((al_len(blks) > 0n) ? xaAirRaMblkParams(al_vec_ref(blks, 0n)) : null);
  const prefM = ((params === null) ? null : xaAirRaParamPrefs(params, xaAirRaMfnVregs(mfn), target, 0n, 0n, new Map()));
  if (((prefM === null) || (al_len(prefM) === 0n))) {
    return ivs;
  } else {
    return xaAirRaAddPrefs(ivs, prefM, al_len(prefM), null);
  }
}

/** Scans copy partners `ps` for a register legal in `cands`/`cand-mask`, free at `s`, and unclobbered under `cmask`. */
export function xaAirRaPickPartnerLoop(ps: unknown, iv: unknown, cands: unknown, candMask: unknown, s: unknown, activeRegs: unknown, locMap: unknown, cmask: unknown, rbits: unknown, bmOk: unknown, clobMap: unknown): unknown {
  if ((ps === null)) {
    return null;
  } else {
    const p = head(ps);
    const ploc = locMap.get(p);
    const info = (stringp(ploc) ? activeRegs.get(ploc) : null);
    if ((stringp(ploc) && ((info === null) || (head(info) < s)) && al_truthy(xaAirRaRegInCandsP(ploc, cands, candMask, rbits, bmOk)) && (!(al_truthy(xaAirRaRegClobFastP(ploc, iv, cmask, rbits, clobMap)))))) {
      return ploc;
    } else {
      return xaAirRaPickPartnerLoop(tail(ps), iv, cands, candMask, s, activeRegs, locMap, cmask, rbits, bmOk, clobMap);
    }
  }
}

/**
 * Scans outgoing block parameters `ps` for either the parameter's own allocated register or, when the parameter is
 * not allocated yet (forward join), a sibling copy source's register so all arms of an if/cond/case coalesce.
 */
export function xaAirRaPickEoutLoop(ps: unknown, iv: unknown, cands: unknown, candMask: unknown, s: unknown, activeRegs: unknown, locMap: unknown, cmask: unknown, rbits: unknown, bmOk: unknown, clobMap: unknown, einM: unknown): unknown {
  if ((ps === null)) {
    return null;
  } else {
    const p = head(ps);
    const ploc = locMap.get(p);
    if (stringp(ploc)) {
      const info = activeRegs.get(ploc);
      if ((((info === null) || (head(info) < s)) && al_truthy(xaAirRaRegInCandsP(ploc, cands, candMask, rbits, bmOk)) && (!(al_truthy(xaAirRaRegClobFastP(ploc, iv, cmask, rbits, clobMap)))))) {
        return ploc;
      } else {
        return xaAirRaPickEoutLoop(tail(ps), iv, cands, candMask, s, activeRegs, locMap, cmask, rbits, bmOk, clobMap, einM);
      }
    } else {
      const sibs = ((einM === null) ? null : einM.get(p));
      const sr = ((sibs === null) ? null : xaAirRaPickPartnerLoop(sibs, iv, cands, candMask, s, activeRegs, locMap, cmask, rbits, bmOk, clobMap));
      if ((!(sr === null))) {
        return sr;
      } else {
        return xaAirRaPickEoutLoop(tail(ps), iv, cands, candMask, s, activeRegs, locMap, cmask, rbits, bmOk, clobMap, einM);
      }
    }
  }
}

/**
 * Scans edge-copy sources `ps` of block parameter `iv` for one still holding its register right up to `iv`'s start
 * `s` (its last read is the copy into this block): taking that register makes the copy a self-move.
 */
export function xaAirRaPickAdjacentLoop(ps: unknown, iv: unknown, cands: unknown, candMask: unknown, s: unknown, activeRegs: unknown, locMap: unknown, cmask: unknown, rbits: unknown, bmOk: unknown, clobMap: unknown): unknown {
  if ((ps === null)) {
    return null;
  } else {
    const p = head(ps);
    const ploc = locMap.get(p);
    const info = (stringp(ploc) ? activeRegs.get(ploc) : null);
    if (((!(info === null)) && (head(info) === s) && (xaAirRaIvVid(tail(info)) === p) && al_truthy(xaAirRaRegInCandsP(ploc, cands, candMask, rbits, bmOk)) && (!(al_truthy(xaAirRaRegClobFastP(ploc, iv, cmask, rbits, clobMap)))))) {
      return ploc;
    } else {
      return xaAirRaPickAdjacentLoop(tail(ps), iv, cands, candMask, s, activeRegs, locMap, cmask, rbits, bmOk, clobMap);
    }
  }
}

/**
 * Copy-coalescing register hint for `iv`: an edge-copy source ending exactly at this block parameter's start, then
 * any free register of an edge-copy source, then of a block parameter `iv` is copied into or a sibling source
 * (see xa-air-ra-pick-eout-loop); nil when none qualifies.
 */
export function xaAirRaPickPartnerReg(iv: unknown, cands: unknown, candMask: unknown, s: unknown, activeRegs: unknown, locMap: unknown, cmask: unknown, rbits: unknown, bmOk: unknown, clobMap: unknown, einM: unknown): unknown {
  const ein = xaAirRaIvEin(iv);
  const r0 = ((ein === null) ? null : xaAirRaPickAdjacentLoop(ein, iv, cands, candMask, s, activeRegs, locMap, cmask, rbits, bmOk, clobMap));
  const r1 = (((!(r0 === null)) || (ein === null)) ? r0 : xaAirRaPickPartnerLoop(ein, iv, cands, candMask, s, activeRegs, locMap, cmask, rbits, bmOk, clobMap));
  if ((r1 === null)) {
    return xaAirRaPickEoutLoop(xaAirRaIvEout(iv), iv, cands, candMask, s, activeRegs, locMap, cmask, rbits, bmOk, clobMap, einM);
  } else {
    return r1;
  }
}

/** Replaces the cached lazy weight map in slot 9 of the linear-scan state `st`. */
export function xaAirRaLsSetWm(st: unknown, wm: unknown): unknown {
  return [al_vec_ref(st, 0n), al_vec_ref(st, 1n), al_vec_ref(st, 2n), al_vec_ref(st, 3n), al_vec_ref(st, 4n), al_vec_ref(st, 5n), al_vec_ref(st, 6n), al_vec_ref(st, 7n), al_vec_ref(st, 8n), wm];
}

/**
 * Linear-scan allocation step honoring must-spill, fixed hints, tied coalescing, entry-parameter preferences,
 * free regs, and density eviction (computing loop weights lazily on the first eviction).
 */
export function xaAirRaLsStep(iv: unknown, target: unknown, clobMap: unknown, allowGcP: unknown, allowRawRootP: unknown, einM: unknown, order: unknown, blks: unknown, st: unknown): unknown {
  const s = xaAirRaIvStart(iv);
  const e = xaAirRaIvEnd(iv);
  const cm = xaAirRaCandRegsAndMaskOpt(iv, target, allowRawRootP);
  const cands = head(cm);
  const candMask = tail(cm);
  if ((cands === null)) {
    return xaAirRaLsSpillIv(iv, allowGcP, st);
  } else if ((s < 0n)) {
    return xaAirRaLsAssignReg(iv, head(cands), st);
  } else {
    const rbits = xaAirRaTgtRegBits(target);
    const bmOk = xaAirRaTgtBitmaskOkP(target);
    const cmask = xaAirRaIvClobMask(iv, candMask, clobMap);
    const fixed = xaAirRaIvFixed(iv);
    const tied = xaAirRaIvTied(iv);
    const activeRegs = al_vec_ref(st, 1n);
    const locMap = al_vec_ref(st, 0n);
    const tloc = ((tied === null) ? null : locMap.get(tied));
    const pref = xaAirRaIvPref(iv);
    if (((!(fixed === null)) && al_truthy(xaAirRaRegFreeAtP(fixed, s, activeRegs)) && al_truthy(xaAirRaRegInCandsP(fixed, cands, candMask, rbits, bmOk)) && (!(al_truthy(xaAirRaRegClobFastP(fixed, iv, cmask, rbits, clobMap)))))) {
      return xaAirRaLsAssignReg(iv, fixed, st);
    } else if ((stringp(tloc) && al_truthy(xaAirRaRegFreeAtP(tloc, s, activeRegs)) && al_truthy(xaAirRaRegInCandsP(tloc, cands, candMask, rbits, bmOk)) && (!(al_truthy(xaAirRaRegClobFastP(tloc, iv, cmask, rbits, clobMap)))))) {
      return xaAirRaLsAssignReg(iv, tloc, st);
    } else {
      const ppick = (((xaAirRaIvEin(iv) === null) && (xaAirRaIvEout(iv) === null)) ? null : xaAirRaPickPartnerReg(iv, cands, candMask, s, activeRegs, locMap, cmask, rbits, bmOk, clobMap, einM));
      if ((!(ppick === null))) {
        return xaAirRaLsAssignReg(iv, ppick, st);
      } else if (((!(pref === null)) && al_truthy(xaAirRaRegFreeAtP(pref, s, activeRegs)) && al_truthy(xaAirRaRegInCandsP(pref, cands, candMask, rbits, bmOk)) && (!(al_truthy(xaAirRaRegClobFastP(pref, iv, cmask, rbits, clobMap)))))) {
        return xaAirRaLsAssignReg(iv, pref, st);
      } else {
        const reg = xaAirRaPickFreeRegFast(cands, iv, s, activeRegs, cmask, rbits, clobMap);
        if ((!(reg === null))) {
          return xaAirRaLsAssignReg(iv, reg, st);
        } else {
          const wm0 = al_vec_ref(st, 9n);
          const weightM = (al_eq(wm0, sym("lazy")) ? xaAirRaComputeWeights(order, blks) : wm0);
          const st1 = (al_eq(wm0, sym("lazy")) ? xaAirRaLsSetWm(st, weightM) : st);
          const ivRawW = xaAirRaIvWeight(xaAirRaIvVid(iv), weightM);
          const ivW = xaAirRaIvDensity(iv, weightM);
          const finfo = (((!(fixed === null)) && al_truthy(xaAirRaRegInCandsP(fixed, cands, candMask, rbits, bmOk)) && (!(al_truthy(xaAirRaRegClobFastP(fixed, iv, cmask, rbits, clobMap))))) ? activeRegs.get(fixed) : null);
          const canEvFixed = ((!(finfo === null)) ? (() => {
  const foend = head(finfo);
  const foiv = tail(finfo);
  const foraw = xaAirRaIvWeight(xaAirRaIvVid(foiv), weightM);
  const fow = xaAirRaIvDensity(foiv, weightM);
  return (al_bool((!(al_equal(xaAirRaIvFixed(foiv), fixed)))) && (al_bool((!(al_truthy(xaAirRaAdjHeldP(foiv, fixed, s, locMap))))) && ((al_bool((foraw < 128n)) || al_bool((foraw <= al_wrap((ivRawW * 2n))))) && ((al_bool((foend > e)) && al_bool((fow <= ivW))) || al_bool((al_wrap((fow * 2n)) < ivW))))));
})() : null);
          const evReg = (al_truthy(canEvFixed) ? fixed : xaAirRaLsFindEvictCand(cands, iv, e, ivW, ivRawW, activeRegs, cmask, rbits, clobMap, weightM, locMap, null, 0n, -1n));
          if ((!(evReg === null))) {
            const ev = xaAirRaLsEvictAndTake(iv, evReg, allowGcP, st1);
            if ((!(ev === null))) {
              return ev;
            } else {
              return xaAirRaLsSpillIv(iv, allowGcP, st1);
            }
          } else {
            return xaAirRaLsSpillIv(iv, allowGcP, st1);
          }
        }
      }
    }
  }
}

/** Drives the linear-scan allocator across all intervals sorted by start position. */
export function xaAirRaLsLoop(sortedIvs: unknown, target: unknown, clobMap: unknown, allowGcP: unknown, allowRawRootP: unknown, einM: unknown, order: unknown, blks: unknown, st: unknown): unknown {
  if ((sortedIvs === null)) {
    return st;
  } else {
    return xaAirRaLsLoop(tail(sortedIvs), target, clobMap, allowGcP, allowRawRootP, einM, order, blks, xaAirRaLsStep(head(sortedIvs), target, clobMap, allowGcP, allowRawRootP, einM, order, blks, st));
  }
}

/** Collects the set of all physical registers actually assigned to at least one vreg. */
export function xaAirRaCollectUsedRegsMap(vregs: readonly unknown[], i: bigint, n: bigint, locMap: ReadonlyMap<unknown, unknown>, usedM: XaAirRaStrSet): XaAirRaStrSet {
  if ((i >= n)) {
    return usedM;
  } else {
    const vid = xaAirRaVregId(al_vec_ref(vregs, i));
    const loc = locMap.get(vid);
    if (stringp(loc)) {
      return xaAirRaCollectUsedRegsMap(vregs, al_wrap((i + 1n)), n, locMap, mapPut(usedM, loc, true));
    } else {
      return xaAirRaCollectUsedRegsMap(vregs, al_wrap((i + 1n)), n, locMap, usedM);
    }
  }
}

/** Filters a target callee-saved register list down to registers used by the allocation, preserving canonical ABI order. */
export function xaAirRaFilterOrderedUsed(regs: XaAirRaRegList, usedM: XaAirRaStrSet, acc: XaAirRaRegList): XaAirRaRegList {
  if ((regs === null)) {
    return reverse(acc);
  } else {
    const r = head(regs);
    if (usedM.has(r)) {
      return xaAirRaFilterOrderedUsed(tail(regs), usedM, cons(r, acc));
    } else {
      return xaAirRaFilterOrderedUsed(tail(regs), usedM, acc);
    }
  }
}

/** Shifts spilled `(gc-slot i)` indices up by `k` to reserve low GC slots `0..k-1` for callee-saved root registers. */
export function xaAirRaOffsetGcLocMap(vregs: unknown, i: unknown, n: unknown, k: unknown, locMap: unknown, accM: unknown, accList: unknown): unknown {
  if ((i >= n)) {
    return cons(accM, xaAirListToVec(reverse(accList)));
  } else {
    const vid = xaAirRaVregId(al_vec_ref(vregs, i));
    const loc = locMap.get(vid);
    const nloc = (((k > 0n) && al_truthy(xaAirRaGcSlotP(loc))) ? [sym("gc-slot"), al_wrap((k + nth(1n, loc)))] : loc);
    return xaAirRaOffsetGcLocMap(vregs, al_wrap((i + 1n)), n, k, locMap, mapPut(accM, vid, nloc), cons(nloc, accList));
  }
}

/**
 * Post-allocation constraint-lowering pass over every minst (shared by BOTH allocate and allocate-fast!):
 * - Pre-inst: (use vid (fixed preg)) where loc != preg -> (ipos, vid, 'fixup-in, preg, loc, in-fl-pre, 'mov-noflags)
 * - Pre-inst: (use vid any/...) where loc is a slot -> (ipos, vid, 'reload, 'scratch-tmp, loc, in-fl-pre, 'mov-noflags)
 * - Pre-inst: (def dvid (tied use-idx)) where loc(dvid) != loc(uvid) -> (ipos, dvid, 'tied-copy, loc(dvid), loc(uvid), in-fl-pre, 'mov-noflags)
 * - Post-inst: (def dvid (fixed preg)) where loc != preg -> (dpos, dvid, 'fixup-out, loc, preg, in-fl-post, 'mov-noflags)
 * - Post-inst: (def dvid non-fixed) where loc is a slot -> (dpos, dvid, 'spill, loc, 'scratch-tmp, in-fl-post, 'mov-noflags)
 */
export function xaAirRaLowerUses(uses: unknown, ipos: unknown, locMap: unknown, inFlPre: unknown, acc: unknown): unknown {
  if ((uses === null)) {
    return acc;
  } else {
    const u = head(uses);
    const vid = xaAirRaOpndVid(u);
    const con = xaAirRaOpndCon(u);
    const loc = locMap.get(vid);
    if ((pairp(con) && al_eq(head(con), sym("fixed")))) {
      const preg = nth(1n, con);
      if (al_equal(loc, preg)) {
        return xaAirRaLowerUses(tail(uses), ipos, locMap, inFlPre, acc);
      } else {
        return xaAirRaLowerUses(tail(uses), ipos, locMap, inFlPre, cons([ipos, vid, sym("fixup-in"), preg, loc, inFlPre, sym("mov-noflags")], acc));
      }
    } else if (al_truthy(xaAirRaAnySlotP(loc))) {
      return xaAirRaLowerUses(tail(uses), ipos, locMap, inFlPre, cons([ipos, vid, sym("reload"), sym("scratch-tmp"), loc, inFlPre, sym("mov-noflags")], acc));
    } else {
      return xaAirRaLowerUses(tail(uses), ipos, locMap, inFlPre, acc);
    }
  }
}

/** Emits pre-inst `tied-copy` moves and post-inst `fixup-out`/`spill` moves for each instruction's def operands. */
export function xaAirRaLowerDefs(defs: unknown, uses: unknown, ipos: unknown, locMap: unknown, frCur: unknown, inFlPre: unknown, acc: unknown): unknown {
  if ((defs === null)) {
    return acc;
  } else {
    const d = head(defs);
    const dvid = xaAirRaOpndVid(d);
    const con = xaAirRaOpndCon(d);
    const dpos = (al_eq(con, sym("early")) ? ipos : al_wrap((ipos + 1n)));
    const dloc = locMap.get(dvid);
    const inFlPost = xaAirRaInFlagPostSortedP(dpos, frCur);
    const acc1 = ((pairp(con) && al_eq(head(con), sym("tied")) && pairp(tail(con))) ? (() => {
  const uidx = nth(1n, con);
  if ((numberp(uidx) && (uidx >= 0n) && (uidx < xaListLen(uses)))) {
    const uvid = xaAirRaOpndVid(nth(uidx, uses));
    const uloc = locMap.get(uvid);
    if (al_equal(dloc, uloc)) {
      return acc;
    } else {
      return cons([ipos, dvid, sym("tied-copy"), dloc, uloc, inFlPre, sym("mov-noflags")], acc);
    }
  } else {
    return acc;
  }
})() : acc);
    const acc2 = ((pairp(con) && al_eq(head(con), sym("fixed"))) ? (() => {
  const preg = nth(1n, con);
  if (al_equal(dloc, preg)) {
    return acc1;
  } else {
    return cons([dpos, dvid, sym("fixup-out"), dloc, preg, inFlPost, sym("mov-noflags")], acc1);
  }
})() : (al_truthy(xaAirRaAnySlotP(dloc)) ? cons([dpos, dvid, sym("spill"), dloc, sym("scratch-tmp"), inFlPost, sym("mov-noflags")], acc1) : acc1));
    return xaAirRaLowerDefs(tail(defs), uses, ipos, locMap, frCur, inFlPre, acc2);
  }
}

/** Walks one block's instructions in order to lower use and def operand constraints while tracking flag liveness. */
export function xaAirRaLowerInsts(minsts: unknown, i: unknown, n: unknown, bstart: unknown, locMap: unknown, frCur: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return cons(acc, frCur);
  } else {
    const ipos = al_wrap((bstart + al_wrap((2n * al_wrap((i + 1n))))));
    const frCur1 = xaAirRaAdvanceFr(ipos, frCur);
    const mi = al_vec_ref(minsts, i);
    const uses = xaAirRaMinstUses(mi);
    const defs = xaAirRaMinstDefs(mi);
    const inFlPre = xaAirRaInFlagPreSortedP(ipos, frCur1);
    const __th_1 = acc;
    const __th_2 = xaAirRaLowerUses(uses, ipos, locMap, inFlPre, __th_1);
    const __th_3 = xaAirRaLowerDefs(defs, uses, ipos, locMap, frCur1, inFlPre, __th_2);
    return xaAirRaLowerInsts(minsts, al_wrap((i + 1n)), n, bstart, locMap, frCur1, __th_3);
  }
}

/** Runs the post-allocation constraint-lowering pass across all blocks in RPO order. */
export function xaAirRaLowerConstraintsBlks(blks: unknown, ord: unknown, blkSpans: unknown, locMap: unknown, frCur: unknown, acc: unknown): unknown {
  if ((ord === null)) {
    return reverse(acc);
  } else {
    const bid = head(ord);
    const blk = al_vec_ref(blks, bid);
    const bstart = head(blkSpans.get(bid));
    const minsts = xaAirRaMblkMinsts(blk);
    const ir = xaAirRaLowerInsts(minsts, 0n, al_len(minsts), bstart, locMap, frCur, acc);
    return xaAirRaLowerConstraintsBlks(blks, tail(ord), blkSpans, locMap, tail(ir), head(ir));
  }
}

/** Segregate 16-byte SIMD slots on 16-byte boundaries before 8-byte scalar slots */
export function xaAirRaRawLayoutStats(i: unknown, rawNext: unknown, rawSizes: unknown, n16: unknown, n8: unknown): unknown {
  if ((i >= rawNext)) {
    return cons(n16, n8);
  } else {
    const sz0 = rawSizes.get(i);
    const sz = ((sz0 === null) ? 8n : sz0);
    if ((sz > 8n)) {
      return xaAirRaRawLayoutStats(al_wrap((i + 1n)), rawNext, rawSizes, al_wrap((n16 + 1n)), n8);
    } else {
      return xaAirRaRawLayoutStats(al_wrap((i + 1n)), rawNext, rawSizes, n16, al_wrap((n8 + 1n)));
    }
  }
}

/** Pairs each saved GC root register with its dedicated low GC slot index `0..k-1`. */
export function xaAirRaMkSavedRootSlots(roots: unknown, idx: unknown, acc: unknown): unknown {
  if ((roots === null)) {
    return reverse(acc);
  } else {
    return xaAirRaMkSavedRootSlots(tail(roots), al_wrap((idx + 1n)), cons(cons(idx, head(roots)), acc));
  }
}

/**
 * Region-based arena-exit scrub plan:
 * - live-locs: ONLY locations of vregs truly live ACROSS ae-pos (s < ae-pos < e) (NEVER res-vids!)
 * - scrub-locs: locations of ALL val vregs born in closing-rid (regardless of linear position!)
 *               not live across ae-pos.
 */
export function xaAirRaLiveAcrossAeLocs(ivs: unknown, aePos: unknown, locMap: unknown, accM: unknown): unknown {
  if ((ivs === null)) {
    return accM;
  } else {
    const iv = head(ivs);
    const vid = xaAirRaIvVid(iv);
    const rk = xaAirRaRepKind(xaAirRaIvRep(iv));
    const s = xaAirRaIvStart(iv);
    const e = xaAirRaIvEnd(iv);
    const liveP = (al_bool((s >= 0n)) && (al_bool((s < aePos)) && al_bool((aePos < e))));
    if ((al_truthy(liveP) && al_eq(rk, sym("val")))) {
      const loc = locMap.get(vid);
      if ((!(loc === null))) {
        return xaAirRaLiveAcrossAeLocs(tail(ivs), aePos, locMap, mapPut(accM, loc, true));
      } else {
        return xaAirRaLiveAcrossAeLocs(tail(ivs), aePos, locMap, accM);
      }
    } else {
      return xaAirRaLiveAcrossAeLocs(tail(ivs), aePos, locMap, accM);
    }
  }
}

/** Collects GC slots and root registers holding dead `val` vregs born in `closing-rid` that must be zeroed at arena exit. */
export function xaAirRaScrubLocsForAe(ivs: unknown, closingRid: unknown, resVids: unknown, liveLocs: unknown, locMap: unknown, target: unknown, seen: unknown, acc: unknown): unknown {
  if ((ivs === null)) {
    return reverse(acc);
  } else {
    const iv = head(ivs);
    const vid = xaAirRaIvVid(iv);
    const rk = xaAirRaRepKind(xaAirRaIvRep(iv));
    const abRid = xaAirRaIvArenaBorn(iv);
    const matchesRegion = (al_bool((!(abRid === null))) && (al_bool((closingRid === null)) || al_bool((abRid === closingRid))));
    if ((al_truthy(matchesRegion) && al_eq(rk, sym("val")) && (!(al_truthy(xaAirRaInListP(vid, resVids)))))) {
      const loc = locMap.get(vid);
      if ((loc === null)) {
        return xaAirRaScrubLocsForAe(tail(ivs), closingRid, resVids, liveLocs, locMap, target, seen, acc);
      } else {
        const scrubbable = al_or(xaAirRaGcSlotP(loc), () => (stringp(loc) ? xaAirRaTgtIsRootP(target, loc) : null));
        if ((al_truthy(scrubbable) && (!liveLocs.has(loc)) && (!seen.has(loc)))) {
          return xaAirRaScrubLocsForAe(tail(ivs), closingRid, resVids, liveLocs, locMap, target, mapPut(seen, loc, true), cons(loc, acc));
        } else {
          return xaAirRaScrubLocsForAe(tail(ivs), closingRid, resVids, liveLocs, locMap, target, seen, acc);
        }
      }
    } else {
      return xaAirRaScrubLocsForAe(tail(ivs), closingRid, resVids, liveLocs, locMap, target, seen, acc);
    }
  }
}

/** Builds the `(ae-pos scrub-locs)` scrub plan for every `h.arena.exit` instruction in the function. */
export function xaAirRaBuildScrubPlan(aeList: unknown, ivs: unknown, locMap: unknown, target: unknown, acc: unknown): unknown {
  if ((aeList === null)) {
    return reverse(acc);
  } else {
    const ae = head(aeList);
    const aePos = nth(0n, ae);
    const resVids = nth(1n, ae);
    const closingRid = nth(2n, ae);
    const liveLocs = xaAirRaLiveAcrossAeLocs(ivs, aePos, locMap, new Map());
    const scrubLocs = xaAirRaScrubLocsForAe(ivs, closingRid, resVids, liveLocs, locMap, target, new Map(), null);
    return xaAirRaBuildScrubPlan(tail(aeList), ivs, locMap, target, cons([aePos, scrubLocs], acc));
  }
}

/**
 * Resolve edge-copies on all blocks using loc-map, tagging SIMD slots for class-safe cycle breaking
 * Re-tags raw stack slots belonging to `simd` vregs as `simd-slot` so parallel-copy resolution uses 16-byte temps.
 */
export function xaAirRaParcopyTagLoc(vid: unknown, loc: unknown, vrepM: unknown): unknown {
  if ((al_truthy(xaAirRaRawSlotP(loc)) && (!(vrepM === null)))) {
    const rep = vrepM.get(vid);
    if (((!(rep === null)) && al_equal(rep, "simd"))) {
      return [sym("simd-slot"), nth(1n, loc)];
    } else {
      return loc;
    }
  } else {
    return loc;
  }
}

/** Maps `(dst-vid . src-vid)` edge-copy pairs into allocated physical locations with SIMD slot tagging. */
export function xaAirRaMapEcPairs(pairs: unknown, locMap: unknown, vrepM: unknown, acc: unknown): unknown {
  if ((pairs === null)) {
    return reverse(acc);
  } else {
    const p = head(pairs);
    const dvid = head(p);
    const svid = tail(p);
    const dloc = locMap.get(dvid);
    const sloc = locMap.get(svid);
    if (((!(dloc === null)) && (!(sloc === null)))) {
      return xaAirRaMapEcPairs(tail(pairs), locMap, vrepM, cons(cons(xaAirRaParcopyTagLoc(dvid, dloc, vrepM), xaAirRaParcopyTagLoc(svid, sloc, vrepM)), acc));
    } else {
      return xaAirRaMapEcPairs(tail(pairs), locMap, vrepM, acc);
    }
  }
}

/** Resolves every outgoing SSA edge-copy list of one block into sequentialized move lists. */
export function xaAirRaResolveBlkEcs(ecs: unknown, bid: unknown, locMap: unknown, vrepM: unknown, tmpReg: unknown, acc: unknown): unknown {
  if ((ecs === null)) {
    return acc;
  } else {
    const e = head(ecs);
    const sbid = nth(0n, e);
    const locPairs = xaAirRaMapEcPairs(nth(1n, e), locMap, vrepM, null);
    const movs = xaAirRaResolveParcopy(locPairs, tmpReg);
    return xaAirRaResolveBlkEcs(tail(ecs), bid, locMap, vrepM, tmpReg, cons([bid, sbid, movs], acc));
  }
}

/** Resolves all CFG edge-copies across the function in RPO order using the target's reserved temp register. */
export function xaAirRaResolveAllParcopies(ord: unknown, blks: unknown, locMap: unknown, vrepM: unknown, tmpReg: unknown, acc: unknown): unknown {
  if ((ord === null)) {
    return reverse(acc);
  } else {
    const bid = head(ord);
    const blk = al_vec_ref(blks, bid);
    const acc1 = xaAirRaResolveBlkEcs(xaAirRaMblkEdgeCopies(blk), bid, locMap, vrepM, tmpReg, acc);
    return xaAirRaResolveAllParcopies(tail(ord), blks, locMap, vrepM, tmpReg, acc1);
  }
}

export function xaAirRaOffsetGcLocOnly(vregs: unknown, i: unknown, n: unknown, k: unknown, locMap: unknown): unknown {
  if ((i >= n)) {
    return locMap;
  } else {
    const vid = xaAirRaVregId(al_vec_ref(vregs, i));
    const loc = locMap.get(vid);
    if (al_truthy(xaAirRaGcSlotP(loc))) {
      return xaAirRaOffsetGcLocOnly(vregs, al_wrap((i + 1n)), n, k, mapPut(locMap, vid, [sym("gc-slot"), al_wrap((k + nth(1n, loc)))]));
    } else {
      return xaAirRaOffsetGcLocOnly(vregs, al_wrap((i + 1n)), n, k, locMap);
    }
  }
}

export function xaAirRaBuildSimdVrepMap(vregs: unknown, i: unknown, n: unknown, m: unknown): unknown {
  if ((i >= n)) {
    return m;
  } else {
    const vr = al_vec_ref(vregs, i);
    const rep = xaAirRaVregRep(vr);
    if (al_equal(rep, "simd")) {
      return xaAirRaBuildSimdVrepMap(vregs, al_wrap((i + 1n)), n, mapPut(m, xaAirRaVregId(vr), rep));
    } else {
      return xaAirRaBuildSimdVrepMap(vregs, al_wrap((i + 1n)), n, m);
    }
  }
}

export function xaAirRaHasAnyEcsP(ord: unknown, blks: unknown): unknown {
  if ((ord === null)) {
    return null;
  } else if ((!(xaAirRaMblkEdgeCopies(al_vec_ref(blks, head(ord))) === null))) {
    return true;
  } else {
    return xaAirRaHasAnyEcsP(tail(ord), blks);
  }
}

/** Indexes each vreg ID to its normalized rep string for SIMD slot tagging during edge-copy resolution. */
export function xaAirRaBuildVrepMap(vregs: unknown, i: unknown, n: unknown, m: unknown): unknown {
  if ((i >= n)) {
    return m;
  } else {
    const vr = al_vec_ref(vregs, i);
    return xaAirRaBuildVrepMap(vregs, al_wrap((i + 1n)), n, mapPut(m, xaAirRaVregId(vr), xaAirRaVregRep(vr)));
  }
}

/** Cold-safepoint positions strictly inside the linear span (s, e), for span-only (fast allocator) intervals. */
export function xaAirRaSpanCspsLoop(v: unknown, k: unknown, e: unknown, acc: unknown): unknown {
  if (((k >= al_len(v)) || (al_vec_ref(v, k) >= e))) {
    return reverse(acc);
  } else {
    return xaAirRaSpanCspsLoop(v, al_wrap((k + 1n)), e, cons(al_vec_ref(v, k), acc));
  }
}

/** Cold-safepoint positions an interval with only a linear span (s, e) may be live across. */
export function xaAirRaSpanCsps(cspV: unknown, s: unknown, e: unknown): unknown {
  if ((s < 0n)) {
    return null;
  } else {
    return xaAirRaSpanCspsLoop(cspV, xaAirRaVecFirstGt(cspV, s, 0n, al_len(cspV)), e, null);
  }
}

/** Adds save entry `ent` under every cold-safepoint position of `ps`. */
export function xaAirRaSaveAdd(ps: unknown, cspM: unknown, ent: unknown, m: unknown): unknown {
  if ((ps === null)) {
    return m;
  } else if (cspM.has(head(ps))) {
    return xaAirRaSaveAdd(tail(ps), cspM, ent, mapPut(m, head(ps), cons(ent, m.get(head(ps)))));
  } else {
    return xaAirRaSaveAdd(tail(ps), cspM, ent, m);
  }
}

/**
 * Groups the intervals held in caller-saved registers (scratch or FP class) by the cold-safepoint positions they are
 * live across (hole-aware crossed positions, else the linear span): `pos -> ((vid loc rk) ...)`.
 */
export function xaAirRaSaveGroup(ivs: unknown, cspM: unknown, cspV: unknown, locMap: unknown, target: unknown, m: unknown): unknown {
  if ((ivs === null)) {
    return m;
  } else {
    const iv = head(ivs);
    const vid = xaAirRaIvVid(iv);
    const loc = locMap.get(vid);
    if ((stringp(loc) && (al_truthy(xaAirRaTgtIsScratchP(target, loc)) || al_truthy(xaAirRaTgtIsFpP(target, loc))))) {
      const xp = xaAirRaIvXp(iv);
      return xaAirRaSaveGroup(tail(ivs), cspM, cspV, locMap, target, xaAirRaSaveAdd((al_eq(xp, sym("span")) ? xaAirRaSpanCsps(cspV, xaAirRaIvStart(iv), xaAirRaIvEnd(iv)) : xp), cspM, [vid, loc, xaAirRaRepKind(xaAirRaIvRep(iv))], m));
    } else {
      return xaAirRaSaveGroup(tail(ivs), cspM, cspV, locMap, target, m);
    }
  }
}

/**
 * Assigns one position's save slots: `val` entries take GC save slots gc-base.., other scalars raw save slots
 * raw-base..; returns `(pairs kv kr)` with pairs `((loc save-loc rk) ...)`. A SIMD entry fails closed (SIMD values
 * never stay in registers across a cold safepoint).
 */
export function xaAirRaSaveAssign(ents: unknown, gcBase: unknown, rawBase: unknown, kv: unknown, kr: unknown, acc: unknown): unknown {
  if ((ents === null)) {
    return [reverse(acc), kv, kr];
  } else {
    const ent = head(ents);
    const loc = nth(1n, ent);
    const rk = nth(2n, ent);
    if (al_eq(rk, sym("val"))) {
      return xaAirRaSaveAssign(tail(ents), gcBase, rawBase, al_wrap((kv + 1n)), kr, cons([loc, [sym("gc-slot"), al_wrap((gcBase + kv))], rk], acc));
    } else if (al_eq(rk, sym("simd"))) {
      throw new Error(("air-ra: SIMD register live across a cold safepoint: " + loc));
    } else {
      return xaAirRaSaveAssign(tail(ents), gcBase, rawBase, kv, al_wrap((kr + 1n)), cons([loc, [sym("raw-slot"), al_wrap((rawBase + kr))], rk], acc));
    }
  }
}

/**
 * Builds the save plan over ascending cold-safepoint positions: `(plan k-gc k-raw)` with plan
 * `((pos (loc save-loc rk) ...) ...)` and the save slot counts (maximum over positions; slots are shared).
 */
export function xaAirRaSavePlanLoop(poss: unknown, grp: unknown, gcBase: unknown, rawBase: unknown, kg: unknown, kr: unknown, acc: unknown): unknown {
  if ((poss === null)) {
    return [reverse(acc), kg, kr];
  } else {
    const ents = grp.get(head(poss));
    if ((ents === null)) {
      return xaAirRaSavePlanLoop(tail(poss), grp, gcBase, rawBase, kg, kr, acc);
    } else {
      const r = xaAirRaSaveAssign(reverse(ents), gcBase, rawBase, 0n, 0n, null);
      return xaAirRaSavePlanLoop(tail(poss), grp, gcBase, rawBase, xaAirRaMax2(kg, nth(1n, r)), xaAirRaMax2(kr, nth(2n, r)), cons(cons(head(poss), nth(0n, r)), acc));
    }
  }
}

/**
 * Save plan of a finished allocation (`(plan k-gc k-raw)`, all empty without cold safepoints); `gc-base` is the
 * first free final GC slot index (after saved roots and GC spill slots), `raw-base` the first free raw slot.
 */
export function xaAirRaBuildSavePlan(csps: unknown, ivs: unknown, locMap: unknown, target: unknown, gcBase: unknown, rawBase: unknown): unknown {
  if ((csps === null)) {
    return [null, 0n, 0n];
  } else {
    const grp = xaAirRaSaveGroup(ivs, xaAirRaWlSetLoop(csps, new Map()), xaAirListToVec(csps), locMap, target, new Map());
    if ((al_len(grp) === 0n)) {
      return [null, 0n, 0n];
    } else {
      return xaAirRaSavePlanLoop(csps, grp, gcBase, rawBase, 0n, 0n, null);
    }
  }
}

/** Computes final GC/raw frame layout, shifts GC slots past saved roots, lowers constraints, and builds scrub/parcopy plans. */
export function xaAirRaFinalizeFrameAndResOpts(mode: unknown, mfn: unknown, target: unknown, order: unknown, ivinfo: unknown, ivs: unknown, locMap: unknown, gcNext: unknown, rawNext: unknown, rawSizes: unknown, skipParcopyP: unknown, needMovesP: unknown): unknown {
  const vregs = xaAirRaMfnVregs(mfn);
  const nv = al_len(vregs);
  const blks = xaAirRaMfnBlks(mfn);
  const hasCatch = al_bool((!(xaAirRaMfnHasCatch(mfn) === null)));
  const hasSp = ((!(xaAirRaMfnHasSafepoint(mfn) === null)) ? true : ((!(xaAirRaIvinfoSafepoints(ivinfo) === null)) ? true : ((!(xaAirRaIvinfoCsps(ivinfo) === null)) ? true : (al_truthy(hasCatch) ? hasCatch : al_bool((gcNext > 0n))))));
  const usedM = xaAirRaCollectUsedRegsMap(vregs, 0n, nv, locMap, new Map());
  const savedRootNames = (al_truthy(hasCatch) ? xaAirRaTgtRoot(target) : xaAirRaFilterOrderedUsed(xaAirRaTgtRoot(target), usedM, null));
  const savedRawsave = (al_truthy(hasCatch) ? xaAirRaTgtRawsave(target) : xaAirRaFilterOrderedUsed(xaAirRaTgtRawsave(target), usedM, null));
  const savedFpsave = (al_truthy(hasCatch) ? xaAirRaTgtFpsave(target) : xaAirRaFilterOrderedUsed(xaAirRaTgtFpsave(target), usedM, null));
  const kRoots = xaListLen(savedRootNames);
  const countedP = al_bool((!(hasSp === null)));
  const kShift = (al_truthy(countedP) ? kRoots : 0n);
  const splan = xaAirRaBuildSavePlan(xaAirRaIvinfoCsps(ivinfo), ivs, locMap, target, al_wrap((kShift + gcNext)), rawNext);
  const _splanOk = (((!al_truthy(countedP)) && (nth(1n, splan) > 0n)) ? (() => { throw new Error("air-ra: cold-safepoint GC save slots need a counted frame"); })() : null);
  const gcNextS = al_wrap((gcNext + nth(1n, splan)));
  const rawNextS = al_wrap((rawNext + nth(2n, splan)));
  const locPair = (al_truthy(needMovesP) ? xaAirRaOffsetGcLocMap(vregs, 0n, nv, kShift, locMap, new Map(), null) : cons((((kShift > 0n) && (gcNext > 0n)) ? xaAirRaOffsetGcLocOnly(vregs, 0n, nv, kShift, locMap) : locMap), null));
  const finalLocMap = head(locPair);
  const finalLocVec = tail(locPair);
  const align = xaAirRaTgtStackAlign(target);
  const nGcRaw = (al_truthy(countedP) ? al_wrap((kRoots + gcNextS)) : 0n);
  const nGcSlots = ((al_truthy(countedP) && (align === 16n) && (al_mod(al_wrap((1n + nGcRaw)), 2n) === 1n)) ? al_wrap((nGcRaw + 1n)) : nGcRaw);
  const savedRoots = (al_truthy(countedP) ? xaAirRaMkSavedRootSlots(savedRootNames, 0n, null) : savedRootNames);
  const rlay = xaAirRaRawLayoutStats(0n, rawNextS, rawSizes, 0n, 0n);
  const n16 = head(rlay);
  const n8 = tail(rlay);
  const effAlign = ((n16 > 0n) ? xaAirRaMax2(16n, align) : align);
  const spillRawBytes = al_wrap((al_wrap((16n * n16)) + al_wrap((8n * n8))));
  const saveRawBytes = al_wrap((8n * al_wrap(((al_truthy(countedP) ? 0n : kRoots) + al_wrap((xaListLen(savedRawsave) + xaListLen(savedFpsave)))))));
  const rawBytes = xaAirRaAlignUp(al_wrap((spillRawBytes + saveRawBytes)), effAlign);
  const hdrGcBytes = (al_truthy(countedP) ? al_wrap((8n * al_wrap((1n + nGcSlots)))) : 0n);
  const totalFrameBytes = xaAirRaAlignUp(al_wrap((hdrGcBytes + rawBytes)), effAlign);
  const flagRanges = xaAirRaIvinfoFlagRanges(ivinfo);
  const blkSpans = xaAirRaIvinfoBlkSpans(ivinfo);
  const moves = (al_truthy(needMovesP) ? xaAirRaLowerConstraintsBlks(blks, order, blkSpans, finalLocMap, flagRanges, null) : null);
  const aeList = xaAirRaIvinfoArenaExits(ivinfo);
  const scrubPlan = ((aeList === null) ? null : xaAirRaBuildScrubPlan(aeList, ivs, finalLocMap, target, null));
  const parcopies = ((al_truthy(skipParcopyP) || (!(al_truthy(xaAirRaHasAnyEcsP(order, blks))))) ? null : (() => {
  const resv = xaAirRaTgtReserved(target);
  const tmpReg = ((resv === null) ? "r11" : head(resv));
  const vrepM = xaAirRaBuildSimdVrepMap(vregs, 0n, nv, new Map());
  return xaAirRaResolveAllParcopies(order, blks, finalLocMap, vrepM, tmpReg, null);
})());
  return [sym("ra-result"), mode, xaAirRaTgtName(target), finalLocMap, finalLocVec, countedP, nGcSlots, savedRoots, savedRawsave, savedFpsave, rawBytes, totalFrameBytes, scrubPlan, parcopies, moves, order, ivinfo, nth(0n, splan)];
}

export function xaAirRaFinalizeFrameAndResOpt(mode: unknown, mfn: unknown, target: unknown, order: unknown, ivinfo: unknown, ivs: unknown, locMap: unknown, gcNext: unknown, rawNext: unknown, rawSizes: unknown, skipParcopyP: unknown): unknown {
  return xaAirRaFinalizeFrameAndResOpts(mode, mfn, target, order, ivinfo, ivs, locMap, gcNext, rawNext, rawSizes, skipParcopyP, true);
}

/** Standard frame-finalization entry point with full edge-copy resolution enabled. */
export function xaAirRaFinalizeFrameAndRes(mode: unknown, mfn: unknown, target: unknown, order: unknown, ivinfo: unknown, ivs: unknown, locMap: unknown, gcNext: unknown, rawNext: unknown, rawSizes: unknown): unknown {
  return xaAirRaFinalizeFrameAndResOpts(mode, mfn, target, order, ivinfo, ivs, locMap, gcNext, rawNext, rawSizes, null, true);
}

/** Accumulates 16-byte-aligned stack offsets for constant-sized `l.alloca` instructions in one AIR block. */
export function xaAirRaScanAllocasInsts(insts: unknown, i: unknown, n: unknown, tot: unknown, offsM: unknown): unknown {
  if ((i >= n)) {
    return cons(tot, offsM);
  } else {
    const inst = xaAirVInstAt(insts, i);
    const opstr = String(xaAirInstOp(inst));
    if (al_equal(opstr, "l.alloca")) {
      const dsts = xaAirInstDsts(inst);
      const args = xaAirInstArgs(inst);
      const d0 = (pairp(dsts) ? xaAirVDstName(head(dsts)) : null);
      const a0 = (pairp(args) ? head(args) : null);
      const sz = (((!(a0 === null)) && al_eq(xaAirVOpTag(a0), sym("imm-i"))) ? xaAirVOpArg1(a0) : 0n);
      const asz = ((sz > 0n) ? xaAirRaAlignUp(sz, 16n) : 0n);
      if (((!(d0 === null)) && (asz > 0n))) {
        return xaAirRaScanAllocasInsts(insts, al_wrap((i + 1n)), n, al_wrap((tot + asz)), mapPut(offsM, d0, tot));
      } else {
        return xaAirRaScanAllocasInsts(insts, al_wrap((i + 1n)), n, tot, offsM);
      }
    } else {
      return xaAirRaScanAllocasInsts(insts, al_wrap((i + 1n)), n, tot, offsM);
    }
  }
}

/** Scans all AIR blocks to compute total static `l.alloca` bytes and per-destination stack offsets. */
export function xaAirRaScanAllocasBlks(blocks: unknown, b: unknown, nb: unknown, tot: unknown, offsM: unknown): unknown {
  if ((b >= nb)) {
    return cons(tot, offsM);
  } else {
    const blk = xaAirVBlkAt(blocks, b);
    const insts = xaAirBlkInsts(blk);
    const res = xaAirRaScanAllocasInsts(insts, 0n, xaAirVNinsts(insts), tot, offsM);
    return xaAirRaScanAllocasBlks(blocks, al_wrap((b + 1n)), nb, head(res), tail(res));
  }
}

/** Entry point computing `(total-bytes . dst-offset-map)` for fixed-size `l.alloca` buffers in an AIR function. */
export function xaAirRaScanAllocas(fn: unknown): unknown {
  const blocks = xaAirFnBlocks(fn);
  return xaAirRaScanAllocasBlks(blocks, 0n, xaAirVNblks(blocks), 0n, new Map());
}

/** Detects trivial single-block functions (no edges, edge copies, or catch) that can bypass RPO and liveness. */
export function xaAirRaSingleBlkP(mfn: unknown): unknown {
  const blks = xaAirRaMfnBlks(mfn);
  if ((!(al_len(blks) === 1n))) {
    return null;
  } else {
    const blk0 = al_vec_ref(blks, 0n);
    return (al_bool((xaAirRaMblkSuccs(blk0) === null)) && (al_bool((xaAirRaMblkEdgeCopies(blk0) === null)) && (al_bool((xaAirRaMfnHasCatch(mfn) === null)) && al_bool((!al_truthy(xaAirRaMblkHandlerP(blk0)))))));
  }
}

/** Returns true if a call has any overflow/unfixed use operand requiring backend staging slots. */
export function xaAirRaUsesHasUnfixedP(uses: unknown): unknown {
  if ((uses === null)) {
    return null;
  } else {
    const con = xaAirRaOpndCon(head(uses));
    if ((pairp(con) && al_eq(head(con), sym("fixed")))) {
      return xaAirRaUsesHasUnfixedP(tail(uses));
    } else {
      return true;
    }
  }
}

/** Checks whether any instruction in a block may need backend staging slots (which prevents unlocking root regs for raw ints). */
export function xaAirRaInstsMayStageP(minsts: unknown, i: unknown, n: unknown): unknown {
  if ((i >= n)) {
    return null;
  } else {
    const mi = al_vec_ref(minsts, i);
    const op = xaAirRaMinstOp(mi);
    const fl = xaAirRaMinstFlags(mi);
    if ((al_equal(op, "tailcall.clo") || (al_equal(op, "tailcall.rt") && ((!((fl & 1n) === 0n)) || al_truthy(xaAirRaUsesHasUnfixedP(xaAirRaMinstUses(mi))))) || (al_equal(op, "trap") && (!((fl & 1n) === 0n))) || al_equal(op, "call.clo") || (al_equal(op, "call.rt") && al_truthy(xaAirRaUsesHasUnfixedP(xaAirRaMinstUses(mi)))) || al_equal(op, "h.mv.call") || al_equal(op, "h.arena.exit") || al_equal(op, "h.clo.new") || al_equal(op, "l.alloc") || al_equal(op, "l.alloc.fill"))) {
      return true;
    } else {
      return xaAirRaInstsMayStageP(minsts, al_wrap((i + 1n)), n);
    }
  }
}

/** Scans all MIR blocks to detect whether any instruction requires backend argument/call staging. */
export function xaAirRaBlksMayStageP(blks: unknown, i: unknown, n: unknown): unknown {
  if ((i >= n)) {
    return null;
  } else {
    const minsts = xaAirRaMblkMinsts(al_vec_ref(blks, i));
    if (al_truthy(xaAirRaInstsMayStageP(minsts, 0n, al_len(minsts)))) {
      return true;
    } else {
      return xaAirRaBlksMayStageP(blks, al_wrap((i + 1n)), n);
    }
  }
}

/** Returns true if the MIR function contains ops that may stage through root-reserved areas. */
export function xaAirRaMfnMayStageP(mfn: unknown): unknown {
  const blks = xaAirRaMfnBlks(mfn);
  return xaAirRaBlksMayStageP(blks, 0n, al_len(blks));
}

/** True when no vreg used by minsts[i..n) is live into the block (each use reads a value defined earlier in it). */
export function xaAirRaMinstsNoLiveInP(minsts: unknown, i: unknown, n: unknown, defs: unknown): unknown {
  if ((i >= n)) {
    return true;
  } else {
    const mi = al_vec_ref(minsts, i);
    if (al_truthy(xaAirRaOpndsDefinedP(xaAirRaMinstUses(mi), defs))) {
      return xaAirRaMinstsNoLiveInP(minsts, al_wrap((i + 1n)), n, xaAirRaOpndsAddDefs(xaAirRaMinstDefs(mi), defs));
    } else {
      return null;
    }
  }
}

/** True when every operand's vreg is in the `defs` set. */
export function xaAirRaOpndsDefinedP(opnds: unknown, defs: unknown): unknown {
  if ((opnds === null)) {
    return true;
  } else if (defs.has(xaAirRaOpndVid(head(opnds)))) {
    return xaAirRaOpndsDefinedP(tail(opnds), defs);
  } else {
    return null;
  }
}

/** Adds every operand's vreg to the `defs` set. */
export function xaAirRaOpndsAddDefs(opnds: unknown, defs: unknown): unknown {
  if ((opnds === null)) {
    return defs;
  } else {
    return xaAirRaOpndsAddDefs(tail(opnds), mapPut(defs, xaAirRaOpndVid(head(opnds)), true));
  }
}

/**
 * A non-entry, non-handler cold block with no successors, parameters or live-in vregs (an error exit such as a
 * never-returning runtime call then `ret nil`, or a bare `trap`): moving it to the end lengthens no live interval.
 */
export function xaAirRaSinkableExitP(blk: unknown, bid: unknown): unknown {
  return ((!(bid === 0n)) ? ((xaAirRaMblkSuccs(blk) === null) ? ((xaAirRaMblkParams(blk) === null) ? ((!al_truthy(xaAirRaMblkHandlerP(blk))) ? (al_truthy(xaAirRaRpoColdBlkP(blk)) ? (() => {
  const minsts = xaAirRaMblkMinsts(blk);
  return xaAirRaMinstsNoLiveInP(minsts, 0n, al_len(minsts), new Map());
})() : null) : null) : null) : null) : null);
}

/** Stable partition of a block order into the kept blocks followed by the sinkable exit blocks. */
export function xaAirRaSinkExitsLoop(ord: unknown, blks: unknown, keep: unknown, sink: unknown): unknown {
  if ((ord === null)) {
    if ((sink === null)) {
      return reverse(keep);
    } else {
      return xaAppendFast(reverse(keep), reverse(sink));
    }
  } else {
    const bid = head(ord);
    if (al_truthy(xaAirRaSinkableExitP(al_vec_ref(blks, bid), bid))) {
      return xaAirRaSinkExitsLoop(tail(ord), blks, keep, cons(bid, sink));
    } else {
      return xaAirRaSinkExitsLoop(tail(ord), blks, cons(bid, keep), sink);
    }
  }
}

/**
 * Single-pass partition sinking use-free cold exits to the end while collecting cold trap exits that read live-in
 * values (reusing `cold-v` so neither `rpo-cold-blk-p` nor `minsts-no-live-in-p` runs twice on the same block).
 */
export function xaAirRaSinkExitsAndTrapsLoop(ord: unknown, blks: unknown, coldV: unknown, keep: unknown, sink: unknown, traps: unknown): unknown {
  if ((ord === null)) {
    return cons(((sink === null) ? reverse(keep) : xaAppendFast(reverse(keep), reverse(sink))), reverse(traps));
  } else {
    const bid = head(ord);
    const blk = al_vec_ref(blks, bid);
    if (((!(bid === 0n)) && al_truthy(al_vec_ref(coldV, bid)) && (xaAirRaMblkSuccs(blk) === null) && (xaAirRaMblkParams(blk) === null) && (!al_truthy(xaAirRaMblkHandlerP(blk))))) {
      const minsts = xaAirRaMblkMinsts(blk);
      const nm = al_len(minsts);
      if (al_truthy(xaAirRaMinstsNoLiveInP(minsts, 0n, nm, new Map()))) {
        return xaAirRaSinkExitsAndTrapsLoop(tail(ord), blks, coldV, keep, cons(bid, sink), traps);
      } else {
        const tm = ((nm > 0n) ? al_vec_ref(minsts, al_wrap((nm - 1n))) : null);
        const trapCandP = (al_bool((!(tm === null))) && (al_equal(xaAirRaMinstOp(tm), "trap") && al_bool((!(al_truthy(xaAirRaMinstsFlagP(minsts, 0n, nm, 243n)))))));
        return xaAirRaSinkExitsAndTrapsLoop(tail(ord), blks, coldV, cons(bid, keep), sink, (al_truthy(trapCandP) ? cons(bid, traps) : traps));
      }
    } else {
      return xaAirRaSinkExitsAndTrapsLoop(tail(ord), blks, coldV, cons(bid, keep), sink, traps);
    }
  }
}

/** Builds `(hoisted-set . pred -> reversed list of hoisted trap blocks)` solely from pre-filtered trap candidates. */
export function xaAirRaTrapHoistCands(cands: unknown, preds: unknown, hset: unknown, pm: unknown): unknown {
  if ((cands === null)) {
    return cons(hset, pm);
  } else {
    const bid = head(cands);
    const p = preds.get(bid);
    if ((numberp(p) && (p >= 0n))) {
      return xaAirRaTrapHoistCands(tail(cands), preds, mapPut(hset, bid, true), mapPut(pm, p, cons(bid, pm.get(p))));
    } else {
      return xaAirRaTrapHoistCands(tail(cands), preds, hset, pm);
    }
  }
}

/**
 * RA/emission block order: reverse postorder with use-free cold exits last (their calls leave hot intervals) and cold
 * traps reading live values right after their only predecessor (e.g. a failed parameter guard ends its live range).
 */
export function xaAirRaLinOrder(mfn: unknown): unknown {
  const blks = xaAirRaMfnBlks(mfn);
  const rc = xaAirRaRpoOrderWithCold(mfn);
  const sr = xaAirRaSinkExitsAndTrapsLoop(head(rc), blks, tail(rc), null, null, null);
  const ord0 = head(sr);
  const traps = tail(sr);
  if ((traps === null)) {
    return ord0;
  } else {
    const preds = xaAirRaUniquePredsLoop(blks, 0n, al_len(blks), new Map());
    const hm = xaAirRaTrapHoistCands(traps, preds, new Map(), new Map());
    if ((al_len(head(hm)) === 0n)) {
      return ord0;
    } else {
      return xaAirRaHoistTrapsLoop(ord0, head(hm), tail(hm), null);
    }
  }
}

/** Maps each block id to its only predecessor, or -1 when it has several (from every block's successor list). */
export function xaAirRaUniquePredsLoop(blks: unknown, i: unknown, n: unknown, m: unknown): unknown {
  if ((i >= n)) {
    return m;
  } else {
    return xaAirRaUniquePredsLoop(blks, al_wrap((i + 1n)), n, xaAirRaUniquePredsSuccs(xaAirRaMblkSuccs(al_vec_ref(blks, i)), i, m));
  }
}

/** Records predecessor `p` for each successor in `succs` (a second distinct predecessor turns the entry into -1). */
export function xaAirRaUniquePredsSuccs(succs: unknown, p: unknown, m: unknown): unknown {
  if ((succs === null)) {
    return m;
  } else {
    const s = head(succs);
    const cur = m.get(s);
    return xaAirRaUniquePredsSuccs(tail(succs), p, ((cur === null) ? mapPut(m, s, p) : ((cur === p) ? m : mapPut(m, s, -1n))));
  }
}

/**
 * A cold `trap` exit reading live-in values, with one predecessor, no successors, parameters or handler role, and
 * no call/safepoint/arena/catch op (flags 243): moving it after its predecessor makes no interval cross a call.
 */
export function xaAirRaHoistableTrapP(blk: unknown, bid: unknown, preds: unknown): unknown {
  const minsts = xaAirRaMblkMinsts(blk);
  const nm = al_len(minsts);
  const tm = ((nm > 0n) ? al_vec_ref(minsts, al_wrap((nm - 1n))) : null);
  const p = preds.get(bid);
  return ((!(bid === 0n)) ? ((!(tm === null)) ? (al_equal(xaAirRaMinstOp(tm), "trap") ? ((xaAirRaMblkSuccs(blk) === null) ? ((xaAirRaMblkParams(blk) === null) ? ((!al_truthy(xaAirRaMblkHandlerP(blk))) ? (al_truthy(xaAirRaRpoColdBlkP(blk)) ? (numberp(p) && (al_bool((p >= 0n)) && (al_bool((!(al_truthy(xaAirRaMinstsFlagP(minsts, 0n, nm, 243n))))) && al_bool((!(al_truthy(xaAirRaMinstsNoLiveInP(minsts, 0n, nm, new Map())))))))) : null) : null) : null) : null) : null) : null) : null);
}

/** True when some MIR instruction in minsts[i..n) has a bit of `mask` set in its flags. */
export function xaAirRaMinstsFlagP(minsts: unknown, i: unknown, n: unknown, mask: unknown): unknown {
  if ((i >= n)) {
    return null;
  } else if ((!((xaAirRaMinstFlags(al_vec_ref(minsts, i)) & mask) === 0n))) {
    return true;
  } else {
    return xaAirRaMinstsFlagP(minsts, al_wrap((i + 1n)), n, mask);
  }
}

/** Collects (hoisted-set . pred -> reversed list of hoisted trap blocks) over a block order. */
export function xaAirRaTrapHoistMap(ord: unknown, blks: unknown, preds: unknown, hset: unknown, pm: unknown): unknown {
  if ((ord === null)) {
    return cons(hset, pm);
  } else {
    const bid = head(ord);
    if (al_truthy(xaAirRaHoistableTrapP(al_vec_ref(blks, bid), bid, preds))) {
      const p = preds.get(bid);
      return xaAirRaTrapHoistMap(tail(ord), blks, preds, mapPut(hset, bid, true), mapPut(pm, p, cons(bid, pm.get(p))));
    } else {
      return xaAirRaTrapHoistMap(tail(ord), blks, preds, hset, pm);
    }
  }
}

/** Rebuilds a block order placing each hoisted trap block right after its predecessor (in original relative order). */
export function xaAirRaHoistTrapsLoop(ord: unknown, hset: unknown, pm: unknown, acc: unknown): unknown {
  if ((ord === null)) {
    return reverse(acc);
  } else {
    const bid = head(ord);
    if (hset.has(bid)) {
      return xaAirRaHoistTrapsLoop(tail(ord), hset, pm, acc);
    } else {
      const hs = pm.get(bid);
      return xaAirRaHoistTrapsLoop(tail(ord), hset, pm, ((hs === null) ? cons(bid, acc) : xaAppendFast(hs, cons(bid, acc))));
    }
  }
}

/** Computes the entry-block parameter register preference map for `mfn` on `target`, or `nil` when none apply. */
export function xaAirRaEntryParamPrefMap(mfn: unknown, target: unknown): unknown {
  const blks = xaAirRaMfnBlks(mfn);
  const params = ((al_len(blks) > 0n) ? xaAirRaMblkParams(al_vec_ref(blks, 0n)) : null);
  if ((params === null)) {
    return null;
  } else {
    return xaAirRaParamPrefs(params, xaAirRaMfnVregs(mfn), target, 0n, 0n, new Map());
  }
}

/** Main full linear-scan register allocator: runs RPO, liveness (with fast-mode DoS fallback), intervals, allocation, and frame finalization. */
export function xaAirRaAllocateOpts(mfn: unknown, target: unknown, needMovesP: unknown): unknown {
  if (al_truthy(xaAirRaSingleBlkP(mfn))) {
    const order = [0n];
    const emptyV = xaAirListToVec([null]);
    const prefM = xaAirRaEntryParamPrefMap(mfn, target);
    const ivinfo = xaAirRaBuildIntervalsWithPrefs(mfn, order, emptyV, emptyV, true, prefM);
    const ivs = xaAirRaIvinfoIvs(ivinfo);
    const sortedIvs = xaAirRaSort(ivs, sym("iv-start"));
    const clobMap = xaAirRaBuildClobMap(target, xaAirRaIvinfoSafepoints(ivinfo), xaAirRaIvinfoCalls(ivinfo), xaAirRaIvinfoClobbers(ivinfo));
    const allowGcP = (al_bool((!(xaAirRaMfnHasSafepoint(mfn) === null))) || (al_bool((!(xaAirRaIvinfoSafepoints(ivinfo) === null))) || al_bool((!(xaAirRaIvinfoCsps(ivinfo) === null)))));
    const allowRawRootP = (al_bool((!al_truthy(allowGcP))) && al_bool((!al_truthy(xaAirRaMfnMayStageP(mfn)))));
    const initSt = [new Map(), new Map(), null, null, 0n, null, null, 0n, new Map(), null];
    const st = xaAirRaLsLoop(sortedIvs, target, clobMap, allowGcP, allowRawRootP, null, order, xaAirRaMfnBlks(mfn), initSt);
    return xaAirRaFinalizeFrameAndResOpts(sym("full"), mfn, target, order, ivinfo, ivs, al_vec_ref(st, 0n), al_vec_ref(st, 4n), al_vec_ref(st, 7n), al_vec_ref(st, 8n), true, needMovesP);
  } else {
    const order = xaAirRaLinOrder(mfn);
    const liv = xaAirRaLiveness(mfn, order, 0n);
    if ((!(nth(3n, liv) === null))) {
      return xaAirRaAllocateFastOpts(mfn, target, needMovesP);
    } else {
      const liveIn = nth(0n, liv);
      const liveOut = nth(1n, liv);
      const prefM = xaAirRaEntryParamPrefMap(mfn, target);
      const ivinfo = xaAirRaBuildIntervalsWithPrefs(mfn, order, liveIn, liveOut, null, prefM);
      const ivs = xaAirRaIvinfoIvs(ivinfo);
      const sortedIvs = xaAirRaSort(ivs, sym("iv-start"));
      const clobMap = xaAirRaBuildClobMap(target, xaAirRaIvinfoSafepoints(ivinfo), xaAirRaIvinfoCalls(ivinfo), xaAirRaIvinfoClobbers(ivinfo));
      const allowGcP = (al_bool((!(xaAirRaMfnHasSafepoint(mfn) === null))) || (al_bool((!(xaAirRaMfnHasCatch(mfn) === null))) || (al_bool((!(xaAirRaIvinfoSafepoints(ivinfo) === null))) || al_bool((!(xaAirRaIvinfoCsps(ivinfo) === null))))));
      const allowRawRootP = (al_bool((!al_truthy(allowGcP))) && al_bool((!al_truthy(xaAirRaMfnMayStageP(mfn)))));
      const einM = ((al_len(ivinfo) > 11n) ? al_vec_ref(ivinfo, 11n) : null);
      const initSt = [new Map(), new Map(), null, null, 0n, null, null, 0n, new Map(), sym("lazy")];
      const st = xaAirRaLsLoop(sortedIvs, target, clobMap, allowGcP, allowRawRootP, einM, order, xaAirRaMfnBlks(mfn), initSt);
      return xaAirRaFinalizeFrameAndResOpts(sym("full"), mfn, target, order, ivinfo, ivs, al_vec_ref(st, 0n), al_vec_ref(st, 4n), al_vec_ref(st, 7n), al_vec_ref(st, 8n), null, needMovesP);
    }
  }
}

export function xaAirRaAllocate(mfn: unknown, target: unknown): unknown {
  return xaAirRaAllocateOpts(mfn, target, true);
}

/** Marks all vregs participating in a block's edge copies as cross-block so the fast allocator assigns them slots. */
export function xaAirRaFastMarkEcs(ecs: unknown, crossM: unknown): unknown {
  if ((ecs === null)) {
    return crossM;
  } else {
    const pairs = nth(1n, head(ecs));
    return xaAirRaFastMarkEcs(tail(ecs), xaAirRaFastMarkEcPairs(pairs, crossM));
  }
}

/** Adds both destination and source vregs of edge-copy pairs into the cross-block spill map. */
export function xaAirRaFastMarkEcPairs(pairs: unknown, crossM: unknown): unknown {
  if ((pairs === null)) {
    return crossM;
  } else {
    const p = head(pairs);
    const cm1 = mapPut(mapPut(crossM, tail(p), true), head(p), true);
    return xaAirRaFastMarkEcPairs(tail(pairs), cm1);
  }
}

/** Single-pass O(N) use scanner detecting cross-block, safepoint-crossing, and call-crossing vregs without liveness fixpoint. */
export function xaAirRaFastScanUses(uses: unknown, ipos: unknown, bid: unknown, spCnt: unknown, callCnt: unknown, defBlk: unknown, crossM: unknown, spCrossM: unknown, callCrossM: unknown, defSpM: unknown, defCallM: unknown, fixedM: unknown, spans: unknown): unknown {
  if ((uses === null)) {
    return [crossM, spCrossM, callCrossM, fixedM, spans];
  } else {
    const u = head(uses);
    const vid = xaAirRaOpndVid(u);
    const con = xaAirRaOpndCon(u);
    const db = defBlk.get(vid);
    const crossP = (al_bool((db === null)) || al_bool((!(db === bid))));
    const cm1 = (al_truthy(crossP) ? mapPut(crossM, vid, true) : crossM);
    const dsp = defSpM.get(vid);
    const dc = defCallM.get(vid);
    const spm1 = (((!(dsp === null)) && (spCnt > dsp)) ? mapPut(spCrossM, vid, true) : spCrossM);
    const clm1 = (((!(dc === null)) && (callCnt > dc)) ? mapPut(callCrossM, vid, true) : callCrossM);
    const fm1 = ((pairp(con) && al_eq(head(con), sym("fixed")) && (!fixedM.has(vid))) ? mapPut(fixedM, vid, nth(1n, con)) : fixedM);
    const sp1 = xaAirRaIvExtendSpan(vid, ipos, spans);
    return xaAirRaFastScanUses(tail(uses), ipos, bid, spCnt, callCnt, defBlk, cm1, spm1, clm1, defSpM, defCallM, fm1, sp1);
  }
}

/** Single-pass O(N) def scanner recording defining block, safepoint/call counters, arena region, and non-SSA redefinitions. */
export function xaAirRaFastScanDefs(defs: unknown, ipos: unknown, bid: unknown, spCnt: unknown, callCnt: unknown, curRid: unknown, defBlk: unknown, crossM: unknown, defSpM: unknown, defCallM: unknown, arenaM: unknown, fixedM: unknown, spans: unknown): unknown {
  if ((defs === null)) {
    return [defBlk, crossM, defSpM, defCallM, arenaM, fixedM, spans];
  } else {
    const d = head(defs);
    const vid = xaAirRaOpndVid(d);
    const con = xaAirRaOpndCon(d);
    const dpos = (al_eq(con, sym("early")) ? ipos : al_wrap((ipos + 1n)));
    const cm1 = (defBlk.has(vid) ? mapPut(crossM, vid, true) : crossM);
    const db1 = mapPut(defBlk, vid, bid);
    const dsp1 = mapPut(defSpM, vid, spCnt);
    const dc1 = mapPut(defCallM, vid, callCnt);
    const am1 = ((!(curRid === null)) ? mapPut(arenaM, vid, curRid) : arenaM);
    const fm1 = ((pairp(con) && al_eq(head(con), sym("fixed")) && (!fixedM.has(vid))) ? mapPut(fixedM, vid, nth(1n, con)) : fixedM);
    const sp1 = xaAirRaIvExtendSpan(vid, dpos, spans);
    return xaAirRaFastScanDefs(tail(defs), ipos, bid, spCnt, callCnt, curRid, db1, cm1, dsp1, dc1, am1, fm1, sp1);
  }
}

/** Scans one block's instructions in O(N) to gather spans, crossing flags, flag ranges, safepoints, calls, and arena exits. */
export function xaAirRaFastScanInsts(minsts: unknown, i: unknown, n: unknown, blkStart: unknown, bid: unknown, idMap: unknown, spCnt: unknown, callCnt: unknown, astk: unknown, flagOpen: unknown, defBlk: unknown, crossM: unknown, spCrossM: unknown, callCrossM: unknown, defSpM: unknown, defCallM: unknown, arenaM: unknown, fixedM: unknown, spans: unknown, frAcc: unknown, spAcc: unknown, callAcc: unknown, clobAcc: unknown, aeAcc: unknown, fclobAcc: unknown): unknown {
  if ((i >= n)) {
    const blkEnd = al_wrap((blkStart + al_wrap((2n * al_wrap((n + 1n))))));
    const frAcc1 = ((flagOpen === null) ? frAcc : cons(cons(flagOpen, blkEnd), frAcc));
    return [blkEnd, defBlk, crossM, spCrossM, callCrossM, defSpM, defCallM, arenaM, fixedM, spans, frAcc1, spAcc, callAcc, clobAcc, aeAcc, fclobAcc];
  } else {
    const ipos = al_wrap((blkStart + al_wrap((2n * al_wrap((i + 1n))))));
    const mi = al_vec_ref(minsts, i);
    const uses = xaAirRaMinstUses(mi);
    const defs = xaAirRaMinstDefs(mi);
    const clobs = xaAirRaMinstClobbers(mi);
    const fl = xaAirRaMinstFlags(mi);
    const tcallP = (((fl & 3n) === 0n) ? null : xaAirVTailcallOpP(xaAirRaMinstOp(mi)));
    const spP = (al_bool((!al_truthy(tcallP))) && al_bool((!((fl & 1n) === 0n))));
    const callP = (al_bool((!al_truthy(tcallP))) && al_bool((!((fl & 2n) === 0n))));
    const fdefP = al_bool((!((fl & 4n) === 0n)));
    const fuseP = al_bool((!((fl & 8n) === 0n)));
    const aenterP = al_bool((!((fl & 16n) === 0n)));
    const aexitP = al_bool((!((fl & 32n) === 0n)));
    const fclobAcc1 = (((!(flagOpen === null)) && (!al_truthy(fuseP)) && (al_truthy(fdefP) || al_truthy(callP) || al_truthy(xaAirRaInListP("flags", clobs)))) ? cons(ipos, fclobAcc) : fclobAcc);
    const frAcc1 = ((al_truthy(fuseP) && (!(flagOpen === null))) ? cons(cons(flagOpen, ipos), frAcc) : frAcc);
    const flagOpen1 = (al_truthy(fdefP) ? ipos : (al_truthy(fuseP) ? null : flagOpen));
    const ur = xaAirRaFastScanUses(uses, ipos, bid, spCnt, callCnt, defBlk, crossM, spCrossM, callCrossM, defSpM, defCallM, fixedM, spans);
    const cross1 = nth(0n, ur);
    const spCross1 = nth(1n, ur);
    const callCross1 = nth(2n, ur);
    const fixed1 = nth(3n, ur);
    const spans1 = nth(4n, ur);
    const spCnt1 = (al_truthy(spP) ? al_wrap((spCnt + 1n)) : spCnt);
    const callCnt1 = (al_truthy(callP) ? al_wrap((callCnt + 1n)) : callCnt);
    const closingRid = ((al_truthy(aexitP) && pairp(astk)) ? head(astk) : null);
    const astkAfterExit = ((al_truthy(aexitP) && pairp(astk)) ? tail(astk) : astk);
    const defRid = (pairp(astkAfterExit) ? head(astkAfterExit) : null);
    const dr = xaAirRaFastScanDefs(defs, ipos, bid, spCnt1, callCnt1, defRid, defBlk, cross1, defSpM, defCallM, arenaM, fixed1, spans1);
    const defBlk1 = nth(0n, dr);
    const cross2 = nth(1n, dr);
    const defSp1 = nth(2n, dr);
    const defCall1 = nth(3n, dr);
    const arena1 = nth(4n, dr);
    const fixed2 = nth(5n, dr);
    const spans2 = nth(6n, dr);
    const astkNext = (al_truthy(aenterP) ? (() => {
  const rid0 = idMap.get(xaAirRaArenaIdKey(bid, i));
  const rid = ((rid0 === null) ? 1n : rid0);
  return cons(rid, astkAfterExit);
})() : astkAfterExit);
    const spAcc1 = (al_truthy(spP) ? cons(ipos, spAcc) : spAcc);
    const callAcc1 = (al_truthy(callP) ? cons(ipos, callAcc) : callAcc);
    const clobAcc1 = ((clobs === null) ? clobAcc : cons(cons(ipos, clobs), clobAcc));
    const aeAcc1 = (al_truthy(aexitP) ? cons([ipos, xaAirRaLivOpndsVids(defs, null), closingRid], aeAcc) : aeAcc);
    return xaAirRaFastScanInsts(minsts, al_wrap((i + 1n)), n, blkStart, bid, idMap, spCnt1, callCnt1, astkNext, flagOpen1, defBlk1, cross2, spCross1, callCross1, defSp1, defCall1, arena1, fixed2, spans2, frAcc1, spAcc1, callAcc1, clobAcc1, aeAcc1, fclobAcc1);
  }
}

/** Marks block parameters as cross-block (forcing dedicated slots) and records their entry spans and arena region. */
export function xaAirRaFastScanParams(params: unknown, bid: unknown, spCnt: unknown, callCnt: unknown, blkStart: unknown, inRid: unknown, defBlk: unknown, crossM: unknown, defSpM: unknown, defCallM: unknown, arenaM: unknown, spans: unknown): unknown {
  if ((params === null)) {
    return [defBlk, crossM, defSpM, defCallM, arenaM, spans];
  } else {
    const vid = head(params);
    const sp1 = xaAirRaIvExtendSpan(vid, blkStart, xaAirRaIvExtendSpan(vid, al_wrap((blkStart + 1n)), spans));
    return xaAirRaFastScanParams(tail(params), bid, spCnt, callCnt, blkStart, inRid, mapPut(defBlk, vid, bid), mapPut(crossM, vid, true), mapPut(defSpM, vid, spCnt), mapPut(defCallM, vid, callCnt), ((!(inRid === null)) ? mapPut(arenaM, vid, inRid) : arenaM), sp1);
  }
}

/** Walks blocks in RPO order to collect all single-pass metadata needed by the O(N) fast allocator. */
export function xaAirRaFastScanBlks(blks: unknown, ord: unknown, idMap: unknown, arenaIn: unknown, curPos: unknown, defBlk: unknown, crossM: unknown, spCrossM: unknown, callCrossM: unknown, defSpM: unknown, defCallM: unknown, arenaM: unknown, fixedM: unknown, spans: unknown, frAcc: unknown, spAcc: unknown, callAcc: unknown, clobAcc: unknown, aeAcc: unknown, fclobAcc: unknown, blkSpans: unknown): unknown {
  if ((ord === null)) {
    return [defBlk, crossM, spCrossM, callCrossM, arenaM, fixedM, spans, reverse(frAcc), reverse(spAcc), reverse(callAcc), reverse(clobAcc), reverse(aeAcc), reverse(fclobAcc), blkSpans];
  } else {
    const bid = head(ord);
    const blk = al_vec_ref(blks, bid);
    const blkStart = curPos;
    const astk = arenaIn.get(bid);
    const inRid = (pairp(astk) ? head(astk) : null);
    const pr = xaAirRaFastScanParams(xaAirRaMblkParams(blk), bid, 0n, 0n, blkStart, inRid, defBlk, crossM, defSpM, defCallM, arenaM, spans);
    const cm1 = xaAirRaFastMarkEcs(xaAirRaMblkEdgeCopies(blk), nth(1n, pr));
    const minsts = xaAirRaMblkMinsts(blk);
    const ir = xaAirRaFastScanInsts(minsts, 0n, al_len(minsts), blkStart, bid, idMap, 0n, 0n, astk, null, nth(0n, pr), cm1, spCrossM, callCrossM, nth(2n, pr), nth(3n, pr), nth(4n, pr), fixedM, nth(5n, pr), frAcc, spAcc, callAcc, clobAcc, aeAcc, fclobAcc);
    const blkEnd = nth(0n, ir);
    const bs1 = mapPut(blkSpans, bid, cons(blkStart, blkEnd));
    return xaAirRaFastScanBlks(blks, tail(ord), idMap, arenaIn, blkEnd, nth(1n, ir), nth(2n, ir), nth(3n, ir), nth(4n, ir), nth(5n, ir), nth(6n, ir), nth(7n, ir), nth(8n, ir), nth(9n, ir), nth(10n, ir), nth(11n, ir), nth(12n, ir), nth(13n, ir), nth(14n, ir), nth(15n, ir), bs1);
  }
}

/** Pops the next unclobbered local scratch/FP register from a block's per-block register pool. */
export function xaAirRaFastPickLocal(pool: unknown, s: unknown, e: unknown, clobMap: unknown): unknown {
  if ((pool === null)) {
    return null;
  } else {
    const r = head(pool);
    if (al_truthy(xaAirRaRegClobberedP(r, s, e, clobMap))) {
      return xaAirRaFastPickLocal(tail(pool), s, e, clobMap);
    } else {
      return cons(r, tail(pool));
    }
  }
}

/** Assigns dedicated spill slots to cross-block/safepoint/call vregs and unique per-block scratch/FP regs to block-local vregs. */
export function xaAirRaFastAssignSafe(vregs: unknown, i: unknown, n: unknown, target: unknown, crossM: unknown, spCrossM: unknown, callCrossM: unknown, arenaM: unknown, fixedM: unknown, spans: unknown, defBlk: unknown, clobMap: unknown, allowGcP: unknown, locMap: unknown, gcNext: unknown, rawNext: unknown, rawSizes: unknown, ivAcc: unknown, blkPools: unknown): unknown {
  if ((i >= n)) {
    return [locMap, gcNext, rawNext, rawSizes, reverse(ivAcc)];
  } else {
    const vr = al_vec_ref(vregs, i);
    const vid = xaAirRaVregId(vr);
    const rep = xaAirRaVregRep(vr);
    const rk = xaAirRaRepKind(rep);
    const sph = spans.get(vid);
    const s = ((sph === null) ? -1n : head(sph));
    const e = ((sph === null) ? -1n : tail(sph));
    const crossBlkP = al_bool(crossM.has(vid));
    const crossSpP = (al_truthy(crossBlkP) ? crossBlkP : al_bool(spCrossM.has(vid)));
    const crossCallP = (al_truthy(crossBlkP) ? crossBlkP : al_bool(callCrossM.has(vid)));
    const abRid = arenaM.get(vid);
    const fixed = fixedM.get(vid);
    const iv = [vid, rep, s, e, crossSpP, crossCallP, fixed, null, abRid, crossBlkP, null, sym("span")];
    const myBlk0 = defBlk.get(vid);
    const myBlk = ((myBlk0 === null) ? -1n : myBlk0);
    const ph = blkPools.get(myBlk);
    const lscr = ((ph === null) ? xaAirRaTgtScratch(target) : head(ph));
    const lfp = ((ph === null) ? xaAirRaTgtFp(target) : tail(ph));
    if ((al_truthy(crossBlkP) || al_truthy(crossSpP) || al_truthy(crossCallP) || (s < 0n))) {
      if ((al_truthy(allowGcP) && al_eq(rk, sym("val")))) {
        return xaAirRaFastAssignSafe(vregs, al_wrap((i + 1n)), n, target, crossM, spCrossM, callCrossM, arenaM, fixedM, spans, defBlk, clobMap, allowGcP, mapPut(locMap, vid, [sym("gc-slot"), gcNext]), al_wrap((gcNext + 1n)), rawNext, rawSizes, cons(iv, ivAcc), blkPools);
      } else {
        const sz = (al_eq(rk, sym("simd")) ? 16n : 8n);
        return xaAirRaFastAssignSafe(vregs, al_wrap((i + 1n)), n, target, crossM, spCrossM, callCrossM, arenaM, fixedM, spans, defBlk, clobMap, allowGcP, mapPut(locMap, vid, [sym("raw-slot"), rawNext]), gcNext, al_wrap((rawNext + 1n)), mapPut(rawSizes, rawNext, sz), cons(iv, ivAcc), blkPools);
      }
    } else if ((al_eq(rk, sym("fp")) || al_eq(rk, sym("simd")))) {
      const pick = xaAirRaFastPickLocal(lfp, s, e, clobMap);
      if ((!(pick === null))) {
        return xaAirRaFastAssignSafe(vregs, al_wrap((i + 1n)), n, target, crossM, spCrossM, callCrossM, arenaM, fixedM, spans, defBlk, clobMap, allowGcP, mapPut(locMap, vid, head(pick)), gcNext, rawNext, rawSizes, cons(iv, ivAcc), mapPut(blkPools, myBlk, cons(lscr, tail(pick))));
      } else {
        const sz = (al_eq(rk, sym("simd")) ? 16n : 8n);
        return xaAirRaFastAssignSafe(vregs, al_wrap((i + 1n)), n, target, crossM, spCrossM, callCrossM, arenaM, fixedM, spans, defBlk, clobMap, allowGcP, mapPut(locMap, vid, [sym("raw-slot"), rawNext]), gcNext, al_wrap((rawNext + 1n)), mapPut(rawSizes, rawNext, sz), cons(iv, ivAcc), blkPools);
      }
    } else {
      const pick = xaAirRaFastPickLocal(lscr, s, e, clobMap);
      if ((!(pick === null))) {
        return xaAirRaFastAssignSafe(vregs, al_wrap((i + 1n)), n, target, crossM, spCrossM, callCrossM, arenaM, fixedM, spans, defBlk, clobMap, allowGcP, mapPut(locMap, vid, head(pick)), gcNext, rawNext, rawSizes, cons(iv, ivAcc), mapPut(blkPools, myBlk, cons(tail(pick), lfp)));
      } else if ((al_truthy(allowGcP) && al_eq(rk, sym("val")))) {
        return xaAirRaFastAssignSafe(vregs, al_wrap((i + 1n)), n, target, crossM, spCrossM, callCrossM, arenaM, fixedM, spans, defBlk, clobMap, allowGcP, mapPut(locMap, vid, [sym("gc-slot"), gcNext]), al_wrap((gcNext + 1n)), rawNext, rawSizes, cons(iv, ivAcc), blkPools);
      } else {
        return xaAirRaFastAssignSafe(vregs, al_wrap((i + 1n)), n, target, crossM, spCrossM, callCrossM, arenaM, fixedM, spans, defBlk, clobMap, allowGcP, mapPut(locMap, vid, [sym("raw-slot"), rawNext]), gcNext, al_wrap((rawNext + 1n)), mapPut(rawSizes, rawNext, 8n), cons(iv, ivAcc), blkPools);
      }
    }
  }
}

/** Strict O(N) fallback/sandbox register allocator requiring no backward liveness iteration while preserving all GC/ABI invariants. */
export function xaAirRaAllocateFastOpts(mfn: unknown, target: unknown, needMovesP: unknown): unknown {
  const blks = xaAirRaMfnBlks(mfn);
  const vregs = xaAirRaMfnVregs(mfn);
  const order = xaAirRaLinOrder(mfn);
  const acfg = xaAirRaComputeArenaCfg(blks, order);
  const idMap = head(acfg);
  const arenaIn = tail(acfg);
  const scan = xaAirRaFastScanBlks(blks, order, idMap, arenaIn, 0n, new Map(), new Map(), new Map(), new Map(), new Map(), new Map(), new Map(), new Map(), new Map(), null, null, null, null, null, null, new Map());
  const defBlk = nth(0n, scan);
  const crossM = nth(1n, scan);
  const spCrossM = nth(2n, scan);
  const callCrossM = nth(3n, scan);
  const arenaM = nth(4n, scan);
  const fixedM = nth(5n, scan);
  const spans = nth(6n, scan);
  const frList = nth(7n, scan);
  const spList = nth(8n, scan);
  const callList = nth(9n, scan);
  const clobList = nth(10n, scan);
  const aeList = nth(11n, scan);
  const fclobList = nth(12n, scan);
  const blkSpans = nth(13n, scan);
  const clobMap = xaAirRaBuildClobMap(target, spList, callList, clobList);
  const csps = xaAirRaCspPositions(order, blks, blkSpans, null);
  const allowGcP = (al_bool((!(xaAirRaMfnHasSafepoint(mfn) === null))) || (al_bool((!(xaAirRaMfnHasCatch(mfn) === null))) || (al_bool((!(spList === null))) || al_bool((!(csps === null))))));
  const ares = xaAirRaFastAssignSafe(vregs, 0n, al_len(vregs), target, crossM, spCrossM, callCrossM, arenaM, fixedM, spans, defBlk, clobMap, allowGcP, new Map(), 0n, 0n, new Map(), null, new Map());
  const ivs = nth(4n, ares);
  const ivinfo = [sym("ra-ivinfo"), ivs, frList, spList, callList, clobList, aeList, blkSpans, new Map(), fclobList, csps];
  return xaAirRaFinalizeFrameAndResOpts(sym("fast"), mfn, target, order, ivinfo, ivs, nth(0n, ares), nth(1n, ares), nth(2n, ares), nth(3n, ares), null, needMovesP);
}

export function xaAirRaAllocateFast(mfn: unknown, target: unknown): unknown {
  return xaAirRaAllocateFastOpts(mfn, target, true);
}

/**
 * Note: val in raw-slot is ONLY permitted when (not counted-p) (leaf/noalloc with zero safepoints & zero catch)
 * Raw values (raw-int/fp/simd) crossing EITHER safepoint OR call may NEVER use scratch or fp!
 */
export function xaAirRaChkLocAllowedP(rk: unknown, crossSp: unknown, crossCall: unknown, countedP: unknown, loc: unknown, target: unknown): unknown {
  if (al_eq(rk, sym("val"))) {
    if (al_truthy(xaAirRaGcSlotP(loc))) {
      return countedP;
    } else if (al_truthy(xaAirRaRawSlotP(loc))) {
      return al_bool((!al_truthy(countedP)));
    } else if (stringp(loc)) {
      const cls = xaAirRaTgtRegClass(target, loc);
      if (al_eq(cls, sym("root"))) {
        return true;
      } else if (al_eq(cls, sym("scratch"))) {
        return (al_bool((!al_truthy(crossSp))) && al_bool((!al_truthy(crossCall))));
      } else {
        return null;
      }
    } else {
      return null;
    }
  } else if (al_eq(rk, sym("raw-int"))) {
    if (al_truthy(xaAirRaRawSlotP(loc))) {
      return true;
    } else if (al_truthy(xaAirRaGcSlotP(loc))) {
      return null;
    } else if (stringp(loc)) {
      const cls = xaAirRaTgtRegClass(target, loc);
      if (al_eq(cls, sym("rawsave"))) {
        return true;
      } else if (al_eq(cls, sym("root"))) {
        return al_bool((!al_truthy(countedP)));
      } else if (al_eq(cls, sym("scratch"))) {
        return (al_bool((!al_truthy(crossSp))) && al_bool((!al_truthy(crossCall))));
      } else {
        return null;
      }
    } else {
      return null;
    }
  } else if (al_eq(rk, sym("fp"))) {
    if (al_truthy(xaAirRaRawSlotP(loc))) {
      return true;
    } else if (al_truthy(xaAirRaGcSlotP(loc))) {
      return null;
    } else if (stringp(loc)) {
      const cls = xaAirRaTgtRegClass(target, loc);
      if (al_eq(cls, sym("fpsave"))) {
        return true;
      } else if (al_eq(cls, sym("fp"))) {
        return (al_bool((!al_truthy(crossSp))) && al_bool((!al_truthy(crossCall))));
      } else {
        return null;
      }
    } else {
      return null;
    }
  } else if (al_eq(rk, sym("simd"))) {
    if (al_truthy(xaAirRaRawSlotP(loc))) {
      return true;
    } else if (al_truthy(xaAirRaGcSlotP(loc))) {
      return null;
    } else if (stringp(loc)) {
      const cls = xaAirRaTgtRegClass(target, loc);
      return (al_eq(cls, sym("fp")) && (al_bool((!al_truthy(crossSp))) && al_bool((!al_truthy(crossCall)))));
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Builds a set map of physical register names listed in `saved-roots` (unwrapping `(slot . reg)` pairs when counted). */
export function xaAirRaChkSavedRootsSet(savedRoots: unknown, countedP: unknown, m: unknown): unknown {
  if ((savedRoots === null)) {
    return m;
  } else {
    const it = head(savedRoots);
    const r = ((al_truthy(countedP) && pairp(it)) ? tail(it) : it);
    return xaAirRaChkSavedRootsSet(tail(savedRoots), countedP, mapPut(m, r, true));
  }
}

/** Verifies that every required callee-saved register (e.g. under `has-catch`) is present in the result's saved set. */
export function xaAirRaChkAllPresent(regs: unknown, savedM: unknown, label: unknown, errs: unknown): unknown {
  if ((regs === null)) {
    return errs;
  } else {
    const r = head(regs);
    if ((!savedM.has(r))) {
      return xaAirRaChkAllPresent(tail(regs), savedM, label, cons((label + (": missing saved reg " + r)), errs));
    } else {
      return xaAirRaChkAllPresent(tail(regs), savedM, label, errs);
    }
  }
}

/** Verifies exact element-by-element agreement between the result's `loc-vec` and `loc-map`. */
export function xaAirRaChkLocVec(vregs: unknown, i: unknown, n: unknown, locVec: unknown, locMap: unknown, errs: unknown): unknown {
  if ((i >= n)) {
    return errs;
  } else {
    const vid = xaAirRaVregId(al_vec_ref(vregs, i));
    const mloc = locMap.get(vid);
    const vloc = al_vec_ref(locVec, i);
    if (al_equal(mloc, vloc)) {
      return xaAirRaChkLocVec(vregs, al_wrap((i + 1n)), n, locVec, locMap, errs);
    } else {
      return xaAirRaChkLocVec(vregs, al_wrap((i + 1n)), n, locVec, locMap, cons(("loc-vec mismatch at index " + String(i)), errs));
    }
  }
}

/** Audits every interval for completeness, R1/R2 legality, must-spill, R4 callee-save/GC-slot bounds, clobbers, and overlap buckets. */
export function xaAirRaChkIvsLoop(ivs: unknown, locMap: unknown, target: unknown, countedP: unknown, kRoots: unknown, nGcSlots: unknown, savedRootM: unknown, savedRawM: unknown, savedFpM: unknown, clobMap: unknown, buckets: unknown, rawSizes: unknown, errs: unknown): unknown {
  if ((ivs === null)) {
    return [buckets, rawSizes, errs];
  } else {
    const iv = head(ivs);
    const vid = xaAirRaIvVid(iv);
    const rk = xaAirRaRepKind(xaAirRaIvRep(iv));
    const s = xaAirRaIvStart(iv);
    const e = xaAirRaIvEnd(iv);
    const crossSp = xaAirRaIvCrossesSp(iv);
    const crossCall = xaAirRaIvCrossesCall(iv);
    const mustSpill = xaAirRaIvMustSpill(iv);
    const loc = locMap.get(vid);
    if ((loc === null)) {
      return xaAirRaChkIvsLoop(tail(ivs), locMap, target, countedP, kRoots, nGcSlots, savedRootM, savedRawM, savedFpM, clobMap, buckets, rawSizes, cons(("missing allocation for vreg " + String(vid)), errs));
    } else {
      const errs1 = ((stringp(loc) && (al_truthy(xaAirRaTgtIsPinnedP(target, loc)) || al_truthy(xaAirRaTgtIsReservedP(target, loc)))) ? cons(("pinned/reserved reg assigned to vreg " + (String(vid) + (": " + loc))), errs) : errs);
      const errs2 = ((!(al_truthy(xaAirRaChkLocAllowedP(rk, crossSp, crossCall, countedP, loc, target)))) ? cons(("R1/R2 violation on vreg " + (String(vid) + (" loc=" + formatSexp(loc)))), errs1) : errs1);
      const errs3 = ((al_truthy(mustSpill) && (!al_truthy(xaAirRaAnySlotP(loc)))) ? cons(("catch handler live-in not spilled for vreg " + String(vid)), errs2) : errs2);
      const errs4 = (stringp(loc) ? ((al_truthy(xaAirRaTgtIsRootP(target, loc)) && (!savedRootM.has(loc))) ? cons(("R4 violation: used root reg not in saved-roots: " + loc), errs3) : ((al_truthy(xaAirRaTgtIsRawsaveP(target, loc)) && (!savedRawM.has(loc))) ? cons(("used rawsave reg not in saved-rawsave: " + loc), errs3) : ((al_truthy(xaAirRaTgtIsFpsaveP(target, loc)) && (!savedFpM.has(loc))) ? cons(("used fpsave reg not in saved-fpsave: " + loc), errs3) : errs3))) : errs3);
      const errs5 = ((al_truthy(xaAirRaGcSlotP(loc)) && ((!al_truthy(countedP)) || (nth(1n, loc) < kRoots) || (nth(1n, loc) >= nGcSlots))) ? cons(("R4 violation: gc-slot out of range or collides with saved-roots: " + formatSexp(loc)), errs4) : errs4);
      const errs6 = ((stringp(loc) && (s >= 0n) && al_truthy(xaAirRaIvClobberedP(loc, iv, clobMap))) ? cons(("clobber violation on vreg " + (String(vid) + (" reg=" + loc))), errs5) : errs5);
      const rawSizes1 = (al_truthy(xaAirRaRawSlotP(loc)) ? (() => {
  const slot = nth(1n, loc);
  const sz = (al_eq(rk, sym("simd")) ? 16n : 8n);
  const prevSz0 = rawSizes.get(slot);
  const prevSz = ((prevSz0 === null) ? 0n : prevSz0);
  if ((sz > prevSz)) {
    return mapPut(rawSizes, slot, sz);
  } else {
    return rawSizes;
  }
})() : rawSizes);
      const buckets1 = ((s >= 0n) ? (() => {
  const cur = buckets.get(loc);
  return mapPut(buckets, loc, cons(iv, cur));
})() : buckets);
      return xaAirRaChkIvsLoop(tail(ivs), locMap, target, countedP, kRoots, nGcSlots, savedRootM, savedRawM, savedFpM, clobMap, buckets1, rawSizes1, errs6);
    }
  }
}

/**
 * Checks a location's start-sorted interval list for any overlapping live intervals assigned to the same register or
 * slot. The one tolerated touch: a block parameter starting exactly where an edge-copy source of it ends (`adj-m` holds
 * `(param . source)` pairs), which shares the register by making that edge copy a self-move.
 */
export function xaAirRaChkBucketSorted(sortedIvs: unknown, prevIv: unknown, loc: unknown, adjM: unknown, errs: unknown): unknown {
  if ((sortedIvs === null)) {
    return errs;
  } else {
    const cur = head(sortedIvs);
    if (((!(prevIv === null)) && (xaAirRaIvStart(cur) <= xaAirRaIvEnd(prevIv)) && (!((xaAirRaIvStart(cur) === xaAirRaIvEnd(prevIv)) && adjM.has(cons(xaAirRaIvVid(cur), xaAirRaIvVid(prevIv))))))) {
      return xaAirRaChkBucketSorted(tail(sortedIvs), ((xaAirRaIvEnd(cur) >= xaAirRaIvEnd(prevIv)) ? cur : prevIv), loc, adjM, cons(("overlap at loc " + (formatSexp(loc) + (" between vregs " + (String(xaAirRaIvVid(prevIv)) + (" and " + String(xaAirRaIvVid(cur))))))), errs));
    } else {
      return xaAirRaChkBucketSorted(tail(sortedIvs), (((prevIv === null) || (xaAirRaIvEnd(cur) >= xaAirRaIvEnd(prevIv))) ? cur : prevIv), loc, adjM, errs);
    }
  }
}

/** Collects `(param . source)` pairs of every block's edge copies (self-copies skipped). */
export function xaAirRaChkAdjPairs(pairs: unknown, m: unknown): unknown {
  if ((pairs === null)) {
    return m;
  } else if ((head(head(pairs)) === tail(head(pairs)))) {
    return xaAirRaChkAdjPairs(tail(pairs), m);
  } else {
    return xaAirRaChkAdjPairs(tail(pairs), mapPut(m, cons(head(head(pairs)), tail(head(pairs))), true));
  }
}

/** Builds the `(param . source)` edge-copy pair set over all blocks. */
export function xaAirRaChkAdjBlks(blks: unknown, i: unknown, n: unknown, m: unknown): unknown {
  if ((i >= n)) {
    return m;
  } else {
    return xaAirRaChkAdjBlks(blks, al_wrap((i + 1n)), n, xaAirRaChkAdjEcs(xaAirRaMblkEdgeCopies(al_vec_ref(blks, i)), m));
  }
}

/** Adds one block's edge-copy lists to the pair set. */
export function xaAirRaChkAdjEcs(ecs: unknown, m: unknown): unknown {
  if ((ecs === null)) {
    return m;
  } else {
    return xaAirRaChkAdjEcs(tail(ecs), xaAirRaChkAdjPairs(nth(1n, head(ecs)), m));
  }
}

/** Runs non-overlap verification across every physical register and stack slot bucket. */
export function xaAirRaChkAllBuckets(keys: unknown, buckets: unknown, adjM: unknown, errs: unknown): unknown {
  if ((keys === null)) {
    return errs;
  } else {
    const loc = head(keys);
    const ivs = buckets.get(loc);
    const sorted = xaAirRaSort(ivs, sym("iv-start"));
    const errs1 = xaAirRaChkBucketSorted(sorted, null, loc, adjM, errs);
    return xaAirRaChkAllBuckets(tail(keys), buckets, adjM, errs1);
  }
}

/** Verifies that counted-frame `saved-roots` occupy contiguous GC slot indices `0..k-1` in order. */
export function xaAirRaChkSavedRootSlotsOrder(savedRoots: unknown, idx: unknown, errs: unknown): unknown {
  if ((savedRoots === null)) {
    return errs;
  } else {
    const it = head(savedRoots);
    if ((pairp(it) && (head(it) === idx))) {
      return xaAirRaChkSavedRootSlotsOrder(tail(savedRoots), al_wrap((idx + 1n)), errs);
    } else {
      return xaAirRaChkSavedRootSlotsOrder(tail(savedRoots), al_wrap((idx + 1n)), cons(("R4 violation: saved-root slot mismatch at index " + String(idx)), errs));
    }
  }
}

/** Verifies that every pre/post move emitted inside a live hardware condition-flag range is marked `mov-noflags`. */
export function xaAirRaChkMovesFlags(moves: unknown, flagRanges: unknown, errs: unknown): unknown {
  if ((moves === null)) {
    return errs;
  } else {
    const mv = head(moves);
    const pos = nth(0n, mv);
    const kind = nth(2n, mv);
    const inFlFlag = nth(5n, mv);
    const flav = nth(6n, mv);
    const isPre = (al_eq(kind, sym("reload")) || (al_eq(kind, sym("fixup-in")) || al_eq(kind, sym("tied-copy"))));
    const needNoflags = (al_truthy(isPre) ? xaAirRaInFlagPreP(pos, flagRanges) : xaAirRaInFlagPostP(pos, flagRanges));
    if ((al_truthy(needNoflags) && ((!al_truthy(inFlFlag)) || (!(al_eq(flav, sym("mov-noflags"))))))) {
      return xaAirRaChkMovesFlags(tail(moves), flagRanges, cons(("flag-liveness violation at pos " + String(pos)), errs));
    } else {
      return xaAirRaChkMovesFlags(tail(moves), flagRanges, errs);
    }
  }
}

/** Reports any MIR instruction recorded as illegally clobbering hardware flags inside an open flag-live range. */
export function xaAirRaChkFlagClobs(fclobs: unknown, errs: unknown): unknown {
  if ((fclobs === null)) {
    return errs;
  } else {
    return xaAirRaChkFlagClobs(tail(fclobs), cons(("flag-clobbering MIR op inside flag-live range at pos " + String(head(fclobs))), errs));
  }
}

/** Index moves by (list pos vid kind) for O(1) lookup of fixup-in / fixup-out / tied-copy */
export function xaAirRaChkIndexMoves(moves: unknown, m: unknown): unknown {
  if ((moves === null)) {
    return m;
  } else {
    const mv = head(moves);
    const k = [nth(0n, mv), nth(1n, mv), nth(2n, mv)];
    return xaAirRaChkIndexMoves(tail(moves), mapPut(m, k, mv));
  }
}

/** Verifies that every fixed-register use constraint is either directly satisfied or backed by a matching `fixup-in` move. */
export function xaAirRaChkInstUsesCon(uses: unknown, ipos: unknown, locMap: unknown, mvMap: unknown, errs: unknown): unknown {
  if ((uses === null)) {
    return errs;
  } else {
    const u = head(uses);
    const vid = xaAirRaOpndVid(u);
    const con = xaAirRaOpndCon(u);
    if ((pairp(con) && al_eq(head(con), sym("fixed")))) {
      const preg = nth(1n, con);
      const loc = locMap.get(vid);
      if (al_equal(loc, preg)) {
        return xaAirRaChkInstUsesCon(tail(uses), ipos, locMap, mvMap, errs);
      } else {
        const mv = mvMap.get([ipos, vid, sym("fixup-in")]);
        if (((!(mv === null)) && al_equal(nth(3n, mv), preg) && al_equal(nth(4n, mv), loc))) {
          return xaAirRaChkInstUsesCon(tail(uses), ipos, locMap, mvMap, errs);
        } else {
          return xaAirRaChkInstUsesCon(tail(uses), ipos, locMap, mvMap, cons(("fixed use constraint unlowered for vreg " + (String(vid) + (" at pos " + String(ipos)))), errs));
        }
      }
    } else {
      return xaAirRaChkInstUsesCon(tail(uses), ipos, locMap, mvMap, errs);
    }
  }
}

/** Verifies that every fixed or tied def constraint is either directly satisfied or backed by a matching `fixup-out`/`tied-copy` move. */
export function xaAirRaChkInstDefsCon(defs: unknown, uses: unknown, ipos: unknown, locMap: unknown, mvMap: unknown, errs: unknown): unknown {
  if ((defs === null)) {
    return errs;
  } else {
    const d = head(defs);
    const dvid = xaAirRaOpndVid(d);
    const con = xaAirRaOpndCon(d);
    const dpos = (al_eq(con, sym("early")) ? ipos : al_wrap((ipos + 1n)));
    const dloc = locMap.get(dvid);
    if ((pairp(con) && al_eq(head(con), sym("fixed")))) {
      const preg = nth(1n, con);
      if (al_equal(dloc, preg)) {
        return xaAirRaChkInstDefsCon(tail(defs), uses, ipos, locMap, mvMap, errs);
      } else {
        const mv = mvMap.get([dpos, dvid, sym("fixup-out")]);
        if (((!(mv === null)) && al_equal(nth(3n, mv), dloc) && al_equal(nth(4n, mv), preg))) {
          return xaAirRaChkInstDefsCon(tail(defs), uses, ipos, locMap, mvMap, errs);
        } else {
          return xaAirRaChkInstDefsCon(tail(defs), uses, ipos, locMap, mvMap, cons(("fixed def constraint unlowered for vreg " + (String(dvid) + (" at pos " + String(dpos)))), errs));
        }
      }
    } else if ((pairp(con) && al_eq(head(con), sym("tied")) && pairp(tail(con)))) {
      const uidx = nth(1n, con);
      if ((numberp(uidx) && (uidx >= 0n) && (uidx < xaListLen(uses)))) {
        const uvid = xaAirRaOpndVid(nth(uidx, uses));
        const uloc = locMap.get(uvid);
        if (al_equal(dloc, uloc)) {
          return xaAirRaChkInstDefsCon(tail(defs), uses, ipos, locMap, mvMap, errs);
        } else {
          const mv = mvMap.get([ipos, dvid, sym("tied-copy")]);
          if (((!(mv === null)) && al_equal(nth(3n, mv), dloc) && al_equal(nth(4n, mv), uloc))) {
            return xaAirRaChkInstDefsCon(tail(defs), uses, ipos, locMap, mvMap, errs);
          } else {
            return xaAirRaChkInstDefsCon(tail(defs), uses, ipos, locMap, mvMap, cons(("tied def constraint unlowered for vreg " + (String(dvid) + (" at pos " + String(ipos)))), errs));
          }
        }
      } else {
        return xaAirRaChkInstDefsCon(tail(defs), uses, ipos, locMap, mvMap, errs);
      }
    } else {
      return xaAirRaChkInstDefsCon(tail(defs), uses, ipos, locMap, mvMap, errs);
    }
  }
}

/** Audits operand constraint satisfaction across every instruction in one basic block. */
export function xaAirRaChkConstraintsInsts(minsts: unknown, i: unknown, n: unknown, bstart: unknown, locMap: unknown, mvMap: unknown, errs: unknown): unknown {
  if ((i >= n)) {
    return errs;
  } else {
    const ipos = al_wrap((bstart + al_wrap((2n * al_wrap((i + 1n))))));
    const mi = al_vec_ref(minsts, i);
    const uses = xaAirRaMinstUses(mi);
    const defs = xaAirRaMinstDefs(mi);
    const __th_1 = errs;
    const __th_2 = xaAirRaChkInstUsesCon(uses, ipos, locMap, mvMap, __th_1);
    const __th_3 = xaAirRaChkInstDefsCon(defs, uses, ipos, locMap, mvMap, __th_2);
    return xaAirRaChkConstraintsInsts(minsts, al_wrap((i + 1n)), n, bstart, locMap, mvMap, __th_3);
  }
}

/** Audits operand constraint lowering across all blocks in RPO order. */
export function xaAirRaChkConstraintsBlks(blks: unknown, ord: unknown, blkSpans: unknown, locMap: unknown, mvMap: unknown, errs: unknown): unknown {
  if ((ord === null)) {
    return errs;
  } else {
    const bid = head(ord);
    const blk = al_vec_ref(blks, bid);
    const bh = blkSpans.get(bid);
    const bstart = ((bh === null) ? 0n : head(bh));
    const minsts = xaAirRaMblkMinsts(blk);
    return xaAirRaChkConstraintsBlks(blks, tail(ord), blkSpans, locMap, mvMap, xaAirRaChkConstraintsInsts(minsts, 0n, al_len(minsts), bstart, locMap, mvMap, errs));
  }
}

/** Looks up the scrub-plan entry corresponding to an `h.arena.exit` linear position. */
export function xaAirRaChkAeFind(aePos: unknown, scrubPlan: unknown): unknown {
  if ((scrubPlan === null)) {
    return null;
  } else if ((nth(0n, head(scrubPlan)) === aePos)) {
    return head(scrubPlan);
  } else {
    return xaAirRaChkAeFind(aePos, tail(scrubPlan));
  }
}

/** Reports any dead arena-born root location omitted from an `h.arena.exit` scrub list. */
export function xaAirRaChkAeMissing(expected: unknown, scrubM: unknown, aePos: unknown, errs: unknown): unknown {
  if ((expected === null)) {
    return errs;
  } else {
    const loc = head(expected);
    if ((!scrubM.has(loc))) {
      return xaAirRaChkAeMissing(tail(expected), scrubM, aePos, cons(("arena-exit scrub missing loc " + (formatSexp(loc) + (" at pos " + String(aePos)))), errs));
    } else {
      return xaAirRaChkAeMissing(tail(expected), scrubM, aePos, errs);
    }
  }
}

/** Reports any `h.arena.exit` scrub entry that would erroneously overwrite a value still live across the exit. */
export function xaAirRaChkAeLive(scrubLocs: unknown, liveLocs: unknown, aePos: unknown, errs: unknown): unknown {
  if ((scrubLocs === null)) {
    return errs;
  } else {
    const loc = head(scrubLocs);
    if (liveLocs.has(loc)) {
      return xaAirRaChkAeLive(tail(scrubLocs), liveLocs, aePos, cons(("arena-exit scrub overwrites live loc " + (formatSexp(loc) + (" at pos " + String(aePos)))), errs));
    } else {
      return xaAirRaChkAeLive(tail(scrubLocs), liveLocs, aePos, errs);
    }
  }
}

/**
 * Independent region-based scrub verification
 * Recomputes expected arena-exit scrub sets independently and checks every exit for missing scrubs and live-value clobbers.
 */
export function xaAirRaChkArenaExits(aeList: unknown, scrubPlan: unknown, ivs: unknown, locMap: unknown, target: unknown, errs: unknown): unknown {
  if ((aeList === null)) {
    return errs;
  } else {
    const ae = head(aeList);
    const aePos = nth(0n, ae);
    const resVids = nth(1n, ae);
    const closingRid = nth(2n, ae);
    const liveLocs = xaAirRaLiveAcrossAeLocs(ivs, aePos, locMap, new Map());
    const expected = xaAirRaScrubLocsForAe(ivs, closingRid, resVids, liveLocs, locMap, target, new Map(), null);
    const entry = xaAirRaChkAeFind(aePos, scrubPlan);
    if ((entry === null)) {
      return xaAirRaChkArenaExits(tail(aeList), scrubPlan, ivs, locMap, target, cons(("missing scrub-plan entry for arena-exit at pos " + String(aePos)), errs));
    } else {
      const slocs = nth(1n, entry);
      const sm = xaAirRaWlSetLoop(slocs, new Map());
      const __th_1 = errs;
      const __th_2 = xaAirRaChkAeMissing(expected, sm, aePos, __th_1);
      const __th_3 = xaAirRaChkAeLive(slocs, liveLocs, aePos, __th_2);
      return xaAirRaChkArenaExits(tail(aeList), scrubPlan, ivs, locMap, target, __th_3);
    }
  }
}

/** Verifies that a sequentialized parallel-copy move list contains zero illegal memory-to-memory moves. */
export function xaAirRaChkParcopyMovs(movs: unknown, errs: unknown): unknown {
  if ((movs === null)) {
    return errs;
  } else {
    const m = head(movs);
    if ((pairp(m) && al_eq(head(m), sym("mov")) && al_truthy(xaAirRaParcopySlotP(nth(1n, m))) && al_truthy(xaAirRaParcopySlotP(nth(2n, m))))) {
      return xaAirRaChkParcopyMovs(tail(movs), cons("parcopy emitted illegal mem-to-mem mov", errs));
    } else {
      return xaAirRaChkParcopyMovs(tail(movs), errs);
    }
  }
}

/** Audits all resolved edge parallel copies for resolver errors and forbidden memory-to-memory moves. */
export function xaAirRaChkParcopies(pcs: unknown, errs: unknown): unknown {
  if ((pcs === null)) {
    return errs;
  } else {
    const movs = nth(2n, head(pcs));
    if ((pairp(movs) && al_eq(head(movs), sym("err")))) {
      return xaAirRaChkParcopies(tail(pcs), cons(("parcopy error: " + nth(1n, movs)), errs));
    } else {
      return xaAirRaChkParcopies(tail(pcs), xaAirRaChkParcopyMovs(movs, errs));
    }
  }
}

/** Tallies 16-byte SIMD vs 8-byte scalar raw slots observed by the checker to independently validate `raw-bytes`. */
export function xaAirRaChkSumRawSizes(keys: XaAirRaIset, rawSizes: XaAirRaIntMap, n16: bigint, n8: bigint): XaAirRaIntPair {
  if ((keys === null)) {
    return cons(n16, n8);
  } else {
    const sz = rawSizes.get(head(keys));
    if ((sz > 8n)) {
      return xaAirRaChkSumRawSizes(tail(keys), rawSizes, al_wrap((n16 + 1n)), n8);
    } else {
      return xaAirRaChkSumRawSizes(tail(keys), rawSizes, n16, al_wrap((n8 + 1n)));
    }
  }
}

/** True when save-plan entries `ents` hold a `(loc save-loc rk)` pair saving register `loc` with kind `rk`. */
export function xaAirRaChkPlanHasP(ents: unknown, loc: unknown, rk: unknown): unknown {
  if ((ents === null)) {
    return null;
  } else if ((al_equal(nth(0n, head(ents)), loc) && al_eq(nth(2n, head(ents)), rk))) {
    return true;
  } else {
    return xaAirRaChkPlanHasP(tail(ents), loc, rk);
  }
}

/**
 * Checks the vregs live across one checker-visited instruction (independent of the interval builder): across a call
 * or safepoint they need a location legal there (R1/R2 rules with both crossing flags set); across a cold safepoint a
 * caller-saved register must be saved by the plan (never a SIMD value); and no clobbered register may hold them.
 */
export function xaAirRaChkPreciseVids(vids: unknown, defs: unknown, spP: unknown, callP: unknown, cspP: unknown, clobs: unknown, ents: unknown, locMap: unknown, vrepM: unknown, target: unknown, countedP: unknown, ipos: unknown, errs: unknown): unknown {
  if ((vids === null)) {
    return errs;
  } else {
    const vid = head(vids);
    const loc = locMap.get(vid);
    const rk = xaAirRaRepKind(vrepM.get(vid));
    const csaveP = (al_truthy(cspP) ? (stringp(loc) ? al_or(xaAirRaTgtIsScratchP(target, loc), () => xaAirRaTgtIsFpP(target, loc)) : null) : null);
    const errs1 = (((loc === null) || defs.has(vid)) ? errs : (((al_truthy(spP) || al_truthy(callP) || (al_truthy(cspP) && (!al_truthy(csaveP)))) && (!(al_truthy(xaAirRaChkLocAllowedP(rk, (al_truthy(spP) ? spP : cspP), callP, countedP, loc, target))))) ? cons(("live-across violation on vreg " + (String(vid) + (" loc=" + (formatSexp(loc) + (" at pos " + String(ipos)))))), errs) : ((stringp(loc) && al_truthy(xaAirRaInListP(loc, clobs))) ? cons(("live-across clobber of vreg " + (String(vid) + (" reg=" + (loc + (" at pos " + String(ipos)))))), errs) : ((al_truthy(csaveP) && (al_eq(rk, sym("simd")) || (!(al_truthy(xaAirRaChkPlanHasP(ents, loc, rk)))))) ? cons(("cold-safepoint save missing for vreg " + (String(vid) + (" reg=" + (loc + (" at pos " + String(ipos)))))), errs) : errs))));
    return xaAirRaChkPreciseVids(tail(vids), defs, spP, callP, cspP, clobs, ents, locMap, vrepM, target, countedP, ipos, errs1);
  }
}

/** Removes the vregs of `opnds` from the live set map. */
export function xaAirRaChkLiveKill(opnds: unknown, live: unknown): unknown {
  if ((opnds === null)) {
    return live;
  } else {
    return xaAirRaChkLiveKill(tail(opnds), mapDel(live, xaAirRaOpndVid(head(opnds))));
  }
}

/** Adds the vregs of `opnds` to the live set map. */
export function xaAirRaChkLiveGen(opnds: unknown, live: unknown): unknown {
  if ((opnds === null)) {
    return live;
  } else {
    return xaAirRaChkLiveGen(tail(opnds), mapPut(live, xaAirRaOpndVid(head(opnds)), true));
  }
}

/**
 * Backward per-instruction liveness over one block from its live-out set, checking every vreg live across each
 * non-tail call, safepoint, cold safepoint or clobbering instruction (calls and default safepoints clobber every
 * caller-saved register; `plan-m` maps cold-safepoint positions to their save entries).
 */
export function xaAirRaChkPreciseInsts(minsts: unknown, i: unknown, blkStart: unknown, live: unknown, locMap: unknown, vrepM: unknown, target: unknown, countedP: unknown, allCaller: unknown, planM: unknown, errs: unknown): unknown {
  if ((i < 0n)) {
    return errs;
  } else {
    const mi = al_vec_ref(minsts, i);
    const ipos = al_wrap((blkStart + al_wrap((2n * al_wrap((i + 1n))))));
    const fl = xaAirRaMinstFlags(mi);
    const tcallP = (((fl & 3n) === 0n) ? null : xaAirVTailcallOpP(xaAirRaMinstOp(mi)));
    const cspP = al_bool((!((fl & 256n) === 0n)));
    const spP = (al_bool((!al_truthy(tcallP))) && (al_bool((!al_truthy(cspP))) && al_bool((!((fl & 1n) === 0n)))));
    const callP = (al_bool((!al_truthy(tcallP))) && al_bool((!((fl & 2n) === 0n))));
    const clobs0 = xaAirRaMinstClobbers(mi);
    const clobs = ((al_truthy(callP) || (al_truthy(spP) && (clobs0 === null))) ? allCaller : clobs0);
    const defs = xaAirRaMinstDefs(mi);
    const errs1 = (((clobs === null) && (!al_truthy(spP)) && (!al_truthy(callP)) && (!al_truthy(cspP))) ? errs : xaAirRaChkPreciseVids(mapKeys(live), xaAirRaChkLiveGen(defs, new Map()), spP, callP, cspP, clobs, (al_truthy(cspP) ? planM.get(ipos) : null), locMap, vrepM, target, countedP, ipos, errs));
    return xaAirRaChkPreciseInsts(minsts, al_wrap((i - 1n)), blkStart, xaAirRaChkLiveGen(xaAirRaMinstUses(mi), xaAirRaChkLiveKill(defs, live)), locMap, vrepM, target, countedP, allCaller, planM, errs1);
  }
}

/** Independent hole-aware crossing check over every block (live-out sets from the shared liveness solver). */
export function xaAirRaChkPreciseBlks(ord: unknown, blks: unknown, blkSpans: unknown, liveOut: unknown, locMap: unknown, vrepM: unknown, target: unknown, countedP: unknown, planM: unknown, errs: unknown): unknown {
  if ((ord === null)) {
    return errs;
  } else {
    const bid = head(ord);
    const bs = blkSpans.get(bid);
    const minsts = xaAirRaMblkMinsts(al_vec_ref(blks, bid));
    const lo = ((bid < al_len(liveOut)) ? al_vec_ref(liveOut, bid) : null);
    return xaAirRaChkPreciseBlks(tail(ord), blks, blkSpans, liveOut, locMap, vrepM, target, countedP, planM, ((bs === null) ? errs : xaAirRaChkPreciseInsts(minsts, al_wrap((al_len(minsts) - 1n)), head(bs), xaAirRaWlSetLoop(lo, new Map()), locMap, vrepM, target, countedP, xaAirRaTgtAllCaller(target), planM, errs)));
  }
}

/**
 * Save plan sanity: positions ascending, unique and cold safepoints (`csp-m`), every save slot a dedicated location
 * (a GC slot at or above `gc-floor` and below `n-gc-slots`, or a non-negative raw slot no vreg owns) never shared by
 * two saves of one position, every saved register caller-saved.
 */
export function xaAirRaChkSavePlan(plan: unknown, prev: unknown, cspM: unknown, gcFloor: unknown, nGcSlots: unknown, ownedM: unknown, target: unknown, errs: unknown): unknown {
  if ((plan === null)) {
    return errs;
  } else {
    const ent = head(plan);
    const pos = head(ent);
    const __th_1 = ((pos <= prev) ? cons(("save plan position out of order: " + String(pos)), errs) : ((!cspM.has(pos)) ? cons(("save plan position is no cold safepoint: " + String(pos)), errs) : errs));
    const __th_2 = xaAirRaChkSaveSlots(tail(ent), gcFloor, nGcSlots, ownedM, target, new Map(), pos, __th_1);
    return xaAirRaChkSavePlan(tail(plan), pos, cspM, gcFloor, nGcSlots, ownedM, target, __th_2);
  }
}

/** Checks one position's `(reg save-loc rk)` pairs (see xa-air-ra-chk-save-plan). */
export function xaAirRaChkSaveSlots(pairs: unknown, gcFloor: unknown, nGcSlots: unknown, ownedM: unknown, target: unknown, seen: unknown, pos: unknown, errs: unknown): unknown {
  if ((pairs === null)) {
    return errs;
  } else {
    const reg = nth(0n, head(pairs));
    const sl = nth(1n, head(pairs));
    const rk = nth(2n, head(pairs));
    const bad = ((!(stringp(reg) && (al_truthy(xaAirRaTgtIsScratchP(target, reg)) || al_truthy(xaAirRaTgtIsFpP(target, reg))))) ? "saved register not caller-saved" : (seen.has(sl) ? "shared save slot" : (ownedM.has(sl) ? "save slot owned by a vreg" : (al_eq(rk, sym("val")) ? ((al_truthy(xaAirRaGcSlotP(sl)) && (nth(1n, sl) >= gcFloor) && (nth(1n, sl) < nGcSlots)) ? null : "val save outside the GC save area") : ((al_truthy(xaAirRaRawSlotP(sl)) && (nth(1n, sl) >= 0n)) ? null : "raw save not in a raw slot")))));
    return xaAirRaChkSaveSlots(tail(pairs), gcFloor, nGcSlots, ownedM, target, mapPut(seen, sl, true), pos, ((bad === null) ? errs : cons((bad + (" at pos " + String(pos))), errs)));
  }
}

/**
 * Adds the raw save slots of a save plan (8 bytes each) to the checker's raw slot size map so the raw area must
 * cover them too.
 */
export function xaAirRaChkPlanRawSizes(plan: unknown, m: unknown): unknown {
  if ((plan === null)) {
    return m;
  } else {
    return xaAirRaChkPlanRawSizes(tail(plan), xaAirRaChkPairsRawSizes(tail(head(plan)), m));
  }
}

/** Adds one position's raw save slots to the raw slot size map (see xa-air-ra-chk-plan-raw-sizes). */
export function xaAirRaChkPairsRawSizes(pairs: unknown, m: unknown): unknown {
  if ((pairs === null)) {
    return m;
  } else if ((al_truthy(xaAirRaRawSlotP(nth(1n, head(pairs)))) && (!(m.has(nth(1n, nth(1n, head(pairs)))))))) {
    return xaAirRaChkPairsRawSizes(tail(pairs), mapPut(m, nth(1n, nth(1n, head(pairs))), 8n));
  } else {
    return xaAirRaChkPairsRawSizes(tail(pairs), m);
  }
}

/** Collects every stack slot location assigned to a vreg. */
export function xaAirRaChkOwnedSlots(vregs: unknown, i: unknown, n: unknown, locMap: unknown, m: unknown): unknown {
  if ((i >= n)) {
    return m;
  } else {
    const loc = locMap.get(xaAirRaVregId(al_vec_ref(vregs, i)));
    return xaAirRaChkOwnedSlots(vregs, al_wrap((i + 1n)), n, locMap, (al_truthy(xaAirRaAnySlotP(loc)) ? mapPut(m, loc, true) : m));
  }
}

/** One past the highest GC slot index any vreg owns, and at least `floor` (the first free GC save slot index). */
export function xaAirRaChkGcFloor(vregs: unknown, i: unknown, n: unknown, locMap: unknown, floor: unknown): unknown {
  if ((i >= n)) {
    return floor;
  } else {
    const loc = locMap.get(xaAirRaVregId(al_vec_ref(vregs, i)));
    return xaAirRaChkGcFloor(vregs, al_wrap((i + 1n)), n, locMap, ((al_truthy(xaAirRaGcSlotP(loc)) && (nth(1n, loc) >= floor)) ? al_wrap((nth(1n, loc) + 1n)) : floor));
  }
}

/** Indexes a save plan by position. */
export function xaAirRaChkPlanMap(plan: unknown, m: unknown): unknown {
  if ((plan === null)) {
    return m;
  } else {
    return xaAirRaChkPlanMap(tail(plan), mapPut(m, head(head(plan)), tail(head(plan))));
  }
}

/** Independent post-allocation soundness verifier checking liveness, R1/R2/R4 invariants, overlaps, alignment, constraints, flags, parcopies, and scrubs. */
export function xaAirRaCheckResult(mfn: unknown, target: unknown, res: unknown): unknown {
  const order = xaAirRaLinOrder(mfn);
  const liv = xaAirRaLiveness(mfn, order, 0n);
  const errs0 = ((!(nth(3n, liv) === null)) ? ["liveness worklist truncated before fixpoint"] : null);
  const ivinfo = xaAirRaBuildIntervals(mfn, order, nth(0n, liv), nth(1n, liv));
  const ivs = xaAirRaIvinfoIvs(ivinfo);
  const clobMap = xaAirRaBuildClobMap(target, xaAirRaIvinfoSafepoints(ivinfo), xaAirRaIvinfoCalls(ivinfo), xaAirRaIvinfoClobbers(ivinfo));
  const vregs = xaAirRaMfnVregs(mfn);
  const nv = al_len(vregs);
  const locMap = xaAirRaResLocMap(res);
  const locVec = xaAirRaResLocVec(res);
  const countedP = xaAirRaResCountedP(res);
  const nGcSlots = xaAirRaResNGcSlots(res);
  const savedRoots = xaAirRaResSavedRoots(res);
  const savedRawsave = xaAirRaResSavedRawsave(res);
  const savedFpsave = xaAirRaResSavedFpsave(res);
  const kRoots = xaListLen(savedRoots);
  const savedRootM = xaAirRaChkSavedRootsSet(savedRoots, countedP, new Map());
  const savedRawM = xaAirRaWlSetLoop(savedRawsave, new Map());
  const savedFpM = xaAirRaWlSetLoop(savedFpsave, new Map());
  const rawBytes = xaAirRaResRawBytes(res);
  const totBytes = xaAirRaResTotalFrameBytes(res);
  const align = xaAirRaTgtStackAlign(target);
  const hasCatch = al_bool((!(xaAirRaMfnHasCatch(mfn) === null)));
  const hasSp = ((!(xaAirRaMfnHasSafepoint(mfn) === null)) ? true : ((!(xaAirRaIvinfoSafepoints(ivinfo) === null)) ? true : ((!(xaAirRaIvinfoCsps(ivinfo) === null)) ? true : hasCatch)));
  const errs1 = (al_truthy(countedP) ? xaAirRaChkSavedRootSlotsOrder(savedRoots, 0n, errs0) : ((!(nGcSlots === 0n)) ? cons("uncounted frame must have n-gc-slots = 0", errs0) : errs0));
  const errs2 = ((al_truthy(hasSp) && (!al_truthy(countedP))) ? cons("safepointing/catch function must have counted frame", errs1) : errs1);
  const errs3 = (al_truthy(hasCatch) ? (() => {
  const __th_1 = errs2;
  const __th_2 = xaAirRaChkAllPresent(xaAirRaTgtRoot(target), savedRootM, "has-catch root", __th_1);
  const __th_3 = xaAirRaChkAllPresent(xaAirRaTgtRawsave(target), savedRawM, "has-catch rawsave", __th_2);
  return xaAirRaChkAllPresent(xaAirRaTgtFpsave(target), savedFpM, "has-catch fpsave", __th_3);
})() : errs2);
  const errs4 = (((!vecp(locVec)) || (!(al_len(locVec) === nv))) ? cons("loc-vec length mismatch", errs3) : xaAirRaChkLocVec(vregs, 0n, nv, locVec, locMap, errs3));
  const chk = xaAirRaChkIvsLoop(ivs, locMap, target, countedP, kRoots, nGcSlots, savedRootM, savedRawM, savedFpM, clobMap, new Map(), new Map(), errs4);
  const buckets = nth(0n, chk);
  const rawSizes = xaAirRaChkPlanRawSizes(xaAirRaResSavePlan(res), nth(1n, chk));
  const errs5 = nth(2n, chk);
  const rstats = xaAirRaChkSumRawSizes(mapKeys(rawSizes), rawSizes, 0n, 0n);
  const n16 = head(rstats);
  const n8 = tail(rstats);
  const effAlign = ((n16 > 0n) ? xaAirRaMax2(16n, align) : align);
  const saveRawBytes = al_wrap((8n * al_wrap(((al_truthy(countedP) ? 0n : kRoots) + al_wrap((xaListLen(savedRawsave) + xaListLen(savedFpsave)))))));
  const reqRaw = xaAirRaAlignUp(al_wrap((al_wrap((16n * n16)) + al_wrap((al_wrap((8n * n8)) + saveRawBytes)))), effAlign);
  const hdrGcBytes = (al_truthy(countedP) ? al_wrap((8n * al_wrap((1n + nGcSlots)))) : 0n);
  const errs6 = ((!(al_mod(rawBytes, effAlign) === 0n)) ? cons(("raw-bytes not aligned to " + String(effAlign)), errs5) : errs5);
  const errs7 = ((rawBytes < reqRaw) ? cons(("raw-bytes too small: " + (String(rawBytes) + (" < " + String(reqRaw)))), errs6) : errs6);
  const errs8 = ((totBytes < al_wrap((hdrGcBytes + rawBytes))) ? cons("total-frame-bytes smaller than hdr+gc+raw", errs7) : errs7);
  const errs9 = (((align === 16n) && (!(al_mod(totBytes, 16n) === 0n))) ? cons("A64 total frame bytes not 16-byte aligned", errs8) : errs8);
  const errs10 = (((align === 16n) && al_truthy(countedP) && (!(al_mod(hdrGcBytes, 16n) === 0n))) ? cons("A64 counted GC area not 16-byte aligned", errs9) : errs9);
  const errs11 = xaAirRaChkAllBuckets(mapKeys(buckets), buckets, xaAirRaChkAdjBlks(xaAirRaMfnBlks(mfn), 0n, al_len(xaAirRaMfnBlks(mfn)), new Map()), errs10);
  const errs12 = xaAirRaChkMovesFlags(xaAirRaResMoves(res), xaAirRaIvinfoFlagRanges(ivinfo), errs11);
  const errs13 = xaAirRaChkFlagClobs(xaAirRaIvinfoFlagClobs(ivinfo), errs12);
  const mvMap = xaAirRaChkIndexMoves(xaAirRaResMoves(res), new Map());
  const errs14 = xaAirRaChkConstraintsBlks(xaAirRaMfnBlks(mfn), order, xaAirRaIvinfoBlkSpans(ivinfo), locMap, mvMap, errs13);
  const errs15 = xaAirRaChkParcopies(xaAirRaResParcopies(res), errs14);
  const errs16 = xaAirRaChkArenaExits(xaAirRaIvinfoArenaExits(ivinfo), xaAirRaResScrubPlan(res), ivs, locMap, target, errs15);
  const plan = xaAirRaResSavePlan(res);
  const ownedM = xaAirRaChkOwnedSlots(vregs, 0n, nv, locMap, new Map());
  const gcFloor = xaAirRaChkGcFloor(vregs, 0n, nv, locMap, kRoots);
  const errs17 = xaAirRaChkPreciseBlks(order, xaAirRaMfnBlks(mfn), xaAirRaIvinfoBlkSpans(ivinfo), nth(1n, liv), locMap, xaAirRaBuildVrepMap(vregs, 0n, nv, new Map()), target, countedP, xaAirRaChkPlanMap(plan, new Map()), errs16);
  const errs18 = xaAirRaChkSavePlan(plan, -1n, xaAirRaWlSetLoop(xaAirRaCspPositions(order, xaAirRaMfnBlks(mfn), xaAirRaIvinfoBlkSpans(ivinfo), null), new Map()), gcFloor, nGcSlots, ownedM, target, errs17);
  const finalErrs = reverse(errs18);
  return [al_bool((finalErrs === null)), finalErrs];
}

/** Deterministic 50% `val` / 30% `i64` / 10% `f64` / 10% `simd` rep selector for synthetic stress benchmarks. */
export function xaAirRaGenRepFor(idx: unknown): unknown {
  const m = al_mod(idx, 10n);
  if ((m < 5n)) {
    return "val";
  } else if ((m < 8n)) {
    return "i64";
  } else if ((m === 8n)) {
    return "f64";
  } else {
    return "simd";
  }
}

/** Synthesizes a block's batch of typed virtual register descriptors for stress testing. */
export function xaAirRaGenBlkVregs(vid: unknown, count: unknown, baseIdx: unknown, acc: unknown): unknown {
  if ((count <= 0n)) {
    return reverse(acc);
  } else {
    const rep = xaAirRaGenRepFor(al_wrap((baseIdx + count)));
    const vr = xaAirRaMkVreg(vid, ("v" + String(vid)), rep);
    return xaAirRaGenBlkVregs(al_wrap((vid + 1n)), al_wrap((count - 1n)), baseIdx, cons(vr, acc));
  }
}

/** Synthesizes mixed GC, call, arithmetic, flag-def, FP, SIMD, and arena enter/exit instructions for one stress block. */
export function xaAirRaGenBlkInsts(vids: unknown, liveVal: unknown, liveI64: unknown, liveF64: unknown, liveSimd: unknown, bid: unknown, inArena: unknown, acc: unknown): unknown {
  if ((vids === null)) {
    return reverse(acc);
  } else {
    const vid = head(vids);
    const rest = tail(vids);
    const idx = al_wrap((bid + vid));
    const rep = xaAirRaGenRepFor(vid);
    const isLast = al_bool((rest === null));
    if ((al_truthy(inArena) && al_truthy(isLast) && (al_mod(bid, 10n) === 7n))) {
      return xaAirRaGenBlkInsts(rest, vid, liveI64, liveF64, liveSimd, bid, null, cons(xaAirRaMkMinst("h.arena.exit", [xaAirRaMkUse(liveVal, sym("any"))], [xaAirRaMkDef(vid, sym("any"))], null, 33n), acc));
    } else if (((!al_truthy(inArena)) && (acc === null) && (al_mod(bid, 10n) === 6n))) {
      return xaAirRaGenBlkInsts(rest, vid, liveI64, liveF64, liveSimd, bid, true, cons(xaAirRaMkMinst("h.cons", [xaAirRaMkUse(liveVal, sym("any"))], [xaAirRaMkDef(vid, sym("any"))], null, 1n), cons(xaAirRaMkMinst("h.arena.enter", null, null, null, 16n), acc)));
    } else if (al_equal(rep, "val")) {
      const isCall = al_bool((al_mod(idx, 5n) === 0n));
      const isSp = al_bool((al_mod(idx, 3n) === 0n));
      return xaAirRaGenBlkInsts(rest, vid, liveI64, liveF64, liveSimd, bid, inArena, cons(xaAirRaMkMinst((al_truthy(isCall) ? "call" : (al_truthy(isSp) ? "h.cons" : "h.car")), [xaAirRaMkUse(liveVal, sym("any"))], [xaAirRaMkDef(vid, sym("any"))], null, (al_truthy(isCall) ? 3n : (al_truthy(isSp) ? 1n : 0n))), acc));
    } else if (al_equal(rep, "i64")) {
      const isFdef = (al_truthy(isLast) ? al_bool((al_mod(bid, 10n) === 4n)) : null);
      return xaAirRaGenBlkInsts(rest, liveVal, vid, liveF64, liveSimd, bid, inArena, cons(xaAirRaMkMinst((al_truthy(isFdef) ? "l.add.ovf" : "l.add"), [xaAirRaMkUse(liveI64, sym("any"))], [xaAirRaMkDef(vid, sym("any"))], null, (al_truthy(isFdef) ? 4n : 0n)), acc));
    } else if (al_equal(rep, "f64")) {
      return xaAirRaGenBlkInsts(rest, liveVal, liveI64, vid, liveSimd, bid, inArena, cons(xaAirRaMkMinst("l.fadd", [xaAirRaMkUse(liveF64, sym("fp"))], [xaAirRaMkDef(vid, sym("fp"))], null, 0n), acc));
    } else {
      return xaAirRaGenBlkInsts(rest, liveVal, liveI64, liveF64, vid, bid, inArena, cons(xaAirRaMkMinst("v.add", [xaAirRaMkUse(liveSimd, sym("fp"))], [xaAirRaMkDef(vid, sym("fp"))], null, 0n), acc));
    }
  }
}

/** Generates a contiguous list of sequential vreg IDs for stress-block parameters or body defs. */
export function xaAirRaGenVidList(start: bigint, cnt: bigint, acc: XaAirRaIset): XaAirRaIset {
  if ((cnt <= 0n)) {
    return reverse(acc);
  } else {
    return xaAirRaGenVidList(al_wrap((start + 1n)), al_wrap((cnt - 1n)), cons(start, acc));
  }
}

/** Constructs a cyclic CFG with loops, diamonds, cold blocks, arena regions, and swapping edge copies for stress testing. */
export function xaAirRaGenStressLoop(bid: unknown, nBlks: unknown, vpb: unknown, nextVid: unknown, liveVal: unknown, liveI64: unknown, liveF64: unknown, liveSimd: unknown, vregAcc: unknown, blkAcc: unknown): unknown {
  if ((bid >= nBlks)) {
    return xaAirRaMkMfn("stress_fn", xaAirListToVec(reverse(vregAcc)), xaAirListToVec(reverse(blkAcc)), true, null, null);
  } else {
    const isEntry = al_bool((bid === 0n));
    const remBlks = al_wrap((nBlks - bid));
    const mod10 = al_mod(bid, 10n);
    const isLoopHdr = (al_bool((!al_truthy(isEntry))) && (al_bool((mod10 === 2n)) && al_bool((remBlks >= 3n))));
    const isLoopBody = (al_bool((!al_truthy(isEntry))) && (al_bool((mod10 === 3n)) && al_bool((bid >= 3n))));
    const isDiamondSplit = (al_bool((!al_truthy(isEntry))) && (al_bool((mod10 === 4n)) && al_bool((remBlks >= 4n))));
    const isDiamondJoin = (al_bool((!al_truthy(isEntry))) && al_bool((mod10 === 7n)));
    const isCold = (al_bool((!al_truthy(isEntry))) && (al_bool((mod10 === 9n)) && al_bool((al_wrap((bid + 1n)) < nBlks))));
    const nParams = (al_truthy(isEntry) ? 4n : ((al_truthy(isLoopHdr) || al_truthy(isDiamondJoin)) ? 2n : 0n));
    const nBody = xaAirRaMax2(2n, al_wrap((vpb - nParams)));
    const pvids = xaAirRaGenVidList(nextVid, nParams, null);
    const bvids = xaAirRaGenVidList(al_wrap((nextVid + nParams)), nBody, null);
    const pVregs = (al_truthy(isEntry) ? [xaAirRaMkVreg(nth(0n, pvids), "p_val", "val"), xaAirRaMkVreg(nth(1n, pvids), "p_i64", "i64"), xaAirRaMkVreg(nth(2n, pvids), "p_f64", "f64"), xaAirRaMkVreg(nth(3n, pvids), "p_simd", "simd")] : ((nParams === 2n) ? [xaAirRaMkVreg(nth(0n, pvids), ("p" + String(nth(0n, pvids))), "val"), xaAirRaMkVreg(nth(1n, pvids), ("p" + String(nth(1n, pvids))), "val")] : null));
    const bVregs = xaAirRaGenBlkVregs(al_wrap((nextVid + nParams)), nBody, bid, null);
    const lv0 = (al_truthy(isEntry) ? nth(0n, pvids) : ((nParams === 2n) ? nth(0n, pvids) : liveVal));
    const li0 = (al_truthy(isEntry) ? nth(1n, pvids) : liveI64);
    const lf0 = (al_truthy(isEntry) ? nth(2n, pvids) : liveF64);
    const ls0 = (al_truthy(isEntry) ? nth(3n, pvids) : liveSimd);
    const inArena0 = al_bool((mod10 === 7n));
    const bodyInsts = xaAirRaGenBlkInsts(bvids, lv0, li0, lf0, ls0, bid, inArena0, null);
    const lastBvid = nth(al_wrap((nBody - 1n)), bvids);
    const retInst = ((al_wrap((bid + 1n)) === nBlks) ? [xaAirRaMkMinst("ret", [xaAirRaMkUse(lv0, sym("any"))], null, null, 0n)] : [xaAirRaMkMinst((al_truthy(isDiamondSplit) ? "br" : "jump"), [xaAirRaMkUse(lastBvid, sym("any"))], null, null, (al_truthy(isDiamondSplit) ? 8n : 0n))]);
    const minsts = xaAppendFast(bodyInsts, retInst);
    const nextBid = al_wrap((bid + 1n));
    const succs = ((nextBid === nBlks) ? null : (al_truthy(isLoopBody) ? [al_wrap((bid - 1n)), nextBid] : (al_truthy(isDiamondSplit) ? [nextBid, al_wrap((bid + 2n))] : (((mod10 === 5n) && (al_wrap((bid + 2n)) < nBlks)) ? [al_wrap((bid + 2n))] : [nextBid]))));
    const ecs = (al_truthy(isLoopBody) ? (() => {
  const hdrP0 = al_wrap((nextVid - vpb));
  const hdrP1 = al_wrap((hdrP0 + 1n));
  return [[al_wrap((bid - 1n)), [cons(hdrP0, hdrP1), cons(hdrP1, hdrP0)]]];
})() : (((al_mod(nextBid, 10n) === 2n) && (al_wrap((nextBid + 3n)) <= nBlks)) ? (() => {
  const np0 = al_wrap((nextVid + al_wrap((nParams + nBody))));
  const np1 = al_wrap((np0 + 1n));
  return [[nextBid, [cons(np0, lv0), cons(np1, lv0)]]];
})() : (((al_mod(nextBid, 10n) === 7n) && (nextBid < nBlks)) ? (() => {
  const np0 = al_wrap((nextVid + al_wrap((nParams + nBody))));
  const np1 = al_wrap((np0 + 1n));
  return [[nextBid, [cons(np0, lv0), cons(np1, lv0)]]];
})() : (((mod10 === 5n) && (al_wrap((bid + 2n)) < nBlks) && (al_mod(al_wrap((bid + 2n)), 10n) === 7n)) ? (() => {
  const np0 = al_wrap((nextVid + al_wrap((nParams + al_wrap((nBody + vpb))))));
  const np1 = al_wrap((np0 + 1n));
  return [[al_wrap((bid + 2n)), [cons(np0, lv0), cons(np1, lv0)]]];
})() : null))));
    const blk = xaAirRaMkMblk(bid, ("b" + String(bid)), isCold, pvids, minsts, succs, ecs);
    const vregAcc1 = xaRevPrepend(bVregs, xaRevPrepend(pVregs, vregAcc));
    return xaAirRaGenStressLoop(al_wrap((bid + 1n)), nBlks, vpb, al_wrap((nextVid + al_wrap((nParams + nBody)))), lv0, li0, lf0, ls0, vregAcc1, cons(blk, blkAcc));
  }
}

/** Builds a parameterized synthetic MIR stress function (minimum 6 blocks, 4 vregs/block) for benchmarking and verification. */
export function xaAirRaGenStressMfn(nBlks: unknown, vregsPerBlk: unknown): unknown {
  const nb = xaAirRaMax2(6n, nBlks);
  const vpb = xaAirRaMax2(4n, vregsPerBlk);
  return xaAirRaGenStressLoop(0n, nb, vpb, 0n, 0n, 1n, 2n, 3n, null, null);
}

/**
 * Pure benchmark runner & self-test suite (covers all 12 audit fixes!)
 * Sums the total sequentialized moves emitted across all resolved CFG edge parallel copies for benchmark stats.
 */
export function xaAirRaCountParcopyMovs(pcs: unknown, acc: unknown): unknown {
  if ((pcs === null)) {
    return acc;
  } else {
    return xaAirRaCountParcopyMovs(tail(pcs), al_wrap((acc + xaListLen(nth(2n, head(pcs))))));
  }
}

/** Runs and verifies both `allocate` and `allocate-fast` on a MIR function and returns pass flags and frame metrics. */
export function xaAirRaBenchRun(mfn: unknown, target: unknown): unknown {
  const rFull = xaAirRaAllocate(mfn, target);
  const cFull = xaAirRaCheckResult(mfn, target, rFull);
  const rFast = xaAirRaAllocateFast(mfn, target);
  const cFast = xaAirRaCheckResult(mfn, target, rFast);
  return [nth(0n, cFull), nth(0n, cFast), al_len(xaAirRaMfnVregs(mfn)), al_len(xaAirRaMfnBlks(mfn)), xaAirRaResNGcSlots(rFull), xaAirRaResNGcSlots(rFast), xaAirRaResRawBytes(rFull), xaAirRaCountParcopyMovs(xaAirRaResParcopies(rFull), 0n), nth(1n, cFull), nth(1n, cFast)];
}

/** Executes a resolved sequential move list against a symbolic register/slot environment for parallel-copy testing. */
export function xaAirRaSimParcopyApply(movs: unknown, env: unknown): unknown {
  if ((movs === null)) {
    return env;
  } else {
    const m = head(movs);
    const dst = nth(1n, m);
    const src = nth(2n, m);
    const val = (env.has(src) ? env.get(src) : src);
    return xaAirRaSimParcopyApply(tail(movs), mapPut(env, dst, val));
  }
}

/** Populates distinct symbolic initial values for every location referenced by a parallel-copy test case. */
export function xaAirRaSimInitEnv(copies: unknown, env: unknown): unknown {
  if ((copies === null)) {
    return env;
  } else {
    const p = head(copies);
    const d = head(p);
    const s = tail(p);
    const e1 = (env.has(d) ? env : mapPut(env, d, ("V_" + formatSexp(d))));
    const e2 = (e1.has(s) ? e1 : mapPut(e1, s, ("V_" + formatSexp(s))));
    return xaAirRaSimInitEnv(tail(copies), e2);
  }
}

/** Checks that each parallel-copy destination ends up holding the exact initial symbolic value of its source. */
export function xaAirRaSimVerifyCopies(copies: unknown, initEnv: unknown, endEnv: unknown): unknown {
  if ((copies === null)) {
    return true;
  } else {
    const p = head(copies);
    const d = head(p);
    const s = tail(p);
    const want = initEnv.get(s);
    const got = endEnv.get(d);
    if (al_equal(want, got)) {
      return xaAirRaSimVerifyCopies(tail(copies), initEnv, endEnv);
    } else {
      return null;
    }
  }
}

/** Predicate asserting that a simulated parallel-copy move sequence contains no direct slot-to-slot moves. */
export function xaAirRaSimNoMem2mem(movs: unknown): unknown {
  if ((movs === null)) {
    return true;
  } else if ((pairp(head(movs)) && al_eq(head(head(movs)), sym("mov")) && al_truthy(xaAirRaParcopySlotP(nth(1n, head(movs)))) && al_truthy(xaAirRaParcopySlotP(nth(2n, head(movs)))))) {
    return null;
  } else {
    return xaAirRaSimNoMem2mem(tail(movs));
  }
}

/** End-to-end oracle testing `xa-air-ra-resolve-parcopy` for error-free, mem-to-mem-free semantic equivalence. */
export function xaAirRaSimParcopyCheckP(copies: unknown, tmpReg: unknown): unknown {
  const movs = xaAirRaResolveParcopy(copies, tmpReg);
  if ((pairp(movs) && al_eq(head(movs), sym("err")))) {
    return null;
  } else {
    const initEnv = xaAirRaSimInitEnv(copies, new Map());
    const endEnv = xaAirRaSimParcopyApply(movs, initEnv);
    return (al_truthy(xaAirRaSimNoMem2mem(movs)) ? xaAirRaSimVerifyCopies(copies, initEnv, endEnv) : null);
  }
}

/** Test helper retrieving the scrub-location list at a given `h.arena.exit` position from a scrub plan. */
export function xaAirRaFindScrubEntry(aePos: unknown, plan: unknown): unknown {
  if ((plan === null)) {
    return null;
  } else if ((nth(0n, head(plan)) === aePos)) {
    return nth(1n, head(plan));
  } else {
    return xaAirRaFindScrubEntry(aePos, tail(plan));
  }
}

/** Test helper checking whether an allocation's move list contains at least one move of a given kind. */
export function xaAirRaHasMoveKindP(moves: unknown, kind: unknown): unknown {
  if ((moves === null)) {
    return null;
  } else if (al_eq(nth(2n, head(moves)), kind)) {
    return true;
  } else {
    return xaAirRaHasMoveKindP(tail(moves), kind);
  }
}

/** Self-test and benchmark suite covering parallel copies, AIR bridging, nested arenas, catch handlers, raw safepoints, RPO, allocas, tailcalls, and 100-block stress. */
export function xaAirRaBenchSuite(): unknown {
  const tx64 = xaAirRaTargetX64();
  const ta64 = xaAirRaTargetA64();
  const pc1 = xaAirRaSimParcopyCheckP([cons("rax", "rbx"), cons("rbx", "rax"), cons("rcx", "rax"), cons("rdx", "rdx")], "r11");
  const pc2 = xaAirRaSimParcopyCheckP([cons("x0", "x1"), cons("x1", "x2"), cons("x2", "x0"), cons([sym("gc-slot"), 0n], [sym("gc-slot"), 1n]), cons([sym("gc-slot"), 1n], [sym("gc-slot"), 0n])], "x16");
  const pc3 = xaAirRaSimParcopyCheckP([cons([sym("gc-slot"), 0n], [sym("gc-slot"), 1n]), cons([sym("gc-slot"), 1n], [sym("gc-slot"), 0n]), cons("xmm0", "xmm1"), cons("xmm1", "xmm0"), cons([sym("simd-slot"), 0n], [sym("simd-slot"), 1n]), cons([sym("simd-slot"), 1n], [sym("simd-slot"), 0n])], "r11");
  const pcA64SimdFpMovs = xaAirRaResolveParcopy([cons([sym("simd-slot"), 0n], "d0"), cons("d0", "d1")], "x16");
  const pcA64SimdFpOk = (al_equal(pcA64SimdFpMovs, [[sym("mov"), [sym("simd-slot"), 0n], "d0"], [sym("mov"), "d0", "d1"]]) ? (al_truthy(xaAirRaSimParcopyCheckP([cons([sym("simd-slot"), 0n], "d0"), cons("d0", "d1"), cons("d1", "d0")], "x16")) ? (al_truthy(xaAirRaSimParcopyCheckP([cons("d0", [sym("raw-slot"), 0n]), cons([sym("raw-slot"), 0n], [sym("raw-slot"), 1n])], "x16")) ? al_equal(xaAirRaResolveParcopy([cons([sym("simd-slot"), 0n], "xmm0"), cons("xmm0", "xmm1")], "r11"), [[sym("mov"), [sym("simd-slot"), 0n], "xmm0"], [sym("mov"), "xmm0", "xmm1"]]) : null) : null) : null);
  const pcErrTmp = al_eq(head(xaAirRaResolveParcopy([cons("rax", "r11")], "r11")), sym("err"));
  const pcErrDup = al_eq(head(xaAirRaResolveParcopy([cons("rax", "rbx"), cons("rax", "rcx")], "r11")), sym("err"));
  const airSrc = "(func sum_loop ((xs val) (acc val)) -> (val)\n                     (attrs (effects alloc trap) (caps))\n                     (block entry ((xs val) (acc val))\n                       (= c (h.null? xs))\n                       (br c (done) (step)))\n                     (block done ()\n                       (ret acc))\n                     (block step ()\n                       (= hd (h.car xs))\n                       (= tl (h.cdr xs))\n                       (= s (h.add acc hd))\n                       (jump entry tl s)))";
  const airFn = tail(xaAirParseFunc(head(xaStdParseLisp(airSrc))));
  const mfnX64 = xaAirRaFromAirFn(airFn, tx64);
  const mfnA64 = xaAirRaFromAirFn(airFn, ta64);
  const bAirX64 = xaAirRaBenchRun(mfnX64, tx64);
  const bAirA64 = xaAirRaBenchRun(mfnA64, ta64);
  const avregs = xaAirListToVec([xaAirRaMkVreg(0n, "v_outer", "val"), xaAirRaMkVreg(1n, "v_a1", "val"), xaAirRaMkVreg(2n, "v_a2_cold", "val"), xaAirRaMkVreg(3n, "v_res2", "val"), xaAirRaMkVreg(4n, "v_res1", "val")]);
  const ab0 = xaAirRaMkMblk(0n, "entry", null, [0n], [xaAirRaMkMinst("h.arena.enter", null, null, null, 16n), xaAirRaMkMinst("h.cons", [xaAirRaMkUse(0n, sym("any"))], [xaAirRaMkDef(1n, sym("any"))], null, 1n), xaAirRaMkMinst("h.arena.enter", null, null, null, 16n), xaAirRaMkMinst("br", [xaAirRaMkUse(1n, sym("any"))], null, null, 0n)], [2n, 1n], null);
  const ab1 = xaAirRaMkMblk(1n, "inner_cold", true, null, [xaAirRaMkMinst("h.cons", [xaAirRaMkUse(1n, sym("any"))], [xaAirRaMkDef(2n, sym("any"))], null, 1n), xaAirRaMkMinst("call", null, null, null, 3n), xaAirRaMkMinst("h.car", [xaAirRaMkUse(2n, sym("any"))], null, null, 0n), xaAirRaMkMinst("jump", null, null, null, 0n)], [2n], null);
  const ab2 = xaAirRaMkMblk(2n, "exits", null, null, [xaAirRaMkMinst("h.arena.exit", [xaAirRaMkUse(1n, sym("any"))], [xaAirRaMkDef(3n, sym("any"))], null, 33n), xaAirRaMkMinst("h.arena.exit", [xaAirRaMkUse(3n, sym("any"))], [xaAirRaMkDef(4n, sym("any"))], null, 33n), xaAirRaMkMinst("h.cons", [xaAirRaMkUse(0n, sym("any")), xaAirRaMkUse(4n, sym("any"))], [xaAirRaMkDef(4n, sym("any"))], null, 1n), xaAirRaMkMinst("ret", [xaAirRaMkUse(0n, sym("any")), xaAirRaMkUse(4n, sym("any"))], null, null, 0n)], null, null);
  const amfn = xaAirRaMkMfn("nested_arena_cold", avregs, xaAirListToVec([ab0, ab1, ab2]), true, null, null);
  const arX64 = xaAirRaAllocate(amfn, tx64);
  const acX64 = xaAirRaCheckResult(amfn, tx64, arX64);
  const arFast = xaAirRaAllocateFast(amfn, tx64);
  const acFast = xaAirRaCheckResult(amfn, tx64, arFast);
  const v2Loc = xaAirRaResLocMap(arX64).get(2n);
  const v0Loc = xaAirRaResLocMap(arX64).get(0n);
  const v1Loc = xaAirRaResLocMap(arX64).get(1n);
  const ae0Scrubs = nth(1n, nth(0n, xaAirRaResScrubPlan(arX64)));
  const arenaNestedOk = (al_truthy(nth(0n, acX64)) ? (al_truthy(nth(0n, acFast)) ? (al_truthy(xaAirRaInListP(v2Loc, ae0Scrubs)) ? (al_bool((!(al_truthy(xaAirRaInListP(v0Loc, ae0Scrubs))))) && al_bool((!(al_truthy(xaAirRaInListP(v1Loc, ae0Scrubs)))))) : null) : null) : null);
  const airCatch = "(func catch_test ((x val) (n i64)) -> (val)\n                       (attrs (effects alloc trap) (caps))\n                       (block entry ((x val) (n i64))\n                         (h.catch.enter (blk hblk))\n                         (= (sh i64) (l.shl (i 1) n))\n                         (= y (call.clo x sh))\n                         (h.catch.exit)\n                         (ret y))\n                       (block hblk () (attrs handler)\n                         (= r (h.cons x x))\n                         (ret r)))";
  const afCatch = tail(xaAirParseFunc(head(xaStdParseLisp(airCatch))));
  const mcX64 = xaAirRaFromAirFn(afCatch, tx64);
  const mcA64 = xaAirRaFromAirFn(afCatch, ta64);
  const rcX64 = xaAirRaAllocate(mcX64, tx64);
  const rcA64 = xaAirRaAllocate(mcA64, ta64);
  const rcFast = xaAirRaAllocateFast(mcX64, tx64);
  const ccX64 = xaAirRaCheckResult(mcX64, tx64, rcX64);
  const ccA64 = xaAirRaCheckResult(mcA64, ta64, rcA64);
  const ccFast = xaAirRaCheckResult(mcX64, tx64, rcFast);
  const catchOk = (al_truthy(nth(0n, ccX64)) ? (al_truthy(nth(0n, ccA64)) ? (al_truthy(nth(0n, ccFast)) ? (al_truthy(xaAirRaResCountedP(rcX64)) ? ((xaListLen(xaAirRaResSavedRoots(rcA64)) === 4n) ? ((xaListLen(xaAirRaResSavedRawsave(rcA64)) === 3n) ? ((xaListLen(xaAirRaResSavedFpsave(rcA64)) === 8n) ? xaAirRaGcSlotP(xaAirRaResLocMap(rcX64).get(0n)) : null) : null) : null) : null) : null) : null) : null);
  const lvregs = xaAirListToVec([xaAirRaMkVreg(0n, "a", "val"), xaAirRaMkVreg(1n, "b", "i64"), xaAirRaMkVreg(2n, "c", "f64")]);
  const linsts = xaAirListToVec([xaAirRaMkMinst("h.cons", [xaAirRaMkUse(0n, sym("any"))], [xaAirRaMkDef(0n, sym("any"))], null, 1n), xaAirRaMkMinst("ret", [xaAirRaMkUse(0n, sym("any")), xaAirRaMkUse(1n, sym("any")), xaAirRaMkUse(2n, sym("fp"))], null, null, 0n)]);
  const rawSpMfn = xaAirRaMkMfn("raw_across_sp", lvregs, xaAirListToVec([xaAirRaMkMblk(0n, "entry", null, [0n, 1n, 2n], linsts, null, null)]), true, null, null);
  const rspX64 = xaAirRaAllocate(rawSpMfn, tx64);
  const rspA64 = xaAirRaAllocate(rawSpMfn, ta64);
  const rawSpOk = (al_truthy(nth(0n, xaAirRaCheckResult(rawSpMfn, tx64, rspX64))) ? (al_truthy(nth(0n, xaAirRaCheckResult(rawSpMfn, ta64, rspA64))) ? (al_truthy(xaAirRaRawSlotP(xaAirRaResLocMap(rspX64).get(1n))) ? xaAirRaRawSlotP(xaAirRaResLocMap(rspX64).get(2n)) : null) : null) : null);
  const unrMfn = xaAirRaMkMfn("unreach", xaAirListToVec([xaAirRaMkVreg(0n, "v0", "val")]), xaAirListToVec([xaAirRaMkMblk(0n, "entry", null, [0n], [xaAirRaMkMinst("jump", null, null, null, 0n)], [2n], null), xaAirRaMkMblk(1n, "dead", null, null, [xaAirRaMkMinst("ret", null, null, null, 0n)], null, null), xaAirRaMkMblk(2n, "exit", null, null, [xaAirRaMkMinst("ret", [xaAirRaMkUse(0n, sym("any"))], null, null, 0n)], null, null)]), null, null, null);
  const unrOrd = xaAirRaRpoOrder(unrMfn);
  const rpoOk = al_equal(unrOrd, [0n, 2n, 1n]);
  const rX64 = xaAirRaAllocate(mfnX64, tx64);
  const badLm = mapPut(xaAirRaResLocMap(rX64), 1n, "rax");
  const badRes = [sym("ra-result"), sym("full"), "x86-64", badLm, xaAirRaResLocVec(rX64), true, xaAirRaResNGcSlots(rX64), xaAirRaResSavedRoots(rX64), null, null, xaAirRaResRawBytes(rX64), xaAirRaResTotalFrameBytes(rX64), xaAirRaResScrubPlan(rX64), xaAirRaResParcopies(rX64), xaAirRaResMoves(rX64), xaAirRaResOrder(rX64), xaAirRaResIvinfo(rX64)];
  const negChk = xaAirRaCheckResult(mfnX64, tx64, badRes);
  const airAlloca = "(func alloca_test ((n i64)) -> (i64)\n                        (attrs (effects sync) (caps))\n                        (block entry ((n i64))\n                          (= (b0 ptr) (l.alloca (i 24)))\n                          (= (b1 ptr) (l.alloca (i 8)))\n                          (= (a0 i64) (l.ptr.to.i64 b0))\n                          (l.icache.flush a0 n)\n                          (ret a0)))";
  const afAlloca = tail(xaAirParseFunc(head(xaStdParseLisp(airAlloca))));
  const alScan = xaAirRaScanAllocas(afAlloca);
  const alTot = head(alScan);
  const alM = tail(alScan);
  const maX64 = xaAirRaFromAirFn(afAlloca, tx64);
  const maA64 = xaAirRaFromAirFn(afAlloca, ta64);
  const baX64 = xaAirRaBenchRun(maX64, tx64);
  const baA64 = xaAirRaBenchRun(maA64, ta64);
  const allocaOk = ((alTot === 48n) ? (alM.has("b0") ? ((alM.get("b0") === 0n) ? (alM.has("b1") ? ((alM.get("b1") === 32n) ? (al_truthy(nth(0n, baX64)) ? (al_truthy(nth(1n, baX64)) ? (al_truthy(nth(0n, baA64)) ? nth(1n, baA64) : null) : null) : null) : null) : null) : null) : null) : null);
  const stress = xaAirRaGenStressMfn(100n, 10n);
  const bStressX64 = xaAirRaBenchRun(stress, tx64);
  const bStressA64 = xaAirRaBenchRun(stress, ta64);
  const airTcall = "(func tcall_fast ((x i64) (y i64) (cond b1)) -> (i64)\n                       (attrs (effects) (caps))\n                       (block entry ((x i64) (y i64) (cond b1))\n                         (br cond slow fast))\n                       (block slow ()\n                         (tailcall \"rt_slow\" x))\n                       (block fast ()\n                         (= (s i64) (l.add x y))\n                         (ret s)))";
  const afTc = tail(xaAirParseFunc(head(xaStdParseLisp(airTcall))));
  const mtcX64 = xaAirRaFromAirFn(afTc, tx64);
  const rtcX64 = xaAirRaAllocate(mtcX64, tx64);
  const ctcX64 = xaAirRaCheckResult(mtcX64, tx64, rtcX64);
  const tcOrd = xaAirRaResOrder(rtcX64);
  const tcIvs = xaAirRaIvinfoIvs(xaAirRaResIvinfo(rtcX64));
  const tcOk = (al_truthy(nth(0n, ctcX64)) ? (al_equal(tcOrd, [0n, 2n, 1n]) && (al_bool((xaAirRaIvinfoCalls(xaAirRaResIvinfo(rtcX64)) === null)) && al_bool((xaAirRaIvCrossesCall(nth(1n, tcIvs)) === null)))) : null);
  const ngVregs = xaAirListToVec([xaAirRaMkVreg(0n, "a", "i64"), xaAirRaMkVreg(1n, "b", "i64")]);
  const ngInsts = xaAirListToVec([xaAirRaMkMinst("call.rt", [xaAirRaMkUse(0n, [sym("fixed"), "rdi"])], [xaAirRaMkDef(0n, [sym("fixed"), "rax"])], xaAirRaTgtAllCaller(tx64), 2n), xaAirRaMkMinst("l.add", [xaAirRaMkUse(0n, sym("any")), xaAirRaMkUse(1n, sym("any"))], [xaAirRaMkDef(0n, sym("any"))], null, 0n), xaAirRaMkMinst("ret", [xaAirRaMkUse(0n, [sym("fixed"), "rax"])], null, null, 0n)]);
  const ngMfn = xaAirRaMkMfn("nogc_raw_root", ngVregs, xaAirListToVec([xaAirRaMkMblk(0n, "entry", null, [0n, 1n], ngInsts, null, null)]), null, null, null);
  const rngX64 = xaAirRaAllocate(ngMfn, tx64);
  const cngX64 = xaAirRaCheckResult(ngMfn, tx64, rngX64);
  const locB = xaAirRaResLocMap(rngX64).get(1n);
  const badNgRes = [sym("ra-result"), sym("full"), "x86-64", xaAirRaResLocMap(rngX64), xaAirRaResLocVec(rngX64), true, 1n, [cons(0n, locB)], null, null, 0n, 16n, null, null, null, xaAirRaResOrder(rngX64), xaAirRaResIvinfo(rngX64)];
  const negRawRoot = xaAirRaCheckResult(ngMfn, tx64, badNgRes);
  const rawRootOk = (al_truthy(nth(0n, cngX64)) ? ((!al_truthy(xaAirRaResCountedP(rngX64))) ? (stringp(locB) ? (al_truthy(xaAirRaTgtIsRootP(tx64, locB)) ? (al_truthy(xaAirRaInListP(locB, xaAirRaResSavedRoots(rngX64))) ? al_bool((nth(0n, negRawRoot) === null)) : null) : null) : null) : null) : null);
  const livBm = xaAirRaLiveness(mtcX64, tcOrd, 0n);
  const livGen = xaAirRaLivenessGeneral(mtcX64, tcOrd, 0n);
  const livEqOk = (al_equal(nth(0n, livBm), nth(0n, livGen)) && al_equal(nth(1n, livBm), nth(1n, livGen)));
  const csMfn = xaAirRaMkMfn("csp_neg", xaAirListToVec([xaAirRaMkVreg(0n, "x", "i64"), xaAirRaMkVreg(1n, "p", "ptr")]), xaAirListToVec([xaAirRaMkMblk(0n, "entry", null, [0n], xaAirListToVec([xaAirRaMkMinst("l.alloc", null, [xaAirRaMkDef(1n, sym("any"))], ["rax", "rcx"], 257n), xaAirRaMkMinst("ret", [xaAirRaMkUse(0n, sym("any"))], null, null, 0n)]), null, null)]), true, null, null);
  const csRes = xaAirRaAllocate(csMfn, tx64);
  const csReg = xaAirRaResLocMap(csRes).get(0n);
  const csBad = [sym("ra-result"), sym("full"), "x86-64", xaAirRaResLocMap(csRes), xaAirRaResLocVec(csRes), xaAirRaResCountedP(csRes), xaAirRaResNGcSlots(csRes), xaAirRaResSavedRoots(csRes), null, null, 0n, xaAirRaResTotalFrameBytes(csRes), xaAirRaResScrubPlan(csRes), xaAirRaResParcopies(csRes), xaAirRaResMoves(csRes), xaAirRaResOrder(csRes), xaAirRaResIvinfo(csRes), [cons(2n, [[csReg, [sym("raw-slot"), -5n], sym("raw-int")]])]];
  const bsMfn = xaAirRaMkMfn("csp_bare", xaAirListToVec([xaAirRaMkVreg(0n, "v", "val"), xaAirRaMkVreg(1n, "n", "i64"), xaAirRaMkVreg(2n, "p", "ptr")]), xaAirListToVec([xaAirRaMkMblk(0n, "entry", null, [0n, 1n], xaAirListToVec([xaAirRaMkMinst("l.alloc", null, [xaAirRaMkDef(2n, sym("any"))], ["rax", "rcx"], 256n), xaAirRaMkMinst("ret", [xaAirRaMkUse(0n, sym("any")), xaAirRaMkUse(1n, sym("any"))], null, null, 0n)]), null, null)]), null, null, null);
  const bsRes = xaAirRaAllocate(bsMfn, tx64);
  const bsBad = [sym("ra-result"), sym("full"), "x86-64", mapPut(mapPut(mapPut(new Map(), 0n, [sym("raw-slot"), 0n]), 1n, "rbx"), 2n, "rax"), [[sym("raw-slot"), 0n], "rbx", "rax"], null, 0n, ["rbx"], null, null, 16n, 16n, null, null, null, [0n], xaAirRaBuildIntervalsCore(bsMfn, [0n], [null], [null], true), null];
  const cspOk = (al_truthy(nth(0n, xaAirRaCheckResult(csMfn, tx64, csRes))) ? (stringp(csReg) ? ((nth(0n, xaAirRaCheckResult(csMfn, tx64, csBad)) === null) ? (al_truthy(nth(0n, xaAirRaCheckResult(bsMfn, tx64, bsRes))) ? (al_truthy(xaAirRaResCountedP(bsRes)) ? al_bool((nth(0n, xaAirRaCheckResult(bsMfn, tx64, bsBad)) === null)) : null) : null) : null) : null) : null);
  const clobSeqMfn = xaAirRaMkMfn("partial_then_all_clob", xaAirListToVec([xaAirRaMkVreg(0n, "v", "val"), xaAirRaMkVreg(1n, "f", "f64"), xaAirRaMkVreg(2n, "p", "ptr")]), xaAirListToVec([xaAirRaMkMblk(0n, "entry", null, [0n, 1n], xaAirListToVec([xaAirRaMkMinst("l.alloc", null, [xaAirRaMkDef(2n, sym("any"))], ["rax", "rcx"], 257n), xaAirRaMkMinst("l.store.wb", [xaAirRaMkUse(2n, sym("any"))], null, xaAirRaTgtAllCaller(tx64), 0n), xaAirRaMkMinst("ret", [xaAirRaMkUse(0n, sym("any")), xaAirRaMkUse(1n, sym("fp"))], null, null, 0n)]), null, null)]), true, null, null);
  const clobSeqRes = xaAirRaAllocate(clobSeqMfn, tx64);
  const clobSeqLm = xaAirRaResLocMap(clobSeqRes);
  const clobSeqOk = (al_truthy(nth(0n, xaAirRaCheckResult(clobSeqMfn, tx64, clobSeqRes))) ? ((!(stringp(clobSeqLm.get(0n)) && al_truthy(xaAirRaTgtIsScratchP(tx64, clobSeqLm.get(0n))))) ? xaAirRaRawSlotP(clobSeqLm.get(1n)) : null) : null);
  return [(al_truthy(pc1) ? (al_truthy(pc2) ? (al_truthy(pc3) ? (al_truthy(pcA64SimdFpOk) ? (al_truthy(pcErrTmp) ? (al_truthy(pcErrDup) ? (al_truthy(nth(0n, bAirX64)) ? (al_truthy(nth(1n, bAirX64)) ? (al_truthy(nth(0n, bAirA64)) ? (al_truthy(nth(1n, bAirA64)) ? (al_truthy(arenaNestedOk) ? (al_truthy(catchOk) ? (al_truthy(rawSpOk) ? (al_truthy(rpoOk) ? (al_truthy(allocaOk) ? (al_truthy(tcOk) ? (al_truthy(rawRootOk) ? (al_truthy(livEqOk) ? (al_truthy(cspOk) ? (al_truthy(clobSeqOk) ? ((nth(0n, negChk) === null) ? (al_truthy(nth(0n, bStressX64)) ? (al_truthy(nth(1n, bStressX64)) ? (al_truthy(nth(0n, bStressA64)) ? nth(1n, bStressA64) : null) : null) : null) : null) : null) : null) : null) : null) : null) : null) : null) : null) : null) : null) : null) : null) : null) : null) : null) : null) : null) : null) : null) : null), [sym("parcopy"), pc1, pc2, pc3, pcA64SimdFpOk, pcErrTmp, pcErrDup], [sym("air-x64"), nth(0n, bAirX64), nth(1n, bAirX64), nth(4n, bAirX64)], [sym("air-a64"), nth(0n, bAirA64), nth(1n, bAirA64), nth(4n, bAirA64)], [sym("nested-arena"), arenaNestedOk], [sym("catch"), catchOk], [sym("raw-sp"), rawSpOk], [sym("rpo"), rpoOk], [sym("alloca"), allocaOk], [sym("tailcall-rpo"), tcOk], [sym("raw-root"), rawRootOk], [sym("liv-bm-eq"), livEqOk], [sym("neg-caught"), al_bool((nth(0n, negChk) === null))], [sym("stress-x64"), bStressX64], [sym("stress-a64"), bStressA64]];
}

