// [Alien pure view (ts) | 41 fns, 3 structs | 3 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
type AlRecord<T> = ReadonlyMap<symbol, T[keyof T]>;
function mapPut(m: any, k: any, v: any): any { const out = new Map(m); out.set(k, v); return out; }
function cons<A, B>(a: A, b: B): [A, B] { return [a, b]; }
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x: any): string => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_truthy = (x: any) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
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

/** Named record ordered by points first and tag second, showing traits over a user struct type. */
export interface Score {
  readonly tag: string;
  readonly pts: bigint;
}

/** Total order over one type: cmp returns a negative, zero, or positive i64 like strcmp. */
/** Alien trait Ord: statically monomorphized, zero runtime dispatch. */
export interface Ord<A = unknown> {
  cmp(x: A, y: A): bigint;
}

/** Rendering of one type to a stable, human-readable string. */
/** Alien trait Show: statically monomorphized, zero runtime dispatch. */
export interface Show<A = unknown> {
  show(x: A): string;
}

export interface ShowDyn {
  show(): string;
}

/**
 * Three-way integer comparison normalized to -1/0/1, contracted so callers may rely on the sign
 * alone and never on a subtraction that could overflow the 61-bit fixnum range.
 */
// local
/** @ensures ((result >= -1n) && (result <= 1n)) */
function i64Cmp(x: bigint, y: bigint): bigint {
  if ((x < y)) {
    return -1n;
  } else if ((x > y)) {
    return 1n;
  } else {
    return 0n;
  }
}

export function ordI64Cmp(x: bigint, y: bigint): bigint {
  return i64Cmp(x, y);
}

/** Alien impl (Ord i64) */
const Ord_i64: Ord<bigint> = { cmp: ordI64Cmp };

export function showI64Show(x: bigint): string {
  return al_str(x);
}

/** Alien impl (Show i64) */
const Show_i64: Show<bigint> = { show: showI64Show };

/** Compares two strings byte by byte from index i, the loop behind the (Ord str) impl. */
// local
/** @requires ((i >= 0n) && (i <= al_len(x))) */
function strCmpAt(x: string, y: string, i: bigint): bigint {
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

export function ordStrCmp(x: string, y: string): bigint {
  return strCmpAt(x, y, 0n);
}

/** Alien impl (Ord str) */
const Ord_str: Ord<string> = { cmp: ordStrCmp };

export function showStrShow(x: string): string {
  return x;
}

/** Alien impl (Show str) */
const Show_str: Show<string> = { show: showStrShow };

export function ordScoreCmp(x: Score, y: Score): bigint {
  const d = cmp(scorePts(x), scorePts(y));
  if ((d === 0n)) {
    return cmp(scoreTag(x), scoreTag(y));
  } else {
    return d;
  }
}

/** Alien impl (Ord score) */
const Ord_score: Ord<Score> = { cmp: ordScoreCmp };

// Alien resolves this trait method statically; this view forwards to the impls.
export function cmp(x: any, y: any): any {
  if (typeof x === "bigint") {
    return ordI64Cmp(x, y);
  }
  if (typeof x === "string") {
    return ordStrCmp(x, y);
  }
  return ordScoreCmp(x, y);
}

export function showScoreShow(x: Score): string {
  return (scoreTag(x) + ":" + al_str(scorePts(x)));
}

/** Alien impl (Show score) */
const Show_score: Show<Score> = { show: showScoreShow };

// Alien resolves this trait method statically; this view forwards to the impls.
export function show(x: any): any {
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
function revOnto<A>(xs: readonly A[], acc: readonly A[]): readonly A[] {
  if ((xs === null)) {
    return acc;
  } else {
    return revOnto(tail(xs), cons(head(xs), acc));
  }
}

/** Reverses a list of runs, the same loop one level up, so each merge pass can rebuild in input order. */
// local
function revRuns<A>(runs: readonly (readonly A[])[], acc: readonly (readonly A[])[]): readonly (readonly A[])[] {
  if ((runs === null)) {
    return acc;
  } else {
    return revRuns(tail(runs), cons(head(runs), acc));
  }
}

/** Merges two Ord-sorted lists into one, accumulating in reverse to stay tail recursive and stable. */
// local
function mergeOnto<A extends Ord>(xs: readonly A[], ys: readonly A[], acc: readonly A[]): readonly A[] {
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
function oneRun<A>(x: A): readonly A[] {
  return [x];
}

/** Seeds the bottom-up sort with one single-element run per input element, in input order. */
// local
function singletons<A>(xs: readonly A[], acc: readonly (readonly A[])[]): readonly (readonly A[])[] {
  if ((xs === null)) {
    return revRuns(acc, null);
  } else {
    return singletons(tail(xs), cons(oneRun(head(xs)), acc));
  }
}

/** Merges adjacent run pairs once, halving the run count while preserving stability. */
// local
function mergePass<A extends Ord>(runs: readonly (readonly A[])[], acc: readonly (readonly A[])[]): readonly (readonly A[])[] {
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
function mergeRounds<A extends Ord>(runs: readonly (readonly A[])[]): readonly A[] {
  if ((runs === null)) {
    return null;
  } else if ((tail(runs) === null)) {
    return head(runs);
  } else {
    return mergeRounds(mergePass(runs, null));
  }
}

/** Stable bottom-up merge sort for any Ord type, specialized per element type with no dispatch. */
export function mergeSort<A extends Ord>(xs: readonly A[]): readonly A[] {
  return mergeRounds(singletons(xs, null));
}

/** Clamps x into the inclusive lo..hi window of any Ord type, returning one of its three arguments. */
/** @ensures (al_equal(result, x) || al_equal(result, lo) || al_equal(result, hi)) */
export function clamp<A extends Ord>(x: A, lo: A, hi: A): A {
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
/** @caps !e */
function mapOnto<A>(f: ((a0: A) => A), xs: readonly A[], acc: readonly A[]): readonly A[] {
  if ((xs === null)) {
    return revOnto(acc, null);
  } else {
    return mapOnto(f, tail(xs), cons(f(head(xs)), acc));
  }
}

/** Sorts first, then maps: one constrained generic that is generic in its element type and its effect. */
/** @caps !e */
export function mapSorted<A extends Ord>(f: ((a0: A) => A), xs: readonly A[]): readonly A[] {
  return mapOnto(f, mergeSort(xs), null);
}

/** Joins shown elements with commas, the tail-recursive worker behind render. */
// local
function showOnto<A extends Show>(xs: readonly A[], acc: string): string {
  if ((xs === null)) {
    return acc;
  } else {
    return showOnto(tail(xs), (al_equal(acc, "") ? show(head(xs)) : (acc + "," + show(head(xs)))));
  }
}

/** Renders any Show list as a single comma-separated line, so every demo row prints identically. */
export function render<A extends Show>(xs: readonly A[]): string {
  return showOnto(xs, "");
}

/** Doubles a score's points, the pure transform passed to map-sorted at the Score instance. */
// local
function doublePts(s: Score): Score {
  return makeScore(scoreTag(s), (2n * scorePts(s)));
}

/** Integer sample carrying duplicates and negatives, declared so its element type is inferable. */
// local
function nums(): readonly bigint[] {
  return [42n, -7n, 13n, 0n, 13n, 99n, -7n];
}

/** String sample carrying a duplicate and a shared prefix, to exercise lexicographic byte order. */
// local
function fruits(): readonly string[] {
  return ["pear", "fig", "apple", "fig", "quince"];
}

/** Score roster whose ties on points are broken by tag, exercising both impls of the struct type. */
// local
function roster(): readonly Score[] {
  return [makeScore("mu", 30n), makeScore("alpha", 12n), makeScore("zeta", 30n), makeScore("beta", 7n)];
}

/** Structural record with an optional :note key, checked statically on map literals and updates. */
export type ScoreRec = AlRecord<{ ":note"?: string | null; ":pts": bigint; ":tag": string }>;

/** Multi-parameter conversion trait resolved at compile time from argument and expected types. */
/** Alien trait Convert: statically monomorphized, zero runtime dispatch. */
export interface Convert<A, B> {
  convert(x: A): B;
}

export function convertI64StrConvert(x: bigint): string {
  return al_str(x);
}

/** Alien impl (Convert i64 str) */
export const Convert_i64_str: Convert<bigint, string> = { convert: convertI64StrConvert };

export function convertScoreStrConvert(x: Score): string {
  return (scoreTag(x) + "=" + al_str(scorePts(x)));
}

/** Alien impl (Convert score str) */
export const Convert_score_str: Convert<Score, string> = { convert: convertScoreStrConvert };

/** Renders a ScoreRec structural record, including its optional :note when present. */
// local
function formatRec(x: ScoreRec): string {
  const note = al_map_get_or(x, sym(":note"), "");
  if (al_equal(note, "")) {
    return (scorerecGetTag(x) + ":" + al_str(scorerecGetPts(x)));
  } else {
    return (scorerecGetTag(x) + ":" + al_str(scorerecGetPts(x)) + "[" + note + "]");
  }
}

/** Sequence trait with an associated element type Elem, avoiding extra type parameters on callers. */
/** Alien trait Seq: statically monomorphized, zero runtime dispatch. */
export interface Seq<C, Elem = unknown> {
  seqHead(xs: C): Elem | null;
  seqLen(xs: C): bigint;
}

export function seqListSeqHead<A>(xs: readonly A[]): A | null {
  if ((xs === null)) {
    return null;
  } else {
    return head(xs);
  }
}

export function seqListSeqLen<A>(xs: readonly A[]): bigint {
  return al_len(xs);
}

/** Alien impl (Seq (list a)) */
export const Seq_list = <A>(): Seq<readonly A[], A> => ({ seqHead: seqListSeqHead, seqLen: seqListSeqLen });

export function seqStrSeqHead(xs: string): bigint | null {
  if ((al_len(xs) === 0n)) {
    return null;
  } else {
    return al_at(xs, 0n);
  }
}

export function seqStrSeqLen(xs: string): bigint {
  return al_len(xs);
}

/** Alien impl (Seq str) */
export const Seq_str: Seq<string, bigint> = { seqHead: seqStrSeqHead, seqLen: seqStrSeqLen };

/** Returns the leading element of any Seq container, falling back to default d when empty. */
export function firstOr<C, ElemC>(__xar_w0: Seq<C, ElemC>, xs: C, d: ElemC): ElemC {
  const h = __xar_w0.seqHead(xs);
  if ((h === null)) {
    return d;
  } else {
    return h;
  }
}

/** Row-polymorphic updater that replaces :tag while preserving every other key of the caller's record. */
export function withTag(rec: ReadonlyMap<unknown, unknown>, tag: string): ReadonlyMap<unknown, unknown> {
  return mapPut(rec, sym(":tag"), tag);
}

/**
 * Key-value source whose lookups perform effect !e: each impl binds !e, to !pure for an in-memory map or
 * to a capability for an effectful source (the !fs-ro FileStore of examples/traits_fs_demo.aln).
 */
/** Alien trait Store: statically monomorphized, zero runtime dispatch. */
// Effects: !e
export interface Store<S = unknown> {
  storeGet(x: S, k: string): string | null;
}

export interface StoreDyn {
  storeGet(k: string): string | null;
}

/** Pure in-memory store. */
export interface MemStore {
  readonly m: ReadonlyMap<string, string>;
}

/** Overlay store: a pure top map consulted before a base store of any type and any effects. */
export interface Layered<S> {
  readonly top: ReadonlyMap<string, string>;
  readonly base: S;
}

export function storeMemstoreStoreGet(x: MemStore, k: string): string | null {
  return (memstoreM(x).get(k) ?? null);
}

/** Alien impl (Store memstore) */
const Store_memstore: Store<MemStore> = { storeGet: storeMemstoreStoreGet };

export function storeLayeredSStoreGet<S extends Store>(x: Layered<S>, k: string): string | null {
  const h = (layeredTop(x).get(k) ?? null);
  if (al_truthy(h)) {
    return h;
  } else {
    return storeGet(layeredBase(x), k);
  }
}

/** Alien impl (Store layered-s) */
const Store_layered_s = <S extends Store>(): Store<Layered<S>> => ({ storeGet: storeLayeredSStoreGet });

// Alien resolves this trait method statically; this view forwards to the impls.
export function storeGet(x: any, k: any): any {
  if ((x !== null && typeof x === "object" && !Array.isArray(x) && "m" in x && Object.keys(x).length === 1)) {
    return storeMemstoreStoreGet(x, k);
  }
  return storeLayeredSStoreGet(x, k);
}

/**
 * Effect-polymorphic lookup with a default: each specialization takes its store's effects, so the pure
 * instances below run under --caps none and an effectful store requires its capability at the caller.
 */
/** @caps !e */
export function fetchOr<A extends Store>(st: A, k: string, d: string): string {
  const v = storeGet(st, k);
  if (al_truthy(v)) {
    return v;
  } else {
    return d;
  }
}

/** Joins a heterogeneous list of (dyn Show) trait objects, each dispatched through its own pack's vtable. */
// local
function showDyns(xs: readonly ShowDyn[], acc: string): string {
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
function dynFetch(xs: readonly StoreDyn[], k: string, d: string): string {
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
function t18bRows(): readonly string[] {
  const mem: MemStore = makeMemstore(new Map<any, any>([["lang", "alien"], ["ed", "mem"]]));
  const layered: Layered<MemStore> = makeLayered(new Map<any, any>([["ed", "top"]]), mem);
  const shows: readonly ShowDyn[] = [
    ((__d: bigint): ShowDyn => ({ show: () => Show_i64.show(__d) }))(42n),
    ((__d: string): ShowDyn => ({ show: () => Show_str.show(__d) }))("fig"),
    ((__d: Score): ShowDyn => ({ show: () => Show_score.show(__d) }))(makeScore("mu", 30n))
  ];
  const chain: readonly StoreDyn[] = [
    ((__d: Layered<MemStore>): StoreDyn => ({ storeGet: (k: string) => Store_layered_s<MemStore>().storeGet(__d, k) }))(layered),
    ((__d: MemStore): StoreDyn => ({ storeGet: (k: string) => Store_memstore.storeGet(__d, k) }))(mem)
  ];
  return [
    ("fetch=" + fetchOr(mem, "lang", "?") + "/" + fetchOr(layered, "ed", "?") + "/" + fetchOr(layered, "zz", "-")),
    ("dyn=" + showDyns(shows, "")),
    ("chain=" + dynFetch(chain, "ed", "-") + "/" + dynFetch(chain, "lang", "-") + "/" + dynFetch(chain, "zz", "-"))
  ];
}

/** One generic sort, one generic clamp, an effect-polymorphic map, and the Wave-T15 and Wave-T18B demos. */
export function main(): readonly string[] {
  const clampedI64: readonly bigint[] = [clamp(42n, 0n, 10n), clamp(-7n, 0n, 10n), clamp(5n, 0n, 10n)];
  const clampedStr: readonly string[] = [clamp("pear", "fig", "kiwi"), clamp("ant", "fig", "kiwi")];
  const clampedScore: readonly Score[] = [clamp(makeScore("mu", 30n), makeScore("beta", 7n), makeScore("alpha", 12n))];
  const rec0: ScoreRec = new Map<any, any>([[sym(":tag"), "omega"], [sym(":pts"), 42n]]);
  const rec1: ScoreRec = withTag(mapPut(rec0, sym(":note"), "top"), "prime");
  const convN: string = Convert_i64_str.convert(42n);
  const convS: string = Convert_score_str.convert(makeScore("omega", 42n));
  const lead: Score = firstOr(Seq_list<Score>(), mergeSort(roster()), makeScore("none", 0n));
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
      (show(lead) + "/" + al_str(Seq_list<Score>().seqLen(roster()))),
      ("b0=" + al_str(leadByte) + "/len=" + al_str(Seq_str.seqLen("Alien")))
    ],
    t18bRows()
  );
}

function scorerecGetTag(r: ScoreRec): string {
  return r.get(sym(":tag")) as string;
}

function scorerecGetPts(r: ScoreRec): bigint {
  return r.get(sym(":pts")) as bigint;
}

