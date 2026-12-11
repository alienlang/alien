// [Alien pure view (ts) | 13 fns, 1 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
function _alVecMax(v: any): number {
  if (Array.isArray(v) || v instanceof Float64Array) return 33554432;
  if (v instanceof Float32Array || v instanceof Int32Array) return 134217724;
  if (v instanceof Uint8Array) return 268435456;
  return -1;
}
function alVecAppend(a: Readonly<Float64Array>, b: Readonly<Float64Array>): Float64Array;
function alVecAppend(a: Readonly<Float32Array>, b: Readonly<Float32Array>): Float32Array;
function alVecAppend(a: Readonly<Int32Array>, b: Readonly<Int32Array>): Int32Array;
function alVecAppend(a: Readonly<Uint8Array>, b: Readonly<Uint8Array>): Uint8Array;
function alVecAppend<T>(a: readonly T[], b: readonly T[]): T[];
function alVecAppend(a: any, b: any): any {
  const maxLen = _alVecMax(a);
  if (maxLen < 0) throw new TypeError("vec-append: expected vector");
  if (_alVecMax(b) < 0 || a.constructor !== b.constructor) throw new TypeError("vec-append: vector family mismatch");
  if (a.length + b.length > maxLen) throw new RangeError("vector size limit exceeded");
  if (Array.isArray(a)) return [...a, ...b];
  const out = new a.constructor(a.length + b.length);
  out.set(a, 0); out.set(b, a.length); return out;
}
function alVecPushI64(v: readonly bigint[], x: bigint): bigint[] {
  if (!Array.isArray(v)) throw new TypeError("vec-push: expected i64-vec");
  if (typeof x !== "bigint" || x < -9223372036854775808n || x > 9223372036854775807n) throw new RangeError("i64 out of range");
  if (v.length >= 33554432) throw new RangeError("vector size limit exceeded");
  return [...v, x];
}
function alVecSub(v: Readonly<Float64Array>, lo: bigint, hi: bigint): Float64Array;
function alVecSub(v: Readonly<Float32Array>, lo: bigint, hi: bigint): Float32Array;
function alVecSub(v: Readonly<Int32Array>, lo: bigint, hi: bigint): Int32Array;
function alVecSub(v: Readonly<Uint8Array>, lo: bigint, hi: bigint): Uint8Array;
function alVecSub<T>(v: readonly T[], lo: bigint, hi: bigint): T[];
function alVecSub(v: any, lo: any, hi: any): any {
  if (_alVecMax(v) < 0) throw new TypeError("vec-sub: expected vector");
  if (typeof lo !== "bigint" || typeof hi !== "bigint") throw new TypeError("index must be an integer");
  const i = Number(lo), j = Number(hi);
  if (i < 0 || j < i || j > v.length) throw new RangeError("Index out of bounds");
  return Array.isArray(v) ? v.slice(i, j) : new v.constructor(v.subarray(i, j));
}
function alVecTake(v: Readonly<Float64Array>, k: bigint): Float64Array;
function alVecTake(v: Readonly<Float32Array>, k: bigint): Float32Array;
function alVecTake(v: Readonly<Int32Array>, k: bigint): Int32Array;
function alVecTake(v: Readonly<Uint8Array>, k: bigint): Uint8Array;
function alVecTake<T>(v: readonly T[], k: bigint): T[];
function alVecTake(v: any, k: any): any { return alVecSub(v, 0n, k); }
function alVecDrop(v: Readonly<Float64Array>, k: bigint): Float64Array;
function alVecDrop(v: Readonly<Float32Array>, k: bigint): Float32Array;
function alVecDrop(v: Readonly<Int32Array>, k: bigint): Int32Array;
function alVecDrop(v: Readonly<Uint8Array>, k: bigint): Uint8Array;
function alVecDrop<T>(v: readonly T[], k: bigint): T[];
function alVecDrop(v: any, k: any): any {
  if (_alVecMax(v) < 0) throw new TypeError("vec-drop: expected vector");
  return alVecSub(v, k, BigInt(v.length));
}
function alVecTail(v: Readonly<Float64Array>): Float64Array;
function alVecTail(v: Readonly<Float32Array>): Float32Array;
function alVecTail(v: Readonly<Int32Array>): Int32Array;
function alVecTail(v: Readonly<Uint8Array>): Uint8Array;
function alVecTail<T>(v: readonly T[]): T[];
function alVecTail(v: any): any {
  if (_alVecMax(v) < 0) throw new TypeError("vec-tail: expected vector");
  return alVecSub(v, 1n, BigInt(v.length));
}
// Alien semantics helpers used below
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

/** Structured summary returned by main so both compiled modes and Lean 4 share a typed result. */
export interface LinearReport {
  readonly joinedLen: bigint;
  readonly tailLen: bigint;
  readonly leftLen: bigint;
  readonly rightLen: bigint;
  readonly midLen: bigint;
  readonly midHead: bigint;
  readonly rejoinLen: bigint;
  readonly shiftedTail: bigint;
  readonly doubleLen: bigint;
  readonly fbipTotal: bigint;
}

/** Concatenates two length-indexed i64 vectors into one of exact static length (+ M N). */
/** @requires ((al_len(a) + al_len(b)) <= 33554432n) */
export function joinTracks(a: bigint[] /* len=M */, b: bigint[] /* len=N */): bigint[] /* len=(+ M N) */ {
  return alVecAppend(a, b);
}

/** Appends one sample to a length-N vector, producing exact static length (+ N 1). */
/** @requires (al_len(v) < 33554432n) */
export function pushSample(v: bigint[] /* len=N */, x: bigint): bigint[] /* len=(+ N 1) */ {
  return alVecPushI64(v, x);
}

/** Drops the leading element of a length-N vector, producing exact static length (- N 1). */
export function dropFirst(v: bigint[] /* len=N */): bigint[] /* len=(- N 1) */ {
  return alVecTail(v);
}

/** Extracts the left length-M prefix from a combined (+ M N) vector via vec-take. */
export function splitLeft(ab: bigint[] /* len=(+ M N) */, a: bigint[] /* len=M */, b: bigint[] /* len=N */): bigint[] /* len=M */ {
  return alVecTake(ab, al_len(a));
}

/** Extracts the right length-N suffix from a combined (+ M N) vector via vec-drop. */
export function splitRight(ab: bigint[] /* len=(+ M N) */, a: bigint[] /* len=M */, b: bigint[] /* len=N */): bigint[] /* len=N */ {
  return alVecDrop(ab, al_len(a));
}

/** Extracts an interior length-N window from a (+ M N 2) buffer via vec-sub. */
export function windowMid(v: bigint[] /* len=(+ M N 2) */, a: bigint[] /* len=M */, b: bigint[] /* len=N */): bigint[] /* len=N */ {
  return alVecSub(v, (al_len(a) + 1n), ((al_len(a) + al_len(b)) + 1n));
}

/** Splits a combined (+ M N) vector at (len a) and rejoins both halves, preserving (+ M N). */
/** @requires ((al_len(a) + al_len(b)) <= 33554432n) */
export function splitRejoin(ab: bigint[] /* len=(+ M N) */, a: bigint[] /* len=M */, b: bigint[] /* len=N */): bigint[] /* len=(+ M N) */ {
  return alVecAppend(alVecTake(ab, al_len(a)), alVecDrop(ab, al_len(a)));
}

/** Pushes one value and drops the head, statically returning to length N. */
/** @requires (al_len(v) < 33554432n) */
export function shiftWindow(v: bigint[] /* len=N */, x: bigint): bigint[] /* len=N */ {
  return alVecTail(alVecPushI64(v, x));
}

/** Verifies a 2*N length relationship anchored by parameter a of length N. */
/** @ensures (result === (2n * al_len(a))) */
export function doubleLenCheck(a: bigint[] /* len=N */, b: bigint[] /* len=(* 2 N) */): bigint {
  return al_len(b);
}

/** Sums positive elements in [i, i+rem) of a borrowed &i64-vec, proving non-negativity and termination. */
// local
/** @requires ((i >= 0n) &&   (rem >= 0n) &&   ((i + rem) <= al_len(v)) &&   ((i + rem) <= 33554432n) &&   (acc >= 0n)) @ensures (result >= 0n) */
function sumPosRange(v: readonly bigint[], i: bigint, rem: bigint, acc: bigint): bigint {
  // decreases: rem
  if ((rem <= 0n)) {
    return acc;
  } else if ((i < al_len(v))) {
    const x = al_vec_ref(v, i);
    if ((x > 0n)) {
      return sumPosRange(v, (i + 1n), (rem - 1n), (acc + x));
    } else {
      return sumPosRange(v, (i + 1n), (rem - 1n), acc);
    }
  } else {
    return acc;
  }
}

/** Reads both halves of a borrowed &i64-vec concurrently inside pure par-let without copying. */
export function parSumBorrowed(v: readonly bigint[]): bigint {
  const n = al_len(v);
  if ((n <= 33554432n)) {
    const mid = al_div(n, 2n);
    // par-let
    const lo = sumPosRange(v, 0n, mid, 0n);
    const hi = sumPosRange(v, mid, (n - mid), 0n);
    return (lo + hi);
  } else {
    return 0n;
  }
}

/** Borrows a unique !i64-vec concurrently in par-let, updates slot idx in place via FBIP, and re-sums in parallel. */
/** @unique v: !i64-vec @requires ((idx >= 0n) && (idx < al_len(v)) && (al_len(v) <= 33554432n)) */
export function parBorrowFbip(v: bigint[], idx: bigint, val: bigint): bigint {
  const n = al_len(v);
  const before = (() => {
    // par-let
    const s = sumPosRange(v, 0n, n, 0n);
    const cur = al_vec_ref(v, idx);
    return (s + cur);
  })();
  const v2: bigint[] = i64VecSet(v, idx, val); // !unique
  const after = parSumBorrowed(v2);
  return (before + after);
}

/** Runs the linear-length vector algebra and zero-copy par-let borrow + FBIP reuse showcase. */
export function main(): LinearReport {
  const a = i64VecSet(new Array(al_idx(2n)).fill(10n), 1n, 20n);
  const b = i64VecSet(i64VecSet(new Array(al_idx(3n)).fill(30n), 1n, 40n), 2n, 50n);
  const ab = joinTracks(a, b);
  const abP = pushSample(ab, 60n);
  const tailV = dropFirst(abP);
  const leftV = splitLeft(ab, a, b);
  const rightV = splitRight(ab, a, b);
  const padded = pushSample(pushSample(ab, 70n), 80n);
  const midV = windowMid(padded, a, b);
  const rejoined = splitRejoin(ab, a, b);
  const shifted = shiftWindow(a, 99n);
  const dblN = doubleLenCheck(a, joinTracks(a, a));
  const u0: bigint[] = new Array(al_idx(6n)).fill(1n); // !unique
  const u1: bigint[] = i64VecSet(i64VecSet(i64VecSet(u0, 1n, 2n), 2n, 3n), 3n, 4n); // !unique
  const uniq: bigint[] = i64VecSet(i64VecSet(u1, 4n, 5n), 5n, 6n); // !unique
  const fbipTotal = parBorrowFbip(uniq, 2n, 13n);
  return makeLinearreport(
    al_len(ab),
    al_len(tailV),
    al_len(leftV),
    al_len(rightV),
    al_len(midV),
    ((al_len(midV) > 0n) ? al_vec_ref(midV, 0n) : 0n),
    al_len(rejoined),
    ((al_len(shifted) > 1n) ? al_vec_ref(shifted, 1n) : 0n),
    dblN,
    fbipTotal
  );
}

