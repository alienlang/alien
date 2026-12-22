// [Alien pure view (ts) | 5 fns, 0 structs | 1 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const al_str = (x: any): string => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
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

/** Sums elements in [i, n) of a borrowed &i64-vec without copying. */
// local
function sumRange(v: readonly bigint[], i: bigint, n: bigint, acc: bigint): bigint {
  if ((i >= n)) {
    return acc;
  } else {
    return sumRange(v, (i + 1n), n, (acc + al_vec_ref(v, i)));
  }
}

/** Pure helper summing a borrowed batch of expense amounts via pure par-let (scheduled across available cores when beneficial). */
export function parSumBatch(v: readonly bigint[]): bigint {
  const n = al_len(v);
  const mid = al_div(n, 2n);
  // par-let
  const lo = sumRange(v, 0n, mid, 0n);
  const hi = sumRange(v, mid, n, 0n);
  return (lo + hi);
}

/** Fills a uniquely owned !i64-vec in place (zero extra copies; each i64-vec-set returns the unique handle). */
/** @unique buf: !i64-vec, -> !i64-vec */
export function fillBuckets(buf: bigint[], i: bigint, n: bigint): bigint[] {
  if ((i >= n)) {
    return buf;
  } else {
    return fillBuckets(i64VecSet(buf, i, ((i + 1n) * 100n)), (i + 1n), n);
  }
}

/**
 * Builds two unique !i64-vec buffers in place, sums both concurrently with pure par-let,
 * then updates slot 0 of buffer a in place (FBIP) and re-sums with zero copies.
 */
export function analyzeParallel(): [bigint, bigint, bigint] {
  const a: bigint[] = fillBuckets(new Array(al_idx(4n)).fill(0n), 0n, 4n); // !unique
  const b: bigint[] = fillBuckets(new Array(al_idx(6n)).fill(0n), 0n, 6n); // !unique
  const totals = (() => {
    // par-let
    const ta = parSumBatch(a);
    const tb = parSumBatch(b);
    return [ta, tb];
  })();
  const a2: bigint[] = i64VecSet(a, 0n, 500n); // !unique
  const afterA = parSumBatch(a2);
  return [al_vec_ref(totals, 0n), al_vec_ref(totals, 1n), afterA];
}

/** Prints deterministic parallel totals and post-FBIP sum. */
/** @caps !io */
export function main(): bigint {
  const res = analyzeParallel();
  print(("Batch A=" + al_str(al_vec_ref(res, 0n)) + " Batch B=" + al_str(al_vec_ref(res, 1n)) + " After in-place update=" + al_str(al_vec_ref(res, 2n))));
  return 0n;
}

