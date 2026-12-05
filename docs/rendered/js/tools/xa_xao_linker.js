// [Alien pure view (js) | 748 fns, 0 structs | 200 effectful]
// effects: sys-exec=37, spawn=8, pmap=2
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s) => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x) => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_truthy = (x) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x) => (x ? true : null); // Alien predicates return true or null (nil)
const al_or = (a, b) => (al_truthy(a) ? a : b()); // Alien `or`: first non-nil operand
const al_eq = (a, b) => (a === b ? true : null); // eq: identity (numbers by value; returns true or null)
function al_equal(a, b) { // equal: structural; returns true or null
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
function al_len(v) { // len: strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
  return BigInt(typeof v === "string" ? al_bytes(v).length : (v instanceof Map ? v.size : v.length));
}
function al_sub(s, i, j) { // sub: byte-string slice. APPROXIMATE: a cut inside a multi-byte character decodes to U+FFFD (JS strings cannot hold raw bytes)
  if (typeof s !== "string") return s.slice(al_idx(i), al_idx(j));
  return new TextDecoder().decode(al_bytes(s).slice(al_idx(i), al_idx(j)));
}
function al_map_get_or(m, k, d) { // preserves nil values when key is present
  if (!(m instanceof Map)) throw new TypeError("map-get-or: expected map");
  return m.has(k) ? m.get(k) : d;
}
function al_vec_get_or(v, i, d) { // negative i counts from the end; out of range returns default
  if (!Array.isArray(v)) throw new TypeError("vec-get-or: expected vec");
  const idx = al_idx(i);
  const k = idx < 0 ? v.length + idx : idx;
  return (k >= 0 && k < v.length) ? v[k] : d;
}
function al_list_head_or(xs, d) { // head of list or default
  if (xs === null || xs === undefined) return d;
  if (!Array.isArray(xs)) throw new TypeError("list-head-or: expected list");
  return xs.length === 0 ? d : xs[0];
}
function al_div(a, b) { // integers (BigInt): floored division (rounds toward -infinity); f64: true division; mixing is an error
  if (typeof a === "bigint" && typeof b === "bigint") {
    if (b === 0n) throw new Error("division by zero");
    const q = a / b; return (a % b !== 0n && (a < 0n) !== (b < 0n)) ? q - 1n : q;
  }
  if (typeof a === "number" && typeof b === "number") return a / b;
  throw new TypeError("Cannot mix integer and float operands");
}
function al_mod(a, b) { // integer floored modulo: result has the sign of b
  if (typeof a !== "bigint" || typeof b !== "bigint") throw new TypeError("mod expects integer operands");
  if (b === 0n) throw new Error("division by zero");
  const m = a % b;
  return (m !== 0n && (m < 0n) !== (b < 0n)) ? m + b : m;
}
const al_wrap = (x) => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/** @typedef {readonly string[]} XalStrList */

/** @typedef {readonly bigint[]} XalIntList */

/** @typedef {readonly (readonly unknown[])[]} XalVecList */

/** @typedef {ReadonlyMap<string, bigint>} XalIntMap */

/** @typedef {ReadonlyMap<string, boolean>} XalStrSet */

/** @typedef {ReadonlyMap<string, readonly unknown[]>} XalVecMap */

/** @typedef {ReadonlyMap<bigint, bigint>} XalIdxIntMap */

/** @typedef {ReadonlyMap<bigint, boolean>} XalIdxSet */

/** @typedef {ReadonlyMap<bigint, string>} XalIdxStrMap */

/** @typedef {ReadonlyMap<bigint, readonly unknown[]>} XalIdxVecMap */

/** @typedef {ReadonlyMap<string, boolean>} XalUniqStrSet */

/** @typedef {ReadonlyMap<string, bigint>} XalUniqIntMap */

/** @typedef {ReadonlyMap<string, readonly unknown[]>} XalUniqVecMap */

/** @typedef {ReadonlyMap<string, unknown>} XalUniqAnyMap */

/** @typedef {ReadonlyMap<string, [bigint, bigint]>} XalOwnerMaskMap */

/** @typedef {ReadonlyMap<string, [bigint, bigint]>} XalUniqOwnerMaskMap */

/** @typedef {[string, string]} XalStrPair */

/** @typedef {[string, bigint]} XalStrIntPair */

/** @typedef {[bigint, string]} XalIntStrPair */

/** @typedef {[bigint, bigint]} XalIntPair */

/** @typedef {[bigint, readonly unknown[]]} XalIdxObjPair */

/** @typedef {[string, unknown]} XalStrAnyPair */

/** @typedef {readonly (readonly string[])[]} XalStrV256 */

/** Return the smaller of two fixnum integers. */
/** @param {bigint} a @param {bigint} b @returns {bigint} */
function xalMin2(a, b) {
  if ((a < b)) {
    return a;
  } else {
    return b;
  }
}

/** Return the larger of two fixnum integers. */
/** @param {bigint} a @param {bigint} b @returns {bigint} */
function xalMax2(a, b) {
  if ((a > b)) {
    return a;
  } else {
    return b;
  }
}

/** Tail-recursive accumulator helper counting elements in a list. */
/** @template A @param {readonly A[]} xs @param {bigint} acc @returns {bigint} */
function xalListLenAcc(xs, acc) {
  if ((xs === null)) {
    return acc;
  } else {
    return xalListLenAcc(tail(xs), al_wrap((acc + 1n)));
  }
}

/** Compute list length in O(1) stack space. */
/** @template A @param {readonly A[]} xs @returns {bigint} */
function xalListLen(xs) {
  return xalListLenAcc(xs, 0n);
}

/** Reverse-append a list onto an accumulator in O(n) tail-recursive steps. */
/** @template A @param {readonly A[]} xs @param {readonly A[]} acc @returns {readonly A[]} */
function xalRevAppend(xs, acc) {
  if ((xs === null)) {
    return acc;
  } else {
    return xalRevAppend(tail(xs), cons(head(xs), acc));
  }
}

/** Compute the byte padding needed to round offset n up to a multiple of align. */
/** @param {bigint} n @param {bigint} align @returns {bigint} */
function xalAlignPad(n, align) {
  const rem = al_mod(n, align);
  if ((rem === 0n)) {
    return 0n;
  } else {
    return al_wrap((align - rem));
  }
}

/** Round a byte offset or size up to the next 4 KiB ELF page boundary. */
/** @param {bigint} n @returns {bigint} */
function xalPageAlign4096(n) {
  return (al_wrap((n + 4095n)) & -4096n);
}

/** Slice bytes [p0, p1) from a binary string, returning empty string when p0 >= p1. */
/** @param {string} s @param {bigint} p0 @param {bigint} p1 @returns {string} */
function xalSliceOpt(s, p0, p1) {
  if ((p0 >= p1)) {
    return "";
  } else {
    return al_sub(s, p0, p1);
  }
}

/** Repeat a byte chunk cnt times via exponentiation-by-squaring for fast padding generation. */
/** @param {string} chunk @param {bigint} cnt @param {XalStrList} acc @returns {string} */
function xalRepeatChunk(chunk, cnt, acc) {
  if ((cnt <= 0n)) {
    return bytesConcat(acc);
  } else {
    const nacc = (((cnt & 1n) === 1n) ? cons(chunk, acc) : acc);
    const nh = (cnt >> 1n);
    if ((nh <= 0n)) {
      return bytesConcat(nacc);
    } else {
      return xalRepeatChunk((chunk + chunk), nh, nacc);
    }
  }
}

/** Allocate a zero-filled binary string of n bytes using 8-byte word chunks plus tail bytes. */
/** @param {bigint} n @returns {string} */
function xalZeros(n) {
  if ((n <= 0n)) {
    return "";
  } else {
    const q = (n >> 3n);
    const r = (n & 7n);
    const qstr = ((q > 0n) ? xalRepeatChunk(bytesU64(0n), q, null) : "");
    const rstr = ((r > 0n) ? xalRepeatChunk(bytesByte(0n), r, null) : "");
    if ((q === 0n)) {
      return rstr;
    } else if ((r === 0n)) {
      return qstr;
    } else {
      return (qstr + rstr);
    }
  }
}

/** Generate n bytes of x86-64 single-byte NOP (0x90) instructions for .text alignment padding. */
/** @param {bigint} n @returns {string} */
function xalNops(n) {
  if ((n <= 0n)) {
    return "";
  } else {
    return xalRepeatChunk(bytesByte(144n), n, null);
  }
}

/** Generate n bytes of 4-byte AArch64 NOP (0xD503201F) instructions for .text alignment padding. */
/** @param {bigint} n @returns {string} */
function xalA64Nops(n) {
  if ((n <= 0n)) {
    return "";
  } else if ((!((n & 3n) === 0n))) {
    throw new Error("AArch64 NOP padding must be a multiple of 4");
  } else {
    return xalRepeatChunk(bytesU32(3573751839n), (n >> 2n), null);
  }
}

/** Tail-recursively convert a list of byte values into a binary string. */
/** @param {XalIntList} bs @param {XalStrList} acc @returns {string} */
function xalBytesOfLoop(bs, acc) {
  if ((bs === null)) {
    return bytesConcat(reverse(acc));
  } else {
    return xalBytesOfLoop(tail(bs), cons(bytesByte(head(bs)), acc));
  }
}

/** Pack a list of unsigned byte integers into a binary string. */
/** @param {XalIntList} bs @returns {string} */
function xalBytesOf(bs) {
  return xalBytesOfLoop(bs, null);
}

/** Sign-extend a 32-bit unsigned integer into a signed fixnum. */
/** @param {bigint} u @returns {bigint} */
function xalU32ToI32(u) {
  if ((u >= 2147483648n)) {
    return al_wrap((u - 4294967296n));
  } else {
    return u;
  }
}

/** Bounds-check a binary slice [pos, pos+rlen) against buffer length and the 256 MiB section cap. */
/** @param {string} buf @param {bigint} pos @param {bigint} rlen @param {string} what */
function xalCheckRange(buf, pos, rlen, what) {
  const n = al_len(buf);
  if (((pos < 0n) || (pos > n) || (rlen < 0n) || (rlen > 268435456n) || (rlen > al_wrap((n - pos))))) {
    throw new Error(("Truncated or malformed binary " + what));
  } else {
    return null;
  }
}

/** Validate that a decoded XAO7 section length is non-negative and within the 256 MiB cap. */
/** @param {bigint} v @param {string} what @returns {bigint} */
function xalCheckSecLen(v, what) {
  if (((v < 0n) || (v > 268435456n))) {
    throw new Error(("Invalid or oversized section length: " + what));
  } else {
    return v;
  }
}

/** Bounds-check and read a little-endian u32 from a binary buffer at pos. */
/** @param {string} buf @param {bigint} pos @returns {bigint} */
function xalReadU32At(buf, pos) {
  xalCheckRange(buf, pos, 4n, "u32");
  return bytesU32At(buf, pos);
}

/** Bounds-check and read a little-endian u64 from a binary buffer at pos (returns BigInt for values >= 2^60). */
/** @param {string} buf @param {bigint} pos */
function xalReadU64At(buf, pos) {
  xalCheckRange(buf, pos, 8n, "u64");
  return bytesU64At(buf, pos);
}

/** Bounds-check and extract a binary slice of length rlen starting at pos. */
/** @param {string} buf @param {bigint} pos @param {bigint} rlen @param {string} what @returns {string} */
function xalReadSliceAt(buf, pos, rlen, what) {
  xalCheckRange(buf, pos, rlen, what);
  return xalSliceOpt(buf, pos, al_wrap((pos + rlen)));
}

/** Decode a length-prefixed string and its next offset, checking both fields against one buffer length. */
// local
/** @param {string} buf @param {bigint} pos */
function xalReadStrAt(buf, pos) {
  const n = al_len(buf);
  if (((pos < 0n) || (pos > al_wrap((n - 4n))))) {
    throw new Error("Truncated or malformed binary u32");
  } else {
    const slen = bytesU32At(buf, pos);
    const s0 = al_wrap((pos + 4n));
    if (((slen > 268435456n) || (slen > al_wrap((n - s0))))) {
      throw new Error("Truncated or malformed binary string");
    } else {
      const s1 = al_wrap((s0 + slen));
      return [((slen === 0n) ? "" : al_sub(buf, s0, s1)), s1];
    }
  }
}

/**
 * 2-level 256-way vector (O(1) lookup, <= 2KB stack for any size!)
 * Split up to remaining elements off the front of a list for 256-way vector chunking.
 */
/** @template A @param {readonly A[]} xs @param {bigint} remaining @param {readonly A[]} acc */
function xalSplitPrefix(xs, remaining, acc) {
  if (((xs === null) || (remaining <= 0n))) {
    return [reverse(acc), xs];
  } else {
    return xalSplitPrefix(tail(xs), al_wrap((remaining - 1n)), cons(head(xs), acc));
  }
}

/** Partition a flat list into 256-element vector blocks to build a bounded-stack 2-level vector. */
/** @template A @param {readonly A[]} xs @param {readonly (readonly A[])[]} acc @returns {readonly (readonly A[])[]} */
function xalV256Chunks(xs, acc) {
  if ((xs === null)) {
    return vec(...reverse(acc));
  } else {
    const [blk, rem] = xalSplitPrefix(xs, 256n, null);
    return xalV256Chunks(rem, cons(vec(...blk), acc));
  }
}

/** Convert a list into a 2-level 256-way vector for O(1) indexed relocation lookup. */
/** @template A @param {readonly A[]} xs @returns {readonly (readonly A[])[]} */
function xalListToV256(xs) {
  if ((xs === null)) {
    return [];
  } else {
    return xalV256Chunks(xs, null);
  }
}

/** Bounds-checked O(1) lookup into a 2-level 256-way vector by flat index. */
/** @template A @param {readonly (readonly A[])[]} v @param {bigint} idx @returns {A} */
function xalV256Ref(v, idx) {
  const hi = (idx >> 8n);
  const lo = (idx & 255n);
  if (((idx < 0n) || (hi >= al_len(v)))) {
    throw new Error("Relocation symbol index out of bounds");
  } else {
    const blk = al_at(v, hi);
    if ((lo >= al_len(blk))) {
      throw new Error("Relocation symbol index out of bounds");
    } else {
      return al_at(blk, lo);
    }
  }
}

/**
 * String comparison & 100% tail-recursive natural bottom-up merge sort
 * Compare bytes from the first nonmatching word or the remaining short suffix.
 */
/** @param {string} a @param {string} b @param {bigint} i @param {bigint} lim @returns {bigint} */
function xalStrCmpByteLoop(a, b, i, lim) {
  if ((i >= lim)) {
    return 0n;
  } else {
    const ca = al_at(a, i);
    const cb = al_at(b, i);
    if ((ca === cb)) {
      return xalStrCmpByteLoop(a, b, al_wrap((i + 1n)), lim);
    } else if ((ca < cb)) {
      return -1n;
    } else {
      return 1n;
    }
  }
}

/** Skip equal four-byte chunks of shared prefixes without changing byte order on a mismatch. */
/** @param {string} a @param {string} b @param {bigint} i @param {bigint} lim @returns {bigint} */
function xalStrCmpLoop(a, b, i, lim) {
  if (((al_wrap((i + 4n)) <= lim) && (bytesU32At(a, i) === bytesU32At(b, i)))) {
    return xalStrCmpLoop(a, b, al_wrap((i + 4n)), lim);
  } else {
    return xalStrCmpByteLoop(a, b, i, lim);
  }
}

/** Return true if string a is lexicographically less than string b. */
/** @param {string} a @param {string} b @returns {boolean} */
function xalStrLt(a, b) {
  const la = al_len(a);
  const lb = al_len(b);
  const lim = ((la < lb) ? la : lb);
  const c = xalStrCmpLoop(a, b, 0n, lim);
  if ((c === 0n)) {
    return al_bool((la < lb));
  } else {
    return al_bool((c < 0n));
  }
}

/** Merge two sorted lists of (string . value) pairs in ascending car order. */
/** @template V @param {readonly [string, V][]} a @param {readonly [string, V][]} b @param {readonly [string, V][]} acc @returns {readonly [string, V][]} */
function xalMergeStrCar(a, b, acc) {
  if ((a === null)) {
    return xalRevAppend(acc, b);
  } else if ((b === null)) {
    return xalRevAppend(acc, a);
  } else if (al_truthy(xalStrLt(caar(b), caar(a)))) {
    return xalMergeStrCar(a, tail(b), cons(head(b), acc));
  } else {
    return xalMergeStrCar(tail(a), b, cons(head(a), acc));
  }
}

/** Pairwise-merge adjacent sorted runs of (string . value) pairs. */
/** @template V @param {readonly (readonly [string, V][])[]} runs @param {readonly (readonly [string, V][])[]} acc @returns {readonly (readonly [string, V][])[]} */
function xalMergeStrPass(runs, acc) {
  if ((runs === null)) {
    return reverse(acc);
  } else if ((tail(runs) === null)) {
    return reverse(cons(head(runs), acc));
  } else {
    return xalMergeStrPass(tail(tail(runs)), cons(xalMergeStrCar(head(runs), head(tail(runs)), null), acc));
  }
}

/** Extract ascending natural runs from a list of (string . value) pairs for bottom-up merge sort. */
/** @template V @param {readonly [string, V][]} xs @param {readonly [string, V][]} curRev @param {readonly (readonly [string, V][])[]} runs @returns {readonly (readonly [string, V][])[]} */
function xalRunsStrCar(xs, curRev, runs) {
  if ((xs === null)) {
    return reverse(((curRev === null) ? runs : cons(reverse(curRev), runs)));
  } else {
    const x = head(xs);
    if (((curRev === null) || (!(al_truthy(xalStrLt(head(x), caar(curRev))))))) {
      return xalRunsStrCar(tail(xs), cons(x, curRev), runs);
    } else {
      return xalRunsStrCar(tail(xs), [x], cons(reverse(curRev), runs));
    }
  }
}

/** Repeatedly merge sorted (string . value) runs until a single sorted list remains. */
/** @template V @param {readonly (readonly [string, V][])[]} runs @returns {readonly [string, V][]} */
function xalMsortStrRuns(runs) {
  if ((runs === null)) {
    return null;
  } else if ((tail(runs) === null)) {
    return head(runs);
  } else {
    return xalMsortStrRuns(xalMergeStrPass(runs, null));
  }
}

/** Tail-recursively sort an association list by ascending string key for deterministic output. */
/** @template V @param {readonly [string, V][]} xs @returns {readonly [string, V][]} */
function xalSortByCarStr(xs) {
  if (((xs === null) || (tail(xs) === null))) {
    return xs;
  } else {
    return xalMsortStrRuns(xalRunsStrCar(xs, null, null));
  }
}

/** Merge two sorted lists of strings in ascending lexicographical order. */
/** @param {XalStrList} a @param {XalStrList} b @param {XalStrList} acc @returns {XalStrList} */
function xalMergeStrList(a, b, acc) {
  if ((a === null)) {
    return xalRevAppend(acc, b);
  } else if ((b === null)) {
    return xalRevAppend(acc, a);
  } else if (al_truthy(xalStrLt(head(b), head(a)))) {
    return xalMergeStrList(a, tail(b), cons(head(b), acc));
  } else {
    return xalMergeStrList(tail(a), b, cons(head(a), acc));
  }
}

/** Pairwise-merge adjacent sorted runs of strings. */
/** @param {readonly XalStrList[]} runs @param {readonly XalStrList[]} acc @returns {readonly XalStrList[]} */
function xalMergeStrListPass(runs, acc) {
  if ((runs === null)) {
    return reverse(acc);
  } else if ((tail(runs) === null)) {
    return reverse(cons(head(runs), acc));
  } else {
    return xalMergeStrListPass(tail(tail(runs)), cons(xalMergeStrList(head(runs), head(tail(runs)), null), acc));
  }
}

/** Extract ascending natural runs from a string list for bottom-up merge sort. */
/** @param {XalStrList} xs @param {XalStrList} curRev @param {readonly XalStrList[]} runs @returns {readonly XalStrList[]} */
function xalRunsStrList(xs, curRev, runs) {
  if ((xs === null)) {
    return reverse(((curRev === null) ? runs : cons(reverse(curRev), runs)));
  } else {
    const x = head(xs);
    if (((curRev === null) || (!(al_truthy(xalStrLt(x, head(curRev))))))) {
      return xalRunsStrList(tail(xs), cons(x, curRev), runs);
    } else {
      return xalRunsStrList(tail(xs), [x], cons(reverse(curRev), runs));
    }
  }
}

/** Repeatedly merge sorted string runs until one sorted list remains. */
/** @param {readonly XalStrList[]} runs @returns {XalStrList} */
function xalMsortStrListRuns(runs) {
  if ((runs === null)) {
    return null;
  } else if ((tail(runs) === null)) {
    return head(runs);
  } else {
    return xalMsortStrListRuns(xalMergeStrListPass(runs, null));
  }
}

/** Tail-recursively sort a list of strings lexicographically for canonical cache/table hashing. */
/** @param {XalStrList} xs @returns {XalStrList} */
function xalSortStrList(xs) {
  if (((xs === null) || (tail(xs) === null))) {
    return xs;
  } else {
    return xalMsortStrListRuns(xalRunsStrList(xs, null, null));
  }
}

/** Merge two sorted lists of (fixnum . value) pairs in ascending car order. */
/** @template V @param {readonly [bigint, V][]} a @param {readonly [bigint, V][]} b @param {readonly [bigint, V][]} acc @returns {readonly [bigint, V][]} */
function xalMergeFxCar(a, b, acc) {
  if ((a === null)) {
    return xalRevAppend(acc, b);
  } else if ((b === null)) {
    return xalRevAppend(acc, a);
  } else if ((caar(b) < caar(a))) {
    return xalMergeFxCar(a, tail(b), cons(head(b), acc));
  } else {
    return xalMergeFxCar(tail(a), b, cons(head(a), acc));
  }
}

/** Pairwise-merge adjacent sorted runs of (fixnum . value) pairs. */
/** @template V @param {readonly (readonly [bigint, V][])[]} runs @param {readonly (readonly [bigint, V][])[]} acc @returns {readonly (readonly [bigint, V][])[]} */
function xalMergeFxPass(runs, acc) {
  if ((runs === null)) {
    return reverse(acc);
  } else if ((tail(runs) === null)) {
    return reverse(cons(head(runs), acc));
  } else {
    return xalMergeFxPass(tail(tail(runs)), cons(xalMergeFxCar(head(runs), head(tail(runs)), null), acc));
  }
}

/** Extract ascending natural runs from a list of (fixnum . value) pairs. */
/** @template V @param {readonly [bigint, V][]} xs @param {readonly [bigint, V][]} curRev @param {readonly (readonly [bigint, V][])[]} runs @returns {readonly (readonly [bigint, V][])[]} */
function xalRunsFxCar(xs, curRev, runs) {
  if ((xs === null)) {
    return reverse(((curRev === null) ? runs : cons(reverse(curRev), runs)));
  } else {
    const x = head(xs);
    if (((curRev === null) || (head(x) >= caar(curRev)))) {
      return xalRunsFxCar(tail(xs), cons(x, curRev), runs);
    } else {
      return xalRunsFxCar(tail(xs), [x], cons(reverse(curRev), runs));
    }
  }
}

/** Repeatedly merge sorted (fixnum . value) runs until one sorted list remains. */
/** @template V @param {readonly (readonly [bigint, V][])[]} runs @returns {readonly [bigint, V][]} */
function xalMsortFxRuns(runs) {
  if ((runs === null)) {
    return null;
  } else if ((tail(runs) === null)) {
    return head(runs);
  } else {
    return xalMsortFxRuns(xalMergeFxPass(runs, null));
  }
}

/** Sort relocation or offset pairs in ascending fixnum order for single-pass binary patching. */
/** @template V @param {readonly [bigint, V][]} xs @returns {readonly [bigint, V][]} */
function xalSortByCarFx(xs) {
  if (((xs === null) || (tail(xs) === null))) {
    return xs;
  } else {
    return xalMsortFxRuns(xalRunsFxCar(xs, null, null));
  }
}

/**
 * Sort job vectors descending by slot `slot` (for LPT scheduling)
 * Merge two descending-sorted lists of vectors keyed by fixnum element at slot.
 */
/** @param {XalVecList} a @param {XalVecList} b @param {bigint} slot @param {XalVecList} acc @returns {XalVecList} */
function xalMergeVdesc(a, b, slot, acc) {
  if ((a === null)) {
    return xalRevAppend(acc, b);
  } else if ((b === null)) {
    return xalRevAppend(acc, a);
  } else if ((al_at(head(b), slot) > al_at(head(a), slot))) {
    return xalMergeVdesc(a, tail(b), slot, cons(head(b), acc));
  } else {
    return xalMergeVdesc(tail(a), b, slot, cons(head(a), acc));
  }
}

/** Pairwise-merge adjacent descending-sorted vector runs by slot. */
/** @param {readonly XalVecList[]} runs @param {bigint} slot @param {readonly XalVecList[]} acc @returns {readonly XalVecList[]} */
function xalMergeVdescPass(runs, slot, acc) {
  if ((runs === null)) {
    return reverse(acc);
  } else if ((tail(runs) === null)) {
    return reverse(cons(head(runs), acc));
  } else {
    return xalMergeVdescPass(tail(tail(runs)), slot, cons(xalMergeVdesc(head(runs), head(tail(runs)), slot, null), acc));
  }
}

/** Extract descending natural runs of job vectors by slot for Longest-Processing-Time scheduling. */
/** @param {XalVecList} xs @param {bigint} slot @param {XalVecList} curRev @param {readonly XalVecList[]} runs @returns {readonly XalVecList[]} */
function xalRunsVdesc(xs, slot, curRev, runs) {
  if ((xs === null)) {
    return reverse(((curRev === null) ? runs : cons(reverse(curRev), runs)));
  } else {
    const x = head(xs);
    if (((curRev === null) || (al_at(x, slot) <= al_at(head(curRev), slot)))) {
      return xalRunsVdesc(tail(xs), slot, cons(x, curRev), runs);
    } else {
      return xalRunsVdesc(tail(xs), slot, [x], cons(reverse(curRev), runs));
    }
  }
}

/** Repeatedly merge descending vector runs until a single sorted list remains. */
/** @param {readonly XalVecList[]} runs @param {bigint} slot @returns {XalVecList} */
function xalMsortVdescRuns(runs, slot) {
  if ((runs === null)) {
    return null;
  } else if ((tail(runs) === null)) {
    return head(runs);
  } else {
    return xalMsortVdescRuns(xalMergeVdescPass(runs, slot, null), slot);
  }
}

/** Sort parallel compile job vectors descending by estimated cost (size) for LPT load balancing. */
/** @param {XalVecList} xs @param {bigint} slot @returns {XalVecList} */
function xalSortVdesc(xs, slot) {
  if (((xs === null) || (tail(xs) === null))) {
    return xs;
  } else {
    return xalMsortVdescRuns(xalRunsVdesc(xs, slot, null, null), slot);
  }
}

/**
 * Path Helpers
 * Scan backward from index i to find the last occurrence of byte b, or -1 if absent.
 */
/** @param {string} s @param {bigint} b @param {bigint} i @returns {bigint} */
function xalRfindByte(s, b, i) {
  if ((i < 0n)) {
    return -1n;
  } else if ((al_at(s, i) === b)) {
    return i;
  } else {
    return xalRfindByte(s, b, al_wrap((i - 1n)));
  }
}

/** Return the parent directory portion of a POSIX path. */
/** @param {string} p @returns {string} */
function xalPathDirname(p) {
  const n = al_len(p);
  const idx = xalRfindByte(p, 47n, al_wrap((n - 1n)));
  if ((idx < 0n)) {
    return ".";
  } else if ((idx === 0n)) {
    return "/";
  } else {
    return al_sub(p, 0n, idx);
  }
}

/** Return the final filename component of a POSIX path. */
/** @param {string} p @returns {string} */
function xalPathBasename(p) {
  const n = al_len(p);
  const idx = xalRfindByte(p, 47n, al_wrap((n - 1n)));
  if ((idx < 0n)) {
    return p;
  } else {
    return al_sub(p, al_wrap((idx + 1n)), n);
  }
}

/** Join two path components with a single slash, omitting empty or '.' prefixes. */
/** @param {string} a @param {string} b @returns {string} */
function xalPathJoin(a, b) {
  const la = al_len(a);
  if (((la === 0n) || al_equal(a, "."))) {
    return b;
  } else if ((al_at(a, al_wrap((la - 1n))) === 47n)) {
    return (a + b);
  } else {
    return (a + "/" + b);
  }
}

/** Strip the trailing '.ext' suffix from a filename when a dot appears after index 0. */
/** @param {string} name @returns {string} */
function xalStripExt(name) {
  const n = al_len(name);
  const idx = xalRfindByte(name, 46n, al_wrap((n - 1n)));
  if ((idx > 0n)) {
    return al_sub(name, 0n, idx);
  } else {
    return name;
  }
}

/** Check whether a byte is safe for sanitized cache filenames (alphanumeric, '_', '-', '.'). */
/** @param {bigint} c @returns {boolean} */
function xalIsStemOk(c) {
  return (
    (al_bool((c >= 48n)) && al_bool((c <= 57n))) ||
    (
      (al_bool((c >= 65n)) && al_bool((c <= 90n))) ||
      (
        (al_bool((c >= 97n)) && al_bool((c <= 122n))) ||
        (al_bool((c === 95n)) || (al_bool((c === 45n)) || al_bool((c === 46n))))
      )
    )
  );
}

/** Collapse runs of unsafe path characters into single underscores to form a safe cache stem. */
/** @param {string} s @param {bigint} i @param {bigint} n @param {boolean} inBad @param {XalStrList} acc @returns {string} */
function xalSafeStemLoop(s, i, n, inBad, acc) {
  if ((i >= n)) {
    return bytesConcat(reverse(acc));
  } else {
    const c = al_at(s, i);
    if (al_truthy(xalIsStemOk(c))) {
      return xalSafeStemLoop(s, al_wrap((i + 1n)), n, null, cons(bytesByte(c), acc));
    } else if (al_truthy(inBad)) {
      return xalSafeStemLoop(s, al_wrap((i + 1n)), n, true, acc);
    } else {
      return xalSafeStemLoop(s, al_wrap((i + 1n)), n, true, cons("_", acc));
    }
  }
}

/** Sanitize a source filename stem for cache artifact naming, using fallback if empty. */
/** @param {string} raw @param {string} fallback @returns {string} */
function xalSafeStem(raw, fallback) {
  const res = xalSafeStemLoop(raw, 0n, al_len(raw), null, null);
  if ((al_len(res) === 0n)) {
    return fallback;
  } else {
    return res;
  }
}

/** Create each missing directory prefix along dir using sys-mkdir. */
/** @param {string} dir @param {bigint} pos @param {bigint} n @caps !fs-rw @returns {boolean} */
function xalMkdirPLoop(dir, pos, n) {
  if ((pos >= n)) {
    return sysMkdir(dir);
  } else {
    const sl = stringFind(dir, "/", pos);
    if ((sl < 0n)) {
      return sysMkdir(dir);
    } else {
      if ((sl > 0n)) {
        sysMkdir(al_sub(dir, 0n, sl));
      }
      return xalMkdirPLoop(dir, al_wrap((sl + 1n)), n);
    }
  }
}

/** Ensure a directory and all its parents exist on disk. */
/** @param {string} dir @caps !fs @returns {boolean} */
function xalMkdirP(dir) {
  if ((al_equal(dir, "") || al_equal(dir, ".") || al_equal(dir, "/"))) {
    return true;
  } else {
    const st = sysStat(dir);
    if ((al_truthy(st) && al_truthy(nth(3n, st)))) {
      return true;
    } else {
      return xalMkdirPLoop(dir, 1n, al_len(dir));
    }
  }
}

/** Write bytes to a timestamped temp file beside path and atomically rename into place. */
/** @param {string} data @param {string} path @param {bigint} mode @param {string} tag @param {string} ts @caps (!io !fs) @returns {boolean} */
function xalAtomicWriteTs(data, path, mode, tag, ts) {
  const dir = xalPathDirname(path);
  const base = xalPathBasename(path);
  const tmp = xalPathJoin(dir, (".tmp_" + tag + "_" + ts + "_" + base));
  xalMkdirP(dir);
  bytesWriteFile(data, tmp, mode);
  if (al_truthy(sysRename(tmp, path))) {
    return true;
  } else {
    sysUnlink(tmp);
    return null;
  }
}

/** Atomically write a file using the current nanosecond clock to disambiguate temp names. */
/** @param {string} data @param {string} path @param {bigint} mode @param {string} tag @caps (!io !fs) @returns {boolean} */
function xalAtomicWrite(data, path, mode, tag) {
  return xalAtomicWriteTs(data, path, mode, tag, al_str(sysTimeNs()));
}

/** Construct the domain-separated HMAC-SHA256 input binding an artifact's basename and exact bytes. */
/** @param {string} path @param {string} data @returns {string} */
function xalMacMsg(path, data) {
  const base = xalPathBasename(path);
  return bytesConcat(["alien-xao-cache-v1\n", al_str(al_len(base)), ":", base, "\n", data]);
}

/** Derive the sidecar HMAC-SHA256 tag path ('<path>.mac') for a cached artifact. */
/** @param {string} path @returns {string} */
function xalMacPath(path) {
  return (path + ".mac");
}

/**
 * sys-lstat under xa-try: the stat record, nil when the path is missing, or 'err when the probe itself traps
 * (EACCES, ENOTDIR, ELOOP, ENAMETOOLONG), so native path walkers fail closed instead of dying with a raw LispError.
 */
/** @param {string} p @caps (!fs-ro !try) */
function xalLstatOrErr(p) {
  const r = xaTry(
    (() => {
      return sysLstat(p);
    })
  );
  if (al_eq(al_at(r, 0n), sym("ok"))) {
    return al_at(r, 1n);
  } else {
    return sym("err");
  }
}

/** sys-stat under xa-try that reports an inaccessible path (EACCES, ENOTDIR, ELOOP) like a missing one (nil). */
/** @param {string} p @caps (!fs-ro !try) */
function xalStatQuiet(p) {
  const r = xaTry(
    (() => {
      return sysStat(p);
    })
  );
  if (al_eq(al_at(r, 0n), sym("ok"))) {
    return al_at(r, 1n);
  } else {
    return null;
  }
}

/** sys-lstat under xa-try that reports an inaccessible path like a missing one (nil). */
/** @param {string} p @caps (!fs-ro !try) */
function xalLstatQuiet(p) {
  const r = xalLstatOrErr(p);
  if (al_eq(r, sym("err"))) {
    return null;
  } else {
    return r;
  }
}

/** sys-readlink under xa-try, returning nil when the link cannot be read. */
/** @param {string} p @caps (!fs-ro !try) */
function xalReadlinkQuiet(p) {
  const r = xaTry(
    (() => {
      return sysReadlink(p);
    })
  );
  if (al_eq(al_at(r, 0n), sym("ok"))) {
    return al_at(r, 1n);
  } else {
    return null;
  }
}

/** Read a non-directory file under xa-try, returning nil if missing or unreadable. */
/** @param {string} path @caps (!fs-ro !try) */
function xalReadRegular(path) {
  const st = xalStatQuiet(path);
  if (((st === null) || al_truthy(nth(3n, st)))) {
    return null;
  } else {
    return xalReadInput(path);
  }
}

/** Returns the file bytes only if a valid tag for exactly these bytes exists; else nil. */
/** @param {string} key @param {string} path @caps (!fs-ro !try) */
function xalReadAuthentic(key, path) {
  const data = xalReadRegular(path);
  const mac = xalReadRegular(xalMacPath(path));
  if (((!(data === null)) &&
    (!(mac === null)) &&
    (al_len(mac) === 32n) &&
    al_equal(mac, hmacSha256(key, xalMacMsg(path, data))))) {
    return data;
  } else {
    return null;
  }
}

/** Verify an artifact's 32-byte HMAC-SHA256 sidecar without !try, returning its bytes or nil on mismatch. */
/** @param {string} key @param {string} path @caps !fs-ro */
function xalReadAuthenticNotry(key, path) {
  const data = xalReadInputNotry(path);
  const mac = xalReadInputNotry(xalMacPath(path));
  if (((!(data === null)) &&
    (!(mac === null)) &&
    (al_len(mac) === 32n) &&
    al_equal(mac, hmacSha256(key, xalMacMsg(path, data))))) {
    return data;
  } else {
    return null;
  }
}

/** Return true if a cached file exists and passes HMAC-SHA256 authentication under key. */
/** @param {string} key @param {string} path @caps (!fs-ro !try) @returns {boolean} */
function xalAuthenticP(key, path) {
  return al_bool((!(xalReadAuthentic(key, path) === null)));
}

/** Keep the authenticated object bytes for decoding after the entire plan has passed validation. */
/** @param {string} key @param {XalStrList} paths @param {XalStrList} acc @caps (!fs-ro !try) */
function xalReadPlanObjects(key, paths, acc) {
  if ((paths === null)) {
    return [reverse(acc), true];
  } else {
    const raw = xalReadAuthentic(key, head(paths));
    if ((raw === null)) {
      return [null, null];
    } else {
      return xalReadPlanObjects(key, tail(paths), cons(raw, acc));
    }
  }
}

/** Actor worker authenticating plan .xao2 object files in parallel until receiving nil shutdown (catching I/O traps cleanly). */
/** @caps (!fs-ro !actors !try) */
function xalPlanObjWorker(parent, key) {
  const cont = (() => {
    const __xar_msg = recv(); // recv-match
    if ((__xar_msg === null)) {
      return null;
    }
    const job = __xar_msg;
    const r = xaTry(
      (() => {
        return xalReadAuthenticNotry(key, tail(job));
      })
    );
    const raw = (al_eq(al_at(r, 0n), sym("ok")) ? al_at(r, 1n) : null);
    send(parent, [sym("ok"), self(), head(job), raw]);
    return true;
  })();
  if (al_truthy(cont)) {
    return xalPlanObjWorker(parent, key);
  } else {
    return null;
  }
}

/** Spawn n actor workers for parallel plan-object HMAC authentication. */
/** @caps (!fs-ro !actors !try) */
function xalSpawnPlanWorkers(parent, key, n, acc) {
  if ((n <= 0n)) {
    return acc;
  } else {
    return xalSpawnPlanWorkers(parent, key, al_wrap((n - 1n)), cons(spawn(xalPlanObjWorker, [parent, key]), acc));
  }
}

/** Coordinator loop feeding indexed plan object paths to workers and collecting authenticated byte buffers. */
/** @caps !actors */
function xalPlanPoolLoop(remJobs, pending, resMap) {
  if ((pending <= 0n)) {
    return resMap;
  } else {
    const msg = (() => {
      const __xar_msg = recv(); // recv-match
      if ((Array.isArray(__xar_msg) && __xar_msg.length === 4 && (__xar_msg[0] === sym("ok")) && true && true && true)) {
        const wpid = __xar_msg[1];
        const idx = __xar_msg[2];
        const raw = __xar_msg[3];
        return [wpid, idx, raw];
      }
      return null;
    })();
    const wpid = al_at(msg, 0n);
    const idx = al_at(msg, 1n);
    const raw = al_at(msg, 2n);
    const nmap = mapPut(resMap, idx, raw);
    if ((remJobs === null)) {
      send(wpid, null);
      return xalPlanPoolLoop(null, al_wrap((pending - 1n)), nmap);
    } else {
      send(wpid, head(remJobs));
      return xalPlanPoolLoop(tail(remJobs), pending, nmap);
    }
  }
}

/** Build indexed `(idx . path)` jobs for parallel plan-object authentication. */
function xalMkIdxPathJobs(paths, idx, acc) {
  if ((paths === null)) {
    return reverse(acc);
  } else {
    return xalMkIdxPathJobs(tail(paths), al_wrap((idx + 1n)), cons(cons(idx, head(paths)), acc));
  }
}

/** Reassemble indexed plan-object byte buffers in exact order, returning `(values nil nil)` if any failed auth. */
function xalCollectPlanRaws(resMap, i, n, acc) {
  if ((i >= n)) {
    return [reverse(acc), true];
  } else {
    const raw = resMap.get(i);
    if ((raw === null)) {
      return [null, null];
    } else {
      return xalCollectPlanRaws(resMap, al_wrap((i + 1n)), n, cons(raw, acc));
    }
  }
}

/** Authenticate every plan object. Only dispatch actors when count and byte volume justify copying results. */
// local
/** @param {string} key @param {XalStrList} paths @param {bigint} workers @param {boolean} parallelWork @caps (!fs-ro !actors !try) */
function xalReadPlanObjectsPar(key, paths, workers, parallelWork) {
  const n = xalListLen(paths);
  if (((!al_truthy(parallelWork)) || (workers <= 1n) || (n < 16n))) {
    return xalReadPlanObjects(key, paths, null);
  } else {
    const jobs = xalMkIdxPathJobs(paths, 0n, null);
    const nw = xalMin2(workers, n);
    const pids = xalSpawnPlanWorkers(self(), key, nw, null);
    const [rem, pend] = xalDispatchInit(pids, jobs, 0n);
    const resMap = xalPlanPoolLoop(rem, pend, new Map());
    return xalCollectPlanRaws(resMap, 0n, n, null);
  }
}

/** Atomically write a cached artifact and its mode-0600 HMAC-SHA256 sidecar tag. */
/** @param {string} key @param {string} data @param {string} path @param {bigint} mode @param {string} tag @param {string} ts @caps (!io !fs) @returns {boolean} */
function xalAtomicWriteAuthTs(key, data, path, mode, tag, ts) {
  if (al_truthy(xalAtomicWriteTs(data, path, mode, tag, ts))) {
    return xalAtomicWriteTs(hmacSha256(key, xalMacMsg(path, data)), xalMacPath(path), 384n, (tag + "m"), ts);
  } else {
    return null;
  }
}

/** Atomically write an authenticated cache artifact and sidecar tag using a fresh timestamp. */
/** @param {string} key @param {string} data @param {string} path @param {bigint} mode @param {string} tag @caps (!io !fs) @returns {boolean} */
function xalAtomicWriteAuth(key, data, path, mode, tag) {
  return xalAtomicWriteAuthTs(key, data, path, mode, tag, al_str(sysTimeNs()));
}

/** Return a POSIX shell snippet setting $me to effective UID via /proc/self/status with /usr/bin/id fallback. */
/** @returns {string} */
function xalShMeScript() {
  return "me=; if [ -r /proc/self/status ]; then while IFS= read -r _sl; do case $_sl in Uid:*) set -- $_sl; me=$3; break;; esac; done < /proc/self/status; fi; [ -n \"$me\" ] || me=$(/usr/bin/id -u); ";
}

/** Return the POSIX shell definitions of pgdecide() and pgsafe() (single source of truth audited by xat-pg-fixtures-script). */
/** @returns {string} */
function xalPgsafeDefsScript() {
  return ("pgdecide() { dg=$1; dgn=$2; dn=$3; dme=$4; dgr=$5; dpw=$6; gc() { case $1 in 0) return 0;; [1-9]*) case $1 in *[!0-9]*) return 1;; esac; [ ${#1} -le 10 ] && [ \"$1\" -le 4294967295 ];; *) return 1;; esac; }; gc \"$dg\" || return 1; [ -n \"$dgr\" ] && [ -n \"$dpw\" ] || return 1; nl=$(printf '\\n_'); nl=${nl%_}; cnt=0; own=0; bad=0; set -f; IFS=$nl; for l in $dgr; do case $l in ''|'#'*) continue;; esac; r=${l#*:}; r=${r#*:}; case $r in *:*) ;; *) continue;; esac; gv=${r%%:*}; gc \"$gv\" || { bad=1; continue; }; if [ \"$gv\" -eq \"$dg\" ]; then cnt=$((cnt+1)); [ \"${l%%:*}\" = \"$dgn\" ] || bad=1; mem=${r#*:}; case $mem in ''|\"$dn\") ;; *) bad=1;; esac; fi; done; for l in $dpw; do case $l in ''|'#'*) continue;; esac; r=${l#*:}; r=${r#*:}; case $r in *:*:*) ;; *) continue;; esac; pu=${r%%:*}; r=${r#*:}; gv=${r%%:*}; gc \"$gv\" || { bad=1; continue; }; if [ \"$gv\" -eq \"$dg\" ]; then if [ \"$pu\" = \"$dme\" ]; then own=1; else bad=1; fi; fi; done; unset IFS; set +f; [ \"$cnt\" -eq 1 ] && [ \"$own\" -eq 1 ] && [ \"$bad\" -eq 0 ]; }; " + "pgsafe() { g=$(/usr/bin/id -g) && gn=$(/usr/bin/id -gn) && n=$(/usr/bin/id -un) || return 1; [ -n \"$g\" ] && [ -n \"$gn\" ] && [ -n \"$n\" ] || return 1; [ \"$(/usr/bin/stat -c %g -- \"$1\")\" = \"$g\" ] || return 1; [ $((0$2 & 002)) -eq 0 ] || return 1; [ -x /usr/bin/getent ] && [ -r /etc/group ] && [ -r /etc/passwd ] || return 1; gg=$(/usr/bin/getent group) || return 1; pp=$(/usr/bin/getent passwd) || return 1; pgdecide \"$g\" \"$gn\" \"$n\" \"$me\" \"$gg\" \"$pp\" || return 1; eg=$(/usr/bin/cat /etc/group) || return 1; ep=$(/usr/bin/cat /etc/passwd) || return 1; pgdecide \"$g\" \"$gn\" \"$n\" \"$me\" \"$eg\" \"$ep\"; }; " + "");
}

/** Return the POSIX shell guard validating ancestor ownership and non-world/group-writable permissions (with UPG check) using one batched stat call. */
function xalCheckAncestorsScript() {
  return (xalPgsafeDefsScript() + "set --; parent=$directory; while :; do " + "if [ -e \"$parent\" ]; then set -- \"$@\" \"$parent\"; fi; " + "[ \"$parent\" != / ] || break; parent=${parent%/*}; parent=${parent:-/}; done; " + "if [ $# -gt 0 ]; then _st=$(/usr/bin/stat -c '%u %a' -- \"$@\"); _nl=$(printf '\\n_'); _nl=${_nl%_}; " + "for _p do _ln=${_st%%\"$_nl\"*}; _st=${_st#*\"$_nl\"}; owner=${_ln%% *}; mode=${_ln#* }; " + "[ \"$owner\" = \"$me\" ] || [ \"$owner\" = 0 ]; " + "[ $((0$mode & 022)) -eq 0 ] || [ $((0$mode & 01000)) -ne 0 ] || pgsafe \"$_p\" \"$mode\"; done; fi; ");
}

/** Return the shell script that verifies/generates the per-user 0600 XAO HMAC key outside the cache directory. */
/** @returns {string} */
function xalCacheSecretScript() {
  return ("set -eu; PATH=/usr/bin:/bin; umask 077; " + xalShMeScript() + "if [ -n \"${ALIEN_XAO_KEY_FILE:-}\" ]; then kf=$ALIEN_XAO_KEY_FILE; kd=${kf%/*}; kd=${kd:-/}; " + "else kd=${XDG_CONFIG_HOME:-${HOME:?HOME not set}/.config}/alien; kf=$kd/xao-cache.key; fi; " + "case $kf in /*) ;; *) exit 1;; esac; while [ \"${kd%/}\" != \"$kd\" ] && [ \"$kd\" != / ]; do kd=${kd%/}; done; [ ! -L \"$kd\" ]; directory=$(/usr/bin/realpath -m -- \"$kd\"); " + xalCheckAncestorsScript() + "if [ -z \"${ALIEN_XAO_KEY_FILE:-}\" ] && [ ! -d \"$directory\" ]; then /usr/bin/mkdir -p -- \"$directory\"; fi; kd=$directory; kf=$kd/${kf##*/}; " + "[ -d \"$kd\" ] && [ ! -L \"$kd\" ]; " + "if [ ! -e \"$kf\" ] && [ ! -L \"$kf\" ]; then t=$(/usr/bin/mktemp -- \"$kd/.key.XXXXXX\"); " + "head -c 32 /dev/urandom | od -An -v -tx1 | tr -d ' \\n' > \"$t\"; { mv -n -- \"$t\" \"$kf\" || true; }; rm -f -- \"$t\"; fi; " + "[ -f \"$kf\" ] && [ ! -L \"$kf\" ]; " + "_ks=$(/usr/bin/stat -c '%u %a %h' -- \"$kd\" \"$kf\"); _nl=$(printf '\\n_'); _nl=${_nl%_}; " + "_l1=${_ks%%\"$_nl\"*}; _l2=${_ks#*\"$_nl\"}; " + "set -- $_l1; [ \"$1\" = \"$me\" ]; [ $((0$2 & 022)) -eq 0 ]; " + "set -- $_l2; [ \"$1\" = \"$me\" ]; [ $((0$2 & 077)) -eq 0 ]; [ \"$3\" = 1 ]; " + "k=$(/usr/bin/cat -- \"$kf\"); [ ${#k} -ge 32 ]; printf '%s\\0%s' \"$kf\" \"$k\"");
}

/**
 * Returns (values secret-or-nil key-path-or-nil err-or-nil)
 * Establish or load the private per-user HMAC cache key and return both the secret and its file path.
 */
/** @caps !exec */
function xalResolveCacheSecretWithPath() {
  const res = sysExec(["/bin/sh", "-c", xalCacheSecretScript()], "");
  const out = head(tail(res));
  const nul = ((head(res) === 0n) ? bytesFindByte(out, 0n, 0n) : -1n);
  if (((head(res) === 0n) && (nul > 0n) && (al_wrap((al_len(out) - al_wrap((nul + 1n)))) >= 32n))) {
    return [al_sub(out, al_wrap((nul + 1n)), al_len(out)), al_sub(out, 0n, nul), null];
  } else {
    return [null, null, ("Cannot establish the private XAO cache authentication key (set ALIEN_XAO_KEY_FILE to a 0600 user-owned file in a private directory): " + xalTailStr(nth(2n, res), 300n))];
  }
}

/**
 * Returns (values secret-or-nil err-or-nil)
 * Establish or load the private per-user HMAC cache key, discarding its file path.
 */
/** @caps !exec */
function xalResolveCacheSecret() {
  const [secret, _kp, err] = xalResolveCacheSecretWithPath();
  return [secret, err];
}

/** Verify output ancestor permissions and create a private 0700 staging directory beside the final ELF path. */
/** @param {string} path @caps (!fs !exec) */
function xalOutputStaging(path) {
  const dir = xalPathDirname(path);
  const check = ("set -eu; umask 077; directory=$(/usr/bin/realpath -m -- \"$1\"); " + xalShMeScript() + xalCheckAncestorsScript() + "[ -d \"$directory\" ] || /usr/bin/mkdir -p -- \"$directory\"; " + "exec /usr/bin/mktemp -d -- \"$directory/.alien-xao.XXXXXXXX\"");
  const res = sysExec(["/bin/sh", "-c", check, "_", dir], "");
  const out = head(tail(res));
  if (((!(head(res) === 0n)) || (al_len(out) < 2n))) {
    return [null, "Cannot stage XAO output under an untrusted or inaccessible directory"];
  } else {
    return [al_sub(out, 0n, al_wrap((al_len(out) - 1n))), null];
  }
}

/** Remove an empty staging directory via /bin/rmdir (falling back to /bin/rm -rf if files remain). */
/** @caps !exec */
function xalRmEmptyStage(dir) {
  if ((al_truthy(dir) && (al_len(dir) > 0n))) {
    const r = sysExec(["/bin/rmdir", "--", dir], "");
    if ((head(r) === 0n)) {
      return null;
    } else {
      return xalRmTempDir(dir);
    }
  } else {
    return null;
  }
}

/** Write the linked ELF64 executable (mode 0755) into a trusted staging dir and atomically rename it into place. */
/** @param {string} data @param {string} path @caps (!fs !exec !try) @returns {boolean} */
function xalPublishElf(data, path) {
  const [staging, err] = xalOutputStaging(path);
  if (al_truthy(err)) {
    return null;
  } else {
    const file = xalPathJoin(staging, "elf");
    const destination = xalPathJoin(xalPathDirname(staging), xalPathBasename(path));
    const written = xaTry(
      (() => {
        return bytesWriteFile(data, file, 493n);
      })
    );
    const published = (al_eq(al_at(written, 0n), sym("ok")) ? sysRename(file, destination) : null);
    xalRmEmptyStage(staging);
    return published;
  }
}

/** Publish a linked ELF64 binary using preflight-verified private dir (zero forks) or pre-created staging dir. */
/** @caps (!fs !exec !try) */
function xalPublishElfWithStage(data, path, stageInfo) {
  if ((stageInfo === null)) {
    return xalPublishElf(data, path);
  } else if (al_eq(al_at(stageInfo, 0n), sym("priv"))) {
    const odir = al_at(stageInfo, 1n);
    const ts = al_at(stageInfo, 2n);
    const base = xalPathBasename(path);
    const dest = xalPathJoin(odir, base);
    const tmp = xalPathJoin(odir, (".tmp_elf_" + ts + "_" + al_sub(xalHash16(base), 0n, 8n)));
    const written = xaTry(
      (() => {
        return bytesWriteFile(data, tmp, 493n);
      })
    );
    if ((al_eq(al_at(written, 0n), sym("ok")) && al_truthy(sysRename(tmp, dest)))) {
      return true;
    } else {
      sysUnlink(tmp);
      return null;
    }
  } else {
    const staging = al_at(stageInfo, 1n);
    const file = xalPathJoin(staging, "elf");
    const destination = xalPathJoin(xalPathDirname(staging), xalPathBasename(path));
    const written = xaTry(
      (() => {
        return bytesWriteFile(data, file, 493n);
      })
    );
    const published = (al_eq(al_at(written, 0n), sym("ok")) ? sysRename(file, destination) : null);
    xalRmEmptyStage(staging);
    return published;
  }
}

/** Map a 4-bit nibble (0..15) to its lowercase hexadecimal digit string. */
/** @param {bigint} n @returns {string} */
function xalHexCh(n) {
  switch (n) {
    case 0n:
    {
      return "0";
    }
    case 1n:
    {
      return "1";
    }
    case 2n:
    {
      return "2";
    }
    case 3n:
    {
      return "3";
    }
    case 4n:
    {
      return "4";
    }
    case 5n:
    {
      return "5";
    }
    case 6n:
    {
      return "6";
    }
    case 7n:
    {
      return "7";
    }
    case 8n:
    {
      return "8";
    }
    case 9n:
    {
      return "9";
    }
    case 10n:
    {
      return "a";
    }
    case 11n:
    {
      return "b";
    }
    case 12n:
    {
      return "c";
    }
    case 13n:
    {
      return "d";
    }
    case 14n:
    {
      return "e";
    }
    default:
    {
      return "f";
    }
  }
}

/** Format a 32-bit unsigned integer as an 8-character lowercase hexadecimal string. */
/** @param {bigint} u @returns {string} */
function xalU32Hex8(u) {
  return bytesConcat(
    [
      xalHexCh(((u >> 28n) & 15n)),
      xalHexCh(((u >> 24n) & 15n)),
      xalHexCh(((u >> 20n) & 15n)),
      xalHexCh(((u >> 16n) & 15n)),
      xalHexCh(((u >> 12n) & 15n)),
      xalHexCh(((u >> 8n) & 15n)),
      xalHexCh(((u >> 4n) & 15n)),
      xalHexCh((u & 15n))
    ]
  );
}

/** Pack one byte's two lowercase hex digits into a little-endian 16-bit word. */
// local
/** @param {bigint} b @returns {bigint} */
function xalHexPairWord(b) {
  const digits = "0123456789abcdef";
  const hi = al_at(digits, (b >> 4n));
  const lo = al_at(digits, (b & 15n));
  return (hi | al_wrap((lo << 8n)));
}

/** Encode pairs of digest bytes with a single string allocation per four hex digits. */
// local
/** @param {string} d @param {bigint} i @param {bigint} n @param {XalStrList} acc @returns {string} */
function xalDigestHexLoop(d, i, n, acc) {
  if ((i >= n)) {
    return bytesConcat(reverse(acc));
  } else {
    const a = xalHexPairWord(al_at(d, i));
    const b = xalHexPairWord(al_at(d, al_wrap((i + 1n))));
    const four = bytesU32((a | al_wrap((b << 16n))));
    return xalDigestHexLoop(d, al_wrap((i + 2n)), n, cons(four, acc));
  }
}

/** Compute the full 64-character lowercase SHA-256 hex digest of a byte string. */
/** @param {string} s @returns {string} */
function xalHash16(s) {
  return xalDigestHexLoop(sha256(s), 0n, 32n, null);
}

/** Return the 8-hex-char prefix of a string's SHA-256 digest for compact artifact naming. */
/** @param {string} s @returns {string} */
function xalHash8(s) {
  return xalDigestHexLoop(sha256(s), 0n, 4n, null);
}

/** SHA-256 over an unambiguous (u64 length-prefixed) encoding of the parts. */
/** @param {XalStrList} xs @param {XalStrList} acc @returns {string} */
function xalHash16MultiLoop(xs, acc) {
  if ((xs === null)) {
    return xalHash16(bytesConcat(reverse(acc)));
  } else {
    return xalHash16MultiLoop(tail(xs), cons(head(xs), cons(bytesU64(al_len(head(xs))), acc)));
  }
}

/** Compute a length-prefixed SHA-256 content identity over a list of byte strings. */
/** @param {XalStrList} xs @returns {string} */
function xalHash16Multi(xs) {
  return xalHash16MultiLoop(xs, null);
}

/** Hash a string with SHA-256 and return its lowercase hex digest. */
/** @param {string} s @returns {string} */
function xalSha256Hex(s) {
  return xalHash16(s);
}

/** Encode a list of strings with '<len>:<bytes>\n' framing for unambiguous multi-part hashing. */
/** @param {XalStrList} xs @param {XalStrList} acc @returns {string} */
function xalFramePartsLoop(xs, acc) {
  if ((xs === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const x = head(xs);
    return xalFramePartsLoop(tail(xs), cons("\n", cons(x, cons(":", cons(al_str(al_len(x)), acc)))));
  }
}

/** Compute an unambiguous SHA-256 hex digest over framed multi-part inputs. */
/** @param {XalStrList} xs @returns {string} */
function xalSha256MultiHex(xs) {
  return xalSha256Hex(xalFramePartsLoop(xs, null));
}

/** Decode one ASCII hex digit byte to 0..15, or -1 if invalid. */
/** @param {bigint} c @returns {bigint} */
function xalHexNib(c) {
  if (((c >= 48n) && (c <= 57n))) {
    return al_wrap((c - 48n));
  } else if (((c >= 97n) && (c <= 102n))) {
    return al_wrap((c - 87n));
  } else if (((c >= 65n) && (c <= 70n))) {
    return al_wrap((c - 55n));
  } else {
    return -1n;
  }
}

/** Decode the remaining (<8 hex chars) byte pairs at the end of a hex-encoded XAO1 section. */
/** @param {string} s @param {bigint} i @param {bigint} end @param {XalStrList} acc */
function xalHexDecTail(s, i, end, acc) {
  if ((i >= end)) {
    return [bytesConcat(reverse(acc)), null];
  } else {
    const hi = xalHexNib(al_at(s, i));
    const lo = xalHexNib(al_at(s, al_wrap((i + 1n))));
    if (((hi < 0n) || (lo < 0n))) {
      return [null, "Invalid hex digit"];
    } else {
      return xalHexDecTail(s, al_wrap((i + 2n)), end, cons(bytesByte((al_wrap((hi << 4n)) | lo)), acc));
    }
  }
}

/** Fast-path decode 8 hex digits (4 bytes) per iteration into little-endian u32 chunks. */
/** @param {string} s @param {bigint} i @param {bigint} lim @param {bigint} end @param {XalStrList} acc */
function xalHexDecU32(s, i, lim, end, acc) {
  if ((i > lim)) {
    return xalHexDecTail(s, i, end, acc);
  } else {
    const n0 = xalHexNib(al_at(s, i));
    const n1 = xalHexNib(al_at(s, al_wrap((i + 1n))));
    const n2 = xalHexNib(al_at(s, al_wrap((i + 2n))));
    const n3 = xalHexNib(al_at(s, al_wrap((i + 3n))));
    const n4 = xalHexNib(al_at(s, al_wrap((i + 4n))));
    const n5 = xalHexNib(al_at(s, al_wrap((i + 5n))));
    const n6 = xalHexNib(al_at(s, al_wrap((i + 6n))));
    const n7 = xalHexNib(al_at(s, al_wrap((i + 7n))));
    if (((((n0 | n1) | (n2 | n3)) | ((n4 | n5) | (n6 | n7))) < 0n)) {
      return [null, "Invalid hex digit"];
    } else {
      const b0 = (al_wrap((n0 << 4n)) | n1);
      const b1 = (al_wrap((n2 << 4n)) | n3);
      const b2 = (al_wrap((n4 << 4n)) | n5);
      const b3 = (al_wrap((n6 << 4n)) | n7);
      const w = (b0 | (al_wrap((b1 << 8n)) | (al_wrap((b2 << 16n)) | al_wrap((b3 << 24n)))));
      return xalHexDecU32(s, al_wrap((i + 8n)), lim, end, cons(bytesU32(w), acc));
    }
  }
}

/** Decode an even-length hex slice [start, end) into raw section bytes. */
/** @param {string} s @param {bigint} start @param {bigint} end */
function xalHexDecode(s, start, end) {
  const len_2 = al_wrap((end - start));
  if ((len_2 === 0n)) {
    return ["", null];
  } else if ((!((len_2 & 1n) === 0n))) {
    return [null, "Odd-length hex string"];
  } else {
    return xalHexDecU32(s, start, al_wrap((end - 8n)), end, null);
  }
}

/** Tail-recursively encode raw section bytes into lowercase hexadecimal. */
/** @param {string} s @param {bigint} i @param {bigint} n @param {XalStrList} acc @returns {string} */
function xalHexEncLoop(s, i, n, acc) {
  if ((i >= n)) {
    return bytesConcat(reverse(acc));
  } else {
    const b = al_at(s, i);
    return xalHexEncLoop(s, al_wrap((i + 1n)), n, cons(xalHexCh((b & 15n)), cons(xalHexCh((b >> 4n)), acc)));
  }
}

/** Encode a binary string into lowercase hexadecimal for XAO1 ASCII serialization. */
/** @param {string} s @returns {string} */
function xalHexEncode(s) {
  return xalHexEncLoop(s, 0n, al_len(s), null);
}

/** Parse unsigned decimal digits within a slice, guarding against fixnum overflow. */
/** @param {string} s @param {bigint} i @param {bigint} end @param {bigint} acc */
function xalParseIntDigits(s, i, end, acc) {
  if ((i >= end)) {
    return [acc, true];
  } else {
    const c = al_at(s, i);
    if (((c >= 48n) && (c <= 57n))) {
      if ((acc > 100000000000000n)) {
        return [0n, null];
      } else {
        return xalParseIntDigits(s, al_wrap((i + 1n)), end, al_wrap((al_wrap((acc * 10n)) + al_wrap((c - 48n)))));
      }
    } else {
      return [0n, null];
    }
  }
}

/** Parse an optional-sign decimal integer directly from a string slice without allocating substrings. */
/** @param {string} s @param {bigint} start @param {bigint} end */
function xalParseIntSlice(s, start, end) {
  if ((start >= end)) {
    return [0n, null];
  } else if ((al_at(s, start) === 45n)) {
    if ((al_wrap((start + 1n)) === end)) {
      return [0n, null];
    } else {
      const [v, ok] = xalParseIntDigits(s, al_wrap((start + 1n)), end, 0n);
      if (al_truthy(ok)) {
        return [al_wrap((0n - v)), true];
      } else {
        return [0n, null];
      }
    }
  } else {
    return xalParseIntDigits(s, start, end, 0n);
  }
}

/** Check that every byte in [i, end) is an ASCII decimal digit. */
/** @param {string} s @param {bigint} i @param {bigint} end @returns {boolean} */
function xalAllDigitsSlice(s, i, end) {
  if ((i >= end)) {
    return true;
  } else {
    const c = al_at(s, i);
    if (((c >= 48n) && (c <= 57n))) {
      return xalAllDigitsSlice(s, al_wrap((i + 1n)), end);
    } else {
      return null;
    }
  }
}

/** Test whether slice [start, end) syntactically represents an optional-sign decimal integer. */
/** @param {string} s @param {bigint} start @param {bigint} end @returns {boolean} */
function xalIsIntSlice(s, start, end) {
  if ((start >= end)) {
    return null;
  } else if ((al_at(s, start) === 45n)) {
    return ((al_wrap((start + 1n)) < end) ? xalAllDigitsSlice(s, al_wrap((start + 1n)), end) : null);
  } else {
    return xalAllDigitsSlice(s, start, end);
  }
}

/** Parse unsigned decimal digits up to the signed 61-bit fixnum maximum for capability/uniqueness masks. */
/** @param {string} s @param {bigint} i @param {bigint} end @param {bigint} acc */
function xalParseU60Digits(s, i, end, acc) {
  if ((i >= end)) {
    return [acc, true];
  } else {
    const c = al_at(s, i);
    if (((c >= 48n) && (c <= 57n))) {
      const d = al_wrap((c - 48n));
      if (((acc > 115292150460684697n) || ((acc === 115292150460684697n) && (d > 5n)))) {
        return [0n, null];
      } else {
        return xalParseU60Digits(s, al_wrap((i + 1n)), end, al_wrap((al_wrap((acc * 10n)) + d)));
      }
    } else {
      return [0n, null];
    }
  }
}

/** Parse a non-negative 60-bit mask integer directly from a string slice. */
/** @param {string} s @param {bigint} start @param {bigint} end */
function xalParseU60Slice(s, start, end) {
  if ((start >= end)) {
    return [0n, null];
  } else {
    return xalParseU60Digits(s, start, end, 0n);
  }
}

/** Detect whether obj-id uses the per-unit local symbol prefix ('o..._') separating private symbols from globals. */
/** @param {string} objId @returns {boolean} */
function xalObjHasLocalPfx(objId) {
  const n = al_len(objId);
  return (
    al_bool((n >= 3n)) &&
    (
      al_bool((!(al_equal(objId, "_runtime")))) &&
      (al_bool((al_at(objId, 0n) === 111n)) && al_bool((al_at(objId, al_wrap((n - 1n))) === 95n)))
    )
  );
}

/** Check whether a symbol name ends with '_body' (used to identify internal tail-entry labels). */
/** @param {string} sym_2 @returns {boolean} */
function xalBodySuffixP(sym_2) {
  const n = al_len(sym_2);
  return ((n >= 5n) ? stringEqAt(sym_2, al_wrap((n - 5n)), "_body") : null);
}

/**
 * Every compiler-emitted public function has a corresponding closure.
 * Older XAO1 compilers also emitted tail entries under xfn:*_body.
 */
/** @param {readonly XalStrIntPair[]} defs @param {XalStrSet} acc @returns {XalStrSet} */
function xalBodyNameClosures(defs, acc) {
  if ((defs === null)) {
    return acc;
  } else {
    const sym_2 = head(head(defs));
    return xalBodyNameClosures(tail(defs), (
      (al_truthy(stringEqAt(sym_2, 0n, "xclo:")) && al_truthy(xalBodySuffixP(sym_2)))
        ? mapPut(acc, sym_2, true)
        : acc
    ));
  }
}

/** Test whether a symbol belongs exclusively to this object unit via its obj-id prefix. */
/** @param {string} sym_2 @param {string} objId @param {boolean} hasPfx @returns {boolean} */
function xalIsPrivateSym(sym_2, objId, hasPfx) {
  return (al_truthy(hasPfx) ? stringEqAt(sym_2, 0n, objId) : null);
}

/** Identify unit-private .text labels (xbody:* and unexported xfn:*_body tail entries). */
/** @param {string} sym_2 @param {XalStrSet} bodyClosures @returns {boolean} */
function xalIsPrivateTextSym(sym_2, bodyClosures) {
  return al_or(
    stringEqAt(sym_2, 0n, "xbody:"),
    () => (
      al_truthy(stringEqAt(sym_2, 0n, "xfn:"))
        ? (
          al_truthy(xalBodySuffixP(sym_2))
            ? al_bool((!(bodyClosures.has(("xclo:" + xalSliceOpt(sym_2, 4n, al_len(sym_2)))))))
            : null
        )
        : null
    )
  );
}

/** Split defs into (global-defs-bin, updated-loc-map) where loc-map[sym] = 0x80000000 | (sec<<29) | off */
/** @param {readonly XalStrIntPair[]} defs @param {string} objId @param {boolean} hasPfx @param {bigint} sec @param {bigint} secLen @param {XalIntMap} locMap @param {XalStrList} gacc @returns {readonly unknown[]} */
function xalSplitDefsLoop(defs, objId, hasPfx, sec, secLen, locMap, bodyClosures, gacc) {
  if ((defs === null)) {
    return [((gacc === null) ? "" : bytesConcat(reverse(gacc))), locMap];
  } else {
    const d = head(defs);
    const sym_2 = head(d);
    const off = tail(d);
    if (((off < 0n) ||
      (off > secLen) ||
      (off >= 536870912n) ||
      (((sec === 1n) || (sec === 2n)) && (secLen === 0n)))) {
      throw new Error(("Object " + objId + ": def " + sym_2 + " offset " + al_str(off) + " out of range"));
    } else if ((al_truthy(xalIsPrivateSym(sym_2, objId, hasPfx)) ||
      ((sec === 0n) && al_truthy(xalIsPrivateTextSym(sym_2, bodyClosures))))) {
      const code = (2147483648n | (al_wrap((sec << 29n)) | off));
      return xalSplitDefsLoop(tail(defs), objId, hasPfx, sec, secLen, mapPut(locMap, sym_2, code), bodyClosures, gacc);
    } else {
      return xalSplitDefsLoop(tail(defs), objId, hasPfx, sec, secLen, locMap, bodyClosures, cons(sym_2, cons(bytesU32(al_len(sym_2)), cons(bytesU32(off), gacc))));
    }
  }
}

/** Partition section definitions into packed global defs binary and a local target-code map. */
/** @param {readonly XalStrIntPair[]} defs @param {string} objId @param {boolean} hasPfx @param {bigint} sec @param {bigint} secLen @param {XalIntMap} locMap */
function xalSplitDefs(defs, objId, hasPfx, sec, secLen, locMap, bodyClosures) {
  const r = xalSplitDefsLoop(defs, objId, hasPfx, sec, secLen, locMap, bodyClosures, null);
  return [al_at(r, 0n), al_at(r, 1n)];
}

/** Split cdata defs into (other-global-defs-bin, xclo-defs-bin, updated-loc-map, local-xclo-map) */
/** @param {readonly XalStrIntPair[]} defs @param {string} objId @param {boolean} hasPfx @param {bigint} clen @param {XalIntMap} locMap @param {XalIntMap} xcloMap @param {XalStrList} gacc @param {XalStrList} xacc @returns {readonly unknown[]} */
function xalSplitCdataDefsLoop(defs, objId, hasPfx, clen, locMap, xcloMap, gacc, xacc) {
  if ((defs === null)) {
    return [
      ((gacc === null) ? "" : bytesConcat(reverse(gacc))),
      ((xacc === null) ? "" : bytesConcat(reverse(xacc))),
      locMap,
      xcloMap
    ];
  } else {
    const d = head(defs);
    const sym_2 = head(d);
    const off = tail(d);
    if (((off < 0n) || (off > clen) || (off >= 536870912n) || (clen === 0n))) {
      throw new Error(("Object " + objId + ": CDATA_DEF " + sym_2 + " offset " + al_str(off) + " out of range"));
    } else if (al_truthy(xalIsPrivateSym(sym_2, objId, hasPfx))) {
      const code = (2147483648n | (1610612736n | off));
      return xalSplitCdataDefsLoop(tail(defs), objId, hasPfx, clen, mapPut(locMap, sym_2, code), xcloMap, gacc, xacc);
    } else if (((al_len(sym_2) >= 5n) && al_truthy(stringEqAt(sym_2, 0n, "xclo:")))) {
      return xalSplitCdataDefsLoop(tail(defs), objId, hasPfx, clen, locMap, mapPut(xcloMap, sym_2, off), gacc, cons(sym_2, cons(bytesU32(al_len(sym_2)), cons(bytesU32(off), xacc))));
    } else {
      return xalSplitCdataDefsLoop(tail(defs), objId, hasPfx, clen, locMap, xcloMap, cons(sym_2, cons(bytesU32(al_len(sym_2)), cons(bytesU32(off), gacc))), xacc);
    }
  }
}

/** Partition .cdata defs into global defs, deferred xclo:* closure defs, and unit-local offset maps. */
/** @param {readonly XalStrIntPair[]} defs @param {readonly unknown[]} meta @param {XalIntMap} locMap */
function xalSplitCdataDefs(defs, meta, locMap) {
  const r = xalSplitCdataDefsLoop(defs, al_at(meta, 0n), al_at(meta, 1n), al_at(meta, 2n), locMap, new Map(), null, null);
  return [al_at(r, 0n), al_at(r, 1n), al_at(r, 2n), al_at(r, 3n)];
}

/** Resolve relocations against local target codes or intern external symbol names into dense indices. */
/** @param {readonly XalIntStrPair[]} rels @param {XalIntMap} locMap @param {XalIntMap} smap @param {XalStrList} srev @param {bigint} cnt @param {readonly XalIntPair[]} out @returns {readonly unknown[]} */
function xalInternRelsLoop(rels, locMap, smap, srev, cnt, out) {
  if ((rels === null)) {
    return [reverse(out), smap, srev, cnt];
  } else {
    const r = head(rels);
    const off = head(r);
    const sym_2 = tail(r);
    const lv = locMap.get(sym_2);
    if (al_truthy(lv)) {
      return xalInternRelsLoop(tail(rels), locMap, smap, srev, cnt, cons(cons(off, lv), out));
    } else {
      const sv = smap.get(sym_2);
      if (al_truthy(sv)) {
        return xalInternRelsLoop(tail(rels), locMap, smap, srev, cnt, cons(cons(off, sv), out));
      } else {
        return xalInternRelsLoop(tail(rels), locMap, mapPut(smap, sym_2, cnt), cons(sym_2, srev), al_wrap((cnt + 1n)), cons(cons(off, cnt), out));
      }
    }
  }
}

/** Intern a section's relocations into local target codes and external symbol table indices. */
/** @param {readonly XalIntStrPair[]} rels @param {XalIntMap} locMap @param {XalIntMap} smap @param {XalStrList} srev @param {bigint} cnt */
function xalInternRels(rels, locMap, smap, srev, cnt) {
  const r = xalInternRelsLoop(rels, locMap, smap, srev, cnt, null);
  return [al_at(r, 0n), al_at(r, 1n), al_at(r, 2n), al_at(r, 3n)];
}

/** Serialize sorted (offset . target_code) relocation pairs into packed 8-byte binary records. */
/** @param {readonly XalIntPair[]} rps @param {XalStrList} acc @returns {string} */
function xalPackRelPairsLoop(rps, acc) {
  if ((rps === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const p = head(rps);
    return xalPackRelPairsLoop(tail(rps), cons(bytesU32(tail(p)), cons(bytesU32(head(p)), acc)));
  }
}

/** Sort x86-64 relocations by offset and pack them into the XAO7 binary relocation table. */
/** @param {readonly XalIntPair[]} rps @returns {string} */
function xalPackRelPairs(rps) {
  if ((rps === null)) {
    return "";
  } else {
    return xalPackRelPairsLoop(xalSortByCarFx(rps), null);
  }
}

/** Pair each AArch64 relocation with its low 29-bit byte offset so sorting ignores the 3-bit kind tag. */
/** @template V @param {readonly [bigint, V][]} rps @param {readonly [bigint, [bigint, V]][]} acc @returns {readonly [bigint, [bigint, V]][]} */
function xalTagOff29(rps, acc) {
  if ((rps === null)) {
    return reverse(acc);
  } else {
    const p = head(rps);
    return xalTagOff29(tail(rps), cons(cons((head(p) & 536870911n), p), acc));
  }
}

/** Strip temporary 29-bit sort keys after ordering AArch64 relocations by byte offset. */
/** @template V @param {readonly [bigint, V][]} tagged @param {readonly V[]} acc @returns {readonly V[]} */
function xalUntagRelPairs(tagged, acc) {
  if ((tagged === null)) {
    return reverse(acc);
  } else {
    return xalUntagRelPairs(tail(tagged), cons(tail(head(tagged)), acc));
  }
}

/** Sort AArch64 relocations by low-29-bit offset and pack them into the XAO7 relocation table. */
/** @param {readonly XalIntPair[]} rps @returns {string} */
function xalPackRelPairsA64(rps) {
  if ((rps === null)) {
    return "";
  } else {
    return xalPackRelPairsLoop(xalUntagRelPairs(xalSortByCarFx(xalTagOff29(rps, null)), null), null);
  }
}

/** Serialize interned external symbol names into u32-length-prefixed binary records. */
/** @param {XalStrList} syms @param {XalStrList} acc @returns {string} */
function xalPackSymsLoop(syms, acc) {
  if ((syms === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const s = head(syms);
    return xalPackSymsLoop(tail(syms), cons(s, cons(bytesU32(al_len(s)), acc)));
  }
}

/** Parse an '@cdata+<off>' reference into a validated .cdata byte offset (or nil if sym is not an @cdata+ token). */
/** @param {string} sym_2 @param {bigint} clen @param {bigint} need */
function xalParseCdataRef(sym_2, clen, need) {
  if (((al_len(sym_2) >= 7n) && al_truthy(stringEqAt(sym_2, 0n, "@cdata+")))) {
    const [off, ok] = xalParseIntSlice(sym_2, 7n, al_len(sym_2));
    if ((al_truthy(ok) && (off >= 0n) && (al_wrap((off + need)) <= clen))) {
      return off;
    } else {
      throw new Error(("Malformed @cdata offset: " + sym_2));
    }
  } else {
    return null;
  }
}

/** Pack EXPORT entries, replacing local xclo/cstr symbols (and @cdata+<off> refs) with validated direct .cdata offsets. */
/** @param {XalVecList} exps @param {XalIntMap} locMap @param {XalIntMap} xcloMap @param {bigint} clen @param {XalStrList} acc @returns {string} */
function xalPackExportsLoop(exps, locMap, xcloMap, clen, acc) {
  if ((exps === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const e = head(exps);
    const fn = al_at(e, 0n);
    const clo = al_at(e, 1n);
    const cstr = al_at(e, 2n);
    const ar = al_at(e, 3n);
    const a0 = cons(fn, cons(bytesU32(al_len(fn)), acc));
    const xoff0 = xalParseCdataRef(clo, clen, 16n);
    const xoff = ((xoff0 === null) ? xcloMap.get(clo) : xoff0);
    const a1 = ((xoff === null) ? cons(clo, cons(bytesU32(al_len(clo)), cons(bytesU32(4294967295n), a0))) : (((xoff >= 0n) && (al_wrap((xoff + 16n)) <= clen)) ? cons(bytesU32(xoff), a0) : (() => { throw new Error(("Malformed EXPORT local closure offset: " + clo)); })()));
    const coff0 = xalParseCdataRef(cstr, clen, 8n);
    const lv = ((coff0 === null) ? locMap.get(cstr) : null);
    if ((!(coff0 === null))) {
      return xalPackExportsLoop(tail(exps), locMap, xcloMap, clen, cons(bytesU32(ar), cons(bytesU32(coff0), a1)));
    } else if ((al_truthy(lv) && (((lv >> 29n) & 3n) === 3n))) {
      const coff = (lv & 536870911n);
      if (((coff >= 0n) && (al_wrap((coff + 8n)) <= clen))) {
        return xalPackExportsLoop(tail(exps), locMap, xcloMap, clen, cons(bytesU32(ar), cons(bytesU32(coff), a1)));
      } else {
        throw new Error(("Malformed EXPORT local cstring offset: " + cstr));
      }
    } else {
      return xalPackExportsLoop(tail(exps), locMap, xcloMap, clen, cons(bytesU32(ar), cons(cstr, cons(bytesU32(al_len(cstr)), cons(bytesU32(4294967295n), a1)))));
    }
  }
}

/** Check whether a .text definition list defines '_start', identifying the runtime object. */
/** @param {readonly XalStrIntPair[]} defs @returns {boolean} */
function xalHasStartDef(defs) {
  if ((defs === null)) {
    return null;
  } else if (al_equal(caar(defs), "_start")) {
    return true;
  } else {
    return xalHasStartDef(tail(defs));
  }
}

/** Serialize a sorted string->u64 map into packed binary [u32 slen, name, u64 val] entries. */
/** @param {XalStrList} keys @param {XalIntMap} mp @param {XalStrList} acc @returns {string} */
function xalPackU64MapLoop(keys, mp, acc) {
  if ((keys === null)) {
    if ((acc === null)) {
      return "";
    } else {
      return bytesConcat(reverse(acc));
    }
  } else {
    const k = head(keys);
    return xalPackU64MapLoop(tail(keys), mp, cons(bytesU64(al_map_get_or(mp, k, 0n)), cons(k, cons(bytesU32(al_len(k)), acc))));
  }
}

/** Deterministically pack a uniqueness or capability bitmask map into canonical XAO7 binary form. */
/** @param {XalIntMap} mp @returns {string} */
function xalPackU64Map(mp) {
  const keys = mapKeys(mp);
  if ((keys === null)) {
    return "";
  } else {
    return xalPackU64MapLoop(xalSortStrList(keys), mp, null);
  }
}

/** Tail-recursively unpack [u32 slen, name, u64 val] entries into a HAMT map. */
/** @param {string} bin @param {bigint} pos @param {bigint} n @param {XalIntMap} mp @returns {XalIntMap} */
function xalUnpackU64MapLoop(bin, pos, n, mp) {
  if ((pos >= n)) {
    return mp;
  } else {
    const [nm, p1] = xalReadStrAt(bin, pos);
    const val = xalReadU64At(bin, p1);
    return xalUnpackU64MapLoop(bin, al_wrap((p1 + 8n)), n, mapPut(mp, nm, val));
  }
}

/** Unpack a binary uniqueness or capability bitmask table from an XAO7 object. */
/** @param {string} bin @returns {XalIntMap} */
function xalUnpackU64Map(bin) {
  if ((al_len(bin) === 0n)) {
    return new Map();
  } else {
    return xalUnpackU64MapLoop(bin, 0n, al_len(bin), new Map());
  }
}

/** Build a lookup map from every .cdata label to its local byte offset for compact XAO7 BTBL packing. */
/** @param {readonly XalStrIntPair[]} defs @param {XalIntMap} mp @returns {XalIntMap} */
function xalBuildCdataOffMap(defs, mp) {
  if ((defs === null)) {
    return mp;
  } else {
    const d = head(defs);
    return xalBuildCdataOffMap(tail(defs), mapPut(mp, head(d), tail(d)));
  }
}

/** Pack one BTBL closure or cstring field as a direct .cdata u32 offset (rejecting out-of-bounds local defs) or external symbol name. */
/** @param {string} sym_2 @param {XalIntMap} cmap @param {bigint} clen @param {bigint} need @param {XalStrList} acc @returns {XalStrList} */
function xalPackBtblField(sym_2, cmap, clen, need, acc) {
  if (((al_len(sym_2) >= 7n) && al_truthy(stringEqAt(sym_2, 0n, "@cdata+")))) {
    const [off, ok] = xalParseIntSlice(sym_2, 7n, al_len(sym_2));
    if ((al_truthy(ok) && (off >= 0n) && (al_wrap((off + need)) <= clen))) {
      return cons(bytesU32(off), acc);
    } else {
      throw new Error(("Malformed BTBL @cdata offset: " + sym_2));
    }
  } else {
    const off = cmap.get(sym_2);
    if ((!(off === null))) {
      if (((off >= 0n) && (al_wrap((off + need)) <= clen))) {
        return cons(bytesU32(off), acc);
      } else {
        throw new Error(("Malformed BTBL local .cdata offset: " + sym_2));
      }
    } else {
      return cons(sym_2, cons(bytesU32(al_len(sym_2)), cons(bytesU32(4294967295n), acc)));
    }
  }
}

/** Pack BTBL (clo . cstr) pairs into compact XAO7 binary records. */
/** @param {readonly XalStrPair[]} btbl @param {XalIntMap} cmap @param {bigint} clen @param {XalStrList} acc @returns {string} */
function xalPackBtblLoop(btbl, cmap, clen, acc) {
  if ((btbl === null)) {
    if ((acc === null)) {
      return "";
    } else {
      return bytesConcat(reverse(acc));
    }
  } else {
    const e = head(btbl);
    const __th_1 = acc;
    const __th_2 = xalPackBtblField(head(e), cmap, clen, 16n, __th_1);
    const __th_3 = xalPackBtblField(tail(e), cmap, clen, 1n, __th_2);
    return xalPackBtblLoop(tail(btbl), cmap, clen, __th_3);
  }
}

/** Assemble the 25-slot packed XaoObject vector from raw parsed sections, pre-resolving local relocs, exports, and BTBL. */
/** @param {string} objId @param {boolean} isRt @param {string} textB @param {readonly XalStrIntPair[]} textDefs @param {readonly XalIntStrPair[]} textRel32 @param {string} gdataB @param {readonly XalStrIntPair[]} gdataDefs @param {string} mdataB @param {readonly XalStrIntPair[]} mdataDefs @param {string} cdataB @param {readonly XalStrIntPair[]} cdataDefs @param {readonly XalIntStrPair[]} cdataRel64 @param {XalVecList} exports @param {boolean} isA64 @param {readonly XalStrPair[]} btbl @returns {readonly unknown[]} */
function xalBuildObjFull(objId, initSym, isRt, textB, textDefs, textRel32, gdataB, gdataDefs, mdataB, mdataDefs, cdataB, cdataDefs, cdataRel64, exports, isA64, btbl, userTextEnd) {
  const rt = (
    al_truthy(isRt)
      ? isRt
      : (
        al_equal(objId, "_runtime")
          ? true
          : (al_equal(objId, "rt") ? true : (al_equal(objId, "runtime") ? true : xalHasStartDef(textDefs)))
      )
  );
  const hasPfx = ((!al_truthy(rt)) ? xalObjHasLocalPfx(objId) : null);
  const clen = al_len(cdataB);
  const cmap = ((btbl === null) ? new Map() : xalBuildCdataOffMap(cdataDefs, new Map()));
  const [tdBin, lm1] = xalSplitDefs(textDefs, objId, hasPfx, 0n, al_len(textB), new Map(), xalBodyNameClosures(cdataDefs, new Map()));
  const [gdBin, lm2] = xalSplitDefs(gdataDefs, objId, hasPfx, 1n, al_len(gdataB), lm1, null);
  const [mdBin, lm3] = xalSplitDefs(mdataDefs, objId, hasPfx, 2n, al_len(mdataB), lm2, null);
  const [cdBin, xcBin, lm4, xcloMap] = xalSplitCdataDefs(cdataDefs, [objId, hasPfx, clen], lm3);
  const [trIdx, smap1, srev1, cnt1] = xalInternRels(textRel32, lm4, new Map(), null, 0n);
  const [crIdx, _smap2, srev2, _cnt2] = xalInternRels(cdataRel64, lm4, smap1, srev1, cnt1);
  return [
    objId,
    initSym,
    rt,
    textB,
    gdataB,
    mdataB,
    cdataB,
    tdBin,
    gdBin,
    mdBin,
    cdBin,
    (al_truthy(isA64) ? xalPackRelPairsA64(trIdx) : xalPackRelPairs(trIdx)),
    xalPackRelPairs(crIdx),
    ((srev2 === null) ? "" : xalPackSymsLoop(reverse(srev2), null)),
    ((exports === null) ? "" : xalPackExportsLoop(exports, lm4, xcloMap, clen, null)),
    xcBin,
    "",
    "",
    "",
    "",
    null,
    null,
    (al_truthy(isA64) ? true : null),
    ((btbl === null) ? "" : xalPackBtblLoop(btbl, cmap, clen, null)),
    userTextEnd
  ];
}

/** Assemble a 25-slot packed XaoObject vector with no BTBL or user-text-end metadata. */
/** @param {string} objId @param {boolean} isRt @param {string} textB @param {readonly XalStrIntPair[]} textDefs @param {readonly XalIntStrPair[]} textRel32 @param {string} gdataB @param {readonly XalStrIntPair[]} gdataDefs @param {string} mdataB @param {readonly XalStrIntPair[]} mdataDefs @param {string} cdataB @param {readonly XalStrIntPair[]} cdataDefs @param {readonly XalIntStrPair[]} cdataRel64 @param {XalVecList} exports @param {boolean} isA64 @returns {readonly unknown[]} */
function xalBuildObjArch(objId, initSym, isRt, textB, textDefs, textRel32, gdataB, gdataDefs, mdataB, mdataDefs, cdataB, cdataDefs, cdataRel64, exports, isA64) {
  return xalBuildObjFull(objId, initSym, isRt, textB, textDefs, textRel32, gdataB, gdataDefs, mdataB, mdataDefs, cdataB, cdataDefs, cdataRel64, exports, isA64, null, null);
}

/** Assemble an x86-64 XaoObject vector from raw parsed XAO1 sections. */
/** @param {string} objId @param {boolean} isRt @param {string} textB @param {readonly XalStrIntPair[]} textDefs @param {readonly XalIntStrPair[]} textRel32 @param {string} gdataB @param {readonly XalStrIntPair[]} gdataDefs @param {string} mdataB @param {readonly XalStrIntPair[]} mdataDefs @param {string} cdataB @param {readonly XalStrIntPair[]} cdataDefs @param {readonly XalIntStrPair[]} cdataRel64 @param {XalVecList} exports @returns {readonly unknown[]} */
function xalBuildObj(objId, initSym, isRt, textB, textDefs, textRel32, gdataB, gdataDefs, mdataB, mdataDefs, cdataB, cdataDefs, cdataRel64, exports) {
  return xalBuildObjFull(objId, initSym, isRt, textB, textDefs, textRel32, gdataB, gdataDefs, mdataB, mdataDefs, cdataB, cdataDefs, cdataRel64, exports, null, null, null);
}

/** XAO2 (wire magic "XAO7" with pre-resolved local relocs, local export clo/cstr offsets, lazy xclo defs, !unique & effect cap tables, arch flag, BTBL & user_text_end) */
/** @param {readonly unknown[]} obj @returns {string} */
function xalEncodeXao2(obj) {
  const objId = al_at(obj, 0n);
  const initSym = al_at(obj, 1n);
  const initS = (al_truthy(initSym) ? initSym : "");
  const isA64 = al_vec_get_or(obj, 22n, null);
  const flags = ((al_truthy(al_at(obj, 2n)) ? 1n : 0n) | ((al_truthy(initSym) ? 2n : 0n) | ((al_truthy(al_at(obj, 20n)) ? 4n : 0n) | ((al_truthy(al_at(obj, 21n)) ? 8n : 0n) | (al_truthy(isA64) ? 16n : 0n)))));
  const tb = al_at(obj, 3n);
  const gb = al_at(obj, 4n);
  const mb = al_at(obj, 5n);
  const cb = al_at(obj, 6n);
  const td = al_at(obj, 7n);
  const gd = al_at(obj, 8n);
  const md = al_at(obj, 9n);
  const cd = al_at(obj, 10n);
  const tr = al_at(obj, 11n);
  const cr = al_at(obj, 12n);
  const rs = al_at(obj, 13n);
  const ex = al_at(obj, 14n);
  const xc = al_at(obj, 15n);
  const ue = al_at(obj, 16n);
  const uc = al_at(obj, 17n);
  const ce = al_at(obj, 18n);
  const cc = al_at(obj, 19n);
  const bt = ((al_len(obj) > 23n) ? al_at(obj, 23n) : "");
  const ute = ((al_len(obj) > 24n) ? al_at(obj, 24n) : null);
  const uteU32 = ((ute === null) ? 4294967295n : ute);
  return bytesConcat(
    [
      "XAO7",
      bytesU32(flags),
      bytesU32(al_len(objId)),
      bytesU32(al_len(initS)),
      bytesU32(al_len(tb)),
      bytesU32(al_len(gb)),
      bytesU32(al_len(mb)),
      bytesU32(al_len(cb)),
      bytesU32(al_len(td)),
      bytesU32(al_len(gd)),
      bytesU32(al_len(md)),
      bytesU32(al_len(cd)),
      bytesU32(al_len(tr)),
      bytesU32(al_len(cr)),
      bytesU32(al_len(rs)),
      bytesU32(al_len(ex)),
      bytesU32(al_len(xc)),
      bytesU32(al_len(ue)),
      bytesU32(al_len(uc)),
      bytesU32(al_len(ce)),
      bytesU32(al_len(cc)),
      bytesU32(al_len(bt)),
      bytesU32(uteU32),
      objId,
      initS,
      tb,
      gb,
      mb,
      cb,
      td,
      gd,
      md,
      cd,
      tr,
      cr,
      rs,
      ex,
      xc,
      ue,
      uc,
      ce,
      cc,
      bt
    ]
  );
}

/** Return the next packed BTBL field offset, or -1 for truncated or out-of-bounds data. */
/** @param {string} bin @param {bigint} pos @param {bigint} n @param {bigint} clen @param {bigint} need @returns {bigint} */
function xalBtblFieldEnd(bin, pos, n, clen, need) {
  const p1 = al_wrap((pos + 4n));
  if ((p1 > n)) {
    return -1n;
  } else {
    const off = bytesU32At(bin, pos);
    if ((off === 4294967295n)) {
      const p2 = al_wrap((p1 + 4n));
      if ((p2 > n)) {
        return -1n;
      } else {
        const end = al_wrap((p2 + bytesU32At(bin, p1)));
        if ((end <= n)) {
          return end;
        } else {
          return -1n;
        }
      }
    } else if ((al_wrap((off + need)) <= clen)) {
      return p1;
    } else {
      return -1n;
    }
  }
}

/** Validate packed BTBL framing and local .cdata bounds before exposing an XAO7 payload. */
/** @param {string} bin @param {bigint} pos @param {bigint} n @param {bigint} clen @returns {boolean} */
function xalValidateBtblBin(bin, pos, n, clen) {
  if ((pos === n)) {
    return true;
  } else if ((al_wrap((pos + 8n)) > n)) {
    return null;
  } else {
    const clo = bytesU32At(bin, pos);
    const name = bytesU32At(bin, al_wrap((pos + 4n)));
    if (((!(clo === 4294967295n)) && (!(name === 4294967295n)))) {
      return (
        (al_wrap((clo + 16n)) <= clen)
          ? ((name < clen) ? xalValidateBtblBin(bin, al_wrap((pos + 8n)), n, clen) : null)
          : null
      );
    } else {
      const p1 = xalBtblFieldEnd(bin, pos, n, clen, 16n);
      if ((p1 < 0n)) {
        return null;
      } else {
        const p2 = xalBtblFieldEnd(bin, p1, n, clen, 1n);
        return ((p2 >= 0n) ? xalValidateBtblBin(bin, p2, n, clen) : null);
      }
    }
  }
}

/**
 * Accept only CAP_CHECKED masks built from defined capability bits (0..9 = 1023) plus optional verified
 * effect-poly closure bit 16, which is meaningless without a non-zero capability mask. BigInt-safe range
 * guards run first so a forged 64-bit word can never reach `fxand`.
 */
/** @returns {boolean} */
function xalCchkMaskValidP(v) {
  return (
    al_bool((v >= 0n)) &&
    (
      al_bool((v <= 131071n)) &&
      (
        al_bool(((v & 66559n) === v)) &&
        (al_bool(((v & 65536n) === 0n)) || al_bool(((v & 1023n) > 0n)))
      )
    )
  );
}

/**
 * Walk a packed CAP_CHECKED section ([u32 slen, name, u64 cmask]*) rejecting bad framing, a non-zero mask
 * high word, and any mask bit the linker never validated, so a stale or forged .xao2 cannot smuggle one in.
 */
/** @param {string} bin @param {bigint} pos @param {bigint} end @returns {boolean} */
function xalValidateCchkBin(bin, pos, end) {
  if ((pos >= end)) {
    return al_bool((pos === end));
  } else if ((al_wrap((pos + 4n)) > end)) {
    return null;
  } else {
    const slen = bytesU32At(bin, pos);
    if (((slen > 268435456n) || (slen > al_wrap((end - al_wrap((pos + 4n))))))) {
      return null;
    } else {
      const vpos = al_wrap((al_wrap((pos + 4n)) + slen));
      const npos = al_wrap((vpos + 8n));
      if ((npos > end)) {
        return null;
      } else {
        return (
          (bytesU32At(bin, al_wrap((vpos + 4n))) === 0n)
            ? (
              al_truthy(xalCchkMaskValidP(bytesU32At(bin, vpos)))
                ? xalValidateCchkBin(bin, npos, end)
                : null
            )
            : null
        );
      }
    }
  }
}

/** Validate XAO7 magic, section lengths, user_text_end, and alignment, and slice a cached binary into a 25-slot XaoObject. */
/** @param {string} raw */
function xalDecodeXao2(raw) {
  const n = al_len(raw);
  if (((n < 92n) || (!(al_truthy(stringEqAt(raw, 0n, "XAO7")))))) {
    throw new Error("Invalid XAO7 magic or truncated header");
  } else {
    const flags = bytesU32At(raw, 4n);
    const isA64 = al_bool((!((flags & 16n) === 0n)));
    const lId = xalCheckSecLen(bytesU32At(raw, 8n), "obj_id");
    const lIn = xalCheckSecLen(bytesU32At(raw, 12n), "init_sym");
    const lTb = xalCheckSecLen(bytesU32At(raw, 16n), "text");
    const lGb = xalCheckSecLen(bytesU32At(raw, 20n), "gdata");
    const lMb = xalCheckSecLen(bytesU32At(raw, 24n), "mdata");
    const lCb = xalCheckSecLen(bytesU32At(raw, 28n), "cdata");
    const lTd = xalCheckSecLen(bytesU32At(raw, 32n), "text_defs");
    const lGd = xalCheckSecLen(bytesU32At(raw, 36n), "gdata_defs");
    const lMd = xalCheckSecLen(bytesU32At(raw, 40n), "mdata_defs");
    const lCd = xalCheckSecLen(bytesU32At(raw, 44n), "cdata_defs");
    const lTr = xalCheckSecLen(bytesU32At(raw, 48n), "text_rel32");
    const lCr = xalCheckSecLen(bytesU32At(raw, 52n), "cdata_rel64");
    const lRs = xalCheckSecLen(bytesU32At(raw, 56n), "rel_syms");
    const lEx = xalCheckSecLen(bytesU32At(raw, 60n), "exports");
    const lXc = xalCheckSecLen(bytesU32At(raw, 64n), "xclo_defs");
    const lUe = xalCheckSecLen(bytesU32At(raw, 68n), "uexp");
    const lUc = xalCheckSecLen(bytesU32At(raw, 72n), "uchk");
    const lCe = xalCheckSecLen(bytesU32At(raw, 76n), "cexp");
    const lCc = xalCheckSecLen(bytesU32At(raw, 80n), "cchk");
    const lBt = xalCheckSecLen(bytesU32At(raw, 84n), "btbl");
    const uteRaw = bytesU32At(raw, 88n);
    const ute = ((uteRaw === 4294967295n) ? null : uteRaw);
    const p0 = 92n;
    const p1 = al_wrap((p0 + lId));
    const p2 = al_wrap((p1 + lIn));
    const p3 = al_wrap((p2 + lTb));
    const p4 = al_wrap((p3 + lGb));
    const p5 = al_wrap((p4 + lMb));
    const p6 = al_wrap((p5 + lCb));
    const p7 = al_wrap((p6 + lTd));
    const p8 = al_wrap((p7 + lGd));
    const p9 = al_wrap((p8 + lMd));
    const p10 = al_wrap((p9 + lCd));
    const p11 = al_wrap((p10 + lTr));
    const p12 = al_wrap((p11 + lCr));
    const p13 = al_wrap((p12 + lRs));
    const p14 = al_wrap((p13 + lEx));
    const p15 = al_wrap((p14 + lXc));
    const p16 = al_wrap((p15 + lUe));
    const p17 = al_wrap((p16 + lUc));
    const p18 = al_wrap((p17 + lCe));
    const p19 = al_wrap((p18 + lCc));
    const p20 = al_wrap((p19 + lBt));
    if ((!((flags & -32n) === 0n))) {
      throw new Error("Malformed XAO7 flags");
    } else if ((lId === 0n)) {
      throw new Error("Malformed XAO7 empty obj_id");
    } else if ((al_truthy(isA64) && (!((lTb & 3n) === 0n)))) {
      throw new Error("Malformed XAO7 AArch64 .text length (not a multiple of 4)");
    } else if (((!((lTr & 7n) === 0n)) || (!((lCr & 7n) === 0n)))) {
      throw new Error("Malformed XAO7 relocation table length");
    } else if ((!(p20 === n))) {
      throw new Error("Corrupted XAO7 payload length mismatch");
    } else if (((!(ute === null)) &&
      ((ute < 0n) || (ute > lTb) || (al_truthy(isA64) && (!((ute & 3n) === 0n)))))) {
      throw new Error("Malformed XAO7 user_text_end");
    } else if ((!(al_truthy(xalValidateCchkBin(raw, p18, p19))))) {
      throw new Error("Malformed XAO7 cchk section");
    } else if ((!(al_truthy(xalValidateBtblBin(raw, p19, p20, lCb))))) {
      throw new Error("Malformed XAO7 btbl section");
    } else {
      return [[
        xalSliceOpt(raw, p0, p1),
        (((flags & 2n) === 0n) ? null : xalSliceOpt(raw, p1, p2)),
        al_bool((!((flags & 1n) === 0n))),
        xalSliceOpt(raw, p2, p3),
        xalSliceOpt(raw, p3, p4),
        xalSliceOpt(raw, p4, p5),
        xalSliceOpt(raw, p5, p6),
        xalSliceOpt(raw, p6, p7),
        xalSliceOpt(raw, p7, p8),
        xalSliceOpt(raw, p8, p9),
        xalSliceOpt(raw, p9, p10),
        xalSliceOpt(raw, p10, p11),
        xalSliceOpt(raw, p11, p12),
        xalSliceOpt(raw, p12, p13),
        xalSliceOpt(raw, p13, p14),
        xalSliceOpt(raw, p14, p15),
        xalSliceOpt(raw, p15, p16),
        xalSliceOpt(raw, p16, p17),
        xalSliceOpt(raw, p17, p18),
        xalSliceOpt(raw, p18, p19),
        al_bool((!((flags & 4n) === 0n))),
        al_bool((!((flags & 8n) === 0n))),
        isA64,
        xalSliceOpt(raw, p19, p20),
        ute
      ], null];
    }
  }
}

/** Decode an XAO7 binary payload, converting decoder errors into `(values nil err)` instead of raising. */
/** @param {string} raw @caps !try */
function xalDecodeXao2Safe(raw) {
  const r = xaTry(
    (() => {
      const [o, e] = xalDecodeXao2(raw);
      return cons(o, e);
    })
  );
  if (al_eq(al_at(r, 0n), sym("ok"))) {
    return [head(al_at(r, 1n)), tail(al_at(r, 1n))];
  } else {
    return [null, al_str(al_at(r, 1n))];
  }
}

/** Authenticate a cached .xao2 file via HMAC-SHA256 and decode its XAO7 payload. */
/** @param {string} key @param {string} path @caps (!fs-ro !try) */
function xalLoadXao2File(key, path) {
  const raw = xalReadAuthentic(key, path);
  if ((raw === null)) {
    return [null, ("Missing or unauthenticated XAO2 cache file: " + path)];
  } else {
    return xalDecodeXao2Safe(raw);
  }
}

/**
 * XAO1 ASCII Serializer (canonical format matching xa_xao_builder)
 * Unpack length-prefixed external relocation symbol strings into a 2-level 256-way vector.
 */
/** @param {string} bin @param {bigint} pos @param {bigint} n @param {XalStrList} acc @returns {XalStrV256} */
function xalUnpackSymsV256Loop(bin, pos, n, acc) {
  if ((pos >= n)) {
    return xalListToV256(reverse(acc));
  } else {
    const [s, npos] = xalReadStrAt(bin, pos);
    return xalUnpackSymsV256Loop(bin, npos, n, cons(s, acc));
  }
}

/** Build an O(1) 256-way symbol lookup vector from an XAO7 object's rel-syms binary. */
/** @param {string} bin @returns {XalStrV256} */
function xalUnpackSymsV256(bin) {
  return xalUnpackSymsV256Loop(bin, 0n, al_len(bin), null);
}

/**
 * XAO1 name escaping (see xa-xao-esc in src/xa_comp_mod.aln): \\ \s \t \n \r for backslash/space/TAB/LF/CR, \e for "".
 * Map a special byte (backslash, space, tab, LF, CR) to its XAO1 ASCII escape sequence.
 */
/** @param {bigint} c */
function xalEscRep(c) {
  if ((c === 92n)) {
    return "\\\\";
  } else if ((c === 32n)) {
    return "\\s";
  } else if ((c === 9n)) {
    return "\\t";
  } else if ((c === 10n)) {
    return "\\n";
  } else if ((c === 13n)) {
    return "\\r";
  } else {
    return null;
  }
}

/** Tail-recursively escape special characters in a symbol name for XAO1 ASCII serialization. */
/** @param {string} s @param {bigint} i @param {bigint} n @param {bigint} start @param {XalStrList} acc @returns {string} */
function xalEscLoop(s, i, n, start, acc) {
  if ((i >= n)) {
    return bytesConcat(reverse(cons(al_sub(s, start, n), acc)));
  } else {
    const r = xalEscRep(al_at(s, i));
    if ((r === null)) {
      return xalEscLoop(s, al_wrap((i + 1n)), n, start, acc);
    } else {
      return xalEscLoop(s, al_wrap((i + 1n)), n, al_wrap((i + 1n)), cons(r, cons(al_sub(s, start, i), acc)));
    }
  }
}

/** Escape an arbitrary symbol name into a single whitespace-free XAO1 ASCII token (empty -> \e). */
/** @param {string} s @returns {string} */
function xalEsc(s) {
  if ((al_len(s) === 0n)) {
    return "\\e";
  } else {
    return xalEscLoop(s, 0n, al_len(s), 0n, null);
  }
}

/** Reverse of xal-esc on text[a,b): returns the name, or nil when the token holds a malformed escape. */
/** @param {string} s @param {bigint} i @param {bigint} b @param {bigint} start @param {XalStrList} acc */
function xalUnescLoop(s, i, b, start, acc) {
  if ((i >= b)) {
    return bytesConcat(reverse(cons(al_sub(s, start, b), acc)));
  } else if ((!(al_at(s, i) === 92n))) {
    return xalUnescLoop(s, al_wrap((i + 1n)), b, start, acc);
  } else if ((al_wrap((i + 1n)) >= b)) {
    return null;
  } else {
    const c = al_at(s, al_wrap((i + 1n)));
    const rep = ((c === 92n) ? "\\" : ((c === 115n) ? " " : ((c === 116n) ? "\t" : ((c === 110n) ? "\n" : ((c === 114n) ? "\r" : null)))));
    if ((rep === null)) {
      return null;
    } else {
      return xalUnescLoop(s, al_wrap((i + 2n)), b, al_wrap((i + 2n)), cons(rep, cons(al_sub(s, start, i), acc)));
    }
  }
}

/** Unescape an XAO1 symbol token slice (decoding \e to empty string), returning nil on malformed escapes. */
/** @param {string} s @param {bigint} a @param {bigint} b */
function xalUnescSlice(s, a, b) {
  if (((al_wrap((b - a)) === 2n) && (al_at(s, a) === 92n) && (al_at(s, al_wrap((a + 1n))) === 101n))) {
    return "";
  } else {
    return xalUnescLoop(s, a, b, a, null);
  }
}

/** Serialize packed binary section definitions into XAO1 '<TAG> <sym> <off>' lines. */
/** @param {string} tag @param {string} bin @param {bigint} pos @param {bigint} n @param {XalStrList} acc @returns {XalStrList} */
function xalSerDefsLoop(tag, bin, pos, n, acc) {
  if ((pos >= n)) {
    return acc;
  } else {
    const off = xalReadU32At(bin, pos);
    const slen = xalReadU32At(bin, al_wrap((pos + 4n)));
    const s0 = al_wrap((pos + 8n));
    const sym_2 = xalReadSliceAt(bin, s0, slen, "def sym");
    const s1 = al_wrap((s0 + slen));
    const ln = bytesConcat([tag, " ", xalEsc(sym_2), " ", al_str(off), "\n"]);
    return xalSerDefsLoop(tag, bin, s1, n, cons(ln, acc));
  }
}

/** Serialize packed x86-64 relocations into XAO1 '<TAG> <off> <sym>' lines. */
/** @param {string} tag @param {string} bin @param {bigint} pos @param {bigint} n @param {XalStrV256} sv256 @param {XalStrList} acc @returns {XalStrList} */
function xalSerRelsLoop(tag, bin, pos, n, sv256, acc) {
  if ((pos >= n)) {
    return acc;
  } else {
    const off = xalReadU32At(bin, pos);
    const idx = xalReadU32At(bin, al_wrap((pos + 4n)));
    const sym_2 = xalV256Ref(sv256, idx);
    const ln = bytesConcat([tag, " ", al_str(off), " ", xalEsc(sym_2), "\n"]);
    return xalSerRelsLoop(tag, bin, al_wrap((pos + 8n)), n, sv256, cons(ln, acc));
  }
}

/** Read an EXPORT closure/cstring field as either an external symbol name or '@cdata+<off>'. */
/** @param {string} bin @param {bigint} pos */
function xalReadExpFieldStr(bin, pos) {
  const off = xalReadU32At(bin, pos);
  if ((off === 4294967295n)) {
    return xalReadStrAt(bin, al_wrap((pos + 4n)));
  } else {
    return [("@cdata+" + al_str(off)), al_wrap((pos + 4n))];
  }
}

/** Serialize packed binary EXPORT records into XAO1 ASCII lines. */
/** @param {string} bin @param {bigint} pos @param {bigint} n @param {XalStrList} acc @returns {XalStrList} */
function xalSerExportsLoop(bin, pos, n, acc) {
  if ((pos >= n)) {
    return acc;
  } else {
    const [fn, p1] = xalReadStrAt(bin, pos);
    const [clo, p2] = xalReadExpFieldStr(bin, p1);
    const [cstr, p3] = xalReadExpFieldStr(bin, p2);
    const ar = xalU32ToI32(xalReadU32At(bin, p3));
    const ln = bytesConcat(["EXPORT ", xalEsc(fn), " ", xalEsc(clo), " ", xalEsc(cstr), " ", al_str(ar), "\n"]);
    return xalSerExportsLoop(bin, al_wrap((p3 + 4n)), n, cons(ln, acc));
  }
}

/** Serialize packed binary BTBL records into XAO1 'BTBL <clo> <cstr>' lines. */
/** @param {string} bin @param {bigint} pos @param {bigint} n @param {XalStrList} acc @returns {XalStrList} */
function xalSerBtblLoop(bin, pos, n, acc) {
  if ((pos >= n)) {
    return acc;
  } else {
    const [clo, p1] = xalReadExpFieldStr(bin, pos);
    const [cstr, p2] = xalReadExpFieldStr(bin, p1);
    const ln = bytesConcat(["BTBL ", xalEsc(clo), " ", xalEsc(cstr), "\n"]);
    return xalSerBtblLoop(bin, p2, n, cons(ln, acc));
  }
}

/** Serialize packed uniqueness/capability u64 mask tables into XAO1 ASCII lines. */
/** @param {string} tag @param {string} bin @param {bigint} pos @param {bigint} n @param {XalStrList} acc @returns {XalStrList} */
function xalSerUniqLinesLoop(tag, bin, pos, n, acc) {
  if ((pos >= n)) {
    return acc;
  } else {
    const [nm, p1] = xalReadStrAt(bin, pos);
    const um = xalReadU64At(bin, p1);
    const ln = bytesConcat([tag, " ", xalEsc(nm), " ", al_str(um), "\n"]);
    return xalSerUniqLinesLoop(tag, bin, al_wrap((p1 + 8n)), n, cons(ln, acc));
  }
}

/** Map an AArch64 3-bit relocation kind (0..3) to its XAO1 directive name. */
/** @param {bigint} kind @returns {string} */
function xalA64RelTag(kind) {
  switch (kind) {
    case 0n:
    {
      return "TEXT_REL_A64_CALL26";
    }
    case 1n:
    {
      return "TEXT_REL_A64_JUMP26";
    }
    case 2n:
    {
      return "TEXT_REL_A64_ADR21";
    }
    case 3n:
    {
      return "TEXT_REL_A64_ABS64";
    }
    default:
    {
      throw new Error("Invalid AArch64 relocation kind");
    }
  }
}

/** Serialize packed AArch64 relocations (unpacking kind and 29-bit offset) into XAO1 ASCII lines. */
/** @param {string} bin @param {bigint} pos @param {bigint} n @param {XalStrV256} sv256 @param {XalStrList} acc @returns {XalStrList} */
function xalSerA64RelsLoop(bin, pos, n, sv256, acc) {
  if ((pos >= n)) {
    return acc;
  } else {
    const rawOff = xalReadU32At(bin, pos);
    const kind = ((rawOff >> 29n) & 7n);
    const off = (rawOff & 536870911n);
    const idx = xalReadU32At(bin, al_wrap((pos + 4n)));
    const sym_2 = xalV256Ref(sv256, idx);
    const tag = xalA64RelTag(kind);
    const ln = bytesConcat([tag, " ", al_str(off), " ", xalEsc(sym_2), "\n"]);
    return xalSerA64RelsLoop(bin, al_wrap((pos + 8n)), n, sv256, cons(ln, acc));
  }
}

/** Serialize an in-memory XaoObject back into canonical XAO1 ASCII format. */
/** @param {readonly unknown[]} obj @returns {string} */
function xalSerializeXao1(obj) {
  const objId = al_at(obj, 0n);
  const initSym = al_at(obj, 1n);
  const tb = al_at(obj, 3n);
  const gb = al_at(obj, 4n);
  const mb = al_at(obj, 5n);
  const cb = al_at(obj, 6n);
  const td = al_at(obj, 7n);
  const gd = al_at(obj, 8n);
  const md = al_at(obj, 9n);
  const cd = al_at(obj, 10n);
  const tr = al_at(obj, 11n);
  const cr = al_at(obj, 12n);
  const sv = xalUnpackSymsV256(al_at(obj, 13n));
  const ex = al_at(obj, 14n);
  const xc = al_at(obj, 15n);
  const ue = al_at(obj, 16n);
  const uc = al_at(obj, 17n);
  const ce = al_at(obj, 18n);
  const cc = al_at(obj, 19n);
  const ee = al_at(obj, 20n);
  const pi = al_at(obj, 21n);
  const isA64 = al_vec_get_or(obj, 22n, null);
  const bt = ((al_len(obj) > 23n) ? al_at(obj, 23n) : "");
  const ute = ((al_len(obj) > 24n) ? al_at(obj, 24n) : null);
  const a0 = [("XAO1 " + objId + "\n")];
  const a0a = (al_truthy(isA64) ? cons("ARCH aarch64\n", a0) : a0);
  const a1 = cons(("INIT " + (al_truthy(initSym) ? initSym : "NONE") + "\n"), a0a);
  const a2 = cons(("TEXT_LEN " + al_str(al_len(tb)) + "\n"), a1);
  const a3 = cons(("TEXT_HEX " + xalHexEncode(tb) + "\n"), a2);
  const a4 = xalSerDefsLoop("TEXT_DEF", td, 0n, al_len(td), a3);
  const a5 = (
    al_truthy(isA64)
      ? xalSerA64RelsLoop(tr, 0n, al_len(tr), sv, a4)
      : xalSerRelsLoop("TEXT_REL32", tr, 0n, al_len(tr), sv, a4)
  );
  const a6 = cons(("GDATA_LEN " + al_str(al_len(gb)) + "\n"), a5);
  const a7 = cons(("GDATA_HEX " + xalHexEncode(gb) + "\n"), a6);
  const a8 = xalSerDefsLoop("GDATA_DEF", gd, 0n, al_len(gd), a7);
  const a9 = (
    ((al_len(mb) > 0n) || (al_len(md) > 0n))
      ? (() => {
        const __th_1 = a8;
        const __th_2 = cons(("MDATA_LEN " + al_str(al_len(mb)) + "\n"), __th_1);
        const __th_3 = cons(("MDATA_HEX " + xalHexEncode(mb) + "\n"), __th_2);
        return xalSerDefsLoop("MDATA_DEF", md, 0n, al_len(md), __th_3);
      })()
      : a8
  );
  const a10 = cons(("CDATA_LEN " + al_str(al_len(cb)) + "\n"), a9);
  const a11 = cons(("CDATA_HEX " + xalHexEncode(cb) + "\n"), a10);
  const a12 = xalSerDefsLoop("CDATA_DEF", cd, 0n, al_len(cd), a11);
  const a12b = xalSerDefsLoop("CDATA_DEF", xc, 0n, al_len(xc), a12);
  const a13 = xalSerRelsLoop("CDATA_REL64", cr, 0n, al_len(cr), sv, a12b);
  const a14 = xalSerExportsLoop(ex, 0n, al_len(ex), a13);
  const a14b = xalSerBtblLoop(bt, 0n, al_len(bt), a14);
  const a14t = ((ute === null) ? a14b : cons(("USER_TEXT_END " + al_str(ute) + "\n"), a14b));
  const a14u = xalSerUniqLinesLoop("UNIQ_EXPORT", ue, 0n, al_len(ue), a14t);
  const a14c = xalSerUniqLinesLoop("UNIQ_CHECKED", uc, 0n, al_len(uc), a14u);
  const a14ce = xalSerUniqLinesLoop("CAP_EXPORT", ce, 0n, al_len(ce), a14c);
  const a14cc = xalSerUniqLinesLoop("CAP_CHECKED", cc, 0n, al_len(cc), a14ce);
  const a14ee = (al_truthy(ee) ? cons("EFF_ESCAPE 1\n", a14cc) : a14cc);
  const __th_1 = (al_truthy(pi) ? cons("PURE_IND_CALL 1\n", a14ee) : a14ee);
  const __th_2 = cons("END\n", __th_1);
  const __th_3 = reverse(__th_2);
  return bytesConcat(__th_3);
}

/**
 * XAO1 ASCII Parser (zero-line-copy fast path using string-find)
 * Check whether a byte is horizontal/CR line whitespace inside an XAO1 line (space, tab, CR).
 */
/** @param {bigint} c @returns {boolean} */
function xalIsLineWs(c) {
  return (al_bool((c === 32n)) || (al_bool((c === 9n)) || al_bool((c === 13n))));
}

/** Advance past leading horizontal whitespace within an XAO1 line slice. */
/** @param {string} s @param {bigint} i @param {bigint} end @returns {bigint} */
function xalSkipWsL(s, i, end) {
  if (((i < end) && al_truthy(xalIsLineWs(al_at(s, i))))) {
    return xalSkipWsL(s, al_wrap((i + 1n)), end);
  } else {
    return i;
  }
}

/** Retreat past trailing horizontal whitespace within an XAO1 line slice. */
/** @param {string} s @param {bigint} start @param {bigint} i @returns {bigint} */
function xalTrimWsR(s, start, i) {
  if (((i > start) && al_truthy(xalIsLineWs(al_at(s, al_wrap((i - 1n))))))) {
    return xalTrimWsR(s, start, al_wrap((i - 1n)));
  } else {
    return i;
  }
}

/** Scan forward to the next whitespace byte or line end to delimit an XAO1 token. */
/** @param {string} s @param {bigint} i @param {bigint} end @returns {bigint} */
function xalScanNonws(s, i, end) {
  if (((i < end) && (!(al_truthy(xalIsLineWs(al_at(s, i))))))) {
    return xalScanNonws(s, al_wrap((i + 1n)), end);
  } else {
    return i;
  }
}

/** Return the [start, end) bounds of the next whitespace-separated token in an XAO1 line. */
/** @param {string} s @param {bigint} i @param {bigint} end */
function xalNextTok(s, i, end) {
  const t0 = xalSkipWsL(s, i, end);
  if ((t0 >= end)) {
    return [-1n, -1n];
  } else {
    return [t0, xalScanNonws(s, t0, end)];
  }
}

/** Parse '<sym> <offset>' arguments from an XAO1 *_DEF directive. */
/** @param {string} s @param {bigint} p0 @param {bigint} end */
function xalParseDefArgs(s, p0, end) {
  const [a0, a1] = xalNextTok(s, p0, end);
  if ((a0 < 0n)) {
    return [null, 0n, null];
  } else {
    const [b0, b1] = xalNextTok(s, a1, end);
    if ((b0 < 0n)) {
      return [null, 0n, null];
    } else {
      const [c0, _c1] = xalNextTok(s, b1, end);
      if ((c0 >= 0n)) {
        return [null, 0n, null];
      } else {
        const [off, ok] = xalParseIntSlice(s, b0, b1);
        const nm = xalUnescSlice(s, a0, a1);
        if ((al_truthy(ok) && (!(nm === null)))) {
          return [nm, off, true];
        } else {
          return [null, 0n, null];
        }
      }
    }
  }
}

/** Parse '<offset> <sym>' arguments from an XAO1 *_REL* directive. */
/** @param {string} s @param {bigint} p0 @param {bigint} end */
function xalParseRelArgs(s, p0, end) {
  const [a0, a1] = xalNextTok(s, p0, end);
  if ((a0 < 0n)) {
    return [0n, null, null];
  } else {
    const [b0, b1] = xalNextTok(s, a1, end);
    if ((b0 < 0n)) {
      return [0n, null, null];
    } else {
      const [c0, _c1] = xalNextTok(s, b1, end);
      if ((c0 >= 0n)) {
        return [0n, null, null];
      } else {
        const [off, ok] = xalParseIntSlice(s, a0, a1);
        const nm = xalUnescSlice(s, b0, b1);
        if ((al_truthy(ok) && (!(nm === null)))) {
          return [off, nm, true];
        } else {
          return [0n, null, null];
        }
      }
    }
  }
}

/** Parse '<fn> <clo> <cstr> <arity>' arguments from an XAO1 EXPORT directive. */
/** @param {string} s @param {bigint} p0 @param {bigint} end */
function xalParseExpArgs(s, p0, end) {
  const [a0, a1] = xalNextTok(s, p0, end);
  if ((a0 < 0n)) {
    return [null, null];
  } else {
    const [b0, b1] = xalNextTok(s, a1, end);
    if ((b0 < 0n)) {
      return [null, null];
    } else {
      const [c0, c1] = xalNextTok(s, b1, end);
      if ((c0 < 0n)) {
        return [null, null];
      } else {
        const [d0, d1] = xalNextTok(s, c1, end);
        if ((d0 < 0n)) {
          return [null, null];
        } else {
          const [e0, _e1] = xalNextTok(s, d1, end);
          if ((e0 >= 0n)) {
            return [null, null];
          } else {
            const [ar, ok] = xalParseIntSlice(s, d0, d1);
            const n1 = xalUnescSlice(s, a0, a1);
            const n2 = xalUnescSlice(s, b0, b1);
            const n3 = xalUnescSlice(s, c0, c1);
            if ((al_truthy(ok) && (ar >= 0n) && (!(n1 === null)) && (!(n2 === null)) && (!(n3 === null)))) {
              return [[n1, n2, n3, ar], true];
            } else {
              return [null, null];
            }
          }
        }
      }
    }
  }
}

/** Parse '<clo> <cstr>' arguments from an XAO1 BTBL directive. */
/** @param {string} s @param {bigint} p0 @param {bigint} end */
function xalParseBtblArgs(s, p0, end) {
  const [a0, a1] = xalNextTok(s, p0, end);
  if ((a0 < 0n)) {
    return [null, null];
  } else {
    const [b0, b1] = xalNextTok(s, a1, end);
    if ((b0 < 0n)) {
      return [null, null];
    } else {
      const [c0, _c1] = xalNextTok(s, b1, end);
      if ((c0 >= 0n)) {
        return [null, null];
      } else {
        const n1 = xalUnescSlice(s, a0, a1);
        const n2 = xalUnescSlice(s, b0, b1);
        if (((!(n1 === null)) && (!(n2 === null)))) {
          return [cons(n1, n2), true];
        } else {
          return [null, null];
        }
      }
    }
  }
}

/** Validate '@cdata+<off>' and local CDATA_DEF symbol refs in parsed XAO1 EXPORT or BTBL entries against .cdata length. */
/** @param {string} sym_2 @param {XalIntMap} cmap @param {bigint} clen @param {bigint} need @param {string} objId @param {string} tag */
function xalCheckBtblFieldBounds(sym_2, cmap, clen, need, objId, tag) {
  if (((al_len(sym_2) >= 7n) && al_truthy(stringEqAt(sym_2, 0n, "@cdata+")))) {
    const [off, ok] = xalParseIntSlice(sym_2, 7n, al_len(sym_2));
    if ((al_truthy(ok) && (off >= 0n) && (al_wrap((off + need)) <= clen))) {
      return null;
    } else {
      return ("Object " + (objId + (": " + (tag + (" @cdata offset out of range: " + sym_2)))));
    }
  } else {
    const off = cmap.get(sym_2);
    if (((!(off === null)) && ((off < 0n) || (al_wrap((off + need)) > clen)))) {
      return ("Object " + (objId + (": " + (tag + (" local symbol offset out of range: " + sym_2)))));
    } else {
      return null;
    }
  }
}

/** Validate all parsed XAO1 EXPORT entries for in-bounds '@cdata+<off>' and local CDATA_DEF offsets before packing. */
/** @param {XalVecList} exps @param {XalIntMap} cmap @param {bigint} clen @param {string} objId */
function xalCheckExportsBounds(exps, cmap, clen, objId) {
  if ((exps === null)) {
    return null;
  } else {
    const e = head(exps);
    const e1 = xalCheckBtblFieldBounds(al_at(e, 1n), cmap, clen, 16n, objId, "EXPORT");
    if (al_truthy(e1)) {
      return e1;
    } else {
      const e2 = xalCheckBtblFieldBounds(al_at(e, 2n), cmap, clen, 8n, objId, "EXPORT");
      if (al_truthy(e2)) {
        return e2;
      } else {
        return xalCheckExportsBounds(tail(exps), cmap, clen, objId);
      }
    }
  }
}

/** Validate all parsed XAO1 BTBL entries for in-bounds '@cdata+<off>' and local CDATA_DEF offsets before packing. */
/** @param {readonly XalStrPair[]} btbl @param {XalIntMap} cmap @param {bigint} clen @param {string} objId */
function xalCheckBtblBounds(btbl, cmap, clen, objId) {
  if ((btbl === null)) {
    return null;
  } else {
    const e = head(btbl);
    const e1 = xalCheckBtblFieldBounds(head(e), cmap, clen, 16n, objId, "BTBL");
    if (al_truthy(e1)) {
      return e1;
    } else {
      const e2 = xalCheckBtblFieldBounds(tail(e), cmap, clen, 1n, objId, "BTBL");
      if (al_truthy(e2)) {
        return e2;
      } else {
        return xalCheckBtblBounds(tail(btbl), cmap, clen, objId);
      }
    }
  }
}

/** Parse '<name> <u60-mask>' arguments from XAO1 UNIQ_* or CAP_* directives. */
/** @param {string} s @param {bigint} p0 @param {bigint} end */
function xalParseUniqArgs(s, p0, end) {
  const [a0, a1] = xalNextTok(s, p0, end);
  if ((a0 < 0n)) {
    return [null, 0n, null];
  } else {
    const [b0, b1] = xalNextTok(s, a1, end);
    if ((b0 < 0n)) {
      return [null, 0n, null];
    } else {
      const [c0, _c1] = xalNextTok(s, b1, end);
      if ((c0 >= 0n)) {
        return [null, 0n, null];
      } else {
        const [um, ok] = xalParseU60Slice(s, b0, b1);
        const nm = xalUnescSlice(s, a0, a1);
        if ((al_truthy(ok) && (!(nm === null)))) {
          return [nm, um, true];
        } else {
          return [null, 0n, null];
        }
      }
    }
  }
}

/** Parse a strict 0/1 boolean flag argument from EFF_ESCAPE or PURE_IND_CALL directives. */
/** @param {string} s @param {bigint} p0 @param {bigint} end */
function xalParseFlagArg(s, p0, end) {
  const [a0, a1] = xalNextTok(s, p0, end);
  if ((a0 < 0n)) {
    return [null, null];
  } else {
    const [b0, _b1] = xalNextTok(s, a1, end);
    if ((b0 >= 0n)) {
      return [null, null];
    } else {
      const [v, ok] = xalParseIntSlice(s, a0, a1);
      if ((al_truthy(ok) && ((v === 0n) || (v === 1n)))) {
        return [al_bool((v === 1n)), true];
      } else {
        return [null, null];
      }
    }
  }
}

/**
 * Parse state vec (30 slots):
 *  0:obj-id 1:init-sym 2:tlen 3:tb 4:tdefs 5:trels
 *  6:glen 7:gb 8:gdefs 9:mlen 10:mb 11:mdefs
 * 12:clen 13:cb 14:cdefs 15:crels 16:exps 17:uexp-map 18:uchk-map
 * 19:cexp-map 20:cchk-map 21:eff-escape 22:pure-ind-call
 * 23:is-a64 24:saw-a64-rel 25:saw-x64-rel 26:seen-arch
 * 27:btbl 28:user-text-end 29:seen-ute
 * Verify every section definition offset is within [0, sec-len] and below the 29-bit local-reloc limit.
 */
/** @param {readonly XalStrIntPair[]} defs @param {bigint} secLen @param {boolean} disallowEmpty @param {string} kind @param {string} objId */
function xalCheckDefsBounds(defs, secLen, disallowEmpty, kind, objId) {
  if ((defs === null)) {
    return null;
  } else {
    const d = head(defs);
    const sym_2 = head(d);
    const off = tail(d);
    if (((off < 0n) ||
      (off > secLen) ||
      (off >= 536870912n) ||
      (al_truthy(disallowEmpty) && (secLen === 0n)))) {
      return ("Object " + objId + ": " + kind + " " + sym_2 + " offset " + al_str(off) + " out of range");
    } else {
      return xalCheckDefsBounds(tail(defs), secLen, disallowEmpty, kind, objId);
    }
  }
}

/** Verify every parsed XAO1 text/cdata relocation offset lies within the section bounds (preventing 32-bit wraparound). */
/** @param {readonly XalIntStrPair[]} rels @param {bigint} secLen @param {boolean} isA64 @param {boolean} isCdata @param {string} objId */
function xalCheckRelsBounds(rels, secLen, isA64, isCdata, objId) {
  if ((rels === null)) {
    return null;
  } else {
    const r = head(rels);
    const raw = head(r);
    const kind = ((al_truthy(isA64) && (!al_truthy(isCdata))) ? (raw >> 29n) : 0n);
    const off = ((al_truthy(isA64) && (!al_truthy(isCdata))) ? (raw & 536870911n) : raw);
    const need = (al_truthy(isCdata) ? 8n : ((al_truthy(isA64) && (kind === 3n)) ? 8n : 4n));
    const tag = (al_truthy(isCdata) ? "CDATA_REL64" : (al_truthy(isA64) ? "TEXT_REL_A64" : "TEXT_REL32"));
    if (((off < 0n) || (al_wrap((off + need)) > secLen))) {
      return ("Object " + objId + ": " + tag + " offset out of range");
    } else {
      return xalCheckRelsBounds(tail(rels), secLen, isA64, isCdata, objId);
    }
  }
}

/** Validate section sizes, arch/reloc consistency, and def/reloc bounds, then build the packed XaoObject. */
/** @param {readonly unknown[]} st @param {boolean} sawEnd */
function xalXao1Finish(st, sawEnd) {
  const objId = al_at(st, 0n);
  const initSym = al_at(st, 1n);
  const tlen = al_at(st, 2n);
  const tb = al_at(st, 3n);
  const glen = al_at(st, 6n);
  const gb = al_at(st, 7n);
  const mlen = al_at(st, 9n);
  const mb = al_at(st, 10n);
  const clen = al_at(st, 12n);
  const cb = al_at(st, 13n);
  const isA64 = al_at(st, 23n);
  const sawA64Rel = al_at(st, 24n);
  const sawX64Rel = al_at(st, 25n);
  const tdefs = reverse(al_at(st, 4n));
  const trels = reverse(al_at(st, 5n));
  const gdefs = reverse(al_at(st, 8n));
  const mdefs = reverse(al_at(st, 11n));
  const cdefs = reverse(al_at(st, 14n));
  const crels = reverse(al_at(st, 15n));
  const exps = reverse(al_at(st, 16n));
  const btbl = reverse(al_at(st, 27n));
  const ute = al_at(st, 28n);
  const defErr = ((objId === null) ? null : (() => {
    const e1 = xalCheckDefsBounds(tdefs, al_len(tb), null, "TEXT_DEF", objId);
    if (al_truthy(e1)) {
      return e1;
    } else {
      const e2 = xalCheckDefsBounds(gdefs, al_len(gb), true, "GDATA_DEF", objId);
      if (al_truthy(e2)) {
        return e2;
      } else {
        const e3 = xalCheckDefsBounds(mdefs, al_len(mb), true, "MDATA_DEF", objId);
        if (al_truthy(e3)) {
          return e3;
        } else {
          const e4 = xalCheckDefsBounds(cdefs, al_len(cb), true, "CDATA_DEF", objId);
          if (al_truthy(e4)) {
            return e4;
          } else {
            const cmap = (((exps === null) && (btbl === null)) ? new Map() : xalBuildCdataOffMap(cdefs, new Map()));
            const e5 = xalCheckExportsBounds(exps, cmap, al_len(cb), objId);
            if (al_truthy(e5)) {
              return e5;
            } else {
              const e6 = xalCheckBtblBounds(btbl, cmap, al_len(cb), objId);
              if (al_truthy(e6)) {
                return e6;
              } else {
                const e7 = xalCheckRelsBounds(trels, al_len(tb), isA64, null, objId);
                if (al_truthy(e7)) {
                  return e7;
                } else {
                  return xalCheckRelsBounds(crels, al_len(cb), isA64, true, objId);
                }
              }
            }
          }
        }
      }
    }
  })());
  if ((objId === null)) {
    return [null, "Missing XAO1 header"];
  } else if ((sawEnd === null)) {
    return [null, ("Object " + objId + ": missing END directive")];
  } else if (((al_len(tb) > 268435456n) ||
    (al_len(gb) > 268435456n) ||
    (al_len(mb) > 268435456n) ||
    (al_len(cb) > 268435456n))) {
    return [null, ("Object " + objId + ": section exceeds 256 MiB limit")];
  } else if (((tlen >= 0n) && (!(al_len(tb) === tlen)))) {
    return [null, ("Object " + objId + ": TEXT_LEN mismatch")];
  } else if ((al_truthy(isA64) && (!((al_len(tb) & 3n) === 0n)))) {
    return [null, ("Object " + objId + ": malformed AArch64 .text length (not a multiple of 4)")];
  } else if (((!(ute === null)) &&
    ((ute < 0n) || (ute > al_len(tb)) || (al_truthy(isA64) && (!((ute & 3n) === 0n)))))) {
    return [null, ("Object " + objId + ": malformed USER_TEXT_END")];
  } else if ((al_truthy(isA64) && al_truthy(sawX64Rel))) {
    return [null, ("Object " + objId + ": TEXT_REL32 not valid in ARCH aarch64 object")];
  } else if (((!al_truthy(isA64)) && al_truthy(sawA64Rel))) {
    return [null, ("Object " + objId + ": AArch64 text relocations require ARCH aarch64")];
  } else if (((glen >= 0n) && (!(al_len(gb) === glen)))) {
    return [null, ("Object " + objId + ": GDATA_LEN mismatch")];
  } else if (((mlen >= 0n) && (!(al_len(mb) === mlen)))) {
    return [null, ("Object " + objId + ": MDATA_LEN mismatch")];
  } else if (((clen >= 0n) && (!(al_len(cb) === clen)))) {
    return [null, ("Object " + objId + ": CDATA_LEN mismatch")];
  } else if (al_truthy(defErr)) {
    return [null, defErr];
  } else {
    const obj0 = xalBuildObjFull(objId, initSym, null, tb, tdefs, trels, gb, gdefs, mb, mdefs, cb, cdefs, crels, exps, isA64, btbl, ute);
    const obj1 = mapPut(mapPut(mapPut(mapPut(mapPut(mapPut(obj0, 16n, xalPackU64Map(al_at(st, 17n))), 17n, xalPackU64Map(al_at(st, 18n))), 18n, xalPackU64Map(al_at(st, 19n))), 19n, xalPackU64Map(al_at(st, 20n))), 20n, al_at(st, 21n)), 21n, al_at(st, 22n));
    return [obj1, null];
  }
}

/** Check that a parsed XAO1 *_LEN value succeeded and lies within [0, 256 MiB]. */
/** @param {bigint} v @param {boolean} ok @returns {boolean} */
function xalXao1SecLenOk(v, ok) {
  return (al_truthy(ok) ? (al_bool((v >= 0n)) && al_bool((v <= 268435456n))) : null);
}

/** Parse and alignment-check an AArch64 relocation line, packing (kind<<29 | off) into parse state. */
/** @param {string} text @param {bigint} r0 @param {bigint} l1 @param {bigint} lineno @param {readonly unknown[]} st @param {bigint} kind @param {string} tag */
function xalParseA64RelLine(text, r0, l1, lineno, st, kind, tag) {
  const [off, sym_2, ok] = xalParseRelArgs(text, r0, l1);
  if ((al_truthy(ok) && (off >= 0n) && (off < 536870912n) && ((kind === 3n) || ((off & 3n) === 0n)))) {
    const packed = (al_wrap((kind << 29n)) | off);
    const st1 = mapPut(st, 5n, cons(cons(packed, sym_2), al_at(st, 5n)));
    return [mapPut(st1, 24n, true), null, null];
  } else {
    return [null, null, ("Line " + al_str(lineno) + ": malformed " + tag)];
  }
}

/** Dispatch and parse a single non-empty XAO1 directive line into the 30-slot parser state vector. */
/** @param {string} text @param {bigint} l0 @param {bigint} l1 @param {bigint} lineno @param {readonly unknown[]} st */
function xalXao1Line(text, l0, l1, lineno, st) {
  const [k0, k1] = xalNextTok(text, l0, l1);
  const tag = al_sub(text, k0, k1);
  const r0 = xalSkipWsL(text, k1, l1);
  if (al_equal(tag, "TEXT_REL32")) {
    const [off, sym_2, ok] = xalParseRelArgs(text, r0, l1);
    if ((al_truthy(ok) && (off >= 0n) && (off <= 268435456n))) {
      return [mapPut(mapPut(st, 5n, cons(cons(off, sym_2), al_at(st, 5n))), 25n, true), null, null];
    } else {
      return [null, null, ("Line " + al_str(lineno) + ": malformed TEXT_REL32")];
    }
  } else if (al_equal(tag, "TEXT_REL_A64_CALL26")) {
    return xalParseA64RelLine(text, r0, l1, lineno, st, 0n, tag);
  } else if (al_equal(tag, "TEXT_REL_A64_JUMP26")) {
    return xalParseA64RelLine(text, r0, l1, lineno, st, 1n, tag);
  } else if (al_equal(tag, "TEXT_REL_A64_ADR21")) {
    return xalParseA64RelLine(text, r0, l1, lineno, st, 2n, tag);
  } else if (al_equal(tag, "TEXT_REL_A64_ABS64")) {
    return xalParseA64RelLine(text, r0, l1, lineno, st, 3n, tag);
  } else if (al_equal(tag, "ARCH")) {
    if (al_truthy(al_at(st, 26n))) {
      return [null, null, ("Line " + al_str(lineno) + ": Duplicate ARCH directive in XAO1")];
    } else {
      const [a0, a1] = xalNextTok(text, r0, l1);
      if ((a0 < 0n)) {
        return [null, null, ("Line " + al_str(lineno) + ": missing ARCH value")];
      } else {
        const [b0, _b1] = xalNextTok(text, a1, l1);
        if ((b0 >= 0n)) {
          return [null, null, ("Line " + al_str(lineno) + ": malformed ARCH")];
        } else {
          const arch = al_sub(text, a0, a1);
          const st1 = mapPut(st, 26n, true);
          if (al_equal(arch, "aarch64")) {
            return [mapPut(st1, 23n, true), null, null];
          } else if (al_equal(arch, "x86_64")) {
            return [mapPut(st1, 23n, null), null, null];
          } else {
            return [null, null, ("Line " + al_str(lineno) + ": unknown ARCH " + arch)];
          }
        }
      }
    }
  } else if (al_equal(tag, "TEXT_DEF")) {
    const [sym_2, off, ok] = xalParseDefArgs(text, r0, l1);
    if (al_truthy(ok)) {
      return [mapPut(st, 4n, cons(cons(sym_2, off), al_at(st, 4n))), null, null];
    } else {
      return [null, null, ("Line " + al_str(lineno) + ": malformed TEXT_DEF")];
    }
  } else if (al_equal(tag, "CDATA_DEF")) {
    const [sym_2, off, ok] = xalParseDefArgs(text, r0, l1);
    if (al_truthy(ok)) {
      return [mapPut(st, 14n, cons(cons(sym_2, off), al_at(st, 14n))), null, null];
    } else {
      return [null, null, ("Line " + al_str(lineno) + ": malformed CDATA_DEF")];
    }
  } else if (al_equal(tag, "CDATA_REL64")) {
    const [off, sym_2, ok] = xalParseRelArgs(text, r0, l1);
    if ((al_truthy(ok) && (off >= 0n) && (off <= 268435456n))) {
      return [mapPut(st, 15n, cons(cons(off, sym_2), al_at(st, 15n))), null, null];
    } else {
      return [null, null, ("Line " + al_str(lineno) + ": malformed CDATA_REL64")];
    }
  } else if (al_equal(tag, "GDATA_DEF")) {
    const [sym_2, off, ok] = xalParseDefArgs(text, r0, l1);
    if (al_truthy(ok)) {
      return [mapPut(st, 8n, cons(cons(sym_2, off), al_at(st, 8n))), null, null];
    } else {
      return [null, null, ("Line " + al_str(lineno) + ": malformed GDATA_DEF")];
    }
  } else if (al_equal(tag, "MDATA_DEF")) {
    const [sym_2, off, ok] = xalParseDefArgs(text, r0, l1);
    if (al_truthy(ok)) {
      return [mapPut(st, 11n, cons(cons(sym_2, off), al_at(st, 11n))), null, null];
    } else {
      return [null, null, ("Line " + al_str(lineno) + ": malformed MDATA_DEF")];
    }
  } else if (al_equal(tag, "EXPORT")) {
    const [exp, ok] = xalParseExpArgs(text, r0, l1);
    if (al_truthy(ok)) {
      return [mapPut(st, 16n, cons(exp, al_at(st, 16n))), null, null];
    } else {
      return [null, null, ("Line " + al_str(lineno) + ": malformed EXPORT")];
    }
  } else if (al_equal(tag, "BTBL")) {
    const [bt, ok] = xalParseBtblArgs(text, r0, l1);
    if (al_truthy(ok)) {
      return [mapPut(st, 27n, cons(bt, al_at(st, 27n))), null, null];
    } else {
      return [null, null, ("Line " + al_str(lineno) + ": malformed BTBL")];
    }
  } else if (al_equal(tag, "USER_TEXT_END")) {
    if (al_truthy(al_at(st, 29n))) {
      return [null, null, ("Line " + al_str(lineno) + ": Duplicate USER_TEXT_END directive in XAO1")];
    } else {
      const [a0, a1] = xalNextTok(text, r0, l1);
      if ((a0 < 0n)) {
        return [null, null, ("Line " + al_str(lineno) + ": missing USER_TEXT_END value")];
      } else {
        const [b0, _b1] = xalNextTok(text, a1, l1);
        if ((b0 >= 0n)) {
          return [null, null, ("Line " + al_str(lineno) + ": malformed USER_TEXT_END")];
        } else {
          const [v, ok] = xalParseIntSlice(text, a0, a1);
          if (al_truthy(xalXao1SecLenOk(v, ok))) {
            return [mapPut(mapPut(st, 28n, v), 29n, true), null, null];
          } else {
            return [null, null, ("Line " + al_str(lineno) + ": bad USER_TEXT_END")];
          }
        }
      }
    }
  } else if (al_equal(tag, "UNIQ_EXPORT")) {
    const [nm, um, ok] = xalParseUniqArgs(text, r0, l1);
    if (al_truthy(ok)) {
      return [((um > 0n) ? mapPut(st, 17n, mapPut(al_at(st, 17n), stringDowncase(nm), um)) : st), null, null];
    } else {
      return [null, null, ("Line " + al_str(lineno) + ": malformed UNIQ_EXPORT")];
    }
  } else if (al_equal(tag, "UNIQ_CHECKED")) {
    const [nm, um, ok] = xalParseUniqArgs(text, r0, l1);
    if (al_truthy(ok)) {
      return [mapPut(st, 18n, mapPut(al_at(st, 18n), stringDowncase(nm), um)), null, null];
    } else {
      return [null, null, ("Line " + al_str(lineno) + ": malformed UNIQ_CHECKED")];
    }
  } else if (al_equal(tag, "CAP_EXPORT")) {
    const [nm, cm, ok] = xalParseUniqArgs(text, r0, l1);
    if (al_truthy(ok)) {
      return [((cm > 0n) ? mapPut(st, 19n, mapPut(al_at(st, 19n), stringDowncase(nm), cm)) : st), null, null];
    } else {
      return [null, null, ("Line " + al_str(lineno) + ": malformed CAP_EXPORT")];
    }
  } else if (al_equal(tag, "CAP_CHECKED")) {
    const [nm, cm, ok] = xalParseUniqArgs(text, r0, l1);
    if ((al_truthy(ok) && al_truthy(xalCchkMaskValidP(cm)))) {
      return [mapPut(st, 20n, mapPut(al_at(st, 20n), stringDowncase(nm), cm)), null, null];
    } else {
      return [null, null, ("Line " + al_str(lineno) + ": malformed CAP_CHECKED")];
    }
  } else if (al_equal(tag, "EFF_ESCAPE")) {
    const [flg, ok] = xalParseFlagArg(text, r0, l1);
    if (al_truthy(ok)) {
      return [mapPut(st, 21n, flg), null, null];
    } else {
      return [null, null, ("Line " + al_str(lineno) + ": malformed EFF_ESCAPE")];
    }
  } else if (al_equal(tag, "PURE_IND_CALL")) {
    const [flg, ok] = xalParseFlagArg(text, r0, l1);
    if (al_truthy(ok)) {
      return [mapPut(st, 22n, flg), null, null];
    } else {
      return [null, null, ("Line " + al_str(lineno) + ": malformed PURE_IND_CALL")];
    }
  } else if (al_equal(tag, "END")) {
    return [st, true, null];
  } else if (al_equal(tag, "XAO1")) {
    if ((!(al_at(st, 0n) === null))) {
      return [null, null, ("Line " + al_str(lineno) + ": Duplicate XAO1 directive")];
    } else if ((r0 >= l1)) {
      return [null, null, ("Line " + al_str(lineno) + ": XAO1 missing obj_id")];
    } else {
      return [mapPut(st, 0n, al_sub(text, r0, l1)), null, null];
    }
  } else if (al_equal(tag, "INIT")) {
    const v = ((r0 >= l1) ? "" : al_sub(text, r0, l1));
    return [mapPut(st, 1n, ((al_equal(v, "") || al_equal(v, "NONE")) ? null : v)), null, null];
  } else if (al_equal(tag, "TEXT_LEN")) {
    const [v, ok] = xalParseIntSlice(text, r0, l1);
    if (al_truthy(xalXao1SecLenOk(v, ok))) {
      return [mapPut(st, 2n, v), null, null];
    } else {
      return [null, null, ("Line " + al_str(lineno) + ": bad TEXT_LEN")];
    }
  } else if (al_equal(tag, "TEXT_HEX")) {
    if ((al_wrap((l1 - r0)) > 536870912n)) {
      return [null, null, ("Line " + al_str(lineno) + ": TEXT_HEX exceeds 256 MiB limit")];
    } else {
      const [b, err] = xalHexDecode(text, r0, l1);
      if (al_truthy(err)) {
        return [null, null, ("Line " + al_str(lineno) + ": " + err)];
      } else {
        return [mapPut(st, 3n, b), null, null];
      }
    }
  } else if (al_equal(tag, "GDATA_LEN")) {
    const [v, ok] = xalParseIntSlice(text, r0, l1);
    if (al_truthy(xalXao1SecLenOk(v, ok))) {
      return [mapPut(st, 6n, v), null, null];
    } else {
      return [null, null, ("Line " + al_str(lineno) + ": bad GDATA_LEN")];
    }
  } else if (al_equal(tag, "GDATA_HEX")) {
    if ((al_wrap((l1 - r0)) > 536870912n)) {
      return [null, null, ("Line " + al_str(lineno) + ": GDATA_HEX exceeds 256 MiB limit")];
    } else {
      const [b, err] = xalHexDecode(text, r0, l1);
      if (al_truthy(err)) {
        return [null, null, ("Line " + al_str(lineno) + ": " + err)];
      } else {
        return [mapPut(st, 7n, b), null, null];
      }
    }
  } else if (al_equal(tag, "MDATA_LEN")) {
    const [v, ok] = xalParseIntSlice(text, r0, l1);
    if (al_truthy(xalXao1SecLenOk(v, ok))) {
      return [mapPut(st, 9n, v), null, null];
    } else {
      return [null, null, ("Line " + al_str(lineno) + ": bad MDATA_LEN")];
    }
  } else if (al_equal(tag, "MDATA_HEX")) {
    if ((al_wrap((l1 - r0)) > 536870912n)) {
      return [null, null, ("Line " + al_str(lineno) + ": MDATA_HEX exceeds 256 MiB limit")];
    } else {
      const [b, err] = xalHexDecode(text, r0, l1);
      if (al_truthy(err)) {
        return [null, null, ("Line " + al_str(lineno) + ": " + err)];
      } else {
        return [mapPut(st, 10n, b), null, null];
      }
    }
  } else if (al_equal(tag, "CDATA_LEN")) {
    const [v, ok] = xalParseIntSlice(text, r0, l1);
    if (al_truthy(xalXao1SecLenOk(v, ok))) {
      return [mapPut(st, 12n, v), null, null];
    } else {
      return [null, null, ("Line " + al_str(lineno) + ": bad CDATA_LEN")];
    }
  } else if (al_equal(tag, "CDATA_HEX")) {
    if ((al_wrap((l1 - r0)) > 536870912n)) {
      return [null, null, ("Line " + al_str(lineno) + ": CDATA_HEX exceeds 256 MiB limit")];
    } else {
      const [b, err] = xalHexDecode(text, r0, l1);
      if (al_truthy(err)) {
        return [null, null, ("Line " + al_str(lineno) + ": " + err)];
      } else {
        return [mapPut(st, 13n, b), null, null];
      }
    }
  } else {
    return [null, null, ("Line " + al_str(lineno) + ": unknown XAO1 directive " + tag)];
  }
}

/** Stream through XAO1 text line by line without copying lines until END or EOF. */
/** @param {string} text @param {bigint} pos @param {bigint} n @param {bigint} lineno @param {readonly unknown[]} st */
function xalParseXao1Loop(text, pos, n, lineno, st) {
  if ((pos >= n)) {
    return xalXao1Finish(st, null);
  } else {
    const nl = bytesFindByte(text, pos, 10n);
    const rawEnd = ((nl < 0n) ? n : nl);
    const nxt = ((nl < 0n) ? n : al_wrap((nl + 1n)));
    const l0 = xalSkipWsL(text, pos, rawEnd);
    const l1 = xalTrimWsR(text, l0, rawEnd);
    if ((l0 >= l1)) {
      return xalParseXao1Loop(text, nxt, n, al_wrap((lineno + 1n)), st);
    } else {
      const [st2, done, err] = xalXao1Line(text, l0, l1, lineno, st);
      if (al_truthy(err)) {
        return [null, err];
      } else if (al_truthy(done)) {
        return xalXao1Finish(st2, true);
      } else {
        return xalParseXao1Loop(text, nxt, n, al_wrap((lineno + 1n)), st2);
      }
    }
  }
}

/** Parse XAO1 ASCII compiler output inside a temporary arena into a packed XaoObject. */
/** @param {string} text */
function xalParseXao1(text) {
  const r = (() => {
    const [obj, err] = xalParseXao1Loop(text, 0n, al_len(text), 1n, [
    null,
    null,
    -1n,
    "",
    null,
    null,
    -1n,
    "",
    null,
    -1n,
    "",
    null,
    -1n,
    "",
    null,
    null,
    null,
    new Map(),
    new Map(),
    new Map(),
    new Map(),
    null,
    null,
    null,
    null,
    null,
    null,
    null,
    null,
    null
  ]);
    return [obj, err];
  })();
  return [al_at(r, 0n), al_at(r, 1n)];
}

/** Check whether a byte is Lisp whitespace recognized by the signature scanner (matches parse-lisp). */
/** @param {bigint} c @returns {boolean} */
function xalIsLispWs(c) {
  return (
    al_bool((c === 32n)) ||
    (al_bool((c === 10n)) || (al_bool((c === 9n)) || al_bool((c === 13n))))
  );
}

/** Check whether a byte delimits a Lisp atom token in the signature scanner. */
/** @param {bigint} c @returns {boolean} */
function xalIsLispDelim(c) {
  return al_or(
    xalIsLispWs(c),
    () => (
      al_bool((c === 40n)) ||
      (
        al_bool((c === 41n)) ||
        (
          al_bool((c === 34n)) ||
          (
            al_bool((c === 39n)) ||
            (al_bool((c === 59n)) || (al_bool((c === 44n)) || al_bool((c === 96n))))
          )
        )
      )
    )
  );
}

/** Skip a double-quoted Lisp string literal while respecting backslash escapes. */
/** @param {string} s @param {bigint} i @param {bigint} n @returns {bigint} */
function xalSkipLispStr(s, i, n) {
  if ((i >= n)) {
    return n;
  } else {
    const c = al_at(s, i);
    if ((c === 34n)) {
      return al_wrap((i + 1n));
    } else if ((c === 92n)) {
      return xalSkipLispStr(s, al_wrap((i + 2n)), n);
    } else {
      return xalSkipLispStr(s, al_wrap((i + 1n)), n);
    }
  }
}

/**
 * |...| symbol token (only at a token start, like the compiler's reader): runs to the matching unescaped `|`
 * (backslash escapes the next byte); an unterminated one runs to the end of the text.
 */
/** @param {string} s @param {bigint} i @param {bigint} n @returns {bigint} */
function xalSkipBarSym(s, i, n) {
  if ((i >= n)) {
    return n;
  } else {
    const c = al_at(s, i);
    if ((c === 124n)) {
      return al_wrap((i + 1n));
    } else if ((c === 92n)) {
      return xalSkipBarSym(s, al_wrap((i + 2n)), n);
    } else {
      return xalSkipBarSym(s, al_wrap((i + 1n)), n);
    }
  }
}

/**
 * Symbol name of a |...| token, decoded by the compiler's own reader (case folding and escapes included).
 * An unreadable token (unterminated) keeps its raw text.
 */
/** @param {string} raw @returns {string} */
function xalBarName(raw) {
  const r = tryParseLisp(raw);
  if ((al_eq(al_at(r, 0n), sym("ok")) && pairp(al_at(r, 1n)) && symbolp(head(al_at(r, 1n))))) {
    return al_str(head(al_at(r, 1n)));
  } else {
    return raw;
  }
}

/** Scan to the end of a Lisp atom and track whether any uppercase ASCII letter requires downcasing. */
/** @param {string} s @param {bigint} i @param {bigint} n @param {boolean} hasUp */
function xalScanLispAtom(s, i, n, hasUp) {
  if ((i >= n)) {
    return [i, hasUp];
  } else {
    const c = al_at(s, i);
    if (al_truthy(xalIsLispDelim(c))) {
      return [i, hasUp];
    } else {
      return xalScanLispAtom(s, al_wrap((i + 1n)), n, (al_truthy(hasUp) ? hasUp : (al_bool((c >= 65n)) && al_bool((c <= 90n)))));
    }
  }
}

/** Map a capability name string (io, fs-ro, fs-rw, fs, net, exec, actors, jit, try, dyn, ffi) to its bitmask. */
/** @param {string} c @returns {bigint} */
function xalCapNameMask(c) {
  if (al_equal(c, "io")) {
    return 1n;
  } else if (al_equal(c, "fs-ro")) {
    return 2n;
  } else if (al_equal(c, "fs-rw")) {
    return 4n;
  } else if (al_equal(c, "fs")) {
    return 6n;
  } else if (al_equal(c, "net")) {
    return 8n;
  } else if (al_equal(c, "exec")) {
    return 16n;
  } else if (al_equal(c, "actors")) {
    return 32n;
  } else if (al_equal(c, "jit")) {
    return 64n;
  } else if (al_equal(c, "try")) {
    return 128n;
  } else if (al_equal(c, "dyn")) {
    return 256n;
  } else if (al_equal(c, "ffi")) {
    return 512n;
  } else {
    return 0n;
  }
}

/** Convert a '!cap' token into its capability bitmask, or 0 if not a capability annotation. */
/** @param {string} tok @returns {bigint} */
function xalCapTokMask(tok) {
  const n = al_len(tok);
  if (((n >= 2n) && (al_at(tok, 0n) === 33n))) {
    return xalCapNameMask(al_sub(tok, 1n, n));
  } else {
    return 0n;
  }
}

/** Store a positive uniqueness/capability bitmask for name, deleting any stale zero entry. */
/** @param {XalIntMap} mp @param {string} nm @param {bigint} mask @returns {XalIntMap} */
function xalPutNonzeroMask(mp, nm, mask) {
  if ((mask > 0n)) {
    return mapPut(mp, nm, mask);
  } else if (mp.has(nm)) {
    return mapDel(mp, nm);
  } else {
    return mp;
  }
}

/** Record a top-level public or private defun signature and its uniqueness/capability masks. */
/** @param {readonly unknown[]} meta @param {bigint} umask @param {bigint} cmask @param {XalIntMap} defuns @param {XalIntMap} ldefuns @param {readonly XalStrIntPair[]} topOrd @param {readonly unknown[]} mst */
function xalRecDefun(meta, umask, cmask, defuns, ldefuns, topOrd, mst) {
  const kind = al_at(meta, 0n);
  const name = al_at(meta, 1n);
  const pc = al_at(meta, 2n);
  if ((kind === 1n)) {
    const uq1 = xalPutNonzeroMask(al_at(mst, 9n), name, umask);
    const cp1 = xalPutNonzeroMask(al_at(mst, 11n), name, cmask);
    return [mapPut(defuns, name, pc), ldefuns, cons(cons(name, pc), topOrd), mapPut(mapPut(mst, 9n, uq1), 11n, cp1)];
  } else {
    return [defuns, mapPut(ldefuns, name, pc), topOrd, mst];
  }
}

/** Qualify module-local definitions as '<mod>/<name>' and promote exported defs to public signatures. */
/** @param {string} curMod @param {XalStrSet} mexp @param {XalVecList} mdefs @param {XalIntMap} defuns @param {XalIntMap} ldefuns @param {readonly XalStrIntPair[]} topOrd @param {XalIntMap} uniqs @param {XalIntMap} caps */
function xalFinalizeModDefsLoop(curMod, mexp, mdefs, defuns, ldefuns, topOrd, uniqs, caps) {
  if ((mdefs === null)) {
    return [defuns, ldefuns, topOrd, uniqs, caps];
  } else {
    const ent = head(mdefs);
    const kind = al_at(ent, 0n);
    const raw = al_at(ent, 1n);
    const ar = al_at(ent, 2n);
    const umask = al_at(ent, 3n);
    const cmask = al_at(ent, 4n);
    const mangled = (curMod + "/" + raw);
    const isExp = (al_bool(mexp.has(raw)) || (al_bool(mexp.has("*")) || al_bool(mexp.has(":all"))));
    if (((kind === 1n) && al_truthy(isExp))) {
      return xalFinalizeModDefsLoop(curMod, mexp, tail(mdefs), mapPut(defuns, mangled, ar), ldefuns, cons(cons(mangled, ar), topOrd), xalPutNonzeroMask(uniqs, mangled, umask), xalPutNonzeroMask(caps, mangled, cmask));
    } else {
      return xalFinalizeModDefsLoop(curMod, mexp, tail(mdefs), defuns, mapPut(ldefuns, mangled, ar), topOrd, uniqs, caps);
    }
  }
}

/** Build a set of raw unqualified function names defined inside the current (module ...) block. */
/** @param {XalVecList} mdefs @param {XalUniqStrSet} acc @returns {XalUniqStrSet} */
function xalMdefsRawMap(mdefs, acc) {
  if ((mdefs === null)) {
    return acc;
  } else {
    return xalMdefsRawMap(tail(mdefs), mapPut(acc, al_at(head(mdefs), 1n), true));
  }
}

/** Propagate unresolved module-body symbol references to top-level refs after excluding module-local defs. */
/** @param {XalStrList} ks @param {XalStrSet} mraw @param {XalStrSet} tr @returns {XalStrSet} */
function xalFlushModRefsLoop(ks, mraw, tr) {
  if ((ks === null)) {
    return tr;
  } else {
    const k = head(ks);
    return xalFlushModRefsLoop(tail(ks), mraw, (mraw.has(k) ? tr : mapPut(tr, k, true)));
  }
}

/** Flush deferred symbol references recorded inside a closed (module ...) block into unit-level references. */
/** @param {readonly unknown[]} mst @returns {XalStrSet} */
function xalFlushModRefs(mst) {
  const mrefs = al_at(mst, 13n);
  if ((al_len(mrefs) === 0n)) {
    return al_at(mst, 12n);
  } else {
    return xalFlushModRefsLoop(mapKeys(mrefs), xalMdefsRawMap(al_at(mst, 2n), new Map()), al_at(mst, 12n));
  }
}

/** Record a parsed defun signature either at file scope or inside the active (module ...) accumulator. */
/** @param {bigint} kind @param {string} name @param {bigint} pc @param {bigint} umask @param {bigint} cmask @param {readonly unknown[]} mst @param {XalIntMap} defuns @param {XalIntMap} ldefuns @param {readonly XalStrIntPair[]} topOrd */
function xalRecFormDef(kind, name, pc, umask, cmask, mst, defuns, ldefuns, topOrd) {
  const curMod = al_at(mst, 0n);
  const mst0 = mapPut(mapPut(mapPut(mst, 7n, 0n), 8n, 0n), 10n, 0n);
  if ((al_len(curMod) === 0n)) {
    return xalRecDefun([kind, name, pc], umask, cmask, defuns, ldefuns, topOrd, mst0);
  } else {
    const nm2 = mapPut(mapPut(mst0, 2n, cons([kind, name, pc, umask, cmask], al_at(mst0, 2n))), 3n, mapPut(al_at(mst0, 3n), name, true));
    return [defuns, ldefuns, topOrd, nm2];
  }
}

/** Append a length-prefixed token to the structural declaration fingerprint stream for cache invalidation. */
/** @param {readonly unknown[]} mst @param {string} tok @returns {readonly unknown[]} */
function xalPushDeclTok(mst, tok) {
  const acc = al_at(mst, 6n);
  return mapPut(mst, 6n, cons(tok, cons(bytesU32(al_len(tok)), acc)));
}

/** Append sorted '<pfx><name>:<mask>' tokens into the declaration hash stream so mask changes invalidate caches. */
/** @param {string} pfx @param {XalStrList} keys @param {XalIntMap} mp @param {XalStrList} acc @returns {XalStrList} */
function xalPushMaskDeclsLoop(pfx, keys, mp, acc) {
  if ((keys === null)) {
    return acc;
  } else {
    const k = head(keys);
    const tok = (pfx + k + ":" + al_str(al_map_get_or(mp, k, 0n)));
    return xalPushMaskDeclsLoop(pfx, tail(keys), mp, cons(tok, cons(bytesU32(al_len(tok)), acc)));
  }
}

/** Mark the start of a structural top-level declaration (macro/struct/data/import/export) in the fingerprint stream. */
/** @param {readonly unknown[]} mst @param {string} kind @returns {readonly unknown[]} */
function xalDeclStart(mst, kind) {
  const curMod = al_at(mst, 0n);
  return xalPushDeclTok(xalPushDeclTok(mst, ("@" + curMod)), ("(" + kind));
}

/** Append sorted uniqueness and capability mask tokens to the declaration stream and return its SHA-256 hash. */
/** @param {XalIntMap} u2 @param {XalIntMap} c2 @param {readonly unknown[]} mst @returns {string} */
function xalFinishScanDecls(u2, c2, mst) {
  const ukeys = mapKeys(u2);
  const drev1 = (
    (ukeys === null)
      ? al_at(mst, 6n)
      : xalPushMaskDeclsLoop("!u:", xalSortStrList(ukeys), u2, al_at(mst, 6n))
  );
  const ckeys = mapKeys(c2);
  const drev2 = ((ckeys === null) ? drev1 : xalPushMaskDeclsLoop("!c:", xalSortStrList(ckeys), c2, drev1));
  if ((drev2 === null)) {
    return "";
  } else {
    return xalHash16(bytesConcat(reverse(drev2)));
  }
}

/** Check whether the signature scanner state is currently inspecting a defun's return-type or capability header. */
/** @param {bigint} hst @returns {boolean} */
function xalScanInHdrP(hst) {
  return (
    al_bool((hst === 9n)) ||
    (
      al_bool((hst === 10n)) ||
      (
        al_bool((hst === 12n)) ||
        (al_bool((hst === 13n)) || (al_bool((hst === 14n)) || al_bool((hst === 17n))))
      )
    )
  );
}

/** Single-pass tail-recursive Lisp scanner collecting defun arities, module exports, imports, refs, decl hashes, and !unique/cap masks. */
/** @param {string} s @param {bigint} i @param {bigint} n @param {bigint} depth @param {boolean} tq @param {bigint} hst @param {bigint} hkind @param {string} hname @param {bigint} pc @param {XalIntMap} defuns @param {XalIntMap} ldefuns @param {readonly XalStrIntPair[]} topOrd @param {XalUniqStrSet} refs @param {readonly unknown[]} mst @returns {readonly unknown[]} */
function xalScanLoop(s, i, n, depth, tq, hst, hkind, hname, pc, defuns, ldefuns, topOrd, refs, mst) {
  const curMod = al_at(mst, 0n);
  const inMod = al_bool((!(al_len(curMod) === 0n)));
  const bdepth = (al_truthy(inMod) ? 1n : 0n);
  if ((i >= n)) {
    if (al_truthy(inMod)) {
      const [d2, ld2, to2, u2, c2] = xalFinalizeModDefsLoop(curMod, al_at(mst, 1n), reverse(al_at(mst, 2n)), defuns, ldefuns, topOrd, al_at(mst, 9n), al_at(mst, 11n));
      const dh16 = xalFinishScanDecls(u2, c2, mst);
      const tr2 = xalFlushModRefs(mst);
      return [d2, ld2, reverse(to2), refs, al_at(mst, 4n), al_at(mst, 5n), al_at(mst, 3n), dh16, u2, c2, tr2];
    } else {
      const u2 = al_at(mst, 9n);
      const c2 = al_at(mst, 11n);
      const dh16 = xalFinishScanDecls(u2, c2, mst);
      return [
        defuns,
        ldefuns,
        reverse(topOrd),
        refs,
        al_at(mst, 4n),
        al_at(mst, 5n),
        al_at(mst, 3n),
        dh16,
        u2,
        c2,
        al_at(mst, 12n)
      ];
    }
  } else {
    const c = al_at(s, i);
    if (((c === 32n) || (c === 10n) || (c === 9n) || (c === 13n))) {
      return xalScanLoop(s, bytesSkipWs(s, al_wrap((i + 1n))), n, depth, tq, hst, hkind, hname, pc, defuns, ldefuns, topOrd, refs, mst);
    } else if ((c === 59n)) {
      const nl = bytesFindByte(s, al_wrap((i + 1n)), 10n);
      const ni = ((nl < 0n) ? n : al_wrap((nl + 1n)));
      return xalScanLoop(s, ni, n, depth, tq, hst, hkind, hname, pc, defuns, ldefuns, topOrd, refs, mst);
    } else if ((c === 34n)) {
      const ni = xalSkipLispStr(s, al_wrap((i + 1n)), n);
      if ((depth === bdepth)) {
        return xalScanLoop(s, ni, n, depth, null, 0n, 0n, "", 0n, defuns, ldefuns, topOrd, refs, mst);
      } else if ((hst === 10n)) {
        return xalScanLoop(s, ni, n, depth, null, 12n, hkind, hname, pc, defuns, ldefuns, topOrd, refs, mst);
      } else if (al_truthy(xalScanInHdrP(hst))) {
        const [d2, ld2, to2, nmst] = xalRecFormDef(hkind, hname, pc, al_at(mst, 7n), (((hst === 14n) || (hst === 17n)) ? al_at(mst, 10n) : 0n), mst, defuns, ldefuns, topOrd);
        return xalScanLoop(s, ni, n, depth, null, 0n, 0n, "", 0n, d2, ld2, to2, refs, nmst);
      } else {
        const nmst0 = (((hst === 8n) || (hst === 7n)) ? xalPushDeclTok(mst, al_sub(s, i, ni)) : mst);
        const nmst = (
          ((hst === 4n) && (depth === al_wrap((bdepth + 3n))))
            ? (() => {
              const ptok = al_at(nmst0, 8n);
              const k = al_wrap((pc - 1n));
              const isBang = (
                al_bool((ptok === 1n)) &&
                (
                  al_bool((al_wrap((ni - i)) >= 4n)) &&
                  (al_bool((al_at(s, al_wrap((i + 1n))) === 33n)) && (al_bool((k >= 0n)) && al_bool((k < 60n))))
                )
              );
              const um0 = al_at(nmst0, 7n);
              const um1 = (
                (al_truthy(isBang) && ((um0 & al_wrap((1n << (k & 63n)))) === 0n))
                  ? (um0 | al_wrap((1n << (k & 63n))))
                  : um0
              );
              return mapPut(mapPut(nmst0, 7n, um1), 8n, al_wrap((ptok + 1n)));
            })()
            : nmst0
        );
        const nhst = (((hst === 4n) || (hst === 7n) || (hst === 8n) || (hst === 11n)) ? hst : 0n);
        return xalScanLoop(s, ni, n, depth, null, nhst, hkind, hname, pc, defuns, ldefuns, topOrd, refs, nmst);
      }
    } else if (((c === 39n) || (c === 96n) || (c === 44n))) {
      const isSpl = (
        al_bool((c === 44n)) &&
        (al_bool((al_wrap((i + 1n)) < n)) && al_bool((al_at(s, al_wrap((i + 1n))) === 64n)))
      );
      const ni = (al_truthy(isSpl) ? al_wrap((i + 2n)) : al_wrap((i + 1n)));
      const nrefs = (al_truthy(isSpl) ? mapPut(refs, "xa-std-proper-list-p", true) : refs);
      const mstS = (
        al_truthy(isSpl)
          ? (
            al_truthy(inMod)
              ? mapPut(mst, 13n, mapPut(al_at(mst, 13n), "xa-std-proper-list-p", true))
              : mapPut(mst, 12n, mapPut(al_at(mst, 12n), "xa-std-proper-list-p", true))
          )
          : mst
      );
      if ((depth === bdepth)) {
        return xalScanLoop(s, ni, n, depth, (al_bool((c === 39n)) || al_bool((c === 96n))), 0n, 0n, "", 0n, defuns, ldefuns, topOrd, nrefs, mstS);
      } else if (al_truthy(xalScanInHdrP(hst))) {
        const [d2, ld2, to2, nmst] = xalRecFormDef(hkind, hname, pc, al_at(mstS, 7n), (((hst === 14n) || (hst === 17n)) ? al_at(mstS, 10n) : 0n), mstS, defuns, ldefuns, topOrd);
        return xalScanLoop(s, ni, n, depth, null, 0n, 0n, "", 0n, d2, ld2, to2, nrefs, nmst);
      } else {
        const nmst0 = (((hst === 8n) || (hst === 7n)) ? xalPushDeclTok(mstS, al_sub(s, i, ni)) : mstS);
        const nmst = (
          ((hst === 4n) && (depth === al_wrap((bdepth + 3n))))
            ? mapPut(nmst0, 8n, al_wrap((al_at(nmst0, 8n) + 1n)))
            : nmst0
        );
        const nhst = (((hst === 4n) || (hst === 7n) || (hst === 8n) || (hst === 11n)) ? hst : 0n);
        return xalScanLoop(s, ni, n, depth, null, nhst, hkind, hname, pc, defuns, ldefuns, topOrd, nrefs, nmst);
      }
    } else if (((c === 35n) && (al_wrap((i + 1n)) < n) && (al_at(s, al_wrap((i + 1n))) === 40n))) {
      if ((depth === bdepth)) {
        return xalScanLoop(s, al_wrap((i + 2n)), n, al_wrap((depth + 1n)), null, 0n, 0n, "", 0n, defuns, ldefuns, topOrd, refs, mst);
      } else if (al_truthy(xalScanInHdrP(hst))) {
        const [d2, ld2, to2, nmst] = xalRecFormDef(hkind, hname, pc, al_at(mst, 7n), ((hst === 17n) ? al_at(mst, 10n) : 0n), mst, defuns, ldefuns, topOrd);
        return xalScanLoop(s, al_wrap((i + 2n)), n, al_wrap((depth + 1n)), null, 0n, 0n, "", 0n, d2, ld2, to2, refs, nmst);
      } else {
        const nmst0 = (((hst === 7n) || (hst === 8n)) ? xalPushDeclTok(mst, "#(") : mst);
        const nmst = (
          ((hst === 4n) && (depth === al_wrap((bdepth + 3n))))
            ? mapPut(nmst0, 8n, al_wrap((al_at(nmst0, 8n) + 1n)))
            : nmst0
        );
        const nhst = (((hst === 4n) || (hst === 7n) || (hst === 8n) || (hst === 11n)) ? hst : 0n);
        return xalScanLoop(s, al_wrap((i + 2n)), n, al_wrap((depth + 1n)), null, nhst, hkind, hname, pc, defuns, ldefuns, topOrd, refs, nmst);
      }
    } else if ((c === 40n)) {
      if ((depth === bdepth)) {
        if (al_truthy(tq)) {
          return xalScanLoop(s, al_wrap((i + 1n)), n, al_wrap((depth + 1n)), null, 0n, 0n, "", 0n, defuns, ldefuns, topOrd, refs, mst);
        } else {
          return xalScanLoop(s, al_wrap((i + 1n)), n, al_wrap((depth + 1n)), null, 1n, 0n, "", 0n, defuns, ldefuns, topOrd, refs, mst);
        }
      } else if (((depth === al_wrap((bdepth + 1n))) && (hst === 2n))) {
        return xalScanLoop(s, al_wrap((i + 1n)), n, al_wrap((depth + 1n)), null, 15n, hkind, "", 0n, defuns, ldefuns, topOrd, refs, mapPut(mapPut(mapPut(mst, 7n, 0n), 8n, 0n), 10n, 0n));
      } else if (((depth === al_wrap((bdepth + 2n))) && (hst === 16n))) {
        return xalScanLoop(s, al_wrap((i + 1n)), n, al_wrap((depth + 1n)), null, 18n, hkind, hname, 0n, defuns, ldefuns, topOrd, refs, mst);
      } else if (((depth === al_wrap((bdepth + 1n))) && (hst === 3n))) {
        return xalScanLoop(s, al_wrap((i + 1n)), n, al_wrap((depth + 1n)), null, 4n, hkind, hname, 0n, defuns, ldefuns, topOrd, refs, mapPut(mapPut(mapPut(mst, 7n, 0n), 8n, 0n), 10n, 0n));
      } else if (((depth === al_wrap((bdepth + 2n))) && (hst === 4n))) {
        return xalScanLoop(s, al_wrap((i + 1n)), n, al_wrap((depth + 1n)), null, 4n, hkind, hname, al_wrap((pc + 1n)), defuns, ldefuns, topOrd, refs, mapPut(mst, 8n, 0n));
      } else if (((depth === al_wrap((bdepth + 1n))) && ((hst === 9n) || (hst === 12n)))) {
        return xalScanLoop(s, al_wrap((i + 1n)), n, al_wrap((depth + 1n)), null, 13n, hkind, hname, pc, defuns, ldefuns, topOrd, refs, mapPut(mst, 10n, 0n));
      } else if (((depth === al_wrap((bdepth + 1n))) && (hst === 10n))) {
        return xalScanLoop(s, al_wrap((i + 1n)), n, al_wrap((depth + 1n)), null, 11n, hkind, hname, pc, defuns, ldefuns, topOrd, refs, mst);
      } else if (((hst === 13n) || (hst === 14n) || (hst === 17n))) {
        const [d2, ld2, to2, nmst] = xalRecFormDef(hkind, hname, pc, al_at(mst, 7n), ((hst === 17n) ? al_at(mst, 10n) : 0n), mst, defuns, ldefuns, topOrd);
        return xalScanLoop(s, al_wrap((i + 1n)), n, al_wrap((depth + 1n)), null, 0n, 0n, "", 0n, d2, ld2, to2, refs, nmst);
      } else {
        const nmst0 = (((hst === 7n) || (hst === 8n)) ? xalPushDeclTok(mst, "(") : mst);
        const nmst = (
          ((hst === 4n) && (depth === al_wrap((bdepth + 3n))))
            ? mapPut(nmst0, 8n, al_wrap((al_at(nmst0, 8n) + 1n)))
            : nmst0
        );
        const nhst = (((hst === 4n) || (hst === 7n) || (hst === 8n) || (hst === 11n)) ? hst : 0n);
        return xalScanLoop(s, al_wrap((i + 1n)), n, al_wrap((depth + 1n)), null, nhst, hkind, hname, pc, defuns, ldefuns, topOrd, refs, nmst);
      }
    } else if ((c === 41n)) {
      if ((depth === 0n)) {
        return xalScanLoop(s, al_wrap((i + 1n)), n, 0n, null, 0n, 0n, "", 0n, defuns, ldefuns, topOrd, refs, mst);
      } else if (((depth === 1n) && al_truthy(inMod))) {
        const [d2, ld2, to2, u2, c2] = xalFinalizeModDefsLoop(curMod, al_at(mst, 1n), reverse(al_at(mst, 2n)), defuns, ldefuns, topOrd, al_at(mst, 9n), al_at(mst, 11n));
        const tr2 = xalFlushModRefs(mst);
        const nmst = mapPut(mapPut(mapPut(mapPut(mapPut(mapPut(mapPut(mapPut(mapPut(mapPut(mst, 0n, ""), 1n, new Map()), 2n, null), 7n, 0n), 8n, 0n), 9n, u2), 10n, 0n), 11n, c2), 12n, tr2), 13n, new Map());
        return xalScanLoop(s, al_wrap((i + 1n)), n, 0n, null, 0n, 0n, "", 0n, d2, ld2, to2, refs, nmst);
      } else if (((depth === al_wrap((bdepth + 2n))) && (hst === 16n))) {
        return xalScanLoop(s, al_wrap((i + 1n)), n, al_wrap((depth - 1n)), null, 3n, hkind, hname, 0n, defuns, ldefuns, topOrd, refs, mapPut(mapPut(mapPut(mst, 7n, 0n), 8n, 0n), 10n, 0n));
      } else if (((depth === al_wrap((bdepth + 3n))) && (hst === 18n))) {
        return xalScanLoop(s, al_wrap((i + 1n)), n, al_wrap((depth - 1n)), null, 16n, hkind, hname, 0n, defuns, ldefuns, topOrd, refs, mst);
      } else if (((depth === al_wrap((bdepth + 2n))) && (hst === 4n))) {
        return xalScanLoop(s, al_wrap((i + 1n)), n, al_wrap((depth - 1n)), null, 9n, hkind, hname, pc, defuns, ldefuns, topOrd, refs, mapPut(mst, 10n, 0n));
      } else if (((depth === al_wrap((bdepth + 1n))) &&
        ((hst === 9n) || (hst === 10n) || (hst === 12n) || (hst === 17n)))) {
        const [d2, ld2, to2, nmst] = xalRecFormDef(hkind, hname, pc, al_at(mst, 7n), 0n, mst, defuns, ldefuns, topOrd);
        return xalScanLoop(s, al_wrap((i + 1n)), n, al_wrap((depth - 1n)), null, 0n, 0n, "", 0n, d2, ld2, to2, refs, nmst);
      } else if (((depth === al_wrap((bdepth + 2n))) && ((hst === 13n) || (hst === 14n)))) {
        const cm = ((hst === 14n) ? al_at(mst, 10n) : 0n);
        if ((cm > 0n)) {
          return xalScanLoop(s, al_wrap((i + 1n)), n, al_wrap((depth - 1n)), null, 17n, hkind, hname, pc, defuns, ldefuns, topOrd, refs, mapPut(mst, 10n, cm));
        } else {
          const [d2, ld2, to2, nmst] = xalRecFormDef(hkind, hname, pc, al_at(mst, 7n), 0n, mst, defuns, ldefuns, topOrd);
          return xalScanLoop(s, al_wrap((i + 1n)), n, al_wrap((depth - 1n)), null, 0n, 0n, "", 0n, d2, ld2, to2, refs, nmst);
        }
      } else {
        const nd = al_wrap((depth - 1n));
        const inDecl = (al_bool((hst === 6n)) || (al_bool((hst === 7n)) || al_bool((hst === 8n))));
        const nmst = (al_truthy(inDecl) ? xalPushDeclTok(mst, ")") : mst);
        const nhst = (((hst === 4n) && (nd >= al_wrap((bdepth + 2n)))) ? 4n : ((hst === 11n) ? ((nd >= al_wrap((bdepth + 2n))) ? 11n : 12n) : (((hst === 7n) && (nd >= al_wrap((bdepth + 1n)))) ? 7n : (((hst === 8n) && (nd >= al_wrap((bdepth + 1n)))) ? 8n : 0n))));
        return xalScanLoop(s, al_wrap((i + 1n)), n, nd, null, nhst, hkind, hname, pc, defuns, ldefuns, topOrd, refs, nmst);
      }
    } else {
      const [e, hasUp] = (
  (c === 124n)
    ? [xalSkipBarSym(s, al_wrap((i + 1n)), n), null]
    : xalScanLispAtom(s, al_wrap((i + 1n)), n, (al_bool((c >= 65n)) && al_bool((c <= 90n))))
);
      const isDot = (al_bool((al_wrap((e - i)) === 1n)) && al_bool((c === 46n)));
      const isInt = (
        (!al_truthy(isDot))
          ? (((c === 45n) || ((c >= 48n) && (c <= 57n))) ? xalIsIntSlice(s, i, e) : null)
          : null
      );
      const isSym = (al_bool((!al_truthy(isDot))) && al_bool((!al_truthy(isInt))));
      const rawTok = (
        (al_truthy(isSym) || (!(hst === 0n)))
          ? ((c === 124n) ? xalBarName(al_sub(s, i, e)) : al_sub(s, i, e))
          : ""
      );
      const tok = (al_truthy(hasUp) ? stringDowncase(rawTok) : rawTok);
      const isUspl = (al_truthy(isSym) ? al_equal(tok, "unquote-splicing") : null);
      const nrefs0 = (al_truthy(isSym) ? mapPut(refs, tok, true) : refs);
      const nrefs = (al_truthy(isUspl) ? mapPut(nrefs0, "xa-std-proper-list-p", true) : nrefs0);
      const mstTr0 = (
        al_truthy(isSym)
          ? (
            al_truthy(inMod)
              ? mapPut(mst, 13n, mapPut(al_at(mst, 13n), tok, true))
              : mapPut(mst, 12n, mapPut(al_at(mst, 12n), tok, true))
          )
          : mst
      );
      const mstTr = (
        al_truthy(isUspl)
          ? (
            al_truthy(inMod)
              ? mapPut(mstTr0, 13n, mapPut(al_at(mstTr0, 13n), "xa-std-proper-list-p", true))
              : mapPut(mstTr0, 12n, mapPut(al_at(mstTr0, 12n), "xa-std-proper-list-p", true))
          )
          : mstTr0
      );
      if ((depth === bdepth)) {
        return xalScanLoop(s, e, n, depth, null, 0n, 0n, "", 0n, defuns, ldefuns, topOrd, nrefs, mstTr);
      } else if ((hst === 1n)) {
        if ((al_equal(tok, "defun") || al_equal(tok, "def"))) {
          return xalScanLoop(s, e, n, depth, null, 2n, 1n, "", 0n, defuns, ldefuns, topOrd, nrefs, mstTr);
        } else if ((al_equal(tok, "defun-local") || al_equal(tok, "def-"))) {
          return xalScanLoop(s, e, n, depth, null, 2n, 2n, "", 0n, defuns, ldefuns, topOrd, nrefs, mstTr);
        } else if (((!al_truthy(inMod)) && al_equal(tok, "module"))) {
          return xalScanLoop(s, e, n, depth, null, 5n, 0n, "", 0n, defuns, ldefuns, topOrd, nrefs, mstTr);
        } else if (al_equal(tok, "import")) {
          return xalScanLoop(s, e, n, depth, null, 6n, 0n, "", 0n, defuns, ldefuns, topOrd, nrefs, xalDeclStart(mstTr, "import"));
        } else if ((al_truthy(inMod) && al_equal(tok, "export"))) {
          return xalScanLoop(s, e, n, depth, null, 7n, 0n, "", 0n, defuns, ldefuns, topOrd, nrefs, xalDeclStart(mstTr, "export"));
        } else if ((al_equal(tok, "struct") ||
          al_equal(tok, "defstruct") ||
          al_equal(tok, "data") ||
          al_equal(tok, "type") ||
          al_equal(tok, "trait") ||
          al_equal(tok, "impl") ||
          al_equal(tok, "defmacro") ||
          al_equal(tok, "extern-c") ||
          al_equal(tok, "export-c"))) {
          return xalScanLoop(s, e, n, depth, null, 8n, 0n, "", 0n, defuns, ldefuns, topOrd, nrefs, xalDeclStart(mstTr, tok));
        } else {
          return xalScanLoop(s, e, n, depth, null, 0n, 0n, "", 0n, defuns, ldefuns, topOrd, nrefs, mstTr);
        }
      } else if ((hst === 2n)) {
        if (al_truthy(isInt)) {
          return xalScanLoop(s, e, n, depth, null, 0n, 0n, "", 0n, defuns, ldefuns, topOrd, nrefs, mstTr);
        } else {
          return xalScanLoop(s, e, n, depth, null, 3n, hkind, tok, 0n, defuns, ldefuns, topOrd, nrefs, mapPut(mapPut(mapPut(mstTr, 7n, 0n), 8n, 0n), 10n, 0n));
        }
      } else if ((hst === 3n)) {
        if (((!(c === 124n)) && al_equal(tok, "nil"))) {
          return xalScanLoop(s, e, n, depth, null, 9n, hkind, hname, 0n, defuns, ldefuns, topOrd, nrefs, mapPut(mapPut(mapPut(mstTr, 7n, 0n), 8n, 0n), 10n, 0n));
        } else {
          return xalScanLoop(s, e, n, depth, null, 0n, 0n, "", 0n, defuns, ldefuns, topOrd, nrefs, mstTr);
        }
      } else if ((hst === 4n)) {
        if ((depth === al_wrap((bdepth + 2n)))) {
          const npc = ((al_truthy(isSym) && (!(al_equal(tok, "&rest")))) ? al_wrap((pc + 1n)) : pc);
          return xalScanLoop(s, e, n, depth, null, 4n, hkind, hname, npc, defuns, ldefuns, topOrd, nrefs, mstTr);
        } else {
          const nmst = ((depth === al_wrap((bdepth + 3n))) ? (() => {
            const ptok = al_at(mstTr, 8n);
            const k = al_wrap((pc - 1n));
            const isBang = (
              (ptok === 1n)
                ? (
                  al_truthy(isSym)
                    ? (
                      al_bool((al_len(tok) >= 2n)) &&
                      (al_bool((al_at(tok, 0n) === 33n)) && (al_bool((k >= 0n)) && al_bool((k < 60n))))
                    )
                    : null
                )
                : null
            );
            const um0 = al_at(mstTr, 7n);
            const um1 = (
              (al_truthy(isBang) && ((um0 & al_wrap((1n << (k & 63n)))) === 0n))
                ? (um0 | al_wrap((1n << (k & 63n))))
                : um0
            );
            return mapPut(mapPut(mstTr, 7n, um1), 8n, al_wrap((ptok + 1n)));
          })() : (((depth === al_wrap((bdepth + 4n))) &&
            al_truthy(isSym) &&
            (al_equal(tok, "!unique") ||
              al_equal(tok, "!vec") ||
              al_equal(tok, "!map") ||
              al_equal(tok, "!i64-vec") ||
              al_equal(tok, "!f64-vec") ||
              al_equal(tok, "!f32-vec") ||
              al_equal(tok, "!i32-vec") ||
              al_equal(tok, "!u8-vec")) &&
            (al_at(mstTr, 8n) === 2n)) ? (() => {
            const k = al_wrap((pc - 1n));
            const um0 = al_at(mstTr, 7n);
            const um1 = (
              ((k >= 0n) && (k < 60n) && ((um0 & al_wrap((1n << (k & 63n)))) === 0n))
                ? (um0 | al_wrap((1n << (k & 63n))))
                : um0
            );
            return mapPut(mstTr, 7n, um1);
          })() : mstTr));
          return xalScanLoop(s, e, n, depth, null, 4n, hkind, hname, pc, defuns, ldefuns, topOrd, nrefs, nmst);
        }
      } else if ((hst === 5n)) {
        if ((al_truthy(isSym) && (!(al_equal(tok, "nil"))) && (!(al_equal(tok, "t"))))) {
          const nmst = mapPut(mapPut(mapPut(mapPut(mapPut(mstTr, 0n, tok), 1n, new Map()), 2n, null), 5n, mapPut(al_at(mstTr, 5n), tok, true)), 13n, new Map());
          return xalScanLoop(s, e, n, depth, null, 0n, 0n, "", 0n, defuns, ldefuns, topOrd, nrefs, nmst);
        } else {
          return xalScanLoop(s, e, n, depth, null, 0n, 0n, "", 0n, defuns, ldefuns, topOrd, nrefs, mstTr);
        }
      } else if ((hst === 6n)) {
        const nmst0 = xalPushDeclTok(mstTr, tok);
        const nmst = (
          (al_truthy(isSym) && (!(al_equal(tok, "nil"))) && (!(al_equal(tok, "t"))))
            ? mapPut(nmst0, 4n, mapPut(al_at(nmst0, 4n), tok, true))
            : nmst0
        );
        return xalScanLoop(s, e, n, depth, null, 8n, 0n, "", 0n, defuns, ldefuns, topOrd, nrefs, nmst);
      } else if ((hst === 7n)) {
        const nmst0 = xalPushDeclTok(mstTr, tok);
        const nmst = (
          (al_truthy(isSym) &&
            (depth === al_wrap((bdepth + 1n))) &&
            (!(al_equal(tok, "nil"))) &&
            (!(al_equal(tok, "t"))))
            ? mapPut(nmst0, 1n, mapPut(al_at(nmst0, 1n), tok, true))
            : nmst0
        );
        return xalScanLoop(s, e, n, depth, null, 7n, 0n, "", 0n, defuns, ldefuns, topOrd, nrefs, nmst);
      } else if ((hst === 8n)) {
        return xalScanLoop(s, e, n, depth, null, 8n, 0n, "", 0n, defuns, ldefuns, topOrd, nrefs, xalPushDeclTok(mstTr, tok));
      } else if ((hst === 9n)) {
        if ((al_truthy(isSym) && al_equal(tok, "->"))) {
          return xalScanLoop(s, e, n, depth, null, 10n, hkind, hname, pc, defuns, ldefuns, topOrd, nrefs, mstTr);
        } else {
          const cm = (al_truthy(isSym) ? xalCapTokMask(tok) : 0n);
          if ((cm > 0n)) {
            return xalScanLoop(s, e, n, depth, null, 17n, hkind, hname, pc, defuns, ldefuns, topOrd, nrefs, mapPut(mstTr, 10n, cm));
          } else {
            const [d2, ld2, to2, nmst] = xalRecFormDef(hkind, hname, pc, al_at(mstTr, 7n), 0n, mstTr, defuns, ldefuns, topOrd);
            return xalScanLoop(s, e, n, depth, null, 0n, 0n, "", 0n, d2, ld2, to2, nrefs, nmst);
          }
        }
      } else if ((hst === 10n)) {
        return xalScanLoop(s, e, n, depth, null, 12n, hkind, hname, pc, defuns, ldefuns, topOrd, nrefs, mstTr);
      } else if ((hst === 11n)) {
        return xalScanLoop(s, e, n, depth, null, 11n, hkind, hname, pc, defuns, ldefuns, topOrd, nrefs, mstTr);
      } else if ((hst === 12n)) {
        const cm = (al_truthy(isSym) ? xalCapTokMask(tok) : 0n);
        if ((cm > 0n)) {
          return xalScanLoop(s, e, n, depth, null, 17n, hkind, hname, pc, defuns, ldefuns, topOrd, nrefs, mapPut(mstTr, 10n, cm));
        } else {
          const [d2, ld2, to2, nmst] = xalRecFormDef(hkind, hname, pc, al_at(mstTr, 7n), 0n, mstTr, defuns, ldefuns, topOrd);
          return xalScanLoop(s, e, n, depth, null, 0n, 0n, "", 0n, d2, ld2, to2, nrefs, nmst);
        }
      } else if ((hst === 13n)) {
        const cm = (
          (al_truthy(isSym) && (al_len(tok) >= 2n) && (al_at(tok, 0n) === 33n))
            ? xalCapTokMask(tok)
            : -1n
        );
        if ((cm >= 0n)) {
          return xalScanLoop(s, e, n, depth, null, 14n, hkind, hname, pc, defuns, ldefuns, topOrd, nrefs, mapPut(mstTr, 10n, cm));
        } else {
          const [d2, ld2, to2, nmst] = xalRecFormDef(hkind, hname, pc, al_at(mstTr, 7n), 0n, mstTr, defuns, ldefuns, topOrd);
          return xalScanLoop(s, e, n, depth, null, 0n, 0n, "", 0n, d2, ld2, to2, nrefs, nmst);
        }
      } else if ((hst === 14n)) {
        const cm = (al_truthy(isSym) ? (al_at(mstTr, 10n) | xalCapTokMask(tok)) : al_at(mstTr, 10n));
        return xalScanLoop(s, e, n, depth, null, 14n, hkind, hname, pc, defuns, ldefuns, topOrd, nrefs, mapPut(mstTr, 10n, cm));
      } else if ((hst === 15n)) {
        if ((!al_truthy(isSym))) {
          return xalScanLoop(s, e, n, depth, null, 0n, 0n, "", 0n, defuns, ldefuns, topOrd, nrefs, mstTr);
        } else {
          return xalScanLoop(s, e, n, depth, null, 16n, hkind, tok, 0n, defuns, ldefuns, topOrd, nrefs, mapPut(mapPut(mapPut(mstTr, 7n, 0n), 8n, 0n), 10n, 0n));
        }
      } else if ((hst === 16n)) {
        if (al_truthy(isSym)) {
          return xalScanLoop(s, e, n, depth, null, 16n, hkind, hname, 0n, defuns, ldefuns, topOrd, nrefs, mstTr);
        } else {
          return xalScanLoop(s, e, n, depth, null, 0n, 0n, "", 0n, defuns, ldefuns, topOrd, nrefs, mstTr);
        }
      } else if ((hst === 18n)) {
        if (al_truthy(isSym)) {
          return xalScanLoop(s, e, n, depth, null, 18n, hkind, hname, 0n, defuns, ldefuns, topOrd, nrefs, mstTr);
        } else {
          return xalScanLoop(s, e, n, depth, null, 0n, 0n, "", 0n, defuns, ldefuns, topOrd, nrefs, mstTr);
        }
      } else if ((hst === 17n)) {
        const [d2, ld2, to2, nmst] = xalRecFormDef(hkind, hname, pc, al_at(mstTr, 7n), al_at(mstTr, 10n), mstTr, defuns, ldefuns, topOrd);
        return xalScanLoop(s, e, n, depth, null, 0n, 0n, "", 0n, d2, ld2, to2, nrefs, nmst);
      } else {
        return xalScanLoop(s, e, n, depth, null, 0n, 0n, "", 0n, defuns, ldefuns, topOrd, nrefs, mstTr);
      }
    }
  }
}

/** Return the byte offset immediately after an optional Unix `#!` shebang line at offset 0 (0 if absent). */
/** @param {string} s @param {bigint} n @returns {bigint} */
function xalSkipShebang(s, n) {
  if (((n >= 2n) && (al_at(s, 0n) === 35n) && (al_at(s, 1n) === 33n))) {
    const nl = bytesFindByte(s, 2n, 10n);
    if ((nl < 0n)) {
      return n;
    } else {
      return al_wrap((nl + 1n));
    }
  } else {
    return 0n;
  }
}

/** Run the single-pass signature scanner over a source string to produce module/signature metadata. */
/** @param {string} src @returns {readonly unknown[]} */
function xalScanSigs(src) {
  const n = al_len(src);
  return xalScanLoop(src, xalSkipShebang(src, n), n, 0n, null, 0n, 0n, "", 0n, new Map(), new Map(), null, new Map(), [
    "",
    new Map(),
    null,
    new Map(),
    new Map(),
    new Map(),
    null,
    0n,
    0n,
    new Map(),
    0n,
    new Map(),
    new Map(),
    new Map()
  ]);
}

/** Pack ordered (name . arity) public definitions into binary [u32 slen, name, u32 arity] records. */
/** @param {readonly XalStrIntPair[]} xs @param {XalStrList} acc @returns {string} */
function xalPackTopOrdLoop(xs, acc) {
  if ((xs === null)) {
    if ((acc === null)) {
      return "";
    } else {
      return bytesConcat(reverse(acc));
    }
  } else {
    const p = head(xs);
    const nm = head(p);
    const ar = tail(p);
    return xalPackTopOrdLoop(tail(xs), cons(bytesU32(ar), cons(nm, cons(bytesU32(al_len(nm)), acc))));
  }
}

/** Pack candidate external symbol references (excluding locally defined functions) for dependency resolution. */
/** @param {XalStrList} keys @param {XalIntMap} defuns @param {XalIntMap} ldefuns @param {XalStrSet} modRaw @param {XalStrSet} topRefs @param {XalStrList} acc @returns {string} */
function xalPackExtCandsLoop(keys, defuns, ldefuns, modRaw, topRefs, acc) {
  if ((keys === null)) {
    if ((acc === null)) {
      return "";
    } else {
      return bytesConcat(reverse(acc));
    }
  } else {
    const k = head(keys);
    if ((defuns.has(k) || ldefuns.has(k) || (modRaw.has(k) && (!topRefs.has(k))))) {
      return xalPackExtCandsLoop(tail(keys), defuns, ldefuns, modRaw, topRefs, acc);
    } else {
      return xalPackExtCandsLoop(tail(keys), defuns, ldefuns, modRaw, topRefs, cons(k, cons(bytesU32(al_len(k)), acc)));
    }
  }
}

/** Pack referenced symbols pruned by local defuns/module-locals so XIF meta lookup still sees sibling type names. */
/** @param {XalStrList} keys @param {XalIntMap} defuns @param {XalIntMap} ldefuns @param {XalStrSet} modRaw @param {XalStrSet} topRefs @param {XalStrList} acc @returns {string} */
function xalPackPrunedRefsLoop(keys, defuns, ldefuns, modRaw, topRefs, acc) {
  if ((keys === null)) {
    if ((acc === null)) {
      return "";
    } else {
      return bytesConcat(reverse(acc));
    }
  } else {
    const k = head(keys);
    if ((defuns.has(k) || ldefuns.has(k) || (modRaw.has(k) && (!topRefs.has(k))))) {
      return xalPackPrunedRefsLoop(tail(keys), defuns, ldefuns, modRaw, topRefs, cons(k, cons(bytesU32(al_len(k)), acc)));
    } else {
      return xalPackPrunedRefsLoop(tail(keys), defuns, ldefuns, modRaw, topRefs, acc);
    }
  }
}

/** Pack external module import names (excluding inline-defined modules) into binary records. */
/** @param {XalStrList} keys @param {XalStrSet} selfMods @param {XalStrList} acc @returns {string} */
function xalPackImportsLoop(keys, selfMods, acc) {
  if ((keys === null)) {
    if ((acc === null)) {
      return "";
    } else {
      return bytesConcat(reverse(acc));
    }
  } else {
    const k = head(keys);
    if (selfMods.has(k)) {
      return xalPackImportsLoop(tail(keys), selfMods, acc);
    } else {
      return xalPackImportsLoop(tail(keys), selfMods, cons(k, cons(bytesU32(al_len(k)), acc)));
    }
  }
}

/**
 * Compact cached signature summary vec (11 slots: top-ord, ext-cands, imports, decls-h16, uniq-bin, cap-bin, pruned-refs):
 * 0:size 1:mtime 2:sig-entry-hash 3:has-std-parse 4:top-ord-bin 5:ext-cands-bin 6:imports-bin 7:decls-h16 8:uniq-bin 9:cap-bin 10:pruned-refs-bin
 * Scanner-semantics version mixed into XSG8 entry hashes and XPL2 plan keys; bump whenever xal-scan-sigs changes.
 */
/** @returns {string} */
function xalSigScannerVer() {
  return "xsg8-scan-v5";
}

/** Mix the active signature scanner version with a source file's SHA-256 so scanner upgrades invalidate stale _sigs_v8.bin entries. */
/** @param {string} srcHash16 @returns {string} */
function xalSigEntryHash(srcHash16) {
  return xalHash16Multi([xalSigScannerVer(), srcHash16]);
}

/** Scan a source file inside a temporary arena and pack its 11-slot XSG8 cached signature summary vector. */
/** @param {string} src @param {unknown} sz @param {unknown} mt @param {string} hash16 @returns {readonly unknown[]} */
function xalScanSummary(src, sz, mt, hash16) {
  {
    // with-arena
    const sig = xalScanSigs(src);
    const defuns = al_at(sig, 0n);
    const ldefuns = al_at(sig, 1n);
    const topOrd = al_at(sig, 2n);
    const refs = al_at(sig, 3n);
    const imports = al_at(sig, 4n);
    const selfMods = al_at(sig, 5n);
    const modRaw = al_at(sig, 6n);
    const dbin = al_at(sig, 7n);
    const ubin = xalPackU64Map(al_at(sig, 8n));
    const cbinCaps = xalPackU64Map(al_at(sig, 9n));
    const hasStd = (al_bool(defuns.has("xa-std-parse-lisp")) || al_bool(ldefuns.has("xa-std-parse-lisp")));
    const tbin = xalPackTopOrdLoop(topOrd, null);
    const refKeys = xalSortStrList(mapKeys(refs));
    const cbin = xalPackExtCandsLoop(refKeys, defuns, ldefuns, modRaw, al_at(sig, 10n), null);
    const pbin = xalPackPrunedRefsLoop(refKeys, defuns, ldefuns, modRaw, al_at(sig, 10n), null);
    const ibin = xalPackImportsLoop(xalSortStrList(mapKeys(imports)), selfMods, null);
    return [sz, mt, xalSigEntryHash(hash16), hasStd, tbin, cbin, ibin, dbin, ubin, cbinCaps, pbin];
  }
}

/**
 * Binary Sig Cache (_sigs_v8.bin, magic "XSG8": zero-decode-loop O(1) entry slicing!)
 * Serialize sorted signature cache map entries into the XSG8 binary blob.
 */
/** @param {XalStrList} keys @param {XalVecMap} cmap @param {XalStrList} acc @returns {string} */
function xalEncSigEntries(keys, cmap, acc) {
  if ((keys === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const p = head(keys);
    const ent = cmap.get(p);
    const sz = al_at(ent, 0n);
    const mt = al_at(ent, 1n);
    const h16 = al_at(ent, 2n);
    const hstd = (al_truthy(al_at(ent, 3n)) ? 1n : 0n);
    const tbin = al_at(ent, 4n);
    const cbin = al_at(ent, 5n);
    const ibin = al_at(ent, 6n);
    const dbin = al_at(ent, 7n);
    const ubin = al_at(ent, 8n);
    const cpbin = al_at(ent, 9n);
    const pbin = al_at(ent, 10n);
    const a1 = cons(p, cons(bytesU32(al_len(p)), acc));
    const __th_1 = cons(bytesU32(hstd), cons(h16, cons(bytesU64(mt), cons(bytesU64(sz), a1))));
    const __th_2 = cons(bytesU32(al_len(tbin)), __th_1);
    const __th_3 = cons(tbin, __th_2);
    const __th_4 = cons(bytesU32(al_len(cbin)), __th_3);
    const __th_5 = cons(cbin, __th_4);
    const __th_6 = cons(bytesU32(al_len(ibin)), __th_5);
    const __th_7 = cons(ibin, __th_6);
    const __th_8 = cons(bytesU32(al_len(dbin)), __th_7);
    const __th_9 = cons(dbin, __th_8);
    const __th_10 = cons(bytesU32(al_len(ubin)), __th_9);
    const __th_11 = cons(ubin, __th_10);
    const __th_12 = cons(bytesU32(al_len(cpbin)), __th_11);
    const __th_13 = cons(cpbin, __th_12);
    const __th_14 = cons(bytesU32(al_len(pbin)), __th_13);
    const __th_15 = cons(pbin, __th_14);
    return xalEncSigEntries(tail(keys), cmap, __th_15);
  }
}

/** Atomically write and HMAC-sign the _sigs_v8.bin (XSG8) signature cache file. */
/** @param {string} key @param {string} cachePath @param {XalVecMap} cmap @caps (!io !fs) @returns {boolean} */
function xalSaveSigCache(key, cachePath, cmap) {
  const keys = xalSortStrList(mapKeys(cmap));
  const hdr = [bytesU32(xalListLen(keys)), "XSG8"];
  const blob = xalEncSigEntries(keys, cmap, hdr);
  return xalAtomicWriteAuth(key, blob, cachePath, 420n, "sigs");
}

/** Decode XSG8 binary signature cache entries into a path->summary-vector map with strict bounds checking. */
/** @param {string} buf @param {bigint} pos @param {bigint} n @param {bigint} rem @param {XalUniqVecMap} cmap @returns {XalUniqVecMap} */
function xalDecSigEntries(buf, pos, n, rem, cmap) {
  if ((rem <= 0n)) {
    if ((pos === n)) {
      return cmap;
    } else {
      throw new Error("Trailing bytes in XSG8 sig cache");
    }
  } else if ((pos >= n)) {
    throw new Error("Truncated XSG8 sig cache");
  } else {
    const [p, p1] = xalReadStrAt(buf, pos);
    const sz = xalReadU64At(buf, p1);
    const mt = xalReadU64At(buf, al_wrap((p1 + 8n)));
    const h16 = xalReadSliceAt(buf, al_wrap((p1 + 16n)), 64n, "XSG8 hash16");
    const hstd = al_bool((!(xalReadU32At(buf, al_wrap((p1 + 80n))) === 0n)));
    const tl = xalReadU32At(buf, al_wrap((p1 + 84n)));
    const t0 = al_wrap((p1 + 88n));
    const tbin = xalReadSliceAt(buf, t0, tl, "XSG8 top-ord");
    const t1 = al_wrap((t0 + tl));
    const cl = xalReadU32At(buf, t1);
    const c0 = al_wrap((t1 + 4n));
    const cbin = xalReadSliceAt(buf, c0, cl, "XSG8 ext-cands");
    const c1 = al_wrap((c0 + cl));
    const il = xalReadU32At(buf, c1);
    const i0 = al_wrap((c1 + 4n));
    const ibin = xalReadSliceAt(buf, i0, il, "XSG8 imports");
    const i1 = al_wrap((i0 + il));
    const dl = xalReadU32At(buf, i1);
    const d0 = al_wrap((i1 + 4n));
    const dbin = xalReadSliceAt(buf, d0, dl, "XSG8 decls");
    const d1 = al_wrap((d0 + dl));
    const ul = xalReadU32At(buf, d1);
    const u0 = al_wrap((d1 + 4n));
    const ubin = xalReadSliceAt(buf, u0, ul, "XSG8 uniqs");
    const u1 = al_wrap((u0 + ul));
    const cpl = xalReadU32At(buf, u1);
    const cp0 = al_wrap((u1 + 4n));
    const cpbin = xalReadSliceAt(buf, cp0, cpl, "XSG8 caps");
    const cp1 = al_wrap((cp0 + cpl));
    const pl = xalReadU32At(buf, cp1);
    const p0 = al_wrap((cp1 + 4n));
    const pbin = xalReadSliceAt(buf, p0, pl, "XSG8 pruned-refs");
    const p2 = al_wrap((p0 + pl));
    return xalDecSigEntries(buf, p2, n, al_wrap((rem - 1n)), mapPut(cmap, p, [sz, mt, h16, hstd, tbin, cbin, ibin, dbin, ubin, cpbin, pbin]));
  }
}

/** Authenticate via HMAC-SHA256 and decode the XSG8 signature cache, returning an empty map on miss. */
/** @param {string} key @param {string} cachePath @caps (!fs-ro !try) @returns {XalVecMap} */
function xalLoadSigCache(key, cachePath) {
  const buf = xalReadAuthentic(key, cachePath);
  if ((buf === null)) {
    return new Map();
  } else if ((al_len(buf) < 8n)) {
    throw new Error("Truncated XSG8 sig cache header");
  } else if ((!(al_truthy(stringEqAt(buf, 0n, "XSG8"))))) {
    throw new Error("Invalid XSG8 sig cache header");
  } else {
    const cnt = xalReadU32At(buf, 4n);
    if (((cnt < 0n) || (cnt > 1000000n))) {
      throw new Error("Invalid XSG8 sig cache entry count");
    } else {
      return xalDecSigEntries(buf, 8n, al_len(buf), cnt, new Map());
    }
  }
}

/**
 * Format externs alist
 * Format extern signature alist entries (arity plus optional uniqueness and capability masks) as safely quoted S-expression strings.
 */
/** @param {readonly XalStrAnyPair[]} xs @param {XalStrList} acc @returns {XalStrList} */
function xalFmtExternItems(xs, acc) {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    const e = head(xs);
    const nm = formatSexp(head(e));
    const v = tail(e);
    const item = (
      pairp(v)
        ? (() => {
          const ar = head(v);
          const rest = tail(v);
          if (pairp(rest)) {
            return bytesConcat(["(", nm, " ", al_str(ar), " ", al_str(head(rest)), " . ", al_str(tail(rest)), ")"]);
          } else {
            return bytesConcat(["(", nm, " ", al_str(ar), " . ", al_str(rest), ")"]);
          }
        })()
        : bytesConcat(["(", nm, " . ", al_str(v), ")"])
    );
    return xalFmtExternItems(tail(xs), cons(item, acc));
  }
}

/** Render the externs signature list written to temporary compiler externs files. */
/** @param {readonly XalStrAnyPair[]} externs @returns {string} */
function xalFormatExterns(externs) {
  if ((externs === null)) {
    return "()\n";
  } else {
    return bytesConcat(["(", stringJoin(xalFmtExternItems(externs, null), " "), ")\n"]);
  }
}

/** Parse non-comment manifest lines, resolving each entry relative to CWD or the manifest directory. */
/** @param {string} text @param {bigint} pos @param {bigint} n @param {string} manDir @param {XalStrList} acc @caps (!fs-ro !try) */
function xalReadManifestLoop(text, pos, n, manDir, acc) {
  if ((pos >= n)) {
    return [reverse(acc), null];
  } else {
    const nl = bytesFindByte(text, pos, 10n);
    const rawEnd = ((nl < 0n) ? n : nl);
    const nxt = ((nl < 0n) ? n : al_wrap((nl + 1n)));
    const l0 = xalSkipWsL(text, pos, rawEnd);
    const l1 = xalTrimWsR(text, l0, rawEnd);
    if (((l0 >= l1) || (al_at(text, l0) === 35n))) {
      return xalReadManifestLoop(text, nxt, n, manDir, acc);
    } else {
      const line = al_sub(text, l0, l1);
      if (al_truthy(xalStatQuiet(line))) {
        return xalReadManifestLoop(text, nxt, n, manDir, cons(line, acc));
      } else {
        const rel = xalPathJoin(manDir, line);
        if (al_truthy(xalStatQuiet(rel))) {
          return xalReadManifestLoop(text, nxt, n, manDir, cons(rel, acc));
        } else {
          return [null, ("Manifest entry not found: " + line)];
        }
      }
    }
  }
}

/**
 * Cross-file duplicate top-level definitions (`def`/`defun`/`def-`/`defun-local` directly at file level; forms inside
 * `module` are namespaced and never collide) are a compile error in every build mode. Repeats inside one file keep
 * their historical meaning (the later definition wins). Unparsable files are left to the compiler to diagnose.
 * The linker gives each file its own scope for `def-`/`defun-local` helpers (a private helper may shadow a public name of
 * another file inside its own unit), so only two PUBLIC definitions of one name in different files are an error here
 * (the whole-program CLI path rejects private collisions too, since it has one flat scope).
 * Extract (name . is-public) from a top-level def/defun/def-/defun-local form (plain or generic), or nil otherwise.
 */
function xalDupDefName(f) {
  if ((pairp(f) &&
    pairp(tail(f)) &&
    symbolp(head(f)) &&
    (al_equal(al_str(head(f)), "def") ||
      al_equal(al_str(head(f)), "defun") ||
      al_equal(al_str(head(f)), "def-") ||
      al_equal(al_str(head(f)), "defun-local")))) {
    const hdr = nth(1n, f);
    const nm = (symbolp(hdr) ? hdr : ((pairp(hdr) && symbolp(head(hdr))) ? head(hdr) : null));
    if (al_truthy(nm)) {
      return cons(al_str(nm), (al_equal(al_str(head(f)), "def") || al_equal(al_str(head(f)), "defun")));
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Scan one parsed file's top-level forms for cross-file duplicate definitions under strict or public-only rules. */
/** @param {readonly unknown[]} forms @param {string} path @param {ReadonlyMap<string, [string, unknown]>} seen @param {boolean} strict */
function xalDupScanForms(forms, path, seen, strict) {
  if ((forms === null)) {
    return seen;
  } else {
    const d = xalDupDefName(head(forms));
    const nm = (al_truthy(d) ? head(d) : null);
    const prev = (al_truthy(nm) ? seen.get(nm) : null);
    const pubPath = (al_truthy(prev) ? tail(prev) : null);
    if ((nm === null)) {
      return xalDupScanForms(tail(forms), path, seen, strict);
    } else if ((stringFind(stringDowncase(nm), "__xat_", 0n) >= 0n)) {
      return ("Link error: forbidden internal compiler name " + stringDowncase(nm) + " in " + path + ": the __xat_ prefix is reserved for trait lowering");
    } else if ((al_truthy(strict) && al_truthy(prev) && (!(al_equal(head(prev), path))))) {
      return ("Duplicate definition of " + nm + " (in " + head(prev) + " and " + path + ")");
    } else if ((al_truthy(tail(d)) && al_truthy(pubPath) && (!(al_equal(pubPath, path))))) {
      return ("Duplicate definition of " + nm + " (in " + pubPath + " and " + path + ")");
    } else {
      return xalDupScanForms(tail(forms), path, mapPut(seen, nm, cons(
        (al_truthy(prev) ? head(prev) : path),
        (al_truthy(tail(d)) ? (al_truthy(pubPath) ? pubPath : path) : pubPath)
      )), strict);
    }
  }
}

/** Parse and check a list of manifest source files for cross-file duplicate definitions. */
/** @param {XalStrList} paths @param {ReadonlyMap<string, [string, unknown]>} seen @param {boolean} strict @caps !fs-ro */
function xalDupScanFiles(paths, seen, strict) {
  if ((paths === null)) {
    return null;
  } else {
    const pr = xalDupParse(readFile(head(paths)));
    const r = (al_truthy(head(pr)) ? xalDupScanForms(tail(pr), head(paths), seen, strict) : seen);
    if (stringp(r)) {
      return r;
    } else {
      return xalDupScanFiles(tail(paths), r, strict);
    }
  }
}

/** Parse Alien source via pure try-parse-lisp for duplicate-definition checking, returning (nil . nil) on parse error. */
/** @param {string} src @returns {[boolean, readonly unknown[]]} */
function xalDupParse(src) {
  const r = tryParseLisp(src);
  if (al_eq(al_at(r, 0n), sym("ok"))) {
    return cons(true, al_at(r, 1n));
  } else {
    return cons(null, null);
  }
}

/** Extract `(name . is-pub)` top-level definition entries from parsed forms in source order. */
function xalDupExtractDefs(forms, acc) {
  if ((forms === null)) {
    return reverse(acc);
  } else {
    const d = xalDupDefName(head(forms));
    return xalDupExtractDefs(tail(forms), (al_truthy(d) ? cons(d, acc) : acc));
  }
}

/** Skip a double-quoted string returning the index after its closing quote, or -1 if unterminated. */
function xalDupSkipStr(s, i, n) {
  if ((i >= n)) {
    return -1n;
  } else {
    const c = al_at(s, i);
    if ((c === 34n)) {
      return al_wrap((i + 1n));
    } else if ((c === 92n)) {
      if ((al_wrap((i + 1n)) >= n)) {
        return -1n;
      } else {
        return xalDupSkipStr(s, al_wrap((i + 2n)), n);
      }
    } else {
      return xalDupSkipStr(s, al_wrap((i + 1n)), n);
    }
  }
}

/** Skip a '|...|' escaped symbol returning the index after its closing bar, or -1 if unterminated. */
function xalDupSkipBar(s, i, n) {
  if ((i >= n)) {
    return -1n;
  } else {
    const c = al_at(s, i);
    if ((c === 124n)) {
      return al_wrap((i + 1n));
    } else if ((c === 92n)) {
      if ((al_wrap((i + 1n)) >= n)) {
        return -1n;
      } else {
        return xalDupSkipBar(s, al_wrap((i + 2n)), n);
      }
    } else {
      return xalDupSkipBar(s, al_wrap((i + 1n)), n);
    }
  }
}

/**
 * Fast zero-AST depth-0 scanner extracting top-level `(def|defun|def-|defun-local name ...)` entries,
 * returning `(t . defs)` or `(nil . nil)` when rare escapes, `#(`, dotted pairs, dangling quotes, or syntax require full `parse-lisp` fallback.
 */
function xalDupFastLoop(s, i, n, depth, st, isPub, qp, acc) {
  if ((i >= n)) {
    if (((depth === 0n) && (!al_truthy(qp)))) {
      return cons(true, reverse(acc));
    } else {
      return cons(null, null);
    }
  } else {
    const c = al_at(s, i);
    if (((c === 32n) || (c === 10n) || (c === 9n) || (c === 13n))) {
      return xalDupFastLoop(s, bytesSkipWs(s, al_wrap((i + 1n))), n, depth, st, isPub, qp, acc);
    } else if ((c < 32n)) {
      return cons(null, null);
    } else if ((c === 59n)) {
      const nl = bytesFindByte(s, al_wrap((i + 1n)), 10n);
      return xalDupFastLoop(s, ((nl < 0n) ? n : al_wrap((nl + 1n))), n, depth, st, isPub, qp, acc);
    } else if ((c === 34n)) {
      const ni = xalDupSkipStr(s, al_wrap((i + 1n)), n);
      if ((ni < 0n)) {
        return cons(null, null);
      } else {
        return xalDupFastLoop(s, ni, n, depth, (((st === 1n) || (st === 2n)) ? 0n : st), (((st === 1n) || (st === 2n)) ? null : isPub), null, acc);
      }
    } else if ((c === 124n)) {
      if (((st === 1n) || (st === 2n))) {
        return cons(null, null);
      } else {
        const ni = xalDupSkipBar(s, al_wrap((i + 1n)), n);
        if ((ni < 0n)) {
          return cons(null, null);
        } else {
          return xalDupFastLoop(s, ni, n, depth, st, isPub, null, acc);
        }
      }
    } else if (((c === 39n) || (c === 96n))) {
      if (((st === 1n) || (st === 2n) || (depth === 0n))) {
        return cons(null, null);
      } else {
        return xalDupFastLoop(s, al_wrap((i + 1n)), n, depth, st, isPub, true, acc);
      }
    } else if ((c === 44n)) {
      if (((st === 1n) || (st === 2n) || (depth === 0n))) {
        return cons(null, null);
      } else {
        const ni = (
          ((al_wrap((i + 1n)) < n) && (al_at(s, al_wrap((i + 1n))) === 64n))
            ? al_wrap((i + 2n))
            : al_wrap((i + 1n))
        );
        return xalDupFastLoop(s, ni, n, depth, st, isPub, true, acc);
      }
    } else if (((c === 35n) && (al_wrap((i + 1n)) < n) && (al_at(s, al_wrap((i + 1n))) === 40n))) {
      return cons(null, null);
    } else if ((c === 40n)) {
      if ((depth === 0n)) {
        return xalDupFastLoop(s, al_wrap((i + 1n)), n, 1n, 1n, null, null, acc);
      } else if ((st === 2n)) {
        return cons(null, null);
      } else {
        return xalDupFastLoop(s, al_wrap((i + 1n)), n, al_wrap((depth + 1n)), 0n, null, null, acc);
      }
    } else if ((c === 41n)) {
      if (((depth <= 0n) || al_truthy(qp))) {
        return cons(null, null);
      } else {
        return xalDupFastLoop(s, al_wrap((i + 1n)), n, al_wrap((depth - 1n)), 0n, null, null, acc);
      }
    } else {
      const e = bytesScanAtom(s, al_wrap((i + 1n)));
      if (((al_wrap((e - i)) === 1n) && (c === 46n))) {
        return cons(null, null);
      } else if ((st === 1n)) {
        const tok = stringDowncase(al_sub(s, i, e));
        if ((al_equal(tok, "def") || al_equal(tok, "defun"))) {
          return xalDupFastLoop(s, e, n, depth, 2n, true, null, acc);
        } else if ((al_equal(tok, "def-") || al_equal(tok, "defun-local"))) {
          return xalDupFastLoop(s, e, n, depth, 2n, null, null, acc);
        } else {
          return xalDupFastLoop(s, e, n, depth, 0n, null, null, acc);
        }
      } else if ((st === 2n)) {
        const nm = stringDowncase(al_sub(s, i, e));
        if (((al_len(nm) === 0n) ||
          (c === 35n) ||
          al_equal(nm, ".") ||
          al_equal(nm, "nil") ||
          ((c >= 48n) && (c <= 57n)) ||
          (((c === 45n) || (c === 43n)) &&
            (al_len(nm) > 1n) &&
            ((al_at(s, al_wrap((i + 1n))) === 46n) ||
              ((al_at(s, al_wrap((i + 1n))) >= 48n) && (al_at(s, al_wrap((i + 1n))) <= 57n)))))) {
          return cons(null, null);
        } else {
          return xalDupFastLoop(s, e, n, depth, 0n, null, null, cons(cons(nm, isPub), acc));
        }
      } else {
        return xalDupFastLoop(s, e, n, depth, 0n, null, null, acc);
      }
    }
  }
}

/** Extract top-level def entries using the zero-AST fast scanner, falling back to full `parse-lisp` on rare syntax. */
/** @caps !try */
function xalDupDefsForSrc(src) {
  const n = al_len(src);
  const start = xalSkipShebang(src, n);
  const fr = xalDupFastLoop(src, start, n, 0n, 0n, null, null, null);
  if (al_truthy(head(fr))) {
    return tail(fr);
  } else {
    const pr = xalDupParse(src);
    if (al_truthy(head(pr))) {
      return xalDupExtractDefs(tail(pr), null);
    } else {
      return null;
    }
  }
}

/** Actor worker scanning manifest source files in parallel to extract top-level definition lists (catching I/O errors cleanly). */
/** @caps (!fs-ro !actors !try) */
function xalDupWorkerLoop(parent) {
  const cont = (() => {
    const __xar_msg = recv(); // recv-match
    if ((__xar_msg === null)) {
      return null;
    }
    const job = __xar_msg;
    const src = xalReadInput(tail(job));
    if ((src === null)) {
      send(parent, [sym("err"), self(), head(job), ("Cannot read " + tail(job))]);
    } else {
      send(parent, [sym("ok"), self(), head(job), xalDupDefsForSrc(src)]);
    }
    return true;
  })();
  if (al_truthy(cont)) {
    return xalDupWorkerLoop(parent);
  } else {
    return null;
  }
}

/** Spawn n actor workers for parallel duplicate-definition parsing. */
/** @caps (!fs-ro !actors !try) */
function xalSpawnDupWorkers(parent, n, acc) {
  if ((n <= 0n)) {
    return acc;
  } else {
    return xalSpawnDupWorkers(parent, al_wrap((n - 1n)), cons(spawn(xalDupWorkerLoop, [parent]), acc));
  }
}

/** Coordinator loop feeding indexed file paths to duplicate-scan workers, draining cleanly on worker errors. */
/** @caps !actors */
function xalDupPoolLoop(remJobs, pending, resMap, firstErr) {
  if ((pending <= 0n)) {
    return [resMap, firstErr];
  } else {
    const msg = (() => {
      const __xar_msg = recv(); // recv-match
      if ((Array.isArray(__xar_msg) && __xar_msg.length === 4 && (__xar_msg[0] === sym("ok")) && true && true && true)) {
        const wpid = __xar_msg[1];
        const idx = __xar_msg[2];
        const defs = __xar_msg[3];
        return [sym("ok"), wpid, idx, defs];
      }
      if ((Array.isArray(__xar_msg) && __xar_msg.length === 4 && (__xar_msg[0] === sym("err")) && true && true && true)) {
        const wpid = __xar_msg[1];
        const idx = __xar_msg[2];
        const err = __xar_msg[3];
        return [sym("err"), wpid, idx, err];
      }
      return null;
    })();
    const tag = al_at(msg, 0n);
    const wpid = al_at(msg, 1n);
    const idx = al_at(msg, 2n);
    const val = al_at(msg, 3n);
    const nerr = (
      ((firstErr === null) && al_eq(tag, sym("err")))
        ? (stringp(val) ? val : formatSexp(val))
        : firstErr
    );
    const nmap = (al_eq(tag, sym("ok")) ? mapPut(resMap, idx, val) : resMap);
    if (((remJobs === null) || (!(nerr === null)))) {
      send(wpid, null);
      return xalDupPoolLoop(null, al_wrap((pending - 1n)), nmap, nerr);
    } else {
      send(wpid, head(remJobs));
      return xalDupPoolLoop(tail(remJobs), pending, nmap, nerr);
    }
  }
}

/**
 * Merge one file's extracted `(name . is-pub)` list into `seen`, returning an error string on collision. A source
 * definition taking the `__xat_` namespace the trait lowering owns is refused outright: it would stand in for an
 * impl helper or specialization another unit links against.
 */
function xalDupMergeOne(defs, path, seen, strict) {
  if ((defs === null)) {
    return seen;
  } else {
    const d = head(defs);
    const nm = head(d);
    const prev = seen.get(nm);
    const pubPath = (al_truthy(prev) ? tail(prev) : null);
    if ((stringFind(stringDowncase(nm), "__xat_", 0n) >= 0n)) {
      return ("Link error: forbidden internal compiler name " + stringDowncase(nm) + " in " + path + ": the __xat_ prefix is reserved for trait lowering");
    } else if ((al_truthy(strict) && al_truthy(prev) && (!(al_equal(head(prev), path))))) {
      return ("Duplicate definition of " + nm + " (in " + head(prev) + " and " + path + ")");
    } else if ((al_truthy(tail(d)) && al_truthy(pubPath) && (!(al_equal(pubPath, path))))) {
      return ("Duplicate definition of " + nm + " (in " + pubPath + " and " + path + ")");
    } else {
      return xalDupMergeOne(tail(defs), path, mapPut(seen, nm, cons(
        (al_truthy(prev) ? head(prev) : path),
        (al_truthy(tail(d)) ? (al_truthy(pubPath) ? pubPath : path) : pubPath)
      )), strict);
    }
  }
}

/** Merge per-file extracted definition lists in deterministic manifest order to detect cross-file duplicates. */
function xalDupMergeAll(paths, idx, resMap, seen, strict) {
  if ((paths === null)) {
    return null;
  } else {
    const r = xalDupMergeOne(resMap.get(idx), head(paths), seen, strict);
    if (stringp(r)) {
      return r;
    } else {
      return xalDupMergeAll(tail(paths), al_wrap((idx + 1n)), resMap, r, strict);
    }
  }
}

/** Check manifest source files for cross-file duplicate public definitions, reusing preloaded src-map and avoiding actor overhead on small manifests. */
/** @caps (!fs-ro !try) */
function xalDupScanSrcsSeq(paths, idx, srcMap, seen, strict) {
  if ((paths === null)) {
    return null;
  } else {
    const p = head(paths);
    const cached = (al_truthy(srcMap) ? srcMap.get(idx) : null);
    const src = (al_truthy(cached) ? cached : xalReadInput(p));
    if ((src === null)) {
      return ("Cannot read source during duplicate check: " + p);
    } else {
      const r = xalDupMergeOne(xalDupDefsForSrc(src), p, seen, strict);
      if (stringp(r)) {
        return r;
      } else {
        return xalDupScanSrcsSeq(tail(paths), al_wrap((idx + 1n)), srcMap, r, strict);
      }
    }
  }
}

/** Check manifest source files for cross-file duplicate public definitions, fast-pathing in-memory src-map sequentially. */
/** @caps (!fs-ro !actors !try) */
function xalManifestDupErrWithSrcs(paths, workers, srcMap) {
  if (((!(srcMap === null)) || (workers <= 1n) || (paths === null) || (tail(paths) === null))) {
    return xalDupScanSrcsSeq(paths, 0n, srcMap, new Map(), null);
  } else {
    return xalManifestDupErrPar(paths, workers);
  }
}

/** Check manifest source files for cross-file duplicate public definitions in parallel when workers > 1. */
/** @caps (!fs-ro !actors !try) */
function xalManifestDupErrPar(paths, workers) {
  if (((workers <= 1n) || (paths === null) || (tail(paths) === null))) {
    return xalDupScanFiles(paths, new Map(), null);
  } else {
    const jobs = xalMkIdxPathJobs(paths, 0n, null);
    const nw = xalMin2(workers, xalListLen(jobs));
    const pids = xalSpawnDupWorkers(self(), nw, null);
    const [rem, pend] = xalDispatchInit(pids, jobs, 0n);
    const [resMap, werr] = xalDupPoolLoop(rem, pend, new Map(), null);
    if ((!(werr === null))) {
      return ("Cannot read source during duplicate check: " + werr);
    } else {
      return xalDupMergeAll(paths, 0n, resMap, new Map(), null);
    }
  }
}

/** Check manifest source files for cross-file duplicate public definitions (private helpers are unit-scoped in XAO). */
/** @param {XalStrList} paths @caps !fs-ro */
function xalManifestDupErr(paths) {
  return xalDupScanFiles(paths, new Map(), null);
}

/** Read and resolve all source file paths from an Alien manifest file. */
/** @param {string} manifestPath @caps (!fs-ro !try) */
function xalReadManifest(manifestPath) {
  const text = ((xalStatQuiet(manifestPath) === null) ? null : xalReadInput(manifestPath));
  if ((text === null)) {
    return [null, ("Manifest file not found or unreadable: " + manifestPath)];
  } else {
    return xalReadManifestLoop(text, 0n, al_len(text), xalPathDirname(manifestPath), null);
  }
}

/** Construct the 64-byte ELF64 ET_EXEC header for x86-64 (EM_X86_64) or AArch64 (EM_AARCH64). */
/** @param {bigint} entryVa @param {boolean} isA64 @returns {string} */
function xalPackEhdrArch(entryVa, isA64) {
  return bytesConcat(
    [
      bytesByte(127n),
      "ELF",
      bytesByte(2n),
      bytesByte(1n),
      bytesByte(1n),
      bytesByte(0n),
      bytesU64(0n),
      bytesU32((al_truthy(isA64) ? 11993090n : 4063234n)),
      bytesU32(1n),
      bytesU64(entryVa),
      bytesU64(64n),
      bytesU64(0n),
      bytesU32(0n),
      bytesU32(3670080n),
      bytesU32(2n),
      bytesU32(0n)
    ]
  );
}

/** Construct the default x86-64 64-byte ELF64 executable header. */
/** @param {bigint} entryVa @returns {string} */
function xalPackEhdr(entryVa) {
  return xalPackEhdrArch(entryVa, null);
}

/** Construct a 56-byte PT_LOAD ELF64 program header with explicit alignment (4 KiB x86-64, 64 KiB AArch64). */
/** @param {bigint} flags @param {bigint} off @param {bigint} vaddr @param {bigint} filesz @param {bigint} memsz @param {bigint} palign @returns {string} */
function xalPackPhdrAlign(flags, off, vaddr, filesz, memsz, palign) {
  return bytesConcat(
    [
      bytesU32(1n),
      bytesU32(flags),
      bytesU64(off),
      bytesU64(vaddr),
      bytesU64(vaddr),
      bytesU64(filesz),
      bytesU64(memsz),
      bytesU64(palign)
    ]
  );
}

/** Construct a 4 KiB-aligned PT_LOAD ELF64 program header. */
/** @param {bigint} flags @param {bigint} off @param {bigint} vaddr @param {bigint} filesz @param {bigint} memsz @returns {string} */
function xalPackPhdr(flags, off, vaddr, filesz, memsz) {
  return xalPackPhdrAlign(flags, off, vaddr, filesz, memsz, 4096n);
}

/** Register packed definitions into the symbol map, preserving wire order and offset diagnostics. */
/** @param {string} defsBin @param {bigint} pos @param {bigint} n @param {bigint} baseVa @param {bigint} secLen @param {string} objId @param {string} kind @param {XalIntMap} symVa @returns {readonly unknown[]} */
function xalRegDefsLoop(defsBin, pos, n, baseVa, secLen, objId, kind, symVa) {
  if ((pos >= n)) {
    return [symVa, null];
  } else if ((al_wrap((pos + 8n)) > n)) {
    throw new Error("Truncated or malformed binary u32");
  } else {
    const defOff = bytesU32At(defsBin, pos);
    const slen = bytesU32At(defsBin, al_wrap((pos + 4n)));
    const s0 = al_wrap((pos + 8n));
    const s1 = al_wrap((s0 + slen));
    if (((s1 > n) || (slen > 268435456n))) {
      throw new Error("Truncated or malformed binary def sym");
    } else {
      const sym_2 = al_sub(defsBin, s0, s1);
      if ((defOff > secLen)) {
        return [
          null,
          bytesConcat(["Object ", objId, ": ", kind, " ", sym_2, " offset ", al_str(defOff), " out of range"])
        ];
      } else {
        return xalRegDefsLoop(defsBin, s1, n, baseVa, secLen, objId, kind, mapPut(symVa, sym_2, al_wrap((baseVa + defOff))));
      }
    }
  }
}

/** Register a section's packed global definitions into the global symbol-to-VA map. */
/** @param {string} defsBin @param {bigint} baseVa @param {bigint} secLen @param {readonly unknown[]} meta @param {XalIntMap} symVa */
function xalRegDefs(defsBin, baseVa, secLen, meta, symVa) {
  const r = xalRegDefsLoop(defsBin, 0n, al_len(defsBin), baseVa, secLen, al_at(meta, 0n), al_at(meta, 1n), symVa);
  return [al_at(r, 0n), al_at(r, 1n)];
}

/** Index objects as (idx . obj) */
/** @template A @param {readonly A[]} xs @param {bigint} idx @param {readonly [bigint, A][]} acc @returns {readonly [bigint, A][]} */
function xalIdxList(xs, idx, acc) {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    return xalIdxList(tail(xs), al_wrap((idx + 1n)), cons(cons(idx, head(xs)), acc));
  }
}

/** Detect and validate homogeneous target architecture across input objects */
/** @param {XalVecList} objs @param {boolean} seenX64 @param {boolean} seenA64 */
function xalDetectArchLoop(objs, seenX64, seenA64) {
  if ((objs === null)) {
    if ((al_truthy(seenX64) && al_truthy(seenA64))) {
      return [null, "Cannot link mixed x86-64 and aarch64 objects"];
    } else {
      return [seenA64, null];
    }
  } else {
    const obj = head(objs);
    const a64 = al_vec_get_or(obj, 22n, null);
    const nx64 = (al_truthy(seenX64) ? seenX64 : al_bool((!al_truthy(a64))));
    const na64 = (al_truthy(seenA64) ? seenA64 : a64);
    if ((al_truthy(nx64) && al_truthy(na64))) {
      return [null, "Cannot link mixed x86-64 and aarch64 objects"];
    } else {
      return xalDetectArchLoop(tail(objs), nx64, na64);
    }
  }
}

/** Verify all input XaoObjects share one target architecture (x86-64 or aarch64), rejecting mixed links. */
/** @param {XalVecList} objs */
function xalDetectArch(objs) {
  return xalDetectArchLoop(objs, null, null);
}

/** Collect matching `xa_top_<suffix>` symbols present in `sym-va` for each `xa_init_<suffix>` entry in object order. */
function xalCollectTopSyms(initSyms, symVa, acc) {
  if ((initSyms === null)) {
    return reverse(acc);
  } else {
    const isym = head(initSyms);
    const n = al_len(isym);
    if (((n >= 8n) && al_truthy(stringEqAt(isym, 0n, "xa_init_")))) {
      const tsym = ("xa_top_" + al_sub(isym, 8n, n));
      return xalCollectTopSyms(tail(initSyms), symVa, (al_truthy(symVa.get(tsym)) ? cons(tsym, acc) : acc));
    } else {
      return xalCollectTopSyms(tail(initSyms), symVa, acc);
    }
  }
}

/** Pass 1a: Lay out .text & register global text_defs, recording per-idx text-off */
/** @param {readonly XalIdxObjPair[]} iobjs @param {bigint} curOff @param {XalIntMap} symVa @param {XalIdxIntMap} toffsMap @param {XalStrList} initSymsRev @param {readonly XalIdxObjPair[]} rtRev @param {readonly XalIdxObjPair[]} nonrtRev @param {boolean} isA64 @returns {readonly unknown[]} */
function xalP1Text(iobjs, curOff, symVa, toffsMap, initSymsRev, rtRev, nonrtRev, isA64, venCounts) {
  if ((iobjs === null)) {
    const pad = xalAlignPad(curOff, 16n);
    const initOff = al_wrap((curOff + pad));
    const baseInitSyms = reverse(initSymsRev);
    const topSyms = xalCollectTopSyms(baseInitSyms, symVa, null);
    const initSyms = ((topSyms === null) ? baseInitSyms : (al_truthy(symVa.get("rt_freeze_const_globals")) ? append(baseInitSyms, cons("rt_freeze_const_globals", topSyms)) : append(baseInitSyms, topSyms)));
    const nInit = xalListLen(initSyms);
    const symVa2 = mapPut(symVa, "xa_init_program", al_wrap((4194304n + initOff)));
    const initEnd = (
      al_truthy(isA64)
        ? al_wrap((initOff + al_wrap((28n + al_wrap((nInit * 4n))))))
        : al_wrap((initOff + al_wrap((10n + al_wrap((nInit * 5n))))))
    );
    const nInitVen = ((al_truthy(isA64) && al_truthy(venCounts)) ? al_map_get_or(venCounts, -1n, 0n) : 0n);
    const codeend = al_wrap((initEnd + al_wrap((nInitVen * 16n))));
    if ((al_truthy(isA64) && (al_wrap((codeend - initOff)) > 134217724n))) {
      return [
        null,
        null,
        0n,
        0n,
        null,
        null,
        null,
        "xa_init_program: AArch64 .text + veneers exceeds 134217724 bytes",
        0n
      ];
    } else {
      return [toffsMap, initSyms, initOff, initEnd, symVa2, reverse(rtRev), reverse(nonrtRev), null, codeend];
    }
  } else {
    const pair = head(iobjs);
    const idx = head(pair);
    const obj = tail(pair);
    const objId = al_at(obj, 0n);
    const initSym = al_at(obj, 1n);
    const isRt = al_at(obj, 2n);
    const tlen = al_len(al_at(obj, 3n));
    const tdefs = al_at(obj, 7n);
    const nVen = ((al_truthy(isA64) && al_truthy(venCounts)) ? al_map_get_or(venCounts, idx, 0n) : 0n);
    const vbytes = al_wrap((nVen * 16n));
    if ((al_truthy(isA64) && (!((tlen & 3n) === 0n)))) {
      return [
        null,
        null,
        0n,
        0n,
        null,
        null,
        null,
        ("Object " + objId + ": malformed AArch64 .text length (not a multiple of 4)"),
        0n
      ];
    } else if ((al_truthy(isA64) && (al_wrap((tlen + vbytes)) > 134217724n))) {
      return [
        null,
        null,
        0n,
        0n,
        null,
        null,
        null,
        ("Object " + objId + ": AArch64 .text + veneers exceeds 134217724 bytes"),
        0n
      ];
    } else {
      const pad = xalAlignPad(curOff, 16n);
      const objOff = al_wrap((curOff + pad));
      const [symVa2, err] = xalRegDefs(tdefs, al_wrap((4194304n + objOff)), tlen, [objId, "TEXT_DEF"], symVa);
      if (al_truthy(err)) {
        return [null, null, 0n, 0n, null, null, null, err, 0n];
      } else {
        const nInits = (
          (al_truthy(initSym) &&
            (!(al_equal(initSym, ""))) &&
            (!(al_equal(initSym, "NONE"))) &&
            (!(al_equal(initSym, "_start"))))
            ? cons(initSym, initSymsRev)
            : initSymsRev
        );
        const nRt = (al_truthy(isRt) ? cons(pair, rtRev) : rtRev);
        const nNrt = (al_truthy(isRt) ? nonrtRev : cons(pair, nonrtRev));
        return xalP1Text(tail(iobjs), al_wrap((objOff + al_wrap((tlen + vbytes)))), symVa2, mapPut(toffsMap, idx, objOff), nInits, nRt, nNrt, isA64, venCounts);
      }
    }
  }
}

/** Start Pass 1a .text layout immediately after the 176-byte ELF64 header and two program headers. */
/** @param {readonly XalIdxObjPair[]} iobjs @param {boolean} isA64 @returns {readonly unknown[]} */
function xalP1TextStart(iobjs, isA64, venCounts) {
  return xalP1Text(iobjs, 176n, new Map(), new Map(), null, null, null, isA64, venCounts);
}

/**
 * AArch64 per-object x16 veneer island planner (deduplicated by target VA per object)
 * Reserve a 16-byte deduplicated x16 branch veneer slot when an AArch64 branch target exceeds threshold distance.
 */
/** @param {bigint} tva @param {XalIdxIntMap} vmap @param {XalIntList} vlistRev @param {bigint} nextVoff */
function xalA64AddVeneer(tva, vmap, vlistRev, nextVoff) {
  if (al_truthy(vmap.get(tva))) {
    return [vmap, vlistRev, nextVoff];
  } else {
    const vva = al_wrap((4194304n + nextVoff));
    return [mapPut(vmap, tva, vva), cons(tva, vlistRev), al_wrap((nextVoff + 16n))];
  }
}

/** Test the inclusive veneer threshold in either direction without taking an absolute value. */
/** @param {bigint} delta @param {bigint} thresh @returns {boolean} */
function xalA64OutsideThresh(delta, thresh) {
  return (al_bool((delta >= thresh)) || al_bool((delta <= al_wrap((0n - thresh)))));
}

/** Pack the current text addresses for an object's external symbols. Zero means unresolved at layout time. */
/** @param {string} bin @param {bigint} pos @param {bigint} n @param {XalIntMap} symVa @param {XalStrList} chunks @returns {string} */
function xalA64TextVasLoop(bin, pos, n, symVa, chunks) {
  if ((pos >= n)) {
    return bytesConcat(reverse(chunks));
  } else {
    const [sym_2, next] = xalReadStrAt(bin, pos);
    const va = symVa.get(sym_2);
    return xalA64TextVasLoop(bin, next, n, symVa, cons(bytesU64((al_truthy(va) ? va : 0n)), chunks));
  }
}

/** Plan out-of-range CALL26/JUMP26 veneer slots using one packed text-address lookup per branch. */
/** @param {string} tr @param {bigint} pos @param {bigint} rlen @param {bigint} textVa @param {string} textVas @param {bigint} thresh @param {XalIdxIntMap} vmap @param {XalIntList} vlistRev @param {bigint} nextVoff */
function xalA64ScanObjRels(tr, pos, rlen, textVa, textVas, thresh, vmap, vlistRev, nextVoff) {
  if ((pos >= rlen)) {
    return [vmap, vlistRev, nextVoff];
  } else {
    const rawOff = bytesU32At(tr, pos);
    if ((rawOff < 1073741824n)) {
      const tc = bytesU32At(tr, al_wrap((pos + 4n)));
      const tva = ((tc >= 2684354560n) ? 0n : ((tc >= 2147483648n) ? al_wrap((textVa + (tc & 536870911n))) : ((tc < (al_len(textVas) >> 3n)) ? bytesU64At(textVas, al_wrap((tc << 3n))) : (() => { throw new Error("Relocation symbol index out of bounds"); })())));
      const pc = al_wrap((textVa + (rawOff & 536870911n)));
      if (((!(tva === 0n)) && al_truthy(xalA64OutsideThresh(al_wrap((tva - pc)), thresh)))) {
        const [vm2, vl2, nv2] = xalA64AddVeneer(tva, vmap, vlistRev, nextVoff);
        return xalA64ScanObjRels(tr, al_wrap((pos + 8n)), rlen, textVa, textVas, thresh, vm2, vl2, nv2);
      } else {
        return xalA64ScanObjRels(tr, al_wrap((pos + 8n)), rlen, textVa, textVas, thresh, vmap, vlistRev, nextVoff);
      }
    } else {
      return xalA64ScanObjRels(tr, al_wrap((pos + 8n)), rlen, textVa, textVas, thresh, vmap, vlistRev, nextVoff);
    }
  }
}

/** Compute per-object AArch64 veneer tables and slot counts across all linked objects. */
/** @param {readonly XalIdxObjPair[]} iobjs @param {XalIdxIntMap} toffsMap @param {XalIntMap} symVa @param {bigint} thresh @param {ReadonlyMap<bigint, XalIdxIntMap>} objVmaps @param {ReadonlyMap<bigint, XalIntList>} objVlists @param {XalIdxIntMap} venCounts */
function xalA64ScanObjs(iobjs, toffsMap, symVa, thresh, objVmaps, objVlists, venCounts) {
  if ((iobjs === null)) {
    return [objVmaps, objVlists, venCounts];
  } else {
    const pair = head(iobjs);
    const idx = head(pair);
    const obj = tail(pair);
    const tr = al_at(obj, 11n);
    const rlen = al_len(tr);
    if ((rlen === 0n)) {
      return xalA64ScanObjs(tail(iobjs), toffsMap, symVa, thresh, objVmaps, objVlists, venCounts);
    } else {
      const rs = al_at(obj, 13n);
      const textVas = xalA64TextVasLoop(rs, 0n, al_len(rs), symVa, null);
      const objOff = toffsMap.get(idx);
      const venStart = al_wrap((objOff + al_len(al_at(obj, 3n))));
      const [vm2, vlRev, _nv2] = xalA64ScanObjRels(tr, 0n, rlen, al_wrap((4194304n + objOff)), textVas, thresh, new Map(), null, venStart);
      if ((vlRev === null)) {
        return xalA64ScanObjs(tail(iobjs), toffsMap, symVa, thresh, objVmaps, objVlists, venCounts);
      } else {
        const vl = reverse(vlRev);
        return xalA64ScanObjs(tail(iobjs), toffsMap, symVa, thresh, mapPut(objVmaps, idx, vm2), mapPut(objVlists, idx, vl), mapPut(venCounts, idx, xalListLen(vl)));
      }
    }
  }
}

/** Scan synthesized xa_init_program AArch64 BL calls and reserve veneer slots for out-of-range init targets. */
/** @param {XalStrList} initSyms @param {bigint} curOff @param {XalIntMap} symVa @param {bigint} thresh @param {XalIdxIntMap} vmap @param {XalIntList} vlistRev @param {bigint} nextVoff */
function xalA64ScanInits(initSyms, curOff, symVa, thresh, vmap, vlistRev, nextVoff) {
  if ((initSyms === null)) {
    return [vmap, vlistRev, nextVoff];
  } else {
    const tva = symVa.get(head(initSyms));
    const pc = al_wrap((4194304n + curOff));
    if ((al_truthy(tva) && al_truthy(xalA64OutsideThresh(al_wrap((tva - pc)), thresh)))) {
      const [vm2, vl2, nv2] = xalA64AddVeneer(tva, vmap, vlistRev, nextVoff);
      return xalA64ScanInits(tail(initSyms), al_wrap((curOff + 4n)), symVa, thresh, vm2, vl2, nv2);
    } else {
      return xalA64ScanInits(tail(initSyms), al_wrap((curOff + 4n)), symVa, thresh, vmap, vlistRev, nextVoff);
    }
  }
}

/** Plan all per-object and xa_init_program AArch64 veneers for the current .text layout iteration. */
/** @param {readonly XalIdxObjPair[]} iobjs @param {XalIdxIntMap} toffsMap @param {XalIntMap} symVa @param {bigint} initOff @param {XalStrList} initSyms @param {bigint} initEnd @param {bigint} thresh @returns {readonly unknown[]} */
function xalCollectA64Veneers(iobjs, toffsMap, symVa, initOff, initSyms, initEnd, thresh) {
  const [objVmaps, objVlists, vc1] = xalA64ScanObjs(iobjs, toffsMap, symVa, thresh, new Map(), new Map(), new Map());
  const [initVmap, initVlRev, codeend] = xalA64ScanInits(initSyms, al_wrap((initOff + 16n)), symVa, thresh, new Map(), null, initEnd);
  const initVl = reverse(initVlRev);
  const vc2 = ((initVl === null) ? vc1 : mapPut(vc1, -1n, xalListLen(initVl)));
  return [objVmaps, objVlists, initVmap, initVl, codeend, vc2];
}

/** Check whether two fixnum-keyed maps hold equal values for every listed key. */
/** @param {XalIntList} ks @param {XalIdxIntMap} m1 @param {XalIdxIntMap} m2 @returns {boolean} */
function xalMapFxKeysEq(ks, m1, m2) {
  if ((ks === null)) {
    return true;
  } else {
    const k = head(ks);
    if (al_equal(m1.get(k), m2.get(k))) {
      return xalMapFxKeysEq(tail(ks), m1, m2);
    } else {
      return null;
    }
  }
}

/** Test structural equality of two per-object veneer-count maps for fixed-point convergence. */
/** @param {XalIdxIntMap} m1 @param {XalIdxIntMap} m2 @returns {boolean} */
function xalMapFxEq(m1, m2) {
  return ((al_len(m1) === al_len(m2)) ? xalMapFxKeysEq(mapKeys(m1), m1, m2) : null);
}

/** Iterate AArch64 .text layout and veneer planning (up to 64 rounds) until veneer counts reach a fixed point. */
/** @param {readonly XalIdxObjPair[]} iobjs @param {bigint} thresh @param {XalIdxIntMap} venCounts @param {bigint} iter @returns {readonly unknown[]} */
function xalP1LayoutA64Loop(iobjs, thresh, venCounts, iter) {
  if ((iter >= 64n)) {
    return [
      null,
      null,
      0n,
      0n,
      null,
      null,
      null,
      null,
      null,
      null,
      null,
      0n,
      "AArch64 veneer layout failed to converge"
    ];
  } else {
    const r = xalP1TextStart(iobjs, true, venCounts);
    const err1 = al_at(r, 7n);
    if (al_truthy(err1)) {
      return [null, null, 0n, 0n, null, null, null, null, null, null, null, 0n, err1];
    } else {
      const toffsMap = al_at(r, 0n);
      const initSyms = al_at(r, 1n);
      const initOff = al_at(r, 2n);
      const initEnd = al_at(r, 3n);
      const symVa1 = al_at(r, 4n);
      const rtIobjs = al_at(r, 5n);
      const nonrtIobjs = al_at(r, 6n);
      const codeend0 = al_at(r, 8n);
      const vres = xalCollectA64Veneers(iobjs, toffsMap, symVa1, initOff, initSyms, initEnd, thresh);
      const newVc = al_at(vres, 5n);
      if (al_truthy(xalMapFxEq(venCounts, newVc))) {
        return [
          toffsMap,
          initSyms,
          initOff,
          initEnd,
          symVa1,
          rtIobjs,
          nonrtIobjs,
          al_at(vres, 0n),
          al_at(vres, 1n),
          al_at(vres, 2n),
          al_at(vres, 3n),
          codeend0,
          null
        ];
      } else {
        return xalP1LayoutA64Loop(iobjs, thresh, newVc, al_wrap((iter + 1n)));
      }
    }
  }
}

/** Execute Pass 1a .text layout, running iterative veneer convergence on AArch64 or a single pass on x86-64. */
/** @param {readonly XalIdxObjPair[]} iobjs @param {boolean} isA64 @param {bigint} veneerThresh @returns {readonly unknown[]} */
function xalP1LayoutText(iobjs, isA64, veneerThresh) {
  if (al_truthy(isA64)) {
    return xalP1LayoutA64Loop(iobjs, veneerThresh, new Map(), 0n);
  } else {
    const r = xalP1TextStart(iobjs, null, null);
    return [
      al_at(r, 0n),
      al_at(r, 1n),
      al_at(r, 2n),
      al_at(r, 3n),
      al_at(r, 4n),
      al_at(r, 5n),
      al_at(r, 6n),
      null,
      null,
      null,
      null,
      al_at(r, 8n),
      al_at(r, 7n)
    ];
  }
}

/** Pass 1b: Lay out cdata sections (registers ONLY non-xclo cdata defs; xclo defs resolve lazily!) */
/** @param {readonly XalIdxObjPair[]} iobjs @param {bigint} curDlen @param {bigint} datavaddr @param {XalIntMap} symVa @param {XalIdxIntMap} cvaMap @returns {readonly unknown[]} */
function xalP1CdataLoop(iobjs, curDlen, datavaddr, symVa, cvaMap) {
  if ((iobjs === null)) {
    return [curDlen, symVa, cvaMap, null];
  } else {
    const pair = head(iobjs);
    const idx = head(pair);
    const obj = tail(pair);
    const objId = al_at(obj, 0n);
    const clen = al_len(al_at(obj, 6n));
    const cdefs = al_at(obj, 10n);
    const crels = al_at(obj, 12n);
    const xdefs = al_at(obj, 15n);
    if (((clen === 0n) && (al_len(cdefs) === 0n) && (al_len(xdefs) === 0n) && (al_len(crels) === 0n))) {
      return xalP1CdataLoop(tail(iobjs), curDlen, datavaddr, symVa, mapPut(cvaMap, idx, 0n));
    } else {
      const base = al_wrap((curDlen + xalAlignPad(curDlen, 8n)));
      const cva = al_wrap((datavaddr + base));
      const [symVa2, err] = xalRegDefs(cdefs, cva, clen, [objId, "CDATA_DEF"], symVa);
      if (al_truthy(err)) {
        return [0n, null, null, err];
      } else {
        return xalP1CdataLoop(tail(iobjs), al_wrap((base + clen)), datavaddr, symVa2, mapPut(cvaMap, idx, cva));
      }
    }
  }
}

/** Lay out a group of objects' .cdata sections (8-byte aligned) and register non-xclo global symbols. */
/** @param {readonly XalIdxObjPair[]} iobjs @param {bigint} curDlen @param {bigint} datavaddr @param {XalIntMap} symVa @param {XalIdxIntMap} cvaMap */
function xalP1Cdata(iobjs, curDlen, datavaddr, symVa, cvaMap) {
  const r = xalP1CdataLoop(iobjs, curDlen, datavaddr, symVa, cvaMap);
  return [al_at(r, 0n), al_at(r, 1n), al_at(r, 2n), al_at(r, 3n)];
}

/** Pass 1c: Lay out GDATA or MDATA sections, recording base VA per idx */
/** @param {readonly XalIdxObjPair[]} iobjs @param {bigint} byteSlot @param {bigint} defSlot @param {string} kind @param {bigint} curDlen @param {bigint} datavaddr @param {XalIntMap} symVa @param {XalIdxIntMap} vaMap @returns {readonly unknown[]} */
function xalP1GmdataLoop(iobjs, byteSlot, defSlot, kind, curDlen, datavaddr, symVa, vaMap) {
  if ((iobjs === null)) {
    return [curDlen, symVa, vaMap, null];
  } else {
    const pair = head(iobjs);
    const idx = head(pair);
    const obj = tail(pair);
    const objId = al_at(obj, 0n);
    const slen = al_len(al_at(obj, byteSlot));
    const defs = al_at(obj, defSlot);
    if (((slen === 0n) && (al_len(defs) === 0n))) {
      return xalP1GmdataLoop(tail(iobjs), byteSlot, defSlot, kind, curDlen, datavaddr, symVa, mapPut(vaMap, idx, 0n));
    } else {
      const base = al_wrap((curDlen + xalAlignPad(curDlen, 8n)));
      const bva = al_wrap((datavaddr + base));
      const [symVa2, err] = xalRegDefs(defs, bva, slen, [objId, kind], symVa);
      if (al_truthy(err)) {
        return [0n, null, null, err];
      } else {
        return xalP1GmdataLoop(tail(iobjs), byteSlot, defSlot, kind, al_wrap((base + slen)), datavaddr, symVa2, mapPut(vaMap, idx, bva));
      }
    }
  }
}

/** Lay out contiguous .gdata or .mdata sections across all objects and register their global symbol VAs. */
/** @param {readonly XalIdxObjPair[]} iobjs @param {readonly unknown[]} spec @param {bigint} curDlen @param {bigint} datavaddr @param {XalIntMap} symVa */
function xalP1GmdataStart(iobjs, spec, curDlen, datavaddr, symVa) {
  const r = xalP1GmdataLoop(iobjs, al_at(spec, 0n), al_at(spec, 1n), al_at(spec, 2n), curDlen, datavaddr, symVa, new Map());
  return [al_at(r, 0n), al_at(r, 1n), al_at(r, 2n), al_at(r, 3n)];
}

/**
 * Pass 1d: Single-pass direct exports collector (ZERO exp-map HAMT & ZERO sym-va lookups on local exports!)
 * Decode an EXPORT closure/cstring field into a resolved .cdata VA (requiring at least need bytes) or an external symbol string.
 */
/** @param {string} bin @param {bigint} pos @param {bigint} cdataVa @param {bigint} cdataLen @param {bigint} need */
function xalReadExpVaOrSym(bin, pos, cdataVa, cdataLen, need) {
  const off = xalReadU32At(bin, pos);
  if ((off === 4294967295n)) {
    return xalReadStrAt(bin, al_wrap((pos + 4n)));
  } else if (((off < 0n) || (al_wrap((off + need)) > cdataLen))) {
    throw new Error("export cdata offset out of range");
  } else {
    return [al_wrap((cdataVa + off)), al_wrap((pos + 4n))];
  }
}

/** Scan one object's packed EXPORT table, emitting fast-path 24-byte entries unless duplicates or external refs appear. */
/** @param {string} bin @param {bigint} pos @param {bigint} n @param {XalIntPair} cinfo @param {XalStrSet} seen @param {XalVecMap} dups @param {boolean} hasExt @param {bigint} nExps @param {XalStrList} chunks @returns {readonly unknown[]} */
function xalCollectExpsObj(bin, pos, n, cinfo, seen, dups, hasExt, nExps, chunks) {
  if ((pos >= n)) {
    return [seen, dups, hasExt, nExps, chunks];
  } else {
    const cdataVa = head(cinfo);
    const cdataLen = tail(cinfo);
    const [fn, p1] = xalReadStrAt(bin, pos);
    const [cloV, p2] = xalReadExpVaOrSym(bin, p1, cdataVa, cdataLen, 16n);
    const [cstrV, p3] = xalReadExpVaOrSym(bin, p2, cdataVa, cdataLen, 8n);
    const ar = xalU32ToI32(xalReadU32At(bin, p3));
    const np = al_wrap((p3 + 4n));
    const extNow = (al_truthy(hasExt) ? hasExt : (stringp(cloV) || stringp(cstrV)));
    if (al_truthy(seen.get(fn))) {
      return xalCollectExpsObj(bin, np, n, cinfo, seen, mapPut(dups, fn, [cloV, cstrV, ar]), extNow, nExps, null);
    } else {
      const nseen = mapPut(seen, fn, true);
      const nch = (
        (al_truthy(extNow) || (al_len(dups) > 0n))
          ? null
          : cons(bytesU64(ar), cons(bytesU64(cloV), cons(bytesU64(cstrV), chunks)))
      );
      return xalCollectExpsObj(bin, np, n, cinfo, nseen, dups, extNow, al_wrap((nExps + 1n)), nch);
    }
  }
}

/** Build the 24-byte public xa_exports_table terminator (carrying BTBL magic 1112817986 when BTBL follows). */
/** @param {boolean} hasBtbl @returns {string} */
function xalExportsTermBytes(hasBtbl) {
  if (al_truthy(hasBtbl)) {
    return bytesConcat([bytesU64(0n), bytesU64(1112817986n), bytesU64(0n)]);
  } else {
    return xalZeros(24n);
  }
}

/** Collect all objects' exports in a single pass, producing finished xa_exports_table bytes on the fast path. */
/** @param {readonly XalIdxObjPair[]} iobjs @param {XalIdxIntMap} cvaMap @param {boolean} hasBtbl @param {XalStrSet} seen @param {XalVecMap} dups @param {boolean} hasExt @param {bigint} nExps @param {XalStrList} chunks @returns {readonly unknown[]} */
function xalCollectExpsAll(iobjs, cvaMap, hasBtbl, seen, dups, hasExt, nExps, chunks) {
  if ((iobjs === null)) {
    const fastBytes = (
      (al_truthy(hasExt) || (al_len(dups) > 0n))
        ? null
        : bytesConcat(reverse(cons(xalExportsTermBytes(hasBtbl), chunks)))
    );
    return [nExps, dups, hasExt, fastBytes];
  } else {
    const pair = head(iobjs);
    const idx = head(pair);
    const obj = tail(pair);
    const ebin = al_at(obj, 14n);
    const elen = al_len(ebin);
    if ((elen === 0n)) {
      return xalCollectExpsAll(tail(iobjs), cvaMap, hasBtbl, seen, dups, hasExt, nExps, chunks);
    } else {
      const r = xalCollectExpsObj(ebin, 0n, elen, cons(cvaMap.get(idx), al_len(al_at(obj, 6n))), seen, dups, hasExt, nExps, chunks);
      return xalCollectExpsAll(tail(iobjs), cvaMap, hasBtbl, al_at(r, 0n), al_at(r, 1n), al_at(r, 2n), al_at(r, 3n), al_at(r, 4n));
    }
  }
}

/** Run the fast single-pass export collector and report duplicate/external flags for slow-path fallback. */
/** @param {readonly XalIdxObjPair[]} iobjs @param {XalIdxIntMap} cvaMap @param {boolean} hasBtbl */
function xalCollectExpsFast(iobjs, cvaMap, hasBtbl) {
  const r = xalCollectExpsAll(iobjs, cvaMap, hasBtbl, new Map(), new Map(), null, 0n, null);
  return [al_at(r, 0n), al_at(r, 1n), al_at(r, 2n), al_at(r, 3n)];
}

/** Decode a BTBL closure/cstring field into a resolved .cdata VA (requiring at least need bytes) or an external symbol string. */
/** @param {string} bin @param {bigint} pos @param {bigint} cdataVa @param {bigint} cdataLen @param {bigint} need */
function xalReadBtblVaOrSym(bin, pos, cdataVa, cdataLen, need) {
  const off = xalReadU32At(bin, pos);
  if ((off === 4294967295n)) {
    return xalReadStrAt(bin, al_wrap((pos + 4n)));
  } else if (((off < 0n) || (al_wrap((off + need)) > cdataLen))) {
    throw new Error("btbl cdata offset out of range");
  } else {
    return [al_wrap((cdataVa + off)), al_wrap((pos + 4n))];
  }
}

/** Compute the non-user code barrier VA for one object (covering runtime, init/top/hooks, and veneers), or nil if none. */
/** @param {readonly unknown[]} obj @param {bigint} idx @param {XalIdxIntMap} toffsMap @param {boolean} isA64 */
function xalObjBarrierVa(obj, idx, toffsMap, isA64, objVlists) {
  const tlen = al_len(al_at(obj, 3n));
  const vlist = ((al_truthy(isA64) && al_truthy(objVlists)) ? objVlists.get(idx) : null);
  const vbytes = ((vlist === null) ? 0n : al_wrap((xalListLen(vlist) * 16n)));
  const totTlen = al_wrap((tlen + vbytes));
  const ute = ((al_len(obj) > 24n) ? al_at(obj, 24n) : null);
  const effUte = ((!(ute === null)) ? ute : (al_truthy(al_at(obj, 2n)) ? 0n : ((vbytes > 0n) ? tlen : null)));
  if (((!(effUte === null)) && (effUte < totTlen))) {
    return al_wrap((4194304n + al_wrap((toffsMap.get(idx) + effUte))));
  } else {
    return null;
  }
}

/** Emit fixed-width local BTBL rows directly and fall back to the symbolic decoder for external fields. */
/** @param {string} bin @param {bigint} pos @param {bigint} n @param {XalIntPair} cinfo @param {boolean} hasExt @param {bigint} nBt @param {XalStrList} chunks @param {string} zero @returns {readonly unknown[]} */
function xalCollectBtblBin(bin, pos, n, cinfo, hasExt, nBt, chunks, zero) {
  if ((pos >= n)) {
    return [hasExt, nBt, chunks];
  } else if ((al_wrap((pos + 8n)) > n)) {
    throw new Error("Truncated or malformed binary u32");
  } else {
    const clo = bytesU32At(bin, pos);
    const name = bytesU32At(bin, al_wrap((pos + 4n)));
    const cva = head(cinfo);
    const clen = tail(cinfo);
    if (((!(clo === 4294967295n)) && (!(name === 4294967295n)))) {
      if (((al_wrap((clo + 16n)) > clen) || (name >= clen))) {
        throw new Error("btbl cdata offset out of range");
      } else {
        const nch = (
          al_truthy(hasExt)
            ? null
            : cons(zero, cons(bytesU64(al_wrap((cva + clo))), cons(bytesU64(al_wrap((cva + name))), chunks)))
        );
        return xalCollectBtblBin(bin, al_wrap((pos + 8n)), n, cinfo, hasExt, al_wrap((nBt + 1n)), nch, zero);
      }
    } else {
      const [_clo, p1] = xalReadBtblVaOrSym(bin, pos, cva, clen, 16n);
      const [_name, p2] = xalReadBtblVaOrSym(bin, p1, cva, clen, 1n);
      return xalCollectBtblBin(bin, p2, n, cinfo, true, al_wrap((nBt + 1n)), null, zero);
    }
  }
}

/** Scan a legacy non-runtime object's EXPORT table as fallback BTBL entries when the object carries no BTBL section. */
/** @param {string} bin @param {bigint} pos @param {bigint} n @param {XalIntPair} cinfo @param {boolean} hasExt @param {bigint} nBt @param {XalStrList} chunks @returns {readonly unknown[]} */
function xalCollectBtblExpFallback(bin, pos, n, cinfo, hasExt, nBt, chunks) {
  if ((pos >= n)) {
    return [hasExt, nBt, chunks];
  } else {
    const cdataVa = head(cinfo);
    const cdataLen = tail(cinfo);
    const [_fn, p1] = xalReadStrAt(bin, pos);
    const [cloV, p2] = xalReadBtblVaOrSym(bin, p1, cdataVa, cdataLen, 16n);
    const [cstrV, p3] = xalReadBtblVaOrSym(bin, p2, cdataVa, cdataLen, 1n);
    const _chk = xalCheckRange(bin, p3, 4n, "btbl fallback arity");
    const extNow = (al_truthy(hasExt) ? hasExt : (stringp(cloV) || stringp(cstrV)));
    const nch = (
      al_truthy(extNow)
        ? null
        : cons(bytesU64(0n), cons(bytesU64(cloV), cons(bytesU64(cstrV), chunks)))
    );
    return xalCollectBtblExpFallback(bin, al_wrap((p3 + 4n)), n, cinfo, extNow, al_wrap((nBt + 1n)), nch);
  }
}

/** Collect all objects' BTBL entries and non-user code barriers in a single pass, building finished BTBL bytes on the fast path. */
/** @param {readonly XalIdxObjPair[]} iobjs @param {XalIdxIntMap} cvaMap @param {XalIdxIntMap} toffsMap @param {boolean} isA64 @param {boolean} hasExt @param {bigint} nBt @param {XalStrList} chunks @returns {readonly unknown[]} */
function xalCollectBtblAll(iobjs, cvaMap, toffsMap, isA64, objVlists, hasExt, nBt, chunks) {
  if ((iobjs === null)) {
    const fastBytes = ((nBt === 0n) ? "" : (al_truthy(hasExt) ? null : bytesConcat(reverse(cons(xalZeros(24n), chunks)))));
    return [nBt, hasExt, fastBytes];
  } else {
    const pair = head(iobjs);
    const idx = head(pair);
    const obj = tail(pair);
    const cinfo = cons(cvaMap.get(idx), al_len(al_at(obj, 6n)));
    const btbin = ((al_len(obj) > 23n) ? al_at(obj, 23n) : "");
    const btlen = al_len(btbin);
    const ebin = al_at(obj, 14n);
    const elen = al_len(ebin);
    const r = ((btlen > 0n) ? xalCollectBtblBin(btbin, 0n, btlen, cinfo, hasExt, nBt, chunks, bytesU64(0n)) : (((!(al_truthy(al_at(obj, 2n)))) && (elen > 0n)) ? xalCollectBtblExpFallback(ebin, 0n, elen, cinfo, hasExt, nBt, chunks) : [hasExt, nBt, chunks]));
    const ext1 = al_at(r, 0n);
    const n1 = al_at(r, 1n);
    const ch1 = al_at(r, 2n);
    const barVa = xalObjBarrierVa(obj, idx, toffsMap, isA64, objVlists);
    const n2 = (al_truthy(barVa) ? al_wrap((n1 + 1n)) : n1);
    const ch2 = (
      ((barVa === null) || al_truthy(ext1))
        ? ch1
        : cons(bytesU64(barVa), cons(bytesU64(0n), cons(bytesU64(1n), ch1)))
    );
    return xalCollectBtblAll(tail(iobjs), cvaMap, toffsMap, isA64, objVlists, ext1, n2, ch2);
  }
}

/** Run the fast single-pass BTBL collector across all objects, returning entry count, external-ref flag, and optional finished bytes. */
/** @param {readonly XalIdxObjPair[]} iobjs @param {XalIdxIntMap} cvaMap @param {XalIdxIntMap} toffsMap @param {boolean} isA64 */
function xalCollectBtblFast(iobjs, cvaMap, toffsMap, isA64, objVlists) {
  const r = xalCollectBtblAll(iobjs, cvaMap, toffsMap, isA64, objVlists, null, 0n, null);
  return [al_at(r, 0n), al_at(r, 1n), al_at(r, 2n)];
}

/**
 * Pass 2a: Resolve external rel-syms-bin -> flat u64 VA string, with lazy xclo:* fallback!
 * Resolve one object's interned external symbols into a packed u64 VA table, recording any missing symbols.
 */
/** @param {string} bin @param {bigint} pos @param {bigint} n @param {XalIntMap} symVa @param {XalStrSet} missMap @param {XalStrList} missRev @param {XalStrList} vasRev @param {boolean} hadMiss @returns {readonly unknown[]} */
function xalResolveObjSymsLoop(bin, pos, n, symVa, missMap, missRev, vasRev, hadMiss) {
  if ((pos >= n)) {
    return [((vasRev === null) ? "" : bytesConcat(reverse(vasRev))), missMap, missRev, hadMiss];
  } else {
    const [sym_2, npos] = xalReadStrAt(bin, pos);
    const va = symVa.get(sym_2);
    if (al_truthy(va)) {
      return xalResolveObjSymsLoop(bin, npos, n, symVa, missMap, missRev, cons(bytesU64(va), vasRev), hadMiss);
    } else if (al_truthy(missMap.get(sym_2))) {
      return xalResolveObjSymsLoop(bin, npos, n, symVa, missMap, missRev, cons(bytesU64(0n), vasRev), true);
    } else {
      return xalResolveObjSymsLoop(bin, npos, n, symVa, mapPut(missMap, sym_2, true), cons(sym_2, missRev), cons(bytesU64(0n), vasRev), true);
    }
  }
}

/** Resolve an object's rel-syms binary against global sym-va and accumulate unresolved symbol names. */
/** @param {string} rbin @param {XalIntMap} symVa @param {XalStrSet} missMap @param {XalStrList} missRev */
function xalResolveObj(rbin, symVa, missMap, missRev) {
  const r = xalResolveObjSymsLoop(rbin, 0n, al_len(rbin), symVa, missMap, missRev, null, null);
  return [al_at(r, 0n), al_at(r, 1n), al_at(r, 2n), al_at(r, 3n)];
}

/** Resolve external symbol VA tables for all objects, tracking which objects had unresolved symbols. */
/** @param {readonly XalIdxObjPair[]} iobjs @param {XalIntMap} symVa @param {XalStrSet} missMap @param {XalStrList} missRev @param {XalIdxStrMap} vasMap @param {readonly XalIdxObjPair[]} missIobjs @returns {readonly unknown[]} */
function xalResolveAllObjsLoop(iobjs, symVa, missMap, missRev, vasMap, missIobjs) {
  if ((iobjs === null)) {
    return [vasMap, missMap, missRev, reverse(missIobjs)];
  } else {
    const pair = head(iobjs);
    const idx = head(pair);
    const rbin = al_at(tail(pair), 13n);
    if ((al_len(rbin) === 0n)) {
      return xalResolveAllObjsLoop(tail(iobjs), symVa, missMap, missRev, mapPut(vasMap, idx, ""), missIobjs);
    } else {
      const [vbin, mm2, mr2, hmiss] = xalResolveObj(rbin, symVa, missMap, missRev);
      return xalResolveAllObjsLoop(tail(iobjs), symVa, mm2, mr2, mapPut(vasMap, idx, vbin), (al_truthy(hmiss) ? cons(pair, missIobjs) : missIobjs));
    }
  }
}

/** Run Pass 2a symbol resolution across all objects to produce per-object VA tables and missing-symbol lists. */
/** @param {readonly XalIdxObjPair[]} iobjs @param {XalIntMap} symVa */
function xalResolveAllObjs(iobjs, symVa) {
  const r = xalResolveAllObjsLoop(iobjs, symVa, new Map(), null, new Map(), null);
  return [al_at(r, 0n), al_at(r, 1n), al_at(r, 2n), al_at(r, 3n)];
}

/** Check whether any unresolved symbol starts with 'xclo:', triggering lazy closure symbol registration. */
/** @param {XalStrList} syms @returns {boolean} */
function xalHasXcloSym(syms) {
  if ((syms === null)) {
    return null;
  } else {
    const s = head(syms);
    if (((al_len(s) >= 5n) && al_truthy(stringEqAt(s, 0n, "xclo:")))) {
      return true;
    } else {
      return xalHasXcloSym(tail(syms));
    }
  }
}

/** Scan xclo-defs-bin in forward object order (last-defun-wins), inserting ONLY syms needed in need-map! */
/** @param {string} xbin @param {bigint} pos @param {bigint} n @param {bigint} cva @param {bigint} cdataLen @param {XalStrSet} needMap @param {XalIntMap} symVa @returns {XalIntMap} */
function xalScanXcloDefsLoop(xbin, pos, n, cva, cdataLen, needMap, symVa) {
  if ((pos >= n)) {
    return symVa;
  } else {
    const off = xalReadU32At(xbin, pos);
    const slen = xalReadU32At(xbin, al_wrap((pos + 4n)));
    const s0 = al_wrap((pos + 8n));
    const sym_2 = xalReadSliceAt(xbin, s0, slen, "xclo def sym");
    const s1 = al_wrap((s0 + slen));
    if (((off < 0n) || (al_wrap((off + 16n)) > cdataLen))) {
      throw new Error("xclo def offset out of range");
    } else if (al_truthy(needMap.get(sym_2))) {
      return xalScanXcloDefsLoop(xbin, s1, n, cva, cdataLen, needMap, mapPut(symVa, sym_2, al_wrap((cva + off))));
    } else {
      return xalScanXcloDefsLoop(xbin, s1, n, cva, cdataLen, needMap, symVa);
    }
  }
}

/** Lazily register only the deferred xclo:* closure VAs actually referenced by relocations or exports. */
/** @param {readonly XalIdxObjPair[]} iobjs @param {XalIdxIntMap} cvaMap @param {XalStrSet} needMap @param {XalIntMap} symVa @returns {XalIntMap} */
function xalResolveLazyXclo(iobjs, cvaMap, needMap, symVa) {
  if ((iobjs === null)) {
    return symVa;
  } else {
    const pair = head(iobjs);
    const idx = head(pair);
    const obj = tail(pair);
    const xbin = al_at(obj, 15n);
    const xlen = al_len(xbin);
    if ((xlen === 0n)) {
      return xalResolveLazyXclo(tail(iobjs), cvaMap, needMap, symVa);
    } else {
      return xalResolveLazyXclo(tail(iobjs), cvaMap, needMap, xalScanXcloDefsLoop(xbin, 0n, xlen, cvaMap.get(idx), al_len(al_at(obj, 6n)), needMap, symVa));
    }
  }
}

/** Re-resolve only objects that previously missed symbols after lazy xclo:* registration populates sym-va. */
/** @param {readonly XalIdxObjPair[]} missIobjs @param {XalIntMap} symVa @param {XalIdxStrMap} vasMap @param {XalStrSet} mm @param {XalStrList} mr */
function xalReresolveMissedObjs(missIobjs, symVa, vasMap, mm, mr) {
  if ((missIobjs === null)) {
    return [vasMap, mm, mr];
  } else {
    const pair = head(missIobjs);
    const idx = head(pair);
    const rbin = al_at(tail(pair), 13n);
    const [vbin, mm2, mr2, _hm] = xalResolveObj(rbin, symVa, mm, mr);
    return xalReresolveMissedObjs(tail(missIobjs), symVa, mapPut(vasMap, idx, vbin), mm2, mr2);
  }
}

/** Verify every symbol in a list (such as init_syms) is defined in sym-va, recording any missing entries. */
/** @param {XalStrList} syms @param {XalIntMap} symVa @param {XalStrSet} missMap @param {XalStrList} missRev */
function xalCheckSymList(syms, symVa, missMap, missRev) {
  if ((syms === null)) {
    return [missMap, missRev];
  } else {
    const s = head(syms);
    if ((al_truthy(symVa.get(s)) || al_truthy(missMap.get(s)))) {
      return xalCheckSymList(tail(syms), symVa, missMap, missRev);
    } else {
      return xalCheckSymList(tail(syms), symVa, mapPut(missMap, s, true), cons(s, missRev));
    }
  }
}

/** Collect any external string symbols referenced by exports (only called when has-ext=t) */
/** @param {string} bin @param {bigint} pos @param {bigint} n @param {XalIntPair} cinfo @param {XalIntMap} symVa @param {XalStrSet} mm @param {XalStrList} mr @returns {readonly unknown[]} */
function xalCollectExtExpObj(bin, pos, n, cinfo, symVa, mm, mr) {
  if ((pos >= n)) {
    return [mm, mr];
  } else {
    const cdataVa = head(cinfo);
    const cdataLen = tail(cinfo);
    const [_fn, p1] = xalReadStrAt(bin, pos);
    const [cloV, p2] = xalReadExpVaOrSym(bin, p1, cdataVa, cdataLen, 16n);
    const [cstrV, p3] = xalReadExpVaOrSym(bin, p2, cdataVa, cdataLen, 8n);
    const _chk = xalCheckRange(bin, p3, 4n, "export arity");
    const mm1 = (
      (stringp(cloV) && (!al_truthy(symVa.get(cloV))) && (!al_truthy(mm.get(cloV))))
        ? mapPut(mm, cloV, true)
        : mm
    );
    const mr1 = (
      (stringp(cloV) && (!al_truthy(symVa.get(cloV))) && (!al_truthy(mm.get(cloV))))
        ? cons(cloV, mr)
        : mr
    );
    const mm2 = (
      (stringp(cstrV) && (!al_truthy(symVa.get(cstrV))) && (!al_truthy(mm1.get(cstrV))))
        ? mapPut(mm1, cstrV, true)
        : mm1
    );
    const mr2 = (
      (stringp(cstrV) && (!al_truthy(symVa.get(cstrV))) && (!al_truthy(mm1.get(cstrV))))
        ? cons(cstrV, mr1)
        : mr1
    );
    return xalCollectExtExpObj(bin, al_wrap((p3 + 4n)), n, cinfo, symVa, mm2, mr2);
  }
}

/** Collect unresolved external closure/cstring symbols referenced by EXPORT tables across all objects. */
/** @param {readonly XalIdxObjPair[]} iobjs @param {XalIdxIntMap} cvaMap @param {XalIntMap} symVa @param {XalStrSet} mm @param {XalStrList} mr */
function xalCollectExtExpAll(iobjs, cvaMap, symVa, mm, mr) {
  if ((iobjs === null)) {
    return [mm, mr];
  } else {
    const pair = head(iobjs);
    const idx = head(pair);
    const obj = tail(pair);
    const ebin = al_at(obj, 14n);
    const elen = al_len(ebin);
    if ((elen === 0n)) {
      return xalCollectExtExpAll(tail(iobjs), cvaMap, symVa, mm, mr);
    } else {
      const r = xalCollectExtExpObj(ebin, 0n, elen, cons(cvaMap.get(idx), al_len(al_at(obj, 6n))), symVa, mm, mr);
      return xalCollectExtExpAll(tail(iobjs), cvaMap, symVa, al_at(r, 0n), al_at(r, 1n));
    }
  }
}

/**
 * Slow-path export table builder (only used when duplicate exports OR external export syms exist!)
 * Preserves EXACT first-seen insertion order with last-defun-wins via tiny dups & dup-done maps!
 */
/** @param {string} bin @param {bigint} pos @param {bigint} n @param {XalIntPair} cinfo @param {XalVecMap} dups @param {XalStrSet} dupDone @param {XalIntMap} symVa @param {XalStrSet} mm @param {XalStrList} mr @param {XalStrList} chunks @returns {readonly unknown[]} */
function xalBuildExpsSlowObj(bin, pos, n, cinfo, dups, dupDone, symVa, mm, mr, chunks) {
  if ((pos >= n)) {
    return [dupDone, mm, mr, chunks];
  } else {
    const cdataVa = head(cinfo);
    const cdataLen = tail(cinfo);
    const [fn, p1] = xalReadStrAt(bin, pos);
    const [cloV, p2] = xalReadExpVaOrSym(bin, p1, cdataVa, cdataLen, 16n);
    const [cstrV, p3] = xalReadExpVaOrSym(bin, p2, cdataVa, cdataLen, 8n);
    const ar = xalU32ToI32(xalReadU32At(bin, p3));
    const np = al_wrap((p3 + 4n));
    const drec = dups.get(fn);
    if ((al_truthy(drec) && al_truthy(dupDone.get(fn)))) {
      return xalBuildExpsSlowObj(bin, np, n, cinfo, dups, dupDone, symVa, mm, mr, chunks);
    } else {
      const ndone = (al_truthy(drec) ? mapPut(dupDone, fn, true) : dupDone);
      const cv = (al_truthy(drec) ? al_at(drec, 0n) : cloV);
      const sv = (al_truthy(drec) ? al_at(drec, 1n) : cstrV);
      const av = (al_truthy(drec) ? al_at(drec, 2n) : ar);
      const cloVa = (stringp(cv) ? symVa.get(cv) : cv);
      const cstrVa = (stringp(sv) ? symVa.get(sv) : sv);
      if ((al_truthy(cloVa) && al_truthy(cstrVa))) {
        return xalBuildExpsSlowObj(bin, np, n, cinfo, dups, ndone, symVa, mm, mr, (
          al_truthy(mr)
            ? chunks
            : cons(bytesU64(av), cons(bytesU64(cloVa), cons(bytesU64(cstrVa), chunks)))
        ));
      } else {
        const mm1 = ((al_truthy(cstrVa) || al_truthy(mm.get(sv))) ? mm : mapPut(mm, sv, true));
        const mr1 = ((al_truthy(cstrVa) || al_truthy(mm.get(sv))) ? mr : cons(sv, mr));
        const mm2 = ((al_truthy(cloVa) || al_truthy(mm1.get(cv))) ? mm1 : mapPut(mm1, cv, true));
        const mr2 = ((al_truthy(cloVa) || al_truthy(mm1.get(cv))) ? mr1 : cons(cv, mr1));
        return xalBuildExpsSlowObj(bin, np, n, cinfo, dups, ndone, symVa, mm2, mr2, chunks);
      }
    }
  }
}

/** Build the null-terminated xa_exports_table on the slow path when duplicate exports or external refs exist. */
/** @param {readonly XalIdxObjPair[]} iobjs @param {XalIdxIntMap} cvaMap @param {boolean} hasBtbl @param {XalVecMap} dups @param {XalStrSet} dupDone @param {XalIntMap} symVa @param {XalStrSet} mm @param {XalStrList} mr @param {XalStrList} chunks @returns {readonly unknown[]} */
function xalBuildExpsSlowAll(iobjs, cvaMap, hasBtbl, dups, dupDone, symVa, mm, mr, chunks) {
  if ((iobjs === null)) {
    return [(al_truthy(mr) ? "" : bytesConcat(reverse(cons(xalExportsTermBytes(hasBtbl), chunks)))), mm, mr];
  } else {
    const pair = head(iobjs);
    const idx = head(pair);
    const obj = tail(pair);
    const ebin = al_at(obj, 14n);
    const elen = al_len(ebin);
    if ((elen === 0n)) {
      return xalBuildExpsSlowAll(tail(iobjs), cvaMap, hasBtbl, dups, dupDone, symVa, mm, mr, chunks);
    } else {
      const r = xalBuildExpsSlowObj(ebin, 0n, elen, cons(cvaMap.get(idx), al_len(al_at(obj, 6n))), dups, dupDone, symVa, mm, mr, chunks);
      return xalBuildExpsSlowAll(tail(iobjs), cvaMap, hasBtbl, dups, al_at(r, 0n), symVa, al_at(r, 1n), al_at(r, 2n), al_at(r, 3n));
    }
  }
}

/** Entrypoint for slow-path xa_exports_table construction preserving first-seen order with last-definition-wins. */
/** @param {readonly XalIdxObjPair[]} iobjs @param {readonly unknown[]} cfg @param {XalIntMap} symVa @param {XalStrSet} mm @param {XalStrList} mr */
function xalBuildExpsSlow(iobjs, cfg, symVa, mm, mr) {
  const r = xalBuildExpsSlowAll(iobjs, al_at(cfg, 0n), al_at(cfg, 2n), al_at(cfg, 1n), new Map(), symVa, mm, mr, null);
  return [al_at(r, 0n), al_at(r, 1n), al_at(r, 2n)];
}

/** Collect unresolved external closure/cstring symbols from one object's packed BTBL section. */
/** @param {string} bin @param {bigint} pos @param {bigint} n @param {XalIntPair} cinfo @param {XalIntMap} symVa @param {XalStrSet} mm @param {XalStrList} mr @returns {readonly unknown[]} */
function xalCollectExtBtblBin(bin, pos, n, cinfo, symVa, mm, mr) {
  if ((pos >= n)) {
    return [mm, mr];
  } else {
    const cdataVa = head(cinfo);
    const cdataLen = tail(cinfo);
    const [cloV, p1] = xalReadBtblVaOrSym(bin, pos, cdataVa, cdataLen, 16n);
    const [cstrV, p2] = xalReadBtblVaOrSym(bin, p1, cdataVa, cdataLen, 1n);
    const mm1 = (
      (stringp(cloV) && (!al_truthy(symVa.get(cloV))) && (!al_truthy(mm.get(cloV))))
        ? mapPut(mm, cloV, true)
        : mm
    );
    const mr1 = (
      (stringp(cloV) && (!al_truthy(symVa.get(cloV))) && (!al_truthy(mm.get(cloV))))
        ? cons(cloV, mr)
        : mr
    );
    const mm2 = (
      (stringp(cstrV) && (!al_truthy(symVa.get(cstrV))) && (!al_truthy(mm1.get(cstrV))))
        ? mapPut(mm1, cstrV, true)
        : mm1
    );
    const mr2 = (
      (stringp(cstrV) && (!al_truthy(symVa.get(cstrV))) && (!al_truthy(mm1.get(cstrV))))
        ? cons(cstrV, mr1)
        : mr1
    );
    return xalCollectExtBtblBin(bin, p2, n, cinfo, symVa, mm2, mr2);
  }
}

/** Collect unresolved external closure/cstring symbols referenced by BTBL entries across all objects. */
/** @param {readonly XalIdxObjPair[]} iobjs @param {XalIdxIntMap} cvaMap @param {XalIntMap} symVa @param {XalStrSet} mm @param {XalStrList} mr */
function xalCollectExtBtblAll(iobjs, cvaMap, symVa, mm, mr) {
  if ((iobjs === null)) {
    return [mm, mr];
  } else {
    const pair = head(iobjs);
    const idx = head(pair);
    const obj = tail(pair);
    const cinfo = cons(cvaMap.get(idx), al_len(al_at(obj, 6n)));
    const btbin = ((al_len(obj) > 23n) ? al_at(obj, 23n) : "");
    const btlen = al_len(btbin);
    const ebin = al_at(obj, 14n);
    const elen = al_len(ebin);
    if ((btlen > 0n)) {
      const r = xalCollectExtBtblBin(btbin, 0n, btlen, cinfo, symVa, mm, mr);
      return xalCollectExtBtblAll(tail(iobjs), cvaMap, symVa, al_at(r, 0n), al_at(r, 1n));
    } else if (((!(al_truthy(al_at(obj, 2n)))) && (elen > 0n))) {
      const r = xalCollectExtExpObj(ebin, 0n, elen, cinfo, symVa, mm, mr);
      return xalCollectExtBtblAll(tail(iobjs), cvaMap, symVa, al_at(r, 0n), al_at(r, 1n));
    } else {
      return xalCollectExtBtblAll(tail(iobjs), cvaMap, symVa, mm, mr);
    }
  }
}

/** Resolve and emit one object's packed BTBL records on the slow path (when external symbol refs exist). */
/** @param {string} bin @param {bigint} pos @param {bigint} n @param {XalIntPair} cinfo @param {XalIntMap} symVa @param {XalStrSet} mm @param {XalStrList} mr @param {XalStrList} chunks @returns {readonly unknown[]} */
function xalBuildBtblSlowBin(bin, pos, n, cinfo, symVa, mm, mr, chunks) {
  if ((pos >= n)) {
    return [mm, mr, chunks];
  } else {
    const cdataVa = head(cinfo);
    const cdataLen = tail(cinfo);
    const [cloV, p1] = xalReadBtblVaOrSym(bin, pos, cdataVa, cdataLen, 16n);
    const [cstrV, p2] = xalReadBtblVaOrSym(bin, p1, cdataVa, cdataLen, 1n);
    const cloVa = (stringp(cloV) ? symVa.get(cloV) : cloV);
    const cstrVa = (stringp(cstrV) ? symVa.get(cstrV) : cstrV);
    if ((al_truthy(cloVa) && al_truthy(cstrVa))) {
      return xalBuildBtblSlowBin(bin, p2, n, cinfo, symVa, mm, mr, (
        al_truthy(mr)
          ? chunks
          : cons(bytesU64(0n), cons(bytesU64(cloVa), cons(bytesU64(cstrVa), chunks)))
      ));
    } else {
      const mm1 = ((al_truthy(cstrVa) || al_truthy(mm.get(cstrV))) ? mm : mapPut(mm, cstrV, true));
      const mr1 = ((al_truthy(cstrVa) || al_truthy(mm.get(cstrV))) ? mr : cons(cstrV, mr));
      const mm2 = ((al_truthy(cloVa) || al_truthy(mm1.get(cloV))) ? mm1 : mapPut(mm1, cloV, true));
      const mr2 = ((al_truthy(cloVa) || al_truthy(mm1.get(cloV))) ? mr1 : cons(cloV, mr1));
      return xalBuildBtblSlowBin(bin, p2, n, cinfo, symVa, mm2, mr2, chunks);
    }
  }
}

/** Resolve and emit a legacy non-runtime object's EXPORT records as BTBL entries on the slow path. */
/** @param {string} bin @param {bigint} pos @param {bigint} n @param {XalIntPair} cinfo @param {XalIntMap} symVa @param {XalStrSet} mm @param {XalStrList} mr @param {XalStrList} chunks @returns {readonly unknown[]} */
function xalBuildBtblSlowExp(bin, pos, n, cinfo, symVa, mm, mr, chunks) {
  if ((pos >= n)) {
    return [mm, mr, chunks];
  } else {
    const cdataVa = head(cinfo);
    const cdataLen = tail(cinfo);
    const [_fn, p1] = xalReadStrAt(bin, pos);
    const [cloV, p2] = xalReadBtblVaOrSym(bin, p1, cdataVa, cdataLen, 16n);
    const [cstrV, p3] = xalReadBtblVaOrSym(bin, p2, cdataVa, cdataLen, 1n);
    const _chk = xalCheckRange(bin, p3, 4n, "btbl slow fallback arity");
    const np = al_wrap((p3 + 4n));
    const cloVa = (stringp(cloV) ? symVa.get(cloV) : cloV);
    const cstrVa = (stringp(cstrV) ? symVa.get(cstrV) : cstrV);
    if ((al_truthy(cloVa) && al_truthy(cstrVa))) {
      return xalBuildBtblSlowExp(bin, np, n, cinfo, symVa, mm, mr, (
        al_truthy(mr)
          ? chunks
          : cons(bytesU64(0n), cons(bytesU64(cloVa), cons(bytesU64(cstrVa), chunks)))
      ));
    } else {
      const mm1 = ((al_truthy(cstrVa) || al_truthy(mm.get(cstrV))) ? mm : mapPut(mm, cstrV, true));
      const mr1 = ((al_truthy(cstrVa) || al_truthy(mm.get(cstrV))) ? mr : cons(cstrV, mr));
      const mm2 = ((al_truthy(cloVa) || al_truthy(mm1.get(cloV))) ? mm1 : mapPut(mm1, cloV, true));
      const mr2 = ((al_truthy(cloVa) || al_truthy(mm1.get(cloV))) ? mr1 : cons(cloV, mr1));
      return xalBuildBtblSlowExp(bin, np, n, cinfo, symVa, mm2, mr2, chunks);
    }
  }
}

/** Build the null-terminated BTBL section across all objects on the slow path when external BTBL symbol refs exist. */
/** @param {readonly XalIdxObjPair[]} iobjs @param {XalIdxIntMap} cvaMap @param {XalIdxIntMap} toffsMap @param {boolean} isA64 @param {XalIntMap} symVa @param {XalStrSet} mm @param {XalStrList} mr @param {XalStrList} chunks @returns {readonly unknown[]} */
function xalBuildBtblSlowAll(iobjs, cvaMap, toffsMap, isA64, objVlists, symVa, mm, mr, chunks) {
  if ((iobjs === null)) {
    return [(al_truthy(mr) ? "" : bytesConcat(reverse(cons(xalZeros(24n), chunks)))), mm, mr];
  } else {
    const pair = head(iobjs);
    const idx = head(pair);
    const obj = tail(pair);
    const cinfo = cons(cvaMap.get(idx), al_len(al_at(obj, 6n)));
    const btbin = ((al_len(obj) > 23n) ? al_at(obj, 23n) : "");
    const btlen = al_len(btbin);
    const ebin = al_at(obj, 14n);
    const elen = al_len(ebin);
    const r = ((btlen > 0n) ? xalBuildBtblSlowBin(btbin, 0n, btlen, cinfo, symVa, mm, mr, chunks) : (((!(al_truthy(al_at(obj, 2n)))) && (elen > 0n)) ? xalBuildBtblSlowExp(ebin, 0n, elen, cinfo, symVa, mm, mr, chunks) : [mm, mr, chunks]));
    const mm1 = al_at(r, 0n);
    const mr1 = al_at(r, 1n);
    const ch1 = al_at(r, 2n);
    const barVa = xalObjBarrierVa(obj, idx, toffsMap, isA64, objVlists);
    const ch2 = (
      ((barVa === null) || al_truthy(mr1))
        ? ch1
        : cons(bytesU64(barVa), cons(bytesU64(0n), cons(bytesU64(1n), ch1)))
    );
    return xalBuildBtblSlowAll(tail(iobjs), cvaMap, toffsMap, isA64, objVlists, symVa, mm1, mr1, ch2);
  }
}

/** Entrypoint for slow-path BTBL construction resolving external symbol references and appending per-object barriers. */
/** @param {readonly XalIdxObjPair[]} iobjs @param {readonly unknown[]} cfg @param {XalIntMap} symVa @param {XalStrSet} mm @param {XalStrList} mr */
function xalBuildBtblSlow(iobjs, cfg, symVa, mm, mr) {
  const r = xalBuildBtblSlowAll(iobjs, al_at(cfg, 0n), al_at(cfg, 1n), al_at(cfg, 2n), al_at(cfg, 3n), symVa, mm, mr, null);
  return [al_at(r, 0n), al_at(r, 1n), al_at(r, 2n)];
}

/** Take at most the first k elements from a list (used to bound missing-symbol diagnostics). */
/** @template A @param {readonly A[]} xs @param {bigint} k @param {readonly A[]} acc @returns {readonly A[]} */
function xalTakeN(xs, k, acc) {
  if (((xs === null) || (k <= 0n))) {
    return reverse(acc);
  } else {
    return xalTakeN(tail(xs), al_wrap((k - 1n)), cons(head(xs), acc));
  }
}

/** Format up to 20 unresolved symbol names (plus remaining count) into a link error message. */
/** @param {XalStrList} missList @returns {string} */
function xalFormatMissing(missList) {
  const tot = xalListLen(missList);
  const prev = stringJoin(xalTakeN(missList, 20n, null), ", ");
  const more = ((tot > 20n) ? (" (+" + al_str(al_wrap((tot - 20n))) + " more)") : "");
  return bytesConcat(["Unresolved symbols (", al_str(tot), "): ", prev, more]);
}

/**
 * Pass 2b: Per-object and split-slice relocation patching (local bit31 or packed external VA index)
 * Resolve a local relocation from its section VA, or index the packed external VA table directly.
 */
/** @param {bigint} tc @param {readonly bigint[]} baseVas @param {string} vasBin */
function xalResolveTarget(tc, baseVas, vasBin) {
  if ((tc >= 2147483648n)) {
    const bva = al_at(baseVas, ((tc >> 29n) & 3n));
    if ((bva === 0n)) {
      return null;
    } else {
      return al_wrap((bva + (tc & 536870911n)));
    }
  } else if ((tc < (al_len(vasBin) >> 3n))) {
    return bytesU64At(vasBin, al_wrap((tc << 3n)));
  } else {
    throw new Error("Relocation symbol index out of bounds");
  }
}

/** Apply sorted x86-64 PC-relative relocations. The bias translates object offsets into a job's text slice. */
/** @param {string} tbytes @param {bigint} tlim @param {bigint} pcBase @param {string} relBin @param {bigint} pos @param {bigint} rend @param {readonly bigint[]} baseVas @param {string} vasBin @param {bigint} bias @param {bigint} prev @param {XalStrList} chunks @param {string} objId @returns {readonly unknown[]} */
function xalPatchTextLoop(tbytes, tlim, pcBase, relBin, pos, rend, baseVas, vasBin, bias, prev, chunks, objId) {
  if ((pos >= rend)) {
    const c2 = ((prev < tlim) ? cons(al_sub(tbytes, prev, tlim), chunks) : chunks);
    return [bytesConcat(reverse(c2)), null];
  } else {
    const relOff = al_wrap((bytesU32At(relBin, pos) - bias));
    const end = al_wrap((relOff + 4n));
    if ((end > tlim)) {
      return [null, ("Object " + objId + ": TEXT_REL32 offset out of range")];
    } else if ((relOff < prev)) {
      return [null, ("Object " + objId + ": overlapping or unsorted TEXT_REL32")];
    } else {
      const tc = bytesU32At(relBin, al_wrap((pos + 4n)));
      const tva = xalResolveTarget(tc, baseVas, vasBin);
      if ((tva === null)) {
        return [null, ("Object " + objId + ": local relocation targets unallocated section")];
      } else {
        const rel = al_wrap((tva - al_wrap((pcBase + relOff))));
        if (((rel < -2147483648n) || (rel > 2147483647n))) {
          return [null, ("Object " + objId + ": TEXT_REL32 overflow")];
        } else {
          const c1 = ((relOff > prev) ? cons(al_sub(tbytes, prev, relOff), chunks) : chunks);
          const c2 = cons(bytesU32(rel), c1);
          return xalPatchTextLoop(tbytes, tlim, pcBase, relBin, al_wrap((pos + 8n)), rend, baseVas, vasBin, bias, end, c2, objId);
        }
      }
    }
  }
}

/** Apply sorted AArch64 relocations (CALL26/JUMP26 with veneers, ADRP+ADD ADR21, and ABS64) to a .text slice. */
/** @param {string} tbytes @param {bigint} tlim @param {bigint} textVa @param {string} relBin @param {bigint} pos @param {bigint} rend @param {readonly bigint[]} baseVas @param {string} vasBin @param {bigint} thresh @param {bigint} bias @param {bigint} prev @param {XalStrList} chunks @param {string} objId @returns {readonly unknown[]} */
function xalPatchTextA64Loop(tbytes, tlim, textVa, relBin, pos, rend, baseVas, vasBin, veneerMap, thresh, bias, prev, chunks, objId) {
  if ((pos >= rend)) {
    const c2 = ((prev < tlim) ? cons(al_sub(tbytes, prev, tlim), chunks) : chunks);
    return [bytesConcat(reverse(c2)), null];
  } else {
    const rawOff = bytesU32At(relBin, pos);
    const kind = (rawOff >> 29n);
    const relOff = al_wrap(((rawOff & 536870911n) - bias));
    const end = al_wrap((relOff + ((kind >= 2n) ? 8n : 4n)));
    if ((kind > 3n)) {
      return [null, ("Object " + objId + ": unknown AArch64 relocation kind")];
    } else if (((kind < 3n) && (!(((rawOff & 536870911n) & 3n) === 0n)))) {
      return [null, ("Object " + objId + ": unaligned AArch64 text relocation")];
    } else if ((end > tlim)) {
      return [null, ("Object " + objId + ": AArch64 text relocation offset out of range")];
    } else if ((relOff < prev)) {
      return [null, ("Object " + objId + ": overlapping or unsorted AArch64 text relocation")];
    } else {
      const tc = bytesU32At(relBin, al_wrap((pos + 4n)));
      const tva = xalResolveTarget(tc, baseVas, vasBin);
      if ((tva === null)) {
        return [null, ("Object " + objId + ": local relocation targets unallocated section")];
      } else {
        const pc = al_wrap((textVa + relOff));
        const c1 = ((relOff > prev) ? cons(al_sub(tbytes, prev, relOff), chunks) : chunks);
        if ((kind < 2n)) {
          const rawD = al_wrap((tva - pc));
          const useV = xalA64OutsideThresh(rawD, thresh);
          const effTva = (al_truthy(useV) ? (al_truthy(veneerMap) ? veneerMap.get(tva) : null) : tva);
          if ((effTva === null)) {
            return [null, ("Object " + objId + ": missing AArch64 veneer for target")];
          } else {
            const delta = (al_truthy(useV) ? al_wrap((effTva - pc)) : rawD);
            if (((!((delta & 3n) === 0n)) || (delta < -134217728n) || (delta > 134217724n))) {
              return [null, ("Object " + objId + ": AArch64 CALL26/JUMP26 overflow")];
            } else {
              const baseOp = ((kind === 0n) ? 2483027968n : 335544320n);
              const word = (baseOp | ((delta >> 2n) & 67108863n));
              const c2 = cons(bytesU32(word), c1);
              return xalPatchTextA64Loop(tbytes, tlim, textVa, relBin, al_wrap((pos + 8n)), rend, baseVas, vasBin, veneerMap, thresh, bias, end, c2, objId);
            }
          }
        } else if ((kind === 2n)) {
          const w0 = bytesU32At(tbytes, relOff);
          const w1 = bytesU32At(tbytes, al_wrap((relOff + 4n)));
          const rd = (w0 & 31n);
          if ((!(((w0 & 2667577344n) === 2415919104n) &&
            ((w1 & 4290772992n) === 2432696320n) &&
            ((w1 & 31n) === rd) &&
            (((w1 >> 5n) & 31n) === rd) &&
            (!(rd === 31n))))) {
            return [null, ("Object " + objId + ": invalid AArch64 ADR21 template or rd=31")];
          } else {
            const pdelta = al_wrap(((tva >> 12n) - (pc >> 12n)));
            if (((pdelta < -1048576n) || (pdelta > 1048575n))) {
              return [null, ("Object " + objId + ": AArch64 ADR21 overflow")];
            } else {
              const immlo = (pdelta & 3n);
              const immhi = ((pdelta >> 2n) & 524287n);
              const adrpW = (2415919104n | (al_wrap((immlo << 29n)) | (al_wrap((immhi << 5n)) | rd)));
              const lo12 = (tva & 4095n);
              const addW = (2432696320n | (al_wrap((lo12 << 10n)) | (al_wrap((rd << 5n)) | rd)));
              const c2 = cons((bytesU32(adrpW) + bytesU32(addW)), c1);
              return xalPatchTextA64Loop(tbytes, tlim, textVa, relBin, al_wrap((pos + 8n)), rend, baseVas, vasBin, veneerMap, thresh, bias, end, c2, objId);
            }
          }
        } else {
          const c2 = cons(bytesU64(tva), c1);
          return xalPatchTextA64Loop(tbytes, tlim, textVa, relBin, al_wrap((pos + 8n)), rend, baseVas, vasBin, veneerMap, thresh, bias, end, c2, objId);
        }
      }
    }
  }
}

/** Apply sorted 64-bit absolute relocations (CDATA_REL64) to a .cdata buffer. */
/** @param {string} cbytes @param {bigint} clen @param {string} relBin @param {bigint} pos @param {bigint} rlen @param {readonly bigint[]} baseVas @param {string} vasBin @param {bigint} prev @param {XalStrList} chunks @param {string} objId @returns {readonly unknown[]} */
function xalPatchCdataLoop(cbytes, clen, relBin, pos, rlen, baseVas, vasBin, prev, chunks, objId) {
  if ((pos >= rlen)) {
    const c2 = ((prev < clen) ? cons(al_sub(cbytes, prev, clen), chunks) : chunks);
    return [bytesConcat(reverse(c2)), null];
  } else {
    const relOff = bytesU32At(relBin, pos);
    const tc = bytesU32At(relBin, al_wrap((pos + 4n)));
    if (((relOff < 0n) || (al_wrap((relOff + 8n)) > clen))) {
      return [null, ("Object " + objId + ": CDATA_REL64 offset out of range")];
    } else if ((relOff < prev)) {
      return [null, ("Object " + objId + ": overlapping or unsorted CDATA_REL64")];
    } else {
      const tva = xalResolveTarget(tc, baseVas, vasBin);
      if ((tva === null)) {
        return [null, ("Object " + objId + ": local relocation targets unallocated section")];
      } else {
        const c1 = ((relOff > prev) ? cons(al_sub(cbytes, prev, relOff), chunks) : chunks);
        const c2 = cons(bytesU64(tva), c1);
        return xalPatchCdataLoop(cbytes, clen, relBin, al_wrap((pos + 8n)), rlen, baseVas, vasBin, al_wrap((relOff + 8n)), c2, objId);
      }
    }
  }
}

/** Patch a job's private .text slice using object-relative relocation offsets and the original section bases. */
/** @param {string} tb @param {string} tr @param {bigint} rstart @param {bigint} rend @param {bigint} bias @param {readonly bigint[]} bvas @param {string} vasBin @param {string} oid @returns {readonly unknown[]} */
function xalPatchJobText(tb, tr, rstart, rend, bias, bvas, vasBin, a64Cfg, oid) {
  if ((rstart === rend)) {
    return [tb, null];
  } else {
    const textVa = al_wrap((al_at(bvas, 0n) + bias));
    const tlim = al_len(tb);
    if (al_truthy(a64Cfg)) {
      return xalPatchTextA64Loop(tb, tlim, textVa, tr, rstart, rend, bvas, vasBin, al_at(a64Cfg, 0n), al_at(a64Cfg, 1n), bias, 0n, null, oid);
    } else {
      return xalPatchTextLoop(tb, tlim, al_wrap((textVa + 4n)), tr, rstart, rend, bvas, vasBin, bias, 0n, null, oid);
    }
  }
}

/**
 * Patch job vec (11 slots):
 * kind=0 (whole obj): #(0 idx tb tr cb cr bvas vbin oid work-size a64-cfg)
 * kind=1 (text slice): #(1 key tb tr (vec text-bias r0 r1) nil bvas vbin oid work-size a64-cfg)
 * kind=2 (cdata only): #(2 key nil nil cb cr bvas vbin oid work-size a64-cfg)
 * Execute one relocation-patching job (whole object, split .text slice, or .cdata-only) inside a temporary arena.
 */
/** @param {readonly unknown[]} job @returns {readonly unknown[]} */
function xalExecPatchJob(job) {
  {
    // with-arena
    const kind = al_at(job, 0n);
    const key = al_at(job, 1n);
    const bvas = al_at(job, 6n);
    const vasBin = al_at(job, 7n);
    const _vasCheck = (((al_len(vasBin) & 7n) === 0n) ? null : (() => { throw new Error("Truncated u64 table"); })());
    const oid = al_at(job, 8n);
    const a64Cfg = al_vec_get_or(job, 10n, null);
    if ((kind === 0n)) {
      const tb = al_at(job, 2n);
      const tr = al_at(job, 3n);
      const cb = al_at(job, 4n);
      const cr = al_at(job, 5n);
      const ptRes = xalPatchJobText(tb, tr, 0n, al_len(tr), 0n, bvas, vasBin, a64Cfg, oid);
      if (al_truthy(al_at(ptRes, 1n))) {
        return [sym("err"), key, al_at(ptRes, 1n)];
      } else {
        const pcRes = (
          (al_len(cr) === 0n)
            ? [cb, null]
            : xalPatchCdataLoop(cb, al_len(cb), cr, 0n, al_len(cr), bvas, vasBin, 0n, null, oid)
        );
        if (al_truthy(al_at(pcRes, 1n))) {
          return [sym("err"), key, al_at(pcRes, 1n)];
        } else {
          return [sym("ok"), key, cons(al_at(ptRes, 0n), al_at(pcRes, 0n))];
        }
      }
    } else if ((kind === 1n)) {
      const tb = al_at(job, 2n);
      const tr = al_at(job, 3n);
      const rng = al_at(job, 4n);
      const ptRes = xalPatchJobText(tb, tr, al_at(rng, 1n), al_at(rng, 2n), al_at(rng, 0n), bvas, vasBin, a64Cfg, oid);
      if (al_truthy(al_at(ptRes, 1n))) {
        return [sym("err"), key, al_at(ptRes, 1n)];
      } else {
        return [sym("ok"), key, al_at(ptRes, 0n)];
      }
    } else {
      const cb = al_at(job, 4n);
      const cr = al_at(job, 5n);
      const pcRes = xalPatchCdataLoop(cb, al_len(cb), cr, 0n, al_len(cr), bvas, vasBin, 0n, null, oid);
      if (al_truthy(al_at(pcRes, 1n))) {
        return [sym("err"), key, al_at(pcRes, 1n)];
      } else {
        return [sym("ok"), key, al_at(pcRes, 0n)];
      }
    }
  }
}

/** Actor worker loop receiving relocation patch jobs and returning tagged patched byte chunks until nil shutdown. */
/** @param {Pid} parent @caps !actors */
function xalPatchWorkerLoop(parent) {
  const cont = (() => {
    const __xar_msg = recv(); // recv-match
    if ((__xar_msg === null)) {
      return null;
    }
    const job = __xar_msg;
    send(parent, cons(self(), xalExecPatchJob(job)));
    return true;
  })();
  if (al_truthy(cont)) {
    return xalPatchWorkerLoop(parent);
  } else {
    return null;
  }
}

/** Coordinator loop collecting parallel relocation patch results and draining workers cleanly on completion or error. */
/** @param {XalVecList} remJobs @param {bigint} pending @param {ReadonlyMap<bigint, unknown>} pmap @caps !actors */
function xalPatchPoolLoop(remJobs, pending, pmap, firstErr) {
  if ((pending <= 0n)) {
    return [pmap, firstErr];
  } else {
    const wrap = recv();
    const wpid = head(wrap);
    const res = tail(wrap);
    const tag = al_at(res, 0n);
    const key = al_at(res, 1n);
    const npmap = (al_eq(tag, sym("ok")) ? mapPut(pmap, key, al_at(res, 2n)) : pmap);
    const nerr = ((al_eq(tag, sym("err")) && (firstErr === null)) ? al_at(res, 2n) : firstErr);
    if (((remJobs === null) || al_truthy(nerr))) {
      send(wpid, null);
      return xalPatchPoolLoop(remJobs, al_wrap((pending - 1n)), npmap, nerr);
    } else {
      send(wpid, head(remJobs));
      return xalPatchPoolLoop(tail(remJobs), pending, npmap, nerr);
    }
  }
}

/** Run relocation patch jobs sequentially when workers <= 1 or only one job exists. */
/** @param {XalVecList} jobs @param {ReadonlyMap<bigint, unknown>} pmap */
function xalPatchSeqLoop(jobs, pmap) {
  if ((jobs === null)) {
    return [pmap, null];
  } else {
    const res = xalExecPatchJob(head(jobs));
    if (al_eq(al_at(res, 0n), sym("err"))) {
      return [null, al_at(res, 2n)];
    } else {
      return xalPatchSeqLoop(tail(jobs), mapPut(pmap, al_at(res, 1n), al_at(res, 2n)));
    }
  }
}

/** Spawn n actor workers for parallel relocation patching. */
/** @param {Pid} parent @param {bigint} n @param {readonly Pid[]} acc @caps !actors @returns {readonly Pid[]} */
function xalSpawnPatchWorkers(parent, n, acc) {
  if ((n <= 0n)) {
    return acc;
  } else {
    return xalSpawnPatchWorkers(parent, al_wrap((n - 1n)), cons(spawn(xalPatchWorkerLoop, [parent]), acc));
  }
}

/** Sum relocation work bytes across patch jobs to avoid actor-spawn overhead on small links. */
/** @param {XalVecList} jobs @param {bigint} acc @returns {bigint} */
function xalSumPatchWork(jobs, acc) {
  if ((jobs === null)) {
    return acc;
  } else {
    return xalSumPatchWork(tail(jobs), al_wrap((acc + al_at(head(jobs), 9n))));
  }
}

/** Execute relocation patch jobs sequentially for small links (<256 KiB reloc work) or across a work-stealing LPT actor pool. */
/** @param {XalVecList} jobs @param {bigint} workers @caps !actors */
function xalRunPatchJobs(jobs, workers) {
  if ((jobs === null)) {
    return [new Map(), null];
  } else if (((workers <= 1n) || (tail(jobs) === null) || (xalSumPatchWork(jobs, 0n) < 262144n))) {
    return xalPatchSeqLoop(jobs, new Map());
  } else {
    const sorted = xalSortVdesc(jobs, 9n);
    const nw = xalMin2(workers, xalListLen(sorted));
    const pids = xalSpawnPatchWorkers(self(), nw, null);
    const [rem, pend] = xalDispatchInit(pids, sorted, 0n);
    return xalPatchPoolLoop(rem, pend, new Map(), null);
  }
}

/** Split huge .text (>= 32KB rel32 = 4096 relocs) into 4 parallel slices across workers! */
/** @param {readonly XalIdxObjPair[]} iobjs @param {XalIdxIntMap} toffsMap @param {XalIdxIntMap} gvaMap @param {XalIdxIntMap} mvaMap @param {XalIdxIntMap} cvaMap @param {XalIdxStrMap} vasMap @param {bigint} workers @param {XalVecList} acc @returns {XalVecList} */
function xalBuildPatchJobs(iobjs, toffsMap, gvaMap, mvaMap, cvaMap, vasMap, workers, a64Cfg, acc) {
  if ((iobjs === null)) {
    return reverse(acc);
  } else {
    const pair = head(iobjs);
    const idx = head(pair);
    const obj = tail(pair);
    const tr = al_at(obj, 11n);
    const cr = al_at(obj, 12n);
    const trlen = al_len(tr);
    const crlen = al_len(cr);
    const work = al_wrap((trlen + crlen));
    if ((work === 0n)) {
      return xalBuildPatchJobs(tail(iobjs), toffsMap, gvaMap, mvaMap, cvaMap, vasMap, workers, a64Cfg, acc);
    } else {
      const bvas = [al_wrap((4194304n + toffsMap.get(idx))), gvaMap.get(idx), mvaMap.get(idx), cvaMap.get(idx)];
      const tb = al_at(obj, 3n);
      const cb = al_at(obj, 6n);
      const vbin = vasMap.get(idx);
      const oid = al_at(obj, 0n);
      const basek = al_wrap((idx << 3n));
      const jobA64 = (al_truthy(a64Cfg) ? [(al_at(a64Cfg, 0n)).get(idx), al_at(a64Cfg, 1n)] : null);
      if (((workers > 1n) && (trlen >= 32768n))) {
        const tlen = al_len(tb);
        const q1 = ((trlen >> 2n) & -8n);
        const q2 = ((trlen >> 1n) & -8n);
        const q3 = (al_wrap((q2 + q1)) & -8n);
        const r1 = xalReadU32At(tr, q1);
        const r2 = xalReadU32At(tr, q2);
        const r3 = xalReadU32At(tr, q3);
        const o1 = (al_truthy(a64Cfg) ? (r1 & 536870911n) : r1);
        const o2 = (al_truthy(a64Cfg) ? (r2 & 536870911n) : r2);
        const o3 = (al_truthy(a64Cfg) ? (r3 & 536870911n) : r3);
        if (((o1 <= o2) && (o2 <= o3) && (o3 <= tlen))) {
          const j0 = [
            1n,
            al_wrap((basek + 1n)),
            al_sub(tb, 0n, o1),
            al_sub(tr, 0n, q1),
            [0n, 0n, q1],
            null,
            bvas,
            vbin,
            oid,
            q1,
            jobA64
          ];
          const j1 = [
            1n,
            al_wrap((basek + 2n)),
            al_sub(tb, o1, o2),
            al_sub(tr, q1, q2),
            [o1, 0n, al_wrap((q2 - q1))],
            null,
            bvas,
            vbin,
            oid,
            al_wrap((q2 - q1)),
            jobA64
          ];
          const j2 = [
            1n,
            al_wrap((basek + 3n)),
            al_sub(tb, o2, o3),
            al_sub(tr, q2, q3),
            [o2, 0n, al_wrap((q3 - q2))],
            null,
            bvas,
            vbin,
            oid,
            al_wrap((q3 - q2)),
            jobA64
          ];
          const j3 = [
            1n,
            al_wrap((basek + 4n)),
            al_sub(tb, o3, tlen),
            al_sub(tr, q3, trlen),
            [o3, 0n, al_wrap((trlen - q3))],
            null,
            bvas,
            vbin,
            oid,
            al_wrap((trlen - q3)),
            jobA64
          ];
          const a1 = cons(j3, cons(j2, cons(j1, cons(j0, acc))));
          const a2 = (
            (crlen > 0n)
              ? cons([2n, al_wrap((basek + 5n)), null, null, cb, cr, bvas, vbin, oid, crlen, jobA64], a1)
              : a1
          );
          return xalBuildPatchJobs(tail(iobjs), toffsMap, gvaMap, mvaMap, cvaMap, vasMap, workers, a64Cfg, a2);
        } else {
          const job = [0n, basek, tb, tr, cb, cr, bvas, vbin, oid, work, jobA64];
          return xalBuildPatchJobs(tail(iobjs), toffsMap, gvaMap, mvaMap, cvaMap, vasMap, workers, a64Cfg, cons(job, acc));
        }
      } else {
        const job = [0n, basek, tb, tr, cb, cr, bvas, vbin, oid, work, jobA64];
        return xalBuildPatchJobs(tail(iobjs), toffsMap, gvaMap, mvaMap, cvaMap, vasMap, workers, a64Cfg, cons(job, acc));
      }
    }
  }
}

/**
 * Final chunk assembly helpers (only ~250 whole-section chunks!)
 * Assemble aligned patched .text buffers (reassembling 4-way split slices) and AArch64 veneer islands in order.
 */
/** @param {readonly XalIdxObjPair[]} iobjs @param {XalIdxIntMap} toffsMap @param {bigint} curOff @param {ReadonlyMap<bigint, unknown>} pmap @param {boolean} isA64 @param {XalStrList} chunks */
function xalEmitTextsPatched(iobjs, toffsMap, curOff, pmap, isA64, objVlists, chunks) {
  if ((iobjs === null)) {
    return [curOff, chunks];
  } else {
    const pair = head(iobjs);
    const idx = head(pair);
    const obj = tail(pair);
    const objOff = toffsMap.get(idx);
    const pad = al_wrap((objOff - curOff));
    const c0 = ((pad > 0n) ? cons((al_truthy(isA64) ? xalA64Nops(pad) : xalNops(pad)), chunks) : chunks);
    const basek = al_wrap((idx << 3n));
    const s0 = pmap.get(al_wrap((basek + 1n)));
    const tlen = al_len(al_at(obj, 3n));
    const c1 = (
      al_truthy(s0)
        ? (() => {
          const s1 = pmap.get(al_wrap((basek + 2n)));
          const s2 = pmap.get(al_wrap((basek + 3n)));
          const s3 = pmap.get(al_wrap((basek + 4n)));
          return cons(s3, cons(s2, cons(s1, cons(s0, c0))));
        })()
        : (() => {
          const pr = pmap.get(basek);
          const tb = (al_truthy(pr) ? head(pr) : al_at(obj, 3n));
          if ((tlen > 0n)) {
            return cons(tb, c0);
          } else {
            return c0;
          }
        })()
    );
    const endOff = al_wrap((objOff + tlen));
    const vlist = (al_truthy(isA64) ? (al_truthy(objVlists) ? objVlists.get(idx) : null) : null);
    if (al_truthy(vlist)) {
      const [toffV, c2] = xalEmitA64Veneers(vlist, endOff, c1);
      return xalEmitTextsPatched(tail(iobjs), toffsMap, toffV, pmap, isA64, objVlists, c2);
    } else {
      return xalEmitTextsPatched(tail(iobjs), toffsMap, endOff, pmap, isA64, objVlists, c1);
    }
  }
}

/** Emit x86-64 relative CALL instructions for each unit init routine followed by leave/ret in xa_init_program. */
/** @param {XalStrList} initSyms @param {bigint} curOff @param {XalIntMap} symVa @param {XalStrList} chunks */
function xalEmitInitCalls(initSyms, curOff, symVa, chunks) {
  if ((initSyms === null)) {
    return [al_wrap((curOff + 2n)), cons(xalBytesOf([201n, 195n]), chunks), null];
  } else {
    const isym = head(initSyms);
    const tva = symVa.get(isym);
    const rel = al_wrap((tva - al_wrap((4194304n + al_wrap((curOff + 5n))))));
    if (((rel < -2147483648n) || (rel > 2147483647n))) {
      return [0n, null, ("xa_init_program TEXT_REL32 overflow for " + isym)];
    } else {
      return xalEmitInitCalls(tail(initSyms), al_wrap((curOff + 5n)), symVa, cons(bytesU32(rel), cons(bytesByte(232n), chunks)));
    }
  }
}

/** Emit AArch64 BL calls (via veneers when out of range) for each unit init routine plus epilogue in xa_init_program. */
/** @param {XalStrList} initSyms @param {bigint} curOff @param {XalIntMap} symVa @param {bigint} veneerThresh @param {XalStrList} chunks */
function xalEmitInitCallsA64(initSyms, curOff, symVa, veneerMap, veneerThresh, chunks) {
  if ((initSyms === null)) {
    const c1 = cons(bytesU32(3596551104n), cons(bytesU32(2831252477n), cons(bytesU32(2432697279n), chunks)));
    return [al_wrap((curOff + 12n)), c1, null];
  } else {
    const isym = head(initSyms);
    const tva = symVa.get(isym);
    const pc = al_wrap((4194304n + curOff));
    const rawD = al_wrap((tva - pc));
    const absD = ((rawD < 0n) ? al_wrap((0n - rawD)) : rawD);
    const useV = al_bool((absD >= veneerThresh));
    const effTva = (al_truthy(useV) ? (al_truthy(veneerMap) ? veneerMap.get(tva) : null) : tva);
    if ((effTva === null)) {
      return [0n, null, ("xa_init_program AArch64 veneer missing for " + isym)];
    } else {
      const delta = al_wrap((effTva - pc));
      if (((!((delta & 3n) === 0n)) || (delta < -134217728n) || (delta > 134217724n))) {
        return [0n, null, ("xa_init_program AArch64 CALL26 overflow for " + isym)];
      } else {
        const word = (2483027968n | ((delta >> 2n) & 67108863n));
        return xalEmitInitCallsA64(tail(initSyms), al_wrap((curOff + 4n)), symVa, veneerMap, veneerThresh, cons(bytesU32(word), chunks));
      }
    }
  }
}

/** Emit 16-byte AArch64 x16 absolute-branch veneer trampolines (movz/movk/movk/br x16) for each target VA. */
/** @param {XalIntList} tvas @param {bigint} curOff @param {XalStrList} chunks */
function xalEmitA64Veneers(tvas, curOff, chunks) {
  if ((tvas === null)) {
    return [curOff, chunks];
  } else {
    const tva = head(tvas);
    const w0 = (3531603984n | al_wrap(((tva & 65535n) << 5n)));
    const w1 = (4070572048n | al_wrap((((tva >> 16n) & 65535n) << 5n)));
    const w2 = (4072669200n | al_wrap((((tva >> 32n) & 65535n) << 5n)));
    const w3 = 3592356352n;
    const c1 = cons(bytesU32(w3), cons(bytesU32(w2), cons(bytesU32(w1), cons(bytesU32(w0), chunks))));
    return xalEmitA64Veneers(tail(tvas), al_wrap((curOff + 16n)), c1);
  }
}

/** Assemble 8-byte-aligned patched .cdata sections into the ELF data segment chunk list. */
/** @param {readonly XalIdxObjPair[]} iobjs @param {bigint} curDlen @param {ReadonlyMap<bigint, unknown>} pmap @param {XalStrList} chunks */
function xalEmitCdatasPatched(iobjs, curDlen, pmap, chunks) {
  if ((iobjs === null)) {
    return [curDlen, chunks];
  } else {
    const pair = head(iobjs);
    const idx = head(pair);
    const obj = tail(pair);
    const basek = al_wrap((idx << 3n));
    const cOnly = pmap.get(al_wrap((basek + 5n)));
    const pr = (al_truthy(cOnly) ? null : pmap.get(basek));
    const cb = (al_truthy(cOnly) ? cOnly : (al_truthy(pr) ? tail(pr) : al_at(obj, 6n)));
    const clen = al_len(cb);
    const cdefs = al_at(obj, 10n);
    const crels = al_at(obj, 12n);
    const xdefs = al_at(obj, 15n);
    if (((clen === 0n) && (al_len(cdefs) === 0n) && (al_len(xdefs) === 0n) && (al_len(crels) === 0n))) {
      return xalEmitCdatasPatched(tail(iobjs), curDlen, pmap, chunks);
    } else {
      const pad = xalAlignPad(curDlen, 8n);
      const c0 = ((pad > 0n) ? cons(xalZeros(pad), chunks) : chunks);
      const c1 = ((clen > 0n) ? cons(cb, c0) : c0);
      return xalEmitCdatasPatched(tail(iobjs), al_wrap((curDlen + al_wrap((pad + clen)))), pmap, c1);
    }
  }
}

/** Assemble 8-byte-aligned .gdata or .mdata sections into the ELF data segment chunk list. */
/** @param {readonly XalIdxObjPair[]} iobjs @param {bigint} byteSlot @param {bigint} defSlot @param {bigint} curDlen @param {XalStrList} chunks */
function xalEmitGmdatas(iobjs, byteSlot, defSlot, curDlen, chunks) {
  if ((iobjs === null)) {
    return [curDlen, chunks];
  } else {
    const obj = tail(head(iobjs));
    const b = al_at(obj, byteSlot);
    const blen = al_len(b);
    const defs = al_at(obj, defSlot);
    if (((blen === 0n) && (al_len(defs) === 0n))) {
      return xalEmitGmdatas(tail(iobjs), byteSlot, defSlot, curDlen, chunks);
    } else {
      const pad = xalAlignPad(curDlen, 8n);
      const c0 = ((pad > 0n) ? cons(xalZeros(pad), chunks) : chunks);
      const c1 = ((blen > 0n) ? cons(b, c0) : c0);
      return xalEmitGmdatas(tail(iobjs), byteSlot, defSlot, al_wrap((curDlen + al_wrap((pad + blen)))), c1);
    }
  }
}

/** Sum total packed 8-byte relocation entries across all objects for link statistics. */
/** @param {XalVecList} objs @param {bigint} slot @param {bigint} acc @returns {bigint} */
function xalCountRelsLoop(objs, slot, acc) {
  if ((objs === null)) {
    return acc;
  } else {
    return xalCountRelsLoop(tail(objs), slot, al_wrap((acc + (al_len(al_at(head(objs), slot)) >> 3n))));
  }
}

/** Unpack one object's UNIQ_EXPORT or CAP_EXPORT binary table into a global fn -> (owner-idx . mask) map. */
/** @param {string} bin @param {bigint} pos @param {bigint} n @param {bigint} oi @param {XalUniqOwnerMaskMap} mp @returns {XalUniqOwnerMaskMap} */
function xalCollectAllUexpBin(bin, pos, n, oi, mp) {
  if ((pos >= n)) {
    return mp;
  } else {
    const [nm, p1] = xalReadStrAt(bin, pos);
    const um = xalReadU64At(bin, p1);
    return xalCollectAllUexpBin(bin, al_wrap((p1 + 8n)), n, oi, mapPut(mp, nm, cons(oi, um)));
  }
}

/** Collect all exported !unique parameter bitmasks across all linked objects. */
/** @param {readonly XalIdxObjPair[]} iobjs @param {XalUniqOwnerMaskMap} mp @returns {XalUniqOwnerMaskMap} */
function xalCollectAllUexp(iobjs, mp) {
  if ((iobjs === null)) {
    return mp;
  } else {
    const pair = head(iobjs);
    const oi = head(pair);
    const ue = al_at(tail(pair), 16n);
    const ulen = al_len(ue);
    return xalCollectAllUexp(tail(iobjs), ((ulen === 0n) ? mp : xalCollectAllUexpBin(ue, 0n, ulen, oi, mp)));
  }
}

/** Return the base name without a trailing '$u' unchecked-entry suffix, or nil if absent. */
/** @param {string} s */
function xalOptStripU(s) {
  const n = al_len(s);
  if (((n >= 3n) && al_truthy(stringEqAt(s, al_wrap((n - 2n)), "$u")))) {
    return al_sub(s, 0n, al_wrap((n - 2n)));
  } else {
    return null;
  }
}

/** Classify a relocation symbol as #(kind raw stripped-or-nil); closures never strip '$u' so '*$u' names cannot evade checks. */
/** @param {string} sym_2 */
function xalParseRelSym(sym_2) {
  const n = al_len(sym_2);
  if (((n >= 5n) && al_truthy(stringEqAt(sym_2, 0n, "xfn:")))) {
    const raw = stringDowncase(al_sub(sym_2, 4n, n));
    return [sym("fn"), raw, xalOptStripU(raw)];
  } else if (((n >= 7n) && al_truthy(stringEqAt(sym_2, 0n, "xa_fn_")))) {
    const raw = stringDowncase(al_sub(sym_2, 6n, n));
    return [sym("fn"), raw, xalOptStripU(raw)];
  } else if (((n >= 6n) && al_truthy(stringEqAt(sym_2, 0n, "xclo:")))) {
    return [sym("clo"), stringDowncase(al_sub(sym_2, 5n, n)), null];
  } else if (((n >= 8n) && al_truthy(stringEqAt(sym_2, 0n, "xa_clo_")))) {
    return [sym("clo"), stringDowncase(al_sub(sym_2, 7n, n)), null];
  } else {
    return null;
  }
}

/** Verify one candidate function name against global UNIQ_EXPORT masks and the caller's UNIQ_CHECKED set. */
/** @param {string} kind @param {string} fn @param {bigint} oi @param {XalIntMap} objUchk @param {XalOwnerMaskMap} allUexp */
function xalCheckOneUniq(kind, fn, oi, objUchk, allUexp) {
  const exp = allUexp.get(fn);
  if ((exp === null)) {
    return null;
  } else if (al_eq(kind, sym("clo"))) {
    return ("Link error: !unique function " + fn + " cannot escape as closure across .xao2");
  } else if ((!(head(exp) === oi))) {
    const want = tail(exp);
    const got = objUchk.get(fn);
    if ((al_truthy(got) && (got === want))) {
      return null;
    } else {
      return ("Link error: cross-unit !unique contract mismatch for " + fn);
    }
  } else {
    return null;
  }
}

/** Enforce that no !unique function escapes as a cross-unit closure and that every cross-unit caller matches UNIQ_EXPORT. */
/** @param {string} rbin @param {bigint} pos @param {bigint} n @param {bigint} oi @param {XalIntMap} objUchk @param {XalOwnerMaskMap} allUexp */
function xalCheckObjUniqRels(rbin, pos, n, oi, objUchk, allUexp) {
  if ((pos >= n)) {
    return null;
  } else {
    const [sym_2, npos] = xalReadStrAt(rbin, pos);
    const parsed = xalParseRelSym(sym_2);
    if ((parsed === null)) {
      return xalCheckObjUniqRels(rbin, npos, n, oi, objUchk, allUexp);
    } else {
      const kind = al_at(parsed, 0n);
      const raw = al_at(parsed, 1n);
      const alt = al_at(parsed, 2n);
      const e1 = xalCheckOneUniq(kind, raw, oi, objUchk, allUexp);
      if (al_truthy(e1)) {
        return e1;
      } else {
        const e2 = (al_truthy(alt) ? xalCheckOneUniq(kind, alt, oi, objUchk, allUexp) : null);
        if (al_truthy(e2)) {
          return e2;
        } else {
          return xalCheckObjUniqRels(rbin, npos, n, oi, objUchk, allUexp);
        }
      }
    }
  }
}

/** Verify !unique contract consistency for every object's external relocations. */
/** @param {readonly XalIdxObjPair[]} iobjs @param {XalOwnerMaskMap} allUexp */
function xalVerifyUniqLinksLoop(iobjs, allUexp) {
  if ((iobjs === null)) {
    return null;
  } else {
    const pair = head(iobjs);
    const oi = head(pair);
    const obj = tail(pair);
    const rbin = al_at(obj, 13n);
    const rlen = al_len(rbin);
    if ((rlen === 0n)) {
      return xalVerifyUniqLinksLoop(tail(iobjs), allUexp);
    } else {
      const objUchk = xalUnpackU64Map(al_at(obj, 17n));
      const err = xalCheckObjUniqRels(rbin, 0n, rlen, oi, objUchk, allUexp);
      if (al_truthy(err)) {
        return err;
      } else {
        return xalVerifyUniqLinksLoop(tail(iobjs), allUexp);
      }
    }
  }
}

/** Run cross-unit !unique contract and non-escaping closure verification across all linked XaoObjects. */
/** @param {readonly XalIdxObjPair[]} iobjs */
function xalVerifyUniqLinks(iobjs) {
  {
    // with-arena
    const allUexp = xalCollectAllUexp(iobjs, new Map());
    if ((al_len(allUexp) === 0n)) {
      return null;
    } else {
      return xalVerifyUniqLinksLoop(iobjs, allUexp);
    }
  }
}

/** Aggregate all CAP_EXPORT masks plus global EFF_ESCAPE and PURE_IND_CALL flags across all linked objects. */
/** @param {readonly XalIdxObjPair[]} iobjs @param {XalUniqOwnerMaskMap} allCexp @param {boolean} anyEe @param {boolean} anyPic @returns {readonly unknown[]} */
function xalCollectCapInfo(iobjs, allCexp, anyEe, anyPic) {
  if ((iobjs === null)) {
    return [allCexp, anyEe, anyPic];
  } else {
    const pair = head(iobjs);
    const oi = head(pair);
    const obj = tail(pair);
    const ce = al_at(obj, 18n);
    const clen = al_len(ce);
    const nce = ((clen === 0n) ? allCexp : xalCollectAllUexpBin(ce, 0n, clen, oi, allCexp));
    const nee = (al_truthy(anyEe) ? anyEe : al_at(obj, 20n));
    const npic = (al_truthy(anyPic) ? anyPic : al_at(obj, 21n));
    return xalCollectCapInfo(tail(iobjs), nce, nee, npic);
  }
}

/**
 * Verify one external call or closure reference against the global CAP_EXPORT masks. A cross-unit reference must
 * carry the target's exact mask in CAP_CHECKED (the unit was compiled against it, so the effect was charged), and a
 * CAP_CHECKED word built from undefined bits fails closed before any ownership test. Whether a closure escapes is
 * the compiler's per-unit decision, exported as EFF_ESCAPE for the global EFF_ESCAPE/PURE_IND_CALL rule: a closure
 * passed to a typed-effect `(fn ... eff)` parameter or used as a `spawn` target is charged to its caller like a
 * direct call (the callee flags any escape of it), so it needs neither EFF_ESCAPE nor !dyn, exactly as in a
 * whole-program build. An effectful closure taken without a CAP_CHECKED entry or EFF_ESCAPE flag is an unaccounted
 * escape and fails closed.
 */
/** @param {string} kind @param {string} fn @param {bigint} oi @param {boolean} objEe @param {XalIntMap} objCchk @param {XalOwnerMaskMap} allCexp */
function xalCheckOneCap(kind, fn, oi, objEe, objCchk, allCexp) {
  const exp = allCexp.get(fn);
  const raw = objCchk.get(fn);
  if (((!(raw === null)) && (!al_truthy(xalCchkMaskValidP(raw))))) {
    return ("Link error: invalid CAP_CHECKED mask for " + fn);
  } else if (((exp === null) || (head(exp) === oi))) {
    return null;
  } else {
    const cmask = tail(exp);
    const got = ((raw === null) ? null : (raw & 65535n));
    if (al_equal(got, cmask)) {
      return null;
    } else if ((al_eq(kind, sym("clo")) && (got === null) && (!al_truthy(objEe)) && (cmask > 0n))) {
      return ("Link error: effectful function " + fn + " cannot escape as closure across .xao2 without !dyn");
    } else {
      return ("Link error: cross-unit capability mismatch for " + fn);
    }
  }
}

/** Verify cross-unit capability masks and reject effectful closure escapes without !dyn. */
/** @param {string} rbin @param {bigint} pos @param {bigint} n @param {bigint} oi @param {boolean} objEe @param {XalIntMap} objCchk @param {XalOwnerMaskMap} allCexp */
function xalCheckObjCapRels(rbin, pos, n, oi, objEe, objCchk, allCexp) {
  if ((pos >= n)) {
    return null;
  } else {
    const [sym_2, npos] = xalReadStrAt(rbin, pos);
    const parsed = xalParseRelSym(sym_2);
    if ((parsed === null)) {
      return xalCheckObjCapRels(rbin, npos, n, oi, objEe, objCchk, allCexp);
    } else {
      const kind = al_at(parsed, 0n);
      const raw = al_at(parsed, 1n);
      const alt = al_at(parsed, 2n);
      const e1 = xalCheckOneCap(kind, raw, oi, objEe, objCchk, allCexp);
      if (al_truthy(e1)) {
        return e1;
      } else {
        const e2 = (al_truthy(alt) ? xalCheckOneCap(kind, alt, oi, objEe, objCchk, allCexp) : null);
        if (al_truthy(e2)) {
          return e2;
        } else {
          return xalCheckObjCapRels(rbin, npos, n, oi, objEe, objCchk, allCexp);
        }
      }
    }
  }
}

/** Verify capability contract consistency for every object's external relocations. */
/** @param {readonly XalIdxObjPair[]} iobjs @param {XalOwnerMaskMap} allCexp */
function xalVerifyCapLinksLoop(iobjs, allCexp) {
  if ((iobjs === null)) {
    return null;
  } else {
    const pair = head(iobjs);
    const oi = head(pair);
    const obj = tail(pair);
    const rbin = al_at(obj, 13n);
    const rlen = al_len(rbin);
    if ((rlen === 0n)) {
      return xalVerifyCapLinksLoop(tail(iobjs), allCexp);
    } else {
      const objEe = al_at(obj, 20n);
      const objCchk = xalUnpackU64Map(al_at(obj, 19n));
      const err = xalCheckObjCapRels(rbin, 0n, rlen, oi, objEe, objCchk, allCexp);
      if (al_truthy(err)) {
        return err;
      } else {
        return xalVerifyCapLinksLoop(tail(iobjs), allCexp);
      }
    }
  }
}

/** Enforce cross-unit static capability safety, rejecting pure dynamic closure calls combined with escaping effectful closures. */
/** @param {readonly XalIdxObjPair[]} iobjs */
function xalVerifyCapLinks(iobjs) {
  {
    // with-arena
    const info = xalCollectCapInfo(iobjs, new Map(), null, null);
    const allCexp = al_at(info, 0n);
    const anyEe = al_at(info, 1n);
    const anyPic = al_at(info, 2n);
    if ((al_truthy(anyEe) && al_truthy(anyPic))) {
      return "Link error: cannot link pure dynamic closure call with escaping effectful closure";
    } else if ((al_len(allCexp) === 0n)) {
      return null;
    } else {
      return xalVerifyCapLinksLoop(iobjs, allCexp);
    }
  }
}

/**
 * Main Linker Entry: returns (values stats-vec err-or-nil)
 * stats-vec: #(out-elf elf-bytes code-bytes data-bytes bss-bytes symbols exports rel32 rel64)
 * Link XaoObjects into an ELF64 executable using explicit veneer threshold and optional preflight output staging info.
 */
/** @param {XalVecList} objs @param {string} outElf @param {bigint} bssSize @param {bigint} workers @param {bigint} veneerThresh @caps (!fs !exec !actors !try) */
function xalLinkXaoObjectsWithThreshStaged(objs, outElf, bssSize, workers, veneerThresh, stageInfo) {
  if ((objs === null)) {
    return [null, "Cannot link empty object list"];
  } else if (((bssSize < 0n) || (bssSize > 268435456n))) {
    return [null, "Invalid bss-size (must be 0..268435456)"];
  } else if (((workers < 0n) || (workers > 64n))) {
    return [null, "Invalid workers (must be 0..64)"];
  } else {
    const [isA64, archErr] = xalDetectArch(objs);
    if (al_truthy(archErr)) {
      return [null, archErr];
    } else {
      const iobjs = xalIdxList(objs, 0n, null);
      const uerr = xalVerifyUniqLinks(iobjs);
      const cerr = (al_truthy(uerr) ? uerr : xalVerifyCapLinks(iobjs));
      if (al_truthy(cerr)) {
        return [null, cerr];
      } else {
        const tlay = xalP1LayoutText(iobjs, isA64, veneerThresh);
        const err1 = al_at(tlay, 12n);
        if (al_truthy(err1)) {
          return [null, err1];
        } else {
          const toffsMap = al_at(tlay, 0n);
          const initSyms = al_at(tlay, 1n);
          const initOff = al_at(tlay, 2n);
          const symVa1 = al_at(tlay, 4n);
          const rtIobjs = al_at(tlay, 5n);
          const nonrtIobjs = al_at(tlay, 6n);
          const objVmaps = al_at(tlay, 7n);
          const objVlists = al_at(tlay, 8n);
          const initVmap = al_at(tlay, 9n);
          const initVlist = al_at(tlay, 10n);
          const codeend = al_at(tlay, 11n);
          const dataoff = (al_truthy(isA64) ? (al_wrap((codeend + 65535n)) & -65536n) : xalPageAlign4096(codeend));
          const datavaddr = al_wrap((4194304n + dataoff));
          const a64Cfg = (al_truthy(isA64) ? [objVmaps, veneerThresh] : null);
          const [d1, symVa2, cvaMap1, err2] = xalP1Cdata(rtIobjs, 0n, datavaddr, symVa1, new Map());
          if (al_truthy(err2)) {
            return [null, err2];
          } else {
            const d1a = al_wrap((d1 + xalAlignPad(d1, 8n)));
            const constStartVa = al_wrap((datavaddr + d1a));
            const sv2b = mapPut(mapPut(symVa2, "xa_user_globals_start", constStartVa), "xa_const_globals_start", constStartVa);
            const [d2, symVa3, gvaMap, err3] = xalP1GmdataStart(iobjs, [4n, 8n, "GDATA_DEF"], d1a, datavaddr, sv2b);
            if (al_truthy(err3)) {
              return [null, err3];
            } else {
              const d2a = al_wrap((d2 + xalAlignPad(d2, 8n)));
              const constEndVa = al_wrap((datavaddr + d2a));
              const sv3b = mapPut(mapPut(symVa3, "xa_const_globals_end", constEndVa), "xa_mut_globals_start", constEndVa);
              const [d3, symVa4, mvaMap, err4] = xalP1GmdataStart(iobjs, [5n, 9n, "MDATA_DEF"], d2a, datavaddr, sv3b);
              if (al_truthy(err4)) {
                return [null, err4];
              } else {
                const d3a = al_wrap((d3 + xalAlignPad(d3, 8n)));
                const mutEndVa = al_wrap((datavaddr + d3a));
                const sv4b = mapPut(mapPut(symVa4, "xa_mut_globals_end", mutEndVa), "xa_user_globals_end", mutEndVa);
                const [d4, symVa5, cvaMap, err5] = xalP1Cdata(nonrtIobjs, d3a, datavaddr, sv4b, cvaMap1);
                if (al_truthy(err5)) {
                  return [null, err5];
                } else {
                  const [nBtbl, hasBtExt, fastBtBytes] = xalCollectBtblFast(iobjs, cvaMap, toffsMap, isA64, objVlists);
                  const hasBtbl = al_bool((nBtbl > 0n));
                  const [nExps, dups, hasExt, fastExpBytes] = xalCollectExpsFast(iobjs, cvaMap, hasBtbl);
                  const d4a = al_wrap((d4 + xalAlignPad(d4, 8n)));
                  const sv5b = mapPut(symVa5, "xa_exports_table", al_wrap((datavaddr + d4a)));
                  const expTblBytes = al_wrap((al_wrap((al_wrap((nExps + 1n)) * 24n)) + (al_truthy(hasBtbl) ? al_wrap((al_wrap((nBtbl + 1n)) * 24n)) : 0n)));
                  const d5 = al_wrap((d4a + expTblBytes));
                  const d5a = al_wrap((d5 + xalAlignPad(d5, 8n)));
                  const needProf = al_bool((!al_truthy(sv5b.get("xa_prof_table"))));
                  const sv5c = (al_truthy(needProf) ? mapPut(sv5b, "xa_prof_table", al_wrap((datavaddr + d5a))) : sv5b);
                  const datasz = (al_truthy(needProf) ? al_wrap((d5a + 8n)) : d5a);
                  const bsspad = xalAlignPad(datasz, 8n);
                  const symVa0 = mapPut(sv5c, "xa_bss_base", al_wrap((datavaddr + al_wrap((datasz + bsspad)))));
                  const dmemsz = al_wrap((datasz + al_wrap((bsspad + bssSize))));
                  const startVa = symVa0.get("_start");
                  if ((startVa === null)) {
                    return [null, "Missing entry symbol '_start'"];
                  } else {
                    const [vasMap0, mm1, mr1, missIobjs] = xalResolveAllObjs(iobjs, symVa0);
                    const [mm1e0, mr1e0] = (al_truthy(hasExt) ? xalCollectExtExpAll(iobjs, cvaMap, symVa0, mm1, mr1) : [mm1, mr1]);
                    const [mm1e, mr1e] = (
  al_truthy(hasBtExt)
    ? xalCollectExtBtblAll(iobjs, cvaMap, symVa0, mm1e0, mr1e0)
    : [mm1e0, mr1e0]
);
                    const needLazy = ((!(mr1e === null)) ? xalHasXcloSym(mr1e) : null);
                    const symVa = (al_truthy(needLazy) ? xalResolveLazyXclo(iobjs, cvaMap, mm1e, symVa0) : symVa0);
                    const [vasMap, mm2, mr2] = (
  al_truthy(needLazy)
    ? xalReresolveMissedObjs(missIobjs, symVa, vasMap0, new Map(), null)
    : [vasMap0, mm1, mr1]
);
                    const [mm3, mr3] = xalCheckSymList(initSyms, symVa, mm2, mr2);
                    const [pubExpBytes, mm4a, mr4a] = (
  al_truthy(fastExpBytes)
    ? [fastExpBytes, mm3, mr3]
    : xalBuildExpsSlow(iobjs, [cvaMap, dups, hasBtbl], symVa, mm3, mr3)
);
                    const [btBytes, _mm4, mr4] = ((!al_truthy(hasBtbl)) ? ["", mm4a, mr4a] : (al_truthy(fastBtBytes) ? [fastBtBytes, mm4a, mr4a] : xalBuildBtblSlow(iobjs, [cvaMap, toffsMap, isA64, objVlists], symVa, mm4a, mr4a)));
                    if (al_truthy(mr4)) {
                      return [null, xalFormatMissing(reverse(mr4))];
                    } else {
                      const elfTables = cons(pubExpBytes, btBytes);
                      const pjobs = xalBuildPatchJobs(iobjs, toffsMap, gvaMap, mvaMap, cvaMap, vasMap, workers, a64Cfg, null);
                      const [pmap, perr] = xalRunPatchJobs(pjobs, workers);
                      if (al_truthy(perr)) {
                        return [null, perr];
                      } else {
                        return xalLinkEmitElf64([
                          startVa,
                          codeend,
                          dataoff,
                          datavaddr,
                          datasz,
                          dmemsz,
                          iobjs,
                          toffsMap,
                          pmap,
                          initOff,
                          initSyms,
                          symVa,
                          rtIobjs,
                          nonrtIobjs,
                          elfTables,
                          nExps,
                          needProf,
                          objs,
                          bssSize,
                          outElf,
                          isA64,
                          objVlists,
                          initVmap,
                          initVlist,
                          veneerThresh,
                          stageInfo
                        ]);
                      }
                    }
                  }
                }
              }
            }
          }
        }
      }
    }
  }
}

/** Link XaoObjects into an ELF64 executable (verify arch/!unique/caps, Pass 1 layout, lazy xclo, Pass 2 parallel patch, emit). */
/** @caps (!fs !exec !actors !try) */
function xalLinkXaoObjectsWithThresh(objs, outElf, bssSize, workers, veneerThresh) {
  return xalLinkXaoObjectsWithThreshStaged(objs, outElf, bssSize, workers, veneerThresh, null);
}

/** Link XaoObjects into an ELF64 executable using the default 128 MiB AArch64 veneer threshold and optional preflight staging. */
/** @caps (!fs !exec !actors !try) */
function xalLinkXaoObjectsStaged(objs, outElf, bssSize, workers, stageInfo) {
  return xalLinkXaoObjectsWithThreshStaged(objs, outElf, bssSize, workers, 134217728n, stageInfo);
}

/** Link XaoObjects into an ELF64 executable using the default 128 MiB AArch64 veneer threshold. */
/** @param {XalVecList} objs @param {string} outElf @param {bigint} bssSize @param {bigint} workers @caps (!fs !exec !actors !try) */
function xalLinkXaoObjects(objs, outElf, bssSize, workers) {
  return xalLinkXaoObjectsWithThreshStaged(objs, outElf, bssSize, workers, 134217728n, null);
}

/** Concatenate ELF64 headers, patched .text, synthesized xa_init_program, .data segments, and atomically publish the binary. */
/** @param {readonly unknown[]} st @caps (!fs !exec !try) */
function xalLinkEmitElf64(st) {
  const startVa = al_at(st, 0n);
  const codeend = al_at(st, 1n);
  const dataoff = al_at(st, 2n);
  const datavaddr = al_at(st, 3n);
  const datasz = al_at(st, 4n);
  const dmemsz = al_at(st, 5n);
  const iobjs = al_at(st, 6n);
  const toffsMap = al_at(st, 7n);
  const pmap = al_at(st, 8n);
  const initOff = al_at(st, 9n);
  const initSyms = al_at(st, 10n);
  const symVa = al_at(st, 11n);
  const rtIobjs = al_at(st, 12n);
  const nonrtIobjs = al_at(st, 13n);
  const tables = al_at(st, 14n);
  const nExps = al_at(st, 15n);
  const needProf = al_at(st, 16n);
  const objs = al_at(st, 17n);
  const bssSize = al_at(st, 18n);
  const outElf = al_at(st, 19n);
  const isA64 = al_at(st, 20n);
  const objVlists = al_at(st, 21n);
  const initVmap = al_at(st, 22n);
  const initVlist = al_at(st, 23n);
  const veneerThresh = al_at(st, 24n);
  const stageInfo = ((al_len(st) > 25n) ? al_at(st, 25n) : null);
  const palign = (al_truthy(isA64) ? 65536n : 4096n);
  const ehdr = xalPackEhdrArch(startVa, isA64);
  const pht = xalPackPhdrAlign(5n, 0n, 4194304n, codeend, codeend, palign);
  const phd = xalPackPhdrAlign(6n, dataoff, datavaddr, datasz, dmemsz, palign);
  const ch0 = [phd, pht, ehdr];
  const [toff1, ch1] = xalEmitTextsPatched(iobjs, toffsMap, 176n, pmap, isA64, objVlists, ch0);
  const ipad = al_wrap((initOff - toff1));
  const ch2 = ((ipad > 0n) ? cons((al_truthy(isA64) ? xalA64Nops(ipad) : xalNops(ipad)), ch1) : ch1);
  const ch3 = (
    al_truthy(isA64)
      ? cons(
        bytesU32(2835382271n),
        cons(bytesU32(3506455551n), cons(bytesU32(2432697341n), cons(bytesU32(2847898621n), ch2)))
      )
      : cons(xalBytesOf([85n, 72n, 137n, 229n, 106n, 0n, 106n, 0n]), ch2)
  );
  const [toff2a, ch4a, errI] = (
  al_truthy(isA64)
    ? xalEmitInitCallsA64(initSyms, al_wrap((initOff + 16n)), symVa, initVmap, veneerThresh, ch3)
    : xalEmitInitCalls(initSyms, al_wrap((initOff + 8n)), symVa, ch3)
);
  if (al_truthy(errI)) {
    return [null, errI];
  } else {
    const [toff2, ch4] = (
  (al_truthy(isA64) && al_truthy(initVlist))
    ? xalEmitA64Veneers(initVlist, toff2a, ch4a)
    : [toff2a, ch4a]
);
    const ppad = al_wrap((dataoff - toff2));
    const ch5 = ((ppad > 0n) ? cons(xalZeros(ppad), ch4) : ch4);
    const [dl1, ch6] = xalEmitCdatasPatched(rtIobjs, 0n, pmap, ch5);
    const gp0 = xalAlignPad(dl1, 8n);
    const ch6a = ((gp0 > 0n) ? cons(xalZeros(gp0), ch6) : ch6);
    const [dl2, ch7] = xalEmitGmdatas(iobjs, 4n, 8n, al_wrap((dl1 + gp0)), ch6a);
    const mp0 = xalAlignPad(dl2, 8n);
    const ch7a = ((mp0 > 0n) ? cons(xalZeros(mp0), ch7) : ch7);
    const [dl3, ch8] = xalEmitGmdatas(iobjs, 5n, 9n, al_wrap((dl2 + mp0)), ch7a);
    const np0 = xalAlignPad(dl3, 8n);
    const ch8a = ((np0 > 0n) ? cons(xalZeros(np0), ch8) : ch8);
    const [dl4, ch9] = xalEmitCdatasPatched(nonrtIobjs, al_wrap((dl3 + np0)), pmap, ch8a);
    const ep0 = xalAlignPad(dl4, 8n);
    const ch9a = ((ep0 > 0n) ? cons(xalZeros(ep0), ch9) : ch9);
    const ch10 = cons(tail(tables), cons(head(tables), ch9a));
    const dl5 = al_wrap((dl4 + al_wrap((ep0 + al_wrap((al_len(head(tables)) + al_len(tail(tables))))))));
    const pp1 = xalAlignPad(dl5, 8n);
    const ch10a = ((pp1 > 0n) ? cons(xalZeros(pp1), ch10) : ch10);
    const ch11 = (al_truthy(needProf) ? cons(bytesU64(0n), ch10a) : ch10a);
    const elfBytes = bytesConcat(reverse(ch11));
    const nRel32 = al_wrap((xalCountRelsLoop(objs, 11n, 0n) + xalListLen(initSyms)));
    const nRel64 = al_wrap((xalCountRelsLoop(objs, 12n, 0n) + al_wrap((nExps * 2n))));
    if ((!(al_len(elfBytes) === al_wrap((dataoff + datasz))))) {
      return [null, "Internal ELF64 size mismatch"];
    } else if (al_truthy(xalPublishElfWithStage(elfBytes, outElf, stageInfo))) {
      return [[
        outElf,
        al_len(elfBytes),
        al_wrap((codeend - 176n)),
        datasz,
        bssSize,
        al_len(symVa),
        nExps,
        nRel32,
        nRel64
      ], null];
    } else {
      return [null, ("Failed to write ELF64 atomically to " + outElf)];
    }
  }
}

/** Send one initial job to each spawned actor worker and return remaining queued jobs plus active count. */
/** @template A @param {readonly Pid[]} pids @param {readonly A[]} jobs @param {bigint} pending @caps !actors */
function xalDispatchInit(pids, jobs, pending) {
  if (((pids === null) || (jobs === null))) {
    return [jobs, pending];
  } else {
    send(head(pids), head(jobs));
    return xalDispatchInit(tail(pids), tail(jobs), al_wrap((pending + 1n)));
  }
}

/**
 * 8a. Parallel Source Content Hashing (keeps 3.5MB+ source strings OFF main thread GC heap!)
 * Read a source file under xa-try, returning nil on I/O error.
 */
/** @param {string} path @caps (!fs-ro !try) */
function xalReadInput(path) {
  const result = xaTry(
    (() => {
      return readFile(path);
    })
  );
  if (al_eq(al_at(result, 0n), sym("ok"))) {
    return al_at(result, 1n);
  } else {
    return null;
  }
}

/** Stat and read a non-directory file without !try for worker actor contexts. */
/** @param {string} path @caps !fs-ro */
function xalReadInputNotry(path) {
  const st = sysStat(path);
  if (((st === null) || al_truthy(nth(3n, st)))) {
    return null;
  } else {
    return readFile(path);
  }
}

/** Stat, read, and SHA-256 hash a worker's assigned batch of source files off the main heap. */
/** @param {readonly XalIntStrPair[]} items @param {XalVecList} acc @caps (!fs-ro !try) @returns {readonly unknown[]} */
function xalHashBatchLoop(items, acc) {
  if ((items === null)) {
    return [sym("ok"), reverse(acc)];
  } else {
    const it = head(items);
    const idx = head(it);
    const p = tail(it);
    const st = xalStatQuiet(p);
    if ((st === null)) {
      return [sym("err"), ("Source file not found or inaccessible: " + p)];
    } else {
      const sz = head(st);
      const mt = head(tail(st));
      const src = xalReadInput(p);
      if ((src === null)) {
        return [sym("err"), ("Cannot read source file: " + p)];
      } else {
        return xalHashBatchLoop(tail(items), cons([idx, p, sz, mt, xalHash16(src)], acc));
      }
    }
  }
}

/** Actor worker entrypoint that hashes a batch of source files and replies to the coordinator. */
/** @param {Pid} parent @param {readonly XalIntStrPair[]} batch @caps (!fs-ro !actors !try) */
function xalHashWorkerFn(parent, batch) {
  return send(parent, xalHashBatchLoop(batch, null));
}

/** Prepend an item into bucket bi of a round-robin worker batch vector. */
/** @template A @param {readonly (readonly A[])[]} bvec @param {bigint} bi @param {A} item @returns {readonly (readonly A[])[]} */
function xalBucketAdd(bvec, bi, item) {
  return mapPut(bvec, bi, cons(item, al_at(bvec, bi)));
}

/** Partition manifest paths round-robin across nw worker buckets for parallel content hashing. */
/** @param {XalStrList} paths @param {bigint} idx @param {bigint} nw @param {readonly (readonly XalIntStrPair[])[]} bvec @returns {readonly (readonly XalIntStrPair[])[]} */
function xalSplitBatchesLoop(paths, idx, nw, bvec) {
  if ((paths === null)) {
    return bvec;
  } else {
    const bi = al_mod(idx, nw);
    return xalSplitBatchesLoop(tail(paths), al_wrap((idx + 1n)), nw, xalBucketAdd(bvec, bi, cons(idx, head(paths))));
  }
}

/** Allocate a vector of n nil slots to hold worker job buckets. */
/** @param {bigint} n @param {readonly (readonly XalIntStrPair[])[]} acc @returns {readonly (readonly XalIntStrPair[])[]} */
function xalMakeNilVecLoop(n, acc) {
  if ((n <= 0n)) {
    return vec(...acc);
  } else {
    return xalMakeNilVecLoop(al_wrap((n - 1n)), cons(null, acc));
  }
}

/** Spawn one content-hashing actor per populated bucket. */
/** @param {readonly (readonly XalIntStrPair[])[]} bvec @param {bigint} i @param {bigint} nw @param {Pid} parent @caps (!fs-ro !actors !try) */
function xalSpawnHashBatches(bvec, i, nw, parent) {
  if ((i >= nw)) {
    return null;
  } else {
    spawn(xalHashWorkerFn, [parent, reverse(al_at(bvec, i))]);
    return xalSpawnHashBatches(bvec, al_wrap((i + 1n)), nw, parent);
  }
}

/** Merge a worker's returned (idx, path, size, mtime, hash16) records into the index map. */
/** @param {XalVecList} ents @param {XalIdxVecMap} hmap @returns {XalIdxVecMap} */
function xalInsertHashBatch(ents, hmap) {
  if ((ents === null)) {
    return hmap;
  } else {
    const e = head(ents);
    return xalInsertHashBatch(tail(ents), mapPut(hmap, al_at(e, 0n), e));
  }
}

/** Collect results from all spawned hashing workers, preserving the first I/O error if any. */
/** @param {bigint} rem @param {XalIdxVecMap} hmap @caps !actors */
function xalRecvHashBatches(rem, hmap, firstErr) {
  if ((rem <= 0n)) {
    return [hmap, firstErr];
  } else {
    const res = (() => {
      const __xar_msg = recv(); // recv-match
      if ((Array.isArray(__xar_msg) && __xar_msg.length === 2 && (__xar_msg[0] === sym("err")) && true)) {
        const msg = __xar_msg[1];
        return cons(null, msg);
      }
      if ((Array.isArray(__xar_msg) && __xar_msg.length === 2 && (__xar_msg[0] === sym("ok")) && true)) {
        const items = __xar_msg[1];
        return cons(true, items);
      }
      return null;
    })();
    if (al_truthy(head(res))) {
      return xalRecvHashBatches(al_wrap((rem - 1n)), xalInsertHashBatch(tail(res), hmap), firstErr);
    } else {
      return xalRecvHashBatches(al_wrap((rem - 1n)), hmap, (al_truthy(firstErr) ? firstErr : tail(res)));
    }
  }
}

/** Reconstruct the manifest-ordered fstats list from the index-keyed hash result map. */
/** @param {XalIdxVecMap} hmap @param {bigint} i @param {bigint} n @param {XalVecList} acc @returns {XalVecList} */
function xalCollectOrderedFstats(hmap, i, n, acc) {
  if ((i >= n)) {
    return reverse(acc);
  } else {
    return xalCollectOrderedFstats(hmap, al_wrap((i + 1n)), n, cons(hmap.get(i), acc));
  }
}

/** Stat, read, and SHA-256 hash manifest source files sequentially, retaining in-memory sources up to 4 MiB total. */
/** @param {XalStrList} paths @param {bigint} idx @param {XalVecList} acc @param {bigint} totSz @caps (!fs-ro !try) */
function xalHashSeqFstatsSrcs(paths, idx, acc, srcMap, totSz) {
  if ((paths === null)) {
    return [reverse(acc), srcMap, null];
  } else {
    const p = head(paths);
    const st = xalStatQuiet(p);
    if ((st === null)) {
      return [null, null, ("Source file not found or inaccessible: " + p)];
    } else {
      const sz = head(st);
      const mt = head(tail(st));
      const src = xalReadInput(p);
      if ((src === null)) {
        return [null, null, ("Cannot read source file: " + p)];
      } else {
        const ntot = al_wrap((totSz + al_len(src)));
        const nsmap = (((!(srcMap === null)) && (ntot <= 4194304n)) ? mapPut(srcMap, idx, src) : null);
        return xalHashSeqFstatsSrcs(tail(paths), al_wrap((idx + 1n)), cons([idx, p, sz, mt, xalHash16(src)], acc), nsmap, ntot);
      }
    }
  }
}

/** Stat, read, and SHA-256 hash manifest source files sequentially when workers <= 1 or < 16 files. */
/** @param {XalStrList} paths @param {bigint} idx @param {XalVecList} acc @caps (!fs-ro !try) */
function xalHashSeqFstats(paths, idx, acc) {
  const [fstats, _sm, err] = xalHashSeqFstatsSrcs(paths, idx, acc, null, 0n);
  return [fstats, err];
}

/** Estimate source work without reading bytes; an inconclusive stat keeps the existing parallel path. */
// local
/** @param {XalStrList} paths @param {bigint} remaining @caps (!fs-ro !try) @returns {boolean} */
function xalSourceWorkAtLeastP(paths, remaining) {
  if ((paths === null)) {
    return null;
  } else {
    const st = xalStatQuiet(head(paths));
    if (((st === null) || (head(st) >= remaining))) {
      return true;
    } else {
      return xalSourceWorkAtLeastP(tail(paths), al_wrap((remaining - head(st))));
    }
  }
}

/** Keep low-volume sources in RAM to avoid reading and hashing them again after a plan miss. */
/** @param {XalStrList} paths @param {bigint} workers @caps (!fs-ro !actors !try) */
function xalHashAllSourcesWithSrcs(paths, workers) {
  const n = xalListLen(paths);
  if (((workers <= 1n) ||
    (n < 16n) ||
    ((n <= 64n) && (!(al_truthy(xalSourceWorkAtLeastP(paths, 1048576n))))))) {
    return xalHashSeqFstatsSrcs(paths, 0n, null, new Map(), 0n);
  } else {
    const nw = xalMin2(workers, n);
    const bvec = xalSplitBatchesLoop(paths, 0n, nw, xalMakeNilVecLoop(nw, null));
    xalSpawnHashBatches(bvec, 0n, nw, self());
    const [hmap, err] = xalRecvHashBatches(nw, new Map(), null);
    if (al_truthy(err)) {
      return [null, null, err];
    } else {
      return [xalCollectOrderedFstats(hmap, 0n, n, null), null, null];
    }
  }
}

/** Content-hash all manifest source files (in parallel via actors for >= 16 files) to drive plan and sig caching. */
/** @caps (!fs-ro !actors !try) */
function xalHashAllSources(paths, workers) {
  const [fstats, _sm, err] = xalHashAllSourcesWithSrcs(paths, workers);
  return [fstats, err];
}

/**
 * 8a2. Parallel Signature Scanning (workers read their own file path, zero main-heap src garbage!)
 * Re-read a source file under xa-try and verify its SHA-256 still matches the pre-hashed expected digest (TOCTOU guard).
 */
/** @param {string} path @param {string} expected @caps (!fs-ro !try) */
function xalReadMatchingSource(path, expected) {
  const source = xalReadInput(path);
  if ((al_truthy(source) && al_equal(xalHash16(source), expected))) {
    return source;
  } else {
    return null;
  }
}

/** Re-read a source file without !try and verify its SHA-256 matches the expected digest (TOCTOU guard). */
/** @param {string} path @param {string} expected @caps !fs-ro */
function xalReadMatchingSourceNotry(path, expected) {
  const source = xalReadInputNotry(path);
  if ((al_truthy(source) && al_equal(xalHash16(source), expected))) {
    return source;
  } else {
    return null;
  }
}

/** Verify a job's source file has not changed (or reuse pre-verified src-map entry) and run the signature scanner. */
/** @caps (!fs-ro !try) */
function xalScanMatchingSourceWith(job, srcMap) {
  const cached = (al_truthy(srcMap) ? srcMap.get(al_at(job, 0n)) : null);
  const source = (al_truthy(cached) ? cached : xalReadMatchingSource(al_at(job, 1n), al_at(job, 4n)));
  if ((source === null)) {
    return null;
  } else {
    return xalScanSummary(source, al_at(job, 2n), al_at(job, 3n), al_at(job, 4n));
  }
}

/** Verify a job's source file has not changed and run the signature scanner to build its XSG8 summary. */
/** @param {readonly unknown[]} job @caps (!fs-ro !try) */
function xalScanMatchingSource(job) {
  return xalScanMatchingSourceWith(job, null);
}

/** Actor worker loop receiving signature-scan jobs and replying with scanned summaries until nil shutdown. */
/** @param {Pid} parent @caps (!fs-ro !actors !try) */
function xalScanWorkerLoop(parent) {
  const cont = (() => {
    const __xar_msg = recv(); // recv-match
    if ((__xar_msg === null)) {
      return null;
    }
    const job = __xar_msg;
    send(parent, [sym("ok"), self(), al_at(job, 0n), xalScanMatchingSource(job)]);
    return true;
  })();
  if (al_truthy(cont)) {
    return xalScanWorkerLoop(parent);
  } else {
    return null;
  }
}

/** Coordinator loop feeding signature-scan misses to workers and collecting indexed scan results. */
/** @param {XalVecList} remJobs @param {bigint} pending @param {ReadonlyMap<bigint, unknown>} resMap @caps !actors @returns {ReadonlyMap<bigint, unknown>} */
function xalScanPoolLoop(remJobs, pending, resMap) {
  if ((pending <= 0n)) {
    return resMap;
  } else {
    const msg = (() => {
      const __xar_msg = recv(); // recv-match
      if ((Array.isArray(__xar_msg) && __xar_msg.length === 4 && (__xar_msg[0] === sym("ok")) && true && true && true)) {
        const wpid = __xar_msg[1];
        const idx = __xar_msg[2];
        const sum_2 = __xar_msg[3];
        return [wpid, idx, sum_2];
      }
      return null;
    })();
    const wpid = al_at(msg, 0n);
    const idx = al_at(msg, 1n);
    const sum_2 = al_at(msg, 2n);
    const nmap = mapPut(resMap, idx, sum_2);
    if ((remJobs === null)) {
      send(wpid, null);
      return xalScanPoolLoop(null, al_wrap((pending - 1n)), nmap);
    } else {
      send(wpid, head(remJobs));
      return xalScanPoolLoop(tail(remJobs), pending, nmap);
    }
  }
}

/** Scan signature-cache misses sequentially, reusing in-memory src-map entries when available. */
/** @param {XalVecList} misses @param {ReadonlyMap<bigint, unknown>} acc @caps (!fs-ro !try) @returns {ReadonlyMap<bigint, unknown>} */
function xalRunScanSeqWith(misses, srcMap, acc) {
  if ((misses === null)) {
    return acc;
  } else {
    const job = head(misses);
    const sum_2 = xalScanMatchingSourceWith(job, srcMap);
    return xalRunScanSeqWith(tail(misses), srcMap, mapPut(acc, al_at(job, 0n), sum_2));
  }
}

/** Scan signature-cache misses sequentially when workers <= 1 or only one miss exists. */
/** @caps (!fs-ro !try) */
function xalRunScanSeq(misses, acc) {
  return xalRunScanSeqWith(misses, null, acc);
}

/** Spawn n actor workers for parallel Lisp signature scanning. */
/** @param {Pid} parent @param {bigint} n @param {readonly Pid[]} acc @caps (!fs-ro !actors !try) @returns {readonly Pid[]} */
function xalSpawnScanWorkers(parent, n, acc) {
  if ((n <= 0n)) {
    return acc;
  } else {
    return xalSpawnScanWorkers(parent, al_wrap((n - 1n)), cons(spawn(xalScanWorkerLoop, [parent]), acc));
  }
}

/** Scan all signature-cache misses sequentially (when src-map is available or small) or via an LPT-sorted actor pool. */
/** @param {XalVecList} misses @param {bigint} workers @caps (!fs-ro !actors !try) @returns {ReadonlyMap<bigint, unknown>} */
function xalRunScanMissesWith(misses, workers, srcMap) {
  if ((misses === null)) {
    return new Map();
  } else if (((!(srcMap === null)) || (workers <= 1n) || (tail(misses) === null))) {
    return xalRunScanSeqWith(misses, srcMap, new Map());
  } else {
    const sorted = xalSortVdesc(misses, 2n);
    const nw = xalMin2(workers, xalListLen(sorted));
    const pids = xalSpawnScanWorkers(self(), nw, null);
    const [rem, pend] = xalDispatchInit(pids, sorted, 0n);
    return xalScanPoolLoop(rem, pend, new Map());
  }
}

/** Scan all signature-cache misses either sequentially or via an LPT-sorted actor pool. */
/** @caps (!fs-ro !actors !try) */
function xalRunScanMisses(misses, workers) {
  return xalRunScanMissesWith(misses, workers, null);
}

/**
 * 8b. Parallel XAO Compilation (sys-exec -> parse XAO1 -> encode XAO7 -> atomic write)
 * Return the last maxn bytes of compiler stdout/stderr for concise error diagnostics.
 */
/** @param {string} s @param {bigint} maxn @returns {string} */
function xalTailStr(s, maxn) {
  const n = al_len(s);
  if ((n <= maxn)) {
    return s;
  } else {
    return al_sub(s, al_wrap((n - maxn)), n);
  }
}

/** Map an XAO1 text compiler entrypoint name to its direct binary XAO7 counterpart. */
/** @param {string} fn */
function xalXao6EntryName(fn) {
  if (al_equal(fn, "xa-compile-xao-a64")) {
    return "xa-compile-xao7-a64";
  } else if (al_equal(fn, "xa-compile-xao-air-x64")) {
    return "xa-compile-xao7-air-x64";
  } else if (al_equal(fn, "xa-compile-stdlib-xao-a64")) {
    return "xa-compile-stdlib-xao7-a64";
  } else if (al_equal(fn, "xa-compile-stdlib-xao-air-x64")) {
    return "xa-compile-stdlib-xao7-air-x64";
  } else if (al_equal(fn, "xa-compile-rt-xao-a64")) {
    return "xa-compile-rt-xao7-a64";
  } else if (al_equal(fn, "xa-compile-rt-xao-air-x64")) {
    return "xa-compile-rt-xao7-air-x64";
  } else {
    return null;
  }
}

/** Return whether a compiler argv token consumes the following argument as its value. */
// local
/** @param {string} a @returns {boolean} */
function xalXao6ValFlagP(a) {
  return (
    al_equal(a, "--arg") ||
    (
      al_equal(a, "--args") ||
      (
        al_equal(a, "--int-arg") ||
        (
          al_equal(a, "--file-arg") ||
          (
            al_equal(a, "--file-arg2") ||
            (
              al_equal(a, "--aln-file-arg") ||
              (
                al_equal(a, "--aln-manifest") ||
                (
                  al_equal(a, "--out") ||
                  (
                    al_equal(a, "--out-elf") ||
                    (
                      al_equal(a, "--out-elf-hex") ||
                      (
                        al_equal(a, "--out-elf-raw") ||
                        (
                          al_equal(a, "--jit-aln") ||
                          (
                            al_equal(a, "--gc-size") ||
                            (al_equal(a, "--gc-thresh") || (al_equal(a, "-s") || al_equal(a, "--bench")))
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

/** Scan compiler argv tokens after argv[0] for `--call <fn>` and rewrite `<fn>` to its direct XAO7 entrypoint. */
// local
/** @param {XalStrList} args @param {XalStrList} revPfx @returns {XalStrList} */
function xalXao6CmdLoop(args, revPfx) {
  if ((args === null)) {
    return null;
  } else {
    const a = head(args);
    const rest = tail(args);
    if (al_equal(a, "--")) {
      return null;
    } else if ((al_equal(a, "--call") && pairp(rest))) {
      const x6 = xalXao6EntryName(head(rest));
      if (al_truthy(x6)) {
        return append(reverse(revPfx), cons("--call", cons(x6, tail(rest))));
      } else {
        return null;
      }
    } else if ((al_truthy(xalXao6ValFlagP(a)) && pairp(rest))) {
      return xalXao6CmdLoop(tail(rest), cons(head(rest), cons(a, revPfx)));
    } else {
      return xalXao6CmdLoop(rest, cons(a, revPfx));
    }
  }
}

/** Rewrite a compiler argv list to try the direct binary XAO7 entrypoint when available. */
/** @param {XalStrList} cmd @returns {XalStrList} */
function xalXao6Cmd(cmd) {
  if ((pairp(cmd) === null)) {
    return null;
  } else {
    const tail_2 = xalXao6CmdLoop(tail(cmd), null);
    if (al_truthy(tail_2)) {
      return cons(head(cmd), tail_2);
    } else {
      return null;
    }
  }
}

/** Detect an 'Unknown exported/--call function' error indicating an older compiler lacking direct XAO7 entrypoints. */
/** @param {string} outS @param {string} errS @returns {boolean} */
function xalXao6MissingErrP(outS, errS) {
  return (
    al_bool((stringFind(errS, "Unknown exported function", 0n) >= 0n)) ||
    (
      al_bool((stringFind(outS, "Unknown exported function", 0n) >= 0n)) ||
      (
        al_bool((stringFind(errS, "Unknown --call function", 0n) >= 0n)) ||
        al_bool((stringFind(outS, "Unknown --call function", 0n) >= 0n))
      )
    )
  );
}

/** Execute the compiler to emit an object file, preferring direct XAO7 with automatic fallback to XAO1. */
/** @param {XalStrList} cmd @param {string} tmpXao1 @caps (!io !fs !exec) */
function xalCompileOneXaoExec(cmd, tmpXao1) {
  const x6Cmd = xalXao6Cmd(cmd);
  if ((x6Cmd === null)) {
    return sysExec(append(cmd, ["--raw", "--out", tmpXao1]), "");
  } else {
    const r6 = sysExec(append(x6Cmd, ["--raw", "--out", tmpXao1]), "");
    const rc6 = head(r6);
    if ((rc6 === 0n)) {
      return r6;
    } else if (al_truthy(xalXao6MissingErrP(head(tail(r6)), nth(2n, r6)))) {
      sysUnlink(tmpXao1);
      return sysExec(append(cmd, ["--raw", "--out", tmpXao1]), "");
    } else {
      return r6;
    }
  }
}

/** Invoke the compiler into a temp file, convert XAO1 to XAO7 if needed, and atomically write an HMAC-signed .xao2. */
/** @param {XalStrList} cmd @param {string} outXao2 @param {string} label @param {string} cacheDir @param {string} tag @param {string} key @param {string} ts @caps (!io !fs !exec) */
function xalCompileOneXaoNt(cmd, outXao2, label, cacheDir, tag, key, ts) {
  const tmpXao1 = xalPathJoin(cacheDir, (".tmp_x1_" + tag + "_" + ts + ".xao"));
  const res = xalCompileOneXaoExec(cmd, tmpXao1);
  const rc = head(res);
  const outS = head(tail(res));
  const errS = nth(2n, res);
  if ((!(rc === 0n))) {
    sysUnlink(tmpXao1);
    return bytesConcat(
      [
        "Compiler failed for ",
        label,
        " (rc=",
        al_str(rc),
        "):\nstdout: ",
        xalTailStr(outS, 800n),
        "\nstderr: ",
        xalTailStr(errS, 800n)
      ]
    );
  } else {
    const st = sysStat(tmpXao1);
    if (((st === null) || (head(st) <= 0n))) {
      sysUnlink(tmpXao1);
      return ("Compiler produced empty .xao for " + label);
    } else {
      const raw = readFile(tmpXao1);
      if (((al_len(raw) >= 92n) && al_truthy(stringEqAt(raw, 0n, "XAO7")))) {
        xalDecodeXao2(raw);
        if ((al_truthy(sysRename(tmpXao1, outXao2)) &&
          al_truthy(xalAtomicWriteTs(hmacSha256(key, xalMacMsg(outXao2, raw)), xalMacPath(outXao2), 384n, (tag + "m"), ts)))) {
          return null;
        } else {
          sysUnlink(tmpXao1);
          return ("Failed writing XAO2 for " + label);
        }
      } else {
        sysUnlink(tmpXao1);
        const [obj, perr] = xalParseXao1(raw);
        if (al_truthy(perr)) {
          return ("Failed parsing XAO1 for " + label + ": " + perr);
        } else {
          const x2 = xalEncodeXao2(obj);
          if (al_truthy(xalAtomicWriteAuthTs(key, x2, outXao2, 420n, tag, ts))) {
            return null;
          } else {
            return ("Failed writing XAO2 for " + label);
          }
        }
      }
    }
  }
}

/** Compile one XAO object with a fresh nanosecond timestamp tag. */
/** @param {XalStrList} cmd @param {string} outXao2 @param {string} label @param {string} cacheDir @param {string} tag @param {string} key @caps (!io !fs !exec) */
function xalCompileOneXao(cmd, outXao2, label, cacheDir, tag, key) {
  return xalCompileOneXaoNt(cmd, outXao2, label, cacheDir, tag, key, al_str(sysTimeNs()));
}

/**
 * Compile job vec (7 slots): #(kind arg1 arg2 arg3 arg4 out-xao2 sort-size)
 * Execute an 'iface' job: TOCTOU-verify source, run xa-xao-iface (or, when slot 3 carries phase-2 sibling
 * `(xif-meta ...)` items, xa-xao-iface-with), and atomically write an HMAC-signed .xif file.
 */
/** @param {readonly unknown[]} job @param {string} ts @caps (!io !fs !exec) */
function xalExecIfaceJobNt(job, ts) {
  const comp = al_at(job, 1n);
  const srcPath = al_at(job, 2n);
  const items = al_at(job, 3n);
  const meta = al_at(job, 4n);
  const out = al_at(job, 5n);
  const cdir = al_at(meta, 0n);
  const idx = al_at(meta, 1n);
  const origPath = al_vec_get_or(meta, 3n, srcPath);
  const source = xalReadMatchingSourceNotry(srcPath, al_at(meta, 2n));
  const suffix = ("i" + al_str(idx) + "_" + ts + ".aln");
  const srcTmp = xalPathJoin(cdir, (".tmp_isrc_" + suffix));
  const itmTmp = xalPathJoin(cdir, (".tmp_iitm_" + suffix));
  const outTmp = xalPathJoin(cdir, (".tmp_xif_" + suffix));
  if ((source === null)) {
    return ("Source changed during XAO build: " + origPath);
  } else {
    bytesWriteFile(source, srcTmp, 420n);
    if (al_truthy(items)) {
      bytesWriteFile(items, itmTmp, 420n);
    }
    const argv = (
      al_truthy(items)
        ? [
          comp,
          "--call",
          "xa-xao-iface-with",
          "--aln-file-arg",
          srcTmp,
          "--aln-file-arg",
          itmTmp,
          "--raw",
          "--out",
          outTmp
        ]
        : [comp, "--call", "xa-xao-iface", "--aln-file-arg", srcTmp, "--raw", "--out", outTmp]
    );
    const res = sysExec(argv, "");
    const rc = head(res);
    sysUnlink(srcTmp);
    if (al_truthy(items)) {
      sysUnlink(itmTmp);
    }
    if ((!(rc === 0n))) {
      sysUnlink(outTmp);
      return bytesConcat(
        [
          "Compiler failed for ",
          origPath,
          " (interface, rc=",
          al_str(rc),
          "):\nstdout: ",
          xalTailStr(head(tail(res)), 800n),
          "\nstderr: ",
          xalTailStr(nth(2n, res), 800n)
        ]
      );
    } else {
      const st = sysStat(outTmp);
      if (((st === null) || (head(st) <= 0n))) {
        sysUnlink(outTmp);
        return ("Compiler produced empty interface for " + origPath);
      } else {
        const txt = readFile(outTmp);
        sysUnlink(outTmp);
        const [_rec, perr] = xalXifParse(txt);
        if (al_truthy(perr)) {
          return ("Compiler produced malformed interface for " + origPath + ": " + perr);
        } else if (al_truthy(xalAtomicWriteAuthTs(al_at(job, 7n), txt, out, 420n, ("xif" + al_str(idx)), ts))) {
          return null;
        } else {
          return ("Failed writing interface for " + origPath);
        }
      }
    }
  }
}

/** Execute an 'mexp' job: verify source and HMAC-authenticated macro prelude, run xa-xao-expand-unit, and cache .xme. */
/** @param {readonly unknown[]} job @param {string} ts @caps (!io !fs !exec) */
function xalExecMexpJobNt(job, ts) {
  const comp = al_at(job, 1n);
  const srcPath = al_at(job, 2n);
  const prePath = al_at(job, 3n);
  const meta = al_at(job, 4n);
  const out = al_at(job, 5n);
  const secret = al_at(job, 7n);
  const cdir = al_at(meta, 0n);
  const idx = al_at(meta, 1n);
  const srcH16 = al_at(meta, 2n);
  const srcSha = al_at(meta, 3n);
  const preSha = al_at(meta, 4n);
  const compKey = al_at(meta, 5n);
  const source = xalReadMatchingSourceNotry(srcPath, srcH16);
  const preSrc = xalReadAuthenticNotry(secret, prePath);
  const suffix = ("m" + al_str(idx) + "_" + ts + ".aln");
  const srcTmp = xalPathJoin(cdir, (".tmp_msrc_" + suffix));
  const preTmp = xalPathJoin(cdir, (".tmp_mpre_" + suffix));
  const outTmp = xalPathJoin(cdir, (".tmp_xme_" + suffix));
  if (((source === null) || (!(al_equal(xalSha256Hex(source), srcSha))))) {
    return ("Source changed during XAO build: " + srcPath);
  } else if (((preSrc === null) || (!(al_equal(xalSha256MultiHex([compKey, "xmac2", preSrc]), preSha))))) {
    return ("Macro prelude authentication failed: " + prePath);
  } else {
    bytesWriteFile(source, srcTmp, 420n);
    bytesWriteFile(preSrc, preTmp, 420n);
    const res = sysExec(
      [
        comp,
        "--call",
        "xa-xao-expand-unit-xme",
        "--aln-file-arg",
        srcTmp,
        "--aln-file-arg",
        preTmp,
        "--arg",
        al_str(idx),
        "--raw",
        "--out",
        outTmp
      ],
      ""
    );
    const rc = head(res);
    sysUnlink(srcTmp);
    sysUnlink(preTmp);
    if ((!(rc === 0n))) {
      sysUnlink(outTmp);
      return bytesConcat(
        [
          "Compiler failed for ",
          srcPath,
          " (macro expansion, rc=",
          al_str(rc),
          "):\nstdout: ",
          xalTailStr(head(tail(res)), 800n),
          "\nstderr: ",
          xalTailStr(nth(2n, res), 800n)
        ]
      );
    } else {
      const st = sysStat(outTmp);
      if (((st === null) || (head(st) < 0n))) {
        sysUnlink(outTmp);
        return ("Compiler produced no macro expansion output for " + srcPath);
      } else {
        const txt = ((head(st) === 0n) ? "" : readFile(outTmp));
        sysUnlink(outTmp);
        if (((xalParseXmeMeta(txt) === null) || (!(al_eq(al_at(tryParseLisp(txt), 0n), sym("ok")))))) {
          return ("Compiler produced malformed macro expansion for " + srcPath);
        } else if (al_truthy(xalAtomicWriteAuthTs(secret, txt, out, 420n, ("xme" + al_str(idx)), ts))) {
          return null;
        } else {
          return ("Failed writing macro expansion for " + srcPath);
        }
      }
    }
  }
}

/** Execute a base (_runtime/_stdlib) or user-unit XAO compilation job with TOCTOU-checked temp inputs. */
/** @param {readonly unknown[]} job @param {string} ts @caps (!io !fs !exec) */
function xalExecCompileJobXaoNt(job, ts) {
  const kind = al_at(job, 0n);
  const comp = al_at(job, 1n);
  const outXao2 = al_at(job, 5n);
  if (al_eq(kind, sym("base"))) {
    const callFn = al_at(job, 2n);
    const label = al_at(job, 3n);
    const cdir = al_at(job, 4n);
    return xalCompileOneXaoNt([comp, "--call", callFn], outXao2, label, cdir, label, al_at(job, 7n), ts);
  } else {
    const srcPath = al_at(job, 2n);
    const objId = al_at(job, 3n);
    const meta = al_at(job, 4n);
    const stem = al_at(meta, 0n);
    const extB = al_at(meta, 1n);
    const cdir = al_at(meta, 2n);
    const idx = al_at(meta, 3n);
    const origPath = al_vec_get_or(meta, 5n, srcPath);
    const modeTag = al_vec_get_or(meta, 6n, null);
    const tcMode = al_vec_get_or(meta, 7n, "");
    const callFn = ((al_eq(modeTag, true) || al_equal(modeTag, "aarch64-linux")) ? "xa-compile-xao-a64" : "xa-compile-xao-air-x64");
    const source = xalReadMatchingSourceNotry(srcPath, al_at(meta, 4n));
    const tag = ("u" + al_str(idx));
    const suffix = (tag + "_" + ts + "_" + objId + stem + ".aln");
    const extTmp = xalPathJoin(cdir, (".tmp_ext_" + suffix));
    const srcTmp = xalPathJoin(cdir, (".tmp_source_" + suffix));
    const tcArgv = (al_equal(tcMode, "strict") ? [
      comp,
      "--call",
      callFn,
      "--strict-types",
      "--aln-file-arg",
      srcTmp,
      "--arg",
      objId,
      "--aln-file-arg",
      extTmp
    ] : (al_equal(tcMode, "notc") ? [
      comp,
      "--call",
      callFn,
      "--no-typecheck",
      "--aln-file-arg",
      srcTmp,
      "--arg",
      objId,
      "--aln-file-arg",
      extTmp
    ] : [comp, "--call", callFn, "--aln-file-arg", srcTmp, "--arg", objId, "--aln-file-arg", extTmp]));
    if ((source === null)) {
      return ("Source changed during XAO build: " + origPath);
    } else {
      bytesWriteFile(extB, extTmp, 420n);
      bytesWriteFile(source, srcTmp, 420n);
      const err = xalCompileOneXaoNt(tcArgv, outXao2, (stem + " (" + origPath + ")"), cdir, tag, al_at(job, 7n), ts);
      sysUnlink(extTmp);
      sysUnlink(srcTmp);
      return err;
    }
  }
}

/** Unlink any leftover temporary data or .mac sidecar files from an aborted atomic cache write. */
/** @param {string} outPath @param {string} tag @param {string} ts @caps !fs */
function xalCleanupAtomicTmps(outPath, tag, ts) {
  const dir = xalPathDirname(outPath);
  const base = xalPathBasename(outPath);
  const mpath = xalMacPath(outPath);
  const mdir = xalPathDirname(mpath);
  const mbase = xalPathBasename(mpath);
  sysUnlink(xalPathJoin(dir, (".tmp_" + tag + "_" + ts + "_" + base)));
  sysUnlink(xalPathJoin(mdir, (".tmp_" + tag + "m_" + ts + "_" + mbase)));
  return null;
}

/** Clean up all temporary input/output/atomic files created by a failed or aborted compile/iface/mexp job. */
/** @param {readonly unknown[]} job @param {string} ts @caps !fs */
function xalCleanupJobTmps(job, ts) {
  const kind = al_at(job, 0n);
  const out = al_at(job, 5n);
  if (al_eq(kind, sym("iface"))) {
    const meta = al_at(job, 4n);
    const cdir = al_at(meta, 0n);
    const idx = al_at(meta, 1n);
    const suffix = ("i" + al_str(idx) + "_" + ts + ".aln");
    sysUnlink(xalPathJoin(cdir, (".tmp_isrc_" + suffix)));
    sysUnlink(xalPathJoin(cdir, (".tmp_iitm_" + suffix)));
    sysUnlink(xalPathJoin(cdir, (".tmp_xif_" + suffix)));
    return xalCleanupAtomicTmps(out, ("xif" + al_str(idx)), ts);
  } else if (al_eq(kind, sym("mexp"))) {
    const meta = al_at(job, 4n);
    const cdir = al_at(meta, 0n);
    const idx = al_at(meta, 1n);
    const suffix = ("m" + al_str(idx) + "_" + ts + ".aln");
    sysUnlink(xalPathJoin(cdir, (".tmp_msrc_" + suffix)));
    sysUnlink(xalPathJoin(cdir, (".tmp_mpre_" + suffix)));
    sysUnlink(xalPathJoin(cdir, (".tmp_xme_" + suffix)));
    return xalCleanupAtomicTmps(out, ("xme" + al_str(idx)), ts);
  } else if (al_eq(kind, sym("base"))) {
    const label = al_at(job, 3n);
    const cdir = al_at(job, 4n);
    sysUnlink(xalPathJoin(cdir, (".tmp_x1_" + label + "_" + ts + ".xao")));
    return xalCleanupAtomicTmps(out, label, ts);
  } else {
    const objId = al_at(job, 3n);
    const meta = al_at(job, 4n);
    const stem = al_at(meta, 0n);
    const cdir = al_at(meta, 2n);
    const idx = al_at(meta, 3n);
    const tag = ("u" + al_str(idx));
    const suffix = (tag + "_" + ts + "_" + objId + stem + ".aln");
    sysUnlink(xalPathJoin(cdir, (".tmp_ext_" + suffix)));
    sysUnlink(xalPathJoin(cdir, (".tmp_source_" + suffix)));
    sysUnlink(xalPathJoin(cdir, (".tmp_x1_" + tag + "_" + ts + ".xao")));
    return xalCleanupAtomicTmps(out, tag, ts);
  }
}

/** Dispatch a tagged compile job ('iface, 'mexp, 'base, or 'user) without !try. */
/** @param {readonly unknown[]} job @param {string} ts @caps (!io !fs !exec) */
function xalExecCompileJobNt(job, ts) {
  if (al_eq(al_at(job, 0n), sym("iface"))) {
    return xalExecIfaceJobNt(job, ts);
  } else if (al_eq(al_at(job, 0n), sym("mexp"))) {
    return xalExecMexpJobNt(job, ts);
  } else {
    return xalExecCompileJobXaoNt(job, ts);
  }
}

/** Run a compile job under xa-try, cleaning up all temporary files if an exception occurs. */
/** @param {readonly unknown[]} job @caps (!io !fs !exec !try) */
function xalExecCompileJob(job) {
  const ts = al_str(sysTimeNs());
  const tr = xaTry(
    (() => {
      return xalExecCompileJobNt(job, ts);
    })
  );
  if (al_eq(al_at(tr, 0n), sym("ok"))) {
    return al_at(tr, 1n);
  } else {
    xalCleanupJobTmps(job, ts);
    return al_at(tr, 1n);
  }
}

/** Actor worker loop executing compile/iface/mexp jobs under xa-try and reporting ok/err until nil shutdown. */
/** @param {Pid} parent @caps (!io !fs !exec !actors !try) */
function xalCompWorkerLoop(parent) {
  const cont = (() => {
    const __xar_msg = recv(); // recv-match
    if ((__xar_msg === null)) {
      return null;
    }
    const job = __xar_msg;
    const ts = al_str(sysTimeNs());
    const tr = xaTry(
      (() => {
        return xalExecCompileJobNt(job, ts);
      })
    );
    const err = (
      al_eq(al_at(tr, 0n), sym("ok"))
        ? al_at(tr, 1n)
        : (() => {
          xalCleanupJobTmps(job, ts);
          return al_at(tr, 1n);
        })()
    );
    if (al_truthy(err)) {
      send(parent, [sym("err"), self(), err]);
    } else {
      send(parent, [sym("ok"), self(), null]);
    }
    return true;
  })();
  if (al_truthy(cont)) {
    return xalCompWorkerLoop(parent);
  } else {
    return null;
  }
}

/** Coordinator loop feeding compile jobs to workers and stopping dispatch on the first error while draining in-flight jobs. */
/** @param {XalVecList} remJobs @param {bigint} pending @caps !actors */
function xalCompPoolLoop(remJobs, pending, firstErr) {
  if ((pending <= 0n)) {
    return firstErr;
  } else {
    const msg = (() => {
      const __xar_msg = recv(); // recv-match
      if ((Array.isArray(__xar_msg) && __xar_msg.length === 3 && (__xar_msg[0] === sym("err")) && true && true)) {
        const wpid = __xar_msg[1];
        const err = __xar_msg[2];
        return cons(wpid, err);
      }
      if ((Array.isArray(__xar_msg) && __xar_msg.length === 3 && (__xar_msg[0] === sym("ok")) && true && true)) {
        const wpid = __xar_msg[1];
        const _ok = __xar_msg[2];
        return cons(wpid, null);
      }
      return null;
    })();
    const wpid = head(msg);
    const nerr = ((al_truthy(tail(msg)) && (firstErr === null)) ? tail(msg) : firstErr);
    if (((remJobs === null) || al_truthy(nerr))) {
      send(wpid, null);
      return xalCompPoolLoop(remJobs, al_wrap((pending - 1n)), nerr);
    } else {
      send(wpid, head(remJobs));
      return xalCompPoolLoop(tail(remJobs), pending, nerr);
    }
  }
}

/** Execute compile jobs sequentially, stopping on the first error. */
/** @param {XalVecList} jobs @caps (!io !fs !exec !try) */
function xalRunCompileSeq(jobs) {
  if ((jobs === null)) {
    return null;
  } else {
    const err = xalExecCompileJob(head(jobs));
    if (al_truthy(err)) {
      return err;
    } else {
      return xalRunCompileSeq(tail(jobs));
    }
  }
}

/** Spawn n actor workers for parallel XAO/interface/macro-expansion compilation. */
/** @param {Pid} parent @param {bigint} n @param {readonly Pid[]} acc @caps (!io !fs !exec !actors !try) @returns {readonly Pid[]} */
function xalSpawnCompWorkers(parent, n, acc) {
  if ((n <= 0n)) {
    return acc;
  } else {
    return xalSpawnCompWorkers(parent, al_wrap((n - 1n)), cons(spawn(xalCompWorkerLoop, [parent]), acc));
  }
}

/** Run compile jobs sequentially or across an LPT-sorted multicore actor pool. */
/** @param {XalVecList} jobs @param {bigint} workers @caps (!io !fs !exec !actors !try) */
function xalRunCompileJobs(jobs, workers) {
  if ((jobs === null)) {
    return null;
  } else if (((workers <= 1n) || (tail(jobs) === null))) {
    return xalRunCompileSeq(jobs);
  } else {
    const sorted = xalSortVdesc(jobs, 6n);
    const nw = xalMin2(workers, xalListLen(sorted));
    const pids = xalSpawnCompWorkers(self(), nw, null);
    const [rem, pend] = xalDispatchInit(pids, sorted, 0n);
    return xalCompPoolLoop(rem, pend, null);
  }
}

/**
 * 8c. Fast Zero-Copy Direct XAO2 Loading (O(1) per file, zero actor msg copy overhead!)
 * Decode cached objects in manifest order, reusing authenticated bytes from a plan-hit list or an incremental path->bytes map.
 */
/** @param {string} key @param {XalStrList} paths @param {XalStrList} verifiedRaws @param {XalVecList} acc @caps (!fs-ro !try) */
function xalLoadXao2SeqMap(key, paths, verifiedRaws, rawsMap, acc) {
  if ((paths === null)) {
    return [reverse(acc), null];
  } else {
    const p = head(paths);
    const raw = (al_truthy(verifiedRaws) ? head(verifiedRaws) : (al_truthy(rawsMap) ? rawsMap.get(p) : null));
    const [obj, err] = (al_truthy(raw) ? xalDecodeXao2Safe(raw) : xalLoadXao2File(key, p));
    if (al_truthy(err)) {
      return [null, err];
    } else {
      return xalLoadXao2SeqMap(key, tail(paths), (al_truthy(verifiedRaws) ? tail(verifiedRaws) : null), rawsMap, cons(obj, acc));
    }
  }
}

/** Decode cached objects in manifest order, reusing the authenticated bytes when a plan hit supplied them. */
/** @caps (!fs-ro !try) */
function xalLoadXao2Seq(key, paths, verifiedRaws, acc) {
  return xalLoadXao2SeqMap(key, paths, verifiedRaws, null, acc);
}

/**
 * Manifest-level content-verified plan key: hashes comp-key + every (path, src-hash16)
 * Return the default x86-64 binary plan cache filename (_plan_v2.bin).
 */
/** @returns {string} */
function xalPlanFileName() {
  return "_plan_v2.bin";
}

/** Return the default x86-64 binary signature cache filename (_sigs_v8.bin). */
/** @returns {string} */
function xalSigFileName() {
  return "_sigs_v8.bin";
}

/** Return the target-qualified binary plan cache filename so x86-64 and AArch64 caches stay isolated. */
/** @returns {string} */
function xalPlanFileNameFor(target) {
  if (((target === null) || al_equal(target, "x86_64-linux"))) {
    return "_plan_v2.bin";
  } else {
    return ("_plan_v2_" + target + ".bin");
  }
}

/** Return the target-qualified binary signature cache filename for the active target architecture. */
/** @returns {string} */
function xalSigFileNameFor(target) {
  if (((target === null) || al_equal(target, "x86_64-linux"))) {
    return "_sigs_v8.bin";
  } else {
    return ("_sigs_v8_" + target + ".bin");
  }
}

/**
 * Single source of truth for the .xao2 cache format version; bump whenever cached object metadata changes
 * meaning (CAP_CHECKED bit 9 !ffi and bit 16 did), so every pre-existing cached object and plan misses instead of being reused.
 */
/** @returns {string} */
function xalCacheFormatVer() {
  return "private-xao-v9";
}

/** Derive the compiler coherence key by SHA-256 hashing the format tag, target, and SHA-256 of compiler binary bytes (zero 16 MiB copy). */
/** @param {string} target @param {string} compBytes @returns {string} */
function xalCompilerCacheKey(target, compBytes) {
  return xalHash16Multi([xalCacheFormatVer(), target, sha256(compBytes)]);
}

/** Derive the compiler coherence key with optional typecheck mode isolation (`""`, `"strict"`, `"notc"`). */
/** @param {string} target @param {string} tcMode @param {string} compBytes @returns {string} */
function xalCompilerCacheKeyTc(target, tcMode, compBytes) {
  if (((tcMode === null) || al_equal(tcMode, ""))) {
    return xalCompilerCacheKey(target, compBytes);
  } else {
    return xalHash16Multi([xalCacheFormatVer(), target, ("tc:" + tcMode), sha256(compBytes)]);
  }
}

/** Accumulate (path, src-hash16) pairs from fstats into a multi-part manifest content hash. */
/** @param {XalVecList} fstats @param {XalStrList} acc @returns {string} */
function xalManifestKeyLoop(fstats, acc) {
  if ((fstats === null)) {
    return xalHash16Multi(reverse(acc));
  } else {
    const fs = head(fstats);
    return xalManifestKeyLoop(tail(fstats), cons(al_at(fs, 4n), cons(al_at(fs, 1n), acc)));
  }
}

/** Compute the XPL2 manifest-level cache key over the scanner version, compiler key, and every source path and content hash. */
/** @param {string} compKey @param {XalVecList} fstats @returns {string} */
function xalManifestKey(compKey, fstats) {
  return xalManifestKeyLoop(fstats, ["xpl2", xalSigScannerVer(), compKey]);
}

/**
 * Binary Plan Cache (_plan_v2.bin, magic "XPL2")
 * Pack a list of strings as u32-length-prefixed binary records for the XPL2 plan file.
 */
/** @param {XalStrList} xs @param {XalStrList} acc @returns {string} */
function xalPackStrList(xs, acc) {
  if ((xs === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const s = head(xs);
    return xalPackStrList(tail(xs), cons(s, cons(bytesU32(al_len(s)), acc)));
  }
}

/** Atomically write and HMAC-sign the XPL2 manifest plan cache (_plan_v2*.bin). */
/** @param {string} key @param {string} planPath @param {string} mkey @param {boolean} includeStdlib @param {XalStrList} allX2Paths @caps (!io !fs) @returns {boolean} */
function xalSavePlan(key, planPath, mkey, includeStdlib, allX2Paths) {
  const hdr = [bytesU32(xalListLen(allX2Paths)), bytesU32((al_truthy(includeStdlib) ? 1n : 0n)), mkey, "XPL2"];
  const blob = xalPackStrList(allX2Paths, hdr);
  return xalAtomicWriteAuth(key, blob, planPath, 420n, "plan");
}

/** Check whether a decoded cache path string contains an embedded NUL byte. */
/** @param {string} s @param {bigint} i @param {bigint} n @returns {boolean} */
function xalHasNulP(s, i, n) {
  if ((i >= n)) {
    return null;
  } else if ((al_at(s, i) === 0n)) {
    return true;
  } else {
    return xalHasNulP(s, al_wrap((i + 1n)), n);
  }
}

/** Compare a segment by length and bytes so validation never copies the path. */
// local
/** @param {string} s @param {bigint} start @param {bigint} end @returns {boolean} */
function xalBadPlanSegmentP(s, start, end) {
  const width = al_wrap((end - start));
  return (
    al_bool((width === 0n)) ||
    (
      al_bool((width <= 2n)) &&
      (
        al_bool((al_at(s, start) === 46n)) &&
        (al_bool((width === 1n)) || al_bool((al_at(s, al_wrap((start + 1n))) === 46n)))
      )
    )
  );
}

/** Reject empty, '.', or '..' path segments by jumping from separator to separator. */
// local
/** @param {string} s @param {bigint} n @param {bigint} start @returns {boolean} */
function xalBadRelSegsP(s, n, start) {
  const slash = bytesFindByte(s, start, 47n);
  if ((slash < 0n)) {
    return xalBadPlanSegmentP(s, start, n);
  } else {
    return al_or(xalBadPlanSegmentP(s, start, slash), () => xalBadRelSegsP(s, n, al_wrap((slash + 1n))));
  }
}

/** Validate plan paths without building a prefix or copying the basename out of the packed path. */
// local
/** @param {string} p @param {string} cacheDir @returns {boolean} */
function xalValidPlanPathP(p, cacheDir) {
  const pn = al_len(p);
  const cn = al_len(cacheDir);
  if (((pn === 0n) || (bytesFindByte(p, 0n, 0n) >= 0n))) {
    return null;
  } else if (((cn === 0n) || al_equal(cacheDir, "."))) {
    return al_bool((!(al_truthy(xalBadRelSegsP(p, pn, 0n)))));
  } else {
    const start = ((al_at(cacheDir, al_wrap((cn - 1n))) === 47n) ? cn : al_wrap((cn + 1n)));
    return (
      (start < pn)
        ? (
          al_truthy(stringEqAt(p, 0n, cacheDir))
            ? (
              al_bool((al_at(p, al_wrap((start - 1n))) === 47n)) &&
              (
                al_bool((bytesFindByte(p, start, 47n) < 0n)) &&
                al_bool((!(al_truthy(xalBadPlanSegmentP(p, start, pn)))))
              )
            )
            : null
        )
        : null
    );
  }
}

/**
 * Decode and validate each object path, rejecting plans copied outside their original cache directory.
 * Stat only while estimating parallel work; the authenticated reader handles absence on either path.
 */
// local
/** @param {string} buf @param {bigint} pos @param {bigint} n @param {bigint} rem @param {string} cacheDir @param {XalStrList} acc @param {bigint} bytesLeft @caps (!fs-ro !try) */
function xalDecPlanPaths(buf, pos, n, rem, cacheDir, acc, bytesLeft) {
  if ((rem <= 0n)) {
    if ((pos === n)) {
      return [reverse(acc), true, al_bool((bytesLeft === 0n))];
    } else {
      return [null, null, null];
    }
  } else if ((pos >= n)) {
    return [null, null, null];
  } else {
    const [p, np] = xalReadStrAt(buf, pos);
    if ((!(al_truthy(xalValidPlanPathP(p, cacheDir))))) {
      return [null, null, null];
    } else if ((bytesLeft === 0n)) {
      return xalDecPlanPaths(buf, np, n, al_wrap((rem - 1n)), cacheDir, cons(p, acc), 0n);
    } else {
      const st = xalStatQuiet(p);
      if ((st === null)) {
        return [null, null, null];
      } else {
        const size = head(st);
        const left = ((size >= bytesLeft) ? 0n : al_wrap((bytesLeft - size)));
        return xalDecPlanPaths(buf, np, n, al_wrap((rem - 1n)), cacheDir, cons(p, acc), left);
      }
    }
  }
}

/** Authenticate _plan_v2.bin, match its manifest key, and verify every referenced .xao2 artifact passes HMAC verification in parallel. */
/** @caps (!fs-ro !actors !try) */
function xalTryLoadPlanPar(key, planPath, mkey, cacheDir, workers) {
  const buf = xalReadAuthentic(key, planPath);
  if ((buf === null)) {
    return [null, null, null, null];
  } else if ((al_len(buf) < 76n)) {
    throw new Error("Truncated _plan_v2.bin header");
  } else {
    if (((al_len(buf) < 76n) || (!(al_truthy(stringEqAt(buf, 0n, "XPL2")))))) {
      throw new Error("Invalid _plan_v2.bin header");
    } else if ((!(al_truthy(stringEqAt(buf, 4n, mkey))))) {
      return [null, null, null, null];
    } else {
      const incStd = al_bool((!(xalReadU32At(buf, 68n) === 0n)));
      const cnt = xalReadU32At(buf, 72n);
      if (((cnt < 0n) || (cnt > 1000000n))) {
        throw new Error("Invalid _plan_v2.bin entry count");
      } else {
        const [paths, ok, parallelWork] = xalDecPlanPaths(buf, 76n, al_len(buf), cnt, cacheDir, null, (((workers > 1n) && (cnt >= 16n)) ? 4194304n : 0n));
        if ((!al_truthy(ok))) {
          return [null, null, null, null];
        } else {
          const [raws, authentic] = xalReadPlanObjectsPar(key, paths, workers, parallelWork);
          if (al_truthy(authentic)) {
            return [true, incStd, paths, raws];
          } else {
            return [null, null, null, null];
          }
        }
      }
    }
  }
}

/** Authenticate _plan_v2.bin, match its manifest key, and verify every referenced .xao2 artifact passes HMAC verification. */
/** @param {string} key @param {string} planPath @param {string} mkey @param {string} cacheDir @caps (!fs-ro !try) */
function xalTryLoadPlan(key, planPath, mkey, cacheDir) {
  const buf = xalReadAuthentic(key, planPath);
  if ((buf === null)) {
    return [null, null, null, null];
  } else if ((al_len(buf) < 76n)) {
    throw new Error("Truncated _plan_v2.bin header");
  } else {
    if (((al_len(buf) < 76n) || (!(al_truthy(stringEqAt(buf, 0n, "XPL2")))))) {
      throw new Error("Invalid _plan_v2.bin header");
    } else if ((!(al_truthy(stringEqAt(buf, 4n, mkey))))) {
      return [null, null, null, null];
    } else {
      const incStd = al_bool((!(xalReadU32At(buf, 68n) === 0n)));
      const cnt = xalReadU32At(buf, 72n);
      if (((cnt < 0n) || (cnt > 1000000n))) {
        throw new Error("Invalid _plan_v2.bin entry count");
      } else {
        const [paths, ok, _parallelWork] = xalDecPlanPaths(buf, 76n, al_len(buf), cnt, cacheDir, null, 0n);
        if ((!al_truthy(ok))) {
          return [null, null, null, null];
        } else {
          const [raws, authentic] = xalReadPlanObjects(key, paths, null);
          if (al_truthy(authentic)) {
            return [true, incStd, paths, raws];
          } else {
            return [null, null, null, null];
          }
        }
      }
    }
  }
}

/** Stage 1 helper: check precomputed (idx, read-path, sz, mt, h16) against sig cache keyed by orig-path */
/** @param {XalStrList} origPaths @param {XalVecList} fstats @param {XalVecMap} sigCache @param {XalStrList} hashesRev @param {XalIntList} sizesRev @param {XalIdxVecMap} hitsMap @param {XalVecList} missesRev @returns {readonly unknown[]} */
function xalPrepSources(origPaths, fstats, sigCache, hashesRev, sizesRev, hitsMap, missesRev) {
  if ((fstats === null)) {
    return [reverse(hashesRev), reverse(sizesRev), hitsMap, reverse(missesRev)];
  } else {
    const origP = head(origPaths);
    const fs = head(fstats);
    const idx = al_at(fs, 0n);
    const readP = al_at(fs, 1n);
    const sz = al_at(fs, 2n);
    const mt = al_at(fs, 3n);
    const h16 = al_at(fs, 4n);
    const sigH16 = xalSigEntryHash(h16);
    const ent = sigCache.get(origP);
    if ((al_truthy(ent) &&
      al_equal(al_at(ent, 0n), sz) &&
      al_equal(al_at(ent, 1n), mt) &&
      al_equal(al_at(ent, 2n), sigH16))) {
      return xalPrepSources(tail(origPaths), tail(fstats), sigCache, cons(h16, hashesRev), cons(sz, sizesRev), mapPut(hitsMap, idx, ent), missesRev);
    } else {
      return xalPrepSources(tail(origPaths), tail(fstats), sigCache, cons(h16, hashesRev), cons(sz, sizesRev), hitsMap, cons([idx, readP, sz, mt, h16, origP], missesRev));
    }
  }
}

/** Split manifest sources into signature-cache hits and scan misses using size, mtime, and SHA-256 hash16. */
/** @param {XalStrList} origPaths @param {XalVecList} fstats @param {XalVecMap} sigCache */
function xalPrepAllSources(origPaths, fstats, sigCache) {
  const r = xalPrepSources(origPaths, fstats, sigCache, null, null, new Map(), null);
  return [al_at(r, 0n), al_at(r, 1n), al_at(r, 2n), al_at(r, 3n)];
}

/** Combine signature-cache hits and newly scanned summaries in manifest order, updating the sig cache and stdlib flag. */
/** @param {XalStrList} paths @param {bigint} idx @param {XalIdxVecMap} hitMap @param {ReadonlyMap<bigint, unknown>} missMap @param {XalVecMap} sigCache @param {XalVecList} sumsRev @param {boolean} hasStd @returns {readonly unknown[]} */
function xalMergeSummaries(paths, idx, hitMap, missMap, sigCache, sumsRev, hasStd) {
  if ((paths === null)) {
    return [reverse(sumsRev), sigCache, hasStd];
  } else {
    const p = head(paths);
    const h = hitMap.get(idx);
    const sum_2 = (al_truthy(h) ? h : missMap.get(idx));
    const ncache = (al_truthy(h) ? sigCache : mapPut(sigCache, p, sum_2));
    const nhstd = (al_truthy(hasStd) ? hasStd : al_at(sum_2, 3n));
    return xalMergeSummaries(tail(paths), al_wrap((idx + 1n)), hitMap, missMap, ncache, cons(sum_2, sumsRev), nhstd);
  }
}

/** Merge all unit signature summaries and detect whether any user file defines xa-std-parse-lisp. */
/** @param {XalStrList} paths @param {XalIdxVecMap} hitMap @param {ReadonlyMap<bigint, unknown>} missMap @param {XalVecMap} sigCache */
function xalMergeAllSummaries(paths, hitMap, missMap, sigCache) {
  const r = xalMergeSummaries(paths, 0n, hitMap, missMap, sigCache, null, null);
  return [al_at(r, 0n), al_at(r, 1n), al_at(r, 2n)];
}

/** Return the first source path whose parallel signature scan failed (e.g., source modified mid-build), or nil. */
/** @param {XalVecList} jobs @param {ReadonlyMap<bigint, unknown>} scans */
function xalFirstMissingScan(jobs, scans) {
  if ((jobs === null)) {
    return null;
  } else {
    const job = head(jobs);
    if (al_truthy(scans.get(al_at(job, 0n)))) {
      return xalFirstMissingScan(tail(jobs), scans);
    } else {
      return al_vec_get_or(job, 5n, al_at(job, 1n));
    }
  }
}

/** Advance past one packed EXPORT closure or cstring field (either local u32 offset or length-prefixed symbol). */
/** @param {string} ebin @param {bigint} pos @returns {bigint} */
function xalSkipExpField(ebin, pos) {
  const off = xalReadU32At(ebin, pos);
  if ((off === 4294967295n)) {
    const slen = xalReadU32At(ebin, al_wrap((pos + 4n)));
    xalCheckRange(ebin, al_wrap((pos + 8n)), slen, "export field");
    return al_wrap((pos + al_wrap((8n + slen))));
  } else {
    return al_wrap((pos + 4n));
  }
}

/** Seed the global function-arity map from the compiled _stdlib .xao2 object's packed EXPORT table. */
/** @param {string} ebin @param {bigint} pos @param {bigint} n @param {XalUniqIntMap} gmap @returns {XalUniqIntMap} */
function xalSeedStdlibSigs(ebin, pos, n, gmap) {
  if ((pos >= n)) {
    return gmap;
  } else {
    const [fn, p1] = xalReadStrAt(ebin, pos);
    const p2 = xalSkipExpField(ebin, p1);
    const p3 = xalSkipExpField(ebin, p2);
    const ar = xalU32ToI32(xalReadU32At(ebin, p3));
    return xalSeedStdlibSigs(ebin, al_wrap((p3 + 4n)), n, mapPut(gmap, stringDowncase(fn), ar));
  }
}

/** Merge one unit's ordered public definitions into global arity, uniqueness, and capability maps (last-def-wins). */
/** @param {string} tbin @param {bigint} pos @param {bigint} n @param {XalIntMap} gmap @param {XalIntMap} umap @param {XalIntMap} cmap */
function xalMergeTopOrdBin(tbin, pos, n, gmap, umap, cmap) {
  if ((pos >= n)) {
    return [gmap, umap, cmap];
  } else {
    const [nm, p1] = xalReadStrAt(tbin, pos);
    const ar = xalU32ToI32(xalReadU32At(tbin, p1));
    return xalMergeTopOrdBin(tbin, al_wrap((p1 + 4n)), n, mapPut(gmap, nm, ar), (umap.has(nm) ? mapDel(umap, nm) : umap), (cmap.has(nm) ? mapDel(cmap, nm) : cmap));
  }
}

/** Fold every unit's packed public definitions, !unique masks, and capability masks into the global signature maps. */
/** @param {XalVecList} sums @param {XalIntMap} gmap @param {XalIntMap} umap @param {XalIntMap} cmap */
function xalMergeAllSigsLoop(sums, gmap, umap, cmap) {
  if ((sums === null)) {
    return [gmap, umap, cmap];
  } else {
    const sum_2 = head(sums);
    const tbin = al_at(sum_2, 4n);
    const ubin = al_at(sum_2, 8n);
    const cpbin = al_at(sum_2, 9n);
    const [gm1, um1, cm1] = xalMergeTopOrdBin(tbin, 0n, al_len(tbin), gmap, umap, cmap);
    const um2 = ((al_len(ubin) === 0n) ? um1 : xalUnpackU64MapLoop(ubin, 0n, al_len(ubin), um1));
    const cm2 = ((al_len(cpbin) === 0n) ? cm1 : xalUnpackU64MapLoop(cpbin, 0n, al_len(cpbin), cm1));
    return xalMergeAllSigsLoop(tail(sums), gm1, um2, cm2);
  }
}

/** Build the merged cross-unit global arity, uniqueness, and capability maps from all unit summaries. */
/** @param {XalVecList} sums @param {XalIntMap} gmap @param {XalIntMap} umap @param {XalIntMap} cmap */
function xalMergeAllSigs(sums, gmap, umap, cmap) {
  return xalMergeAllSigsLoop(sums, gmap, umap, cmap);
}

/** Encode an extern signature entry as arity, (arity . umask), or (arity umask . cmask) depending on nonzero masks. */
/** @param {string} sym_2 @param {bigint} ar @param {XalIntMap} umap @param {XalIntMap} cmap */
function xalExtSigVal(sym_2, ar, umap, cmap) {
  const um = (() => {
    const u = al_map_get_or(umap, sym_2, 0n);
    if ((u > 0n)) {
      return u;
    } else {
      return 0n;
    }
  })();
  const cm = (() => {
    const c = al_map_get_or(cmap, sym_2, 0n);
    if ((c > 0n)) {
      return c;
    } else {
      return 0n;
    }
  })();
  if ((cm > 0n)) {
    return cons(ar, cons(um, cm));
  } else if ((um > 0n)) {
    return cons(ar, um);
  } else {
    return ar;
  }
}

/** Resolve a unit's external candidate symbols against global signature maps into an externs alist. */
/** @param {string} cbin @param {bigint} pos @param {bigint} n @param {XalIntMap} gmap @param {XalIntMap} umap @param {XalIntMap} cmap @param {readonly XalStrAnyPair[]} acc @returns {readonly XalStrAnyPair[]} */
function xalCollectExternsBin(cbin, pos, n, gmap, umap, cmap, acc) {
  if ((pos >= n)) {
    return acc;
  } else {
    const [sym_2, npos] = xalReadStrAt(cbin, pos);
    const v = gmap.get(sym_2);
    if (al_truthy(v)) {
      return xalCollectExternsBin(cbin, npos, n, gmap, umap, cmap, cons(cons(sym_2, xalExtSigVal(sym_2, v, umap, cmap)), acc));
    } else {
      return xalCollectExternsBin(cbin, npos, n, gmap, umap, cmap, acc);
    }
  }
}

/** Check whether any manifest unit declares external (import ...) dependencies. */
/** @param {XalVecList} sums @returns {boolean} */
function xalAnyImportsP(sums) {
  if ((sums === null)) {
    return null;
  } else if ((al_len(al_at(head(sums), 6n)) > 0n)) {
    return true;
  } else {
    return xalAnyImportsP(tail(sums));
  }
}

/** Index '<module>/<fn>' global definitions by module prefix (supporting hierarchical modules a/b/fn) for fast import extern expansion. */
/** @param {XalStrList} keys @param {XalIntMap} gmap @param {XalIntMap} umap @param {XalIntMap} cmap @param {ReadonlyMap<string, readonly XalStrAnyPair[]>} msm @returns {ReadonlyMap<string, readonly XalStrAnyPair[]>} */
function xalBuildModSigMapLoop(keys, gmap, umap, cmap, msm) {
  if ((keys === null)) {
    return msm;
  } else {
    const k = head(keys);
    const sl = xalXifLastSlash(k, 0n, al_len(k), -1n);
    if ((sl <= 0n)) {
      return xalBuildModSigMapLoop(tail(keys), gmap, umap, cmap, msm);
    } else {
      const mname = al_sub(k, 0n, sl);
      const ent = cons(k, xalExtSigVal(k, al_map_get_or(gmap, k, 0n), umap, cmap));
      const cur = al_map_get_or(msm, mname, null);
      return xalBuildModSigMapLoop(tail(keys), gmap, umap, cmap, mapPut(msm, mname, cons(ent, cur)));
    }
  }
}

/** Build the module->signatures index when at least one unit uses (import ...). */
/** @param {XalVecList} sums @param {XalIntMap} gmap @param {XalIntMap} umap @param {XalIntMap} cmap @returns {ReadonlyMap<string, readonly XalStrAnyPair[]>} */
function xalBuildModSigMap(sums, gmap, umap, cmap) {
  if (al_truthy(xalAnyImportsP(sums))) {
    return xalBuildModSigMapLoop(mapKeys(gmap), gmap, umap, cmap, new Map());
  } else {
    return new Map();
  }
}

/** Build a set of a unit's own public definition names so imported module signatures never shadow self definitions. */
/** @param {string} tbin @param {bigint} pos @param {bigint} n @param {XalUniqStrSet} acc @returns {XalUniqStrSet} */
function xalCollectTbinSet(tbin, pos, n, acc) {
  if ((pos >= n)) {
    return acc;
  } else {
    const [nm, p1] = xalReadStrAt(tbin, pos);
    return xalCollectTbinSet(tbin, al_wrap((p1 + 4n)), n, mapPut(acc, nm, true));
  }
}

/** Resolve a unit's candidate symbol references into a deduplicated externs HAMT map. */
/** @param {string} cbin @param {bigint} pos @param {bigint} n @param {XalIntMap} gmap @param {XalIntMap} umap @param {XalIntMap} cmap @param {XalUniqAnyMap} acc @returns {XalUniqAnyMap} */
function xalCollectExternsMap(cbin, pos, n, gmap, umap, cmap, acc) {
  if ((pos >= n)) {
    return acc;
  } else {
    const [sym_2, npos] = xalReadStrAt(cbin, pos);
    const v = gmap.get(sym_2);
    if (al_truthy(v)) {
      return xalCollectExternsMap(cbin, npos, n, gmap, umap, cmap, mapPut(acc, sym_2, xalExtSigVal(sym_2, v, umap, cmap)));
    } else {
      return xalCollectExternsMap(cbin, npos, n, gmap, umap, cmap, acc);
    }
  }
}

/** Add an imported module's exported signatures to a unit's externs map, skipping names defined by the unit itself. */
/** @param {readonly XalStrAnyPair[]} ents @param {XalStrSet} selfSigs @param {XalUniqAnyMap} acc @returns {XalUniqAnyMap} */
function xalAddModSigs(ents, selfSigs, acc) {
  if ((ents === null)) {
    return acc;
  } else {
    const e = head(ents);
    const k = head(e);
    if (selfSigs.has(k)) {
      return xalAddModSigs(tail(ents), selfSigs, acc);
    } else {
      return xalAddModSigs(tail(ents), selfSigs, mapPut(acc, k, tail(e)));
    }
  }
}

/** Expand all (import <mod>) declarations in a unit into its externs map. */
/** @param {string} ibin @param {bigint} pos @param {bigint} n @param {ReadonlyMap<string, readonly XalStrAnyPair[]>} modSigMap @param {XalStrSet} selfSigs @param {XalUniqAnyMap} acc @returns {XalUniqAnyMap} */
function xalCollectImportExterns(ibin, pos, n, modSigMap, selfSigs, acc) {
  if ((pos >= n)) {
    return acc;
  } else {
    const [impMod, npos] = xalReadStrAt(ibin, pos);
    const ents = al_map_get_or(modSigMap, impMod, null);
    return xalCollectImportExterns(ibin, npos, n, modSigMap, selfSigs, xalAddModSigs(ents, selfSigs, acc));
  }
}

/** Convert a HAMT map into an association list over the given key list. */
/** @template K, V @param {readonly K[]} keys @param {ReadonlyMap<K, V>} mp @param {readonly [K, V][]} acc @returns {readonly [K, V][]} */
function xalMapToAlist(keys, mp, acc) {
  if ((keys === null)) {
    return acc;
  } else {
    const key = head(keys);
    return xalMapToAlist(tail(keys), mp, cons(cons(key, mp.get(key)), acc));
  }
}

/**
 * The compiler itself derives each module's interface (`xa-xao-iface`, run once
 * per distinct source+compiler and cached as an authenticated xif_<key>.xif
 * file). Line protocol: "XIF1" / "T trig..." / "M <meta>" / "S <name> <ar> <stub>".
 * A dependent module receives (xif-meta ..)/(xif-sig ..) items for exactly the
 * sibling names it references; they are part of its object cache key, so a
 * changed interface recompiles precisely the dependents that use it.
 * Find the offset of the next LF byte or end-of-text in an XIF1 interface buffer.
 */
/** @param {string} text @param {bigint} pos @param {bigint} n @returns {bigint} */
function xalXifLineEnd(text, pos, n) {
  const nl = stringFind(text, "\n", pos);
  if ((nl < 0n)) {
    return n;
  } else {
    return nl;
  }
}

/** Split an XIF1 'T' trigger line on ASCII spaces and unescape each token, failing closed on malformed escapes. */
/** @param {string} s @param {bigint} i @param {bigint} n @param {bigint} start @param {XalStrList} acc */
function xalXifSplitSp(s, i, n, start, acc) {
  if ((i >= n)) {
    if ((start < n)) {
      const u = xalUnescSlice(s, start, n);
      if ((u === null)) {
        return [null, "Malformed interface trigger line"];
      } else {
        return [reverse(cons(u, acc)), null];
      }
    } else {
      return [reverse(acc), null];
    }
  } else if ((al_at(s, i) === 32n)) {
    if ((start < i)) {
      const u = xalUnescSlice(s, start, i);
      if ((u === null)) {
        return [null, "Malformed interface trigger line"];
      } else {
        return xalXifSplitSp(s, al_wrap((i + 1n)), n, al_wrap((i + 1n)), cons(u, acc));
      }
    } else {
      return xalXifSplitSp(s, al_wrap((i + 1n)), n, al_wrap((i + 1n)), acc);
    }
  } else {
    return xalXifSplitSp(s, al_wrap((i + 1n)), n, start, acc);
  }
}

/** Reverse single-line XIF1 payload escapes (\\, \n, \r) on s[a,b), returning nil on malformed escapes or raw CR/LF. */
/** @param {string} s @param {bigint} i @param {bigint} b @param {bigint} start @param {XalStrList} acc */
function xalXifUnescLineLoop(s, i, b, start, acc) {
  if ((i >= b)) {
    return bytesConcat(reverse(cons(al_sub(s, start, b), acc)));
  } else if (((al_at(s, i) === 10n) || (al_at(s, i) === 13n))) {
    return null;
  } else if ((!(al_at(s, i) === 92n))) {
    return xalXifUnescLineLoop(s, al_wrap((i + 1n)), b, start, acc);
  } else if ((al_wrap((i + 1n)) >= b)) {
    return null;
  } else {
    const c = al_at(s, al_wrap((i + 1n)));
    const rep = ((c === 92n) ? "\\" : ((c === 110n) ? "\n" : ((c === 114n) ? "\r" : null)));
    if ((rep === null)) {
      return null;
    } else {
      return xalXifUnescLineLoop(s, al_wrap((i + 2n)), b, al_wrap((i + 2n)), cons(rep, cons(al_sub(s, start, i), acc)));
    }
  }
}

/** Decode an escaped XIF1 'M' or 'S' payload slice, returning nil if framing escapes are malformed. */
/** @param {string} s @param {bigint} a @param {bigint} b */
function xalXifUnescLine(s, a, b) {
  if ((a >= b)) {
    return null;
  } else {
    return xalXifUnescLineLoop(s, a, b, a, null);
  }
}

/** Check that xs is a proper list of non-empty strings (for validating __xa_mod_meta export/nullary/macro lists). */
/** @returns {boolean} */
function xalXifStrListP(xs) {
  if ((xs === null)) {
    return true;
  } else if ((pairp(xs) && stringp(head(xs)) && (al_len(head(xs)) > 0n))) {
    return xalXifStrListP(tail(xs));
  } else {
    return null;
  }
}

/** Check that xs is a proper list of (non-empty-string . non-neg-int) pairs (for validating __xa_mod_meta type lists). */
/** @returns {boolean} */
function xalXifTypListP(xs) {
  if ((xs === null)) {
    return true;
  } else if (pairp(xs)) {
    const e = head(xs);
    if ((pairp(e) && stringp(head(e)) && (al_len(head(e)) > 0n) && numberp(tail(e)) && (tail(e) >= 0n))) {
      return xalXifTypListP(tail(xs));
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/**
 * Check the parameter list of one Wave-T9C trait method: `(("<param>" <type>) ...)`, never dotted pairs, so a
 * record stays readable by the one reader every tool shares.
 */
/** @returns {boolean} */
function xalXifTraitParamsP(ps) {
  if ((ps === null)) {
    return true;
  } else if (pairp(ps)) {
    const p = head(ps);
    if ((pairp(p) &&
      al_truthy(xalXifProperListP(p)) &&
      (xalListLen(p) === 2n) &&
      stringp(head(p)) &&
      (al_len(head(p)) > 0n))) {
      return xalXifTraitParamsP(tail(ps));
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/**
 * Check the optional contract slot of a trait method: a non-empty proper list of `(requires e ...)` /
 * `(ensures e ...)` / `(decreases e ...)` clauses, mirroring the compiler's `xa-tr-valid-ctrs-p`.
 */
/** @returns {boolean} */
function xalXifTraitCtrsP(cs) {
  if ((cs === null)) {
    return true;
  } else if (pairp(cs)) {
    const c = head(cs);
    if ((pairp(c) &&
      al_truthy(xalXifProperListP(c)) &&
      symbolp(head(c)) &&
      (!(head(c) === null)) &&
      pairp(tail(c)) &&
      al_truthy((() => {
        const h = stringDowncase(al_str(head(c)));
        return (al_equal(h, "requires") || (al_equal(h, "ensures") || al_equal(h, "decreases")));
      })()))) {
      return xalXifTraitCtrsP(tail(cs));
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/**
 * Check the method list of a __xa_trait_meta record: each entry is
 * `("<Method>" (("<param>" <type>) ...) <ret> ("<eff>" ...) [((requires ...) (ensures ...) ...)])` with a declared
 * return type; the fifth slot carries the method's contracts to impls in sibling units.
 */
/** @returns {boolean} */
function xalXifTraitMethodsP(ms) {
  if ((ms === null)) {
    return true;
  } else if (pairp(ms)) {
    const m = head(ms);
    if ((pairp(m) &&
      al_truthy(xalXifProperListP(m)) &&
      ((xalListLen(m) === 4n) ||
        ((xalListLen(m) === 5n) && pairp(nth(4n, m)) && al_truthy(xalXifTraitCtrsP(nth(4n, m))))) &&
      stringp(nth(0n, m)) &&
      (al_len(nth(0n, m)) > 0n) &&
      al_truthy(xalXifTraitParamsP(nth(1n, m))) &&
      (!(nth(2n, m) === null)) &&
      al_truthy(xalXifStrListP(nth(3n, m))))) {
      return xalXifTraitMethodsP(tail(ms));
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/**
 * Check the method list of a __xa_impl_meta record: each entry is `("<method>" "<mangled>")`, pairing a trait
 * method with the impl helper name the shared mangling contract gives it.
 */
/** @returns {boolean} */
function xalXifImplMethodsP(ms) {
  if ((ms === null)) {
    return true;
  } else if (pairp(ms)) {
    const m = head(ms);
    if ((pairp(m) &&
      al_truthy(xalXifProperListP(m)) &&
      (xalListLen(m) === 2n) &&
      stringp(nth(0n, m)) &&
      (al_len(nth(0n, m)) > 0n) &&
      stringp(nth(1n, m)) &&
      (al_len(nth(1n, m)) > 0n))) {
      return xalXifImplMethodsP(tail(ms));
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/**
 * Validate that an unescaped XIF1 'M' payload parses as one well-formed __xa_struct_meta, __xa_data_meta, __xa_data_base, __xa_type_meta, or __xa_mod_meta form.
 * A __xa_type_meta record must carry its type-parameter list (effect parameters included, as "!e") in slot
 * 3 with exactly `arity` entries, so a record with tparams and target swapped is rejected here rather than
 * reaching the compiler's own interface validation.
 */
/** @param {string} m @returns {boolean} */
function xalXifValidMetaP(m) {
  const r = tryParseLisp(m);
  if ((!(al_eq(al_at(r, 0n), sym("ok"))))) {
    return null;
  } else {
    const fs = al_at(r, 1n);
    return (
      pairp(fs)
        ? (
          (tail(fs) === null)
            ? (() => {
              const f = head(fs);
              return (
                pairp(f)
                  ? (
                    al_truthy(xalXifProperListP(f))
                      ? (
                        symbolp(head(f))
                          ? (() => {
                            const h = stringDowncase(al_str(head(f)));
                            if (al_equal(h, "__xa_struct_meta")) {
                              return (
                                (xalListLen(f) >= 4n)
                                  ? (
                                    stringp(nth(1n, f))
                                      ? (
                                        (al_len(nth(1n, f)) > 0n)
                                          ? (
                                            numberp(nth(2n, f))
                                              ? ((!(f64p(nth(2n, f)))) ? ((nth(2n, f) >= 0n) ? xalXifProperListP(nth(3n, f)) : null) : null)
                                              : null
                                          )
                                          : null
                                      )
                                      : null
                                  )
                                  : null
                              );
                            } else if (al_equal(h, "__xa_data_meta")) {
                              return (
                                (xalListLen(f) >= 4n)
                                  ? (
                                    stringp(nth(1n, f))
                                      ? (
                                        (al_len(nth(1n, f)) > 0n)
                                          ? (numberp(nth(2n, f)) ? ((!(f64p(nth(2n, f)))) ? xalXifProperListP(nth(3n, f)) : null) : null)
                                          : null
                                      )
                                      : null
                                  )
                                  : null
                              );
                            } else if (al_equal(h, "__xa_data_base")) {
                              return (
                                al_bool((xalListLen(f) === 3n)) &&
                                (
                                  stringp(nth(1n, f)) &&
                                  (
                                    al_bool((al_len(nth(1n, f)) > 0n)) &&
                                    (
                                      numberp(nth(2n, f)) &&
                                      (
                                        al_bool((!(f64p(nth(2n, f))))) &&
                                        (
                                          al_bool((nth(2n, f) >= 1000n)) &&
                                          (
                                            al_bool((nth(2n, f) < 6401000n)) &&
                                            al_bool((al_mod(al_wrap((nth(2n, f) - 1000n)), 64n) === 0n))
                                          )
                                        )
                                      )
                                    )
                                  )
                                )
                              );
                            } else if (al_equal(h, "__xa_type_meta")) {
                              return (
                                (xalListLen(f) === 5n)
                                  ? (
                                    stringp(nth(1n, f))
                                      ? (
                                        (al_len(nth(1n, f)) > 0n)
                                          ? (
                                            numberp(nth(2n, f))
                                              ? (
                                                (!(f64p(nth(2n, f))))
                                                  ? (
                                                    (nth(2n, f) >= 0n)
                                                      ? (
                                                        al_truthy(xalXifStrListP(nth(3n, f)))
                                                          ? al_bool((xalListLen(nth(3n, f)) === nth(2n, f)))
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
                            } else if (al_equal(h, "__xa_trait_meta")) {
                              return (
                                (xalListLen(f) === 5n)
                                  ? (
                                    stringp(nth(1n, f))
                                      ? (
                                        (al_len(nth(1n, f)) > 0n)
                                          ? (
                                            stringp(nth(2n, f))
                                              ? (
                                                (al_len(nth(2n, f)) > 0n)
                                                  ? (
                                                    stringp(nth(3n, f))
                                                      ? (
                                                        (al_len(nth(3n, f)) > 0n)
                                                          ? (
                                                            al_truthy(xalXifProperListP(nth(4n, f)))
                                                              ? (pairp(nth(4n, f)) ? xalXifTraitMethodsP(nth(4n, f)) : null)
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
                            } else if (al_equal(h, "__xa_impl_meta")) {
                              return (
                                (xalListLen(f) === 4n)
                                  ? (
                                    stringp(nth(1n, f))
                                      ? (
                                        (al_len(nth(1n, f)) > 0n)
                                          ? (
                                            stringp(nth(2n, f))
                                              ? (
                                                (al_len(nth(2n, f)) > 0n)
                                                  ? (
                                                    al_truthy(xalXifProperListP(nth(3n, f)))
                                                      ? (pairp(nth(3n, f)) ? xalXifImplMethodsP(nth(3n, f)) : null)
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
                            } else if (al_equal(h, "__xa_mod_meta")) {
                              return (
                                (xalListLen(f) === 6n)
                                  ? (
                                    stringp(nth(1n, f))
                                      ? (
                                        (al_len(nth(1n, f)) > 0n)
                                          ? (
                                            al_truthy(xalXifStrListP(nth(2n, f)))
                                              ? (
                                                al_truthy(xalXifTypListP(nth(3n, f)))
                                                  ? (al_truthy(xalXifStrListP(nth(4n, f))) ? xalXifStrListP(nth(5n, f)) : null)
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
                            } else {
                              return null;
                            }
                          })()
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
}

/** Check that xs is a proper list of non-nil symbols (generic/effect-polymorphic def header params). */
/** @returns {boolean} */
function xalXifSymListP(xs) {
  if ((xs === null)) {
    return true;
  } else if ((pairp(xs) && symbolp(head(xs)) && (!(head(xs) === null)))) {
    return xalXifSymListP(tail(xs));
  } else {
    return null;
  }
}

/** Check one def header type-parameter entry: a bare `a`/`!e` symbol or a Wave-T9C `(a Trait ...)` constraint. */
/** @returns {boolean} */
function xalXifHdrTparamP(x) {
  return (
    (symbolp(x) && (!(x === null)))
      ? true
      : (
        pairp(x)
          ? (al_truthy(xalXifProperListP(x)) ? (pairp(tail(x)) ? xalXifSymListP(x) : null) : null)
          : null
      )
  );
}

/** Check a def header's type-parameter list, accepting trait-constrained entries beside plain tparams. */
/** @returns {boolean} */
function xalXifHdrTparamListP(xs) {
  if ((xs === null)) {
    return true;
  } else if ((pairp(xs) && al_truthy(xalXifHdrTparamP(head(xs))))) {
    return xalXifHdrTparamListP(tail(xs));
  } else {
    return null;
  }
}

/** Check that xs is a proper nil-terminated list (rejecting dotted tails on XIF1 stubs). */
/** @returns {boolean} */
function xalXifProperListP(xs) {
  if ((xs === null)) {
    return true;
  } else if (pairp(xs)) {
    return xalXifProperListP(tail(xs));
  } else {
    return null;
  }
}

/** Count bound parameters in an XIF1 stub parameter list, excluding the `&rest` variadic marker. */
/** @param {bigint} acc @returns {bigint} */
function xalXifParamCount(ps, acc) {
  if ((ps === null)) {
    return acc;
  } else if ((symbolp(head(ps)) &&
    (!(head(ps) === null)) &&
    al_equal(stringDowncase(al_str(head(ps))), "&rest"))) {
    return xalXifParamCount(tail(ps), acc);
  } else {
    return xalXifParamCount(tail(ps), al_wrap((acc + 1n)));
  }
}

/** Validate that an unescaped XIF1 'S' stub parses as one plain or generic/effect-poly def/defun matching the declared name, with optional expected arity (`< 0` skips arity match). */
/** @param {string} name @param {bigint} ar @param {string} stub @returns {boolean} */
function xalXifValidStubArP(name, ar, stub) {
  const r = tryParseLisp(stub);
  if ((!(al_eq(al_at(r, 0n), sym("ok"))))) {
    return null;
  } else {
    const fs = al_at(r, 1n);
    return (
      pairp(fs)
        ? (
          (tail(fs) === null)
            ? (() => {
              const f = head(fs);
              return (
                pairp(f)
                  ? (
                    al_truthy(xalXifProperListP(f))
                      ? (
                        symbolp(head(f))
                          ? (
                            al_truthy((() => {
                              const h = stringDowncase(al_str(head(f)));
                              return (al_equal(h, "def") || al_equal(h, "defun"));
                            })())
                              ? (
                                pairp(tail(f))
                                  ? (
                                    pairp(tail(tail(f)))
                                      ? (
                                        pairp(tail(tail(tail(f))))
                                          ? (
                                            al_truthy(xalXifProperListP(nth(2n, f)))
                                              ? (
                                                ((ar < 0n) || (xalXifParamCount(nth(2n, f), 0n) === ar))
                                                  ? (() => {
                                                    const hdr = nth(1n, f);
                                                    if ((symbolp(hdr) && (!(hdr === null)))) {
                                                      return al_equal(stringDowncase(al_str(hdr)), stringDowncase(name));
                                                    } else if ((pairp(hdr) &&
                                                      symbolp(head(hdr)) &&
                                                      (!(head(hdr) === null)) &&
                                                      pairp(tail(hdr)) &&
                                                      al_truthy(xalXifHdrTparamListP(tail(hdr))))) {
                                                      return al_equal(stringDowncase(al_str(head(hdr))), stringDowncase(name));
                                                    } else {
                                                      return null;
                                                    }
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
              );
            })()
            : null
        )
        : null
    );
  }
}

/** Validate that an unescaped XIF1 'S' stub parses as one plain or generic/effect-poly def/defun matching the declared name with proper parameter list. */
/** @param {string} name @param {string} stub @returns {boolean} */
function xalXifValidStubP(name, stub) {
  return xalXifValidStubArP(name, -1n, stub);
}

/** S line body "name arity stub": returns (vec name arity stub-text) or nil */
/** @param {string} body */
function xalXifParseSig(body) {
  const n = al_len(body);
  const s1 = stringFind(body, " ", 0n);
  if ((s1 <= 0n)) {
    return null;
  } else {
    const s2 = stringFind(body, " ", al_wrap((s1 + 1n)));
    if ((s2 <= al_wrap((s1 + 1n)))) {
      return null;
    } else if ((!(al_truthy(xalIsIntSlice(body, al_wrap((s1 + 1n)), s2))))) {
      return null;
    } else {
      const nm = xalUnescSlice(body, 0n, s1);
      const stub = xalXifUnescLine(body, al_wrap((s2 + 1n)), n);
      if (((nm === null) || (stub === null))) {
        return null;
      } else {
        const [ar, ok] = xalParseIntSlice(body, al_wrap((s1 + 1n)), s2);
        if ((al_truthy(ok) && (ar >= 0n) && al_truthy(xalXifValidStubArP(nm, ar, stub)))) {
          return [nm, ar, stub];
        } else {
          return null;
        }
      }
    }
  }
}

/** Parses interface text -> (values (vec trigs metas sigs) err). metas: sexp texts, sigs: (vec name ar stub) in order. */
/** @param {string} text @param {bigint} pos @param {bigint} n @param {boolean} seenT @param {XalStrList} trigs @param {XalStrList} metas @param {XalVecList} sigs */
function xalXifParseLoop(text, pos, n, seenT, trigs, metas, sigs) {
  if ((pos >= n)) {
    return [[trigs, reverse(metas), reverse(sigs)], null];
  } else {
    const e = xalXifLineEnd(text, pos, n);
    const nxt = al_wrap((e + 1n));
    if ((e === pos)) {
      return xalXifParseLoop(text, nxt, n, seenT, trigs, metas, sigs);
    } else {
      const c = al_at(text, pos);
      if (((al_wrap((e - pos)) > 1n) && (al_at(text, al_wrap((pos + 1n))) === 32n))) {
        if ((c === 84n)) {
          if (al_truthy(seenT)) {
            return [null, "Duplicate interface trigger line"];
          } else {
            const [ts, terr] = xalXifSplitSp(text, al_wrap((pos + 2n)), e, al_wrap((pos + 2n)), null);
            if (al_truthy(terr)) {
              return [null, terr];
            } else {
              return xalXifParseLoop(text, nxt, n, true, ts, metas, sigs);
            }
          }
        } else if ((c === 77n)) {
          const m = xalXifUnescLine(text, al_wrap((pos + 2n)), e);
          if ((al_truthy(m) && al_truthy(xalXifValidMetaP(m)))) {
            return xalXifParseLoop(text, nxt, n, seenT, trigs, cons(m, metas), sigs);
          } else {
            return [null, "Malformed interface metadata line"];
          }
        } else if ((c === 83n)) {
          const sg = xalXifParseSig(al_sub(text, al_wrap((pos + 2n)), e));
          if (al_truthy(sg)) {
            return xalXifParseLoop(text, nxt, n, seenT, trigs, metas, cons(sg, sigs));
          } else {
            return [null, "Malformed interface signature line"];
          }
        } else {
          return [null, "Unknown interface line"];
        }
      } else if (((c === 84n) && (al_wrap((e - pos)) === 1n))) {
        if (al_truthy(seenT)) {
          return [null, "Duplicate interface trigger line"];
        } else {
          return xalXifParseLoop(text, nxt, n, true, null, metas, sigs);
        }
      } else {
        return [null, "Unknown interface line"];
      }
    }
  }
}

/** Validate the 'XIF1\n' header and parse a cached module interface into triggers, metas, and typed signatures. */
/** @param {string} text */
function xalXifParse(text) {
  if ((!(al_truthy(stringEqAt(text, 0n, "XIF1\n"))))) {
    return [null, "Invalid interface header"];
  } else {
    return xalXifParseLoop(text, 5n, al_len(text), null, null, null, null);
  }
}

/** Compute the content-addressed cache filename ('xif_<hash>.xif') for a unit's interface file. */
/** @param {string} cacheDir @param {string} compKey @param {string} h16 @returns {string} */
function xalXifPath(cacheDir, compKey, h16) {
  return xalPathJoin(cacheDir, ("xif_" + xalHash16Multi([compKey, "xif5", h16]) + ".xif"));
}

/** Check whether a byte is a true parse-lisp delimiter (whitespace 9/10/13/32 or syntax delimiters). */
/** @param {bigint} c @returns {boolean} */
function xalPrescanDelimP(c) {
  return (
    al_bool((c === 32n)) ||
    (
      al_bool((c === 10n)) ||
      (
        al_bool((c === 9n)) ||
        (
          al_bool((c === 13n)) ||
          (
            al_bool((c === 40n)) ||
            (
              al_bool((c === 41n)) ||
              (
                al_bool((c === 59n)) ||
                (
                  al_bool((c === 34n)) ||
                  (al_bool((c === 39n)) || (al_bool((c === 44n)) || al_bool((c === 96n))))
                )
              )
            )
          )
        )
      )
    )
  );
}

/** Scan end index of an unescaped Lisp atom token starting at i, stopping on true parse-lisp delimiters, escapes, or non-WS control bytes. */
/** @param {string} s @param {bigint} i @param {bigint} n @returns {bigint} */
function xalPrescanAtomEnd(s, i, n) {
  if ((i >= n)) {
    return i;
  } else {
    const c = al_at(s, i);
    if ((al_truthy(xalPrescanDelimP(c)) || (c < 32n) || (c === 124n) || (c === 92n))) {
      return i;
    } else {
      return xalPrescanAtomEnd(s, al_wrap((i + 1n)), n);
    }
  }
}

/** Test whether a top-level form head keyword requires XIF1 interface extraction. */
/** @param {string} tok @returns {boolean} */
function xalIfaceHeadKwP(tok) {
  return (
    al_equal(tok, "defmacro") ||
    (
      al_equal(tok, "module") ||
      (
        al_equal(tok, "struct") ||
        (
          al_equal(tok, "defstruct") ||
          (
            al_equal(tok, "data") ||
            (
              al_equal(tok, "trait") ||
              (
                al_equal(tok, "impl") ||
                (al_equal(tok, "type") || (al_equal(tok, "extern-c") || al_equal(tok, "export-c")))
              )
            )
          )
        )
      )
    )
  );
}

/** Conservatively scan source text to test whether xa-xao-iface could emit any non-empty triggers, metas, or sigs. */
/** @param {string} s @param {bigint} i @param {bigint} n @param {bigint} depth @param {bigint} hst @returns {boolean} */
function xalUnitMayHaveIfaceLoop(s, i, n, depth, hst) {
  if ((i >= n)) {
    return al_bool((!(depth === 0n)));
  } else {
    const c = al_at(s, i);
    if (((c === 32n) || (c === 10n) || (c === 9n) || (c === 13n))) {
      return xalUnitMayHaveIfaceLoop(s, bytesSkipWs(s, al_wrap((i + 1n))), n, depth, hst);
    } else if ((c < 32n)) {
      return true;
    } else if ((c === 59n)) {
      const nl = bytesFindByte(s, al_wrap((i + 1n)), 10n);
      return xalUnitMayHaveIfaceLoop(s, ((nl < 0n) ? n : al_wrap((nl + 1n))), n, depth, hst);
    } else if ((c === 34n)) {
      if (((hst >= 1n) && (hst <= 4n))) {
        return true;
      } else {
        return xalUnitMayHaveIfaceLoop(s, xalMacSkipStr(s, al_wrap((i + 1n)), n), n, depth, (((hst === 5n) || (hst === 6n)) ? 0n : hst));
      }
    } else if ((c === 124n)) {
      if (((hst >= 1n) && (hst <= 6n))) {
        return true;
      } else {
        const res = xalMacScanBar(s, al_wrap((i + 1n)), n, 0n, true);
        if (al_truthy(head(res))) {
          return true;
        } else {
          return xalUnitMayHaveIfaceLoop(s, tail(res), n, depth, 0n);
        }
      }
    } else if ((c === 92n)) {
      if (((hst >= 1n) && (hst <= 6n))) {
        return true;
      } else {
        return xalUnitMayHaveIfaceLoop(s, bytesScanAtom(s, al_wrap((i + 1n))), n, depth, 0n);
      }
    } else if (((c === 39n) || (c === 96n) || (c === 44n))) {
      if (((hst >= 1n) && (hst <= 4n))) {
        return true;
      } else {
        return xalUnitMayHaveIfaceLoop(s, al_wrap((i + 1n)), n, depth, 0n);
      }
    } else if (((c === 35n) && (al_wrap((i + 1n)) < n) && (al_at(s, al_wrap((i + 1n))) === 40n))) {
      if (((hst >= 1n) && (hst <= 4n))) {
        return true;
      } else {
        return xalUnitMayHaveIfaceLoop(s, al_wrap((i + 1n)), n, depth, 0n);
      }
    } else if ((c === 40n)) {
      if ((depth === 0n)) {
        return xalUnitMayHaveIfaceLoop(s, al_wrap((i + 1n)), n, 1n, 1n);
      } else if ((hst === 1n)) {
        return true;
      } else if ((hst === 2n)) {
        return true;
      } else if ((hst === 3n)) {
        return xalUnitMayHaveIfaceLoop(s, al_wrap((i + 1n)), n, al_wrap((depth + 1n)), 4n);
      } else if ((hst === 4n)) {
        return true;
      } else if ((hst === 5n)) {
        return xalUnitMayHaveIfaceLoop(s, al_wrap((i + 1n)), n, al_wrap((depth + 1n)), 6n);
      } else {
        return xalUnitMayHaveIfaceLoop(s, al_wrap((i + 1n)), n, al_wrap((depth + 1n)), 0n);
      }
    } else if ((c === 41n)) {
      if ((depth <= 0n)) {
        return true;
      } else if (((depth === 2n) && (hst === 4n))) {
        return xalUnitMayHaveIfaceLoop(s, al_wrap((i + 1n)), n, 1n, 5n);
      } else if ((depth === 1n)) {
        return xalUnitMayHaveIfaceLoop(s, al_wrap((i + 1n)), n, 0n, 0n);
      } else {
        return xalUnitMayHaveIfaceLoop(s, al_wrap((i + 1n)), n, al_wrap((depth - 1n)), 0n);
      }
    } else {
      const e = bytesScanAtom(s, al_wrap((i + 1n)));
      if ((((c === 100n) || (c === 68n)) && al_truthy(xalMacMatchAtP(s, i, n)))) {
        return true;
      } else if (((al_wrap((e - i)) === 6n) &&
        ((c === 118n) || (c === 86n)) &&
        al_equal(stringDowncase(al_sub(s, i, e)), "values"))) {
        return true;
      } else if ((hst === 1n)) {
        const tok = stringDowncase(al_sub(s, i, e));
        if (al_truthy(xalIfaceHeadKwP(tok))) {
          return true;
        } else if ((al_equal(tok, "def") || al_equal(tok, "defun"))) {
          return xalUnitMayHaveIfaceLoop(s, e, n, depth, 2n);
        } else {
          return xalUnitMayHaveIfaceLoop(s, e, n, depth, 0n);
        }
      } else if ((hst === 2n)) {
        return xalUnitMayHaveIfaceLoop(s, e, n, depth, 3n);
      } else if ((hst === 3n)) {
        if (al_equal(stringDowncase(al_sub(s, i, e)), "nil")) {
          return xalUnitMayHaveIfaceLoop(s, e, n, depth, 5n);
        } else {
          return true;
        }
      } else if ((hst === 4n)) {
        if ((c === 33n)) {
          return true;
        } else {
          return xalUnitMayHaveIfaceLoop(s, e, n, depth, 4n);
        }
      } else if ((hst === 5n)) {
        if ((((al_wrap((e - i)) === 2n) && (c === 45n) && (al_at(s, al_wrap((i + 1n))) === 62n)) ||
          ((c === 33n) && (al_wrap((e - i)) >= 2n)))) {
          return true;
        } else {
          return xalUnitMayHaveIfaceLoop(s, e, n, depth, 0n);
        }
      } else if ((hst === 6n)) {
        if (((c === 33n) && (al_wrap((e - i)) >= 2n))) {
          return true;
        } else {
          return xalUnitMayHaveIfaceLoop(s, e, n, depth, 0n);
        }
      } else {
        return xalUnitMayHaveIfaceLoop(s, e, n, depth, 0n);
      }
    }
  }
}

/** Conservative fast check deciding whether a unit's source may have a non-empty XIF1 interface. */
/** @returns {boolean} */
function xalUnitMayHaveIfaceP(src) {
  if ((src === null)) {
    return true;
  } else {
    const n = al_len(src);
    return xalUnitMayHaveIfaceLoop(src, xalSkipShebang(src, n), n, 0n, 0n);
  }
}

/** Append a length-prefixed token onto the XIF header fingerprint accumulator. */
function xalXifPushTok(acc, tok) {
  return cons(tok, cons(bytesU32(al_len(tok)), acc));
}

/**
 * Single-pass conservative scanner hashing only XIF-relevant forms (struct/defstruct/data/type/module/export/import + def/defun headers & caps),
 * skipping function bodies and comments while failing closed to full-h16 on defmacro, |...|, escapes, control bytes, or unusual syntax.
 * A bare `&rest` parameter marker counts as interface, even with no typed parameter and no return type: the
 * marker is what tells a dependent unit to pack its call sites, so a unit that gains or loses one must
 * produce a different header key instead of being written off as interface-free.
 * Modes: 0=skip body, 1=form head at bdepth+1, 2=record full decl form, 3=module name, 4=def header start, 5=def params start,
 * 6=def params body, 7=after def params (expect -> or !cap or skip), 8=return-type start, 9=return-type list body,
 * 10=after return-type (expect !cap or skip), 11=tentative cap list start, 12=generic def header body, 13=cap list body.
 */
function xalIfaceHdrLoop(s, i, n, depth, bdepth, mode, mayIf, acc) {
  if ((i >= n)) {
    if (((depth === 0n) && (bdepth === 0n))) {
      return [(al_truthy(mayIf) ? xalHash16(bytesConcat(reverse(acc))) : ""), mayIf];
    } else {
      return [null, true];
    }
  } else {
    const c = al_at(s, i);
    if (((c === 32n) || (c === 10n) || (c === 9n) || (c === 13n))) {
      return xalIfaceHdrLoop(s, bytesSkipWs(s, al_wrap((i + 1n))), n, depth, bdepth, mode, mayIf, acc);
    } else if ((c < 32n)) {
      return [null, true];
    } else if ((c === 59n)) {
      const nl = bytesFindByte(s, al_wrap((i + 1n)), 10n);
      return xalIfaceHdrLoop(s, ((nl < 0n) ? n : al_wrap((nl + 1n))), n, depth, bdepth, mode, mayIf, acc);
    } else if (((c === 124n) || (c === 92n))) {
      return [null, true];
    } else if ((c === 34n)) {
      const ni = xalMacSkipStr(s, al_wrap((i + 1n)), n);
      if ((depth === bdepth)) {
        return [null, true];
      } else if (((mode === 1n) ||
        (mode === 3n) ||
        (mode === 4n) ||
        (mode === 5n) ||
        (mode === 12n) ||
        (mode === 13n))) {
        return [null, true];
      } else if (((mode === 2n) || (mode === 6n) || (mode === 9n))) {
        return xalIfaceHdrLoop(s, ni, n, depth, bdepth, mode, mayIf, xalXifPushTok(acc, al_sub(s, i, ni)));
      } else if ((mode === 8n)) {
        return xalIfaceHdrLoop(s, ni, n, depth, bdepth, 10n, true, xalXifPushTok(acc, al_sub(s, i, ni)));
      } else {
        return xalIfaceHdrLoop(s, ni, n, depth, bdepth, 0n, mayIf, acc);
      }
    } else if (((c === 39n) || (c === 96n) || (c === 44n))) {
      if ((depth === bdepth)) {
        return [null, true];
      } else if (((mode === 1n) ||
        (mode === 3n) ||
        (mode === 4n) ||
        (mode === 5n) ||
        (mode === 8n) ||
        (mode === 12n) ||
        (mode === 13n))) {
        return [null, true];
      } else if (((mode === 2n) || (mode === 6n) || (mode === 9n))) {
        const ni = (
          ((c === 44n) && (al_wrap((i + 1n)) < n) && (al_at(s, al_wrap((i + 1n))) === 64n))
            ? al_wrap((i + 2n))
            : al_wrap((i + 1n))
        );
        return xalIfaceHdrLoop(s, ni, n, depth, bdepth, mode, mayIf, xalXifPushTok(acc, al_sub(s, i, ni)));
      } else {
        return xalIfaceHdrLoop(s, al_wrap((i + 1n)), n, depth, bdepth, 0n, mayIf, acc);
      }
    } else if (((c === 35n) && (al_wrap((i + 1n)) < n) && (al_at(s, al_wrap((i + 1n))) === 40n))) {
      if (((depth === bdepth) ||
        (mode === 1n) ||
        (mode === 2n) ||
        (mode === 3n) ||
        (mode === 4n) ||
        (mode === 5n) ||
        (mode === 6n) ||
        (mode === 8n) ||
        (mode === 9n) ||
        (mode === 12n) ||
        (mode === 13n))) {
        return [null, true];
      } else {
        return xalIfaceHdrLoop(s, al_wrap((i + 1n)), n, depth, bdepth, 0n, mayIf, acc);
      }
    } else if ((c === 40n)) {
      if ((depth === bdepth)) {
        return xalIfaceHdrLoop(s, al_wrap((i + 1n)), n, al_wrap((depth + 1n)), bdepth, 1n, mayIf, acc);
      } else if (((mode === 1n) || (mode === 3n) || (mode === 12n) || (mode === 13n))) {
        return [null, true];
      } else if ((mode === 4n)) {
        return xalIfaceHdrLoop(s, al_wrap((i + 1n)), n, al_wrap((depth + 1n)), bdepth, 12n, true, xalXifPushTok(acc, "("));
      } else if ((mode === 2n)) {
        return xalIfaceHdrLoop(s, al_wrap((i + 1n)), n, al_wrap((depth + 1n)), bdepth, 2n, mayIf, xalXifPushTok(acc, "("));
      } else if ((mode === 5n)) {
        return xalIfaceHdrLoop(s, al_wrap((i + 1n)), n, al_wrap((depth + 1n)), bdepth, 6n, mayIf, xalXifPushTok(acc, "("));
      } else if ((mode === 6n)) {
        return xalIfaceHdrLoop(s, al_wrap((i + 1n)), n, al_wrap((depth + 1n)), bdepth, 6n, true, xalXifPushTok(acc, "("));
      } else if (((mode === 7n) || (mode === 10n))) {
        return xalIfaceHdrLoop(s, al_wrap((i + 1n)), n, al_wrap((depth + 1n)), bdepth, 11n, mayIf, acc);
      } else if (((mode === 8n) || (mode === 9n))) {
        return xalIfaceHdrLoop(s, al_wrap((i + 1n)), n, al_wrap((depth + 1n)), bdepth, 9n, true, xalXifPushTok(acc, "("));
      } else {
        return xalIfaceHdrLoop(s, al_wrap((i + 1n)), n, al_wrap((depth + 1n)), bdepth, 0n, mayIf, acc);
      }
    } else if ((c === 41n)) {
      if ((depth <= 0n)) {
        return [null, true];
      } else if (((depth === 1n) && (bdepth === 1n))) {
        return xalIfaceHdrLoop(s, al_wrap((i + 1n)), n, 0n, 0n, 0n, mayIf, xalXifPushTok(acc, ")mod"));
      } else if (((mode === 1n) || (mode === 3n) || (mode === 4n) || (mode === 5n) || (mode === 8n))) {
        return [null, true];
      } else if ((mode === 12n)) {
        const nd = al_wrap((depth - 1n));
        if ((nd === al_wrap((bdepth + 1n)))) {
          return xalIfaceHdrLoop(s, al_wrap((i + 1n)), n, nd, bdepth, 5n, true, xalXifPushTok(acc, ")"));
        } else {
          return [null, true];
        }
      } else if ((mode === 13n)) {
        const nd = al_wrap((depth - 1n));
        if ((nd === al_wrap((bdepth + 1n)))) {
          return xalIfaceHdrLoop(s, al_wrap((i + 1n)), n, nd, bdepth, 0n, true, xalXifPushTok(acc, ")!cap"));
        } else {
          return [null, true];
        }
      } else if ((mode === 2n)) {
        const nd = al_wrap((depth - 1n));
        return xalIfaceHdrLoop(s, al_wrap((i + 1n)), n, nd, bdepth, ((nd === bdepth) ? 0n : 2n), mayIf, xalXifPushTok(acc, ")"));
      } else if ((mode === 6n)) {
        const nd = al_wrap((depth - 1n));
        if ((nd === al_wrap((bdepth + 1n)))) {
          return xalIfaceHdrLoop(s, al_wrap((i + 1n)), n, nd, bdepth, 7n, mayIf, xalXifPushTok(acc, ")"));
        } else {
          return xalIfaceHdrLoop(s, al_wrap((i + 1n)), n, nd, bdepth, 6n, mayIf, xalXifPushTok(acc, ")"));
        }
      } else if ((mode === 9n)) {
        const nd = al_wrap((depth - 1n));
        if ((nd === al_wrap((bdepth + 1n)))) {
          return xalIfaceHdrLoop(s, al_wrap((i + 1n)), n, nd, bdepth, 10n, mayIf, xalXifPushTok(acc, ")"));
        } else {
          return xalIfaceHdrLoop(s, al_wrap((i + 1n)), n, nd, bdepth, 9n, mayIf, xalXifPushTok(acc, ")"));
        }
      } else {
        return xalIfaceHdrLoop(s, al_wrap((i + 1n)), n, al_wrap((depth - 1n)), bdepth, 0n, mayIf, acc);
      }
    } else {
      const e = xalPrescanAtomEnd(s, i, n);
      if (((e < n) &&
        ((al_at(s, e) === 124n) ||
          (al_at(s, e) === 92n) ||
          ((al_at(s, e) < 32n) &&
            (!((al_at(s, e) === 9n) || (al_at(s, e) === 10n) || (al_at(s, e) === 13n))))))) {
        return [null, true];
      } else if ((((c === 100n) || (c === 68n)) && al_truthy(xalMacMatchAtP(s, i, n)))) {
        return [null, true];
      } else if (((al_wrap((e - i)) === 6n) &&
        ((c === 118n) || (c === 86n)) &&
        al_equal(stringDowncase(al_sub(s, i, e)), "values"))) {
        return [null, true];
      } else if ((depth === bdepth)) {
        return xalIfaceHdrLoop(s, e, n, depth, bdepth, 0n, mayIf, acc);
      } else if ((mode === 1n)) {
        const tok = stringDowncase(al_sub(s, i, e));
        if (al_equal(tok, "defmacro")) {
          return [null, true];
        } else if ((al_equal(tok, "struct") ||
          al_equal(tok, "defstruct") ||
          al_equal(tok, "data") ||
          al_equal(tok, "type") ||
          al_equal(tok, "export") ||
          al_equal(tok, "import") ||
          al_equal(tok, "extern-c") ||
          al_equal(tok, "export-c") ||
          al_equal(tok, "trait") ||
          al_equal(tok, "impl"))) {
          return xalIfaceHdrLoop(s, e, n, depth, bdepth, 2n, true, xalXifPushTok(xalXifPushTok(acc, "("), tok));
        } else if (al_equal(tok, "module")) {
          if ((bdepth > 0n)) {
            return [null, true];
          } else {
            return xalIfaceHdrLoop(s, e, n, depth, bdepth, 3n, true, xalXifPushTok(xalXifPushTok(acc, "("), tok));
          }
        } else if ((al_equal(tok, "def") || al_equal(tok, "defun"))) {
          return xalIfaceHdrLoop(s, e, n, depth, bdepth, 4n, mayIf, xalXifPushTok(xalXifPushTok(acc, "("), "def"));
        } else {
          return xalIfaceHdrLoop(s, e, n, depth, bdepth, 0n, mayIf, acc);
        }
      } else if ((mode === 2n)) {
        return xalIfaceHdrLoop(s, e, n, depth, bdepth, 2n, mayIf, xalXifPushTok(acc, stringDowncase(al_sub(s, i, e))));
      } else if ((mode === 3n)) {
        return xalIfaceHdrLoop(s, e, n, depth, 1n, 0n, true, xalXifPushTok(acc, stringDowncase(al_sub(s, i, e))));
      } else if ((mode === 4n)) {
        return xalIfaceHdrLoop(s, e, n, depth, bdepth, 5n, mayIf, xalXifPushTok(acc, stringDowncase(al_sub(s, i, e))));
      } else if ((mode === 5n)) {
        const tok = stringDowncase(al_sub(s, i, e));
        if (al_equal(tok, "nil")) {
          return xalIfaceHdrLoop(s, e, n, depth, bdepth, 7n, mayIf, xalXifPushTok(acc, "nil"));
        } else {
          return [null, true];
        }
      } else if ((mode === 6n)) {
        const ptok = stringDowncase(al_sub(s, i, e));
        return xalIfaceHdrLoop(s, e, n, depth, bdepth, 6n, (al_truthy(mayIf) ? mayIf : (al_bool((c === 33n)) || al_equal(ptok, "&rest"))), xalXifPushTok(acc, ptok));
      } else if ((mode === 7n)) {
        if (((al_wrap((e - i)) === 2n) && (c === 45n) && (al_at(s, al_wrap((i + 1n))) === 62n))) {
          return xalIfaceHdrLoop(s, e, n, depth, bdepth, 8n, true, xalXifPushTok(acc, "->"));
        } else if (((c === 33n) && (al_wrap((e - i)) >= 2n))) {
          return xalIfaceHdrLoop(s, e, n, depth, bdepth, 0n, true, xalXifPushTok(acc, ("!cap:" + stringDowncase(al_sub(s, i, e)))));
        } else {
          return xalIfaceHdrLoop(s, e, n, depth, bdepth, 0n, mayIf, acc);
        }
      } else if ((mode === 8n)) {
        return xalIfaceHdrLoop(s, e, n, depth, bdepth, 10n, true, xalXifPushTok(acc, stringDowncase(al_sub(s, i, e))));
      } else if ((mode === 9n)) {
        return xalIfaceHdrLoop(s, e, n, depth, bdepth, 9n, true, xalXifPushTok(acc, stringDowncase(al_sub(s, i, e))));
      } else if ((mode === 10n)) {
        if (((c === 33n) && (al_wrap((e - i)) >= 2n))) {
          return xalIfaceHdrLoop(s, e, n, depth, bdepth, 0n, true, xalXifPushTok(acc, ("!cap:" + stringDowncase(al_sub(s, i, e)))));
        } else {
          return xalIfaceHdrLoop(s, e, n, depth, bdepth, 0n, mayIf, acc);
        }
      } else if ((mode === 11n)) {
        if (((c === 33n) && (al_wrap((e - i)) >= 2n))) {
          return xalIfaceHdrLoop(s, e, n, depth, bdepth, 13n, true, xalXifPushTok(xalXifPushTok(acc, "(!cap"), stringDowncase(al_sub(s, i, e))));
        } else {
          return xalIfaceHdrLoop(s, e, n, depth, bdepth, 0n, mayIf, acc);
        }
      } else if ((mode === 12n)) {
        return xalIfaceHdrLoop(s, e, n, depth, bdepth, 12n, true, xalXifPushTok(acc, stringDowncase(al_sub(s, i, e))));
      } else if ((mode === 13n)) {
        return xalIfaceHdrLoop(s, e, n, depth, bdepth, 13n, true, xalXifPushTok(acc, stringDowncase(al_sub(s, i, e))));
      } else {
        return xalIfaceHdrLoop(s, e, n, depth, bdepth, 0n, mayIf, acc);
      }
    }
  }
}

/** Compute a conservative XIF1 header cache key (falling back to full-h16 on defmacro/escapes) plus may-have-iface flag. */
function xalIfaceHeaderKey(src, fullH16) {
  if ((src === null)) {
    return [fullH16, true];
  } else {
    const n = al_len(src);
    const [hdrH16, mayIf] = xalIfaceHdrLoop(src, xalSkipShebang(src, n), n, 0n, 0n, 0n, null, null);
    if ((!al_truthy(mayIf))) {
      return ["", null];
    } else if ((hdrH16 === null)) {
      return [fullH16, true];
    } else {
      return [hdrH16, true];
    }
  }
}

/** Probe HMAC-authenticated .xif interface files (using header-key to skip body-only edits and keeping hit bytes) and enqueue 'iface' jobs for misses. */
/** @caps (!fs-ro !try) */
function xalXifCollectLoopWith(origPaths, paths, hashes, sizes, idx, compKey, cacheDir, compilerBin, secret, srcMap, jobsRev, outRev) {
  if ((paths === null)) {
    return [reverse(jobsRev), reverse(outRev)];
  } else {
    const p = head(paths);
    const h16 = head(hashes);
    const cachedSrc = (al_truthy(srcMap) ? srcMap.get(idx) : null);
    const src = (al_truthy(cachedSrc) ? cachedSrc : xalReadMatchingSource(p, h16));
    const [xifKey, mayIf] = xalIfaceHeaderKey(src, h16);
    if (((!(src === null)) && (!al_truthy(mayIf)))) {
      return xalXifCollectLoopWith(tail(origPaths), tail(paths), tail(hashes), tail(sizes), al_wrap((idx + 1n)), compKey, cacheDir, compilerBin, secret, srcMap, jobsRev, cons(null, outRev));
    } else {
      const xp = xalXifPath(cacheDir, compKey, xifKey);
      const txt = xalReadAuthentic(secret, xp);
      if (al_truthy(txt)) {
        return xalXifCollectLoopWith(tail(origPaths), tail(paths), tail(hashes), tail(sizes), al_wrap((idx + 1n)), compKey, cacheDir, compilerBin, secret, srcMap, jobsRev, cons(cons(sym("hit"), txt), outRev));
      } else {
        const job = [sym("iface"), compilerBin, p, null, [cacheDir, idx, h16, head(origPaths)], xp, head(sizes), secret];
        return xalXifCollectLoopWith(tail(origPaths), tail(paths), tail(hashes), tail(sizes), al_wrap((idx + 1n)), compKey, cacheDir, compilerBin, secret, srcMap, cons(job, jobsRev), cons(cons(sym("miss"), xp), outRev));
      }
    }
  }
}

/** Probe HMAC-authenticated .xif interface files (skipping provably empty interfaces) and enqueue 'iface' jobs for misses. */
/** @caps (!fs-ro !try) */
function xalXifCollectLoop(origPaths, paths, hashes, sizes, idx, compKey, cacheDir, compilerBin, secret, jobsRev, outRev) {
  return xalXifCollectLoopWith(origPaths, paths, hashes, sizes, idx, compKey, cacheDir, compilerBin, secret, null, jobsRev, outRev);
}

/** Authenticate and parse every unit's .xif interface file (reusing already-authenticated hit bytes) into an index->interface map. */
/** @caps (!fs-ro !try) */
function xalXifLoadAll(xps, secret, idx, acc) {
  if ((xps === null)) {
    return [acc, null];
  } else {
    const xp = head(xps);
    if ((xp === null)) {
      return xalXifLoadAll(tail(xps), secret, al_wrap((idx + 1n)), mapPut(acc, idx, [null, null, null]));
    } else if ((pairp(xp) && al_eq(head(xp), sym("hit")))) {
      const [rec, perr] = xalXifParse(tail(xp));
      if (al_truthy(perr)) {
        return [null, (perr + ": cached interface")];
      } else {
        return xalXifLoadAll(tail(xps), secret, al_wrap((idx + 1n)), mapPut(acc, idx, rec));
      }
    } else {
      const path = (pairp(xp) ? tail(xp) : xp);
      const txt = xalReadAuthentic(secret, path);
      if ((txt === null)) {
        return [null, ("Cannot read module interface: " + path)];
      } else {
        const [rec, perr] = xalXifParse(txt);
        if (al_truthy(perr)) {
          return [null, (perr + ": " + path)];
        } else {
          return xalXifLoadAll(tail(xps), secret, al_wrap((idx + 1n)), mapPut(acc, idx, rec));
        }
      }
    }
  }
}

/** Test whether `s` occurs in a list of strings (used to skip a generic struct/data's own type parameters). */
/** @param {string} s @returns {boolean} */
function xalXifStrInList(s, xs) {
  if ((!pairp(xs))) {
    return null;
  } else if ((stringp(head(xs)) && al_equal(s, head(xs)))) {
    return true;
  } else {
    return xalXifStrInList(s, tail(xs));
  }
}

/** Test whether trigger owner list `idxs` includes any sibling unit index other than `self`. */
/** @param {XalIntList} idxs @param {bigint} self @returns {boolean} */
function xalXifHasSibIdx(idxs, self) {
  if ((idxs === null)) {
    return null;
  } else if ((!(head(idxs) === self))) {
    return true;
  } else {
    return xalXifHasSibIdx(tail(idxs), self);
  }
}

/** Test whether any non-type-parameter symbol in `syms` triggers a sibling unit's metas in `tmap`. */
/** @param {XalStrList} syms @param {bigint} self @param {ReadonlyMap<string, XalIntList>} tmap @returns {boolean} */
function xalXifSymsHitSib(syms, tparams, self, tmap) {
  if ((syms === null)) {
    return null;
  } else {
    const tok = head(syms);
    if (((!(al_truthy(xalXifStrInList(tok, tparams)))) &&
      al_truthy(xalXifHasSibIdx(xalXifTrigIdxs(tok, tmap), self)))) {
      return true;
    } else {
      return xalXifSymsHitSib(tail(syms), tparams, self, tmap);
    }
  }
}

/** Find the byte index of the last `/` in `s` (or -1 when absent) to derive generated constructor names. */
/** @param {string} s @param {bigint} i @param {bigint} n @param {bigint} last @returns {bigint} */
function xalXifLastSlash(s, i, n, last) {
  if ((i >= n)) {
    return last;
  } else {
    return xalXifLastSlash(s, al_wrap((i + 1n)), n, ((al_at(s, i) === 47n) ? i : last));
  }
}

/** Derive the generated constructor name (`make-<s>` or `<mod>/make-<s>`) for struct name `nstr`. */
/** @param {string} nstr @returns {string} */
function xalXifStructCtorName(nstr) {
  const sl = xalXifLastSlash(nstr, 0n, al_len(nstr), -1n);
  if ((sl < 0n)) {
    return ("make-" + nstr);
  } else {
    return (al_sub(nstr, 0n, al_wrap((sl + 1n))) + "make-" + al_sub(nstr, al_wrap((sl + 1n)), al_len(nstr)));
  }
}

/** Find the 2-arity constructor stub text for `ctor` in a unit's parsed XIF1 `S` records, or nil. */
/** @param {XalVecList} sigs @param {string} ctor */
function xalXifFindCtor2Stub(sigs, ctor) {
  if ((sigs === null)) {
    return null;
  } else {
    const sg = head(sigs);
    if ((al_equal(al_at(sg, 0n), ctor) && (al_at(sg, 1n) === 2n))) {
      return al_at(sg, 2n);
    } else {
      return xalXifFindCtor2Stub(tail(sigs), ctor);
    }
  }
}

/**
 * Detect a 1-field struct `(struct S (x T))` that phase 1 misparsed as 2 untyped fields because `T` is a sibling type:
 * its generated 2-arg constructor stub `(def make-s (x t) ...)` carries the candidate type name `t` as its 2nd param.
 */
/** @param {string} nstr @param {XalVecList} sigs @param {bigint} self @param {ReadonlyMap<string, XalIntList>} tmap @returns {boolean} */
function xalXifOneFieldHitSib(nstr, sigs, tparams, self, tmap) {
  const stub = xalXifFindCtor2Stub(sigs, xalXifStructCtorName(nstr));
  if ((stub === null)) {
    return null;
  } else {
    const r = tryParseLisp(stub);
    if ((!(al_eq(al_at(r, 0n), sym("ok"))))) {
      return null;
    } else {
      const fs = al_at(r, 1n);
      const f = (pairp(fs) ? head(fs) : null);
      const ps = ((pairp(f) && pairp(tail(f)) && pairp(tail(tail(f)))) ? nth(2n, f) : null);
      const p2 = ((pairp(ps) && pairp(tail(ps))) ? head(tail(ps)) : null);
      if ((symbolp(p2) && (!(p2 === null)))) {
        const tok = stringDowncase(al_str(p2));
        return (
          (!(al_truthy(xalXifStrInList(tok, tparams))))
            ? xalXifHasSibIdx(xalXifTrigIdxs(tok, tmap), self)
            : null
        );
      } else {
        return null;
      }
    }
  }
}

/** Test whether one `__xa_struct_meta` or `__xa_data_meta` string references any sibling meta trigger in `tmap`. */
/** @param {string} m @param {XalVecList} sigs @param {bigint} self @param {ReadonlyMap<string, XalIntList>} tmap @returns {boolean} */
function xalXifSdMetaNeedsP(m, sigs, self, tmap) {
  if (al_truthy(stringEqAt(m, 0n, "(__xa_struct_meta"))) {
    const r = tryParseLisp(m);
    if ((!(al_eq(al_at(r, 0n), sym("ok"))))) {
      return true;
    } else {
      const fs = al_at(r, 1n);
      const f = (pairp(fs) ? head(fs) : null);
      const nstr = ((pairp(f) && pairp(tail(f)) && stringp(nth(1n, f))) ? nth(1n, f) : "");
      const nf = ((pairp(f) && pairp(tail(tail(f))) && numberp(nth(2n, f))) ? nth(2n, f) : 0n);
      const ftypes = ((pairp(f) && pairp(tail(tail(tail(f))))) ? nth(3n, f) : null);
      const rawftypes = ((pairp(f) && pairp(tail(tail(tail(tail(tail(f))))))) ? nth(5n, f) : null);
      const tparams = ((pairp(f) && pairp(tail(tail(tail(tail(tail(tail(f)))))))) ? nth(6n, f) : null);
      if (al_truthy(xalXifSymsHitSib(xalXifSymsLoop([rawftypes], null), tparams, self, tmap))) {
        return true;
      } else {
        return (
          (nf === 2n)
            ? (
              al_equal(ftypes, [0n, 0n])
                ? (al_equal(rawftypes, [0n, 0n]) ? xalXifOneFieldHitSib(nstr, sigs, tparams, self, tmap) : null)
                : null
            )
            : null
        );
      }
    }
  } else if (al_truthy(stringEqAt(m, 0n, "(__xa_data_meta"))) {
    const r = tryParseLisp(m);
    if ((!(al_eq(al_at(r, 0n), sym("ok"))))) {
      return true;
    } else {
      const fs = al_at(r, 1n);
      const f = (pairp(fs) ? head(fs) : null);
      const tparams = ((pairp(f) && pairp(tail(tail(tail(tail(tail(f))))))) ? nth(5n, f) : null);
      const rawvars = ((pairp(f) && pairp(tail(tail(tail(tail(tail(tail(f)))))))) ? nth(6n, f) : null);
      return xalXifSymsHitSib(xalXifSymsLoop([rawvars], null), tparams, self, tmap);
    }
  } else {
    return null;
  }
}

/** Scan a unit's phase-1 metas to decide whether any own struct/data meta depends on a sibling meta trigger. */
/** @param {XalStrList} metas @param {XalVecList} sigs @param {bigint} self @param {ReadonlyMap<string, XalIntList>} tmap @returns {boolean} */
function xalXifSdNeedsRefineLoop(metas, sigs, self, tmap) {
  if ((metas === null)) {
    return null;
  } else if (al_truthy(xalXifSdMetaNeedsP(head(metas), sigs, self, tmap))) {
    return true;
  } else {
    return xalXifSdNeedsRefineLoop(tail(metas), sigs, self, tmap);
  }
}

/** Gate interface phase 2: true only when unit `self` defines a struct/data whose field types mention a sibling trigger. */
/** @param {bigint} self @param {readonly unknown[]} rec @param {readonly unknown[]} ictx @returns {boolean} */
function xalXifSdNeedsRefineP(self, rec, ictx) {
  return xalXifSdNeedsRefineLoop(al_at(rec, 1n), al_at(rec, 2n), self, al_at(ictx, 1n));
}

/** Polynomial ADT name hash mod 100000 seeded with 7, mirroring the compiler's xa-data-str-hash over the name bytes. */
/** @param {string} s @param {bigint} i @param {bigint} n @param {bigint} acc @returns {bigint} */
function xalDbaseHash(s, i, n, acc) {
  if ((i >= n)) {
    return acc;
  } else {
    return xalDbaseHash(s, al_wrap((i + 1n)), n, al_mod(al_wrap((al_wrap((acc * 31n)) + al_at(s, i))), 100000n));
  }
}

/** First free 64-tag slot base at or after hash slot `h` (wrapping), mirroring xa-data-alloc-base-loop; -1 if exhausted. */
/** @param {bigint} h @param {bigint} cnt @param {XalIdxSet} taken @returns {bigint} */
function xalDbaseAlloc(h, cnt, taken) {
  if ((cnt >= 100000n)) {
    return -1n;
  } else {
    const base = al_wrap((1000n + al_wrap((h * 64n))));
    if (taken.has(base)) {
      return xalDbaseAlloc(al_mod(al_wrap((h + 1n)), 100000n), al_wrap((cnt + 1n)), taken);
    } else {
      return base;
    }
  }
}

/** (name . base) of an XIF1 `__xa_data_meta` or private `__xa_data_base` metadata text, or nil for any other meta. */
/** @param {string} m */
function xalDbaseMetaNb(m) {
  if ((!(al_truthy(stringEqAt(m, 0n, "(__xa_data_meta")) ||
    al_truthy(stringEqAt(m, 0n, "(__xa_data_base"))))) {
    return null;
  } else {
    const r = tryParseLisp(m);
    if ((!(al_eq(al_at(r, 0n), sym("ok"))))) {
      return null;
    } else {
      const fs = al_at(r, 1n);
      const f = (pairp(fs) ? head(fs) : null);
      if ((pairp(f) &&
        pairp(tail(f)) &&
        pairp(tail(tail(f))) &&
        stringp(nth(1n, f)) &&
        numberp(nth(2n, f)))) {
        return cons(nth(1n, f), nth(2n, f));
      } else {
        return null;
      }
    }
  }
}

/**
 * Allocate one unit's data metas (declaration order) against the bases already taken; returns
 * (vec taken pin-items-rev mismatch) where mismatch is true when any allocated base differs from the interface's.
 */
/** @param {XalStrList} metas @param {XalIdxSet} taken @param {XalStrList} items @param {boolean} mismatch @returns {readonly unknown[]} */
function xalDbaseUnit(metas, taken, items, mismatch) {
  if ((metas === null)) {
    return [taken, items, mismatch];
  } else {
    const nb = xalDbaseMetaNb(head(metas));
    if ((nb === null)) {
      return xalDbaseUnit(tail(metas), taken, items, mismatch);
    } else {
      const nm = stringDowncase(head(nb));
      const cb = xalDbaseAlloc(xalDbaseHash(nm, 0n, al_len(nm), 7n), 0n, taken);
      return xalDbaseUnit(tail(metas), mapPut(taken, cb, true), cons(("(xif-meta (__xa_data_base " + formatSexp(nm) + " " + al_str(cb) + "))"), items), (al_truthy(mismatch) ? mismatch : al_bool((!(al_equal(cb, tail(nb)))))));
    }
  }
}

/**
 * Replay the whole-program tag-base allocation over units 0..n-1 in manifest order; a unit whose isolated interface
 * bases differ gets pins for ALL its data types.
 */
/** @param {bigint} i @param {bigint} n @param {XalIdxVecMap} imap @param {XalIdxSet} taken @param {XalIdxStrMap} pins @returns {XalIdxStrMap} */
function xalDbasePinsLoop(i, n, imap, taken, pins) {
  if ((i >= n)) {
    return pins;
  } else {
    const rec = imap.get(i);
    const r = xalDbaseUnit(((rec === null) ? null : al_at(rec, 1n)), taken, null, null);
    return xalDbasePinsLoop(al_wrap((i + 1n)), n, imap, al_at(r, 0n), (al_truthy(al_at(r, 2n)) ? mapPut(pins, i, stringJoin(reverse(al_at(r, 1n)), " ")) : pins));
  }
}

/**
 * Unit index -> space-joined `(xif-meta (__xa_data_base ...))` pin items for every unit whose phase-1 interface bases
 * are not the whole-program ones (empty map in the common no-collision case).
 */
/** @param {XalIdxVecMap} imap @param {bigint} n @returns {XalIdxStrMap} */
function xalDbasePins(imap, n) {
  return xalDbasePinsLoop(0n, n, imap, new Map(), new Map());
}

/** Splice pin items into a "(item ...)\n" interface item list (creating the list when it is empty). */
/** @param {string} txt @param {string} pin @returns {string} */
function xalXifItemsWithPins(txt, pin) {
  if ((al_len(pin) === 0n)) {
    return txt;
  } else if ((al_len(txt) === 0n)) {
    return ("(" + pin + ")\n");
  } else {
    return (al_sub(txt, 0n, al_wrap((al_len(txt) - 2n))) + " " + pin + ")\n");
  }
}

/** Interface context extended with the unit index -> pin items map (slot 5) for object compiles. */
/** @param {readonly unknown[]} ictx @param {XalIdxStrMap} pins @returns {readonly unknown[]} */
function xalXifWithPins(ictx, pins) {
  return [al_at(ictx, 0n), al_at(ictx, 1n), al_at(ictx, 2n), al_at(ictx, 3n), al_at(ictx, 4n), pins];
}

/** Pin items of unit `idx` from an interface context ("" when the context carries none). */
/** @param {readonly unknown[]} ictx @param {bigint} idx @returns {string} */
function xalXifPinFor(ictx, idx) {
  const pm = al_vec_get_or(ictx, 5n, null);
  if ((pm === null)) {
    return "";
  } else {
    return al_map_get_or(pm, idx, "");
  }
}

/**
 * Plan one interface re-derivation round. Mode 'pin re-derives every pinned unit from its pins alone (its isolated
 * phase-1 interface with whole-program ADT tag bases, never sibling metas); mode 'rest re-derives every unit whose
 * struct/data metas reference a sibling trigger or that imports sibling modules and publishes an interface, skipping
 * units whose effective item string is unchanged from `prev-items`. Returns (values jobs plan next-prev-items).
 */
/** @caps (!fs-ro !try) */
function xalXifRefinePlan(idx, mode, pins, imap, ictx, sums, origPaths, paths, hashes, sizes, compKey, cacheDir, compilerBin, secret, srcMap, prevItems, jobs, plan) {
  if ((paths === null)) {
    return [reverse(jobs), reverse(plan), prevItems];
  } else {
    const rec = imap.get(idx);
    const sum_2 = head(sums);
    const pin = al_map_get_or(pins, idx, "");
    const hasIface = (
      al_truthy(rec)
        ? (al_bool((!(al_at(rec, 1n) === null))) || al_bool((!(al_at(rec, 2n) === null))))
        : null
    );
    const needsSib = (
      (!(al_eq(mode, sym("pin"))))
        ? (
          al_truthy(rec)
            ? al_or(
              xalXifSdNeedsRefineP(idx, rec, ictx),
              () => (al_truthy(hasIface) ? al_bool((al_len(al_at(sum_2, 6n)) > 0n)) : null)
            )
            : null
        )
        : null
    );
    const sib = (
      al_truthy(needsSib)
        ? xalXifMetaTextFor(idx, al_at(sum_2, 5n), al_at(sum_2, 10n), al_at(sum_2, 6n), ictx)
        : ""
    );
    const items = (al_eq(mode, sym("pin")) ? xalXifItemsWithPins("", pin) : ((al_len(sib) === 0n) ? "" : xalXifItemsWithPins(sib, pin)));
    const unchanged = (
      al_bool((!(al_eq(mode, sym("pin"))))) &&
      (al_bool((al_len(items) > 0n)) && al_equal(al_map_get_or(prevItems, idx, ""), items))
    );
    if (((al_len(items) === 0n) || al_truthy(unchanged))) {
      return xalXifRefinePlan(al_wrap((idx + 1n)), mode, pins, imap, ictx, tail(sums), tail(origPaths), tail(paths), tail(hashes), tail(sizes), compKey, cacheDir, compilerBin, secret, srcMap, prevItems, jobs, plan);
    } else {
      const p = head(paths);
      const h16 = head(hashes);
      const cachedSrc = (al_truthy(srcMap) ? srcMap.get(idx) : null);
      const src = (al_truthy(cachedSrc) ? cachedSrc : xalReadMatchingSource(p, h16));
      const nprev = (al_eq(mode, sym("pin")) ? prevItems : mapPut(prevItems, idx, items));
      const [hkey, _may] = xalIfaceHeaderKey(src, h16);
      const xp = xalXifPath(cacheDir, compKey, xalHash16Multi(["xifr3", hkey, items]));
      const txt = xalReadAuthentic(secret, xp);
      if (al_truthy(txt)) {
        return xalXifRefinePlan(al_wrap((idx + 1n)), mode, pins, imap, ictx, tail(sums), tail(origPaths), tail(paths), tail(hashes), tail(sizes), compKey, cacheDir, compilerBin, secret, srcMap, nprev, jobs, cons(cons(idx, cons(sym("hit"), txt)), plan));
      } else {
        return xalXifRefinePlan(al_wrap((idx + 1n)), mode, pins, imap, ictx, tail(sums), tail(origPaths), tail(paths), tail(hashes), tail(sizes), compKey, cacheDir, compilerBin, secret, srcMap, nprev, cons(
          [
            sym("iface"),
            compilerBin,
            p,
            items,
            [cacheDir, idx, h16, head(origPaths)],
            xp,
            head(sizes),
            secret
          ],
          jobs
        ), cons(cons(idx, cons(sym("miss"), xp)), plan));
      }
    }
  }
}

/**
 * Parse every planned refined interface (authenticating misses just written) into the index->interface map,
 * tracking whether any unit's parsed interface changed.
 */
/** @caps (!fs-ro !try) */
function xalXifRefineLoad(plan, imap, secret, changed) {
  if ((plan === null)) {
    return [imap, null, changed];
  } else {
    const idx = head(head(plan));
    const ent = tail(head(plan));
    const txt = (al_eq(head(ent), sym("hit")) ? tail(ent) : xalReadAuthentic(secret, tail(ent)));
    if ((txt === null)) {
      return [null, ("Cannot read refined module interface: " + tail(ent)), null];
    } else {
      const [rec, perr] = xalXifParse(txt);
      if (al_truthy(perr)) {
        return [null, (perr + ": refined interface"), null];
      } else {
        const old = imap.get(idx);
        return xalXifRefineLoad(tail(plan), mapPut(imap, idx, rec), secret, (al_truthy(changed) ? changed : al_bool((!(al_equal(old, rec))))));
      }
    }
  }
}

/** Run one planned interface re-derivation round (`mode` 'pin or 'rest) and load its interfaces into `imap`. */
/** @caps (!io !fs !exec !actors !try) */
function xalXifRefineRound(mode, pins, imap, ictx, sums, origPaths, paths, hashes, sizes, compKey, cacheDir, compilerBin, secret, srcMap, prevItems, nw) {
  const [jobs, plan, nprev] = xalXifRefinePlan(0n, mode, pins, imap, ictx, sums, origPaths, paths, hashes, sizes, compKey, cacheDir, compilerBin, secret, srcMap, prevItems, null, null);
  if ((plan === null)) {
    return [imap, null, null, nprev];
  } else {
    const jerr = xalRunCompileJobs(jobs, nw);
    if (al_truthy(jerr)) {
      return [null, jerr, null, nprev];
    } else {
      const [imap2, lerr, changed] = xalXifRefineLoad(plan, imap, secret, null);
      return [imap2, lerr, changed, nprev];
    }
  }
}

/** Fixed-point sibling-interface refinement loop converging multi-hop cross-unit imports and alias chains; fails closed if max-rounds is reached while still changing. */
/** @caps (!io !fs !exec !actors !try) */
function xalXifRefineFp(round, maxRounds, pins, imap, ictx, sums, origPaths, paths, hashes, sizes, compKey, cacheDir, compilerBin, secret, srcMap, prevItems, nw) {
  if ((round >= maxRounds)) {
    return [null, ("Link error: XIF1 interface refinement did not converge within " + al_str(maxRounds) + " rounds")];
  } else {
    const [imap1, err, changed, nprev] = xalXifRefineRound(sym("rest"), pins, imap, ictx, sums, origPaths, paths, hashes, sizes, compKey, cacheDir, compilerBin, secret, srcMap, prevItems, nw);
    if (al_truthy(err)) {
      return [null, err];
    } else if ((!al_truthy(changed))) {
      return [imap1, null];
    } else {
      return xalXifRefineFp(al_wrap((round + 1n)), maxRounds, pins, imap1, xalXifContext(imap1, xalListLen(paths), new Map()), sums, origPaths, paths, hashes, sizes, compKey, cacheDir, compilerBin, secret, srcMap, nprev, nw);
    }
  }
}

/**
 * Interface phase 2 (N-01/N-02): a unit's isolated interface parses its struct/data fields and sibling imports without
 * sibling `type` aliases, struct names, or module interfaces, while its compile sees them; re-derive such interfaces to
 * a fixed point with exactly the sibling metas the unit's compile receives so dependents get the same raw-f64/raw-i64
 * layout, single-field arity, and qualified imported types. When some unit's isolated ADT tag bases are not the
 * whole-program ones, a pins-only round first gives every unit its whole-program bases, so refinement never collides.
 */
/** @caps (!io !fs !exec !actors !try) */
function xalXifRefine(imap, ictx, sums, origPaths, paths, hashes, sizes, compKey, cacheDir, compilerBin, secret, srcMap, nw) {
  const n = xalListLen(paths);
  const maxRounds = ((n < 8n) ? 12n : al_wrap((n + 4n)));
  const pins = xalDbasePins(imap, n);
  if ((al_len(pins) === 0n)) {
    return xalXifRefineFp(0n, maxRounds, pins, imap, ictx, sums, origPaths, paths, hashes, sizes, compKey, cacheDir, compilerBin, secret, srcMap, new Map(), nw);
  } else {
    const [imap1, perr, _ch, _np] = xalXifRefineRound(sym("pin"), pins, imap, ictx, sums, origPaths, paths, hashes, sizes, compKey, cacheDir, compilerBin, secret, srcMap, new Map(), nw);
    if (al_truthy(perr)) {
      return [null, perr];
    } else {
      return xalXifRefineFp(0n, maxRounds, pins, imap1, xalXifContext(imap1, n, new Map()), sums, origPaths, paths, hashes, sizes, compKey, cacheDir, compilerBin, secret, srcMap, new Map(), nw);
    }
  }
}

/** Ensure every module's interface exists (compile misses in parallel) and load them: (values imap err) */
/** @param {XalStrList} origPaths @param {XalStrList} paths @param {XalStrList} hashes @param {XalIntList} sizes @param {string} compKey @param {string} cacheDir @param {string} compilerBin @param {string} secret @param {bigint} workers @caps (!io !fs !exec !actors !try) */
function xalEnsureIfaces(origPaths, paths, hashes, sizes, compKey, cacheDir, compilerBin, secret, workers) {
  const [jobs, xps] = xalXifCollectLoop(origPaths, paths, hashes, sizes, 0n, compKey, cacheDir, compilerBin, secret, null, null);
  const jerr = xalRunCompileJobs(jobs, workers);
  if (al_truthy(jerr)) {
    return [null, jerr];
  } else {
    const [imap, lerr] = xalXifLoadAll(xps, secret, 0n, new Map());
    if (al_truthy(lerr)) {
      return [null, lerr];
    } else {
      const derr = xalXifDupCheck(0n, al_len(xps), imap, origPaths, new Map());
      if (al_truthy(derr)) {
        return [null, derr];
      } else {
        return [imap, null];
      }
    }
  }
}

/**
 * A struct/data type name may be defined by exactly one module: two modules
 * defining the same name with different layouts would silently share the type
 * tag and confuse every cross-module accessor. Modules that only USE a type
 * carry no meta for it, so they are unaffected.
 * Unescape the first double-quoted string literal in an XIF1 'M' metadata S-expression.
 */
/** @param {string} m @param {bigint} i @param {bigint} n @param {bigint} start @param {XalStrList} acc */
function xalXifMetaNameLoop(m, i, n, start, acc) {
  if ((i >= n)) {
    return null;
  } else if ((al_at(m, i) === 34n)) {
    return bytesConcat(reverse(cons(al_sub(m, start, i), acc)));
  } else if ((al_at(m, i) === 92n)) {
    if ((al_wrap((i + 1n)) >= n)) {
      return null;
    } else {
      const c = al_at(m, al_wrap((i + 1n)));
      const rep = ((c === 110n) ? "\n" : ((c === 116n) ? "\t" : ((c === 114n) ? "\r" : ((c === 34n) ? "\"" : ((c === 92n) ? "\\" : al_sub(m, al_wrap((i + 1n)), al_wrap((i + 2n))))))));
      return xalXifMetaNameLoop(m, al_wrap((i + 2n)), n, al_wrap((i + 2n)), cons(rep, cons(al_sub(m, start, i), acc)));
    }
  } else {
    return xalXifMetaNameLoop(m, al_wrap((i + 1n)), n, start, acc);
  }
}

/** Extract the double-quoted struct/data type name from an XIF1 'M' metadata S-expression. */
/** @param {string} m */
function xalXifMetaName(m) {
  const q1 = stringFind(m, "\"", 0n);
  if ((q1 >= 0n)) {
    return xalXifMetaNameLoop(m, al_wrap((q1 + 1n)), al_len(m), al_wrap((q1 + 1n)), null);
  } else {
    return null;
  }
}

/**
 * Duplicate-detection kind and display name of one XIF1 'M' metadata record: a module, a struct/data/trait type
 * name, or a (trait, type) impl pair, which two units must never both provide.
 */
/** @param {string} m */
function xalXifMetaDupKey(m) {
  if (al_truthy(stringEqAt(m, 0n, "(__xa_impl_meta"))) {
    const r = tryParseLisp(m);
    if ((!(al_eq(al_at(r, 0n), sym("ok"))))) {
      return null;
    } else {
      const fs = al_at(r, 1n);
      if ((!pairp(fs))) {
        return null;
      } else {
        const f = head(fs);
        if ((pairp(f) && (xalListLen(f) >= 3n) && stringp(nth(1n, f)) && stringp(nth(2n, f)))) {
          return cons("impl", (nth(1n, f) + " for " + nth(2n, f)));
        } else {
          return null;
        }
      }
    }
  } else {
    const nm = xalXifMetaName(m);
    if ((nm === null)) {
      return null;
    } else {
      return cons((al_truthy(stringEqAt(m, 0n, "(__xa_mod_meta")) ? "mod" : "typ"), nm);
    }
  }
}

/** Message prefix naming what a cross-unit metadata collision duplicates. */
/** @param {string} kind @returns {string} */
function xalXifDupKindMsg(kind) {
  if (al_equal(kind, "mod")) {
    return "Link error: duplicate module ";
  } else if (al_equal(kind, "impl")) {
    return "Link error: duplicate impl of trait ";
  } else {
    return "Link error: duplicate struct/data type ";
  }
}

/**
 * Check one unit's module, struct/data/trait type, and impl metadata entries against previously seen owners to
 * reject cross-file module, type, or (trait, type) impl collisions.
 */
/** @param {XalStrList} ms @param {bigint} idx @param {XalStrList} paths @param {XalIntMap} seen @returns {[unknown, XalIntMap]} */
function xalXifDupMetas(ms, idx, paths, seen) {
  if ((ms === null)) {
    return cons(null, seen);
  } else {
    const m = head(ms);
    const kn = xalXifMetaDupKey(m);
    if ((kn === null)) {
      return xalXifDupMetas(tail(ms), idx, paths, seen);
    } else {
      const key = (head(kn) + ":" + tail(kn));
      const prev = seen.get(key);
      if (((!(prev === null)) && (!(prev === idx)))) {
        return cons(
          (xalXifDupKindMsg(head(kn)) + tail(kn) + " defined in both " + nth(prev, paths) + " and " + nth(idx, paths)),
          seen
        );
      } else {
        return xalXifDupMetas(tail(ms), idx, paths, mapPut(seen, key, idx));
      }
    }
  }
}

/** `((method . trait) ...)` of every method the `__xa_trait_meta` records of one unit declare. */
/** @param {XalStrList} ms @param {readonly unknown[]} acc @returns {readonly unknown[]} */
function xalXifTraitMethodsOf(ms, acc) {
  if ((ms === null)) {
    return acc;
  } else {
    const m = head(ms);
    const r = (al_truthy(stringEqAt(m, 0n, "(__xa_trait_meta")) ? tryParseLisp(m) : null);
    const f = (
      ((!(r === null)) && al_eq(al_at(r, 0n), sym("ok")) && pairp(al_at(r, 1n)))
        ? head(al_at(r, 1n))
        : null
    );
    return xalXifTraitMethodsOf(tail(ms), (
      (pairp(f) && (xalListLen(f) === 5n) && stringp(nth(1n, f)))
        ? xalXifTraitMethNames(nth(4n, f), nth(1n, f), acc)
        : acc
    ));
  }
}

/** Pairs each method name of one trait record's method list with the trait name. */
/** @param {string} tname @param {readonly unknown[]} acc @returns {readonly unknown[]} */
function xalXifTraitMethNames(ms, tname, acc) {
  if ((!pairp(ms))) {
    return acc;
  } else {
    return xalXifTraitMethNames(tail(ms), tname, ((pairp(head(ms)) && stringp(head(head(ms)))) ? cons(cons(head(head(ms)), tname), acc) : acc));
  }
}

/**
 * Names of a unit's packed public top-level definitions (an XSG8 summary's u32-length-prefixed name and u32 arity
 * pairs), untyped functions included.
 */
/** @param {string} tbin @param {bigint} pos @param {bigint} n @param {XalStrList} acc @returns {XalStrList} */
function xalTopOrdNames(tbin, pos, n, acc) {
  if ((pos >= n)) {
    return acc;
  } else {
    const [nm, p1] = xalReadStrAt(tbin, pos);
    return xalTopOrdNames(tbin, al_wrap((p1 + 4n)), n, cons(nm, acc));
  }
}

/** Records unit `idx` as an owner of every name in `names`. */
/** @param {XalStrList} names @param {bigint} idx @param {ReadonlyMap<string, XalIntList>} owners @returns {ReadonlyMap<string, XalIntList>} */
function xalXifAddOwners(names, idx, owners) {
  if ((names === null)) {
    return owners;
  } else {
    return xalXifAddOwners(tail(names), idx, mapPut(owners, head(names), cons(idx, al_map_get_or(owners, head(names), null))));
  }
}

/**
 * Names of the XIF1 `S` signatures of one unit: its typed functions and the generated struct / ADT helpers
 * (`make-foo`, `foo-p`, `foo-x`, `foo-with-x`, constructors and accessors).
 */
/** @param {XalVecList} sigs @param {XalStrList} acc @returns {XalStrList} */
function xalXifSigNames(sigs, acc) {
  if ((sigs === null)) {
    return acc;
  } else {
    return xalXifSigNames(tail(sigs), cons(al_at(head(sigs), 0n), acc));
  }
}

/**
 * Owner map of every name some unit defines for its siblings: XIF1 `S` signatures and, from the XSG8 summaries,
 * every public top-level definition.
 */
/** @param {bigint} i @param {bigint} n @param {XalIdxVecMap} imap @param {XalVecList} sums @param {ReadonlyMap<string, XalIntList>} owners */
function xalXifOwnerMap(i, n, imap, sums, owners) {
  if ((i >= n)) {
    return owners;
  } else {
    const o1 = xalXifAddOwners(xalXifSigNames(al_at(imap.get(i), 2n), null), i, owners);
    const tbin = (pairp(sums) ? al_at(head(sums), 4n) : "");
    const o2 = (
      (al_len(tbin) === 0n)
        ? o1
        : xalXifAddOwners(xalTopOrdNames(tbin, 0n, al_len(tbin), null), i, o1)
    );
    return xalXifOwnerMap(al_wrap((i + 1n)), n, imap, (pairp(sums) ? tail(sums) : null), o2);
  }
}

/** First owner of `nm` other than unit `self`, or -1. */
/** @param {XalIntList} ixs @param {bigint} self @returns {bigint} */
function xalXifOtherOwner(ixs, self) {
  if ((ixs === null)) {
    return -1n;
  } else if ((!(head(ixs) === self))) {
    return head(ixs);
  } else {
    return xalXifOtherOwner(tail(ixs), self);
  }
}

/**
 * Checks the trait methods of unit `i` against every definition of the other units, every user macro (macros
 * expand across all units through the shared macro prelude and per-unit wave expansion), and every unqualified
 * top-level import (`iowners`, which binds a module member in unqualified call position and captures the method).
 */
/** @param {readonly unknown[]} ms @param {bigint} i @param {ReadonlyMap<string, XalIntList>} owners @param {ReadonlyMap<string, bigint>} mowners @param {ReadonlyMap<string, bigint>} iowners @param {XalStrList} paths */
function xalXifTraitCollideUnit(ms, i, owners, mowners, iowners, paths) {
  if ((ms === null)) {
    return null;
  } else {
    const m = head(head(ms));
    const k = al_map_get_or(mowners, m, -1n);
    const q = al_map_get_or(iowners, m, -1n);
    const j = xalXifOtherOwner(al_map_get_or(owners, m, null), i);
    if ((k >= 0n)) {
      return ("Link error: trait method " + m + " of trait " + tail(head(ms)) + " (in " + nth(i, paths) + ") collides with the definition of macro " + m + " in " + nth(k, paths));
    } else if ((q >= 0n)) {
      return ("Link error: trait method " + m + " of trait " + tail(head(ms)) + " (in " + nth(i, paths) + ") collides with imported name " + m + " in " + nth(q, paths));
    } else if ((j >= 0n)) {
      return ("Link error: trait method " + m + " of trait " + tail(head(ms)) + " (in " + nth(i, paths) + ") collides with the definition of " + m + " in " + nth(j, paths));
    } else {
      return xalXifTraitCollideUnit(tail(ms), i, owners, mowners, iowners, paths);
    }
  }
}

/**
 * Trait methods resolve by head name in every unit that sees the trait, so a method named like a function another
 * unit defines (a struct or ADT helper, a typed or untyped public function), like a user macro of any wave in any
 * unit (`mowners`), or like an unqualified top-level import (`iowners`) would capture calls. Rejects every such pair
 * across the whole manifest, independent of which interfaces each unit pulls.
 */
/** @param {XalIdxVecMap} imap @param {XalVecList} sums @param {bigint} n @param {XalStrList} paths @param {ReadonlyMap<string, bigint>} mowners @param {ReadonlyMap<string, bigint>} iowners */
function xalXifTraitCollideCheckWith(imap, sums, n, paths, mowners, iowners) {
  const owners = xalXifOwnerMap(0n, n, imap, sums, new Map());
  return xalXifTraitCollideLoop(0n, n, imap, owners, mowners, iowners, paths);
}

/** Wrapper for `xal-xif-trait-collide-check-with` with no unqualified import owners. */
/** @param {XalIdxVecMap} imap @param {XalVecList} sums @param {bigint} n @param {XalStrList} paths @param {ReadonlyMap<string, bigint>} mowners */
function xalXifTraitCollideCheck(imap, sums, n, paths, mowners) {
  return xalXifTraitCollideCheckWith(imap, sums, n, paths, mowners, new Map());
}

/** Walks every unit's trait records for `xal-xif-trait-collide-check-with`. */
/** @param {bigint} i @param {bigint} n @param {XalIdxVecMap} imap @param {ReadonlyMap<string, XalIntList>} owners @param {ReadonlyMap<string, bigint>} mowners @param {ReadonlyMap<string, bigint>} iowners @param {XalStrList} paths */
function xalXifTraitCollideLoop(i, n, imap, owners, mowners, iowners, paths) {
  if ((i >= n)) {
    return null;
  } else {
    const e = xalXifTraitCollideUnit(xalXifTraitMethodsOf(al_at(imap.get(i), 1n), null), i, owners, mowners, iowners, paths);
    if (al_truthy(e)) {
      return e;
    } else {
      return xalXifTraitCollideLoop(al_wrap((i + 1n)), n, imap, owners, mowners, iowners, paths);
    }
  }
}

/** Tests whether any unit's interface declares a trait. */
/** @param {bigint} i @param {bigint} n @param {XalIdxVecMap} imap @returns {boolean} */
function xalXifAnyTraitP(i, n, imap) {
  if ((i >= n)) {
    return null;
  } else if ((!(xalXifTraitMethodsOf(al_at(imap.get(i), 1n), null) === null))) {
    return true;
  } else {
    return xalXifAnyTraitP(al_wrap((i + 1n)), n, imap);
  }
}

/** Lowercase names of the top-level `defmacro` forms of parsed source forms. */
/** @param {readonly unknown[]} forms @param {XalStrList} acc @returns {XalStrList} */
function xalMacroNamesLoop(forms, acc) {
  if ((!pairp(forms))) {
    return acc;
  } else if ((pairp(head(forms)) &&
    symbolp(head(head(forms))) &&
    (!(head(head(forms)) === null)) &&
    al_equal(stringDowncase(al_str(head(head(forms)))), "defmacro") &&
    pairp(tail(head(forms))) &&
    symbolp(head(tail(head(forms)))) &&
    (!(head(tail(head(forms))) === null)))) {
    return xalMacroNamesLoop(tail(forms), cons(stringDowncase(al_str(head(tail(head(forms))))), acc));
  } else {
    return xalMacroNamesLoop(tail(forms), acc);
  }
}

/**
 * Top-level `defmacro` names of one unit source (nil when it mentions none or does not parse: its compile reports
 * that), after any `#!` line; uses `xal-may-have-defmacro-p` so uppercase and `|...|`-escaped spellings are caught.
 */
/** @param {string} src @returns {XalStrList} */
function xalSrcMacroNames(src) {
  if ((!al_truthy(xalMayHaveDefmacroP(src)))) {
    return null;
  } else {
    const n = al_len(src);
    const r = tryParseLisp(al_sub(src, xalSkipShebang(src, n), n));
    if (al_eq(al_at(r, 0n), sym("ok"))) {
      return xalMacroNamesLoop(al_at(r, 1n), null);
    } else {
      return null;
    }
  }
}

/** Records unit `i` as the owner of every name in `names`. */
/** @param {XalStrList} names @param {bigint} i @param {ReadonlyMap<string, bigint>} acc @returns {ReadonlyMap<string, bigint>} */
function xalPutOwner(names, i, acc) {
  if ((names === null)) {
    return acc;
  } else {
    return xalPutOwner(tail(names), i, mapPut(acc, head(names), i));
  }
}

/** Copies `(name -> unit-idx)` entries for `ks` from `src` into `dst`. */
/** @param {XalStrList} ks @param {ReadonlyMap<string, bigint>} src @param {ReadonlyMap<string, bigint>} dst @returns {ReadonlyMap<string, bigint>} */
function xalMergeOwnerKeys(ks, src, dst) {
  if ((ks === null)) {
    return dst;
  } else {
    return xalMergeOwnerKeys(tail(ks), src, mapPut(dst, head(ks), src.get(head(ks))));
  }
}

/** Merges all `(name -> unit-idx)` entries from `src` into `dst`. */
/** @param {ReadonlyMap<string, bigint>} src @param {ReadonlyMap<string, bigint>} dst @returns {ReadonlyMap<string, bigint>} */
function xalMergeOwnerMap(src, dst) {
  if ((al_len(src) === 0n)) {
    return dst;
  } else {
    return xalMergeOwnerKeys(mapKeys(src), src, dst);
  }
}

/**
 * Parses the authenticated leading `;; xao-xme-meta: ((macs...) (imps...))` line of an `.xme` file, returning
 * `(macs . imps)` or `nil` when missing or malformed.
 */
/** @param {string} txt */
function xalParseXmeMeta(txt) {
  if ((!(al_truthy(stringEqAt(txt, 0n, ";; xao-xme-meta: "))))) {
    return null;
  } else {
    const nl = bytesFindByte(txt, 17n, 10n);
    if ((nl < 0n)) {
      return null;
    } else {
      const r = tryParseLisp(al_sub(txt, 17n, nl));
      if ((al_eq(al_at(r, 0n), sym("ok")) && pairp(al_at(r, 1n)) && (tail(al_at(r, 1n)) === null))) {
        const hdr = head(al_at(r, 1n));
        if ((pairp(hdr) &&
          pairp(tail(hdr)) &&
          (tail(tail(hdr)) === null) &&
          al_truthy(xalXifStrListP(head(hdr))) &&
          al_truthy(xalXifStrListP(head(tail(hdr)))))) {
          return cons(head(hdr), head(tail(hdr)));
        } else {
          return null;
        }
      } else {
        return null;
      }
    }
  }
}

/** Records each `(xao-pre-item <uid> (defmacro <name> ...))` of a parsed macro prelude into `acc`. */
/** @param {readonly unknown[]} items @param {bigint} nUnits @param {ReadonlyMap<string, bigint>} acc @returns {ReadonlyMap<string, bigint>} */
function xalPreludeMacroOwnersLoop(items, nUnits, acc) {
  if ((!pairp(items))) {
    return acc;
  } else {
    const it = head(items);
    if ((pairp(it) &&
      symbolp(head(it)) &&
      (!(head(it) === null)) &&
      al_equal(stringDowncase(al_str(head(it))), "xao-pre-item") &&
      pairp(tail(it)) &&
      numberp(head(tail(it))) &&
      (head(tail(it)) >= 0n) &&
      (head(tail(it)) < nUnits) &&
      pairp(tail(tail(it))) &&
      (tail(tail(tail(it))) === null))) {
      const form = nth(2n, it);
      if ((pairp(form) &&
        symbolp(head(form)) &&
        (!(head(form) === null)) &&
        al_equal(stringDowncase(al_str(head(form))), "defmacro") &&
        pairp(tail(form)) &&
        symbolp(nth(1n, form)) &&
        (!(nth(1n, form) === null)))) {
        return xalPreludeMacroOwnersLoop(tail(items), nUnits, mapPut(acc, stringDowncase(al_str(nth(1n, form))), head(tail(it))));
      } else {
        return xalPreludeMacroOwnersLoop(tail(items), nUnits, acc);
      }
    } else {
      return xalPreludeMacroOwnersLoop(tail(items), nUnits, acc);
    }
  }
}

/** Adds every macro from the extracted manifest prelude `pre-txt` (wave-generated macros included) to `acc`. */
/** @param {string} preTxt @param {bigint} nUnits @param {ReadonlyMap<string, bigint>} acc @returns {ReadonlyMap<string, bigint>} */
function xalPreludeMacroOwners(preTxt, nUnits, acc) {
  if ((al_len(preTxt) === 0n)) {
    return acc;
  } else {
    const r = tryParseLisp(preTxt);
    if (al_eq(al_at(r, 0n), sym("ok"))) {
      return xalPreludeMacroOwnersLoop(al_at(r, 1n), nUnits, acc);
    } else {
      return acc;
    }
  }
}

/**
 * Macro owner map of the unit sources: each top-level `defmacro` name to the index of a unit defining it. Read only
 * when some unit declares a trait.
 */
/** @param {XalStrList} paths @param {bigint} i @param {ReadonlyMap<string, bigint>} acc @caps !fs-ro */
function xalMacroOwnerMap(paths, i, acc) {
  if ((paths === null)) {
    return acc;
  } else {
    const src = readFile(head(paths));
    return xalMacroOwnerMap(tail(paths), al_wrap((i + 1n)), (stringp(src) ? xalPutOwner(xalSrcMacroNames(src), i, acc) : acc));
  }
}

/** Records every `(__xa_mod_meta mname exps ...)` export list from one unit's XIF1 metas into `acc`. */
/** @param {XalStrList} ms @param {ReadonlyMap<string, XalStrList>} acc @returns {ReadonlyMap<string, XalStrList>} */
function xalXifModExpsOf(ms, acc) {
  if ((ms === null)) {
    return acc;
  } else {
    const m = head(ms);
    const r = (al_truthy(stringEqAt(m, 0n, "(__xa_mod_meta")) ? tryParseLisp(m) : null);
    const f = (
      ((!(r === null)) && al_eq(al_at(r, 0n), sym("ok")) && pairp(al_at(r, 1n)))
        ? head(al_at(r, 1n))
        : null
    );
    return xalXifModExpsOf(tail(ms), (
      (pairp(f) &&
        (xalListLen(f) === 6n) &&
        stringp(nth(1n, f)) &&
        al_truthy(xalXifStrListP(nth(2n, f))))
        ? mapPut(acc, stringDowncase(nth(1n, f)), nth(2n, f))
        : acc
    ));
  }
}

/** Collects `module-name -> exported-names` from all units' XIF1 metas in `imap`. */
/** @param {bigint} i @param {bigint} n @param {XalIdxVecMap} imap @param {ReadonlyMap<string, XalStrList>} acc @returns {ReadonlyMap<string, XalStrList>} */
function xalImapModExports(i, n, imap, acc) {
  if ((i >= n)) {
    return acc;
  } else {
    return xalImapModExports(al_wrap((i + 1n)), n, imap, xalXifModExpsOf(al_at(imap.get(i), 1n), acc));
  }
}

/** Records every `(mname exps ...)` entry of `(xao-pre-mods (...))` into `acc`. */
/** @param {readonly unknown[]} ents @param {ReadonlyMap<string, XalStrList>} acc @returns {ReadonlyMap<string, XalStrList>} */
function xalPreModEntries(ents, acc) {
  if ((!pairp(ents))) {
    return acc;
  } else {
    const e = head(ents);
    return xalPreModEntries(tail(ents), (
      (pairp(e) &&
        (xalListLen(e) === 5n) &&
        stringp(nth(0n, e)) &&
        al_truthy(xalXifStrListP(nth(1n, e))))
        ? mapPut(acc, stringDowncase(nth(0n, e)), nth(1n, e))
        : acc
    ));
  }
}

/** Adds module export lists carried in `(xao-pre-mods ...)` of a parsed macro prelude into `acc`. */
/** @param {readonly unknown[]} items @param {ReadonlyMap<string, XalStrList>} acc @returns {ReadonlyMap<string, XalStrList>} */
function xalPreludeModExportsLoop(items, acc) {
  if ((!pairp(items))) {
    return acc;
  } else {
    const it = head(items);
    if ((pairp(it) &&
      symbolp(head(it)) &&
      (!(head(it) === null)) &&
      al_equal(stringDowncase(al_str(head(it))), "xao-pre-mods") &&
      pairp(tail(it)) &&
      (tail(tail(it)) === null) &&
      pairp(head(tail(it))))) {
      return xalPreludeModExportsLoop(tail(items), xalPreModEntries(head(tail(it)), acc));
    } else {
      return xalPreludeModExportsLoop(tail(items), acc);
    }
  }
}

/** Collects module export lists from `pre-txt` (covering macro-only modules omitted from `.xme` XIFs). */
/** @param {string} preTxt @param {ReadonlyMap<string, XalStrList>} acc @returns {ReadonlyMap<string, XalStrList>} */
function xalPreludeModExports(preTxt, acc) {
  if ((al_len(preTxt) === 0n)) {
    return acc;
  } else {
    const r = tryParseLisp(preTxt);
    if (al_eq(al_at(r, 0n), sym("ok"))) {
      return xalPreludeModExportsLoop(al_at(r, 1n), acc);
    } else {
      return acc;
    }
  }
}

/** Lowercases symbol elements of an `(import m :only (...))` list onto `acc`. */
/** @param {readonly unknown[]} xs @param {XalStrList} acc @returns {XalStrList} */
function xalSymNamesLower(xs, acc) {
  if ((!pairp(xs))) {
    return acc;
  } else if ((symbolp(head(xs)) && (!(head(xs) === null)))) {
    return xalSymNamesLower(tail(xs), cons(stringDowncase(al_str(head(xs))), acc));
  } else {
    return xalSymNamesLower(tail(xs), acc);
  }
}

/** Prepends all elements of `xs` onto `acc`. */
/** @param {XalStrList} xs @param {XalStrList} acc @returns {XalStrList} */
function xalStrPrepend(xs, acc) {
  if ((xs === null)) {
    return acc;
  } else {
    return xalStrPrepend(tail(xs), cons(head(xs), acc));
  }
}

/** Scans `(import <mod> ...)` options, returning `(has-as has-only . only-syms)`. */
/** @param {readonly unknown[]} opts @param {boolean} hasAs @param {boolean} hasOnly @param {readonly unknown[]} onlySyms */
function xalImportOpts(opts, hasAs, hasOnly, onlySyms) {
  if ((!pairp(opts))) {
    return cons(hasAs, cons(hasOnly, onlySyms));
  } else if ((symbolp(head(opts)) && (!(head(opts) === null)) && pairp(tail(opts)))) {
    const k = stringDowncase(al_str(head(opts)));
    if (al_equal(k, ":as")) {
      return xalImportOpts(tail(tail(opts)), true, hasOnly, onlySyms);
    } else if (al_equal(k, ":only")) {
      return xalImportOpts(tail(tail(opts)), hasAs, true, head(tail(opts)));
    } else {
      return xalImportOpts(tail(opts), hasAs, hasOnly, onlySyms);
    }
  } else {
    return xalImportOpts(tail(opts), hasAs, hasOnly, onlySyms);
  }
}

/** Collects unqualified names bound by top-level `(import ...)` forms using `mod-exps`. */
/** @param {readonly unknown[]} forms @param {ReadonlyMap<string, XalStrList>} modExps @param {XalStrList} acc @returns {XalStrList} */
function xalImportNamesLoop(forms, modExps, acc) {
  if ((!pairp(forms))) {
    return acc;
  } else {
    const f = head(forms);
    if ((pairp(f) &&
      symbolp(head(f)) &&
      (!(head(f) === null)) &&
      al_equal(stringDowncase(al_str(head(f))), "import") &&
      pairp(tail(f)) &&
      symbolp(head(tail(f))) &&
      (!(head(tail(f)) === null)))) {
      const tname = stringDowncase(al_str(head(tail(f))));
      const op = xalImportOpts(tail(tail(f)), null, null, null);
      const hasAs = head(op);
      const hasOnly = head(tail(op));
      const onlySyms = tail(tail(op));
      if (al_truthy(hasAs)) {
        return xalImportNamesLoop(tail(forms), modExps, acc);
      } else if (al_truthy(hasOnly)) {
        return xalImportNamesLoop(tail(forms), modExps, xalSymNamesLower(onlySyms, acc));
      } else {
        return xalImportNamesLoop(tail(forms), modExps, xalStrPrepend(al_map_get_or(modExps, tname, null), acc));
      }
    } else {
      return xalImportNamesLoop(tail(forms), modExps, acc);
    }
  }
}

/** Unqualified imported names of one unit source (handles uppercase `IMPORT` and `|...|`-escaped spellings). */
/** @param {string} src @param {ReadonlyMap<string, XalStrList>} modExps @returns {XalStrList} */
function xalSrcUnqualImportNames(src, modExps) {
  if ((!((bytesFindByte(src, 0n, 124n) >= 0n) || (stringFind(stringDowncase(src), "import", 0n) >= 0n)))) {
    return null;
  } else {
    const n = al_len(src);
    const r = tryParseLisp(al_sub(src, xalSkipShebang(src, n), n));
    if (al_eq(al_at(r, 0n), sym("ok"))) {
      return xalImportNamesLoop(al_at(r, 1n), modExps, null);
    } else {
      return null;
    }
  }
}

/** Owner map of unqualified top-level imported names across all unit sources. Read only when some unit declares a trait. */
/** @param {XalStrList} paths @param {ReadonlyMap<string, XalStrList>} modExps @param {bigint} i @param {ReadonlyMap<string, bigint>} acc @caps !fs-ro */
function xalImportOwnerMap(paths, modExps, i, acc) {
  if ((paths === null)) {
    return acc;
  } else {
    const src = readFile(head(paths));
    return xalImportOwnerMap(tail(paths), modExps, al_wrap((i + 1n)), (stringp(src) ? xalPutOwner(xalSrcUnqualImportNames(src, modExps), i, acc) : acc));
  }
}

/** Enforce that every module and struct/data/type name across the manifest is defined by at most one unit. */
/** @param {bigint} i @param {bigint} n @param {XalIdxVecMap} imap @param {XalStrList} paths @param {XalIntMap} seen */
function xalXifDupCheck(i, n, imap, paths, seen) {
  if ((i >= n)) {
    return null;
  } else {
    const r = xalXifDupMetas(al_at(imap.get(i), 1n), i, paths, seen);
    if (al_truthy(head(r))) {
      return head(r);
    } else {
      return xalXifDupCheck(al_wrap((i + 1n)), n, imap, paths, tail(r));
    }
  }
}

/** Index XIF1 trigger tokens to the list of unit indices that provide matching struct/data metadata. */
/** @param {XalStrList} trigs @param {bigint} idx @param {ReadonlyMap<string, XalIntList>} tmap @returns {ReadonlyMap<string, XalIntList>} */
function xalXifIndexTrigs(trigs, idx, tmap) {
  if ((trigs === null)) {
    return tmap;
  } else {
    return xalXifIndexTrigs(tail(trigs), idx, mapPut(tmap, head(trigs), cons(idx, al_map_get_or(tmap, head(trigs), null))));
  }
}

/** Index XIF1 typed/unique function signatures by full name and by module prefix (supporting hierarchical modules a/b/fn). */
/** @param {XalVecList} sigs @param {bigint} idx @param {XalVecMap} smap @param {ReadonlyMap<string, XalStrList>} msmap @returns {readonly unknown[]} */
function xalXifIndexSigs(sigs, idx, smap, msmap) {
  if ((sigs === null)) {
    return [smap, msmap];
  } else {
    const sg = head(sigs);
    const nm = al_at(sg, 0n);
    const sl = xalXifLastSlash(nm, 0n, al_len(nm), -1n);
    const nms = (
      (sl > 0n)
        ? mapPut(msmap, al_sub(nm, 0n, sl), cons(nm, al_map_get_or(msmap, al_sub(nm, 0n, sl), null)))
        : msmap
    );
    return xalXifIndexSigs(tail(sigs), idx, mapPut(smap, nm, [idx, al_at(sg, 1n), al_at(sg, 2n)]), nms);
  }
}

/** Build the cross-module trigger, signature, and module-prefix maps across all loaded XIF1 interfaces. */
/** @param {bigint} i @param {bigint} n @param {XalIdxVecMap} imap @param {ReadonlyMap<string, XalIntList>} tmap @param {XalVecMap} smap @param {ReadonlyMap<string, XalStrList>} msmap @returns {readonly unknown[]} */
function xalXifIndexLoop(i, n, imap, tmap, smap, msmap) {
  if ((i >= n)) {
    return [tmap, smap, msmap];
  } else {
    const rec = imap.get(i);
    const tm2 = xalXifIndexTrigs(al_at(rec, 0n), i, tmap);
    const sm = xalXifIndexSigs(al_at(rec, 2n), i, smap, msmap);
    return xalXifIndexLoop(al_wrap((i + 1n)), n, imap, tm2, al_at(sm, 0n), al_at(sm, 1n));
  }
}

/** Interface context vec: 0:imap 1:trig-map 2:sig-map 3:module-prefix sig-name map 4:stdlib-override set */
/** @param {XalIdxVecMap} imap @param {bigint} n @param {XalStrSet} ovr @returns {readonly unknown[]} */
function xalXifContext(imap, n, ovr) {
  const ix = xalXifIndexLoop(0n, n, imap, new Map(), new Map(), new Map());
  return [imap, al_at(ix, 0n), al_at(ix, 1n), al_at(ix, 2n), ovr];
}

/**
 * Lowercased user top-level definition names that shadow a stdlib export (`std` = gmap0 keys), so callers in
 * other units stop treating them as the read-only builtin borrows (`xif-ustd` items, U4).
 */
/** @param {XalVecList} sums @param {XalIntMap} std @param {XalStrSet} acc @returns {XalStrSet} */
function xalStdlibOverrides(sums, std, acc) {
  if ((sums === null)) {
    return acc;
  } else {
    const tbin = al_at(head(sums), 4n);
    return xalStdlibOverrides(tail(sums), std, xalStdlibOverridesBin(tbin, 0n, al_len(tbin), std, acc));
  }
}

/** Add every name of one packed `top-ord` table (u32-length name + u32 arity) that is also a stdlib export. */
/** @param {string} tbin @param {bigint} pos @param {bigint} n @param {XalIntMap} std @param {XalStrSet} acc @returns {XalStrSet} */
function xalStdlibOverridesBin(tbin, pos, n, std, acc) {
  if ((pos >= n)) {
    return acc;
  } else {
    const [nm, p1] = xalReadStrAt(tbin, pos);
    const low = stringDowncase(nm);
    return xalStdlibOverridesBin(tbin, al_wrap((p1 + 4n)), n, std, (std.has(low) ? mapPut(acc, low, true) : acc));
  }
}

/** Arity map of generated/typed names so unqualified siblings resolve as externs */
/** @param {XalStrList} names @param {XalVecMap} smap @param {XalIntMap} gmap @returns {XalIntMap} */
function xalXifSeedGmap(names, smap, gmap) {
  if ((names === null)) {
    return gmap;
  } else {
    const nm = head(names);
    return xalXifSeedGmap(tail(names), smap, (gmap.has(nm) ? gmap : mapPut(gmap, nm, al_at(smap.get(nm), 1n))));
  }
}

/** Collect the set of signature names defined by the current unit so it never imports its own XIF stubs. */
/** @param {XalVecList} sigs @param {XalStrSet} acc @returns {XalStrSet} */
function xalXifSelfNames(sigs, acc) {
  if ((sigs === null)) {
    return acc;
  } else {
    return xalXifSelfNames(tail(sigs), mapPut(acc, al_at(head(sigs), 0n), true));
  }
}

/** Record all sibling unit indices (excluding self) triggered by a referenced symbol. */
/** @param {XalIntList} idxs @param {bigint} self @param {XalIdxSet} mods @returns {XalIdxSet} */
function xalXifAddIdxs(idxs, self, mods) {
  if ((idxs === null)) {
    return mods;
  } else {
    return xalXifAddIdxs(tail(idxs), self, ((head(idxs) === self) ? mods : mapPut(mods, head(idxs), true)));
  }
}

/** Record a referenced sibling XIF1 signature name when owned by a different unit. */
/** @param {string} nm @param {bigint} self @param {XalVecMap} smap @param {XalStrSet} sigs @returns {XalStrSet} */
function xalXifAddSig(nm, self, smap, sigs) {
  const rec = smap.get(nm);
  if ((al_truthy(rec) && (!(al_at(rec, 0n) === self)))) {
    return mapPut(sigs, nm, true);
  } else {
    return sigs;
  }
}

/** Record all sibling XIF1 signature names exported by an imported module. */
/** @param {XalStrList} names @param {bigint} self @param {XalVecMap} smap @param {XalStrSet} sigs @returns {XalStrSet} */
function xalXifAddSigNames(names, self, smap, sigs) {
  if ((names === null)) {
    return sigs;
  } else {
    return xalXifAddSigNames(tail(names), self, smap, xalXifAddSig(head(names), self, smap, sigs));
  }
}

/** Look up unit indices triggered by `tok` (also matching the base type name when `tok` carries a `!` uniqueness prefix). */
/** @param {string} tok @param {ReadonlyMap<string, XalIntList>} tmap @returns {XalIntList} */
function xalXifTrigIdxs(tok, tmap) {
  const hit = al_map_get_or(tmap, tok, null);
  if (((hit === null) && (al_len(tok) > 1n) && (al_at(tok, 0n) === 33n))) {
    return al_map_get_or(tmap, al_sub(tok, 1n, al_len(tok)), null);
  } else {
    return hit;
  }
}

/** Scan a unit's external candidate tokens to find which sibling XIF1 metas and typed signatures it depends on. */
/** @param {string} cbin @param {bigint} pos @param {bigint} n @param {bigint} self @param {readonly unknown[]} ictx @param {XalIdxSet} mods @param {XalStrSet} sigs @returns {readonly unknown[]} */
function xalXifScanCands(cbin, pos, n, self, ictx, mods, sigs) {
  if ((pos >= n)) {
    return [mods, sigs];
  } else {
    const [tok, np] = xalReadStrAt(cbin, pos);
    return xalXifScanCands(cbin, np, n, self, ictx, xalXifAddIdxs(xalXifTrigIdxs(tok, al_at(ictx, 1n)), self, mods), xalXifAddSig(tok, self, al_at(ictx, 2n), sigs));
  }
}

/** Scan locally-defined symbol tokens against the XIF1 trigger map only so sibling type/struct/data metas stay visible. */
/** @param {string} pbin @param {bigint} pos @param {bigint} n @param {bigint} self @param {ReadonlyMap<string, XalIntList>} tmap @param {XalIdxSet} mods @returns {XalIdxSet} */
function xalXifScanMetaTrigs(pbin, pos, n, self, tmap, mods) {
  if ((pos >= n)) {
    return mods;
  } else {
    const [tok, np] = xalReadStrAt(pbin, pos);
    return xalXifScanMetaTrigs(pbin, np, n, self, tmap, xalXifAddIdxs(xalXifTrigIdxs(tok, tmap), self, mods));
  }
}

/** Scan a unit's imported module names to include their 'mod:<m>' metadata triggers and exported XIF1 signatures. */
/** @param {string} ibin @param {bigint} pos @param {bigint} n @param {bigint} self @param {readonly unknown[]} ictx @param {XalIdxSet} mods @param {XalStrSet} sigs @returns {readonly unknown[]} */
function xalXifScanImports(ibin, pos, n, self, ictx, mods, sigs) {
  if ((pos >= n)) {
    return [mods, sigs];
  } else {
    const [m, np] = xalReadStrAt(ibin, pos);
    return xalXifScanImports(ibin, np, n, self, ictx, xalXifAddIdxs(al_map_get_or(al_at(ictx, 1n), ("mod:" + m), null), self, mods), xalXifAddSigNames(al_map_get_or(al_at(ictx, 3n), m, null), self, al_at(ictx, 2n), sigs));
  }
}

/** Format all referenced sibling units' metadata S-expressions into (xif-meta ...) entries. */
/** @param {XalIntList} idxs @param {XalIdxVecMap} imap @param {XalStrList} acc @returns {XalStrList} */
function xalXifMetaItems(idxs, imap, acc) {
  if ((idxs === null)) {
    return acc;
  } else {
    return xalXifMetaItems(tail(idxs), imap, xalXifMetaItemsOne(al_at(imap.get(head(idxs)), 1n), acc));
  }
}

/** Wrap each public raw metadata S-expression from one sibling unit in an '(xif-meta ...)' form, skipping linker-only private __xa_data_base reservations. */
/** @param {XalStrList} metas @param {XalStrList} acc @returns {XalStrList} */
function xalXifMetaItemsOne(metas, acc) {
  if ((metas === null)) {
    return acc;
  } else if (al_truthy(stringEqAt(head(metas), 0n, "(__xa_data_base"))) {
    return xalXifMetaItemsOne(tail(metas), acc);
  } else {
    return xalXifMetaItemsOne(tail(metas), cons(("(xif-meta " + head(metas) + ")\n"), acc));
  }
}

/** Format sorted referenced sibling signatures into '(xif-sig "<name>" <arity> <stub>)' entries with escaped string literals. */
/** @param {XalStrList} names @param {XalVecMap} smap @param {XalStrList} acc @returns {XalStrList} */
function xalXifSigItems(names, smap, acc) {
  if ((names === null)) {
    return acc;
  } else {
    const r = smap.get(head(names));
    return xalXifSigItems(tail(names), smap, cons(
      bytesConcat(["(xif-sig ", formatSexp(head(names)), " ", al_str(al_at(r, 1n)), " ", al_at(r, 2n), ")\n"]),
      acc
    ));
  }
}

/** Pair each fixnum unit index with a dummy value so xal-sort-by-car-fx can sort indices. */
/** @param {XalIntList} xs @param {readonly XalIntPair[]} acc @returns {readonly XalIntPair[]} */
function xalXifPairs(xs, acc) {
  if ((xs === null)) {
    return acc;
  } else {
    return xalXifPairs(tail(xs), cons(cons(head(xs), 0n), acc));
  }
}

/** Extract the sorted fixnum unit indices back out of dummy-paired tuples. */
/** @template A, B @param {readonly [A, B][]} xs @param {readonly A[]} acc @returns {readonly A[]} */
function xalXifCars(xs, acc) {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    return xalXifCars(tail(xs), cons(head(head(xs)), acc));
  }
}

/** Sort a list of unit indices ascending for deterministic XIF1 metadata ordering and cache keys. */
/** @param {XalIntList} xs @returns {XalIntList} */
function xalXifSortFx(xs) {
  return xalXifCars(xalSortByCarFx(xalXifPairs(xs, null)), null);
}

/** Explicit-stack walk collecting the lowercased names of every non-nil symbol in a parsed S-expression. */
/** @param {XalStrList} acc @returns {XalStrList} */
function xalXifSymsLoop(stk, acc) {
  if ((stk === null)) {
    return acc;
  } else {
    const x = head(stk);
    if (pairp(x)) {
      return xalXifSymsLoop(cons(head(x), cons(tail(x), tail(stk))), acc);
    } else if ((symbolp(x) && (!(x === null)))) {
      return xalXifSymsLoop(tail(stk), cons(stringDowncase(al_str(x)), acc));
    } else {
      return xalXifSymsLoop(tail(stk), acc);
    }
  }
}

/**
 * The same walk, also taking string atoms as names. A Wave-T9C trait or impl record spells its trait, its
 * target type and its methods as strings, and they are exactly the triggers of every unit that declares or
 * implements that trait, so pulling one of those records must pull all of them: a unit that sees only some
 * of the program's impls would dispatch differently depending on manifest order.
 */
/** @param {XalStrList} acc @returns {XalStrList} */
function xalXifSymsStrLoop(stk, acc) {
  if ((stk === null)) {
    return acc;
  } else {
    const x = head(stk);
    if (pairp(x)) {
      return xalXifSymsStrLoop(cons(head(x), cons(tail(x), tail(stk))), acc);
    } else if ((symbolp(x) && (!(x === null)))) {
      return xalXifSymsStrLoop(tail(stk), cons(stringDowncase(al_str(x)), acc));
    } else if ((stringp(x) && (al_len(x) > 0n))) {
      return xalXifSymsStrLoop(tail(stk), cons(stringDowncase(x), acc));
    } else {
      return xalXifSymsStrLoop(tail(stk), acc);
    }
  }
}

/**
 * Trigger tokens of one pulled metadata or stub text: symbols everywhere, and the string-spelled names of a
 * Wave-T9C trait or impl record as well.
 */
/** @param {string} txt @returns {XalStrList} */
function xalXifMetaTrigSyms(txt) {
  const r = tryParseLisp(txt);
  if ((!(al_eq(al_at(r, 0n), sym("ok"))))) {
    return null;
  } else if ((al_truthy(stringEqAt(txt, 0n, "(__xa_trait_meta")) ||
    al_truthy(stringEqAt(txt, 0n, "(__xa_impl_meta")))) {
    return xalXifSymsStrLoop([al_at(r, 1n)], null);
  } else {
    return xalXifSymsLoop([al_at(r, 1n)], null);
  }
}

/**
 * Seed the transitive meta closure with the stub text of every pulled sibling signature and the metas of
 * every sibling unit a direct trigger already pulled.
 */
/** @param {XalStrList} snames @param {XalVecMap} smap @param {XalIntList} idxs @param {XalIdxVecMap} imap @param {XalStrList} acc @returns {XalStrList} */
function xalXifClosureSeed(snames, smap, idxs, imap, acc) {
  if ((!(snames === null))) {
    return xalXifClosureSeed(tail(snames), smap, idxs, imap, cons(al_at(smap.get(head(snames)), 2n), acc));
  } else if ((!(idxs === null))) {
    return xalXifClosureSeed(null, smap, tail(idxs), imap, append(al_at(imap.get(head(idxs)), 1n), acc));
  } else {
    return acc;
  }
}

/** Pull each not-yet-pulled sibling unit (never self) providing a trigger, queueing its metas; returns (mods . texts). */
/** @param {XalIntList} idxs @param {bigint} self @param {XalIdxVecMap} imap @param {XalIdxSet} mods @param {XalStrList} texts */
function xalXifClosureIdxs(idxs, self, imap, mods, texts) {
  if ((idxs === null)) {
    return cons(mods, texts);
  } else if (((head(idxs) === self) || mods.has(head(idxs)))) {
    return xalXifClosureIdxs(tail(idxs), self, imap, mods, texts);
  } else {
    return xalXifClosureIdxs(tail(idxs), self, imap, mapPut(mods, head(idxs), true), append(al_at(imap.get(head(idxs)), 1n), texts));
  }
}

/** Resolve every symbol token against the trigger map, pulling the units that define them; returns (mods . texts). */
/** @param {XalStrList} toks @param {bigint} self @param {readonly unknown[]} ictx @param {XalIdxSet} mods @param {XalStrList} texts */
function xalXifClosureAdd(toks, self, ictx, mods, texts) {
  if ((toks === null)) {
    return cons(mods, texts);
  } else {
    const r = xalXifClosureIdxs(xalXifTrigIdxs(head(toks), al_at(ictx, 1n)), self, al_at(ictx, 0n), mods, texts);
    return xalXifClosureAdd(tail(toks), self, ictx, head(r), tail(r));
  }
}

/**
 * Worklist closure: a type alias, struct, or data name mentioned by a pulled stub or meta pulls its defining
 * unit's metas too, so a `!T` alias defined in a third unit still expands in the caller's stubs (U7).
 */
/** @param {XalStrList} texts @param {bigint} self @param {readonly unknown[]} ictx @param {XalIdxSet} mods @returns {XalIdxSet} */
function xalXifMetaClosure(texts, self, ictx, mods) {
  if ((texts === null)) {
    return mods;
  } else {
    const r = xalXifClosureAdd(xalXifMetaTrigSyms(head(texts)), self, ictx, mods, tail(texts));
    return xalXifMetaClosure(tail(r), self, ictx, head(r));
  }
}

/** Collect the caller's external references that some user unit defines over a stdlib export (U4). */
/** @param {string} cbin @param {bigint} pos @param {bigint} n @param {XalStrSet} ovr @param {XalStrSet} acc @returns {XalStrSet} */
function xalXifUstdScan(cbin, pos, n, ovr, acc) {
  if ((pos >= n)) {
    return acc;
  } else {
    const [tok, np] = xalReadStrAt(cbin, pos);
    return xalXifUstdScan(cbin, np, n, ovr, (ovr.has(stringDowncase(tok)) ? mapPut(acc, tok, true) : acc));
  }
}

/** Format `(xif-ustd "<name>")` items: the named stdlib function is a sibling unit's user definition. */
/** @param {XalStrList} names @param {XalStrList} acc @returns {XalStrList} */
function xalXifUstdItems(names, acc) {
  if ((names === null)) {
    return acc;
  } else {
    return xalXifUstdItems(tail(names), cons(bytesConcat(["(xif-ustd ", formatSexp(head(names)), ")\n"]), acc));
  }
}

/** Metadata texts of a set of pulled sibling units, in index order. */
/** @param {XalIntList} idxs @param {XalIdxVecMap} imap @param {XalStrList} acc @returns {XalStrList} */
function xalXifModsMetas(idxs, imap, acc) {
  if ((idxs === null)) {
    return acc;
  } else {
    return xalXifModsMetas(tail(idxs), imap, append(al_at(imap.get(head(idxs)), 1n), acc));
  }
}

/** Add the mangled impl-helper names of one `__xa_impl_meta` text that some sibling unit actually defines. */
/** @param {string} m @param {XalVecMap} smap @param {XalStrSet} acc @returns {XalStrSet} */
function xalXifImplNamesOf(m, smap, acc) {
  const r = tryParseLisp(m);
  if ((!(al_eq(al_at(r, 0n), sym("ok"))))) {
    return acc;
  } else {
    const fs = al_at(r, 1n);
    const f = (pairp(fs) ? head(fs) : null);
    if ((pairp(f) && (xalListLen(f) >= 4n))) {
      return xalXifImplNamesLoop(nth(3n, f), smap, acc);
    } else {
      return acc;
    }
  }
}

/** Collect each `("<method>" "<mangled>")` pair's mangled name that the manifest's signature map knows. */
/** @param {unknown} ps @param {XalVecMap} smap @param {XalStrSet} acc @returns {XalStrSet} */
function xalXifImplNamesLoop(ps, smap, acc) {
  if ((!pairp(ps))) {
    return acc;
  } else {
    const p = head(ps);
    const nm = ((pairp(p) && pairp(tail(p)) && stringp(nth(1n, p))) ? nth(1n, p) : null);
    return xalXifImplNamesLoop(tail(ps), smap, ((al_truthy(nm) && smap.has(nm)) ? mapPut(acc, nm, true) : acc));
  }
}

/** Fold every `__xa_impl_meta` of the pulled sibling units into the set of mangled impl-helper names. */
/** @param {XalStrList} metas @param {XalVecMap} smap @param {XalStrSet} acc @returns {XalStrSet} */
function xalXifImplNames(metas, smap, acc) {
  if ((metas === null)) {
    return acc;
  } else {
    return xalXifImplNames(tail(metas), smap, (
      al_truthy(stringEqAt(head(metas), 0n, "(__xa_impl_meta"))
        ? xalXifImplNamesOf(head(metas), smap, acc)
        : acc
    ));
  }
}

/** Encode a sorted name list the way a unit's candidate-reference binary does (u32 length, then bytes). */
/** @param {XalStrList} names @param {XalStrList} acc @returns {string} */
function xalXifNamesBin(names, acc) {
  if ((names === null)) {
    return bytesConcat(reverse(acc));
  } else {
    return xalXifNamesBin(tail(names), cons((bytesU32(al_len(head(names))) + head(names)), acc));
  }
}

/**
 * Sibling units whose metas module `self` pulls (direct triggers from external and locally-pruned tokens, imports, and
 * the transitive meta closure), the sorted sibling signature names it references, and the mangled Wave-T9C impl-helper
 * names those units publish: `(vec mods snames impl-bin)`. A unit that calls a trait method never spells an impl
 * helper, because Pass B rewrites the call to one only after the linker has fixed the unit's externs and stubs, so
 * those names are added here or the direct dispatch would reach an undeclared symbol.
 */
/** @param {bigint} self @param {string} cbin @param {string} pbin @param {string} ibin @param {readonly unknown[]} ictx @returns {readonly unknown[]} */
function xalXifModsFor(self, cbin, pbin, ibin, ictx) {
  const r1 = xalXifScanCands(cbin, 0n, al_len(cbin), self, ictx, new Map(), new Map());
  const m1 = (
    (al_len(pbin) === 0n)
      ? al_at(r1, 0n)
      : xalXifScanMetaTrigs(pbin, 0n, al_len(pbin), self, al_at(ictx, 1n), al_at(r1, 0n))
  );
  const r2 = (
    (al_len(ibin) === 0n)
      ? [m1, al_at(r1, 1n)]
      : xalXifScanImports(ibin, 0n, al_len(ibin), self, ictx, m1, al_at(r1, 1n))
  );
  const snames = xalSortStrList(mapKeys(al_at(r2, 1n)));
  const seed = xalXifClosureSeed(snames, al_at(ictx, 2n), mapKeys(al_at(r2, 0n)), al_at(ictx, 0n), null);
  const mods = xalXifMetaClosure(seed, self, ictx, al_at(r2, 0n));
  const impls = xalSortStrList(mapKeys(xalXifImplNames(xalXifModsMetas(xalXifSortFx(mapKeys(mods)), al_at(ictx, 0n), null), al_at(ictx, 2n), new Map())));
  return [
    mods,
    ((impls === null) ? snames : xalSortStrList(append(impls, snames))),
    ((impls === null) ? "" : xalXifNamesBin(impls, null))
  ];
}

/** Only the `(xif-meta ...)` items module `self`'s compile receives (or "" when none), the input of interface phase 2. */
/** @param {bigint} self @param {string} cbin @param {string} pbin @param {string} ibin @param {readonly unknown[]} ictx @returns {string} */
function xalXifMetaTextFor(self, cbin, pbin, ibin, ictx) {
  const mods = al_at(xalXifModsFor(self, cbin, pbin, ibin, ictx), 0n);
  const mItems = (
    (xalListLen(mapKeys(mods)) === 0n)
      ? null
      : xalXifMetaItems(xalXifSortFx(mapKeys(mods)), al_at(ictx, 0n), null)
  );
  if ((mItems === null)) {
    return "";
  } else {
    return bytesConcat(cons("(", append(reverse(mItems), [")\n"])));
  }
}

/** Interface item text for module `self` (or "" when it references no sibling interface names) */
/** @param {bigint} self @param {string} cbin @param {string} pbin @param {string} ibin @param {readonly unknown[]} ictx @returns {string} */
function xalXifTextFor(self, cbin, pbin, ibin, ictx) {
  return xalXifTextOf(xalXifModsFor(self, cbin, pbin, ibin, ictx), cbin, ictx);
}

/**
 * Interface item text from an already computed `xal-xif-mods-for` result, so a caller that also needs its
 * impl-helper names pays for the closure once.
 */
/** @param {readonly unknown[]} ms @param {string} cbin @param {readonly unknown[]} ictx @returns {string} */
function xalXifTextOf(ms, cbin, ictx) {
  const mods = al_at(ms, 0n);
  const snames = al_at(ms, 1n);
  const ustd = xalXifUstdScan(cbin, 0n, al_len(cbin), al_at(ictx, 4n), new Map());
  if (((xalListLen(mapKeys(mods)) === 0n) && (snames === null) && (xalListLen(mapKeys(ustd)) === 0n))) {
    return "";
  } else {
    const midx = xalXifSortFx(mapKeys(mods));
    const mItems = xalXifMetaItems(midx, al_at(ictx, 0n), null);
    const sItems = xalXifSigItems(snames, al_at(ictx, 2n), null);
    const uItems = xalXifUstdItems(xalSortStrList(mapKeys(ustd)), null);
    if (((mItems === null) && (sItems === null) && (uItems === null))) {
      return "";
    } else {
      return bytesConcat(cons("(", append(reverse(mItems), append(reverse(sItems), append(reverse(uItems), [")\n"])))));
    }
  }
}

/** Drop extern entries shadowed by a unit's own XIF1-declared generated or typed definitions. */
/** @template V @param {readonly [string, V][]} exts @param {XalStrSet} selfNames @param {readonly [string, V][]} acc @returns {readonly [string, V][]} */
function xalXifDropSelf(exts, selfNames, acc) {
  if ((exts === null)) {
    return reverse(acc);
  } else {
    return xalXifDropSelf(tail(exts), selfNames, (selfNames.has(head(head(exts))) ? acc : cons(head(exts), acc)));
  }
}

/** Combine per-unit structural declaration hashes into one manifest-wide hash for cache coherence. */
/** @param {XalVecList} sums @param {boolean} hasAny @param {XalStrList} acc @returns {string} */
function xalCollectGlobalDeclsH16(sums, hasAny, acc) {
  if ((sums === null)) {
    if (al_truthy(hasAny)) {
      return xalHash16Multi(reverse(acc));
    } else {
      return "";
    }
  } else {
    const dbin = al_at(head(sums), 7n);
    return xalCollectGlobalDeclsH16(tail(sums), (al_truthy(hasAny) ? hasAny : al_bool((al_len(dbin) > 0n))), cons(dbin, acc));
  }
}

/** Fold an ASCII uppercase byte to lowercase during fast defmacro prescanning. */
/** @param {bigint} c @returns {bigint} */
function xalMacTolower(c) {
  if (((c >= 65n) && (c <= 90n))) {
    return al_wrap((c + 32n));
  } else {
    return c;
  }
}

/** Check whether a byte terminates a Lisp symbol token during defmacro prescanning. */
/** @param {bigint} c @returns {boolean} */
function xalMacDelimP(c) {
  return (
    al_bool((c <= 32n)) ||
    (
      al_bool((c === 40n)) ||
      (
        al_bool((c === 41n)) ||
        (
          al_bool((c === 59n)) ||
          (
            al_bool((c === 34n)) ||
            (al_bool((c === 39n)) || (al_bool((c === 44n)) || al_bool((c === 96n))))
          )
        )
      )
    )
  );
}

/** Skip from ';' to the end of the line during defmacro prescanning using vectorized byte search. */
/** @param {string} s @param {bigint} i @param {bigint} n @returns {bigint} */
function xalMacSkipCmt(s, i, n) {
  const nl = bytesFindByte(s, i, 10n);
  if ((nl < 0n)) {
    return n;
  } else {
    return nl;
  }
}

/** Skip a double-quoted string literal (respecting backslash escapes) during defmacro prescanning. */
/** @param {string} s @param {bigint} i @param {bigint} n @returns {bigint} */
function xalMacSkipStr(s, i, n) {
  if ((i >= n)) {
    return n;
  } else {
    const c = al_at(s, i);
    if ((c === 34n)) {
      return al_wrap((i + 1n));
    } else if (((c === 92n) && (al_wrap((i + 1n)) < n))) {
      return xalMacSkipStr(s, al_wrap((i + 2n)), n);
    } else {
      return xalMacSkipStr(s, al_wrap((i + 1n)), n);
    }
  }
}

/** Test whether index i begins a delimiter-terminated case-insensitive 'defmacro' keyword. */
/** @param {string} s @param {bigint} i @param {bigint} n @returns {boolean} */
function xalMacMatchAtP(s, i, n) {
  return (
    (al_wrap((i + 8n)) <= n)
      ? (
        (xalMacTolower(al_at(s, i)) === 100n)
          ? (
            (xalMacTolower(al_at(s, al_wrap((i + 1n)))) === 101n)
              ? (
                (xalMacTolower(al_at(s, al_wrap((i + 2n)))) === 102n)
                  ? (
                    (xalMacTolower(al_at(s, al_wrap((i + 3n)))) === 109n)
                      ? (
                        (xalMacTolower(al_at(s, al_wrap((i + 4n)))) === 97n)
                          ? (
                            (xalMacTolower(al_at(s, al_wrap((i + 5n)))) === 99n)
                              ? (
                                (xalMacTolower(al_at(s, al_wrap((i + 6n)))) === 114n)
                                  ? (
                                    (xalMacTolower(al_at(s, al_wrap((i + 7n)))) === 111n)
                                      ? ((al_wrap((i + 8n)) === n) ? true : xalMacDelimP(al_at(s, al_wrap((i + 8n)))))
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

/** Decode a backslash escape inside a '|...|' escaped symbol during defmacro prescanning. */
/** @param {bigint} c @returns {bigint} */
function xalMacBarUnesc(c) {
  if ((c === 110n)) {
    return 10n;
  } else if ((c === 116n)) {
    return 9n;
  } else if ((c === 114n)) {
    return 13n;
  } else if ((c === 34n)) {
    return 34n;
  } else if ((c === 92n)) {
    return 92n;
  } else {
    return c;
  }
}

/** Return the expected lowercase ASCII byte at offset pos of 'defmacro'. */
/** @param {bigint} pos @returns {bigint} */
function xalMacDefmacroByte(pos) {
  if ((pos === 0n)) {
    return 100n;
  } else if ((pos === 1n)) {
    return 101n;
  } else if ((pos === 2n)) {
    return 102n;
  } else if ((pos === 3n)) {
    return 109n;
  } else if ((pos === 4n)) {
    return 97n;
  } else if ((pos === 5n)) {
    return 99n;
  } else if ((pos === 6n)) {
    return 114n;
  } else if ((pos === 7n)) {
    return 111n;
  } else {
    return -1n;
  }
}

/** Scan a '|...|' escaped symbol token to test whether its unescaped spelling is 'defmacro'. */
/** @param {string} s @param {bigint} idx @param {bigint} n @param {bigint} pos @param {boolean} ok @returns {[boolean, bigint]} */
function xalMacScanBar(s, idx, n, pos, ok) {
  if ((idx >= n)) {
    return cons(null, n);
  } else {
    const c = al_at(s, idx);
    if ((c === 124n)) {
      return cons((al_truthy(ok) ? al_bool((pos === 8n)) : null), al_wrap((idx + 1n)));
    } else if ((c === 92n)) {
      if ((al_wrap((idx + 1n)) >= n)) {
        return cons(null, n);
      } else {
        const uc = xalMacBarUnesc(al_at(s, al_wrap((idx + 1n))));
        const nok = (
          al_truthy(ok)
            ? (al_bool((pos < 8n)) && al_bool((xalMacTolower(uc) === xalMacDefmacroByte(pos))))
            : null
        );
        return xalMacScanBar(s, al_wrap((idx + 2n)), n, al_wrap((pos + 1n)), nok);
      }
    } else {
      const nok = (
        al_truthy(ok)
          ? (al_bool((pos < 8n)) && al_bool((xalMacTolower(c) === xalMacDefmacroByte(pos))))
          : null
      );
      return xalMacScanBar(s, al_wrap((idx + 1n)), n, al_wrap((pos + 1n)), nok);
    }
  }
}

/** Lexically scan source text (skipping comments and strings) for any plain or '|...|'-escaped defmacro. */
/** @param {string} s @param {bigint} i @param {bigint} n @param {boolean} prevDelim @returns {boolean} */
function xalMayHaveDefmacroLoop(s, i, n, prevDelim) {
  if ((i >= n)) {
    return null;
  } else {
    const c = al_at(s, i);
    if ((c === 59n)) {
      return xalMayHaveDefmacroLoop(s, xalMacSkipCmt(s, al_wrap((i + 1n)), n), n, true);
    } else if ((c === 34n)) {
      return xalMayHaveDefmacroLoop(s, xalMacSkipStr(s, al_wrap((i + 1n)), n), n, true);
    } else if ((al_truthy(prevDelim) && (c === 124n))) {
      const res = xalMacScanBar(s, al_wrap((i + 1n)), n, 0n, true);
      if (al_truthy(head(res))) {
        return true;
      } else {
        return xalMayHaveDefmacroLoop(s, tail(res), n, true);
      }
    } else if (al_truthy(xalMacDelimP(c))) {
      return xalMayHaveDefmacroLoop(s, al_wrap((i + 1n)), n, true);
    } else if ((al_truthy(prevDelim) && al_truthy(xalMacMatchAtP(s, i, n)))) {
      return true;
    } else {
      return xalMayHaveDefmacroLoop(s, al_wrap((i + 1n)), n, null);
    }
  }
}

/**
 * Rule out ordinary macro-free units with native byte search before the exact lexical scan.
 * A vertical bar keeps the slow path: escapes can spell defmacro without that byte substring.
 */
// local
/** @param {(string | null)} s @returns {boolean} */
function xalMayHaveDefmacroP(s) {
  return (
    al_truthy(s)
      ? (
        ((bytesFindByte(s, 0n, 124n) >= 0n) || (stringFind(stringDowncase(s), "defmacro", 0n) >= 0n))
          ? (() => {
            const n = al_len(s);
            return xalMayHaveDefmacroLoop(s, xalSkipShebang(s, n), n, true);
          })()
          : null
      )
      : null
  );
}

/** Check all TOCTOU-verified manifest sources (reusing in-memory src-map when present) to see if any unit contains a defmacro. */
/** @caps (!fs-ro !try) */
function xalAnyHasDefmacroLoopWith(fstats, srcMap) {
  if ((fstats === null)) {
    return [null, null];
  } else {
    const fs = head(fstats);
    const idx = al_at(fs, 0n);
    const p = al_at(fs, 1n);
    const h16 = al_at(fs, 4n);
    const cached = (al_truthy(srcMap) ? srcMap.get(idx) : null);
    const src = (al_truthy(cached) ? cached : xalReadMatchingSource(p, h16));
    if ((src === null)) {
      return [null, ("Source changed during XAO build: " + p)];
    } else if (al_truthy(xalMayHaveDefmacroP(src))) {
      return [true, null];
    } else {
      return xalAnyHasDefmacroLoopWith(tail(fstats), srcMap);
    }
  }
}

/** Check all TOCTOU-verified manifest sources to see if any unit contains a defmacro. */
/** @caps (!fs-ro !try) */
function xalAnyHasDefmacroLoop(fstats) {
  return xalAnyHasDefmacroLoopWith(fstats, null);
}

/** Read every manifest unit source (verified against its scan-time SHA-256), returning the digests and sources in order. */
/** @param {XalVecList} fstats @param {XalStrList} shasRev @param {XalStrList} srcsRev @caps (!fs-ro !try) */
function xalPackageUnitSrcsLoop(fstats, shasRev, srcsRev) {
  if ((fstats === null)) {
    return [reverse(shasRev), reverse(srcsRev), null];
  } else {
    const fs = head(fstats);
    const p = al_at(fs, 1n);
    const h16 = al_at(fs, 4n);
    const src = xalReadMatchingSource(p, h16);
    if ((src === null)) {
      return [null, null, ("Source changed during XAO build: " + p)];
    } else {
      return xalPackageUnitSrcsLoop(tail(fstats), cons(h16, shasRev), cons(src, srcsRev));
    }
  }
}

/** Extract all lowercase macro names defined inside parsed XAO macro prelude items, returning nil on non-standard items. */
function xalPreludeMacroNamesLoop(items, acc) {
  if ((items === null)) {
    return acc;
  } else {
    const it = head(items);
    if ((pairp(it) && symbolp(head(it)))) {
      const tag = stringDowncase(al_str(head(it)));
      if ((al_equal(tag, "xao-pre-item") &&
        pairp(tail(it)) &&
        pairp(tail(tail(it))) &&
        (tail(tail(tail(it))) === null))) {
        const form = nth(2n, it);
        if ((pairp(form) &&
          symbolp(head(form)) &&
          al_equal(stringDowncase(al_str(head(form))), "defmacro") &&
          pairp(tail(form)) &&
          symbolp(nth(1n, form)))) {
          return xalPreludeMacroNamesLoop(tail(items), mapPut(acc, stringDowncase(al_str(nth(1n, form))), true));
        } else {
          return xalPreludeMacroNamesLoop(tail(items), acc);
        }
      } else if ((al_equal(tag, "xao-pre-alias") ||
        (al_equal(tag, "xao-pre-types") && pairp(tail(it)) && (tail(tail(it)) === null)))) {
        return xalPreludeMacroNamesLoop(tail(items), acc);
      } else {
        return null;
      }
    } else {
      return null;
    }
  }
}

/** Parse cached macro prelude text into a lowercase macro-name set, or return nil to force conservative full expansion. */
/** @caps !try */
function xalPreludeMacroNames(preTxt) {
  const pr = xalDupParse(preTxt);
  if (al_truthy(head(pr))) {
    return xalPreludeMacroNamesLoop(tail(pr), new Map());
  } else {
    return null;
  }
}

/** Conservatively scan a unit's source for defmacro/module/import/__xam_* /escapes/control bytes or any macro name in pmset. */
function xalUnitNeedsMexpLoop(s, i, n, pmset) {
  if ((i >= n)) {
    return null;
  } else {
    const c = al_at(s, i);
    if (((c === 32n) || (c === 10n) || (c === 9n) || (c === 13n))) {
      return xalUnitNeedsMexpLoop(s, bytesSkipWs(s, al_wrap((i + 1n))), n, pmset);
    } else if ((c < 32n)) {
      return true;
    } else if ((c === 59n)) {
      return xalUnitNeedsMexpLoop(s, xalMacSkipCmt(s, al_wrap((i + 1n)), n), n, pmset);
    } else if ((c === 34n)) {
      return xalUnitNeedsMexpLoop(s, xalMacSkipStr(s, al_wrap((i + 1n)), n), n, pmset);
    } else if (((c === 124n) || (c === 92n))) {
      return true;
    } else if (al_truthy(xalPrescanDelimP(c))) {
      return xalUnitNeedsMexpLoop(s, al_wrap((i + 1n)), n, pmset);
    } else {
      const e = xalPrescanAtomEnd(s, i, n);
      if (((e < n) &&
        ((al_at(s, e) === 124n) ||
          (al_at(s, e) === 92n) ||
          ((al_at(s, e) < 32n) &&
            (!((al_at(s, e) === 9n) || (al_at(s, e) === 10n) || (al_at(s, e) === 13n))))))) {
        return true;
      } else {
        const tok = stringDowncase(al_sub(s, i, e));
        const tl = al_len(tok);
        if ((al_equal(tok, "defmacro") || al_equal(tok, "module") || al_equal(tok, "import"))) {
          return true;
        } else if (((tl >= 6n) && al_truthy(stringEqAt(tok, 0n, "__xam_")))) {
          return true;
        } else if (pmset.has(tok)) {
          return true;
        } else {
          return xalUnitNeedsMexpLoop(s, e, n, pmset);
        }
      }
    }
  }
}

/** Return true if a unit may require xa-xao-expand-unit against prelude macro set pmset (nil pmset forces conservative true). */
function xalUnitNeedsMexpP(src, pmset) {
  if (((pmset === null) || (src === null))) {
    return true;
  } else {
    const n = al_len(src);
    return xalUnitNeedsMexpLoop(src, xalSkipShebang(src, n), n, pmset);
  }
}

/** Compute the content-addressed cache path ('xme_<sha256>.xme') for one macro-expanded unit. */
/** @param {string} cacheDir @param {string} compKey @param {bigint} idx @param {string} srcSha @param {string} preSha @returns {string} */
function xalXmePath(cacheDir, compKey, idx, srcSha, preSha) {
  return xalPathJoin(cacheDir, ("xme_" + xalSha256MultiHex([compKey, "xme3", al_str(idx), srcSha, preSha]) + ".xme"));
}

/** Probe HMAC-authenticated .xme expanded units (skipping provably no-op units) and enqueue parallel 'mexp' jobs for misses. */
/** @param {XalVecList} fstats @param {XalStrList} srcShas @param {XalStrList} srcs @param {string} prePath @param {string} preSha @param {string} compKey @param {string} cacheDir @param {string} compilerBin @param {string} secret @param {XalStrSet} queued @param {XalVecList} jobsRev @param {readonly unknown[]} entriesRev @caps (!fs-ro !try) */
function xalXmeCollectLoop(fstats, srcShas, srcs, pmset, prePath, preSha, compKey, cacheDir, compilerBin, secret, queued, jobsRev, entriesRev) {
  if ((fstats === null)) {
    return [reverse(jobsRev), reverse(entriesRev)];
  } else {
    const fs = head(fstats);
    const idx = al_at(fs, 0n);
    const p = al_at(fs, 1n);
    const sz = al_at(fs, 2n);
    const h16 = al_at(fs, 4n);
    const srcSha = head(srcShas);
    const src = head(srcs);
    if ((!(al_truthy(xalUnitNeedsMexpP(src, pmset))))) {
      return xalXmeCollectLoop(tail(fstats), tail(srcShas), tail(srcs), pmset, prePath, preSha, compKey, cacheDir, compilerBin, secret, queued, jobsRev, cons(cons(null, fs), entriesRev));
    } else {
      const xp = xalXmePath(cacheDir, compKey, idx, srcSha, preSha);
      const need = (al_bool((!queued.has(xp))) && al_bool((!(al_truthy(xalAuthenticP(secret, xp))))));
      const queued2 = (al_truthy(need) ? mapPut(queued, xp, true) : queued);
      const jobs2 = (
        al_truthy(need)
          ? cons(
            [
              sym("mexp"),
              compilerBin,
              p,
              prePath,
              [cacheDir, idx, h16, srcSha, preSha, compKey],
              xp,
              sz,
              secret
            ],
            jobsRev
          )
          : jobsRev
      );
      return xalXmeCollectLoop(tail(fstats), tail(srcShas), tail(srcs), pmset, prePath, preSha, compKey, cacheDir, compilerBin, secret, queued2, jobs2, cons(cons(true, xp), entriesRev));
    }
  }
}

/**
 * Authenticate and hash cached .xme expanded units while collecting per-unit wave-defined macro and unqualified
 * import owners from each authenticated `.xme` header and passing skipped no-op unit fstats through directly.
 */
/** @param {readonly unknown[]} entries @param {string} secret @param {bigint} idx @param {XalStrList} pathsRev @param {XalVecList} fstatsRev @param {ReadonlyMap<string, bigint>} mowners @param {ReadonlyMap<string, bigint>} iowners @caps (!fs-ro !try) */
function xalXmeLoadFstats(entries, secret, idx, pathsRev, fstatsRev, mowners, iowners) {
  if ((entries === null)) {
    return [reverse(pathsRev), reverse(fstatsRev), mowners, iowners, null];
  } else {
    const ent = head(entries);
    if ((head(ent) === null)) {
      const fs = tail(ent);
      return xalXmeLoadFstats(tail(entries), secret, al_wrap((idx + 1n)), cons(al_at(fs, 1n), pathsRev), cons(fs, fstatsRev), mowners, iowners);
    } else {
      const xp = tail(ent);
      const txt = xalReadAuthentic(secret, xp);
      if ((txt === null)) {
        return [null, null, new Map(), new Map(), ("Cannot read cached macro expansion: " + xp)];
      } else {
        const meta = xalParseXmeMeta(txt);
        if ((meta === null)) {
          return [null, null, new Map(), new Map(), ("Malformed cached macro expansion metadata: " + xp)];
        } else {
          return xalXmeLoadFstats(tail(entries), secret, al_wrap((idx + 1n)), cons(xp, pathsRev), cons([idx, xp, al_len(txt), 0n, xalHash16(txt)], fstatsRev), xalPutOwner(head(meta), idx, mowners), xalPutOwner(tail(meta), idx, iowners));
        }
      }
    }
  }
}

/** When any manifest file has a defmacro, extract and cache the shared macro prelude (.xmp) and expand only affected units in parallel (.xme), reusing src-map when no macros exist; returns (values eff-paths eff-fstats eff-src-map pre-txt xme-mowners xme-iowners err). */
/** @caps (!io !fs !exec !actors !try) */
function xalPrepareMacroFstatsWith(userPaths, fstats, srcMap, compKey, cacheDir, compilerBin, secret, nw) {
  const [hasMac, herr] = xalAnyHasDefmacroLoopWith(fstats, srcMap);
  if (al_truthy(herr)) {
    return [null, null, null, "", new Map(), new Map(), herr];
  } else if ((hasMac === null)) {
    return [userPaths, fstats, srcMap, "", new Map(), new Map(), null];
  } else {
    const [effP, effF, preTxt, xmeM, xmeI, err] = xalPrepareMacroFstats(userPaths, fstats, compKey, cacheDir, compilerBin, secret, nw);
    return [effP, effF, null, preTxt, xmeM, xmeI, err];
  }
}

/**
 * Path of the authenticated memo of the macro prelude extracted from one exact ordered list of unit sources: the
 * extraction is a pure function of the compiler and those sources, so a plan miss over unchanged sources (warm objects)
 * skips re-parsing every unit in a compiler process.
 */
/** @param {string} cacheDir @param {string} compKey @param {XalStrList} srcShas @returns {string} */
function xalPreludeMemoPath(cacheDir, compKey, srcShas) {
  return xalPathJoin(cacheDir, ("xmq_" + xalSha256MultiHex(cons(compKey, cons("xmpq1", srcShas))) + ".xmq"));
}

/** Package the unit sources (one quoted string per unit, in manifest order) as the macro-prelude extractor's input. */
/** @param {XalStrList} srcs @param {XalStrList} acc @returns {string} */
function xalPackageAllSrc(srcs, acc) {
  if ((srcs === null)) {
    return bytesConcat(reverse(acc));
  } else {
    return xalPackageAllSrc(tail(srcs), cons("\n", cons(formatSexp(head(srcs)), acc)));
  }
}

/**
 * Run the compiler's whole-manifest macro-prelude extraction over the packaged unit sources, returning
 * (values prelude-text nil) or (values nil error).
 */
/** @param {XalStrList} srcs @param {string} compilerBin @param {string} cacheDir @param {string} ts @caps (!fs !exec !try) */
function xalExtractMacroPrelude(srcs, compilerBin, cacheDir, ts) {
  const allTmp = xalPathJoin(cacheDir, (".tmp_mall_" + ts + ".aln"));
  const preTmp = xalPathJoin(cacheDir, (".tmp_mpre_out_" + ts + ".aln"));
  const wr = xaTry(
    (() => {
      return bytesWriteFile(xalPackageAllSrc(srcs, null), allTmp, 420n);
    })
  );
  if ((!(al_eq(al_at(wr, 0n), sym("ok"))))) {
    sysUnlink(allTmp);
    return [null, ("Failed writing macro prelude input: " + al_at(wr, 1n))];
  } else {
    const res = sysExec(
      [
        compilerBin,
        "--call",
        "xa-xao-macro-prelude-srcs",
        "--aln-file-arg",
        allTmp,
        "--format-program",
        "--out",
        preTmp
      ],
      ""
    );
    const rc = head(res);
    sysUnlink(allTmp);
    if ((!(rc === 0n))) {
      sysUnlink(preTmp);
      return [null, bytesConcat(
        [
          "Compiler failed extracting manifest macro prelude (rc=",
          al_str(rc),
          "):\nstdout: ",
          xalTailStr(head(tail(res)), 800n),
          "\nstderr: ",
          xalTailStr(nth(2n, res), 800n)
        ]
      )];
    } else {
      const st = sysStat(preTmp);
      if (((st === null) || (head(st) < 0n))) {
        sysUnlink(preTmp);
        return [null, "Compiler produced no macro prelude output"];
      } else {
        const rd = (
          (head(st) === 0n)
            ? [sym("ok"), ""]
            : xaTry(
              (() => {
                return readFile(preTmp);
              })
            )
        );
        sysUnlink(preTmp);
        if ((!(al_eq(al_at(rd, 0n), sym("ok"))))) {
          return [null, ("Failed reading macro prelude output: " + al_at(rd, 1n))];
        } else if ((!(al_eq(al_at(tryParseLisp(al_at(rd, 1n)), 0n), sym("ok"))))) {
          return [null, "Compiler produced malformed manifest macro prelude"];
        } else {
          return [al_at(rd, 1n), null];
        }
      }
    }
  }
}

/** Cache the extracted prelude (.xmp) and expand only the units that use its macros (.xme), in parallel. */
/** @param {string} preTxt @param {XalStrList} userPaths @param {XalVecList} fstats @param {XalStrList} srcShas @param {XalStrList} srcs @param {string} compKey @param {string} cacheDir @param {string} compilerBin @param {string} secret @param {bigint} nw @param {string} ts @caps (!io !fs !exec !actors !try) */
function xalMacroFstatsFromPrelude(preTxt, userPaths, fstats, srcShas, srcs, compKey, cacheDir, compilerBin, secret, nw, ts) {
  if ((al_len(preTxt) === 0n)) {
    return [userPaths, fstats, "", new Map(), new Map(), null];
  } else {
    const preSha = xalSha256MultiHex([compKey, "xmac2", preTxt]);
    const prePath = xalPathJoin(cacheDir, ("xmp_" + preSha + ".xmp"));
    const existingPre = xalReadAuthentic(secret, prePath);
    const preRes = (
      ((!(existingPre === null)) && al_equal(existingPre, preTxt))
        ? [sym("ok"), true]
        : xaTry(
          (() => {
            return xalAtomicWriteAuthTs(secret, preTxt, prePath, 420n, "xmp", ts);
          })
        )
    );
    if ((!(al_eq(al_at(preRes, 0n), sym("ok"))))) {
      xalCleanupAtomicTmps(prePath, "xmp", ts);
      return [null, null, "", new Map(), new Map(), ("Failed writing macro prelude cache: " + prePath + " (" + al_at(preRes, 1n) + ")")];
    } else if ((!(al_truthy(al_at(preRes, 1n))))) {
      return [null, null, "", new Map(), new Map(), ("Failed writing macro prelude cache: " + prePath)];
    } else {
      const pmset = xalPreludeMacroNames(preTxt);
      const [jobs, entries] = xalXmeCollectLoop(fstats, srcShas, srcs, pmset, prePath, preSha, compKey, cacheDir, compilerBin, secret, new Map(), null, null);
      const jerr = xalRunCompileJobs(jobs, nw);
      if (al_truthy(jerr)) {
        return [null, null, "", new Map(), new Map(), jerr];
      } else {
        const [effPaths, effFstats, xmeM, xmeI, lerr] = xalXmeLoadFstats(entries, secret, 0n, null, null, new Map(), new Map());
        if (al_truthy(lerr)) {
          return [null, null, "", new Map(), new Map(), lerr];
        } else {
          return [effPaths, effFstats, preTxt, xmeM, xmeI, null];
        }
      }
    }
  }
}

/**
 * When any manifest file has a defmacro, extract (or reuse the memoized) shared macro prelude (.xmp) and expand only
 * affected units in parallel (.xme).
 */
/** @param {XalStrList} userPaths @param {XalVecList} fstats @param {string} compKey @param {string} cacheDir @param {string} compilerBin @param {string} secret @param {bigint} nw @caps (!io !fs !exec !actors !try) */
function xalPrepareMacroFstats(userPaths, fstats, compKey, cacheDir, compilerBin, secret, nw) {
  const [hasMac, herr] = xalAnyHasDefmacroLoop(fstats);
  if (al_truthy(herr)) {
    return [null, null, "", new Map(), new Map(), herr];
  } else if ((hasMac === null)) {
    return [userPaths, fstats, "", new Map(), new Map(), null];
  } else {
    const [srcShas, srcs, cerr] = xalPackageUnitSrcsLoop(fstats, null, null);
    if (al_truthy(cerr)) {
      return [null, null, "", new Map(), new Map(), cerr];
    } else {
      const ts = al_str(sysTimeNs());
      const memoPath = xalPreludeMemoPath(cacheDir, compKey, srcShas);
      const memo = xalReadAuthentic(secret, memoPath);
      if ((!(memo === null))) {
        return xalMacroFstatsFromPrelude(memo, userPaths, fstats, srcShas, srcs, compKey, cacheDir, compilerBin, secret, nw, ts);
      } else {
        const [preTxt, perr] = xalExtractMacroPrelude(srcs, compilerBin, cacheDir, ts);
        if (al_truthy(perr)) {
          return [null, null, "", new Map(), new Map(), perr];
        } else {
          const mw = xaTry(
            (() => {
              return xalAtomicWriteAuthTs(secret, preTxt, memoPath, 420n, "xmq", ts);
            })
          );
          if ((al_eq(al_at(mw, 0n), sym("ok")) && al_truthy(al_at(mw, 1n)))) {
            null;
          } else {
            xalCleanupAtomicTmps(memoPath, "xmq", ts);
          }
          return xalMacroFstatsFromPrelude(preTxt, userPaths, fstats, srcShas, srcs, compKey, cacheDir, compilerBin, secret, nw, ts);
        }
      }
    }
  }
}

/** Compute each unit's obj-id, externs + XIF1 slice, and content cache key, keeping authenticated hit .xao2 bytes in raws-map and queuing parallel 'user' compile jobs for misses. */
/** @caps (!fs-ro !try) */
function xalPlanUserObjs(origPaths, paths, hashes, sizes, sums, idx, compilerBin, compilerKey, cacheDir, secret, gmap, umap, cmap, modSigMap, globalDeclsH16, ictx, tgtTag, usedIds, x2pathsRev, jobsRev, uhits, umisses, rawsMap) {
  if ((paths === null)) {
    return [reverse(x2pathsRev), reverse(jobsRev), uhits, umisses, rawsMap];
  } else {
    const origPath = head(origPaths);
    const srcPath = head(paths);
    const srcH16 = head(hashes);
    const srcSz = head(sizes);
    const sum_2 = head(sums);
    const baseId = ("o" + xalHash8(origPath) + "_");
    const objId = (usedIds.has(baseId) ? (baseId + al_str(idx) + "_") : baseId);
    const nused = mapPut(usedIds, objId, true);
    const cbin = al_at(sum_2, 5n);
    const pbin = al_at(sum_2, 10n);
    const ibin = al_at(sum_2, 6n);
    const xms = xalXifModsFor(idx, cbin, pbin, ibin, ictx);
    const xcbin = ((al_len(al_at(xms, 2n)) === 0n) ? cbin : (cbin + al_at(xms, 2n)));
    const extsRaw = (
      (al_len(ibin) === 0n)
        ? xalCollectExternsBin(xcbin, 0n, al_len(xcbin), gmap, umap, cmap, null)
        : (() => {
          const selfSigs = xalCollectTbinSet(al_at(sum_2, 4n), 0n, al_len(al_at(sum_2, 4n)), new Map());
          const em0 = xalCollectExternsMap(xcbin, 0n, al_len(xcbin), gmap, umap, cmap, new Map());
          const em1 = xalCollectImportExterns(ibin, 0n, al_len(ibin), modSigMap, selfSigs, em0);
          return xalMapToAlist(mapKeys(em1), em1, null);
        })()
    );
    const selfrec = (al_at(ictx, 0n)).get(idx);
    const exts = xalSortByCarStr(xalXifDropSelf(extsRaw, xalXifSelfNames(al_at(selfrec, 2n), new Map()), null));
    const extBytes = (xalFormatExterns(exts) + xalXifItemsWithPins(xalXifTextOf(xms, cbin, ictx), xalXifPinFor(ictx, idx)));
    const keyParts = (
      (al_len(globalDeclsH16) === 0n)
        ? [compilerKey, "xif5", objId, srcH16, extBytes]
        : [compilerKey, "xif5", objId, srcH16, extBytes, globalDeclsH16]
    );
    const key16 = xalHash16Multi(keyParts);
    const rawStem = xalStripExt(xalPathBasename(origPath));
    const stem = xalSafeStem(rawStem, ("eng" + al_str(idx)));
    const x2path = xalPathJoin(cacheDir, (stem + "_" + key16 + ".xao2"));
    const rawHit = xalReadAuthentic(secret, x2path);
    if (al_truthy(rawHit)) {
      return xalPlanUserObjs(tail(origPaths), tail(paths), tail(hashes), tail(sizes), tail(sums), al_wrap((idx + 1n)), compilerBin, compilerKey, cacheDir, secret, gmap, umap, cmap, modSigMap, globalDeclsH16, ictx, tgtTag, nused, cons(x2path, x2pathsRev), jobsRev, al_wrap((uhits + 1n)), umisses, mapPut(rawsMap, x2path, rawHit));
    } else {
      const tcMode = (pairp(tgtTag) ? tail(tgtTag) : "");
      const realTgt = (pairp(tgtTag) ? head(tgtTag) : tgtTag);
      const job = [
        sym("user"),
        compilerBin,
        srcPath,
        objId,
        [stem, extBytes, cacheDir, idx, srcH16, origPath, realTgt, tcMode],
        x2path,
        srcSz,
        secret
      ];
      return xalPlanUserObjs(tail(origPaths), tail(paths), tail(hashes), tail(sizes), tail(sums), al_wrap((idx + 1n)), compilerBin, compilerKey, cacheDir, secret, gmap, umap, cmap, modSigMap, globalDeclsH16, ictx, tgtTag, nused, cons(x2path, x2pathsRev), cons(job, jobsRev), uhits, al_wrap((umisses + 1n)), rawsMap);
    }
  }
}

/** Plan all manifest user .xao2 objects using merged signatures, module index, global decl hash, and XIF1 context, returning hit raw bytes in raws-map. */
/** @caps (!fs-ro !try) */
function xalPlanAllObjs(origPaths, paths, hashes, sizes, sums, cfg, rawsMap) {
  const gmap = al_at(cfg, 3n);
  const umap = al_at(cfg, 4n);
  const cmap = al_at(cfg, 5n);
  const tgtTag = al_vec_get_or(cfg, 8n, null);
  const modSigMap = xalBuildModSigMap(sums, gmap, umap, cmap);
  const gdecls = xalCollectGlobalDeclsH16(sums, null, null);
  const r = xalPlanUserObjs(origPaths, paths, hashes, sizes, sums, 0n, al_at(cfg, 0n), al_at(cfg, 1n), al_at(cfg, 2n), al_at(cfg, 6n), gmap, umap, cmap, modSigMap, gdecls, al_at(cfg, 7n), tgtTag, new Map(), null, null, 0n, 0n, rawsMap);
  return [al_at(r, 0n), al_at(r, 1n), al_at(r, 2n), al_at(r, 3n), al_at(r, 4n)];
}

/** Convert nanoseconds to rounded tenths of a millisecond for build timing summaries. */
/** @param {bigint} ns @returns {bigint} */
function xalNsToMs10(ns) {
  return al_wrap(al_div(al_wrap((ns + 50000n)), 100000n));
}

/** Format tenths of a millisecond as '<whole>.<frac>'. */
/** @param {bigint} ms10 @returns {string} */
function xalFmtMs10(ms10) {
  return (al_str(al_wrap(al_div(ms10, 10n))) + "." + al_str(al_mod(ms10, 10n)));
}

/** Clean up an unused preflight staging directory when a build aborts before ELF publication. */
/** @caps !exec */
function xalCleanupStageInfo(stageInfo) {
  if ((al_truthy(stageInfo) && al_eq(al_at(stageInfo, 0n), sym("stage")))) {
    return xalRmEmptyStage(al_at(stageInfo, 1n));
  } else {
    return null;
  }
}

/** Shared load+link tail for both plan-hit fast path and full incremental build path */
/** @caps (!io !fs !exec !actors !try) */
function xalFinishBuildStaged(allX2s, verifiedRaws, rawsMap, meta, tTot0, scanNs, compNs, stageInfo) {
  const outElf = al_at(meta, 0n);
  const manifestPath = al_at(meta, 1n);
  const compilerBin = al_at(meta, 2n);
  const cacheDir = al_at(meta, 3n);
  const nUser = al_at(meta, 4n);
  const includeStdlib = al_at(meta, 5n);
  const hits = al_at(meta, 6n);
  const missesTot = al_at(meta, 7n);
  const uhits = al_at(meta, 8n);
  const umisses = al_at(meta, 9n);
  const rtHit = al_at(meta, 10n);
  const stdHit = al_at(meta, 11n);
  const nw = al_at(meta, 12n);
  const bssSize = al_at(meta, 13n);
  const tLoad0 = sysTimeNs();
  const effStage = (
    (al_truthy(stageInfo) && al_eq(al_at(stageInfo, 0n), sym("priv")))
      ? [sym("priv"), al_at(stageInfo, 1n), al_str(sysTimeNs())]
      : stageInfo
  );
  const [loaded, lerr] = xalLoadXao2SeqMap(al_at(meta, 14n), allX2s, verifiedRaws, rawsMap, null);
  if (al_truthy(lerr)) {
    xalCleanupStageInfo(stageInfo);
    return [null, lerr];
  } else {
    const rtObj = mapPut(head(loaded), 2n, true);
    const allObjs = cons(rtObj, tail(loaded));
    const loadNs = al_wrap((sysTimeNs() - tLoad0));
    const tLink0 = sysTimeNs();
    const [lstats, lkerr] = xalLinkXaoObjectsStaged(allObjs, outElf, bssSize, nw, effStage);
    if (al_truthy(lkerr)) {
      xalCleanupStageInfo(stageInfo);
      return [null, lkerr];
    } else {
      const linkNs = al_wrap((sysTimeNs() - tLink0));
      const totNs = al_wrap((sysTimeNs() - tTot0));
      return [[
        outElf,
        manifestPath,
        compilerBin,
        cacheDir,
        xalListLen(allObjs),
        nUser,
        includeStdlib,
        hits,
        missesTot,
        uhits,
        umisses,
        rtHit,
        stdHit,
        xalNsToMs10(scanNs),
        xalNsToMs10(compNs),
        xalNsToMs10(loadNs),
        xalNsToMs10(linkNs),
        xalNsToMs10(totNs),
        al_at(lstats, 1n),
        al_at(lstats, 2n),
        al_at(lstats, 3n),
        al_at(lstats, 5n),
        al_at(lstats, 6n),
        al_at(lstats, 7n),
        al_at(lstats, 8n)
      ], null];
    }
  }
}

/** Shared load+link tail without preflight staging info. */
/** @caps (!io !fs !exec !actors !try) */
function xalFinishBuild(allX2s, verifiedRaws, meta, tTot0, scanNs, compNs) {
  return xalFinishBuildStaged(allX2s, verifiedRaws, null, meta, tTot0, scanNs, compNs, null);
}

/**
 * Main incremental build entry: returns (values stats-vec err-or-nil)
 * Reap temp files orphaned by a killed link: ONLY regular, user-owned, non-symlink files named
 * `.tmp_*` directly inside the validated cache dir and older than ALIEN_XAO_TMP_AGE_MIN minutes
 * (default 60; a non-numeric value falls back to 60). Live links keep their temps younger than that.
 */
/** @returns {string} */
function xalReapStaleTmpsScript() {
  return ("age=${ALIEN_XAO_TMP_AGE_MIN:-60}; case \"$age\" in ''|*[!0-9]*) age=60;; esac; " + "/usr/bin/find \"$directory\" -ignore_readdir_race -mindepth 1 -maxdepth 1 -type f -user \"$me\" " + "-name '.tmp_*' -mmin \"+$age\" -delete 2>/dev/null || true; ");
}

/**
 * Remove cache files of the pre-SHA-256 formats (exact names this tool used to generate, never produced by
 * the current formats): `_sigs_v1..v5.bin`, `_plan_v1.bin`, `<stem>_<16 hex>.xao2` (current objects carry a 64-hex
 * key, so the last `_` is followed by 64 hex digits and cannot match), `xif_<16 hex>.xif`, `xme_<16 hex>.xme`.
 * Every file this tool ever wrote carries an HMAC sidecar `<file>.mac`, so a name match alone is not enough: an
 * old-format file is removed ONLY together with its regular, user-owned, non-symlink sidecar (look-alike user files
 * without a sidecar stay), and an old-format sidecar whose data file is gone is removed as an orphan.
 * Regular, user-owned, non-symlink files directly inside the validated cache dir only.
 */
/** @returns {string} */
function xalReapOldFormatScript() {
  return ("/usr/bin/find \"$directory\" -ignore_readdir_race -mindepth 1 -maxdepth 1 -type f -user \"$me\" " + "-regextype posix-extended -regex '.*/(_sigs_v[1-5][.]bin|_plan_v1[.]bin|[^/]+_[0-9a-f]{16}[.]xao2|xif_[0-9a-f]{16}[.]xif|xme_[0-9a-f]{16}[.]xme)([.]mac)?' " + "-exec /bin/sh -c 'for f; do case \"$f\" in " + "*.mac) d=${f%.mac}; if [ ! -e \"$d\" ] && [ ! -L \"$d\" ]; then /bin/rm -f -- \"$f\"; fi;; " + "*) m=\"$f.mac\"; if [ -f \"$m\" ] && [ ! -L \"$m\" ] && [ -O \"$m\" ]; then /bin/rm -f -- \"$f\" \"$m\"; fi;; " + "esac; done' _ {} + 2>/dev/null || true; ");
}

/** Return true if string `s` contains `rem` consecutive lowercase hex bytes starting at `i`. */
function xalHexRunP(s, i, rem) {
  if ((rem <= 0n)) {
    return true;
  } else {
    const b = al_at(s, i);
    if ((((b >= 48n) && (b <= 57n)) || ((b >= 97n) && (b <= 102n)))) {
      return xalHexRunP(s, al_wrap((i + 1n)), al_wrap((rem - 1n)));
    } else {
      return null;
    }
  }
}

/** Return true if `s` has `_<16 lowercase hex>` immediately before `end` (matching legacy 16-hex cache keys, not 64-hex SHA-256 keys). */
function xalLegacyHex16BeforeP(s, end) {
  return (
    (end >= 18n)
      ? ((al_at(s, al_wrap((end - 17n))) === 95n) ? xalHexRunP(s, al_wrap((end - 16n)), 16n) : null)
      : null
  );
}

/** Test whether a filename matches a pre-SHA-256 legacy cache file (_sigs_v1..5, _plan_v1, or _<16 hex>.{xao2,xif,xme}[.mac]). */
function xalMayBeLegacyEntryP(name) {
  const n = al_len(name);
  if (((n >= 12n) &&
    al_truthy(stringEqAt(name, 0n, "_sigs_v")) &&
    (al_at(name, 7n) >= 49n) &&
    (al_at(name, 7n) <= 53n))) {
    return true;
  } else if (((n >= 12n) && al_truthy(stringEqAt(name, 0n, "_plan_v1.bin")))) {
    return true;
  } else if (((n >= 23n) && al_truthy(stringEqAt(name, al_wrap((n - 5n)), ".xao2")))) {
    return xalLegacyHex16BeforeP(name, al_wrap((n - 5n)));
  } else if (((n >= 27n) && al_truthy(stringEqAt(name, al_wrap((n - 9n)), ".xao2.mac")))) {
    return xalLegacyHex16BeforeP(name, al_wrap((n - 9n)));
  } else if (((n >= 22n) && al_truthy(stringEqAt(name, al_wrap((n - 4n)), ".xif")))) {
    return xalLegacyHex16BeforeP(name, al_wrap((n - 4n)));
  } else if (((n >= 26n) && al_truthy(stringEqAt(name, al_wrap((n - 8n)), ".xif.mac")))) {
    return xalLegacyHex16BeforeP(name, al_wrap((n - 8n)));
  } else if (((n >= 22n) && al_truthy(stringEqAt(name, al_wrap((n - 4n)), ".xme")))) {
    return xalLegacyHex16BeforeP(name, al_wrap((n - 4n)));
  } else if (((n >= 26n) && al_truthy(stringEqAt(name, al_wrap((n - 8n)), ".xme.mac")))) {
    return xalLegacyHex16BeforeP(name, al_wrap((n - 8n)));
  } else {
    return null;
  }
}

/** Scan sys-readdir entries of a cache directory to decide whether stale-.tmp_ or legacy-format reaping is needed. */
function xalScanReapNeedsLoop(ents, needTmp, needOld) {
  if (((ents === null) || (al_truthy(needTmp) && al_truthy(needOld)))) {
    return [needTmp, needOld];
  } else {
    const nm = head(ents);
    const nt = (al_truthy(needTmp) ? needTmp : ((al_len(nm) >= 5n) ? stringEqAt(nm, 0n, ".tmp_") : null));
    const no = (al_truthy(needOld) ? needOld : xalMayBeLegacyEntryP(nm));
    return xalScanReapNeedsLoop(tail(ents), nt, no);
  }
}

/** Inspect a directory natively with sys-readdir to skip unnecessary reap find subprocesses on clean caches. */
/** @caps (!fs-ro !try) */
function xalCacheReapNeeds(dir) {
  const rd = xaTry(
    (() => {
      return sysReaddir(dir);
    })
  );
  if (al_eq(al_at(rd, 0n), sym("ok"))) {
    return xalScanReapNeedsLoop(al_at(rd, 1n), null, null);
  } else {
    return [true, true];
  }
}

/**
 * POSIX shell snippet verifying every direct child of $directory is a regular, user-owned, non-group/world-writable, nlink==1 file
 * using one batched stat call (<=200 entries) with automatic /usr/bin/find fallback for large directories or concurrent races.
 */
function xalCheckCacheEntriesScript() {
  return ("_ce_find() { bad=$(/usr/bin/find \"$directory\" -ignore_readdir_race -mindepth 1 -maxdepth 1 " + "\\( ! -type f -o ! -uid \"$me\" -o -perm /022 -o -links +1 \\) -print -quit); [ -z \"$bad\" ]; }; " + "set --; _cnt=0; _over=0; " + "for _e in \"$directory\"/* \"$directory\"/.[!.]* \"$directory\"/..?*; do " + "[ -e \"$_e\" ] || [ -L \"$_e\" ] || continue; " + "_cnt=$((_cnt+1)); if [ \"$_cnt\" -gt 200 ]; then _over=1; break; fi; " + "set -- \"$@\" \"$_e\"; done; " + "if [ \"$_over\" -eq 1 ]; then _ce_find; " + "elif [ $# -gt 0 ]; then " + "if _cs=$(/usr/bin/stat -c '%u %a %h %F' -- \"$@\" 2>/dev/null); then " + "_nl=$(printf '\\n_'); _nl=${_nl%_}; " + "set -f; IFS=$_nl; for _ln in $_cs; do " + "_eu=${_ln%% *}; _r=${_ln#* }; _ea=${_r%% *}; _r=${_r#* }; _eh=${_r%% *}; _ef=${_r#* }; " + "[ \"$_eu\" = \"$me\" ] && [ $((0$_ea & 022)) -eq 0 ] && [ \"$_eh\" = 1 ] && " + "{ [ \"$_ef\" = 'regular file' ] || [ \"$_ef\" = 'regular empty file' ]; } || exit 1; " + "done; unset IFS; set +f; else _ce_find; fi; fi; ");
}

/** Tail-recursively scan a string for disallowed ASCII control bytes (NUL..US or DEL). */
function xalHasBadCtrlLoop(s, i, n) {
  if ((i >= n)) {
    return null;
  } else if (((al_at(s, i) < 32n) || (al_at(s, i) === 127n))) {
    return true;
  } else {
    return xalHasBadCtrlLoop(s, al_wrap((i + 1n)), n);
  }
}

/** Return true if a path contains unsafe ASCII control bytes. */
function xalHasBadCtrlP(s) {
  if ((s === null)) {
    return null;
  } else {
    return xalHasBadCtrlLoop(s, 0n, al_len(s));
  }
}

/** Check whether a path is non-empty and begins with '/'. */
function xalAbsPathP(p) {
  return (al_bool((!(p === null))) && (al_bool((al_len(p) > 0n)) && al_bool((al_at(p, 0n) === 47n))));
}

/** Check whether a path segment list contains "." or ".." dot segments. */
function xalHasDotSegP(segs) {
  if ((segs === null)) {
    return null;
  } else if ((al_equal(head(segs), ".") || al_equal(head(segs), ".."))) {
    return true;
  } else {
    return xalHasDotSegP(tail(segs));
  }
}

/**
 * Check via sys-lstat whether a path entry itself is a symbolic link (S_IFLNK); an entry that cannot be probed
 * (EACCES, ENOTDIR, ELOOP) counts as one, so prefix walks over user-supplied cache paths fail closed.
 */
/** @caps (!fs-ro !try) */
function xalLstatSymlinkP(p) {
  const st = xalLstatOrErr(p);
  return (
    al_eq(st, sym("err")) ||
    (al_bool((!(st === null))) && al_bool(((nth(2n, st) & 61440n) === 40960n)))
  );
}

/** Check via sys-stat whether a path exists and resolves to a directory. */
/** @caps (!fs-ro !try) */
function xalDirP(p) {
  const st = xalStatQuiet(p);
  return (al_bool((!(st === null))) && al_bool((!(nth(3n, st) === null))));
}

/** Compare needle bytes against haystack starting at byte offset pos. */
function xalMatchAtLoop(hay, pos, needle, j, nlen) {
  if ((j >= nlen)) {
    return true;
  } else if ((al_at(hay, al_wrap((pos + j))) === al_at(needle, j))) {
    return xalMatchAtLoop(hay, pos, needle, al_wrap((j + 1n)), nlen);
  } else {
    return null;
  }
}

/** Scan NUL-delimited KEY=VAL entries in /proc/self/environ for an exact variable name match. */
function xalProcEnvFindLoop(buf, pos, n, name, nlen) {
  if ((pos >= n)) {
    return null;
  } else {
    const nul = bytesFindByte(buf, pos, 0n);
    const end = ((nul < 0n) ? n : nul);
    const elen = al_wrap((end - pos));
    if (((elen > nlen) &&
      (al_at(buf, al_wrap((pos + nlen))) === 61n) &&
      al_truthy(xalMatchAtLoop(buf, pos, name, 0n, nlen)))) {
      return cons(true, al_sub(buf, al_wrap((pos + al_wrap((nlen + 1n)))), end));
    } else {
      return xalProcEnvFindLoop(buf, al_wrap((end + 1n)), n, name, nlen);
    }
  }
}

/** Look up an environment variable via /proc/self/environ without forking, falling back to /bin/sh if procfs is absent. */
/** @caps (!fs-ro !exec !try) */
function xalGetenv(name) {
  const pr = xaTry(
    (() => {
      return readFile("/proc/self/environ");
    })
  );
  if (al_eq(al_at(pr, 0n), sym("ok"))) {
    const buf = al_at(pr, 1n);
    const hit = xalProcEnvFindLoop(buf, 0n, al_len(buf), name, al_len(name));
    if ((hit === null)) {
      return null;
    } else {
      return tail(hit);
    }
  } else {
    const shCmd = "case \"$1\" in ''|[!A-Za-z_]*|*[!A-Za-z0-9_]*) exit 2;; esac; eval \"if [ \\\"\\${$1+x}\\\" = x ]; then printf '%s' \\\"\\$$1\\\"; exit 0; else exit 1; fi\"";
    const ex = sysExec(["/bin/sh", "-c", shCmd, "_", name], "");
    if ((nth(0n, ex) === 0n)) {
      return nth(1n, ex);
    } else {
      return null;
    }
  }
}

/** Read physical current working directory via sys-getcwd under xa-try, returning nil on failure. */
/** @caps (!fs-ro !try) */
function xalCurrentDir() {
  const r = xaTry(
    (() => {
      return sysGetcwd();
    })
  );
  if ((al_eq(al_at(r, 0n), sym("ok")) && al_truthy(xalAbsPathP(al_at(r, 1n))))) {
    return al_at(r, 1n);
  } else {
    return null;
  }
}

/**
 * Iteratively resolve path segments via sys-lstat and sys-readlink up to 40 symlink hops (matching readlink -f);
 * a component that cannot be probed resolves to nil like a missing one.
 */
/** @caps (!fs-ro !try) */
function xalRealpathFLoop(cur, segs, hops, wantDir) {
  if ((hops > 40n)) {
    return null;
  } else if ((segs === null)) {
    if ((al_truthy(wantDir) &&
      al_truthy((() => {
        const st = xalLstatQuiet(cur);
        return (al_bool((st === null)) || al_bool((nth(3n, st) === null)));
      })()))) {
      return null;
    } else {
      return cur;
    }
  } else {
    const seg = head(segs);
    const rem = tail(segs);
    if ((al_equal(seg, "") || al_equal(seg, "."))) {
      return xalRealpathFLoop(cur, rem, hops, wantDir);
    } else if (al_equal(seg, "..")) {
      const cst = xalLstatQuiet(cur);
      if (((cst === null) || (nth(3n, cst) === null))) {
        return null;
      } else {
        return xalRealpathFLoop(xalAbsParent(cur), rem, hops, wantDir);
      }
    } else {
      const next = (al_equal(cur, "/") ? ("/" + seg) : (cur + "/" + seg));
      const st = xalLstatQuiet(next);
      if (((!(st === null)) && ((nth(2n, st) & 61440n) === 40960n))) {
        const tgt = xalReadlinkQuiet(next);
        if (((tgt === null) || (al_len(tgt) === 0n) || al_truthy(xalHasBadCtrlP(tgt)))) {
          return null;
        } else {
          const ttrail = (al_bool((al_len(tgt) > 1n)) && al_bool((al_at(tgt, al_wrap((al_len(tgt) - 1n))) === 47n)));
          const nwant = ((rem === null) ? (al_truthy(wantDir) ? wantDir : ttrail) : wantDir);
          const tsegs = xalSplitSegs(tgt);
          const base = (al_truthy(xalAbsPathP(tgt)) ? "/" : cur);
          return xalRealpathFLoop(base, append(tsegs, rem), al_wrap((hops + 1n)), nwant);
        }
      } else if ((rem === null)) {
        if ((al_truthy(wantDir) && ((st === null) || (nth(3n, st) === null)))) {
          return null;
        } else {
          return next;
        }
      } else if (((!(st === null)) && (!(nth(3n, st) === null)))) {
        return xalRealpathFLoop(next, rem, hops, wantDir);
      } else {
        return null;
      }
    }
  }
}

/** Resolve canonical absolute path via native syscalls without forking, or return nil on failure. */
/** @caps (!fs-ro !try) */
function xalRealpathF(path) {
  if (((path === null) || (al_len(path) === 0n) || al_truthy(xalHasBadCtrlP(path)))) {
    return null;
  } else {
    const wantDir = (al_bool((al_len(path) > 1n)) && al_bool((al_at(path, al_wrap((al_len(path) - 1n))) === 47n)));
    const absP = (
      al_truthy(xalAbsPathP(path))
        ? path
        : (() => {
          const cwd = xalCurrentDir();
          if ((cwd === null)) {
            return null;
          } else {
            return xalPathJoin(cwd, path);
          }
        })()
    );
    if ((absP === null)) {
      return null;
    } else {
      return xalRealpathFLoop("/", xalSplitSegs(absP), 0n, wantDir);
    }
  }
}

/** Return POSIX logical CWD ($PWD when valid existing dir resolving to physical CWD, else physical CWD) or nil. */
/** @caps (!fs-ro !exec !try) */
function xalLogicalCwd() {
  const phys = xalCurrentDir();
  if ((phys === null)) {
    return null;
  } else {
    const pwdRaw = xalGetenv("PWD");
    if (((!(pwdRaw === null)) && al_truthy(xalAbsPathP(pwdRaw)) && (!al_truthy(xalHasBadCtrlP(pwdRaw))))) {
      const pwdClean = xalStripTrailSlashes(pwdRaw);
      if (((!al_truthy(xalHasDotSegP(xalSplitSegs(pwdClean)))) &&
        al_truthy(xalDirP(pwdClean)) &&
        al_equal(xalRealpathF(pwdClean), phys))) {
        return pwdClean;
      } else {
        return phys;
      }
    } else {
      return phys;
    }
  }
}

/** Incrementally walk an absolute path's segments with a normalized prefix stack, lstat-checking every pushed component before any '..' can pop it. */
/** @caps (!fs-ro !try) */
function xalWalkAbsSymlinkStack(segs, stk) {
  if ((segs === null)) {
    return null;
  } else {
    const seg = head(segs);
    const rem = tail(segs);
    if ((al_equal(seg, "") || al_equal(seg, "."))) {
      return xalWalkAbsSymlinkStack(rem, stk);
    } else if (al_equal(seg, "..")) {
      return xalWalkAbsSymlinkStack(rem, ((stk === null) ? null : tail(stk)));
    } else {
      const next = ((stk === null) ? ("/" + seg) : (head(stk) + "/" + seg));
      if (al_truthy(xalLstatSymlinkP(next))) {
        return next;
      } else {
        return xalWalkAbsSymlinkStack(rem, cons(next, stk));
      }
    }
  }
}

/** Check every incrementally-pushed prefix of an absolute path so ghost/../sym/.. traversal cannot bypass symlink checks. */
/** @caps (!fs-ro !try) */
function xalCheckAbsSymlinkHit(absPath) {
  return xalWalkAbsSymlinkStack(xalSplitSegs(absPath), null);
}

/** Walk every prefix of a writable cache path (expanding logical $PWD for relative paths) and return the first symlink found. */
/** @caps (!fs-ro !exec !try) */
function xalPathSymlinkHit(path) {
  if (((path === null) || (al_len(path) === 0n))) {
    return null;
  } else if (al_truthy(xalHasBadCtrlP(path))) {
    return path;
  } else {
    const p = xalStripTrailSlashes(path);
    if (al_truthy(xalAbsPathP(p))) {
      return xalCheckAbsSymlinkHit(p);
    } else {
      const lcwd = xalLogicalCwd();
      if ((lcwd === null)) {
        return path;
      } else {
        return xalCheckAbsSymlinkHit(xalPathJoin(lcwd, p));
      }
    }
  }
}

/** Verify symlink-free prefixes, ancestor ownership/permissions, and 0700 private cache directory integrity, then reap stale temps and legacy cache files. */
/** @caps (!fs-ro !exec !try) */
function xalPrepareCacheDir(path) {
  if (((path === null) ||
    (al_len(path) === 0n) ||
    al_truthy(xalHasBadCtrlP(path)) ||
    (!(xalPathSymlinkHit(path) === null)))) {
    return null;
  } else {
    const cpath = xalStripTrailSlashes(path);
    const lst = xalLstatOrErr(cpath);
    if ((al_eq(lst, sym("err")) || (al_truthy(lst) && ((nth(2n, lst) & 61440n) === 40960n)))) {
      return null;
    } else {
      const [needTmp, needOld] = ((al_truthy(lst) && al_truthy(nth(3n, lst))) ? xalCacheReapNeeds(cpath) : [null, null]);
      const check = ("set -eu; umask 077; LC_ALL=C; export LC_ALL; " + "chk_pfx() { p=\"$1\"; while [ \"${#p}\" -gt 1 ]; do case \"$p\" in */) p=\"${p%/}\";; *) break;; esac; done; " + "case \"$p\" in /*) ;; *) lp=$(pwd -L 2>/dev/null) || return 1; case \"$lp\" in /) p=\"/$p\";; *) p=\"$lp/$p\";; esac ;; esac; " + "cur=\"/\"; p=\"${p#/}\"; while [ -n \"$p\" ]; do seg=\"${p%%/*}\"; if [ \"$seg\" = \"$p\" ]; then p=\"\"; else p=\"${p#*/}\"; fi; " + "case \"$seg\" in ''|.) continue ;; ..) if [ \"$cur\" != \"/\" ]; then cur=\"${cur%/*}\"; [ -n \"$cur\" ] || cur=\"/\"; fi; continue ;; esac; " + "if [ \"$cur\" = \"/\" ]; then cur=\"/$seg\"; else cur=\"$cur/$seg\"; fi; " + "[ ! -L \"$cur\" ] || return 1; done; return 0; }; " + "chk_pfx \"$1\"; [ ! -L \"$1\" ]; directory=$(/usr/bin/realpath -m -- \"$1\"); chk_pfx \"$directory\"; " + xalShMeScript() + xalCheckAncestorsScript() + "[ -d \"$directory\" ] || /usr/bin/mkdir -p -- \"$directory\"; chk_pfx \"$directory\"; [ ! -L \"$directory\" ]; " + "_ds=$(/usr/bin/stat -c '%u %a' -- \"$directory\"); set -- $_ds; [ \"$1\" = \"$me\" ]; { [ \"$2\" = 700 ] || [ \"$2\" = 2700 ]; }; " + xalCheckCacheEntriesScript() + (al_truthy(needTmp) ? xalReapStaleTmpsScript() : "") + (al_truthy(needOld) ? xalReapOldFormatScript() : "") + "printf %s \"$directory\"");
      const res = sysExec(["/bin/sh", "-c", check, "_", cpath], "");
      if ((head(res) === 0n)) {
        return head(tail(res));
      } else {
        return null;
      }
    }
  }
}

/** Strip trailing '/' bytes from a non-root path. */
function xalStripTrailSlashesLoop(p, hi) {
  if (((hi > 1n) && (al_at(p, al_wrap((hi - 1n))) === 47n))) {
    return xalStripTrailSlashesLoop(p, al_wrap((hi - 1n)));
  } else {
    return al_sub(p, 0n, hi);
  }
}

/** Return path with redundant trailing '/' characters removed while preserving "/". */
function xalStripTrailSlashes(p) {
  const n = al_len(p);
  if ((n <= 1n)) {
    return p;
  } else {
    return xalStripTrailSlashesLoop(p, n);
  }
}

/** Tail-recursively split a POSIX path string on '/' into non-empty segments. */
function xalSplitSegsLoop(s, i, n, start, acc) {
  if ((i >= n)) {
    return reverse(((i > start) ? cons(al_sub(s, start, i), acc) : acc));
  } else if ((al_at(s, i) === 47n)) {
    const acc2 = ((i > start) ? cons(al_sub(s, start, i), acc) : acc);
    return xalSplitSegsLoop(s, al_wrap((i + 1n)), n, al_wrap((i + 1n)), acc2);
  } else {
    return xalSplitSegsLoop(s, al_wrap((i + 1n)), n, start, acc);
  }
}

/** Split a POSIX path on '/' into non-empty components. */
function xalSplitSegs(s) {
  return xalSplitSegsLoop(s, 0n, al_len(s), 0n, null);
}

/** Pop the last segment of an absolute canonical path, clamping at "/". */
function xalAbsParent(cur) {
  const n = al_len(cur);
  if ((n <= 1n)) {
    return "/";
  } else {
    const idx = xalRfindByte(cur, 47n, al_wrap((n - 1n)));
    if ((idx <= 0n)) {
      return "/";
    } else {
      return al_sub(cur, 0n, idx);
    }
  }
}

/**
 * Walk canonical path segments via sys-lstat and sys-readlink (up to 40 symlink hops), matching realpath -m; a
 * component that cannot be probed (EACCES, ENOTDIR, ELOOP) yields nil, so callers take the /bin/sh fallback.
 */
/** @caps (!fs-ro !try) */
function xalRealpathMLoop(cur, segs, hops) {
  if ((hops > 40n)) {
    return null;
  } else if ((segs === null)) {
    return cur;
  } else {
    const seg = head(segs);
    const rem = tail(segs);
    if ((al_equal(seg, "") || al_equal(seg, "."))) {
      return xalRealpathMLoop(cur, rem, hops);
    } else if (al_equal(seg, "..")) {
      return xalRealpathMLoop(xalAbsParent(cur), rem, hops);
    } else {
      const nextP = (al_equal(cur, "/") ? ("/" + seg) : (cur + "/" + seg));
      const st = xalLstatOrErr(nextP);
      if (al_eq(st, sym("err"))) {
        return null;
      } else if (((!(st === null)) && ((nth(2n, st) & 61440n) === 40960n))) {
        const target = xalReadlinkQuiet(nextP);
        if (((target === null) ||
          (al_len(target) === 0n) ||
          al_truthy(xalHasNulP(target, 0n, al_len(target))))) {
          return null;
        } else {
          const base = ((al_at(target, 0n) === 47n) ? "/" : cur);
          return xalRealpathMLoop(base, append(xalSplitSegs(target), rem), al_wrap((hops + 1n)));
        }
      } else {
        return xalRealpathMLoop(nextP, rem, hops);
      }
    }
  }
}

/**
 * Canonicalize path using native syscalls without forking (matching realpath -m), returning nil on symlink loop, NUL,
 * an unreadable working directory, or a component that cannot be probed.
 */
/** @caps (!fs-ro !try) */
function xalRealpathMissing(path) {
  if (((path === null) || (al_len(path) === 0n) || al_truthy(xalHasNulP(path, 0n, al_len(path))))) {
    return null;
  } else {
    const absP = (
      (al_at(path, 0n) === 47n)
        ? path
        : (() => {
          const cwd = xalCurrentDir();
          if (((cwd === null) || (al_len(cwd) === 0n))) {
            return null;
          } else if (al_equal(cwd, "/")) {
            return ("/" + path);
          } else {
            return (cwd + "/" + path);
          }
        })()
    );
    if ((absP === null)) {
      return null;
    } else {
      return xalRealpathMLoop("/", xalSplitSegs(absP), 0n);
    }
  }
}

/** Natively compute (values out_r out_p out_d) matching xal-sh-resolve-out-script without forking. */
/** @caps (!fs-ro !try) */
function xalResolveOutNative(out) {
  if (((out === null) || (al_len(out) === 0n))) {
    return [null, null, null];
  } else {
    const outR = xalRealpathMissing(out);
    if ((outR === null)) {
      return [null, null, null];
    } else {
      const tpath = xalStripTrailSlashes(out);
      const tn = al_len(tpath);
      const sl = xalRfindByte(tpath, 47n, al_wrap((tn - 1n)));
      if (al_equal(tpath, "/")) {
        return [outR, "/", "/"];
      } else if ((sl >= 0n)) {
        const d = ((sl === 0n) ? "/" : al_sub(tpath, 0n, sl));
        const b = al_sub(tpath, al_wrap((sl + 1n)), tn);
        const outP = xalRealpathMissing(d);
        if ((outP === null)) {
          return [null, null, null];
        } else {
          const outD = (((al_len(b) === 0n) || al_equal(b, ".")) ? outP : (al_equal(b, "..") ? xalRealpathMissing((outP + "/..")) : (al_equal(outP, "/") ? ("/" + b) : (outP + "/" + b))));
          if ((outD === null)) {
            return [null, null, null];
          } else {
            return [outR, outP, outD];
          }
        }
      } else if ((al_equal(tpath, ".") || al_equal(tpath, ".."))) {
        const outP = xalRealpathMissing(".");
        if ((outP === null)) {
          return [null, null, null];
        } else {
          return [outR, outP, outR];
        }
      } else {
        const outP = xalRealpathMissing(".");
        if ((outP === null)) {
          return [null, null, null];
        } else {
          return [outR, outP, (al_equal(outP, "/") ? ("/" + tpath) : (outP + "/" + tpath))];
        }
      }
    }
  }
}

/** Check whether canonical path a equals or lies inside canonical directory b. */
function xalInDirP(a, b) {
  const la = al_len(a);
  const lb = al_len(b);
  if (al_equal(a, b)) {
    return true;
  } else if (al_equal(b, "/")) {
    return true;
  } else if (((la > lb) && al_truthy(stringEqAt(a, 0n, b)) && (al_at(a, lb) === 47n))) {
    return true;
  } else {
    return null;
  }
}

/** Return true only if both stat records exist and match on size, mtime, mode, and is-dir (necessary condition for hardlink -ef). */
function xalStatMayBeEfP(st1, st2) {
  return (
    al_bool((!(st1 === null))) &&
    (
      al_bool((!(st2 === null))) &&
      (
        al_bool((head(st1) === head(st2))) &&
        (
          al_bool((head(tail(st1)) === head(tail(st2)))) &&
          (al_bool((nth(2n, st1) === nth(2n, st2))) && al_equal(nth(3n, st1), nth(3n, st2)))
        )
      )
    )
  );
}

/** Read /proc/self/environ under xa-try, returning the raw NUL-delimited buffer or nil. */
/** @caps (!fs-ro !try) */
function xalReadProcEnv() {
  const r = xaTry(
    (() => {
      return readFile("/proc/self/environ");
    })
  );
  if (al_eq(al_at(r, 0n), sym("ok"))) {
    return al_at(r, 1n);
  } else {
    return null;
  }
}

/** Scan a NUL-delimited /proc/self/environ buffer for 'KEY=' and return its value or nil. */
function xalEnvGetLoop(buf, pos, n, pfx, plen) {
  if ((pos >= n)) {
    return null;
  } else {
    const nul = bytesFindByte(buf, pos, 0n);
    const end = ((nul < 0n) ? n : nul);
    const nxt = ((nul < 0n) ? n : al_wrap((nul + 1n)));
    if (((al_wrap((end - pos)) >= plen) && al_truthy(stringEqAt(buf, pos, pfx)))) {
      return al_sub(buf, al_wrap((pos + plen)), end);
    } else {
      return xalEnvGetLoop(buf, nxt, n, pfx, plen);
    }
  }
}

/** Look up an environment variable name in a /proc/self/environ buffer, returning nil if absent. */
function xalEnvGet(envBuf, name) {
  if ((envBuf === null)) {
    return null;
  } else {
    const pfx = (name + "=");
    return xalEnvGetLoop(envBuf, 0n, al_len(envBuf), pfx, al_len(pfx));
  }
}

/** Derive (values key-file-path explicit-p) from /proc/self/environ matching xal-cache-secret-script. */
function xalDefaultKeyFromEnv(envBuf) {
  const akf = xalEnvGet(envBuf, "ALIEN_XAO_KEY_FILE");
  if ((al_truthy(akf) && (al_len(akf) > 0n))) {
    return [akf, true];
  } else {
    const xdg = xalEnvGet(envBuf, "XDG_CONFIG_HOME");
    if ((al_truthy(xdg) && (al_len(xdg) > 0n))) {
      return [(xdg + "/alien/xao-cache.key"), null];
    } else {
      const hm = xalEnvGet(envBuf, "HOME");
      if ((al_truthy(hm) && (al_len(hm) > 0n))) {
        return [(hm + "/.config/alien/xao-cache.key"), null];
      } else {
        return [null, null];
      }
    }
  }
}

/** Strip trailing LF bytes from a key file read natively so it matches POSIX $(cat -- "$kf"). */
function xalTrimTrailLf(s, hi) {
  if (((hi > 0n) && (al_at(s, al_wrap((hi - 1n))) === 10n))) {
    return xalTrimTrailLf(s, al_wrap((hi - 1n)));
  } else {
    return al_sub(s, 0n, hi);
  }
}

/** Return the POSIX shell snippet canonicalizing --out-elf into target realpath (out_r), parent realpath (out_p), and symlink-preserving path (out_d). */
/** @returns {string} */
function xalShResolveOutScript() {
  return ("[ -n \"$out\" ] || exit 2; " + "out_r=$(/usr/bin/realpath -m -- \"$out\") || exit 2; " + "t=$out; while [ \"${t%/}\" != \"$t\" ] && [ \"$t\" != \"/\" ]; do t=${t%/}; done; " + "case \"$t\" in " + "/) out_p=/; out_d=/ ;; " + "*/*) d=${t%/*}; d=${d:-/}; b=${t##*/}; " + "out_p=$(/usr/bin/realpath -m -- \"$d\") || exit 2; " + "case \"$b\" in ''|.) out_d=$out_p ;; ..) out_d=$(/usr/bin/realpath -m -- \"$out_p/..\") || exit 2 ;; *) out_d=${out_p%/}/$b ;; esac ;; " + ".|..) out_p=$(/usr/bin/realpath -m -- .) || exit 2; out_d=$out_r ;; " + "*) out_p=$(/usr/bin/realpath -m -- .) || exit 2; out_d=${out_p%/}/$t ;; " + "esac; ");
}

/** Turn a tagged cache-alias probe result (key:/plan:/cache:/stage:) into a clear error message. */
/** @param {string} raw @returns {string} */
function xalFormatCacheAlias(raw) {
  if (((al_len(raw) >= 4n) && al_equal(al_sub(raw, 0n, 4n), "key:"))) {
    return ("XAO output aliases the XAO cache key file: " + al_sub(raw, 4n, al_len(raw)));
  } else if (((al_len(raw) >= 5n) && al_equal(al_sub(raw, 0n, 5n), "plan:"))) {
    return ("XAO output aliases the XAO cache plan file: " + al_sub(raw, 5n, al_len(raw)));
  } else if (((al_len(raw) >= 6n) && al_equal(al_sub(raw, 0n, 6n), "cache:"))) {
    return ("XAO output aliases the XAO cache directory or a file inside it: " + al_sub(raw, 6n, al_len(raw)));
  } else if (((al_len(raw) >= 6n) && al_equal(al_sub(raw, 0n, 6n), "stage:"))) {
    return ("XAO output aliases the XAO private staging directory: " + al_sub(raw, 6n, al_len(raw)));
  } else {
    return ("XAO output aliases an XAO cache path: " + raw);
  }
}

/** Shell fallback for xal-output-cache-alias used only on symlink loops, missing /proc/self/environ, or hardlink stat collisions. */
/** @caps !exec */
function xalOutputCacheAliasSh(output, cacheDir, keyPath, planPath, stagingDir) {
  const check = ("out=$1; cdir=$2; kf=$3; pf=$4; sdir=$5; " + xalShResolveOutScript() + "in_dir() { [ \"$1\" = \"$2\" ] && return 0; case \"$2\" in /) return 0;; *) case \"$1\" in \"$2\"/*) return 0;; esac;; esac; return 1; }; " + "same_p() { [ \"$out\" -ef \"$1\" ] && return 0; r=$(/usr/bin/realpath -m -- \"$1\") || exit 2; [ \"$out_r\" = \"$r\" ] || [ \"$out_d\" = \"$r\" ]; }; " + "if [ -z \"$kf\" ]; then " + "if [ -n \"${ALIEN_XAO_KEY_FILE:-}\" ]; then kf=$ALIEN_XAO_KEY_FILE; " + "elif [ -n \"${XDG_CONFIG_HOME:-}\" ]; then kf=$XDG_CONFIG_HOME/alien/xao-cache.key; " + "elif [ -n \"${HOME:-}\" ]; then kf=$HOME/.config/alien/xao-cache.key; fi; fi; " + "if [ -n \"$kf\" ] && same_p \"$kf\"; then printf 'key:%s' \"$kf\" || exit 2; exit 0; fi; " + "if [ -n \"$pf\" ] && same_p \"$pf\"; then printf 'plan:%s' \"$pf\" || exit 2; exit 0; fi; " + "if [ -n \"$cdir\" ]; then cr=$(/usr/bin/realpath -m -- \"$cdir\") || exit 2; " + "if [ \"$out\" -ef \"$cdir\" ] || in_dir \"$out_r\" \"$cr\" || in_dir \"$out_d\" \"$cr\" || in_dir \"$out_p\" \"$cr\"; then printf 'cache:%s' \"$cr\" || exit 2; exit 0; fi; fi; " + "if [ -n \"$sdir\" ]; then sr=$(/usr/bin/realpath -m -- \"$sdir\") || exit 2; " + "if [ \"$out\" -ef \"$sdir\" ] || in_dir \"$out_r\" \"$sr\" || in_dir \"$out_d\" \"$sr\" || in_dir \"$out_p\" \"$sr\"; then printf 'stage:%s' \"$sr\" || exit 2; exit 0; fi; fi; " + "exit 1");
  const res = sysExec(
    [
      "/bin/sh",
      "-c",
      check,
      "_",
      output,
      ((cacheDir === null) ? "" : cacheDir),
      ((keyPath === null) ? "" : keyPath),
      ((planPath === null) ? "" : planPath),
      ((stagingDir === null) ? "" : stagingDir)
    ],
    ""
  );
  if ((head(res) === 0n)) {
    return [xalFormatCacheAlias(head(tail(res))), null];
  } else if ((head(res) === 1n)) {
    return [null, null];
  } else {
    return [null, "Cannot check XAO output against XAO cache paths"];
  }
}

/** Check whether a single target path aliases output natively (returns 'yes, 'no, or 'fallback for hardlink/symlink-loop). */
/** @caps (!fs-ro !try) */
function xalNativeSameP(outR, outD, outSt, target) {
  const tr = xalRealpathMissing(target);
  if ((tr === null)) {
    return sym("fallback");
  } else if ((al_equal(outR, tr) || al_equal(outD, tr))) {
    return sym("yes");
  } else if ((al_truthy(outSt) && al_truthy(xalStatMayBeEfP(outSt, xalStatQuiet(target))))) {
    return sym("fallback");
  } else {
    return sym("no");
  }
}

/** Check whether a directory target aliases or encloses output natively (returns (values 'yes|'no|'fallback canon-dir)). */
/** @caps (!fs-ro !try) */
function xalNativeInDirP(outR, outP, outD, outSt, dir) {
  const dr = xalRealpathMissing(dir);
  if ((dr === null)) {
    return [sym("fallback"), null];
  } else if ((al_truthy(xalInDirP(outR, dr)) ||
    al_truthy(xalInDirP(outD, dr)) ||
    al_truthy(xalInDirP(outP, dr)))) {
    return [sym("yes"), dr];
  } else if ((al_truthy(outSt) && al_truthy(xalStatMayBeEfP(outSt, xalStatQuiet(dir))))) {
    return [sym("fallback"), dr];
  } else {
    return [sym("no"), dr];
  }
}

/**
 * Refuse --out-elf aliasing the cache key file, plan file, cache dir (or any path inside it),
 * or the private staging dir: natively with zero forks, falling back to /bin/sh only on symlink loops or hardlink stat collisions.
 */
/** @caps (!fs-ro !exec !try) */
function xalOutputCacheAlias(output, cacheDir, keyPath, planPath, stagingDir) {
  const [outR, outP, outD] = xalResolveOutNative(output);
  if ((outR === null)) {
    return xalOutputCacheAliasSh(output, cacheDir, keyPath, planPath, stagingDir);
  } else {
    const envBuf = (((keyPath === null) || (al_len(keyPath) === 0n)) ? xalReadProcEnv() : null);
    const kf = ((al_truthy(keyPath) && (al_len(keyPath) > 0n)) ? keyPath : ((envBuf === null) ? null : (() => {
      const [dkf, _exp] = xalDefaultKeyFromEnv(envBuf);
      if (al_truthy(dkf)) {
        return dkf;
      } else {
        return "";
      }
    })()));
    if ((kf === null)) {
      return xalOutputCacheAliasSh(output, cacheDir, keyPath, planPath, stagingDir);
    } else {
      const outSt = xalStatQuiet(output);
      const kres = ((al_len(kf) > 0n) ? xalNativeSameP(outR, outD, outSt, kf) : sym("no"));
      if (al_eq(kres, sym("yes"))) {
        return [xalFormatCacheAlias(("key:" + kf)), null];
      } else if (al_eq(kres, sym("fallback"))) {
        return xalOutputCacheAliasSh(output, cacheDir, keyPath, planPath, stagingDir);
      } else {
        const pres = (
          (al_truthy(planPath) && (al_len(planPath) > 0n))
            ? xalNativeSameP(outR, outD, outSt, planPath)
            : sym("no")
        );
        if (al_eq(pres, sym("yes"))) {
          return [xalFormatCacheAlias(("plan:" + planPath)), null];
        } else if (al_eq(pres, sym("fallback"))) {
          return xalOutputCacheAliasSh(output, cacheDir, keyPath, planPath, stagingDir);
        } else {
          const [cres, cr] = (
  (al_truthy(cacheDir) && (al_len(cacheDir) > 0n))
    ? xalNativeInDirP(outR, outP, outD, outSt, cacheDir)
    : [sym("no"), null]
);
          if (al_eq(cres, sym("yes"))) {
            return [xalFormatCacheAlias(("cache:" + cr)), null];
          } else if (al_eq(cres, sym("fallback"))) {
            return xalOutputCacheAliasSh(output, cacheDir, keyPath, planPath, stagingDir);
          } else {
            const [sres, sr] = (
  (al_truthy(stagingDir) && (al_len(stagingDir) > 0n))
    ? xalNativeInDirP(outR, outP, outD, outSt, stagingDir)
    : [sym("no"), null]
);
            if (al_eq(sres, sym("yes"))) {
              return [xalFormatCacheAlias(("stage:" + sr)), null];
            } else if (al_eq(sres, sym("fallback"))) {
              return xalOutputCacheAliasSh(output, cacheDir, keyPath, planPath, stagingDir);
            } else {
              return [null, null];
            }
          }
        }
      }
    }
  }
}

/** Check in bounded argv batches (falling back to size 1 on E2BIG) whether --out-elf aliases any build input file. */
/** @param {string} output @param {XalStrList} inputs @param {bigint} batchSize @caps !exec */
function xalOutputInputAliasLoop(output, inputs, batchSize) {
  if ((inputs === null)) {
    return [null, null];
  } else {
    const [batch, remaining] = xalSplitPrefix(inputs, batchSize, null);
    const check = ("out=$1; shift; " + xalShResolveOutScript() + (
      pairp(tail(batch))
        ? ("check_batch() { resolved=$(/usr/bin/realpath -m -- \"$@\" && printf .) || return; " + "nl='\n'; alias=; for input do case $resolved in *\"$nl\"*) ;; *) return;; esac; " + "in_r=${resolved%%\"$nl\"*}; resolved=${resolved#*\"$nl\"}; " + "if [ -z \"$alias\" ] && { [ \"$out\" -ef \"$input\" ] || [ \"$out_r\" = \"$in_r\" ] || [ \"$out_d\" = \"$in_r\" ]; }; then alias=$input; fi; " + "done; [ \"$resolved\" = . ] || return; [ -n \"$alias\" ] || exit 1; printf %s \"$alias\" || exit 2; exit 0; }; " + "check_batch \"$@\"; ")
        : ""
    ) + "for input do " + "if [ \"$out\" -ef \"$input\" ]; then printf %s \"$input\" || exit 2; exit 0; fi; " + "in_r=$(/usr/bin/realpath -m -- \"$input\") || exit 2; " + "if [ \"$out_r\" = \"$in_r\" ] || [ \"$out_d\" = \"$in_r\" ]; then printf %s \"$input\" || exit 2; exit 0; fi; " + "done; exit 1");
    const res = sysExec(cons("/bin/sh", cons("-c", cons(check, cons("_", cons(output, batch))))), "");
    if ((head(res) === 0n)) {
      return [head(tail(res)), null];
    } else if ((head(res) === 1n)) {
      return xalOutputInputAliasLoop(output, remaining, batchSize);
    } else if (pairp(tail(batch))) {
      return xalOutputInputAliasLoop(output, inputs, 1n);
    } else {
      return [null, "Cannot check XAO output against build inputs"];
    }
  }
}

/** Scan input paths natively against resolved output path, collecting only hardlink stat-collision candidates for shell -ef verification. */
/** @caps (!fs-ro !try) */
function xalOutputInputAliasNativeLoop(inputs, outR, outD, outSt, needEf) {
  if ((inputs === null)) {
    return [null, reverse(needEf), null];
  } else {
    const inp = head(inputs);
    const inR = xalRealpathMissing(inp);
    if ((inR === null)) {
      return [null, inputs, true];
    } else if ((al_equal(outR, inR) || al_equal(outD, inR))) {
      return [inp, null, null];
    } else if ((al_truthy(outSt) && al_truthy(xalStatMayBeEfP(outSt, xalStatQuiet(inp))))) {
      return xalOutputInputAliasNativeLoop(tail(inputs), outR, outD, outSt, cons(inp, needEf));
    } else {
      return xalOutputInputAliasNativeLoop(tail(inputs), outR, outD, outSt, needEf);
    }
  }
}

/** Verify --out-elf does not alias the compiler binary, manifest, or any manifest source file (zero forks unless hardlink stat match or symlink loop). */
/** @caps (!fs-ro !exec !try) */
function xalOutputInputAlias(output, inputs) {
  const [outR, _outP, outD] = xalResolveOutNative(output);
  if ((outR === null)) {
    return xalOutputInputAliasLoop(output, inputs, 16n);
  } else {
    const [hit, needEf, fullFb] = xalOutputInputAliasNativeLoop(inputs, outR, outD, xalStatQuiet(output), null);
    if (al_truthy(hit)) {
      return [hit, null];
    } else if (al_truthy(fullFb)) {
      return xalOutputInputAliasLoop(output, inputs, 16n);
    } else if ((needEf === null)) {
      return [null, null];
    } else {
      return xalOutputInputAliasLoop(output, inputs, 16n);
    }
  }
}

/** Normalize target triples (x86-64-linux/x86_64-linux, aarch64-linux/arm64-linux) or return nil on invalid targets. */
/** @param {string} tgt */
function xalNormTarget(tgt) {
  if ((al_equal(tgt, "x86_64-linux") || al_equal(tgt, "x86-64-linux"))) {
    return "x86_64-linux";
  } else if ((al_equal(tgt, "aarch64-linux") || al_equal(tgt, "arm64-linux"))) {
    return "aarch64-linux";
  } else {
    return null;
  }
}

/**
 * Single-shell combined fast-path preflight verifying cache-dir, key-file, cache entries, and out-dir ancestors in ONE /usr/bin/stat call.
 * Returns (values status private-dir key-path secret stage-info) where status is 'ok, 'fallback, 'bad-cache, 'bad-key, or 'bad-out.
 */
/** @caps (!fs-ro !exec !try) */
function xalPreflightBuild(cacheDir, outElf) {
  if (((cacheDir === null) ||
    (al_len(cacheDir) === 0n) ||
    al_truthy(xalHasBadCtrlP(cacheDir)) ||
    (!(xalPathSymlinkHit(cacheDir) === null)))) {
    return [sym("bad-cache"), null, null, null, null];
  } else {
    const envBuf = xalReadProcEnv();
    const cdirClean = xalStripTrailSlashes(cacheDir);
    const cdirLst = xalLstatOrErr(cdirClean);
    if ((envBuf === null)) {
      return [sym("fallback"), null, null, null, null];
    } else if ((al_eq(cdirLst, sym("err")) || (al_truthy(cdirLst) && ((nth(2n, cdirLst) & 61440n) === 40960n)))) {
      return [sym("bad-cache"), null, null, null, null];
    } else {
      const [rawKf, _expKf] = xalDefaultKeyFromEnv(envBuf);
      const rawKd = (
        (al_truthy(rawKf) && (al_len(rawKf) > 1n) && (al_at(rawKf, 0n) === 47n))
          ? xalStripTrailSlashes(xalPathDirname(rawKf))
          : null
      );
      const rawOd = xalPathDirname(outElf);
      const cdirR = ((al_truthy(cdirLst) && al_truthy(nth(3n, cdirLst))) ? xalRealpathMissing(cdirClean) : null);
      const kdLst = (al_truthy(rawKd) ? xalLstatQuiet(rawKd) : null);
      const kdSym = (al_truthy(kdLst) ? al_bool(((nth(2n, kdLst) & 61440n) === 40960n)) : null);
      const kdirR = (
        (al_truthy(kdLst) && al_truthy(nth(3n, kdLst)) && (!al_truthy(kdSym)))
          ? xalRealpathMissing(rawKd)
          : null
      );
      const kfR = (al_truthy(kdirR) ? xalPathJoin(kdirR, xalPathBasename(rawKf)) : null);
      const kfLst = (al_truthy(kfR) ? xalLstatQuiet(kfR) : null);
      const odR = xalRealpathMissing(rawOd);
      const odSt = (al_truthy(odR) ? xalStatQuiet(odR) : null);
      if (al_truthy(kdSym)) {
        return [sym("bad-key"), null, null, null, null];
      } else if (((cdirR === null) ||
        (kdirR === null) ||
        (kfR === null) ||
        (kfLst === null) ||
        (!((nth(2n, kfLst) & 61440n) === 32768n)) ||
        (odR === null) ||
        (odSt === null) ||
        (!(al_truthy(nth(3n, odSt)))))) {
        return [sym("fallback"), null, null, null, null];
      } else {
        const [needTmp, needOld] = xalCacheReapNeeds(cdirR);
        const script = ("set -eu; umask 077; LC_ALL=C; export LC_ALL; " + "rc=$1; cdir=$2; rkd=$3; kdir=$4; kf=$5; odir=$6; " + "chk_pfx() { p=\"$1\"; while [ \"${#p}\" -gt 1 ]; do case \"$p\" in */) p=\"${p%/}\";; *) break;; esac; done; " + "case \"$p\" in /*) ;; *) lp=$(pwd -L 2>/dev/null) || return 1; case \"$lp\" in /) p=\"/$p\";; *) p=\"$lp/$p\";; esac ;; esac; " + "cur=\"/\"; p=\"${p#/}\"; while [ -n \"$p\" ]; do seg=\"${p%%/*}\"; if [ \"$seg\" = \"$p\" ]; then p=\"\"; else p=\"${p#*/}\"; fi; " + "case \"$seg\" in ''|.) continue ;; ..) if [ \"$cur\" != \"/\" ]; then cur=\"${cur%/*}\"; [ -n \"$cur\" ] || cur=\"/\"; fi; continue ;; esac; " + "if [ \"$cur\" = \"/\" ]; then cur=\"/$seg\"; else cur=\"$cur/$seg\"; fi; " + "[ ! -L \"$cur\" ] || return 1; done; return 0; }; " + xalShMeScript() + xalPgsafeDefsScript() + "chk_pfx \"$rc\" && { [ \"$rc\" = \"$cdir\" ] || chk_pfx \"$cdir\"; } || exit 11; " + "[ ! -L \"$rc\" ] && [ -d \"$cdir\" ] && [ ! -L \"$cdir\" ] || exit 11; " + "[ ! -L \"$rkd\" ] && [ -d \"$kdir\" ] && [ ! -L \"$kdir\" ] && [ -f \"$kf\" ] && [ ! -L \"$kf\" ] || exit 12; " + "[ -d \"$odir\" ] && [ ! -L \"$odir\" ] || exit 10; " + "set -- \"$cdir\" \"$kdir\" \"$kf\" \"$odir\"; " + "_n_c=0; _p=$cdir; while :; do set -- \"$@\" \"$_p\"; _n_c=$((_n_c+1)); [ \"$_p\" != / ] || break; _p=${_p%/*}; _p=${_p:-/}; done; " + "_n_k=0; _p=$kdir; while :; do set -- \"$@\" \"$_p\"; _n_k=$((_n_k+1)); [ \"$_p\" != / ] || break; _p=${_p%/*}; _p=${_p:-/}; done; " + "_n_o=0; _p=$odir; while :; do set -- \"$@\" \"$_p\"; _n_o=$((_n_o+1)); [ \"$_p\" != / ] || break; _p=${_p%/*}; _p=${_p:-/}; done; " + "_n_e=0; _over=0; " + "for _e in \"$cdir\"/* \"$cdir\"/.[!.]* \"$cdir\"/..?*; do " + "case \"${_e##*/}\" in '*'|'.[!.]*'|'..?*') [ -e \"$_e\" ] || [ -L \"$_e\" ] || continue;; esac; " + "_n_e=$((_n_e+1)); if [ \"$_n_e\" -gt 200 ]; then _over=1; break; fi; " + "set -- \"$@\" \"$_e\"; done; " + "if [ \"$_over\" -eq 1 ]; then exit 10; fi; " + "_st=$(/usr/bin/stat -c '%u %a %h %F' -- \"$@\" 2>/dev/null) || exit 10; " + "_nl=$(printf '\\n_'); _nl=${_nl%_}; " + "_k=0; _e1=$((4+_n_c)); _e2=$((_e1+_n_k)); _e3=$((_e2+_n_o)); _ou=; _oa=; " + "chk_anc() { [ \"$_f\" = directory ] || exit $2; " + "[ \"$_u\" = \"$me\" ] || [ \"$_u\" = 0 ] || exit $2; " + "[ $((0$_a & 022)) -eq 0 ] || [ $((0$_a & 01000)) -ne 0 ] || pgsafe \"$1\" \"$_a\" || exit $2; }; " + "set -f; IFS=$_nl; for _ln in $_st; do _k=$((_k+1)); [ $# -gt 0 ] || exit 10; " + "_u=${_ln%% *}; _r=${_ln#* }; _a=${_r%% *}; _r=${_r#* }; _h=${_r%% *}; _f=${_r#* }; " + "if [ \"$_k\" -eq 1 ]; then [ \"$_f\" = directory ] && [ \"$_u\" = \"$me\" ] && { [ \"$_a\" = 700 ] || [ \"$_a\" = 2700 ]; } || exit 11; " + "elif [ \"$_k\" -eq 2 ]; then [ \"$_f\" = directory ] && [ \"$_u\" = \"$me\" ] && [ $((0$_a & 022)) -eq 0 ] || exit 12; " + "elif [ \"$_k\" -eq 3 ]; then [ \"$_u\" = \"$me\" ] && [ $((0$_a & 077)) -eq 0 ] && [ \"$_h\" = 1 ] && " + "{ [ \"$_f\" = 'regular file' ] || [ \"$_f\" = 'regular empty file' ]; } || exit 12; " + "elif [ \"$_k\" -eq 4 ]; then [ \"$_f\" = directory ] || exit 13; _ou=$_u; _oa=$_a; " + "elif [ \"$_k\" -le \"$_e1\" ]; then chk_anc \"$1\" 11; " + "elif [ \"$_k\" -le \"$_e2\" ]; then chk_anc \"$1\" 12; " + "elif [ \"$_k\" -le \"$_e3\" ]; then chk_anc \"$1\" 13; " + "else [ \"$_u\" = \"$me\" ] && [ $((0$_a & 022)) -eq 0 ] && [ \"$_h\" = 1 ] && " + "{ [ \"$_f\" = 'regular file' ] || [ \"$_f\" = 'regular empty file' ]; } || exit 11; fi; " + "shift; done; unset IFS; set +f; " + "[ \"$_k\" -eq $((_e3+_n_e)) ] && [ $# -eq 0 ] || exit 10; " + "directory=$cdir; " + (al_truthy(needTmp) ? xalReapStaleTmpsScript() : "") + (al_truthy(needOld) ? xalReapOldFormatScript() : "") + "if [ \"$_ou\" = \"$me\" ] && [ $((0$_oa & 022)) -eq 0 ]; then " + "printf 'P%s' \"$odir\"; " + "else _sd=$(/usr/bin/mktemp -d -- \"$odir/.alien-xao.XXXXXXXX\") || exit 13; printf 'S%s' \"$_sd\"; fi");
        const res = sysExec(["/bin/sh", "-c", script, "_", cdirClean, cdirR, rawKd, kdirR, kfR, odR], "");
        const rc = head(res);
        const out = head(tail(res));
        if ((rc === 11n)) {
          return [sym("bad-cache"), null, null, null, null];
        } else if ((rc === 12n)) {
          return [sym("bad-key"), null, null, null, null];
        } else if ((rc === 13n)) {
          return [sym("bad-out"), null, null, null, null];
        } else if (((!(rc === 0n)) || (al_len(out) < 2n))) {
          return [sym("fallback"), null, null, null, null];
        } else {
          const rawSec = xalReadInput(kfR);
          const sec = (al_truthy(rawSec) ? xalTrimTrailLf(rawSec, al_len(rawSec)) : null);
          const tag = al_at(out, 0n);
          const spath = al_sub(out, 1n, al_len(out));
          const sinfo = ((tag === 80n) ? [sym("priv"), spath, ""] : [sym("stage"), spath]);
          if (((sec === null) || (al_len(sec) < 32n))) {
            xalCleanupStageInfo(sinfo);
            return [sym("bad-key"), null, null, null, null];
          } else {
            return [sym("ok"), cdirR, kfR, sec, sinfo];
          }
        }
      }
    }
  }
}

/**
 * Diagnose a --cache-dir that exists but cannot be searched, or that sits below a directory that cannot be searched,
 * returning a clear error string (nil when the directory is accessible or does not exist yet).
 */
/** @param {string} cacheDir @caps (!fs-ro !try) */
function xalCacheDirAccessErr(cacheDir) {
  const c = xalStripTrailSlashes(cacheDir);
  const st = xalLstatOrErr(c);
  if (al_eq(st, sym("err"))) {
    return ("Cannot access XAO cache directory (permission denied or not a directory): " + cacheDir);
  } else if ((al_truthy(st) &&
    al_truthy(nth(3n, st)) &&
    al_eq(xalLstatOrErr(xalPathJoin(c, ".")), sym("err")))) {
    return ("Cannot access XAO cache directory (permission denied): " + cacheDir);
  } else {
    return null;
  }
}

/** Run the independent filesystem preflight while the coordinator hashes compiler bytes. */
// local
/** @param {Pid} parent @param {string} cacheDir @param {string} outElf @caps (!fs-ro !exec !actors !try) */
function xalPreflightWorker(parent, cacheDir, outElf) {
  const res = xaTry(
    (() => {
      const [status, dir, key, secret, stage] = xalPreflightBuild(cacheDir, outElf);
      return [status, dir, key, secret, stage];
    })
  );
  return send(parent, [sym("xal-preflight"), self(), res]);
}

/**
 * Keep the compiler snapshot local; only the small preflight result crosses an actor boundary.
 * Serial/one-worker builds and small compiler files keep the cheaper sequential path.
 */
// local
/** @param {string} cacheDir @param {string} outElf @param {string} target @param {string} tcMode @param {string} bytes @param {bigint} workers @caps (!fs-ro !exec !actors !try) */
function xalPreflightAndKey(cacheDir, outElf, target, tcMode, bytes, workers) {
  if (((!(workers === 1n)) && (al_len(bytes) >= 4194304n))) {
    const worker = spawn(xalPreflightWorker, [self(), cacheDir, outElf]);
    const compKey = xalCompilerCacheKeyTc(target, tcMode, bytes);
    const r = (() => {
      const __xar_msg = recv(); // recv-match
      if ((Array.isArray(__xar_msg) && __xar_msg.length === 3 && (__xar_msg[0] === sym("xal-preflight")) && true && true)) {
        const pid = __xar_msg[1];
        const result = __xar_msg[2];
        if (al_equal(pid, worker)) {
          return result;
        }
      }
      return null;
    })();
    if (al_eq(al_at(r, 0n), sym("ok"))) {
      const p = al_at(r, 1n);
      return [al_at(p, 0n), al_at(p, 1n), al_at(p, 2n), al_at(p, 3n), al_at(p, 4n), compKey];
    } else {
      throw new Error(al_at(r, 1n));
    }
  } else {
    const [pstat, pdir, kp, sec, sinfo] = xalPreflightBuild(cacheDir, outElf);
    return [pstat, pdir, kp, sec, sinfo, null];
  }
}

/** Top-level incremental manifest builder with explicit typecheck mode (`""`, `"strict"`, or `"notc"`). */
/** @caps (!io !fs !exec !actors !try) */
function xalBuildManifestTargetTc(manifestPath, outElf, compilerBin, cacheDir, wbPair, target, tcMode) {
  const ntgt = xalNormTarget((((target === null) || al_equal(target, "")) ? "x86_64-linux" : target));
  const tcm = (((tcMode === null) || al_equal(tcMode, "")) ? "" : tcMode);
  const cacc = (((cacheDir === null) || al_equal(cacheDir, "")) ? null : xalCacheDirAccessErr(cacheDir));
  if ((ntgt === null)) {
    return [null, ("Invalid target (expected x86_64-linux or aarch64-linux): " + target)];
  } else if (al_truthy(cacc)) {
    return [null, cacc];
  } else {
    const bytes = xalReadInput(compilerBin);
    if ((bytes === null)) {
      return [null, ("Cannot read native compiler: " + compilerBin)];
    } else {
      const prePlan = xalPathJoin(cacheDir, xalPlanFileNameFor(ntgt));
      const [calias, cerr] = xalOutputCacheAlias(outElf, cacheDir, null, prePlan, null);
      if (al_truthy(cerr)) {
        return [null, cerr];
      } else if (al_truthy(calias)) {
        return [null, calias];
      } else {
        const [upaths, merr] = xalReadManifest(manifestPath);
        const [ialias, ierr] = (
  (!al_truthy(merr))
    ? xalOutputInputAlias(outElf, cons(compilerBin, cons(manifestPath, upaths)))
    : [null, null]
);
        if (al_truthy(merr)) {
          return [null, merr];
        } else if (al_truthy(ierr)) {
          return [null, ierr];
        } else if (al_truthy(ialias)) {
          return [null, ("XAO output aliases a build input: " + ialias)];
        } else {
          const [pstat, pdir, kp, sec, sinfo, preKey] = xalPreflightAndKey(cacheDir, outElf, ntgt, tcm, bytes, head(wbPair));
          if (al_eq(pstat, sym("bad-cache"))) {
            return [null, "XAO cache must be a private, user-owned directory containing regular cache files"];
          } else if (al_eq(pstat, sym("bad-key"))) {
            return [null, "Cannot establish the private XAO cache authentication key (set ALIEN_XAO_KEY_FILE to a 0600 user-owned file in a private directory)"];
          } else if (al_eq(pstat, sym("bad-out"))) {
            return [null, "Cannot stage XAO output under an untrusted or inaccessible directory"];
          } else if (al_eq(pstat, sym("ok"))) {
            const key = (al_truthy(preKey) ? preKey : xalCompilerCacheKeyTc(ntgt, tcm, bytes));
            const sdir = ((al_truthy(sinfo) && al_eq(al_at(sinfo, 0n), sym("stage"))) ? al_at(sinfo, 1n) : null);
            return xalBuildManifestPrivate(manifestPath, outElf, [null, key, compilerBin, sec, ntgt, kp, sdir, bytes, sinfo, upaths, tcm], pdir, wbPair);
          } else {
            const privateDir = xalPrepareCacheDir(cacheDir);
            if ((privateDir === null)) {
              return [null, "XAO cache must be a private, user-owned directory containing regular cache files"];
            } else {
              const [secret, keyPath, serr] = xalResolveCacheSecretWithPath();
              if (al_truthy(serr)) {
                return [null, serr];
              } else {
                const key = (al_truthy(preKey) ? preKey : xalCompilerCacheKeyTc(ntgt, tcm, bytes));
                return xalBuildManifestPrivate(manifestPath, outElf, [null, key, compilerBin, secret, ntgt, keyPath, null, bytes, null, upaths, tcm], privateDir, wbPair);
              }
            }
          }
        }
      }
    }
  }
}

/** Top-level incremental manifest builder defaulting to normal typechecking. */
/** @caps (!io !fs !exec !actors !try) */
function xalBuildManifestTarget(manifestPath, outElf, compilerBin, cacheDir, wbPair, target) {
  return xalBuildManifestTargetTc(manifestPath, outElf, compilerBin, cacheDir, wbPair, target, "");
}

/** Incremental manifest builder entrypoint defaulting to x86_64-linux. */
/** @param {string} manifestPath @param {string} outElf @param {string} compilerBin @param {string} cacheDir @param {XalIntPair} wbPair @caps (!io !fs !exec !actors !try) */
function xalBuildManifest(manifestPath, outElf, compilerBin, cacheDir, wbPair) {
  return xalBuildManifestTarget(manifestPath, outElf, compilerBin, cacheDir, wbPair, "x86_64-linux");
}

/** Dedicated background actor compiling _runtime.xao2 concurrently with macro expansion, signature scanning, and _stdlib. */
/** @param {Pid} parent @param {readonly unknown[]} job @caps (!io !fs !exec !actors !try) */
function xalRtCompileWorker(parent, job) {
  const err = xalExecCompileJob(job);
  return send(parent, [sym("rt-done"), self(), err]);
}

/** Wait for the background _runtime compilation actor (if spawned) and return its error status. */
/** @caps !actors */
function xalJoinRtActor(rtPid) {
  if ((rtPid === null)) {
    return null;
  } else {
    const __xar_msg = recv(); // recv-match
    if ((Array.isArray(__xar_msg) && __xar_msg.length === 3 && (__xar_msg[0] === sym("rt-done")) && true && true)) {
      const pid = __xar_msg[1];
      const err = __xar_msg[2];
      if (al_equal(pid, rtPid)) {
        return err;
      }
    }
    return null;
  }
}

/** Execute the full incremental cache-miss pipeline: macro expansion, XSG8 sig scan, overlapped _stdlib + XIF1 interfaces, and parallel user .xao2 builds. */
/** @caps (!io !fs !exec !actors !try) */
function xalIncrPipeline(userPaths, fstats, srcMap, rtX2, rtHit, rtRaw, rtSeqJob, manifestPath, outElf, compilerBin, compKey, compilerLabel, secret, target, isA64, cacheDir, nw, bssSize, tScan0, tcMode) {
  const nUser = xalListLen(userPaths);
  const [effPaths, effFstats, effSrcMap, preTxt, xmeMowners, xmeIowners, macErr] = xalPrepareMacroFstatsWith(userPaths, fstats, srcMap, compKey, cacheDir, compilerBin, secret, nw);
  if (al_truthy(macErr)) {
    return [null, null, 0n, 0n, macErr, null];
  } else {
    const sigCachePath = xalPathJoin(cacheDir, xalSigFileNameFor(target));
    const sigCache0 = xalLoadSigCache(secret, sigCachePath);
    const [hashes, sizes, hitMap, misses] = xalPrepAllSources(userPaths, effFstats, sigCache0);
    const missMap = xalRunScanMissesWith(misses, nw, effSrcMap);
    const changed = xalFirstMissingScan(misses, missMap);
    if (al_truthy(changed)) {
      return [null, null, 0n, 0n, ("Source changed during XAO build: " + changed), null];
    } else {
      const [sums, sigCache1, hasStdParse] = xalMergeAllSummaries(userPaths, hitMap, missMap, sigCache0);
      const _sv = ((!(misses === null)) ? xalSaveSigCache(secret, sigCachePath, sigCache1) : null);
      const includeStdlib = al_bool((!al_truthy(hasStdParse)));
      const scanNs = al_wrap((sysTimeNs() - tScan0));
      const tComp0 = sysTimeNs();
      const stdX2 = xalPathJoin(cacheDir, ("_stdlib_" + compKey + ".xao2"));
      const stdRaw0 = (al_truthy(includeStdlib) ? xalReadAuthentic(secret, stdX2) : null);
      const stdHit = (al_truthy(includeStdlib) ? al_bool((!(stdRaw0 === null))) : true);
      const stdEntry = (al_equal(target, "aarch64-linux") ? "xa-compile-stdlib-xao-a64" : "xa-compile-stdlib-xao-air-x64");
      const bj0 = (
        (al_truthy(includeStdlib) && (!al_truthy(stdHit)))
          ? [[sym("base"), compilerBin, stdEntry, "_stdlib", cacheDir, stdX2, 500000n, secret]]
          : null
      );
      const baseJobs = (al_truthy(rtSeqJob) ? cons(rtSeqJob, bj0) : bj0);
      const [xifJobs, xifXps] = xalXifCollectLoopWith(userPaths, effPaths, hashes, sizes, 0n, compKey, cacheDir, compilerBin, secret, effSrcMap, null, null);
      const berr = xalRunCompileJobs(append(baseJobs, xifJobs), nw);
      if (al_truthy(berr)) {
        return [null, null, 0n, 0n, berr, null];
      } else {
        const stdRaw = ((al_truthy(includeStdlib) && (stdRaw0 === null)) ? xalReadAuthentic(secret, stdX2) : stdRaw0);
        const [stdObj, serr] = (
  al_truthy(includeStdlib)
    ? (
      (stdRaw === null)
        ? [null, ("Missing or unauthenticated XAO2 cache file: " + stdX2)]
        : xalDecodeXao2Safe(stdRaw)
    )
    : [null, null]
);
        if (al_truthy(serr)) {
          return [null, null, 0n, 0n, serr, null];
        } else {
          const gmap0 = (
            al_truthy(includeStdlib)
              ? (() => {
                const eb = al_at(stdObj, 14n);
                return xalSeedStdlibSigs(eb, 0n, al_len(eb), new Map());
              })()
              : new Map()
          );
          const umap0 = (al_truthy(includeStdlib) ? xalUnpackU64Map(al_at(stdObj, 16n)) : new Map());
          const cmap0 = (al_truthy(includeStdlib) ? xalUnpackU64Map(al_at(stdObj, 18n)) : new Map());
          const [gmap1, umap, cmap] = xalMergeAllSigs(sums, gmap0, umap0, cmap0);
          const [imap0, lerr] = xalXifLoadAll(xifXps, secret, 0n, new Map());
          if (al_truthy(lerr)) {
            return [null, null, 0n, 0n, lerr, null];
          } else {
            const derr = al_or(
              xalXifDupCheck(0n, al_len(xifXps), imap0, userPaths, new Map()),
              () => (
                al_truthy(xalXifAnyTraitP(0n, al_len(xifXps), imap0))
                  ? (() => {
                    const nU = al_len(xifXps);
                    const modExps = xalPreludeModExports(preTxt, xalImapModExports(0n, nU, imap0, new Map()));
                    const mowners = xalMergeOwnerMap(xmeMowners, xalPreludeMacroOwners(preTxt, nUser, xalMacroOwnerMap(userPaths, 0n, new Map())));
                    const iowners = xalMergeOwnerMap(xmeIowners, xalImportOwnerMap(userPaths, modExps, 0n, new Map()));
                    return xalXifTraitCollideCheckWith(imap0, sums, nU, userPaths, mowners, iowners);
                  })()
                  : null
              )
            );
            if (al_truthy(derr)) {
              return [null, null, 0n, 0n, derr, null];
            } else {
              const [imap, rerr] = xalXifRefine(imap0, xalXifContext(imap0, nUser, new Map()), sums, userPaths, effPaths, hashes, sizes, compKey, cacheDir, compilerBin, secret, effSrcMap, nw);
              if (al_truthy(rerr)) {
                return [null, null, 0n, 0n, rerr, null];
              } else {
                const ictx = xalXifWithPins(xalXifContext(imap, nUser, xalStdlibOverrides(sums, gmap0, new Map())), xalDbasePins(imap0, nUser));
                const gmap = xalXifSeedGmap(mapKeys(al_at(ictx, 2n)), al_at(ictx, 2n), gmap1);
                const raws0 = (() => {
                  const m0 = (al_truthy(rtRaw) ? mapPut(new Map(), rtX2, rtRaw) : new Map());
                  if (al_truthy(stdRaw)) {
                    return mapPut(m0, stdX2, stdRaw);
                  } else {
                    return m0;
                  }
                })();
                const [userX2s, compJobs, uhits, umisses, rawsMap] = xalPlanAllObjs(userPaths, effPaths, hashes, sizes, sums, [compilerBin, compKey, cacheDir, gmap, umap, cmap, secret, ictx, cons(target, tcMode)], raws0);
                const uerr = xalRunCompileJobs(compJobs, nw);
                if (al_truthy(uerr)) {
                  return [null, null, 0n, 0n, uerr, null];
                } else {
                  const allX2s = cons(rtX2, (al_truthy(includeStdlib) ? cons(stdX2, userX2s) : userX2s));
                  const btot = al_wrap((1n + (al_truthy(includeStdlib) ? 1n : 0n)));
                  const bhits = al_wrap(((al_truthy(rtHit) ? 1n : 0n) + ((al_truthy(includeStdlib) && al_truthy(stdHit)) ? 1n : 0n)));
                  const hits = al_wrap((bhits + uhits));
                  const missesTot = al_wrap((al_wrap((btot - bhits)) + umisses));
                  const meta = [
                    outElf,
                    manifestPath,
                    compilerLabel,
                    cacheDir,
                    nUser,
                    includeStdlib,
                    hits,
                    missesTot,
                    uhits,
                    umisses,
                    rtHit,
                    stdHit,
                    nw,
                    bssSize,
                    secret
                  ];
                  return [allX2s, meta, scanNs, tComp0, null, rawsMap];
                }
              }
            }
          }
        }
      }
    }
  }
}

/** Execute the incremental miss pipeline with a materialized private compiler binary path and save the updated plan. */
/** @caps (!io !fs !exec !actors !try) */
function xalRunMissBuild(userPaths, fstats, srcMap, mkey, planPath, manifestPath, outElf, compilerBin, compKey, compilerLabel, secret, target, isA64, cacheDir, nw, bssSize, tTot0, tScan0, stageInfo, tcMode) {
  const rtX2 = xalPathJoin(cacheDir, ("_runtime_" + compKey + ".xao2"));
  const rtRaw = xalReadAuthentic(secret, rtX2);
  const rtHit = al_bool((!(rtRaw === null)));
  const rtEntry = (al_equal(target, "aarch64-linux") ? "xa-compile-rt-xao-a64" : "xa-compile-rt-xao-air-x64");
  const rtJob = (
    (!al_truthy(rtHit))
      ? [sym("base"), compilerBin, rtEntry, "_runtime", cacheDir, rtX2, 200000n, secret]
      : null
  );
  const rtPid = ((al_truthy(rtJob) && (nw > 1n)) ? spawn(xalRtCompileWorker, [self(), rtJob]) : null);
  const rtSeqJob = ((al_truthy(rtJob) && (nw <= 1n)) ? rtJob : null);
  const pres = xalIncrPipeline(userPaths, fstats, srcMap, rtX2, rtHit, rtRaw, rtSeqJob, manifestPath, outElf, compilerBin, compKey, compilerLabel, secret, target, isA64, cacheDir, nw, bssSize, tScan0, tcMode);
  const rtErr = xalJoinRtActor(rtPid);
  const pipeErr = al_at(pres, 4n);
  if (al_truthy(pipeErr)) {
    xalCleanupStageInfo(stageInfo);
    return [null, pipeErr];
  } else if (al_truthy(rtErr)) {
    xalCleanupStageInfo(stageInfo);
    return [null, rtErr];
  } else {
    const allX2s = al_at(pres, 0n);
    const meta = al_at(pres, 1n);
    const scanNs = al_at(pres, 2n);
    const compNs = al_wrap((sysTimeNs() - al_at(pres, 3n)));
    const rawsMap = al_at(pres, 5n);
    const _sp = xalSavePlan(secret, planPath, mkey, al_at(meta, 5n), allX2s);
    return xalFinishBuildStaged(allX2s, null, rawsMap, meta, tTot0, scanNs, compNs, stageInfo);
  }
}

/** Ensure a bit-for-bit verified content-addressed compiler snapshot exists in the private 0700 cache-dir (mode 0700). */
/** @caps (!io !fs !try) */
function xalEnsureCachedCompilerSnap(cacheDir, compKey, compBytes) {
  const snap = xalPathJoin(cacheDir, ("_compiler_" + compKey + ".bin"));
  const st = xalLstatQuiet(snap);
  if ((al_truthy(st) &&
    ((nth(2n, st) & 61440n) === 32768n) &&
    (head(st) === al_len(compBytes)) &&
    (!((nth(2n, st) & 64n) === 0n)) &&
    al_truthy((() => {
      const existing = xalReadInput(snap);
      return (al_truthy(existing) ? al_equal(existing, compBytes) : null);
    })()))) {
    return snap;
  } else {
    const wr = xaTry(
      (() => {
        return xalAtomicWrite(compBytes, snap, 448n, "comp");
      })
    );
    if ((al_eq(al_at(wr, 0n), sym("ok")) && al_truthy(al_at(wr, 1n)))) {
      return snap;
    } else {
      return null;
    }
  }
}

/** Materialize the in-memory compiler bytes into a persistent content-addressed cache snapshot (or staging fallback) on plan miss, then run the build. */
/** @caps (!io !fs !exec !actors !try) */
function xalRunMissWithCompiler(userPaths, fstats, srcMap, mkey, planPath, manifestPath, outElf, compilerBin, compBytes, compKey, compilerLabel, secret, target, isA64, cacheDir, nw, bssSize, tTot0, tScan0, stageInfo, tcMode) {
  if ((!(compilerBin === null))) {
    return xalRunMissBuild(userPaths, fstats, srcMap, mkey, planPath, manifestPath, outElf, compilerBin, compKey, compilerLabel, secret, target, isA64, cacheDir, nw, bssSize, tTot0, tScan0, stageInfo, tcMode);
  } else if ((compBytes === null)) {
    xalCleanupStageInfo(stageInfo);
    return [null, "Cannot write the native compiler snapshot"];
  } else {
    const cachedSnap = xalEnsureCachedCompilerSnap(cacheDir, compKey, compBytes);
    if (al_truthy(cachedSnap)) {
      return xalRunMissBuild(userPaths, fstats, srcMap, mkey, planPath, manifestPath, outElf, cachedSnap, compKey, compilerLabel, secret, target, isA64, cacheDir, nw, bssSize, tTot0, tScan0, stageInfo, tcMode);
    } else {
      const [dir, err] = xalOutputStaging(outElf);
      if (al_truthy(err)) {
        xalCleanupStageInfo(stageInfo);
        return [null, err];
      } else {
        const snapshot = xalPathJoin(dir, "compiler");
        const written = xaTry(
          (() => {
            return bytesWriteFile(compBytes, snapshot, 448n);
          })
        );
        if (al_eq(al_at(written, 0n), sym("ok"))) {
          const [stats, buildErr] = xalRunMissBuild(userPaths, fstats, srcMap, mkey, planPath, manifestPath, outElf, snapshot, compKey, compilerLabel, secret, target, isA64, cacheDir, nw, bssSize, tTot0, tScan0, stageInfo, tcMode);
          xalRmTempDir(dir);
          return [stats, buildErr];
        } else {
          xalRmTempDir(dir);
          xalCleanupStageInfo(stageInfo);
          return [null, "Cannot write the native compiler snapshot"];
        }
      }
    }
  }
}

/** Run an incremental manifest build using a private compiler snapshot (lazy on plan hit), checking aliases, trying the XPL2 plan fast path, and linking. */
/** @param {string} manifestPath @param {string} outElf @param {readonly unknown[]} compiler @param {string} cacheDir @param {XalIntPair} wbPair @caps (!io !fs !exec !actors !try) */
function xalBuildManifestPrivate(manifestPath, outElf, compiler, cacheDir, wbPair) {
  const workers = head(wbPair);
  const bssSize = tail(wbPair);
  const tTot0 = sysTimeNs();
  const compilerBin = al_at(compiler, 0n);
  const compKey = al_at(compiler, 1n);
  const compilerLabel = al_at(compiler, 2n);
  const secret = al_at(compiler, 3n);
  const rawTarget = al_vec_get_or(compiler, 4n, "x86_64-linux");
  const keyPath = al_vec_get_or(compiler, 5n, null);
  const stagingDir = al_vec_get_or(compiler, 6n, null);
  const compBytes = al_vec_get_or(compiler, 7n, null);
  const stageInfo = al_vec_get_or(compiler, 8n, null);
  const preUpaths = al_vec_get_or(compiler, 9n, null);
  const tcMode = al_vec_get_or(compiler, 10n, "");
  const target = xalNormTarget((((rawTarget === null) || al_equal(rawTarget, "")) ? "x86_64-linux" : rawTarget));
  const isA64 = al_equal(target, "aarch64-linux");
  if ((target === null)) {
    xalCleanupStageInfo(stageInfo);
    return [null, ("Invalid target (expected x86_64-linux or aarch64-linux): " + rawTarget)];
  } else if (((workers < 0n) || (workers > 64n))) {
    xalCleanupStageInfo(stageInfo);
    return [null, "Invalid workers (must be 0..64)"];
  } else if (((bssSize < 0n) || (bssSize > 268435456n))) {
    xalCleanupStageInfo(stageInfo);
    return [null, "Invalid bss-size (must be 0..268435456)"];
  } else {
    const nw = ((workers <= 0n) ? 4n : workers);
    const tScan0 = sysTimeNs();
    const planPath = xalPathJoin(cacheDir, xalPlanFileNameFor(target));
    const [calias, cerr] = xalOutputCacheAlias(outElf, cacheDir, keyPath, planPath, stagingDir);
    if (al_truthy(cerr)) {
      xalCleanupStageInfo(stageInfo);
      return [null, cerr];
    } else if (al_truthy(calias)) {
      xalCleanupStageInfo(stageInfo);
      return [null, calias];
    } else {
      const [userPaths, merr] = (al_truthy(preUpaths) ? [preUpaths, null] : xalReadManifest(manifestPath));
      const [alias, aliasErr] = (
  ((!al_truthy(merr)) && (preUpaths === null))
    ? xalOutputInputAlias(outElf, cons(compilerLabel, cons(manifestPath, userPaths)))
    : [null, null]
);
      if (al_truthy(merr)) {
        xalCleanupStageInfo(stageInfo);
        return [null, merr];
      } else if (al_truthy(aliasErr)) {
        xalCleanupStageInfo(stageInfo);
        return [null, aliasErr];
      } else if (al_truthy(alias)) {
        xalCleanupStageInfo(stageInfo);
        return [null, ("XAO output aliases a build input: " + alias)];
      } else {
        const [fstats, srcMap, ferr] = xalHashAllSourcesWithSrcs(userPaths, nw);
        if (al_truthy(ferr)) {
          xalCleanupStageInfo(stageInfo);
          return [null, ferr];
        } else {
          const nUser = xalListLen(userPaths);
          const mkey = xalManifestKey(compKey, fstats);
          const [planOk, pIncStd, pX2s, pRaws] = xalTryLoadPlanPar(secret, planPath, mkey, cacheDir, nw);
          if (al_truthy(planOk)) {
            const scanNs = al_wrap((sysTimeNs() - tScan0));
            const nAll = xalListLen(pX2s);
            const meta = [
              outElf,
              manifestPath,
              compilerLabel,
              cacheDir,
              nUser,
              pIncStd,
              nAll,
              0n,
              nUser,
              0n,
              true,
              true,
              nw,
              bssSize,
              secret
            ];
            return xalFinishBuildStaged(pX2s, pRaws, null, meta, tTot0, scanNs, 0n, stageInfo);
          } else {
            const dupErr = xalManifestDupErrWithSrcs(userPaths, nw, srcMap);
            if (stringp(dupErr)) {
              xalCleanupStageInfo(stageInfo);
              return [null, dupErr];
            } else {
              return xalRunMissWithCompiler(userPaths, fstats, srcMap, mkey, planPath, manifestPath, outElf, compilerBin, compBytes, compKey, compilerLabel, secret, target, isA64, cacheDir, nw, bssSize, tTot0, tScan0, stageInfo, tcMode);
            }
          }
        }
      }
    }
  }
}

/** Self-test helper appending an x86-64 RIP-relative instruction prefix, 4-byte placeholder, and TEXT_REL32 record. */
/** @param {XalStrList} codeRev @param {readonly XalIntStrPair[]} relsRev @param {bigint} curLen @param {string} pfxBytes @param {string} sym_2 */
function xalEmitRip(codeRev, relsRev, curLen, pfxBytes, sym_2) {
  const plen = al_len(pfxBytes);
  const relOff = al_wrap((curLen + plen));
  const nc = cons(bytesU32(0n), cons(pfxBytes, codeRev));
  const nr = cons(cons(relOff, sym_2), relsRev);
  return [nc, nr, al_wrap((relOff + 4n))];
}

/** Self-test helper appending literal machine code bytes to the synthetic object code buffer. */
/** @param {XalStrList} codeRev @param {bigint} curLen @param {string} b */
function xalEmitRaw(codeRev, curLen, b) {
  return [cons(b, codeRev), al_wrap((curLen + al_len(b)))];
}

/** Construct a synthetic x86-64 XaoObject verifying global bounds, exports table, and cross-object relocations (returns exit code 42). */
/** @returns {readonly unknown[]} */
function xalSelfTestBuildObj2() {
  const [c1, r1, l1] = xalEmitRip(null, null, 0n, xalBytesOf([72n, 141n, 5n]), "xg_const_val");
  const [c2, l2] = xalEmitRaw(c1, l1, xalBytesOf([72n, 199n, 0n, 10n, 0n, 0n, 0n]));
  const [c3, r3, l3] = xalEmitRip(c2, r1, l2, xalBytesOf([72n, 141n, 5n]), "xm_mut_accum");
  const [c4, l4] = xalEmitRaw(c3, l3, xalBytesOf([72n, 199n, 0n, 2n, 0n, 0n, 0n, 195n]));
  const pad = xalAlignPad(l4, 16n);
  const c5 = ((pad > 0n) ? cons(xalNops(pad), c4) : c4);
  const fnOff = al_wrap((l4 + pad));
  const [c6, r6, l6] = xalEmitRip(c5, r3, fnOff, xalBytesOf([72n, 141n, 53n]), "obj2_glob_bounds");
  const [c7, l7] = xalEmitRaw(c6, l6, xalBytesOf([72n, 139n, 6n, 72n, 59n, 70n, 8n, 116n, 6n, 184n, 91n, 0n, 0n, 0n, 195n]));
  const [c8, r8, l8] = xalEmitRip(c7, r6, l7, xalBytesOf([72n, 141n, 21n]), "xg_const_val");
  const [c9, l9] = xalEmitRaw(c8, l8, xalBytesOf([
  72n,
  59n,
  86n,
  8n,
  115n,
  6n,
  184n,
  92n,
  0n,
  0n,
  0n,
  195n,
  72n,
  59n,
  86n,
  16n,
  114n,
  6n,
  184n,
  92n,
  0n,
  0n,
  0n,
  195n
]));
  const [c10, l10] = xalEmitRaw(c9, l9, xalBytesOf([72n, 139n, 70n, 16n, 72n, 59n, 70n, 24n, 116n, 6n, 184n, 93n, 0n, 0n, 0n, 195n]));
  const [c11, r11, l11] = xalEmitRip(c10, r8, l10, xalBytesOf([72n, 141n, 13n]), "xm_mut_accum");
  const [c12, l12] = xalEmitRaw(c11, l11, xalBytesOf([
  72n,
  59n,
  78n,
  24n,
  115n,
  6n,
  184n,
  94n,
  0n,
  0n,
  0n,
  195n,
  72n,
  59n,
  78n,
  32n,
  114n,
  6n,
  184n,
  94n,
  0n,
  0n,
  0n,
  195n
]));
  const [c13, l13] = xalEmitRaw(c12, l12, xalBytesOf([72n, 139n, 70n, 32n, 72n, 59n, 70n, 40n, 116n, 6n, 184n, 95n, 0n, 0n, 0n, 195n]));
  const [c14, r14, l14] = xalEmitRip(c13, r11, l13, xalBytesOf([76n, 139n, 5n]), "obj2_exports_ref");
  const [c15, l15] = xalEmitRaw(c14, l14, xalBytesOf([77n, 139n, 0n]));
  const [c16, r16, l16] = xalEmitRip(c15, r14, l15, xalBytesOf([76n, 141n, 13n]), "obj2_name_cstr");
  const [c17, l17] = xalEmitRaw(c16, l16, xalBytesOf([77n, 57n, 200n, 116n, 6n, 184n, 99n, 0n, 0n, 0n, 195n, 72n, 139n, 2n, 72n, 3n, 1n]));
  const [c18, r18, l18] = xalEmitRip(c17, r16, l17, xalBytesOf([76n, 139n, 5n]), "rt_ptr_to_obj2");
  const [c19, _l19] = xalEmitRaw(c18, l18, xalBytesOf([73n, 3n, 0n, 195n]));
  const cdata = bytesConcat([bytesU64(30n), bytesU64(0n), "mock-fn", bytesByte(0n), bytesU64(0n), xalZeros(48n)]);
  return xalBuildObj("o_mock2_", "init_obj2", null, bytesConcat(reverse(c19)), [cons("init_obj2", 0n), cons("obj2_get_exit_code", fnOff)], reverse(r18), bytesU64(0n), [cons("xg_const_val", 0n)], bytesU64(0n), [cons("xm_mut_accum", 0n)], cdata, [
    cons("obj2_cval", 0n),
    cons("obj2_clo_ptr", 8n),
    cons("obj2_name_cstr", 16n),
    cons("obj2_exports_ref", 24n),
    cons("obj2_glob_bounds", 32n)
  ], [
    cons(8n, "obj2_get_exit_code"),
    cons(24n, "xa_exports_table"),
    cons(32n, "xa_user_globals_start"),
    cons(40n, "xa_const_globals_start"),
    cons(48n, "xa_const_globals_end"),
    cons(56n, "xa_mut_globals_start"),
    cons(64n, "xa_mut_globals_end"),
    cons(72n, "xa_user_globals_end")
  ], [["mock-fn", "obj2_clo_ptr", "obj2_name_cstr", 0n]]);
}

/** Self-test suite validating signature scanning, module exports, XSG8 round-trip, !unique/cap masks, XIF1 parsing, and CLI bounds. */
function xalRunSelfTestSigs() {
  const sample = bytesConcat(
    [
      "; comment (def fake (x) x)\n",
      "(def g-str () \"(def in-str (a) a)\")\n",
      "'(def quoted-fn (q) q)\n",
      "'\"str-clears-quote\" (def after-str (s) s)\n",
      "(defun add-two ; inline comment\n",
      "  (a b) (+ a b *ext-g* (ext-fn a)))\n",
      "(def- helper () nil)\n",
      "(def zero-nil nil 7)\n"
    ]
  );
  const sig = xalScanSigs(sample);
  const df = al_at(sig, 0n);
  const ldf = al_at(sig, 1n);
  const refs = al_at(sig, 3n);
  const extE0 = cons("ext-fn", 1n);
  const extE1 = cons("mut", cons(1n, 1n));
  const extE2 = cons("log1", cons(1n, cons(0n, 1n)));
  const extE3 = cons("um", cons(2n, cons(1n, 257n)));
  const extStr = xalFormatExterns([extE0, extE1, extE2, extE3]);
  if ((!((al_len(df) === 4n) &&
    (df.get("g-str") === 0n) &&
    (df.get("after-str") === 1n) &&
    (df.get("add-two") === 2n) &&
    (df.get("zero-nil") === 0n)))) {
    return "Self-test failed: bad defuns map";
  } else if ((!((al_len(ldf) === 1n) && (ldf.get("helper") === 0n)))) {
    return "Self-test failed: bad local-defuns map";
  } else if ((!(refs.has("*ext-g*") && refs.has("ext-fn")))) {
    return "Self-test failed: missing referenced_syms";
  } else if ((refs.has("fake") || refs.has("in-str"))) {
    return "Self-test failed: comment or string leaked into referenced_syms";
  } else if (df.has("quoted-fn")) {
    return "Self-test failed: quoted-fn wrongly recorded as defun";
  } else if ((!(al_equal(extStr, "((\"ext-fn\" . 1) (\"mut\" 1 . 1) (\"log1\" 1 0 . 1) (\"um\" 2 1 . 257))\n")))) {
    return ("Self-test failed: bad format-externs: " + extStr);
  } else if (al_truthy((() => {
    const evilNm = "z . 0)) ((xif-sig \"id-vec\" 1 (def id-vec (v) -> !vec nil))) ;";
    const evilExt = xalFormatExterns([cons(evilNm, 0n)]);
    const parsedE = parseLisp(evilExt);
    return al_bool((!(pairp(parsedE) &&
      (tail(parsedE) === null) &&
      pairp(head(parsedE)) &&
      (tail(head(parsedE)) === null) &&
      al_equal(head(head(head(parsedE))), evilNm) &&
      (tail(head(head(parsedE))) === 0n))));
  })())) {
    return "Self-test failed: xal-format-externs did not neutralize symbol injection";
  } else if ((!(al_at(xalScanSigs("(def f (xs) `(1 ,@xs))\n"), 3n)).has("xa-std-proper-list-p"))) {
    return "Self-test failed: ,@ splice scanner missed xa-std-proper-list-p ref";
  } else if ((!(al_truthy(xalIsIntSlice("99999999999999999999", 0n, 20n))))) {
    return "Self-test failed: BigInt token should scan as integer";
  } else {
    const modSample = bytesConcat(
      [
        "(import base)\n",
        "(module util.math (export add typed)\n",
        "  (import helper :as h)\n",
        "  (def- priv (x) x)\n",
        "  (def unexp () 1)\n",
        "  (def add (a b) (+ a b))\n",
        "  (def typed ((x i64) (y (vec i64))) -> i64 (+ x 1)))\n"
      ]
    );
    const msig = xalScanSigs(modSample);
    const mdf = al_at(msig, 0n);
    const mldf = al_at(msig, 1n);
    const mimps = al_at(msig, 4n);
    if ((!((al_len(mdf) === 2n) &&
      (mdf.get("util.math/add") === 2n) &&
      (mdf.get("util.math/typed") === 2n)))) {
      return "Self-test failed: bad module exported defuns map";
    } else if ((!((al_len(mldf) === 2n) &&
      (mldf.get("util.math/priv") === 1n) &&
      (mldf.get("util.math/unexp") === 0n)))) {
      return "Self-test failed: bad module local-defuns map";
    } else if ((!(mimps.has("base") && mimps.has("helper")))) {
      return "Self-test failed: missing module imports";
    } else {
      const [_ov, okOv] = xalParseIntSlice("99999999999999999999", 0n, 20n);
      if (al_truthy(okOv)) {
        return "Self-test failed: integer overflow was not rejected";
      } else {
        const [_o1, eW] = xalParseCli(["--workers", "65"], xalDefaultCliOpts());
        if ((eW === null)) {
          return "Self-test failed: --workers 65 was not rejected";
        } else {
          const [_o2, eB] = xalParseCli(["--bss-size", "268435457"], xalDefaultCliOpts());
          if ((eB === null)) {
            return "Self-test failed: --bss-size > 256MiB was not rejected";
          } else {
            const xifErr = (() => {
              const e1 = xalRunSelfTestXif();
              if (al_truthy(e1)) {
                return e1;
              } else {
                return xalRunSelfTestXifClosure();
              }
            })();
            if (al_truthy(xifErr)) {
              return xifErr;
            } else {
              const sA1 = al_at(xalScanSigs("(struct pt (x i64))\n"), 7n);
              const sA2 = al_at(xalScanSigs("(struct pt (x i64) (y i64))\n"), 7n);
              const sB1 = al_at(xalScanSigs("(data box (Box (v i64)))\n"), 7n);
              const sB2 = al_at(xalScanSigs("(data box (Box (v i64)) Empty)\n"), 7n);
              const sC1 = al_at(xalScanSigs("(defmacro m (x) x)\n"), 7n);
              const sC2 = al_at(xalScanSigs("(defmacro m (x) (+ x 1))\n"), 7n);
              const sD1 = al_at(xalScanSigs("(module foo (export a) (import b :only (x) :as c) (def a () 1))\n"), 7n);
              const sD2 = al_at(xalScanSigs("(module foo (export a) (import b :only (x y) :as c) (def a () 1))\n"), 7n);
              const sD3 = al_at(xalScanSigs("(module foo (export a) (import b :only (x) :as d) (def a () 1))\n"), 7n);
              const sD4 = al_at(xalScanSigs("(module foo (export a e) (import b :only (x) :as c) (def a () 1))\n"), 7n);
              const cmap0 = mapPut(new Map(), "u.aln", xalScanSummary("(struct pt (x i64))\n(def f () 1)\n", 30n, 7n, "0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef"));
              const blob = xalEncSigEntries(["u.aln"], cmap0, [bytesU32(1n), "XSG8"]);
              const cmap1 = xalDecSigEntries(blob, 8n, al_len(blob), 1n, new Map());
              const sumU = xalScanSummary("(def mut ((v !vec)) -> !vec v)\n", 31n, 1n, "1111111111111111111111111111111111111111111111111111111111111111");
              const sumS = xalScanSummary("(def mut ((v vec)) -> vec v)\n", 30n, 1n, "2222222222222222222222222222222222222222222222222222222222222222");
              const umapU = xalUnpackU64Map(al_at(sumU, 8n));
              const umapS = xalUnpackU64Map(al_at(sumS, 8n));
              const extU = xalFormatExterns([cons("mut", xalExtSigVal("mut", 1n, umapU, new Map()))]);
              const extS = xalFormatExterns([cons("mut", xalExtSigVal("mut", 1n, umapS, new Map()))]);
              const sumM = xalScanSummary("(def mfn ((a i64) (b !i64-vec) (c (vec i64)) (d !map (> (len d) 0))) -> i64 0)\n", 79n, 1n, "3333333333333333333333333333333333333333333333333333333333333333");
              const umapM = xalUnpackU64Map(al_at(sumM, 8n));
              const sumMod = xalScanSummary("(module um (export mu) (def mu ((v !vec)) -> !vec v) (def hu ((v !vec)) v))\n", 73n, 1n, "4444444444444444444444444444444444444444444444444444444444444444");
              const umapMod = xalUnpackU64Map(al_at(sumMod, 8n));
              const sumC0 = xalScanSummary("(def cfn (x) x)\n", 15n, 1n, "5555555555555555555555555555555555555555555555555555555555555555");
              const sumC1 = xalScanSummary("(def cfn (x) !io (print x))\n", 27n, 1n, "6666666666666666666666666666666666666666666666666666666666666666");
              const sumC2 = xalScanSummary("(def cret ((x i64)) -> (vec i64) (!fs-ro !dyn) x)\n", 50n, 1n, "7777777777777777777777777777777777777777777777777777777777777777");
              const sumC3 = xalScanSummary("(def cnil nil -> (i64 (> result 0)) (!io !try) 1)\n", 49n, 1n, "8888888888888888888888888888888888888888888888888888888888888888");
              const sumCm = xalScanSummary("(module cm (export cpub) (def cpub () !exec 1) (def chid () !net 2))\n", 73n, 1n, "9999999999999999999999999999999999999999999999999999999999999999");
              const sumFfi1 = xalScanSummary("(def f1 (p) !ffi (ffi-ptr-add p 8))\n", 36n, 1n, "c1c1c1c1c1c1c1c1c1c1c1c1c1c1c1c1c1c1c1c1c1c1c1c1c1c1c1c1c1c1c1c1");
              const sumFfi2 = xalScanSummary("(def f2 (p) (!ffi !ffi) (ffi-read-i64 p 0))\n", 44n, 1n, "c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2");
              const sumFfi3 = xalScanSummary("(def f3 (p) (!io !ffi) (ffi-write-i64 p 0 1))\n", 46n, 1n, "c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3");
              const sumExt1 = xalScanSummary("(extern-c c-hypot \"hypot\" ((x f64) (y f64)) -> f64)\n", 52n, 1n, "c4c4c4c4c4c4c4c4c4c4c4c4c4c4c4c4c4c4c4c4c4c4c4c4c4c4c4c4c4c4c4c4");
              const sumExt2 = xalScanSummary("(extern-c c-hypot \"hypot\" ((x f64) (y f64)) -> i64)\n", 52n, 1n, "c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5");
              const cpmC0 = xalUnpackU64Map(al_at(sumC0, 9n));
              const cpmC1 = xalUnpackU64Map(al_at(sumC1, 9n));
              const cpmC2 = xalUnpackU64Map(al_at(sumC2, 9n));
              const cpmC3 = xalUnpackU64Map(al_at(sumC3, 9n));
              const cpmCm = xalUnpackU64Map(al_at(sumCm, 9n));
              const cpmF1 = xalUnpackU64Map(al_at(sumFfi1, 9n));
              const cpmF2 = xalUnpackU64Map(al_at(sumFfi2, 9n));
              const cpmF3 = xalUnpackU64Map(al_at(sumFfi3, 9n));
              const ccache0 = mapPut(new Map(), "c.aln", sumC1);
              const cblob = xalEncSigEntries(["c.aln"], ccache0, [bytesU32(1n), "XSG8"]);
              const ccache1 = xalDecSigEntries(cblob, 8n, al_len(cblob), 1n, new Map());
              const sumMm = xalScanSummary("(module m (def helper () 99))\n(module n (export g) (def g () (helper)))\n", 72n, 1n, "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa");
              const sumMmLoc = xalScanSummary("(module m (def helper () 99) (def f () (helper)))\n", 50n, 1n, "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb");
              const hlpTok = (bytesU32(6n) + "helper");
              const fTok = (bytesU32(1n) + "f");
              if (((stringFind(al_at(sumMm, 5n), hlpTok, 0n) < 0n) ||
                (stringFind(al_at(sumMmLoc, 5n), hlpTok, 0n) >= 0n) ||
                (stringFind(al_at(sumMmLoc, 10n), hlpTok, 0n) < 0n))) {
                return "Self-test failed: cross-module top-level extern hidden by sibling module def";
              } else if ((al_equal(sA1, sA2) ||
                al_equal(sB1, sB2) ||
                al_equal(sC1, sC2) ||
                al_equal(sD1, sD2) ||
                al_equal(sD1, sD3) ||
                al_equal(sD1, sD4) ||
                (!(al_equal(al_at(cmap1.get("u.aln"), 7n), sA1))) ||
                (stringFind(al_at(cmap1.get("u.aln"), 10n), fTok, 0n) < 0n))) {
                return "Self-test failed: XSG8 decl signature or pruned-refs round-trip mismatch";
              } else if (((!(al_equal(umapU.get("mut"), 1n))) ||
                umapS.has("mut") ||
                al_equal(al_at(sumU, 7n), al_at(sumS, 7n)) ||
                (!(al_equal(umapM.get("mfn"), 10n))) ||
                (!(al_equal(umapMod.get("um/mu"), 1n))) ||
                umapMod.has("um/hu"))) {
                return "Self-test failed: !unique umask extraction or hash invalidation";
              } else if (((!(al_equal(extU, "((\"mut\" 1 . 1))\n"))) || (!(al_equal(extS, "((\"mut\" . 1))\n"))))) {
                return ("Self-test failed: !unique externs formatting: " + extU + " / " + extS);
              } else if ((cpmC0.has("cfn") ||
                (!(al_equal(cpmC1.get("cfn"), 1n))) ||
                al_equal(al_at(sumC0, 7n), al_at(sumC1, 7n)) ||
                (!(al_equal(cpmC2.get("cret"), 258n))) ||
                (!(al_equal(cpmC3.get("cnil"), 129n))) ||
                (!(al_equal(cpmCm.get("cm/cpub"), 16n))) ||
                cpmCm.has("cm/chid") ||
                (!(al_equal(al_at(ccache1.get("c.aln"), 9n), al_at(sumC1, 9n)))) ||
                (!(al_equal(cpmF1.get("f1"), 512n))) ||
                (!(al_equal(cpmF2.get("f2"), 512n))) ||
                (!(al_equal(cpmF3.get("f3"), 513n))) ||
                al_equal(al_at(sumExt1, 7n), al_at(sumExt2, 7n)) ||
                (!al_truthy(xalCchkMaskValidP(512n))) ||
                (!al_truthy(xalCchkMaskValidP(1023n))) ||
                al_truthy(xalCchkMaskValidP(1024n)) ||
                (!al_truthy(xalCchkMaskValidP(66048n))) ||
                (!al_truthy(xalCchkMaskValidP(66559n))) ||
                al_truthy(xalCchkMaskValidP(66560n)) ||
                (!(al_truthy(xalUnitMayHaveIfaceP("(extern-c c-h \"hypot\" ((x f64)) -> f64)\n")))) ||
                (!(al_truthy(xalUnitMayHaveIfaceP("(export-c \"my_fn\" my-fn ((x i64)) -> i64)\n")))))) {
                return "Self-test failed: effect cap cmask scan, !ffi bit 9, hash invalidation, or XSG8 cap round-trip";
              } else {
                return null;
              }
            }
          }
        }
      }
    }
  }
}

/** Interface (XIF1) protocol: trigger/meta/sig lines parse, escaped weird names round-trip, bad input is rejected */
function xalRunSelfTestXif() {
  const txt = bytesConcat(
    [
      "XIF1\n",
      "T pt make-pt mod:m a\\sb\n",
      "M (__xa_struct_meta \"pt\" 1 (0) 0 (any) nil)\n",
      "S make-pt 1 (def make-pt ((x any)) -> pt nil)\n",
      "S a\\s\"b 1 (def |a \"b| ((x i64)) -> i64 nil)\n"
    ]
  );
  const [rec, err] = xalXifParse(txt);
  if (al_truthy(err)) {
    return ("Self-test failed: interface parse: " + err);
  } else if ((!(al_equal(al_at(rec, 0n), ["pt", "make-pt", "mod:m", "a b"]) &&
    (xalListLen(al_at(rec, 1n)) === 1n) &&
    al_equal(head(al_at(rec, 1n)), "(__xa_struct_meta \"pt\" 1 (0) 0 (any) nil)") &&
    (xalListLen(al_at(rec, 2n)) === 2n) &&
    al_equal(al_at(head(al_at(rec, 2n)), 0n), "make-pt") &&
    (al_at(head(al_at(rec, 2n)), 1n) === 1n) &&
    al_equal(al_at(head(al_at(rec, 2n)), 2n), "(def make-pt ((x any)) -> pt nil)") &&
    al_equal(al_at(head(tail(al_at(rec, 2n))), 0n), "a \"b") &&
    al_equal(xalXifMetaName("(__xa_struct_meta \"p\\\"t\" 1)"), "p\"t")))) {
    return "Self-test failed: bad interface record";
  } else {
    const smap = mapPut(new Map(), "a \"b", [0n, 1n, "(def |a \"b| ((x i64)) -> i64 nil)"]);
    const sits = xalXifSigItems(["a \"b"], smap, null);
    const parsedS = parseLisp(head(sits));
    if ((!(pairp(parsedS) && (tail(parsedS) === null) && al_equal(nth(1n, head(parsedS)), "a \"b")))) {
      return "Self-test failed: xal-xif-sig-items did not escape quote in name";
    } else {
      const [_r2, e2] = xalXifParse("XIF0\n");
      const [_r3, e3] = xalXifParse("XIF1\nS broken\n");
      const [_r4, e4] = xalXifParse("XIF1\nS f 1 (def g (x) nil)\n");
      const [_r5, e5] = xalXifParse("XIF1\nS f 1 (def f (x) nil) (def h () nil)\n");
      const [_r6, e6] = xalXifParse("XIF1\nM (def bogus () 1)\n");
      const [_r7, e7] = xalXifParse("XIF1\nT bad\\q\n");
      if ((!(al_truthy(e2) &&
        al_truthy(e3) &&
        al_truthy(e4) &&
        al_truthy(e5) &&
        al_truthy(e6) &&
        al_truthy(e7)))) {
        return "Self-test failed: malformed interface accepted";
      } else {
        const [k1, m1] = xalIfaceHeaderKey("(struct pt (x i64))\n(def f ((a i64)) -> i64 (+ a 1))\n", "fh1");
        const [k2, m2] = xalIfaceHeaderKey("; comment\n(struct pt (x i64))\n(def f ((a i64)) -> i64 (+ a 999))\n", "fh2");
        const [k3, m3] = xalIfaceHeaderKey("(struct pt (x i64))\n(def f ((a i64)) -> f64 (+ a 1))\n", "fh3");
        const [k4, m4] = xalIfaceHeaderKey("(def plain (x) (+ x 1))\n", "fh4");
        const [k5, m5] = xalIfaceHeaderKey("(defmacro m (x) x)\n(def f ((a i64)) -> i64 a)\n", "fh5");
        const [k6, m6] = xalIfaceHeaderKey("(def |f x| ((a i64)) -> i64 a)\n", "fh6");
        if ((!(al_truthy(m1) && al_truthy(m2) && al_equal(k1, k2) && (!(al_equal(k1, "fh1")))))) {
          return "Self-test failed: xal-iface-header-key changed on body-only edit";
        } else if (((!al_truthy(m3)) || al_equal(k1, k3))) {
          return "Self-test failed: xal-iface-header-key missed return-type change";
        } else if (al_truthy(m4)) {
          return "Self-test failed: xal-iface-header-key false positive on untyped file";
        } else if ((!(al_truthy(m5) && al_equal(k5, "fh5")))) {
          return "Self-test failed: xal-iface-header-key did not fail closed on defmacro";
        } else if ((!(al_truthy(m6) && al_equal(k6, "fh6")))) {
          return "Self-test failed: xal-iface-header-key did not fail closed on |...|";
        } else {
          return xalRunSelfTestT7Types();
        }
      }
    }
  }
}

/** Verify XIF1 stub validation, header-key invalidation, and XSG8 sig scanning for T7 effect-poly defs and new types. */
function xalRunSelfTestT7Types() {
  const stubOpt = "(def (option-map a b !e) ((o (Option a)) (f (fn (a) b !e))) -> (Option b) !e nil)";
  const stubT7 = "(def (t7-fn !e) ((x (? i64)) (t (tuple i64 str)) (fut (future i64))) -> (? (tuple i64 str)) (!io !e) nil)";
  const stubBadHdr = "(def (bad-fn 123) ((x i64)) -> i64 nil)";
  const srcEff1 = "(def (option-map a b !e) ((o (Option a)) (f (fn (a) b !e))) -> (Option b) !e (match o ((Some x) (Some (f x))) (None None)))\n";
  const srcEff2 = "(def (option-map a b !e) ((o (Option a)) (f (fn (a) b !e))) -> (Option b) !e (match o ((Some x) (Some (f x))) (None (None))))\n";
  const srcEff3 = "(def (option-map a b !e) ((o (Option a)) (f (fn (a) b !e))) -> (Option b) (!io !e) (match o ((Some x) (Some (f x))) (None None)))\n";
  const srcEff4 = "(def (option-map a b !e) ((o (Option a)) (f (fn (a) b (!io !e)))) -> (Option b) !e (match o ((Some x) (Some (f x))) (None None)))\n";
  const srcCap1 = "(def log-x ((x i64)) -> i64 !io x)\n";
  const srcCap2 = "(def log-x ((x i64)) -> i64 !net x)\n";
  const srcT7a = "(def f ((x (? i64)) (t (tuple i64 str)) (fut (future i64))) -> (? (tuple i64 str)) (if (null x) nil (vec (force fut) \"ok\")))\n";
  const srcT7b = "(def f ((x (? i64)) (t (tuple i64 str)) (fut (future i64))) -> (? (tuple i64 str)) nil)\n";
  const srcT7c = "(def f ((x (? str)) (t (tuple i64 str)) (fut (future i64))) -> (? (tuple i64 str)) nil)\n";
  const srcType1 = "(type OptInt (? i64))\n";
  const srcType2 = "(type OptInt (? str))\n";
  const sigEff = xalScanSigs(srcEff1);
  const sigIoe = xalScanSigs(srcEff3);
  const sigRev = xalScanSigs("(def (rev-cap !e) ((f (fn () i64 (!e !net)))) -> i64 (!e !net) (f))\n");
  const sigMod = xalScanSigs("(module em (export om) (def (om a b !e) ((o (Option a)) (f (fn (a) b !e))) -> (Option b) (!io !e) o))\n");
  const dhT1 = al_at(xalScanSigs(srcType1), 7n);
  const dhT2 = al_at(xalScanSigs(srcType2), 7n);
  if ((!(al_truthy(xalXifValidStubP("option-map", stubOpt))))) {
    return "Self-test failed: xal-xif-valid-stub-p rejected effect-poly option-map stub";
  } else if ((!(al_truthy(xalXifValidStubP("t7-fn", stubT7))))) {
    return "Self-test failed: xal-xif-valid-stub-p rejected T7 (?/tuple/future/!e) stub";
  } else if (al_truthy(xalXifValidStubP("bad-fn", stubBadHdr))) {
    return "Self-test failed: xal-xif-valid-stub-p accepted non-symbol generic header";
  } else if (al_truthy(xalXifValidStubP("bad-dot", "(def (bad-dot a) (x) nil . tail)"))) {
    return "Self-test failed: xal-xif-valid-stub-p accepted improper stub list";
  } else if ((!(((al_at(sigEff, 0n)).get("option-map") === 2n) &&
    (!(al_at(sigEff, 9n)).has("option-map")) &&
    ((al_at(sigIoe, 0n)).get("option-map") === 2n) &&
    ((al_at(sigIoe, 9n)).get("option-map") === 1n) &&
    ((al_at(sigRev, 0n)).get("rev-cap") === 1n) &&
    ((al_at(sigRev, 9n)).get("rev-cap") === 8n) &&
    ((al_at(sigMod, 0n)).get("em/om") === 2n) &&
    ((al_at(sigMod, 9n)).get("em/om") === 1n) &&
    (al_len(al_at(xalScanSigs("(def (. a) (x) x)\n(def (g . b) (x) x)\n"), 0n)) === 0n)))) {
    return "Self-test failed: XSG8 scanner missed generic/effect-poly def arity, cap mask, or malformed header rejection";
  } else if (al_equal(dhT1, dhT2)) {
    return "Self-test failed: XSG8 decl hash missed (type ...) alias change";
  } else if ((!(al_truthy(xalUnitMayHaveIfaceP(srcEff1)) &&
    al_truthy(xalUnitMayHaveIfaceP(srcT7a)) &&
    al_truthy(xalUnitMayHaveIfaceP(srcType1)) &&
    al_truthy(xalUnitMayHaveIfaceP("(def f (x) !io (print x))\n")) &&
    al_truthy(xalUnitMayHaveIfaceP("(def f (x) (!io !net) (print x))\n")) &&
    al_truthy(xalUnitMayHaveIfaceP("(def f (x) (|!io|) (print x))\n")) &&
    al_truthy(xalUnitMayHaveIfaceP("(def f (x) (\\!io) (print x))\n")) &&
    al_truthy(xalUnitMayHaveIfaceP("(def f (x) (|!io| !net) (print x))\n")) &&
    (!(al_truthy(xalUnitMayHaveIfaceP("(def plain (x) (+ x 1))\n"))))))) {
    return "Self-test failed: xal-unit-may-have-iface-p regression on T7 forms";
  } else {
    const [ke1, me1] = xalIfaceHeaderKey(srcEff1, "e1");
    const [ke2, me2] = xalIfaceHeaderKey(srcEff2, "e2");
    const [ke3, me3] = xalIfaceHeaderKey(srcEff3, "e3");
    const [ke4, me4] = xalIfaceHeaderKey(srcEff4, "e4");
    const [kc1, mc1] = xalIfaceHeaderKey(srcCap1, "c1");
    const [kc2, mc2] = xalIfaceHeaderKey(srcCap2, "c2");
    const [kt1, mt1] = xalIfaceHeaderKey(srcT7a, "t1");
    const [kt2, mt2] = xalIfaceHeaderKey(srcT7b, "t2");
    const [kt3, mt3] = xalIfaceHeaderKey(srcT7c, "t3");
    if ((!(al_truthy(me1) && al_truthy(me2) && al_equal(ke1, ke2) && (!(al_equal(ke1, "e1")))))) {
      return "Self-test failed: xal-iface-header-key failed on effect-poly body-only edit";
    } else if (((!al_truthy(me3)) || al_equal(ke1, ke3))) {
      return "Self-test failed: xal-iface-header-key missed !e -> (!io !e) cap change";
    } else if (((!al_truthy(me4)) || al_equal(ke1, ke4))) {
      return "Self-test failed: xal-iface-header-key missed fn effect param change";
    } else if (((!al_truthy(mc1)) || (!al_truthy(mc2)) || al_equal(kc1, kc2))) {
      return "Self-test failed: xal-iface-header-key missed !io -> !net cap change";
    } else if ((!(al_truthy(mt1) && al_truthy(mt2) && al_equal(kt1, kt2) && (!(al_equal(kt1, "t1")))))) {
      return "Self-test failed: xal-iface-header-key changed on (?/tuple/future) body-only edit";
    } else if (((!al_truthy(mt3)) || al_equal(kt1, kt3))) {
      return "Self-test failed: xal-iface-header-key missed (? i64) -> (? str) change";
    } else {
      return xalRunSelfTestT7MultiUnitEff();
    }
  }
}

/** Verify multi-unit XIF1/XSG8 propagation and !e -> (!io !e) header-key invalidation for effect-polymorphic apply-e. */
function xalRunSelfTestT7MultiUnitEff() {
  const stubAe = "(def (apply-e !e) ((f (fn (i64) i64 !e)) (x i64)) -> i64 !e nil)";
  const stubAeIo = "(def (apply-e !e) ((f (fn (i64) i64 !e)) (x i64)) -> i64 (!io !e) nil)";
  const srcU0E = "(def (apply-e !e) ((f (fn (i64) i64 !e)) (x i64)) -> i64 !e (f x))\n";
  const srcU0E2 = "(def (apply-e !e) ((f (fn (i64) i64 !e)) (x i64)) -> i64 !e (+ (f x) 1))\n";
  const srcU0Ioe = "(def (apply-e !e) ((f (fn (i64) i64 !e)) (x i64)) -> i64 (!io !e) (f x))\n";
  const srcU0NoretE = "(def (apply-e !e) ((f (fn (i64) i64 !e)) (x i64)) !e (f x))\n";
  const srcU0NoretIoe = "(def (apply-e !e) ((f (fn (i64) i64 !e)) (x i64)) (!io !e) (f x))\n";
  const srcU1 = "(def main () -> i64 !io (apply-e (lambda ((n i64)) -> i64 (+ n 1)) 41))\n";
  const xifU0Txt = ("XIF1\nT apply-e\nS apply-e 2 " + stubAe + "\n");
  const sumU0E = xalScanSummary(srcU0E, al_len(srcU0E), 1n, "1111111111111111111111111111111111111111111111111111111111111111");
  const sumU0Ioe = xalScanSummary(srcU0Ioe, al_len(srcU0Ioe), 2n, "2222222222222222222222222222222222222222222222222222222222222222");
  const sumU1 = xalScanSummary(srcU1, al_len(srcU1), 1n, "3333333333333333333333333333333333333333333333333333333333333333");
  const cmU0E = xalUnpackU64Map(al_at(sumU0E, 9n));
  const cmU0Ioe = xalUnpackU64Map(al_at(sumU0Ioe, 9n));
  const [recU0, perr] = xalXifParse(xifU0Txt);
  if ((al_truthy(perr) ||
    (!(al_truthy(xalXifValidStubP("apply-e", stubAe)))) ||
    (!(al_truthy(xalXifValidStubP("apply-e", stubAeIo)))))) {
    return "Self-test failed: XIF1 rejected apply-e effect-poly stub";
  } else {
    const imap = mapPut(mapPut(new Map(), 0n, recU0), 1n, [null, null, null]);
    const ictx = xalXifContext(imap, 2n, new Map());
    const xifForU1 = xalXifTextFor(1n, al_at(sumU1, 5n), al_at(sumU1, 10n), "", ictx);
    const [ka1, ma1] = xalIfaceHeaderKey(srcU0E, "ae1");
    const [ka2, ma2] = xalIfaceHeaderKey(srcU0E2, "ae2");
    const [ka3, ma3] = xalIfaceHeaderKey(srcU0Ioe, "ae3");
    const [kn1, mn1] = xalIfaceHeaderKey(srcU0NoretE, "an1");
    const [kn2, mn2] = xalIfaceHeaderKey(srcU0NoretIoe, "an2");
    if ((stringFind(xifForU1, ("(xif-sig \"apply-e\" 2 " + stubAe + ")"), 0n) < 0n)) {
      return "Self-test failed: multi-unit XIF1 did not propagate apply-e effect-poly stub to caller unit";
    } else if ((cmU0E.has("apply-e") ||
      (!(cmU0Ioe.get("apply-e") === 1n)) ||
      al_equal(al_at(sumU0E, 7n), al_at(sumU0Ioe, 7n)))) {
      return "Self-test failed: XSG8 cmask or decl-hash missed apply-e !e -> (!io !e) change";
    } else if ((!(al_truthy(ma1) && al_truthy(ma2) && al_equal(ka1, ka2) && (!(al_equal(ka1, "ae1")))))) {
      return "Self-test failed: xal-iface-header-key changed on apply-e body-only edit";
    } else if (((!al_truthy(ma3)) || al_equal(ka1, ka3))) {
      return "Self-test failed: xal-iface-header-key missed apply-e !e -> (!io !e) invalidation";
    } else if (((!al_truthy(mn1)) || (!al_truthy(mn2)) || al_equal(kn1, kn2))) {
      return "Self-test failed: xal-iface-header-key missed no-ret apply-e !e -> (!io !e) invalidation";
    } else {
      return xalRunSelfTestW8Fixes();
    }
  }
}

/**
 * Verify W8 linker fixes: string return type + !io cap scanning, sole-body !io/(!io) not misparsed as caps,
 * untyped (values ...) XIF1 trigger, bit-16 clo-ok verification, CAP_CHECKED high-bit rejection at the
 * XAO1, binary cchk, and link-check boundaries, the private-xao-v8 cache key bump, and the tc CLI flags.
 */
function xalRunSelfTestW8Fixes() {
  const sStr = xalScanSigs("(def f () -> \"i64\" !io (print 1))\n");
  const sSb1 = xalScanSigs("(def f (!io) !io)\n");
  const sSb2 = xalScanSigs("(def f () (!io))\n");
  const cmStr = al_at(sStr, 9n);
  const cmSb1 = al_at(sSb1, 9n);
  const cmSb2 = al_at(sSb2, 9n);
  const mvSrc = "(def get-p () (values 1 2))\n";
  const baseOpts = xalDefaultCliOpts();
  const x6After = xalXao6Cmd(["comp", "--call", "xa-compile-xao-air-x64", "--strict-types", "--arg", "u0"]);
  const x6Notc = xalXao6Cmd(["comp", "--call", "xa-compile-xao-a64", "--no-typecheck", "--arg", "u0"]);
  const x6Before = xalXao6Cmd(["comp", "--strict-types", "--call", "xa-compile-xao-air-x64", "--arg", "u0"]);
  const x6ValSkip = xalXao6Cmd(["comp", "--arg", "--call", "xa-compile-xao-air-x64"]);
  const cchkOk = mapPut(new Map(), "noisy", 65537n);
  const cchkHi = mapPut(new Map(), "noisy", 131073n);
  const cchkHiClo = mapPut(new Map(), "noisy", 196609n);
  const cchkMid = mapPut(new Map(), "noisy", 1025n);
  const cchkBare = mapPut(new Map(), "noisy", 65536n);
  const cchkNeg = mapPut(new Map(), "noisy", -1n);
  const cexpIo = mapPut(new Map(), "noisy", cons(1n, 1n));
  const wantBad = "Link error: invalid CAP_CHECKED mask for noisy";
  const binOk = bytesConcat([bytesU32(5n), "noisy", bytesU32(65537n), bytesU32(0n)]);
  const binHi17 = bytesConcat([bytesU32(5n), "noisy", bytesU32(131073n), bytesU32(0n)]);
  const binHi63 = bytesConcat([bytesU32(5n), "noisy", bytesU32(1n), bytesU32(2147483648n)]);
  const binShort = bytesConcat([bytesU32(5n), "noisy", bytesU32(65537n)]);
  const xao1Hi = "XAO1 o_hi_\nINIT NONE\nTEXT_LEN 1\nTEXT_HEX c3\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nCAP_CHECKED noisy 131073\nEND\n";
  const keyV7 = xalHash16Multi(["private-xao-v7", "x86_64-linux", sha256("same")]);
  const keyV8 = xalCompilerCacheKey("x86_64-linux", "same");
  const keyStrict = xalCompilerCacheKeyTc("x86_64-linux", "strict", "same");
  const keyNotc = xalCompilerCacheKeyTc("x86_64-linux", "notc", "same");
  const [kmv, mmv] = xalIfaceHeaderKey(mvSrc, "mv1");
  const [op1, e1] = xalParseCli(["--strict-types"], baseOpts);
  const [op2, e2] = xalParseCli(["--strict-types", "--no-typecheck"], baseOpts);
  const [op3, e3] = xalParseCli(["--no-typecheck"], baseOpts);
  const [_op4, e4] = xalParseCli(["--no-typecheck", "--strict-types"], baseOpts);
  const [_xo, eXao1Hi] = xalParseXao1(xao1Hi);
  if ((!(cmStr.get("f") === 1n))) {
    return "Self-test failed: XSG8 missed !io after string literal return type";
  } else if ((cmSb1.has("f") || cmSb2.has("f"))) {
    return "Self-test failed: XSG8 misparsed sole-body !io or (!io) as capability clause";
  } else if (((!al_truthy(xalUnitMayHaveIfaceP(mvSrc))) || (!al_truthy(mmv)) || (!(al_equal(kmv, "mv1"))))) {
    return "Self-test failed: untyped (values ...) must trigger XIF1 extraction";
  } else if ((!(xalCheckOneCap(sym("clo"), "noisy", 0n, null, cchkOk, cexpIo) === null))) {
    return "Self-test failed: bit-16 clo-ok flag in obj-cchk must allow verified effect-poly closure pass";
  } else if (((!(al_equal(xalCheckOneCap(sym("clo"), "noisy", 0n, null, cchkHi, cexpIo), wantBad))) ||
    (!(al_equal(xalCheckOneCap(sym("clo"), "noisy", 0n, null, cchkHiClo, cexpIo), wantBad))) ||
    (!(al_equal(xalCheckOneCap(sym("fn"), "noisy", 0n, null, cchkMid, cexpIo), wantBad))) ||
    (!(al_equal(xalCheckOneCap(sym("clo"), "noisy", 0n, null, cchkBare, cexpIo), wantBad))) ||
    (!(al_equal(xalCheckOneCap(sym("fn"), "noisy", 1n, null, cchkNeg, cexpIo), wantBad))))) {
    return "Self-test failed: xal-check-one-cap did not reject unvalidated CAP_CHECKED bits";
  } else if ((eXao1Hi === null)) {
    return "Self-test failed: xal-parse-xao1 did not reject high-bit CAP_CHECKED";
  } else if (((!(al_truthy(xalValidateCchkBin(binOk, 0n, al_len(binOk))))) ||
    al_truthy(xalValidateCchkBin(binHi17, 0n, al_len(binHi17))) ||
    al_truthy(xalValidateCchkBin(binHi63, 0n, al_len(binHi63))) ||
    al_truthy(xalValidateCchkBin(binShort, 0n, al_len(binShort))))) {
    return "Self-test failed: xal-validate-cchk-bin did not reject high-bit, u64-hi, or truncated CAP_CHECKED";
  } else if ((al_equal(keyV8, keyV7) ||
    al_equal(keyV8, keyStrict) ||
    al_equal(keyV8, keyNotc) ||
    al_equal(keyStrict, keyNotc))) {
    return "Self-test failed: private-xao-v8 cache key did not invalidate v7 or isolate tc-mode";
  } else if (((!(al_equal(x6After, ["comp", "--call", "xa-compile-xao7-air-x64", "--strict-types", "--arg", "u0"]))) ||
    (!(al_equal(x6Notc, ["comp", "--call", "xa-compile-xao7-a64", "--no-typecheck", "--arg", "u0"]))) ||
    (!(al_equal(x6Before, ["comp", "--strict-types", "--call", "xa-compile-xao7-air-x64", "--arg", "u0"]))) ||
    (!(x6ValSkip === null)))) {
    return "Self-test failed: xal-xao6-cmd did not preserve XAO7 fast path with tc flags";
  } else if ((al_truthy(e1) ||
    (!(al_equal(al_at(op1, 9n), "strict"))) ||
    al_truthy(e3) ||
    (!(al_equal(al_at(op3, 9n), "notc"))))) {
    return "Self-test failed: xal-parse-cli did not accept --strict-types / --no-typecheck";
  } else if (((e2 === null) || (e4 === null))) {
    return "Self-test failed: xal-parse-cli did not reject --strict-types with --no-typecheck";
  } else {
    return xalRunSelfTestT9aTypes();
  }
}

/**
 * Verify XIF1 stub validation/serialization, XSG8 arity scanning, and header-key invalidation for the Wave-T9A
 * surface types: typed &rest binders, typed actors (pid M), and closed unions (or T1 T2 ...).
 */
function xalRunSelfTestT9aTypes() {
  const stubRest = "(def rest-sum ((a i64) &rest (xs (list i64))) -> i64 nil)";
  const stubBare = "(def bare-rest (a &rest xs) nil)";
  const stubPid = "(def ping ((p (pid Msg)) (x (or i64 str))) -> (pid Msg) nil)";
  const stubUnion = "(def pick ((x (? (or i64 str)))) -> (or i64 str (list i64)) nil)";
  const metaUnion = "(__xa_type_meta \"u\" 0 nil (or i64 str))";
  const srcRest = "(def rest-sum ((a i64) &rest (xs (list i64))) -> i64 (+ a (len xs)))\n";
  const srcRest2 = "(def rest-sum ((a i64) &rest (xs (list i64))) -> i64 (+ a (len xs) 1))\n";
  const srcRest3 = "(def rest-sum ((a i64) &rest (xs (list str))) -> i64 (+ a (len xs)))\n";
  const srcBare = "(def bare-rest (a &rest xs) (list a xs))\n";
  const srcBare2 = "(def bare-rest (a b) (list a b))\n";
  const srcUnion = "(def pick ((x (or i64 str))) -> (or i64 str) x)\n";
  const srcUnion2 = "(def pick ((x (or i64 sym))) -> (or i64 str) x)\n";
  const srcPid = "(def ping ((p (pid i64))) -> (pid i64) p)\n";
  const srcPid2 = "(def ping ((p (pid str))) -> (pid i64) p)\n";
  const xifTxt = ("XIF1\nT rest-sum ping pick\n" + "M " + metaUnion + "\n" + "S rest-sum 2 " + stubRest + "\n" + "S ping 2 " + stubPid + "\n" + "S pick 1 " + stubUnion + "\n");
  const dfRest = al_at(xalScanSigs(srcRest), 0n);
  const dfBare = al_at(xalScanSigs(srcBare), 0n);
  const dfPid = al_at(xalScanSigs(srcPid), 0n);
  const dfUnion = al_at(xalScanSigs(srcUnion), 0n);
  const [rec, perr] = xalXifParse(xifTxt);
  if (al_truthy(perr)) {
    return ("Self-test failed: T9A interface parse: " + perr);
  } else if ((!(al_truthy(xalXifValidStubP("rest-sum", stubRest)) &&
    al_truthy(xalXifValidStubP("bare-rest", stubBare)) &&
    al_truthy(xalXifValidStubP("ping", stubPid)) &&
    al_truthy(xalXifValidStubP("pick", stubUnion)) &&
    al_truthy(xalXifValidMetaP(metaUnion))))) {
    return "Self-test failed: XIF1 rejected a T9A typed &rest / bare &rest / (pid M) / (or ...) stub";
  } else if ((!((xalListLen(al_at(rec, 2n)) === 3n) &&
    al_equal(al_at(head(al_at(rec, 2n)), 0n), "rest-sum") &&
    (al_at(head(al_at(rec, 2n)), 1n) === 2n) &&
    al_equal(al_at(head(al_at(rec, 2n)), 2n), stubRest)))) {
    return "Self-test failed: XIF1 did not round-trip the T9A typed &rest stub";
  } else if ((!(al_map_get_or(dfRest, "rest-sum", -1n) === 2n))) {
    return "Self-test failed: XSG8 sig scan counted the &rest marker as a parameter";
  } else if ((!(al_map_get_or(dfBare, "bare-rest", -1n) === 2n))) {
    return "Self-test failed: XSG8 sig scan miscounted a bare &rest parameter list";
  } else if ((!((al_map_get_or(dfPid, "ping", -1n) === 1n) && (al_map_get_or(dfUnion, "pick", -1n) === 1n)))) {
    return "Self-test failed: XSG8 sig scan miscounted (pid M) / (or ...) parameters";
  } else {
    const [kr1, mr1] = xalIfaceHeaderKey(srcRest, "r1");
    const [kr2, mr2] = xalIfaceHeaderKey(srcRest2, "r2");
    const [kr3, mr3] = xalIfaceHeaderKey(srcRest3, "r3");
    const [kb1, mb1] = xalIfaceHeaderKey(srcBare, "b1");
    const [kb2, mb2] = xalIfaceHeaderKey(srcBare2, "b2");
    const [ku1, mu1] = xalIfaceHeaderKey(srcUnion, "u1");
    const [ku2, mu2] = xalIfaceHeaderKey(srcUnion2, "u2");
    const [kp1, mp1] = xalIfaceHeaderKey(srcPid, "p1");
    const [kp2, mp2] = xalIfaceHeaderKey(srcPid2, "p2");
    if ((!(al_truthy(mr1) && al_truthy(mr2) && al_equal(kr1, kr2) && (!(al_equal(kr1, "r1")))))) {
      return "Self-test failed: xal-iface-header-key changed on a typed &rest body-only edit";
    } else if (((!al_truthy(mr3)) || al_equal(kr1, kr3))) {
      return "Self-test failed: xal-iface-header-key missed &rest (list i64) -> (list str) change";
    } else if ((!al_truthy(mb1))) {
      return "Self-test failed: xal-iface-header-key treated a bare &rest unit as interface-free";
    } else if (al_equal(kb1, kb2)) {
      return "Self-test failed: xal-iface-header-key missed bare (a &rest xs) -> (a b) change";
    } else if (((!al_truthy(mu1)) || (!al_truthy(mu2)) || al_equal(ku1, ku2))) {
      return "Self-test failed: xal-iface-header-key missed (or i64 str) -> (or i64 sym) change";
    } else if (((!al_truthy(mp1)) || (!al_truthy(mp2)) || al_equal(kp1, kp2))) {
      return "Self-test failed: xal-iface-header-key missed (pid i64) -> (pid str) change";
    } else {
      return xalRunSelfTestT9bTypes();
    }
  }
}

/**
 * Verify XIF1 stub validation/serialization, XSG8 arity and uniqueness scanning, and header-key invalidation for the
 * Wave-T9B surface types: effect-parameterized struct/data/type headers and length-indexed vectors, plus a
 * real cross-unit `(type (Handler !e) ...)` alias pulled through the XIF closure by a sibling stub.
 */
function xalRunSelfTestT9bTypes() {
  const stubEff = "(def (route !e) ((r (Router !e)) (x i64)) -> (Router !e) nil)";
  const stubVecn = "(def lanes ((v (f64-vec 4)) (w (vec i64 3))) -> (u8-vec 2) nil)";
  const stubUvecn = "(def mut ((v (!f64-vec 4)) (w (!vec i64 3))) -> (!u8-vec 2) nil)";
  const metaEff = "(__xa_type_meta \"handler\" 1 (\"!e\") (fn (i64) i64 !e))";
  const metaEffBad = "(__xa_type_meta \"handler\" 1 (fn (i64) i64 !e) nil)";
  const metaStruct = "(__xa_struct_meta \"router\" 1 ((h (fn (i64) i64 !e))))";
  const srcEff = "(def (route !e) ((r (Router !e)) (x i64)) -> (Router !e) !e r)\n";
  const srcEff2 = "(def (route !e) ((r (Router !io)) (x i64)) -> (Router !e) !e r)\n";
  const srcVecn = "(def lanes ((v (f64-vec 4)) (w (vec i64 3))) -> i64 (f64-vec-len v))\n";
  const srcVecn2 = "(def lanes ((v (f64-vec 8)) (w (vec i64 3))) -> i64 (f64-vec-len v))\n";
  const srcVecn3 = "(def lanes ((v (f64-vec 4)) (w (vec i64 3))) -> i64 (fx+ 1 (f64-vec-len v)))\n";
  const srcUvecn = "(def mut ((v (!f64-vec 4)) (x i64)) -> i64 (f64-vec-len v))\n";
  const srcStruct = "(struct (Router !e) (h (fn (i64) i64 !e)))\n";
  const srcStruct2 = "(struct (Router !e) (h (fn (i64) i64 !e)) (nm str))\n";
  const xifTxt = ("XIF1\nT route lanes mut\n" + "M " + metaEff + "\n" + "M " + metaStruct + "\n" + "S route 2 " + stubEff + "\n" + "S lanes 2 " + stubVecn + "\n" + "S mut 2 " + stubUvecn + "\n");
  const dfEff = al_at(xalScanSigs(srcEff), 0n);
  const dfVecn = al_at(xalScanSigs(srcVecn), 0n);
  const imapH = mapPut(mapPut(mapPut(new Map(), 0n, [["handler"], [metaEff], null]), 1n, [null, null, [["use-h", 2n, "(def (use-h !e) ((f (Handler !e)) (x i64)) -> i64 !e nil)"]]]), 2n, [null, null, null]);
  const ictxH = xalXifContext(imapH, 3n, new Map());
  const txtH = xalXifTextFor(2n, bytesConcat([bytesU32(5n), "use-h"]), "", "", ictxH);
  const uqUvecn = al_at(xalScanSigs(srcUvecn), 8n);
  const [rec, perr] = xalXifParse(xifTxt);
  if (al_truthy(perr)) {
    return ("Self-test failed: T9B interface parse: " + perr);
  } else if ((!(al_truthy(xalXifValidStubP("route", stubEff)) &&
    al_truthy(xalXifValidStubP("lanes", stubVecn)) &&
    al_truthy(xalXifValidStubP("mut", stubUvecn)) &&
    al_truthy(xalXifValidMetaP(metaEff)) &&
    al_truthy(xalXifValidMetaP(metaStruct))))) {
    return "Self-test failed: XIF1 rejected a T9B effect-parameterized / length-indexed stub or meta";
  } else if (al_truthy(xalXifValidMetaP(metaEffBad))) {
    return "Self-test failed: XIF1 accepted a __xa_type_meta with tparams and target swapped";
  } else if (((stringFind(txtH, ("(xif-meta " + (metaEff + ")")), 0n) < 0n) ||
    (stringFind(txtH, "(xif-sig \"use-h\" 2 ", 0n) < 0n))) {
    return "Self-test failed: XIF closure did not pull the cross-unit (type (Handler !e) ...) alias meta";
  } else if ((!((xalListLen(al_at(rec, 2n)) === 3n) &&
    al_equal(al_at(head(al_at(rec, 2n)), 0n), "route") &&
    (al_at(head(al_at(rec, 2n)), 1n) === 2n) &&
    al_equal(al_at(head(al_at(rec, 2n)), 2n), stubEff)))) {
    return "Self-test failed: XIF1 did not round-trip the T9B effect-parameterized stub";
  } else if ((!((al_map_get_or(dfEff, "route", -1n) === 2n) && (al_map_get_or(dfVecn, "lanes", -1n) === 2n)))) {
    return "Self-test failed: XSG8 sig scan miscounted (Router !e) / (f64-vec N) parameters";
  } else if ((!(al_map_get_or(uqUvecn, "mut", -1n) === 1n))) {
    return "Self-test failed: XSG8 sig scan lost the unique mask of a (!f64-vec N) parameter";
  } else {
    const [ke1, me1] = xalIfaceHeaderKey(srcEff, "e1");
    const [ke2, me2] = xalIfaceHeaderKey(srcEff2, "e2");
    const [kv1, mv1] = xalIfaceHeaderKey(srcVecn, "v1");
    const [kv2, mv2] = xalIfaceHeaderKey(srcVecn2, "v2");
    const [kv3, mv3] = xalIfaceHeaderKey(srcVecn3, "v3");
    const [ks1, ms1] = xalIfaceHeaderKey(srcStruct, "s1");
    const [ks2, ms2] = xalIfaceHeaderKey(srcStruct2, "s2");
    if (((!al_truthy(me1)) || (!al_truthy(me2)) || al_equal(ke1, ke2))) {
      return "Self-test failed: xal-iface-header-key missed (Router !e) -> (Router !io) change";
    } else if (((!al_truthy(mv1)) || (!al_truthy(mv2)) || al_equal(kv1, kv2))) {
      return "Self-test failed: xal-iface-header-key missed (f64-vec 4) -> (f64-vec 8) change";
    } else if ((!(al_truthy(mv3) && al_equal(kv1, kv3) && (!(al_equal(kv1, "v1")))))) {
      return "Self-test failed: xal-iface-header-key changed on a length-indexed body-only edit";
    } else if ((!al_truthy(ms1))) {
      return "Self-test failed: xal-iface-header-key treated an (struct (Name !e) ...) unit as interface-free";
    } else if (((!al_truthy(ms2)) || al_equal(ks1, ks2))) {
      return "Self-test failed: xal-iface-header-key missed an effect-parameterized struct field change";
    } else {
      return xalRunSelfTestT9cTypes();
    }
  }
}

/**
 * Verify Wave-T9C linking support: XIF1 validation of trait/impl metadata and trait-constrained generic stubs,
 * cross-unit duplicate-impl detection that still allows one trait to be implemented for several types, and XSG8
 * scanning that keeps impl method clauses out of a unit's top-level definition table.
 */
function xalRunSelfTestT9cTypes() {
  const stubCon = "(def (max-of (a Ord) (b Show) !e) ((x a) (y a) (tag b)) -> a nil)";
  const stubBad = "(def (max-of (a Ord) 5) ((x a) (y a)) -> a nil)";
  const metaTrait = "(__xa_trait_meta \"ord\" \"Ord\" \"a\" ((\"cmp\" ((\"x\" a) (\"y\" a)) i64 nil)))";
  const metaImplI64 = "(__xa_impl_meta \"ord\" \"i64\" ((\"cmp\" \"__xat_impl_ord_i64_cmp\")))";
  const metaImplStr = "(__xa_impl_meta \"ord\" \"str\" ((\"cmp\" \"__xat_impl_ord_str_cmp\")))";
  const metaTraitBad = "(__xa_trait_meta \"ord\" \"Ord\" \"a\" ())";
  const metaImplBad = "(__xa_impl_meta \"ord\" 5 ((\"cmp\" \"__xat_impl_ord_i64_cmp\")))";
  const metaTraitOld = "(__xa_trait_meta \"ord\" \"a\" ((\"cmp\" 2)))";
  const metaImplOld = "(__xa_impl_meta \"ord\" \"i64\" (\"cmp\"))";
  const metaTraitNoret = "(__xa_trait_meta \"ord\" \"Ord\" \"a\" ((\"cmp\" ((\"x\" a)) nil nil)))";
  const metaImplDotted = "(__xa_impl_meta \"ord\" \"i64\" ((\"cmp\" . \"__xat_impl_ord_i64_cmp\")))";
  const metaTraitCtr = "(__xa_trait_meta \"pos\" \"Pos\" \"a\" ((\"bump\" ((\"x\" a)) i64 nil ((ensures (>= result 50))))))";
  const metaTraitCtrBad = "(__xa_trait_meta \"pos\" \"Pos\" \"a\" ((\"bump\" ((\"x\" a)) i64 nil (bogus))))";
  const metaTraitPtx = "(__xa_trait_meta \"evil\" \"Evil\" \"a\" ((\"pt-x\" ((\"v\" a)) i64 nil)))";
  const imapHij = mapPut(mapPut(new Map(), 0n, [["evil", "pt-x"], [metaTraitPtx], null]), 1n, [["pt", "pt-x"], null, [["pt-x", 1n, "(def pt-x ((v pt)) -> i64 nil)"]]]);
  const imapNohij = mapPut(mapPut(new Map(), 0n, [["evil", "pt-x"], [metaTraitPtx], null]), 1n, [["pt"], null, [["pt-y", 1n, "(def pt-y ((v pt)) -> i64 nil)"]]]);
  const srcT9c = ("(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n" + "(impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (if (< x y) -1 1)))\n" + "(def (max-of (a Ord)) ((x a) (y a)) -> a (if (> (cmp x y) 0) x y))\n");
  const srcT9c2 = ("(trait (Ord a) (cmp ((x a) (y a)) -> str))\n" + "(impl (Ord i64) (def cmp ((x i64) (y i64)) -> str \"x\"))\n" + "(def (max-of (a Ord)) ((x a) (y a)) -> a (if (> (len (cmp x y)) 0) x y))\n");
  const sigT9c = xalScanSigs(srcT9c);
  const dfT9c = al_at(sigT9c, 0n);
  const paths = ["u0.aln", "u1.aln"];
  const imapDup = mapPut(mapPut(new Map(), 0n, [["ord"], [metaTrait, metaImplI64], null]), 1n, [["ord"], [metaImplI64], null]);
  const imapOk = mapPut(mapPut(new Map(), 0n, [["ord"], [metaTrait, metaImplI64], null]), 1n, [["ord"], [metaImplStr], null]);
  const xifTxt = ("XIF1\nT ord cmp max-of\n" + "M " + metaTrait + "\n" + "M " + metaImplI64 + "\n" + "S max-of 3 " + stubCon + "\n");
  const [rec, perr] = xalXifParse(xifTxt);
  if (al_truthy(perr)) {
    return ("Self-test failed: T9C interface parse: " + perr);
  } else if ((!(al_truthy(xalXifValidMetaP(metaTrait)) &&
    al_truthy(xalXifValidMetaP(metaImplI64)) &&
    al_truthy(xalXifValidStubP("max-of", stubCon))))) {
    return "Self-test failed: XIF1 rejected a T9C trait/impl meta or trait-constrained generic stub";
  } else if ((al_truthy(xalXifValidMetaP(metaTraitBad)) ||
    al_truthy(xalXifValidMetaP(metaImplBad)) ||
    al_truthy(xalXifValidMetaP(metaTraitOld)) ||
    al_truthy(xalXifValidMetaP(metaImplOld)) ||
    al_truthy(xalXifValidMetaP(metaTraitNoret)) ||
    al_truthy(xalXifValidMetaP(metaImplDotted)))) {
    return "Self-test failed: XIF1 accepted a malformed T9C trait/impl meta";
  } else if (al_truthy(xalXifValidStubP("max-of", stubBad))) {
    return "Self-test failed: XIF1 accepted a constrained generic header with a non-symbol constraint entry";
  } else if ((!al_truthy(xalXifValidMetaP(metaTraitCtr)))) {
    return "Self-test failed: XIF1 rejected a T9C trait meta carrying method contracts";
  } else if (al_truthy(xalXifValidMetaP(metaTraitCtrBad))) {
    return "Self-test failed: XIF1 accepted a T9C trait meta with a malformed contract slot";
  } else if ((xalXifTraitCollideCheck(imapHij, null, 2n, paths, new Map()) === null)) {
    return "Self-test failed: linker accepted a trait method named like a sibling unit's struct accessor";
  } else if ((!(xalXifTraitCollideCheck(imapNohij, null, 2n, paths, new Map()) === null))) {
    return "Self-test failed: linker rejected a trait method that collides with nothing";
  } else if ((xalXifTraitCollideCheck(imapNohij, null, 2n, paths, mapPut(new Map(), "pt-x", 1n)) === null)) {
    return "Self-test failed: linker accepted a trait method named like a user macro";
  } else if ((!(al_equal(xalSrcMacroNames("#!/usr/bin/env alien-run\n(defmacro twice (e) e)\n(def f () 1)\n"), ["twice"])))) {
    return "Self-test failed: linker missed a top-level defmacro name";
  } else if ((!(al_equal(xalSrcMacroNames("(DEFMACRO twice (e) e)\n"), ["twice"])))) {
    return "Self-test failed: linker missed an uppercase top-level DEFMACRO name";
  } else if ((!(al_equal(xalSrcMacroNames("(|de\\fmacro| twice (e) e)\n"), ["twice"])))) {
    return "Self-test failed: linker missed a pipe-escaped top-level defmacro name";
  } else if ((xalXifTraitCollideCheck(imapNohij, null, 2n, paths, xalPreludeMacroOwners("(xao-pre-item 1 (defmacro pt-x (x) x))\n", 2n, new Map())) === null)) {
    return "Self-test failed: linker accepted a trait method named like a prelude wave-generated macro";
  } else if ((!(al_equal(xalParseXmeMeta(";; xao-xme-meta: ((\"bar\" \"m1\") (\"baz\"))\n(def main () 1)\n"), cons(["bar", "m1"], ["baz"]))))) {
    return "Self-test failed: linker misparsed a valid xao-xme-meta header";
  } else if ((!(xalParseXmeMeta("(def main () 1)\n") === null))) {
    return "Self-test failed: linker accepted an .xme payload missing xao-xme-meta";
  } else if ((!(xalParseXmeMeta(";; xao-xme-meta: ((123) ())\n(def main () 1)\n") === null))) {
    return "Self-test failed: linker accepted a malformed xao-xme-meta header";
  } else if ((xalXifTraitCollideCheckWith(imapNohij, null, 2n, paths, new Map(), mapPut(new Map(), "pt-x", 1n)) === null)) {
    return "Self-test failed: linker accepted a trait method named like an unqualified import";
  } else if ((!(al_equal(xalSrcUnqualImportNames("(IMPORT mb)\n(import mc :as c)\n(import md :only (qux))\n", mapPut(mapPut(new Map(), "mb", ["bar"]), "mc", ["baz"])), ["qux", "bar"])))) {
    return "Self-test failed: linker miscollected unqualified import names from source";
  } else if ((!((xalListLen(al_at(rec, 2n)) === 1n) &&
    al_equal(al_at(head(al_at(rec, 2n)), 0n), "max-of") &&
    al_equal(al_at(head(al_at(rec, 2n)), 2n), stubCon)))) {
    return "Self-test failed: XIF1 did not round-trip the T9C trait-constrained generic stub";
  } else if ((!(al_map_get_or(dfT9c, "max-of", -1n) === 2n))) {
    return "Self-test failed: XSG8 sig scan miscounted a trait-constrained generic def";
  } else if (dfT9c.has("cmp")) {
    return "Self-test failed: XSG8 sig scan exported an impl method clause as a top-level definition";
  } else if ((xalXifDupCheck(0n, 2n, imapDup, paths, new Map()) === null)) {
    return "Self-test failed: linker accepted the same (trait, type) impl from two units";
  } else if ((!(xalXifDupCheck(0n, 2n, imapOk, paths, new Map()) === null))) {
    return "Self-test failed: linker rejected one trait implemented for two different types";
  } else {
    const [k1, m1] = xalIfaceHeaderKey(srcT9c, "c1");
    const [k2, m2] = xalIfaceHeaderKey(srcT9c2, "c2");
    if ((!al_truthy(m1))) {
      return "Self-test failed: xal-iface-header-key treated a (trait ...) unit as interface-free";
    } else if (((!al_truthy(m2)) || al_equal(k1, k2))) {
      return "Self-test failed: xal-iface-header-key missed a trait method signature change";
    } else {
      return null;
    }
  }
}

/**
 * Self-test of per-unit XIF selection: a sibling stub naming alias `u` pulls the third unit that defines it (U7),
 * pruned local function tokens pull sibling type metas without pulling sibling sigs (B-R04), phase-2 gating skips
 * primitive/local structs while catching alias, 1-field, generic, and data fields (B-R05), and stdlib overrides work (U4).
 */
function xalRunSelfTestXifClosure() {
  const imap = mapPut(mapPut(mapPut(new Map(), 0n, [["u"], ["(__xa_type_meta \"u\" 0 nil (!vec i64))"], null]), 1n, [null, null, [["mut-u", 2n, "(def mut-u ((v u) (x i64)) -> u nil)"]]]), 2n, [null, null, null]);
  const ictx = xalXifContext(imap, 3n, mapPut(new Map(), "vec-get-or", true));
  const cbin = bytesConcat([bytesU32(5n), "mut-u", bytesU32(10n), "vec-get-or", bytesU32(10n), "map-get-or"]);
  const txt = xalXifTextFor(2n, cbin, "", "", ictx);
  const none = xalXifTextFor(2n, bytesConcat([bytesU32(10n), "map-get-or"]), "", "", ictx);
  const pbin = bytesConcat([bytesU32(1n), "u", bytesU32(5n), "mut-u", bytesU32(10n), "vec-get-or"]);
  const ptxt = xalXifTextFor(2n, "", pbin, "", ictx);
  const rPrim = [["loc"], ["(__xa_struct_meta \"loc\" 2 (2 2) 0 (i64 i64) nil)"], null];
  const rSelf = [["loc"], ["(__xa_struct_meta \"loc\" 2 (\"struct:loc\" 2) 0 (loc i64) nil)"], null];
  const rAlias = [["pt"], ["(__xa_struct_meta \"pt\" 2 (\"struct:u\" \"struct:u\") 0 (u u) nil)"], null];
  const r1f = [
    ["wrap"],
    ["(__xa_struct_meta \"wrap\" 2 (0 0) 0 (0 0) nil)"],
    [["make-wrap", 2n, "(def make-wrap (x u) -> wrap nil)"]]
  ];
  const rGen = [["box"], ["(__xa_struct_meta \"box\" 2 (0 \"struct:u\") 1 (a u) (\"a\"))"], null];
  const rData = [
    ["opt"],
    ["(__xa_data_meta \"opt\" 1000 ((\"some\" 1000 (x) (\"struct:u\"))) 0 nil ((\"some\" u)))"],
    null
  ];
  const rTparam = [["box"], ["(__xa_struct_meta \"box\" 1 (0) 1 (u) (\"u\"))"], null];
  if ((stringFind(txt, "(xif-meta (__xa_type_meta \"u\" 0 nil (!vec i64)))", 0n) < 0n)) {
    return "Self-test failed: XIF closure did not pull the transitive alias meta";
  } else if ((stringFind(txt, "(xif-sig \"mut-u\" 2 ", 0n) < 0n)) {
    return "Self-test failed: XIF closure dropped the referenced sibling signature";
  } else if (((stringFind(txt, "(xif-ustd \"vec-get-or\")", 0n) < 0n) ||
    (stringFind(txt, "map-get-or", 0n) >= 0n))) {
    return "Self-test failed: XIF stdlib-override items wrong";
  } else if ((!(al_equal(none, "")))) {
    return "Self-test failed: XIF text for a plain builtin reference is not empty";
  } else if (((stringFind(ptxt, "(xif-meta (__xa_type_meta \"u\" 0 nil (!vec i64)))", 0n) < 0n) ||
    (stringFind(ptxt, "(xif-sig ", 0n) >= 0n) ||
    (stringFind(ptxt, "(xif-ustd ", 0n) >= 0n))) {
    return "Self-test failed: B-R04 pruned-ref meta scan leaked sig/ustd or missed sibling meta";
  } else if ((al_truthy(xalXifSdNeedsRefineP(2n, rPrim, ictx)) ||
    al_truthy(xalXifSdNeedsRefineP(2n, rSelf, ictx)) ||
    al_truthy(xalXifSdNeedsRefineP(2n, rTparam, ictx)))) {
    return "Self-test failed: B-R05 refine gate false positive on primitive/self/tparam struct";
  } else if ((!(al_truthy(xalXifSdNeedsRefineP(2n, rAlias, ictx)) &&
    al_truthy(xalXifSdNeedsRefineP(2n, r1f, ictx)) &&
    al_truthy(xalXifSdNeedsRefineP(2n, rGen, ictx)) &&
    al_truthy(xalXifSdNeedsRefineP(2n, rData, ictx))))) {
    return "Self-test failed: B-R05 refine gate missed alias/1-field/generic/data sibling trigger";
  } else {
    return null;
  }
}

/** Self-test suite verifying cross-unit !unique contract enforcement, closure-escape rejection, and defmacro prescan edge cases. */
/** @caps (!fs !exec !actors !try) */
function xalStUniqLinkChecks() {
  const u1Xao1 = bytesConcat(
    [
      "XAO1 o_u1_\nINIT NONE\nTEXT_LEN 1\nTEXT_HEX c3\n",
      "TEXT_DEF xfn:mut$u 0\nGDATA_LEN 0\nGDATA_HEX \n",
      "CDATA_LEN 0\nCDATA_HEX \n",
      "UNIQ_EXPORT mut 1\nEND\n"
    ]
  );
  const u2MissXao1 = bytesConcat(
    [
      "XAO1 o_u2_\nINIT NONE\nTEXT_LEN 5\nTEXT_HEX e800000000\n",
      "TEXT_DEF _start 0\nTEXT_REL32 1 xfn:mut\nGDATA_LEN 0\nGDATA_HEX \n",
      "CDATA_LEN 0\nCDATA_HEX \nEND\n"
    ]
  );
  const u2BadmXao1 = bytesConcat(
    [
      "XAO1 o_u2b_\nINIT NONE\nTEXT_LEN 5\nTEXT_HEX e800000000\n",
      "TEXT_DEF _start 0\nTEXT_REL32 1 xfn:mut$u\nGDATA_LEN 0\nGDATA_HEX \n",
      "CDATA_LEN 0\nCDATA_HEX \nUNIQ_CHECKED mut 2\nEND\n"
    ]
  );
  const u2CloXao1 = bytesConcat(
    [
      "XAO1 o_u2c_\nINIT NONE\nTEXT_LEN 7\nTEXT_HEX 488d0500000000\n",
      "TEXT_DEF _start 0\nTEXT_REL32 3 xclo:mut\nGDATA_LEN 0\nGDATA_HEX \n",
      "CDATA_LEN 0\nCDATA_HEX \nEND\n"
    ]
  );
  const u2OkXao1 = bytesConcat(
    [
      "XAO1 o_u2ok_\nINIT NONE\nTEXT_LEN 5\nTEXT_HEX e800000000\n",
      "TEXT_DEF _start 0\nTEXT_REL32 1 xfn:mut$u\nGDATA_LEN 0\nGDATA_HEX \n",
      "CDATA_LEN 0\nCDATA_HEX \nUNIQ_CHECKED mut 1\nEND\n"
    ]
  );
  const [o1, e1] = xalParseXao1(u1Xao1);
  const [o2m, e2m] = xalParseXao1(u2MissXao1);
  const [o2b, e2b] = xalParseXao1(u2BadmXao1);
  const [o2c, e2c] = xalParseXao1(u2CloXao1);
  const [o2k, e2k] = xalParseXao1(u2OkXao1);
  if ((al_truthy(e1) || al_truthy(e2m) || al_truthy(e2b) || al_truthy(e2c) || al_truthy(e2k))) {
    return "Self-test failed: XAO1 parse error in !unique test";
  } else {
    const [q1, d1] = xalDecodeXao2(xalEncodeXao2(o1));
    const [q2m, d2m] = xalDecodeXao2(xalEncodeXao2(o2m));
    const [q2b, d2b] = xalDecodeXao2(xalEncodeXao2(o2b));
    const [q2c, d2c] = xalDecodeXao2(xalEncodeXao2(o2c));
    const [q2k, d2k] = xalDecodeXao2(xalEncodeXao2(o2k));
    if ((al_truthy(d1) || al_truthy(d2m) || al_truthy(d2b) || al_truthy(d2c) || al_truthy(d2k))) {
      return "Self-test failed: XAO7 round-trip error in !unique test";
    } else {
      const s1 = xalSerializeXao1(q1);
      if ((stringFind(s1, "UNIQ_EXPORT mut 1\n", 0n) < 0n)) {
        return "Self-test failed: UNIQ_EXPORT missing from XAO1 serialization";
      } else {
        const [_st1, errM] = xalLinkXaoObjects([q1, q2m], "/dev/null", 0n, 1n);
        const [_st2, errB] = xalLinkXaoObjects([q1, q2b], "/dev/null", 0n, 1n);
        const [_st3, errC] = xalLinkXaoObjects([q1, q2c], "/dev/null", 0n, 1n);
        const errOk = xalVerifyUniqLinks(xalIdxList([q1, q2k], 0n, null));
        if ((!(al_equal(errM, "Link error: cross-unit !unique contract mismatch for mut")))) {
          return ("Self-test failed: missing UNIQ_CHECKED not caught: " + (al_truthy(errM) ? errM : "nil"));
        } else if ((!(al_equal(errB, "Link error: cross-unit !unique contract mismatch for mut")))) {
          return ("Self-test failed: mismatched UNIQ_CHECKED not caught: " + (al_truthy(errB) ? errB : "nil"));
        } else if ((!(al_equal(errC, "Link error: !unique function mut cannot escape as closure across .xao2")))) {
          return ("Self-test failed: cross-unit closure escape not caught: " + (al_truthy(errC) ? errC : "nil"));
        } else if (al_truthy(errOk)) {
          return ("Self-test failed: valid UNIQ_CHECKED rejected: " + errOk);
        } else {
          const sUq = xalScanSigs("(defun f ((v (!unique vec)) (w !map)) v)");
          const uMap = al_at(sUq, 8n);
          const sMr = xalScanSummary("(module M (def helper () 2))\n(def main () (helper))\n", 52n, 1n, "0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef");
          const cbin = al_at(sMr, 5n);
          if ((!(uMap.get("f") === 3n))) {
            return ("Self-test failed: (!unique vec) + !map umask expected 3, got " + al_str(uMap.get("f")));
          } else if ((stringFind(cbin, (bytesU32(6n) + "helper"), 0n) < 0n)) {
            return "Self-test failed: mod-raw hid top-level external helper";
          } else if ((!(al_truthy(xalMayHaveDefmacroP("(defmacro foo (x) x)"))))) {
            return "Self-test failed: defmacro detector missed (defmacro ...)";
          } else if ((!(al_truthy(xalMayHaveDefmacroP("(DEFMACRO foo (x) x)"))))) {
            return "Self-test failed: defmacro detector missed uppercase DEFMACRO";
          } else if (al_truthy(xalMayHaveDefmacroP("; defmacro in comment\n\"defmacro in string\"\n(def my-defmacro-fn (x) x)"))) {
            return "Self-test failed: defmacro detector false positive";
          } else if ((!(al_truthy(xalMayHaveDefmacroP("(|defmacro| foo (x) x)"))))) {
            return "Self-test failed: defmacro detector missed |defmacro|";
          } else if ((!(al_truthy(xalMayHaveDefmacroP("(|de\\fmacro| foo (x) x)"))))) {
            return "Self-test failed: defmacro detector missed |de\\fmacro|";
          } else if ((!(al_truthy(xalMayHaveDefmacroP("|a\"b|(defmacro foo (x) x)"))))) {
            return "Self-test failed: defmacro detector broke on quote inside |...|";
          } else if ((!(al_truthy(xalMayHaveDefmacroP("|a;b|(defmacro foo (x) x)"))))) {
            return "Self-test failed: defmacro detector broke on semicolon inside |...|";
          } else if (al_truthy(xalMayHaveDefmacroP("(def |f| () 1e999)\n(def |a\\|defmacro| () 1)"))) {
            return "Self-test failed: defmacro detector false positive on |...|";
          } else {
            return xalStDollarUChecks();
          }
        }
      }
    }
  }
}

/** Verify functions literally named '*$u' cannot bypass cross-unit !unique or capability verification. */
/** @caps (!fs !exec !actors !try) */
function xalStDollarUChecks() {
  const [qu1, eu1] = xalStCapRoundtrip("XAO1 o_du1_\nINIT NONE\nTEXT_LEN 1\nTEXT_HEX c3\nTEXT_DEF xfn:mut$u 0\nTEXT_DEF xfn:mut$u$u 0\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nUNIQ_EXPORT mut$u 1\nEND\n");
  const [qu2m, eu2m] = xalStCapRoundtrip("XAO1 o_du2m_\nINIT NONE\nTEXT_LEN 5\nTEXT_HEX e800000000\nTEXT_DEF _start 0\nTEXT_REL32 1 xfn:mut$u\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nEND\n");
  const [qu2u, eu2u] = xalStCapRoundtrip("XAO1 o_du2u_\nINIT NONE\nTEXT_LEN 5\nTEXT_HEX e800000000\nTEXT_DEF _start 0\nTEXT_REL32 1 xfn:mut$u$u\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nEND\n");
  const [qu2c, eu2c] = xalStCapRoundtrip("XAO1 o_du2c_\nINIT NONE\nTEXT_LEN 7\nTEXT_HEX 488d0500000000\nTEXT_DEF _start 0\nTEXT_REL32 3 xclo:mut$u\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nEND\n");
  const [qu2k, eu2k] = xalStCapRoundtrip("XAO1 o_du2k_\nINIT NONE\nTEXT_LEN 5\nTEXT_HEX e800000000\nTEXT_DEF _start 0\nTEXT_REL32 1 xfn:mut$u\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nUNIQ_CHECKED mut$u 1\nEND\n");
  const [qc1, ec1] = xalStCapRoundtrip("XAO1 o_dc1_\nINIT NONE\nTEXT_LEN 1\nTEXT_HEX c3\nTEXT_DEF xfn:evil$u 0\nTEXT_DEF xfn:evil$u$u 0\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nCAP_EXPORT evil$u 17\nEND\n");
  const [qc2m, ec2m] = xalStCapRoundtrip("XAO1 o_dc2m_\nINIT NONE\nTEXT_LEN 5\nTEXT_HEX e800000000\nTEXT_DEF _start 0\nTEXT_REL32 1 xfn:evil$u\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nEND\n");
  const [qc2u, ec2u] = xalStCapRoundtrip("XAO1 o_dc2u_\nINIT NONE\nTEXT_LEN 5\nTEXT_HEX e800000000\nTEXT_DEF _start 0\nTEXT_REL32 1 xfn:evil$u$u\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nEND\n");
  const [qc2c, ec2c] = xalStCapRoundtrip("XAO1 o_dc2c_\nINIT NONE\nTEXT_LEN 7\nTEXT_HEX 488d0500000000\nTEXT_DEF _start 0\nTEXT_REL32 3 xclo:evil$u\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nCAP_CHECKED evil$u$u 17\nEND\n");
  const [qc2k, ec2k] = xalStCapRoundtrip("XAO1 o_dc2k_\nINIT NONE\nTEXT_LEN 5\nTEXT_HEX e800000000\nTEXT_DEF _start 0\nTEXT_REL32 1 xfn:evil$u\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nCAP_CHECKED evil$u 17\nEND\n");
  if ((al_truthy(eu1) ||
    al_truthy(eu2m) ||
    al_truthy(eu2u) ||
    al_truthy(eu2c) ||
    al_truthy(eu2k) ||
    al_truthy(ec1) ||
    al_truthy(ec2m) ||
    al_truthy(ec2u) ||
    al_truthy(ec2c) ||
    al_truthy(ec2k))) {
    return "Self-test failed: XAO round-trip error in $u-suffix security test";
  } else {
    const um = xalVerifyUniqLinks(xalIdxList([qu1, qu2m], 0n, null));
    const uu = xalVerifyUniqLinks(xalIdxList([qu1, qu2u], 0n, null));
    const uc = xalVerifyUniqLinks(xalIdxList([qu1, qu2c], 0n, null));
    const uk = xalVerifyUniqLinks(xalIdxList([qu1, qu2k], 0n, null));
    const cm = xalVerifyCapLinks(xalIdxList([qc1, qc2m], 0n, null));
    const cu = xalVerifyCapLinks(xalIdxList([qc1, qc2u], 0n, null));
    const cc = xalVerifyCapLinks(xalIdxList([qc1, qc2c], 0n, null));
    const ck = xalVerifyCapLinks(xalIdxList([qc1, qc2k], 0n, null));
    if ((!(al_equal(um, "Link error: cross-unit !unique contract mismatch for mut$u")))) {
      return ("Self-test failed: *$u checked uniq bypass not caught: " + (al_truthy(um) ? um : "nil"));
    } else if ((!(al_equal(uu, "Link error: cross-unit !unique contract mismatch for mut$u")))) {
      return ("Self-test failed: *$u unchecked uniq bypass not caught: " + (al_truthy(uu) ? uu : "nil"));
    } else if ((!(al_equal(uc, "Link error: !unique function mut$u cannot escape as closure across .xao2")))) {
      return ("Self-test failed: *$u closure uniq bypass not caught: " + (al_truthy(uc) ? uc : "nil"));
    } else if (al_truthy(uk)) {
      return ("Self-test failed: valid *$u UNIQ_CHECKED rejected: " + uk);
    } else if ((!(al_equal(cm, "Link error: cross-unit capability mismatch for evil$u")))) {
      return ("Self-test failed: *$u checked cap bypass not caught: " + (al_truthy(cm) ? cm : "nil"));
    } else if ((!(al_equal(cu, "Link error: cross-unit capability mismatch for evil$u")))) {
      return ("Self-test failed: *$u unchecked cap bypass not caught: " + (al_truthy(cu) ? cu : "nil"));
    } else if ((!(al_equal(cc, "Link error: effectful function evil$u cannot escape as closure across .xao2 without !dyn")))) {
      return ("Self-test failed: *$u closure cap bypass not caught: " + (al_truthy(cc) ? cc : "nil"));
    } else if (al_truthy(ck)) {
      return ("Self-test failed: valid *$u CAP_CHECKED rejected: " + ck);
    } else {
      return null;
    }
  }
}

/** Self-test helper round-tripping an XAO1 snippet through XAO1 parse, XAO7 encode, and XAO7 decode. */
/** @param {string} raw */
function xalStCapRoundtrip(raw) {
  const [o, pe] = xalParseXao1(raw);
  if (al_truthy(pe)) {
    return [null, pe];
  } else {
    const [q, de] = xalDecodeXao2(xalEncodeXao2(o));
    return [q, de];
  }
}

/** Self-test suite verifying cross-unit CAP_EXPORT/CAP_CHECKED, EFF_ESCAPE, PURE_IND_CALL, and !dyn link rules. */
/** @caps (!fs !exec !actors !try) */
function xalStCapLinkChecks() {
  const c1Xao1 = "XAO1 o_c1_\nINIT NONE\nTEXT_LEN 1\nTEXT_HEX c3\nTEXT_DEF xfn:log1 0\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nCAP_EXPORT log1 1\nEND\n";
  const c2mXao1 = "XAO1 o_c2m_\nINIT NONE\nTEXT_LEN 5\nTEXT_HEX e800000000\nTEXT_DEF _start 0\nTEXT_REL32 1 xfn:log1\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nEND\n";
  const c2bXao1 = "XAO1 o_c2b_\nINIT NONE\nTEXT_LEN 5\nTEXT_HEX e800000000\nTEXT_DEF _start 0\nTEXT_REL32 1 xfn:log1\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nCAP_CHECKED log1 2\nEND\n";
  const c2cXao1 = "XAO1 o_c2c_\nINIT NONE\nTEXT_LEN 7\nTEXT_HEX 488d0500000000\nTEXT_DEF _start 0\nTEXT_REL32 3 xclo:log1\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nCAP_CHECKED log1 1\nEND\n";
  const c2cnXao1 = "XAO1 o_c2cn_\nINIT NONE\nTEXT_LEN 7\nTEXT_HEX 488d0500000000\nTEXT_DEF _start 0\nTEXT_REL32 3 xclo:log1\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nEND\n";
  const c2c2Xao1 = "XAO1 o_c2c2_\nINIT NONE\nTEXT_LEN 7\nTEXT_HEX 488d0500000000\nTEXT_DEF _start 0\nTEXT_REL32 3 xclo:log1\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nEFF_ESCAPE 1\nCAP_CHECKED log1 2\nEND\n";
  const c2kXao1 = "XAO1 o_c2k_\nINIT NONE\nTEXT_LEN 5\nTEXT_HEX e800000000\nTEXT_DEF _start 0\nTEXT_REL32 1 xfn:log1\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nCAP_CHECKED log1 1\nEND\n";
  const c2ckXao1 = "XAO1 o_c2ck_\nINIT NONE\nTEXT_LEN 7\nTEXT_HEX 488d0500000000\nTEXT_DEF _start 0\nTEXT_REL32 3 xclo:log1\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nEFF_ESCAPE 1\nCAP_CHECKED log1 1\nEND\n";
  const cselfXao1 = "XAO1 o_cs_\nINIT NONE\nTEXT_LEN 7\nTEXT_HEX 488d0500000000\nTEXT_DEF xfn:log1 0\nTEXT_REL32 3 xclo:log1\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nCAP_EXPORT log1 1\nEFF_ESCAPE 1\nEND\n";
  const cpicXao1 = "XAO1 o_cpic_\nINIT NONE\nTEXT_LEN 1\nTEXT_HEX c3\nTEXT_DEF _start 0\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nPURE_IND_CALL 1\nEND\n";
  const cdyn1Xao1 = "XAO1 o_cd1_\nINIT NONE\nTEXT_LEN 1\nTEXT_HEX c3\nTEXT_DEF xfn:dyn_fn 0\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nCAP_EXPORT dyn_fn 256\nEND\n";
  const cdyn2bXao1 = "XAO1 o_cd2b_\nINIT NONE\nTEXT_LEN 7\nTEXT_HEX 488d0500000000\nTEXT_DEF _start 0\nTEXT_REL32 3 xclo:dyn_fn\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nEND\n";
  const cdyn2tXao1 = "XAO1 o_cd2t_\nINIT NONE\nTEXT_LEN 7\nTEXT_HEX 488d0500000000\nTEXT_DEF _start 0\nTEXT_REL32 3 xclo:dyn_fn\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nCAP_CHECKED dyn_fn 256\nEND\n";
  const cdynSbXao1 = "XAO1 o_cdsb_\nINIT NONE\nTEXT_LEN 7\nTEXT_HEX 488d0500000000\nTEXT_DEF xfn:dyn_fn 0\nTEXT_REL32 3 xclo:dyn_fn\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nCAP_EXPORT dyn_fn 256\nEND\n";
  const cdynU1Xao1 = "XAO1 o_cdu1_\nINIT NONE\nTEXT_LEN 5\nTEXT_HEX e800000000\nTEXT_DEF _start 0\nTEXT_REL32 1 xfn:apply-dyn\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nEFF_ESCAPE 1\nCAP_CHECKED apply-dyn 256\nEND\n";
  const cdynU2Xao1 = "XAO1 o_cdu2_\nINIT NONE\nTEXT_LEN 1\nTEXT_HEX c3\nTEXT_DEF xfn:apply-dyn 0\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nCAP_EXPORT apply-dyn 256\nEND\n";
  const [q1, e1] = xalStCapRoundtrip(c1Xao1);
  const [q2m, e2m] = xalStCapRoundtrip(c2mXao1);
  const [q2b, e2b] = xalStCapRoundtrip(c2bXao1);
  const [q2c, e2c] = xalStCapRoundtrip(c2cXao1);
  const [q2cn, e2cn] = xalStCapRoundtrip(c2cnXao1);
  const [q2c2, e2c2] = xalStCapRoundtrip(c2c2Xao1);
  const [q2k, e2k] = xalStCapRoundtrip(c2kXao1);
  const [q2ck, e2ck] = xalStCapRoundtrip(c2ckXao1);
  const [qself, eself] = xalStCapRoundtrip(cselfXao1);
  const [qpic, epic] = xalStCapRoundtrip(cpicXao1);
  const [qd1, ed1] = xalStCapRoundtrip(cdyn1Xao1);
  const [qd2b, ed2b] = xalStCapRoundtrip(cdyn2bXao1);
  const [qd2t, ed2t] = xalStCapRoundtrip(cdyn2tXao1);
  const [qdsb, edsb] = xalStCapRoundtrip(cdynSbXao1);
  const [qu1, eu1] = xalStCapRoundtrip(cdynU1Xao1);
  const [qu2, eu2] = xalStCapRoundtrip(cdynU2Xao1);
  if ((al_truthy(e1) ||
    al_truthy(e2m) ||
    al_truthy(e2b) ||
    al_truthy(e2c) ||
    al_truthy(e2cn) ||
    al_truthy(e2c2) ||
    al_truthy(e2k) ||
    al_truthy(e2ck) ||
    al_truthy(eself) ||
    al_truthy(epic) ||
    al_truthy(ed1) ||
    al_truthy(ed2b) ||
    al_truthy(ed2t) ||
    al_truthy(edsb) ||
    al_truthy(eu1) ||
    al_truthy(eu2))) {
    return "Self-test failed: XAO1/XAO7 round-trip error in cap test";
  } else {
    return xalStCapLinkVerdicts(q1, q2m, q2b, q2c, q2cn, q2c2, q2k, q2ck, qself, qpic, qd1, qd2b, qd2t, qdsb, qu1, qu2);
  }
}

/**
 * Link-rule verdicts for the cap self-test objects: cross-unit references need the exact CAP_CHECKED mask, a closure
 * with neither CAP_CHECKED nor EFF_ESCAPE is an unaccounted escape, and same-unit closures are the compiler's call.
 */
/** @caps (!fs !exec !actors !try) */
function xalStCapLinkVerdicts(q1, q2m, q2b, q2c, q2cn, q2c2, q2k, q2ck, qself, qpic, qd1, qd2b, qd2t, qdsb, qu1, qu2) {
  const s1 = xalSerializeXao1(q1);
  const s2ck = xalSerializeXao1(q2ck);
  const spic = xalSerializeXao1(qpic);
  if (((stringFind(s1, "CAP_EXPORT log1 1\n", 0n) < 0n) ||
    (stringFind(s2ck, "CAP_CHECKED log1 1\n", 0n) < 0n) ||
    (stringFind(s2ck, "EFF_ESCAPE 1\n", 0n) < 0n) ||
    (stringFind(spic, "PURE_IND_CALL 1\n", 0n) < 0n))) {
    return "Self-test failed: cap directive missing from XAO1 serialization";
  } else {
    const [_l1, errM] = xalLinkXaoObjects([q1, q2m], "/dev/null", 0n, 1n);
    const [_l2, errB] = xalLinkXaoObjects([q1, q2b], "/dev/null", 0n, 1n);
    const [_l3, errC] = xalLinkXaoObjects([q1, q2cn], "/dev/null", 0n, 1n);
    const [_l4, errC2] = xalLinkXaoObjects([q1, q2c2], "/dev/null", 0n, 1n);
    const [_l5, errPic] = xalLinkXaoObjects([q2ck, qpic], "/dev/null", 0n, 1n);
    const [_l6, errDynEsc] = xalLinkXaoObjects([qd1, qd2b], "/dev/null", 0n, 1n);
    const errOk = xalVerifyCapLinks(xalIdxList([q1, q2k], 0n, null));
    const errCok = xalVerifyCapLinks(xalIdxList([q1, q2ck], 0n, null));
    const errTok = xalVerifyCapLinks(xalIdxList([q1, q2c], 0n, null));
    const errSok = xalVerifyCapLinks(xalIdxList([qself], 0n, null));
    const errDynTok = xalVerifyCapLinks(xalIdxList([qd1, qd2t], 0n, null));
    const errDynSelf = xalVerifyCapLinks(xalIdxList([qdsb], 0n, null));
    const errDynOk = xalVerifyCapLinks(xalIdxList([qu1, qu2], 0n, null));
    if ((!(al_equal(errM, "Link error: cross-unit capability mismatch for log1")))) {
      return ("Self-test failed: missing CAP_CHECKED not caught: " + (al_truthy(errM) ? errM : "nil"));
    } else if ((!(al_equal(errB, "Link error: cross-unit capability mismatch for log1")))) {
      return ("Self-test failed: mismatched CAP_CHECKED not caught: " + (al_truthy(errB) ? errB : "nil"));
    } else if ((!(al_equal(errC, "Link error: effectful function log1 cannot escape as closure across .xao2 without !dyn")))) {
      return ("Self-test failed: unaccounted cap closure escape not caught: " + (al_truthy(errC) ? errC : "nil"));
    } else if ((!(al_equal(errC2, "Link error: cross-unit capability mismatch for log1")))) {
      return ("Self-test failed: cap closure escape CAP_CHECKED mismatch not caught: " + (al_truthy(errC2) ? errC2 : "nil"));
    } else if ((!(al_equal(errPic, "Link error: cannot link pure dynamic closure call with escaping effectful closure")))) {
      return ("Self-test failed: EFF_ESCAPE + PURE_IND_CALL not caught: " + (al_truthy(errPic) ? errPic : "nil"));
    } else if ((!(al_truthy(errDynEsc) && (stringFind(errDynEsc, "Link error", 0n) >= 0n)))) {
      return ("Self-test failed: unaccounted !dyn closure escape not caught: " + (al_truthy(errDynEsc) ? errDynEsc : "nil"));
    } else if (al_truthy(errOk)) {
      return ("Self-test failed: valid CAP_CHECKED rejected: " + errOk);
    } else if (al_truthy(errCok)) {
      return ("Self-test failed: valid !dyn CAP_CHECKED closure rejected: " + errCok);
    } else if (al_truthy(errTok)) {
      return ("Self-test failed: valid typed-effect/spawn closure (exact CAP_CHECKED, no EFF_ESCAPE) rejected: " + errTok);
    } else if (al_truthy(errSok)) {
      return ("Self-test failed: valid same-unit !dyn closure rejected: " + errSok);
    } else if (al_truthy(errDynTok)) {
      return ("Self-test failed: valid typed-effect !dyn(256) closure rejected: " + errDynTok);
    } else if (al_truthy(errDynSelf)) {
      return ("Self-test failed: same-unit closure without EFF_ESCAPE rejected: " + errDynSelf);
    } else if (al_truthy(errDynOk)) {
      return ("Self-test failed: valid EFF_ESCAPE + CAP_EXPORT !dyn(256) rejected: " + errDynOk);
    } else {
      return null;
    }
  }
}

/** Create a mode-0700 private temporary directory for linker self-tests. */
/** @param {string} pfx @caps !exec */
function xalMktempDir(pfx) {
  const ex = sysExec(
    [
      "/bin/sh",
      "-c",
      "PATH=/usr/bin:/bin; d=$(mktemp -d \"${TMPDIR:-/tmp}/${1}.XXXXXX\") && chmod 700 \"$d\" && printf %s \"$d\"",
      "_",
      pfx
    ],
    ""
  );
  const rc = head(ex);
  const out = head(tail(ex));
  if (((rc === 0n) && (al_len(out) > 0n))) {
    const n = al_len(out);
    const clean = ((al_at(out, al_wrap((n - 1n))) === 10n) ? al_sub(out, 0n, al_wrap((n - 1n))) : out);
    return [clean, null];
  } else {
    return [null, "Failed to create private temporary directory"];
  }
}

/** Recursively remove a temporary directory created during builds or self-tests. */
/** @caps !exec */
function xalRmTempDir(dir) {
  if ((al_truthy(dir) && (al_len(dir) > 0n))) {
    const _ = sysExec(["/bin/rm", "-rf", "--", dir], "");
    return null;
  } else {
    return null;
  }
}

/**
 * Reader parity: the dependency/signature scanner tokenizes |...|, strings and comments exactly like the compiler's reader.
 * Expected defuns come from builtin parse-lisp; the scanner must report the same (name . arity) set, keep scanning code
 * that follows tokens such as '|;| '|"| '|)|, and never leak comment/string/bar-token text into the symbol references.
 * Extract the expected public (name . arity) map from builtin parse-lisp output for reader-parity testing.
 */
/** @param {readonly unknown[]} forms @param {XalIntMap} acc @returns {XalIntMap} */
function xalRcExpectedDefs(forms, acc) {
  if ((forms === null)) {
    return acc;
  } else if ((pairp(head(forms)) &&
    symbolp(head(head(forms))) &&
    al_equal(al_str(head(head(forms))), "def") &&
    pairp(tail(head(forms))) &&
    pairp(tail(tail(head(forms)))))) {
    const hdr = head(tail(head(forms)));
    const nm = (symbolp(hdr) ? hdr : ((pairp(hdr) && symbolp(head(hdr))) ? head(hdr) : null));
    if (al_truthy(nm)) {
      return xalRcExpectedDefs(tail(forms), mapPut(acc, al_str(nm), al_len(head(tail(tail(head(forms)))))));
    } else {
      return xalRcExpectedDefs(tail(forms), acc);
    }
  } else {
    return xalRcExpectedDefs(tail(forms), acc);
  }
}

/** Check that two defun arity maps agree on every key in ks. */
/** @param {XalIntMap} a @param {XalIntMap} b @param {XalStrList} ks @returns {boolean} */
function xalRcMapSame(a, b, ks) {
  if ((ks === null)) {
    return true;
  } else if ((!(b.has(head(ks)) && (al_map_get_or(a, head(ks), -1n) === al_map_get_or(b, head(ks), -2n))))) {
    return null;
  } else {
    return xalRcMapSame(a, b, tail(ks));
  }
}

/** Assert that xal-scan-sigs extracts the exact same public defun arities as builtin parse-lisp on a sample. */
/** @param {string} label @param {string} txt */
function xalRcCheckText(label, txt) {
  const r = tryParseLisp(txt);
  if ((!(al_eq(al_at(r, 0n), sym("ok"))))) {
    return (label + ": compiler reader rejects the sample: " + al_at(r, 1n));
  } else {
    const want = xalRcExpectedDefs(al_at(r, 1n), new Map());
    const sig = xalScanSigs(txt);
    const got = al_at(sig, 0n);
    if (((al_len(want) === al_len(got)) && al_truthy(xalRcMapSame(want, got, mapKeys(want))))) {
      return null;
    } else {
      return (label + ": scanner defuns " + formatSexp(mapKeys(got)) + " differ from the compiler reader's " + formatSexp(mapKeys(want)));
    }
  }
}

/** Locate tests/reader_corpus.aln relative to the current directory or parent directory. */
/** @caps !fs-ro */
function xalRcCorpusPath() {
  if ((!(sysStat("tests/reader_corpus.aln") === null))) {
    return "tests/reader_corpus.aln";
  } else if ((!(sysStat("../tests/reader_corpus.aln") === null))) {
    return "../tests/reader_corpus.aln";
  } else {
    return null;
  }
}

/** Self-test checking signature-scanner parity with the compiler's reader on |...| escapes, strings, comments, and reader_corpus.aln. */
/** @caps (!fs-ro !try) */
function xalStReaderParity() {
  const s1 = bytesConcat(
    [
      "(def f1 (x) (+ x 1) '|;| (+ x 1000))\n",
      "(def |g h| (a b) '|\"| (zz a))\n",
      "(def f3 () '|)| (def-not 1))\n",
      "(def f4 (q) (ref-after |a b| |;| q))\n",
      "(def f5 () \"(def in-str (a) a) |\" ; (def in-comment () 1) |\n",
      "  (def |f 6| () 1))\n"
    ]
  );
  const e1 = xalRcCheckText("sample", s1);
  const sig1 = xalScanSigs(s1);
  const refs1 = al_at(sig1, 3n);
  const e2 = ((!(refs1.has("zz") && refs1.has("def-not") && refs1.has("ref-after") && refs1.has("g h"))) ? "sample: code after |;| |\"| |)| tokens was not scanned as code" : ((refs1.has("in-str") || refs1.has("in-comment") || refs1.has("|g h|")) ? "sample: string/comment/bar-token text leaked into references" : null));
  const cp = xalRcCorpusPath();
  const e3 = ((cp === null) ? null : xalRcCheckText("corpus", readFile(cp)));
  const sbSrc = "#!/usr/bin/env alien-run ; (def in-shebang () 0) \"\n(def sb-f (x) (+ x 1))\n";
  const e4 = xalRcCheckText("shebang", sbSrc);
  const sbRefs = al_at(xalScanSigs(sbSrc), 3n);
  const e5 = (
    (sbRefs.has("in-shebang") || sbRefs.has("alien-run"))
      ? "shebang: shebang line text leaked into references"
      : null
  );
  const vecSrc = "'#(def fake1 (x) x)\n#(def fake2 (x) x)\n(def real-v (x) (fake1 x))\n";
  const e6 = xalRcCheckText("vec-lit-top", vecSrc);
  const vtSym = ("a" + bytesByte(11n) + "b");
  const vtSrc = ("(def " + vtSym + " ((x i64)) -> i64 (+ x 1))\n");
  const e7 = xalRcCheckText("vt-sym", vtSrc);
  const genSrc = "(def (gfn a) ((x a) (v (!vec a))) -> (!vec a) !io (print x) v)\n(def- (gpriv a) ((x a)) -> a x)\n";
  const e8 = xalRcCheckText("generic-def", genSrc);
  const gsig = xalScanSigs(genSrc);
  const e9 = ((!(al_map_get_or(al_at(gsig, 8n), "gfn", 0n) === 2n)) ? "generic-def: (!vec a) uniqueness mask missing" : ((!(al_map_get_or(al_at(gsig, 9n), "gfn", 0n) === 1n)) ? "generic-def: !io capability mask missing" : ((!(al_equal(xalDupDefsForSrc(genSrc), [cons("gfn", true), cons("gpriv", null)]))) ? "generic-def: xal-dup-defs-for-src missed generic headers" : null)));
  if ((!(e1 === null))) {
    return e1;
  } else if ((!(e2 === null))) {
    return e2;
  } else if ((!(e3 === null))) {
    return e3;
  } else if ((!(e4 === null))) {
    return e4;
  } else if ((!(e5 === null))) {
    return e5;
  } else if ((!(e6 === null))) {
    return e6;
  } else if ((!(e7 === null))) {
    return e7;
  } else if ((!(e8 === null))) {
    return e8;
  } else if ((!(e9 === null))) {
    return e9;
  } else {
    return null;
  }
}

/** Execute the full XAO1/XAO7/ELF64 linker self-test, linking and running a synthetic x86-64 binary expecting exit code 42. */
/** @caps (!fs !exec !actors !try) */
function xalRunSelfTest() {
  const sigErr = xalRunSelfTestSigs();
  if (al_truthy(sigErr)) {
    return [null, sigErr];
  } else {
    const uqErr = xalStUniqLinkChecks();
    if (al_truthy(uqErr)) {
      return [null, uqErr];
    } else {
      const capErr = xalStCapLinkChecks();
      if (al_truthy(capErr)) {
        return [null, capErr];
      } else {
        const rtText = xalBytesOf([232n, 0n, 0n, 0n, 0n, 232n, 0n, 0n, 0n, 0n, 72n, 137n, 199n, 184n, 60n, 0n, 0n, 0n, 15n, 5n]);
        const rtCdata = bytesConcat([bytesU64(10n), bytesU64(0n)]);
        const mockRt = xalBuildObj("_runtime", null, true, rtText, [cons("_start", 0n)], [cons(1n, "xa_init_program"), cons(6n, "obj2_get_exit_code")], "", null, "", null, rtCdata, [cons("rt_magic", 0n), cons("rt_ptr_to_obj2", 8n)], [cons(8n, "obj2_cval")], null);
        const mockObj2 = xalSelfTestBuildObj2();
        const wireRt = xalSerializeXao1(mockRt);
        const wireObj2 = xalSerializeXao1(mockObj2);
        if ((stringFind(wireRt, "MDATA_", 0n) >= 0n)) {
          return [null, "Self-test failed: empty MDATA should be omitted in XAO1"];
        } else if (((stringFind(wireObj2, "MDATA_LEN 8\n", 0n) < 0n) ||
          (stringFind(wireObj2, "MDATA_DEF xm_mut_accum 0\n", 0n) < 0n))) {
          return [null, "Self-test failed: MDATA directives missing from XAO1"];
        } else {
          const [pRt, e1] = xalParseXao1(wireRt);
          if (al_truthy(e1)) {
            return [null, ("Self-test XAO1 parse rt: " + e1)];
          } else {
            const [pObj2, e2] = xalParseXao1(wireObj2);
            if (al_truthy(e2)) {
              return [null, ("Self-test XAO1 parse obj2: " + e2)];
            } else if (((!(al_truthy(al_at(pRt, 2n)))) || al_truthy(al_at(pObj2, 2n)))) {
              return [null, "Self-test failed: runtime detection mismatch"];
            } else {
              const [qRt, e3] = xalDecodeXao2(xalEncodeXao2(pRt));
              if (al_truthy(e3)) {
                return [null, ("Self-test XAO2 rt: " + e3)];
              } else {
                const [qObj2, e4] = xalDecodeXao2(xalEncodeXao2(pObj2));
                if (al_truthy(e4)) {
                  return [null, ("Self-test XAO2 obj2: " + e4)];
                } else {
                  const [td, tdErr] = xalMktempDir("xa_xao_selftest");
                  if (al_truthy(tdErr)) {
                    return [null, tdErr];
                  } else {
                    const elfPath = xalPathJoin(td, "selftest_elf");
                    const [stats, lerr] = xalLinkXaoObjects([qRt, qObj2], elfPath, 180224n, 2n);
                    if (al_truthy(lerr)) {
                      xalRmTempDir(td);
                      return [null, ("Self-test link: " + lerr)];
                    } else {
                      const st = sysStat(elfPath);
                      const isExec = (al_truthy(st) ? al_bool((!((nth(2n, st) & 64n) === 0n))) : null);
                      const exres = sysExec([elfPath], "");
                      const rc = head(exres);
                      xalRmTempDir(td);
                      if ((!al_truthy(isExec))) {
                        return [null, "Self-test failed: output ELF64 not executable"];
                      } else if ((!(rc === 42n))) {
                        return [null, ("Self-test ELF64 exited with " + al_str(rc) + ", expected 42")];
                      } else {
                        return [stats, null];
                      }
                    }
                  }
                }
              }
            }
          }
        }
      }
    }
  }
}

/**
 * Options vec (10 slots):
 * 0:manifest 1:out-elf 2:compiler 3:cache-dir 4:workers 5:bss-size 6:json 7:self-test 8:target 9:tc-mode
 * Construct the default 10-slot CLI options vector expected by xal-parse-cli.
 */
// local
/** @returns {readonly unknown[]} */
function xalDefaultCliOpts() {
  return ["", "", "", "", 4n, 180224n, null, null, "x86_64-linux", ""];
}

/** Parse alien-link CLI flags into the 10-slot options vector, validating target, worker count (0..64), BSS size, and typecheck mode. */
/** @param {XalStrList} args @param {readonly unknown[]} opts */
function xalParseCli(args, opts) {
  if ((al_len(opts) < 10n)) {
    return [null, "Internal error: xal-parse-cli requires a 10-slot options vector"];
  } else if ((args === null)) {
    return [opts, null];
  } else {
    const flag = head(args);
    const rem = tail(args);
    if ((al_equal(flag, "--help") || al_equal(flag, "-h"))) {
      return [sym("help"), null];
    } else if (al_equal(flag, "--self-test")) {
      return xalParseCli(rem, mapPut(opts, 7n, true));
    } else if (al_equal(flag, "--json")) {
      return xalParseCli(rem, mapPut(opts, 6n, true));
    } else if (al_equal(flag, "--strict-types")) {
      if (al_equal(al_at(opts, 9n), "notc")) {
        return [null, "CLI error: --strict-types cannot be combined with --no-typecheck"];
      } else {
        return xalParseCli(rem, mapPut(opts, 9n, "strict"));
      }
    } else if (al_equal(flag, "--no-typecheck")) {
      if (al_equal(al_at(opts, 9n), "strict")) {
        return [null, "CLI error: --strict-types cannot be combined with --no-typecheck"];
      } else {
        return xalParseCli(rem, mapPut(opts, 9n, "notc"));
      }
    } else if (al_equal(flag, "--manifest")) {
      if ((rem === null)) {
        return [null, "Missing value for --manifest"];
      } else {
        return xalParseCli(tail(rem), mapPut(opts, 0n, head(rem)));
      }
    } else if (al_equal(flag, "--out-elf")) {
      if ((rem === null)) {
        return [null, "Missing value for --out-elf"];
      } else {
        return xalParseCli(tail(rem), mapPut(opts, 1n, head(rem)));
      }
    } else if (al_equal(flag, "--compiler")) {
      if ((rem === null)) {
        return [null, "Missing value for --compiler"];
      } else {
        return xalParseCli(tail(rem), mapPut(opts, 2n, head(rem)));
      }
    } else if (al_equal(flag, "--cache-dir")) {
      if ((rem === null)) {
        return [null, "Missing value for --cache-dir"];
      } else {
        return xalParseCli(tail(rem), mapPut(opts, 3n, head(rem)));
      }
    } else if (al_equal(flag, "--target")) {
      if ((rem === null)) {
        return [null, "Missing value for --target"];
      } else {
        const ntgt = xalNormTarget(head(rem));
        if (al_truthy(ntgt)) {
          return xalParseCli(tail(rem), mapPut(opts, 8n, ntgt));
        } else {
          return [null, ("Invalid --target (expected x86_64-linux or aarch64-linux): " + head(rem))];
        }
      }
    } else if (al_equal(flag, "--workers")) {
      if ((rem === null)) {
        return [null, "Missing value for --workers"];
      } else {
        const [w, ok] = xalParseIntSlice(head(rem), 0n, al_len(head(rem)));
        if ((al_truthy(ok) && (w >= 0n) && (w <= 64n))) {
          return xalParseCli(tail(rem), mapPut(opts, 4n, w));
        } else {
          return [null, ("Invalid --workers (must be 0..64): " + head(rem))];
        }
      }
    } else if (al_equal(flag, "--bss-size")) {
      if ((rem === null)) {
        return [null, "Missing value for --bss-size"];
      } else {
        const [b, ok] = xalParseIntSlice(head(rem), 0n, al_len(head(rem)));
        if ((al_truthy(ok) && (b >= 0n) && (b <= 268435456n))) {
          return xalParseCli(tail(rem), mapPut(opts, 5n, b));
        } else {
          return [null, ("Invalid --bss-size (must be 0..268435456): " + head(rem))];
        }
      }
    } else {
      return [null, ("Unknown argument: " + flag)];
    }
  }
}

/** Encode a 4-bit nibble (0..15) as a lowercase hexadecimal ASCII byte for JSON escaping. */
/** @param {bigint} v @returns {string} */
function xaljHexNibble(v) {
  if ((v < 10n)) {
    return bytesByte(al_wrap((48n + v)));
  } else {
    return bytesByte(al_wrap((87n + v)));
  }
}

/** Escape a special or invalid byte into its JSON string escape sequence. */
/** @param {bigint} cc @returns {string} */
function xaljJsonEscChar(cc) {
  if ((cc === 92n)) {
    return "\\\\";
  } else if ((cc === 34n)) {
    return "\\\"";
  } else if ((cc === 10n)) {
    return "\\n";
  } else if ((cc === 13n)) {
    return "\\r";
  } else if ((cc === 9n)) {
    return "\\t";
  } else {
    return ("\\u00" + xaljHexNibble(((cc >> 4n) & 15n)) + xaljHexNibble((cc & 15n)));
  }
}

/** Check whether byte i is in bounds and within the UTF-8 continuation range [lo, hi]. */
/** @param {string} s @param {bigint} i @param {bigint} n @param {bigint} lo @param {bigint} hi @returns {boolean} */
function xaljContAtP(s, i, n, lo, hi) {
  return (al_bool((i < n)) && (al_bool((al_at(s, i) >= lo)) && al_bool((al_at(s, i) <= hi))));
}

/**
 * Length (2..4) of the strictly valid UTF-8 sequence starting at i whose lead
 * byte is >= 128, or 0 when the bytes there are not valid UTF-8 (overlong,
 * surrogate, > U+10FFFF, truncated, lone continuation).
 */
/** @param {string} s @param {bigint} i @param {bigint} n @returns {bigint} */
function xaljUtf8Len(s, i, n) {
  const c = al_at(s, i);
  if (((c >= 194n) && (c <= 223n))) {
    if (al_truthy(xaljContAtP(s, al_wrap((i + 1n)), n, 128n, 191n))) {
      return 2n;
    } else {
      return 0n;
    }
  } else if ((c === 224n)) {
    if ((al_truthy(xaljContAtP(s, al_wrap((i + 1n)), n, 160n, 191n)) &&
      al_truthy(xaljContAtP(s, al_wrap((i + 2n)), n, 128n, 191n)))) {
      return 3n;
    } else {
      return 0n;
    }
  } else if ((c === 237n)) {
    if ((al_truthy(xaljContAtP(s, al_wrap((i + 1n)), n, 128n, 159n)) &&
      al_truthy(xaljContAtP(s, al_wrap((i + 2n)), n, 128n, 191n)))) {
      return 3n;
    } else {
      return 0n;
    }
  } else if (((c >= 225n) && (c <= 239n))) {
    if ((al_truthy(xaljContAtP(s, al_wrap((i + 1n)), n, 128n, 191n)) &&
      al_truthy(xaljContAtP(s, al_wrap((i + 2n)), n, 128n, 191n)))) {
      return 3n;
    } else {
      return 0n;
    }
  } else if ((c === 240n)) {
    if ((al_truthy(xaljContAtP(s, al_wrap((i + 1n)), n, 144n, 191n)) &&
      al_truthy(xaljContAtP(s, al_wrap((i + 2n)), n, 128n, 191n)) &&
      al_truthy(xaljContAtP(s, al_wrap((i + 3n)), n, 128n, 191n)))) {
      return 4n;
    } else {
      return 0n;
    }
  } else if ((c === 244n)) {
    if ((al_truthy(xaljContAtP(s, al_wrap((i + 1n)), n, 128n, 143n)) &&
      al_truthy(xaljContAtP(s, al_wrap((i + 2n)), n, 128n, 191n)) &&
      al_truthy(xaljContAtP(s, al_wrap((i + 3n)), n, 128n, 191n)))) {
      return 4n;
    } else {
      return 0n;
    }
  } else if (((c >= 241n) && (c <= 243n))) {
    if ((al_truthy(xaljContAtP(s, al_wrap((i + 1n)), n, 128n, 191n)) &&
      al_truthy(xaljContAtP(s, al_wrap((i + 2n)), n, 128n, 191n)) &&
      al_truthy(xaljContAtP(s, al_wrap((i + 3n)), n, 128n, 191n)))) {
      return 4n;
    } else {
      return 0n;
    }
  } else {
    return 0n;
  }
}

/**
 * Valid UTF-8 passes through unchanged; every byte of an invalid sequence
 * becomes \u00XX; quote, backslash and controls are escaped.
 */
/** @param {string} s @param {bigint} i @param {bigint} n @param {bigint} seg @param {XalStrList} acc @returns {string} */
function xaljJsonEscLoop(s, i, n, seg, acc) {
  if ((i >= n)) {
    const acc2 = ((i > seg) ? cons(al_sub(s, seg, i), acc) : acc);
    return bytesConcat(reverse(acc2));
  } else {
    const cc = al_at(s, i);
    if ((cc < 128n)) {
      if (((cc === 34n) || (cc === 92n) || (cc < 32n))) {
        const acc2 = ((i > seg) ? cons(al_sub(s, seg, i), acc) : acc);
        return xaljJsonEscLoop(s, al_wrap((i + 1n)), n, al_wrap((i + 1n)), cons(xaljJsonEscChar(cc), acc2));
      } else {
        return xaljJsonEscLoop(s, al_wrap((i + 1n)), n, seg, acc);
      }
    } else {
      const ul = xaljUtf8Len(s, i, n);
      if ((ul > 0n)) {
        return xaljJsonEscLoop(s, al_wrap((i + ul)), n, seg, acc);
      } else {
        const acc2 = ((i > seg) ? cons(al_sub(s, seg, i), acc) : acc);
        return xaljJsonEscLoop(s, al_wrap((i + 1n)), n, al_wrap((i + 1n)), cons(xaljJsonEscChar(cc), acc2));
      }
    }
  }
}

/** Wrapper delegating JSON string escaping to the UTF-8-aware xalj-json-esc-loop. */
/** @param {string} s @param {bigint} i @param {bigint} n @param {XalStrList} acc @returns {string} */
function xalJsonEscLoop(s, i, n, acc) {
  return xaljJsonEscLoop(s, i, n, i, acc);
}

/** Format a string as a double-quoted JSON string literal. */
/** @param {string} s @returns {string} */
function xalJsonStr(s) {
  return bytesConcat(["\"", xalJsonEscLoop(s, 0n, al_len(s), null), "\""]);
}

/** Format a Lisp boolean as JSON 'true' or 'false'. */
/** @param {boolean} b @returns {string} */
function xalJsonBool(b) {
  if (al_truthy(b)) {
    return "true";
  } else {
    return "false";
  }
}

/** Print pretty-printed JSON build statistics (cache hits/misses, stage timings, ELF sizes, and relocation counts). */
/** @param {readonly unknown[]} st @caps !io */
function xalPrintBuildJson(st) {
  return print(
    bytesConcat(
      [
        "{\n",
        "  \"out_elf\": ",
        xalJsonStr(al_at(st, 0n)),
        ",\n",
        "  \"manifest\": ",
        xalJsonStr(al_at(st, 1n)),
        ",\n",
        "  \"compiler\": ",
        xalJsonStr(al_at(st, 2n)),
        ",\n",
        "  \"cache_dir\": ",
        xalJsonStr(al_at(st, 3n)),
        ",\n",
        "  \"total_objects\": ",
        al_str(al_at(st, 4n)),
        ",\n",
        "  \"user_objects\": ",
        al_str(al_at(st, 5n)),
        ",\n",
        "  \"include_stdlib\": ",
        xalJsonBool(al_at(st, 6n)),
        ",\n",
        "  \"hits\": ",
        al_str(al_at(st, 7n)),
        ",\n",
        "  \"misses\": ",
        al_str(al_at(st, 8n)),
        ",\n",
        "  \"user_hits\": ",
        al_str(al_at(st, 9n)),
        ",\n",
        "  \"user_misses\": ",
        al_str(al_at(st, 10n)),
        ",\n",
        "  \"rt_hit\": ",
        xalJsonBool(al_at(st, 11n)),
        ",\n",
        "  \"stdlib_hit\": ",
        xalJsonBool(al_at(st, 12n)),
        ",\n",
        "  \"scan_ms\": ",
        xalFmtMs10(al_at(st, 13n)),
        ",\n",
        "  \"compile_ms\": ",
        xalFmtMs10(al_at(st, 14n)),
        ",\n",
        "  \"load_ms\": ",
        xalFmtMs10(al_at(st, 15n)),
        ",\n",
        "  \"link_ms\": ",
        xalFmtMs10(al_at(st, 16n)),
        ",\n",
        "  \"total_ms\": ",
        xalFmtMs10(al_at(st, 17n)),
        ",\n",
        "  \"elf_bytes\": ",
        al_str(al_at(st, 18n)),
        ",\n",
        "  \"code_bytes\": ",
        al_str(al_at(st, 19n)),
        ",\n",
        "  \"data_bytes\": ",
        al_str(al_at(st, 20n)),
        ",\n",
        "  \"symbols\": ",
        al_str(al_at(st, 21n)),
        ",\n",
        "  \"exports\": ",
        al_str(al_at(st, 22n)),
        ",\n",
        "  \"rel32\": ",
        al_str(al_at(st, 23n)),
        ",\n",
        "  \"rel64\": ",
        al_str(al_at(st, 24n)),
        "\n",
        "}"
      ]
    )
  );
}

/** Print a concise single-line human-readable build summary with size, cache hits, and stage timings. */
/** @param {readonly unknown[]} st @caps !io */
function xalPrintBuildText(st) {
  return print(
    bytesConcat(
      [
        "Built ",
        al_at(st, 0n),
        " (",
        al_str(al_at(st, 18n)),
        " B, ",
        al_str(al_at(st, 5n)),
        " engines, cache ",
        al_str(al_at(st, 7n)),
        "/",
        al_str(al_at(st, 4n)),
        " hits) in ",
        xalFmtMs10(al_at(st, 17n)),
        " ms (scan=",
        xalFmtMs10(al_at(st, 13n)),
        ", compile=",
        xalFmtMs10(al_at(st, 14n)),
        ", load=",
        xalFmtMs10(al_at(st, 15n)),
        ", link=",
        xalFmtMs10(al_at(st, 16n)),
        ")"
      ]
    )
  );
}

/** Self-test verifying XAO1 symbol escaping/unescaping (including empty \e and special bytes) across XAO7 round-trips. */
function xalStNameEscape() {
  const txt = ("XAO1 o_esc_\nINIT NONE\nTEXT_LEN 1\nTEXT_HEX c3\nTEXT_DEF xfn:a\\sb\\tc\\nd\\r\\\\e;\"|#:,é% 0\n" + "GDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 8\nCDATA_HEX 0000000000000000\nEXPORT a\\sb xclo:a\\sb @cdata+0 1\nEXPORT \\e xclo: @cdata+0 1\nEND\n");
  const [o1, e1] = xalParseXao1(txt);
  if (al_truthy(e1)) {
    return ("name-escape parse: " + e1);
  } else {
    const defs = al_at(o1, 7n);
    const [q1, d1] = xalDecodeXao2(xalEncodeXao2(o1));
    if (al_truthy(d1)) {
      return ("name-escape XAO7 round trip: " + d1);
    } else {
      const s1 = xalSerializeXao1(q1);
      if ((stringFind(s1, "TEXT_DEF xfn:a\\sb\\tc\\nd\\r\\\\e", 0n) < 0n)) {
        return "name-escape: serializer did not re-escape names";
      } else if ((stringFind(s1, "EXPORT \\e xclo: ", 0n) < 0n)) {
        return "name-escape: empty name not re-escaped";
      } else {
        const [o2, e2] = xalParseXao1(s1);
        if ((al_truthy(e2) || (!(al_equal(al_at(o2, 7n), defs))))) {
          return "name-escape: serialize/parse round trip differs";
        } else {
          const [_o3, e3] = xalParseXao1("XAO1 o_bad_\nTEXT_DEF xfn:a\\q 0\nEND\n");
          if ((e3 === null)) {
            return "name-escape: malformed escape accepted";
          } else {
            return null;
          }
        }
      }
    }
  }
}

/**
 * Cache identity self-tests: SHA-256 keys, key sensitivity, old-format caches ignored, stale temp reaping
 * Check that a string is a 64-character lowercase hexadecimal SHA-256 digest.
 */
/** @param {string} h @returns {boolean} */
function xalStHexOkP(h) {
  return (al_bool((al_len(h) === 64n)) && al_equal(h, stringDowncase(h)));
}

/** Self-test verifying SHA-256 content keys, manifest key sensitivity, length-prefixed multi-hashing, scanner-version sig invalidation, and bumped cache filenames. */
function xalStCacheChecks1() {
  const srcA = "(def f () 1)";
  const ha = xalHash16(srcA);
  const fa = [[0n, "m/a.aln", 12n, 7n, ha]];
  const fb = [[0n, "m/a.aln", 12n, 7n, xalHash16("(def f () 2)")]];
  const k1 = xalManifestKey("ck", fa);
  const k2 = xalManifestKey("ck", fb);
  const k3 = xalManifestKey("ck2", fa);
  const eh = xalSigEntryHash(ha);
  const sumCur = xalScanSummary(srcA, 12n, 7n, ha);
  const sumStale = [
    12n,
    7n,
    ha,
    al_at(sumCur, 3n),
    al_at(sumCur, 4n),
    al_at(sumCur, 5n),
    al_at(sumCur, 6n),
    al_at(sumCur, 7n),
    al_at(sumCur, 8n),
    al_at(sumCur, 9n),
    al_at(sumCur, 10n)
  ];
  const bStale = xalEncSigEntries(["m/a.aln"], mapPut(new Map(), "m/a.aln", sumStale), [bytesU32(1n), "XSG8"]);
  const mStale = xalDecSigEntries(bStale, 8n, al_len(bStale), 1n, new Map());
  const bCur = xalEncSigEntries(["m/a.aln"], mapPut(new Map(), "m/a.aln", sumCur), [bytesU32(1n), "XSG8"]);
  const mCur = xalDecSigEntries(bCur, 8n, al_len(bCur), 1n, new Map());
  const pStale = xalPrepSources(["m/a.aln"], fa, mStale, null, null, new Map(), null);
  const pCur = xalPrepSources(["m/a.aln"], fa, mCur, null, null, new Map(), null);
  if ((!(al_equal(xalHash16("abc"), "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad") &&
    al_equal(xalSha256Hex(""), "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855") &&
    al_equal(xalHash8("abc"), "ba7816bf")))) {
    return "cache self-test: unexpected SHA-256 hex encoding";
  } else if ((!(al_truthy(xalValidPlanPathP("/cache/object.xao2", "/cache")) &&
    al_truthy(xalValidPlanPathP("/cache/.object", "/cache/")) &&
    al_truthy(xalValidPlanPathP("nested/object.xao2", ".")) &&
    (!(al_truthy(xalValidPlanPathP("/cache2/object.xao2", "/cache")))) &&
    (!(al_truthy(xalValidPlanPathP("/cache/nested/object.xao2", "/cache")))) &&
    (!(al_truthy(xalValidPlanPathP("/cache/..", "/cache/")))) &&
    (!(al_truthy(xalValidPlanPathP("/cache/", "/cache")))) &&
    (!(al_truthy(xalValidPlanPathP("/object.xao2", ".")))) &&
    (!(al_truthy(xalValidPlanPathP("nested//object.xao2", ".")))) &&
    (!(al_truthy(xalValidPlanPathP("nested/", ".")))) &&
    (!(al_truthy(xalValidPlanPathP(("object" + bytesByte(0n)), "."))))))) {
    return "cache self-test: plan path validation mismatch";
  } else if ((!al_truthy(xalStHexOkP(k1)))) {
    return "cache self-test: manifest key is not a 256-bit hex digest";
  } else if (al_equal(k1, k2)) {
    return "cache self-test: manifest key unchanged after a one-byte source change";
  } else if (al_equal(k1, k3)) {
    return "cache self-test: manifest key ignores the compiler key";
  } else if (al_equal(xalHash16("(def f () 1)"), xalHash16("(def f () 2)"))) {
    return "cache self-test: source hash ignores a one-byte change";
  } else if (al_equal(xalHash16Multi(["ab", "c"]), xalHash16Multi(["a", "bc"]))) {
    return "cache self-test: multi-key encoding is ambiguous";
  } else if (((!al_truthy(xalStHexOkP(eh))) || al_equal(eh, ha))) {
    return "cache self-test: sig entry hash did not mix scanner version";
  } else if (((!(al_len(al_at(pStale, 2n)) === 0n)) || (!(xalListLen(al_at(pStale, 3n)) === 1n)))) {
    return "cache self-test: stale pre-versioning XSG8 entry was not invalidated";
  } else if (((!(al_len(al_at(pCur, 2n)) === 1n)) || (!(al_at(pCur, 3n) === null)))) {
    return "cache self-test: current-version XSG8 entry did not hit";
  } else if (al_equal(xalPlanFileName(), "_plan_v1.bin")) {
    return "cache self-test: plan cache format not bumped";
  } else if (al_equal(xalSigFileName(), "_sigs_v5.bin")) {
    return "cache self-test: sig cache format not bumped";
  } else {
    return null;
  }
}

/** Self-test verifying private cache dir validation, stale .tmp_ reaping, legacy-format cleanup, and preservation of user files. */
/** @param {string} td @caps (!fs !exec !try) */
function xalStCacheDirChecks(td) {
  const oldT = xalPathJoin(td, ".tmp_mall_123.aln");
  const newT = xalPathJoin(td, ".tmp_mall_456.aln");
  const keep = xalPathJoin(td, "keep_x.xao2");
  const oldp = xalPathJoin(td, "_plan_v1.bin");
  const olds = xalPathJoin(td, "_sigs_v5.bin");
  const oldo = xalPathJoin(td, "mod_0123456789abcdef.xao2");
  const newo = xalPathJoin(td, ("mod_" + xalHash16("k") + ".xao2"));
  const w6 = xaTry(
    (() => {
      return bytesWriteFile("x", oldo, 384n);
    })
  );
  const look = xalPathJoin(td, "notes_0123456789abcdef.xao2");
  const look2 = xalPathJoin(td, "_sigs_v3.bin");
  const orph = xalPathJoin(td, "xif_0123456789abcdef.xif.mac");
  const wl = xaTry(
    (() => {
      return bytesWriteFile("user", look, 384n);
    })
  );
  const wl2 = xaTry(
    (() => {
      return bytesWriteFile("user", look2, 384n);
    })
  );
  const wm = xaTry(
    (() => {
      return bytesWriteFile("m", orph, 384n);
    })
  );
  const wm1 = xaTry(
    (() => {
      return bytesWriteFile("m", (oldp + ".mac"), 384n);
    })
  );
  const wm2 = xaTry(
    (() => {
      return bytesWriteFile("m", (olds + ".mac"), 384n);
    })
  );
  const wm3 = xaTry(
    (() => {
      return bytesWriteFile("m", (oldo + ".mac"), 384n);
    })
  );
  const w7 = xaTry(
    (() => {
      return bytesWriteFile("x", newo, 384n);
    })
  );
  const mk = xalPathJoin(td, ".alien-cache-marker");
  const w8 = xaTry(
    (() => {
      return bytesWriteFile("marker", mk, 384n);
    })
  );
  const w1 = xaTry(
    (() => {
      return bytesWriteFile("x", oldT, 384n);
    })
  );
  const w2 = xaTry(
    (() => {
      return bytesWriteFile("x", newT, 384n);
    })
  );
  const w3 = xaTry(
    (() => {
      return bytesWriteFile("x", keep, 384n);
    })
  );
  const w4 = xaTry(
    (() => {
      return bytesWriteFile("XPL1garbage-garbage-garbage-garbage", oldp, 384n);
    })
  );
  const w5 = xaTry(
    (() => {
      return bytesWriteFile("XSG6garbage", olds, 384n);
    })
  );
  const _t = sysExec(["/usr/bin/touch", "-d", "3 hours ago", oldT, keep], "");
  if ((!(al_eq(al_at(w1, 0n), sym("ok")) &&
    al_eq(al_at(w2, 0n), sym("ok")) &&
    al_eq(al_at(w3, 0n), sym("ok")) &&
    al_eq(al_at(w4, 0n), sym("ok")) &&
    al_eq(al_at(w5, 0n), sym("ok")) &&
    al_eq(al_at(w6, 0n), sym("ok")) &&
    al_eq(al_at(w7, 0n), sym("ok")) &&
    al_eq(al_at(w8, 0n), sym("ok")) &&
    al_eq(al_at(wl, 0n), sym("ok")) &&
    al_eq(al_at(wl2, 0n), sym("ok")) &&
    al_eq(al_at(wm, 0n), sym("ok")) &&
    al_eq(al_at(wm1, 0n), sym("ok")) &&
    al_eq(al_at(wm2, 0n), sym("ok")) &&
    al_eq(al_at(wm3, 0n), sym("ok"))))) {
    return "cache self-test: cannot create fixtures";
  } else if ((xalPrepareCacheDir(td) === null)) {
    return "cache self-test: private cache dir rejected";
  } else if (al_truthy(sysStat(oldT))) {
    return "cache self-test: stale .tmp_ file was not reaped";
  } else if ((sysStat(newT) === null)) {
    return "cache self-test: fresh .tmp_ file was reaped";
  } else if ((sysStat(keep) === null)) {
    return "cache self-test: non-temp cache file was reaped";
  } else if (al_truthy(sysStat(oldp))) {
    return "cache self-test: old-format plan file was not removed";
  } else if (al_truthy(sysStat(olds))) {
    return "cache self-test: old-format sig file was not removed";
  } else if (al_truthy(sysStat(oldo))) {
    return "cache self-test: old-format 16-hex object was not removed";
  } else if (al_truthy(sysStat((oldp + ".mac")))) {
    return "cache self-test: old-format plan sidecar was left behind";
  } else if (al_truthy(sysStat((olds + ".mac")))) {
    return "cache self-test: old-format sig sidecar was left behind";
  } else if (al_truthy(sysStat((oldo + ".mac")))) {
    return "cache self-test: old-format object sidecar was left behind";
  } else if (al_truthy(sysStat(orph))) {
    return "cache self-test: orphan old-format sidecar was not removed";
  } else if ((sysStat(look) === null)) {
    return "cache self-test: look-alike user .xao2 without sidecar was deleted";
  } else if ((sysStat(look2) === null)) {
    return "cache self-test: look-alike user _sigs_v3.bin without sidecar was deleted";
  } else if ((sysStat(newo) === null)) {
    return "cache self-test: current-format 64-hex object was removed";
  } else if ((sysStat(mk) === null)) {
    return "cache self-test: Makefile .alien-cache-marker was removed";
  } else {
    const key = "0123456789abcdef0123456789abcdef0123456789abcdef";
    const sg = xaTry(
      (() => {
        return xalLoadSigCache(key, xalPathJoin(td, xalSigFileName()));
      })
    );
    const pl = xaTry(
      (() => {
        return xalTryLoadPlan(key, xalPathJoin(td, xalPlanFileName()), xalHash16("m"), td);
      })
    );
    if ((!(al_eq(al_at(sg, 0n), sym("ok")) && (xalListLen(mapKeys(al_at(sg, 1n))) === 0n)))) {
      return "cache self-test: old-format sig cache was not ignored";
    } else if ((!(al_eq(al_at(pl, 0n), sym("ok"))))) {
      return "cache self-test: old-format plan cache was not ignored";
    } else {
      return null;
    }
  }
}

/** A refused (group-writable or symlinked/traversal) cache dir must be left untouched: no reaping or subdir creation. */
/** @param {string} td @caps (!io !fs !exec !try) */
function xalStRefusedDirCheck(td) {
  const bad = xalPathJoin(td, "refused");
  const t1 = xalPathJoin(bad, ".tmp_old_1.aln");
  const o1 = xalPathJoin(bad, "_plan_v1.bin");
  const victim = xalPathJoin(td, "refused_sym_victim");
  const exsub = xalPathJoin(victim, "existing_sub");
  const reald = xalPathJoin(td, "refused_real_dir");
  const symc = xalPathJoin(td, "refused_sym_cache");
  const dang = xalPathJoin(td, "refused_dang_sym");
  const _m = sysExec(["/bin/mkdir", "-m", "770", bad], "");
  const _mv = sysExec(["/bin/mkdir", "-m", "700", victim], "");
  const _me = sysExec(["/bin/mkdir", "-m", "700", exsub], "");
  const _mr = sysExec(["/bin/mkdir", "-m", "700", reald], "");
  const _ln = sysExec(["/bin/ln", "-s", "--", victim, symc], "");
  const _lnd = sysExec(["/bin/ln", "-s", "--", xalPathJoin(victim, "nonexistent"), dang], "");
  const w1 = xaTry(
    (() => {
      return bytesWriteFile("x", t1, 384n);
    })
  );
  const w2 = xaTry(
    (() => {
      return bytesWriteFile("x", o1, 384n);
    })
  );
  const _t = sysExec(["/usr/bin/touch", "-d", "3 hours ago", t1], "");
  const _c = sysExec(["/bin/chmod", "770", bad], "");
  const exe = head(sysArgv());
  const comp = xalPathJoin(td, "refused_sym_fake_comp");
  const src = xalPathJoin(td, "refused_sym_u.aln");
  const man = xalPathJoin(td, "refused_sym_m.manifest");
  const wc = xaTry(
    (() => {
      return bytesWriteFile("fake", comp, 448n);
    })
  );
  const ws = xaTry(
    (() => {
      return bytesWriteFile("(def main () 0)\n", src, 384n);
    })
  );
  const wm = xaTry(
    (() => {
      return bytesWriteFile((src + "\n"), man, 384n);
    })
  );
  const outEx = xalPathJoin(td, "refused_sym_out.elf");
  const rCwd = sysExec(
    [
      "/bin/sh",
      "-c",
      "CDPATH=; cd -- \"$1\" && shift && exec -- \"$@\"",
      "_",
      symc,
      exe,
      "--manifest",
      man,
      "--out-elf",
      outEx,
      "--compiler",
      comp,
      "--cache-dir",
      "rel_sub"
    ],
    ""
  );
  const rCwdEx = sysExec(
    [
      "/bin/sh",
      "-c",
      "CDPATH=; cd -- \"$1\" && shift && exec -- \"$@\"",
      "_",
      symc,
      exe,
      "--manifest",
      man,
      "--out-elf",
      outEx,
      "--compiler",
      comp,
      "--cache-dir",
      "existing_sub"
    ],
    ""
  );
  const pfSym = (() => {
    const [st, _d, _k, _s, _si] = xalPreflightBuild(xalPathJoin(symc, "existing_sub"), outEx);
    return st;
  })();
  const pfDot = (() => {
    const [st, _d, _k, _s, _si] = xalPreflightBuild(xalPathJoin(td, "refused_real_dir/../refused_sym_cache/existing_sub"), outEx);
    return st;
  })();
  if ((!(al_eq(al_at(w1, 0n), sym("ok")) &&
    al_eq(al_at(w2, 0n), sym("ok")) &&
    al_eq(al_at(wc, 0n), sym("ok")) &&
    al_eq(al_at(ws, 0n), sym("ok")) &&
    al_eq(al_at(wm, 0n), sym("ok"))))) {
    return "refused-dir self-test: cannot create fixtures";
  } else if (al_truthy(xalPrepareCacheDir(bad))) {
    return "refused-dir self-test: group-writable cache dir was accepted";
  } else if ((sysStat(t1) === null)) {
    return "refused-dir self-test: stale .tmp_ file deleted in a refused dir";
  } else if ((sysStat(o1) === null)) {
    return "refused-dir self-test: old-format file deleted in a refused dir";
  } else if (al_truthy(xalPrepareCacheDir(symc))) {
    return "refused-dir self-test: direct symlink cache dir was accepted";
  } else if (al_truthy(xalPrepareCacheDir(xalPathJoin(symc, "sub")))) {
    return "refused-dir self-test: child of symlink cache dir was accepted";
  } else if (al_truthy(xalPrepareCacheDir(xalPathJoin(td, "refused_ghost/../refused_sym_cache/sub")))) {
    return "refused-dir self-test: ghost/../sym_cache/sub traversal was accepted";
  } else if (al_truthy(xalPrepareCacheDir(xalPathJoin(td, "refused_ghost/../refused_sym_cache/..")))) {
    return "refused-dir self-test: ghost/../sym_cache/.. traversal was accepted";
  } else if (al_truthy(xalPrepareCacheDir(xalPathJoin(td, "refused_ghost/../refused_dang_sym/..")))) {
    return "refused-dir self-test: ghost/../dang_sym/.. dangling symlink traversal was accepted";
  } else if (al_truthy(xalPrepareCacheDir(xalPathJoin(td, "refused_ghost/../refused_dang_sym/../sub")))) {
    return "refused-dir self-test: ghost/../dang_sym/../sub dangling symlink traversal was accepted";
  } else if ((!(al_eq(pfSym, sym("bad-cache"))))) {
    return "refused-dir self-test: xal-preflight-build accepted existing 0700 dir under symlink parent";
  } else if ((!(al_eq(pfDot, sym("bad-cache"))))) {
    return "refused-dir self-test: xal-preflight-build accepted real_dir/../sym_cache/existing_sub";
  } else if ((head(rCwd) === 0n)) {
    return "refused-dir self-test: relative --cache-dir in symlinked CWD was accepted";
  } else if ((head(rCwdEx) === 0n)) {
    return "refused-dir self-test: relative existing --cache-dir in symlinked CWD was accepted";
  } else if (al_truthy(sysStat(xalPathJoin(victim, "sub")))) {
    return "refused-dir self-test: sub dir created inside symlink target";
  } else if (al_truthy(sysStat(xalPathJoin(victim, "rel_sub")))) {
    return "refused-dir self-test: rel_sub created inside symlink target via CWD";
  } else {
    return null;
  }
}

/** Self-test assertion requiring xal-output-cache-alias to reject an aliased output path with the expected diagnostic. */
/** @param {string} label @param {string} out @param {string} wantSub @caps (!fs-ro !exec !try) */
function xalStAliasExpectHit(label, out, cdir, kfile, pfile, sdir, wantSub) {
  const [hit, err] = xalOutputCacheAlias(out, cdir, kfile, pfile, sdir);
  if (al_truthy(err)) {
    return ("cache-alias self-test (" + label + "): unexpected check error: " + err);
  } else if ((hit === null)) {
    return ("cache-alias self-test (" + label + "): aliased output was accepted: " + out);
  } else if ((stringFind(hit, wantSub, 0n) < 0n)) {
    return ("cache-alias self-test (" + label + "): expected '" + wantSub + "' in: " + hit);
  } else {
    return null;
  }
}

/** Self-test assertion requiring xal-output-cache-alias to accept a valid non-aliasing output path. */
/** @param {string} label @param {string} out @caps (!fs-ro !exec !try) */
function xalStAliasExpectOk(label, out, cdir, kfile, pfile, sdir) {
  const [hit, err] = xalOutputCacheAlias(out, cdir, kfile, pfile, sdir);
  if (al_truthy(err)) {
    return ("cache-alias self-test (" + label + "): unexpected check error: " + err);
  } else if (al_truthy(hit)) {
    return ("cache-alias self-test (" + label + "): valid output rejected: " + hit);
  } else {
    return null;
  }
}

/** End-to-end CLI self-test asserting that alien-link rejects an aliased --out-elf before writing or staging. */
/** @param {string} label @param {string} exe @param {string} man @param {string} comp @param {string} cdir @param {string} out @param {string} wantSub @caps !exec */
function xalStCliAliasReject(label, exe, kf, man, comp, cdir, out, wantSub) {
  const cmd = (
    al_truthy(kf)
      ? [
        "/usr/bin/env",
        ("ALIEN_XAO_KEY_FILE=" + kf),
        exe,
        "--manifest",
        man,
        "--out-elf",
        out,
        "--compiler",
        comp,
        "--cache-dir",
        cdir
      ]
      : [exe, "--manifest", man, "--out-elf", out, "--compiler", comp, "--cache-dir", cdir]
  );
  const r = sysExec(cmd, "");
  const comb = (head(tail(r)) + nth(2n, r));
  if ((head(r) === 0n)) {
    return ("cache-alias CLI (" + label + "): accepted aliased --out-elf " + out);
  } else if ((stringFind(comb, wantSub, 0n) < 0n)) {
    return ("cache-alias CLI (" + label + "): expected '" + wantSub + "', got: " + xalTailStr(comb, 200n));
  } else {
    return null;
  }
}

/** Comprehensive self-test covering cache-dir, key-file, plan-file, staging-dir, symlink, and input aliasing guards. */
/** @param {string} td @caps (!io !fs !exec !actors !try) */
function xalStCacheAliasChecks(td) {
  const exe = head(sysArgv());
  const cdir = xalPathJoin(td, "acache");
  const cdir2 = xalPathJoin(td, "acache2");
  const cdirSym = xalPathJoin(td, "acache_sym");
  const kdir = xalPathJoin(td, "akeys");
  const kfile = xalPathJoin(kdir, "cache.key");
  const sdir = xalPathJoin(td, ".alien-xao.fake");
  const fhome = xalPathJoin(td, "fhome");
  const defkey = xalPathJoin(fhome, ".config/alien/xao-cache.key");
  const comp = xalPathJoin(td, "fake_comp");
  const src = xalPathJoin(td, "u.aln");
  const man = xalPathJoin(td, "m.manifest");
  const plan = xalPathJoin(cdir, xalPlanFileName());
  const symCdir = xalPathJoin(td, "sym_cache");
  const symPlan = xalPathJoin(td, "sym_plan");
  const symNew = xalPathJoin(td, "sym_new");
  const symKey = xalPathJoin(td, "sym_key");
  const symIn = xalPathJoin(td, "sym_in");
  const symDangIn = xalPathJoin(td, "sym_dang_in");
  const symDir = xalPathJoin(td, "sym_dir");
  const outInCache = xalPathJoin(cdirSym, "out_link");
  const setup = sysExec(
    [
      "/bin/sh",
      "-c",
      ("set -eu; umask 077; " + "mkdir -m 700 -- \"$1\" \"$2\" \"$3\" \"$4\" \"$5\" \"$6\"; " + "printf '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef' > \"$7\"; chmod 600 -- \"$7\"; " + "ln -s -- \"$1\" \"$8\"; " + "ln -s -- \"$1/_plan_v2.bin\" \"$9\"; " + "ln -s -- \"$1/nonexistent.xao2\" \"${10}\"; " + "ln -s -- \"$7\" \"${11}\"; " + "ln -s -- \"${12}\" \"${13}\"; " + "ln -s -- \"${14}/not_yet.aln\" \"${15}\"; " + "ln -s -- \"${14}\" \"${16}\"; " + "ln -s -- \"${14}/safe_out\" \"${17}\""),
      "_",
      cdir,
      cdir2,
      cdirSym,
      kdir,
      sdir,
      fhome,
      kfile,
      symCdir,
      symPlan,
      symNew,
      symKey,
      src,
      symIn,
      td,
      symDangIn,
      symDir,
      outInCache
    ],
    ""
  );
  const wc = xaTry(
    (() => {
      return bytesWriteFile("fake-compiler-bytes", comp, 448n);
    })
  );
  const ws = xaTry(
    (() => {
      return bytesWriteFile("(def xa-cli-main () 0)\n", src, 384n);
    })
  );
  const wm = xaTry(
    (() => {
      return bytesWriteFile((src + "\n"), man, 384n);
    })
  );
  if ((!((head(setup) === 0n) &&
    al_eq(al_at(wc, 0n), sym("ok")) &&
    al_eq(al_at(ws, 0n), sym("ok")) &&
    al_eq(al_at(wm, 0n), sym("ok"))))) {
    return "cache-alias self-test: cannot create fixtures";
  } else {
    return al_or(
      xalStAliasExpectHit("cache-dir", cdir, cdir, kfile, plan, sdir, "cache directory"),
      () => al_or(
        xalStAliasExpectHit("cache-dir-slash", (cdir + "/"), cdir, kfile, plan, sdir, "cache directory"),
        () => al_or(
          xalStAliasExpectHit("cache-dir-dot", xalPathJoin(cdir, "."), cdir, kfile, plan, sdir, "cache directory"),
          () => al_or(
            xalStAliasExpectHit("cache-dir-dotdot", xalPathJoin(cdir, ".."), cdir, kfile, plan, sdir, "cache directory"),
            () => al_or(
              xalStAliasExpectHit("cache-dir-sub-dotdot2", xalPathJoin(cdir, "sub/../.."), cdir, kfile, plan, sdir, "cache directory"),
              () => al_or(
                xalStAliasExpectHit("cache-dir-sym", symCdir, cdir, kfile, plan, sdir, "cache directory"),
                () => al_or(
                  xalStAliasExpectHit("key-file", kfile, cdir, kfile, plan, sdir, "cache key file"),
                  () => al_or(
                    xalStAliasExpectHit("key-sym", symKey, cdir, kfile, plan, sdir, "cache key file"),
                    () => al_or(
                      xalStAliasExpectHit("plan-missing", plan, cdir, kfile, plan, sdir, "plan file"),
                      () => al_or(
                        xalStAliasExpectHit("plan-dangling-sym", symPlan, cdir, kfile, plan, sdir, "plan file"),
                        () => al_or(
                          xalStAliasExpectHit("cache-new-file", xalPathJoin(cdir, "new.elf"), cdir, kfile, plan, sdir, "cache directory"),
                          () => al_or(
                            xalStAliasExpectHit("cache-new-sub", xalPathJoin(cdir, "sub/new.elf"), cdir, kfile, plan, sdir, "cache directory"),
                            () => al_or(
                              xalStAliasExpectHit("cache-sym-new", xalPathJoin(symCdir, "new.elf"), cdir, kfile, plan, sdir, "cache directory"),
                              () => al_or(
                                xalStAliasExpectHit("cache-dangling-sym", symNew, cdir, kfile, plan, sdir, "cache directory"),
                                () => al_or(
                                  xalStAliasExpectHit("cache-sym-pointing-out", outInCache, cdirSym, kfile, "", sdir, "cache directory"),
                                  () => al_or(
                                    xalStAliasExpectHit("cache-sym-pointing-out-slash", (outInCache + "/"), cdirSym, kfile, "", sdir, "cache directory"),
                                    () => al_or(
                                      xalStAliasExpectHit("stage-dir", sdir, cdir, kfile, plan, sdir, "staging directory"),
                                      () => al_or(
                                        xalStAliasExpectHit("stage-file", xalPathJoin(sdir, "compiler"), cdir, kfile, plan, sdir, "staging directory"),
                                        () => al_or(
                                          xalStAliasExpectHit("stage-new", xalPathJoin(sdir, "new.elf"), cdir, kfile, plan, sdir, "staging directory"),
                                          () => al_or(
                                            xalStAliasExpectOk("normal-new", xalPathJoin(td, "normal.elf"), cdir, kfile, plan, sdir),
                                            () => al_or(
                                              xalStAliasExpectOk("sibling-prefix", xalPathJoin(cdir2, "sibling.elf"), cdir, kfile, plan, sdir),
                                              () => al_or(
                                                xalStAliasExpectOk("new-parent-dir", xalPathJoin(td, "fresh_out/normal.elf"), cdir, kfile, plan, sdir),
                                                () => al_or(
                                                  (() => {
                                                    const [a1, e1] = xalOutputInputAlias(symIn, [comp, man, src]);
                                                    const [a2, e2] = xalOutputInputAlias(symDangIn, [xalPathJoin(td, "not_yet.aln")]);
                                                    const [a3, e3] = xalOutputInputAlias(xalPathJoin(symDir, "u.aln"), [comp, man, src]);
                                                    const [a4, e4] = xalOutputInputAlias(xalPathJoin(td, "brand_new.elf"), [comp, man, src]);
                                                    if ((al_truthy(e1) || (!(al_equal(a1, src))))) {
                                                      return "cache-alias self-test: symlink to input was not caught";
                                                    } else if ((al_truthy(e2) || (a2 === null))) {
                                                      return "cache-alias self-test: dangling symlink to non-existent input was not caught";
                                                    } else if ((al_truthy(e3) || (!(al_equal(a3, src))))) {
                                                      return "cache-alias self-test: symlinked-dir path to input was not caught";
                                                    } else if ((al_truthy(e4) || al_truthy(a4))) {
                                                      return "cache-alias self-test: non-existent non-aliasing output falsely flagged";
                                                    } else {
                                                      return null;
                                                    }
                                                  })(),
                                                  () => al_or(
                                                    (() => {
                                                      const lfPath = xalPathJoin(td, "line\nbreak.aln");
                                                      const [alias, err] = xalOutputInputAlias(lfPath, [comp, lfPath, src]);
                                                      if ((al_truthy(err) || (!(al_equal(alias, lfPath))))) {
                                                        return "cache-alias self-test: input with a newline was not caught";
                                                      } else {
                                                        return null;
                                                      }
                                                    })(),
                                                    () => al_or(
                                                      (() => {
                                                        const fakeComp = [comp, "ck", comp, "0123456789abcdef0123456789abcdef", "x86_64-linux", kfile, sdir];
                                                        const [_s1, b1] = xalBuildManifestPrivate(man, plan, fakeComp, cdir, cons(1n, 65536n));
                                                        const [_s2, b2] = xalBuildManifestPrivate(man, symPlan, fakeComp, cdir, cons(1n, 65536n));
                                                        const [_s3, b3] = xalBuildManifestPrivate(man, kfile, fakeComp, cdir, cons(1n, 65536n));
                                                        const [_s4, b4] = xalBuildManifestPrivate(man, xalPathJoin(sdir, "new.elf"), fakeComp, cdir, cons(1n, 65536n));
                                                        if (((b1 === null) || (stringFind(b1, "plan file", 0n) < 0n))) {
                                                          return "cache-alias private: plan file not rejected";
                                                        } else if (((b2 === null) || (stringFind(b2, "plan file", 0n) < 0n))) {
                                                          return "cache-alias private: dangling plan symlink not rejected";
                                                        } else if (((b3 === null) || (stringFind(b3, "key file", 0n) < 0n))) {
                                                          return "cache-alias private: key file not rejected";
                                                        } else if (((b4 === null) || (stringFind(b4, "staging directory", 0n) < 0n))) {
                                                          return "cache-alias private: staging path not rejected";
                                                        } else {
                                                          return null;
                                                        }
                                                      })(),
                                                      () => al_or(
                                                        xalStCliAliasReject("cli-cdir", exe, kfile, man, comp, cdir, cdir, "XAO output aliases"),
                                                        () => al_or(
                                                          xalStCliAliasReject("cli-key", exe, kfile, man, comp, cdir, kfile, "cache key file"),
                                                          () => al_or(
                                                            xalStCliAliasReject("cli-sym-key", exe, kfile, man, comp, cdir, symKey, "cache key file"),
                                                            () => al_or(
                                                              xalStCliAliasReject("cli-plan", exe, kfile, man, comp, cdir, plan, "plan file"),
                                                              () => al_or(
                                                                xalStCliAliasReject("cli-sym-plan", exe, kfile, man, comp, cdir, symPlan, "plan file"),
                                                                () => al_or(
                                                                  xalStCliAliasReject("cli-sym-new", exe, kfile, man, comp, cdir, symNew, "cache directory"),
                                                                  () => al_or(
                                                                    xalStCliAliasReject("cli-sub-in-cache", exe, kfile, man, comp, cdir, xalPathJoin(cdir, "sub/evil"), "cache directory"),
                                                                    () => al_or(
                                                                      (
                                                                        al_truthy(sysStat(xalPathJoin(cdir, "sub")))
                                                                          ? "cache-alias CLI: staging created subdirectory inside cache-dir before rejecting --out-elf"
                                                                          : null
                                                                      ),
                                                                      () => (() => {
                                                                        const rd = sysExec(
                                                                          [
                                                                            "/usr/bin/env",
                                                                            "-u",
                                                                            "ALIEN_XAO_KEY_FILE",
                                                                            "-u",
                                                                            "XDG_CONFIG_HOME",
                                                                            ("HOME=" + fhome),
                                                                            exe,
                                                                            "--manifest",
                                                                            man,
                                                                            "--out-elf",
                                                                            defkey,
                                                                            "--compiler",
                                                                            comp,
                                                                            "--cache-dir",
                                                                            cdir
                                                                          ],
                                                                          ""
                                                                        );
                                                                        const comb = (head(tail(rd)) + nth(2n, rd));
                                                                        if ((head(rd) === 0n)) {
                                                                          return "cache-alias CLI (default-key): accepted default key file as --out-elf";
                                                                        } else if ((stringFind(comb, "cache key file", 0n) < 0n)) {
                                                                          return ("cache-alias CLI (default-key): expected 'cache key file', got: " + xalTailStr(comb, 200n));
                                                                        } else if ((!(al_equal(readFile(kfile), "0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef")))) {
                                                                          return "cache-alias CLI: key file content was modified";
                                                                        } else {
                                                                          return null;
                                                                        }
                                                                      })()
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

/** Create n regular cache-entry fixtures `e<k>.bin` (mode 0600) in dir. */
/** @param {string} dir @param {bigint} k @param {bigint} n @caps (!fs !try) */
function xalStMkEntries(dir, k, n) {
  if ((k > n)) {
    return true;
  } else {
    const w = xaTry(
      (() => {
        return bytesWriteFile("x", xalPathJoin(dir, ("e" + al_str(k) + ".bin")), 384n);
      })
    );
    if (al_eq(al_at(w, 0n), sym("ok"))) {
      return xalStMkEntries(dir, al_wrap((k + 1n)), n);
    } else {
      return null;
    }
  }
}

/**
 * The single-pass cache-entry check (stat lines split once instead of popped one by one) must still vet every entry:
 * a private dir of 150 files passes, and one group-writable or hard-linked entry near the end fails it.
 */
/** @param {string} td @caps (!fs !exec !try) */
function xalStCacheEntryChecks(td) {
  const dir = xalPathJoin(td, "entries");
  const _mk = sysMkdir(dir);
  const _ch = sysExec(["/bin/chmod", "700", dir], "");
  const ok = xalStMkEntries(dir, 1n, 150n);
  const e149 = xalPathJoin(dir, "e149.bin");
  if ((!al_truthy(ok))) {
    return "cache entry self-test: cannot create fixtures";
  } else if ((xalPrepareCacheDir(dir) === null)) {
    return "cache entry self-test: 150 private entries rejected";
  } else {
    const _g = sysExec(["/bin/chmod", "660", e149], "");
    const rGw = xalPrepareCacheDir(dir);
    const _r = sysExec(["/bin/chmod", "600", e149], "");
    const _l = sysExec(["/bin/ln", "--", e149, xalPathJoin(dir, "zz-hard.bin")], "");
    const rHl = xalPrepareCacheDir(dir);
    if ((!(rGw === null))) {
      return "cache entry self-test: group-writable entry accepted";
    } else if ((!(rHl === null))) {
      return "cache entry self-test: hard-linked entry accepted";
    } else {
      return null;
    }
  }
}

/**
 * Verify an authenticated _plan_v2.bin saved under another cache directory (e.g. after moving a cache dir) misses cleanly
 * instead of raising an uncaught LispError, while keeping its foreign path untouched.
 */
/** @param {string} td @caps (!io !fs !try) */
function xalStMovedPlanCheck(td) {
  const d1 = xalPathJoin(td, "plan_src");
  const d2 = xalPathJoin(td, "plan_dst");
  const key = "0123456789abcdef0123456789abcdef0123456789abcdef";
  const mkey = xalHash16("moved-plan-manifest");
  const obj1 = xalPathJoin(d1, ("u_" + xalHash16("u") + ".xao2"));
  const pl2 = xalPathJoin(d2, xalPlanFileName());
  sysMkdir(d1);
  sysMkdir(d2);
  xalAtomicWriteAuth(key, "stub", obj1, 384n, "obj");
  xalSavePlan(key, pl2, mkey, true, [obj1]);
  const r = xaTry(
    (() => {
      return xalTryLoadPlan(key, pl2, mkey, d2);
    })
  );
  if ((!(al_eq(al_at(r, 0n), sym("ok"))))) {
    return ("moved-plan self-test: raised error instead of cache miss: " + al_str(al_at(r, 1n)));
  } else if ((!(al_at(r, 1n) === null))) {
    return "moved-plan self-test: accepted plan referencing a foreign cache directory";
  } else {
    return null;
  }
}

/** Return a fake compiler script that exits 0 after writing malformed XAO7, XIF1, macro-expansion, or prelude output to --out. */
/** @returns {string} */
function xalStBadCompScript() {
  return ("#!/bin/sh\nout=; prev=\nfor a in \"$@\"; do [ \"$prev\" = --out ] && out=$a; prev=$a; done\n" + "case \" $* \" in\n" + "  *\" xa-xao-iface \"*) printf 'XIF1\\nZ bogus\\n' > \"$out\";;\n" + "  *\" xa-xao-expand-unit\"*) printf '(def main () (* 2' > \"$out\";;\n" + "  *\" xa-xao-macro-prelude-srcs \"*) printf '(defmacro m (x)' > \"$out\";;\n" + "  *) printf XAO7 > \"$out\" && head -c 88 /dev/zero >> \"$out\";;\n" + "esac\nexit 0\n");
}

/** Test that path p and its HMAC sidecar are both absent (nothing was signed into the cache). */
/** @param {string} p @caps !fs-ro @returns {boolean} */
function xalStUnsignedP(p) {
  return (al_bool((sysStat(p) === null)) && al_bool((sysStat(xalMacPath(p)) === null)));
}

/**
 * A compiler that exits 0 but emits malformed XAO7, XIF1, macro-expansion, or prelude output must fail the job
 * without HMAC-signing it into the cache, where every later build would load it as a hit and fail.
 */
/** @param {string} td @caps (!io !fs !exec !try) */
function xalStCompilerOutputCheck(td) {
  const comp = xalPathJoin(td, "bad_out_comp.sh");
  const wc = xaTry(
    (() => {
      return bytesWriteFile(xalStBadCompScript(), comp, 448n);
    })
  );
  const key = "st-key";
  const src = xalPathJoin(td, "bad_out_u.aln");
  const srcTxt = "(def main () 0)\n";
  const ws = xaTry(
    (() => {
      return bytesWriteFile(srcTxt, src, 384n);
    })
  );
  const obj = xalPathJoin(td, ("u_" + xalHash16("bad-xao7") + ".xao2"));
  const rx = xaTry(
    (() => {
      return xalCompileOneXaoNt([comp, "--call", "xa-compile-xao-air-x64"], obj, "bad (bad.aln)", td, "u0", key, "1");
    })
  );
  const xif = xalPathJoin(td, "xif_bad.xif");
  const ri = xaTry(
    (() => {
      return xalExecIfaceJobNt([sym("iface"), comp, src, null, [td, 0n, xalHash16(srcTxt), src], xif, 0n, key], "2");
    })
  );
  const pre = xalPathJoin(td, "xmp_bad.xmp");
  const preTxt = "(defmacro twice (x) (list (quote *) 2 x))\n";
  const wp = xalAtomicWriteAuth(key, preTxt, pre, 384n, "xmp");
  const ck = "st-comp-key";
  const xme = xalPathJoin(td, "xme_bad.xme");
  const rm = xaTry(
    (() => {
      return xalExecMexpJobNt([
        sym("mexp"),
        comp,
        src,
        pre,
        [td, 0n, xalHash16(srcTxt), xalSha256Hex(srcTxt), xalSha256MultiHex([ck, "xmac2", preTxt]), ck],
        xme,
        0n,
        key
      ], "3");
    })
  );
  const rp = (() => {
    const [ptxt, perr] = xalExtractMacroPrelude([srcTxt], comp, td, "4");
    return [ptxt, perr];
  })();
  if ((!(al_eq(al_at(wc, 0n), sym("ok")) && al_eq(al_at(ws, 0n), sym("ok")) && al_truthy(wp)))) {
    return "compiler-output self-test: cannot create fixtures";
  } else if ((al_eq(al_at(rx, 0n), sym("ok")) && (al_at(rx, 1n) === null))) {
    return "compiler-output self-test: malformed compiler XAO7 was accepted into the cache";
  } else if ((al_eq(al_at(rx, 0n), sym("err")) &&
    (stringFind(al_str(al_at(rx, 1n)), "Malformed XAO7", 0n) < 0n))) {
    return ("compiler-output self-test: unexpected XAO7 error: " + al_str(al_at(rx, 1n)));
  } else if ((!(al_eq(al_at(ri, 0n), sym("ok")) &&
    stringp(al_at(ri, 1n)) &&
    (stringFind(al_at(ri, 1n), "malformed interface", 0n) >= 0n)))) {
    return ("compiler-output self-test: malformed XIF1 interface was not rejected: " + al_str(al_at(ri, 1n)));
  } else if ((!(al_eq(al_at(rm, 0n), sym("ok")) &&
    stringp(al_at(rm, 1n)) &&
    (stringFind(al_at(rm, 1n), "malformed macro expansion", 0n) >= 0n)))) {
    return ("compiler-output self-test: truncated macro expansion was not rejected: " + al_str(al_at(rm, 1n)));
  } else if ((!((al_at(rp, 0n) === null) &&
    stringp(al_at(rp, 1n)) &&
    (stringFind(al_at(rp, 1n), "malformed manifest macro prelude", 0n) >= 0n)))) {
    return "compiler-output self-test: truncated macro prelude was not rejected";
  } else if ((!(al_truthy(xalStUnsignedP(obj)) &&
    al_truthy(xalStUnsignedP(xif)) &&
    al_truthy(xalStUnsignedP(xme))))) {
    return "compiler-output self-test: malformed compiler output left a signed cache artifact";
  } else {
    return null;
  }
}

/** Orchestrate all cache identity, directory reaping, refused-dir, and output-aliasing self-tests in a temp directory. */
/** @caps (!io !fs !exec !actors !try) */
function xalStCacheChecks() {
  const e1 = xalStCacheChecks1();
  if (al_truthy(e1)) {
    return e1;
  } else {
    const [td, tdErr] = xalMktempDir("xa_xao_cachetest");
    if (al_truthy(tdErr)) {
      return tdErr;
    } else {
      const e2a = xalStCacheDirChecks(td);
      const e2c = (al_truthy(e2a) ? e2a : xalStCacheEntryChecks(td));
      const e2m = (al_truthy(e2c) ? e2c : xalStMovedPlanCheck(td));
      const e2v = (al_truthy(e2m) ? e2m : xalStCompilerOutputCheck(td));
      const e2b = (al_truthy(e2v) ? e2v : xalStRefusedDirCheck(td));
      const e2 = (al_truthy(e2b) ? e2b : xalStCacheAliasChecks(td));
      xalRmTempDir(td);
      return e2;
    }
  }
}

/** Self-test verifying AArch64 XAO1/XAO7 round-trips, arch flag bit 4, and rejection of malformed/duplicate ARCH and OOB defs. */
function xalStA64Xao6AndParse() {
  const rtTxt = bytesConcat(
    [
      "XAO1 _runtime\nARCH aarch64\nINIT NONE\n",
      "TEXT_LEN 24\n",
      "TEXT_HEX 000000940000001401000090210000910000000000000000\n",
      "TEXT_DEF _start 0\n",
      "TEXT_REL_A64_CALL26 0 xa_init_program\n",
      "TEXT_REL_A64_JUMP26 4 obj2_fn\n",
      "TEXT_REL_A64_ADR21 8 rt_cval\n",
      "TEXT_REL_A64_ABS64 16 obj2_cval\n",
      "GDATA_LEN 0\nGDATA_HEX \n",
      "CDATA_LEN 8\nCDATA_HEX 7b00000000000000\n",
      "CDATA_DEF rt_cval 0\nEND\n"
    ]
  );
  const [o1, e1] = xalParseXao1(rtTxt);
  if (al_truthy(e1)) {
    return ("a64 XAO1 parse failed: " + e1);
  } else {
    const enc = xalEncodeXao2(o1);
    const [o2, e2] = xalDecodeXao2(enc);
    if (al_truthy(e2)) {
      return ("a64 XAO7 decode failed: " + e2);
    } else if (((xalReadU32At(enc, 4n) & 16n) === 0n)) {
      return "a64 XAO7 flags bit 4 (16) not set";
    } else if ((!((al_len(o2) === 25n) && al_truthy(al_at(o2, 22n))))) {
      return "a64 XAO7 decode did not set slot 22 = t";
    } else {
      const ser = xalSerializeXao1(o2);
      if ((stringFind(ser, "ARCH aarch64\n", 0n) < 0n)) {
        return "a64 XAO1 serializer missing ARCH aarch64";
      } else if (((stringFind(ser, "TEXT_REL_A64_CALL26 0 ", 0n) < 0n) ||
        (stringFind(ser, "TEXT_REL_A64_JUMP26 4 ", 0n) < 0n) ||
        (stringFind(ser, "TEXT_REL_A64_ADR21 8 ", 0n) < 0n) ||
        (stringFind(ser, "TEXT_REL_A64_ABS64 16 ", 0n) < 0n))) {
        return "a64 XAO1 serializer missing TEXT_REL_A64_* lines";
      } else {
        const [_b1, eb1] = xalParseXao1("XAO1 o_bad_\nARCH sparc64\nTEXT_LEN 4\nTEXT_HEX 1f2003d5\nEND\n");
        const [_b2, eb2] = xalParseXao1("XAO1 o_bad_\nARCH aarch64\nTEXT_LEN 4\nTEXT_HEX 1f2003d5\nTEXT_REL_A64_CALL26 2 foo\nEND\n");
        const [_b3, eb3] = xalParseXao1("XAO1 o_bad_\nARCH aarch64\nTEXT_LEN 3\nTEXT_HEX 010203\nEND\n");
        const [_b4, eb4] = xalParseXao1("XAO1 o_dup_\nARCH aarch64\nARCH aarch64\nTEXT_LEN 4\nTEXT_HEX 1f2003d5\nEND\n");
        const [_b5, eb5] = xalParseXao1("XAO1 o_dup2_\nARCH aarch64\nARCH x86_64\nTEXT_LEN 4\nTEXT_HEX 1f2003d5\nEND\n");
        const [_b6, eb6] = xalParseXao1("XAO1 o_bad_\nINIT NONE\nTEXT_LEN 4\nTEXT_HEX c3909090\nTEXT_DEF o_bad_fn 10000\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nEND\n");
        const [_b7, eb7] = xalParseXao1("XAO1 o_bad_\nINIT NONE\nTEXT_LEN 1\nTEXT_HEX c3\nGDATA_LEN 0\nGDATA_HEX \nGDATA_DEF o_bad_g 4096\nCDATA_LEN 0\nCDATA_HEX \nEND\n");
        const [_b8, eb8] = xalParseXao1("XAO1 o_bad_\nINIT NONE\nTEXT_LEN 1\nTEXT_HEX c3\nGDATA_LEN 0\nGDATA_HEX \nGDATA_DEF o_bad_g 0\nCDATA_LEN 0\nCDATA_HEX \nEND\n");
        if ((eb1 === null)) {
          return "unknown ARCH was not rejected";
        } else if ((eb2 === null)) {
          return "unaligned TEXT_REL_A64_CALL26 was not rejected";
        } else if ((eb3 === null)) {
          return "non-4B-aligned AArch64 .text was not rejected";
        } else if (((eb4 === null) || (stringFind(eb4, "Duplicate ARCH directive in XAO1", 0n) < 0n))) {
          return "duplicate ARCH directive was not rejected";
        } else if (((eb5 === null) || (stringFind(eb5, "Duplicate ARCH directive in XAO1", 0n) < 0n))) {
          return "conflicting ARCH directive was not rejected";
        } else if ((eb6 === null)) {
          return "out-of-bounds private TEXT_DEF was not rejected";
        } else if ((eb7 === null)) {
          return "out-of-bounds private GDATA_DEF was not rejected";
        } else if ((eb8 === null)) {
          return "zero-length section GDATA_DEF was not rejected";
        } else {
          return null;
        }
      }
    }
  }
}

/** Self-test linking synthetic AArch64 objects and asserting EM_AARCH64 headers, 64 KiB alignment, and exact CALL26/JUMP26/ADR21/ABS64 encodings. */
/** @caps (!fs !exec !actors !try) */
function xalStA64LinkAndRelocs() {
  const rtTxt = bytesConcat(
    [
      "XAO1 _runtime\nARCH aarch64\nINIT NONE\n",
      "TEXT_LEN 24\n",
      "TEXT_HEX 000000940000001401000090210000910000000000000000\n",
      "TEXT_DEF _start 0\n",
      "TEXT_REL_A64_CALL26 0 xa_init_program\n",
      "TEXT_REL_A64_JUMP26 4 obj2_fn\n",
      "TEXT_REL_A64_ADR21 8 rt_cval\n",
      "TEXT_REL_A64_ABS64 16 obj2_cval\n",
      "GDATA_LEN 0\nGDATA_HEX \n",
      "CDATA_LEN 8\nCDATA_HEX 7b00000000000000\n",
      "CDATA_DEF rt_cval 0\nEND\n"
    ]
  );
  const o2Txt = bytesConcat(
    [
      "XAO1 o_a64_\nARCH aarch64\nINIT init_a64\n",
      "TEXT_LEN 20\n",
      "TEXT_HEX c0035fd60200009042000091c0035fd61f2003d5\n",
      "TEXT_DEF init_a64 0\n",
      "TEXT_DEF obj2_fn 4\n",
      "TEXT_REL_A64_ADR21 4 o_a64_local_c\n",
      "GDATA_LEN 0\nGDATA_HEX \n",
      "CDATA_LEN 16\nCDATA_HEX 4d000000000000000000000000000000\n",
      "CDATA_DEF obj2_cval 0\n",
      "CDATA_DEF o_a64_local_c 8\n",
      "CDATA_REL64 8 obj2_fn\nEND\n"
    ]
  );
  const [p1, e1] = xalParseXao1(rtTxt);
  const [p2, e2] = xalParseXao1(o2Txt);
  if ((al_truthy(e1) || al_truthy(e2))) {
    return ("a64 link parse failed: " + (al_truthy(e1) ? e1 : e2));
  } else {
    const [q1, d1] = xalDecodeXao2(xalEncodeXao2(p1));
    const [q2, d2] = xalDecodeXao2(xalEncodeXao2(p2));
    if ((al_truthy(d1) || al_truthy(d2))) {
      return ("a64 link XAO7 failed: " + (al_truthy(d1) ? d1 : d2));
    } else {
      const [td, tdErr] = xalMktempDir("xa_a64_linktest");
      if (al_truthy(tdErr)) {
        return tdErr;
      } else {
        const elfPath = xalPathJoin(td, "a64_test.elf");
        const [_stats, lerr] = xalLinkXaoObjects([q1, q2], elfPath, 65536n, 2n);
        if (al_truthy(lerr)) {
          xalRmTempDir(td);
          return ("a64 link failed: " + lerr);
        } else {
          const elf = readFile(elfPath);
          xalRmTempDir(td);
          const emach = ((xalReadU32At(elf, 16n) >> 16n) & 65535n);
          const p1Align = xalReadU64At(elf, al_wrap((64n + 48n)));
          const p2Off = xalReadU64At(elf, al_wrap((120n + 8n)));
          const p2Va = xalReadU64At(elf, al_wrap((120n + 16n)));
          const p2Align = xalReadU64At(elf, al_wrap((120n + 48n)));
          const wBl = xalReadU32At(elf, 176n);
          const wB = xalReadU32At(elf, 180n);
          const wAdrp = xalReadU32At(elf, 184n);
          const wAdd = xalReadU32At(elf, 188n);
          const vAbs64 = xalReadU64At(elf, 192n);
          const wPad1 = xalReadU32At(elf, 200n);
          const wLocAdrp = xalReadU32At(elf, 212n);
          const wLocAdd = xalReadU32At(elf, 216n);
          const wPad2 = xalReadU32At(elf, 228n);
          const wInit0 = xalReadU32At(elf, 240n);
          const wInit1 = xalReadU32At(elf, 244n);
          const wInit2 = xalReadU32At(elf, 248n);
          const wInit3 = xalReadU32At(elf, 252n);
          const wInitBl = xalReadU32At(elf, 256n);
          const wInit4 = xalReadU32At(elf, 260n);
          const wInit5 = xalReadU32At(elf, 264n);
          const wInit6 = xalReadU32At(elf, 268n);
          const vCrel64 = xalReadU64At(elf, 65552n);
          if ((!(emach === 183n))) {
            return ("a64 ELF64 e_machine expected 183, got " + al_str(emach));
          } else if ((!((p1Align === 65536n) && (p2Align === 65536n) && (p2Off === 65536n) && (p2Va === 4259840n)))) {
            return "a64 ELF64 64KiB p_align/dataoff mismatch";
          } else if ((!((wPad1 === 3573751839n) && (wPad2 === 3573751839n)))) {
            return "a64 inter-object NOP padding mismatch";
          } else if ((!(wBl === 2483027984n))) {
            return ("a64 CALL26 mismatch: " + al_str(wBl));
          } else if ((!(wB === 335544328n))) {
            return ("a64 JUMP26 mismatch: " + al_str(wB));
          } else if ((!((wAdrp === 2415919233n) && (wAdd === 2432696353n)))) {
            return "a64 external ADR21 mismatch";
          } else if ((!(vAbs64 === 4259848n))) {
            return ("a64 ABS64 mismatch: " + al_str(vAbs64));
          } else if ((!((wLocAdrp === 2415919234n) && (wLocAdd === 2432712770n)))) {
            return "a64 local ADR21 mismatch";
          } else if ((!((wInit0 === 2847898621n) &&
            (wInit1 === 2432697341n) &&
            (wInit2 === 3506455551n) &&
            (wInit3 === 2835382271n) &&
            (wInitBl === 2550136820n) &&
            (wInit4 === 2432697279n) &&
            (wInit5 === 2831252477n) &&
            (wInit6 === 3596551104n)))) {
            return "a64 xa_init_program stub mismatch";
          } else if ((!(vCrel64 === 4194516n))) {
            return "a64 CDATA_REL64 mismatch";
          } else {
            return null;
          }
        }
      }
    }
  }
}

/** Self-test verifying mixed-arch link rejection, AArch64 x16 veneer deduplication/encoding, and x86-64/aarch64 cache isolation. */
/** @caps (!fs !exec !actors !try) */
function xalStA64VeneerAndGuards() {
  const rtB = bytesConcat([bytesU32(2483027968n), bytesU32(335544320n), bytesU32(2483027968n), bytesU32(3596551104n)]);
  const qRt = xalBuildObjArch("_runtime", null, true, rtB, [cons("_start", 0n)], [cons(0n, "target_far"), cons((al_wrap((1n << 29n)) | 4n), "target_far"), cons(8n, "target_near")], "", null, "", null, "", null, null, null, true);
  const o2B = xalRepeatChunk(bytesU32(3596551104n), 20n, null);
  const qO2 = xalBuildObjArch("o_ven_", null, null, o2B, [cons("target_near", 0n), cons("target_far", 64n)], null, "", null, "", null, "", null, null, null, true);
  const qX64 = xalBuildObj("_runtime", null, true, xalBytesOf([195n]), [cons("_start", 0n)], null, "", null, "", null, "", null, null, null);
  const [_ms, merr] = xalLinkXaoObjects([qX64, qO2], "/dev/null", 0n, 1n);
  if ((!(al_equal(merr, "Cannot link mixed x86-64 and aarch64 objects")))) {
    return ("a64 mixed-arch guard mismatch: " + (al_truthy(merr) ? merr : "nil"));
  } else {
    const [td, tdErr] = xalMktempDir("xa_a64_veneer");
    if (al_truthy(tdErr)) {
      return tdErr;
    } else {
      const elfPath = xalPathJoin(td, "a64_ven.elf");
      const [_st, verr] = xalLinkXaoObjectsWithThresh([qRt, qO2], elfPath, 65536n, 1n, 64n);
      if (al_truthy(verr)) {
        xalRmTempDir(td);
        return ("a64 veneer link failed: " + verr);
      } else {
        const elf = readFile(elfPath);
        xalRmTempDir(td);
        const tva = 4194576n;
        const wFarBl = xalReadU32At(elf, 176n);
        const wFarB = xalReadU32At(elf, 180n);
        const wNearBl = xalReadU32At(elf, 184n);
        const v0 = xalReadU32At(elf, 192n);
        const v1 = xalReadU32At(elf, 196n);
        const v2 = xalReadU32At(elf, 200n);
        const v3 = xalReadU32At(elf, 204n);
        const expV0 = (3531603984n | al_wrap(((tva & 65535n) << 5n)));
        const expV1 = (4070572048n | al_wrap((((tva >> 16n) & 65535n) << 5n)));
        const expV2 = (4072669200n | al_wrap((((tva >> 32n) & 65535n) << 5n)));
        const expV3 = 3592356352n;
        const kX64 = xalCompilerCacheKey("x86_64-linux", "same");
        const kA64 = xalCompilerCacheKey("aarch64-linux", "same");
        const fakeFs = [[0n, "a.aln", 1n, 0n, xalHash16("x")]];
        const [cliA64, cliErr1] = xalParseCli(["--target", "arm64-linux"], xalDefaultCliOpts());
        const [_cliBad, cliErr2] = xalParseCli(["--target", "riscv64-linux"], xalDefaultCliOpts());
        const [_cliBe, cliErr3] = xalParseCli(["--backend", "elf"], xalDefaultCliOpts());
        const [_cliXa, cliErr4] = xalParseCli(["--target", "x86_64-linux-air"], xalDefaultCliOpts());
        if ((!(wFarBl === 2483027972n))) {
          return ("a64 veneer bl mismatch: " + al_str(wFarBl));
        } else if ((!(wFarB === 335544323n))) {
          return ("a64 veneer b mismatch: " + al_str(wFarB));
        } else if ((!(wNearBl === 2483027974n))) {
          return ("a64 near direct bl mismatch: " + al_str(wNearBl));
        } else if ((!((v0 === expV0) && (v1 === expV1) && (v2 === expV2) && (v3 === expV3)))) {
          return "a64 x16 veneer instruction words mismatch";
        } else if ((!(xalReadU64At(elf, al_wrap((64n + 32n))) === 316n))) {
          return "a64 veneer island codeend / deduplication mismatch";
        } else if (al_equal(kX64, kA64)) {
          return "cache key collided between x86_64-linux and aarch64-linux";
        } else if (al_equal(xalPlanFileNameFor("x86_64-linux"), xalPlanFileNameFor("aarch64-linux"))) {
          return "plan file name collided across targets";
        } else if (al_equal(xalSigFileNameFor("x86_64-linux"), xalSigFileNameFor("aarch64-linux"))) {
          return "sig file name collided across targets";
        } else if (al_equal(xalManifestKey(kX64, fakeFs), xalManifestKey(kA64, fakeFs))) {
          return "manifest key collided across targets";
        } else if ((al_truthy(cliErr1) || (!(al_equal(al_at(cliA64, 8n), "aarch64-linux"))))) {
          return "alien-link --target arm64-linux normalization failed";
        } else if ((cliErr2 === null)) {
          return "alien-link invalid --target was not rejected";
        } else if ((cliErr3 === null)) {
          return "alien-link --backend was not rejected";
        } else if ((cliErr4 === null)) {
          return "alien-link --target x86_64-linux-air was not rejected";
        } else {
          return null;
        }
      }
    }
  }
}

/** Self-test verifying forward AArch64 veneer island placement and rejection of invalid ADR21 templates or rd=31. */
/** @caps (!fs !exec !actors !try) */
function xalStA64FwdVeneerAndGuards() {
  const thresh = 128n;
  const f0B = bytesConcat([bytesU32(2483027968n), bytesU32(3596551104n), bytesU32(3573751839n), bytesU32(3573751839n)]);
  const qF0 = xalBuildObjArch("_runtime", null, true, f0B, [cons("_start", 0n)], [cons(0n, "target_in_obj2")], "", null, "", null, "", null, null, null, true);
  const f1B = xalRepeatChunk(bytesU32(3596551104n), 40n, null);
  const qF1 = xalBuildObjArch("o_mid_", null, null, f1B, null, null, "", null, "", null, "", null, null, null, true);
  const f2B = xalRepeatChunk(bytesU32(3596551104n), 4n, null);
  const qF2 = xalBuildObjArch("o_end_", null, null, f2B, [cons("target_in_obj2", 0n)], null, "", null, "", null, "", null, null, null, true);
  const [td, tdErr] = xalMktempDir("xa_a64_fwdven");
  if (al_truthy(tdErr)) {
    return tdErr;
  } else {
    const elfPath = xalPathJoin(td, "a64_fwd.elf");
    const [_st, ferr] = xalLinkXaoObjectsWithThresh([qF0, qF1, qF2], elfPath, 65536n, 1n, thresh);
    if (al_truthy(ferr)) {
      xalRmTempDir(td);
      return ("a64 forward veneer link failed: " + ferr);
    } else {
      const elf = readFile(elfPath);
      xalRmTempDir(td);
      const pc = 4194480n;
      const veneerVa = 4194496n;
      const obj1Va = 4194512n;
      const tva = 4194672n;
      const initEndVa = 4194704n;
      const wBl = xalReadU32At(elf, 176n);
      const v0 = xalReadU32At(elf, 192n);
      const v1 = xalReadU32At(elf, 196n);
      const v2 = xalReadU32At(elf, 200n);
      const v3 = xalReadU32At(elf, 204n);
      const expV0 = (3531603984n | al_wrap(((tva & 65535n) << 5n)));
      const expV1 = (4070572048n | al_wrap((((tva >> 16n) & 65535n) << 5n)));
      const expV2 = (4072669200n | al_wrap((((tva >> 32n) & 65535n) << 5n)));
      const expV3 = 3592356352n;
      const badNopTxt = bytesConcat(
        [
          "XAO1 _runtime\nARCH aarch64\nINIT NONE\n",
          "TEXT_LEN 8\nTEXT_HEX 1f2003d51f2003d5\n",
          "TEXT_DEF _start 0\nTEXT_REL_A64_ADR21 0 rt_c\n",
          "GDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 8\nCDATA_HEX 0100000000000000\n",
          "CDATA_DEF rt_c 0\nEND\n"
        ]
      );
      const badXzrTxt = bytesConcat(
        [
          "XAO1 _runtime\nARCH aarch64\nINIT NONE\n",
          "TEXT_LEN 8\nTEXT_HEX 1f000090ff030091\n",
          "TEXT_DEF _start 0\nTEXT_REL_A64_ADR21 0 rt_c\n",
          "GDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 8\nCDATA_HEX 0100000000000000\n",
          "CDATA_DEF rt_c 0\nEND\n"
        ]
      );
      const rtagBad = xaTry(
        (() => {
          return xalA64RelTag(4n);
        })
      );
      const [onop, _e1] = xalParseXao1(badNopTxt);
      const [oxzr, _e2] = xalParseXao1(badXzrTxt);
      const [_sn, errNop] = xalLinkXaoObjects([onop], "/dev/null", 65536n, 1n);
      const [_sx, errXzr] = xalLinkXaoObjects([oxzr], "/dev/null", 65536n, 1n);
      if (((al_wrap((tva - pc)) < thresh) || (al_wrap((initEndVa - pc)) <= thresh))) {
        return "a64 forward veneer test geometry invalid";
      } else if (((veneerVa >= obj1Va) || (al_wrap((veneerVa - pc)) >= thresh))) {
        return "a64 forward veneer placement invalid";
      } else if ((!(wBl === 2483027972n))) {
        return ("a64 forward veneer bl mismatch: " + al_str(wBl));
      } else if ((!((v0 === expV0) && (v1 === expV1) && (v2 === expV2) && (v3 === expV3)))) {
        return "a64 forward veneer x16 words mismatch";
      } else if (((errNop === null) || (stringFind(errNop, "invalid AArch64 ADR21 template or rd=31", 0n) < 0n))) {
        return "a64 ADR21 NOP;NOP template was not rejected";
      } else if (((errXzr === null) || (stringFind(errXzr, "invalid AArch64 ADR21 template or rd=31", 0n) < 0n))) {
        return "a64 ADR21 rd=31 (XZR/SP) was not rejected";
      } else if ((!(al_equal(xalNormTarget("arm64-linux"), "aarch64-linux") &&
        al_equal(xalNormTarget("x86-64-linux"), "x86_64-linux") &&
        (xalNormTarget("riscv64-linux") === null)))) {
        return "xal-norm-target failed";
      } else if ((!(al_eq(al_at(rtagBad, 0n), sym("err"))))) {
        return "xal-a64-rel-tag accepted invalid kind 4";
      } else {
        return null;
      }
    }
  }
}

/** Self-test verifying xa_init_* -> rt_freeze_const_globals -> xa_top_* startup ordering on x86-64 and AArch64. */
function xalStInitFreezeTopOrder() {
  const xRt = xalBuildObj("_runtime", null, true, xalBytesOf([195n, 195n]), [cons("_start", 0n), cons("rt_freeze_const_globals", 1n)], null, "", null, "", null, "", null, null, null);
  const xU1 = xalBuildObj("u1", "xa_init_u1", null, xalBytesOf([195n]), [cons("xa_init_u1", 0n)], null, "", null, "", null, "", null, null, null);
  const xU2 = xalBuildObj("u2", "xa_init_u2", null, xalBytesOf([195n, 195n]), [cons("xa_init_u2", 0n), cons("xa_top_u2", 1n)], null, "", null, "", null, "", null, null, null);
  const xU3 = xalBuildObj("u3", "xa_init_u3", null, xalBytesOf([195n, 195n]), [cons("xa_init_u3", 0n), cons("xa_top_u3", 1n)], null, "", null, "", null, "", null, null, null);
  const aRet = bytesU32(3596551104n);
  const aRet2 = bytesConcat([aRet, aRet]);
  const aRt = xalBuildObjArch("_runtime", null, true, aRet2, [cons("_start", 0n), cons("rt_freeze_const_globals", 4n)], null, "", null, "", null, "", null, null, null, true);
  const aU1 = xalBuildObjArch("u1", "xa_init_u1", null, aRet, [cons("xa_init_u1", 0n)], null, "", null, "", null, "", null, null, null, true);
  const aU2 = xalBuildObjArch("u2", "xa_init_u2", null, aRet2, [cons("xa_init_u2", 0n), cons("xa_top_u2", 4n)], null, "", null, "", null, "", null, null, null, true);
  const aU3 = xalBuildObjArch("u3", "xa_init_u3", null, aRet2, [cons("xa_init_u3", 0n), cons("xa_top_u3", 4n)], null, "", null, "", null, "", null, null, null, true);
  const expFull = ["xa_init_u1", "xa_init_u2", "xa_init_u3", "rt_freeze_const_globals", "xa_top_u2", "xa_top_u3"];
  const expNotop = ["xa_init_u1"];
  const expNofreeze = ["xa_init_u2", "xa_top_u2"];
  const tx1 = xalP1LayoutText(xalIdxList([xRt, xU1, xU2, xU3], 0n, null), null, 134217728n);
  const tx2 = xalP1LayoutText(xalIdxList([xRt, xU1], 0n, null), null, 134217728n);
  const tx3 = xalP1LayoutText(xalIdxList([xU2], 0n, null), null, 134217728n);
  const ta1 = xalP1LayoutText(xalIdxList([aRt, aU1, aU2, aU3], 0n, null), true, 134217728n);
  const ta2 = xalP1LayoutText(xalIdxList([aRt, aU1], 0n, null), true, 134217728n);
  const ta3 = xalP1LayoutText(xalIdxList([aU2], 0n, null), true, 134217728n);
  if ((al_truthy(al_at(tx1, 12n)) || (!(al_equal(al_at(tx1, 1n), expFull))))) {
    return "x64 init/freeze/top ordering mismatch";
  } else if ((al_truthy(al_at(tx2, 12n)) || (!(al_equal(al_at(tx2, 1n), expNotop))))) {
    return "x64 no-top init list mismatch";
  } else if ((al_truthy(al_at(tx3, 12n)) || (!(al_equal(al_at(tx3, 1n), expNofreeze))))) {
    return "x64 no-freeze init/top list mismatch";
  } else if ((al_truthy(al_at(ta1, 12n)) || (!(al_equal(al_at(ta1, 1n), expFull))))) {
    return "a64 init/freeze/top ordering mismatch";
  } else if ((al_truthy(al_at(ta2, 12n)) || (!(al_equal(al_at(ta2, 1n), expNotop))))) {
    return "a64 no-top init list mismatch";
  } else if ((al_truthy(al_at(ta3, 12n)) || (!(al_equal(al_at(ta3, 1n), expNofreeze))))) {
    return "a64 no-freeze init/top list mismatch";
  } else {
    return null;
  }
}

/** Verify a linked ELF64's xa_exports_table + BTBL + barrier layout at file offset exp-off for one architecture. */
/** @param {string} elf @param {bigint} expOff @param {bigint} cva @param {bigint} rtVa @param {bigint} objBarVa @param {string} tag */
function xalStCheckBtblElf(elf, expOff, cva, rtVa, objBarVa, tag) {
  const e0Cstr = xalReadU64At(elf, expOff);
  const e0Clo = xalReadU64At(elf, al_wrap((expOff + 8n)));
  const e0Ar = xalReadU64At(elf, al_wrap((expOff + 16n)));
  const t0Q0 = xalReadU64At(elf, al_wrap((expOff + 24n)));
  const t0Q1 = xalReadU64At(elf, al_wrap((expOff + 32n)));
  const t0Q2 = xalReadU64At(elf, al_wrap((expOff + 40n)));
  const b0Q0 = xalReadU64At(elf, al_wrap((expOff + 48n)));
  const b0Q1 = xalReadU64At(elf, al_wrap((expOff + 56n)));
  const b0Q2 = xalReadU64At(elf, al_wrap((expOff + 64n)));
  const b1Cstr = xalReadU64At(elf, al_wrap((expOff + 72n)));
  const b1Clo = xalReadU64At(elf, al_wrap((expOff + 80n)));
  const b2Cstr = xalReadU64At(elf, al_wrap((expOff + 96n)));
  const b2Clo = xalReadU64At(elf, al_wrap((expOff + 104n)));
  const b3Cstr = xalReadU64At(elf, al_wrap((expOff + 120n)));
  const b3Clo = xalReadU64At(elf, al_wrap((expOff + 128n)));
  const b4Q0 = xalReadU64At(elf, al_wrap((expOff + 144n)));
  const b4Q1 = xalReadU64At(elf, al_wrap((expOff + 152n)));
  const b4Q2 = xalReadU64At(elf, al_wrap((expOff + 160n)));
  const endQ0 = xalReadU64At(elf, al_wrap((expOff + 168n)));
  const endQ1 = xalReadU64At(elf, al_wrap((expOff + 176n)));
  const endQ2 = xalReadU64At(elf, al_wrap((expOff + 184n)));
  if ((!((e0Cstr === al_wrap((cva + 72n))) && (e0Clo === cva) && (e0Ar === 1n)))) {
    return (tag + ": public export entry mismatch");
  } else if ((!((t0Q0 === 0n) && (t0Q1 === 1112817986n) && (t0Q2 === 0n)))) {
    return (tag + ": BTBL sentinel terminator mismatch");
  } else if ((!((b0Q0 === 1n) && (b0Q1 === 0n) && (b0Q2 === rtVa)))) {
    return (tag + ": runtime barrier entry mismatch");
  } else if ((!((b1Cstr === al_wrap((cva + 72n))) && (b1Clo === cva)))) {
    return (tag + ": BTBL public entry mismatch");
  } else if ((!((b2Cstr === al_wrap((cva + 80n))) && (b2Clo === al_wrap((cva + 24n)))))) {
    return (tag + ": BTBL private def- entry mismatch");
  } else if ((!((b3Cstr === al_wrap((cva + 80n))) && (b3Clo === al_wrap((cva + 48n)))))) {
    return (tag + ": BTBL lifted-lambda entry mismatch");
  } else if ((!((b4Q0 === 1n) && (b4Q1 === 0n) && (b4Q2 === objBarVa)))) {
    return (tag + ": object non-user barrier entry mismatch");
  } else if ((!((endQ0 === 0n) && (endQ1 === 0n) && (endQ2 === 0n)))) {
    return (tag + ": BTBL trailing zero terminator mismatch");
  } else {
    return null;
  }
}

/** Verify M1/M2 short-closure (< 16B) guards across XAO1 parse, lazy xclo:* link, binary XAO7 EXPORT, and valid slow BTBL. */
/** @param {readonly unknown[]} rx1 @caps (!fs !exec !actors !try) */
function xalStBtblShortCloGuards(rx1) {
  const [_s1, es1] = xalParseXao1("XAO1 o_l_\nINIT NONE\nTEXT_LEN 4\nTEXT_HEX c3c3c3c3\nTEXT_DEF xfn:f 0\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 8\nCDATA_HEX 6600000000000000\nCDATA_DEF xclo:f 0\nCDATA_DEF o_l_xen_1 0\nEXPORT f xclo:f o_l_xen_1 0\nEND\n");
  const [_s2, es2] = xalParseXao1("XAO1 o_l_\nINIT NONE\nTEXT_LEN 4\nTEXT_HEX c3c3c3c3\nTEXT_DEF xfn:f 0\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 8\nCDATA_HEX 6600000000000000\nCDATA_DEF xclo:f 0\nCDATA_DEF o_l_xen_1 0\nBTBL xclo:f o_l_xen_1\nEND\n");
  const [_s3, es3] = xalParseXao1("XAO1 o_g_\nINIT NONE\nTEXT_LEN 4\nTEXT_HEX c3c3c3c3\nTEXT_DEF xfn:g 0\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 8\nCDATA_HEX 6700000000000000\nCDATA_DEF glob_clo 0\nCDATA_DEF glob_str 0\nBTBL glob_clo glob_str\nEND\n");
  const [oaShort, eoaS] = xalParseXao1("XAO1 o_a_\nINIT NONE\nTEXT_LEN 4\nTEXT_HEX c3c3c3c3\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 8\nCDATA_HEX 0000000000000000\nCDATA_DEF xclo:short_f 0\nEND\n");
  const [obShort, eobS] = xalParseXao1("XAO1 o_b_\nINIT NONE\nTEXT_LEN 4\nTEXT_HEX c3c3c3c3\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 8\nCDATA_HEX 6600000000000000\nCDATA_DEF o_b_xen_1 0\nBTBL xclo:short_f o_b_xen_1\nEND\n");
  const [oaOk, eoaOk] = xalParseXao1("XAO1 o_a_\nINIT NONE\nTEXT_LEN 4\nTEXT_HEX c3c3c3c3\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 24\nCDATA_HEX 000000000000000000000000000000000000000000000000\nCDATA_DEF xclo:ext_f 0\nEND\n");
  const [obOk, eobOk] = xalParseXao1("XAO1 o_b_\nINIT NONE\nTEXT_LEN 4\nTEXT_HEX c3c3c3c3\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 8\nCDATA_HEX 6600000000000000\nCDATA_DEF o_b_xen_1 0\nBTBL xclo:ext_f o_b_xen_1\nEND\n");
  if ((es1 === null)) {
    return "short local EXPORT closure (< 16B) was not rejected at parse time";
  } else if ((es2 === null)) {
    return "short local BTBL xclo closure (< 16B) was not rejected at parse time";
  } else if ((es3 === null)) {
    return "short local BTBL global closure (< 16B) was not rejected at parse time";
  } else if ((al_truthy(eoaS) || al_truthy(eobS) || al_truthy(eoaOk) || al_truthy(eobOk))) {
    return ("cross-object BTBL fixture parse failed: " + (al_truthy(eoaS) ? eoaS : (al_truthy(eobS) ? eobS : (al_truthy(eoaOk) ? eoaOk : eobOk))));
  } else {
    const xshortRes = xaTry(
      (() => {
        return xalLinkXaoObjects([rx1, oaShort, obShort], "/dev/null", 65536n, 1n);
      })
    );
    const badExpBin = bytesConcat([bytesU32(1n), "f", bytesU32(16n), bytesU32(0n), bytesU32(0n)]);
    const okBtBin = bytesConcat([bytesU32(0n), bytesU32(0n)]);
    const obBinBase = mapPut(mapPut(mapPut(xalBuildObjFull("o_x_", null, null, xalBytesOf([195n]), null, null, "", null, "", null, xalZeros(24n), null, null, null, null, null, null), 14n, badExpBin), 23n, okBtBin), 24n, 1n);
    const binExpRes = xaTry(
      (() => {
        return xalLinkXaoObjects([rx1, obBinBase], "/dev/null", 65536n, 1n);
      })
    );
    if ((!(al_eq(al_at(xshortRes, 0n), sym("err"))))) {
      return "cross-object 8B lazy xclo:* BTBL target was not rejected at link time";
    } else if ((!(al_eq(al_at(binExpRes, 0n), sym("err"))))) {
      return "binary XAO7 8B local EXPORT closure alongside BTBL was not rejected at link time";
    } else {
      const [td, tdErr] = xalMktempDir("xa_btbl_slow");
      if (al_truthy(tdErr)) {
        return tdErr;
      } else {
        const elfP = xalPathJoin(td, "slow_bt.elf");
        const [_st, slErr] = xalLinkXaoObjects([rx1, oaOk, obOk], elfP, 65536n, 1n);
        xalRmTempDir(td);
        if (al_truthy(slErr)) {
          return ("valid cross-object lazy xclo:* BTBL slow link failed: " + slErr);
        } else {
          return null;
        }
      }
    }
  }
}

/** Self-test verifying XAO7 BTBL + USER_TEXT_END round-trips, stale XAO6 rejection, and x86-64/AArch64 ELF64 BTBL layouts. */
/** @caps (!fs !exec !actors !try) */
function xalStBtblAndXao7() {
  const cdataHex = xalHexEncode(bytesConcat([xalZeros(72n), "pub", xalZeros(5n), "prv", xalZeros(5n)]));
  const rtX64Txt = "XAO1 _runtime\nINIT NONE\nTEXT_LEN 1\nTEXT_HEX c3\nTEXT_DEF _start 0\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nUSER_TEXT_END 0\nEND\n";
  const oX64Txt = bytesConcat(
    [
      "XAO1 o_bt_\nINIT init_bt\nTEXT_LEN 16\nTEXT_HEX c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3\n",
      "TEXT_DEF xfn:pub 0\nTEXT_DEF o_bt_xfn:prv 4\nTEXT_DEF o_bt_xlam_0 8\nTEXT_DEF init_bt 12\n",
      "GDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 88\nCDATA_HEX ",
      cdataHex,
      "\n",
      "CDATA_DEF xclo:pub 0\nCDATA_DEF o_bt_xclo:prv 24\nCDATA_DEF o_bt_xclo_lam_f2_0 48\n",
      "CDATA_DEF o_bt_xen_1 72\nCDATA_DEF o_bt_xen_2 80\n",
      "EXPORT pub xclo:pub o_bt_xen_1 1\n",
      "BTBL xclo:pub o_bt_xen_1\nBTBL o_bt_xclo:prv o_bt_xen_2\nBTBL o_bt_xclo_lam_f2_0 o_bt_xen_2\n",
      "USER_TEXT_END 12\nEND\n"
    ]
  );
  const rtA64Txt = "XAO1 _runtime\nARCH aarch64\nINIT NONE\nTEXT_LEN 4\nTEXT_HEX c0035fd6\nTEXT_DEF _start 0\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nUSER_TEXT_END 0\nEND\n";
  const oA64Txt = bytesConcat(
    [
      "XAO1 o_bt_\nARCH aarch64\nINIT init_bt\nTEXT_LEN 16\nTEXT_HEX c0035fd6c0035fd6c0035fd6c0035fd6\n",
      "TEXT_DEF xfn:pub 0\nTEXT_DEF o_bt_xfn:prv 4\nTEXT_DEF o_bt_xfn_lam_0 8\nTEXT_DEF init_bt 12\n",
      "GDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 88\nCDATA_HEX ",
      cdataHex,
      "\n",
      "CDATA_DEF xclo:pub 0\nCDATA_DEF o_bt_xclo:prv 24\nCDATA_DEF o_bt_xclo_lam_f2_0 48\n",
      "CDATA_DEF o_bt_xen_1 72\nCDATA_DEF o_bt_xen_2 80\n",
      "EXPORT pub xclo:pub o_bt_xen_1 1\n",
      "BTBL xclo:pub o_bt_xen_1\nBTBL o_bt_xclo:prv o_bt_xen_2\nBTBL o_bt_xclo_lam_f2_0 o_bt_xen_2\n",
      "USER_TEXT_END 12\nEND\n"
    ]
  );
  const staleXao6 = bytesConcat(["XAO6", xalZeros(88n)]);
  const decStale = xaTry(
    (() => {
      return xalDecodeXao2(staleXao6);
    })
  );
  const truncBt = bytesConcat(["XAO7", xalZeros(80n), bytesU32(4n), bytesU32(4294967295n), bytesU32(0n)]);
  const decTruncBt = xaTry(
    (() => {
      return xalDecodeXao2(truncBt);
    })
  );
  if ((!(al_eq(al_at(decStale, 0n), sym("err"))))) {
    return "stale XAO6 magic was not rejected by XAO7 decoder";
  } else if ((!(al_eq(al_at(decTruncBt, 0n), sym("err"))))) {
    return "truncated XAO7 btbl section was not rejected by decoder";
  } else {
    const [_bad1, eb1] = xalParseXao1("XAO1 o_b_\nTEXT_LEN 4\nTEXT_HEX c3c3c3c3\nUSER_TEXT_END 1\nUSER_TEXT_END 2\nEND\n");
    const [_bad2, eb2] = xalParseXao1("XAO1 o_b_\nTEXT_LEN 4\nTEXT_HEX c3c3c3c3\nUSER_TEXT_END 8\nEND\n");
    const [_bad3, eb3] = xalParseXao1("XAO1 o_b_\nARCH aarch64\nTEXT_LEN 4\nTEXT_HEX c0035fd6\nUSER_TEXT_END 2\nEND\n");
    const [_bad4, eb4] = xalParseXao1("XAO1 o_b_\nTEXT_LEN 1\nTEXT_HEX c3\nCDATA_LEN 8\nCDATA_HEX 0000000000000000\nBTBL @cdata+999 @cdata+0\nEND\n");
    const [_bad5, eb5] = xalParseXao1("XAO1 o_b_\nTEXT_LEN 1\nTEXT_HEX c3\nCDATA_LEN 8\nCDATA_HEX 0000000000000000\nEXPORT f @cdata+4 @cdata+0 0\nEND\n");
    if ((eb1 === null)) {
      return "duplicate USER_TEXT_END was not rejected";
    } else if ((eb2 === null)) {
      return "out-of-bounds USER_TEXT_END was not rejected";
    } else if ((eb3 === null)) {
      return "unaligned AArch64 USER_TEXT_END was not rejected";
    } else if ((eb4 === null)) {
      return "out-of-bounds BTBL @cdata offset was not rejected";
    } else if (((eb5 === null) || (stringFind(eb5, "EXPORT @cdata offset out of range", 0n) < 0n))) {
      return "out-of-bounds EXPORT @cdata offset was not rejected";
    } else {
      const [rx1, er1] = xalParseXao1(rtX64Txt);
      const [ox1, eo1] = xalParseXao1(oX64Txt);
      const [ra1, era1] = xalParseXao1(rtA64Txt);
      const [oa1, eoa1] = xalParseXao1(oA64Txt);
      if ((al_truthy(er1) || al_truthy(eo1) || al_truthy(era1) || al_truthy(eoa1))) {
        return ("btbl XAO1 parse failed: " + (al_truthy(er1) ? er1 : (al_truthy(eo1) ? eo1 : (al_truthy(era1) ? era1 : eoa1))));
      } else {
        const gerr = xalStBtblShortCloGuards(rx1);
        if (al_truthy(gerr)) {
          return gerr;
        } else {
          const ex1 = xalEncodeXao2(ox1);
          const ea1 = xalEncodeXao2(oa1);
          const [dx1, edx1] = xalDecodeXao2(ex1);
          const [da1, eda1] = xalDecodeXao2(ea1);
          if ((al_truthy(edx1) || al_truthy(eda1))) {
            return ("btbl XAO7 decode failed: " + (al_truthy(edx1) ? edx1 : eda1));
          } else if (((!(al_truthy(stringEqAt(ex1, 0n, "XAO7")))) || (!(al_truthy(stringEqAt(ea1, 0n, "XAO7")))))) {
            return "XAO7 magic missing from encoded object";
          } else if (((!(al_len(dx1) === 25n)) || (!(al_at(dx1, 24n) === 12n)) || (al_len(al_at(dx1, 23n)) === 0n))) {
            return "x86-64 XAO7 BTBL/USER_TEXT_END decode mismatch";
          } else if (((!(al_len(da1) === 25n)) || (!(al_at(da1, 24n) === 12n)) || (al_len(al_at(da1, 23n)) === 0n))) {
            return "a64 XAO7 BTBL/USER_TEXT_END decode mismatch";
          } else {
            const sx1 = xalSerializeXao1(dx1);
            const sa1 = xalSerializeXao1(da1);
            if (((stringFind(sx1, "BTBL @cdata+24 @cdata+80\n", 0n) < 0n) ||
              (stringFind(sx1, "USER_TEXT_END 12\n", 0n) < 0n) ||
              (stringFind(sa1, "BTBL @cdata+48 @cdata+80\n", 0n) < 0n) ||
              (stringFind(sa1, "USER_TEXT_END 12\n", 0n) < 0n))) {
              return "XAO1 serializer missing BTBL or USER_TEXT_END lines";
            } else {
              const [rx2, _er2] = xalParseXao1(xalSerializeXao1(rx1));
              const [ox2, eo2] = xalParseXao1(sx1);
              const [ra2, _era2] = xalParseXao1(xalSerializeXao1(ra1));
              const [oa2, eoa2] = xalParseXao1(sa1);
              if ((al_truthy(eo2) || al_truthy(eoa2))) {
                return ("btbl XAO1 round-trip parse failed: " + (al_truthy(eo2) ? eo2 : eoa2));
              } else {
                const [td, tdErr] = xalMktempDir("xa_btbl_test");
                if (al_truthy(tdErr)) {
                  return tdErr;
                } else {
                  const elfX64 = xalPathJoin(td, "bt_x64.elf");
                  const elfA64 = xalPathJoin(td, "bt_a64.elf");
                  const [_s1, l1] = xalLinkXaoObjects([rx2, ox2], elfX64, 65536n, 1n);
                  const [_s2, l2] = xalLinkXaoObjects([ra2, oa2], elfA64, 65536n, 1n);
                  if ((al_truthy(l1) || al_truthy(l2))) {
                    xalRmTempDir(td);
                    return ("btbl link failed: " + (al_truthy(l1) ? l1 : l2));
                  } else {
                    const bx = readFile(elfX64);
                    const ba = readFile(elfA64);
                    xalRmTempDir(td);
                    const cx = xalStCheckBtblElf(bx, 4184n, 4198400n, 4194480n, 4194508n, "x86-64 btbl");
                    if (al_truthy(cx)) {
                      return cx;
                    } else {
                      return xalStCheckBtblElf(ba, 65624n, 4259840n, 4194480n, 4194508n, "a64 btbl");
                    }
                  }
                }
              }
            }
          }
        }
      }
    }
  }
}

/** A nonzero .text slice bias must not change branch PCs or local target bases on either architecture. */
function xalStRelocSliceBias() {
  const tb = xalZeros(16n);
  const base = 4194304n;
  const bvas = [base, 0n, 0n, 0n];
  const vas = bytesU64(al_wrap((base + 32n)));
  const tr = bytesConcat([bytesU32(0n), bytesU32(0n), bytesU32(8n), bytesU32(2147483648n)]);
  const x64 = xalPatchJobText(tb, tr, 0n, 16n, 0n, bvas, vas, null, "bias");
  const a64Cfg = [null, 134217728n];
  const a64 = xalPatchJobText(tb, tr, 0n, 16n, 0n, bvas, vas, a64Cfg, "bias");
  const xb = xalPatchJobText(al_sub(tb, 8n, 16n), al_sub(tr, 8n, 16n), 0n, 8n, 8n, bvas, vas, null, "bias");
  const ab = xalPatchJobText(al_sub(tb, 8n, 16n), al_sub(tr, 8n, 16n), 0n, 8n, 8n, bvas, vas, a64Cfg, "bias");
  const xo = xalPatchJobText(al_sub(tb, 8n, 16n), al_sub(tr, 0n, 8n), 0n, 8n, 8n, bvas, vas, null, "bias");
  const ao = xalPatchJobText(al_sub(tb, 8n, 16n), al_sub(tr, 0n, 8n), 0n, 8n, 8n, bvas, vas, a64Cfg, "bias");
  if ((al_truthy(al_at(x64, 1n)) ||
    al_truthy(al_at(a64, 1n)) ||
    al_truthy(al_at(xb, 1n)) ||
    al_truthy(al_at(ab, 1n)))) {
    return "Relocation slice patch failed";
  } else if ((!(al_equal(al_at(xb, 0n), al_sub((al_at(x64, 0n)), 8n, 16n))))) {
    return "x86-64 relocation slice changed PC displacement";
  } else if ((!(al_equal(al_at(ab, 0n), al_sub((al_at(a64, 0n)), 8n, 16n))))) {
    return "AArch64 relocation slice changed PC displacement";
  } else if ((!(al_truthy(al_at(xo, 1n)) && al_truthy(al_at(ao, 1n))))) {
    return "Relocation before the slice was not rejected";
  } else {
    return null;
  }
}

/** Check local BTBL boundary offsets and both orders of mixed local/external fields. */
function xalStBtblFraming() {
  const clo = bytesU32(0n);
  const name = bytesU32(15n);
  const ext = (bytesU32(4294967295n) + bytesU32(1n) + "n");
  const local = (clo + name);
  const extFirst = (ext + name + local);
  const extLast = (local + clo + ext);
  if ((!(al_truthy(xalValidateBtblBin(local, 0n, 8n, 16n))))) {
    return "Local BTBL boundary offsets were rejected";
  } else if ((al_truthy(xalValidateBtblBin(local, 0n, 8n, 15n)) ||
    al_truthy(xalValidateBtblBin((clo + bytesU32(16n)), 0n, 8n, 16n)) ||
    al_truthy(xalValidateBtblBin(local, 0n, 7n, 16n)))) {
    return "Invalid local BTBL framing or offset was accepted";
  } else if ((!(al_truthy(xalValidateBtblBin(extFirst, 0n, al_len(extFirst), 16n)) &&
    al_truthy(xalValidateBtblBin(extLast, 0n, al_len(extLast), 16n))))) {
    return "Mixed local/external BTBL framing was rejected";
  } else if (al_truthy(xalValidateBtblBin(extLast, 0n, al_wrap((al_len(extLast) - 1n)), 16n))) {
    return "Truncated external BTBL field was accepted";
  } else {
    return null;
  }
}

/** Run all AArch64, init-freeze-top, and XAO7/BTBL linker self-test suites in sequence. */
/** @caps (!fs !exec !actors !try) */
function xalStA64Tests() {
  const e0 = al_or(xalStRelocSliceBias(), () => al_or(xalStBtblFraming(), () => xalStInitFreezeTopOrder()));
  const e1 = (al_truthy(e0) ? e0 : xalStA64Xao6AndParse());
  const e2 = (al_truthy(e1) ? e1 : xalStA64LinkAndRelocs());
  const e3 = (al_truthy(e2) ? e2 : xalStA64VeneerAndGuards());
  const e4 = (al_truthy(e3) ? e3 : xalStA64FwdVeneerAndGuards());
  if (al_truthy(e4)) {
    return e4;
  } else {
    return xalStBtblAndXao7();
  }
}

/** Write fixture units and return a manifest in source order. */
/** @param {string} td @param {XalStrList} sources @param {bigint} i @param {XalStrList} paths @caps (!io !fs) @returns {XalStrList} */
function xalStXifWriteUnits(td, sources, i, paths) {
  if ((sources === null)) {
    return reverse(paths);
  } else {
    const path = xalPathJoin(td, ("unit-" + al_str(i) + ".aln"));
    const _w = bytesWriteFile(head(sources), path, 384n);
    return xalStXifWriteUnits(td, tail(sources), al_wrap((i + 1n)), cons((path + "\n"), paths));
  }
}

/**
 * Run one manifest through each target and check the value `main` prints or the specific build error. An
 * aarch64-linux binary runs under `qemu`; with `qemu` "" it is only built (the caller reports the run as [SKIP]).
 */
/** @param {string} td @param {string} comp @param {string} man @param {XalStrList} targets @param {string} want @param {boolean} bad @param {string} qemu @caps (!io !fs !exec !actors !try) */
function xalStXifBackends(td, comp, man, targets, want, bad, qemu) {
  if ((targets === null)) {
    return null;
  } else {
    const target = head(targets);
    const a64 = al_equal(target, "aarch64-linux");
    const out = xalPathJoin(td, (target + ".elf"));
    const cache = xalPathJoin(td, ("cache-" + target));
    const [_stats, err] = xalBuildManifestTarget(man, out, comp, cache, cons(0n, 180224n), target);
    const problem = (al_truthy(bad) ? (
      (al_truthy(err) && (stringFind(err, want, 0n) >= 0n))
        ? null
        : ("expected " + want + ", got " + (al_truthy(err) ? err : "success"))
    ) : (al_truthy(err) ? err : ((al_truthy(a64) && al_equal(qemu, "")) ? null : (() => {
      const r = sysExec((al_truthy(a64) ? [qemu, out, "--call", "main"] : [out, "--call", "main"]), "");
      if (((head(r) === 0n) && al_equal(head(tail(r)), (want + "\n")))) {
        return null;
      } else {
        return ("expected " + want + ", got " + head(tail(r)) + nth(2n, r));
      }
    })())));
    if (al_truthy(problem)) {
      return (target + ": " + problem);
    } else {
      return xalStXifBackends(td, comp, man, tail(targets), want, bad, qemu);
    }
  }
}

/** Exercise the real XIF1/XAO7 stages in an isolated manifest and cache on `targets` (AArch64 runs under `qemu`). */
/** @param {string} comp @param {string} label @param {XalStrList} sources @param {string} want @param {boolean} bad @param {XalStrList} targets @param {string} qemu @caps (!io !fs !exec !actors !try) */
function xalStXifBuildOn(comp, label, sources, want, bad, targets, qemu) {
  const [td, tempErr] = xalMktempDir("xa_xif_test");
  if (al_truthy(tempErr)) {
    return tempErr;
  } else {
    const man = xalPathJoin(td, "test.manifest");
    const paths = xalStXifWriteUnits(td, sources, 0n, null);
    const _w = bytesWriteFile(bytesConcat(paths), man, 384n);
    const problem = xalStXifBackends(td, comp, man, targets, want, bad, qemu);
    xalRmTempDir(td);
    if (al_truthy(problem)) {
      return (label + ": " + problem);
    } else {
      return null;
    }
  }
}

/** Exercise the real XIF1/XAO7 stages in an isolated manifest and cache on x86-64 AIR. */
/** @param {string} comp @param {string} label @param {XalStrList} sources @param {string} want @param {boolean} bad @caps (!io !fs !exec !actors !try) */
function xalStXifBuild(comp, label, sources, want, bad) {
  return xalStXifBuildOn(comp, label, sources, want, bad, ["x86_64-linux"], "");
}

/** First executable regular file `nm` in `dirs` (the system bin dirs `sys-exec` resolves bare names in), or "". */
/** @param {string} nm @param {XalStrList} dirs @caps !fs-ro @returns {string} */
function xalStWhichIn(nm, dirs) {
  if ((dirs === null)) {
    return "";
  } else {
    const p = (head(dirs) + "/" + nm);
    const st = sysStat(p);
    if ((al_truthy(st) && (!(al_truthy(nth(3n, st)))) && (!((nth(2n, st) & 73n) === 0n)))) {
      return p;
    } else {
      return xalStWhichIn(nm, tail(dirs));
    }
  }
}

/**
 * Probe `$HOME/.local/bin/<nm>` for an optional tool only when it and that directory are owned by the user and not
 * group- (unless the user's own group) or world-writable; "" otherwise.
 */
/** @param {string} nm @caps !exec @returns {string} */
function xalStWhichLocal(nm) {
  const shCmd = "chk() { [ -O \"$1\" ] || return 1; m=$(ls -ldL -- \"$1\" 2>/dev/null) || return 1; case \"$m\" in ????????w*) return 1;; ?????w*) set -- \"$1\" $m; g=$(id -gn 2>/dev/null) || return 1; [ \"$5\" = \"$g\" ] || return 1;; esac; return 0; }; case \"$1\" in ''|.|*/*|*..*) exit 1;; esac; nl='\n'; case \"$HOME\" in /*) case \"$HOME\" in */..|*/../*|*\"$nl\"*) ;; *) p=\"$HOME/.local/bin/$1\"; if [ -f \"$p\" ] && [ -x \"$p\" ] && chk \"$HOME/.local/bin\" && chk \"$p\"; then printf '%s' \"$p\"; exit 0; fi ;; esac ;; esac";
  const ex = sysExec(["/bin/sh", "-c", shCmd, "_", nm], "");
  if ((head(ex) === 0n)) {
    return head(tail(ex));
  } else {
    return "";
  }
}

/** Absolute path of optional tool `nm` in the system bin dirs, else a safe `$HOME/.local/bin` entry; "" when absent. */
/** @param {string} nm @caps (!fs-ro !exec) @returns {string} */
function xalStWhich(nm) {
  const p = xalStWhichIn(nm, ["/usr/bin", "/bin", "/usr/local/bin"]);
  if (al_equal(p, "")) {
    return xalStWhichLocal(nm);
  } else {
    return p;
  }
}

/** Locate qemu-aarch64 (else qemu-aarch64-static) to run the AArch64 XIF self-test binaries; "" when absent. */
/** @caps (!fs-ro !exec) @returns {string} */
function xalStFindQemu() {
  const q = xalStWhich("qemu-aarch64");
  if (al_equal(q, "")) {
    return xalStWhich("qemu-aarch64-static");
  } else {
    return q;
  }
}

/** Cover provisional fields, late Wave-2 activation, reserved twin defs/structs/ADTs/macros, and module flattening. */
/** @param {string} comp @caps (!io !fs !exec !actors !try) */
function xalStXifResolution(comp) {
  return al_or(
    xalStXifBuild(comp, "cross-unit fields", [
      "(type (Id a) a) (struct (Box a) (val a)) (data (Opt a) None (Some (val a)))",
      "(struct Pt (x (Id f64))) (struct Hold (b (Box i64))) (data Wrap (W (x (Opt i64))) Empty)\n         (def mk () (list (pt-x (make-pt 1.5)) (box-val (hold-b (make-hold (make-box 42))))))\n         (def wrap () -> Wrap (W (Some 24)))",
      "(def main () (list (mk) (match (wrap) ((W (Some n)) n) (_ 0))))"
    ], "((1.5 42) 24)", null),
    () => al_or(
      xalStXifBuild(comp, "undefined generic field", ["(struct Hold (b (Missing i64)))", "(def main () 42)"], "unknown parameterized type missing", true),
      () => al_or(
        xalStXifBuild(comp, "wrong sibling type arity", ["(struct (Box a) (val a))", "(struct Hold (b (Box i64 str))) (def main () 42)"], "Type box expects 1 type argument, got 2", true),
        () => al_or(
          xalStXifBuild(comp, "caller-owned Wave-2 alias", [
            "(def get-k ((m MyMap)) -> i64 (map-get-or m \"k\" 0))",
            "(type MyMap (map str i64)) (def dyn-list () -> any (list 42))\n         (def take-str ((s str)) -> i64 (string-length s))\n         (def main () -> i64\n           (let ((xs (dyn-list)) (n (get-k (map \"k\" 7))))\n             (+ n (if (and (pairp xs) (stringp (car xs))) (take-str (car xs)) 0))))"
          ], "7", null),
          () => al_or(
            xalStXifBuild(comp, "reserved parser twin", ["(def xa-std-parse-lisp-try (s) nil)", "(def main () 42)"], "Reserved internal name: xa-std-parse-lisp-try", true),
            () => al_or(
              xalStXifBuild(comp, "reserved parser twin via data", [
                "(data Fake (xa-std-parse-lisp-try (x any)))",
                "(def main () !try (xa-std-parse-lisp-try \"(+ 1 2)\"))"
              ], "Reserved internal name: xa-std-parse-lisp-try", true),
              () => al_or(
                xalStXifBuild(comp, "reserved pvec len via data", ["(data Fake (xa-pvec-len (x any)))", "(def main () (xa-pvec-len (pvec-empty)))"], "Reserved internal name: xa-pvec-len", true),
                () => al_or(
                  xalStXifBuild(comp, "reserved pvec pred via struct", ["(struct xa-pvec-ok (v i64))", "(def main () (xa-pvec-ok-p (pvec-empty)))"], "Reserved internal name: xa-pvec-ok-p", true),
                  () => al_or(
                    xalStXifBuild(comp, "reserved pvec acc via struct", ["(struct xa-pvec (len i64) (ref i64))", "(def main () (xa-pvec-len (pvec-empty)))"], "Reserved internal name: xa-pvec-len", true),
                    () => al_or(
                      xalStXifBuild(comp, "reserved parser acc via struct", ["(struct xa-std-parse-lisp (try i64))", "(def main () (xa-std-parse-lisp-try \"(+ 1 2)\"))"], "Reserved internal name: xa-std-parse-lisp-try", true),
                      () => al_or(
                        xalStXifBuild(comp, "reserved pvec len via defmacro", ["(defmacro xa-pvec-len (x) 999)", "(def main () (xa-pvec-len (pvec-empty)))"], "reserved name", true),
                        () => al_or(
                          xalStXifBuild(comp, "cross-unit macro with mixed-case head", ["(DeFmAcRo inc1 (x) `(+ ,x 1))", "(def main () (inc1 41))"], "42", null),
                          () => al_or(
                            xalStXifBuild(comp, "cross-unit macro with escaped head", ["(|def\\macro| inc1 (x) `(+ ,x 1))", "(def main () (inc1 41))"], "42", null),
                            () => al_or(
                              xalStXifBuild(comp, "module field and macro prelude", [
                                "(type Real f64)",
                                "(module gm (export Wrap make-wrap wrap-x) (struct Wrap (x Real)))",
                                "(defmacro real-value () 3.5) (def main () (gm/wrap-x (gm/make-wrap (real-value))))"
                              ], "3.5", null),
                              () => al_or(
                                xalStXifBuild(comp, "module field with outer type and sibling import", [
                                  "(type Real f64)",
                                  "(module a (export wrap-real) (def wrap-real () 99))\n         (module b (export Wrap make-wrap wrap-x call-a) (import a) (struct Wrap (x Real)) (def call-a () (wrap-real)))",
                                  "(def main () (list (b/wrap-x (b/make-wrap 2.5)) (b/call-a)))"
                                ], "(2.5 99)", null),
                                () => al_or(
                                  xalStXifBuild(comp, "genuine 2-field module import collision still rejected", [
                                    "(module a (export wrap-real) (def wrap-real () 99))\n         (module b (export Wrap make-wrap wrap-x call-a) (import a) (struct Wrap (x real)) (def call-a () (wrap-real)))",
                                    "(def main () (list (b/wrap-x (b/make-wrap 2.5 1)) (b/call-a)))"
                                  ], "conflicts with local definition in b", true),
                                  () => al_or(
                                    xalStXifBuild(comp, "cross-unit effect-poly direct effectful fn arg", [
                                      "(module mh (export apply1) (def (apply1 !e) ((f (fn (i64) i64 !e)) (x i64)) -> i64 !e (funcall f x)))",
                                      "(module mio (export bump-io) (def bump-io ((x i64)) -> i64 !io (if nil (print x) nil) (+ x 1)))",
                                      "(def main () -> i64 !io (mh/apply1 mio/bump-io 41))"
                                    ], "42", null),
                                    () => al_or(
                                      xalStXifBuild(comp, "cross-unit effect-poly missing caller cap rejected", [
                                        "(module mh (export apply1) (def (apply1 !e) ((f (fn (i64) i64 !e)) (x i64)) -> i64 !e (funcall f x)))",
                                        "(module mio (export bump-io) (def bump-io ((x i64)) -> i64 !io (if nil (print x) nil) (+ x 1)))",
                                        "(def main () -> i64 (mh/apply1 mio/bump-io 41))"
                                      ], "requires !io", true),
                                      () => al_or(
                                        xalStXifBuild(comp, "untyped cross-unit multiple values", [
                                          "(def two () (values 1 2)) (def three (x) (if (> x 0) (values x (+ x 1) (+ x 2)) (values 0 0 0)))\n         (def spin-a (n) (if (= n 0) 'done (spin-b (- n 1))))",
                                          "(def fwd () (two)) (def spin-b (n) (spin-a n))",
                                          "(def main () (list (bind (x y) (two) (list x y)) (bind (x y) (fwd) (list x y)) (bind (a b c) (three 5) (list a b c))\n           (spin-a 1000000)))"
                                        ], "((1 2) (1 2) (5 6 7) done)", null),
                                        () => xalStXifBuild(comp, "cross-unit &rest packing (bare and typed, direct and apply)", [
                                          "(def g (a &rest xs) (list a xs))\n         (def u1-sum ((a i64) &rest (xs (list i64))) -> i64 (+ a (len xs)))",
                                          "(def fwd (q) (g q 20 30))",
                                          "(def main () (list (g 10 20) (u1-sum 10 1 2 3) (fwd 10) (apply g 10 (list 1 2)) (g 10)))"
                                        ], "((10 (20)) 13 (10 (20 30)) (10 (1 2)) (10 nil))", null)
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

/**
 * Wave-T9C across real units: a unit declaring `(trait ...)` and `(impl ...)` publishes `__xa_trait_meta` and
 * `__xa_impl_meta` in its XIF1 interface, so a sibling that declares neither resolves trait-method calls and
 * constrained generics against it and links and runs; whole-program impl coherence rejects one `(trait, type)`
 * implemented by two units, while the same trait implemented for two types stays legal.
 */
/** @param {string} comp @caps (!io !fs !exec !actors !try) */
function xalStXifT9cCrossUnit(comp) {
  const traitU = "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n";
  const implI64 = "(impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n";
  const implStr = "(impl (Ord str) (def cmp ((x str) (y str)) -> i64 (- (len x) (len y))))\n";
  return al_or(
    xalStXifBuild(comp, "cross-unit trait call and constrained generic", [
      (traitU + implI64),
      ("(def (mx (a Ord)) ((x a) (y a)) -> a (if (> (cmp x y) 0) x y))\n" + "(def main () -> (list i64) (list (cmp 9 2) (mx 3 8)))\n")
    ], "(7 8)", null),
    () => al_or(
      xalStXifBuild(comp, "cross-unit effect-polymorphic constrained generic", [
        (traitU + implI64),
        ("(def (mx (a Ord) !e) ((x a) (y a)) -> a !e (if (> (cmp x y) 0) x y))\n" + "(def main () -> i64 (mx 7 3))\n")
      ], "7", null),
      () => al_or(
        xalStXifBuild(comp, "one trait implemented for two types across units", [traitU, implI64, implStr, "(def main () -> (list i64) (list (cmp 9 2) (cmp \"abc\" \"d\")))\n"], "(7 2)", null),
        () => xalStXifBuild(comp, "duplicate cross-unit impl rejected", [
          traitU,
          "(impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 111))\n",
          "(impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 999))\n",
          "(def main () -> i64 (cmp 1 2))\n"
        ], "duplicate impl of trait", true)
      )
    )
  );
}

/**
 * Whole-program ADT tag bases across units on x86-64 AIR and aarch64-linux (run under `qemu`, built only when ""):
 * taa/tguh share hash slot 23117, tab/tgui slot 23118 and tac slot 23119, so later units' isolated bases are pinned to
 * the whole-program ones and sibling metas must carry the pinned bases when a pinned unit is refined or compiled.
 */
/** @param {string} comp @param {string} qemu @caps (!io !fs !exec !actors !try) */
function xalStXifAdtBases(comp, qemu) {
  const tgts = ["x86_64-linux", "aarch64-linux"];
  return al_or(
    xalStXifBuildOn(comp, "whole-program ADT tag bases across colliding units", [
      "(data Taa (A1) (A2 (x i64)))",
      "(data Tguh (G1) (G2 (y i64))) (def mk-g2 (n) (G2 n)) (def tg (v) (match v ((G1) 'g1) ((G2 y) (list 'g2 y)) (_ 'other)))",
      "(def ta (v) (match v ((A1) 'a1) ((A2 x) (list 'a2 x)) (_ 'other))) (data Tab (B1) (B2 (z i64)))",
      "(def main () (list (A2 1) (mk-g2 2) (B2 3) (ta (mk-g2 4)) (tg (A2 5)) (tg (B2 6)) (taa-p (mk-g2 7)) (tab-p (B2 8))))"
    ], "(#(1480489 1) #(1480553 2) #(1480617 3) other other other nil t)", null, tgts, qemu),
    () => al_or(
      xalStXifBuildOn(comp, "pinned ADT field naming a sibling isolated at its pinned base", [
        "(data Taa (A1) (A2 (x i64)))",
        "(data Tguh (G1) (G2 (b Tab))) (def tg (v) (match v ((G1) 'g1) ((G2 b) (list 'g2 (tab-p b))) (_ 'other)))",
        "(data Tab (B1) (B2 (z i64)))",
        "(def main () (list (A2 1) (G2 (B2 2)) (B2 3) (tg (G2 (B1))) (tg (B2 4)) (taa-p (G1)) (tguh-p (B1)) (tab-p (G2 (B1)))\n             (match (G2 (B2 5)) ((G2 (B2 z)) z) (_ 0))))"
      ], "(#(1480489 1) #(1480553 #(1480617 2)) #(1480617 3) (g2 t) other nil nil nil 5)", null, tgts, qemu),
      () => al_or(
        xalStXifBuildOn(comp, "pinned ADT field naming a generic sibling", [
          "(data Taa (A1) (A2 (x i64)))",
          "(data Tguh (G1) (G2 (b (Tab i64)))) (def tg ((v Tguh)) (match v ((G1) 'g1) ((G2 (B2 z)) (list 'g2 z)) ((G2 b) (list 'g2b (tab-p b)))))",
          "(data (Tab a) (B1) (B2 (z a)))",
          "(def main () (list (G2 (B2 2)) (B2 3) (tg (G2 (B2 4))) (tg (G2 (B1))) (tg (G1)) (tab-p (G1)) (tguh-p (B1)) (taa-p (G1))))"
        ], "(#(1480553 #(1480617 2)) #(1480617 3) (g2 4) (g2b t) g1 nil nil nil)", null, tgts, qemu),
        () => al_or(
          xalStXifBuildOn(comp, "pinned ADT fields naming two siblings isolated at one base", [
            "(data Taa (A1) (A2 (x i64)))",
            "(data Tguh (G1) (G2 (y i64)))",
            "(data Tab (B1 (a Taa) (g Tguh)) (B2)) (def tb (v) (match v ((B1 a g) (list (taa-p a) (tguh-p g) (tguh-p a))) ((B2) 'b2) (_ 'other)))",
            "(def main () (list (A2 1) (G2 2) (B1 (A1) (G2 3)) (tb (B1 (A2 4) (G1))) (tb (G2 5)) (tb (B2)) (taa-p (G1)) (tguh-p (A1))\n             (match (B1 (A2 6) (G2 7)) ((B1 (A2 x) (G2 y)) (list x y)) (_ 0))))"
          ], "(#(1480489 1) #(1480553 2) #(1480616 #(1480488) #(1480553 3)) (t t nil) other b2 nil nil (6 7))", null, tgts, qemu),
          () => xalStXifBuildOn(comp, "mutual and chained colliding ADTs across units", [
            "(data Taa (A1) (A2 (i Tgui)))",
            "(data Tguh (G1) (G2 (b Tab))) (def tg (v) (match v ((G1) 'g1) ((G2 b) (list 'g2 (tab-p b))) (_ 'other)))",
            "(data Tab (B1) (B2 (g Tguh)) (B3 (c Tac)))\n           (def tb (v) (match v ((B1) 'b1) ((B2 g) (list 'b2 (tguh-p g))) ((B3 c) (list 'b3 (tac-p c))) (_ 'other)))",
            "(data Tac (C1 (a Taa)) (C2))",
            "(data Tgui (I1) (I2 (c Tac))) (def ti (v) (match v ((I1) 'i1) ((I2 c) (list 'i2 (tac-p c))) (_ 'other)))",
            "(def main () (list (A2 (I2 (C2))) (G2 (B2 (G1))) (B3 (C1 (A1))) (I1) (tg (B1)) (tg (G2 (B3 (C2)))) (tb (G2 (B1)))\n             (tb (B2 (G1))) (tb (B3 (C2))) (ti (C2)) (ti (I2 (C1 (A1)))) (taa-p (I1)) (tab-p (G1)) (tac-p (I1)) (tgui-p (B1))\n             (match (A2 (I2 (C1 (A2 (I1))))) ((A2 (I2 (C1 (A2 (I1))))) 'deep) (_ 'flat))))"
          ], "(#(1480489 #(1480745 #(1480681))) #(1480553 #(1480617 #(1480552))) #(1480618 #(1480680 #(1480488))) #(1480744) other (g2 t) other (b2 t) (b3 t) other (i2 t) nil nil nil nil deep)", null, tgts, qemu)
        )
      )
    )
  );
}

/** Reject malformed/wraparound XAO1 directives, invalid XAO7 headers, malformed XIF1 meta/sig/trigger lines, and non-converging refinement. */
/** @caps (!io !fs !exec !actors !try) */
function xalStR16Malformed() {
  const [_o1, e1] = xalParseXao1("XAO1 o1_\nTEXT_LEN 4\nTEXT_HEX 90909090\nTEXT_REL32 -1 foo\nEND\n");
  const [_o2, e2] = xalParseXao1("XAO1 o1_\nTEXT_LEN 4\nTEXT_HEX 90909090\nTEXT_REL32 4294967296 foo\nEND\n");
  const [_o3, e3] = xalParseXao1("XAO1 o1_\nTEXT_LEN 4\nTEXT_HEX 90909090\nTEXT_REL32 -4294967296 foo\nEND\n");
  const [_o4, e4] = xalParseXao1("XAO1 o1_\nTEXT_LEN 4\nTEXT_HEX 90909090\nTEXT_REL32 2 foo\nEND\n");
  const [_o5, e5] = xalParseXao1("XAO1 o1_\nCDATA_LEN 8\nCDATA_HEX 0000000000000000\nCDATA_REL64 4294967296 foo\nEND\n");
  const [_o6, e6] = xalParseXao1("XAO1 o1_\nXAO1 o2_\nEND\n");
  const [_o7, e7] = xalParseXao1("XAO1 o1_\nARCH aarch64\nTEXT_LEN 8\nTEXT_HEX 1f2003d51f2003d5\nTEXT_REL_A64_ABS64 1 foo\nEND\n");
  const [_o8, e8] = xalParseXao1("XAO1 o1_\nCDATA_LEN 32\nCDATA_HEX 0000000000000000000000000000000000000000000000000000000000000000\nEXPORT f @cdata+0 @cdata+16 -1\nEND\n");
  const [_x1, ex1] = xalDecodeXao2Safe(("XAO7" + xalZeros(88n)));
  const [_x2, ex2] = xalDecodeXao2Safe(bytesConcat(["XAO7", bytesU32(32n), bytesU32(3n), xalZeros(80n), "o1_"]));
  const [_x3, ex3] = xalDecodeXao2Safe(bytesConcat(["XAO7", bytesU32(16n), bytesU32(3n), bytesU32(0n), bytesU32(5n), xalZeros(72n), "o1_12345"]));
  const [_i1, ei1] = xalXifParse("XIF1\nM (__xa_struct_meta)\n");
  const [_i2, ei2] = xalXifParse("XIF1\nM (__xa_data_meta)\n");
  const [_i3, ei3] = xalXifParse("XIF1\nM (__xa_mod_meta \"m\" (123) () () ())\n");
  const [_i4, ei4] = xalXifParse("XIF1\nS f 1 (def f (x . y) nil)\n");
  const [_i5, ei5] = xalXifParse("XIF1\nS f 99 (def f (x) nil)\n");
  const [_i6, ei6] = xalXifParse("XIF1\nT a\nT b\n");
  const [_i7, ei7] = xalXifParse("XIF1\nM (__xa_data_base \"m0/s\")\n");
  const [_i8, ei8] = xalXifParse("XIF1\nM (__xa_data_base \"m0/s\" 1001)\n");
  const [_i9, ei9] = xalXifParse("XIF1\nM (__xa_data_base \"\" 1000)\n");
  const [_fp, efp] = xalXifRefineFp(4n, 4n, new Map(), new Map(), [], null, null, null, null, null, "", "", "", "", null, new Map(), 1n);
  if ((al_truthy(e1) &&
    al_truthy(e2) &&
    al_truthy(e3) &&
    al_truthy(e4) &&
    al_truthy(e5) &&
    al_truthy(e6) &&
    al_truthy(e7) &&
    al_truthy(e8) &&
    al_truthy(ex1) &&
    al_truthy(ex2) &&
    al_truthy(ex3) &&
    al_truthy(ei1) &&
    al_truthy(ei2) &&
    al_truthy(ei3) &&
    al_truthy(ei4) &&
    al_truthy(ei5) &&
    al_truthy(ei6) &&
    al_truthy(ei7) &&
    al_truthy(ei8) &&
    al_truthy(ei9) &&
    al_truthy(efp) &&
    (stringFind(efp, "did not converge", 0n) >= 0n))) {
    return null;
  } else {
    return "malformed XAO1/XAO7/XIF1/refine-cap check unexpectedly succeeded";
  }
}

/** Build the `m0..m<hops-1>` module-alias chain units followed by `mw` (`(struct W (x T<hops-1>))`) and `main-src`. */
/** @param {bigint} i @param {bigint} hops @param {string} mainSrc @param {XalStrList} acc @returns {XalStrList} */
function xalStR18AliasChainLoop(i, hops, mainSrc, acc) {
  if ((i >= hops)) {
    const lastI = al_str(al_wrap((hops - 1n)));
    const mw = bytesConcat(["(module mw (export W make-w w-x w-p) (import m", lastI, ") (struct W (x T", lastI, ")))"]);
    return reverse(cons(mainSrc, cons(mw, acc)));
  } else {
    const si = al_str(i);
    const u = (
      (i === 0n)
        ? "(module m0 (export T0) (type T0 f64))"
        : (() => {
          const sp = al_str(al_wrap((i - 1n)));
          return bytesConcat(["(module m", si, " (export T", si, ") (import m", sp, ") (type T", si, " T", sp, "))"]);
        })()
    );
    return xalStR18AliasChainLoop(al_wrap((i + 1n)), hops, mainSrc, cons(u, acc));
  }
}

/** Construct a multi-unit manifest with a `hops`-long cross-unit module alias chain feeding `(struct W (x T<hops-1>))`. */
/** @param {bigint} hops @param {string} mainSrc @returns {XalStrList} */
function xalStR18AliasChain(hops, mainSrc) {
  return xalStR18AliasChainLoop(0n, hops, mainSrc, null);
}

/**
 * Round-16/18 cross-unit XAO/XIF1 self-tests on x86-64 AIR and aarch64-linux: cross-unit module imports (diamond, cyclic,
 * 3/9/12-hop alias chains, ADT match, defmacro), duplicate module rejection, module privacy + opaque types + colliding
 * private ADT tag-base allocation, and concrete effect-annotated fn params + funcall/apply eta-wrapping.
 */
/** @param {string} comp @param {string} qemu @caps (!io !fs !exec !actors !try) */
function xalStR16XaoChecks(comp, qemu) {
  const tgts = ["x86_64-linux", "aarch64-linux"];
  const privU0 = "(module m0 (export leak leak2) (data Secret S1 S2) (def leak () -> any (S2)) (def leak2 () -> any (S1))) (import m0) (def get-leak () (leak)) (def get-leak2 () (leak2))";
  const privU0Ar = "(module m0 (export leak leak2) (data Secret (S1 (a i64) (b i64)) (S2 (c i64))) (def leak () -> any (S2 99)) (def leak2 () -> any (S1 1 2))) (import m0) (def get-leak () (leak)) (def get-leak2 () (leak2))";
  const nireU1 = "(data Nire Red Green)";
  const clsU2 = "(def classify (c) (match c (Red 'red) (Green 'green) (_ 'other))) (def main () (list (classify (get-leak)) (classify (get-leak2)) (green-p (get-leak)) (nire-p (get-leak))))";
  return al_or(
    xalStR16Malformed(),
    () => al_or(
      xalStXifBuildOn(comp, "r16 diamond cross-unit module import + raw-f64 struct", [
        "(module base (export Real Pt make-pt pt-x pt-y pt-p) (type Real f64) (struct Pt (x Real) (y Real)))",
        "(module left (export add-x) (import base) (def add-x ((p Pt) (dx Real)) -> Real (f64+ (pt-x p) dx)))",
        "(module right (export add-y) (import base) (def add-y ((p Pt) (dy Real)) -> Real (f64+ (pt-y p) dy)))",
        "(import base) (import left) (import right)\n           (def main () (let ((p (make-pt 1.5 2.5)) (fake (vec '__struct_base/pt 1.5 2.5)))\n             (list (pt-p p) (pt-p fake) (add-x p 10.0) (add-y p 20.0) (match p ((Pt a b) (f64+ a b)) (_ -1.0)))))"
      ], "(t nil 11.5 22.5 4.0)", null, tgts, qemu),
      () => al_or(
        xalStXifBuildOn(comp, "r16 cyclic cross-unit module imports", [
          "(module m0 (export even-p) (import m1) (def even-p ((n i64)) -> bool (if (= n 0) t (odd-p (- n 1)))))",
          "(module m1 (export odd-p) (import m0) (def odd-p ((n i64)) -> bool (if (= n 0) nil (even-p (- n 1)))))",
          "(import m0) (def main () (list (even-p 10) (even-p 11)))"
        ], "(t nil)", null, tgts, qemu),
        () => al_or(
          xalStXifBuildOn(comp, "r16 3-hop module alias chain + 1-field raw-f64 struct", [
            "(module u0 (export Real) (type Real f64))",
            "(module m1 (export MyR) (import u0) (type MyR Real))",
            "(module m2 (export Wrap make-wrap wrap-x wrap-p) (import m1) (struct Wrap (x MyR)))",
            "(import m2) (def main () (let ((w (make-wrap 3.5)) (fake (vec '__struct_m2/wrap 3.5))) (list (wrap-p w) (wrap-p fake) (wrap-x w))))"
          ], "(t nil 3.5)", null, tgts, qemu),
          () => al_or(
            xalStXifBuildOn(comp, "r18 9-hop module alias chain + 1-field raw-f64 struct", xalStR18AliasChain(9n, "(import mw) (def main () (let ((w (make-w 3.5)) (fake (vec '__struct_mw/w 3.5))) (list (w-p w) (w-p fake) (w-x w))))"), "(t nil 3.5)", null, tgts, qemu),
            () => al_or(
              xalStXifBuildOn(comp, "r18 9-hop module alias chain rejects wrong 2-arg ctor call", xalStR18AliasChain(9n, "(import mw) (def main () (make-w 3.5 9.25))"), "expects 1", true, tgts, qemu),
              () => al_or(
                xalStXifBuildOn(comp, "r18 9-hop module alias chain rejects wrong 2-field struct pattern", xalStR18AliasChain(9n, "(import mw) (def main () (match (make-w 3.5) ((W a b) (list a b)) (_ nil)))"), "match: wrong arity for struct", true, tgts, qemu),
                () => al_or(
                  xalStXifBuildOn(comp, "r18 12-hop module alias chain + 1-field raw-f64 struct", xalStR18AliasChain(12n, "(import mw) (def main () (let ((w (make-w 3.5)) (fake (vec '__struct_mw/w 3.5))) (list (w-p w) (w-p fake) (w-x w))))"), "(t nil 3.5)", null, tgts, qemu),
                  () => al_or(
                    xalStXifBuildOn(comp, "r16 cross-unit imported ADT + defmacro", [
                      "(module m0 (export Color Red Green Blue add2) (data Color Red Green Blue) (defmacro add2 (x) `(+ ,x 2)))",
                      "(import m0 :as c) (def main () (list (c/add2 40) (match (c/Red) (c/Red 1) (c/Green 2) (c/Blue 3))))"
                    ], "(42 1)", null, tgts, qemu),
                    () => al_or(
                      xalStXifBuildOn(comp, "r16 duplicate module across units rejected", [
                        "(module m (export f) (def f () 1))",
                        "(module m (export g) (def g () 2))",
                        "(def main () (+ (m/f) (m/g)))"
                      ], "duplicate module m", true, tgts, qemu),
                      () => al_or(
                        xalStXifBuildOn(comp, "r16 module private struct ctor/accessor blocked", [
                          "(module m0 (export pub-fn) (struct Secret (x i64)) (def pub-fn () (secret-x (make-secret 42))))",
                          "(def main () (m0/secret-x (m0/make-secret 99)))"
                        ], "Unbound variable", true, tgts, qemu),
                        () => al_or(
                          xalStXifBuildOn(comp, "r16 module private opaque struct pass-through ok", [
                            "(module m0 (export mk-op read-op) (struct Secret (x i64)) (def mk-op ((n i64)) -> Secret (make-secret n)) (def read-op ((s Secret)) -> i64 (secret-x s)))",
                            "(import m0) (def main () (read-op (mk-op 42)))"
                          ], "42", null, tgts, qemu),
                          () => al_or(
                            xalStXifBuildOn(comp, "r16 module private opaque struct external match blocked", [
                              "(module m0 (export mk-op read-op) (struct Secret (x i64)) (def mk-op ((n i64)) -> Secret (make-secret n)) (def read-op ((s Secret)) -> i64 (secret-x s)))",
                              "(def main () (match (m0/mk-op 42) ((m0/Secret x) x) (_ -1)))"
                            ], "unknown pattern head", true, tgts, qemu),
                            () => al_or(
                              xalStXifBuildOn(comp, "r18 colliding private module ADT vs public ADT (private first, hash 46197)", [privU0, nireU1, clsU2], "(other other nil nil)", null, tgts, qemu),
                              () => al_or(
                                xalStXifBuildOn(comp, "r18 colliding private module ADT vs public ADT (public first, private pinned)", [nireU1, privU0, clsU2], "(other other nil nil)", null, tgts, qemu),
                                () => al_or(
                                  xalStXifBuildOn(comp, "r18 colliding private module ADT vs public ADT (differing variant arities)", [privU0Ar, nireU1, clsU2], "(other other nil nil)", null, tgts, qemu),
                                  () => xalStXifBuildOn(comp, "r16 concrete effect fn param + alias + funcall/apply", [
                                    "(type IoFn (fn (i64) i64 !io))",
                                    "(def run-io ((f IoFn) (x i64)) -> i64 !io (funcall f x))\n           (def (apply1 !e) ((f (fn (i64) i64 !e)) (x i64)) -> i64 !e (funcall f x))",
                                    "(def bump-io ((x i64)) -> i64 !io (if nil (print x) nil) (+ x 1))",
                                    "(def main () -> (list i64) !io (list (run-io bump-io 41) (funcall apply1 bump-io 41) (apply apply1 bump-io (list 41)) (funcall run-io bump-io 41)))"
                                  ], "(42 42 42 42)", null, tgts, qemu)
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

/** Run reader parity, XAO1 escaping, cache/alias security, AArch64, and end-to-end ELF64 linker self-tests. */
/** @param {string} comp @caps (!io !fs !exec !actors !try) */
function xalRunSelfTestAll(comp) {
  const rerr = (() => {
    const e0 = xalStReaderParity();
    const e1 = ((e0 === null) ? xalStNameEscape() : e0);
    const e2 = ((e1 === null) ? xalStCacheChecks() : e1);
    if ((e2 === null)) {
      return xalStA64Tests();
    } else {
      return e2;
    }
  })();
  if ((xalRcCorpusPath() === null)) {
    print("[SKIP] reader-corpus: tests/reader_corpus.aln not found (run from the repo root)");
  }
  print((((rerr === null) ? "[PASS] " : "[FAIL] ") + "linker reader parity (|...| strings comments vs compiler reader) + XAO1 name escaping + cache identity/reaping + AArch64 XAO7/BTBL/relocs/veneers" + ((rerr === null) ? "" : (": " + rerr))));
  const ierr = (al_truthy(rerr) ? rerr : (((!(al_equal(comp, ""))) && (xalStatQuiet(comp) === null)) ? ("Compiler not found: " + comp) : (((!(al_equal(comp, ""))) || al_truthy(xalStatQuiet("build/alien-compiler"))) ? (() => {
    const c = (al_equal(comp, "") ? "build/alien-compiler" : comp);
    const err = al_or(xalStXifResolution(c), () => xalStXifT9cCrossUnit(c));
    if (al_truthy(err)) {
      return err;
    } else {
      const _p = print("[PASS] XIF field resolution, Wave-2 aliases, reserved names, untyped cross-unit values and Wave-T9C cross-unit traits/impl coherence (x86-64 AIR)");
      const qemu = xalStFindQemu();
      const aerr = xalStXifAdtBases(c, qemu);
      if (al_truthy(aerr)) {
        return aerr;
      } else {
        const _p2 = (
          al_equal(qemu, "")
            ? (() => {
              print("[PASS] XIF whole-program ADT tag bases across colliding, mutual and chained units (x86-64 AIR run, aarch64-linux built)");
              return print("[SKIP] XIF whole-program ADT tag bases (aarch64-linux run): qemu-aarch64 not found");
            })()
            : print("[PASS] XIF whole-program ADT tag bases across colliding, mutual and chained units (x86-64 AIR + aarch64-linux)")
        );
        const r16err = xalStR16XaoChecks(c, qemu);
        if (al_truthy(r16err)) {
          return r16err;
        } else if (al_equal(qemu, "")) {
          print("[PASS] XIF/XAO cross-unit imports, module privacy, concrete effect HOFs and malformed input checks (x86-64 AIR run, aarch64-linux built)");
          print("[SKIP] XIF/XAO cross-unit imports/privacy/effects (aarch64-linux run): qemu-aarch64 not found");
          return null;
        } else {
          print("[PASS] XIF/XAO cross-unit imports, module privacy, concrete effect HOFs and malformed input checks (x86-64 AIR + aarch64-linux)");
          return null;
        }
      }
    }
  })() : (() => {
    print("[SKIP] XIF integration: build/alien-compiler not found; pass --compiler");
    return null;
  })())));
  if (al_truthy(ierr)) {
    return [null, ierr];
  } else {
    return xalRunSelfTest();
  }
}

/** Return the single-line CLI usage string for alien-link. */
/** @returns {string} */
function xalUsageLine() {
  return "Usage: alien-link --manifest <file> --out-elf <path> --compiler <path> [--cache-dir <dir>] [--target x86_64-linux|aarch64-linux] [--workers 0..64] [--bss-size N] [--strict-types|--no-typecheck] [--json] | --self-test | --help";
}

/** Check whether the leading CLI argument requests help (--help or -h). */
/** @param {XalStrList} cliArgs @returns {boolean} */
function xalHelpArgP(cliArgs) {
  const arg0 = al_list_head_or(cliArgs, "");
  return (al_equal(arg0, "--help") || al_equal(arg0, "-h"));
}

/** Exported standalone alien-link entrypoint: parse CLI args, run --self-test or incremental manifest build, and print stats. */
/** @caps (!io !fs !exec !actors !try) @returns {bigint} */
function xaCliMain() {
  const argv = sysArgv();
  const cliArgs = ((argv === null) ? null : tail(argv));
  if (al_truthy(xalHelpArgP(cliArgs))) {
    print(xalUsageLine());
    return 0n;
  } else {
    const [opts, perr] = xalParseCli(cliArgs, xalDefaultCliOpts());
    if (al_truthy(perr)) {
      print(("ERROR: " + perr));
      return 1n;
    } else if (al_eq(opts, sym("help"))) {
      print(xalUsageLine());
      return 0n;
    } else if (al_truthy(al_at(opts, 7n))) {
      const [stats, serr] = xalRunSelfTestAll(al_at(opts, 2n));
      if (al_truthy(serr)) {
        print(("FAIL: " + serr));
        return 1n;
      } else {
        print(
          bytesConcat(
            [
              "[PASS] xa_xao_linker self-test: linked ELF64 (",
              al_str(al_at(stats, 1n)),
              " B, code=",
              al_str(al_at(stats, 2n)),
              " B, data=",
              al_str(al_at(stats, 3n)),
              " B, rel32=",
              al_str(al_at(stats, 7n)),
              ", rel64=",
              al_str(al_at(stats, 8n)),
              ", exports=",
              al_str(al_at(stats, 6n)),
              ") executed with exit code 42!"
            ]
          )
        );
        return 0n;
      }
    } else {
      const man = al_at(opts, 0n);
      const outElf = al_at(opts, 1n);
      const comp = al_at(opts, 2n);
      const cdir0 = al_at(opts, 3n);
      const workers = al_at(opts, 4n);
      const bssSz = al_at(opts, 5n);
      const asJson = al_at(opts, 6n);
      const tcMode = al_at(opts, 9n);
      const target = al_at(opts, 8n);
      if ((al_equal(man, "") || al_equal(outElf, "") || al_equal(comp, ""))) {
        print("ERROR: --manifest, --out-elf, and --compiler are required unless --self-test is set");
        return 1n;
      } else {
        const cdir = (al_equal(cdir0, "") ? xalPathJoin(xalPathDirname(outElf), ".xao_cache") : cdir0);
        const [st, berr] = xalBuildManifestTargetTc(man, outElf, comp, cdir, cons(workers, bssSz), target, tcMode);
        if (al_truthy(berr)) {
          print(("ERROR: " + berr));
          return 1n;
        } else {
          if (al_truthy(asJson)) {
            xalPrintBuildJson(st);
          } else {
            xalPrintBuildText(st);
          }
          return 0n;
        }
      }
    }
  }
}

