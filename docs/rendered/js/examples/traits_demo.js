// [Alien pure view (js) | 41 fns, 3 structs | 3 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
function mapPut(m, k, v) { const out = new Map(m); out.set(k, v); return out; }
function cons(a, b) { return [a, b]; }
// Alien semantics helpers used below
const sym = (s) => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x) => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_truthy = (x) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
function al_equal(a, b) { // equal: structural (NaN != NaN even in shared containers); returns true or null
  if (a === null || typeof a !== "object") return a === b ? true : null;
  if (b === null || typeof b !== "object") return null;
  if (Array.isArray(a) !== Array.isArray(b)) return null;
  if (a instanceof Map && b instanceof Map) return (a.size === b.size && [...a].every(([k, v]) => b.has(k) && al_equal(k, k) === true && al_equal(v, b.get(k)) === true)) ? true : null;
  if (a.constructor !== b.constructor) return null;
  const ka = Object.keys(a), kb = Object.keys(b);
  return (ka.length === kb.length && ka.every((k) => Object.prototype.hasOwnProperty.call(b, k) && al_equal(a[k], b[k]) === true)) ? true : null;
}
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
function al_len(v) { // len: nil -> 0n, strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
  if (v === null) return 0n;
  return BigInt(typeof v === "string" ? al_bytes(v).length : (v instanceof Map ? v.size : v.length));
}
function al_map_get_or(m, k, d) { // preserves nil values when key is present
  if (!(m instanceof Map)) throw new TypeError("map-get-or: expected map");
  return m.has(k) ? m.get(k) : d;
}

/** Named record ordered by points first and tag second, showing traits over a user struct type. */
class Score {
  constructor(tag, pts) {
    this.tag = tag;
    this.pts = pts;
    Object.freeze(this);
  }
}

/** Total order over one type: cmp returns a negative, zero, or positive i64 like strcmp. */
/**
 * Alien trait Ord: statically monomorphized, zero runtime dispatch.
 * @template A
 * @typedef {Object} Ord
 * @property {(x: A, y: A) => bigint} cmp
 */

/** Rendering of one type to a stable, human-readable string. */
/**
 * Alien trait Show: statically monomorphized, zero runtime dispatch.
 * @template A
 * @typedef {Object} Show
 * @property {(x: A) => string} show
 */

/**
 * Three-way integer comparison normalized to -1/0/1, contracted so callers may rely on the sign
 * alone and never on a subtraction that could overflow the 61-bit fixnum range.
 */
// local
/** @param {bigint} x @param {bigint} y @ensures ((result >= -1n) && (result <= 1n)) @returns {bigint} */
function i64Cmp(x, y) {
  if ((x < y)) {
    return -1n;
  } else if ((x > y)) {
    return 1n;
  } else {
    return 0n;
  }
}

/** @param {bigint} x @param {bigint} y @returns {bigint} */
function ordI64Cmp(x, y) {
  return i64Cmp(x, y);
}

/** Alien impl (Ord i64) @type {Ord<bigint>} */
const Ord_i64 = Object.freeze({ cmp: ordI64Cmp });

/** @param {bigint} x @returns {string} */
function showI64Show(x) {
  return al_str(x);
}

/** Alien impl (Show i64) @type {Show<bigint>} */
const Show_i64 = Object.freeze({ show: showI64Show });

/** Compares two strings byte by byte from index i, the loop behind the (Ord str) impl. */
// local
/** @param {string} x @param {string} y @param {bigint} i @requires ((i >= 0n) && (i <= al_len(x))) @returns {bigint} */
function strCmpAt(x, y, i) {
  // decreases: (al_len(x) - i)
  if (((i >= al_len(x)) && (i >= al_len(y)))) {
    return 0n;
  } else if ((i >= al_len(x))) {
    return -1n;
  } else if ((i >= al_len(y))) {
    return 1n;
  } else if ((al_at(x, i) < al_at(y, i))) {
    return -1n;
  } else if ((al_at(x, i) > al_at(y, i))) {
    return 1n;
  } else {
    return strCmpAt(x, y, (i + 1n));
  }
}

/** @param {string} x @param {string} y @returns {bigint} */
function ordStrCmp(x, y) {
  return strCmpAt(x, y, 0n);
}

/** Alien impl (Ord str) @type {Ord<string>} */
const Ord_str = Object.freeze({ cmp: ordStrCmp });

/** @param {string} x @returns {string} */
function showStrShow(x) {
  return x;
}

/** Alien impl (Show str) @type {Show<string>} */
const Show_str = Object.freeze({ show: showStrShow });

/** @param {Score} x @param {Score} y @returns {bigint} */
function ordScoreCmp(x, y) {
  const d = cmp(scorePts(x), scorePts(y));
  if ((d === 0n)) {
    return cmp(scoreTag(x), scoreTag(y));
  } else {
    return d;
  }
}

/** Alien impl (Ord score) @type {Ord<Score>} */
const Ord_score = Object.freeze({ cmp: ordScoreCmp });

// Alien resolves this trait method statically; this view forwards to the impls.
function cmp(x, y) {
  if (typeof x === "bigint") {
    return ordI64Cmp(x, y);
  }
  if (typeof x === "string") {
    return ordStrCmp(x, y);
  }
  return ordScoreCmp(x, y);
}

/** @param {Score} x @returns {string} */
function showScoreShow(x) {
  return (scoreTag(x) + ":" + al_str(scorePts(x)));
}

/** Alien impl (Show score) @type {Show<Score>} */
const Show_score = Object.freeze({ show: showScoreShow });

// Alien resolves this trait method statically; this view forwards to the impls.
function show(x) {
  if (typeof x === "bigint") {
    return showI64Show(x);
  }
  if (typeof x === "string") {
    return showStrShow(x);
  }
  return showScoreShow(x);
}

/** Reverses one element list onto acc in a single tail-recursive pass, the loop every worker shares. */
// local
/** @template A @param {readonly A[]} xs @param {readonly A[]} acc @returns {readonly A[]} */
function revOnto(xs, acc) {
  if ((xs === null)) {
    return acc;
  } else {
    return revOnto(tail(xs), cons(head(xs), acc));
  }
}

/** Reverses a list of runs, the same loop one level up, so each merge pass can rebuild in input order. */
// local
/** @template A @param {readonly (readonly A[])[]} runs @param {readonly (readonly A[])[]} acc @returns {readonly (readonly A[])[]} */
function revRuns(runs, acc) {
  if ((runs === null)) {
    return acc;
  } else {
    return revRuns(tail(runs), cons(head(runs), acc));
  }
}

/** Merges two Ord-sorted lists into one, accumulating in reverse to stay tail recursive and stable. */
// local
/** @requires A: Ord @template A @param {readonly A[]} xs @param {readonly A[]} ys @param {readonly A[]} acc @returns {readonly A[]} */
function mergeOnto(xs, ys, acc) {
  if ((xs === null)) {
    return revOnto(acc, ys);
  } else if ((ys === null)) {
    return revOnto(acc, xs);
  } else if ((cmp(head(xs), head(ys)) <= 0n)) {
    return mergeOnto(tail(xs), ys, cons(head(xs), acc));
  } else {
    return mergeOnto(xs, tail(ys), cons(head(ys), acc));
  }
}

/** Wraps one element as a one-element run, the base case every bottom-up merge starts from. */
// local
/** @template A @param {A} x @returns {readonly A[]} */
function oneRun(x) {
  return [x];
}

/** Seeds the bottom-up sort with one single-element run per input element, in input order. */
// local
/** @template A @param {readonly A[]} xs @param {readonly (readonly A[])[]} acc @returns {readonly (readonly A[])[]} */
function singletons(xs, acc) {
  if ((xs === null)) {
    return revRuns(acc, null);
  } else {
    return singletons(tail(xs), cons(oneRun(head(xs)), acc));
  }
}

/** Merges adjacent run pairs once, halving the run count while preserving stability. */
// local
/** @requires A: Ord @template A @param {readonly (readonly A[])[]} runs @param {readonly (readonly A[])[]} acc @returns {readonly (readonly A[])[]} */
function mergePass(runs, acc) {
  if ((runs === null)) {
    return revRuns(acc, null);
  } else if ((tail(runs) === null)) {
    return mergePass(tail(runs), cons(mergeOnto(head(runs), null, null), acc));
  } else {
    return mergePass(tail(tail(runs)), cons(mergeOnto(head(runs), head(tail(runs)), null), acc));
  }
}

/** Repeats merge passes until a single run remains, giving O(n log n) merges in O(1) stack. */
// local
/** @requires A: Ord @template A @param {readonly (readonly A[])[]} runs @returns {readonly A[]} */
function mergeRounds(runs) {
  if ((runs === null)) {
    return null;
  } else if ((tail(runs) === null)) {
    return head(runs);
  } else {
    return mergeRounds(mergePass(runs, null));
  }
}

/** Stable bottom-up merge sort for any Ord type, specialized per element type with no dispatch. */
/** @requires A: Ord @template A @param {readonly A[]} xs @returns {readonly A[]} */
function mergeSort(xs) {
  return mergeRounds(singletons(xs, null));
}

/** Clamps x into the inclusive lo..hi window of any Ord type, returning one of its three arguments. */
/** @requires A: Ord @template A @param {A} x @param {A} lo @param {A} hi @ensures (al_equal(result, x) || al_equal(result, lo) || al_equal(result, hi)) @returns {A} */
function clamp(x, lo, hi) {
  if ((cmp(x, lo) < 0n)) {
    return lo;
  } else if ((cmp(x, hi) > 0n)) {
    return hi;
  } else {
    return x;
  }
}

/** Applies an effect-annotated transform to every element, preserving order and the caller's effect. */
// local
/** @template A @param {((a0: A) => A)} f @param {readonly A[]} xs @param {readonly A[]} acc @caps !e @returns {readonly A[]} */
function mapOnto(f, xs, acc) {
  if ((xs === null)) {
    return revOnto(acc, null);
  } else {
    return mapOnto(f, tail(xs), cons(f(head(xs)), acc));
  }
}

/** Sorts first, then maps: one constrained generic that is generic in its element type and its effect. */
/** @requires A: Ord @template A @param {((a0: A) => A)} f @param {readonly A[]} xs @caps !e @returns {readonly A[]} */
function mapSorted(f, xs) {
  return mapOnto(f, mergeSort(xs), null);
}

/** Joins shown elements with commas, the tail-recursive worker behind render. */
// local
/** @requires A: Show @template A @param {readonly A[]} xs @param {string} acc @returns {string} */
function showOnto(xs, acc) {
  if ((xs === null)) {
    return acc;
  } else {
    return showOnto(tail(xs), (al_equal(acc, "") ? show(head(xs)) : (acc + "," + show(head(xs)))));
  }
}

/** Renders any Show list as a single comma-separated line, so every demo row prints identically. */
/** @requires A: Show @template A @param {readonly A[]} xs @returns {string} */
function render(xs) {
  return showOnto(xs, "");
}

/** Doubles a score's points, the pure transform passed to map-sorted at the Score instance. */
// local
/** @param {Score} s @returns {Score} */
function doublePts(s) {
  return makeScore(scoreTag(s), (2n * scorePts(s)));
}

/** Integer sample carrying duplicates and negatives, declared so its element type is inferable. */
// local
/** @returns {readonly bigint[]} */
function nums() {
  return [42n, -7n, 13n, 0n, 13n, 99n, -7n];
}

/** String sample carrying a duplicate and a shared prefix, to exercise lexicographic byte order. */
// local
/** @returns {readonly string[]} */
function fruits() {
  return ["pear", "fig", "apple", "fig", "quince"];
}

/** Score roster whose ties on points are broken by tag, exercising both impls of the struct type. */
// local
/** @returns {readonly Score[]} */
function roster() {
  return [makeScore("mu", 30n), makeScore("alpha", 12n), makeScore("zeta", 30n), makeScore("beta", 7n)];
}

/** Structural record with an optional :note key, checked statically on map literals and updates. */
/** @typedef {Map<symbol, *>} ScoreRec */

/** Multi-parameter conversion trait resolved at compile time from argument and expected types. */
/**
 * Alien trait Convert: statically monomorphized, zero runtime dispatch.
 * @template A, B
 * @typedef {Object} Convert
 * @property {(x: A) => B} convert
 */

/** @param {bigint} x @returns {string} */
function convertI64StrConvert(x) {
  return al_str(x);
}

/** Alien impl (Convert i64 str) @type {Convert<bigint, string>} */
const Convert_i64_str = Object.freeze({ convert: convertI64StrConvert });

/** @param {Score} x @returns {string} */
function convertScoreStrConvert(x) {
  return (scoreTag(x) + "=" + al_str(scorePts(x)));
}

/** Alien impl (Convert score str) @type {Convert<Score, string>} */
const Convert_score_str = Object.freeze({ convert: convertScoreStrConvert });

/** Renders a ScoreRec structural record, including its optional :note when present. */
// local
/** @param {ScoreRec} x @returns {string} */
function formatRec(x) {
  const note = al_map_get_or(x, sym(":note"), "");
  if (al_equal(note, "")) {
    return ((x.get(sym(":tag")) ?? null) + ":" + al_str((x.get(sym(":pts")) ?? null)));
  } else {
    return ((x.get(sym(":tag")) ?? null) + ":" + al_str((x.get(sym(":pts")) ?? null)) + "[" + note + "]");
  }
}

/** Sequence trait with an associated element type Elem, avoiding extra type parameters on callers. */
/**
 * Alien trait Seq: statically monomorphized, zero runtime dispatch.
 * @template C, Elem
 * @typedef {Object} Seq
 * @property {(xs: C) => (Elem | null)} seqHead
 * @property {(xs: C) => bigint} seqLen
 */

/** @template A @param {readonly A[]} xs @returns {(A | null)} */
function seqListSeqHead(xs) {
  if ((xs === null)) {
    return null;
  } else {
    return head(xs);
  }
}

/** @template A @param {readonly A[]} xs @returns {bigint} */
function seqListSeqLen(xs) {
  return al_len(xs);
}

/** Alien impl (Seq (list a)) @template A @returns {Seq<readonly A[], A>} */
const Seq_list = () => Object.freeze({ seqHead: seqListSeqHead, seqLen: seqListSeqLen });

/** @param {string} xs @returns {(bigint | null)} */
function seqStrSeqHead(xs) {
  if ((al_len(xs) === 0n)) {
    return null;
  } else {
    return al_at(xs, 0n);
  }
}

/** @param {string} xs @returns {bigint} */
function seqStrSeqLen(xs) {
  return al_len(xs);
}

/** Alien impl (Seq str) @type {Seq<string, bigint>} */
const Seq_str = Object.freeze({ seqHead: seqStrSeqHead, seqLen: seqStrSeqLen });

/** Returns the leading element of any Seq container, falling back to default d when empty. */
/** @param {Seq<C, ElemC>} __xar_w0 @template ElemC @template C @param {C} xs @param {ElemC} d @returns {ElemC} */
function firstOr(__xar_w0, xs, d) {
  const h = __xar_w0.seqHead(xs);
  if ((h === null)) {
    return d;
  } else {
    return h;
  }
}

/** Row-polymorphic updater that replaces :tag while preserving every other key of the caller's record. */
/** @param {Map<symbol, *>} rec @param {string} tag @returns {Map<symbol, *>} */
function withTag(rec, tag) {
  return mapPut(rec, sym(":tag"), tag);
}

/**
 * Key-value source whose lookups perform effect !e: each impl binds !e, to !pure for an in-memory map or
 * to a capability for an effectful source (the !fs-ro FileStore of examples/traits_fs_demo.aln).
 */
/**
 * Alien trait Store: statically monomorphized, zero runtime dispatch.
 * Effects: !e
 * @template S
 * @typedef {Object} Store
 * @property {(x: S, k: string) => (string | null)} storeGet
 */

/** Pure in-memory store. */
class MemStore {
  constructor(m) {
    this.m = m;
    Object.freeze(this);
  }
}

/** Overlay store: a pure top map consulted before a base store of any type and any effects. */
/** @template S */
class Layered {
  constructor(top, base) {
    this.top = top;
    this.base = base;
    Object.freeze(this);
  }
}

/** @param {MemStore} x @param {string} k @returns {(string | null)} */
function storeMemstoreStoreGet(x, k) {
  return (memstoreM(x).get(k) ?? null);
}

/** Alien impl (Store memstore) @type {Store<MemStore>} */
const Store_memstore = Object.freeze({ storeGet: storeMemstoreStoreGet });

/** @requires S: Store @template S @param {Layered<S>} x @param {string} k @returns {(string | null)} */
function storeLayeredSStoreGet(x, k) {
  const h = (layeredTop(x).get(k) ?? null);
  if (al_truthy(h)) {
    return h;
  } else {
    return storeGet(layeredBase(x), k);
  }
}

/** Alien impl (Store layered-s) requires S: Store @template S @type {Store<Layered<S>>} */
const Store_layered_s = Object.freeze({ storeGet: storeLayeredSStoreGet });

// Alien resolves this trait method statically; this view forwards to the impls.
function storeGet(x, k) {
  if (x instanceof MemStore) {
    return storeMemstoreStoreGet(x, k);
  }
  return storeLayeredSStoreGet(x, k);
}

/**
 * Effect-polymorphic lookup with a default: each specialization takes its store's effects, so the pure
 * instances below run under --caps none and an effectful store requires its capability at the caller.
 */
/** @requires A: Store @template A @param {A} st @param {string} k @param {string} d @caps !e @returns {string} */
function fetchOr(st, k, d) {
  const v = storeGet(st, k);
  if (al_truthy(v)) {
    return v;
  } else {
    return d;
  }
}

/** Joins a heterogeneous list of (dyn Show) trait objects, each dispatched through its own pack's vtable. */
// local
/** @param {readonly Show[]} xs @param {string} acc @returns {string} */
function showDyns(xs, acc) {
  if ((xs === null)) {
    return acc;
  } else {
    return showDyns(tail(xs), (() => {
      const s = head(xs).show();
      if (al_equal(acc, "")) {
        return s;
      } else {
        return (acc + "," + s);
      }
    })());
  }
}

/** First store in a (dyn Store) chain holding k, or d; one loop serves packs of different concrete types. */
// local
/** @param {readonly Store[]} xs @param {string} k @param {string} d @returns {string} */
function dynFetch(xs, k, d) {
  if ((xs === null)) {
    return d;
  } else {
    const v = head(xs).storeGet(k);
    if (al_truthy(v)) {
      return v;
    } else {
      return dynFetch(tail(xs), k, d);
    }
  }
}

/**
 * The Wave-T18B rows: effect-polymorphic lookups on a pure and a layered store, then the same Show and
 * Store traits used as runtime trait objects over heterogeneous element types.
 */
// local
/** @returns {readonly string[]} */
function t18bRows() {
  const mem = makeMemstore(new Map([["lang", "alien"], ["ed", "mem"]]));
  const layered = makeLayered(new Map([["ed", "top"]]), mem);
  const shows = [
    ((__d) => ({ show: () => Show_i64.show(__d) }))(42n),
    ((__d) => ({ show: () => Show_str.show(__d) }))("fig"),
    ((__d) => ({ show: () => Show_score.show(__d) }))(makeScore("mu", 30n))
  ];
  const chain = [
    ((__d) => ({ storeGet: (k) => Store_layered_s.storeGet(__d, k) }))(layered),
    ((__d) => ({ storeGet: (k) => Store_memstore.storeGet(__d, k) }))(mem)
  ];
  return [
    ("fetch=" + fetchOr(mem, "lang", "?") + "/" + fetchOr(layered, "ed", "?") + "/" + fetchOr(layered, "zz", "-")),
    ("dyn=" + showDyns(shows, "")),
    ("chain=" + dynFetch(chain, "ed", "-") + "/" + dynFetch(chain, "lang", "-") + "/" + dynFetch(chain, "zz", "-"))
  ];
}

/** One generic sort, one generic clamp, an effect-polymorphic map, and the Wave-T15 and Wave-T18B demos. */
/** @returns {readonly string[]} */
function main() {
  const clampedI64 = [clamp(42n, 0n, 10n), clamp(-7n, 0n, 10n), clamp(5n, 0n, 10n)];
  const clampedStr = [clamp("pear", "fig", "kiwi"), clamp("ant", "fig", "kiwi")];
  const clampedScore = [clamp(makeScore("mu", 30n), makeScore("beta", 7n), makeScore("alpha", 12n))];
  const rec0 = new Map([[sym(":tag"), "omega"], [sym(":pts"), 42n]]);
  const rec1 = withTag(mapPut(rec0, sym(":note"), "top"), "prime");
  const convN = Convert_i64_str.convert(42n);
  const convS = Convert_score_str.convert(makeScore("omega", 42n));
  const lead = firstOr(Seq_list(), mergeSort(roster()), makeScore("none", 0n));
  const leadByte = firstOr(Seq_str, "Alien", 0n);
  return append(
    [
      render(mergeSort(nums())),
      render(mergeSort(fruits())),
      render(mergeSort(roster())),
      render(clampedI64),
      render(clampedStr),
      render(clampedScore),
      render(mapSorted(doublePts, roster())),
      (convN + "/" + convS),
      formatRec(rec1),
      (show(lead) + "/" + al_str(Seq_list().seqLen(roster()))),
      ("b0=" + al_str(leadByte) + "/len=" + al_str(Seq_str.seqLen("Alien")))
    ],
    t18bRows()
  );
}

