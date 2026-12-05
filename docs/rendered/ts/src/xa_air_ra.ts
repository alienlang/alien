// [Alien pure view (ts) | 771 fns, 0 structs | 0 effectful]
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

/**
 * Merge loop of xa-air-ra-iset-union-diff: `x` the remaining set to keep, `a` the remaining set to filter by the
 * sorted set `b`, `out` the reversed result.
 */
export function xaAirRaIsetUdLoop(x: XaAirRaIset, a: XaAirRaIset, b: XaAirRaIset, out: XaAirRaIset): XaAirRaIset {
  if ((a === null)) {
    return xaRevPrepend(out, x);
  } else {
    const v = head(a);
    if ((pairp(b) && (head(b) < v))) {
      return xaAirRaIsetUdLoop(x, a, tail(b), out);
    } else if ((pairp(b) && (head(b) === v))) {
      return xaAirRaIsetUdLoop(x, tail(a), tail(b), out);
    } else if ((pairp(x) && (head(x) < v))) {
      return xaAirRaIsetUdLoop(tail(x), a, b, cons(head(x), out));
    } else if ((pairp(x) && (head(x) === v))) {
      return xaAirRaIsetUdLoop(tail(x), tail(a), b, cons(v, out));
    } else {
      return xaAirRaIsetUdLoop(x, tail(a), b, cons(v, out));
    }
  }
}

/**
 * Computes `x U (a \ b)` on sorted deduplicated integer sets in one merge pass (the liveness transfer function
 * without the intermediate difference list).
 */
export function xaAirRaIsetUnionDiff(x: XaAirRaIset, a: XaAirRaIset, b: XaAirRaIset): XaAirRaIset {
  if ((a === null)) {
    return x;
  } else if ((b === null)) {
    return xaAirRaIsetUnion(x, a);
  } else if ((x === null)) {
    return xaAirRaIsetDiff(a, b);
  } else {
    return xaAirRaIsetUdLoop(x, a, b, null);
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

/** Extracts set bit indices from a bitmask into an ascending integer list, skipping 8 zero bits at a time. */
export function xaAirRaBmToListLoop(m: bigint, v: bigint, acc: XaAirRaIset): XaAirRaIset {
  if ((m === 0n)) {
    return reverse(acc);
  } else if (((m & 255n) === 0n)) {
    return xaAirRaBmToListLoop((m >> 8n), al_wrap((v + 8n)), acc);
  } else if (((m & 15n) === 0n)) {
    return xaAirRaBmToListLoop((m >> 4n), al_wrap((v + 4n)), acc);
  } else {
    return xaAirRaBmToListLoop((m >> 1n), al_wrap((v + 1n)), ((!((m & 1n) === 0n)) ? cons(v, acc) : acc));
  }
}

/**
 * Conses the set bit indices of bitmask `m`, biased by the current bit offset `v`, onto `acc` and returns it
 * unreversed (descending order), for callers that already hold a reversed accumulator.
 */
export function xaAirRaBmToListRev(m: bigint, v: bigint, acc: XaAirRaIset): XaAirRaIset {
  if ((m === 0n)) {
    return acc;
  } else if (((m & 255n) === 0n)) {
    return xaAirRaBmToListRev((m >> 8n), al_wrap((v + 8n)), acc);
  } else if (((m & 15n) === 0n)) {
    return xaAirRaBmToListRev((m >> 4n), al_wrap((v + 4n)), acc);
  } else {
    return xaAirRaBmToListRev((m >> 1n), al_wrap((v + 1n)), ((!((m & 1n) === 0n)) ? cons(v, acc) : acc));
  }
}

/** Converts a 60-bit liveness bitmask back into the canonical sorted integer-set list. */
export function xaAirRaBmToList(m: unknown): XaAirRaIset {
  if (((m === null) || (m === 0n))) {
    return null;
  } else {
    return xaAirRaBmToListLoop(m, 0n, null);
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

/**
 * Collects an ascending run (no element less than its predecessor) from `xs` after `prev`, reversed in `acc`;
 * returns `(reversed-run . rest)`.
 */
export function xaAirRaNatAsc<A>(xs: readonly A[], lt: XaAirRaCmp<A>, prev: unknown, acc: readonly A[]): [unknown, unknown] {
  if (((xs === null) || al_truthy(lt(head(xs), prev)))) {
    return cons(acc, xs);
  } else {
    return xaAirRaNatAsc(tail(xs), lt, head(xs), cons(head(xs), acc));
  }
}

/**
 * Collects a strictly descending run from `xs` after `prev` (accumulating it in ascending order); returns
 * `(ascending-run . rest)`.
 */
export function xaAirRaNatDesc<A>(xs: readonly A[], lt: XaAirRaCmp<A>, prev: unknown, acc: readonly A[]): [unknown, unknown] {
  if ((pairp(xs) && al_truthy(lt(head(xs), prev)))) {
    return xaAirRaNatDesc(tail(xs), lt, head(xs), cons(head(xs), acc));
  } else {
    return cons(acc, xs);
  }
}

/**
 * Splits `xs` into its maximal natural runs, each ascending (strictly descending runs are reversed, so equal elements
 * keep their order), returned in order: nearly sorted input (intervals by start, mostly ascending vreg lists) yields a
 * few long runs instead of one singleton run per element.
 */
export function xaAirRaNatRuns<A>(xs: readonly A[], lt: XaAirRaCmp<A>, acc: readonly (readonly A[])[]): readonly (readonly A[])[] {
  if ((xs === null)) {
    return reverse(acc);
  } else if ((pairp(tail(xs)) && al_truthy(lt(head(tail(xs)), head(xs))))) {
    const r = xaAirRaNatDesc(tail(xs), lt, head(xs), [head(xs)]);
    return xaAirRaNatRuns(tail(r), lt, cons(head(r), acc));
  } else {
    const r = xaAirRaNatAsc(tail(xs), lt, head(xs), [head(xs)]);
    return xaAirRaNatRuns(tail(r), lt, cons(reverse(head(r)), acc));
  }
}

/**
 * Collects an ascending run of pairs by integer `car` from `xs` after car `prev`, reversed in `acc`;
 * returns `(reversed-run . rest)`.
 */
export function xaAirRaCsortAsc(xs: unknown, prev: unknown, acc: unknown): unknown {
  if (((xs === null) || (head(head(xs)) < prev))) {
    return cons(acc, xs);
  } else {
    return xaAirRaCsortAsc(tail(xs), head(head(xs)), cons(head(xs), acc));
  }
}

/** Collects a strictly descending run of pairs by integer `car` (accumulated ascending); returns `(run . rest)`. */
export function xaAirRaCsortDesc(xs: unknown, prev: unknown, acc: unknown): unknown {
  if ((pairp(xs) && (head(head(xs)) < prev))) {
    return xaAirRaCsortDesc(tail(xs), head(head(xs)), cons(head(xs), acc));
  } else {
    return cons(acc, xs);
  }
}

/** Natural runs of a pair list by integer `car`, each ascending, in order. */
export function xaAirRaCsortRuns(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else if ((pairp(tail(xs)) && (head(head(tail(xs))) < head(head(xs))))) {
    const r = xaAirRaCsortDesc(tail(xs), head(head(xs)), [head(xs)]);
    return xaAirRaCsortRuns(tail(r), cons(head(r), acc));
  } else {
    const r = xaAirRaCsortAsc(tail(xs), head(head(xs)), [head(xs)]);
    return xaAirRaCsortRuns(tail(r), cons(reverse(head(r)), acc));
  }
}

/** Stable merge of two pair lists ascending by integer `car` (ties keep `a` first). */
export function xaAirRaCsortMerge(a: unknown, b: unknown, acc: unknown): unknown {
  if ((a === null)) {
    return xaRevPrepend(acc, b);
  } else if ((b === null)) {
    return xaRevPrepend(acc, a);
  } else if ((head(head(b)) < head(head(a)))) {
    return xaAirRaCsortMerge(a, tail(b), cons(head(b), acc));
  } else {
    return xaAirRaCsortMerge(tail(a), b, cons(head(a), acc));
  }
}

/** One pairwise merge pass over the runs. */
export function xaAirRaCsortPass(runs: unknown, acc: unknown): unknown {
  if ((runs === null)) {
    return reverse(acc);
  } else if ((tail(runs) === null)) {
    return reverse(cons(head(runs), acc));
  } else {
    return xaAirRaCsortPass(tail(tail(runs)), cons(xaAirRaCsortMerge(head(runs), head(tail(runs)), null), acc));
  }
}

/** Merges the runs until one remains. */
export function xaAirRaCsortOuter(runs: unknown): unknown {
  if ((tail(runs) === null)) {
    return head(runs);
  } else {
    return xaAirRaCsortOuter(xaAirRaCsortPass(runs, null));
  }
}

/**
 * Stable natural merge sort of pairs by integer `car`, specialized (no comparator call) for the interval walk's
 * vid-keyed hint events.
 */
export function xaAirRaSortCar(xs: unknown): unknown {
  if (((xs === null) || (tail(xs) === null))) {
    return xs;
  } else {
    return xaAirRaCsortOuter(xaAirRaCsortRuns(xs, null));
  }
}

/** Drops the leading events of `vid`. */
export function xaAirRaEvDropEq(evs: unknown, vid: unknown): unknown {
  if ((pairp(evs) && (head(head(evs)) === vid))) {
    return xaAirRaEvDropEq(tail(evs), vid);
  } else {
    return evs;
  }
}

/** Value of the first leading event of `vid`, or nil. */
export function xaAirRaEvFirst(evs: unknown, vid: unknown): unknown {
  if ((pairp(evs) && (head(head(evs)) === vid))) {
    return tail(head(evs));
  } else {
    return null;
  }
}

/**
 * Folds the leading tied-hint events of `vid` in program order: `(vid . src)` (a tied def) sets the hint, `(vid src)`
 * (a pure copy) sets it only while unset.
 */
export function xaAirRaEvTied(evs: unknown, vid: unknown, acc: unknown): unknown {
  if ((pairp(evs) && (head(head(evs)) === vid))) {
    const x = tail(head(evs));
    return xaAirRaEvTied(tail(evs), vid, (pairp(x) ? ((acc === null) ? head(x) : acc) : x));
  } else {
    return acc;
  }
}

/** Folds the leading partner events of `vid` in program order into a list of distinct partners (newest first). */
export function xaAirRaEvUniq(evs: unknown, vid: unknown, acc: unknown): unknown {
  if ((pairp(evs) && (head(head(evs)) === vid))) {
    return xaAirRaEvUniq(tail(evs), vid, xaAirRaAddUnique(tail(head(evs)), acc));
  } else {
    return acc;
  }
}

/**
 * Stable, polymorphic tail-recursive natural merge sort parameterized by a checked comparator (adjacent natural runs
 * merge pairwise until one remains).
 */
export function xaAirRaSortBy<A>(xs: readonly A[], lt: XaAirRaCmp<A>): readonly A[] {
  if (((xs === null) || (tail(xs) === null))) {
    return xs;
  } else {
    return xaAirRaMsortOuterBy(xaAirRaNatRuns(xs, lt, null), lt);
  }
}

/**
 * Merge intervals by (start, vreg ID), keeping the left run first on exact ties. This is the hot merge
 * path; avoid dispatching a comparator closure for each pair of interval heads.
 */
// local
function xaAirRaIvsortMerge(a: readonly unknown[], b: readonly unknown[], acc: readonly unknown[]): readonly unknown[] {
  if ((a === null)) {
    return xaRevPrepend(acc, b);
  } else if ((b === null)) {
    return xaRevPrepend(acc, a);
  } else {
    const av = head(a);
    const bv = head(b);
    const ap = al_vec_ref(av, 2n);
    const bp = al_vec_ref(bv, 2n);
    if (((bp < ap) || ((bp === ap) && (al_vec_ref(bv, 0n) < al_vec_ref(av, 0n))))) {
      return xaAirRaIvsortMerge(a, tail(b), cons(bv, acc));
    } else {
      return xaAirRaIvsortMerge(tail(a), b, cons(av, acc));
    }
  }
}

/**
 * Collects an ascending run of intervals (none ordered before its predecessor by (start, vreg ID), the order of
 * xa-air-ra-cmp-iv-start-lt) from `xs` after `prev`, reversed in `acc`; returns `(reversed-run . rest)`.
 */
// local
function xaAirRaIvsortAsc(xs: unknown, prev: unknown, sp: bigint, acc: unknown): unknown {
  if ((xs === null)) {
    return cons(acc, xs);
  } else {
    const x = head(xs);
    const sx = al_vec_ref(x, 2n);
    if (((sx < sp) || ((sx === sp) && (al_vec_ref(x, 0n) < al_vec_ref(prev, 0n))))) {
      return cons(acc, xs);
    } else {
      return xaAirRaIvsortAsc(tail(xs), x, sx, cons(x, acc));
    }
  }
}

/** Collects a strictly descending run of intervals by (start, vreg ID) (accumulated ascending); returns `(run . rest)`. */
// local
function xaAirRaIvsortDesc(xs: unknown, prev: unknown, sp: bigint, acc: unknown): unknown {
  if ((xs === null)) {
    return cons(acc, xs);
  } else {
    const x = head(xs);
    const sx = al_vec_ref(x, 2n);
    if (((sx < sp) || ((sx === sp) && (al_vec_ref(x, 0n) < al_vec_ref(prev, 0n))))) {
      return xaAirRaIvsortDesc(tail(xs), x, sx, cons(x, acc));
    } else {
      return cons(acc, xs);
    }
  }
}

/**
 * Natural ascending runs of an interval list by (start, vreg ID), in order: xa-air-ra-nat-runs specialized to the
 * interval order so the hot interval sort makes no comparator call per element.
 */
export function xaAirRaIvsortRuns(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    const x0 = head(xs);
    const rest = tail(xs);
    const s0 = al_vec_ref(x0, 2n);
    if ((pairp(rest) &&
      al_truthy((() => {
        const x1 = head(rest);
        const s1 = al_vec_ref(x1, 2n);
        return (
          al_bool((s1 < s0)) ||
          (al_bool((s1 === s0)) && al_bool((al_vec_ref(x1, 0n) < al_vec_ref(x0, 0n))))
        );
      })()))) {
      const r = xaAirRaIvsortDesc(rest, x0, s0, [x0]);
      return xaAirRaIvsortRuns(tail(r), cons(head(r), acc));
    } else {
      const r = xaAirRaIvsortAsc(rest, x0, s0, [x0]);
      return xaAirRaIvsortRuns(tail(r), cons(reverse(head(r)), acc));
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
    const a = head(runs);
    const tail_2 = tail(runs);
    const b = head(tail_2);
    const ab = (
      al_eq(cmpKind, sym("iv-start"))
        ? xaAirRaIvsortMerge(a, b, null)
        : xaAirRaMsortMerge(a, b, cmpKind, null)
    );
    return xaAirRaMsortPass(tail(tail_2), cmpKind, cons(ab, acc));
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
    return xaAirRaMsortOuter(xaAirRaIvsortRuns(xs, null), cmpKind);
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

/**
 * Collects an ascending (non-decreasing) integer run from `xs` after `prev`, reversed in `acc`; returns
 * `(reversed-run . rest)`.
 */
export function xaAirRaIsortAsc(xs: unknown, prev: unknown, acc: unknown): unknown {
  if (((xs === null) || (head(xs) < prev))) {
    return cons(acc, xs);
  } else {
    return xaAirRaIsortAsc(tail(xs), head(xs), cons(head(xs), acc));
  }
}

/** Collects a strictly descending integer run (accumulated ascending); returns `(run . rest)`. */
export function xaAirRaIsortDesc(xs: unknown, prev: unknown, acc: unknown): unknown {
  if ((pairp(xs) && (head(xs) < prev))) {
    return xaAirRaIsortDesc(tail(xs), head(xs), cons(head(xs), acc));
  } else {
    return cons(acc, xs);
  }
}

/** Natural ascending runs of an integer list, in order. */
export function xaAirRaIsortRuns(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else if ((pairp(tail(xs)) && (head(tail(xs)) < head(xs)))) {
    const r = xaAirRaIsortDesc(tail(xs), head(xs), [head(xs)]);
    return xaAirRaIsortRuns(tail(r), cons(head(r), acc));
  } else {
    const r = xaAirRaIsortAsc(tail(xs), head(xs), [head(xs)]);
    return xaAirRaIsortRuns(tail(r), cons(reverse(head(r)), acc));
  }
}

/** Merge of two ascending integer lists. */
export function xaAirRaIsortMerge(a: unknown, b: unknown, acc: unknown): unknown {
  if ((a === null)) {
    return xaRevPrepend(acc, b);
  } else if ((b === null)) {
    return xaRevPrepend(acc, a);
  } else if ((head(b) < head(a))) {
    return xaAirRaIsortMerge(a, tail(b), cons(head(b), acc));
  } else {
    return xaAirRaIsortMerge(tail(a), b, cons(head(a), acc));
  }
}

/** One pairwise merge pass over integer runs. */
export function xaAirRaIsortPass(runs: unknown, acc: unknown): unknown {
  if ((runs === null)) {
    return reverse(acc);
  } else if ((tail(runs) === null)) {
    return reverse(cons(head(runs), acc));
  } else {
    return xaAirRaIsortPass(tail(tail(runs)), cons(xaAirRaIsortMerge(head(runs), head(tail(runs)), null), acc));
  }
}

/** Merges integer runs until one remains. */
export function xaAirRaIsortOuter(runs: unknown): unknown {
  if ((tail(runs) === null)) {
    return head(runs);
  } else {
    return xaAirRaIsortOuter(xaAirRaIsortPass(runs, null));
  }
}

/** Ascending natural merge sort of an integer list, specialized (no comparator call) for vreg sets. */
export function xaAirRaIsort(xs: unknown): unknown {
  if (((xs === null) || (tail(xs) === null))) {
    return xs;
  } else {
    return xaAirRaIsortOuter(xaAirRaIsortRuns(xs, null));
  }
}

/** Canonicalizes an arbitrary integer list into a sorted, deduplicated integer set. */
export function xaAirRaIsetFromList(xs: XaAirRaIset): XaAirRaIset {
  if ((xs === null)) {
    return null;
  } else {
    return xaAirRaDedupSortedIntLoop(xaAirRaIsort(xs), 0n, null, null);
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

/**
 * Constructs a target register descriptor with pre-indexed class maps and combined unprotected pools, plus the
 * register numbering the linear scan works in (slots 23..27: index -> name vector, name -> index map, caller-saved
 * mask, and the nine candidate pools as index lists with their masks, see xa-air-ra-lx-cand-code).
 */
export function xaAirRaMkTarget(name: string, root: XaAirRaRegList, rawsave: XaAirRaRegList, scratch: XaAirRaRegList, fp: XaAirRaRegList, fpsave: XaAirRaRegList, pinned: XaAirRaRegList, reserved: XaAirRaRegList, stackAlign: bigint, args: XaAirRaRegList, rets: XaAirRaRegList): readonly unknown[] {
  const names = xaAppendFast(root, xaAppendFast(rawsave, xaAppendFast(scratch, xaAppendFast(fp, fpsave))));
  const _lim = (
    (xaListLen(names) > 60n)
      ? (() => { throw new Error(("air-ra: more than 60 allocatable registers on " + name)); })()
      : null
  );
  const idxM = xaAirRaMapFromList(names);
  const pools = [
    root,
    xaAppendFast(scratch, root),
    rawsave,
    xaAppendFast(rawsave, root),
    xaAppendFast(scratch, rawsave),
    xaAppendFast(xaAppendFast(scratch, rawsave), root),
    fpsave,
    xaAppendFast(fp, fpsave),
    fp
  ];
  const ipools = xaAirRaTgtIdxPools(pools, idxM, null);
  return [
    sym("ra-target"),
    name,
    root,
    rawsave,
    scratch,
    fp,
    fpsave,
    pinned,
    reserved,
    stackAlign,
    args,
    rets,
    xaAirRaMapFromList(root),
    xaAirRaMapFromList(rawsave),
    xaAirRaMapFromList(scratch),
    xaAirRaMapFromList(fp),
    xaAirRaMapFromList(fpsave),
    xaAirRaMapFromList(pinned),
    xaAirRaMapFromList(reserved),
    xaAppendFast(scratch, root),
    xaAppendFast(scratch, rawsave),
    xaAppendFast(fp, fpsave),
    xaAppendFast(scratch, fp),
    xaAirListToVec(names),
    idxM,
    xaAirRaTgtIdxMask(xaAppendFast(scratch, fp), idxM, 0n),
    xaAirListToVec(ipools),
    xaAirListToVec(xaAirRaTgtPoolMasks(ipools, null))
  ];
}

/** Register indices of every name list in `pools`, in order (names outside the numbering are dropped). */
export function xaAirRaTgtIdxPools(pools: unknown, idxM: unknown, acc: unknown): unknown {
  if ((pools === null)) {
    return reverse(acc);
  } else {
    return xaAirRaTgtIdxPools(tail(pools), idxM, cons(xaAirRaTgtIdxList(head(pools), idxM, null), acc));
  }
}

/** Register indices of a name list, in order. */
export function xaAirRaTgtIdxList(regs: unknown, idxM: unknown, acc: unknown): unknown {
  if ((regs === null)) {
    return reverse(acc);
  } else {
    const i = idxM.get(head(regs));
    return xaAirRaTgtIdxList(tail(regs), idxM, ((i === null) ? acc : cons(i, acc)));
  }
}

/** Fixnum register mask of a name list. */
export function xaAirRaTgtIdxMask(regs: unknown, idxM: unknown, acc: unknown): unknown {
  if ((regs === null)) {
    return acc;
  } else {
    const i = idxM.get(head(regs));
    return xaAirRaTgtIdxMask(tail(regs), idxM, ((i === null) ? acc : (acc | al_wrap((1n << (i & 63n))))));
  }
}

/** Fixnum masks of index lists. */
export function xaAirRaTgtPoolMasks(ipools: unknown, acc: unknown): unknown {
  if ((ipools === null)) {
    return reverse(acc);
  } else {
    return xaAirRaTgtPoolMasks(tail(ipools), cons(xaAirRaIdxListMask(head(ipools), 0n), acc));
  }
}

/** Fixnum mask of a register index list. */
export function xaAirRaIdxListMask(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return acc;
  } else {
    return xaAirRaIdxListMask(tail(xs), (acc | al_wrap((1n << (head(xs) & 63n)))));
  }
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

/** Accessor for the allocatable register names by linear-scan register index (root, rawsave, scratch, fp, fpsave). */
export function xaAirRaTgtRegNames(tgt: readonly unknown[]): readonly unknown[] {
  return al_vec_ref(tgt, 23n);
}

/** Accessor for the register name -> linear-scan index map. */
export function xaAirRaTgtRegIdxMap(tgt: readonly unknown[]): unknown {
  return al_vec_ref(tgt, 24n);
}

/** Accessor for the fixnum mask of the caller-saved registers (scratch and fp) a call or default safepoint clobbers. */
export function xaAirRaTgtCallerMask(tgt: readonly unknown[]): bigint {
  return al_vec_ref(tgt, 25n);
}

/** Accessor for the nine candidate pools as register index lists (see xa-air-ra-lx-cand-code for the numbering). */
export function xaAirRaTgtIdxPoolsVec(tgt: readonly unknown[]): readonly unknown[] {
  return al_vec_ref(tgt, 26n);
}

/** Accessor for the fixnum masks of the nine candidate pools. */
export function xaAirRaTgtPoolMaskVec(tgt: readonly unknown[]): readonly unknown[] {
  return al_vec_ref(tgt, 27n);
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
  return xaAirRaMkTarget("x86-64", ["rbx", "r14", "r15"], null, ["rax", "rcx", "rdx", "rsi", "rdi", "r8", "r9", "r10"], [
    "xmm0",
    "xmm1",
    "xmm2",
    "xmm3",
    "xmm4",
    "xmm5",
    "xmm6",
    "xmm7",
    "xmm8",
    "xmm9",
    "xmm10",
    "xmm11",
    "xmm12",
    "xmm13",
    "xmm14",
    "xmm15"
  ], null, ["r12", "r13", "rbp", "rsp"], ["r11"], 8n, ["rdi", "rsi", "rdx", "rcx", "r8", "r9"], ["rax", "rdx", "rcx", "r8"]);
}

/** Defines the x86-64 r15-pinned-TC descriptor (x86-64 Android: root `rbx/r14`, pinned `r12/r13/r15/rbp/rsp`). */
export function xaAirRaTargetX64R15(): unknown {
  return xaAirRaMkTarget("x86-64", ["rbx", "r14"], null, ["rax", "rcx", "rdx", "rsi", "rdi", "r8", "r9", "r10"], [
    "xmm0",
    "xmm1",
    "xmm2",
    "xmm3",
    "xmm4",
    "xmm5",
    "xmm6",
    "xmm7",
    "xmm8",
    "xmm9",
    "xmm10",
    "xmm11",
    "xmm12",
    "xmm13",
    "xmm14",
    "xmm15"
  ], null, ["r12", "r13", "r15", "rbp", "rsp"], ["r11"], 8n, ["rdi", "rsi", "rdx", "rcx", "r8", "r9"], ["rax", "rdx", "rcx", "r8"]);
}

/** Defines the Windows x64 descriptor (root `rbx/r14`, pinned `r12/r13/r15/rbp/rsp`, volatile FP `xmm0..xmm5` only). */
export function xaAirRaTargetWin64(): unknown {
  return xaAirRaMkTarget("x86-64", ["rbx", "r14"], null, ["rax", "rcx", "rdx", "rsi", "rdi", "r8", "r9", "r10"], ["xmm0", "xmm1", "xmm2", "xmm3", "xmm4", "xmm5"], null, ["r12", "r13", "r15", "rbp", "rsp"], ["r11"], 8n, ["rdi", "rsi", "rdx", "rcx", "r8", "r9"], ["rax", "rdx", "rcx", "r8"]);
}

/** Select the appropriate x86-64 RA target descriptor for a canonical target descriptor (or nil for default Linux). */
export function xaAirRaTargetForX64Td(td: unknown): unknown {
  if (((!(td === null)) && al_truthy(xaTgtWin64AbiP(td)))) {
    return xaAirRaTargetWin64();
  } else if (((!(td === null)) && al_truthy(xaTgtTcR15P(td)))) {
    return xaAirRaTargetX64R15();
  } else {
    return xaAirRaTargetX64();
  }
}

/** Defines the AArch64 target register descriptor (root `x19..x22`, rawsave `x23..x25`, fpsave `d8..d15`, reserved `x16/x17`). */
export function xaAirRaTargetA64(): unknown {
  return xaAirRaMkTarget("aarch64", ["x19", "x20", "x21", "x22"], ["x23", "x24", "x25"], [
    "x0",
    "x1",
    "x2",
    "x3",
    "x4",
    "x5",
    "x6",
    "x7",
    "x8",
    "x9",
    "x10",
    "x11",
    "x12",
    "x13",
    "x14",
    "x15"
  ], [
    "d0",
    "d1",
    "d2",
    "d3",
    "d4",
    "d5",
    "d6",
    "d7",
    "d16",
    "d17",
    "d18",
    "d19",
    "d20",
    "d21",
    "d22",
    "d23",
    "d24",
    "d25",
    "d26",
    "d27",
    "d28",
    "d29"
  ], ["d8", "d9", "d10", "d11", "d12", "d13", "d14", "d15"], ["x26", "x27", "x28", "x29", "x30", "sp", "x18"], ["x16", "x17"], 16n, ["x0", "x1", "x2", "x3", "x4", "x5", "x6", "x7"], ["x0", "x1", "x2", "x3", "x4", "x5", "x6", "x7"]);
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

/**
 * Constructs a MIR basic block with an explicit catch-handler flag and optional `h.catch.enter` target list
 * `((inst-idx . handler-bid) ...)` so arena-CFG analysis snapshots each handler's entry stack at `h.catch.enter`.
 * Every successor of a block built here is a normal successor; one with abnormal catch edges uses
 * xa-air-ra-mk-mblk-hca.
 */
export function xaAirRaMkMblkHc(bid: unknown, name: unknown, coldP: unknown, handlerP: unknown, params: unknown, minsts: unknown, succs: unknown, edgeCopies: unknown, catchEnters: unknown): unknown {
  if (pairp(catchEnters)) {
    return [
      bid,
      name,
      coldP,
      params,
      xaAirRaToVec(minsts),
      succs,
      edgeCopies,
      al_bool((!(handlerP === null))),
      catchEnters
    ];
  } else {
    return [bid, name, coldP, params, xaAirRaToVec(minsts), succs, edgeCopies, al_bool((!(handlerP === null)))];
  }
}

/**
 * Constructs a MIR basic block whose normal successors `norm-succs` (ascending, a subset of `succs`) are given
 * explicitly, for hand-built fixtures: `succs` minus `norm-succs` are abnormal catch edges, and slot 9 keeps the
 * normal successors only when some successor is reached solely by such an edge.
 */
export function xaAirRaMkMblkHn(bid: unknown, name: unknown, coldP: unknown, handlerP: unknown, params: unknown, minsts: unknown, succs: unknown, normSuccs: unknown, edgeCopies: unknown, catchEnters: unknown): unknown {
  if ((!(al_eq(normSuccs, succs) || al_truthy(xaAirRaIsetEqP(normSuccs, succs))))) {
    return xaAirRaMkMblkHca(bid, name, coldP, handlerP, params, minsts, succs, edgeCopies, catchEnters, normSuccs);
  } else {
    return xaAirRaMkMblkHc(bid, name, coldP, handlerP, params, minsts, succs, edgeCopies, catchEnters);
  }
}

/**
 * Constructs a MIR basic block carrying both `catch-enters` and the exact normal successor list `norm-succs`
 * (excluding abnormal catch-unwind edges) whenever abnormal edges are present on the block.
 */
export function xaAirRaMkMblkHca(bid: unknown, name: unknown, coldP: unknown, handlerP: unknown, params: unknown, minsts: unknown, succs: unknown, edgeCopies: unknown, catchEnters: unknown, normSuccs: unknown): unknown {
  return [
    bid,
    name,
    coldP,
    params,
    xaAirRaToVec(minsts),
    succs,
    edgeCopies,
    al_bool((!(handlerP === null))),
    catchEnters,
    normSuccs
  ];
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

/** Returns the ascending `((inst-idx . handler-bid) ...)` list of `h.catch.enter` targets in `b`, or nil. */
export function xaAirRaMblkCatchEnters(b: unknown): unknown {
  if ((al_len(b) > 8n)) {
    return al_vec_ref(b, 8n);
  } else {
    return null;
  }
}

/** Returns true when the block carries an explicit normal-successor list (slot 9) separate from abnormal catch edges. */
export function xaAirRaMblkHasNormSuccsP(b: unknown): unknown {
  return al_bool((al_len(b) > 9n));
}

/** Returns the block's normal CFG successor IDs (excluding abnormal catch-unwind edges when slot 9 is populated). */
export function xaAirRaMblkNormSuccs(b: unknown): unknown {
  if ((al_len(b) > 9n)) {
    return al_vec_ref(b, 9n);
  } else {
    return al_vec_ref(b, 5n);
  }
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

/**
 * Vreg id of AIR variable `nm` in a name table: a name -> id map, or a function value table whose `(vid ty ...)` entries
 * carry the bridge ids (see `xa-air-ra-bridge-vregs-v`); nil when absent.
 */
export function xaAirRaVmapGet(vmap: unknown, nm: unknown): unknown {
  const v = vmap.get(nm);
  if (pairp(v)) {
    return head(v);
  } else {
    return v;
  }
}

/** Representation of vreg `vid` in a rep table: a vector indexed by vreg id, or a vid -> rep map; nil when absent. */
export function xaAirRaVrepGet(vrep: unknown, vid: unknown): unknown {
  if (vecp(vrep)) {
    if ((numberp(vid) && (vid >= 0n) && (vid < al_len(vrep)))) {
      return al_vec_ref(vrep, vid);
    } else {
      return null;
    }
  } else {
    return vrep.get(vid);
  }
}

/**
 * Bridge vregs for the ordered variables `vars` with no map insert per variable: `(list vmap vrep vregs)` with the same
 * ids as `xa-air-ra-bridge-vregs-loop`, where vrep is the rep vector indexed by vreg id and vmap is `valtbl` itself
 * when its entries already carry every variable's position as their id (a freshly rebuilt table holding exactly the
 * variables), else a name -> id map. Read both through `xa-air-ra-vmap-get` and `xa-air-ra-vrep-get`.
 */
export function xaAirRaBridgeVregsV(vars: unknown, valtbl: unknown): unknown {
  const r = xaAirRaBridgeVregsScan(vars, valtbl, 0n, true, null, null);
  return [
    (
      (al_truthy(al_vec_ref(r, 0n)) && (!(valtbl === null)) && (al_len(valtbl) === al_vec_ref(r, 1n)))
        ? valtbl
        : xaAirRaBridgeVmapLoop(vars, 0n, new Map())
    ),
    xaAirListToVec(reverse(al_vec_ref(r, 2n))),
    xaAirListToVec(reverse(al_vec_ref(r, 3n)))
  ];
}

/**
 * One pass of `xa-air-ra-bridge-vregs-v`: `(vec ok n reps-rev vregs-rev)`, `ok` while each variable's value-table
 * entry holds its own position as the id.
 */
export function xaAirRaBridgeVregsScan(vars: unknown, valtbl: unknown, vid: unknown, ok: unknown, reps: unknown, acc: unknown): unknown {
  if ((vars === null)) {
    return [ok, vid, reps, acc];
  } else {
    const nm = head(vars);
    const ent = ((valtbl === null) ? null : valtbl.get(nm));
    const ty = nth(1n, ent);
    const rep = xaAirRaNormRep(((ty === null) ? "val" : ty));
    return xaAirRaBridgeVregsScan(tail(vars), valtbl, al_wrap((vid + 1n)), (al_truthy(ok) ? (pairp(ent) && al_eq(head(ent), vid)) : null), cons(rep, reps), cons([vid, nm, rep], acc));
  }
}

/** Name -> vreg id map of the ordered variables `vars` (a later duplicate name keeps the later id). */
export function xaAirRaBridgeVmapLoop(vars: unknown, vid: unknown, vmap: unknown): unknown {
  if ((vars === null)) {
    return vmap;
  } else {
    return xaAirRaBridgeVmapLoop(tail(vars), al_wrap((vid + 1n)), mapPut(vmap, head(vars), vid));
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
    const ty = nth(1n, ((valtbl === null) ? null : valtbl.get(nm)));
    const rep = xaAirRaNormRep(((ty === null) ? "val" : ty));
    return xaAirRaBridgeVregsLoop(tail(vars), valtbl, al_wrap((vid + 1n)), mapPut(vmap, nm, vid), mapPut(vrepM, vid, rep), cons([vid, nm, rep], acc));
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
    const vid = xaAirRaVmapGet(vmap, nm);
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
  return (
    al_equal(opstr, "h.cons") ||
    (
      al_equal(opstr, "h.vec.new") ||
      (
        al_equal(opstr, "h.vec.set") ||
        (
          al_equal(opstr, "h.vec.set.reuse") ||
          (
            al_equal(opstr, "h.map.put") ||
            (
              al_equal(opstr, "h.map.put.reuse") ||
              (
                al_equal(opstr, "h.rev.reuse") ||
                (
                  al_equal(opstr, "h.str.cat") ||
                  (
                    al_equal(opstr, "h.struct.new") ||
                    (
                      al_equal(opstr, "h.clo.new") ||
                      (
                        al_equal(opstr, "h.f64.box") ||
                        (
                          al_equal(opstr, "h.add") ||
                          (
                            al_equal(opstr, "h.sub") ||
                            (
                              al_equal(opstr, "h.mul") ||
                              (
                                al_equal(opstr, "h.div") ||
                                (
                                  al_equal(opstr, "h.mod") ||
                                  (
                                    al_equal(opstr, "h.equal") ||
                                    (
                                      al_equal(opstr, "l.alloc") ||
                                      (
                                        al_equal(opstr, "l.alloc.fill") ||
                                        (
                                          al_equal(opstr, "h.car") ||
                                          (
                                            al_equal(opstr, "h.cdr") ||
                                            (
                                              al_equal(opstr, "h.vec.ref") ||
                                              (al_equal(opstr, "h.map.get") || al_equal(opstr, "h.catch.exit"))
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
      )
    )
  );
}

/** Classifies AIR comparison and overflow-arithmetic ops that define hardware condition flags. */
export function xaAirRaBridgeIsFlagDefOpP(opstr: unknown): unknown {
  return (
    al_equal(opstr, "l.add.ovf") ||
    (
      al_equal(opstr, "l.sub.ovf") ||
      (
        al_equal(opstr, "l.mul.ovf") ||
        (
          al_equal(opstr, "l.add.c") ||
          (
            al_equal(opstr, "l.sub.c") ||
            (
              al_equal(opstr, "l.eq") ||
              (
                al_equal(opstr, "l.ne") ||
                (
                  al_equal(opstr, "l.lt") ||
                  (
                    al_equal(opstr, "l.le") ||
                    (
                      al_equal(opstr, "l.gt") ||
                      (
                        al_equal(opstr, "l.ge") ||
                        (
                          al_equal(opstr, "l.ult") ||
                          (
                            al_equal(opstr, "l.ule") ||
                            (
                              al_equal(opstr, "l.ugt") ||
                              (
                                al_equal(opstr, "l.uge") ||
                                (
                                  al_equal(opstr, "l.fcmp") ||
                                  (
                                    al_equal(opstr, "h.is") ||
                                    (
                                      al_equal(opstr, "h.null?") ||
                                      (
                                        al_equal(opstr, "h.lt") ||
                                        (
                                          al_equal(opstr, "h.le") ||
                                          (
                                            al_equal(opstr, "h.gt") ||
                                            (al_equal(opstr, "h.ge") || (al_equal(opstr, "h.eq") || al_equal(opstr, "h.ne")))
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
    )
  );
}

/** Classifies AIR binary ops lowered to destructive two-address x86-64 instructions needing a tied def. */
export function xaAirRaBridgeIsX642addrP(opstr: unknown): unknown {
  return (
    al_equal(opstr, "l.add") ||
    (
      al_equal(opstr, "l.sub") ||
      (
        al_equal(opstr, "l.and") ||
        (
          al_equal(opstr, "l.or") ||
          (
            al_equal(opstr, "l.xor") ||
            (
              al_equal(opstr, "l.shl") ||
              (
                al_equal(opstr, "l.shr") ||
                (
                  al_equal(opstr, "l.sar") ||
                  (
                    al_equal(opstr, "l.add.ovf") ||
                    (
                      al_equal(opstr, "l.sub.ovf") ||
                      (
                        al_equal(opstr, "h.fx.add") ||
                        (
                          al_equal(opstr, "h.fx.sub") ||
                          (
                            al_equal(opstr, "h.fx.and") ||
                            (
                              al_equal(opstr, "h.fx.or") ||
                              (
                                al_equal(opstr, "h.fx.xor") ||
                                (
                                  al_equal(opstr, "l.fadd") ||
                                  (al_equal(opstr, "l.fsub") || (al_equal(opstr, "l.fmul") || al_equal(opstr, "l.fdiv")))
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

/** Resolves an AIR instruction's destination names to their MIR vreg IDs. */
export function xaAirRaBridgeDstVids(dsts: unknown, vmap: unknown, acc: unknown): unknown {
  if ((dsts === null)) {
    return reverse(acc);
  } else {
    const vid = xaAirRaVmapGet(vmap, xaAirVDstName(head(dsts)));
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
      const vid = xaAirRaVmapGet(vmap, xaAirVOpArg1(a));
      if ((vid === null)) {
        return xaAirRaBridgeBuildUsesRaw(tail(rawArgs), al_wrap((rawIdx + 1n)), vmap, vrepM, opstr, target, callP, cloCallP, x64P, gidx, fidx, acc);
      } else {
        const rep0 = xaAirRaVrepGet(vrepM, vid);
        const rep = ((rep0 === null) ? "val" : rep0);
        const rk = xaAirRaRepKind(rep);
        const targs = xaAirRaTgtArgs(target);
        const tfp = xaAirRaTgtFp(target);
        const cloReg = (al_truthy(x64P) ? "r10" : "x9");
        const sdivP = (
          al_equal(opstr, "l.sdiv") ||
          (al_equal(opstr, "l.udiv") || (al_equal(opstr, "l.srem") || al_equal(opstr, "l.urem")))
        );
        const mulhP = (al_equal(opstr, "l.mulh") || al_equal(opstr, "l.umulh"));
        const shiftP = (al_equal(opstr, "l.shl") || (al_equal(opstr, "l.shr") || al_equal(opstr, "l.sar")));
        const con = ((al_truthy(cloCallP) && (rawIdx === 0n)) ? [sym("fixed"), cloReg] : (al_truthy(callP) ? (al_eq(rk, sym("fp")) ? ((fidx < 8n) ? [sym("fixed"), nth(fidx, tfp)] : sym("fp")) : (al_eq(rk, sym("simd")) ? sym("fp") : ((gidx < xaListLen(targs)) ? [sym("fixed"), nth(gidx, targs)] : sym("any")))) : ((al_truthy(x64P) && (al_truthy(sdivP) || al_truthy(mulhP)) && (rawIdx === 0n)) ? [sym("fixed"), "rax"] : ((al_truthy(x64P) && al_truthy(sdivP) && (rawIdx === 1n)) ? sym("scratch") : ((al_truthy(x64P) && al_truthy(shiftP) && (rawIdx === 1n)) ? [sym("fixed"), "rcx"] : ((al_eq(rk, sym("fp")) || al_eq(rk, sym("simd"))) ? sym("fp") : sym("any")))))));
        const gidx1 = (
          (al_truthy(callP) &&
            (!(al_truthy(cloCallP) && (rawIdx === 0n))) &&
            (!(al_eq(rk, sym("fp")))) &&
            (!(al_eq(rk, sym("simd")))))
            ? al_wrap((gidx + 1n))
            : gidx
        );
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
    const rep0 = xaAirRaVrepGet(vrepM, vid);
    const rep = ((rep0 === null) ? "val" : rep0);
    const rk = xaAirRaRepKind(rep);
    const trets = xaAirRaTgtRets(target);
    const tfp = xaAirRaTgtFp(target);
    const sdivP = (al_equal(opstr, "l.sdiv") || al_equal(opstr, "l.udiv"));
    const sremP = (al_equal(opstr, "l.srem") || al_equal(opstr, "l.urem"));
    const mulhP = (al_equal(opstr, "l.mulh") || al_equal(opstr, "l.umulh"));
    const con = (((idx === 0n) && al_truthy(x64P) && al_truthy(sdivP)) ? [sym("fixed"), "rax"] : (((idx === 0n) && al_truthy(x64P) && (al_truthy(sremP) || al_truthy(mulhP))) ? [sym("fixed"), "rdx"] : (((idx === 0n) && al_truthy(tied0Ok)) ? [sym("tied"), 0n] : ((al_truthy(callP) || al_truthy(retP)) ? (al_eq(rk, sym("fp")) ? ((fidx < 8n) ? [sym("fixed"), nth(fidx, tfp)] : sym("fp")) : (al_eq(rk, sym("simd")) ? sym("fp") : ((gidx < xaListLen(trets)) ? [sym("fixed"), nth(gidx, trets)] : sym("any")))) : ((al_eq(rk, sym("fp")) || al_eq(rk, sym("simd"))) ? sym("fp") : sym("any"))))));
    const gidx1 = (
      ((al_truthy(callP) || al_truthy(retP)) &&
        (!(al_eq(rk, sym("fp")))) &&
        (!(al_eq(rk, sym("simd")))))
        ? al_wrap((gidx + 1n))
        : gidx
    );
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
  const opstr = al_str(op);
  const x64P = al_equal(xaAirRaTgtName(target), "x86-64");
  const rawArgs = xaAirInstArgs(ins);
  const defVids = xaAirRaBridgeDstVids(xaAirInstDsts(ins), vmap, null);
  const attrs = xaAirInstAttrs(ins);
  const callP = xaAirVAnyCallOpP(opstr);
  const extCallP = al_equal(opstr, "call.ext");
  const extRawP = al_equal(opstr, "call.ext.raw");
  const cloCallP = (al_equal(opstr, "call.clo") || al_equal(opstr, "h.mv.call"));
  const ngAttr = xaAirVGetAttr(attrs, "nogc");
  const aeres = xaAirVAttrEffMask(attrs, 0n, null);
  const nogcCallP = (
    al_truthy(extRawP)
      ? extRawP
      : (
        al_equal(opstr, "call.rt") &&
        (
          al_bool((!(ngAttr === null))) &&
          (
            al_bool((!(tail(ngAttr) === null))) &&
            (
              al_bool(((tail(aeres) & 28n) === 0n)) &&
              al_bool((xaAirVHasAttrP(attrs, "safepoint") === null))
            )
          )
        )
      )
  );
  const arenaEnterP = al_equal(opstr, "h.arena.enter");
  const arenaExitP = al_equal(opstr, "h.arena.exit");
  const catchEnterP = al_equal(opstr, "h.catch.enter");
  const catchExitP = al_equal(opstr, "h.catch.exit");
  const safepointP = al_or(
    (al_truthy(callP) ? al_bool((!al_truthy(nogcCallP))) : null),
    () => (
      al_truthy(arenaExitP)
        ? arenaExitP
        : (
          al_truthy(catchEnterP)
            ? catchEnterP
            : (al_truthy(catchExitP) ? catchExitP : xaAirRaBridgeIsHGcOpP(opstr))
        )
    )
  );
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
  const sdivP = (
    al_equal(opstr, "l.sdiv") ||
    (al_equal(opstr, "l.udiv") || (al_equal(opstr, "l.srem") || al_equal(opstr, "l.urem")))
  );
  const mulClobP = (
    al_equal(opstr, "l.mulh") ||
    (
      al_equal(opstr, "l.umulh") ||
      (al_equal(opstr, "l.mul.ovf") || (al_equal(opstr, "h.fx.div") || al_equal(opstr, "h.fx.mod")))
    )
  );
  const sysP = al_equal(opstr, "l.sys");
  const clobbers = (al_truthy(extCallP) ? append(xaAirRaTgtAllCaller(target), xaAirRaTgtRoot(target)) : ((al_truthy(callP) || al_truthy(arenaExitP) || al_truthy(safepointP) || al_truthy(arenaEnterP)) ? xaAirRaTgtAllCaller(target) : ((al_truthy(x64P) && al_truthy(sysP)) ? ["rax", "rcx", "r11"] : (al_truthy(sysP) ? xaAirRaTgtScratch(target) : ((al_truthy(x64P) && (al_truthy(sdivP) || al_truthy(mulClobP))) ? ["rax", "rdx"] : null)))));
  const uses = xaAirRaBridgeBuildUsesRaw(rawArgs, 0n, vmap, vrepM, opstr, target, callP, cloCallP, x64P, 0n, 0n, null);
  const tied0Ok = (
    al_truthy(x64P)
      ? (
        al_truthy(xaAirRaBridgeIsX642addrP(opstr))
          ? (al_truthy(xaAirRaBridgeRawArg0VarP(rawArgs)) ? (pairp(uses) && pairp(defVids)) : null)
          : null
      )
      : null
  );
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
      const vid = xaAirRaVmapGet(vmap, xaAirVOpArg1(aop));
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
    const opstr = al_str(xaAirInstOp(ins));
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
    const opstr = al_str(xaAirInstOp(ins));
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
  const tr = (
    (term === null)
      ? cons(null, null)
      : xaAirRaBridgeBlkRefsLoop(xaAirTermArgs(term), bmap, [], new Map(), null, null)
  );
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
    const tmOp = ((term === null) ? "" : al_str(xaAirTermOp(term)));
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

/** Scans AIR block body instructions for `h.catch.enter` sites and returns `(inst-idx . handler-bid)` pairs in order. */
export function xaAirRaBridgeCatchEntersInsts(insts: unknown, i: unknown, n: unknown, bmap: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return reverse(acc);
  } else {
    const ins = xaAirVInstAt(insts, i);
    const op = xaAirInstOp(ins);
    if ((al_eq(op, sym("h.catch.enter")) || al_equal(op, "h.catch.enter"))) {
      const refs = xaAirRaBridgeBlkRefsLoop(xaAirInstArgs(ins), bmap, [], new Map(), null, null);
      const hid = (pairp(head(refs)) ? head(head(refs)) : null);
      return xaAirRaBridgeCatchEntersInsts(insts, al_wrap((i + 1n)), n, bmap, ((hid === null) ? acc : cons(cons(i, hid), acc)));
    } else {
      return xaAirRaBridgeCatchEntersInsts(insts, al_wrap((i + 1n)), n, bmap, acc);
    }
  }
}

/** Returns true if any MIR instruction in a list has at least one bit set from the given flags mask. */
export function xaAirRaBridgeAnyFlagP(minsts: unknown, mask: unknown): unknown {
  if ((minsts === null)) {
    return null;
  } else if ((!((al_vec_ref(head(minsts), 4n) & mask) === 0n))) {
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
    const tmOp = al_str(xaAirTermOp(tm));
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
    const normSuccs = xaAirRaIsetFromList(xaAppendFast(head(hcaseRefs), head(trefs)));
    const succs = ((abnSuccs === null) ? normSuccs : xaAirRaIsetUnion(abnSuccs, normSuccs));
    const ecs = xaAppendFast(tail(hcaseRefs), tail(trefs));
    const hasCe = xaAirRaBridgeAnyFlagP(minstsBody, 64n);
    const ceTargets = (
      al_truthy(hasCe)
        ? xaAirRaBridgeCatchEntersInsts(insts, 0n, xaAirVNinsts(insts), bmap, null)
        : null
    );
    const blkCatch = (
      al_truthy(handlerP)
        ? handlerP
        : (al_truthy(hasCe) ? hasCe : al_or(xaAirRaBridgeAnyFlagP(minsts, 128n), () => cretP))
    );
    const blkSp = (al_truthy(blkCatch) ? blkCatch : xaAirRaBridgeAnyFlagP(minsts, 1n));
    const mblk = (
      (abnSuccs === null)
        ? xaAirRaMkMblkHc(i, bname, coldP, handlerP, params, minsts, succs, ecs, ceTargets)
        : xaAirRaMkMblkHca(i, bname, coldP, handlerP, params, minsts, succs, ecs, ceTargets, normSuccs)
    );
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
  const abnEdgesM = (
    ((nblks === 0n) || (!(al_truthy(xaAirRaBlocksHaveHandlerP(blocks, 0n, nblks)))))
      ? new Map()
      : xaAirRaBridgeCatchWl(xaAirRaQPush(0n, cons(null, null)), mapPut(new Map(), 0n, true), blocks, bmap, mapPut(new Map(), 0n, null), new Map())
  );
  const bres = xaAirRaBridgeBlocksLoop(blocks, 0n, nblks, bmap, bpvids, vmap, vrepM, abnEdgesM, target, null, null, null);
  return xaAirRaMkMfn(xaAirFnName(airFn), vregs, nth(0n, bres), nth(1n, bres), nth(2n, bres), xaAirFnAttrs(airFn));
}

/** Returns true if `needle` occurs anywhere inside `hay` (non-allocating native substring search). */
export function xaAirRaStrHasP(hay: unknown, needle: unknown): unknown {
  return al_bool((stringFind(hay, needle, 0n) >= 0n));
}

/** True when all bytes of `s` from index `i` to `n` are ASCII digits `0..9`. */
export function xaAirRaAllDigitsP(s: unknown, i: unknown, n: unknown): unknown {
  if ((i >= n)) {
    return true;
  } else {
    const c = al_at(s, i);
    if (((c >= 48n) && (c <= 57n))) {
      return xaAirRaAllDigitsP(s, al_wrap((i + 1n)), n);
    } else {
      return null;
    }
  }
}

/**
 * Fast negative filter for compiler-generated `<2..3 lowercase letters>_<digits>` block names (such as `lb_0`,
 * `cth_1`, `cel_2`, `thn_0`, `els_1`, `ifj_3`, `and_2`, `or_3`, `entry`) that cannot contain slow/err/trap/oob/fail.
 */
export function xaAirRaColdNameP(nm: unknown): unknown {
  const n = al_len(nm);
  if ((n < 3n)) {
    return null;
  } else if (((n === 5n) && al_equal(nm, "entry"))) {
    return null;
  } else if (((n >= 4n) && (al_at(nm, 2n) === 95n) && al_truthy(xaAirRaAllDigitsP(nm, 3n, n)))) {
    return null;
  } else if (((n >= 5n) &&
    (al_at(nm, 3n) === 95n) &&
    al_truthy(xaAirRaAllDigitsP(nm, 4n, n)) &&
    al_truthy((() => {
      const c0 = al_at(nm, 0n);
      return (
        al_bool((!(c0 === 101n))) &&
        (al_bool((!(c0 === 69n))) && (al_bool((!(c0 === 111n))) && al_bool((!(c0 === 79n)))))
      );
    })()))) {
    return null;
  } else {
    const low = stringDowncase(nm);
    return al_or(
      xaAirRaStrHasP(low, "slow"),
      () => al_or(
        xaAirRaStrHasP(low, "err"),
        () => al_or(
          xaAirRaStrHasP(low, "trap"),
          () => al_or(xaAirRaStrHasP(low, "oob"), () => xaAirRaStrHasP(low, "fail"))
        )
      )
    );
  }
}

/** Heuristically identifies cold blocks (cold/handler attr, trap/tailcall terminator, or slow/err/oob label) to defer in layout. */
export function xaAirRaRpoColdBlkP(blk: unknown): unknown {
  return al_or(
    al_vec_ref(blk, 2n),
    () => al_or(
      al_vec_ref(blk, 7n),
      () => (() => {
        const minsts = al_vec_ref(blk, 4n);
        const nm = al_len(minsts);
        const tmOp = ((nm > 0n) ? al_vec_ref(al_vec_ref(minsts, al_wrap((nm - 1n))), 0n) : "");
        return al_or(
          xaAirVTailcallOpP(tmOp),
          () => (
            al_equal(tmOp, "trap")
              ? true
              : (() => {
                const bn = al_vec_ref(blk, 1n);
                return xaAirRaColdNameP((stringp(bn) ? bn : al_str(bn)));
              })()
          )
        );
      })()
    )
  );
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
 * Block-id sets for the DFS walks: a fixnum bitmask when the function has at most 60 blocks, else a persistent
 * i64-vec of 32-bit words (an update copies only nblks/32 words, no map node).
 */
export function xaAirRaBsetNew(nblks: unknown): unknown {
  if ((nblks <= 60n)) {
    return 0n;
  } else {
    return new Array(al_idx(al_wrap(((nblks >> 5n) + 1n)))).fill(0n);
  }
}

/** True when block `b` is in block set `bs`. */
export function xaAirRaBsetHas(bs: unknown, b: unknown): unknown {
  if (numberp(bs)) {
    return al_bool((!((bs & al_wrap((1n << (b & 63n)))) === 0n)));
  } else {
    return al_bool((!((al_vec_ref(bs, (b >> 5n)) & al_wrap((1n << ((b & 31n) & 63n)))) === 0n)));
  }
}

/** Block set `bs` with `b` added. */
export function xaAirRaBsetAdd(bs: unknown, b: unknown): unknown {
  if (numberp(bs)) {
    return (bs | al_wrap((1n << (b & 63n))));
  } else {
    const w = (b >> 5n);
    return i64VecSet(bs, w, (al_vec_ref(bs, w) | al_wrap((1n << ((b & 31n) & 63n)))));
  }
}

/** Block set `bs` with `b` removed. */
export function xaAirRaBsetDel(bs: unknown, b: unknown): unknown {
  if (numberp(bs)) {
    return xaAirRaBmAndnot(bs, al_wrap((1n << (b & 63n))));
  } else {
    const w = (b >> 5n);
    return i64VecSet(bs, w, xaAirRaBmAndnot(al_vec_ref(bs, w), al_wrap((1n << ((b & 31n) & 63n)))));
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
      return xaAirRaRpoHeadsLoop(remStk, blks, nblks, vis, xaAirRaBsetDel(onstk, bid), heads);
    } else {
      const s = head(remSuccs);
      const nstk = cons(cons(bid, tail(remSuccs)), remStk);
      if (((s < 0n) || (s >= nblks))) {
        return xaAirRaRpoHeadsLoop(nstk, blks, nblks, vis, onstk, heads);
      } else if (al_truthy(xaAirRaBsetHas(onstk, s))) {
        const child = xaAirRaRpoPathChild(nstk, s);
        const cur = heads.get(s);
        return xaAirRaRpoHeadsLoop(nstk, blks, nblks, vis, onstk, mapPut(heads, s, ((child === null) ? cur : cons(child, cur))));
      } else if (al_truthy(xaAirRaBsetHas(vis, s))) {
        return xaAirRaRpoHeadsLoop(nstk, blks, nblks, vis, onstk, heads);
      } else {
        return xaAirRaRpoHeadsLoop(cons(cons(s, al_vec_ref(al_vec_ref(blks, s), 5n)), nstk), blks, nblks, xaAirRaBsetAdd(vis, s), xaAirRaBsetAdd(onstk, s), heads);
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
  const ss = xaAirRaRpoSplitSuccs(al_vec_ref(al_vec_ref(blks, bid), 5n), coldV, null, null);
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
      if (((s >= 0n) && (s < nblks) && (!(al_truthy(xaAirRaBsetHas(vis, s)))))) {
        const ssuccs = xaAirRaRpoOrderSuccs(s, blks, coldV, heads, nblks);
        return xaAirRaRpoDfsLoop(cons(cons(s, ssuccs), nstk), blks, coldV, heads, nblks, xaAirRaBsetAdd(vis, s), rpo);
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
  } else if ((!(al_truthy(xaAirRaBsetHas(vis, i))))) {
    const ssuccs = xaAirRaRpoOrderSuccs(i, blks, coldV, heads, nblks);
    const res = xaAirRaRpoDfsLoop([cons(i, ssuccs)], blks, coldV, heads, nblks, xaAirRaBsetAdd(vis, i), null);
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
    const coldP = al_vec_ref(al_vec_ref(blks, bid), 2n);
    if (al_truthy(coldP)) {
      return xaAirRaRpoPartitionCold(tail(order), blks, hotAcc, cons(bid, coldAcc));
    } else {
      return xaAirRaRpoPartitionCold(tail(order), blks, cons(bid, hotAcc), coldAcc);
    }
  }
}

/** Computes the linear block order for interval numbering with entry block 0 first and cold/unreachable blocks last. */
export function xaAirRaRpoOrder(mfn: unknown): unknown {
  const blks = al_vec_ref(mfn, 3n);
  return xaAirRaRpoOrderCv(mfn, xaAirRaRpoColdVecLoop(blks, 0n, al_len(blks), null));
}

/** In-place block set of `nblks` (more than 60) blocks holding block 0. */
// local
/** @unique -> !i64-vec */
function xaAirRaBsetU0(nblks: unknown): bigint[] {
  return i64VecSet(new Array(al_idx(al_wrap(((nblks >> 5n) + 1n)))).fill(0n), 0n, 1n);
}

/** xa-air-ra-rpo-heads-loop over in-place block sets (`vis`, `onstk`: unique bsets of more than 60 blocks). */
// local
/** @unique vis: !i64-vec, onstk: !i64-vec */
function xaAirRaRpoHeadsLoopU(stk: unknown, blks: unknown, nblks: unknown, vis: bigint[], onstk: bigint[], heads: unknown): unknown {
  if ((stk === null)) {
    return heads;
  } else {
    const top = head(stk);
    const remStk = tail(stk);
    const bid = head(top);
    const remSuccs = tail(top);
    if ((remSuccs === null)) {
      return xaAirRaRpoHeadsLoopU(remStk, blks, nblks, vis, i64VecSet(
        onstk,
        (bid >> 5n),
        xaAirRaBmAndnot(al_vec_ref(onstk, (bid >> 5n)), al_wrap((1n << ((bid & 31n) & 63n))))
      ), heads);
    } else {
      const s = head(remSuccs);
      const nstk = cons(cons(bid, tail(remSuccs)), remStk);
      if (((s < 0n) || (s >= nblks))) {
        return xaAirRaRpoHeadsLoopU(nstk, blks, nblks, vis, onstk, heads);
      } else if ((!((al_vec_ref(onstk, (s >> 5n)) & al_wrap((1n << ((s & 31n) & 63n)))) === 0n))) {
        const child = xaAirRaRpoPathChild(nstk, s);
        const cur = heads.get(s);
        return xaAirRaRpoHeadsLoopU(nstk, blks, nblks, vis, onstk, mapPut(heads, s, ((child === null) ? cur : cons(child, cur))));
      } else if ((!((al_vec_ref(vis, (s >> 5n)) & al_wrap((1n << ((s & 31n) & 63n)))) === 0n))) {
        return xaAirRaRpoHeadsLoopU(nstk, blks, nblks, vis, onstk, heads);
      } else {
        return xaAirRaRpoHeadsLoopU(cons(cons(s, al_vec_ref(al_vec_ref(blks, s), 5n)), nstk), blks, nblks, i64VecSet(vis, (s >> 5n), (al_vec_ref(vis, (s >> 5n)) | al_wrap((1n << ((s & 31n) & 63n))))), i64VecSet(onstk, (s >> 5n), (al_vec_ref(onstk, (s >> 5n)) | al_wrap((1n << ((s & 31n) & 63n))))), heads);
      }
    }
  }
}

/**
 * xa-air-ra-rpo-dfs-loop then xa-air-ra-rpo-unreached-loop over an in-place visited set `vis` (more than 60 blocks):
 * a finished traversal `rpo` is appended to `acc`, then the next unvisited block from `i` on starts another; returns
 * the whole order.
 */
// local
/** @unique vis: !i64-vec */
function xaAirRaRpoDfsAllU(stk: unknown, i: unknown, blks: unknown, coldV: unknown, heads: unknown, nblks: unknown, vis: bigint[], rpo: unknown, acc: unknown): unknown {
  if ((stk === null)) {
    const acc1 = ((rpo === null) ? acc : xaAppendFast(acc, rpo));
    if ((i >= nblks)) {
      return acc1;
    } else if (((al_vec_ref(vis, (i >> 5n)) & al_wrap((1n << ((i & 31n) & 63n)))) === 0n)) {
      return xaAirRaRpoDfsAllU([cons(i, xaAirRaRpoOrderSuccs(i, blks, coldV, heads, nblks))], al_wrap((i + 1n)), blks, coldV, heads, nblks, i64VecSet(vis, (i >> 5n), (al_vec_ref(vis, (i >> 5n)) | al_wrap((1n << ((i & 31n) & 63n))))), null, acc1);
    } else {
      return xaAirRaRpoDfsAllU(null, al_wrap((i + 1n)), blks, coldV, heads, nblks, vis, null, acc1);
    }
  } else {
    const top = head(stk);
    const remStk = tail(stk);
    const bid = head(top);
    const remSuccs = tail(top);
    if ((remSuccs === null)) {
      return xaAirRaRpoDfsAllU(remStk, i, blks, coldV, heads, nblks, vis, cons(bid, rpo), acc);
    } else {
      const s = head(remSuccs);
      const nstk = cons(cons(bid, tail(remSuccs)), remStk);
      if (((s >= 0n) &&
        (s < nblks) &&
        ((al_vec_ref(vis, (s >> 5n)) & al_wrap((1n << ((s & 31n) & 63n)))) === 0n))) {
        return xaAirRaRpoDfsAllU(cons(cons(s, xaAirRaRpoOrderSuccs(s, blks, coldV, heads, nblks)), nstk), i, blks, coldV, heads, nblks, i64VecSet(vis, (s >> 5n), (al_vec_ref(vis, (s >> 5n)) | al_wrap((1n << ((s & 31n) & 63n))))), rpo, acc);
      } else {
        return xaAirRaRpoDfsAllU(nstk, i, blks, coldV, heads, nblks, vis, rpo, acc);
      }
    }
  }
}

/**
 * xa-air-ra-rpo-order with the per-block cold predicates `cold-v` already computed (in-place visited and on-stack
 * sets above 60 blocks).
 */
export function xaAirRaRpoOrderCv(mfn: unknown, coldV: unknown): unknown {
  const blks = al_vec_ref(mfn, 3n);
  const nblks = al_len(blks);
  if ((nblks === 0n)) {
    return null;
  } else if ((nblks > 60n)) {
    const heads = xaAirRaRpoHeadsLoopU([cons(0n, al_vec_ref(al_vec_ref(blks, 0n), 5n))], blks, nblks, xaAirRaBsetU0(nblks), xaAirRaBsetU0(nblks), new Map());
    const s0 = xaAirRaRpoOrderSuccs(0n, blks, coldV, heads, nblks);
    return xaAirRaRpoDfsAllU([cons(0n, s0)], 1n, blks, coldV, heads, nblks, xaAirRaBsetU0(nblks), null, null);
  } else {
    const s00 = xaAirRaBsetAdd(xaAirRaBsetNew(nblks), 0n);
    const heads = xaAirRaRpoHeadsLoop([cons(0n, al_vec_ref(al_vec_ref(blks, 0n), 5n))], blks, nblks, s00, s00, new Map());
    const s0 = xaAirRaRpoOrderSuccs(0n, blks, coldV, heads, nblks);
    const res0 = xaAirRaRpoDfsLoop([cons(0n, s0)], blks, coldV, heads, nblks, s00, null);
    const reachRpo = tail(res0);
    const allRpo = xaAirRaRpoUnreachedLoop(1n, nblks, blks, coldV, heads, head(res0), reachRpo);
    return allRpo;
  }
}

/** Extracts all vreg IDs from a MIR operand list for per-block use/def scanning. */
export function xaAirRaLivOpndsVids(opnds: unknown, acc: unknown): unknown {
  if ((opnds === null)) {
    return acc;
  } else {
    return xaAirRaLivOpndsVids(tail(opnds), cons(al_vec_ref(head(opnds), 1n), acc));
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
    const v = al_vec_ref(head(opnds), 1n);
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
    const v = al_vec_ref(head(opnds), 1n);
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
    const r1 = xaAirRaLivScanUseOpnds(al_vec_ref(mi, 1n), defM, useM, useAcc);
    const r2 = xaAirRaLivScanDefOpnds(al_vec_ref(mi, 2n), defM, defAcc);
    return xaAirRaLivBlkUdInsts(minsts, al_wrap((i + 1n)), n, head(r1), head(r2), tail(r1), tail(r2));
  }
}

/** True when integer `x` occurs in list `xs`. */
export function xaAirRaMemqInt(x: unknown, xs: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else if ((head(xs) === x)) {
    return true;
  } else {
    return xaAirRaMemqInt(x, tail(xs));
  }
}

/** Prepends the use operands of `opnds` not defined earlier in the block (`defs`, a plain list) to `acc`. */
export function xaAirRaLivSmallUses(opnds: unknown, defs: unknown, acc: unknown): unknown {
  if ((opnds === null)) {
    return acc;
  } else {
    const v = al_vec_ref(head(opnds), 1n);
    return xaAirRaLivSmallUses(tail(opnds), defs, (al_truthy(xaAirRaMemqInt(v, defs)) ? acc : cons(v, acc)));
  }
}

/** Prepends the def operands of `opnds` to `acc`. */
export function xaAirRaLivSmallDefs(opnds: unknown, acc: unknown): unknown {
  if ((opnds === null)) {
    return acc;
  } else {
    return xaAirRaLivSmallDefs(tail(opnds), cons(al_vec_ref(head(opnds), 1n), acc));
  }
}

/**
 * Small-block form of xa-air-ra-liv-blk-ud-insts with plain lists for the def set (a short block's linear membership
 * test beats map updates); the final sorted sets are identical.
 */
export function xaAirRaLivSmallUdInsts(minsts: unknown, i: unknown, n: unknown, useAcc: unknown, defAcc: unknown): unknown {
  if ((i >= n)) {
    return cons(xaAirRaIsetFromList(useAcc), xaAirRaIsetFromList(defAcc));
  } else {
    const mi = al_vec_ref(minsts, i);
    return xaAirRaLivSmallUdInsts(minsts, al_wrap((i + 1n)), n, xaAirRaLivSmallUses(al_vec_ref(mi, 1n), defAcc, useAcc), xaAirRaLivSmallDefs(al_vec_ref(mi, 2n), defAcc));
  }
}

/**
 * Bitset form of xa-air-ra-liv-scan-use-opnds over vreg ids `0..lim-1` (`use-s` / `def-s`: block sets, see
 * xa-air-ra-bset-has); returns `(use-s . use-acc)`, or nil at an operand id that is not a fixnum in range.
 */
export function xaAirRaLivBsScanUses(opnds: unknown, lim: unknown, defS: unknown, useS: unknown, useAcc: unknown): unknown {
  if ((opnds === null)) {
    return cons(useS, useAcc);
  } else {
    const v = al_vec_ref(head(opnds), 1n);
    if (((!numberp(v)) || (v < 0n) || (v >= lim))) {
      return null;
    } else if ((al_truthy(xaAirRaBsetHas(defS, v)) || al_truthy(xaAirRaBsetHas(useS, v)))) {
      return xaAirRaLivBsScanUses(tail(opnds), lim, defS, useS, useAcc);
    } else {
      return xaAirRaLivBsScanUses(tail(opnds), lim, defS, xaAirRaBsetAdd(useS, v), cons(v, useAcc));
    }
  }
}

/** Bitset form of xa-air-ra-liv-scan-def-opnds; returns `(def-s . def-acc)`, or nil at an out-of-range operand id. */
export function xaAirRaLivBsScanDefs(opnds: unknown, lim: unknown, defS: unknown, defAcc: unknown): unknown {
  if ((opnds === null)) {
    return cons(defS, defAcc);
  } else {
    const v = al_vec_ref(head(opnds), 1n);
    if (((!numberp(v)) || (v < 0n) || (v >= lim))) {
      return null;
    } else if (al_truthy(xaAirRaBsetHas(defS, v))) {
      return xaAirRaLivBsScanDefs(tail(opnds), lim, defS, defAcc);
    } else {
      return xaAirRaLivBsScanDefs(tail(opnds), lim, xaAirRaBsetAdd(defS, v), cons(v, defAcc));
    }
  }
}

/**
 * Bitset form of xa-air-ra-liv-blk-ud-insts (a set update copies lim/32 words instead of a map path); nil when an
 * operand id falls outside `0..lim-1`.
 */
export function xaAirRaLivBsUdInsts(minsts: unknown, i: unknown, n: unknown, lim: unknown, useS: unknown, defS: unknown, useAcc: unknown, defAcc: unknown): unknown {
  if ((i >= n)) {
    return cons(xaAirRaIsetFromList(useAcc), xaAirRaIsetFromList(defAcc));
  } else {
    const mi = al_vec_ref(minsts, i);
    const r1 = xaAirRaLivBsScanUses(al_vec_ref(mi, 1n), lim, defS, useS, useAcc);
    if ((r1 === null)) {
      return null;
    } else {
      const r2 = xaAirRaLivBsScanDefs(al_vec_ref(mi, 2n), lim, defS, defAcc);
      if ((r2 === null)) {
        return null;
      } else {
        return xaAirRaLivBsUdInsts(minsts, al_wrap((i + 1n)), n, lim, head(r1), head(r2), tail(r1), tail(r2));
      }
    }
  }
}

/**
 * A block's sorted `(use-set . def-set)`: lists for blocks of at most 12 instructions, beyond them block sets over the
 * vreg ids `0..lim-1` when `lim` is positive and every operand id is in range, else maps.
 */
export function xaAirRaLivBlkUd(minsts: unknown, lim: unknown): unknown {
  const n = al_len(minsts);
  if ((n <= 12n)) {
    return xaAirRaLivSmallUdInsts(minsts, 0n, n, null, null);
  } else {
    const r = (
      (lim > 0n)
        ? xaAirRaLivBsUdInsts(minsts, 0n, n, lim, xaAirRaBsetNew(lim), xaAirRaBsetNew(lim), null, null)
        : null
    );
    if ((r === null)) {
      return xaAirRaLivBlkUdInsts(minsts, 0n, n, new Map(), new Map(), null, null);
    } else {
      return r;
    }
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

/** Value of integer key `k` in association list `al`, or nil. */
export function xaAirRaAlistGetInt(k: unknown, al: unknown): unknown {
  if ((al === null)) {
    return null;
  } else if ((head(head(al)) === k)) {
    return tail(head(al));
  } else {
    return xaAirRaAlistGetInt(k, tail(al));
  }
}

/** Association list `al` with integer key `k` bound to `v` (an existing binding is replaced where it stands). */
export function xaAirRaAlistPutInt(k: unknown, v: unknown, al: unknown, acc: unknown): unknown {
  if ((al === null)) {
    return cons(cons(k, v), reverse(acc));
  } else if ((head(head(al)) === k)) {
    return xaRevPrepend(acc, cons(cons(k, v), tail(al)));
  } else {
    return xaAirRaAlistPutInt(k, v, tail(al), cons(head(al), acc));
  }
}

/**
 * Builds a per-successor association list of sorted edge-copy source vreg sets for a block (a block has few
 * successors, so a list beats a map).
 */
export function xaAirRaLivEcMapLoop(ecs: unknown, ecMap: unknown): unknown {
  if ((ecs === null)) {
    return ecMap;
  } else {
    const e = head(ecs);
    const sbid = nth(0n, e);
    const srcs = xaAirRaIsetFromList(xaAirRaLivEcSrcs(nth(1n, e), null));
    const prev = xaAirRaAlistGetInt(sbid, ecMap);
    const merged = ((prev === null) ? srcs : xaAirRaIsetUnion(prev, srcs));
    return xaAirRaLivEcMapLoop(tail(ecs), xaAirRaAlistPutInt(sbid, merged, ecMap, null));
  }
}

/** Total length of the successor lists of blocks `i..n-1`: an upper bound on the predecessor entries. */
export function xaAirRaLpNsucc(blks: unknown, i: unknown, n: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return acc;
  } else {
    return xaAirRaLpNsucc(blks, al_wrap((i + 1n)), n, al_wrap((acc + xaListLen(al_vec_ref(al_vec_ref(blks, i), 5n)))));
  }
}

/** Counts block `b1 - 1` once in `pv[s]` for each in-range successor `s` of `succs`. */
// local
/** @unique pv: !i64-vec, -> !i64-vec */
function xaAirRaLpCountSuccs(succs: unknown, b1: unknown, n: unknown, pv: bigint[]): bigint[] {
  if ((succs === null)) {
    return pv;
  } else {
    const s = head(succs);
    if (((s >= 0n) && (s < n) && (!(al_vec_ref(pv, al_wrap((n + s))) === b1)))) {
      return xaAirRaLpCountSuccs(tail(succs), b1, n, i64VecSet(i64VecSet(pv, s, al_wrap((al_vec_ref(pv, s) + 1n))), al_wrap((n + s)), b1));
    } else {
      return xaAirRaLpCountSuccs(tail(succs), b1, n, pv);
    }
  }
}

/** Predecessor counts from the successor lists of blocks `i..n-1`. */
// local
/** @unique pv: !i64-vec, -> !i64-vec */
function xaAirRaLpCount(blks: unknown, i: unknown, n: unknown, pv: bigint[]): bigint[] {
  if ((i >= n)) {
    return pv;
  } else {
    return xaAirRaLpCount(blks, al_wrap((i + 1n)), n, xaAirRaLpCountSuccs(al_vec_ref(al_vec_ref(blks, i), 5n), al_wrap((i + 1n)), n, pv));
  }
}

/** Replaces the counts of blocks `i..n-1` by their first entry index (`acc`: the running total), clearing the scratch. */
// local
/** @unique pv: !i64-vec, -> !i64-vec */
function xaAirRaLpStarts(pv: bigint[], i: unknown, n: unknown, acc: unknown): bigint[] {
  if ((i >= n)) {
    return pv;
  } else {
    const c = al_vec_ref(pv, i);
    return xaAirRaLpStarts(i64VecSet(i64VecSet(pv, i, acc), al_wrap((n + i)), 0n), al_wrap((i + 1n)), n, al_wrap((acc + c)));
  }
}

/** Appends block `b1 - 1` to the entries of each in-range successor `s` of `succs` (`pv[s]`: its next free entry). */
// local
/** @unique pv: !i64-vec, -> !i64-vec */
function xaAirRaLpFillSuccs(succs: unknown, b1: unknown, n: unknown, pv: bigint[]): bigint[] {
  if ((succs === null)) {
    return pv;
  } else {
    const s = head(succs);
    if (((s >= 0n) && (s < n) && (!(al_vec_ref(pv, al_wrap((n + s))) === b1)))) {
      const k = al_vec_ref(pv, s);
      return xaAirRaLpFillSuccs(tail(succs), b1, n, i64VecSet(
        i64VecSet(i64VecSet(pv, al_wrap((al_wrap((2n * n)) + k)), al_wrap((b1 - 1n))), s, al_wrap((k + 1n))),
        al_wrap((n + s)),
        b1
      ));
    } else {
      return xaAirRaLpFillSuccs(tail(succs), b1, n, pv);
    }
  }
}

/** Fills the predecessor entries from the successor lists of blocks `i..n-1`. */
// local
/** @unique pv: !i64-vec, -> !i64-vec */
function xaAirRaLpFill(blks: unknown, i: unknown, n: unknown, pv: bigint[]): bigint[] {
  if ((i >= n)) {
    return pv;
  } else {
    return xaAirRaLpFill(blks, al_wrap((i + 1n)), n, xaAirRaLpFillSuccs(al_vec_ref(al_vec_ref(blks, i), 5n), al_wrap((i + 1n)), n, pv));
  }
}

/**
 * Prepends `(s . b)` for each in-range successor `s` of `succs` (block `b`) not already listed earlier in `succs`
 * (`seen`: the successors emitted for `b` so far).
 */
export function xaAirRaLpEdgesSuccs(succs: unknown, b: unknown, n: unknown, seen: unknown, acc: unknown): unknown {
  if ((succs === null)) {
    return acc;
  } else {
    const s = head(succs);
    if (((s >= 0n) && (s < n) && (!(al_truthy(xaAirRaMemqInt(s, seen)))))) {
      return xaAirRaLpEdgesSuccs(tail(succs), b, n, cons(s, seen), cons(cons(s, b), acc));
    } else {
      return xaAirRaLpEdgesSuccs(tail(succs), b, n, seen, acc);
    }
  }
}

/** The `(succ . pred)` CFG edges of blocks `i..n-1` in ascending predecessor order (reversed in `acc` until done). */
export function xaAirRaLpEdges(blks: unknown, i: unknown, n: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return reverse(acc);
  } else {
    return xaAirRaLpEdges(blks, al_wrap((i + 1n)), n, xaAirRaLpEdgesSuccs(al_vec_ref(al_vec_ref(blks, i), 5n), i, n, null, acc));
  }
}

/** Predecessors of the edges `es` (sorted by successor), in order, consed onto `tail`. */
export function xaAirRaLpDat(es: unknown, acc: unknown, tail_2: unknown): unknown {
  if ((es === null)) {
    return xaRevPrepend(acc, tail_2);
  } else {
    return xaAirRaLpDat(tail(es), cons(tail(head(es)), acc), tail_2);
  }
}

/**
 * Entry end offsets of blocks `s..n-1` from the edges `es` sorted by successor (`k`: the running end, `acc`: the reversed
 * ends so far), consed onto `tail`.
 */
export function xaAirRaLpEnds(es: unknown, s: unknown, n: unknown, k: unknown, acc: unknown, tail_2: unknown): unknown {
  if ((s >= n)) {
    return xaRevPrepend(acc, tail_2);
  } else if ((pairp(es) && (head(head(es)) === s))) {
    return xaAirRaLpEnds(tail(es), s, n, al_wrap((k + 1n)), acc, tail_2);
  } else {
    return xaAirRaLpEnds(es, al_wrap((s + 1n)), n, k, cons(k, acc), tail_2);
  }
}

/** Predecessor table of the `n` blocks of `blks` (see the section comment). */
export function xaAirRaLivPredsPv(blks: unknown, n: unknown): unknown {
  const nsucc = xaAirRaLpNsucc(blks, 0n, n, 0n);
  if (((nsucc > 6n) && (al_wrap((al_wrap((2n * n)) + nsucc)) <= 4000n))) {
    return xaAirRaLpFill(blks, 0n, n, xaAirRaLpStarts(xaAirRaLpCount(blks, 0n, n, new Array(al_idx(al_wrap((al_wrap((2n * n)) + nsucc)))).fill(0n)), 0n, n, 0n));
  } else {
    const es = xaAirRaSortCar(xaAirRaLpEdges(blks, 0n, n, null));
    return [...xaAirRaLpEnds(es, 0n, n, 0n, null, xaAirRaPaRep(0n, n, xaAirRaLpDat(es, null, null)))];
  }
}

/** Index (relative to `2 * nblks`) of the first predecessor entry of block `b` in table `pv`. */
export function xaAirRaLpStart(pv: unknown, b: unknown): unknown {
  if ((b === 0n)) {
    return 0n;
  } else {
    return al_vec_ref(pv, al_wrap((b - 1n)));
  }
}

/** In-place fill of a fresh block-set word vector with the blocks of `bs` (the word form of xa-air-ra-bset-add). */
// local
/** @unique w: !i64-vec, -> !i64-vec */
function xaAirRaBsetFill(bs: unknown, w: bigint[]): bigint[] {
  if ((bs === null)) {
    return w;
  } else {
    const b = head(bs);
    const k = (b >> 5n);
    return xaAirRaBsetFill(tail(bs), i64VecSet(w, k, (al_vec_ref(w, k) | al_wrap((1n << ((b & 31n) & 63n))))));
  }
}

/**
 * Persistent block-indexed arrays of the general liveness solver: a vector of 32-slot chunk vectors, so an update
 * copies one chunk and the chunk vector instead of a map path. `n` nil entries, all chunks sharing one empty chunk.
 */
export function xaAirRaPaNew(n: unknown): unknown {
  return xaAirListToVec(xaAirRaPaRep(xaAirListToVec(xaAirRaLxNils(32n, null)), (al_wrap((n + 31n)) >> 5n), null));
}

/** `k` copies of `x` consed onto `acc`. */
export function xaAirRaPaRep(x: unknown, k: unknown, acc: unknown): unknown {
  if ((k <= 0n)) {
    return acc;
  } else {
    return xaAirRaPaRep(x, al_wrap((k - 1n)), cons(x, acc));
  }
}

/** Entry `i` of persistent array `pa`. */
export function xaAirRaPaRef(pa: unknown, i: unknown): unknown {
  return al_vec_ref(al_vec_ref(pa, (i >> 5n)), (i & 31n));
}

/** Persistent array `pa` with entry `i` set to `v`. */
export function xaAirRaPaSet(pa: unknown, i: unknown, v: unknown): unknown {
  const c = (i >> 5n);
  return vecSet(pa, c, vecSet(al_vec_ref(pa, c), (i & 31n), v));
}

/** Block-indexed vector of the entries `[i, n)` of persistent array `pa`. */
export function xaAirRaPaToVec(pa: unknown, i: unknown, n: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return xaAirListToVec(reverse(acc));
  } else {
    return xaAirRaPaToVec(pa, al_wrap((i + 1n)), n, cons(xaAirRaPaRef(pa, i), acc));
  }
}

/**
 * Precomputes per-block use, def, param and edge-copy tables before the general liveness worklist (`lim`: the vreg id
 * bound of the block-set use/def scan, 0 for maps).
 */
export function xaAirRaLivPrecomputeLoop(blks: unknown, i: unknown, nblks: unknown, lim: unknown, useAcc: unknown, defAcc: unknown, paramAcc: unknown, ecAcc: unknown): unknown {
  if ((i >= nblks)) {
    return [
      xaAirListToVec(reverse(useAcc)),
      xaAirListToVec(reverse(defAcc)),
      xaAirListToVec(reverse(paramAcc)),
      xaAirListToVec(reverse(ecAcc))
    ];
  } else {
    const blk = al_vec_ref(blks, i);
    const minsts = al_vec_ref(blk, 4n);
    const ud = xaAirRaLivBlkUd(minsts, lim);
    const pIset = xaAirRaIsetFromList(al_vec_ref(blk, 3n));
    const ecMap = xaAirRaLivEcMapLoop(al_vec_ref(blk, 6n), null);
    return xaAirRaLivPrecomputeLoop(blks, al_wrap((i + 1n)), nblks, lim, cons(head(ud), useAcc), cons(tail(ud), defAcc), cons(pIset, paramAcc), cons(ecMap, ecAcc));
  }
}

/**
 * Initial queued-block set of the liveness worklists holding the blocks of `bs`: a fixnum bitmask for at most 60
 * blocks, else a block-set word vector (xa-air-ra-bset-has).
 */
export function xaAirRaLivWlInit(bs: unknown, nblks: unknown): unknown {
  if ((nblks <= 60n)) {
    return xaAirRaBmFromListLoop(bs, 0n);
  } else {
    return xaAirRaBsetFill(bs, new Array(al_idx(al_wrap(((nblks >> 5n) + 1n)))).fill(0n));
  }
}

/**
 * Enqueues the predecessor entries `pv[base + k]` (`k` in [k, e)) not already in the queued-block set `in-wl`; returns
 * `(cons q in-wl)`.
 */
export function xaAirRaLivQPushPv(pv: unknown, base: unknown, k: unknown, e: unknown, q: unknown, inWl: unknown): unknown {
  if ((k >= e)) {
    return cons(q, inWl);
  } else {
    const b = al_vec_ref(pv, al_wrap((base + k)));
    if (al_truthy(xaAirRaBsetHas(inWl, b))) {
      return xaAirRaLivQPushPv(pv, base, al_wrap((k + 1n)), e, q, inWl);
    } else {
      return xaAirRaLivQPushPv(pv, base, al_wrap((k + 1n)), e, xaAirRaQPush(b, q), xaAirRaBsetAdd(inWl, b));
    }
  }
}

/**
 * Evaluates `live-out(B) = U_{S in succs(B)} ((live-in(S) \ params(S)) U ec-srcs(B->S))` on sorted integer sets
 * (`live-in`: a persistent array, xa-air-ra-pa-ref).
 */
export function xaAirRaLivComputeOut(succs: unknown, nblks: unknown, liveIn: unknown, paramVec: unknown, ecMap: unknown, acc: unknown): unknown {
  if ((succs === null)) {
    return acc;
  } else {
    const s = head(succs);
    if (((s >= 0n) && (s < nblks))) {
      const sIn = xaAirRaPaRef(liveIn, s);
      const ecSrcs = xaAirRaAlistGetInt(s, ecMap);
      const acc1 = ((sIn === null) ? acc : xaAirRaIsetUnionDiff(acc, sIn, al_vec_ref(paramVec, s)));
      return xaAirRaLivComputeOut(tail(succs), nblks, liveIn, paramVec, ecMap, ((ecSrcs === null) ? acc1 : xaAirRaIsetUnion(acc1, ecSrcs)));
    } else {
      return xaAirRaLivComputeOut(tail(succs), nblks, liveIn, paramVec, ecMap, acc);
    }
  }
}

/**
 * Backward chaotic worklist computing sorted-set `live-in`/`live-out` fixpoints (persistent arrays) with an iteration
 * cap against DoS; predecessors come from the table `pv`, queued blocks are the block set `in-wl`.
 */
export function xaAirRaLivWlLoop(q: unknown, inWl: unknown, blks: unknown, nblks: unknown, useVec: unknown, defVec: unknown, paramVec: unknown, ecVec: unknown, pv: unknown, liveIn: unknown, liveOut: unknown, iters: unknown, maxIters: unknown): unknown {
  if (al_truthy(xaAirRaQEmptyP(q))) {
    return [liveIn, liveOut, iters, null];
  } else if (((maxIters > 0n) && (iters >= maxIters))) {
    return [liveIn, liveOut, iters, true];
  } else {
    const pop = xaAirRaQPop(q);
    const bid = head(pop);
    const q1 = tail(pop);
    const inWl1 = xaAirRaBsetDel(inWl, bid);
    const blk = al_vec_ref(blks, bid);
    const newOut = xaAirRaLivComputeOut(al_vec_ref(blk, 5n), nblks, liveIn, paramVec, al_vec_ref(ecVec, bid), null);
    const oldIn = xaAirRaPaRef(liveIn, bid);
    const oldOut = xaAirRaPaRef(liveOut, bid);
    const outSame = xaAirRaIsetEqP(oldOut, newOut);
    const keepIn = (al_truthy(outSame) ? al_bool((!(oldIn === null))) : null);
    const newIn = (
      al_truthy(keepIn)
        ? oldIn
        : xaAirRaIsetUnionDiff(al_vec_ref(useVec, bid), newOut, al_vec_ref(defVec, bid))
    );
    const liveOut1 = (al_truthy(outSame) ? liveOut : xaAirRaPaSet(liveOut, bid, newOut));
    if ((al_truthy(keepIn) || al_truthy(xaAirRaIsetEqP(oldIn, newIn)))) {
      return xaAirRaLivWlLoop(q1, inWl1, blks, nblks, useVec, defVec, paramVec, ecVec, pv, liveIn, liveOut1, al_wrap((iters + 1n)), maxIters);
    } else {
      const pr = xaAirRaLivQPushPv(pv, al_wrap((2n * nblks)), xaAirRaLpStart(pv, bid), al_vec_ref(pv, bid), q1, inWl1);
      return xaAirRaLivWlLoop(head(pr), tail(pr), blks, nblks, useVec, defVec, paramVec, ecVec, pv, xaAirRaPaSet(liveIn, bid, newIn), liveOut1, al_wrap((iters + 1n)), maxIters);
    }
  }
}

/** Checks whether every vreg ID fits in `0..59`, enabling the fast 60-bit fixnum bitmask liveness path. */
export function xaAirRaLivVregsBmOkP(vregs: unknown, i: unknown, n: unknown): unknown {
  if ((i >= n)) {
    return true;
  } else {
    const vid = al_vec_ref(al_vec_ref(vregs, i), 0n);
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
    const v = al_vec_ref(head(opnds), 1n);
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
    const v = al_vec_ref(head(opnds), 1n);
    if (((!numberp(v)) || (v < 0n) || (v >= 60n))) {
      return -1n;
    } else {
      return xaAirRaLivBmScanDefs(tail(opnds), (defBm | al_wrap((1n << (v & 63n)))));
    }
  }
}

/** Scans one block's instructions into `(use-bm def-bm has-arena)` bitmasks, returning `nil` if any vreg ID >= 60. */
export function xaAirRaLivBmBlkUdInsts(minsts: unknown, i: unknown, n: unknown, useBm: unknown, defBm: unknown, hasA: unknown): unknown {
  if ((i >= n)) {
    return [useBm, defBm, hasA];
  } else {
    const mi = al_vec_ref(minsts, i);
    const ha = (al_truthy(hasA) ? hasA : al_bool((!((al_vec_ref(mi, 4n) & 16n) === 0n))));
    const ubm = xaAirRaLivBmScanUses(al_vec_ref(mi, 1n), defBm, useBm);
    if ((ubm < 0n)) {
      return null;
    } else {
      const dbm = xaAirRaLivBmScanDefs(al_vec_ref(mi, 2n), defBm);
      if ((dbm < 0n)) {
        return null;
      } else {
        return xaAirRaLivBmBlkUdInsts(minsts, al_wrap((i + 1n)), n, ubm, dbm, ha);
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

/**
 * Builds a per-successor association list of edge-copy source bitmasks (`(vec)` when the block has no edge copies),
 * returning `nil` if fallback to general sets is needed.
 */
export function xaAirRaLivBmEcMapLoop(ecs: unknown, ecMap: unknown): unknown {
  if ((ecs === null)) {
    if ((ecMap === null)) {
      return [];
    } else {
      return ecMap;
    }
  } else {
    const e = head(ecs);
    const sbid = nth(0n, e);
    const srcs = xaAirRaLivBmEcSrcs(nth(1n, e), 0n);
    if ((srcs < 0n)) {
      return null;
    } else {
      const prev = (vecp(ecMap) ? null : xaAirRaAlistGetInt(sbid, ecMap));
      const merged = ((prev === null) ? srcs : (prev | srcs));
      return xaAirRaLivBmEcMapLoop(tail(ecs), xaAirRaAlistPutInt(sbid, merged, (vecp(ecMap) ? null : ecMap), null));
    }
  }
}

/**
 * Precomputes bitmask use/def/param/edge-copy tables and arena presence for small-vreg functions; returns
 * `(use-vec def-vec param-vec ec-vec has-arena)` or nil when an id needs the general solver.
 */
export function xaAirRaLivBmPrecomputeLoop(blks: unknown, i: unknown, nblks: unknown, useAcc: unknown, defAcc: unknown, paramAcc: unknown, ecAcc: unknown, hasA: unknown): unknown {
  if ((i >= nblks)) {
    return [
      xaAirListToVec(reverse(useAcc)),
      xaAirListToVec(reverse(defAcc)),
      xaAirListToVec(reverse(paramAcc)),
      xaAirListToVec(reverse(ecAcc)),
      hasA
    ];
  } else {
    const blk = al_vec_ref(blks, i);
    const minsts = al_vec_ref(blk, 4n);
    const ud = xaAirRaLivBmBlkUdInsts(minsts, 0n, al_len(minsts), 0n, 0n, hasA);
    if ((ud === null)) {
      return null;
    } else {
      const pBm = xaAirRaBmFromListLoop(al_vec_ref(blk, 3n), 0n);
      if ((pBm < 0n)) {
        return null;
      } else {
        const ecMap = xaAirRaLivBmEcMapLoop(al_vec_ref(blk, 6n), null);
        if ((ecMap === null)) {
          return null;
        } else {
          return xaAirRaLivBmPrecomputeLoop(blks, al_wrap((i + 1n)), nblks, cons(nth(0n, ud), useAcc), cons(nth(1n, ud), defAcc), cons(pBm, paramAcc), cons(ecMap, ecAcc), nth(2n, ud));
        }
      }
    }
  }
}

/** Initial bitmask-solver state: `2W*n + n + W` zeros with the queued flags of `bs` set when `wl` is -1. */
// local
/** @unique -> !i64-vec */
function xaAirRaLivStNew(bs: unknown, wl: unknown, w: unknown, n: unknown): bigint[] {
  const st: bigint[] = new Array(al_idx(al_wrap((al_wrap((al_wrap((al_wrap((2n * w)) * n)) + n)) + w)))).fill(0n); // !unique
  if ((wl < 0n)) {
    return xaAirRaLivStFlags(bs, al_wrap((al_wrap((2n * w)) * n)), st);
  } else {
    return st;
  }
}

/** Sets the queued flags (base slot `base`) of the blocks of `bs`. */
// local
/** @unique st: !i64-vec, -> !i64-vec */
function xaAirRaLivStFlags(bs: unknown, base: unknown, st: bigint[]): bigint[] {
  if ((bs === null)) {
    return st;
  } else {
    return xaAirRaLivStFlags(tail(bs), base, i64VecSet(st, al_wrap((base + head(bs))), 1n));
  }
}

/** Initial queued set `wl` of a bitmask solver: the fixnum mask of `bs` for at most 60 blocks, else -1 (flags in `st`). */
export function xaAirRaLivStWl(bs: unknown, nblks: unknown): unknown {
  if ((nblks <= 60n)) {
    const b0 = xaAirRaBmFromListLoop(bs, 0n);
    if ((b0 < 0n)) {
      return -1n;
    } else {
      return b0;
    }
  } else {
    return -1n;
  }
}

/**
 * 60-bit live-out of a block: ORs `(live-in(S) & ~params(S)) | ec-srcs(B->S)` over its successors `succs` into the
 * scratch slot `st[3n]`.
 */
// local
/** @unique st: !i64-vec, -> !i64-vec */
function xaAirRaLivBmOut(succs: unknown, n: unknown, paramVec: unknown, ecMap: unknown, acc: unknown, st: bigint[]): bigint[] {
  if ((succs === null)) {
    return i64VecSet(st, al_wrap((3n * n)), acc);
  } else {
    const s = head(succs);
    if (((s >= 0n) && (s < n))) {
      const ec0 = (vecp(ecMap) ? null : xaAirRaAlistGetInt(s, ecMap));
      const edgeLive = (xaAirRaBmAndnot(al_vec_ref(st, s), al_vec_ref(paramVec, s)) | ((ec0 === null) ? 0n : ec0));
      return xaAirRaLivBmOut(tail(succs), n, paramVec, ecMap, (acc | edgeLive), st);
    } else {
      return xaAirRaLivBmOut(tail(succs), n, paramVec, ecMap, acc, st);
    }
  }
}

/** 60-bit worklist (see the section comment): one state read per successor and at most two writes per work item. */
// local
/** @unique st: !i64-vec */
function xaAirRaLivBmWlLoop(q: unknown, wl: unknown, k: unknown, e: unknown, blks: unknown, n: unknown, useVec: unknown, defVec: unknown, paramVec: unknown, ecVec: unknown, pv: unknown, st: bigint[], iters: unknown, maxIters: unknown): unknown {
  if ((k < e)) {
    const b = al_vec_ref(pv, al_wrap((al_wrap((2n * n)) + k)));
    if ((wl >= 0n)) {
      const bit = al_wrap((1n << (b & 63n)));
      if (((wl & bit) === 0n)) {
        return xaAirRaLivBmWlLoop(xaAirRaQPush(b, q), (wl | bit), al_wrap((k + 1n)), e, blks, n, useVec, defVec, paramVec, ecVec, pv, st, iters, maxIters);
      } else {
        return xaAirRaLivBmWlLoop(q, wl, al_wrap((k + 1n)), e, blks, n, useVec, defVec, paramVec, ecVec, pv, st, iters, maxIters);
      }
    } else if ((al_vec_ref(st, al_wrap((al_wrap((2n * n)) + b))) === 0n)) {
      return xaAirRaLivBmWlLoop(xaAirRaQPush(b, q), wl, al_wrap((k + 1n)), e, blks, n, useVec, defVec, paramVec, ecVec, pv, i64VecSet(st, al_wrap((al_wrap((2n * n)) + b)), 1n), iters, maxIters);
    } else {
      return xaAirRaLivBmWlLoop(q, wl, al_wrap((k + 1n)), e, blks, n, useVec, defVec, paramVec, ecVec, pv, st, iters, maxIters);
    }
  } else if (al_truthy(xaAirRaQEmptyP(q))) {
    return [st, iters, null];
  } else if (((maxIters > 0n) && (iters >= maxIters))) {
    return [st, iters, true];
  } else {
    const pop = xaAirRaQPop(q);
    const bid = head(pop);
    const q1 = tail(pop);
    const st1: bigint[] = ((wl < 0n) ? i64VecSet(st, al_wrap((al_wrap((2n * n)) + bid)), 0n) : st); // !unique
    const st2: bigint[] = xaAirRaLivBmOut(al_vec_ref(al_vec_ref(blks, bid), 5n), n, paramVec, al_vec_ref(ecVec, bid), 0n, st1); // !unique
    const newOut = al_vec_ref(st2, al_wrap((3n * n)));
    const newIn = (al_vec_ref(useVec, bid) | xaAirRaBmAndnot(newOut, al_vec_ref(defVec, bid)));
    const sameIn = al_bool((newIn === al_vec_ref(st2, bid)));
    const st3: bigint[] = (
      (al_truthy(sameIn) && (newOut === al_vec_ref(st2, al_wrap((n + bid)))))
        ? st2
        : i64VecSet(i64VecSet(st2, bid, newIn), al_wrap((n + bid)), newOut)
    ); // !unique
    const wl1 = ((wl < 0n) ? wl : xaAirRaBmAndnot(wl, al_wrap((1n << (bid & 63n)))));
    if (al_truthy(sameIn)) {
      return xaAirRaLivBmWlLoop(q1, wl1, 0n, 0n, blks, n, useVec, defVec, paramVec, ecVec, pv, st3, al_wrap((iters + 1n)), maxIters);
    } else {
      return xaAirRaLivBmWlLoop(q1, wl1, xaAirRaLpStart(pv, bid), al_vec_ref(pv, bid), blks, n, useVec, defVec, paramVec, ecVec, pv, st3, al_wrap((iters + 1n)), maxIters);
    }
  }
}

/** Decodes the live-in and live-out masks of blocks [i, n) of a 60-bit solver state `st` in one pass. */
export function xaAirRaLivBmDecode(i: unknown, n: unknown, st: unknown, ins: unknown, outs: unknown): unknown {
  if ((i >= n)) {
    return cons(xaAirListToVec(reverse(ins)), xaAirListToVec(reverse(outs)));
  } else {
    return xaAirRaLivBmDecode(al_wrap((i + 1n)), n, st, cons(xaAirRaBmToList(al_vec_ref(st, i)), ins), cons(xaAirRaBmToList(al_vec_ref(st, al_wrap((n + i)))), outs));
  }
}

/** General unbounded-vreg backward liveness solver using sorted integer sets and a bounded FIFO worklist. */
export function xaAirRaLivenessGeneral(mfn: unknown, order: unknown, maxIters: unknown): unknown {
  const blks = al_vec_ref(mfn, 3n);
  const nblks = al_len(blks);
  const vregs = al_vec_ref(mfn, 2n);
  const nv = al_len(vregs);
  const lim = (((nv <= 1024n) && al_truthy(xaAirRaLivVregsLimOkP(vregs, 0n, nv, nv))) ? nv : 0n);
  const pre = xaAirRaLivPrecomputeLoop(blks, 0n, nblks, lim, null, null, null, null);
  const initFront = reverse(order);
  const effMax = ((numberp(maxIters) && (maxIters > 0n)) ? maxIters : al_wrap((nblks * 32n)));
  const res = xaAirRaLivWlLoop(cons(initFront, null), xaAirRaLivWlInit(initFront, nblks), blks, nblks, nth(0n, pre), nth(1n, pre), nth(2n, pre), nth(3n, pre), xaAirRaLivPredsPv(blks, nblks), xaAirRaPaNew(nblks), xaAirRaPaNew(nblks), 0n, effMax);
  return [
    xaAirRaPaToVec(nth(0n, res), 0n, nblks, null),
    xaAirRaPaToVec(nth(1n, res), 0n, nblks, null),
    nth(2n, res),
    nth(3n, res),
    true
  ];
}

/** Checks whether all vregs carry valid IDs in `0..lim-1` so a fixed-width bitmask liveness solver applies. */
export function xaAirRaLivVregsLimOkP(vregs: unknown, i: unknown, n: unknown, lim: unknown): unknown {
  if ((i >= n)) {
    return true;
  } else {
    const vid = al_vec_ref(al_vec_ref(vregs, i), 0n);
    if ((numberp(vid) && (vid >= 0n) && (vid < lim))) {
      return xaAirRaLivVregsLimOkP(vregs, al_wrap((i + 1n)), n, lim);
    } else {
      return null;
    }
  }
}

/**
 * 2-word (120-bit) bitmask liveness helpers for functions with 61..120 vregs.
 * Scans instruction use operands into a 2-word `(lo . hi)` use bitmask, skipping vregs already defined in the block.
 */
export function xaAirRaLivBm2ScanUses(opnds: unknown, d0: unknown, d1: unknown, u0: unknown, u1: unknown): unknown {
  if ((opnds === null)) {
    return cons(u0, u1);
  } else {
    const v = al_vec_ref(head(opnds), 1n);
    if (((!numberp(v)) || (v < 0n) || (v >= 120n))) {
      return null;
    } else if ((v < 60n)) {
      const bit = al_wrap((1n << (v & 63n)));
      return xaAirRaLivBm2ScanUses(tail(opnds), d0, d1, (((d0 & bit) === 0n) ? (u0 | bit) : u0), u1);
    } else {
      const bit = al_wrap((1n << (al_wrap((v - 60n)) & 63n)));
      return xaAirRaLivBm2ScanUses(tail(opnds), d0, d1, u0, (((d1 & bit) === 0n) ? (u1 | bit) : u1));
    }
  }
}

/** Scans instruction def operands into a 2-word `(lo . hi)` def bitmask. */
export function xaAirRaLivBm2ScanDefs(opnds: unknown, d0: unknown, d1: unknown): unknown {
  if ((opnds === null)) {
    return cons(d0, d1);
  } else {
    const v = al_vec_ref(head(opnds), 1n);
    if (((!numberp(v)) || (v < 0n) || (v >= 120n))) {
      return null;
    } else if ((v < 60n)) {
      return xaAirRaLivBm2ScanDefs(tail(opnds), (d0 | al_wrap((1n << (v & 63n)))), d1);
    } else {
      return xaAirRaLivBm2ScanDefs(tail(opnds), d0, (d1 | al_wrap((1n << (al_wrap((v - 60n)) & 63n)))));
    }
  }
}

/** Computes 2-word `(use-pair def-pair has-arena)` for one block's instructions. */
export function xaAirRaLivBm2BlkUd(minsts: unknown, i: unknown, n: unknown, u0: unknown, u1: unknown, d0: unknown, d1: unknown, hasA: unknown): unknown {
  if ((i >= n)) {
    return [cons(u0, u1), cons(d0, d1), hasA];
  } else {
    const mi = al_vec_ref(minsts, i);
    const ha = (al_truthy(hasA) ? hasA : al_bool((!((al_vec_ref(mi, 4n) & 16n) === 0n))));
    const ur = xaAirRaLivBm2ScanUses(al_vec_ref(mi, 1n), d0, d1, u0, u1);
    if ((ur === null)) {
      return null;
    } else {
      const dr = xaAirRaLivBm2ScanDefs(al_vec_ref(mi, 2n), d0, d1);
      if ((dr === null)) {
        return null;
      } else {
        return xaAirRaLivBm2BlkUd(minsts, al_wrap((i + 1n)), n, head(ur), tail(ur), head(dr), tail(dr), ha);
      }
    }
  }
}

/** Encodes a list of vreg IDs in `0..119` into a 2-word `(lo . hi)` bitmask, or nil on out-of-range. */
export function xaAirRaBm2FromList(xs: unknown, w0: unknown, w1: unknown): unknown {
  if ((xs === null)) {
    return cons(w0, w1);
  } else {
    const v = head(xs);
    if (((!numberp(v)) || (v < 0n) || (v >= 120n))) {
      return null;
    } else if ((v < 60n)) {
      return xaAirRaBm2FromList(tail(xs), (w0 | al_wrap((1n << (v & 63n)))), w1);
    } else {
      return xaAirRaBm2FromList(tail(xs), w0, (w1 | al_wrap((1n << (al_wrap((v - 60n)) & 63n)))));
    }
  }
}

/** Encodes edge-copy source vreg IDs in `0..119` into a 2-word `(lo . hi)` bitmask, or nil on out-of-range. */
export function xaAirRaLivBm2EcSrcs(pairs: unknown, w0: unknown, w1: unknown): unknown {
  if ((pairs === null)) {
    return cons(w0, w1);
  } else {
    const v = tail(head(pairs));
    if (((!numberp(v)) || (v < 0n) || (v >= 120n))) {
      return null;
    } else if ((v < 60n)) {
      return xaAirRaLivBm2EcSrcs(tail(pairs), (w0 | al_wrap((1n << (v & 63n)))), w1);
    } else {
      return xaAirRaLivBm2EcSrcs(tail(pairs), w0, (w1 | al_wrap((1n << (al_wrap((v - 60n)) & 63n)))));
    }
  }
}

/** Builds a per-successor assoc list of 2-word edge-copy source bitmasks, or nil if out-of-range. */
export function xaAirRaLivBm2EcMap(ecs: unknown, ecMap: unknown): unknown {
  if ((ecs === null)) {
    if ((ecMap === null)) {
      return [];
    } else {
      return ecMap;
    }
  } else {
    const e = head(ecs);
    const sbid = nth(0n, e);
    const srcs = xaAirRaLivBm2EcSrcs(nth(1n, e), 0n, 0n);
    if ((srcs === null)) {
      return null;
    } else {
      const prev = (vecp(ecMap) ? null : xaAirRaAlistGetInt(sbid, ecMap));
      const merged = ((prev === null) ? srcs : cons((head(prev) | head(srcs)), (tail(prev) | tail(srcs))));
      return xaAirRaLivBm2EcMap(tail(ecs), xaAirRaAlistPutInt(sbid, merged, (vecp(ecMap) ? null : ecMap), null));
    }
  }
}

/**
 * Precomputes 2-word bitmask tables and arena presence across all blocks; returns
 * `(use-vec def-vec param-vec ec-vec has-arena)` or nil.
 */
export function xaAirRaLivBm2Precompute(blks: unknown, i: unknown, nblks: unknown, useAcc: unknown, defAcc: unknown, paramAcc: unknown, ecAcc: unknown, hasA: unknown): unknown {
  if ((i >= nblks)) {
    return [
      xaAirListToVec(reverse(useAcc)),
      xaAirListToVec(reverse(defAcc)),
      xaAirListToVec(reverse(paramAcc)),
      xaAirListToVec(reverse(ecAcc)),
      hasA
    ];
  } else {
    const blk = al_vec_ref(blks, i);
    const minsts = al_vec_ref(blk, 4n);
    const ud = xaAirRaLivBm2BlkUd(minsts, 0n, al_len(minsts), 0n, 0n, 0n, 0n, hasA);
    if ((ud === null)) {
      return null;
    } else {
      const pBm = xaAirRaBm2FromList(al_vec_ref(blk, 3n), 0n, 0n);
      if ((pBm === null)) {
        return null;
      } else {
        const ecMap = xaAirRaLivBm2EcMap(al_vec_ref(blk, 6n), null);
        if ((ecMap === null)) {
          return null;
        } else {
          return xaAirRaLivBm2Precompute(blks, al_wrap((i + 1n)), nblks, cons(nth(0n, ud), useAcc), cons(nth(1n, ud), defAcc), cons(pBm, paramAcc), cons(ecMap, ecAcc), nth(2n, ud));
        }
      }
    }
  }
}

/**
 * 120-bit live-out of a block over its successors `succs` (live-in words `st[2s]`, `st[2s+1]`) into the scratch
 * slots `st[5n]`, `st[5n+1]`.
 */
// local
/** @unique st: !i64-vec, -> !i64-vec */
function xaAirRaLivBm2Out(succs: unknown, n: unknown, paramVec: unknown, ecMap: unknown, a0: unknown, a1: unknown, st: bigint[]): bigint[] {
  if ((succs === null)) {
    return i64VecSet(i64VecSet(st, al_wrap((5n * n)), a0), al_wrap((al_wrap((5n * n)) + 1n)), a1);
  } else {
    const s = head(succs);
    if (((s >= 0n) && (s < n))) {
      const sp = al_vec_ref(paramVec, s);
      const ec = (vecp(ecMap) ? null : xaAirRaAlistGetInt(s, ecMap));
      const e0 = (xaAirRaBmAndnot(al_vec_ref(st, al_wrap((2n * s))), head(sp)) | ((ec === null) ? 0n : head(ec)));
      const e1 = (xaAirRaBmAndnot(al_vec_ref(st, al_wrap((al_wrap((2n * s)) + 1n))), tail(sp)) | ((ec === null) ? 0n : tail(ec)));
      return xaAirRaLivBm2Out(tail(succs), n, paramVec, ecMap, (a0 | e0), (a1 | e1), st);
    } else {
      return xaAirRaLivBm2Out(tail(succs), n, paramVec, ecMap, a0, a1, st);
    }
  }
}

/** 120-bit worklist (see the bitmask solver section comment, W = 2). */
// local
/** @unique st: !i64-vec */
function xaAirRaLivBm2WlLoop(q: unknown, wl: unknown, k: unknown, e: unknown, blks: unknown, n: unknown, useVec: unknown, defVec: unknown, paramVec: unknown, ecVec: unknown, pv: unknown, st: bigint[], iters: unknown, maxIters: unknown): unknown {
  if ((k < e)) {
    const b = al_vec_ref(pv, al_wrap((al_wrap((2n * n)) + k)));
    if ((wl >= 0n)) {
      const bit = al_wrap((1n << (b & 63n)));
      if (((wl & bit) === 0n)) {
        return xaAirRaLivBm2WlLoop(xaAirRaQPush(b, q), (wl | bit), al_wrap((k + 1n)), e, blks, n, useVec, defVec, paramVec, ecVec, pv, st, iters, maxIters);
      } else {
        return xaAirRaLivBm2WlLoop(q, wl, al_wrap((k + 1n)), e, blks, n, useVec, defVec, paramVec, ecVec, pv, st, iters, maxIters);
      }
    } else if ((al_vec_ref(st, al_wrap((al_wrap((4n * n)) + b))) === 0n)) {
      return xaAirRaLivBm2WlLoop(xaAirRaQPush(b, q), wl, al_wrap((k + 1n)), e, blks, n, useVec, defVec, paramVec, ecVec, pv, i64VecSet(st, al_wrap((al_wrap((4n * n)) + b)), 1n), iters, maxIters);
    } else {
      return xaAirRaLivBm2WlLoop(q, wl, al_wrap((k + 1n)), e, blks, n, useVec, defVec, paramVec, ecVec, pv, st, iters, maxIters);
    }
  } else if (al_truthy(xaAirRaQEmptyP(q))) {
    return [st, iters, null];
  } else if (((maxIters > 0n) && (iters >= maxIters))) {
    return [st, iters, true];
  } else {
    const pop = xaAirRaQPop(q);
    const bid = head(pop);
    const q1 = tail(pop);
    const st1: bigint[] = ((wl < 0n) ? i64VecSet(st, al_wrap((al_wrap((4n * n)) + bid)), 0n) : st); // !unique
    const st2: bigint[] = xaAirRaLivBm2Out(al_vec_ref(al_vec_ref(blks, bid), 5n), n, paramVec, al_vec_ref(ecVec, bid), 0n, 0n, st1); // !unique
    const no0 = al_vec_ref(st2, al_wrap((5n * n)));
    const no1 = al_vec_ref(st2, al_wrap((al_wrap((5n * n)) + 1n)));
    const uv = al_vec_ref(useVec, bid);
    const dv = al_vec_ref(defVec, bid);
    const ni0 = (head(uv) | xaAirRaBmAndnot(no0, head(dv)));
    const ni1 = (tail(uv) | xaAirRaBmAndnot(no1, tail(dv)));
    const ib = al_wrap((2n * bid));
    const ob = al_wrap((al_wrap((2n * n)) + ib));
    const inSame = (
      al_bool((ni0 === al_vec_ref(st2, ib))) &&
      al_bool((ni1 === al_vec_ref(st2, al_wrap((ib + 1n)))))
    );
    const outSame = (
      al_bool((no0 === al_vec_ref(st2, ob))) &&
      al_bool((no1 === al_vec_ref(st2, al_wrap((ob + 1n)))))
    );
    const st3: bigint[] = (al_truthy(outSame) ? st2 : i64VecSet(i64VecSet(st2, ob, no0), al_wrap((ob + 1n)), no1)); // !unique
    const st4: bigint[] = (al_truthy(inSame) ? st3 : i64VecSet(i64VecSet(st3, ib, ni0), al_wrap((ib + 1n)), ni1)); // !unique
    const wl1 = ((wl < 0n) ? wl : xaAirRaBmAndnot(wl, al_wrap((1n << (bid & 63n)))));
    if (al_truthy(inSame)) {
      return xaAirRaLivBm2WlLoop(q1, wl1, 0n, 0n, blks, n, useVec, defVec, paramVec, ecVec, pv, st4, al_wrap((iters + 1n)), maxIters);
    } else {
      return xaAirRaLivBm2WlLoop(q1, wl1, xaAirRaLpStart(pv, bid), al_vec_ref(pv, bid), blks, n, useVec, defVec, paramVec, ecVec, pv, st4, al_wrap((iters + 1n)), maxIters);
    }
  }
}

/**
 * Decodes the 2-word sets of blocks [i, n) at word base `base` of a 120-bit solver state `st` into canonical
 * ascending integer-set lists (a block vector).
 */
export function xaAirRaLivBm2Decode(st: unknown, base: unknown, i: unknown, n: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return xaAirListToVec(reverse(acc));
  } else {
    const k = al_wrap((base + al_wrap((2n * i))));
    return xaAirRaLivBm2Decode(st, base, al_wrap((i + 1n)), n, cons(
      reverse(xaAirRaBmToListRev(al_vec_ref(st, al_wrap((k + 1n))), 60n, xaAirRaBmToListRev(al_vec_ref(st, k), 0n, null))),
      acc
    ));
  }
}

/**
 * 4-word (240-bit) bitmask liveness helpers for functions with 121..240 vregs (zero inner loops).
 * Scans use operands into a 4-word `(vec u0 u1 u2 u3)` bitmask, skipping vregs already defined in the block.
 */
export function xaAirRaLivBm4ScanUses(opnds: unknown, d0: unknown, d1: unknown, d2: unknown, d3: unknown, u0: unknown, u1: unknown, u2: unknown, u3: unknown): unknown {
  if ((opnds === null)) {
    return [u0, u1, u2, u3];
  } else {
    const v = al_vec_ref(head(opnds), 1n);
    if (((!numberp(v)) || (v < 0n) || (v >= 240n))) {
      return null;
    } else if ((v < 120n)) {
      if ((v < 60n)) {
        const bit = al_wrap((1n << (v & 63n)));
        return xaAirRaLivBm4ScanUses(tail(opnds), d0, d1, d2, d3, (((d0 & bit) === 0n) ? (u0 | bit) : u0), u1, u2, u3);
      } else {
        const bit = al_wrap((1n << (al_wrap((v - 60n)) & 63n)));
        return xaAirRaLivBm4ScanUses(tail(opnds), d0, d1, d2, d3, u0, (((d1 & bit) === 0n) ? (u1 | bit) : u1), u2, u3);
      }
    } else if ((v < 180n)) {
      const bit = al_wrap((1n << (al_wrap((v - 120n)) & 63n)));
      return xaAirRaLivBm4ScanUses(tail(opnds), d0, d1, d2, d3, u0, u1, (((d2 & bit) === 0n) ? (u2 | bit) : u2), u3);
    } else {
      const bit = al_wrap((1n << (al_wrap((v - 180n)) & 63n)));
      return xaAirRaLivBm4ScanUses(tail(opnds), d0, d1, d2, d3, u0, u1, u2, (((d3 & bit) === 0n) ? (u3 | bit) : u3));
    }
  }
}

/** Scans def operands into a 4-word `(vec d0 d1 d2 d3)` bitmask. */
export function xaAirRaLivBm4ScanDefs(opnds: unknown, d0: unknown, d1: unknown, d2: unknown, d3: unknown): unknown {
  if ((opnds === null)) {
    return [d0, d1, d2, d3];
  } else {
    const v = al_vec_ref(head(opnds), 1n);
    if (((!numberp(v)) || (v < 0n) || (v >= 240n))) {
      return null;
    } else if ((v < 120n)) {
      if ((v < 60n)) {
        return xaAirRaLivBm4ScanDefs(tail(opnds), (d0 | al_wrap((1n << (v & 63n)))), d1, d2, d3);
      } else {
        return xaAirRaLivBm4ScanDefs(tail(opnds), d0, (d1 | al_wrap((1n << (al_wrap((v - 60n)) & 63n)))), d2, d3);
      }
    } else if ((v < 180n)) {
      return xaAirRaLivBm4ScanDefs(tail(opnds), d0, d1, (d2 | al_wrap((1n << (al_wrap((v - 120n)) & 63n)))), d3);
    } else {
      return xaAirRaLivBm4ScanDefs(tail(opnds), d0, d1, d2, (d3 | al_wrap((1n << (al_wrap((v - 180n)) & 63n)))));
    }
  }
}

/** Computes 4-word `(use-vec def-vec has-arena)` for one block's instructions. */
export function xaAirRaLivBm4BlkUd(minsts: unknown, i: unknown, n: unknown, u0: unknown, u1: unknown, u2: unknown, u3: unknown, d0: unknown, d1: unknown, d2: unknown, d3: unknown, hasA: unknown): unknown {
  if ((i >= n)) {
    return [[u0, u1, u2, u3], [d0, d1, d2, d3], hasA];
  } else {
    const mi = al_vec_ref(minsts, i);
    const ha = (al_truthy(hasA) ? hasA : al_bool((!((al_vec_ref(mi, 4n) & 16n) === 0n))));
    const ur = xaAirRaLivBm4ScanUses(al_vec_ref(mi, 1n), d0, d1, d2, d3, u0, u1, u2, u3);
    if ((ur === null)) {
      return null;
    } else {
      const dr = xaAirRaLivBm4ScanDefs(al_vec_ref(mi, 2n), d0, d1, d2, d3);
      if ((dr === null)) {
        return null;
      } else {
        return xaAirRaLivBm4BlkUd(minsts, al_wrap((i + 1n)), n, al_vec_ref(ur, 0n), al_vec_ref(ur, 1n), al_vec_ref(ur, 2n), al_vec_ref(ur, 3n), al_vec_ref(dr, 0n), al_vec_ref(dr, 1n), al_vec_ref(dr, 2n), al_vec_ref(dr, 3n), ha);
      }
    }
  }
}

/** Encodes integer IDs in `0..239` into a 4-word vector bitmask, or nil on out-of-range. */
export function xaAirRaBm4FromList(xs: unknown, w0: unknown, w1: unknown, w2: unknown, w3: unknown): unknown {
  if ((xs === null)) {
    return [w0, w1, w2, w3];
  } else {
    const v = head(xs);
    if (((!numberp(v)) || (v < 0n) || (v >= 240n))) {
      return null;
    } else if ((v < 120n)) {
      if ((v < 60n)) {
        return xaAirRaBm4FromList(tail(xs), (w0 | al_wrap((1n << (v & 63n)))), w1, w2, w3);
      } else {
        return xaAirRaBm4FromList(tail(xs), w0, (w1 | al_wrap((1n << (al_wrap((v - 60n)) & 63n)))), w2, w3);
      }
    } else if ((v < 180n)) {
      return xaAirRaBm4FromList(tail(xs), w0, w1, (w2 | al_wrap((1n << (al_wrap((v - 120n)) & 63n)))), w3);
    } else {
      return xaAirRaBm4FromList(tail(xs), w0, w1, w2, (w3 | al_wrap((1n << (al_wrap((v - 180n)) & 63n)))));
    }
  }
}

/** Encodes edge-copy source vreg IDs in `0..239` into a 4-word vector bitmask, or nil on out-of-range. */
export function xaAirRaLivBm4EcSrcs(pairs: unknown, w0: unknown, w1: unknown, w2: unknown, w3: unknown): unknown {
  if ((pairs === null)) {
    return [w0, w1, w2, w3];
  } else {
    const v = tail(head(pairs));
    if (((!numberp(v)) || (v < 0n) || (v >= 240n))) {
      return null;
    } else if ((v < 120n)) {
      if ((v < 60n)) {
        return xaAirRaLivBm4EcSrcs(tail(pairs), (w0 | al_wrap((1n << (v & 63n)))), w1, w2, w3);
      } else {
        return xaAirRaLivBm4EcSrcs(tail(pairs), w0, (w1 | al_wrap((1n << (al_wrap((v - 60n)) & 63n)))), w2, w3);
      }
    } else if ((v < 180n)) {
      return xaAirRaLivBm4EcSrcs(tail(pairs), w0, w1, (w2 | al_wrap((1n << (al_wrap((v - 120n)) & 63n)))), w3);
    } else {
      return xaAirRaLivBm4EcSrcs(tail(pairs), w0, w1, w2, (w3 | al_wrap((1n << (al_wrap((v - 180n)) & 63n)))));
    }
  }
}

/** Builds a per-successor assoc list of 4-word edge-copy source bitmasks, or nil if out-of-range. */
export function xaAirRaLivBm4EcMap(ecs: unknown, ecMap: unknown): unknown {
  if ((ecs === null)) {
    if ((ecMap === null)) {
      return [];
    } else {
      return ecMap;
    }
  } else {
    const e = head(ecs);
    const sbid = nth(0n, e);
    const srcs = xaAirRaLivBm4EcSrcs(nth(1n, e), 0n, 0n, 0n, 0n);
    if ((srcs === null)) {
      return null;
    } else {
      const prev = (vecp(ecMap) ? null : xaAirRaAlistGetInt(sbid, ecMap));
      const merged = (
        (prev === null)
          ? srcs
          : [
            (al_vec_ref(prev, 0n) | al_vec_ref(srcs, 0n)),
            (al_vec_ref(prev, 1n) | al_vec_ref(srcs, 1n)),
            (al_vec_ref(prev, 2n) | al_vec_ref(srcs, 2n)),
            (al_vec_ref(prev, 3n) | al_vec_ref(srcs, 3n))
          ]
      );
      return xaAirRaLivBm4EcMap(tail(ecs), xaAirRaAlistPutInt(sbid, merged, (vecp(ecMap) ? null : ecMap), null));
    }
  }
}

/**
 * Precomputes 4-word bitmask tables and arena presence across all blocks; returns
 * `(use-vec def-vec param-vec ec-vec has-arena)` or nil.
 */
export function xaAirRaLivBm4Precompute(blks: unknown, i: unknown, nblks: unknown, useAcc: unknown, defAcc: unknown, paramAcc: unknown, ecAcc: unknown, hasA: unknown): unknown {
  if ((i >= nblks)) {
    return [
      xaAirListToVec(reverse(useAcc)),
      xaAirListToVec(reverse(defAcc)),
      xaAirListToVec(reverse(paramAcc)),
      xaAirListToVec(reverse(ecAcc)),
      hasA
    ];
  } else {
    const blk = al_vec_ref(blks, i);
    const minsts = al_vec_ref(blk, 4n);
    const ud = xaAirRaLivBm4BlkUd(minsts, 0n, al_len(minsts), 0n, 0n, 0n, 0n, 0n, 0n, 0n, 0n, hasA);
    if ((ud === null)) {
      return null;
    } else {
      const pBm = xaAirRaBm4FromList(al_vec_ref(blk, 3n), 0n, 0n, 0n, 0n);
      if ((pBm === null)) {
        return null;
      } else {
        const ecMap = xaAirRaLivBm4EcMap(al_vec_ref(blk, 6n), null);
        if ((ecMap === null)) {
          return null;
        } else {
          return xaAirRaLivBm4Precompute(blks, al_wrap((i + 1n)), nblks, cons(nth(0n, ud), useAcc), cons(nth(1n, ud), defAcc), cons(pBm, paramAcc), cons(ecMap, ecAcc), nth(2n, ud));
        }
      }
    }
  }
}

/**
 * 240-bit live-out of a block over its successors `succs` (live-in words `st[4s..4s+3]`) into the scratch slots
 * `st[9n..9n+3]`.
 */
// local
/** @unique st: !i64-vec, -> !i64-vec */
function xaAirRaLivBm4Out(succs: unknown, n: unknown, paramVec: unknown, ecMap: unknown, a0: unknown, a1: unknown, a2: unknown, a3: unknown, st: bigint[]): bigint[] {
  if ((succs === null)) {
    const x = al_wrap((9n * n));
    return i64VecSet(
      i64VecSet(i64VecSet(i64VecSet(st, x, a0), al_wrap((x + 1n)), a1), al_wrap((x + 2n)), a2),
      al_wrap((x + 3n)),
      a3
    );
  } else {
    const s = head(succs);
    if (((s >= 0n) && (s < n))) {
      const sp = al_vec_ref(paramVec, s);
      const ec = (vecp(ecMap) ? null : xaAirRaAlistGetInt(s, ecMap));
      const b = al_wrap((4n * s));
      const e0 = (xaAirRaBmAndnot(al_vec_ref(st, b), al_vec_ref(sp, 0n)) | ((ec === null) ? 0n : al_vec_ref(ec, 0n)));
      const e1 = (xaAirRaBmAndnot(al_vec_ref(st, al_wrap((b + 1n))), al_vec_ref(sp, 1n)) | ((ec === null) ? 0n : al_vec_ref(ec, 1n)));
      const e2 = (xaAirRaBmAndnot(al_vec_ref(st, al_wrap((b + 2n))), al_vec_ref(sp, 2n)) | ((ec === null) ? 0n : al_vec_ref(ec, 2n)));
      const e3 = (xaAirRaBmAndnot(al_vec_ref(st, al_wrap((b + 3n))), al_vec_ref(sp, 3n)) | ((ec === null) ? 0n : al_vec_ref(ec, 3n)));
      return xaAirRaLivBm4Out(tail(succs), n, paramVec, ecMap, (a0 | e0), (a1 | e1), (a2 | e2), (a3 | e3), st);
    } else {
      return xaAirRaLivBm4Out(tail(succs), n, paramVec, ecMap, a0, a1, a2, a3, st);
    }
  }
}

/** 240-bit worklist (see the bitmask solver section comment, W = 4). */
// local
/** @unique st: !i64-vec */
function xaAirRaLivBm4WlLoop(q: unknown, wl: unknown, k: unknown, e: unknown, blks: unknown, n: unknown, useVec: unknown, defVec: unknown, paramVec: unknown, ecVec: unknown, pv: unknown, st: bigint[], iters: unknown, maxIters: unknown): unknown {
  if ((k < e)) {
    const b = al_vec_ref(pv, al_wrap((al_wrap((2n * n)) + k)));
    if ((wl >= 0n)) {
      const bit = al_wrap((1n << (b & 63n)));
      if (((wl & bit) === 0n)) {
        return xaAirRaLivBm4WlLoop(xaAirRaQPush(b, q), (wl | bit), al_wrap((k + 1n)), e, blks, n, useVec, defVec, paramVec, ecVec, pv, st, iters, maxIters);
      } else {
        return xaAirRaLivBm4WlLoop(q, wl, al_wrap((k + 1n)), e, blks, n, useVec, defVec, paramVec, ecVec, pv, st, iters, maxIters);
      }
    } else if ((al_vec_ref(st, al_wrap((al_wrap((8n * n)) + b))) === 0n)) {
      return xaAirRaLivBm4WlLoop(xaAirRaQPush(b, q), wl, al_wrap((k + 1n)), e, blks, n, useVec, defVec, paramVec, ecVec, pv, i64VecSet(st, al_wrap((al_wrap((8n * n)) + b)), 1n), iters, maxIters);
    } else {
      return xaAirRaLivBm4WlLoop(q, wl, al_wrap((k + 1n)), e, blks, n, useVec, defVec, paramVec, ecVec, pv, st, iters, maxIters);
    }
  } else if (al_truthy(xaAirRaQEmptyP(q))) {
    return [st, iters, null];
  } else if (((maxIters > 0n) && (iters >= maxIters))) {
    return [st, iters, true];
  } else {
    const pop = xaAirRaQPop(q);
    const bid = head(pop);
    const q1 = tail(pop);
    const st1: bigint[] = ((wl < 0n) ? i64VecSet(st, al_wrap((al_wrap((8n * n)) + bid)), 0n) : st); // !unique
    const st2: bigint[] = xaAirRaLivBm4Out(al_vec_ref(al_vec_ref(blks, bid), 5n), n, paramVec, al_vec_ref(ecVec, bid), 0n, 0n, 0n, 0n, st1); // !unique
    const x = al_wrap((9n * n));
    const no0 = al_vec_ref(st2, x);
    const no1 = al_vec_ref(st2, al_wrap((x + 1n)));
    const no2 = al_vec_ref(st2, al_wrap((x + 2n)));
    const no3 = al_vec_ref(st2, al_wrap((x + 3n)));
    const uv = al_vec_ref(useVec, bid);
    const dv = al_vec_ref(defVec, bid);
    const ni0 = (al_vec_ref(uv, 0n) | xaAirRaBmAndnot(no0, al_vec_ref(dv, 0n)));
    const ni1 = (al_vec_ref(uv, 1n) | xaAirRaBmAndnot(no1, al_vec_ref(dv, 1n)));
    const ni2 = (al_vec_ref(uv, 2n) | xaAirRaBmAndnot(no2, al_vec_ref(dv, 2n)));
    const ni3 = (al_vec_ref(uv, 3n) | xaAirRaBmAndnot(no3, al_vec_ref(dv, 3n)));
    const ib = al_wrap((4n * bid));
    const ob = al_wrap((al_wrap((4n * n)) + ib));
    const inSame = (
      al_bool((ni0 === al_vec_ref(st2, ib))) &&
      (
        al_bool((ni1 === al_vec_ref(st2, al_wrap((ib + 1n))))) &&
        (
          al_bool((ni2 === al_vec_ref(st2, al_wrap((ib + 2n))))) &&
          al_bool((ni3 === al_vec_ref(st2, al_wrap((ib + 3n)))))
        )
      )
    );
    const outSame = (
      al_bool((no0 === al_vec_ref(st2, ob))) &&
      (
        al_bool((no1 === al_vec_ref(st2, al_wrap((ob + 1n))))) &&
        (
          al_bool((no2 === al_vec_ref(st2, al_wrap((ob + 2n))))) &&
          al_bool((no3 === al_vec_ref(st2, al_wrap((ob + 3n)))))
        )
      )
    );
    const st3: bigint[] = (
      al_truthy(outSame)
        ? st2
        : i64VecSet(
          i64VecSet(i64VecSet(i64VecSet(st2, ob, no0), al_wrap((ob + 1n)), no1), al_wrap((ob + 2n)), no2),
          al_wrap((ob + 3n)),
          no3
        )
    ); // !unique
    const st4: bigint[] = (
      al_truthy(inSame)
        ? st3
        : i64VecSet(
          i64VecSet(i64VecSet(i64VecSet(st3, ib, ni0), al_wrap((ib + 1n)), ni1), al_wrap((ib + 2n)), ni2),
          al_wrap((ib + 3n)),
          ni3
        )
    ); // !unique
    const wl1 = ((wl < 0n) ? wl : xaAirRaBmAndnot(wl, al_wrap((1n << (bid & 63n)))));
    if (al_truthy(inSame)) {
      return xaAirRaLivBm4WlLoop(q1, wl1, 0n, 0n, blks, n, useVec, defVec, paramVec, ecVec, pv, st4, al_wrap((iters + 1n)), maxIters);
    } else {
      return xaAirRaLivBm4WlLoop(q1, wl1, xaAirRaLpStart(pv, bid), al_vec_ref(pv, bid), blks, n, useVec, defVec, paramVec, ecVec, pv, st4, al_wrap((iters + 1n)), maxIters);
    }
  }
}

/**
 * Decodes the 4-word sets of blocks [i, n) at word base `base` of a 240-bit solver state `st` into canonical
 * ascending integer-set lists (a block vector).
 */
export function xaAirRaLivBm4Decode(st: unknown, base: unknown, i: unknown, n: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return xaAirListToVec(reverse(acc));
  } else {
    const k = al_wrap((base + al_wrap((4n * i))));
    return xaAirRaLivBm4Decode(st, base, al_wrap((i + 1n)), n, cons(
      reverse(xaAirRaBmToListRev(al_vec_ref(st, al_wrap((k + 3n))), 180n, xaAirRaBmToListRev(al_vec_ref(st, al_wrap((k + 2n))), 120n, xaAirRaBmToListRev(al_vec_ref(st, al_wrap((k + 1n))), 60n, xaAirRaBmToListRev(al_vec_ref(st, k), 0n, null))))),
      acc
    ));
  }
}

/**
 * General-solver liveness of `mfn` reporting the arena presence `has-a` found by a bitmask precompute (the fallback of
 * the bitmask solvers for functions whose state vector would exceed the in-place size cap).
 */
export function xaAirRaLivenessGeneralHa(mfn: unknown, order: unknown, maxIters: unknown, hasA: unknown): unknown {
  const g = xaAirRaLivenessGeneral(mfn, order, maxIters);
  return [nth(0n, g), nth(1n, g), nth(2n, g), nth(3n, g), hasA];
}

/**
 * Top-level liveness entry point dispatching to 60-bit, 120-bit, or 240-bit bitmask solvers before falling back
 * to sorted integer sets; returns `(live-in live-out iters truncated-p has-arena-p)`. A bitmask solver keeps its
 * in-place state vector within 4000 slots (larger vectors leave the nursery, where every in-place update copies).
 */
export function xaAirRaLiveness(mfn: unknown, order: unknown, maxIters: unknown): unknown {
  const blks = al_vec_ref(mfn, 3n);
  const nblks = al_len(blks);
  const vregs = al_vec_ref(mfn, 2n);
  const nv = al_len(vregs);
  if ((nblks === 0n)) {
    return [[], [], 0n, null, null];
  } else if (((nv <= 60n) && al_truthy(xaAirRaLivVregsBmOkP(vregs, 0n, nv)))) {
    const pre = xaAirRaLivBmPrecomputeLoop(blks, 0n, nblks, null, null, null, null, null);
    if ((pre === null)) {
      return xaAirRaLivenessGeneral(mfn, order, maxIters);
    } else if ((nblks > 1333n)) {
      return xaAirRaLivenessGeneralHa(mfn, order, maxIters, nth(4n, pre));
    } else {
      const initFront = reverse(order);
      const wl = xaAirRaLivStWl(initFront, nblks);
      const effMax = ((numberp(maxIters) && (maxIters > 0n)) ? maxIters : al_wrap((nblks * 32n)));
      const res = xaAirRaLivBmWlLoop(cons(initFront, null), wl, 0n, 0n, blks, nblks, nth(0n, pre), nth(1n, pre), nth(2n, pre), nth(3n, pre), xaAirRaLivPredsPv(blks, nblks), xaAirRaLivStNew(initFront, wl, 1n, nblks), 0n, effMax);
      const sets = xaAirRaLivBmDecode(0n, nblks, nth(0n, res), null, null);
      return [head(sets), tail(sets), nth(1n, res), nth(2n, res), nth(4n, pre)];
    }
  } else if (((nv <= 120n) && al_truthy(xaAirRaLivVregsLimOkP(vregs, 0n, nv, 120n)))) {
    const pre = xaAirRaLivBm2Precompute(blks, 0n, nblks, null, null, null, null, null);
    if ((pre === null)) {
      return xaAirRaLivenessGeneral(mfn, order, maxIters);
    } else if ((nblks > 799n)) {
      return xaAirRaLivenessGeneralHa(mfn, order, maxIters, nth(4n, pre));
    } else {
      const initFront = reverse(order);
      const wl = xaAirRaLivStWl(initFront, nblks);
      const effMax = ((numberp(maxIters) && (maxIters > 0n)) ? maxIters : al_wrap((nblks * 32n)));
      const res = xaAirRaLivBm2WlLoop(cons(initFront, null), wl, 0n, 0n, blks, nblks, nth(0n, pre), nth(1n, pre), nth(2n, pre), nth(3n, pre), xaAirRaLivPredsPv(blks, nblks), xaAirRaLivStNew(initFront, wl, 2n, nblks), 0n, effMax);
      const st = nth(0n, res);
      return [
        xaAirRaLivBm2Decode(st, 0n, 0n, nblks, null),
        xaAirRaLivBm2Decode(st, al_wrap((2n * nblks)), 0n, nblks, null),
        nth(1n, res),
        nth(2n, res),
        nth(4n, pre)
      ];
    }
  } else if (((nv <= 240n) && al_truthy(xaAirRaLivVregsLimOkP(vregs, 0n, nv, 240n)))) {
    const pre = xaAirRaLivBm4Precompute(blks, 0n, nblks, null, null, null, null, null);
    if ((pre === null)) {
      return xaAirRaLivenessGeneral(mfn, order, maxIters);
    } else if ((nblks > 443n)) {
      return xaAirRaLivenessGeneralHa(mfn, order, maxIters, nth(4n, pre));
    } else {
      const initFront = reverse(order);
      const wl = xaAirRaLivStWl(initFront, nblks);
      const effMax = ((numberp(maxIters) && (maxIters > 0n)) ? maxIters : al_wrap((nblks * 32n)));
      const res = xaAirRaLivBm4WlLoop(cons(initFront, null), wl, 0n, 0n, blks, nblks, nth(0n, pre), nth(1n, pre), nth(2n, pre), nth(3n, pre), xaAirRaLivPredsPv(blks, nblks), xaAirRaLivStNew(initFront, wl, 4n, nblks), 0n, effMax);
      const st = nth(0n, res);
      return [
        xaAirRaLivBm4Decode(st, 0n, 0n, nblks, null),
        xaAirRaLivBm4Decode(st, al_wrap((4n * nblks)), 0n, nblks, null),
        nth(1n, res),
        nth(2n, res),
        nth(4n, pre)
      ];
    }
  } else {
    return xaAirRaLivenessGeneral(mfn, order, maxIters);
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

/** Accessor for the positive arena region ID where this vreg was defined (nil when not arena-born), used for arena-exit scrubbing. */
export function xaAirRaIvArenaBorn(iv: unknown): unknown {
  return al_vec_ref(iv, 8n);
}

/** Accessor for whether this vreg must reside in a stack slot (e.g. catch-handler live-in). */
export function xaAirRaIvMustSpill(iv: unknown): unknown {
  return al_vec_ref(iv, 9n);
}

/**
 * Accessor for crossed call, safepoint and clobber positions. Checked intervals carry a list; allocator records
 * carry nil, `crossed` or `csp` (includes a cold safepoint); `span` means only the linear span is known.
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

/**
 * Accessor for the exact live ranges `((lo . hi) ...)` (ascending, disjoint, closed), or the single span range when the
 * record carries none (single-block and fast-allocator intervals).
 */
export function xaAirRaIvRanges(iv: unknown): unknown {
  const rs = ((al_len(iv) > 14n) ? al_vec_ref(iv, 14n) : null);
  if ((rs === null)) {
    return [cons(al_vec_ref(iv, 2n), al_vec_ref(iv, 3n))];
  } else {
    return rs;
  }
}

/** Accessor for the copy-class root: the single-def vreg whose bits this pure re-typing copy holds, or nil. */
export function xaAirRaIvCroot(iv: unknown): unknown {
  if ((al_len(iv) > 15n)) {
    return al_vec_ref(iv, 15n);
  } else {
    return null;
  }
}

/**
 * Secondary tie of an interval (x86-64 commutative ops): the second operand, whose register the destination takes
 * when the first operand's is busy (the backend then operates on it in place), or nil.
 */
export function xaAirRaIvTied2(iv: unknown): unknown {
  if ((al_len(iv) > 17n)) {
    return al_vec_ref(iv, 17n);
  } else {
    return null;
  }
}

/** Copy-class identity of an interval: its class root when it is a pure copy, else its own vreg ID. */
export function xaAirRaIvClass(iv: unknown): unknown {
  const r = xaAirRaIvCroot(iv);
  if ((r === null)) {
    return al_vec_ref(iv, 0n);
  } else {
    return r;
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
 * Accessor for the soft fixed-operand uses `(reg pos . vid)` of non-call instructions, latest first (nil for bundles
 * built without the interval walk).
 */
export function xaAirRaIvinfoSoft(info: unknown): unknown {
  if ((al_len(info) > 11n)) {
    return al_vec_ref(info, 11n);
  } else {
    return null;
  }
}

/**
 * Accessor for the clobber structure built with the intervals for a target (records in compact crossing form with
 * clobber masks), or nil for the checker's bundles.
 */
export function xaAirRaIvinfoClobMap(info: unknown): unknown {
  if ((al_len(info) > 12n)) {
    return al_vec_ref(info, 12n);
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
    const fl = al_vec_ref(al_vec_ref(minsts, i), 4n);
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
    const minsts = al_vec_ref(blk, 4n);
    const r = xaAirRaAssignArenaIdsInsts(minsts, 0n, al_len(minsts), i, nextRid, idMap);
    return xaAirRaAssignArenaIdsBlks(blks, al_wrap((i + 1n)), n, head(r), tail(r));
  }
}

/**
 * Forward CFG propagation of explicit arena region stack (list of enclosing rid ints, innermost at car).
 * Steps enclosing arena and catch stacks through a block's instructions, snapshotting `(hid astk cstk)` at each
 * `h.catch.enter` site (`ce-rem`: ascending `(inst-idx . handler-bid)`); returns `(vec astk cstk snapshots)`.
 */
export function xaAirRaArenaBlkStep(minsts: unknown, i: unknown, n: unknown, bid: unknown, idMap: unknown, astk: unknown, cstk: unknown, ceRem: unknown, hAcc: unknown): unknown {
  if ((i >= n)) {
    return [astk, cstk, reverse(hAcc)];
  } else {
    const fl = xaAirRaMinstFlags(al_vec_ref(minsts, i));
    const ceHit = (pairp(ceRem) && al_bool((head(head(ceRem)) === i)));
    const ceNext = (al_truthy(ceHit) ? tail(ceRem) : ceRem);
    const hAcc1 = (al_truthy(ceHit) ? cons([tail(head(ceRem)), astk, cstk], hAcc) : hAcc);
    const cstk1 = (al_truthy(ceHit) ? cons(tail(head(ceRem)), cstk) : ((!((fl & 128n) === 0n)) ? (pairp(cstk) ? tail(cstk) : null) : cstk));
    const astk1 = ((!((fl & 16n) === 0n)) ? (() => {
      const rid0 = idMap.get(xaAirRaArenaIdKey(bid, i));
      const rid = ((rid0 === null) ? 1n : rid0);
      return cons(rid, astk);
    })() : ((!((fl & 32n) === 0n)) ? (pairp(astk) ? tail(astk) : null) : astk));
    return xaAirRaArenaBlkStep(minsts, al_wrap((i + 1n)), n, bid, idMap, astk1, cstk1, ceNext, hAcc1);
  }
}

/** Propagates handler entry arena and catch stacks captured at `h.catch.enter` sites to unvisited handlers. */
export function xaAirRaArenaPropHandlers(hEdges: unknown, nblks: unknown, arenaIn: unknown, cstkIn: unknown, q: unknown, vis: unknown): unknown {
  if ((hEdges === null)) {
    return [arenaIn, cstkIn, q, vis];
  } else {
    const he = head(hEdges);
    const s = nth(0n, he);
    const hAstk = nth(1n, he);
    const hCstk = nth(2n, he);
    if (((s >= 0n) && (s < nblks) && (!vis.has(s)))) {
      return xaAirRaArenaPropHandlers(tail(hEdges), nblks, mapPut(arenaIn, s, hAstk), mapPut(cstkIn, s, hCstk), xaAirRaQPush(s, q), mapPut(vis, s, true));
    } else {
      return xaAirRaArenaPropHandlers(tail(hEdges), nblks, arenaIn, cstkIn, q, vis);
    }
  }
}

/**
 * Propagates a block's exit arena and catch stacks to unvisited normal CFG successors on the BFS queue. Its
 * abnormal catch edges are not among them: their handlers enter with the snapshot of their own `h.catch.enter`.
 */
export function xaAirRaArenaPropSuccs(succs: unknown, outAstk: unknown, outCstk: unknown, nblks: unknown, arenaIn: unknown, cstkIn: unknown, q: unknown, vis: unknown): unknown {
  if ((succs === null)) {
    return [arenaIn, cstkIn, q, vis];
  } else {
    const s = head(succs);
    if (((s >= 0n) && (s < nblks) && (!vis.has(s)))) {
      return xaAirRaArenaPropSuccs(tail(succs), outAstk, outCstk, nblks, mapPut(arenaIn, s, outAstk), mapPut(cstkIn, s, outCstk), xaAirRaQPush(s, q), mapPut(vis, s, true));
    } else {
      return xaAirRaArenaPropSuccs(tail(succs), outAstk, outCstk, nblks, arenaIn, cstkIn, q, vis);
    }
  }
}

/** Forward CFG BFS computing each reachable block's entry arena region stack and active catch stack. */
export function xaAirRaArenaWlLoop(q: unknown, vis: unknown, blks: unknown, nblks: unknown, idMap: unknown, arenaIn: unknown, cstkIn: unknown): unknown {
  if (al_truthy(xaAirRaQEmptyP(q))) {
    return cons(arenaIn, cstkIn);
  } else {
    const pop = xaAirRaQPop(q);
    const bid = head(pop);
    const q1 = tail(pop);
    const blk = al_vec_ref(blks, bid);
    const inAstk = arenaIn.get(bid);
    const inCstk = cstkIn.get(bid);
    const minsts = xaAirRaMblkMinsts(blk);
    const step = xaAirRaArenaBlkStep(minsts, 0n, al_len(minsts), bid, idMap, inAstk, inCstk, xaAirRaMblkCatchEnters(blk), null);
    const r1 = xaAirRaArenaPropHandlers(al_vec_ref(step, 2n), nblks, arenaIn, cstkIn, q1, vis);
    const res = xaAirRaArenaPropSuccs(xaAirRaMblkNormSuccs(blk), al_vec_ref(step, 0n), al_vec_ref(step, 1n), nblks, al_vec_ref(r1, 0n), al_vec_ref(r1, 1n), al_vec_ref(r1, 2n), al_vec_ref(r1, 3n));
    return xaAirRaArenaWlLoop(al_vec_ref(res, 2n), al_vec_ref(res, 3n), blks, nblks, idMap, al_vec_ref(res, 0n), al_vec_ref(res, 1n));
  }
}

/** True when two arena region stacks are the same list of region ids. */
export function xaAirRaArenaStkEqP(a: unknown, b: unknown): unknown {
  if ((a === null)) {
    return al_bool((b === null));
  } else if ((b === null)) {
    return null;
  } else if ((!(head(a) === head(b)))) {
    return null;
  } else {
    return xaAirRaArenaStkEqP(tail(a), tail(b));
  }
}

/**
 * True when target block `s` is in range and was either never reached by the forward pass or reached with a
 * different region stack than `stk`, leaving its entry region undetermined.
 */
export function xaAirRaArenaSnapConflictP(s: unknown, stk: unknown, nblks: unknown, arenaIn: unknown): unknown {
  return (
    al_bool((s >= 0n)) &&
    (
      al_bool((s < nblks)) &&
      (al_bool((!arenaIn.has(s))) || al_bool((!(al_truthy(xaAirRaArenaStkEqP(arenaIn.get(s), stk))))))
    )
  );
}

/** Returns the first handler block id whose `h.catch.enter` snapshot disagrees with its recorded entry stack, or nil. */
export function xaAirRaArenaHsnapConflictBlk(hsnaps: unknown, nblks: unknown, arenaIn: unknown): unknown {
  if ((hsnaps === null)) {
    return null;
  } else {
    const he = head(hsnaps);
    const s = nth(0n, he);
    if (al_truthy(xaAirRaArenaSnapConflictP(s, nth(1n, he), nblks, arenaIn))) {
      return s;
    } else {
      return xaAirRaArenaHsnapConflictBlk(tail(hsnaps), nblks, arenaIn);
    }
  }
}

/**
 * Returns the first normal successor block id whose recorded entry stack is missing or disagrees with `stk`, or nil.
 * A jump, branch or back edge into a handler is checked like any other edge; an abnormal catch edge is not in the
 * list, since its unwind leaves from inside the block and xa-air-ra-arena-hsnap-conflict-blk settles its snapshot.
 */
export function xaAirRaArenaSuccConflictBlk(succs: unknown, stk: unknown, nblks: unknown, arenaIn: unknown): unknown {
  if ((succs === null)) {
    return null;
  } else {
    const s = head(succs);
    if (((s < 0n) || (s >= nblks))) {
      return xaAirRaArenaSuccConflictBlk(tail(succs), stk, nblks, arenaIn);
    } else if (((!arenaIn.has(s)) || (!(al_truthy(xaAirRaArenaStkEqP(arenaIn.get(s), stk)))))) {
      return s;
    } else {
      return xaAirRaArenaSuccConflictBlk(tail(succs), stk, nblks, arenaIn);
    }
  }
}

/**
 * Returns the target block id of the first merge reached with two different arena region stacks, else nil.
 * Checks `h.catch.enter` snapshots and normal edges (xa-air-ra-mblk-norm-succs) strictly over reached blocks, so an
 * unreachable `h.catch.enter` exempts nothing and no normal edge into a handler is skipped.
 */
export function xaAirRaArenaConflictBlk(blks: unknown, i: unknown, nblks: unknown, idMap: unknown, arenaIn: unknown, cstkIn: unknown): unknown {
  if ((i >= nblks)) {
    return null;
  } else if ((!arenaIn.has(i))) {
    return xaAirRaArenaConflictBlk(blks, al_wrap((i + 1n)), nblks, idMap, arenaIn, cstkIn);
  } else {
    const blk = al_vec_ref(blks, i);
    const minsts = xaAirRaMblkMinsts(blk);
    const step = xaAirRaArenaBlkStep(minsts, 0n, al_len(minsts), i, idMap, arenaIn.get(i), cstkIn.get(i), xaAirRaMblkCatchEnters(blk), null);
    const hc = xaAirRaArenaHsnapConflictBlk(al_vec_ref(step, 2n), nblks, arenaIn);
    if ((!(hc === null))) {
      return hc;
    } else {
      const sc = xaAirRaArenaSuccConflictBlk(xaAirRaMblkNormSuccs(blk), al_vec_ref(step, 0n), nblks, arenaIn);
      if ((!(sc === null))) {
        return sc;
      } else {
        return xaAirRaArenaConflictBlk(blks, al_wrap((i + 1n)), nblks, idMap, arenaIn, cstkIn);
      }
    }
  }
}

/**
 * Runs the forward region pass over a MIR block vector and returns `(id-map arena-in conflict-bid cstk-in)` without
 * refusing anything, so the allocator can raise the refusal while self-tests and checkers inspect conflicts cleanly.
 */
export function xaAirRaArenaCfgProbe(blks: unknown): unknown {
  const nblks = al_len(blks);
  if ((nblks === 0n)) {
    return [new Map(), new Map(), null, new Map()];
  } else {
    const idMap = xaAirRaAssignArenaIdsBlks(blks, 0n, nblks, 1n, new Map());
    if ((al_len(idMap) === 0n)) {
      return [idMap, new Map(), null, new Map()];
    } else {
      const initQ = xaAirRaQPush(0n, cons(null, null));
      const initVis = mapPut(new Map(), 0n, true);
      const wl = xaAirRaArenaWlLoop(initQ, initVis, blks, nblks, idMap, mapPut(new Map(), 0n, null), mapPut(new Map(), 0n, null));
      const arenaIn = head(wl);
      const cstkIn = tail(wl);
      return [idMap, arenaIn, xaAirRaArenaConflictBlk(blks, 0n, nblks, idMap, arenaIn, cstkIn), cstkIn];
    }
  }
}

/**
 * Builds the `(id-map . arena-in)` arena region context needed to tag arena-born vregs and exit sites, raising
 * when an edge disagrees about its target's stack. Guessing the first stack seen leaves dead roots of the other
 * region rooted into rewound memory, and widening every region into one lets the fast allocator zero live values.
 */
export function xaAirRaComputeArenaCfg(blks: unknown, order: unknown): unknown {
  const pr = xaAirRaArenaCfgProbe(blks);
  const bid = nth(2n, pr);
  if ((bid === null)) {
    return cons(nth(0n, pr), nth(1n, pr));
  } else {
    throw new Error(("air-ra: ambiguous arena region stack at block " + (al_str(bid) + (" (" + (al_str(xaAirRaMblkName(al_vec_ref(blks, bid))) + "): it is reached with two different enclosing with-arena regions")))));
  }
}

/** Marks non-parameter vregs live-in to any catch handler block as must-spill so unwinding restores them safely. */
export function xaAirRaComputeMustSpillLoop(blks: unknown, ord: unknown, liveIn: unknown, m: unknown): unknown {
  if ((ord === null)) {
    return m;
  } else {
    const bid = head(ord);
    const blk = al_vec_ref(blks, bid);
    if (al_truthy(al_vec_ref(blk, 7n))) {
      const lin = al_vec_ref(liveIn, bid);
      const ps = xaAirRaIsetFromList(al_vec_ref(blk, 3n));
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

/**
 * Records span starts (when `st-p`) for an instruction's use operands at `ipos` and prepends a `(vid . reg)` event
 * to `fixed-ev` per fixed-register use (the first one per vreg in program order becomes its preference).
 */
export function xaAirRaIvExtendUses(uses: unknown, ipos: unknown, stP: unknown, spans: unknown, fixedEv: unknown): unknown {
  if ((uses === null)) {
    return cons(spans, fixedEv);
  } else {
    const u = head(uses);
    const vid = al_vec_ref(u, 1n);
    const con = al_vec_ref(u, 2n);
    const sp1 = (al_truthy(stP) ? xaAirRaIvNoteStart(vid, ipos, spans) : spans);
    const fe1 = (
      (pairp(con) && al_eq(head(con), sym("fixed")))
        ? cons(cons(vid, nth(1n, con)), fixedEv)
        : fixedEv
    );
    return xaAirRaIvExtendUses(tail(uses), ipos, stP, sp1, fe1);
  }
}

/**
 * Records span starts (when `st-p`) for def operands (at `ipos` for early-clobber, `ipos+1` otherwise), fixed and
 * tied hint events (`(vid . reg)`, `(vid . src)`), and arena metadata.
 */
export function xaAirRaIvExtendDefs(defs: unknown, uses: unknown, ipos: unknown, curRid: unknown, stP: unknown, spans: unknown, fixedEv: unknown, tiedEv: unknown, arenaM: unknown): unknown {
  if ((defs === null)) {
    return [spans, fixedEv, tiedEv, arenaM];
  } else {
    const d = head(defs);
    const vid = al_vec_ref(d, 1n);
    const con = al_vec_ref(d, 2n);
    const dpos = (al_eq(con, sym("early")) ? ipos : al_wrap((ipos + 1n)));
    const sp1 = ((!al_truthy(stP)) ? spans : (al_eq(con, sym("early")) ? xaAirRaIvNoteStartMin(vid, dpos, spans) : xaAirRaIvNoteStart(vid, dpos, spans)));
    const fm1 = (
      (pairp(con) && al_eq(head(con), sym("fixed")))
        ? cons(cons(vid, nth(1n, con)), fixedEv)
        : fixedEv
    );
    const tm1 = (
      (pairp(con) && al_eq(head(con), sym("tied")) && pairp(tail(con)))
        ? (() => {
          const uidx = nth(1n, con);
          if ((numberp(uidx) && (uidx >= 0n) && (uidx < xaListLen(uses)))) {
            return cons(cons(vid, al_vec_ref(nth(uidx, uses), 1n)), tiedEv);
          } else {
            return tiedEv;
          }
        })()
        : tiedEv
    );
    const am1 = ((!(curRid === null)) ? mapPut(arenaM, vid, curRid) : arenaM);
    return xaAirRaIvExtendDefs(tail(defs), uses, ipos, curRid, stP, sp1, fm1, tm1, am1);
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
 * True when no operand of `opnds` carries a pair constraint (`(fixed r)` / `(tied k)`), so the interval walk has no
 * hint to record for them.
 */
export function xaAirRaOpndsPlainP(opnds: unknown): unknown {
  if ((opnds === null)) {
    return true;
  } else if (pairp(al_vec_ref(head(opnds), 2n))) {
    return null;
  } else {
    return xaAirRaOpndsPlainP(tail(opnds));
  }
}

/**
 * Prepends `(reg pos . vid)` for every fixed-register use among `uses` at `ipos` (soft fixed-operand clobbers of a
 * non-call instruction, see xa-air-ra-clob-map-with-soft).
 */
export function xaAirRaWalkSoftUses(uses: unknown, ipos: unknown, acc: unknown): unknown {
  if ((uses === null)) {
    return acc;
  } else {
    const u = head(uses);
    const con = al_vec_ref(u, 2n);
    return xaAirRaWalkSoftUses(tail(uses), ipos, (
      (pairp(con) && al_eq(head(con), sym("fixed")))
        ? cons(cons(nth(1n, con), cons(ipos, al_vec_ref(u, 1n))), acc)
        : acc
    ));
  }
}

/**
 * Linearly numbers one block's instructions (2 slots per inst) while tracking spans, fixed/tied hint events (newest
 * first), flag ranges/clobbers, safepoints, calls, arena exits, and (fused into the same pass) cold-safepoint positions
 * `csp-acc`, soft fixed-operand uses `soft-acc`, defined vregs `dlist` and the candidate pure copies `cand-l`.
 */
// local
function xaAirRaIvWalkInsts(minsts: readonly unknown[], i: bigint, n: bigint, blkStart: bigint, bid: bigint, idMap: unknown, astk: unknown, stP: unknown, spans: unknown, fixedEv: unknown, tiedEv: unknown, arenaM: unknown, cand: unknown, flagOpen: unknown, frAcc: unknown, spAcc: unknown, callAcc: unknown, clobAcc: unknown, aeAcc: unknown, fclobAcc: unknown, cspAcc: unknown, softAcc: unknown, dlist: unknown, candL: unknown, x64P: unknown, coldP: unknown, tied2Ev: unknown): unknown {
  if ((i >= n)) {
    const blkEnd = al_wrap((blkStart + al_wrap((2n * al_wrap((n + 1n))))));
    const frAcc1 = ((flagOpen === null) ? frAcc : cons(cons(flagOpen, blkEnd), frAcc));
    return [
      blkEnd,
      spans,
      fixedEv,
      tiedEv,
      arenaM,
      frAcc1,
      spAcc,
      callAcc,
      clobAcc,
      aeAcc,
      fclobAcc,
      cand,
      cspAcc,
      softAcc,
      dlist,
      candL,
      tied2Ev
    ];
  } else {
    const mi = al_vec_ref(minsts, i);
    const clobs = al_vec_ref(mi, 3n);
    const fl = al_vec_ref(mi, 4n);
    if (((fl === 0n) && (clobs === null) && (astk === null))) {
      const ipos = al_wrap((blkStart + al_wrap((2n * al_wrap((i + 1n))))));
      const uses = al_vec_ref(mi, 1n);
      const defs = al_vec_ref(mi, 2n);
      const ur = (
        ((uses === null) ||
          ((!al_truthy(stP)) &&
            al_truthy((
              (tail(uses) === null)
                ? al_bool((!(pairp(al_vec_ref(head(uses), 2n)))))
                : xaAirRaOpndsPlainP(uses)
            ))))
          ? null
          : xaAirRaIvExtendUses(uses, ipos, stP, spans, fixedEv)
      );
      const sp1 = ((ur === null) ? spans : head(ur));
      const fm1 = (((ur === null) || al_truthy(coldP)) ? fixedEv : tail(ur));
      const dr = (
        ((defs === null) ||
          ((!al_truthy(stP)) &&
            al_truthy((
              (tail(defs) === null)
                ? al_bool((!(pairp(al_vec_ref(head(defs), 2n)))))
                : xaAirRaOpndsPlainP(defs)
            ))))
          ? null
          : xaAirRaIvExtendDefs(defs, uses, ipos, null, stP, sp1, fm1, tiedEv, arenaM)
      );
      const oneDef = (pairp(defs) && al_bool((tail(defs) === null)));
      const ohk = (
        (al_truthy(oneDef) && pairp(uses))
          ? xaAirRaOpHintKind(al_vec_ref(mi, 0n), x64P, al_bool((tail(uses) === null)))
          : 0n
      );
      const copyP = al_bool((ohk === 4n));
      const hk0 = (al_truthy(copyP) ? 0n : ohk);
      const hk = ((hk0 === 0n) ? 0n : ((!(pairp(al_vec_ref(head(defs), 2n)))) ? hk0 : (((hk0 === 2n) && pairp(tail(uses))) ? 2n : 0n)));
      const tm1 = ((dr === null) ? tiedEv : al_vec_ref(dr, 2n));
      const tm2 = ((al_truthy(copyP) || (hk === 1n) || (hk === 3n)) ? xaAirRaIvCopyHint(uses, defs, tm1) : tm1);
      const t2e = (
        ((hk >= 2n) &&
          pairp(tail(uses)) &&
          (!(al_vec_ref(head(uses), 1n) === al_vec_ref(head(tail(uses)), 1n))))
          ? cons(cons(al_vec_ref(head(defs), 1n), al_vec_ref(head(tail(uses)), 1n)), tied2Ev)
          : tied2Ev
      );
      const candNewP = (
        al_truthy(copyP)
          ? al_bool((!(al_vec_ref(head(defs), 1n) === al_vec_ref(head(uses), 1n))))
          : null
      );
      return xaAirRaIvWalkInsts(minsts, al_wrap((i + 1n)), n, blkStart, bid, idMap, astk, stP, ((dr === null) ? sp1 : al_vec_ref(dr, 0n)), ((dr === null) ? fm1 : al_vec_ref(dr, 1n)), tm2, ((dr === null) ? arenaM : al_vec_ref(dr, 3n)), (
        al_truthy(candNewP)
          ? mapPut(cand, al_vec_ref(head(defs), 1n), al_vec_ref(head(uses), 1n))
          : cand
      ), flagOpen, frAcc, spAcc, callAcc, clobAcc, aeAcc, fclobAcc, cspAcc, ((ur === null) ? softAcc : xaAirRaWalkSoftUses(uses, ipos, softAcc)), ((defs === null) ? dlist : (al_truthy(oneDef) ? cons(al_vec_ref(head(defs), 1n), dlist) : xaAirRaLivSmallDefs(defs, dlist))), (al_truthy(candNewP) ? cons(al_vec_ref(head(defs), 1n), candL) : candL), x64P, coldP, t2e);
    } else {
      const ipos = al_wrap((blkStart + al_wrap((2n * al_wrap((i + 1n))))));
      const uses = al_vec_ref(mi, 1n);
      const defs = al_vec_ref(mi, 2n);
      const tcallP = (((fl & 3n) === 0n) ? null : xaAirVTailcallOpP(al_vec_ref(mi, 0n)));
      const spP = (
        al_bool((!al_truthy(tcallP))) &&
        (al_bool((!((fl & 1n) === 0n))) && al_bool(((fl & 256n) === 0n)))
      );
      const callP = (al_bool((!al_truthy(tcallP))) && al_bool((!((fl & 2n) === 0n))));
      const fdefP = al_bool((!((fl & 4n) === 0n)));
      const fuseP = al_bool((!((fl & 8n) === 0n)));
      const aenterP = al_bool((!((fl & 16n) === 0n)));
      const aexitP = al_bool((!((fl & 32n) === 0n)));
      const fclobAcc1 = (
        ((!(flagOpen === null)) &&
          (!al_truthy(fuseP)) &&
          (al_truthy(fdefP) ||
            al_truthy(callP) ||
            (pairp(clobs) && al_truthy(xaAirRaInListP("flags", clobs)))))
          ? cons(ipos, fclobAcc)
          : fclobAcc
      );
      const frAcc1 = ((al_truthy(fuseP) && (!(flagOpen === null))) ? cons(cons(flagOpen, ipos), frAcc) : frAcc);
      const flagOpen1 = (al_truthy(fdefP) ? ipos : (al_truthy(fuseP) ? null : flagOpen));
      const closingRid = ((al_truthy(aexitP) && pairp(astk)) ? head(astk) : null);
      const astkAfterExit = ((al_truthy(aexitP) && pairp(astk)) ? tail(astk) : astk);
      const defRid = (pairp(astkAfterExit) ? head(astkAfterExit) : null);
      const ur = (
        ((uses === null) ||
          ((!al_truthy(stP)) &&
            ((al_truthy(coldP) && (!((fl & 2n) === 0n))) ||
              al_truthy((
                (tail(uses) === null)
                  ? al_bool((!(pairp(al_vec_ref(head(uses), 2n)))))
                  : xaAirRaOpndsPlainP(uses)
              )))))
          ? null
          : xaAirRaIvExtendUses(uses, ipos, stP, spans, fixedEv)
      );
      const sp1 = ((ur === null) ? spans : head(ur));
      const fm1 = (((ur === null) || al_truthy(coldP)) ? fixedEv : tail(ur));
      const dr = (
        ((defs === null) ||
          ((!al_truthy(stP)) &&
            (defRid === null) &&
            al_truthy((
              (tail(defs) === null)
                ? al_bool((!(pairp(al_vec_ref(head(defs), 2n)))))
                : xaAirRaOpndsPlainP(defs)
            ))))
          ? null
          : xaAirRaIvExtendDefs(defs, uses, ipos, defRid, stP, sp1, fm1, tiedEv, arenaM)
      );
      const oneDef = (pairp(defs) && al_bool((tail(defs) === null)));
      const ohk = (
        (al_truthy(oneDef) && pairp(uses))
          ? xaAirRaOpHintKind(al_vec_ref(mi, 0n), x64P, al_bool((tail(uses) === null)))
          : 0n
      );
      const copyP = al_bool((ohk === 4n));
      const hk0 = (al_truthy(copyP) ? 0n : ohk);
      const hk = ((hk0 === 0n) ? 0n : ((!(pairp(al_vec_ref(head(defs), 2n)))) ? hk0 : (((hk0 === 2n) && pairp(tail(uses))) ? 2n : 0n)));
      const sp2 = ((dr === null) ? sp1 : al_vec_ref(dr, 0n));
      const fm2 = ((dr === null) ? fm1 : al_vec_ref(dr, 1n));
      const tm1 = ((dr === null) ? tiedEv : al_vec_ref(dr, 2n));
      const tm2 = ((al_truthy(copyP) || (hk === 1n) || (hk === 3n)) ? xaAirRaIvCopyHint(uses, defs, tm1) : tm1);
      const t2e = (
        ((hk >= 2n) &&
          pairp(tail(uses)) &&
          (!(al_vec_ref(head(uses), 1n) === al_vec_ref(head(tail(uses)), 1n))))
          ? cons(cons(al_vec_ref(head(defs), 1n), al_vec_ref(head(tail(uses)), 1n)), tied2Ev)
          : tied2Ev
      );
      const candNewP = (
        al_truthy(copyP)
          ? al_bool((!(al_vec_ref(head(defs), 1n) === al_vec_ref(head(uses), 1n))))
          : null
      );
      const cand1 = (
        al_truthy(candNewP)
          ? mapPut(cand, al_vec_ref(head(defs), 1n), al_vec_ref(head(uses), 1n))
          : cand
      );
      const am2 = ((dr === null) ? arenaM : al_vec_ref(dr, 3n));
      const astkNext = (
        al_truthy(aenterP)
          ? (() => {
            const rid0 = idMap.get(xaAirRaArenaIdKey(bid, i));
            const rid = ((rid0 === null) ? 1n : rid0);
            return cons(rid, astkAfterExit);
          })()
          : astkAfterExit
      );
      const spAcc1 = (al_truthy(spP) ? cons(ipos, spAcc) : spAcc);
      const callAcc1 = (al_truthy(callP) ? cons(ipos, callAcc) : callAcc);
      const clobAcc1 = ((clobs === null) ? clobAcc : cons(cons(ipos, clobs), clobAcc));
      const aeAcc1 = (al_truthy(aexitP) ? cons([ipos, xaAirRaLivOpndsVids(defs, null), closingRid], aeAcc) : aeAcc);
      const cspAcc1 = (((fl & 256n) === 0n) ? cspAcc : cons(ipos, cspAcc));
      const softAcc1 = (((!((fl & 2n) === 0n)) || (ur === null)) ? softAcc : xaAirRaWalkSoftUses(uses, ipos, softAcc));
      const dlist1 = ((defs === null) ? dlist : (al_truthy(oneDef) ? cons(al_vec_ref(head(defs), 1n), dlist) : xaAirRaLivSmallDefs(defs, dlist)));
      return xaAirRaIvWalkInsts(minsts, al_wrap((i + 1n)), n, blkStart, bid, idMap, astkNext, stP, sp2, fm2, tm2, am2, cand1, flagOpen1, frAcc1, spAcc1, callAcc1, clobAcc1, aeAcc1, fclobAcc1, cspAcc1, softAcc1, dlist1, (al_truthy(candNewP) ? cons(al_vec_ref(head(defs), 1n), candL) : candL), x64P, coldP, t2e);
    }
  }
}

/**
 * Fused single-dispatch hint classification for a single-def instruction: 4 for pure re-typing copies (when 1 use),
 * 1 for x86-64 unary in-place ops, 2 for x86-64 commutative ALU ops, 3 for x86-64 l.mul, else 0.
 */
export function xaAirRaOpHintKind(op: unknown, x64P: unknown, oneUseP: unknown): unknown {
  const n = al_len(op);
  if (((n < 4n) || (!(al_at(op, 0n) === 108n)) || (!(al_at(op, 1n) === 46n)))) {
    return 0n;
  } else {
    const c = al_at(op, 2n);
    if ((al_truthy(oneUseP) &&
      (n >= 10n) &&
      (((c === 118n) && (al_equal(op, "l.val.bits") || al_equal(op, "l.val.from.i64"))) ||
        ((c === 105n) && al_equal(op, "l.i64.to.ptr")) ||
        ((c === 112n) && al_equal(op, "l.ptr.to.i64"))))) {
      return 4n;
    } else if ((!al_truthy(x64P))) {
      return 0n;
    } else if ((c === 97n)) {
      if ((al_equal(op, "l.add") || al_equal(op, "l.and"))) {
        return 2n;
      } else {
        return 0n;
      }
    } else if ((c === 111n)) {
      if (al_equal(op, "l.or")) {
        return 2n;
      } else {
        return 0n;
      }
    } else if ((c === 120n)) {
      if (al_equal(op, "l.xor")) {
        return 2n;
      } else {
        return 0n;
      }
    } else if ((c === 109n)) {
      if (al_equal(op, "l.mul")) {
        return 3n;
      } else {
        return 0n;
      }
    } else if ((c === 110n)) {
      if ((al_equal(op, "l.not") || al_equal(op, "l.neg"))) {
        return 1n;
      } else {
        return 0n;
      }
    } else if ((c === 98n)) {
      if (al_equal(op, "l.bswap")) {
        return 1n;
      } else {
        return 0n;
      }
    } else {
      return 0n;
    }
  }
}

/**
 * x86-64 two-address hint kind of an AIR-L op: 1 when the backend copies operand 0 into the destination before an
 * in-place unary op (`l.not`, `l.neg`, `l.bswap`), 2 for commutative ALU ops it can also apply in place to operand 1
 * (`l.add`, `l.and`, `l.or`, `l.xor`, already tied to operand 0), 3 for `l.mul` (both), else 0.
 */
export function xaAirRaX64HintKind(op: unknown): unknown {
  if (((al_len(op) < 4n) || (!(al_at(op, 0n) === 108n)) || (!(al_at(op, 1n) === 46n)))) {
    return 0n;
  } else {
    const c = al_at(op, 2n);
    if ((c === 97n)) {
      if ((al_equal(op, "l.add") || al_equal(op, "l.and"))) {
        return 2n;
      } else {
        return 0n;
      }
    } else if ((c === 111n)) {
      if (al_equal(op, "l.or")) {
        return 2n;
      } else {
        return 0n;
      }
    } else if ((c === 120n)) {
      if (al_equal(op, "l.xor")) {
        return 2n;
      } else {
        return 0n;
      }
    } else if ((c === 109n)) {
      if (al_equal(op, "l.mul")) {
        return 3n;
      } else {
        return 0n;
      }
    } else if ((c === 110n)) {
      if ((al_equal(op, "l.not") || al_equal(op, "l.neg"))) {
        return 1n;
      } else {
        return 0n;
      }
    } else if ((c === 98n)) {
      if (al_equal(op, "l.bswap")) {
        return 1n;
      } else {
        return 0n;
      }
    } else {
      return 0n;
    }
  }
}

/** Returns true for AIR-L ops that only re-type a register (the backend lowers them to a move or nothing). */
export function xaAirRaCopyOpP(op: unknown): unknown {
  return (
    al_bool((al_len(op) >= 10n)) &&
    (
      al_bool((al_at(op, 0n) === 108n)) &&
      (
        al_equal(op, "l.i64.to.ptr") ||
        (al_equal(op, "l.ptr.to.i64") || (al_equal(op, "l.val.bits") || al_equal(op, "l.val.from.i64")))
      )
    )
  );
}

/**
 * Records a coalescing preference for a re-typing op with one def and one use: the def prefers the source's
 * register, which linear scan can reuse when the source's interval ends at this instruction (no move). Prepends a
 * `(dv uv)` event, which applies only while the def has no tied hint yet (see xa-air-ra-ev-tied).
 */
export function xaAirRaIvCopyHint(uses: unknown, defs: unknown, tiedEv: unknown): unknown {
  const dv = al_vec_ref(head(defs), 1n);
  const uv = al_vec_ref(head(uses), 1n);
  if ((numberp(dv) && numberp(uv) && (uv >= 0n))) {
    return cons(cons(dv, [uv]), tiedEv);
  } else {
    return tiedEv;
  }
}

/**
 * Walks blocks in RPO order to assign linear positions and accumulate span starts (when `st-p`), instruction
 * metadata, the candidate pure copies `cand` (`d -> u`, see xa-air-ra-cc-roots; `cand-l` lists their defs), cold
 * safepoints, soft fixed-operand uses, the defined vregs (parameters included) for copy-class def counting and, for
 * x86-64 (`x64-p`), two-address hints (secondary ties in `tied2-ev`).
 */
export function xaAirRaIvWalkBlks(ord: unknown, blks: unknown, liveIn: unknown, liveOut: unknown, idMap: unknown, arenaIn: unknown, curPos: unknown, stP: unknown, spans: unknown, fixedEv: unknown, tiedEv: unknown, arenaM: unknown, cand: unknown, frAcc: unknown, spAcc: unknown, callAcc: unknown, clobAcc: unknown, aeAcc: unknown, fclobAcc: unknown, blkSpans: unknown, cspAcc: unknown, softAcc: unknown, dlist: unknown, candL: unknown, x64P: unknown, tied2Ev: unknown): unknown {
  if ((ord === null)) {
    return [
      spans,
      fixedEv,
      tiedEv,
      arenaM,
      reverse(frAcc),
      reverse(spAcc),
      reverse(callAcc),
      reverse(clobAcc),
      reverse(aeAcc),
      reverse(fclobAcc),
      blkSpans,
      cand,
      reverse(cspAcc),
      softAcc,
      dlist,
      candL,
      curPos,
      tied2Ev
    ];
  } else {
    const bid = head(ord);
    const blk = al_vec_ref(blks, bid);
    const blkStart = curPos;
    const params = al_vec_ref(blk, 3n);
    const minsts = al_vec_ref(blk, 4n);
    const astk = ((al_len(arenaIn) === 0n) ? null : arenaIn.get(bid));
    const inRid = (pairp(astk) ? head(astk) : null);
    const sp1 = (
      al_truthy(stP)
        ? xaAirRaIvNoteStartVids(params, blkStart, xaAirRaIvNoteStartVids(al_vec_ref(liveIn, bid), blkStart, spans))
        : spans
    );
    const am0 = xaAirRaIvMarkVidsArena(params, inRid, arenaM);
    const wres = xaAirRaIvWalkInsts(minsts, 0n, al_len(minsts), blkStart, bid, idMap, astk, stP, sp1, fixedEv, tiedEv, am0, cand, null, frAcc, spAcc, callAcc, clobAcc, aeAcc, fclobAcc, cspAcc, softAcc, xaRevPrepend(params, dlist), candL, x64P, al_vec_ref(blk, 2n), tied2Ev);
    const blkEnd = al_vec_ref(wres, 0n);
    const sp2 = (
      al_truthy(stP)
        ? xaAirRaIvNoteStartVids(al_vec_ref(liveOut, bid), blkEnd, al_vec_ref(wres, 1n))
        : al_vec_ref(wres, 1n)
    );
    const bs1 = mapPut(blkSpans, bid, cons(blkStart, blkEnd));
    return xaAirRaIvWalkBlks(tail(ord), blks, liveIn, liveOut, idMap, arenaIn, blkEnd, stP, sp2, al_vec_ref(wres, 2n), al_vec_ref(wres, 3n), al_vec_ref(wres, 4n), al_vec_ref(wres, 11n), al_vec_ref(wres, 5n), al_vec_ref(wres, 6n), al_vec_ref(wres, 7n), al_vec_ref(wres, 8n), al_vec_ref(wres, 9n), al_vec_ref(wres, 10n), bs1, al_vec_ref(wres, 12n), al_vec_ref(wres, 13n), al_vec_ref(wres, 14n), al_vec_ref(wres, 15n), x64P, al_vec_ref(wres, 16n));
  }
}

/** Records a vreg's final `(start . end)` span at its first sighting in the reverse walk (= its last forward position). */
export function xaAirRaIvNoteEnd(vid: unknown, pos: unknown, starts: unknown, spans: unknown): unknown {
  if (spans.has(vid)) {
    return spans;
  } else {
    return mapPut(spans, vid, cons(starts.get(vid), pos));
  }
}

/** Reverse-walk span ends for every vreg ID in a list at `pos`. */
export function xaAirRaIvNoteEndVids(vids: unknown, pos: unknown, starts: unknown, spans: unknown): unknown {
  if ((vids === null)) {
    return spans;
  } else {
    return xaAirRaIvNoteEndVids(tail(vids), pos, starts, xaAirRaIvNoteEnd(head(vids), pos, starts, spans));
  }
}

/** Reverse-walk span ends for MIR operands sitting at `pos` (instruction uses). */
export function xaAirRaIvNoteEndUses(uses: unknown, pos: unknown, starts: unknown, spans: unknown): unknown {
  if ((uses === null)) {
    return spans;
  } else {
    return xaAirRaIvNoteEndUses(tail(uses), pos, starts, xaAirRaIvNoteEnd(al_vec_ref(head(uses), 1n), pos, starts, spans));
  }
}

/**
 * Reverse-walk end update for a normal def at `ipos+1`: the only event that can sit above an already-recorded end,
 * namely an early-clobber def (`ipos`) of the same vreg listed earlier in the same instruction; keeps the maximum.
 */
export function xaAirRaIvNoteEndMax(vid: unknown, pos: unknown, starts: unknown, spans: unknown): unknown {
  const cur = spans.get(vid);
  if ((cur === null)) {
    return mapPut(spans, vid, cons(starts.get(vid), pos));
  } else if ((tail(cur) < pos)) {
    return mapPut(spans, vid, cons(head(cur), pos));
  } else {
    return spans;
  }
}

/** Reverse-walk span ends for def operands (`ipos` for early-clobber, `ipos+1` otherwise). */
export function xaAirRaIvNoteEndDefs(defs: unknown, ipos: unknown, starts: unknown, spans: unknown): unknown {
  if ((defs === null)) {
    return spans;
  } else {
    const d = head(defs);
    return xaAirRaIvNoteEndDefs(tail(defs), ipos, starts, (
      al_eq(al_vec_ref(d, 2n), sym("early"))
        ? xaAirRaIvNoteEnd(al_vec_ref(d, 1n), ipos, starts, spans)
        : xaAirRaIvNoteEndMax(al_vec_ref(d, 1n), al_wrap((ipos + 1n)), starts, spans)
    ));
  }
}

/** Visits one block's instructions last-to-first (defs before uses) recording span ends. */
export function xaAirRaIvRevInsts(minsts: unknown, i: unknown, blkStart: unknown, starts: unknown, spans: unknown): unknown {
  if ((i < 0n)) {
    return spans;
  } else {
    const ipos = al_wrap((blkStart + al_wrap((2n * al_wrap((i + 1n))))));
    const mi = al_vec_ref(minsts, i);
    const s1 = xaAirRaIvNoteEndDefs(al_vec_ref(mi, 2n), ipos, starts, spans);
    return xaAirRaIvRevInsts(minsts, al_wrap((i - 1n)), blkStart, starts, xaAirRaIvNoteEndUses(al_vec_ref(mi, 1n), ipos, starts, s1));
  }
}

/**
 * Reverse of the forward interval walk over `rord` (reversed block order): live-out, instructions, params
 * (`blk-start+1`), live-in; yields each vreg's `(min . max)` position span with one map insert per vreg.
 */
export function xaAirRaIvRevBlks(rord: unknown, blks: unknown, liveIn: unknown, liveOut: unknown, blkSpans: unknown, starts: unknown, spans: unknown): unknown {
  if ((rord === null)) {
    return spans;
  } else {
    const bid = head(rord);
    const blk = al_vec_ref(blks, bid);
    const bs = blkSpans.get(bid);
    const blkStart = head(bs);
    const minsts = al_vec_ref(blk, 4n);
    const s1 = xaAirRaIvNoteEndVids(al_vec_ref(liveOut, bid), tail(bs), starts, spans);
    const s2 = xaAirRaIvRevInsts(minsts, al_wrap((al_len(minsts) - 1n)), blkStart, starts, s1);
    const s3 = xaAirRaIvNoteEndVids(al_vec_ref(blk, 3n), al_wrap((blkStart + 1n)), starts, s2);
    return xaAirRaIvRevBlks(tail(rord), blks, liveIn, liveOut, blkSpans, starts, xaAirRaIvNoteEndVids(al_vec_ref(liveIn, bid), blkStart, starts, s3));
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

/** Drops the elements below `p` from the front of an ascending list. */
export function xaAirRaXpDropBelow(xs: unknown, p: unknown): unknown {
  if ((pairp(xs) && (head(xs) < p))) {
    return xaAirRaXpDropBelow(tail(xs), p);
  } else {
    return xs;
  }
}

/**
 * Merges position kinds: bit 0 is a safepoint, bit 1 a call, bit 2 a cold safepoint, and bit 3 any crossing.
 * The last bit preserves explicit-clobber-only positions in the compact interval record.
 */
export function xaAirRaXpKinds(ips: unknown, sps: unknown, calls: unknown, csps: unknown, acc: unknown): unknown {
  if ((ips === null)) {
    return reverse(acc);
  } else {
    const p = head(ips);
    const s1 = xaAirRaXpDropBelow(sps, p);
    const c1 = xaAirRaXpDropBelow(calls, p);
    const k1 = xaAirRaXpDropBelow(csps, p);
    return xaAirRaXpKinds(tail(ips), s1, c1, k1, cons(
      ((((pairp(s1) && (head(s1) === p)) ? 9n : 8n) | ((pairp(c1) && (head(c1) === p)) ? 2n : 0n)) | ((pairp(k1) && (head(k1) === p)) ? 4n : 0n)),
      acc
    ));
  }
}

/** Collects the positions ipv[k..] below `hi`, OR-ing their kind bits; returns `(bits . positions-reversed)`. */
export function xaAirRaXpRangeScan(hi: unknown, ipv: unknown, kv: unknown, k: unknown, n: unknown, bits: unknown, acc: unknown): unknown {
  if (((k >= n) || (al_vec_ref(ipv, k) >= hi))) {
    return cons(bits, acc);
  } else {
    return xaAirRaXpRangeScan(hi, ipv, kv, al_wrap((k + 1n)), n, (bits | al_vec_ref(kv, k)), cons(al_vec_ref(ipv, k), acc));
  }
}

/**
 * Crossing scan of one vreg over its ascending live ranges `rs`: the interesting positions strictly inside a range.
 * Returns `(kind-bits . positions)`, positions ascending.
 */
export function xaAirRaXpRanges(rs: unknown, ipv: unknown, kv: unknown, n: unknown, bits: unknown, acc: unknown): unknown {
  if ((rs === null)) {
    return cons(bits, reverse(acc));
  } else {
    const r = xaAirRaXpRangeScan(tail(head(rs)), ipv, kv, xaAirRaVecFirstGt(ipv, head(head(rs)), 0n, n), n, bits, acc);
    return xaAirRaXpRanges(tail(rs), ipv, kv, n, head(r), tail(r));
  }
}

/**
 * Builds the crossing context `(vec ipv kv)` (interesting positions and their kind bits) from the interval walk
 * results, or nil when the function has no call, safepoint or clobbering instruction. Cold-safepoint positions
 * (`csp-list`) get kind bit 4.
 */
export function xaAirRaXpContext(spList: unknown, callList: unknown, clobList: unknown, cspList: unknown): unknown {
  const sps = xaAirRaEnsureIset(spList);
  const calls = xaAirRaEnsureIset(callList);
  const csps = xaAirRaEnsureIset(cspList);
  const ips = xaAirRaIsetUnion(xaAirRaXpPositions(sps, calls, clobList), csps);
  if ((ips === null)) {
    return null;
  } else {
    return [xaAirListToVec(ips), xaAirListToVec(xaAirRaXpKinds(ips, sps, calls, csps, null))];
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
    const minsts = al_vec_ref(al_vec_ref(blks, bid), 4n);
    return xaAirRaCspPositions(tail(ord), blks, blkSpans, ((bs === null) ? acc : xaAirRaCspInsts(minsts, 0n, al_len(minsts), head(bs), acc)));
  }
}

/** Prepends the positions of one block's cold-safepoint instructions (reversed accumulation). */
export function xaAirRaCspInsts(minsts: unknown, i: unknown, n: unknown, blkStart: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return acc;
  } else {
    return xaAirRaCspInsts(minsts, al_wrap((i + 1n)), n, blkStart, (
      ((al_vec_ref(al_vec_ref(minsts, i), 4n) & 256n) === 0n)
        ? acc
        : cons(al_wrap((blkStart + al_wrap((2n * al_wrap((i + 1n)))))), acc)
    ));
  }
}

/**
 * Prepends the partner events of one edge-copy list (`(dst . src)` to `ein`, `(src . dst)` to `eout`; self-copies
 * skipped).
 */
export function xaAirRaEcPartnerPairs(pairs: unknown, ein: unknown, eout: unknown): unknown {
  if ((pairs === null)) {
    return cons(ein, eout);
  } else {
    const d = head(head(pairs));
    const sv = tail(head(pairs));
    if ((d === sv)) {
      return xaAirRaEcPartnerPairs(tail(pairs), ein, eout);
    } else {
      return xaAirRaEcPartnerPairs(tail(pairs), cons(cons(d, sv), ein), cons(cons(sv, d), eout));
    }
  }
}

/** Prepends the partner events of every pair of one block's outgoing edge-copy lists. */
export function xaAirRaEcPartnerEcs(ecs: unknown, ein: unknown, eout: unknown): unknown {
  if ((ecs === null)) {
    return cons(ein, eout);
  } else {
    const r = xaAirRaEcPartnerPairs(nth(1n, head(ecs)), ein, eout);
    return xaAirRaEcPartnerEcs(tail(ecs), head(r), tail(r));
  }
}

/**
 * Edge-copy partner events over the block order, each list sorted by vid (program order kept per vid): `(ein . eout)`
 * with `(param . vreg copied into it)` and `(vreg . param it is copied into)` events (copy-coalescing hints for linear
 * scan, folded per vreg by xa-air-ra-ev-uniq).
 */
export function xaAirRaEcPartnerMaps(ord: unknown, blks: unknown, ein: unknown, eout: unknown): unknown {
  if ((ord === null)) {
    return cons(xaAirRaSortCar(reverse(ein)), xaAirRaSortCar(reverse(eout)));
  } else {
    const r = xaAirRaEcPartnerEcs(al_vec_ref(al_vec_ref(blks, head(ord)), 6n), ein, eout);
    return xaAirRaEcPartnerMaps(tail(ord), blks, head(r), tail(r));
  }
}

/** Prepends range [lo, hi] to the ascending ranges `rest` (all after it), merging when the first one starts at hi+1. */
export function xaAirRaRngAdd(lo: unknown, hi: unknown, rest: unknown): unknown {
  if ((pairp(rest) && (al_wrap((hi + 1n)) >= head(head(rest))))) {
    return cons(cons(lo, xaAirRaMax2(hi, tail(head(rest)))), tail(rest));
  } else {
    return cons(cons(lo, hi), rest);
  }
}

/** Opens a run of `vid` ending at `hi` (its last position in the current block). */
export function xaAirRaRngOpen(vid: unknown, hi: unknown, rng: unknown): unknown {
  const ent = rng.get(vid);
  if ((ent === null)) {
    return mapPut(rng, vid, [true, hi, null, hi]);
  } else if (al_truthy(al_vec_ref(ent, 0n))) {
    return rng;
  } else {
    return mapPut(rng, vid, [true, hi, al_vec_ref(ent, 2n), al_vec_ref(ent, 3n)]);
  }
}

/** Closes `vid`'s open run at `lo`; with no open run, adds [lo, hi0] (a dead def or parameter) unless already covered. */
export function xaAirRaRngClose(vid: unknown, lo: unknown, hi0: unknown, rng: unknown): unknown {
  const ent = rng.get(vid);
  if ((ent === null)) {
    return mapPut(rng, vid, [null, 0n, [cons(lo, hi0)], hi0]);
  } else if (al_truthy(al_vec_ref(ent, 0n))) {
    return mapPut(rng, vid, [null, 0n, xaAirRaRngAdd(lo, al_vec_ref(ent, 1n), al_vec_ref(ent, 2n)), al_vec_ref(ent, 3n)]);
  } else if ((pairp(al_vec_ref(ent, 2n)) &&
    (head(head(al_vec_ref(ent, 2n))) <= lo) &&
    (hi0 <= tail(head(al_vec_ref(ent, 2n)))))) {
    return rng;
  } else {
    return mapPut(rng, vid, [null, 0n, xaAirRaRngAdd(lo, hi0, al_vec_ref(ent, 2n)), al_vec_ref(ent, 3n)]);
  }
}

/** Removes key `k` from a small association list `al` (preserving order of remaining entries). */
export function xaAirRaAlistDelInt(k: unknown, al: unknown, acc: unknown): unknown {
  if ((al === null)) {
    return reverse(acc);
  } else if ((head(head(al)) === k)) {
    return xaRevPrepend(acc, tail(al));
  } else {
    return xaAirRaAlistDelInt(k, tail(al), cons(head(al), acc));
  }
}

/** Converts a small `(vid . pos)` association list into a map once local open runs exceed 16. */
export function xaAirRaLmAlistToMap(al: unknown, m: unknown): unknown {
  if ((al === null)) {
    return m;
  } else {
    return xaAirRaLmAlistToMap(tail(al), mapPut(m, head(head(al)), tail(head(al))));
  }
}

/** Looks up `vid` in hybrid block-local map `lm` (nil, small assoc list, or map). */
export function xaAirRaLmGet(lm: unknown, vid: unknown): unknown {
  if ((lm === null)) {
    return null;
  } else if (pairp(lm)) {
    return xaAirRaAlistGetInt(vid, lm);
  } else {
    return lm.get(vid);
  }
}

/** Inserts absent `vid -> pos` into hybrid block-local map `lm` (promoting to map past 16 entries). */
export function xaAirRaLmPut(lm: unknown, nlm: unknown, vid: unknown, pos: unknown): unknown {
  if (((lm === null) || pairp(lm))) {
    if ((nlm < 16n)) {
      return cons(cons(vid, pos), lm);
    } else {
      return mapPut(xaAirRaLmAlistToMap(lm, new Map()), vid, pos);
    }
  } else {
    return mapPut(lm, vid, pos);
  }
}

/** Deletes `vid` from hybrid block-local map `lm`. */
export function xaAirRaLmDel(lm: unknown, vid: unknown): unknown {
  if ((lm === null)) {
    return null;
  } else if (pairp(lm)) {
    return xaAirRaAlistDelInt(vid, lm, null);
  } else {
    return mapDel(lm, vid);
  }
}

/** Collects the vreg keys of the association-list form `al` of a hybrid block-local map onto `acc`. */
export function xaAirRaLmKeysAl(al: unknown, acc: unknown): unknown {
  if ((al === null)) {
    return acc;
  } else {
    return xaAirRaLmKeysAl(tail(al), cons(head(head(al)), acc));
  }
}

/** Returns all keys currently held in hybrid block-local map `lm`. */
export function xaAirRaLmKeys(lm: unknown): unknown {
  if ((lm === null)) {
    return null;
  } else if (pairp(lm)) {
    return xaAirRaLmKeysAl(lm, null);
  } else {
    return mapKeys(lm);
  }
}

/**
 * Backward walk over one block, closing defs before opening uses at each instruction. Keep both
 * operand cursors to load each MIR instruction once. `i` counts instructions not yet loaded.
 */
// local
function xaAirRaRnglInsts(minsts: readonly unknown[], i: bigint, defs: unknown, uses: unknown, ipos: bigint, rng: unknown, lm: unknown, nlm: unknown, lout: unknown): unknown {
  if (pairp(defs)) {
    const d = head(defs);
    const vid = al_vec_ref(d, 1n);
    const p = (al_eq(al_vec_ref(d, 2n), sym("early")) ? ipos : al_wrap((ipos + 1n)));
    const h = ((nlm === 0n) ? null : xaAirRaLmGet(lm, vid));
    if ((h === null)) {
      return xaAirRaRnglInsts(minsts, i, tail(defs), uses, ipos, xaAirRaRngClose(vid, p, p, rng), lm, nlm, lout);
    } else {
      return xaAirRaRnglInsts(minsts, i, tail(defs), uses, ipos, rng, xaAirRaLmDel(lm, vid), al_wrap((nlm - 1n)), cons(cons(vid, cons(p, h)), lout));
    }
  } else if (pairp(uses)) {
    const vid = al_vec_ref(head(uses), 1n);
    if (((nlm > 0n) && (!(xaAirRaLmGet(lm, vid) === null)))) {
      return xaAirRaRnglInsts(minsts, i, null, tail(uses), ipos, rng, lm, nlm, lout);
    } else {
      const ent = rng.get(vid);
      if (((!(ent === null)) && al_truthy(al_vec_ref(ent, 0n)))) {
        return xaAirRaRnglInsts(minsts, i, null, tail(uses), ipos, rng, lm, nlm, lout);
      } else {
        return xaAirRaRnglInsts(minsts, i, null, tail(uses), ipos, rng, xaAirRaLmPut(lm, nlm, vid, ipos), al_wrap((nlm + 1n)), lout);
      }
    }
  } else if ((i <= 0n)) {
    return [rng, lm, nlm, lout];
  } else {
    const j = al_wrap((i - 1n));
    const mi = al_vec_ref(minsts, j);
    return xaAirRaRnglInsts(minsts, j, al_vec_ref(mi, 2n), al_vec_ref(mi, 1n), al_wrap((ipos - 2n)), rng, lm, nlm, lout);
  }
}

/**
 * Closes the runs of the block parameters `ps` at block start `bs` (a never-sighted one covers [bs, bs+1]); returns
 * `(vec rng lm nlm lout)`.
 */
export function xaAirRaRnglParams(ps: unknown, bs: unknown, rng: unknown, lm: unknown, nlm: unknown, lout: unknown): unknown {
  if ((ps === null)) {
    return [rng, lm, nlm, lout];
  } else {
    const v = head(ps);
    const h = ((nlm === 0n) ? null : xaAirRaLmGet(lm, v));
    if ((h === null)) {
      return xaAirRaRnglParams(tail(ps), bs, xaAirRaRngClose(v, bs, al_wrap((bs + 1n)), rng), lm, nlm, lout);
    } else {
      return xaAirRaRnglParams(tail(ps), bs, rng, xaAirRaLmDel(lm, v), al_wrap((nlm - 1n)), cons(cons(v, cons(bs, h)), lout));
    }
  }
}

/** Moves the local run of `vid` opened at `h` into `rng` (it continues into the previous block). */
export function xaAirRaRnglTransfer(vid: unknown, h: unknown, rng: unknown): unknown {
  const ent = rng.get(vid);
  if ((ent === null)) {
    return mapPut(rng, vid, [true, h, null, h]);
  } else {
    return mapPut(rng, vid, [true, h, al_vec_ref(ent, 2n), xaAirRaMax2(h, al_vec_ref(ent, 3n))]);
  }
}

/**
 * Closes at `bs` the runs of the live-in vregs `a` that are not live out of the previous block (local runs emit a
 * segment; parameters are already closed); returns `(vec rng lout nloc)`, `nloc` counting the local runs closed.
 */
export function xaAirRaRnglCloseIns(a: unknown, bs: unknown, params: unknown, rng: unknown, lm: unknown, lout: unknown, nloc: unknown): unknown {
  if ((a === null)) {
    return [rng, lout, nloc];
  } else {
    const v = head(a);
    const h = ((lm === null) ? null : xaAirRaLmGet(lm, v));
    if ((!(h === null))) {
      return xaAirRaRnglCloseIns(tail(a), bs, params, rng, lm, cons(cons(v, cons(bs, h)), lout), al_wrap((nloc + 1n)));
    } else if (((!(params === null)) && al_truthy(xaAirRaMemqInt(v, params)))) {
      return xaAirRaRnglCloseIns(tail(a), bs, params, rng, lm, lout, nloc);
    } else {
      return xaAirRaRnglCloseIns(tail(a), bs, params, xaAirRaRngClose(v, bs, bs, rng), lm, lout, nloc);
    }
  }
}

/** Opens runs for every vreg of `vids` at `hi`. */
export function xaAirRaRngOpenVids(vids: unknown, hi: unknown, rng: unknown): unknown {
  if ((vids === null)) {
    return rng;
  } else {
    return xaAirRaRngOpenVids(tail(vids), hi, xaAirRaRngOpen(head(vids), hi, rng));
  }
}

/** Fast-path block boundary when `lm` is empty and the block has no parameters (zero `lm` or `params` checks). */
export function xaAirRaRnglBoundaryFast(a: unknown, b: unknown, bs: unknown, hi: unknown, rng: unknown): unknown {
  if ((a === null)) {
    return xaAirRaRngOpenVids(b, hi, rng);
  } else if ((b === null)) {
    return xaAirRaRnglCloseInsFast(a, bs, rng);
  } else if ((head(a) === head(b))) {
    return xaAirRaRnglBoundaryFast(tail(a), tail(b), bs, hi, rng);
  } else if ((head(a) < head(b))) {
    return xaAirRaRnglBoundaryFast(tail(a), b, bs, hi, xaAirRaRngClose(head(a), bs, bs, rng));
  } else {
    return xaAirRaRnglBoundaryFast(a, tail(b), bs, hi, xaAirRaRngOpen(head(b), hi, rng));
  }
}

/** Fast-path close of live-in vregs `a` at `bs` when `lm` and `params` are both empty. */
export function xaAirRaRnglCloseInsFast(a: unknown, bs: unknown, rng: unknown): unknown {
  if ((a === null)) {
    return rng;
  } else {
    return xaAirRaRnglCloseInsFast(tail(a), bs, xaAirRaRngClose(head(a), bs, bs, rng));
  }
}

/**
 * Block boundary at `bs`: merges the sorted live-in set `a` of the block starting there (local runs `lm`) with the
 * sorted live-out set `b` of the block before it (ending at `hi` + 1). A run in both stays open (a local one moves into
 * `rng`), one only live-in closes at `bs`, a vreg only live-out opens a run at `hi`. Returns `(vec rng lout nloc)`.
 */
export function xaAirRaRnglBoundary(a: unknown, b: unknown, bs: unknown, hi: unknown, params: unknown, rng: unknown, lm: unknown, lout: unknown, nloc: unknown): unknown {
  if ((a === null)) {
    return [xaAirRaRngOpenVids(b, hi, rng), lout, nloc];
  } else if ((b === null)) {
    return xaAirRaRnglCloseIns(a, bs, params, rng, lm, lout, nloc);
  } else if ((head(a) === head(b))) {
    const v = head(a);
    const h = ((lm === null) ? null : xaAirRaLmGet(lm, v));
    if ((!(h === null))) {
      return xaAirRaRnglBoundary(tail(a), tail(b), bs, hi, params, xaAirRaRnglTransfer(v, h, rng), lm, lout, al_wrap((nloc + 1n)));
    } else if (((!(params === null)) && al_truthy(xaAirRaMemqInt(v, params)))) {
      return xaAirRaRnglBoundary(tail(a), tail(b), bs, hi, params, xaAirRaRngOpen(v, hi, rng), lm, lout, nloc);
    } else {
      return xaAirRaRnglBoundary(tail(a), tail(b), bs, hi, params, rng, lm, lout, nloc);
    }
  } else if ((head(a) < head(b))) {
    const v = head(a);
    const h = ((lm === null) ? null : xaAirRaLmGet(lm, v));
    if ((!(h === null))) {
      return xaAirRaRnglBoundary(tail(a), b, bs, hi, params, rng, lm, cons(cons(v, cons(bs, h)), lout), al_wrap((nloc + 1n)));
    } else if (((!(params === null)) && al_truthy(xaAirRaMemqInt(v, params)))) {
      return xaAirRaRnglBoundary(tail(a), b, bs, hi, params, rng, lm, lout, nloc);
    } else {
      return xaAirRaRnglBoundary(tail(a), b, bs, hi, params, xaAirRaRngClose(v, bs, bs, rng), lm, lout, nloc);
    }
  } else {
    return xaAirRaRnglBoundary(a, tail(b), bs, hi, params, xaAirRaRngOpen(head(b), hi, rng), lm, lout, nloc);
  }
}

/**
 * Local runs of `ks` (keys of `lm`) not in the sorted live-in set `ins` (only with inconsistent liveness): they stay
 * open into the previous block (moved into `rng`), or close at position 0 after the entry block (`entry-p`, segments).
 */
export function xaAirRaRnglLeftovers(ks: unknown, ins: unknown, lm: unknown, entryP: unknown, rng: unknown, lout: unknown): unknown {
  if ((ks === null)) {
    return cons(rng, lout);
  } else if (al_truthy(xaAirRaMemqInt(head(ks), ins))) {
    return xaAirRaRnglLeftovers(tail(ks), ins, lm, entryP, rng, lout);
  } else if (al_truthy(entryP)) {
    return xaAirRaRnglLeftovers(tail(ks), ins, lm, entryP, rng, cons(cons(head(ks), cons(0n, xaAirRaLmGet(lm, head(ks)))), lout));
  } else {
    return xaAirRaRnglLeftovers(tail(ks), ins, lm, entryP, xaAirRaRnglTransfer(head(ks), xaAirRaLmGet(lm, head(ks)), rng), lout);
  }
}

/**
 * Walks `rord`, the reversed linear block order (instructions, parameters, then the boundary with the block before),
 * threading the range map `rng` and the local segments `lout`; returns `(rng . lout)`.
 */
export function xaAirRaRngBlks(rord: unknown, blks: unknown, liveIn: unknown, liveOut: unknown, blkSpans: unknown, rng: unknown, lout: unknown): unknown {
  if ((rord === null)) {
    return cons(rng, lout);
  } else {
    const bid = head(rord);
    const bs = head(blkSpans.get(bid));
    const blk = al_vec_ref(blks, bid);
    const minsts = al_vec_ref(blk, 4n);
    const n = al_len(minsts);
    const params = al_vec_ref(blk, 3n);
    const r1 = (
      (n === 0n)
        ? [rng, null, 0n, lout]
        : xaAirRaRnglInsts(minsts, n, null, null, al_wrap((bs + al_wrap((2n * al_wrap((n + 1n)))))), rng, null, 0n, lout)
    );
    const r2 = (
      (params === null)
        ? r1
        : xaAirRaRnglParams(params, bs, al_vec_ref(r1, 0n), al_vec_ref(r1, 1n), al_vec_ref(r1, 2n), al_vec_ref(r1, 3n))
    );
    const rng2 = al_vec_ref(r2, 0n);
    const lm = al_vec_ref(r2, 1n);
    const nlm = al_vec_ref(r2, 2n);
    const lout2 = al_vec_ref(r2, 3n);
    const ins = al_vec_ref(liveIn, bid);
    const nxt = tail(rord);
    if (((nlm === 0n) && (params === null))) {
      const rng3 = (
        (nxt === null)
          ? xaAirRaRnglCloseInsFast(ins, bs, rng2)
          : xaAirRaRnglBoundaryFast(ins, al_vec_ref(liveOut, head(nxt)), bs, al_wrap((bs - 1n)), rng2)
      );
      return xaAirRaRngBlks(nxt, blks, liveIn, liveOut, blkSpans, rng3, lout2);
    } else {
      const r3 = (
        (nxt === null)
          ? xaAirRaRnglCloseIns(ins, bs, params, rng2, lm, lout2, 0n)
          : xaAirRaRnglBoundary(ins, al_vec_ref(liveOut, head(nxt)), bs, al_wrap((bs - 1n)), params, rng2, lm, lout2, 0n)
      );
      const r4 = (
        (al_vec_ref(r3, 2n) < nlm)
          ? xaAirRaRnglLeftovers(xaAirRaLmKeys(lm), ins, lm, al_bool((nxt === null)), al_vec_ref(r3, 0n), al_vec_ref(r3, 1n))
          : cons(al_vec_ref(r3, 0n), al_vec_ref(r3, 1n))
      );
      return xaAirRaRngBlks(nxt, blks, liveIn, liveOut, blkSpans, head(r4), tail(r4));
    }
  }
}

/**
 * Live ranges of a multi-block function (see the section comment): `(rng . segs)`, the range map of the runs crossing
 * a block boundary and the block-local segments `(vid lo . hi)` sorted by vid (ascending positions per vid).
 */
export function xaAirRaRngBuild(rord: unknown, blks: unknown, liveIn: unknown, liveOut: unknown, blkSpans: unknown): unknown {
  const b0 = head(rord);
  const r = xaAirRaRngBlks(rord, blks, liveIn, liveOut, blkSpans, xaAirRaRngOpenVids(al_vec_ref(liveOut, b0), al_wrap((tail(blkSpans.get(b0)) - 1n)), new Map()), null);
  return cons(head(r), xaAirRaSortCar(tail(r)));
}

/** Union of two ascending range lists, merging overlapping or adjacent (hi + 1 >= lo) ranges. */
export function xaAirRaRngUnion(a: unknown, b: unknown, acc: unknown): unknown {
  if (((a === null) && (b === null))) {
    return reverse(acc);
  } else {
    const takeA = (al_bool((b === null)) || (pairp(a) && al_bool((head(head(a)) <= head(head(b))))));
    const r = (al_truthy(takeA) ? head(a) : head(b));
    return xaAirRaRngUnion((al_truthy(takeA) ? tail(a) : a), (al_truthy(takeA) ? b : tail(b)), (
      (pairp(acc) && (al_wrap((tail(head(acc)) + 1n)) >= head(r)))
        ? cons(cons(head(head(acc)), xaAirRaMax2(tail(head(acc)), tail(r))), tail(acc))
        : cons(r, acc)
    ));
  }
}

/** The leading local segments of `vid` in `segs` as an ascending range list (in reverse in `acc` until done). */
export function xaAirRaLsegTake(segs: unknown, vid: unknown, acc: unknown): unknown {
  if ((pairp(segs) && (head(head(segs)) === vid))) {
    return xaAirRaLsegTake(tail(segs), vid, cons(tail(head(segs)), acc));
  } else {
    return reverse(acc);
  }
}

/** Largest end of the ranges `rs`, at least `m`. */
export function xaAirRaRangesMaxHi(rs: unknown, m: unknown): unknown {
  if ((rs === null)) {
    return m;
  } else {
    return xaAirRaRangesMaxHi(tail(rs), xaAirRaMax2(m, tail(head(rs))));
  }
}

/**
 * Ranges and last position `(rs . emax)` of a vreg from its range map entry `rent` (or nil) and its block-local
 * segments `locs` (an ascending range list, or nil).
 */
export function xaAirRaRngJoin(rent: unknown, locs: unknown): unknown {
  if ((locs === null)) {
    if ((rent === null)) {
      return null;
    } else {
      return cons(xaAirRaRngFinal(rent), al_vec_ref(rent, 3n));
    }
  } else if ((rent === null)) {
    if ((tail(locs) === null)) {
      return cons(locs, tail(head(locs)));
    } else {
      const u = xaAirRaRngUnion(locs, null, null);
      return cons(u, xaAirRaRangesMaxHi(u, -1n));
    }
  } else {
    return cons(
      xaAirRaRngUnion(xaAirRaRngFinal(rent), locs, null),
      xaAirRaRangesMaxHi(locs, al_vec_ref(rent, 3n))
    );
  }
}

/** Final ascending ranges of a range map entry (a still-open run closes at position 0). */
export function xaAirRaRngFinal(ent: unknown): unknown {
  if (al_truthy(al_vec_ref(ent, 0n))) {
    return xaAirRaRngAdd(0n, al_vec_ref(ent, 1n), al_vec_ref(ent, 2n));
  } else {
    return al_vec_ref(ent, 2n);
  }
}

/** True when some range of `rs` holds position `p` strictly inside it (the vreg is live across an instruction at `p`). */
export function xaAirRaRangesAcrossP(rs: unknown, p: unknown): unknown {
  if ((rs === null)) {
    return null;
  } else if ((head(head(rs)) >= p)) {
    return null;
  } else if ((tail(head(rs)) > p)) {
    return true;
  } else {
    return xaAirRaRangesAcrossP(tail(rs), p);
  }
}

/** Initializes zero counts for both ends of every candidate copy in `ds` so `cc-count-list` uses one lookup per def. */
export function xaAirRaCcWant(ds: unknown, cand: unknown, m: unknown): unknown {
  if ((ds === null)) {
    return m;
  } else {
    return xaAirRaCcWant(tail(ds), cand, mapPut(mapPut(m, head(ds), 0n), cand.get(head(ds)), 0n));
  }
}

/** Definition counts of the tracked vregs (pre-seeded to 0 in `cnt`) among the defined vregs `dlist`. */
export function xaAirRaCcCountList(dlist: unknown, cnt: unknown): unknown {
  if ((dlist === null)) {
    return cnt;
  } else {
    const v = head(dlist);
    const c = cnt.get(v);
    return xaAirRaCcCountList(tail(dlist), ((c === null) ? cnt : mapPut(cnt, v, al_wrap((c + 1n)))));
  }
}

/** Definition count of tracked vreg `v` in `cnt`, a map or a dense i64-vec (-1 for an untracked id); nil if untracked. */
export function xaAirRaCcCnt(cnt: unknown, v: unknown): unknown {
  if (Array.isArray(cnt)) {
    const c = al_vec_ref(cnt, v);
    if ((c < 0n)) {
      return null;
    } else {
      return c;
    }
  } else {
    return cnt.get(v);
  }
}

/** True when candidate `d` is a qualifying pure copy: it and its source are each defined exactly once. */
export function xaAirRaCcValidP(d: unknown, cand: unknown, cnt: unknown): unknown {
  const u = cand.get(d);
  return (
    al_bool((!(u === null))) &&
    (al_equal(xaAirRaCcCnt(cnt, d), 1n) && al_equal(xaAirRaCcCnt(cnt, u), 1n))
  );
}

/**
 * Class root of qualifying copy `v`: follows copy sources while they qualify, at most `k` hops (the checker's
 * xa-air-ra-chk-cc-follow bound); nil when the chain is longer, which leaves the copy a class of its own.
 */
export function xaAirRaCcFollow(v: unknown, cand: unknown, cnt: unknown, k: unknown): unknown {
  if ((!(al_truthy(xaAirRaCcValidP(v, cand, cnt))))) {
    return v;
  } else if ((k <= 0n)) {
    return null;
  } else {
    return xaAirRaCcFollow(cand.get(v), cand, cnt, al_wrap((k - 1n)));
  }
}

/**
 * Prepends root events `(d . root)` for the qualifying copies among `ds` (copies whose root lies more than 64 hops away
 * get none).
 */
export function xaAirRaCcRootsLoop(ds: unknown, cand: unknown, cnt: unknown, acc: unknown): unknown {
  if ((ds === null)) {
    return acc;
  } else if (al_truthy(xaAirRaCcValidP(head(ds), cand, cnt))) {
    const r = xaAirRaCcFollow(head(ds), cand, cnt, 64n);
    return xaAirRaCcRootsLoop(tail(ds), cand, cnt, ((r === null) ? acc : cons(cons(head(ds), r), acc)));
  } else {
    return xaAirRaCcRootsLoop(tail(ds), cand, cnt, acc);
  }
}

/**
 * True when every candidate copy def of `ds` and its source (`cand`) is a fixnum vreg id in `0..n-1`, so the
 * definition counts fit a dense vector.
 */
export function xaAirRaCcdOkP(ds: unknown, cand: unknown, n: unknown): unknown {
  if ((ds === null)) {
    return true;
  } else {
    const d = head(ds);
    const u = cand.get(head(ds));
    if ((numberp(d) && (d >= 0n) && (d < n) && numberp(u) && (u >= 0n) && (u < n))) {
      return xaAirRaCcdOkP(tail(ds), cand, n);
    } else {
      return null;
    }
  }
}

/** Dense xa-air-ra-cc-want: seeds the counts of both ends of every candidate copy of `ds` to 0 (untracked ids hold -1). */
// local
/** @unique cnt: !i64-vec, -> !i64-vec */
function xaAirRaCcdWant(ds: unknown, cand: unknown, cnt: bigint[]): bigint[] {
  if ((ds === null)) {
    return cnt;
  } else {
    return xaAirRaCcdWant(tail(ds), cand, i64VecSet(i64VecSet(cnt, head(ds), 0n), cand.get(head(ds)), 0n));
  }
}

/** Dense xa-air-ra-cc-count-list: counts the definitions in `dlist` of the tracked vreg ids below `n`, in place. */
// local
/** @unique cnt: !i64-vec, -> !i64-vec */
function xaAirRaCcdCount(dlist: unknown, n: unknown, cnt: bigint[]): bigint[] {
  if ((dlist === null)) {
    return cnt;
  } else {
    const v = head(dlist);
    if ((numberp(v) && (v >= 0n) && (v < n) && (al_vec_ref(cnt, v) >= 0n))) {
      return xaAirRaCcdCount(tail(dlist), n, i64VecSet(cnt, v, al_wrap((al_vec_ref(cnt, v) + 1n))));
    } else {
      return xaAirRaCcdCount(tail(dlist), n, cnt);
    }
  }
}

/** Materializes only the single-definition copy links. Subsequent walks need no map lookups or count checks. */
// local
/** @unique links: !i64-vec, -> !i64-vec */
function xaAirRaCcdLinks(ds: unknown, cand: unknown, cnt: bigint[], links: bigint[]): bigint[] {
  if ((ds === null)) {
    return links;
  } else {
    const d = head(ds);
    const u = cand.get(d);
    return xaAirRaCcdLinks(tail(ds), cand, cnt, (((al_vec_ref(cnt, d) === 1n) && (al_vec_ref(cnt, u) === 1n)) ? i64VecSet(links, d, u) : links));
  }
}

/** Same 64-hop cutoff as the checker, including cycles and exactly-64-hop paths to a terminal root. */
// local
function xaAirRaCcdFollow(v: bigint, links: bigint[], k: bigint): bigint {
  const u = al_vec_ref(links, v);
  if ((u < 0n)) {
    return v;
  } else if ((k <= 0n)) {
    return -1n;
  } else {
    return xaAirRaCcdFollow(u, links, al_wrap((k - 1n)));
  }
}

/** Looks up qualifying copy roots in the dense link table; emits events in the same order as the sparse walk. */
// local
function xaAirRaCcdRoots(ds: unknown, links: bigint[], acc: unknown): unknown {
  if ((ds === null)) {
    return acc;
  } else {
    const d = head(ds);
    const u = al_vec_ref(links, d);
    const r = ((u < 0n) ? -1n : xaAirRaCcdFollow(u, links, 63n));
    return xaAirRaCcdRoots(tail(ds), links, ((r < 0n) ? acc : cons(cons(d, r), acc)));
  }
}

/**
 * Copy-class roots as vid-sorted `(vid . root)` events from the candidate copies `cand` (`d -> u`: a copy op with one
 * def and one use, collected by the interval walk with their defs in `cand-l`). Use dense tables only for in-range IDs
 * and sufficiently many candidates to amortize initialization; preserve the sparse walk for all other cases.
 */
export function xaAirRaCcRoots(cand: unknown, candL: unknown, dlist: unknown, n: unknown): unknown {
  if ((candL === null)) {
    return null;
  } else {
    return xaAirRaSortCar((
      ((n <= 4000n) && al_truthy(xaAirRaCcdOkP(candL, cand, n)))
        ? (() => {
          const cnt = xaAirRaCcdCount(dlist, n, xaAirRaCcdWant(candL, cand, new Array(al_idx(n)).fill(-1n)));
          if (pairp(tail(tail(tail(tail(candL)))))) {
            return xaAirRaCcdRoots(candL, xaAirRaCcdLinks(candL, cand, cnt, new Array(al_idx(n)).fill(-1n)), null);
          } else {
            return xaAirRaCcRootsLoop(candL, cand, cnt, null);
          }
        })()
        : xaAirRaCcRootsLoop(candL, cand, xaAirRaCcCountList(dlist, xaAirRaCcWant(candL, cand, new Map())), null)
    ));
  }
}

/** Next sparse-table level from `v`: `w[i] = v[i] | v[i + half]` for i in [0, n - half). */
export function xaAirRaStLevel(v: unknown, half: unknown, i: unknown, n: unknown, acc: unknown): unknown {
  if ((al_wrap((i + half)) >= n)) {
    return xaAirListToVec(reverse(acc));
  } else {
    return xaAirRaStLevel(v, half, al_wrap((i + 1n)), n, cons((al_vec_ref(v, i) | al_vec_ref(v, al_wrap((i + half)))), acc));
  }
}

/** Remaining levels from `prev` (level j-1, `half` = 2^(j-1)) while the next one is non-empty. */
export function xaAirRaStBuildLoop(prev: unknown, half: unknown, acc: unknown): unknown {
  if ((half >= al_len(prev))) {
    return reverse(acc);
  } else {
    const w = xaAirRaStLevel(prev, half, 0n, al_len(prev), null);
    return xaAirRaStBuildLoop(w, al_wrap((half * 2n)), cons(w, acc));
  }
}

/** Range-OR sparse table of fixnum vector `v`: a vector of levels, level j holding the OR of each window of 2^j elements. */
export function xaAirRaStBuild(v: unknown): unknown {
  return xaAirListToVec(xaAirRaStBuildLoop(v, 1n, [v]));
}

/** floor(log2 n) for n >= 1. */
export function xaAirRaIlog2(n: unknown, acc: unknown): unknown {
  if ((n <= 1n)) {
    return acc;
  } else {
    return xaAirRaIlog2((n >> 1n), al_wrap((acc + 1n)));
  }
}

/**
 * OR of the table's base elements [lo, hi) (lo < hi) from two overlapping power-of-two windows,
 * fast-pathing lengths 1 and 2 without computing ilog2.
 */
export function xaAirRaStQuery(st: unknown, lo: unknown, hi: unknown): unknown {
  const d = al_wrap((hi - lo));
  if ((d === 1n)) {
    return al_vec_ref(al_vec_ref(st, 0n), lo);
  } else if ((d === 2n)) {
    const lv0 = al_vec_ref(st, 0n);
    return (al_vec_ref(lv0, lo) | al_vec_ref(lv0, al_wrap((lo + 1n))));
  } else {
    const j = xaAirRaIlog2(d, 0n);
    const lv = al_vec_ref(st, j);
    return (al_vec_ref(lv, lo) | al_vec_ref(lv, al_wrap((hi - al_wrap((1n << (j & 63n)))))));
  }
}

/** Packs kind bits (low 4 bits) and clobber register mask (bits 4..) per interesting position into one 61-bit fixnum. */
export function xaAirRaXqPackedVals(ipv: unknown, kv: unknown, k: unknown, n: unknown, cspV: unknown, posMask: unknown, caller: unknown, acc: unknown): unknown {
  if ((k >= n)) {
    return xaAirListToVec(reverse(acc));
  } else {
    const p = al_vec_ref(ipv, k);
    const m0 = (al_truthy(xaAirRaVecHasP(cspV, p)) ? caller : 0n);
    const pm = ((posMask === null) ? null : posMask.get(p));
    const mk = ((pm === null) ? m0 : (m0 | pm));
    return xaAirRaXqPackedVals(ipv, kv, al_wrap((k + 1n)), n, cspV, posMask, caller, cons((al_wrap((mk << 4n)) | al_vec_ref(kv, k)), acc));
  }
}

/**
 * Clobber masks of the interesting positions `ipv[k..n)`: every caller-saved register at a call or default safepoint
 * (`csp-v`), plus the registers explicitly clobbered there (`pos-mask`, nil when none).
 */
export function xaAirRaXqPosMasks(ipv: unknown, k: unknown, n: unknown, cspV: unknown, posMask: unknown, caller: unknown, acc: unknown): unknown {
  if ((k >= n)) {
    return xaAirListToVec(reverse(acc));
  } else {
    const p = al_vec_ref(ipv, k);
    const m0 = (al_truthy(xaAirRaVecHasP(cspV, p)) ? caller : 0n);
    const pm = ((posMask === null) ? null : posMask.get(p));
    return xaAirRaXqPosMasks(ipv, al_wrap((k + 1n)), n, cspV, posMask, caller, cons(((pm === null) ? m0 : (m0 | pm)), acc));
  }
}

/**
 * Fills the next-position table in place for positions `p..maxp`: `nv[p]` is the index of the first interesting
 * position of `ipv` above `p`.
 */
// local
/** @unique nv: !i64-vec, -> !i64-vec */
function xaAirRaXqNextFill(nv: bigint[], ipv: unknown, n: unknown, k: unknown, p: unknown, maxp: unknown): bigint[] {
  if ((p > maxp)) {
    return nv;
  } else if (((k < n) && (al_vec_ref(ipv, k) <= p))) {
    return xaAirRaXqNextFill(nv, ipv, n, al_wrap((k + 1n)), p, maxp);
  } else {
    return xaAirRaXqNextFill(i64VecSet(nv, p, k), ipv, n, k, al_wrap((p + 1n)), maxp);
  }
}

/**
 * Compact crossing context `(vec ipv n table-a table-b nil next-v)`, `next-v` an i64-vec: when the target has <= 56
 * numbered registers (both x86-64 and AArch64), packs `(mask << 4) | kind` into one sparse table (`table-b = nil`) to
 * halve build/query work.
 */
export function xaAirRaXqContext(xpc: unknown, clobMap: unknown, target: unknown, maxp: unknown): unknown {
  const ipv = al_vec_ref(xpc, 0n);
  const kv = al_vec_ref(xpc, 1n);
  const n = al_len(ipv);
  const expM = al_vec_ref(clobMap, 2n);
  const posMask = (
    (al_len(expM) === 0n)
      ? null
      : xaAirRaLxPosMasks(mapKeys(expM), expM, xaAirRaTgtRegIdxMap(target), new Map())
  );
  const cspV = al_vec_ref(clobMap, 1n);
  const caller = xaAirRaTgtCallerMask(target);
  const nextV = xaAirRaXqNextFill(new Array(al_idx(((maxp < 0n) ? 0n : al_wrap((maxp + 1n))))).fill(0n), ipv, n, 0n, 0n, maxp);
  if ((al_len(xaAirRaTgtRegNames(target)) <= 56n)) {
    return [
      ipv,
      n,
      xaAirRaStBuild(xaAirRaXqPackedVals(ipv, kv, 0n, n, cspV, posMask, caller, null)),
      null,
      null,
      nextV
    ];
  } else {
    return [
      ipv,
      n,
      xaAirRaStBuild(kv),
      xaAirRaStBuild(xaAirRaXqPosMasks(ipv, 0n, n, cspV, posMask, caller, null)),
      null,
      nextV
    ];
  }
}

/** Queries the packed `(mask << 4) | kind` sparse table over ascending live ranges, accumulating OR in `acc`. */
export function xaAirRaXqRangesPacked(rs: unknown, nv: unknown, pt: unknown, acc: unknown): unknown {
  if ((rs === null)) {
    if ((acc === 0n)) {
      return null;
    } else {
      return cons((acc & 15n), (acc >> 4n));
    }
  } else {
    const r0 = head(rs);
    const lo = head(r0);
    const hi = tail(r0);
    if ((al_wrap((hi - lo)) < 2n)) {
      return xaAirRaXqRangesPacked(tail(rs), nv, pt, acc);
    } else {
      const k0 = al_vec_ref(nv, lo);
      const k1 = al_vec_ref(nv, al_wrap((hi - 1n)));
      return xaAirRaXqRangesPacked(tail(rs), nv, pt, ((k0 < k1) ? (acc | xaAirRaStQuery(pt, k0, k1)) : acc));
    }
  }
}

/**
 * Queries the kinds and clobber mask strictly inside the live ranges; returns `(bits . mask)` or nil.
 * When `mt` is nil, `kt` is a single packed `(mask << 4) | kind` sparse table.
 */
export function xaAirRaXqRanges(rs: unknown, nv: unknown, kt: unknown, mt: unknown, bits: unknown, mask: unknown): unknown {
  if ((mt === null)) {
    if ((pairp(rs) && (tail(rs) === null))) {
      const r0 = head(rs);
      const lo = head(r0);
      const hi = tail(r0);
      if ((al_wrap((hi - lo)) < 2n)) {
        return null;
      } else {
        const k0 = al_vec_ref(nv, lo);
        const k1 = al_vec_ref(nv, al_wrap((hi - 1n)));
        if ((k0 < k1)) {
          const pv = xaAirRaStQuery(kt, k0, k1);
          if ((pv === 0n)) {
            return null;
          } else {
            return cons((pv & 15n), (pv >> 4n));
          }
        } else {
          return null;
        }
      }
    } else {
      return xaAirRaXqRangesPacked(rs, nv, kt, 0n);
    }
  } else if ((rs === null)) {
    if ((bits === 0n)) {
      return null;
    } else {
      return cons(bits, mask);
    }
  } else {
    const lo = head(head(rs));
    const hi = tail(head(rs));
    if ((al_wrap((hi - lo)) < 2n)) {
      return xaAirRaXqRanges(tail(rs), nv, kt, mt, bits, mask);
    } else {
      const k0 = al_vec_ref(nv, lo);
      const k1 = al_vec_ref(nv, al_wrap((hi - 1n)));
      if ((k0 < k1)) {
        return xaAirRaXqRanges(tail(rs), nv, kt, mt, (bits | xaAirRaStQuery(kt, k0, k1)), (mask | xaAirRaStQuery(mt, k0, k1)));
      } else {
        return xaAirRaXqRanges(tail(rs), nv, kt, mt, bits, mask);
      }
    }
  }
}

/** Cold-safepoint positions of the sorted vector `cv` strictly inside the ascending ranges `rs`, ascending. */
export function xaAirRaXqCsps(rs: unknown, cv: unknown, acc: unknown): unknown {
  if ((rs === null)) {
    return reverse(acc);
  } else {
    return xaAirRaXqCsps(tail(rs), cv, xaAirRaXqCspsScan(cv, xaAirRaVecFirstGt(cv, head(head(rs)), 0n, al_len(cv)), tail(head(rs)), acc));
  }
}

/** Prepends the positions `cv[k..]` below `hi`. */
export function xaAirRaXqCspsScan(cv: unknown, k: unknown, hi: unknown, acc: unknown): unknown {
  if (((k >= al_len(cv)) || (al_vec_ref(cv, k) >= hi))) {
    return acc;
  } else {
    return xaAirRaXqCspsScan(cv, al_wrap((k + 1n)), hi, cons(al_vec_ref(cv, k), acc));
  }
}

/** True when the interval is live across some call, safepoint or clobbering instruction (compact, list or span form). */
export function xaAirRaIvCrossesAnyP(iv: unknown): unknown {
  return al_bool((!(xaAirRaIvXp(iv) === null)));
}

/**
 * Folds vid-sorted hint events into a map `vid -> hint` (`kind`: 'first, 'tied, 'uniq or 'segs; the fallback for vregs
 * whose ids are not their indices).
 */
export function xaAirRaEvToMap(evs: unknown, kind: unknown, m: unknown): unknown {
  if ((evs === null)) {
    return m;
  } else {
    const vid = head(head(evs));
    const v = (al_eq(kind, sym("tied")) ? xaAirRaEvTied(evs, vid, null) : (al_eq(kind, sym("uniq")) ? xaAirRaEvUniq(evs, vid, null) : (al_eq(kind, sym("segs")) ? xaAirRaLsegTake(evs, vid, null) : xaAirRaEvFirst(evs, vid))));
    return xaAirRaEvToMap(xaAirRaEvDropEq(evs, vid), kind, ((v === null) ? m : mapPut(m, vid, v)));
  }
}

/**
 * Materializes the final list of interval records with hole-aware safepoint/call crossing flags and crossed positions
 * (compact form with a clobber mask when `xq-mode` is set: `xq` the compact context, or nil without interesting
 * positions; such records also carry the secondary tie in slot 17). The fixed/tied/edge-copy/copy-root/secondary-tie
 * hints `fe te ie oe ce t2e` and the local range segments `le` are vid-sorted event lists zipped in vreg order while
 * `zip-p` (returning 'restart at the first vreg whose id is not its index), else maps of the folded hints.
 */
// local
function xaAirRaIvBuildListLoop(vregs: readonly unknown[], i: bigint, n: bigint, spans: unknown, arenaM: unknown, mustSpillM: unknown, xpc: unknown, rng: unknown, hasArena: unknown, hasMs: unknown, xqMode: unknown, xq: unknown, zipP: unknown, fe: unknown, te: unknown, ie: unknown, oe: unknown, ce: unknown, le: unknown, t2e: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return reverse(acc);
  } else {
    const vr = al_vec_ref(vregs, i);
    const vid = al_vec_ref(vr, 0n);
    const rep = al_vec_ref(vr, 2n);
    const rent = ((rng === null) ? null : rng.get(vid));
    const lP = (al_truthy(zipP) ? (pairp(le) && al_bool((head(head(le)) === vid))) : null);
    const locs = (al_truthy(lP) ? xaAirRaLsegTake(le, vid, null) : (al_truthy(zipP) ? null : le.get(vid)));
    const rj = ((rng === null) ? null : xaAirRaRngJoin(rent, locs));
    const rr = ((rj === null) ? null : head(rj));
    const sph = ((rng === null) ? spans.get(vid) : null);
    const s = (pairp(rr) ? head(head(rr)) : ((sph === null) ? -1n : head(sph)));
    const e = (pairp(rr) ? tail(rj) : ((sph === null) ? -1n : tail(sph)));
    const rs = (pairp(rr) ? rr : ((s < 0n) ? null : [cons(s, e)]));
    const xr = (al_truthy(xqMode) ? (
      ((xq === null) || (s < 0n))
        ? null
        : xaAirRaXqRanges(rs, al_vec_ref(xq, 5n), al_vec_ref(xq, 2n), al_vec_ref(xq, 3n), 0n, 0n)
    ) : (((xpc === null) || (s < 0n)) ? cons(0n, null) : (() => {
      const ipv = al_vec_ref(xpc, 0n);
      return xaAirRaXpRanges(rs, ipv, al_vec_ref(xpc, 1n), al_len(ipv), 0n, null);
    })()));
    const kbits = ((xr === null) ? 0n : head(xr));
    const crossSp = al_bool((!((kbits & 1n) === 0n)));
    const crossCall = (
      al_bool((!((kbits & 2n) === 0n))) ||
      (al_bool((!((kbits & 4n) === 0n))) && al_eq(xaAirRaRepKind(rep), sym("simd")))
    );
    const xp = (
      al_truthy(xqMode)
        ? ((xr === null) ? null : (((kbits & 4n) === 0n) ? sym("crossed") : sym("csp")))
        : tail(xr)
    );
    const fP = (al_truthy(zipP) ? (pairp(fe) && al_bool((head(head(fe)) === vid))) : null);
    const tP = (al_truthy(zipP) ? (pairp(te) && al_bool((head(head(te)) === vid))) : null);
    const iP = (al_truthy(zipP) ? (pairp(ie) && al_bool((head(head(ie)) === vid))) : null);
    const oP = (al_truthy(zipP) ? (pairp(oe) && al_bool((head(head(oe)) === vid))) : null);
    const cP = (al_truthy(zipP) ? (pairp(ce) && al_bool((head(head(ce)) === vid))) : null);
    const fh = (al_truthy(fP) ? tail(head(fe)) : (al_truthy(zipP) ? null : fe.get(vid)));
    const th = (al_truthy(tP) ? xaAirRaEvTied(te, vid, null) : (al_truthy(zipP) ? null : te.get(vid)));
    const ah = (al_truthy(hasArena) ? arenaM.get(vid) : null);
    const msh = (al_truthy(hasMs) ? al_bool(mustSpillM.has(vid)) : null);
    const ein = (al_truthy(iP) ? xaAirRaEvUniq(ie, vid, null) : (al_truthy(zipP) ? null : ie.get(vid)));
    const eout = (al_truthy(oP) ? xaAirRaEvUniq(oe, vid, null) : (al_truthy(zipP) ? null : oe.get(vid)));
    const cr = (al_truthy(cP) ? tail(head(ce)) : (al_truthy(zipP) ? null : ce.get(vid)));
    const t2P = (al_truthy(zipP) ? (pairp(t2e) && al_bool((head(head(t2e)) === vid))) : null);
    const t2 = (al_truthy(t2P) ? tail(head(t2e)) : (al_truthy(zipP) ? null : t2e.get(vid)));
    if ((al_truthy(zipP) && (!(vid === i)))) {
      return sym("restart");
    } else {
      return xaAirRaIvBuildListLoop(vregs, al_wrap((i + 1n)), n, spans, arenaM, mustSpillM, xpc, rng, hasArena, hasMs, xqMode, xq, zipP, (al_truthy(fP) ? xaAirRaEvDropEq(tail(fe), vid) : fe), (al_truthy(tP) ? xaAirRaEvDropEq(tail(te), vid) : te), (al_truthy(iP) ? xaAirRaEvDropEq(tail(ie), vid) : ie), (al_truthy(oP) ? xaAirRaEvDropEq(tail(oe), vid) : oe), (al_truthy(cP) ? xaAirRaEvDropEq(tail(ce), vid) : ce), (al_truthy(lP) ? xaAirRaEvDropEq(tail(le), vid) : le), (al_truthy(t2P) ? xaAirRaEvDropEq(tail(t2e), vid) : t2e), cons(
        (
          al_truthy(xqMode)
            ? [
              vid,
              rep,
              s,
              e,
              crossSp,
              crossCall,
              fh,
              th,
              ah,
              msh,
              null,
              xp,
              ein,
              eout,
              rs,
              cr,
              ((xr === null) ? 0n : tail(xr)),
              t2
            ]
            : [vid, rep, s, e, crossSp, crossCall, fh, th, ah, msh, null, xp, ein, eout, rs, cr]
        ),
        acc
      ));
    }
  }
}

/** Builds full `ra-ivinfo` (intervals, flag ranges, safepoints, calls, clobbers, arena exits), with a fast single-block bypass. */
export function xaAirRaBuildIntervalsCore(mfn: unknown, order: unknown, liveIn: unknown, liveOut: unknown, singleBlkP: unknown): unknown {
  return xaAirRaBuildIntervalsTgt(mfn, order, liveIn, liveOut, singleBlkP, null);
}

/**
 * xa-air-ra-build-intervals-core for the allocator of `target` (nil: the checker's explicit records): the records get
 * the compact crossing form with clobber masks and the bundle carries the clobber structure (slot 12).
 * When `has-arena-p` is nil, skips the whole-function arena-CFG scan.
 */
export function xaAirRaBuildIntervalsTgtOpt(mfn: unknown, order: unknown, liveIn: unknown, liveOut: unknown, singleBlkP: unknown, target: unknown, hasArenaP: unknown): unknown {
  const vregs = al_vec_ref(mfn, 2n);
  const blks = al_vec_ref(mfn, 3n);
  const acfg = ((!al_truthy(hasArenaP)) ? cons(new Map(), new Map()) : (al_truthy(singleBlkP) ? (() => {
    const minsts0 = al_vec_ref(al_vec_ref(blks, 0n), 4n);
    return cons(tail(xaAirRaAssignArenaIdsInsts(minsts0, 0n, al_len(minsts0), 0n, 1n, new Map())), new Map());
  })() : xaAirRaComputeArenaCfg(blks, order)));
  const idMap = head(acfg);
  const arenaIn = tail(acfg);
  const mustSpillM = (
    (al_truthy(singleBlkP) || (al_vec_ref(mfn, 5n) === null))
      ? new Map()
      : xaAirRaComputeMustSpillLoop(blks, order, liveIn, new Map())
  );
  const x64P = (al_bool((!(target === null))) && al_equal(xaAirRaTgtName(target), "x86-64"));
  const wres = xaAirRaIvWalkBlks(order, blks, liveIn, liveOut, idMap, arenaIn, 0n, singleBlkP, new Map(), null, null, new Map(), new Map(), null, null, null, null, null, null, new Map(), null, null, null, null, x64P, null);
  const arenaM = al_vec_ref(wres, 3n);
  const frList = al_vec_ref(wres, 4n);
  const spList = al_vec_ref(wres, 5n);
  const callList = al_vec_ref(wres, 6n);
  const clobList = al_vec_ref(wres, 7n);
  const aeList = al_vec_ref(wres, 8n);
  const fclobList = al_vec_ref(wres, 9n);
  const blkSpans = al_vec_ref(wres, 10n);
  const rngs = (
    al_truthy(singleBlkP)
      ? null
      : xaAirRaRngBuild(reverse(order), blks, liveIn, liveOut, blkSpans)
  );
  const rng = (al_truthy(singleBlkP) ? null : head(rngs));
  const segs = (al_truthy(singleBlkP) ? null : tail(rngs));
  const spans1 = (
    al_truthy(singleBlkP)
      ? xaAirRaIvRevBlks(reverse(order), blks, liveIn, liveOut, blkSpans, al_vec_ref(wres, 0n), new Map())
      : null
  );
  const cspList = al_vec_ref(wres, 12n);
  const xpc = xaAirRaXpContext(spList, callList, clobList, cspList);
  const clobMap = ((target === null) ? null : xaAirRaBuildClobMap(target, spList, callList, clobList));
  const xq = (
    ((target === null) || (xpc === null))
      ? null
      : xaAirRaXqContext(xpc, clobMap, target, al_vec_ref(wres, 16n))
  );
  const ecp = (al_truthy(singleBlkP) ? cons(null, null) : xaAirRaEcPartnerMaps(order, blks, null, null));
  const fixedEv = xaAirRaSortCar(reverse(al_vec_ref(wres, 1n)));
  const tiedEv = xaAirRaSortCar(reverse(al_vec_ref(wres, 2n)));
  const tied2Ev = xaAirRaSortCar(reverse(al_vec_ref(wres, 17n)));
  const croots = xaAirRaCcRoots(al_vec_ref(wres, 11n), al_vec_ref(wres, 15n), al_vec_ref(wres, 14n), al_len(vregs));
  const nv = al_len(vregs);
  const hasArena = al_bool((al_len(arenaM) > 0n));
  const hasMs = al_bool((al_len(mustSpillM) > 0n));
  const ivs0 = xaAirRaIvBuildListLoop(vregs, 0n, nv, spans1, arenaM, mustSpillM, xpc, rng, hasArena, hasMs, al_bool((!(target === null))), xq, true, fixedEv, tiedEv, head(ecp), tail(ecp), croots, segs, tied2Ev, null);
  const ivs = (
    al_eq(ivs0, sym("restart"))
      ? xaAirRaIvBuildListLoop(vregs, 0n, nv, spans1, arenaM, mustSpillM, xpc, rng, hasArena, hasMs, al_bool((!(target === null))), xq, null, xaAirRaEvToMap(fixedEv, sym("first"), new Map()), xaAirRaEvToMap(tiedEv, sym("tied"), new Map()), xaAirRaEvToMap(head(ecp), sym("uniq"), new Map()), xaAirRaEvToMap(tail(ecp), sym("uniq"), new Map()), xaAirRaEvToMap(croots, sym("first"), new Map()), xaAirRaEvToMap(segs, sym("segs"), new Map()), xaAirRaEvToMap(tied2Ev, sym("first"), new Map()), null)
      : ivs0
  );
  return [
    sym("ra-ivinfo"),
    ivs,
    frList,
    spList,
    callList,
    clobList,
    aeList,
    blkSpans,
    mustSpillM,
    fclobList,
    cspList,
    al_vec_ref(wres, 13n),
    clobMap
  ];
}

/** Compatibility wrapper for `xa-air-ra-build-intervals-tgt-opt` with arena scanning enabled. */
export function xaAirRaBuildIntervalsTgt(mfn: unknown, order: unknown, liveIn: unknown, liveOut: unknown, singleBlkP: unknown, target: unknown): unknown {
  return xaAirRaBuildIntervalsTgtOpt(mfn, order, liveIn, liveOut, singleBlkP, target, true);
}

/** Multi-block interval-construction entry point wrapping `xa-air-ra-build-intervals-core`. */
export function xaAirRaBuildIntervals(mfn: unknown, order: unknown, liveIn: unknown, liveOut: unknown): unknown {
  return xaAirRaBuildIntervalsCore(mfn, order, liveIn, liveOut, null);
}

/** Returns true when a parallel-copy location is a stack/memory slot (`gc-slot`, `raw-slot`, `simd-slot`, or `scratch-slot`). */
export function xaAirRaParcopySlotP(loc: unknown): unknown {
  return (
    pairp(loc) &&
    (
      al_eq(head(loc), sym("gc-slot")) ||
      (
        al_eq(head(loc), sym("raw-slot")) ||
        (al_eq(head(loc), sym("simd-slot")) || al_eq(head(loc), sym("scratch-slot")))
      )
    )
  );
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
  return (
    stringp(loc)
      ? al_or(
        xaAirRaParcopyStartsWithP(loc, "xmm"),
        () => (
          (al_len(loc) >= 2n)
            ? ((al_at(loc, 0n) === 100n) ? xaAirRaParcopyDigitP(al_at(loc, 1n)) : null)
            : null
        )
      )
      : null
  );
}

/** Identifies 128-bit+ SIMD locations (tagged SIMD slots, `ymm*`/`zmm*`, or AArch64 `q*`/`v*` regs). */
export function xaAirRaParcopySimdLocP(loc: unknown): unknown {
  if (pairp(loc)) {
    return (
      al_eq(head(loc), sym("simd-slot")) ||
      (
        al_eq(head(loc), sym("raw-slot")) &&
        (pairp(tail(tail(loc))) && al_eq(nth(2n, loc), sym("simd")))
      )
    );
  } else if (stringp(loc)) {
    return al_or(
      xaAirRaParcopyStartsWithP(loc, "ymm"),
      () => al_or(
        xaAirRaParcopyStartsWithP(loc, "zmm"),
        () => (
          (al_len(loc) >= 2n)
            ? (
              ((al_at(loc, 0n) === 113n) || (al_at(loc, 0n) === 118n))
                ? xaAirRaParcopyDigitP(al_at(loc, 1n))
                : null
            )
            : null
        )
      )
    );
  } else {
    return null;
  }
}

/** True when the list `xs` has at most `k` elements; walks at most k+1 cells. */
export function xaAirRaLenLeP(xs: unknown, k: unknown): unknown {
  if ((xs === null)) {
    return true;
  } else if ((k <= 0n)) {
    return null;
  } else {
    return xaAirRaLenLeP(tail(xs), al_wrap((k - 1n)));
  }
}

/**
 * xa-air-ra-parcopy-validate for a short copy list: the destinations seen so far live in a list compared with `equal`,
 * as the map keys compare, so the verdict and its order are unchanged without hashing every location.
 */
export function xaAirRaParcopyValidateL(copies: unknown, tmpReg: unknown, seen: unknown): unknown {
  if ((copies === null)) {
    return null;
  } else {
    const p = head(copies);
    const d = head(p);
    const s = tail(p);
    if ((al_equal(d, tmpReg) || al_equal(s, tmpReg))) {
      return [sym("err"), ("parcopy tmp-reg conflict: " + formatSexp(tmpReg))];
    } else if (al_truthy(xaAirRaInListP(d, seen))) {
      return [sym("err"), ("parcopy duplicate destination: " + formatSexp(d))];
    } else {
      return xaAirRaParcopyValidateL(tail(copies), tmpReg, cons(d, seen));
    }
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

/**
 * Classifies any location belonging to the unified FP/SIMD register-and-slot partition: SIMD slots and the register
 * names `xmm*`/`ymm*`/`zmm*` and `d`/`q`/`v` followed by a digit (`simd-loc-p` or `fp-reg-p`, dispatched on the
 * first character so general-purpose register names cost one test).
 */
export function xaAirRaParcopyFpSimdP(loc: unknown): unknown {
  if (pairp(loc)) {
    return xaAirRaParcopySimdLocP(loc);
  } else if (stringp(loc)) {
    const n = al_len(loc);
    if ((n === 0n)) {
      return null;
    } else {
      const c0 = al_at(loc, 0n);
      if ((c0 === 120n)) {
        return xaAirRaParcopyStartsWithP(loc, "xmm");
      } else if ((c0 === 121n)) {
        return xaAirRaParcopyStartsWithP(loc, "ymm");
      } else if ((c0 === 122n)) {
        return xaAirRaParcopyStartsWithP(loc, "zmm");
      } else if (((c0 === 113n) || (c0 === 118n) || (c0 === 100n))) {
        return ((n >= 2n) ? xaAirRaParcopyDigitP(al_at(loc, 1n)) : null);
      } else {
        return null;
      }
    }
  } else {
    return null;
  }
}

/** Checks whether an FP/SIMD copy partition touches any 16-byte SIMD location to select wide scratch temporaries. */
export function xaAirRaParcopyHasSimdP(copies: unknown): unknown {
  if ((copies === null)) {
    return null;
  } else if ((al_truthy(xaAirRaParcopySimdLocP(head(head(copies)))) ||
    al_truthy(xaAirRaParcopySimdLocP(tail(head(copies)))))) {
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
  } else if (((stringp(head(head(copies))) && al_truthy(xaAirRaParcopyStartsWithP(head(head(copies)), "ymm"))) ||
    (stringp(tail(head(copies))) && al_truthy(xaAirRaParcopyStartsWithP(tail(head(copies)), "ymm"))))) {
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

/**
 * Partition GPR vs unified FP/SIMD moves (with transitive slot-closure so shared raw-slots stay together); without an
 * FP/SIMD move no location can join that partition, so the closure is skipped.
 */
export function xaAirRaParcopyPartition(copies: unknown): unknown {
  const seeded = xaAirRaParcopySeed(copies, new Map(), null, null);
  if ((nth(1n, seeded) === null)) {
    return [nth(2n, seeded), null];
  } else {
    return xaAirRaParcopyExpand(nth(2n, seeded), nth(0n, seeded), nth(1n, seeded), null, null);
  }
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

/** True when some pending copy of `rem` reads location `d`. */
export function xaAirRaParcopyReadP(rem: unknown, d: unknown): unknown {
  if ((rem === null)) {
    return null;
  } else if (al_equal(tail(head(rem)), d)) {
    return true;
  } else {
    return xaAirRaParcopyReadP(tail(rem), d);
  }
}

/**
 * xa-air-ra-parcopy-find-ready for a short pending list `all`: a copy is ready when no pending copy reads its
 * destination (a zero source count), found by scanning instead of building the count map; same pick and order.
 */
export function xaAirRaParcopyFindReadyL(rem: unknown, all: unknown, prevRev: unknown): unknown {
  if ((rem === null)) {
    return null;
  } else {
    const p = head(rem);
    if (al_truthy(xaAirRaParcopyReadP(all, head(p)))) {
      return xaAirRaParcopyFindReadyL(tail(rem), all, cons(p, prevRev));
    } else {
      return cons(p, xaRevPrepend(prevRev, tail(rem)));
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

/** Sequentializes a register-class copy partition by emitting ready moves and breaking remaining cycles with bounded steps. */
export function xaAirRaParcopyLoop(rem: unknown, cycleTmp: unknown, memTmp: unknown, slotCycleTmp: unknown, steps: unknown, maxSteps: unknown, acc: unknown): unknown {
  if ((rem === null)) {
    return reverse(acc);
  } else if ((steps >= maxSteps)) {
    return [sym("err"), "parcopy iteration cap exceeded"];
  } else {
    const ready = (
      al_truthy(xaAirRaLenLeP(rem, 8n))
        ? xaAirRaParcopyFindReadyL(rem, rem, null)
        : xaAirRaParcopyFindReady(rem, xaAirRaParcopySrcCounts(rem, new Map()), null)
    );
    if ((!(ready === null))) {
      const p = head(ready);
      const nrem = tail(ready);
      return xaAirRaParcopyLoop(nrem, cycleTmp, memTmp, slotCycleTmp, al_wrap((steps + 1n)), maxSteps, xaAirRaParcopyEmitMov(head(p), tail(p), memTmp, acc));
    } else {
      const slotP = xaAirRaParcopyFindSlotPair(rem);
      const useSlotBreak = (al_bool((!(slotP === null))) && al_bool((!(slotCycleTmp === null))));
      const p0 = (al_truthy(useSlotBreak) ? slotP : head(rem));
      const d0 = head(p0);
      const ctmp = (al_truthy(useSlotBreak) ? slotCycleTmp : cycleTmp);
      const nrem = xaAirRaParcopyRewriteSrc(rem, d0, ctmp, null);
      const acc1 = xaAirRaParcopyEmitMov(ctmp, d0, memTmp, acc);
      return xaAirRaParcopyLoop(nrem, cycleTmp, memTmp, slotCycleTmp, al_wrap((steps + 1n)), maxSteps, acc1);
    }
  }
}

/** Runs the parallel-copy scheduler on one non-empty class partition with a `4*(N+1)` step bound. */
export function xaAirRaParcopyRunPart(part: unknown, cycleTmp: unknown, memTmp: unknown, slotCycleTmp: unknown): unknown {
  if ((part === null)) {
    return null;
  } else {
    return xaAirRaParcopyLoop(part, cycleTmp, memTmp, slotCycleTmp, 0n, al_wrap((4n * al_wrap((1n + xaListLen(part))))), null);
  }
}

/** Top-level parallel-copy resolver validating inputs, partitioning GPR vs FP/SIMD copies, and emitting mem-to-mem-free moves. */
export function xaAirRaResolveParcopy(copies: unknown, tmpReg: unknown): unknown {
  const verr = (
    al_truthy(xaAirRaLenLeP(copies, 8n))
      ? xaAirRaParcopyValidateL(copies, tmpReg, null)
      : xaAirRaParcopyValidate(copies, tmpReg, new Map())
  );
  if ((!(verr === null))) {
    return verr;
  } else {
    const filtered = xaAirRaParcopyFilterSelf(copies, null);
    if ((filtered === null)) {
      return null;
    } else if ((tail(filtered) === null)) {
      const d = head(head(filtered));
      const s = tail(head(filtered));
      return reverse(xaAirRaParcopyEmitMov(d, s, ((!(al_truthy(xaAirRaParcopyFpSimdP(d)) || al_truthy(xaAirRaParcopyFpSimdP(s)))) ? (al_equal(tmpReg, "x16") ? "x17" : tmpReg) : ((al_truthy(xaAirRaParcopySimdLocP(d)) || al_truthy(xaAirRaParcopySimdLocP(s))) ? [sym("simd-tmp2")] : [sym("fp-tmp2")])), null));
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
 * Build compact clobber structure: (vec target call-sp-vec explicit-clob-map)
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

/** Records instruction-specific clobber lists and tracks which positions supplied explicit clobbers. */
export function xaAirRaClobAddExplicit(clobList: unknown, tgtAll: unknown, allPtr: unknown, allPos: unknown, cmap: unknown, posM: unknown): unknown {
  if ((clobList === null)) {
    return [cmap, posM, reverse(allPos)];
  } else {
    const it = head(clobList);
    const pos = head(it);
    const regs = tail(it);
    if (((!(allPtr === null)) && al_eq(regs, allPtr))) {
      return xaAirRaClobAddExplicit(tail(clobList), tgtAll, allPtr, cons(pos, allPos), cmap, mapPut(posM, pos, true));
    } else if (al_equal(regs, tgtAll)) {
      return xaAirRaClobAddExplicit(tail(clobList), tgtAll, regs, cons(pos, allPos), cmap, mapPut(posM, pos, true));
    } else {
      return xaAirRaClobAddExplicit(tail(clobList), tgtAll, allPtr, allPos, xaAirRaClobAddRegs(regs, pos, cmap), mapPut(posM, pos, true));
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

/** Checks whether an integer list is already strictly ascending after `prev`. */
export function xaAirRaStrictAscLoop(xs: unknown, prev: unknown): unknown {
  if ((xs === null)) {
    return true;
  } else if ((head(xs) <= prev)) {
    return null;
  } else {
    return xaAirRaStrictAscLoop(tail(xs), head(xs));
  }
}

/** Normalizes an integer list into a strictly ascending sorted set, returning it unchanged when already canonical. */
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

/** Builds the per-physical-register sorted clobber position table from calls, safepoints, and explicit clobbers. */
export function xaAirRaBuildClobMap(target: unknown, safepoints: unknown, calls: unknown, clobList: unknown): unknown {
  const hasExp = al_bool((!(clobList === null)));
  const tgtAll = xaAirRaTgtAllCaller(target);
  const er = (
    al_truthy(hasExp)
      ? xaAirRaClobAddExplicit(clobList, tgtAll, null, null, new Map(), new Map())
      : [new Map(), new Map(), null]
  );
  const expRaw = nth(0n, er);
  const expPosM = nth(1n, er);
  const allPos = nth(2n, er);
  const defSps = (al_truthy(hasExp) ? xaAirRaClobFilterSps(safepoints, expPosM, null) : safepoints);
  const csp0 = xaAirRaIsetUnion(xaAirRaEnsureIset(calls), xaAirRaEnsureIset(defSps));
  const cspList = ((allPos === null) ? csp0 : xaAirRaIsetUnion(csp0, xaAirRaEnsureIset(allPos)));
  const cspVec = ((cspList === null) ? null : xaAirListToVec(cspList));
  const expOut = (
    (al_len(expRaw) === 0n)
      ? new Map()
      : xaAirRaClobFinalizeRegs(mapKeys(expRaw), expRaw, new Map())
  );
  return [target, cspVec, expOut];
}

/**
 * Groups soft fixed-operand uses `(reg pos . vid)` (latest first) into `reg -> ((pos . vid) ...)` lists in ascending
 * position order.
 */
export function xaAirRaSoftGroup(evs: unknown, m: unknown): unknown {
  if ((evs === null)) {
    return m;
  } else {
    const ev = head(evs);
    const r = head(ev);
    return xaAirRaSoftGroup(tail(evs), mapPut(m, r, cons(tail(ev), m.get(r))));
  }
}

/**
 * Extends a clobber structure with the soft fixed-operand map built from the interval walk's soft uses `soft-l`
 * (element 3; unchanged when there is none).
 */
export function xaAirRaClobMapWithSoft(clobMap: unknown, softL: unknown): unknown {
  if ((softL === null)) {
    return clobMap;
  } else {
    return [
      al_vec_ref(clobMap, 0n),
      al_vec_ref(clobMap, 1n),
      al_vec_ref(clobMap, 2n),
      xaAirRaSoftGroup(softL, new Map())
    ];
  }
}

/** Tests via binary search whether physical register `preg` is clobbered strictly inside live interval `(s, e)`. */
export function xaAirRaRegClobberedP(preg: unknown, s: unknown, e: unknown, clobMap: unknown): unknown {
  if ((s < 0n)) {
    return null;
  } else {
    const tgt = al_vec_ref(clobMap, 0n);
    const cspV = al_vec_ref(clobMap, 1n);
    const expM = al_vec_ref(clobMap, 2n);
    if (((!(cspV === null)) &&
      (al_truthy(xaAirRaTgtIsScratchP(tgt, preg)) || al_truthy(xaAirRaTgtIsFpP(tgt, preg))) &&
      al_truthy(xaAirRaVecAnyBetweenP(cspV, s, e)))) {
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
    const allP = (
      (!(cspV === null))
        ? al_or(xaAirRaTgtIsScratchP(tgt, preg), () => xaAirRaTgtIsFpP(tgt, preg))
        : null
    );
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
    return xaAirRaRegClobberedP(preg, al_vec_ref(iv, 2n), al_vec_ref(iv, 3n), clobMap);
  } else {
    return xaAirRaRegClobberedAtP(preg, xp, clobMap);
  }
}

/** True when two ascending closed range lists `((lo . hi) ...)` share a position. */
export function xaAirRaRangesMeetP(a: unknown, b: unknown): unknown {
  if (((a === null) || (b === null))) {
    return null;
  } else if ((tail(head(a)) < head(head(b)))) {
    return xaAirRaRangesMeetP(tail(a), b);
  } else if ((tail(head(b)) < head(head(a)))) {
    return xaAirRaRangesMeetP(a, tail(b));
  } else {
    return true;
  }
}

/** True when ascending range list `a` intersects single closed range `[lo, hi]`. */
export function xaAirRaRangesMeet1P(a: unknown, lo: unknown, hi: unknown): unknown {
  if ((a === null)) {
    return null;
  } else if ((tail(head(a)) < lo)) {
    return xaAirRaRangesMeet1P(tail(a), lo, hi);
  } else if ((head(head(a)) <= hi)) {
    return true;
  } else {
    return null;
  }
}

/** Fast-path occupancy fit check for a single closed range `[lo, hi]`. */
export function xaAirRaLxFits1P(occ: unknown, lo: unknown, hi: unknown): unknown {
  if ((occ === null)) {
    return true;
  } else {
    const e0 = head(occ);
    const oend = head(e0);
    if ((oend < lo)) {
      return xaAirRaLxFits1P(tail(occ), lo, hi);
    } else {
      const ors = head(tail(e0));
      if ((tail(ors) === null)) {
        if ((head(head(ors)) <= hi)) {
          return null;
        } else {
          return xaAirRaLxFits1P(tail(occ), lo, hi);
        }
      } else if (al_truthy(xaAirRaRangesMeet1P(ors, lo, hi))) {
        return null;
      } else {
        return xaAirRaLxFits1P(tail(occ), lo, hi);
      }
    }
  }
}

/** True when no unexpired occupant in `occ` has a live range meeting the ranges `rs` of an interval starting at `s`. */
export function xaAirRaLxFitsP(occ: unknown, rs: unknown, s: unknown): unknown {
  if ((occ === null)) {
    return true;
  } else if ((pairp(rs) && (tail(rs) === null))) {
    return xaAirRaLxFits1P(occ, head(head(rs)), tail(head(rs)));
  } else if (((head(head(occ)) >= s) && al_truthy(xaAirRaRangesMeetP(head(tail(head(occ))), rs)))) {
    return null;
  } else {
    return xaAirRaLxFitsP(tail(occ), rs, s);
  }
}

/** True when every unexpired occupant of `occ` whose ranges meet `rs` belongs to copy class `cls` (it holds the same bits). */
export function xaAirRaLxFitsClassP(occ: unknown, rs: unknown, s: unknown, cls: unknown): unknown {
  if ((occ === null)) {
    return true;
  } else if (((head(head(occ)) >= s) &&
    (!(xaAirRaIvClass(tail(tail(head(occ)))) === cls)) &&
    al_truthy(xaAirRaRangesMeetP(head(tail(head(occ))), rs)))) {
    return null;
  } else {
    return xaAirRaLxFitsClassP(tail(occ), rs, s, cls);
  }
}

/**
 * True when pure copy `iv` may take its source's register (occupancy `occ`): it is live across no call, safepoint or
 * clobber (so no save plan or scrub ever sees two co-located copies) and conflicts only with members of its copy class.
 */
export function xaAirRaLxCopyFitsP(occ: unknown, iv: unknown, rs: unknown, s: unknown): unknown {
  const r = xaAirRaIvCroot(iv);
  return (
    (!(r === null))
      ? ((!al_truthy(xaAirRaIvCrossesAnyP(iv))) ? xaAirRaLxFitsClassP(occ, rs, s, r) : null)
      : null
  );
}

/** Unexpired occupants (span end at or after `s`) of an occupancy list (reversed). */
export function xaAirRaOccLive(occ: unknown, s: unknown, acc: unknown): unknown {
  if ((occ === null)) {
    return acc;
  } else if ((head(head(occ)) < s)) {
    return xaAirRaOccLive(tail(occ), s, acc);
  } else if (((acc === null) && (tail(occ) === null))) {
    return occ;
  } else {
    return xaAirRaOccLive(tail(occ), s, cons(head(occ), acc));
  }
}

/**
 * Returns nil for no conflict, the only conflicting occupancy record, or 'many. Eviction can never
 * take a second conflicting occupant, so stop there instead of materializing and traversing a list.
 */
// local
function xaAirRaLxConflict(occ: unknown, rs: unknown, s: unknown, first: unknown): unknown {
  if ((occ === null)) {
    return first;
  } else if (((head(head(occ)) >= s) && al_truthy(xaAirRaRangesMeetP(head(tail(head(occ))), rs)))) {
    if ((first === null)) {
      return xaAirRaLxConflict(tail(occ), rs, s, head(occ));
    } else {
      return sym("many");
    }
  } else {
    return xaAirRaLxConflict(tail(occ), rs, s, first);
  }
}

/** Occupancy list without the entry `ent` (identity), reversed. */
export function xaAirRaOccDrop(occ: unknown, ent: unknown, acc: unknown): unknown {
  if ((occ === null)) {
    return acc;
  } else if (al_eq(head(occ), ent)) {
    return xaAirRaOccDrop(tail(occ), ent, acc);
  } else {
    return xaAirRaOccDrop(tail(occ), ent, cons(head(occ), acc));
  }
}

/** True when an ascending `(pos . vid)` list holds a position strictly inside a range of `rs` that belongs to another vreg. */
export function xaAirRaSoftHitP(ps: unknown, vid: unknown, rs: unknown): unknown {
  if (((ps === null) || (rs === null))) {
    return null;
  } else if ((tail(head(rs)) <= head(head(ps)))) {
    return xaAirRaSoftHitP(ps, vid, tail(rs));
  } else if ((head(head(rs)) >= head(head(ps)))) {
    return xaAirRaSoftHitP(tail(ps), vid, rs);
  } else if ((tail(head(ps)) === vid)) {
    return xaAirRaSoftHitP(tail(ps), vid, rs);
  } else {
    return true;
  }
}

/**
 * First register of index list `cands` that interval `vid` (ranges `rs`, start `s`, clobber mask `cm`) fits in and is
 * unclobbered at, skipping soft fixed-operand clobbers (a variable shift count in rcx: the backend saves and restores
 * that register around the instruction) when `softv` (index -> ascending `(pos . vid)` list) is given; -1 if none.
 */
export function xaAirRaLxFreePass(cands: unknown, active: unknown, rs: unknown, s: unknown, cm: unknown, softv: unknown, vid: unknown): unknown {
  if ((cands === null)) {
    return -1n;
  } else {
    const i = head(cands);
    if ((((cm & al_wrap((1n << (i & 63n)))) === 0n) &&
      al_truthy((() => {
        const occ = al_vec_ref(active, i);
        return ((occ === null) ? true : xaAirRaLxFitsP(occ, rs, s));
      })()) &&
      ((softv === null) ||
        al_truthy((() => {
          const ps = al_vec_ref(softv, i);
          return (al_bool((ps === null)) || al_bool((!(al_truthy(xaAirRaSoftHitP(ps, vid, rs))))));
        })())))) {
      return i;
    } else {
      return xaAirRaLxFreePass(tail(cands), active, rs, s, cm, softv, vid);
    }
  }
}

/** Free candidate register index for an interval, preferring one without soft fixed-operand clobbers; -1 if none. */
export function xaAirRaLxPickFree(cands: unknown, active: unknown, rs: unknown, s: unknown, cm: unknown, softv: unknown, vid: unknown): unknown {
  if ((softv === null)) {
    return xaAirRaLxFreePass(cands, active, rs, s, cm, null, vid);
  } else {
    const i = xaAirRaLxFreePass(cands, active, rs, s, cm, softv, vid);
    if ((i < 0n)) {
      return xaAirRaLxFreePass(cands, active, rs, s, cm, null, vid);
    } else {
      return i;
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
 * Linear scan records register locations immediately and queues spills for a separate, start-ordered slot pass.
 * An eviction spills the occupant's whole interval, including its history before the current scan position.
 * State: `(vec loc-map active spills wst used)`; only a weighted eviction materializes the lazy spill weights.
 */
export function xaAirRaLsSpillIv(iv: unknown, st: unknown): unknown {
  return [
    al_vec_ref(st, 0n),
    al_vec_ref(st, 1n),
    cons(iv, al_vec_ref(st, 2n)),
    al_vec_ref(st, 3n),
    al_vec_ref(st, 4n)
  ];
}

/** Assigns a register to `iv`, spilling the one non-fixed interfering occupant when necessary. */
export function xaAirRaLxEvictAndTake(iv: unknown, rs: unknown, i: unknown, nm: unknown, st: unknown): unknown {
  const s = al_vec_ref(iv, 2n);
  const occ = al_vec_ref(al_vec_ref(st, 1n), i);
  const ent = xaAirRaLxConflict(occ, rs, s, null);
  if ((ent === null)) {
    return xaAirRaLxAssign(iv, rs, i, nm, st);
  } else if (al_eq(ent, sym("many"))) {
    return null;
  } else {
    const other = tail(tail(ent));
    if ((!(al_vec_ref(other, 6n) === null))) {
      return null;
    } else {
      const active = mapPut(al_vec_ref(st, 1n), i, xaAirRaOccDrop(occ, ent, null));
      const evicted = [
        mapDel(al_vec_ref(st, 0n), al_vec_ref(other, 0n)),
        active,
        al_vec_ref(st, 2n),
        al_vec_ref(st, 3n),
        al_vec_ref(st, 4n)
      ];
      return xaAirRaLsSpillIv(other, xaAirRaLxAssign(iv, rs, i, nm, evicted));
    }
  }
}

/**
 * Pack spill homes by closed intervals, never reusing a slot at a touching boundary. Keep traced and raw homes separate.
 * Doing this after all evictions gives every spill the same reuse opportunities, regardless of discovery order.
 */
export function xaAirRaPackSpillSlots(ivs: unknown, allowGcP: unknown, locs: unknown, ga: unknown, gf: unknown, gn: unknown, ra: unknown, rf: unknown, rn: unknown, sizes: unknown): unknown {
  if ((ivs === null)) {
    return [locs, gn, rn, sizes];
  } else {
    const iv = head(ivs);
    const vid = al_vec_ref(iv, 0n);
    const rk = xaAirRaRepKind(al_vec_ref(iv, 1n));
    const s = al_vec_ref(iv, 2n);
    const e = al_vec_ref(iv, 3n);
    if ((al_truthy(allowGcP) && al_eq(rk, sym("val")))) {
      const a = xaAirRaAllocSlot(ga, gf, gn, s, e);
      return xaAirRaPackSpillSlots(tail(ivs), allowGcP, mapPut(locs, vid, [sym("gc-slot"), head(a)]), nth(1n, a), nth(2n, a), nth(3n, a), ra, rf, rn, sizes);
    } else {
      const a = xaAirRaAllocSlot(ra, rf, rn, s, e);
      const slot = head(a);
      return xaAirRaPackSpillSlots(tail(ivs), allowGcP, mapPut(locs, vid, [sym("raw-slot"), slot]), ga, gf, gn, nth(1n, a), nth(2n, a), nth(3n, a), (al_eq(rk, sym("simd")) ? mapPut(sizes, slot, 16n) : sizes));
    }
  }
}

/** Build the final spill map only after register choices are fixed; keep the no-spill path allocation-free. */
export function xaAirRaLxSpillHomes(st: unknown, allowGcP: unknown): unknown {
  const spills = al_vec_ref(st, 2n);
  const locs = al_vec_ref(st, 0n);
  if ((spills === null)) {
    return [locs, 0n, 0n, new Map()];
  } else {
    return xaAirRaPackSpillSlots(xaAirRaSort(spills, sym("iv-start")), allowGcP, locs, null, null, 0n, null, null, 0n, new Map());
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
    const sr = xaAirRaBeSuccsLoop(al_vec_ref(blk, 5n), srcPos, ordPos, beAcc, hdrM);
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
    return xaAirRaWOpnds(tail(opnds), delta, xaAirRaWAdd(al_vec_ref(head(opnds), 1n), delta, wm));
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
    const __th_2 = xaAirRaWOpnds(al_vec_ref(mi, 1n), bw, __th_1);
    const __th_3 = xaAirRaWOpnds(al_vec_ref(mi, 2n), bw, __th_2);
    return xaAirRaWInsts(minsts, al_wrap((i + 1n)), n, bw, __th_3);
  }
}

/** Loop-depth weight of block `blk` at RPO index `pos`: 1 when cold, else 8 / 128 / 2048 at depth 0 / 1 / 2+. */
export function xaAirRaWBlkBw(blk: unknown, pos: unknown, backedges: unknown): unknown {
  if (al_truthy(al_vec_ref(blk, 2n))) {
    return 1n;
  } else if ((backedges === null)) {
    return 8n;
  } else {
    const d = xaAirRaLoopDepth(pos, backedges, 0n);
    if ((d === 0n)) {
      return 8n;
    } else if ((d === 1n)) {
      return 128n;
    } else {
      return 2048n;
    }
  }
}

/** Accumulates loop-depth-weighted spill costs for all vregs across `order`. */
export function xaAirRaWBlks(ord: unknown, blks: unknown, ordPos: unknown, backedges: unknown, hdrM: unknown, wm: unknown): unknown {
  if ((ord === null)) {
    return wm;
  } else {
    const bid = head(ord);
    const blk = al_vec_ref(blks, bid);
    const bw = xaAirRaWBlkBw(blk, ordPos.get(bid), backedges);
    const params = al_vec_ref(blk, 3n);
    const wm0 = (
      (pairp(params) && hdrM.has(bid))
        ? xaAirRaWVids(params, al_wrap((2n * bw)), wm)
        : xaAirRaWVids(params, bw, wm)
    );
    const minsts = al_vec_ref(blk, 4n);
    const __th_1 = wm0;
    const __th_2 = xaAirRaWInsts(minsts, 0n, al_len(minsts), bw, __th_1);
    const __th_3 = xaAirRaWEcs(al_vec_ref(blk, 6n), bw, __th_2);
    return xaAirRaWBlks(tail(ord), blks, ordPos, backedges, hdrM, __th_3);
  }
}

/**
 * Dense twin of xa-air-ra-w-add on a unique vid-indexed weight vector, updated in place. A vid outside the vector
 * names no vreg record (the length covers every vreg id), so it owns no interval and its weight is never read.
 */
// local
/** @unique wm: !i64-vec, -> !i64-vec */
function xaAirRaWvAdd(vid: unknown, delta: unknown, wm: bigint[]): bigint[] {
  if ((numberp(vid) && (vid >= 0n) && (vid < al_len(wm)))) {
    return i64VecSet(wm, vid, al_wrap((al_vec_ref(wm, vid) + delta)));
  } else {
    return wm;
  }
}

/** Dense twin of xa-air-ra-w-opnds (operand vids read in place, each added as xa-air-ra-wv-add does). */
// local
/** @unique wm: !i64-vec, -> !i64-vec */
function xaAirRaWvOpnds(opnds: unknown, delta: unknown, wm: bigint[]): bigint[] {
  if ((opnds === null)) {
    return wm;
  } else {
    const vid = al_vec_ref(head(opnds), 1n);
    if ((numberp(vid) && (vid >= 0n) && (vid < al_len(wm)))) {
      return xaAirRaWvOpnds(tail(opnds), delta, i64VecSet(wm, vid, al_wrap((al_vec_ref(wm, vid) + delta))));
    } else {
      return xaAirRaWvOpnds(tail(opnds), delta, wm);
    }
  }
}

/** Dense twin of xa-air-ra-w-vids. */
// local
/** @unique wm: !i64-vec, -> !i64-vec */
function xaAirRaWvVids(vids: unknown, delta: unknown, wm: bigint[]): bigint[] {
  if ((vids === null)) {
    return wm;
  } else {
    return xaAirRaWvVids(tail(vids), delta, xaAirRaWvAdd(head(vids), delta, wm));
  }
}

/** Dense twin of xa-air-ra-w-ec-pairs. */
// local
/** @unique wm: !i64-vec, -> !i64-vec */
function xaAirRaWvEcPairs(pairs: unknown, delta: unknown, wm: bigint[]): bigint[] {
  if ((pairs === null)) {
    return wm;
  } else {
    const p = head(pairs);
    return xaAirRaWvEcPairs(tail(pairs), delta, xaAirRaWvAdd(head(p), delta, xaAirRaWvAdd(tail(p), delta, wm)));
  }
}

/** Dense twin of xa-air-ra-w-ecs. */
// local
/** @unique wm: !i64-vec, -> !i64-vec */
function xaAirRaWvEcs(ecs: unknown, delta: unknown, wm: bigint[]): bigint[] {
  if ((ecs === null)) {
    return wm;
  } else {
    return xaAirRaWvEcs(tail(ecs), delta, xaAirRaWvEcPairs(nth(1n, head(ecs)), delta, wm));
  }
}

/** Dense twin of xa-air-ra-w-insts (uses and defs of each MIR instruction). */
// local
/** @unique wm: !i64-vec, -> !i64-vec */
function xaAirRaWvInsts(minsts: unknown, i: unknown, n: unknown, bw: unknown, wm: bigint[]): bigint[] {
  if ((i >= n)) {
    return wm;
  } else {
    const mi = al_vec_ref(minsts, i);
    return xaAirRaWvInsts(minsts, al_wrap((i + 1n)), n, bw, xaAirRaWvOpnds(al_vec_ref(mi, 2n), bw, xaAirRaWvOpnds(al_vec_ref(mi, 1n), bw, wm)));
  }
}

/** Dense twin of xa-air-ra-w-blks: the same sums (accumulation order is irrelevant) without a map update per operand. */
// local
/** @unique wm: !i64-vec, -> !i64-vec */
function xaAirRaWvBlks(ord: unknown, blks: unknown, ordPos: unknown, backedges: unknown, hdrM: unknown, wm: bigint[]): bigint[] {
  if ((ord === null)) {
    return wm;
  } else {
    const bid = head(ord);
    const blk = al_vec_ref(blks, bid);
    const bw = xaAirRaWBlkBw(blk, ordPos.get(bid), backedges);
    const params = al_vec_ref(blk, 3n);
    const minsts = al_vec_ref(blk, 4n);
    return xaAirRaWvBlks(tail(ord), blks, ordPos, backedges, hdrM, xaAirRaWvEcs(al_vec_ref(blk, 6n), bw, xaAirRaWvInsts(minsts, 0n, al_len(minsts), bw, xaAirRaWvVids(params, ((pairp(params) && hdrM.has(bid)) ? al_wrap((2n * bw)) : bw), wm))));
  }
}

/**
 * Dense weight-vector length (one past the largest vreg id), or -1 when an id is not a non-negative fixnum or the ids
 * are too sparse to index densely (the map-based weights then apply).
 */
export function xaAirRaWDenseLen(vregs: unknown, i: unknown, n: unknown, hi: unknown): unknown {
  if ((i >= n)) {
    if ((hi > al_wrap((al_wrap((4n * n)) + 1024n)))) {
      return -1n;
    } else {
      return hi;
    }
  } else {
    const vid = al_vec_ref(al_vec_ref(vregs, i), 0n);
    if ((numberp(vid) && (vid >= 0n))) {
      return xaAirRaWDenseLen(vregs, al_wrap((i + 1n)), n, ((vid >= hi) ? al_wrap((vid + 1n)) : hi));
    } else {
      return -1n;
    }
  }
}

/**
 * Computes per-vreg loop-depth-weighted spill costs for multi-block linear-scan eviction: a dense vid-indexed vector
 * when the vreg ids of `vregs` allow it (the normal case), else a map.
 */
export function xaAirRaComputeWeights(order: unknown, blks: unknown, vregs: unknown): unknown {
  const ordPos = xaAirRaOrdPosLoop(order, 0n, new Map());
  const ber = xaAirRaCollectBackedges(order, blks, ordPos, null, new Map());
  const n = (vecp(vregs) ? xaAirRaWDenseLen(vregs, 0n, al_len(vregs), 0n) : -1n);
  if ((n < 0n)) {
    return xaAirRaWBlks(order, blks, ordPos, head(ber), tail(ber), new Map());
  } else {
    return xaAirRaWvBlks(order, blks, ordPos, head(ber), tail(ber), new Array(al_idx(n)).fill(0n));
  }
}

/**
 * Reads the accumulated spill weight for `vid` from a dense weight vector or map, defaulting to 0 when no weight
 * table is active.
 */
export function xaAirRaIvWeight(vid: unknown, weightM: unknown): unknown {
  if ((weightM === null)) {
    return 0n;
  } else if (Array.isArray(weightM)) {
    if ((numberp(vid) && (vid >= 0n) && (vid < al_len(weightM)))) {
      return al_vec_ref(weightM, vid);
    } else {
      return 0n;
    }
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
    const w = xaAirRaIvWeight(al_vec_ref(iv, 0n), weightM);
    if ((w <= 0n)) {
      return 0n;
    } else {
      const s = al_vec_ref(iv, 2n);
      const e = al_vec_ref(iv, 3n);
      const span = ((e > s) ? al_wrap((16n + al_wrap((e - s)))) : 16n);
      return al_wrap(al_div(al_wrap((w * 1024n)), span));
    }
  }
}

/**
 * Binds `iv` to register index `i` (name `nm`) in `loc-map` and adds it, with its live ranges `rs`, to the register's
 * occupants (expired ones dropped; an unreferenced interval occupies nothing).
 */
export function xaAirRaLxAssign(iv: unknown, rs: unknown, i: unknown, nm: unknown, st: unknown): unknown {
  const s = al_vec_ref(iv, 2n);
  const active = al_vec_ref(st, 1n);
  const ar1 = (
    (s < 0n)
      ? active
      : mapPut(active, i, cons(cons(al_vec_ref(iv, 3n), cons(rs, iv)), xaAirRaOccLive(al_vec_ref(active, i), s, null)))
  );
  return [
    mapPut(al_vec_ref(st, 0n), al_vec_ref(iv, 0n), nm),
    ar1,
    al_vec_ref(st, 2n),
    al_vec_ref(st, 3n),
    (al_vec_ref(st, 4n) | al_wrap((1n << (i & 63n))))
  ];
}

/**
 * Density of the sole non-fixed conflict `ent` when spilling it is worthwhile, or -1 when
 * `ent` is nil, 'many, fixed, or too valuable to evict.
 */
export function xaAirRaEvictOneW(ent: unknown, e: unknown, ivW: unknown, weightM: unknown): unknown {
  if (((!pairp(ent)) || (!(al_vec_ref(tail(tail(ent)), 6n) === null)))) {
    return -1n;
  } else {
    const oend = head(ent);
    const ow = xaAirRaIvDensity(tail(tail(ent)), weightM);
    if ((((oend > e) && (ow <= ivW)) || (al_wrap((ow * 2n)) < ivW))) {
      return ow;
    } else {
      return -1n;
    }
  }
}

/**
 * Spill-density eviction heuristic: among unclobbered candidate registers where the interval conflicts with exactly one
 * non-fixed occupant worth evicting (xa-air-ra-evict-one-w), the lowest occupant density (farthest end on ties); -1
 * when none qualifies.
 */
export function xaAirRaLxFindEvict(cands: unknown, active: unknown, rs: unknown, s: unknown, cm: unknown, e: unknown, ivW: unknown, weightM: unknown, best: unknown, bestW: unknown, bestEnd: unknown): unknown {
  if ((cands === null)) {
    return best;
  } else {
    const i = head(cands);
    const ent = (
      ((cm & al_wrap((1n << (i & 63n)))) === 0n)
        ? xaAirRaLxConflict(al_vec_ref(active, i), rs, s, null)
        : null
    );
    const ow = xaAirRaEvictOneW(ent, e, ivW, weightM);
    if (((ow >= 0n) && ((best < 0n) || (ow < bestW) || ((ow === bestW) && (head(ent) > bestEnd))))) {
      return xaAirRaLxFindEvict(tail(cands), active, rs, s, cm, e, ivW, weightM, i, ow, head(ent));
    } else {
      return xaAirRaLxFindEvict(tail(cands), active, rs, s, cm, e, ivW, weightM, best, bestW, bestEnd);
    }
  }
}

/**
 * Spill weights of a linear-scan state, computed on first use from its lazy `(vec 'lazy order blks vregs)` marker
 * (most functions never evict, so they never pay for the weights); nil when the state carries no weights.
 */
export function xaAirRaLxWeights(st: unknown): unknown {
  const w = al_vec_ref(st, 3n);
  if (vecp(w)) {
    return xaAirRaComputeWeights(al_vec_ref(w, 1n), al_vec_ref(w, 2n), ((al_len(w) > 3n) ? al_vec_ref(w, 3n) : null));
  } else {
    return w;
  }
}

/** The state with its weight slot holding the materialized spill weight map. */
export function xaAirRaLxWithWeights(st: unknown, wm: unknown): unknown {
  if (al_eq(wm, al_vec_ref(st, 3n))) {
    return st;
  } else {
    return mapPut(st, 3n, wm);
  }
}

/** Accessor for an interval's soft register preference (an entry parameter's incoming ABI register), or `nil`. */
export function xaAirRaIvPref(iv: unknown): unknown {
  return al_vec_ref(iv, 10n);
}

/** Representation of vreg vid (vregs are indexed by their dense IDs), or nil when the vector disagrees. */
export function xaAirRaVidRep(vregs: unknown, vid: unknown): unknown {
  if ((numberp(vid) && (vid >= 0n) && (vid < al_len(vregs)))) {
    const vr = al_vec_ref(vregs, vid);
    if ((al_vec_ref(vr, 0n) === vid)) {
      return al_vec_ref(vr, 2n);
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
    const p = prefM.get(al_vec_ref(iv, 0n));
    if ((p === null)) {
      return xaAirRaAddPrefs(tail(ivs), prefM, left, cons(iv, acc));
    } else {
      return xaAirRaAddPrefs(tail(ivs), prefM, al_wrap((left - 1n)), cons(mapPut(iv, 10n, p), acc));
    }
  }
}

/** Attaches entry-parameter preferences so parameters stay in their incoming registers when those are free. */
export function xaAirRaPreferEntryParams(ivs: unknown, mfn: unknown, target: unknown): unknown {
  const blks = al_vec_ref(mfn, 3n);
  const params = ((al_len(blks) > 0n) ? al_vec_ref(al_vec_ref(blks, 0n), 3n) : null);
  const prefM = (
    (params === null)
      ? null
      : xaAirRaParamPrefs(params, al_vec_ref(mfn, 2n), target, 0n, 0n, new Map())
  );
  if (((prefM === null) || (al_len(prefM) === 0n))) {
    return ivs;
  } else {
    return xaAirRaAddPrefs(ivs, prefM, al_len(prefM), null);
  }
}

/**
 * Copy-coalescing register hint (index) for `iv`: among the registers of its edge-copy partners (the sources copied
 * into this block parameter, then the parameters it is copied into) that `iv` fits in, the one held by the most
 * partners (each partner sharing it turns one edge copy into a self-move; a source live only up to its block's end-1
 * never meets the parameter's ranges); -1 when none qualifies.
 */
export function xaAirRaLxPartner(iv: unknown, cmask: unknown, active: unknown, rs: unknown, s: unknown, cm: unknown, locMap: unknown, idxM: unknown): unknown {
  const ein = xaAirRaIvEin(iv);
  const eout = xaAirRaIvEout(iv);
  if (((ein === null) && (eout === null))) {
    return -1n;
  } else {
    const locs = (
      (eout === null)
        ? xaAirRaLxPartnerIdxs(ein, locMap, idxM, null)
        : xaAirRaLxPartnerIdxs(eout, locMap, idxM, ((ein === null) ? null : xaAirRaLxPartnerIdxs(ein, locMap, idxM, null)))
    );
    if ((locs === null)) {
      return -1n;
    } else {
      const eligible = xaAirRaBmAndnot(cmask, cm);
      if ((eligible === 0n)) {
        return -1n;
      } else if ((tail(locs) === null)) {
        const i = head(locs);
        if (((!((eligible & al_wrap((1n << (i & 63n)))) === 0n)) &&
          al_truthy(xaAirRaLxFitsP(al_vec_ref(active, i), rs, s)))) {
          return i;
        } else {
          return -1n;
        }
      } else {
        const counts = (
          (nth(8n, locs) === null)
            ? locs
            : (() => {
              const a: bigint[] = new Array(al_idx(al_len(active))).fill(0n); // !unique
              return xaAirRaLxPartnerHist(locs, a);
            })()
        );
        return xaAirRaLxPartnerBest(reverse(locs), counts, eligible, active, rs, s, -1n, 0n);
      }
    }
  }
}

/** Prepends the register indices of the partners `ps` held in registers to `acc`. */
export function xaAirRaLxPartnerIdxs(ps: unknown, locMap: unknown, idxM: unknown, acc: unknown): unknown {
  if ((ps === null)) {
    return acc;
  } else {
    const l = locMap.get(head(ps));
    const i = (stringp(l) ? idxM.get(l) : null);
    return xaAirRaLxPartnerIdxs(tail(ps), locMap, idxM, ((i === null) ? acc : cons(i, acc)));
  }
}

/** Number of occurrences of register index `x` in a short partner list. */
export function xaAirRaLxCountEq(x: unknown, xs: unknown, k: unknown): unknown {
  if ((xs === null)) {
    return k;
  } else if ((x === head(xs))) {
    return xaAirRaLxCountEq(x, tail(xs), al_wrap((k + 1n)));
  } else {
    return xaAirRaLxCountEq(x, tail(xs), k);
  }
}

/** Count a large fan-in once in a dense register-indexed histogram. The vector is unique while building it. */
// local
/** @unique counts: !i64-vec, -> !i64-vec */
function xaAirRaLxPartnerHist(ps: unknown, counts: bigint[]): bigint[] {
  if ((ps === null)) {
    return counts;
  } else {
    const i = head(ps);
    const n = al_vec_ref(counts, i);
    return xaAirRaLxPartnerHist(tail(ps), i64VecSet(counts, i, al_wrap((n + 1n))));
  }
}

/**
 * Visit only the first occurrence of each eligible register. A strict count comparison preserves
 * the original edge order as the tie breaker, including when some candidate registers do not fit.
 */
export function xaAirRaLxPartnerBest(ps: unknown, all: unknown, eligible: unknown, active: unknown, rs: unknown, s: unknown, best: unknown, bestK: unknown): unknown {
  if (((ps === null) || (eligible === 0n))) {
    return best;
  } else {
    const i = head(ps);
    const bit = al_wrap((1n << (i & 63n)));
    if (((eligible & bit) === 0n)) {
      return xaAirRaLxPartnerBest(tail(ps), all, eligible, active, rs, s, best, bestK);
    } else {
      const k = (pairp(all) ? xaAirRaLxCountEq(i, all, 0n) : al_vec_ref(all, i));
      const restMask = al_wrap((eligible - bit));
      if (((k > bestK) && al_truthy(xaAirRaLxFitsP(al_vec_ref(active, i), rs, s)))) {
        return xaAirRaLxPartnerBest(tail(ps), all, restMask, active, rs, s, i, k);
      } else {
        return xaAirRaLxPartnerBest(tail(ps), all, restMask, active, rs, s, best, bestK);
      }
    }
  }
}

/**
 * Linear-scan context `(vec target clob-map allow-gc-p allow-raw-root-p names idx-map pools pool-masks csp-v pos-mask
 * caller-mask softv)`: the register numbering of `target`, the clobber structure's call/default-safepoint vector, its
 * explicit clobbers as position -> register mask (nil when none, or when `masks-p`: every record carries its clobber
 * mask) and its soft fixed-operand uses by register index (nil when none).
 */
export function xaAirRaLxContext(target: unknown, clobMap: unknown, allowGcP: unknown, allowRawRootP: unknown, masksP: unknown): unknown {
  const names = xaAirRaTgtRegNames(target);
  const idxM = xaAirRaTgtRegIdxMap(target);
  const expM = al_vec_ref(clobMap, 2n);
  const softM = ((al_len(clobMap) > 3n) ? al_vec_ref(clobMap, 3n) : null);
  return [
    target,
    clobMap,
    allowGcP,
    allowRawRootP,
    names,
    idxM,
    xaAirRaTgtIdxPoolsVec(target),
    xaAirRaTgtPoolMaskVec(target),
    al_vec_ref(clobMap, 1n),
    (
      (al_truthy(masksP) || (al_len(expM) === 0n))
        ? null
        : xaAirRaLxPosMasks(mapKeys(expM), expM, idxM, new Map())
    ),
    xaAirRaTgtCallerMask(target),
    (
      ((softM === null) || (al_len(softM) === 0n))
        ? null
        : xaAirRaLxSoftVec(0n, al_len(names), names, softM, null)
    )
  ];
}

/**
 * Adds the register bit of every numbered register in `regs` at each of its explicit clobber positions (`exp-m`:
 * register -> ascending position vector) to the position -> register mask map `m`.
 */
export function xaAirRaLxPosMasks(regs: unknown, expM: unknown, idxM: unknown, m: unknown): unknown {
  if ((regs === null)) {
    return m;
  } else {
    const i = idxM.get(head(regs));
    return xaAirRaLxPosMasks(tail(regs), expM, idxM, ((i === null) ? m : xaAirRaLxPosMasksV(expM.get(head(regs)), 0n, al_wrap((1n << (i & 63n))), m)));
  }
}

/** Adds register bit `bit` at every position of vector `v` from index `k`. */
export function xaAirRaLxPosMasksV(v: unknown, k: unknown, bit: unknown, m: unknown): unknown {
  if ((k >= al_len(v))) {
    return m;
  } else {
    const p = al_vec_ref(v, k);
    const c = m.get(p);
    return xaAirRaLxPosMasksV(v, al_wrap((k + 1n)), bit, mapPut(m, p, ((c === null) ? bit : (c | bit))));
  }
}

/** Vector of the soft fixed-operand `(pos . vid)` lists by register index (registers `names[i..n)`). */
export function xaAirRaLxSoftVec(i: unknown, n: unknown, names: unknown, softM: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return xaAirListToVec(reverse(acc));
  } else {
    return xaAirRaLxSoftVec(al_wrap((i + 1n)), n, names, softM, cons(softM.get(al_vec_ref(names, i)), acc));
  }
}

/**
 * Fixnum mask of the registers clobbered where `iv` is live across an instruction: its hole-aware crossed positions
 * against the calls and default safepoints (every caller-saved register) and the explicit per-position clobbers; a
 * span-only record (xp = `span`) falls back to the per-register span test.
 */
export function xaAirRaLxClobMask(iv: unknown, cx: unknown): unknown {
  const xp = xaAirRaIvXp(iv);
  if ((al_len(iv) > 16n)) {
    return al_vec_ref(iv, 16n);
  } else if ((xp === null)) {
    return 0n;
  } else if (al_eq(xp, sym("span"))) {
    return xaAirRaLxSpanMask(iv, al_vec_ref(cx, 1n), al_vec_ref(cx, 4n), 0n, 0n);
  } else {
    return xaAirRaLxXpMask(xp, al_vec_ref(cx, 8n), al_vec_ref(cx, 9n), al_vec_ref(cx, 10n), 0n);
  }
}

/**
 * Clobber mask over ascending crossed positions `xp` (`csp-v`: call/default-safepoint positions clobbering the caller
 * mask `caller`; `pos-mask`: explicit clobbers by position, or nil).
 */
export function xaAirRaLxXpMask(xp: unknown, cspV: unknown, posMask: unknown, caller: unknown, acc: unknown): unknown {
  if ((xp === null)) {
    return acc;
  } else {
    const p = head(xp);
    const a1 = (al_truthy(xaAirRaVecHasP(cspV, p)) ? (acc | caller) : acc);
    const pm = ((posMask === null) ? null : posMask.get(p));
    return xaAirRaLxXpMask(tail(xp), cspV, posMask, caller, ((pm === null) ? a1 : (a1 | pm)));
  }
}

/** Span-only clobber mask: bit i is set when xa-air-ra-reg-clobbered-p holds for register `names[i]` over the span. */
export function xaAirRaLxSpanMask(iv: unknown, clobMap: unknown, names: unknown, i: unknown, acc: unknown): unknown {
  if ((i >= al_len(names))) {
    return acc;
  } else {
    return xaAirRaLxSpanMask(iv, clobMap, names, al_wrap((i + 1n)), (
      al_truthy(xaAirRaRegClobberedP(al_vec_ref(names, i), al_vec_ref(iv, 2n), al_vec_ref(iv, 3n), clobMap))
        ? (acc | al_wrap((1n << (i & 63n))))
        : acc
    ));
  }
}

/**
 * Candidate pool number of an interval (nil: spill), indexing the target's pool vectors: 0 val crossing, 1 val, 2/3
 * raw crossing (without/with the root registers), 4/5 raw (without/with the root registers), 6 fp crossing, 7 fp,
 * 8 simd; must-spill intervals and SIMD values crossing a call or safepoint get none. Raw values crossing a call or
 * safepoint never use scratch or fp; `allow-raw-root-p` (no safepoints, no staging) unlocks the root registers.
 */
export function xaAirRaLxCandCode(iv: unknown, allowRawRootP: unknown): unknown {
  if (al_truthy(al_vec_ref(iv, 9n))) {
    return null;
  } else {
    const rk = xaAirRaRepKind(al_vec_ref(iv, 1n));
    const protectedP = al_or(al_vec_ref(iv, 4n), () => al_vec_ref(iv, 5n));
    if (al_eq(rk, sym("val"))) {
      if (al_truthy(protectedP)) {
        return 0n;
      } else {
        return 1n;
      }
    } else if (al_eq(rk, sym("raw-int"))) {
      if (al_truthy(protectedP)) {
        if (al_truthy(allowRawRootP)) {
          return 3n;
        } else {
          return 2n;
        }
      } else if (al_truthy(allowRawRootP)) {
        return 5n;
      } else {
        return 4n;
      }
    } else if (al_eq(rk, sym("fp"))) {
      if (al_truthy(protectedP)) {
        return 6n;
      } else {
        return 7n;
      }
    } else if (al_eq(rk, sym("simd"))) {
      if (al_truthy(protectedP)) {
        return null;
      } else {
        return 8n;
      }
    } else {
      return null;
    }
  }
}

/** Register index of name `r` when it is a candidate (mask `cmask`), else -1. */
export function xaAirRaLxCandIdx(r: unknown, idxM: unknown, cmask: unknown): unknown {
  if ((r === null)) {
    return -1n;
  } else {
    const i = idxM.get(r);
    if (((!(i === null)) && (!((cmask & al_wrap((1n << (i & 63n)))) === 0n)))) {
      return i;
    } else {
      return -1n;
    }
  }
}

/**
 * Evicts for `iv` into register index `ev` (xa-air-ra-lx-evict-and-take), spilling `iv` when `ev` is -1 or the eviction
 * is refused.
 */
export function xaAirRaLxEvictOrSpill(iv: unknown, rs: unknown, ev: unknown, cx: unknown, st: unknown): unknown {
  if ((ev < 0n)) {
    return xaAirRaLsSpillIv(iv, st);
  } else {
    const r = xaAirRaLxEvictAndTake(iv, rs, ev, al_vec_ref(al_vec_ref(cx, 4n), ev), st);
    if ((r === null)) {
      return xaAirRaLsSpillIv(iv, st);
    } else {
      return r;
    }
  }
}

/**
 * Linear-scan allocation step honoring must-spill, fixed hints, tied coalescing, edge-copy partners, entry-parameter
 * preferences, free registers and density eviction, in that order.
 */
export function xaAirRaLsStep(iv: unknown, cx: unknown, st: unknown): unknown {
  const s = al_vec_ref(iv, 2n);
  const code = xaAirRaLxCandCode(iv, al_vec_ref(cx, 3n));
  const cands = ((code === null) ? null : al_vec_ref(al_vec_ref(cx, 6n), code));
  if ((cands === null)) {
    return xaAirRaLsSpillIv(iv, st);
  } else if ((s < 0n)) {
    return xaAirRaLxAssign(iv, null, head(cands), al_vec_ref(al_vec_ref(cx, 4n), head(cands)), st);
  } else {
    return xaAirRaLxStepLive(iv, s, cands, al_vec_ref(al_vec_ref(cx, 7n), code), cx, st);
  }
}

/** ls-step for a referenced interval with candidate index list `cands` (mask `cmask`): the fixed hint first. */
export function xaAirRaLxStepLive(iv: unknown, s: unknown, cands: unknown, cmask: unknown, cx: unknown, st: unknown): unknown {
  const e = al_vec_ref(iv, 3n);
  const rs = xaAirRaIvRanges(iv);
  const cm = xaAirRaLxClobMask(iv, cx);
  const active = al_vec_ref(st, 1n);
  const names = al_vec_ref(cx, 4n);
  const fi = xaAirRaLxCandIdx(al_vec_ref(iv, 6n), al_vec_ref(cx, 5n), cmask);
  if (((fi >= 0n) && ((cm & al_wrap((1n << (fi & 63n)))) === 0n))) {
    if (al_truthy(xaAirRaLxFitsP(al_vec_ref(active, fi), rs, s))) {
      return xaAirRaLxAssign(iv, rs, fi, al_vec_ref(names, fi), st);
    } else {
      const alt = xaAirRaLxPickFree(cands, active, rs, s, cm, al_vec_ref(cx, 11n), al_vec_ref(iv, 0n));
      if ((alt >= 0n)) {
        return xaAirRaLxAssign(iv, rs, alt, al_vec_ref(names, alt), st);
      } else {
        const wm = xaAirRaLxWeights(st);
        const st1 = xaAirRaLxWithWeights(st, wm);
        const ivW = xaAirRaIvDensity(iv, wm);
        const fconf = xaAirRaLxConflict(al_vec_ref(active, fi), rs, s, null);
        const ev = (
          (xaAirRaEvictOneW(fconf, e, ivW, wm) >= 0n)
            ? fi
            : xaAirRaLxFindEvict(cands, active, rs, s, cm, e, ivW, wm, -1n, 0n, -1n)
        );
        return xaAirRaLxEvictOrSpill(iv, rs, ev, cx, st1);
      }
    }
  } else {
    return xaAirRaLxStepHints(iv, s, e, rs, cm, cands, cmask, cx, st);
  }
}

/**
 * Hint tiers after the fixed hint: the tied source's register (a pure copy may also share it), then the secondary tie's
 * (x86-64 commutative ops), then xa-air-ra-lx-step-rest.
 */
export function xaAirRaLxStepHints(iv: unknown, s: unknown, e: unknown, rs: unknown, cm: unknown, cands: unknown, cmask: unknown, cx: unknown, st: unknown): unknown {
  const active = al_vec_ref(st, 1n);
  const locMap = al_vec_ref(st, 0n);
  const names = al_vec_ref(cx, 4n);
  const idxM = al_vec_ref(cx, 5n);
  const tied = al_vec_ref(iv, 7n);
  const tloc = ((tied === null) ? null : locMap.get(tied));
  const ti = (stringp(tloc) ? xaAirRaLxCandIdx(tloc, idxM, cmask) : -1n);
  if (((ti >= 0n) &&
    ((cm & al_wrap((1n << (ti & 63n)))) === 0n) &&
    al_truthy((() => {
      const tocc = al_vec_ref(active, ti);
      return al_or(xaAirRaLxFitsP(tocc, rs, s), () => xaAirRaLxCopyFitsP(tocc, iv, rs, s));
    })()))) {
    return xaAirRaLxAssign(iv, rs, ti, al_vec_ref(names, ti), st);
  } else {
    const t2 = xaAirRaIvTied2(iv);
    const t2loc = ((t2 === null) ? null : locMap.get(t2));
    const t2i = (stringp(t2loc) ? xaAirRaLxCandIdx(t2loc, idxM, cmask) : -1n);
    if (((t2i >= 0n) &&
      ((cm & al_wrap((1n << (t2i & 63n)))) === 0n) &&
      al_truthy(xaAirRaLxFitsP(al_vec_ref(active, t2i), rs, s)))) {
      return xaAirRaLxAssign(iv, rs, t2i, al_vec_ref(names, t2i), st);
    } else {
      return xaAirRaLxStepRest(iv, s, e, rs, cm, cands, cmask, cx, st);
    }
  }
}

/**
 * Hint tiers after the ties: an edge-copy partner's register, the entry-parameter preference, then a free candidate,
 * else density eviction or a spill.
 */
export function xaAirRaLxStepRest(iv: unknown, s: unknown, e: unknown, rs: unknown, cm: unknown, cands: unknown, cmask: unknown, cx: unknown, st: unknown): unknown {
  const active = al_vec_ref(st, 1n);
  const names = al_vec_ref(cx, 4n);
  const idxM = al_vec_ref(cx, 5n);
  const pp = xaAirRaLxPartner(iv, cmask, active, rs, s, cm, al_vec_ref(st, 0n), idxM);
  if ((pp >= 0n)) {
    return xaAirRaLxAssign(iv, rs, pp, al_vec_ref(names, pp), st);
  } else {
    const pf = xaAirRaLxCandIdx(al_vec_ref(iv, 10n), idxM, cmask);
    if (((pf >= 0n) &&
      ((cm & al_wrap((1n << (pf & 63n)))) === 0n) &&
      al_truthy(xaAirRaLxFitsP(al_vec_ref(active, pf), rs, s)))) {
      return xaAirRaLxAssign(iv, rs, pf, al_vec_ref(names, pf), st);
    } else {
      const r = xaAirRaLxPickFree(cands, active, rs, s, cm, al_vec_ref(cx, 11n), al_vec_ref(iv, 0n));
      if ((r >= 0n)) {
        return xaAirRaLxAssign(iv, rs, r, al_vec_ref(names, r), st);
      } else {
        const wm = xaAirRaLxWeights(st);
        const st1 = xaAirRaLxWithWeights(st, wm);
        const ivW = xaAirRaIvDensity(iv, wm);
        const ev = xaAirRaLxFindEvict(cands, active, rs, s, cm, e, ivW, wm, -1n, 0n, -1n);
        return xaAirRaLxEvictOrSpill(iv, rs, ev, cx, st1);
      }
    }
  }
}

/** Drives the linear-scan allocator across all intervals sorted by start position. */
export function xaAirRaLsLoop(sortedIvs: unknown, cx: unknown, st: unknown): unknown {
  if ((sortedIvs === null)) {
    return st;
  } else {
    return xaAirRaLsLoop(tail(sortedIvs), cx, xaAirRaLsStep(head(sortedIvs), cx, st));
  }
}

/** Initial linear-scan state for `target` (one empty occupancy list per numbered register) with weight slot `wst`. */
export function xaAirRaLxInitSt(target: unknown, wst: unknown): unknown {
  return [new Map(), xaAirListToVec(xaAirRaLxNils(al_len(xaAirRaTgtRegNames(target)), null)), null, wst, 0n];
}

/** A list of `n` nils. */
export function xaAirRaLxNils(n: unknown, acc: unknown): unknown {
  if ((n <= 0n)) {
    return acc;
  } else {
    return xaAirRaLxNils(al_wrap((n - 1n)), cons(null, acc));
  }
}

/** Collects the set of all physical registers actually assigned to at least one vreg. */
export function xaAirRaCollectUsedRegsMap(vregs: readonly unknown[], i: bigint, n: bigint, locMap: ReadonlyMap<unknown, unknown>, usedM: XaAirRaStrSet): XaAirRaStrSet {
  if ((i >= n)) {
    return usedM;
  } else {
    const vid = al_vec_ref(al_vec_ref(vregs, i), 0n);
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
    const vid = al_vec_ref(al_vec_ref(vregs, i), 0n);
    const loc = locMap.get(vid);
    const nloc = (
      ((k > 0n) && al_truthy(xaAirRaGcSlotP(loc)))
        ? [sym("gc-slot"), al_wrap((k + nth(1n, loc)))]
        : loc
    );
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
    const vid = al_vec_ref(u, 1n);
    const con = al_vec_ref(u, 2n);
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
    const dvid = al_vec_ref(d, 1n);
    const con = al_vec_ref(d, 2n);
    const dpos = (al_eq(con, sym("early")) ? ipos : al_wrap((ipos + 1n)));
    const dloc = locMap.get(dvid);
    const inFlPost = xaAirRaInFlagPostSortedP(dpos, frCur);
    const acc1 = (
      (pairp(con) && al_eq(head(con), sym("tied")) && pairp(tail(con)))
        ? (() => {
          const uidx = nth(1n, con);
          if ((numberp(uidx) && (uidx >= 0n) && (uidx < xaListLen(uses)))) {
            const uvid = al_vec_ref(nth(uidx, uses), 1n);
            const uloc = locMap.get(uvid);
            if (al_equal(dloc, uloc)) {
              return acc;
            } else {
              return cons([ipos, dvid, sym("tied-copy"), dloc, uloc, inFlPre, sym("mov-noflags")], acc);
            }
          } else {
            return acc;
          }
        })()
        : acc
    );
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
    const uses = al_vec_ref(mi, 1n);
    const defs = al_vec_ref(mi, 2n);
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
    const minsts = al_vec_ref(blk, 4n);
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
 * - live-locs: ONLY locations of vregs truly live ACROSS ae-pos (inside one of their live ranges) (NEVER res-vids!)
 * - scrub-locs: locations of ALL val vregs born in closing-rid (regardless of linear position!)
 *               not live across ae-pos.
 */
export function xaAirRaLiveAcrossAeLocs(ivs: unknown, aePos: unknown, locMap: unknown, accM: unknown): unknown {
  if ((ivs === null)) {
    return accM;
  } else {
    const iv = head(ivs);
    const vid = al_vec_ref(iv, 0n);
    const rk = xaAirRaRepKind(al_vec_ref(iv, 1n));
    const s = al_vec_ref(iv, 2n);
    const liveP = ((s >= 0n) ? ((s < aePos) ? xaAirRaRangesAcrossP(xaAirRaIvRanges(iv), aePos) : null) : null);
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
    const vid = al_vec_ref(iv, 0n);
    const rk = xaAirRaRepKind(al_vec_ref(iv, 1n));
    const abRid = al_vec_ref(iv, 8n);
    const matchesRegion = (
      al_bool((!(abRid === null))) &&
      (al_bool((closingRid === null)) || al_bool((abRid === closingRid)))
    );
    if ((al_truthy(matchesRegion) &&
      al_eq(rk, sym("val")) &&
      (!(al_truthy(xaAirRaInListP(vid, resVids)))))) {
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
 * Returns the suffix of `ord` whose first block's linear span `[lo, hi)` contains `pos` (nil when none does).
 * Arena exits are visited in ascending position order, so each lookup resumes from the previous suffix (O(B + E)).
 */
export function xaAirRaFindPosBlkRest(ord: unknown, blkSpans: unknown, pos: unknown): unknown {
  if ((ord === null)) {
    return null;
  } else {
    const sp = blkSpans.get(head(ord));
    if (((!(sp === null)) && (pos >= head(sp)) && (pos < tail(sp)))) {
      return ord;
    } else {
      return xaAirRaFindPosBlkRest(tail(ord), blkSpans, pos);
    }
  }
}

/** Moves the pending arena-exit candidates read by `opnds` from `pend` into `live`; returns `(vec pend live)`. */
export function xaAirRaAeMarkUses(opnds: unknown, pend: unknown, live: unknown): unknown {
  if ((opnds === null)) {
    return [pend, live];
  } else {
    const v = al_vec_ref(head(opnds), 1n);
    if (pend.has(v)) {
      return xaAirRaAeMarkUses(tail(opnds), mapDel(pend, v), mapPut(live, v, true));
    } else {
      return xaAirRaAeMarkUses(tail(opnds), pend, live);
    }
  }
}

/** Drops the pending candidates redefined by `opnds` (block params or defs): they are dead on this path. */
export function xaAirRaAeKillVids(vids: unknown, pend: unknown): unknown {
  if ((vids === null)) {
    return pend;
  } else if (pend.has(head(vids))) {
    return xaAirRaAeKillVids(tail(vids), mapDel(pend, head(vids)));
  } else {
    return xaAirRaAeKillVids(tail(vids), pend);
  }
}

/**
 * Scans `minsts[i..n-1]` once for every pending candidate (uses before defs, like the exact checker), stopping early
 * when nothing is pending; returns `(vec pend live steps)`.
 */
export function xaAirRaAeMscan(minsts: unknown, i: unknown, n: unknown, pend: unknown, live: unknown, steps: unknown): unknown {
  if (((i >= n) || (al_len(pend) === 0n))) {
    return [pend, live, steps];
  } else {
    const mi = al_vec_ref(minsts, i);
    const ul = xaAirRaAeMarkUses(al_vec_ref(mi, 1n), pend, live);
    const p1 = xaAirRaAeKillVids(xaAirRaLivOpndsVids(al_vec_ref(mi, 2n), null), al_vec_ref(ul, 0n));
    return xaAirRaAeMscan(minsts, al_wrap((i + 1n)), n, p1, al_vec_ref(ul, 1n), al_wrap((steps + 1n)));
  }
}

/** Moves pending candidates read as sources by the outgoing edge-copy pairs `pairs` into `live`; returns `(vec pend live)`. */
export function xaAirRaAeMarkEcPairs(pairs: unknown, pend: unknown, live: unknown): unknown {
  if ((pairs === null)) {
    return [pend, live];
  } else {
    const v = tail(head(pairs));
    if (pend.has(v)) {
      return xaAirRaAeMarkEcPairs(tail(pairs), mapDel(pend, v), mapPut(live, v, true));
    } else {
      return xaAirRaAeMarkEcPairs(tail(pairs), pend, live);
    }
  }
}

/** Applies every outgoing edge-copy list of a block (they read at block end) to the pending set; returns `(vec pend live)`. */
export function xaAirRaAeMarkEcs(ecs: unknown, pend: unknown, live: unknown): unknown {
  if ((ecs === null)) {
    return [pend, live];
  } else {
    const r = xaAirRaAeMarkEcPairs(nth(1n, head(ecs)), pend, live);
    return xaAirRaAeMarkEcs(tail(ecs), al_vec_ref(r, 0n), al_vec_ref(r, 1n));
  }
}

/** Pushes `(succ . pend)` worklist entries for every successor of a block that still has pending candidates. */
export function xaAirRaAePushSuccs(succs: unknown, pend: unknown, wl: unknown): unknown {
  if ((succs === null)) {
    return wl;
  } else {
    return xaAirRaAePushSuccs(tail(succs), pend, cons(cons(head(succs), pend), wl));
  }
}

/** Returns the keys `ks` of a pending set that were not yet propagated through a block entry (`seen-b` may be nil). */
export function xaAirRaAeUnseen(ks: unknown, seenB: unknown, acc: unknown): unknown {
  if ((ks === null)) {
    return acc;
  } else if (((!(seenB === null)) && seenB.has(head(ks)))) {
    return xaAirRaAeUnseen(tail(ks), seenB, acc);
  } else {
    return xaAirRaAeUnseen(tail(ks), seenB, mapPut(acc, head(ks), true));
  }
}

/** Adds the keys `ks` to the per-block seen set `seen-b` (nil when empty). */
export function xaAirRaAeSeenAdd(ks: unknown, seenB: unknown): unknown {
  if ((ks === null)) {
    return seenB;
  } else {
    return xaAirRaAeSeenAdd(tail(ks), mapPut(((seenB === null) ? new Map() : seenB), head(ks), true));
  }
}

/**
 * Forward worklist of one arena exit's liveness pass: each `(bid . pend)` entry only propagates candidates not yet seen
 * at that block entry, so every (block, candidate) pair is scanned at most once. Returns `(vec live steps)`, or nil once
 * `steps` exceeds `budget` (the caller then falls back to the linear-span check).
 */
export function xaAirRaAePassLoop(blks: unknown, wl: unknown, seen: unknown, live: unknown, ncand: unknown, steps: unknown, budget: unknown): unknown {
  if (((wl === null) || (al_len(live) >= ncand))) {
    return [live, steps];
  } else if ((steps > budget)) {
    return null;
  } else {
    const ent = head(wl);
    const b = head(ent);
    const seenB = seen.get(b);
    const new_ = xaAirRaAeUnseen(mapKeys(tail(ent)), seenB, new Map());
    if ((al_len(new_) === 0n)) {
      return xaAirRaAePassLoop(blks, tail(wl), seen, live, ncand, al_wrap((steps + 1n)), budget);
    } else {
      const blk = al_vec_ref(blks, b);
      const seen1 = mapPut(seen, b, xaAirRaAeSeenAdd(mapKeys(new_), seenB));
      const p0 = xaAirRaAeKillVids(al_vec_ref(blk, 3n), new_);
      const minsts = al_vec_ref(blk, 4n);
      const sc = xaAirRaAeMscan(minsts, 0n, al_len(minsts), p0, live, al_wrap((steps + 1n)));
      const ec = xaAirRaAeMarkEcs(al_vec_ref(blk, 6n), al_vec_ref(sc, 0n), al_vec_ref(sc, 1n));
      const pend = al_vec_ref(ec, 0n);
      return xaAirRaAePassLoop(blks, ((al_len(pend) === 0n) ? tail(wl) : xaAirRaAePushSuccs(al_vec_ref(blk, 5n), pend, tail(wl))), seen1, al_vec_ref(ec, 1n), ncand, al_vec_ref(sc, 2n), budget);
    }
  }
}

/** Steps the active catch stack through `minsts[i..lim-1]` (before an arena exit) and returns `(cstk . ce-rem)`. */
export function xaAirRaAePostCstkPre(minsts: unknown, i: unknown, lim: unknown, cstk: unknown, ceRem: unknown): unknown {
  if ((i >= lim)) {
    return cons(cstk, ceRem);
  } else {
    const fl = xaAirRaMinstFlags(al_vec_ref(minsts, i));
    const ceHit = (pairp(ceRem) && al_bool((head(head(ceRem)) === i)));
    const ceNext = (al_truthy(ceHit) ? tail(ceRem) : ceRem);
    const cstk1 = (al_truthy(ceHit) ? cons(tail(head(ceRem)), cstk) : ((!((fl & 128n) === 0n)) ? (pairp(cstk) ? tail(cstk) : null) : cstk));
    return xaAirRaAePostCstkPre(minsts, al_wrap((i + 1n)), lim, cstk1, ceNext);
  }
}

/** Collects abnormal handler targets reachable from `minsts[i..n-1]` (strictly after an arena exit). */
export function xaAirRaAePostAbnSuf(minsts: unknown, i: unknown, n: unknown, cstk: unknown, ceRem: unknown, abnAcc: unknown): unknown {
  if ((i >= n)) {
    return abnAcc;
  } else {
    const mi = al_vec_ref(minsts, i);
    const fl = xaAirRaMinstFlags(mi);
    const ceHit = (pairp(ceRem) && al_bool((head(head(ceRem)) === i)));
    const ceNext = (al_truthy(ceHit) ? tail(ceRem) : ceRem);
    if (al_truthy(ceHit)) {
      const hid = tail(head(ceRem));
      return xaAirRaAePostAbnSuf(minsts, al_wrap((i + 1n)), n, cons(hid, cstk), ceNext, cons(hid, abnAcc));
    } else if ((!((fl & 128n) === 0n))) {
      return xaAirRaAePostAbnSuf(minsts, al_wrap((i + 1n)), n, (pairp(cstk) ? tail(cstk) : null), ceNext, abnAcc);
    } else if ((pairp(cstk) && ((!((fl & 2n) === 0n)) || al_equal(al_vec_ref(mi, 0n), "h.catch-ret")))) {
      return xaAirRaAePostAbnSuf(minsts, al_wrap((i + 1n)), n, cstk, ceNext, xaAppendFast(cstk, abnAcc));
    } else {
      return xaAirRaAePostAbnSuf(minsts, al_wrap((i + 1n)), n, cstk, ceNext, abnAcc);
    }
  }
}

/**
 * Exact successor list reachable strictly after instruction index `i0 - 1` (`h.arena.exit`) in a block carrying
 * abnormal catch edges: all normal successors plus handlers active at calls or catches in `minsts[i0..n-1]`.
 */
export function xaAirRaAePostSuccs(blk: unknown, inCstk: unknown, i0: unknown): unknown {
  const minsts = xaAirRaMblkMinsts(blk);
  const n = al_len(minsts);
  const iLim = ((i0 < 0n) ? 0n : ((i0 > n) ? n : i0));
  const pre = xaAirRaAePostCstkPre(minsts, 0n, iLim, inCstk, xaAirRaMblkCatchEnters(blk));
  const abn = xaAirRaAePostAbnSuf(minsts, iLim, n, head(pre), tail(pre), null);
  const ns = xaAirRaMblkNormSuccs(blk);
  if ((abn === null)) {
    return ns;
  } else {
    return xaAirRaIsetUnion(ns, xaAirRaIsetFromList(abn));
  }
}

/** Adds every vreg in `vids` not in `excl` to live map `m`. */
export function xaAirRaAeAddLiveVids(vids: unknown, excl: unknown, m: unknown): unknown {
  if ((vids === null)) {
    return m;
  } else if (excl.has(head(vids))) {
    return xaAirRaAeAddLiveVids(tail(vids), excl, m);
  } else {
    return xaAirRaAeAddLiveVids(tail(vids), excl, mapPut(m, head(vids), true));
  }
}

/** Adds edge-copy source vregs from `pairs` into live map `m`. */
export function xaAirRaAeAddEcPairs(pairs: unknown, m: unknown): unknown {
  if ((pairs === null)) {
    return m;
  } else {
    return xaAirRaAeAddEcPairs(tail(pairs), mapPut(m, tail(head(pairs)), true));
  }
}

/** Adds outgoing edge-copy sources for edges targeting any block in `ps-m` into live map `m`. */
export function xaAirRaAeAddEcs(ecs: unknown, psM: unknown, m: unknown): unknown {
  if ((ecs === null)) {
    return m;
  } else {
    const e = head(ecs);
    return xaAirRaAeAddEcs(tail(ecs), psM, (psM.has(nth(0n, e)) ? xaAirRaAeAddEcPairs(nth(1n, e), m) : m));
  }
}

/** Builds the exact live-out map for successors `succs` (excluding each successor's formal block parameters). */
export function xaAirRaAeSuccsLiveOut(succs: unknown, blks: unknown, nblks: unknown, liveIn: unknown, m: unknown): unknown {
  if ((succs === null)) {
    return m;
  } else {
    const s = head(succs);
    if (((s >= 0n) && (s < nblks) && (s < al_len(liveIn)))) {
      const lin = al_vec_ref(liveIn, s);
      const pm = xaAirRaWlSetLoop(al_vec_ref(al_vec_ref(blks, s), 3n), new Map());
      return xaAirRaAeSuccsLiveOut(tail(succs), blks, nblks, liveIn, xaAirRaAeAddLiveVids(lin, pm, m));
    } else {
      return xaAirRaAeSuccsLiveOut(tail(succs), blks, nblks, liveIn, m);
    }
  }
}

/** Backward live-set scan over `minsts[i..stop]` (from block end down to `stop = i_ae + 1`). */
export function xaAirRaAeBwdScan(minsts: unknown, i: unknown, stop: unknown, live: unknown): unknown {
  if ((i < stop)) {
    return live;
  } else {
    const mi = al_vec_ref(minsts, i);
    const __th_1 = live;
    const __th_2 = xaAirRaChkLiveKill(al_vec_ref(mi, 2n), __th_1);
    const __th_3 = xaAirRaChkLiveGen(al_vec_ref(mi, 1n), __th_2);
    return xaAirRaAeBwdScan(minsts, al_wrap((i - 1n)), stop, __th_3);
  }
}

/**
 * Exact locations of `val` vregs truly live across `h.arena.exit` at index `i-ae` in a block carrying abnormal catch
 * edges, excluding handlers that are no longer reachable from the block suffix `minsts[i-ae+1..n-1]`.
 */
export function xaAirRaAeExactLiveLocs(blks: unknown, bid: unknown, iAe: unknown, liveIn: unknown, cstkIn: unknown, locMap: unknown, vrepM: unknown): unknown {
  const blk = al_vec_ref(blks, bid);
  const minsts = al_vec_ref(blk, 4n);
  const n = al_len(minsts);
  const i0 = al_wrap((iAe + 1n));
  const ps = xaAirRaAePostSuccs(blk, cstkIn.get(bid), i0);
  const psM = xaAirRaWlSetLoop(ps, new Map());
  const lo0 = xaAirRaAeSuccsLiveOut(ps, blks, al_len(blks), liveIn, new Map());
  const lo1 = xaAirRaAeAddEcs(al_vec_ref(blk, 6n), psM, lo0);
  const liveAfter = xaAirRaAeBwdScan(minsts, al_wrap((n - 1n)), i0, lo1);
  const dset = (
    ((iAe >= 0n) && (iAe < n))
      ? xaAirRaChkLiveGen(al_vec_ref(al_vec_ref(minsts, iAe), 2n), new Map())
      : new Map()
  );
  return xaAirRaChkAeLiveLocs(mapKeys(liveAfter), dset, locMap, vrepM, new Map());
}

/** True when any `h.arena.exit` in `ae-list` resides in a block carrying abnormal catch edges (slot 9 present). */
export function xaAirRaAeAnyAbnP(aeList: unknown, blks: unknown, ordRem: unknown, blkSpans: unknown): unknown {
  if ((aeList === null)) {
    return null;
  } else {
    const ord1 = xaAirRaFindPosBlkRest(ordRem, blkSpans, nth(0n, head(aeList)));
    if ((ord1 === null)) {
      return xaAirRaAeAnyAbnP(tail(aeList), blks, ordRem, blkSpans);
    } else if (al_truthy(xaAirRaMblkHasNormSuccsP(al_vec_ref(blks, head(ord1))))) {
      return true;
    } else {
      return xaAirRaAeAnyAbnP(tail(aeList), blks, ord1, blkSpans);
    }
  }
}

/**
 * Builds the full-allocator scrub plan when at least one `h.arena.exit` shares a block with abnormal catch edges,
 * using exact post-exit suffix liveness there so dead arena-born roots are scrubbed after an earlier `h.catch.exit`.
 */
export function xaAirRaBuildScrubPlanAbn(aeList: unknown, blks: unknown, ordRem: unknown, blkSpans: unknown, ivs: unknown, locMap: unknown, target: unknown, liveIn: unknown, cstkIn: unknown, vrepM: unknown, acc: unknown): unknown {
  if ((aeList === null)) {
    return reverse(acc);
  } else {
    const ae = head(aeList);
    const aePos = nth(0n, ae);
    const resVids = nth(1n, ae);
    const closingRid = nth(2n, ae);
    const ord1 = xaAirRaFindPosBlkRest(ordRem, blkSpans, aePos);
    const aeBid = ((ord1 === null) ? null : head(ord1));
    const liveLocs = (
      ((!(aeBid === null)) && al_truthy(xaAirRaMblkHasNormSuccsP(al_vec_ref(blks, aeBid))))
        ? xaAirRaAeExactLiveLocs(blks, aeBid, al_wrap((al_wrap(al_div(al_wrap((aePos - head(blkSpans.get(aeBid)))), 2n)) - 1n)), liveIn, cstkIn, locMap, vrepM)
        : xaAirRaLiveAcrossAeLocs(ivs, aePos, locMap, new Map())
    );
    const scrubLocs = xaAirRaScrubLocsForAe(ivs, closingRid, resVids, liveLocs, locMap, target, new Map(), null);
    return xaAirRaBuildScrubPlanAbn(tail(aeList), blks, ((ord1 === null) ? ordRem : ord1), blkSpans, ivs, locMap, target, liveIn, cstkIn, vrepM, cons([aePos, scrubLocs], acc));
  }
}

/**
 * One exact forward liveness pass for ALL candidates `cands` (vid -> t) of the arena exit at `ae-pos` in block `ae-bid`:
 * scans the rest of the exit block from the instruction after the exit, then the reachable CFG (filtering abnormal
 * catch edges that are no longer reachable from the block suffix). Returns `(vec live steps)`, or nil on budget exhaust.
 */
export function xaAirRaAeLivePass(blks: unknown, aeBid: unknown, aeBs: unknown, aePos: unknown, cands: unknown, cstkIn: unknown, steps: unknown, budget: unknown): unknown {
  const blk = al_vec_ref(blks, aeBid);
  const minsts = al_vec_ref(blk, 4n);
  const n = al_len(minsts);
  const i0 = al_wrap(al_div(al_wrap((aePos - aeBs)), 2n));
  const sc = xaAirRaAeMscan(minsts, ((i0 < 0n) ? 0n : i0), n, cands, new Map(), al_wrap((steps + 1n)));
  const ec = xaAirRaAeMarkEcs(al_vec_ref(blk, 6n), al_vec_ref(sc, 0n), al_vec_ref(sc, 1n));
  const pend = al_vec_ref(ec, 0n);
  if ((al_len(pend) === 0n)) {
    return [al_vec_ref(ec, 1n), al_vec_ref(sc, 2n)];
  } else {
    const ps = (
      al_truthy(xaAirRaMblkHasNormSuccsP(blk))
        ? xaAirRaAePostSuccs(blk, cstkIn.get(aeBid), i0)
        : al_vec_ref(blk, 5n)
    );
    if ((ps === null)) {
      return [al_vec_ref(ec, 1n), al_vec_ref(sc, 2n)];
    } else {
      return xaAirRaAePassLoop(blks, xaAirRaAePushSuccs(ps, pend, null), new Map(), al_vec_ref(ec, 1n), al_len(cands), al_vec_ref(sc, 2n), budget);
    }
  }
}

/** Collects the `val` vregs whose linear span crosses `ae-pos` as `(vec cands vid->loc)` liveness candidates. */
export function xaAirRaAeSpanCands(ivs: unknown, aePos: unknown, locMap: unknown, cands: unknown, locs: unknown): unknown {
  if ((ivs === null)) {
    return [cands, locs];
  } else {
    const iv = head(ivs);
    const vid = al_vec_ref(iv, 0n);
    const s = al_vec_ref(iv, 2n);
    const loc = locMap.get(vid);
    if (((s >= 0n) &&
      (s < aePos) &&
      al_eq(xaAirRaRepKind(al_vec_ref(iv, 1n)), sym("val")) &&
      (!(loc === null)) &&
      al_truthy(xaAirRaRangesAcrossP(xaAirRaIvRanges(iv), aePos)))) {
      return xaAirRaAeSpanCands(tail(ivs), aePos, locMap, mapPut(cands, vid, true), mapPut(locs, vid, loc));
    } else {
      return xaAirRaAeSpanCands(tail(ivs), aePos, locMap, cands, locs);
    }
  }
}

/** Maps the live candidate vids `ks` to the set of their locations. */
export function xaAirRaAeLiveLocs(ks: unknown, locs: unknown, acc: unknown): unknown {
  if ((ks === null)) {
    return acc;
  } else {
    return xaAirRaAeLiveLocs(tail(ks), locs, mapPut(acc, locs.get(head(ks)), true));
  }
}

/** Total MIR instruction count of `blks[i..n-1]`, sizing the fast scrub-plan step budget. */
export function xaAirRaAeCountInsts(blks: unknown, i: unknown, n: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return acc;
  } else {
    return xaAirRaAeCountInsts(blks, al_wrap((i + 1n)), n, al_wrap((acc + al_wrap((1n + al_len(al_vec_ref(al_vec_ref(blks, i), 4n)))))));
  }
}

/**
 * Builds the `(ae-pos scrub-locs)` scrub plan for the fast allocator with exact forward liveness and catch-stack-aware
 * abnormal edge filtering (`cstk-in`), sharing one O(N) step budget across all exits.
 */
export function xaAirRaBuildScrubPlanFastCs(aeList: unknown, blks: unknown, ordRem: unknown, blkSpans: unknown, ivs: unknown, locMap: unknown, target: unknown, cstkIn: unknown, steps: unknown, budget: unknown, acc: unknown): unknown {
  if ((aeList === null)) {
    return reverse(acc);
  } else {
    const ae = head(aeList);
    const aePos = nth(0n, ae);
    const resVids = nth(1n, ae);
    const closingRid = nth(2n, ae);
    const ord1 = xaAirRaFindPosBlkRest(ordRem, blkSpans, aePos);
    const aeBid = ((ord1 === null) ? null : head(ord1));
    const cl = xaAirRaAeSpanCands(ivs, aePos, locMap, new Map(), new Map());
    const cands = al_vec_ref(cl, 0n);
    const pass = (
      ((aeBid === null) || (steps > budget) || (al_len(cands) === 0n))
        ? null
        : xaAirRaAeLivePass(blks, aeBid, head(blkSpans.get(aeBid)), aePos, cands, cstkIn, steps, budget)
    );
    const liveLocs = ((!(pass === null)) ? xaAirRaAeLiveLocs(mapKeys(al_vec_ref(pass, 0n)), al_vec_ref(cl, 1n), new Map()) : ((al_len(cands) === 0n) ? new Map() : xaAirRaLiveAcrossAeLocs(ivs, aePos, locMap, new Map())));
    const steps1 = ((!(pass === null)) ? al_vec_ref(pass, 1n) : (((aeBid === null) || (al_len(cands) === 0n)) ? steps : al_wrap((budget + 1n))));
    const scrubLocs = xaAirRaScrubLocsForAe(ivs, closingRid, resVids, liveLocs, locMap, target, new Map(), null);
    return xaAirRaBuildScrubPlanFastCs(tail(aeList), blks, ((ord1 === null) ? ordRem : ord1), blkSpans, ivs, locMap, target, cstkIn, steps1, budget, cons([aePos, scrubLocs], acc));
  }
}

/**
 * Builds the `(ae-pos scrub-locs)` scrub plan for the fast allocator with one exact forward liveness pass per arena exit,
 * so cold/catch siblings laid out after an exit never suppress its scrubs. All passes share one step budget linear in the
 * function size (keeping the fallback allocator strictly O(N)); exits left once it runs out use the linear-span check.
 */
export function xaAirRaBuildScrubPlanFast(aeList: unknown, blks: unknown, ordRem: unknown, blkSpans: unknown, ivs: unknown, locMap: unknown, target: unknown, steps: unknown, budget: unknown, acc: unknown): unknown {
  return xaAirRaBuildScrubPlanFastCs(aeList, blks, ordRem, blkSpans, ivs, locMap, target, new Map(), steps, budget, acc);
}

/**
 * Resolve edge-copies on all blocks using loc-map, tagging SIMD slots for class-safe cycle breaking
 * Re-tags raw stack slots belonging to `simd` vregs as `simd-slot` so parallel-copy resolution uses 16-byte temps.
 */
export function xaAirRaParcopyTagLoc(vid: unknown, loc: unknown, vrepM: unknown): unknown {
  if ((al_truthy(xaAirRaRawSlotP(loc)) && (!(vrepM === null)))) {
    const rep = xaAirRaVrepGet(vrepM, vid);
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
    const acc1 = xaAirRaResolveBlkEcs(al_vec_ref(blk, 6n), bid, locMap, vrepM, tmpReg, acc);
    return xaAirRaResolveAllParcopies(tail(ord), blks, locMap, vrepM, tmpReg, acc1);
  }
}

/** Shifts every `gc-slot` index in `loc-map` up by `k` to make room for saved-root GC slots. */
export function xaAirRaOffsetGcLocOnly(vregs: unknown, i: unknown, n: unknown, k: unknown, locMap: unknown): unknown {
  if ((i >= n)) {
    return locMap;
  } else {
    const vid = al_vec_ref(al_vec_ref(vregs, i), 0n);
    const loc = locMap.get(vid);
    if (al_truthy(xaAirRaGcSlotP(loc))) {
      return xaAirRaOffsetGcLocOnly(vregs, al_wrap((i + 1n)), n, k, mapPut(locMap, vid, [sym("gc-slot"), al_wrap((k + nth(1n, loc)))]));
    } else {
      return xaAirRaOffsetGcLocOnly(vregs, al_wrap((i + 1n)), n, k, locMap);
    }
  }
}

/** Builds a sparse vreg-ID map containing only `"simd"` entries for fast edge-copy slot tagging. */
export function xaAirRaBuildSimdVrepMap(vregs: unknown, i: unknown, n: unknown, m: unknown): unknown {
  if ((i >= n)) {
    return m;
  } else {
    const vr = al_vec_ref(vregs, i);
    const rep = al_vec_ref(vr, 2n);
    if (al_equal(rep, "simd")) {
      return xaAirRaBuildSimdVrepMap(vregs, al_wrap((i + 1n)), n, mapPut(m, al_vec_ref(vr, 0n), rep));
    } else {
      return xaAirRaBuildSimdVrepMap(vregs, al_wrap((i + 1n)), n, m);
    }
  }
}

/** Returns true if any block in `ord` carries parallel edge copies requiring resolution. */
export function xaAirRaHasAnyEcsP(ord: unknown, blks: unknown): unknown {
  if ((ord === null)) {
    return null;
  } else if ((!(al_vec_ref(al_vec_ref(blks, head(ord)), 6n) === null))) {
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
    return xaAirRaBuildVrepMap(vregs, al_wrap((i + 1n)), n, mapPut(m, al_vec_ref(vr, 0n), al_vec_ref(vr, 2n)));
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

/**
 * Adds save entry `ent` under every cold-safepoint position of `ps` (`csp-m`: the cold-safepoint position set, or nil
 * when every position of `ps` is known to be one).
 */
export function xaAirRaSaveAdd(ps: unknown, cspM: unknown, ent: unknown, m: unknown): unknown {
  if ((ps === null)) {
    return m;
  } else if (((cspM === null) || cspM.has(head(ps)))) {
    return xaAirRaSaveAdd(tail(ps), cspM, ent, mapPut(m, head(ps), cons(ent, m.get(head(ps)))));
  } else {
    return xaAirRaSaveAdd(tail(ps), cspM, ent, m);
  }
}

/**
 * Groups the intervals held in caller-saved registers (scratch or FP class) by the cold-safepoint positions they are
 * live across (hole-aware crossed positions, else the linear span, kept only inside a live range so a register shared
 * through lifetime holes is saved for the one vreg it holds there): `pos -> ((vid loc rk) ...)`. Span and compact
 * (`csp`) records draw their positions from `csp-v` itself; only an explicit crossed-position list needs the position
 * set `csp-m` of `csps`, built on first use (nil until then).
 */
export function xaAirRaSaveGroup(ivs: unknown, csps: unknown, cspM: unknown, cspV: unknown, locMap: unknown, target: unknown, m: unknown): unknown {
  if ((ivs === null)) {
    return m;
  } else {
    const iv = head(ivs);
    const xp0 = xaAirRaIvXp(iv);
    const xp = (al_eq(xp0, sym("crossed")) ? null : xp0);
    const vid = al_vec_ref(iv, 0n);
    const loc = ((xp === null) ? null : locMap.get(vid));
    if ((stringp(loc) &&
      (al_truthy(xaAirRaTgtIsScratchP(target, loc)) || al_truthy(xaAirRaTgtIsFpP(target, loc))))) {
      const listP = (al_bool((!(al_eq(xp, sym("span"))))) && al_bool((!(al_eq(xp, sym("csp"))))));
      const cm = ((al_truthy(listP) && (cspM === null)) ? xaAirRaWlSetLoop(csps, new Map()) : cspM);
      return xaAirRaSaveGroup(tail(ivs), csps, cm, cspV, locMap, target, xaAirRaSaveAdd(xaAirRaRangesKeepAcross((al_eq(xp, sym("span")) ? xaAirRaSpanCsps(cspV, al_vec_ref(iv, 2n), al_vec_ref(iv, 3n)) : (al_eq(xp, sym("csp")) ? xaAirRaXqCsps(xaAirRaIvRanges(iv), cspV, null) : xp)), xaAirRaIvRanges(iv), null), (al_truthy(listP) ? cm : null), [vid, loc, xaAirRaRepKind(al_vec_ref(iv, 1n))], m));
    } else {
      return xaAirRaSaveGroup(tail(ivs), csps, cspM, cspV, locMap, target, m);
    }
  }
}

/** The positions of ascending `ps` lying strictly inside some range of `rs`, in order. */
export function xaAirRaRangesKeepAcross(ps: unknown, rs: unknown, acc: unknown): unknown {
  if (((ps === null) || (rs === null))) {
    return reverse(acc);
  } else if ((tail(head(rs)) <= head(ps))) {
    return xaAirRaRangesKeepAcross(ps, tail(rs), acc);
  } else if ((head(head(rs)) >= head(ps))) {
    return xaAirRaRangesKeepAcross(tail(ps), rs, acc);
  } else {
    return xaAirRaRangesKeepAcross(tail(ps), rs, cons(head(ps), acc));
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
    const grp = xaAirRaSaveGroup(ivs, csps, null, xaAirListToVec(csps), locMap, target, new Map());
    if ((al_len(grp) === 0n)) {
      return [null, 0n, 0n];
    } else {
      return xaAirRaSavePlanLoop(csps, grp, gcBase, rawBase, 0n, 0n, null);
    }
  }
}

/** Callee-saved registers of `regs` (canonical order kept) set in the linear scan's used-register mask. */
export function xaAirRaFilterMaskUsed(regs: unknown, idxM: unknown, mask: unknown, acc: unknown): unknown {
  if ((regs === null)) {
    return reverse(acc);
  } else {
    const i = idxM.get(head(regs));
    return xaAirRaFilterMaskUsed(tail(regs), idxM, mask, (
      ((!(i === null)) && (!((mask & al_wrap((1n << (i & 63n)))) === 0n)))
        ? cons(head(regs), acc)
        : acc
    ));
  }
}

/** Computes final GC/raw frame layout, shifts GC slots past saved roots, lowers constraints, and builds scrub/parcopy plans. */
export function xaAirRaFinalizeFrameAndResOpts(mode: unknown, mfn: unknown, target: unknown, order: unknown, ivinfo: unknown, ivs: unknown, locMap: unknown, gcNext: unknown, rawNext: unknown, rawSizes: unknown, skipParcopyP: unknown, needMovesP: unknown): unknown {
  return xaAirRaFinalizeFrameAndResUsed(mode, mfn, target, order, ivinfo, ivs, locMap, gcNext, rawNext, rawSizes, skipParcopyP, needMovesP, null);
}

/**
 * xa-air-ra-finalize-frame-and-res-opts with the linear scan's used-register mask `used-mask` (nil: derive the used
 * registers from `loc-map`).
 */
export function xaAirRaFinalizeFrameAndResUsed(mode: unknown, mfn: unknown, target: unknown, order: unknown, ivinfo: unknown, ivs: unknown, locMap: unknown, gcNext: unknown, rawNext: unknown, rawSizes: unknown, skipParcopyP: unknown, needMovesP: unknown, usedMask: unknown): unknown {
  return xaAirRaFinalizeFrameAndResLive(mode, mfn, target, order, ivinfo, ivs, locMap, gcNext, rawNext, rawSizes, skipParcopyP, needMovesP, usedMask, null);
}

/** Frame finalizer with optional `live-in` table for exact post-`h.arena.exit` scrubbing in catch-bearing blocks. */
export function xaAirRaFinalizeFrameAndResLive(mode: unknown, mfn: unknown, target: unknown, order: unknown, ivinfo: unknown, ivs: unknown, locMap: unknown, gcNext: unknown, rawNext: unknown, rawSizes: unknown, skipParcopyP: unknown, needMovesP: unknown, usedMask: unknown, liveIn: unknown): unknown {
  const vregs = al_vec_ref(mfn, 2n);
  const nv = al_len(vregs);
  const blks = al_vec_ref(mfn, 3n);
  const hasCatch = al_bool((!(al_vec_ref(mfn, 5n) === null)));
  const hasSp = (
    (!(al_vec_ref(mfn, 4n) === null))
      ? true
      : (
        (!(xaAirRaIvinfoSafepoints(ivinfo) === null))
          ? true
          : (
            (!(xaAirRaIvinfoCsps(ivinfo) === null))
              ? true
              : (al_truthy(hasCatch) ? hasCatch : al_bool((gcNext > 0n)))
          )
      )
  );
  const usedM = (
    (al_truthy(hasCatch) || numberp(usedMask))
      ? null
      : xaAirRaCollectUsedRegsMap(vregs, 0n, nv, locMap, new Map())
  );
  const idxM = xaAirRaTgtRegIdxMap(target);
  const savedRootNames = (al_truthy(hasCatch) ? xaAirRaTgtRoot(target) : (numberp(usedMask) ? xaAirRaFilterMaskUsed(xaAirRaTgtRoot(target), idxM, usedMask, null) : xaAirRaFilterOrderedUsed(xaAirRaTgtRoot(target), usedM, null)));
  const savedRawsave = (al_truthy(hasCatch) ? xaAirRaTgtRawsave(target) : (numberp(usedMask) ? xaAirRaFilterMaskUsed(xaAirRaTgtRawsave(target), idxM, usedMask, null) : xaAirRaFilterOrderedUsed(xaAirRaTgtRawsave(target), usedM, null)));
  const savedFpsave = (al_truthy(hasCatch) ? xaAirRaTgtFpsave(target) : (numberp(usedMask) ? xaAirRaFilterMaskUsed(xaAirRaTgtFpsave(target), idxM, usedMask, null) : xaAirRaFilterOrderedUsed(xaAirRaTgtFpsave(target), usedM, null)));
  const kRoots = xaListLen(savedRootNames);
  const countedP = al_bool((!(hasSp === null)));
  const kShift = (al_truthy(countedP) ? kRoots : 0n);
  const splan = xaAirRaBuildSavePlan(xaAirRaIvinfoCsps(ivinfo), ivs, locMap, target, al_wrap((kShift + gcNext)), rawNext);
  const _splanOk = (
    ((!al_truthy(countedP)) && (nth(1n, splan) > 0n))
      ? (() => { throw new Error("air-ra: cold-safepoint GC save slots need a counted frame"); })()
      : null
  );
  const gcNextS = al_wrap((gcNext + nth(1n, splan)));
  const rawNextS = al_wrap((rawNext + nth(2n, splan)));
  const locPair = (
    al_truthy(needMovesP)
      ? xaAirRaOffsetGcLocMap(vregs, 0n, nv, kShift, locMap, new Map(), null)
      : cons(
        (
          ((kShift > 0n) && (gcNext > 0n))
            ? xaAirRaOffsetGcLocOnly(vregs, 0n, nv, kShift, locMap)
            : locMap
        ),
        null
      )
  );
  const finalLocMap = head(locPair);
  const finalLocVec = tail(locPair);
  const align = xaAirRaTgtStackAlign(target);
  const nGcRaw = (al_truthy(countedP) ? al_wrap((kRoots + gcNextS)) : 0n);
  const nGcSlots = (
    (al_truthy(countedP) && (align === 16n) && (al_mod(al_wrap((1n + nGcRaw)), 2n) === 1n))
      ? al_wrap((nGcRaw + 1n))
      : nGcRaw
  );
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
  const moves = (
    al_truthy(needMovesP)
      ? xaAirRaLowerConstraintsBlks(blks, order, blkSpans, finalLocMap, flagRanges, null)
      : null
  );
  const aeList = xaAirRaIvinfoArenaExits(ivinfo);
  const scrubPlan = ((aeList === null) ? null : (al_eq(mode, sym("fast")) ? (() => {
    const cstkIn = (
      al_truthy(xaAirRaAeAnyAbnP(aeList, blks, order, blkSpans))
        ? nth(3n, xaAirRaArenaCfgProbe(blks))
        : new Map()
    );
    return xaAirRaBuildScrubPlanFastCs(aeList, blks, order, blkSpans, ivs, finalLocMap, target, cstkIn, 0n, al_wrap((4096n + al_wrap((64n * xaAirRaAeCountInsts(blks, 0n, al_len(blks), 0n))))), null);
  })() : (((!(liveIn === null)) && al_truthy(xaAirRaAeAnyAbnP(aeList, blks, order, blkSpans))) ? xaAirRaBuildScrubPlanAbn(aeList, blks, order, blkSpans, ivs, finalLocMap, target, liveIn, nth(3n, xaAirRaArenaCfgProbe(blks)), xaAirRaBuildVrepMap(vregs, 0n, nv, new Map()), null) : xaAirRaBuildScrubPlan(aeList, ivs, finalLocMap, target, null))));
  const parcopies = (
    (al_truthy(skipParcopyP) || (!(al_truthy(xaAirRaHasAnyEcsP(order, blks)))))
      ? null
      : (() => {
        const resv = xaAirRaTgtReserved(target);
        const tmpReg = ((resv === null) ? "r11" : head(resv));
        const vrepM = xaAirRaBuildSimdVrepMap(vregs, 0n, nv, new Map());
        return xaAirRaResolveAllParcopies(order, blks, finalLocMap, vrepM, tmpReg, null);
      })()
  );
  return [
    sym("ra-result"),
    mode,
    xaAirRaTgtName(target),
    finalLocMap,
    finalLocVec,
    countedP,
    nGcSlots,
    savedRoots,
    savedRawsave,
    savedFpsave,
    rawBytes,
    totalFrameBytes,
    scrubPlan,
    parcopies,
    moves,
    order,
    ivinfo,
    nth(0n, splan)
  ];
}

/** Finalizes frame layout and RA result with optional parcopy skipping while always building move lists. */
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
    const opstr = al_str(xaAirInstOp(inst));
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
  const blks = al_vec_ref(mfn, 3n);
  if ((!(al_len(blks) === 1n))) {
    return null;
  } else {
    const blk0 = al_vec_ref(blks, 0n);
    return (
      al_bool((al_vec_ref(blk0, 5n) === null)) &&
      (
        al_bool((al_vec_ref(blk0, 6n) === null)) &&
        (al_bool((al_vec_ref(mfn, 5n) === null)) && al_bool((!(al_truthy(al_vec_ref(blk0, 7n))))))
      )
    );
  }
}

/** Returns true if a call has any overflow/unfixed use operand requiring backend staging slots. */
export function xaAirRaUsesHasUnfixedP(uses: unknown): unknown {
  if ((uses === null)) {
    return null;
  } else {
    const con = al_vec_ref(head(uses), 2n);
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
    const op = al_vec_ref(mi, 0n);
    const fl = al_vec_ref(mi, 4n);
    if ((al_equal(op, "tailcall.clo") ||
      (al_equal(op, "tailcall.rt") &&
        ((!((fl & 1n) === 0n)) || al_truthy(xaAirRaUsesHasUnfixedP(al_vec_ref(mi, 1n))))) ||
      (al_equal(op, "trap") && (!((fl & 1n) === 0n))) ||
      al_equal(op, "call.clo") ||
      (al_equal(op, "call.rt") && al_truthy(xaAirRaUsesHasUnfixedP(al_vec_ref(mi, 1n)))) ||
      al_equal(op, "h.mv.call") ||
      al_equal(op, "h.arena.exit") ||
      al_equal(op, "h.clo.new") ||
      al_equal(op, "l.alloc") ||
      al_equal(op, "l.alloc.fill"))) {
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
    const minsts = al_vec_ref(al_vec_ref(blks, i), 4n);
    if (al_truthy(xaAirRaInstsMayStageP(minsts, 0n, al_len(minsts)))) {
      return true;
    } else {
      return xaAirRaBlksMayStageP(blks, al_wrap((i + 1n)), n);
    }
  }
}

/** Returns true if the MIR function contains ops that may stage through root-reserved areas. */
export function xaAirRaMfnMayStageP(mfn: unknown): unknown {
  const blks = al_vec_ref(mfn, 3n);
  return xaAirRaBlksMayStageP(blks, 0n, al_len(blks));
}

/** True when no vreg used by minsts[i..n) is live into the block (each use reads a value defined earlier in it). */
export function xaAirRaMinstsNoLiveInP(minsts: unknown, i: unknown, n: unknown, defs: unknown): unknown {
  if ((i >= n)) {
    return true;
  } else {
    const mi = al_vec_ref(minsts, i);
    if (al_truthy(xaAirRaOpndsDefinedP(al_vec_ref(mi, 1n), defs))) {
      return xaAirRaMinstsNoLiveInP(minsts, al_wrap((i + 1n)), n, xaAirRaOpndsAddDefs(al_vec_ref(mi, 2n), defs));
    } else {
      return null;
    }
  }
}

/** True when every operand's vreg is in the `defs` set. */
export function xaAirRaOpndsDefinedP(opnds: unknown, defs: unknown): unknown {
  if ((opnds === null)) {
    return true;
  } else if (defs.has(al_vec_ref(head(opnds), 1n))) {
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
    return xaAirRaOpndsAddDefs(tail(opnds), mapPut(defs, al_vec_ref(head(opnds), 1n), true));
  }
}

/**
 * A non-entry, non-handler cold block with no successors, parameters or live-in vregs (an error exit such as a
 * never-returning runtime call then `ret nil`, or a bare `trap`): moving it to the end lengthens no live interval.
 */
export function xaAirRaSinkableExitP(blk: unknown, bid: unknown, coldV: unknown): unknown {
  return (
    (!(bid === 0n))
      ? (
        (al_vec_ref(blk, 5n) === null)
          ? (
            (al_vec_ref(blk, 3n) === null)
              ? (
                (!(al_truthy(al_vec_ref(blk, 7n))))
                  ? (
                    al_truthy(al_vec_ref(coldV, bid))
                      ? (() => {
                        const minsts = al_vec_ref(blk, 4n);
                        return xaAirRaMinstsNoLiveInP(minsts, 0n, al_len(minsts), new Map());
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
  );
}

/** Stable partition of a block order into the kept blocks followed by the sinkable exit blocks. */
export function xaAirRaSinkExitsLoop(ord: unknown, blks: unknown, coldV: unknown, keep: unknown, sink: unknown): unknown {
  if ((ord === null)) {
    if ((sink === null)) {
      return reverse(keep);
    } else {
      return xaAppendFast(reverse(keep), reverse(sink));
    }
  } else {
    const bid = head(ord);
    if (al_truthy(xaAirRaSinkableExitP(al_vec_ref(blks, bid), bid, coldV))) {
      return xaAirRaSinkExitsLoop(tail(ord), blks, coldV, keep, cons(bid, sink));
    } else {
      return xaAirRaSinkExitsLoop(tail(ord), blks, coldV, cons(bid, keep), sink);
    }
  }
}

/**
 * RA/emission block order: reverse postorder with use-free cold exits last (their calls leave hot intervals) and cold
 * traps reading live values right after their only predecessor (e.g. a failed parameter guard ends its live range).
 */
export function xaAirRaLinOrder(mfn: unknown): unknown {
  const blks = al_vec_ref(mfn, 3n);
  const coldV = xaAirRaRpoColdVecLoop(blks, 0n, al_len(blks), null);
  const ord0 = xaAirRaSinkExitsLoop(xaAirRaRpoOrderCv(mfn, coldV), blks, coldV, null, null);
  const cands = xaAirRaTrapCands(ord0, blks, coldV, null);
  if ((cands === null)) {
    return ord0;
  } else {
    const nb = al_len(blks);
    const want = xaAirRaLivWlInit(cands, nb);
    const preds = xaAirRaUniquePredsLoop(blks, 0n, nb, want, new Map());
    const e0 = xaAirRaBsetNew(nb);
    const hm = xaAirRaTrapHoistMap(ord0, blks, want, preds, coldV, e0, e0, new Map(), 0n);
    if ((al_vec_ref(hm, 0n) === 0n)) {
      return ord0;
    } else {
      return xaAirRaHoistTrapsLoop(ord0, al_vec_ref(hm, 1n), al_vec_ref(hm, 2n), al_vec_ref(hm, 3n), null);
    }
  }
}

/**
 * Maps each block id of the block set `want` (xa-air-ra-bset-new) to its only predecessor, or -1 when it has several
 * (from every block's successor list).
 */
export function xaAirRaUniquePredsLoop(blks: unknown, i: unknown, n: unknown, want: unknown, m: unknown): unknown {
  if ((i >= n)) {
    return m;
  } else {
    return xaAirRaUniquePredsLoop(blks, al_wrap((i + 1n)), n, want, xaAirRaUniquePredsSuccs(al_vec_ref(al_vec_ref(blks, i), 5n), i, n, want, m));
  }
}

/**
 * Records predecessor `p` for each successor in `succs` that is a block id below `n` in the block set `want` (a second
 * distinct predecessor turns the entry into -1).
 */
export function xaAirRaUniquePredsSuccs(succs: unknown, p: unknown, n: unknown, want: unknown, m: unknown): unknown {
  if ((succs === null)) {
    return m;
  } else {
    const s = head(succs);
    if ((!((s >= 0n) && (s < n) && al_truthy(xaAirRaBsetHas(want, s))))) {
      return xaAirRaUniquePredsSuccs(tail(succs), p, n, want, m);
    } else {
      const cur = m.get(s);
      return xaAirRaUniquePredsSuccs(tail(succs), p, n, want, ((cur === null) ? mapPut(m, s, p) : ((cur === p) ? m : mapPut(m, s, -1n))));
    }
  }
}

/**
 * The blocks of `ord` passing the predecessor-independent tests of xa-air-ra-hoistable-trap-p (cold `trap` exits
 * without successors, parameters or handler role), consed onto `acc`.
 */
export function xaAirRaTrapCands(ord: unknown, blks: unknown, coldV: unknown, acc: unknown): unknown {
  if ((ord === null)) {
    return acc;
  } else {
    const bid = head(ord);
    const blk = al_vec_ref(blks, bid);
    const minsts = al_vec_ref(blk, 4n);
    const nm = al_len(minsts);
    return xaAirRaTrapCands(tail(ord), blks, coldV, (
      ((!(bid === 0n)) &&
        (nm > 0n) &&
        al_truthy(al_vec_ref(coldV, bid)) &&
        (al_vec_ref(blk, 5n) === null) &&
        (al_vec_ref(blk, 3n) === null) &&
        (!(al_truthy(al_vec_ref(blk, 7n)))) &&
        al_equal(al_vec_ref(al_vec_ref(minsts, al_wrap((nm - 1n))), 0n), "trap"))
        ? cons(bid, acc)
        : acc
    ));
  }
}

/**
 * A cold `trap` exit reading live-in values, with one predecessor, no successors, parameters or handler role, and
 * no call/safepoint/arena/catch op (flags 243): moving it after its predecessor makes no interval cross a call.
 */
export function xaAirRaHoistableTrapP(blk: unknown, bid: unknown, preds: unknown, coldV: unknown): unknown {
  const minsts = al_vec_ref(blk, 4n);
  const nm = al_len(minsts);
  const tm = ((nm > 0n) ? al_vec_ref(minsts, al_wrap((nm - 1n))) : null);
  const p = preds.get(bid);
  return (
    (!(bid === 0n))
      ? (
        (!(tm === null))
          ? (
            al_equal(al_vec_ref(tm, 0n), "trap")
              ? (
                (al_vec_ref(blk, 5n) === null)
                  ? (
                    (al_vec_ref(blk, 3n) === null)
                      ? (
                        (!(al_truthy(al_vec_ref(blk, 7n))))
                          ? (
                            al_truthy(al_vec_ref(coldV, bid))
                              ? (
                                numberp(p) &&
                                (
                                  al_bool((p >= 0n)) &&
                                  (
                                    al_bool((!(al_truthy(xaAirRaMinstsFlagP(minsts, 0n, nm, 243n))))) &&
                                    al_bool((!(al_truthy(xaAirRaMinstsNoLiveInP(minsts, 0n, nm, new Map())))))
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

/** True when some MIR instruction in minsts[i..n) has a bit of `mask` set in its flags. */
export function xaAirRaMinstsFlagP(minsts: unknown, i: unknown, n: unknown, mask: unknown): unknown {
  if ((i >= n)) {
    return null;
  } else if ((!((al_vec_ref(al_vec_ref(minsts, i), 4n) & mask) === 0n))) {
    return true;
  } else {
    return xaAirRaMinstsFlagP(minsts, al_wrap((i + 1n)), n, mask);
  }
}

/**
 * Hoisted trap blocks of `ord` as `(vec k hs ps pm)`: their count `k`, their block set `hs`, the block set `ps` of the
 * predecessors to place traps right after and, per such predecessor, the traps (`pm`); only the candidate blocks of the
 * block set `want` (xa-air-ra-trap-cands) can pass xa-air-ra-hoistable-trap-p.
 */
export function xaAirRaTrapHoistMap(ord: unknown, blks: unknown, want: unknown, preds: unknown, coldV: unknown, hs: unknown, ps: unknown, pm: unknown, k: unknown): unknown {
  if ((ord === null)) {
    return [k, hs, ps, pm];
  } else {
    const bid = head(ord);
    if ((al_truthy(xaAirRaBsetHas(want, bid)) &&
      al_truthy(xaAirRaHoistableTrapP(al_vec_ref(blks, bid), bid, preds, coldV)))) {
      const p = preds.get(bid);
      return xaAirRaTrapHoistMap(tail(ord), blks, want, preds, coldV, xaAirRaBsetAdd(hs, bid), (al_truthy(xaAirRaBsetHas(ps, p)) ? ps : xaAirRaBsetAdd(ps, p)), mapPut(pm, p, cons(bid, pm.get(p))), al_wrap((k + 1n)));
    } else {
      return xaAirRaTrapHoistMap(tail(ord), blks, want, preds, coldV, hs, ps, pm, k);
    }
  }
}

/**
 * Rebuilds the block order without the hoisted traps (block set `hs`), placing each predecessor's traps (`pm`, keyed
 * by the block set `ps`) right after it.
 */
export function xaAirRaHoistTrapsLoop(ord: unknown, hs: unknown, ps: unknown, pm: unknown, acc: unknown): unknown {
  if ((ord === null)) {
    return reverse(acc);
  } else {
    const bid = head(ord);
    if (al_truthy(xaAirRaBsetHas(hs, bid))) {
      return xaAirRaHoistTrapsLoop(tail(ord), hs, ps, pm, acc);
    } else {
      const hl = (al_truthy(xaAirRaBsetHas(ps, bid)) ? pm.get(bid) : null);
      return xaAirRaHoistTrapsLoop(tail(ord), hs, ps, pm, ((hl === null) ? cons(bid, acc) : xaAppendFast(hl, cons(bid, acc))));
    }
  }
}

/** Main full linear-scan register allocator: runs RPO, liveness (with fast-mode DoS fallback), intervals, allocation, and frame finalization. */
export function xaAirRaAllocateOpts(mfn: unknown, target: unknown, needMovesP: unknown): unknown {
  if (al_truthy(xaAirRaSingleBlkP(mfn))) {
    const order = [0n];
    const emptyV = xaAirListToVec([null]);
    const ivinfo = xaAirRaBuildIntervalsTgt(mfn, order, emptyV, emptyV, true, target);
    const ivs = xaAirRaPreferEntryParams(xaAirRaIvinfoIvs(ivinfo), mfn, target);
    const sortedIvs = xaAirRaSort(ivs, sym("iv-start"));
    const clobMap = xaAirRaClobMapWithSoft(xaAirRaIvinfoClobMap(ivinfo), xaAirRaIvinfoSoft(ivinfo));
    const allowGcP = (
      al_bool((!(al_vec_ref(mfn, 4n) === null))) ||
      (
        al_bool((!(xaAirRaIvinfoSafepoints(ivinfo) === null))) ||
        al_bool((!(xaAirRaIvinfoCsps(ivinfo) === null)))
      )
    );
    const allowRawRootP = (al_bool((!al_truthy(allowGcP))) && al_bool((!al_truthy(xaAirRaMfnMayStageP(mfn)))));
    const st = xaAirRaLsLoop(sortedIvs, xaAirRaLxContext(target, clobMap, allowGcP, allowRawRootP, true), xaAirRaLxInitSt(target, null));
    const homes = xaAirRaLxSpillHomes(st, allowGcP);
    return xaAirRaFinalizeFrameAndResUsed(sym("full"), mfn, target, order, ivinfo, ivs, al_vec_ref(homes, 0n), al_vec_ref(homes, 1n), al_vec_ref(homes, 2n), al_vec_ref(homes, 3n), true, needMovesP, al_vec_ref(st, 4n));
  } else {
    const order = xaAirRaLinOrder(mfn);
    const liv = xaAirRaLiveness(mfn, order, 0n);
    if ((!(nth(3n, liv) === null))) {
      return xaAirRaAllocateFastOpts(mfn, target, needMovesP);
    } else {
      const liveIn = nth(0n, liv);
      const liveOut = nth(1n, liv);
      const hasArenaP = ((xaListLen(liv) > 4n) ? nth(4n, liv) : true);
      const ivinfo = xaAirRaBuildIntervalsTgtOpt(mfn, order, liveIn, liveOut, null, target, hasArenaP);
      const ivs = xaAirRaPreferEntryParams(xaAirRaIvinfoIvs(ivinfo), mfn, target);
      const sortedIvs = xaAirRaSort(ivs, sym("iv-start"));
      const clobMap = xaAirRaClobMapWithSoft(xaAirRaIvinfoClobMap(ivinfo), xaAirRaIvinfoSoft(ivinfo));
      const allowGcP = (
        al_bool((!(al_vec_ref(mfn, 4n) === null))) ||
        (
          al_bool((!(al_vec_ref(mfn, 5n) === null))) ||
          (
            al_bool((!(xaAirRaIvinfoSafepoints(ivinfo) === null))) ||
            al_bool((!(xaAirRaIvinfoCsps(ivinfo) === null)))
          )
        )
      );
      const allowRawRootP = (al_bool((!al_truthy(allowGcP))) && al_bool((!al_truthy(xaAirRaMfnMayStageP(mfn)))));
      const st = xaAirRaLsLoop(sortedIvs, xaAirRaLxContext(target, clobMap, allowGcP, allowRawRootP, true), xaAirRaLxInitSt(target, [sym("lazy"), order, al_vec_ref(mfn, 3n), al_vec_ref(mfn, 2n)]));
      const homes = xaAirRaLxSpillHomes(st, allowGcP);
      return xaAirRaFinalizeFrameAndResLive(sym("full"), mfn, target, order, ivinfo, ivs, al_vec_ref(homes, 0n), al_vec_ref(homes, 1n), al_vec_ref(homes, 2n), al_vec_ref(homes, 3n), null, needMovesP, al_vec_ref(st, 4n), liveIn);
    }
  }
}

/** Full linear-scan register allocator entry point with move-list generation enabled. */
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
    const vid = al_vec_ref(u, 1n);
    const con = al_vec_ref(u, 2n);
    const db = defBlk.get(vid);
    const crossP = (al_bool((db === null)) || al_bool((!(db === bid))));
    const cm1 = (al_truthy(crossP) ? mapPut(crossM, vid, true) : crossM);
    const dsp = defSpM.get(vid);
    const dc = defCallM.get(vid);
    const spm1 = (((!(dsp === null)) && (spCnt > dsp)) ? mapPut(spCrossM, vid, true) : spCrossM);
    const clm1 = (((!(dc === null)) && (callCnt > dc)) ? mapPut(callCrossM, vid, true) : callCrossM);
    const fm1 = (
      (pairp(con) && al_eq(head(con), sym("fixed")) && (!fixedM.has(vid)))
        ? mapPut(fixedM, vid, nth(1n, con))
        : fixedM
    );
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
    const vid = al_vec_ref(d, 1n);
    const con = al_vec_ref(d, 2n);
    const dpos = (al_eq(con, sym("early")) ? ipos : al_wrap((ipos + 1n)));
    const cm1 = (defBlk.has(vid) ? mapPut(crossM, vid, true) : crossM);
    const db1 = mapPut(defBlk, vid, bid);
    const dsp1 = mapPut(defSpM, vid, spCnt);
    const dc1 = mapPut(defCallM, vid, callCnt);
    const am1 = ((!(curRid === null)) ? mapPut(arenaM, vid, curRid) : arenaM);
    const fm1 = (
      (pairp(con) && al_eq(head(con), sym("fixed")) && (!fixedM.has(vid)))
        ? mapPut(fixedM, vid, nth(1n, con))
        : fixedM
    );
    const sp1 = xaAirRaIvExtendSpan(vid, dpos, spans);
    return xaAirRaFastScanDefs(tail(defs), ipos, bid, spCnt, callCnt, curRid, db1, cm1, dsp1, dc1, am1, fm1, sp1);
  }
}

/** Scans one block's instructions in O(N) to gather spans, crossing flags, flag ranges, safepoints, calls, and arena exits. */
export function xaAirRaFastScanInsts(minsts: unknown, i: unknown, n: unknown, blkStart: unknown, bid: unknown, idMap: unknown, spCnt: unknown, callCnt: unknown, astk: unknown, flagOpen: unknown, defBlk: unknown, crossM: unknown, spCrossM: unknown, callCrossM: unknown, defSpM: unknown, defCallM: unknown, arenaM: unknown, fixedM: unknown, spans: unknown, frAcc: unknown, spAcc: unknown, callAcc: unknown, clobAcc: unknown, aeAcc: unknown, fclobAcc: unknown): unknown {
  if ((i >= n)) {
    const blkEnd = al_wrap((blkStart + al_wrap((2n * al_wrap((n + 1n))))));
    const frAcc1 = ((flagOpen === null) ? frAcc : cons(cons(flagOpen, blkEnd), frAcc));
    return [
      blkEnd,
      defBlk,
      crossM,
      spCrossM,
      callCrossM,
      defSpM,
      defCallM,
      arenaM,
      fixedM,
      spans,
      frAcc1,
      spAcc,
      callAcc,
      clobAcc,
      aeAcc,
      fclobAcc
    ];
  } else {
    const ipos = al_wrap((blkStart + al_wrap((2n * al_wrap((i + 1n))))));
    const mi = al_vec_ref(minsts, i);
    const uses = al_vec_ref(mi, 1n);
    const defs = al_vec_ref(mi, 2n);
    const clobs = al_vec_ref(mi, 3n);
    const fl = al_vec_ref(mi, 4n);
    const tcallP = (((fl & 3n) === 0n) ? null : xaAirVTailcallOpP(al_vec_ref(mi, 0n)));
    const spP = (al_bool((!al_truthy(tcallP))) && al_bool((!((fl & 1n) === 0n))));
    const callP = (al_bool((!al_truthy(tcallP))) && al_bool((!((fl & 2n) === 0n))));
    const fdefP = al_bool((!((fl & 4n) === 0n)));
    const fuseP = al_bool((!((fl & 8n) === 0n)));
    const aenterP = al_bool((!((fl & 16n) === 0n)));
    const aexitP = al_bool((!((fl & 32n) === 0n)));
    const fclobAcc1 = (
      ((!(flagOpen === null)) &&
        (!al_truthy(fuseP)) &&
        (al_truthy(fdefP) || al_truthy(callP) || al_truthy(xaAirRaInListP("flags", clobs))))
        ? cons(ipos, fclobAcc)
        : fclobAcc
    );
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
    const astkNext = (
      al_truthy(aenterP)
        ? (() => {
          const rid0 = idMap.get(xaAirRaArenaIdKey(bid, i));
          const rid = ((rid0 === null) ? 1n : rid0);
          return cons(rid, astkAfterExit);
        })()
        : astkAfterExit
    );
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
    return [
      defBlk,
      crossM,
      spCrossM,
      callCrossM,
      arenaM,
      fixedM,
      spans,
      reverse(frAcc),
      reverse(spAcc),
      reverse(callAcc),
      reverse(clobAcc),
      reverse(aeAcc),
      reverse(fclobAcc),
      blkSpans
    ];
  } else {
    const bid = head(ord);
    const blk = al_vec_ref(blks, bid);
    const blkStart = curPos;
    const astk = arenaIn.get(bid);
    const inRid = (pairp(astk) ? head(astk) : null);
    const pr = xaAirRaFastScanParams(al_vec_ref(blk, 3n), bid, 0n, 0n, blkStart, inRid, defBlk, crossM, defSpM, defCallM, arenaM, spans);
    const cm1 = xaAirRaFastMarkEcs(al_vec_ref(blk, 6n), nth(1n, pr));
    const minsts = al_vec_ref(blk, 4n);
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
    const vid = al_vec_ref(vr, 0n);
    const rep = al_vec_ref(vr, 2n);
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
  const blks = al_vec_ref(mfn, 3n);
  const vregs = al_vec_ref(mfn, 2n);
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
  const allowGcP = (
    al_bool((!(al_vec_ref(mfn, 4n) === null))) ||
    (
      al_bool((!(al_vec_ref(mfn, 5n) === null))) ||
      (al_bool((!(spList === null))) || al_bool((!(csps === null))))
    )
  );
  const ares = xaAirRaFastAssignSafe(vregs, 0n, al_len(vregs), target, crossM, spCrossM, callCrossM, arenaM, fixedM, spans, defBlk, clobMap, allowGcP, new Map(), 0n, 0n, new Map(), null, new Map());
  const ivs = nth(4n, ares);
  const ivinfo = [
    sym("ra-ivinfo"),
    ivs,
    frList,
    spList,
    callList,
    clobList,
    aeList,
    blkSpans,
    new Map(),
    fclobList,
    csps
  ];
  return xaAirRaFinalizeFrameAndResOpts(sym("fast"), mfn, target, order, ivinfo, ivs, nth(0n, ares), nth(1n, ares), nth(2n, ares), nth(3n, ares), null, needMovesP);
}

/** Fast O(N) sandbox register allocator entry point with move-list generation enabled. */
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
    const vid = al_vec_ref(al_vec_ref(vregs, i), 0n);
    const mloc = locMap.get(vid);
    const vloc = al_vec_ref(locVec, i);
    if (al_equal(mloc, vloc)) {
      return xaAirRaChkLocVec(vregs, al_wrap((i + 1n)), n, locVec, locMap, errs);
    } else {
      return xaAirRaChkLocVec(vregs, al_wrap((i + 1n)), n, locVec, locMap, cons(("loc-vec mismatch at index " + al_str(i)), errs));
    }
  }
}

/** Audits every interval for completeness, R1/R2 legality, must-spill, R4 callee-save/GC-slot bounds, clobbers, and overlap buckets. */
export function xaAirRaChkIvsLoop(ivs: unknown, locMap: unknown, target: unknown, countedP: unknown, kRoots: unknown, nGcSlots: unknown, savedRootM: unknown, savedRawM: unknown, savedFpM: unknown, clobMap: unknown, buckets: unknown, rawSizes: unknown, errs: unknown): unknown {
  if ((ivs === null)) {
    return [buckets, rawSizes, errs];
  } else {
    const iv = head(ivs);
    const vid = al_vec_ref(iv, 0n);
    const rk = xaAirRaRepKind(al_vec_ref(iv, 1n));
    const s = al_vec_ref(iv, 2n);
    const e = al_vec_ref(iv, 3n);
    const crossSp = al_vec_ref(iv, 4n);
    const crossCall = al_vec_ref(iv, 5n);
    const mustSpill = al_vec_ref(iv, 9n);
    const loc = locMap.get(vid);
    if ((loc === null)) {
      return xaAirRaChkIvsLoop(tail(ivs), locMap, target, countedP, kRoots, nGcSlots, savedRootM, savedRawM, savedFpM, clobMap, buckets, rawSizes, cons(("missing allocation for vreg " + al_str(vid)), errs));
    } else {
      const errs1 = (
        (stringp(loc) &&
          (al_truthy(xaAirRaTgtIsPinnedP(target, loc)) || al_truthy(xaAirRaTgtIsReservedP(target, loc))))
          ? cons(("pinned/reserved reg assigned to vreg " + (al_str(vid) + (": " + loc))), errs)
          : errs
      );
      const errs2 = (
        (!(al_truthy(xaAirRaChkLocAllowedP(rk, crossSp, crossCall, countedP, loc, target))))
          ? cons(("R1/R2 violation on vreg " + (al_str(vid) + (" loc=" + formatSexp(loc)))), errs1)
          : errs1
      );
      const errs3 = (
        (al_truthy(mustSpill) && (!al_truthy(xaAirRaAnySlotP(loc))))
          ? cons(("catch handler live-in not spilled for vreg " + al_str(vid)), errs2)
          : errs2
      );
      const errs4 = (
        stringp(loc)
          ? ((al_truthy(xaAirRaTgtIsRootP(target, loc)) && (!savedRootM.has(loc))) ? cons(("R4 violation: used root reg not in saved-roots: " + loc), errs3) : ((al_truthy(xaAirRaTgtIsRawsaveP(target, loc)) && (!savedRawM.has(loc))) ? cons(("used rawsave reg not in saved-rawsave: " + loc), errs3) : ((al_truthy(xaAirRaTgtIsFpsaveP(target, loc)) && (!savedFpM.has(loc))) ? cons(("used fpsave reg not in saved-fpsave: " + loc), errs3) : errs3)))
          : errs3
      );
      const errs5 = (
        (al_truthy(xaAirRaGcSlotP(loc)) &&
          ((!al_truthy(countedP)) || (nth(1n, loc) < kRoots) || (nth(1n, loc) >= nGcSlots)))
          ? cons(("R4 violation: gc-slot out of range or collides with saved-roots: " + formatSexp(loc)), errs4)
          : errs4
      );
      const errs6 = (
        (stringp(loc) && (s >= 0n) && al_truthy(xaAirRaIvClobberedP(loc, iv, clobMap)))
          ? cons(("clobber violation on vreg " + (al_str(vid) + (" reg=" + loc))), errs5)
          : errs5
      );
      const rawSizes1 = (
        al_truthy(xaAirRaRawSlotP(loc))
          ? (() => {
            const slot = nth(1n, loc);
            const sz = (al_eq(rk, sym("simd")) ? 16n : 8n);
            const prevSz0 = rawSizes.get(slot);
            const prevSz = ((prevSz0 === null) ? 0n : prevSz0);
            if ((sz > prevSz)) {
              return mapPut(rawSizes, slot, sz);
            } else {
              return rawSizes;
            }
          })()
          : rawSizes
      );
      const buckets1 = (
        ((s >= 0n) && (!stringp(loc)))
          ? (() => {
            const cur = buckets.get(loc);
            return mapPut(buckets, loc, cons(iv, cur));
          })()
          : buckets
      );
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
    if (((!(prevIv === null)) &&
      (al_vec_ref(cur, 2n) <= al_vec_ref(prevIv, 3n)) &&
      (!((al_vec_ref(cur, 2n) === al_vec_ref(prevIv, 3n)) &&
        adjM.has(cons(al_vec_ref(cur, 0n), al_vec_ref(prevIv, 0n))))))) {
      return xaAirRaChkBucketSorted(tail(sortedIvs), ((al_vec_ref(cur, 3n) >= al_vec_ref(prevIv, 3n)) ? cur : prevIv), loc, adjM, cons(
        ("overlap at loc " + (formatSexp(loc) + (" between vregs " + (al_str(al_vec_ref(prevIv, 0n)) + (" and " + al_str(al_vec_ref(cur, 0n))))))),
        errs
      ));
    } else {
      return xaAirRaChkBucketSorted(tail(sortedIvs), (((prevIv === null) || (al_vec_ref(cur, 3n) >= al_vec_ref(prevIv, 3n))) ? cur : prevIv), loc, adjM, errs);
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
    return xaAirRaChkAdjBlks(blks, al_wrap((i + 1n)), n, xaAirRaChkAdjEcs(al_vec_ref(al_vec_ref(blks, i), 6n), m));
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
      return xaAirRaChkSavedRootSlotsOrder(tail(savedRoots), al_wrap((idx + 1n)), cons(("R4 violation: saved-root slot mismatch at index " + al_str(idx)), errs));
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
      return xaAirRaChkMovesFlags(tail(moves), flagRanges, cons(("flag-liveness violation at pos " + al_str(pos)), errs));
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
    return xaAirRaChkFlagClobs(tail(fclobs), cons(("flag-clobbering MIR op inside flag-live range at pos " + al_str(head(fclobs))), errs));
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
    const vid = al_vec_ref(u, 1n);
    const con = al_vec_ref(u, 2n);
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
          return xaAirRaChkInstUsesCon(tail(uses), ipos, locMap, mvMap, cons(
            ("fixed use constraint unlowered for vreg " + (al_str(vid) + (" at pos " + al_str(ipos)))),
            errs
          ));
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
    const dvid = al_vec_ref(d, 1n);
    const con = al_vec_ref(d, 2n);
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
          return xaAirRaChkInstDefsCon(tail(defs), uses, ipos, locMap, mvMap, cons(
            ("fixed def constraint unlowered for vreg " + (al_str(dvid) + (" at pos " + al_str(dpos)))),
            errs
          ));
        }
      }
    } else if ((pairp(con) && al_eq(head(con), sym("tied")) && pairp(tail(con)))) {
      const uidx = nth(1n, con);
      if ((numberp(uidx) && (uidx >= 0n) && (uidx < xaListLen(uses)))) {
        const uvid = al_vec_ref(nth(uidx, uses), 1n);
        const uloc = locMap.get(uvid);
        if (al_equal(dloc, uloc)) {
          return xaAirRaChkInstDefsCon(tail(defs), uses, ipos, locMap, mvMap, errs);
        } else {
          const mv = mvMap.get([ipos, dvid, sym("tied-copy")]);
          if (((!(mv === null)) && al_equal(nth(3n, mv), dloc) && al_equal(nth(4n, mv), uloc))) {
            return xaAirRaChkInstDefsCon(tail(defs), uses, ipos, locMap, mvMap, errs);
          } else {
            return xaAirRaChkInstDefsCon(tail(defs), uses, ipos, locMap, mvMap, cons(
              ("tied def constraint unlowered for vreg " + (al_str(dvid) + (" at pos " + al_str(ipos)))),
              errs
            ));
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
    const uses = al_vec_ref(mi, 1n);
    const defs = al_vec_ref(mi, 2n);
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
    const minsts = al_vec_ref(blk, 4n);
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
      return xaAirRaChkAeMissing(tail(expected), scrubM, aePos, cons(("arena-exit scrub missing loc " + (formatSexp(loc) + (" at pos " + al_str(aePos)))), errs));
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
      return xaAirRaChkAeLive(tail(scrubLocs), liveLocs, aePos, cons(
        ("arena-exit scrub overwrites live loc " + (formatSexp(loc) + (" at pos " + al_str(aePos)))),
        errs
      ));
    } else {
      return xaAirRaChkAeLive(tail(scrubLocs), liveLocs, aePos, errs);
    }
  }
}

/** Verifies each `h.catch.enter` handler edge from `bid` agrees with the handler block's entry arena stack. */
export function xaAirRaChkArenaHEdges(hEdges: unknown, bid: unknown, nblks: unknown, arenaIn: unknown, errs: unknown): unknown {
  if ((hEdges === null)) {
    return errs;
  } else {
    const he = head(hEdges);
    const hid = nth(0n, he);
    const hStk = nth(1n, he);
    if (((hid >= 0n) && (hid < nblks) && ((!arenaIn.has(hid)) || (!(al_equal(arenaIn.get(hid), hStk)))))) {
      return xaAirRaChkArenaHEdges(tail(hEdges), bid, nblks, arenaIn, cons(
        ("arena-cfg handler stack mismatch from block " + (al_str(bid) + (" to " + al_str(hid)))),
        errs
      ));
    } else {
      return xaAirRaChkArenaHEdges(tail(hEdges), bid, nblks, arenaIn, errs);
    }
  }
}

/**
 * Verifies every normal successor edge from `bid` (xa-air-ra-mblk-norm-succs) agrees with `out-stk` on its target's
 * entry arena stack, a jump into a handler included; abnormal catch edges are left to xa-air-ra-chk-arena-h-edges.
 */
export function xaAirRaChkArenaSuccEdges(succs: unknown, bid: unknown, outStk: unknown, nblks: unknown, arenaIn: unknown, errs: unknown): unknown {
  if ((succs === null)) {
    return errs;
  } else {
    const s = head(succs);
    if (((s >= 0n) && (s < nblks) && ((!arenaIn.has(s)) || (!(al_equal(arenaIn.get(s), outStk)))))) {
      return xaAirRaChkArenaSuccEdges(tail(succs), bid, outStk, nblks, arenaIn, cons(("arena-cfg edge stack mismatch from block " + (al_str(bid) + (" to " + al_str(s)))), errs));
    } else {
      return xaAirRaChkArenaSuccEdges(tail(succs), bid, outStk, nblks, arenaIn, errs);
    }
  }
}

/** Walks reachable blocks in `ord` to confirm every normal and `h.catch.enter` edge agrees on arena-region stacks. */
export function xaAirRaChkArenaCfgBlks(ord: unknown, blks: unknown, nblks: unknown, idMap: unknown, arenaIn: unknown, cstkIn: unknown, errs: unknown): unknown {
  if ((ord === null)) {
    return errs;
  } else {
    const bid = head(ord);
    if ((!arenaIn.has(bid))) {
      return xaAirRaChkArenaCfgBlks(tail(ord), blks, nblks, idMap, arenaIn, cstkIn, errs);
    } else {
      const blk = al_vec_ref(blks, bid);
      const minsts = xaAirRaMblkMinsts(blk);
      const step = xaAirRaArenaBlkStep(minsts, 0n, al_len(minsts), bid, idMap, arenaIn.get(bid), cstkIn.get(bid), xaAirRaMblkCatchEnters(blk), null);
      const __th_1 = errs;
      const __th_2 = xaAirRaChkArenaHEdges(al_vec_ref(step, 2n), bid, nblks, arenaIn, __th_1);
      const __th_3 = xaAirRaChkArenaSuccEdges(xaAirRaMblkNormSuccs(blk), bid, al_vec_ref(step, 0n), nblks, arenaIn, __th_2);
      return xaAirRaChkArenaCfgBlks(tail(ord), blks, nblks, idMap, arenaIn, cstkIn, __th_3);
    }
  }
}

/**
 * Independent region-based scrub verification
 * Recomputes expected arena-exit scrub sets from the checker's precise live locations (`ae-m`: ae-pos -> locations of
 * val vregs live across it) and checks every exit for missing scrubs and live-value clobbers.
 */
export function xaAirRaChkArenaExits(aeList: unknown, scrubPlan: unknown, ivs: unknown, locMap: unknown, target: unknown, aeM: unknown, errs: unknown): unknown {
  if ((aeList === null)) {
    return errs;
  } else {
    const ae = head(aeList);
    const aePos = nth(0n, ae);
    const resVids = nth(1n, ae);
    const closingRid = nth(2n, ae);
    const lm0 = aeM.get(aePos);
    const liveLocs = ((lm0 === null) ? new Map() : lm0);
    const expected = xaAirRaScrubLocsForAe(ivs, closingRid, resVids, liveLocs, locMap, target, new Map(), null);
    const entry = xaAirRaChkAeFind(aePos, scrubPlan);
    if ((entry === null)) {
      return xaAirRaChkArenaExits(tail(aeList), scrubPlan, ivs, locMap, target, aeM, cons(("missing scrub-plan entry for arena-exit at pos " + al_str(aePos)), errs));
    } else {
      const slocs = nth(1n, entry);
      const sm = xaAirRaWlSetLoop(slocs, new Map());
      const __th_1 = errs;
      const __th_2 = xaAirRaChkAeMissing(expected, sm, aePos, __th_1);
      const __th_3 = xaAirRaChkAeLive(slocs, liveLocs, aePos, __th_2);
      return xaAirRaChkArenaExits(tail(aeList), scrubPlan, ivs, locMap, target, aeM, __th_3);
    }
  }
}

/** Verifies that a sequentialized parallel-copy move list contains zero illegal memory-to-memory moves. */
export function xaAirRaChkParcopyMovs(movs: unknown, errs: unknown): unknown {
  if ((movs === null)) {
    return errs;
  } else {
    const m = head(movs);
    if ((pairp(m) &&
      al_eq(head(m), sym("mov")) &&
      al_truthy(xaAirRaParcopySlotP(nth(1n, m))) &&
      al_truthy(xaAirRaParcopySlotP(nth(2n, m))))) {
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
    const csaveP = (
      al_truthy(cspP)
        ? (
          stringp(loc)
            ? al_or(xaAirRaTgtIsScratchP(target, loc), () => xaAirRaTgtIsFpP(target, loc))
            : null
        )
        : null
    );
    const errs1 = (((loc === null) || defs.has(vid)) ? errs : (((al_truthy(spP) || al_truthy(callP) || (al_truthy(cspP) && (!al_truthy(csaveP)))) &&
      (!(al_truthy(xaAirRaChkLocAllowedP(rk, (al_truthy(spP) ? spP : cspP), callP, countedP, loc, target))))) ? cons(
      ("live-across violation on vreg " + (al_str(vid) + (" loc=" + (formatSexp(loc) + (" at pos " + al_str(ipos)))))),
      errs
    ) : ((stringp(loc) && al_truthy(xaAirRaInListP(loc, clobs))) ? cons(
      ("live-across clobber of vreg " + (al_str(vid) + (" reg=" + (loc + (" at pos " + al_str(ipos)))))),
      errs
    ) : ((al_truthy(csaveP) &&
      (al_eq(rk, sym("simd")) || (!(al_truthy(xaAirRaChkPlanHasP(ents, loc, rk)))))) ? cons(
      ("cold-safepoint save missing for vreg " + (al_str(vid) + (" reg=" + (loc + (" at pos " + al_str(ipos)))))),
      errs
    ) : errs))));
    return xaAirRaChkPreciseVids(tail(vids), defs, spP, callP, cspP, clobs, ents, locMap, vrepM, target, countedP, ipos, errs1);
  }
}

/** Removes the vregs of `opnds` from the live set map. */
export function xaAirRaChkLiveKill(opnds: unknown, live: unknown): unknown {
  if ((opnds === null)) {
    return live;
  } else {
    return xaAirRaChkLiveKill(tail(opnds), mapDel(live, al_vec_ref(head(opnds), 1n)));
  }
}

/** Adds the vregs of `opnds` to the live set map. */
export function xaAirRaChkLiveGen(opnds: unknown, live: unknown): unknown {
  if ((opnds === null)) {
    return live;
  } else {
    return xaAirRaChkLiveGen(tail(opnds), mapPut(live, al_vec_ref(head(opnds), 1n), true));
  }
}

/** Checker definition counts: adds one definition to the count of every operand vreg in `opnds`. */
export function xaAirRaChkCcCountOpnds(opnds: unknown, m: unknown): unknown {
  if ((opnds === null)) {
    return m;
  } else {
    const v = al_vec_ref(head(opnds), 1n);
    const c = m.get(v);
    return xaAirRaChkCcCountOpnds(tail(opnds), mapPut(m, v, ((c === null) ? 1n : al_wrap((c + 1n)))));
  }
}

/** Adds one definition to the count of every vreg in `vids` (block parameters). */
export function xaAirRaChkCcCountVids(vids: unknown, m: unknown): unknown {
  if ((vids === null)) {
    return m;
  } else {
    const c = m.get(head(vids));
    return xaAirRaChkCcCountVids(tail(vids), mapPut(m, head(vids), ((c === null) ? 1n : al_wrap((c + 1n)))));
  }
}

/** Definition counts of minsts[i..n). */
export function xaAirRaChkCcCountInsts(minsts: unknown, i: unknown, n: unknown, m: unknown): unknown {
  if ((i >= n)) {
    return m;
  } else {
    return xaAirRaChkCcCountInsts(minsts, al_wrap((i + 1n)), n, xaAirRaChkCcCountOpnds(al_vec_ref(al_vec_ref(minsts, i), 2n), m));
  }
}

/**
 * Checker copy classes, computed independently of the allocator: definition counts over the blocks of the linear
 * order `ord` (the blocks the allocator numbers).
 */
export function xaAirRaChkCcCount(ord: unknown, blks: unknown, m: unknown): unknown {
  if ((ord === null)) {
    return m;
  } else {
    const blk = al_vec_ref(blks, head(ord));
    return xaAirRaChkCcCount(tail(ord), blks, xaAirRaChkCcCountInsts(al_vec_ref(blk, 4n), 0n, al_len(al_vec_ref(blk, 4n)), xaAirRaChkCcCountVids(al_vec_ref(blk, 3n), m)));
  }
}

/** Direct sources `d -> u` of the pure copies (one def, one use, both vregs defined exactly once) in minsts[i..n). */
export function xaAirRaChkCcSrcInsts(minsts: unknown, i: unknown, n: unknown, cnt: unknown, m: unknown): unknown {
  if ((i >= n)) {
    return m;
  } else {
    const mi = al_vec_ref(minsts, i);
    const defs = al_vec_ref(mi, 2n);
    const uses = al_vec_ref(mi, 1n);
    const d = ((pairp(defs) && (tail(defs) === null)) ? al_vec_ref(head(defs), 1n) : null);
    const u = ((pairp(uses) && (tail(uses) === null)) ? al_vec_ref(head(uses), 1n) : null);
    return xaAirRaChkCcSrcInsts(minsts, al_wrap((i + 1n)), n, cnt, (
      ((!(d === null)) &&
        (!(u === null)) &&
        (!(d === u)) &&
        al_equal(cnt.get(d), 1n) &&
        al_equal(cnt.get(u), 1n) &&
        al_truthy(xaAirRaCopyOpP(al_vec_ref(mi, 0n))))
        ? mapPut(m, d, u)
        : m
    ));
  }
}

/** Direct copy sources over the blocks of `ord`. */
export function xaAirRaChkCcSrc(ord: unknown, blks: unknown, cnt: unknown, m: unknown): unknown {
  if ((ord === null)) {
    return m;
  } else {
    const minsts = al_vec_ref(al_vec_ref(blks, head(ord)), 4n);
    return xaAirRaChkCcSrc(tail(ord), blks, cnt, xaAirRaChkCcSrcInsts(minsts, 0n, al_len(minsts), cnt, m));
  }
}

/** Follows copy sources from `v` to the class root (at most `k` hops; past that the copy `v0` is its own class). */
export function xaAirRaChkCcFollow(v0: unknown, v: unknown, src: unknown, k: unknown): unknown {
  const u = src.get(v);
  if ((u === null)) {
    return v;
  } else if ((k <= 0n)) {
    return v0;
  } else {
    return xaAirRaChkCcFollow(v0, u, src, al_wrap((k - 1n)));
  }
}

/** Root map `vid -> root` for every copy in `ds`. */
export function xaAirRaChkCcRootsLoop(ds: unknown, src: unknown, m: unknown): unknown {
  if ((ds === null)) {
    return m;
  } else {
    return xaAirRaChkCcRootsLoop(tail(ds), src, mapPut(m, head(ds), xaAirRaChkCcFollow(head(ds), head(ds), src, 64n)));
  }
}

/** The checker's copy-class root map of `mfn` over its linear block order `ord`. */
export function xaAirRaChkCcRoots(mfn: unknown, ord: unknown): unknown {
  const blks = al_vec_ref(mfn, 3n);
  const src = xaAirRaChkCcSrc(ord, blks, xaAirRaChkCcCount(ord, blks, new Map()), new Map());
  return xaAirRaChkCcRootsLoop(mapKeys(src), src, new Map());
}

/** Copy class of `v` (its root, or itself). */
export function xaAirRaChkCls(v: unknown, ccm: unknown): unknown {
  const r = ccm.get(v);
  if ((r === null)) {
    return v;
  } else {
    return r;
  }
}

/** A vreg among `ws` other than `v` that is live, not defined by the instruction and of another copy class, or nil. */
export function xaAirRaChkOccFoe(ws: unknown, v: unknown, cls: unknown, live: unknown, dset: unknown, ccm: unknown): unknown {
  if ((ws === null)) {
    return null;
  } else if (((!(head(ws) === v)) &&
    live.has(head(ws)) &&
    (!dset.has(head(ws))) &&
    (!(xaAirRaChkCls(head(ws), ccm) === cls)))) {
    return head(ws);
  } else {
    return xaAirRaChkOccFoe(tail(ws), v, cls, live, dset, ccm);
  }
}

/** Number of live vregs among `ws`. */
export function xaAirRaChkLiveCount(ws: unknown, live: unknown, k: unknown): unknown {
  if ((ws === null)) {
    return k;
  } else if (live.has(head(ws))) {
    return xaAirRaChkLiveCount(tail(ws), live, al_wrap((k + 1n)));
  } else {
    return xaAirRaChkLiveCount(tail(ws), live, k);
  }
}

/**
 * Reports defs whose location holds another vreg (of another copy class) live after the instruction, or another def's
 * location.
 */
export function xaAirRaChkDefInterf(defs: unknown, dset: unknown, live: unknown, occ: unknown, locMap: unknown, ccm: unknown, seen: unknown, ipos: unknown, errs: unknown): unknown {
  if ((defs === null)) {
    return errs;
  } else {
    const d = al_vec_ref(head(defs), 1n);
    const loc = locMap.get(d);
    const w = (
      (loc === null)
        ? null
        : xaAirRaChkOccFoe(occ.get(loc), d, xaAirRaChkCls(d, ccm), live, dset, ccm)
    );
    const errs1 = ((loc === null) ? errs : (seen.has(loc) ? cons(("interference: two defs share " + (formatSexp(loc) + (" at pos " + al_str(ipos)))), errs) : ((!(w === null)) ? cons(
      ("interference: def of vreg " + (al_str(d) + (" overwrites live vreg " + (al_str(w) + (" in " + (formatSexp(loc) + (" at pos " + al_str(ipos)))))))),
      errs
    ) : errs)));
    return xaAirRaChkDefInterf(tail(defs), dset, live, occ, locMap, ccm, ((loc === null) ? seen : mapPut(seen, loc, true)), ipos, errs1);
  }
}

/** Reports an early-clobber def sharing the location of another vreg the same instruction reads. */
export function xaAirRaChkEarlyUses(d: unknown, dloc: unknown, uses: unknown, locMap: unknown, ipos: unknown, errs: unknown): unknown {
  if ((uses === null)) {
    return errs;
  } else if (((!(al_vec_ref(head(uses), 1n) === d)) &&
    al_equal(locMap.get(al_vec_ref(head(uses), 1n)), dloc))) {
    return xaAirRaChkEarlyUses(d, dloc, tail(uses), locMap, ipos, cons(
      ("interference: early-clobber def of vreg " + (al_str(d) + (" shares a use location at pos " + al_str(ipos)))),
      errs
    ));
  } else {
    return xaAirRaChkEarlyUses(d, dloc, tail(uses), locMap, ipos, errs);
  }
}

/** Applies xa-air-ra-chk-early-uses to every early-clobber def. */
export function xaAirRaChkEarlyInterf(defs: unknown, uses: unknown, locMap: unknown, ipos: unknown, errs: unknown): unknown {
  if ((defs === null)) {
    return errs;
  } else {
    return xaAirRaChkEarlyInterf(tail(defs), uses, locMap, ipos, (
      (al_eq(al_vec_ref(head(defs), 2n), sym("early")) &&
        (!(locMap.get(al_vec_ref(head(defs), 1n)) === null)))
        ? xaAirRaChkEarlyUses(al_vec_ref(head(defs), 1n), locMap.get(al_vec_ref(head(defs), 1n)), uses, locMap, ipos, errs)
        : errs
    ));
  }
}

/** List `ws` without `v`. */
export function xaAirRaChkListDrop(ws: unknown, v: unknown, acc: unknown): unknown {
  if ((ws === null)) {
    return acc;
  } else if ((head(ws) === v)) {
    return xaAirRaChkListDrop(tail(ws), v, acc);
  } else {
    return xaAirRaChkListDrop(tail(ws), v, cons(head(ws), acc));
  }
}

/** Removes defs from the location occupancy map (going backward a def ends its vreg's liveness). */
export function xaAirRaChkOccKill(defs: unknown, occ: unknown, locMap: unknown): unknown {
  if ((defs === null)) {
    return occ;
  } else {
    const d = al_vec_ref(head(defs), 1n);
    const loc = locMap.get(d);
    const ws = ((loc === null) ? null : occ.get(loc));
    return xaAirRaChkOccKill(tail(defs), (
      (ws === null)
        ? occ
        : (() => {
          const ws1 = xaAirRaChkListDrop(ws, d, null);
          if ((ws1 === null)) {
            return mapDel(occ, loc);
          } else {
            return mapPut(occ, loc, ws1);
          }
        })()
    ), locMap);
  }
}

/**
 * Adds the vregs of `vids` (now live) to the occupancy map, reporting a location already held by a live vreg of another
 * copy class; returns `(occ . errs)`.
 */
export function xaAirRaChkOccGen(vids: unknown, live: unknown, occ: unknown, locMap: unknown, ccm: unknown, ipos: unknown, errs: unknown): unknown {
  if ((vids === null)) {
    return cons(occ, errs);
  } else {
    const v = head(vids);
    const loc = locMap.get(v);
    if ((loc === null)) {
      return xaAirRaChkOccGen(tail(vids), live, occ, locMap, ccm, ipos, errs);
    } else {
      const ws = occ.get(loc);
      const w = xaAirRaChkOccFoe(ws, v, xaAirRaChkCls(v, ccm), live, new Map(), ccm);
      const occ1 = (al_truthy(xaAirRaInListP(v, ws)) ? occ : mapPut(occ, loc, cons(v, ws)));
      return xaAirRaChkOccGen(tail(vids), live, occ1, locMap, ccm, ipos, (
        (w === null)
          ? errs
          : cons(
            ("interference: live vregs " + (al_str(w) + (" and " + (al_str(v) + (" share " + (formatSexp(loc) + (" at pos " + al_str(ipos)))))))),
            errs
          )
      ));
    }
  }
}

/** Use-operand vreg IDs of `opnds`. */
export function xaAirRaChkOpndVids(opnds: unknown, acc: unknown): unknown {
  if ((opnds === null)) {
    return acc;
  } else {
    return xaAirRaChkOpndVids(tail(opnds), cons(al_vec_ref(head(opnds), 1n), acc));
  }
}

/** Reports block parameters sharing a location with each other or with another vreg live at the block start. */
export function xaAirRaChkParamInterf(params: unknown, live: unknown, occ: unknown, locMap: unknown, ccm: unknown, seen: unknown, bstart: unknown, errs: unknown): unknown {
  if ((params === null)) {
    return errs;
  } else {
    const p = head(params);
    const loc = locMap.get(p);
    const w = ((loc === null) ? null : xaAirRaChkOccFoe(occ.get(loc), p, -1n, live, new Map(), ccm));
    const errs1 = ((loc === null) ? errs : (seen.has(loc) ? cons(
      ("interference: two block parameters share " + (formatSexp(loc) + (" at pos " + al_str(bstart)))),
      errs
    ) : ((!(w === null)) ? cons(
      ("interference: block parameter " + (al_str(p) + (" overwrites live vreg " + (al_str(w) + (" in " + (formatSexp(loc) + (" at pos " + al_str(bstart)))))))),
      errs
    ) : errs)));
    return xaAirRaChkParamInterf(tail(params), live, occ, locMap, ccm, ((loc === null) ? seen : mapPut(seen, loc, true)), bstart, errs1);
  }
}

/**
 * Reports locations holding two live vregs (pure copies of one value) across a call, safepoint, cold safepoint or
 * clobbering instruction, where save plans, scrubs and GC root updates assume one vreg per location.
 */
export function xaAirRaChkColoc(vids: unknown, live: unknown, occ: unknown, locMap: unknown, ipos: unknown, errs: unknown): unknown {
  if ((vids === null)) {
    return errs;
  } else {
    const loc = locMap.get(head(vids));
    return xaAirRaChkColoc(tail(vids), live, occ, locMap, ipos, (
      ((!(loc === null)) && (xaAirRaChkLiveCount(occ.get(loc), live, 0n) > 1n))
        ? cons(
          ("interference: co-located copies live across pos " + (al_str(ipos) + (" in " + formatSexp(loc)))),
          errs
        )
        : errs
    ));
  }
}

/**
 * Checks one cold safepoint's save entries `((reg save-loc rk) ...)`: each register saved once and holding exactly one
 * vreg live across the instruction (live after, not defined by it), of kind `rk`, so no save slot gets a stale value.
 */
export function xaAirRaChkPlanEnts(ents: unknown, dset: unknown, live: unknown, occ: unknown, vrepM: unknown, seen: unknown, ipos: unknown, errs: unknown): unknown {
  if ((ents === null)) {
    return errs;
  } else {
    const reg = nth(0n, head(ents));
    const rk = nth(2n, head(ents));
    const ws = occ.get(reg);
    const w = (pairp(ws) ? head(ws) : null);
    const bad = (seen.has(reg) ? "register saved twice" : (((w === null) || (!(tail(ws) === null)) || (!live.has(w)) || dset.has(w)) ? "saved register holds no single live-across vreg" : ((!(al_eq(xaAirRaRepKind(vrepM.get(w)), rk))) ? "save kind differs from the live vreg's" : null)));
    return xaAirRaChkPlanEnts(tail(ents), dset, live, occ, vrepM, mapPut(seen, reg, true), ipos, (
      (bad === null)
        ? errs
        : cons(
          ("cold-safepoint plan: " + (bad + (" (" + (al_str(reg) + (") at pos " + al_str(ipos)))))),
          errs
        )
    ));
  }
}

/** Locations of the `val` vregs among `vids` that are not defined by the instruction (live across an arena exit). */
export function xaAirRaChkAeLiveLocs(vids: unknown, dset: unknown, locMap: unknown, vrepM: unknown, m: unknown): unknown {
  if ((vids === null)) {
    return m;
  } else {
    const v = head(vids);
    const loc = locMap.get(v);
    return xaAirRaChkAeLiveLocs(tail(vids), dset, locMap, vrepM, (
      ((!(loc === null)) && (!dset.has(v)) && al_eq(xaAirRaRepKind(vrepM.get(v)), sym("val")))
        ? mapPut(m, loc, true)
        : m
    ));
  }
}

/**
 * Backward per-instruction liveness over one block from its live-out set, checking every vreg live across each
 * non-tail call, safepoint, cold safepoint or clobbering instruction (calls and default safepoints clobber every
 * caller-saved register; `plan-m` maps cold-safepoint positions to their save entries), precise interference, the
 * save entries, and recording `ae-pos -> live val locations` at arena exits (using `abn-ctx` for exact suffix
 * liveness when the block carries abnormal catch edges). Returns `(vec errs live occ ae-m)`.
 */
export function xaAirRaChkPreciseInsts(minsts: unknown, i: unknown, blkStart: unknown, live: unknown, occ: unknown, locMap: unknown, vrepM: unknown, target: unknown, countedP: unknown, allCaller: unknown, planM: unknown, ccm: unknown, aeM: unknown, abnCtx: unknown, errs: unknown): unknown {
  if ((i < 0n)) {
    return [errs, live, occ, aeM];
  } else {
    const mi = al_vec_ref(minsts, i);
    const ipos = al_wrap((blkStart + al_wrap((2n * al_wrap((i + 1n))))));
    const fl = al_vec_ref(mi, 4n);
    const tcallP = (((fl & 3n) === 0n) ? null : xaAirVTailcallOpP(al_vec_ref(mi, 0n)));
    const cspP = al_bool((!((fl & 256n) === 0n)));
    const spP = (
      al_bool((!al_truthy(tcallP))) &&
      (al_bool((!al_truthy(cspP))) && al_bool((!((fl & 1n) === 0n))))
    );
    const callP = (al_bool((!al_truthy(tcallP))) && al_bool((!((fl & 2n) === 0n))));
    const clobs0 = al_vec_ref(mi, 3n);
    const clobs = ((al_truthy(callP) || (al_truthy(spP) && (clobs0 === null))) ? allCaller : clobs0);
    const defs = al_vec_ref(mi, 2n);
    const uses = al_vec_ref(mi, 1n);
    const dset = xaAirRaChkLiveGen(defs, new Map());
    const specialP = (
      (!(clobs === null))
        ? true
        : (
          al_truthy(spP)
            ? spP
            : (al_truthy(callP) ? callP : (al_truthy(cspP) ? cspP : al_bool((!((fl & 32n) === 0n)))))
        )
    );
    const errs1 = (
      (!al_truthy(specialP))
        ? errs
        : (() => {
          const __th_1 = errs;
          const __th_2 = xaAirRaChkPreciseVids(mapKeys(live), dset, spP, callP, cspP, clobs, (al_truthy(cspP) ? planM.get(ipos) : null), locMap, vrepM, target, countedP, ipos, __th_1);
          return xaAirRaChkColoc(mapKeys(live), xaAirRaChkLiveKill(defs, live), occ, locMap, ipos, __th_2);
        })()
    );
    const errs2 = (() => {
      const __th_1 = errs1;
      const __th_2 = xaAirRaChkDefInterf(defs, dset, live, occ, locMap, ccm, new Map(), ipos, __th_1);
      return xaAirRaChkEarlyInterf(defs, uses, locMap, ipos, __th_2);
    })();
    const errs3 = (
      al_truthy(cspP)
        ? xaAirRaChkPlanEnts(planM.get(ipos), dset, live, occ, vrepM, new Map(), ipos, errs2)
        : errs2
    );
    const aeM1 = (
      ((fl & 32n) === 0n)
        ? aeM
        : mapPut(aeM, ipos, (
          (!(abnCtx === null))
            ? xaAirRaAeExactLiveLocs(nth(0n, abnCtx), nth(1n, abnCtx), i, nth(2n, abnCtx), nth(3n, abnCtx), locMap, vrepM)
            : xaAirRaChkAeLiveLocs(mapKeys(live), dset, locMap, vrepM, new Map())
        ))
    );
    const live1 = xaAirRaChkLiveKill(defs, live);
    const live2 = xaAirRaChkLiveGen(uses, live1);
    const og = xaAirRaChkOccGen(xaAirRaChkOpndVids(uses, null), live2, xaAirRaChkOccKill(defs, occ, locMap), locMap, ccm, ipos, errs3);
    return xaAirRaChkPreciseInsts(minsts, al_wrap((i - 1n)), blkStart, live2, head(og), locMap, vrepM, target, countedP, allCaller, planM, ccm, aeM1, abnCtx, tail(og));
  }
}

/**
 * Independent hole-aware crossing and interference check over every block (live-in/live-out sets from the shared
 * liveness solver and `cstk-in` for exact post-arena-exit suffix liveness); returns `(errs . ae-m)`.
 */
export function xaAirRaChkPreciseBlks(ord: unknown, blks: unknown, blkSpans: unknown, liveIn: unknown, liveOut: unknown, cstkIn: unknown, locMap: unknown, vrepM: unknown, target: unknown, countedP: unknown, planM: unknown, ccm: unknown, aeM: unknown, errs: unknown): unknown {
  if ((ord === null)) {
    return cons(errs, aeM);
  } else {
    const bid = head(ord);
    const bs = blkSpans.get(bid);
    const blk = al_vec_ref(blks, bid);
    const minsts = al_vec_ref(blk, 4n);
    const lo = ((bid < al_len(liveOut)) ? al_vec_ref(liveOut, bid) : null);
    if ((bs === null)) {
      return xaAirRaChkPreciseBlks(tail(ord), blks, blkSpans, liveIn, liveOut, cstkIn, locMap, vrepM, target, countedP, planM, ccm, aeM, errs);
    } else {
      const live0 = xaAirRaWlSetLoop(lo, new Map());
      const og = xaAirRaChkOccGen(lo, live0, new Map(), locMap, ccm, tail(bs), errs);
      const abnCtx = (al_truthy(xaAirRaMblkHasNormSuccsP(blk)) ? [blks, bid, liveIn, cstkIn] : null);
      const r = xaAirRaChkPreciseInsts(minsts, al_wrap((al_len(minsts) - 1n)), head(bs), live0, head(og), locMap, vrepM, target, countedP, xaAirRaTgtAllCaller(target), planM, ccm, aeM, abnCtx, tail(og));
      const errs1 = xaAirRaChkParamInterf(al_vec_ref(blk, 3n), al_vec_ref(r, 1n), al_vec_ref(r, 2n), locMap, ccm, new Map(), head(bs), al_vec_ref(r, 0n));
      return xaAirRaChkPreciseBlks(tail(ord), blks, blkSpans, liveIn, liveOut, cstkIn, locMap, vrepM, target, countedP, planM, ccm, al_vec_ref(r, 3n), errs1);
    }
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
    const __th_1 = ((pos <= prev) ? cons(("save plan position out of order: " + al_str(pos)), errs) : ((!cspM.has(pos)) ? cons(("save plan position is no cold safepoint: " + al_str(pos)), errs) : errs));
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
    const bad = ((!(stringp(reg) &&
      (al_truthy(xaAirRaTgtIsScratchP(target, reg)) || al_truthy(xaAirRaTgtIsFpP(target, reg))))) ? "saved register not caller-saved" : (seen.has(sl) ? "shared save slot" : (ownedM.has(sl) ? "save slot owned by a vreg" : (al_eq(rk, sym("val")) ? (
      (al_truthy(xaAirRaGcSlotP(sl)) && (nth(1n, sl) >= gcFloor) && (nth(1n, sl) < nGcSlots))
        ? null
        : "val save outside the GC save area"
    ) : ((al_truthy(xaAirRaRawSlotP(sl)) && (nth(1n, sl) >= 0n)) ? null : "raw save not in a raw slot")))));
    return xaAirRaChkSaveSlots(tail(pairs), gcFloor, nGcSlots, ownedM, target, mapPut(seen, sl, true), pos, ((bad === null) ? errs : cons((bad + (" at pos " + al_str(pos))), errs)));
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
    const loc = locMap.get(al_vec_ref(al_vec_ref(vregs, i), 0n));
    return xaAirRaChkOwnedSlots(vregs, al_wrap((i + 1n)), n, locMap, (al_truthy(xaAirRaAnySlotP(loc)) ? mapPut(m, loc, true) : m));
  }
}

/** One past the highest GC slot index any vreg owns, and at least `floor` (the first free GC save slot index). */
export function xaAirRaChkGcFloor(vregs: unknown, i: unknown, n: unknown, locMap: unknown, floor: unknown): unknown {
  if ((i >= n)) {
    return floor;
  } else {
    const loc = locMap.get(al_vec_ref(al_vec_ref(vregs, i), 0n));
    return xaAirRaChkGcFloor(vregs, al_wrap((i + 1n)), n, locMap, (
      (al_truthy(xaAirRaGcSlotP(loc)) && (nth(1n, loc) >= floor))
        ? al_wrap((nth(1n, loc) + 1n))
        : floor
    ));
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

/**
 * Independent post-allocation soundness verifier checking liveness, R1/R2/R4 invariants, overlaps, alignment, constraints, flags, parcopies, and scrubs.
 * Post-RA soundness checker entry point. The arena region pass refuses an ambiguous function by raising, which
 * must not escape a verifier whose contract is `(ok-p errs)`, so that case is reported here as an ordinary error.
 */
export function xaAirRaCheckResult(mfn: unknown, target: unknown, res: unknown): unknown {
  const pr = xaAirRaArenaCfgProbe(xaAirRaMfnBlks(mfn));
  const bid = nth(2n, pr);
  if ((bid === null)) {
    return xaAirRaCheckResultCore(mfn, target, res, pr);
  } else {
    return [null, [("arena-cfg ambiguous region stack at block " + al_str(bid))]];
  }
}

/** Full post-RA soundness check of one allocation, reached once the arena region CFG probe `pr` is unambiguous. */
export function xaAirRaCheckResultCore(mfn: unknown, target: unknown, res: unknown, pr: unknown): unknown {
  const order = xaAirRaLinOrder(mfn);
  const liv = xaAirRaLiveness(mfn, order, 0n);
  const errs0 = ((!(nth(3n, liv) === null)) ? ["liveness worklist truncated before fixpoint"] : null);
  const ivinfo = xaAirRaBuildIntervals(mfn, order, nth(0n, liv), nth(1n, liv));
  const ivs = xaAirRaIvinfoIvs(ivinfo);
  const clobMap = xaAirRaBuildClobMap(target, xaAirRaIvinfoSafepoints(ivinfo), xaAirRaIvinfoCalls(ivinfo), xaAirRaIvinfoClobbers(ivinfo));
  const vregs = al_vec_ref(mfn, 2n);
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
  const hasCatch = al_bool((!(al_vec_ref(mfn, 5n) === null)));
  const hasSp = (
    (!(al_vec_ref(mfn, 4n) === null))
      ? true
      : (
        (!(xaAirRaIvinfoSafepoints(ivinfo) === null))
          ? true
          : ((!(xaAirRaIvinfoCsps(ivinfo) === null)) ? true : hasCatch)
      )
  );
  const errs1 = (al_truthy(countedP) ? xaAirRaChkSavedRootSlotsOrder(savedRoots, 0n, errs0) : ((!(nGcSlots === 0n)) ? cons("uncounted frame must have n-gc-slots = 0", errs0) : errs0));
  const errs2 = (
    (al_truthy(hasSp) && (!al_truthy(countedP)))
      ? cons("safepointing/catch function must have counted frame", errs1)
      : errs1
  );
  const errs3 = (
    al_truthy(hasCatch)
      ? (() => {
        const __th_1 = errs2;
        const __th_2 = xaAirRaChkAllPresent(xaAirRaTgtRoot(target), savedRootM, "has-catch root", __th_1);
        const __th_3 = xaAirRaChkAllPresent(xaAirRaTgtRawsave(target), savedRawM, "has-catch rawsave", __th_2);
        return xaAirRaChkAllPresent(xaAirRaTgtFpsave(target), savedFpM, "has-catch fpsave", __th_3);
      })()
      : errs2
  );
  const errs4 = (
    ((!vecp(locVec)) || (!(al_len(locVec) === nv)))
      ? cons("loc-vec length mismatch", errs3)
      : xaAirRaChkLocVec(vregs, 0n, nv, locVec, locMap, errs3)
  );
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
  const errs6 = (
    (!(al_mod(rawBytes, effAlign) === 0n))
      ? cons(("raw-bytes not aligned to " + al_str(effAlign)), errs5)
      : errs5
  );
  const errs7 = (
    (rawBytes < reqRaw)
      ? cons(("raw-bytes too small: " + (al_str(rawBytes) + (" < " + al_str(reqRaw)))), errs6)
      : errs6
  );
  const errs8 = (
    (totBytes < al_wrap((hdrGcBytes + rawBytes)))
      ? cons("total-frame-bytes smaller than hdr+gc+raw", errs7)
      : errs7
  );
  const errs9 = (
    ((align === 16n) && (!(al_mod(totBytes, 16n) === 0n)))
      ? cons("A64 total frame bytes not 16-byte aligned", errs8)
      : errs8
  );
  const errs10 = (
    ((align === 16n) && al_truthy(countedP) && (!(al_mod(hdrGcBytes, 16n) === 0n)))
      ? cons("A64 counted GC area not 16-byte aligned", errs9)
      : errs9
  );
  const errs11 = xaAirRaChkAllBuckets(mapKeys(buckets), buckets, xaAirRaChkAdjBlks(al_vec_ref(mfn, 3n), 0n, al_len(al_vec_ref(mfn, 3n)), new Map()), errs10);
  const errs12 = xaAirRaChkMovesFlags(xaAirRaResMoves(res), xaAirRaIvinfoFlagRanges(ivinfo), errs11);
  const errs13 = xaAirRaChkFlagClobs(xaAirRaIvinfoFlagClobs(ivinfo), errs12);
  const mvMap = xaAirRaChkIndexMoves(xaAirRaResMoves(res), new Map());
  const errs14 = xaAirRaChkConstraintsBlks(al_vec_ref(mfn, 3n), order, xaAirRaIvinfoBlkSpans(ivinfo), locMap, mvMap, errs13);
  const errs15 = xaAirRaChkParcopies(xaAirRaResParcopies(res), errs14);
  const plan = xaAirRaResSavePlan(res);
  const ownedM = xaAirRaChkOwnedSlots(vregs, 0n, nv, locMap, new Map());
  const gcFloor = xaAirRaChkGcFloor(vregs, 0n, nv, locMap, kRoots);
  const acfgIdMap = nth(0n, pr);
  const acfgArenaIn = nth(1n, pr);
  const acfgCstkIn = nth(3n, pr);
  const prec = xaAirRaChkPreciseBlks(order, al_vec_ref(mfn, 3n), xaAirRaIvinfoBlkSpans(ivinfo), nth(0n, liv), nth(1n, liv), acfgCstkIn, locMap, xaAirRaBuildVrepMap(vregs, 0n, nv, new Map()), target, countedP, xaAirRaChkPlanMap(plan, new Map()), xaAirRaChkCcRoots(mfn, order), new Map(), errs15);
  const errs16a = xaAirRaChkArenaExits(xaAirRaIvinfoArenaExits(ivinfo), xaAirRaResScrubPlan(res), ivs, locMap, target, tail(prec), head(prec));
  const errs16 = (
    (al_len(acfgIdMap) === 0n)
      ? errs16a
      : xaAirRaChkArenaCfgBlks(order, xaAirRaMfnBlks(mfn), al_len(xaAirRaMfnBlks(mfn)), acfgIdMap, acfgArenaIn, acfgCstkIn, errs16a)
  );
  const errs18 = xaAirRaChkSavePlan(plan, -1n, xaAirRaWlSetLoop(xaAirRaCspPositions(order, al_vec_ref(mfn, 3n), xaAirRaIvinfoBlkSpans(ivinfo), null), new Map()), gcFloor, nGcSlots, ownedM, target, errs16);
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
    const vr = xaAirRaMkVreg(vid, ("v" + al_str(vid)), rep);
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
      return xaAirRaGenBlkInsts(rest, vid, liveI64, liveF64, liveSimd, bid, null, cons(
        xaAirRaMkMinst("h.arena.exit", [xaAirRaMkUse(liveVal, sym("any"))], [xaAirRaMkDef(vid, sym("any"))], null, 33n),
        acc
      ));
    } else if (((!al_truthy(inArena)) && (acc === null) && (al_mod(bid, 10n) === 4n))) {
      return xaAirRaGenBlkInsts(rest, vid, liveI64, liveF64, liveSimd, bid, true, cons(
        xaAirRaMkMinst("h.cons", [xaAirRaMkUse(liveVal, sym("any"))], [xaAirRaMkDef(vid, sym("any"))], null, 1n),
        cons(xaAirRaMkMinst("h.arena.enter", null, null, null, 16n), acc)
      ));
    } else if (al_equal(rep, "val")) {
      const isCall = al_bool((al_mod(idx, 5n) === 0n));
      const isSp = al_bool((al_mod(idx, 3n) === 0n));
      return xaAirRaGenBlkInsts(rest, vid, liveI64, liveF64, liveSimd, bid, inArena, cons(
        xaAirRaMkMinst((al_truthy(isCall) ? "call" : (al_truthy(isSp) ? "h.cons" : "h.car")), [xaAirRaMkUse(liveVal, sym("any"))], [xaAirRaMkDef(vid, sym("any"))], null, (al_truthy(isCall) ? 3n : (al_truthy(isSp) ? 1n : 0n))),
        acc
      ));
    } else if (al_equal(rep, "i64")) {
      const isFdef = (al_truthy(isLast) ? al_bool((al_mod(bid, 10n) === 4n)) : null);
      return xaAirRaGenBlkInsts(rest, liveVal, vid, liveF64, liveSimd, bid, inArena, cons(
        xaAirRaMkMinst((al_truthy(isFdef) ? "l.add.ovf" : "l.add"), [xaAirRaMkUse(liveI64, sym("any"))], [xaAirRaMkDef(vid, sym("any"))], null, (al_truthy(isFdef) ? 4n : 0n)),
        acc
      ));
    } else if (al_equal(rep, "f64")) {
      return xaAirRaGenBlkInsts(rest, liveVal, liveI64, vid, liveSimd, bid, inArena, cons(
        xaAirRaMkMinst("l.fadd", [xaAirRaMkUse(liveF64, sym("fp"))], [xaAirRaMkDef(vid, sym("fp"))], null, 0n),
        acc
      ));
    } else {
      return xaAirRaGenBlkInsts(rest, liveVal, liveI64, liveF64, vid, bid, inArena, cons(
        xaAirRaMkMinst("v.add", [xaAirRaMkUse(liveSimd, sym("fp"))], [xaAirRaMkDef(vid, sym("fp"))], null, 0n),
        acc
      ));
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
    const isCold = (
      al_bool((!al_truthy(isEntry))) &&
      (al_bool((mod10 === 9n)) && al_bool((al_wrap((bid + 1n)) < nBlks)))
    );
    const nParams = (al_truthy(isEntry) ? 4n : ((al_truthy(isLoopHdr) || al_truthy(isDiamondJoin)) ? 2n : 0n));
    const nBody = xaAirRaMax2(2n, al_wrap((vpb - nParams)));
    const pvids = xaAirRaGenVidList(nextVid, nParams, null);
    const bvids = xaAirRaGenVidList(al_wrap((nextVid + nParams)), nBody, null);
    const pVregs = (al_truthy(isEntry) ? [
      xaAirRaMkVreg(nth(0n, pvids), "p_val", "val"),
      xaAirRaMkVreg(nth(1n, pvids), "p_i64", "i64"),
      xaAirRaMkVreg(nth(2n, pvids), "p_f64", "f64"),
      xaAirRaMkVreg(nth(3n, pvids), "p_simd", "simd")
    ] : ((nParams === 2n) ? [
      xaAirRaMkVreg(nth(0n, pvids), ("p" + al_str(nth(0n, pvids))), "val"),
      xaAirRaMkVreg(nth(1n, pvids), ("p" + al_str(nth(1n, pvids))), "val")
    ] : null));
    const bVregs = xaAirRaGenBlkVregs(al_wrap((nextVid + nParams)), nBody, bid, null);
    const lv0 = (al_truthy(isEntry) ? nth(0n, pvids) : ((nParams === 2n) ? nth(0n, pvids) : liveVal));
    const li0 = (al_truthy(isEntry) ? nth(1n, pvids) : liveI64);
    const lf0 = (al_truthy(isEntry) ? nth(2n, pvids) : liveF64);
    const ls0 = (al_truthy(isEntry) ? nth(3n, pvids) : liveSimd);
    const inArena0 = al_bool((mod10 === 7n));
    const bodyInsts = xaAirRaGenBlkInsts(bvids, lv0, li0, lf0, ls0, bid, inArena0, null);
    const lastBvid = nth(al_wrap((nBody - 1n)), bvids);
    const retInst = (
      (al_wrap((bid + 1n)) === nBlks)
        ? [xaAirRaMkMinst("ret", [xaAirRaMkUse(lv0, sym("any"))], null, null, 0n)]
        : [xaAirRaMkMinst((al_truthy(isDiamondSplit) ? "br" : "jump"), [xaAirRaMkUse(lastBvid, sym("any"))], null, null, (al_truthy(isDiamondSplit) ? 8n : 0n))]
    );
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
    const blk = xaAirRaMkMblk(bid, ("b" + al_str(bid)), isCold, pvids, minsts, succs, ecs);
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

/** `v[i] = l.val.bits v[i-1]` for i in [i, n] (the copy chain of xa-air-ra-cc-chain-mfn), in order. */
export function xaAirRaCcChainInsts(i: unknown, n: unknown, acc: unknown): unknown {
  if ((i > n)) {
    return reverse(acc);
  } else {
    return xaAirRaCcChainInsts(al_wrap((i + 1n)), n, cons(
      xaAirRaMkMinst("l.val.bits", [xaAirRaMkUse(al_wrap((i - 1n)), sym("any"))], [xaAirRaMkDef(i, sym("any"))], null, 0n),
      acc
    ));
  }
}

/** Vregs `0..n` of the copy-chain test function. */
export function xaAirRaCcChainVregs(i: unknown, n: unknown, acc: unknown): unknown {
  if ((i > n)) {
    return reverse(acc);
  } else {
    return xaAirRaCcChainVregs(al_wrap((i + 1n)), n, cons(xaAirRaMkVreg(i, ("c" + numberToString(i)), "i64"), acc));
  }
}

/**
 * Two-block function whose entry chains `n` pure copies off parameter 0 (each copy's class root lies one hop further
 * away), the exit returning the last copy and the parameter: copy classes deeper than 64 hops must fall back to
 * singletons in both the allocator and the checker.
 */
export function xaAirRaCcChainMfn(n: unknown): unknown {
  return xaAirRaMkMfn("cc_chain", xaAirListToVec(xaAirRaCcChainVregs(0n, n, null)), xaAirListToVec(
    [
      xaAirRaMkMblk(0n, "entry", null, [0n], xaAirListToVec(xaAppendFast(xaAirRaCcChainInsts(1n, n, null), [xaAirRaMkMinst("jump", null, null, null, 0n)])), [1n], null),
      xaAirRaMkMblk(1n, "exit", null, null, xaAirListToVec([xaAirRaMkMinst("ret", [xaAirRaMkUse(n, sym("any")), xaAirRaMkUse(0n, sym("any"))], null, null, 0n)]), null, null)
    ]
  ), null, null, null);
}

/** True when the full allocation of the `n`-copy chain passes the checker on `target`. */
export function xaAirRaCcChainOkP(n: unknown, target: unknown): unknown {
  const mfn = xaAirRaCcChainMfn(n);
  return al_bool((!(nth(0n, xaAirRaCheckResult(mfn, target, xaAirRaAllocate(mfn, target))) === null)));
}

/** Compare both root walkers directly so the test cannot take the sparse dispatch in both arms. */
// local
function xaAirRaCcdParityP(cand: unknown, ds: unknown, defs: unknown, n: unknown, expected: unknown): unknown {
  const cnt = xaAirRaCcdCount(defs, n, xaAirRaCcdWant(ds, cand, new Array(al_idx(n)).fill(-1n)));
  const links = xaAirRaCcdLinks(ds, cand, cnt, new Array(al_idx(n)).fill(-1n));
  const dense = xaAirRaSortCar(xaAirRaCcdRoots(ds, links, null));
  const sparseCnt = xaAirRaCcCountList(defs, xaAirRaCcWant(ds, cand, new Map()));
  const sparse = xaAirRaSortCar(xaAirRaCcRootsLoop(ds, cand, sparseCnt, null));
  return (al_equal(dense, sparse) && al_equal(dense, expected));
}

/** Build a chain rooted at 0. The 64th copy qualifies and the 65th must not get a root event. */
// local
function xaAirRaCcdTestChain(d: bigint, cand: unknown, ds: unknown, expected: unknown): unknown {
  if ((d === 0n)) {
    return xaAirRaCcdParityP(cand, ds, cons(0n, ds), 66n, expected);
  } else {
    return xaAirRaCcdTestChain(al_wrap((d - 1n)), mapPut(cand, d, al_wrap((d - 1n))), cons(d, ds), ((d <= 64n) ? cons(cons(d, 0n), expected) : expected));
  }
}

/** Exercise the hop boundary, a cycle, and links with redefined or missing sources. */
// local
function xaAirRaCcdTestP(): unknown {
  return (
    al_truthy(xaAirRaCcdTestChain(65n, new Map(), null, null))
      ? xaAirRaCcdParityP(new Map([[0n, 1n], [1n, 2n], [2n, 3n], [3n, 4n], [4n, 5n], [6n, 7n], [7n, 6n], [8n, 9n]]), [0n, 1n, 2n, 3n, 4n, 6n, 7n, 8n], [0n, 1n, 2n, 3n, 4n, 5n, 5n, 6n, 7n, 8n], 10n, [cons(0n, 4n), cons(1n, 4n), cons(2n, 4n), cons(3n, 4n)])
      : null
  );
}

/** Runs and verifies both `allocate` and `allocate-fast` on a MIR function and returns pass flags and frame metrics. */
export function xaAirRaBenchRun(mfn: unknown, target: unknown): unknown {
  const rFull = xaAirRaAllocate(mfn, target);
  const cFull = xaAirRaCheckResult(mfn, target, rFull);
  const rFast = xaAirRaAllocateFast(mfn, target);
  const cFast = xaAirRaCheckResult(mfn, target, rFast);
  return [
    nth(0n, cFull),
    nth(0n, cFast),
    al_len(al_vec_ref(mfn, 2n)),
    al_len(al_vec_ref(mfn, 3n)),
    xaAirRaResNGcSlots(rFull),
    xaAirRaResNGcSlots(rFast),
    xaAirRaResRawBytes(rFull),
    xaAirRaCountParcopyMovs(xaAirRaResParcopies(rFull), 0n),
    nth(1n, cFull),
    nth(1n, cFast)
  ];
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
  } else if ((pairp(head(movs)) &&
    al_eq(head(head(movs)), sym("mov")) &&
    al_truthy(xaAirRaParcopySlotP(nth(1n, head(movs)))) &&
    al_truthy(xaAirRaParcopySlotP(nth(2n, head(movs)))))) {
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

/** Self-test: the chain links c1..cN (l.i64.to.ptr / l.ptr.to.i64 alternately, each copying the previous) from `i`. */
export function xaAirRaChainInsts(i: unknown, n: unknown, acc: unknown): unknown {
  if ((i > n)) {
    return acc;
  } else {
    return xaAirRaChainInsts(al_wrap((i + 1n)), n, (acc + ("(= (c" + (al_str(i) + ((((i & 1n) === 1n) ? " ptr) (l.i64.to.ptr " : " i64) (l.ptr.to.i64 ") + (((i === 1n) ? "x" : ("c" + al_str(al_wrap((i - 1n))))) + ")) "))))));
  }
}

/**
 * Self-test: AIR source of a function chaining `n` pure re-typing copies of its parameter `x`, with `x` and the last
 * link both live at the end (every link overlaps `x`, so copy classes decide whether a link may share its register).
 */
export function xaAirRaChainSrc(n: unknown): unknown {
  return ("(func copy_chain ((x i64)) -> (i64) (attrs (effects read) (caps)) (block entry ((x i64)) " + (xaAirRaChainInsts(1n, n, "") + ((
    ((n & 1n) === 0n)
      ? ("(= (s i64) (l.add x c" + (al_str(n) + ")) "))
      : ("(= (r i64) (l.load (type i64) c" + (al_str(n) + " (i 0))) (= (s i64) (l.add x r)) "))
  ) + "(ret s)))")));
}

/** Self-test: true when every interval's copy class (allocator) equals the checker's class of its vreg. */
export function xaAirRaChainClsAgreeP(ivs: unknown, ccm: unknown): unknown {
  if ((ivs === null)) {
    return true;
  } else if ((xaAirRaIvClass(head(ivs)) === xaAirRaChkCls(al_vec_ref(head(ivs), 0n), ccm))) {
    return xaAirRaChainClsAgreeP(tail(ivs), ccm);
  } else {
    return null;
  }
}

/**
 * Self-test: a copy chain of `n` links allocates and passes the post-RA check on `target` (full and fast allocators),
 * and the allocator's copy classes equal the checker's (both stop a chain at 64 hops).
 */
export function xaAirRaChainCheck(n: unknown, target: unknown): unknown {
  const fn = tail(xaAirParseFunc(head(xaStdParseLisp(xaAirRaChainSrc(n)))));
  const mfn = xaAirRaFromAirFn(fn, target);
  const res = xaAirRaAllocate(mfn, target);
  const fast = xaAirRaAllocateFast(mfn, target);
  return (
    al_truthy(nth(0n, xaAirRaCheckResult(mfn, target, res)))
      ? (
        al_truthy(nth(0n, xaAirRaCheckResult(mfn, target, fast)))
          ? xaAirRaChainClsAgreeP(xaAirRaIvinfoIvs(xaAirRaResIvinfo(res)), xaAirRaChkCcRoots(mfn, xaAirRaResOrder(res)))
          : null
      )
      : null
  );
}

/** Reuses a spill home for disjoint intervals but not for a touching interval; traced and raw homes never alias. */
export function xaAirRaSpillHomesTest(): unknown {
  const gc0 = [0n, "val", 0n, 2n];
  const raw0 = [1n, "i64", 1n, 2n];
  const gc1 = [2n, "val", 2n, 4n];
  const gc2 = [3n, "val", 3n, 4n];
  const simd0 = [4n, "simd", 3n, 4n];
  const st = [new Map(), null, [gc1, simd0, gc2, raw0, gc0], null, 0n];
  const homes = xaAirRaLxSpillHomes(st, true);
  const locs = al_vec_ref(homes, 0n);
  return (
    al_bool((al_vec_ref(homes, 1n) === 2n)) &&
    (
      al_bool((al_vec_ref(homes, 2n) === 1n)) &&
      (
        al_bool(((al_vec_ref(homes, 3n)).get(0n) === 16n)) &&
        (
          al_equal(locs.get(0n), locs.get(3n)) &&
          (
            al_bool((!(al_equal(locs.get(0n), locs.get(2n))))) &&
            (al_equal(locs.get(1n), locs.get(4n)) && al_bool((!(al_equal(locs.get(0n), locs.get(1n))))))
          )
        )
      )
    )
  );
}

/** Builds a synthetic `nv`-vreg 3-block diamond/loop MIR function to verify multi-word bitmask liveness equals general. */
export function xaAirRaMkLivTestVregs(i: unknown, nv: unknown, acc: unknown): unknown {
  if ((i >= nv)) {
    return xaAirListToVec(reverse(acc));
  } else {
    return xaAirRaMkLivTestVregs(al_wrap((i + 1n)), nv, cons(xaAirRaMkVreg(i, ("v" + al_str(i)), "i64"), acc));
  }
}

/** Verifies `xa-air-ra-liveness` matches `xa-air-ra-liveness-general` identically for `nv` vregs (covering 120- and 240-bit paths). */
export function xaAirRaLivMultiOkP(nv: unknown): unknown {
  const hi = al_wrap((nv - 1n));
  const mid = al_wrap(al_div(nv, 2n));
  const b0 = xaAirRaMkMblk(0n, "entry", null, [0n], xaAirListToVec(
    [
      xaAirRaMkMinst("l.add", [xaAirRaMkUse(0n, sym("any"))], [xaAirRaMkDef(mid, sym("any"))], null, 0n),
      xaAirRaMkMinst("br", [xaAirRaMkUse(mid, sym("any"))], null, null, 0n)
    ]
  ), [1n, 2n], null);
  const b1 = xaAirRaMkMblk(1n, "loop", null, [1n], xaAirListToVec(
    [
      xaAirRaMkMinst("l.add", [xaAirRaMkUse(1n, sym("any")), xaAirRaMkUse(mid, sym("any"))], [xaAirRaMkDef(hi, sym("any"))], null, 0n),
      xaAirRaMkMinst("br", [xaAirRaMkUse(hi, sym("any"))], null, null, 0n)
    ]
  ), [1n, 2n], [[1n, [cons(1n, hi)]]]);
  const b2 = xaAirRaMkMblk(2n, "done", null, null, xaAirListToVec([xaAirRaMkMinst("ret", [xaAirRaMkUse(0n, sym("any")), xaAirRaMkUse(hi, sym("any"))], null, null, 0n)]), null, null);
  const mfn = xaAirRaMkMfn("liv_multi", xaAirRaMkLivTestVregs(0n, nv, null), [b0, b1, b2], null, null, null);
  const ord = [0n, 1n, 2n];
  const lbm = xaAirRaLiveness(mfn, ord, 0n);
  const lgn = xaAirRaLivenessGeneral(mfn, ord, 0n);
  return (al_equal(nth(0n, lbm), nth(0n, lgn)) && al_equal(nth(1n, lbm), nth(1n, lgn)));
}

/** A clobber-only point inside a range is still interesting even when it clobbers only a reserved register. */
export function xaAirRaCompactCrossingTest(target: unknown): unknown {
  const clobs = [cons(2n, xaAirRaTgtReserved(target))];
  const xpc = xaAirRaXpContext(null, null, clobs, null);
  const xq = xaAirRaXqContext(xpc, xaAirRaBuildClobMap(target, null, null, clobs), target, 4n);
  const next = al_vec_ref(xq, 5n);
  const kinds = al_vec_ref(xq, 2n);
  const masks = al_vec_ref(xq, 3n);
  return (
    al_equal(xaAirRaXqRanges([cons(0n, 4n)], next, kinds, masks, 0n, 0n), cons(8n, 0n)) &&
    al_bool((xaAirRaXqRanges([cons(2n, 4n)], next, kinds, masks, 0n, 0n) === null))
  );
}

/** The `(ae-pos res-vids closing-rid)` descriptor of the arena exit that closes region `rid`, for self-tests. */
export function xaAirRaAeWithRid(aes: unknown, rid: unknown): unknown {
  if ((aes === null)) {
    return null;
  } else if (al_equal(nth(2n, head(aes)), rid)) {
    return head(aes);
  } else {
    return xaAirRaAeWithRid(tail(aes), rid);
  }
}

/**
 * True when the scrub plan of arena exit `ae` covers the allocated location of every vreg id in `vids`, which is
 * how a self-test asserts that a dead arena-born root is actually zeroed before the region is rewound.
 */
export function xaAirRaAeScrubsP(res: unknown, ae: unknown, vids: unknown): unknown {
  const entry = xaAirRaChkAeFind(nth(0n, ae), xaAirRaResScrubPlan(res));
  if ((entry === null)) {
    return null;
  } else {
    return xaAirRaAeScrubsLocsP(xaAirRaResLocMap(res), nth(1n, entry), vids);
  }
}

/** Tail-recursive membership half of the arena-exit scrub assertion over a vreg id list. */
export function xaAirRaAeScrubsLocsP(locMap: unknown, locs: unknown, vids: unknown): unknown {
  if ((vids === null)) {
    return true;
  } else if ((locMap.get(head(vids)) === null)) {
    return null;
  } else if ((!(al_truthy(xaAirRaInListP(locMap.get(head(vids)), locs))))) {
    return null;
  } else {
    return xaAirRaAeScrubsLocsP(locMap, locs, tail(vids));
  }
}

/** The cold handler block `hnd` (id `bid`) of the arena-edge fixtures, jumping to block `succ`. */
export function xaAirRaArenaEdgeHnd(bid: unknown, succ: unknown): unknown {
  return xaAirRaMkMblkH(bid, "hnd", true, true, null, [xaAirRaMkMinst("jump", null, null, null, 0n)], [succ], null);
}

/** The returning exit block (id `bid`) of the arena-edge fixtures. */
export function xaAirRaArenaEdgeRet(bid: unknown): unknown {
  return xaAirRaMkMblk(bid, "exit", null, null, [xaAirRaMkMinst("ret", null, null, null, 0n)], null, null);
}

/** An arena-edge fixture `(mfn . blamed-block)` over `blocks`, with two spare val vregs. */
export function xaAirRaArenaEdgeMfn(nm: unknown, blocks: unknown, blame: unknown): unknown {
  return cons(
    xaAirRaMkMfn(nm, xaAirListToVec([xaAirRaMkVreg(0n, "ev0", "val"), xaAirRaMkVreg(1n, "ev1", "val")]), xaAirListToVec(blocks), true, true, null),
    blame
  );
}

/**
 * Hand-built MIR functions probing which edges into a snapshot-seeded handler `hnd` the region checks compare, as
 * `(mfn . blamed-block)` (nil: accepted); each block lists its normal successors, the rest of its successors being
 * abnormal catch edges. `"diamond"` and `"loop"` jump into `hnd` normally (one arm, one back edge) after its frame
 * closed, `"open"` jumps in from inside the frame from a block with no call, `"reenter"` unwinds to `hnd` and then
 * jumps there after closing the frame and opening a region, `"unreached"` merges two stacks into a handler only an
 * unreachable `h.catch.enter` names, and `"m3"` / `"m4"` jump into `hnd` from inside its own open frame after
 * opening a region (with and without a call). Accepted: `"closed"` unwinds from a block that closes the frame with
 * the handler's stack restored, `"m1"` opens a region around the whole frame in one block, and `"m2"` opens a region
 * after closing the frame, so each unwind edge's block exit stack differs from the handler's snapshot.
 */
export function xaAirRaArenaEdgeFixture(which: unknown): unknown {
  const ce = xaAirRaMkMinst("h.catch.enter", null, null, null, 65n);
  const cx = xaAirRaMkMinst("h.catch.exit", null, null, null, 129n);
  const ae = xaAirRaMkMinst("h.arena.enter", null, null, null, 16n);
  const ax = xaAirRaMkMinst("h.arena.exit", null, null, null, 33n);
  const call = xaAirRaMkMinst("call", null, null, null, 3n);
  const jmp = xaAirRaMkMinst("jump", null, null, null, 0n);
  const br = xaAirRaMkMinst("br", null, null, null, 0n);
  if (al_equal(which, "diamond")) {
    return xaAirRaArenaEdgeMfn("arena_edge_diamond", [
      xaAirRaMkMblkHn(0n, "entry", null, null, null, [ce, call, cx, br], [1n, 2n, 3n], [1n, 2n], null, [cons(0n, 3n)]),
      xaAirRaMkMblk(1n, "left", null, null, [ae, jmp], [3n], null),
      xaAirRaMkMblk(2n, "right", null, null, [jmp], [4n], null),
      xaAirRaArenaEdgeHnd(3n, 4n),
      xaAirRaArenaEdgeRet(4n)
    ], 3n);
  } else if (al_equal(which, "loop")) {
    return xaAirRaArenaEdgeMfn("arena_edge_loop", [
      xaAirRaMkMblkHn(0n, "entry", null, null, null, [ce, call, cx, jmp], [1n, 2n], [2n], null, [cons(0n, 1n)]),
      xaAirRaArenaEdgeHnd(1n, 2n),
      xaAirRaMkMblk(2n, "body", null, null, [ae, call, br], [1n, 3n], null),
      xaAirRaArenaEdgeRet(3n)
    ], 1n);
  } else if (al_equal(which, "open")) {
    return xaAirRaArenaEdgeMfn("arena_edge_open", [
      xaAirRaMkMblkHn(0n, "entry", null, null, null, [ce, br], [1n, 2n, 3n], [1n, 2n], null, [cons(0n, 3n)]),
      xaAirRaMkMblk(1n, "left", null, null, [ae, jmp], [3n], null),
      xaAirRaMkMblk(2n, "right", null, null, [cx, jmp], [4n], null),
      xaAirRaArenaEdgeHnd(3n, 4n),
      xaAirRaArenaEdgeRet(4n)
    ], 3n);
  } else if (al_equal(which, "reenter")) {
    return xaAirRaArenaEdgeMfn("arena_edge_reenter", [
      xaAirRaMkMblkHn(0n, "entry", null, null, null, [ce, call, cx, ae, jmp], [1n], [1n], null, [cons(0n, 1n)]),
      xaAirRaArenaEdgeHnd(1n, 2n),
      xaAirRaArenaEdgeRet(2n)
    ], 1n);
  } else if (al_equal(which, "unreached")) {
    return xaAirRaArenaEdgeMfn("arena_edge_unreached", [
      xaAirRaMkMblk(0n, "entry", null, null, [br], [1n, 2n], null),
      xaAirRaMkMblk(1n, "left", null, null, [ae, jmp], [3n], null),
      xaAirRaMkMblk(2n, "right", null, null, [jmp], [3n], null),
      xaAirRaMkMblkH(3n, "hnd", true, true, null, [xaAirRaMkMinst("ret", null, null, null, 0n)], null, null),
      xaAirRaMkMblkHn(4n, "dead", null, null, null, [ce, jmp], [3n], [3n], null, [cons(0n, 3n)])
    ], 3n);
  } else if (al_equal(which, "m3")) {
    return xaAirRaArenaEdgeMfn("arena_edge_m3", [
      xaAirRaMkMblkHn(0n, "entry", null, null, null, [ce, ae, call, jmp], [1n], [1n], null, [cons(0n, 1n)]),
      xaAirRaArenaEdgeHnd(1n, 2n),
      xaAirRaArenaEdgeRet(2n)
    ], 1n);
  } else if (al_equal(which, "m4")) {
    return xaAirRaArenaEdgeMfn("arena_edge_m4", [
      xaAirRaMkMblkHn(0n, "entry", null, null, null, [ce, ae, jmp], [1n], [1n], null, [cons(0n, 1n)]),
      xaAirRaArenaEdgeHnd(1n, 2n),
      xaAirRaArenaEdgeRet(2n)
    ], 1n);
  } else if (al_equal(which, "m1")) {
    return xaAirRaArenaEdgeMfn("arena_edge_m1", [
      xaAirRaMkMblkHn(0n, "entry", null, null, null, [ae, ce, call, cx, ax, jmp], [1n, 2n], [2n], null, [cons(1n, 1n)]),
      xaAirRaMkMblkH(1n, "hnd", true, true, null, [ax, jmp], [2n], null),
      xaAirRaArenaEdgeRet(2n)
    ], null);
  } else if (al_equal(which, "m2")) {
    return xaAirRaArenaEdgeMfn("arena_edge_m2", [
      xaAirRaMkMblkHn(0n, "entry", null, null, null, [ce, call, cx, ae, jmp], [1n, 2n], [2n], null, [cons(0n, 1n)]),
      xaAirRaArenaEdgeHnd(1n, 3n),
      xaAirRaMkMblk(2n, "b1", null, null, [ax, jmp], [3n], null),
      xaAirRaArenaEdgeRet(3n)
    ], null);
  } else {
    return xaAirRaArenaEdgeMfn("arena_edge_closed", [
      xaAirRaMkMblkHn(0n, "entry", null, null, null, [
        ce,
        ae,
        xaAirRaMkMinst("call", null, [xaAirRaMkDef(0n, sym("any"))], null, 3n),
        xaAirRaMkMinst("h.arena.exit", [xaAirRaMkUse(0n, sym("any"))], [xaAirRaMkDef(1n, sym("any"))], null, 33n),
        cx,
        jmp
      ], [1n, 2n], [2n], null, [cons(0n, 1n)]),
      xaAirRaArenaEdgeHnd(1n, 2n),
      xaAirRaMkMblk(2n, "join", null, null, [xaAirRaMkMinst("ret", null, null, null, 0n)], null, null)
    ], null);
  }
}

/**
 * AIR source of arena-edge shape `which` (`"m1"` .. `"m4"` of xa-air-ra-arena-edge-fixture, and `"m5"`: a block
 * inside the handler's open frame, with no catch edge of its own, opening a region and jumping into the handler) for
 * the AIR-to-MIR bridge and the backend MIR builders, which derive each block's exact normal successors themselves.
 */
export function xaAirRaArenaEdgeAir(which: unknown): unknown {
  const hd = "(func f ((x val)) -> (val) (attrs (effects alloc move hp trap) (caps)) (block entry ((x val)) ";
  const tl = " (block hnd () (attrs handler) (jump join)) (block join () (ret x)))";
  if (al_equal(which, "m1")) {
    return (hd + "(h.arena.enter) (h.catch.enter (blk hnd)) (= (y val) (call.clo x)) (h.catch.exit)" + " (= (z val) (h.arena.exit y)) (jump join))" + " (block hnd () (attrs handler) (= (w val) (h.arena.exit x)) (jump join)) (block join () (ret x)))");
  } else if (al_equal(which, "m2")) {
    return (hd + "(h.catch.enter (blk hnd)) (= (y val) (call.clo x)) (h.catch.exit) (h.arena.enter) (jump b1))" + " (block b1 () (= (z val) (h.arena.exit x)) (jump join))" + tl);
  } else if (al_equal(which, "m3")) {
    return (hd + "(h.catch.enter (blk hnd)) (h.arena.enter) (= (y val) (call.clo x)) (jump hnd))" + tl);
  } else if (al_equal(which, "m5")) {
    return (hd + "(h.catch.enter (blk hnd)) (jump b1)) (block b1 () (h.arena.enter) (jump hnd))" + tl);
  } else {
    return (hd + "(h.catch.enter (blk hnd)) (h.arena.enter) (jump hnd))" + tl);
  }
}

/**
 * Allocates fixture `which` of xa-air-ra-arena-edge-fixture (prefix `fast-`: the fast allocator, `a64-`: AArch64,
 * `air-`: the AIR form of xa-air-ra-arena-edge-air through the AIR-to-MIR bridge, else linear scan for x86-64) and
 * returns the post-RA checker's `(ok-p errs)`; a fixture whose regions disagree raises the allocator's ambiguous
 * arena-CFG refusal instead, which a regression test observes through `--call`.
 */
export function xaAirRaArenaEdgeRefusal(which: unknown): unknown {
  const fastP = ((al_len(which) > 5n) ? stringEqAt(which, 0n, "fast-") : null);
  const a64P = ((al_len(which) > 4n) ? stringEqAt(which, 0n, "a64-") : null);
  const n0 = (al_truthy(fastP) ? al_sub(which, 5n, al_len(which)) : (al_truthy(a64P) ? al_sub(which, 4n, al_len(which)) : which));
  const airP = ((al_len(n0) > 4n) ? stringEqAt(n0, 0n, "air-") : null);
  const name = (al_truthy(airP) ? al_sub(n0, 4n, al_len(n0)) : n0);
  const tgt = (al_truthy(a64P) ? xaAirRaTargetA64() : xaAirRaTargetX64());
  const mfn = (
    al_truthy(airP)
      ? xaAirRaFromAirFn(tail(xaAirParseFunc(head(xaStdParseLisp(xaAirRaArenaEdgeAir(name))))), tgt)
      : head(xaAirRaArenaEdgeFixture(name))
  );
  const res = (al_truthy(fastP) ? xaAirRaAllocateFast(mfn, tgt) : xaAirRaAllocate(mfn, tgt));
  return xaAirRaCheckResult(mfn, tgt, res);
}

/**
 * The block the region probe blames for AIR arena-edge shape `which` (xa-air-ra-arena-edge-air) built by the
 * AIR-to-MIR bridge for `target`, or nil when every edge agrees on its target's region stack.
 */
export function xaAirRaArenaEdgeAirBlame(which: unknown, target: unknown): unknown {
  return nth(
    2n,
    xaAirRaArenaCfgProbe(xaAirRaMfnBlks(xaAirRaFromAirFn(tail(xaAirParseFunc(head(xaStdParseLisp(xaAirRaArenaEdgeAir(which))))), target)))
  );
}

/**
 * True when the region probe blames fixture `which`'s handler and the post-RA checker reports that ambiguity as an
 * ordinary error; the allocator raises on the probe's verdict (xa-air-ra-compute-arena-cfg).
 */
export function xaAirRaArenaEdgeRefusedP(which: unknown, target: unknown): unknown {
  const fx_2 = xaAirRaArenaEdgeFixture(which);
  const chk = xaAirRaCheckResult(head(fx_2), target, null);
  return (
    al_bool((!(tail(fx_2) === null))) &&
    (
      al_equal(nth(2n, xaAirRaArenaCfgProbe(xaAirRaMfnBlks(head(fx_2)))), tail(fx_2)) &&
      (
        al_bool((nth(0n, chk) === null)) &&
        al_equal(nth(1n, chk), [("arena-cfg ambiguous region stack at block " + al_str(tail(fx_2)))])
      )
    )
  );
}

/**
 * Self-test suite verifying arena-CFG conflict detection (unreachable catch-enter, normal edge to snapshotted
 * handler in both BFS orders, same-block catch+branch into handler, exact target block reporting) and post-`h.catch.exit`
 * arena-exit root scrubbing across x86-64 and AArch64 (both full and fast allocators).
 */
export function xaAirRaArenaAuditTests(tx64: unknown, ta64: unknown): unknown {
  const vregs = xaAirListToVec(
    [
      xaAirRaMkVreg(0n, "av0", "val"),
      xaAirRaMkVreg(1n, "av1", "val"),
      xaAirRaMkVreg(2n, "av2", "val"),
      xaAirRaMkVreg(3n, "av3", "val")
    ]
  );
  const mDeadCe = xaAirRaMkMfn("audit_dead_ce", vregs, xaAirListToVec(
    [
      xaAirRaMkMblk(0n, "entry", null, null, [xaAirRaMkMinst("br", null, null, null, 0n)], [1n, 2n], null),
      xaAirRaMkMblk(1n, "left", null, null, [
        xaAirRaMkMinst("h.arena.enter", null, null, null, 16n),
        xaAirRaMkMinst("jump", null, null, null, 0n)
      ], [3n], null),
      xaAirRaMkMblk(2n, "right", null, null, [
        xaAirRaMkMinst("h.arena.enter", null, null, null, 16n),
        xaAirRaMkMinst("jump", null, null, null, 0n)
      ], [3n], null),
      xaAirRaMkMblkH(3n, "hjoin", null, true, null, [
        xaAirRaMkMinst("h.arena.exit", [xaAirRaMkUse(0n, sym("any"))], [xaAirRaMkDef(1n, sym("any"))], null, 33n),
        xaAirRaMkMinst("ret", [xaAirRaMkUse(1n, sym("any"))], null, null, 0n)
      ], null, null),
      xaAirRaMkMblkHn(4n, "dead_ce", null, null, null, [
        xaAirRaMkMinst("h.catch.enter", null, null, null, 64n),
        xaAirRaMkMinst("ret", null, null, null, 0n)
      ], [3n], null, null, [cons(0n, 3n)])
    ]
  ), true, true, null);
  const deadCeBid = nth(2n, xaAirRaArenaCfgProbe(xaAirRaMfnBlks(mDeadCe)));
  const bCe = xaAirRaMkMblkHn(1n, "ce_blk", null, null, null, [
    xaAirRaMkMinst("h.catch.enter", null, null, null, 64n),
    xaAirRaMkMinst("call", null, [xaAirRaMkDef(0n, sym("any"))], null, 3n),
    xaAirRaMkMinst("h.catch.exit", null, null, null, 128n),
    xaAirRaMkMinst("ret", [xaAirRaMkUse(0n, sym("any"))], null, null, 0n)
  ], [3n], null, null, [cons(0n, 3n)]);
  const bBad = xaAirRaMkMblk(2n, "bad_norm", null, null, [
    xaAirRaMkMinst("h.arena.enter", null, null, null, 16n),
    xaAirRaMkMinst("jump", null, null, null, 0n)
  ], [3n], null);
  const bHnd = xaAirRaMkMblkH(3n, "hblk", null, true, null, [xaAirRaMkMinst("ret", null, null, null, 0n)], null, null);
  const mOrd12 = xaAirRaMkMfn("audit_ord12", vregs, xaAirListToVec(
    [
      xaAirRaMkMblk(0n, "entry", null, null, [xaAirRaMkMinst("br", null, null, null, 0n)], [1n, 2n], null),
      bCe,
      bBad,
      bHnd
    ]
  ), true, true, null);
  const mOrd21 = xaAirRaMkMfn("audit_ord21", vregs, xaAirListToVec(
    [
      xaAirRaMkMblk(0n, "entry", null, null, [xaAirRaMkMinst("br", null, null, null, 0n)], [2n, 1n], null),
      bCe,
      bBad,
      bHnd
    ]
  ), true, true, null);
  const ord12Bid = nth(2n, xaAirRaArenaCfgProbe(xaAirRaMfnBlks(mOrd12)));
  const ord21Bid = nth(2n, xaAirRaArenaCfgProbe(xaAirRaMfnBlks(mOrd21)));
  const airNorm = "(func audit_inner_norm ((c b1)) -> (val)\n                      (attrs (effects alloc trap) (caps))\n                      (block entry ((c b1))\n                        (h.catch.enter (blk hblk))\n                        (h.arena.enter)\n                        (br c nout hblk))\n                      (block nout ()\n                        (= x (h.const (i 1)))\n                        (= ev (h.arena.exit x))\n                        (h.catch.exit)\n                        (ret ev))\n                      (block hblk () (attrs handler)\n                        (= r (h.const (i 2)))\n                        (ret r)))";
  const airJump = "(func audit_jump_to_h ((c b1)) -> (val)\n                      (attrs (effects alloc trap) (caps))\n                      (block entry ((c b1))\n                        (br c ce_blk bad_jmp))\n                      (block ce_blk ()\n                        (h.catch.enter (blk hblk))\n                        (= x (h.const (i 1)))\n                        (h.catch.exit)\n                        (ret x))\n                      (block bad_jmp ()\n                        (h.arena.enter)\n                        (= y (h.const (i 2)))\n                        (jump hblk))\n                      (block hblk () (attrs handler)\n                        (= r (h.const (i 3)))\n                        (ret r)))";
  const mNorm = xaAirRaFromAirFn(tail(xaAirParseFunc(head(xaStdParseLisp(airNorm)))), tx64);
  const mJump = xaAirRaFromAirFn(tail(xaAirParseFunc(head(xaStdParseLisp(airJump)))), tx64);
  const normBid = nth(2n, xaAirRaArenaCfgProbe(xaAirRaMfnBlks(mNorm)));
  const jumpBid = nth(2n, xaAirRaArenaCfgProbe(xaAirRaMfnBlks(mJump)));
  const chkNorm = xaAirRaCheckResult(mNorm, tx64, null);
  const chkJump = xaAirRaCheckResult(mJump, tx64, null);
  const airCeAe = "(func audit_ce_then_ae ((x val)) -> (val)\n                       (attrs (effects read write alloc move hp trap div sync) (caps dyn))\n                       (block entry ((x val))\n                         (h.arena.enter)\n                         (= (p0 ptr) (l.alloc (i 24) (i 6152)))\n                         (l.store (type val) p0 (i 8) x)\n                         (l.store (type val) p0 (i 16) x)\n                         (= (v0 val) (l.tag p0 (i 1)))\n                         (h.catch.enter (blk hblk))\n                         (= (v1 val) (call.clo x v0))\n                         (h.catch.exit)\n                         (= (v2 val) (h.arena.exit v1))\n                         (= (p3 ptr) (l.alloc (i 24) (i 6152)))\n                         (l.store (type val) p3 (i 8) v2)\n                         (l.store (type val) p3 (i 16) v2)\n                         (= (v3 val) (l.tag p3 (i 1)))\n                         (ret v3))\n                       (block hblk () (attrs handler)\n                         (= (pr ptr) (l.alloc (i 24) (i 6152)))\n                         (l.store (type val) pr (i 8) v0)\n                         (l.store (type val) pr (i 16) v0)\n                         (= (r0 val) (l.tag pr (i 1)))\n                         (= (r1 val) (h.arena.exit r0))\n                         (ret r1)))";
  const afCa = tail(xaAirParseFunc(head(xaStdParseLisp(airCeAe))));
  const mxCa = xaAirRaFromAirFn(afCa, tx64);
  const maCa = xaAirRaFromAirFn(afCa, ta64);
  const rxF = xaAirRaAllocate(mxCa, tx64);
  const rxQ = xaAirRaAllocateFast(mxCa, tx64);
  const raF = xaAirRaAllocate(maCa, ta64);
  const raQ = xaAirRaAllocateFast(maCa, ta64);
  const aexF = head(xaAirRaIvinfoArenaExits(xaAirRaResIvinfo(rxF)));
  const aexQ = head(xaAirRaIvinfoArenaExits(xaAirRaResIvinfo(rxQ)));
  const aeaF = head(xaAirRaIvinfoArenaExits(xaAirRaResIvinfo(raF)));
  const aeaQ = head(xaAirRaIvinfoArenaExits(xaAirRaResIvinfo(raQ)));
  const sp0 = xaAirRaResScrubPlan(rxF);
  const badSp = cons([nth(0n, head(sp0)), null], tail(sp0));
  const badRx = [
    sym("ra-result"),
    sym("full"),
    "x86-64",
    xaAirRaResLocMap(rxF),
    xaAirRaResLocVec(rxF),
    xaAirRaResCountedP(rxF),
    xaAirRaResNGcSlots(rxF),
    xaAirRaResSavedRoots(rxF),
    xaAirRaResSavedRawsave(rxF),
    xaAirRaResSavedFpsave(rxF),
    xaAirRaResRawBytes(rxF),
    xaAirRaResTotalFrameBytes(rxF),
    badSp,
    xaAirRaResParcopies(rxF),
    xaAirRaResMoves(rxF),
    xaAirRaResOrder(rxF),
    xaAirRaResIvinfo(rxF),
    xaAirRaResSavePlan(rxF)
  ];
  return (
    al_equal(deadCeBid, 3n)
      ? (
        al_equal(ord12Bid, 3n)
          ? (
            al_equal(ord21Bid, 3n)
              ? (
                al_equal(normBid, 2n)
                  ? (
                    al_equal(jumpBid, 3n)
                      ? (
                        (nth(0n, chkNorm) === null)
                          ? (
                            (nth(0n, chkJump) === null)
                              ? (
                                al_truthy(head(xaAirVerifyFn(afCa, null, new Map())))
                                  ? (
                                    al_truthy(nth(0n, xaAirRaCheckResult(mxCa, tx64, rxF)))
                                      ? (
                                        al_truthy(nth(0n, xaAirRaCheckResult(mxCa, tx64, rxQ)))
                                          ? (
                                            al_truthy(nth(0n, xaAirRaCheckResult(maCa, ta64, raF)))
                                              ? (
                                                al_truthy(nth(0n, xaAirRaCheckResult(maCa, ta64, raQ)))
                                                  ? (
                                                    (nth(0n, xaAirRaCheckResult(mxCa, tx64, badRx)) === null)
                                                      ? (
                                                        al_truthy(xaAirRaAeScrubsP(rxF, aexF, [2n, 3n]))
                                                          ? (
                                                            al_truthy(xaAirRaAeScrubsP(rxQ, aexQ, [2n, 3n]))
                                                              ? (
                                                                al_truthy(xaAirRaAeScrubsP(raF, aeaF, [2n, 3n]))
                                                                  ? xaAirRaAeScrubsP(raQ, aeaQ, [2n, 3n])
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

/** Self-test and benchmark suite covering parallel copies, AIR bridging, nested arenas, catch handlers, raw safepoints, RPO, allocas, tailcalls, copy chains, and 100-block stress. */
export function xaAirRaBenchSuite(): unknown {
  const tx64 = xaAirRaTargetX64();
  const ta64 = xaAirRaTargetA64();
  const pc1 = xaAirRaSimParcopyCheckP([cons("rax", "rbx"), cons("rbx", "rax"), cons("rcx", "rax"), cons("rdx", "rdx")], "r11");
  const pc2 = xaAirRaSimParcopyCheckP([
    cons("x0", "x1"),
    cons("x1", "x2"),
    cons("x2", "x0"),
    cons([sym("gc-slot"), 0n], [sym("gc-slot"), 1n]),
    cons([sym("gc-slot"), 1n], [sym("gc-slot"), 0n])
  ], "x16");
  const pc3 = xaAirRaSimParcopyCheckP([
    cons([sym("gc-slot"), 0n], [sym("gc-slot"), 1n]),
    cons([sym("gc-slot"), 1n], [sym("gc-slot"), 0n]),
    cons("xmm0", "xmm1"),
    cons("xmm1", "xmm0"),
    cons([sym("simd-slot"), 0n], [sym("simd-slot"), 1n]),
    cons([sym("simd-slot"), 1n], [sym("simd-slot"), 0n])
  ], "r11");
  const pcA64SimdFpMovs = xaAirRaResolveParcopy([cons([sym("simd-slot"), 0n], "d0"), cons("d0", "d1")], "x16");
  const pcA64SimdFpOk = (
    al_equal(pcA64SimdFpMovs, [[sym("mov"), [sym("simd-slot"), 0n], "d0"], [sym("mov"), "d0", "d1"]])
      ? (
        al_truthy(xaAirRaSimParcopyCheckP([cons([sym("simd-slot"), 0n], "d0"), cons("d0", "d1"), cons("d1", "d0")], "x16"))
          ? (
            al_truthy(xaAirRaSimParcopyCheckP([cons("d0", [sym("raw-slot"), 0n]), cons([sym("raw-slot"), 0n], [sym("raw-slot"), 1n])], "x16"))
              ? al_equal(xaAirRaResolveParcopy([cons([sym("simd-slot"), 0n], "xmm0"), cons("xmm0", "xmm1")], "r11"), [[sym("mov"), [sym("simd-slot"), 0n], "xmm0"], [sym("mov"), "xmm0", "xmm1"]])
              : null
          )
          : null
      )
      : null
  );
  const pcErrTmp = al_eq(head(xaAirRaResolveParcopy([cons("rax", "r11")], "r11")), sym("err"));
  const pcErrDup = al_eq(head(xaAirRaResolveParcopy([cons("rax", "rbx"), cons("rax", "rcx")], "r11")), sym("err"));
  const airSrc = "(func sum_loop ((xs val) (acc val)) -> (val)\n                     (attrs (effects alloc trap) (caps))\n                     (block entry ((xs val) (acc val))\n                       (= c (h.null? xs))\n                       (br c (done) (step)))\n                     (block done ()\n                       (ret acc))\n                     (block step ()\n                       (= hd (h.car xs))\n                       (= tl (h.cdr xs))\n                       (= s (h.add acc hd))\n                       (jump entry tl s)))";
  const airFn = tail(xaAirParseFunc(head(xaStdParseLisp(airSrc))));
  const mfnX64 = xaAirRaFromAirFn(airFn, tx64);
  const mfnA64 = xaAirRaFromAirFn(airFn, ta64);
  const bAirX64 = xaAirRaBenchRun(mfnX64, tx64);
  const bAirA64 = xaAirRaBenchRun(mfnA64, ta64);
  const avregs = xaAirListToVec(
    [
      xaAirRaMkVreg(0n, "v_outer", "val"),
      xaAirRaMkVreg(1n, "v_a1", "val"),
      xaAirRaMkVreg(2n, "v_a2_cold", "val"),
      xaAirRaMkVreg(3n, "v_res2", "val"),
      xaAirRaMkVreg(4n, "v_res1", "val")
    ]
  );
  const ab0 = xaAirRaMkMblk(0n, "entry", null, [0n], [
    xaAirRaMkMinst("h.arena.enter", null, null, null, 16n),
    xaAirRaMkMinst("h.cons", [xaAirRaMkUse(0n, sym("any"))], [xaAirRaMkDef(1n, sym("any"))], null, 1n),
    xaAirRaMkMinst("h.arena.enter", null, null, null, 16n),
    xaAirRaMkMinst("br", [xaAirRaMkUse(1n, sym("any"))], null, null, 0n)
  ], [2n, 1n], null);
  const ab1 = xaAirRaMkMblk(1n, "inner_cold", true, null, [
    xaAirRaMkMinst("h.cons", [xaAirRaMkUse(1n, sym("any"))], [xaAirRaMkDef(2n, sym("any"))], null, 1n),
    xaAirRaMkMinst("call", null, null, null, 3n),
    xaAirRaMkMinst("h.car", [xaAirRaMkUse(2n, sym("any"))], null, null, 0n),
    xaAirRaMkMinst("jump", null, null, null, 0n)
  ], [2n], null);
  const ab2 = xaAirRaMkMblk(2n, "exits", null, null, [
    xaAirRaMkMinst("h.arena.exit", [xaAirRaMkUse(1n, sym("any"))], [xaAirRaMkDef(3n, sym("any"))], null, 33n),
    xaAirRaMkMinst("h.arena.exit", [xaAirRaMkUse(3n, sym("any"))], [xaAirRaMkDef(4n, sym("any"))], null, 33n),
    xaAirRaMkMinst("h.cons", [xaAirRaMkUse(0n, sym("any")), xaAirRaMkUse(4n, sym("any"))], [xaAirRaMkDef(4n, sym("any"))], null, 1n),
    xaAirRaMkMinst("ret", [xaAirRaMkUse(0n, sym("any")), xaAirRaMkUse(4n, sym("any"))], null, null, 0n)
  ], null, null);
  const amfn = xaAirRaMkMfn("nested_arena_cold", avregs, xaAirListToVec([ab0, ab1, ab2]), true, null, null);
  const arX64 = xaAirRaAllocate(amfn, tx64);
  const acX64 = xaAirRaCheckResult(amfn, tx64, arX64);
  const arFast = xaAirRaAllocateFast(amfn, tx64);
  const acFast = xaAirRaCheckResult(amfn, tx64, arFast);
  const v2Loc = xaAirRaResLocMap(arX64).get(2n);
  const v0Loc = xaAirRaResLocMap(arX64).get(0n);
  const v1Loc = xaAirRaResLocMap(arX64).get(1n);
  const ae0Scrubs = nth(1n, nth(0n, xaAirRaResScrubPlan(arX64)));
  const arenaNestedOk = (
    al_truthy(nth(0n, acX64))
      ? (
        al_truthy(nth(0n, acFast))
          ? (
            al_truthy(xaAirRaInListP(v2Loc, ae0Scrubs))
              ? (
                al_bool((!(al_truthy(xaAirRaInListP(v0Loc, ae0Scrubs))))) &&
                al_bool((!(al_truthy(xaAirRaInListP(v1Loc, ae0Scrubs)))))
              )
              : null
          )
          : null
      )
      : null
  );
  const hvregs = xaAirListToVec(
    [
      xaAirRaMkVreg(0n, "hv0", "val"),
      xaAirRaMkVreg(1n, "hv_in", "val"),
      xaAirRaMkVreg(2n, "hvd", "val"),
      xaAirRaMkVreg(3n, "hv_t", "val"),
      xaAirRaMkVreg(4n, "hv_h", "val"),
      xaAirRaMkVreg(5n, "hv_c", "val"),
      xaAirRaMkVreg(6n, "hv_e", "val")
    ]
  );
  const hb0Insts = [
    xaAirRaMkMinst("h.arena.enter", null, null, null, 16n),
    xaAirRaMkMinst("call", null, [xaAirRaMkDef(0n, sym("any"))], null, 3n),
    xaAirRaMkMinst("h.catch.enter", null, null, null, 64n),
    xaAirRaMkMinst("call", null, [xaAirRaMkDef(5n, sym("any"))], null, 3n),
    xaAirRaMkMinst("call", [xaAirRaMkUse(0n, sym("any")), xaAirRaMkUse(5n, sym("any"))], [xaAirRaMkDef(1n, sym("any"))], null, 3n),
    xaAirRaMkMinst("br", [xaAirRaMkUse(1n, sym("any"))], null, null, 0n)
  ];
  const hb1 = xaAirRaMkMblkH(1n, "hblk", null, true, [4n], [
    xaAirRaMkMinst("call", null, [xaAirRaMkDef(2n, sym("any"))], null, 3n),
    xaAirRaMkMinst("call", [xaAirRaMkUse(4n, sym("any"))], [xaAirRaMkDef(3n, sym("any"))], null, 3n),
    xaAirRaMkMinst("call", [xaAirRaMkUse(2n, sym("any")), xaAirRaMkUse(3n, sym("any"))], [xaAirRaMkDef(1n, sym("any"))], null, 3n),
    xaAirRaMkMinst("jump", [xaAirRaMkUse(1n, sym("any"))], null, null, 0n)
  ], [2n], null);
  const hb2 = xaAirRaMkMblk(2n, "join", null, [1n], [
    xaAirRaMkMinst("h.arena.exit", [xaAirRaMkUse(1n, sym("any"))], [xaAirRaMkDef(6n, sym("any"))], null, 33n),
    xaAirRaMkMinst("ret", [xaAirRaMkUse(6n, sym("any"))], null, null, 0n)
  ], null, null);
  const hmfnCe = xaAirRaMkMfn("arena_handler_def_ce", hvregs, xaAirListToVec(
    [
      xaAirRaMkMblkHn(0n, "entry", null, null, null, hb0Insts, [1n, 2n], [2n], null, [cons(2n, 1n)]),
      hb1,
      hb2
    ]
  ), true, true, null);
  const hmfnNo = xaAirRaMkMfn("arena_handler_def_no_ce", hvregs, xaAirListToVec([xaAirRaMkMblkH(0n, "entry", null, null, null, hb0Insts, [1n, 2n], null), hb1, hb2]), true, true, null);
  const hrCe = xaAirRaAllocate(hmfnCe, tx64);
  const hrNo = xaAirRaAllocate(hmfnNo, tx64);
  const haeCe = xaAirRaAeWithRid(xaAirRaIvinfoArenaExits(xaAirRaResIvinfo(hrCe)), 1n);
  const haeNo = xaAirRaAeWithRid(xaAirRaIvinfoArenaExits(xaAirRaResIvinfo(hrNo)), 1n);
  const arenaHandlerOk = (
    al_truthy(nth(0n, xaAirRaCheckResult(hmfnCe, tx64, hrCe)))
      ? (
        al_truthy(nth(0n, xaAirRaCheckResult(hmfnNo, tx64, hrNo)))
          ? (
            (!(haeCe === null))
              ? (
                (!(haeNo === null))
                  ? (
                    al_truthy(xaAirRaAeScrubsP(hrCe, haeCe, [0n, 2n]))
                      ? (
                        al_truthy(xaAirRaAeScrubsP(hrNo, haeNo, [0n, 2n]))
                          ? (
                            (nth(2n, xaAirRaArenaCfgProbe(xaAirRaMfnBlks(hmfnCe))) === null)
                              ? (
                                (nth(2n, xaAirRaArenaCfgProbe(xaAirRaMfnBlks(hmfnNo))) === null)
                                  ? (
                                    al_equal(nth(
                                      2n,
                                      xaAirRaArenaCfgProbe(xaAirListToVec(
                                        [
                                          xaAirRaMkMblk(0n, "entry", null, null, [xaAirRaMkMinst("br", null, null, null, 0n)], [1n, 2n], null),
                                          xaAirRaMkMblk(1n, "left", null, null, [
                                            xaAirRaMkMinst("h.arena.enter", null, null, null, 16n),
                                            xaAirRaMkMinst("jump", null, null, null, 0n)
                                          ], [3n], null),
                                          xaAirRaMkMblk(2n, "right", null, null, [
                                            xaAirRaMkMinst("h.arena.enter", null, null, null, 16n),
                                            xaAirRaMkMinst("jump", null, null, null, 0n)
                                          ], [3n], null),
                                          xaAirRaMkMblk(3n, "join", null, [1n], [
                                            xaAirRaMkMinst("h.arena.exit", [xaAirRaMkUse(1n, sym("any"))], [xaAirRaMkDef(6n, sym("any"))], null, 33n),
                                            xaAirRaMkMinst("ret", [xaAirRaMkUse(6n, sym("any"))], null, null, 0n)
                                          ], null, null)
                                        ]
                                      ))
                                    ), 3n)
                                      ? xaAirRaArenaAuditTests(tx64, ta64)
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
  const arenaEdgeOk = (
    al_truthy(xaAirRaArenaEdgeRefusedP("diamond", tx64))
      ? (
        al_truthy(xaAirRaArenaEdgeRefusedP("loop", tx64))
          ? (
            al_truthy(xaAirRaArenaEdgeRefusedP("open", ta64))
              ? (
                al_truthy(xaAirRaArenaEdgeRefusedP("reenter", tx64))
                  ? (
                    al_truthy(xaAirRaArenaEdgeRefusedP("unreached", ta64))
                      ? (
                        al_truthy(xaAirRaArenaEdgeRefusedP("m3", tx64))
                          ? (
                            al_truthy(xaAirRaArenaEdgeRefusedP("m4", ta64))
                              ? (
                                al_equal(xaAirRaArenaEdgeAirBlame("m5", tx64), 2n) &&
                                (
                                  al_equal(xaAirRaArenaEdgeAirBlame("m5", ta64), 2n) &&
                                  (
                                    al_bool((xaAirRaArenaEdgeAirBlame("m2", tx64) === null)) &&
                                    (
                                      al_equal(xaAirRaArenaEdgeRefusal("closed"), [true, null]) &&
                                      (
                                        al_equal(xaAirRaArenaEdgeRefusal("fast-closed"), [true, null]) &&
                                        (
                                          al_equal(xaAirRaArenaEdgeRefusal("a64-closed"), [true, null]) &&
                                          (
                                            al_equal(xaAirRaArenaEdgeRefusal("m1"), [true, null]) &&
                                            (
                                              al_equal(xaAirRaArenaEdgeRefusal("fast-m2"), [true, null]) &&
                                              (
                                                al_equal(xaAirRaArenaEdgeRefusal("air-m1"), [true, null]) &&
                                                al_equal(xaAirRaArenaEdgeRefusal("a64-air-m2"), [true, null])
                                              )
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
  const catchOk = (
    al_truthy(nth(0n, ccX64))
      ? (
        al_truthy(nth(0n, ccA64))
          ? (
            al_truthy(nth(0n, ccFast))
              ? (
                al_truthy(xaAirRaResCountedP(rcX64))
                  ? (
                    (xaListLen(xaAirRaResSavedRoots(rcA64)) === 4n)
                      ? (
                        (xaListLen(xaAirRaResSavedRawsave(rcA64)) === 3n)
                          ? (
                            (xaListLen(xaAirRaResSavedFpsave(rcA64)) === 8n)
                              ? xaAirRaGcSlotP(xaAirRaResLocMap(rcX64).get(0n))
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
  const lvregs = xaAirListToVec([xaAirRaMkVreg(0n, "a", "val"), xaAirRaMkVreg(1n, "b", "i64"), xaAirRaMkVreg(2n, "c", "f64")]);
  const linsts = xaAirListToVec(
    [
      xaAirRaMkMinst("h.cons", [xaAirRaMkUse(0n, sym("any"))], [xaAirRaMkDef(0n, sym("any"))], null, 1n),
      xaAirRaMkMinst("ret", [xaAirRaMkUse(0n, sym("any")), xaAirRaMkUse(1n, sym("any")), xaAirRaMkUse(2n, sym("fp"))], null, null, 0n)
    ]
  );
  const rawSpMfn = xaAirRaMkMfn("raw_across_sp", lvregs, xaAirListToVec([xaAirRaMkMblk(0n, "entry", null, [0n, 1n, 2n], linsts, null, null)]), true, null, null);
  const rspX64 = xaAirRaAllocate(rawSpMfn, tx64);
  const rspA64 = xaAirRaAllocate(rawSpMfn, ta64);
  const rawSpOk = (
    al_truthy(nth(0n, xaAirRaCheckResult(rawSpMfn, tx64, rspX64)))
      ? (
        al_truthy(nth(0n, xaAirRaCheckResult(rawSpMfn, ta64, rspA64)))
          ? (
            al_truthy(xaAirRaRawSlotP(xaAirRaResLocMap(rspX64).get(1n)))
              ? xaAirRaRawSlotP(xaAirRaResLocMap(rspX64).get(2n))
              : null
          )
          : null
      )
      : null
  );
  const unrMfn = xaAirRaMkMfn("unreach", xaAirListToVec([xaAirRaMkVreg(0n, "v0", "val")]), xaAirListToVec(
    [
      xaAirRaMkMblk(0n, "entry", null, [0n], [xaAirRaMkMinst("jump", null, null, null, 0n)], [2n], null),
      xaAirRaMkMblk(1n, "dead", null, null, [xaAirRaMkMinst("ret", null, null, null, 0n)], null, null),
      xaAirRaMkMblk(2n, "exit", null, null, [xaAirRaMkMinst("ret", [xaAirRaMkUse(0n, sym("any"))], null, null, 0n)], null, null)
    ]
  ), null, null, null);
  const unrOrd = xaAirRaRpoOrder(unrMfn);
  const rpoOk = al_equal(unrOrd, [0n, 2n, 1n]);
  const rX64 = xaAirRaAllocate(mfnX64, tx64);
  const badLm = mapPut(xaAirRaResLocMap(rX64), 1n, "rax");
  const badRes = [
    sym("ra-result"),
    sym("full"),
    "x86-64",
    badLm,
    xaAirRaResLocVec(rX64),
    true,
    xaAirRaResNGcSlots(rX64),
    xaAirRaResSavedRoots(rX64),
    null,
    null,
    xaAirRaResRawBytes(rX64),
    xaAirRaResTotalFrameBytes(rX64),
    xaAirRaResScrubPlan(rX64),
    xaAirRaResParcopies(rX64),
    xaAirRaResMoves(rX64),
    xaAirRaResOrder(rX64),
    xaAirRaResIvinfo(rX64)
  ];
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
  const allocaOk = (
    (alTot === 48n)
      ? (
        alM.has("b0")
          ? (
            (alM.get("b0") === 0n)
              ? (
                alM.has("b1")
                  ? (
                    (alM.get("b1") === 32n)
                      ? (
                        al_truthy(nth(0n, baX64))
                          ? (al_truthy(nth(1n, baX64)) ? (al_truthy(nth(0n, baA64)) ? nth(1n, baA64) : null) : null)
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
  const tcOk = (
    al_truthy(nth(0n, ctcX64))
      ? (
        al_equal(tcOrd, [0n, 2n, 1n]) &&
        (
          al_bool((xaAirRaIvinfoCalls(xaAirRaResIvinfo(rtcX64)) === null)) &&
          al_bool((al_vec_ref(nth(1n, tcIvs), 5n) === null))
        )
      )
      : null
  );
  const ngVregs = xaAirListToVec([xaAirRaMkVreg(0n, "a", "i64"), xaAirRaMkVreg(1n, "b", "i64")]);
  const ngInsts = xaAirListToVec(
    [
      xaAirRaMkMinst("call.rt", [xaAirRaMkUse(0n, [sym("fixed"), "rdi"])], [xaAirRaMkDef(0n, [sym("fixed"), "rax"])], xaAirRaTgtAllCaller(tx64), 2n),
      xaAirRaMkMinst("l.add", [xaAirRaMkUse(0n, sym("any")), xaAirRaMkUse(1n, sym("any"))], [xaAirRaMkDef(0n, sym("any"))], null, 0n),
      xaAirRaMkMinst("ret", [xaAirRaMkUse(0n, [sym("fixed"), "rax"])], null, null, 0n)
    ]
  );
  const ngMfn = xaAirRaMkMfn("nogc_raw_root", ngVregs, xaAirListToVec([xaAirRaMkMblk(0n, "entry", null, [0n, 1n], ngInsts, null, null)]), null, null, null);
  const rngX64 = xaAirRaAllocate(ngMfn, tx64);
  const cngX64 = xaAirRaCheckResult(ngMfn, tx64, rngX64);
  const locB = xaAirRaResLocMap(rngX64).get(1n);
  const badNgRes = [
    sym("ra-result"),
    sym("full"),
    "x86-64",
    xaAirRaResLocMap(rngX64),
    xaAirRaResLocVec(rngX64),
    true,
    1n,
    [cons(0n, locB)],
    null,
    null,
    0n,
    16n,
    null,
    null,
    null,
    xaAirRaResOrder(rngX64),
    xaAirRaResIvinfo(rngX64)
  ];
  const negRawRoot = xaAirRaCheckResult(ngMfn, tx64, badNgRes);
  const rawRootOk = (
    al_truthy(nth(0n, cngX64))
      ? (
        (!al_truthy(xaAirRaResCountedP(rngX64)))
          ? (
            stringp(locB)
              ? (
                al_truthy(xaAirRaTgtIsRootP(tx64, locB))
                  ? (
                    al_truthy(xaAirRaInListP(locB, xaAirRaResSavedRoots(rngX64)))
                      ? al_bool((nth(0n, negRawRoot) === null))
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
  const livBm = xaAirRaLiveness(mtcX64, tcOrd, 0n);
  const livGen = xaAirRaLivenessGeneral(mtcX64, tcOrd, 0n);
  const livEqOk = (
    al_equal(nth(0n, livBm), nth(0n, livGen))
      ? (
        al_equal(nth(1n, livBm), nth(1n, livGen))
          ? (al_truthy(xaAirRaLivMultiOkP(90n)) ? xaAirRaLivMultiOkP(180n) : null)
          : null
      )
      : null
  );
  const csMfn = xaAirRaMkMfn("csp_neg", xaAirListToVec([xaAirRaMkVreg(0n, "x", "i64"), xaAirRaMkVreg(1n, "p", "ptr")]), xaAirListToVec(
    [
      xaAirRaMkMblk(0n, "entry", null, [0n], xaAirListToVec(
        [
          xaAirRaMkMinst("l.alloc", null, [xaAirRaMkDef(1n, sym("any"))], ["rax", "rcx"], 257n),
          xaAirRaMkMinst("ret", [xaAirRaMkUse(0n, sym("any"))], null, null, 0n)
        ]
      ), null, null)
    ]
  ), true, null, null);
  const csRes = xaAirRaAllocate(csMfn, tx64);
  const csReg = xaAirRaResLocMap(csRes).get(0n);
  const csBad = [
    sym("ra-result"),
    sym("full"),
    "x86-64",
    xaAirRaResLocMap(csRes),
    xaAirRaResLocVec(csRes),
    xaAirRaResCountedP(csRes),
    xaAirRaResNGcSlots(csRes),
    xaAirRaResSavedRoots(csRes),
    null,
    null,
    0n,
    xaAirRaResTotalFrameBytes(csRes),
    xaAirRaResScrubPlan(csRes),
    xaAirRaResParcopies(csRes),
    xaAirRaResMoves(csRes),
    xaAirRaResOrder(csRes),
    xaAirRaResIvinfo(csRes),
    [cons(2n, [[csReg, [sym("raw-slot"), -5n], sym("raw-int")]])]
  ];
  const bsMfn = xaAirRaMkMfn("csp_bare", xaAirListToVec([xaAirRaMkVreg(0n, "v", "val"), xaAirRaMkVreg(1n, "n", "i64"), xaAirRaMkVreg(2n, "p", "ptr")]), xaAirListToVec(
    [
      xaAirRaMkMblk(0n, "entry", null, [0n, 1n], xaAirListToVec(
        [
          xaAirRaMkMinst("l.alloc", null, [xaAirRaMkDef(2n, sym("any"))], ["rax", "rcx"], 256n),
          xaAirRaMkMinst("ret", [xaAirRaMkUse(0n, sym("any")), xaAirRaMkUse(1n, sym("any"))], null, null, 0n)
        ]
      ), null, null)
    ]
  ), null, null, null);
  const bsRes = xaAirRaAllocate(bsMfn, tx64);
  const bsBad = [
    sym("ra-result"),
    sym("full"),
    "x86-64",
    mapPut(mapPut(mapPut(new Map(), 0n, [sym("raw-slot"), 0n]), 1n, "rbx"), 2n, "rax"),
    [[sym("raw-slot"), 0n], "rbx", "rax"],
    null,
    0n,
    ["rbx"],
    null,
    null,
    16n,
    16n,
    null,
    null,
    null,
    [0n],
    xaAirRaBuildIntervalsCore(bsMfn, [0n], [null], [null], true),
    null
  ];
  const cspOk = (
    al_truthy(nth(0n, xaAirRaCheckResult(csMfn, tx64, csRes)))
      ? (
        stringp(csReg)
          ? (
            (nth(0n, xaAirRaCheckResult(csMfn, tx64, csBad)) === null)
              ? (
                al_truthy(nth(0n, xaAirRaCheckResult(bsMfn, tx64, bsRes)))
                  ? (
                    al_truthy(xaAirRaResCountedP(bsRes))
                      ? al_bool((nth(0n, xaAirRaCheckResult(bsMfn, tx64, bsBad)) === null))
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
  const ccChainOk = (
    al_truthy(xaAirRaCcdTestP())
      ? (
        al_truthy(xaAirRaCcChainOkP(64n, tx64))
          ? (
            al_truthy(xaAirRaCcChainOkP(65n, tx64))
              ? (al_truthy(xaAirRaCcChainOkP(64n, ta64)) ? xaAirRaCcChainOkP(65n, ta64) : null)
              : null
          )
          : null
      )
      : null
  );
  const fastAeMfn = xaAirRaMkMfn("fast_ae_cold", xaAirListToVec([xaAirRaMkVreg(0n, "a", "val"), xaAirRaMkVreg(1n, "b", "val"), xaAirRaMkVreg(2n, "r", "val")]), xaAirListToVec(
    [
      xaAirRaMkMblk(0n, "entry", null, null, xaAirListToVec(
        [
          xaAirRaMkMinst("h.arena.enter", null, null, null, 16n),
          xaAirRaMkMinst("l.alloc", null, [xaAirRaMkDef(0n, sym("any"))], null, 257n),
          xaAirRaMkMinst("l.alloc", null, [xaAirRaMkDef(1n, sym("any"))], null, 257n),
          xaAirRaMkMinst("br", [xaAirRaMkUse(0n, sym("any"))], null, null, 0n)
        ]
      ), [1n, 2n], null),
      xaAirRaMkMblk(1n, "mid", null, null, xaAirListToVec(
        [
          xaAirRaMkMinst("h.arena.exit", [xaAirRaMkUse(0n, sym("any"))], [xaAirRaMkDef(2n, sym("any"))], null, 33n),
          xaAirRaMkMinst("jmp", null, null, null, 0n)
        ]
      ), [3n], null),
      xaAirRaMkMblk(2n, "cold", true, null, xaAirListToVec([xaAirRaMkMinst("ret", [xaAirRaMkUse(1n, sym("any"))], null, null, 0n)]), null, null),
      xaAirRaMkMblk(3n, "exit", null, null, xaAirListToVec([xaAirRaMkMinst("ret", [xaAirRaMkUse(2n, sym("any"))], null, null, 0n)]), null, null)
    ]
  ), true, null, null);
  const fastAeX64 = xaAirRaAllocateFast(fastAeMfn, tx64);
  const fastAeA64 = xaAirRaAllocateFast(fastAeMfn, ta64);
  const fastAeChkX64 = xaAirRaCheckResult(fastAeMfn, tx64, fastAeX64);
  const fastAeChkA64 = xaAirRaCheckResult(fastAeMfn, ta64, fastAeA64);
  const fastAeIv = xaAirRaResIvinfo(fastAeX64);
  const fastAeLinPlan = xaAirRaBuildScrubPlan(xaAirRaIvinfoArenaExits(fastAeIv), xaAirRaIvinfoIvs(fastAeIv), xaAirRaResLocMap(fastAeX64), tx64, null);
  const fastAeB0Plan = xaAirRaBuildScrubPlanFast(xaAirRaIvinfoArenaExits(fastAeIv), al_vec_ref(fastAeMfn, 3n), xaAirRaResOrder(fastAeX64), xaAirRaIvinfoBlkSpans(fastAeIv), xaAirRaIvinfoIvs(fastAeIv), xaAirRaResLocMap(fastAeX64), tx64, 0n, 0n, null);
  const fastAeOk = (
    al_equal(xaAirRaResOrder(fastAeX64), [0n, 1n, 3n, 2n])
      ? (
        al_equal(xaAirRaResOrder(fastAeA64), [0n, 1n, 3n, 2n])
          ? (
            al_truthy(nth(0n, fastAeChkX64))
              ? (
                al_truthy(nth(0n, fastAeChkA64))
                  ? (
                    al_equal(fastAeB0Plan, fastAeLinPlan) &&
                    al_bool((!(al_equal(xaAirRaResScrubPlan(fastAeX64), fastAeLinPlan))))
                  )
                  : null
              )
              : null
          )
          : null
      )
      : null
  );
  const ceArMfn = xaAirRaMkMfn("catch_arena_snap", xaAirListToVec(
    [
      xaAirRaMkVreg(0n, "d0", "val"),
      xaAirRaMkVreg(1n, "in_r", "val"),
      xaAirRaMkVreg(2n, "out_r", "val")
    ]
  ), xaAirListToVec(
    [
      xaAirRaMkMblkHn(0n, "entry", null, null, null, [
        xaAirRaMkMinst("h.arena.enter", null, null, null, 16n),
        xaAirRaMkMinst("l.alloc", null, [xaAirRaMkDef(0n, sym("any"))], null, 257n),
        xaAirRaMkMinst("h.catch.enter", null, null, null, 65n),
        xaAirRaMkMinst("h.arena.enter", null, null, null, 16n),
        xaAirRaMkMinst("jump", null, null, null, 0n)
      ], [1n, 4n], [1n], null, [cons(2n, 4n)]),
      xaAirRaMkMblkHn(1n, "inner_a", null, null, null, [xaAirRaMkMinst("call", null, null, null, 3n), xaAirRaMkMinst("jump", null, null, null, 0n)], [2n, 4n], [2n], null, null),
      xaAirRaMkMblkHn(2n, "inner_b", null, null, null, [
        xaAirRaMkMinst("h.arena.exit", [xaAirRaMkUse(0n, sym("any"))], [xaAirRaMkDef(1n, sym("any"))], null, 33n),
        xaAirRaMkMinst("h.catch.exit", null, null, null, 129n),
        xaAirRaMkMinst("jump", null, null, null, 0n)
      ], [3n], [3n], null, null),
      xaAirRaMkMblkHn(3n, "join_exit", null, null, null, [
        xaAirRaMkMinst("h.arena.exit", [xaAirRaMkUse(1n, sym("any"))], [xaAirRaMkDef(2n, sym("any"))], null, 33n),
        xaAirRaMkMinst("ret", [xaAirRaMkUse(2n, sym("any"))], null, null, 0n)
      ], null, null, null, null),
      xaAirRaMkMblkHn(4n, "catch_h", true, true, null, [xaAirRaMkMinst("jump", null, null, null, 0n)], [3n], [3n], null, null)
    ]
  ), true, true, null);
  const ceArCfg = xaAirRaComputeArenaCfg(xaAirRaMfnBlks(ceArMfn), xaAirRaLinOrder(ceArMfn));
  const ceArX64 = xaAirRaAllocate(ceArMfn, tx64);
  const ceArA64 = xaAirRaAllocate(ceArMfn, ta64);
  const ceArFx64 = xaAirRaAllocateFast(ceArMfn, tx64);
  const ceArFa64 = xaAirRaAllocateFast(ceArMfn, ta64);
  const ceArOk = (
    al_equal(tail(ceArCfg).get(4n), [1n])
      ? (
        al_equal(tail(ceArCfg).get(3n), [1n])
          ? (
            al_truthy(nth(0n, xaAirRaCheckResult(ceArMfn, tx64, ceArX64)))
              ? (
                al_truthy(nth(0n, xaAirRaCheckResult(ceArMfn, ta64, ceArA64)))
                  ? (
                    al_truthy(nth(0n, xaAirRaCheckResult(ceArMfn, tx64, ceArFx64)))
                      ? (
                        al_truthy(nth(0n, xaAirRaCheckResult(ceArMfn, ta64, ceArFa64)))
                          ? (
                            al_truthy(xaAirRaInListP(xaAirRaResLocMap(ceArX64).get(0n), nth(1n, nth(1n, xaAirRaResScrubPlan(ceArX64)))))
                              ? xaAirRaInListP(xaAirRaResLocMap(ceArA64).get(0n), nth(1n, nth(1n, xaAirRaResScrubPlan(ceArA64))))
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
  return [
    (
      al_truthy(pc1)
        ? (
          al_truthy(pc2)
            ? (
              al_truthy(pc3)
                ? (
                  al_truthy(pcA64SimdFpOk)
                    ? (
                      al_truthy(pcErrTmp)
                        ? (
                          al_truthy(pcErrDup)
                            ? (
                              al_truthy(nth(0n, bAirX64))
                                ? (
                                  al_truthy(nth(1n, bAirX64))
                                    ? (
                                      al_truthy(nth(0n, bAirA64))
                                        ? (
                                          al_truthy(nth(1n, bAirA64))
                                            ? (
                                              al_truthy(arenaNestedOk)
                                                ? (
                                                  al_truthy(arenaHandlerOk)
                                                    ? (
                                                      al_truthy(arenaEdgeOk)
                                                        ? (
                                                          al_truthy(catchOk)
                                                            ? (
                                                              al_truthy(rawSpOk)
                                                                ? (
                                                                  al_truthy(rpoOk)
                                                                    ? (
                                                                      al_truthy(allocaOk)
                                                                        ? (
                                                                          al_truthy(tcOk)
                                                                            ? (
                                                                              al_truthy(rawRootOk)
                                                                                ? (
                                                                                  al_truthy(livEqOk)
                                                                                    ? (
                                                                                      al_truthy(cspOk)
                                                                                        ? (
                                                                                          al_truthy(ccChainOk)
                                                                                            ? (
                                                                                              al_truthy(fastAeOk)
                                                                                                ? (
                                                                                                  al_truthy(ceArOk)
                                                                                                    ? (
                                                                                                      al_truthy(xaAirRaSpillHomesTest())
                                                                                                        ? (
                                                                                                          al_truthy(xaAirRaCompactCrossingTest(tx64))
                                                                                                            ? (
                                                                                                              al_truthy(xaAirRaCompactCrossingTest(ta64))
                                                                                                                ? (
                                                                                                                  (nth(0n, negChk) === null)
                                                                                                                    ? (
                                                                                                                      al_truthy(nth(0n, bStressX64))
                                                                                                                        ? (
                                                                                                                          al_truthy(nth(1n, bStressX64))
                                                                                                                            ? (al_truthy(nth(0n, bStressA64)) ? nth(1n, bStressA64) : null)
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
    [sym("parcopy"), pc1, pc2, pc3, pcA64SimdFpOk, pcErrTmp, pcErrDup],
    [sym("air-x64"), nth(0n, bAirX64), nth(1n, bAirX64), nth(4n, bAirX64)],
    [sym("air-a64"), nth(0n, bAirA64), nth(1n, bAirA64), nth(4n, bAirA64)],
    [sym("nested-arena"), arenaNestedOk],
    [sym("arena-handler"), arenaHandlerOk],
    [sym("arena-edge"), arenaEdgeOk],
    [sym("catch"), catchOk],
    [sym("raw-sp"), rawSpOk],
    [sym("rpo"), rpoOk],
    [sym("alloca"), allocaOk],
    [sym("tailcall-rpo"), tcOk],
    [sym("raw-root"), rawRootOk],
    [sym("liv-bm-eq"), livEqOk],
    [sym("cc-chain"), ccChainOk],
    [sym("fast-ae"), fastAeOk, fastAeChkX64, fastAeChkA64],
    [sym("catch-arena-snap"), ceArOk],
    [sym("neg-caught"), al_bool((nth(0n, negChk) === null))],
    [sym("stress-x64"), bStressX64],
    [sym("stress-a64"), bStressA64]
  ];
}

